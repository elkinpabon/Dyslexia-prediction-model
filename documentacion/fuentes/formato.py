"""Formato común de los documentos: portada, control, índice, tablas, fichas y figuras."""

from pathlib import Path

from docx import Document
from docx.enum.section import WD_ORIENT, WD_SECTION
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK, WD_TAB_ALIGNMENT, WD_TAB_LEADER
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

PROYECTO = 'DyslexiaApp'
TITULO_PROYECTO = ('Sistema de detección temprana de dislexia en escritura infantil mediante '
                   'procesamiento de lenguaje natural y redes neuronales')
INSTITUCION = ('Universidad de las Fuerzas Armadas ESPE', 'Departamento de Ciencias de la Computación', 'Carrera de Software')
AUTORES = ('Elkin Andrés Pabón González', 'Isaac Alejandro Escobar Rivadeneira')
TUTOR = 'Ángel Geovanny Cudco Pomaguallo'
VERSION = '2.4'
FECHA = '25/12/2026'
FECHA_LARGA = 'Diciembre de 2026'
LINEA_BASE = 'Aplicación 1.3.15 (compilación 19) · servicio web con el modelo 5.0.0'
HISTORIAL = [
    ('1.0', '22/12/2026', 'Primera emisión de los entregables.'),
    ('1.1', '22/12/2026', 'Reorganización en una carpeta por documento y por diagrama.'),
    ('2.0', '25/12/2026', 'Versión final. Requisitos, historias y casos de uso detallados a partir del sistema '
                          'construido; diagramas definitivos.'),
    ('2.1', '25/12/2026', 'Carpetas y archivos con nombres descriptivos; modelo entidad-relación explicado por partes.'),
    ('2.2', '25/12/2026', 'Canalización separada: el servicio se despliega solo cuando cambia su código.'),
    ('2.3', '25/12/2026', 'Dominio propio del servicio.'),
    ('2.4', '25/12/2026', 'Aplicación 1.3.15, que usa el dominio propio del servicio.'),
]
GRIS, GRIS_CLARO, NEGRO = 'D9D9D9', 'F2F2F2', RGBColor(0, 0, 0)
ANCHO_VERTICAL, ANCHO_HORIZONTAL = 16.0, 24.7


def _sombra(celda, color):
    propiedades = celda._tc.get_or_add_tcPr()
    for viejo in propiedades.findall(qn('w:shd')):
        propiedades.remove(viejo)
    fondo = OxmlElement('w:shd')
    fondo.set(qn('w:val'), 'clear')
    fondo.set(qn('w:color'), 'auto')
    fondo.set(qn('w:fill'), color)
    propiedades.append(fondo)


def _margenes_celda(tabla, arriba=50, abajo=50, lados=90):
    propiedades = tabla._tbl.tblPr
    margenes = OxmlElement('w:tblCellMar')
    for lado, valor in (('top', arriba), ('left', lados), ('bottom', abajo), ('right', lados)):
        nodo = OxmlElement(f'w:{lado}')
        nodo.set(qn('w:w'), str(valor))
        nodo.set(qn('w:type'), 'dxa')
        margenes.append(nodo)
    propiedades.append(margenes)


def _campo(parrafo, instruccion, texto=''):
    for etapa in ('begin', 'instr', 'separate', 'texto', 'end'):
        corrida = parrafo.add_run()
        if etapa == 'instr':
            nodo = OxmlElement('w:instrText')
            nodo.set(qn('xml:space'), 'preserve')
            nodo.text = instruccion
        elif etapa == 'texto':
            corrida.text = texto
            continue
        else:
            nodo = OxmlElement('w:fldChar')
            nodo.set(qn('w:fldCharType'), etapa)
        corrida._r.append(nodo)


def _linea(parrafo, lado, grosor=6, espacio=4):
    propiedades = parrafo._p.get_or_add_pPr()
    bordes = OxmlElement('w:pBdr')
    borde = OxmlElement(f'w:{lado}')
    for clave, valor in (('val', 'single'), ('sz', str(grosor)), ('space', str(espacio)), ('color', '000000')):
        borde.set(qn(f'w:{clave}'), valor)
    bordes.append(borde)
    propiedades.append(bordes)


def _negrita_parcial(parrafo, texto, tam=None, negrita=False):
    """Escribe el texto: ** marca negrita, * marca cursiva y ` marca código (Consolas)."""
    partes = texto.split('**')
    for i, parte in enumerate(partes):
        for j, trozo in enumerate(parte.split('`')):
            if not trozo:
                continue
            if j % 2 == 1:
                corrida = parrafo.add_run(trozo)
                corrida.bold = negrita or i % 2 == 1
                corrida.font.name = 'Consolas'
                corrida._r.get_or_add_rPr().rFonts.set(qn('w:cs'), 'Consolas')
                corrida.font.size = Pt((tam or 10) - 0.5)
                continue
            for k, tramo in enumerate(trozo.split('*')):
                if not tramo:
                    continue
                corrida = parrafo.add_run(tramo)
                corrida.bold = negrita or i % 2 == 1
                corrida.italic = k % 2 == 1
                if tam:
                    corrida.font.size = Pt(tam)


class Documento:
    """Un entregable. Lleva la cuenta de tablas y figuras para numerar sus títulos."""

    def __init__(self, codigo, titulo, proposito):
        self.codigo, self.titulo = codigo, titulo
        self.n_tabla = self.n_figura = 0
        self.doc = Document()
        self._estilos()
        seccion = self.doc.sections[0]
        self._pagina(seccion, horizontal=False)
        seccion.different_first_page_header_footer = True
        self._cabecera(seccion, ANCHO_VERTICAL)
        self._portada()
        self._control(proposito)
        self.doc.add_page_break()
        self.doc.add_paragraph('Contenido', style='Titulo sin numero')
        _campo(self.doc.add_paragraph(), r'TOC \o "1-3" \h \z \u', 'Actualice el índice para ver el contenido.')
        self.doc.add_page_break()

    # ------------------------------------------------------------------ estructura
    def _estilos(self):
        estilos = self.doc.styles
        normal = estilos['Normal']
        normal.font.name = 'Arial'
        normal.font.size = Pt(10)
        normal.font.color.rgb = NEGRO
        normal._element.rPr.rFonts.set(qn('w:eastAsia'), 'Arial')
        normal.paragraph_format.space_after = Pt(6)
        normal.paragraph_format.line_spacing = 1.12
        for nombre, puntos, antes, despues in (('Heading 1', 14, 16, 8), ('Heading 2', 12, 12, 6), ('Heading 3', 10.5, 10, 4),
                                                ('Title', 22, 0, 6)):
            estilo = estilos[nombre]
            estilo.font.name = 'Arial'
            estilo.font.size = Pt(puntos)
            estilo.font.bold = True
            estilo.font.italic = False
            estilo.font.color.rgb = NEGRO
            fuentes = estilo._element.get_or_add_rPr().get_or_add_rFonts()
            for atributo in ('asciiTheme', 'hAnsiTheme', 'eastAsiaTheme', 'cstheme'):
                fuentes.attrib.pop(qn(f'w:{atributo}'), None)
            fuentes.set(qn('w:ascii'), 'Arial')
            fuentes.set(qn('w:hAnsi'), 'Arial')
            propiedades = estilo._element.get_or_add_pPr()
            for etiqueta in ('pBdr', 'contextualSpacing'):
                nodo = propiedades.find(qn(f'w:{etiqueta}'))
                if nodo is not None:
                    propiedades.remove(nodo)
            estilo.paragraph_format.space_before = Pt(antes)
            estilo.paragraph_format.space_after = Pt(despues)
            estilo.paragraph_format.keep_with_next = True
        suelto = estilos.add_style('Titulo sin numero', 1)
        suelto.base_style = normal
        suelto.font.size = Pt(14)
        suelto.font.bold = True
        suelto.paragraph_format.space_before = Pt(4)
        suelto.paragraph_format.space_after = Pt(10)
        suelto.paragraph_format.keep_with_next = True
        for nivel, sangria in ((1, 0.0), (2, 0.5), (3, 1.0)):
            indice = estilos.add_style(f'toc {nivel}', 1, builtin=True)
            indice.base_style = normal
            indice.font.size = Pt(10 if nivel == 1 else 9.5)
            indice.font.bold = nivel == 1
            indice.paragraph_format.left_indent = Cm(sangria)
            indice.paragraph_format.space_before = Pt(4 if nivel == 1 else 0)
            indice.paragraph_format.space_after = Pt(1.5)
            indice.paragraph_format.line_spacing = 1.0
            indice.paragraph_format.tab_stops.add_tab_stop(Cm(ANCHO_VERTICAL), WD_TAB_ALIGNMENT.RIGHT, WD_TAB_LEADER.DOTS)
        for nombre in ('List Bullet', 'List Number'):
            estilos[nombre].font.name = 'Arial'
            estilos[nombre].font.size = Pt(10)
            estilos[nombre].paragraph_format.space_after = Pt(3)

    @staticmethod
    def _pagina(seccion, horizontal):
        ancho, alto = (Cm(29.7), Cm(21.0)) if horizontal else (Cm(21.0), Cm(29.7))
        seccion.orientation = WD_ORIENT.LANDSCAPE if horizontal else WD_ORIENT.PORTRAIT
        seccion.page_width, seccion.page_height = ancho, alto
        seccion.left_margin = seccion.right_margin = Cm(2.5)
        seccion.top_margin, seccion.bottom_margin = Cm(2.6), Cm(2.3)
        seccion.header_distance, seccion.footer_distance = Cm(1.2), Cm(1.1)

    def _cabecera(self, seccion, ancho):
        for parte in (seccion.header, seccion.footer):
            parte.is_linked_to_previous = False
        cab = seccion.header.paragraphs[0]
        cab.text = ''
        cab.style = self.doc.styles['Normal']
        cab.paragraph_format.tab_stops.add_tab_stop(Cm(ancho), WD_TAB_ALIGNMENT.RIGHT)
        cab.paragraph_format.space_after = Pt(0)
        izquierda = cab.add_run(PROYECTO)
        izquierda.bold = True
        izquierda.font.size = Pt(9)
        cab.add_run(f'\t{self.codigo} · {self.titulo}').font.size = Pt(9)
        _linea(cab, 'bottom')
        pie = seccion.footer.paragraphs[0]
        pie.text = ''
        pie.style = self.doc.styles['Normal']
        pie.paragraph_format.space_after = Pt(0)
        pie.paragraph_format.tab_stops.add_tab_stop(Cm(ancho), WD_TAB_ALIGNMENT.RIGHT)
        pie.add_run(f'Versión {VERSION} · {FECHA}\tPágina ').font.size = Pt(8.5)
        _campo(pie, 'PAGE', '1')
        pie.add_run(' de ').font.size = Pt(8.5)
        _campo(pie, 'NUMPAGES', '1')
        for corrida in pie.runs:
            corrida.font.size = Pt(8.5)
        _linea(pie, 'top')

    def _portada(self):
        doc = self.doc
        for i, linea in enumerate(INSTITUCION):
            p = doc.add_paragraph()
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER
            p.paragraph_format.space_after = Pt(2)
            corrida = p.add_run(linea)
            corrida.bold = i == 0
            corrida.font.size = Pt(13 if i == 0 else 11)
        p = doc.add_paragraph()
        p.paragraph_format.space_before = Pt(120)
        p.paragraph_format.space_after = Pt(4)
        corrida = p.add_run(PROYECTO)
        corrida.bold = True
        corrida.font.size = Pt(13)
        _linea(p, 'top', grosor=18, espacio=10)
        p = doc.add_paragraph(self.titulo, style='Title')
        p.paragraph_format.space_after = Pt(10)
        p = doc.add_paragraph()
        p.paragraph_format.space_after = Pt(14)
        p.add_run(TITULO_PROYECTO).font.size = Pt(10.5)
        _linea(p, 'bottom', grosor=6, espacio=12)
        datos = [('Código', self.codigo), ('Versión', f'{VERSION} ({FECHA})'), ('Autores', ' · '.join(AUTORES)),
                 ('Tutor', TUTOR)]
        for etiqueta, valor in datos:
            p = doc.add_paragraph()
            p.paragraph_format.space_after = Pt(2)
            p.paragraph_format.tab_stops.add_tab_stop(Cm(2.6))
            p.add_run(f'{etiqueta}\t').bold = True
            p.add_run(valor)
        p = doc.add_paragraph()
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.space_before = Pt(190)
        p.add_run(f'Sangolquí · {FECHA_LARGA}').font.size = Pt(10.5)
        doc.add_page_break()

    def _control(self, proposito):
        self.doc.add_paragraph('Control del documento', style='Titulo sin numero')
        self.ficha([
            ('Documento', f'{self.codigo} · {self.titulo}'),
            ('Proyecto', f'{PROYECTO}. {TITULO_PROYECTO}.'),
            ('Propósito', proposito),
            ('Versión y fecha', f'{VERSION} · {FECHA}'),
            ('Sistema descrito', LINEA_BASE),
            ('Autores', ' · '.join(AUTORES)),
            ('Tutor', TUTOR),
        ], anchos=(3.6, 12.4))
        p = self.doc.add_paragraph('Historial de versiones')
        p.runs[0].bold = True
        p.paragraph_format.space_before = Pt(14)
        p.paragraph_format.keep_with_next = True
        self.tabla(['Versión', 'Fecha', 'Cambio'], HISTORIAL, anchos=(1.9, 2.5, 11.6), alin='ccl')

    # ------------------------------------------------------------------ texto
    def h1(self, texto):
        self.doc.add_heading(texto, level=1)

    def h2(self, texto):
        self.doc.add_heading(texto, level=2)

    def h3(self, texto):
        self.doc.add_heading(texto, level=3)

    def p(self, *textos, junto=False):
        """Párrafos justificados. Con junto=True no se separan de lo que sigue (una figura, por ejemplo)."""
        for texto in textos:
            parrafo = self.doc.add_paragraph()
            parrafo.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
            parrafo.paragraph_format.keep_with_next = junto
            _negrita_parcial(parrafo, texto)

    def lista(self, items, numerada=False):
        for item in items:
            parrafo = self.doc.add_paragraph(style='List Number' if numerada else 'List Bullet')
            _negrita_parcial(parrafo, item)

    def salto(self):
        self.doc.add_page_break()

    def _titulo_tabla(self, titulo):
        self.n_tabla += 1
        p = self.doc.add_paragraph()
        p.paragraph_format.space_before = Pt(8)
        p.paragraph_format.space_after = Pt(3)
        p.paragraph_format.keep_with_next = True
        etiqueta = p.add_run(f'Tabla {self.n_tabla}. ')
        etiqueta.bold = True
        etiqueta.font.size = Pt(9)
        _negrita_parcial(p, titulo, tam=9)

    # ------------------------------------------------------------------ tablas
    def _celda(self, celda, valor, tam, negrita=False, alin='l'):
        celda.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER if negrita else WD_CELL_VERTICAL_ALIGNMENT.TOP
        lineas = valor if isinstance(valor, (list, tuple)) else [valor]
        primero = True
        for linea in lineas:
            parrafo = celda.paragraphs[0] if primero else celda.add_paragraph()
            primero = False
            parrafo.paragraph_format.space_after = Pt(1.5)
            parrafo.paragraph_format.space_before = Pt(0)
            parrafo.paragraph_format.line_spacing = 1.05
            parrafo.alignment = {'l': WD_ALIGN_PARAGRAPH.LEFT, 'c': WD_ALIGN_PARAGRAPH.CENTER,
                                 'r': WD_ALIGN_PARAGRAPH.RIGHT}[alin]
            texto = str(linea)
            if len(lineas) > 1:
                parrafo.paragraph_format.left_indent = Cm(0.32)
                parrafo.paragraph_format.first_line_indent = Cm(-0.32)
                if not texto[:1].isdigit():
                    texto = '•\u00a0' + texto
            _negrita_parcial(parrafo, texto, tam=tam, negrita=negrita)

    def _preparar(self, tabla, anchos):
        tabla.style = 'Table Grid'
        tabla.alignment = WD_TABLE_ALIGNMENT.CENTER
        tabla.autofit = False
        disposicion = OxmlElement('w:tblLayout')
        disposicion.set(qn('w:type'), 'fixed')
        tabla._tbl.tblPr.append(disposicion)
        _margenes_celda(tabla)
        for fila in tabla.rows:
            for celda, ancho in zip(fila.cells, anchos):
                celda.width = Cm(ancho)

    def tabla(self, encabezados, filas, anchos, titulo=None, alin=None, tam=9, partir=False):
        """Tabla con encabezado sombreado que se repite en cada página."""
        if titulo:
            self._titulo_tabla(titulo)
        alin = alin or 'l' * len(encabezados)
        t = self.doc.add_table(rows=1, cols=len(encabezados))
        for celda, valor in zip(t.rows[0].cells, encabezados):
            self._celda(celda, valor, tam, negrita=True, alin='c')
            _sombra(celda, GRIS)
        t.rows[0]._tr.get_or_add_trPr().append(OxmlElement('w:tblHeader'))
        for fila in filas:
            celdas = t.add_row().cells
            for celda, valor, a in zip(celdas, fila, alin):
                self._celda(celda, valor, tam, alin=a)
        if not partir:
            for fila in t.rows:
                fila._tr.get_or_add_trPr().append(OxmlElement('w:cantSplit'))
        self._unir_filas(t.rows[:2 if len(t.rows) > 2 else 1])
        self._preparar(t, anchos)
        self._espacio()
        return t

    @staticmethod
    def _unir_filas(filas):
        """Mantiene cada fila en la misma página que la siguiente."""
        for fila in filas:
            for celda in fila.cells:
                for parrafo in celda.paragraphs:
                    parrafo.paragraph_format.keep_with_next = True

    def ficha(self, pares, titulo=None, anchos=(3.6, 12.4), tam=9, cabecera=None, junta=True):
        """Tabla de dos columnas: etiqueta sombreada y contenido. La cabecera, si se da, ocupa todo el ancho."""
        if titulo:
            self._titulo_tabla(titulo)
        t = self.doc.add_table(rows=0, cols=2)
        if cabecera:
            celdas = t.add_row().cells
            unida = celdas[0].merge(celdas[1])
            self._celda(unida, cabecera, tam + 1, negrita=True)
            _sombra(unida, GRIS)
        for etiqueta, valor in pares:
            celdas = t.add_row().cells
            self._celda(celdas[0], etiqueta, tam, negrita=True)
            celdas[0].vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.TOP
            _sombra(celdas[0], GRIS_CLARO)
            self._celda(celdas[1], valor, tam)
        self._preparar(t, anchos)
        if junta:
            for fila in t.rows:
                fila._tr.get_or_add_trPr().append(OxmlElement('w:cantSplit'))
            self._unir_filas(t.rows[:-1])
        else:
            for fila in t.rows[:4]:
                fila._tr.get_or_add_trPr().append(OxmlElement('w:cantSplit'))
            self._unir_filas(t.rows[:min(4, len(t.rows) - 1)])
        self._espacio()
        return t

    def _espacio(self):
        p = self.doc.add_paragraph()
        p.paragraph_format.space_after = Pt(2)
        p.paragraph_format.line_spacing = 0.6
        for corrida in p.runs:
            corrida.font.size = Pt(4)

    # ------------------------------------------------------------------ figuras
    def figura(self, ruta, pie, ancho=16.0, alto_max=None):
        from PIL import Image
        ruta = Path(ruta)
        if not ruta.is_file():
            raise FileNotFoundError(ruta)
        with Image.open(ruta) as imagen:
            proporcion = imagen.height / imagen.width
        if alto_max and ancho * proporcion > alto_max:
            ancho = alto_max / proporcion
        p = self.doc.add_paragraph()
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.keep_with_next = True
        p.paragraph_format.space_before = Pt(6)
        p.paragraph_format.space_after = Pt(3)
        p.add_run().add_picture(str(ruta), width=Cm(ancho))
        self.n_figura += 1
        c = self.doc.add_paragraph()
        c.alignment = WD_ALIGN_PARAGRAPH.CENTER
        c.paragraph_format.space_after = Pt(10)
        etiqueta = c.add_run(f'Figura {self.n_figura}. ')
        etiqueta.bold = True
        etiqueta.font.size = Pt(9)
        _negrita_parcial(c, pie, tam=9)

    def horizontal(self):
        """Abre una sección apaisada para figuras o tablas anchas."""
        seccion = self.doc.add_section(WD_SECTION.NEW_PAGE)
        self._pagina(seccion, horizontal=True)
        seccion.different_first_page_header_footer = False
        self._cabecera(seccion, ANCHO_HORIZONTAL)

    def vertical(self):
        seccion = self.doc.add_section(WD_SECTION.NEW_PAGE)
        self._pagina(seccion, horizontal=False)
        seccion.different_first_page_header_footer = False
        self._cabecera(seccion, ANCHO_VERTICAL)

    def guardar(self, destino):
        destino = Path(destino)
        destino.parent.mkdir(parents=True, exist_ok=True)
        ajustes = self.doc.settings.element
        if ajustes.find(qn('w:doNotAutoCompressPictures')) is None:
            ajustes.append(OxmlElement('w:doNotAutoCompressPictures'))
        propiedades = self.doc.core_properties
        propiedades.title = self.titulo
        propiedades.subject = f'{PROYECTO} — {self.codigo}'
        propiedades.author = ' y '.join(AUTORES)
        self.doc.save(destino)


__all__ = ['Documento', 'WD_BREAK', 'VERSION', 'FECHA', 'AUTORES', 'TUTOR', 'PROYECTO', 'LINEA_BASE']
