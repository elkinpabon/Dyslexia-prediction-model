"""Genera los efectos de sonido de la app en assets/sounds/.

Los sonidos se sintetizan aquí (tonos con armónicos y envolvente), así que
son propios del proyecto: no hay archivos de terceros ni licencias que citar.

Uso (solo biblioteca estándar de Python):

    python tool/generar_sonidos.py
"""

import math
import struct
import wave
from pathlib import Path

RATE = 44100
DESTINO = Path(__file__).resolve().parent.parent / "assets" / "sounds"


def nota(freq, dur, volumen=0.5, armonicos=((1, 1.0),), caida=6.0, ataque=0.004,
         freq_final=None):
    """Una nota: suma de armónicos con ataque corto y caída exponencial."""
    muestras = []
    total = int(RATE * dur)
    fase = 0.0
    for i in range(total):
        t = i / RATE
        avance = i / max(total - 1, 1)
        actual = freq if freq_final is None else freq + (freq_final - freq) * avance
        fase += 2 * math.pi * actual / RATE
        onda = sum(peso * math.sin(fase * n) for n, peso in armonicos)
        onda /= sum(peso for _, peso in armonicos)
        envolvente = min(t / ataque, 1.0) * math.exp(-caida * t)
        # Cierre suave para que el final no haga «clic».
        envolvente *= min((total - i) / (RATE * 0.01), 1.0)
        muestras.append(volumen * envolvente * onda)
    return muestras


def mezclar(pistas):
    """Suma pistas que empiezan en distintos momentos: [(inicio_s, muestras)]."""
    largo = max(int(inicio * RATE) + len(m) for inicio, m in pistas)
    salida = [0.0] * largo
    for inicio, muestras in pistas:
        desde = int(inicio * RATE)
        for i, valor in enumerate(muestras):
            salida[desde + i] += valor
    return salida


def guardar(nombre, muestras):
    pico = max(abs(v) for v in muestras)
    escala = min(1.0, 0.89 / pico) if pico else 1.0
    DESTINO.mkdir(parents=True, exist_ok=True)
    with wave.open(str(DESTINO / f"{nombre}.wav"), "wb") as archivo:
        archivo.setnchannels(1)
        archivo.setsampwidth(2)
        archivo.setframerate(RATE)
        archivo.writeframes(
            b"".join(struct.pack("<h", int(v * escala * 32767)) for v in muestras)
        )
    print(f"{nombre}.wav  {len(muestras) / RATE:.2f} s")


CAMPANA = ((1, 1.0), (2, 0.45), (3, 0.18), (4.2, 0.08))
SUAVE = ((1, 1.0), (2, 0.20))

# Toque: burbuja grave y blanda («blup»), que sube un poco. Se queda por
# debajo de 700 Hz: es el sonido que más se repite y los agudos cansan.
guardar("tap", nota(240, 0.13, volumen=0.75, armonicos=((1, 1.0), (2, 0.10)),
                    caida=24, ataque=0.010, freq_final=560))

# Acierto: dos campanitas que suben (mi5 → si5 → mi6).
guardar("success", mezclar([
    (0.00, nota(659.25, 0.30, armonicos=CAMPANA, caida=9)),
    (0.10, nota(987.77, 0.34, armonicos=CAMPANA, caida=8)),
    (0.20, nota(1318.51, 0.45, volumen=0.42, armonicos=CAMPANA, caida=7)),
]))

# Fallo: dos notas graves y suaves que bajan. Avisa sin sonar a castigo.
guardar("oops", mezclar([
    (0.00, nota(392.00, 0.20, volumen=0.42, armonicos=SUAVE, caida=9, ataque=0.012)),
    (0.15, nota(311.13, 0.32, volumen=0.42, armonicos=SUAVE, caida=8, ataque=0.012)),
]))

# Premio: arpegio de do mayor y acorde final.
guardar("win", mezclar([
    (0.00, nota(523.25, 0.28, armonicos=CAMPANA, caida=7)),
    (0.12, nota(659.25, 0.28, armonicos=CAMPANA, caida=7)),
    (0.24, nota(783.99, 0.28, armonicos=CAMPANA, caida=7)),
    (0.36, nota(1046.50, 0.90, armonicos=CAMPANA, caida=3.2)),
    (0.36, nota(659.25, 0.90, volumen=0.30, armonicos=CAMPANA, caida=3.2)),
    (0.36, nota(783.99, 0.90, volumen=0.30, armonicos=CAMPANA, caida=3.2)),
    (0.62, nota(1567.98, 0.60, volumen=0.22, armonicos=CAMPANA, caida=5)),
]))
