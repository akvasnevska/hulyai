# Тестування та приймання

## Правила
Власниця запускає SQL/деплой/Telegram tests. Асистент не заявляє live success без доказу. SQL tests у transaction rollback, без руйнування production data. Syntax parse ≠ runtime ≠ typecheck ≠ security audit. Після кожного етапу інтерактивний checklist, окремо регресія. Назви TEST_/AUDIT_ з номером; не переписувати міграції.

## Історія доказів
- Fake Telegram signature / fake token → 401 за повідомленнями; реальна auth після service_role fix працює.
- 012.2 events tests пройдені після fix ambiguous profiles FK; 012.3 22/24 спочатку, old events/participants пізніше підтверджені; реальні role tests pending.
- 009 audits reported true; тимчасова регресія participants/dishes зникла, причина не доведена.
- TEST_010 SQL наявний: idempotency, rounding 1001, legacy purchase link, forbidden void, inactive manual edit, settlement zero-sum, void unbuy, history count 3; rollback. Власниця повідомила success/no rows, не повторено тут. Не покриває нову незалежну shopping semantics.
- TEST_011 SQL наявний: preview/accept, disable, member cannot rotate, rotate invalidates old link, leave, owner cannot leave; rollback. Повідомлено pass.
- 012.4.4 21/21, 012.4.5 19/19 підтверджено власницею. 012.5.1 syntax parse 0 повторено в аудиті; live tests підтверджено власницею 2026-12-11: 23/23 PASS.

## TEST_012_05_1 — 23/23 PASS (2026-12-11)
- [x] Вкладка витрат відкривається
- [x] Назва, сума, платник, дата, коментар
- [x] Default payer — поточний користувач
- [x] Збереження витрати
- [x] Оновлення total
- [x] Equal active
- [x] Selected equal
- [x] Manual shares
- [x] Некоректна сума блокується
- [x] 100 zł на трьох без втрати копійки
- [x] Перегляд часток
- [x] Редагування назви/суми
- [x] Редагування платника/дати/коментаря
- [x] Редагування розподілу
- [x] Закриття без save
- [x] Void confirmation
- [x] Void залишається в історії
- [x] Void не входить у total
- [x] Persistence після restart
- [x] Кошик незалежний
- [x] Меню/учасники regression
- [x] Ізоляція подій
- [x] Мобільна форма

## Майбутні перевірки (не виконано)
012.5.2: zero-sum, positive/negative, cents, inactive balances, no expenses, void, routes sum. 012.5.3: partial/arbitrary/overpayment, same participant rejection, date, cancellation, permissions, new expense after settlement, total unchanged. 012.6: pending/maybe/declined/accepted, disabled/rotated link, leave/restore, owner restriction. 012.7: stale response, offline/network failure, retry same request, session expiry, concurrent revisions. 012.8: owner/coorg/member/manual/inactive, cross-event UUID, unauthorized actions, two real Telegram accounts. 013: RLS/grants/secret exposure, session replay, rate limits, privacy/backups. Це тестові напрямки, не заяви про реалізацію.

## Відомі інциденти
Auth could not create profile → 012 service_role grant fix. White screen leftover realtime closing → виправлено. Could not load participants → explicit profile FK. Додавання страв/видимість старих учасників тимчасово не працювали → повторний тест успішний, причина невідома. Надто широка форма → 012.4.2. Manual grouping не працювало → видалено UI за рішенням. Кружечки були навмисно неактивні 012.4.4 → 012.4.5 pass. Не переносити закриті інциденти в список активних багів без повторного відтворення.

UX-001: + Страва перекриває підпис; UX-002: автоматичні кольори учасників; UX-003: фінансовий UI не узгоджений; UX-004: різкі переходи при зміні статусу. Перші три перевірити у 012.5.2, четвертий у 012.7. Це не FAIL функціонального чекліста.

## TEST_UI_SPRINT_002 — кандидат 2026-12-11

| Задача | Результат ізольованої перевірки |
|---|---|
| UI-005 | У мобільному Chromium вибір Dobbelspel зберігся. Відкрита подія показала правила про три подарунки до 25 zł кожен. |
| UI-006 | У мобільному Chromium створили страву з варіантом «Хтось», призначили й зняли відповідального, додали інгредієнт. Чинний planning RPC прийняв `null` і відхилив призначення учасника іншої події. |
| UI-007 | У мобільному Chromium перевірили створення з посиланням, відкриття через імітацію Telegram, редагування, повтор після помилки, вимкнення прев’ю, fallback, повторне відкриття події та видалення. Активний учасник бачить картку без керування. |
| SQL 016 | PostgreSQL 17.5 (PGlite) з реконструкцією схеми та чинними RPC створення і планування. SQL-тест під `service_role` перевірив транзакційне створення, відкат при помилці, старі RPC, ліміт одного запису, права доступу і каскадне видалення. |
| Edge Function | Deno typecheck і п’ять тестів нормалізації URL, DNS-адрес, метаданих, перенаправлень і fallback. Окремий локальний HTTPS-тест підтвердив підключення до заданої IP-адреси, перевірку імені сертифіката й правильний Host. Інтеграційний тест запускав обробник API з ізольованим PostgreSQL, адаптером Supabase та синтетичними сесіями й метаданими. |

Відтворювані перевірки:

- `deno check supabase/functions/hulyai-api/index.ts`
- `deno test supabase/functions/hulyai-api/event-link_test.ts`
- На ізольованій БД зі схемою проєкту і міграціями 014–016 виконай `supabase/tests/TEST_016_event_links.sql`. Скрипт використовує синтетичні дані та завершується відкатом.

Після дозволу й релізу перевірити в Telegram WebView створення з посиланням і без нього, відкриття відомої HTTPS-сторінки з текстовими метаданими, fallback, редагування та видалення під власником і перегляд під учасником. Ізольована перевірка використала мобільний Chromium з імітацією Telegram. Hosted Supabase Edge і реальний Telegram WebView потребують smoke test релізу.

### Production smoke test (2026-12-11)

- GitHub Pages віддає HTML з релізного коміту. У Supabase перевірено реєстрацію 016, RLS, ліміт одного посилання на подію та доступ до RPC для `service_role`.
- Hosted API відхилив HTTP URL, атомарно створив тестову подію з Dobbelspel і зберіг власну назву посилання. Редагування й вимкнення прев’ю збереглися, а за відсутності метаданих збереглося саме посилання.
- Після виправлення TLS на hosted runtime API отримав метадані з `example.com` і `www.gov.uk`. Сім Deno-тестів пройшли локально, включно з фрагментованою HTTP/1.1-відповіддю та перенаправленням.
- Перевірку в реальному Telegram WebView ще не виконано.

## TEST_017 — персональні запрошення й чат вечірки

- `supabase/tests/TEST_017_telegram_event_chat.sql` під `service_role` на ізольованому PostgreSQL. Перевіряє прийняття цільовим профілем, збереження призначеної страви, одноразове підключення чату, відмову сторонньому користувачеві, строк дії підключення, повторне збереження, самопризначення та від’єднання.
- `deno test supabase/functions/hulyai-api/telegram-ping_test.ts` перевіряє згадку, текст і перехід до відповідної вкладки. Перевірка вебхука з підставними запитами покриває секрет, групову команду й відхилення приватних оновлень.
- Після дозволу на реліз у Telegram перевірити підключення тестової групи, відправлення підготовленого запрошення, прив’язку гостя та появу одного повідомлення з клікабельною згадкою. Повторити після від’єднання групи і переконатися, що нового повідомлення немає.

Ізольовані перевірки 016 і 017, типізація обох серверних функцій та 8 тестів Deno пройшли. У мобільному Chromium з підставним Telegram перевірено підключення групи, чернетку на потрібне @ім’я, відмову іншому профілю, прийняття зі збереженням призначення, один виклик відправлення пінгу, перехід до меню й від’єднання чату.
