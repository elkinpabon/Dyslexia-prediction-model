import logging
import os

from flask import Flask, abort, send_from_directory
from pathlib import Path
from flask_cors import CORS

from app.config import Config, DevelopmentConfig
from app.models.database import db
from app.models.nombres_esquema import ESQUEMA_EN_ESPANOL, TABLAS_OPERATIVAS, USUARIOS

logger = logging.getLogger(__name__)


def create_app(config_class=None):
    """Factory para crear la aplicación Flask"""
    # El panel compilado usa /static; desactivar la ruta predeterminada de
    # Flask evita que oculte los archivos de React empaquetados.
    app = Flask(__name__, static_folder=None)

    # Cargar configuración
    if config_class is None:
        env = os.getenv('FLASK_ENV', 'development')
        config_class = DevelopmentConfig if env == 'development' else Config

    app.config.from_object(config_class)

    # Un despliegue público nunca debe arrancar con la base local ni las
    # credenciales de desarrollo, aunque falte una variable de entorno.
    if os.getenv('FLASK_ENV') == 'production' and not app.config['TESTING']:
        from app.config import Config
        if Config.SQLALCHEMY_DATABASE_URI.get_backend_name() == 'sqlite':
            raise RuntimeError('Producción requiere una base remota configurada.')
        if (app.config['SECRET_KEY'] == 'dev-secret-key-change-in-production'
                or app.config['ADMIN_PASSWORD'] == 'admin-dev-password'):
            raise RuntimeError('Producción requiere credenciales de administración configuradas.')
        if ESQUEMA_EN_ESPANOL and not (
            app.config['APK_ESQUEMA_ESCOLAR'] and app.config['AUTENTICACION_ESQUEMA_ESCOLAR']
        ):
            raise RuntimeError('La persistencia en español requiere autenticación y APK en el MER.')

    # Inicializar extensiones
    db.init_app(app)
    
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
    from app.routes.speech import init_speech
    init_speech(app)
    from app.routes.mobile import mobile_bp
    app.register_blueprint(mobile_bp)
    from app.routes.learning import learning_bp
    app.register_blueprint(learning_bp)
    from app.routes.apk_updates import apk_updates_bp
    app.register_blueprint(apk_updates_bp)

    # El panel empaquetado comparte origen HTTPS con /api en Azure.
    panel_dir = Path(os.getenv('PANEL_STATIC_DIR', ''))
    if os.getenv('PANEL_STATIC_DIR') and (panel_dir / 'index.html').is_file():
        @app.get('/')
        @app.get('/<path:asset>')
        def panel(asset='index.html'):
            if asset == 'api' or asset.startswith('api/'):
                abort(404)
            candidate = panel_dir / asset
            if candidate.is_file() and candidate.resolve().is_relative_to(panel_dir.resolve()):
                return send_from_directory(panel_dir, asset)
            if '.' in Path(asset).name:
                abort(404)
            return send_from_directory(panel_dir, 'index.html')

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
        if app.config['DATOS_EN_MANTENIMIENTO']:
            return jsonify({
                'success': False,
                'message': 'La base de datos está en mantenimiento. Intenta de nuevo en unos minutos.',
                'error_code': 'MANTENIMIENTO',
            }), 503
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
            logger.error("Excepción en request: %s", exception)
            db.session.rollback()
        db.session.remove()

    # Manejador global de errores: nunca filtrar detalles internos al
    # cliente (los endpoints ya loguean la excepción completa).
    @app.errorhandler(500)
    def internal_server_error(error):
        from flask import jsonify
        return jsonify({
            "success": False,
            "message": "Error interno del servidor",
            "error_code": "INTERNAL_ERROR",
        }), 500
    
    # Crear tablas si no existen. Es idempotente (CREATE TABLE IF NOT
    # EXISTS), y en producción es imprescindible: sin esto un despliegue
    # nuevo arranca con la BD vacía y falla al guardar resultados.
    with app.app_context():
        if db.engine.dialect.name == 'sqlite':
            from sqlalchemy import event

            @event.listens_for(db.engine, 'connect')
            def enable_sqlite_foreign_keys(connection, _):
                connection.execute('PRAGMA foreign_keys = ON')

        if db.engine.dialect.name == 'sqlite':
            db.create_all()
        elif ESQUEMA_EN_ESPANOL:
            from sqlalchemy import inspect

            vigentes = {tabla.nueva for tabla in TABLAS_OPERATIVAS}
            vigentes.update({
                'cuentas', 'sesiones_acceso', 'recuperaciones_contrasena',
                'publicaciones_apk', 'canales_apk',
            })
            if not vigentes.issubset(inspect(db.engine).get_table_names()):
                raise RuntimeError('Faltan tablas del esquema en español. Aplica el traslado antes de activar la API.')
        else:
            from sqlalchemy import inspect

            esquema = inspect(db.engine)
            if esquema.has_table(USUARIOS.nueva) and not esquema.has_table(USUARIOS.anterior):
                raise RuntimeError('El esquema anterior está archivado. Configura PERSISTENCIA_EN_ESPANOL=true.')
            # En TiDB estas tablas se instalan con las claves e índices
            # de la migración versionada, antes de activar el flujo.
            tablas_del_mer = {
                'cuentas', 'sesiones_acceso', 'recuperaciones_contrasena',
                'publicaciones_apk', 'canales_apk',
            }
            db.metadata.create_all(
                db.engine,
                tables=[tabla for tabla in db.metadata.sorted_tables if tabla.name not in tablas_del_mer],
            )

    return app
