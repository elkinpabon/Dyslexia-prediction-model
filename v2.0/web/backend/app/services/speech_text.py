"""Prepara lo que dice Lumi: siempre español y con su manera de hablar."""

import re

# Una letra suelta («b», «w») no indica ningún idioma y el proveedor la leía en
# inglés. Se envía siempre su nombre en español.
LETTER_NAMES = {
    'a': 'a', 'b': 'be', 'c': 'ce', 'd': 'de', 'e': 'e', 'f': 'efe', 'g': 'ge',
    'h': 'hache', 'i': 'i', 'j': 'jota', 'k': 'ka', 'l': 'ele', 'm': 'eme',
    'n': 'ene', 'ñ': 'eñe', 'o': 'o', 'p': 'pe', 'q': 'cu', 'r': 'erre',
    's': 'ese', 't': 'te', 'u': 'u', 'v': 'uve', 'w': 'doble ve', 'x': 'equis',
    'y': 'i griega', 'z': 'zeta',
}
_NAMES = {**{name: name for name in LETTER_NAMES.values()}, 'ku': 'cu', 've': 'uve', 'ye': 'i griega'}

# Receta aprobada: muestra «25 Marlene - muy animada».
SIMILARITY = 0.7
NARRATION_STYLE = '[excited, playful, enthusiastic cartoon hostess] '
STIMULUS_STYLE = '[clear, warm] '
SLOW_STIMULUS_STYLE = '[clear, warm, slow] '


def spoken_text(text):
    """Texto que se pronuncia: letras por su nombre y sin mayúsculas de énfasis."""
    text = ' '.join(text.split())
    lowered = text.lower()
    if lowered in LETTER_NAMES:
        return LETTER_NAMES[lowered]
    if lowered in _NAMES:
        return _NAMES[lowered]
    # «la letra b», «las letras q»; pero no «las letras y los números»: a, e, o,
    # u e y solo son letras si ahí termina la frase.
    text = re.sub(r'\b(letras?) ([b-df-hj-np-tv-xzñ](?!\w)|[aeiouy](?=\s*(?:[.,;:!?]|$)))',
                  lambda match: f'{match[1]} {LETTER_NAMES[match[2].lower()]}',
                  text, flags=re.IGNORECASE)
    # El modelo grita las palabras escritas en mayúsculas.
    return re.sub(r'\b[A-ZÁÉÍÓÚÑ]{2,}\b', lambda match: match[0].lower(), text)


def is_stimulus(spoken):
    """Letra o palabra de dictado: va sola y debe oírse nítida, sin actuar."""
    return len(spoken.split()) <= 2 and not re.search(r'[¡!¿?.]', spoken)


def performance(text, speed=0.9):
    """Devuelve (texto con indicación de estilo, estabilidad) para Eleven v3/v4."""
    spoken = spoken_text(text)
    if is_stimulus(spoken):
        style = SLOW_STIMULUS_STYLE if speed < 0.8 else STIMULUS_STYLE
        return f'{style}{spoken[0].upper()}{spoken[1:]}.', 0.5
    return NARRATION_STYLE + spoken, 0.3
