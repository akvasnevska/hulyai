
import { createClient } from "npm:@supabase/supabase-js@2";
import { makeEventLink, parseLinkInput } from "./event-link.ts";
import { sendAssignmentPing } from "./telegram-ping.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin":
    "https://akvasnevska.github.io",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function respond(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
    },
  });
}

const supabase = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  },
);

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, {
      status: 204,
      headers: corsHeaders,
    });
  }

  if (req.method !== "POST") {
    return respond({ error: "Method not allowed" }, 405);
  }

  try {
    const authorization = req.headers.get("Authorization");
    const match = authorization?.match(
      /^Bearer ([a-f0-9]{64})$/,
    );

    if (!match) {
      return respond({ error: "Unauthorized" }, 401);
    }

    const token = match[1];

    const hashBuffer = await crypto.subtle.digest(
      "SHA-256",
      new TextEncoder().encode(token),
    );

    const tokenHash = Array.from(new Uint8Array(hashBuffer))
      .map(byte => byte.toString(16).padStart(2, "0"))
      .join("");

    const { data: session, error: sessionError } =
      await supabase
        .from("app_sessions")
        .select("profile_id, expires_at")
        .eq("token_hash", tokenHash)
        .is("revoked_at", null)
        .gt("expires_at", new Date().toISOString())
        .maybeSingle();

    if (sessionError) {
      return respond({ error: "Session check failed" }, 500);
    }

    if (!session) {
      return respond({ error: "Invalid or expired session" }, 401);
    }

    const body = await req.json();

    if (body.action === "me") {
      const { data: profile, error } = await supabase
        .from("profiles")
        .select("id, first_name, username, avatar_url")
        .eq("id", session.profile_id)
        .single();

      if (error || !profile) {
        return respond({ error: "Profile unavailable" }, 500);
      }

      return respond({
        success: true,
        profile,
      });
    }

// ==========================================
// EVENTS
// ==========================================

const profileId = session.profile_id;

// LIST MY EVENTS
if (body.action === "list_events") {
  const { data, error } = await supabase
    .from("event_participants")
    .select("role, events(*)")
    .eq("profile_id", profileId)
    .eq("is_active", true);
    

  if (error) {
    return respond({ error: "Could not load events" }, 500);
  }

  return respond({
    success: true,
    events: data.map(item => ({
      ...item.events,
      my_role: item.role,
    })),
  });
}

// CREATE EVENT
if (body.action === "create_event") {
  const title = body.title;
  const currency = body.currency ?? "PLN";
  const eventType = body.event_type ?? "new_year";

  if (
    typeof title !== "string" ||
    title.trim().length < 1 ||
    title.trim().length > 120 ||
    !["PLN", "UAH"].includes(currency) ||
    typeof eventType !== "string" ||
    eventType.trim().length < 1 ||
    eventType.length > 50
  ) {
    return respond({ error: "Invalid event data" }, 400);
  }

  const details = body.details;
  const cleanDetails: Record<string, string | null> = {};
  if (details !== undefined) {
    if (!details || typeof details !== "object" || Array.isArray(details)) return respond({ error: "Invalid details" }, 400);
    for (const [key, value] of Object.entries(details)) {
      if (!["location","date_time","target_iso","dress_code","theme","gift_concept"].includes(key) ||
          (value !== null && (typeof value !== "string" || value.length > 500)) ||
          (key === "target_iso" && value !== null && !Number.isFinite(Date.parse(value as string)))) return respond({ error: "Invalid details" }, 400);
      cleanDetails[key] = typeof value === "string" ? value.trim() || null : null;
    }
  }
  const linkInput = body.link == null ? null : parseLinkInput(body.link);
  if (body.link != null && !linkInput) {
    return respond({ error: "Invalid event link" }, 400);
  }

  const eventLink = linkInput ? await makeEventLink(linkInput) : null;
  const rpc = eventLink
    ? "create_hulyai_event_with_link"
    : details === undefined ? "create_hulyai_event" : "create_hulyai_event_with_details";
  const { data, error } = await supabase.rpc(
    rpc,
    {
      p_profile_id: profileId,
      p_title: title.trim(),
      p_currency: currency,
      p_event_type: eventType.trim(),
      ...(eventLink || details !== undefined ? { p_details: cleanDetails } : {}),
      ...(eventLink ? { p_link: eventLink } : {}),
    },
  );

  if (error) {
    return respond({ error: "Could not create event" }, 500);
  }

  return respond({
    success: true,
    event: data,
  }, 201);
}

// EVENT ACCESS CONTROL
if ([
  "get_event",
  "update_event",
  "set_event_link",
  "delete_event",
].includes(body.action)) {

  const eventId = body.event_id;

  if (
    typeof eventId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(eventId)
  ) {
    return respond({ error: "Invalid event ID" }, 400);
  }

  const { data: membership, error: membershipError } =
    await supabase
      .from("event_participants")
      .select("id, role")
      .eq("event_id", eventId)
      .eq("profile_id", profileId)
      .eq("is_active", true)
      .maybeSingle();

  if (membershipError) {
    return respond({ error: "Access check failed" }, 500);
  }

  if (!membership) {
    return respond({ error: "Event unavailable" }, 404);
  }

  // GET EVENT
  if (body.action === "get_event") {
    const { data, error } = await supabase
      .from("events")
      .select("*, event_links(url, label, preview_enabled, preview_title, preview_description)")
      .eq("id", eventId)
      .single();

    if (error) {
      return respond({ error: "Could not load event" }, 500);
    }

    const { event_links, ...event } = data;
    return respond({
      success: true,
      event: {
        ...event,
        event_link: (Array.isArray(event_links) ? event_links[0] : event_links) ?? null,
      },
      my_role: membership.role,
    });
  }

  if (body.action === "set_event_link") {
    if (!["owner", "coorganizer"].includes(membership.role)) {
      return respond({ error: "Forbidden" }, 403);
    }

    const linkInput = parseLinkInput(body.link);
    if (body.link !== null && !linkInput) {
      return respond({ error: "Invalid event link" }, 400);
    }

    const { data, error } = await supabase.rpc("set_hulyai_event_link", {
      p_profile_id: profileId,
      p_event_id: eventId,
      p_link: linkInput ? await makeEventLink(linkInput) : null,
    });

    if (error?.code === "42501") return respond({ error: "Forbidden" }, 403);
    if (error) return respond({ error: "Could not save event link" }, 500);
    return respond({ success: true, event_link: data });
  }

  // UPDATE EVENT
  if (body.action === "update_event") {
    if (!["owner", "coorganizer"].includes(membership.role)) {
      return respond({ error: "Forbidden" }, 403);
    }

    const allowedFields = [
      "title",
      "location",
      "dress_code",
      "theme",
      "gift_concept",
      "date_time",
      "target_iso",
    ];

    if (
      !body.updates ||
      typeof body.updates !== "object" ||
      Array.isArray(body.updates)
    ) {
      return respond({ error: "Invalid updates" }, 400);
    }

    const updates: Record<string, unknown> = {};

    for (const [key, value] of Object.entries(body.updates)) {
      if (!allowedFields.includes(key)) {
        return respond({ error: "Field cannot be edited" }, 400);
      }

      if (key === "title") {
        if (
          typeof value !== "string" ||
          value.trim().length < 1 ||
          value.trim().length > 120
        ) {
          return respond({ error: "Invalid title" }, 400);
        }

        updates[key] = value.trim();
        continue;
      }

      if (
        value !== null &&
        (typeof value !== "string" || value.length > 500)
      ) {
        return respond({ error: "Invalid field value" }, 400);
      }

      if (
        key === "target_iso" &&
        value !== null &&
        !Number.isFinite(Date.parse(value as string))
      ) {
        return respond({ error: "Invalid date" }, 400);
      }

      updates[key] = value;
    }

    if (Object.keys(updates).length === 0) {
      return respond({ error: "No changes supplied" }, 400);
    }

    const { data, error } = await supabase
      .from("events")
      .update(updates)
      .eq("id", eventId)
      .select()
      .single();

    if (error) {
      return respond({ error: "Could not update event" }, 500);
    }

    return respond({
      success: true,
      event: data,
    });
  }

  // DELETE EVENT
  if (body.action === "delete_event") {
    if (membership.role !== "owner") {
      return respond({ error: "Forbidden" }, 403);
    }

    const { data, error } = await supabase
      .from("events")
      .delete()
      .eq("id", eventId)
      .eq("owner_profile_id", profileId)
      .select("id")
      .maybeSingle();

    if (error) {
      return respond({ error: "Could not delete event" }, 500);
    }

    if (!data) {
      return respond({ error: "Forbidden" }, 403);
    }

    return respond({ success: true });
  }
}


// ==========================================
// INVITATIONS & RSVP
// ==========================================

if (["issue_guest_invite", "telegram_chat"].includes(body.action)) {
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  if (typeof body.event_id !== "string" || !uuid.test(body.event_id)) {
    return respond({ error: "Invalid event ID" }, 400);
  }
  const args = { p_profile_id: profileId, p_event_id: body.event_id };
  let result;
  if (body.action === "issue_guest_invite") {
    if (typeof body.participant_id !== "string" || !uuid.test(body.participant_id)) {
      return respond({ error: "Invalid participant ID" }, 400);
    }
    const username = body.telegram_username;
    if (username != null && (typeof username !== "string" || !/^[a-z][a-z0-9_]{3,31}$/i.test(username))) {
      return respond({ error: "Invalid Telegram username" }, 400);
    }
    result = await supabase.rpc("issue_hulyai_guest_invite", {
      ...args, p_participant_id: body.participant_id, p_expected_username: username ?? null,
      p_replace: body.replace === true,
    });
  } else {
    if (!["status", "prepare", "disconnect"].includes(body.operation)) {
      return respond({ error: "Invalid action" }, 400);
    }
    result = await supabase.rpc("manage_hulyai_telegram_chat", { ...args, p_action: body.operation });
  }
  if (result.error) {
    const { message } = result.error;
    if (message === "Forbidden") return respond({ error: message }, 403);
    if (["Invitation unavailable", "Participant unavailable"].includes(message)) {
      return respond({ error: message }, 404);
    }
    return respond({ error: "Telegram operation failed" }, 500);
  }
  return respond({ success: true, data: result.data });
}

// PREVIEW INVITATION
if (body.action === "preview_invitation") {
  const inviteCode = body.invite_code;

  if (
    typeof inviteCode !== "string" ||
    !/^g?[a-f0-9]{32}$/.test(inviteCode)
  ) {
    return respond({ error: "Invalid invitation" }, 400);
  }

  const { data, error } = await supabase.rpc(
    inviteCode.startsWith("g") ? "use_hulyai_guest_invite" : "preview_hulyai_invitation",
    {
      p_profile_id: profileId,
      p_invite_code: inviteCode,
      ...(inviteCode.startsWith("g") ? { p_status: null } : {}),
    },
  );

  if (error) {
    if (error.message === "Invitation unavailable") {
      return respond({ error: "Invitation unavailable" }, 404);
    }

    return respond({ error: "Could not load invitation" }, 500);
  }

  return respond({
    success: true,
    invitation: data,
  });
}

// RESPOND TO INVITATION
if (body.action === "respond_invitation") {
  const inviteCode = body.invite_code;
  const status = body.status;

  if (
    typeof inviteCode !== "string" ||
    !/^g?[a-f0-9]{32}$/.test(inviteCode)
  ) {
    return respond({ error: "Invalid invitation" }, 400);
  }

  if (!["accepted", "declined", "maybe"].includes(status)) {
    return respond({ error: "Invalid RSVP status" }, 400);
  }

  const { data, error } = await supabase.rpc(
    inviteCode.startsWith("g") ? "use_hulyai_guest_invite" : "respond_hulyai_invitation",
    {
      p_profile_id: profileId,
      p_invite_code: inviteCode,
      p_status: status,
    },
  );

  if (error) {
    if (error.message === "Invitation unavailable") {
      return respond({ error: "Invitation unavailable" }, 404);
    }

    if (error.message === "Already an event participant") {
      return respond({
        error: "Already an event participant",
      }, 409);
    }

    if (error.message === "Participant has been removed") {
      return respond({ error: "Participant has been removed" }, 403);
    }

    return respond({ error: "Could not save response" }, 500);
  }

  return respond({
    success: true,
    ...data,
  });
}

// LIST INVITATION RESPONSES
if (body.action === "list_invitations") {
  const eventId = body.event_id;

  if (
    typeof eventId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(eventId)
  ) {
    return respond({ error: "Invalid event ID" }, 400);
  }

  const { data: membership, error: membershipError } =
    await supabase
      .from("event_participants")
      .select("role")
      .eq("event_id", eventId)
      .eq("profile_id", profileId)
      .eq("is_active", true)
      .maybeSingle();

  if (membershipError) {
    return respond({ error: "Access check failed" }, 500);
  }

  if (!membership) {
    return respond({ error: "Event unavailable" }, 404);
  }

  if (!["owner", "coorganizer"].includes(membership.role)) {
    return respond({ error: "Forbidden" }, 403);
  }

  const { data, error } = await supabase
    .from("event_invitations")
    .select(`
      id,
      status,
      created_at,
      responded_at,
      profiles (
        id,
        first_name,
        avatar_url
      )
    `)
    .eq("event_id", eventId)
    .order("created_at", { ascending: false });

  if (error) {
    return respond({ error: "Could not load invitations" }, 500);
  }

  return respond({
    success: true,
    invitations: data,
  });
}


// ==========================================
// PARTICIPANT ROLES & OWNERSHIP
// ==========================================

if (
  body.action === "change_role" ||
  body.action === "transfer_ownership"
) {
  const eventId = body.event_id;
  const participantId = body.participant_id;

  const uuidPattern =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

  if (
    typeof eventId !== "string" ||
    !uuidPattern.test(eventId) ||
    typeof participantId !== "string" ||
    !uuidPattern.test(participantId)
  ) {
    return respond({
      error: "Invalid event or participant ID",
    }, 400);
  }

  const isRoleChange = body.action === "change_role";

  if (
    isRoleChange &&
    !["member", "coorganizer"].includes(body.role)
  ) {
    return respond({ error: "Invalid role" }, 400);
  }

  const { data, error } = isRoleChange
    ? await supabase.rpc("change_hulyai_role", {
        p_profile_id: profileId,
        p_event_id: eventId,
        p_participant_id: participantId,
        p_role: body.role,
      })
    : await supabase.rpc("transfer_hulyai_ownership", {
        p_profile_id: profileId,
        p_event_id: eventId,
        p_participant_id: participantId,
      });

  if (error) {
    if (error.message === "Forbidden") {
      return respond({ error: "Forbidden" }, 403);
    }

    if (
      error.message === "Event unavailable" ||
      error.message === "Participant unavailable"
    ) {
      return respond({
        error: "Resource unavailable",
      }, 404);
    }

    if (
      [
        "Cannot change owner role",
        "Participant has no account",
        "Already the owner",
      ].includes(error.message)
    ) {
      return respond({ error: error.message }, 409);
    }

    return respond({
      error: "Could not update participant role",
    }, 500);
  }

  return respond({
    success: true,
    participant: data,
  });
}


// ==========================================
// PARTICIPANT LIFECYCLE
// ==========================================

if (
  [
    "add_guest",
    "update_participant",
    "remove_participant",
    "restore_participant",
  ].includes(body.action)
) {
  const eventId = body.event_id;
  const participantId = body.participant_id;

  const uuidPattern =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

  if (
    typeof eventId !== "string" ||
    !uuidPattern.test(eventId)
  ) {
    return respond({ error: "Invalid event ID" }, 400);
  }

  if (
    body.action !== "add_guest" &&
    (
      typeof participantId !== "string" ||
      !uuidPattern.test(participantId)
    )
  ) {
    return respond({ error: "Invalid participant ID" }, 400);
  }

  let rpcName: string;
  let rpcArgs: Record<string, unknown> = {
    p_profile_id: profileId,
    p_event_id: eventId,
  };

  if (
    body.action === "add_guest" ||
    body.action === "update_participant"
  ) {
    const displayName = body.display_name;
    const weight = body.action === "add_guest"
      ? body.weight ?? 1
      : body.weight;

    if (
      typeof displayName !== "string" ||
      displayName.trim().length < 1 ||
      displayName.trim().length > 80
    ) {
      return respond({ error: "Invalid display name" }, 400);
    }

    if (
      typeof weight !== "number" ||
      !Number.isInteger(weight) ||
      weight < 1 ||
      weight > 20
    ) {
      return respond({
        error: "Invalid participant weight",
      }, 400);
    }

    rpcArgs.p_display_name = displayName.trim();
    rpcArgs.p_weight = weight;

    if (body.action === "add_guest") {
      if (body.telegram_username !== undefined && (
        typeof body.telegram_username !== "string" || !/^[a-z][a-z0-9_]{3,31}$/i.test(body.telegram_username)
      )) {
        return respond({ error: "Invalid Telegram username" }, 400);
      }
      rpcName = body.telegram_username ? "add_hulyai_guest_with_invite" : "add_hulyai_guest";
      if (body.telegram_username) rpcArgs.p_expected_username = body.telegram_username;
    } else {
      rpcName = "update_hulyai_participant";
      rpcArgs.p_participant_id = participantId;
    }
  } else {
    rpcName = "set_hulyai_participant_active";

    rpcArgs.p_participant_id = participantId;
    rpcArgs.p_is_active =
      body.action === "restore_participant";
  }

  const { data, error } = await supabase.rpc(
    rpcName,
    rpcArgs,
  );

  if (error) {
    if (
      [
        "Forbidden",
        "Only owner can remove coorganizer",
      ].includes(error.message)
    ) {
      return respond({ error: error.message }, 403);
    }

    if (
      [
        "Event unavailable",
        "Participant unavailable",
        "Invitation unavailable",
      ].includes(error.message)
    ) {
      return respond({ error: error.message }, 404);
    }

    if (error.message === "Cannot remove owner") {
      return respond({ error: error.message }, 409);
    }

    return respond({
      error: "Could not update participant",
    }, 500);
  }

  return respond({
    success: true,
    participant: data,
  });
}


// ==========================================
// LIST EVENT PARTICIPANTS
// ==========================================

if (body.action === "list_participants") {
  const eventId = body.event_id;

  if (
    typeof eventId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(eventId)
  ) {
    return respond({ error: "Invalid event ID" }, 400);
  }

  const { data: membership, error: membershipError } =
    await supabase
      .from("event_participants")
      .select("id, role")
      .eq("event_id", eventId)
      .eq("profile_id", profileId)
      .eq("is_active", true)
      .maybeSingle();

  if (membershipError) {
    return respond({ error: "Access check failed" }, 500);
  }

  if (!membership) {
    return respond({ error: "Event unavailable" }, 404);
  }

  const { data, error } = await supabase
    .from("event_participants")
    .select(`
      id,
      profile_id,
      display_name,
      weight,
      color_id,
      role,
      note,
      is_active,
      removed_at,
      created_at,
            profiles:profiles!profile_id (
        avatar_url
      )
    `)
    .eq("event_id", eventId)
    .order("is_active", { ascending: false })
    .order("created_at", { ascending: true });

  if (error) {
    console.error("LIST_PARTICIPANTS_FAILED", {
      code: error.code,
      message: error.message,
    });

    return respond({
      error: "Could not load participants",
    }, 500);
  }

  return respond({
    success: true,
    participants: data,
  });
}

// ==========================================
// EVENT PLANNING & SHOPPING
// ==========================================

if (
  [
    "get_planning",
    "get_shopping",
    "add_dish",
    "update_dish",
    "delete_dish",
    "add_shopping_item",
    "update_shopping_item",
    "delete_shopping_item",
    "group_shopping_items",
    "ungroup_shopping_items",
  ].includes(body.action)
) {
  const eventId = body.event_id;

  const uuidPattern =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

  if (
    typeof eventId !== "string" ||
    !uuidPattern.test(eventId)
  ) {
    return respond({
      error: "Invalid event ID",
    }, 400);
  }

  const allowedFields: Record<string, string[]> = {
    get_planning: [],

    get_shopping: [
      "participant_id",
    ],

    add_dish: [
      "name",
      "responsible_participant_id",
    ],

    update_dish: [
      "id",
      "name",
      "responsible_participant_id",
    ],

    delete_dish: ["id"],

    add_shopping_item: [
      "name",
      "quantity",
      "unit",
      "dish_id",
      "responsible_participant_id",
    ],

    update_shopping_item: [
      "id",
      "name",
      "quantity",
      "unit",
      "dish_id",
      "responsible_participant_id",
    ],

    delete_shopping_item: ["id"],

    group_shopping_items: [
      "name",
      "item_ids",
    ],

    ungroup_shopping_items: [
      "item_ids",
    ],
  };

  const payload = body.payload ?? {};

  if (
    typeof payload !== "object" ||
    Array.isArray(payload)
  ) {
    return respond({
      error: "Invalid payload",
    }, 400);
  }

  for (const key of Object.keys(payload)) {
    if (!allowedFields[body.action].includes(key)) {
      return respond({
        error: "Field cannot be edited",
      }, 400);
    }
  }

  if (body.action === "get_shopping") {
    const participantId =
      payload.participant_id ?? null;

    if (
      participantId !== null &&
      (
        typeof participantId !== "string" ||
        !uuidPattern.test(participantId)
      )
    ) {
      return respond({
        error: "Invalid participant ID",
      }, 400);
    }
  }

  const sendsAssignment = ["add_dish", "update_dish", "add_shopping_item", "update_shopping_item"]
    .includes(body.action);
  const { data, error } =
    body.action === "get_shopping"
      ? await supabase.rpc(
          "get_hulyai_shopping",
          {
            p_profile_id: profileId,
            p_event_id: eventId,
            p_participant_id:
              payload.participant_id ?? null,
          },
        )
      : await supabase.rpc(
          sendsAssignment ? "hulyai_planning_with_ping" : "manage_hulyai_planning",
          {
            p_profile_id: profileId,
            p_event_id: eventId,
            p_action: body.action,
            p_payload: payload,
          },
        );

  if (error) {
    if (error.message === "Forbidden") {
      return respond({
        error: "Forbidden",
      }, 403);
    }

    if (
      [
        "Event unavailable",
        "Dish unavailable",
        "Participant unavailable",
        "Shopping item unavailable",
      ].includes(error.message)
    ) {
      return respond({
        error: error.message,
      }, 404);
    }

    if (
      [
        "Dish contains purchased items",
        "Shopping item already purchased",
      ].includes(error.message)
    ) {
      return respond({
        error: error.message,
      }, 409);
    }

    if (
      [
        "Invalid payload",
        "Invalid payload value",
        "Invalid resource ID",
        "Invalid name",
        "Invalid unit",
        "Invalid quantity",
        "Invalid item list",
        "Select at least two items",
        "Unknown planning action",
      ].includes(error.message)
    ) {
      return respond({
        error: error.message,
      }, 400);
    }

    return respond({
      error: "Planning operation failed",
    }, 500);
  }

  if (sendsAssignment && data?.ping && typeof data.data?.name === "string") {
    await sendAssignmentPing(data.ping, eventId, body.action, data.data.name);
  }

  return respond({
    success: true,
    data: sendsAssignment ? data?.data : data,
  }, [
    "add_dish",
    "add_shopping_item",
  ].includes(body.action) ? 201 : 200);
}

// ==========================================
// FINANCIAL ENGINE
// ==========================================
if (["get_finance", "get_finance_history", "add_expense", "update_expense", "void_expense", "add_settlement", "void_settlement"].includes(body.action)) {
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  if (typeof body.event_id !== "string" || !uuid.test(body.event_id)) return respond({error:"Invalid event ID"},400);
  const payload = body.payload ?? {};
  if (typeof payload !== "object" || Array.isArray(payload)) return respond({error:"Invalid payload"},400);
  const fields = ["title","amount_cents","paid_by_participant_id","expense_date","comment","split_mode","participant_ids","shares","item_ids","request_id"];
  const allowed: Record<string,string[]> = {get_finance:[],get_finance_history:["id"],add_expense:fields,update_expense:[...fields,"id","revision"],void_expense:["id","revision","request_id"],add_settlement:["from_participant_id","to_participant_id","amount_cents","request_id"],void_settlement:["id","request_id"]};
  if (Object.keys(payload).some(k=>!allowed[body.action].includes(k))) return respond({error:"Invalid payload"},400);
  const {data,error}=await supabase.rpc("manage_hulyai_finance",{p_profile_id:profileId,p_event_id:body.event_id,p_action:body.action,p_payload:payload});
  if(error){
    const m=error.message;
    if(m==="Forbidden") return respond({error:m},403);
    if(["Event unavailable","Record unavailable","Participant unavailable"].includes(m)) return respond({error:m},404);
    if(["Record changed","Request ID already used","Invalid or purchased items"].includes(m)) return respond({error:m},409);
    if(m.startsWith("Invalid ")||m==="Shares do not match amount"||m==="Unknown finance action") return respond({error:m},400);
    return respond({error:"Finance operation failed"},500);
  }
  return respond({success:true,data},["add_expense","add_settlement"].includes(body.action)?201:200);
}

// ==========================================
// INVITATION MANAGEMENT
// ==========================================
if (["get_invitation_link", "get_invitation_settings", "update_invitation", "rotate_invitation", "leave_event"].includes(body.action)) {
  const eventId = body.event_id;
  const payload = body.payload ?? {};
  if (typeof eventId !== "string" || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(eventId) || typeof payload !== "object" || Array.isArray(payload)) return respond({error:"Invalid payload"},400);
  const {data,error} = await supabase.rpc("manage_hulyai_invitations", {p_profile_id:profileId,p_event_id:eventId,p_action:body.action,p_payload:payload});
  if (error) {
    const status = ({"Forbidden":403,"Event unavailable":404,"Transfer ownership first":409,"Invalid payload":400,"Unknown invitation action":400} as Record<string,number>)[error.message];
    return respond({error:status ? error.message : "Invitation operation failed"},status ?? 500);
  }
  return respond({success:true,data});
}
// ==========================================
// INDEPENDENT SHOPPING STATUS
// ==========================================

if (body.action === "set_shopping_status") {
  const eventId = body.event_id;
  const payload = body.payload ?? {};
  const itemIds = payload.item_ids;
  const isBought = payload.is_bought;

  const uuidPattern =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

  if (
    typeof eventId !== "string" ||
    !uuidPattern.test(eventId) ||
    !Array.isArray(itemIds) ||
    itemIds.length === 0 ||
    itemIds.length > 500 ||
    itemIds.some(
      id => typeof id !== "string" ||
            !uuidPattern.test(id)
    ) ||
    typeof isBought !== "boolean"
  ) {
    return respond({
      error: "Invalid payload",
    }, 400);
  }

  const { data, error } = await supabase.rpc(
    "set_hulyai_shopping_status",
    {
      p_profile_id: profileId,
      p_event_id: eventId,
      p_item_ids: itemIds,
      p_is_bought: isBought,
    }
  );

  if (error) {
    if (error.message === "Access denied") {
      return respond({
        error: "Access denied",
      }, 403);
    }

    if (error.message === "Event not found") {
      return respond({
        error: "Event not found",
      }, 404);
    }

    if (
      error.message === "Invalid payload" ||
      error.message === "Invalid shopping items"
    ) {
      return respond({
        error: error.message,
      }, 400);
    }

    return respond({
      error: "Could not update shopping status",
    }, 500);
  }

  return respond({
    success: true,
    data,
  });
}
    return respond({ error: "Unknown action" }, 400);

  } catch {
    return respond({ error: "Invalid request" }, 400);
  }
});
