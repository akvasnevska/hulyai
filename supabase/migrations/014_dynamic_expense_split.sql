BEGIN;
ALTER TABLE public.expenses DROP CONSTRAINT expenses_split_mode_check;
ALTER TABLE public.expenses ADD CONSTRAINT expenses_split_mode_check CHECK (split_mode IN ('all','equal','manual'));
CREATE FUNCTION public.hulyai_expand_all_splits(p_event_id uuid,p_participant_id uuid,p_actor uuid) RETURNS void LANGUAGE plpgsql SET search_path TO '' AS $fn$
DECLARE e public.expenses%rowtype; b jsonb; n bigint; cents bigint;
BEGIN
 PERFORM 1 FROM public.events WHERE id=p_event_id FOR UPDATE;
 IF NOT EXISTS (SELECT 1 FROM public.event_participants WHERE id=p_participant_id AND event_id=p_event_id AND is_active) THEN RAISE EXCEPTION 'Invalid participant'; END IF;
 FOR e IN SELECT ex.* FROM public.expenses ex WHERE ex.event_id=p_event_id AND ex.split_mode='all' AND ex.voided_at IS NULL AND NOT EXISTS (SELECT 1 FROM public.expense_splits s WHERE s.expense_id=ex.id AND s.participant_id=p_participant_id) LOOP
 b:=public.hulyai_expense_snapshot(e.id);
 INSERT INTO public.expense_splits(expense_id,participant_id,share_cents) VALUES(e.id,p_participant_id,0);
 SELECT count(*) INTO n FROM public.expense_splits WHERE expense_id=e.id;
 IF n>500 THEN RAISE EXCEPTION 'Invalid participants'; END IF;
 cents:=(e.amount*100)::bigint;
 UPDATE public.expense_splits s SET share_cents=cents/n+CASE WHEN ranked.rn<=cents%n THEN 1 ELSE 0 END FROM (SELECT participant_id,row_number() OVER(ORDER BY participant_id) rn FROM public.expense_splits WHERE expense_id=e.id) ranked WHERE s.expense_id=e.id AND s.participant_id=ranked.participant_id;
 UPDATE public.expenses SET revision=revision+1 WHERE id=e.id;
 INSERT INTO public.finance_history(event_id,record_id,actor_profile_id,action,before_data,after_data) VALUES(p_event_id,e.id,p_actor,'expand_all',b,public.hulyai_expense_snapshot(e.id));
 END LOOP;
END $fn$;
REVOKE ALL ON FUNCTION public.hulyai_expand_all_splits(uuid,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.hulyai_expand_all_splits(uuid,uuid,uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.manage_hulyai_finance(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
 actor public.event_participants%rowtype; old_exp public.expenses%rowtype; old_transfer public.settlements%rowtype; req public.finance_requests%rowtype;
 rid uuid; v_request_id uuid; payer uuid; recipient uuid; ids uuid[]; items uuid[]; n integer; cents bigint; mode text; v_title text; note text; day date; before_data jsonb; after_data jsonb; v_result jsonb; entry jsonb; total bigint; part uuid; share bigint; idx integer; admin boolean;
begin
 perform 1 from public.events where id=p_event_id for update;
 if not found then raise exception 'Event unavailable'; end if;
 select * into actor from public.event_participants where event_id=p_event_id and profile_id=p_profile_id and is_active;
 if not found then raise exception 'Forbidden'; end if;
 admin:=actor.role in ('owner','coorganizer');
 if jsonb_typeof(p_payload) is distinct from 'object' then raise exception 'Invalid payload'; end if;
 if p_action='get_finance' then
 return jsonb_build_object('expenses',coalesce((select jsonb_agg(public.hulyai_expense_snapshot(e.id) order by e.created_at desc) from public.expenses e where e.event_id=p_event_id),'[]'::jsonb), 'settlements',coalesce((select jsonb_agg(to_jsonb(s) order by s.created_at desc) from public.settlements s where s.event_id=p_event_id),'[]'::jsonb), 'total_cents',coalesce((select sum((amount*100)::bigint) from public.expenses where event_id=p_event_id and voided_at is null),0), 'balances',coalesce((select jsonb_agg(jsonb_build_object('participant_id',p.id,'display_name',p.display_name,'is_active',p.is_active,'paid_cents',b.paid,'share_cents',b.owed,'sent_cents',b.sent,'received_cents',b.received,'balance_cents',b.paid-b.owed+b.sent-b.received) order by p.id) from public.event_participants p cross join lateral (select coalesce((select sum((e.amount*100)::bigint) from public.expenses e where e.event_id=p_event_id and e.voided_at is null and e.paid_by_participant_id=p.id),0) paid,coalesce((select sum(s.share_cents) from public.expense_splits s join public.expenses e on e.id=s.expense_id where e.event_id=p_event_id and e.voided_at is null and s.participant_id=p.id),0) owed,coalesce((select sum(t.amount_cents) from public.settlements t where t.event_id=p_event_id and t.voided_at is null and t.from_participant_id=p.id),0) sent,coalesce((select sum(t.amount_cents) from public.settlements t where t.event_id=p_event_id and t.voided_at is null and t.to_participant_id=p.id),0) received) b where p.event_id=p_event_id),'[]'::jsonb));
 end if;
 if p_action='get_finance_history' then
 return coalesce((select jsonb_agg(to_jsonb(h) order by h.id desc) from public.finance_history h where h.event_id=p_event_id and h.record_id=(p_payload->>'id')::uuid),'[]'::jsonb);
 end if;
 if p_action not in ('add_expense','update_expense','void_expense','add_settlement','void_settlement') then raise exception 'Unknown finance action'; end if;
 v_request_id:=(p_payload->>'request_id')::uuid;
 if v_request_id is null then raise exception 'Invalid request ID'; end if;
 select * into req from public.finance_requests r where r.event_id=p_event_id and r.profile_id=p_profile_id and r.request_id=v_request_id;
 if found then
 if req.action<>p_action or req.payload<>p_payload then raise exception 'Request ID already used'; end if;
 return req.result; end if;
 if p_action in ('update_expense','void_expense') then
 rid:=(p_payload->>'id')::uuid;
 select * into old_exp from public.expenses where id=rid and event_id=p_event_id and voided_at is null;
 if not found then raise exception 'Record unavailable'; end if;
 if not admin and old_exp.author_profile_id is distinct from p_profile_id and old_exp.paid_by_participant_id<>actor.id then raise exception 'Forbidden'; end if;
 if (p_payload->>'revision')::integer is distinct from old_exp.revision then raise exception 'Record changed'; end if;
 before_data:=public.hulyai_expense_snapshot(rid);
 end if;
 if p_action in ('add_expense','update_expense') then
 v_title:=btrim(p_payload->>'title'); note:=p_payload->>'comment'; day:=coalesce((p_payload->>'expense_date')::date,current_date); mode:=coalesce(p_payload->>'split_mode','equal');
 if v_title is null or length(v_title) not between 1 and 150 or length(note)>1000 or mode not in ('all','equal','manual') then raise exception 'Invalid expense'; end if;
 if jsonb_typeof(p_payload->'amount_cents') is distinct from 'number' or (p_payload->>'amount_cents') !~ '^[0-9]+$' then raise exception 'Invalid amount'; end if;
 cents:=(p_payload->>'amount_cents')::bigint;
 if cents not between 1 and 1000000000 then raise exception 'Invalid amount'; end if;
 payer:=(p_payload->>'paid_by_participant_id')::uuid;
 if not exists(select 1 from public.event_participants where id=payer and event_id=p_event_id and (is_active or p_action='update_expense')) then raise exception 'Participant unavailable'; end if;
 if mode='all' then
 select array_agg(p.id order by p.id) into ids from public.event_participants p where p.event_id=p_event_id and (p.is_active or (p_action='update_expense' and old_exp.split_mode='all' and exists(select 1 from public.expense_splits s where s.expense_id=rid and s.participant_id=p.id)));
 elsif p_payload ? 'participant_ids' then
 if jsonb_typeof(p_payload->'participant_ids') is distinct from 'array' then raise exception 'Invalid participants'; end if;
 select array_agg(v::uuid order by v::uuid) into ids from jsonb_array_elements_text(p_payload->'participant_ids') v;
 elsif p_action='add_expense' then select array_agg(id order by id) into ids from public.event_participants where event_id=p_event_id and is_active;
 else raise exception 'Invalid participants'; end if;
 n:=coalesce(cardinality(ids),0);
 if n not between 1 and 500 or (select count(*) from public.event_participants where id=any(ids) and event_id=p_event_id and (is_active or p_action='update_expense'))<>n then raise exception 'Invalid participants'; end if;
 if jsonb_typeof(coalesce(p_payload->'item_ids','[]'::jsonb)) is distinct from 'array' then raise exception 'Invalid items'; end if;
 select coalesce(array_agg(v::uuid),array[]::uuid[]) into items from jsonb_array_elements_text(coalesce(p_payload->'item_ids','[]'::jsonb)) v;
 if cardinality(items)>500 or (select count(*) from public.shopping_items s where s.id=any(items) and s.event_id=p_event_id and (not s.is_bought or exists(select 1 from public.expense_items i where i.shopping_item_id=s.id and i.expense_id=rid)))<>cardinality(items) then raise exception 'Invalid or purchased items'; end if;
 if mode='manual' then
 if jsonb_typeof(p_payload->'shares') is distinct from 'object' or (select count(*) from jsonb_object_keys(p_payload->'shares'))<>n then raise exception 'Invalid shares'; end if;
 total:=0;
 foreach part in array ids loop
 entry:=p_payload->'shares'->(part::text);
 if jsonb_typeof(entry) is distinct from 'number' or entry::text !~ '^[0-9]+$' then raise exception 'Invalid shares'; end if;
 share:=entry::text::bigint; if share>cents then raise exception 'Invalid shares'; end if; total:=total+share;
 end loop;
 if total<>cents then raise exception 'Shares do not match amount'; end if;
 end if;
 if p_action='add_expense' then
 insert into public.expenses(event_id,title,amount,paid_by_participant_id,author_profile_id,expense_date,comment,split_mode) values(p_event_id,v_title,cents::numeric/100,payer,p_profile_id,day,note,mode) returning id into rid;
 else
 update public.expenses e set title=v_title,amount=cents::numeric/100,paid_by_participant_id=payer,expense_date=day,comment=note,split_mode=mode,revision=e.revision+1 where e.id=rid;
 update public.shopping_items set is_bought=false where id in(select shopping_item_id from public.expense_items where expense_id=rid);
 delete from public.expense_items where expense_id=rid;
 delete from public.expense_splits where expense_id=rid;
 end if;
 idx:=0;
 foreach part in array ids loop
 share:=case when mode in ('equal','all') then cents/n+case when idx<cents%n then 1 else 0 end else (p_payload->'shares'->>part::text)::bigint end;
 insert into public.expense_splits(expense_id,participant_id,share_cents) values(rid,part,share); idx:=idx+1;
 end loop;
 insert into public.expense_items(expense_id,shopping_item_id) select rid,unnest(items);
 update public.shopping_items set is_bought=true where id=any(items);
 after_data:=public.hulyai_expense_snapshot(rid);
 elsif p_action='void_expense' then
 update public.shopping_items set is_bought=false where id in(select shopping_item_id from public.expense_items where expense_id=rid);
 delete from public.expense_items where expense_id=rid;
 update public.expenses set voided_at=now(),revision=revision+1 where id=rid;
 after_data:=public.hulyai_expense_snapshot(rid);
 elsif p_action='add_settlement' then
 payer:=(p_payload->>'from_participant_id')::uuid; recipient:=(p_payload->>'to_participant_id')::uuid;
 if jsonb_typeof(p_payload->'amount_cents') is distinct from 'number' or (p_payload->>'amount_cents') !~ '^[0-9]+$' then raise exception 'Invalid amount'; end if;
 cents:=(p_payload->>'amount_cents')::bigint;
 if cents not between 1 and 1000000000 then raise exception 'Invalid amount'; end if;
 if payer is null or recipient is null or payer=recipient or (select count(*) from public.event_participants where event_id=p_event_id and id in(payer,recipient))<>2 then raise exception 'Participant unavailable'; end if;
 insert into public.settlements(event_id,author_profile_id,from_participant_id,to_participant_id,amount_cents) values(p_event_id,p_profile_id,payer,recipient,cents) returning id,to_jsonb(settlements) into rid,after_data;
 else
 rid:=(p_payload->>'id')::uuid;
 select * into old_transfer from public.settlements where id=rid and event_id=p_event_id and voided_at is null;
 if not found then raise exception 'Record unavailable'; end if;
 if not admin and old_transfer.author_profile_id<>p_profile_id and old_transfer.from_participant_id<>actor.id then raise exception 'Forbidden'; end if;
 before_data:=to_jsonb(old_transfer);
 update public.settlements s set voided_at=now() where id=rid returning to_jsonb(s) into after_data;
 end if;
 insert into public.finance_history(event_id,record_id,actor_profile_id,action,before_data,after_data) values(p_event_id,rid,p_profile_id,p_action,before_data,after_data);
 v_result:=after_data;
 insert into public.finance_requests(event_id,profile_id,request_id,action,payload,result) values(p_event_id,p_profile_id,v_request_id,p_action,p_payload,v_result);
 return v_result;
exception when invalid_text_representation or numeric_value_out_of_range or invalid_datetime_format or datetime_field_overflow then raise exception 'Invalid payload value';
end $function$;

CREATE OR REPLACE FUNCTION public.add_hulyai_guest(p_profile_id uuid, p_event_id uuid, p_display_name text, p_weight integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_participant public.event_participants%rowtype;
begin
    perform 1
    from public.events
    where id = p_event_id
    for update;

    if not found then
        raise exception 'Event unavailable';
    end if;

    if not exists (
        select 1
        from public.event_participants
        where event_id = p_event_id
          and profile_id = p_profile_id
          and is_active = true
          and role in ('owner', 'coorganizer')
    ) then
        raise exception 'Forbidden';
    end if;

    if p_display_name is null
       or char_length(trim(p_display_name)) not between 1 and 80 then
        raise exception 'Invalid display name';
    end if;

    if p_weight is null
       or p_weight not between 1 and 20 then
        raise exception 'Invalid participant weight';
    end if;

    insert into public.event_participants (
        event_id,
        display_name,
        weight,
        color_id,
        role,
        is_active
    )
    values (
        p_event_id,
        trim(p_display_name),
        p_weight,
        'mint',
        'member',
        true
    )
    returning * into v_participant;

    perform public.hulyai_expand_all_splits(p_event_id,v_participant.id,p_profile_id);
    return to_jsonb(v_participant);
end;
$function$;

CREATE OR REPLACE FUNCTION public.join_hulyai_event(p_profile_id uuid, p_invite_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_profile public.profiles%rowtype;
    v_event public.events%rowtype;
    v_participant public.event_participants%rowtype;
begin
    select *
    into v_event
    from public.events
    where invite_code = p_invite_code
      and invitations_enabled = true
    for update;

    if not found then
        raise exception 'Invitation unavailable';
    end if;

    if not exists (
        select 1
        from public.event_invitations
        where event_id = v_event.id
          and profile_id = p_profile_id
          and status = 'accepted'
    ) then
        raise exception 'Invitation must be accepted first';
    end if;

    select *
    into v_profile
    from public.profiles
    where id = p_profile_id;

    if not found then
        raise exception 'Profile not found';
    end if;

    insert into public.event_participants (
        event_id,
        profile_id,
        telegram_id,
        display_name,
        weight,
        color_id,
        role
    )
    values (
        v_event.id,
        v_profile.id,
        v_profile.telegram_id,
        v_profile.first_name,
        1,
        'mint',
        'member'
    )
    on conflict (event_id, profile_id)
        where profile_id is not null
    do nothing;
    if found then
      select * into v_participant from public.event_participants where event_id=v_event.id and profile_id=p_profile_id;
      perform public.hulyai_expand_all_splits(v_event.id,v_participant.id,p_profile_id);
    end if;

    select *
    into v_participant
    from public.event_participants
    where event_id = v_event.id
      and profile_id = v_profile.id;

    return jsonb_build_object(
        'event', to_jsonb(v_event),
        'participant', to_jsonb(v_participant)
    );
end;
$function$;
COMMIT;
