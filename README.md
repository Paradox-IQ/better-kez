# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с устойчивостью к сайленсу, экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance (с позиционированием) и Raven's Veil, конструктор комбо и полные конфиги, защита по пику (с учётом Рубика и Морфлинга), автопарирование и авто-додж (включая Бару, Грима, Течиса, Шейкера, Вайпера, Хускара, Гиро, Глимпс, крест, Торнадо, яйцо и колесо) с блоком управления штатным Dodger, побег к дереву, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive silence-resilient combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance (with strike repositioning) and Raven's Veil, 4-slot Combo Builder and full config profiles, per-draft defenses (with Rubick and Morphling support), Attack Parry and Auto-Dodge (including Spirit Breaker, Grimstroke, Techies, Earthshaker, Viper, Huskar, Gyro, Glimpse, X, Tornado, Supernova and Wheel) with built-in Dodger controls, Tree Escape, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.3** (`1134574` bytes, SHA-256 `2E0B299A4E6E`)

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

## What's New in v1.1.3 / Что нового в v1.1.3

### Русский
- Улучшено ручное наведение Echo Slash (Q) по курсору: для разворота используется направленный шаг без лишних обходов препятствий, а точка клика фиксируется в момент нажатия и не уезжает за мышью.
- Повышена точность на больших дистанциях и на бегу: Кез учитывает собственное движение и задержку при развороте, точнее выравнивает направление на дальний клик и при необходимости делает короткую доводку.
- Исправлено продолжение бега вместо применения Q: если разворот не успел завершиться или стал небезопасен, скрипт аккуратно останавливает свой шаг, не перебивая ваши команды и защитные действия.
- Улучшена проверка готовности и подтверждения каста, расширена диагностика ручной Q в отладочном журнале, а все ваши настройки, конфиги и бинды сохраняются без изменений.

### English
- Reworked manual Echo Slash (Q) aiming toward the cursor: Kez now uses directional turning to avoid detours around obstacles, locking onto the exact click point instead of chasing mouse drift.
- Improved accuracy at long range and while moving: Kez accounts for his movement speed and latency during turns, tightens aim for distant clicks, and can apply a brief follow-up correction if the turn stalls.
- Fixed continuing to walk instead of casting Q: if a turn times out, becomes unsafe, or the cast cannot start, the script brakes only its own turn step while giving priority to your orders and defenses.
- Refined cast confirmation and readiness checks, expanded manual Q diagnostics in the combat trace, and preserved all existing configs, settings and keybinds.
