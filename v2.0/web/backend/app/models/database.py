"""
Modelos de base de datos para el sistema de predicción de dislexia
"""
from datetime import date, datetime
from sqlalchemy.types import TypeDecorator
from flask_sqlalchemy import SQLAlchemy
from sqlalchemy.dialects.mysql import DATETIME, DOUBLE
from sqlalchemy.orm import column_property

from app.models.nombres_esquema import RESULTADOS, RONDAS

db = SQLAlchemy()

# SQLite conserva microsegundos y números de doble precisión. Estas variantes
# mantienen ese contrato al trasladar los registros a MySQL/TiDB.
timestamp_type = db.DateTime().with_variant(DATETIME(fsp=6), 'mysql')
decimal_type = db.Float().with_variant(DOUBLE(asdecimal=False), 'mysql')
mysql_table_options = {'mysql_charset': 'utf8mb4', 'mysql_collate': 'utf8mb4_bin'}


class User(db.Model):
    """Cuenta y perfil adulto del modelo escolar."""
    __tablename__ = 'cuentas'
    __table_args__ = mysql_table_options.copy()
    
    id = db.Column('id_cuenta', db.String(50), primary_key=True)
    name = db.Column('nombre_visible', db.String(100), nullable=False)
    age = db.Column('edad_declarada', db.SmallInteger)
    gender = db.Column('genero', db.String(10), nullable=False, default='Unknown', server_default='Unknown')
    native_lang = db.Column('espanol_materno', db.Boolean, default=True, server_default='1')
    other_lang = db.Column('otro_idioma', db.Boolean, default=False, server_default='0')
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
    
    # Relaciones
    children = db.relationship('Child', backref='parent', lazy=True, cascade='all, delete-orphan')
    membresias = db.relationship('MembresiaEspacio', cascade='all, delete-orphan')
    espacio_personal = db.relationship(
        'Espacio', uselist=False, cascade='all, delete-orphan',
        primaryjoin="and_(User.id == foreign(Espacio.id), Espacio.tipo == 'personal')",
    )
    learning_profile = db.relationship(
        'MembresiaEspacio', uselist=False, viewonly=True,
        primaryjoin='and_(User.id == MembresiaEspacio.account_id, User.id == MembresiaEspacio.espacio_id)',
    )

    def profile(self):
        from sqlalchemy import inspect
        from app.services.learning_service import adult_role

        is_teacher = (adult_role(self.id) if 'learning_profile' in inspect(self).unloaded
                      else bool(self.learning_profile and self.learning_profile.is_teacher))
        return {
            **self.to_dict(),
            'username': self.username,
            'email': self.email,
            'is_teacher': is_teacher,
        }
    
    def to_dict(self):
        return {
            'id': self.id,
            'name': self.name,
            'age': self.age,
            'gender': self.gender,
            'native_lang': self.native_lang,
            'other_lang': self.other_lang,
            'created_at': self.created_at.isoformat() if self.created_at else None,
            'updated_at': self.updated_at.isoformat() if self.updated_at else None,
        }


def edad_en(nacimiento, hoy=None):
    """Años cumplidos hoy por quien nació en la fecha indicada."""
    hoy = hoy or date.today()
    return hoy.year - nacimiento.year - ((hoy.month, hoy.day) < (nacimiento.month, nacimiento.day))


class Child(db.Model):
    """Alumno y datos de sincronización del perfil móvil."""
    __tablename__ = 'alumnos'
    __table_args__ = (
        db.UniqueConstraint('id_espacio', 'id_alumno', name='alumno_por_espacio'),
        db.UniqueConstraint('id_titular_app', 'id_dispositivo', name='dispositivo_por_titular'),
        mysql_table_options.copy(),
    )
    
    id = db.Column('id_alumno', db.String(50), primary_key=True)
    space_id = db.Column('id_espacio', db.String(50), db.ForeignKey('espacios.id_espacio'), nullable=False)
    user_id = db.Column('id_titular_app', db.String(50), db.ForeignKey('cuentas.id_cuenta'))
    name = db.Column('nombre_uso', db.String(100), nullable=False)
    age = db.Column('edad_declarada', db.SmallInteger)
    gender = db.Column('genero_informado', db.String(16))
    birth_date = db.Column('fecha_nacimiento', db.Date)
    age_declared_on = db.Column('edad_declarada_el', db.Date)
    native_lang = db.Column('espanol_lengua_materna', db.Boolean, nullable=False, default=True)
    other_lang = db.Column('habla_otro_idioma', db.Boolean, nullable=False, default=False)
    consent = db.Column('consentimiento_historico', db.Boolean, nullable=False, default=False)
    client_id = db.Column('id_dispositivo', db.String(128))
    notes = db.Column('notas', db.Text)
    status = db.Column('estado', db.String(20), nullable=False, default='activo')
    created_at = db.Column('creado_en', timestamp_type, default=datetime.utcnow, nullable=False)
    updated_at = db.Column('actualizado_en', timestamp_type, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)
    
    @property
    def current_age(self):
        """Con fecha de nacimiento la edad avanza; si no, vale la declarada."""
        return edad_en(self.birth_date) if self.birth_date else self.age

    def to_dict(self):
        return {
            'id': self.id,
            'user_id': self.user_id,
            'name': self.name,
            'age': self.current_age,
            'gender': self.gender,
            'birth_date': self.birth_date.isoformat() if self.birth_date else None,
            'created_at': self.created_at.isoformat() if self.created_at else None,
            'updated_at': self.updated_at.isoformat() if self.updated_at else None,
        }

    def profile(self):
        return {
            **self.to_dict(),
            'client_id': self.client_id or self.id,
            'native_lang': self.native_lang,
            'other_lang': self.other_lang,
            'consent': self.consent,
            'notes': self.notes,
        }


class VersionModelo(db.Model):
    __tablename__ = 'versiones_modelo'
    __table_args__ = mysql_table_options.copy()

    id = db.Column('id_version_modelo', db.String(50), primary_key=True)
    codigo_modelo = db.Column(db.String(50), nullable=False)
    version = db.Column(db.String(32), nullable=False)
    referencia_artefacto = db.Column(db.String(255), nullable=False)
    publicado_en = db.Column(timestamp_type, default=datetime.utcnow, nullable=False)


class SesionActividad(db.Model):
    __tablename__ = 'sesiones_actividad'
    __table_args__ = (
        db.ForeignKeyConstraint(['space_id', 'child_id'], ['alumnos.id_espacio', 'alumnos.id_alumno'], ondelete='CASCADE'),
        db.ForeignKeyConstraint(
            ['space_id', 'owner_id'], ['membresias_espacio.id_espacio', 'membresias_espacio.id_cuenta'],
            ondelete='CASCADE',
        ),
        db.UniqueConstraint('space_id', 'id', 'version_id', name='sesion_por_version'),
        db.UniqueConstraint('space_id', 'id', 'child_id', 'version_id', name='sesion_por_alumno_y_version'),
        db.UniqueConstraint('space_id', 'client_id', name='intento_por_espacio'),
        mysql_table_options.copy(),
    )

    space_id = db.Column('id_espacio', db.String(50), key='space_id', primary_key=True)
    id = db.Column('id_sesion_actividad', db.String(50), key='id', primary_key=True)
    child_id = db.Column('id_alumno', db.String(50), key='child_id')
    version_id = db.Column('id_version_actividad', db.String(50), db.ForeignKey('versiones_actividad.id_version_actividad'),
                           key='version_id', nullable=False)
    owner_id = db.Column('supervisada_por_cuenta', db.String(50), key='owner_id', nullable=False)
    client_id = db.Column('id_intento_dispositivo', db.String(128), key='client_id', nullable=False)
    origen = db.Column(db.String(16), nullable=False)
    edad_durante_actividad = db.Column(db.SmallInteger)
    genero_durante_actividad = db.Column(db.String(16))
    espanol_materno_durante_actividad = db.Column(db.Boolean)
    otro_idioma_durante_actividad = db.Column(db.Boolean)
    finalizada_en = db.Column(timestamp_type, nullable=False, default=datetime.utcnow)
    recibida_en = db.Column(timestamp_type, nullable=False, default=datetime.utcnow)
    duracion_ms = db.Column(db.Integer)
    responsable = db.relationship(User, primaryjoin='foreign(SesionActividad.owner_id) == User.id', viewonly=True)


class AlertaOrientativa(TypeDecorator):
    impl = db.Boolean
    cache_ok = True

    def process_bind_param(self, value, dialect):
        return value == 'SÍ' if value is not None else None

    def process_result_value(self, value, dialect):
        return ('SÍ' if value else 'NO') if value is not None else None


class TrabajoCribado(db.Model):
    __tablename__ = 'trabajos_cribado'
    __table_args__ = (
        db.ForeignKeyConstraint(['space_id', 'session_id'], ['sesiones_actividad.space_id', 'sesiones_actividad.id'],
                                ondelete='CASCADE'),
        mysql_table_options.copy(),
    )

    space_id = db.Column('id_espacio', db.String(50), key='space_id', primary_key=True)
    session_id = db.Column('id_sesion_actividad', db.String(50), key='session_id', primary_key=True)
    estado = db.Column(db.String(24), nullable=False, default='pendiente')
    intentos_tecnicos = db.Column(db.Integer, nullable=False, default=0)
    proximo_intento_en = db.Column(timestamp_type)
    reserva_vence_en = db.Column(timestamp_type)
    codigo_ultimo_error = db.Column(db.String(64))
    creado_en = db.Column(timestamp_type, default=datetime.utcnow, nullable=False)
    actualizado_en = db.Column(timestamp_type, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)


class PorcentajeRiesgo(TypeDecorator):
    impl = db.Numeric(12, 9)
    cache_ok = True

    def process_bind_param(self, value, dialect):
        return value / 100 if value is not None else None

    def process_result_value(self, value, dialect):
        return float(value * 100) if value is not None else None


class TestResult(db.Model):
    """Modelo de Resultado de Prueba"""
    __tablename__ = RESULTADOS.nombre
    __table_args__ = (
        db.ForeignKeyConstraint(['space_id', 'session_id'], ['sesiones_actividad.space_id', 'sesiones_actividad.id'],
                                ondelete='CASCADE'),
        db.UniqueConstraint('space_id', 'session_id', name='resultado_por_sesion'),
        mysql_table_options.copy(),
    )

    id = RESULTADOS.columna('id', db.Integer, primary_key=True, autoincrement=True)
    space_id = RESULTADOS.columna('space_id', db.String(50), nullable=False)
    session_id = RESULTADOS.columna('session_id', db.String(50), nullable=False)
    model_id = RESULTADOS.columna('model_id', db.String(50), db.ForeignKey('versiones_modelo.id_version_modelo'), nullable=False)
    user_id = column_property(
        db.select(SesionActividad.owner_id)
        .where(SesionActividad.space_id == space_id, SesionActividad.id == session_id)
        .correlate_except(SesionActividad).scalar_subquery()
    )
    child_id = column_property(
        db.select(SesionActividad.child_id)
        .where(SesionActividad.space_id == space_id, SesionActividad.id == session_id)
        .correlate_except(SesionActividad).scalar_subquery()
    )
    
    # Información de la prueba
    activity_id = RESULTADOS.columna('activity_id', db.String(50), nullable=False)
    activity_name = RESULTADOS.columna('activity_name', db.String(100), nullable=False)
    
    # Resultados del modelo
    result = RESULTADOS.columna('result', AlertaOrientativa(), nullable=False)
    probability = RESULTADOS.columna('probability', PorcentajeRiesgo(), nullable=False)
    confidence = RESULTADOS.columna('confidence', decimal_type, nullable=False)
    risk_level = RESULTADOS.columna('risk_level', db.String(20), nullable=False)
    
    # Detalles de la ejecución
    duration_seconds = RESULTADOS.columna('duration_seconds', db.Integer)
    total_clicks = RESULTADOS.columna('total_clicks', db.Integer)
    total_hits = RESULTADOS.columna('total_hits', db.Integer)
    total_misses = RESULTADOS.columna('total_misses', db.Integer)
    
    # Datos completos en JSON
    details = RESULTADOS.columna('details', db.JSON)
    
    # Timestamps
    timestamp = RESULTADOS.columna('timestamp', timestamp_type, default=datetime.utcnow, nullable=False)
    created_at = RESULTADOS.columna('created_at', timestamp_type, default=datetime.utcnow, nullable=False)
    sesion = db.relationship(SesionActividad)
    rounds = db.relationship(
        'ActivityRound', viewonly=True, order_by='ActivityRound.round_number',
        primaryjoin='and_(TestResult.space_id == foreign(ActivityRound.space_id), '
                    'TestResult.session_id == foreign(ActivityRound.session_id))',
    )

    @property
    def user(self):
        return self.sesion.responsable
    
    def to_dict(self):
        return {
            'id': self.id,
            'user_id': self.user_id,
            'child_id': self.child_id,
            'activity_id': self.activity_id,
            'activity_name': self.activity_name,
            'result': self.result,
            'probability': self.probability,
            'confidence': self.confidence,
            'risk_level': self.risk_level,
            'duration_seconds': self.duration_seconds,
            'total_clicks': self.total_clicks,
            'total_hits': self.total_hits,
            'total_misses': self.total_misses,
            'details': self.details,
            'timestamp': self.timestamp.isoformat() if self.timestamp else None,
            'created_at': self.created_at.isoformat() if self.created_at else None,
        }


class ActivityRound(db.Model):
    """Modelo de Ronda de Actividad"""
    __tablename__ = RONDAS.nombre
    __table_args__ = (
        db.ForeignKeyConstraint(
            ['space_id', 'session_id', 'version_id'],
            ['sesiones_actividad.space_id', 'sesiones_actividad.id', 'sesiones_actividad.version_id'],
            ondelete='CASCADE',
        ),
        db.UniqueConstraint('space_id', 'session_id', 'round_number', name='ronda_por_sesion'),
        mysql_table_options.copy(),
    )
    
    id = RONDAS.columna('id', db.Integer, primary_key=True, autoincrement=True)
    space_id = RONDAS.columna('space_id', db.String(50), nullable=False)
    session_id = RONDAS.columna('session_id', db.String(50), nullable=False)
    version_id = RONDAS.columna('version_id', db.String(50), nullable=False)
    
    round_number = RONDAS.columna('round_number', db.Integer, nullable=False)
    clicks = RONDAS.columna('clicks', db.Integer, default=0)
    hits = RONDAS.columna('hits', db.Integer, default=0)
    misses = RONDAS.columna('misses', db.Integer, default=0)
    score = RONDAS.columna('score', decimal_type, default=0.0)
    attempts = RONDAS.columna('attempts', db.Integer, default=0)
    time_seconds = RONDAS.columna('time_seconds', decimal_type, default=0.0)
    
    created_at = RONDAS.columna('created_at', timestamp_type, default=datetime.utcnow, nullable=False)
    
    test_result = db.relationship(
        TestResult, uselist=False, viewonly=True,
        primaryjoin='and_(TestResult.space_id == foreign(ActivityRound.space_id), '
                    'TestResult.session_id == foreign(ActivityRound.session_id))',
    )
    
    def to_dict(self):
        return {
            'id': self.id,
            'test_result_id': self.test_result.id if self.test_result else None,
            'round_number': self.round_number,
            'clicks': self.clicks,
            'hits': self.hits,
            'misses': self.misses,
            'score': self.score,
            'attempts': self.attempts,
            'time_seconds': self.time_seconds,
            'created_at': self.created_at.isoformat() if self.created_at else None,
        }
