# ==============================================
#  PUNTO DE ENTRADA - BACKEND FLASK
# ==============================================

import logging
import os

from app import create_app
from app.config import DevelopmentConfig, ProductionConfig

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s: %(message)s",
)

env = os.getenv('FLASK_ENV', 'development')
config = DevelopmentConfig if env == 'development' else ProductionConfig

app = create_app(config)

if __name__ == '__main__':
    from waitress import serve

    # Waitress mantiene la transferencia HTTP completa en Windows/Android.
    # El servidor de desarrollo cerraba algunas respuestas MP3 antes de que
    # Dart recibiera todos los bytes de Content-Length.
    app.debug = False
    # Cloud Run requiere puerto 8080
    port = int(os.getenv('PORT', 8080))

    print(f"""
==============================================================
  DYSLEXIA DETECTION - ML BACKEND (Flask + Waitress)
==============================================================
Ambiente: {env}
Debug: {app.debug}
Puerto: {port}

Endpoints principales:
  GET   /api/health                      - Estado del servidor
  GET   /api/model/info                  - Model card del modelo
  POST  /api/predict                     - Prediccion sin persistencia
  POST  /api/activities/rounds/evaluate  - Evaluacion completa (app)

Acceder a: http://localhost:{port}
""")

    serve(
        app,
        host='0.0.0.0',
        port=port,
        threads=8,
    )
