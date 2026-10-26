# DyslexiaApp - aplicación de alerta temprana

Aplicación Flutter orientada a tablet y uso horizontal. Ejecuta un cribado de
32 tareas y solicita al backend una alerta orientativa de riesgo de dislexia.

La alerta **no diagnostica ni descarta dislexia**. Su objetivo es indicar cuándo
resulta recomendable que un especialista realice las evaluaciones
psicopedagógicas, neuropsicológicas o clínicas correspondientes.

La UI actual aún utiliza “SIN RIESGO” y “PROBABILIDAD DE DISLEXIA” en la tarjeta
de resultado. Son etiquetas históricas del prototipo y no deben interpretarse
como descarte o confirmación clínica; su revisión terminológica está pendiente.

## Funcionalidades

- Cribado de 32 tareas agrupadas en 7 fases.
- Progreso guardado tras cada tarea y reanudación durante 24 horas.
- Cola local si la evaluación final no puede enviarse al backend.
- Resultado con probabilidad, nivel de riesgo y recomendación.
- Informe PDF compartible para apoyar la consulta profesional.
- Cinco juegos de práctica con instrucciones escritas y habladas, que esperan
  a que se pulse **A jugar** antes de comenzar.
- Historial y estadísticas locales por niño.
- Cuentas, perfiles y consentimiento almacenados en el dispositivo.
- Voz Katherine en español desde el backend (ElevenLabs), con audio WAV y
  reproducción completa. Requiere conexión y una credencial propia en el servidor;
  consulta [la guía de voz](../web/backend/SPEECH.md).
- Feedback neutro en el cribado, sin símbolos de acierto o fallo.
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
| SQLite `v6` | Usuarios, niños, resultados de práctica, cribados y pendientes |

La autenticación del tutor es local. Las contraseñas usan
PBKDF2-HMAC-SHA256, salt aleatorio de 16 bytes y 10.000 iteraciones, con
migración de formatos heredados. La recuperación comprueba el email almacenado
localmente; no envía correo ni autentica contra Flask.

La app intenta registrar al tutor en el backend como operación best effort, y
el niño puede crearse remotamente al enviar su primera evaluación. Las bases
local y remota no están sincronizadas de forma bidireccional. Eliminar una
cuenta o un niño localmente elimina sus datos del dispositivo, pero no ejecuta
automáticamente un DELETE en el backend.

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

Su progreso no debe interpretarse como alerta ni evaluación de dislexia.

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

Actualmente existen 27 pruebas para hashing, contrato de fases, flujo completo
de 32 tareas, reintentos, reanudación y widgets. El análisis estático no reporta
incidencias.

## Alcance y limitaciones

- El test produce una alerta orientativa, no un diagnóstico. Un nivel Medio
  recomienda repetir y consultar si el resultado persiste; un nivel Alto
  recomienda evaluación profesional.
- El modelo fue entrenado con Dytective; falta validar prospectivamente las
  actividades móviles frente a evaluaciones profesionales independientes.
- El rango entrenado es 7–17 años. La API acepta 3–25 y advierte la
  extrapolación fuera de 7–17; la app todavía permite crear perfiles fuera de
  esos intervalos y una edad fuera de 3–25 será rechazada al evaluar.
- Deben completarse las 32 tareas para el flujo normal de la aplicación.
- La eliminación remota y la sincronización completa no están implementadas.
- La recuperación de contraseña es local y no constituye verificación por
  correo.
- Los perfiles y resultados enviados pueden persistir también en el backend;
  los avisos de privacidad deben reflejar ambos almacenamientos.
