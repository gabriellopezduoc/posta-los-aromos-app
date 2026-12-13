"""HU-10: reporte de asistencia en JSON, CSV o PDF.

El PDF incluye la comparación de la asistencia global contra la línea base
del 33 % definida para el proyecto (T-10.4).
"""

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

# Línea base de asistencia del proyecto (HU-10 / T-10.4).
LINEA_BASE_ASISTENCIA = 33.0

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


def _pdf(
    filas: list[dict],
    fecha_desde: date | None,
    fecha_hasta: date | None,
) -> Response:
    """HU-10 (T-10.3): PDF descargable con tabla y comparación vs línea base."""
    from reportlab.lib import colors
    from reportlab.lib.pagesizes import A4
    from reportlab.lib.styles import getSampleStyleSheet
    from reportlab.platypus import (
        Paragraph,
        SimpleDocTemplate,
        Spacer,
        Table,
        TableStyle,
    )

    buffer = io.BytesIO()
    documento = SimpleDocTemplate(
        buffer,
        pagesize=A4,
        leftMargin=36,
        rightMargin=36,
        topMargin=36,
        bottomMargin=36,
        title="Reporte de asistencia - MediApp Los Aromos (HU-10)",
    )
    estilos = getSampleStyleSheet()
    elementos = [
        Paragraph("MediApp Los Aromos - Reporte de asistencia (HU-10)", estilos["Title"]),
        Spacer(1, 12),
        Paragraph(
            "Rango: "
            f"{fecha_desde.isoformat() if fecha_desde else 'sin fecha inicial'} a "
            f"{fecha_hasta.isoformat() if fecha_hasta else 'sin fecha final'}",
            estilos["Normal"],
        ),
        Paragraph(f"Generado: {date.today().isoformat()}", estilos["Normal"]),
        Spacer(1, 16),
    ]

    encabezado = [
        "Profesional",
        "Reservadas",
        "Atendidas",
        "Canceladas",
        "Inasistencias",
        "Total",
        "% asistencia",
    ]
    datos = [encabezado]
    for fila in filas:
        datos.append(
            [
                str(fila["profesional"]),
                str(fila["reservadas"]),
                str(fila["atendidas"]),
                str(fila["canceladas"]),
                str(fila["inasistencias"]),
                str(fila["total"]),
                f"{fila['porcentaje_asistencia']:.2f}%",
            ]
        )
    if not filas:
        datos.append(["Sin datos en el rango", "", "", "", "", "", ""])

    tabla = Table(datos, repeatRows=1)
    tabla.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#E8EEF4")),
                ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                ("FONTSIZE", (0, 0), (-1, -1), 9),
                ("ALIGN", (1, 0), (-1, -1), "RIGHT"),
                ("GRID", (0, 0), (-1, -1), 0.25, colors.HexColor("#B0BEC5")),
                ("TOPPADDING", (0, 0), (-1, -1), 4),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
            ]
        )
    )
    elementos.append(tabla)
    elementos.append(Spacer(1, 20))

    total = sum(f["total"] for f in filas)
    atendidas = sum(f["atendidas"] for f in filas)
    global_pct = (atendidas * 100 / total) if total else 0.0
    comparacion = (
        "sobre"
        if global_pct >= LINEA_BASE_ASISTENCIA
        else "bajo"
    )
    elementos.append(
        Paragraph(
            f"Asistencia global: {global_pct:.2f}% ({atendidas} de {total} horas). "
            f"Comparacion con la linea base del proyecto del "
            f"{LINEA_BASE_ASISTENCIA:.0f}%: la asistencia esta {comparacion} "
            "de la linea base (T-10.4).",
            estilos["Normal"],
        )
    )

    documento.build(elementos)
    return Response(
        content=buffer.getvalue(),
        media_type="application/pdf",
        headers={
            "Content-Disposition": 'attachment; filename="asistencia.pdf"'
        },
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
    if formato.lower() == "pdf":
        desde = date.fromisoformat(fecha_desde) if fecha_desde else None
        hasta = date.fromisoformat(fecha_hasta) if fecha_hasta else None
        return _pdf(filas, desde, hasta)
    return filas


@router.get("/asistencia.csv", response_class=Response)
def asistencia_csv(
    fecha_desde: str | None = None,
    fecha_hasta: str | None = None,
    _: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> Response:
    return _csv(_calcular(db, fecha_desde, fecha_hasta))


@router.get("/asistencia.pdf", response_class=Response)
def asistencia_pdf(
    fecha_desde: str | None = None,
    fecha_hasta: str | None = None,
    _: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> Response:
    """HU-10 (T-10.3): descarga directa del reporte en PDF."""
    desde = date.fromisoformat(fecha_desde) if fecha_desde else None
    hasta = date.fromisoformat(fecha_hasta) if fecha_hasta else None
    return _pdf(_calcular(db, fecha_desde, fecha_hasta), desde, hasta)
