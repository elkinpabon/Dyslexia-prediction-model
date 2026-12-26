"""Lectura del esquema SQL y descripción de cada tabla y de cada campo."""

import re

from rutas import ESQUEMA_SQL

EN_USO = 'En uso'
SOPORTE = 'Definida; sin uso en esta versión'
INTERNA = 'Herramienta interna del equipo'

GRUPOS = [
    ('Identidades y acceso', ['cuentas', 'sesiones_acceso', 'recuperaciones_contrasena'],
     'Cuentas de los adultos, sus sesiones y los códigos de recuperación.'),
    ('Espacios, aulas y alumnos', ['espacios', 'membresias_espacio', 'alumnos', 'aulas', 'matriculas_aula', 'permisos_alumno'],
     'Espacio de cada cuenta, su rol, los perfiles de los niños y su ubicación en aulas.'),
    ('Términos y autorizaciones', ['versiones_documento_legal', 'aceptaciones_terminos', 'autorizaciones_alumno'],
     'Textos legales versionados y autorizaciones por alumno.'),
    ('Actividades, rondas y resultados',
     ['versiones_actividad', 'tareas_version_actividad', 'sesiones_actividad', 'rondas_sesion', 'trabajos_cribado',
      'versiones_modelo', 'resultados_cribado'],
     'Catálogo de actividades, cada aplicación de una actividad con sus rondas y el resultado del cribado.'),
    ('Asignaciones',
     ['asignaciones_actividad', 'rondas_asignacion', 'codigos_acceso_alumno', 'sesiones_acceso_alumno', 'limites_codigo_alumno'],
     'Actividades asignadas, su avance, los códigos de 4 dígitos y las sesiones de estudiante.'),
    ('Auditoría', ['eventos_auditoria'], 'Registro de acciones por espacio.'),
    ('Distribución interna', ['publicaciones_apk', 'canales_apk'], 'Compilaciones de la aplicación que el equipo distribuyó durante el desarrollo.'),
]

TABLAS = {
    'cuentas': ('Cuenta de un adulto: identidad, usuario, correo y resumen de la contraseña.', EN_USO),
    'sesiones_acceso': ('Sesión abierta de una cuenta, con la huella de sus dos testigos.', EN_USO),
    'recuperaciones_contrasena': ('Código de recuperación de la contraseña, guardado como huella.', EN_USO),
    'espacios': ('Ámbito que agrupa los perfiles, las aulas y los resultados de una cuenta.', EN_USO),
    'membresias_espacio': ('Pertenencia de una cuenta a un espacio y su rol: responsable o docente.', EN_USO),
    'alumnos': ('Perfil de un niño: nombre, edad, género, idiomas y consentimiento.', EN_USO),
    'aulas': ('Aula creada por una cuenta docente.', EN_USO),
    'matriculas_aula': ('Ubicación de un alumno en un aula, con su fecha de inicio y de fin.', EN_USO),
    'permisos_alumno': ('Permisos de una cuenta sobre un alumno concreto.', SOPORTE),
    'versiones_documento_legal': ('Texto legal identificado por tipo y versión.', SOPORTE),
    'aceptaciones_terminos': ('Aceptación de una versión de los términos por una cuenta.', SOPORTE),
    'autorizaciones_alumno': ('Autorización del representante por alumno y finalidad.', SOPORTE),
    'versiones_actividad': ('Catálogo de actividades: el cribado y los cinco juegos, con sus rondas esperadas.', EN_USO),
    'tareas_version_actividad': ('Tareas que componen una versión de una actividad.', SOPORTE),
    'sesiones_actividad': ('Una aplicación de una actividad a un niño, con sus datos en ese momento.', EN_USO),
    'rondas_sesion': ('Resultado de cada ronda de una sesión: toques, aciertos, fallos y tiempos.', EN_USO),
    'trabajos_cribado': ('Estado de la evaluación de un cribado asignado: pendiente o completado.', EN_USO),
    'versiones_modelo': ('Versión del modelo que calculó un resultado.', EN_USO),
    'resultados_cribado': ('Resultado orientativo de un cribado: probabilidad, nivel y recomendación.', EN_USO),
    'eventos_auditoria': ('Acción registrada por espacio, actor y objeto.', SOPORTE),
    'asignaciones_actividad': ('Actividad asignada a un alumno y su avance.', EN_USO),
    'rondas_asignacion': ('Rondas sincronizadas de una asignación sin entregar.', EN_USO),
    'codigos_acceso_alumno': ('Código de 4 dígitos de una asignación, guardado como resumen.', EN_USO),
    'sesiones_acceso_alumno': ('Sesión de estudiante de una asignación.', EN_USO),
    'limites_codigo_alumno': ('Contador de intentos de canje de códigos por ventana de 10 minutos.', EN_USO),
    'publicaciones_apk': ('Compilación de la aplicación cargada para distribución.', INTERNA),
    'canales_apk': ('Compilación vigente de cada canal de distribución.', INTERNA),
}

GENERALES = {
    'id_espacio': 'Espacio al que pertenece el registro.',
    'id_cuenta': 'Cuenta asociada.',
    'id_alumno': 'Perfil del niño asociado.',
    'id_aula': 'Aula asociada.',
    'id_asignacion': 'Asignación asociada.',
    'id_sesion_actividad': 'Sesión de actividad asociada.',
    'id_version_actividad': 'Actividad del catálogo y su versión.',
    'id_version_modelo': 'Versión del modelo utilizada.',
    'id_version_documento': 'Versión del documento legal.',
    'id_autorizacion': 'Autorización del representante asociada.',
    'id_resultado_api': 'Identificador numérico del resultado que usa la API.',
    'creado_en': 'Fecha y hora de creación.',
    'creada_en': 'Fecha y hora de creación.',
    'actualizado_en': 'Fecha y hora de la última modificación.',
    'actualizada_en': 'Fecha y hora de la última modificación.',
    'publicado_en': 'Fecha y hora de publicación.',
    'vence_en': 'Fecha y hora hasta la que el registro es válido.',
    'iniciada_en': 'Fecha y hora de inicio.',
    'finalizada_en': 'Fecha y hora de finalización.',
    'estado': 'Estado del registro.',
    'version': 'Número de versión.',
    'nombre': 'Nombre visible.',
    'numero_ronda': 'Posición de la ronda, desde 1.',
    'numero_tarea': 'Número de la tarea en el banco de la actividad.',
    'rondas_esperadas': 'Rondas que tiene la actividad: 32 en el cribado y 10 en un juego.',
    'duracion_ms': 'Duración en milisegundos.',
    'duracion_segundos': 'Duración en segundos.',
    'huella_codigo': 'Huella del código; el código no se guarda.',
    'notas': 'Texto libre opcional.',
    'codigo_version': 'Número de compilación de la aplicación.',
}

CAMPOS = {
    'cuentas.id_cuenta': 'Identificador de la cuenta.',
    'cuentas.nombre_visible': 'Nombre del adulto.',
    'cuentas.edad_declarada': 'Edad que declara el adulto al registrarse.',
    'cuentas.genero': 'Campo heredado de versiones anteriores; el registro guarda un valor fijo.',
    'cuentas.espanol_materno': 'Campo heredado; indica si el español es la lengua materna.',
    'cuentas.otro_idioma': 'Campo heredado; indica si habla otro idioma.',
    'cuentas.usuario': 'Nombre de usuario tal como se escribió.',
    'cuentas.usuario_normalizado': 'Usuario en forma canónica; garantiza que no se repita.',
    'cuentas.correo': 'Correo tal como se escribió.',
    'cuentas.correo_normalizado': 'Correo en forma canónica; garantiza que no se repita.',
    'cuentas.resumen_contrasena': 'Resumen PBKDF2-SHA256 de la contraseña; la contraseña no se guarda.',
    'cuentas.correo_verificado_en': 'Fecha de verificación del correo; el servicio de esta versión no la escribe.',
    'cuentas.estado': 'Estado de la cuenta; «activa» permite el acceso.',
    'sesiones_acceso.id_sesion_acceso': 'Identificador de la sesión.',
    'sesiones_acceso.huella_acceso': 'Huella SHA-256 del testigo de acceso.',
    'sesiones_acceso.huella_renovacion': 'Huella SHA-256 del testigo de renovación.',
    'sesiones_acceso.acceso_vence_en': 'Vencimiento del testigo de acceso, 15 minutos después de emitirlo.',
    'sesiones_acceso.renovacion_vence_en': 'Vencimiento del testigo de renovación, 30 días después de emitirlo.',
    'sesiones_acceso.revocada_en': 'Fecha y hora de cierre de la sesión.',
    'recuperaciones_contrasena.id_recuperacion': 'Identificador de la solicitud.',
    'recuperaciones_contrasena.vence_en': 'Vencimiento del código, 15 minutos después de solicitarlo.',
    'recuperaciones_contrasena.usada_en': 'Fecha y hora en que se usó el código.',
    'espacios.id_espacio': 'Identificador del espacio.',
    'espacios.tipo': 'Tipo de espacio; «personal» para el de cada cuenta.',
    'espacios.nombre': 'Nombre del espacio.',
    'membresias_espacio.rol': 'Rol de la cuenta en el espacio: «responsable» o «docente».',
    'membresias_espacio.iniciada_en': 'Fecha y hora de alta en el espacio.',
    'membresias_espacio.desactivada_en': 'Fecha y hora de baja en el espacio.',
    'alumnos.id_alumno': 'Identificador del perfil.',
    'alumnos.id_titular_app': 'Cuenta titular del perfil.',
    'alumnos.id_dispositivo': 'Identificador que el dispositivo dio al perfil; evita duplicarlo al reenviar.',
    'alumnos.nombre_uso': 'Nombre con que se muestra al niño.',
    'alumnos.fecha_nacimiento': 'Fecha de nacimiento; si existe, la edad se calcula de ella.',
    'alumnos.edad_declarada': 'Edad en años cumplidos, de 7 a 12.',
    'alumnos.edad_declarada_el': 'Fecha en que se declaró la edad.',
    'alumnos.genero_informado': 'Género del niño: masculino o femenino.',
    'alumnos.espanol_lengua_materna': 'Indica si el español es su lengua materna.',
    'alumnos.habla_otro_idioma': 'Indica si habla otro idioma además del español.',
    'alumnos.consentimiento_historico': 'Consentimiento del representante; es obligatorio para guardar el perfil.',
    'alumnos.estado': 'Estado del perfil; «activo» por defecto.',
    'aulas.id_aula': 'Identificador del aula.',
    'aulas.nombre': 'Nombre del aula; no se repite dentro de una cuenta.',
    'aulas.periodo_escolar': 'Periodo escolar; «general» por defecto.',
    'aulas.archivada_en': 'Fecha de archivo; el servicio de esta versión no la escribe.',
    'matriculas_aula.iniciada_en': 'Fecha y hora en que el alumno entró al aula.',
    'matriculas_aula.finalizada_en': 'Fecha y hora en que salió; vacío mientras la matrícula está activa.',
    'permisos_alumno.permiso': 'Tipo de permiso.',
    'permisos_alumno.asignado_por_cuenta': 'Cuenta que otorgó el permiso.',
    'permisos_alumno.otorgado_en': 'Fecha y hora en que se otorgó.',
    'permisos_alumno.revocado_en': 'Fecha y hora de revocación.',
    'versiones_documento_legal.tipo_documento': 'Tipo de documento legal.',
    'versiones_documento_legal.titulo': 'Título del documento.',
    'versiones_documento_legal.texto_publicado': 'Texto completo publicado.',
    'aceptaciones_terminos.aceptado_en': 'Fecha y hora de la aceptación.',
    'autorizaciones_alumno.id_version_aviso': 'Versión del aviso que se mostró al autorizar.',
    'autorizaciones_alumno.registrado_por_cuenta': 'Cuenta que registró la autorización.',
    'autorizaciones_alumno.finalidad': 'Finalidad para la que se autoriza.',
    'autorizaciones_alumno.tipo_representante': 'Relación del representante con el niño.',
    'autorizaciones_alumno.referencia_evidencia': 'Referencia del documento que respalda la autorización.',
    'autorizaciones_alumno.concedida_en': 'Fecha y hora en que se concedió.',
    'autorizaciones_alumno.registrada_en': 'Fecha y hora en que se registró.',
    'autorizaciones_alumno.revocada_en': 'Fecha y hora de revocación.',
    'autorizaciones_alumno.revocada_por_cuenta': 'Cuenta que revocó la autorización.',
    'versiones_actividad.codigo_actividad': 'Código de la actividad, por ejemplo `screening_test`.',
    'versiones_actividad.tipo_actividad': 'Tipo: «cribado» o «practica».',
    'versiones_actividad.nombre': 'Nombre de la actividad.',
    'tareas_version_actividad.codigo_tarea': 'Código de la tarea.',
    'tareas_version_actividad.tipo_tarea': 'Tipo de tarea.',
    'tareas_version_actividad.configuracion': 'Parámetros de la tarea en JSON.',
    'sesiones_actividad.supervisada_por_cuenta': 'Cuenta del adulto responsable de la sesión.',
    'sesiones_actividad.id_intento_dispositivo': 'Identificador del envío; un reenvío con el mismo valor no crea otra sesión.',
    'sesiones_actividad.origen': 'Procedencia: «movil» si la aplicó el adulto o «asignada» si llegó por una asignación.',
    'sesiones_actividad.edad_durante_actividad': 'Edad del niño en el momento de la actividad.',
    'sesiones_actividad.genero_durante_actividad': 'Género del niño en el momento de la actividad.',
    'sesiones_actividad.espanol_materno_durante_actividad': 'Lengua materna española en el momento de la actividad.',
    'sesiones_actividad.otro_idioma_durante_actividad': 'Otro idioma en el momento de la actividad.',
    'sesiones_actividad.recibida_en': 'Fecha y hora en que el servicio recibió la sesión.',
    'rondas_sesion.id_ronda_api': 'Identificador numérico de la ronda que usa la API.',
    'rondas_sesion.toques': 'Respuestas que dio el niño en la ronda.',
    'rondas_sesion.aciertos': 'Respuestas correctas.',
    'rondas_sesion.errores': 'Respuestas incorrectas.',
    'rondas_sesion.puntuacion': 'Puntuación de la ronda; en el cribado es igual a los aciertos.',
    'rondas_sesion.numero_intentos': 'Intentos usados en la ronda.',
    'rondas_sesion.reaccion_media_ms': 'Tiempo medio de reacción en milisegundos.',
    'rondas_sesion.registrada_en': 'Fecha y hora en que se guardó la ronda.',
    'trabajos_cribado.estado': 'Estado de la evaluación: «pendiente» o «completado».',
    'trabajos_cribado.intentos_tecnicos': 'Veces que se intentó la evaluación.',
    'trabajos_cribado.proximo_intento_en': 'Fecha prevista del siguiente intento.',
    'trabajos_cribado.reserva_vence_en': 'Vencimiento de la reserva del trabajo.',
    'trabajos_cribado.codigo_ultimo_error': 'Código del último error de evaluación.',
    'versiones_modelo.codigo_modelo': 'Código del modelo.',
    'versiones_modelo.referencia_artefacto': 'Ubicación del paquete del modelo.',
    'resultados_cribado.puntuacion_riesgo': 'Probabilidad de riesgo estimada, de 0 a 1.',
    'resultados_cribado.umbral_aplicado': 'Umbral de decisión que se aplicó.',
    'resultados_cribado.alerta_orientativa': 'Indica si la probabilidad alcanzó el umbral.',
    'resultados_cribado.nivel_riesgo': 'Nivel: Bajo, Medio, Alto o No concluyente.',
    'resultados_cribado.recomendacion_emitida': 'Recomendación que se mostró al adulto.',
    'resultados_cribado.version_recomendacion': 'Versión del texto de la recomendación.',
    'resultados_cribado.evaluado_en': 'Fecha y hora de la evaluación.',
    'resultados_cribado.id_actividad': 'Código de la actividad evaluada.',
    'resultados_cribado.nombre_actividad': 'Nombre de la actividad evaluada.',
    'resultados_cribado.confianza': 'Indicador de distancia de la probabilidad al umbral, de 0 a 1.',
    'resultados_cribado.total_toques': 'Suma de respuestas de las 32 rondas.',
    'resultados_cribado.total_aciertos': 'Suma de aciertos de las 32 rondas.',
    'resultados_cribado.total_errores': 'Suma de fallos de las 32 rondas.',
    'resultados_cribado.detalles': 'Datos complementarios del resultado en JSON.',
    'eventos_auditoria.id_evento': 'Identificador del evento.',
    'eventos_auditoria.id_cuenta_actor': 'Cuenta que realizó la acción.',
    'eventos_auditoria.accion': 'Acción realizada.',
    'eventos_auditoria.tipo_objeto': 'Tipo del objeto afectado.',
    'eventos_auditoria.id_objeto': 'Identificador del objeto afectado.',
    'eventos_auditoria.resultado_accion': 'Resultado de la acción.',
    'eventos_auditoria.ocurrido_en': 'Fecha y hora del evento.',
    'asignaciones_actividad.id_asignacion': 'Identificador de la asignación.',
    'asignaciones_actividad.id_cuenta_responsable': 'Cuenta que asignó la actividad.',
    'asignaciones_actividad.id_solicitud_cliente': 'Identificador de la solicitud; repetirla devuelve la misma asignación.',
    'asignaciones_actividad.rondas_completadas': 'Rondas que el estudiante ha sincronizado.',
    'asignaciones_actividad.segundos_transcurridos': 'Tiempo acumulado de la actividad en segundos.',
    'asignaciones_actividad.contexto_demografico': 'Edad, género e idiomas del niño al asignar, en JSON.',
    'asignaciones_actividad.iniciada_en': 'Fecha y hora en que el estudiante comenzó.',
    'asignaciones_actividad.entregada_en': 'Fecha y hora de la entrega.',
    'asignaciones_actividad.completada_en': 'Fecha y hora en que quedó finalizada.',
    'asignaciones_actividad.id_sesion_actividad': 'Sesión de actividad que creó la entrega.',
    'asignaciones_actividad.id_resultado_api': 'Resultado del cribado asociado a la asignación.',
    'rondas_asignacion.metricas': 'Toques, aciertos, fallos y puntuación de la ronda, en JSON.',
    'codigos_acceso_alumno.huella_codigo': 'Resumen HMAC-SHA256 del código de 4 dígitos.',
    'codigos_acceso_alumno.vence_en': 'Vencimiento del código, 10 minutos después de generarlo.',
    'codigos_acceso_alumno.cerrado_en': 'Fecha y hora en que el código se usó o se anuló.',
    'sesiones_acceso_alumno.huella_sesion': 'Huella SHA-256 del testigo de estudiante.',
    'sesiones_acceso_alumno.vence_en': 'Vencimiento de la sesión, 2 horas después del canje.',
    'sesiones_acceso_alumno.solicitudes_voz': 'Locuciones pedidas en la sesión; el máximo es 250.',
    'limites_codigo_alumno.ambito': 'Dirección de origen o ámbito global al que se aplica el límite.',
    'limites_codigo_alumno.ventana': 'Ventana de 10 minutos a la que corresponde el contador.',
    'limites_codigo_alumno.intentos': 'Intentos de canje registrados en la ventana.',
    'publicaciones_apk.id_publicacion': 'Identificador de la compilación cargada.',
    'publicaciones_apk.nombre_version': 'Nombre de la versión.',
    'publicaciones_apk.tamano_bytes': 'Tamaño del archivo en bytes.',
    'publicaciones_apk.sha256': 'Huella SHA-256 del archivo.',
    'publicaciones_apk.estado': 'Estado de la carga.',
    'publicaciones_apk.carga_vence_en': 'Vencimiento del enlace de carga.',
    'publicaciones_apk.publicada_en': 'Fecha y hora de publicación.',
    'canales_apk.nombre': 'Nombre del canal de distribución.',
}


def leer_esquema():
    """Devuelve la lista de tablas del esquema con sus campos, su clave primaria y sus claves foráneas."""
    sql = ESQUEMA_SQL.read_text(encoding='utf-8')
    tablas = []
    for nombre, cuerpo in re.findall(r'CREATE TABLE `([^`]+)` \((.*?)\n\) DEFAULT', sql, re.S):
        lineas = [linea.strip().rstrip(',') for linea in cuerpo.splitlines() if linea.strip()]
        campos, primaria, foraneas = [], [], []
        for i, linea in enumerate(lineas):
            campo = re.match(r'`([^`]+)`\s+(.+)', linea)
            if campo:
                definicion = campo.group(2)
                tipo = re.match(r'[a-zA-Z]+(?:\([^)]*\))?', definicion).group(0)
                campos.append({'nombre': campo.group(1), 'tipo': tipo, 'definicion': definicion,
                               'obligatorio': 'NOT NULL' in definicion or 'PRIMARY KEY' in definicion})
                if 'PRIMARY KEY' in definicion:
                    primaria = [campo.group(1)]
            elif linea.startswith('PRIMARY KEY'):
                primaria = re.findall(r'`([^`]+)`', linea)
            if 'FOREIGN KEY' in linea:
                completa = linea if 'REFERENCES' in linea else f'{linea} {lineas[i + 1]}'
                origen = re.findall(r'`([^`]+)`', completa.split('FOREIGN KEY')[1].split('REFERENCES')[0])
                destino = re.search(r'REFERENCES `([^`]+)` \(([^)]*)\)', completa)
                accion = re.search(r'ON DELETE (CASCADE|SET NULL|RESTRICT)', completa)
                foraneas.append({'campos': origen, 'tabla': destino.group(1),
                                 'destino': re.findall(r'`([^`]+)`', destino.group(2)),
                                 'al_borrar': {'CASCADE': 'Se borra también', 'SET NULL': 'Queda vacío'}.get(
                                     accion.group(1) if accion else '', 'Impide el borrado')})
        for campo in campos:
            campo['primaria'] = campo['nombre'] in primaria
            campo['obligatorio'] = campo['obligatorio'] or campo['primaria']
            campo['descripcion'] = CAMPOS.get(f"{nombre}.{campo['nombre']}") or GENERALES[campo['nombre']]
        tablas.append({'nombre': nombre, 'campos': campos, 'primaria': primaria, 'foraneas': foraneas,
                       'proposito': TABLAS[nombre][0], 'uso': TABLAS[nombre][1]})
    assert len(tablas) == 27, len(tablas)
    assert sum(len(t['foraneas']) for t in tablas) == 39, sum(len(t['foraneas']) for t in tablas)
    return tablas
