"""Síntesis de instrucciones. La clave nunca sale del backend."""

import hashlib
import os
import logging
import struct
import tempfile
import time
import re
from collections import OrderedDict
from concurrent.futures import Future
from dataclasses import dataclass
from pathlib import Path
from threading import BoundedSemaphore, Lock

from elevenlabs import ElevenLabs, VoiceSettings
from elevenlabs.core.api_error import ApiError
from app.services.speech_audio import prepare_wav
from app.services.speech_text import SIMILARITY, performance, spoken_text

logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class SpeechAudioResult:
    audio: bytes
    cache_status: str
    elapsed_ms: float
    mimetype: str = 'audio/wav'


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

    def __init__(self, voice_id, model_id, client_factory=ElevenLabs, cache_dir=None, library=None):
        self.voice_id = voice_id
        self.model_id = model_id
        self._client_factory = client_factory
        self._client = None
        self._cache = OrderedDict()
        self._cache_bytes = 0
        self._lock = Lock()
        self._pending = {}
        self._slots = BoundedSemaphore(2)
        self._cache_dir = Path(cache_dir) if cache_dir else None
        self._library = library

    def synthesize(self, text, speed):
        return self.render(text, speed).audio

    def render(self, text, speed):
        started = time.perf_counter()
        recorded = self._library.find(text) if self._library else None
        if recorded is not None:
            return SpeechAudioResult(recorded, 'library', (time.perf_counter() - started) * 1000, 'audio/mpeg')
        audio, status = self._obtain(text, speed)
        return SpeechAudioResult(audio, status, (time.perf_counter() - started) * 1000)

    def _disk_read(self, key):
        if self._cache_dir is None:
            return None
        path = self._cache_dir / f'{key}.wav'
        try:
            if time.time() - path.stat().st_mtime > 7 * 24 * 3600:
                path.unlink(missing_ok=True)
                return None
            audio = path.read_bytes()
            if (len(audio) < 44 or audio[:4] != b'RIFF' or audio[8:12] != b'WAVE'
                    or struct.unpack('<I', audio[4:8])[0] + 8 != len(audio)):
                path.unlink(missing_ok=True)
                return None
            return audio
        except (OSError, ValueError):
            return None

    def _disk_write(self, key, audio):
        if self._cache_dir is None:
            return
        temporary = None
        try:
            self._cache_dir.mkdir(parents=True, exist_ok=True)
            with tempfile.NamedTemporaryFile(dir=self._cache_dir, suffix='.tmp', delete=False) as output:
                temporary = Path(output.name)
                output.write(audio)
            os.replace(temporary, self._cache_dir / f'{key}.wav')
            files = sorted((path for path in self._cache_dir.glob('*.wav')
                            if re.fullmatch(r'[a-f0-9]{64}\.wav', path.name)),
                           key=lambda path: path.stat().st_mtime)
            total = sum(path.stat().st_size for path in files)
            while len(files) > 256 or total > 128 * 1024 * 1024:
                oldest = files.pop(0)
                total -= oldest.stat().st_size
                oldest.unlink(missing_ok=True)
        except OSError:
            logger.warning('Caché de voz en disco no disponible; se conserva la caché en memoria.')
        finally:
            if temporary is not None:
                try:
                    temporary.unlink(missing_ok=True)
                except OSError:
                    pass

    def _obtain(self, text, speed):
        if not os.getenv('ELEVENLABS_API_KEY'):
            raise SpeechProviderError('Falta configurar ElevenLabs en el servidor.', 'VOICE_NOT_CONFIGURED', 503)

        key = hashlib.sha256(
            f'{self.voice_id}|{self.model_id}|wav24-lumi-es-v5|{speed:.2f}|{text}'.encode('utf-8')
        ).hexdigest()
        with self._lock:
            if key in self._cache:
                self._cache.move_to_end(key)
                return self._cache[key], 'memory'
            pending = self._pending.get(key)
            owner = pending is None
            if owner:
                pending = self._pending[key] = Future()
        if not owner:
            return pending.result(timeout=34), 'shared'
        try:
            audio = self._disk_read(key)
            status = 'disk'
            if audio is None:
                if not self._slots.acquire(timeout=5):
                    raise SpeechProviderError('La voz está ocupada. Inténtalo de nuevo.', 'VOICE_BUSY', 503)
                try:
                    audio = self._generate(text, speed)
                finally:
                    self._slots.release()
                self._disk_write(key, audio)
                status = 'generated'
            with self._lock:
                if len(audio) <= 16 * 1024 * 1024:
                    self._cache[key] = audio
                    self._cache_bytes += len(audio)
                    while len(self._cache) > 128 or self._cache_bytes > 16 * 1024 * 1024:
                        _, expired = self._cache.popitem(last=False)
                        self._cache_bytes -= len(expired)
                pending.set_result(audio)
            return audio, status
        except Exception as error:
            pending.set_exception(error)
            raise
        finally:
            with self._lock:
                self._pending.pop(key, None)

    def _request(self, text, speed):
        """Ajustes por modelo. El español se fuerza siempre que el modelo lo admite."""
        if self.model_id == 'eleven_multilingual_v2':
            return spoken_text(text), {'voice_settings': VoiceSettings(
                stability=0.6, similarity_boost=0.8, use_speaker_boost=False, style=0.0, speed=speed)}
        directed, stability = performance(text, speed)
        # Eleven v4 no admite velocidad ni estilo: se indican en el texto.
        return directed, {'language_code': 'es', 'voice_settings': VoiceSettings(
            stability=stability, similarity_boost=SIMILARITY)}

    def _generate(self, text, speed):
        with self._lock:
            if self._client is None:
                self._client = self._client_factory(timeout=25.0)
        try:
            text, options = self._request(text, speed)
            pcm = b''.join(self._client.text_to_speech.convert(
                    text=text,
                    voice_id=self.voice_id,
                    model_id=self.model_id,
                    output_format='pcm_24000',
                    request_options={'max_retries': 0},
                    **options,
            ))
        except ApiError as error:
            raise provider_error(error) from None
        return prepare_wav(pcm)
