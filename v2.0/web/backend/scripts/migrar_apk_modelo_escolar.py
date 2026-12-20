"""Instala el MER en paralelo y prepara la activación de las API de APK."""

import argparse
import json
import re
import sys
from pathlib import Path

from sqlalchemy import create_engine, inspect, select
from sqlalchemy.orm import Session

RAIZ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(RAIZ))

from app.config import Config
from app.models.apk_updates import ApkChannel, ApkRelease, CanalApk, PublicacionApk


class ErrorMigracion(Exception):
    """Error que se puede mostrar sin revelar registros ni credenciales."""


def instalar_esquema(motor):
    sentencias = []
    for nombre in ('001_modelo_escolar.sql', '002_flujos_existentes.sql'):
        texto = (RAIZ / 'migraciones' / nombre).read_text(encoding='utf-8')
        sql = '\n'.join(linea for linea in texto.splitlines() if not linea.startswith('--'))
        # Cada sentencia de estas migraciones termina con punto y coma al final de la línea.
        sentencias.extend(parte.strip() for parte in sql.strip().split(';\n') if parte.strip())
    tablas = {
        coincidencia[1] for sentencia in sentencias
        if (coincidencia := re.match(r'CREATE TABLE `([a-z_]+)`', sentencia))
    }
    with motor.begin() as conexion:
        presentes = tablas.intersection(inspect(conexion).get_table_names())
        if presentes and presentes != tablas:
            raise ErrorMigracion('El esquema está incompleto. No se ejecutarán cambios sobre una instalación parcial.')
        if not presentes:
            for sentencia in sentencias:
                conexion.exec_driver_sql(sentencia)
        esquema = inspect(conexion)
        if not tablas.issubset(esquema.get_table_names()) or any(
            len(esquema.get_foreign_keys(tabla)) != cantidad
            for tabla, cantidad in {'publicaciones_apk': 0, 'canales_apk': 1, 'asignaciones_actividad': 4}.items()
        ):
            raise ErrorMigracion('Las tablas instaladas no coinciden con el esquema esperado.')
    return {'tablas_del_mer': len(tablas), 'creadas': not presentes}


def inventario_apk(sesion, publicacion, canal):
    campos = ('id', 'version_code', 'version_name', 'byte_size', 'sha256', 'notes', 'status',
              'created_at', 'upload_expires_at', 'published_at')
    publicaciones = {
        fila.id: {campo: getattr(fila, campo) for campo in campos}
        for fila in sesion.scalars(select(publicacion).order_by(publicacion.id))
    }
    canales = {
        fila.name: {'name': fila.name, 'version_code': fila.version_code}
        for fila in sesion.scalars(select(canal).order_by(canal.name))
    }
    return publicaciones, canales


def copiar_apk(sesion):
    origen = inventario_apk(sesion, ApkRelease, ApkChannel)
    destino = inventario_apk(sesion, PublicacionApk, CanalApk)
    total = {}
    for modelo, anteriores, existentes in zip((PublicacionApk, CanalApk), origen, destino, strict=True):
        if any(anteriores.get(clave) != fila for clave, fila in existentes.items()):
            raise ErrorMigracion('Las tablas de APK no coinciden. No se sobrescribieron publicaciones ni canales.')
        faltantes = anteriores.keys() - existentes.keys()
        sesion.add_all(modelo(**anteriores[clave]) for clave in sorted(faltantes))
        sesion.flush()
        total[modelo.__tablename__] = len(anteriores)
    if inventario_apk(sesion, PublicacionApk, CanalApk) != origen:
        raise ErrorMigracion('Falló el cotejo de APK; no se confirmará la copia.')
    return total


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modo = parser.add_mutually_exclusive_group(required=True)
    modo.add_argument('--instalar-esquema', action='store_true')
    modo.add_argument('--copiar-apk-con-publicacion-pausada', action='store_true')
    args = parser.parse_args()
    motor = create_engine(Config.SQLALCHEMY_DATABASE_URI, **Config.SQLALCHEMY_ENGINE_OPTIONS)
    try:
        if motor.dialect.name != 'mysql':
            raise ErrorMigracion('Configura una conexión TiDB para ejecutar esta operación.')
        if args.instalar_esquema:
            informe = instalar_esquema(motor)
        else:
            with Session(motor) as sesion, sesion.begin():
                informe = copiar_apk(sesion)
        print(json.dumps(informe, ensure_ascii=False))
        return 0
    except ErrorMigracion as error:
        print(error, file=sys.stderr)
        return 1
    except Exception as error:
        print(f'No se completó la operación ({type(error).__name__}).', file=sys.stderr)
        return 1
    finally:
        motor.dispose()


if __name__ == '__main__':
    raise SystemExit(main())
