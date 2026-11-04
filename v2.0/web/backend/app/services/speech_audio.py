"""PCM mono a WAV, con margen de pico y bordes suaves, sin dependencias extra."""

import io
import sys
import wave
from array import array


def prepare_wav(pcm, sample_rate=24000):
    if len(pcm) < 2 or len(pcm) % 2:
        raise ValueError('El proveedor devolvió PCM vacío o incompleto')
    samples = array('h')
    samples.frombytes(pcm)
    if sys.byteorder != 'little':
        samples.byteswap()
    peak = max(map(abs, samples))
    gain = min(1.0, 0.88 * 32767 / peak) if peak else 1.0
    if gain < 1.0:
        samples = array('h', (int(sample * gain) for sample in samples))
    fade_frames = max(1, min(sample_rate // 100, len(samples) // 2))
    # Solo los bordes necesitan la envolvente: no recorrer toda la grabación
    # con tres divisiones y min() por cada muestra.
    for index in range(fade_frames):
        envelope = index / fade_frames
        samples[index] = int(samples[index] * envelope)
        samples[-1 - index] = int(samples[-1 - index] * envelope)
    if sys.byteorder != 'little':
        samples.byteswap()
    buffer = io.BytesIO()
    with wave.open(buffer, 'wb') as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(sample_rate)
        output.writeframes(samples.tobytes())
    return buffer.getvalue()
