

import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin":
    "https://akvasnevska.github.io",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const encoder = new TextEncoder();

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

async function hmac(
  key: Uint8Array,
  message: string,
): Promise<Uint8Array> {
  const cryptoKey = await crypto.subtle.importKey(
    "raw",
    key,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );

  return new Uint8Array(
    await crypto.subtle.sign(
      "HMAC",
      cryptoKey,
      encoder.encode(message),
    ),
  );
}

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;

  let difference = 0;

  for (let i = 0; i < a.length; i++) {
    difference |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }

  return difference === 0;
}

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
    const botToken = Deno.env.get("TELEGRAM_BOT_TOKEN");

    if (!botToken) {
      return respond({ error: "Server configuration error" }, 500);
    }

    const { initData } = await req.json();

    if (
      typeof initData !== "string" ||
      !initData ||
      initData.length > 16384
    ) {
      return respond({ error: "Invalid Telegram data" }, 400);
    }

    const params = new URLSearchParams(initData);
    const receivedHash = params.get("hash");

    if (!receivedHash || !/^[a-f0-9]{64}$/.test(receivedHash)) {
      return respond({ error: "Invalid signature" }, 401);
    }

    const seen = new Set<string>();

    for (const key of params.keys()) {
      if (seen.has(key)) {
        return respond({ error: "Invalid Telegram data" }, 400);
      }
      seen.add(key);
    }

    params.delete("hash");

    const dataCheckString = Array.from(params.entries())
      .sort(([a], [b]) => a < b ? -1 : a > b ? 1 : 0)
      .map(([key, value]) => `${key}=${value}`)
      .join("\n");

    const secretKey = await hmac(
      encoder.encode("WebAppData"),
      botToken,
    );

    const calculatedHash = Array.from(
      await hmac(secretKey, dataCheckString),
    )
      .map((byte) => byte.toString(16).padStart(2, "0"))
      .join("");

    if (!safeEqual(calculatedHash, receivedHash)) {
      return respond({ error: "Invalid signature" }, 401);
    }

    const authDate = Number(params.get("auth_date"));
    const now = Math.floor(Date.now() / 1000);

    if (
      !Number.isSafeInteger(authDate) ||
      authDate <= 0 ||
      authDate > now + 30 ||
      now - authDate > 300
    ) {
      return respond({ error: "Telegram session expired" }, 401);
    }

    const userData = params.get("user");

    if (!userData) {
      return respond({ error: "Telegram user missing" }, 401);
    }

    const user = JSON.parse(userData);

    if (!Number.isSafeInteger(user.id) || user.id <= 0) {
      return respond({ error: "Invalid Telegram user" }, 401);
    }

    
const supabaseUrl = Deno.env.get("SUPABASE_URL");
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

if (!supabaseUrl || !serviceKey) {
  return respond({ error: "Server configuration error" }, 500);
}

const supabase = createClient(supabaseUrl, serviceKey, {
  auth: {
    persistSession: false,
    autoRefreshToken: false,
  },
});

const { data: profile, error: profileError } = await supabase
  .from("profiles")
  .upsert({
    telegram_id: user.id,
    first_name: user.first_name || "Користувач",
    username: user.username || null,
    avatar_url: user.photo_url || null,
  }, {
    onConflict: "telegram_id",
  })
  .select("id, telegram_id, first_name, username, avatar_url")
  .single();

if (profileError || !profile) {
  console.error("PROFILE_UPSERT_FAILED", {
    code: profileError?.code,
    message: profileError?.message,
    details: profileError?.details,
    hint: profileError?.hint,
    profileMissing: !profile,
  });

  return respond({
    error: "Could not create profile",
  }, 500);
}

const randomBytes = crypto.getRandomValues(new Uint8Array(32));

const sessionToken = Array.from(randomBytes)
  .map(byte => byte.toString(16).padStart(2, "0"))
  .join("");

const hashBuffer = await crypto.subtle.digest(
  "SHA-256",
  encoder.encode(sessionToken),
);

const tokenHash = Array.from(new Uint8Array(hashBuffer))
  .map(byte => byte.toString(16).padStart(2, "0"))
  .join("");

const expiresAt = new Date(
  Date.now() + 24 * 60 * 60 * 1000
).toISOString();

const { error: sessionError } = await supabase
  .from("app_sessions")
  .insert({
    profile_id: profile.id,
    token_hash: tokenHash,
    expires_at: expiresAt,
  });

if (sessionError) {
  return respond({ error: "Could not create session" }, 500);
}

return respond({
  verified: true,
  session_token: sessionToken,
  expires_at: expiresAt,
  profile,
});


  } catch {
    return respond({ error: "Invalid request" }, 400);
  }
});
