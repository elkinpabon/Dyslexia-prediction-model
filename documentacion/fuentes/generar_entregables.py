"""Genera los primeros entregables formales desde fuentes verificables del repositorio."""

from datetime import date
import io
from pathlib import Path
import re

from docx import Document
from docx.enum.section import WD_SECTION
from docx.shared import Cm, Pt, RGBColor
from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
import pymupdf as fitz

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'documentacion'
FECHA = date(2026, 12, 22)


def titulo(doc, texto):
    doc.add_heading(texto, level=1)


def parrafos(doc, *items):
    for item in items:
        doc.add_paragraph(item)


def tabla(doc, encabezados, filas):
    t = doc.add_table(rows=1, cols=len(encabezados))
    t.style = 'Table Grid'
    for celda, valor in zip(t.rows[0].cells, encabezados):
        celda.text = str(valor)
    for fila in filas:
        for celda, valor in zip(t.add_row().cells, fila):
            celda.text = str(valor)


def nuevo(nombre, codigo, referencias):
    doc = Document()
    sec = doc.sections[0]
    sec.top_margin = sec.bottom_margin = Cm(2.5)
    sec.left_margin = Cm(3)
    sec.right_margin = Cm(2.5)
    normal = doc.styles['Normal']
    normal.font.name = 'Arial'
    normal.font.size = Pt(10)
    normal.paragraph_format.space_after = Pt(7)
    for nivel in ('Title', 'Heading 1', 'Heading 2'):
        doc.styles[nivel].font.name = 'Arial'
        doc.styles[nivel].font.color.rgb = RGBColor.from_string('1C3557')
    doc.add_heading('DyslexiaApp', 0)
    doc.add_heading(nombre, 0)
    doc.add_paragraph('Documento de ingeniería de software')
    tabla(doc, ['Identificación', 'Valor'], [
        ('Código', codigo), ('Versión', '1.0 — borrador técnico'),
        ('Fecha de elaboración', FECHA.isoformat()),
        ('Estado', 'Pendiente de revisión académica y aprobación'),
        ('Autor, institución y aprobaciones', 'Pendiente de completar por el autor'),
        ('Línea base de referencia', 'Repositorio, commit 2d35dff'),
    ])
    titulo(doc, 'Control y propósito')
    parrafos(doc, 'Este documento describe la línea base examinada y debe revisarse frente a cualquier cambio posterior. Las decisiones, resultados y evidencias sin confirmación se identifican expresamente; no constituye una certificación de cumplimiento normativo.')
    titulo(doc, 'Fuentes de referencia')
    for ref in referencias:
        doc.add_paragraph(ref, style='List Bullet')
    doc.add_page_break()
    return doc


def guardar(doc, nombre):
    destino = OUT / 'documentos' / nombre
    destino.parent.mkdir(parents=True, exist_ok=True)
    doc.save(destino)


def figura(doc, nombre, pie):
    ruta = OUT / 'diagramas' / nombre
    if not ruta.is_file():
        raise FileNotFoundError(ruta)
    doc.add_page_break()
    doc.add_heading(pie, level=1)
    with fitz.open(stream=ruta.read_bytes(), filetype='svg') as imagen:
        pagina = imagen[0]
        escala = min(2, 3600 / max(pagina.rect.width, pagina.rect.height))
        png = pagina.get_pixmap(matrix=fitz.Matrix(escala, escala), alpha=False).tobytes('png')
        ancho = min(15.0, 17.5 * pagina.rect.width / pagina.rect.height)
    doc.add_picture(io.BytesIO(png), width=Cm(ancho))
    doc.add_paragraph(
        'Figura de referencia. La versión vectorial independiente permite ampliar y consultar los detalles.',
        style='Caption',
    )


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


def requisitos():
    doc = nuevo('Especificación de requisitos de software', 'ERS-01', [
        'IEEE Std 830-1998: referencia histórica de estructura para especificaciones de requisitos.',
        'ISO/IEC/IEEE 29148: referencia posterior de ingeniería de requisitos.',
        'README.md; v2.0/web/backend/app/routes/; v2.0/dyslexia_app/lib/.',
    ])
    titulo(doc, '1. Introducción')
    parrafos(doc, 'Propósito: establecer una línea base verificable de los servicios efectivamente identificados en DyslexiaApp. Alcance: app Flutter, API Flask, panel React, modelo de inferencia y persistencia asociada.',
             'Destinatarios: responsables del proyecto, revisores académicos, equipo de desarrollo y pruebas. La información personal y las credenciales quedan fuera del alcance documental.')
    titulo(doc, '2. Descripción general')
    parrafos(doc, 'El adulto crea perfiles y selecciona actividades. Un docente puede gestionar aulas y asignar actividades. El estudiante accede mediante código. El administrador gestiona el panel y las publicaciones Android.',
             'La práctica es independiente del cribado y no genera predicción. El resultado es orientativo; no confirma ni descarta dislexia. Las 32 tareas móviles requieren validación prospectiva independiente.',
             'Dependencias: servicio de API y base de datos, modelo v5.0.0, correo SMTP configurado, almacenamiento de APK y servicio de voz cuando corresponda.')
    titulo(doc, '3. Requisitos funcionales')
    tabla(doc, ['ID', 'Requisito', 'Descripción verificable', 'Evidencia'], RF)
    titulo(doc, '4. Requisitos no funcionales')
    tabla(doc, ['ID', 'Atributo', 'Requisito', 'Verificación / límite'], RNF)
    titulo(doc, '5. Interfaces y restricciones')
    parrafos(doc, 'La aplicación y el panel se comunican con la API mediante HTTP(S); el panel y las cuentas móviles tienen mecanismos de autorización separados. El acceso por código no otorga permisos de adulto.',
             'Los dispositivos móviles usan almacenamiento local; los datos sincronizados se gestionan en TiDB. El servicio de voz y el correo dependen de proveedores externos. La publicación del APK es manual.',
             'Las autorizaciones legales versionadas y la colaboración entre centros figuran en el modelo de datos, pero no se presentan como funcionalidades activas de la app.')
    titulo(doc, '6. Trazabilidad y aprobación')
    parrafos(doc, 'La matriz de trazabilidad acompaña este documento en formato XLSX. La aprobación, prioridad definitiva y aceptación de interesados quedan pendientes de revisión humana.')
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
             'Figura ARQ-01: diagramas/arquitectura_despliegue.svg. La figura representa la disposición observada; su vigencia debe reconfirmarse antes de presentar la tesis.')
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
             'Figura BDD-01: diagramas/modelo_entidad_relacion.svg. La fuente editable está en diagramas/modelo_entidad_relacion.dbml. El diccionario de campos se entrega como diccionario_datos.xlsx.',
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


def diseno():
    doc = nuevo('Modelo UML y descripción de procesos', 'UML-01', [
        'OMG Unified Modeling Language 2.5.1: referencia de notación UML.',
        'v2.0/web/backend/app/models/; v2.0/web/backend/app/routes/; v2.0/dyslexia_app/lib/features/.',
    ])
    titulo(doc, '1. Propósito y perspectiva')
    parrafos(doc, 'Las vistas describen los actores, componentes y procesos principales de la línea base. Las fuentes PlantUML están en documentacion/diagramas y las versiones SVG son las figuras exportadas para su revisión.',
             'El modelo de clases es una vista simplificada de clases relevantes del backend, no un inventario completo de los tipos Flutter ni un sustituto del modelo físico de datos.')
    titulo(doc, '2. Catálogo de figuras')
    tabla(doc, ['Figura', 'Vista', 'Fuente editable'], [
        ('UML-01', 'Casos de uso', '03_casos_uso.puml'),
        ('UML-02', 'Componentes', '04_componentes.puml'),
        ('UML-03', 'Clases principales', '05_clases.puml'),
        ('UML-04', 'Secuencia general', '06_secuencia_general.puml'),
        ('UML-05', 'Inicio de sesión', '07_secuencia_acceso.puml'),
        ('UML-06', 'Cribado libre', '08_secuencia_cribado.puml'),
        ('UML-07', 'Actividad asignada', '09_secuencia_asignacion.puml'),
        ('UML-08', 'Recuperación de contraseña', '10_secuencia_recuperacion.puml'),
        ('UML-09', 'Actividad: cribado', '11_actividad_cribado.puml'),
        ('UML-10', 'Actividad: práctica', '12_actividad_practica.puml'),
        ('ARQ-01', 'Arquitectura y despliegue', '../fuentes/arquitectura.dot'),
        ('BDD-01', 'Modelo entidad-relación', 'modelo_entidad_relacion.dbml'),
    ])
    titulo(doc, '3. Reglas de interpretación')
    parrafos(doc, 'El acceso de estudiante por código autoriza una asignación concreta. La práctica no invoca el modelo. Un cribado asignado puede permanecer pendiente de evaluación tras la entrega.',
             'El código de recuperación no se reproduce en los documentos. El detalle de expiración, revocación y manejo de errores debe contrastarse con las pruebas y el código vigente.',
             'Las figuras expresan recorridos relevantes y omiten detalles de implementación para mejorar la lectura. La vigencia de cada figura debe revisarse si cambian las interfaces o los modelos.')
    for numero, nombre, descripcion in [
        ('01', '03_casos_uso.svg', 'Casos de uso'),
        ('02', '04_componentes.svg', 'Componentes'),
        ('03', '05_clases.svg', 'Clases principales'),
        ('04', '06_secuencia_general.svg', 'Secuencia general'),
        ('05', '07_secuencia_acceso.svg', 'Inicio de sesión'),
        ('06', '08_secuencia_cribado.svg', 'Cribado libre'),
        ('07', '09_secuencia_asignacion.svg', 'Actividad asignada'),
        ('08', '10_secuencia_recuperacion.svg', 'Recuperación de contraseña'),
        ('09', '11_actividad_cribado.svg', 'Actividad de cribado'),
        ('10', '12_actividad_practica.svg', 'Actividad de práctica'),
    ]:
        figura(doc, nombre, f'Figura UML-{numero}. {descripcion}')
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
    parrafos(doc, 'Versión 1.0 de trabajo; elaborada el 22 de diciembre de 2026. Autores institucionales, revisores, firmas y aprobación: pendientes de completar y validar por el responsable.',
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
        ('FIG-01…12', 'Diagramas de datos, arquitectura y procesos', 'DBML/DOT/PlantUML; SVG / PDF'),
    ])
    titulo(doc, '3. Revisión necesaria')
    parrafos(doc, 'Revisar los requisitos con los interesados, completar prioridades y aprobaciones, y actualizar la línea base antes de su entrega. Adjuntar pruebas en dispositivos físicos y evidencia institucional cuando estén disponibles.',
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
    r.append(['ID', 'Nombre', 'Descripción', 'Fuente'])
    for row in RF:
        r.append(list(row))
    n = wb.create_sheet('No funcionales')
    n.append(['ID', 'Atributo', 'Descripción', 'Evidencia y límite'])
    for row in RNF:
        n.append(list(row))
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
    formato(wb)
    wb.save(OUT / 'matrices' / 'trazabilidad_requisitos.xlsx')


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
    formato(wb)
    wb.save(OUT / 'matrices' / 'diccionario_datos.xlsx')


def formato(wb):
    for ws in wb:
        ws.freeze_panes = 'B2'
        ws.auto_filter.ref = ws.dimensions
        for cell in ws[1]:
            cell.fill = PatternFill('solid', fgColor='1C3557')
            cell.font = Font(color='FFFFFF', bold=True)
            cell.alignment = Alignment(wrap_text=True, vertical='top')
        for col in ws.columns:
            letra = col[0].column_letter
            ws.column_dimensions[letra].width = min(max(max(len(str(c.value or '')) for c in col) + 2, 16), 64)
        for row in ws.iter_rows(min_row=2):
            for cell in row:
                cell.alignment = Alignment(wrap_text=True, vertical='top')


def main():
    (OUT / 'documentos').mkdir(parents=True, exist_ok=True)
    (OUT / 'matrices').mkdir(parents=True, exist_ok=True)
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
    libro()
    diccionario()
    print('Generados once documentos DOCX y dos matrices XLSX.')


if __name__ == '__main__':
    main()
