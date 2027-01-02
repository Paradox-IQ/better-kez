# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с устойчивостью к сайленсу, экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance (с позиционированием) и Raven's Veil, конструктор комбо и полные конфиги, защита по пику (с учётом Рубика и Морфлинга), автопарирование и авто-додж (включая Бару, Грима, Течиса, Шейкера, Вайпера, Хускара, Гиро, Глимпс, крест, Торнадо, яйцо и колесо) с блоком управления штатным Dodger, побег к дереву, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive silence-resilient combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance (with strike repositioning) and Raven's Veil, 4-slot Combo Builder and full config profiles, per-draft defenses (with Rubick and Morphling support), Attack Parry and Auto-Dodge (including Spirit Breaker, Grimstroke, Techies, Earthshaker, Viper, Huskar, Gyro, Glimpse, X, Tornado, Supernova and Wheel) with built-in Dodger controls, Tree Escape, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.4** (`1139466` bytes, SHA-256 `474F99BC204B`)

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

## What's New in v1.1.4 / Что нового в v1.1.4

### Русский
- Улучшена экономия Raptor Dance в Авто: в Адаптивном и Экономном режимах Кез реже тратит ульту на одиночную цель, если безопасно добивает её за 1-2 обычные атаки с учётом щитов, лечения и угроз. Сейв, массовая ульта, агрессивный режим и ручные слоты работают без изменений.
- Улучшено определение Aghanim's Scepter: добавлены резервные проверки активного предмета в инвентаре и поглощённого Аганима для комбо, подсказок, смены стойки и парирования.
- Доработано ручное наведение Echo Slash (Q) по курсору: снижен риск лишней отмены при небольшом недовороте и добавлена проверка попадания по ширине удара в конце разворота.
- Все сохранённые конфиги, настройки и ваши бинды сохраняются без изменений.

### English
- Improved Raptor Dance spending in Auto: in Adaptive and Economy modes, Kez avoids spending the ultimate on a single target that he can safely finish in 1-2 basic attacks while accounting for shields, regen and threats. Saves, AoE casts, Aggressive mode and custom slots remain unchanged.
- Improved Aghanim's Scepter detection: added fallback checks for an active inventory item and consumed Scepter blessing across combos, hints, stance switches and parries.
- Refined manual Echo Slash (Q) aiming toward the cursor: reduced unnecessary cancellations on minor under-turns and added a slash-width check near the end of the turn window.
- All existing configs, settings and keybinds remain unchanged.
