alter table public.homes add column images jsonb not null default '[]'::jsonb check(jsonb_typeof(images)='array' and jsonb_array_length(images)<=30);
alter table public.homes add column accessibility_features jsonb not null default '[]'::jsonb check(jsonb_typeof(accessibility_features)='array');
alter table public.homes add column accessibility_verified boolean not null default false;
alter table public.homes add column revision integer not null default 1;
alter table public.homes add column source_submission uuid unique references public.flow_records(id) on delete set null;
create table public.alta_staff (
  user_id uuid primary key references auth.users(id) on delete cascade,
  active boolean not null default true
);
alter table public.alta_staff enable row level security;
revoke all on public.alta_staff from anon,authenticated;
grant all on public.alta_staff to service_role;
create function public.is_alta_staff() returns boolean language sql stable security definer set search_path=public,pg_temp as $$
  select auth.uid() is not null and exists(select 1 from public.alta_staff where user_id=auth.uid() and active)
$$;
revoke all on function public.is_alta_staff() from public;
grant execute on function public.is_alta_staff() to authenticated;
create table public.booking_review_audit (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id),
  staff_id uuid not null references auth.users(id),
  action text not null check(action in ('approve','decline')),
  note text not null check(length(note)<=2000),
  created_at timestamptz not null default now()
);
alter table public.booking_review_audit enable row level security;
create policy staff_audit_read on public.booking_review_audit for select to authenticated using(public.is_alta_staff());
grant select on public.booking_review_audit to authenticated;
grant all on public.booking_review_audit to service_role;
create function public.staff_booking_queue()
returns setof jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
  if not public.is_alta_staff() then raise exception 'Alta staff access required.'; end if;
  return query select to_jsonb(b)-'request_key' from public.bookings b where status='pending' order by created_at limit 100;
end $$;
create function public.staff_submission_queue()
returns setof jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
  if not public.is_alta_staff() then raise exception 'Alta staff access required.'; end if;
  return query select to_jsonb(r) from public.flow_records r where kind='service_request' order by updated_at desc limit 100;
end $$;
create function public.staff_review_booking(p_id uuid,p_action text,p_note text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare b public.bookings;
begin
  if not public.is_alta_staff() then raise exception 'Alta staff access required.'; end if;
  if p_action is null or p_action not in ('approve','decline') or p_note is null or length(p_note)>2000 then raise exception 'Invalid review action.'; end if;
  select * into b from public.bookings where id=p_id for update;
  if not found or b.status<>'pending' then raise exception 'This is no longer a pending request. Refresh the queue.'; end if;
  if p_action='approve' then perform public.confirm_booking(p_id);
  else update public.bookings set status='declined' where id=p_id; end if;
  insert into public.booking_review_audit(booking_id,staff_id,action,note) values(p_id,auth.uid(),p_action,p_note);
  select * into b from public.bookings where id=p_id;
  return to_jsonb(b)-'request_key';
end $$;
create function public.staff_update_home(p_id text,p_monthly_rent numeric,p_rules jsonb,p_published boolean,p_expected_revision integer,p_image text default null)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if not public.is_alta_staff() then raise exception 'Alta staff access required.'; end if;
  if p_monthly_rent is null or p_rules is null or p_published is null or p_expected_revision is null then raise exception 'Missing home settings.'; end if;
  if p_image is not null and p_image not like 'https://%' then raise exception 'Use an approved HTTPS photo URL.'; end if;
  if p_published and ((p_rules->>'is_draft')::boolean or not exists(select 1 from public.homes where id=p_id and coalesce(p_image,image)<>'')) then
    raise exception 'Finalize rental policies and provide approved property photography before publishing.';
  end if;
  update public.homes set monthly_rent=p_monthly_rent,rules=p_rules,published=p_published,image=coalesce(p_image,image),revision=revision+1 where id=p_id and revision=p_expected_revision;
  if not found then raise exception 'Home changed. Refresh the catalog before saving.'; end if;
  -- Existing accepted booking snapshots are never rewritten.
end $$;
revoke all on function public.staff_booking_queue(),public.staff_submission_queue(),public.staff_review_booking(uuid,text,text),
  public.staff_update_home(text,numeric,jsonb,boolean,integer,text) from public;
grant execute on function public.staff_booking_queue(),public.staff_submission_queue(),public.staff_review_booking(uuid,text,text),
  public.staff_update_home(text,numeric,jsonb,boolean,integer,text) to authenticated;

create function public.staff_home_catalog() returns setof jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
  if not public.is_alta_staff() then raise exception 'Alta staff access required.'; end if;
  return query select to_jsonb(h)||jsonb_build_object('available_units',0) from public.homes h order by name,id limit 100;
end $$;
create function public.staff_create_draft_home(p_home jsonb,p_submission_id uuid default null)
returns text language plpgsql security definer set search_path=public,pg_temp as $$
declare home_id text:= 'alta-'||replace(gen_random_uuid()::text,'-',''); n integer;
begin
  if not public.is_alta_staff() then raise exception 'Alta staff access required.'; end if;
  if p_submission_id is not null then
    perform 1 from public.flow_records where id=p_submission_id and kind='service_request' and data->>'category'='Owner submission' for update;
    if not found then raise exception 'Owner submission not found.'; end if;
    select id into home_id from public.homes where source_submission=p_submission_id;
    if found then return home_id; end if;
    home_id:='alta-'||replace(gen_random_uuid()::text,'-','');
  end if;
  n:=(p_home->>'unit_count')::integer;
  if n is null or n not between 1 and 1000 then raise exception 'Use 1–1000 rentable units.'; end if;
  if coalesce(p_home->>'image','')<>'' and p_home->>'image' not like 'https://%' then raise exception 'Use an approved HTTPS photo URL.'; end if;
  insert into public.homes(id,name,area,description,bedrooms,square_feet,monthly_rent,image,unit_type,metro,published,rules,source_submission)
  values(home_id,p_home->>'name',p_home->>'area',p_home->>'description',(p_home->>'bedrooms')::integer,(p_home->>'square_feet')::integer,
    (p_home->>'monthly_rent')::numeric,coalesce(p_home->>'image',''),p_home->>'unit_type',coalesce(p_home->>'metro','Not yet verified'),false,
    jsonb_set(p_home->'rules','{is_draft}','true'::jsonb),p_submission_id);
  insert into public.units(home_id,label) select home_id,'Unit '||i::text from generate_series(1,n) as i;
  return home_id;
end $$;
revoke all on function public.staff_home_catalog(),public.staff_create_draft_home(jsonb,uuid) from public;
grant execute on function public.staff_home_catalog(),public.staff_create_draft_home(jsonb,uuid) to authenticated;
