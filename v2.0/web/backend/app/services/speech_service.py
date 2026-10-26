"""Síntesis de instrucciones. La clave nunca sale del backend."""

import hashlib
import os
from collections import OrderedDict
from threading import Lock

from elevenlabs import ElevenLabs, VoiceSettings
from elevenlabs.core.api_error import ApiError
from app.services.speech_audio import prepare_wav


class SpeechProviderError(Exception):
    def __init__(self, message, code, status_code):
        super().__init__(message)
        self.code = code
        self.status_code = status_code


def provider_error(error):
    detail = error.body.get('detail', {}) if isinstance(error.body, dict) else {}
    code = detail.get('code') or detail.get('status') if isinstance(detail, dict) else ''
    if error.status_code == 402 and code == 'paid_plan_required':
        return SpeechProviderError(
            'ElevenLabs bloqueó la voz seleccionada: tu plan no permite usar esta voz de biblioteca por API. '
            'Activa una suscripción de pago con acceso a Voice Library o revisa el saldo API de la cuenta.',
            'VOICE_PLAN_REQUIRED', 402,
        )
    if error.status_code == 401:
        return SpeechProviderError('ElevenLabs rechazó la credencial del servidor.', 'VOICE_AUTH_ERROR', 503)
    if error.status_code in (402, 429):
        return SpeechProviderError(
            'ElevenLabs no permite generar audio ahora. Revisa los créditos o inténtalo más tarde.',
            'VOICE_QUOTA_OR_RATE_LIMIT', 429,
        )
    return SpeechProviderError('No se pudo obtener la voz de instrucciones. Inténtalo de nuevo.', 'VOICE_UNAVAILABLE', 503)


class SpeechService:
    """Caché acotada de WAV por voz, modelo, velocidad y texto, por proceso."""

    def __init__(self, voice_id, model_id, client_factory=ElevenLabs):
        self.voice_id = voice_id
        self.model_id = model_id
        self._client_factory = client_factory
        self._client = None
        self._cache = OrderedDict()
        self._cache_bytes = 0
        self._lock = Lock()

    def synthesize(self, text, speed):
        if not os.getenv('ELEVENLABS_API_KEY'):
            raise SpeechProviderError('Falta configurar ElevenLabs en el servidor.', 'VOICE_NOT_CONFIGURED', 503)

        key = hashlib.sha256(
            f'{self.voice_id}|{self.model_id}|wav24-v1|{speed:.2f}|{text}'.encode('utf-8')
        ).hexdigest()
        # Evita que dos peticiones simultáneas generen dos veces la misma frase.
        with self._lock:
            if key in self._cache:
                self._cache.move_to_end(key)
                return self._cache[key]
            if self._client is None:
                self._client = self._client_factory(timeout=25.0)
            try:
                options = {} if self.model_id == 'eleven_multilingual_v2' else {'language_code': 'es'}
                pcm = b''.join(self._client.text_to_speech.convert(
                    text=text,
                    voice_id=self.voice_id,
                    model_id=self.model_id,
                    output_format='pcm_24000',
                    request_options={'max_retries': 0},
                    voice_settings=VoiceSettings(
                        stability=0.6,
                        similarity_boost=0.8,
                        use_speaker_boost=False,
                        style=0.15,
                        speed=speed,
                    ),
                    **options,
                ))
            except ApiError as error:
                raise provider_error(error) from None
            audio = prepare_wav(pcm)
            if len(audio) <= 16 * 1024 * 1024:
                self._cache[key] = audio
                self._cache_bytes += len(audio)
                while len(self._cache) > 128 or self._cache_bytes > 16 * 1024 * 1024:
                    _, expired = self._cache.popitem(last=False)
                    self._cache_bytes -= len(expired)
            return audio
