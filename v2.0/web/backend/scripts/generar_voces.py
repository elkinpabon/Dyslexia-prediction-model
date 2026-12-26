"""Graba la voz de Lumi y comprueba cada audio.

Las frases van dentro de la app (``dyslexia_app/assets/voice``) y el dictado,
letras y palabras, en el servidor (``app/voice_library``).

Uso (desde ``v2.0``, con ELEVENLABS_API_KEY en el entorno):

    python web/backend/scripts/generar_voces.py frases.json muestra.wav

``frases.json`` lo escribe la prueba ``test/lumi_voice_test.dart`` de la app con
la variable LUMI_PHRASES_OUT. ``muestra.wav`` es la muestra aprobada, solo
con la parte animada: las letras neutras bajarían el tono de referencia. Una toma
se acepta si faster-whisper entiende el texto exacto y si su tono se parece al
de la muestra. Solo consume créditos por lo que falta, o por todo si cambian la
voz o su estilo.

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
import wave
from pathlib import Path

BACKEND = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND))

import av  # noqa: E402
import numpy as np  # noqa: E402
from elevenlabs import ElevenLabs, VoiceSettings  # noqa: E402
from faster_whisper import WhisperModel  # noqa: E402

from app.config import Config  # noqa: E402
from app.services.speech_library import LIBRARY_DIR, SpeechLibrary  # noqa: E402
from app.services.speech_text import LETTER_NAMES, SIMILARITY, is_stimulus, performance, spoken_text  # noqa: E402

APP_VOICE = BACKEND.parent.parent / 'dyslexia_app' / 'assets' / 'voice'
ATTEMPTS = 6
RATE = 24000  # El mismo formato con el que se hicieron las muestras.
MAX_TONE_SHIFT = 3  # Semitonos respecto a la muestra.
# Una letra suelta es demasiado corta: «ge» llegaba a salir como una risa. Se
# graba dentro de una frase y se recorta el final.
LETTER_CARRIER = '[clear, warm] Escucha la letra... {}.'
NUMBERS = {'10': 'diez', '5': 'cinco', '7': 'siete'}


def plain(text):
    text = unicodedata.normalize('NFD', text.lower())
    text = ''.join(c for c in text if unicodedata.category(c) != 'Mn')
    return re.sub(r'[^a-z0-9]', '', re.sub(r'\d+', lambda m: NUMBERS.get(m[0], m[0]), text))


def named_letter(text):
    """Nombre de la letra citada en la frase, si cita alguna."""
    names = '|'.join(sorted(set(LETTER_NAMES.values()), key=len, reverse=True))
    match = re.search(rf'\bletras? ({names})\b', spoken_text(text).lower())
    return match and match[1]


def understood(spoken, heard, letter):
    if letter:
        tail = heard.lower().split('letra')[-1].replace('é', 'e').replace('í', 'i')
        return re.sub(r'[^a-zñ ]', '', tail).strip() in {letter, spoken}
    if is_stimulus(spoken):
        return plain(heard) == plain(spoken)
    return (named_letter(spoken) == named_letter(heard)
            and difflib.SequenceMatcher(None, plain(spoken), plain(spoken_text(heard))).ratio() > 0.985)


def tone(samples):
    """Frecuencia fundamental mediana de la voz, en Hz."""
    size, found = RATE * 40 // 1000, []
    threshold = np.sqrt(np.mean(samples ** 2)) * 0.5
    for start in range(0, len(samples) - size, size // 2):
        block = samples[start:start + size]
        if np.sqrt(np.mean(block ** 2)) < threshold:
            continue
        block = block - block.mean()
        correlation = np.correlate(block, block, 'full')[size - 1:]
        low, high = RATE // 600, RATE // 120
        lag = low + int(np.argmax(correlation[low:high]))
        if correlation[lag] > 0.5 * correlation[0]:
            found.append(RATE / lag)
    return float(np.median(found)) if found else 0.0


def last_word(samples):
    """Lo que suena tras la última pausa."""
    step = RATE // 100
    level = np.sqrt(np.mean(samples[:len(samples) // step * step].reshape(-1, step) ** 2, axis=1))
    voiced = level > level.max() * 0.03
    end = start = int(np.flatnonzero(voiced)[-1])
    silence = 0
    while start > 0 and silence < 12:
        silence = 0 if voiced[start] else silence + 1
        start -= 1
    word = samples[max(0, start + silence - 4) * step:(end + 12) * step]
    return word if 0.2 < len(word) / RATE < 1.4 else None


def encode(samples):
    """MP3 con volumen uniforme y bordes suaves."""
    active = samples[np.abs(samples) > np.abs(samples).max() * 0.05]
    samples = samples * min(0.16 / np.sqrt(np.mean(active ** 2)), 0.89 / np.abs(samples).max())
    step = RATE // 100
    fade = np.linspace(0, 1, step)
    samples[:step] *= fade
    samples[-step:] *= fade[::-1]
    output = io.BytesIO()
    with av.open(output, 'w', format='mp3') as target:
        stream = target.add_stream('libmp3lame', rate=RATE)
        stream.bit_rate, stream.layout = 96000, 'mono'
        frame = av.AudioFrame.from_ndarray((samples * 32767).astype('<i2').reshape(1, -1), format='s16', layout='mono')
        frame.sample_rate = RATE
        for packet in [*stream.encode(frame), *stream.encode(None)]:
            target.mux(packet)
    return output.getvalue()


def record(directory, phrases, client, listener, reference):
    voice, model = Config.ELEVENLABS_VOICE_ID, Config.ELEVENLABS_MODEL_ID
    directory.mkdir(parents=True, exist_ok=True)
    result, doubtful = {}, []
    for phrase in phrases:
        spoken = spoken_text(phrase)
        directed, stability = performance(phrase)
        letter = next((key for key, name in LETTER_NAMES.items() if name == spoken), None)
        if letter:
            directed = LETTER_CARRIER.format(spoken)
        digest = hashlib.sha256(f'{voice}|{model}|{stability}|{SIMILARITY}|{directed}'.encode()).hexdigest()[:10]
        slug = unicodedata.normalize('NFD', spoken.lower()).encode('ascii', 'ignore').decode()
        name = f"{re.sub(r'[^a-z0-9]+', '-', slug)[:32].strip('-')}-{digest}.mp3"
        result[SpeechLibrary.key(phrase)] = name
        path = directory / name
        if path.exists():
            continue
        best = None
        for attempt in range(1, ATTEMPTS + 1):
            pcm = b''.join(client.text_to_speech.convert(
                text=directed, voice_id=voice, model_id=model, language_code='es',
                output_format=f'pcm_{RATE}', seed=1000 + attempt,
                voice_settings=VoiceSettings(stability=stability, similarity_boost=SIMILARITY)))
            samples = np.frombuffer(pcm, '<i2').astype(np.float64) / 32768
            segments, _ = listener.transcribe(io.BytesIO(encode(samples)), language='es', beam_size=5)
            heard = ' '.join(s.text.strip() for s in segments)
            shift = 0.0
            if not is_stimulus(spoken):
                pitch = tone(samples)
                shift = abs(12 * np.log2(pitch / reference)) if pitch else 99.0
            if letter:
                samples = last_word(samples)
            correct = samples is not None and understood(spoken, heard, letter)
            if samples is not None and (best is None or (not correct, shift) < best[0]):
                best = (not correct, shift), samples, heard
            if correct and shift <= MAX_TONE_SHIFT:
                break
        if best is None:
            sys.exit(f'No se pudo recortar «{spoken}».')
        (wrong, shift), samples, heard = best
        if wrong or shift > MAX_TONE_SHIFT:
            doubtful.append((spoken, heard, round(shift, 1)))
        path.write_bytes(encode(samples))
        print(f'{spoken[:60]!r} -> {heard[:60]!r} (intentos {attempt}, tono {shift:.1f})', flush=True)

    (directory / 'index.json').write_text(json.dumps({
        'voice_id': voice, 'voice_name': Config.ELEVENLABS_VOICE_NAME, 'model_id': model, 'phrases': result,
    }, ensure_ascii=False, indent=1), encoding='utf-8')
    for path in directory.glob('*.mp3'):
        if path.name not in result.values():
            path.unlink()
    print(f'{directory.name}: {len(result)} textos; {len(doubtful)} por revisar: {doubtful}', flush=True)


def main():
    phrases = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
    with wave.open(sys.argv[2], 'rb') as sample:
        if (sample.getframerate(), sample.getnchannels()) != (RATE, 1):
            sys.exit(f'La muestra debe ser mono de {RATE} Hz.')
        reference = tone(np.frombuffer(sample.readframes(sample.getnframes()), '<i2').astype(np.float64) / 32768)
    print(f'Tono de la muestra: {reference:.0f} Hz')
    client = ElevenLabs(timeout=60)
    listener = WhisperModel('large-v3-turbo', device='cpu', compute_type='int8')
    record(APP_VOICE, phrases['app'], client, listener, reference)
    record(LIBRARY_DIR, phrases['servidor'], client, listener, reference)


if __name__ == '__main__':
    if not os.getenv('ELEVENLABS_API_KEY'):
        sys.exit('Falta ELEVENLABS_API_KEY.')
    main()
