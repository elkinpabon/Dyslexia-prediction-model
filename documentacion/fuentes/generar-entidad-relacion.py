"""Escribe las fuentes Mermaid del modelo entidad-relación a partir del esquema SQL.

Genera el esquema completo, con las 27 tablas y solo sus claves, y un diagrama por cada parte de
datos.PARTES, con todos los campos y el verbo de cada relación. En el diagrama de una parte, las tablas de otras partes a las que
apunta aparecen sin campos, con borde discontinuo y el número de su parte.
renderizar-diagramas.ps1 convierte después cada fuente en SVG, PDF y PNG.

uso: python generar-entidad-relacion.py
"""

from datos import PARTES, leer_esquema, nombre_parte, parte_de, verbo
from rutas import DIAGRAMAS, ENTIDAD_RELACION

# Separación entre filas y entre tablas: (relleno de fila, entre tablas, entre niveles).
HOLGADA, AJUSTADA = (6, 30, 45), (5, 16, 34)

CABECERA = '''---
config:
  theme: base
  htmlLabels: false
  themeVariables:
    fontFamily: Arial
    fontSize: 15px
    primaryColor: "#F3F3F3"
    primaryTextColor: "#000000"
    primaryBorderColor: "#4B4B4B"
    lineColor: "#4B4B4B"
    secondaryColor: "#E5E5E5"
    tertiaryColor: "#F7F7F7"
  flowchart:
    wrappingWidth: 300
  er:
    htmlLabels: false
    useMaxWidth: false
    entityPadding: {}
    diagramPadding: 9
    nodeSpacing: {}
    rankSpacing: {}
---
'''


def _campos(tabla, solo_claves):
    """Líneas de los campos de una tabla: tipo, nombre y marca de clave primaria o foránea."""
    foraneos = {campo for f in tabla['foraneas'] for campo in f['campos']}
    lineas = []
    for campo in tabla['campos']:
        marcas = [m for m, si in (('PK', campo['primaria']), ('FK', campo['nombre'] in foraneos)) if si]
        if solo_claves and not marcas:
            continue
        tipo = campo['tipo'].split('(')[0].lower()
        lineas.append(f"    {tipo} {campo['nombre']}{' ' + ', '.join(marcas) if marcas else ''}")
    return lineas


def _relacion(tabla, foranea, con_verbo=True):
    """Relación de la tabla referida a la que la refiere.

    El extremo de la referida es «uno» si los campos son obligatorios y «cero o uno» si admiten vacío.
    El de la que refiere es «cero o uno» si la clave foránea es toda su clave primaria y «cero o muchos»
    en otro caso. La línea es continua si la clave foránea forma parte de la clave primaria.
    """
    campos = {c['nombre']: c for c in tabla['campos']}
    obligatoria = all(campos[c]['obligatorio'] for c in foranea['campos'])
    en_primaria = all(c in tabla['primaria'] for c in foranea['campos'])
    unica = en_primaria and len(foranea['campos']) == len(tabla['primaria'])
    return (f"  {foranea['tabla']} {'||' if obligatoria else '|o'}{'--' if en_primaria else '..'}"
            f"{'o|' if unica else 'o{'} {tabla['nombre']} : \"{verbo(tabla['nombre'], foranea) if con_verbo else ''}\"")


def completo(tablas):
    lineas = ['erDiagram', '  direction LR']
    for tabla in tablas:
        lineas += [f"  {tabla['nombre']} {{", *_campos(tabla, solo_claves=True), '  }']
    lineas += [_relacion(tabla, f, con_verbo=False) for tabla in tablas for f in tabla['foraneas']]
    return '\n'.join(lineas) + '\n'


def parte(tablas, definicion, direccion):
    por_nombre = {t['nombre']: t for t in tablas}
    propias = [por_nombre[n] for n in definicion['tablas']]
    vecinas = []
    for tabla in propias:
        for f in tabla['foraneas']:
            if f['tabla'] not in definicion['tablas'] and f['tabla'] not in vecinas:
                vecinas.append(f['tabla'])
    lineas = ['erDiagram', f'  direction {direccion}']
    for tabla in propias:
        lineas += [f"  {tabla['nombre']} {{", *_campos(tabla, solo_claves=False), '  }']
    lineas += [f"  {nombre}[\"{nombre}<br/>(parte {parte_de(nombre)['numero']})\"]" for nombre in vecinas]
    lineas += [_relacion(tabla, f) for tabla in propias for f in tabla['foraneas']]
    lineas += [f'  style {nombre} fill:#FFFFFF,stroke:#8A8A8A,stroke-dasharray:6 4' for nombre in vecinas]
    return '\n'.join(lineas) + '\n'


# Orientación con que cada parte cabe en una página vertical.
DIRECCION = {1: 'LR', 2: 'TB', 3: 'TB', 4: 'LR', 5: 'LR'}


def main():
    tablas = leer_esquema()
    asignadas = [n for p in PARTES for n in p['tablas']]
    assert sorted(asignadas) == sorted(t['nombre'] for t in tablas), 'Cada tabla debe estar en una sola parte.'
    carpeta = DIAGRAMAS / ENTIDAD_RELACION
    carpeta.mkdir(parents=True, exist_ok=True)
    fuentes = {'Esquema completo': CABECERA.format(*AJUSTADA) + completo(tablas)}
    fuentes.update({nombre_parte(p): CABECERA.format(*HOLGADA) + parte(tablas, p, DIRECCION[p['numero']]) for p in PARTES})
    for nombre, texto in fuentes.items():
        (carpeta / f'{nombre}.mmd').write_text(texto, encoding='utf-8', newline='\n')
    print(f'Escritas {len(fuentes)} fuentes en {carpeta}.')


if __name__ == '__main__':
    main()
