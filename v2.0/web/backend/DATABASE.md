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

## Inicio y diagnóstico

```powershell
python run.py
```

O ejecuta `iniciar_servicios.bat` desde la raíz del repositorio. El backend
crea las tablas ausentes, sin borrar tablas ni volver a copiar SQLite.
`GET /api/health` comprueba también la base y devuelve 503 si no puede consultarla.

```powershell
python scripts/check_database.py
python scripts/check_database.py --write-check
```

La segunda variante inserta datos ficticios en las cuatro tablas, comprueba
relaciones, JSON, fechas y precisión, y revierte la transacción. Los conteos de
filas quedan iguales. TiDB puede reservar identificadores autoincrementales
durante la prueba, aunque los registros se reviertan.

## Migrar registros de SQLite

```powershell
python scripts/migrate_sqlite_to_tidb.py --dry-run
python scripts/migrate_sqlite_to_tidb.py --apply
```

- Se recomienda detener el backend que todavía escriba en SQLite durante la copia.
- El modo predeterminado es simulación, sin escritura de datos ni creación de tablas.
- Se crea un respaldo consistente en `v2.0/.runtime/backups/` antes de aplicar.
- Se preservan claves primarias y relaciones: tutores → niños → evaluaciones → rondas.
- Los registros idénticos se omiten. Un identificador con datos distintos aborta
  la operación; no se sobrescribe ni se borra información del destino.
- La inserción y la verificación completa comparten una transacción. Si fallan,
  se revierte la copia; el SQLite original permanece disponible.
- MySQL/TiDB ejecuta el DDL fuera de esa transacción: si falla la copia, pueden
  quedar tablas nuevas vacías, pero no una copia parcial confirmada.
- Volver a ejecutar la migración no duplica datos. Las filas del destino que no
  proceden del origen se conservan.

`--source` permite elegir otro archivo SQLite. La migración es una herramienta
puntual, no un mecanismo de sincronización entre las dos bases.

## Docker y pruebas

Inyecta las variables `DB_*` mediante el entorno o el gestor de secretos del
despliegue. El certificado público se incluye en la imagen; los `.env`, bases
locales y entornos virtuales se excluyen del build.

```powershell
python -m pytest tests -q
```

Las pruebas usan exclusivamente SQLite temporal o en memoria; `TestingConfig`
no hereda la conexión, el pool ni las credenciales de TiDB. La validación remota
solo ocurre al ejecutar expresamente los scripts de diagnóstico/migración.

La autenticación administrativa mantiene su contrato. Flutter ya utiliza
cuentas y sesiones centralizadas; consulta [AUTHENTICATION.md](AUTHENTICATION.md)
para el flujo, los permisos y la migración de cuentas locales.

## Seguimiento de estudiantes

El primer flujo docente es aditivo: conserva las cuentas, perfiles y resultados
anteriores. Al arrancar, Flask crea las tablas nuevas de aulas, matrículas,
asignaciones, rondas y acceso estudiantil. No renombra ni copia las tablas
existentes. Cada aula pertenece a una cuenta docente y solo admite perfiles
de esa cuenta; no hay acceso compartido entre docentes en esta etapa.

- Una actividad asignada guarda el progreso en `learning_assignments` y
  `learning_rounds`. La entrega queda registrada aunque la inferencia esté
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
