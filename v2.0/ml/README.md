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
| `tesis/` | Programas que generan las tablas y figuras de resultados de la memoria |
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

## Variante de mayor sensibilidad (v5.1.0)

`python ml/tune_screening_recall.py` conserva los pesos de v5.0.0 y elige el
mayor umbral con sensibilidad ≥80 % en predicciones fuera de fold del desarrollo.
El umbral pasa de 0,1201 a 0,07575. En el holdout histórico: 83/108 positivos
detectados frente a 69/108 y 299 falsas alertas frente a 227. En tablet de
7–12 años: 18/28 frente a 17/28 y 71 falsas alertas frente a 54. La versión es
opcional: iniciar el backend con `ML_MODEL_VERSION=5.1.0` para evaluarla. El
ajuste modifica la decisión binaria, no la probabilidad ni la discriminación.

## Red neuronal (v5.0.0)

`train_mlp.py` entrena un perceptrón multicapa de scikit-learn con las mismas
31 características y la misma partición Dytective (semilla 42) que la referencia.
El pipeline aplica imputación por mediana, escalado estándar y ponderación
inversa a la frecuencia de cada clase al entrenar la red. Busca hiperparámetros
por precisión promedio (`average_precision`) y calibra con una sigmoide sin
ponderación. Los umbrales se eligen con predicciones fuera de fold de una
validación cruzada anidada, sin ajustar nada en el conjunto de prueba.

Desde `v2.0/`, en el mismo entorno Python del backend (usa las versiones de
`web/backend/requirements.txt` para poder cargar el modelo de referencia):

```powershell
python ml/train_mlp.py
```

Exporta `pipeline.joblib` y `model_card.json` en `web/backend/ml_artifacts/v5.0.0/`.
La ficha contiene las matrices de confusión, las métricas comparativas bajo
umbral global y el desglose de la red por lengua nativa. La red usa un umbral
global propio; no hereda los umbrales por grupo del modelo de referencia.

Resultados en las mismas 1.008 muestras de prueba (108 positivas), usando el
umbral global de cada modelo:

| Métrica | HistGradientBoosting | Red neuronal |
|---|---:|---:|
| Exactitud | 71,0 % | 73,6 % |
| Precisión | 22,1 % | 23,3 % |
| Sensibilidad | 67,6 % | 63,9 % |
| Especificidad | 71,4 % | 74,8 % |
| F1 | 0,333 | 0,342 |
| F2 | 0,479 | 0,474 |
| ROC-AUC | 0,731 | 0,768 |
| PR-AUC (precisión promedio) | 0,281 | 0,310 |
| Verdaderos negativos / falsos positivos | 643 / 257 | 673 / 227 |
| Falsos negativos / verdaderos positivos | 35 / 73 | 39 / 69 |

La arquitectura seleccionada tiene dos capas ocultas de 32 y 16 neuronas. La red
redujo falsas alertas, pero dejó sin detectar cuatro positivos más. La
sensibilidad de la red fue 70,9 % con lengua nativa y 36,4 % sin ella (solo 22
positivos en este último grupo). Estos son resultados internos en Dytective,
no una validación de las actividades de la app con niños.

`python ml/audit_mlp.py --tablet` reproduce el desglose en los 272 registros
Dytective de tablet del holdout, sin ajustar el modelo ni sus umbrales. De 32
positivos, la red detectó 18 y omitió 14 (56,3 % de sensibilidad); emitió 56
falsas alertas (24,3 % de precisión). Es el subconjunto más próximo al formato
de aplicación, pero son tareas Dytective, no las 32 tareas móviles propias.

### Auditoría del objetivo de precisión ≥80 % sin falsas alertas

`python ml/audit_mlp.py` recorre los umbrales de la red ya entrenada, excluyendo
el caso de no generar ninguna alerta. En las mismas 1.008 muestras Dytective:

| Condición exploratoria | Positivos detectados (de 108) | Falsas alertas | Positivos no detectados |
|---|---:|---:|---:|
| Al menos 80 % de precisión, maximizando sensibilidad | 7 | 1 | 101 |
| Al menos 80 % de precisión y cero falsas alertas | 5 | 0 | 103 |

La segunda fila equivale a 100 % de precisión observada en **solo cinco alertas**
y 4,6 % de sensibilidad. Es una exploración retrospectiva sobre un conjunto ya
usado, no una selección de umbral ni una garantía en pacientes nuevos. No se
cambió el umbral operativo a partir de esta auditoría. Antes de habilitar la red
para uso real, se necesita fijar también una sensibilidad mínima, seleccionar
el umbral sin usar el conjunto final y validarlo con datos independientes de
la prueba en tablet.

`python ml/experiment_mlp_precision.py` compara dos variantes neuronales con
la receta de referencia usando solo las 4.031 muestras de desarrollo. En cada
uno de los cinco folds externos, el modelo y el umbral se ajustan en muestras
distintas, y se evalúan en un tercer subconjunto. Para fijar un umbral se
exigen al menos cinco alertas en su subconjunto de ajuste; si no se encuentra,
ese fold no emite alertas. El informe no cuenta la ausencia de alertas como
precisión perfecta. El experimento no vuelve a usar el holdout de 1.008 casos
ni cambia el modelo activo.

Resultados del experimento (432 positivos en desarrollo):

| Variante | Precisión promedio en CV | Precisión con umbral objetivo ≥80 % | Positivos detectados | Falsas alertas |
|---|---:|---:|---:|---:|
| Receta de referencia | 0,275 | 66,7 % | 8 | 4 |
| MLP con `tanh` | 0,261 | 22,2 % | 2 | 7 |
| Ensamble de tres MLP | 0,305 | No definida: sin alertas | 0 | 0 |

El umbral objetivo solo pudo fijarse en uno de los cinco folds en las dos
primeras variantes; en el ensamble no pudo fijarse en ninguno. Al exigir
también cero falsas alertas, ninguna variante encontró un umbral con al
menos cinco alertas en los datos de ajuste. La precisión promedio (PR-AUC
reportada como `average_precision`) resume el orden de las predicciones y no
equivale a la precisión a un umbral operativo. No se promovió ninguna variante.

### Comparación enfocada en tablet

`python ml/experiment_tablet_mlp.py` compara siete variantes en los 1.123
registros Dytective de tablet de la partición de desarrollo (116 positivos).
El ajuste de pesos, la elección de umbral y la evaluación por fold usan filas
distintas. Se selecciona el umbral de mayor precisión entre los que alcanzan
60 % de sensibilidad en su subconjunto de ajuste; este valor es exploratorio
y no se exige retrospectivamente en el fold de evaluación.

| Variante | Precisión | Sensibilidad | VP / FP / FN |
|---|---:|---:|---:|
| Entrenamiento combinado, 31 variables | 23,7 % | 52,6 % | 61 / 196 / 55 |
| Sin conteo de rondas | 24,1 % | 56,0 % | 65 / 205 / 51 |
| Sin género ni variables de idioma | 23,8 % | 57,8 % | 67 / 214 / 49 |
| Sin conteo, género ni variables de idioma | 28,6 % | 56,0 % | 65 / 162 / 51 |
| Variables compactas, entrenamiento combinado | 15,1 % | 50,9 % | 59 / 333 / 57 |
| Variables compactas, entrenamiento solo tablet | 13,4 % | 57,8 % | 67 / 432 / 49 |
| Variables por posición, solo para Dytective | 18,1 % | 65,5 % | 76 / 345 / 40 |

Ninguno de los 1.395 registros Dytective de tablet tiene intentos en las 32
rondas. El protocolo de la app sí puede producirlos. También hay pocos casos
positivos sin lengua nativa en el origen tablet (3 de 51 registros), por lo que
no se puede acreditar rendimiento estable en ese subgrupo con estos datos.

`python ml/experiment_tablet_mlp.py --historical-holdout` confirma que, en los
272 registros históricos de prueba de tablet, la variante con mayor precisión
en desarrollo emitió 43 falsas alertas frente a 56 de v5.0.0, pero detectó
17 de 32 positivos frente a 18. Su precisión fue 28,3 % y su sensibilidad
53,1 %. No se promovió: la mejora en precisión no basta y este conjunto,
consultado previamente, no constituye una validación externa independiente.

El backend del prototipo carga la red `5.0.0` por defecto con el mismo contrato
de 32 rondas. Reinicia Flask y verifica `model_version` en `/api/health`; si
hay una configuración previa de `ML_MODEL_VERSION=4.2.0`, retírala o cámbiala a
`5.0.0`. No es una habilitación para uso clínico.

No ejecutes `fairness.py` para este bundle: ese script reentrena sin pasar los
pesos de clase que usa la red. Para ensayar umbrales por subgrupo en la red,
hay que estimarlos con su propio protocolo de entrenamiento ponderado.

## Candidato v6.0.0 para el cribado real

### Qué muestran los datos públicos

[Rello et al. (PLOS ONE, 2020)](https://doi.org/10.1371/journal.pone.0241687)
publicaron más del 80 % de **sensibilidad** en escritorio y más del 78 % de
sensibilidad en tablet para el grupo de 12 años en adelante. No son cifras
de precisión de las alertas de esta app. Sus pruebas de tablet tienen 19, 27
o 31 preguntas según la edad. El [dataset de Rauschenberger et
al.](https://doi.org/10.3389/fcomp.2021.628634) también proviene de otro juego,
por lo que no se usa como validación de las 32 actividades Flutter.

`python ml/benchmark_dytective_transfer.py` entrena dos ensambles de redes
solo con registros Dytective de escritorio de 7 a 12 años (2.124 para ajuste,
709 para selección de umbral). Usa 1.065 registros de tablet únicamente para
evaluar este experimento, sin ajustar el modelo ni el umbral en esa plataforma.
Los registros de tablet ya se han usado en otros experimentos del repositorio:
este es un benchmark de traslado de plataforma, no una nueva cohorte clínica.

| Representación | Precisión en tablet | Sensibilidad en tablet | VP / FP / FN |
|---|---:|---:|---:|
| Métricas agregadas disponibles en el cribado | 18,9 % | 51,5 % | 69 / 296 / 65 |
| Preguntas compartidas por los grupos de edad de Dytective | 12,8 % | 60,4 % | 81 / 552 / 53 |

Ninguno se exportó para la app. El segundo experimento usa preguntas de
Dytective por posición y no puede trasladarse al protocolo de Flutter.

### Experimento por habilidades y reproducción de registros en la API

`python ml/benchmark_skill_groups.py` entrena con 633 registros Dytective de
tablet (7–12 años), fija el umbral con otros 212 y evalúa en 220 registros de
la partición histórica. Resume seis grupos de tareas por proporción de
aciertos. La correspondencia propuesta entre habilidades de Dytective y de
Flutter no implica equivalencia psicométrica. En los mismos 220 registros,
la variante detectó 18/28 positivos con 61 falsas alertas (precisión 22,8 %);
v5.0.0 detectó 17/28 con 54 falsas alertas (precisión 23,9 %).

`python ml/replay_tablet_api.py` reproduce estos 220 registros mediante el
cliente de pruebas autenticado de Flask y `/api/predict`, sin persistencia.
Las tareas sin datos no cuentan como errores: se representan sin intentos.
Las 220 decisiones y probabilidades (a la precisión de la API) coincidieron con
la inferencia directa de v5.0.0. Verifica el transporte y procesamiento, no
la validez del instrumento móvil con participantes nuevos.

### Entrenamiento con las actividades de la app

`train_mobile_mlp.py` ajusta una red con las 32 rondas de la app y etiquetas
profesionales independientes. Requiere dos cohortes reales y separadas:
desarrollo y validación externa. En desarrollo separa el entrenamiento, la
calibración y la selección del umbral. La cohorte externa se usa únicamente
para evaluar el umbral ya fijado; si no supera el criterio, no exporta. No se
debe reutilizar esa cohorte para ajustar y volver a certificar el candidato.

Cada archivo es JSONL, un registro por participante, con estos campos:

- `participant_id`: código seudónimo estable entre cohortes, sin datos de identidad.
- `protocol_version`: versión de las 32 actividades y su puntuación.
- `reference_label`: `1` si la evaluación profesional confirma dislexia y `0`
  si la descarta; no usar como etiqueta la predicción de la app ni incluir
  casos con resultado de referencia incierto.
- `screening`: `user` con `age` (7 a 12 años), `gender`, `native_lang` y
  `other_lang`; `activities` con un único objeto `name: screening_test` y
  `rounds` con 32 objetos ordenados con `clicks`, `hits` y `misses`.

Mantener los archivos fuera del repositorio, con los permisos y el
consentimiento correspondientes. La cohorte externa debe representar a la
población de uso; no se debe balancear artificialmente, porque la precisión
depende de la prevalencia. La independencia de la evaluación profesional y
la representatividad de la muestra se deben verificar fuera del script.

```powershell
python ml/train_mobile_mlp.py --development C:\datos-privados\desarrollo.jsonl --external C:\datos-privados\externo.jsonl --protocol cribado-32-v1 --min-recall 0.60 --output C:\modelos\v6.0.0
```

`0.60` es solo un ejemplo: fijar previamente la sensibilidad mínima con el
equipo responsable. Para exportar deben observarse cero falsos positivos y
los límites inferiores de confianza de precisión y sensibilidad deben
alcanzar 80 % y el mínimo registrado, respectivamente. Superar ese control no
garantiza cero errores futuros ni autoriza uso clínico o despliegue automático.
En el repositorio no están las cohortes requeridas; los tests sintéticos solo
verifican el funcionamiento del entrenamiento, el rechazo y la carga en Flask.

## Bundle de referencia histórico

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
fuera de ese intervalo es una extrapolación y no cuenta con el mismo respaldo.
La aplicación se dirige a niños de 7 a 12 años y el backend rechaza otras edades.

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
