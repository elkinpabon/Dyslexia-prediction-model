"""Dibuja los diagramas de casos de uso: el general y uno por cada caso.

Los datos salen de especificacion.py. Cada diagrama se guarda en SVG, PDF y PNG
dentro de documentacion/diagramas/01 Casos de uso.

uso: python dibujar-casos-de-uso.py
"""

import textwrap

import matplotlib

matplotlib.use('Agg')
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.patches import Ellipse, FancyArrowPatch, Rectangle  # noqa: E402

from especificacion import ACTORES, CASOS_USO  # noqa: E402
from rutas import CASOS_DE_USO, DIAGRAMAS, nombre_caso_de_uso  # noqa: E402

SALIDA = DIAGRAMAS / CASOS_DE_USO
BORDE, LINEA, FONDO, FONDO_PRINCIPAL = '#333333', '#444444', '#F3F3F3', '#DCDCDC'
FS = 8.0
plt.rcParams.update({'font.family': 'Arial', 'svg.fonttype': 'none', 'pdf.fonttype': 42})


class Lienzo:
    """Lienzo cuyas unidades son centímetros, para que la letra tenga su tamaño real."""

    def __init__(self, ancho, alto):
        self.ancho, self.alto = ancho, alto
        self.fig, self.ax = plt.subplots(figsize=(ancho / 2.54, alto / 2.54))
        self.fig.subplots_adjust(0, 0, 1, 1)
        self.ax.set_xlim(0, ancho)
        self.ax.set_ylim(0, alto)
        self.ax.axis('off')

    def actor(self, x, y, nombre, sistema=False):
        """Monigote con la cintura en (x, y). Devuelve el punto de unión a cada lado."""
        ax = self.ax
        ax.add_patch(Ellipse((x, y + 0.62), 0.30, 0.30, fc='white', ec=BORDE, lw=1.0))
        ax.plot([x, x], [y + 0.47, y], color=BORDE, lw=1.0)
        ax.plot([x - 0.27, x + 0.27], [y + 0.31, y + 0.31], color=BORDE, lw=1.0)
        ax.plot([x, x - 0.22], [y, y - 0.36], color=BORDE, lw=1.0)
        ax.plot([x, x + 0.22], [y, y - 0.36], color=BORDE, lw=1.0)
        etiqueta = '\n'.join(textwrap.wrap(nombre, 14))
        if sistema:
            etiqueta = '«sistema»\n' + etiqueta
        ax.text(x, y - 0.47, etiqueta, ha='center', va='top', fontsize=FS, linespacing=1.15)
        return {'izq': (x - 0.42, y + 0.31), 'der': (x + 0.42, y + 0.31), 'arriba': (x, y + 0.85),
                'abajo': (x, y - 0.47 - 0.36 * (etiqueta.count('\n') + 1))}

    def caso(self, x, y, texto, ancho=4.3, alto=1.25, principal=False, envolver=22):
        texto = '\n'.join(textwrap.wrap(texto, envolver))
        self.ax.add_patch(Ellipse((x, y), ancho, alto, fc=FONDO_PRINCIPAL if principal else FONDO, ec=BORDE,
                                  lw=1.4 if principal else 1.0, zorder=2))
        self.ax.text(x, y, texto, ha='center', va='center', fontsize=FS, linespacing=1.12,
                     fontweight='bold' if principal else 'normal', zorder=3)
        return {'x': x, 'y': y, 'w': ancho, 'h': alto}

    def borde_caso(self, caso, hacia):
        """Punto del contorno de la elipse en dirección al punto dado."""
        dx, dy = hacia[0] - caso['x'], hacia[1] - caso['y']
        a, b = caso['w'] / 2, caso['h'] / 2
        k = ((dx / a) ** 2 + (dy / b) ** 2) ** 0.5 or 1
        return caso['x'] + dx / k, caso['y'] + dy / k

    def asociacion(self, punto, caso, extremo=False):
        """Une un actor con un caso. Con extremo=True la línea llega a la punta de la elipse que mira al actor."""
        if extremo:
            lado = -1 if punto[0] < caso['x'] else 1
            fin = (caso['x'] + lado * caso['w'] / 2, caso['y'])
        else:
            fin = self.borde_caso(caso, punto)
        self.ax.plot([punto[0], fin[0]], [punto[1], fin[1]], color=LINEA, lw=0.9, zorder=1)

    def dependencia(self, origen, destino, estereotipo):
        """Flecha discontinua de la elipse origen a la elipse destino, con su estereotipo."""
        principal, secundario = (origen, destino) if origen['x'] < destino['x'] else (destino, origen)
        punta = (secundario['x'] - secundario['w'] / 2, secundario['y'])
        salida = self.borde_caso(principal, punta)
        p, q = (salida, punta) if origen is principal else (punta, salida)
        self.ax.add_patch(FancyArrowPatch(p, q, arrowstyle='->', mutation_scale=11, color=LINEA, lw=0.9,
                                          linestyle=(0, (4, 3)), shrinkA=0, shrinkB=0, zorder=1))
        self.ax.text(salida[0] + (punta[0] - salida[0]) * 0.58, salida[1] + (punta[1] - salida[1]) * 0.58,
                     f'«{estereotipo}»', ha='center', va='center', fontsize=FS - 1.3, style='italic', zorder=4,
                     bbox={'fc': 'white', 'ec': 'none', 'pad': 0.8})

    def generalizacion(self, hijo, padre):
        self.ax.add_patch(FancyArrowPatch(hijo, padre, arrowstyle='-|>', mutation_scale=13, fc='white', ec=LINEA,
                                          lw=0.9, zorder=1))

    def sistema(self, x, y, ancho, alto, nombre='DyslexiaApp'):
        self.ax.add_patch(Rectangle((x, y), ancho, alto, fc='white', ec=BORDE, lw=1.1, zorder=0))
        self.ax.text(x + ancho / 2, y + alto - 0.38, nombre, ha='center', va='center', fontsize=FS + 1, fontweight='bold')

    def guardar(self, nombre):
        SALIDA.mkdir(parents=True, exist_ok=True)
        for ext, opciones in (('svg', {}), ('pdf', {}), ('png', {'dpi': 300})):
            self.fig.savefig(SALIDA / f'{nombre}.{ext}', **opciones)
        plt.close(self.fig)


def es_sistema(actor):
    return ACTORES[actor]['tipo'] == 'Sistema externo'


def individual(cu):
    """Diagrama de un caso de uso: actores, caso principal y sus inclusiones y extensiones."""
    derecha = cu['incluye'] + [e for e, _ in cu['extiende']]
    filas = max(len(derecha), len(cu['actores']) * 1.6, 3)
    alto = filas * 1.55 + 1.5
    lz = Lienzo(17.0, alto)
    base = 0.35
    lz.sistema(3.0, base, 11.0, alto - 2 * base)
    util = alto - 2 * base - 0.75
    principal = lz.caso(5.35, base + util / 2, f"{cu['id']} {cu['nombre']}", ancho=4.2, alto=1.7, principal=True,
                        envolver=18)
    elipses = {}
    for i, texto in enumerate(derecha):
        y = base + util * (len(derecha) - i - 0.5) / len(derecha)
        elipses[texto] = lz.caso(11.55, y, texto, ancho=4.4, alto=1.2, envolver=23)
    for texto in cu['incluye']:
        lz.dependencia(principal, elipses[texto], 'include')
    for texto, _ in cu['extiende']:
        lz.dependencia(elipses[texto], principal, 'extend')
    n = len(cu['actores'])
    for i, nombre in enumerate(cu['actores']):
        y = base + util * (n - i - 0.5) / n + 0.25
        lz.asociacion(lz.actor(1.45, y, nombre)['der'], principal)
    for nombre, destino in cu['apoyo']:
        y = min(max(elipses[destino]['y'], base + 1.15), alto - 1.35)
        lz.asociacion(lz.actor(15.55, y, nombre, sistema=es_sistema(nombre))['izq'], elipses[destino])
    lz.guardar(nombre_caso_de_uso(cu))


# Posición de cada caso en el diagrama general: columna (izquierda, centro o derecha) y fila.
GENERAL = {
    'CU-01': ('izq', 1), 'CU-02': ('izq', 2), 'CU-03': ('izq', 3), 'CU-04': ('izq', 4),
    'CU-05': ('cen', 5), 'CU-06': ('cen', 6),
    'CU-07': ('izq', 7), 'CU-13': ('izq', 8), 'CU-08': ('izq', 9), 'CU-09': ('izq', 10),
    'CU-10': ('der', 1), 'CU-11': ('der', 2), 'CU-12': ('cen', 11),
}
ADULTO = ('CU-01', 'CU-02', 'CU-03', 'CU-04', 'CU-05', 'CU-06', 'CU-07', 'CU-13')
DOCENTE = ('CU-08', 'CU-09', 'CU-12')
ESTUDIANTE = ('CU-05', 'CU-06', 'CU-10', 'CU-11', 'CU-12')


def general():
    """Diagrama general: los trece casos de uso con sus actores."""
    filas, paso = 11, 1.36
    alto = filas * paso + 1.5
    lz = Lienzo(17.0, alto)
    lz.sistema(3.0, 0.35, 11.0, alto - 0.7)
    xs = {'izq': 5.3, 'cen': 8.5, 'der': 11.7}
    nombres = {cu['id']: cu['nombre'] for cu in CASOS_USO}

    def y_fila(fila):
        return alto - 1.25 - (fila - 0.5) * paso

    por_id = {}
    for ident, (columna, fila) in GENERAL.items():
        por_id[ident] = lz.caso(xs[columna], y_fila(fila), f'{ident} {nombres[ident]}', ancho=4.3, alto=1.12, envolver=22)
    adulto = lz.actor(1.45, y_fila(5.5) - 0.2, 'Adulto responsable')
    docente = lz.actor(1.45, y_fila(10.35), 'Docente')
    estudiante = lz.actor(15.55, y_fila(5.5) - 0.2, 'Estudiante')
    for ident in ADULTO:
        lz.asociacion(adulto['der'], por_id[ident], extremo=True)
    for ident in DOCENTE:
        lz.asociacion(docente['der'], por_id[ident], extremo=True)
    for ident in ESTUDIANTE:
        lz.asociacion(estudiante['izq'], por_id[ident], extremo=True)
    lz.generalizacion(docente['arriba'], adulto['abajo'])
    lz.guardar(nombre_caso_de_uso())


def main():
    general()
    for cu in CASOS_USO:
        individual(cu)
    print(f'Dibujados {len(CASOS_USO) + 1} diagramas de casos de uso en {SALIDA}.')


if __name__ == '__main__':
    main()
