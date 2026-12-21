"""Instala el esquema vigente de DyslexiaApp en TiDB."""

import json
import re
import sys
from pathlib import Path

from sqlalchemy import create_engine, inspect

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

from app.config import Config
from app.models import apk_updates, learning, mobile_auth  # noqa: F401
from app.models.database import db
from app.services.learning_service import instalar_catalogo


def instalar_esquema(motor):
    sentencias = []
    for nombre in ('001_modelo_escolar.sql', '002_flujos_existentes.sql'):
        texto = (RAIZ / 'migraciones' / nombre).read_text(encoding='utf-8')
        sql = '\n'.join(linea for linea in texto.splitlines() if not linea.startswith('--'))
        sentencias.extend(parte.strip() for parte in sql.strip().split(';\n') if parte.strip())
    tablas_mer = {
        coincidencia[1] for sentencia in sentencias
        if (coincidencia := re.match(r'CREATE TABLE `([a-z_]+)`', sentencia))
    }
    with motor.begin() as conexion:
        presentes = tablas_mer.intersection(inspect(conexion).get_table_names())
        if presentes and presentes != tablas_mer:
            raise ValueError('El MER está incompleto; no se modificó.')
        if not presentes:
            for sentencia in sentencias:
                conexion.exec_driver_sql(sentencia)
        if len(tablas_mer) != 27 or not set(db.metadata.tables).issubset(tablas_mer):
            raise ValueError('Los modelos de la API deben pertenecer al esquema de 27 tablas.')
        instalar_catalogo(conexion)
        esquema = inspect(conexion)
        if tablas_mer != set(esquema.get_table_names()):
            raise ValueError('La base no coincide con el esquema vigente de 27 tablas.')
    return {'tablas': len(tablas_mer)}


def main():
    motor = create_engine(Config.SQLALCHEMY_DATABASE_URI, **Config.SQLALCHEMY_ENGINE_OPTIONS)
    try:
        if motor.dialect.name != 'mysql':
            raise ValueError('Configura una conexión TiDB para instalar el esquema.')
        print(json.dumps(instalar_esquema(motor)))
        return 0
    except ValueError as error:
        print(error, file=sys.stderr)
        return 1
    except Exception as error:
        print(f'No se completó la instalación ({type(error).__name__}).', file=sys.stderr)
        return 1
    finally:
        motor.dispose()


if __name__ == '__main__':
    raise SystemExit(main())
