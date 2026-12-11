-- 015: atomic event creation with optional invitation details.
-- Existing RPC remains unchanged for old clients.
begin;
create function public.create_hulyai_event_with_details(p_profile_id uuid,p_title text,p_event_type text,p_currency text,p_details jsonb)
returns jsonb language plpgsql set search_path to '' as $$
declare v_event jsonb;
begin
  if p_details is null or jsonb_typeof(p_details) <> 'object' then raise exception 'Invalid details'; end if;
  if exists (select 1 from jsonb_each(p_details) as d(k,v) where k not in ('location','date_time','target_iso','dress_code','theme','gift_concept') or jsonb_typeof(v) not in ('string','null') or char_length(v #>> '{}') > 500) then raise exception 'Invalid details'; end if;
  v_event := public.create_hulyai_event(p_profile_id,p_title,p_event_type,p_currency);
  update public.events e set
    location = p_details->>'location',
    date_time = p_details->>'date_time',
    target_iso = (p_details->>'target_iso')::timestamptz,
    dress_code = p_details->>'dress_code',
    theme = p_details->>'theme',
    gift_concept = p_details->>'gift_concept'
  where e.id = (v_event->>'id')::uuid and e.owner_profile_id = p_profile_id
  returning to_jsonb(e) into v_event;
  if not found then raise exception 'Event update failed'; end if;
  return v_event;
end;
$$;
revoke all on function public.create_hulyai_event_with_details(uuid,text,text,text,jsonb) from public,anon,authenticated;
grant execute on function public.create_hulyai_event_with_details(uuid,text,text,text,jsonb) to service_role;
commit;
