# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance и Raven's Veil, конструктор комбо и полные конфиги, автопарирование и авто-додж (включая Глимпс, крест, Торнадо, яйцо и колесо) без конфликта со штатным Dodger, побег к дереву, ручной тройной стак, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance and Raven's Veil, 4-slot Combo Builder and full config profiles, Attack Parry and Auto-Dodge (including Glimpse, X, Tornado, Supernova and Wheel) coexisting with built-in Dodger, Tree Escape, optional manual Triple Stack, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.0** (`997633` bytes, SHA-256 `1DE9C911E845`)

---

## Download / Скачать

- **Direct Download (Latest):** [`kez_pro.lua`](https://github.com/Paradox-IQ/better-kez/releases/latest/download/kez_pro.lua)
- **Changelog / История обновлений:** [`CHANGELOG.md` (RU + EN)](CHANGELOG.md)
- **Feature Guide / Описание функций:** [English (`FEATURES_EN.md`)](FEATURES_EN.md) | [Русский (`FEATURES.md`)](FEATURES.md)
- **Raw Mirror Fallback:** [`kez_pro.lua` (raw)](https://raw.githubusercontent.com/Paradox-IQ/better-kez/main/kez_pro.lua)

---

## Quick Start / Быстрый старт

- **Menu / Меню:** `Heroes -> Hero List -> Kez Pro` (4 вкладки: **Основные настройки**, **Настройки комбо**, **Конфиги**, **Настройки панели** / **Main Settings**, **Combo Settings**, **Configs**, **Panel Settings**).
- **RU:** Обязательно **отключите встроенный скрипт Kez** в Umbrella, чтобы не было конфликтов приказов.
- **EN:** Make sure to **disable Umbrella's built-in Kez script** to avoid order conflicts.
- **RU:** Встроенный `General -> Kill Stealer` может перебивать атаки или тратить тот же предмет на снятие Linken's Sphere. При конфликтах выключайте главный `Enable` в `General -> Kill Stealer` на время матча.
- **EN:** Built-in `General -> Kill Stealer` may interrupt attacks or spend the same Linken's breaker. If conflicts occur, disable the main `Enable` toggle in `General -> Kill Stealer` during matches.
- **RU/EN:** Все клавиши по умолчанию пустые, автофарма нет / All hotkeys default to empty, no autofarm.

---

## What's New in v1.1.0 / Что нового в v1.1.0

### Русский
- Ручная Q катаны и защита: доворот работает на бегу и у стены, не срывается после Blink или W и не блокирует уклонение, парирование и сейвы (в том числе при выключенной опции).
- Кинжал PA и автопарирование: резерв бесплатного окна E и D -> E вместо слива Manta на дистанции 520-1200, учёт параллельных непарируемых станов и времени разворота, восстановление после краткого меню.
- Додж и Глимпс: добавлена волна Hoodwink Sharpshooter и корректный выход из волны при смещении, исправлена утечка метки Глимпса на союзнике.
- Ульты и боевая логика: мгновенное добивание выше Raptor Dance, хил по реальным целям рядом, массовая Raven's Veil, защита от Blade Mail под запретом хила, точный блок Vanguard/Crimson для ближнего боя и Dagon по ethereal.
- Конструктор и Быстрая панель: исправлена связка Blink за спину -> E с Шардом (свап до прыжка, fallback и защита от зависания), панель уходит под карточку обновления, не мешает магазину и не пропускает ПКМ.
- Обновления и FPS: исправлен повтор загрузки и сравнение версий в автообновлении, адаптация карточки под светлую тему, убраны пустые вызовы и лишние сбросы от крипов.

### English
- Manual Katana Q and defense: cursor turn handles moving and wall steps, skips stale post-Blink/W casts, and never blocks dodge, parry or saves (even when the option is off).
- PA Dagger and Auto-Parry: reserves the free E / D->E window instead of burning Manta at 520-1200 range, checks concurrent unparryable stuns and turn time, and recovers from brief menu interruptions.
- Dodge and Glimpse: added Hoodwink Sharpshooter wave with accurate trailing exit checks, and fixed Glimpse attachment leak on allied heroes.
- Ultimates and combat math: instant finishes outrank Raptor Dance, low-HP heal uses any real enemy in range, group Raven's Veil ignores single-target flags, Blade Mail safety under heal block, melee Vanguard/Crimson block, and Dagon vs ethereal.
- Builder and Quick Panel: fixed Shard Blink-behind -> E slot flow (pre-swap, fallback, no strict deadlock), avoids overlapping the update card, yields to the Dota shop, and blocks right-click pass-through.
- Updater and FPS: fixed consecutive version tracking and failed-download retries, themed the update card for light Umbrella themes, removed dead hot-path calls and creep modifier cache churn.
