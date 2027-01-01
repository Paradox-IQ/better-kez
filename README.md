# Better Kez (`Kez Pro`)

Better Kez (Kez Pro, патч 7.42) для Umbrella (Dota 2): адаптивное комбо с устойчивостью к сайленсу, экономией кнопок и учётом сейвов врага, дисциплина Аганима и Шард Blink за спину, умные Raptor Dance и Raven's Veil, конструктор комбо и полные конфиги, защита по пику (с учётом Рубика и Морфлинга), автопарирование и авто-додж (включая Бару, Грима, Течиса, Шейкера, Вайпера, Хускара, Гиро, Глимпс, крест, Торнадо, яйцо и колесо) с блоком управления штатным Dodger, побег к дереву, 18 нейтралок 7.42, метки инвентаря и автообновление через 6 источников. Ранняя открытая бета: в реальных матчах возможны баги.

Better Kez (Kez Pro, Patch 7.42) for Umbrella Dota 2: adaptive silence-resilient combo with lethal/save economy, Scepter 3s discipline and Shard Blink behind, smart Raptor Dance and Raven's Veil, 4-slot Combo Builder and full config profiles, per-draft defenses (with Rubick and Morphling support), Attack Parry and Auto-Dodge (including Spirit Breaker, Grimstroke, Techies, Earthshaker, Viper, Huskar, Gyro, Glimpse, X, Tornado, Supernova and Wheel) with built-in Dodger controls, Tree Escape, 18 active neutrals, inventory badges, and 6-source auto-updater. Early open beta: expect bugs in live matches.

Latest Version: **v1.1.1** (`1100082` bytes, SHA-256 `7D8FE8C20456`)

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

## What's New in v1.1.1 / Что нового в v1.1.1

### Русский
- Комбо под сайленсом и конструктор: исправлены зависания и потеря готовых шагов под сайленсом в строгом режиме и Пропуске КД, добавлены безопасный орбволк и проверка окна подхода к ТП, повтор сорванных кастов и защита от повторного расхода диспел-предметов.
- Защита по пику и Доджер Umbrella: в основных настройках появились иконки заклинаний, парирования на E и атак врагов (с учётом Рубика и Морфлинга), блок управления штатным Dodger и разделение W и R без двойных кастов.
- Новые реакции против героев: добавлено парирование ударов Тини, Тайда, Марса, МК и Даунбрейкер, тайминги против Бары (крюк в героя или дерево), Грима, Течиса, Шейкера, Вайпера, Хускара и Гиро, возврат крюком к дереву от свапа Венги и 10 новых снарядов.
- Снайпер, Торнадо, Глимпс и кинжал PA: ульт Снайпера больше не тратит E и Raven's Veil впустую (при риске смерти и без предметов спасает Raptor Dance); против Торнадо убран неработающий прыжок в лоб и добавлен крюк в кастера сбоку; улучшены Глимпс и парирование кинжала с разворотом и сменой стойки.
- Боёвка и добивание: в казни Katana (E) учтён крит по метке Shodo Sai и безопасный хил с Шардом, добавлен Talon Toss перед сменой стойки против врага с откатывающимся блинком, улучшены проверки Linken's Sphere, Halberd, Gleipnir, Blood Grenade и меток инвентаря.
- Удалён тройной стак лагерей (его бинд и подсказки убраны); сохранённые профили, остальные настройки и ваши бинды комбо и побега остаются без изменений.

### English
- Silence and Combo Builder fixes: stopped strict and Skip-CD slots from stalling or dropping ready steps during silence, added safe orbwalk and TP approach checks, interrupted cast retries, and a shared lockout against double-spending dispel items.
- Draft Defenses and Umbrella Dodger: added per-match icons in Main Settings for spell dodges, Sai E parries and hero attacks (with Rubick and Morphling support), a built-in Dodger control block, and W/R separation to prevent double casts.
- New hero and spell counters: added attack parries for Tiny, Tidehunter, Mars, Monkey King and Dawnbreaker, timed defenses for Spirit Breaker (hook hero or tree), Grimstroke, Techies, Earthshaker, Viper, Huskar and Gyrocopter, Vengeful Spirit swap tree-pull, and 10 new spell projectiles.
- Sniper, Tornado, Glimpse and PA Dagger: stopped wasting E parry or Raven's Veil on Sniper Assassinate (uses Raptor Dance only when lethal with no cheaper escape), replaced head-on Tornado hook with Side hook vs Tornado and improved Q/Glimpse/Dagger timing.
- Combat and executes: Katana (E) counts guaranteed Shodo Sai mark crits and Shard solo heals, Falcon Rush casts Talon Toss before swapping against an incoming escape blink, plus cleaner Linken's, Halberd, Gleipnir, Blood Grenade and inventory badge handling.
- Removed the Triple Stack feature (its bind and camp hints are gone); your other settings, custom profiles, and Combo / Tree Escape keybinds are preserved.
