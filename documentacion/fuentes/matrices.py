"""Matrices en Excel: trazabilidad de requisitos y diccionario de datos."""

from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter

from datos import GRUPOS, leer_esquema
from documentos_construccion import CASOS_PRUEBA, E2E
from docx_base import AUTORES, FECHA, LINEA_BASE, PROYECTO, TUTOR, VERSION
from especificacion import CASOS_USO, HU, RF, RNF, RNF_POR_RF
from rutas import MATRICES

GRIS = PatternFill('solid', fgColor='D9D9D9')
GRIS_CLARO = PatternFill('solid', fgColor='F2F2F2')
BORDE = Border(*(Side(style='thin', color='808080'),) * 4)


def _lineas(valor):
    """Una lista se escribe como una línea por elemento; las marcas de formato de los documentos se quitan."""
    if isinstance(valor, int):
        return valor
    if isinstance(valor, (list, tuple)):
        valor = '\n'.join(f'• {v}' if len(valor) > 1 else str(v) for v in valor)
    return str(valor).replace('**', '').replace('`', '')


def _hoja(libro, nombre, encabezados, filas, anchos):
    hoja = libro.create_sheet(nombre)
    hoja.append(encabezados)
    for fila in filas:
        hoja.append([_lineas(v) for v in fila])
    for i, ancho in enumerate(anchos, 1):
        hoja.column_dimensions[get_column_letter(i)].width = ancho
    for celda in hoja[1]:
        celda.fill = GRIS
        celda.font = Font(name='Arial', size=10, bold=True)
        celda.alignment = Alignment(wrap_text=True, vertical='center', horizontal='center')
        celda.border = BORDE
    for fila in hoja.iter_rows(min_row=2):
        for celda in fila:
            celda.font = Font(name='Arial', size=9.5)
            celda.alignment = Alignment(wrap_text=True, vertical='top')
            celda.border = BORDE
    hoja.row_dimensions[1].height = 24
    hoja.freeze_panes = 'B2'
    hoja.auto_filter.ref = hoja.dimensions
    hoja.print_title_rows = '1:1'
    hoja.page_setup.orientation = 'landscape'
    hoja.page_setup.paperSize = 9
    hoja.page_setup.fitToWidth = 1
    hoja.page_setup.fitToHeight = 0
    hoja.sheet_properties.pageSetUpPr.fitToPage = True
    hoja.oddHeader.left.text = PROYECTO
    hoja.oddHeader.right.text = nombre
    hoja.oddFooter.left.text = f'Versión {VERSION} · {FECHA}'
    hoja.oddFooter.right.text = 'Página &P de &N'
    return hoja


def _portada(libro, codigo, titulo, proposito):
    hoja = libro.active
    hoja.title = 'Control'
    hoja.sheet_view.showGridLines = False
    hoja.column_dimensions['A'].width = 22
    hoja.column_dimensions['B'].width = 96
    hoja.append([f'{PROYECTO} · {titulo}'])
    hoja.merge_cells('A1:B1')
    hoja['A1'].font = Font(name='Arial', size=15, bold=True)
    hoja.row_dimensions[1].height = 30
    hoja.append([])
    datos = [('Documento', f'{codigo} · {titulo}'), ('Propósito', proposito), ('Versión y fecha', f'{VERSION} · {FECHA}'),
             ('Sistema descrito', LINEA_BASE), ('Autores', ' · '.join(AUTORES)), ('Tutor', TUTOR)]
    for etiqueta, valor in datos:
        hoja.append([etiqueta, valor])
    hoja.append([])
    hoja.append(['Hoja', 'Contenido'])
    inicio = hoja.max_row
    return hoja, inicio


def _cerrar_portada(hoja, inicio, hojas):
    for nombre, contenido in hojas:
        hoja.append([nombre, contenido])
    for fila in hoja.iter_rows(min_row=3):
        if fila[0].value is None:
            continue
        for celda in fila:
            celda.font = Font(name='Arial', size=10, bold=celda.column == 1 or celda.row == inicio)
            celda.alignment = Alignment(wrap_text=True, vertical='top')
            celda.border = BORDE
        fila[0].fill = GRIS_CLARO
    for celda in hoja[inicio]:
        celda.fill = GRIS


def trazabilidad():
    libro = Workbook()
    portada, inicio = _portada(libro, 'MTZ-01', 'Matriz de trazabilidad de requisitos',
                               'Relaciona cada requisito con su historia de usuario, su caso de uso y las pruebas que lo verifican.')
    casos_por_rf = {}
    for caso in CASOS_PRUEBA:
        casos_por_rf.setdefault(caso[1], []).append(caso[0])
    recorridos = lambda pruebas: ', '.join(p for p in pruebas if p.startswith('E2E')) or '—'  # noqa: E731
    automatizadas = lambda pruebas: ', '.join(p for p in pruebas if not p.startswith('E2E'))  # noqa: E731
    _hoja(libro, 'Trazabilidad',
          ['Requisito', 'Nombre', 'Prioridad', 'Historia', 'Caso de uso', 'No funcionales', 'Casos de prueba',
           'Pruebas automatizadas', 'Recorridos', 'Estado'],
          [(r['id'], r['nombre'], r['prioridad'], r['hu'], r['cu'], ', '.join(RNF_POR_RF[r['id']]),
            ', '.join(casos_por_rf.get(r['id'], [])), automatizadas(r['pruebas']), recorridos(r['pruebas']),
            'Implementado y verificado') for r in RF],
          (11, 34, 10, 10, 12, 22, 22, 52, 18, 24))
    _hoja(libro, 'Requisitos funcionales',
          ['ID', 'Nombre', 'Actor', 'Prioridad', 'Descripción', 'Entradas', 'Reglas', 'Salidas', 'Errores', 'Verificación'],
          [(r['id'], r['nombre'], r['actores'], r['prioridad'], r['descripcion'], r['entradas'], r['reglas'], r['salidas'],
            r['errores'], ', '.join(r['pruebas'])) for r in RF],
          (9, 26, 20, 10, 44, 36, 90, 44, 50, 40))
    _hoja(libro, 'No funcionales',
          ['ID', 'Atributo', 'Requisito', 'Prioridad', 'Descripción', 'Criterios de cumplimiento', 'Verificación',
           'Requisitos funcionales relacionados'],
          [(r['id'], r['atributo'], r['nombre'], r['prioridad'], r['descripcion'], r['criterios'], ', '.join(r['pruebas']),
            ', '.join(rf for rf, lista in RNF_POR_RF.items() if r['id'] in lista) or '—') for r in RNF],
          (9, 20, 28, 10, 46, 90, 44, 26))
    _hoja(libro, 'Historias',
          ['ID', 'Historia', 'Actor', 'Prioridad', 'Quiero', 'Para', 'Criterios de aceptación', 'Requisito', 'Caso de uso',
           'Verificación', 'Estado'],
          [(h['id'], h['titulo'], h['actor'], h['prioridad'], h['quiero'], h['para'],
            [f'{i}. {c}' for i, c in enumerate(h['criterios'], 1)], ', '.join(h['rf']), h['cu'], ', '.join(h['pruebas']),
            'Implementada y verificada') for h in HU],
          (9, 28, 20, 10, 40, 36, 100, 11, 12, 40, 24))
    _hoja(libro, 'Casos de uso',
          ['ID', 'Caso de uso', 'Actores', 'Propósito', 'Precondiciones', 'Flujo principal', 'Flujos alternos',
           'Postcondiciones', 'Requisito', 'Historia', 'Diagrama'],
          [(c['id'], c['nombre'], ', '.join(c['actores'] + [a for a, _ in c['apoyo']]), c['proposito'], c['precondiciones'],
            [f'{i}. {p}' for i, p in enumerate(c['flujo'], 1)], [f'{k}. {t}' for k, t in sorted(c['alternos'])],
            c['postcondiciones'], c['rf'], c['hu'], f"diagramas/03_casos_uso/{c['id']}_{c['archivo']}.pdf") for c in CASOS_USO],
          (9, 26, 24, 40, 40, 80, 70, 44, 11, 10, 46))
    _hoja(libro, 'Casos de prueba', ['ID', 'Requisito', 'Caso', 'Resultado esperado', 'Prueba', 'Estado'],
          [(*c, 'Aprobado') for c in CASOS_PRUEBA], (9, 11, 52, 56, 52, 12))
    _hoja(libro, 'Recorridos', ['ID', 'Requisitos', 'Escenario', 'Resultado obtenido', 'Estado'],
          [(*e, 'Aprobado') for e in E2E], (9, 18, 60, 60, 12))
    _cerrar_portada(portada, inicio, [
        ('Trazabilidad', 'Una fila por requisito funcional, con su historia, su caso de uso y sus pruebas.'),
        ('Requisitos funcionales', f'Los {len(RF)} requisitos funcionales completos.'),
        ('No funcionales', f'Los {len(RNF)} requisitos no funcionales con sus criterios.'),
        ('Historias', f'Las {len(HU)} historias de usuario con sus criterios de aceptación.'),
        ('Casos de uso', f'Los {len(CASOS_USO)} casos de uso con sus flujos.'),
        ('Casos de prueba', f'Los {len(CASOS_PRUEBA)} casos de prueba por requisito.'),
        ('Recorridos', f'Los {len(E2E)} recorridos de extremo a extremo.'),
    ])
    destino = MATRICES / 'trazabilidad_requisitos' / 'trazabilidad_requisitos.xlsx'
    destino.parent.mkdir(parents=True, exist_ok=True)
    libro.active = 0
    libro.save(destino)


def diccionario():
    tablas = leer_esquema()
    por_nombre = {t['nombre']: t for t in tablas}
    grupo_de = {nombre: grupo for grupo, nombres, _ in GRUPOS for nombre in nombres}
    orden = [por_nombre[n] for _, nombres, _ in GRUPOS for n in nombres]
    foraneas = {(t['nombre'], campo): f for t in tablas for f in t['foraneas'] for campo in f['campos']}
    libro = Workbook()
    portada, inicio = _portada(libro, 'DIC-01', 'Diccionario de datos',
                               'Describe cada tabla, cada campo y cada relación del esquema de la base de datos central.')
    _hoja(libro, 'Tablas', ['Grupo', 'Tabla', 'Propósito', 'Campos', 'Clave primaria', 'Claves foráneas', 'Uso'],
          [(grupo_de[t['nombre']], t['nombre'], t['proposito'], len(t['campos']), ', '.join(t['primaria']),
            len(t['foraneas']), t['uso']) for t in orden],
          (30, 30, 70, 10, 36, 12, 52))
    filas = []
    for t in orden:
        for c in t['campos']:
            f = foraneas.get((t['nombre'], c['nombre']))
            filas.append((t['nombre'], c['nombre'], c['descripcion'], c['tipo'], 'Sí' if c['obligatorio'] else 'No',
                          'Sí' if c['primaria'] else 'No', f['tabla'] if f else '—', c['definicion']))
    _hoja(libro, 'Campos', ['Tabla', 'Campo', 'Descripción', 'Tipo', 'Obligatorio', 'Clave primaria', 'Referencia a',
                            'Definición SQL'], filas, (28, 32, 70, 16, 12, 12, 26, 60))
    _hoja(libro, 'Relaciones', ['Tabla', 'Campos', 'Tabla referida', 'Campos referidos', 'Al borrar el registro referido'],
          [(t['nombre'], ', '.join(f['campos']), f['tabla'], ', '.join(f['destino']), f['al_borrar'])
           for t in orden for f in t['foraneas']], (30, 44, 30, 44, 30))
    _cerrar_portada(portada, inicio, [
        ('Tablas', f'Las {len(tablas)} tablas del esquema, por grupo, con su propósito y su uso.'),
        ('Campos', f'Los {len(filas)} campos, con su descripción, su tipo y su definición.'),
        ('Relaciones', f"Las {sum(len(t['foraneas']) for t in tablas)} claves foráneas y su regla de borrado."),
    ])
    destino = MATRICES / 'diccionario_datos' / 'diccionario_datos.xlsx'
    destino.parent.mkdir(parents=True, exist_ok=True)
    libro.active = 0
    libro.save(destino)
    return len(filas)
