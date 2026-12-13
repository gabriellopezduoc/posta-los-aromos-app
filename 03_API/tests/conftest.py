"""Fixtures comunes: base SQLite en memoria, datos demo y clientes HTTP."""

from __future__ import annotations

from datetime import datetime, timedelta

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import get_db
from app.main import app
from app.models import (
    Base,
    ContactoEmergencia,
    Cupo,
    Especialidad,
    InfoPosta,
    Padron,
    PlantillaAgenda,
    Profesional,
    Rol,
    RolCatalogo,
    RondaMedica,
    TipoProfesional,
    Usuario,
)
from app.scheduling import ahora_local
from app.security import create_access_token, hash_password

RUTS_PADRON = ["12345678-5", "11111111-1", "22222222-2", "33333333-3", "87654321-4", "76543210-3"]


def rut_valido(cuerpo: str) -> str:
    """Genera el dígito verificador de un RUT de prueba."""
    suma = 0
    factor = 2
    for caracter in reversed(cuerpo):
        suma += int(caracter) * factor
        factor = 2 if factor == 7 else factor + 1
    resto = 11 - (suma % 11)
    dv = "0" if resto == 11 else "K" if resto == 10 else str(resto)
    return f"{cuerpo}-{dv}"


def sembrar(db) -> None:
    for rol in Rol:
        db.add(RolCatalogo(nombre=rol.value))
    for rut in RUTS_PADRON:
        db.add(Padron(rut=rut, nombres="Demo", apellidos="Padrón", vigente=True))

    usuarios = [
        ("12345678-5", "Admin", Rol.ADMIN, "admin123"),
        ("11111111-1", "Ana", Rol.PACIENTE, "paciente123"),
        ("22222222-2", "Carlos", Rol.SALUD, "salud123"),
        ("33333333-3", "Familiar", Rol.FAMILIAR, "familiar123"),
    ]
    for rut, nombres, rol, password in usuarios:
        db.add(
            Usuario(
                rut=rut,
                nombres=nombres,
                apellidos="Demo",
                celular="+56900000000",
                password_hash=hash_password(password),
                rol=rol,
                inscripcion_vigente=True,
                activo=True,
            )
        )

    especialidad = Especialidad(nombre="Medicina general", descripcion="Atención primaria")
    db.add(especialidad)
    db.flush()
    profesional = Profesional(
        nombre="Dra. Elisa Muñoz",
        tipo=TipoProfesional.MEDICO,
        especialidad_id=especialidad.id,
        activo=True,
    )
    db.add(profesional)
    db.flush()
    db.add(
        PlantillaAgenda(
            profesional_id=profesional.id,
            dia_semana=0,
            hora_inicio="08:00",
            hora_fin="12:00",
            duracion_minutos=30,
            activo=True,
        )
    )
    db.add(
        RondaMedica(
            nombre="Ronda sector El Almendro",
            profesional_id=profesional.id,
            dia_semana=2,
            hora_inicio="09:00",
            hora_fin="13:00",
            comuna="Los Aromos",
            sector="El Almendro",
            activo=True,
        )
    )
    db.add(
        InfoPosta(
            nombre="Posta Rural Los Aromos",
            direccion="Sector Central",
            telefono="+56 2 1234 5678",
            activo=True,
        )
    )
    db.add(
        ContactoEmergencia(nombre="SAMU", telefono="131", descripcion="Emergencias", orden=1)
    )
    db.commit()


@pytest.fixture()
def db_session():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
        future=True,
    )
    Base.metadata.create_all(bind=engine)
    Session = sessionmaker(bind=engine, autocommit=False, autoflush=False)
    db = Session()
    sembrar(db)
    yield db
    db.close()


@pytest.fixture()
def cliente(db_session):
    def _override():
        yield db_session

    app.dependency_overrides[get_db] = _override
    # Sin context manager: no ejecutamos lifespan (init_db apuntaría al engine real).
    yield TestClient(app)
    app.dependency_overrides.clear()


@pytest.fixture()
def profesional_id(db_session) -> int:
    return db_session.query(Profesional).first().id


@pytest.fixture()
def crear_cupo(db_session, profesional_id):
    """Fábrica de cupos en una hora local concreta."""
    contador = {"n": 0}

    def _crear(momento_local: datetime) -> Cupo:
        contador["n"] += 1
        cupo = Cupo(
            profesional_id=profesional_id,
            fecha=momento_local.date(),
            hora_inicio=momento_local.strftime("%H:%M"),
            hora_fin=(momento_local + timedelta(minutes=30)).strftime("%H:%M"),
        )
        db_session.add(cupo)
        db_session.commit()
        db_session.refresh(cupo)
        return cupo

    return _crear


def cupo_en_horas(horas: int) -> datetime:
    """Momento local redondeado a la media hora más cercana hacia abajo."""
    momento = ahora_local() + timedelta(hours=horas)
    minuto = 0 if momento.minute < 30 else 30
    return momento.replace(minute=minuto, second=0, microsecond=0)


@pytest.fixture()
def token_paciente() -> str:
    return create_access_token({"sub": "11111111-1", "rol": "PACIENTE"})


@pytest.fixture()
def token_admin() -> str:
    return create_access_token({"sub": "12345678-5", "rol": "ADMIN"})


@pytest.fixture()
def token_salud() -> str:
    return create_access_token({"sub": "22222222-2", "rol": "SALUD"})


def auth(token: str) -> dict:
    return {"Authorization": f"Bearer {token}"}
