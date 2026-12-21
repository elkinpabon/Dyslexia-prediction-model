"""Integra los perfiles adultos en cuentas sin cambiar sus identificadores."""

import argparse
import json
import sys
from pathlib import Path

from sqlalchemy import create_engine, inspect

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import Config


ORIGEN = 'perfiles_adultos'
COLUMNAS = {
    'genero': "varchar(10) NOT NULL DEFAULT 'Unknown'",
    'espanol_materno': 'boolean DEFAULT true',
    'otro_idioma': 'boolean DEFAULT false',
}
REFERENCIAS = {
    'perfiles_alumnos': 'id_titular',
    'datos_movil_alumno': 'id_titular',
    'resultados_pruebas': 'id_titular',
}


class ConsolidacionInvalida(Exception):
    pass


def revisar(conexion):
    esquema = inspect(conexion)
    disponibles = {columna['name'] for columna in esquema.get_columns('cuentas')}
    referencias = {tabla: esquema.get_foreign_keys(tabla) for tabla in REFERENCIAS}
    if not set(COLUMNAS).issubset(disponibles) or any(
        not any(clave['referred_table'] == 'cuentas'
                and clave['constrained_columns'] == [campo]
                and clave['referred_columns'] == ['id_cuenta']
                for clave in referencias[tabla])
        for tabla, campo in REFERENCIAS.items()
    ):
        raise ConsolidacionInvalida('Faltan columnas o referencias en cuentas.')
    if any(clave['referred_table'] == ORIGEN for claves in referencias.values() for clave in claves):
        raise ConsolidacionInvalida('Todavía hay referencias al perfil separado.')


def preparar(motor):
    with motor.connect() as conexion:
        esquema = inspect(conexion)
        if not esquema.has_table(ORIGEN):
            revisar(conexion)
            return {'perfiles_trasladados': 0}

        columnas = {columna['name'] for columna in esquema.get_columns('cuentas')}
        for nombre, tipo in COLUMNAS.items():
            if nombre not in columnas:
                conexion.exec_driver_sql(f'ALTER TABLE `cuentas` ADD COLUMN `{nombre}` {tipo}')

        perfiles = conexion.exec_driver_sql('SELECT COUNT(*) FROM perfiles_adultos').scalar_one()
        conexion.exec_driver_sql("""
            INSERT INTO cuentas (
                id_cuenta, nombre_visible, edad_declarada, genero, espanol_materno,
                otro_idioma, estado, creado_en, actualizado_en
            )
            SELECT p.id_perfil, p.nombre, p.edad, p.genero, p.espanol_materno, p.otro_idioma,
                   'activa', p.creado_en, COALESCE(p.actualizado_en, p.creado_en)
            FROM perfiles_adultos p LEFT JOIN cuentas c ON c.id_cuenta = p.id_perfil
            WHERE c.id_cuenta IS NULL
        """)
        conexion.exec_driver_sql("""
            UPDATE cuentas c JOIN perfiles_adultos p ON c.id_cuenta = p.id_perfil
            SET c.genero = p.genero, c.espanol_materno = p.espanol_materno,
                c.otro_idioma = p.otro_idioma,
                c.edad_declarada = COALESCE(c.edad_declarada, p.edad)
        """)
        if conexion.exec_driver_sql("""
            SELECT 1
            FROM perfiles_adultos p LEFT JOIN cuentas c ON c.id_cuenta = p.id_perfil
            WHERE c.id_cuenta IS NULL OR NOT (c.genero <=> p.genero)
               OR NOT (c.espanol_materno <=> p.espanol_materno) OR NOT (c.otro_idioma <=> p.otro_idioma)
            LIMIT 1
        """).first():
            raise ConsolidacionInvalida('El cotejo de los perfiles no coincide.')
        conexion.commit()

        for tabla, campo in REFERENCIAS.items():
            claves = inspect(conexion).get_foreign_keys(tabla)
            if not any(clave['referred_table'] == 'cuentas' and clave['constrained_columns'] == [campo]
                       for clave in claves):
                conexion.exec_driver_sql(
                    f'ALTER TABLE `{tabla}` ADD CONSTRAINT `cuenta_titular` '
                    f'FOREIGN KEY (`{campo}`) REFERENCES `cuentas` (`id_cuenta`)'
                )
            for clave in claves:
                if clave['referred_table'] == ORIGEN:
                    nombre = conexion.dialect.identifier_preparer.quote_identifier(clave['name'])
                    conexion.exec_driver_sql(f'ALTER TABLE `{tabla}` DROP FOREIGN KEY {nombre}')
        revisar(conexion)
        return {'perfiles_trasladados': perfiles}


def retirar(motor):
    with motor.connect() as conexion:
        revisar(conexion)
        if not inspect(conexion).has_table(ORIGEN):
            return {'tablas_retiradas': 0}
        if conexion.exec_driver_sql("""
            SELECT 1 FROM information_schema.KEY_COLUMN_USAGE
            WHERE REFERENCED_TABLE_SCHEMA = DATABASE() AND REFERENCED_TABLE_NAME = 'perfiles_adultos'
            LIMIT 1
        """).first():
            raise ConsolidacionInvalida('El perfil separado aún tiene dependencias.')
        conexion.exec_driver_sql('DROP TABLE perfiles_adultos')
        return {'tablas_retiradas': 1}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modo = parser.add_mutually_exclusive_group(required=True)
    modo.add_argument('--preparar-en-mantenimiento', action='store_true')
    modo.add_argument('--retirar-tras-verificar-despliegue', action='store_true')
    args = parser.parse_args()
    motor = create_engine(Config.SQLALCHEMY_DATABASE_URI, **Config.SQLALCHEMY_ENGINE_OPTIONS)
    try:
        if motor.dialect.name != 'mysql':
            raise ConsolidacionInvalida('La consolidación requiere TiDB.')
        operacion = preparar if args.preparar_en_mantenimiento else retirar
        print(json.dumps(operacion(motor)))
        return 0
    except ConsolidacionInvalida as error:
        print(str(error), file=sys.stderr)
        return 1
    except Exception as error:
        print(f'No se completó la consolidación ({type(error).__name__}).', file=sys.stderr)
        return 1
    finally:
        motor.dispose()


if __name__ == '__main__':
    raise SystemExit(main())
