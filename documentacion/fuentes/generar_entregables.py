"""Genera los doce documentos (DOCX) y las dos matrices (XLSX) de DyslexiaApp.

El contenido sale de especificacion.py (requisitos, historias y casos de uso), de datos.py
(esquema de la base de datos) y de los módulos documentos_*.py. Los diagramas deben existir
antes: casos_uso.py dibuja los de casos de uso y render_diagramas.ps1 convierte las fuentes Mermaid.

uso: python generar_entregables.py [código ...]
     Sin argumentos genera todo. Con códigos (por ejemplo, ERS-01 PRU-01) genera solo esos documentos.
"""

import sys

import documentos_construccion as construccion
import documentos_diseno as diseno
import documentos_requisitos as requisitos
import matrices

DOCUMENTOS = {
    'IND-01': construccion.indice,
    'ERS-01': requisitos.requisitos,
    'HU-01': requisitos.historias,
    'CU-01': requisitos.casos_uso,
    'DAS-01': diseno.arquitectura,
    'BDD-01': diseno.datos,
    'UML-01': diseno.modelos,
    'IMP-01': construccion.implementacion,
    'INT-01': construccion.integracion,
    'PRU-01': construccion.pruebas,
    'DEP-01': construccion.despliegue,
    'MTD-01': construccion.memoria,
}


def main(codigos):
    desconocidos = [c for c in codigos if c not in DOCUMENTOS]
    if desconocidos:
        raise SystemExit(f"Códigos desconocidos: {', '.join(desconocidos)}. Válidos: {', '.join(DOCUMENTOS)}.")
    for codigo in codigos or DOCUMENTOS:
        DOCUMENTOS[codigo]()
        print(f'{codigo}: generado')
    if not codigos:
        matrices.trazabilidad()
        campos = matrices.diccionario()
        print(f'Matrices: trazabilidad y diccionario de datos ({campos} campos)')


if __name__ == '__main__':
    main(sys.argv[1:])
