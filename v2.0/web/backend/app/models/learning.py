"""Extensión escolar compatible con las cuentas y perfiles existentes."""

from app.models.database import db, mysql_table_options, timestamp_type
from app.models.nombres_esquema import (
    ASIGNACIONES, CODIGOS, GRUPOS, INSCRIPCIONES, LIMITES, NINOS, RESULTADOS,
    ROLES, RONDAS_ASIGNADAS, SESIONES_ALUMNO,
)


class AdultLearningProfile(db.Model):
    __tablename__ = ROLES.nombre
    __table_args__ = mysql_table_options.copy()

    account_id = ROLES.columna('account_id', db.String(50), db.ForeignKey('cuentas.id_cuenta', ondelete='CASCADE'), primary_key=True)
    is_teacher = ROLES.columna('is_teacher', db.Boolean, nullable=False, default=False)


class Classroom(db.Model):
    __tablename__ = GRUPOS.nombre
    __table_args__ = (
        db.UniqueConstraint('owner_id', 'name', name='uq_classroom_owner_name'),
        mysql_table_options.copy(),
    )

    id = GRUPOS.columna('id', db.String(32), primary_key=True)
    owner_id = GRUPOS.columna('owner_id', db.String(50), db.ForeignKey('cuentas.id_cuenta', ondelete='CASCADE'), nullable=False)
    name = GRUPOS.columna('name', db.String(100), nullable=False)


class ClassroomStudent(db.Model):
    __tablename__ = INSCRIPCIONES.nombre
    __table_args__ = mysql_table_options.copy()

    child_id = INSCRIPCIONES.columna('child_id', db.String(50), NINOS.referencia('id', ondelete='CASCADE'), primary_key=True)
    classroom_id = INSCRIPCIONES.columna('classroom_id', db.String(32), GRUPOS.referencia('id', ondelete='CASCADE'), nullable=False)


class LearningAssignment(db.Model):
    __tablename__ = ASIGNACIONES.nombre
    __table_args__ = (
        db.UniqueConstraint('owner_id', 'client_id', name='uq_learning_assignment_client'),
        db.Index('ix_learning_assignment_child', 'owner_id', 'child_id', 'created_at', 'id'),
        mysql_table_options.copy(),
    )

    id = ASIGNACIONES.columna('id', db.String(32), primary_key=True)
    owner_id = ASIGNACIONES.columna('owner_id', db.String(50), db.ForeignKey('cuentas.id_cuenta', ondelete='CASCADE'), nullable=False)
    child_id = ASIGNACIONES.columna('child_id', db.String(50), NINOS.referencia('id', ondelete='CASCADE'), nullable=False)
    client_id = ASIGNACIONES.columna('client_id', db.String(64), nullable=False)
    activity = ASIGNACIONES.columna('activity', db.String(48), nullable=False)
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
