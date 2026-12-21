# Base de datos de DyslexiaApp

TiDB es la fuente central de la app y del panel. SQLite guarda el avance local y los datos que todavía no se han sincronizado. La app y el panel consultan la API y conservan sus contratos publicados.

## Esquema en español

| Flujo | Tablas |
|---|---|
| Cuentas, perfil adulto y acceso | `cuentas`, `sesiones_acceso`, `recuperaciones_contrasena` |
| Perfiles de alumnos | `perfiles_alumnos`, `datos_movil_alumno` |
| Seguimiento docente | `roles_perfil_adulto`, `grupos_docentes`, `inscripciones_grupo` |
| Actividades asignadas | `tareas_asignadas`, `rondas_tarea_asignada`, `codigos_tarea_alumno`, `sesiones_tarea_alumno`, `limites_intentos_codigo` |
| Historial de cribado | `resultados_pruebas`, `rondas_prueba` |
| Actualizaciones Android | `publicaciones_apk`, `canales_apk` |

El [instalador](../web/backend/scripts/instalar_esquema.py) prepara TiDB. El [diagnóstico](../web/backend/DATABASE.md) comprueba conexión, relaciones, precisión y escritura. `/api/health` informa el estado del backend y la versión del modelo.

## Modelo escolar ampliado

[Diagrama (SVG)](DIAGRAMA_MER.svg) · [Fuente editable](DIAGRAMA_MER.dbml) · [SQL inicial](../web/backend/migraciones/001_modelo_escolar.sql) · [Complemento](../web/backend/migraciones/002_flujos_existentes.sql)

El modelo ampliado define espacios, membresías, permisos por alumno, matrículas, documentos legales versionados, autorizaciones, sesiones, rondas, trabajos de cribado, versiones del modelo y auditoría. Sus tablas están instaladas; los flujos actuales aún no aplican membresías compartidas, autorizaciones versionadas ni trabajos durables de cribado.

- El acceso debe comprobar la membresía activa y el permiso específico para cada alumno. La matrícula organiza grupos y no otorga acceso al historial.
- Una autorización nueva identifica finalidad, representante, vigencia y versión del aviso. El consentimiento histórico booleano no constituye autorización verificable.
- Una sesión de cribado debe guardar sus rondas antes de inferir, usar un identificador estable del dispositivo y separar la evaluación de la captura. La práctica lúdica no genera predicciones.
