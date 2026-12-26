# Programas de análisis de la memoria

Generan las tablas y figuras de resultados del trabajo de titulación a partir
del repositorio. Solo leen: no reentrenan el modelo publicado ni modifican
ningún artefacto.

| Programa | Qué produce |
|---|---|
| `informe_cribado.py` | `cribado.json` y las figuras del modelo activo, 5.3.0: métricas de prueba con intervalos, umbrales, niveles, subgrupos, calibración, ablación y pruebas simuladas contra el servicio |
| `informe_modelo.py` | Lo mismo para la versión de respaldo, 5.0.0: `modelo.json` y las figuras del modelo: partición, búsqueda de hiperparámetros, predicciones fuera de pliegue, umbrales, métricas de prueba con intervalos por *bootstrap*, bandas, subgrupos, calibración y estudio de ablación |
| `medir_api.py` | `api.json`: casos de contrato del servicio, consistencia entre el modelo y la ruta de predicción, y latencia en serie y con 4, 8 y 16 solicitudes simultáneas |
| `figuras.py` | Esquemas y gráficos que se dibujan a partir de los dos archivos anteriores |
| `figura_casos_uso.py`, `figura_actividad.py` | Versión apaisada del diagrama general de casos de uso (13 casos) y del de actividad del cribado de `documentacion/diagramas` |
| `rsl/` | Revisión sistemática de literatura: programas de búsqueda y depuración, decisión de cribado de cada registro y conteos |

## Ejecución

Desde la carpeta `v2.0`, con las dependencias de
`web/backend/requirements.txt` más `matplotlib`:

```bash
python ml/tesis/informe_cribado.py
python ml/tesis/medir_api.py
```

Los resultados se escriben en `ml/tesis/salida/`, que no se versiona. La
carpeta `resultados/` conserva los archivos JSON de las ejecuciones de
diciembre de 2026. `cribado.json` y `api.json` respaldan las cifras de la
memoria; `modelo.json` corresponde a la versión de respaldo. La validación
anidada está en `ml/ensemble_results.json`.

`medir_api.py` levanta una instancia propia del servicio con `TestingConfig`
y una base SQLite en memoria. No se conecta a la base de datos remota ni al
despliegue en la nube, y sus latencias describen solo el equipo donde se
ejecuta.

`informe_cribado.py` usa la misma semilla y la misma partición que
`ml/train_ensemble.py`, de modo que sus métricas coinciden con las de
`ml_artifacts/v5.3.0/model_card.json`.
