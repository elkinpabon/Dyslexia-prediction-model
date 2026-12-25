"""Asignación, acceso del estudiante y sincronización de actividades."""

import hmac
import re
import secrets
from datetime import date, datetime, timedelta
from ipaddress import ip_address
from uuid import uuid4

from flask import current_app
from sqlalchemy import and_, delete, func, select, update
from sqlalchemy.exc import IntegrityError

from app.models.database import ActivityRound, Child, SesionActividad, TestResult, TrabajoCribado, db
from app.models.learning import (
    Classroom, ClassroomStudent, Espacio, LearningAssignment, LearningRound, MembresiaEspacio,
    StudentAccessCode, StudentCodeRate, StudentSession, VersionActividad,
)
from app.services.mobile_auth_service import AccountError, token_hash
from ml_core.schema import AGE_RANGE


ACTIVITIES = {
    'screening_test': ('Prueba de cribado', 32),
    'visual_discrimination': ('Discriminación visual', 10),
    'sound_letter_correspondence': ('Sonido-letra', 10),
    'sequential_memory': ('Memoria secuencial', 10),
    'audio_dictation': ('Dictado auditivo', 10),
    'spelling_error_detection': ('Errores ortográficos', 10),
}


def instalar_catalogo(conexion):
    tabla = VersionActividad.__table__
    existentes = set(conexion.scalars(select(VersionActividad.id)))
    nuevas = [
        dict(id_version_actividad=clave, codigo_actividad=clave, version='1',
             tipo_actividad='cribado' if clave == 'screening_test' else 'practica',
             nombre=nombre, rondas_esperadas=rondas)
        for clave, (nombre, rondas) in ACTIVITIES.items() if clave not in existentes
    ]
    if nuevas:
        conexion.execute(tabla.insert(), nuevas)


def adult_role(account_id):
    profile = db.session.get(MembresiaEspacio, (account_id, account_id))
    return bool(profile and profile.is_teacher)


def personal_space(account_id):
    espacio = db.session.get(Espacio, account_id)
    if espacio is None:
        espacio = Espacio(id=account_id, tipo='personal', nombre='Espacio personal')
        db.session.add(espacio)
        db.session.flush()
    if espacio.tipo != 'personal' or espacio.estado != 'activo':
        raise AccountError('El espacio personal no está disponible.', 403, 'ESPACIO_NO_DISPONIBLE')
    return espacio


def personal_child(owner_id, **fields):
    return Child(
        space_id=personal_space(owner_id).id, user_id=owner_id,
        age_declared_on=date.today() if not fields.get('birth_date') else None,
        **fields,
    )


def set_adult_role(account, is_teacher=False):
    if not isinstance(is_teacher, bool):
        raise AccountError('Indica si usarás una cuenta docente.')
    personal_space(account.id)
    profile = db.session.get(MembresiaEspacio, (account.id, account.id))
    rol = 'docente' if is_teacher else 'responsable'
    if profile is None:
        db.session.add(MembresiaEspacio(espacio_id=account.id, account_id=account.id, rol=rol))
    elif profile.desactivada_en is None:
        profile.rol = rol
    else:
        raise AccountError('La membresía del espacio está desactivada.', 403, 'MEMBRESIA_DESACTIVADA')


def classroom_for(owner_id, classroom_id):
    classroom = db.session.scalar(select(Classroom).where(
        Classroom.id == classroom_id, Classroom.owner_id == owner_id, Classroom.archivada_en.is_(None)))
    if classroom is None:
        raise AccountError('Aula no encontrada.', 404, 'CLASSROOM_NOT_FOUND')
    return classroom


def create_classroom(owner_id, name):
    if not adult_role(owner_id):
        raise AccountError('Activa el modo docente para crear aulas.', 403, 'TEACHER_REQUIRED')
    if not isinstance(name, str) or not 1 <= len(name.strip()) <= 100:
        raise AccountError('Ingresa un nombre de aula de hasta 100 caracteres.')
    classroom = Classroom(id=uuid4().hex, owner_id=owner_id, name=name.strip())
    try:
        db.session.add(classroom)
        db.session.commit()
    except IntegrityError:
        db.session.rollback()
        raise AccountError('Ya tienes un aula con ese nombre.', 409, 'CLASSROOM_EXISTS') from None
    return classroom


def owned_child(owner_id, child_id, *, lock=False):
    query = select(Child).where(Child.id == child_id, Child.user_id == owner_id)
    if lock:
        query = query.with_for_update()
    child = db.session.scalar(query)
    if child is None:
        raise AccountError('Perfil no encontrado.', 404, 'CHILD_NOT_FOUND')
    return child


def place_student(owner_id, child_id, classroom_id):
    child = owned_child(owner_id, child_id, lock=True)
    placement = db.session.scalar(select(ClassroomStudent).where(
        ClassroomStudent.space_id == child.space_id, ClassroomStudent.child_id == child.id,
        ClassroomStudent.finalizada_en.is_(None),
    ).with_for_update())
    if placement and placement.classroom_id == classroom_id:
        return
    if classroom_id is not None:
        classroom_for(owner_id, classroom_id)
    now = datetime.utcnow()
    if placement:
        placement.finalizada_en = now
    if classroom_id is not None:
        db.session.add(ClassroomStudent(
            space_id=child.space_id, child_id=child.id, classroom_id=classroom_id, iniciada_en=now,
        ))
    db.session.commit()


def check_authorization(child):
    if not child.consent:
        raise AccountError('Confirma la autorización del niño antes de asignar una actividad.', 403,
                           'CONSENT_REQUIRED')


def status_for(attempt, *, now=None):
    now = now or datetime.utcnow()
    if attempt.completed_at:
        return 'completed'
    if attempt.submitted_at:
        return 'pending_result'
    if attempt.started_at is None:
        return 'assigned'
    if now - (attempt.updated_at or attempt.started_at) >= timedelta(minutes=2):
        return 'stale'
    return 'in_progress'


def iso_time(value):
    return value.isoformat() + 'Z' if value else None


def assignment_data(attempt, code=None):
    return {
        'id': attempt.id,
        'activity': attempt.activity,
        'activity_name': ACTIVITIES[attempt.activity][0],
        'status': status_for(attempt),
        'completed_rounds': attempt.completed_rounds,
        'expected_rounds': attempt.expected_rounds,
        'updated_at': iso_time(attempt.updated_at),
        'created_at': iso_time(attempt.created_at),
        'result_id': attempt.result_id,
        'code_expires_at': iso_time(code.expires_at) if code and code.expires_at > datetime.utcnow() else None,
    }


def dashboard(owner_id, *, admin=False):
    classes = select(Classroom).where(Classroom.archivada_en.is_(None)).order_by(Classroom.name, Classroom.id)
    students = (
        select(Child, ClassroomStudent.classroom_id)
        .outerjoin(ClassroomStudent, and_(
            ClassroomStudent.space_id == Child.space_id, ClassroomStudent.child_id == Child.id,
            ClassroomStudent.finalizada_en.is_(None),
        ))
        .order_by(Child.name, Child.id)
    )
    assignment_query = select(LearningAssignment, StudentAccessCode).outerjoin(
        StudentAccessCode, and_(StudentAccessCode.assignment_id == LearningAssignment.id,
                                StudentAccessCode.closed_at.is_(None)))
    if not admin:
        classes = classes.where(Classroom.owner_id == owner_id)
        students = students.where(Child.user_id == owner_id)
        assignment_query = assignment_query.where(LearningAssignment.owner_id == owner_id)
    # Una fila por perfil, incluso si el dispositivo nunca ha usado un código.
    ranked = select(
        LearningAssignment.id,
        func.row_number().over(
            partition_by=LearningAssignment.child_id,
            order_by=(LearningAssignment.created_at.desc(), LearningAssignment.id.desc()),
        ).label('position'),
    )
    if not admin:
        ranked = ranked.where(LearningAssignment.owner_id == owner_id)
    ranked = ranked.subquery()
    attempts = {
        attempt.child_id: assignment_data(attempt, code)
        for attempt, code in db.session.execute(
            assignment_query.join(ranked, LearningAssignment.id == ranked.c.id).where(ranked.c.position == 1))
    }
    return {
        'is_teacher': adult_role(owner_id) if not admin else False,
        'classrooms': [{'id': row.id, 'name': row.name} for row in db.session.scalars(classes)],
        'students': [
            {'id': child.id, 'name': child.name, 'age': child.current_age, 'classroom_id': classroom_id,
             'assignment': attempts.get(child.id)}
            for child, classroom_id in db.session.execute(students)
        ],
        'activities': [{'id': key, 'name': label, 'rounds': rounds}
                       for key, (label, rounds) in ACTIVITIES.items()],
    }


def check_screening_age(child, activity):
    if activity != 'screening_test':
        return
    low, high = AGE_RANGE
    if child.current_age is None or not low <= child.current_age <= high:
        raise AccountError(f'La prueba de cribado está dirigida a niños de {low} a {high} años.',
                           400, 'AGE_OUT_OF_RANGE')


def create_assignment(owner_id, child_id, data):
    child = owned_child(owner_id, child_id, lock=True)
    check_authorization(child)
    activity, client_id = data.get('activity'), data.get('client_id')
    if not isinstance(activity, str) or activity not in ACTIVITIES:
        raise AccountError('Elige una actividad disponible.')
    if not isinstance(client_id, str) or not re.fullmatch(r'[a-zA-Z0-9_-]{8,64}', client_id):
        raise AccountError('La solicitud no tiene un identificador válido.')
    previous = db.session.scalar(select(LearningAssignment).where(
        LearningAssignment.owner_id == owner_id, LearningAssignment.client_id == client_id).with_for_update())
    if previous:
        if previous.activity != activity or previous.child_id != child.id:
            raise AccountError('La solicitud ya se usó para otra actividad.', 409, 'ASSIGNMENT_CONFLICT')
        return previous
    active = db.session.scalar(select(LearningAssignment.id).where(
        LearningAssignment.child_id == child.id, LearningAssignment.submitted_at.is_(None)
    ).limit(1).with_for_update())
    if active:
        raise AccountError('Continúa o cancela primero la actividad asignada.', 409, 'ASSIGNMENT_ACTIVE')
    check_screening_age(child, activity)
    attempt = LearningAssignment(
        id=uuid4().hex, space_id=child.space_id, owner_id=owner_id, child_id=child.id, client_id=client_id,
        activity=activity, expected_rounds=ACTIVITIES[activity][1], created_at=datetime.utcnow(),
        demographics={'age': child.current_age, 'gender': child.gender,
                       'native_lang': child.native_lang, 'other_lang': child.other_lang},
    )
    db.session.add(attempt)
    db.session.commit()
    return attempt


def owned_assignment(owner_id, assignment_id, *, lock=False):
    query = select(LearningAssignment).where(
        LearningAssignment.id == assignment_id, LearningAssignment.owner_id == owner_id)
    if lock:
        query = query.with_for_update()
    attempt = db.session.scalar(query)
    if attempt is None:
        raise AccountError('Actividad no encontrada.', 404, 'ASSIGNMENT_NOT_FOUND')
    return attempt


def _code_digest(code):
    key = current_app.config['SECRET_KEY'].encode()
    return hmac.digest(key, f'entrada-estudiante:{code}'.encode(), 'sha256').hex()


def issue_code(attempt):
    if attempt.submitted_at:
        raise AccountError('La actividad ya fue entregada.', 409, 'ASSIGNMENT_SUBMITTED')
    child = owned_child(attempt.owner_id, attempt.child_id)
    check_authorization(child)
    if attempt.started_at is None:
        check_screening_age(child, attempt.activity)
    now = datetime.utcnow()
    db.session.execute(delete(StudentAccessCode).where(StudentAccessCode.expires_at <= now))
    db.session.execute(update(StudentAccessCode).where(
        StudentAccessCode.assignment_id == attempt.id, StudentAccessCode.closed_at.is_(None)
    ).values(closed_at=now))
    db.session.execute(delete(StudentSession).where(StudentSession.assignment_id == attempt.id))
    for _ in range(32):
        code = f'{secrets.randbelow(10000):04d}'
        expires = now + timedelta(minutes=10)
        try:
            with db.session.begin_nested():
                db.session.add(StudentAccessCode(digest=_code_digest(code), assignment_id=attempt.id, expires_at=expires))
                db.session.flush()
        except IntegrityError:
            continue
        db.session.commit()
        return {'code': code, 'expires_at': iso_time(expires)}
    raise AccountError('No se pudo generar un código. Intenta de nuevo.', 503, 'CODE_UNAVAILABLE')


def limit_code_attempt(remote_address, *, now=None):
    now = now or datetime.utcnow()
    try:
        address = ip_address(remote_address or '').compressed
    except ValueError:
        address = 'desconocida'
    window = int((now - datetime(1970, 1, 1)).total_seconds()) // 600
    db.session.execute(delete(StudentCodeRate).where(StudentCodeRate.window < window - 2))
    scopes = ((f'ip:{address}', 6), ('global', 80))
    for scope, maximum in scopes:
        filters = (StudentCodeRate.scope == scope, StudentCodeRate.window == window)
        try:
            with db.session.begin_nested():
                db.session.add(StudentCodeRate(scope=scope, window=window, attempts=0))
                db.session.flush()
        except IntegrityError:
            pass
        updated = db.session.execute(update(StudentCodeRate).where(
            *filters, StudentCodeRate.attempts < maximum).values(attempts=StudentCodeRate.attempts + 1))
        if not updated.rowcount:
            db.session.rollback()
            raise AccountError('Demasiados intentos. Espera unos minutos.', 429, 'STUDENT_RATE_LIMIT')
    db.session.commit()
    return window, [scope for scope, _ in scopes]


def release_code_attempt(reservation):
    window, scopes = reservation
    db.session.execute(update(StudentCodeRate).where(
        StudentCodeRate.window == window, StudentCodeRate.scope.in_(scopes),
        StudentCodeRate.attempts > 0,
    ).values(attempts=StudentCodeRate.attempts - 1))


def invalid_code():
    return AccountError('El código no está disponible. Pide uno nuevo al adulto.', 404, 'STUDENT_CODE_INVALID')


def redeem_code(value, reservation):
    if not isinstance(value, str) or not re.fullmatch(r'[0-9]{4}', value):
        raise invalid_code()
    now = datetime.utcnow()
    code = db.session.get(StudentAccessCode, _code_digest(value))
    if code is None or code.closed_at is not None or code.expires_at <= now:
        raise invalid_code()
    attempt = db.session.scalar(select(LearningAssignment).where(
        LearningAssignment.id == code.assignment_id).with_for_update())
    if attempt is None or attempt.submitted_at:
        raise invalid_code()
    # Reservar el código consumido hasta su vencimiento evita su reasignación inmediata.
    consumed = db.session.execute(update(StudentAccessCode).where(
        StudentAccessCode.digest == code.digest, StudentAccessCode.assignment_id == attempt.id,
        StudentAccessCode.expires_at > now, StudentAccessCode.closed_at.is_(None)
    ).values(closed_at=now))
    if not consumed.rowcount:
        raise invalid_code()
    child = owned_child(attempt.owner_id, attempt.child_id)
    check_authorization(child)
    token = secrets.token_urlsafe(32)
    db.session.add(StudentSession(assignment_id=attempt.id, token_hash=token_hash(token),
                                  expires_at=now + timedelta(hours=2)))
    release_code_attempt(reservation)
    db.session.commit()
    return {'token': token, **student_data(attempt)}


def student_session(token, *, lock=False):
    if not isinstance(token, str) or not 32 <= len(token) <= 128:
        return None
    query = select(StudentSession, LearningAssignment).join(
        LearningAssignment, LearningAssignment.id == StudentSession.assignment_id).where(
        StudentSession.token_hash == token_hash(token), StudentSession.expires_at > datetime.utcnow())
    row = db.session.execute(query.with_for_update() if lock else query).first()
    if row is not None:
        attempt = row[1]
        check_authorization(owned_child(attempt.owner_id, attempt.child_id))
    return row


def saved_rounds(attempt_id):
    return list(db.session.scalars(select(LearningRound.metrics).where(
        LearningRound.assignment_id == attempt_id).order_by(LearningRound.ordinal)))


def student_data(attempt):
    return {
        'id': attempt.id,
        'activity': attempt.activity,
        'expected_rounds': attempt.expected_rounds,
        'elapsed_seconds': attempt.elapsed_seconds,
        'started': attempt.started_at is not None,
        'submitted': attempt.submitted_at is not None,
        'rounds': saved_rounds(attempt.id),
    }


def validated_rounds(value, maximum, *, screening):
    if not isinstance(value, list) or len(value) > maximum:
        raise AccountError('El número de rondas no es válido.')
    rounds = []
    for i, row in enumerate(value, 1):
        if not isinstance(row, dict) or type(row.get('round_number')) is not int or row['round_number'] != i:
            raise AccountError('Las rondas deben enviarse en su orden original.')
        metrics = {}
        for key in ('clicks', 'hits', 'misses', 'score'):
            number = row.get(key)
            if type(number) is not int or not 0 <= number <= 10000:
                raise AccountError('Los valores de las rondas no son válidos.')
            metrics[key] = number
        if screening and metrics['hits'] + metrics['misses'] != metrics['clicks']:
            raise AccountError('Los aciertos y errores no coinciden con las respuestas.')
        # El cribado se presenta en orden aleatorio: task_number dice qué tarea fue.
        task = row.get('task_number') if screening else None
        if task is not None:
            if type(task) is not int or not 1 <= task <= maximum:
                raise AccountError('La tarea indicada no es válida.')
            metrics['task_number'] = task
        rounds.append({'round_number': i, **metrics})
    if len({task_of(row) for row in rounds}) != len(rounds):
        raise AccountError('Las tareas no pueden repetirse.')
    return rounds


def task_of(row):
    # Las versiones anteriores de la app seguían el orden del banco de tareas.
    return row.get('task_number', row['round_number'])


def rounds_in_task_order(rounds):
    """Orden del banco, que es el que esperan el modelo y el historial."""
    return [
        {**{key: value for key, value in row.items() if key != 'task_number'}, 'round_number': task_of(row)}
        for row in sorted(rounds, key=task_of)
    ]


def record_progress(attempt, data, *, finish=False):
    rounds = validated_rounds(data.get('rounds'), attempt.expected_rounds,
                              screening=attempt.activity == 'screening_test')
    elapsed = data.get('elapsed_seconds', 0)
    if type(elapsed) is not int or not 0 <= elapsed <= 86400:
        raise AccountError('La duración no es válida.')
    if finish and len(rounds) != attempt.expected_rounds:
        raise AccountError('Completa todas las rondas antes de entregar.')
    previous = saved_rounds(attempt.id)
    overlap = min(len(previous), len(rounds))
    if previous[:overlap] != rounds[:overlap]:
        raise AccountError('Las rondas sincronizadas no pueden modificarse.', 409, 'ROUND_CONFLICT')
    if attempt.submitted_at:
        return
    if attempt.started_at is None:
        raise AccountError('Comienza la actividad antes de enviar rondas.', 409, 'START_REQUIRED')
    for row in rounds[len(previous):]:
        db.session.add(LearningRound(assignment_id=attempt.id, ordinal=row['round_number'], metrics=row))
    now = datetime.utcnow()
    attempt.completed_rounds = max(len(previous), len(rounds))
    attempt.elapsed_seconds = max(elapsed, attempt.elapsed_seconds)
    attempt.updated_at = now
    if finish:
        attempt.submitted_at = now
        demographics = attempt.demographics
        sesion = SesionActividad(
            id=attempt.id, space_id=attempt.space_id, owner_id=attempt.owner_id,
            child_id=attempt.child_id, version_id=attempt.activity, client_id=attempt.id,
            origen='asignada', edad_durante_actividad=demographics['age'],
            genero_durante_actividad=demographics['gender'],
            espanol_materno_durante_actividad=demographics['native_lang'],
            otro_idioma_durante_actividad=demographics['other_lang'],
            finalizada_en=now, recibida_en=now, duracion_ms=attempt.elapsed_seconds * 1000,
        )
        db.session.add(sesion)
        db.session.flush()
        attempt.session_id = sesion.id
        db.session.add_all(ActivityRound(
            space_id=sesion.space_id, session_id=sesion.id, version_id=sesion.version_id, **round_data,
        ) for round_data in rounds_in_task_order(rounds))
        if attempt.activity != 'screening_test':
            attempt.completed_at = now
        else:
            db.session.add(TrabajoCribado(space_id=sesion.space_id, session_id=sesion.id))
    db.session.commit()


def student_history(owner_id, child_id):
    owned_child(owner_id, child_id)
    rows = db.session.execute(select(LearningAssignment, TestResult).outerjoin(
        TestResult, LearningAssignment.result_id == TestResult.id).where(
        LearningAssignment.owner_id == owner_id, LearningAssignment.child_id == child_id,
        LearningAssignment.submitted_at.is_not(None)).order_by(
        LearningAssignment.created_at.desc(), LearningAssignment.id.desc()).limit(100))
    return [{
        **assignment_data(attempt),
        'result': None if result is None else {
            'risk_level': result.risk_level,
            'recommendation': (result.details or {}).get('recommendation'),
        },
    } for attempt, result in rows]


def evaluate_assignment(attempt):
    # El mismo guardado de resultados y sus rondas se usa en el cribado tradicional.
    from app.routes.api import _build_test_result, db_service, inference_service
    from ml_core import PayloadValidationError, validate_evaluation_payload

    if attempt.completed_at:
        return
    if not attempt.submitted_at or attempt.activity != 'screening_test':
        raise AccountError('No hay un cribado entregado.', 409, 'SCREENING_NOT_SUBMITTED')
    child = owned_child(attempt.owner_id, attempt.child_id)
    check_authorization(child)
    if not inference_service.is_ready:
        raise AccountError('Las respuestas se guardaron. El resultado sigue pendiente.', 503, 'MODEL_UNAVAILABLE')
    payload = {
        'userId': attempt.owner_id,
        'childId': attempt.child_id,
        'childName': child.name,
        'durationSeconds': attempt.elapsed_seconds,
        'user': attempt.demographics,
        'activities': [{'name': attempt.activity, 'rounds': rounds_in_task_order(saved_rounds(attempt.id))}],
    }
    try:
        user, rounds = validate_evaluation_payload(payload)
    except PayloadValidationError as error:
        raise AccountError(str(error), 400, 'SCREENING_NOT_VALID') from None
    prediction = inference_service.predict(user, rounds)
    sesion = db.session.get(SesionActividad, (attempt.space_id, attempt.session_id))
    trabajo = db.session.get(TrabajoCribado, (attempt.space_id, attempt.session_id))
    if sesion is None or trabajo is None:
        raise AccountError('No consta la sesión entregada.', 409, 'SESION_NO_ENCONTRADA')
    result = db_service.create_test_result(_build_test_result(payload, user, prediction), sesion=sesion, commit=False)
    attempt.result_id = result.id
    attempt.completed_at = datetime.utcnow()
    trabajo.estado = 'completado'
    trabajo.intentos_tecnicos += 1
    db.session.commit()
