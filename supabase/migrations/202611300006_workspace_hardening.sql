create function public.validate_flow_data(p_kind text,p_data jsonb)
returns void language plpgsql immutable set search_path=public,pg_temp as $$
declare entry jsonb; key text;
begin
  if p_data is null or jsonb_typeof(p_data)<>'object' or p_data?'_partial' then raise exception 'Invalid workspace payload.'; end if;
  if p_kind in ('profile','service_request','review','document') and octet_length(p_data::text)>10000 then raise exception 'This record is too large.'; end if;
  foreach key in array array['home_ids','place_ids','interests','tags'] loop
    if p_data?key then
      if jsonb_typeof(p_data->key)<>'array' or jsonb_array_length(p_data->key)>100 then raise exception 'Invalid list field.'; end if;
      for entry in select * from jsonb_array_elements(p_data->key) loop
        if jsonb_typeof(entry)<>'string' or length(entry#>>'{}')>150 then raise exception 'Invalid list item.'; end if;
      end loop;
    end if;
  end loop;
  if p_data?'items' then
    if jsonb_typeof(p_data->'items')<>'array' or jsonb_array_length(p_data->'items')>100 then raise exception 'Use at most 100 planning items.'; end if;
    for entry in select * from jsonb_array_elements(p_data->'items') loop
      if jsonb_typeof(entry)<>'object' or not entry?&array['id','label','type'] or jsonb_typeof(entry->'label')<>'string' or length(entry->>'label') not between 1 and 150 then raise exception 'Invalid planning item title.'; end if;
      if entry->>'type' not in ('Heading','Note','Place','Home','Link','Quote','task','visit','event','place','home','custom') then raise exception 'Invalid planning item type.'; end if;
      if jsonb_typeof(entry->'id')<>'string' or jsonb_typeof(entry->'type')<>'string' then raise exception 'Invalid planning item identity.'; end if;
      if entry?'day' and (jsonb_typeof(entry->'day')<>'number' or (entry->>'day')::integer not between 1 and 14) then raise exception 'Invalid guide day.'; end if;
      if entry?'note' and (jsonb_typeof(entry->'note')<>'string' or length(entry->>'note')>2000) then raise exception 'Invalid item note.'; end if;
      if entry?'url' and coalesce(entry->>'url','')<>'' and entry->>'url' !~ '^https://[^[:space:]]+$' then raise exception 'Use HTTPS source links.'; end if;
      if entry?'when' and jsonb_typeof(entry->'when')<>'null' then
        if jsonb_typeof(entry->'when')<>'string' then raise exception 'Invalid scheduled time.'; end if;
        perform (entry->>'when')::timestamptz;
      end if;
    end loop;
  end if;
  if p_data?'messages' then
    if jsonb_typeof(p_data->'messages')<>'array' or jsonb_array_length(p_data->'messages')>20 then raise exception 'Use at most 20 saved messages.'; end if;
    for entry in select * from jsonb_array_elements(p_data->'messages') loop
      if not entry?&array['role','content'] or jsonb_typeof(entry->'role')<>'string' or entry->>'role' not in ('user','assistant') or jsonb_typeof(entry->'content')<>'string' or length(entry->>'content') not between 1 and 4000 then raise exception 'Invalid conversation message.'; end if;
    end loop;
  end if;
  if p_data?'summary' and (jsonb_typeof(p_data->'summary')<>'string' or length(p_data->>'summary')>2000) then raise exception 'Overview too large.'; end if;
  if p_data?'layout' and p_data->>'layout' not in ('List','Day by day','Categorized') then raise exception 'Invalid guide layout.'; end if;
  if p_kind='profile' then
    if p_data?'budget' and (jsonb_typeof(p_data->'budget')<>'number' or (p_data->>'budget')::numeric not between 35000 and 100000) then raise exception 'Invalid living budget.'; end if;
    if p_data?'tone' and p_data->>'tone' not in ('Neutral','Casual','Professional') then raise exception 'Invalid assistant style.'; end if;
  end if;
  if p_kind='service_request' and coalesce(p_data->>'status','')<>'pending' then raise exception 'Applicants cannot declare an operator resolution.'; end if;
  if p_kind='review' and (jsonb_typeof(p_data->'rating')<>'number' or (p_data->>'rating')::numeric not between 1 and 5) then raise exception 'Invalid private rating.'; end if;
  if p_data?'url' and coalesce(p_data->>'url','')<>'' and p_data->>'url' !~ '^https://[^[:space:]]+$' then raise exception 'Use an HTTPS document link.'; end if;
end $$;
revoke all on function public.validate_flow_data(text,jsonb) from public;
create function public.validate_flow_record_trigger() returns trigger language plpgsql set search_path=public,pg_temp as $$
begin perform public.validate_flow_data(new.kind,new.data); return new; end $$;
create trigger valid_flow_record before insert or update of data on public.flow_records for each row execute function public.validate_flow_record_trigger();

create function public.flow_catalog(p_limit integer default 200,p_offset integer default 0)
returns setof jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
  if auth.uid() is null then raise exception 'Sign in first.'; end if;
  return query select jsonb_build_object('id',r.id,'kind',r.kind,'name',r.name,'revision',r.revision,'data',
    case when r.kind='profile' then r.data else jsonb_strip_nulls(jsonb_build_object('_partial',true,
      'summary',left(r.data->>'summary',300),'area',r.data->'area','layout',r.data->'layout','cover_home_id',r.data->'cover_home_id',
      'items_count',coalesce(jsonb_array_length(r.data->'items'),0),'messages_count',coalesce(jsonb_array_length(r.data->'messages'),0),
      'home_count',coalesce(jsonb_array_length(r.data->'home_ids'),0),'place_count',coalesce(jsonb_array_length(r.data->'place_ids'),0),
      'home_id',r.data->'home_id','rating',r.data->'rating','tags',r.data->'tags','note',left(r.data->>'note',300),
      'type',r.data->'type','status',r.data->'status','booking_name',r.data->'booking_name','amount',r.data->'amount',
      'url',r.data->'url','message',left(r.data->>'message',300),'draft',r.data->'draft')) end)
    from public.flow_records r where r.user_id=auth.uid() order by r.updated_at desc,r.id
    limit least(greatest(p_limit,1),200) offset greatest(p_offset,0);
end $$;
create function public.get_flow_record(p_id uuid)
returns jsonb language sql stable security definer set search_path=public,pg_temp as $$
  select to_jsonb(r)-'user_id'-'updated_at' from public.flow_records r where r.id=p_id and r.user_id=auth.uid()
$$;
revoke all on function public.flow_catalog(integer,integer),public.get_flow_record(uuid) from public;
grant execute on function public.flow_catalog(integer,integer),public.get_flow_record(uuid) to authenticated;
grant execute on function public.validate_flow_data(text,jsonb) to service_role;
revoke select on public.homes from anon,authenticated;
grant select(id,name,area,description,bedrooms,square_feet,monthly_rent,image,unit_type,metro,published,rules,latitude,longitude,images,accessibility_features,accessibility_verified,revision)
  on public.homes to anon,authenticated;
create function public.set_saved_home(p_home_id text,p_value boolean)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare uid uuid:=auth.uid();
begin
  if uid is null or p_value is null then raise exception 'Sign in first.'; end if;
  perform pg_advisory_xact_lock(hashtextextended(uid::text,4));
  if p_value then
    if not exists(select 1 from public.homes where id=p_home_id and published) then raise exception 'Published home not found.'; end if;
    if not exists(select 1 from public.saved_homes where user_id=uid and home_id=p_home_id)
      and (select count(*) from public.saved_homes where user_id=uid)>=100 then raise exception 'Your shortlist is limited to 100 homes. Remove one before adding another.'; end if;
    insert into public.saved_homes(user_id,home_id) values(uid,p_home_id) on conflict do nothing;
  else delete from public.saved_homes where user_id=uid and home_id=p_home_id; end if;
end $$;
revoke all on function public.set_saved_home(text,boolean) from public;
grant execute on function public.set_saved_home(text,boolean) to authenticated;
revoke insert,update,delete on public.saved_homes from authenticated;
