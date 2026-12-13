"""RNF-05: consulta del registro de auditoría (solo ADMIN)."""

from datetime import datetime

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import AuditLog, Rol, Usuario
from app.schemas import AuditoriaOut
from app.security import get_current_user, require_roles

router = APIRouter(prefix="/auditoria", tags=["Auditoría"])


@router.get("", response_model=list[AuditoriaOut])
def listar_auditoria(
    desde: datetime | None = None,
    hasta: datetime | None = None,
    accion: str | None = None,
    limite: int = 200,
    _: Usuario = Depends(require_roles(Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> list[AuditLog]:
    consulta = select(AuditLog)
    if desde is not None:
        consulta = consulta.where(AuditLog.fecha_hora >= desde)
    if hasta is not None:
        consulta = consulta.where(AuditLog.fecha_hora <= hasta)
    if accion:
        consulta = consulta.where(AuditLog.accion == accion)
    return list(db.scalars(consulta.order_by(AuditLog.fecha_hora.desc()).limit(limite)).all())
