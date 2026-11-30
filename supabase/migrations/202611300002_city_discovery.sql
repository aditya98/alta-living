alter table public.homes add column latitude double precision;
alter table public.homes add column longitude double precision;
alter table public.homes add constraint home_coordinates_valid check (
  (latitude is null and longitude is null) or
  (latitude is not null and longitude is not null and latitude between -90 and 90 and longitude between -180 and 180)
);
create table public.local_events (
  id text primary key,
  title text not null check (length(title) between 1 and 300),
  source text not null,
  url text not null check (url like 'https://%'),
  area text not null,
  category text not null,
  status_note text not null,
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at >= starts_at),
  checked_at timestamptz not null default now(),
  published boolean not null default false
);
create index local_events_upcoming_idx on public.local_events(starts_at,ends_at) where published;
alter table public.local_events enable row level security;
create policy public_upcoming_events on public.local_events for select to anon,authenticated
  using (published and ends_at > now());
revoke all on public.local_events from anon,authenticated;
grant select on public.local_events to anon,authenticated;
grant all on public.local_events to service_role;
create function public.replace_bic_events(p_rows jsonb)
returns integer language plpgsql security definer set search_path = public,pg_temp as $$
declare n integer;
begin
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 40 then raise exception 'Invalid event snapshot.'; end if;
  if exists(select 1 from jsonb_array_elements(p_rows) as e
    where e->>'source' <> 'BIC' or e->>'id' not like 'bic-%' or e->>'url' not like 'https://bangaloreinternationalcentre.org/%') then
    raise exception 'Only the configured BIC source is supported.';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('alta-bic-feed',0));
  update public.local_events set published=false,checked_at=now() where source='BIC';
  insert into public.local_events(id,title,source,url,area,category,status_note,starts_at,ends_at,checked_at,published)
    select id,title,source,url,area,category,status_note,starts_at,ends_at,checked_at,true
    from jsonb_to_recordset(p_rows) as x(id text,title text,source text,url text,area text,category text,status_note text,starts_at timestamptz,ends_at timestamptz,checked_at timestamptz)
    on conflict(id) do update set title=excluded.title,url=excluded.url,area=excluded.area,category=excluded.category,
      status_note=excluded.status_note,starts_at=excluded.starts_at,ends_at=excluded.ends_at,checked_at=excluded.checked_at,published=true;
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function public.replace_bic_events(jsonb) from public,anon,authenticated;
grant execute on function public.replace_bic_events(jsonb) to service_role;
-- Only trusted services/admins manage source records. No tenant writes.

create table public.assistant_usage (
  user_id uuid not null references auth.users(id) on delete cascade,
  feature text not null check(feature in ('text','voice')),
  day date not null,
  requests integer not null default 0,
  primary key(user_id,feature,day)
);
alter table public.assistant_usage enable row level security;
revoke all on public.assistant_usage from anon,authenticated;
create function public.consume_assistant_quota(p_user_id uuid,p_feature text)
returns boolean language plpgsql security definer set search_path = public,pg_temp as $$
declare n integer; max_requests integer;
begin
  if p_feature not in ('text','voice') or p_user_id is null then raise exception 'Invalid quota request.'; end if;
  max_requests := case when p_feature='text' then 30 else 10 end;
  insert into public.assistant_usage(user_id,feature,day,requests)
  values(p_user_id,p_feature,(now() at time zone 'UTC')::date,1)
  on conflict(user_id,feature,day) do update set requests=assistant_usage.requests+1
    where assistant_usage.requests < max_requests returning requests into n;
  return n is not null;
end $$;
revoke all on function public.consume_assistant_quota(uuid,text) from public,anon,authenticated;
grant execute on function public.consume_assistant_quota(uuid,text) to service_role;
