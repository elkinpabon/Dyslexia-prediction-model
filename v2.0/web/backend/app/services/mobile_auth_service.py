import hashlib
import secrets
import smtplib
import unicodedata
from datetime import datetime, timedelta
from email.message import EmailMessage
from email.utils import make_msgid
from pathlib import Path
from uuid import uuid4
from functools import lru_cache

from flask import current_app, render_template
from sqlalchemy import select, update
from sqlalchemy.orm import joinedload
from sqlalchemy.exc import IntegrityError
from werkzeug.security import check_password_hash, generate_password_hash

from app.models.database import User, db
from app.models.mobile_auth import RecuperacionContrasena, SesionAcceso


RESET_MINUTES = 15


class AccountError(Exception):
    def __init__(self, message, status=400, code='INVALID_ACCOUNT_DATA'):
        super().__init__(message)
        self.status, self.code = status, code


def canonical(value):
    return unicodedata.normalize('NFKC', value).strip().casefold()


def token_hash(token):
    return hashlib.sha256(token.encode('utf-8')).hexdigest()


def valid_password(password):
    if not isinstance(password, str) or not 8 <= len(password) <= 256:
        raise AccountError('La contraseña debe tener entre 8 y 256 caracteres.')
    return password


def account_input(data):
    username, email, name, age = (data.get(k) for k in ('username', 'email', 'name', 'age'))
    if not isinstance(username, str) or not 3 <= len(username.strip()) <= 64 or len(canonical(username)) > 128:
        raise AccountError('El usuario debe tener entre 3 y 64 caracteres.')
    if (not isinstance(email, str) or len(email.strip()) > 254 or len(canonical(email)) > 254
            or email.count('@') != 1 or not all(email.strip().split('@'))
            or any(c.isspace() for c in email.strip())):
        raise AccountError('Ingresa un correo electrónico válido.')
    if not isinstance(name, str) or not 1 <= len(name.strip()) <= 100:
        raise AccountError('El nombre debe tener entre 1 y 100 caracteres.')
    if isinstance(age, bool) or not isinstance(age, int) or not 1 <= age <= 120:
        raise AccountError('La edad del tutor debe estar entre 1 y 120 años.')
    return username.strip(), email.strip(), name.strip(), age, valid_password(data.get('password'))


def _password_hash(password):
    iterations = current_app.config['MOBILE_PASSWORD_ITERATIONS']
    return generate_password_hash(password, method=f'pbkdf2:sha256:{iterations}', salt_length=16)


@lru_cache(maxsize=4)
def _dummy_hash(iterations):
    return generate_password_hash(secrets.token_urlsafe(32), method=f'pbkdf2:sha256:{iterations}')


def cuenta_disponible(account):
    return account is not None and account.password_hash is not None and account.status == 'activa'


def issue_session(account, session=None):
    now = datetime.utcnow()
    access, refresh = secrets.token_urlsafe(48), secrets.token_urlsafe(48)
    session = session or SesionAcceso(id=uuid4().hex, account_id=account.id)
    session.access_hash, session.refresh_hash = token_hash(access), token_hash(refresh)
    session.access_expires_at = now + timedelta(seconds=current_app.config['MOBILE_ACCESS_SECONDS'])
    session.refresh_expires_at = now + timedelta(seconds=current_app.config['MOBILE_REFRESH_SECONDS'])
    db.session.add(session)
    return {'access_token': access, 'refresh_token': refresh,
            'access_expires_at': session.access_expires_at.isoformat() + 'Z',
            'refresh_expires_at': session.refresh_expires_at.isoformat() + 'Z',
            'profile': account.profile()}


def register(data):
    username, email, name, age, password = account_input(data)
    credenciales = dict(id=uuid4().hex, username=username, username_key=canonical(username),
                        email=email, email_key=canonical(email), password_hash=_password_hash(password))
    account = User(**credenciales, name=name, age=age, gender='M')
    try:
        db.session.add(account)
        db.session.flush()
        from app.services.learning_service import set_adult_role
        set_adult_role(account, data.get('is_teacher', False))
        result = issue_session(account)
        db.session.commit()
        return result
    except IntegrityError:
        db.session.rollback()
        raise AccountError('El usuario o el correo ya está registrado.', 409, 'ACCOUNT_EXISTS') from None


def login(data):
    username, password = data.get('username'), data.get('password')
    if not isinstance(username, str) or len(username) > 254 or not isinstance(password, str) or len(password) > 256:
        raise AccountError('Usuario o contraseña incorrectos.', 401, 'INVALID_CREDENTIALS')
    account = db.session.scalar(select(User).where(User.username_key == canonical(username)))
    disponible = cuenta_disponible(account)
    stored = account.password_hash if disponible else _dummy_hash(current_app.config['MOBILE_PASSWORD_ITERATIONS'])
    if not check_password_hash(stored, password) or not disponible:
        raise AccountError('Usuario o contraseña incorrectos.', 401, 'INVALID_CREDENTIALS')
    result = issue_session(account)
    db.session.commit()
    return result


def refresh(token):
    if not isinstance(token, str) or not 20 <= len(token) <= 256:
        raise AccountError('Inicia sesión de nuevo.', 401, 'SESSION_EXPIRED')
    session = db.session.scalar(select(SesionAcceso).where(
        SesionAcceso.refresh_hash == token_hash(token)).with_for_update())
    if (not session or session.revoked_at or session.refresh_expires_at <= datetime.utcnow()
            or not cuenta_disponible(session.account)):
        db.session.rollback()
        raise AccountError('La sesión ha expirado. Inicia sesión de nuevo.', 401, 'SESSION_EXPIRED')
    result = issue_session(session.account, session)
    db.session.commit()
    return result


def access_session(token):
    if not token or len(token) > 256:
        return None
    # Una sola consulta: voz y perfiles no necesitan tres viajes a TiDB
    # para resolver sesión → cuenta → tutor en cada solicitud.
    session = db.session.scalar(select(SesionAcceso).options(
        joinedload(SesionAcceso.account).joinedload(User.learning_profile),
    ).where(SesionAcceso.access_hash == token_hash(token)))
    if not session or session.revoked_at or session.access_expires_at <= datetime.utcnow():
        return None
    if not cuenta_disponible(session.account):
        return None
    return session


def revoke_session(session):
    session.revoked_at = datetime.utcnow()
    db.session.commit()


def send_reset_email(email, token):
    message = EmailMessage()
    message['Subject'] = 'DyslexiaApp: restablecimiento de contraseña'
    message['From'] = current_app.config['SMTP_FROM']
    message['To'] = email
    message.set_content(
        f'DyslexiaApp\n\nRestablece tu contraseña\n\n'
        f'Copia este código y pégalo en la pantalla Recuperar contraseña de la app:\n\n{token}\n\n'
        f'Válido durante {RESET_MINUTES} minutos. Úsalo una sola vez.\n\n'
        'Si no solicitaste este código, puedes ignorar el mensaje. Tu contraseña seguirá igual.'
    )
    logo_cid = make_msgid()
    message.add_alternative(render_template(
        'emails/recuperar_contrasena.html', token=token, minutos=RESET_MINUTES, logo_cid=logo_cid[1:-1],
    ), subtype='html')
    logo = Path(current_app.root_path) / 'templates' / 'emails' / 'icono_dyslexiapp.png'
    message.get_payload()[-1].add_related(logo.read_bytes(), maintype='image', subtype='png', cid=logo_cid)
    with smtplib.SMTP(current_app.config['SMTP_HOST'], current_app.config['SMTP_PORT'], timeout=15) as smtp:
        if current_app.config['SMTP_STARTTLS']:
            import ssl
            smtp.starttls(context=ssl.create_default_context())
        if current_app.config['SMTP_USER']:
            smtp.login(current_app.config['SMTP_USER'], current_app.config['SMTP_PASSWORD'])
        smtp.send_message(message)


def request_password_reset(email):
    if not current_app.config['SMTP_HOST'] or not current_app.config['SMTP_FROM']:
        raise AccountError('La recuperación por correo aún no está configurada en el servidor.', 503, 'MAIL_NOT_CONFIGURED')
    if not isinstance(email, str) or len(email) > 254:
        raise AccountError('Ingresa un correo válido.')
    account = db.session.scalar(select(User).where(User.email_key == canonical(email)))
    if cuenta_disponible(account):
        token = secrets.token_urlsafe(24)
        reset = RecuperacionContrasena(id=uuid4().hex, account_id=account.id,
                                       token_hash=token_hash(token), expires_at=datetime.utcnow() + timedelta(minutes=RESET_MINUTES))
        db.session.add(reset)
        try:
            send_reset_email(account.email, token)
            db.session.commit()
        except Exception:
            db.session.rollback()
            raise AccountError('No se pudo enviar el correo. Inténtalo más tarde.', 503, 'MAIL_UNAVAILABLE') from None


def reset_password(token, password):
    valid_password(password)
    if not isinstance(token, str) or not 20 <= len(token) <= 256:
        raise AccountError('El código no es válido o ha caducado.')
    reset = db.session.scalar(select(RecuperacionContrasena).where(
        RecuperacionContrasena.token_hash == token_hash(token)).with_for_update())
    now = datetime.utcnow()
    if not reset or reset.used_at or reset.expires_at <= now or not cuenta_disponible(reset.account):
        raise AccountError('El código no es válido o ha caducado.')
    reset.account.password_hash = _password_hash(password)
    db.session.execute(update(RecuperacionContrasena).where(
        RecuperacionContrasena.account_id == reset.account_id).values(used_at=now))
    db.session.execute(update(SesionAcceso).where(SesionAcceso.account_id == reset.account_id).values(revoked_at=now))
    db.session.commit()
