"""Autenticación del panel de administración.

Dos niveles de acceso a la API:
  1. X-Api-Key (app móvil y panel): la exige `create_app` para todo /api/*.
  2. Token de administrador (solo panel): los endpoints que exponen datos
     de menores (/users, /children, /results, /statistics) exigen además
     un token firmado emitido por POST /api/admin/login.

El token es un URLSafeTimedSerializer firmado con SECRET_KEY: sin estado
en el servidor, con expiración por edad (ADMIN_TOKEN_MAX_AGE).
"""

from functools import wraps

from flask import current_app, request
from itsdangerous import BadSignature, SignatureExpired, URLSafeTimedSerializer

from app.utils.helpers import Response

_TOKEN_SALT = "admin-panel-token"


def _serializer() -> URLSafeTimedSerializer:
    return URLSafeTimedSerializer(
        current_app.config["SECRET_KEY"], salt=_TOKEN_SALT
    )


def generate_admin_token(username: str) -> str:
    """Emite un token firmado para el administrador autenticado."""
    return _serializer().dumps({"username": username})


def valid_admin_token(token):
    try:
        data = _serializer().loads(token, max_age=current_app.config['ADMIN_TOKEN_MAX_AGE'])
        return isinstance(data, dict) and data.get('username') == current_app.config['ADMIN_USERNAME']
    except (BadSignature, SignatureExpired):
        return False


def admin_required(f):
    """Exige un token de administrador válido en `Authorization: Bearer`."""

    @wraps(f)
    def wrapper(*args, **kwargs):
        header = request.headers.get("Authorization", "")
        token = header[7:] if header.startswith("Bearer ") else None
        if not token:
            return Response.error(
                "Se requiere sesión de administrador", 401,
                error_code="ADMIN_REQUIRED",
            )
        try:
            _serializer().loads(
                token, max_age=current_app.config["ADMIN_TOKEN_MAX_AGE"]
            )
        except SignatureExpired:
            return Response.error(
                "La sesión ha expirado; inicia sesión de nuevo", 401,
                error_code="ADMIN_TOKEN_EXPIRED",
            )
        except BadSignature:
            return Response.error(
                "Token de administrador inválido", 401,
                error_code="ADMIN_TOKEN_INVALID",
            )
        return f(*args, **kwargs)

    return wrapper
