# Despliegue Azure

El panel y Flask comparten un origen HTTPS en Container Apps. La imagen se
construye desde `v2.0/Dockerfile.azure` e incluye el bundle activo, `v5.3.0`, y el de
respaldo, `v5.0.0`. El flujo fija `ML_MODEL_VERSION` al desplegar.
La conexión a TiDB requiere las variables `DB_HOST`, `DB_PORT`, `DB_USER`,
`DB_PASSWORD` y `DB_NAME`, con `certs/isrgrootx1.pem` y verificación TLS.
Una base SQLite o las credenciales administrativas de desarrollo impiden el
arranque en producción.

La acción `.github/workflows/deploy-azure.yml` se ejecuta cuando un push a `main`
cambia `v2.0/web/backend`, `v2.0/web/frontend`, `v2.0/Dockerfile.azure` o
`v2.0/.dockerignore`, y también permite ejecución manual. Los cambios de la app
y del modelo solo ejecutan sus pruebas (`pruebas-app.yml` y
`pruebas-modelo.yml`) y no publican nada. Usa
OIDC de GitHub para Azure, ejecuta pruebas, construye y publica en ACR,
actualiza Container Apps y verifica `/api/health` y el panel.

El servicio responde en `https://api.dyslexiapp.online` y el panel en
`https://dyslexiapp.online`. Los dos nombres están enlazados a la misma
aplicación de contenedor, con certificados administrados por Azure, y la
dirección `*.azurecontainerapps.io` sigue activa. El DNS está en Spaceship: un
registro A de la raíz hacia la IP del entorno, un CNAME de `api` hacia el nombre
de Azure y un TXT `asuid` por cada nombre con el identificador de verificación.
La verificación del despliegue usa las variables `AZURE_APP_URL` (servicio) y
`AZURE_PANEL_URL` (panel) del repositorio.

Desde la versión 1.3.15, el origen de producción de Flutter es
`https://api.dyslexiapp.online/api`; se puede
sobrescribir con `--dart-define=API_URL=https://<dominio>/api` al compilar.
Los APK ya instalados conservan su URL anterior. Las claves incluidas en un APK o en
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

## Actualizaciones Android desde el panel

El panel **Actualizaciones Android** usa Azure Blob Storage privado. El
navegador sube directamente a `staging/` mediante un enlace temporal de
20 minutos; Flask verifica el paquete, la firma y la compilación antes
de copiarlo a `verified/`. Confirmar **Publicar** cambia la versión
ofrecida a los dispositivos; el APK se descarga desde Blob Storage, no
desde el contenedor. No se necesita una réplica encendida todo el día.

### Requisitos de Azure

1. Crear o usar una cuenta **StorageV2 Standard_LRS**, con HTTPS obligatorio
   y un contenedor **privado** (`android-updates` por defecto). La actividad
   de Blob Storage y las descargas pueden consumir la cuota o el crédito.
2. Configurar CORS **en el servicio Blob**, no solo en Flask. Autorizar
   `https://dyslexiapp.online` y conservar el origen anterior del panel,
   `https://dyslexiapp-web.agreeablerock-74ad6cd1.canadacentral.azurecontainerapps.io`,
   con el método `PUT` y las cabeceras `Content-Type` y `x-ms-blob-type`.
   Al cambiar el dominio del panel, comprobar que el preflight `OPTIONS`
   del nuevo origen devuelve HTTP 200 y `Access-Control-Allow-Origin`
   con ese origen.
3. Inyectar estas variables en Container Apps:

   | Variable | Valor |
   |---|---|
   | `APK_STORAGE_CONNECTION_STRING` | Secreto de la cuenta de almacenamiento dedicada. Se necesita una conexión con clave de cuenta para emitir enlaces SAS de blob; mantenerla en secretos de Azure. |
   | `APK_STORAGE_CONTAINER` | Nombre del contenedor privado. Opcional si es `android-updates`. |
   | `APK_SIGNER_SHA256` | Huella pública SHA-256 del **certificado de la versión instalada**, sin espacios; admite separadores `:`. No subir el keystore ni su contraseña a Azure. |

4. Para limitar consumo, configurar una regla de ciclo de vida que elimine
   objetos del prefijo `android-updates/staging/` tras un día. No aplicar
   esta regla a `verified/`, porque allí vive la versión servida.

El panel muestra un aviso si falta el almacenamiento o la huella. Estos
secretos y la regla CORS no se crean al hacer push del repositorio. La
imagen Azure incorpora `aapt` y `apksigner`. Para probar localmente se
pueden configurar `APK_AAPT` y `APK_APKSIGNER` con las rutas del SDK.

### Preparar y distribuir una versión

1. Verificar el APK instalado antes de elegir el certificado de distribución:
   `apksigner verify --print-certs APK_INSTALADO.apk`. Comparar la huella
   pública con la del APK de release. Si no es la misma, Android no puede
   actualizar esa instalación en el sitio.
2. Cuando se autorice la compilación, firmar para distribución usando
   `android/key.properties`, aumentar la compilación (`versionCode` o
   número después de `+` en `pubspec.yaml`) y generar **un APK universal**
   sin `--split-per-abi`. Debe incluir ARM de 32 y 64 bits y firma v2 o v3.
3. Subir el APK desde el panel, escribir las novedades y esperar la
   confirmación de **Borrador**. Pulsar **Publicar** cuando se quiera ofrecer
   la actualización. La API no permite publicar una compilación inferior o
   igual a la actual.
4. El primer APK que incorpora el actualizador se instala manualmente
   encima de la app, con la misma firma y un código de compilación
   superior. Desde ahí, el aviso aparece en el acceso y en inicio, y se
   puede buscar manualmente en **Acerca de**. Android solicita confirmar la
   instalación y puede pedir autorizar a DyslexiaApp como origen la primera vez.

Las pruebas usan Blob Storage simulado y no publican una versión. Para
validar el despliegue completo en un equipo Android, probar primero una
compilación firmada en un dispositivo de prueba y verificar que conserva
la sesión e historial al actualizar desde el panel.
