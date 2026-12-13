"""HU-05: historial de notificaciones (contrato listo para FCM/SMS)."""

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Notificacion, Rol, Usuario
from app.schemas import NotificacionOut
from app.security import get_current_user, require_roles

router = APIRouter(prefix="/notificaciones", tags=["Notificaciones"])


@router.get("", response_model=list[NotificacionOut])
def listar_notificaciones(
    usuario: Usuario = Depends(get_current_user), db: Session = Depends(get_db)
) -> list[Notificacion]:
    consulta = select(Notificacion)
    if usuario.rol not in (Rol.SALUD, Rol.ADMIN):
        consulta = consulta.where(Notificacion.usuario_id == usuario.id)
    return list(
        db.scalars(consulta.order_by(Notificacion.enviada_en.desc()).limit(200)).all()
    )
