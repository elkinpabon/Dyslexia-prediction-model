"""Cuentas móviles y sesiones; separados de los perfiles demográficos existentes."""

from datetime import datetime

from app.models.database import Child, User, db, mysql_table_options, timestamp_type


class MobileAccount(db.Model):
    __tablename__ = 'mobile_accounts'
    __table_args__ = mysql_table_options.copy()
    id = db.Column(db.String(50), db.ForeignKey('users.id'), primary_key=True)
    username = db.Column(db.String(64), nullable=False)
    username_key = db.Column(db.String(128), nullable=False, unique=True)
    email = db.Column(db.String(254), nullable=False)
    email_key = db.Column(db.String(254), nullable=False, unique=True)
    password_hash = db.Column(db.String(512), nullable=False)
    created_at = db.Column(timestamp_type, default=datetime.utcnow, nullable=False)
    user = db.relationship(User, backref=db.backref('mobile_account', uselist=False, cascade='all, delete-orphan'))
    learning_profile = db.relationship(
        'AdultLearningProfile',
        primaryjoin='MobileAccount.id == foreign(AdultLearningProfile.account_id)',
        uselist=False,
        viewonly=True,
    )

    def is_teacher(self):
        from sqlalchemy import inspect

        if 'learning_profile' not in inspect(self).unloaded:
            return bool(self.learning_profile and self.learning_profile.is_teacher)
        from app.services.learning_service import adult_role
        return adult_role(self.id)

    def profile(self):
        return {
            **self.user.to_dict(),
            'username': self.username,
            'email': self.email,
            'is_teacher': self.is_teacher(),
        }


class MobileSession(db.Model):
    __tablename__ = 'mobile_sessions'
    __table_args__ = mysql_table_options.copy()
    id = db.Column(db.String(32), primary_key=True)
    account_id = db.Column(db.String(50), db.ForeignKey('mobile_accounts.id'), nullable=False, index=True)
    access_hash = db.Column(db.String(64), unique=True, nullable=False)
    refresh_hash = db.Column(db.String(64), unique=True, nullable=False)
    access_expires_at = db.Column(timestamp_type, nullable=False)
    refresh_expires_at = db.Column(timestamp_type, nullable=False)
    revoked_at = db.Column(timestamp_type)
    created_at = db.Column(timestamp_type, default=datetime.utcnow, nullable=False)
    account = db.relationship(MobileAccount, backref=db.backref('sessions', cascade='all, delete-orphan'))


class PasswordReset(db.Model):
    __tablename__ = 'mobile_password_resets'
    __table_args__ = mysql_table_options.copy()
    id = db.Column(db.String(32), primary_key=True)
    account_id = db.Column(db.String(50), db.ForeignKey('mobile_accounts.id'), nullable=False, index=True)
    token_hash = db.Column(db.String(64), unique=True, nullable=False)
    expires_at = db.Column(timestamp_type, nullable=False)
    used_at = db.Column(timestamp_type)
    account = db.relationship(MobileAccount, backref=db.backref('password_resets', cascade='all, delete-orphan'))


class Cuenta(db.Model):
    __tablename__ = 'cuentas'
    __table_args__ = mysql_table_options.copy()

    id = db.Column('id_cuenta', db.String(50), primary_key=True)
    name = db.Column('nombre_visible', db.String(100), nullable=False)
    age = db.Column('edad_declarada', db.SmallInteger)
    username = db.Column('usuario', db.String(64))
    username_key = db.Column('usuario_normalizado', db.String(128), unique=True)
    email = db.Column('correo', db.String(254))
    email_key = db.Column('correo_normalizado', db.String(254), unique=True)
    password_hash = db.Column('resumen_contrasena', db.String(512))
    email_verified_at = db.Column('correo_verificado_en', timestamp_type)
    status = db.Column('estado', db.String(20), nullable=False, default='activa')
    created_at = db.Column('creado_en', timestamp_type, default=datetime.utcnow, nullable=False)
    updated_at = db.Column('actualizado_en', timestamp_type, default=datetime.utcnow,
                           onupdate=datetime.utcnow, nullable=False)
    # El historial actual referencia el perfil del tutor con el mismo ID.
    user = db.relationship(
        User,
        primaryjoin='foreign(Cuenta.id) == User.id',
        backref=db.backref('cuenta_escolar', uselist=False, cascade='all, delete-orphan'),
    )
    learning_profile = db.relationship(
        'AdultLearningProfile',
        primaryjoin='Cuenta.id == foreign(AdultLearningProfile.account_id)',
        uselist=False,
        viewonly=True,
    )

    is_teacher = MobileAccount.is_teacher

    def profile(self):
        return {
            **self.user.to_dict(),
            'name': self.name,
            'age': self.age,
            'username': self.username,
            'email': self.email,
            'is_teacher': self.is_teacher(),
        }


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
    account = db.relationship(Cuenta, backref=db.backref('sesiones', cascade='all, delete-orphan'))


class RecuperacionContrasena(db.Model):
    __tablename__ = 'recuperaciones_contrasena'
    __table_args__ = mysql_table_options.copy()

    id = db.Column('id_recuperacion', db.String(32), primary_key=True)
    account_id = db.Column('id_cuenta', db.String(50), db.ForeignKey('cuentas.id_cuenta'), nullable=False, index=True)
    token_hash = db.Column('huella_codigo', db.CHAR(64), unique=True, nullable=False)
    expires_at = db.Column('vence_en', timestamp_type, nullable=False)
    used_at = db.Column('usada_en', timestamp_type)
    account = db.relationship(Cuenta, backref=db.backref('recuperaciones', cascade='all, delete-orphan'))


class MobileChildProfile(db.Model):
    __tablename__ = 'mobile_child_profiles'
    __table_args__ = (db.UniqueConstraint('owner_id', 'client_id', name='uq_mobile_child_client'), mysql_table_options.copy())
    child_id = db.Column(db.String(50), db.ForeignKey('children.id'), primary_key=True)
    owner_id = db.Column(db.String(50), db.ForeignKey('users.id'), nullable=False)
    client_id = db.Column(db.String(128), nullable=False)
    native_lang = db.Column(db.Boolean, nullable=False, default=True)
    other_lang = db.Column(db.Boolean, nullable=False, default=False)
    consent = db.Column(db.Boolean, nullable=False, default=False)
    notes = db.Column(db.Text)
    child = db.relationship(Child, backref=db.backref('mobile_profile', uselist=False, cascade='all, delete-orphan'))


def child_profile(child):
    profile = child.mobile_profile
    return {**child.to_dict(),
            'client_id': profile.client_id if profile else child.id,
            'native_lang': profile.native_lang if profile else True,
            'other_lang': profile.other_lang if profile else False,
            'consent': profile.consent if profile else False,
            'notes': profile.notes if profile else None}
