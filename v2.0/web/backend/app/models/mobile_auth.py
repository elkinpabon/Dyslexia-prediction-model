"""Cuentas móviles y sesiones; separados de los perfiles demográficos existentes."""

from datetime import datetime

from app.models.database import User, db, mysql_table_options, timestamp_type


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
