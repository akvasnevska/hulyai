begin;

create table public.event_links (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete cascade,
  url text not null check (
    char_length(url) <= 2048 and url ~ '^https://[a-z0-9.-]+(:[0-9]+)?(/|$)'
    and url !~ '[[:space:][:cntrl:]]' and strpos(url, chr(92)) = 0
  ),
  label text check (char_length(label) between 1 and 120),
  preview_enabled boolean not null default true,
  preview_title text check (char_length(preview_title) between 1 and 200),
  preview_description text check (char_length(preview_description) between 1 and 300),
  constraint event_links_preview_enabled_check
    check (preview_enabled or (preview_title is null and preview_description is null)),
  constraint event_links_one_per_event unique (event_id)
);

alter table public.event_links enable row level security;
revoke all on public.event_links from public, anon, authenticated, service_role;
grant select, insert, update, delete on public.event_links to service_role;

create function public.set_hulyai_event_link(
  p_profile_id uuid, p_event_id uuid, p_link jsonb
)
returns jsonb language plpgsql set search_path to '' as $$
declare
  v_role text;
  v_link jsonb;
begin
  -- Use the same event-before-membership lock order as an event deletion.
  perform 1 from public.events where id = p_event_id for key share;
  if not found then
    raise exception 'Forbidden' using errcode = '42501';
  end if;

  -- Lock membership until the write commits, including during a concurrent role change.
  select role into v_role from public.event_participants
  where event_id = p_event_id and profile_id = p_profile_id and is_active
  for share;
  if not found or v_role not in ('owner', 'coorganizer') then
    raise exception 'Forbidden' using errcode = '42501';
  end if;

  if p_link is null then
    delete from public.event_links where event_id = p_event_id;
    return null;
  end if;

  insert into public.event_links as link
    (event_id, url, label, preview_enabled, preview_title, preview_description)
  values (
    p_event_id, p_link->>'url', p_link->>'label', (p_link->>'preview_enabled')::boolean,
    p_link->>'preview_title', p_link->>'preview_description'
  )
  on conflict on constraint event_links_one_per_event do update set
    url = excluded.url, label = excluded.label, preview_enabled = excluded.preview_enabled,
    preview_title = excluded.preview_title, preview_description = excluded.preview_description
  returning to_jsonb(link) into v_link;
  return v_link;
end;
$$;

-- The existing RPC still handles detail and owner membership creation.
create function public.create_hulyai_event_with_link(
  p_profile_id uuid, p_title text, p_event_type text, p_currency text,
  p_details jsonb, p_link jsonb
)
returns jsonb language plpgsql set search_path to '' as $$
declare
  v_event jsonb;
  v_link jsonb;
begin
  v_event := public.create_hulyai_event_with_details(
    p_profile_id, p_title, p_event_type, p_currency, p_details
  );
  v_link := public.set_hulyai_event_link(p_profile_id, (v_event->>'id')::uuid, p_link);
  return v_event || jsonb_build_object('event_link', v_link);
end;
$$;

revoke all on function public.create_hulyai_event_with_link(uuid,text,text,text,jsonb,jsonb)
  from public, anon, authenticated;
revoke all on function public.set_hulyai_event_link(uuid,uuid,jsonb)
  from public, anon, authenticated;
grant execute on function public.create_hulyai_event_with_link(uuid,text,text,text,jsonb,jsonb)
  to service_role;
grant execute on function public.set_hulyai_event_link(uuid,uuid,jsonb) to service_role;

notify pgrst, 'reload schema';
commit;
