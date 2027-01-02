# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с устойчивостью к сайленсу, экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance (с позиционированием) и Raven's Veil, конструктор комбо и полные конфиги, защита по пику (с учётом Рубика и Морфлинга), автопарирование и авто-додж (включая Бару, Грима, Течиса, Шейкера, Вайпера, Хускара, Гиро, Глимпс, крест, Торнадо, яйцо и колесо) с блоком управления штатным Dodger, побег к дереву, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive silence-resilient combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance (with strike repositioning) and Raven's Veil, 4-slot Combo Builder and full config profiles, per-draft defenses (with Rubick and Morphling support), Attack Parry and Auto-Dodge (including Spirit Breaker, Grimstroke, Techies, Earthshaker, Viper, Huskar, Gyro, Glimpse, X, Tornado, Supernova and Wheel) with built-in Dodger controls, Tree Escape, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.5** (`1147846` bytes, SHA-256 `012119E1DD79`)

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

## What's New in v1.1.5 / Что нового в v1.1.5

### Русский
- Добавлено упреждающее применение Kazurai Katana (E) до развеивания кровотечения в режиме Авто против Legion Commander (Press the Attack), Abaddon (Aphotic Shield) и Slark (Dark Pact).
- Адаптивный порог и тайминги: когда у цели готово развеивание, в катане учитывается полный порог накопленного урона (по умолчанию 350), а во время каста W или задержки до волн Dark Pact хватает половины (минимум 100) с возможностью сменить стойку. Во время уже идущих волн Dark Pact лишняя E не тратится.
- Учитываются готовность и мана врага, отсутствие контроля на цели, пинг, разворот, дистанция, время смены стойки и порог пассивного Borrowed Time у Abaddon.
- В настройках умной Katana (E) появился переключатель E до развеивания (включён по умолчанию, сохраняется в конфигах). Ручные слоты, все ваши настройки и бинды остаются без изменений.

### English
- Added preemptive Kazurai Katana (E) before bleed dispels in Auto mode against Legion Commander (Press the Attack), Abaddon (Aphotic Shield) and Slark (Dark Pact).
- Adaptive threshold and timing: when a target has a dispel ready, Katana stance uses the full bleed threshold (350 by default), while an observed cast or the delay before Dark Pact pulses uses half (minimum 100) and can swap stances. Ongoing Dark Pact pulses do not trigger extra E casts.
- Checks the target's cooldown, mana and disables along with ping, turn time, range, stance swap delay and Abaddon's passive Borrowed Time threshold.
- Added the E before dispel toggle under Smart Katana (E) settings (enabled by default and saved in configs). Custom slots, existing settings and all your keybinds remain intact.
