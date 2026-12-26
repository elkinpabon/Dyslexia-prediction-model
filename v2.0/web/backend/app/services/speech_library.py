"""Frases fijas de Lumi ya grabadas y revisadas.

Las letras, las palabras de dictado y las instrucciones suenan igual para todos
los niños, sin espera y sin gastar créditos. Se crean con
``scripts/generar_voces.py``.
"""

import json
import logging
from pathlib import Path

logger = logging.getLogger(__name__)
LIBRARY_DIR = Path(__file__).resolve().parent.parent / 'voice_library'


class SpeechLibrary:
    def __init__(self, voice_id, directory=LIBRARY_DIR):
        self._directory = Path(directory)
        self._files = {}
        try:
            index = json.loads((self._directory / 'index.json').read_text(encoding='utf-8'))
        except (OSError, ValueError):
            logger.warning('Biblioteca de voz no disponible; las frases se generarán al pedirlas.')
            return
        # Con otra voz configurada, mezclar dos voces sería peor que esperar.
        if index.get('voice_id') == voice_id:
            self._files = index.get('phrases', {})

    @staticmethod
    def key(text):
        return ' '.join(text.split()).lower()

    def find(self, text):
        name = self._files.get(self.key(text))
        if name is None:
            return None
        try:
            return (self._directory / name).read_bytes()
        except OSError:
            logger.warning('Falta un audio de la biblioteca de voz: %s', name)
            return None
