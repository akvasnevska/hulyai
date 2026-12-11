type Assignment = {
  chat_id: number;
  telegram_id: number;
  display_name: string;
};

export function assignmentMessage(ping: Assignment, eventId: string, action: string, name: string) {
  const dish = action.endsWith("_dish");
  const tab = dish ? "menu" : "shopping";
  const label = ping.display_name;
  return {
    chat_id: ping.chat_id,
    text: label + " — тобі призначили " + (dish ? "страву" : "покупку") + " «" + name + "».",
    entities: [{ type: "text_link", offset: 0, length: label.length, url: "tg://user?id=" + ping.telegram_id }],
    reply_markup: {
      inline_keyboard: [[{
        text: dish ? "Відкрити меню" : "Відкрити кошик",
        url: "https://t.me/hulyai_bot/app?startapp=e" + eventId.replaceAll("-", "") + "_" + tab,
      }]],
    },
  };
}

export async function sendAssignmentPing(ping: Assignment, eventId: string, action: string, name: string) {
  const token = Deno.env.get("TELEGRAM_BOT_TOKEN");
  if (!token) return;
  try {
    const response = await fetch("https://api.telegram.org/bot" + token + "/sendMessage", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(assignmentMessage(ping, eventId, action, name)),
      signal: AbortSignal.timeout(2500),
    });
    if (!response.ok) console.warn("Telegram assignment notification failed", response.status);
    await response.body?.cancel();
  } catch {
    // A Telegram timeout must not turn a committed assignment into a failed save.
    console.warn("Telegram assignment notification unavailable");
  }
}
