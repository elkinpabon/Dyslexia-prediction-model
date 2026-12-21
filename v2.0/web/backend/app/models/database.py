"""
Modelos de base de datos para el sistema de predicción de dislexia
"""
from datetime import datetime
from flask_sqlalchemy import SQLAlchemy
from sqlalchemy.dialects.mysql import DATETIME, DOUBLE

from app.models.nombres_esquema import NINOS, RESULTADOS, RONDAS, USUARIOS

db = SQLAlchemy()

# SQLite conserva microsegundos y números de doble precisión. Estas variantes
# mantienen ese contrato al trasladar los registros a MySQL/TiDB.
timestamp_type = db.DateTime().with_variant(DATETIME(fsp=6), 'mysql')
decimal_type = db.Float().with_variant(DOUBLE(asdecimal=False), 'mysql')
mysql_table_options = {'mysql_charset': 'utf8mb4', 'mysql_collate': 'utf8mb4_bin'}


class User(db.Model):
    """Modelo de Usuario"""
    __tablename__ = USUARIOS.nombre
    __table_args__ = mysql_table_options.copy()
    
    id = USUARIOS.columna('id', db.String(50), primary_key=True)
    name = USUARIOS.columna('name', db.String(100), nullable=False)
    age = USUARIOS.columna('age', db.Integer, nullable=False)
    gender = USUARIOS.columna('gender', db.String(10), nullable=False)
    native_lang = USUARIOS.columna('native_lang', db.Boolean, default=True)
    other_lang = USUARIOS.columna('other_lang', db.Boolean, default=False)
    created_at = USUARIOS.columna('created_at', timestamp_type, default=datetime.utcnow, nullable=False)
    updated_at = USUARIOS.columna('updated_at', timestamp_type, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    # Relaciones
    children = db.relationship('Child', backref='parent', lazy=True, cascade='all, delete-orphan')
    test_results = db.relationship('TestResult', backref='user', lazy=True, cascade='all, delete-orphan')
    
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


class Child(db.Model):
    """Modelo de Niño/Hijo"""
    __tablename__ = NINOS.nombre
    __table_args__ = mysql_table_options.copy()
    
    id = NINOS.columna('id', db.String(50), primary_key=True)
    user_id = NINOS.columna('user_id', db.String(50), USUARIOS.referencia('id'), nullable=False)
    name = NINOS.columna('name', db.String(100), nullable=False)
    age = NINOS.columna('age', db.Integer, nullable=False)
    gender = NINOS.columna('gender', db.String(10), nullable=False)
    birth_date = NINOS.columna('birth_date', db.Date)
    created_at = NINOS.columna('created_at', timestamp_type, default=datetime.utcnow, nullable=False)
    updated_at = NINOS.columna('updated_at', timestamp_type, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    # Relaciones
    test_results = db.relationship('TestResult', backref='child', lazy=True, cascade='all, delete-orphan')
    
    def to_dict(self):
        return {
            'id': self.id,
            'user_id': self.user_id,
            'name': self.name,
            'age': self.age,
            'gender': self.gender,
            'birth_date': self.birth_date.isoformat() if self.birth_date else None,
            'created_at': self.created_at.isoformat() if self.created_at else None,
            'updated_at': self.updated_at.isoformat() if self.updated_at else None,
        }


class TestResult(db.Model):
    """Modelo de Resultado de Prueba"""
    __tablename__ = RESULTADOS.nombre
    __table_args__ = mysql_table_options.copy()
    
    id = RESULTADOS.columna('id', db.Integer, primary_key=True, autoincrement=True)
    user_id = RESULTADOS.columna('user_id', db.String(50), USUARIOS.referencia('id'), nullable=False)
    child_id = RESULTADOS.columna('child_id', db.String(50), NINOS.referencia('id'))
    
    # Información de la prueba
    activity_id = RESULTADOS.columna('activity_id', db.String(50), nullable=False)
    activity_name = RESULTADOS.columna('activity_name', db.String(100), nullable=False)
    
    # Resultados del modelo
    result = RESULTADOS.columna('result', db.String(10), nullable=False)
    probability = RESULTADOS.columna('probability', decimal_type, nullable=False)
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
    __table_args__ = mysql_table_options.copy()
    
    id = RONDAS.columna('id', db.Integer, primary_key=True, autoincrement=True)
    test_result_id = RONDAS.columna('test_result_id', db.Integer, RESULTADOS.referencia('id'), nullable=False)
    
    round_number = RONDAS.columna('round_number', db.Integer, nullable=False)
    clicks = RONDAS.columna('clicks', db.Integer, default=0)
    hits = RONDAS.columna('hits', db.Integer, default=0)
    misses = RONDAS.columna('misses', db.Integer, default=0)
    score = RONDAS.columna('score', decimal_type, default=0.0)
    attempts = RONDAS.columna('attempts', db.Integer, default=0)
    time_seconds = RONDAS.columna('time_seconds', decimal_type, default=0.0)
    
    created_at = RONDAS.columna('created_at', timestamp_type, default=datetime.utcnow, nullable=False)
    
    # Relación
    test_result = db.relationship('TestResult', backref=db.backref('rounds', lazy=True, cascade='all, delete-orphan'))
    
    def to_dict(self):
        return {
            'id': self.id,
            'test_result_id': self.test_result_id,
            'round_number': self.round_number,
            'clicks': self.clicks,
            'hits': self.hits,
            'misses': self.misses,
            'score': self.score,
            'attempts': self.attempts,
            'time_seconds': self.time_seconds,
            'created_at': self.created_at.isoformat() if self.created_at else None,
        }
