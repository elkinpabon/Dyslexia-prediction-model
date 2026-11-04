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
