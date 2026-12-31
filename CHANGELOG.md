# Better Kez - Changelog / История обновлений

Русский | English - [README](README.md) | [Гайд (RU)](FEATURES.md) | [Feature Guide (EN)](FEATURES_EN.md) | [Direct Download](https://github.com/Paradox-IQ/better-kez/releases/latest/download/kez_pro.lua)

## v1.1.0

### Русский
- Ручная Q катаны и защита: доворот работает на бегу и у стены, не срывается после Blink или W и не блокирует уклонение, парирование и сейвы (в том числе при выключенной опции).
- Кинжал PA и автопарирование: резерв бесплатного окна E и D -> E вместо слива Manta на дистанции 520-1200, учёт параллельных непарируемых станов и времени разворота, восстановление после краткого меню.
- Додж и Глимпс: добавлена волна Hoodwink Sharpshooter и корректный выход из волны при смещении, исправлена утечка метки Глимпса на союзнике.
- Ульты и боевая логика: мгновенное добивание выше Raptor Dance, хил по реальным целям рядом, массовая Raven's Veil, защита от Blade Mail под запретом хила, точный блок Vanguard/Crimson для ближнего боя и Dagon по ethereal.
- Конструктор и Быстрая панель: исправлена связка Blink за спину -> E с Шардом (свап до прыжка, fallback и защита от зависания), панель уходит под карточку обновления, не мешает магазину и не пропускает ПКМ.
- Обновления и FPS: исправлен повтор загрузки и сравнение версий в автообновлении, адаптация карточки под светлую тему, убраны пустые вызовы и лишние сбросы от крипов.

### English
- Manual Katana Q and defense: cursor turn handles moving and wall steps, skips stale post-Blink/W casts, and never blocks dodge, parry or saves (even when the option is off).
- PA Dagger and Auto-Parry: reserves the free E / D->E window instead of burning Manta at 520-1200 range, checks concurrent unparryable stuns and turn time, and recovers from brief menu interruptions.
- Dodge and Glimpse: added Hoodwink Sharpshooter wave with accurate trailing exit checks, and fixed Glimpse attachment leak on allied heroes.
- Ultimates and combat math: instant finishes outrank Raptor Dance, low-HP heal uses any real enemy in range, group Raven's Veil ignores single-target flags, Blade Mail safety under heal block, melee Vanguard/Crimson block, and Dagon vs ethereal.
- Builder and Quick Panel: fixed Shard Blink-behind -> E slot flow (pre-swap, fallback, no strict deadlock), avoids overlapping the update card, yields to the Dota shop, and blocks right-click pass-through.
- Updater and FPS: fixed consecutive version tracking and failed-download retries, themed the update card for light Umbrella themes, removed dead hot-path calls and creep modifier cache churn.

## v1.0.0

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
