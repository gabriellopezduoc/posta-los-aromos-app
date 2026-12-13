"""Autenticación JWT y control de acceso por roles (R13)."""

from __future__ import annotations

from datetime import timedelta

from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from jose import JWTError, jwt
from passlib.context import CryptContext
from sqlalchemy.orm import Session

from app.config import get_settings
from app.database import get_db
from app.models import Rol, Usuario
from app.scheduling import ahora_utc_naive

settings = get_settings()
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/login")


def hash_password(password: str) -> str:
    return pwd_context.hash(password)


def verify_password(plain: str, hashed: str) -> bool:
    return pwd_context.verify(plain, hashed)


def create_access_token(data: dict, expires_delta: timedelta | None = None) -> str:
    a_copiar = data.copy()
    expire = ahora_utc_naive() + (
        expires_delta or timedelta(minutes=settings.access_token_expire_minutes)
    )
    a_copiar.update({"exp": expire})
    return jwt.encode(a_copiar, settings.secret_key, algorithm=settings.algorithm)


def get_current_user(
    token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)
) -> Usuario:
    credenciales_invalidas = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Credenciales inválidas o expiradas",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(
            token, settings.secret_key, algorithms=[settings.algorithm]
        )
        rut: str | None = payload.get("sub")
        if rut is None:
            raise credenciales_invalidas
    except JWTError:
        raise credenciales_invalidas

    # El token guarda el RUT canónico (con guion), pero se aceptan ambas formas.
    con_guion = f"{rut[:-1]}-{rut[-1]}" if len(rut) > 1 and "-" not in rut else rut
    usuario = db.query(Usuario).filter(Usuario.rut.in_([rut, con_guion])).first()
    if usuario is None or not usuario.activo:
        raise credenciales_invalidas
    return usuario


def require_roles(*roles: Rol):
    """Fábrica de dependencias: permite solo a los roles indicados."""

    def _check(usuario: Usuario = Depends(get_current_user)) -> Usuario:
        if usuario.rol not in roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=f"Requiere uno de estos roles: {[r.value for r in roles]}",
            )
        return usuario

    return _check
