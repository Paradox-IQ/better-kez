# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с устойчивостью к сайленсу, экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance (с позиционированием) и Raven's Veil, конструктор комбо и полные конфиги, защита по пику (с учётом Рубика и Морфлинга), автопарирование и авто-додж (включая Бару, Грима, Течиса, Шейкера, Вайпера, Хускара, Гиро, Глимпс, крест, Торнадо, яйцо и колесо) с блоком управления штатным Dodger, побег к дереву, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive silence-resilient combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance (with strike repositioning) and Raven's Veil, 4-slot Combo Builder and full config profiles, per-draft defenses (with Rubick and Morphling support), Attack Parry and Auto-Dodge (including Spirit Breaker, Grimstroke, Techies, Earthshaker, Viper, Huskar, Gyro, Glimpse, X, Tornado, Supernova and Wheel) with built-in Dodger controls, Tree Escape, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.6** (`1153403` bytes, SHA-256 `2BD5A87C2DD1`)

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

## What's New in v1.1.6 / Что нового в v1.1.6

### Русский
- Доработано ручное применение Echo Slash (Q) по курсору: максимальный лимит доворота увеличен до 1 секунды по умолчанию, а в шестерёнке настройки появился ползунок Лимит доворота (от 450 до 1000 мс, сохраняется в конфигах).
- Без искусственной задержки: увеличение лимита даёт Кезу больше запаса только в сложных разворотах на бегу. Как только герой смотрит в точку клика, Q срабатывает мгновенно, а точные и почти точные нажатия не становятся медленнее.
- Стабильнее разворот и подтверждение каста: добавлена дополнительная короткая доводка направления при заминке поворота (в рамках прежней дистанции и безопасного пути), улучшено ожидание подтверждения способности, а повторное нажатие в ту же сторону не сбивает уже идущий разворот.
- Стоп, любой новый ручной приказ и защита сохраняют полный приоритет. Автокомбо, остальные настройки и все ваши бинды остаются без изменений.

### English
- Refined manual Echo Slash (Q) aiming toward the cursor: increased the default turn limit to 1 second and added a Turn time limit slider under its gear (450 to 1000 ms, saved in configs).
- No artificial cast delay: the longer limit only gives Kez extra room on tough turns while moving. As soon as Kez faces the click point, Q casts immediately, so accurate and near-accurate clicks stay just as fast.
- More reliable turns and cast confirmation: added one extra short directional correction if a turn stalls (within the same travel limit and safe path), improved cast-confirmation waiting, and prevented repeat presses in the same direction from resetting an active turn.
- Stop, any new player order and active defenses keep full priority. Auto combos, existing settings and all your keybinds remain intact.
