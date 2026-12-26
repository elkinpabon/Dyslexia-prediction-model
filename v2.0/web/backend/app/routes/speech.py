import logging
import math
import os

from flask import Blueprint, Response, current_app, jsonify, request

from app.services.speech_library import SpeechLibrary
from app.services.speech_service import SpeechProviderError, SpeechService
from app.routes.learning import speech_access_required

speech_bp = Blueprint('speech', __name__, url_prefix='/api/speech')
logger = logging.getLogger(__name__)


@speech_bp.get('/status')
def status():
    """Configuración local: no genera audio ni afirma que el plan habilite la voz."""
    return jsonify(success=True, data={
        'configured': bool(os.getenv('ELEVENLABS_API_KEY')),
        'voice_name': current_app.config['ELEVENLABS_VOICE_NAME'],
        'voice_id': current_app.config['ELEVENLABS_VOICE_ID'],
        'model_id': current_app.config['ELEVENLABS_MODEL_ID'],
        'provider_access_verified': False,
    })


@speech_bp.post('/synthesize')
@speech_access_required
def synthesize():
    """Devuelve la voz de Lumi; protegido por la X-Api-Key global."""
    if request.content_length is not None and request.content_length > 12000:
        return jsonify(success=False, message='La instrucción es demasiado larga'), 413
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message='Se requiere un objeto JSON'), 400
    text = data.get('text')
    speed = data.get('speed', 0.9)
    limit = 400 if request.headers.get('Authorization', '').startswith('Student ') else 2000
    if not isinstance(text, str) or not text.strip() or len(text) > limit:
        return jsonify(success=False, message='El texto debe tener entre 1 y 2000 caracteres'), 400
    if (isinstance(speed, bool) or not isinstance(speed, (int, float))
            or not math.isfinite(speed) or not 0.7 <= speed <= 1.2):
        return jsonify(success=False, message='La velocidad debe estar entre 0.7 y 1.2'), 400

    try:
        result = current_app.extensions['speech_service'].render(text.strip(), round(speed, 2))
    except SpeechProviderError as error:
        logger.warning('Síntesis de voz rechazada: %s', error.code)
        return jsonify(success=False, message=str(error), error_code=error.code), error.status_code
    except Exception as error:
        # No registrar el texto, la clave ni el cuerpo de errores del proveedor.
        logger.warning('Síntesis de voz no disponible (%s)', type(error).__name__)
        return jsonify(success=False, message='No se pudo obtener la voz de instrucciones. Inténtalo de nuevo.'), 503
    return Response(result.audio, mimetype=result.mimetype, headers={
        'Cache-Control': 'no-store',
        'X-Speech-Voice': current_app.config['ELEVENLABS_VOICE_NAME'],
        'X-Speech-Cache': result.cache_status,
        'Server-Timing': f'speech;dur={result.elapsed_ms:.2f}',
    })


def init_speech(app):
    app.extensions['speech_service'] = SpeechService(
        app.config['ELEVENLABS_VOICE_ID'], app.config['ELEVENLABS_MODEL_ID'],
        cache_dir=app.config.get('SPEECH_CACHE_DIR'),
        library=SpeechLibrary(app.config['ELEVENLABS_VOICE_ID']),
    )
    app.register_blueprint(speech_bp)
