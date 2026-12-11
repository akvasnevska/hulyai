# Тестування та приймання

## Правила
Власниця запускає SQL/деплой/Telegram tests. Асистент не заявляє live success без доказу. SQL tests у transaction rollback, без руйнування production data. Syntax parse ≠ runtime ≠ typecheck ≠ security audit. Після кожного етапу інтерактивний checklist, окремо регресія. Назви TEST_/AUDIT_ з номером; не переписувати міграції.

## Історія доказів
- Fake Telegram signature / fake token → 401 за повідомленнями; реальна auth після service_role fix працює.
- 012.2 events tests пройдені після fix ambiguous profiles FK; 012.3 22/24 спочатку, old events/participants пізніше підтверджені; реальні role tests pending.
- 009 audits reported true; тимчасова регресія participants/dishes зникла, причина не доведена.
- TEST_010 SQL наявний: idempotency, rounding 1001, legacy purchase link, forbidden void, inactive manual edit, settlement zero-sum, void unbuy, history count 3; rollback. Власниця повідомила success/no rows, не повторено тут. Не покриває нову незалежну shopping semantics.
- TEST_011 SQL наявний: preview/accept, disable, member cannot rotate, rotate invalidates old link, leave, owner cannot leave; rollback. Повідомлено pass.
- 012.4.4 21/21, 012.4.5 19/19 підтверджено власницею. 012.5.1 syntax parse 0 повторено в аудиті; live tests відсутні.

## TEST_012_05_1 — наступний чекліст (23)
- [ ] Вкладка витрат відкривається
- [ ] Назва, сума, платник, дата, коментар
- [ ] Default payer — поточний користувач
- [ ] Збереження витрати
- [ ] Оновлення total
- [ ] Equal active
- [ ] Selected equal
- [ ] Manual shares
- [ ] Некоректна сума блокується
- [ ] 100 zł на трьох без втрати копійки
- [ ] Перегляд часток
- [ ] Редагування назви/суми
- [ ] Редагування платника/дати/коментаря
- [ ] Редагування розподілу
- [ ] Закриття без save
- [ ] Void confirmation
- [ ] Void залишається в історії
- [ ] Void не входить у total
- [ ] Persistence після restart
- [ ] Кошик незалежний
- [ ] Меню/учасники regression
- [ ] Ізоляція подій
- [ ] Мобільна форма

## Майбутні перевірки (не виконано)
012.5.2: zero-sum, positive/negative, cents, inactive balances, no expenses, void, routes sum. 012.5.3: partial/arbitrary/overpayment, same participant rejection, date, cancellation, permissions, new expense after settlement, total unchanged. 012.6: pending/maybe/declined/accepted, disabled/rotated link, leave/restore, owner restriction. 012.7: stale response, offline/network failure, retry same request, session expiry, concurrent revisions. 012.8: owner/coorg/member/manual/inactive, cross-event UUID, unauthorized actions, two real Telegram accounts. 013: RLS/grants/secret exposure, session replay, rate limits, privacy/backups. Це тестові напрямки, не заяви про реалізацію.

## Відомі інциденти
Auth could not create profile → 012 service_role grant fix. White screen leftover realtime closing → виправлено. Could not load participants → explicit profile FK. Додавання страв/видимість старих учасників тимчасово не працювали → повторний тест успішний, причина невідома. Надто широка форма → 012.4.2. Manual grouping не працювало → видалено UI за рішенням. Кружечки були навмисно неактивні 012.4.4 → 012.4.5 pass. Не переносити закриті інциденти в список активних багів без повторного відтворення.
