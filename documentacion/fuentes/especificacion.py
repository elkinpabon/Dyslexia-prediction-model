"""Especificación del sistema: actores, requisitos, historias de usuario y casos de uso.

Cada dato describe el comportamiento del sistema construido (aplicación 1.3.14 y
servicio con el modelo 5.0.0). Los documentos, la matriz de trazabilidad y los
diagramas de casos de uso se generan a partir de este archivo.
"""

PRIORIDADES = {
    'Alta': 'Sin el requisito no hay cribado ni resultado, o se expone información de un niño.',
    'Media': 'Amplía el uso en el aula o da continuidad al trabajo; el cribado funciona sin él.',
}

ACTORES = {
    'Adulto responsable': {
        'tipo': 'Persona',
        'descripcion': 'Padre, madre, representante o docente mayor de 18 años. Registra la cuenta, crea los perfiles '
                       'de los niños, aplica el cribado y lee los resultados.',
        'conocimientos': 'Uso básico de un teléfono o una tableta Android.',
    },
    'Docente': {
        'tipo': 'Persona',
        'descripcion': 'Adulto responsable con el modo docente activado. Además crea aulas, ubica en ellas a sus '
                       'alumnos, asigna actividades por código y sigue su avance.',
        'conocimientos': 'Uso básico de Android y organización de un grupo de estudiantes.',
    },
    'Estudiante': {
        'tipo': 'Persona',
        'descripcion': 'Niño de 7 a 12 años. Resuelve las tareas del cribado y los juegos. No tiene cuenta: usa el '
                       'perfil que abre el adulto o entra con un código de 4 dígitos a una actividad asignada.',
        'conocimientos': 'Seguir instrucciones leídas en voz alta y tocar la pantalla.',
    },
    'Servicio de correo': {
        'tipo': 'Sistema externo',
        'descripcion': 'Servidor SMTP que entrega el código de recuperación de la contraseña.',
        'conocimientos': 'No aplica.',
    },
    'Servicio de voz': {
        'tipo': 'Sistema externo',
        'descripcion': 'ElevenLabs. Convierte en audio las instrucciones y los estímulos que la aplicación lee al niño.',
        'conocimientos': 'No aplica.',
    },
}

GLOSARIO = [
    ('Cribado', 'Prueba de 32 tareas que estima un nivel de riesgo. Orienta sobre la conveniencia de consultar a un '
                'especialista; no confirma ni descarta la dislexia.'),
    ('Tarea / ronda', 'Unidad de la prueba o de un juego. La aplicación llama tarea a la del cribado y ronda a la de '
                      'un juego; el servicio las recibe como rondas.'),
    ('Perfil', 'Ficha de un niño dentro de una cuenta: nombre, edad, género, idiomas y consentimiento.'),
    ('Asignación', 'Actividad que un adulto encarga a un perfil para que el estudiante la resuelva con un código.'),
    ('Testigo de sesión', 'Cadena aleatoria que identifica una sesión abierta. Hay uno de acceso y otro de renovación.'),
    ('Huella', 'Resumen SHA-256 de un testigo o de un código. El servicio guarda la huella, nunca el valor original.'),
    ('Nivel de riesgo', 'Categoría del resultado: Bajo, Medio, Alto o No concluyente.'),
    ('Modo docente', 'Opción de la cuenta que habilita la creación de aulas.'),
    ('API', 'Interfaz de programación del servicio web; todas sus rutas empiezan por `/api`.'),
    ('PLN', 'Procesamiento de lenguaje natural. En el sistema: la distancia de edición con que se evalúa el dictado y '
            'la síntesis de voz de instrucciones y palabras.'),
]

NIVELES = [
    ('Probabilidad menor que 0,0461', 'Bajo', 'No'),
    ('De 0,0461 a menos de 0,1802', 'Medio', 'Desde 0,1201'),
    ('0,1802 o más', 'Alto', 'Sí'),
    ('Sin alerta y aciertos por debajo de lo observado en el entrenamiento', 'No concluyente', 'No'),
]

FASES_CRIBADO = [
    ('Discriminación visual', 5, 'Tocar en una cuadrícula las letras iguales a la indicada (b/d, p/q, m/n).'),
    ('Sonidos y letras', 5, 'Escuchar el nombre de una letra y tocar la que suena así, entre cuatro opciones.'),
    ('Memoria secuencial', 5, 'Tocar las letras en el orden en que aparecieron; secuencias de 2 a 5 letras.'),
    ('Dictado', 5, 'Escuchar una palabra y tocar la opción bien escrita (sol, mar, casa, mesa, libro).'),
    ('Velocidad y gramática', 4, 'Leer una oración y marcar «SIN ERROR» o «CON ERROR».'),
    ('Letra intrusa', 4, 'Tocar la letra que sobra en una palabra (por ejemplo, «gbato»).'),
    ('Completar palabra', 4, 'Tocar la letra que falta en una palabra (por ejemplo, «g_to»).'),
]

JUEGOS = [
    ('Discriminación Visual', '`visual_discrimination`',
     'Tocar todas las letras iguales al modelo en cuadrículas de 3×3 a 6×6.',
     'La ronda termina al hallar todos los objetivos.'),
    ('Sonido-Letra', '`sound_letter_correspondence`',
     'Escuchar un sonido y elegir su letra entre cuatro opciones.', 'Un toque por ronda; el audio se puede repetir.'),
    ('Memoria Secuencial', '`sequential_memory`',
     'Repetir en orden secuencias de 3 a 8 letras o números.', 'Acierto con el 60 % de las posiciones correctas.'),
    ('Dictado Auditivo', '`audio_dictation`',
     'Escuchar una palabra y escribirla con un teclado propio de 8 a 12 teclas.',
     'Acierto con similitud de 0,7 o más; similitud = 1 − distancia de Levenshtein / longitud de la cadena más larga.'),
    ('Errores Ortográficos', '`spelling_error_detection`',
     'Señalar las palabras mal escritas de una frase; 3 de las 10 frases no tienen errores.',
     'Acierto con el 70 % de los errores identificados.'),
]

# ---------------------------------------------------------------------------- requisitos funcionales
RF = [
    {
        'id': 'RF-01', 'nombre': 'Registrar y administrar la cuenta', 'prioridad': 'Alta',
        'actores': 'Adulto responsable',
        'descripcion': 'El sistema debe permitir que un adulto cree una cuenta con su nombre, edad, usuario, correo y '
                       'contraseña, indique si es docente y quede con la sesión abierta. Con la sesión abierta debe '
                       'poder corregir su nombre y su edad y eliminar la cuenta.',
        'entradas': ['Nombre: de 1 a 100 caracteres.', 'Edad: de 18 a 120 años.', 'Usuario: de 3 a 64 caracteres.',
                     'Correo: formato nombre@dominio, hasta 254 caracteres.',
                     'Contraseña: de 8 a 256 caracteres, con letras y números, escrita dos veces.',
                     'Opción «Soy profesor/a».', 'Aceptación de los términos y condiciones (versión 1.0).'],
        'reglas': ['El usuario y el correo son únicos; se comparan sin distinguir mayúsculas ni variantes Unicode.',
                   'La contraseña se guarda como resumen PBKDF2-SHA256 de 600.000 iteraciones con sal de 16 bytes.',
                   'Sin aceptar los términos la aplicación no envía el registro.',
                   'Al registrarse se crea el espacio personal de la cuenta, con el rol `docente` o `responsable`.',
                   'Eliminar la cuenta borra del servicio y del dispositivo sus perfiles, resultados, aulas, '
                   'asignaciones, sesiones y avances, previa confirmación.',
                   'El servicio admite 30 peticiones por minuto por dirección en cada ruta de acceso.'],
        'salidas': ['Respuesta 201 «Cuenta creada» con el testigo de acceso, el de renovación y los datos de la cuenta.',
                    'La aplicación abre la pantalla de inicio.'],
        'errores': ['400 `INVALID_ACCOUNT_DATA`: algún campo no cumple su regla.',
                    '409 `ACCOUNT_EXISTS`: «El usuario o el correo ya está registrado.»',
                    '429 `AUTH_RATE_LIMIT`: «Demasiados intentos. Espera un minuto.»',
                    '503 `STORAGE_UNAVAILABLE`: no se pudo guardar.'],
        'pruebas': ['`test_mobile_auth.py`', '`teacher_flow_test.dart`', '`validation_fixes_test.dart`', 'E2E-01', 'E2E-02'],
    },
    {
        'id': 'RF-02', 'nombre': 'Iniciar y cerrar sesión', 'prioridad': 'Alta', 'actores': 'Adulto responsable',
        'descripcion': 'El sistema debe autenticar al adulto con su usuario y su contraseña, mantener la sesión con '
                       'testigos renovables y permitir cerrarla.',
        'entradas': ['Usuario.', 'Contraseña.'],
        'reglas': ['Se entra con el nombre de usuario; el correo sirve para recuperar la contraseña.',
                   'La respuesta es la misma si el usuario no existe o si la contraseña es incorrecta.',
                   'El testigo de acceso dura 15 minutos y el de renovación, 30 días. El servicio guarda solo su huella SHA-256.',
                   'La aplicación renueva el acceso cuando le quedan menos de 10 segundos; la renovación sustituye los '
                   'dos testigos y anula los anteriores.',
                   'La aplicación guarda los testigos en el almacenamiento cifrado del dispositivo.',
                   'Cerrar sesión revoca esa sesión en el servicio y borra los testigos; los perfiles y el historial se conservan.',
                   'Si la sesión vence, la aplicación pide iniciar sesión de nuevo y conserva la prueba en curso.'],
        'salidas': ['Respuesta 200 «Sesión iniciada» con los testigos y los datos de la cuenta.',
                    'Respuesta «Sesión cerrada» y regreso a la pantalla de acceso.'],
        'errores': ['401 `INVALID_CREDENTIALS`: «Usuario o contraseña incorrectos.»',
                    '401 `SESSION_EXPIRED`: «La sesión ha expirado. Inicia sesión de nuevo.»',
                    '401 `MOBILE_SESSION_REQUIRED`: «Inicia sesión para continuar.»',
                    '429 `AUTH_RATE_LIMIT`: más de 30 peticiones en un minuto.'],
        'pruebas': ['`test_mobile_auth.py`', '`mobile_api_client_test.dart`', '`central_account_migration_test.dart`',
                    'E2E-01', 'E2E-11'],
    },
    {
        'id': 'RF-03', 'nombre': 'Recuperar la contraseña', 'prioridad': 'Media', 'actores': 'Adulto responsable',
        'descripcion': 'El sistema debe permitir restablecer la contraseña con un código de un solo uso que se envía '
                       'al correo registrado.',
        'entradas': ['Correo registrado.', 'Código recibido.', 'Contraseña nueva, de 8 a 256 caracteres, escrita dos veces.'],
        'reglas': ['El código es una cadena aleatoria de 32 caracteres, vale 15 minutos y sirve una sola vez.',
                   'El servicio guarda la huella SHA-256 del código, no el código.',
                   'La respuesta a la solicitud es idéntica exista o no una cuenta con ese correo.',
                   'Al confirmar se cambia la contraseña, caducan todos los códigos de la cuenta y se revocan todas sus sesiones.',
                   'El correo se envía por SMTP con STARTTLS.'],
        'salidas': ['«Si el correo está registrado, recibirás un código de recuperación.»',
                    '«Contraseña restablecida. Inicia sesión de nuevo.»'],
        'errores': ['400 `INVALID_ACCOUNT_DATA`: «El código no es válido o ha caducado.»',
                    '503 `MAIL_UNAVAILABLE`: «No se pudo enviar el correo. Inténtalo más tarde.»',
                    '429 `AUTH_RATE_LIMIT`: más de 30 peticiones en un minuto.'],
        'pruebas': ['`test_mobile_auth.py`', '`local_auth_persistence_test.dart`'],
    },
    {
        'id': 'RF-04', 'nombre': 'Gestionar perfiles de niños', 'prioridad': 'Alta', 'actores': 'Adulto responsable',
        'descripcion': 'El sistema debe permitir al adulto crear, consultar, modificar y eliminar los perfiles de los '
                       'niños de su cuenta y elegir cuál está activo.',
        'entradas': ['Nombre: de 1 a 100 caracteres.',
                     'Edad en años cumplidos, de 7 a 12, o fecha de nacimiento, de la que se calcula la edad.',
                     'Género: «Niño» o «Niña».', '«El español es su lengua materna»: sí o no.',
                     '«Habla otro idioma además del español»: sí o no.', 'Notas opcionales, hasta 4.000 caracteres.',
                     'Consentimiento del representante.', 'Aula, opcional, para una cuenta docente.'],
        'reglas': ['Solo el titular de la cuenta ve y modifica sus perfiles; un perfil ajeno se responde como inexistente.',
                   'Sin el consentimiento marcado el perfil no se guarda.',
                   'La edad admitida es de 7 a 12 años.',
                   'Reenviar la creación desde el mismo dispositivo devuelve el perfil ya creado, sin duplicarlo.',
                   'Eliminar un perfil borra del servicio y del dispositivo sus resultados, rondas, asignaciones, '
                   'pruebas en espera y avances, previa confirmación.',
                   'El perfil activo se elige en «¿Quién va a jugar?» y se recuerda en el dispositivo.'],
        'salidas': ['Avisos «Perfil creado», «Perfil actualizado» y «Perfil eliminado».',
                    'Lista de los perfiles de la cuenta.'],
        'errores': ['400 `AGE_OUT_OF_RANGE`: «La edad del niño debe estar entre 7 y 12 años.»',
                    '400 `CONSENT_REQUIRED`: «Confirma el consentimiento del tutor para guardar el perfil.»',
                    '404 `CHILD_NOT_FOUND`: «Perfil no encontrado.»',
                    '404 `CLASSROOM_NOT_FOUND`: el aula indicada no es de la cuenta.'],
        'pruebas': ['`test_mobile_auth.py`', '`child_date_picker_test.dart`', 'E2E-03'],
    },
    {
        'id': 'RF-05', 'nombre': 'Realizar el cribado', 'prioridad': 'Alta', 'actores': 'Adulto responsable y estudiante',
        'descripcion': 'El sistema debe aplicar a un niño de 7 a 12 años una prueba de 32 tareas, enviar sus respuestas '
                       'al modelo y mostrar un resultado orientativo con nivel de riesgo y recomendación.',
        'entradas': ['Perfil activo con consentimiento.', 'Respuestas del niño a las 32 tareas.'],
        'reglas': ['Antes de empezar se comprueba que hay un perfil elegido, que tiene consentimiento, que la edad es '
                   'de 7 a 12 años y que el servicio responde; el adulto confirma el inicio.',
                   'La prueba tiene 7 fases: discriminación visual (5 tareas), sonidos y letras (5), memoria secuencial '
                   '(5), dictado (5), velocidad y gramática (4), letra intrusa (4) y completar palabra (4).',
                   'Las fases, las tareas de cada fase y las opciones se presentan en orden aleatorio; al modelo se '
                   'envían en el orden del banco de tareas.',
                   'No hay límite de tiempo por tarea. Cada tarea admite hasta 3 intentos y todos cuentan.',
                   'Acertar y fallar se muestran igual: una pausa de 500 ms sin color ni sonido.',
                   'Las instrucciones y los estímulos sonoros se leen con voz sintetizada y pueden repetirse.',
                   'De cada tarea se registran los toques, los aciertos, los fallos y el tiempo medio de reacción.',
                   'El avance se guarda tras cada tarea. Al terminar, la prueba se guarda en el dispositivo antes de enviarla.',
                   'El servicio exige exactamente 32 rondas con valores de 0 a 10.000 y toma la edad, el género y los '
                   'idiomas del perfil guardado, no de la petición.',
                   'Cada envío lleva un identificador; si se repite, el servicio devuelve el resultado ya guardado.',
                   'El nivel se asigna con los umbrales del modelo 5.0.0: Bajo, Medio, Alto o No concluyente.',
                   'El resultado se muestra con su recomendación y con el aviso de que no constituye un diagnóstico. '
                   'Si es no concluyente no se muestran la probabilidad ni la confianza.',
                   'Sin conexión, la prueba queda en espera en el dispositivo y se reenvía sola al recuperar el '
                   'servicio o con el botón «Reintentar evaluación».'],
        'salidas': ['Nivel de riesgo, probabilidad estimada, confianza, recomendación y versión del modelo.',
                    'Sesión de actividad, 32 rondas y resultado guardados en el servicio y en el dispositivo.'],
        'errores': ['400: número de rondas distinto de 32, edad fuera de 7 a 12 o valores fuera de rango.',
                    '403: perfil sin consentimiento o evaluación de otra sesión.',
                    '404: «Perfil no encontrado.»', '429: más de 30 evaluaciones por minuto desde una dirección.',
                    '503: «Modelo de predicción no disponible.» o «No se pudo guardar la evaluación. Se conservará pendiente en la app.»'],
        'pruebas': ['`test_api.py`', '`test_inference.py`', '`test_ml_core.py`', '`test_speech.py`',
                    '`screening_contract_test.dart`', '`screening_flow_test.dart`', '`screening_presentation_test.dart`',
                    '`screening_layout_test.dart`', 'E2E-04', 'E2E-05', 'E2E-06'],
    },
    {
        'id': 'RF-06', 'nombre': 'Practicar con juegos', 'prioridad': 'Media', 'actores': 'Adulto responsable y estudiante',
        'descripcion': 'El sistema debe ofrecer cinco juegos de práctica de 10 rondas cada uno, independientes del '
                       'cribado, que no solicitan ninguna predicción al modelo.',
        'entradas': ['Perfil activo.', 'Juego elegido en el menú.', 'Respuestas del niño a las 10 rondas.'],
        'reglas': ['Los juegos son Discriminación Visual, Sonido-Letra, Memoria Secuencial, Dictado Auditivo y Errores Ortográficos.',
                   'Cada ronda muestra «¡Muy bien!» o «¡Casi!» con sonido; la corrección queda visible al menos 2 segundos.',
                   'Al terminar se muestran de 1 a 3 estrellas: 3 con el 85 % de aciertos o más y 2 con el 60 % o más.',
                   'El resultado se guarda solo en el dispositivo, marcado como práctica, y nunca se envía al modelo.',
                   'En el dictado la palabra se lee con voz sintetizada, el niño la escribe con un teclado propio de 8 '
                   'a 12 teclas que incluye letras confundibles, y la respuesta admite hasta 14 letras.',
                   'El dictado se evalúa con la similitud 1 − distancia de Levenshtein / longitud de la cadena más '
                   'larga; la ronda se acierta con 0,7 o más y se muestra la palabra correcta junto a la escrita.'],
        'salidas': ['Resumen «¡Juego terminado!» con estrellas, aciertos, fallos y tiempo.',
                    'Registro de la sesión en la pestaña «Práctica» de las estadísticas del perfil.'],
        'errores': ['Si la voz no está disponible, la aplicación lo avisa y permite pulsar «Escuchar de nuevo».'],
        'pruebas': ['`test_learning.py`', '`dictation_evaluator_test.dart`', '`child_experience_test.dart`',
                    '`games_layout_test.dart`', '`kids_ui_test.dart`', '`eva_audio_test.dart`', 'E2E-09'],
    },
    {
        'id': 'RF-07', 'nombre': 'Reanudar una actividad', 'prioridad': 'Media', 'actores': 'Adulto responsable',
        'descripcion': 'El sistema debe conservar el avance de una prueba o de un juego sin terminar y permitir '
                       'retomarlo desde «Actividades recientes».',
        'entradas': ['Perfil activo.', 'Actividad sin terminar elegida en «Actividades recientes».'],
        'reglas': ['El avance del cribado se guarda tras cada tarea, separado por cuenta y por perfil, y vale 24 horas; '
                   'pasado ese plazo se elimina.',
                   'Al volver a una prueba sin terminar se ofrece «Continuar» o «Empezar de nuevo».',
                   'De cada juego se guarda una partida por perfil; la ronda que quedó a medias se repite.',
                   'El avance de un perfil no aparece en otro.',
                   'El avance se elimina al terminar la actividad y al eliminar el perfil o la cuenta.'],
        'salidas': ['Lista «Actividades recientes» con las tareas o rondas guardadas de cada actividad.',
                    'La actividad se abre en la tarea o la ronda siguiente a la última guardada.'],
        'errores': ['Avance vencido: «Ese avance ya no está disponible.»'],
        'pruebas': ['`resume_flows_test.dart`', '`practice_resume_test.dart`', '`screening_progress_service_test.dart`',
                    '`screening_contract_test.dart`', 'E2E-07'],
    },
    {
        'id': 'RF-08', 'nombre': 'Administrar aulas', 'prioridad': 'Media', 'actores': 'Docente',
        'descripcion': 'El sistema debe permitir a una cuenta con el modo docente crear aulas, ubicar en ellas a sus '
                       'alumnos y ver a cada grupo con el estado de su actividad.',
        'entradas': ['Nombre del aula: de 1 a 100 caracteres.', 'Alumno y aula de destino, o ninguna.'],
        'reglas': ['Crear aulas exige el modo docente, que se activa al registrarse o desde «Perfil docente».',
                   'Una cuenta no puede tener dos aulas con el mismo nombre.',
                   'Un alumno está en un aula como máximo; al cambiarlo se cierra la matrícula anterior, y puede quedar sin aula.',
                   'Solo se usan aulas y alumnos de la propia cuenta.',
                   'El seguimiento lista a los alumnos por aula, se actualiza cada 15 segundos y filtra por «Todos», '
                   '«Por retomar», «Por iniciar», «Resultado pendiente» y «Sin actividad».'],
        'salidas': ['Respuesta 201 «Aula creada».', 'Aviso «Ubicación actualizada».',
                    'Tablero con aulas, alumnos y la última asignación de cada uno.'],
        'errores': ['403 `TEACHER_REQUIRED`: «Activa el modo docente para crear aulas.»',
                    '409 `CLASSROOM_EXISTS`: «Ya tienes un aula con ese nombre.»',
                    '404 `CLASSROOM_NOT_FOUND` o `CHILD_NOT_FOUND`: el aula o el alumno no son de la cuenta.'],
        'pruebas': ['`test_learning.py`', '`learning_dashboard_test.dart`', '`home_navigation_test.dart`', 'E2E-10'],
    },
    {
        'id': 'RF-09', 'nombre': 'Asignar una actividad', 'prioridad': 'Alta', 'actores': 'Docente',
        'descripcion': 'El sistema debe permitir asignar a un perfil propio el cribado o un juego y generar el código '
                       'con que el estudiante abre esa actividad.',
        'entradas': ['Perfil del alumno.', 'Actividad: prueba de cribado (32 tareas) o uno de los cinco juegos (10 rondas).'],
        'reglas': ['El perfil debe tener el consentimiento registrado.',
                   'Cada niño tiene como máximo una asignación sin entregar.',
                   'El cribado solo se asigna a niños de 7 a 12 años.',
                   'Repetir la misma solicitud devuelve la asignación ya creada.',
                   'El código tiene 4 dígitos, vale 10 minutos y sirve una sola vez; el servicio guarda su resumen HMAC-SHA256.',
                   'Generar un código nuevo anula el anterior y cierra la sesión del dispositivo que lo usó.',
                   'Una asignación sin entregar puede cancelarse; cancelarla borra sus rondas, sus códigos y su sesión.',
                   '«Usar este dispositivo» cierra la sesión del adulto y abre la actividad para el estudiante.'],
        'salidas': ['Respuesta 201 «Actividad asignada» con su estado: «Por iniciar», «En curso», «En pausa», '
                    '«Pendiente de resultado» o «Finalizada».',
                    'Código de 4 dígitos con su hora de vencimiento.'],
        'errores': ['403 `CONSENT_REQUIRED`: falta el consentimiento del perfil.',
                    '409 `ASSIGNMENT_ACTIVE`: «Continúa o cancela primero la actividad asignada.»',
                    '409 `ASSIGNMENT_SUBMITTED`: «La actividad ya fue entregada.»',
                    '400 `AGE_OUT_OF_RANGE`: «La prueba de cribado está dirigida a niños de 7 a 12 años.»',
                    '404 `ASSIGNMENT_NOT_FOUND`: «Actividad no encontrada.»'],
        'pruebas': ['`test_learning.py`', '`test_mobile_auth.py`', '`learning_dashboard_test.dart`', 'E2E-10'],
    },
    {
        'id': 'RF-10', 'nombre': 'Acceder como estudiante con un código', 'prioridad': 'Alta', 'actores': 'Estudiante',
        'descripcion': 'El sistema debe permitir que el estudiante entre con el código de 4 dígitos, sin cuenta, y '
                       'acceda únicamente a la actividad asignada.',
        'entradas': ['Código de 4 dígitos escrito en «Soy estudiante».'],
        'reglas': ['Un código inexistente, usado, vencido o de una actividad ya entregada recibe la misma respuesta.',
                   'Se admiten 6 intentos por dirección y 80 en total cada 10 minutos.',
                   'El canje abre una sesión de estudiante de 2 horas; hay una sola sesión por asignación.',
                   'La sesión solo permite consultar, comenzar, sincronizar y entregar esa actividad y pedir la voz de '
                   'sus instrucciones (hasta 250 locuciones de 400 caracteres).',
                   'La sesión de estudiante no abre perfiles, historial ni ninguna otra ruta del adulto.',
                   'La respuesta del canje no incluye el nombre ni los datos del niño.',
                   'El testigo se guarda en el almacenamiento cifrado del dispositivo.'],
        'salidas': ['Panel de la actividad asignada con su avance y el botón «Empezar actividad» o «Continuar actividad».'],
        'errores': ['404 `STUDENT_CODE_INVALID`: «El código no está disponible. Pide uno nuevo al adulto.»',
                    '429 `STUDENT_RATE_LIMIT`: se superó el número de intentos.',
                    '401 `STUDENT_SESSION_REQUIRED`: «Pide al adulto un nuevo código.»'],
        'pruebas': ['`test_learning.py`', '`student_activity_repository_test.dart`', '`ui_theme_and_screens_test.dart`', 'E2E-10'],
    },
    {
        'id': 'RF-11', 'nombre': 'Sincronizar el avance de la actividad asignada', 'prioridad': 'Media',
        'actores': 'Estudiante y docente',
        'descripcion': 'El sistema debe guardar en el servicio cada ronda que el estudiante completa de una actividad '
                       'asignada, impedir que una ronda ya guardada cambie y mostrar el avance al adulto.',
        'entradas': ['Lista acumulada de rondas con toques, aciertos, fallos y puntuación.', 'Segundos transcurridos.'],
        'reglas': ['La aplicación guarda cada ronda en el dispositivo y envía la lista acumulada; repite el envío cada 12 segundos.',
                   'Las rondas van numeradas desde 1 y en orden, con valores enteros de 0 a 10.000.',
                   'En el cribado, los aciertos más los fallos deben igualar los toques y ninguna tarea puede repetirse.',
                   'Una ronda ya guardada no se modifica: si llega distinta, el servicio rechaza el envío.',
                   'Enviar menos rondas que las guardadas no borra ninguna.',
                   'La actividad debe haberse comenzado antes de enviar rondas.',
                   'El estudiante puede salir y continuar con un código nuevo, incluso en otro dispositivo; el avance '
                   'local y el del servicio se combinan.',
                   'El adulto ve las rondas completadas y la hora del último avance; tras 2 minutos sin avance el '
                   'estado pasa a «En pausa».'],
        'salidas': ['Rondas guardadas en el servicio.', 'Avance «N de M» en la tarjeta del alumno.'],
        'errores': ['409 `ROUND_CONFLICT`: «Las rondas sincronizadas no pueden modificarse.»',
                    '409 `START_REQUIRED`: «Comienza la actividad antes de enviar rondas.»',
                    '400: rondas fuera de orden o valores no válidos.'],
        'pruebas': ['`test_learning.py`', '`student_activity_repository_test.dart`', '`resume_flows_test.dart`'],
    },
    {
        'id': 'RF-12', 'nombre': 'Entregar la actividad asignada', 'prioridad': 'Alta', 'actores': 'Estudiante y docente',
        'descripcion': 'El sistema debe recibir la actividad asignada completa y conservar su sesión y sus rondas. Si es '
                       'un cribado debe calcular el resultado, y si el modelo no responde debe conservar la entrega '
                       'hasta que el adulto solicite de nuevo la evaluación.',
        'entradas': ['Todas las rondas de la actividad: 32 en el cribado o 10 en un juego.'],
        'reglas': ['Solo se acepta la entrega con todas las rondas.',
                   'Un juego entregado queda «Finalizada» sin predicción ni resultado.',
                   'En un cribado las rondas se guardan en el orden del banco de tareas y se evalúan en la misma petición, '
                   'con la edad, el género y los idiomas registrados al asignar.',
                   'Si la evaluación falla, la entrega se conserva y la asignación queda «Pendiente de resultado».',
                   'El adulto pulsa «Consultar resultado» para repetir la evaluación; al lograrse, la asignación queda «Finalizada».',
                   'Repetir la entrega no duplica el resultado.',
                   'El estudiante no ve el resultado: recibe «Entregaste la actividad. Devuelve el dispositivo al adulto.»',
                   'Una actividad entregada ya no puede cancelarse.'],
        'salidas': ['Sesión de actividad y rondas guardadas; resultado del cribado asociado a la asignación.',
                    'Nivel de riesgo y recomendación en el historial del alumno.'],
        'errores': ['400: «Completa todas las rondas antes de entregar.»',
                    '503 `MODEL_UNAVAILABLE`: «Las respuestas se guardaron. El resultado sigue pendiente.»',
                    '409 `SCREENING_NOT_SUBMITTED`: «No hay un cribado entregado.»'],
        'pruebas': ['`test_learning.py`', '`student_activity_repository_test.dart`', 'E2E-10'],
    },
    {
        'id': 'RF-13', 'nombre': 'Consultar resultados e historial', 'prioridad': 'Alta', 'actores': 'Adulto responsable',
        'descripcion': 'El sistema debe mostrar al adulto los resultados de cada perfil de su cuenta, su evolución en el '
                       'tiempo y un informe en PDF que pueda compartir con un especialista.',
        'entradas': ['Perfil elegido con «Ver resultados».'],
        'reglas': ['El servicio entrega únicamente los resultados de la cuenta que consulta, hasta 200 por página.',
                   '«Resumen» muestra el número de pruebas, la probabilidad promedio, el tiempo total y la gráfica de evolución.',
                   '«Historial» lista las pruebas de la más reciente a la más antigua, con nivel, confianza y tiempo.',
                   '«Práctica» lista las sesiones de juego con su precisión.',
                   'Las pruebas no concluyentes no entran en el promedio ni en la gráfica.',
                   '«Resumen» e «Historial» muestran el aviso de que el resultado es orientativo y no un diagnóstico.',
                   'El informe PDF incluye los datos del niño, el nivel, la probabilidad, la confianza, las tareas '
                   'evaluadas, la recomendación y el aviso.',
                   'El docente consulta en «Historial» las actividades entregadas de cada alumno, con su nivel y su recomendación.',
                   'Un resultado no se borra por separado: desaparece al eliminar el perfil o la cuenta.'],
        'salidas': ['Pantalla «Estadísticas de {nombre}» con tres pestañas.',
                    'Archivo `cribado_dislexia_AAAA-MM-DD.pdf` listo para compartir.'],
        'errores': ['400: «Paginación no válida.»', '«No se pudo generar el informe PDF».',
                    '«No pudimos cargar los resultados», con opción de reintentar.'],
        'pruebas': ['`test_mobile_auth.py`', '`screening_presentation_test.dart`', '`validation_fixes_test.dart`',
                    '`ui_theme_and_screens_test.dart`', 'E2E-08'],
    },
]

# ---------------------------------------------------------------------------- requisitos no funcionales
RNF = [
    {
        'id': 'RNF-01', 'atributo': 'Seguridad', 'nombre': 'Control de acceso', 'prioridad': 'Alta',
        'descripcion': 'Toda ruta que trate datos de una cuenta o de un niño debe exigir una sesión válida y entregar '
                       'solo los datos del titular.',
        'criterios': ['Una petición sin sesión recibe 401; un perfil, un aula o una asignación de otra cuenta, 404.',
                      'La sesión de estudiante no abre rutas del adulto.',
                      'Las contraseñas se guardan con PBKDF2-SHA256 de 600.000 iteraciones.',
                      'De testigos y códigos se guarda solo la huella.',
                      'El acceso se limita a 30 peticiones por minuto y el canje de códigos, a 6 cada 10 minutos por dirección.'],
        'pruebas': ['`test_mobile_auth.py`', '`test_learning.py`', '`test_api.py`', '`password_hashing_test.dart`', 'E2E-11'],
    },
    {
        'id': 'RNF-02', 'atributo': 'Seguridad', 'nombre': 'Cifrado en tránsito', 'prioridad': 'Alta',
        'descripcion': 'Los datos deben viajar cifrados entre la aplicación, el servicio y sus dependencias.',
        'criterios': ['La aplicación se comunica con el servicio desplegado por HTTPS.',
                      'El servicio se conecta a la base de datos con TLS 1.2 o superior y verifica el certificado.',
                      'El correo sale por SMTP con STARTTLS y la voz se solicita por HTTPS.',
                      'En producción el servicio no arranca con una base SQLite ni con las credenciales de desarrollo.'],
        'pruebas': ['`test_database_config.py`', 'Verificación del despliegue en GitHub Actions'],
    },
    {
        'id': 'RNF-03', 'atributo': 'Privacidad', 'nombre': 'Protección de secretos y de datos', 'prioridad': 'Alta',
        'descripcion': 'El repositorio no debe contener secretos, y la aplicación debe guardar lo mínimo y protegerlo.',
        'criterios': ['Claves, contraseñas y cadenas de conexión llegan al servicio como variables de entorno.',
                      'Los testigos de sesión se guardan en el almacenamiento cifrado de Android.',
                      'La aplicación no usa el micrófono ni captura audio del niño.',
                      'Las respuestas que llevan códigos o testigos se envían con `Cache-Control: no-store`.',
                      'El estudiante que entra con un código no recibe el nombre ni los datos del perfil.'],
        'pruebas': ['Archivo `.gitignore`', '`test_learning.py`', '`mobile_api_client_test.dart`'],
    },
    {
        'id': 'RNF-04', 'atributo': 'Usabilidad', 'nombre': 'Interfaz para niños y adultos', 'prioridad': 'Alta',
        'descripcion': 'La aplicación debe poder usarla un niño de 7 a 12 años acompañado por un adulto, en un teléfono '
                       'o una tableta.',
        'criterios': ['La aplicación funciona en orientación horizontal y en español.',
                      'Las 32 tareas y los cinco juegos caben completos en la pantalla de un teléfono y de una tableta.',
                      'Con el texto del sistema ampliado hasta 1,3 las acciones siguen visibles.',
                      'Las instrucciones se leen en voz alta y la tipografía es Lexend.',
                      'El tema claro u oscuro se elige y se recuerda en el dispositivo.'],
        'pruebas': ['`screening_layout_test.dart`', '`games_layout_test.dart`', '`teacher_flow_test.dart`',
                    '`kids_ui_test.dart`', '`game_instructions_dialog_test.dart`', 'E2E-12'],
    },
    {
        'id': 'RNF-05', 'atributo': 'Fiabilidad', 'nombre': 'Conservación del trabajo ante fallos', 'prioridad': 'Alta',
        'descripcion': 'Un fallo de red, del servicio o del proveedor de voz no debe hacer perder una prueba ni bloquear '
                       'la aplicación.',
        'criterios': ['El avance se guarda en el dispositivo tras cada tarea y la prueba terminada, antes de enviarse.',
                      'Una prueba en espera se reenvía al recuperar el servicio, sin duplicar el resultado.',
                      'La aplicación espera la respuesta hasta 75 segundos y a los 8 avisa de que el servicio se está iniciando.',
                      'Un cribado asignado entregado se conserva aunque el modelo no responda.',
                      'Si la voz falla, la aplicación lo avisa y la actividad continúa.'],
        'pruebas': ['`screening_flow_test.dart`', '`mobile_api_client_test.dart`', '`speech_concurrency_test.dart`',
                    '`test_learning.py`', '`test_speech.py`', 'E2E-07', 'E2E-11'],
    },
    {
        'id': 'RNF-06', 'atributo': 'Interoperabilidad', 'nombre': 'Contrato estable del servicio', 'prioridad': 'Media',
        'descripcion': 'El servicio debe responder con un formato único y con códigos HTTP que la aplicación pueda interpretar.',
        'criterios': ['Toda respuesta correcta tiene la forma `{success, message, data}` y todo error, `{success, message, error_code}`.',
                      'Cada situación de error tiene su código HTTP: 400, 401, 403, 404, 409, 429 o 503.',
                      'La evaluación exige exactamente 32 rondas y rechaza cualquier otro número.',
                      'Los 21 casos de contrato del servicio se cumplen.'],
        'pruebas': ['`test_api.py`', '`screening_contract_test.dart`', 'Casos de contrato PI-01 a PI-21'],
    },
    {
        'id': 'RNF-07', 'atributo': 'Seguridad del resultado', 'nombre': 'Carácter orientativo del resultado', 'prioridad': 'Alta',
        'descripcion': 'El resultado del cribado debe presentarse siempre como una orientación y nunca como un diagnóstico.',
        'criterios': ['El aviso de que no es un diagnóstico aparece en el acceso, el resultado, el historial, el informe '
                      'PDF y la pantalla «Acerca de».',
                      'Cada nivel muestra una recomendación; el nivel bajo aclara que no descarta la dislexia.',
                      'Un resultado no concluyente no muestra probabilidad ni confianza.',
                      'Durante la prueba, acertar y fallar se perciben igual, para no dar señales al niño.',
                      'El estudiante que entra con un código no ve el resultado.'],
        'pruebas': ['`screening_presentation_test.dart`', '`test_inference.py`', '`validation_fixes_test.dart`',
                    'E2E-05', 'E2E-06'],
    },
    {
        'id': 'RNF-08', 'atributo': 'Mantenibilidad', 'nombre': 'Código y esquema mantenibles', 'prioridad': 'Media',
        'descripcion': 'El código y el esquema de datos deben poder modificarse sin romper lo que ya funciona.',
        'criterios': ['La aplicación se organiza por funcionalidades (*feature-first*) y el servicio, por capas: rutas, servicios y núcleo del modelo.',
                      'El esquema de 27 tablas tiene su fuente SQL y su diagrama editable, y el servicio comprueba al arrancar que las 27 existen.',
                      'Cada cambio en la rama principal ejecuta el análisis estático y todas las pruebas antes de desplegar.',
                      'El modelo se carga de un paquete versionado y puede sustituirse sin publicar la aplicación.'],
        'pruebas': ['`test_modelo_escolar_tidb.py`', '`test_train_mobile_mlp.py`', 'Flujo de GitHub Actions'],
    },
]

# ---------------------------------------------------------------------------- historias de usuario
HU = [
    {
        'id': 'HU-01', 'titulo': 'Crear mi cuenta', 'actor': 'Adulto responsable', 'prioridad': 'Alta', 'rf': ['RF-01'],
        'quiero': 'crear una cuenta con mi usuario, mi correo y una contraseña',
        'para': 'guardar los perfiles de los niños a mi cargo y sus resultados',
        'criterios': [
            'Dado que completé nombre, edad, usuario, correo y contraseña válidos y acepté los términos, cuando pulso '
            '«Crear Cuenta», entonces la cuenta se crea y entro a la pantalla de inicio con la sesión abierta.',
            'Dado que el usuario o el correo ya están registrados, cuando envío el formulario, entonces veo «El usuario '
            'o el correo ya está registrado.» y no se crea otra cuenta.',
            'Dado que no marqué los términos, cuando pulso «Crear Cuenta», entonces veo «Acepta los términos para crear tu cuenta.»',
            'Dado que la contraseña tiene menos de 8 caracteres o no combina letras y números, cuando la escribo, '
            'entonces el campo indica la regla que falta.',
            'Dado que marqué «Soy profesor/a», cuando entro, entonces el menú muestra «Perfil docente».',
            'Dado que confirmo «Eliminar todo» en «Mi perfil», cuando termina, entonces mi cuenta, los perfiles y sus '
            'resultados ya no están en el servicio ni en el dispositivo.'],
    },
    {
        'id': 'HU-02', 'titulo': 'Entrar y salir de mi cuenta', 'actor': 'Adulto responsable', 'prioridad': 'Alta', 'rf': ['RF-02'],
        'quiero': 'iniciar sesión con mi usuario y mi contraseña y cerrarla cuando termine',
        'para': 'que nadie más vea los perfiles ni los resultados de los niños',
        'criterios': [
            'Dado que escribo mi usuario y mi contraseña correctos, cuando pulso «Iniciar Sesión», entonces veo la pantalla de inicio.',
            'Dado que el usuario o la contraseña son incorrectos, cuando intento entrar, entonces veo «Usuario o '
            'contraseña incorrectos.» sin saber cuál de los dos falló.',
            'Dado que cerré la aplicación con la sesión abierta, cuando la vuelvo a abrir, entonces entro sin escribir la contraseña.',
            'Dado que pulso «Cerrar sesión» y confirmo, cuando vuelvo a la pantalla de acceso, entonces mis perfiles y '
            'su historial siguen guardados.',
            'Dado que mi sesión venció a mitad de una prueba, cuando inicio sesión de nuevo, entonces la prueba sigue '
            'disponible para continuarla.'],
    },
    {
        'id': 'HU-03', 'titulo': 'Recuperar mi contraseña', 'actor': 'Adulto responsable', 'prioridad': 'Media', 'rf': ['RF-03'],
        'quiero': 'recibir en mi correo un código para elegir una contraseña nueva',
        'para': 'volver a entrar a mi cuenta sin perder los perfiles',
        'criterios': [
            'Dado que escribo mi correo, cuando pulso «Enviar código», entonces veo «Si el correo está registrado, '
            'recibirás un código de recuperación.», esté o no registrado.',
            'Dado que escribo el código recibido y una contraseña nueva de 8 caracteres o más, cuando pulso «Restablecer '
            'contraseña», entonces veo «Contraseña restablecida. Inicia sesión de nuevo.»',
            'Dado que pasaron más de 15 minutos o el código ya se usó, cuando lo envío, entonces veo «El código no es '
            'válido o ha caducado.»',
            'Dado que cambié la contraseña, cuando otro dispositivo usa mi sesión anterior, entonces se le pide iniciar sesión.'],
    },
    {
        'id': 'HU-04', 'titulo': 'Gestionar los perfiles de los niños', 'actor': 'Adulto responsable', 'prioridad': 'Alta', 'rf': ['RF-04'],
        'quiero': 'crear, corregir y eliminar el perfil de cada niño',
        'para': 'que cada uno tenga sus propios resultados y su propio avance',
        'criterios': [
            'Dado que escribo el nombre, elijo una edad de 7 a 12 años y el género y marco el consentimiento, cuando '
            'pulso «Crear», entonces veo «Perfil creado» y el perfil aparece en la lista.',
            'Dado que no marqué el consentimiento, cuando pulso «Crear», entonces veo «Debes aceptar el consentimiento '
            'para crear el perfil».',
            'Dado que elijo una fecha de nacimiento, cuando la confirmo, entonces la edad se calcula sola y debe quedar entre 7 y 12 años.',
            'Dado que confirmo «Eliminar» en un perfil, cuando termina, entonces el perfil, sus resultados y sus avances desaparecen.',
            'Dado que otra cuenta conoce el identificador de mi perfil, cuando lo consulta, entonces recibe «Perfil no encontrado.»',
            'Dado que tengo varios perfiles, cuando toco uno en «¿Quién va a jugar?», entonces queda como perfil activo.'],
    },
    {
        'id': 'HU-05', 'titulo': 'Aplicar el cribado', 'actor': 'Adulto responsable', 'prioridad': 'Alta', 'rf': ['RF-05'],
        'quiero': 'que el niño resuelva la prueba de 32 tareas y ver su nivel de riesgo',
        'para': 'decidir si conviene consultar a un especialista',
        'criterios': [
            'Dado un perfil de 7 a 12 años con consentimiento y el servicio disponible, cuando pulso «Comenzar», '
            'entonces la prueba presenta 32 tareas en orden aleatorio e indica «Tarea X de 32».',
            'Dado un perfil fuera de ese rango de edad, cuando intento empezar, entonces veo «Prueba para niños de 7 a 12 años» y la prueba no se abre.',
            'Dado que el niño responde una tarea, cuando acierta o falla, entonces la pantalla reacciona igual en los dos casos.',
            'Dado que el niño terminó las 32 tareas, cuando el servicio responde, entonces veo el nivel (Bajo, Medio, '
            'Alto o No concluyente), la recomendación y el aviso de que no constituye un diagnóstico.',
            'Dado que el resultado es no concluyente, cuando lo leo, entonces no aparecen la probabilidad ni la confianza.',
            'Dado que no hay conexión al terminar, cuando vuelve el servicio, entonces la prueba se evalúa sola y veo '
            '«Se evaluó una prueba de cribado que estaba pendiente».',
            'Dado un resultado, cuando pulso «Compartir informe (PDF)», entonces obtengo el informe con el nivel, la recomendación y el aviso.'],
    },
    {
        'id': 'HU-06', 'titulo': 'Practicar con juegos', 'actor': 'Estudiante', 'prioridad': 'Media', 'rf': ['RF-06'],
        'quiero': 'jugar con letras, sonidos y palabras',
        'para': 'practicar sin que el juego sea una prueba',
        'criterios': [
            'Dado el menú de juegos, cuando lo abro, entonces veo cinco juegos con «Actividades lúdicas · sin resultado de cribado».',
            'Dado un juego, cuando lo termino, entonces jugué 10 rondas y veo «¡Juego terminado!» con 1 a 3 estrellas.',
            'Dado que respondo una ronda, cuando acierto o fallo, entonces veo «¡Muy bien!» o «¡Casi!».',
            'Dado el dictado y la palabra «escuela», cuando escribo «ezcuela», entonces la ronda cuenta como acierto '
            '(similitud 0,86) y veo la palabra correcta junto a la mía.',
            'Dado el dictado y la palabra «sol», cuando escribo «sal», entonces la ronda no cuenta como acierto (similitud 0,67).',
            'Dado un juego terminado, cuando el adulto abre las estadísticas, entonces la sesión aparece en «Práctica» y '
            'no hay ninguna predicción asociada.'],
    },
    {
        'id': 'HU-07', 'titulo': 'Retomar una actividad', 'actor': 'Adulto responsable', 'prioridad': 'Media', 'rf': ['RF-07'],
        'quiero': 'continuar una prueba o un juego que quedó a medias',
        'para': 'no obligar al niño a repetir lo que ya hizo',
        'criterios': [
            'Dado que el niño salió de la prueba en la tarea 12, cuando vuelvo antes de 24 horas, entonces veo «Prueba '
            'sin terminar» con «11 de 32 tareas completadas.» y los botones «Continuar» y «Empezar de nuevo».',
            'Dado que pasaron más de 24 horas, cuando intento continuar, entonces veo «Ese avance ya no está disponible.»',
            'Dado un juego interrumpido, cuando lo abro desde «Actividades recientes», entonces continúa en la ronda que quedó a medias.',
            'Dado el avance de un perfil, cuando elijo otro perfil, entonces ese avance no aparece.'],
    },
    {
        'id': 'HU-08', 'titulo': 'Organizar mis aulas', 'actor': 'Docente', 'prioridad': 'Media', 'rf': ['RF-08'],
        'quiero': 'crear aulas y ubicar en ellas a mis alumnos',
        'para': 'ver a cada grupo por separado',
        'criterios': [
            'Dado el modo docente activado, cuando escribo un nombre y pulso «Crear aula», entonces el aula aparece en el selector.',
            'Dado que ya tengo un aula con ese nombre, cuando intento crearla, entonces veo «Ya tienes un aula con ese nombre.»',
            'Dado que no activé el modo docente, cuando abro «Perfil docente», entonces veo «Modo docente desactivado» y '
            'el botón «Activar modo docente».',
            'Dado un alumno, cuando elijo «Cambiar aula», entonces pasa al aula elegida o queda en «Mis niños · sin aula».',
            'Dado un aula con alumnos, cuando abro el seguimiento, entonces veo a cada uno con el estado de su actividad y puedo filtrarlos.'],
    },
    {
        'id': 'HU-09', 'titulo': 'Asignar una actividad', 'actor': 'Docente', 'prioridad': 'Alta', 'rf': ['RF-09'],
        'quiero': 'asignar a un alumno el cribado o un juego y darle un código',
        'para': 'que lo resuelva en un dispositivo sin entrar a mi cuenta',
        'criterios': [
            'Dado un alumno sin actividad en curso, cuando elijo una actividad en «Asignar actividad», entonces su tarjeta muestra «Por iniciar».',
            'Dado un alumno de menos de 7 o más de 12 años, cuando abro la lista, entonces el cribado aparece bloqueado '
            'con «Solo para niños de 7 a 12 años».',
            'Dado que pulso «Iniciar actividad», cuando se genera el código, entonces veo 4 dígitos y «Vence en m:ss · sirve una sola vez».',
            'Dado un código sin usar, cuando genero otro, entonces el anterior deja de servir.',
            'Dado que pulso «Usar este dispositivo» y confirmo, cuando se cierra mi sesión, entonces el dispositivo '
            'muestra solo la actividad del alumno.',
            'Dado una actividad sin entregar, cuando elijo «Cancelar actividad» y confirmo, entonces desaparece y puedo asignar otra.'],
    },
    {
        'id': 'HU-10', 'titulo': 'Entrar con mi código', 'actor': 'Estudiante', 'prioridad': 'Alta', 'rf': ['RF-10'],
        'quiero': 'escribir el código que me dio el adulto',
        'para': 'abrir mi actividad sin usuario ni contraseña',
        'criterios': [
            'Dado un código vigente, cuando lo escribo en «Soy estudiante» y pulso «Entrar», entonces veo mi actividad y el botón «Empezar actividad».',
            'Dado un código vencido, ya usado o equivocado, cuando lo envío, entonces veo «El código no está disponible. '
            'Pide uno nuevo al adulto.»',
            'Dado que escribí menos de cuatro números, cuando pulso «Entrar», entonces veo «Escribe los cuatro números del código.»',
            'Dado que fallé seis veces seguidas, cuando lo intento de nuevo, entonces debo esperar para volver a probar.',
            'Dado que entré con el código, cuando uso la aplicación, entonces solo veo esa actividad, sin perfiles ni historial.'],
    },
    {
        'id': 'HU-11', 'titulo': 'Continuar mi actividad sin perder lo hecho', 'actor': 'Estudiante', 'prioridad': 'Media', 'rf': ['RF-11'],
        'quiero': 'que se guarde cada ronda que termino',
        'para': 'seguir donde me quedé si salgo o cambio de dispositivo',
        'criterios': [
            'Dado que terminé una ronda, cuando hay conexión, entonces queda guardada en el servicio y el adulto ve «N de M».',
            'Dado que salí con 4 rondas hechas, cuando entro con un código nuevo, entonces veo «Llevas 4 de 10 rondas. Sigues en la ronda 5.»',
            'Dado que no hubo conexión al terminar una ronda, cuando vuelve, entonces la ronda se envía sin que yo la repita.',
            'Dado una ronda ya guardada, cuando llega otra versión de esa ronda, entonces el servicio la rechaza y conserva la primera.',
            'Dado que llevo más de 2 minutos sin avanzar, cuando el adulto mira mi tarjeta, entonces la ve «En pausa».'],
    },
    {
        'id': 'HU-12', 'titulo': 'Entregar la actividad y obtener el resultado', 'actor': 'Docente', 'prioridad': 'Alta', 'rf': ['RF-12'],
        'quiero': 'que la actividad que entrega el alumno quede guardada y, si es un cribado, tenga su resultado',
        'para': 'no repetir la prueba cuando el servicio falla',
        'criterios': [
            'Dado que el alumno completó todas las rondas, cuando pulsa «Entregar actividad», entonces ve «¡Terminaste!» '
            'y «Entregaste la actividad. Devuelve el dispositivo al adulto.»',
            'Dado que faltan rondas, cuando intenta entregar, entonces el servicio responde «Completa todas las rondas antes de entregar.»',
            'Dado un juego entregado, cuando miro la tarjeta, entonces dice «Finalizada» y no hay predicción.',
            'Dado un cribado entregado con el modelo disponible, cuando abro «Historial», entonces veo «Riesgo orientativo: {nivel}.» y la recomendación.',
            'Dado un cribado entregado sin el modelo, cuando miro la tarjeta, entonces dice «Pendiente de resultado» y '
            'ofrece «Consultar resultado».',
            'Dado que pulso «Consultar resultado» con el modelo disponible, cuando termina, entonces la actividad queda '
            '«Finalizada» con su resultado, sin que el alumno repita la prueba.'],
    },
    {
        'id': 'HU-13', 'titulo': 'Consultar los resultados de un niño', 'actor': 'Adulto responsable', 'prioridad': 'Alta', 'rf': ['RF-13'],
        'quiero': 'ver las pruebas que ha hecho cada niño y cómo ha cambiado su resultado',
        'para': 'seguir su evolución y llevar el informe a un especialista',
        'criterios': [
            'Dado un perfil con pruebas, cuando pulso «Ver resultados», entonces veo «Resumen», «Historial» y «Práctica».',
            'Dado el resumen, cuando lo abro, entonces veo el número de pruebas, la probabilidad promedio, el tiempo '
            'total y la gráfica de evolución.',
            'Dado una prueba no concluyente, cuando miro el resumen, entonces no cuenta en el promedio ni en la gráfica y un aviso lo explica.',
            'Dado el historial, cuando lo abro, entonces las pruebas aparecen de la más reciente a la más antigua con su nivel.',
            'Dado una prueba del historial, cuando pulso «Compartir informe PDF», entonces obtengo `cribado_dislexia_AAAA-MM-DD.pdf`.',
            'Dado un perfil sin pruebas, cuando abro sus resultados, entonces veo «{nombre} aún no tiene resultados».'],
    },
]

# ---------------------------------------------------------------------------- casos de uso
CASOS_USO = [
    {
        'id': 'CU-01', 'nombre': 'Registrar y administrar la cuenta', 'archivo': 'registrar_cuenta',
        'actores': ['Adulto responsable'], 'apoyo': [],
        'incluye': ['Validar los datos', 'Aceptar los términos', 'Abrir la sesión'],
        'extiende': [('Activar el modo docente', 'marca «Soy profesor/a»'), ('Eliminar la cuenta', 'lo pide en «Mi perfil»')],
        'proposito': 'Crear la cuenta del adulto y dejarla con la sesión abierta.',
        'precondiciones': ['La aplicación está instalada y el servicio responde.', 'El adulto no tiene una sesión abierta.'],
        'disparador': 'El adulto pulsa «Crear cuenta» en la pantalla de acceso.',
        'flujo': ['El adulto escribe nombre, edad, usuario, correo y contraseña, y repite la contraseña.',
                  'El adulto lee y acepta los términos y condiciones.',
                  'La aplicación valida cada campo y envía el registro.',
                  'El servicio comprueba que el usuario y el correo no existen, guarda la cuenta con la contraseña '
                  'resumida y crea su espacio personal.',
                  'El servicio abre una sesión y devuelve los testigos.',
                  'La aplicación guarda los testigos cifrados y muestra la pantalla de inicio.'],
        'alternos': [('3a', 'Un campo no cumple su regla: la aplicación marca el campo y no envía nada.'),
                     ('2a', 'No acepta los términos: «Acepta los términos para crear tu cuenta.»'),
                     ('4a', 'Usuario o correo ya registrados: «El usuario o el correo ya está registrado.»'),
                     ('1a', 'Marca «Soy profesor/a»: la cuenta se crea con el modo docente.'),
                     ('6a', 'Más adelante, en «Mi perfil», corrige su nombre y su edad o elimina la cuenta con todos sus datos.')],
        'postcondiciones': ['Existe la cuenta, con su espacio personal y una sesión abierta.'],
    },
    {
        'id': 'CU-02', 'nombre': 'Iniciar y cerrar sesión', 'archivo': 'iniciar_cerrar_sesion',
        'actores': ['Adulto responsable'], 'apoyo': [],
        'incluye': ['Verificar las credenciales', 'Guardar la sesión cifrada'],
        'extiende': [('Renovar la sesión', 'el testigo de acceso está por vencer'), ('Cerrar la sesión', 'lo pide el adulto')],
        'proposito': 'Identificar al adulto y mantener su sesión hasta que la cierre.',
        'precondiciones': ['El adulto tiene una cuenta activa.'],
        'disparador': 'El adulto pulsa «Iniciar Sesión».',
        'flujo': ['El adulto escribe su usuario y su contraseña.',
                  'La aplicación envía las credenciales.',
                  'El servicio busca la cuenta, verifica la contraseña y registra una sesión.',
                  'El servicio devuelve el testigo de acceso (15 minutos), el de renovación (30 días) y los datos de la cuenta.',
                  'La aplicación guarda los testigos cifrados, sincroniza perfiles y resultados y muestra el inicio.'],
        'alternos': [('3a', 'Usuario inexistente o contraseña incorrecta: «Usuario o contraseña incorrectos.»'),
                     ('5a', 'El testigo de acceso va a vencer: la aplicación lo renueva y sustituye los dos testigos.'),
                     ('5b', 'La renovación falla: «La sesión ha expirado. Inicia sesión de nuevo.» y vuelve al acceso.'),
                     ('5c', 'El adulto elige «Cerrar sesión» y confirma: el servicio revoca la sesión y la aplicación borra los testigos.')],
        'postcondiciones': ['Hay una sesión abierta, o la sesión quedó revocada si el adulto la cerró.'],
    },
    {
        'id': 'CU-03', 'nombre': 'Recuperar la contraseña', 'archivo': 'recuperar_contrasena',
        'actores': ['Adulto responsable'], 'apoyo': [('Servicio de correo', 'Enviar el código al correo')],
        'incluye': ['Enviar el código al correo', 'Confirmar el código y la contraseña nueva', 'Revocar las sesiones abiertas'],
        'extiende': [],
        'proposito': 'Elegir una contraseña nueva con un código enviado al correo registrado.',
        'precondiciones': ['El adulto tiene una cuenta con un correo al que puede entrar.'],
        'disparador': 'El adulto pulsa «¿Olvidaste tu contraseña?».',
        'flujo': ['El adulto escribe su correo y pulsa «Enviar código».',
                  'El servicio genera un código válido 15 minutos, guarda su huella y lo envía por correo.',
                  'La aplicación muestra «Si el correo está registrado, recibirás un código de recuperación.»',
                  'El adulto escribe el código y la contraseña nueva dos veces.',
                  'El servicio comprueba el código, cambia la contraseña, lo marca como usado y revoca las sesiones de la cuenta.',
                  'La aplicación muestra «Contraseña restablecida. Inicia sesión de nuevo.»'],
        'alternos': [('2a', 'El correo no pertenece a ninguna cuenta: no se envía nada y la respuesta es la misma.'),
                     ('5a', 'Código equivocado, usado o vencido: «El código no es válido o ha caducado.»'),
                     ('4a', 'Las contraseñas no coinciden: «Las contraseñas no coinciden.»'),
                     ('2b', 'El correo no puede enviarse: «No se pudo enviar el correo. Inténtalo más tarde.»')],
        'postcondiciones': ['La cuenta tiene la contraseña nueva y ninguna sesión abierta.'],
    },
    {
        'id': 'CU-04', 'nombre': 'Gestionar perfiles de niños', 'archivo': 'gestionar_perfiles',
        'actores': ['Adulto responsable'], 'apoyo': [],
        'incluye': ['Registrar el consentimiento', 'Validar la edad de 7 a 12 años'],
        'extiende': [('Editar un perfil', 'elige «Editar perfil»'), ('Eliminar un perfil y sus resultados', 'elige «Eliminar perfil»'),
                     ('Elegir el perfil activo', 'toca la tarjeta')],
        'proposito': 'Mantener la ficha de cada niño de la cuenta.',
        'precondiciones': ['El adulto tiene la sesión abierta.'],
        'disparador': 'El adulto abre «Perfiles» y pulsa «Nuevo perfil».',
        'flujo': ['El adulto escribe el nombre y elige la edad o la fecha de nacimiento, el género y los idiomas.',
                  'El adulto marca el consentimiento del representante.',
                  'La aplicación valida los datos y envía el perfil.',
                  'El servicio lo guarda asociado a la cuenta.',
                  'La aplicación lo guarda también en el dispositivo y muestra «Perfil creado».'],
        'alternos': [('2a', 'Sin consentimiento: «Debes aceptar el consentimiento para crear el perfil».'),
                     ('3a', 'Edad fuera de 7 a 12 años: el perfil no se guarda.'),
                     ('5a', 'Editar: cambia los datos y ve «Perfil actualizado».'),
                     ('5b', 'Eliminar: confirma y se borran el perfil, sus resultados, sus asignaciones y sus avances.'),
                     ('5c', 'Elegir: toca un perfil y queda como activo.')],
        'postcondiciones': ['El perfil existe en el servicio y en el dispositivo, o fue eliminado de ambos.'],
    },
    {
        'id': 'CU-05', 'nombre': 'Realizar el cribado', 'archivo': 'realizar_cribado',
        'actores': ['Adulto responsable', 'Estudiante'], 'apoyo': [('Servicio de voz', 'Resolver las 32 tareas')],
        'incluye': ['Comprobar edad, consentimiento y conexión', 'Resolver las 32 tareas', 'Calcular el resultado con el modelo',
                    'Mostrar nivel, recomendación y aviso'],
        'extiende': [('Dejar la prueba en espera', 'el servicio no responde'), ('Compartir el informe PDF', 'lo pide el adulto')],
        'proposito': 'Obtener el nivel de riesgo orientativo de un niño a partir de 32 tareas.',
        'precondiciones': ['El adulto tiene la sesión abierta.', 'El perfil activo tiene de 7 a 12 años y consentimiento.',
                           'El servicio responde.'],
        'disparador': 'El adulto toca «Prueba de cribado» en el inicio.',
        'flujo': ['La aplicación comprueba el perfil, la edad, el consentimiento y la conexión, y el adulto confirma «Comenzar».',
                  'La aplicación presenta la bienvenida y entrega el dispositivo al niño.',
                  'Por cada tarea, la aplicación lee la instrucción, el niño responde y se guarda el avance.',
                  'Al completar las 32 tareas, la aplicación guarda la prueba en el dispositivo y la envía.',
                  'El servicio valida la sesión, el perfil y las 32 rondas, calcula las variables y consulta el modelo.',
                  'El servicio guarda la sesión, las rondas y el resultado, y lo devuelve.',
                  'La aplicación muestra el nivel, la recomendación y el aviso de que no es un diagnóstico.'],
        'alternos': [('1a', 'Edad fuera de 7 a 12 años: «Prueba para niños de 7 a 12 años».'),
                     ('3a', 'El niño sale: «¿Quieres salir?»; el avance se conserva 24 horas (CU-07).'),
                     ('4a', 'El servicio no responde: la prueba queda en espera y se reenvía al volver la conexión.'),
                     ('6a', 'El envío ya estaba registrado: el servicio devuelve el resultado guardado.'),
                     ('7a', 'Resultado no concluyente: no se muestran probabilidad ni confianza y se sugiere repetir la prueba.'),
                     ('7b', 'El adulto pulsa «Compartir informe (PDF)».')],
        'postcondiciones': ['El resultado está guardado en el servicio y en el dispositivo, o la prueba queda en espera.'],
    },
    {
        'id': 'CU-06', 'nombre': 'Practicar con juegos', 'archivo': 'practicar_juegos',
        'actores': ['Adulto responsable', 'Estudiante'], 'apoyo': [('Servicio de voz', 'Jugar las 10 rondas')],
        'incluye': ['Elegir un juego', 'Jugar las 10 rondas', 'Guardar el resultado en el dispositivo'],
        'extiende': [('Evaluar el dictado con la distancia de edición', 'el juego es Dictado Auditivo')],
        'proposito': 'Que el niño practique con un juego sin producir un resultado de cribado.',
        'precondiciones': ['El adulto tiene la sesión abierta y un perfil activo.'],
        'disparador': 'El adulto o el niño toca «Juegos de práctica».',
        'flujo': ['La aplicación muestra los cinco juegos.',
                  'El niño elige uno y la aplicación lee sus instrucciones.',
                  'El niño juega cada ronda y recibe «¡Muy bien!» o «¡Casi!».',
                  'La aplicación guarda el avance tras cada ronda.',
                  'Al terminar la ronda 10, la aplicación guarda el resultado en el dispositivo y muestra las estrellas.'],
        'alternos': [('3a', 'En el dictado, la aplicación calcula la similitud con la distancia de Levenshtein y muestra la palabra correcta.'),
                     ('3b', 'La voz no responde: aviso y botón «Escuchar de nuevo».'),
                     ('4a', 'El niño sale: la partida queda en «Actividades recientes» (CU-07).')],
        'postcondiciones': ['La sesión de práctica queda en el dispositivo. No se solicitó ninguna predicción.'],
    },
    {
        'id': 'CU-07', 'nombre': 'Reanudar una actividad', 'archivo': 'reanudar_actividad',
        'actores': ['Adulto responsable'], 'apoyo': [],
        'incluye': ['Consultar las actividades recientes', 'Recuperar el avance guardado'],
        'extiende': [('Empezar de nuevo', 'lo elige el adulto'), ('Descartar el avance vencido', 'pasaron más de 24 horas')],
        'proposito': 'Continuar una prueba o un juego que quedó a medias.',
        'precondiciones': ['El perfil activo tiene una prueba o un juego sin terminar.'],
        'disparador': 'El adulto toca una entrada de «Actividades recientes».',
        'flujo': ['La aplicación lista las actividades sin terminar del perfil con las tareas o rondas guardadas.',
                  'El adulto elige una y pulsa «Continuar».',
                  'La aplicación recupera el avance y abre la actividad en la tarea o ronda siguiente.',
                  'El niño continúa hasta terminar (CU-05 o CU-06).'],
        'alternos': [('2a', 'Elige «Empezar de nuevo»: el avance se borra y la prueba vuelve a la tarea 1.'),
                     ('3a', 'El avance del cribado tiene más de 24 horas: «Ese avance ya no está disponible.»'),
                     ('3b', 'La ronda de un juego quedó a medias: se repite.')],
        'postcondiciones': ['La actividad continúa desde el avance guardado.'],
    },
    {
        'id': 'CU-08', 'nombre': 'Administrar aulas', 'archivo': 'administrar_aulas',
        'actores': ['Docente'], 'apoyo': [],
        'incluye': ['Comprobar el modo docente'],
        'extiende': [('Crear un aula', 'pulsa «Nueva aula»'), ('Ubicar a un alumno en un aula', 'elige «Cambiar aula»'),
                     ('Crear un perfil en el aula', 'pulsa «Crear perfil en aula»')],
        'proposito': 'Organizar a los alumnos en aulas y verlos por grupo.',
        'precondiciones': ['El docente tiene la sesión abierta y el modo docente activado.'],
        'disparador': 'El docente abre «Perfil docente» y entra a «Seguimiento de estudiantes».',
        'flujo': ['La aplicación pide el tablero al servicio y muestra aulas y alumnos.',
                  'El docente pulsa «Nueva aula» y escribe el nombre.',
                  'El servicio comprueba el modo docente y que el nombre no se repite, y crea el aula.',
                  'El docente elige «Cambiar aula» en un alumno y selecciona el aula.',
                  'El servicio cierra la matrícula anterior y abre la nueva.',
                  'La aplicación muestra a los alumnos del aula con el estado de su actividad.'],
        'alternos': [('3a', 'Modo docente desactivado: «Activa el modo docente para crear aulas.»'),
                     ('3b', 'Nombre repetido: «Ya tienes un aula con ese nombre.»'),
                     ('4a', 'Elige «Mis niños · sin aula»: el alumno queda sin aula.')],
        'postcondiciones': ['El aula existe y cada alumno tiene, como máximo, una matrícula activa.'],
    },
    {
        'id': 'CU-09', 'nombre': 'Asignar una actividad', 'archivo': 'asignar_actividad',
        'actores': ['Docente'], 'apoyo': [],
        'incluye': ['Elegir el alumno y la actividad', 'Generar el código de 4 dígitos'],
        'extiende': [('Cancelar la asignación', 'aún no se entregó'), ('Entregar este dispositivo al estudiante', 'pulsa «Usar este dispositivo»')],
        'proposito': 'Encargar a un alumno el cribado o un juego y darle el código para abrirlo.',
        'precondiciones': ['El docente tiene la sesión abierta.', 'El alumno tiene consentimiento y ninguna actividad sin entregar.'],
        'disparador': 'El docente pulsa «Asignar actividad» en la tarjeta del alumno.',
        'flujo': ['La aplicación muestra el catálogo: la prueba de cribado y los cinco juegos.',
                  'El docente elige la actividad.',
                  'El servicio crea la asignación en estado «Por iniciar».',
                  'El docente pulsa «Iniciar actividad».',
                  'El servicio genera un código de 4 dígitos válido 10 minutos y anula los anteriores.',
                  'El docente entrega el código al estudiante o pulsa «Usar este dispositivo».'],
        'alternos': [('2a', 'Alumno fuera de 7 a 12 años: el cribado aparece bloqueado.'),
                     ('3a', 'Ya hay una actividad sin entregar: «Continúa o cancela primero la actividad asignada.»'),
                     ('5a', 'El código vence sin usarse: «El código venció. Cierra y genera otro.»'),
                     ('6a', 'El docente elige «Cancelar actividad»: se borran la asignación, sus rondas y sus códigos.')],
        'postcondiciones': ['Existe una asignación sin entregar y un código vigente para abrirla.'],
    },
    {
        'id': 'CU-10', 'nombre': 'Acceder con un código', 'archivo': 'acceder_con_codigo',
        'actores': ['Estudiante'], 'apoyo': [],
        'incluye': ['Validar el código', 'Abrir la sesión de estudiante'],
        'extiende': [('Limitar los intentos fallidos', 'más de 6 en 10 minutos')],
        'proposito': 'Abrir la actividad asignada sin usuario ni contraseña.',
        'precondiciones': ['Existe una asignación sin entregar con un código vigente.'],
        'disparador': 'El estudiante toca «Soy estudiante» en la pantalla de acceso.',
        'flujo': ['El estudiante escribe los cuatro dígitos y pulsa «Entrar».',
                  'El servicio comprueba el código, lo cierra para que no vuelva a usarse y abre una sesión de 2 horas.',
                  'El servicio devuelve el testigo, la actividad y las rondas ya guardadas.',
                  'La aplicación guarda el testigo cifrado y muestra el panel de la actividad.'],
        'alternos': [('1a', 'Menos de cuatro dígitos: «Escribe los cuatro números del código.»'),
                     ('2a', 'Código inexistente, usado o vencido: «El código no está disponible. Pide uno nuevo al adulto.»'),
                     ('2b', 'Demasiados intentos: el servicio pide esperar.')],
        'postcondiciones': ['Hay una sesión de estudiante limitada a esa asignación; el código quedó cerrado.'],
    },
    {
        'id': 'CU-11', 'nombre': 'Sincronizar el avance de la actividad', 'archivo': 'sincronizar_avance',
        'actores': ['Estudiante'], 'apoyo': [('Docente', 'Mostrar el avance al adulto')],
        'incluye': ['Comenzar la actividad', 'Guardar cada ronda en el servicio', 'Mostrar el avance al adulto'],
        'extiende': [('Continuar con un código nuevo', 'salió de la actividad')],
        'proposito': 'Conservar en el servicio cada ronda que el estudiante completa.',
        'precondiciones': ['El estudiante tiene una sesión abierta con su código (CU-10).'],
        'disparador': 'El estudiante pulsa «Empezar actividad» o «Continuar actividad».',
        'flujo': ['La aplicación avisa al servicio de que la actividad comenzó.',
                  'El estudiante completa una ronda.',
                  'La aplicación la guarda en el dispositivo y envía la lista acumulada de rondas.',
                  'El servicio comprueba el orden y los valores, y añade las rondas nuevas.',
                  'El docente ve en la tarjeta del alumno «N de M» y la hora del último avance.',
                  'Los pasos 2 a 5 se repiten hasta la última ronda.'],
        'alternos': [('3a', 'Sin conexión: la ronda queda en el dispositivo y se envía en el siguiente intento.'),
                     ('4a', 'Una ronda ya guardada llega distinta: «Las rondas sincronizadas no pueden modificarse.»'),
                     ('6a', 'El estudiante sale: con un código nuevo continúa en la ronda siguiente.'),
                     ('5a', 'Pasan 2 minutos sin avance: el docente ve «En pausa».')],
        'postcondiciones': ['Las rondas completadas están guardadas en el servicio y no pueden cambiar.'],
    },
    {
        'id': 'CU-12', 'nombre': 'Entregar la actividad asignada', 'archivo': 'entregar_actividad',
        'actores': ['Estudiante'], 'apoyo': [('Docente', 'Solicitar de nuevo la evaluación')],
        'incluye': ['Guardar la sesión y las rondas'],
        'extiende': [('Calcular el resultado del cribado', 'la actividad es el cribado'),
                     ('Dejar el resultado pendiente', 'el modelo no responde'),
                     ('Solicitar de nuevo la evaluación', 'el resultado está pendiente')],
        'proposito': 'Cerrar la actividad asignada y, si es un cribado, obtener su resultado.',
        'precondiciones': ['El estudiante completó todas las rondas de la actividad (CU-11).'],
        'disparador': 'El estudiante pulsa «Entregar actividad».',
        'flujo': ['La aplicación envía todas las rondas.',
                  'El servicio comprueba que están completas y guarda la sesión de actividad y sus rondas.',
                  'Si es un juego, el servicio marca la asignación «Finalizada».',
                  'Si es un cribado, el servicio calcula el resultado con el modelo, lo guarda y marca la asignación «Finalizada».',
                  'La aplicación muestra «¡Terminaste!» y «Devuelve el dispositivo al adulto.»',
                  'El docente consulta el nivel y la recomendación en «Historial».'],
        'alternos': [('2a', 'Faltan rondas: «Completa todas las rondas antes de entregar.»'),
                     ('4a', 'El modelo no responde: la entrega se conserva y la asignación queda «Pendiente de resultado».'),
                     ('4b', 'El docente pulsa «Consultar resultado»: el servicio repite la evaluación y completa la asignación.'),
                     ('1a', 'La entrega se repite: el servicio responde igual y no duplica el resultado.')],
        'postcondiciones': ['La actividad está entregada y no puede cancelarse; el cribado tiene resultado o queda pendiente de él.'],
    },
    {
        'id': 'CU-13', 'nombre': 'Consultar resultados e historial', 'archivo': 'consultar_resultados',
        'actores': ['Adulto responsable'], 'apoyo': [],
        'incluye': ['Obtener los resultados de la cuenta'],
        'extiende': [('Ver el resumen y la evolución', 'pestaña «Resumen»'), ('Ver el historial de pruebas', 'pestaña «Historial»'),
                     ('Compartir el informe PDF', 'lo pide el adulto'), ('Ver el historial de un alumno', 'cuenta docente')],
        'proposito': 'Revisar los resultados de un niño y compartirlos con un especialista.',
        'precondiciones': ['El adulto tiene la sesión abierta y al menos un perfil.'],
        'disparador': 'El adulto pulsa «Ver resultados» en la tarjeta de un perfil.',
        'flujo': ['La aplicación obtiene del servicio los resultados de la cuenta y los guarda en el dispositivo.',
                  'La aplicación muestra «Estadísticas de {nombre}» con «Resumen», «Historial» y «Práctica».',
                  'El adulto revisa el número de pruebas, la probabilidad promedio y la gráfica de evolución.',
                  'El adulto abre «Historial» y ve cada prueba con su nivel, su confianza y su tiempo.',
                  'El adulto pulsa «Compartir informe PDF» en una prueba y elige cómo enviarlo.'],
        'alternos': [('2a', 'El perfil no tiene pruebas: «{nombre} aún no tiene resultados».'),
                     ('3a', 'Hay pruebas no concluyentes: no entran en el promedio ni en la gráfica, y un aviso lo explica.'),
                     ('5a', 'El informe no se genera: «No se pudo generar el informe PDF».'),
                     ('4a', 'En una cuenta docente, «Historial» de un alumno lista sus actividades entregadas con el nivel y la recomendación.')],
        'postcondiciones': ['Ningún dato cambia. El adulto dispone del informe en PDF si lo generó.'],
    },
]

for _rf, _hu, _cu in zip(RF, HU, CASOS_USO):
    _rf['hu'], _rf['cu'] = _hu['id'], _cu['id']
    _hu['cu'] = _cu['id']
    _cu['rf'], _cu['hu'] = _rf['id'], _hu['id']
    _hu['pruebas'] = _rf['pruebas']

RNF_POR_RF = {
    'RF-01': ['RNF-01', 'RNF-02', 'RNF-03'], 'RF-02': ['RNF-01', 'RNF-02', 'RNF-03', 'RNF-05'], 'RF-03': ['RNF-01', 'RNF-02'],
    'RF-04': ['RNF-01', 'RNF-03'], 'RF-05': ['RNF-04', 'RNF-05', 'RNF-06', 'RNF-07'], 'RF-06': ['RNF-04', 'RNF-05'],
    'RF-07': ['RNF-05'], 'RF-08': ['RNF-01'], 'RF-09': ['RNF-01', 'RNF-03'], 'RF-10': ['RNF-01', 'RNF-03'],
    'RF-11': ['RNF-05', 'RNF-06'], 'RF-12': ['RNF-05', 'RNF-07'], 'RF-13': ['RNF-01', 'RNF-07'],
}
