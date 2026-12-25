"""API REST del backend de screening de dislexia.

Superficie:
- GET  /api/health                      estado del servidor y del modelo
- GET  /api/model/info                  model card del bundle en produccion
- POST /api/predict                     inferencia sin persistencia (testing)
- POST /api/activities/rounds/evaluate  inferencia + guardado (usa la app)
- CRUD /api/users, /api/children, /api/results, /api/statistics (panel admin)

La prediccion proviene EXCLUSIVAMENTE del pipeline calibrado cargado por
ml_core.InferenceService: aqui no hay heuristicas ni ajustes manuales.
"""

import hashlib
import hmac
import json
import logging
import re
import time
from datetime import datetime, timedelta
from collections import defaultdict, deque
from functools import wraps

from flask import Blueprint, current_app, request, g
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from app.models.database import db

from app.utils.auth import admin_required, generate_admin_token
from app.utils.mobile_auth import client_or_admin_required

from app.config import Config
from app.services.database_service import DatabaseService
from app.utils.helpers import Response
from ml_core import (
    InferenceService,
    PayloadValidationError,
    validate_evaluation_payload,
)

logger = logging.getLogger(__name__)

api_bp = Blueprint('api', __name__, url_prefix='/api')
db_service = DatabaseService()
inference_service = InferenceService(Config.ML_ARTIFACTS_DIR)

if inference_service.is_ready:
    _card = inference_service.model_info()
    logger.info(
        "Modelo cargado: v%s (%s) | umbral=%s",
        _card.get("version"), _card.get("model_type"),
        _card.get("decision_threshold"),
    )
else:
    logger.error("Modelo NO disponible: %s", inference_service.load_error)


# ---- Rate limiting simple (por IP, ventana deslizante en memoria) ----
_request_log: dict = defaultdict(deque)


def rate_limited(f):
    """Limita peticiones por IP en los endpoints de predicción.

    Ventana deslizante en memoria: suficiente para un despliegue de una
    sola instancia (LAN o Cloud Run con concurrencia por defecto).
    """
    @wraps(f)
    def wrapper(*args, **kwargs):
        window = Config.RATE_LIMIT_WINDOW_SECONDS
        max_requests = Config.RATE_LIMIT_MAX_REQUESTS
        # remote_addr y NO X-Forwarded-For: esa cabecera la escribe el
        # cliente, asi que permitiria evadir el limite con IPs inventadas.
        # Si se despliega tras un proxy de confianza, usar ProxyFix de
        # werkzeug en lugar de leer la cabecera a mano.
        ip = request.remote_addr or '?'
        now = time.monotonic()

        log = _request_log[ip]
        while log and now - log[0] > window:
            log.popleft()
        if len(log) >= max_requests:
            return Response.error(
                "Demasiadas peticiones; inténtalo de nuevo en un momento",
                429,
            )
        log.append(now)
        return f(*args, **kwargs)

    return wrapper


def _pagination_params(default_limit: int = 200, max_limit: int = 1000):
    """Lee limit/offset de la query string con topes seguros."""
    try:
        limit = int(request.args.get('limit', default_limit))
        offset = int(request.args.get('offset', 0))
    except (TypeError, ValueError):
        return default_limit, 0
    return max(1, min(limit, max_limit)), max(0, offset)


# ==== AUTENTICACION DEL PANEL ADMIN ====

@api_bp.route('/admin/login', methods=['POST'])
def admin_login():
    """Emite un token de administrador para el panel web.

    Los endpoints que exponen datos de menores (/users, /children,
    /results, /statistics) exigen este token ademas de la X-Api-Key.
    """
    data = request.get_json(silent=True) or {}
    username = str(data.get('username', ''))
    password = str(data.get('password', ''))

    valid = hmac.compare_digest(
        username, current_app.config['ADMIN_USERNAME']
    ) & hmac.compare_digest(
        password, current_app.config['ADMIN_PASSWORD']
    )
    if not valid:
        logger.warning("Login de administrador fallido (usuario: %s)", username)
        return Response.error("Credenciales incorrectas", 401)

    return Response.success(
        data={
            "token": generate_admin_token(username),
            "expires_in_seconds": current_app.config['ADMIN_TOKEN_MAX_AGE'],
        },
        message="Sesión de administrador iniciada",
    )


# ==== SALUD Y METADATA ====

@api_bp.route('/health', methods=['GET'])
def health():
    """Estado del servidor y del modelo de inferencia."""
    ready = inference_service.is_ready
    info = inference_service.model_info() if ready else {}
    database_connected = True
    try:
        with db.engine.connect() as connection:
            connection.execute(text('SELECT 1'))
    except SQLAlchemyError as error:
        database_connected = False
        logger.warning('Base de datos no disponible (%s)', type(error).__name__)
    return Response.success(
        data={
            "status": "healthy" if ready and database_connected else "degraded",
            "database_connected": database_connected,
            "database_driver": db.engine.dialect.name,
            "esquema_operativo": "espanol",
            "model_loaded": ready,
            "model_version": info.get("version"),
            "model_error": inference_service.load_error,
        },
        message=("Base de datos no disponible" if not database_connected
                 else "Servidor operativo" if ready else "Servidor sin modelo"),
        status_code=200 if ready and database_connected else 503,
    )


@api_bp.route('/model/info', methods=['GET'])
def model_info():
    """Model card del bundle en produccion (metricas, umbrales, features)."""
    return Response.success(
        data=inference_service.model_info(),
        message="Información del modelo obtenida",
    )


# ==== INFERENCIA ====

@api_bp.route('/predict', methods=['POST'])
@client_or_admin_required
@rate_limited
def predict():
    """Inferencia pura sin persistencia. Mismo payload que rounds/evaluate.

    Util para pruebas de integracion y para el panel admin.
    """
    try:
        user, rounds = validate_evaluation_payload(request.get_json(silent=True))
    except PayloadValidationError as exc:
        return Response.error(str(exc), 400)

    if not inference_service.is_ready:
        return Response.error("Modelo no disponible", 503)

    try:
        result = inference_service.predict(user, rounds)
        return Response.success(data=result, message="Predicción completada")
    except Exception as exc:  # noqa: BLE001
        logger.exception("Error en /predict")
        return Response.error(f"Error en predicción: {exc}", 500)


@api_bp.route('/activities/rounds/evaluate', methods=['POST'])
@client_or_admin_required
@rate_limited
def evaluate_rounds():
    """Evaluacion completa del cribado: valida, predice y persiste.

    Payload (app movil):
    {
        "userId": "...", "childId": "...",
        "user": {"gender": "Male", "age": 8,
                 "native_lang": true, "other_lang": false},
        "activities": [
            {"name": "...", "rounds": [
                {"clicks": 10, "hits": 8, "misses": 2, "score": 8,
                 "accuracy": 0.8, "missrate": 0.2}, ...
            ]}, ...
        ]
    }
    """
    data = request.get_json(silent=True)

    if getattr(g, 'mobile_user', None) is not None:
        from app.models.database import Child
        if not isinstance(data, dict):
            return Response.error('Se requiere un objeto JSON', 400)
        if data.get('userId') not in (None, g.mobile_user.id):
            return Response.error('La evaluación no pertenece a esta sesión.', 403)
        child = db.session.scalar(db.select(Child).where(Child.id == data.get('childId'), Child.user_id == g.mobile_user.id))
        if child is None:
            return Response.error('Perfil no encontrado.', 404)
        if not child.consent:
            return Response.error('Confirma el consentimiento del tutor antes de evaluar.', 403)
        data = {**data, 'userId': g.mobile_user.id, 'userName': g.mobile_user.name,
                'childName': child.name, 'childAge': child.current_age}
        if isinstance(data.get('user'), dict):
            data['user'] = {**data['user'], 'age': child.current_age, 'gender': child.gender,
                            'native_lang': child.native_lang,
                            'other_lang': child.other_lang}

    try:
        user, rounds = validate_evaluation_payload(data)
    except PayloadValidationError as exc:
        logger.warning("Payload inválido en rounds/evaluate: %s", exc)
        return Response.error(str(exc), 400)

    # Si la app no recibió la respuesta y reenvía la misma prueba, se devuelve
    # el resultado ya guardado en lugar de crear otro.
    mobile = getattr(g, 'mobile_user', None) is not None
    attempt_id, fingerprint = _attempt_identity(data, rounds) if mobile else (None, None)
    if mobile:
        previous = _previous_result(g.mobile_user.id, attempt_id, fingerprint)
        if previous is not None:
            return _saved_response(previous)

    if not inference_service.is_ready:
        return Response.error(
            "Modelo de predicción no disponible. Contacta al administrador.",
            503,
        )

    try:
        prediction = inference_service.predict(user, rounds)
    except Exception as exc:  # noqa: BLE001
        logger.exception("Error de inferencia en rounds/evaluate")
        return Response.error(f"Error en predicción: {exc}", 500)

    # ---- Persistencia (best effort: no rompe la respuesta al cliente) ----
    test_result_data = _build_test_result(data, user, prediction)
    if mobile:
        test_result_data['client_id'] = attempt_id
        test_result_data['details']['request_fingerprint'] = fingerprint
    saved_id = None
    try:
        saved = db_service.create_test_result(test_result_data)
        saved_id = saved.id
        logger.info("Resultado guardado en BD con ID: %s", saved.id)
    except Exception as exc:  # noqa: BLE001
        logger.warning("No se pudo guardar el resultado en BD: %s", exc)
        if mobile:
            # Dos envíos simultáneos de la misma prueba: gana el primero.
            previous = _previous_result(g.mobile_user.id, attempt_id, fingerprint)
            if previous is not None:
                return _saved_response(previous)
            return Response.error('No se pudo guardar la evaluación. Se conservará pendiente en la app.', 503)

    # ---- Respuesta (contrato estable con la app) ----
    return Response.success(
        data={
            "id": saved_id,
            "result": "SÍ" if prediction["prediction"] else "NO",
            "probability": round(prediction["probability"] * 100, 2),
            "confidence": round(prediction["confidence"] * 100, 2),
            "risk_level": prediction["risk_level"],
            "recommendation": prediction["recommendation"],
            "details": test_result_data["details"],
            "model": prediction["model"],
        },
        message=(
            f"Evaluación completada con modelo "
            f"v{prediction['model']['version']}"
        ),
    )


# Una prueba completa nueva no puede terminarse en menos de este tiempo.
_RETRY_WINDOW = timedelta(minutes=3)


def _attempt_identity(data, rounds):
    """Identificador que envía la app y huella del contenido de la prueba."""
    attempt_id = data.get('clientResultId')
    if not isinstance(attempt_id, str) or not re.fullmatch(r'[A-Za-z0-9_.:-]{8,100}', attempt_id):
        attempt_id = None
    content = json.dumps([data.get('childId'), [
        [row.get(key) for key in ('clicks', 'hits', 'misses', 'score')] for row in rounds
    ]], sort_keys=True)
    return attempt_id, hashlib.sha256(content.encode()).hexdigest()


def _previous_result(user_id, attempt_id, fingerprint):
    from app.models.database import SesionActividad, TestResult

    if attempt_id:
        return db.session.scalar(db.select(TestResult).join(
            SesionActividad,
            (SesionActividad.space_id == TestResult.space_id) & (SesionActividad.id == TestResult.session_id),
        ).where(SesionActividad.space_id == user_id, SesionActividad.client_id == attempt_id))
    # Las versiones anteriores de la app no envían identificador: solo se
    # considera reintento el mismo contenido recibido hace muy poco.
    recent = db.session.scalars(db.select(TestResult).where(
        TestResult.space_id == user_id,
        TestResult.created_at >= datetime.utcnow() - _RETRY_WINDOW,
    ).order_by(TestResult.id.desc()))
    return next((row for row in recent
                 if (row.details or {}).get('request_fingerprint') == fingerprint), None)


def _saved_response(saved):
    details = saved.details or {}
    return Response.success(
        data={
            "id": saved.id,
            "result": saved.result,
            "probability": round(saved.probability, 2),
            "confidence": round(float(saved.confidence), 2),
            "risk_level": saved.risk_level,
            "recommendation": details.get("recommendation"),
            "details": details,
            "model": {"version": details.get("model_version")},
        },
        message="Evaluación ya registrada",
    )


def _build_test_result(data, user, prediction):
    """Estructura para persistir el resultado (compatible con la BD)."""
    activities = data.get('activities', [])
    first = activities[0] if activities else {}

    details = {
        "activities_processed": len(activities),
        "total_rounds": prediction["trace"]["rounds_used"],
        "user_age": user["age"],
        "user_gender": user["gender"],
        "risk_level": prediction["risk_level"],
        "recommendation": prediction["recommendation"],
        "global_accuracy": prediction["trace"]["global_accuracy"],
        "model_version": prediction["model"]["version"],
    }

    result = {
        'user_id': data.get('userId', 'unknown'),
        'child_id': data.get('childId'),
        'activity_id': first.get('name', 'screening_test'),
        'activity_name': first.get('displayName', 'Prueba de Cribado'),
        'result': "SÍ" if prediction["prediction"] else "NO",
        'probability': round(prediction["probability"] * 100, 2),
        'confidence': round(prediction["confidence"] * 100, 2),
        'risk_level': prediction["risk_level"],
        'duration_seconds': data.get('durationSeconds'),
        'details': details,
        'user_info': {
            'name': data.get('userName', 'Usuario Tablet'),
            'age': user["age"],
            'gender': user["gender"],
            'native_lang': user["native_lang"],
            'other_lang': user["other_lang"],
        },
        'child_info': {
            'name': data.get('childName', 'Niño'),
            'age': data.get('childAge', user["age"]),
            'gender': user["gender"],
            'birth_date': data.get('childBirthDate'),
        } if data.get('childId') else None,
    }

    # Detalle por ronda para el historial del panel admin.
    rounds_data = []
    total_clicks = total_hits = total_misses = 0
    for i, rnd in enumerate(first.get('rounds', []) or []):
        clicks = rnd.get('clicks', 0)
        hits = rnd.get('hits', 0)
        misses = rnd.get('misses', 0)
        total_clicks += clicks
        total_hits += hits
        total_misses += misses
        rounds_data.append({
            'round_number': i + 1,
            'clicks': clicks,
            'hits': hits,
            'misses': misses,
            'score': rnd.get('score', 0.0),
            'attempts': rnd.get('attempts', 0),
            'time_seconds': rnd.get('time', 0.0),
        })
    if rounds_data:
        result['rounds'] = rounds_data
        result['total_clicks'] = total_clicks
        result['total_hits'] = total_hits
        result['total_misses'] = total_misses

    return result


# ==== PANEL ADMIN: USUARIOS ====

@api_bp.route('/users', methods=['GET'])
@admin_required
def list_users():
    """Listado de usuarios (solo panel admin, paginado)."""
    try:
        limit, offset = _pagination_params()
        all_users = db_service.get_all_users(limit=limit, offset=offset)
        return Response.success(
            data=[user.to_dict() for user in all_users],
            message="Usuarios obtenidos exitosamente",
        )
    except Exception:  # noqa: BLE001
        logger.exception("Error obteniendo usuarios")
        return Response.error("Error interno obteniendo usuarios", 500)


@api_bp.route('/users', methods=['POST'])
@admin_required
def create_user():
    """Alta de usuario (sincronización desde la app móvil)."""
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return Response.error("El cuerpo debe ser un objeto JSON", 400)

    user_id = data.get('id')
    name = data.get('name')
    if not isinstance(user_id, str) or not user_id.strip() or len(user_id) > 64:
        return Response.error("'id' es requerido (texto, máx. 64)", 400)
    if not isinstance(name, str) or not name.strip() or len(name) > 120:
        return Response.error("'name' es requerido (texto, máx. 120)", 400)
    age = data.get('age', 0)
    if not isinstance(age, (int, float)) or isinstance(age, bool) or not (0 <= age <= 120):
        return Response.error("'age' debe ser un número entre 0 y 120", 400)

    try:
        user = db_service.create_user(data)
        return Response.success(
            data=user.to_dict(), message="Usuario creado exitosamente"
        )
    except Exception:  # noqa: BLE001
        logger.exception("Error creando usuario")
        return Response.error("Error interno creando usuario", 500)


@api_bp.route('/users/<user_id>', methods=['GET', 'PUT', 'DELETE'])
@admin_required
def user_by_id(user_id):
    """Operaciones sobre un usuario específico (solo panel admin)."""
    if request.method in {'PUT', 'DELETE'} and current_app.config['AUTENTICACION_PAUSADA']:
        return Response.error('La edición de cuentas está en mantenimiento.', 503)
    try:
        if request.method == 'GET':
            user = db_service.get_user(user_id)
            if not user:
                return Response.error("Usuario no encontrado", 404)
            return Response.success(data=user.to_dict(), message="Usuario obtenido")

        if request.method == 'PUT':
            user = db_service.update_user(user_id, request.get_json())
            if not user:
                return Response.error("Usuario no encontrado", 404)
            return Response.success(data=user.to_dict(), message="Usuario actualizado")

        if not db_service.delete_user(user_id):
            return Response.error("Usuario no encontrado", 404)
        return Response.success(message="Usuario eliminado exitosamente")
    except Exception:  # noqa: BLE001
        logger.exception("Error en operación de usuario %s", user_id)
        return Response.error("Error interno en la operación de usuario", 500)


# ==== PANEL ADMIN: NIÑOS ====

@api_bp.route('/children', methods=['GET'])
@admin_required
def list_children():
    """Listado de niños (solo panel admin, paginado)."""
    try:
        limit, offset = _pagination_params()
        all_children = db_service.get_all_children(limit=limit, offset=offset)
        return Response.success(
            data=[child.to_dict() for child in all_children],
            message="Niños obtenidos exitosamente",
        )
    except Exception:  # noqa: BLE001
        logger.exception("Error obteniendo niños")
        return Response.error("Error interno obteniendo niños", 500)


@api_bp.route('/children', methods=['POST'])
@admin_required
def create_child():
    """Alta de niño (sincronización desde clientes autorizados)."""
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return Response.error("El cuerpo debe ser un objeto JSON", 400)

    user_id = data.get('user_id')
    if not isinstance(user_id, str) or not user_id.strip():
        return Response.error("user_id es requerido", 400)

    try:
        if not db_service.get_user(user_id):
            return Response.error(
                "Usuario (tutor) no encontrado. Registra primero al tutor.",
                404,
            )
        child = db_service.create_child(data)
        return Response.success(
            data=child.to_dict(),
            message="Niño creado exitosamente",
            status_code=201,
        )
    except Exception:  # noqa: BLE001
        logger.exception("Error creando niño")
        return Response.error("Error interno creando niño", 500)


@api_bp.route('/children/<child_id>', methods=['GET', 'PUT', 'DELETE'])
@admin_required
def child_by_id(child_id):
    """Operaciones sobre un niño específico (solo panel admin)."""
    try:
        if request.method == 'GET':
            child = db_service.get_child(child_id)
            if not child:
                return Response.error("Niño no encontrado", 404)
            return Response.success(data=child.to_dict(), message="Niño obtenido")

        if request.method == 'PUT':
            child = db_service.update_child(child_id, request.get_json())
            if not child:
                return Response.error("Niño no encontrado", 404)
            return Response.success(data=child.to_dict(), message="Niño actualizado")

        if not db_service.delete_child(child_id):
            return Response.error("Niño no encontrado", 404)
        return Response.success(message="Niño eliminado exitosamente")
    except Exception:  # noqa: BLE001
        logger.exception("Error en operación de niño %s", child_id)
        return Response.error("Error interno en la operación de niño", 500)


# ==== PANEL ADMIN: RESULTADOS Y ESTADISTICAS ====

@api_bp.route('/results', methods=['GET'])
@admin_required
def get_all_results():
    """Todos los resultados de pruebas (solo panel admin, paginado)."""
    try:
        limit, offset = _pagination_params()
        results = db_service.get_all_test_results(limit=limit, offset=offset)
        data = []
        for result in results:
            result_dict = result.to_dict()
            if result.user:
                result_dict['userName'] = result.user.name
            data.append(result_dict)
        return Response.success(data=data, message="Resultados obtenidos")
    except Exception:  # noqa: BLE001
        logger.exception("Error obteniendo resultados")
        return Response.error("Error interno obteniendo resultados", 500)


@api_bp.route('/results/user/<user_id>', methods=['GET'])
@admin_required
def get_results_by_user(user_id):
    """Resultados de un usuario específico (solo panel admin)."""
    try:
        results = db_service.get_test_results_by_user(user_id)
        return Response.success(
            data=[result.to_dict() for result in results],
            message="Resultados del usuario obtenidos",
        )
    except Exception:  # noqa: BLE001
        logger.exception("Error obteniendo resultados del usuario %s", user_id)
        return Response.error("Error interno obteniendo resultados", 500)


@api_bp.route('/results/child/<child_id>', methods=['GET'])
@admin_required
def get_results_by_child(child_id):
    """Resultados de un niño específico (solo panel admin)."""
    try:
        results = db_service.get_test_results_by_child(child_id)
        return Response.success(
            data=[result.to_dict() for result in results],
            message="Resultados del niño obtenidos",
        )
    except Exception:  # noqa: BLE001
        logger.exception("Error obteniendo resultados del niño %s", child_id)
        return Response.error("Error interno obteniendo resultados", 500)


@api_bp.route('/statistics', methods=['GET'])
@admin_required
def get_statistics():
    """Estadísticas generales del sistema (solo panel admin)."""
    try:
        stats = db_service.get_statistics()
        return Response.success(data=stats, message="Estadísticas obtenidas")
    except Exception:  # noqa: BLE001
        logger.exception("Error obteniendo estadísticas")
        return Response.error("Error interno obteniendo estadísticas", 500)


# ==== ERROR HANDLERS ====

@api_bp.errorhandler(404)
def not_found(error):
    return Response.error("Ruta no encontrada", 404)


@api_bp.errorhandler(500)
def internal_error(error):
    return Response.error("Error interno del servidor", 500)
