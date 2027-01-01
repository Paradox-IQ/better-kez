# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с устойчивостью к сайленсу, экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance (с позиционированием) и Raven's Veil, конструктор комбо и полные конфиги, защита по пику (с учётом Рубика и Морфлинга), автопарирование и авто-додж (включая Бару, Грима, Течиса, Шейкера, Вайпера, Хускара, Гиро, Глимпс, крест, Торнадо, яйцо и колесо) с блоком управления штатным Dodger, побег к дереву, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive silence-resilient combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance (with strike repositioning) and Raven's Veil, 4-slot Combo Builder and full config profiles, per-draft defenses (with Rubick and Morphling support), Attack Parry and Auto-Dodge (including Spirit Breaker, Grimstroke, Techies, Earthshaker, Viper, Huskar, Gyro, Glimpse, X, Tornado, Supernova and Wheel) with built-in Dodger controls, Tree Escape, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.2** (`1126291` bytes, SHA-256 `5485617E3C92`)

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

## What's New in v1.1.2 / Что нового в v1.1.2

### Русский
- Умное позиционирование во время Raptor Dance: в настройках ульты катаны добавлен параметр Движение под R с 4 режимами (Адаптивный по умолчанию, Фокус цели, Максимум AoE и Выкл.).
- Выбор позиции перед R и между ударами: при удержании комбо Кез может сделать короткий выгодный шаг перед ультой (не задерживая срочный отхил, а в Адаптивном и Фокусе - и добивание), стоит во время подготовки и смещается между ударами с учётом движения врагов, окончания контроля и отхила.
- Безопасность маршрута и приоритет управления: при смещении учитываются опасные зоны, Blade Mail, Spiked Carapace, Rupture и Dream Coil. Любой ручной приказ, отпускание клавиши или побег сразу возвращают контроль, а ручная R, доджер и автосейв движение не запускают.
- Сохранение цели и совместимость: после серии ударов Кез продолжает комбо по исходной цели (в Авто и в пользовательских слотах). Старые конфиги, настройки и все ваши бинды сохраняются без изменений.

### English
- Smart positioning during Raptor Dance: added Movement during R in Raptor Settings with 4 modes (Adaptive by default, Focus target, Maximize AoE and Off).
- Positioning before R and between strikes: while holding combo, Kez can take a short step before casting (without delaying urgent healing, or kills in Adaptive and Focus modes), holds still during windup, and repositions between strikes based on enemy movement, expiring disables and healing.
- Path safety and manual priority: repositioning checks danger zones, Blade Mail, Spiked Carapace, Rupture and Dream Coil. Any manual order, key release or escape immediately hands control back, and manual R, Auto-Dodge or Auto-Save never start movement.
- Target continuity and compatibility: after the strikes finish, Kez resumes the original target in both Auto and custom slots. Existing configs, settings and all your keybinds remain intact.
