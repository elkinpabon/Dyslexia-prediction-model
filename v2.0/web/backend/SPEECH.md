# La voz de Lumi

Flutter reproduce sus frases grabadas, pide el dictado al backend y espera el
final de cada audio.
Se leen instrucciones, ayudas, dictados y secuencias; no se usa el micrófono.

## Configuración después de clonar

1. Copia `v2.0/.env.example` como `v2.0/.env.local`.
2. Configura **tu propia** `ELEVENLABS_API_KEY`, con saldo y acceso a la voz.
3. Instala `web/backend/requirements.txt` y ejecuta `python run.py` desde esa
   carpeta. También puedes usar `iniciar_servicios.bat` desde la raíz.
4. Desde `dyslexia_app`, ejecuta `flutter pub get` y `flutter run`.

La clave no forma parte del APK ni del panel; el SDK Python la lee del entorno.
El backend carga `.env.local` por una ruta relativa al proyecto, no al usuario.
Ese archivo está excluido de Git. Sin credencial de voz, el panel y el modelo
ML funcionan, las frases grabadas siguen sonando y las instrucciones de los
juegos están también por escrito.

| Variable | Valor predeterminado |
|---|---|
| `ELEVENLABS_VOICE_ID` | `JYyJjNPfmNJdaby8LdZs` |
| `ELEVENLABS_VOICE_NAME` | `Marlene` |
| `ELEVENLABS_MODEL_ID` | `eleven_v4` |

## Siempre en español

Una letra suelta no indica ningún idioma y el proveedor la leía en inglés. Por
eso `app/services/speech_text.py` envía su nombre («b» → «be», «w» → «doble ve»)
y la petición fija `language_code='es'`. Las instrucciones llevan un tono alegre;
las letras y palabras de dictado, uno claro y neutro. `eleven_v4` no admite
velocidad: por debajo de 0.8 se pide una lectura lenta.

## Audios grabados

- **Frases**: todo lo que Lumi dice en el cribado y en los juegos va dentro de la
  app, en `dyslexia_app/assets/voice`. Suena al instante y sin conexión.
- **Dictado**: las letras y las palabras están en `app/voice_library`. El servidor
  las entrega sin llamar al proveedor (`X-Speech-Cache: library`). Si
  `ELEVENLABS_VOICE_ID` no coincide con la voz de `index.json`, no las usa, para
  no mezclar dos voces.

Para cambiar de voz o de textos, desde `v2.0`:

1. Ajusta la voz en `web/backend/app/config.py` y su estilo en
   `app/services/speech_text.py`.
2. En `dyslexia_app`, con `LUMI_PHRASES_OUT` apuntando a un archivo, ejecuta
   `flutter test test/lumi_voice_test.dart`: escribe la lista de textos.
3. `python web/backend/scripts/generar_voces.py frases.json muestra.wav`, donde
   `muestra.wav` es la muestra aprobada de la voz, solo su parte animada. Repite cada toma que no se
   entiende o cuyo tono se aleja de la muestra, y lista las que conviene
   escuchar. Las letras se graban dentro de una frase y se recortan: sueltas, el
   modelo podía leer «ge» como una risa.
4. Publica el servidor y un APK nuevo: las frases viajan en la app.

La prueba `lumi_voice_test.dart` falla si queda algún texto sin grabar o si la
app y el servidor tienen voces distintas.

## Reproducción y cortes

- Para las frases no grabadas, el proveedor entrega PCM de 24 kHz, convertido a WAV sin compresión.
- El servidor conserva margen de pico y suaviza los primeros/últimos 10 ms;
  no amplifica grabaciones silenciosas ni necesita FFmpeg.
- El reproductor usa archivos locales privados y operaciones nativas serializadas;
  no transfiere de nuevo un WAV completo por el canal de plataforma en cada toque.
- Las pulsaciones repetidas sobre la misma lectura activa comparten la operación
  en curso; no cancelan ni reinician la frase.
- Las actividades esperan a que termine cada locución antes de hablar el
  siguiente estímulo o pasar a otra ronda; no estiman su duración con timers.
- Repetir o salir de una actividad cancela peticiones pendientes.
- El backend conserva hasta 128 audios o 16 MiB en memoria y una caché atómica de
  hasta 256 archivos o 128 MiB, con validez de siete días, en
  `web/backend/.runtime/speech-cache`. `SPEECH_CACHE_DIR` permite cambiarla.
  Reiniciar ya no obliga a generar de nuevo los audios guardados en disco.
- Solo una petición por frase llega al proveedor cuando hay solicitudes iguales
  simultáneas. Las frases distintas pueden generarse con concurrencia acotada,
  sin retener el bloqueo global de caché durante la llamada a ElevenLabs.
- El móvil reutiliza hasta 64 audios o 16 MiB durante cinco minutos por cuenta.
  Los archivos temporales nativos se limitan a 128 archivos o 64 MiB.
- Se precarga la primera instrucción durante la preparación del cribado, y cada
  introducción al comenzar su transición. Generar una frase nueva consume créditos.
- Las cancelaciones pertenecen a su modal: cerrar uno antiguo no detiene una
  locución de la pantalla siguiente. Cancelar no espera una descarga lenta.
- Los WAV se verifican antes de guardarlos; audio incompleto no se reproduce.

`python run.py` usa Waitress. No usar `app.run()` para este flujo local: el
servidor de desarrollo truncaba respuestas grandes recibidas por Dart en el
emulador Android sobre Windows.

## API

`POST /api/speech/synthesize`, con `X-Api-Key`:

```json
{"text": "Escucha con atención.", "speed": 0.9}
```

Respuesta: bytes `audio/mpeg` (frase grabada) o `audio/wav`, con `X-Speech-Voice`.
`X-Speech-Cache` indica `library`, `generated`, `memory`, `disk` o `shared`;
`Server-Timing` informa los milisegundos del servicio de síntesis sin registrar
el texto ni las credenciales. La autenticación móvil resuelve sesión, cuenta y
tutor con una única consulta a TiDB.
Texto: 1–2000 caracteres; velocidad: 0.7–1.2. Petición inválida: 400;
plan incompatible: 402 (`VOICE_PLAN_REQUIRED`); cuota o límite: 429;
otros fallos: 503. La app presenta el motivo en pantalla.

`GET /api/speech/status`, con `X-Api-Key`, comprueba la configuración local
sin generar audio ni afirmar que el proveedor conceda acceso a la voz.

## Pruebas

Pruebas normales sin consumo del proveedor:

```powershell
python -m pytest web/backend/tests -q
```

Desde `dyslexia_app`:

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

Prueba nativa optativa, con credencial propia y posible consumo de créditos:

```powershell
flutter test integration_test/eva_voice_test.dart -d emulator-5554
```

El nombre del archivo se conserva por compatibilidad; prueba la voz configurada
actualmente y verifica una frase corta, una instrucción completa y su repetición.
El runner sustituye temporalmente la pantalla principal: al terminar, ejecuta
`flutter run` para volver a la app normal. No elimina perfiles ni bases locales.
