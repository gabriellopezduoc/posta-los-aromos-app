"""HU-01: registro con REG-01, login JWT y perfil."""

from conftest import auth, rut_valido

from app.models import Padron


def test_health_y_raiz(cliente):
    assert cliente.get("/health").json()["estado"] == "OK"
    assert "docs" in cliente.get("/").json()


def test_registro_login_y_perfil(cliente, db_session):
    rut = rut_valido("55555555")  # válido y distinto de los del padrón sembrado
    # Se agrega al padrón simulado para poder registrarse (REG-01).
    db_session.add(Padron(rut=rut, nombres="Nuevo", apellidos="Paciente", vigente=True))
    db_session.commit()

    respuesta = cliente.post(
        "/auth/registro",
        json={
            "rut": rut,
            "nombres": "Nuevo",
            "apellidos": "Paciente",
            "celular": "+56955555555",
            "password": "secreto123",
        },
    )
    assert respuesta.status_code == 201, respuesta.text
    assert respuesta.json()["rut"] == rut

    login = cliente.post("/auth/login", json={"rut": rut, "password": "secreto123"})
    assert login.status_code == 200, login.text
    token = login.json()["access_token"]

    perfil = cliente.get("/auth/me", headers=auth(token))
    assert perfil.status_code == 200
    assert perfil.json()["rut"] == rut


def test_registro_fuera_del_padron(cliente):
    rut = rut_valido("66666666")  # válido pero NO inscrito
    respuesta = cliente.post(
        "/auth/registro",
        json={
            "rut": rut,
            "nombres": "Sin",
            "apellidos": "Padron",
            "celular": "+56966666666",
            "password": "secreto123",
        },
    )
    assert respuesta.status_code == 403
    assert "padrón" in respuesta.json()["detail"]


def test_login_contraseña_incorrecta(cliente):
    respuesta = cliente.post(
        "/auth/login", json={"rut": "11111111-1", "password": "incorrecta"}
    )
    assert respuesta.status_code == 401
