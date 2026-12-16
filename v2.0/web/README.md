# Sistema web - API y panel administrativo

La carpeta `web/` contiene el backend Flask que sirve el modelo y el panel
React que permite consultar perfiles y alertas. La aplicación Flutter es un
cliente separado ubicado en `../dyslexia_app/`.

El sistema presenta resultados orientativos para recomendar una evaluación
especializada; no emite diagnósticos clínicos.

## Arquitectura

```mermaid
flowchart LR
    Flutter[App Flutter]
    React[Panel React :3000]
    Flask[Flask / gunicorn :8080]
    ML[(Bundle ML v5.0.0)]
    DB[(SQLite backend)]

    Flutter -->|X-Api-Key| Flask
    React -->|X-Api-Key + Bearer| Flask
    ML --> Flask
    Flask --> DB
```

```text
web/
├── backend/
│   ├── app/                 # Factory, rutas, modelos, servicios y auth
│   ├── ml_core/             # Features, esquema e inferencia compartidos
│   ├── ml_artifacts/        # Bundles versionados
│   ├── tests/               # Integración de la API
│   ├── Dockerfile
│   └── run.py
└── frontend/
    ├── src/components/      # Login, Dashboard, Users y Results
    └── src/services/api.js  # Cliente Axios
```

## Ejecución local

Use dos terminales.

### Backend

```powershell
Set-Location backend
python -m pip install -r requirements.txt
python run.py
```

Disponible en `http://localhost:8080`. SQLite crea `backend/dyslexia.db` al
arrancar.

### Frontend

Requiere Node.js 16 o posterior.

```powershell
Set-Location frontend
npm install
$env:REACT_APP_API_URL = "http://localhost:8080"
$env:REACT_APP_API_KEY = "dyslexia-dev-key"
npm start
```

Disponible en `http://localhost:3000`. Credenciales locales por defecto:
`admin` / `admin-dev-password`.

## Autenticación

```mermaid
flowchart TD
    R[Petición /api/*]
    H{¿/api/health?}
    K{¿X-Api-Key válida?}
    A{¿Endpoint administrativo?}
    T{¿Bearer token válido?}
    E[Ejecutar endpoint]
    U[401 Unauthorized]

    R --> H
    H -->|sí| E
    H -->|no| K
    K -->|no| U
    K -->|sí| A
    A -->|no| E
    A -->|sí| T
    T -->|no| U
    T -->|sí| E
```

- `/api/health` es público.
- Los demás endpoints exigen `X-Api-Key`.
- Las consultas y operaciones administrativas exigen además un token Bearer
  emitido por `POST /api/admin/login`.
- La API key se distribuye dentro de React y Flutter; no reemplaza una
  autenticación de usuario.

## Endpoints principales

| Método | Ruta | Autorización | Uso |
|---|---|---|---|
| `GET` | `/api/health` | Pública | Estado del API y modelo |
| `GET` | `/api/model/info` | API key | Metadata del modelo |
| `POST` | `/api/admin/login` | API key | Token administrativo |
| `POST` | `/api/predict` | API key | Inferencia sin persistencia |
| `POST` | `/api/activities/rounds/evaluate` | API key | Evalúa y persiste best effort |
| `POST` | `/api/users` | API key | Alta de tutor |
| `POST` | `/api/children` | API key | Alta de niño |
| CRUD | `/api/users/<id>` | Admin | Administración de tutores |
| CRUD | `/api/children/<id>` | Admin | Administración de niños |
| `GET` | `/api/users`, `/api/children`, `/api/results` | Admin | Listados paginados |
| `GET` | `/api/results/user/<id>` | Admin | Resultados por tutor |
| `GET` | `/api/results/child/<id>` | Admin | Resultados por niño |
| `GET` | `/api/statistics` | Admin | Indicadores globales |

Los listados generales usan `limit=200` por defecto y admiten hasta 1.000. El
panel actual no implementa navegación entre páginas, por lo que sus tablas y
gráficas pueden representar únicamente el primer bloque.

## Configuración

### Backend

| Variable | Default | Descripción |
|---|---|---|
| `FLASK_ENV` | `development` | Selecciona configuración de desarrollo o producción |
| `PORT` | `8080` | Puerto de `python run.py` |
| `SECRET_KEY` | valor de desarrollo | Firma tokens; cambiar en producción |
| `API_KEY` | `dyslexia-dev-key` | Credencial compartida de clientes |
| `ADMIN_USERNAME` | `admin` | Usuario del panel |
| `ADMIN_PASSWORD` | `admin-dev-password` | Contraseña del panel |
| `ADMIN_TOKEN_MAX_AGE` | `28800` | Vigencia del token en segundos |
| `ML_MODEL_VERSION` | `5.0.0` | Red neuronal cargada por defecto |
| `RATE_LIMIT_MAX_REQUESTS` | `30` | Solicitudes por ventana e IP |
| `RATE_LIMIT_WINDOW_SECONDS` | `60` | Duración de la ventana |
| `CORS_ORIGINS` | `http://localhost:3000` | Orígenes separados por coma |

`API_HOST` y `API_PORT` están definidos en configuración, pero `run.py` no los
consume. `DATABASE_URL` o las variables `DB_*` configuran TiDB con TLS. Consulta
[la guía de persistencia](backend/DATABASE.md) para la conexión y migración.

### Frontend

```env
REACT_APP_API_URL=http://localhost:8080
REACT_APP_API_KEY=dyslexia-dev-key
```

La URL de React es el origen **sin** `/api`; el cliente agrega ese prefijo. En
Flutter, por el contrario, `API_URL` debe incluir `/api`.

## Despliegue actual

Solo el backend tiene Dockerfile:

```powershell
Set-Location backend
docker build -t dyslexia-backend .
docker run --rm -p 8080:8080 -e FLASK_ENV=production -e SECRET_KEY=<clave> -e API_KEY=<api-key> -e ADMIN_USERNAME=admin -e ADMIN_PASSWORD=<contraseña> -e CORS_ORIGINS=http://localhost:3000 dyslexia-backend
```

El contenedor ejecuta gunicorn con 2 workers y 4 threads. HTTPS es obligatorio
en producción. TiDB permite compartir la persistencia entre instancias; sus
credenciales se inyectan desde el entorno. Se incluye una copia inicial
SQLite → TiDB; quedan pendientes migraciones incrementales de esquema, Docker
Compose y CI/CD.

El frontend produce archivos estáticos con `npm run build`, pero no existe una
configuración de hosting incluida. El servidor elegido debe ofrecer fallback a
`index.html` para las rutas de React Router.

## Pruebas

```powershell
Set-Location backend
python -m pip install pytest
python -m pytest tests -q
```

El backend incluye pruebas aisladas de API, persistencia, voz, TLS y migración.
React incluye pruebas de autenticación, filtros, paginación y recuperación de errores.

## Documentación

- [Backend](backend/README.md)
- [Frontend](frontend/README.md)
- [Pipeline ML](../ml/README.md)
- [Arquitectura global](../README.md)
