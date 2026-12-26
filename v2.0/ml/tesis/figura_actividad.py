"""Diagrama de actividad del cribado en formato apaisado. uso: python figura_actividad.py CARPETA_FIG

Reproduce el flujo de «documentacion/diagramas/05 Actividad/Actividad del cribado» del repositorio.
El lienzo mide lo mismo que la figura en el documento (15,4 cm), de modo que el tamaño de letra es el real.
"""
import os
import sys

import matplotlib

matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import FancyArrowPatch, FancyBboxPatch, Polygon  # noqa: E402

out = sys.argv[1]
plt.rcParams.update({'font.family': 'DejaVu Sans', 'savefig.bbox': 'tight', 'savefig.pad_inches': 0.02})
GRIS, BORDE, FONDO, FONDO2 = '#444444', '#4b4b4b', '#f3f3f3', '#e5e5e5'
fig, ax = plt.subplots(figsize=(15.4 / 2.54, 7.5 / 2.54))
fig.subplots_adjust(0, 0, 1, 1)
ax.set_xlim(0, 100)
ax.set_ylim(0, 100)
ax.axis('off')
FS = 6.5


def caja(x, y, w, h, t, redonda=False):
    estilo = 'round,pad=0.2,rounding_size=%s' % (2.6 if redonda else 0.6)
    ax.add_patch(FancyBboxPatch((x - w / 2, y - h / 2), w, h, boxstyle=estilo, fc=FONDO2 if redonda else FONDO, ec=BORDE, lw=0.9))
    ax.text(x, y, t, ha='center', va='center', fontsize=FS, linespacing=1.15)


def rombo(x, y, w, h, t):
    ax.add_patch(Polygon([(x - w / 2, y), (x, y + h / 2), (x + w / 2, y), (x, y - h / 2)], closed=True, fc=FONDO, ec=BORDE, lw=0.9))
    ax.text(x, y, t, ha='center', va='center', fontsize=FS, linespacing=1.1)


def linea(pts, rotulo=None, pos=None):
    for a, b in zip(pts[:-2], pts[1:-1]):
        ax.plot([a[0], b[0]], [a[1], b[1]], color=GRIS, lw=0.9, solid_capstyle='round')
    ax.add_patch(FancyArrowPatch(pts[-2], pts[-1], arrowstyle='-|>', mutation_scale=7, color=GRIS, lw=0.9, shrinkA=0, shrinkB=0))
    if rotulo:
        ax.text(pos[0], pos[1], rotulo, ha='center', va='center', fontsize=FS - 0.4, color='#000000', bbox=dict(fc='white', ec='none', pad=0.6))


y1, y2, y3 = 84, 48, 13
# fila 1
caja(5.5, y1, 8, 10, 'Inicio', redonda=True)
caja(24, y1, 21, 17, 'Seleccionar perfil y\nverificar autorización\ny conexión')
rombo(47, y1, 18, 26, '¿Existe\navance?')
caja(69, 93, 18, 10, 'Continuar')
caja(69, 75, 18, 10, 'Confirmar inicio')
linea([(9.9, y1), (13.2, y1)])
linea([(34.8, y1), (38, y1)])
linea([(47, 97), (47, 98.5), (56, 98.5), (56, 93), (59.8, 93)], 'Sí', (53.5, 98.5))
linea([(47, 71), (47, 69.5), (56, 69.5), (56, 75), (59.8, 75)], 'No', (53.5, 69.5))
# fila 2
rombo(14, y2, 19, 26, '¿Quedan\ntareas?')
caja(38.5, y2, 22, 17, 'Presentar tarea,\nregistrar respuesta y\nguardar progreso')
rombo(63, y2, 19, 26, '¿Sale de la\nactividad?')
caja(83, y2, 14, 12, 'Conservar\navance')
caja(96, 30, 6.5, 10, 'Fin', redonda=True)
linea([(78.2, 93), (89, 93), (89, 64.5), (14, 64.5), (14, 61.2)])
linea([(78.2, 75), (89, 75)])
linea([(23.5, y2), (27.3, y2)], 'Sí', (25.2, y2 + 5))
linea([(49.7, y2), (53.5, y2)])
linea([(72.5, y2), (75.8, y2)], 'Sí', (74, y2 + 5))
linea([(90.2, y2), (96, y2), (96, 35.2)])
linea([(63, 35), (63, 30.5), (20, 30.5), (20, 43.0)], 'No', (56, 30.5))
# fila 3
caja(23, y3, 23, 15, 'Guardar la evaluación\npendiente en el\ndispositivo')
rombo(48.5, y3, 19, 24, '¿Servicio\ndisponible?')
caja(74, 20.5, 24, 15, 'Solicitar predicción y\nmostrar el resultado\norientativo')
caja(74, 5.5, 24, 9, 'Mantener pendiente\npara reintento')
linea([(8, 43.0), (8, y3), (11.3, y3)], 'No', (8, 27))
linea([(34.7, y3), (39, y3)])
linea([(48.5, 25), (48.5, 26.5), (57, 26.5), (57, 20.5), (61.8, 20.5)], 'Sí', (54.5, 26.5))
linea([(48.5, 1), (48.5, -0.5), (57, -0.5), (57, 5.5), (61.8, 5.5)], 'No', (54.5, -0.5))
linea([(86.2, 20.5), (96, 20.5), (96, 24.8)])
ax.plot([86.2, 96, 96], [5.5, 5.5, 20.5], color=GRIS, lw=0.9)
ax.set_ylim(-3, 101)
plt.savefig(os.path.join(out, 'actividad_cribado.png'), dpi=300)
print('actividad_cribado')
