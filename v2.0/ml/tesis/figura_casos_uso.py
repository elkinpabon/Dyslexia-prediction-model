"""Diagrama general de casos de uso en formato apaisado. uso: python figura_casos_uso.py CARPETA_FIG

Resume «documentacion/diagramas/01 Casos de uso/CU-00 Diagrama general» del repositorio: los 13 casos de uso y sus actores.
El lienzo mide lo mismo que la figura en el documento (13 cm), de modo que el tamaño de letra es el real.
"""
import os
import sys

import matplotlib

matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import Ellipse, Polygon, Rectangle  # noqa: E402

out = sys.argv[1]
ANCHO_CM, ALTO_CM = 13.0, 6.3
plt.rcParams.update({'font.family': 'DejaVu Sans', 'savefig.bbox': 'tight', 'savefig.pad_inches': 0.02})
GRIS, BORDE, FONDO = '#444444', '#4b4b4b', '#f3f3f3'
fig, ax = plt.subplots(figsize=(ANCHO_CM / 2.54, ALTO_CM / 2.54))
fig.subplots_adjust(0, 0, 1, 1)
ax.set_xlim(0, ANCHO_CM)
ax.set_ylim(0, ALTO_CM)
ax.axis('off')
FS = 6.2
W, H = 2.78, 0.70  # elipse, en cm


def actor(x, y, nombre):
    """Monigote con la cintura en (x, y). Devuelve los puntos de enlace derecho e izquierdo."""
    ax.add_patch(Ellipse((x, y + 0.52), 0.24, 0.24, fc='white', ec=BORDE, lw=0.9))
    ax.plot([x, x], [y + 0.40, y], color=BORDE, lw=0.9)
    ax.plot([x - 0.22, x + 0.22], [y + 0.27, y + 0.27], color=BORDE, lw=0.9)
    ax.plot([x, x - 0.18], [y, y - 0.30], color=BORDE, lw=0.9)
    ax.plot([x, x + 0.18], [y, y - 0.30], color=BORDE, lw=0.9)
    ax.text(x, y - 0.40, nombre, ha='center', va='top', fontsize=FS, linespacing=1.1)
    return (x + 0.34, y + 0.27), (x - 0.34, y + 0.27)


def caso(x, y, texto):
    ax.add_patch(Ellipse((x, y), W, H, fc=FONDO, ec=BORDE, lw=0.9, zorder=2))
    ax.text(x, y, texto, ha='center', va='center', fontsize=FS, linespacing=1.05, zorder=3)
    return x, y


def enlace(punto, c, lado):
    ax.plot([punto[0], c[0] + lado * W / 2], [punto[1], c[1]], color=GRIS, lw=0.75, zorder=1)


ax.add_patch(Rectangle((1.75, 0.55), 9.5, 5.7, fc='white', ec=BORDE, lw=1.0, zorder=0))
ax.text(6.5, 6.0, 'DyslexiaApp', ha='center', va='center', fontsize=FS + 0.5, fontweight='bold')

XI, XC, XD = 3.32, 6.5, 9.68
ys = [5.42, 4.62, 3.82, 3.02, 2.22, 1.42]
izquierda = [caso(XI, y, t) for y, t in zip(ys, [
    'CU-01 Registrar y\nadministrar la cuenta', 'CU-02 Iniciar y\ncerrar sesión', 'CU-03 Recuperar\nla contraseña',
    'CU-04 Gestionar\nperfiles de niños', 'CU-07 Reanudar\nuna actividad', 'CU-13 Consultar\nresultados e historial'])]
centro = [caso(XC, 4.22, 'CU-05 Realizar\nel cribado'), caso(XC, 2.62, 'CU-06 Practicar\ncon juegos')]
cu10 = caso(XD, 5.42, 'CU-10 Acceder\ncon un código')
cu11 = caso(XD, 4.62, 'CU-11 Sincronizar\nel avance')
cu12 = caso(XD, 3.82, 'CU-12 Entregar la\nactividad asignada')
cu08 = caso(XD, 2.02, 'CU-08 Administrar\naulas')
cu09 = caso(XD, 1.24, 'CU-09 Asignar\nuna actividad')

adulto_der, _ = actor(0.8, 3.5, 'Adulto\nresponsable')
_, estudiante_izq = actor(12.2, 4.05, 'Estudiante')
_, docente_izq = actor(12.2, 1.75, 'Docente')

for c in izquierda:
    enlace(adulto_der, c, -1)
for c in centro:
    ax.plot([adulto_der[0], 1.86, c[0] - W / 2], [adulto_der[1], c[1], c[1]], color=GRIS, lw=0.75, zorder=1)
    ax.plot([c[0] + W / 2, 11.15, estudiante_izq[0]], [c[1], c[1], estudiante_izq[1]], color=GRIS, lw=0.75, zorder=1)
for c in (cu10, cu11, cu12):
    enlace(estudiante_izq, c, 1)
for c in (cu11, cu12, cu08, cu09):
    enlace(docente_izq, c, 1)

# generalización: el docente es un adulto responsable con el modo docente activado
ruta_x = [12.2, 12.2, 0.8, 0.8]
ruta_y = [1.03, 0.25, 0.25, 2.42]
ax.plot(ruta_x, ruta_y, color=GRIS, lw=0.8, zorder=1)
ax.add_patch(Polygon([(0.8, 2.64), (0.69, 2.42), (0.91, 2.42)], closed=True, fc='white', ec=GRIS, lw=0.8, zorder=2))
ax.text(6.5, 0.25, 'el docente es un adulto responsable con el modo docente activado', ha='center', va='center',
        fontsize=FS - 0.7, style='italic', bbox={'fc': 'white', 'ec': 'none', 'pad': 1.2})
plt.savefig(os.path.join(out, 'casos_uso.png'), dpi=300)
print('casos_uso')
