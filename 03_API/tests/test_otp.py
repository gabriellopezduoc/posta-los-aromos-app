"""RF-12 / HU-04C: reserva propuesta, OTP por correo/SMS y confirmación (CA-04B.5, CA-05.5-05.7)."""

from datetime import timedelta

import pytest
from conftest import auth, cupo_en_horas

from app import services
from app.models import (
    AuditLog,
    Cupo,
    EstadoCupo,
    EstadoHora,
    HoraMedica,
    Notificacion,
    OtpCita,
    Usuario,
)
from app.scheduling import ahora_utc_naive


def test_codigo_demo_fijo_requiere_webhook(monkeypatch):
    monkeypatch.setattr(services.settings, "otp_demo_code", "123456")
    monkeypatch.setattr(services.settings, "notification_backend", "webhook")
    assert services.generar_codigo_otp() == "123456"

    monkeypatch.setattr(services.settings, "notification_backend", "log")
    with pytest.raises(RuntimeError, match="solo se permite con NOTIFICATION_BACKEND=webhook"):
        services.generar_codigo_otp()


def test_codigo_demo_fijo_debe_tener_seis_digitos(monkeypatch):
    monkeypatch.setattr(services.settings, "otp_demo_code", "12345")
    monkeypatch.setattr(services.settings, "notification_backend", "webhook")
    with pytest.raises(ValueError, match="debe tener 6 dígitos"):
        services.generar_codigo_otp()


@pytest.fixture()
def codigo_fijo(monkeypatch):
    monkeypatch.setattr(services, "generar_codigo_otp", lambda: "123456")
    return "123456"


def _reservar(cliente, crear_cupo, token_paciente, horas=26):
    cupo = crear_cupo(cupo_en_horas(horas))
    respuesta = cliente.post(
        "/citas",
        json={"motivo": "Control general", "cupo_id": cupo.id},
        headers=auth(token_paciente),
    )
    assert respuesta.status_code == 201, respuesta.text
    return cupo, respuesta.json()


def test_reserva_queda_pendiente_de_codigo_y_cupo_retenido(
    cliente, crear_cupo, token_paciente, db_session, codigo_fijo
):
    cupo, hora = _reservar(cliente, crear_cupo, token_paciente)
    assert hora["estado"] == EstadoHora.PENDIENTE_OTP.value
    db_session.refresh(cupo)
    assert cupo.estado == EstadoCupo.BLOQUEADO

    nota = db_session.query(Notificacion).filter_by(tipo="codigo_confirmacion").one()
    assert nota.canal == "EMAIL"
    assert codigo_fijo not in nota.mensaje, "El código no debe guardarse en texto plano"
    assert db_session.query(OtpCita).count() == 1


def test_confirmar_con_codigo_reserva_definitivamente(
    cliente, crear_cupo, token_paciente, db_session, codigo_fijo
):
    cupo, hora = _reservar(cliente, crear_cupo, token_paciente)

    confirmacion = cliente.post(
        f"/citas/{hora['id']}/confirmar-codigo",
        json={"codigo": codigo_fijo},
        headers=auth(token_paciente),
    )
    assert confirmacion.status_code == 200, confirmacion.text
    assert confirmacion.json()["estado"] == EstadoHora.CONFIRMADA.value
    assert confirmacion.json()["confirmada_en"] is not None

    db_session.refresh(cupo)
    assert cupo.estado == EstadoCupo.RESERVADO
    assert db_session.query(OtpCita).one().usado is True
    assert any(
        f.accion == "CONFIRMAR_CON_CODIGO" for f in db_session.query(AuditLog).all()
    )


def test_codigo_incorrecto_agota_intentos_y_libera_cupo(
    cliente, crear_cupo, token_paciente, db_session, codigo_fijo
):
    cupo, hora = _reservar(cliente, crear_cupo, token_paciente)
    for intento in range(3):
        respuesta = cliente.post(
            f"/citas/{hora['id']}/confirmar-codigo",
            json={"codigo": "000000"},
            headers=auth(token_paciente),
        )
        assert respuesta.status_code == 409
    assert "intentos" in respuesta.json()["detail"]

    detalle = cliente.get(f"/citas/{hora['id']}", headers=auth(token_paciente)).json()
    assert detalle["estado"] == EstadoHora.PROPUESTA_VENCIDA.value
    db_session.refresh(cupo)
    assert cupo.estado == EstadoCupo.DISPONIBLE
    assert sum(f.accion == "OTP_FALLIDO" for f in db_session.query(AuditLog).all()) == 3


def test_expiracion_del_codigo_libera_el_cupo(
    cliente, crear_cupo, token_paciente, db_session, codigo_fijo
):
    cupo, hora = _reservar(cliente, crear_cupo, token_paciente)
    otp = db_session.query(OtpCita).one()
    otp.expira_en = ahora_utc_naive() - timedelta(minutes=1)
    db_session.commit()

    expirados = services.expirar_otps_vencidos(db_session)
    assert expirados == 1
    detalle = cliente.get(f"/citas/{hora['id']}", headers=auth(token_paciente)).json()
    assert detalle["estado"] == EstadoHora.PROPUESTA_VENCIDA.value
    db_session.refresh(cupo)
    assert cupo.estado == EstadoCupo.DISPONIBLE


def test_confirmar_codigo_expirado_libera_cupo_inmediatamente(
    cliente, crear_cupo, token_paciente, db_session, codigo_fijo
):
    cupo, hora = _reservar(cliente, crear_cupo, token_paciente)
    otp = db_session.query(OtpCita).one()
    otp.expira_en = ahora_utc_naive() - timedelta(seconds=1)
    db_session.commit()

    respuesta = cliente.post(
        f"/citas/{hora['id']}/confirmar-codigo",
        json={"codigo": codigo_fijo},
        headers=auth(token_paciente),
    )
    assert respuesta.status_code == 410
    assert "expiró" in respuesta.json()["detail"]
    db_session.refresh(cupo)
    assert cupo.estado == EstadoCupo.DISPONIBLE


def test_reenviar_codigo_y_limite(
    cliente, crear_cupo, token_paciente, db_session, monkeypatch
):
    codigos = iter(["111111", "222222", "333333"])
    monkeypatch.setattr(services, "generar_codigo_otp", lambda: next(codigos))
    _, hora = _reservar(cliente, crear_cupo, token_paciente)

    hashes = []
    for _ in range(2):
        otp = db_session.query(OtpCita).order_by(OtpCita.id.desc()).first()
        otp.creada_en = ahora_utc_naive() - timedelta(minutes=5)
        db_session.commit()
        respuesta = cliente.post(
            f"/citas/{hora['id']}/reenviar-codigo", headers=auth(token_paciente)
        )
        assert respuesta.status_code == 200, respuesta.text
        hashes.append(db_session.query(OtpCita).order_by(OtpCita.id.desc()).first().codigo_hash)

    assert len(set(hashes)) == 2, "Cada reenvío debe generar un hash distinto"
    otp = db_session.query(OtpCita).order_by(OtpCita.id.desc()).first()
    otp.creada_en = ahora_utc_naive() - timedelta(minutes=5)
    db_session.commit()
    excedente = cliente.post(
        f"/citas/{hora['id']}/reenviar-codigo", headers=auth(token_paciente)
    )
    assert excedente.status_code == 429


def test_estado_otp_para_la_app(
    cliente, crear_cupo, token_paciente, db_session, codigo_fijo
):
    _, hora = _reservar(cliente, crear_cupo, token_paciente)
    estado = cliente.get(
        f"/citas/{hora['id']}/estado-otp", headers=auth(token_paciente)
    ).json()
    assert estado["estado"] == EstadoHora.PENDIENTE_OTP.value
    assert estado["canal"] == "EMAIL"
    assert estado["intentos_restantes"] == 3
    assert "propuesta" in estado["mensaje"].lower() or "código" in estado["mensaje"].lower()


def test_otp_ambos_canales_envia_correo_y_sms(
    cliente, crear_cupo, token_paciente, db_session, codigo_fijo, monkeypatch
):
    """OTP_CANAL=AMBOS: un mismo código sale por correo y por SMS."""
    paciente = db_session.query(Usuario).filter_by(rut="11111111-1").one()
    paciente.email = "ana@ejemplo.cl"
    paciente.celular = "+56911112222"
    db_session.commit()

    monkeypatch.setattr(services.settings, "otp_canal", "AMBOS")
    enviados: list[dict] = []
    monkeypatch.setattr(services, "enviar", lambda *a, **kw: enviados.append(kw))

    _, hora = _reservar(cliente, crear_cupo, token_paciente)

    assert [e["canal"] for e in enviados] == ["EMAIL", "SMS"]
    assert enviados[0]["destinatario"] == "ana@ejemplo.cl"
    assert enviados[1]["destinatario"] == "+56911112222"
    assert all(e["codigo"] == codigo_fijo for e in enviados)
    assert db_session.query(OtpCita).one().canal == "AMBOS"
    estado = cliente.get(
        f"/citas/{hora['id']}/estado-otp", headers=auth(token_paciente)
    ).json()
    assert estado["canal"] == "AMBOS"


def test_gateway_webhook_recibe_destinatario(db_session, monkeypatch):
    """El proveedor real necesita saber a qué correo/teléfono entregar el código."""
    from app import notifications

    capturado: dict = {}

    class RespuestaFalsa:
        def raise_for_status(self) -> None:
            return None

    def post_falso(url, json, timeout):
        capturado["url"] = url
        capturado["json"] = json
        return RespuestaFalsa()

    monkeypatch.setattr(notifications.httpx, "post", post_falso)
    monkeypatch.setattr(notifications.get_settings(), "notification_backend", "webhook")
    monkeypatch.setattr(
        notifications.get_settings(), "notification_webhook_url", "https://gateway.local/send"
    )

    notifications.enviar(
        db_session,
        1,
        "codigo_confirmacion",
        "Te enviamos un código por correo.",
        canal="EMAIL",
        codigo="123456",
        destinatario="ana@ejemplo.cl",
    )

    assert capturado["url"] == "https://gateway.local/send"
    assert capturado["json"]["destinatario"] == "ana@ejemplo.cl"
    assert capturado["json"]["codigo"] == "123456"


def test_sync_no_permite_confirmar_sin_codigo(
    cliente, crear_cupo, token_paciente, db_session, codigo_fijo
):
    cupo = crear_cupo(cupo_en_horas(26))
    lote = {
        "solicitudes": [
            {
                "client_request_id": "otp-sync-0001",
                "operacion": "reservar_hora",
                "payload": {"motivo": "Control general", "cupo_id": cupo.id},
            }
        ]
    }
    primera = cliente.post("/sync/solicitudes", json=lote, headers=auth(token_paciente))
    assert primera.status_code == 200
    hora_id = primera.json()[0]["datos"]["id"]

    sin_codigo = cliente.post(
        "/sync/solicitudes",
        json={
            "solicitudes": [
                {
                    "client_request_id": "otp-sync-0002",
                    "operacion": "confirmar_hora",
                    "payload": {"hora_id": hora_id},
                }
            ]
        },
        headers=auth(token_paciente),
    )
    assert sin_codigo.json()[0]["estado"] == "CONFLICTO"
    assert "RF-12" in sin_codigo.json()[0]["mensaje"]

    con_codigo = cliente.post(
        "/sync/solicitudes",
        json={
            "solicitudes": [
                {
                    "client_request_id": "otp-sync-0003",
                    "operacion": "confirmar_hora_codigo",
                    "payload": {"hora_id": hora_id, "codigo": codigo_fijo},
                }
            ]
        },
        headers=auth(token_paciente),
    )
    assert con_codigo.json()[0]["estado"] == "PROCESADA"
    assert db_session.get(HoraMedica, hora_id).estado == EstadoHora.CONFIRMADA
