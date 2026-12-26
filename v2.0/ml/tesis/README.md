# Programas de análisis de la memoria

Generan las tablas y figuras de resultados del trabajo de titulación a partir
del repositorio. Solo leen: no reentrenan el modelo publicado ni modifican
ningún artefacto.

| Programa | Qué produce |
|---|---|
| `informe_modelo.py` | `modelo.json` y las figuras del modelo: partición, búsqueda de hiperparámetros, predicciones fuera de pliegue, umbrales, métricas de prueba con intervalos por *bootstrap*, bandas, subgrupos, calibración y estudio de ablación |
| `medir_api.py` | `api.json`: casos de contrato del servicio, consistencia entre el modelo y la ruta de predicción, y latencia en serie y con 4, 8 y 16 solicitudes simultáneas |
| `figuras.py` | Esquemas y gráficos que se dibujan a partir de los dos archivos anteriores |
| `figura_casos_uso.py`, `figura_actividad.py` | Versión apaisada del diagrama general de casos de uso (13 casos) y del de actividad del cribado de `documentacion/diagramas` |
| `rsl/` | Revisión sistemática de literatura: programas de búsqueda y depuración, decisión de cribado de cada registro y conteos |

## Ejecución

Desde la carpeta `v2.0`, con las dependencias de
`web/backend/requirements.txt` más `matplotlib`:

```bash
python ml/tesis/informe_modelo.py
python ml/tesis/medir_api.py
python ml/tesis/figuras.py
```

Los resultados se escriben en `ml/tesis/salida/`, que no se versiona. La
carpeta `resultados/` conserva los dos archivos JSON de la ejecución de
diciembre de 2026 que respalda las cifras de la memoria.

`medir_api.py` levanta una instancia propia del servicio con `TestingConfig`
y una base SQLite en memoria. No se conecta a la base de datos remota ni al
despliegue en la nube, y sus latencias describen solo el equipo donde se
ejecuta.

`informe_modelo.py` usa la misma semilla y la misma partición que
`ml/train_mlp.py`, de modo que sus métricas coinciden con las de
`ml_artifacts/v5.0.0/model_card.json`.
