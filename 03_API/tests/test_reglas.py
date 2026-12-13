"""REG-02, REG-03, REG-04, CA-05.4 e idempotencia (HU-02, HU-04, HU-06)."""

from datetime import timedelta

from conftest import auth, cupo_en_horas, rut_valido

from app.models import Cupo, EstadoCupo, EstadoHora, HoraMedica


def test_reg02_rechaza_menos_de_12_horas(cliente, crear_cupo, token_paciente):
    cupo = crear_cupo(cupo_en_horas(6))
    respuesta = cliente.post(
        "/citas",
        json={"motivo": "Control general", "cupo_id": cupo.id},
        headers=auth(token_paciente),
    )
    assert respuesta.status_code == 400
    assert "REG-02" in respuesta.json()["detail"]


def test_ca054_12_a_24h_solo_confirmacion(cliente, crear_cupo, token_paciente):
    cupo = crear_cupo(cupo_en_horas(18))
    respuesta = cliente.post(
        "/citas",
        json={"motivo": "Control general", "cupo_id": cupo.id},
        headers=auth(token_paciente),
    )
    assert respuesta.status_code == 201, respuesta.text
    assert respuesta.json()["recordatorio_en"] is None

    lejano = crear_cupo(cupo_en_horas(30))
    respuesta2 = cliente.post(
        "/citas",
        json={"motivo": "Control anual", "cupo_id": lejano.id},
        headers=auth(token_paciente),
    )
    assert respuesta2.status_code == 201
    assert respuesta2.json()["recordatorio_en"] is not None


def test_idempotencia_no_duplica_cita(cliente, crear_cupo, token_paciente, db_session):
    cupo = crear_cupo(cupo_en_horas(26))
    headers = {**auth(token_paciente), "Idempotency-Key": "offline-abc-123"}
    cuerpo = {"motivo": "Control general", "cupo_id": cupo.id}

    primera = cliente.post("/citas", json=cuerpo, headers=headers)
    segunda = cliente.post("/citas", json=cuerpo, headers=headers)
    assert primera.status_code == 201
    assert segunda.status_code == 200
    assert segunda.json()["id"] == primera.json()["id"]
    assert db_session.query(HoraMedica).count() == 1


def test_reg03_aviso_libera_cupo_y_deja_estado(cliente, crear_cupo, token_paciente, db_session):
    cupo = crear_cupo(cupo_en_horas(30))
    reserva = cliente.post(
        "/citas",
        json={"motivo": "Control general", "cupo_id": cupo.id},
        headers=auth(token_paciente),
    )
    assert reserva.status_code == 201
    hora_id = reserva.json()["id"]

    # Simula que la hora ya está próxima (REG-03: menos de 2 h).
    momento = cupo_en_horas(1)
    cupo.fecha = momento.date()
    cupo.hora_inicio = momento.strftime("%H:%M")
    db_session.commit()

    aviso = cliente.post(
        f"/citas/{hora_id}/inasistencia",
        json={"motivo": "Imposibilidad de asistir"},
        headers=auth(token_paciente),
    )
    assert aviso.status_code == 201, aviso.text

    detalle = cliente.get(f"/citas/{hora_id}", headers=auth(token_paciente)).json()
    assert detalle["estado"] == EstadoHora.INASISTENCIA_AVISADA.value
    assert detalle["aviso_inasistencia"] is True
    db_session.refresh(cupo)
    assert cupo.estado == EstadoCupo.DISPONIBLE


def test_reg03_cancelar_a_menos_de_2h(cliente, crear_cupo, token_paciente, db_session):
    cupo = crear_cupo(cupo_en_horas(30))
    reserva = cliente.post(
        "/citas",
        json={"motivo": "Control general", "cupo_id": cupo.id},
        headers=auth(token_paciente),
    )
    hora_id = reserva.json()["id"]
    momento = cupo_en_horas(1)
    cupo.fecha = momento.date()
    cupo.hora_inicio = momento.strftime("%H:%M")
    db_session.commit()

    cancelacion = cliente.post(
        f"/citas/{hora_id}/cancelar", headers=auth(token_paciente)
    )
    assert cancelacion.status_code == 409
    assert "REG-03" in cancelacion.json()["detail"]


def test_reg04_maximo_cinco_representados(cliente, token_paciente):
    for i in range(1, 6):
        respuesta = cliente.post(
            "/representados",
            json={
                "rut": rut_valido(f"1000000{i}"),
                "nombres": f"Representado {i}",
                "apellidos": "Demo",
                "parentesco": "Hijo/a",
            },
            headers=auth(token_paciente),
        )
        assert respuesta.status_code == 201, respuesta.text

    excedente = cliente.post(
        "/representados",
        json={
            "rut": rut_valido("10000006"),
            "nombres": "Sexto",
            "apellidos": "Demo",
        },
        headers=auth(token_paciente),
    )
    assert excedente.status_code == 409
    assert "REG-04" in excedente.json()["detail"]
