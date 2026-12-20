"""API móvil autenticada: ninguna identidad de tutor se toma del cliente."""

import time
from collections import OrderedDict, deque
from datetime import date
from functools import wraps
from threading import Lock
from uuid import uuid4

from flask import Blueprint, current_app, g, request
from sqlalchemy import select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import selectinload

from app.models.database import Child, TestResult, db
from app.models.mobile_auth import MobileChildProfile, child_profile
from app.services import mobile_auth_service as accounts
from app.utils.helpers import Response
from app.utils.mobile_auth import mobile_required

mobile_bp = Blueprint('mobile', __name__, url_prefix='/api')
_attempts, _attempt_lock = OrderedDict(), Lock()


def auth_limited(function):
    @wraps(function)
    def wrapped(*args, **kwargs):
        now = time.monotonic()
        key = (request.remote_addr, request.endpoint)
        with _attempt_lock:
            queue = _attempts.setdefault(key, deque())
            _attempts.move_to_end(key)
            while queue and now - queue[0] >= 60:
                queue.popleft()
            if len(queue) >= current_app.config['MOBILE_AUTH_MAX_REQUESTS']:
                return Response.error('Demasiados intentos. Espera un minuto.', 429, 'AUTH_RATE_LIMIT')
            queue.append(now)
            while len(_attempts) > 4096:
                _attempts.popitem(last=False)
        return function(*args, **kwargs)
    return wrapped


def body():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        raise accounts.AccountError('Se requiere un objeto JSON.')
    return data


@mobile_bp.errorhandler(accounts.AccountError)
def account_error(error):
    db.session.rollback()
    return Response.error(str(error), error.status, error.code)


@mobile_bp.errorhandler(SQLAlchemyError)
def storage_error(error):
    db.session.rollback()
    current_app.logger.warning('Operación móvil de persistencia fallida (%s)', type(error).__name__)
    return Response.error('No se pudo completar la operación. Inténtalo de nuevo.', 503, 'STORAGE_UNAVAILABLE')


@mobile_bp.before_request
def comprobar_pausa_autenticacion():
    if (request.path.startswith('/api/auth/') and request.method in {'POST', 'PUT', 'DELETE'}
            and current_app.config['AUTENTICACION_PAUSADA']):
        return Response.error('El acceso está en mantenimiento. Intenta de nuevo en unos minutos.',
                              503, 'STORAGE_UNAVAILABLE')


@mobile_bp.post('/auth/register')
@auth_limited
def register():
    return Response.success(accounts.register(body()), 'Cuenta creada', 201)


@mobile_bp.post('/auth/login')
@auth_limited
def login():
    return Response.success(accounts.login(body()), 'Sesión iniciada')


@mobile_bp.post('/auth/refresh')
@auth_limited
def refresh():
    return Response.success(accounts.refresh(body().get('refresh_token')), 'Sesión renovada')


@mobile_bp.post('/auth/logout')
@mobile_required
def logout():
    accounts.revoke_session(g.mobile_session)
    return Response.success(message='Sesión cerrada')


@mobile_bp.route('/auth/me', methods=['GET', 'PUT', 'DELETE'])
@mobile_required
def me():
    if request.method == 'DELETE':
        db.session.delete(g.mobile_user)
        db.session.commit()
        return Response.success(message='Cuenta y datos eliminados del servidor')
    if request.method == 'PUT':
        data = body()
        name, age = data.get('name'), data.get('age')
        if not isinstance(name, str) or not 1 <= len(name.strip()) <= 100:
            raise accounts.AccountError('El nombre debe tener entre 1 y 100 caracteres.')
        if isinstance(age, bool) or not isinstance(age, int) or not 1 <= age <= 120:
            raise accounts.AccountError('La edad debe estar entre 1 y 120 años.')
        accounts.actualizar_nombre_y_edad(g.mobile_user, name.strip(), age)
        db.session.commit()
    return Response.success(g.mobile_account.profile())


@mobile_bp.post('/auth/password/reset/request')
@auth_limited
def request_reset():
    accounts.request_password_reset(body().get('email'))
    return Response.success(message='Si el correo está registrado, recibirás un código de recuperación.')


@mobile_bp.post('/auth/password/reset/confirm')
@auth_limited
def confirm_reset():
    data = body()
    accounts.reset_password(data.get('token'), data.get('password'))
    return Response.success(message='Contraseña restablecida. Inicia sesión de nuevo.')


def owned_child(child_id):
    child = db.session.scalar(select(Child).where(Child.id == child_id, Child.user_id == g.mobile_user.id))
    if not child:
        raise accounts.AccountError('Perfil no encontrado.', 404, 'CHILD_NOT_FOUND')
    return child


def child_input(data):
    name, age, gender = data.get('name'), data.get('age'), data.get('gender', 'Male')
    if not isinstance(name, str) or not 1 <= len(name.strip()) <= 100:
        raise accounts.AccountError('Ingresa un nombre de hasta 100 caracteres.')
    if isinstance(age, bool) or not isinstance(age, int) or not 1 <= age <= 25:
        raise accounts.AccountError('La edad del niño debe estar entre 1 y 25 años.')
    if gender not in ('Male', 'Female', 'M', 'F'):
        raise accounts.AccountError('Género no válido.')
    if data.get('consent') is not True:
        raise accounts.AccountError('Confirma el consentimiento del tutor para guardar el perfil.', 400, 'CONSENT_REQUIRED')
    for key in ('native_lang', 'other_lang'):
        if key in data and not isinstance(data[key], bool):
            raise accounts.AccountError('Los campos de idioma deben ser booleanos.')
    birthday = data.get('birth_date')
    try:
        birthday = date.fromisoformat(birthday) if birthday else None
    except (ValueError, TypeError):
        raise accounts.AccountError('Fecha de nacimiento no válida.') from None
    notes = data.get('notes')
    if notes is not None and (not isinstance(notes, str) or len(notes) > 4000):
        raise accounts.AccountError('Las notas no pueden superar 4000 caracteres.')
    return {'name': name.strip(), 'age': age, 'gender': gender, 'birth_date': birthday}, {
        'native_lang': data.get('native_lang', True), 'other_lang': data.get('other_lang', False),
        'consent': True, 'notes': notes,
    }


@mobile_bp.route('/mobile/children', methods=['GET', 'POST'])
@mobile_required
def children():
    if request.method == 'GET':
        rows = db.session.scalars(select(Child).where(Child.user_id == g.mobile_user.id).order_by(Child.created_at)).all()
        return Response.success([child_profile(row) for row in rows])
    data = body()
    values, extra = child_input(data)
    room_id = data.get('classroom_id')
    if room_id is not None:
        from app.models.learning import ClassroomStudent
        from app.services.learning_service import classroom_for
        if not isinstance(room_id, str):
            raise accounts.AccountError('Indica un aula válida.')
        classroom_for(g.mobile_account.id, room_id)
    client_id = data.get('client_id') or uuid4().hex
    if not isinstance(client_id, str) or len(client_id) > 128:
        raise accounts.AccountError('Identificador local no válido.')
    existing = db.session.scalar(select(MobileChildProfile).where(
        MobileChildProfile.owner_id == g.mobile_user.id, MobileChildProfile.client_id == client_id))
    if existing:
        return Response.success(child_profile(existing.child))
    child = Child(id=uuid4().hex, user_id=g.mobile_user.id, **values)
    child.mobile_profile = MobileChildProfile(owner_id=g.mobile_user.id, client_id=client_id, **extra)
    db.session.add(child)
    if room_id is not None:
        db.session.flush()
        db.session.add(ClassroomStudent(child_id=child.id, classroom_id=room_id))
    db.session.commit()
    return Response.success(child_profile(child), 'Perfil creado', 201)


@mobile_bp.route('/mobile/children/<child_id>', methods=['GET', 'PUT', 'DELETE'])
@mobile_required
def child(child_id):
    record = owned_child(child_id)
    if request.method == 'DELETE':
        db.session.delete(record)
        db.session.commit()
        return Response.success(message='Perfil y resultados eliminados')
    if request.method == 'PUT':
        values, extra = child_input(body())
        for key, value in values.items():
            setattr(record, key, value)
        if record.mobile_profile is None:
            record.mobile_profile = MobileChildProfile(owner_id=g.mobile_user.id, client_id=record.id)
        for key, value in extra.items():
            setattr(record.mobile_profile, key, value)
        db.session.commit()
    return Response.success(child_profile(record))


@mobile_bp.get('/mobile/results')
@mobile_required
def results():
    try:
        offset = max(0, int(request.args.get('offset', 0)))
        limit = min(200, max(1, int(request.args.get('limit', 200))))
    except ValueError:
        raise accounts.AccountError('Paginación no válida.') from None
    rows = db.session.scalars(select(TestResult).options(selectinload(TestResult.rounds)).where(TestResult.user_id == g.mobile_user.id)
                              .order_by(TestResult.id).offset(offset).limit(limit)).all()
    data = []
    for row in rows:
        details = row.details if isinstance(row.details, dict) else {}
        data.append({**row.to_dict(), 'details': {**details,
            'server_result_id': row.id, 'risk_level': row.risk_level,
            'averageAccuracy': details.get('global_accuracy', 0),
            'totalClicks': row.total_clicks or 0, 'totalHits': row.total_hits or 0,
            'totalMisses': row.total_misses or 0,
            'rounds': [{'roundNumber': round_.round_number, 'clicks': round_.clicks,
                        'hits': round_.hits, 'misses': round_.misses, 'score': round_.score,
                        'accuracy': round_.hits / round_.clicks if round_.clicks else 0,
                        'missrate': round_.misses / round_.clicks if round_.clicks else 0}
                       for round_ in sorted(row.rounds, key=lambda value: value.round_number)],
        }})
    return Response.success(data)
