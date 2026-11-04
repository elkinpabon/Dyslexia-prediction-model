"""Diagnóstico de conexión sin imprimir URL, usuario, contraseña ni registros."""

import json
import argparse
import sys
from datetime import date, datetime
from pathlib import Path
from uuid import uuid4

from sqlalchemy import create_engine, inspect, text
from sqlalchemy.orm import Session

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import Config
from app.models.database import ActivityRound, Child, TestResult, User


def write_check(connection):
    """Prueba las cuatro tablas con datos ficticios y revierte la transacción."""
    connection.rollback()
    transaction = connection.begin()
    session = Session(bind=connection)
    try:
        token = uuid4().hex
        stamp = datetime(2026, 1, 2, 3, 4, 5, 123456)
        user = User(id=f'check_{token}', name='Prueba técnica temporal', age=30, gender='M', created_at=stamp)
        child = Child(id=f'child_{token}', user_id=user.id, name='Prueba temporal', age=8,
                      gender='M', birth_date=date(2018, 1, 1), created_at=stamp)
        session.add_all([user, child])
        session.flush()
        result = TestResult(user_id=user.id, child_id=child.id, activity_id='connection_check',
                            activity_name='Prueba temporal', result='NO', risk_level='Bajo',
                            probability=12.345678901234, confidence=87.65432109876,
                            details={'texto': 'ñáéíóú', 'test': True}, timestamp=stamp, created_at=stamp)
        session.add(result)
        session.flush()
        round_ = ActivityRound(test_result_id=result.id, round_number=1,
                               score=1.234567890123, time_seconds=0.12345678901, created_at=stamp)
        session.add(round_)
        session.flush()
        expected_result_id, expected_round_id = result.id, round_.id
        session.expire_all()
        stored = session.get(TestResult, expected_result_id)
        assert stored.probability == 12.345678901234
        assert stored.timestamp == stamp
        assert stored.details == {'texto': 'ñáéíóú', 'test': True}
        assert session.get(ActivityRound, expected_round_id).score == 1.234567890123
        assert session.get(Child, child.id).birth_date == date(2018, 1, 1)
    finally:
        session.close()
        if transaction.is_active:
            transaction.rollback()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--write-check', action='store_true', help='Prueba escritura y revierte los datos ficticios')
    arguments = parser.parse_args()
    engine = create_engine(Config.SQLALCHEMY_DATABASE_URI, **Config.SQLALCHEMY_ENGINE_OPTIONS)
    try:
        with engine.connect() as connection:
            connection.execute(text('SELECT 1'))
            report = {'connected': True, 'dialect': engine.dialect.name}
            if engine.dialect.name == 'mysql':
                report['database'] = connection.scalar(text('SELECT DATABASE()'))
                report['server'] = connection.scalar(text('SELECT VERSION()'))
                tls = connection.execute(text("SHOW STATUS LIKE 'Ssl_cipher'")).first()
                report['tls_cipher'] = tls[1] if tls else None
                if not report['tls_cipher']:
                    raise RuntimeError('La conexión remota no está cifrada')
            schema = inspect(connection)
            report['rows'] = {}
            for table in ('users', 'children', 'test_results', 'activity_rounds'):
                report['rows'][table] = connection.scalar(text(f'SELECT COUNT(*) FROM {table}')) if schema.has_table(table) else None
            if arguments.write_check:
                write_check(connection)
                after = {table: connection.scalar(text(f'SELECT COUNT(*) FROM {table}')) for table in report['rows']}
                if after != report['rows']:
                    raise RuntimeError('La comprobación alteró el número de filas')
                report['write_check'] = 'passed_and_rolled_back'
            print(json.dumps(report, ensure_ascii=True))
        return 0
    except Exception as error:
        code = getattr(getattr(error, 'orig', None), 'args', [None])[0]
        print(json.dumps({'connected': False, 'error_type': type(error).__name__,
                          'database_error_code': code if isinstance(code, int) else None}))
        return 1
    finally:
        engine.dispose()


if __name__ == '__main__':
    raise SystemExit(main())
