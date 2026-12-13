"""Manejo de zona horaria America/Santiago y reglas temporales (REG-02, REG-03, HU-05)."""

from __future__ import annotations

from datetime import date, datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo

from app.config import get_settings

ZONA = ZoneInfo(get_settings().timezone)


def ahora_local() -> datetime:
    """Hora actual en Chile (con horario de verano)."""
    return datetime.now(ZONA)


def ahora_utc_naive() -> datetime:
    """UTC sin tzinfo para columnas DateTime actuales."""
    return datetime.now(timezone.utc).replace(tzinfo=None)


def local_a_utc_naive(valor: datetime) -> datetime:
    if valor.tzinfo is None:
        valor = valor.replace(tzinfo=ZONA)
    return valor.astimezone(timezone.utc).replace(tzinfo=None)


def utc_naive_a_local(valor: datetime) -> datetime:
    return valor.replace(tzinfo=timezone.utc).astimezone(ZONA)


def momento_cupo(fecha: date, hora_inicio: str) -> datetime:
    """Fecha + hora en hora local de Chile."""
    hora, minuto = (int(parte) for parte in hora_inicio.split(":"))
    return datetime.combine(fecha, time(hora, minuto), tzinfo=ZONA)


def momento_cupo_utc(fecha: date, hora_inicio: str) -> datetime:
    return local_a_utc_naive(momento_cupo(fecha, hora_inicio))


def horas_para(momento_local: datetime) -> float:
    return (momento_local - ahora_local()).total_seconds() / 3600


def dentro_de_ventana(momento_local: datetime, horas: int) -> bool:
    """True si quedan al menos `horas` para el momento."""
    return horas_para(momento_local) >= horas


def sumar_horas_utc(valor_utc_naive: datetime, horas: int) -> datetime:
    return valor_utc_naive + timedelta(hours=horas)
