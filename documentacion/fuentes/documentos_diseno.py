"""Documentos de diseño: arquitectura (DAS-01), datos (BDD-01) y modelos UML (UML-01)."""

from datos import GRUPOS, leer_esquema
from docx_base import Documento
from rutas import DIAGRAMAS, DOCUMENTOS, diagrama

DIAGRAMAS_UML = [
    ('UML-01', 'Casos de uso', '03_casos_uso', 'Diagrama general y 13 diagramas individuales; se detallan en CU-01.'),
    ('UML-02', 'Componentes', '04_componentes', 'Partes del sistema y sus conexiones.'),
    ('UML-03', 'Clases', '05_clases', 'Clases del dominio que el servicio guarda en la base de datos.'),
    ('UML-04', 'Secuencia general', '06_secuencia_general', 'Recorrido completo: acceso, actividad y consulta.'),
    ('UML-05', 'Secuencia de acceso', '07_secuencia_acceso', 'Inicio, renovación y cierre de la sesión.'),
    ('UML-06', 'Secuencia del cribado', '08_secuencia_cribado', 'Aplicación de la prueba y cálculo del resultado.'),
    ('UML-07', 'Secuencia de la asignación', '09_secuencia_asignacion', 'Asignación, código, avance y entrega.'),
    ('UML-08', 'Secuencia de recuperación', '10_secuencia_recuperacion', 'Restablecimiento de la contraseña.'),
    ('UML-09', 'Actividad del cribado', '11_actividad_cribado', 'Decisiones del flujo de la prueba.'),
    ('UML-10', 'Actividad de la práctica', '12_actividad_practica', 'Decisiones del flujo de un juego.'),
    ('UML-11', 'Estados de la asignación', '13_estados_asignacion', 'Ciclo de vida de una actividad asignada.'),
    ('ARQ-01', 'Despliegue', 'arquitectura_despliegue', 'Nodos en que se ejecuta cada componente.'),
    ('BDD-01', 'Entidad-relación', 'modelo_entidad_relacion', 'Las 27 tablas del esquema y sus relaciones.'),
]


def arquitectura():
    d = Documento('DAS-01', 'Descripción de la arquitectura',
                  'Presenta los componentes del sistema, la organización del código, el despliegue y las decisiones de '
                  'diseño con sus consecuencias.')
    d.h1('1. Partes interesadas')
    d.tabla(['Interesado', 'Qué necesita', 'Cómo lo atiende la arquitectura'], [
        ('Adulto responsable', 'Que los resultados de los niños sean privados y no se pierdan.',
         'Sesión obligatoria, datos entregados solo al titular y copia local de perfiles y resultados.'),
        ('Docente', 'Aplicar actividades a un grupo sin compartir su cuenta.',
         'Aulas, asignaciones con código de un solo uso y tablero de seguimiento.'),
        ('Estudiante', 'Tareas claras y no repetir lo que ya hizo.',
         'Instrucciones leídas en voz alta y guardado tras cada tarea o ronda.'),
        ('Equipo de desarrollo', 'Cambiar el modelo o una función sin romper el resto.',
         'Modelo versionado dentro del servicio, código por funcionalidades e integración continua.'),
    ], anchos=(3.2, 5.4, 7.4), titulo='Partes interesadas')
    d.h1('2. Vista de componentes')
    d.p('El sistema sigue una arquitectura cliente-servidor de tres capas. La aplicación se ocupa de la interacción y '
        'no contiene el modelo. El servicio valida, calcula y guarda. La base de datos central conserva la información '
        'de todas las cuentas.')
    d.tabla(['Componente', 'Tecnología', 'Responsabilidad', 'Se comunica con'], [
        ('Aplicación', 'Flutter 3.35, Dart 3.9', 'Pantallas, tareas, juegos, avance local, resultados e informe PDF.',
         'Servicio web, por HTTPS'),
        ('SQLite local', 'sqflite', 'Copia de perfiles y resultados, y pruebas en espera.', 'Aplicación'),
        ('Almacenamiento seguro', 'flutter_secure_storage', 'Testigos de la sesión del adulto y del estudiante.', 'Aplicación'),
        ('Cuentas, sesiones y perfiles', 'Flask · `routes/mobile.py`', 'Registro, acceso, recuperación, perfiles e historial.',
         'TiDB Cloud y servicio de correo'),
        ('Aulas y asignaciones', 'Flask · `routes/learning.py`', 'Aulas, asignaciones, códigos, avance y entrega.',
         'TiDB Cloud y evaluación'),
        ('Evaluación del cribado', 'Flask · `routes/api.py` y `ml_core`', 'Validación de las 32 rondas, variables e inferencia.',
         'Modelo y TiDB Cloud'),
        ('Síntesis de voz', 'Flask · `routes/speech.py`', 'Audio de instrucciones y estímulos, con caché.', 'ElevenLabs'),
        ('Modelo de cribado', 'scikit-learn 1.7 · paquete 5.0.0', 'Probabilidad calibrada de riesgo.', 'Evaluación'),
        ('Base de datos central', 'TiDB Cloud (MySQL)', 'Persistencia de las 27 tablas.', 'Servicio web, con TLS'),
    ], anchos=(3.4, 3.6, 5.4, 3.6), tam=8.5, titulo='Componentes')
    d.figura(diagrama('04_componentes'), 'Diagrama de componentes', ancho=10.0, alto_max=17.5)
    d.h1('3. Organización del código')
    d.p('La aplicación se organiza por funcionalidades (*feature-first*): cada funcionalidad guarda juntas sus '
        'pantallas, sus componentes y su lógica, y la lógica de cada juego es código sin interfaz que se prueba sin '
        'levantar una pantalla. El servicio se organiza por capas.')
    d.tabla(['Carpeta de la aplicación', 'Contenido', 'Archivos'], [
        ('`core`', 'Constantes, rutas de navegación y tema visual.', '8'),
        ('`data`', 'Modelos de datos y servicios: sesión, base local, voz, sonidos e informe PDF.', '27'),
        ('`features/screening`', 'Prueba de cribado: banco de tareas, controladores, pantallas y componentes.', '20'),
        ('`features/activities`', 'Los cinco juegos de práctica, cada uno con su lógica.', '30'),
        ('`features/results` y `statistics`', 'Pantalla de resultado y estadísticas del perfil.', '14'),
        ('`features/learning`', 'Aulas, asignaciones, seguimiento y acceso del estudiante.', '10'),
        ('`auth`, `profile`, `home`, `games`, `settings`, `updates`', 'Acceso, perfiles, inicio, menú de juegos, ajustes y aviso de versión nueva.', '30'),
        ('`shared/widgets`', 'Componentes de interfaz comunes.', '31'),
        ('`main.dart` y `app.dart`', 'Arranque de la aplicación y configuración general.', '2'),
    ], anchos=(5.4, 8.9, 1.7), alin='llc', titulo='Organización de la aplicación (carpeta `lib`, 172 archivos Dart)')
    d.tabla(['Capa del servicio', 'Archivos', 'Responsabilidad'], [
        ('Rutas', '`routes/mobile.py`, `learning.py`, `api.py`, `speech.py`', 'Reciben la petición, comprueban la sesión y devuelven la respuesta.'),
        ('Servicios', '`mobile_auth_service.py`, `learning_service.py`, `database_service.py`, `speech_service.py`',
         'Reglas del negocio: cuentas, asignaciones, persistencia y voz.'),
        ('Modelos', '`models/database.py`, `learning.py`, `mobile_auth.py`', 'Clases que se guardan en la base de datos.'),
        ('Núcleo del modelo', '`ml_core/schema.py`, `inference.py`', 'Validación de la entrada, variables e inferencia.'),
        ('Utilidades', '`utils/`, `config.py`, `database_config.py`', 'Sesiones, formato de respuesta y configuración.'),
    ], anchos=(3.0, 6.6, 6.4), titulo='Capas del servicio web')
    d.h1('4. Vista de despliegue')
    d.figura(diagrama('arquitectura_despliegue'), 'Diagrama de despliegue', ancho=16.0)
    d.tabla(['Nodo', 'Qué ejecuta', 'Detalle'], [
        ('Dispositivo Android', 'Aplicación 1.3.14', 'Base SQLite, preferencias y almacenamiento cifrado.'),
        ('Azure Container Apps', 'Servicio web y modelo 5.0.0', 'Contenedor con Gunicorn, un proceso de cuatro hilos, puerto 8080; se detiene sin tráfico.'),
        ('Azure Container Registry', 'Imágenes del servicio', 'Una imagen por cada cambio de la rama principal.'),
        ('TiDB Cloud', 'Base de datos central', 'Conexión con TLS y certificado verificado.'),
        ('GitHub Actions', 'Integración y despliegue continuos', 'Pruebas, construcción de la imagen, despliegue y verificación.'),
        ('Servicio de correo', 'SMTP con STARTTLS', 'Código de recuperación de la contraseña.'),
        ('ElevenLabs', 'Síntesis de voz', 'Modelo `eleven_multilingual_v2`, voz «Eva».'),
    ], anchos=(3.8, 4.4, 7.8), titulo='Nodos del despliegue')
    d.h1('5. Decisiones de arquitectura')
    d.tabla(['Decisión', 'Motivo', 'Consecuencia'], [
        ('El modelo está en el servicio, no en la aplicación.', 'Sustituirlo sin publicar una versión de la aplicación.',
         'Calcular el resultado requiere conexión.'),
        ('La prueba se guarda en el dispositivo antes de enviarse.', 'No perder 32 tareas por un fallo de red.',
         'Cada envío lleva un identificador y el servicio devuelve el resultado ya guardado si se repite.'),
        ('Testigos aleatorios con su huella en la base de datos.', 'Poder revocar una sesión de inmediato.',
         'Cada petición consulta la base; el acceso dura 15 minutos y se renueva.'),
        ('El estudiante entra con un código de 4 dígitos.', 'Un niño no administra usuario ni contraseña.',
         'El código vale 10 minutos, sirve una vez y admite 6 intentos cada 10 minutos por dirección.'),
        ('Las tareas se presentan al azar y se envían en el orden del banco.', 'Evitar que el orden influya y mantener el contrato del modelo.',
         'Cada ronda lleva su número de tarea y el servicio la reordena.'),
        ('La voz se genera en el servicio y se guarda en caché.', 'La clave del proveedor no viaja en la aplicación.',
         'Caché de 128 audios en memoria y 256 en disco durante 7 días; dos generaciones simultáneas.'),
        ('Un contenedor que se detiene sin tráfico.', 'Reducir el consumo del despliegue.',
         'El primer acceso espera el arranque; la aplicación avisa a los 8 segundos y espera hasta 75.'),
    ], anchos=(5.0, 4.8, 6.2), titulo='Decisiones de arquitectura')
    d.h1('6. Seguridad')
    d.tabla(['Mecanismo', 'Aplicación'], [
        ('Clave del cliente', 'Toda ruta `/api`, salvo la de salud, exige `X-Api-Key`. Identifica a la aplicación; la barrera real es la sesión.'),
        ('Sesión del adulto', '`Authorization: Bearer`. Acceso de 15 minutos y renovación de 30 días; se guarda solo la huella SHA-256.'),
        ('Sesión del estudiante', '`Authorization: Student`. Dura 2 horas y solo alcanza una asignación.'),
        ('Contraseñas', 'PBKDF2-SHA256, 600.000 iteraciones y sal de 16 bytes.'),
        ('Titularidad', 'Cada consulta filtra por la cuenta de la sesión; un recurso ajeno se responde 404.'),
        ('Límites de frecuencia', '30 peticiones por minuto en acceso y evaluación; 6 canjes de código cada 10 minutos por dirección.'),
        ('Cifrado en tránsito', 'HTTPS, TLS 1.2 o superior hacia la base de datos y STARTTLS en el correo.'),
        ('Secretos', 'Variables de entorno del contenedor; ninguno está en el repositorio.'),
    ], anchos=(4.0, 12.0), titulo='Mecanismos de seguridad')
    d.guardar(DOCUMENTOS / '04_arquitectura' / '04_arquitectura.docx')


def datos():
    tablas = leer_esquema()
    por_nombre = {t['nombre']: t for t in tablas}
    d = Documento('BDD-01', 'Diseño de datos',
                  'Describe el esquema de la base de datos central, sus relaciones y reglas de integridad, y lo que la '
                  'aplicación guarda en el dispositivo.')
    d.h1('1. Visión general')
    en_uso = sum(1 for t in tablas if t['uso'] == 'En uso')
    d.p(f'El esquema central tiene 27 tablas y 39 claves foráneas, y está definido en '
        f'`v2.0/web/backend/migraciones/esquema_escolar.sql`. El servicio usa {en_uso} tablas; seis están definidas y '
        'sin uso en esta versión, y dos sirvieron al equipo para distribuir compilaciones durante el desarrollo. El '
        'servicio comprueba al arrancar que las 27 existen. El detalle campo por campo está en '
        '`matrices/diccionario_datos/diccionario_datos.xlsx`.')
    d.tabla(['Grupo', 'Tablas', 'Contenido'], [(g, ', '.join(f'`{n}`' for n in nombres), texto) for g, nombres, texto in GRUPOS],
            anchos=(3.4, 6.8, 5.8), titulo='Grupos de tablas')
    d.h1('2. Inventario de tablas')
    d.tabla(['Tabla', 'Propósito', 'Campos', 'Clave primaria', 'Uso'],
            [(f"`{t['nombre']}`", t['proposito'], str(len(t['campos'])), ', '.join(f'`{c}`' for c in t['primaria']), t['uso'])
             for g in GRUPOS for t in (por_nombre[n] for n in g[1])],
            anchos=(4.3, 4.6, 1.5, 3.2, 2.4), alin='llcll', tam=8, titulo='Inventario de las 27 tablas')
    d.h1('3. Relaciones')
    d.tabla(['Tabla', 'Campos', 'Referencia a', 'Al borrar el registro referido'],
            [(f"`{t['nombre']}`", ', '.join(f'`{c}`' for c in f['campos']), f"`{f['tabla']}`", f['al_borrar'])
             for t in tablas for f in t['foraneas']],
            anchos=(4.3, 5.0, 4.2, 2.5), tam=8, titulo='Las 39 claves foráneas')
    d.h1('4. Reglas de integridad')
    d.tabla(['Regla', 'Cómo se garantiza'], [
        ('El usuario y el correo no se repiten.', 'Índices únicos sobre `usuario_normalizado` y `correo_normalizado`.'),
        ('Un perfil no se duplica al reenviar su creación.', 'Índice único sobre el titular y el identificador del dispositivo.'),
        ('Un aula no repite nombre dentro de una cuenta.', 'Índice único sobre espacio, periodo y nombre.'),
        ('Un envío de cribado no crea dos sesiones.', 'Índice único sobre el espacio y el identificador del envío.'),
        ('Una sesión tiene como máximo un resultado.', 'La clave primaria de `resultados_cribado` es la de la sesión.'),
        ('Una asignación tiene una sola sesión de estudiante.', 'La clave primaria de `sesiones_acceso_alumno` es la asignación.'),
        ('Una ronda sincronizada no cambia.', 'El servicio compara cada envío con las rondas guardadas y rechaza diferencias.'),
        ('Eliminar un perfil elimina todo lo suyo.', 'Borrado en cascada de matrículas, asignaciones, sesiones, rondas y resultados.'),
        ('Eliminar una cuenta elimina todo lo suyo.', 'Borrado en cascada de perfiles, espacio, aulas, sesiones y recuperaciones.'),
    ], anchos=(6.0, 10.0), titulo='Reglas de integridad')
    d.h1('5. Almacenamiento en el dispositivo')
    d.tabla(['Almacén', 'Contenido', 'Vigencia'], [
        ('SQLite `dyslexia_app.db`, esquema 7', 'Tablas `users`, `children`, `activity_results` y `pending_screenings`: copia de '
                                                 'la cuenta, perfiles, resultados de cribado y de práctica, y pruebas en espera.',
         'Hasta eliminar el perfil o la cuenta.'),
        ('Preferencias', 'Perfil activo, tema, volumen de los sonidos y avance de cada prueba o juego sin terminar.',
         'El avance del cribado vale 24 horas; el de un juego, hasta terminarlo.'),
        ('Almacenamiento cifrado', 'Testigos de la sesión del adulto y del estudiante, y la actividad asignada en curso.',
         'Hasta cerrar la sesión o entregar la actividad.'),
        ('Archivos temporales', 'Audio de la voz de las instrucciones.', 'Mientras dura la sesión de uso.'),
    ], anchos=(4.4, 7.6, 4.0), titulo='Almacenamiento en el dispositivo')
    d.horizontal()
    d.h1('6. Diagrama entidad-relación')
    d.p('El diagrama muestra las 27 tablas con sus claves. La versión vectorial, que admite ampliación, está en '
        '`diagramas/modelo_entidad_relacion`, en SVG y en PDF, junto con la fuente DBML.')
    d.figura(diagrama('modelo_entidad_relacion'), 'Modelo entidad-relación del esquema central', ancho=24.6, alto_max=11.6)
    d.guardar(DOCUMENTOS / '05_diseno_de_datos' / '05_diseno_de_datos.docx')


def modelos():
    d = Documento('UML-01', 'Modelos UML',
                  'Reúne los diagramas de clases, secuencia, actividad y estados del sistema, con la lectura de cada uno.')
    d.h1('1. Catálogo de diagramas')
    d.p('Cada diagrama tiene su carpeta en `documentacion/diagramas`, con la fuente editable y las versiones SVG, PDF y '
        'PNG. Los diagramas de casos de uso se dibujan con `fuentes/casos_uso.py`; los demás son fuentes Mermaid.')
    d.tabla(['Código', 'Diagrama', 'Carpeta', 'Qué muestra'], [(c, n, f'`{a}`', q) for c, n, a, q in DIAGRAMAS_UML],
            anchos=(1.7, 3.8, 4.5, 6.0), titulo='Diagramas del sistema')
    d.h1('2. Diagrama de clases')
    d.p('El diagrama muestra las clases del dominio que el servicio guarda en la base de datos. Los nombres son los del '
        'código; la tabla indica a qué tabla corresponde cada una.')
    d.tabla(['Clase', 'Tabla', 'Responsabilidad'], [
        ('`User`', '`cuentas`', 'Cuenta del adulto; titular de los perfiles.'),
        ('`SesionAcceso`', '`sesiones_acceso`', 'Sesión abierta, con la huella de sus testigos.'),
        ('`RecuperacionContrasena`', '`recuperaciones_contrasena`', 'Código de recuperación de un solo uso.'),
        ('`Espacio` y `MembresiaEspacio`', '`espacios`, `membresias_espacio`', 'Espacio de la cuenta y su rol: responsable o docente.'),
        ('`Child`', '`alumnos`', 'Perfil del niño.'),
        ('`Classroom` y `ClassroomStudent`', '`aulas`, `matriculas_aula`', 'Aula y ubicación de cada alumno.'),
        ('`LearningAssignment`', '`asignaciones_actividad`', 'Actividad asignada y su avance.'),
        ('`LearningRound`', '`rondas_asignacion`', 'Ronda sincronizada de una asignación.'),
        ('`StudentAccessCode`', '`codigos_acceso_alumno`', 'Código de 4 dígitos, guardado como resumen.'),
        ('`StudentSession`', '`sesiones_acceso_alumno`', 'Sesión del estudiante para una asignación.'),
        ('`SesionActividad`', '`sesiones_actividad`', 'Una aplicación de una actividad a un niño.'),
        ('`ActivityRound`', '`rondas_sesion`', 'Toques, aciertos y fallos de una ronda.'),
        ('`TrabajoCribado`', '`trabajos_cribado`', 'Estado de la evaluación de un cribado asignado.'),
        ('`TestResult`', '`resultados_cribado`', 'Probabilidad, nivel y recomendación.'),
        ('`VersionModelo`', '`versiones_modelo`', 'Versión del modelo que produjo el resultado.'),
    ], anchos=(4.8, 4.8, 6.4), tam=8.5, titulo='Clases del dominio')
    d.horizontal()
    d.figura(diagrama('05_clases'), 'Diagrama de clases del dominio', ancho=24.6, alto_max=12.8)
    d.vertical()
    d.h1('3. Diagramas de secuencia')
    for apartado, nombre, pie, texto, alto in [
        ('3.1 Secuencia general', '06_secuencia_general', 'Secuencia general del sistema',
         'El adulto inicia sesión, elige un perfil y una actividad. El cribado pasa por el servicio y el modelo; el '
         'juego de práctica se resuelve en el dispositivo. La consulta del historial lee los resultados de la cuenta.', 14.5),
        ('3.2 Acceso', '07_secuencia_acceso', 'Secuencia de inicio, renovación y cierre de sesión',
         'El servicio no distingue entre un usuario inexistente y una contraseña incorrecta. La renovación sustituye '
         'los dos testigos y el cierre revoca la sesión.', 15.5),
        ('3.3 Cribado', '08_secuencia_cribado', 'Secuencia del cribado',
         'La prueba se guarda en el dispositivo antes de enviarse. Si el servicio no responde, el envío se repite con '
         'el mismo identificador y el servicio devuelve el resultado ya guardado.', 15.5),
        ('3.4 Actividad asignada', '09_secuencia_asignacion', 'Secuencia de la actividad asignada',
         'El docente asigna y genera el código; el estudiante lo canjea, sincroniza cada ronda y entrega. Un cribado '
         'sin modelo disponible queda pendiente hasta que el docente solicita de nuevo la evaluación.', 19.0),
        ('3.5 Recuperación de la contraseña', '10_secuencia_recuperacion', 'Secuencia de recuperación de la contraseña',
         'La respuesta a la solicitud no revela si el correo existe. Al confirmar el código se cambia la contraseña y '
         'se revocan las sesiones.', 15.0),
    ]:
        d.h2(apartado)
        d.p(texto, junto=True)
        d.figura(diagrama(nombre), pie, ancho=16.0, alto_max=alto)
    d.h1('4. Diagramas de actividad')
    d.h2('4.1 Cribado')
    d.p('El flujo del cribado tiene cuatro desvíos: el perfil que no cumple la edad o el consentimiento, la prueba con '
        'avance guardado, la salida a mitad de camino y el servicio que no responde.', junto=True)
    d.figura(diagrama('11_actividad_cribado'), 'Actividad del cribado', ancho=12.5, alto_max=18.0)
    d.h2('4.2 Juego de práctica')
    d.p('El flujo de un juego no pasa por el servicio: el avance y el resultado quedan en el dispositivo.', junto=True)
    d.figura(diagrama('12_actividad_practica'), 'Actividad de un juego de práctica', ancho=12.5, alto_max=18.0)
    d.h1('5. Estados de la asignación')
    d.figura(diagrama('13_estados_asignacion'), 'Estados de una actividad asignada', ancho=15.0, alto_max=13.5)
    d.tabla(['Estado', 'En la aplicación', 'Significado'], [
        ('`assigned`', '«Por iniciar»', 'Asignada; el estudiante aún no comienza.'),
        ('`in_progress`', '«En curso»', 'Comenzada, con avance en los últimos 2 minutos.'),
        ('`stale`', '«En pausa»', 'Comenzada, sin avance desde hace 2 minutos o más.'),
        ('`pending_result`', '«Pendiente de resultado»', 'Cribado entregado cuya evaluación aún no se logra.'),
        ('`completed`', '«Finalizada»', 'Juego entregado o cribado con su resultado.'),
    ], anchos=(3.4, 4.6, 8.0), titulo='Estados de una asignación')
    d.p('Cancelar no es un estado: una asignación sin entregar que se cancela se elimina con sus rondas y sus códigos.')
    d.guardar(DOCUMENTOS / '06_modelos_uml' / '06_modelos_uml.docx')
