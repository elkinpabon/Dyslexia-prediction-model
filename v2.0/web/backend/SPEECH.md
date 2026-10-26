# Lectura de instrucciones con Katherine

Flutter solicita el audio al backend y espera el final de la reproducción.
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
ML funcionan, y las instrucciones de los juegos siguen disponibles por escrito.

| Variable | Valor predeterminado |
|---|---|
| `ELEVENLABS_VOICE_ID` | `tSnfesUMPgbLTdwP0t2V` |
| `ELEVENLABS_VOICE_NAME` | `Katherine` |
| `ELEVENLABS_MODEL_ID` | `eleven_multilingual_v2` |

Katherine es una voz femenina de español latinoamericano. El modelo Multilingual
v2 prioriza una lectura estable; la velocidad normal es 0.9 y la expresividad
es moderada. Los dictados admiten una velocidad menor.

## Reproducción y cortes

- El proveedor entrega PCM de 24 kHz, convertido a WAV sin compresión.
- El servidor conserva margen de pico y suaviza los primeros/últimos 10 ms;
  no amplifica grabaciones silenciosas ni necesita FFmpeg.
- El reproductor mantiene el motor preparado y desvanece las cancelaciones.
- Las actividades esperan a que termine cada locución antes de hablar el
  siguiente estímulo o pasar a otra ronda; no estiman su duración con timers.
- Repetir o salir de una actividad cancela peticiones pendientes.
- La caché mantiene hasta 128 audios o 16 MiB por proceso. Reiniciar la vacía;
  generar una frase nueva consume créditos de ElevenLabs.

`python run.py` usa Waitress. No usar `app.run()` para este flujo local: el
servidor de desarrollo truncaba respuestas grandes recibidas por Dart en el
emulador Android sobre Windows.

## API

`POST /api/speech/synthesize`, con `X-Api-Key`:

```json
{"text": "Escucha con atención.", "speed": 0.9}
```

Respuesta: bytes `audio/wav`, con `X-Speech-Voice: Katherine`.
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
