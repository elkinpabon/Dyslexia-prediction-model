"""Contrato de voz y caché: proveedor simulado, sin consumo de ElevenLabs."""

import os
import sys
import io
import struct
import wave
from concurrent.futures import ThreadPoolExecutor
from threading import Event
from types import SimpleNamespace
from unittest.mock import Mock

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))

from app import create_app
from app.config import TestingConfig
from app.services.speech_library import SpeechLibrary
from app.services.speech_service import SpeechService
from app.services.speech_text import LETTER_NAMES, performance, spoken_text
from app.services.speech_audio import prepare_wav
from elevenlabs.core.api_error import ApiError


class SpeechTestConfig(TestingConfig):
    SQLALCHEMY_DATABASE_URI = 'sqlite:///:memory:'


@pytest.fixture
def setup(monkeypatch):
    monkeypatch.setenv('ELEVENLABS_API_KEY', 'test-only-not-a-real-key')
    convert = Mock(side_effect=lambda **_: iter([struct.pack('<h', 12000) * 480]))
    factory = Mock(return_value=SimpleNamespace(text_to_speech=SimpleNamespace(convert=convert)))
    service = SpeechService(TestingConfig.ELEVENLABS_VOICE_ID, TestingConfig.ELEVENLABS_MODEL_ID, factory)
    app = create_app(SpeechTestConfig)
    app.extensions['speech_service'] = service
    return app.test_client(), convert, factory


def post(client, payload):
    login = client.post('/api/admin/login', json={
        'username': TestingConfig.ADMIN_USERNAME, 'password': TestingConfig.ADMIN_PASSWORD,
    }, headers={'X-Api-Key': TestingConfig.API_KEY})
    token = login.json['data']['token']
    return client.post('/api/speech/synthesize', json=payload,
                       headers={'X-Api-Key': TestingConfig.API_KEY, 'Authorization': f'Bearer {token}'})


def test_speech_requires_api_key(setup):
    client, convert, _ = setup
    assert client.post('/api/speech/synthesize', json={'text': 'Hola'}).status_code == 401
    convert.assert_not_called()


@pytest.mark.parametrize('payload', [
    None, [], {}, {'text': ''}, {'text': ' '}, {'text': 1},
    {'text': 'x' * 2001}, {'text': 'Hola', 'speed': True},
    {'text': 'Hola', 'speed': 0.6}, {'text': 'Hola', 'speed': 1.3},
    {'text': 'Hola', 'speed': '1'}, {'text': 'Hola', 'speed': float('nan')},
])
def test_invalid_speech_never_calls_provider(setup, payload):
    client, convert, _ = setup
    assert post(client, payload).status_code == 400
    convert.assert_not_called()


def test_lumi_returns_wav_and_reuses_identical_instructions(setup):
    client, convert, factory = setup
    for _ in range(2):
        response = post(client, {'text': ' Escucha con atención. '})
        assert response.status_code == 200
        assert response.mimetype == 'audio/wav'
        with wave.open(io.BytesIO(response.data), 'rb') as audio:
            assert audio.getframerate() == 24000
            assert audio.getnchannels() == 1
            assert audio.getnframes() == 480
        assert response.headers['X-Speech-Voice'] == TestingConfig.ELEVENLABS_VOICE_NAME
    convert.assert_called_once()
    factory.assert_called_once_with(timeout=25.0)
    args = convert.call_args.kwargs
    assert args['voice_id'] == TestingConfig.ELEVENLABS_VOICE_ID
    assert args['text'].endswith('] Escucha con atención.')
    assert args['language_code'] == 'es'
    assert args['model_id'] == 'eleven_v4'
    assert args['output_format'] == 'pcm_24000'
    assert args['voice_settings'].stability == 0.3
    assert args['voice_settings'].speed is None
    assert args['request_options']['max_retries'] == 0


def test_cache_distinguishes_speed(setup):
    client, convert, _ = setup
    assert post(client, {'text': 'Casa', 'speed': 0.7}).status_code == 200
    assert post(client, {'text': 'Casa', 'speed': 1.0}).status_code == 200
    assert convert.call_count == 2


def test_missing_key_does_not_call_provider(setup, monkeypatch):
    client, convert, factory = setup
    monkeypatch.delenv('ELEVENLABS_API_KEY')
    assert post(client, {'text': 'Hola'}).status_code == 503
    factory.assert_not_called()
    convert.assert_not_called()


def test_provider_failure_is_retryable_and_not_cached(setup):
    client, convert, _ = setup
    convert.side_effect = [RuntimeError('private provider details'), iter([b'\x00\x00' * 480])]
    response = post(client, {'text': 'Hola'})
    assert response.status_code == 503
    assert 'private provider details' not in response.get_data(as_text=True)
    assert post(client, {'text': 'Hola'}).status_code == 200


def test_empty_audio_is_not_success(setup):
    client, convert, _ = setup
    convert.side_effect = lambda **_: iter([])
    assert post(client, {'text': 'Hola'}).status_code == 503


def test_plan_restriction_is_explicit_instead_of_a_connection_error(setup):
    client, convert, _ = setup
    convert.side_effect = ApiError(status_code=402, body={
        'detail': {'code': 'paid_plan_required', 'message': 'private provider details'},
    })
    response = post(client, {'text': 'Hola'})
    assert response.status_code == 402
    assert response.json['error_code'] == 'VOICE_PLAN_REQUIRED'
    assert 'suscripción de pago' in response.json['message']
    assert 'private provider details' not in response.get_data(as_text=True)


def test_voice_status_does_not_generate_audio(setup):
    client, convert, factory = setup
    response = client.get('/api/speech/status', headers={'X-Api-Key': TestingConfig.API_KEY})
    assert response.status_code == 200
    assert response.json['data']['configured'] is True
    assert response.json['data']['provider_access_verified'] is False
    factory.assert_not_called()
    convert.assert_not_called()


def test_wav_keeps_headroom_and_smooths_edges_without_amplifying():
    pcm = struct.pack('<h', 32767) * 1000
    with wave.open(io.BytesIO(prepare_wav(pcm)), 'rb') as audio:
        samples = struct.unpack('<1000h', audio.readframes(1000))
    assert samples[0] == samples[-1] == 0
    assert max(samples) <= int(0.88 * 32767)
    assert samples[5] < samples[100] < samples[500]
    with wave.open(io.BytesIO(prepare_wav(b'\x00\x00' * 480)), 'rb') as audio:
        assert set(audio.readframes(480)) == {0}


@pytest.mark.parametrize('pcm', [b'', b'\x01', b'\x01\x00\x01'])
def test_wav_rejects_incomplete_pcm(pcm):
    with pytest.raises(ValueError):
        prepare_wav(pcm)


def test_different_phrases_do_not_wait_for_a_global_generation_lock(monkeypatch):
    monkeypatch.setenv('ELEVENLABS_API_KEY', 'test-only-not-a-real-key')
    started, release = Event(), Event()
    calls = []
    def convert(**kwargs):
        calls.append(kwargs['text'])
        if kwargs['text'] == 'slow':
            started.set()
            release.wait(3)
        return iter([b'\x00\x00' * 480])
    factory = Mock(return_value=SimpleNamespace(text_to_speech=SimpleNamespace(convert=convert)))
    service = SpeechService('voice-test', 'eleven_multilingual_v2', factory)
    with ThreadPoolExecutor(max_workers=3) as pool:
        first = pool.submit(service.render, 'slow', 0.9)
        assert started.wait(1)
        duplicate = pool.submit(service.render, 'slow', 0.9)
        fast = pool.submit(service.render, 'fast', 0.9)
        try:
            assert fast.result(timeout=1).cache_status == 'generated'
        finally:
            release.set()
        assert first.result().audio == duplicate.result().audio
    assert calls.count('slow') == calls.count('fast') == 1


def test_persistent_cache_survives_a_new_service_without_provider_calls(monkeypatch, tmp_path):
    monkeypatch.setenv('ELEVENLABS_API_KEY', 'test-only-not-a-real-key')
    factory = Mock(return_value=SimpleNamespace(text_to_speech=SimpleNamespace(
        convert=Mock(side_effect=lambda **_: iter([b'\x00\x00' * 480])))))
    first = SpeechService('voice-test', 'eleven_multilingual_v2', factory, cache_dir=tmp_path)
    generated = first.render('same phrase', 0.9)
    second = SpeechService('voice-test', 'eleven_multilingual_v2', Mock(side_effect=AssertionError('Provider must not be called')), cache_dir=tmp_path)
    cached = second.render('same phrase', 0.9)
    assert cached.cache_status == 'disk'
    assert cached.audio == generated.audio


def test_unwritable_cache_does_not_disable_speech(monkeypatch, tmp_path):
    monkeypatch.setenv('ELEVENLABS_API_KEY', 'test-only-not-a-real-key')
    blocked = tmp_path / 'not-a-directory'
    blocked.write_text('test')
    factory = Mock(return_value=SimpleNamespace(text_to_speech=SimpleNamespace(
        convert=Mock(side_effect=lambda **_: iter([b'\x00\x00' * 480])))))
    service = SpeechService('voice-test', 'eleven_multilingual_v2', factory, cache_dir=blocked)
    assert service.render('test', 0.9).audio.startswith(b'RIFF')
    assert service.render('test', 0.9).cache_status == 'memory'


@pytest.mark.parametrize('text, spoken', [
    ('b', 'be'), ('W', 'doble ve'), ('ñ', 'eñe'), ('y', 'i griega'), ('ku', 'cu'), ('ve', 'uve'),
    ('Busca todas las letras b.', 'Busca todas las letras be.'),
    ('¡Casi! Era la letra q', '¡Casi! Era la letra cu'),
    ('Toca SIN ERROR', 'Toca sin error'),
    ('La letra intrusa y la palabra', 'La letra intrusa y la palabra'),
    ('Observa las letras y los números', 'Observa las letras y los números'),
    ('Es la letra y.', 'Es la letra i griega.'),
    ('casa', 'casa'),
])
def test_letters_are_always_named_in_spanish(text, spoken):
    assert spoken_text(text) == spoken


def test_every_letter_reaches_the_provider_as_a_spanish_name(setup):
    client, convert, _ = setup
    for letter, name in LETTER_NAMES.items():
        # Aquí la biblioteca está desactivada: es la ruta de respaldo.
        assert post(client, {'text': letter}).status_code == 200
        sent = convert.call_args.kwargs
        assert sent['language_code'] == 'es'
        assert sent['text'].lower().endswith(f'] {name}.')


def test_stimuli_are_neutral_and_instructions_are_playful():
    assert 'playful' in performance('Escucha con atención.')[0]
    assert 'playful' not in performance('casa')[0]
    assert 'slow' in performance('casa', 0.7)[0]


def test_recorded_phrases_do_not_need_the_provider(monkeypatch, tmp_path):
    monkeypatch.delenv('ELEVENLABS_API_KEY', raising=False)
    (tmp_path / 'be.mp3').write_bytes(b'ID3-audio')
    (tmp_path / 'index.json').write_text('{"voice_id": "lumi", "phrases": {"b": "be.mp3"}}', encoding='utf-8')
    service = SpeechService('lumi', 'eleven_v4', library=SpeechLibrary('lumi', tmp_path))
    result = service.render(' B ', 0.9)
    assert (result.audio, result.cache_status, result.mimetype) == (b'ID3-audio', 'library', 'audio/mpeg')
    # Con otra voz configurada no se mezclan dos voces.
    assert SpeechLibrary('otra', tmp_path).find('b') is None


def test_published_library_matches_the_configured_voice():
    library = SpeechLibrary(TestingConfig.ELEVENLABS_VOICE_ID)
    for phrase in [*LETTER_NAMES, 'be', 'cu', 'casa', 'libro']:
        audio = library.find(phrase)
        assert audio and (audio[:3] == b'ID3' or audio[0] == 0xFF), phrase
