"""Diagrama de casos de uso en formato apaisado. uso: python figura_casos_uso.py CARPETA_FIG

Reproduce las relaciones de documentacion/diagramas/03_casos_uso del repositorio.
El lienzo mide lo mismo que la figura en el documento (13 cm), de modo que el tamaño de letra es el real.
"""
import os
import sys

import matplotlib

matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import Ellipse, FancyArrowPatch, Rectangle  # noqa: E402

out = sys.argv[1]
ANCHO_CM, ALTO_CM = 13.0, 6.1
plt.rcParams.update({'font.family': 'DejaVu Sans', 'savefig.bbox': 'tight', 'savefig.pad_inches': 0.02})
GRIS, BORDE, FONDO = '#444444', '#4b4b4b', '#f3f3f3'
fig, ax = plt.subplots(figsize=(ANCHO_CM / 2.54, ALTO_CM / 2.54))
fig.subplots_adjust(0, 0, 1, 1)
ax.set_xlim(0, 100)
ax.set_ylim(0, 100)
ax.axis('off')
FS = 6.8
SX, SY = ANCHO_CM / 100.0, ALTO_CM / 100.0  # cm por unidad


def actor(x, y, nombre):
    """y es la altura de la cintura; las medidas se dan en cm y se pasan a unidades de cada eje."""
    def dx(cm): return cm / SX
    def dy(cm): return cm / SY
    ax.add_patch(Ellipse((x, y + dy(0.52)), dx(0.24), dy(0.24), fc='white', ec=BORDE, lw=0.9))
    ax.plot([x, x], [y + dy(0.40), y], color=BORDE, lw=0.9)
    ax.plot([x - dx(0.22), x + dx(0.22)], [y + dy(0.27), y + dy(0.27)], color=BORDE, lw=0.9)
    ax.plot([x, x - dx(0.18)], [y, y - dy(0.30)], color=BORDE, lw=0.9)
    ax.plot([x, x + dx(0.18)], [y, y - dy(0.30)], color=BORDE, lw=0.9)
    ax.text(x, y - dy(0.40), nombre, ha='center', va='top', fontsize=FS, linespacing=1.1)
    return x + dx(0.34), y + dy(0.27), x - dx(0.34)


def caso(x, y, t, w, h):
    ax.add_patch(Ellipse((x, y), w, h, fc=FONDO, ec=BORDE, lw=0.9))
    ax.text(x, y, t, ha='center', va='center', fontsize=FS, linespacing=1.1)
    return x, y, w, h


ax.add_patch(Rectangle((20, 1.5), 60, 97, fc='white', ec=BORDE, lw=1.0))
ax.text(66.5, 91, 'DyslexiaApp', ha='center', va='center', fontsize=FS + 0.4, fontweight='bold')
nombres = ['Registrarse e iniciar sesión', 'Recuperar contraseña', 'Gestionar perfiles', 'Realizar cribado', 'Practicar y reanudar',
           'Consultar resultados', 'Gestionar aulas y asignar']
ys = [91, 77.5, 64, 50.5, 37, 23.5, 9.5]
izq = [caso(37.5, y, n, 31, 10.5) for y, n in zip(ys, nombres)]
c_est = caso(67, 62, 'Acceder por código y\nentregar actividad', 24.5, 17)
c_adm = caso(67, 27, 'Verificar y\npublicar APK', 24.5, 17)
ad = actor(8, 62, 'Adulto\nresponsable')
do = actor(8, 14, 'Docente')
es = actor(92, 60, 'Estudiante')
am = actor(92, 25, 'Administrador')
for c in izq[:6]:
    ax.plot([ad[0], c[0] - c[2] / 2], [ad[1], c[1]], color=GRIS, lw=0.8)
ax.plot([do[0], izq[6][0] - izq[6][2] / 2], [do[1], izq[6][1]], color=GRIS, lw=0.8)
ax.plot([es[2], c_est[0] + c_est[2] / 2], [es[1], c_est[1]], color=GRIS, lw=0.8)
ax.plot([am[2], c_adm[0] + c_adm[2] / 2], [am[1], c_adm[1]], color=GRIS, lw=0.8)
# generalizacion: el docente especializa al adulto responsable
ax.add_patch(FancyArrowPatch((8, 26.5), (8, 42.5), arrowstyle='-|>', mutation_scale=9, fc='white', ec=GRIS, lw=0.9, linestyle=(0, (4, 3))))
ax.text(9.6, 34.5, 'especializa', ha='left', va='center', fontsize=FS - 0.8, style='italic')
plt.savefig(os.path.join(out, 'casos_uso.png'), dpi=300)
print('casos_uso')
