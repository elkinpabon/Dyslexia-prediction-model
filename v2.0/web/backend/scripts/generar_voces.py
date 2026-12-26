"""Graba las frases fijas de Lumi en ``app/voice_library`` y las comprueba.

Uso (desde ``v2.0``, con ELEVENLABS_API_KEY en el entorno):

    python web/backend/scripts/generar_voces.py frases.json

``frases.json`` lo escribe la prueba ``test/lumi_voice_test.dart`` de la app con
la variable LUMI_PHRASES_OUT. Cada audio se transcribe con faster-whisper; si no
se entiende lo que debía decir, se vuelve a grabar. Solo consume créditos por
las frases que faltan, o por todas si cambia la voz.

Requiere además: ``pip install faster-whisper``.
"""

import difflib
import hashlib
import io
import json
import os
import re
import sys
import unicodedata
from pathlib import Path

BACKEND = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND))

import av  # noqa: E402
import numpy as np  # noqa: E402
from elevenlabs import ElevenLabs, VoiceSettings  # noqa: E402
from faster_whisper import WhisperModel  # noqa: E402

from app.config import Config  # noqa: E402
from app.services.speech_library import LIBRARY_DIR, SpeechLibrary  # noqa: E402
from app.services.speech_text import LETTER_NAMES, is_stimulus, performance, spoken_text  # noqa: E402

ATTEMPTS = 6
# Una letra suelta es demasiado corta: «ge» llegaba a salir como una risa. Se
# graba dentro de una frase y se recorta el final.
LETTER_CARRIER = '[clear, warm] Escucha la letra... {}.'
RATE = 44100


def plain(text):
    text = unicodedata.normalize('NFD', text.lower())
    return re.sub(r'[^a-z0-9]', '', ''.join(c for c in text if unicodedata.category(c) != 'Mn'))


def understood(spoken, heard, letter):
    if letter:
        tail = heard.lower().split('letra')[-1]
        tail = re.sub(r'[^a-zñ ]', '', tail.replace('é', 'e').replace('í', 'i')).strip()
        return tail in {letter, spoken}
    if is_stimulus(spoken):
        return plain(heard) == plain(spoken)
    return difflib.SequenceMatcher(None, plain(spoken), plain(heard)).ratio() > 0.93


def last_word(audio):
    """Lo que suena tras la última pausa, en MP3 y con volumen uniforme."""
    with av.open(io.BytesIO(audio)) as source:
        resampler = av.AudioResampler('s16', 'mono', RATE)
        samples = np.concatenate([
            part.to_ndarray().ravel() for frame in source.decode(audio=0) for part in resampler.resample(frame)
        ]).astype(np.float64) / 32768
    step = RATE // 100
    level = np.sqrt(np.mean(samples[:len(samples) // step * step].reshape(-1, step) ** 2, axis=1))
    voiced = level > level.max() * 0.03
    end = start = int(np.flatnonzero(voiced)[-1])
    silence = 0
    while start > 0 and silence < 12:
        silence = 0 if voiced[start] else silence + 1
        start -= 1
    word = samples[max(0, start + silence - 4) * step:(end + 12) * step]
    if not 0.2 < len(word) / RATE < 1.4:
        return None
    word = word * min(0.1 / np.sqrt(np.mean(word ** 2)), 0.89 / np.abs(word).max())
    fade = np.linspace(0, 1, step)
    word[:step] *= fade
    word[-step:] *= fade[::-1]
    output = io.BytesIO()
    with av.open(output, 'w', format='mp3') as target:
        stream = target.add_stream('libmp3lame', rate=RATE)
        stream.bit_rate, stream.layout = 128000, 'mono'
        frame = av.AudioFrame.from_ndarray((word * 32767).astype('<i2').reshape(1, -1), format='s16', layout='mono')
        frame.sample_rate = RATE
        for packet in [*stream.encode(frame), *stream.encode(None)]:
            target.mux(packet)
    return output.getvalue()


def main():
    phrases = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
    voice, model = Config.ELEVENLABS_VOICE_ID, Config.ELEVENLABS_MODEL_ID
    LIBRARY_DIR.mkdir(exist_ok=True)
    index_path = LIBRARY_DIR / 'index.json'
    previous = json.loads(index_path.read_text(encoding='utf-8')) if index_path.exists() else {}
    known = previous.get('phrases', {}) if previous.get('voice_id') == voice else {}

    client = ElevenLabs(timeout=60)
    listener = WhisperModel('large-v3-turbo', device='cpu', compute_type='int8')
    result, doubtful = {}, []
    for phrase in phrases:
        spoken = spoken_text(phrase)
        directed, stability = performance(phrase)
        letter = next((key for key, name in LETTER_NAMES.items() if name == spoken), None)
        if letter:
            directed = LETTER_CARRIER.format(spoken)
        digest = hashlib.sha256(f'{voice}|{model}|{directed}'.encode()).hexdigest()[:10]
        name = f"{re.sub(r'[^a-z0-9]+', '-', unicodedata.normalize('NFD', spoken.lower()).encode('ascii', 'ignore').decode())[:32].strip('-')}-{digest}.mp3"
        result[SpeechLibrary.key(phrase)] = name
        path = LIBRARY_DIR / name
        if path.exists():
            continue
        heard = ''
        for attempt in range(ATTEMPTS):
            audio = b''.join(client.text_to_speech.convert(
                text=directed, voice_id=voice, model_id=model, language_code='es',
                output_format='mp3_44100_128', seed=1000 + attempt,
                voice_settings=VoiceSettings(stability=stability, similarity_boost=0.75)))
            segments, _ = listener.transcribe(io.BytesIO(audio), language='es', beam_size=5)
            heard = ' '.join(s.text.strip() for s in segments)
            if letter:
                audio = last_word(audio) or b''
            if audio and understood(spoken, heard, letter):
                break
        else:
            doubtful.append((spoken, heard))
            if not audio:
                sys.exit(f'No se pudo recortar «{spoken}».')
        path.write_bytes(audio)
        print(f'{spoken[:60]!r} -> {heard[:60]!r} (intento {attempt + 1})', flush=True)

    index_path.write_text(json.dumps({
        'voice_id': voice, 'voice_name': Config.ELEVENLABS_VOICE_NAME, 'model_id': model, 'phrases': result,
    }, ensure_ascii=False, indent=1), encoding='utf-8')
    for path in LIBRARY_DIR.glob('*.mp3'):
        if path.name not in result.values():
            path.unlink()
    print(f'{len(result)} frases; {len(doubtful)} por revisar: {doubtful}')


if __name__ == '__main__':
    if not os.getenv('ELEVENLABS_API_KEY'):
        sys.exit('Falta ELEVENLABS_API_KEY.')
    main()
