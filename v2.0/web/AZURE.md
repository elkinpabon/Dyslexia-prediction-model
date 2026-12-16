# Despliegue Azure

El panel y Flask comparten un origen HTTPS en Container Apps. La imagen se
construye desde `v2.0/Dockerfile.azure` e incluye solo el bundle `v5.0.0`.
La conexión a TiDB requiere las variables `DB_HOST`, `DB_PORT`, `DB_USER`,
`DB_PASSWORD` y `DB_NAME`, con `certs/isrgrootx1.pem` y verificación TLS.
Una base SQLite o las credenciales administrativas de desarrollo impiden el
arranque en producción.

La acción `.github/workflows/deploy-azure.yml` se ejecuta en pushes a `main`
que afectan al panel o al backend y también permite ejecución manual. Usa
OIDC de GitHub para Azure, ejecuta pruebas, construye y publica en ACR,
actualiza Container Apps y verifica `/api/health` y el panel.

El origen de producción de Flutter debe configurarse con
`--dart-define=API_URL=https://<dominio>/api` al compilar el APK. Los APK ya
instalados conservan su URL anterior. Las claves incluidas en un APK o en
JavaScript son públicas: `X-Api-Key` no es una barrera de seguridad por sí
sola. Los datos de menores requieren sesión móvil o token de administrador.

`FLASK_ENV=production`, las credenciales de TiDB, `SECRET_KEY`,
`ADMIN_USERNAME`, `ADMIN_PASSWORD` y `ELEVENLABS_API_KEY` se configuran en
Container Apps, nunca en el repositorio. La cuenta de administrador creada
para el despliegue inicial está en el archivo local excluido `.env.azure.local`.

La escala a cero reduce el consumo, pero puede causar arranques en frío. ACR,
red, uso por encima de cuotas gratuitas y ElevenLabs pueden generar costes;
revisar Azure Cost Management. El modelo es de cribado experimental, no es
un diagnóstico ni está validado con las actividades móviles.
