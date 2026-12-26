# Backend - API Flask e inferencia ML

API REST utilizada por Flutter para evaluar cribados y por React para consultar
información administrativa. El resultado es una **alerta temprana orientativa**
que recomienda evaluación profesional; no es un diagnóstico clínico.

## Arquitectura

```mermaid
flowchart LR
    Flutter[App Flutter]
    React[Panel React]
    Factory[Factory Flask<br/>config + CORS + auth]
    Routes[Blueprint /api]
    Schema[schema.py<br/>validación]
    Inference[InferenceService]
    Bundle[(pipeline.joblib<br/>model_card.json)]
    Service[DatabaseService]
    DB[(TiDB Cloud / MySQL<br/>SQLite local opcional)]

    Flutter --> Routes
    React --> Routes
    Factory --> Routes
    Routes --> Schema --> Inference
    Bundle --> Inference
    Routes --> Service --> DB
```

```text
backend/
├── app/
│   ├── __init__.py                 # Factory Flask y create_all
│   ├── config.py                   # Configuración por entorno
│   ├── routes/api.py               # Endpoints y rate limiting
│   ├── models/database.py          # Modelos SQLAlchemy
│   ├── services/database_service.py
│   └── utils/                      # Respuestas y token administrativo
├── ml_core/
│   ├── features.py                 # 31 agregadas + 7 por habilidad
│   ├── schema.py                   # Validación de payload
│   └── inference.py                # Carga y ejecución del bundle
├── ml_artifacts/v5.3.0/
├── tests/
├── Dockerfile
└── run.py
```

La instancia global de `InferenceService` se crea al importar las rutas. Cada
proceso gunicorn carga su propia copia del modelo.

## Flujo de evaluación

```mermaid
sequenceDiagram
    participant F as Flutter
    participant A as Flask API
    participant S as schema.py
    participant M as InferenceService
    participant D as TiDB Cloud / SQLite local

    F->>A: POST /api/activities/rounds/evaluate<br/>X-Api-Key
    A->>S: validate_evaluation_payload()
    alt payload inválido
        S-->>A: PayloadValidationError
        A-->>F: 400
    else payload válido
        S-->>A: usuario + rondas planas
        A->>M: predict(usuario, rondas)
        M->>M: 38 features + predict_proba<br/>umbral de subgrupo + OOD
        M-->>A: alerta orientativa
        A->>D: guardar resultado (best effort)
        A-->>F: 200 + resultado
    end
```

La inferencia:

1. valida el contrato del bundle y las features;
2. construye una fila de plataforma tablet;
3. calcula las 38 variables (31 agregadas y 7 de acierto por habilidad);
4. obtiene `predict_proba`;
5. aplica el umbral configurado para `Nativelang` cuando existe;
6. calcula la banda global Bajo/Medio/Alto;
7. detecta entradas fuera de los rangos de entrenamiento;
8. devuelve probabilidad, alerta, nivel, recomendación y trazabilidad.

## Significado de la respuesta

| Campo | Significado |
|---|---|
| `prediction` | Indica si se genera una alerta según el umbral aplicado |
| `probability` | Probabilidad calibrada estimada por el modelo |
| `risk_level` | Banda global Bajo, Medio o Alto |
| `confidence` | Heurística de distancia al umbral; no es certeza clínica |
| `recommendation` | Orientación y, cuando corresponde, consulta especializada |
| `trace` | Trazabilidad completa, disponible en `/api/predict` |

Una alerta positiva no confirma dislexia y una negativa no la descarta. La
evaluación definitiva corresponde a profesionales cualificados.
`/api/activities/rounds/evaluate` devuelve parte de la trazabilidad dentro de
`details`, no el objeto `trace` completo.

La evaluación es idempotente para las cuentas de la app: el campo opcional
`clientResultId` identifica la prueba y, si llega de nuevo, se devuelve el
resultado ya guardado (mensaje «Evaluación ya registrada») sin crear otro. Las
versiones de la app que no envían ese campo quedan cubiertas por una huella del
contenido: el mismo perfil con las mismas respuestas en menos de tres minutos
se trata como reenvío.

## Validación del payload

`ml_core/schema.py` exige:

- cuerpo JSON y objeto `user`;
- edad entre 7 y 12 años;
- género `Male`, `Female`, `M` o `F`;
- lista no vacía de actividades;
- exactamente 32 rondas concatenadas;
- métricas numéricas no negativas y menores o iguales a 10.000;
- `accuracy` y `missrate` opcionales, normalizados al rango `[0, 1]`.

El contrato exige las 32 rondas del cribado. Una prueba incompleta no genera
una predicción porque la validación disponible no respalda resultados parciales.
La población objetivo es de 7 a 12 años y otras edades se rechazan, también al
guardar un perfil o asignar un cribado. Si hay fecha de nacimiento, la edad se
calcula con ella. El entrenamiento cubre de 7 a 17 años.

## Endpoints

| Método | Ruta | Auth | Descripción |
|---|---|---|---|
| `GET` | `/api/health` | Pública | Salud y disponibilidad del modelo |
| `GET` | `/api/model/info` | API key | Model card resumido |
| `POST` | `/api/admin/login` | API key | Token administrativo |
| `POST` | `/api/predict` | API key | Inferencia sin persistencia |
| `POST` | `/api/activities/rounds/evaluate` | API key | Inferencia y persistencia best effort |
| `POST` | `/api/users` | API key | Alta de tutor |
| `POST` | `/api/children` | API key | Alta de niño |
| `GET` | `/api/users` | Admin | Tutores paginados |
| `GET` | `/api/children` | Admin | Niños paginados |
| `GET` | `/api/results` | Admin | Resultados paginados |
| `GET` | `/api/results/user/<id>` | Admin | Resultados por tutor |
| `GET` | `/api/results/child/<id>` | Admin | Resultados por niño |
| `GET` | `/api/statistics` | Admin | Estadísticas globales |
| CRUD | `/api/users/<id>` | Admin | Tutor por ID |
| CRUD | `/api/children/<id>` | Admin | Niño por ID |

`Admin` significa API key más `Authorization: Bearer <token>`. Los listados
generales usan `limit=200` y `offset=0` por defecto, con máximo de 1.000.

## Ejemplos

### Health

```bash
curl http://localhost:8080/api/health
```

### Login administrativo

```bash
curl -X POST http://localhost:8080/api/admin/login \
  -H "Content-Type: application/json" \
  -H "X-Api-Key: dyslexia-dev-key" \
  -d '{"username":"admin","password":"admin-dev-password"}'
```

### Forma abreviada del payload

La aplicación real envía 32 rondas. Este ejemplo omite rondas repetidas para
mostrar la estructura y no es ejecutable tal como está: el endpoint exige
exactamente 32 rondas.

```json
{
  "userId": "tutor-1",
  "childId": "child-1",
  "userName": "Tutor",
  "childName": "Niño",
  "user": {
    "gender": "Male",
    "age": 8,
    "native_lang": true,
    "other_lang": false
  },
  "activities": [
    {
      "name": "screening_test",
      "rounds": [
        {"clicks": 1, "hits": 1, "misses": 0, "score": 1}
      ]
    }
  ]
}
```

## Datos

```mermaid
erDiagram
    USERS ||--o{ CHILDREN : tiene
    USERS ||--o{ TEST_RESULTS : genera
    CHILDREN o|--o{ TEST_RESULTS : pertenece
    TEST_RESULTS ||--o{ ACTIVITY_ROUNDS : contiene

    USERS {
        string id PK
        string name
        int age
        string gender
        boolean native_lang
        boolean other_lang
    }
    CHILDREN {
        string id PK
        string user_id FK
        string name
        int age
        string gender
        date birth_date
    }
    TEST_RESULTS {
        int id PK
        string user_id FK
        string child_id FK
        string result
        float probability
        float confidence
        string risk_level
        json details
    }
    ACTIVITY_ROUNDS {
        int id PK
        int test_result_id FK
        int round_number
        int clicks
        int hits
        int misses
        float score
        int attempts
        float time_seconds
    }
```

La persistencia del endpoint de evaluación es best effort: si falla la base, la
inferencia puede responder correctamente y registrar el fallo. El backend no
recibe actualmente todos los datos locales de Flutter, como el tiempo medio de
reacción, y con múltiples actividades solo persiste las rondas de la primera.

## Configuración

| Variable | Default | Uso |
|---|---|---|
| `FLASK_ENV` | `development` | Configuración de ejecución |
| `PORT` | `8080` | Puerto de `run.py` |
| `SECRET_KEY` | valor de desarrollo | Firma de tokens |
| `API_KEY` | `dyslexia-dev-key` | Acceso general al API |
| `ADMIN_USERNAME` | `admin` | Login del panel |
| `ADMIN_PASSWORD` | `admin-dev-password` | Login del panel |
| `ADMIN_TOKEN_MAX_AGE` | `28800` | Expiración del token |
| `ML_MODEL_VERSION` | `5.3.0` | Modelo activo; `5.0.0` queda como respaldo |
| `RATE_LIMIT_MAX_REQUESTS` | `30` | Límite por IP y proceso |
| `RATE_LIMIT_WINDOW_SECONDS` | `60` | Ventana del límite |
| `CORS_ORIGINS` | `http://localhost:3000` | Orígenes permitidos |

`API_HOST` y `API_PORT` están definidos pero no son usados por `run.py`.
La persistencia se configura con `DATABASE_URL` o con `DB_HOST`, `DB_PORT`,
`DB_USER`, `DB_PASSWORD`, `DB_NAME` y `DB_SSL_CA`. TiDB usa TLS con validación
del certificado y hostname. Sin conexión remota configurada se usa SQLite local.
Consulta [la guía de base de datos](DATABASE.md) para configurar y migrar los datos.

## Ejecución y pruebas

```powershell
python -m pip install -r requirements.txt
python run.py
```

```powershell
python -m pip install pytest
python -m pytest tests -q
```

Las pruebas cubren API key, acceso, autorización, esquema, inferencia real,
umbrales por subgrupo, paginación, voz y configuración TLS. Las pruebas
habituales usan SQLite aislado; la integración TiDB se habilita con un esquema
de pruebas separado.

## Docker

```powershell
docker build -t dyslexia-backend .
docker run --rm -p 8080:8080 -e FLASK_ENV=production -e SECRET_KEY=<clave> -e API_KEY=<api-key> -e ADMIN_USERNAME=admin -e ADMIN_PASSWORD=<contraseña> -e CORS_ORIGINS=http://localhost:3000 dyslexia-backend
```

El contenedor usa Python 3.11 y gunicorn con 2 workers y 4 threads. Inyecta las
variables `DB_*` o `DATABASE_URL` en el despliegue para usar TiDB. Los certificados
públicos se incluyen, pero los `.env`, bases locales y entornos virtuales se
excluyen de la imagen. SQLite local crea sus tablas al arrancar. En TiDB, la API
comprueba el esquema de 27 tablas, que se instala como se indica en
[DATABASE.md](DATABASE.md).

## Seguridad y limitaciones

- Use HTTPS para proteger API key, token y datos personales en tránsito.
- Cambie todas las credenciales de desarrollo antes de desplegar.
- El rate limiter está en memoria y funciona por proceso, no globalmente.
- La API key se incluye en clientes distribuidos y no es un secreto fuerte.
- La eliminación local en Flutter no elimina automáticamente datos remotos.
- Se requiere definir retención, auditoría y eliminación verificable antes de
  operar fuera del entorno académico.
