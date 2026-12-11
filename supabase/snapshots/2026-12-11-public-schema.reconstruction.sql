-- GENERATED reconstruction candidate from public catalog, 2026-12-11.

-- NOT historical migration, NOT tested restore. Run only on empty isolated Supabase DB.

-- Requires existing Supabase roles and extensions; platform default ACLs not recreated.

BEGIN;

SET LOCAL search_path = public, pg_catalog, extensions;

SET LOCAL check_function_bodies = off;

CREATE TABLE public."event_invitations" (
  "id" uuid DEFAULT gen_random_uuid() NOT NULL,
  "event_id" uuid NOT NULL,
  "profile_id" uuid NOT NULL,
  "status" text DEFAULT 'pending'::text NOT NULL,
  "created_at" timestamp with time zone DEFAULT now() NOT NULL,
  "responded_at" timestamp with time zone,
  "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public."expense_items" (
  "expense_id" uuid NOT NULL,
  "shopping_item_id" uuid NOT NULL
);

CREATE TABLE public."settlements" (
  "id" uuid DEFAULT gen_random_uuid() NOT NULL,
  "event_id" uuid NOT NULL,
  "author_profile_id" uuid NOT NULL,
  "from_participant_id" uuid NOT NULL,
  "to_participant_id" uuid NOT NULL,
  "amount_cents" bigint NOT NULL,
  "created_at" timestamp with time zone DEFAULT now() NOT NULL,
  "voided_at" timestamp with time zone
);

CREATE TABLE public."finance_history" (
  "id" bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  "event_id" uuid NOT NULL,
  "record_id" uuid NOT NULL,
  "actor_profile_id" uuid NOT NULL,
  "action" text NOT NULL,
  "before_data" jsonb,
  "after_data" jsonb,
  "created_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public."finance_requests" (
  "event_id" uuid NOT NULL,
  "profile_id" uuid NOT NULL,
  "request_id" uuid NOT NULL,
  "action" text NOT NULL,
  "payload" jsonb NOT NULL,
  "result" jsonb NOT NULL
);

CREATE TABLE public."dishes" (
  "id" uuid DEFAULT gen_random_uuid() NOT NULL,
  "event_id" uuid NOT NULL,
  "name" text NOT NULL,
  "responsible_participant_id" uuid,
  "created_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE public."shopping_items" (
  "id" uuid DEFAULT gen_random_uuid() NOT NULL,
  "event_id" uuid NOT NULL,
  "dish_id" uuid,
  "responsible_participant_id" uuid,
  "name" text NOT NULL,
  "amount" text DEFAULT '1 шт'::text NOT NULL,
  "is_bought" boolean DEFAULT false NOT NULL,
  "created_at" timestamp with time zone DEFAULT now(),
  "quantity" numeric(14,3),
  "unit" text,
  "manual_group_id" uuid,
  "manual_group_name" text
);

CREATE TABLE public."expense_splits" (
  "expense_id" uuid NOT NULL,
  "participant_id" uuid NOT NULL,
  "share_cents" bigint NOT NULL
);

CREATE TABLE public."app_sessions" (
  "id" uuid DEFAULT gen_random_uuid() NOT NULL,
  "profile_id" uuid NOT NULL,
  "token_hash" text NOT NULL,
  "created_at" timestamp with time zone DEFAULT now() NOT NULL,
  "expires_at" timestamp with time zone NOT NULL,
  "revoked_at" timestamp with time zone
);

CREATE TABLE public."profiles" (
  "id" uuid DEFAULT gen_random_uuid() NOT NULL,
  "telegram_id" bigint,
  "first_name" text NOT NULL,
  "username" text,
  "avatar_url" text,
  "created_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE public."events" (
  "id" uuid DEFAULT gen_random_uuid() NOT NULL,
  "invite_code" text NOT NULL,
  "event_type" text DEFAULT 'new_year'::text NOT NULL,
  "title" text NOT NULL,
  "currency" text DEFAULT 'PLN'::text NOT NULL,
  "date_time" text,
  "target_iso" timestamp with time zone,
  "location" text,
  "dress_code" text,
  "theme" text,
  "gift_concept" text DEFAULT 'dobbelspel'::text,
  "created_by" bigint,
  "created_at" timestamp with time zone DEFAULT now(),
  "owner_profile_id" uuid,
  "invitation_message" text,
  "invitation_template" text DEFAULT 'classic'::text NOT NULL,
  "invitations_enabled" boolean DEFAULT true NOT NULL
);

CREATE TABLE public."event_participants" (
  "id" uuid DEFAULT gen_random_uuid() NOT NULL,
  "event_id" uuid NOT NULL,
  "telegram_id" bigint,
  "display_name" text NOT NULL,
  "weight" integer DEFAULT 1 NOT NULL,
  "color_id" text DEFAULT 'mint'::text NOT NULL,
  "note" text,
  "created_at" timestamp with time zone DEFAULT now(),
  "role" text DEFAULT 'member'::text NOT NULL,
  "profile_id" uuid,
  "is_active" boolean DEFAULT true NOT NULL,
  "removed_at" timestamp with time zone,
  "removed_by_profile_id" uuid
);

CREATE TABLE public."expenses" (
  "id" uuid DEFAULT gen_random_uuid() NOT NULL,
  "event_id" uuid NOT NULL,
  "shopping_item_id" uuid,
  "title" text NOT NULL,
  "amount" numeric(10,2) NOT NULL,
  "paid_by_participant_id" uuid NOT NULL,
  "created_at" timestamp with time zone DEFAULT now(),
  "author_profile_id" uuid,
  "expense_date" date DEFAULT CURRENT_DATE NOT NULL,
  "comment" text,
  "split_mode" text DEFAULT 'equal'::text NOT NULL,
  "voided_at" timestamp with time zone,
  "revision" integer DEFAULT 1 NOT NULL
);

ALTER TABLE public."profiles" ADD CONSTRAINT "profiles_pkey" PRIMARY KEY (id);

ALTER TABLE public."profiles" ADD CONSTRAINT "profiles_telegram_id_key" UNIQUE (telegram_id);

ALTER TABLE public."events" ADD CONSTRAINT "events_pkey" PRIMARY KEY (id);

ALTER TABLE public."events" ADD CONSTRAINT "events_invite_code_key" UNIQUE (invite_code);

ALTER TABLE public."event_participants" ADD CONSTRAINT "event_participants_pkey" PRIMARY KEY (id);

ALTER TABLE public."dishes" ADD CONSTRAINT "dishes_pkey" PRIMARY KEY (id);

ALTER TABLE public."shopping_items" ADD CONSTRAINT "shopping_items_pkey" PRIMARY KEY (id);

ALTER TABLE public."expenses" ADD CONSTRAINT "expenses_pkey" PRIMARY KEY (id);

ALTER TABLE public."expenses" ADD CONSTRAINT "expenses_shopping_item_id_key" UNIQUE (shopping_item_id);

ALTER TABLE public."expense_splits" ADD CONSTRAINT "expense_splits_pkey" PRIMARY KEY (expense_id, participant_id);

ALTER TABLE public."event_participants" ADD CONSTRAINT "valid_participant_role" CHECK (role = ANY (ARRAY['owner'::text, 'coorganizer'::text, 'member'::text]));

ALTER TABLE public."app_sessions" ADD CONSTRAINT "app_sessions_pkey" PRIMARY KEY (id);

ALTER TABLE public."app_sessions" ADD CONSTRAINT "app_sessions_token_hash_key" UNIQUE (token_hash);

ALTER TABLE public."event_invitations" ADD CONSTRAINT "event_invitations_status_check" CHECK (status = ANY (ARRAY['pending'::text, 'accepted'::text, 'declined'::text, 'maybe'::text]));

ALTER TABLE public."event_invitations" ADD CONSTRAINT "event_invitations_pkey" PRIMARY KEY (id);

ALTER TABLE public."event_invitations" ADD CONSTRAINT "event_invitations_event_id_profile_id_key" UNIQUE (event_id, profile_id);

ALTER TABLE public."event_participants" ADD CONSTRAINT "active_owner_required" CHECK (role <> 'owner'::text OR is_active = true);

ALTER TABLE public."event_participants" ADD CONSTRAINT "inactive_participant_role" CHECK (is_active OR role = 'member'::text);

ALTER TABLE public."shopping_items" ADD CONSTRAINT "shopping_quantity_positive" CHECK (quantity IS NULL OR quantity > 0::numeric);

ALTER TABLE public."shopping_items" ADD CONSTRAINT "shopping_unit_valid" CHECK (unit IS NULL OR (unit = ANY (ARRAY['g'::text, 'kg'::text, 'ml'::text, 'l'::text, 'pcs'::text, 'pack'::text, 'tsp'::text, 'tbsp'::text, 'to_taste'::text, 'as_needed'::text])));

ALTER TABLE public."shopping_items" ADD CONSTRAINT "shopping_quantity_unit_valid" CHECK (unit IS NULL AND quantity IS NULL OR (unit = ANY (ARRAY['to_taste'::text, 'as_needed'::text])) AND quantity IS NULL OR (unit = ANY (ARRAY['g'::text, 'kg'::text, 'ml'::text, 'l'::text, 'pcs'::text, 'pack'::text, 'tsp'::text, 'tbsp'::text])) AND quantity IS NOT NULL);

ALTER TABLE public."shopping_items" ADD CONSTRAINT "shopping_manual_group_valid" CHECK (manual_group_id IS NULL AND manual_group_name IS NULL OR manual_group_id IS NOT NULL AND manual_group_name IS NOT NULL);

ALTER TABLE public."expenses" ADD CONSTRAINT "expenses_split_mode_check" CHECK (split_mode = ANY (ARRAY['equal'::text, 'manual'::text]));

ALTER TABLE public."expenses" ADD CONSTRAINT "expense_amount_valid" CHECK (amount > 0::numeric AND amount <= 10000000::numeric AND amount = round(amount, 2));

ALTER TABLE public."expense_splits" ADD CONSTRAINT "expense_splits_share_cents_check" CHECK (share_cents >= 0);

ALTER TABLE public."expense_items" ADD CONSTRAINT "expense_items_pkey" PRIMARY KEY (shopping_item_id);

ALTER TABLE public."settlements" ADD CONSTRAINT "settlements_amount_cents_check" CHECK (amount_cents >= 1 AND amount_cents <= 1000000000);

ALTER TABLE public."settlements" ADD CONSTRAINT "settlements_check" CHECK (from_participant_id <> to_participant_id);

ALTER TABLE public."settlements" ADD CONSTRAINT "settlements_pkey" PRIMARY KEY (id);

ALTER TABLE public."finance_history" ADD CONSTRAINT "finance_history_pkey" PRIMARY KEY (id);

ALTER TABLE public."finance_requests" ADD CONSTRAINT "finance_requests_pkey" PRIMARY KEY (event_id, profile_id, request_id);

ALTER TABLE public."events" ADD CONSTRAINT "events_created_by_fkey" FOREIGN KEY (created_by) REFERENCES profiles(telegram_id);

ALTER TABLE public."event_participants" ADD CONSTRAINT "event_participants_event_id_fkey" FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;

ALTER TABLE public."event_participants" ADD CONSTRAINT "event_participants_telegram_id_fkey" FOREIGN KEY (telegram_id) REFERENCES profiles(telegram_id) ON DELETE SET NULL;

ALTER TABLE public."dishes" ADD CONSTRAINT "dishes_event_id_fkey" FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;

ALTER TABLE public."dishes" ADD CONSTRAINT "dishes_responsible_participant_id_fkey" FOREIGN KEY (responsible_participant_id) REFERENCES event_participants(id) ON DELETE SET NULL;

ALTER TABLE public."shopping_items" ADD CONSTRAINT "shopping_items_event_id_fkey" FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;

ALTER TABLE public."shopping_items" ADD CONSTRAINT "shopping_items_dish_id_fkey" FOREIGN KEY (dish_id) REFERENCES dishes(id) ON DELETE CASCADE;

ALTER TABLE public."shopping_items" ADD CONSTRAINT "shopping_items_responsible_participant_id_fkey" FOREIGN KEY (responsible_participant_id) REFERENCES event_participants(id) ON DELETE SET NULL;

ALTER TABLE public."expenses" ADD CONSTRAINT "expenses_event_id_fkey" FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;

ALTER TABLE public."expenses" ADD CONSTRAINT "expenses_shopping_item_id_fkey" FOREIGN KEY (shopping_item_id) REFERENCES shopping_items(id) ON DELETE SET NULL;

ALTER TABLE public."expenses" ADD CONSTRAINT "expenses_paid_by_participant_id_fkey" FOREIGN KEY (paid_by_participant_id) REFERENCES event_participants(id) ON DELETE CASCADE;

ALTER TABLE public."expense_splits" ADD CONSTRAINT "expense_splits_expense_id_fkey" FOREIGN KEY (expense_id) REFERENCES expenses(id) ON DELETE CASCADE;

ALTER TABLE public."expense_splits" ADD CONSTRAINT "expense_splits_participant_id_fkey" FOREIGN KEY (participant_id) REFERENCES event_participants(id) ON DELETE CASCADE;

ALTER TABLE public."event_participants" ADD CONSTRAINT "event_participants_profile_id_fkey" FOREIGN KEY (profile_id) REFERENCES profiles(id) ON DELETE SET NULL;

ALTER TABLE public."events" ADD CONSTRAINT "events_owner_profile_id_fkey" FOREIGN KEY (owner_profile_id) REFERENCES profiles(id);

ALTER TABLE public."app_sessions" ADD CONSTRAINT "app_sessions_profile_id_fkey" FOREIGN KEY (profile_id) REFERENCES profiles(id) ON DELETE CASCADE;

ALTER TABLE public."event_invitations" ADD CONSTRAINT "event_invitations_event_id_fkey" FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;

ALTER TABLE public."event_invitations" ADD CONSTRAINT "event_invitations_profile_id_fkey" FOREIGN KEY (profile_id) REFERENCES profiles(id) ON DELETE CASCADE;

ALTER TABLE public."event_participants" ADD CONSTRAINT "event_participants_removed_by_profile_id_fkey" FOREIGN KEY (removed_by_profile_id) REFERENCES profiles(id) ON DELETE SET NULL;

ALTER TABLE public."expenses" ADD CONSTRAINT "expenses_author_profile_id_fkey" FOREIGN KEY (author_profile_id) REFERENCES profiles(id);

ALTER TABLE public."expense_items" ADD CONSTRAINT "expense_items_expense_id_fkey" FOREIGN KEY (expense_id) REFERENCES expenses(id) ON DELETE CASCADE;

ALTER TABLE public."expense_items" ADD CONSTRAINT "expense_items_shopping_item_id_fkey" FOREIGN KEY (shopping_item_id) REFERENCES shopping_items(id) ON DELETE CASCADE;

ALTER TABLE public."settlements" ADD CONSTRAINT "settlements_event_id_fkey" FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;

ALTER TABLE public."settlements" ADD CONSTRAINT "settlements_author_profile_id_fkey" FOREIGN KEY (author_profile_id) REFERENCES profiles(id);

ALTER TABLE public."settlements" ADD CONSTRAINT "settlements_from_participant_id_fkey" FOREIGN KEY (from_participant_id) REFERENCES event_participants(id) ON DELETE CASCADE;

ALTER TABLE public."settlements" ADD CONSTRAINT "settlements_to_participant_id_fkey" FOREIGN KEY (to_participant_id) REFERENCES event_participants(id) ON DELETE CASCADE;

ALTER TABLE public."finance_history" ADD CONSTRAINT "finance_history_event_id_fkey" FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;

ALTER TABLE public."finance_history" ADD CONSTRAINT "finance_history_actor_profile_id_fkey" FOREIGN KEY (actor_profile_id) REFERENCES profiles(id);

ALTER TABLE public."finance_requests" ADD CONSTRAINT "finance_requests_event_id_fkey" FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE;

ALTER TABLE public."finance_requests" ADD CONSTRAINT "finance_requests_profile_id_fkey" FOREIGN KEY (profile_id) REFERENCES profiles(id);

CREATE INDEX event_invitations_event_idx ON public.event_invitations USING btree (event_id);

CREATE INDEX event_invitations_profile_idx ON public.event_invitations USING btree (profile_id);

CREATE INDEX settlements_event_id_idx ON public.settlements USING btree (event_id);

CREATE INDEX finance_history_event_id_record_id_idx ON public.finance_history USING btree (event_id, record_id);

CREATE INDEX idx_dishes_event ON public.dishes USING btree (event_id);

CREATE INDEX dishes_event_idx ON public.dishes USING btree (event_id);

CREATE INDEX idx_shopping_event ON public.shopping_items USING btree (event_id);

CREATE INDEX shopping_items_event_idx ON public.shopping_items USING btree (event_id);

CREATE INDEX shopping_items_dish_idx ON public.shopping_items USING btree (dish_id);

CREATE INDEX shopping_items_responsible_idx ON public.shopping_items USING btree (event_id, responsible_participant_id);

CREATE INDEX shopping_items_group_idx ON public.shopping_items USING btree (event_id, manual_group_id);

CREATE INDEX app_sessions_profile_idx ON public.app_sessions USING btree (profile_id);

CREATE INDEX idx_participants_event ON public.event_participants USING btree (event_id);

CREATE INDEX idx_participants_tg ON public.event_participants USING btree (telegram_id);

CREATE UNIQUE INDEX unique_event_profile ON public.event_participants USING btree (event_id, profile_id) WHERE (profile_id IS NOT NULL);

CREATE UNIQUE INDEX unique_event_owner ON public.event_participants USING btree (event_id) WHERE (role = 'owner'::text);

CREATE INDEX event_participants_active_idx ON public.event_participants USING btree (event_id, is_active);

CREATE INDEX idx_expenses_event ON public.expenses USING btree (event_id);

CREATE INDEX expenses_event_id_idx ON public.expenses USING btree (event_id);

CREATE OR REPLACE FUNCTION public.hulyai_normalize_name(p_name text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE STRICT
 SET search_path TO ''
AS $function$
    select lower(
        trim(
            regexp_replace(
                p_name,
                '[[:space:]]+',
                ' ',
                'g'
            )
        )
    );
$function$;

CREATE OR REPLACE FUNCTION public.create_hulyai_event(p_profile_id uuid, p_title text, p_event_type text DEFAULT 'new_year'::text, p_currency text DEFAULT 'PLN'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_profile public.profiles%rowtype;
    v_event public.events%rowtype;
    v_invite_code text;
begin
    -- Validate input
    if p_title is null
       or char_length(trim(p_title)) not between 1 and 120 then
        raise exception 'Invalid event title';
    end if;

    if p_currency is null
       or p_currency not in ('PLN', 'UAH') then
        raise exception 'Invalid currency';
    end if;

    if p_event_type is null
       or char_length(trim(p_event_type)) not between 1 and 50 then
        raise exception 'Invalid event type';
    end if;

    -- Find the authenticated profile
    select *
    into v_profile
    from public.profiles
    where id = p_profile_id;

    if not found then
        raise exception 'Profile not found';
    end if;

    -- Generate a secure invitation code
    v_invite_code := replace(
        gen_random_uuid()::text, '-', ''
    );

    -- Create the event
    insert into public.events (
        title,
        event_type,
        currency,
        invite_code,
        created_by,
        owner_profile_id
    )
    values (
        trim(p_title),
        p_event_type,
        p_currency,
        v_invite_code,
        v_profile.telegram_id,
        v_profile.id
    )
    returning * into v_event;

    -- Automatically assign the owner
    insert into public.event_participants (
        event_id,
        telegram_id,
        profile_id,
        display_name,
        weight,
        color_id,
        role
    )
    values (
        v_event.id,
        v_profile.telegram_id,
        v_profile.id,
        v_profile.first_name,
        1,
        'mint',
        'owner'
    );

    return to_jsonb(v_event);
end;
$function$;

CREATE OR REPLACE FUNCTION public.set_hulyai_shopping_status(p_profile_id uuid, p_event_id uuid, p_item_ids uuid[], p_is_bought boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
    PERFORM 1
    FROM public.events
    WHERE id = p_event_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Event not found';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.event_participants
        WHERE event_id = p_event_id
          AND profile_id = p_profile_id
          AND is_active = true
    ) THEN
        RAISE EXCEPTION 'Access denied';
    END IF;

    IF p_item_ids IS NULL
       OR cardinality(p_item_ids) = 0
       OR cardinality(p_item_ids) > 500
       OR p_is_bought IS NULL THEN
        RAISE EXCEPTION 'Invalid payload';
    END IF;

    IF (
        SELECT count(*)
        FROM public.shopping_items
        WHERE event_id = p_event_id
          AND id = ANY(p_item_ids)
    ) <> cardinality(p_item_ids) THEN
        RAISE EXCEPTION 'Invalid shopping items';
    END IF;

    UPDATE public.shopping_items
    SET is_bought = p_is_bought
    WHERE event_id = p_event_id
      AND id = ANY(p_item_ids);

    RETURN jsonb_build_object(
        'success', true,
        'is_bought', p_is_bought,
        'updated_count', cardinality(p_item_ids)
    );
END;
$function$;

CREATE OR REPLACE FUNCTION public.preview_hulyai_invitation(p_profile_id uuid, p_invite_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_event public.events%rowtype;
    v_status text;
    v_host_name text;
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

    insert into public.event_invitations (
        event_id,
        profile_id,
        status
    )
    values (
        v_event.id,
        p_profile_id,
        'pending'
    )
    on conflict (event_id, profile_id)
    do nothing;

    select status
    into v_status
    from public.event_invitations
    where event_id = v_event.id
      and profile_id = p_profile_id;

    select first_name
    into v_host_name
    from public.profiles
    where id = v_event.owner_profile_id;

    return jsonb_build_object(
        'title', v_event.title,
        'event_type', v_event.event_type,
        'date_time', v_event.date_time,
        'target_iso', v_event.target_iso,
        'location', v_event.location,
        'dress_code', v_event.dress_code,
        'theme', v_event.theme,
        'invitation_message', v_event.invitation_message,
        'invitation_template', v_event.invitation_template,
        'host_name', v_host_name,
        'status', v_status
    );
end;
$function$;

CREATE OR REPLACE FUNCTION public.respond_hulyai_invitation(p_profile_id uuid, p_invite_code text, p_status text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_event public.events%rowtype;
    v_result jsonb;
begin
    if p_status is null
       or p_status not in (
           'accepted',
           'declined',
           'maybe'
       ) then
        raise exception 'Invalid RSVP status';
    end if;

    select *
    into v_event
    from public.events
    where invite_code = p_invite_code
      and invitations_enabled = true
    for update;

    if not found then
        raise exception 'Invitation unavailable';
    end if;

    -- Existing members cannot leave through RSVP.
    -- A separate departure workflow will handle this.

    if p_status <> 'accepted'
       and exists (
           select 1
           from public.event_participants
           where event_id = v_event.id
             and profile_id = p_profile_id
       ) then
        raise exception 'Already an event participant';
    end if;

    insert into public.event_invitations (
        event_id,
        profile_id,
        status,
        responded_at,
        updated_at
    )
    values (
        v_event.id,
        p_profile_id,
        p_status,
        now(),
        now()
    )
    on conflict (event_id, profile_id)
    do update set
        status = excluded.status,
        responded_at = now(),
        updated_at = now();

    if p_status = 'accepted' then
        v_result := public.join_hulyai_event(
            p_profile_id,
            p_invite_code
        );

        return jsonb_build_object(
            'status', p_status,
            'event', v_result -> 'event',
            'participant', v_result -> 'participant'
        );
    end if;

    return jsonb_build_object(
        'status', p_status
    );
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

CREATE OR REPLACE FUNCTION public.change_hulyai_role(p_profile_id uuid, p_event_id uuid, p_participant_id uuid, p_role text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_event public.events%rowtype;
    v_target public.event_participants%rowtype;
    v_actor_role text;
begin
    if p_role is null
       or p_role not in ('member', 'coorganizer') then
        raise exception 'Invalid role';
    end if;

    -- Lock event during permission changes
    select *
    into v_event
    from public.events
    where id = p_event_id
    for update;

    if not found then
        raise exception 'Event unavailable';
    end if;

    -- Check current user's role
    select role
    into v_actor_role
    from public.event_participants
    where event_id = p_event_id
      and profile_id = p_profile_id;

    if v_actor_role is null
       or v_actor_role not in ('owner', 'coorganizer') then
        raise exception 'Forbidden';
    end if;

    select *
    into v_target
    from public.event_participants
    where id = p_participant_id
      and event_id = p_event_id
    for update;

    if not found then
        raise exception 'Participant unavailable';
    end if;

    -- Protect the owner's role
    if v_target.role = 'owner' then
        raise exception 'Cannot change owner role';
    end if;

    -- Offline guests cannot manage events
    if v_target.profile_id is null
       and p_role = 'coorganizer' then
        raise exception 'Participant has no account';
    end if;

    update public.event_participants
    set role = p_role
    where id = p_participant_id
      and event_id = p_event_id
    returning * into v_target;

    return to_jsonb(v_target);
end;
$function$;

CREATE OR REPLACE FUNCTION public.transfer_hulyai_ownership(p_profile_id uuid, p_event_id uuid, p_participant_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_event public.events%rowtype;
    v_target public.event_participants%rowtype;
begin
    select *
    into v_event
    from public.events
    where id = p_event_id
    for update;

    if not found then
        raise exception 'Event unavailable';
    end if;

    -- Only the owner can transfer ownership
    if v_event.owner_profile_id
       is distinct from p_profile_id then
        raise exception 'Forbidden';
    end if;

    select *
    into v_target
    from public.event_participants
    where id = p_participant_id
      and event_id = p_event_id
    for update;

    if not found then
        raise exception 'Participant unavailable';
    end if;

    if v_target.profile_id is null then
        raise exception 'Participant has no account';
    end if;

    if v_target.role = 'owner' then
        raise exception 'Already the owner';
    end if;

    -- Former owner becomes coorganizer
    update public.event_participants
    set role = 'coorganizer'
    where event_id = p_event_id
      and profile_id = p_profile_id
      and role = 'owner';

    if not found then
        raise exception 'Owner membership unavailable';
    end if;

    -- Assign new owner
    update public.event_participants
    set role = 'owner'
    where id = p_participant_id
      and event_id = p_event_id
    returning * into v_target;

    update public.events
    set owner_profile_id = v_target.profile_id
    where id = p_event_id;

    return to_jsonb(v_target);
end;
$function$;

CREATE OR REPLACE FUNCTION public.protect_hulyai_participant()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
    if exists (
        select 1
        from public.events
        where id = old.event_id
    ) then
        raise exception 'Use participant deactivation instead';
    end if;

    return old;
end;
$function$;

CREATE OR REPLACE FUNCTION public.protect_hulyai_rsvp()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
    if new.status = 'accepted'
       and exists (
           select 1
           from public.event_participants
           where event_id = new.event_id
             and profile_id = new.profile_id
             and is_active = false
       ) then
        raise exception 'Participant has been removed';
    end if;

    return new;
end;
$function$;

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

    return to_jsonb(v_participant);
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_hulyai_shopping(p_profile_id uuid, p_event_id uuid, p_participant_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_result jsonb;
begin

    perform 1
    from public.events
    where id = p_event_id
    for share;

    if not found then
        raise exception 'Event unavailable';
    end if;

    if not exists (
        select 1
        from public.event_participants
        where event_id = p_event_id
          and profile_id = p_profile_id
          and is_active = true
    ) then
        raise exception 'Forbidden';
    end if;

    if p_participant_id is not null
       and not exists (
           select 1
           from public.event_participants
           where id = p_participant_id
             and event_id = p_event_id
       )
    then
        raise exception 'Participant unavailable';
    end if;

    with normalized as (
        select
            s.*,

            case
                when s.manual_group_id is not null
                then 'manual:' || s.manual_group_id::text
                else 'auto:' ||
                    public.hulyai_normalize_name(s.name)
            end as group_key,

            coalesce(
                s.manual_group_name,
                s.name
            ) as group_name,

            case
                when s.unit in ('g', 'kg') then 'g'
                when s.unit in ('ml', 'l') then 'ml'
                else coalesce(s.unit, 'legacy')
            end as base_unit,

            case
                when s.unit in ('kg', 'l')
                then s.quantity * 1000
                else s.quantity
            end as base_quantity

        from public.shopping_items s
        where s.event_id = p_event_id
          and (
              p_participant_id is null
              or s.responsible_participant_id =
                 p_participant_id
          )
    ),

    grouped as (
        select
            group_key,
            base_unit,
            min(group_name) as name,

            sum(base_quantity) as total_quantity,

            coalesce(
                sum(base_quantity)
                filter (where is_bought),
                0
            ) as bought_quantity,

            coalesce(
                sum(base_quantity)
                filter (where not is_bought),
                0
            ) as remaining_quantity,

            count(*) as item_count,

            count(*) filter (
                where is_bought
            ) as bought_count,

            case
                when bool_and(is_bought)
                    then 'bought'
                when bool_or(is_bought)
                    then 'partial'
                else 'pending'
            end as status,

            jsonb_agg(
                jsonb_build_object(
                    'id', id,
                    'name', name,
                    'quantity', quantity,
                    'unit', unit,
                    'amount', amount,
                    'dish_id', dish_id,
                    'responsible_participant_id',
                        responsible_participant_id,
                    'is_bought', is_bought,
                    'manual_group_id', manual_group_id
                )
                order by created_at, id
            ) as items

        from normalized
        group by group_key, base_unit
    )

    select coalesce(
        jsonb_agg(
            to_jsonb(grouped)
            order by name, base_unit
        ),
        '[]'::jsonb
    )
    into v_result
    from grouped;

    return v_result;

end;
$function$;

CREATE OR REPLACE FUNCTION public.manage_hulyai_planning(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_id uuid;
    v_dish_id uuid;
    v_responsible_id uuid;
    v_name text;
    v_amount text;
    v_quantity numeric;
    v_unit text;
    v_group_id uuid;
    v_ids uuid[];
    v_count integer;

    v_dish public.dishes%rowtype;
    v_item public.shopping_items%rowtype;

begin

    -- Lock event before checking access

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
    ) then
        raise exception 'Forbidden';
    end if;

    if jsonb_typeof(p_payload)
       is distinct from 'object'
    then
        raise exception 'Invalid payload';
    end if;


    -- GET PLANNING

    if p_action = 'get_planning' then

        return jsonb_build_object(
            'dishes',
            coalesce(
                (
                    select jsonb_agg(
                        to_jsonb(d)
                        order by d.created_at, d.id
                    )
                    from public.dishes d
                    where d.event_id = p_event_id
                ),
                '[]'::jsonb
            ),
            'shopping_items',
            coalesce(
                (
                    select jsonb_agg(
                        to_jsonb(s)
                        order by s.created_at, s.id
                    )
                    from public.shopping_items s
                    where s.event_id = p_event_id
                ),
                '[]'::jsonb
            )
        );

    end if;


    -- VALIDATE ACTION

    if p_action is null or p_action not in (
        'add_dish',
        'update_dish',
        'delete_dish',
        'add_shopping_item',
        'update_shopping_item',
        'delete_shopping_item',
        'group_shopping_items',
        'ungroup_shopping_items'
    ) then
        raise exception 'Unknown planning action';
    end if;


    -- VALIDATE NAME

    if p_action in (
        'add_dish',
        'add_shopping_item',
        'group_shopping_items'
    ) or p_payload ? 'name'
    then

        if jsonb_typeof(p_payload->'name')
           is distinct from 'string'
        then
            raise exception 'Invalid name';
        end if;

        v_name := trim(
            regexp_replace(
                p_payload->>'name',
                '[[:space:]]+',
                ' ',
                'g'
            )
        );

        if char_length(v_name)
           not between 1 and 150
        then
            raise exception 'Invalid name';
        end if;

    end if;


    -- MANUAL GROUPING / UNGROUPING

    if p_action in (
        'group_shopping_items',
        'ungroup_shopping_items'
    ) then

        if jsonb_typeof(p_payload->'item_ids')
           is distinct from 'array'
        then
            raise exception 'Invalid item list';
        end if;

        if jsonb_array_length(p_payload->'item_ids')
           not between 1 and 200
        then
            raise exception 'Invalid item list';
        end if;

        select array_agg(distinct x::uuid)
        into v_ids
        from jsonb_array_elements_text(
            p_payload->'item_ids'
        ) as t(x);

        if array_position(v_ids, null) is not null then
            raise exception 'Invalid item list';
        end if;

        if p_action = 'group_shopping_items'
           and cardinality(v_ids) < 2
        then
            raise exception 'Select at least two items';
        end if;

        select count(*)
        into v_count
        from public.shopping_items
        where event_id = p_event_id
          and id = any(v_ids);

        if v_count <> cardinality(v_ids) then
            raise exception 'Shopping item unavailable';
        end if;

        if p_action = 'group_shopping_items' then

            v_group_id := gen_random_uuid();

            update public.shopping_items
            set manual_group_id = v_group_id,
                manual_group_name = v_name
            where event_id = p_event_id
              and id = any(v_ids);

        else

            update public.shopping_items
            set manual_group_id = null,
                manual_group_name = null
            where event_id = p_event_id
              and id = any(v_ids);

        end if;

        return jsonb_build_object(
            'group_id', v_group_id,
            'affected_items', v_count
        );

    end if;


    -- VALIDATE RESOURCE ID

    if p_action in (
        'update_dish',
        'delete_dish',
        'update_shopping_item',
        'delete_shopping_item'
    ) then

        v_id := (p_payload->>'id')::uuid;

        if v_id is null then
            raise exception 'Invalid resource ID';
        end if;

    end if;


    -- VALIDATE RESPONSIBLE PARTICIPANT

    if p_payload ? 'responsible_participant_id'
    then

        v_responsible_id :=
            (p_payload->>'responsible_participant_id')::uuid;

        if v_responsible_id is not null
           and not exists (
               select 1
               from public.event_participants
               where id = v_responsible_id
                 and event_id = p_event_id
                 and is_active
           )
        then
            raise exception 'Participant unavailable';
        end if;

    end if;


    -- ADD DISH

    if p_action = 'add_dish' then

        insert into public.dishes (
            event_id,
            name,
            responsible_participant_id
        )
        values (
            p_event_id,
            v_name,
            v_responsible_id
        )
        returning * into v_dish;

        return to_jsonb(v_dish);

    end if;


    -- UPDATE DISH

    if p_action = 'update_dish' then

        update public.dishes
        set name = coalesce(v_name, name),
            responsible_participant_id =
                case
                    when p_payload ?
                        'responsible_participant_id'
                    then v_responsible_id
                    else responsible_participant_id
                end
        where id = v_id
          and event_id = p_event_id
        returning * into v_dish;

        if not found then
            raise exception 'Dish unavailable';
        end if;

        return to_jsonb(v_dish);

    end if;


    -- DELETE DISH

    if p_action = 'delete_dish' then

        if exists (
            select 1
            from public.shopping_items s
            where s.event_id = p_event_id
              and s.dish_id = v_id
              and (
                  s.is_bought
                  or exists (
                      select 1
                      from public.expenses e
                      where e.shopping_item_id = s.id
                  )
              )
        ) then
            raise exception 'Dish contains purchased items';
        end if;

        delete from public.dishes
        where id = v_id
          and event_id = p_event_id;

        if not found then
            raise exception 'Dish unavailable';
        end if;

        return jsonb_build_object(
            'id', v_id,
            'deleted', true
        );

    end if;


    -- LOAD EXISTING SHOPPING ITEM

    if p_action in (
        'update_shopping_item',
        'delete_shopping_item'
    ) then

        select *
        into v_item
        from public.shopping_items
        where id = v_id
          and event_id = p_event_id
        for update;

        if not found then
            raise exception 'Shopping item unavailable';
        end if;

        if v_item.is_bought
           or exists (
               select 1
               from public.expenses
               where shopping_item_id = v_item.id
           )
        then
            raise exception 'Shopping item already purchased';
        end if;

    end if;


    -- DELETE SHOPPING ITEM

    if p_action = 'delete_shopping_item' then

        delete from public.shopping_items
        where id = v_id
          and event_id = p_event_id;

        return jsonb_build_object(
            'id', v_id,
            'deleted', true
        );

    end if;


    -- VALIDATE RELATED DISH

    if p_payload ? 'dish_id' then

        v_dish_id := (p_payload->>'dish_id')::uuid;

    elsif p_action = 'update_shopping_item' then

        v_dish_id := v_item.dish_id;

    end if;

    if v_dish_id is not null then

        select *
        into v_dish
        from public.dishes
        where id = v_dish_id
          and event_id = p_event_id;

        if not found then
            raise exception 'Dish unavailable';
        end if;

    end if;


    -- DEFAULT RESPONSIBLE PERSON

    if not (p_payload ? 'responsible_participant_id')
    then

        if p_action = 'add_shopping_item' then

            v_responsible_id :=
                v_dish.responsible_participant_id;

            if not exists (
                select 1
                from public.event_participants
                where id = v_responsible_id
                  and event_id = p_event_id
                  and is_active
            ) then
                v_responsible_id := null;
            end if;

        else

            v_responsible_id :=
                v_item.responsible_participant_id;

        end if;

    end if;


    -- VALIDATE STRUCTURED QUANTITY

    if p_payload ? 'unit' then

        v_unit := p_payload->>'unit';

    elsif p_action = 'update_shopping_item' then

        v_unit := v_item.unit;

    else

        v_unit := 'pcs';

    end if;

    if v_unit is null or v_unit not in (
        'g', 'kg', 'ml', 'l',
        'pcs', 'pack', 'tsp', 'tbsp',
        'to_taste', 'as_needed'
    ) then
        raise exception 'Invalid unit';
    end if;

    if p_payload ? 'quantity' then

        if jsonb_typeof(p_payload->'quantity')
           not in ('number', 'null')
        then
            raise exception 'Invalid quantity';
        end if;

        v_quantity :=
            (p_payload->>'quantity')::numeric;

    elsif p_action = 'update_shopping_item' then

        v_quantity := v_item.quantity;

    else

        v_quantity := 1;

    end if;

    if v_unit in ('to_taste', 'as_needed') then

        v_quantity := null;

    elsif v_quantity is null
       or v_quantity <= 0
       or v_quantity > 1000000
       or v_quantity <> round(v_quantity, 3)
    then

        raise exception 'Invalid quantity';

    end if;


    -- LEGACY DISPLAY AMOUNT

    v_amount := case v_unit
        when 'to_taste' then 'за смаком'
        when 'as_needed' then 'за потребою'
        else v_quantity::text || ' ' ||
            case v_unit
                when 'g' then 'г'
                when 'kg' then 'кг'
                when 'ml' then 'мл'
                when 'l' then 'л'
                when 'pcs' then 'шт.'
                when 'pack' then 'уп.'
                when 'tsp' then 'ч. л.'
                when 'tbsp' then 'ст. л.'
            end
    end;


    -- ADD SHOPPING ITEM

    if p_action = 'add_shopping_item' then

        insert into public.shopping_items (
            event_id,
            dish_id,
            name,
            amount,
            quantity,
            unit,
            responsible_participant_id,
            is_bought
        )
        values (
            p_event_id,
            v_dish_id,
            v_name,
            v_amount,
            v_quantity,
            v_unit,
            v_responsible_id,
            false
        )
        returning * into v_item;

        return to_jsonb(v_item);

    end if;


    -- UPDATE SHOPPING ITEM

    if p_action = 'update_shopping_item' then

        update public.shopping_items
        set name = coalesce(v_name, name),
            amount = v_amount,
            quantity = v_quantity,
            unit = v_unit,
            dish_id = v_dish_id,
            responsible_participant_id =
                v_responsible_id
        where id = v_id
          and event_id = p_event_id
        returning * into v_item;

        return to_jsonb(v_item);

    end if;

    raise exception 'Unknown planning action';

exception
    when invalid_text_representation
      or numeric_value_out_of_range
    then
        raise exception 'Invalid payload value';

end;
$function$;

CREATE OR REPLACE FUNCTION public.manage_hulyai_invitations(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare e public.events%rowtype; a public.event_participants%rowtype; result jsonb;
begin
 if jsonb_typeof(p_payload) is distinct from 'object' then raise exception 'Invalid payload'; end if;
 select * into e from public.events where id=p_event_id for update;
 if not found then raise exception 'Event unavailable'; end if;
 select * into a from public.event_participants where event_id=p_event_id and profile_id=p_profile_id and is_active;
 if not found then raise exception 'Forbidden'; end if;
 if p_action='leave_event' then
  if a.role='owner' then raise exception 'Transfer ownership first'; end if;
  update public.event_participants set is_active=false,role='member',removed_at=now(),removed_by_profile_id=p_profile_id where id=a.id;
  update public.event_invitations set status='declined',responded_at=now(),updated_at=now() where event_id=p_event_id and profile_id=p_profile_id;
  return jsonb_build_object('left',true);
 end if;
 if p_action='get_invitation_link' then
  return jsonb_build_object('invite_code',case when e.invitations_enabled then e.invite_code else null end,'invitations_enabled',e.invitations_enabled);
 end if;
 if a.role not in ('owner','coorganizer') then raise exception 'Forbidden'; end if;
 if p_action='update_invitation' then
  if exists(select 1 from jsonb_object_keys(p_payload) k where k not in ('invitation_message','invitation_template','invitations_enabled')) then raise exception 'Invalid payload'; end if;
  if p_payload ? 'invitation_message' and (jsonb_typeof(p_payload->'invitation_message') not in ('string','null') or length(p_payload->>'invitation_message')>2000) then raise exception 'Invalid payload'; end if;
  if p_payload ? 'invitation_template' and (jsonb_typeof(p_payload->'invitation_template') is distinct from 'string' or p_payload->>'invitation_template' !~ '^[a-z0-9_-]{1,40}$') then raise exception 'Invalid payload'; end if;
  if p_payload ? 'invitations_enabled' and jsonb_typeof(p_payload->'invitations_enabled') is distinct from 'boolean' then raise exception 'Invalid payload'; end if;
  update public.events set invitation_message=case when p_payload ? 'invitation_message' then p_payload->>'invitation_message' else invitation_message end, invitation_template=coalesce(p_payload->>'invitation_template',invitation_template), invitations_enabled=coalesce((p_payload->>'invitations_enabled')::boolean,invitations_enabled) where id=p_event_id returning * into e;
 elsif p_action='rotate_invitation' then
  update public.events set invite_code=replace(gen_random_uuid()::text,'-','') where id=p_event_id returning * into e;
 elsif p_action <> 'get_invitation_settings' then raise exception 'Unknown invitation action'; end if;
 select jsonb_build_object('pending',count(*) filter(where status='pending'),'accepted',count(*) filter(where status='accepted'),'maybe',count(*) filter(where status='maybe'),'declined',count(*) filter(where status='declined')) into result from public.event_invitations where event_id=p_event_id;
 return jsonb_build_object('invite_code',e.invite_code,'invitation_message',e.invitation_message,'invitation_template',e.invitation_template,'invitations_enabled',e.invitations_enabled,'statistics',result);
end; $function$;

CREATE OR REPLACE FUNCTION public.update_hulyai_participant(p_profile_id uuid, p_event_id uuid, p_participant_id uuid, p_display_name text, p_weight integer)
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

    update public.event_participants
    set display_name = trim(p_display_name),
        weight = p_weight
    where id = p_participant_id
      and event_id = p_event_id
      and is_active = true
    returning * into v_participant;

    if not found then
        raise exception 'Participant unavailable';
    end if;

    return to_jsonb(v_participant);
end;
$function$;

CREATE OR REPLACE FUNCTION public.set_hulyai_participant_active(p_profile_id uuid, p_event_id uuid, p_participant_id uuid, p_is_active boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
    v_actor_role text;
    v_target public.event_participants%rowtype;
begin
    if p_is_active is null then
        raise exception 'Invalid participant status';
    end if;

    perform 1
    from public.events
    where id = p_event_id
    for update;

    if not found then
        raise exception 'Event unavailable';
    end if;

    select role
    into v_actor_role
    from public.event_participants
    where event_id = p_event_id
      and profile_id = p_profile_id
      and is_active = true;

    if v_actor_role is null
       or v_actor_role not in ('owner', 'coorganizer') then
        raise exception 'Forbidden';
    end if;

    select *
    into v_target
    from public.event_participants
    where id = p_participant_id
      and event_id = p_event_id
    for update;

    if not found then
        raise exception 'Participant unavailable';
    end if;

    if v_target.role = 'owner' then
        raise exception 'Cannot remove owner';
    end if;

    if v_target.role = 'coorganizer'
       and v_actor_role <> 'owner' then
        raise exception 'Only owner can remove coorganizer';
    end if;

    if v_target.is_active = p_is_active then
        return to_jsonb(v_target);
    end if;

    update public.event_participants
    set is_active = p_is_active,
        role = 'member',
        removed_at = case
            when p_is_active then null
            else now()
        end,
        removed_by_profile_id = case
            when p_is_active then null
            else p_profile_id
        end
    where id = p_participant_id
      and event_id = p_event_id
    returning * into v_target;

    return to_jsonb(v_target);
end;
$function$;

CREATE OR REPLACE FUNCTION public.hulyai_expense_snapshot(p_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 select to_jsonb(e)||jsonb_build_object('splits',coalesce((select jsonb_agg(to_jsonb(s) order by s.participant_id) from public.expense_splits s where s.expense_id=e.id),'[]'::jsonb),'item_ids',coalesce((select jsonb_agg(i.shopping_item_id order by i.shopping_item_id) from public.expense_items i where i.expense_id=e.id),'[]'::jsonb)) from public.expenses e where e.id=p_id;
$function$;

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
 if v_title is null or length(v_title) not between 1 and 150 or length(note)>1000 or mode not in ('equal','manual') then raise exception 'Invalid expense'; end if;
 if jsonb_typeof(p_payload->'amount_cents') is distinct from 'number' or (p_payload->>'amount_cents') !~ '^[0-9]+$' then raise exception 'Invalid amount'; end if;
 cents:=(p_payload->>'amount_cents')::bigint;
 if cents not between 1 and 1000000000 then raise exception 'Invalid amount'; end if;
 payer:=(p_payload->>'paid_by_participant_id')::uuid;
 if not exists(select 1 from public.event_participants where id=payer and event_id=p_event_id and (is_active or p_action='update_expense')) then raise exception 'Participant unavailable'; end if;
 if p_payload ? 'participant_ids' then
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
 share:=case when mode='equal' then cents/n+case when idx<cents%n then 1 else 0 end else (p_payload->'shares'->>part::text)::bigint end;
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

CREATE TRIGGER protect_participant_deletion BEFORE DELETE ON event_participants FOR EACH ROW EXECUTE FUNCTION protect_hulyai_participant();

CREATE TRIGGER protect_removed_participant_rsvp BEFORE INSERT OR UPDATE ON event_invitations FOR EACH ROW EXECUTE FUNCTION protect_hulyai_rsvp();

ALTER TABLE public."event_invitations" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."event_invitations" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."event_invitations" TO service_role;

ALTER TABLE public."expense_items" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."expense_items" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."expense_items" TO service_role;

ALTER TABLE public."settlements" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."settlements" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."settlements" TO service_role;

ALTER TABLE public."finance_history" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."finance_history" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."finance_history" TO service_role;

ALTER TABLE public."finance_requests" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."finance_requests" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."finance_requests" TO service_role;

ALTER TABLE public."dishes" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."dishes" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."dishes" TO service_role;

ALTER TABLE public."shopping_items" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."shopping_items" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."shopping_items" TO service_role;

ALTER TABLE public."expense_splits" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."expense_splits" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."expense_splits" TO service_role;

ALTER TABLE public."app_sessions" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."app_sessions" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."app_sessions" TO service_role;

ALTER TABLE public."profiles" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."profiles" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."profiles" TO service_role;

ALTER TABLE public."events" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."events" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."events" TO service_role;

ALTER TABLE public."event_participants" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."event_participants" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."event_participants" TO service_role;

ALTER TABLE public."expenses" ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public."expenses" FROM PUBLIC, anon, authenticated, service_role;

GRANT ALL ON TABLE public."expenses" TO service_role;

REVOKE ALL ON FUNCTION public."hulyai_normalize_name"(p_name text) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."hulyai_normalize_name"(p_name text) TO service_role;

REVOKE ALL ON FUNCTION public."create_hulyai_event"(p_profile_id uuid, p_title text, p_event_type text, p_currency text) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."create_hulyai_event"(p_profile_id uuid, p_title text, p_event_type text, p_currency text) TO service_role;

REVOKE ALL ON FUNCTION public."set_hulyai_shopping_status"(p_profile_id uuid, p_event_id uuid, p_item_ids uuid[], p_is_bought boolean) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."set_hulyai_shopping_status"(p_profile_id uuid, p_event_id uuid, p_item_ids uuid[], p_is_bought boolean) TO service_role;

REVOKE ALL ON FUNCTION public."preview_hulyai_invitation"(p_profile_id uuid, p_invite_code text) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."preview_hulyai_invitation"(p_profile_id uuid, p_invite_code text) TO service_role;

REVOKE ALL ON FUNCTION public."respond_hulyai_invitation"(p_profile_id uuid, p_invite_code text, p_status text) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."respond_hulyai_invitation"(p_profile_id uuid, p_invite_code text, p_status text) TO service_role;

REVOKE ALL ON FUNCTION public."join_hulyai_event"(p_profile_id uuid, p_invite_code text) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."join_hulyai_event"(p_profile_id uuid, p_invite_code text) TO service_role;

REVOKE ALL ON FUNCTION public."change_hulyai_role"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid, p_role text) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."change_hulyai_role"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid, p_role text) TO service_role;

REVOKE ALL ON FUNCTION public."transfer_hulyai_ownership"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."transfer_hulyai_ownership"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid) TO service_role;

REVOKE ALL ON FUNCTION public."protect_hulyai_participant"() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION public."protect_hulyai_rsvp"() FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION public."add_hulyai_guest"(p_profile_id uuid, p_event_id uuid, p_display_name text, p_weight integer) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."add_hulyai_guest"(p_profile_id uuid, p_event_id uuid, p_display_name text, p_weight integer) TO service_role;

REVOKE ALL ON FUNCTION public."get_hulyai_shopping"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."get_hulyai_shopping"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid) TO service_role;

REVOKE ALL ON FUNCTION public."manage_hulyai_planning"(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."manage_hulyai_planning"(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb) TO service_role;

REVOKE ALL ON FUNCTION public."manage_hulyai_invitations"(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."manage_hulyai_invitations"(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb) TO service_role;

REVOKE ALL ON FUNCTION public."update_hulyai_participant"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid, p_display_name text, p_weight integer) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."update_hulyai_participant"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid, p_display_name text, p_weight integer) TO service_role;

REVOKE ALL ON FUNCTION public."set_hulyai_participant_active"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid, p_is_active boolean) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."set_hulyai_participant_active"(p_profile_id uuid, p_event_id uuid, p_participant_id uuid, p_is_active boolean) TO service_role;

REVOKE ALL ON FUNCTION public."hulyai_expense_snapshot"(p_id uuid) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."hulyai_expense_snapshot"(p_id uuid) TO service_role;

REVOKE ALL ON FUNCTION public."manage_hulyai_finance"(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb) FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public."manage_hulyai_finance"(p_profile_id uuid, p_event_id uuid, p_action text, p_payload jsonb) TO service_role;

REVOKE ALL ON SEQUENCE public.finance_history_id_seq FROM PUBLIC, anon, authenticated, service_role;

GRANT SELECT, USAGE ON SEQUENCE public.finance_history_id_seq TO service_role;

COMMIT;
