-- Run only against an isolated database with migrations 014–016 applied.
begin;
set local role service_role;

do $$
declare
  owner_id uuid;
  coorganizer_id uuid;
  member_id uuid;
  outsider_id uuid;
  other_participant_id uuid;
  test_event_id uuid;
  other_event_id uuid;
  test_dish_id uuid;
  ingredient_id uuid;
  event jsonb;
  link jsonb;
  planning jsonb;
  expected_link constant jsonb :=
    '{"url":"https://example.com/menu","label":"Меню","preview_enabled":true,"preview_title":"Меню закладу"}';
  disabled_link constant jsonb :=
    '{"url":"https://example.org/menu","label":"Нове меню","preview_enabled":false}';
begin
  insert into public.profiles (first_name) values ('TEST owner') returning id into owner_id;
  insert into public.profiles (first_name) values ('TEST coorganizer') returning id into coorganizer_id;
  insert into public.profiles (first_name) values ('TEST member') returning id into member_id;
  insert into public.profiles (first_name) values ('TEST outsider') returning id into outsider_id;

  event := public.create_hulyai_event_with_link(
    owner_id, 'TEST link', 'new_year', 'PLN',
    '{"gift_concept":"dobbelspel","dress_code":"Кежуал"}', expected_link
  );
  test_event_id := (event->>'id')::uuid;
  assert event->>'gift_concept' = 'dobbelspel';
  assert event->>'dress_code' = 'Кежуал';
  assert event->'event_link' @> expected_link;
  assert exists (
    select 1 from public.event_participants as ep
    where ep.event_id = test_event_id and ep.profile_id = owner_id and ep.role = 'owner' and ep.is_active
  );

  event := public.create_hulyai_event_with_details(owner_id, 'TEST no link', 'birthday', 'UAH', '{}');
  other_event_id := (event->>'id')::uuid;
  assert not exists (select 1 from public.event_links el where el.event_id = other_event_id);
  event := public.create_hulyai_event(owner_id, 'TEST legacy', 'birthday', 'PLN');
  assert event->>'title' = 'TEST legacy';

  begin
    perform public.create_hulyai_event_with_link(
      owner_id, 'TEST rollback', 'new_year', 'PLN', '{}',
      '{"url":"http://example.org/","preview_enabled":false}'
    );
    raise exception 'Expected link insert to fail';
  exception when check_violation then
    assert not exists (select 1 from public.events where title = 'TEST rollback');
  end;

  insert into public.event_participants (event_id, profile_id, display_name, role)
    values (test_event_id, coorganizer_id, 'TEST coorganizer', 'coorganizer'),
           (test_event_id, member_id, 'TEST member', 'member');

  link := public.set_hulyai_event_link(coorganizer_id, test_event_id, disabled_link);
  assert link @> disabled_link and link->>'preview_title' is null;
  assert (select count(*) from public.event_links el where el.event_id = test_event_id) = 1;

  begin
    perform public.set_hulyai_event_link(member_id, test_event_id, null);
    raise exception 'Expected active member write to fail';
  exception when insufficient_privilege then null;
  end;

  begin
    perform public.set_hulyai_event_link(outsider_id, test_event_id, disabled_link);
    raise exception 'Expected outsider write to fail';
  exception when insufficient_privilege then null;
  end;

  update public.event_participants ep set is_active = false where ep.profile_id = member_id;
  begin
    perform public.set_hulyai_event_link(member_id, test_event_id, disabled_link);
    raise exception 'Expected inactive membership write to fail';
  exception when insufficient_privilege then null;
  end;

  perform public.set_hulyai_event_link(owner_id, test_event_id, null);
  perform public.set_hulyai_event_link(owner_id, test_event_id, null);
  assert not exists (select 1 from public.event_links el where el.event_id = test_event_id);

  assert not has_table_privilege('authenticated', 'public.event_links', 'select');
  assert not has_table_privilege('anon', 'public.event_links', 'insert');
  assert not has_function_privilege('authenticated',
    'public.set_hulyai_event_link(uuid,uuid,jsonb)', 'execute');
  assert not has_function_privilege('anon',
    'public.create_hulyai_event_with_link(uuid,text,text,text,jsonb,jsonb)', 'execute');
  assert has_function_privilege('service_role',
    'public.set_hulyai_event_link(uuid,uuid,jsonb)', 'execute');
  assert (select relrowsecurity from pg_class where oid = 'public.event_links'::regclass);

  -- UI-006 regression against the planning RPC.
  select id into other_participant_id from public.event_participants ep where ep.event_id = other_event_id;
  planning := public.manage_hulyai_planning(owner_id, test_event_id, 'add_dish',
    '{"name":"TEST dish","responsible_participant_id":null}');
  test_dish_id := (planning->>'id')::uuid;
  assert planning->>'responsible_participant_id' is null;
  planning := public.manage_hulyai_planning(owner_id, test_event_id, 'add_shopping_item',
    jsonb_build_object('name', 'TEST ingredient', 'dish_id', test_dish_id, 'quantity', 2, 'unit', 'pcs'));
  ingredient_id := (planning->>'id')::uuid;
  assert planning->>'responsible_participant_id' is null;
  assert planning->>'dish_id' = test_dish_id::text;
  begin
    perform public.manage_hulyai_planning(owner_id, test_event_id, 'update_dish',
      jsonb_build_object('id', test_dish_id, 'responsible_participant_id', other_participant_id));
    raise exception 'Expected cross-event assignment to fail';
  exception when raise_exception then
    if sqlerrm <> 'Participant unavailable' then raise; end if;
  end;
  select id into other_participant_id from public.event_participants ep
    where ep.event_id = test_event_id and ep.profile_id = owner_id;
  planning := public.manage_hulyai_planning(owner_id, test_event_id, 'update_dish',
    jsonb_build_object('id', test_dish_id, 'responsible_participant_id', other_participant_id));
  assert planning->>'responsible_participant_id' = other_participant_id::text;
  planning := public.manage_hulyai_planning(owner_id, test_event_id, 'update_dish',
    jsonb_build_object('id', test_dish_id, 'responsible_participant_id', null));
  assert planning->>'responsible_participant_id' is null;
  assert exists (select 1 from public.shopping_items si where si.id = ingredient_id and si.dish_id = test_dish_id);

  perform public.set_hulyai_event_link(owner_id, test_event_id, expected_link);
  delete from public.events e where e.id = test_event_id;
  assert not exists (select 1 from public.event_links el where el.event_id = test_event_id);
end;
$$;

rollback;
