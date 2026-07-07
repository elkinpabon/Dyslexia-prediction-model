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

import logging
import time
from collections import defaultdict, deque
from functools import wraps

from flask import Blueprint, request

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


# ==== SALUD Y METADATA ====

@api_bp.route('/health', methods=['GET'])
def health():
    """Estado del servidor y del modelo de inferencia."""
    ready = inference_service.is_ready
    info = inference_service.model_info() if ready else {}
    return Response.success(
        data={
            "status": "healthy" if ready else "degraded",
            "model_loaded": ready,
            "model_version": info.get("version"),
            "model_error": inference_service.load_error,
        },
        message="Servidor operativo" if ready else "Servidor sin modelo",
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

    try:
        user, rounds = validate_evaluation_payload(data)
    except PayloadValidationError as exc:
        logger.warning("Payload inválido en rounds/evaluate: %s", exc)
        return Response.error(str(exc), 400)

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
    try:
        saved = db_service.create_test_result(test_result_data)
        logger.info("Resultado guardado en BD con ID: %s", saved.id)
    except Exception as exc:  # noqa: BLE001
        logger.warning("No se pudo guardar el resultado en BD: %s", exc)

    # ---- Respuesta (contrato estable con la app) ----
    return Response.success(
        data={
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

@api_bp.route('/users', methods=['GET', 'POST'])
def users():
    """Gestión de usuarios."""
    if request.method == 'GET':
        try:
            all_users = db_service.get_all_users()
            return Response.success(
                data=[user.to_dict() for user in all_users],
                message="Usuarios obtenidos exitosamente",
            )
        except Exception as e:  # noqa: BLE001
            return Response.error(f"Error obteniendo usuarios: {e}", 500)

    try:
        user = db_service.create_user(request.get_json())
        return Response.success(
            data=user.to_dict(), message="Usuario creado exitosamente"
        )
    except Exception as e:  # noqa: BLE001
        return Response.error(f"Error creando usuario: {e}", 500)


@api_bp.route('/users/<user_id>', methods=['GET', 'PUT', 'DELETE'])
def user_by_id(user_id):
    """Operaciones sobre un usuario específico."""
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
    except Exception as e:  # noqa: BLE001
        return Response.error(f"Error en operación de usuario: {e}", 500)


# ==== PANEL ADMIN: NIÑOS ====

@api_bp.route('/children', methods=['GET', 'POST'])
def children():
    """Gestión de niños."""
    if request.method == 'GET':
        try:
            all_children = db_service.get_all_children()
            return Response.success(
                data=[child.to_dict() for child in all_children],
                message="Niños obtenidos exitosamente",
            )
        except Exception as e:  # noqa: BLE001
            return Response.error(f"Error obteniendo niños: {e}", 500)

    try:
        data = request.get_json()
        user_id = data.get('user_id')
        if not user_id:
            return Response.error("user_id es requerido", 400)
        if not db_service.get_user(user_id):
            return Response.error(
                f"Usuario (tutor) con ID '{user_id}' no encontrado. "
                "Registra primero al tutor.",
                404,
            )
        child = db_service.create_child(data)
        return Response.success(
            data=child.to_dict(),
            message="Niño creado exitosamente",
            status_code=201,
        )
    except Exception as e:  # noqa: BLE001
        logger.exception("Error creando niño")
        return Response.error(f"Error creando niño: {e}", 500)


@api_bp.route('/children/<child_id>', methods=['GET', 'PUT', 'DELETE'])
def child_by_id(child_id):
    """Operaciones sobre un niño específico."""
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
    except Exception as e:  # noqa: BLE001
        return Response.error(f"Error en operación de niño: {e}", 500)


# ==== PANEL ADMIN: RESULTADOS Y ESTADISTICAS ====

@api_bp.route('/results', methods=['GET'])
def get_all_results():
    """Todos los resultados de pruebas (panel admin)."""
    try:
        results = db_service.get_all_test_results()
        data = []
        for result in results:
            result_dict = result.to_dict()
            if result.user:
                result_dict['userName'] = result.user.name
            data.append(result_dict)
        return Response.success(data=data, message="Resultados obtenidos")
    except Exception as e:  # noqa: BLE001
        return Response.error(f"Error obteniendo resultados: {e}", 500)


@api_bp.route('/results/user/<user_id>', methods=['GET'])
def get_results_by_user(user_id):
    """Resultados de un usuario específico."""
    try:
        results = db_service.get_test_results_by_user(user_id)
        return Response.success(
            data=[result.to_dict() for result in results],
            message="Resultados del usuario obtenidos",
        )
    except Exception as e:  # noqa: BLE001
        return Response.error(f"Error obteniendo resultados: {e}", 500)


@api_bp.route('/results/child/<child_id>', methods=['GET'])
def get_results_by_child(child_id):
    """Resultados de un niño específico."""
    try:
        results = db_service.get_test_results_by_child(child_id)
        return Response.success(
            data=[result.to_dict() for result in results],
            message="Resultados del niño obtenidos",
        )
    except Exception as e:  # noqa: BLE001
        return Response.error(f"Error obteniendo resultados: {e}", 500)


@api_bp.route('/statistics', methods=['GET'])
def get_statistics():
    """Estadísticas generales del sistema."""
    try:
        stats = db_service.get_statistics()
        return Response.success(data=stats, message="Estadísticas obtenidas")
    except Exception as e:  # noqa: BLE001
        return Response.error(f"Error obteniendo estadísticas: {e}", 500)


# ==== ERROR HANDLERS ====

@api_bp.errorhandler(404)
def not_found(error):
    return Response.error("Ruta no encontrada", 404)


@api_bp.errorhandler(500)
def internal_error(error):
    return Response.error("Error interno del servidor", 500)
