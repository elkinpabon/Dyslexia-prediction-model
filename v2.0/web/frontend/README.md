# Frontend - panel administrativo

Aplicación React para consultar tutores, niños, alertas y estadísticas del
sistema. El panel muestra resultados orientativos; no presenta ni administra
diagnósticos clínicos.

La interfaz usa “Con alerta” y “Sin alerta” para distinguir resultados orientativos.
Dispone de navegación adaptable, tema compartido, filtros, búsqueda, ordenación,
paginación local y estados de carga, vacío y error con reintento.

## Stack

- React 18 y React Router 6.
- Material UI 5.
- DM Sans y Fraunces, incluidas en la compilación.
- Axios.
- Create React App (`react-scripts 5.0.1`).

## Arquitectura

```mermaid
flowchart TD
    Browser[Navegador]
    Login[/login]
    Session[(sessionStorage<br/>admin_token)]
    Guard[RequireAuth]
    Layout[AdminLayout]
    Dashboard[/dashboard]
    Users[/users]
    Results[/results]
    Axios[Cliente Axios]
    API[Backend Flask /api]

    Browser --> Login
    Login -->|POST /api/admin/login| Axios
    Axios --> API
    API -->|token firmado| Session
    Session --> Guard --> Layout
    Layout --> Dashboard
    Layout --> Users
    Layout --> Results
    Dashboard --> Axios
    Users --> Axios
    Results --> Axios
```

```text
src/
├── App.js                 # Rutas, guard y layout
├── components/
│   ├── Login.js
│   ├── Dashboard.js
│   ├── Users.js
│   └── Results.js
└── services/api.js        # Base URL, API key, Bearer e interceptor 401
```

## Rutas y vistas

| Ruta | Vista | Datos utilizados |
|---|---|---|
| `/login` | Autenticación administrativa | `POST /api/admin/login` |
| `/dashboard` | KPIs y gráficas | `/api/statistics` y `/api/results` |
| `/users` | Tutores y niños | `/api/users`, `/api/children`, `/api/results` |
| `/results` | Alertas, filtros y detalle | `/api/results` |

`/` redirige a `/dashboard`. El backend serializa campos en `snake_case`, por
ejemplo `risk_level`, `duration_seconds` y `child_id`.

## Autenticación

1. `Login.js` envía las credenciales al backend.
2. El token firmado se guarda como `admin_token` en `sessionStorage`.
3. `api.js` adjunta `X-Api-Key` y `Authorization: Bearer <token>`.
4. Ante un `401`, elimina el token y redirige a `/login`.

`RequireAuth` solo comprueba la presencia local del token. La autenticación y
la expiración real se verifican en el backend. El token expira también al cerrar
la pestaña porque se usa `sessionStorage`.

## Configuración

Se recomienda Node.js 22.

```env
REACT_APP_API_URL=http://localhost:8080
REACT_APP_API_KEY=dyslexia-dev-key
```

`REACT_APP_API_URL` debe ser el origen sin `/api`. El valor predeterminado es
`http://localhost:8080`. Puedes copiar `.env.example` a `.env.local`.

Las variables `REACT_APP_*` se incorporan al bundle durante la compilación y
son visibles en el navegador. La API key no debe tratarse como un secreto de
administrador; el control adicional es el token Bearer.

## Ejecución

```powershell
npm install
$env:REACT_APP_API_URL = "http://localhost:8080"
$env:REACT_APP_API_KEY = "dyslexia-dev-key"
npm start
```

Panel: `http://localhost:3000`.

## Build

```powershell
$env:REACT_APP_API_URL = "https://backend.example.com"
$env:REACT_APP_API_KEY = "<api-key>"
npm run build
```

El resultado se genera en `build/`. El repositorio no incluye un servidor ni
una configuración de hosting; el hosting debe soportar fallback SPA hacia
`index.html`.

## Comportamiento y límites

- Los KPIs del dashboard son globales, pero las gráficas se calculan con el
  listado de resultados recibido.
- Los endpoints generales devuelven 200 registros por defecto.
- La paginación es local sobre los registros recibidos. Las tablas y gráficas
  pueden ser parciales cuando el backend contiene más registros que el límite.
- La vista de usuarios cruza tutores y niños en memoria.
- La vista de resultados filtra localmente y muestra el JSON de detalles.
- Los niveles y colores de riesgo se basan en el `risk_level` del backend.

## Pruebas

```powershell
npm test -- --watchAll=false
```

Las pruebas de `src/components/Panel.test.js` cubren autenticación, filtros,
ordenación, paginación, historial y recuperación de errores. El sistema visual
se documenta en `DESIGN_SYSTEM.md` y se configura en `src/theme.js`.
