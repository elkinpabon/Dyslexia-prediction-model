"""Nombres físicos del esquema en español y claves estables para el ORM."""

from dataclasses import dataclass

from sqlalchemy import Column, ForeignKey


@dataclass(frozen=True)
class Tabla:
    nombre: str
    campos: dict

    def columna(self, clave, *args, **kwargs):
        return Column(self.campos[clave], *args, key=clave, **kwargs)

    def referencia(self, clave, **kwargs):
        return ForeignKey(f'{self.nombre}.{clave}', **kwargs)


USUARIOS = Tabla('perfiles_adultos', dict(
    id='id_perfil', name='nombre', age='edad', gender='genero',
    native_lang='espanol_materno', other_lang='otro_idioma',
    created_at='creado_en', updated_at='actualizado_en',
))
NINOS = Tabla('perfiles_alumnos', dict(
    id='id_alumno', user_id='id_titular', name='nombre', age='edad',
    gender='genero', birth_date='fecha_nacimiento', created_at='creado_en',
    updated_at='actualizado_en',
))
RESULTADOS = Tabla('resultados_pruebas', dict(
    id='id_resultado', user_id='id_titular', child_id='id_alumno', activity_id='id_actividad',
    activity_name='nombre_actividad', result='resultado', probability='probabilidad',
    confidence='confianza', risk_level='nivel_riesgo', duration_seconds='duracion_segundos',
    total_clicks='total_toques', total_hits='total_aciertos', total_misses='total_errores',
    details='detalles', timestamp='evaluado_en', created_at='creado_en',
))
RONDAS = Tabla('rondas_prueba', dict(
    id='id_ronda', test_result_id='id_resultado', round_number='numero_ronda', clicks='toques',
    hits='aciertos', misses='errores', score='puntuacion', attempts='intentos',
    time_seconds='duracion_segundos', created_at='creada_en',
))
ALUMNOS_MOVIL = Tabla('datos_movil_alumno', dict(
    child_id='id_alumno', owner_id='id_titular', client_id='id_dispositivo',
    native_lang='espanol_materno', other_lang='otro_idioma', consent='consentimiento',
    notes='notas',
))
ROLES = Tabla('roles_perfil_adulto', dict(
    account_id='id_cuenta', is_teacher='es_docente',
))
GRUPOS = Tabla('grupos_docentes', dict(
    id='id_grupo', owner_id='id_docente', name='nombre',
))
INSCRIPCIONES = Tabla('inscripciones_grupo', dict(
    child_id='id_alumno', classroom_id='id_grupo',
))
ASIGNACIONES = Tabla('tareas_asignadas', dict(
    id='id_asignacion', owner_id='id_responsable', child_id='id_alumno',
    client_id='id_solicitud', activity='actividad', expected_rounds='rondas_esperadas',
    completed_rounds='rondas_completadas', elapsed_seconds='segundos_transcurridos',
    created_at='creada_en', started_at='iniciada_en', updated_at='actualizada_en',
    submitted_at='entregada_en', completed_at='completada_en',
    demographics='contexto_demografico', result_id='id_resultado',
))
RONDAS_ASIGNADAS = Tabla('rondas_tarea_asignada', dict(
    assignment_id='id_asignacion', ordinal='numero_ronda', metrics='metricas',
))
CODIGOS = Tabla('codigos_tarea_alumno', dict(
    digest='huella_codigo', assignment_id='id_asignacion',
    expires_at='vence_en', closed_at='cerrado_en',
))
SESIONES_ALUMNO = Tabla('sesiones_tarea_alumno', dict(
    assignment_id='id_asignacion', token_hash='huella_sesion',
    expires_at='vence_en', speech_requests='solicitudes_voz',
))
LIMITES = Tabla('limites_intentos_codigo', dict(
    scope='ambito', window='ventana', attempts='intentos',
))
