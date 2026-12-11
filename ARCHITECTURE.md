# Архітектура та джерела

## Стек і розгортання
GitHub: https://github.com/akvasnevska/hulyai/tree/main ; Pages: https://akvasnevska.github.io/hulyai/ ; бот @hulyai_bot ; https://t.me/hulyai_bot/app ; Supabase project hbiwjnjwvnzmmcmkirje. Single index.html, React 18 UMD, ReactDOM, Babel standalone JSX у браузері, Tailwind CDN, Lucide CDN, Telegram WebApp JS. Системний шрифт. Edge Functions Deno/TypeScript, supabase-js@2, PostgreSQL. Немає підтвердженого локального build pipeline. CDN-версії частково не закріплені (ризик, не рішення про заміну).

```mermaid
flowchart TD
 T[Telegram WebApp] --> H[GitHub Pages index.html]
 H --> A[telegram-auth]
 A --> S[profiles + app_sessions]
 H -->|Bearer opaque token| B[hulyai-api]
 B --> S
 B --> R[RPC / service_role]
 R --> D[PostgreSQL]
```

За історією telegram-auth перевіряє HMAC initData, дублікати параметрів, auth_date 300s/майбутнє 30s, positive safe integer Telegram ID; upsert профілю, 32 random bytes hex, SHA256 hash, 24h expiry. Оригінал auth function не доступний для повторної перевірки. API-011 підтверджує Deno service client, CORS Pages, POST/OPTIONS, session validation. JWT legacy verification вимкнена за історією. Клієнт 012.5.1 зберігає token лише в пам'яті, fetch no-store, anon key для gateway, 401 очищує сесію. Не копіювати service_role/bot token. CORS не є авторизацією.

## Файли доступного знімка
- index.html (старіший, не актуальний baseline); hulyai-012.3/index.html; hulyai-012.4/index.html; hulyai-012.4.1–012.4.5/index.html; hulyai-012.5.1/index.html (кандидат).
- hulyai-api.ts, hulyai-api-010.ts, hulyai-api-011.ts (останній локальний повний API; НЕ містить set_shopping_status з 013, який власниця додала вручну).
- 010_financial_engine.sql, 010_finance_api_section.ts, 011_invitation_management.sql, TEST_010_financial_engine.sql, TEST_011_invitation_management.sql.
- Pasted text.txt / (1).txt — старі API; (2).txt — HTML; три CSV первинної схеми/constraints/RLS; 14 PNG скриншотів; PROJECT_STATE.md (попередній checkpoint).
- Не підтверджено, які саме файли зараз у GitHub; немає live dump, повних SQL 001–009/012/013 чи актуального повного API після ручного патчу. Не реконструювати їх як точні оригінали.

## Схема БД
Первинний CSV (до lockdown) + пізні зміни з історії; 010/011 перевірено за SQL. UUID PK id, якщо не зазначено інше. Позначення FK →. Не є актуальним DDL.

| Таблиця | Поля і зв'язки |
|---|---|
| profiles | id, telegram_id bigint unique (спочатку NOT NULL, пізніше nullable), first_name, username, avatar_url, created_at |
| events | id, invite_code unique, event_type default new_year, title, currency default PLN, date_time text, target_iso timestamptz, location, dress_code, theme, gift_concept default dobbelspel, created_by → profiles.telegram_id, created_at; owner_profile_id → profiles.id; invitation_message/template/enabled |
| event_participants | id, event_id → events cascade, telegram_id → profiles.telegram_id SET NULL, display_name, weight default 1, color_id mint, note, created_at; profile_id → profiles, role, is_active, removed_at, removed_by_profile_id; partial unique event/profile та owner |
| dishes | id, event_id → events cascade, name, responsible_participant_id → event_participants SET NULL, created_at |
| shopping_items | id, event_id → events cascade, dish_id → dishes cascade nullable, responsible_participant_id → event_participants SET NULL, name, amount text default 1 шт, is_bought false, created_at; quantity numeric(14,3), unit, manual_group_id/name |
| expenses | id, event_id → events cascade, shopping_item_id unique → shopping_items SET NULL (legacy), title, amount numeric, paid_by_participant_id → event_participants cascade, created_at; author_profile_id, expense_date date, comment, split_mode equal/manual, voided_at, revision default 1 |
| expense_splits | PK(expense_id,participant_id), FK cascade, share_cents bigint >=0 |
| app_sessions | token_hash unique, profile FK, expires_at, revoked_at; точний повний DDL відсутній |
| event_invitations | event/profile unique, status pending/accepted/declined/maybe, timestamps; точний повний DDL відсутній |
| expense_items | shopping_item_id PK → shopping_items cascade, expense_id → expenses cascade |
| settlements | id, event_id, author_profile_id, from_participant_id, to_participant_id, amount_cents 1..1e9, created_at, voided_at; from != to; event/participant cascade; немає дати фактичного повернення |
| finance_history | id bigint identity, event_id, record_id, actor_profile_id, action, before_data/after_data jsonb, created_at |
| finance_requests | PK(event_id,profile_id,request_id), action,payload,result jsonb (action text) |

RLS первинного CSV false — історичний стан, не актуальний висновок. 001 за історією ввімкнув RLS і revoke; 010 SQL явно вмикає RLS для чотирьох нових таблиць, revoke public/anon/authenticated, grant service_role, sequence grant. 012 grants fix для семи початкових таблиць. 008 тригери захисту фізичного видалення та RSVP, active owner; 009 inactive role constraint. Актуальні constraints/grants перевірити live перед релізом.

## API контракт
POST /functions/v1/hulyai-api, body action + event_id + payload (не всі старі actions використовують payload), Authorization Bearer. Не вгадувати формат старих actions — читати API-011 та актуальний export.
- me/list_events/create_event/get_event/update_event/delete_event; create_hulyai_event RPC, owner/coorg edit, owner delete.
- preview_invitation/respond_invitation/list_invitations; preview/respond/join RPC; get_invitation_link/get_invitation_settings/update_invitation/rotate_invitation/leave_event → manage_hulyai_invitations.
- change_role/transfer_ownership; add_guest/update_participant/remove_participant/restore_participant/list_participants. PostgREST profiles:profiles!profile_id (avatar_url), profile_id потрібен UI.
- get_planning/add_dish/update_dish/delete_dish/add_shopping_item/update_shopping_item/delete_shopping_item/group_shopping_items/ungroup_shopping_items → manage_hulyai_planning; get_shopping → get_hulyai_shopping; set_shopping_status → set_hulyai_shopping_status (013, код у чаті, відсутній в API-011).
- get_finance/get_finance_history/add_expense/update_expense/void_expense/add_settlement/void_settlement → manage_hulyai_finance. get_finance повертає expenses (splits,item_ids), settlements, total_cents, balances. history потребує id. Mutations request_id UUID; expense update/void revision. API whitelist: title,amount_cents,paid_by_participant_id,expense_date,comment,split_mode,participant_ids,shares,item_ids,request_id; update + id/revision; settlement from_participant_id,to_participant_id,amount_cents,request_id; void settlement id/request_id. 403 Forbidden; 404 unavailable; 409 record changed/request reused/invalid purchased items; 400 invalid; 500 generic.

### Посилання на подію (016, кандидат)

- `create_event` приймає необов’язковий `link: { url, label?, preview_enabled? }`. При створенні з посиланням `create_hulyai_event_with_link` викликає RPC 015 та записує посилання в одній транзакції з подією, деталями й записом власника в учасниках. Запити без посилання використовують наявні RPC.
- `get_event` повертає `event.event_link` після перевірки активної участі. `set_event_link` приймає `event_id` і такий самий об’єкт або `link: null` для видалення. Право власника чи співорганізатора перевіряється в API та повторно в RPC під блокуванням.
- `event_links` має власний UUID, зовнішній ключ на подію з каскадним видаленням, RLS і доступ лише для `service_role`. Ліміт забезпечує `event_links_one_per_event`. Майбутня підтримка кількох посилань потребуватиме заміни цього обмеження, перевірки прав за тарифом, зміни контракту та інтерфейсу.
- Прев’ю отримує лише текстові метадані через HTTPS на стандартному порту з перевіркою DNS, підключенням до перевіреної публічної IPv4-адреси та перевіркою TLS-сертифіката домену. Ліміт складає 2 перенаправлення, 2,5 секунди й 128 КіБ HTML. Для кожного перенаправлення перевірки повторюються. Якщо запит не вдається, посилання зберігається без метаданих. У браузері картка не завантажує сторонні зображення або HTML.

## Залежності
Подія → membership → доступ до всіх модулів. Меню → ingredients → grouped shopping; фінанси → participants, currency, але не shopping у MVP. RSVP accepted → membership; inactive membership зберігає історію. Event lock у RPC серіалізує операції. Старі прямі event permission checks/write можуть мати race. Фінанси 010 ще містять legacy links, UI 012.5.1 надсилає item_ids: [].

## Перевірка знімка
012.5.1 JSX parse TypeScript: 0 diagnostics у цьому аудиті; це не runtime/typecheck. Пошук прямих supabase. викликів у кандидата не виявив (лише URL). Live deploy, Telegram, GitHub та Supabase не перевірялися.

## Персональні запрошення й чат вечірки (017)

- Власник і співорганізатор можуть видати персональне посилання на активного гостя, доданого вручну. Код має префікс `g` і діє 30 днів до прийняття. Якщо при додаванні вказано `@username`, до прийняття перевіряємо ім’я з підтвердженого Telegram-профілю. Після прийняття джерелом ідентичності є ID профілю. Якщо ім’я користувача змінилося, організатор може перевидати посилання з рядка гостя.
- Прийняття доповнює наявний запис `event_participants` під блокуванням події. ID запису, страви, покупки й фінансові частки за ним зберігаються. Повторне відкриття тим самим учасником безпечне. Інший учасник не може скористатися вже прийнятим посиланням. Якщо людина раніше вступила через загальне запрошення, персональний запис не об’єднується з нею автоматично.
- Власник готує підключення через `telegram_chat`. Telegram передає код `c…` з `startgroup` до функції `hulyai-telegram`. Функція перевіряє секрет вебхука, груповий контекст і через RPC звіряє Telegram ID відправника з актуальним власником. Код одноразовий і діє 15 хвилин. Підготовка дозволяє залишити чинний чат до успішного підключення нового.
- RPC для призначень повертає пінг після збереження нової відповідальності, якщо відомий Telegram ID адресата й під’єднано чат. Самопризначення та повторне збереження тієї самої відповідальності пінгів не створюють. Виконується одна обмежена в часі спроба відправлення. Збій Telegram не скасовує збереження. Кнопка в повідомленні відкриває меню чи кошик у межах звичайної перевірки доступу.
- Таблиці 017 мають RLS і права лише для `service_role`. Вони є внутрішніми для API. API не повертає токени налаштування необмеженому колу учасників.

### Порядок релізу 017

1. Застосувати міграцію 017. Зберегти чинний `TELEGRAM_BOT_TOKEN`. Якщо встановлено `HULYAI_TELEGRAM_WEBHOOK_SECRET`, він має пріоритет. Інакше функція використовує HMAC-SHA256 від фіксованого рядка `hulyai-telegram/webhook/v1`, де ключем є токен бота, а результат закодовано в hex. Повторно налаштувати вебхук, якщо обраний секрет змінюється.
2. Розгорнути `hulyai-telegram` з `verify_jwt=false`. Вхідні запити перевіряє сама функція за заголовком `X-Telegram-Bot-Api-Secret-Token`.
3. Перевірити `getWebhookInfo` перед налаштуванням. Якщо для @hulyai_bot уже є сторонній обробник, додати маршрутизацію групової команди до нього, перш ніж міняти адресу. Telegram приймає один URL вебхука на бота. Для нового вебхука `setWebhook` використовує URL функції `/functions/v1/hulyai-telegram`, той самий `secret_token` і `allowed_updates: ["message"]`.
4. Розгорнути `hulyai-api` з `index.ts`, `event-link.ts` та `telegram-ping.ts`, зберігши чинний режим перевірки сесій. Опублікувати інтерфейс і пройти перевірку в тестовій групі Telegram.
