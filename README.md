# Dyslexia Prediction Model

Sistema de **cribado orientativo de dislexia infantil** basado en machine
learning: pipeline de entrenamiento reproducible, backend de inferencia,
aplicación móvil Flutter y panel de administración web.

> El resultado del sistema es un cribado orientativo, **no un diagnóstico**.

## Versiones

| Carpeta | Estado | Descripción |
|---|---|---|
| [`v2.0/`](v2.0/README.md) | **Actual** | Rediseño completo: pipeline ML calibrado y validado (IC bootstrap, análisis de equidad con mitigación, sensibilidad al nº de rondas), backend con autenticación y panel admin con login, app Flutter con test de 32 tareas, juegos de práctica, guardado offline y consentimiento del tutor. |
| `v1.0/` | Histórica | Primera iteración (se conserva como referencia del proceso). |

## Empezar

Toda la documentación de la versión actual vive en
[`v2.0/README.md`](v2.0/README.md), con guías específicas por componente:

- Pipeline de ML y validación científica: `v2.0/ml/README.md`
- Backend (API + inferencia): `v2.0/web/backend/README.md`
- Panel de administración: `v2.0/web/frontend/README.md`

## Dataset

Entrenado con el dataset público **Dytective** (`v2.0/dataset/`,
desktop + tablet, edades 7–17). Las limitaciones de transferencia de
dominio están documentadas en el model card del bundle desplegado.
