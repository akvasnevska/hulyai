# Історія змін

Реконструкція з доступної історії; точні дати/commit hashes не відомі. SQL та frontend мають різні namespace.

| Версія | Зміни |
|---|---|
| 001_lockdown_database | RLS/revoke семи таблиць, direct browser access закрито |
| 002_profiles_roles_sessions | очистка за дозволом, nullable Telegram ID, roles/profile/owner, sessions |
| 003_create_event | atomic create RPC |
| 004_join_event | join RPC |
| 005_invitations_rsvp | invitation table/settings |
| 006_invitation_response_logic | preview/respond/accepted join |
| 007_participant_management | role/ownership RPC |
| 008_participant_lifecycle | inactive/restore/manual guests, protect history |
| 009_event_planning | structured quantity, auto/manual grouping, planning RPC |
| 010_financial_engine | cents, splits, expense_items, settlements, history, idempotency, revisions |
| 011_invitation_management | settings/link rotation/leave |
| 012_fix_service_role_permissions | service_role grants, auth fix |
| 013_independent_shopping_status | standalone bought toggle, no finance |
| 012.1 | auth client, list events, no demo identity |
| 012.2 | event CRUD, load via API, realtime residue and FK fixes |
| 012.3 | participant UI, manual guest mint, roles/ownership |
| 012.4 | planning/shopping API, structured units |
| 012.4.1 | first narrow form fix, insufficient |
| 012.4.2 | inline layout fix, tested |
| 012.4.3 | grouped collapsed shopping cards, expanded rows |
| 012.4.4 | unified edit modal, remove manual grouping UI, bought indicators only, 21/21 |
| 012.4.5 | independent working toggles, 19/19 |
| 012.5.1 | expense CRUD/void/splits via API, candidate, 0 syntax diagnostics, not live tested |
| Sprint 000 | documentation only, development paused |

Не вважати candidate релізом. Немає нових SQL/API/HTML змін у Sprint 000.

## 2026-12-11 — приймання 012.5.1
Live Telegram: TEST_012_05_1 23/23 PASS за підтвердженням власниці. Sprint 000 завершено. Погоджено UX-001/002/003 у 012.5.2 та UX-004 у 012.7. Документація, без змін функціоналу.

## 012.5.2 — candidate
Frontend balances from get_finance, integer-cent suggested transfers, UX-001 layout, UX-002 stable UUID-based palette (collisions possible), UX-003 expense cards. Six algorithm cases passed; JSX syntax and Telegram runtime not yet verified. No backend changes. Merge/deploy and TEST_012_05_2 pending.

## 012.5.2.1 — candidate
Owner live test blocked: expense save action hidden behind bottom navigation. Portal to document.body, viewport-constrained flex modal, independently scrolling fields and fixed save action within modal. No financial logic or backend changes. Syntax and live keyboard/layout verification pending; TEST_012_05_2 paused.

## 012.5.2.2 — candidate
Owner TEST_012_05_2_1: 7/8 PASS; FAIL scrolling long form on phone. Save/create/edit work. Move scrolling from fieldset to dedicated flex-1 min-h-0 div with touch pan-y and iOS momentum scrolling; keep save outside. Root cause hypothesis, JSX parser and live verification pending. No backend changes. Main balance test remains paused.

## 012.5.2.3 — рішення, не реліз
D25 погоджено власницею: динамічний all, selected equal галочками, manual, legacy fixed. TEST_012_05_2 призупинено; void bug відкритий. Без змін production.

## 012.5.2.3 — draft candidate
SQL 014 and frontend committed. D25 simplified: no automatic action on exit; existing split members retained on expansion. 2000 arithmetic model cases passed; SQL/JSX runtime and isolated database tests pending. No production changes. Do not merge before verification. Reconcile PR #6 acceptance documentation.

## Neon QA 012.5.2.3 — 2026-12-11
Neon free_v3 project rough-pine-26384316, isolated synthetic data, 13 matching public tables and 61 constraints; SQL 014 applied successfully in 8 statements. PASS: all join 1→2→3 (20000 cents), round-off (6667+6667+6666), repeated join idempotence, guest add, fixed equal/manual unchanged, revision/history, update 20001, server void and history, balances zero sum, inactive split preserved. Important: Neon is PostgreSQL-only approximation; Supabase grants/RLS and Telegram WebView not covered. UI inactive-share visibility patched, pending live verification. Production and main untouched. Existing app link can be used independently of financial update. Release needs owner authorization for merge and production migration.

## 012.5.2.3 — production release and owner acceptance (2026-12-11)
SQL 014 `014_dynamic_expense_split` successfully applied to production Supabase, migration version `20261211140215`; split_mode supports all/equal/manual. Server grants verified: relevant finance functions service_role EXECUTE only (not anon/authenticated); no Edge Function deployment. GitHub PR #7 merged into main, commit `f28e18a31c9d33051d6a6bd107fb95b1a461f20b`; index.html main title 012.5.2.3 verified. GitHub Actions API did not return a Pages deployment run; owner confirmed Telegram live smoke test TEST_012_05_2_3: new UI PASS, expenses PASS, void PASS (3/3). Release accepted for initial use; broader 012.5.2 regression, multiuser/security/full launch audit remain unverified. Do not equate 3/3 smoke test with complete MVP acceptance. Future fixes should use separate branches/PRs; no new scope agreed.

## UI Sprint 001 A — candidate
UI-001: «Збираємось за» without clock/uppercase. UI-002: remove duplicate format badge in event list, retain smaller currency above title. Static two-line diff verified; runtime pending. No backend changes.

## UI Sprint 001 B — draft candidate
UI-003: optional type-specific presets/custom details, guest invitation card, organizer editor; atomic creation via SQL 015 and API with legacy fallback. 27 helper round-trip cases passed (representative gift options); SQL execution, full JSX/TS parsing, permissions and Telegram runtime pending. No production changes. Do not merge/deploy before QA and owner approval. UI-001 A owner 7/7 PASS recorded separately in PR #10.

## UI-003 — isolated SQL QA
Neon synthetic environment: copied exact deployed base create_hulyai_event definition, applied SQL 015 function and grants in transaction. PASS full/custom details, owner membership, empty details, invalid date rollback, legacy create, explicit no_gifts, invalid key rejection, anon/authenticated denied EXECUTE and service_role granted. No production writes. Neon is not Supabase runtime; full JSX/TS, API integration, mobile scrolling and live regression pending. PR #11 remains draft.

## UI-003 — release candidate QA
GitHub Actions run 48805974085: full JSX/TypeScript syntax PASS. Mock create_event handler 11/11 PASS; helper round-trip 27/27 PASS; isolated SQL QA passed. Creation modal scroll body and persistent footer implemented. UI-001 A owner live 7/7 PASS. Await owner approval for SQL 015 → Edge API → frontend merge/deploy. Live Telegram, real API integration and finance/cart regression remain pending; not full MVP acceptance.

## UI Sprint 002 — кандидат

- UI-005. Dobbelspel передбачає три запаковані подарунки до 25 zł кожен.
- UI-006. Страву можна створити без відповідального й призначити його пізніше.
- UI-007. На події можна зберегти одне HTTPS-посилання з власною назвою й необов’язковим текстовим прев’ю. Міграція 016 додає таблицю, перевірку прав і транзакційне створення події разом із посиланням.

## UI Sprint 002 — production (2026-12-11)

- PR #13 злито, міграцію 016 застосовано, клієнт опубліковано на GitHub Pages.
- Для прев’ю Edge Function використовує нативний TLS після підключення до перевіреної IP-адреси. Hosted runtime тепер надсилає SNI й перевіряє сертифікат за початковим доменом. Production API отримав метадані з двох публічних HTTPS-сторінок.

## Telegram — кандидат

- Персональні запрошення прив’язують Telegram-акаунт до вже доданого гостя. За наявності @імені застосунок відкриває приватний чат з готовою чернеткою.
- Власник може під’єднати групу до події. Бот згадує учасника при новому призначенні страви чи покупки.
