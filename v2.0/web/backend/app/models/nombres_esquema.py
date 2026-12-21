"""Nombres físicos del esquema en español y claves estables para el ORM."""

import os
from dataclasses import dataclass

from sqlalchemy import Column, ForeignKey


ESQUEMA_EN_ESPANOL = os.getenv('PERSISTENCIA_EN_ESPANOL', 'false').lower() == 'true'


@dataclass(frozen=True)
class Tabla:
    anterior: str
    nueva: str
    campos: dict

    @property
    def nombre(self):
        return self.nueva if ESQUEMA_EN_ESPANOL else self.anterior

    def columna(self, clave, *args, **kwargs):
        nombre = self.campos[clave] if ESQUEMA_EN_ESPANOL else clave
        return Column(nombre, *args, key=clave, **kwargs)

    def referencia(self, clave, **kwargs):
        return ForeignKey(f'{self.nombre}.{clave}', **kwargs)


USUARIOS = Tabla('users', 'perfiles_adultos', dict(
    id='id_perfil', name='nombre', age='edad', gender='genero',
    native_lang='espanol_materno', other_lang='otro_idioma',
    created_at='creado_en', updated_at='actualizado_en',
))
NINOS = Tabla('children', 'perfiles_alumnos', dict(
    id='id_alumno', user_id='id_titular', name='nombre', age='edad',
    gender='genero', birth_date='fecha_nacimiento', created_at='creado_en',
    updated_at='actualizado_en',
))
RESULTADOS = Tabla('test_results', 'resultados_pruebas', dict(
    id='id_resultado', user_id='id_titular', child_id='id_alumno', activity_id='id_actividad',
    activity_name='nombre_actividad', result='resultado', probability='probabilidad',
    confidence='confianza', risk_level='nivel_riesgo', duration_seconds='duracion_segundos',
    total_clicks='total_toques', total_hits='total_aciertos', total_misses='total_errores',
    details='detalles', timestamp='evaluado_en', created_at='creado_en',
))
RONDAS = Tabla('activity_rounds', 'rondas_prueba', dict(
    id='id_ronda', test_result_id='id_resultado', round_number='numero_ronda', clicks='toques',
    hits='aciertos', misses='errores', score='puntuacion', attempts='intentos',
    time_seconds='duracion_segundos', created_at='creada_en',
))
CUENTAS_AUX = Tabla('mobile_accounts', 'identidades_movil', dict(
    id='id_cuenta', username='usuario', username_key='usuario_normalizado',
    email='correo', email_key='correo_normalizado', password_hash='resumen_contrasena',
    created_at='creada_en',
))
SESIONES_AUX = Tabla('mobile_sessions', 'sesiones_movil_respaldo', dict(
    id='id_sesion', account_id='id_cuenta', access_hash='huella_acceso',
    refresh_hash='huella_renovacion', access_expires_at='acceso_vence_en',
    refresh_expires_at='renovacion_vence_en', revoked_at='revocada_en', created_at='creada_en',
))
RECUPERACIONES_AUX = Tabla('mobile_password_resets', 'recuperaciones_movil_respaldo', dict(
    id='id_recuperacion', account_id='id_cuenta', token_hash='huella_codigo',
    expires_at='vence_en', used_at='usada_en',
))
ALUMNOS_MOVIL = Tabla('mobile_child_profiles', 'datos_movil_alumno', dict(
    child_id='id_alumno', owner_id='id_titular', client_id='id_dispositivo',
    native_lang='espanol_materno', other_lang='otro_idioma', consent='consentimiento',
    notes='notas',
))
ROLES = Tabla('adult_learning_profiles', 'roles_perfil_adulto', dict(
    account_id='id_cuenta', is_teacher='es_docente',
))
GRUPOS = Tabla('classrooms', 'grupos_docentes', dict(
    id='id_grupo', owner_id='id_docente', name='nombre',
))
INSCRIPCIONES = Tabla('classroom_students', 'inscripciones_grupo', dict(
    child_id='id_alumno', classroom_id='id_grupo',
))
ASIGNACIONES = Tabla('learning_assignments', 'tareas_asignadas', dict(
    id='id_asignacion', owner_id='id_responsable', child_id='id_alumno',
    client_id='id_solicitud', activity='actividad', expected_rounds='rondas_esperadas',
    completed_rounds='rondas_completadas', elapsed_seconds='segundos_transcurridos',
    created_at='creada_en', started_at='iniciada_en', updated_at='actualizada_en',
    submitted_at='entregada_en', completed_at='completada_en',
    demographics='contexto_demografico', result_id='id_resultado',
))
RONDAS_ASIGNADAS = Tabla('learning_rounds', 'rondas_tarea_asignada', dict(
    assignment_id='id_asignacion', ordinal='numero_ronda', metrics='metricas',
))
CODIGOS = Tabla('student_access_codes', 'codigos_tarea_alumno', dict(
    digest='huella_codigo', assignment_id='id_asignacion',
    expires_at='vence_en', closed_at='cerrado_en',
))
SESIONES_ALUMNO = Tabla('student_sessions', 'sesiones_tarea_alumno', dict(
    assignment_id='id_asignacion', token_hash='huella_sesion',
    expires_at='vence_en', speech_requests='solicitudes_voz',
))
LIMITES = Tabla('student_code_rates', 'limites_intentos_codigo', dict(
    scope='ambito', window='ventana', attempts='intentos',
))

TABLAS_OPERATIVAS = (
    USUARIOS, NINOS, RESULTADOS, RONDAS, CUENTAS_AUX, SESIONES_AUX, RECUPERACIONES_AUX,
    ALUMNOS_MOVIL, ROLES, GRUPOS, INSCRIPCIONES, ASIGNACIONES, RONDAS_ASIGNADAS,
    CODIGOS, SESIONES_ALUMNO, LIMITES,
)
