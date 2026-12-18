"""Run from the host with Python 3 and the running PostgreSQL container."""
import argparse
import json
import os
from statistics import median
from pathlib import Path
import re
import subprocess

HERE = Path(__file__).resolve().parent
SRC = HERE.parents[1] / 'src'
ROLES = SRC / 'role_requests'
DATA = HERE.parent / 'year_data'
CONTAINER = os.getenv('PG_CONTAINER', 'database-coursework-access-control-postgres')


def client(db, command, sql=''):
    args = ['docker', 'exec', '-i', '-e', 'PGDATABASE=' + db, CONTAINER, 'sh', '-c',
            'exec "$@" -U "$POSTGRES_USER" -d "$PGDATABASE"', 'run', *command]
    return subprocess.run(args, input=sql, text=True, stdout=subprocess.PIPE,
                          check=True).stdout


def execute(db, sql):
    return client(db, ['psql', '-XqAt', '-v', 'ON_ERROR_STOP=1'], sql)


def read(path):
    return path.read_text(encoding='utf-8-sig').strip() + '\n'


def setup(db):
    execute('postgres', f'CREATE DATABASE "{db}" TEMPLATE template0;')
    files = [SRC / 'migrations/schema.sql', SRC / 'data/reference.sql',
             SRC / 'administration/indexes/members.sql', SRC / 'document_access/indexes/documents.sql']
    for folder in ('views', 'functions', 'procedures', 'queries', 'triggers'):
        files.extend(sorted((SRC / 'administration' / folder).glob('*/*.sql')))
    execute(db, ''.join(map(read, files)))
    # Historical grants already have audit rows. Install role triggers after import.
    seed = ''.join(read(p) for p in sorted(DATA.glob('0*.sql')))
    execute(db, """SET TIME ZONE 'UTC';
        BEGIN;
        SET LOCAL seed.as_of = '2026-12-17';
        SET LOCAL seed.profile = 'stress';
        SET LOCAL seed.years = '5';
        """ + seed + 'COMMIT;')
    print('Validated five-year stress dataset', flush=True)
    docs = SRC / 'document_access'
    files = [docs / 'views' / name for name in ('view1.sql', 'view2.sql', 'mv.sql')]
    files.append(docs / 'indexes/monthly_permissions.sql')
    for folder in ('functions', 'triggers', 'procedures'):
        files.extend(sorted((docs / folder).glob('0*.sql')))
    files.extend(ROLES / line.split()[1] for line in read(ROLES / 'install.psql').splitlines()
                 if line.startswith(r'\ir '))
    files.extend(sorted((ROLES / 'views').glob('*.sql')))
    execute(db, ''.join(map(read, files)) + 'VACUUM ANALYZE;')
    print('Installed integrated SQL and updated statistics', flush=True)


def cases():
    views = ROLES / 'queries/examples'
    reports = ROLES / 'reports'
    params = """\\set project_id 1
\\set page_size 20
\\set employee_id 8
\\set recipient_id 8
\\set date_from '2026-01-01 00:00:00+03'
\\set date_to '2027-01-01 00:00:00+03'
"""
    week = "\\set date_from '2026-10-01 00:00:00+03'\n\\set date_to '2026-10-08 00:00:00+03'\n"
    yield 'pending', params, read(views / 'pending.sql')
    yield 'empty', params + '\\set project_id 20\n', read(views / 'pending.sql')
    yield 'current', params, read(views / 'current.sql')
    yield 'history', params, read(reports / 'history.sql')
    yield 'all_history', params + week + '\\set recipient_id NULL\n', read(reports / 'history.sql')
    yield 'reviews', params + week, read(reports / 'slow_reviews.sql')
    yield 'year', params, read(reports / 'slow_reviews.sql')
    yield 'monthly', params, read(views / 'monthly.sql')


def measure(db):
    out = Path('tmp') / db
    out.mkdir(parents=True, exist_ok=True)
    indexes = ''.join(read(p) for p in sorted((ROLES / 'indexes').glob('*.sql')))
    if execute(db, "SELECT to_regclass('role_requests_pending_by_role');").strip():
        raise ValueError('Indexes already installed. Use setup with a fresh name.')
    execute(db, read(HERE / 'check.sql'))
    results = {}
    summary = ['stage,case,rows,median_ms,shared_hits,shared_reads,checksum']
    for stage in ('before', 'after'):
        if stage == 'after':
            execute(db, indexes)
        inventory = execute(db, """
            SELECT version(), current_setting('shared_buffers'), current_setting('work_mem');
            SELECT relname, n_live_tup, pg_total_relation_size(relid)
            FROM pg_stat_user_tables ORDER BY relname;
            SELECT indexname, pg_relation_size(indexname::regclass), indexdef
            FROM pg_indexes WHERE schemaname = 'public' ORDER BY indexname;
        """)
        (out / (stage + '.txt')).write_text(inventory)
        for name, params, query in cases():
            # The SQL files supply their own terminating semicolons.
            explain = 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' + query
            check = 'SELECT count(*), md5(string_agg(row_to_json(t)::text, chr(10))) FROM (' + query.rstrip(';\n') + ') t;'
            raw = execute(db, params + check + '\n' + explain * 6)
            digest, raw = raw.split('\n', 1)
            if results.setdefault(name, digest) != digest:
                raise ValueError(f'Results changed for {name}')
            plans = []
            while raw.strip():
                raw = raw.lstrip()
                item, end = json.JSONDecoder().raw_decode(raw)
                plans.append(item[0])
                raw = raw[end:]
            (out / f'{stage}-{name}.json').write_text(json.dumps(plans, indent=2))
            times = [p['Execution Time'] for p in plans[1:]]
            root = plans[1 + times.index(median(times))]['Plan']
            rows, checksum = digest.split('|')
            line = [stage, name, rows, median(times), root['Shared Hit Blocks'],
                    root['Shared Read Blocks'], checksum]
            summary.append(','.join(map(str, line)))
            print(*line, flush=True)
        write = read(HERE / 'write.sql') + '''
            TRUNCATE audit_copy;
            EXPLAIN (ANALYZE, BUFFERS)
            INSERT INTO audit_copy OVERRIDING SYSTEM VALUE SELECT * FROM batch;
        ''' * 6
        times = execute(db, write)
        (out / f'{stage}-write.txt').write_text(times)
        print('audit insert ms', median(map(float, re.findall(
            r'Execution Time: ([0-9.]+)', times)[1:])), flush=True)
        (out / 'summary.csv').write_text('\n'.join(summary) + '\n')
        # One statement per transaction. Rotate projects across all size classes.
        query = read(ROLES / 'queries/examples/pending.sql').replace(':page_size', '20')
        script = '\\set project_id random(1,4000)\n' + query
        output = client(db, ['pgbench', '-n', '-c', '4', '-j', '2', '-T', '10',
                             '--random-seed=18', '-f', '-'], script)
        (out / f'{stage}-pgbench.txt').write_text(output)
        print(output, flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['setup', 'measure', 'trial'])
    parser.add_argument('database')
    args = parser.parse_args()
    if not re.fullmatch('role_bench_[a-z0-9_]{1,48}', args.database):
        parser.error('Use a new database named role_bench_<suffix>')
    if args.action == 'setup':
        setup(args.database)
    elif args.action == 'trial':
        sql = read(HERE / 'trial.sql')
        for name, params, query in cases():
            if name in ('reviews', 'year'):
                sql += params + ('EXPLAIN (ANALYZE, BUFFERS) ' + query) * 6
        print(execute(args.database, sql + 'ROLLBACK;'))
    else:
        measure(args.database)
