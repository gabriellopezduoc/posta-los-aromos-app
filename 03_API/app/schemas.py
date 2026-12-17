"""Esquemas Pydantic (validación de entrada / salida de la API)."""

from __future__ import annotations

from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field

from app.models import (
    EstadoDerivacion,
    EstadoHora,
    EstadoSolicitud,
    Rol,
    TipoProfesional,
)


class ORMBase(BaseModel):
    model_config = ConfigDict(from_attributes=True)


# --------------------------------------------------------------------------- #
# Autenticación
# --------------------------------------------------------------------------- #
class RegistroIn(BaseModel):
    rut: str = Field(..., min_length=8, max_length=12, description="RUT con o sin puntos/guion")
    nombres: str = Field(..., min_length=2, max_length=120)
    apellidos: str = Field(..., min_length=2, max_length=120)
    celular: str = Field(..., min_length=8, max_length=20)
    email: str | None = Field(default=None, max_length=150)
    password: str = Field(..., min_length=6, max_length=100)


class LoginIn(BaseModel):
    rut: str
    password: str


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    rol: Rol


# --------------------------------------------------------------------------- #
# Personas
# --------------------------------------------------------------------------- #
class UsuarioOut(ORMBase):
    id: int
    rut: str
    nombres: str
    apellidos: str
    celular: str
    email: str | None
    rol: Rol
    inscripcion_vigente: bool
    activo: bool
    created_at: datetime


class PadronOut(ORMBase):
    id: int
    rut: str
    nombres: str
    apellidos: str
    vigente: bool


class FamiliarIn(BaseModel):
    rut: str = Field(..., min_length=8, max_length=12)
    nombres: str = Field(..., min_length=2, max_length=120)
    apellidos: str = Field(..., min_length=2, max_length=120)
    fecha_nacimiento: date | None = None
    parentesco: str | None = Field(default=None, max_length=60)


class FamiliarOut(ORMBase):
    id: int
    tutor_id: int
    rut: str
    nombres: str
    apellidos: str
    fecha_nacimiento: date | None
    parentesco: str | None
    activo: bool


# --------------------------------------------------------------------------- #
# Agenda
# --------------------------------------------------------------------------- #
class EspecialidadIn(BaseModel):
    nombre: str = Field(..., min_length=2, max_length=120)
    descripcion: str | None = None


class EspecialidadOut(ORMBase):
    id: int
    nombre: str
    descripcion: str | None


class ProfesionalIn(BaseModel):
    nombre: str = Field(..., min_length=2, max_length=150)
    tipo: TipoProfesional = TipoProfesional.MEDICO
    especialidad_id: int | None = None


class ProfesionalOut(ORMBase):
    id: int
    nombre: str
    tipo: TipoProfesional
    especialidad_id: int | None
    activo: bool


class PlantillaIn(BaseModel):
    profesional_id: int
    dia_semana: int = Field(..., ge=0, le=6, description="0=lunes ... 6=domingo")
    hora_inicio: str = Field(..., pattern=r"^([01]\d|2[0-3]):[0-5]\d$")
    hora_fin: str = Field(..., pattern=r"^([01]\d|2[0-3]):[0-5]\d$")
    duracion_minutos: int = Field(default=30, ge=10, le=180)


class PlantillaOut(ORMBase):
    id: int
    profesional_id: int
    dia_semana: int
    hora_inicio: str
    hora_fin: str
    duracion_minutos: int
    activo: bool


class GenerarCuposIn(BaseModel):
    fecha_desde: date
    fecha_hasta: date
    profesional_id: int | None = None


class CuposPuntualesIn(BaseModel):
    """Generación de cupos para fechas concretas, sin crear recurrencia semanal."""

    profesional_id: int
    fechas: list[date] = Field(..., min_length=1, max_length=7)
    hora_inicio: str = Field(..., pattern=r"^([01]\d|2[0-3]):[0-5]\d$")
    hora_fin: str = Field(..., pattern=r"^([01]\d|2[0-3]):[0-5]\d$")
    duracion_minutos: int = Field(default=30, ge=10, le=180)


class CupoOut(ORMBase):
    id: int
    profesional_id: int
    fecha: date
    hora_inicio: str
    hora_fin: str
    estado: str


class BloquearCupoIn(BaseModel):
    motivo: str | None = None


# --------------------------------------------------------------------------- #
# Citas / horas médicas
# --------------------------------------------------------------------------- #
class HoraCreateIn(BaseModel):
    motivo: str = Field(..., min_length=3)
    cupo_id: int | None = None
    profesional_id: int | None = None
    especialidad_id: int | None = None
    fecha: date | None = None
    hora_desde: str | None = Field(default=None, pattern=r"^([01]\d|2[0-3]):[0-5]\d$")
    familiar_id: int | None = None
    client_request_id: str | None = Field(
        default=None, max_length=120, description="ID estable generado por el cliente offline"
    )


class ReprogramarIn(BaseModel):
    cupo_id: int
    client_request_id: str | None = None


class InasistenciaIn(BaseModel):
    motivo: str | None = None
    client_request_id: str | None = None


class HoraOut(ORMBase):
    id: int
    cupo_id: int | None
    paciente_id: int
    familiar_id: int | None
    profesional_id: int
    motivo: str
    estado: EstadoHora
    creada_en: datetime
    confirmada_en: datetime | None = None
    recordatorio_en: datetime | None
    aviso_inasistencia: bool
    fecha: date | None = None
    hora_inicio: str | None = None


class ConfirmarCodigoIn(BaseModel):
    codigo: str = Field(
        ..., min_length=4, max_length=10, pattern=r"^\d+$", description="Código OTP recibido"
    )


class OtpEstadoOut(BaseModel):
    hora_id: int
    estado: EstadoHora
    canal: str | None = None
    expira_en: datetime | None = None
    intentos_restantes: int = 0
    reenvios_restantes: int = 0
    mensaje: str | None = None


class ReenviarCodigoOut(BaseModel):
    hora_id: int
    canal: str
    mensaje: str
    expira_en: datetime


class AlternativaOut(BaseModel):
    cupo_id: int
    profesional: str
    fecha: date
    hora_inicio: str
    especialidad: str | None = None


class IdempotenciaOut(ORMBase):
    id: int
    clave: str
    operacion: str
    creada_en: datetime


# --------------------------------------------------------------------------- #
# Sincronización offline (HU-04B / RNF-01)
# --------------------------------------------------------------------------- #
class SyncSolicitudIn(BaseModel):
    client_request_id: str = Field(..., min_length=4, max_length=120)
    operacion: str = Field(..., min_length=2, max_length=60)
    payload: dict


class SyncLoteIn(BaseModel):
    solicitudes: list[SyncSolicitudIn] = Field(..., min_length=1, max_length=200)


class SyncResultadoOut(BaseModel):
    client_request_id: str
    estado: EstadoSolicitud
    codigo: int | None = None
    mensaje: str | None = None
    datos: dict | None = None
    alternativas: list[AlternativaOut] = Field(default_factory=list)
    idempotente: bool = False


# --------------------------------------------------------------------------- #
# Notificaciones
# --------------------------------------------------------------------------- #
class NotificacionOut(ORMBase):
    id: int
    usuario_id: int | None
    hora_id: int | None
    canal: str
    tipo: str
    mensaje: str
    estado: str
    enviada_en: datetime


# --------------------------------------------------------------------------- #
# Seguimiento clínico
# --------------------------------------------------------------------------- #
class DerivacionIn(BaseModel):
    centro_destino: str = Field(..., min_length=2, max_length=180)
    motivo: str = Field(..., min_length=3)
    hora_id: int | None = None
    familiar_id: int | None = None
    client_request_id: str | None = None


class DerivacionUpdateIn(BaseModel):
    estado: EstadoDerivacion
    observaciones: str | None = None
    client_request_id: str | None = None


class DerivacionOut(ORMBase):
    id: int
    hora_id: int | None
    usuario_id: int
    familiar_id: int | None
    centro_destino: str
    motivo: str
    estado: EstadoDerivacion
    observaciones: str | None
    solicitada_en: datetime
    confirmada_en: datetime | None
    atendida_en: datetime | None


class ControlIn(BaseModel):
    tipo: str = Field(..., min_length=2, max_length=80)
    periodicidad_dias: int = Field(default=90, ge=1, le=730)
    proxima_fecha: date
    familiar_id: int | None = None
    profesional_id: int | None = None
    client_request_id: str | None = None


class ControlOut(ORMBase):
    id: int
    usuario_id: int
    familiar_id: int | None
    tipo: str
    periodicidad_dias: int
    proxima_fecha: date
    activo: bool
    notificado_en: datetime | None


# --------------------------------------------------------------------------- #
# Administración, auditoría, reportes e información pública
# --------------------------------------------------------------------------- #
class RolOut(ORMBase):
    id: int
    nombre: str


class CambiarRolIn(BaseModel):
    rol: Rol


class AuditoriaOut(ORMBase):
    id: int
    fecha_hora: datetime
    usuario_id: int | None
    usuario_rut: str | None
    accion: str
    entidad: str
    entidad_id: str | None
    detalles: str | None
    ip: str | None


class ReporteFila(BaseModel):
    profesional: str
    reservadas: int
    atendidas: int
    canceladas: int
    inasistencias: int
    total: int
    porcentaje_asistencia: float


class InfoPostaOut(ORMBase):
    id: int
    nombre: str
    direccion: str | None
    telefono: str | None
    email: str | None
    horario: str | None
    descripcion: str | None
    latitud: float | None
    longitud: float | None


class RondaMedicaOut(ORMBase):
    id: int
    nombre: str
    profesional_id: int | None
    dia_semana: int | None
    hora_inicio: str | None
    hora_fin: str | None
    comuna: str | None
    sector: str | None


class ContactoEmergenciaOut(ORMBase):
    id: int
    nombre: str
    telefono: str
    descripcion: str | None
    orden: int
