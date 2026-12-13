"""HU-08 / HU-09: derivaciones (simulación CESFAM) y controles periódicos."""

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import ControlPeriodico, Derivacion, Rol, Usuario
from app.schemas import (
    ControlIn,
    ControlOut,
    DerivacionIn,
    DerivacionOut,
    DerivacionUpdateIn,
)
from app.security import get_current_user, require_roles
from app.services import actualizar_derivacion, crear_control, crear_derivacion

router = APIRouter(tags=["Seguimiento clínico"])


@router.post(
    "/derivaciones", response_model=DerivacionOut, status_code=status.HTTP_201_CREATED
)
def solicitar_derivacion(
    datos: DerivacionIn,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Derivacion:
    return crear_derivacion(db, usuario, datos)


@router.get("/derivaciones/mias", response_model=list[DerivacionOut])
def mis_derivaciones(
    usuario: Usuario = Depends(get_current_user), db: Session = Depends(get_db)
) -> list[Derivacion]:
    return list(
        db.scalars(
            select(Derivacion)
            .where(Derivacion.usuario_id == usuario.id)
            .order_by(Derivacion.solicitada_en.desc())
        ).all()
    )


@router.patch("/derivaciones/{derivacion_id}/estado", response_model=DerivacionOut)
def cambiar_estado_derivacion(
    derivacion_id: int,
    datos: DerivacionUpdateIn,
    _: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> Derivacion:
    derivacion = db.get(Derivacion, derivacion_id)
    if derivacion is None:
        raise HTTPException(status_code=404, detail="Derivación no encontrada")
    return actualizar_derivacion(db, derivacion, datos.estado, datos.observaciones)


@router.post("/controles", response_model=ControlOut, status_code=status.HTTP_201_CREATED)
def crear_control_periodico(
    datos: ControlIn,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ControlPeriodico:
    return crear_control(db, usuario, datos)


@router.get("/controles", response_model=list[ControlOut])
def listar_controles(
    usuario: Usuario = Depends(get_current_user), db: Session = Depends(get_db)
) -> list[ControlPeriodico]:
    return list(
        db.scalars(
            select(ControlPeriodico)
            .where(ControlPeriodico.usuario_id == usuario.id, ControlPeriodico.activo.is_(True))
            .order_by(ControlPeriodico.proxima_fecha)
        ).all()
    )
