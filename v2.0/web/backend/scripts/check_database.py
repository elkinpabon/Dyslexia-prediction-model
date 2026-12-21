"""Diagnóstico de conexión sin imprimir URL, usuario, contraseña ni registros."""

import json
import argparse
import sys
from datetime import date, datetime
from pathlib import Path
from uuid import uuid4

from sqlalchemy import create_engine, func, inspect, select, text
from sqlalchemy.orm import Session

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import Config
from app.models import mobile_auth  # noqa: F401
from app.models.database import ActivityRound, Child, SesionActividad, TestResult, User, VersionModelo
from app.models.learning import Espacio, MembresiaEspacio


def count_rows(connection):
    schema = inspect(connection)
    return {
        table.name: connection.scalar(select(func.count()).select_from(table)) if schema.has_table(table.name) else None
        for table in (User.__table__, Child.__table__, TestResult.__table__, ActivityRound.__table__)
    }


def write_check(connection):
    """Prueba las cuatro tablas con datos ficticios y revierte la transacción."""
    connection.rollback()
    transaction = connection.begin()
    session = Session(bind=connection)
    try:
        token = uuid4().hex
        stamp = datetime(2026, 1, 2, 3, 4, 5, 123456)
        user = User(id=f'check_{token}', name='Prueba técnica temporal', age=30, gender='M', created_at=stamp)
        espacio = Espacio(id=user.id, tipo='personal', nombre='Espacio temporal')
        session.add_all([user, espacio])
        session.flush()
        child = Child(id=f'child_{token}', space_id=espacio.id, user_id=user.id, name='Prueba temporal', age=8,
                      gender='M', birth_date=date(2018, 1, 1), created_at=stamp)
        modelo = VersionModelo(id=token, codigo_modelo=token, version='1', referencia_artefacto='comprobación')
        session.add_all([child, modelo, MembresiaEspacio(espacio_id=espacio.id, account_id=user.id, rol='responsable')])
        session.flush()
        intento = SesionActividad(space_id=espacio.id, id=token, owner_id=user.id, child_id=child.id,
                                 version_id='screening_test', origen='historico', client_id=token)
        result = TestResult(sesion=intento, model_id=modelo.id, activity_id='connection_check',
                            activity_name='Prueba temporal', result='NO', risk_level='Bajo',
                            probability=12.345678901234, confidence=87.65432109876,
                            details={'texto': 'ñáéíóú', 'test': True}, timestamp=stamp, created_at=stamp)
        session.add(result)
        session.flush()
        round_ = ActivityRound(space_id=espacio.id, session_id=intento.id, version_id=intento.version_id,
                               round_number=1,
                               score=1.234567890123, time_seconds=0.12345678901, created_at=stamp)
        session.add(round_)
        session.flush()
        expected_result_id, expected_round_id = result.id, round_.id
        session.expire_all()
        stored = session.get(TestResult, expected_result_id)
        assert stored.probability == 12.3456789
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
            report['rows'] = count_rows(connection)
            if arguments.write_check:
                write_check(connection)
                if count_rows(connection) != report['rows']:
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
