"""Modelos ORM de MediApp Los Aromos mapeados al esquema real de Supabase.

Los nombres de atributos Python se conservan intactos para no modificar los
contratos de la API (routers, schemas y servicios). SQLAlchemy se encarga de
traducirlos a las tablas/columnas que ya existen en Supabase:

    Usuario.id      -> usuarios.id_usuario
    Cupo            -> bloques_horarios
    HoraMedica      -> citas
    Familiar        -> representados
    AuditLog        -> logs_auditoria
    ...

Las columnas que el esquema real no tiene se entregan como SQL complementario
en ``sql/*.sql`` (ver ``docs/mapeo_supabase.md``). Ese SQL NO se ejecuta desde
el agente: se aplica manualmente desde el Dashboard.

Trazabilidad (informe RQY1101):
  RF-01/HU-01  Usuario, Padron (REG-01)
  RF-02/HU-02  Familiar (REG-04)
  RF-03/HU-03  Especialidad / Profesional / PlantillaAgenda / Cupo
  RF-04/HU-04  HoraMedica (REG-02, REG-03, CA-05.4), Idempotencia
  RF-05/HU-05  Notificacion, HoraMedica.recordatorio_en
  RF-06/HU-06  HoraMedica (confirmar / reprogramar / cancelar / atendida)
  RF-07/HU-07  RolCatalogo, Usuario.rol, AuditLog (RNF-05)
  RF-08/HU-08  Derivacion (simulación CESFAM)
  RF-09/HU-09  ControlPeriodico
  RF-10/HU-10  se calcula en /reportes
  RF-11/HU-11  InfoPosta, RondaMedica, ContactoEmergencia
  RF-04/RNF-01/HU-04B  SolicitudDiferida (cola FIFO + idempotencia)
  RF-12/HU-04C  OtpCita, HoraMedica.confirmada_en (confirmación con código)
"""

from __future__ import annotations

import enum
from datetime import datetime, time as dt_time, timezone

from sqlalchemy import (
    Boolean,
    Date,
    DateTime,
    Enum as SAEnum,
    Float,
    ForeignKey,
    Index,
    Integer,
    String,
    Time,
    Text,
    TypeDecorator,
    UniqueConstraint,
    event,
    select,
)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship

from app.scheduling import ahora_utc_naive


# --------------------------------------------------------------------------- #
# Adaptadores de tipo (puente entre el esquema real y la API)
# --------------------------------------------------------------------------- #
class UTCNaive(TypeDecorator):
    """Expone ``timestamptz`` como datetime naive UTC.

    La API trabaja en UTC naive (ver ``app/scheduling.py``). Al guardar se
    adjunta UTC para que Postgres almacene el instante correcto; al leer se
    quita la zona horaria. En SQLite (tests) el valor ya es naive UTC.
    """

    impl = DateTime
    cache_ok = True

    def process_bind_param(self, value, dialect):
        if value is None:
            return None
        if value.tzinfo is None:
            return value.replace(tzinfo=timezone.utc)
        return value.astimezone(timezone.utc)

    def process_result_value(self, value, dialect):
        if value is None:
            return None
        if value.tzinfo is None:
            return value
        return value.astimezone(timezone.utc).replace(tzinfo=None)


class HoraStr(TypeDecorator):
    """Expone las columnas ``time`` de Postgres como strings ``"HH:MM"``.

    Al escribir se enlaza como ``time`` real: con ``impl = String`` el
    driver enviaba VARCHAR y Postgres rechazaba el INSERT
    (``DatatypeMismatch`` al generar cupos contra Supabase; en SQLite de
    tests no se notaba porque no hay tipado estricto).
    """

    impl = Time
    cache_ok = True

    def process_bind_param(self, value, dialect):
        if value is None:
            return None
        if isinstance(value, dt_time):
            return value
        if hasattr(value, "strftime"):
            return dt_time(value.hour, value.minute)
        return dt_time.fromisoformat(str(value)[:5])

    def process_result_value(self, value, dialect):
        if value is None:
            return None
        if hasattr(value, "strftime"):
            return value.strftime("%H:%M")
        return str(value)[:5]


class Base(DeclarativeBase):
    pass


# --------------------------------------------------------------------------- #
# Enumeraciones
# --------------------------------------------------------------------------- #
class Rol(str, enum.Enum):
    PACIENTE = "PACIENTE"
    FAMILIAR = "FAMILIAR"
    SALUD = "SALUD"
    ADMIN = "ADMIN"


class RolDB(TypeDecorator):
    """Guarda ``Rol`` en ``usuarios.id_rol`` (FK a roles).

    El SQL de seed inserta los roles con estos IDs fijos para que el mapeo sea
    determinista tanto en SQLite como en Supabase.
    """

    impl = Integer
    cache_ok = True
    _POR_ID = {1: Rol.PACIENTE, 2: Rol.FAMILIAR, 3: Rol.SALUD, 4: Rol.ADMIN}
    _POR_ROL = {rol: identificador for identificador, rol in _POR_ID.items()}

    def process_bind_param(self, value, dialect):
        if value is None:
            return None
        if isinstance(value, Rol):
            return self._POR_ROL[value]
        if isinstance(value, str):
            return self._POR_ROL[Rol(value.upper())]
        return int(value)

    def process_result_value(self, value, dialect):
        if value is None:
            return None
        return self._POR_ID.get(int(value), Rol.PACIENTE)


class TipoProfesional(str, enum.Enum):
    MEDICO = "MEDICO"
    TECNICO = "TECNICO"
    MATRONA = "MATRONA"
    ENFERMERO = "ENFERMERO"


class EstadoCupo(str, enum.Enum):
    DISPONIBLE = "DISPONIBLE"
    BLOQUEADO = "BLOQUEADO"
    RESERVADO = "RESERVADO"


class EstadoHora(str, enum.Enum):
    RESERVADA = "RESERVADA"
    # RF-12: cupo retenido, código enviado; aún NO es una reserva definitiva.
    PENDIENTE_OTP = "PENDIENTE_OTP"
    CONFIRMADA = "CONFIRMADA"
    CANCELADA = "CANCELADA"
    REPROGRAMADA = "REPROGRAMADA"
    INASISTENCIA = "INASISTENCIA"
    # REG-03: aviso con menos de 2 h. Libera el cupo y deja traza.
    INASISTENCIA_AVISADA = "INASISTENCIA_AVISADA"
    # RF-12: código expirado o 3 intentos fallidos; libera el cupo.
    PROPUESTA_VENCIDA = "PROPUESTA_VENCIDA"
    ATENDIDA = "ATENDIDA"


class EstadoDerivacion(str, enum.Enum):
    SOLICITADA = "SOLICITADA"
    CONFIRMADA = "CONFIRMADA"
    ATENDIDA = "ATENDIDA"
    RECHAZADA = "RECHAZADA"


class EstadoSolicitud(str, enum.Enum):
    PENDIENTE = "PENDIENTE"
    PROCESADA = "PROCESADA"
    CONFLICTO = "CONFLICTO"
    ERROR = "ERROR"


# Los estados se guardan como varchar (no ENUM nativo) para poder agregar
# INASISTENCIA_AVISADA sin ALTER TYPE.
def _texto_enum(enumeration):
    return SAEnum(enumeration, native_enum=False, validate_strings=False)


# --------------------------------------------------------------------------- #
# Catálogos, padrón simulado y personas
# --------------------------------------------------------------------------- #
class RolCatalogo(Base):
    __tablename__ = "roles"

    id: Mapped[int] = mapped_column("id_rol", Integer, primary_key=True)
    nombre: Mapped[str] = mapped_column(String(30), unique=True, nullable=False)


class Padron(Base):
    """REG-01: el padrón simulado son los pacientes del esquema real."""

    __tablename__ = "pacientes"

    id: Mapped[int] = mapped_column("id_paciente", Integer, primary_key=True)
    rut: Mapped[str] = mapped_column(String(12), unique=True, index=True, nullable=False)
    nombres: Mapped[str] = mapped_column("nombre", String(120), nullable=False)
    apellidos: Mapped[str] = mapped_column("apellido", String(120), nullable=False)
    vigente: Mapped[bool] = mapped_column(
        "inscripcion_activa", Boolean, default=True, nullable=False
    )
    created_at: Mapped[datetime] = mapped_column(
        "creado_en", UTCNaive, default=ahora_utc_naive
    )


class Usuario(Base):
    __tablename__ = "usuarios"

    id: Mapped[int] = mapped_column("id_usuario", Integer, primary_key=True)
    rut: Mapped[str] = mapped_column(String(12), unique=True, index=True, nullable=False)
    nombres: Mapped[str] = mapped_column(String(120), nullable=False, default="")
    apellidos: Mapped[str] = mapped_column(String(120), nullable=False, default="")
    celular: Mapped[str] = mapped_column("telefono", String(20), nullable=False)
    email: Mapped[str | None] = mapped_column(String(150), unique=True, nullable=True)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    rol: Mapped[Rol] = mapped_column(
        "id_rol", RolDB, ForeignKey("roles.id_rol"), default=Rol.PACIENTE, nullable=False
    )
    inscripcion_vigente: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    activo: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        "fecha_creacion", UTCNaive, default=ahora_utc_naive
    )

    familiares: Mapped[list[Familiar]] = relationship(back_populates="tutor")
    horas: Mapped[list[HoraMedica]] = relationship(
        back_populates="paciente", foreign_keys="HoraMedica.paciente_id"
    )
    derivaciones: Mapped[list[Derivacion]] = relationship(back_populates="usuario")
    controles: Mapped[list[ControlPeriodico]] = relationship(back_populates="usuario")
    notificaciones: Mapped[list[Notificacion]] = relationship(back_populates="usuario")


class Familiar(Base):
    __tablename__ = "representados"

    id: Mapped[int] = mapped_column("id_representado", Integer, primary_key=True)
    tutor_id: Mapped[int] = mapped_column(
        "id_cuidador", ForeignKey("usuarios.id_usuario"), nullable=False
    )
    # Alias de la columna real id_paciente (NOT NULL en Supabase).
    paciente_fk_id: Mapped[int] = mapped_column(
        "id_paciente", ForeignKey("pacientes.id_paciente"), nullable=False
    )
    rut: Mapped[str] = mapped_column(String(12), nullable=False, default="")
    nombres: Mapped[str] = mapped_column(String(120), nullable=False, default="")
    apellidos: Mapped[str] = mapped_column(String(120), nullable=False, default="")
    fecha_nacimiento: Mapped[Date | None] = mapped_column(Date, nullable=True)
    parentesco: Mapped[str] = mapped_column(String(60), nullable=False, default="")
    activo: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        "creado_en", UTCNaive, default=ahora_utc_naive
    )

    tutor: Mapped[Usuario] = relationship(back_populates="familiares")
    horas: Mapped[list[HoraMedica]] = relationship(back_populates="familiar")

    __table_args__ = (UniqueConstraint("id_cuidador", "rut", name="uq_familiar_tutor_rut"),)


# --------------------------------------------------------------------------- #
# Agenda
# --------------------------------------------------------------------------- #
class Especialidad(Base):
    __tablename__ = "especialidades"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    nombre: Mapped[str] = mapped_column(String(120), unique=True, nullable=False)
    descripcion: Mapped[str | None] = mapped_column(Text, nullable=True)

    profesionales: Mapped[list[Profesional]] = relationship(back_populates="especialidad")


class Profesional(Base):
    __tablename__ = "profesionales"

    id: Mapped[int] = mapped_column("id_profesional", Integer, primary_key=True)
    nombre: Mapped[str] = mapped_column(String(150), nullable=False)
    # Columnas reales NOT NULL que la API no usaba; se rellenan con defaults.
    apellido: Mapped[str] = mapped_column(String(120), nullable=False, default="")
    especialidad_txt: Mapped[str] = mapped_column(
        "especialidad", String(120), nullable=False, default="general"
    )
    tipo: Mapped[TipoProfesional] = mapped_column(
        _texto_enum(TipoProfesional), default=TipoProfesional.MEDICO, nullable=False
    )
    especialidad_id: Mapped[int | None] = mapped_column(
        ForeignKey("especialidades.id"), nullable=True
    )
    activo: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)

    especialidad: Mapped[Especialidad | None] = relationship(back_populates="profesionales")
    plantillas: Mapped[list[PlantillaAgenda]] = relationship(back_populates="profesional")
    cupos: Mapped[list[Cupo]] = relationship(back_populates="profesional")
    horas: Mapped[list[HoraMedica]] = relationship(back_populates="profesional")
    rondas: Mapped[list[RondaMedica]] = relationship(back_populates="profesional")


class PlantillaAgenda(Base):
    __tablename__ = "plantillas_agenda"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    profesional_id: Mapped[int] = mapped_column(
        ForeignKey("profesionales.id_profesional"), nullable=False
    )
    dia_semana: Mapped[int] = mapped_column(Integer, nullable=False)  # 0=lunes ... 6=domingo
    hora_inicio: Mapped[str] = mapped_column(HoraStr, nullable=False)  # "08:00"
    hora_fin: Mapped[str] = mapped_column(HoraStr, nullable=False)  # "12:00"
    duracion_minutos: Mapped[int] = mapped_column(Integer, default=30, nullable=False)
    activo: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)

    profesional: Mapped[Profesional] = relationship(back_populates="plantillas")


class Cupo(Base):
    """Cupo de agenda: tabla real ``bloques_horarios``."""

    __tablename__ = "bloques_horarios"

    id: Mapped[int] = mapped_column("id_bloque", Integer, primary_key=True)
    profesional_id: Mapped[int] = mapped_column(
        "id_profesional", ForeignKey("profesionales.id_profesional"), nullable=False
    )
    fecha: Mapped[Date] = mapped_column(Date, nullable=False, index=True)
    hora_inicio: Mapped[str] = mapped_column(HoraStr, nullable=False)
    hora_fin: Mapped[str] = mapped_column(HoraStr, nullable=False)
    estado: Mapped[EstadoCupo] = mapped_column(
        _texto_enum(EstadoCupo), default=EstadoCupo.DISPONIBLE, nullable=False
    )

    profesional: Mapped[Profesional] = relationship(back_populates="cupos")
    hora: Mapped[HoraMedica | None] = relationship(back_populates="cupo", uselist=False)

    __table_args__ = (
        UniqueConstraint("id_profesional", "fecha", "hora_inicio", name="uq_cupo"),
        Index("ix_cupos_fecha_estado", "fecha", "estado"),
    )


# --------------------------------------------------------------------------- #
# Atención
# --------------------------------------------------------------------------- #
class HoraMedica(Base):
    """Hora médica: tabla real ``citas``."""

    __tablename__ = "citas"

    id: Mapped[int] = mapped_column("id_cita", Integer, primary_key=True)
    cupo_id: Mapped[int | None] = mapped_column(
        "id_bloque", ForeignKey("bloques_horarios.id_bloque"), nullable=True
    )
    # id_solicitante es el usuario (dueño de la solicitud) en el esquema real.
    paciente_id: Mapped[int] = mapped_column(
        "id_solicitante", ForeignKey("usuarios.id_usuario"), nullable=False
    )
    # Alias de citas.id_paciente (NOT NULL, FK a pacientes).
    paciente_fk_id: Mapped[int] = mapped_column(
        "id_paciente", ForeignKey("pacientes.id_paciente"), nullable=False
    )
    familiar_id: Mapped[int | None] = mapped_column(
        ForeignKey("representados.id_representado"), nullable=True
    )
    profesional_id: Mapped[int] = mapped_column(
        ForeignKey("profesionales.id_profesional"), nullable=False
    )
    motivo: Mapped[str] = mapped_column("motivo_consulta", Text, nullable=False)
    estado: Mapped[EstadoHora] = mapped_column(
        _texto_enum(EstadoHora), default=EstadoHora.RESERVADA, nullable=False
    )
    notas: Mapped[str | None] = mapped_column(Text, nullable=True)
    creada_en: Mapped[datetime] = mapped_column(
        "fecha_agendamiento", UTCNaive, default=ahora_utc_naive
    )
    # RF-12: momento en que el usuario ingresó el código correctamente.
    confirmada_en: Mapped[datetime | None] = mapped_column(UTCNaive, nullable=True)
    reprogramada_en: Mapped[datetime | None] = mapped_column(UTCNaive, nullable=True)
    cancelada_en: Mapped[datetime | None] = mapped_column(UTCNaive, nullable=True)
    atendida_en: Mapped[datetime | None] = mapped_column(UTCNaive, nullable=True)
    # None => CA-05.4 (entre 12 h y 24 h): solo confirmación, sin recordatorio.
    recordatorio_en: Mapped[datetime | None] = mapped_column(UTCNaive, nullable=True)
    aviso_inasistencia: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)

    cupo: Mapped[Cupo | None] = relationship(back_populates="hora")
    paciente: Mapped[Usuario] = relationship(
        back_populates="horas", foreign_keys=[paciente_id]
    )
    familiar: Mapped[Familiar | None] = relationship(back_populates="horas")
    profesional: Mapped[Profesional] = relationship(back_populates="horas")
    derivaciones: Mapped[list[Derivacion]] = relationship(back_populates="hora")
    inasistencias: Mapped[list[InasistenciaAviso]] = relationship(back_populates="hora")
    notificaciones: Mapped[list[Notificacion]] = relationship(back_populates="hora")
    otps: Mapped[list[OtpCita]] = relationship(
        back_populates="hora", cascade="all, delete-orphan"
    )

    @property
    def fecha(self):
        """Fecha del cupo asociado (comodidad para la API)."""
        return self.cupo.fecha if self.cupo is not None else None

    @property
    def hora_inicio(self):
        return self.cupo.hora_inicio if self.cupo is not None else None


class InasistenciaAviso(Base):
    __tablename__ = "inasistencia_avisos"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    hora_id: Mapped[int] = mapped_column(ForeignKey("citas.id_cita"), nullable=False)
    usuario_id: Mapped[int] = mapped_column(ForeignKey("usuarios.id_usuario"), nullable=False)
    motivo: Mapped[str | None] = mapped_column(Text, nullable=True)
    avisada_en: Mapped[datetime] = mapped_column(UTCNaive, default=ahora_utc_naive)

    hora: Mapped[HoraMedica] = relationship(back_populates="inasistencias")


# --------------------------------------------------------------------------- #
# Seguimiento clínico (HU-08, HU-09)
# --------------------------------------------------------------------------- #
class Derivacion(Base):
    __tablename__ = "derivaciones"

    id: Mapped[int] = mapped_column("id_derivacion", Integer, primary_key=True)
    hora_id: Mapped[int | None] = mapped_column(ForeignKey("citas.id_cita"), nullable=True)
    usuario_id: Mapped[int] = mapped_column(ForeignKey("usuarios.id_usuario"), nullable=False)
    familiar_id: Mapped[int | None] = mapped_column(
        ForeignKey("representados.id_representado"), nullable=True
    )
    # Aliases de columnas reales NOT NULL.
    paciente_fk_id: Mapped[int] = mapped_column(
        "id_paciente", ForeignKey("pacientes.id_paciente"), nullable=False
    )
    profesional_origen_id: Mapped[int] = mapped_column(
        "id_profesional_origen", ForeignKey("profesionales.id_profesional"), nullable=False
    )
    centro_destino: Mapped[str] = mapped_column(
        "establecimiento_destino", String(180), nullable=False
    )
    especialidad_requerida: Mapped[str] = mapped_column(
        String(120), nullable=False, default="general"
    )
    motivo: Mapped[str] = mapped_column("diagnostico", Text, nullable=False)
    estado: Mapped[EstadoDerivacion] = mapped_column(
        _texto_enum(EstadoDerivacion), default=EstadoDerivacion.SOLICITADA, nullable=False
    )
    observaciones: Mapped[str | None] = mapped_column(Text, nullable=True)
    solicitada_en: Mapped[datetime] = mapped_column(
        "fecha_solicitud", UTCNaive, default=ahora_utc_naive
    )
    confirmada_en: Mapped[datetime | None] = mapped_column(UTCNaive, nullable=True)
    atendida_en: Mapped[datetime | None] = mapped_column(UTCNaive, nullable=True)

    hora: Mapped[HoraMedica | None] = relationship(back_populates="derivaciones")
    usuario: Mapped[Usuario] = relationship(back_populates="derivaciones")


class ControlPeriodico(Base):
    __tablename__ = "controles_cronicos"

    id: Mapped[int] = mapped_column("id_control", Integer, primary_key=True)
    usuario_id: Mapped[int] = mapped_column(ForeignKey("usuarios.id_usuario"), nullable=False)
    familiar_id: Mapped[int | None] = mapped_column(
        ForeignKey("representados.id_representado"), nullable=True
    )
    profesional_id: Mapped[int | None] = mapped_column(
        ForeignKey("profesionales.id_profesional"), nullable=True
    )
    paciente_fk_id: Mapped[int] = mapped_column(
        "id_paciente", ForeignKey("pacientes.id_paciente"), nullable=False
    )
    tipo: Mapped[str] = mapped_column("programa", String(80), nullable=False)
    periodicidad_dias: Mapped[int] = mapped_column(
        "frecuencia_dias", Integer, default=90, nullable=False
    )
    proxima_fecha: Mapped[Date] = mapped_column(Date, nullable=False)
    activo: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    notificado_en: Mapped[datetime | None] = mapped_column(UTCNaive, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        "creado_en", UTCNaive, default=ahora_utc_naive
    )

    usuario: Mapped[Usuario] = relationship(back_populates="controles")


# --------------------------------------------------------------------------- #
# Comunicaciones, idempotencia y modo diferido (HU-04B, RNF-01)
# --------------------------------------------------------------------------- #
class Notificacion(Base):
    __tablename__ = "notificaciones"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    usuario_id: Mapped[int | None] = mapped_column(
        ForeignKey("usuarios.id_usuario"), nullable=True
    )
    hora_id: Mapped[int | None] = mapped_column(ForeignKey("citas.id_cita"), nullable=True)
    canal: Mapped[str] = mapped_column(String(20), default="PUSH", nullable=False)
    tipo: Mapped[str] = mapped_column(String(40), nullable=False)
    mensaje: Mapped[str] = mapped_column(Text, nullable=False)
    estado: Mapped[str] = mapped_column(String(20), default="ENVIADA", nullable=False)
    enviada_en: Mapped[datetime] = mapped_column(UTCNaive, default=ahora_utc_naive)

    usuario: Mapped[Usuario | None] = relationship(back_populates="notificaciones")
    hora: Mapped[HoraMedica | None] = relationship(back_populates="notificaciones")


class Idempotencia(Base):
    """Evita duplicar operaciones reintentadas desde el SQLite cifrado offline."""

    __tablename__ = "idempotencia"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    # clave = "<usuario_id>:<Idempotency-Key|client_request_id>"
    clave: Mapped[str] = mapped_column(String(255), unique=True, index=True, nullable=False)
    usuario_id: Mapped[int] = mapped_column(ForeignKey("usuarios.id_usuario"), nullable=False)
    operacion: Mapped[str] = mapped_column(String(60), nullable=False)
    respuesta: Mapped[str] = mapped_column(Text, nullable=False)  # JSON
    creada_en: Mapped[datetime] = mapped_column(UTCNaive, default=ahora_utc_naive)


class SolicitudDiferida(Base):
    """Cola FIFO de operaciones recibidas sin conexión."""

    __tablename__ = "solicitudes_diferidas"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    usuario_id: Mapped[int] = mapped_column(ForeignKey("usuarios.id_usuario"), nullable=False)
    operacion: Mapped[str] = mapped_column(String(60), nullable=False)
    payload: Mapped[str] = mapped_column(Text, nullable=False)  # JSON
    client_request_id: Mapped[str | None] = mapped_column(String(120), nullable=True, index=True)
    estado: Mapped[EstadoSolicitud] = mapped_column(
        _texto_enum(EstadoSolicitud), default=EstadoSolicitud.PENDIENTE, nullable=False
    )
    respuesta: Mapped[str | None] = mapped_column(Text, nullable=True)
    intentos: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    procesada: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    error: Mapped[str | None] = mapped_column(Text, nullable=True)
    creada_en: Mapped[datetime] = mapped_column(UTCNaive, default=ahora_utc_naive)
    procesada_en: Mapped[datetime | None] = mapped_column(UTCNaive, nullable=True)


class OtpCita(Base):
    """RF-12: código de un solo uso que confirma una reserva.

    El código nunca se guarda en texto plano: ``codigo_hash`` usa SHA-256 con
    la SECRET_KEY y el id de la cita como salt. El cupo queda retenido mientras
    exista un OTP vigente (``usado=False`` y ``expira_en`` futura).
    """

    __tablename__ = "otp_citas"

    id: Mapped[int] = mapped_column("id_otp", Integer, primary_key=True)
    hora_id: Mapped[int] = mapped_column(
        "id_cita", ForeignKey("citas.id_cita", ondelete="CASCADE"), nullable=False, index=True
    )
    usuario_id: Mapped[int] = mapped_column(
        "id_usuario", ForeignKey("usuarios.id_usuario"), nullable=False
    )
    codigo_hash: Mapped[str] = mapped_column(String(128), nullable=False)
    canal: Mapped[str] = mapped_column(String(10), default="EMAIL", nullable=False)
    intentos: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    reenvios: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    usado: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    creada_en: Mapped[datetime] = mapped_column(UTCNaive, default=ahora_utc_naive)
    expira_en: Mapped[datetime] = mapped_column(UTCNaive, nullable=False)

    hora: Mapped[HoraMedica] = relationship(back_populates="otps")

    __table_args__ = (
        Index("ix_otp_citas_vigente", "id_cita", "usado", "expira_en"),
    )


# --------------------------------------------------------------------------- #
# Auditoría (RNF-05) e información pública (HU-11)
# --------------------------------------------------------------------------- #
class AuditLog(Base):
    __tablename__ = "logs_auditoria"

    id: Mapped[int] = mapped_column("id_log", Integer, primary_key=True)
    fecha_hora: Mapped[datetime] = mapped_column(UTCNaive, default=ahora_utc_naive, index=True)
    usuario_id: Mapped[int | None] = mapped_column("id_usuario", Integer, nullable=True)
    usuario_rut: Mapped[str | None] = mapped_column(String(12), nullable=True)
    accion: Mapped[str] = mapped_column(String(80), nullable=False)
    entidad: Mapped[str] = mapped_column(String(60), nullable=False)
    entidad_id: Mapped[str | None] = mapped_column(String(60), nullable=True)
    detalles: Mapped[str | None] = mapped_column("detalle", Text, nullable=True)
    ip: Mapped[str | None] = mapped_column(String(64), nullable=True)


class InfoPosta(Base):
    __tablename__ = "info_posta"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    nombre: Mapped[str] = mapped_column(String(150), nullable=False)
    direccion: Mapped[str | None] = mapped_column(String(200), nullable=True)
    telefono: Mapped[str | None] = mapped_column(String(40), nullable=True)
    email: Mapped[str | None] = mapped_column(String(150), nullable=True)
    horario: Mapped[str | None] = mapped_column(String(150), nullable=True)
    descripcion: Mapped[str | None] = mapped_column(Text, nullable=True)
    latitud: Mapped[float | None] = mapped_column(Float, nullable=True)
    longitud: Mapped[float | None] = mapped_column(Float, nullable=True)
    activo: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)


class RondaMedica(Base):
    __tablename__ = "rondas_medicas"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    nombre: Mapped[str] = mapped_column(String(150), nullable=False)
    profesional_id: Mapped[int | None] = mapped_column(
        ForeignKey("profesionales.id_profesional"), nullable=True
    )
    dia_semana: Mapped[int | None] = mapped_column(Integer, nullable=True)  # 0=lunes ... 6=domingo
    hora_inicio: Mapped[str | None] = mapped_column(HoraStr, nullable=True)
    hora_fin: Mapped[str | None] = mapped_column(HoraStr, nullable=True)
    comuna: Mapped[str | None] = mapped_column(String(120), nullable=True)
    sector: Mapped[str | None] = mapped_column(String(120), nullable=True)
    activo: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)

    profesional: Mapped[Profesional | None] = relationship(back_populates="rondas")


class ContactoEmergencia(Base):
    __tablename__ = "contactos_emergencia"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    nombre: Mapped[str] = mapped_column(String(120), nullable=False)
    telefono: Mapped[str] = mapped_column(String(40), nullable=False)
    descripcion: Mapped[str | None] = mapped_column(Text, nullable=True)
    orden: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    activo: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)


# --------------------------------------------------------------------------- #
# Resolución de Foreign Keys NOT NULL del esquema real
# --------------------------------------------------------------------------- #
# El esquema real exige pacientes.id_paciente en citas, derivaciones,
# controles y representados. La API solo conoce el RUT del usuario, así que
# estos listeners resuelven (o crean) el paciente antes de cada INSERT. Así los
# servicios y los 51 endpoints no necesitan cambios.


def _id_paciente(connection, rut: str, nombres: str = "", apellidos: str = "") -> int:
    tabla = Padron.__table__
    identificador = connection.scalar(
        select(tabla.c.id_paciente).where(tabla.c.rut == rut)
    )
    if identificador is not None:
        return int(identificador)
    return int(
        connection.execute(
            tabla.insert().values(
                rut=rut,
                nombre=nombres or "Paciente",
                apellido=apellidos or "Paciente",
                inscripcion_activa=True,
            )
        ).inserted_primary_key[0]
    )


def _rut_usuario(connection, usuario_id: int) -> str | None:
    tabla = Usuario.__table__
    return connection.scalar(select(tabla.c.rut).where(tabla.c.id_usuario == usuario_id))


@event.listens_for(Familiar, "before_insert")
def _familiar_resolver_paciente(mapper, connection, target):
    if getattr(target, "paciente_fk_id", None) is None and target.rut:
        target.paciente_fk_id = _id_paciente(
            connection, target.rut, target.nombres, target.apellidos
        )


@event.listens_for(HoraMedica, "before_insert")
def _hora_resolver_paciente(mapper, connection, target):
    if getattr(target, "paciente_fk_id", None) is None and target.paciente_id:
        rut = _rut_usuario(connection, target.paciente_id)
        if rut:
            target.paciente_fk_id = _id_paciente(connection, rut)


@event.listens_for(Derivacion, "before_insert")
def _derivacion_resolver_fks(mapper, connection, target):
    if getattr(target, "paciente_fk_id", None) is None and target.usuario_id:
        rut = _rut_usuario(connection, target.usuario_id)
        if rut:
            target.paciente_fk_id = _id_paciente(connection, rut)
    if getattr(target, "profesional_origen_id", None) is None:
        tabla = Profesional.__table__
        target.profesional_origen_id = connection.scalar(
            select(tabla.c.id_profesional).limit(1)
        )


@event.listens_for(ControlPeriodico, "before_insert")
def _control_resolver_paciente(mapper, connection, target):
    if getattr(target, "paciente_fk_id", None) is None and target.usuario_id:
        rut = _rut_usuario(connection, target.usuario_id)
        if rut:
            target.paciente_fk_id = _id_paciente(connection, rut)
