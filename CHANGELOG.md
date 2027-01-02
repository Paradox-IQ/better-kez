# Better Kez - Changelog / История обновлений

Русский | English - [README](README.md) | [Гайд (RU)](FEATURES.md) | [Feature Guide (EN)](FEATURES_EN.md) | [Direct Download](https://github.com/Paradox-IQ/better-kez/releases/latest/download/kez_pro.lua)

## v1.1.9

### Русский
- Новая связка через Raven's Veil и Echo Slash (Q): в режиме Авто с адаптивным расходом и умной ультой саев Кез может начинать комбо с Raven's Veil, переключения стойки и удара Echo Slash по метке.
- Добивание с критом и игра по нескольким целям: на одиночную цель связка включается, когда усиленный меткой первый удар Q позволяет добить врага там, где обычной Q не хватает. В драке Кез подбирает линию через основную цель и хотя бы ещё одного героя, чтобы реализовать несколько меток с возможностью оглушения.
- Точный расчёт и подготовка: перед запуском учитываются мана, перезарядки, броня, барьеры, регенерация, вражеские сейвы, отражение урона, опасные зоны, приоритет лечения и доступность смены стойки (с Аганимом и без него). Перед применением Q скрипт дожидается фактического наложения своей метки, а при включённом орбволке может сделать короткий шаг в невидимости для сближения.
- Новая настройка и приоритеты: в Настройках комбо -> Способности Кеза -> Raven's Veil -> шестерёнка добавлен переключатель Q катаны по меткам (включён по умолчанию). Экстренная защита, срочный контроль, ручная Q, пользовательские слоты и ручные приказы игрока сохраняют приоритет, а отключение опции оставляет обычную логику Raven's Veil.
- Совместимость: обновлены русская и английская инструкции, новая настройка сохраняется в конфигах, а все ваши профили, слоты и бинды остаются без изменений.

### English
- New Raven's Veil into Echo Slash (Q) opener: in Auto mode with Adaptive spending and Smart Raven's Veil, Kez can open with Raven's Veil, switch stance and follow up with a marked Echo Slash.
- Marked crit finishes and multi-target lines: against a single target, Kez uses the opener when the marked first slash can secure a kill that an unmarked Q would miss. In group fights, he looks for a line through the selected target and at least one more hero to trigger multiple marks for potential multi-target stuns.
- Careful checks and setup: evaluates mana, cooldowns, armor, barriers, regeneration, enemy saves, damage reflection, danger zones, healing priority and stance-switch availability (with or without Scepter). Kez waits for his own mark to appear before casting Q, and with Orbwalk enabled can take a short invisible step to close into range.
- New toggle and priority rules: added Katana Q on Veil marks under Combo Settings -> Kez Abilities -> Raven's Veil -> gear (enabled by default). Emergency defenses, urgent disables, manual Q, custom slots and manual player orders keep priority, and turning the option off preserves regular Raven's Veil behavior.
- Compatibility: updated Russian and English guides, saved the new toggle in configs, and kept all existing profiles, custom slots and keybinds unchanged.

## v1.1.8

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

## v1.1.7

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

## v1.1.6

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

## v1.1.5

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

## v1.1.4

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

## v1.1.3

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

## v1.1.2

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

## v1.1.1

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
- Защита и утилиты: парирование опасных ударов с мгновенной отменой, додж скиллов, Глимпса, креста, Торнадо, яйца и колеса без конфликта со штатным Dodger, побег к дереву.
- Предметы патча 7.42, кликабельные метки ВКЛ и ВЫКЛ в инвентаре, компактная полоска перезарядок второй стойки, трассировка боя в debug.log и автообновление через 6 источников.

### English
- Adaptive Auto combo: weighs quick basic-hit finishes, enemy saves, mana and the cost of the next move, with per-enemy priority overrides.
- Two stances, Scepter and Shard: Scepter window discipline, Falcon Rush into Katana swap, smart bleed bursts and Shard Blink behind to cancel TP or execute.
- Smart ultimates: Raptor Dance checks each strike against targets leaving control and reflection risks, while Raven's Veil avoids wasting itself on passive bystanders.
- Combo Builder and profiles: 4 custom slots with auto-swap and smart items, tooltips for all 8 skills and full config import/export without touching keybinds.
- Defense and utilities: dangerous-hit Attack Parry with instant cancel, Auto-Dodge for skillshots, Glimpse, X, Tornado, Supernova and Wheel alongside built-in Dodger, Tree Escape.
- Patch 7.42 items, clickable ON/OFF inventory badges, optional off-stance cooldown strip, combat trace in debug.log and 6-source auto-updater.
