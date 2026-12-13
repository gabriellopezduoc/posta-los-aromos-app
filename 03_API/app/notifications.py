"""Motor de notificaciones (R5, R9, R11).

Dos backends:
  * "log" (por defecto): deja constancia en la tabla notificaciones y en el log.
  * "webhook": envía un POST JSON a NOTIFICATION_WEBHOOK_URL (ej. pasarela
    SMS/push propia). Si falla, la notificación se guarda como FALLIDA.
Así se puede cambiar a Firebase Cloud Messaging o Twilio sin tocar la lógica.
"""

from __future__ import annotations

import logging

import httpx
from sqlalchemy.orm import Session

from app.config import get_settings
from app.models import Notificacion

logger = logging.getLogger("mediapp.notificaciones")


def enviar(
    db: Session,
    usuario_id: int | None,
    tipo: str,
    mensaje: str,
    hora_id: int | None = None,
    canal: str = "PUSH",
    codigo: str | None = None,
    destinatario: str | None = None,
) -> Notificacion:
    """Envía una notificación.

    ``destinatario`` es el correo o teléfono al que el gateway debe entregar el
    mensaje. ``codigo`` (RF-12) también viaja al gateway, pero **nunca** se
    escribe en el log ni en ``notificaciones.mensaje``: solo el destinatario
    debe verlo.
    """
    settings = get_settings()
    estado = "ENVIADA"

    if settings.notification_backend == "webhook" and settings.notification_webhook_url:
        try:
            payload = {
                "usuario_id": usuario_id,
                "hora_id": hora_id,
                "tipo": tipo,
                "canal": canal,
                "mensaje": mensaje,
            }
            if destinatario:
                payload["destinatario"] = destinatario
            if codigo is not None:
                payload["codigo"] = codigo
            respuesta = httpx.post(
                settings.notification_webhook_url,
                json=payload,
                timeout=5.0,
            )
            respuesta.raise_for_status()
        except Exception as exc:  # noqa: BLE001 - la BD conserva el historial
            estado = "FALLIDA"
            logger.warning("No se pudo enviar notificación webhook: %s", exc)
    else:
        logger.info(
            "[%s] usuario=%s hora=%s canal=%s :: %s",
            tipo,
            usuario_id,
            hora_id,
            canal,
            mensaje,
        )

    nota = Notificacion(
        usuario_id=usuario_id,
        hora_id=hora_id,
        canal=canal,
        tipo=tipo,
        mensaje=mensaje,
        estado=estado,
    )
    db.add(nota)
    db.flush()
    return nota
