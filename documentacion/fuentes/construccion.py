"""Documentos de construcción: implementación (IMP-01), integración (INT-01), pruebas (PRU-01),
despliegue (DEP-01), memoria técnica (MTD-01) e índice (IND-01)."""

from diseno import DIAGRAMAS_UML
from formato import Documento
from especificacion import FASES_CRIBADO, HU, JUEGOS, NIVELES, RF, RNF
from rutas import (ARQUITECTURA, CASOS_DE_USO, DICCIONARIO, NOMBRE_DOCUMENTO, TRAZABILIDAD, diagrama, documento)

VERSIONES = [
    ('Aplicación móvil', '1.3.18 (compilación 22)', '`v2.0/dyslexia_app/pubspec.yaml`'),
    ('Modelo de cribado', '5.3.0', '`v2.0/web/backend/ml_artifacts/v5.3.0/model_card.json`'),
    ('Esquema de la base central', '27 tablas', '`v2.0/web/backend/migraciones/esquema_escolar.sql`'),
    ('Esquema de la base local', '7', '`lib/data/services/db/database_service.dart`'),
]

PRUEBAS_SERVICIO = [
    ('`test_api.py`', '23', 'Clave del cliente, salud, contrato y validaciones de la evaluación: 32 rondas, edad y valores.'),
    ('`test_mobile_auth.py`', '23', 'Registro, resumen de la contraseña, acceso, rotación y vencimiento de testigos, cierre, '
                                    'aislamiento entre cuentas, borrado en cascada, recuperación, perfiles de 7 a 12 años y reenvíos.'),
    ('`test_speech.py`', '19', 'Autorización y validación de la voz, nombres de las letras en español, frases grabadas, caché, errores del proveedor y formato del audio.'),
    ('`test_learning.py`', '7', 'Aulas y asignaciones, código de un solo uso, vencimiento y límite de intentos, entrega sin '
                                'modelo y reintento, orden de las tareas, práctica sin predicción y cancelación.'),
    ('`test_inference.py`', '8', 'Reglas del resultado no concluyente y de los niveles; el riesgo crece con los fallos.'),
    ('`test_database_config.py`', '5', 'Conexión local y conexión a TiDB con TLS; salud con la base caída.'),
    ('`test_modelo_escolar_tidb.py`', '4', 'Esquema de 27 tablas y sus claves foráneas sobre TiDB.'),
]
PRUEBAS_MODELO = [
    ('`test_ml_core.py`', '19', 'Cálculo de las variables y validación de la entrada: edad de 7 a 12, 32 rondas y valores negativos.'),
    ('`test_train_mobile_mlp.py`', '3', 'Entrenamiento, exportación y carga del paquete del modelo en el servicio.'),
    ('`test_train_ensemble.py`', '5', 'Modelo 5.3.0: variables por habilidad, elección del umbral y efecto monótono del acierto.'),
    ('`test_audit_mlp.py`', '2', 'Auditoría de las métricas.'),
    ('`test_experiment_mlp_precision.py`', '2', 'Selección del umbral.'),
    ('`test_experiment_tablet_mlp.py`', '2', 'El umbral no sacrifica sensibilidad; una ronda sin intentos es un dato faltante.'),
    ('`test_benchmark_dytective_transfer.py`', '1', 'Ninguna fila de tableta entra en el entrenamiento.'),
]
PRUEBAS_APP = [
    ('`screening_contract_test.dart`', 'Contrato de 32 tareas y 7 fases, métricas, datos del perfil y vencimiento de 24 horas.'),
    ('`screening_flow_test.dart`', 'Flujo completo de la prueba: intentos, opciones aleatorias y reanudación.'),
    ('`lumi_voice_test.dart`', 'Lumi guía las siete fases sin dar pistas; todo está grabado con una sola voz y las frases suenan sin conexión.'),
    ('`screening_presentation_test.dart`', 'Acierto y fallo se ven igual; una conclusión por nivel; informe no concluyente.'),
    ('`screening_layout_test.dart`', 'Las 32 tareas caben completas en la pantalla.'),
    ('`screening_progress_service_test.dart`', 'Guardado y lectura del avance de la prueba.'),
    ('`dictation_evaluator_test.dart`', 'Distancia de edición y similitud del dictado.'),
    ('`child_experience_test.dart`', 'Teclado del dictado y vocabulario de tareas y rondas.'),
    ('`games_layout_test.dart`', 'Los cinco juegos caben completos en la pantalla.'),
    ('`game_instructions_dialog_test.dart`', 'Instrucciones de cada juego y su lectura en voz alta.'),
    ('`kids_ui_test.dart`', 'Estrellas, retroalimentación, sonidos y volumen.'),
    ('`practice_resume_test.dart` y `resume_flows_test.dart`', 'Reanudación de juegos y pruebas; avance separado por perfil.'),
    ('`mobile_api_client_test.dart`', 'Renovación de la sesión, peticiones simultáneas, revocación y fallos de red.'),
    ('`central_account_migration_test.dart` y `local_auth_persistence_test.dart`', 'Cuenta central, persistencia local y migración de la base de la versión 1 a la 7.'),
    ('`password_hashing_test.dart`', 'Vectores de PBKDF2-HMAC-SHA256.'),
    ('`eva_audio_test.dart` y `speech_concurrency_test.dart`', 'Voz desde el servicio: formato, cancelación, caché y fallos.'),
    ('`learning_dashboard_test.dart`', 'Seguimiento del docente: acción por estado y cribado solo en la edad prevista.'),
    ('`student_activity_repository_test.dart`', 'Acceso con código y avance del estudiante.'),
    ('`teacher_flow_test.dart` y `home_navigation_test.dart`', 'Menú según el rol, términos en el registro y texto ampliado.'),
    ('`child_date_picker_test.dart`', 'Fecha de nacimiento y edad limitada de 7 a 12 años.'),
    ('`ui_theme_and_screens_test.dart`, `validation_fixes_test.dart` y `widget_test.dart`', 'Tema, acceso, panel del código, estadísticas, historial y componentes comunes.'),
]

CASOS_PRUEBA = [
    ('CP-01', 'RF-01', 'Registro con un usuario o un correo ya existentes.', 'Responde 409 y no modifica la cuenta.', '`test_mobile_auth.py`'),
    ('CP-02', 'RF-01', 'Eliminación de la cuenta.', 'No quedan cuentas, perfiles, resultados, rondas ni sesiones.', '`test_mobile_auth.py`'),
    ('CP-03', 'RF-02', 'Renovación de la sesión.', 'Los testigos anteriores dejan de valer.', '`test_mobile_auth.py`'),
    ('CP-04', 'RF-02', 'Fallo de red con una sesión válida.', 'La sesión se conserva.', '`mobile_api_client_test.dart`'),
    ('CP-05', 'RF-03', 'Solicitud de recuperación y uso del código.', 'Respuesta genérica; el código sirve una vez y revoca las sesiones.', '`test_mobile_auth.py`'),
    ('CP-06', 'RF-04', 'Consulta de un perfil de otra cuenta.', 'Responde 404.', '`test_mobile_auth.py`'),
    ('CP-07', 'RF-04', 'Perfil con edad fuera de 7 a 12 años.', 'El perfil no se guarda.', '`test_mobile_auth.py`; `child_date_picker_test.dart`'),
    ('CP-08', 'RF-05', 'Evaluación con 31 o con 33 rondas.', 'Responde 400.', '`test_api.py`; `test_ml_core.py`'),
    ('CP-09', 'RF-05', 'Reenvío de una prueba ya evaluada.', 'Devuelve el resultado guardado, sin duplicarlo.', '`test_mobile_auth.py`'),
    ('CP-10', 'RF-05', 'Recorrido de las 32 tareas.', 'Produce el contrato que espera el modelo.', '`screening_contract_test.dart`'),
    ('CP-11', 'RF-05', 'Aciertos por debajo de lo observado en el entrenamiento, sin alerta.', 'Nivel «No concluyente»; una alerta no cambia de nivel.', '`test_inference.py`'),
    ('CP-12', 'RF-05', 'Respuesta correcta y respuesta incorrecta en una tarea.', 'La pantalla reacciona igual.', '`screening_presentation_test.dart`'),
    ('CP-13', 'RF-06', 'Juego asignado y entregado.', 'No se crea ninguna predicción.', '`test_learning.py`'),
    ('CP-14', 'RF-06', 'Dictado de «sol» con la respuesta «solxx».', 'La similitud es 0,6 y la ronda no se acierta.', '`dictation_evaluator_test.dart`'),
    ('CP-15', 'RF-07', 'Avance de la prueba con más de 24 horas.', 'El avance se elimina.', '`screening_contract_test.dart`'),
    ('CP-16', 'RF-07', 'Avance de un perfil consultado desde otro.', 'No aparece.', '`resume_flows_test.dart`'),
    ('CP-17', 'RF-08', 'Aulas y asignaciones de otra cuenta.', 'No se pueden usar.', '`test_learning.py`'),
    ('CP-18', 'RF-09', 'Segundo código para la misma asignación.', 'El primero deja de servir y su dispositivo pierde la sesión.', '`test_learning.py`'),
    ('CP-19', 'RF-10', 'Seis canjes fallidos seguidos.', 'El séptimo responde 429.', '`test_learning.py`'),
    ('CP-20', 'RF-10', 'Sesión de estudiante contra una ruta del adulto.', 'Responde 401.', '`test_learning.py`'),
    ('CP-21', 'RF-11', 'Envío con menos rondas que las guardadas.', 'No se borra ninguna ronda.', '`test_learning.py`'),
    ('CP-22', 'RF-12', 'Entrega de un cribado sin el modelo.', 'La entrega se conserva y el reintento la completa.', '`test_learning.py`'),
    ('CP-23', 'RF-12', 'Tareas presentadas en orden aleatorio.', 'Las rondas se guardan en el orden del banco.', '`test_learning.py`'),
    ('CP-24', 'RF-13', 'Informe de un resultado no concluyente.', 'El PDF se genera sin probabilidad.', '`screening_presentation_test.dart`'),
    ('CP-25', 'RNF-04', 'Las 32 tareas y los cinco juegos en teléfono y tableta.', 'Todo cabe en la pantalla.', '`screening_layout_test.dart`; `games_layout_test.dart`'),
    ('CP-26', 'RNF-05', 'Fallo del proveedor de voz.', 'La aplicación avisa y sigue.', '`test_speech.py`; `speech_concurrency_test.dart`'),
]

E2E = [
    ('E2E-01', 'RF-01, RF-02', 'Registro de una cuenta nueva con aceptación de los términos.', 'Llega al inicio con la sesión abierta.'),
    ('E2E-02', 'RF-01, RNF-07', 'Intento de continuar sin aceptar los términos.', 'No permite avanzar.'),
    ('E2E-03', 'RF-04', 'Creación de un perfil de 8 años.', 'El perfil aparece y puede elegirse.'),
    ('E2E-04', 'RF-05', 'Inicio de la prueba con un perfil de 3 años.', 'Bloquea e indica el rango de 7 a 12 años.'),
    ('E2E-05', 'RF-05', 'Prueba completa con mayoría de aciertos.', 'Riesgo bajo, probabilidad de 2,2 %, con recomendación y aviso.'),
    ('E2E-06', 'RF-05', 'Prueba completa con 19 aciertos y 97 fallos.', 'Resultado no concluyente.'),
    ('E2E-07', 'RF-07', 'Salida de la aplicación a mitad de la prueba y regreso.', 'Ofrece retomar en la tarea que quedó.'),
    ('E2E-08', 'RF-13', 'Generación del informe y consulta del historial.', 'Informe PDF con el aviso; resultado en el historial.'),
    ('E2E-09', 'RF-06', 'Juego de práctica completo, de 10 rondas.', 'Termina sin producir un resultado de cribado.'),
    ('E2E-10', 'RF-08 a RF-12', 'Asignación con código y acceso del estudiante.', 'El estudiante entra solo a la actividad asignada.'),
    ('E2E-11', 'RNF-01, RNF-05', 'Sesión vencida con una prueba en curso.', 'Pide iniciar sesión y conserva la prueba.'),
    ('E2E-12', 'RNF-04', 'Recorrido de la prueba en resolución de tableta y de teléfono.', 'Todos los elementos son visibles y accesibles.'),
]

RUTAS = [
    ('GET `/api/health`', 'Ninguna', 'Estado del servicio, de la base de datos y del modelo.'),
    ('GET `/api/model/info`', 'Clave', 'Ficha del modelo cargado.'),
    ('POST `/api/auth/register`', 'Clave', 'Registra una cuenta y abre su sesión.'),
    ('POST `/api/auth/login`', 'Clave', 'Inicia sesión.'),
    ('POST `/api/auth/refresh`', 'Clave', 'Renueva los dos testigos.'),
    ('POST `/api/auth/logout`', 'Adulto', 'Cierra la sesión.'),
    ('GET, PUT, DELETE `/api/auth/me`', 'Adulto', 'Consulta, corrige o elimina la cuenta.'),
    ('POST `/api/auth/password/reset/request`', 'Clave', 'Envía el código de recuperación.'),
    ('POST `/api/auth/password/reset/confirm`', 'Clave', 'Cambia la contraseña con el código.'),
    ('GET, POST `/api/mobile/children`', 'Adulto', 'Lista o crea perfiles.'),
    ('GET, PUT, DELETE `/api/mobile/children/{id}`', 'Adulto', 'Consulta, modifica o elimina un perfil propio.'),
    ('GET `/api/mobile/results`', 'Adulto', 'Resultados de la cuenta, hasta 200 por página.'),
    ('POST `/api/activities/rounds/evaluate`', 'Adulto', 'Evalúa un cribado de 32 rondas y guarda el resultado.'),
    ('POST `/api/predict`', 'Adulto', 'Calcula una predicción sin guardarla.'),
    ('GET `/api/learning/dashboard`', 'Adulto', 'Aulas, alumnos, última asignación y catálogo de actividades.'),
    ('PUT `/api/learning/role`', 'Adulto', 'Activa o desactiva el modo docente.'),
    ('POST `/api/learning/classrooms`', 'Docente', 'Crea un aula.'),
    ('PUT `/api/learning/students/{id}/classroom`', 'Adulto', 'Ubica a un alumno en un aula o lo deja sin aula.'),
    ('POST `/api/learning/students/{id}/assignments`', 'Adulto', 'Asigna una actividad.'),
    ('GET `/api/learning/students/{id}/history`', 'Adulto', 'Actividades entregadas del alumno.'),
    ('POST `/api/learning/assignments/{id}/code`', 'Adulto', 'Genera el código de 4 dígitos.'),
    ('DELETE `/api/learning/assignments/{id}`', 'Adulto', 'Cancela una asignación sin entregar.'),
    ('POST `/api/learning/assignments/{id}/evaluate`', 'Adulto', 'Repite la evaluación de un cribado entregado.'),
    ('POST `/api/student/access`', 'Clave', 'Canjea el código por una sesión de estudiante.'),
    ('GET `/api/student/session`', 'Estudiante', 'Estado de la asignación y rondas guardadas.'),
    ('POST `/api/student/start`', 'Estudiante', 'Marca el comienzo de la actividad.'),
    ('PUT `/api/student/progress`', 'Estudiante', 'Sincroniza las rondas.'),
    ('POST `/api/student/submit`', 'Estudiante', 'Entrega la actividad.'),
    ('GET `/api/speech/status`', 'Ninguna', 'Indica si la voz está configurada y con qué voz y modelo.'),
    ('POST `/api/speech/synthesize`', 'Adulto o estudiante', 'Devuelve en WAV la locución de un texto.'),
]


def implementacion():
    d = Documento('IMP-01', 'Implementación',
                  'Describe cómo está construido cada componente: tecnologías, estructura, pantallas, reglas de la '
                  'prueba y de los juegos, modelo, dictado y voz.')
    d.h1('1. Tecnologías')
    d.tabla(['Componente', 'Tecnología y versión', 'Uso'], [
        ('Aplicación', 'Flutter 3.35.5 · Dart 3.9', 'Interfaz para Android.'),
        ('Aplicación', '`provider` 6, `http` 1', 'Estado de la interfaz y peticiones al servicio.'),
        ('Aplicación', '`sqflite` 2, `shared_preferences` 2, `flutter_secure_storage` 9', 'Base local, preferencias y sesión cifrada.'),
        ('Aplicación', '`audioplayers` 6, `pdf` 3, `printing` 5, `fl_chart` 0.70', 'Sonido y voz, informe PDF y gráficas.'),
        ('Servicio', 'Python 3.10 · Flask 3.0.0 · Flask-SQLAlchemy 3.1.1', 'API y acceso a datos.'),
        ('Servicio', 'PyMySQL 1.1.2 · Gunicorn 21.2.0', 'Conexión a TiDB con TLS y servidor de producción.'),
        ('Modelo', 'scikit-learn 1.7.2 · pandas 2.3.3 · numpy 2.2.6', 'Entrenamiento e inferencia.'),
        ('Voz', 'SDK de ElevenLabs 2.74.1', 'Síntesis de instrucciones y estímulos.'),
        ('Infraestructura', 'Docker · Azure Container Apps · TiDB Cloud · GitHub Actions', 'Contenedor, base de datos e integración continua.'),
    ], anchos=(2.8, 7.2, 6.0), titulo='Tecnologías')
    d.tabla(['Elemento', 'Versión', 'Dónde se declara'], VERSIONES, anchos=(3.8, 3.2, 9.0), tam=8.5, titulo='Versiones del sistema descrito')
    d.h1('2. Aplicación móvil')
    d.h2('2.1 Pantallas por flujo')
    d.tabla(['Flujo', 'Pantallas', 'Requisito'], [
        ('Acceso', '`LoginScreen`, `RegisterScreen`, `ForgotPasswordScreen`, `TermsScreen`', 'RF-01 a RF-03'),
        ('Inicio', '`HomeScreen`, con «Prueba de cribado», «Juegos de práctica», «Pruebas sin terminar» y «Juegos sin terminar»', 'RF-05 a RF-07'),
        ('Perfiles', '`ChildProfileScreen`, `ParentProfileScreen`', 'RF-01, RF-04'),
        ('Cribado', '`ScreeningWelcomeScreen`, `ScreeningTestScreen`, `RoundResultsScreen`', 'RF-05'),
        ('Juegos', '`GamesMenuScreen` y una pantalla por juego', 'RF-06'),
        ('Resultados', '`ChildStatisticsScreen`, con «Resumen», «Historial» y «Práctica»', 'RF-13'),
        ('Docente', '`TeacherProfileScreen`, `LearningDashboardScreen`', 'RF-08, RF-09, RF-11, RF-12'),
        ('Estudiante', '`StudentAccessScreen`', 'RF-10 a RF-12'),
        ('Ajustes', '`SettingsScreen`, `AboutScreen`', 'RNF-04, RNF-07'),
    ], anchos=(2.4, 10.2, 3.4), titulo='Pantallas de la aplicación')
    d.h2('2.2 Prueba de cribado')
    d.tabla(['Fase', 'Tareas', 'Qué hace el niño'], FASES_CRIBADO, anchos=(4.0, 1.6, 10.4), alin='lcl',
            titulo='Fases de la prueba de cribado')
    d.tabla(['Regla', 'Implementación'], [
        ('Orden', 'Fases, tareas y opciones al azar en cada aplicación; las rondas se envían en el orden del banco.'),
        ('Intentos', 'Hasta 3 por tarea; todos cuentan en los toques, los aciertos y los fallos.'),
        ('Tiempo', 'Sin límite por tarea; la duración total se mide sin mostrarla al niño.'),
        ('Retroalimentación', 'Pausa de 500 ms, idéntica al acertar y al fallar, sin color ni sonido.'),
        ('Métricas por tarea', 'Toques, aciertos, fallos, tiempo medio de reacción; precisión = aciertos / (aciertos + fallos).'),
        ('Avance', 'Se guarda tras cada tarea y vale 24 horas.'),
        ('Envío', 'La prueba terminada se guarda como pendiente, se envía y se borra del pendiente al recibir el resultado.'),
    ], anchos=(3.4, 12.6), titulo='Reglas de la prueba')
    d.h2('2.3 Juegos de práctica')
    d.tabla(['Juego', 'Identificador', 'Qué hace el niño', 'Regla de acierto'], JUEGOS, anchos=(2.6, 4.9, 4.5, 4.0), tam=8.5,
            titulo='Juegos de práctica (10 rondas cada uno)')
    d.h1('3. Servicio web')
    d.tabla(['Módulo', 'Responsabilidad'], [
        ('`routes/mobile.py` · `services/mobile_auth_service.py`', 'Registro, acceso, renovación, cierre, recuperación, perfiles e historial.'),
        ('`routes/learning.py` · `services/learning_service.py`', 'Modo docente, aulas, asignaciones, códigos, sesión de estudiante, avance y entrega.'),
        ('`routes/api.py` · `services/database_service.py`', 'Salud, evaluación del cribado, deduplicación de envíos y persistencia del resultado.'),
        ('`ml_core/schema.py` · `ml_core/inference.py`', 'Validación de la entrada, cálculo de las variables, inferencia, nivel y recomendación.'),
        ('`routes/speech.py` · `services/speech_service.py` · `speech_audio.py`', 'Validación del texto, caché, llamada al proveedor y conversión a WAV.'),
    ], anchos=(7.4, 8.6), titulo='Módulos del servicio')
    d.h1('4. Modelo de cribado')
    d.ficha([
        ('Tipo', 'Promedio de 12 redes neuronales (capas ocultas de 64 y 32 neuronas) y 6 modelos de árboles monótonos, con calibración sigmoide.'),
        ('Entrada', '31 variables: 19 de rendimiento y 7 de acierto por habilidad, calculadas de las 32 rondas, y 5 del perfil y el dispositivo.'),
        ('Datos de entrenamiento', 'Conjunto público Dytective: 5.039 registros, de los que 540 tienen diagnóstico de dislexia.'),
        ('Salida', 'Probabilidad calibrada, alerta, nivel de riesgo, indicador de confianza y recomendación.'),
        ('Umbrales', 'Decisión 0,0818 · límite del nivel bajo 0,0421 · límite del nivel medio 0,1802.'),
        ('Desempeño en la partición de prueba', 'n = 1.008. Sensibilidad 77,8 % · especificidad 67,1 % · precisión 22,1 % · valor predictivo negativo 96,2 % · área ROC 0,792 · área PR 0,341.'),
        ('Resultado no concluyente', 'Se asigna cuando no hay alerta y los aciertos quedan por debajo de lo observado en el entrenamiento.'),
        ('Paquete', '`ml_artifacts/v5.3.0`: modelo serializado y ficha `model_card.json`.'),
    ], titulo='Ficha del modelo 5.3.0', anchos=(4.2, 11.8))
    d.tabla(['Condición', 'Nivel', 'Alerta'], NIVELES, anchos=(10.2, 3.2, 2.6), alin='lcc', titulo='Niveles de riesgo')
    d.h1('5. Dictado y voz')
    d.p('El sistema usa dos técnicas de procesamiento de lenguaje natural. La distancia de Levenshtein mide cuánto se '
        'aleja la palabra que el niño escribe de la palabra dictada. La síntesis de voz convierte en audio las '
        'instrucciones, las letras y las palabras.')
    d.ficha([
        ('Palabras del juego', 'sol, casa, mesa, libro, perro, escuela, ventana, computadora, bicicleta y mariposa.'),
        ('Escritura', 'Teclado propio de 8 a 12 teclas con las letras de la palabra y letras confundibles; respuesta de hasta 14 letras.'),
        ('Similitud', '1 − distancia de Levenshtein / longitud de la cadena más larga.'),
        ('Acierto', 'Similitud de 0,7 o más.'),
        ('Corrección', 'Se muestran la palabra correcta, la respuesta y la precisión.'),
    ], titulo='Evaluación del dictado', anchos=(4.2, 11.8))
    d.tabla(['Palabra dictada', 'Palabra escrita', 'Error', 'Distancia', 'Similitud', 'Ronda'], [
        ('escuela', 'ezcuela', 'Sustitución de s por z', '1', '0,86', 'Acertada'),
        ('bicicleta', 'disicleta', 'Dos sustituciones', '2', '0,78', 'Acertada'),
        ('perro', 'pero', 'Omisión de una letra', '1', '0,80', 'Acertada'),
        ('libro', 'lirbo', 'Transposición de letras vecinas', '2', '0,60', 'No acertada'),
        ('sol', 'sal', 'Sustitución de una vocal', '1', '0,67', 'No acertada'),
        ('sol', 'solol', 'Dos letras de sobra', '2', '0,60', 'No acertada'),
    ], anchos=(2.6, 2.6, 4.6, 1.8, 1.8, 2.6), alin='lllccc', titulo='Ejemplos de evaluación del dictado')
    d.ficha([
        ('Proveedor', 'ElevenLabs, modelo `eleven_v4`, voz «Marlene», idioma fijado en español.'),
        ('Petición', 'Texto de 1 a 2.000 caracteres (400 en una sesión de estudiante) y velocidad de 0,7 a 1,2.'),
        ('Frases fijas', 'Lo que dice Lumi en la prueba y en los juegos va grabado en MP3 dentro de la aplicación y suena sin conexión.'),
        ('Dictado', 'Las letras y las palabras están grabadas en el servicio, que las entrega sin llamar al proveedor.'),
        ('Letras', 'Una letra suelta se envía por su nombre en español: «b» se lee «be».'),
        ('Audio generado', 'WAV mono de 16 bits a 24.000 Hz, con ganancia de 0,88 y fundido en los bordes.'),
        ('Caché', '128 audios en memoria y 256 en disco, con vigencia de 7 días; la clave es el SHA-256 de voz, modelo, velocidad y texto.'),
        ('Concurrencia', 'Dos generaciones simultáneas; las peticiones idénticas comparten el resultado.'),
        ('En la aplicación', 'Una sola locución activa, caché de 5 minutos y espera máxima de 35 segundos.'),
    ], titulo='Síntesis de voz', anchos=(4.2, 11.8))
    d.h1('6. Panel web')
    d.p('El panel es una aplicación de una sola página que consume el mismo servicio. Tiene dos entradas: la '
        'administrativa, con una cuenta propia, y la de docentes y familias, con la cuenta de la aplicación móvil.')
    d.tabla(['Ruta', 'Contenido', 'Rutas del servicio'], [
        ('`/login`', 'Acceso del administrador.', '`/api/admin/login`'),
        ('`/dashboard`', 'Totales, proporción con alerta, niveles y evaluaciones recientes.', '`/api/statistics`, `/api/results`'),
        ('`/users`', 'Tutores, perfiles e historial de evaluaciones.', '`/api/users`, `/api/children`, `/api/results`'),
        ('`/results`', 'Evaluaciones con búsqueda, filtros, orden y detalle.', '`/api/results`'),
        ('`/seguimiento`', 'Avance de las actividades de todas las cuentas, solo de consulta.', '`/api/admin/learning/dashboard`'),
        ('`/actualizaciones`', 'Carga, verificación y publicación del instalador.', 'Rutas de versiones de Android'),
        ('`/acceso-adultos`', 'Acceso de docentes y familias.', '`/api/auth/login`'),
        ('`/mi-seguimiento`', 'Perfiles, aulas, asignaciones, códigos e historial de la propia cuenta.', '`/api/learning/…`'),
    ], anchos=(3.4, 7.2, 5.4), tam=8.5, titulo='Rutas del panel web')
    d.ficha([
        ('Tecnologías', 'React 18, React Router 6, Material UI 5 y Axios; tipografía Lexend incluida en la compilación.'),
        ('Organización', '`components` (vistas de administración), `features/learning` (seguimiento), `features/updates` (versiones) y `services` (cliente HTTP).'),
        ('Sesión', 'El testigo se guarda en `sessionStorage` y se borra al cerrar la pestaña. Ante un 401 el panel vuelve al acceso.'),
        ('Actualización', 'El seguimiento consulta el servicio cada 15 segundos mientras la pestaña está visible.'),
        ('Instalador', 'El navegador lo sube directamente a un almacenamiento privado con un enlace temporal; el servicio comprueba paquete, firma y versión antes de permitir publicarlo.'),
        ('Despliegue', 'Se compila dentro de la imagen del servicio y se publica en `https://dyslexiapp.online`.'),
        ('Pruebas', '11 pruebas en `Panel.test.js`, `LearningDashboard.test.js` y `ApkUpdates.test.js`, todas aprobadas.'),
    ], titulo='Implementación del panel web', anchos=(3.4, 12.6))
    d.guardar(documento('IMP-01'))


def integracion():
    d = Documento('INT-01', 'Integración',
                  'Define cómo se comunican los componentes: interfaces, rutas del servicio, formato de las respuestas, '
                  'comportamiento ante fallos y verificación del contrato.')
    d.h1('1. Interfaces entre componentes')
    d.tabla(['ID', 'Origen y destino', 'Protocolo', 'Autenticación', 'Contenido'], [
        ('IF-01', 'Aplicación → servicio', 'HTTPS · JSON', 'Clave y sesión del adulto', 'Cuenta, perfiles, aulas, asignaciones y resultados.'),
        ('IF-02', 'Aplicación → servicio', 'HTTPS · JSON', 'Clave y sesión del estudiante', 'Avance y entrega de la actividad asignada.'),
        ('IF-03', 'Aplicación → servicio', 'HTTPS · MP3 o WAV', 'Clave y sesión', 'Voz de instrucciones y estímulos.'),
        ('IF-04', 'Servicio → modelo', 'Llamada interna', 'No aplica', '31 variables; devuelve probabilidad y nivel.'),
        ('IF-05', 'Servicio → TiDB Cloud', 'MySQL con TLS', 'Usuario de la base', 'Lectura y escritura de las tablas.'),
        ('IF-06', 'Servicio → correo', 'SMTP con STARTTLS', 'Usuario SMTP', 'Código de recuperación.'),
        ('IF-07', 'Servicio → ElevenLabs', 'HTTPS', 'Clave del proveedor', 'Texto; devuelve audio PCM.'),
        ('IF-08', 'Aplicación → SQLite', 'Local', 'No aplica', 'Copia de perfiles y resultados, avance y pendientes.'),
    ], anchos=(1.3, 3.5, 2.9, 3.6, 4.7), tam=8.5, titulo='Interfaces')
    d.h1('2. Rutas del servicio')
    d.p('La tabla recoge las rutas que usa la aplicación; todas empiezan por `/api`. «Clave» significa que basta la cabecera `X-Api-Key`; «Adulto», que '
        'además se exige `Authorization: Bearer` con el testigo de acceso; «Estudiante», `Authorization: Student`.')
    d.tabla(['Método y ruta', 'Sesión', 'Propósito'], RUTAS, anchos=(7.4, 2.8, 5.8), tam=8.5, titulo='Rutas del servicio')
    d.h1('3. Formato de las respuestas')
    d.p('Una respuesta correcta tiene la forma `{success, message, data}`. Un error tiene la forma '
        '`{success, message, error_code}`; `message` es el texto en español que la aplicación muestra.')
    d.tabla(['Código', 'Significado', 'Ejemplos de `error_code`'], [
        ('200, 201', 'Operación correcta o recurso creado.', '—'),
        ('400', 'La petición no cumple una regla.', '`INVALID_ACCOUNT_DATA`, `AGE_OUT_OF_RANGE`, `CONSENT_REQUIRED`'),
        ('401', 'Falta la clave o la sesión, o no son válidas.', '`UNAUTHORIZED`, `INVALID_CREDENTIALS`, `SESSION_EXPIRED`, `STUDENT_SESSION_REQUIRED`'),
        ('403', 'La sesión no tiene permiso.', '`TEACHER_REQUIRED`, `CONSENT_REQUIRED`, `STUDENT_SPEECH_LIMIT`'),
        ('404', 'El recurso no existe o es de otra cuenta.', '`CHILD_NOT_FOUND`, `CLASSROOM_NOT_FOUND`, `ASSIGNMENT_NOT_FOUND`, `STUDENT_CODE_INVALID`'),
        ('409', 'La operación choca con el estado actual.', '`ACCOUNT_EXISTS`, `CLASSROOM_EXISTS`, `ASSIGNMENT_ACTIVE`, `ROUND_CONFLICT`'),
        ('429', 'Se superó un límite de frecuencia.', '`AUTH_RATE_LIMIT`, `STUDENT_RATE_LIMIT`'),
        ('503', 'Una dependencia no responde.', '`STORAGE_UNAVAILABLE`, `MODEL_UNAVAILABLE`, `MAIL_UNAVAILABLE`, `VOICE_UNAVAILABLE`'),
    ], anchos=(1.8, 5.2, 9.0), tam=8.5, titulo='Códigos de respuesta')
    d.h1('4. Contrato de la evaluación')
    d.ficha([
        ('Ruta', 'POST `/api/activities/rounds/evaluate`'),
        ('Cuerpo', ['`childId`: perfil evaluado.', '`clientResultId`: identificador del envío, de 8 a 100 caracteres.',
                    '`user`: `gender`, `age`, `native_lang`, `other_lang`; el servicio los sustituye por los del perfil guardado.',
                    '`activities[].rounds[]`: `clicks`, `hits`, `misses`, `score` y, opcionales, `accuracy` y `missrate`.',
                    '`durationSeconds`: duración de la prueba.']),
        ('Validación', ['Exactamente 32 rondas.', 'Edad de 7 a 12 años.', 'Valores numéricos de 0 a 10.000.',
                        'El perfil es de la cuenta de la sesión y tiene consentimiento.']),
        ('Respuesta', ['`result`: «SÍ» o «NO», según haya alerta.', '`probability` y `confidence`: porcentajes con dos decimales.',
                       '`risk_level`: Bajo, Medio, Alto o No concluyente.', '`recommendation`: texto de la recomendación.',
                       '`model`: versión, tipo y umbral de decisión.']),
        ('Reenvío', 'Con el mismo `clientResultId`, el servicio responde «Evaluación ya registrada» con el resultado guardado.'),
    ], titulo='Contrato de la evaluación del cribado', anchos=(3.0, 13.0), junta=False)
    d.h1('5. Comportamiento ante fallos')
    d.tabla(['Fallo', 'Aplicación', 'Servicio'], [
        ('Sin conexión al terminar la prueba', 'Guarda la prueba y la reenvía al recuperar el servicio.', 'Reconoce el envío repetido por su identificador.'),
        ('El servicio está arrancando', 'Avisa a los 8 segundos y espera hasta 75.', 'Responde al terminar el arranque.'),
        ('Testigo de acceso vencido', 'Lo renueva y repite la petición.', 'Sustituye los dos testigos.'),
        ('Sesión revocada o vencida', 'Vuelve al acceso y conserva el avance.', 'Responde 401.'),
        ('Modelo no disponible', 'Muestra «Reintentar evaluación» o «Consultar resultado».', 'Responde 503 y conserva las rondas entregadas.'),
        ('Proveedor de voz no disponible', 'Avisa durante 10 segundos y continúa.', 'Responde 503 con el motivo.'),
        ('Sin conexión durante una actividad asignada', 'Guarda la ronda en el dispositivo y la envía en el siguiente intento.', 'Añade solo las rondas nuevas.'),
    ], anchos=(4.4, 6.0, 5.6), titulo='Comportamiento ante fallos')
    d.h1('6. Verificación de la integración')
    d.tabla(['Comprobación', 'Método', 'Resultado'], [
        ('Contrato del servicio', '21 casos con el código HTTP esperado (PI-01 a PI-21).', '21 de 21 aprobados.'),
        ('Consistencia con el modelo', '220 registros evaluados por el servicio y por el modelo fuera del servicio.',
         '220 de 220 coinciden, con tolerancia de 0,00005.'),
        ('Contrato desde la aplicación', '`screening_contract_test.dart` recorre las 32 tareas y construye el cuerpo.', 'Aprobado.'),
        ('Integración continua', 'Cada cambio en la rama principal ejecuta las pruebas de la parte que cambia; el servicio solo se despliega si las suyas aprueban.', 'Activa en GitHub Actions.'),
    ], anchos=(4.2, 7.4, 4.4), titulo='Verificación de la integración')
    d.guardar(documento('INT-01'))


def pruebas():
    d = Documento('PRU-01', 'Plan y resultados de pruebas',
                  'Presenta la estrategia de pruebas, las suites automatizadas, los casos por requisito, los recorridos '
                  'de extremo a extremo y los resultados obtenidos.')
    d.h1('1. Estrategia')
    d.tabla(['Nivel', 'Herramienta', 'Qué comprueba'], [
        ('Unitarias', '`pytest` y `flutter test`', 'Reglas aisladas: variables del modelo, niveles, distancia de edición, validaciones.'),
        ('De integración y contrato', '`pytest` con el cliente de Flask', 'Rutas del servicio con base de datos: sesión, titularidad, códigos y entrega.'),
        ('De interfaz', '`flutter test` (pruebas de componentes)', 'Pantallas completas: disposición, textos y comportamiento.'),
        ('De extremo a extremo', 'Emulador de Android 15', 'Recorridos reales de la aplicación contra el servicio.'),
        ('Del modelo', 'Programas de análisis de `v2.0/ml/tesis`', 'Desempeño en la partición de prueba.'),
    ], anchos=(3.8, 4.6, 7.6), titulo='Niveles de prueba')
    d.h1('2. Entorno')
    d.tabla(['Elemento', 'Detalle'], [
        ('Aplicación', 'Versión 1.3.18 con Flutter 3.35.5.'),
        ('Servicio', 'Python 3.10 con la configuración de pruebas y base de datos en memoria.'),
        ('Modelo', 'Versión 5.3.0.'),
        ('Extremo a extremo', 'Emulador de Android 15 (API 35) en resolución de tableta y de teléfono, con perfiles ficticios.'),
        ('Integración continua', 'GitHub Actions ejecuta cada suite cuando cambia su código en la rama principal.'),
    ], anchos=(4.0, 12.0), titulo='Entorno de pruebas')
    d.h1('3. Resultados')
    d.tabla(['Suite', 'Comando', 'Casos', 'Aprobados', 'Resultado'], [
        ('Modelo', '`python -m pytest ml/tests`', '39', '39', 'Aprobada'),
        ('Servicio', '`python -m pytest web/backend/tests`', '135', '131', 'Aprobada; 4 casos se ejecutan solo contra TiDB'),
        ('Aplicación', '`flutter test`', '203', '203', 'Aprobada'),
        ('Panel web', '`npm test`', '11', '11', 'Aprobada'),
        ('Análisis estático', '`flutter analyze`', '—', '—', 'Sin observaciones'),
        ('Extremo a extremo', 'Recorridos en el emulador', '12', '12', 'Aprobada'),
        ('Contrato del servicio', '`ml/tesis/medir_api.py`', '21', '21', 'Aprobada'),
    ], anchos=(3.0, 5.3, 1.5, 2.3, 3.9), alin='llccl', titulo='Resultados de la ejecución de diciembre de 2026')
    d.h1('4. Suites automatizadas')
    d.tabla(['Archivo', 'Funciones', 'Qué cubre'], PRUEBAS_SERVICIO, anchos=(4.6, 2.2, 9.2), alin='lcl', tam=8.5,
            titulo='Pruebas del servicio (`v2.0/web/backend/tests`)')
    d.p('Una función con varios juegos de datos cuenta como varios casos; por eso las 89 funciones de la tabla, más '
        'las 8 de `test_apk_updates.py` y `test_panel_serving.py`, que prueban las herramientas internas del equipo, '
        'suman los 135 casos de la suite.')
    d.tabla(['Archivo', 'Funciones', 'Qué cubre'], PRUEBAS_MODELO, anchos=(6.4, 2.2, 7.4), alin='lcl', tam=8.5,
            titulo='Pruebas del modelo (`v2.0/ml/tests`)')
    d.tabla(['Archivo', 'Qué cubre'], PRUEBAS_APP, anchos=(6.6, 9.4), tam=8.5,
            titulo='Pruebas de la aplicación (`v2.0/dyslexia_app/test`)')
    d.p('La suite incluye además `apk_update_service_test.dart`, con 6 pruebas de una herramienta interna del equipo.')
    d.h1('5. Casos de prueba por requisito')
    d.p(f'Los {len(CASOS_PRUEBA)} casos están automatizados y todos se ejecutaron con resultado aprobado.')
    d.tabla(['ID', 'Requisito', 'Caso', 'Resultado esperado', 'Prueba'], CASOS_PRUEBA,
            anchos=(1.3, 1.9, 3.9, 3.8, 5.1), tam=8, titulo='Casos de prueba')
    d.h1('6. Recorridos de extremo a extremo')
    d.tabla(['ID', 'Requisito', 'Escenario', 'Resultado obtenido', 'Estado'], [(*e, 'Aprobado') for e in E2E],
            anchos=(1.5, 2.5, 5.2, 4.8, 2.0), tam=8.5, alin='llllc', titulo='Recorridos de extremo a extremo')
    d.p('Resolver las 32 tareas tomó entre 10 y 14 minutos en los recorridos.')
    d.h1('7. Contrato y rendimiento del servicio')
    d.tabla(['Situación', 'Casos', 'Esperado y obtenido'], [
        ('Consulta de salud y predicción válida', 'PI-01, PI-02', '200'),
        ('Sin clave, sin sesión o con el testigo alterado', 'PI-03 a PI-05', '401'),
        ('Cuerpo que no es JSON o sin campos obligatorios', 'PI-06, PI-07, PI-12', '400'),
        ('Edad de 6 o de 13 años, o enviada como texto', 'PI-08 a PI-10', '400'),
        ('Género no admitido; conteos no numéricos o fuera de rango', 'PI-11, PI-15 a PI-17', '400'),
        ('Prueba con 31 o con 33 tareas', 'PI-13, PI-14', '400'),
        ('El mismo envío repetido 50 veces', 'PI-18', 'La misma probabilidad las 50 veces'),
        ('Modelo no cargado', 'PI-19, PI-20', '503'),
        ('35 envíos seguidos desde una dirección', 'PI-21', '30 respuestas 200 y 5 respuestas 429'),
    ], anchos=(8.0, 3.4, 4.6), titulo='Casos de contrato del servicio')
    d.tabla(['Medición', 'Resultado'], [
        ('Predicción en serie', 'Mediana de 62,6 ms; percentil 95 de 69,7 ms.'),
        ('4, 8 y 16 solicitudes simultáneas', 'Medianas de 368, 749 y 1.511 ms.'),
        ('Caudal', 'Cerca de 11 solicitudes por segundo.'),
        ('Errores', '0 en 1.700 solicitudes.'),
    ], anchos=(6.0, 10.0), titulo='Rendimiento del servicio en un computador de desarrollo')
    d.h1('8. Evaluación del modelo')
    d.tabla(['Métrica', 'Valor'], [
        ('Registros de la partición de prueba', '1.008 (108 con diagnóstico)'),
        ('Verdaderos positivos / falsos negativos', '84 / 24'),
        ('Verdaderos negativos / falsos positivos', '604 / 296'),
        ('Sensibilidad', '77,8 % (intervalo de confianza del 95 %: 69,7 a 85,5)'),
        ('Especificidad', '67,1 %'),
        ('Precisión', '22,1 %'),
        ('Valor predictivo negativo', '96,2 %'),
        ('Área bajo la curva ROC', '0,792'),
        ('Área bajo la curva de precisión y sensibilidad', '0,341'),
        ('Validación anidada, tableta de 7 a 12 años', 'Sensibilidad 79,9 %; especificidad 58,0 %; área ROC 0,747'),
    ], anchos=(8.0, 8.0), titulo='Desempeño del modelo 5.3.0 con el umbral 0,0818')
    d.h1('9. Cobertura de los requisitos')
    por_requisito = {}
    for caso in CASOS_PRUEBA:
        por_requisito.setdefault(caso[1], []).append(caso[0])
    d.tabla(['Requisito', 'Nombre', 'Casos de prueba', 'Recorridos'],
            [(r['id'], r['nombre'], ', '.join(por_requisito.get(r['id'], [])),
              ', '.join(p for p in r['pruebas'] if p.startswith('E2E')) or '—') for r in RF] +
            [(r['id'], r['nombre'], ', '.join(por_requisito.get(r['id'], [])) or 'Pruebas de la ficha del requisito',
              ', '.join(p for p in r['pruebas'] if p.startswith('E2E')) or '—') for r in RNF],
            anchos=(1.9, 6.6, 4.6, 2.9), tam=8.5, titulo='Cobertura de los requisitos')
    d.guardar(documento('PRU-01'))


def despliegue():
    d = Documento('DEP-01', 'Despliegue y operación',
                  'Indica dónde se ejecuta el sistema, cómo llega cada cambio a producción, cómo se configura y cómo se '
                  'comprueba que funciona.')
    d.h1('1. Entorno')
    d.figura(diagrama(ARQUITECTURA, 'Diagrama de despliegue'), 'Despliegue del sistema', ancho=16.0)
    d.tabla(['Recurso', 'Función', 'Configuración'], [
        ('Azure Container Apps', 'Ejecuta el servicio web con el modelo.', 'Imagen de `v2.0/Dockerfile.azure`; Gunicorn con un proceso de cuatro hilos y espera de 120 s; puerto 8080.'),
        ('Azure Container Registry', 'Guarda las imágenes.', 'Una etiqueta por cada confirmación desplegada.'),
        ('TiDB Cloud', 'Base de datos central.', 'Protocolo de MySQL, puerto 4000, TLS con certificado verificado.'),
        ('Servicio de correo', 'Envía el código de recuperación.', 'SMTP con STARTTLS.'),
        ('ElevenLabs', 'Genera la voz.', 'Modelo `eleven_v4`, voz «Marlene».'),
        ('GitHub Actions', 'Prueba, construye y despliega.', 'Tres flujos en `.github/workflows`: uno de despliegue y dos de pruebas.'),
        ('Dominio propio', 'Da nombre público al servicio.', '`api.dyslexiapp.online`, con HTTPS y certificado administrado por Azure; '
                                                             'el DNS está en Spaceship.'),
    ], anchos=(3.8, 4.4, 7.8), titulo='Recursos del despliegue')
    d.h1('2. Canalización de despliegue')
    d.p('Cada parte del sistema tiene su flujo, que se ejecuta solo cuando un cambio de la rama `main` toca su código. '
        'El servicio se publica únicamente si cambia lo que entra en su imagen; un cambio de la aplicación, del modelo '
        'o de la documentación no despliega nada. Los tres flujos pueden lanzarse a mano.')
    d.tabla(['Flujo', 'Se ejecuta cuando cambia', 'Qué hace'], [
        ('`deploy-azure.yml`', '`v2.0/web/backend`, `v2.0/web/frontend` o `v2.0/Dockerfile.azure`',
         'Prueba el servicio y el modelo, construye la imagen, la despliega y la verifica.'),
        ('`pruebas-app.yml`', '`v2.0/dyslexia_app`', '`flutter analyze` y `flutter test` con Flutter 3.35.5.'),
        ('`pruebas-modelo.yml`', '`v2.0/ml`', '`python -m pytest ml/tests` con Python 3.10.'),
    ], anchos=(3.6, 5.6, 6.8), titulo='Flujos de GitHub Actions')
    d.p('En el flujo de despliegue, si una etapa falla, las siguientes no se ejecutan y la versión desplegada no cambia.')
    d.tabla(['Etapa', 'Qué hace'], [
        ('1. Pruebas del servicio y del modelo', '`python -m pytest ml/tests web/backend/tests` con Python 3.10.'),
        ('2. Construcción', 'Construye la imagen con `Dockerfile.azure` y la etiqueta con la confirmación.'),
        ('3. Publicación', 'Sube la imagen a Azure Container Registry, con identidad federada de GitHub.'),
        ('4. Despliegue', 'Actualiza la aplicación de contenedor con la imagen nueva.'),
        ('5. Verificación', 'Consulta el servicio desplegado, con reintentos, hasta que responde con la versión esperada del modelo.'),
    ], anchos=(5.2, 10.8), titulo='Etapas del flujo de despliegue')
    d.h1('3. Configuración')
    d.p('La configuración llega al contenedor como variables de entorno. Los valores no están en el repositorio.')
    d.tabla(['Grupo', 'Variables', 'Uso'], [
        ('Entorno', '`FLASK_ENV`, `PORT`', 'Modo de producción y puerto.'),
        ('Seguridad', '`SECRET_KEY`, `API_KEY`, `CORS_ORIGINS`', 'Firma de códigos, clave del cliente y orígenes permitidos.'),
        ('Base de datos', '`DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`, `DB_SSL_CA`', 'Conexión a TiDB con TLS.'),
        ('Correo', '`SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_FROM`, `SMTP_STARTTLS`', 'Envío del código de recuperación.'),
        ('Voz', '`ELEVENLABS_API_KEY`, `ELEVENLABS_VOICE_NAME`, `ELEVENLABS_MODEL_ID`, `SPEECH_CACHE_DIR`', 'Proveedor de voz y carpeta de la caché.'),
        ('Modelo y límites', '`ML_MODEL_VERSION`, `RATE_LIMIT_MAX_REQUESTS`, `RATE_LIMIT_WINDOW_SECONDS`', 'Versión del modelo y límite de 30 peticiones por minuto.'),
        ('Mantenimiento', '`DATOS_EN_MANTENIMIENTO`, `AUTENTICACION_PAUSADA`', 'Pausan el servicio o el acceso con una respuesta 503.'),
    ], anchos=(3.0, 7.6, 5.4), tam=8.5, titulo='Variables de entorno del servicio')
    d.p('En producción el servicio no arranca si la base es SQLite, si `SECRET_KEY` conserva el valor de desarrollo o '
        'si el esquema no tiene sus 27 tablas.')
    d.h1('4. Verificación del despliegue')
    d.ficha([
        ('Ruta', 'GET `/api/health`, sin clave.'),
        ('Respuesta correcta', '200 con `status: healthy`, `database_connected: true`, `model_loaded: true` y `model_version: 5.3.0`.'),
        ('Respuesta degradada', '503 con `status: degraded` si la base no responde o el modelo no está cargado.'),
        ('En la aplicación', 'El botón de estado de la conexión consulta esta ruta, con hasta 4 intentos.'),
    ], titulo='Comprobación de salud', anchos=(4.0, 12.0))
    d.h1('5. Compilación de la aplicación')
    d.tabla(['Paso', 'Acción'], [
        ('1', 'Fijar la versión en `pubspec.yaml`: `1.3.18+22`.'),
        ('2', 'Ejecutar `flutter analyze` y `flutter test`.'),
        ('3', 'Compilar con `flutter build apk --release --dart-define=API_URL=https://api.dyslexiapp.online/api --dart-define=API_KEY=<clave>`.'),
        ('4', 'Firmar con el almacén de claves local, que no está en el repositorio.'),
        ('5', 'Instalar el APK en el dispositivo Android.'),
    ], anchos=(1.4, 14.6), alin='cl', titulo='Compilación de la aplicación')
    d.h1('6. Operación')
    d.tabla(['Situación', 'Comportamiento', 'Acción'], [
        ('Primer acceso tras un periodo sin uso', 'El contenedor arranca; la aplicación avisa «El servidor se está iniciando. Puede tardar hasta un minuto.»', 'Esperar; no requiere intervención.'),
        ('Mantenimiento de datos', 'Con `DATOS_EN_MANTENIMIENTO`, toda ruta salvo la de salud responde 503.', 'Desactivar la variable al terminar.'),
        ('Modelo no cargado', 'La salud responde 503 y la evaluación, «Modelo de predicción no disponible.»', 'Revisar `ML_MODEL_VERSION` y el paquete del modelo.'),
        ('Voz sin servicio', 'La síntesis responde 503; la aplicación sigue sin audio.', 'Revisar la clave y el saldo del proveedor.'),
        ('Correo sin servicio', 'La recuperación responde 503.', 'Revisar las variables SMTP.'),
        ('Despliegue fallido', 'La canalización se detiene y queda la versión anterior.', 'Corregir y confirmar de nuevo en `main`.'),
    ], anchos=(4.0, 7.4, 4.6), tam=8.5, titulo='Situaciones de operación')
    d.h1('7. Ejecución local')
    d.tabla(['Objetivo', 'Comando, desde la carpeta `v2.0`'], [
        ('Instalar dependencias del servicio', '`python -m pip install -r web/backend/requirements.txt`'),
        ('Ejecutar las pruebas de Python', '`python -m pytest ml/tests web/backend/tests -q`'),
        ('Levantar el servicio', '`python run.py`, desde `web/backend`'),
        ('Ejecutar las pruebas de la aplicación', '`flutter test`, desde `dyslexia_app`'),
        ('Ejecutar la aplicación', '`flutter run --dart-define=API_URL=http://<IP>:8080/api`'),
        ('Entrenar el modelo', '`python ml/train_ensemble.py --export`'),
    ], anchos=(5.6, 10.4), titulo='Ejecución local')
    d.guardar(documento('DEP-01'))


def memoria():
    d = Documento('MTD-01', 'Memoria técnica',
                  'Resume el producto y su construcción por fases del ciclo de vida, con las cifras que respaldan cada fase.')
    d.h1('1. El producto')
    d.ficha([
        ('Qué es', 'Un sistema de cribado orientativo del riesgo de dislexia para niños de 7 a 12 años.'),
        ('Componentes', 'Aplicación para Android, servicio web, modelo de cribado y base de datos central.'),
        ('Quién lo usa', 'El adulto responsable, el docente y el estudiante.'),
        ('Qué entrega', 'Un nivel de riesgo (Bajo, Medio, Alto o No concluyente) con una recomendación y un informe en PDF.'),
        ('Qué no es', 'No es un diagnóstico: orienta sobre la conveniencia de consultar a un especialista.'),
        ('Versión descrita', 'Aplicación 1.3.18 (compilación 22) y servicio con el modelo 5.3.0.'),
    ], titulo='Ficha del producto', anchos=(3.6, 12.4))
    d.h1('2. Ciclo de vida y entregables')
    d.p('El software se construyó con Scrum, en iteraciones cortas con un incremento funcional en cada una. Los '
        'entregables siguen las fases del ciclo de vida y describen el sistema en su estado final.')
    d.tabla(['Fase', 'Resultado', 'Entregable'], [
        ('Requisitos', '13 requisitos funcionales, 8 no funcionales, 13 historias de usuario y 13 casos de uso.', 'ERS-01, HU-01, CU-01'),
        ('Diseño', 'Arquitectura cliente-servidor de tres capas, esquema de 27 tablas y 26 diagramas.', 'DAS-01, BDD-01, UML-01'),
        ('Implementación', 'Aplicación Flutter por funcionalidades, servicio Flask por capas y modelo 5.3.0.', 'IMP-01'),
        ('Integración', 'Contrato del servicio verificado y consistencia entre el servicio y el modelo.', 'INT-01'),
        ('Pruebas', '354 casos automatizados, 12 recorridos de extremo a extremo y evaluación del modelo.', 'PRU-01'),
        ('Despliegue', 'Servicio en Azure Container Apps con integración y despliegue continuos.', 'DEP-01'),
    ], anchos=(2.8, 9.6, 3.6), titulo='Fases y entregables')
    d.h1('3. Requisitos')
    d.tabla(['ID', 'Requisito', 'Prioridad', 'Historia', 'Caso de uso'],
            [(r['id'], r['nombre'], r['prioridad'], r['hu'], r['cu']) for r in RF],
            anchos=(1.7, 8.4, 2.0, 1.9, 2.0), alin='llccc', titulo='Requisitos funcionales')
    d.tabla(['ID', 'Atributo', 'Requisito'], [(r['id'], r['atributo'], r['nombre']) for r in RNF],
            anchos=(1.9, 4.0, 10.1), titulo='Requisitos no funcionales')
    d.h1('4. Diseño e implementación')
    d.figura(diagrama(ARQUITECTURA, 'Diagrama de componentes'), 'Componentes del sistema', ancho=10.0, alto_max=15.5)
    d.tabla(['Aspecto', 'Solución'], [
        ('Aplicación', '172 archivos Dart organizados por funcionalidades; 23 pantallas; orientación horizontal.'),
        ('Cribado', '32 tareas en 7 fases, en orden aleatorio, sin límite de tiempo y con retroalimentación neutra.'),
        ('Juegos', 'Cinco juegos de 10 rondas; el dictado se evalúa con la distancia de Levenshtein.'),
        ('Servicio', 'API Flask con sesiones revocables, titularidad por cuenta y límites de frecuencia.'),
        ('Modelo', '12 redes neuronales y 6 modelos de árboles monótonos con calibración sigmoide, entrenados con 5.039 registros de Dytective.'),
        ('Voz', 'Instrucciones y estímulos sintetizados con ElevenLabs y guardados en caché.'),
        ('Datos', '27 tablas en TiDB Cloud; copia local en SQLite; sesión en almacenamiento cifrado.'),
        ('Trabajo en el aula', 'Aulas, asignación con código de 4 dígitos, sincronización por ronda y seguimiento.'),
    ], anchos=(3.6, 12.4), titulo='Soluciones de diseño e implementación')
    d.h1('5. Resultados')
    d.tabla(['Aspecto', 'Resultado'], [
        ('Pruebas del modelo', '39 de 39 aprobadas.'),
        ('Pruebas del servicio', '114 aprobadas; 4 se ejecutan solo contra TiDB.'),
        ('Pruebas de la aplicación', '197 de 197 aprobadas; análisis estático sin observaciones.'),
        ('Recorridos de extremo a extremo', '12 de 12 aprobados.'),
        ('Contrato del servicio', '21 de 21 casos; 220 de 220 coincidencias con el modelo.'),
        ('Rendimiento del servicio', 'Mediana de 62,6 ms por predicción; 0 errores en 1.700 solicitudes.'),
        ('Modelo', 'Sensibilidad 77,8 %, especificidad 67,1 %, valor predictivo negativo 96,2 %, área ROC 0,792.'),
    ], anchos=(5.6, 10.4), titulo='Resultados')
    d.h1('6. Alcance del resultado')
    d.tabla(['Aspecto', 'Alcance'], [
        ('Naturaleza del resultado', 'Orientativo. De cada 100 alertas, unas 22 corresponden a un niño con diagnóstico, el doble de la proporción de partida; '
                                     'por eso el resultado remite a un especialista.'),
        ('Datos del modelo', 'El modelo se entrenó con el conjunto Dytective; las 32 tareas de la aplicación reproducen ese formato.'),
        ('Escritura', 'El dictado evalúa la escritura con un teclado en pantalla, no la escritura a mano, y no entra en el cálculo del riesgo.'),
        ('Edad', 'De 7 a 12 años.'),
        ('Plataforma', 'Android, en español.'),
    ], anchos=(4.0, 12.0), titulo='Alcance del resultado')
    d.guardar(documento('MTD-01'))


INVENTARIO = [
    ('IND-01', 'Índice y control documental', 'Inventario de documentos, diagramas y matrices.'),
    ('ERS-01', 'Especificación de requisitos de software', '13 requisitos funcionales y 8 no funcionales.'),
    ('HU-01', 'Historias de usuario', '13 historias con criterios de aceptación.'),
    ('CU-01', 'Especificación de casos de uso', 'Diagrama general y 13 casos de uso con su diagrama.'),
    ('DAS-01', 'Descripción de la arquitectura', 'Componentes, organización del código, despliegue y decisiones.'),
    ('BDD-01', 'Diseño de datos', 'Esquema de 27 tablas explicado en cinco partes, reglas y almacenamiento local.'),
    ('UML-01', 'Modelos UML', 'Clases, secuencias, actividades y estados.'),
    ('IMP-01', 'Implementación', 'Tecnologías, aplicación, servicio, modelo, dictado y voz.'),
    ('INT-01', 'Integración', 'Interfaces, rutas, respuestas y fallos.'),
    ('PRU-01', 'Plan y resultados de pruebas', 'Estrategia, suites, casos y resultados.'),
    ('DEP-01', 'Despliegue y operación', 'Entorno, canalización, configuración y operación.'),
    ('MTD-01', 'Memoria técnica', 'Resumen del producto por fases del ciclo de vida.'),
    ('MAN-01', 'Manual de usuario', 'Uso de la aplicación y del panel web, paso a paso y con capturas.'),
]


def indice():
    d = Documento('IND-01', 'Índice y control documental',
                  'Enumera los documentos, los diagramas y las matrices del sistema, e indica cómo se generan.')
    d.h1('1. Documentos')
    d.p('Cada documento está en `documentacion/documentos`, en una carpeta con su mismo nombre, en DOCX y en PDF. '
        'El manual de usuario está en `documentacion/manual de usuario`.')
    d.tabla(['Código', 'Documento', 'Carpeta y archivo', 'Contenido'],
            [(c, n, f'`{NOMBRE_DOCUMENTO[c]}`', q) for c, n, q in INVENTARIO],
            anchos=(1.6, 4.0, 5.6, 4.8), tam=8.5, titulo='Documentos')
    d.h1('2. Diagramas')
    d.p('Los diagramas están en `documentacion/diagramas`, en una carpeta por tipo. Cada uno tiene sus versiones SVG, '
        'PDF y PNG, y los que se escriben en Mermaid, también su fuente editable.')
    d.tabla(['Código', 'Diagrama', 'Carpeta', 'Archivo', 'Documento'],
            [(c, n, f'`{carpeta}`', archivo,
              {'UML-01': 'CU-01', 'ARQ-01': 'DAS-01 y DEP-01', 'BDD-01': 'BDD-01', 'UML-02': 'DAS-01'}.get(c, 'UML-01'))
             for c, n, carpeta, archivo, _ in DIAGRAMAS_UML],
            anchos=(1.6, 3.4, 3.3, 5.4, 2.3), tam=8.5, titulo='Diagramas')
    d.p(f'La carpeta `{CASOS_DE_USO}` contiene 14 diagramas: el general (`CU-00`) y uno por caso de uso (`CU-01` a '
        '`CU-13`), cada uno con el nombre de su caso.')
    d.h1('3. Matrices')
    d.tabla(['Código', 'Archivo', 'Hojas', 'Contenido'], [
        ('MTZ-01', f'`matrices/{TRAZABILIDAD}`',
         'Control, Trazabilidad, Requisitos funcionales, No funcionales, Historias, Casos de uso, Casos de prueba y Recorridos',
         'Relación de cada requisito con su historia, su caso de uso y sus pruebas.'),
        ('DIC-01', f'`matrices/{DICCIONARIO}`', 'Control, Tablas, Campos y Relaciones',
         'Descripción de las 27 tablas, de cada campo y de las 39 claves foráneas.'),
    ], anchos=(1.6, 6.8, 3.8, 3.8), tam=8, titulo='Matrices')
    d.h1('4. Identificadores')
    d.tabla(['Prefijo', 'Elemento', 'Cantidad', 'Documento'], [
        ('RF', 'Requisito funcional', str(len(RF)), 'ERS-01'),
        ('RNF', 'Requisito no funcional', str(len(RNF)), 'ERS-01'),
        ('HU', 'Historia de usuario', str(len(HU)), 'HU-01'),
        ('CU', 'Caso de uso', '13', 'CU-01'),
        ('CP', 'Caso de prueba', str(len(CASOS_PRUEBA)), 'PRU-01'),
        ('E2E', 'Recorrido de extremo a extremo', str(len(E2E)), 'PRU-01'),
        ('PI', 'Caso de contrato del servicio', '21', 'PRU-01'),
        ('IF', 'Interfaz entre componentes', '8', 'INT-01'),
    ], anchos=(2.0, 7.0, 2.4, 4.6), alin='llcl', titulo='Identificadores')
    d.p('Cada requisito funcional tiene una historia y un caso de uso con el mismo número: RF-05, HU-05 y CU-05 '
        'describen el cribado.')
    d.h1('5. Sistema descrito')
    d.tabla(['Elemento', 'Versión', 'Dónde se declara'], VERSIONES, anchos=(3.8, 3.2, 9.0), tam=8.5, titulo='Versiones')
    d.h1('6. Generación de los entregables')
    d.tabla(['Paso', 'Comando, desde `documentacion/fuentes`', 'Resultado'], [
        ('1', '`python dibujar-casos-de-uso.py`', 'Los 14 diagramas de casos de uso.'),
        ('2', '`python generar-entidad-relacion.py`', 'Las fuentes Mermaid del esquema completo y de sus cinco partes.'),
        ('3', '`renderizar-diagramas.ps1`', 'SVG, PDF y PNG de cada fuente Mermaid.'),
        ('4', '`python generar-entregables.py`', 'Los 13 documentos DOCX y las 2 matrices XLSX.'),
        ('5', '`exportar-pdf.ps1`', 'Índice actualizado y PDF de cada documento, con los diagramas a 600 ppp.'),
    ], anchos=(1.4, 8.0, 6.6), alin='cll', titulo='Generación')
    d.guardar(documento('IND-01'))
