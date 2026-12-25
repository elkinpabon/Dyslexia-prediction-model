"""Aplica las decisiones de cribado a los registros unicos y escribe decisiones.csv y conteos.json.

uso: python decidir.py CARPETA
La decision de cada registro se tomo leyendo su titulo y su resumen. Los motivos se aplican en este orden y cada
registro excluido recibe el primero que le corresponde.
"""
import csv
import json
import os
import sys

d = sys.argv[1]
U = json.load(open(os.path.join(d, 'unicos.json'), encoding='utf-8'))
J = json.load(open(os.path.join(d, 'registros.json'), encoding='utf-8'))

MOTIVOS = {
    'E1': 'No es un estudio primario (revisión, ensayo, libro, tesis o actas)',
    'E2': 'Sin revisión por pares (prepublicación o depósito en repositorio)',
    'E3': 'Texto en un idioma distinto del inglés o el español',
    'E4': 'No construye un modelo para detectar dislexia',
    'E5': 'Requiere equipo especializado o pruebas aplicadas por un evaluador',
    'E6': 'Sin resumen recuperable o sin métrica de desempeño del modelo',
}
INCLUIDOS = {
    'juego': [3, 4, 27, 37, 45, 47, 51, 70, 75, 84, 92, 110],
    'escritura': [2, 21, 36, 40, 54, 69, 81, 108, 116, 124, 153, 157],
    'voz': [83],
    'varias': [100],
}
EXCLUIDOS = {
    'E1': [6, 9, 11, 13, 16, 19, 22, 31, 33, 34, 38, 46, 49, 53, 56, 58, 63, 68, 71, 73, 77, 78, 80, 85, 101, 103, 106, 107, 112, 114,
           117, 118, 121, 128, 132, 134, 137, 140, 141, 143, 144, 146, 148, 150, 158, 159, 160, 163, 165, 167],
    'E2': [39, 42, 48, 57, 64, 66, 72, 76, 86, 89, 95, 97, 98, 99, 109, 113, 120, 123, 126, 129, 147, 149, 152, 162],
    'E3': [96, 136],
    'E4': [5, 30, 55, 102, 104, 135, 138, 151, 161, 164, 168],
    'E5': [1, 7, 8, 10, 14, 15, 17, 18, 20, 23, 24, 25, 26, 28, 32, 41, 43, 50, 52, 59, 60, 61, 62, 82, 87, 90, 93, 105, 111, 115, 119,
           122, 130, 133, 156, 166],
    'E6': [12, 29, 35, 44, 65, 67, 74, 79, 88, 91, 94, 125, 127, 131, 139, 142, 145, 154, 155],
}
dec = {}
for fam, ns in INCLUIDOS.items():
    for n in ns:
        assert n not in dec, n
        dec[n] = ('Incluido', fam)
for cod, ns in EXCLUIDOS.items():
    for n in ns:
        assert n not in dec, n
        dec[n] = ('Excluido', cod)
faltan = [r['n'] for r in U if r['n'] not in dec]
assert not faltan and len(dec) == len(U), (faltan, len(dec), len(U))

with open(os.path.join(d, 'decisiones.csv'), 'w', encoding='utf-8-sig', newline='') as f:
    w = csv.writer(f)
    w.writerow(['n', 'fuente', 'otras_fuentes', 'anio', 'titulo', 'revista', 'doi', 'decision', 'motivo_o_familia', 'descripcion'])
    for r in U:
        a, b = dec[r['n']]
        w.writerow([r['n'], r['fuente'], ';'.join(r.get('tambien', [])), r['anio'], r['titulo'], r['revista'], r['doi'] or '', a, b,
                    MOTIVOS.get(b, 'Datos de ' + b)])

por_fuente = {}
for r in J['registros']:
    por_fuente[r['fuente']] = por_fuente.get(r['fuente'], 0) + 1
anios = {}
for r in U:
    if dec[r['n']][0] == 'Incluido':
        anios[r['anio']] = anios.get(r['anio'], 0) + 1
C = dict(fecha=J['fecha'], consultas=J['consultas'], identificados=len(J['registros']), por_fuente=por_fuente,
         duplicados=len(J['registros']) - len(U), cribados=len(U), excluidos={k: len(v) for k, v in EXCLUIDOS.items()},
         total_excluidos=sum(len(v) for v in EXCLUIDOS.values()), incluidos=sum(len(v) for v in INCLUIDOS.values()),
         familias={k: len(v) for k, v in INCLUIDOS.items()}, por_anio_registro=dict(sorted(anios.items())), motivos=MOTIVOS)
json.dump(C, open(os.path.join(d, 'conteos.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(json.dumps({k: v for k, v in C.items() if k not in ('consultas', 'motivos')}, ensure_ascii=False))
for k, q in J['consultas'].items():
    print(k, '::', q)
