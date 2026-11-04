# Autenticación móvil centralizada

Flutter registra y autentica las cuentas en Flask/TiDB. SQLite pasa a ser caché;
el panel administrativo mantiene un acceso independiente.

## Cuentas y sesiones

- Contraseñas protegidas con PBKDF2-HMAC-SHA256, salt aleatorio y 600.000 iteraciones.
- Tokens aleatorios de acceso (15 minutos) y renovación (30 días), por dispositivo.
  TiDB conserva únicamente sus hashes SHA-256; renovar rota ambos tokens.
- Flutter usa `flutter_secure_storage`. Las preferencias cifradas se excluyen
  del backup Android; las contraseñas no se guardan para el login de cuentas remotas.
- Logout revoca la sesión actual. Recuperar contraseña revoca todas las sesiones.
- Cada consulta privada deriva el tutor de su token, no de un ID enviado en JSON.
- La API key compartida sigue siendo necesaria, pero no sustituye el token.
- En producción, la API móvil/web debe publicarse con HTTPS.

## Endpoints

| Método | Ruta | Acceso |
|---|---|---|
| POST | `/api/auth/register` | API key; usuario, correo, nombre, edad y contraseña |
| POST | `/api/auth/login` | API key; usuario y contraseña |
| POST | `/api/auth/refresh` | API key; refresh token |
| POST | `/api/auth/logout` | Bearer móvil |
| GET / PUT / DELETE | `/api/auth/me` | Bearer móvil, solo su cuenta |
| POST | `/api/auth/password/reset/request` | API key; correo |
| POST | `/api/auth/password/reset/confirm` | API key; código y nueva contraseña |
| GET / POST | `/api/mobile/children` | Bearer móvil |
| GET / PUT / DELETE | `/api/mobile/children/<id>` | Bearer móvil propietario |
| GET | `/api/mobile/results` | Bearer móvil; `offset` y `limit` |

Evaluación y síntesis de voz requieren sesión móvil o administrativa. Los POST
antiguos `/api/users` y `/api/children` quedan reservados al administrador.
El token móvil no concede acceso a los listados administrativos.

El registro devuelve `profile`, `access_token`, `refresh_token`,
`access_expires_at` y `refresh_expires_at`. No imprimir tokens en logs.

## Instalar y migrar

El backend crea cuatro tablas adicionales al arrancar: `mobile_accounts`,
`mobile_sessions`, `mobile_password_resets` y `mobile_child_profiles`.
No elimina ni modifica los registros históricos. SQLite del móvil pasa a v7.

**No desinstales antes del primer login con la nueva versión.** Introduce el
usuario y contraseña que tenías: se intenta primero el acceso remoto y, si aún
no existe la cuenta y la contraseña local es válida, se crea una cuenta central.
Se conservan perfiles, resultados locales, progreso y pendientes, con referencias
al nuevo tutor. Los niños se sincronizan con un ID remoto separado de su ID local.

Nunca se reclaman perfiles históricos de TiDB solo por coincidir en nombre,
correo o ID: no tenían prueba de identidad. Esos registros siguen disponibles
para el administrador. Si hay conflicto con otra cuenta central no se sobrescribe
su contraseña ni se fusionan datos automáticamente.

Los nuevos perfiles y cribados remotos se recuperan desde otro dispositivo.
Las prácticas y el historial local anterior se conservan en su dispositivo.
Los perfiles antiguos sin consentimiento confirmado necesitan revisarlo antes de
sincronizar; la app conserva su copia y avisa. Sin red solo se permite usar la
caché de una sesión previamente validada; no se autentica contra SQLite.

## Recuperación por correo

Configura tus propias variables SMTP en el entorno o en `v2.0/.env.local`:
`SMTP_HOST`, `SMTP_PORT` (587), `SMTP_FROM`, `SMTP_USER`, `SMTP_PASSWORD` y
`SMTP_STARTTLS=true`. El servidor envía un código aleatorio de un solo uso,
válido durante 15 minutos. El usuario lo pega en la app para confirmar el cambio.
Conocer únicamente un correo ya no permite cambiar la contraseña.

Sin SMTP configurado, la API responde `MAIL_NOT_CONFIGURED`; no afirma haber
enviado un mensaje. No se incluyen credenciales SMTP en el repositorio.

## Verificación

`python -m pytest tests -q` comprueba aislamiento entre tutores, rotación,
revocación, eliminación y recuperación, usando SQLite aislado.
En Flutter: `flutter analyze`, `flutter test` y `flutter build apk --debug`.

Con un emulador conectado y backend activo:

```powershell
flutter test integration_test/mobile_auth_test.dart -d emulator-5554
```

La prueba nativa usa claves aisladas y cuentas ficticias que elimina al terminar.
Después ejecuta `flutter run` para volver a la app normal.
