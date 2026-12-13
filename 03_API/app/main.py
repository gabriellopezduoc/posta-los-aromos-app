"""Punto de entrada FastAPI de MediApp Los Aromos.

Arranque: ``uvicorn main:app --reload`` (el main.py raíz reedita esta app).
Documentación interactiva: /docs y /redoc.
"""

from __future__ import annotations

import logging
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.config import get_settings
from app.database import engine, get_db, init_db
from app.routers import (
    admin,
    agenda,
    auditoria,
    auth,
    citas,
    clinico,
    horas,
    info,
    notificaciones,
    reportes,
    sync,
    usuarios,
)
from app.workers.scheduler import detener_scheduler, iniciar_scheduler

settings = get_settings()
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("mediapp")


@asynccontextmanager
async def lifespan(_: FastAPI):
    init_db()
    iniciar_scheduler()
    try:
        yield
    finally:
        detener_scheduler()


app = FastAPI(
    title="MediApp Los Aromos API",
    description=(
        "Prototipo de API para la posta rural. Incluye registro con padrón simulado, "
        "agenda de cupos, citas con reglas REG-01..04, sincronización offline "
        "idempotente, notificaciones simuladas, derivaciones, reportes y auditoría."
    ),
    version="0.1.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=[o.strip() for o in settings.cors_origins.split(",")],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.exception_handler(Exception)
async def error_no_controlado(request: Request, exc: Exception) -> JSONResponse:
    """Evita filtrar stack traces y deja constancia en el log."""
    logger.exception("Error no controlado en %s: %s", request.url.path, exc)
    return JSONResponse(status_code=500, content={"detail": "Error interno del servidor"})


@app.get("/", tags=["Salud"])
def raiz() -> dict:
    return {
        "mensaje": "API de MediApp Los Aromos en línea",
        "docs": "/docs",
        "zona_horaria": settings.timezone,
    }


@app.get("/health", tags=["Salud"])
def health() -> dict:
    return {"estado": "OK", "version": "0.1.0"}


@app.get("/test-db", tags=["Salud"])
def test_db(db: Session = Depends(get_db)) -> dict:
    """Compatibilidad con el smoke test original."""
    try:
        resultado = db.execute(text("SELECT nombre FROM roles")).fetchall()
        return {"conexion": "Exitosa", "roles_encontrados": [fila[0] for fila in resultado]}
    except Exception as exc:
        return {"conexion": "Fallida", "error": str(exc)}


# Orden: rutas específicas antes que las parametrizadas dentro de cada router.
for router in (
    auth.router,
    usuarios.router,
    admin.router,
    auditoria.router,
    agenda.router,
    citas.router,
    horas.router,
    sync.router,
    notificaciones.router,
    clinico.router,
    reportes.router,
    info.router,
):
    app.include_router(router)
