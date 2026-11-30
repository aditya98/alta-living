-- Stable bounded pages, narrow detail hydration, and a reusable inventory
-- calculation. No per-card network requests or unbounded catalog response.
create index homes_published_sort_idx on public.homes(name,id) where published;
create index homes_discovery_text_idx on public.homes using gin(to_tsvector('simple',name||' '||area)) where published;
create function public.home_search_query(p_text text) returns tsquery language sql immutable set search_path=pg_catalog,public as $$
  select to_tsquery('simple',string_agg(quote_literal(token)||':*',' & '))
    from regexp_split_to_table(lower(coalesce(p_text,'')),'[^[:alnum:]]+') as token where token<>''
$$;
revoke all on function public.home_search_query(text) from public;
create function public.available_unit_count(p_home_id text,p_start date,p_end date)
returns bigint language sql stable security definer set search_path=public,pg_temp as $$
  select count(*) from public.units u where u.home_id=p_home_id and u.active and not exists(
    select 1 from public.bookings b where b.unit_id=u.id and b.status='confirmed'
    and daterange(b.start_date,b.end_date,'[)') && daterange(p_start,p_end,'[)'))
$$;
revoke all on function public.available_unit_count(text,date,date) from public,anon,authenticated;
drop function public.search_homes(date,date,text,numeric,integer,integer,integer);
create function public.search_homes(p_start date,p_end date,p_search text default '',p_max_rent numeric default 10000000,
  p_bedrooms integer default null,p_limit integer default 31,p_offset integer default 0,p_unit_type text default null,
  p_only_available boolean default false,p_sort text default 'recommended')
returns setof jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare search_query tsquery;
begin
  if p_start is null or p_end is null or p_start<current_date or p_end<=p_start or p_end-p_start>730 then raise exception 'Choose valid stay dates (1–730 nights).'; end if;
  if p_sort not in ('recommended','price_asc','price_desc') or p_sort is null then raise exception 'Invalid sort order.'; end if;
  if length(coalesce(p_search,''))>200 then raise exception 'Search text is too long.'; end if;
  search_query:=public.home_search_query(p_search);
  return query select to_jsonb(h)-'published'-'source_submission'||jsonb_build_object('available_units',
    case when p_end-p_start<(h.rules->>'minimum_nights')::integer then 0 else public.available_unit_count(h.id,p_start,p_end) end)
    from public.homes h where h.published and (trim(coalesce(p_search,''))='' or to_tsvector('simple',h.name||' '||h.area)@@search_query)
    and h.monthly_rent<=coalesce(p_max_rent,10000000) and (p_bedrooms is null or h.bedrooms=p_bedrooms)
    and (p_unit_type is null or h.unit_type=p_unit_type)
    and (not p_only_available or (p_end-p_start>=(h.rules->>'minimum_nights')::integer and public.available_unit_count(h.id,p_start,p_end)>0))
    order by case when p_sort='price_asc' then h.monthly_rent end asc,
      case when p_sort='price_desc' then h.monthly_rent end desc,h.name,h.id
    limit least(greatest(p_limit,1),100) offset least(greatest(p_offset,0),100000);
end $$;
create function public.get_homes_by_ids(p_ids text[],p_start date,p_end date)
returns setof jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
  if p_ids is null or cardinality(p_ids)>100 then raise exception 'Use at most 100 home IDs.'; end if;
  if p_start is null or p_end is null or p_start<current_date or p_end<=p_start or p_end-p_start>730 then raise exception 'Invalid stay dates.'; end if;
  return query select to_jsonb(h)-'published'-'source_submission'||jsonb_build_object('available_units',
    case when p_end-p_start<(h.rules->>'minimum_nights')::integer then 0 else public.available_unit_count(h.id,p_start,p_end) end)
    from public.homes h where h.published and h.id=any(p_ids) order by h.name,h.id;
end $$;
revoke all on function public.search_homes(date,date,text,numeric,integer,integer,integer,text,boolean,text),public.get_homes_by_ids(text[],date,date) from public;
grant execute on function public.search_homes(date,date,text,numeric,integer,integer,integer,text,boolean,text),public.get_homes_by_ids(text[],date,date) to anon,authenticated;
