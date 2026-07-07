# Dyslexia Prediction Model — v2.0

Sistema integral de **cribado orientativo de dislexia infantil**: pipeline
de machine learning reproducible, backend Flask con inferencia calibrada,
aplicación móvil Flutter (test de 32 tareas + juegos de práctica) y panel
de administración React. El resultado del sistema NO es un diagnóstico.

## Arquitectura

```
┌────────────────────┐         ┌───────────────────────────────┐
│  App Flutter       │  HTTPS  │  Backend Flask (Docker)       │
│  (tablet)          │────────▶│  gunicorn :8080               │
│                    │ X-Api-  │                               │
│ • Test de cribado  │  Key    │ • ml_core: features/schema/   │
│   (32 tareas,      │         │   inference (compartido con   │
│   7 fases)         │         │   el entrenamiento)           │
│ • 5 juegos de      │         │ • Bundle versionado:          │
│   práctica         │         │   pipeline.joblib +           │
│ • BD SQLite local  │         │   model_card.json             │
│   (offline-first)  │         │ • SQLite (resultados)         │
└────────────────────┘         └──────────────┬────────────────┘
                                              │ token admin
                               ┌──────────────▼────────────────┐
                               │  Panel React (login)          │
                               │  Dashboard/Usuarios/Resultados│
                               └───────────────────────────────┘
```

## Componentes

| Carpeta | Qué es | Documentación |
|---|---|---|
| `ml/` | Pipeline de entrenamiento, validación científica (IC bootstrap, equidad, sensibilidad) y umbrales por subgrupo | [`ml/README.md`](ml/README.md) |
| `web/backend/` | API Flask + servicio de inferencia; autenticación por API key + login admin | [`web/backend/README.md`](web/backend/README.md) |
| `web/frontend/` | Panel de administración React (detrás de login) | [`web/frontend/README.md`](web/frontend/README.md) |
| `dyslexia_app/` | App Flutter: test de cribado, juegos, estadísticas, guardado offline | — |
| `dataset/` | Dataset Dytective (desktop + tablet) usado en el entrenamiento | — |

## Modelo (bundle v4.2.0)

- HistGradientBoosting **calibrado (isotónico)**, seleccionado por PR-AUC
  en CV 5-fold frente a LogReg / RandomForest / XGBoost.
- Umbral de decisión por **F2 sobre out-of-fold** (recall pesa 4× — en
  screening un falso negativo cuesta más que un falso positivo).
- **Umbrales por subgrupo** (igualdad de oportunidad, lengua nativa) para
  mitigar la disparidad de sensibilidad causada por la diferencia de
  prevalencia entre grupos.
- Métricas honestas en holdout con **IC 95% por bootstrap** y figuras en
  `web/backend/ml_artifacts/v4.2.0/validation/`.
- Model card completo por versión: métricas, umbrales, rangos OOD,
  entorno y limitaciones.

## Inicio rápido

```bash
# Backend (desarrollo)
cd web/backend && pip install -r requirements.txt && python run.py

# Panel admin (Node >= 16)
cd web/frontend && npm install && npm start
# login de desarrollo: admin / admin-dev-password

# App móvil
cd dyslexia_app && flutter pub get
flutter run --dart-define=API_URL=http://<ip-backend>:8080/api
```

## Tests

```bash
cd web/backend && python -m pytest tests -q   # 22 tests (API + panel)
cd ml && python -m pytest tests -q            # 18 tests (features/schema/fairness)
cd dyslexia_app && flutter test               # 22 tests (contrato/hashing/UI)
```

## Seguridad y privacidad (datos de menores)

- Panel admin **con login obligatorio** (token firmado, expira en 8 h).
- API protegida por `X-Api-Key`; rate limiting por IP en predicción.
- Consentimiento del tutor obligatorio para registrar un niño en la app.
- **Derecho al olvido**: eliminar un niño (o la cuenta del tutor) elimina
  también todos sus resultados y cribados pendientes.
- La app **no captura audio del niño**: sin permiso de micrófono.
- Contraseñas locales con PBKDF2-HMAC-SHA256 (RFC 2898) y recuperación
  verificada con el email registrado.
- HTTPS obligatorio en despliegue (Cloud Run lo provee).
- Los errores del API no exponen detalles internos.

## Funcionalidades de la app móvil

- Test de cribado de 32 tareas (7 fases) con TTS, reintentos y
  **reanudación automática si se interrumpe** (hasta 24 h).
- Evaluación offline-first: si el backend no responde, el cribado queda
  guardado y se evalúa solo cuando vuelve la conexión.
- **Informe PDF compartible** del resultado (para el especialista), desde
  la pantalla de resultados y el historial.
- 5 juegos de práctica con historial propio (sin predicción del modelo).
- Estadísticas por niño con evolución de resultados y disclaimer clínico.
- Sesión persistente, recuperación de contraseña y pantalla "Acerca de"
  con versión del modelo en producción.
- APK firmable para distribución (`android/key.properties.example`).

## Despliegue

El backend se containeriza con `web/backend/Dockerfile` (gunicorn, puerto
8080, listo para Cloud Run). Ver [`web/README.md`](web/README.md) para
variables de entorno y pasos completos.
