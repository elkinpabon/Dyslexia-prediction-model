"""Cuentas móviles y sesiones; separados de los perfiles demográficos existentes."""

from datetime import datetime

from app.models.database import Child, User, db, mysql_table_options, timestamp_type
from app.models.nombres_esquema import ALUMNOS_MOVIL, NINOS


class SesionAcceso(db.Model):
    __tablename__ = 'sesiones_acceso'
    __table_args__ = mysql_table_options.copy()

    id = db.Column('id_sesion_acceso', db.String(32), primary_key=True)
    account_id = db.Column('id_cuenta', db.String(50), db.ForeignKey('cuentas.id_cuenta'), nullable=False, index=True)
    access_hash = db.Column('huella_acceso', db.CHAR(64), unique=True, nullable=False)
    refresh_hash = db.Column('huella_renovacion', db.CHAR(64), unique=True, nullable=False)
    access_expires_at = db.Column('acceso_vence_en', timestamp_type, nullable=False)
    refresh_expires_at = db.Column('renovacion_vence_en', timestamp_type, nullable=False)
    revoked_at = db.Column('revocada_en', timestamp_type)
    created_at = db.Column('creada_en', timestamp_type, default=datetime.utcnow, nullable=False)
    account = db.relationship(User, backref=db.backref('sesiones', cascade='all, delete-orphan'))


class RecuperacionContrasena(db.Model):
    __tablename__ = 'recuperaciones_contrasena'
    __table_args__ = mysql_table_options.copy()

    id = db.Column('id_recuperacion', db.String(32), primary_key=True)
    account_id = db.Column('id_cuenta', db.String(50), db.ForeignKey('cuentas.id_cuenta'), nullable=False, index=True)
    token_hash = db.Column('huella_codigo', db.CHAR(64), unique=True, nullable=False)
    expires_at = db.Column('vence_en', timestamp_type, nullable=False)
    used_at = db.Column('usada_en', timestamp_type)
    account = db.relationship(User, backref=db.backref('recuperaciones', cascade='all, delete-orphan'))


class MobileChildProfile(db.Model):
    __tablename__ = ALUMNOS_MOVIL.nombre
    __table_args__ = (
        db.UniqueConstraint('owner_id', 'client_id', name='dispositivo_por_titular'),
        mysql_table_options.copy(),
    )
    child_id = ALUMNOS_MOVIL.columna('child_id', db.String(50), NINOS.referencia('id'), primary_key=True)
    owner_id = ALUMNOS_MOVIL.columna('owner_id', db.String(50), db.ForeignKey('cuentas.id_cuenta'), nullable=False)
    client_id = ALUMNOS_MOVIL.columna('client_id', db.String(128), nullable=False)
    native_lang = ALUMNOS_MOVIL.columna('native_lang', db.Boolean, nullable=False, default=True)
    other_lang = ALUMNOS_MOVIL.columna('other_lang', db.Boolean, nullable=False, default=False)
    consent = ALUMNOS_MOVIL.columna('consent', db.Boolean, nullable=False, default=False)
    notes = ALUMNOS_MOVIL.columna('notes', db.Text)
    child = db.relationship(Child, backref=db.backref('mobile_profile', uselist=False, cascade='all, delete-orphan'))


def child_profile(child):
    profile = child.mobile_profile
    return {**child.to_dict(),
            'client_id': profile.client_id if profile else child.id,
            'native_lang': profile.native_lang if profile else True,
            'other_lang': profile.other_lang if profile else False,
            'consent': profile.consent if profile else False,
            'notes': profile.notes if profile else None}
