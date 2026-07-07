# Sistema Web de Predicción de Dislexia

Backend Flask (API + inferencia ML) y panel de administración React.

## Estructura

```
web/
├── backend/                # API Flask + servicio de inferencia ML
│   ├── app/
│   │   ├── models/        # Modelos SQLAlchemy (SQLite)
│   │   ├── routes/        # Endpoints /api/*
│   │   ├── services/      # CRUD de base de datos
│   │   └── utils/         # Respuestas estándar + auth del panel
│   ├── ml_core/           # Features/validación/inferencia (compartido con ml/)
│   ├── ml_artifacts/      # Bundles versionados del modelo (pipeline + model card)
│   ├── tests/             # Tests de integración del API
│   ├── requirements.txt
│   ├── Dockerfile         # Producción: gunicorn en :8080 (Cloud Run)
│   └── run.py             # Desarrollo: python run.py
│
└── frontend/              # Panel admin React (Material-UI + Recharts)
    ├── src/components/    # Login, Dashboard, Users, Results
    └── src/services/      # Cliente axios (API key + token admin)
```

## Inicio rápido (desarrollo local)

### Backend

```bash
cd backend
pip install -r requirements.txt
python run.py          # SQLite local (dyslexia.db) se crea sola
```

Backend en `http://localhost:8080` (o `PORT`). La base de datos es
**SQLite local** (`backend/dyslexia.db`): no requiere ningún servidor de
base de datos.

### Frontend

```bash
cd frontend
npm install            # requiere Node >= 16
npm start
```

Panel en `http://localhost:3000`. Credenciales de desarrollo del panel:
`admin` / `admin-dev-password` (cámbialas en producción con las variables
`ADMIN_USERNAME` / `ADMIN_PASSWORD` del backend).

## Autenticación (dos niveles)

1. **X-Api-Key** — todo `/api/*` (salvo `/api/health`) exige esta cabecera.
   La usan la app móvil y el panel. Clave: env `API_KEY`.
2. **Token de administrador** — los endpoints que exponen datos de menores
   (`/users` GET, `/children` GET, `/results*`, `/statistics` y las
   operaciones por id) exigen además `Authorization: Bearer <token>`,
   emitido por `POST /api/admin/login`.

## Endpoints

```
POST /api/admin/login                 # Login del panel → token firmado
GET  /api/health                      # Estado del servidor y modelo (sin auth)
GET  /api/model/info                  # Model card del modelo en producción
POST /api/predict                     # Inferencia sin persistencia (rate limited)
POST /api/activities/rounds/evaluate  # Cribado completo: valida, predice, persiste
POST /api/users                       # Alta de tutor (app móvil, payload validado)
POST /api/children                    # Alta de niño (clientes autorizados)
GET  /api/users            [admin]    # Paginado: ?limit=&offset=
GET  /api/children         [admin]    # Paginado
GET  /api/results          [admin]    # Paginado
GET  /api/results/user/<id>  [admin]
GET  /api/results/child/<id> [admin]
GET  /api/statistics       [admin]
GET|PUT|DELETE /api/users/<id>    [admin]
GET|PUT|DELETE /api/children/<id> [admin]
```

## Variables de entorno del backend

| Variable | Default (solo desarrollo) | Descripción |
|---|---|---|
| `SECRET_KEY` | `dev-secret-key-…` | Firma de tokens del panel. **Obligatoria en producción.** |
| `API_KEY` | `dyslexia-dev-key` | Clave compartida con app y panel. **Cambiar en producción.** |
| `ADMIN_USERNAME` / `ADMIN_PASSWORD` | `admin` / `admin-dev-password` | Credenciales del panel. **Cambiar en producción.** |
| `ADMIN_TOKEN_MAX_AGE` | `28800` (8 h) | Vigencia del token del panel en segundos. |
| `ML_MODEL_VERSION` | `4.2.0` | Bundle de `ml_artifacts/` que se carga. |
| `RATE_LIMIT_MAX_REQUESTS` / `RATE_LIMIT_WINDOW_SECONDS` | `30` / `60` | Límite por IP en los endpoints de predicción. |
| `CORS_ORIGINS` | `http://localhost:3000` | Orígenes permitidos (separados por coma). |
| `FLASK_ENV` | `development` | `production` desactiva debug. |

### Frontend

```env
REACT_APP_API_URL=https://tu-backend
REACT_APP_API_KEY=la-misma-API_KEY-del-backend
```

## Despliegue (Docker / Cloud Run)

El `backend/Dockerfile` construye la imagen de producción y arranca con
**gunicorn** (nunca el servidor de desarrollo de Flask):

```bash
cd backend
docker build -t dyslexia-backend .
docker run -p 8080:8080 \
  -e SECRET_KEY=... -e API_KEY=... \
  -e ADMIN_USERNAME=... -e ADMIN_PASSWORD=... \
  -e FLASK_ENV=production \
  dyslexia-backend
```

**HTTPS es obligatorio en producción**: la API key y el token del panel
viajan en cabeceras. Cloud Run lo proporciona automáticamente; en otros
entornos, poner un proxy TLS delante.

Nota: SQLite vive en el contenedor. Para persistencia real en despliegues
efímeros, montar un volumen o migrar `SQLALCHEMY_DATABASE_URI` a un motor
gestionado (el código es agnóstico: solo cambia la URI).

## Privacidad (datos de menores)

- El panel exige login: los listados de niños/resultados nunca son públicos.
- Los perfiles de niños en la app requieren el consentimiento del tutor.
- Los errores del API nunca exponen detalles internos.
- Rate limiting por IP en los endpoints de predicción.

## Testing

```bash
cd backend
python -m pytest tests -q     # 22 tests: auth, validación, inferencia, panel
```

## Documentación adicional

- [Backend README](./backend/README.md)
- [Frontend README](./frontend/README.md)
- Pipeline de ML y validación científica: `../ml/README.md`
