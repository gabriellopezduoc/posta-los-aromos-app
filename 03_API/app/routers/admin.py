"""HU-07B: administración de roles (JWT propio, RBAC)."""

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.audit import registrar
from app.database import get_db
from app.models import Rol, RolCatalogo, Usuario
from app.schemas import CambiarRolIn, RolOut, UsuarioOut
from app.security import get_current_user, require_roles

router = APIRouter(prefix="/admin", tags=["Administración"])


@router.get("/roles", response_model=list[RolOut])
def listar_roles(
    _: Usuario = Depends(require_roles(Rol.ADMIN)), db: Session = Depends(get_db)
) -> list[RolCatalogo]:
    return list(db.scalars(select(RolCatalogo).order_by(RolCatalogo.id)).all())


@router.patch("/usuarios/{usuario_id}/rol", response_model=UsuarioOut)
def cambiar_rol(
    usuario_id: int,
    datos: CambiarRolIn,
    request: Request,
    administrador: Usuario = Depends(require_roles(Rol.ADMIN)),
    db: Session = Depends(get_db),
) -> Usuario:
    usuario = db.get(Usuario, usuario_id)
    if usuario is None:
        raise HTTPException(status_code=404, detail="Usuario no encontrado")
    anterior = usuario.rol
    usuario.rol = datos.rol
    registrar(
        db,
        usuario_id=administrador.id,
        usuario_rut=administrador.rut,
        accion="CAMBIAR_ROL",
        entidad="usuarios",
        entidad_id=usuario.id,
        detalles={"antes": anterior.value, "despues": datos.rol.value},
        ip=request.client.host if request.client else None,
    )
    db.commit()
    db.refresh(usuario)
    return usuario
