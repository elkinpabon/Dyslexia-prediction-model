# Base de datos de DyslexiaApp

TiDB es la fuente central de la app y del panel. SQLite guarda el avance local y los datos que todavía no se han sincronizado. La app y el panel consultan la API y conservan sus contratos publicados.

## Esquema en español

| Flujo | Tablas |
|---|---|
| Cuentas, perfil adulto y acceso | `cuentas`, `sesiones_acceso`, `recuperaciones_contrasena` |
| Perfiles de alumnos | `alumnos` |
| Seguimiento docente | `espacios`, `membresias_espacio`, `aulas`, `matriculas_aula` |
| Actividades asignadas | `asignaciones_actividad`, `rondas_asignacion`, `codigos_acceso_alumno`, `sesiones_acceso_alumno`, `limites_codigo_alumno` |
| Historial de cribado | `sesiones_actividad`, `rondas_sesion`, `resultados_cribado`, `versiones_modelo` |
| Actualizaciones Android | `publicaciones_apk`, `canales_apk` |

El [instalador](../web/backend/scripts/instalar_esquema.py) prepara TiDB. El [diagnóstico](../web/backend/DATABASE.md) comprueba conexión, relaciones, precisión y escritura. `/api/health` informa el estado del backend y la versión del modelo.

## Modelo escolar ampliado

[Diagrama (SVG)](DIAGRAMA_MER.svg) · [Fuente editable](DIAGRAMA_MER.dbml) · [SQL inicial](../web/backend/migraciones/001_modelo_escolar.sql) · [Complemento](../web/backend/migraciones/002_flujos_existentes.sql)

La API funciona sobre el esquema de 27 tablas. El seguimiento actual trabaja en espacios personales. Cuando se entrega un cribado asignado, ya se guardan la sesión, las rondas y un trabajo pendiente en TiDB; la evaluación se puede solicitar después desde el seguimiento. Las membresías compartidas por centro y la captura de autorizaciones versionadas todavía no se ofrecen en la app.

- El acceso debe comprobar la membresía activa y el permiso específico para cada alumno. La matrícula organiza grupos y no otorga acceso al historial.
- Una autorización nueva identifica finalidad, representante, vigencia y versión del aviso. El consentimiento histórico booleano no constituye autorización verificable.
- Una sesión de cribado debe guardar sus rondas antes de inferir, usar un identificador estable del dispositivo y separar la evaluación de la captura. La práctica lúdica no genera predicciones.
