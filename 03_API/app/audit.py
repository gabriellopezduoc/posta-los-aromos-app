"""Registro de auditoría inalterable (RNF-05)."""

from __future__ import annotations

from sqlalchemy.orm import Session

from app.models import AuditLog
from app.scheduling import ahora_utc_naive


def registrar(
    db: Session,
    *,
    usuario_id: int | None,
    usuario_rut: str | None,
    accion: str,
    entidad: str,
    entidad_id: int | str | None = None,
    detalles: dict | None = None,
    ip: str | None = None,
) -> AuditLog:
    import json

    entrada = AuditLog(
        fecha_hora=ahora_utc_naive(),
        usuario_id=usuario_id,
        usuario_rut=usuario_rut,
        accion=accion,
        entidad=entidad,
        entidad_id=str(entidad_id) if entidad_id is not None else None,
        detalles=json.dumps(detalles, ensure_ascii=False) if detalles else None,
        ip=ip,
    )
    db.add(entrada)
    db.flush()
    return entrada
