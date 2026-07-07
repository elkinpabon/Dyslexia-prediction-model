from flask import Flask
from flask_cors import CORS
from flask_migrate import Migrate
from app.config import Config, DevelopmentConfig
from app.models.database import db
import os

migrate = Migrate()

def create_app(config_class=None):
    """Factory para crear la aplicación Flask"""
    app = Flask(__name__)
    
    # Cargar configuración
    if config_class is None:
        env = os.getenv('FLASK_ENV', 'development')
        config_class = DevelopmentConfig if env == 'development' else Config
    
    app.config.from_object(config_class)
    
    # Inicializar extensiones
    db.init_app(app)
    migrate.init_app(app, db)
    
    # Configurar CORS
    CORS(app, resources={
        r"/api/*": {
            "origins": app.config['CORS_ORIGINS'],
            "methods": ["GET", "POST", "PUT", "DELETE", "OPTIONS"],
            "allow_headers": ["Content-Type", "Authorization", "X-Api-Key"]
        }
    })
    
    # Registrar blueprints
    from app.routes import api_bp
    app.register_blueprint(api_bp)

    # ---- Autenticación por API key ----
    # Todos los endpoints /api/* (salvo /api/health y preflights CORS)
    # requieren el header X-Api-Key: la API expone datos de menores.
    @app.before_request
    def require_api_key():
        from flask import jsonify, request
        if request.method == 'OPTIONS':
            return None
        if not request.path.startswith('/api/'):
            return None
        if request.path == '/api/health':
            return None
        if request.headers.get('X-Api-Key') != app.config['API_KEY']:
            return jsonify({
                "success": False,
                "message": "No autorizado: falta o es inválida la X-Api-Key",
                "error_code": "UNAUTHORIZED",
            }), 401
    
    # Manejador para cerrar transacciones después de cada request
    @app.teardown_appcontext
    def shutdown_session(exception=None):
        """Cierra la sesión de BD después de cada request"""
        if exception is not None:
            print(f"❌ Excepción en request: {exception}")
            db.session.rollback()
        db.session.remove()
    
    # Crear tablas si no existen. Es idempotente (CREATE TABLE IF NOT
    # EXISTS), y en producción es imprescindible: sin esto un despliegue
    # nuevo arranca con la BD vacía y falla al guardar resultados.
    with app.app_context():
        db.create_all()

    return app
