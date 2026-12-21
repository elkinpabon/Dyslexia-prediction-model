"""Aparta el esquema anterior de TiDB mediante un renombrado reversible."""

import argparse
import json
import re
import sys
from graphlib import TopologicalSorter
from pathlib import Path

from sqlalchemy import create_engine, inspect, text

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import Config
from app.models.nombres_esquema import ESQUEMA_EN_ESPANOL, TABLAS_OPERATIVAS


NOMBRES_ARCHIVO = {
    **{tabla.anterior: f'origen_{tabla.nueva}' for tabla in TABLAS_OPERATIVAS},
    'apk_channels': 'origen_canales_apk',
    'apk_releases': 'origen_publicaciones_apk',
}
ANTERIORES = set(NOMBRES_ARCHIVO)
ARCHIVADAS = set(NOMBRES_ARCHIVO.values())
VIGENTES = {tabla.nueva for tabla in TABLAS_OPERATIVAS} | {
    'cuentas', 'sesiones_acceso', 'recuperaciones_contrasena', 'publicaciones_apk', 'canales_apk',
}


class ArchivoInvalido(Exception):
    pass


def archivar(conexion, archivo):
    origen = conexion.scalar(text('SELECT DATABASE()'))
    if not re.fullmatch(r'[a-z][a-z0-9_]{0,63}', archivo) or origen == archivo:
        raise ArchivoInvalido('Indica un esquema separado y válido para el archivo.')
    citar = conexion.dialect.identifier_preparer.quote_identifier

    def filas(esquema, nombres):
        return {
            tabla: conexion.exec_driver_sql(
                f'SELECT COUNT(*) FROM {citar(esquema)}.{citar(nombre)}'
            ).scalar_one()
            for tabla, nombre in sorted(nombres.items())
        }

    def relaciones():
        return conexion.execute(text("""
            SELECT TABLE_SCHEMA, TABLE_NAME, REFERENCED_TABLE_SCHEMA, REFERENCED_TABLE_NAME,
                   CONSTRAINT_NAME, ORDINAL_POSITION, COLUMN_NAME, REFERENCED_COLUMN_NAME
            FROM information_schema.KEY_COLUMN_USAGE
            WHERE REFERENCED_TABLE_NAME IS NOT NULL
              AND (TABLE_SCHEMA IN (:origen, :archivo)
                   OR REFERENCED_TABLE_SCHEMA IN (:origen, :archivo))
        """), {'origen': origen, 'archivo': archivo}).all()

    esquema = inspect(conexion)
    actuales = set(esquema.get_table_names(schema=origen))
    if not VIGENTES.issubset(actuales):
        raise ArchivoInvalido('Faltan tablas en español; no se movió el origen.')

    archivadas = set(esquema.get_table_names(schema=archivo)) if esquema.has_schema(archivo) else set()
    anteriores_presentes = actuales & ANTERIORES
    if not anteriores_presentes and archivadas == ARCHIVADAS:
        if any((hijo == archivo) != (padre == archivo) for hijo, _, padre, *_ in relaciones()):
            raise ArchivoInvalido('El archivo tiene relaciones con otro esquema.')
        return {
            'tablas_archivadas': len(archivadas),
            'registros_conservados': sum(filas(archivo, NOMBRES_ARCHIVO).values()),
        }
    if anteriores_presentes != ANTERIORES or archivadas:
        raise ArchivoInvalido('El origen o el archivo no coinciden con el inventario esperado.')

    antiguas = []
    dependencias = TopologicalSorter({tabla: () for tabla in sorted(ANTERIORES)})
    for esquema_hijo, hijo, esquema_padre, padre, *detalle in relaciones():
        hijo_anterior = esquema_hijo == origen and hijo in ANTERIORES
        padre_anterior = esquema_padre == origen and padre in ANTERIORES
        if hijo_anterior != padre_anterior:
            raise ArchivoInvalido('Una tabla anterior tiene una relación fuera del archivo; no se movió.')
        if hijo_anterior:
            antiguas.append((NOMBRES_ARCHIVO[hijo], NOMBRES_ARCHIVO[padre], *detalle))
            if hijo != padre:
                dependencias.add(hijo, padre)

    antes = filas(origen, {tabla: tabla for tabla in ANTERIORES})
    orden = list(dependencias.static_order())
    conexion.commit()
    conexion.exec_driver_sql(
        f'CREATE DATABASE IF NOT EXISTS {citar(archivo)} CHARACTER SET utf8mb4 COLLATE utf8mb4_bin'
    )
    try:
        # TiDB actualiza las referencias entre esquemas tabla por tabla.
        for tabla in orden:
            conexion.exec_driver_sql(
                f'RENAME TABLE {citar(origen)}.{citar(tabla)} TO {citar(archivo)}.{citar(NOMBRES_ARCHIVO[tabla])}'
            )

        relaciones_archivo = [
            (hijo, padre, *detalle)
            for es_hijo, hijo, es_padre, padre, *detalle in relaciones()
            if es_hijo == es_padre == archivo
        ]
        if filas(archivo, NOMBRES_ARCHIVO) != antes or sorted(relaciones_archivo) != sorted(antiguas):
            raise ArchivoInvalido('El cotejo del archivo falló.')
    except Exception:
        conexion.rollback()
        movidas = set(inspect(conexion).get_table_names(schema=archivo))
        for tabla in orden:
            nombre = NOMBRES_ARCHIVO[tabla]
            if nombre in movidas:
                conexion.exec_driver_sql(
                    f'RENAME TABLE {citar(archivo)}.{citar(nombre)} TO {citar(origen)}.{citar(tabla)}'
                )
        raise
    return {'tablas_archivadas': len(ANTERIORES), 'registros_conservados': sum(antes.values())}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--esquema-archivo', required=True)
    parser.add_argument('--corte-en-espanol-verificado', action='store_true', required=True)
    args = parser.parse_args()
    opciones = Config.SQLALCHEMY_ENGINE_OPTIONS
    motor = create_engine(Config.SQLALCHEMY_DATABASE_URI, **{
        **opciones, 'connect_args': {**opciones.get('connect_args', {}), 'read_timeout': 120},
    })
    try:
        if not ESQUEMA_EN_ESPANOL or motor.dialect.name != 'mysql':
            raise ArchivoInvalido('Usa TiDB y PERSISTENCIA_EN_ESPANOL=true tras verificar el corte público.')
        with motor.connect() as conexion:
            informe = archivar(conexion, args.esquema_archivo)
        print(json.dumps(informe))
        return 0
    except ArchivoInvalido as error:
        print(str(error), file=sys.stderr)
        return 1
    except Exception as error:
        print(f'No se pudo cotejar el archivo ({type(error).__name__}).', file=sys.stderr)
        return 1
    finally:
        motor.dispose()


if __name__ == '__main__':
    raise SystemExit(main())
