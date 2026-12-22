"""Genera los primeros entregables formales desde fuentes verificables del repositorio."""

from datetime import date
import io
import os
from pathlib import Path
import re

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor
from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
import pymupdf as fitz

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'documentacion'
DOCS = Path(os.environ.get('DYSLEXIA_DOCS', OUT / 'documentos'))
MATRICES = Path(os.environ.get('DYSLEXIA_MATRICES', OUT / 'matrices'))
FECHA = date(2026, 12, 22)


def titulo(doc, texto):
    doc.add_heading(texto, level=1)


def parrafos(doc, *items):
    for item in items:
        doc.add_paragraph(item)


def tabla(doc, encabezados, filas, *, ficha=False, anchos=(), encabezado_gris=True):
    t = doc.add_table(rows=0 if ficha else 1, cols=2 if ficha else len(encabezados))
    t.style = 'Table Grid'
    if ficha or anchos:
        t.autofit = False
        for columna, ancho in zip(t.columns, anchos or (4.5, 10.8)):
            columna.width = Cm(ancho)
    if not ficha:
        for celda, valor in zip(t.rows[0].cells, encabezados):
            celda.text = str(valor)
    for fila in filas:
        for celda, valor in zip(t.add_row().cells, fila):
            celda.text = str(valor)
    if not ficha:
        t.rows[0]._tr.get_or_add_trPr().append(OxmlElement('w:tblHeader'))
    for i, fila in enumerate(t.rows):
        fila._tr.get_or_add_trPr().append(OxmlElement('w:cantSplit'))
        for j, celda in enumerate(fila.cells):
            encabezado = (j == 0) if ficha else (i == 0)
            for p in celda.paragraphs:
                p.paragraph_format.space_after = Pt(0 if ficha else 2)
                p.paragraph_format.space_before = Pt(0 if ficha else 2)
                if ficha:
                    p.paragraph_format.keep_with_next = i < len(t.rows) - 1
                for r in p.runs:
                    r.bold = encabezado and not ficha
            if encabezado and encabezado_gris:
                fondo = OxmlElement('w:shd')
                fondo.set(qn('w:fill'), 'E6E6E6')
                celda._tc.get_or_add_tcPr().append(fondo)
    return t


def campo(parrafo, instruccion):
    for etapa in ('begin', 'instruction', 'separate', 'end'):
        nodo = OxmlElement('w:instrText' if etapa == 'instruction' else 'w:fldChar')
        if etapa == 'instruction':
            nodo.set(qn('xml:space'), 'preserve')
            nodo.text = instruccion
        else:
            nodo.set(qn('w:fldCharType'), etapa)
        parrafo.add_run()._r.append(nodo)


def linea(parrafo, lado, estilo='single', espacio=6):
    bordes = OxmlElement('w:pBdr')
    borde = OxmlElement(f'w:{lado}')
    for clave, valor in {'val': estilo, 'sz': '6', 'space': str(espacio), 'color': '000000'}.items():
        borde.set(qn(f'w:{clave}'), valor)
    bordes.append(borde)
    parrafo._p.get_or_add_pPr().append(bordes)


def nuevo(nombre, codigo, referencias, *, diagrama=False, horizontal=False):
    doc = Document()
    doc.core_properties.title = nombre
    doc.core_properties.subject = f'DyslexiaApp — {codigo}'
    doc.core_properties.author = 'Proyecto DyslexiaApp'
    sec = doc.sections[0]
    sec.page_width, sec.page_height = Cm(21), Cm(29.7)
    sec.top_margin, sec.bottom_margin = Cm(2.85), Cm(2.45)
    sec.left_margin = sec.right_margin = Cm(2.85)
    sec.header_distance, sec.footer_distance = Cm(1.35), Cm(1.55)
    sec.different_first_page_header_footer = True
    normal = doc.styles['Normal']
    normal.font.name = 'Arial'
    normal.font.size = Pt(10)
    normal.font.color.rgb = RGBColor(0, 0, 0)
    normal.paragraph_format.space_after = Pt(7)
    for nombre_estilo, puntos, negrita in (
        ('Title', 15, True), ('Subtitle', 11, True), ('Heading 1', 15, True),
        ('Heading 2', 14, True), ('Heading 3', 12, True), ('Caption', 10, False),
        ('Header', 10, False), ('Footer', 8, False),
    ):
        estilo = doc.styles[nombre_estilo]
        estilo.font.name = 'Arial'
        estilo.font.size = Pt(puntos)
        estilo.font.bold = negrita
        estilo.font.italic = False
        estilo.font.color.rgb = RGBColor(0, 0, 0)
        fuentes = estilo._element.rPr.rFonts
        for atributo in ('asciiTheme', 'hAnsiTheme', 'eastAsiaTheme', 'cstheme'):
            fuentes.attrib.pop(qn(f'w:{atributo}'), None)
        propiedades = estilo._element.get_or_add_pPr()
        for etiqueta in ('pBdr', 'tabs', 'contextualSpacing'):
            nodo = propiedades.find(qn(f'w:{etiqueta}'))
            if nodo is not None:
                propiedades.remove(nodo)
        estilo.paragraph_format.space_before = Pt(10 if nombre_estilo.startswith('Heading') else 0)
        estilo.paragraph_format.space_after = Pt(6)
    portada = doc.add_paragraph(nombre, style='Title')
    portada.paragraph_format.left_indent = Cm(5.1)
    portada.paragraph_format.space_before = Pt(335)
    linea(portada, 'top', 'double', espacio=19)
    for texto, negrita in (('Proyecto: DyslexiaApp', True), ('Revisión 1.1', False)):
        p = doc.add_paragraph()
        p.paragraph_format.left_indent = Cm(5.1)
        p.paragraph_format.space_after = Pt(0)
        p.add_run(texto).bold = negrita
    fecha = sec.first_page_footer.paragraphs[0]
    fecha.paragraph_format.left_indent = Cm(4.8)
    fecha.paragraph_format.space_after = Pt(29)
    fecha.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    fecha.add_run('\n\nDiciembre de 2026')
    linea(fecha, 'top', 'double', espacio=30)
    doc.add_page_break()
    doc.add_paragraph('Ficha del documento', style='Heading 1').paragraph_format.space_after = Pt(26)
    ficha = tabla(doc, ['Fecha', 'Revisión', 'Autor', 'Verificado dep. calidad.'], [
        (FECHA.strftime('%d/%m/%Y'), '1.1', 'Equipo del proyecto DyslexiaApp', 'Pendiente de firma o sello'),
    ], anchos=(2.35, 1.9, 5.4, 5.65))
    for celda in ficha.rows[0].cells:
        celda.paragraphs[0].alignment = WD_ALIGN_PARAGRAPH.CENTER
    ficha.rows[1].height = Pt(55)
    for celda in ficha.rows[1].cells:
        celda.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
    validacion = doc.add_paragraph('Documento validado por las partes en fecha: pendiente.')
    validacion.paragraph_format.space_before = Pt(145)
    firmas = tabla(doc, ['Por el cliente', 'Por la empresa suministradora'], [
        ('', ''), ('Fdo. D./Dña.: pendiente', 'Fdo. D./Dña.: pendiente'),
    ], encabezado_gris=False)
    for celda in firmas.rows[0].cells:
        celda.paragraphs[0].alignment = WD_ALIGN_PARAGRAPH.CENTER
        celda.paragraphs[0].runs[0].bold = False
    firmas.rows[1].height = Pt(76)
    if codigo != 'ERS-01':
        p = doc.add_paragraph('Línea base y referencias', style='Subtitle')
        p.paragraph_format.space_before = Pt(24)
        tabla(doc, ['Referencia', 'Fuente'], [('LB', 'Repositorio, commit 2d35dff')] +
              [(f'R-{i:02d}', ref) for i, ref in enumerate(referencias, 1)])
    seccion = doc.add_section(WD_SECTION.NEW_PAGE)
    seccion.different_first_page_header_footer = False
    cabecera_documental(seccion, nombre, codigo, 15.3)
    doc.add_paragraph('Contenido', style='Heading 1')
    indice = doc.add_paragraph()
    campo(indice, r'TOC \o "1-3" \h \z \u')
    if diagrama:
        seccion = doc.add_section(WD_SECTION.NEW_PAGE)
        if horizontal:
            seccion.page_width, seccion.page_height = Cm(29.7), Cm(21)
            cabecera_documental(seccion, nombre, codigo, 24)
    else:
        doc.add_page_break()
    return doc


def cabecera_documental(seccion, nombre, codigo, ancho):
    for parte in (seccion.header, seccion.footer):
        parte.is_linked_to_previous = False
    cab = seccion.header.paragraphs[0]
    cab.paragraph_format.tab_stops.add_tab_stop(Cm(ancho / 2), WD_TAB_ALIGNMENT.CENTER)
    cab.paragraph_format.tab_stops.add_tab_stop(Cm(ancho), WD_TAB_ALIGNMENT.RIGHT)
    cab.paragraph_format.space_after = Pt(0)
    cab.add_run(f'\tDyslexiaApp\tRev. 1.1\n\t{nombre}\t').bold = True
    cab.add_run('Pág. ')
    campo(cab, 'PAGE')
    linea(cab, 'bottom')
    pie = seccion.footer.paragraphs[0]
    pie.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    pie.add_run(f'{codigo} — {nombre}')
    linea(pie, 'top')


def guardar(doc, nombre):
    destino = DOCS / Path(nombre).stem / nombre
    destino.parent.mkdir(parents=True, exist_ok=True)
    paginados = os.environ.get('DYSLEXIA_INDICES')
    if paginados:
        pdf = Path(paginados) / Path(nombre).with_suffix('.pdf')
        with fitz.open(pdf) as paginado:
            paginas = []
            for hoja in paginado:
                lineas = [''.join(s['text'] for s in l['spans'] if s['size'] >= 11.5)
                          for b in hoja.get_text('dict', flags=fitz.TEXTFLAGS_TEXT)['blocks']
                          for l in b.get('lines', [])]
                paginas.append(' '.join(' '.join(lineas).split()))
        parrafos_doc = doc.paragraphs
        pos = next(i for i, p in enumerate(parrafos_doc) if p.text == 'Contenido')
        marcador = parrafos_doc[pos + 1]
        entradas = [(0, 'Ficha del documento', 2), (0, 'Contenido', 3)]
        for p in parrafos_doc[pos + 2:]:
            if p.style.name not in ('Heading 1', 'Heading 2', 'Heading 3'):
                continue
            texto = ' '.join(p.text.split())
            pagina = next((i for i, texto_pagina in enumerate(paginas[3:], 4)
                           if texto in texto_pagina), None)
            if pagina is None:
                raise ValueError(f'{nombre}: no se localizó {texto}')
            entradas.append((int(p.style.name[-1]) - 1, p.text, pagina))
        for nivel, texto, pagina in entradas:
            p = marcador.insert_paragraph_before()
            formato = p.paragraph_format
            formato.space_after = Pt(4 if nivel < 2 else 0)
            formato.left_indent = Cm(nivel * 0.55)
            formato.tab_stops.add_tab_stop(Cm(15.3), WD_TAB_ALIGNMENT.RIGHT)
            r = p.add_run(f'{texto}\t{pagina}')
            r.bold = nivel < 2
        marcador._element.getparent().remove(marcador._element)
    doc.save(destino)


def figura(doc, nombre, pie, *, salto=True, ancho_max=15.3, alto_max=20):
    ruta = OUT / 'diagramas' / Path(nombre).stem / nombre
    if not ruta.is_file():
        raise FileNotFoundError(ruta)
    if salto:
        doc.add_page_break()
    doc.add_heading(pie, level=2)
    vector = os.environ.get('DYSLEXIA_VECTOR')
    if vector:
        imagen = fitz.open(Path(vector) / ruta.with_suffix('.pdf').name)
    else:
        imagen = fitz.open(stream=ruta.read_bytes(), filetype='svg')
    with imagen:
        pagina = imagen[0]
        escala = min(2, 3600 / max(pagina.rect.width, pagina.rect.height))
        png = pagina.get_pixmap(matrix=fitz.Matrix(escala, escala), alpha=False).tobytes('png')
        ancho = min(ancho_max, alto_max * pagina.rect.width / pagina.rect.height)
    doc.add_picture(io.BytesIO(png), width=Cm(ancho))
    doc.paragraphs[-1].alignment = WD_ALIGN_PARAGRAPH.CENTER


RF = [
    ('RF-01', 'Registrar cuenta', 'El sistema permitirá registrar un adulto con usuario, correo, nombre, edad y contraseña; rechazará identificadores duplicados.', 'API /auth/register; test_mobile_auth.py'),
    ('RF-02', 'Autenticar y cerrar sesión', 'El sistema validará el acceso, gestionará sesiones y permitirá cerrar sesión.', 'API /auth/login y /auth/logout; test_mobile_auth.py'),
    ('RF-03', 'Recuperar contraseña', 'El sistema enviará al correo registrado un código de un solo uso con vigencia de 15 minutos, sujeto a SMTP configurado.', 'mobile_auth_service.py; test_mobile_auth.py'),
    ('RF-04', 'Gestionar perfiles', 'El responsable podrá crear, consultar, modificar y eliminar perfiles asociados a su cuenta.', 'routes/mobile.py; test_mobile_auth.py'),
    ('RF-05', 'Realizar cribado', 'La app permitirá completar 32 tareas y solicitar un resultado orientativo al modelo.', 'screening_test_controller.dart; tests/test_api.py'),
    ('RF-06', 'Practicar sin predicción', 'La app ofrecerá cinco juegos de práctica independientes que no produzcan predicción de cribado.', 'games/practice_game.dart; test_learning.py'),
    ('RF-07', 'Reanudar actividad', 'La app mostrará actividades recientes del perfil y permitirá reanudar el avance disponible.', 'home_screen.dart; practice_resume_test.dart'),
    ('RF-08', 'Administrar aula', 'Una cuenta docente podrá crear aulas y ubicar alumnos de su propio espacio.', 'learning_service.py; test_learning.py'),
    ('RF-09', 'Asignar actividad', 'El responsable podrá asignar una actividad a un perfil de su cuenta.', 'learning_service.py; test_learning.py'),
    ('RF-10', 'Acceso de estudiante', 'El estudiante podrá canjear un código temporal y acceder únicamente a la actividad asignada.', 'learning_service.py; test_learning.py'),
    ('RF-11', 'Sincronizar avance', 'El sistema conservará el progreso de una asignación y rechazará modificaciones de rondas previamente sincronizadas.', 'learning_service.py; test_learning.py'),
    ('RF-12', 'Entregar cribado asignado', 'Al entregar un cribado completo el servidor conservará la sesión y rondas; si no puede evaluar, quedará pendiente.', 'learning_service.py; test_learning.py'),
    ('RF-13', 'Consultar historial', 'El responsable podrá consultar los resultados asociados a sus perfiles.', 'routes/mobile.py; test_mobile_auth.py'),
    ('RF-14', 'Publicar APK', 'El administrador podrá cargar, verificar y publicar una actualización Android desde el panel.', 'apk_updates.py; test_apk_updates.py'),
    ('RF-15', 'Presentar estado y ayuda', 'La pantalla inicial permitirá consultar conexión y ayuda, y alternar el tema.', 'home_header.dart; teacher_flow_test.dart'),
]

RNF = [
    ('RNF-01', 'Seguridad', 'Las operaciones móviles protegidas exigirán una sesión válida y limitarán el acceso al propietario.', 'Pruebas de autorización; no equivale a una auditoría externa.'),
    ('RNF-02', 'Transporte', 'Las conexiones de producción utilizarán HTTPS y la conexión TiDB verificará TLS.', 'AZURE.md y database_config.py; verificar certificados en cada entorno.'),
    ('RNF-03', 'Privacidad', 'No se almacenarán secretos ni credenciales en el repositorio.', '.gitignore y configuración; exige revisión operativa continua.'),
    ('RNF-04', 'Usabilidad', 'La interfaz móvil priorizará la orientación horizontal y conservará acciones accesibles con texto ampliado.', 'teacher_flow_test.dart; requiere validación con usuarios reales.'),
    ('RNF-05', 'Recuperación', 'El avance local pendiente se conservará para reintento cuando no sea posible sincronizar.', 'screening_evaluation_service.dart y pruebas de progreso.'),
    ('RNF-06', 'Interoperabilidad', 'La API conservará los contratos utilizados por el cliente móvil y el panel.', 'Pruebas de API e integración; no sustituye pruebas en dispositivos.'),
    ('RNF-07', 'Seguridad clínica', 'El resultado se presentará como orientación y no como diagnóstico.', 'README y presentación de resultados; validación independiente pendiente.'),
    ('RNF-08', 'Mantenibilidad', 'El esquema relacional tendrá fuentes de instalación y diagrama editables.', 'esquema_escolar.sql y DIAGRAMA_MER.dbml.'),
]

PRIORIDAD_REQUISITOS = 'Alta/Esencial'


def ficha_requisito(doc, requisito, tipo='Requisito', *, fuente=None):
    identificador, nombre, descripcion, evidencia = requisito
    ficha = tabla(doc, None, [
        ('Número de requisito', identificador),
        ('Nombre de requisito', nombre),
        ('Tipo', tipo),
        ('Fuente del requisito', fuente or evidencia.split(';', 1)[0].rstrip('.')),
        ('Prioridad del requisito', PRIORIDAD_REQUISITOS),
    ], ficha=True)
    for celda in ficha.rows[-1].cells:
        celda.paragraphs[0].paragraph_format.keep_with_next = True
    p = doc.add_paragraph(descripcion)
    p.paragraph_format.space_before = Pt(5)
    p.paragraph_format.keep_with_next = True
    p = doc.add_paragraph(f'Verificación o evidencia de la línea base: {evidencia}')
    p.paragraph_format.space_after = Pt(9)


def requisitos():
    doc = nuevo('Especificación de requisitos de software', 'ERS-01', [])
    titulo(doc, '1. Introducción')
    doc.add_heading('1.1 Propósito', 2)
    parrafos(doc, 'Especificar los requisitos de DyslexiaApp para su revisión por los responsables del proyecto, el equipo de desarrollo y pruebas y los revisores académicos.')
    doc.add_heading('1.2 Alcance', 2)
    parrafos(doc, 'Aplicación Flutter, API Flask, panel React, modelo de inferencia y persistencia asociada.')
    doc.add_heading('1.3 Personal involucrado', 2)
    for rol, responsabilidad in [
        ('Equipo del proyecto', 'Mantener los requisitos y sus evidencias.'),
        ('Revisión académica', 'Revisar alcance, trazabilidad y criterios de aceptación.'),
        ('Desarrollo y pruebas', 'Verificar los requisitos en los componentes correspondientes.'),
    ]:
        tabla(doc, None, [
            ('Nombre', 'Pendiente de confirmación'), ('Rol', rol),
            ('Categoría profesional', 'Pendiente de confirmación'),
            ('Responsabilidades', responsabilidad),
            ('Información de contacto', 'Pendiente de confirmación'),
            ('Aprobación', 'Pendiente'),
        ], ficha=True)
        doc.add_paragraph().paragraph_format.space_after = Pt(0)
    doc.add_heading('1.4 Definiciones, acrónimos y abreviaturas', 2)
    tabla(doc, ['Término', 'Definición'], [
        ('ERS', 'Especificación de requisitos de software.'),
        ('RF / RNF', 'Requisito funcional / no funcional.'),
        ('Cribado', 'Evaluación que produce una orientación, sin valor diagnóstico.'),
        ('APK', 'Paquete de instalación Android.'),
        ('API', 'Interfaz de programación de aplicaciones.'),
        ('SMTP', 'Protocolo de transferencia de correo.'),
        ('TLS', 'Protocolo de seguridad de transporte.'),
    ])
    doc.add_heading('1.5 Referencias', 2)
    tabla(doc, ['Referencia', 'Título', 'Ruta', 'Fecha', 'Autor'], [
        ('R-01', 'Recommended Practice for Software Requirements Specifications', 'IEEE Std 830-1998', '1998', 'IEEE'),
        ('R-02', 'Ingeniería de requisitos', 'ISO/IEC/IEEE 29148', '2018', 'ISO/IEC/IEEE'),
        ('LB', 'Repositorio DyslexiaApp', 'README.md y código, commit 2d35dff', 'Según historial', 'Equipo del proyecto'),
        ('DAS-01', 'Descripción de arquitectura de software', '03_arquitectura_y_despliegue.pdf', FECHA.isoformat(), 'Equipo del proyecto'),
        ('TR-01', 'Matriz de trazabilidad', '../matrices/trazabilidad_requisitos.xlsx', FECHA.isoformat(), 'Equipo del proyecto'),
    ])
    doc.add_heading('1.6 Resumen', 2)
    parrafos(doc, 'La sección 2 describe el producto; la sección 3 especifica sus requisitos; la sección 4 reúne la información de trazabilidad.')
    titulo(doc, '2. Descripción general')
    doc.add_heading('2.1 Perspectiva del producto', 2)
    parrafos(doc, 'La aplicación móvil y el panel web tienen funciones diferenciadas y consumen la API del proyecto.')
    doc.add_heading('2.2 Funcionalidad del producto', 2)
    parrafos(doc, 'El adulto crea perfiles y selecciona actividades. El docente gestiona aulas y asigna actividades. El estudiante accede mediante código. El administrador gestiona las publicaciones Android. La práctica es independiente del cribado y no genera predicción.')
    doc.add_heading('2.3 Características de los usuarios', 2)
    for usuario, habilidades, actividades in [
        ('Adulto responsable', 'Manejo básico de Android.', 'Gestionar perfiles y consultar resultados.'),
        ('Docente', 'Manejo básico de Android y gestión de aulas.', 'Gestionar aulas y asignar actividades.'),
        ('Estudiante', 'Seguir indicaciones e introducir un código.', 'Completar la actividad asignada.'),
        ('Administrador', 'Manejo de navegador y gestión de publicaciones.', 'Verificar y publicar APK.'),
    ]:
        tabla(doc, None, [
            ('Tipo de usuario', usuario), ('Formación', 'Sin titulación específica documentada.'),
            ('Habilidades', habilidades), ('Actividades', actividades),
        ], ficha=True)
        doc.add_paragraph().paragraph_format.space_after = Pt(0)
    doc.add_heading('2.4 Restricciones', 2)
    parrafos(doc, 'La distribución móvil documentada se realiza mediante APK para Android. El resultado es orientativo; no confirma ni descarta dislexia. La publicación del APK es manual.')
    doc.add_heading('2.5 Suposiciones y dependencias', 2)
    parrafos(doc, 'La sincronización depende de la conectividad, la API y TiDB. El cribado requiere el modelo v5.0.0; la recuperación de contraseña requiere SMTP. La distribución usa almacenamiento de APK y el servicio de voz depende de su proveedor externo.')
    doc.add_heading('2.6 Evolución previsible del sistema', 2)
    parrafos(doc, 'Queda pendiente la validación prospectiva independiente de las 32 tareas móviles. El modelo de datos contempla autorizaciones legales versionadas y colaboración entre centros; su activación no forma parte de esta línea base.')
    titulo(doc, '3. Requisitos específicos')
    doc.add_heading('3.1 Requisitos comunes de los interfaces', 2)
    for numero, titulo_interfaz, detalle in [
        (1, 'Interfaces de usuario', 'La app recibe credenciales, datos del perfil, códigos y respuestas; muestra actividades, avance y resultados. El panel recibe el APK y muestra su estado de publicación.'),
        (2, 'Interfaces de hardware', 'Dispositivo Android con pantalla táctil y almacenamiento local para la app. Panel web mediante navegador. No se documentan periféricos específicos.'),
        (3, 'Interfaces de software', 'Flutter y React intercambian JSON con Flask; SQLite guarda avance local y TiDB recibe la persistencia sincronizada. El modelo recibe datos demográficos y métricas de rondas y devuelve un resultado orientativo.'),
        (4, 'Interfaces de comunicación', 'HTTPS en producción para clientes y API, MySQL con TLS para TiDB y SMTP con STARTTLS para recuperación. Panel y cuentas móviles usan autorizaciones separadas; el código de estudiante no otorga permisos de adulto.'),
    ]:
        doc.add_heading(f'3.1.{numero} {titulo_interfaz}', 3)
        parrafos(doc, detalle)
    doc.add_heading('3.2 Requisitos funcionales', 2)
    for i, requisito in enumerate(RF, 1):
        doc.add_heading(f'3.2.{i} {requisito[0]} — {requisito[1]}', 3)
        ficha_requisito(doc, requisito)
    doc.add_heading('3.3 Requisitos no funcionales', 2)
    fuentes_rnf = {
        1: 'API móvil: rutas protegidas y control de titularidad.',
        2: 'AZURE.md y database_config.py.',
        3: '.gitignore y configuración del repositorio.',
        4: 'Interfaz móvil y teacher_flow_test.dart.',
        5: 'screening_evaluation_service.dart.',
        6: 'Contratos de la API Flask consumidos por Flutter y React.',
        7: 'README.md y pantalla de resultados.',
        8: 'esquema_escolar.sql y DIAGRAMA_MER.dbml.',
    }
    for i, (atributo, indices, detalle) in enumerate([
        ('Requisitos de rendimiento', (), 'La línea base no fija umbrales de latencia, concurrencia ni volumen.'),
        ('Seguridad', (1, 2, 3), ''),
        ('Fiabilidad', (5,), 'No hay una tasa de incidentes aprobada.'),
        ('Disponibilidad', (), 'No hay un objetivo porcentual de disponibilidad documentado. El reintento ante desconexión se especifica en RNF-05.'),
        ('Mantenibilidad', (8,), 'El equipo de desarrollo mantiene las fuentes al modificar el esquema.'),
        ('Portabilidad', (6,), 'La distribución móvil documentada corresponde a Android. RNF-06 conserva la compatibilidad de los clientes con la API.'),
    ], 1):
        doc.add_heading(f'3.3.{i} {atributo}', 3)
        if detalle:
            parrafos(doc, detalle)
        for indice in indices:
            ficha_requisito(doc, RNF[indice - 1], 'Restricción' if indice in (2, 3) else 'Requisito',
                            fuente=fuentes_rnf[indice])
    doc.add_heading('3.4 Otros requisitos', 2)
    ficha_requisito(doc, RNF[3], fuente=fuentes_rnf[4])
    ficha_requisito(doc, RNF[6], 'Restricción', fuente=fuentes_rnf[7])
    titulo(doc, '4. Apéndices')
    doc.add_heading('4.1 Trazabilidad', 2)
    parrafos(doc, 'La matriz TR-01 relaciona requisitos, historias y casos de prueba. La ficha documental reserva la firma y la fecha de validación para las partes.')
    guardar(doc, '01_ers_requisitos.docx')


HISTORIAS = [
    ('HU-01', 'Adulto responsable', 'Crear una cuenta', 'acceder a mis perfiles', 'RF-01', 'El registro válido devuelve una sesión; los duplicados se rechazan.'),
    ('HU-02', 'Adulto responsable', 'Recuperar la contraseña', 'volver a acceder a mi cuenta', 'RF-03', 'El código enviado vence y no puede reutilizarse.'),
    ('HU-03', 'Adulto responsable', 'Gestionar perfiles de alumnos', 'mantener separado el historial', 'RF-04', 'Solo el titular accede a sus perfiles.'),
    ('HU-04', 'Adulto responsable', 'Aplicar el cribado', 'obtener una orientación', 'RF-05', 'La prueba contiene 32 tareas y el resultado no se presenta como diagnóstico.'),
    ('HU-05', 'Estudiante', 'Elegir un juego', 'practicar sin realizar un cribado', 'RF-06', 'Los juegos no generan predicciones.'),
    ('HU-06', 'Adulto responsable', 'Retomar una actividad', 'continuar después de salir', 'RF-07', 'El avance disponible aparece en actividades recientes del perfil.'),
    ('HU-07', 'Docente', 'Organizar un aula', 'consultar a mis alumnos', 'RF-08', 'El aula pertenece al espacio de la cuenta.'),
    ('HU-08', 'Docente', 'Asignar una actividad', 'dar acceso limitado al estudiante', 'RF-09, RF-10', 'El código es temporal y corresponde a una sola actividad.'),
    ('HU-09', 'Estudiante', 'Reanudar la asignación', 'no perder las rondas entregadas', 'RF-11', 'El servidor conserva las rondas sincronizadas.'),
    ('HU-10', 'Adulto responsable', 'Recuperar un cribado entregado', 'obtener el resultado cuando vuelva el modelo', 'RF-12', 'La entrega completa queda pendiente si falla el modelo.'),
    ('HU-11', 'Administrador', 'Publicar una actualización', 'ofrecer una versión Android validada', 'RF-14', 'La publicación requiere verificación y acción manual.'),
]


def historias():
    doc = nuevo('Historias de usuario y trazabilidad', 'HU-01', ['ERS-01; test_learning.py; test_mobile_auth.py; practice_resume_test.dart.'])
    titulo(doc, '1. Alcance y formato')
    parrafos(doc, 'Las historias describen objetivos observables. La prioridad de negocio, la aprobación del interesado y los criterios adicionales requieren revisión del responsable del proyecto.')
    for ident, actor, accion, beneficio, requisito, aceptacion in HISTORIAS:
        doc.add_heading(f'{ident} — {accion}', level=2)
        parrafos(doc, f'Como {actor.lower()}, quiero {accion.lower()} para {beneficio}.',
                 f'Criterio de aceptación: {aceptacion}', f'Trazabilidad: {requisito}. Estado: identificado en la línea base; aceptación formal pendiente.')
    guardar(doc, '02_historias_y_trazabilidad.docx')


def arquitectura():
    doc = nuevo('Descripción de arquitectura de software', 'DAS-01', [
        'ISO/IEC/IEEE 42010: referencia para la descripción de arquitectura.',
        'v2.0/Dockerfile.azure; .github/workflows/deploy-azure.yml; v2.0/web/AZURE.md.',
        'v2.0/dyslexia_app/MODELO_BASE_DE_DATOS.md; consulta de salud de la API del 22-12-2026.',
    ])
    titulo(doc, '1. Alcance y partes interesadas')
    parrafos(doc, 'El sistema comprende clientes móviles, panel web y servicios de backend. Sus interesados incluyen responsables, docentes, estudiantes, administradores y operadores de infraestructura.',
             'Preocupaciones: aislamiento de perfiles, recuperación ante interrupciones, disponibilidad de inferencia, despliegue reproducible y tratamiento responsable de datos de menores.')
    titulo(doc, '2. Vista de contexto y despliegue')
    parrafos(doc, 'La app Flutter accede por HTTPS a una API Flask. El panel React y la API se sirven desde el contenedor en Azure Container Apps, en Canadá Central. La imagen se almacena en Azure Container Registry.',
             'La API se conecta a TiDB Cloud mediante MySQL/TLS y carga el bundle de inferencia v5.0.0. El APK se almacena en Azure Blob Storage privado. Azure Communication Services interviene en el correo de recuperación; el servicio de voz depende de su configuración externa.',
             'Figura ARQ-01: diagramas/arquitectura_despliegue/arquitectura_despliegue.svg. La figura representa la disposición observada; su vigencia debe reconfirmarse antes de presentar la tesis.')
    titulo(doc, '3. Vistas funcionales e integración')
    tabla(doc, ['Componente', 'Responsabilidad', 'Interfaz'], [
        ('Flutter', 'Interacción, juegos, cribado y caché local', 'HTTPS; SQLite; preferencias'),
        ('Flask', 'Autorización, API, persistencia e inferencia', 'JSON / HTTP(S)'),
        ('Modelo v5.0.0', 'Calcula resultado de cribado', 'Bundle Python cargado por la API'),
        ('TiDB Cloud', 'Datos escolares y resultados', 'MySQL/TLS'),
        ('React', 'Administración y gestión de APK', 'HTTPS'),
        ('Blob Storage', 'Almacenamiento privado de APK', 'Enlaces temporales'),
    ])
    titulo(doc, '4. Decisiones y límites')
    parrafos(doc, 'El cliente conserva progreso local y envía la información cuando procede; esto no implica sincronización bidireccional universal ni borrado remoto de un dispositivo desconectado.',
             'Las credenciales no deben incluirse en las figuras. La clave de API incorporada en clientes no debe considerarse un secreto fuerte; las operaciones protegidas requieren autorización adicional.',
             'La prueba completa es orientativa. No existe evidencia aquí de validación clínica prospectiva de las tareas móviles. La estructura legal versionada del esquema no implica que la captura de autorizaciones esté implementada.')
    figura(doc, 'arquitectura_despliegue.svg', 'Figura ARQ-01. Arquitectura y despliegue')
    guardar(doc, '03_arquitectura_y_despliegue.docx')


def datos():
    doc = nuevo('Diseño de datos y diccionario', 'BDD-01', [
        'v2.0/web/backend/migraciones/esquema_escolar.sql.',
        'v2.0/dyslexia_app/DIAGRAMA_MER.dbml y DIAGRAMA_MER.svg.',
        'v2.0/dyslexia_app/MODELO_BASE_DE_DATOS.md.',
    ])
    sql = (ROOT / 'v2.0/web/backend/migraciones/esquema_escolar.sql').read_text(encoding='utf-8')
    tablas = list(re.finditer(r'CREATE TABLE `([^`]+)` \((.*?)\n\) DEFAULT', sql, re.S))
    assert len(tablas) == 27 and sql.count('FOREIGN KEY') == 39
    titulo(doc, '1. Modelo físico')
    parrafos(doc, 'El esquema de referencia contiene 27 tablas y 39 declaraciones de clave foránea. La fuente SQL es la autoridad para tipos, claves compuestas, índices y acciones referenciales.',
             'Figura BDD-01: diagramas/modelo_entidad_relacion/modelo_entidad_relacion.svg. La fuente editable está en diagramas/modelo_entidad_relacion/modelo_entidad_relacion.dbml. El diccionario de campos se entrega como diccionario_datos.xlsx.',
             'El diagrama distingue relaciones; los atributos opcionales o claves compuestas deben interpretarse con el SQL y el diccionario. Algunas estructuras, como autorizaciones versionadas, no implican un flujo activo en la aplicación.')
    titulo(doc, '2. Inventario de tablas')
    for match in tablas:
        nombre, cuerpo = match.groups()
        columnas = re.findall(r'^  `([^`]+)` ([^\n,]+(?:\([^)]*\))?[^\n]*)', cuerpo, re.M)
        doc.add_heading(nombre, level=2)
        parrafos(doc, f'{len(columnas)} campos declarados. Las definiciones completas de cada campo se incluyen en el diccionario de datos.')
        restricciones = [line.strip().rstrip(',') for line in cuerpo.splitlines()
                         if line.strip().startswith(('PRIMARY KEY', 'UNIQUE KEY', 'FOREIGN KEY', 'CONSTRAINT'))]
        for restriccion in restricciones:
            doc.add_paragraph(restriccion, style='List Bullet')
    titulo(doc, '3. Tratamiento de información y alcance')
    parrafos(doc, 'La titularidad, la finalidad y la autorización son conceptos diferentes. El booleano de consentimiento histórico no constituye autorización versionada verificable. No se documentan datos personales reales.',
             'La validación de autorización versionada y la colaboración entre centros no se presentan como funcionalidades completadas. El inventario requiere revisión académica y funcional antes de su aprobación.')
    figura(doc, 'modelo_entidad_relacion.svg', 'Figura BDD-01. Modelo entidad-relación físico')
    guardar(doc, '04_diseno_y_diccionario_de_datos.docx')


def pruebas():
    doc = nuevo('Plan y registro de pruebas', 'PRU-01', [
        'ISO/IEC/IEEE 29119: referencia para la organización de pruebas.',
        'v2.0/web/backend/tests/; v2.0/ml/tests/; v2.0/dyslexia_app/test/.',
        'Ejecución local del 22-12-2026 sobre la línea base 2d35dff.',
    ])
    titulo(doc, '1. Objetivo, alcance y ambiente')
    parrafos(doc, 'Verificar comportamiento funcional y de integración mediante pruebas automatizadas aisladas. Estas pruebas no sustituyen ensayos en dispositivos reales, auditorías de seguridad ni validación clínica.',
             'Ambiente: estación Windows, entorno Python del backend, Flutter del proyecto; pruebas de Python con configuración de prueba. Las pruebas de TiDB se omiten cuando no se configura un esquema aislado.')
    titulo(doc, '2. Resultados de ejecución observados')
    tabla(doc, ['Conjunto', 'Comando', 'Resultado observado'], [
        ('ML y backend', 'python -m pytest ml/tests web/backend/tests -q --disable-warnings', '126 aprobadas, 4 omitidas; 19 advertencias.'),
        ('Flutter', 'flutter test --no-pub --reporter expanded', '107 pruebas aprobadas.'),
        ('API de producción', 'GET /api/health', 'Estado healthy; base conectada; modelo v5.0.0. Consulta puntual.'),
    ])
    titulo(doc, '3. Casos representativos')
    tabla(doc, ['ID', 'Caso y precondición', 'Resultado esperado', 'Fuente'], [
        ('CP-01', 'Registro con identificadores existentes', 'Rechazar duplicación sin sobrescribir credenciales.', 'test_mobile_auth.py'),
        ('CP-02', 'Acceso a perfiles de otro titular', 'No permitir la consulta.', 'test_mobile_auth.py'),
        ('CP-03', 'Código de estudiante usado o vencido', 'Rechazar el acceso.', 'test_learning.py'),
        ('CP-04', 'Entrega con modelo no disponible', 'Conservar entrega y permitir reintento.', 'test_learning.py'),
        ('CP-05', 'Finalización de juego de práctica', 'No generar resultado de predicción.', 'test_learning.py'),
        ('CP-06', 'Salir y retomar dictado', 'Volver a la ronda siguiente guardada.', 'practice_resume_test.dart'),
        ('CP-07', 'Controles en horizontal con texto ampliado', 'Permitir acceder a las opciones sin desbordamiento.', 'teacher_flow_test.dart'),
    ])
    titulo(doc, '4. Evidencias y aceptación pendientes')
    parrafos(doc, 'Los resultados anteriores corresponden a una ejecución puntual. Se deben adjuntar actas, registros de ejecución, fecha, versión y responsable de cada prueba formal.',
             'Quedan pendientes de documentar las pruebas de actualización en dispositivos Android reales, accesibilidad con usuarios, carga, restauración operativa y evaluación clínica independiente.')
    guardar(doc, '05_plan_y_resultados_de_pruebas.docx')


def implementacion():
    doc = nuevo('Implementación, integración y operación', 'IMP-01', [
        'v2.0/dyslexia_app/lib/; v2.0/web/backend/app/; v2.0/web/frontend/src/.',
        'v2.0/web/AZURE.md; .github/workflows/deploy-azure.yml.',
    ])
    titulo(doc, '1. Implementación')
    parrafos(doc, 'La interfaz Flutter organiza perfiles, cribado, práctica, resultados y seguimiento. La API Flask valida solicitudes, administra sesiones y persiste datos; el bundle de inferencia está integrado en el backend. El panel React atiende funciones administrativas.',
             'El modelo de datos escolar agrupa cuentas, espacios, alumnos, aulas, actividades, rondas, resultados y publicaciones. La fuente SQL y el diccionario deben consultarse para sus restricciones exactas.')
    titulo(doc, '2. Integración')
    tabla(doc, ['Origen y destino', 'Intercambio', 'Condición'], [
        ('Flutter → API', 'Solicitudes HTTP(S) y sesión móvil', 'La identidad procede de la sesión validada.'),
        ('Estudiante → API', 'Código y sesión de estudiante', 'El acceso se limita a una asignación.'),
        ('API → modelo', 'Demografía y rondas validadas', 'Solo el cribado solicita inferencia.'),
        ('API → TiDB', 'Consultas y transacciones MySQL/TLS', 'Persistencia remota configurada.'),
        ('Panel / app → Blob', 'Carga y descarga de APK', 'La publicación administrativa es manual.'),
        ('API → proveedor de correo', 'Código de recuperación', 'Requiere SMTP y remitente configurados.'),
    ])
    titulo(doc, '3. Despliegue y operación')
    parrafos(doc, 'GitHub Actions ejecuta pruebas de Flutter, Python y frontend; construye la imagen y despliega el backend y el panel en Azure Container Apps. La app se distribuye mediante APK firmado; su publicación en el panel es manual.',
             'El entorno de producción utiliza TiDB Cloud y Azure Blob Storage. Los parámetros y secretos se inyectan mediante configuración protegida; no se registran en esta documentación.',
             'La verificación posterior debe incluir /api/health, acceso autorizado, conexión de datos y comportamiento de la actualización. Los ensayos destructivos se reservan para ambientes aislados.')
    titulo(doc, '4. Pendientes documentales')
    parrafos(doc, 'Confirmar manualmente la versión de APK publicada y ensayar en un dispositivo Android antes de afirmar compatibilidad de actualización. Definir responsables de operación, retención y procedimiento de incidentes.')
    guardar(doc, '06_implementacion_integracion_y_operacion.docx')


DIAGRAMAS = [
    ('03_casos_uso', 'UML-01', 'Casos de uso'),
    ('04_componentes', 'UML-02', 'Componentes'),
    ('05_clases', 'UML-03', 'Clases principales'),
    ('06_secuencia_general', 'UML-04', 'Secuencia general'),
    ('07_secuencia_acceso', 'UML-05', 'Inicio de sesión'),
    ('08_secuencia_cribado', 'UML-06', 'Cribado libre'),
    ('09_secuencia_asignacion', 'UML-07', 'Actividad asignada'),
    ('10_secuencia_recuperacion', 'UML-08', 'Recuperación de contraseña'),
    ('11_actividad_cribado', 'UML-09', 'Actividad de cribado'),
    ('12_actividad_practica', 'UML-10', 'Actividad de práctica'),
    ('arquitectura_despliegue', 'ARQ-01', 'Arquitectura y despliegue'),
    ('modelo_entidad_relacion', 'BDD-01', 'Modelo entidad-relación'),
]


def diseno():
    doc = nuevo('Modelo UML y descripción de procesos', 'UML-01', [
        'OMG Unified Modeling Language 2.5.1: referencia de notación UML.',
        'v2.0/web/backend/app/models/; v2.0/web/backend/app/routes/; v2.0/dyslexia_app/lib/features/.',
    ])
    titulo(doc, '1. Propósito y perspectiva')
    parrafos(doc, 'Las vistas describen los actores, componentes y procesos principales de la línea base. Las fuentes Mermaid editables y sus versiones SVG se encuentran en documentacion/diagramas.',
             'El modelo de clases es una vista simplificada de clases relevantes del backend, no un inventario completo de los tipos Flutter ni un sustituto del modelo físico de datos.')
    titulo(doc, '2. Catálogo de figuras')
    tabla(doc, ['Figura', 'Vista', 'Fuente editable'], [
        (codigo, nombre, fuente + '.mmd') for fuente, codigo, nombre in DIAGRAMAS
    ])
    titulo(doc, '3. Reglas de interpretación')
    parrafos(doc, 'El acceso de estudiante por código autoriza una asignación concreta. La práctica no invoca el modelo. Un cribado asignado puede permanecer pendiente de evaluación tras la entrega.',
             'El código de recuperación no se reproduce en los documentos. El detalle de expiración, revocación y manejo de errores debe contrastarse con las pruebas y el código vigente.',
             'Las figuras expresan recorridos relevantes y omiten detalles de implementación para mejorar la lectura. La vigencia de cada figura debe revisarse si cambian las interfaces o los modelos.')
    for fuente, codigo, nombre in DIAGRAMAS[:10]:
        figura(doc, fuente + '.svg', f'Figura {codigo}. {nombre}')
    guardar(doc, '07_modelos_y_procesos.docx')


def memoria():
    doc = nuevo('Memoria técnica de desarrollo', 'MTD-01', [
        'ERS-01; HU-01; DAS-01; BDD-01; PRU-01; IMP-01 y UML-01.',
        'Línea base del repositorio: commit 2d35dff; observaciones del 22-12-2026.',
    ])
    titulo(doc, '1. Introducción y alcance')
    parrafos(doc, 'DyslexiaApp integra una interfaz móvil, una API de inferencia, persistencia y un panel web para apoyar la identificación orientativa de señales relacionadas con dificultades de lectura.',
             'El resultado no es diagnóstico. El modelo fue evaluado con datos Dytective, mientras que las tareas móviles requieren validación prospectiva independiente. Las cifras de pruebas de software no acreditan efectividad clínica.')
    titulo(doc, '2. Análisis y requisitos')
    parrafos(doc, 'El análisis identificó actores adultos responsables, docentes, estudiantes y administradores. La especificación ERS-01 recoge requisitos funcionales y atributos de calidad, y HU-01 vincula objetivos de usuario con criterios verificables.',
             'La matrícula en un aula organiza perfiles del titular; no demuestra acceso multi-centro. Las autorizaciones versionadas existen en el esquema, pero su captura no se documenta como funcionalidad activa.')
    titulo(doc, '3. Diseño')
    parrafos(doc, 'La arquitectura separa la interfaz Flutter, la API Flask, la inferencia y el almacenamiento. El panel React comparte despliegue con el backend en Azure Container Apps; TiDB Cloud almacena los datos remotos.',
             'El diseño físico tiene 27 tablas. La memoria de datos y el diccionario identifican claves, relaciones y restricciones. El diagrama de despliegue muestra los servicios actuales, mientras que los diagramas UML explican vistas y escenarios representativos.')
    titulo(doc, '4. Implementación e integración')
    parrafos(doc, 'El cliente conserva progreso local. En el cribado libre prepara una evaluación pendiente y envía las rondas; en una asignación el servidor guarda la entrega y puede conservarla pendiente si la inferencia no está disponible.',
             'La práctica lúdica tiene un flujo independiente y no produce predicciones. Las cuentas móviles, la sesión limitada del estudiante y el acceso administrativo se tratan por separado.')
    titulo(doc, '5. Pruebas')
    parrafos(doc, 'Se ejecutaron las pruebas disponibles de Python y Flutter sobre la línea base: 126 pruebas Python aprobadas con 4 omitidas y 107 pruebas Flutter aprobadas. El documento PRU-01 registra comandos, alcance y límites.',
             'No se atribuye a esta ejecución una prueba real de actualización Android, una auditoría externa de seguridad ni una evaluación clínica.')
    titulo(doc, '6. Despliegue')
    parrafos(doc, 'El backend y el panel se construyen y despliegan mediante GitHub Actions en Azure Container Apps. El APK firmado se prepara por separado y se publica manualmente desde el panel.',
             'El estado de salud verificado el 22-12-2026 informó conexión a base de datos y modelo v5.0.0 cargado. El estado futuro y la versión publicada del APK requieren comprobación al momento de presentar el documento.')
    titulo(doc, '7. Limitaciones y revisión')
    parrafos(doc, 'Los campos de autoría, institución, tutoría y aprobaciones quedan pendientes. La selección de metodología, periodos, cronograma y decisiones históricas requiere evidencia del autor; no se atribuye una metodología específica sin sustento.')
    guardar(doc, '08_memoria_tecnica_desarrollo.docx')


def indice():
    doc = nuevo('Índice y control documental', 'IND-01', [
        'Línea base del repositorio: commit 2d35dff.',
        'Documentos y diagramas incluidos en este directorio.',
    ])
    titulo(doc, '1. Control del conjunto')
    parrafos(doc, 'Revisión 1.1, 22 de diciembre de 2026. La revisión académica y la aprobación se registrarán en la ficha de cada documento.',
             'Los documentos recogen observaciones técnicas y no certifican conformidad con normas. Las referencias normativas se usan para organizar el contenido y deben revisarse con las fuentes oficiales aplicables.')
    titulo(doc, '2. Inventario')
    tabla(doc, ['Código', 'Documento', 'Formato editable / consulta'], [
        ('ERS-01', 'Especificación de requisitos de software', 'DOCX / PDF'),
        ('HU-01', 'Historias de usuario y trazabilidad', 'DOCX / PDF; matriz XLSX'),
        ('DAS-01', 'Descripción de arquitectura de software', 'DOCX / PDF'),
        ('BDD-01', 'Diseño de datos y diccionario', 'DOCX / PDF; diccionario XLSX'),
        ('PRU-01', 'Plan y registro de pruebas', 'DOCX / PDF; matriz XLSX'),
        ('IMP-01', 'Implementación, integración y operación', 'DOCX / PDF'),
        ('UML-01', 'Modelo UML y descripción de procesos', 'DOCX / PDF'),
        ('MTD-01', 'Memoria técnica de desarrollo', 'DOCX / PDF'),
        ('INT-01', 'Especificación de integración', 'DOCX / PDF'),
        ('DEP-01', 'Procedimiento de despliegue y operación', 'DOCX / PDF'),
        ('FIG-01…12', 'Diagramas de datos, arquitectura y procesos', 'Mermaid; SVG / PDF. Esquema físico también en DBML.'),
    ])
    titulo(doc, '3. Revisión necesaria')
    parrafos(doc, 'Revisar los requisitos con los interesados, registrar las aprobaciones y actualizar la línea base antes de su entrega. Adjuntar pruebas en dispositivos físicos y evidencia institucional cuando estén disponibles.',
             'La inferencia es orientativa y no se aporta validación clínica prospectiva de las actividades móviles. Los esquemas y diagramas deben mantenerse sincronizados con cambios futuros.')
    guardar(doc, '00_indice_y_control.docx')


def integracion():
    doc = nuevo('Especificación de integración de componentes', 'INT-01', [
        'v2.0/web/backend/app/routes/; v2.0/dyslexia_app/lib/data/services/; v2.0/web/AZURE.md.',
        'v2.0/web/backend/tests/test_learning.py y test_mobile_auth.py.',
    ])
    titulo(doc, '1. Objetivo y límites')
    parrafos(doc, 'Definir los puntos de interacción observados entre los componentes, sus actores, contratos y respuestas ante indisponibilidad. Los contratos HTTP completos deben verificarse en las rutas y pruebas del backend.')
    titulo(doc, '2. Contratos por interfaz')
    tabla(doc, ['ID', 'Interfaz y operación', 'Entrada / salida', 'Validación o fallo'], [
        ('IF-01', 'App → API: autenticación', 'POST /api/auth/register, /login y /refresh; JSON.', 'El backend valida credenciales; la app conserva la sesión mediante almacenamiento seguro.'),
        ('IF-02', 'App → API: perfiles', 'GET/POST /api/mobile/children y operaciones por identificador.', 'Se aplica la identidad del titular autenticado.'),
        ('IF-03', 'App → API: cribado', 'POST /api/activities/rounds/evaluate con demografía y rondas.', 'Se valida el perfil y la entrada; un fallo conserva el pendiente local.'),
        ('IF-04', 'Responsable → API: asignación', 'POST /api/learning/students/{id}/assignments.', 'La solicitud se asocia a un perfil del responsable.'),
        ('IF-05', 'Estudiante → API: acceso y progreso', 'POST /api/student/access; PUT /api/student/progress; POST /api/student/submit.', 'Sesión limitada; rondas sincronizadas no se modifican.'),
        ('IF-06', 'API → modelo', 'Características derivadas de las rondas válidas.', 'Modelo cargado v5.0.0; respuesta orientativa.'),
        ('IF-07', 'API → TiDB', 'Operaciones relacionales mediante SQLAlchemy.', 'Canal TLS; sin conexión no se confirma la operación remota.'),
        ('IF-08', 'API → SMTP', 'Correo con código de recuperación de un solo uso.', 'Servicio y credenciales configurados en el servidor; sin ellos se comunica indisponibilidad.'),
        ('IF-09', 'Panel / app → APK', 'Carga verificada, publicación y descarga.', 'La publicación requiere acción administrativa y la firma se verifica.'),
    ])
    titulo(doc, '3. Secuencias y manejo de errores')
    parrafos(doc, 'Consultar UML-04 a UML-08 para los intercambios representativos. En una práctica libre no hay petición de predicción; los juegos y el cribado mantienen finalidades distintas.',
             'Si falla la evaluación de un cribado libre, el cliente conserva un pendiente. Para un cribado asignado entregado, las rondas se conservan en el servidor y el responsable puede volver a solicitar la evaluación.',
             'La recuperación devuelve una respuesta genérica para evitar confirmar la existencia de correos. La disponibilidad del proveedor no garantiza la entrega en la bandeja principal.')
    titulo(doc, '4. Verificación')
    parrafos(doc, 'Las pruebas de contrato e integración están en test_mobile_auth.py, test_learning.py, test_api.py, screening_contract_test.dart y student_activity_repository_test.dart. Los resultados de la ejecución local se registran en PRU-01.')
    guardar(doc, '09_especificacion_de_integracion.docx')


def despliegue():
    doc = nuevo('Procedimiento de despliegue y operación', 'DEP-01', [
        'v2.0/Dockerfile.azure; .github/workflows/deploy-azure.yml.',
        'v2.0/web/AZURE.md; v2.0/web/backend/DATABASE.md; v2.0/scripts/generar-apk-publicacion.ps1.',
    ])
    titulo(doc, '1. Ambiente y prerrequisitos')
    parrafos(doc, 'El entorno examinado utiliza Azure Container Apps en Canadá Central para API y panel, Azure Container Registry para la imagen, TiDB Cloud con TLS y almacenamiento de objetos para el APK. La infraestructura exacta puede cambiar y debe confirmarse antes de cada intervención.',
             'Se requieren permisos de despliegue, parámetros de conexión, modelo v5.0.0 y configuración de servicios externos. Los secretos, certificados privados y contraseñas no se incluyen en este documento.')
    titulo(doc, '2. Procedimiento de backend y panel')
    for paso in [
        'Verificar la línea base y la configuración del entorno, así como la disponibilidad de la base de datos.',
        'Ejecutar las pruebas de Flutter, backend, modelo y frontend indicadas por el flujo de integración.',
        'Construir la imagen y publicarla en el registro; desplegarla en Azure Container Apps mediante el flujo autorizado.',
        'Comprobar /api/health, la conectividad de TiDB, la versión cargada del modelo y la carga del panel.',
        'Registrar versión, fecha, responsable y resultado; mantenerlos pendientes si no existe acta aprobada.',
    ]:
        doc.add_paragraph(paso, style='List Number')
    titulo(doc, '3. Publicación Android')
    parrafos(doc, 'La compilación de distribución usa una firma configurada localmente y versionCode creciente. El script de publicación genera un APK universal, verifica la firma y conserva una copia histórica.',
             'La carga, verificación y publicación en el panel son operaciones administrativas separadas. Android solicita la confirmación de instalación. No se afirma que una compilación esté publicada sin verificar el canal activo.')
    titulo(doc, '4. Operación y contingencia')
    parrafos(doc, 'Los errores de correo, voz o almacenamiento externo deben notificarse sin exponer credenciales. Las pruebas destructivas y las pruebas de recuperación se realizan en un entorno aislado.',
             'La restauración de datos y los procedimientos ante incidentes requieren un plan operativo y evidencia de ensayo. La eliminación de datos locales de un dispositivo desconectado no puede asegurarse remotamente de forma inmediata.')
    guardar(doc, '10_despliegue_y_operacion.docx')


def libro():
    wb = Workbook()
    ws = wb.active
    ws.title = 'Trazabilidad'
    ws.append(['Historia', 'Actor', 'Objetivo', 'Requisitos', 'Criterio de aceptación', 'Evidencia orientativa', 'Estado'])
    for ident, actor, accion, beneficio, req, aceptacion in HISTORIAS:
        fuentes = '; '.join(row[3] for row in RF if row[0] in req)
        ws.append([ident, actor, accion, req, aceptacion, fuentes, 'Revisión pendiente'])
    r = wb.create_sheet('Requisitos funcionales')
    r.append(['ID', 'Nombre', 'Descripción', 'Fuente', 'Prioridad'])
    for row in RF:
        r.append([*row, PRIORIDAD_REQUISITOS])
    n = wb.create_sheet('No funcionales')
    n.append(['ID', 'Atributo', 'Descripción', 'Evidencia y límite', 'Prioridad'])
    for row in RNF:
        n.append([*row, PRIORIDAD_REQUISITOS])
    casos = wb.create_sheet('Casos de prueba')
    casos.append(['ID', 'Caso', 'Precondición / entrada', 'Resultado esperado', 'Evidencia existente', 'Resultado formal'])
    for row in [
        ('CP-01', 'Registro duplicado', 'Cuenta ya registrada', 'Rechazar sin sobrescribir', 'test_mobile_auth.py', 'Pendiente de acta'),
        ('CP-02', 'Aislamiento entre titulares', 'Dos cuentas con perfiles distintos', 'Denegar perfiles ajenos', 'test_mobile_auth.py', 'Pendiente de acta'),
        ('CP-03', 'Código de estudiante vencido', 'Asignación con código expirado', 'Rechazar el acceso', 'test_learning.py', 'Pendiente de acta'),
        ('CP-04', 'Modelo no disponible', 'Cribado asignado entregado', 'Mantener resultado pendiente y permitir reintento', 'test_learning.py', 'Pendiente de acta'),
        ('CP-05', 'Juego de práctica', 'Asignación lúdica completada', 'No crear resultado de predicción', 'test_learning.py', 'Pendiente de acta'),
        ('CP-06', 'Reanudar dictado', 'Una ronda guardada', 'Continuar en la siguiente ronda', 'practice_resume_test.dart', 'Pendiente de acta'),
        ('CP-07', 'Cabecera en horizontal', 'Celular y texto ampliado', 'Controles accesibles sin desbordamiento', 'teacher_flow_test.dart', 'Pendiente de acta'),
        ('CP-08', 'Actualizar APK en Android', 'Dispositivo real con versión anterior firmada', 'Conservar instalación y datos', 'No se adjunta evidencia', 'Pendiente'),
    ]:
        casos.append(list(row))
    formato(wb, 'Matriz de trazabilidad de requisitos')
    destino = MATRICES / 'trazabilidad_requisitos' / 'trazabilidad_requisitos.xlsx'
    destino.parent.mkdir(parents=True, exist_ok=True)
    wb.save(destino)


def diccionario():
    sql = (ROOT / 'v2.0/web/backend/migraciones/esquema_escolar.sql').read_text(encoding='utf-8')
    tablas = list(re.finditer(r'CREATE TABLE `([^`]+)` \((.*?)\n\) DEFAULT', sql, re.S))
    wb = Workbook()
    campos = wb.active
    campos.title = 'Campos'
    campos.append(['Tabla', 'Campo', 'Descripción', 'Definición SQL', 'Obligatorio', 'Clave primaria', 'Observaciones'])
    relaciones = wb.create_sheet('Relaciones')
    relaciones.append(['Tabla origen', 'Definición de relación', 'Continuación o restricción'])
    entidades = wb.create_sheet('Entidades')
    entidades.append(['Tabla', 'Descripción funcional', 'Estado'])
    descripciones = {
        'cuentas': 'Identidades de adultos y credenciales de acceso.',
        'sesiones_acceso': 'Sesiones de acceso de cuentas adultas.',
        'recuperaciones_contrasena': 'Solicitudes temporales de recuperación de acceso.',
        'espacios': 'Ámbitos personales o escolares para organizar información.',
        'membresias_espacio': 'Vínculos y roles de cuentas dentro de espacios.',
        'alumnos': 'Perfiles de alumnado en un espacio.',
        'aulas': 'Grupos o aulas asociados a un espacio.',
        'matriculas_aula': 'Vinculación temporal entre alumnado y aulas.',
        'permisos_alumno': 'Estructura de permisos específicos sobre un alumno.',
        'versiones_documento_legal': 'Textos legales identificados por tipo y versión.',
        'aceptaciones_terminos': 'Registro de aceptación de una versión legal.',
        'autorizaciones_alumno': 'Estructura de autorizaciones por alumno y finalidad.',
        'versiones_actividad': 'Catálogo y versión de las actividades.',
        'tareas_version_actividad': 'Tareas asociadas a una versión de actividad.',
        'sesiones_actividad': 'Intentos de actividad y contexto de realización.',
        'rondas_sesion': 'Métricas de las rondas de una sesión.',
        'trabajos_cribado': 'Estado de los trabajos de evaluación de cribado.',
        'versiones_modelo': 'Identificación de versiones del modelo de inferencia.',
        'resultados_cribado': 'Resultado orientativo vinculado a una sesión.',
        'eventos_auditoria': 'Estructura de eventos de auditoría por espacio.',
        'asignaciones_actividad': 'Actividades asignadas y avance del alumno.',
        'rondas_asignacion': 'Rondas registradas para una asignación en curso.',
        'codigos_acceso_alumno': 'Códigos temporales asociados a asignaciones.',
        'sesiones_acceso_alumno': 'Sesiones temporales de estudiante por asignación.',
        'limites_codigo_alumno': 'Control de intentos de acceso por código.',
        'publicaciones_apk': 'Metadatos de versiones Android cargadas.',
        'canales_apk': 'Vínculo entre canal y versión Android publicada.',
    }
    significados = {
        'id_espacio': 'Identificador del espacio al que pertenece el registro.',
        'id_cuenta': 'Identificador de la cuenta asociada.',
        'id_alumno': 'Identificador del perfil del alumno asociado.',
        'id_aula': 'Identificador del aula asociada.',
        'id_asignacion': 'Identificador de la asignación de actividad.',
        'id_sesion_actividad': 'Identificador de la sesión de actividad.',
        'id_version_actividad': 'Identificador de la versión del protocolo de actividad.',
        'id_version_modelo': 'Identificador de la versión del modelo utilizado.',
        'id_version_documento': 'Identificador de la versión del documento legal.',
        'id_autorizacion': 'Identificador de la autorización asociada.',
        'id_titular_app': 'Identificador del titular del perfil en la app.',
        'id_dispositivo': 'Identificador del perfil utilizado para sincronización.',
        'nombre_visible': 'Nombre visible de la cuenta.',
        'nombre_uso': 'Nombre de uso del perfil del alumno.',
        'edad_declarada': 'Edad informada; no implica una fecha de nacimiento verificada.',
        'fecha_nacimiento': 'Fecha de nacimiento informada, cuando esté disponible.',
        'genero_informado': 'Género informado en el perfil.',
        'espanol_lengua_materna': 'Indica si el español es lengua materna.',
        'habla_otro_idioma': 'Indica si se informa otro idioma.',
        'consentimiento_historico': 'Indicador histórico; no acredita autorización versionada.',
        'resumen_contrasena': 'Resumen de verificación de la contraseña; no es una contraseña en claro.',
        'huella_acceso': 'Huella del token de acceso, no el token en claro.',
        'huella_renovacion': 'Huella del token de renovación, no el token en claro.',
        'huella_codigo': 'Huella del código asociado al procedimiento.',
        'huella_sesion': 'Huella del token de la sesión de estudiante.',
        'puntuacion_riesgo': 'Puntuación orientativa de riesgo en escala de 0 a 1.',
        'alerta_orientativa': 'Indicador booleano de la alerta orientativa.',
        'umbral_aplicado': 'Umbral de decisión, cuando consta en el registro.',
        'confianza': 'Valor de confianza expuesto por el resultado.',
        'nivel_riesgo': 'Clasificación textual del nivel de riesgo orientativo.',
        'rondas_esperadas': 'Cantidad de rondas previstas para la actividad.',
        'rondas_completadas': 'Cantidad de rondas completadas en la asignación.',
        'numero_ronda': 'Posición ordinal de la ronda.',
        'toques': 'Cantidad de interacciones registradas en la ronda.',
        'aciertos': 'Cantidad de respuestas correctas registradas.',
        'errores': 'Cantidad de respuestas incorrectas registradas.',
        'contexto_demografico': 'Datos demográficos asociados al momento de la asignación.',
        'detalles': 'Datos complementarios del resultado en formato JSON.',
        'metricas': 'Métricas registradas para la ronda, en formato JSON.',
        'vence_en': 'Fecha y hora hasta la que el registro es válido.',
        'usada_en': 'Fecha y hora de utilización, si corresponde.',
        'revocada_en': 'Fecha y hora de revocación, si corresponde.',
        'cerrado_en': 'Fecha y hora de cierre, si corresponde.',
        'sha256': 'Huella SHA-256 del archivo asociado.',
        'codigo_version': 'Código numérico de versión de la aplicación Android.',
        'nombre_version': 'Nombre visible de la versión de la aplicación Android.',
    }
    for match in tablas:
        nombre, cuerpo = match.groups()
        entidades.append([nombre, descripciones[nombre],
                          'Estructura instalada; funcionalidad versionada pendiente' if nombre in
                          {'versiones_documento_legal', 'aceptaciones_terminos', 'autorizaciones_alumno', 'permisos_alumno'}
                          else 'Verificar uso y reglas en el backend'])
        pk_match = re.search(r'PRIMARY KEY \(([^)]+)\)', cuerpo)
        pk = set(re.findall(r'`([^`]+)`', pk_match.group(1))) if pk_match else set()
        lines = cuerpo.splitlines()
        for index, line in enumerate(lines):
            campo = re.match(r'\s*`([^`]+)`\s+(.+)', line)
            if campo:
                nombre_campo, definicion = campo.groups()
                definicion = definicion.rstrip(',')
                descripcion = significados.get(nombre_campo)
                if descripcion is None:
                    etiqueta = nombre_campo.replace('_', ' ')
                    descripcion = f'Campo «{etiqueta}» de la entidad {nombre}; consultar el tipo y las restricciones SQL.'
                nota = 'Revisar reglas de negocio y disponibilidad en la aplicación.'
                campos.append([nombre, nombre_campo, descripcion, definicion, 'Sí' if 'NOT NULL' in definicion or nombre_campo in pk or 'PRIMARY KEY' in definicion else 'No',
                               'Sí' if nombre_campo in pk or 'PRIMARY KEY' in definicion else 'No',
                               nota])
            if 'FOREIGN KEY' in line:
                siguiente = lines[index + 1].strip().rstrip(',') if 'REFERENCES' not in line and index + 1 < len(lines) else ''
                relaciones.append([nombre, line.strip().rstrip(','), siguiente])
    assert campos.max_row > 200 and relaciones.max_row == 40
    formato(wb, 'Diccionario de datos')
    destino = MATRICES / 'diccionario_datos' / 'diccionario_datos.xlsx'
    destino.parent.mkdir(parents=True, exist_ok=True)
    wb.save(destino)


def formato(wb, nombre):
    cabecera = PatternFill('solid', fgColor='E6E6E6')
    for ws in wb:
        ws.freeze_panes = 'B2'
        ws.auto_filter.ref = ws.dimensions
        ws.print_title_rows = '1:1'
        ws.oddHeader.center.text = f'DyslexiaApp — {nombre}'
        ws.oddHeader.right.text = 'Rev. 1.1'
        ws.oddFooter.right.text = 'Pág. &P'
        for cell in ws[1]:
            cell.fill = cabecera
            cell.font = Font(name='Arial', size=10, color='000000', bold=True)
            cell.alignment = Alignment(wrap_text=True, vertical='top')
        for col in ws.columns:
            letra = col[0].column_letter
            ws.column_dimensions[letra].width = min(max(max(len(str(c.value or '')) for c in col) + 2, 16), 64)
        for row in ws.iter_rows(min_row=2):
            for cell in row:
                cell.font = Font(name='Arial', size=10, color='000000')
                cell.alignment = Alignment(wrap_text=True, vertical='top')
    hojas = wb.sheetnames
    ficha = wb.create_sheet('Ficha del documento', 0)
    ficha.sheet_view.showGridLines = False
    ficha.append([nombre])
    ficha.merge_cells('A1:D1')
    ficha.append(['Proyecto: DyslexiaApp'])
    ficha.append([])
    ficha.append(['Ficha del documento'])
    ficha.append(['Fecha', 'Revisión', 'Autor', 'Verificado dep. calidad.'])
    ficha.append([FECHA.strftime('%d/%m/%Y'), '1.1', 'Equipo del proyecto DyslexiaApp', 'Pendiente de firma o sello'])
    ficha.append([])
    ficha.append(['Documento validado por las partes en fecha: pendiente.'])
    ficha.merge_cells('A8:D8')
    ficha.append(['Por el cliente', None, 'Por la empresa suministradora'])
    ficha.merge_cells('A9:B9')
    ficha.merge_cells('C9:D9')
    ficha.append(['Fdo. D./Dña.: pendiente', None, 'Fdo. D./Dña.: pendiente'])
    ficha.merge_cells('A10:B10')
    ficha.merge_cells('C10:D10')
    ficha.append([])
    ficha.append(['Contenido'])
    for hoja in hojas:
        ficha.append([hoja])
    for columna, ancho in zip('ABCD', (24, 12, 32, 32)):
        ficha.column_dimensions[columna].width = ancho
    for fila in ficha.iter_rows():
        for celda in fila:
            celda.font = Font(name='Arial', size=15 if celda.row in (1, 4, 12) else 10,
                              bold=celda.row in (1, 4, 5, 9, 12), color='000000')
            if celda.row in (5, 6, 9, 10):
                borde = Side(style='thin', color='000000')
                celda.border = Border(top=borde, bottom=borde, left=borde, right=borde)
                if celda.row in (5, 9):
                    celda.fill = cabecera
    ficha.row_dimensions[1].height = 22
    wb.active = 0


def main():
    (OUT / 'documentos').mkdir(parents=True, exist_ok=True)
    MATRICES.mkdir(parents=True, exist_ok=True)
    requisitos()
    historias()
    arquitectura()
    datos()
    pruebas()
    implementacion()
    diseno()
    memoria()
    integracion()
    despliegue()
    indice()
    if os.environ.get('DYSLEXIA_DOCS'):
        for fuente, codigo, nombre in DIAGRAMAS:
            horizontal = fuente not in {'11_actividad_cribado', '12_actividad_practica'}
            doc = nuevo(nombre, codigo, [f'Fuente gráfica: diagramas/{fuente}/{fuente}.mmd.'],
                        diagrama=True, horizontal=horizontal)
            doc.add_heading(f'1. {nombre}', level=1)
            if fuente == 'modelo_entidad_relacion':
                doc.add_paragraph('Vista de claves y relaciones. El diccionario y el archivo DBML detallan los demás atributos y restricciones.')
            guardar(doc, f'figuras/{fuente}.docx')
    if not os.environ.get('DYSLEXIA_DOCS') or os.environ.get('DYSLEXIA_MATRICES'):
        libro()
        diccionario()
    print('Generados once documentos DOCX.')


if __name__ == '__main__':
    main()
