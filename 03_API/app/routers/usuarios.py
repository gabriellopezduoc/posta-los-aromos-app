"""HU-02 / HU-07B: representados (REG-04) y administración de usuarios."""

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.audit import registrar
from app.database import get_db
from app.models import Familiar, Padron, Rol, Usuario
from app.schemas import FamiliarIn, FamiliarOut, PadronOut, UsuarioOut
from app.security import get_current_user, require_roles
from app.services import contar_representados, formatear_rut, normalizar_rut, validar_rut

router = APIRouter(tags=["Usuarios y representados"])


@router.post(
    "/representados", response_model=FamiliarOut, status_code=status.HTTP_201_CREATED
)
@router.post(
    "/usuarios/familiares", response_model=FamiliarOut, status_code=status.HTTP_201_CREATED,
    include_in_schema=False,
)
def registrar_representado(
    datos: FamiliarIn,
    request: Request,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Familiar:
    rut = normalizar_rut(datos.rut)
    if not validar_rut(rut):
        raise HTTPException(status_code=400, detail="RUT del representado inválido")

    existe = db.scalar(
        select(Familiar).where(Familiar.tutor_id == usuario.id, Familiar.rut == rut)
    )
    if existe is not None:
        raise HTTPException(status_code=409, detail="Ese representado ya está registrado")

    # REG-04: máximo 5 activos.
    if contar_representados(db, usuario.id) >= 5:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="REG-04: el máximo es 5 representados activos",
        )

    familiar = Familiar(
        tutor_id=usuario.id,
        rut=formatear_rut(rut),
        nombres=datos.nombres.strip(),
        apellidos=datos.apellidos.strip(),
        fecha_nacimiento=datos.fecha_nacimiento,
        parentesco=datos.parentesco,
    )
    db.add(familiar)
    db.flush()
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="REGISTRAR_REPRESENTADO",
        entidad="familiares",
        entidad_id=familiar.id,
        ip=request.client.host if request.client else None,
    )
    db.commit()
    db.refresh(familiar)
    return familiar


@router.get("/representados", response_model=list[FamiliarOut])
@router.get("/usuarios/familiares", response_model=list[FamiliarOut], include_in_schema=False)
def listar_representados(
    usuario: Usuario = Depends(get_current_user), db: Session = Depends(get_db)
) -> list[Familiar]:
    return list(
        db.scalars(
            select(Familiar).where(Familiar.tutor_id == usuario.id, Familiar.activo.is_(True))
        ).all()
    )


@router.delete("/representados/{representado_id}", status_code=status.HTTP_204_NO_CONTENT)
def desactivar_representado(
    representado_id: int,
    usuario: Usuario = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> None:
    familiar = db.get(Familiar, representado_id)
    if familiar is None or familiar.tutor_id != usuario.id:
        raise HTTPException(status_code=404, detail="Representado no encontrado")
    familiar.activo = False
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="DESACTIVAR_REPRESENTADO",
        entidad="familiares",
        entidad_id=familiar.id,
    )
    db.commit()


@router.get("/usuarios", response_model=list[UsuarioOut])
def listar_usuarios(
    _: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> list[Usuario]:
    return list(db.scalars(select(Usuario).where(Usuario.activo.is_(True))).all())


@router.get("/padron", response_model=list[PadronOut])
def consultar_padron(
    _: Usuario = Depends(require_roles(Rol.SALUD, Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> list[Padron]:
    """REG-01: consulta del padrón simulado (solo personal de salud/admin)."""
    return list(db.scalars(select(Padron).order_by(Padron.apellidos)).all())
