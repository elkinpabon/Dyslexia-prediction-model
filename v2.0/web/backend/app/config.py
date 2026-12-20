import os
from pathlib import Path
from dotenv import load_dotenv
from app.database_config import database_settings

_backend_root = Path(__file__).resolve().parent.parent
load_dotenv()
load_dotenv(_backend_root.parent.parent / '.env.local')
load_dotenv(_backend_root / '.env.database.local')

class Config:
    """Configuración base"""
    DEBUG = False
    TESTING = False
    DATOS_EN_MANTENIMIENTO = os.getenv('DATOS_EN_MANTENIMIENTO', 'false').lower() == 'true'

    # La credencial se carga del entorno; el SDK la lee directamente.
    ELEVENLABS_VOICE_ID = os.getenv('ELEVENLABS_VOICE_ID', 'p7sm2zw5Us66lZr2brDW')
    ELEVENLABS_VOICE_NAME = os.getenv('ELEVENLABS_VOICE_NAME', 'Eva')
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
    ADMIN_TOKEN_REVISION = os.getenv('ADMIN_TOKEN_REVISION', '')
    MOBILE_PASSWORD_ITERATIONS = 600000
    MOBILE_ACCESS_SECONDS = 15 * 60
    MOBILE_REFRESH_SECONDS = 30 * 24 * 3600
    MOBILE_AUTH_MAX_REQUESTS = 30
    AUTENTICACION_ESQUEMA_ESCOLAR = os.getenv('AUTENTICACION_ESQUEMA_ESCOLAR', 'false').lower() == 'true'
    AUTENTICACION_PAUSADA = os.getenv('AUTENTICACION_PAUSADA', 'false').lower() == 'true'
    APK_STORAGE_CONNECTION_STRING = os.getenv('APK_STORAGE_CONNECTION_STRING', '')
    APK_STORAGE_CONTAINER = os.getenv('APK_STORAGE_CONTAINER', 'android-updates')
    APK_SIGNER_SHA256 = os.getenv('APK_SIGNER_SHA256', '')
    APK_PACKAGE_NAME = 'ec.espe.edu.dyslexia_app'
    APK_MAX_BYTES = 150 * 1024 * 1024
    APK_ESQUEMA_ESCOLAR = os.getenv('APK_ESQUEMA_ESCOLAR', 'false').lower() == 'true'
    APK_PUBLICACION_PAUSADA = os.getenv('APK_PUBLICACION_PAUSADA', 'false').lower() == 'true'
    APK_AAPT = os.getenv('APK_AAPT', 'aapt')
    APK_APKSIGNER = os.getenv('APK_APKSIGNER', 'apksigner')
    SMTP_HOST = os.getenv('SMTP_HOST', '')
    SMTP_PORT = int(os.getenv('SMTP_PORT', '587'))
    SMTP_USER = os.getenv('SMTP_USER', '')
    SMTP_PASSWORD = os.getenv('SMTP_PASSWORD', '')
    SMTP_FROM = os.getenv('SMTP_FROM', '')
    SMTP_STARTTLS = os.getenv('SMTP_STARTTLS', 'true').lower() == 'true'

    # Rate limiting simple para los endpoints de prediccion.
    RATE_LIMIT_MAX_REQUESTS = int(os.getenv('RATE_LIMIT_MAX_REQUESTS', 30))
    RATE_LIMIT_WINDOW_SECONDS = int(os.getenv('RATE_LIMIT_WINDOW_SECONDS', 60))

    # Paths
    BASE_DIR = os.path.abspath(os.path.dirname(__file__))
    BACKEND_ROOT = os.path.dirname(BASE_DIR)  # Sube a backend/
    SPEECH_CACHE_DIR = os.getenv('SPEECH_CACHE_DIR', str(Path(BACKEND_ROOT) / '.runtime' / 'speech-cache'))

    # Artefactos versionados; el prototipo usa la red de ml/train_mlp.py.
    # Para desplegar otra versión: exportar ML_MODEL_VERSION=X.Y.Z
    ML_MODEL_VERSION = os.getenv('ML_MODEL_VERSION', '5.0.0')
    ML_ARTIFACTS_DIR = os.path.join(
        BACKEND_ROOT, "ml_artifacts", f"v{ML_MODEL_VERSION}"
    )
    
    # La conexión remota se configura por entorno; SQLite queda para uso local.
    DB_PATH = os.path.join(BACKEND_ROOT, "dyslexia.db")
    _database = database_settings(os.environ, Path(BACKEND_ROOT))
    
    # SQLAlchemy
    SQLALCHEMY_DATABASE_URI = _database.url
    SQLALCHEMY_ENGINE_OPTIONS = _database.engine_options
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
    SQLALCHEMY_ECHO = False

class ProductionConfig(Config):
    """Configuración producción"""
    DEBUG = False
    TESTING = False

class TestingConfig(Config):
    """Configuración testing"""
    DEBUG = True
    TESTING = True
    DATOS_EN_MANTENIMIENTO = False
    AUTENTICACION_ESQUEMA_ESCOLAR = False
    AUTENTICACION_PAUSADA = False
    APK_ESQUEMA_ESCOLAR = False
    APK_PUBLICACION_PAUSADA = False
    SPEECH_CACHE_DIR = None
    MOBILE_PASSWORD_ITERATIONS = 1000
    MOBILE_AUTH_MAX_REQUESTS = 10000
    # Las pruebas nunca heredan la conexión remota ni su pool/TLS.
    SQLALCHEMY_DATABASE_URI = 'sqlite:///:memory:'
    SQLALCHEMY_ENGINE_OPTIONS = {'hide_parameters': True}
