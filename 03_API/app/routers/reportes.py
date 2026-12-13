"""HU-10: reporte de asistencia en JSON o CSV (PDF en iteración posterior)."""

import csv
import io
from datetime import date

from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Rol, Usuario
from app.schemas import ReporteFila
from app.security import require_roles
from app.services import reporte_asistencia

router = APIRouter(prefix="/reportes", tags=["Reportes"])

CAMPOS = [
    "profesional",
    "reservadas",
    "atendidas",
    "canceladas",
    "inasistencias",
    "total",
    "porcentaje_asistencia",
]


def _calcular(db: Session, fecha_desde: str | None, fecha_hasta: str | None) -> list[dict]:
    desde = date.fromisoformat(fecha_desde) if fecha_desde else None
    hasta = date.fromisoformat(fecha_hasta) if fecha_hasta else None
    return reporte_asistencia(db, desde, hasta)


def _csv(filas: list[dict]) -> Response:
    buffer = io.StringIO()
    escritor = csv.DictWriter(buffer, fieldnames=CAMPOS)
    escritor.writeheader()
    escritor.writerows(filas)
    return Response(
        content=buffer.getvalue(),
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": 'attachment; filename="asistencia.csv"'},
    )


@router.get("/asistencia", response_model=list[ReporteFila])
def asistencia(
    fecha_desde: str | None = None,
    fecha_hasta: str | None = None,
    formato: str = "json",
    _: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
):
    filas = _calcular(db, fecha_desde, fecha_hasta)
    if formato.lower() == "csv":
        return _csv(filas)
    return filas


@router.get("/asistencia.csv", response_class=Response)
def asistencia_csv(
    fecha_desde: str | None = None,
    fecha_hasta: str | None = None,
    _: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> Response:
    return _csv(_calcular(db, fecha_desde, fecha_hasta))
