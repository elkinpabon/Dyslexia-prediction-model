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


RESULTADOS = Tabla('resultados_cribado', dict(
    id='id_resultado_api', space_id='id_espacio', session_id='id_sesion_actividad', model_id='id_version_modelo',
    activity_id='id_actividad',
    activity_name='nombre_actividad', result='alerta_orientativa', probability='puntuacion_riesgo',
    confidence='confianza', risk_level='nivel_riesgo', duration_seconds='duracion_segundos',
    total_clicks='total_toques', total_hits='total_aciertos', total_misses='total_errores',
    details='detalles', timestamp='evaluado_en', created_at='creado_en',
))
RONDAS = Tabla('rondas_sesion', dict(
    id='id_ronda_api', space_id='id_espacio', session_id='id_sesion_actividad', version_id='id_version_actividad',
    round_number='numero_ronda', clicks='toques', hits='aciertos', misses='errores',
    score='puntuacion', attempts='numero_intentos', time_seconds='duracion_segundos', created_at='registrada_en',
))
ASIGNACIONES = Tabla('asignaciones_actividad', dict(
    id='id_asignacion', space_id='id_espacio', owner_id='id_cuenta_responsable', child_id='id_alumno',
    client_id='id_solicitud_cliente', activity='id_version_actividad', expected_rounds='rondas_esperadas',
    completed_rounds='rondas_completadas', elapsed_seconds='segundos_transcurridos',
    created_at='creada_en', started_at='iniciada_en', updated_at='actualizada_en',
    submitted_at='entregada_en', completed_at='completada_en',
    demographics='contexto_demografico', result_id='id_resultado_api', session_id='id_sesion_actividad',
))
RONDAS_ASIGNADAS = Tabla('rondas_asignacion', dict(
    assignment_id='id_asignacion', ordinal='numero_ronda', metrics='metricas',
))
CODIGOS = Tabla('codigos_acceso_alumno', dict(
    digest='huella_codigo', assignment_id='id_asignacion',
    expires_at='vence_en', closed_at='cerrado_en',
))
SESIONES_ALUMNO = Tabla('sesiones_acceso_alumno', dict(
    assignment_id='id_asignacion', token_hash='huella_sesion',
    expires_at='vence_en', speech_requests='solicitudes_voz',
))
LIMITES = Tabla('limites_codigo_alumno', dict(
    scope='ambito', window='ventana', attempts='intentos',
))
