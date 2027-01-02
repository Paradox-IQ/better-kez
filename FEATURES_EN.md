# Kez Pro 1.1.9 · Player guide

[Русский](FEATURES.md) · English

This guide covers **v1.1.9**. Reload Lua in Umbrella after replacing the script.

**Upgrading from 1.1.0** removes the triple-stack bind and the experimental head-on Tornado hook. Hook Spirit Breaker and Side hook vs Tornado have independent switches. Neither inherits the old Invoker setting.

## First use

1. Open **Heroes -> Hero List -> Kez Pro -> Main Settings**. Disable overlapping combo and cursor-turn features in the built-in Kez script. If conflicts occur with kill steals, turn off the main **Enable** toggle in **General -> Kill Stealer**.
2. Assign **Combo Key**. All new hotkeys start unbound. Start with **Combo Mode -> Auto**, **First Move Stance -> Auto** and **Auto combo spending -> Adaptive**.
3. Aim near a hero and hold the key. Releasing stops new combo orders. A cast already in progress can finish. Defense has separate switches.
4. Optionally bind **Tree Escape**. Manual Echo Slash uses your regular Dota key.

Under target selection, **Adaptive** keeps the chosen enemy and looks near your cursor for a replacement if the target is lost or very far away. **Hold** stays on one target for the entire press. **Cursor** follows your aim.

In Auto with Adaptive targeting, point at another available enemy if the current visible target has been unavailable for 0.55 s. The new target must be within 160 units of your cursor. This preserves Eul timing, TP handling and the return to your original target after R.

## When Kez is silenced

Keep holding the combo key. Once the silence ends, Kez rechecks the next step. Releasing the key stops new combo orders. A new press starts the sequence from the beginning.

- With **Orbwalk Between Spells** enabled, Kez can attack or approach while a spell is blocked. Disarm, restricted orders or an unsafe path may leave him waiting. Turning orbwalk off leaves additional attacks and movement to you.
- In both builder modes, silence alone keeps an otherwise ready spell in the sequence. **Skip CD** can still skip unavailable spells due to cooldown or insufficient mana. **Strict** waits for each required step. If a target has moved away during silence, check your range.
- Kez checks whether the effect can be dispelled. Manta and Disperser need to be enabled and ready. Strict slots preserve the order of a Manta planned for later during ordinary combo execution. Emergency saves and dodges follow their own settings.
- When a silence overlaps a cast order, the script checks cast phase, effects, mana and cooldown. It can retry an interrupted step if the order failed. A spell already spent will not be issued again for that step.

## Running a single dodger

Open **Main Settings -> Umbrella Dodger**. When both dodgers are active we recommend leaving Kez Pro in charge. Click **On · Turn off for all heroes** to disable Umbrella’s built-in Dodger globally. Use **Off · Turn on for all heroes** to restore it. This change persists across hero switches. Kez Pro changes this setting only on a direct click.

**Open Dodger** takes you to the original setting. If the switch is unavailable, check **General -> Main -> Dodger -> Main -> General -> Enable**. Loading a Kez profile leaves Umbrella Dodger unchanged.

With both dodgers enabled, Kez Pro checks the incoming spell and the responses available in Umbrella. If Katana R or a matching parry is enabled and ready for that spell, Kez Pro can defer to Umbrella. It checks again after switching weapons. A lethal-only rule, a known chance below 100%, or a missing rule alone cannot trigger a handoff.

If an offensive hook would overlap Umbrella’s expected response, Kez Pro waits and keeps the W step in your slot. The combo can resume on the same key press if the enemy cancels the cast or Umbrella’s response becomes unavailable. A short hook that can finish in time still goes through. The trace labels this pause `native_contact`.

**Use a single dodger to prioritize lower-cost responses.** Umbrella uses its own action order and can spend R even if W is ready. Some of its orders are invisible to other scripts. Kez Pro leaves those priorities unchanged.

Kez Pro separates its automatic W and R. It holds R during an observed hook flight or pull and can use a fallback if the first order fails. A slot can still use W followed by R after arrival. Player input and queued orders take priority.

## Choosing defenses for the draft

While playing Kez open **Main Settings -> Draft defenses**. Click an icon to toggle it. Icons use the current Umbrella theme. Each row shows how many are enabled. Hover to see the name and current state. Empty rows are hidden.

| Row | What it allows |
| --- | --- |
| Dodge | Respond to the selected spell using available evasion options. Requires **Auto-Dodge**. |
| Parry with E | Allow Sai E against marked attacks. Requires both **Auto-Dodge** and **Attack Parry (E)**. |
| Hero attacks | Parry basic attacks from selected heroes according to the active parry mode and damage settings. |

For a **parry-only** response to Stifling Dagger, enable its E icon and disable its Dodge icon. If E is unavailable, Kez will skip the fallback dodge for that dagger. Turn off both icons to ignore it entirely. The Phantom Assassin portrait controls basic attacks separately. **Auto-Save** can still respond to a risk of death.

An enemy Rubick adds eligible allied spells, including Kez’s Talon Toss. An enemy Morphling adds potential copies of basic spells. The tooltip distinguishes potential copies from detected ones. One setting covers all casters of the same spell. The list refreshes while the menu is open. Exclusions are saved in the Kez profile. **Enable all shown here** resets only visible exclusions.

## Setting up a combo

The compact **Kez** panel starts near the right edge. Click the header to expand or collapse it, or drag the header to move it. It shifts below an open update card automatically, yields clicks while the Dota shop is open, and blocks right-click pass-through. If hidden, check the main HUD setting and **Panel Settings -> HUD and World Visuals -> Quick Combo Panel**. Close the Umbrella menu to interact with this panel.

| Control | What it does |
| --- | --- |
| Auto and 1-4 | Select the combat mode. During a press the current mode is underlined. A change applies on the next press. |
| Two Q W E R rows | Enable individual skills for Auto. Katana is on top and Sai is below. Hover for names and status. |
| Edit | Opens the selected slot or the Auto page. Editor tabs choose which sequence to edit. The active combat mode is shown separately. |
| Empty | Add steps in the editor or select Auto. |
| Needs Aghs | Both ultimates are in this sequence. They share a cooldown without Scepter. Your step order is preserved. |

The editor also opens from **Configs -> Custom Combo Builder -> Open / Close Combo Builder**. Click an icon to add a step, drag to reorder, or right-click a step to remove it. Choose automatic stance switching and smart items as needed. Strict execution waits for the current required step. Skip-on-cooldown execution can advance to an available step.

If Kez opens with invisibility without Scepter, check the selected slot. The factory sequence in slot 1 includes both ultimates. For a simpler opener, select a slot and choose **Pro Combo Preset**. Check the destination slot on the load button.

- **Katana Q + W** starts with a slash when the target is already in line.
- **Katana W + Q** closes the gap first.

Both options leave the ultimate decision to Auto. Add an explicit R step to request it as part of your sequence. After the last step, Auto uses your spending policy again. A new press restarts the slot. The editor supports undoing the last preset replacement.

## How Auto chooses

Katana offers a line attack, a gap closer and a way to cash in accumulated bleed. Sai provides rapid attacks, silence and parry. Each pair of abilities normally shares a cooldown. After a stance switch with Scepter, Kez checks the window for using a paired ability.

- **First Move Stance** considers distance, time to the first hit, attack speed, mana, control and known escapes. An early silence can help against a mobile target. Falcon Rush into Katana can be useful for extended attacks. You can set a preferred stance. Emergency saves, kills and interrupts can take priority.
- **Auto combo spending** sets how far to look for cheaper options. Adaptive checks one or two attacks, Talon Toss, Toss plus an attack and Echo Slash. Economy also considers a third hit on a held enemy. Aggressive moves sooner into the usual opener. Use the priority list to bypass ordinary economy checks on specific enemies.
- **Raptor Dance** evaluates individual strikes, movement, armor, barriers and saves. In Adaptive and Economy Auto modes, Kez can also spare R on a single target when 1-2 safe basic attacks can finish it in time. When healing is the only reason to use Dance, Shard Katana E may take priority against one disabled enemy if the bleed alone secures the kill and heals enough. Extra enemies, incoming threats and damage reflection can change the decision.
- **E before dispel** is on by default in **Auto**. Open the **Smart Katana (E)** gear. In Katana stance, Kez can spend the full bleed threshold if the target has Press the Attack or Aphotic Shield ready. During their cast or the delay before Dark Pact pulses, half the threshold is enough (minimum 100). The defaults are 350 and 175. Kez checks whether E can land in time. Custom slots are unaffected.
- **Raven's Veil** weighs whether Kez can use the mark. Group Veil against 3+ unmarked enemies is not blocked by primary-target flags. Spiked Carapace and easy 2-hit finishes during a long stun are respected.
- **Katana Q on Veil marks**. Open **Combo Settings -> Kez Abilities -> Raven's Veil -> gear**. This option is on by default. Select **Auto**, **Adaptive** spending and **Smart** Veil. Enable Sai R and Katana Q. Choose **Auto** or **Sai** as your opening stance.
  - Kez can open with Veil when the first marked slash can finish the target and an unmarked slash would fall short. In a fight, Kez looks for a line through the selected target and at least one other enemy hero. He waits for his own mark and checks the direction again before casting Q.
  - Orbwalking allows a short approach under Veil if the target is just beyond Q range. Low health, an urgent silence or a long wait for Switch Discipline keeps the regular combo in control. Without Scepter, start in Sai with D ready for the easiest setup. The two ultimates share cooldowns, so Kez prioritizes healing at low health.
  - Releasing combo, changing targets or issuing a manual order clears the sequence. Manual Q and custom slots keep their usual behavior. Turning the option off leaves normal Veil logic in place.
- **Blink behind -> Katana E** with Shard swaps to Katana before blinking when possible, falls back to normal Blink within E range if the rear spot is blocked, and avoids deadlocking in strict mode if the enemy turns around.
- **Silence before an escape**. During Falcon Rush without Scepter, swapping to Katana may cost Kez a chance to silence. If a learned escape is about to come off cooldown and Talon Toss can land first, Kez can use Sai W before swapping. Custom slots and explicit opening preferences still apply.

## Movement during Raptor Dance

Open **Combo Settings -> Kez Abilities -> Raptor Dance -> gear -> Movement during R**. This option controls positioning. The main Raptor Dance menu still decides when to cast.

| Mode | Positioning |
| --- | --- |
| Adaptive (default) | Keeps valuable hits on the combo target and looks for additional heroes within reach. At low HP, expected healing matters more. |
| Focus target | Follows the selected enemy if moving can secure another strike. Ignores opportunities to hit other enemies. |
| Maximize AoE | Favors more useful hits across the group. May sacrifice hits on the main target. |
| Off | Leaves movement during R to you. |

Hold the combo key in Auto or a custom slot. Kez may take a short step before casting if that improves coverage. Urgent healing takes priority. Kez stands still through the windup. As the strikes land, he evaluates enemy movement, expiring disables, radius and remaining hits. When moving offers no advantage, staying in place is intentional.

After the strikes, Kez resumes the original target if it is alive, visible and within reach. Normal targeting rules apply if it is lost. Releasing the key, issuing a manual order or switching to escape ends the assist. Manual R, automatic dodges and automatic saves never start this movement.

## Manual control and defense

**Combo Settings -> Kez Abilities -> Manual Katana Q to cursor** is on by default. Open the gear to set **Turn time limit** from 450 to 1000 ms. By default Kez has up to one second from the key press. He casts as soon as he faces the clicked point. If the turn stalls, he may make up to two short corrections within the original travel limit. Stop or another order cancels the turn. Shift queues stay under game control. Keep the equivalent built-in Kez setting off. Look for `manual_Q` in the combat trace.

The same gear includes **Facing tolerance** from 2 to 12°, with 10° as the default. Lower values favor precision. A wider angle can release Q sooner after turning if the slash is wide enough. Auto, slot and escape turns are limited to two attempts. If the turn fails, Auto can use another action. A flexible slot may skip the step while a strict slot keeps your order and shows a reason.

**Check damage range** in the manual Q gear is off by default. A distant click sets the direction. Turn this on to skip Q if the clicked point is beyond the slash. Kez checks distance before turning and checks the original point against the damage area again before casting. This does not predict an enemy’s movement. Shift and automatic actions are unaffected.

Check individual switches under **Dodge, Parry & Save**.

- **Attack Parry (E)** checks turn time, stance change, cooldown and mana before reserving a parry against Phantom Assassin’s dagger. If the parry fails to start and the projectile is still approaching, an item may be available as a fallback. Against Stifling Dagger, Kez allows up to four ticks for confirmation when there is still time for a retry.
- **Exit after block in combo** in the **Attack Parry (E)** gear is on by default. To keep your guard outside combo, disable **Instant Parry Cancel** and leave this option on. While combo is held, Kez Pro ends its own auto-parry after a confirmed block unless a dangerous follow-up is expected. Manual E and explicit parry steps in slots remain under your control.
- **Auto Dodge** checks whether a sidestep, Q or Claw to a tree clears a line. To disjoint an eligible projectile it compares Flicker, Blink and Manta by cooldown, mana, turn and time to impact. Disabled inventory items stay disabled.
- **Assassinate**. A targeting mark may disappear without a shot. Raven’s Veil cannot hide Kez from the bullet. When a dangerous shot has no cheaper answer, Kez can time Katana R for the first 0.2 s of protection. Latency and stance affect that window. Other nearby attackers may separately trigger a heal.
- **Glimpse and X Marks the Spot** handles returns. **Claw to a tree vs Glimpse** has a separate switch. From Sai, Kez prepares Katana early for Glimpse. A tree with an open window takes priority over one that requires waiting. If a tree is about to become too close, Kez can use an available Q instead.
- **Diagonal Q vs Tornado** requires Q dodges. Kez waits for Katana to appear after switching. **Side hook vs Tornado** requires the caster to be visible, stationary and off the projectile line, with a clear escape path. Kez checks a sidestep, a tree and safe Q first. Head-on hooks are blocked.
- **Auto Save** weighs incoming danger against healing and available items. Other safeguards cover damage reflection, blocked healing, spell block, Lotus, Counterspell, Spiked Carapace, Rupture, Dream Coil, Chronosphere and Black Hole.
- **Tree Escape** looks for a suitable tree toward your cursor. Configure fallback tools separately.

Playstyle presets are in the **Enable** gear. Applying **Aggressive** restores standard defense and escape permissions. **Balanced** and **Safe** preserve those switches.

## Items, HUD and profiles

Use the right column under **Main Settings** to configure item use, team items, conditions and Linken's breakers. Dagon can execute ethereal targets. Vanguard/Crimson block uses Kez's melee attack type against ranged attackers.

The **Off-Stance CDs Panel** starts hidden. Use its gear to select Q, W, E, R and the Scepter window.

**Configs** supports named profiles, full `KEZCFG1` codes and older `KEZ1` slots. Imports leave your keybinds alone. The updater card adapts to light and dark Umbrella themes, tracks consecutive versions accurately and allows retrying after a failed download.

## How Kez chooses a defense

Hover over each icon in **Main Settings -> Draft defenses** for timing and targeting conditions. These reactions use the existing switches and need no new key.

| Incoming threat | Response | Limits |
| --- | --- | --- |
| Stifling Dagger, Acorn Shot | Face the attack with Sai E. A fallback dodge can be enabled separately. | Turn on **Auto-Dodge** and **Attack Parry (E)**. In Auto, enable E in the Sai row. |
| Tree Throw, Anchor Smash, God's Rebuke, Boundless Strike, Starbreaker | Check the direct target, radius, cone, line or next hammer swing. Kez keeps parrying between swings while Starbreaker continues. | Only the attack is considered for parry. Stuns, knockback and splash can still apply. |
| Charge of Darkness and Nether Strike | Aim Katana W at Spirit Breaker or a suitable tree. Time W so the hook is airborne at impact and can pull Kez afterwards. Damage and a stun are still possible. | **Hook Spirit Breaker** and **Dodge with Claw to Tree** are independent under **Auto-Dodge**. Unclear targets are skipped. |
| Phantom Embrace | Try to start Katana R just before latch, checking the phantom's motion and nearby allies. | Too late once attached. The ultimate can go on cooldown. |
| Blast Off! and Enchant Totem | Estimate the landing position and try to leave the area first. Aftershock must be active, including when Earthshaker casts in place. | The empowered attack is separate. A canceled leap or a miss alone should not trigger R. |
| Viper Strike | Check available items if the projectile allows a disjoint. Otherwise time protection for impact. | Speed alone cannot turn an ordinary attack into an ultimate. |
| Life Break and Homing Missile | Time protection for contact. Check rocket launch, movement, closing speed and alternate targets. | Kez skips Blink as a disjoint. A stationary or destroyed rocket alone should not trigger R. |

For a single imminent threat, Kez can briefly reserve Katana R for contact. With orbwalking enabled, an attack in range may still fit. Canceling the cast or losing the target releases the reservation. When Manta is ready and its protection can cover the impact, Kez can wait for that window and keep R.

Dodge switches are independent of combos and HP saves. Budget the full cost of R against Techies. Grimstroke’s phantom can interrupt a cast. Blast Off does not guarantee a cancellation.

## Reporting a problem

Enable **Debug Combat Trace** in the **Main Settings -> Enable** gear before reproducing the issue. Find `[KezPro]` entries in the relevant session of `debug.log`. `TRACK` records a projectile, `PLAN` explains the choice, `ORDER` is a Kez Pro order, `OBSERVED` records an observed command and `EFFECT` indicates an observed effect. Compare with HP and video timing. Disable tracing afterwards.

If combo pauses while held, look for `WAIT combo` and check elapsed time, target, slot and step. `YIELD combo_Q` and `YIELD combo_D` report turns or weapon swaps that yielded control. Recovery between attacks is a normal wait.

`YIELD` shows that Kez Pro deferred based on settings. It cannot confirm what another script cast. `OVERLAP` marks an R effect during the estimated flight of an observed hook or an active pull. `unknown` means order attribution was unavailable. For Spirit Breaker, `shot_dt`, `pull_dt`, `stun_dt` and `R_dt` in `CHECK` are seconds since the W order. A value of -1 means the event was not observed. `hp_low` is the largest observed health drop in that interval, regardless of damage source.

For a late W on Spirit Breaker, `STOP ... own_W_not_started` means Kez tried once to clear his own unconfirmed hook during the stun. A newer order takes precedence. `SAMPLE` records timing observations for the switch and hook release.

During a combo, `BEGIN silence` records the source, slot, step, orbwalk setting, whether a full dispel is possible and whether items are muted. `ORDER silence` marks an item attempt. `silence_unconfirmed` means the script stopped waiting for an unconfirmed cast of its own. `END silence` marks when the script observed the silence ending.

The `CHECK kez_raptor_dance` entry for manual casts reports observed order intervals, cast phase, protection, cooldown, mana change and debuffs before and after the cast. An interval of -1 means that the corresponding order was not observed. Mana change includes regeneration and other costs.

For ultimate movement, look for `R_move`. `STEP` marks a short approach, `START` the strike phase, `MOVE` a change of position, `RETRY` one retry if Kez stays still and `END` the end of the sequence. `hits`, `gain` and `primary` are predictions. Verify actual hits in the game.
