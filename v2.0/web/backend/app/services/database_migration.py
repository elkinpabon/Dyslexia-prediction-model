"""Copia verificada e idempotente, sin reemplazar registros del destino."""

from dataclasses import dataclass

from sqlalchemy import Column, MetaData, Table, inspect, select

from app.models.nombres_esquema import NINOS, RESULTADOS, RONDAS, USUARIOS


class MigrationError(Exception):
    """Error de prevalidación que no expone datos personales ni credenciales."""


_SQLITE_TABLES = (USUARIOS, NINOS, RESULTADOS, RONDAS)


def sqlite_source_tables(metadata):
    """Describe el SQLite histórico con los tipos del ORM y sus nombres originales."""
    source = MetaData()
    for mapping in _SQLITE_TABLES:
        target = metadata.tables[mapping.nombre]
        Table(mapping.anterior, source, *(
            Column(column.key, column.type, nullable=column.nullable, primary_key=column.primary_key)
            for column in target.columns
        ))
    return source


def _destination_tables(metadata):
    return [metadata.tables[mapping.nombre] for mapping in _SQLITE_TABLES]


@dataclass
class MigrationPlan:
    rows: dict
    pending: dict
    existing: dict

    def summary(self):
        return {
            'source_rows': {name: len(rows) for name, rows in self.rows.items()},
            'rows_to_insert': {name: len(rows) for name, rows in self.pending.items()},
            'identical_rows': self.existing,
        }


def _target_rows(connection, table, keys):
    if not keys:
        return {}
    primary_key = list(table.primary_key.columns)
    if len(primary_key) != 1:
        raise MigrationError(f'{table.name}: se requiere una clave primaria simple')
    key = primary_key[0]
    found = {}
    for offset in range(0, len(keys), 500):
        records = connection.execute(select(table).where(key.in_(keys[offset:offset + 500]))).mappings()
        found.update((row[key], {column.key: row[column] for column in table.columns}) for row in records)
    return found


def _validate_source(tables, rows):
    for table in tables:
        for row in rows[table.name]:
            for column in table.columns:
                value = row[column.key]
                if value is None and not column.nullable:
                    raise MigrationError(f'{table.name}: hay valores nulos en una columna obligatoria')
                maximum = getattr(column.type, 'length', None)
                if isinstance(value, str) and maximum and len(value) > maximum:
                    raise MigrationError(f'{table.name}: hay textos que exceden la longitud del esquema')
            for foreign_key in table.foreign_keys:
                value = row[foreign_key.parent.key]
                if value is not None:
                    parent = foreign_key.column
                    parent_keys = {record[parent.key] for record in rows[parent.table.name]}
                    if value not in parent_keys:
                        raise MigrationError(f'{table.name}: se encontraron relaciones huérfanas en el origen')


def plan_migration(source, target, metadata):
    tables = _destination_tables(metadata)
    source_tables = sqlite_source_tables(metadata)
    rows = {}
    # Snapshot coherente incluso si el SQLite original está en modo WAL.
    with source.connect() as connection:
        connection.exec_driver_sql('BEGIN')
        source_schema = inspect(connection)
        for mapping in _SQLITE_TABLES:
            table = source_tables.tables[mapping.anterior]
            if not source_schema.has_table(table.name):
                raise MigrationError(f'El origen no tiene la tabla {table.name}')
            rows[mapping.nombre] = [dict(row) for row in connection.execute(select(table)).mappings()]
        connection.rollback()
    _validate_source(tables, rows)

    pending, existing = {}, {}
    with target.connect() as connection:
        schema = inspect(connection)
        for table in tables:
            records = rows[table.name]
            key = list(table.primary_key.columns)[0].key
            found = {}
            if schema.has_table(table.name):
                columns = {column['name'] for column in schema.get_columns(table.name)}
                if not {column.name for column in table.columns}.issubset(columns):
                    raise MigrationError(f'{table.name}: el esquema del destino no es compatible')
                found = _target_rows(connection, table, [row[key] for row in records])
            pending[table.name] = []
            existing[table.name] = 0
            for row in records:
                previous = found.get(row[key])
                if previous is None:
                    pending[table.name].append(row)
                elif previous == row:
                    existing[table.name] += 1
                else:
                    raise MigrationError(f'{table.name}: hay identificadores existentes con datos distintos; no se sobrescribe nada')
    return MigrationPlan(rows, pending, existing)


def apply_migration(target, metadata, plan):
    # El DDL de MySQL no es transaccional. Solo crea las tablas que faltan;
    # todos los INSERT y la verificación posterior sí comparten transacción.
    metadata.create_all(target)
    with target.begin() as connection:
        for table in _destination_tables(metadata):
            records = plan.pending[table.name]
            for offset in range(0, len(records), 500):
                connection.execute(table.insert(), records[offset:offset + 500])
        for table in _destination_tables(metadata):
            key = list(table.primary_key.columns)[0].key
            records = plan.rows[table.name]
            actual = _target_rows(connection, table, [row[key] for row in records])
            if len(actual) != len(records) or any(actual.get(row[key]) != row for row in records):
                raise MigrationError(f'{table.name}: falló la verificación; se revierte la copia de datos')
    return {**plan.summary(), 'verified': True}
