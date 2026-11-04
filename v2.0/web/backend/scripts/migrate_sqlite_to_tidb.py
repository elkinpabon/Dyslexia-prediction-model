"""Planifica o aplica la migración local a TiDB sin borrar el SQLite de origen."""

import argparse
import json
import sqlite3
import sys
from datetime import datetime, timezone
from pathlib import Path

from sqlalchemy import create_engine

BACKEND_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND_ROOT))

from app.config import Config
from app.models.database import db
from app.services.database_migration import MigrationError, apply_migration, plan_migration


def readonly_engine(path):
    return create_engine('sqlite://', creator=lambda: sqlite3.connect(
        path.resolve().as_uri() + '?mode=ro', uri=True,
    ), hide_parameters=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, default=Path(Config.DB_PATH))
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--apply', action='store_true')
    mode.add_argument('--dry-run', action='store_true')
    arguments = parser.parse_args()
    if not arguments.source.is_file():
        print('No existe el SQLite de origen; no se crea uno vacío.')
        return 1
    source = readonly_engine(arguments.source)
    target = create_engine(Config.SQLALCHEMY_DATABASE_URI, **Config.SQLALCHEMY_ENGINE_OPTIONS)
    try:
        if target.dialect.name != 'mysql':
            raise MigrationError('Configura una conexión remota MySQL/TiDB antes de migrar')
        plan = plan_migration(source, target, db.metadata)
        if not arguments.apply:
            print(json.dumps({'mode': 'dry-run', **plan.summary()}, ensure_ascii=True))
            return 0

        backup_folder = BACKEND_ROOT.parents[1] / '.runtime' / 'backups'
        backup_folder.mkdir(parents=True, exist_ok=True)
        stamp = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        backup = backup_folder / f'before-tidb-{stamp}.sqlite'
        with sqlite3.connect(arguments.source.resolve().as_uri() + '?mode=ro', uri=True) as original:
            with sqlite3.connect(backup) as copy:
                original.backup(copy)
        # Migrar exactamente el respaldo que se conserva, no otra lectura
        # del fichero que una aplicación podría haber cambiado entre tanto.
        snapshot = readonly_engine(backup)
        try:
            plan = plan_migration(snapshot, target, db.metadata)
            report = apply_migration(target, db.metadata, plan)
        finally:
            snapshot.dispose()
        print(json.dumps({'mode': 'apply', 'backup': str(backup), **report}, ensure_ascii=True))
        return 0
    except MigrationError as error:
        print(str(error))
        return 1
    except Exception as error:
        # No imprimir mensajes SQL/URL de terceros que puedan incluir datos.
        print(f'La copia no se completó ({type(error).__name__}); el SQLite de origen se conserva.')
        return 1
    finally:
        source.dispose()
        target.dispose()


if __name__ == '__main__':
    raise SystemExit(main())
