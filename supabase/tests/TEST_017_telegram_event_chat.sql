-- Run only against an isolated database with migrations 014–017 applied.
begin;
set local role service_role;

do $$
declare
  owner_id uuid;
  guest_id uuid;
  outsider_id uuid;
  test_event_id uuid;
  test_participant_id uuid;
  dish_id uuid;
  code text;
  setup text;
  payload jsonb;
begin
  insert into public.profiles (first_name, telegram_id, username)
    values ('TEST owner', 901, 'testowner') returning id into owner_id;
  insert into public.profiles (first_name, telegram_id, username)
    values ('TEST guest', 902, 'testguest') returning id into guest_id;
  insert into public.profiles (first_name, telegram_id, username)
    values ('TEST outsider', 903, 'testoutsider') returning id into outsider_id;

  test_event_id := (public.create_hulyai_event(owner_id, 'TEST chat')->>'id')::uuid;
  payload := public.add_hulyai_guest_with_invite(owner_id, test_event_id, 'TEST manual', 1, 'TestGuest');
  test_participant_id := (payload->>'id')::uuid;
  code := payload->>'guest_invite_code';
  assert code ~ '^g[a-f0-9]{32}$';
  assert public.issue_hulyai_guest_invite(owner_id, test_event_id, test_participant_id)
    @> jsonb_build_object('code', code, 'username', 'testguest');
  payload := public.issue_hulyai_guest_invite(owner_id, test_event_id, test_participant_id, 'TestGuest', true);
  assert payload->>'code' <> code;
  begin
    perform public.use_hulyai_guest_invite(guest_id, code, null);
    raise exception 'Unexpected acceptance of replaced link';
  exception when raise_exception then
    if sqlerrm <> 'Invitation unavailable' then raise; end if;
  end;
  code := payload->>'code';

  begin
    perform public.use_hulyai_guest_invite(outsider_id, code, 'accepted');
    raise exception 'Unexpected acceptance';
  exception when raise_exception then
    if sqlerrm <> 'Invitation unavailable' then raise; end if;
  end;

  payload := public.use_hulyai_guest_invite(guest_id, code, null);
  assert payload @> '{"guest_name":"TEST manual","status":"pending"}';
  payload := public.use_hulyai_guest_invite(guest_id, code, 'maybe');
  assert payload->>'status' = 'maybe';

  payload := public.hulyai_planning_with_ping(owner_id, test_event_id, 'add_dish',
    jsonb_build_object('name', 'TEST tiramisu', 'responsible_participant_id', test_participant_id));
  assert payload->>'ping' is null;
  dish_id := (payload->'data'->>'id')::uuid;

  perform public.use_hulyai_guest_invite(guest_id, code, 'accepted');
  perform public.use_hulyai_guest_invite(guest_id, code, 'accepted');
  assert exists (
    select 1 from public.event_participants
    where id = test_participant_id and profile_id = guest_id and telegram_id = 902
  );
  assert exists (
    select 1 from public.dishes where id = dish_id and responsible_participant_id = test_participant_id
  );
  assert (select count(*) from public.event_participants where event_id = test_event_id) = 2;

  begin
    perform public.manage_hulyai_telegram_chat(guest_id, test_event_id, 'prepare');
    raise exception 'Unexpected group setup';
  exception when raise_exception then
    if sqlerrm <> 'Forbidden' then raise; end if;
  end;

  setup := public.manage_hulyai_telegram_chat(owner_id, test_event_id, 'prepare')->>'setup_code';
  assert not public.connect_hulyai_telegram_chat(setup, 903, -1234, 'TEST wrong chat');
  assert public.connect_hulyai_telegram_chat(setup, 901, -1234, 'TEST chat');
  assert not public.connect_hulyai_telegram_chat(setup, 901, -9876, 'TEST duplicate');
  assert public.manage_hulyai_telegram_chat(owner_id, test_event_id, 'status')
    @> '{"connected":true,"title":"TEST chat"}';

  payload := public.hulyai_planning_with_ping(owner_id, test_event_id, 'add_shopping_item',
    jsonb_build_object('name', 'TEST shopping', 'quantity', 1, 'unit', 'pcs', 'responsible_participant_id', test_participant_id));
  assert payload->'ping' @> '{"chat_id":-1234,"telegram_id":902}';

  payload := public.hulyai_planning_with_ping(owner_id, test_event_id, 'update_dish',
    jsonb_build_object('id', dish_id, 'responsible_participant_id', test_participant_id));
  assert payload->>'ping' is null;

  payload := public.hulyai_planning_with_ping(guest_id, test_event_id, 'add_dish',
    jsonb_build_object('name', 'TEST self assignment', 'responsible_participant_id', test_participant_id));
  assert payload->>'ping' is null;

  setup := public.manage_hulyai_telegram_chat(owner_id, test_event_id, 'prepare')->>'setup_code';
  update public.event_telegram_chats set setup_expires_at = now() - interval '1 minute'
  where event_id = test_event_id;
  assert not public.connect_hulyai_telegram_chat(setup, 901, -9876, 'TEST expired');
  perform public.manage_hulyai_telegram_chat(owner_id, test_event_id, 'disconnect');
  assert public.manage_hulyai_telegram_chat(owner_id, test_event_id, 'status') @> '{"connected":false}';
  assert not has_table_privilege('authenticated', 'public.guest_invite_links', 'select');
  assert not has_table_privilege('anon', 'public.event_telegram_chats', 'select');
  assert not has_function_privilege('authenticated',
    'public.connect_hulyai_telegram_chat(text,bigint,bigint,text)', 'execute');
end;
$$;

rollback;
