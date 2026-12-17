"""HU-07B, HU-10, HU-11, RNF-05: admin, reportes, información y auditoría."""

from datetime import date, timedelta

from conftest import auth, cupo_en_horas

from app.models import EstadoDerivacion


def test_roles_y_cambio_de_rol(cliente, db_session, token_admin):
    roles = cliente.get("/admin/roles", headers=auth(token_admin))
    assert roles.status_code == 200
    assert {r["nombre"] for r in roles.json()} == {
        "PACIENTE", "FAMILIAR", "SALUD", "ADMIN"
    }

    from app.models import Usuario

    paciente = db_session.query(Usuario).filter(Usuario.rut == "11111111-1").first()
    cambio = cliente.patch(
        f"/admin/usuarios/{paciente.id}/rol",
        json={"rol": "SALUD"},
        headers=auth(token_admin),
    )
    assert cambio.status_code == 200
    assert cambio.json()["rol"] == "SALUD"


def test_reportes_json_y_csv(cliente, crear_cupo, token_paciente, token_salud, token_admin):
    cupo = crear_cupo(cupo_en_horas(30))
    cliente.post(
        "/citas",
        json={"motivo": "Control general", "cupo_id": cupo.id},
        headers=auth(token_paciente),
    )

    json_resp = cliente.get("/reportes/asistencia", headers=auth(token_salud))
    assert json_resp.status_code == 200
    assert json_resp.json()
    assert "porcentaje_asistencia" in json_resp.json()[0]

    csv_resp = cliente.get("/reportes/asistencia?formato=csv", headers=auth(token_admin))
    assert csv_resp.status_code == 200
    assert "text/csv" in csv_resp.headers["content-type"]
    assert "profesional" in csv_resp.text

    csv_directo = cliente.get("/reportes/asistencia.csv", headers=auth(token_admin))
    assert csv_directo.status_code == 200


def test_reporte_pdf(cliente, crear_cupo, token_paciente, token_salud, token_admin):
    cupo = crear_cupo(cupo_en_horas(30))
    cliente.post(
        "/citas",
        json={"motivo": "Control general", "cupo_id": cupo.id},
        headers=auth(token_paciente),
    )

    pdf_directo = cliente.get("/reportes/asistencia.pdf", headers=auth(token_admin))
    assert pdf_directo.status_code == 200
    assert "application/pdf" in pdf_directo.headers["content-type"]
    assert pdf_directo.content.startswith(b"%PDF")
    assert len(pdf_directo.content) > 500

    pdf_param = cliente.get(
        "/reportes/asistencia?formato=pdf", headers=auth(token_salud)
    )
    assert pdf_param.status_code == 200
    assert pdf_param.content.startswith(b"%PDF")

    sin_permiso = cliente.get(
        "/reportes/asistencia.pdf", headers=auth(token_paciente)
    )
    assert sin_permiso.status_code == 403


def test_auditoria_registra_acciones(cliente, crear_cupo, token_paciente, token_admin):
    cupo = crear_cupo(cupo_en_horas(30))
    cliente.post(
        "/citas",
        json={"motivo": "Control general", "cupo_id": cupo.id},
        headers=auth(token_paciente),
    )
    auditoria = cliente.get("/auditoria", headers=auth(token_admin))
    assert auditoria.status_code == 200
    assert any(f["accion"] == "RESERVAR_HORA" for f in auditoria.json())

    sin_permiso = cliente.get("/auditoria", headers=auth(token_paciente))
    assert sin_permiso.status_code == 403


def test_info_publica(cliente):
    assert cliente.get("/info/posta").status_code == 200
    assert cliente.get("/info/rondas").json()
    assert any(c["telefono"] == "131" for c in cliente.get("/info/emergencias").json())


def test_derivacion_transicion_invalida(cliente, token_paciente, token_salud):
    creada = cliente.post(
        "/derivaciones",
        json={"centro_destino": "CESFAM Los Aromos", "motivo": "Evaluación especialista"},
        headers=auth(token_paciente),
    )
    assert creada.status_code == 201
    derivacion_id = creada.json()["id"]

    invalida = cliente.patch(
        f"/derivaciones/{derivacion_id}/estado",
        json={"estado": "ATENDIDA"},
        headers=auth(token_salud),
    )
    assert invalida.status_code == 409

    valida = cliente.patch(
        f"/derivaciones/{derivacion_id}/estado",
        json={"estado": "CONFIRMADA"},
        headers=auth(token_salud),
    )
    assert valida.status_code == 200
    assert valida.json()["estado"] == EstadoDerivacion.CONFIRMADA.value


def test_generar_cupos_puntuales_no_crea_recurrencia_ni_duplica(
    cliente, token_admin
):
    profesional = cliente.get("/agenda/profesionales").json()[0]
    fechas = [
        (date.today() + timedelta(days=20)).isoformat(),
        (date.today() + timedelta(days=21)).isoformat(),
    ]
    datos = {
        "profesional_id": profesional["id"],
        "fechas": fechas,
        "hora_inicio": "08:00",
        "hora_fin": "12:00",
        "duracion_minutos": 30,
    }

    primera = cliente.post(
        "/agenda/cupos/puntuales",
        json=datos,
        headers=auth(token_admin),
    )
    assert primera.status_code == 200
    assert primera.json()["cupos_creados"] == 16
    assert primera.json()["cupos_ya_existentes"] == 0

    segunda = cliente.post(
        "/agenda/cupos/puntuales",
        json=datos,
        headers=auth(token_admin),
    )
    assert segunda.status_code == 200
    assert segunda.json()["cupos_creados"] == 0
    assert segunda.json()["cupos_ya_existentes"] == 16

    for fecha in fechas:
        consulta = cliente.get(
            f"/agenda/cupos?fecha={fecha}&solo_disponibles=true",
            headers=auth(token_admin),
        )
        assert consulta.status_code == 200
        assert len(consulta.json()) == 8
        assert {c["estado"] for c in consulta.json()} == {"DISPONIBLE"}
