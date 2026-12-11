import assert from "node:assert/strict";
import { assignmentMessage } from "./telegram-ping.ts";

Deno.test("assignment pin mentions the Telegram user and opens the corresponding event tab", () => {
  const who = { chat_id: -123456, telegram_id: 731, display_name: "Оля ✨" };
  const id = "40abc111-54a9-4c20-ac02-5c0dacfa3dc6";
  const dish = assignmentMessage(who, id, "update_dish", "Тірамісу <3");
  assert.equal(dish.chat_id, who.chat_id);
  assert.equal(dish.text, "Оля ✨ — тобі призначили страву «Тірамісу <3».");
  assert.deepEqual(dish.entities, [
    { type: "text_link", length: who.display_name.length, offset: 0, url: "tg://user?id=731" },
  ]);
  assert.equal(dish.reply_markup.inline_keyboard[0][0].url,
    "https://t.me/hulyai_bot/app?startapp=e40abc11154a94c20ac025c0dacfa3dc6_menu");
  const shopping = assignmentMessage(who, id, "add_shopping_item", "Ягоди");
  assert.equal(shopping.reply_markup.inline_keyboard[0][0].text, "Відкрити кошик");
  assert.match(shopping.reply_markup.inline_keyboard[0][0].url, /_shopping$/);
});
