"""Tareas en segundo plano: recordatorios 24 h y cola diferida (HU-05, RNF-01)."""

from __future__ import annotations

import logging

from apscheduler.schedulers.background import BackgroundScheduler

from app.config import get_settings
from app.database import SessionLocal
from app.scheduling import ZONA
from app.services import procesar_recordatorios, procesar_solicitudes_diferidas

logger = logging.getLogger("mediapp.scheduler")
settings = get_settings()
_scheduler: BackgroundScheduler | None = None


def ejecutar_ciclo() -> None:
    """Un ciclo completo usando su propia sesión (los workers no comparten BD)."""
    db = SessionLocal()
    try:
        procesar_recordatorios(db)
        procesar_solicitudes_diferidas(db)
    except Exception:  # noqa: BLE001 - un fallo no debe detener el scheduler
        logger.exception("Error en el ciclo de tareas programadas")
        db.rollback()
    finally:
        db.close()


def iniciar_scheduler() -> None:
    global _scheduler
    if _scheduler is not None and _scheduler.running:
        return
    _scheduler = BackgroundScheduler(timezone=ZONA)
    _scheduler.add_job(
        ejecutar_ciclo,
        trigger="interval",
        seconds=settings.scheduler_interval_seconds,
        id="mediapp_ciclo",
        replace_existing=True,
        max_instances=1,
    )
    _scheduler.start()
    logger.info("Scheduler iniciado cada %s s (zona %s)", settings.scheduler_interval_seconds, ZONA)


def detener_scheduler() -> None:
    global _scheduler
    if _scheduler is not None and _scheduler.running:
        _scheduler.shutdown(wait=False)
        logger.info("Scheduler detenido")
    _scheduler = None
