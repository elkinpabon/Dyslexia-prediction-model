# Persistencia con TiDB Cloud

El backend usa SQLAlchemy con PyMySQL para conectarse a TiDB, compatible con
MySQL. La app móvil y el panel siguen usando la API; no reciben credenciales
de la base ni necesitan conectarse al puerto 4000.

## Configuración

Desde `web/backend`, instala `requirements.txt`. Copia `.env.database.example`
como `.env.database.local` y configura tus propios valores. El archivo local
está excluido tanto de Git como del contexto de Docker.

| Variable | Descripción |
|---|---|
| `DB_HOST` | Endpoint de TiDB Cloud |
| `DB_PORT` | Puerto, normalmente `4000` |
| `DB_USER` | Usuario de base de datos |
| `DB_PASSWORD` | Contraseña; no va en el código ni en la app |
| `DB_NAME` | Base existente, por ejemplo `dyslexiapp` |
| `DB_SSL_CA` | CA PEM; ruta relativa al backend o ruta absoluta |

También se admite `DATABASE_URL=mysql+pymysql://...`, que tiene prioridad sobre
las variables separadas. En una URL, los caracteres especiales de la contraseña
deben codificarse; con las variables separadas se procesan automáticamente.

Sin `DATABASE_URL` ni `DB_HOST`, se conserva SQLite local para desarrollo.
Una configuración remota incompleta falla explícitamente: no vuelve a SQLite
de manera silenciosa.

TLS es obligatorio para conexiones remotas: se verifica la cadena de confianza
y el nombre del servidor, con TLS 1.2 como mínimo. Se incluye una copia pública
de **ISRG Root X1** en `certs/isrgrootx1.pem`, procedente del certificado
proporcionado para TiDB y contrastado con su original. No contiene una clave
privada. Su huella SHA-256 es:

```text
96bcec06264976f37460779acf28c5a7cfe8a3c0aae11a8ffcee05c0bddf08c6
```

El pool verifica conexiones antes de usarlas, las recicla cada 300 segundos y
limita tiempos de conexión/lectura/escritura. Las consultas no imprimen sus
parámetros en errores de SQLAlchemy. El esquema conserva UTF-8 completo,
identificadores sensibles a mayúsculas, timestamps con microsegundos y valores
de doble precisión.

## Instalación, inicio y diagnóstico

```powershell
python scripts/instalar_esquema.py
python run.py
```

El instalador prepara TiDB sin reemplazar las tablas existentes. En desarrollo
local, el backend crea las tablas SQLite al arrancar.
`GET /api/health` comprueba también la base y devuelve 503 si no puede consultarla.

Para una instalación previa que todavía tenga `perfiles_adultos`, el corte
coordinado usa `scripts/consolidar_perfiles_adultos.py --preparar-en-mantenimiento`
antes de desplegar la nueva revisión. Después de verificar los accesos se
retira la tabla separada con `--retirar-tras-verificar-despliegue`.

```powershell
python scripts/check_database.py
python scripts/check_database.py --write-check
```

La segunda variante inserta datos ficticios en las cuatro tablas, comprueba
relaciones, JSON, fechas y precisión, y revierte la transacción. Los conteos de
filas quedan iguales. TiDB puede reservar identificadores autoincrementales
durante la prueba, aunque los registros se reviertan.

## Docker y pruebas

Inyecta las variables `DB_*` mediante el entorno o el gestor de secretos del
despliegue. El certificado público se incluye en la imagen; los `.env`, bases
locales y entornos virtuales se excluyen del build.

```powershell
python -m pytest tests -q
```

Las pruebas habituales usan SQLite temporal o en memoria. La suite de TiDB
requiere un esquema aislado configurado expresamente.

La autenticación administrativa mantiene su contrato. Flutter ya utiliza
cuentas y sesiones centralizadas; consulta [AUTHENTICATION.md](AUTHENTICATION.md)
para el flujo, los permisos y la migración de cuentas locales.

## Seguimiento de estudiantes

Cada aula pertenece a una cuenta docente y solo admite perfiles de esa cuenta.
El flujo actual de seguimiento no comparte acceso entre docentes.

- Una actividad asignada guarda el progreso en `tareas_asignadas` y
  `rondas_tarea_asignada`. La entrega queda registrada aunque la inferencia esté
  caída. Desde el seguimiento, el adulto puede volver a solicitar el resultado.
- Los códigos de cuatro dígitos se canjean una sola vez, caducan en diez
  minutos y se validan con un límite de intentos compartido por la API.
  Emitir otro código conserva la asignación e invalida el acceso anterior.
- La sesión del alumno autoriza solo las operaciones de su actividad.
  El último avance de la API puede tardar en reflejar los cambios de un
  equipo momentáneamente desconectado. El panel no muestra como recibidas
  las rondas que todavía están guardadas en el dispositivo.
- El panel conserva su acceso administrativo. **Docentes y familias** tiene
  un acceso separado con la cuenta de la app y solo muestra sus perfiles.

`tests/test_learning.py` verifica el flujo en SQLite de prueba. El diagrama
escolar en `dyslexia_app/PROPUESTA_BASE_DE_DATOS.md` describe la evolución
prevista hacia centros con membresías y varios profesores. Esta etapa
reutiliza la autorización del perfil existente.
