"""Configuración de persistencia independiente de Flask y de la lógica de negocio."""

import ssl
from dataclasses import dataclass
from pathlib import Path
from typing import Mapping

from sqlalchemy.engine import URL, make_url


@dataclass(frozen=True)
class DatabaseSettings:
    url: URL
    engine_options: dict


def database_settings(environment: Mapping[str, str], backend_root: Path) -> DatabaseSettings:
    """SQLite local o MySQL/TiDB con TLS obligatorio y validación de identidad."""
    database_url = environment.get('DATABASE_URL', '').strip()
    host = environment.get('DB_HOST', '').strip()
    if database_url:
        try:
            url = make_url(database_url)
        except Exception:
            raise ValueError('DATABASE_URL no tiene un formato válido') from None
    elif host:
        required = ['DB_USER', 'DB_PASSWORD', 'DB_NAME']
        if any(not environment.get(key) for key in required):
            raise ValueError('La conexión remota requiere DB_USER, DB_PASSWORD y DB_NAME')
        try:
            port = int(environment.get('DB_PORT', '4000'))
            if not 1 <= port <= 65535:
                raise ValueError
        except ValueError:
            raise ValueError('DB_PORT debe ser un puerto válido') from None
        url = URL.create('mysql+pymysql', host=host, port=port,
                         username=environment['DB_USER'], password=environment['DB_PASSWORD'],
                         database=environment['DB_NAME'])
    else:
        if any(environment.get(key) for key in ('DB_USER', 'DB_PASSWORD', 'DB_NAME')):
            raise ValueError('Falta DB_HOST para la conexión remota configurada')
        url = URL.create('sqlite', database=str(backend_root / 'dyslexia.db'))

    if url.get_backend_name() == 'sqlite':
        return DatabaseSettings(url, {'hide_parameters': True})
    if url.drivername not in ('mysql', 'mysql+pymysql'):
        raise ValueError('Solo se admite SQLite o MySQL/TiDB mediante PyMySQL')
    if not url.host or not url.username or not url.password or not url.database:
        raise ValueError('La conexión remota debe incluir host, usuario, contraseña y base de datos')
    if any(key.lower().startswith('ssl') for key in url.query):
        raise ValueError('Configura TLS mediante DB_SSL_CA, no mediante opciones de DATABASE_URL')

    ca_path = Path(environment.get('DB_SSL_CA', 'certs/isrgrootx1.pem'))
    if not ca_path.is_absolute():
        ca_path = backend_root / ca_path
    if not ca_path.is_file():
        raise ValueError('No se encontró el certificado CA indicado en DB_SSL_CA')
    try:
        tls = ssl.create_default_context(cafile=str(ca_path.resolve()))
    except (OSError, ssl.SSLError):
        raise ValueError('DB_SSL_CA no contiene un certificado CA válido') from None
    tls.minimum_version = ssl.TLSVersion.TLSv1_2
    # create_default_context activa CERT_REQUIRED y check_hostname=True.
    url = url.set(drivername='mysql+pymysql').update_query_dict({'charset': 'utf8mb4'})
    return DatabaseSettings(url, {
        'connect_args': {'ssl': tls, 'connect_timeout': 10, 'read_timeout': 30, 'write_timeout': 30},
        'pool_pre_ping': True, 'pool_recycle': 300, 'pool_size': 5,
        'max_overflow': 5, 'pool_timeout': 15, 'pool_use_lifo': True,
        'hide_parameters': True,
    })
