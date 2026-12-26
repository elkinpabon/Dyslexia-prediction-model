"""Carpetas y nombres de archivo de los entregables."""

from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
DOCUMENTACION = RAIZ / 'documentacion'
DOCUMENTOS = DOCUMENTACION / 'documentos'
MANUAL = DOCUMENTACION / 'manual de usuario'
DIAGRAMAS = DOCUMENTACION / 'diagramas'
CAPTURAS = DOCUMENTACION / 'capturas'
MATRICES = DOCUMENTACION / 'matrices'
ESQUEMA_SQL = RAIZ / 'v2.0' / 'web' / 'backend' / 'migraciones' / 'esquema_escolar.sql'

# Nombre de la carpeta y del archivo de cada documento, por código.
NOMBRE_DOCUMENTO = {
    'IND-01': '00 Índice y control documental',
    'ERS-01': '01 Especificación de requisitos de software',
    'HU-01': '02 Historias de usuario',
    'CU-01': '03 Especificación de casos de uso',
    'DAS-01': '04 Descripción de la arquitectura',
    'BDD-01': '05 Diseño de datos',
    'UML-01': '06 Modelos UML',
    'IMP-01': '07 Implementación',
    'INT-01': '08 Integración',
    'PRU-01': '09 Plan y resultados de pruebas',
    'DEP-01': '10 Despliegue y operación',
    'MTD-01': '11 Memoria técnica',
    'MAN-01': 'Manual de usuario',
}

CASOS_DE_USO = '01 Casos de uso'
ARQUITECTURA = '02 Arquitectura'
CLASES = '03 Clases'
SECUENCIA = '04 Secuencia'
ACTIVIDAD = '05 Actividad'
ESTADOS = '06 Estados'
ENTIDAD_RELACION = '07 Entidad-relación'

TRAZABILIDAD = 'Matriz de trazabilidad de requisitos.xlsx'
DICCIONARIO = 'Diccionario de datos.xlsx'


def documento(codigo):
    """Ruta del DOCX de un documento."""
    nombre = NOMBRE_DOCUMENTO[codigo]
    carpeta = MANUAL if codigo == 'MAN-01' else DOCUMENTOS / nombre
    return carpeta / f'{nombre}.docx'


def diagrama(carpeta, nombre):
    """Ruta del PNG de un diagrama."""
    return DIAGRAMAS / carpeta / f'{nombre}.png'


def captura(parte, nombre):
    """Ruta de una captura de la aplicación (`app`) o del panel web (`panel`)."""
    return CAPTURAS / parte / f'{nombre}.png'


def nombre_caso_de_uso(caso=None):
    """Nombre del archivo del diagrama de un caso de uso; sin argumento, el del diagrama general."""
    return f"{caso['id']} {caso['nombre']}" if caso else 'CU-00 Diagrama general'
