# DyslexiaApp · Sistema visual del panel

## Base

React 18 + Material UI 5. El tema compartido está en `src/theme.js` y se
aplica a todas las rutas, incluido el acceso. Se conserva el contrato de
`src/services/api.js`, el token de sesión y la autenticación del backend.

Se consultaron recomendaciones de UI UX Pro Max sobre legibilidad,
formularios y tablas, adaptándolas a las funcionalidades existentes.
No es necesario instalar habilidades de asistentes para ejecutar el panel.

## Dirección visual

- Logo de Android en el acceso y la navegación. Índigo para acciones y coral para alertas.
- Colores semánticos de Material UI para texto, acciones, alertas y riesgo.
- Lexend para toda la interfaz, igual que en la aplicación móvil. El panel incluye la fuente variable.
- Espaciado sobre la escala de 8 px de Material UI; márgenes adaptables.
- Iconos Material Rounded; botones y filtros con etiquetas accesibles.
- Paneles con bordes suaves, jerarquía tipográfica y sombras discretas.
- Tema claro con barra lateral blanca y sección activa resaltada.

## Interacciones

- Navegación permanente desde `md`; menú modal en pantallas menores.
- Tablas con desplazamiento horizontal propio para conservar todas las columnas.
- Búsqueda, filtros y paginación local sobre la consulta recibida del backend.
- Resultados ordenables por fecha y probabilidad.
- Vacíos explicativos; errores con reintento; carga mediante skeletons.
- Historial del tutor/niño y detalle de evaluación en diálogos.
- Fechas y duración legibles; niveles de riesgo identificados también por texto.
- Respeto de movimiento reducido, foco visible y enlace de salto al contenido.

## Verificación

```powershell
npm run build
npm test -- --watchAll=false --runInBand
```

Las pruebas de `src/components/Panel.test.js` cubren búsqueda, paginación,
filtros combinados, ordenación, detalle, historial del niño, recuperación de
errores y envío de credenciales.

El backend pagina los listados: los contadores locales y las gráficas de
distribución por nivel describen los registros cargados; los indicadores
globales proceden de `/api/statistics`.
