"""HU-04B / RNF-01: sincronización FIFO de solicitudes diferidas cifradas.

El cliente envía un lote con ``client_request_id`` estables. La API procesa en
orden de llegada, devuelve alternativas ante conflicto de cupo y guarda cada
respuesta como idempotente para que un reintento no duplique la operación.
"""

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Usuario
from app.schemas import SyncLoteIn, SyncResultadoOut
from app.security import get_current_user
from app.services import procesar_lote_sync

router = APIRouter(prefix="/sync", tags=["Sincronización offline"])


@router.post(
    "/solicitudes", response_model=list[SyncResultadoOut], status_code=status.HTTP_200_OK
)
def sincronizar(
    lote: SyncLoteIn,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[dict]:
    return procesar_lote_sync(db, usuario, lote.solicitudes)


@router.get("/estado")
def estado_sync(
    usuario: Usuario = Depends(get_current_user), db: Session = Depends(get_db)
) -> dict:
    from sqlalchemy import func, select

    from app.models import EstadoSolicitud, SolicitudDiferida

    filas = db.execute(
        select(SolicitudDiferida.estado, func.count(SolicitudDiferida.id))
        .where(SolicitudDiferida.usuario_id == usuario.id)
        .group_by(SolicitudDiferida.estado)
    ).all()
    return {
        "resumen": {estado.value if hasattr(estado, "value") else estado: total for estado, total in filas},
        "estado": "OK",
    }
