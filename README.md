# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с устойчивостью к сайленсу, экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance (с позиционированием) и Raven's Veil, конструктор комбо и полные конфиги, защита по пику (с учётом Рубика и Морфлинга), автопарирование и авто-додж (включая Бару, Грима, Течиса, Шейкера, Вайпера, Хускара, Гиро, Глимпс, крест, Торнадо, яйцо и колесо) с блоком управления штатным Dodger, побег к дереву, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive silence-resilient combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance (with strike repositioning) and Raven's Veil, 4-slot Combo Builder and full config profiles, per-draft defenses (with Rubick and Morphling support), Attack Parry and Auto-Dodge (including Spirit Breaker, Grimstroke, Techies, Earthshaker, Viper, Huskar, Gyro, Glimpse, X, Tornado, Supernova and Wheel) with built-in Dodger controls, Tree Escape, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.7** (`1178115` bytes, SHA-256 `7B62C5BEEA1B`)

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

## What's New in v1.1.7 / Что нового в v1.1.7

### Русский
- Бой и доворот Echo Slash (Q): ограничены повторные попытки доворота в Авто, пользовательских слотах и побеге. Если путь перекрыт или герой не может довернуться, Авто переключается на другие доступные действия, гибкий слот переходит дальше, а строгий сохраняет порядок и показывает причину ожидания.
- Восстановление комбо и конструктора: улучшен выход при неподтверждённой смене стойки (D) и сорванном старте Raptor Dance (без ложной блокировки хода), а в конструкторе убраны бесконечные повторы атаки, если замах не начинается и дистанция не сокращается.
- Ручная Q по курсору и настройка угла: в шестерёнке появился ползунок Допуск угла (от 2 до 12 градусов, по умолчанию 10) с учётом ширины удара. Меньшее значение даёт выше точность, большее снижает число отмен на ходу. Точные нажатия по-прежнему срабатывают сразу, спам неготовой Q больше не ставит лишнюю паузу, а в дополнительное окно допускается экстренная защита.
- Выбор цели и совместимость с Dodger: в Авто с адаптивным выбором цели при долгой недоступности врага разрешена замена на доступную цель прямо под курсором (без влияния на Удержание, слоты, тайминги изгнания, ТП и возврат после R). Улучшена работа с окнами штатного Dodger и очистка устаревших состояний после смены жизни или покупок.
- Управление, HUD и производительность: исправлена обработка приказов при выделении группы юнитов и владение кнопками мыши на метках инвентаря и быстрой панели, сокращены лишние проверки предметов в бою и нагрузка от боевого журнала.
- Диагностика и совместимость: расширена запись причин пауз и отказов в отладочном журнале, а все ваши конфиги, профили, слоты и бинды сохраняются без изменений.

### English
- Combat and Echo Slash (Q) turning: capped repeated turn attempts across Auto, custom slots and Tree Escape. If the path is blocked or Kez cannot finish turning, Auto moves on to other actions, flexible slots advance, and strict slots hold the step with a clear reason.
- Combo and Builder recovery: improved recovery after unconfirmed stance switches (D) and failed Raptor Dance starts (clearing stale cast locks safely), and stopped custom slots from repeating blocked attack steps endlessly when no swing starts and distance stops closing.
- Manual Q aiming and angle tolerance: added a Facing tolerance slider (2 to 12 degrees, default 10) with slash-width checks under Manual Q settings. Lower values favor precision, higher values reduce cancellations while moving. Accurate clicks still fire immediately, pressing Q on cooldown no longer adds extra pauses, and emergency defenses can react during the extended turn window.
- Targeting and Dodger compatibility: Adaptive Auto can switch to an available enemy directly under the cursor if the current target stays untargetable for too long (keeping Hold, custom slots, banish/TP timings and post-R focus intact). Improved built-in Dodger window handling and stale-state resets across respawns and item changes.
- Controls, HUD and performance: improved group-selection order handling and mouse ownership on inventory badges and the quick panel, reduced redundant item scans in combat, and trimmed combat log overhead.
- Diagnostics and compatibility: expanded pause and recovery reasons in the combat trace, while preserving all existing configs, profiles, custom slots and keybinds.
