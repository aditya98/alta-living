-- Profiles remain private flow_records with existing ownership/revision guards.
create function public.validate_profile_details_trigger()
returns trigger language plpgsql set search_path=public,pg_temp as $$
declare field text; cap integer; entry jsonb;
begin
  if new.kind <> 'profile' then return new; end if;
  foreach field in array array['bio','occupation','hometown'] loop
    cap := case when field='bio' then 500 else 100 end;
    if new.data?field and (jsonb_typeof(new.data->field)<>'string' or length(new.data->>field)>cap) then
      raise exception 'Invalid profile %.',field;
    end if;
  end loop;
  if new.data?'avatar_style' and (jsonb_typeof(new.data->'avatar_style')<>'string' or new.data->>'avatar_style' not in ('forest','yellow','pale','ink')) then
    raise exception 'Invalid profile avatar colour.';
  end if;
  if new.data?'languages' then
    if jsonb_typeof(new.data->'languages')<>'array' or jsonb_array_length(new.data->'languages')>6 then
      raise exception 'Choose up to six supported languages.';
    end if;
    for entry in select * from jsonb_array_elements(new.data->'languages') loop
      if jsonb_typeof(entry)<>'string' or entry#>>'{}' not in ('English','Hindi','Kannada','Tamil','Telugu','Malayalam') then
        raise exception 'Invalid profile language.';
      end if;
    end loop;
  end if;
  return new;
end $$;
revoke all on function public.validate_profile_details_trigger() from public;
create trigger valid_profile_details before insert or update of data on public.flow_records
  for each row execute function public.validate_profile_details_trigger();
