# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с устойчивостью к сайленсу, экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance (с позиционированием) и Raven's Veil, конструктор комбо и полные конфиги, защита по пику (с учётом Рубика и Морфлинга), автопарирование и авто-додж (включая Бару, Грима, Течиса, Шейкера, Вайпера, Хускара, Гиро, Глимпс, крест, Торнадо, яйцо и колесо) с блоком управления штатным Dodger, побег к дереву, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive silence-resilient combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance (with strike repositioning) and Raven's Veil, 4-slot Combo Builder and full config profiles, per-draft defenses (with Rubick and Morphling support), Attack Parry and Auto-Dodge (including Spirit Breaker, Grimstroke, Techies, Earthshaker, Viper, Huskar, Gyro, Glimpse, X, Tornado, Supernova and Wheel) with built-in Dodger controls, Tree Escape, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.9** (`1207227` bytes, SHA-256 `FF96A72A7388`)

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

## What's New in v1.1.9 / Что нового в v1.1.9

### Русский
- Новая связка через Raven's Veil и Echo Slash (Q): в режиме Авто с адаптивным расходом и умной ультой саев Кез может начинать комбо с Raven's Veil, переключения стойки и удара Echo Slash по метке.
- Добивание с критом и игра по нескольким целям: на одиночную цель связка включается, когда усиленный меткой первый удар Q позволяет добить врага там, где обычной Q не хватает. В драке Кез подбирает линию через основную цель и хотя бы ещё одного героя, чтобы реализовать несколько меток с возможностью оглушения.
- Точный расчёт и подготовка: перед запуском учитываются мана, перезарядки, броня, барьеры, регенерация, вражеские сейвы, отражение урона, опасные зоны, приоритет лечения и доступность смены стойки (с Аганимом и без него). Перед применением Q скрипт дожидается фактического наложения своей метки, а при включённом орбволке может сделать короткий шаг в невидимости для сближения.
- Новая настройка и приоритеты: в Настройках комбо -> Способности Кеза -> Raven's Veil -> шестерёнка добавлен переключатель Q катаны по меткам (включён по умолчанию). Экстренная защита, срочный контроль, ручная Q, пользовательские слоты и ручные приказы игрока сохраняют приоритет, а отключение опции оставляет обычную логику Raven's Veil.
- Совместимость: обновлены русская и английская инструкции, новая настройка сохраняется в конфигах, а все ваши профили, слоты и бинды остаются без изменений.

### English
- New Raven's Veil into Echo Slash (Q) opener: in Auto mode with Adaptive spending and Smart Raven's Veil, Kez can open with Raven's Veil, switch stance and follow up with a marked Echo Slash.
- Marked crit finishes and multi-target lines: against a single target, Kez uses the opener when the marked first slash can secure a kill that an unmarked Q would miss. In group fights, he looks for a line through the selected target and at least one more hero to trigger multiple marks for potential multi-target stuns.
- Careful checks and setup: evaluates mana, cooldowns, armor, barriers, regeneration, enemy saves, damage reflection, danger zones, healing priority and stance-switch availability (with or without Scepter). Kez waits for his own mark to appear before casting Q, and with Orbwalk enabled can take a short invisible step to close into range.
- New toggle and priority rules: added Katana Q on Veil marks under Combo Settings -> Kez Abilities -> Raven's Veil -> gear (enabled by default). Emergency defenses, urgent disables, manual Q, custom slots and manual player orders keep priority, and turning the option off preserves regular Raven's Veil behavior.
- Compatibility: updated Russian and English guides, saved the new toggle in configs, and kept all existing profiles, custom slots and keybinds unchanged.
