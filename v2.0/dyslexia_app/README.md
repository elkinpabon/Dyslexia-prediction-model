# DyslexiaApp — App móvil de cribado

App Flutter (tablet, landscape) para el cribado orientativo de dislexia
infantil. El resultado **no es un diagnóstico**: es una señal temprana
para consultar con un especialista.

## Funcionalidades

- **Test de cribado de 32 tareas** en 7 fases (visual, auditiva, memoria,
  dictado, velocidad, letra intrusa, completar palabra) con TTS en
  español, reintentos por tarea y **reanudación** si se interrumpe
  (progreso guardado tras cada tarea, caduca a las 24 h).
- **Evaluación offline-first**: las rondas crudas se guardan ANTES de
  llamar al backend; si no hay conexión, el cribado queda pendiente y se
  evalúa automáticamente al reconectar.
- **Informe PDF compartible** del resultado (datos del niño, probabilidad
  calibrada, nivel de riesgo, recomendación, versión del modelo y
  disclaimer), desde resultados y desde el historial.
- **5 juegos de práctica** (10 rondas cada uno) con historial propio —
  nunca generan predicción del modelo.
- **Estadísticas por niño**: evolución de resultados del cribado,
  historial y pestaña de práctica, con disclaimer clínico.
- **Cuentas locales**: registro con validación, sesión persistente,
  recuperación de contraseña verificada con el email registrado,
  contraseñas con PBKDF2-HMAC-SHA256.
- **Privacidad**: consentimiento del tutor obligatorio por niño,
  derecho al olvido (eliminar niño/cuenta borra todos sus datos),
  sin permiso de micrófono (la app no captura audio del niño).

## Ejecutar

```bash
flutter pub get
flutter run \
  --dart-define=API_URL=http://<ip-del-backend>:8080/api \
  --dart-define=API_KEY=<la-API_KEY-del-backend>
```

Sin `--dart-define` usa los valores de desarrollo de
`lib/core/constants/app_constants.dart`.

## Compilar el APK de distribución

1. Genera tu keystore y crea `android/key.properties` siguiendo
   `android/key.properties.example` (nunca se commitea).
2. Compila firmado:

```bash
flutter build apk --release \
  --dart-define=API_URL=https://tu-backend/api \
  --dart-define=API_KEY=clave-de-produccion
```

Sin `key.properties`, el release usa la firma de debug (solo para
desarrollo local).

## Arquitectura

```
lib/
├── core/            # constantes, router, design system (theme/motion)
├── data/
│   ├── models/      # ChildProfile, RoundData, ActivityResult,
│   │                # ScreeningProgress, PendingScreening
│   └── services/    # api, db (SQLite v6), audio (TTS), storage,
│                    # evaluación de cribados, progreso, informe PDF
├── features/        # auth, home, profile, screening, activities,
│                    # results, statistics, games, settings
└── shared/widgets/  # design system reutilizable
```

Decisiones clave (alineadas con el modelo ML):

- El test tiene **exactamente 32 tareas** porque es el máximo de rondas
  que consume el modelo: todo el esfuerzo del niño cuenta.
- La demografía del perfil (género, lengua nativa, otro idioma) viaja
  real al modelo — son features con peso.
- Los tiempos de reacción se registran por ronda (dataset propio para
  reentrenamientos futuros).
- El TTS es parte esencial del instrumento: no existe modo silencioso
  (invalidaría las tareas auditivas y el dictado).

## Tests

```bash
flutter test        # contrato de fases, flujo completo de las 32 tareas,
                    # métricas, hashing PBKDF2, reanudación, widgets
flutter analyze
```
