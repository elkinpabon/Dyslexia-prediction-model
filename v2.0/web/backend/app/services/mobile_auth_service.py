import hashlib
import secrets
import smtplib
import unicodedata
from datetime import datetime, timedelta
from email.message import EmailMessage
from uuid import uuid4
from functools import lru_cache

from flask import current_app
from sqlalchemy import select, update
from sqlalchemy.orm import joinedload
from sqlalchemy.exc import IntegrityError
from werkzeug.security import check_password_hash, generate_password_hash

from app.models.database import User, db
from app.models.mobile_auth import (
    Cuenta, MobileAccount, MobileSession, PasswordReset, RecuperacionContrasena, SesionAcceso,
)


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


def modelos_acceso():
    if current_app.config['AUTENTICACION_ESQUEMA_ESCOLAR']:
        return Cuenta, SesionAcceso, RecuperacionContrasena
    return MobileAccount, MobileSession, PasswordReset


def cuenta_disponible(account):
    return (account is not None and account.password_hash is not None
            and (not isinstance(account, Cuenta) or account.status == 'activa'))


def issue_session(account, session=None):
    now = datetime.utcnow()
    access, refresh = secrets.token_urlsafe(48), secrets.token_urlsafe(48)
    _, Sesion, _ = modelos_acceso()
    session = session or Sesion(id=uuid4().hex, account_id=account.id)
    session.access_hash, session.refresh_hash = token_hash(access), token_hash(refresh)
    session.access_expires_at = now + timedelta(seconds=current_app.config['MOBILE_ACCESS_SECONDS'])
    session.refresh_expires_at = now + timedelta(seconds=current_app.config['MOBILE_REFRESH_SECONDS'])
    db.session.add(session)
    if Sesion is SesionAcceso:
        anterior = db.session.get(MobileSession, session.id)
        if anterior is None:
            anterior = MobileSession(id=session.id, account_id=session.account_id)
            db.session.add(anterior)
        anterior.access_hash = session.access_hash
        anterior.refresh_hash = session.refresh_hash
        anterior.access_expires_at = session.access_expires_at
        anterior.refresh_expires_at = session.refresh_expires_at
    return {'access_token': access, 'refresh_token': refresh,
            'access_expires_at': session.access_expires_at.isoformat() + 'Z',
            'refresh_expires_at': session.refresh_expires_at.isoformat() + 'Z',
            'profile': account.profile()}


def register(data):
    username, email, name, age, password = account_input(data)
    credenciales = dict(id=uuid4().hex, username=username, username_key=canonical(username),
                        email=email, email_key=canonical(email), password_hash=_password_hash(password))
    anterior = MobileAccount(**credenciales)
    anterior.user = User(id=anterior.id, name=name, age=age, gender='M')
    ModeloCuenta, _, _ = modelos_acceso()
    account = anterior
    if ModeloCuenta is Cuenta:
        account = Cuenta(**credenciales, name=name, age=age, user=anterior.user)
    try:
        # Las asignaciones y roles anteriores aún tienen claves foráneas
        # hacia este perfil de compatibilidad.
        db.session.add(anterior)
        db.session.add(account)
        db.session.flush()
        if 'is_teacher' in data:
            from app.services.learning_service import set_adult_role
            set_adult_role(account, data['is_teacher'])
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
    ModeloCuenta, _, _ = modelos_acceso()
    account = db.session.scalar(select(ModeloCuenta).where(ModeloCuenta.username_key == canonical(username)))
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
    _, Sesion, _ = modelos_acceso()
    session = db.session.scalar(select(Sesion).where(
        Sesion.refresh_hash == token_hash(token)).with_for_update())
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
    ModeloCuenta, Sesion, _ = modelos_acceso()
    session = db.session.scalar(select(Sesion).options(
        joinedload(Sesion.account).joinedload(ModeloCuenta.user),
        joinedload(Sesion.account).joinedload(ModeloCuenta.learning_profile),
    ).where(Sesion.access_hash == token_hash(token)))
    if not session or session.revoked_at or session.access_expires_at <= datetime.utcnow():
        return None
    if not cuenta_disponible(session.account) or session.account.user is None:
        return None
    return session


def revoke_session(session):
    session.revoked_at = datetime.utcnow()
    if isinstance(session, SesionAcceso):
        db.session.execute(update(MobileSession).where(
            MobileSession.id == session.id).values(revoked_at=session.revoked_at))
    db.session.commit()


def actualizar_nombre_y_edad(user, name, age):
    user.name, user.age = name, age
    if user.cuenta_escolar is not None:
        user.cuenta_escolar.name, user.cuenta_escolar.age = name, age


def send_reset_email(email, token):
    message = EmailMessage()
    message['Subject'] = 'Recuperar acceso a DyslexiaApp'
    message['From'] = current_app.config['SMTP_FROM']
    message['To'] = email
    message.set_content('Tu código para restablecer la contraseña de DyslexiaApp es:\n\n' + token +
                        '\n\nPégalo en la pantalla Recuperar contraseña. Caduca en 15 minutos. Si no lo solicitaste, ignora este mensaje.')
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
    ModeloCuenta, _, Recuperacion = modelos_acceso()
    account = db.session.scalar(select(ModeloCuenta).where(ModeloCuenta.email_key == canonical(email)))
    if cuenta_disponible(account):
        token = secrets.token_urlsafe(24)
        reset = Recuperacion(id=uuid4().hex, account_id=account.id,
                             token_hash=token_hash(token), expires_at=datetime.utcnow() + timedelta(minutes=15))
        db.session.add(reset)
        if Recuperacion is RecuperacionContrasena:
            db.session.add(PasswordReset(id=reset.id, account_id=reset.account_id,
                                         token_hash=reset.token_hash, expires_at=reset.expires_at))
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
    _, Sesion, Recuperacion = modelos_acceso()
    reset = db.session.scalar(select(Recuperacion).where(
        Recuperacion.token_hash == token_hash(token)).with_for_update())
    now = datetime.utcnow()
    if not reset or reset.used_at or reset.expires_at <= now or not cuenta_disponible(reset.account):
        raise AccountError('El código no es válido o ha caducado.')
    reset.account.password_hash = _password_hash(password)
    if isinstance(reset.account, Cuenta):
        anterior = reset.account.user.mobile_account
        anterior.password_hash = reset.account.password_hash
        db.session.execute(update(MobileSession).where(
            MobileSession.account_id == reset.account_id).values(revoked_at=now))
        db.session.execute(update(PasswordReset).where(
            PasswordReset.account_id == reset.account_id).values(used_at=now))
    db.session.execute(update(Recuperacion).where(Recuperacion.account_id == reset.account_id).values(used_at=now))
    db.session.execute(update(Sesion).where(Sesion.account_id == reset.account_id).values(revoked_at=now))
    db.session.commit()
