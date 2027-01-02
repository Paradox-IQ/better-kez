# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с устойчивостью к сайленсу, экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance (с позиционированием) и Raven's Veil, конструктор комбо и полные конфиги, защита по пику (с учётом Рубика и Морфлинга), автопарирование и авто-додж (включая Бару, Грима, Течиса, Шейкера, Вайпера, Хускара, Гиро, Глимпс, крест, Торнадо, яйцо и колесо) с блоком управления штатным Dodger, побег к дереву, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive silence-resilient combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance (with strike repositioning) and Raven's Veil, 4-slot Combo Builder and full config profiles, per-draft defenses (with Rubick and Morphling support), Attack Parry and Auto-Dodge (including Spirit Breaker, Grimstroke, Techies, Earthshaker, Viper, Huskar, Gyro, Glimpse, X, Tornado, Supernova and Wheel) with built-in Dodger controls, Tree Escape, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.8** (`1185148` bytes, SHA-256 `747644C7395D`)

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

## What's New in v1.1.8 / Что нового в v1.1.8

### Русский
- Парирование (E) в комбо: в шестерёнке Парирование (E) добавлен переключатель Выход после блока в комбо (включён по умолчанию). При зажатой клавише комбо Кез быстрее выходит из собственного автопарирования после успешного блока, если не летит следующий опасный удар. Ручное парирование и явные шаги E в слотах остаются под вашим контролем.
- Защита вне комбо и быстрая атака в комбо: новый переключатель работает отдельно от общей Мгновенной отмены парирования. Чтобы сохранять защиту при ручной игре, но сразу переходить в атаку после блока во время комбо, выключите Мгновенную отмену парирования и оставьте Выход после блока в комбо включённым.
- Проверка дальности урона для ручной Echo Slash (Q): в шестерёнке Ручного Q катаны по курсору добавлен переключатель Проверять дальность урона (выключен по умолчанию, чтобы сохранить привычное дальнее наведение). При включении Кез проверяет достижимость точки курсора по дальности и ширине удара до доворота и перед кастом, не тратя Q на слишком далёкую точку.
- Совместимость: обе новые настройки сохраняются в конфигах, а все прежние профили, слоты и ваши бинды остаются без изменений.

### English
- Parry exit during combo: added Exit after block in combo under the Attack Parry (E) gear (enabled by default). While holding combo, Kez exits his own auto-parry faster after a confirmed block unless another dangerous follow-up hit is incoming. Manual parries and explicit E steps in custom slots remain under your control.
- Guard outside combo, fast attack in combo: this setting works independently from Instant Parry Cancel. To stay guarded during manual play while immediately resuming attacks after a block in combo, turn Instant Parry Cancel off and leave Exit after block in combo on.
- Damage range check for manual Echo Slash (Q): added Check damage range under the Manual Katana Q to cursor gear (off by default to preserve distant directional aiming). When enabled, Kez checks cursor reach and slash width before turning and before casting so Q is not spent on an unreachable point.
- Compatibility: both new options are saved in configs, while all existing profiles, custom slots and keybinds remain unchanged.
