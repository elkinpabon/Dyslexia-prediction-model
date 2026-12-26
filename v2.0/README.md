# Sistema de alerta temprana de riesgo de dislexia - v2.0

Sistema integral que combina machine learning, una API, una aplicación Flutter
y un panel administrativo para generar una **alerta temprana y
orientativa** ante patrones compatibles con riesgo de dislexia infantil.

El resultado **no es un diagnóstico clínico**. Su propósito es apoyar la
decisión de remitir al niño a un especialista, quien debe realizar las pruebas
psicopedagógicas, neuropsicológicas o clínicas correspondientes.

## Alcance

El sistema:

- recopila el desempeño del niño en 32 tareas de la aplicación;
- transforma las respuestas en variables agregadas;
- estima una probabilidad de riesgo mediante un modelo calibrado;
- presenta una alerta, un nivel de riesgo y una recomendación;
- conserva resultados localmente y, cuando la persistencia remota tiene éxito,
  permite su consulta administrativa.

El sistema no confirma ni descarta dislexia, no sustituye al especialista y no
debe utilizarse como única base para tomar decisiones clínicas o educativas.
El modelo actual fue validado internamente con datos Dytective. Las actividades
de la app son análogas, pero no cuentan todavía con validación prospectiva sobre
una población propia.

## Versiones

| Elemento | Versión actual |
|---|---|
| Repositorio | `v2.0` |
| Aplicación Flutter | `1.3.15+19` |
| Bundle de ML | `5.3.0` (redes neuronales y árboles monótonos) |
| Base SQLite local de Flutter | esquema `v6` |

## Arquitectura general

```mermaid
flowchart LR
    CSV[(Dytective CSV<br/>desktop + tablet)]
    ML[Pipeline ML<br/>Python / scikit-learn]
    Bundle[(Bundle v5.3.0<br/>pipeline.joblib<br/>model_card.json)]
    App[App Flutter<br/>tablet / Android]
    Local[(SQLite local +<br/>SharedPreferences)]
    API[Backend Flask<br/>gunicorn :8080]
    ServerDB[(TiDB Cloud<br/>MySQL + TLS)]
    Panel[Panel React<br/>Material UI / Recharts]

    CSV --> ML --> Bundle --> API
    App <--> Local
    App -->|HTTPS + X-Api-Key| API
    API --> ServerDB
    Panel -->|X-Api-Key + Bearer token| API
```

### Componentes

| Ruta | Responsabilidad | Documentación |
|---|---|---|
| `dataset/` | CSV Dytective de escritorio y tablet usados para entrenar | [Pipeline ML](ml/README.md) |
| `ml/` | Entrenamiento, evaluación, validación y mitigación de disparidad | [README](ml/README.md) |
| `web/backend/` | API Flask, inferencia, autenticación y persistencia remota | [README](web/backend/README.md) |
| `web/frontend/` | Panel administrativo React | [README](web/frontend/README.md) |
| `dyslexia_app/` | App Flutter, tareas, perfiles y persistencia local | [README](dyslexia_app/README.md) |
| `web/` | Integración y ejecución del backend y el panel | [README](web/README.md) |

## Flujo de una alerta

```mermaid
sequenceDiagram
    participant N as Niño / tutor
    participant F as App Flutter
    participant A as API Flask
    participant M as Modelo ML
    participant D as SQLite backend

    N->>F: Completa 32 tareas
    F->>F: Guarda progreso y evaluación pendiente
    F->>A: POST /api/activities/rounds/evaluate
    A->>A: Valida demografía y rondas
    A->>M: Construye 38 features y estima probabilidad
    M-->>A: Probabilidad, alerta y nivel de riesgo
    A->>D: Persiste el resultado (best effort)
    A-->>F: Resultado orientativo + recomendación
    F-->>N: Repetir o consultar especialista<br/>según nivel y recomendación
```

## Persistencia real

| Almacenamiento | Contenido | Alcance |
|---|---|---|
| `SharedPreferences` | Sesión, niño seleccionado y progreso reanudable | Dispositivo |
| SQLite Flutter | Cuentas locales, niños, prácticas, cribados y pendientes | Dispositivo |
| TiDB Cloud / SQLite local opcional | Tutores, niños y resultados recibidos por la API | Servidor |
| Bundle ML | Pipeline serializado, model card y validación | Backend |

Las bases local y remota son independientes; no existe sincronización
bidireccional completa. Eliminar información en la app no elimina
automáticamente una copia que ya exista en el backend.

## Modelo actual

- Red neuronal multicapa (32 y 16 neuronas ocultas), con calibración sigmoide.
- HistGradientBoosting se conserva como referencia histórica, no se usa por defecto.
- 38 features finales compartidas entre entrenamiento e inferencia.
- Umbral global seleccionado por F2 sobre predicciones out-of-fold.
- Holdout: 1.008 registros, 108 positivos, ROC-AUC `0.768`, PR-AUC
  `0.310`, sensibilidad `63,9 %` y precisión `23,3 %` con el umbral operativo.

Estas cifras describen la validación interna sobre Dytective, no el desempeño
clínico de la aplicación móvil. Véase [ml/README.md](ml/README.md).

## Inicio rápido

### 1. Backend

En Windows también puedes usar `iniciar_servicios.bat` desde la raíz del
repositorio. Instala las dependencias necesarias en un entorno virtual y levanta
el backend y el panel, en ese orden. No inicia el emulador ni la app móvil.

```powershell
Set-Location web\backend
python -m pip install -r requirements.txt
python run.py
```

La API queda en `http://localhost:8080`.

El arranque local usa Waitress para entregar el audio completo a Android.
Para la voz de instrucciones, copia `.env.example` a `.env.local` y configura
tu propia `ELEVENLABS_API_KEY`. Se usa Katherine en español latinoamericano,
con un modelo de lectura estable y salida WAV sin compresión. La voz requiere
internet, saldo y un plan compatible de ElevenLabs; el panel y la inferencia ML
no necesitan esa credencial. Ver [configuración de voz](web/backend/SPEECH.md).

### 2. Panel administrativo

Se recomienda Node.js 22.

```powershell
Set-Location web\frontend
npm install
$env:REACT_APP_API_URL = "http://localhost:8080"
$env:REACT_APP_API_KEY = "dyslexia-dev-key"
npm start
```

El panel queda en `http://localhost:3000`. Credenciales locales por defecto:
`admin` / `admin-dev-password`.

### 3. Aplicación Flutter

Use la IP LAN del equipo donde se ejecuta el backend; `localhost` dentro de un
dispositivo apunta al propio dispositivo. El lockfile actual requiere Flutter
3.35 o posterior y Dart 3.9.2 o posterior.

```powershell
Set-Location dyslexia_app
flutter pub get
flutter run --dart-define=API_URL=http://<IP-LAN>:8080/api --dart-define=API_KEY=dyslexia-dev-key
```

En el emulador Android estándar basta `flutter run`: la URL predeterminada es
`http://10.0.2.2:8080/api`. En un dispositivo físico usa la IP LAN indicada arriba.

Los juegos muestran su explicación y esperan a que el niño pulse **A jugar**.
El cribado confirma las respuestas con una señal neutra, sin acierto/error visual.

## Configuración

| Componente | Variable | Valor local |
|---|---|---|
| Backend | `PORT` | `8080` |
| Backend | `API_KEY` | `dyslexia-dev-key` |
| Backend | `SECRET_KEY` | valor de desarrollo; cambiar en producción |
| Backend | `ADMIN_USERNAME` / `ADMIN_PASSWORD` | `admin` / `admin-dev-password` |
| Backend | `ML_MODEL_VERSION` | `5.3.0` |
| Backend | `CORS_ORIGINS` | `http://localhost:3000` |
| Backend | `DATABASE_URL` o `DB_HOST` / `DB_USER` / `DB_PASSWORD` / `DB_NAME` | Conexión remota TiDB |
| Backend | `DB_SSL_CA` | `certs/isrgrootx1.pem`, relativo al backend |
| React | `REACT_APP_API_URL` | origen sin `/api` |
| React | `REACT_APP_API_KEY` | misma API key del backend |
| Flutter | `API_URL` | URL compilada, debe incluir `/api` |
| Flutter | `API_KEY` | API key compilada |

Las credenciales `REACT_APP_*` y los Dart defines quedan incorporados en los
clientes y no son secretos fuertes. El acceso administrativo se protege
adicionalmente con un token Bearer firmado.

`PORT` solo modifica `python run.py`; el comando gunicorn del Dockerfile está
fijado al puerto 8080.

## Pruebas

```powershell
python -m pytest ml/tests web/backend/tests -q
Set-Location dyslexia_app
flutter test
flutter analyze
```

Estado verificado:

- Python: 40 pruebas aprobadas (18 ML y 22 backend).
- Flutter: 27 pruebas aprobadas y análisis estático sin incidencias.
- React: el script de pruebas existe, pero actualmente no hay pruebas propias.

## Despliegue

[`Dockerfile.azure`](Dockerfile.azure) empaqueta el panel React y el backend
Flask en un mismo contenedor. GitHub Actions ejecuta las pruebas y despliega
la imagen en Azure Container Apps.

Producción usa un único esquema TiDB de 27 tablas con TLS. SQLite es la opción
local de desarrollo. Consulta la [guía de persistencia](web/backend/DATABASE.md)
y el [modelo vigente](dyslexia_app/MODELO_BASE_DE_DATOS.md).

## Privacidad y uso responsable

- El consentimiento del tutor se registra antes de crear el perfil del niño.
- La app no solicita micrófono ni captura audio.
- El panel requiere API key y autenticación administrativa.
- Los datos de menores deben transmitirse exclusivamente mediante HTTPS.
- La alerta debe comunicarse como recomendación de evaluación especializada.
- La gobernanza, retención y eliminación remota deben definirse antes de un uso
  fuera del entorno académico.

## Limitaciones conocidas

- Falta validación prospectiva de las tareas móviles frente a un estándar
  profesional independiente.
- La aplicación está dirigida a niños de 7 a 12 años. La app, el panel y la API
  rechazan otras edades al guardar un perfil o iniciar un cribado. El modelo se
  entrenó con registros de 7–17 años.
- La mitigación por subgrupos reduce la disparidad, pero no demuestra paridad.
- La app requiere que el backend esté disponible para iniciar un cribado; si la
  evaluación final falla, conserva una cola local para reintentarla.
- La eliminación local no ejecuta automáticamente el borrado remoto.
- El panel consume listados paginados con un límite inicial de 200 registros.
- Sin alerta, el resultado es “No concluyente” si el acierto queda por debajo
  del percentil 1 del entrenamiento o si el patrón de respuestas es atípico
  (dos o más indicadores fuera del rango de entrenamiento y ninguno por rendir
  mejor). Rendir mejor que los perfiles de entrenamiento no invalida un
  resultado sin alerta.
- Dentro del rango de entrenamiento el modelo no es monótono: en simulaciones
  con las reglas de la app, los perfiles con más fallos no siempre reciben más
  probabilidad que los de fallo moderado. Corregirlo exige reentrenar y validar
  con datos propios de la app.
- La app identifica cada prueba al enviarla: si se reenvía (por ejemplo, tras
  un corte de red), el servidor devuelve el resultado ya guardado en lugar de
  crear otro.
- El servidor se detiene cuando no hay uso y puede tardar cerca de un minuto en
  volver a responder. La app lo despierta al abrirse, espera hasta 75 s y avisa
  mientras tanto.
