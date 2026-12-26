"""Genera PRU-02 a partir del registro conservado y de las evidencias de interfaz."""
import json
from pathlib import Path

from construccion import CASOS_PRUEBA, E2E, FASES_CRIBADO, RF, RNF
from formato import Documento

base = Path(__file__).resolve().parents[1] / 'pruebas'
data = json.loads((base / 'resultados.json').read_text(encoding='utf8'))
rows = data['casos']
index = json.loads((base / 'registro/indice.json').read_text())
groups = {'APP': 'Aplicación · Flutter', 'WEB': 'Panel · Jest', 'API': 'Servicio · pytest',
          'ML': 'Modelo · pytest', 'PI': 'Contrato HTTP'}
assert len(set(r[0] for r in rows)) == len(rows)
assert all(r[3] in ('Aprobada', 'Omitida') for r in rows)
assert sum(r[3] == 'Omitida' for r in rows) == 4
d = Documento('PRU-02', 'Informe de ejecución de pruebas',
              'Documentar los casos, los resultados observados y los límites de la verificación de DyslexiaApp. Complementa el plan PRU-01.')
d.h1('1. Dictamen de pruebas')
d.p(f'De {len(rows)+2} casos de las suites, el contrato y la integración Android, {len(rows)-3} se aprobaron, uno falló y cuatro se omitieron. '
    'El fallo corresponde a la descarga de voz con el proveedor deshabilitado en la demostración. El esquema TiDB y el uso en un dispositivo físico requieren verificación adicional.')


def balance(title, items):
    return [title, str(len(items)), *[str(sum(r[3] == state for r in items))
                                      for state in ('Aprobada', 'Fallida', 'Omitida')]]


d.tabla(['Componente', 'Casos', 'Aprobados', 'Fallidos', 'Omitidos'],
        [balance(v, [r for r in rows if r[0].startswith(k+'-')]) for k, v in groups.items()]
        + [['Android · integración','2','1','1','0'],['Total','411','406','1','4']], (5.4, 2, 3, 2.6, 3), alin='lcccc')
d.p('Los 26 casos funcionales agrupan comprobaciones de esas mismas suites. Los recorridos anteriores, las observaciones de pantalla, las variantes de diagnóstico y las peticiones de carga se informan aparte. Flutter analyze finalizó sin observaciones.')
d.h2('1.1 Condiciones de ejecución')
env = data['entorno']
d.ficha([('Referencia', '26 de diciembre de 2026 · revisión a91569a · Android 1.3.18+22 · modelo 5.3.0.'),
         ('Entorno local', f"Windows · Python {env['python']} · Flask {env['flask']} · Waitress {env['waitress']} · scikit-learn {env['scikit_learn']}."),
         ('Interfaz', 'Emulador de tableta Android 15 (API 35) y Chrome sin interfaz gráfica. Servicio local con SQLite y cuentas ficticias.'),
         ('Aceptación', 'Cada prueba debe satisfacer todas sus aserciones. En PI se compara la respuesta con el valor esperado. Una omisión queda fuera de los éxitos.'),
         ('Alcance clínico', 'El cribado orienta al adulto. Las pruebas de software no establecen sensibilidad clínica ni permiten diagnosticar dislexia.')])
d.h2('1.2 Cómo consultar la evidencia')
d.p('Localice el requisito en la sección 2, consulte el procedimiento y busque el identificador en el registro de la sección 6. El archivo resultados.json conserva los nombres de prueba para buscarlos en el código. Las capturas de interfaz documentan estados visibles; las comprobaciones internas dependen de las aserciones.')
d.salto()
d.h1('2. Trazabilidad y casos funcionales')
refs = ['API · autorización y sesiones', 'API-032 · configuración TLS; sin ensayo remoto', 'API · acceso y configuración; alcance parcial',
        'CP-25 · E2E-12', 'CP-04, 22 y 26 · E2E-11', 'PI-01 a PI-21 · CP-08 y 10',
        'CP-24 · E2E-08', 'Análisis estático; esquema TiDB sin validar']
d.tabla(['ID', 'Requisito', 'Referencia de verificación'],
        [(r['id'], r['nombre'], ', '.join(c[0] for c in CASOS_PRUEBA if c[1] == r['id'])) for r in RF]
        + [(r['id'], r['nombre'], ref) for r, ref in zip(RNF, refs)], (2, 7.5, 6.5))
d.p('Para repetir cada CP, prepare el estado inicial de la ficha, ejecute la acción con los datos indicados y compare la salida con el criterio. Las referencias agrupan las pruebas del archivo que ejercita ese comportamiento.')

setup = [
    'Registrar un adulto y repetir el alta con uno de sus identificadores.',
    'Crear dependencias de una cuenta, eliminarla y consultar las tablas relacionadas.',
    'Autenticar, renovar y probar las credenciales de sesión anteriores.',
    'Abrir una sesión, interrumpir el transporte y leer el almacén de sesión.',
    'Solicitar recuperación, cambiar la clave e intentar reutilizar el código.',
    'Crear dos adultos y pedir con el segundo el perfil del primero.',
    'Probar las fechas fuera de rango y comprobar el rechazo del alta.',
    'Quitar o añadir una ronda al conjunto válido de 32 y enviar ambos cuerpos.',
    'Conservar el identificador del intento, evaluar dos veces y contar resultados.',
    'Completar las siete fases y comparar las rondas serializadas con el esquema.',
    'Evaluar un rendimiento extremo con y sin alerta y comparar la clasificación.',
    'Resolver la misma tarea con dos respuestas y comparar los estados visuales.',
    'Asignar una práctica, completar las rondas y consultar las evaluaciones.',
    'Configurar la palabra objetivo, evaluar la escritura y leer la puntuación.',
    'Guardar el progreso, adelantar el reloj y volver a cargar el intento.',
    'Interrumpir una actividad y cambiar al segundo perfil antes de consultar el inicio.',
    'Crear aula y actividad con un docente e intentar usarlas con otra cuenta.',
    'Canjear un código, emitir otro y consultar la sesión del primer dispositivo.',
    'Repetir el acceso con códigos inválidos y comprobar el límite de intentos.',
    'Canjear un código y solicitar los perfiles del adulto con esa sesión.',
    'Sincronizar varias rondas y reenviar una versión anterior del avance.',
    'Simular indisponibilidad, entregar, restaurar el modelo y volver a enviar.',
    'Alterar el orden de presentación y comparar los índices tras la entrega.',
    'Generar el informe desde un resultado no concluyente e inspeccionar su texto.',
    'Renderizar tareas y juegos en ambos tamaños y detectar desbordamientos.',
    'Simular un error de síntesis, comprobar el aviso y la continuidad de la tarea.']
assert len(setup) == len(CASOS_PRUEBA)
links = ['API-066','API-076','API-068','APP-100','API-077','API-070','API-083 a 085',
         'PI-13 y PI-14','API-086','APP-148','API-051 y 054','APP-169','API-060',
         'APP-029','APP-144','APP-125','API-055','API-056','API-057','API-056',
         'API-056','API-058','API-059','APP-178','APP-039 a 042, 044, 048 a 057, 181, 194 y 200','APP-162 e INT-02']
for i, (key, req, scenario, expected, files) in enumerate(CASOS_PRUEBA):
    if i % 3 == 0:
        d.salto()
        d.h2(f'2.{i//3+1} Casos {key} a {CASOS_PRUEBA[min(i+2,25)][0]}')
    matches = [r for r in rows if f'`{r[1]}`' in files]
    assert matches and all(r[3] == 'Aprobada' for r in matches)
    d.ficha([('Caso', scenario), ('Preparación y acción', setup[i]), ('Criterio', expected),
             ('Resultado', ('Parcial. Se verificó la recuperación del reproductor. Falta comprobar el aviso en el dispositivo.' if key == 'CP-26' else 'Aprobado. Aserciones satisfechas en la ejecución indicada.') + ' Véase ' + links[i] + '.'),
             ('Evidencia', files)], cabecera=f'{key}   /   {req}   ·   {next(r["nombre"] for r in RF+RNF if r["id"] == req)}')
d.salto()
d.h1('3. Contrato y rendimiento del servicio')
d.p('El guion medir_api.py ejecuta los casos PI con TestingConfig y SQLite en memoria. La sección 6 conserva la petición o condición de cada caso y la comparación de resultados. Para la carga se inicia Waitress en la máquina local y se eleva temporalmente el límite de solicitudes.')
d.tabla(['Clientes', 'Envíos', 'Correctos', 'Errores', 'Mediana', 'P95', 'P99'],
        [[k.split('_')[-1] if 'concurrente' in k else '1', str(v['solicitudes']), str(v['correctas']), str(v['errores']),
          *[f'{v[s]:.1f}'.replace('.', ',') for s in ('mediana_ms','p95_ms','p99_ms')]]
         for k,v in data.items() if k.startswith('latencia_')], (2,2,2.6,2,2.6,2.4,2.4), alin='ccccccc')
d.p('Tiempos en milisegundos. Tras 20 solicitudes de calentamiento se midieron 500 envíos secuenciales y tres series de 400. El P95 indica el tiempo dentro del cual terminó el 95 % de los envíos. Estas mediciones excluyen la red pública y no fijan un límite de aceptación en producción.')
c = data['consistencia']
d.p(f"Concordancia del modelo. En {c['casos']} registros de prueba, {c['etiquetas_iguales']} etiquetas coincidieron entre el cálculo directo y la API. En {c['dentro_de_tolerancia']} casos la diferencia de probabilidad fue como máximo 0,00005. La mayor diferencia observada fue {c['diferencia_maxima']:.9f}.".replace('0.000','0,000'))
d.h2('3.1 Límites y acciones de verificación')
d.ficha([('Base de datos', 'Cuatro pruebas de test_modelo_escolar_tidb.py requieren DB_ESQUEMA_PRUEBAS_MER y dos migraciones en una base aislada. Ejecutarlas antes de certificar el esquema.'),
         ('Mantenimiento', 'pytest comunicó 29 advertencias, entre ellas el uso heredado de Query.get en SQLAlchemy. Revisar la compatibilidad al actualizar dependencias.'),
         ('Trabajo de campo', 'Repetir el recorrido con un equipo físico y evaluar la comprensión de instrucciones con docentes. No se recogieron valoraciones de usuarios.'),
         ('Desconexión', 'Interrumpir la red durante la entrega, restablecerla y comprobar que existe un único resultado. CP-04, CP-09 y CP-22 cubren partes de este riesgo.')])
d.salto()
d.h1('4. Recorridos de extremo a extremo')
d.p('Antecedentes de PRU-01 · aplicación 1.3.12. Los doce primeros resultados corresponden a esa versión. Los dos últimos escenarios delimitan la cobertura disponible.')
d.tabla(['Caso', 'Acción', 'Observación', 'Estado'], [(k, s, o, 'Aprobado') for k,_,s,o in E2E] +
        [('E2E-13','Cortar la red al enviar.','Cobertura automatizada parcial; falta el recorrido completo.','Parcial'),
         ('E2E-14','Probar en equipo físico.','Solo se dispuso de emulación.','Sin ejecutar')], (2,5.3,6,2.7),tam=8.5)
d.h2('4.1 Antecedentes de la versión 1.3.18')
d.p('Dos recorridos anteriores con 32 tareas y el modelo 5.3.0 dieron riesgo medio: 10,8 % y 10,1 %. En el segundo se interrumpió la sesión y se retomó en la tarea 14. Las cifras describen respuestas ficticias y no son valores de aceptación para otros perfiles.')


def vista(title, req, action, expected, observed, files, origin='archivo'):
    d.salto()
    d.h2(title)
    folder = base.parent / 'capturas/app' if origin == 'archivo' else base / 'interfaz'
    d.ficha([('Referencia', req + ' · ' + origin), ('Procedimiento', action),
             ('Criterio', expected), ('Observación', observed)])
    for file, caption in files:
        d.figura(folder / (file + '.png'), caption, alto_max=7.15 if len(files) > 1 else 14.4)


d.salto()
d.h1('5. Evidencias de interfaz')
d.p('Las fichas identificadas como «archivo» se basan en capturas del manual de la versión 1.3.18. Las identificadas como «ejecución local» proceden de la sesión de verificación de este informe. Cada observación se limita al estado que muestra la imagen.')
d.h2('5.1 Preparación del cribado')
d.p('Usar un adulto de prueba con un perfil ficticio de 7 a 12 años. Iniciar el cribado y completar todas las tareas. Ante aciertos y errores, comprobar que se mantiene la misma respuesta visual (CP-12). Revisar la presencia de las 32 rondas al enviar el intento (CP-10).')
d.tabla(['Fase', 'Tareas', 'Interacción'], [(n,str(c),a) for n,c,a in FASES_CRIBADO], (4.1,1.7,10.2))
d.p('Las imágenes ilustran un ejemplo de cada fase. Una imagen estática por sí sola no permite verificar la reproducción del sonido, el tiempo de exposición ni la persistencia.')
app = [
    ('Registro y recuperación','RF-01 y RF-03','Desde el acceso, abrir el alta y después la recuperación.','Deben aparecer formularios distintos.','Se distinguen la creación de cuenta y la solicitud de recuperación.','registro|Alta de adulto.|recuperar|Recuperación de acceso.'),
    ('Perfiles','RF-04','Abrir la gestión de perfiles y elegir crear uno.','Se puede distinguir el alta de la selección.','Se ven los campos del perfil y la lista de perfiles disponibles.','perfil nuevo|Datos del perfil.|elegir perfil|Selección del perfil activo.'),
    ('Progreso guardado','RF-07','Interrumpir una prueba y una práctica; consultar el inicio.','Las actividades deben poder identificarse por tipo.','El aviso de salida y las dos listas permiten identificar la actividad que se va a retomar.','cribado salir|Confirmación de salida.|inicio|Pruebas y juegos sin terminar.'),
    ('Inicio y orientación','RF-05','Iniciar el cribado y abrir las instrucciones.','Lumi debe presentar la actividad y el progreso.','Se observa la bienvenida y el recorrido de siete fases.','cribado bienvenida|Bienvenida de Lumi.|cribado instrucciones|Instrucciones de la fase.'),
    ('Discriminación y sonidos','RF-05','Buscar la letra de referencia y avanzar a la tarea auditiva.','La cuadrícula y las opciones auditivas deben diferenciarse.','La primera tarea muestra la referencia y la segunda ofrece letras para elegir.','cribado letras iguales|Fase 1. Discriminación visual.|cribado sonidos|Fase 2. Sonidos y letras.'),
    ('Memoria secuencial','RF-05','Observar la serie y esperar el turno de respuesta.','El teclado debe permitir reproducir el orden observado.','La presentación de la serie y el teclado corresponden a momentos diferentes.','cribado memoria mirar|Fase 3. Presentación de la secuencia.|cribado memoria responder|Fase 3. Turno de respuesta.'),
    ('Dictado y gramática','RF-05','Abrir el dictado y clasificar una oración en la fase siguiente.','La elección de palabras debe dar paso a la evaluación de una frase.','Se ven opciones escritas y dos alternativas para clasificar la oración.','cribado dictado|Fase 4. Dictado.|cribado frases|Fase 5. Velocidad y gramática.'),
    ('Composición de palabras','RF-05','Identificar la letra que sobra y luego completar una palabra.','Las instrucciones deben separar eliminación y selección.','Las dos tareas muestran consignas y controles diferentes.','cribado letra intrusa|Fase 6. Letra intrusa.|cribado letra perdida|Fase 7. Completar palabra.'),
    ('Resultado e informe','RF-13 y RNF-07','Completar las 32 tareas y consultar el informe del perfil.','Identificar el nivel y el alcance orientativo.','Se muestran el resultado y el informe de ejemplo del recorrido ficticio.','resultado|Nivel de riesgo al terminar.|informe|Documento de resultados.'),
    ('Historial del perfil','RF-13','Abrir las estadísticas y cambiar a la vista histórica.','Deben diferenciarse los indicadores y las pruebas individuales.','Se observan el resumen y el historial del perfil.','estadisticas resumen|Indicadores del perfil.|estadisticas historial|Consulta histórica.'),
    ('Práctica visual y auditiva','RF-06','Elegir cada modalidad desde Juegos.','Cada modalidad debe mostrar su propia tarea.','Se ven el ejercicio visual y la corrección del juego auditivo. La corrección corresponde a la práctica.','juego visual|Discriminación visual.|juego sonido|Sonido y letra.'),
    ('Práctica de memoria y dictado','RF-06','Abrir ambas modalidades con el mismo perfil.','Distinguir la secuencia de la escritura al dictado.','Las pantallas ofrecen controles específicos para cada ejercicio.','juego memoria|Memoria secuencial.|juego dictado|Dictado auditivo.'),
    ('Práctica de ortografía','RF-06','Seleccionar el juego de errores ortográficos.','El niño debe poder consultar la consigna antes de responder.','Se observan la ayuda de juego y la actividad de ortografía.','juego instrucciones|Ejemplo de instrucciones de práctica.|juego ortografia|Errores ortográficos.'),
    ('Aula y asignación','RF-08 y RF-09','Con una cuenta docente, abrir seguimiento y asignar una actividad.','Se identifican los avances y las opciones de asignación.','Las tarjetas muestran el estado y se ofrece la elección de actividad.','seguimiento|Seguimiento móvil.|asignar|Selector de actividad.'),
    ('Acceso del estudiante','RF-10 y RF-11','Entrar como estudiante y usar un código de actividad iniciada.','Debe abrirse la actividad vinculada con su progreso.','Se observa la entrada por código y una actividad que se puede continuar en la ronda 7.','estudiante|Entrada del estudiante.|estudiante actividad|Avance recuperado.')]
web = [
    ('Acceso por rol','RF-02','Abrir los accesos administrativo y de adultos.','Identificar a qué tipo de cuenta corresponde cada formulario.','Ambas pantallas distinguen el destino del inicio de sesión.','login|Administración.|acceso-adultos|Docentes y familias.'),
    ('Resumen adaptable','RNF-04','Consultar el resumen con sesión administrativa en dos tamaños.','Conservar los indicadores principales en una columna estrecha.','En ambas vistas se leen tres tutores, diez evaluaciones y dos alertas.','resumen|Resumen de escritorio.|movil|Vista estrecha de Chrome.'),
    ('Usuarios e historial','RF-13','Abrir Usuarios y consultar el historial de un perfil ficticio.','La ventana debe identificar el perfil y sus evaluaciones.','La ficha muestra dos evaluaciones del perfil seleccionado.','usuarios|Listado de perfiles.|historial|Historial del perfil.'),
    ('Inspección de resultados','RF-13','Abrir Resultados y seleccionar la primera evaluación.','El detalle debe coincidir con la fila de origen.','En la fila y el detalle se observa un 10,1 % de riesgo medio.','resultados|Lista de evaluaciones.|detalle|Evaluación seleccionada.'),
    ('Seguimiento por rol','RF-08 y RF-11','Abrir Seguimiento en administración y con la cuenta docente.','Mostrar estados y avances, con acciones para el docente.','La vista docente permite asignar y retomar actividades.','seguimiento|Consulta administrativa.|docente|Acciones del docente.'),
    ('Formularios del docente','RF-04 y RF-09','Elegir Asignar y luego Nuevo perfil; cerrar sin guardar.','Deben mostrarse los campos de cada operación.','Se abren el selector de actividad y el formulario del perfil. La captura acredita la apertura.','asignar|Selección del cribado.|perfil|Alta de perfil.'),
    ('Actividad entregada','RF-12','Seleccionar Historial en la fila de un estudiante.','Mostrar el tipo de actividad y su resultado.','El historial presenta una prueba de cribado y su recomendación.','historial-doc|Historial de actividades del estudiante.'),
    ('Actualizaciones Android','WEB · ApkUpdates.test.js','Abrir Versiones Android con una cuenta administradora.','Mostrar el selector de APK y el historial.','La versión 1.3.18 (22) es un registro simulado local. No se publicó ningún archivo.','versiones|Formulario e historial de la demostración.')]
for i, (title, req, action, expected, observed, images) in enumerate(app + web, 2):
    parts = images.split('|')
    archived = i < len(app) + 2
    vista(f'5.{i} {title}', req, action, expected, observed,
          [(('' if archived else 'qa-')+n, c) for n,c in zip(parts[::2],parts[1::2])],
          'archivo' if archived else 'ejecución local · Chrome')

vista('5.25 Validación de campos en Android','RF-02','Con la sesión cerrada, pulsar Iniciar sesión sin escribir datos.',
      'Impedir el acceso e identificar los dos campos obligatorios.',
      'Aprobado. Aparecen «El usuario es requerido» y «La contraseña es requerida». El aviso de cribado orientativo sigue visible.',
      [('qa-android','Estado inicial del acceso.'),('qa-vacio','Validación de usuario y contraseña.')], 'ejecución local · Android 15')
d.salto()
d.h1('6. Registro individual de ejecución')
d.p('Las páginas siguientes son capturas de una vista generada con los datos de los ejecutores. Cada línea conserva el identificador, el archivo de origen, la descripción original y el estado. Las pruebas parametrizadas ocupan una línea por combinación.')
d.tabla(['Serie', 'Origen en v2.0', 'Método'], [
    ('APP','dyslexia_app/test','Flutter · lógica, widgets y presentación.'),
    ('WEB','web/frontend/src','Jest · componentes y acciones del panel.'),
    ('API','web/backend/tests','pytest · solicitudes, sesiones y persistencia.'),
    ('ML','ml/tests','pytest · esquema, transformación y experimentos del modelo.'),
    ('PI','ml/tesis/medir_api.py','Comparación explícita del valor esperado y el obtenido.')], (2,5.5,8.5))
d.p('Para repetir un caso, localizar el archivo y el nombre exacto en la revisión indicada. Preparar las dependencias de su suite, ejecutar la prueba con sus datos definidos y contrastar cada aserción. Las instrucciones de generación se incluyen en pruebas/README.md.')
seen = set()
for name in index:
    first, last = Path(name).stem.split('_')
    prefix = first.split('-')[0]
    d.salto()
    if prefix not in seen:
        seen.add(prefix)
        d.h2(f'6.{len(seen)} {groups[prefix]}')
    d.figura(base / 'registro' / name, f'{first} a {last} · {groups[prefix]}.', alto_max=19.3)
d.salto()
d.h1('7. Jest: ejecución y código de las pruebas')
d.p('Se ejecutaron las tres suites del panel en serie con CI=true y el comando npm test -- --watchAll=false --runInBand --verbose --colors=false --json --outputFile=qa-jest.json. El registro detallado confirma 11 pruebas aprobadas en 11,394 segundos.')
d.figura(base/'codigo/jest.png','Salida de Jest capturada desde el registro de texto, sin las rutas locales de entrada y salida.')
d.p('Las pruebas montan componentes React y sustituyen llamadas remotas por respuestas controladas. Los nombres, códigos, credenciales de ejemplo y archivos de las pruebas son ficticios. La duración incluye la ejecución de las suites y su preparación.')
d.p('Cada ficha reproduce el bloque de prueba íntegro con los números de línea de la revisión a91569a. Las líneas largas se ajustan al ancho de la página. Los métodos expect comprueban cambios en la interfaz y llamadas a las dependencias simuladas.')
details = [
    ('Paginación y detalle','12 cribados de 90 segundos.','Pasar de página, buscar Tutor 11, abrir el detalle y buscar no-existe.','10 filas al inicio, 2 en la página siguiente y 1 tras filtrar. El detalle muestra 1 min 30 s y la búsqueda final informa que no hay resultados.'),
    ('Historial por perfil','Dos perfiles de una tutora, con resultados distintos.','Buscar Carlos y abrir su historial.','La lista pasa de dos filas a una. El diálogo contiene el resultado medio de Carlos y excluye el de Lucía.'),
    ('Filtros combinados','Cuatro registros con probabilidades 45, 80, 10 y 1,7.','Ordenar, aplicar alerta y riesgo alto, limpiar y elegir Sin alerta.','Luis queda primero. La combinación deja una fila, limpiar recupera cuatro y Sin alerta muestra solo a Eva.'),
    ('Recuperación tras un error','Primera llamada rechazada por desconexión; segunda respuesta vacía.','Abrir Resultados y pulsar Reintentar tras el aviso.','La alerta desaparece y se comunica que aún no hay evaluaciones.'),
    ('Resumen global','Doce pruebas globales, tres positivas y una fila no concluyente en la consulta.','Montar el resumen y comprobar porcentaje, tabla y enlace.','La cifra global es 25,0 %, la tabla conserva el nivel no concluyente y el enlace dirige a /results.'),
    ('Visibilidad de contraseña','El servicio simulado rechaza las credenciales.','Alternar la visibilidad, enviar y comprobar el foco.','Se conserva la entrada enviada. La alerta de credenciales inválidas recibe el foco.'),
    ('Campos obligatorios','Formulario vacío con servicio de autenticación simulado.','Enviar sin escribir usuario ni contraseña.','Se muestran ambos mensajes, el foco vuelve al usuario y el servicio recibe cero llamadas.'),
    ('Envíos simultáneos','Solicitud de autenticación retenida y fallo posterior de red.','Intentar enviar dos veces y después rechazar la solicitud.','Una sola llamada, botón bloqueado durante la espera y habilitado tras el error. La contraseña se conserva.'),
    ('Transferencia de actividad','Ana lleva 12 de 32 tareas; otro perfil figura en pausa.','Filtrar En curso, pulsar Retomar y confirmar la emisión.','El otro perfil desaparece. Antes de confirmar no se emite código. Después aparece el código ficticio y la tarea 13.'),
    ('Actividad en pausa','Segundo perfil con una prueba pausada.','Pulsar Retomar en la fila de Leo.','Se solicita directamente el código de la segunda actividad y se muestran el nombre del perfil y el código de prueba.'),
    ('Publicación de APK','Archivo simulado, transferencia al 100 % y versión de prueba 1.1.2.','Seleccionar el archivo, subir y verificar. Pulsar Publicar y confirmar.','La verificación utiliza el identificador de la carga. No hay publicación antes de la acción explícita. Tras confirmar se muestra la versión publicada en el entorno simulado.')]
src = json.loads((base/'codigo/fuentes.json').read_text())
for i,(name,pre,action,criterion) in enumerate(details,1):
    key = f'WEB-{i:03}'
    _,file,a,b = next(r for r in src if r[0]==key)
    d.salto()
    d.h2(f'7.{i} {key} · {name}')
    d.ficha([('Preparación',pre),('Procedimiento',action),('Salida esperada',criterion),
             ('Resultado','Aprobado. Jest confirmó las aserciones del bloque reproducido a continuación.')])
    d.figura(base/'codigo'/f'{key}.png',f'{Path(file).name} · líneas {a} a {b}.',alto_max=14.4)
d.salto()
d.h1('8. Código de Flutter, servicio y modelo')
for key,file,a,b in src[:3]:
    explanation = {'APP-029':'Dictado: «solxx» frente a «sol» da 0,6 y queda bajo el umbral de acierto.',
                   'API-060':'La entrega de diez rondas recibe HTTP 200, finaliza la práctica y deja cero predicciones.',
                   'ML-008':'Con diez rondas, la décima conserva ocho aciertos y las métricas ausentes se representan con NaN.'}
    d.p(f'{key} · Aprobado. {explanation[key]}')
    d.figura(base/'codigo'/f'{key}.png',f'{Path(file).name} · líneas {a} a {b}.')
d.salto()
d.h1('9. Integración nativa e incidencias')
d.p('Se compiló una copia de la revisión auditada con identificador Android terminado en .qa y la dirección local del emulador. Ambas pruebas usaron el servidor de demostración con SQLite.')
d.ficha([('Archivo','integration_test/mobile_auth_test.dart'),('Acción','Registrar dos tutores temporales, restaurar la sesión del primero, crear un perfil y consultarlo desde el segundo. Cerrar la sesión.'),
         ('Criterio','Lista vacía para el segundo tutor, respuesta 404 al consultar el perfil ajeno y sesión eliminada al salir.'),
         ('Resultado','Aprobado. El nombre original menciona TiDB; el motor utilizado fue SQLite.')],cabecera='INT-01 · Autenticación y aislamiento')
d.ficha([('Archivo','integration_test/eva_voice_test.dart'),('Acción','Pedir al servidor la introducción de la primera fase y repetir la solicitud con el mismo cliente.'),
         ('Criterio','Obtener audio válido, reutilizarlo en memoria, reproducirlo dos veces y cancelar la locución.'),
         ('Resultado','Fallido. La primera solicitud devolvió un error de configuración de ElevenLabs. La ejecución no alcanzó las comprobaciones de reproducción.'),
         ('Seguimiento','Repetir con un proveedor autorizado en un entorno de pruebas. Mantener separada la verificación de las instrucciones locales.')],cabecera='INT-02 · Descarga de voz')
d.figura(base/'codigo/android.png','Extracto de la ejecución nativa original. Se excluyeron rutas personales y la traza extensa.')
d.h2('9.1 Comprobación adicional de audio local')
d.p('En una copia temporal se usó InstructionSpeechClient() sin inyectar el cliente remoto. La lectura inicial de 121 005 bytes tardó 21 ms y la repetición registró 0 ms. Las dos reproducciones finalizaron en 10 638 y 10 171 ms. La cancelación se confirmó en 15 ms. La variante aprobó y se excluye del total porque cambió la fuente de audio. INT-02 conserva el fallo original.')
d.guardar(base / 'Informe de ejecución de pruebas.docx')
