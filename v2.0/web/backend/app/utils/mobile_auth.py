from functools import wraps

from flask import g, request

from app.services.mobile_auth_service import access_session
from app.utils.auth import valid_admin_token
from app.utils.helpers import Response


def mobile_required(function):
    @wraps(function)
    def wrapped(*args, **kwargs):
        token = request.headers.get('Authorization', '')
        session = access_session(token[7:] if token.startswith('Bearer ') else '')
        if not session:
            return Response.error('Inicia sesión para continuar.', 401, 'MOBILE_SESSION_REQUIRED')
        g.mobile_session, g.mobile_account, g.mobile_user = session, session.account, session.account.user
        return function(*args, **kwargs)
    return wrapped


def client_or_admin_required(function):
    @wraps(function)
    def wrapped(*args, **kwargs):
        header = request.headers.get('Authorization', '')
        token = header[7:] if header.startswith('Bearer ') else ''
        if valid_admin_token(token):
            return function(*args, **kwargs)
        return mobile_required(function)(*args, **kwargs)
    return wrapped
