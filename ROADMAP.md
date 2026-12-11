# Дорожня карта

Sprint 000 — пауза, документація, не зміна продукту. Після завершення повернутися до 012.5.1, а не перескакувати до балансів.

| Етап | Стан | Результат / залежність |
|---|---|---|
| 001–002 | deployed за історією | lockdown, profiles/roles/sessions |
| 003–004 | deployed | create/join |
| 005–006 | deployed | RSVP schema/logic |
| 007–008 | deployed | roles, ownership, participant lifecycle |
| 009 | deployed/test reported | planning, shopping groups |
| 010 | deployed/test reported | finance engine |
| 011 | deployed/test reported | invitation management |
| 012.1 | tested | auth/list events; SQL 012 permissions fix |
| 012.2 | tested | events details CRUD |
| 012.3 | tested частково | participants, roles; multiuser pending |
| 012.4–012.4.5 | tested | menu/shopping, independent status SQL 013 |
| 012.5.1 | candidate | deploy/test expenses, 23 checks |
| 012.5.2 | planned | balances, suggested routes, server cents |
| 012.5.3 | planned | settlements, date, permissions, history |
| 012.6 | planned | RSVP/invitations UI, leave, settings |
| 012.7 | planned | synchronization, errors, sessions, retry |
| 012.8 | planned | real multiuser tests |
| 013 frontend/release | planned | production security audit, release readiness |

SQL 013 вже використаний для independent shopping status; frontend 013 — інший namespace. Наступну SQL міграцію назвати невикористаним номером після звірки live. Не переписувати старі міграції.

## Backlog / не затверджено для MVP
Опціональна прив'язка чеків, shopping sessions, дизайнерські запрошення, нова айдентика, нові типи подій, offline/optimistic UX (розгляд 012.7). Не розширювати scope без погодження.

## Технічний борг (не виконано)
Критичне перед релізом: live schema/RLS/grants, cross-event access, auth replay/rate limit/session cleanup, race старих event writes, секрети/debug logs, реальні ролі/RSVP, backups/privacy/GDPR. Перевірити CDN supply-chain, browser Babel, CSP як ризики, не затверджені зміни. Фінанси: retry idempotency, inactive add discrepancy, settlement date/void rights, legacy links, history UI. Frontend: stale requests при перемиканні, Promise.all failure, create+update partial success, native dialogs, refresh/re-auth. Не всі ризики є відтвореними багами.
