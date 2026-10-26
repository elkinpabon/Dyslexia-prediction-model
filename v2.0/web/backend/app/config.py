import os
from pathlib import Path
from dotenv import load_dotenv

load_dotenv()
load_dotenv(Path(__file__).resolve().parents[3] / '.env.local')

class Config:
    """Configuración base"""
    DEBUG = False
    TESTING = False

    # La credencial se carga del entorno; el SDK la lee directamente.
    ELEVENLABS_VOICE_ID = os.getenv('ELEVENLABS_VOICE_ID', 'tSnfesUMPgbLTdwP0t2V')
    ELEVENLABS_VOICE_NAME = os.getenv('ELEVENLABS_VOICE_NAME', 'Katherine')
    ELEVENLABS_MODEL_ID = os.getenv('ELEVENLABS_MODEL_ID', 'eleven_multilingual_v2')
    
    # Flask
    SECRET_KEY = os.getenv('SECRET_KEY', 'dev-secret-key-change-in-production')

    # Clave compartida con los clientes (app movil y panel admin) via
    # header X-Api-Key. En produccion definir la variable de entorno API_KEY.
    API_KEY = os.getenv('API_KEY', 'dyslexia-dev-key')

    # Credenciales del panel de administracion (POST /api/admin/login).
    # Los endpoints que exponen datos de menores exigen ademas el token
    # firmado que emite ese login. En produccion definir ambas env vars.
    ADMIN_USERNAME = os.getenv('ADMIN_USERNAME', 'admin')
    ADMIN_PASSWORD = os.getenv('ADMIN_PASSWORD', 'admin-dev-password')
    ADMIN_TOKEN_MAX_AGE = int(os.getenv('ADMIN_TOKEN_MAX_AGE', 8 * 3600))

    # Rate limiting simple para los endpoints de prediccion.
    RATE_LIMIT_MAX_REQUESTS = int(os.getenv('RATE_LIMIT_MAX_REQUESTS', 30))
    RATE_LIMIT_WINDOW_SECONDS = int(os.getenv('RATE_LIMIT_WINDOW_SECONDS', 60))

    # Paths
    BASE_DIR = os.path.abspath(os.path.dirname(__file__))
    BACKEND_ROOT = os.path.dirname(BASE_DIR)  # Sube a backend/

    # Artefactos de ML versionados (generados por ml/train.py).
    # Para desplegar otra versión: exportar ML_MODEL_VERSION=X.Y.Z
    ML_MODEL_VERSION = os.getenv('ML_MODEL_VERSION', '4.2.0')
    ML_ARTIFACTS_DIR = os.path.join(
        BACKEND_ROOT, "ml_artifacts", f"v{ML_MODEL_VERSION}"
    )
    
    # Database Configuration - SQLite Local
    # SQLite para desarrollo local sin dependencias externas
    DB_PATH = os.path.join(BACKEND_ROOT, "dyslexia.db")
    
    # SQLAlchemy
    SQLALCHEMY_DATABASE_URI = f"sqlite:///{DB_PATH}"
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    SQLALCHEMY_ECHO = False
    
    # API
    JSON_SORT_KEYS = False
    API_HOST = os.getenv('API_HOST', '0.0.0.0')
    API_PORT = int(os.getenv('API_PORT', 5000))
    
    # CORS
    CORS_ORIGINS = os.getenv('CORS_ORIGINS', 'http://localhost:3000').split(',')

class DevelopmentConfig(Config):
    """Configuración desarrollo"""
    DEBUG = True
    TESTING = False
    SQLALCHEMY_ECHO = True

class ProductionConfig(Config):
    """Configuración producción"""
    DEBUG = False
    TESTING = False

class TestingConfig(Config):
    """Configuración testing"""
    DEBUG = True
    TESTING = True
