"""Prepare a transaction for an explicitly confirmed empty Supabase project.

This writes SQL only; it never connects to or mutates a database. Review and
execute through the authorized project dashboard. Output is Git-ignored.
"""
import argparse
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def prepare(seed=False):
    parts = ["""begin;
do $preflight$
begin
  if exists(select 1 from pg_tables where schemaname='public')
    or exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public') then
    raise exception 'Expected an empty public schema. No existing project data will be replaced.';
  end if;
end $preflight$;
create schema if not exists supabase_migrations;
create table if not exists supabase_migrations.schema_migrations(version text primary key, statements text[], name text);
alter table supabase_migrations.schema_migrations enable row level security;
revoke all on table supabase_migrations.schema_migrations from anon,authenticated;
revoke all on schema supabase_migrations from public;
revoke all on schema supabase_migrations from anon,authenticated;
"""]
    for path in sorted((ROOT / 'supabase/migrations').glob('*.sql')):
        version, name = path.stem.split('_', 1)
        sql = path.read_text()
        delimiter = '$alta_' + version + '$'
        if delimiter in sql:
            raise ValueError('Unexpected migration delimiter.')
        parts += [sql, f"insert into supabase_migrations.schema_migrations(version,name,statements) values('{version}','{name}',array[{delimiter}{sql}{delimiter}]);"]
    if seed:
        for name in ['seed.sql', 'gallery_seed.sql', 'events_seed.sql']:
            parts.append((ROOT / 'supabase' / name).read_text())
    parts += ["commit;", "select (select count(*) from supabase_migrations.schema_migrations) as applied_migrations, (select count(*) from public.homes) as review_homes, (select count(*) from public.homes where not (rules->>'is_draft')::boolean) as finalized_homes;"]
    destination = ROOT / '.vercel/alta-bootstrap.sql'
    destination.parent.mkdir(exist_ok=True)
    destination.write_text('\n'.join(parts))
    print(f'Prepared {destination}; {destination.stat().st_size} bytes. No database changes performed.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--draft-samples', action='store_true')
    prepare(parser.parse_args().draft_samples)
