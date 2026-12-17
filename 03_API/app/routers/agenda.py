"""HU-03 / HU-07A: catálogos, plantillas y cupos."""

from datetime import date, datetime, timedelta

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.audit import registrar
from app.database import get_db
from app.models import (
    Cupo,
    EstadoCupo,
    Especialidad,
    PlantillaAgenda,
    Profesional,
    Rol,
    Usuario,
)
from app.schemas import (
    BloquearCupoIn,
    CupoOut,
    CuposPuntualesIn,
    EspecialidadIn,
    EspecialidadOut,
    GenerarCuposIn,
    PlantillaIn,
    PlantillaOut,
    ProfesionalIn,
    ProfesionalOut,
)
from app.security import require_roles
from app.services import consultar_cupos, generar_cupos

router = APIRouter(prefix="/agenda", tags=["Agenda y cupos"])


def _auditar(db: Session, usuario: Usuario, request: Request, accion: str, entidad: str, entidad_id: int) -> None:
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion=accion,
        entidad=entidad,
        entidad_id=entidad_id,
        ip=request.client.host if request.client else None,
    )


# --------------------------------------------------------------------------- #
# Catálogos
# --------------------------------------------------------------------------- #
@router.post(
    "/especialidades",
    response_model=EspecialidadOut,
    status_code=status.HTTP_201_CREATED,
)
def crear_especialidad(
    datos: EspecialidadIn,
    request: Request,
    usuario: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> Especialidad:
    existe = db.scalar(select(Especialidad).where(Especialidad.nombre == datos.nombre))
    if existe is not None:
        raise HTTPException(status_code=409, detail="La especialidad ya existe")
    especialidad = Especialidad(nombre=datos.nombre, descripcion=datos.descripcion)
    db.add(especialidad)
    db.flush()
    _auditar(db, usuario, request, "CREAR_ESPECIALIDAD", "especialidades", especialidad.id)
    db.commit()
    db.refresh(especialidad)
    return especialidad


@router.get("/especialidades", response_model=list[EspecialidadOut])
def listar_especialidades(db: Session = Depends(get_db)) -> list[Especialidad]:
    return list(db.scalars(select(Especialidad).order_by(Especialidad.nombre)).all())


@router.post(
    "/profesionales", response_model=ProfesionalOut, status_code=status.HTTP_201_CREATED
)
def crear_profesional(
    datos: ProfesionalIn,
    request: Request,
    usuario: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> Profesional:
    if datos.especialidad_id is not None and db.get(Especialidad, datos.especialidad_id) is None:
        raise HTTPException(status_code=404, detail="Especialidad no encontrada")
    profesional = Profesional(**datos.model_dump())
    db.add(profesional)
    db.flush()
    _auditar(db, usuario, request, "CREAR_PROFESIONAL", "profesionales", profesional.id)
    db.commit()
    db.refresh(profesional)
    return profesional


@router.get("/profesionales", response_model=list[ProfesionalOut])
def listar_profesionales(db: Session = Depends(get_db)) -> list[Profesional]:
    return list(db.scalars(select(Profesional).where(Profesional.activo.is_(True))).all())


# --------------------------------------------------------------------------- #
# Plantillas y generación de cupos
# --------------------------------------------------------------------------- #
@router.post(
    "/plantillas", response_model=PlantillaOut, status_code=status.HTTP_201_CREATED
)
def crear_plantilla(
    datos: PlantillaIn,
    request: Request,
    usuario: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> PlantillaAgenda:
    if db.get(Profesional, datos.profesional_id) is None:
        raise HTTPException(status_code=404, detail="Profesional no encontrado")
    if datos.hora_fin <= datos.hora_inicio:
        raise HTTPException(status_code=400, detail="hora_fin debe ser mayor a hora_inicio")
    plantilla = PlantillaAgenda(**datos.model_dump())
    db.add(plantilla)
    db.flush()
    _auditar(db, usuario, request, "CREAR_PLANTILLA", "plantillas_agenda", plantilla.id)
    db.commit()
    db.refresh(plantilla)
    return plantilla


@router.get("/plantillas", response_model=list[PlantillaOut])
def listar_plantillas(db: Session = Depends(get_db)) -> list[PlantillaAgenda]:
    return list(db.scalars(select(PlantillaAgenda).where(PlantillaAgenda.activo.is_(True))).all())


@router.post("/cupos/generar")
def generar(
    datos: GenerarCuposIn,
    request: Request,
    usuario: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> dict:
    try:
        creados = generar_cupos(db, datos.fecha_desde, datos.fecha_hasta, datos.profesional_id)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc))
    _auditar(
        db,
        usuario,
        request,
        "GENERAR_CUPOS",
        "cupos",
        0,
    )
    db.commit()
    return {"cupos_creados": creados}


@router.post("/cupos/puntuales")
def generar_cupos_puntuales(
    datos: CuposPuntualesIn,
    request: Request,
    usuario: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> dict:
    """Crea cupos solo en las fechas indicadas, sin alterar plantillas semanales."""
    profesional = db.get(Profesional, datos.profesional_id)
    if profesional is None or not profesional.activo:
        raise HTTPException(status_code=404, detail="Profesional no encontrado o inactivo")

    inicio = datetime.strptime(datos.hora_inicio, "%H:%M")
    fin = datetime.strptime(datos.hora_fin, "%H:%M")
    if fin <= inicio:
        raise HTTPException(status_code=400, detail="hora_fin debe ser mayor a hora_inicio")

    duracion = timedelta(minutes=datos.duracion_minutos)
    creados = 0
    existentes = 0
    for fecha in sorted(set(datos.fechas)):
        actual = inicio
        while actual + duracion <= fin:
            hora_fin = actual + duracion
            hora_inicio_texto = actual.strftime("%H:%M")
            hora_fin_texto = hora_fin.strftime("%H:%M")
            existente = db.scalar(
                select(Cupo).where(
                    Cupo.profesional_id == datos.profesional_id,
                    Cupo.fecha == fecha,
                    Cupo.hora_inicio == hora_inicio_texto,
                )
            )
            if existente is not None:
                existentes += 1
            else:
                db.add(
                    Cupo(
                        profesional_id=datos.profesional_id,
                        fecha=fecha,
                        hora_inicio=hora_inicio_texto,
                        hora_fin=hora_fin_texto,
                        estado=EstadoCupo.DISPONIBLE,
                    )
                )
                creados += 1
            actual = hora_fin

    db.flush()
    _auditar(
        db,
        usuario,
        request,
        "GENERAR_CUPOS_PUNTUALES",
        "cupos",
        0,
    )
    db.commit()
    return {
        "cupos_creados": creados,
        "cupos_ya_existentes": existentes,
        "fechas": [f.isoformat() for f in sorted(set(datos.fechas))],
    }


@router.get("/cupos", response_model=list[CupoOut])
def consultar(
    profesional_id: int | None = None,
    especialidad_id: int | None = None,
    fecha: date | None = None,
    solo_disponibles: bool = True,
    db: Session = Depends(get_db),
) -> list[Cupo]:
    return consultar_cupos(db, profesional_id, especialidad_id, fecha, solo_disponibles)


@router.patch("/cupos/{cupo_id}/bloquear", response_model=CupoOut)
def bloquear(
    cupo_id: int,
    request: Request,
    _datos: BloquearCupoIn | None = None,
    usuario: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> Cupo:
    cupo = db.get(Cupo, cupo_id)
    if cupo is None:
        raise HTTPException(status_code=404, detail="Cupo no encontrado")
    if cupo.estado == EstadoCupo.RESERVADO:
        raise HTTPException(status_code=409, detail="No se puede bloquear un cupo reservado")
    cupo.estado = EstadoCupo.BLOQUEADO
    _auditar(db, usuario, request, "BLOQUEAR_CUPO", "cupos", cupo.id)
    db.commit()
    db.refresh(cupo)
    return cupo


@router.patch("/cupos/{cupo_id}/liberar", response_model=CupoOut)
def liberar(
    cupo_id: int,
    request: Request,
    usuario: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> Cupo:
    cupo = db.get(Cupo, cupo_id)
    if cupo is None:
        raise HTTPException(status_code=404, detail="Cupo no encontrado")
    cupo.estado = EstadoCupo.DISPONIBLE
    _auditar(db, usuario, request, "LIBERAR_CUPO", "cupos", cupo.id)
    db.commit()
    db.refresh(cupo)
    return cupo
