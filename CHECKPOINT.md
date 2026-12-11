# Контрольна точка — 2026-12-11

**Sprint 000: аудит і документація. Розробка призупинена.** Останній підтверджений baseline 012.4.5 (19/19). Кандидат 012.5.1 створений, синтаксис перевірено повторно (0 parse diagnostics), deploy/live test не підтверджені. Попередній PROJECT_STATE.md узгоджується з цією точкою, але не замінює source.

## Конкретний наступний крок після Sprint 000
1. Завершити setup Project: завантажити 11 Markdown у спільні джерела, PROJECT_INSTRUCTIONS.md використати як глобальні інструкції (вручну). Не створено чати/не змінено налаштування автоматично.
2. Перевірити, що актуальний GitHub index.html відповідає останньому тестованому baseline або вже розгорнутому кандидату. Зберегти актуальний export Edge Functions і schema/migrations; не підміняти deployed API локальним API-011, бо він не містить 013 patch.
3. Якщо 012.5.1 ще не розгорнуто — замінити index.html повним кандидатом через GitHub browser. За попереднім планом SQL/API не змінювати для цього етапу; спершу звірити фактичний deployed API.
4. Виконати TEST_012_05_1 (23 пункти) у TESTING.md. При помилці зафіксувати точний сценарій/скриншот/response без секретів; не переходити далі до виправлення.
5. Лише після pass — 012.5.2 balances; потім 012.5.3 settlements. Перед settlement UI звірити дату/права, перед зміною inactive policy отримати рішення власниці.

## Джерела та межі аудиту
Доступна історія поточного чату, резюме старіших етапів, дві короткі project conversations (організація/айдентика), PROJECT_STATE.md, локальні HTML/API/SQL/CSV. Прямо прочитані актуальний candidate (ключові секції), API-011 (контракти), SQL 010/011, обидва TEST SQL, CSV первинної схеми. Не здійснено повного построкового review всіх старих HTML/API, скриншоти не переглянуті в цьому аудиті, оригінали всіх ранніх чатів/міграцій відсутні. Не перевірено live GitHub/Supabase/Telegram. Ранні факти позначені як історія, не незалежна верифікація. Аудит максимально деталізує доступні підтверджені відомості, але не є повним security review.

## Невирішені питання
Inactive participants on add_expense, settlement actual date and void rights, legacy links, deployed API export, current schema/grants, real multiuser tests, final brand identity. Див. DECISIONS/ROADMAP. Не прийнято нових продуктових або архітектурних рішень.

## Знімок файлів (SHA256 для ідентифікації, не доказ deploy)
- `hulyai-012.4.5/index.html`: `2296908bb83796563d693e92af94242c49385a7deb0c4b64a79b2f1cac68467c`
- `hulyai-012.5.1/index.html`: `b4cc42653079012f81d3162708fc3f4d5c6b4564eef28905fee9e12370214c91`
- `hulyai-api-011.ts`: `69f1459b03c7ed3052781798a5c20be206213bb20a44adeaa4a42b10068653ea`
- `010_financial_engine.sql`: `64e6540dfd536b3d7c14749c4f06da9fb0aa5881606bc49e571e9f5cd44d0f0a`
- `011_invitation_management.sql`: `91fbed4278800dcd8b9a689ec1be563353716c9268d676a29c3dfe159b0e33d0`
- `PROJECT_STATE.md`: `bb565bc18ca9596ae7f306289fc0086e28a829d292cc9847ac170a48e75ff572`

## Live-звірка Sprint 000 — 2026-12-11
- GitHub і Supabase підключені; читання перевірено.
- GitHub main index.html: blob `6a3ab2c0342a3effc74bc79b4707a2f8426141fd`, title 012.4.2, містить set_shopping_status, add_expense, get_finance. Номер у title не доводить версію; точна відповідність кандидату та live Telegram не перевірені.
- Supabase hulyai: 13 public tables, RLS увімкнено на всіх; це не повний аудит прав. Edge Functions hulyai-api v12 (містить set_shopping_status), telegram-auth v3. Обидва index.ts у supabase/functions звірені з deployed source, точна текстова відповідність.
- Реєстр Supabase migrations порожній; історичні SQL не відновлено, повний schema snapshot ще потрібен.
- Наступний крок: звірити HTML з кандидатом 012.5.1 та виконати TEST_012_05_1; не переходити до балансів до pass. Жодних змін БД або deploy у цій звірці.

- Збережено `supabase/snapshots/2026-12-11-public-schema.json`: 13 таблиць, 106 колонок, 61 constraint, 37 індексів, 18 функцій, 2 тригери, ACL, RLS, extensions. Це каталог public, не pg_dump і не міграція; дані рядків не експортовано. Повне відновлення БД не перевірено.

## Завершальна звірка Sprint 000
- Git blob main/index.html `6a3ab2c0342a3effc74bc79b4707a2f8426141fd` точно збігається з локальним 012.5.1 (SHA256 b4cc42653079012f81d3162708fc3f4d5c6b4564eef28905fee9e12370214c91). Title 012.4.2 застарілий. Telegram live test ще не підтверджено; повторний upload не потрібен.
- SQL reconstruction candidate: `supabase/snapshots/2026-12-11-public-schema.reconstruction.sql`. Не запускати на production; restore не тестовано, platform default ACL та повні параметри sequence не відтворено.
- Оригінальні SQL 010/011 та TEST 010/011 зібрано в локальний ZIP; решта історичних міграцій відсутні, не вигадувати.
- Наступний інженерський чат: перевірити актуальний main та deployed API, виконати TEST_012_05_1; після pass перейти до 012.5.2.

## Приймання 012.5.1 — 2026-12-11 (актуальна точка)
Sprint 000 завершено. Main index.html blob `6a3ab2c0342a3effc74bc79b4707a2f8426141fd` звірено; deployed API v12/Auth v3 ACTIVE. Власниця підтвердила TEST_012_05_1: 23/23 PASS, 0 FAIL. Наступний етап 012.5.2: balances + UX-001/002/003; UX-004 на 012.7. Див. D24. Немає змін HTML/SQL/API. Multiuser/security та невирішені фінансові політики залишаються відкритими.

## 012.5.2 — candidate
Frontend balances from get_finance, integer-cent suggested transfers, UX-001 layout, UX-002 stable UUID-based palette (collisions possible), UX-003 expense cards. Six algorithm cases passed; JSX syntax and Telegram runtime not yet verified. No backend changes. Merge/deploy and TEST_012_05_2 pending.

## 012.5.2.1 — candidate
Owner live test blocked: expense save action hidden behind bottom navigation. Portal to document.body, viewport-constrained flex modal, independently scrolling fields and fixed save action within modal. No financial logic or backend changes. Syntax and live keyboard/layout verification pending; TEST_012_05_2 paused.

## 012.5.2.2 — candidate
Owner TEST_012_05_2_1: 7/8 PASS; FAIL scrolling long form on phone. Save/create/edit work. Move scrolling from fieldset to dedicated flex-1 min-h-0 div with touch pan-y and iOS momentum scrolling; keep save outside. Root cause hypothesis, JSX parser and live verification pending. No backend changes. Main balance test remains paused.

## 012.5.2.3 — погоджений scope
TEST_012_05_2_2 3/3 PASS. TEST_012_05_2: 5 PASS, 4 FAIL, 21 untested; власниця уточнила, що витрати створювалися до вступу інших гостей, тому інверсія балансу не підтверджена як дефект. Void button не працює. D25 погоджено: dynamic all always, selected checkboxes, manual, legacy fixed. Діагностика та реалізація pending; production DB не змінено. 012.5.3 заблоковано.

## 012.5.2.3 — draft candidate
SQL 014 and frontend committed. D25 simplified: no automatic action on exit; existing split members retained on expansion. 2000 arithmetic model cases passed; SQL/JSX runtime and isolated database tests pending. No production changes. Do not merge before verification. Reconcile PR #6 acceptance documentation.

## Neon QA 012.5.2.3 — 2026-12-11
Neon free_v3 project rough-pine-26384316, isolated synthetic data, 13 matching public tables and 61 constraints; SQL 014 applied successfully in 8 statements. PASS: all join 1→2→3 (20000 cents), round-off (6667+6667+6666), repeated join idempotence, guest add, fixed equal/manual unchanged, revision/history, update 20001, server void and history, balances zero sum, inactive split preserved. Important: Neon is PostgreSQL-only approximation; Supabase grants/RLS and Telegram WebView not covered. UI inactive-share visibility patched, pending live verification. Production and main untouched. Existing app link can be used independently of financial update. Release needs owner authorization for merge and production migration.

## 012.5.2.3 — production release and owner acceptance (2026-12-11)
SQL 014 `014_dynamic_expense_split` successfully applied to production Supabase, migration version `20261211140215`; split_mode supports all/equal/manual. Server grants verified: relevant finance functions service_role EXECUTE only (not anon/authenticated); no Edge Function deployment. GitHub PR #7 merged into main, commit `f28e18a31c9d33051d6a6bd107fb95b1a461f20b`; index.html main title 012.5.2.3 verified. GitHub Actions API did not return a Pages deployment run; owner confirmed Telegram live smoke test TEST_012_05_2_3: new UI PASS, expenses PASS, void PASS (3/3). Release accepted for initial use; broader 012.5.2 regression, multiuser/security/full launch audit remain unverified. Do not equate 3/3 smoke test with complete MVP acceptance. Future fixes should use separate branches/PRs; no new scope agreed.

## UI Sprint 001 A — candidate (2026-12-11)
UI-001/002 implemented on branch ui/sprint-001-a from merged PR #8. Countdown copy simplified, event list format badge removed, smaller currency above title. Only two HTML lines changed; finance/API/SQL untouched. Static diff verified; JSX parser and Telegram runtime pending. Merge/deploy requires owner approval. UI-003 separate after acceptance; UI-004 deferred.

## UI Sprint 001 B — draft candidate
UI-003: optional type-specific presets/custom details, guest invitation card, organizer editor; atomic creation via SQL 015 and API with legacy fallback. 27 helper round-trip cases passed (representative gift options); SQL execution, full JSX/TS parsing, permissions and Telegram runtime pending. No production changes. Do not merge/deploy before QA and owner approval. UI-001 A owner 7/7 PASS recorded separately in PR #10.

## UI-003 — isolated SQL QA
Neon synthetic environment: copied exact deployed base create_hulyai_event definition, applied SQL 015 function and grants in transaction. PASS full/custom details, owner membership, empty details, invalid date rollback, legacy create, explicit no_gifts, invalid key rejection, anon/authenticated denied EXECUTE and service_role granted. No production writes. Neon is not Supabase runtime; full JSX/TS, API integration, mobile scrolling and live regression pending. PR #11 remains draft.

## UI-003 — release candidate QA
GitHub Actions run 48805974085: full JSX/TypeScript syntax PASS. Mock create_event handler 11/11 PASS; helper round-trip 27/27 PASS; isolated SQL QA passed. Creation modal scroll body and persistent footer implemented. UI-001 A owner live 7/7 PASS. Await owner approval for SQL 015 → Edge API → frontend merge/deploy. Live Telegram, real API integration and finance/cart regression remain pending; not full MVP acceptance.

## UI Sprint 002 — кандидат на реліз (2026-12-11)

Гілка `ui/sprint-002` містить UI-005/006 з коміту `9c514f7` та реалізацію UI-007. Перевірено GitHub main і production Supabase у режимі читання. Розгорнута `hulyai-api` v13 збігалася з вихідним кодом до UI-007. У production зареєстровано 014 і 015. Міграція 016 пройшла тест на ізольованому PostgreSQL 17.5. Результати перевірки трьох задач описані в `TESTING.md`. Runtime-перевірку hosted Supabase і Telegram WebView заплановано після релізу.

Після окремого дозволу власниці застосувати `supabase/migrations/016_event_links.sql`, розгорнути пакет `hulyai-api` з `index.ts` та `event-link.ts` зі збереженням чинного `verify_jwt=false`, потім злити PR для публікації frontend. Після публікації виконати smoke test із `TESTING.md`.

## UI Sprint 002 — production release (2026-12-11)

PR #13 злито комітом `235b09db1d898fa14017168b0b1044e8f187a000`. Supabase зареєстрував міграцію 016 як `20261211192731`. HTML, який віддає GitHub Pages, збігається з релізним комітом. Hosted `hulyai-api` v17 використовує нативний TLS для прев’ю, оскільки реалізація `node:https` у hosted runtime не передавала потрібне ім’я сервера при підключенні до IP. Production API отримав текстові метадані з двох публічних HTTPS-сторінок. Реальний Telegram WebView очікує перевірки власницею.
