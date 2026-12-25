"""Dibuja el flujo de seleccion de la revision y el flujo de la actividad de dictado.

uso: python figuras_rsl.py CARPETA_RSL CARPETA_FIG
"""
import json
import os
import sys
import textwrap

import matplotlib

matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import FancyArrowPatch, FancyBboxPatch  # noqa: E402

C = json.load(open(os.path.join(sys.argv[1], 'conteos.json'), encoding='utf-8'))
out = sys.argv[2]
plt.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 9, 'savefig.bbox': 'tight'})
GRIS, AZUL = '#555555', '#1f4e79'
CL, CA, CR, CV, CG = '#eef3f8', '#dce8f4', '#f8e3e0', '#e3f1e4', '#f2f2f2'


def lienzo(w, h):
    fig, ax = plt.subplots(figsize=(w, h))
    ax.set_xlim(0, 100); ax.set_ylim(0, 100); ax.axis('off')
    return fig, ax


def caja(ax, x, y, w, h, texto, fc=CL, ec=AZUL, fs=8, ancho=None, negrita=False, alin='center'):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle='round,pad=0.2,rounding_size=1.2', fc=fc, ec=ec, lw=1.0))
    if ancho:
        texto = '\n'.join('\n'.join(textwrap.wrap(t, ancho)) for t in texto.split('\n'))
    if alin == 'left':
        ax.text(x + 1.5, y + h / 2, texto, ha='left', va='center', fontsize=fs, linespacing=1.3)
    else:
        ax.text(x + w / 2, y + h / 2, texto, ha='center', va='center', fontsize=fs, weight='bold' if negrita else 'normal', linespacing=1.3)


def flecha(ax, p, q, texto=None, fs=7, dy=1.5):
    ax.add_patch(FancyArrowPatch(p, q, arrowstyle='-|>', mutation_scale=10, color=GRIS, lw=1.0, shrinkA=1, shrinkB=1))
    if texto:
        ax.text((p[0] + q[0]) / 2, (p[1] + q[1]) / 2 + dy, texto, ha='center', va='bottom', fontsize=fs, color=GRIS,
                bbox=dict(fc='white', ec='none', pad=0.6))


def guardar(n):
    plt.savefig(os.path.join(out, n + '.png'), dpi=220)
    plt.close()
    print(n)


# ------------------------------------------------------------ flujo de seleccion (PRISMA 2020)
f = C['por_fuente']
e = C['excluidos']
fam = C['familias']
fig, ax = lienzo(7.6, 4.3)
for y, t in ((82, 'Identificación'), (50, 'Cribado'), (9, 'Inclusión')):
    ax.text(1.5, y, t, rotation=90, ha='center', va='center', fontsize=8, weight='bold', color=AZUL)
caja(ax, 6, 74, 40, 18, 'Registros identificados (n = %d)\nPubMed: %d\nOpenAlex: %d\nERIC: %d' % (C['identificados'], f['PubMed'], f['OpenAlex'], f['ERIC']), fc=CA)
caja(ax, 56, 77, 42, 12, 'Registros duplicados retirados\n(n = %d)' % C['duplicados'], fc=CG)
flecha(ax, (46, 83), (56, 83))
caja(ax, 6, 44, 40, 12, 'Registros cribados por título\ny resumen (n = %d)' % C['cribados'], fc=CA)
flecha(ax, (26, 74), (26, 56))
motivos = ['No es un estudio primario: %d' % e['E1'], 'Sin revisión por pares: %d' % e['E2'], 'Otro idioma: %d' % e['E3'],
           'No detecta dislexia: %d' % e['E4'], 'Equipo especializado o evaluador: %d' % e['E5'], 'Sin resumen o sin métrica: %d' % e['E6']]
caja(ax, 56, 28, 42, 42, 'Registros excluidos (n = %d)\n' % C['total_excluidos'] + '\n'.join(motivos), fc=CR, alin='left', fs=7.8)
flecha(ax, (46, 50), (56, 50))
caja(ax, 6, 2, 40, 16, 'Estudios incluidos en la síntesis\n(n = %d)' % C['incluidos'], fc=CV, negrita=True)
flecha(ax, (26, 44), (26, 18))
caja(ax, 56, 2, 42, 16, 'Juegos, pruebas y aplicaciones: %d\nMuestras de escritura: %d\nVoz: %d      Varias fuentes: %d'
     % (fam['juego'], fam['escritura'], fam['voz'], fam['varias']), fc=CV, fs=7.8)
flecha(ax, (46, 10), (56, 10))
guardar('prisma')

# ------------------------------------------------------------ flujo de la actividad de dictado
fig, ax = lienzo(8.4, 3.3)
ax.text(1, 95, 'Voz de las instrucciones y de los estímulos', fontsize=8.2, weight='bold', color=AZUL, va='center')
fila1 = [('Texto de la\ninstrucción o de la\npalabra dictada', CG), ('Servicio web:\nvalida el texto y\nconsulta la caché', CA),
         ('ElevenLabs:\nmodelo neuronal\nmultilingüe (v2)', CR), ('Audio PCM a 24 kHz,\nnormalizado y\nconvertido a WAV', CA),
         ('Reproducción en\nla aplicación', CG)]
w, h, y1 = 17.2, 24, 62
for i, (t, col) in enumerate(fila1):
    x = 1 + i * 20.4
    caja(ax, x, y1, w, h, t, fc=col, fs=6.9)
    if i:
        flecha(ax, (x - 3.2, y1 + h / 2), (x, y1 + h / 2))
ax.text(1, 48, 'Escritura del niño en el dictado', fontsize=8.2, weight='bold', color=AZUL, va='center')
fila2 = [('El niño escucha\nla palabra', CG), ('Teclado con las\nletras de la palabra\ny sus confundibles', CA),
         ('Palabra escrita\n(cadena de texto)', CG), ('Distancia de edición\nde Levenshtein con\nla palabra dictada', CV),
         ('Similitud de 0 a 1,\naciertos, fallos y\ncorrección en pantalla', CV)]
y2 = 14
for i, (t, col) in enumerate(fila2):
    x = 1 + i * 20.4
    caja(ax, x, y2, w, h, t, fc=col, fs=6.9)
    if i:
        flecha(ax, (x - 3.2, y2 + h / 2), (x, y2 + h / 2))
ax.add_patch(FancyArrowPatch((91.2, y1), (9.6, y2 + h), arrowstyle='-|>', mutation_scale=10, color=GRIS, lw=1.0, linestyle='--',
                             connectionstyle='arc3,rad=0.0', shrinkA=2, shrinkB=2))
ax.text(50, 3, 'La similitud es 1 − d / L, donde d es la distancia de edición y L la longitud de la cadena más larga. La ronda se supera con 0,7 o más.',
        ha='center', va='center', fontsize=7, color=GRIS)
guardar('flujo_dictado')
