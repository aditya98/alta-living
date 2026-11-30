-- Apply to a new Supabase project. No privileged key belongs in the Flutter app.
create schema if not exists extensions;
create extension if not exists btree_gist with schema extensions;
set search_path = public, extensions;

create table public.homes (
  id text primary key,
  name text not null,
  area text not null,
  description text not null,
  bedrooms integer not null check (bedrooms between 0 and 20),
  square_feet integer not null check (square_feet > 0),
  monthly_rent numeric(12,2) not null check (monthly_rent > 0),
  image text not null,
  unit_type text not null check (unit_type in ('Private room', 'Entire home')),
  metro text not null,
  published boolean not null default false,
  rules jsonb not null check (
    rules ?& array['minimum_nights','deposit_months','notice_days','cancellation','inclusions','is_draft']
    and (rules->>'minimum_nights')::integer between 1 and 730
    and (rules->>'deposit_months')::numeric between 0 and 12
    and (rules->>'notice_days')::integer between 0 and 365
    and jsonb_typeof(rules->'inclusions') = 'array'
    and jsonb_typeof(rules->'is_draft') = 'boolean'
  )
);
-- An inventory unit is what is booked, not an entire listing/building.
create table public.units (
  id uuid primary key default gen_random_uuid(),
  home_id text not null references public.homes(id),
  label text not null,
  active boolean not null default true,
  unique (home_id, label)
);
create table public.saved_homes (
  user_id uuid not null references auth.users(id) on delete cascade,
  home_id text not null references public.homes(id) on delete cascade,
  primary key (user_id, home_id)
);
create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id),
  home_id text not null references public.homes(id),
  unit_id uuid not null references public.units(id),
  home_name text not null,
  start_date date not null,
  end_date date not null,
  status text not null default 'pending' check (status in ('pending','confirmed','cancelled','declined')),
  quote jsonb not null,
  request_key text not null check (length(request_key) between 16 and 128),
  created_at timestamptz not null default now(),
  unique (user_id, request_key),
  check (end_date > start_date and end_date - start_date <= 730),
  -- Checkout is exclusive; adjacent stays are valid. PostgreSQL prevents races.
  exclude using gist (unit_id with =, daterange(start_date,end_date,'[)') with &&)
    where (status = 'confirmed')
);
create table public.enquiries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  home_id text not null references public.homes(id),
  message text not null check (length(trim(message)) between 10 and 2000),
  created_at timestamptz not null default now()
);
create index homes_discovery_idx on public.homes (area, monthly_rent) where published;
create index units_home_idx on public.units (home_id) where active;
create index bookings_owner_idx on public.bookings (user_id, created_at desc);
create index enquiries_owner_idx on public.enquiries (user_id, created_at desc);

alter table public.homes enable row level security;
alter table public.units enable row level security;
alter table public.saved_homes enable row level security;
alter table public.bookings enable row level security;
alter table public.enquiries enable row level security;
create policy published_homes on public.homes for select to anon, authenticated using (published);
create policy saved_read on public.saved_homes for select to authenticated using (user_id = (select auth.uid()));
create policy saved_insert on public.saved_homes for insert to authenticated with check (
  user_id = (select auth.uid()) and exists (select 1 from public.homes h where h.id = home_id and h.published));
create policy saved_delete on public.saved_homes for delete to authenticated using (user_id = (select auth.uid()));
create policy booking_read on public.bookings for select to authenticated using (user_id = (select auth.uid()));
create policy enquiry_read on public.enquiries for select to authenticated using (user_id = (select auth.uid()));
create policy enquiry_insert on public.enquiries for insert to authenticated with check (
  user_id = (select auth.uid()) and exists (select 1 from public.homes h where h.id = home_id and h.published));
revoke all on public.homes, public.units, public.saved_homes, public.bookings, public.enquiries from anon, authenticated;
grant select on public.homes to anon, authenticated;
grant select, insert, delete on public.saved_homes to authenticated;
grant update(user_id,home_id) on public.saved_homes to authenticated;
create policy saved_upsert on public.saved_homes for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid())
    and exists (select 1 from public.homes h where h.id = home_id and h.published));
grant select on public.bookings to authenticated;
grant select, insert on public.enquiries to authenticated;
grant all on public.homes, public.units, public.saved_homes, public.bookings, public.enquiries to service_role;

create function public.search_homes(p_start date, p_end date, p_search text default '',
  p_max_rent numeric default 10000000, p_bedrooms integer default null,
  p_limit integer default 60, p_offset integer default 0)
returns setof jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if p_start is null or p_end is null or p_start < current_date or p_end <= p_start or p_end-p_start > 730 then
    raise exception 'Choose valid stay dates (1–730 nights).';
  end if;
  return query select to_jsonb(h) - 'published' || jsonb_build_object('available_units',
    case when p_end-p_start < (h.rules->>'minimum_nights')::integer then 0 else (
      select count(*) from public.units u where u.home_id = h.id and u.active and not exists (
        select 1 from public.bookings b where b.unit_id = u.id and b.status = 'confirmed'
        and daterange(b.start_date,b.end_date,'[)') && daterange(p_start,p_end,'[)')
      )) end)
    from public.homes h where h.published
    and (h.name || ' ' || h.area) ilike '%' || coalesce(p_search,'') || '%'
    and h.monthly_rent <= coalesce(p_max_rent,10000000)
    and (p_bedrooms is null or h.bedrooms = p_bedrooms)
    order by h.name limit least(greatest(p_limit,1),100) offset greatest(p_offset,0);
end $$;

create function public.quote_stay(p_home_id text, p_start date, p_end date)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare h public.homes; nights integer;
begin
  select * into h from public.homes where id = p_home_id and published for share;
  if not found then raise exception 'Home not found.'; end if;
  nights := p_end - p_start;
  if p_start is null or p_end is null or p_start < current_date or nights < (h.rules->>'minimum_nights')::integer or nights > 730 then
    raise exception 'Dates do not meet this home''s minimum stay (maximum 730 nights).';
  end if;
  if not exists (select 1 from public.units u where u.home_id = h.id and u.active and not exists (
    select 1 from public.bookings b where b.unit_id = u.id and b.status = 'confirmed'
    and daterange(b.start_date,b.end_date,'[)') && daterange(p_start,p_end,'[)')
  )) then raise exception 'No unit available for these dates.'; end if;
  return jsonb_build_object('nights',nights,'rent',round(h.monthly_rent*nights/30,2),
    'deposit',round(h.monthly_rent*(h.rules->>'deposit_months')::numeric,2),'rules',h.rules,
    'currency','INR','billing_basis','30-night prorated month');
end $$;

create function public.request_booking(p_home_id text, p_start date, p_end date, p_request_key text, p_expected_quote jsonb)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); q jsonb; chosen uuid; b public.bookings;
begin
  if uid is null then raise exception 'Sign in first.'; end if;
  if p_request_key is null or length(p_request_key) not between 16 and 128 then raise exception 'Invalid request key.'; end if;
  -- Serialize retries for one user/key without globally locking bookings.
  -- A separate per-user lock also makes the pending-request cap atomic.
  perform pg_advisory_xact_lock(hashtextextended(uid::text,1));
  perform pg_advisory_xact_lock(hashtextextended(uid::text || p_request_key,0));
  select * into b from public.bookings where user_id = uid and request_key = p_request_key;
  if found then
    if b.home_id <> p_home_id or b.start_date <> p_start or b.end_date <> p_end then raise exception 'Request key already used for another stay.'; end if;
    return to_jsonb(b);
  end if;
  if (select count(*) from public.bookings where user_id = uid and status = 'pending') >= 10 then
    raise exception 'You already have 10 pending requests. Contact Alta or withdraw a request.';
  end if;
  q := public.quote_stay(p_home_id,p_start,p_end);
  if p_expected_quote is null or (q - 'currency' - 'billing_basis') <> p_expected_quote then
    raise exception 'The quote changed. Refresh and review the updated price and terms.';
  end if;
  select u.id into chosen from public.units u where u.home_id = p_home_id and u.active and not exists (
    select 1 from public.bookings other where other.unit_id = u.id and other.status = 'confirmed'
    and daterange(other.start_date,other.end_date,'[)') && daterange(p_start,p_end,'[)')
  ) order by u.id limit 1;
  if chosen is null then raise exception 'Availability changed. Please refresh.'; end if;
  insert into public.bookings(user_id,home_id,unit_id,home_name,start_date,end_date,quote,request_key)
    select uid,h.id,chosen,h.name,p_start,p_end,q,p_request_key from public.homes h where h.id = p_home_id
    returning * into b;
  return to_jsonb(b);
end $$;

create function public.cancel_booking_request(p_id uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'Sign in first.'; end if;
  update public.bookings set status = 'cancelled' where id = p_id and user_id = auth.uid() and status = 'pending';
  if not found then raise exception 'Only your pending requests can be withdrawn. Contact Alta for confirmed stays.'; end if;
end $$;

-- Call only from a trusted admin service. Not callable by a mobile/web user.
create function public.confirm_booking(p_id uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare b public.bookings;
begin
  select * into b from public.bookings where id = p_id for update;
  if not found or b.status <> 'pending' then raise exception 'Not a pending request.'; end if;
  if (b.quote->'rules'->>'is_draft')::boolean then raise exception 'Draft terms cannot be confirmed. Finalize policies and obtain a new request.'; end if;
  perform 1 from public.units where id = b.unit_id and active for update;
  if not found then raise exception 'Unit no longer active.'; end if;
  if b.start_date < current_date then raise exception 'Move-in is in the past.'; end if;
  update public.bookings set status = 'confirmed' where id = p_id;
  -- The exclusion constraint is the final, atomic overlap check.
end $$;

revoke all on function public.search_homes(date,date,text,numeric,integer,integer,integer) from public;
revoke all on function public.quote_stay(text,date,date) from public;
revoke all on function public.request_booking(text,date,date,text,jsonb) from public;
revoke all on function public.cancel_booking_request(uuid) from public;
revoke all on function public.confirm_booking(uuid) from public, anon, authenticated;
grant execute on function public.search_homes(date,date,text,numeric,integer,integer,integer), public.quote_stay(text,date,date) to anon, authenticated;
grant execute on function public.request_booking(text,date,date,text,jsonb), public.cancel_booking_request(uuid) to authenticated;
grant execute on function public.confirm_booking(uuid) to service_role;

-- Private inventory and all booking writes are mediated by trusted RPCs.
-- No public bucket is needed for bundled prototype photography.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('home-images','home-images',true,5242880,array['image/jpeg','image/png','image/webp']) on conflict (id) do nothing;
-- Public reads only; authenticated users have no upload/delete policy.
create policy home_images_read on storage.objects for select to anon, authenticated using (bucket_id = 'home-images');
