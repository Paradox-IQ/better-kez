# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance и Raven's Veil, конструктор комбо и полные конфиги, автопарирование и авто-додж (включая Глимпс, крест, Торнадо, яйцо и колесо) без конфликта со штатным Dodger, побег к дереву, ручной тройной стак, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance and Raven's Veil, 4-slot Combo Builder and full config profiles, Attack Parry and Auto-Dodge (including Glimpse, X, Tornado, Supernova and Wheel) coexisting with built-in Dodger, Tree Escape, optional manual Triple Stack, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.0.0** (`921124` bytes, SHA-256 `CA42F3ED1658`)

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

## What's New in v1.0.0 / Что нового в v1.0.0

### Русский
- Адаптивное комбо в режиме Авто: оценивает добивание с руки, доступные сейвы врага, ману и цену следующего шага, плюс выбор приоритетных целей без экономии.
- Две стойки, Аганим и Шард: дисциплина окна Аганима, быстрый переход после Falcon Rush в Катану, умный взрыв кровотечения и прыжок Blink за спину под Шард для срыва ТП или казни.
- Умные ульты: Raptor Dance считает попадания с учётом выхода из контроля и рисков отражения, Raven's Veil бережётся от лишней траты на пассивных соседей.
- Конструктор комбо и профили: 4 своих слота с автосменой стойки и умными предметами, подсказки для всех способностей и полный экспорт и импорт конфигов без сброса биндов.
- Защита и утилиты: парирование опасных ударов с мгновенной отменой, додж скиллов, Глимпса, креста, Торнадо, яйца и колеса без конфликта со штатным Dodger, побег к дереву и ручной тройной стак по одной кнопке.
- Предметы патча 7.42, кликабельные метки ВКЛ и ВЫКЛ в инвентаре, компактная полоска перезарядок второй стойки, трассировка боя в debug.log и автообновление через 6 источников.

### English
- Adaptive Auto combo: weighs quick basic-hit finishes, enemy saves, mana and the cost of the next move, with per-enemy priority overrides.
- Two stances, Scepter and Shard: Scepter window discipline, Falcon Rush into Katana swap, smart bleed bursts and Shard Blink behind to cancel TP or execute.
- Smart ultimates: Raptor Dance checks each strike against targets leaving control and reflection risks, while Raven's Veil avoids wasting itself on passive bystanders.
- Combo Builder and profiles: 4 custom slots with auto-swap and smart items, tooltips for all 8 skills and full config import/export without touching keybinds.
- Defense and utilities: dangerous-hit Attack Parry with instant cancel, Auto-Dodge for skillshots, Glimpse, X, Tornado, Supernova and Wheel alongside built-in Dodger, Tree Escape and one-key manual Triple Stack.
- Patch 7.42 items, clickable ON/OFF inventory badges, optional off-stance cooldown strip, combat trace in debug.log and 6-source auto-updater.
