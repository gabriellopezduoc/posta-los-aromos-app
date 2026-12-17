"""Reglas de negocio de MediApp Los Aromos.

REG-01 empadronamiento simulado (tabla ``padron``).
REG-02 reserva con al menos 12 h de anticipación.
REG-03 aviso con menos de 2 h => INASISTENCIA_AVISADA + cupo liberado.
REG-04 máximo 5 representados activos.
CA-05.4 entre 12 h y 24 h => solo confirmación, sin recordatorio.
RNF-01 cola FIFO con idempotencia y cupos alternativos.
RF-12/HU-04C reserva PENDIENTE_OTP; solo el código OTP la vuelve CONFIRMADA.
"""

from __future__ import annotations

import hashlib
import hmac
import json
import secrets
from datetime import date, datetime, timedelta, timezone

from fastapi import HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.audit import registrar
from app.config import get_settings
from app.models import (
    ControlPeriodico,
    Cupo,
    Derivacion,
    EstadoCupo,
    EstadoDerivacion,
    EstadoHora,
    EstadoSolicitud,
    Familiar,
    HoraMedica,
    Idempotencia,
    Rol,
    InasistenciaAviso,
    OtpCita,
    Padron,
    PlantillaAgenda,
    Profesional,
    SolicitudDiferida,
    Usuario,
)
from app.notifications import enviar
from app.scheduling import (
    ahora_local,
    ahora_utc_naive,
    horas_para,
    momento_cupo,
)
from app.schemas import (
    AlternativaOut,
    ControlIn,
    DerivacionIn,
    HoraCreateIn,
    HoraOut,
    InasistenciaIn,
    SyncSolicitudIn,
)

settings = get_settings()


# --------------------------------------------------------------------------- #
# Utilidades de identidad (REG-01, REG-04)
# --------------------------------------------------------------------------- #
def normalizar_rut(rut: str) -> str:
    return rut.strip().upper().replace(".", "").replace("-", "")


def formatear_rut(rut: str) -> str:
    """Representación canónica guardada en BD: 12345678-5."""
    valor = normalizar_rut(rut)
    return f"{valor[:-1]}-{valor[-1]}" if len(valor) > 1 else valor


def validar_rut(rut: str) -> bool:
    valor = normalizar_rut(rut)
    if len(valor) < 8 or not valor[:-1].isdigit():
        return False
    cuerpo, digito = valor[:-1], valor[-1]
    suma = 0
    factor = 2
    for caracter in reversed(cuerpo):
        suma += int(caracter) * factor
        factor = 2 if factor == 7 else factor + 1
    resto = 11 - (suma % 11)
    esperado = "0" if resto == 11 else "K" if resto == 10 else str(resto)
    return digito == esperado


def verificar_padron(db: Session, rut: str) -> bool:
    """REG-01: el RUT debe estar en el padrón simulado y vigente."""
    if not settings.require_padron:
        return True
    # El padrón puede estar cargado con o sin guion; se aceptan ambas formas.
    con_guion = f"{rut[:-1]}-{rut[-1]}" if len(rut) > 1 else rut
    registro = db.scalar(select(Padron).where(Padron.rut.in_([rut, con_guion])))
    if registro is None or not registro.vigente:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="El RUT no está inscrito en el padrón de la comuna",
        )
    return True


def contar_representados(db: Session, tutor_id: int) -> int:
    """REG-04: cuenta exclusivamente los familiares activos."""
    return int(
        db.scalar(
            select(func.count(Familiar.id)).where(
                Familiar.tutor_id == tutor_id, Familiar.activo.is_(True)
            )
        )
        or 0
    )


# --------------------------------------------------------------------------- #
# Idempotencia (RNF-01)
# --------------------------------------------------------------------------- #
def clave_idempotencia(usuario_id: int, clave: str) -> str:
    return f"{usuario_id}:{clave}"


def obtener_idempotencia(db: Session, usuario_id: int, clave: str) -> dict | None:
    fila = db.scalar(
        select(Idempotencia).where(
            Idempotencia.clave == clave_idempotencia(usuario_id, clave)
        )
    )
    return json.loads(fila.respuesta) if fila is not None else None


def guardar_idempotencia(
    db: Session, usuario_id: int, clave: str, operacion: str, respuesta: dict
) -> None:
    existe = db.scalar(
        select(Idempotencia).where(
            Idempotencia.clave == clave_idempotencia(usuario_id, clave)
        )
    )
    if existe is not None:
        return
    db.add(
        Idempotencia(
            clave=clave_idempotencia(usuario_id, clave),
            usuario_id=usuario_id,
            operacion=operacion,
            respuesta=json.dumps(respuesta, ensure_ascii=False, default=str),
        )
    )
    db.flush()


# --------------------------------------------------------------------------- #
# Agenda (HU-03 / HU-07A)
# --------------------------------------------------------------------------- #
def generar_cupos(
    db: Session, fecha_desde: date, fecha_hasta: date, profesional_id: int | None = None
) -> int:
    if fecha_hasta < fecha_desde:
        raise ValueError("fecha_hasta debe ser mayor o igual que fecha_desde")

    consulta = select(PlantillaAgenda).where(PlantillaAgenda.activo.is_(True))
    if profesional_id is not None:
        consulta = consulta.where(PlantillaAgenda.profesional_id == profesional_id)
    plantillas = db.scalars(consulta).all()

    creados = 0
    dia = fecha_desde
    while dia <= fecha_hasta:
        for plantilla in plantillas:
            if plantilla.dia_semana != dia.weekday():
                continue
            actual = datetime.strptime(plantilla.hora_inicio, "%H:%M")
            fin = datetime.strptime(plantilla.hora_fin, "%H:%M")
            duracion = timedelta(minutes=plantilla.duracion_minutos)
            while actual + duracion <= fin:
                hora_fin = actual + duracion
                existe = db.scalar(
                    select(Cupo).where(
                        Cupo.profesional_id == plantilla.profesional_id,
                        Cupo.fecha == dia,
                        Cupo.hora_inicio == actual.strftime("%H:%M"),
                    )
                )
                if existe is None:
                    db.add(
                        Cupo(
                            profesional_id=plantilla.profesional_id,
                            fecha=dia,
                            hora_inicio=actual.strftime("%H:%M"),
                            hora_fin=hora_fin.strftime("%H:%M"),
                            estado=EstadoCupo.DISPONIBLE,
                        )
                    )
                    creados += 1
                actual = hora_fin
        dia += timedelta(days=1)

    db.commit()
    return creados


def consultar_cupos(
    db: Session,
    profesional_id: int | None = None,
    especialidad_id: int | None = None,
    fecha: date | None = None,
    solo_disponibles: bool = True,
) -> list[Cupo]:
    consulta = select(Cupo).join(Profesional)
    if solo_disponibles:
        consulta = consulta.where(Cupo.estado == EstadoCupo.DISPONIBLE)
    if profesional_id is not None:
        consulta = consulta.where(Cupo.profesional_id == profesional_id)
    if especialidad_id is not None:
        consulta = consulta.where(Profesional.especialidad_id == especialidad_id)
    if fecha is not None:
        consulta = consulta.where(Cupo.fecha == fecha)
    else:
        consulta = consulta.where(Cupo.fecha >= ahora_local().date())
    consulta = consulta.order_by(Cupo.fecha, Cupo.hora_inicio, Profesional.nombre)
    return list(db.scalars(consulta).all())


def buscar_alternativas(
    db: Session, cupo: Cupo | None, profesional_id: int | None, fecha: date | None, limite: int = 3
) -> list[AlternativaOut]:
    """Propone cupos libres cercanos cuando el solicitado ya no está disponible."""
    consulta = (
        select(Cupo, Profesional)
        .join(Profesional)
        .where(Cupo.estado == EstadoCupo.DISPONIBLE)
    )
    if cupo is not None and cupo.fecha is not None:
        consulta = consulta.where(Cupo.fecha >= cupo.fecha)
    elif fecha is not None:
        consulta = consulta.where(Cupo.fecha >= fecha)
    else:
        consulta = consulta.where(Cupo.fecha >= ahora_local().date())

    objetivo_prof = profesional_id or (cupo.profesional_id if cupo is not None else None)
    if objetivo_prof is not None:
        consulta = consulta.where(Cupo.profesional_id == objetivo_prof)
    elif cupo is not None:
        profesional = db.get(Profesional, cupo.profesional_id)
        if profesional is not None and profesional.especialidad_id is not None:
            consulta = consulta.where(
                Profesional.especialidad_id == profesional.especialidad_id
            )

    consulta = consulta.order_by(Cupo.fecha, Cupo.hora_inicio).limit(limite)
    alternativas: list[AlternativaOut] = []
    for fila_cupo, fila_prof in db.execute(consulta).all():
        especialidad = (
            fila_prof.especialidad.nombre
            if fila_prof.especialidad is not None
            else None
        )
        alternativas.append(
            AlternativaOut(
                cupo_id=fila_cupo.id,
                profesional=fila_prof.nombre,
                fecha=fila_cupo.fecha,
                hora_inicio=fila_cupo.hora_inicio,
                especialidad=especialidad,
            )
        )
    return alternativas


# --------------------------------------------------------------------------- #
# RF-12 / HU-04C: confirmación con código OTP
# --------------------------------------------------------------------------- #
def generar_codigo_otp() -> str:
    """Código aleatorio; permite un código fijo solo en la demo con webhook."""
    codigo_demo = settings.otp_demo_code
    if codigo_demo is not None:
        if settings.notification_backend.lower() != "webhook":
            raise RuntimeError(
                "OTP_DEMO_CODE solo se permite con NOTIFICATION_BACKEND=webhook"
            )
        if len(codigo_demo) != settings.otp_longitud or not codigo_demo.isdigit():
            raise ValueError(
                f"OTP_DEMO_CODE debe tener {settings.otp_longitud} dígitos"
            )
        return codigo_demo
    return f"{secrets.randbelow(10 ** settings.otp_longitud):0{settings.otp_longitud}d}"


def _hash_otp(hora_id: int, codigo: str) -> str:
    """Hash con salt de cita + SECRET_KEY: el código nunca se guarda en texto plano."""
    return hashlib.sha256(
        f"{settings.secret_key}:{hora_id}:{codigo}".encode("utf-8")
    ).hexdigest()


def _ultimo_otp(db: Session, hora_id: int) -> OtpCita | None:
    return db.scalar(
        select(OtpCita).where(OtpCita.hora_id == hora_id).order_by(OtpCita.id.desc())
    )


def _otp_vigente(db: Session, hora_id: int) -> OtpCita | None:
    return db.scalar(
        select(OtpCita)
        .where(
            OtpCita.hora_id == hora_id,
            OtpCita.usado.is_(False),
            OtpCita.expira_en > ahora_utc_naive(),
        )
        .order_by(OtpCita.id.desc())
    )


def _canales_otp() -> list[str]:
    """Canales configurados: ``EMAIL``, ``SMS`` o ``AMBOS``."""
    canal = (settings.otp_canal or "EMAIL").upper()
    if canal == "AMBOS":
        return ["EMAIL", "SMS"]
    return [canal]


def _destinatario_otp(usuario: Usuario, canal: str) -> str | None:
    """Correo o teléfono al que el gateway debe entregar el código."""
    if canal == "EMAIL":
        return usuario.email
    if canal == "SMS":
        return usuario.celular
    return None


def emitir_otp(db: Session, usuario: Usuario, hora: HoraMedica, *, reenvio: bool = False) -> OtpCita:
    """Genera, persiste y notifica un código; el cupo queda retenido."""
    codigo = generar_codigo_otp()
    canales = _canales_otp()
    anterior = _ultimo_otp(db, hora.id)
    if anterior is not None:
        anterior.usado = True
    otp = OtpCita(
        hora_id=hora.id,
        usuario_id=usuario.id,
        codigo_hash=_hash_otp(hora.id, codigo),
        canal="AMBOS" if len(canales) > 1 else canales[0],
        reenvios=(anterior.reenvios + 1) if (reenvio and anterior is not None) else 0,
        expira_en=ahora_utc_naive() + timedelta(minutes=settings.otp_vigencia_minutos),
    )
    db.add(otp)
    db.flush()

    mensajes = {
        "EMAIL": (
            "Te enviamos un código de confirmación por correo. Ingrésalo en la app "
            "para reservar tu hora."
        ),
        "SMS": (
            "Te enviamos un código de confirmación por SMS. Ingrésalo en la app "
            "para reservar tu hora."
        ),
    }
    for canal in canales:
        # El código viaja al gateway, pero no se escribe en logs ni en la BD
        # de notificaciones. ``destinatario`` permite enrutarlo al correo o
        # teléfono correcto cuando se usa un proveedor real.
        enviar(
            db,
            usuario.id,
            "codigo_confirmacion",
            mensajes.get(canal, mensajes["EMAIL"]),
            hora_id=hora.id,
            canal=canal,
            codigo=codigo,
            destinatario=_destinatario_otp(usuario, canal),
        )
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="REENVIAR_OTP" if reenvio else "ENVIAR_OTP",
        entidad="otp_citas",
        entidad_id=otp.id,
        detalles={"hora_id": hora.id, "canal": otp.canal},
    )
    return otp


def _liberar_propuesta_vencida(db: Session, hora: HoraMedica, motivo: str) -> None:
    """Código expirado o intentos agotados: el cupo vuelve a estar libre."""
    hora.estado = EstadoHora.PROPUESTA_VENCIDA
    hora.recordatorio_en = None
    cupo = db.get(Cupo, hora.cupo_id) if hora.cupo_id else None
    if cupo is not None and cupo.estado == EstadoCupo.BLOQUEADO:
        cupo.estado = EstadoCupo.DISPONIBLE
    enviar(
        db,
        hora.paciente_id,
        "propuesta_vencida",
        "La propuesta venció y el cupo quedó libre. Puedes agendar nuevamente.",
        hora.id,
    )
    registrar(
        db,
        usuario_id=hora.paciente_id,
        usuario_rut=None,
        accion="OTP_EXPIRADO",
        entidad="horas_medicas",
        entidad_id=hora.id,
        detalles={"motivo": motivo},
    )


def expirar_otps_vencidos(db: Session) -> int:
    """Worker CA-05.7: expira códigos y libera los cupos retenidos."""
    vencidos = db.scalars(
        select(OtpCita).where(
            OtpCita.usado.is_(False), OtpCita.expira_en <= ahora_utc_naive()
        )
    ).all()
    for otp in vencidos:
        otp.usado = True
        hora = db.get(HoraMedica, otp.hora_id)
        if hora is not None and hora.estado == EstadoHora.PENDIENTE_OTP:
            _liberar_propuesta_vencida(db, hora, "expiración automática del código")
    if vencidos:
        db.commit()
    return len(vencidos)


def confirmar_con_codigo(
    db: Session, usuario: Usuario, hora_id: int, codigo: str
) -> HoraMedica:
    """CA-05.5/CA-05.7: solo el código correcto confirma la reserva."""
    hora = db.get(HoraMedica, hora_id)
    if hora is None:
        raise HTTPException(status_code=404, detail="Cita no encontrada")
    if hora.paciente_id != usuario.id and usuario.rol not in (Rol.SALUD, Rol.ADMIN):
        raise HTTPException(status_code=403, detail="No puedes confirmar esta hora")
    if hora.estado != EstadoHora.PENDIENTE_OTP:
        raise HTTPException(status_code=409, detail="La hora no está pendiente de confirmación")

    otp = _otp_vigente(db, hora.id)
    if otp is None:
        ultimo = _ultimo_otp(db, hora.id)
        # CA-05.7: si el código venció, se libera el cupo aunque el worker
        # programado todavía no haya pasado (evita retenerlo hasta el próximo ciclo).
        if ultimo is not None and not ultimo.usado and ultimo.expira_en <= ahora_utc_naive():
            ultimo.usado = True
            _liberar_propuesta_vencida(db, hora, "código expirado al intentar confirmar")
            db.commit()
            raise HTTPException(
                status_code=410,
                detail="El código expiró y la propuesta fue liberada. Agenda una nueva hora",
            )
        raise HTTPException(status_code=409, detail="No hay un código vigente; solicita uno nuevo")

    if not hmac.compare_digest(otp.codigo_hash, _hash_otp(hora.id, codigo)):
        otp.intentos += 1
        registrar(
            db,
            usuario_id=usuario.id,
            usuario_rut=usuario.rut,
            accion="OTP_FALLIDO",
            entidad="otp_citas",
            entidad_id=otp.id,
            detalles={"hora_id": hora.id, "intentos": otp.intentos},
        )
        if otp.intentos >= settings.otp_max_intentos:
            otp.usado = True
            _liberar_propuesta_vencida(db, hora, "3 intentos fallidos")
            db.commit()
            raise HTTPException(
                status_code=409,
                detail="Código inválido. Agotaste los intentos y la propuesta fue liberada",
            )
        db.commit()
        restantes = settings.otp_max_intentos - otp.intentos
        raise HTTPException(status_code=409, detail=f"Código inválido. Te quedan {restantes} intentos")

    otp.usado = True
    hora.estado = EstadoHora.CONFIRMADA
    hora.confirmada_en = ahora_utc_naive()
    cupo = db.get(Cupo, hora.cupo_id) if hora.cupo_id else None
    if cupo is not None and cupo.estado == EstadoCupo.BLOQUEADO:
        cupo.estado = EstadoCupo.RESERVADO
    enviar(
        db,
        hora.paciente_id,
        "confirmacion",
        "Tu hora quedó reservada y confirmada. Te esperamos en la posta.",
        hora.id,
    )
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="CONFIRMAR_CON_CODIGO",
        entidad="horas_medicas",
        entidad_id=hora.id,
        detalles={"otp_id": otp.id, "canal": otp.canal},
    )
    db.commit()
    db.refresh(hora)
    return hora


def estado_otp(db: Session, usuario: Usuario, hora_id: int) -> dict:
    """Estado que la app móvil necesita para mostrar el aviso 'propuesta'."""
    hora = db.get(HoraMedica, hora_id)
    if hora is None:
        raise HTTPException(status_code=404, detail="Cita no encontrada")
    if hora.paciente_id != usuario.id and usuario.rol not in (Rol.SALUD, Rol.ADMIN):
        raise HTTPException(status_code=403, detail="No puedes ver este estado")
    otp = _ultimo_otp(db, hora.id)
    if otp is None:
        return {
            "hora_id": hora.id,
            "estado": hora.estado,
            "canal": None,
            "expira_en": None,
            "intentos_restantes": 0,
            "reenvios_restantes": settings.otp_max_reenvios,
            "mensaje": "Solicita el código de confirmación para reservar la hora.",
        }
    if hora.estado == EstadoHora.CONFIRMADA:
        mensaje = "Hora confirmada."
    elif otp.usado:
        mensaje = "El código ya no está vigente. Solicita uno nuevo."
    elif otp.expira_en <= ahora_utc_naive():
        mensaje = "El código expiró. Solicita uno nuevo."
    else:
        mensaje = (
            "Propuesta de cita – pendiente de verificación. Ingresa el código "
            "recibido por correo o SMS para reservar la hora."
        )
    return {
        "hora_id": hora.id,
        "estado": hora.estado,
        "canal": otp.canal,
        "expira_en": None if otp.usado else otp.expira_en,
        "intentos_restantes": max(0, settings.otp_max_intentos - otp.intentos),
        "reenvios_restantes": max(0, settings.otp_max_reenvios - otp.reenvios),
        "mensaje": mensaje,
    }


def reenviar_codigo(db: Session, usuario: Usuario, hora_id: int) -> dict:
    """CA-05.7: reenvío con enfriamiento y límite."""
    hora = db.get(HoraMedica, hora_id)
    if hora is None:
        raise HTTPException(status_code=404, detail="Cita no encontrada")
    if hora.paciente_id != usuario.id and usuario.rol not in (Rol.SALUD, Rol.ADMIN):
        raise HTTPException(status_code=403, detail="No puedes reenviar este código")
    if hora.estado != EstadoHora.PENDIENTE_OTP:
        raise HTTPException(status_code=409, detail="La hora no está pendiente de confirmación")

    anterior = _ultimo_otp(db, hora.id)
    if anterior is not None:
        if anterior.reenvios >= settings.otp_max_reenvios:
            raise HTTPException(status_code=429, detail="Alcanzaste el límite de reenvíos")
        if (
            not anterior.usado
            and anterior.creada_en + timedelta(minutes=settings.otp_reenvio_minutos)
            > ahora_utc_naive()
        ):
            raise HTTPException(status_code=409, detail="Espera un momento antes de reenviar el código")
    otp = emitir_otp(db, usuario, hora, reenvio=True)
    db.commit()
    return {
        "hora_id": hora.id,
        "canal": otp.canal,
        "mensaje": "Código reenviado. Revisa tu correo o SMS.",
        "expira_en": otp.expira_en,
    }


# --------------------------------------------------------------------------- #
# Citas (HU-04A / REG-02 / REG-03 / CA-05.4)
# --------------------------------------------------------------------------- #
def _momento(cupo: Cupo) -> datetime:
    """Momento local (America/Santiago) del cupo."""
    return momento_cupo(cupo.fecha, cupo.hora_inicio)


def _horas_para(cupo: Cupo) -> float:
    return horas_para(_momento(cupo))


def _recordatorio(cupo: Cupo) -> datetime | None:
    """CA-05.4: con 12-24 h no hay recordatorio, solo confirmación."""
    if _horas_para(cupo) < settings.reminder_hours_before:
        return None
    return _momento(cupo).astimezone(timezone.utc).replace(
        tzinfo=None
    ) - timedelta(hours=settings.reminder_hours_before)


def _verificar_familiar(db: Session, usuario: Usuario, familiar_id: int | None) -> None:
    if familiar_id is None:
        return
    familiar = db.get(Familiar, familiar_id)
    if familiar is None or familiar.tutor_id != usuario.id or not familiar.activo:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="El familiar indicado no está a cargo de este usuario",
        )


def _cupo_reservable(db: Session, datos: HoraCreateIn) -> Cupo:
    if datos.cupo_id is not None:
        cupo = db.get(Cupo, datos.cupo_id)
        if cupo is None:
            raise HTTPException(status_code=404, detail="Cupo no encontrado")
        if cupo.estado != EstadoCupo.DISPONIBLE:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail={
                    "mensaje": "El cupo ya no está disponible",
                    "alternativas": [
                        a.model_dump(mode="json")
                        for a in buscar_alternativas(
                            db, cupo, cupo.profesional_id, cupo.fecha
                        )
                    ],
                },
            )
        return cupo

    cupos = consultar_cupos(
        db,
        profesional_id=datos.profesional_id,
        especialidad_id=datos.especialidad_id,
        fecha=datos.fecha,
    )
    if datos.hora_desde:
        cupos = [c for c in cupos if c.hora_inicio >= datos.hora_desde]
    if not cupos:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No hay cupos para los criterios dados",
        )
    return cupos[0]


def reservar_hora(db: Session, usuario: Usuario, datos: HoraCreateIn) -> HoraMedica:
    """Reserva online con REG-02 y CA-05.4."""
    _verificar_familiar(db, usuario, datos.familiar_id)
    cupo = _cupo_reservable(db, datos)

    if _horas_para(cupo) < settings.antelacion_minima_horas:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"REG-02: la hora requiere al menos "
                f"{settings.antelacion_minima_horas} h de anticipación"
            ),
        )

    activa = db.scalar(
        select(HoraMedica).where(
            HoraMedica.cupo_id == cupo.id,
            HoraMedica.estado.in_(
                [EstadoHora.RESERVADA, EstadoHora.PENDIENTE_OTP, EstadoHora.CONFIRMADA]
            ),
        )
    )
    if activa is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail={
                "mensaje": "El cupo ya tiene una hora activa",
                "alternativas": [
                    a.model_dump(mode="json")
                    for a in buscar_alternativas(db, cupo, cupo.profesional_id, cupo.fecha)
                ],
            },
        )

    hora = HoraMedica(
        cupo_id=cupo.id,
        paciente_id=usuario.id,
        familiar_id=datos.familiar_id,
        profesional_id=cupo.profesional_id,
        motivo=datos.motivo,
        # RF-12/CA-04.6: es una propuesta hasta que el usuario ingrese el código.
        estado=EstadoHora.PENDIENTE_OTP,
        recordatorio_en=_recordatorio(cupo),
    )
    # Retención temporal: nadie más puede tomar el cupo mientras el OTP esté vigente.
    cupo.estado = EstadoCupo.BLOQUEADO
    db.add(hora)
    db.flush()

    emitir_otp(db, usuario, hora)
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="RESERVAR_HORA",
        entidad="horas_medicas",
        entidad_id=hora.id,
        detalles={
            "cupo_id": cupo.id,
            "fecha": str(cupo.fecha),
            "hora": cupo.hora_inicio,
            "estado": EstadoHora.PENDIENTE_OTP.value,
        },
    )
    db.commit()
    db.refresh(hora)
    return hora


def confirmar_hora(db: Session, hora: HoraMedica, usuario: Usuario | None = None) -> HoraMedica:
    """Confirmación manual del personal (el paciente usa ``confirmar_con_codigo``)."""
    if hora.estado not in (EstadoHora.RESERVADA, EstadoHora.PENDIENTE_OTP):
        raise HTTPException(status_code=409, detail="Solo se pueden confirmar horas reservadas")
    if hora.estado == EstadoHora.PENDIENTE_OTP:
        cupo = db.get(Cupo, hora.cupo_id) if hora.cupo_id else None
        if cupo is not None and cupo.estado == EstadoCupo.BLOQUEADO:
            cupo.estado = EstadoCupo.RESERVADO
        for otp in hora.otps:
            otp.usado = True
        hora.confirmada_en = ahora_utc_naive()
    hora.estado = EstadoHora.CONFIRMADA
    enviar(db, hora.paciente_id, "confirmacion", "Tu hora fue confirmada por la posta.", hora.id)
    registrar(
        db,
        usuario_id=usuario.id if usuario else None,
        usuario_rut=usuario.rut if usuario else None,
        accion="CONFIRMAR_HORA",
        entidad="horas_medicas",
        entidad_id=hora.id,
    )
    db.commit()
    db.refresh(hora)
    return hora


def reprogramar_hora(
    db: Session, usuario: Usuario, hora_id: int, cupo_id: int
) -> HoraMedica:
    hora = db.get(HoraMedica, hora_id)
    if hora is None:
        raise HTTPException(status_code=404, detail="Hora no encontrada")
    if hora.paciente_id != usuario.id and usuario.rol.value not in ("SALUD", "ADMIN"):
        raise HTTPException(status_code=403, detail="No puedes modificar esta hora")
    if hora.estado not in (
        EstadoHora.RESERVADA,
        EstadoHora.PENDIENTE_OTP,
        EstadoHora.CONFIRMADA,
    ):
        raise HTTPException(status_code=409, detail="La hora no está activa")
    pendiente_otp = hora.estado == EstadoHora.PENDIENTE_OTP

    nuevo = db.get(Cupo, cupo_id)
    if nuevo is None or nuevo.estado != EstadoCupo.DISPONIBLE:
        raise HTTPException(status_code=409, detail="El nuevo cupo no está disponible")
    if _horas_para(nuevo) < settings.antelacion_minima_horas:
        raise HTTPException(
            status_code=400,
            detail=f"REG-02: se requieren al menos {settings.antelacion_minima_horas} h",
        )

    anterior = db.get(Cupo, hora.cupo_id) if hora.cupo_id else None
    if anterior is not None and anterior.id != nuevo.id:
        anterior.estado = EstadoCupo.DISPONIBLE

    hora.cupo_id = nuevo.id
    hora.profesional_id = nuevo.profesional_id
    hora.estado = EstadoHora.PENDIENTE_OTP if pendiente_otp else EstadoHora.RESERVADA
    hora.reprogramada_en = ahora_utc_naive()
    hora.recordatorio_en = _recordatorio(nuevo)
    nuevo.estado = EstadoCupo.BLOQUEADO if pendiente_otp else EstadoCupo.RESERVADO

    if pendiente_otp:
        # El código anterior ya no aplica: se emite uno nuevo para el nuevo cupo.
        for otp in hora.otps:
            otp.usado = True
        db.flush()
        emitir_otp(db, usuario, hora)
        mensaje = (
            "Tu propuesta fue reprogramada. Ingresa el nuevo código para reservarla."
        )
    else:
        mensaje = f"Tu hora fue reprogramada al {nuevo.fecha} a las {nuevo.hora_inicio}."
    enviar(db, hora.paciente_id, "reprogramacion", mensaje, hora.id)
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="REPROGRAMAR_HORA",
        entidad="horas_medicas",
        entidad_id=hora.id,
        detalles={"nuevo_cupo_id": nuevo.id},
    )
    db.commit()
    db.refresh(hora)
    return hora


def cancelar_hora(db: Session, usuario: Usuario, hora_id: int) -> HoraMedica:
    """REG-03: con menos de 2 h se debe usar el aviso de inasistencia."""
    hora = db.get(HoraMedica, hora_id)
    if hora is None:
        raise HTTPException(status_code=404, detail="Hora no encontrada")
    if hora.paciente_id != usuario.id and usuario.rol.value not in ("SALUD", "ADMIN"):
        raise HTTPException(status_code=403, detail="No puedes cancelar esta hora")
    if hora.estado in (
        EstadoHora.CANCELADA,
        EstadoHora.ATENDIDA,
        EstadoHora.INASISTENCIA,
        EstadoHora.INASISTENCIA_AVISADA,
        EstadoHora.PROPUESTA_VENCIDA,
    ):
        raise HTTPException(status_code=409, detail="La hora ya no se puede cancelar")

    cupo = db.get(Cupo, hora.cupo_id) if hora.cupo_id else None
    if cupo is not None and _horas_para(cupo) < settings.cancelacion_minima_horas:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=(
                "REG-03: quedan menos de 2 horas. Use el aviso de inasistencia "
                "para liberar el cupo."
            ),
        )

    hora.estado = EstadoHora.CANCELADA
    hora.cancelada_en = ahora_utc_naive()
    hora.recordatorio_en = None
    for otp in hora.otps:
        otp.usado = True
    if cupo is not None:
        cupo.estado = EstadoCupo.DISPONIBLE

    enviar(db, hora.paciente_id, "cancelacion", "Tu hora fue cancelada y el cupo liberado.", hora.id)
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="CANCELAR_HORA",
        entidad="horas_medicas",
        entidad_id=hora.id,
    )
    db.commit()
    db.refresh(hora)
    return hora


def avisar_inasistencia(
    db: Session, usuario: Usuario, hora_id: int, datos: InasistenciaIn
) -> InasistenciaAviso:
    """REG-03: aviso de inasistencia => INASISTENCIA_AVISADA y cupo libre."""
    hora = db.get(HoraMedica, hora_id)
    if hora is None:
        raise HTTPException(status_code=404, detail="Hora no encontrada")
    if hora.paciente_id != usuario.id and usuario.rol.value not in ("SALUD", "ADMIN"):
        raise HTTPException(status_code=403, detail="No puedes avisar sobre esta hora")
    if hora.estado in (
        EstadoHora.CANCELADA,
        EstadoHora.ATENDIDA,
        EstadoHora.INASISTENCIA,
        EstadoHora.INASISTENCIA_AVISADA,
        EstadoHora.PROPUESTA_VENCIDA,
    ):
        raise HTTPException(status_code=409, detail="La hora ya está cerrada")

    cupo = db.get(Cupo, hora.cupo_id) if hora.cupo_id else None
    if cupo is not None and _horas_para(cupo) < 0:
        raise HTTPException(status_code=409, detail="La hora ya comenzó")

    aviso = InasistenciaAviso(
        hora_id=hora.id, usuario_id=usuario.id, motivo=datos.motivo
    )
    hora.estado = EstadoHora.INASISTENCIA_AVISADA
    hora.aviso_inasistencia = True
    hora.recordatorio_en = None
    for otp in hora.otps:
        otp.usado = True
    if cupo is not None:
        cupo.estado = EstadoCupo.DISPONIBLE
    db.add(aviso)

    enviar(
        db,
        usuario.id,
        "inasistencia",
        "Registramos tu aviso. El cupo quedó liberado para otra persona.",
        hora.id,
    )
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="AVISAR_INASISTENCIA",
        entidad="horas_medicas",
        entidad_id=hora.id,
        detalles={"motivo": datos.motivo},
    )
    db.commit()
    db.refresh(aviso)
    return aviso


def marcar_atendida(db: Session, hora: HoraMedica, usuario: Usuario | None = None) -> HoraMedica:
    if hora.estado in (
        EstadoHora.CANCELADA,
        EstadoHora.ATENDIDA,
        EstadoHora.PENDIENTE_OTP,
        EstadoHora.PROPUESTA_VENCIDA,
    ):
        raise HTTPException(status_code=409, detail="La hora no puede marcarse como atendida")
    hora.estado = EstadoHora.ATENDIDA
    hora.atendida_en = ahora_utc_naive()
    registrar(
        db,
        usuario_id=usuario.id if usuario else None,
        usuario_rut=usuario.rut if usuario else None,
        accion="MARCAR_ATENDIDA",
        entidad="horas_medicas",
        entidad_id=hora.id,
    )
    db.commit()
    db.refresh(hora)
    return hora


# --------------------------------------------------------------------------- #
# Tareas periódicas (HU-05, HU-09)
# --------------------------------------------------------------------------- #
def procesar_recordatorios(db: Session) -> None:
    # RF-12: antes de recordatorios, liberamos propuestas con OTP vencido.
    expirar_otps_vencidos(db)
    ahora = ahora_utc_naive()
    horas = db.scalars(
        select(HoraMedica).where(
            HoraMedica.estado.in_([EstadoHora.RESERVADA, EstadoHora.CONFIRMADA]),
            HoraMedica.recordatorio_en.is_not(None),
            HoraMedica.recordatorio_en <= ahora,
        )
    ).all()
    for hora in horas:
        cupo = db.get(Cupo, hora.cupo_id) if hora.cupo_id else None
        cuando = (
            f"{cupo.fecha} a las {cupo.hora_inicio}"
            if cupo is not None
            else "la fecha indicada"
        )
        enviar(db, hora.paciente_id, "recordatorio", f"Recordatorio: tu hora es {cuando}.", hora.id)
        hora.recordatorio_en = None

    controles = db.scalars(
        select(ControlPeriodico).where(
            ControlPeriodico.activo.is_(True),
            ControlPeriodico.notificado_en.is_(None),
            ControlPeriodico.proxima_fecha <= ahora_local().date(),
        )
    ).all()
    for control in controles:
        enviar(
            db,
            control.usuario_id,
            "control_periodico",
            f"Te corresponde control de {control.tipo}. Fecha: {control.proxima_fecha}.",
        )
        control.notificado_en = ahora
        control.proxima_fecha = control.proxima_fecha + timedelta(
            days=control.periodicidad_dias
        )

    db.commit()


# --------------------------------------------------------------------------- #
# Sincronización offline (HU-04B / RNF-01)
# --------------------------------------------------------------------------- #
def _serializar(hora: HoraMedica) -> dict:
    return HoraOut.model_validate(hora).model_dump(mode="json")


def _ejecutar_operacion(
    db: Session, usuario: Usuario, operacion: str, payload: dict
) -> dict:
    """Devuelve un resultado uniforme; nunca lanza HTTPException hacia afuera."""
    try:
        if operacion == "reservar_hora":
            hora = reservar_hora(db, usuario, HoraCreateIn(**payload))
            return {"ok": True, "codigo": 201, "datos": _serializar(hora)}

        if operacion == "cancelar_hora":
            hora = cancelar_hora(db, usuario, int(payload["hora_id"]))
            return {"ok": True, "codigo": 200, "datos": _serializar(hora)}

        if operacion == "avisar_inasistencia":
            aviso = avisar_inasistencia(
                db, usuario, int(payload["hora_id"]), InasistenciaIn(**payload)
            )
            return {
                "ok": True,
                "codigo": 201,
                "datos": {
                    "id": aviso.id,
                    "hora_id": aviso.hora_id,
                    "motivo": aviso.motivo,
                },
            }

        if operacion == "confirmar_hora":
            hora = db.get(HoraMedica, int(payload["hora_id"]))
            if hora is None:
                return {"ok": False, "codigo": 404, "mensaje": "Hora no encontrada"}
            if hora.estado == EstadoHora.PENDIENTE_OTP:
                # RF-12: el paciente no puede saltarse el código vía /sync.
                return {
                    "ok": False,
                    "codigo": 409,
                    "mensaje": "RF-12: confirma la hora con el código OTP recibido",
                }
            return {"ok": True, "codigo": 200, "datos": _serializar(confirmar_hora(db, hora, usuario))}

        if operacion == "confirmar_hora_codigo":
            hora = confirmar_con_codigo(
                db, usuario, int(payload["hora_id"]), str(payload["codigo"])
            )
            return {"ok": True, "codigo": 200, "datos": _serializar(hora)}

        if operacion == "crear_derivacion":
            derivacion = crear_derivacion(db, usuario, DerivacionIn(**payload))
            return {"ok": True, "codigo": 201, "datos": {"id": derivacion.id}}

        if operacion == "crear_control":
            control = crear_control(db, usuario, ControlIn(**payload))
            return {"ok": True, "codigo": 201, "datos": {"id": control.id}}

        return {"ok": False, "codigo": 400, "mensaje": f"Operación no soportada: {operacion}"}

    except HTTPException as exc:
        detalle = exc.detail
        mensaje = detalle if isinstance(detalle, str) else (detalle.get("mensaje") or str(detalle))
        alternativas = [] if isinstance(detalle, str) else detalle.get("alternativas", [])
        return {
            "ok": False,
            "codigo": exc.status_code,
            "mensaje": mensaje,
            "alternativas": alternativas,
        }
    except Exception as exc:  # noqa: BLE001 - se registra para auditoría
        return {"ok": False, "codigo": 500, "mensaje": str(exc)[:500]}


def procesar_lote_sync(
    db: Session, usuario: Usuario, solicitudes: list[SyncSolicitudIn]
) -> list[dict]:
    """Procesa el lote en orden FIFO. Cada ítem es independiente e idempotente."""
    resultados: list[dict] = []
    for item in solicitudes:
        previo = obtener_idempotencia(db, usuario.id, item.client_request_id)
        if previo is not None:
            resultados.append({**previo, "idempotente": True})
            continue

        fila = SolicitudDiferida(
            usuario_id=usuario.id,
            operacion=item.operacion,
            payload=json.dumps(item.payload, ensure_ascii=False),
            client_request_id=item.client_request_id,
            estado=EstadoSolicitud.PENDIENTE,
            intentos=1,
        )
        db.add(fila)
        db.flush()

        resultado = _ejecutar_operacion(db, usuario, item.operacion, item.payload)
        estado = (
            EstadoSolicitud.PROCESADA
            if resultado["ok"]
            else EstadoSolicitud.CONFLICTO
            if resultado.get("codigo") == status.HTTP_409_CONFLICT
            else EstadoSolicitud.ERROR
        )

        respuesta = {
            "client_request_id": item.client_request_id,
            "estado": estado.value,
            "codigo": resultado.get("codigo"),
            "mensaje": resultado.get("mensaje"),
            "datos": resultado.get("datos"),
            "alternativas": resultado.get("alternativas", []),
            "idempotente": False,
        }
        fila.estado = estado
        fila.respuesta = json.dumps(respuesta, ensure_ascii=False, default=str)
        fila.error = None if resultado["ok"] else str(resultado.get("mensaje"))[:500]
        fila.procesada = True
        fila.procesada_en = ahora_utc_naive()

        registrar(
            db,
            usuario_id=usuario.id,
            usuario_rut=usuario.rut,
            accion="SYNC_PROCESAR",
            entidad="solicitudes_diferidas",
            entidad_id=fila.id,
            detalles={"operacion": item.operacion, "estado": estado.value},
        )
        guardar_idempotencia(
            db, usuario.id, item.client_request_id, item.operacion, respuesta
        )
        db.commit()
        resultados.append(respuesta)
    return resultados


def procesar_solicitudes_diferidas(db: Session) -> int:
    """Worker de compatibilidad: reintenta filas pendientes en orden FIFO."""
    pendientes = db.scalars(
        select(SolicitudDiferida)
        .where(SolicitudDiferida.estado == EstadoSolicitud.PENDIENTE)
        .order_by(SolicitudDiferida.id)
    ).all()
    procesadas = 0
    for fila in pendientes:
        usuario = db.get(Usuario, fila.usuario_id)
        if usuario is None:
            continue
        solicitud = SyncSolicitudIn(
            client_request_id=fila.client_request_id or f"legacy-{fila.id}",
            operacion=fila.operacion,
            payload=json.loads(fila.payload),
        )
        procesar_lote_sync(db, usuario, [solicitud])
        fila.intentos += 1
        procesadas += 1
    db.commit()
    return procesadas


# --------------------------------------------------------------------------- #
# Seguimiento clínico (HU-08, HU-09)
# --------------------------------------------------------------------------- #
def crear_derivacion(db: Session, usuario: Usuario, datos: DerivacionIn) -> Derivacion:
    if datos.hora_id is not None and db.get(HoraMedica, datos.hora_id) is None:
        raise HTTPException(status_code=404, detail="Hora no encontrada")
    derivacion = Derivacion(
        hora_id=datos.hora_id,
        usuario_id=usuario.id,
        familiar_id=datos.familiar_id,
        centro_destino=datos.centro_destino,
        motivo=datos.motivo,
        estado=EstadoDerivacion.SOLICITADA,
    )
    db.add(derivacion)
    db.flush()
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="CREAR_DERIVACION",
        entidad="derivaciones",
        entidad_id=derivacion.id,
    )
    # Sin API del CESFAM: se deja constancia del webhook simulado.
    enviar(
        db,
        usuario.id,
        "derivacion_solicitada",
        f"Derivación enviada a {datos.centro_destino} (simulación CESFAM).",
    )
    db.commit()
    db.refresh(derivacion)
    return derivacion


_TRANSICIONES = {
    EstadoDerivacion.SOLICITADA: {EstadoDerivacion.CONFIRMADA, EstadoDerivacion.RECHAZADA},
    EstadoDerivacion.CONFIRMADA: {EstadoDerivacion.ATENDIDA, EstadoDerivacion.RECHAZADA},
    EstadoDerivacion.ATENDIDA: set(),
    EstadoDerivacion.RECHAZADA: set(),
}


def actualizar_derivacion(
    db: Session, derivacion: Derivacion, estado: EstadoDerivacion, observaciones: str | None
) -> Derivacion:
    if estado not in _TRANSICIONES.get(derivacion.estado, set()):
        raise HTTPException(
            status_code=409,
            detail=f"Transición inválida: {derivacion.estado.value} → {estado.value}",
        )
    derivacion.estado = estado
    if observaciones is not None:
        derivacion.observaciones = observaciones
    ahora = ahora_utc_naive()
    if estado == EstadoDerivacion.CONFIRMADA:
        derivacion.confirmada_en = ahora
    if estado == EstadoDerivacion.ATENDIDA:
        derivacion.atendida_en = ahora
    registrar(
        db,
        usuario_id=None,
        usuario_rut=None,
        accion="ACTUALIZAR_DERIVACION",
        entidad="derivaciones",
        entidad_id=derivacion.id,
        detalles={"estado": estado.value},
    )
    db.commit()
    db.refresh(derivacion)
    return derivacion


def crear_control(db: Session, usuario: Usuario, datos: ControlIn) -> ControlPeriodico:
    control = ControlPeriodico(
        usuario_id=usuario.id,
        familiar_id=datos.familiar_id,
        profesional_id=datos.profesional_id,
        tipo=datos.tipo,
        periodicidad_dias=datos.periodicidad_dias,
        proxima_fecha=datos.proxima_fecha,
    )
    db.add(control)
    db.commit()
    db.refresh(control)
    return control


# --------------------------------------------------------------------------- #
# Reportes (HU-10)
# --------------------------------------------------------------------------- #
def reporte_asistencia(db: Session, fecha_desde: date | None, fecha_hasta: date | None) -> list[dict]:
    consulta = select(HoraMedica, Profesional).join(
        Profesional, HoraMedica.profesional_id == Profesional.id
    )
    if fecha_desde is not None or fecha_hasta is not None:
        consulta = consulta.join(Cupo, HoraMedica.cupo_id == Cupo.id)
        if fecha_desde is not None:
            consulta = consulta.where(Cupo.fecha >= fecha_desde)
        if fecha_hasta is not None:
            consulta = consulta.where(Cupo.fecha <= fecha_hasta)

    agrupado: dict[str, dict] = {}
    for hora, profesional in db.execute(consulta).all():
        fila = agrupado.setdefault(
            profesional.nombre,
            {
                "profesional": profesional.nombre,
                "reservadas": 0,
                "atendidas": 0,
                "canceladas": 0,
                "inasistencias": 0,
                "total": 0,
            },
        )
        fila["total"] += 1
        if hora.estado in (EstadoHora.RESERVADA, EstadoHora.CONFIRMADA):
            fila["reservadas"] += 1
        elif hora.estado == EstadoHora.ATENDIDA:
            fila["atendidas"] += 1
        elif hora.estado == EstadoHora.CANCELADA:
            fila["canceladas"] += 1
        elif hora.estado in (EstadoHora.INASISTENCIA, EstadoHora.INASISTENCIA_AVISADA):
            fila["inasistencias"] += 1

    filas = list(agrupado.values())
    for fila in filas:
        total = fila["total"] or 1
        fila["porcentaje_asistencia"] = round(fila["atendidas"] * 100 / total, 2)
    return sorted(filas, key=lambda x: x["profesional"])
