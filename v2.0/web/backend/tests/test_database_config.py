import os
import ssl
import sys
from pathlib import Path

import pytest
from sqlalchemy.engine import URL

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app.config import TestingConfig
from app.database_config import database_settings


def remote(**changes):
    return {
        'DB_HOST': 'example.tidbcloud.com', 'DB_PORT': '4000',
        'DB_USER': 'test-user', 'DB_PASSWORD': 'fake:@/#?%credential',
        'DB_NAME': 'test-database', **changes,
    }


def test_sqlite_without_remote_configuration():
    settings = database_settings({}, ROOT)
    assert settings.url.drivername == 'sqlite'
    assert settings.url.database == str(ROOT / 'dyslexia.db')
    assert settings.engine_options == {'hide_parameters': True}


def test_remote_password_is_encoded_and_tls_is_verified():
    settings = database_settings(remote(), ROOT)
    assert settings.url.password == remote()['DB_PASSWORD']
    assert settings.url.query['charset'] == 'utf8mb4'
    assert remote()['DB_PASSWORD'] not in repr(settings)
    parsed = database_settings({'DATABASE_URL': settings.url.render_as_string(hide_password=False)}, ROOT)
    assert parsed.url.password == settings.url.password
    options = settings.engine_options
    assert options['pool_pre_ping'] and options['hide_parameters']
    tls = options['connect_args']['ssl']
    assert tls.verify_mode == ssl.CERT_REQUIRED
    assert tls.check_hostname is True
    assert tls.minimum_version == ssl.TLSVersion.TLSv1_2


@pytest.mark.parametrize('values', [
    {'DB_PASSWORD': 'only-password'}, remote(DB_PASSWORD=''),
    remote(DB_PORT='invalid'), remote(DB_PORT='65536'),
    remote(DB_SSL_CA='missing-file.pem'),
    {'DATABASE_URL': 'not-a-url'},
    {'DATABASE_URL': 'postgresql://test:test@example.com/database'},
    {'DATABASE_URL': 'mysql+pymysql://test:test@example.com/database?ssl_verify_cert=false'},
])
def test_invalid_remote_configuration_never_falls_back_silently(values):
    with pytest.raises(ValueError):
        database_settings(values, ROOT)


def test_unit_tests_do_not_inherit_tidb_credentials_or_connection_options():
    assert TestingConfig.SQLALCHEMY_DATABASE_URI == 'sqlite:///:memory:'
    assert 'connect_args' not in TestingConfig.SQLALCHEMY_ENGINE_OPTIONS


def test_health_reports_database_failure_without_exposing_details(monkeypatch):
    from app import create_app
    from app.models.database import db
    from sqlalchemy.exc import OperationalError

    app = create_app(TestingConfig)
    with app.app_context():
        def unavailable():
            raise OperationalError(None, None, RuntimeError('private connection details'))
        monkeypatch.setattr(db.engine, 'connect', unavailable)
        response = app.test_client().get('/api/health')
        assert response.status_code == 503
        assert response.json['data']['database_connected'] is False
        assert response.json['data']['status'] == 'degraded'
        assert 'private connection details' not in response.get_data(as_text=True)
