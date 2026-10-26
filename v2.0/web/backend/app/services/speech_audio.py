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
    peak = max(abs(sample) for sample in samples)
    gain = min(1.0, 0.88 * 32767 / peak) if peak else 1.0
    fade_frames = max(1, min(sample_rate // 100, len(samples) // 2))
    for index, sample in enumerate(samples):
        envelope = min(1.0, index / fade_frames, (len(samples) - 1 - index) / fade_frames)
        samples[index] = int(sample * gain * envelope)
    if sys.byteorder != 'little':
        samples.byteswap()
    buffer = io.BytesIO()
    with wave.open(buffer, 'wb') as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(sample_rate)
        output.writeframes(samples.tobytes())
    return buffer.getvalue()
