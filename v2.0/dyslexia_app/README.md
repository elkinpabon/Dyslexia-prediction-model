# DyslexiaApp - aplicación de alerta temprana

Aplicación Flutter de uso horizontal para tablet y celular. Ejecuta un cribado
de 32 tareas y solicita al backend una alerta orientativa de riesgo de dislexia.

La alerta **no diagnostica ni descarta dislexia**. Su objetivo es indicar cuándo
resulta recomendable que un especialista realice las evaluaciones
psicopedagógicas, neuropsicológicas o clínicas correspondientes.

La tarjeta de resultado muestra una sola conclusión: riesgo bajo, medio o alto, o
“resultado no concluyente” cuando hay demasiados fallos o un patrón de
respuestas demasiado atípico para estimarlo. En el cribado la pantalla de
resultados muestra primero esa conclusión y no felicita: solo confirma que la
prueba terminó.

## Funcionalidades

- Cribado de 32 tareas agrupadas en 7 fases. Las fases, las tareas de cada fase
  y las opciones salen en orden aleatorio; al modelo se envían siempre en el
  orden del banco de tareas.
- Hasta tres intentos por tarea: termina al acertar y todos los intentos cuentan.
- Progreso guardado tras cada tarea y reanudación durante 24 horas.
- Cola local si la evaluación final no puede enviarse al backend.
- Resultado con probabilidad, nivel de riesgo y recomendación.
- Informe PDF compartible para apoyar la consulta profesional.
- Cinco juegos de práctica con instrucciones escritas y habladas, que esperan
  a que se pulse **A jugar** antes de comenzar.
- Cribado y juegos completos en pantalla también en un celular horizontal: la
  consigna va a un lado y las respuestas al otro, las cuadrículas se reparten
  en más columnas y nada exige deslizar para responder.
- Historial y estadísticas locales por niño.
- Cuentas, perfiles y consentimiento almacenados en el dispositivo.
- Cribado guiado por Lumi: explica cada una de las siete paradas, dice qué hacer
  en cada tarea y se la puede tocar para que lo repita.
- Voz de Lumi siempre en español. Sus frases van grabadas en la app
  (`assets/voice`) y suenan sin conexión; el dictado llega del backend. Consulta [la guía de voz](../web/backend/SPEECH.md).
- Feedback neutro en el cribado: misma animación al acertar y al fallar.
- La app no solicita micrófono ni graba al niño.

## Arquitectura

La estructura es feature-first con modelos y servicios compartidos; no es una
implementación estricta de Clean Architecture.

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── constants/             # API y constantes de juego
│   ├── router/                # Rutas nombradas
│   └── theme/                 # Design system y motion
├── data/
│   ├── models/                # Perfiles, rondas, progreso y pendientes
│   └── services/
│       ├── api_service.dart
│       ├── screening_evaluation_service.dart
│       ├── audio/             # TTS
│       ├── db/                # SQLite y SharedPreferences
│       └── report/            # PDF
├── features/
│   ├── auth/
│   ├── home/
│   ├── profile/
│   ├── screening/
│   ├── activities/
│   ├── games/
│   ├── results/
│   ├── statistics/
│   └── settings/
└── shared/widgets/            # Componentes visuales reutilizables
```

```mermaid
flowchart LR
    UI[Features y UI]
    Services[Servicios compartidos]
    Prefs[(SharedPreferences<br/>sesión · niño · progreso)]
    SQLite[(SQLite v6<br/>cuentas · niños<br/>resultados · pendientes)]
    API[ApiService]
    Flask[Backend Flask]

    UI --> Services
    Services --> Prefs
    Services --> SQLite
    Services --> API
    API -->|HTTPS + X-Api-Key| Flask
```

`main.dart` inicializa Flutter, fuerza orientación landscape y modo inmersivo,
e inicializa almacenamiento, TTS y SQLite de forma tolerante a fallos. `app.dart`
registra los servicios con Provider y restaura la sesión local.

## Flujo del cribado

```mermaid
stateDiagram-v2
    [*] --> Home
    Home --> Bloqueado: sin niño o backend no disponible
    Home --> Bienvenida: niño seleccionado + health correcto
    Bienvenida --> BuscarProgreso
    BuscarProgreso --> Test: nuevo o reanudado
    Test --> GuardarProgreso: tarea completada
    GuardarProgreso --> Test: quedan tareas
    GuardarProgreso --> GuardarPendiente: tarea 32
    GuardarPendiente --> API
    API --> GuardarResultadoLocal: respuesta correcta
    GuardarResultadoLocal --> EliminarPendiente
    EliminarPendiente --> MostrarAlerta
    API --> PendienteConservado: error de red o servidor
    PendienteConservado --> ReintentoManual
    PendienteConservado --> Home
    Home --> RecuperarPendientes: health correcto
    RecuperarPendientes --> API
```

Las fases reales son:

| Fase | Tareas |
|---|---:|
| Discriminación visual | 5 |
| Procesamiento auditivo | 5 |
| Memoria secuencial | 5 |
| Dictado | 5 |
| Velocidad y gramática | 4 |
| Letra intrusa | 4 |
| Completar palabra | 4 |
| **Total** | **32** |

Cada tarea produce un `RoundData`. El controlador guarda el progreso después de
cada ronda. Al terminar, conserva primero un `PendingScreening`; si la API
responde, guarda el `ActivityResult`, elimina el pendiente y presenta la alerta.

## Funcionamiento sin conexión

El comportamiento offline es parcial y deliberadamente conservador:

- Home requiere un health correcto para iniciar un nuevo cribado.
- Si la conexión falla al enviar una prueba ya terminada, la evaluación queda
  en SQLite como pendiente.
- Los pendientes se recuperan al volver a Home con conexión confirmada o al
  solicitar un reintento; no existe un listener continuo de reconexión.
- El progreso de una prueba en curso vive en `SharedPreferences` y caduca a las
  24 horas.

Por tanto, “offline” significa conservación y reintento de una evaluación
terminada, no inicio completamente desconectado.

## Persistencia local

| Almacenamiento | Datos |
|---|---|
| `SharedPreferences` | Perfil de sesión, niño seleccionado y progreso |
| SQLite `v7` | Caché de usuarios, niños, resultados, cribados y pendientes |
| Almacenamiento seguro | Tokens de acceso y renovación |

La autenticación del tutor está centralizada en Flask/TiDB. Flutter guarda los
tokens en almacenamiento seguro y mantiene SQLite como caché. Registro y login
requieren conexión. Consulta [la guía de autenticación](../web/backend/AUTHENTICATION.md).

### Actualizar la app conservando las cuentas

Compilar de nuevo no debe cambiar las contraseñas ni borrar las cuentas. Instala
la actualización **sobre la app existente**, en el mismo dispositivo/emulador y
con el mismo identificador y firma Android. En desarrollo, detén la ejecución y
usa de nuevo `flutter run`; no hace falta desinstalar ni borrar datos.

- La base `dyslexia_app.db` conserva su nombre y esquema; las versiones antiguas
  se migran sin eliminar cuentas. Un fallo al abrirla ya no provoca su borrado.
- Los formatos antiguos de contraseña se verifican y migran al acceder; la
  contraseña escrita no se recorta ni se cambia de mayúsculas.
- Registro, acceso y recuperación reconocen el usuario sin espacios exteriores
  y permiten variaciones de mayúsculas cuando no hay cuentas antiguas ambiguas.
- Cuenta ausente, contraseña no coincidente y fallo de almacenamiento muestran
  mensajes distintos.

Una vez migrada o registrada la cuenta central, puedes iniciar sesión desde otra
instalación para recuperar perfiles y nuevos cribados remotos. No desinstales
antes del primer ingreso si tienes una cuenta antigua: su contraseña local debe
verificarse para trasladar esos datos. Las prácticas y el historial local anterior
siguen conservándose en ese dispositivo.

Crear, editar y eliminar perfiles usa la API autenticada y actualiza la caché.
Eliminar una cuenta o un niño elimina también sus registros del servidor.
La recuperación remota exige un código recibido por correo; requiere SMTP.

Los tiempos de reacción se guardan localmente, pero no se envían ni se
persisten actualmente en el backend.

## Juegos de práctica

Los juegos tienen 10 rondas, se guardan con tipo `practice` y nunca llaman al
modelo:

1. Discriminación visual.
2. Correspondencia sonido-letra.
3. Memoria secuencial.
4. Dictado auditivo.
5. Detección de errores ortográficos.

En el Dictado el niño no usa el teclado del sistema (sugiere y corrige la
palabra): escribe tocando un mosaico de entre 8 y 12 letras minúsculas, que son
las de la palabra dictada y las que se suelen confundir con ellas (b/d/p/q,
m/n, c/s/z, b/v…). La tabla de confusiones está en
`lib/features/activities/dictation/logic/dictation_keyboard.dart` y es un
criterio de diseño del juego, no una tabla clínica.

Su progreso no debe interpretarse como alerta ni evaluación de dislexia.

### Interfaz para niños

Las piezas infantiles son propias del proyecto y no usan imágenes ni audio de
terceros:

- **Lumi, la mascota** (`lib/shared/widgets/kids/kids_mascot.dart`): dibujada en
  código con tres ánimos. Saluda en el menú de juegos, explica cada juego en un
  globo, recibe al niño en el cribado y en «Soy estudiante» y celebra al
  terminar un juego.
- **Fondo, estrellas y confeti** (`kids_backdrop.dart`, `star_rating.dart`,
  `confetti_burst.dart`): el fondo de nubes solo va en menús y premios, nunca
  detrás de una tarea. Al terminar un juego el niño recibe de una a tres
  estrellas (terminar siempre da una) en lugar de un porcentaje.
- **Sonidos** (`lib/data/services/audio/sound_effects.dart`): toque, acierto,
  fallo y premio. Los archivos de `assets/sounds/` se sintetizan con
  `python tool/generar_sonidos.py`. No interrumpen la voz de las
  instrucciones. En **Configuración → Volumen de los sonidos** se suben, bajan
  o silencian del todo (`sound_settings.dart`); la elección se guarda en el
  dispositivo. Ese control no afecta a la voz, que hace falta para jugar y
  sigue el volumen del dispositivo.

En los juegos, acertar muestra una estrella y «¡Muy bien!»; fallar muestra
«¡Casi!» en naranja con un sonido suave. **En el cribado nada de esto cambia la
tarea**: acertar y fallar muestran el mismo aviso neutro y solo suena el toque,
que es idéntico para cualquier respuesta; no hay estrellas, confeti ni
felicitación por el resultado.

## Configuración y ejecución

El lockfile actual requiere Flutter 3.35 o posterior y Dart 3.9.2 o posterior.

```powershell
flutter pub get
flutter run --dart-define=API_URL=http://<IP-LAN>:8080/api --dart-define=API_KEY=dyslexia-dev-key
```

`API_URL` debe incluir `/api`. En un dispositivo físico use la IP LAN del
backend, no `localhost`. Si se omiten los Dart defines, se usan los valores de
desarrollo de `lib/core/constants/app_constants.dart`.

La API key queda incorporada en el APK y no debe considerarse un secreto fuerte.
El tráfico de producción debe utilizar HTTPS.

## Compilación Android

1. Genere un keystore.
2. Cree `android/key.properties` a partir de
   `android/key.properties.example`.
3. Compile:

```powershell
flutter build apk --release --dart-define=API_URL=https://backend.example.com/api --dart-define=API_KEY=<api-key>
```

Si `key.properties` no existe, el build release utiliza firma debug. Esa salida
solo sirve para desarrollo y no debe distribuirse como versión oficial.

## Pruebas

```powershell
flutter test
flutter analyze
```

Las pruebas cubren hashing, contrato de fases, flujo completo de 32 tareas,
reintentos, reanudación y widgets. `local_auth_persistence_test.dart` usa SQLite
real para verificar registro, cierre y reapertura, migración de versiones y
contraseñas antiguas, recuperación y conservación de una base que no puede abrirse.
En Windows utiliza la biblioteca SQLite del sistema; las dependencias FFI son
exclusivas de desarrollo.

`screening_layout_test.dart` y `games_layout_test.dart` abren las 32 tareas del
cribado y los cinco juegos en tres tamaños (640×360, 891×411 y 1280×800) y
fallan si alguna opción queda fuera de la pantalla, mide menos de 44 dp o hay
que deslizar para verla. `games_layout_test.dart` comprueba además que en el
Dictado se escribe tocando el mosaico de letras, sin campo de texto ni teclado
del sistema. `child_experience_test.dart` verifica que el mosaico trae todas
las letras de cada palabra más letras que se confunden con ellas (nunca el
abecedario completo) y que el cribado habla de «tareas» y los juegos de
«rondas». `kids_ui_test.dart` comprueba la mascota, las estrellas y los
sonidos: que acertar y fallar suenan distinto en los juegos, que en el cribado
no hay sonido ni texto de acierto o fallo, que un fallo del audio no bloquea
el toque y que el selector de volumen sube, baja, silencia y se conserva al
reabrir la app. No sustituyen la prueba en un dispositivo físico.

`resume_flows_test.dart` comprueba que cada juego se retoma en la ronda
siguiente a la última guardada, tanto desde «Pruebas sin terminar» y «Juegos sin terminar» como cuando
la actividad fue asignada y el estudiante entra con un código nuevo, y que la
prueba de cribado asignada sigue en la tarea pendiente.
`learning_dashboard_test.dart` abre «Seguimiento de estudiantes» en los mismos
tres tamaños: cada estado ofrece su acción (iniciar, retomar, consultar o
asignar), el código para retomar se ve completo sin deslizar y, si hubo avance
hace menos de dos minutos, se avisa antes de cerrar la otra sesión.

## Alcance y limitaciones

- El test produce una alerta orientativa, no un diagnóstico. Un nivel Medio
  recomienda repetir y consultar si el resultado persiste; un nivel Alto
  recomienda evaluación profesional.
- El modelo fue entrenado con Dytective; falta validar prospectivamente las
  actividades móviles frente a evaluaciones profesionales independientes.
- La aplicación está dirigida a niños de 7 a 12 años: no se guardan perfiles ni
  se inicia el cribado con otras edades. Un perfil anterior fuera de ese rango
  conserva su historial y sus juegos. El modelo se entrenó con 7–17 años.
- Deben completarse las 32 tareas para el flujo normal de la aplicación.
- La eliminación remota y la sincronización completa no están implementadas.
- La recuperación por correo requiere configurar un servidor SMTP propio.
- Los perfiles y resultados enviados pueden persistir también en el backend;
  los avisos de privacidad deben reflejar ambos almacenamientos.
