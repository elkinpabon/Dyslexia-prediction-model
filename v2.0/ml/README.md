# Pipeline de ML - alerta temprana de riesgo de dislexia

Pipeline reproducible para entrenar y validar el modelo que genera la alerta
orientativa. El modelo no diagnostica dislexia: identifica patrones que pueden
justificar una evaluación posterior por un especialista.

## Arquitectura

```mermaid
flowchart TD
    D1[Dyt-desktop.csv]
    D2[Dyt-tablet.csv]
    Load[data.py<br/>codificación + limpieza + Platform]
    FE[ml_core/features.py<br/>31 features agregadas]
    Split[Split estratificado 80/20]
    Search[RandomizedSearchCV<br/>4 candidatos · 5 folds · PR-AUC]
    Cal[Calibración isotónica]
    OOF[Predicciones out-of-fold]
    Threshold[Umbral F2 + bandas de riesgo]
    Fit[Ajuste final sobre train]
    Holdout[Evaluación en holdout]
    Export[Bundle versionado]
    Validate[validate.py<br/>bootstrap + subgrupos + rondas]
    Fair[fairness.py<br/>umbrales por Nativelang]

    D1 --> Load
    D2 --> Load
    Load --> FE --> Split
    Split --> Search --> Cal
    Cal --> OOF --> Threshold
    Cal --> Fit --> Holdout --> Export
    Threshold --> Export
    Export --> Validate
    Export --> Fair
    Fair -->|actualiza model_card.json| Export
```

## Estructura

| Archivo | Responsabilidad |
|---|---|
| `config.py` | Versión, rutas, semillas y parámetros del experimento |
| `data.py` | Carga y limpieza de los CSV Dytective |
| `train.py` | Comparación, calibración, evaluación y exportación |
| `evaluate.py` | Sanity check del bundle sobre el dataset completo |
| `validate.py` | Bootstrap, subgrupos, sensibilidad por rondas y figuras |
| `fairness.py` | Umbrales por lengua nativa y actualización del model card |
| `tests/` | Contrato de features, esquema e inferencia |
| `../web/backend/ml_core/` | Features, validación e inferencia compartidas con producción |

## Datos y features

`data.py` lee `Dyt-desktop.csv` y `Dyt-tablet.csv` con separador `;`, codifica
las variables categóricas, añade `Platform`, elimina filas sin etiqueta y
duplicados exactos.

Las columnas crudas de las rondas no llegan directamente al clasificador.
`web/backend/ml_core/features.py` genera 31 features finales:

- demografía y plataforma: género, lengua nativa, otro idioma, edad y origen;
- rondas completadas y desempeño global;
- medias, desviaciones y percentiles de accuracy y missrate;
- tendencia, mitades y tercios de la prueba;
- consistencia y concentración de errores;
- mejor, peor, perfectas y rondas de bajo desempeño.

Las features posicionales específicas de Dytective se excluyen porque las
tareas móviles son análogas, no idénticas. Compartir el mismo código de features
reduce el skew entre entrenamiento e inferencia, pero no demuestra equivalencia
psicométrica entre ambos instrumentos.

## Entrenamiento

1. Split estratificado 80/20 con semilla `42`.
2. `RandomizedSearchCV`, 20 iteraciones y 5 folds estratificados.
3. Comparación por PR-AUC de Logistic Regression, Random Forest,
   HistGradientBoosting y XGBoost.
4. Calibración isotónica del modelo ganador.
5. Predicciones out-of-fold para seleccionar umbral F2 y bandas.
6. Ajuste final sobre train y evaluación sobre el holdout.
7. Exportación de `pipeline.joblib` y `model_card.json`.

La imputación y el escalado, cuando corresponden, viven dentro de los pipelines
y se ajustan únicamente con los folds de entrenamiento.

## Bundle actual

Ruta: `../web/backend/ml_artifacts/v4.2.0/`.

| Propiedad | Valor |
|---|---:|
| Modelo | HistGradientBoosting calibrado isotónicamente |
| Muestras | 5.039 |
| Train / holdout | 4.031 / 1.008 |
| Prevalencia positiva | 10,72 % |
| Features finales | 31 |
| Umbral global | 0,1044 |
| ROC-AUC holdout | 0,7312 |
| PR-AUC holdout | 0,2814 |
| Sensibilidad con umbral global | 0,6759 |
| Especificidad con umbral global | 0,7144 |
| Precisión con umbral global | 0,2212 |

`fairness.py` agrega umbrales de `0,1525` para lengua nativa y `0,0562` para
lengua no nativa. Esta intervención reduce la brecha de sensibilidad; no debe
describirse como paridad o igualdad conseguida.

## Ejecución

No existe todavía un `requirements.txt` exclusivo de ML. Desde `ml/`:

```powershell
python -m pip install -r ..\web\backend\requirements.txt
python -m pip install pytest matplotlib
python train.py
python evaluate.py
python validate.py
python fairness.py
python -m pytest tests -q
```

El orden es relevante: `fairness.py` modifica el `model_card.json` exportado por
`train.py`. `evaluate.py` evalúa el bundle sobre el dataset completo y sirve
como comprobación técnica, no como una estimación independiente de
generalización.

## Artefactos

```text
web/backend/ml_artifacts/v4.2.0/
├── pipeline.joblib
├── model_card.json
└── validation/
    ├── validation_report.json
    ├── calibracion.png
    ├── precision_recall.png
    ├── matriz_confusion.png
    ├── equidad_subgrupos.png
    ├── equidad_mitigada.png
    └── sensibilidad_rondas.png
```

El reporte principal usa el umbral global. La figura de equidad mitigada se
genera después al ejecutar `fairness.py`.

## Interpretación y alcance

La probabilidad es una estimación del modelo sobre el dominio de entrenamiento.
Una alerta positiva significa “se recomienda evaluación especializada”, no
“el niño tiene dislexia”. Una alerta negativa tampoco descarta la condición.

Las métricas publicadas corresponden al holdout Dytective. Antes de atribuirlas
a la aplicación se necesita una validación prospectiva con las 32 tareas
móviles y un estándar de referencia profesional independiente.

La población de entrenamiento tiene entre 7 y 17 años. Una salida para edades
fuera de ese intervalo es una extrapolación y no cuenta con el mismo respaldo,
aunque el backend acepte técnicamente edades de 3 a 25 y emita una advertencia.

## Limitaciones metodológicas

- El holdout procede de la misma fuente general que el entrenamiento.
- No hay identificador para separar posibles observaciones repetidas por niño.
- `Nativelang` es la feature con mayor importancia y puede actuar como proxy de
  prevalencia, plataforma o selección muestral.
- La selección de hiperparámetros y la generación OOF no son una CV anidada.
- El análisis histórico de rondas parciales comienza en 8 y mostró sensibilidad
  insuficiente; el contrato desplegado exige exactamente 32 rondas.
- Falta validación externa y prospectiva de la aplicación.

## Reentrenamiento

1. Documentar y versionar los nuevos datos.
2. Actualizar `model_version` en `config.py`.
3. Ejecutar entrenamiento, evaluación, validación y fairness en ese orden.
4. Revisar métricas globales, subgrupos, calibración y limitaciones.
5. Configurar `ML_MODEL_VERSION` del backend con la nueva versión.
