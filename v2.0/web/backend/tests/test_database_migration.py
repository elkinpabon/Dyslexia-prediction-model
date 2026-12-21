import sys
from datetime import date, datetime
from pathlib import Path

import pytest
from sqlalchemy import create_engine, inspect, select
from sqlalchemy.dialects import mysql
from sqlalchemy.exc import IntegrityError
from sqlalchemy.schema import CreateTable

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.models.database import db
from app.models.nombres_esquema import RESULTADOS, RONDAS, USUARIOS
from app.services.database_migration import MigrationError, apply_migration, plan_migration, sqlite_source_tables


@pytest.fixture
def engines(tmp_path):
    source = create_engine(f'sqlite:///{tmp_path / "source.db"}')
    target = create_engine(f'sqlite:///{tmp_path / "target.db"}')
    origin = sqlite_source_tables(db.metadata)
    origin.create_all(source)
    stamp = datetime(2026, 1, 2, 3, 4, 5, 123456)
    with source.begin() as connection:
        connection.execute(origin.tables['users'].insert(), {
            'id': 'test-parent', 'name': 'Tutor de prueba', 'age': 30, 'gender': 'M',
            'created_at': stamp, 'updated_at': stamp,
        })
        connection.execute(origin.tables['children'].insert(), {
            'id': 'test-child', 'user_id': 'test-parent', 'name': 'Niño de prueba',
            'age': 8, 'gender': 'M', 'birth_date': date(2018, 1, 1),
            'created_at': stamp, 'updated_at': stamp,
        })
        connection.execute(origin.tables['test_results'].insert(), {
            'id': 123, 'user_id': 'test-parent', 'child_id': 'test-child',
            'activity_id': 'screening_test', 'activity_name': 'Prueba',
            'result': 'SÍ', 'probability': 12.34567890123, 'confidence': 76.543210987,
            'risk_level': 'Medio', 'details': {'texto': 'niño', 'valor': 0.123456789},
            'timestamp': stamp, 'created_at': stamp,
        })
        connection.execute(origin.tables['activity_rounds'].insert(), {
            'id': 321, 'test_result_id': 123, 'round_number': 1,
            'score': 0.1234567890123, 'time_seconds': 1.23456789012, 'created_at': stamp,
        })
    yield source, target
    source.dispose()
    target.dispose()


def test_migration_preserves_data_precision_unicode_and_is_idempotent(engines):
    source, target = engines
    plan = plan_migration(source, target, db.metadata)
    assert sum(plan.summary()['rows_to_insert'].values()) == 4
    assert inspect(target).get_table_names() == []  # dry-run no crea tablas
    assert apply_migration(target, db.metadata, plan)['verified']
    second = plan_migration(source, target, db.metadata)
    assert sum(second.summary()['rows_to_insert'].values()) == 0
    assert sum(second.existing.values()) == 4
    assert apply_migration(target, db.metadata, second)['verified']


def test_conflicting_identifiers_are_never_overwritten(engines):
    source, target = engines
    db.metadata.create_all(target)
    users = db.metadata.tables[USUARIOS.nombre]
    with target.begin() as connection:
        connection.execute(users.insert(), {'id': 'test-parent', 'name': 'Otro tutor', 'age': 31, 'gender': 'F'})
    with pytest.raises(MigrationError, match='no se sobrescribe'):
        plan_migration(source, target, db.metadata)
    with target.connect() as connection:
        assert connection.scalar(select(users.c.name)) == 'Otro tutor'


def test_source_orphans_are_detected_before_writing(engines):
    source, target = engines
    with source.begin() as connection:
        children = sqlite_source_tables(db.metadata).tables['children']
        connection.execute(children.update().values(user_id='absent-parent'))
    with pytest.raises(MigrationError, match='huérfanas'):
        plan_migration(source, target, db.metadata)
    assert inspect(target).get_table_names() == []


def test_failed_copy_rolls_back_every_insert(engines):
    source, target = engines
    plan = plan_migration(source, target, db.metadata)
    plan.pending[RONDAS.nombre][0]['round_number'] = None
    with pytest.raises(IntegrityError):
        apply_migration(target, db.metadata, plan)
    with target.connect() as connection:
        for table in db.metadata.sorted_tables:
            assert connection.execute(select(table)).first() is None


def test_tidb_schema_preserves_precision_and_case_sensitive_identifiers():
    ddl = str(CreateTable(db.metadata.tables[RESULTADOS.nombre]).compile(dialect=mysql.dialect()))
    assert 'DATETIME(6)' in ddl
    assert 'DOUBLE' in ddl
    assert 'utf8mb4_bin' in ddl
    assert 'utf8mb4' in ddl
