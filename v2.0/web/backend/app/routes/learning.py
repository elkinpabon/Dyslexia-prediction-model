"""Rutas para responsables, seguimiento y acceso limitado de estudiantes."""

from datetime import datetime
from functools import wraps

from flask import Blueprint, current_app, g, request
from sqlalchemy import delete
from sqlalchemy.exc import SQLAlchemyError

from app.models.database import db
from app.models.learning import LearningAssignment, LearningRound, StudentAccessCode, StudentSession
from app.routes.mobile import body
from app.services import learning_service as learning
from app.services.mobile_auth_service import AccountError
from app.utils.auth import admin_required, valid_admin_token
from app.utils.helpers import Response
from app.utils.mobile_auth import mobile_required


learning_bp = Blueprint('learning', __name__, url_prefix='/api')


@learning_bp.errorhandler(AccountError)
def account_error(error):
    db.session.rollback()
    return Response.error(str(error), error.status, error.code)


@learning_bp.errorhandler(SQLAlchemyError)
def storage_error(error):
    db.session.rollback()
    current_app.logger.warning('Operación de seguimiento fallida (%s)', type(error).__name__)
    return Response.error('No se pudo guardar el cambio. Inténtalo de nuevo.', 503, 'STORAGE_UNAVAILABLE')


def student_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        header = request.headers.get('Authorization', '')
        row = learning.student_session(header.removeprefix('Student '), lock=True) if header.startswith('Student ') else None
        if row is None:
            return Response.error('Pide al adulto un nuevo código.', 401, 'STUDENT_SESSION_REQUIRED')
        g.student_session, g.student_assignment = row
        return view(*args, **kwargs)
    return wrapped


def speech_access_required(view):
    from app.utils.mobile_auth import client_or_admin_required

    @wraps(view)
    def wrapped(*args, **kwargs):
        if not request.headers.get('Authorization', '').startswith('Student '):
            return client_or_admin_required(view)(*args, **kwargs)

        @student_required
        def student_voice():
            if (g.student_assignment.started_at is None or g.student_assignment.submitted_at
                    or g.student_session.speech_requests >= 250):
                return Response.error('El audio no está disponible para esta sesión.', 403, 'STUDENT_SPEECH_LIMIT')
            g.student_session.speech_requests += 1
            db.session.commit()
            return view(*args, **kwargs)

        try:
            return student_voice()
        except AccountError as error:
            return account_error(error)
    return wrapped


@learning_bp.get('/learning/dashboard')
@mobile_required
def dashboard():
    return Response.success(learning.dashboard(g.mobile_account.id))


@learning_bp.get('/admin/learning/dashboard')
@admin_required
def admin_dashboard():
    return Response.success(learning.dashboard(None, admin=True))


@learning_bp.put('/learning/role')
@mobile_required
def role():
    learning.set_adult_role(g.mobile_account, body().get('is_teacher'))
    db.session.commit()
    return Response.success({'is_teacher': learning.adult_role(g.mobile_account.id)})


@learning_bp.post('/learning/classrooms')
@mobile_required
def classrooms():
    classroom = learning.create_classroom(g.mobile_account.id, body().get('name'))
    return Response.success({'id': classroom.id, 'name': classroom.name}, 'Aula creada', 201)


@learning_bp.put('/learning/students/<child_id>/classroom')
@mobile_required
def enroll(child_id):
    data = body()
    if 'classroom_id' not in data or (
            data['classroom_id'] is not None and not isinstance(data['classroom_id'], str)):
        raise AccountError('Indica un aula válida.')
    learning.place_student(g.mobile_account.id, child_id, data['classroom_id'])
    return Response.success(message='Ubicación actualizada')


@learning_bp.post('/learning/students/<child_id>/assignments')
@mobile_required
def assign(child_id):
    attempt = learning.create_assignment(g.mobile_account.id, child_id, body())
    return Response.success(learning.assignment_data(attempt), 'Actividad asignada', 201)


@learning_bp.get('/learning/students/<child_id>/history')
@mobile_required
def history(child_id):
    return Response.success(learning.student_history(g.mobile_account.id, child_id))


@learning_bp.post('/learning/assignments/<assignment_id>/code')
@mobile_required
def code(assignment_id):
    attempt = learning.owned_assignment(g.mobile_account.id, assignment_id, lock=True)
    response, status = Response.success(learning.issue_code(attempt))
    response.headers['Cache-Control'] = 'no-store'
    return response, status


@learning_bp.delete('/learning/assignments/<assignment_id>')
@mobile_required
def cancel(assignment_id):
    attempt = learning.owned_assignment(g.mobile_account.id, assignment_id, lock=True)
    if attempt.submitted_at:
        raise AccountError('La actividad ya fue entregada.', 409, 'ASSIGNMENT_SUBMITTED')
    for model in (LearningRound, StudentSession, StudentAccessCode):
        db.session.execute(delete(model).where(model.assignment_id == attempt.id))
    db.session.delete(attempt)
    db.session.commit()
    return Response.success(message='Actividad cancelada')


@learning_bp.post('/learning/assignments/<assignment_id>/evaluate')
@mobile_required
def evaluate(assignment_id):
    attempt = learning.owned_assignment(g.mobile_account.id, assignment_id, lock=True)
    learning.evaluate_assignment(attempt)
    return Response.success(learning.assignment_data(attempt))


@learning_bp.post('/student/access')
def access():
    reservation = learning.limit_code_attempt(request.remote_addr)
    response, status = Response.success(learning.redeem_code(body().get('code'), reservation))
    response.headers['Cache-Control'] = 'no-store'
    return response, status


@learning_bp.get('/student/session')
@student_required
def session():
    response, status = Response.success(learning.student_data(g.student_assignment))
    response.headers['Cache-Control'] = 'no-store'
    return response, status


@learning_bp.post('/student/start')
@student_required
def start():
    attempt = g.student_assignment
    if not attempt.submitted_at:
        now = datetime.utcnow()
        attempt.started_at = attempt.started_at or now
        attempt.updated_at = now
        db.session.commit()
    return Response.success(learning.student_data(attempt))


@learning_bp.put('/student/progress')
@student_required
def progress():
    learning.record_progress(g.student_assignment, body())
    return Response.success(learning.student_data(g.student_assignment))


@learning_bp.post('/student/submit')
@student_required
def submit():
    attempt = g.student_assignment
    learning.record_progress(attempt, body(), finish=True)
    assignment_id = attempt.id
    if attempt.activity == 'screening_test' and not attempt.completed_at:
        try:
            locked = db.session.get(LearningAssignment, assignment_id,
                                    with_for_update=True, populate_existing=True)
            learning.evaluate_assignment(locked)
        except Exception as error:
            # La entrega ya fue confirmada. El adulto puede pedir otra evaluación.
            db.session.rollback()
            current_app.logger.warning('Resultado de actividad pendiente (%s)', type(error).__name__)
    return Response.success({'submitted': True})
