from datetime import datetime

import pytest

from app.models.apk_updates import ApkChannel, ApkRelease, PublicacionApk
from app.models.database import db
from scripts.migrar_apk_modelo_escolar import ErrorMigracion, copiar_apk
from test_mobile_auth import app


def test_copia_apk_conserva_version_y_es_repetible(app):
    fecha = datetime(2026, 1, 1)
    with app.app_context():
        db.session.add(ApkRelease(
            id='simulada', version_code=4, version_name='1.2.0', byte_size=10,
            sha256='a' * 64, notes='Versión de prueba', status='published',
            created_at=fecha, upload_expires_at=fecha, published_at=fecha,
        ))
        db.session.add(ApkChannel(name='android', version_code=4))
        db.session.commit()

        for _ in range(2):
            assert copiar_apk(db.session) == {'publicaciones_apk': 1, 'canales_apk': 1}
            db.session.commit()

        copia = db.session.get(PublicacionApk, 'simulada')
        assert copia.published_at == fecha
        assert copia.sha256 == 'a' * 64
        copia.notes = 'Cambio solo en el destino'
        db.session.commit()
        with pytest.raises(ErrorMigracion, match='no coinciden'):
            copiar_apk(db.session)
        assert db.session.get(ApkRelease, 'simulada').notes == 'Versión de prueba'
