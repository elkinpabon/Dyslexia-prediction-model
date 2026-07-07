# Frontend — Panel de Administración

Panel React (Material-UI + Recharts) para consultar usuarios, niños y
resultados de cribado. **Todo el panel está detrás de login**: los datos
de menores nunca son públicos.

## Arranque

```bash
npm install     # requiere Node >= 16
npm start       # http://localhost:3000
npm run build   # bundle de producción en build/
```

## Configuración (`.env` del build)

```env
REACT_APP_API_URL=http://localhost:8080
REACT_APP_API_KEY=la-misma-API_KEY-del-backend
```

## Autenticación

- `src/components/Login.js` llama a `POST /api/admin/login`; el token
  firmado se guarda en `sessionStorage` (expira al cerrar la pestaña y a
  las 8 h en el servidor).
- `src/services/api.js` adjunta `X-Api-Key` + `Authorization: Bearer` a
  cada petición y redirige al login ante cualquier 401.
- Todas las rutas están envueltas en `RequireAuth` (`src/App.js`).

## Vistas

| Vista | Qué muestra |
|---|---|
| `Dashboard` | KPIs desde `/api/statistics` + distribución de resultados y de niveles de riesgo (bandas calibradas del modelo). |
| `Users` | Tabla tutor/niño (una petición de usuarios + una de niños) con diálogo de resultados por niño. |
| `Results` | Tabla de cribados con filtros por resultado y nivel de riesgo del backend, y diálogo de detalle. |

Contrato de datos: el backend serializa **snake_case**
(`risk_level`, `duration_seconds`, `activity_name`, `user_id`…).
