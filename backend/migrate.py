"""Apply database/migrations/*.sql once each. Usage: python migrate.py"""
import os
import pathlib

import psycopg

MIGRATIONS = pathlib.Path(
    os.environ.get("MIGRATIONS_DIR")
    or pathlib.Path(__file__).resolve().parent.parent / "database" / "migrations"
)


def migrate(url: str) -> None:
    with psycopg.connect(url) as db:
        db.execute("create table if not exists schema_migrations (name text primary key)")
        db.execute("alter table schema_migrations enable row level security")
        db.execute("select pg_advisory_xact_lock(727274)")
        done = {r[0] for r in db.execute("select name from schema_migrations")}
        for path in sorted(MIGRATIONS.glob("*.sql")):
            if path.name not in done:
                db.execute(path.read_text())
                db.execute("insert into schema_migrations values (%s)", [path.name])
                print("applied", path.name)


if __name__ == "__main__":
    migrate(os.environ["DATABASE_URL"])
