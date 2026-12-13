"""Alias de compatibilidad: /horas apunta a la misma lógica que /citas.

El contrato canónico es /citas; se mantiene /horas para no romper clientes
o pruebas creadas antes de la reorganización del paquete.
"""

from fastapi import APIRouter, Depends, Header, HTTPException, status  # noqa: F401
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Cupo, HoraMedica, Rol, Usuario
from app.schemas import (
    ConfirmarCodigoIn,
    HoraCreateIn,
    HoraOut,
    InasistenciaIn,
    OtpEstadoOut,
    ReenviarCodigoOut,
    ReprogramarIn,
)
from app.security import get_current_user, require_roles
from app.services import (
    avisar_inasistencia,
    cancelar_hora,
    confirmar_con_codigo,
    confirmar_hora,
    estado_otp,
    guardar_idempotencia,
    marcar_atendida,
    obtener_idempotencia,
    reenviar_codigo,
    reprogramar_hora,
    reservar_hora,
)

router = APIRouter(prefix="/horas", tags=["Horas médicas (alias)"])


@router.post("", response_model=HoraOut, status_code=status.HTTP_201_CREATED)
def solicitar_hora(
    datos: HoraCreateIn,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key"),
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> HoraOut | dict:
    clave = idempotency_key or datos.client_request_id
    if clave:
        previa = obtener_idempotencia(db, usuario.id, clave)
        if previa is not None:
            return previa
    hora = reservar_hora(db, usuario, datos)
    respuesta = HoraOut.model_validate(hora).model_dump(mode="json")
    if clave:
        guardar_idempotencia(db, usuario.id, clave, "reservar_hora", respuesta)
        db.commit()
    return respuesta


@router.get("/mias", response_model=list[HoraOut])
def mis_horas(
    usuario: Usuario = Depends(get_current_user), db: Session = Depends(get_db)
) -> list[HoraMedica]:
    return list(
        db.scalars(
            select(HoraMedica)
            .where(HoraMedica.paciente_id == usuario.id)
            .order_by(HoraMedica.creada_en.desc())
        ).all()
    )


@router.get("/agenda", response_model=list[HoraOut])
def agenda_profesional(
    profesional_id: int,
    fecha: str | None = None,
    _: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> list[HoraMedica]:
    consulta = select(HoraMedica).where(HoraMedica.profesional_id == profesional_id)
    if fecha:
        consulta = consulta.where(
            HoraMedica.cupo_id.in_(select(Cupo.id).where(Cupo.fecha == fecha))
        )
    return list(db.scalars(consulta.order_by(HoraMedica.id)).all())


@router.get("/{hora_id}", response_model=HoraOut)
def detalle_hora(
    hora_id: int,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> HoraMedica:
    hora = db.get(HoraMedica, hora_id)
    if hora is None:
        raise HTTPException(status_code=404, detail="Hora no encontrada")
    if hora.paciente_id != usuario.id and usuario.rol not in (Rol.SALUD, Rol.ADMIN):
        raise HTTPException(status_code=403, detail="No puedes ver esta hora")
    return hora


@router.post("/{hora_id}/confirmar-codigo", response_model=HoraOut)
def confirmar_codigo(
    hora_id: int,
    datos: ConfirmarCodigoIn,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> HoraMedica:
    return confirmar_con_codigo(db, usuario, hora_id, datos.codigo)


@router.post("/{hora_id}/reenviar-codigo", response_model=ReenviarCodigoOut)
def reenviar(
    hora_id: int,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict:
    return reenviar_codigo(db, usuario, hora_id)


@router.get("/{hora_id}/estado-otp", response_model=OtpEstadoOut)
def estado_codigo(
    hora_id: int,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict:
    return estado_otp(db, usuario, hora_id)


@router.post("/{hora_id}/reprogramar", response_model=HoraOut)
def reprogramar(
    hora_id: int,
    datos: ReprogramarIn,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> HoraMedica:
    return reprogramar_hora(db, usuario, hora_id, datos.cupo_id)


@router.post("/{hora_id}/cancelar", response_model=HoraOut)
def cancelar(
    hora_id: int,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> HoraMedica:
    return cancelar_hora(db, usuario, hora_id)


@router.post("/{hora_id}/inasistencia", status_code=status.HTTP_201_CREATED)
def inasistencia(
    hora_id: int,
    datos: InasistenciaIn,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return avisar_inasistencia(db, usuario, hora_id, datos)


@router.patch("/{hora_id}/confirmar", response_model=HoraOut)
def confirmar(
    hora_id: int,
    usuario: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> HoraMedica:
    hora = db.get(HoraMedica, hora_id)
    if hora is None:
        raise HTTPException(status_code=404, detail="Hora no encontrada")
    return confirmar_hora(db, hora, usuario)


@router.patch("/{hora_id}/atendida", response_model=HoraOut)
def marcar_atendida_endpoint(
    hora_id: int,
    usuario: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> HoraMedica:
    hora = db.get(HoraMedica, hora_id)
    if hora is None:
        raise HTTPException(status_code=404, detail="Hora no encontrada")
    return marcar_atendida(db, hora, usuario)
