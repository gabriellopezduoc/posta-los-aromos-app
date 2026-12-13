"""HU-01: registro (REG-01), login JWT propio y perfil."""

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.audit import registrar
from app.database import get_db
from app.models import Rol, Usuario
from app.schemas import LoginIn, RegistroIn, TokenOut, UsuarioOut
from app.security import create_access_token, get_current_user, hash_password, verify_password
from app.services import formatear_rut, normalizar_rut, validar_rut, verificar_padron

router = APIRouter(prefix="/auth", tags=["Autenticación"])


@router.post("/registro", response_model=UsuarioOut, status_code=status.HTTP_201_CREATED)
def registrar_usuario(
    datos: RegistroIn, request: Request, db: Session = Depends(get_db)
) -> Usuario:
    rut = normalizar_rut(datos.rut)
    if not validar_rut(rut):
        raise HTTPException(status_code=400, detail="RUT inválido")

    # REG-01: validación contra el padrón simulado.
    verificar_padron(db, rut)

    existe = db.scalar(select(Usuario).where(Usuario.rut == rut))
    if existe is not None:
        raise HTTPException(status_code=409, detail="El RUT ya está registrado")

    usuario = Usuario(
        rut=formatear_rut(rut),
        nombres=datos.nombres.strip(),
        apellidos=datos.apellidos.strip(),
        celular=datos.celular.strip(),
        email=datos.email,
        password_hash=hash_password(datos.password),
        rol=Rol.PACIENTE,
        inscripcion_vigente=True,
    )
    db.add(usuario)
    db.flush()
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="REGISTRO_USUARIO",
        entidad="usuarios",
        entidad_id=usuario.id,
        ip=request.client.host if request.client else None,
    )
    db.commit()
    db.refresh(usuario)
    return usuario


@router.post("/login", response_model=TokenOut)
def login(datos: LoginIn, request: Request, db: Session = Depends(get_db)) -> TokenOut:
    rut = formatear_rut(datos.rut) if validar_rut(datos.rut) else normalizar_rut(datos.rut)
    usuario = db.scalar(select(Usuario).where(Usuario.rut.in_([rut, normalizar_rut(datos.rut)])))
    if (
        usuario is None
        or not usuario.activo
        or not verify_password(datos.password, usuario.password_hash)
    ):
        raise HTTPException(status_code=401, detail="RUT o contraseña incorrectos")

    token = create_access_token({"sub": usuario.rut, "rol": usuario.rol.value})
    registrar(
        db,
        usuario_id=usuario.id,
        usuario_rut=usuario.rut,
        accion="LOGIN",
        entidad="usuarios",
        entidad_id=usuario.id,
        ip=request.client.host if request.client else None,
    )
    db.commit()
    return TokenOut(access_token=token, rol=usuario.rol)


@router.get("/me", response_model=UsuarioOut)
def perfil(usuario: Usuario = Depends(get_current_user)) -> Usuario:
    return usuario
