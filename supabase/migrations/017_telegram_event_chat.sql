begin;

create table public.guest_invite_links (
  participant_id uuid primary key references public.event_participants(id) on delete cascade,
  code text not null unique default ('g' || replace(gen_random_uuid()::text, '-', '')),
  expires_at timestamptz not null default (now() + interval '30 days'),
  expected_username text check (expected_username ~ '^[a-z][a-z0-9_]{3,31}$')
);

create table public.event_telegram_chats (
  event_id uuid primary key references public.events(id) on delete cascade,
  chat_id bigint check (chat_id < 0),
  chat_title text,
  setup_code text unique,
  setup_by uuid references public.profiles(id) on delete set null,
  setup_expires_at timestamptz
);

alter table public.guest_invite_links enable row level security;
alter table public.event_telegram_chats enable row level security;
revoke all on public.guest_invite_links, public.event_telegram_chats from public, anon, authenticated, service_role;
grant select, insert, update, delete on public.guest_invite_links, public.event_telegram_chats to service_role;

create function public.issue_hulyai_guest_invite(
  p_profile_id uuid, p_event_id uuid, p_participant_id uuid,
  p_expected_username text default null, p_replace boolean default false
)
returns jsonb language plpgsql set search_path to '' as $$
declare
  v_invite public.guest_invite_links%rowtype;
begin
  perform 1 from public.events where id = p_event_id and invitations_enabled for update;
  if not found then raise exception 'Invitation unavailable'; end if;

  if not exists (
    select 1 from public.event_participants
    where event_id = p_event_id and profile_id = p_profile_id and is_active
      and role in ('owner', 'coorganizer')
  ) then raise exception 'Forbidden'; end if;

  if not exists (
    select 1 from public.event_participants where id = p_participant_id and event_id = p_event_id
      and is_active and profile_id is null and telegram_id is null
  ) then raise exception 'Participant unavailable'; end if;

  select * into v_invite from public.guest_invite_links where participant_id = p_participant_id;
  if not found or p_replace or v_invite.expires_at <= now() then
    insert into public.guest_invite_links (participant_id, expected_username)
    values (p_participant_id, lower(p_expected_username))
    on conflict (participant_id) do update set
      code = excluded.code, expires_at = excluded.expires_at,
      expected_username = case when p_replace then excluded.expected_username
                               else guest_invite_links.expected_username end
    returning * into v_invite;
  end if;
  return jsonb_build_object('code', v_invite.code, 'username', v_invite.expected_username);
end;
$$;

create function public.add_hulyai_guest_with_invite(
  p_profile_id uuid, p_event_id uuid, p_display_name text, p_weight integer, p_expected_username text
)
returns jsonb language plpgsql set search_path to '' as $$
declare
  v_guest jsonb;
  v_code text;
begin
  v_guest := public.add_hulyai_guest(p_profile_id, p_event_id, p_display_name, p_weight);
  v_code := public.issue_hulyai_guest_invite(p_profile_id, p_event_id, (v_guest->>'id')::uuid, p_expected_username)->>'code';
  return v_guest || jsonb_build_object('guest_invite_code', v_code);
end;
$$;

create function public.use_hulyai_guest_invite(p_profile_id uuid, p_invite_code text, p_status text)
returns jsonb language plpgsql set search_path to '' as $$
declare
  v_event public.events%rowtype;
  v_guest public.event_participants%rowtype;
  v_event_id uuid;
  v_telegram_id bigint;
  v_username text;
  v_status text;
begin
  select p.event_id into v_event_id
  from public.guest_invite_links i join public.event_participants p on p.id = i.participant_id
  where i.code = p_invite_code;

  select * into v_event from public.events
  where id = v_event_id and invitations_enabled for update;
  if not found then raise exception 'Invitation unavailable'; end if;

  select telegram_id, lower(username) into v_telegram_id, v_username
  from public.profiles where id = p_profile_id;
  if v_telegram_id is null then raise exception 'Invitation unavailable'; end if;

  select p.* into v_guest
  from public.guest_invite_links i join public.event_participants p on p.id = i.participant_id
  where i.code = p_invite_code and p.event_id = v_event.id and p.is_active
    and ((p.profile_id is null and p.telegram_id is null and i.expires_at > now()
          and (i.expected_username is null or i.expected_username = v_username))
         or p.profile_id = p_profile_id)
  for update of p, i;
  if not found then raise exception 'Invitation unavailable'; end if;

  if p_status is null then
    select status into v_status from public.event_invitations
    where event_id = v_event.id and profile_id = p_profile_id;
    return jsonb_build_object(
      'title', v_event.title, 'event_type', v_event.event_type, 'date_time', v_event.date_time,
      'location', v_event.location, 'dress_code', v_event.dress_code, 'theme', v_event.theme,
      'invitation_message', v_event.invitation_message, 'guest_name', v_guest.display_name,
      'status', case when v_guest.profile_id = p_profile_id then 'accepted'
                     else coalesce(nullif(v_status, 'accepted'), 'pending') end
    );
  end if;

  if p_status not in ('accepted', 'declined', 'maybe') then raise exception 'Invalid RSVP status'; end if;

  if exists (
    select 1 from public.event_participants p
    where p.event_id = v_event.id and (p.profile_id = p_profile_id or p.telegram_id = v_telegram_id)
      and (p.id <> v_guest.id or p_status <> 'accepted')
  ) then raise exception 'Already an event participant'; end if;

  if p_status = 'accepted' and v_guest.profile_id is null then
    update public.event_participants set profile_id = p_profile_id, telegram_id = v_telegram_id
    where id = v_guest.id
    returning * into v_guest;
  end if;

  insert into public.event_invitations (event_id, profile_id, status, responded_at)
  values (v_event.id, p_profile_id, p_status, now())
  on conflict (event_id, profile_id) do update set
    status = excluded.status, responded_at = now(), updated_at = now();

  if p_status = 'accepted' then
    return jsonb_build_object('status', p_status, 'event', jsonb_build_object('id', v_event.id));
  end if;
  return jsonb_build_object('status', p_status);
end;
$$;

create function public.manage_hulyai_telegram_chat(p_profile_id uuid, p_event_id uuid, p_action text)
returns jsonb language plpgsql set search_path to '' as $$
declare
  v_chat public.event_telegram_chats%rowtype;
begin
  perform 1 from public.events where id = p_event_id and owner_profile_id = p_profile_id for update;
  if not found then raise exception 'Forbidden'; end if;

  if p_action = 'prepare' then
    insert into public.event_telegram_chats (event_id, setup_code, setup_by, setup_expires_at)
    values (p_event_id, 'c' || replace(gen_random_uuid()::text, '-', ''), p_profile_id, now() + interval '15 minutes')
    on conflict (event_id) do update set
      setup_code = excluded.setup_code, setup_by = excluded.setup_by, setup_expires_at = excluded.setup_expires_at
    returning * into v_chat;
  elsif p_action = 'disconnect' then
    delete from public.event_telegram_chats where event_id = p_event_id;
  elsif p_action = 'status' then
    select * into v_chat from public.event_telegram_chats where event_id = p_event_id;
  else
    raise exception 'Invalid action';
  end if;

  return jsonb_build_object(
    'connected', v_chat.chat_id is not null,
    'title', v_chat.chat_title,
    'setup_code', case when p_action = 'prepare' then v_chat.setup_code end
  );
end;
$$;

create function public.connect_hulyai_telegram_chat(
  p_code text, p_telegram_id bigint, p_chat_id bigint, p_chat_title text
)
returns boolean language plpgsql set search_path to '' as $$
declare
  v_event_id uuid;
begin
  select event_id into v_event_id from public.event_telegram_chats where setup_code = p_code;
  if not found or p_chat_id >= 0 then return false; end if;
  perform 1 from public.events where id = v_event_id for update;
  if not found then return false; end if;

  update public.event_telegram_chats c set chat_id = p_chat_id, chat_title = left(p_chat_title, 160),
    setup_code = null, setup_by = null, setup_expires_at = null
  where c.event_id = v_event_id and c.setup_code = p_code and c.setup_expires_at > now()
    and exists (
      select 1 from public.events e join public.profiles p on p.id = e.owner_profile_id
      where e.id = v_event_id and p.id = c.setup_by and p.telegram_id = p_telegram_id
    );
  return found;
end;
$$;

create function public.hulyai_planning_with_ping(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb)
returns jsonb language plpgsql set search_path to '' as $$
declare
  v_previous uuid;
  v_assignee uuid;
  v_data jsonb;
  v_ping jsonb;
begin
  -- Same lock as the planning RPC, so a repeated update cannot send another assignment ping.
  perform 1 from public.events where id = p_event_id for update;
  if not found then raise exception 'Event unavailable'; end if;
  if not exists (
    select 1 from public.event_participants
    where event_id = p_event_id and profile_id = p_profile_id and is_active
  ) then raise exception 'Forbidden'; end if;
  if p_action = 'update_dish' then
    select responsible_participant_id into v_previous from public.dishes
    where event_id = p_event_id and id = (p_payload->>'id')::uuid;
  elsif p_action = 'update_shopping_item' then
    select responsible_participant_id into v_previous from public.shopping_items
    where event_id = p_event_id and id = (p_payload->>'id')::uuid;
  end if;

  v_data := public.manage_hulyai_planning(p_profile_id, p_event_id, p_action, p_payload);
  v_assignee := (v_data->>'responsible_participant_id')::uuid;

  if v_assignee is not null and v_assignee is distinct from v_previous then
    select jsonb_build_object('chat_id', c.chat_id, 'telegram_id', p.telegram_id, 'display_name', p.display_name)
    into v_ping
    from public.event_telegram_chats c join public.event_participants p on p.event_id = c.event_id
    where c.event_id = p_event_id and c.chat_id is not null and p.id = v_assignee
      and p.is_active and p.telegram_id is not null and p.profile_id is distinct from p_profile_id;
  end if;

  return jsonb_build_object('data', v_data, 'ping', v_ping);
exception when invalid_text_representation then
  raise exception 'Invalid payload value';
end;
$$;

revoke all on function public.issue_hulyai_guest_invite(uuid,uuid,uuid,text,boolean),
  public.add_hulyai_guest_with_invite(uuid,uuid,text,integer,text),
  public.use_hulyai_guest_invite(uuid,text,text),
  public.manage_hulyai_telegram_chat(uuid,uuid,text),
  public.connect_hulyai_telegram_chat(text,bigint,bigint,text),
  public.hulyai_planning_with_ping(uuid,uuid,text,jsonb) from public, anon, authenticated;
grant execute on function public.issue_hulyai_guest_invite(uuid,uuid,uuid,text,boolean),
  public.add_hulyai_guest_with_invite(uuid,uuid,text,integer,text),
  public.use_hulyai_guest_invite(uuid,text,text),
  public.manage_hulyai_telegram_chat(uuid,uuid,text),
  public.connect_hulyai_telegram_chat(text,bigint,bigint,text),
  public.hulyai_planning_with_ping(uuid,uuid,text,jsonb) to service_role;

notify pgrst, 'reload schema';
commit;
