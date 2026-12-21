# Reestructuración de la base de datos de DyslexiaApp

**Recomendación:** mantener TiDB como fuente central y evolucionar el esquema en el mismo proveedor. El cambio principal es separar **quién tiene permiso**, **a qué alumno se refiere el dato**, **qué actividad ocurrió** y **qué resultado se calculó**. SQLite sigue sirviendo para guardar temporalmente lo capturado en el dispositivo y consultar la caché.

## 1. Auditoría del esquema actual

Inspección de metadatos de producción en **TiDB Cloud Serverless v8.5.3**, el 20 de diciembre de 2026, mediante consultas de solo lectura. Complementada con el código de los [modelos](../web/backend/app/models/) y los [endpoints móviles](../web/backend/app/routes/mobile.py).

| Hallazgo | Riesgo o limitación | Prioridad |
|---|---|---|
| `children.user_id`, `mobile_child_profiles.owner_id` y `test_results.user_id` expresan titularidad en lugares distintos. Las claves foráneas comprueban que los registros existen, pero no que se corresponden entre sí. | Un cambio de titular o una escritura por una vía distinta puede causar inconsistencias. El diseño tampoco permite dar acceso temporal a otro docente sin duplicar perfiles. | Alta |
| `mobile_child_profiles.consent` solo guarda un booleano. La aceptación de términos se solicita en Flutter y no se registra en el servidor. | No hay constancia de versión, finalidad, fecha, representante ni revocación. | Alta |
| `test_results` exige campos de predicción. `activity_rounds` depende de ese resultado. El endpoint móvil persiste después de ejecutar el modelo. | Si la evaluación falla, las respuestas no quedan registradas en TiDB; dependen de la cola local. Si se confirma la escritura pero se pierde la respuesta HTTP, un reintento puede volver a crear el resultado. | Alta |
| No hay una restricción única por resultado y número de ronda. El backend actual construye el detalle persistido a partir del primer bloque de actividades. | El formato móvil de un bloque funciona, pero no conviene extrapolarlo a sesiones con varios bloques ni asumir que un historial incompleto se puede reconstruir. | Alta |
| `children` admite simultáneamente edad y fecha de nacimiento. Parte del contexto histórico se guarda en `test_results.details`. | Los datos pueden divergir y algunos valores históricos no siempre se pueden recuperar. | Media |
| El panel usa una identidad administrativa única y el historial móvil se lista por titular con `OFFSET`. El esquema tiene índices básicos de claves foráneas, sin un índice compuesto para la consulta propuesta de historial por alumno y fecha. | Difícil atribuir accesos a personas concretas o dar permisos por centro. La paginación puede repetir u omitir filas a medida que cambia el conjunto. | Alta para accesos; media para paginación |

**Muestra de integridad en producción:** ocho tablas (`users`, `children`, `test_results`, `activity_rounds`, `mobile_accounts`, `mobile_sessions`, `mobile_password_resets`, `mobile_child_profiles`). Las consultas agregadas devolvieron **0** divergencias de titular en perfiles, **0** divergencias de titular en resultados vinculados a un alumno, **0** resultados sin alumno y **0** grupos con números de ronda duplicados. Es una comprobación puntual; no acredita que no haya sesiones completas duplicadas ni valida todos los datos históricos.

## 2. Modelo lógico propuesto

**[Ver el diagrama físico completo (SVG)](DIAGRAMA_MER.svg) · [Abrir la fuente editable (DBML)](DIAGRAMA_MER.dbml).**

El diagrama contiene 20 tablas, 162 columnas y 29 relaciones. Cada tabla muestra sus columnas, tipos SQL, si admiten nulos, claves y restricciones únicas. Usa nombres en español; las referencias inglesas de este documento se conservan para identificar las tablas actuales y los nombres de trabajo de la primera propuesta. En la fuente editable están los índices y el orden exacto de las columnas que forman cada clave compuesta.

**CP**: clave primaria. **CF**: clave foránea. **U**: valor único. **AI**: autoincremental. La punta en forma de pata de cuervo indica «muchos»; la barra indica «uno» y el círculo indica que la relación es opcional.

La relación entre autorización y sesión admite ausencia **solo para registros históricos** con evidencia incompleta. Una sesión nueva requiere una autorización aplicable. En auditoría, un evento automático puede no tener cuenta como actor.

### A. Identidades, centros y permisos

| Tabla | Claves y relaciones | Función |
|---|---|---|
| `accounts` | `id` PK; `username_key` y `email_key` únicos si están presentes | Identidad individual. Nombre visible, credenciales, estado y verificación de contacto. La identidad no es «docente» o «tutor» globalmente. Al migrar, conservar las credenciales existentes y el ID de las cuentas móviles. |
| `mobile_sessions`, `mobile_password_resets` | `account_id` FK a `accounts` | Conservar el propósito de las tablas actuales. No almacenar contraseñas ni tokens de sesión o recuperación en claro. |
| `workspaces` | `id` PK, `kind = personal / school`, `name`, `status` | Límite de acceso y propiedad. Una cuenta familiar recibe un espacio personal; un centro tiene su propio espacio. Un alumno pertenece a uno solo. No emparejar alumnos entre centros por nombre o fecha de nacimiento. |
| `workspace_memberships` | PK `(workspace_id, account_id)`; FK a espacio y cuenta | Rol en ese espacio, estado, alta y baja. Un docente puede pertenecer a dos centros con permisos distintos. Una cuenta con membresía desactivada pierde acceso sin borrar sus actuaciones históricas. |
| `students` | PK `(workspace_id, id)` | Perfil del alumno. Usar nombre de uso o alias, datos necesarios para las actividades, y una sola fuente de edad: fecha de nacimiento opcional **o** años declarados con fecha de registro. Si la edad declarada se desactualiza, pedir confirmación; no deducir un cumpleaños. |
| `classrooms` | PK `(workspace_id, id)` | Aula o grupo del centro. |
| `classroom_enrollments` | FK compuestas a `classrooms` y `students`; PK `(workspace_id, classroom_id, student_id, started_at)` | Historial de altas y bajas por grupo. El aula organiza la lista; pertenecer a un aula no concede por sí solo acceso a resultados. |
| `student_access_grants` | FK compuestas a `students` y `workspace_memberships`; PK `(workspace_id, student_id, account_id, permission)` | Accesos explícitos a un alumno, por ejemplo `manage_profile`, `run_activity` o `read_results`. Vigencia, quién asignó el permiso y revocación. Puede asignarse en lote a docentes de un grupo sin heredar permisos implícitos. |

**Regla de acceso:** comprobar en Flask la membresía activa, el rol y el permiso concreto en el alumno cada vez que se consulten datos o se registren actividades. El espacio no se deduce de un nombre enviado por el móvil. Un administrador del centro puede gestionar altas y permisos sin recibir automáticamente acceso a todos los informes. La gestión del servicio debe usar cuentas individuales con permisos separados de los del centro.

### B. Términos y autorización

| Tabla | Claves y relaciones | Qué acredita |
|---|---|---|
| `legal_document_versions` | `id` PK; `UNIQUE(document_kind, version)` | Versión publicada e inmutable del texto aplicable, con fecha de publicación. |
| `account_terms_acceptances` | PK `(account_id, document_version_id)`; FK a cuenta y versión | Quién aceptó los términos y cuándo. Debe registrarse desde el servidor, junto con el alta o la nueva aceptación. |
| `student_authorizations` | PK `(workspace_id, student_id, id)`; FK al alumno, versión del aviso y membresía que lo registró | Finalidad (`practice`, `screening` u otra aprobada), vigencia, tipo de representante, referencia a evidencia cuando proceda y revocación con fecha y actor. El docente que registra la autorización puede ser distinto de quien la concede. |

**Regla de vigencia:** la aceptación de términos de la cuenta y el permiso del docente no sustituyen una autorización del alumno. Cada nueva sesión captura la referencia a la autorización aplicable. Si se retira, se bloquean nuevos tratamientos para esa finalidad y se resuelven los pendientes según la política del centro. El booleano histórico se conserva como antecedente de origen; **no se convierte en una autorización vigente ni se inventa una fecha**. La política debe definir qué otras bases o autorizaciones aplican antes de usar datos reales.

### C. Actividades, rondas y resultados

| Tabla | Claves y relaciones | Campos o invariantes principales |
|---|---|---|
| `activity_versions` | `id` PK; `UNIQUE(activity_code, version)` | Define cribado o práctica, las tareas y rondas esperadas y la versión del protocolo. Una versión publicada no se altera. El cribado actual tiene 32 rondas; otros protocolos pueden declarar otra cantidad. |
| `activity_sessions` | PK `(workspace_id, id)`; FK compuestas al alumno, a la membresía supervisora y a la autorización del mismo alumno; FK a la versión de actividad; `UNIQUE(workspace_id, client_session_id)` | Intento registrado. Fechas de inicio, fin y recepción, edad efectiva al realizarlo, contexto demográfico mínimo realmente usado y estado de captura. El ID de cliente se genera y persiste antes del primer envío, y viaja con cada reintento. |
| `session_rounds` | PK `(workspace_id, session_id, ordinal)`; FK compuesta a la sesión | Una fila por ronda entregada. Identificador de tarea, aciertos, errores, toques, puntuación y tiempos en milisegundos, cuando estén disponibles. Los totales se derivan; no se rellenan tiempos desconocidos con ceros. |
| `screening_jobs` | PK/FK `(workspace_id, session_id)` | Trabajo durable de evaluación para sesiones de cribado. Estado, intentos técnicos, siguiente reintento y vencimiento de la reserva de trabajo. No se crea para juegos. |
| `model_releases` | `id` PK; `UNIQUE(model_code, version)` | Identifica el artefacto y sus metadatos publicados. La sesión existe incluso si el modelo no está disponible. |
| `screening_results` | PK/FK `(workspace_id, session_id)`; FK a `model_releases` | Un resultado publicado por cribado. Puntuación, escala, umbral aplicado, nivel de riesgo, recomendación versionada y fecha de evaluación. Conserva la interpretación orientativa; no se guarda como diagnóstico. |
| `audit_events` | `id` PK; índice `(workspace_id, occurred_at, id)` | Auditoría de altas, accesos relevantes a resultados, exportaciones, cambios de permisos, revocaciones y borrados. Actor, acción, identificador de objeto, fecha y resultado. Sin nombres de alumnos, notas, contraseñas o respuestas. Acceso restringido y conservación definida. |

### Cómo se escribe un cribado

1. La app prepara un `client_session_id` y conserva localmente las rondas hasta recibir confirmación del servidor.
2. Una transacción valida el acceso y la autorización; guarda la sesión, todas las rondas y el trabajo de evaluación. Confirma solo si queda todo registrado. Si el modelo está caído, el cribado queda pendiente en TiDB.
3. Si se repite la misma solicitud, se devuelve el ID y el estado existentes sin crear otro cribado. El mismo ID con contenido distinto devuelve un conflicto. La clave única resuelve también los envíos concurrentes; la API vuelve a comprobar permisos antes de devolver el registro.
4. El evaluador toma el trabajo, verifica las condiciones aplicables y procesa las rondas guardadas. Guarda el resultado y marca el trabajo completo en la misma transacción. El modelo activo no se reemplaza por este cambio. Los juegos guardan su historial sin trabajo ni predicción.

## 3. Integridad, consultas y retención

- **Aislamiento físico en las relaciones:** todas las referencias a entidades del centro incluyen `workspace_id`. Un resultado no puede referirse a un alumno, supervisor o autorización de otro espacio mediante una combinación de IDs que exista por separado. El acceso a lecturas siempre se comprueba también en la API.
- **Reglas de datos:** validar tipos y rangos en Flask y añadir restricciones en TiDB donde estén efectivamente soportadas y probadas en pruebas. Por ejemplo: ordinal positivo, toques no negativos, fechas coherentes y probabilidades con escala explícita. La cantidad completa de rondas y la autorización vigente son reglas de transacción, no de una sola fila.
- **Índices para empezar:** historial `activity_sessions(workspace_id, student_id, completed_at, id)`; alumnos autorizados `student_access_grants(workspace_id, account_id, permission, student_id)`; trabajos `screening_jobs(status, next_attempt_at)`; y el índice de auditoría de la tabla anterior. La PK de rondas cubre la lectura ordenada por sesión. Paginar el historial por cursor compuesto `(completed_at, id)` y medir planes con `EXPLAIN`; comparar antes de añadir o retirar índices redundantes.
- **Bajas y eliminación:** cerrar una cuenta de docente revoca su acceso y sesiones; el historial escolar pertenece al centro y sigue su calendario de conservación. Eliminar un alumno es otra operación: bloquear accesos y envíos, aplicar los plazos acordados y purgar sus sesiones, rondas y resultados cuando corresponda. Las copias SQLite de equipos que vuelvan a conectarse deben invalidarse; un equipo desconectado no se puede purgar de inmediato desde el servidor. No prometer borrado instantáneo de respaldos.
- **Minimización:** no ampliar el dato de notas libres por defecto. Limitar los informes al personal autorizado. El uso en investigación, exportación masiva o entrenamiento requiere una finalidad y un circuito separados; no se habilita por aceptar los términos del cribado.

## 4. Migración sin romper el móvil ni el panel

| Fase | Ejecución | Criterio de salida |
|---|---|---|
| 0. Inventario | Registrar el esquema remoto, los conteos por entidad y las excepciones de integridad; probar restaurar un respaldo en un entorno separado. Usar migraciones versionadas, porque `db.create_all()` solo crea tablas ausentes y la utilidad SQLite → TiDB actual traslada cuatro tablas antiguas, no transforma este esquema. | Restauración reproducible y reporte agregado de excepciones. |
| 1. Modelo en paralelo | Crear tablas nuevas sin renombrar las activas. Implementar lectura de contraste y captura de términos, autorizaciones y sesiones con ID estable. Usar una versión de API o un adaptador para conservar el contrato de las instalaciones existentes. | Pruebas de contrato, aislamiento entre dos centros, pérdida de conexión y envíos concurrentes. |
| 2. Traslado verificable | Crear un espacio personal por titular móvil; conservar IDs existentes y mapear cuentas y alumnos. Trasladar `test_results` a sesión histórica más resultado y `activity_rounds` a rondas. Mantener correspondencias únicas de IDs antiguos. Los registros sin cuenta móvil, sin versión verificable o con campos históricos ausentes quedan identificados como legado y se revisan sin inventar datos. | Recuento de sesiones, resultados y rondas por origen; comparar cifras, precisión y fechas de una muestra. Los casos sin vigencia de autorización no permiten nuevas evaluaciones. |
| 3. Corte | Ensayar en un entorno con TiDB compatible; para el volumen actual, preferir una pausa breve de escrituras y un traslado final antes de cambiar las lecturas. Mantener las tablas de origen y definir cómo se reconcilian las escrituras nuevas si hay que volver atrás tras reabrir el tráfico. | Panel y app leen el mismo historial; volver atrás está ensayado y no pierde escrituras. |
| 4. Piloto escolar | Habilitar centros, grupos y permisos con cuentas individuales después de probar el flujo personal. Definir responsables, contacto, plazos y procedimiento de derechos antes de cargar datos reales de alumnos. | Verificación de acceso, revocación, exportación y eliminación de principio a fin. |

**Orden recomendado:** (1) autorización y términos verificables, (2) sesiones y rondas idempotentes separadas de la inferencia, (3) transición de históricos y caché, (4) centros y aulas.

El [SQL del modelo físico](../web/backend/migraciones/001_modelo_escolar.sql) instala las 20 tablas, 162 columnas y 29 claves foráneas en un esquema vacío. Se verificó en `dyslexiapp_pruebas_mer` sobre TiDB Cloud v8.5.3: se aceptó una matrícula del mismo espacio y se rechazó una matrícula entre dos espacios distintos. La prueba usó registros ficticios y revirtió las inserciones.

El [complemento para los flujos existentes](../web/backend/migraciones/002_flujos_existentes.sql) añade siete tablas en español al modelo base. `asignaciones_actividad` y `rondas_asignacion` conservan el progreso antes de entregar una actividad; `codigos_acceso_alumno`, `sesiones_acceso_alumno` y `limites_codigo_alumno` conservan el acceso temporal y su limitación de intentos; `publicaciones_apk` y `canales_apk` relacionan cada canal con una versión existente. Una asignación solo puede enlazarse con una sesión de su mismo espacio, alumno y versión de actividad.

Las dos migraciones están instaladas en producción junto al esquema anterior. La [suite de integración con TiDB](../web/backend/tests/test_modelo_escolar_tidb.py) valida las 27 tablas, el enlace de una entrega y sus rondas con el acceso temporal, el rechazo de solicitudes duplicadas y de sesiones de otro alumno, y el vínculo entre canal y versión de APK. Se ejecuta con `DB_ESQUEMA_PRUEBAS_MER` apuntando a un esquema aislado que tenga ambas migraciones y revierte sus datos ficticios. El esquema temporal inicial se eliminó tras comprobar que estaba vacío.

Las API de Android consultan `publicaciones_apk` y `canales_apk`, y las de autenticación consultan `cuentas`, `sesiones_acceso` y `recuperaciones_contrasena`. El [script de traslado](../web/backend/scripts/migrar_apk_modelo_escolar.py) coteja los registros antes de activar esas rutas.

La activación de `PERSISTENCIA_EN_ESPANOL` cambia el resto de las API a [tablas operativas en español](../web/backend/app/models/nombres_esquema.py) que conservan los contratos de Flutter y el panel, incluidas las claves de comprobación de sesiones, el historial y los identificadores de sincronización. El [traslado verificable](../web/backend/scripts/migrar_persistencia_en_espanol.py) conserva las relaciones, los identificadores y la precisión de los datos; el cotejo aborta si hay registros diferentes en destino. `/api/health` indica qué persistencia usa el backend.

Si se necesita importar un SQLite histórico cuando el backend ya usa las tablas en español, ejecutar [`migrate_sqlite_to_tidb.py`](../web/backend/scripts/migrate_sqlite_to_tidb.py) con `PERSISTENCIA_EN_ESPANOL=true`. El origen conserva sus nombres de tabla anteriores y el destino usa los nombres activos.

Una vez verificado el corte público, [`archivar_esquema_anterior.py`](../web/backend/scripts/archivar_esquema_anterior.py) mueve las 18 tablas de origen a un esquema de respaldo separado. Conserva las filas, los índices y las claves foráneas. El respaldo es una copia del estado anterior al corte: para regresar a él habría que reconciliar primero las escrituras nuevas.

La persistencia operativa de compatibilidad no crea centros escolares, no inventa versiones legales y no convierte el consentimiento histórico booleano en una autorización verificable. Las estructuras normalizadas del diagrama para colaboración entre centros, autorizaciones versionadas y evaluación con trabajos durables requieren sus propios flujos de producto.

### Correspondencia de tablas de origen

| Origen | Destino y tratamiento |
|---|---|
| `users` + `mobile_accounts` | Consolidar en `accounts` cuando haya cuenta móvil; los registros técnicos o sin cuenta no se convierten en identidades autenticables. Mantener `mobile_sessions` y `mobile_password_resets` vinculados al ID de cuenta. |
| `children` + `mobile_child_profiles` | Crear `students` y los permisos iniciales del titular en `student_access_grants`. Conservar el identificador local histórico mientras existan clientes que lo usen para sincronizar. Si edad y fecha no coinciden, marcarla para revisión. |
| `test_results` + `activity_rounds` | Crear sesiones de origen histórico, sus rondas y resultados verificables. Mantener una correspondencia única `legacy_result_id → (workspace_id, session_id)` para conservar enlaces y evitar que SQLite duplique el historial. Para origen histórico, permitir ausencia explícita de autorización verificable y no poner la sesión en cola; esa excepción nunca aplica a intentos nuevos. Si no se puede verificar el titular o identificar la versión necesaria para el nuevo resultado, conservar el registro en la lectura de legado con acceso restringido. No recalcular predicciones. |
