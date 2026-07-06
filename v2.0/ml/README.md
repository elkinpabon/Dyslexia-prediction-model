# Pipeline de ML — Detección de riesgo de dislexia

Pipeline reproducible de entrenamiento/evaluación. El feature engineering
vive en `web/backend/ml_core/` (fuente única de verdad compartida con el
backend de producción: el skew entrenamiento/inferencia es imposible por
construcción).

## Estructura

```
ml/
├── config.py      # versión del modelo, seeds, criterios de umbral
├── data.py        # carga y limpieza del dataset Dytective
├── train.py       # entrenamiento completo → exporta bundle versionado
├── evaluate.py    # métricas de screening + CLI de re-evaluación
└── tests/         # tests del contrato de features y validación

web/backend/ml_core/   # compartido entrenamiento ↔ producción
├── features.py    # vector de entrada canónico (FEATURE_COLUMNS)
├── schema.py      # validación del payload de la app
└── inference.py   # InferenceService (carga bundle, predice)

web/backend/ml_artifacts/v<versión>/   # salida
├── pipeline.joblib    # Pipeline sklearn calibrado (imputación → modelo)
└── model_card.json    # métricas de test, umbrales, features, entorno
```

## Uso

```bash
cd ml
python train.py            # entrena, evalúa y exporta artefactos
python evaluate.py         # re-evalúa el bundle actual (sanity check)
python -m pytest tests -q  # tests del contrato
```

## Decisiones técnicas

- **Problema**: clasificación binaria (riesgo de dislexia) sobre métricas
  de desempeño en 32 mini-juegos + demografía. Salida: probabilidad
  calibrada + nivel de riesgo (Bajo/Medio/Alto).
- **Sin fugas**: imputación y escalado DENTRO del pipeline (se ajustan solo
  con folds de train); test holdout evaluado una única vez.
- **Rondas faltantes = NaN**, nunca 0 (el sistema anterior hacía que un
  niño con 10 rondas pareciera fallar 22). HGB/XGBoost tratan el NaN como
  información; para LogReg/RF se imputa mediana en pipeline.
- **Desbalanceo (10.7% positivos)**: class weights / scale_pos_weight +
  selección por PR-AUC (no accuracy).
- **Umbral para screening**: máximo F2 sobre predicciones out-of-fold
  (recall pesa 4× precisión). Bandas de riesgo derivadas de recall≥0.90
  (Bajo) y precisión≥0.60 (Alto).
- **Calibración isotónica** para que la probabilidad mostrada a los padres
  sea interpretable como frecuencia real.
- **Versionado**: cada entrenamiento escribe `ml_artifacts/v<X>/` con model
  card completo (métricas, hiperparámetros, entorno, limitaciones). El
  backend verifica al cargar que `feature_columns` coincida con el código.

## Reentrenamiento futuro

1. Añade datos nuevos a `dataset/` (mismo esquema) o amplía `data.py`.
2. Sube `model_version` en `config.py`.
3. `python train.py` y revisa el model card.
4. Apunta el backend a la nueva versión (`ML_MODEL_VERSION` en config/env).
   La app móvil no cambia: el contrato de la API es estable.
