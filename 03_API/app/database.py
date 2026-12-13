"""Motor de base de datos, sesiones e inicialización idempotente.

En local se usa SQLite por defecto (definido en .env.example). En Supabase se
apunta el pooler mediante DATABASE_URL; las tablas ya existen y este módulo
solo agrega catálogos/datos demo que falten.
"""

from __future__ import annotations

from sqlalchemy import create_engine
from sqlalchemy.orm import Session, sessionmaker

from app.config import get_settings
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
settings = get_settings()

_connect_args = (
    {"check_same_thread": False}
    if settings.database_url.startswith("sqlite")
    else {}
)

engine = create_engine(
    settings.database_url,
    connect_args=_connect_args,
    pool_pre_ping=not settings.database_url.startswith("sqlite"),
    future=True,
)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine, class_=Session)

# RUTs válidos del padrón simulado (REG-01).
RUTS_PADRON = [
    ("12345678-5", "Admin", "Los Aromos"),
    ("11111111-1", "Ana", "Pérez"),
    ("22222222-2", "Carlos", "Ruiz"),
    ("33333333-3", "Familiar", "Demo"),
    ("87654321-4", "María", "González"),
    ("76543210-3", "José", "Muñoz"),
]

USUARIOS_DEMO = [
    # rut, nombres, apellidos, celular, password, rol
    ("12345678-5", "Admin", "Los Aromos", "+56911111111", "admin123", Rol.ADMIN),
    ("11111111-1", "Ana", "Pérez", "+56922222222", "paciente123", Rol.PACIENTE),
    ("22222222-2", "Carlos", "Ruiz", "+56933333333", "salud123", Rol.SALUD),
    ("33333333-3", "Familiar", "Demo", "+56944444444", "familiar123", Rol.FAMILIAR),
]


def _seed_roles(db: Session) -> None:
    for rol in Rol:
        if db.query(RolCatalogo).filter(RolCatalogo.nombre == rol.value).first() is None:
            db.add(RolCatalogo(nombre=rol.value))


def _seed_padron(db: Session) -> None:
    for rut, nombres, apellidos in RUTS_PADRON:
        if db.query(Padron).filter(Padron.rut == rut).first() is None:
            db.add(Padron(rut=rut, nombres=nombres, apellidos=apellidos, vigente=True))


def _seed_usuarios(db: Session) -> None:
    # Import diferido para evitar ciclo security -> database -> security.
    from app.security import hash_password

    for rut, nombres, apellidos, celular, password, rol in USUARIOS_DEMO:
        if db.query(Usuario).filter(Usuario.rut == rut).first() is None:
            db.add(
                Usuario(
                    rut=rut,
                    nombres=nombres,
                    apellidos=apellidos,
                    celular=celular,
                    password_hash=hash_password(password),
                    rol=rol,
                    inscripcion_vigente=True,
                    activo=True,
                )
            )


def _seed_agenda(db: Session) -> None:
    especialidad = db.query(Especialidad).filter(Especialidad.nombre == "Medicina general").first()
    if especialidad is None:
        especialidad = Especialidad(
            nombre="Medicina general", descripcion="Atención primaria en la posta rural"
        )
        db.add(especialidad)
        db.flush()

    profesional = db.query(Profesional).filter(Profesional.nombre == "Dra. Elisa Muñoz").first()
    if profesional is None:
        profesional = Profesional(
            nombre="Dra. Elisa Muñoz",
            tipo=TipoProfesional.MEDICO,
            especialidad_id=especialidad.id,
            activo=True,
        )
        db.add(profesional)
        db.flush()

    if db.query(PlantillaAgenda).filter(PlantillaAgenda.profesional_id == profesional.id).first() is None:
        db.add(
            PlantillaAgenda(
                profesional_id=profesional.id,
                dia_semana=0,  # lunes
                hora_inicio="08:00",
                hora_fin="12:00",
                duracion_minutos=30,
                activo=True,
            )
        )
    if db.query(RondaMedica).filter(RondaMedica.nombre == "Ronda sector El Almendro").first() is None:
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


def _seed_cupos(db: Session) -> None:
    """Genera dos semanas de cupos para que el prototipo tenga agenda visible."""
    from datetime import timedelta

    from app.scheduling import ahora_local
    from app.services import generar_cupos

    hoy = ahora_local().date()
    if db.query(Cupo).count() == 0:
        generar_cupos(db, hoy, hoy + timedelta(days=14))


def _seed_info(db: Session) -> None:
    if db.query(InfoPosta).first() is None:
        db.add(
            InfoPosta(
                nombre="Posta Rural Los Aromos",
                direccion="Sector Central, Los Aromos",
                telefono="+56 2 1234 5678",
                email="posta@losaromos.cl",
                horario="Lunes a viernes, 08:00 a 17:00",
                descripcion="Atención primaria de salud para la comuna rural de Los Aromos.",
                latitud=-33.4489,
                longitud=-70.6693,
                activo=True,
            )
        )
    contactos = [
        ("SAMU", "131", "Emergencias médicas", 1),
        ("Bomberos", "132", "Incendios y rescate", 2),
        ("Carabineros", "133", "Seguridad pública", 3),
    ]
    for nombre, telefono, descripcion, orden in contactos:
        if db.query(ContactoEmergencia).filter(ContactoEmergencia.telefono == telefono).first() is None:
            db.add(
                ContactoEmergencia(
                    nombre=nombre, telefono=telefono, descripcion=descripcion, orden=orden
                )
            )


def init_db() -> None:
    """Crea tablas faltantes. Siembra solo en local o si AUTO_SEED=true."""
    Base.metadata.create_all(bind=engine)

    local = settings.database_url.startswith("sqlite")
    debe_sembrar = settings.auto_seed if settings.auto_seed is not None else local
    if not debe_sembrar:
        return

    with SessionLocal() as db:
        # SessionLocal usa autoflush=False: sin estos flush las semillas
        # dependientes (agenda -> cupos) no ven las filas recién agregadas.
        _seed_roles(db)
        db.flush()
        _seed_padron(db)
        db.flush()
        _seed_usuarios(db)
        db.flush()
        _seed_agenda(db)
        db.flush()
        _seed_cupos(db)
        _seed_info(db)
        db.commit()


def get_db():
    """Dependencia de FastAPI: entrega una sesión y siempre la cierra."""
    db = SessionLocal()
    try:
        yield db
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()
