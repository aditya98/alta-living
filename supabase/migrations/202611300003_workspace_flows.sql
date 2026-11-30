-- Private planning entities with optimistic concurrency, not a shared mutable
-- JSON blob. All tenant writes go through owner-scoped, revision-checked RPCs.
create table public.flow_records (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check(kind in ('profile','collection','plan','guide','thread','review','service_request','document')),
  name text not null check(length(trim(name)) between 1 and 100),
  data jsonb not null check(jsonb_typeof(data)='object' and octet_length(data::text)<=100000),
  revision integer not null default 1 check(revision>0),
  updated_at timestamptz not null default now()
);
create index flow_records_owner_kind_idx on public.flow_records(user_id,kind,updated_at desc);
create unique index flow_records_one_profile on public.flow_records(user_id) where kind='profile';
alter table public.flow_records enable row level security;
create policy own_flow_records on public.flow_records for select to authenticated using(user_id=(select auth.uid()));
revoke all on public.flow_records from anon,authenticated;
grant select on public.flow_records to authenticated;
grant all on public.flow_records to service_role;

create function public.write_flow_record(p_id uuid,p_kind text,p_name text,p_data jsonb,p_expected_revision integer)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare uid uuid:=auth.uid(); r public.flow_records;
begin
  if uid is null then raise exception 'Sign in first.'; end if;
  if p_id is null or p_data is null or p_name is null or p_expected_revision is null then raise exception 'Missing record fields.'; end if;
  perform pg_advisory_xact_lock(hashtextextended(uid::text,2));
  select * into r from public.flow_records where id=p_id for update;
  if found then
    if r.user_id<>uid then raise exception 'Record not found.'; end if;
    if r.revision<>p_expected_revision or r.kind<>p_kind then raise exception 'This item changed on another device. Refresh and retry.'; end if;
    update public.flow_records set name=trim(p_name),data=p_data,revision=revision+1,updated_at=now() where id=p_id returning * into r;
  else
    if p_expected_revision<>0 then raise exception 'This item was deleted. Refresh and retry.'; end if;
    if (select count(*) from public.flow_records where user_id=uid)>=200 then raise exception 'Workspace limit reached (200 records).'; end if;
    insert into public.flow_records(id,user_id,kind,name,data) values(p_id,uid,p_kind,trim(p_name),p_data) returning * into r;
  end if;
  return to_jsonb(r)-'user_id'-'updated_at';
end $$;
create function public.delete_flow_record(p_id uuid,p_expected_revision integer)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if auth.uid() is null then raise exception 'Sign in first.'; end if;
  delete from public.flow_records where id=p_id and user_id=auth.uid() and revision=p_expected_revision;
  if not found then raise exception 'This item changed or is no longer available. Refresh and retry.'; end if;
end $$;

create table public.flow_shares (
  record_id uuid primary key references public.flow_records(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  token text unique not null default replace(gen_random_uuid()::text||gen_random_uuid()::text,'-',''),
  created_at timestamptz not null default now()
);
alter table public.flow_shares enable row level security;
create policy own_flow_shares on public.flow_shares for select to authenticated using(owner_id=(select auth.uid()));
revoke all on public.flow_shares from anon,authenticated;
grant select on public.flow_shares to authenticated;
grant all on public.flow_shares to service_role;
create function public.share_flow_record(p_id uuid)
returns text language plpgsql security definer set search_path=public,pg_temp as $$
declare token_value text;
begin
  if auth.uid() is null or not exists(select 1 from public.flow_records where id=p_id and user_id=auth.uid() and kind in ('collection','guide')) then
    raise exception 'Only your own collection or guide can be shared.';
  end if;
  insert into public.flow_shares(record_id,owner_id) values(p_id,auth.uid())
    on conflict(record_id) do update set owner_id=excluded.owner_id returning token into token_value;
  return token_value;
end $$;
create function public.revoke_flow_share(p_id uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if auth.uid() is null then raise exception 'Sign in first.'; end if;
  delete from public.flow_shares where record_id=p_id and owner_id=auth.uid();
end $$;
create function public.read_flow_share(p_token text)
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare r public.flow_records;
begin
  if p_token is null or p_token !~ '^[a-f0-9]{64}$' then return null; end if;
  select f.* into r from public.flow_shares s join public.flow_records f on f.id=s.record_id
    where s.token=p_token and f.kind in ('collection','guide');
  if not found then return null; end if;
  -- Intentional bearer-link read access to this single explicitly shared record.
  -- Never expose owner identity, chat, bookings, preferences or documents.
  return jsonb_build_object('id',r.id,'kind',r.kind,'name',r.name,'data',r.data,'revision',r.revision);
end $$;
revoke all on function public.write_flow_record(uuid,text,text,jsonb,integer),public.delete_flow_record(uuid,integer),
  public.share_flow_record(uuid),public.revoke_flow_share(uuid),public.read_flow_share(text) from public;
grant execute on function public.write_flow_record(uuid,text,text,jsonb,integer),public.delete_flow_record(uuid,integer),
  public.share_flow_record(uuid),public.revoke_flow_share(uuid) to authenticated;
grant execute on function public.read_flow_share(text) to anon,authenticated;

create table public.flow_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  booking_id uuid references public.bookings(id) on delete cascade,
  title text not null,
  message text not null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index flow_notifications_owner_idx on public.flow_notifications(user_id,created_at desc);
alter table public.flow_notifications enable row level security;
create policy own_flow_notifications on public.flow_notifications for select to authenticated using(user_id=(select auth.uid()));
create policy mark_own_notifications on public.flow_notifications for update to authenticated
  using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
revoke all on public.flow_notifications from anon,authenticated;
grant select,update(read_at) on public.flow_notifications to authenticated;
grant all on public.flow_notifications to service_role;
create function public.notify_booking_change() returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if TG_OP='INSERT' or old.status is distinct from new.status then
    insert into public.flow_notifications(user_id,booking_id,title,message)
      values(new.user_id,new.id,new.home_name||': '||new.status,
        case new.status when 'pending' then 'Request received. No unit is reserved until Alta confirms.'
          when 'confirmed' then 'Your stay has been confirmed. Review your quoted conditions in My stays.'
          when 'cancelled' then 'Your pending request was withdrawn.' else 'Alta updated your request status.' end);
  end if;
  return new;
end $$;
create trigger booking_flow_update after insert or update of status on public.bookings for each row execute function public.notify_booking_change();
