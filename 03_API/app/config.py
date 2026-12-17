"""Configuración central. Lee .env o usa valores seguros para desarrollo local."""

from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

RAIZ = Path(__file__).resolve().parent.parent


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=str(RAIZ / ".env"),
        env_file_encoding="utf-8",
        extra="ignore",
    )

    # Base de datos. En producción apuntar al pooler de Supabase.
    database_url: str = "sqlite:///./mediapp.db"

    # Siembra automática: por defecto solo en SQLite local. En Supabase se
    # aplican los sql/*.sql revisados y se siembra de forma explícita.
    auto_seed: bool | None = None

    # Seguridad
    secret_key: str = "cambiar-esta-clave-en-produccion"
    algorithm: str = "HS256"
    access_token_expire_minutes: int = 60

    # CORS (app móvil / panel web)
    cors_origins: str = "*"

    # Notificaciones (R5): "log" o "webhook".
    notification_backend: str = "log"
    notification_webhook_url: str | None = None

    # RF-12: confirmación con código OTP (correo/SMS)
    otp_longitud: int = 6
    otp_vigencia_minutos: int = 10
    otp_max_intentos: int = 3
    otp_max_reenvios: int = 2
    otp_reenvio_minutos: int = 1
    otp_canal: str = "EMAIL"  # EMAIL, SMS o AMBOS; el gateway se configura aparte
    # Solo para demostraciones locales explícitas (run_demo.ps1). En producción
    # debe permanecer sin configurar para usar códigos aleatorios.
    otp_demo_code: str | None = None

    # Recordatorios y controles periódicos
    reminder_hours_before: int = 24
    reminder_tolerance_minutes: int = 15
    scheduler_interval_seconds: int = 60

    # Reglas de negocio y contexto
    timezone: str = "America/Santiago"
    require_padron: bool = True
    max_representados: int = 5
    antelacion_minima_horas: int = 12
    cancelacion_minima_horas: int = 2


@lru_cache
def get_settings() -> Settings:
    return Settings()
