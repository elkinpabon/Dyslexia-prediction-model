# Backend — API Flask + Inferencia ML

API REST que sirve al app móvil (evaluación de cribados) y al panel de
administración (consulta de datos). La inferencia usa el bundle versionado
de `ml_artifacts/v<versión>/` (pipeline sklearn calibrado + model card),
generado por `../../ml/train.py`.

## Arranque

```bash
pip install -r requirements.txt
python run.py                      # desarrollo (SQLite local, debug)
gunicorn -b 0.0.0.0:8080 run:app   # producción (lo que hace el Dockerfile)
```

## Arquitectura

```
app/
├── __init__.py       # Factory: config, CORS, API key global, create_all
├── config.py         # Config por entorno; TODO valor sensible via env
├── routes/api.py     # Endpoints + rate limiting + login del panel
├── services/database_service.py  # CRUD (SQLAlchemy)
├── models/database.py             # users, children, test_results, activity_rounds
└── utils/
    ├── helpers.py    # Respuestas JSON estandarizadas
    └── auth.py       # Token firmado del panel (@admin_required)

ml_core/              # COMPARTIDO con ml/ (entrenamiento):
├── features.py       # Vector de entrada canónico del modelo
├── schema.py         # Validación del payload (5–32 rondas, edad, tipos)
└── inference.py      # InferenceService: carga bundle, predice, OOD guard,
                      # umbral por subgrupo (igualdad de oportunidad)
```

## Decisiones clave

- **Una sola definición de features** (`ml_core/features.py`) usada por
  entrenamiento e inferencia: el skew train/serving es imposible.
- **Rechazo explícito** de payloads con más de 32 rondas: nunca se
  descarta esfuerzo del niño en silencio.
- **Umbral por subgrupo** (`subgroup_thresholds` del model card): la
  decisión SÍ/NO usa el umbral del grupo demográfico (lengua nativa),
  seleccionado con criterio de igualdad de oportunidad. Ver
  `../../ml/fairness.py`.
- **Advertencias de confiabilidad**: edad fuera del rango de entrenamiento
  (7–17) o perfil fuera de distribución degradan la confianza y lo
  advierten en la recomendación.
- Los resultados persisten con `details` completos por ronda para el
  panel y para reentrenamientos futuros.

## Esquema de datos (SQLite)

- `users` — tutor: id, name, age, gender, native_lang, other_lang.
- `children` — niño: id, user_id (FK), name, age, gender, birth_date.
- `test_results` — resultado del cribado: predicción, probabilidad,
  confianza, risk_level, duración, agregados y `details` JSON.
- `activity_rounds` — métricas por ronda de cada resultado.

## Tests

```bash
python -m pytest tests -q
```

Cubren: autenticación por API key, login y autorización del panel,
validación de payloads (rondas, edad, tipos), inferencia real con el
bundle, umbral por subgrupo, paginación y persistencia.
