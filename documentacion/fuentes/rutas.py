"""Carpetas del repositorio que usan los generadores."""

from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
DOCUMENTACION = RAIZ / 'documentacion'
DOCUMENTOS = DOCUMENTACION / 'documentos'
DIAGRAMAS = DOCUMENTACION / 'diagramas'
MATRICES = DOCUMENTACION / 'matrices'
ESQUEMA_SQL = RAIZ / 'v2.0' / 'web' / 'backend' / 'migraciones' / 'esquema_escolar.sql'


def diagrama(nombre):
    """Ruta del PNG de un diagrama Mermaid."""
    return DIAGRAMAS / nombre / f'{nombre}.png'
