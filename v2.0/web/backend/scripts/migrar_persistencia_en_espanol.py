"""Instala y coteja las tablas operativas en español sin borrar el origen."""

import argparse
import json
import sys
from pathlib import Path

from sqlalchemy import create_engine, inspect

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

from app.config import Config
from app.models import learning, mobile_auth  # noqa: F401
from app.models.database import db
from app.models.nombres_esquema import ESQUEMA_EN_ESPANOL, TABLAS_OPERATIVAS


class TrasladoInvalido(Exception):
    pass


def pares(metadata):
    traducciones = {tabla.nueva: tabla for tabla in TABLAS_OPERATIVAS}
    orden = [
        (traducciones[tabla.name], tabla) for tabla in metadata.sorted_tables
        if tabla.name in traducciones
    ]
    if len(orden) != len(traducciones):
        raise TrasladoInvalido('Carga el ORM con PERSISTENCIA_EN_ESPANOL=true.')
    return orden


def instalar(motor, metadata):
    orden = pares(metadata)
    metadata.create_all(motor, tables=[destino for _, destino in orden])
    # Los ID del historial ya se han podido guardar en teléfonos incluso si
    # sus registros se borraron. No reiniciar el contador de TiDB al copiar.
    with motor.begin() as conexion:
        for origen, destino in orden:
            if not any(col.autoincrement is True for col in destino.columns):
                continue
            next_id = conexion.exec_driver_sql(
                'SELECT AUTO_INCREMENT FROM information_schema.TABLES '
                'WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=%s',
                (origen.anterior,),
            ).scalar()
            if next_id is not None:
                conexion.exec_driver_sql(f'ALTER TABLE `{destino.name}` AUTO_INCREMENT = {int(next_id)}')
    return len(orden)


def copiar(motor, metadata):
    orden = pares(metadata)
    informe = {}
    with motor.begin() as conexion:
        presentes = set(inspect(conexion).get_table_names())
        if any({origen.anterior, destino.name} - presentes for origen, destino in orden):
            raise TrasladoInvalido('Faltan tablas de origen o destino.')
        for origen, destino in orden:
            anterior = f'`{origen.anterior}`'
            nuevo = f'`{destino.name}`'
            claves = list(destino.primary_key)
            unir = ' AND '.join(f'a.`{clave.key}` = n.`{clave.name}`' for clave in claves)
            diferencia = ' OR '.join(
                f'NOT (a.`{columna.key}` <=> n.`{columna.name}`)' for columna in destino.columns
            )
            otras = conexion.exec_driver_sql(
                f'SELECT 1 FROM {nuevo} n LEFT JOIN {anterior} a ON {unir} '
                f'WHERE a.`{claves[0].key}` IS NULL OR ({diferencia}) LIMIT 1'
            ).first()
            if otras:
                raise TrasladoInvalido(f'Datos distintos en {destino.name}; no se sobrescribió el destino.')
            columnas = ', '.join(f'`{columna.name}`' for columna in destino.columns)
            seleccion = ', '.join(f'a.`{columna.key}`' for columna in destino.columns)
            conexion.exec_driver_sql(
                f'INSERT INTO {nuevo} ({columnas}) SELECT {seleccion} FROM {anterior} a '
                f'LEFT JOIN {nuevo} n ON {unir} WHERE n.`{claves[0].name}` IS NULL'
            )
            faltante = conexion.exec_driver_sql(
                f'SELECT 1 FROM {anterior} a LEFT JOIN {nuevo} n ON {unir} '
                f'WHERE n.`{claves[0].name}` IS NULL OR ({diferencia}) LIMIT 1'
            ).first()
            if faltante:
                raise TrasladoInvalido(f'El cotejo falló en {destino.name}; se revirtió la copia.')
            informe[destino.name] = conexion.exec_driver_sql(f'SELECT COUNT(*) FROM {nuevo}').scalar_one()
    return informe


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modo = parser.add_mutually_exclusive_group(required=True)
    modo.add_argument('--instalar', action='store_true')
    modo.add_argument('--copiar-con-api-en-mantenimiento', action='store_true')
    args = parser.parse_args()
    motor = create_engine(Config.SQLALCHEMY_DATABASE_URI, **Config.SQLALCHEMY_ENGINE_OPTIONS)
    try:
        if not ESQUEMA_EN_ESPANOL or motor.dialect.name != 'mysql':
            raise TrasladoInvalido('Usa una conexión TiDB y PERSISTENCIA_EN_ESPANOL=true.')
        informe = {'tablas': instalar(motor, db.metadata)} if args.instalar else copiar(motor, db.metadata)
        print(json.dumps(informe, ensure_ascii=False))
        return 0
    except TrasladoInvalido as error:
        print(str(error), file=sys.stderr)
        return 1
    except Exception as error:
        print(f'No se pudo completar el traslado ({type(error).__name__}).', file=sys.stderr)
        return 1
    finally:
        motor.dispose()


if __name__ == '__main__':
    raise SystemExit(main())
