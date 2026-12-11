import { createClient } from "npm:@supabase/supabase-js@2";
import { createHmac, timingSafeEqual } from "node:crypto";

type IncomingMessage = {
  text?: unknown;
  chat?: { id?: number; type?: string; title?: string };
  from?: { id?: number; is_bot?: boolean };
};

const encoder = new TextEncoder();
const botToken = Deno.env.get("TELEGRAM_BOT_TOKEN");
const secret = encoder.encode(
  Deno.env.get("HULYAI_TELEGRAM_WEBHOOK_SECRET") ||
    (botToken ? createHmac("sha256", botToken).update("hulyai-telegram/webhook/v1").digest("hex") : ""),
);
const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false, autoRefreshToken: false },
});

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response(null, { status: 405 });
  const supplied = encoder.encode(req.headers.get("X-Telegram-Bot-Api-Secret-Token") ?? "");
  if (!secret.length || supplied.length !== secret.length || !timingSafeEqual(supplied, secret)) {
    return new Response(null, { status: 403 });
  }

  let message: IncomingMessage | undefined;
  try {
    message = (await req.json())?.message;
  } catch {
    return new Response(null, { status: 400 });
  }

  const chat = message?.chat;
  const from = message?.from;
  const code = typeof message?.text === "string"
    ? /^\/start(?:@hulyai_bot)? (c[a-f0-9]{32})$/i.exec(message.text)?.[1]
    : undefined;
  if (!chat || !from || !code || !["group", "supergroup"].includes(chat.type ?? "") ||
    !Number.isSafeInteger(chat.id) || chat.id! >= 0 ||
    !Number.isSafeInteger(from.id) || from.id! <= 0 || from.is_bot) {
    return new Response(null, { status: 200 });
  }

  const { error } = await supabase.rpc("connect_hulyai_telegram_chat", {
    p_code: code.toLowerCase(), p_telegram_id: from.id,
    p_chat_id: chat.id, p_chat_title: chat.title ?? null,
  });
  return new Response(null, { status: error ? 503 : 200 });
});
