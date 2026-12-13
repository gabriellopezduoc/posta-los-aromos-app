"""HU-11: información de la posta, rondas médicas y contactos de emergencia."""

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import ContactoEmergencia, InfoPosta, RondaMedica
from app.schemas import ContactoEmergenciaOut, InfoPostaOut, RondaMedicaOut

router = APIRouter(prefix="/info", tags=["Información pública"])


@router.get("/posta", response_model=InfoPostaOut)
def info_posta(db: Session = Depends(get_db)) -> InfoPosta:
    info = db.scalar(select(InfoPosta).where(InfoPosta.activo.is_(True)))
    if info is None:
        raise HTTPException(status_code=404, detail="Información no disponible")
    return info


@router.get("/rondas", response_model=list[RondaMedicaOut])
def rondas(db: Session = Depends(get_db)) -> list[RondaMedica]:
    return list(
        db.scalars(
            select(RondaMedica)
            .where(RondaMedica.activo.is_(True))
            .order_by(RondaMedica.dia_semana, RondaMedica.hora_inicio)
        ).all()
    )


@router.get("/emergencias", response_model=list[ContactoEmergenciaOut])
def emergencias(db: Session = Depends(get_db)) -> list[ContactoEmergencia]:
    return list(
        db.scalars(
            select(ContactoEmergencia)
            .where(ContactoEmergencia.activo.is_(True))
            .order_by(ContactoEmergencia.orden)
        ).all()
    )
