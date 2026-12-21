"""Extensión escolar compatible con las cuentas y perfiles existentes."""

from datetime import datetime

from app.models.database import db, mysql_table_options, timestamp_type
from app.models.nombres_esquema import (
    ASIGNACIONES, CODIGOS, LIMITES, RESULTADOS,
    RONDAS_ASIGNADAS, SESIONES_ALUMNO,
)


class Espacio(db.Model):
    __tablename__ = 'espacios'
    __table_args__ = mysql_table_options.copy()

    id = db.Column('id_espacio', db.String(50), primary_key=True)
    tipo = db.Column(db.String(16), nullable=False)
    nombre = db.Column(db.String(120), nullable=False)
    estado = db.Column(db.String(20), nullable=False, default='activo')
    creado_en = db.Column(timestamp_type, default=datetime.utcnow, nullable=False)

    membresias = db.relationship('MembresiaEspacio', cascade='all, delete-orphan')
    aulas = db.relationship('Classroom', cascade='all, delete-orphan')


class MembresiaEspacio(db.Model):
    __tablename__ = 'membresias_espacio'
    __table_args__ = mysql_table_options.copy()

    espacio_id = db.Column('id_espacio', db.String(50), db.ForeignKey('espacios.id_espacio'), primary_key=True)
    account_id = db.Column('id_cuenta', db.String(50), db.ForeignKey('cuentas.id_cuenta'), primary_key=True)
    rol = db.Column(db.String(24), nullable=False)
    iniciada_en = db.Column(timestamp_type, default=datetime.utcnow, nullable=False)
    desactivada_en = db.Column(timestamp_type)

    asignaciones = db.relationship('LearningAssignment', cascade='all, delete-orphan')

    @property
    def is_teacher(self):
        return self.rol == 'docente' and self.desactivada_en is None


class Classroom(db.Model):
    __tablename__ = 'aulas'
    __table_args__ = (
        db.UniqueConstraint('id_espacio', 'id_aula', name='aula_por_espacio'),
        db.UniqueConstraint('id_espacio', 'periodo_escolar', 'nombre', name='nombre_por_periodo'),
        mysql_table_options.copy(),
    )

    id = db.Column('id_aula', db.String(50), primary_key=True)
    owner_id = db.Column('id_espacio', db.String(50), db.ForeignKey('espacios.id_espacio'), nullable=False)
    name = db.Column('nombre', db.String(100), nullable=False)
    periodo = db.Column('periodo_escolar', db.String(30), nullable=False, default='general')
    creada_en = db.Column(timestamp_type, default=datetime.utcnow, nullable=False)
    archivada_en = db.Column(timestamp_type)


class ClassroomStudent(db.Model):
    __tablename__ = 'matriculas_aula'
    __table_args__ = (
        db.ForeignKeyConstraint(['id_espacio', 'id_aula'], ['aulas.id_espacio', 'aulas.id_aula'], ondelete='CASCADE'),
        db.ForeignKeyConstraint(['id_espacio', 'id_alumno'], ['alumnos.id_espacio', 'alumnos.id_alumno'], ondelete='CASCADE'),
        mysql_table_options.copy(),
    )

    space_id = db.Column('id_espacio', db.String(50), primary_key=True)
    classroom_id = db.Column('id_aula', db.String(50), primary_key=True)
    child_id = db.Column('id_alumno', db.String(50), primary_key=True)
    iniciada_en = db.Column(timestamp_type, default=datetime.utcnow, primary_key=True)
    finalizada_en = db.Column(timestamp_type)


class LearningAssignment(db.Model):
    __tablename__ = ASIGNACIONES.nombre
    __table_args__ = (
        db.ForeignKeyConstraint(
            ['space_id', 'owner_id'], ['membresias_espacio.id_espacio', 'membresias_espacio.id_cuenta'],
        ),
        db.ForeignKeyConstraint(
            ['space_id', 'child_id'], ['alumnos.id_espacio', 'alumnos.id_alumno'], ondelete='CASCADE',
        ),
        db.ForeignKeyConstraint(
            ['space_id', 'session_id', 'child_id', 'activity'],
            ['sesiones_actividad.space_id', 'sesiones_actividad.id', 'sesiones_actividad.child_id',
             'sesiones_actividad.version_id'], ondelete='CASCADE',
        ),
        db.UniqueConstraint('space_id', 'owner_id', 'client_id', name='solicitud_por_responsable'),
        db.Index('asignaciones_por_alumno', 'space_id', 'child_id', 'created_at', 'id'),
        mysql_table_options.copy(),
    )

    id = ASIGNACIONES.columna('id', db.String(32), primary_key=True)
    space_id = ASIGNACIONES.columna('space_id', db.String(50), nullable=False)
    owner_id = ASIGNACIONES.columna('owner_id', db.String(50), nullable=False)
    child_id = ASIGNACIONES.columna('child_id', db.String(50), nullable=False)
    client_id = ASIGNACIONES.columna('client_id', db.String(64), nullable=False)
    activity = ASIGNACIONES.columna('activity', db.String(50), db.ForeignKey('versiones_actividad.id_version_actividad'), nullable=False)
    expected_rounds = ASIGNACIONES.columna('expected_rounds', db.SmallInteger, nullable=False)
    completed_rounds = ASIGNACIONES.columna('completed_rounds', db.SmallInteger, nullable=False, default=0)
    elapsed_seconds = ASIGNACIONES.columna('elapsed_seconds', db.Integer, nullable=False, default=0)
    created_at = ASIGNACIONES.columna('created_at', timestamp_type, nullable=False)
    started_at = ASIGNACIONES.columna('started_at', timestamp_type)
    updated_at = ASIGNACIONES.columna('updated_at', timestamp_type)
    submitted_at = ASIGNACIONES.columna('submitted_at', timestamp_type)
    completed_at = ASIGNACIONES.columna('completed_at', timestamp_type)
    demographics = ASIGNACIONES.columna('demographics', db.JSON, nullable=False)
    result_id = ASIGNACIONES.columna('result_id', db.Integer, RESULTADOS.referencia('id', ondelete='SET NULL'), unique=True)
    session_id = ASIGNACIONES.columna('session_id', db.String(50))


class VersionActividad(db.Model):
    __tablename__ = 'versiones_actividad'
    __table_args__ = (
        db.UniqueConstraint('codigo_actividad', 'version', name='version_por_actividad'),
        mysql_table_options.copy(),
    )

    id = db.Column('id_version_actividad', db.String(50), primary_key=True)
    codigo_actividad = db.Column(db.String(50), nullable=False)
    version = db.Column(db.String(32), nullable=False)
    tipo_actividad = db.Column(db.String(16), nullable=False)
    nombre = db.Column(db.String(120), nullable=False)
    rondas_esperadas = db.Column(db.SmallInteger, nullable=False)
    publicado_en = db.Column(timestamp_type, default=datetime.utcnow, nullable=False)


class LearningRound(db.Model):
    __tablename__ = RONDAS_ASIGNADAS.nombre
    __table_args__ = mysql_table_options.copy()

    assignment_id = RONDAS_ASIGNADAS.columna('assignment_id', db.String(32), ASIGNACIONES.referencia('id', ondelete='CASCADE'), primary_key=True)
    ordinal = RONDAS_ASIGNADAS.columna('ordinal', db.SmallInteger, primary_key=True)
    metrics = RONDAS_ASIGNADAS.columna('metrics', db.JSON, nullable=False)


class StudentAccessCode(db.Model):
    __tablename__ = CODIGOS.nombre
    __table_args__ = mysql_table_options.copy()

    digest = CODIGOS.columna('digest', db.String(64), primary_key=True)
    assignment_id = CODIGOS.columna('assignment_id', db.String(32), ASIGNACIONES.referencia('id', ondelete='CASCADE'), nullable=False, index=True)
    expires_at = CODIGOS.columna('expires_at', timestamp_type, nullable=False, index=True)
    closed_at = CODIGOS.columna('closed_at', timestamp_type)


class StudentSession(db.Model):
    __tablename__ = SESIONES_ALUMNO.nombre
    __table_args__ = mysql_table_options.copy()

    assignment_id = SESIONES_ALUMNO.columna('assignment_id', db.String(32), ASIGNACIONES.referencia('id', ondelete='CASCADE'), primary_key=True)
    token_hash = SESIONES_ALUMNO.columna('token_hash', db.String(64), nullable=False, unique=True)
    expires_at = SESIONES_ALUMNO.columna('expires_at', timestamp_type, nullable=False)
    speech_requests = SESIONES_ALUMNO.columna('speech_requests', db.SmallInteger, nullable=False, default=0)


class StudentCodeRate(db.Model):
    __tablename__ = LIMITES.nombre
    __table_args__ = mysql_table_options.copy()

    scope = LIMITES.columna('scope', db.String(80), primary_key=True)
    window = LIMITES.columna('window', db.BigInteger, primary_key=True, index=True)
    attempts = LIMITES.columna('attempts', db.Integer, nullable=False, default=0)
