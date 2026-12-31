# Kez Pro 1.1.0 · Player guide

[Русский](FEATURES.md) · English

This guide covers **v1.1.0** (build 17). Reload Lua in Umbrella after replacing the script.

## First use

1. Open **Heroes -> Hero List -> Kez Pro -> Main Settings**. Disable overlapping combo and cursor-turn features in the built-in Kez script.
2. Assign **Combo Key**. All new hotkeys start unbound. Start with **Combo Mode -> Auto**, **First Move Stance -> Auto** and **Auto combo spending -> Adaptive**.
3. Aim near a hero and hold the key. Releasing stops new combo orders. A cast already in progress can finish. Defense has separate switches.
4. Bind **Tree Escape** and **Triple stack** only if you want to use them. Manual Echo Slash uses your regular Dota key.

Under target selection, **Adaptive** keeps the chosen enemy and looks near your cursor for a replacement if the target is lost or very far away. **Hold** stays on one target for the entire press. **Cursor** follows your aim.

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
- **Raptor Dance** evaluates individual strikes. Instant finishes (Katana E / Toss / Echo) outrank R when HP is not critical. Low-HP healing counts any real enemy in range. Blade Mail reflection under blocked healing is guarded even above 60% HP.
- **Raven's Veil** weighs whether Kez can use the mark. Group Veil against 3+ unmarked enemies is not blocked by primary-target flags. Spiked Carapace and easy 2-hit finishes during a long stun are respected.
- **Blink behind -> Katana E** with Shard swaps to Katana before blinking when possible, falls back to normal Blink within E range if the rear spot is blocked, and avoids deadlocking in strict mode if the enemy turns around.

## Manual control and defense

**Combo Settings -> Kez Abilities -> Manual Katana Q to cursor** is on for fresh installs. Turning handles movement and walls (short steps down to 48/28/18), ignores stale post-Blink/W casts, and never blocks dodge, parry or saves even when the option is disabled. Stop or another order cancels the turn.

Check individual switches under **Dodge, Parry & Save**.

- **Attack Parry (E)** reserves the free parry window against Phantom Assassin's dagger at 520-1200 range so Manta, Blink and Veil are saved. Concurrent unparryable stuns take dodge priority. Brief menu or chat interruptions during parry verification no longer lock out retries or Manta fallback.
- **Auto Dodge** checks existing movement first. Linear wave checks cover Hoodwink Sharpshooter with trailing exit support.
- **Glimpse and X** controls the response to a return. **Claw to a tree vs Glimpse** is a separate permission. Allied Glimpse particle attachments are cleared cleanly.
- **Diagonal Q vs Tornado** requires Q dodges. **W on Invoker (experimental)** starts off.
- **Auto Save** weighs incoming danger against healing and available items. Other safeguards cover damage reflection, blocked healing, spell block, Lotus, Counterspell, Spiked Carapace, Rupture, Dream Coil, Chronosphere and Black Hole.
- **Tree Escape** looks for a suitable tree toward your cursor. Configure fallback tools separately.

Playstyle presets are in the **Enable** gear. Applying **Aggressive** restores standard defense and escape permissions. **Balanced** and **Safe** preserve those switches.

## Items, HUD and profiles

Use the right column under **Main Settings** to configure item use, team items, conditions and Linken's breakers. Dagon can execute ethereal targets. Vanguard/Crimson block uses Kez's melee attack type against ranged attackers.

The **Off-Stance CDs Panel** starts hidden. Use its gear to select Q, W, E, R and the Scepter window.

**Configs** supports named profiles, full `KEZCFG1` codes and older `KEZ1` slots. Imports leave your keybinds alone. The updater card adapts to light and dark Umbrella themes, tracks consecutive versions accurately and allows retrying after a failed download.

## Triple stack

Tap the key before **:43** with the HUD enabled to preview the start marker. Kez stays still. Go to the marker with Katana, ready Q and W, and enough mana. Press and hold again between **:43 and :47**. Release to regain control. There is no automatic farming.

## Reporting a problem

Enable **Debug Combat Trace** in the **Main Settings -> Enable** gear before reproducing it. A short clip and the matching `build=17` section from `debug.log` help. Confirm the outcome in game. Disable tracing afterwards.
