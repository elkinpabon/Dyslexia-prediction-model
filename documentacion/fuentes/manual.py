"""Manual de usuario (MAN-01): aplicación móvil y panel web, con capturas de datos ficticios."""

from formato import Documento
from rutas import captura, documento

ANCHO, ANCHO_DIALOGO = 13.0, 10.0


def _app(d, nombre, pie, ancho=ANCHO):
    d.figura(captura('app', nombre), pie, ancho=ancho, alto_max=11.5 if nombre == 'informe' else 8.2)


def _panel(d, nombre, pie, ancho=14.0):
    d.figura(captura('panel', nombre), pie, ancho=ancho, alto_max=12.0)


def _pasos(d, *pasos):
    """Pasos numerados desde 1 en cada procedimiento."""
    d.tabla(['Paso', 'Qué hacer'], [(str(i), p) for i, p in enumerate(pasos, 1)], anchos=(1.4, 14.6), alin='cl', tam=9.5)


def manual():
    d = Documento('MAN-01', 'Manual de usuario',
                  'Explica paso a paso cómo usar la aplicación móvil y el panel web a las familias, a los docentes, a los '
                  'estudiantes y a quien administra el sistema.')

    # ------------------------------------------------------------------ introducción
    d.h1('1. Antes de empezar')
    d.p('DyslexiaApp es una aplicación para niños de 7 a 12 años. Tiene una **prueba de cribado** de 32 tareas, que estima '
        'si conviene consultar con un especialista, y cinco **juegos de práctica**. Lumi, la mascota, explica cada '
        'actividad en voz alta. El panel web permite seguir a los estudiantes y administrar el sistema desde un navegador.')
    d.p('**El resultado del cribado es orientativo.** No es un diagnóstico y no descarta la dislexia. El diagnóstico solo '
        'puede hacerlo un profesional con una evaluación completa.')
    d.tabla(['Si usted es', 'Lea', 'Qué podrá hacer'], [
        ('Madre, padre o representante', 'Secciones 2 a 7', 'Crear la cuenta y los perfiles, acompañar la prueba, los juegos y la lectura del resultado.'),
        ('Docente', 'Secciones 2 a 8 y 11', 'Además, organizar aulas, asignar actividades con un código y seguir el avance.'),
        ('Estudiante, con ayuda de un adulto', 'Sección 9', 'Entrar con un código a la actividad asignada.'),
        ('Administrador', 'Sección 12', 'Consultar usuarios, resultados y seguimiento, y publicar versiones de la aplicación.'),
    ], anchos=(4.2, 3.6, 8.2), titulo='Qué leer según su papel')
    d.h2('1.1 Qué necesita')
    d.lista(['Una tableta o un teléfono con Android. La aplicación se usa siempre en horizontal.',
             'Conexión a internet para entrar, enviar la prueba y recibir el resultado.',
             'El volumen encendido y un lugar tranquilo. Los auriculares ayudan si hay ruido.',
             'Para el panel web, un navegador actual en un computador, una tableta o un teléfono.'])
    d.h2('1.2 Instalar y actualizar la aplicación')
    _pasos(d, 'Abra en el dispositivo el archivo de instalación (APK) que le entregó el equipo del proyecto.',
           'Si Android pregunta, permita la instalación desde ese origen y pulse «Instalar».',
           'Abra DyslexiaApp desde el icono de la letra «d».')
    d.p('Cuando hay una versión nueva, la aplicación muestra «Actualización disponible». Pulse «Ver actualización» y después '
        '«Descargar e instalar»; sus datos y perfiles se conservan. También puede pulsar «Buscar actualizaciones» en '
        '«Configuración».')
    d.p('Las capturas de este manual se tomaron en una tableta y en el panel web con personas y datos ficticios.')

    # ------------------------------------------------------------------ cuenta
    d.h1('2. Cuenta y acceso')
    d.p('La cuenta es siempre de una persona adulta. La pantalla de acceso también da entrada al estudiante, con el botón '
        '«Soy estudiante».', junto=True)
    _app(d, 'acceso', 'Pantalla de acceso.')
    d.h2('2.1 Crear la cuenta')
    _pasos(d, 'En la pantalla de acceso pulse «Crear cuenta».',
           'Si es docente, active «Soy profesor/a». En familia no es necesario, y puede activarlo más adelante.',
           'Escriba su nombre, su edad (18 años o más), un nombre de usuario y su correo.',
           'Escriba dos veces la contraseña: mínimo 8 caracteres, con letras y números.',
           'Pulse «Leer términos y condiciones», léalos y marque la casilla de aceptación.',
           'Pulse «Crear Cuenta». La sesión queda abierta.')
    _app(d, 'registro', 'Formulario para crear la cuenta.')
    d.h2('2.2 Entrar, salir y recuperar la contraseña')
    d.p('Para entrar escriba su **usuario**, no el correo, y su contraseña, y pulse «Iniciar Sesión». Para salir toque el '
        'icono de la cuenta, arriba a la derecha del inicio, y elija «Cerrar sesión». Sus perfiles y su historial se conservan.')
    d.p('Si olvidó la contraseña:', junto=True)
    _pasos(d, 'Pulse «¿Olvidaste tu contraseña?».', 'Escriba el correo con que se registró y pulse «Enviar código».',
           'Copie el código que llega al correo. Vale 15 minutos y sirve una sola vez.',
           'Péguelo en la aplicación, escriba dos veces la contraseña nueva y pulse «Restablecer contraseña».')
    _app(d, 'recuperar', 'Recuperación de la contraseña.')

    # ------------------------------------------------------------------ inicio
    d.h1('3. Pantalla de inicio')
    _app(d, 'inicio', 'Inicio con una prueba y un juego sin terminar.')
    d.tabla(['Elemento', 'Para qué sirve'], [
        ('Nombre del niño, arriba a la izquierda', 'Muestra el perfil activo. Tóquelo para cambiarlo.'),
        ('«Disponible»', 'Indica si hay conexión con el servicio.'),
        ('Sol y luna', 'Cambia entre tema claro y oscuro.'),
        ('Icono de información', 'Abre una guía breve para docentes.'),
        ('Icono de la cuenta', 'Abre «Mi perfil» y «Cerrar sesión».'),
        ('«¡Empezar la prueba!»', 'Inicia la prueba de cribado.'),
        ('«¡Vamos a jugar!»', 'Abre los cinco juegos de práctica.'),
        ('«Pruebas sin terminar» y «Juegos sin terminar»', 'Permiten continuar lo que quedó a medias.'),
        ('Barra inferior', 'Lleva a «Inicio», «Perfiles», «Perfil docente» (solo docentes) y «Configuración».'),
    ], anchos=(5.6, 10.4), titulo='Elementos del inicio')

    # ------------------------------------------------------------------ perfiles
    d.h1('4. Perfiles de los niños')
    d.p('Cada niño necesita su propio perfil. La edad y los idiomas se usan para calcular el resultado, así que conviene '
        'escribirlos con cuidado.')
    d.h2('4.1 Crear un perfil')
    _pasos(d, 'En la barra inferior pulse «Perfiles» y después «Nuevo perfil».',
           'Escriba el nombre y elija la edad, de 7 a 12 años. Si prefiere indicar la fecha de nacimiento, la edad se calcula sola.',
           'Elija «Niño» o «Niña».',
           'Indique si el español es su lengua materna y si habla otro idioma.',
           'Marque la confirmación de que es el representante legal o cuenta con su autorización. Sin ella el perfil no se guarda.',
           'Guarde. Verá el aviso «Perfil creado».')
    _app(d, 'perfil nuevo', 'Formulario de un perfil nuevo.')
    d.h2('4.2 Ver, editar o eliminar')
    d.p('En «Perfiles» cada tarjeta tiene «Ver resultados», un lápiz para editar y una papelera para eliminar. '
        '**Eliminar un perfil borra también sus resultados y no se puede deshacer.**', junto=True)
    _app(d, 'perfiles', 'Lista de perfiles.')
    d.h2('4.3 Elegir quién va a jugar')
    d.p('Toque el nombre, arriba a la izquierda del inicio, y elija al niño en «¿Quién va a jugar?». Compruebe siempre el '
        'nombre antes de empezar: el resultado se guarda en ese perfil.', junto=True)
    _app(d, 'elegir perfil', 'Selección del perfil activo.')

    # ------------------------------------------------------------------ cribado
    d.h1('5. Prueba de cribado')
    d.p('La prueba tiene 32 tareas en siete paradas y dura unos 15 minutos. No hay límite de tiempo. El orden de las '
        'paradas cambia cada vez.')
    d.h2('5.1 Consejos para el adulto')
    d.lista(['Elija un momento en que el niño esté descansado.',
             'Siéntese cerca, pero no le diga las respuestas ni le corrija: cambiaría el resultado.',
             'Si pregunta si lo hizo bien, anímelo a continuar. La pantalla reacciona igual cuando acierta y cuando falla, a propósito.',
             'Si se cansa, pueden salir y continuar después. El avance se conserva 24 horas.'])
    d.h2('5.2 Hacer la prueba')
    _pasos(d, 'Compruebe el perfil activo y pulse «¡Empezar la prueba!». Confirme con «Comenzar».',
           'Escuchen la bienvenida de Lumi y pulsen «¡Vamos!».',
           'Al comienzo de cada parada Lumi explica el juego. Pulsen «¡A jugar!», u «Oír otra vez» para repetir la explicación.',
           'El niño responde tocando la pantalla. Cada tarea admite hasta tres intentos.',
           'Si necesita ayuda, puede pulsar «Ayúdame, Lumi» o tocar a Lumi.',
           'Al terminar la última tarea, la aplicación envía las respuestas y muestra el resultado.')
    _app(d, 'cribado bienvenida', 'Bienvenida de Lumi a la prueba.')
    _app(d, 'cribado instrucciones', 'Explicación de una parada. Arriba se ve el camino de siete paradas.')
    d.h2('5.3 Las siete paradas')
    d.tabla(['Parada', 'Tareas', 'Qué hace el niño'], [
        ('Letras iguales', '5', 'Mira la letra de la lupa y toca las iguales, entre otras parecidas.'),
        ('Sonidos y letras', '5', 'Escucha un sonido y toca la letra que le corresponde.'),
        ('Memoria', '5', 'Mira una serie de letras y la repite en el mismo orden.'),
        ('Dictado', '5', 'Escucha una palabra y elige cómo se escribe.'),
        ('Frases', '4', 'Lee una frase y decide si está bien o tiene un error.'),
        ('Letra intrusa', '4', 'Encuentra la letra que sobra en una palabra.'),
        ('Letra perdida', '4', 'Elige la letra que falta en una palabra.'),
    ], anchos=(4.0, 1.8, 10.2), alin='lcl', titulo='Paradas de la prueba')
    for nombre, pie in (('cribado letras iguales', 'Letras iguales: se busca la letra de la lupa.'),
                        ('cribado sonidos', 'Sonidos y letras.'),
                        ('cribado memoria mirar', 'Memoria: el tren muestra la serie de letras.'),
                        ('cribado memoria responder', 'Memoria: el niño repite la serie con el teclado.'),
                        ('cribado dictado', 'Dictado: se elige la palabra bien escrita.'),
                        ('cribado frases', 'Frases: ¿está bien o tiene un error?'),
                        ('cribado letra intrusa', 'Letra intrusa.'),
                        ('cribado letra perdida', 'Letra perdida.')):
        _app(d, nombre, pie, ancho=11.0)
    d.h2('5.4 Salir y continuar después')
    d.p('Pulse la flecha de arriba a la izquierda y confirme con «Salir». La prueba queda en «Pruebas sin terminar», en el '
        'inicio, durante 24 horas. Pulse «Continuar» para seguir en la tarea siguiente.', junto=True)
    _app(d, 'cribado salir', 'Aviso al salir de la prueba.')
    d.p('Si no hay conexión al terminar, las respuestas quedan guardadas en el dispositivo y se envían cuando vuelve. También '
        'puede pulsar «Reintentar evaluación».')

    # ------------------------------------------------------------------ resultado
    d.h1('6. Resultado de la prueba')
    _app(d, 'resultado', 'Resultado de una prueba, con el nivel de riesgo.')
    d.tabla(['Nivel', 'Qué significa', 'Qué hacer'], [
        ('Bajo', 'El cribado no generó una alerta. No descarta la dislexia.',
         'Si las dificultades de lectura o escritura continúan, consulte con un especialista.'),
        ('Medio', 'Hay algunos indicadores compatibles con dislexia.',
         'Repita la prueba otro día y consulte con un especialista si el patrón se mantiene.'),
        ('Alto', 'Las respuestas son compatibles con riesgo de dislexia. No es un diagnóstico.',
         'Solicite una evaluación profesional y lleve el informe PDF.'),
        ('No concluyente', 'Hubo tantas respuestas incorrectas que no se puede estimar el riesgo. No significa que no haya dislexia.',
         'Repita la prueba con acompañamiento. Si las dificultades continúan, consulte.'),
    ], anchos=(2.6, 6.9, 6.5), titulo='Niveles de riesgo')
    d.tabla(['Dato', 'Cómo leerlo'], [
        ('Precisión', 'Promedio de aciertos del niño por tarea. No es la precisión del modelo.'),
        ('Probabilidad estimada', 'Estimación del modelo. Un valor de 10 % ya puede ser nivel medio: importa el nivel, no el número solo.'),
        ('Confianza', 'Indicador de cuánto se aleja el resultado del límite de alerta. No es la probabilidad de que el resultado sea correcto.'),
        ('Tiempo, toques, aciertos y fallos', 'Resumen de la prueba. En «Detalle de las 32 tareas» puede ver cada una.'),
    ], anchos=(4.4, 11.6), titulo='Datos de la pantalla de resultado')
    d.h2('6.1 Compartir el informe')
    d.p('Deslice la pantalla del resultado y pulse «Compartir informe (PDF)». Elija la aplicación con que quiere enviarlo o '
        'imprímalo. El informe lleva datos del niño: compártalo solo con quien deba verlo.', junto=True)
    _app(d, 'resultado detalle', 'Datos de la prueba y botón para compartir el informe.')
    _app(d, 'informe', 'Informe en PDF.', ancho=9.0)
    d.h2('6.2 Ver resultados anteriores')
    d.p('En «Perfiles» pulse «Ver resultados». «Resumen» muestra la evolución; «Historial», cada prueba con su nivel y un '
        'botón para volver a generar el informe; «Práctica», los juegos terminados en ese dispositivo.', junto=True)
    _app(d, 'estadisticas resumen', 'Resumen de los resultados de un perfil.')
    _app(d, 'estadisticas historial', 'Historial de pruebas de un perfil.')

    # ------------------------------------------------------------------ juegos
    d.h1('7. Juegos de práctica')
    d.p('Los juegos sirven para practicar. Cada partida tiene 10 rondas y **no produce ningún nivel de riesgo**. A diferencia '
        'de la prueba, aquí Lumi celebra los aciertos y anima después de un error.', junto=True)
    _app(d, 'juegos', 'Menú de juegos.')
    _pasos(d, 'En el inicio pulse «¡Vamos a jugar!» y elija un juego.',
           'Escuchen la explicación y pulsen «A jugar».',
           'Respondan cada ronda. Tras un error se muestra la respuesta correcta.',
           'Al terminar se ven de una a tres estrellas.')
    d.tabla(['Juego', 'Qué hace el niño'], [
        ('Discriminación Visual', 'Toca todas las letras iguales al modelo.'),
        ('Sonido-Letra', 'Escucha un sonido y elige la letra. Puede repetirlo.'),
        ('Memoria Secuencial', 'Observa una serie y la repite en orden.'),
        ('Dictado Auditivo', 'Escucha una palabra y la escribe con el teclado de la pantalla.'),
        ('Errores Ortográficos', 'Toca las palabras mal escritas de una frase. Algunas frases no tienen errores.'),
    ], anchos=(4.6, 11.4), titulo='Los cinco juegos')
    for nombre, pie in (('juego instrucciones', 'Explicación de un juego.'),
                        ('juego visual', 'Discriminación Visual.'),
                        ('juego sonido', 'Sonido-Letra, con la respuesta correcta tras un error.'),
                        ('juego memoria', 'Memoria Secuencial.'),
                        ('juego dictado', 'Dictado Auditivo.'),
                        ('juego ortografia', 'Errores Ortográficos.')):
        _app(d, nombre, pie, ancho=11.0)
    d.p('Si sale a mitad de una partida, aparece en «Juegos sin terminar». La ronda que quedó a medias se repite.')

    # ------------------------------------------------------------------ docente
    d.h1('8. Perfil docente')
    d.p('«Perfil docente» aparece en la barra inferior si marcó «Soy profesor/a». Desde ahí se llega al seguimiento de '
        'estudiantes y a la gestión de perfiles. Obtenga la autorización del representante antes de registrar a un niño.', junto=True)
    _app(d, 'docente', 'Perfil docente.')
    d.h2('8.1 Aulas')
    _pasos(d, 'Abra «Seguimiento de estudiantes» y pulse «Nueva aula». Escriba el nombre.',
           'Elija el aula en el selector y pulse «Crear perfil en aula» para añadir estudiantes.',
           'Para mover a un estudiante, abra «Más opciones» en su tarjeta (tres puntos) y cambie su aula.')
    _app(d, 'seguimiento', 'Seguimiento de un aula. Cada tarjeta indica la actividad, el estado y el avance.')
    d.tabla(['Estado', 'Qué significa', 'Qué puede hacer'], [
        ('Sin actividad', 'No tiene nada asignado.', 'Asignar actividad.'),
        ('Por iniciar', 'Tiene una actividad que aún no abre.', 'Iniciar actividad para generar el código.'),
        ('En curso', 'Envió avance hace menos de dos minutos.', 'Esperar. Un código nuevo cierra la sesión abierta.'),
        ('En pausa', 'Se quedó a medias.', 'Retomar actividad: sigue donde quedó.'),
        ('Pendiente de resultado', 'Entregó la prueba y falta calcular el resultado.', 'Consultar resultado.'),
        ('Finalizada', 'Entregó la actividad.', 'Ver el historial o asignar otra.'),
    ], anchos=(3.6, 6.4, 6.0), titulo='Estados de una actividad')
    d.h2('8.2 Asignar una actividad y generar el código')
    _pasos(d, 'En la tarjeta del estudiante pulse «Asignar actividad» y elija la prueba o un juego.',
           'Pulse «Iniciar actividad» o «Retomar actividad». Aparece un código de cuatro números.',
           'Si el estudiante usará otro dispositivo, díctele el código. Vale 10 minutos y sirve una sola vez.',
           'Si usará el suyo, pulse «Usar este dispositivo»: su sesión se cierra y el estudiante solo ve su actividad.')
    _app(d, 'asignar', 'Elección de la actividad.')
    _app(d, 'codigo', 'Código del estudiante.')
    d.p('Si el código venció, genere otro. Para quitar una actividad sin entregar, use «Cancelar actividad» en «Más '
        'opciones»; se pierde su avance.')
    d.h2('8.3 Historial del estudiante')
    d.p('«Historial» muestra las actividades entregadas y, en las pruebas, el nivel orientativo y la recomendación.', junto=True)
    _app(d, 'historial', 'Historial de un estudiante.')

    # ------------------------------------------------------------------ estudiante
    d.h1('9. Entrada del estudiante')
    d.p('El estudiante no necesita cuenta. Solo ve la actividad que le asignaron.')
    _pasos(d, 'En la pantalla de acceso pulse «Soy estudiante».', 'Escriba los cuatro números y pulse «Entrar».',
           'Pulse «Empezar actividad» o «Continuar actividad».',
           'Al completar todo pulse «Entregar actividad» y devuelva el dispositivo al adulto.')
    _app(d, 'estudiante', 'Entrada con el código.')
    _app(d, 'estudiante actividad', 'Actividad asignada, lista para continuar en la ronda 7.')
    d.p('El estudiante no ve el nivel de riesgo. El adulto lo consulta en el historial.')

    # ------------------------------------------------------------------ ajustes
    d.h1('10. Configuración')
    _app(d, 'configuracion', 'Configuración.')
    d.tabla(['Opción', 'Para qué sirve'], [
        ('Buscar actualizaciones', 'Comprueba si hay una versión más reciente.'),
        ('Tema de la app', 'Claro u oscuro.'),
        ('Volumen de los sonidos', 'Regula los toques y los premios. La voz de las instrucciones usa el volumen del dispositivo.'),
        ('Mi perfil', 'Permite corregir su nombre y su edad, y eliminar la cuenta.'),
        ('Acerca de DyslexiaApp', 'Versión, aviso importante y privacidad.'),
    ], anchos=(4.6, 11.4), titulo='Opciones de configuración')
    d.p('**Eliminar la cuenta borra sus perfiles, resultados y aulas, y no se puede deshacer.** Desinstalar la aplicación no '
        'elimina los datos del servidor.')
    _app(d, 'tema oscuro', 'Inicio con el tema oscuro.')

    # ------------------------------------------------------------------ panel docente
    d.h1('11. Panel web para docentes y familias')
    d.p('El panel web está en `https://dyslexiapp.online`. Con la misma cuenta de la aplicación puede seguir a sus '
        'estudiantes desde un computador. La prueba y los juegos se hacen siempre en la aplicación.')
    _pasos(d, 'Abra `https://dyslexiapp.online` y pulse «Acceso para docentes y familias».',
           'Escriba el usuario y la contraseña de la aplicación.')
    _panel(d, 'acceso adultos', 'Acceso al panel para docentes y familias.')
    d.h2('11.1 Seguimiento de estudiantes')
    d.p('La tabla se actualiza sola cada 15 segundos. Los filtros «Aula» y «Estado» acotan la lista. Los estados son los '
        'mismos de la sección 8.', junto=True)
    _panel(d, 'seguimiento docente', 'Seguimiento de los estudiantes de una cuenta docente.')
    d.tabla(['Botón', 'Para qué sirve'], [
        ('Nuevo perfil', 'Registra a un niño, con la confirmación de que tiene autorización.'),
        ('Nueva aula', 'Crea un aula. Si no aparece, pulse «Activar modo docente».'),
        ('Asignar', 'Elige la prueba o un juego para el estudiante.'),
        ('Iniciar o Retomar', 'Genera el código de cuatro números.'),
        ('Cancelar', 'Quita la actividad sin entregar y borra su avance.'),
        ('Consultar resultado', 'Repite el cálculo de una prueba entregada que quedó pendiente.'),
        ('Historial', 'Muestra las actividades entregadas y su resultado orientativo.'),
        ('Cambiar aula', 'Mueve al estudiante a otra aula o lo deja sin aula.'),
    ], anchos=(4.2, 11.8), titulo='Acciones del panel de seguimiento')
    _panel(d, 'perfil nuevo', 'Registro de un perfil desde el panel.', ancho=ANCHO_DIALOGO)
    _panel(d, 'asignar', 'Asignación de una actividad.', ancho=ANCHO_DIALOGO)
    _panel(d, 'codigo', 'Código para el estudiante, con su hora de vencimiento.', ancho=ANCHO_DIALOGO)
    _panel(d, 'historial docente', 'Actividades entregadas de un estudiante.', ancho=ANCHO_DIALOGO)

    # ------------------------------------------------------------------ panel administrador
    d.h1('12. Panel web de administración')
    d.p('Esta parte es solo para quien administra el sistema. Muestra datos de todas las cuentas: úsela con reserva y cierre '
        'la sesión al terminar. La sesión también termina al cerrar la pestaña.', junto=True)
    _panel(d, 'acceso administrador', 'Acceso del administrador.')
    d.h2('12.1 Resumen')
    d.p('Presenta el número de tutores y de evaluaciones, la proporción con alerta, los niveles de riesgo y las evaluaciones '
        'recientes. «Actualizar» vuelve a consultar los datos.', junto=True)
    _panel(d, 'resumen', 'Resumen general.')
    d.h2('12.2 Usuarios y perfiles')
    d.p('Lista a los tutores con los perfiles de sus niños. Busque por nombre o identificador, filtre por tutores con o sin '
        'perfil y pulse el icono del ojo para ver las evaluaciones de un niño.', junto=True)
    _panel(d, 'usuarios', 'Usuarios y perfiles.')
    _panel(d, 'historial', 'Evaluaciones de un perfil.', ancho=ANCHO_DIALOGO)
    d.h2('12.3 Resultados')
    d.p('Reúne las evaluaciones. Puede buscar, filtrar por resultado o por nivel de riesgo y ordenar la tabla por sus '
        'columnas. El icono del ojo abre el detalle.', junto=True)
    _panel(d, 'resultados', 'Resultados de cribado.')
    _panel(d, 'detalle', 'Detalle de una evaluación.', ancho=ANCHO_DIALOGO)
    d.p('«Con alerta» significa que la probabilidad alcanzó el límite del modelo. El nivel medio puede incluir pruebas con '
        'alerta y sin ella.')
    d.h2('12.4 Seguimiento')
    d.p('Muestra el avance de las actividades asignadas en todas las cuentas. Es solo de consulta: asignar y generar códigos '
        'corresponde a cada docente.', junto=True)
    _panel(d, 'seguimiento administrador', 'Seguimiento de todas las cuentas.')
    d.h2('12.5 Versiones Android')
    _pasos(d, 'Pulse «Choose File» (o el nombre equivalente en su navegador) y elija el APK firmado. El máximo es 150 MiB y la '
              'compilación debe ser superior a la publicada.',
           'Escriba las novedades de la versión.',
           'Pulse «Subir y verificar» y no cierre la página. El servicio comprueba el paquete, la firma y la versión.',
           'La versión queda como «Borrador». Pulse «Publicar» y después «Confirmar publicación».')
    _panel(d, 'versiones', 'Versiones de la aplicación.')
    d.p('Al publicar, los dispositivos con una versión anterior reciben el aviso de actualización.')
    d.h2('12.6 Uso desde un teléfono')
    d.p('En pantallas pequeñas el menú se abre con el botón de tres líneas, arriba a la izquierda.', junto=True)
    _panel(d, 'telefono', 'Panel en un teléfono.', ancho=6.0)

    # ------------------------------------------------------------------ problemas
    d.h1('13. Problemas frecuentes')
    d.tabla(['Qué ocurre', 'Qué hacer'], [
        ('«Usuario o contraseña incorrectos.»', 'Use el nombre de usuario y no el correo. Si no lo recuerda, recupere la contraseña.'),
        ('No llega el código de recuperación', 'Revise el correo no deseado y que sea el correo registrado. Espere unos minutos y pida otro.'),
        ('«Demasiados intentos. Espera un minuto.»', 'Espere y vuelva a intentarlo.'),
        ('La aplicación tarda en responder la primera vez', 'El servicio puede tardar cerca de un minuto en arrancar. No cierre la aplicación.'),
        ('No se oye a Lumi', 'Suba el volumen multimedia del dispositivo y toque a Lumi para repetir.'),
        ('No suenan los toques ni los premios', 'Revise «Volumen de los sonidos» en «Configuración».'),
        ('No deja iniciar la prueba', 'Compruebe que hay un perfil elegido, que tiene de 7 a 12 años y que el inicio indica «Disponible».'),
        ('La prueba terminó sin conexión', 'No la repita. Recupere la conexión y pulse «Reintentar evaluación».'),
        ('Una prueba sin terminar desapareció', 'El avance se conserva 24 horas. Después hay que empezar de nuevo.'),
        ('«El código no está disponible.»', 'El código venció o ya se usó. Pida otro al docente.'),
        ('Android no permite instalar la actualización', 'Pulse «Abrir ajustes», autorice a DyslexiaApp y vuelva a intentarlo.'),
        ('El panel pide entrar otra vez', 'La sesión venció o se cerró la pestaña. Inicie sesión de nuevo.'),
    ], anchos=(6.0, 10.0), titulo='Problemas y soluciones')

    d.h1('14. Privacidad')
    d.lista(['Registre solo a niños para los que tenga autorización.',
             'No escriba diagnósticos ni documentos de identidad en las notas del perfil.',
             'No comparta su contraseña y cierre la sesión en dispositivos compartidos.',
             'La aplicación no usa el micrófono ni graba al niño.',
             'Los perfiles y los resultados se guardan en el dispositivo y en el servicio. Puede eliminarlos desde «Perfiles» o '
             'eliminando la cuenta.',
             'No use el resultado para calificar ni etiquetar a un niño.'])
    d.guardar(documento('MAN-01'))
