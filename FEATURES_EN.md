# Better Kez (`kez_pro.lua`) - Full Feature Guide

[Русский](FEATURES.md) | English | [README](README.md) | [Changelog](CHANGELOG.md)

> **Status: early open beta (v1.0.0).** This script has mainly been verified in offline models and Demo Hero. Expect bugs and rough edges in real matches. If you run into an issue, please attach a short clip, what happened, and `debug.log` (enable **Debug Combat Trace** under **Main Settings -> Enable -> Gear**) right after closing the game.

---

## Quick Start & Compatibility

- **Menu Path:** `Heroes -> Hero List -> Kez Pro` (4 tabs: **Main Settings**, **Combo Settings**, **Configs**, **Panel Settings**).
- **All binds default to empty:** a fresh install captures zero keys. Bind at least **Combo Key**; **Tree Escape** and **Triple stack** are optional.
- **Important:** make sure to **disable Umbrella's built-in Kez script** (`Heroes -> Hero List -> Kez -> Main Settings -> Enable`) so orders do not conflict.
- **Kill Stealer:** built-in `General -> Kill Stealer` may interrupt attacks or consume the same Linken's Sphere breaker. If conflicts occur, turn off the main `Enable` toggle in `General -> Kill Stealer` during matches.
- **No autofarm:** Triple Stack only runs manually while holding its separate key.
- Inside **Main Settings -> Enable -> Gear**, you can apply playstyle presets (**Aggressive**, **Balanced**, **Safe**), tune manual `Stop`/`Hold` pause, and toggle **Debug Combat Trace** (off by default).

---

## 1. Adaptive Combo & Spending Policies

- **Target Modes:** `Adaptive` (keeps the target and picks a new one near cursor if lost or too far), `Hold` (locks one enemy until you release the key), and `Cursor`.
- **Three Auto Spending Policies:**
  - `Adaptive` (default): before spending a full burst, checks whether up to two basic hits, `Talon Toss`, `Toss + hit`, or one `Echo Slash` can already finish the enemy, factoring armor, barriers, mana, healing, stick charges, and reachable saves.
  - `Aggressive`: standard fast opener without extra conservation (defensive guards stay active).
  - `Economy`: also evaluates a third attack on an immobilized target when enough time remains.
- **Priority Targets (`Do not hold back`):** flag specific enemy heroes for the current match to always use the aggressive opener against them.
- **Orbwalk & Continuity:** weaves attacks and chasing between spells without cancelling windups, using hull-aware reach and latency.
- **Control & TP Interrupts:** avoids stacking redundant hard CC, distinguishes TP from regular channels (never wastes silence on TP, checks mark timing and quick lethal damage).

---

## 2. Two Stances, Scepter & Shard

- **First Move Stance (`Auto`, `Katana`, `Sai`):** prefers Sai `W` against targets with a ready escape and Katana when the target is already locked down.
- **Scepter 3s Cycle Discipline:** after switching weapons, checks the Scepter window before burning a paired cooldown.
- **Falcon -> Katana:** swaps into Katana during `Falcon Rush` for longer reach and bleed application.
- **Smart Kazurai Katana (E):** accounts for stored bleed damage, armor, and barriers for lethal executes, Shard lifesteal (excluding damage absorbed by shields), and expiring bleed stacks.
- **Blink Behind -> Katana E (Shard):** validates the rear cone, safe landing, range, and defenses, then re-checks everything after blinking.
- **Smart Raptor Dance (Katana R):** simulates each strike against targets leaving control, counts heal only from real targets, and weighs reflection risk. A passive bystander next to a fleeing target does not waste R.
- **Smart Raven's Veil (Sai R):** in `Smart` mode, compares the mark value against quick attacks, mana, and enemy responses; a passive second hero does not justify R.

---

## 3. Combo Builder & Config Profiles

- **4 Custom Slots:** drag-and-drop visual editor with tooltips for all 8 skills, `Auto-Swap D`, `Smart Items`, `Strict` / `Skip CD` modes, and one-step Undo.
- **Sequence Protection:** each new press starts from step 1; Auto spending policy never rewrites manual slot order.
- **Full Configs (`KEZCFG1` + legacy `KEZ1:`):** save, load, rename, delete, reset to default, import, and export without overwriting your hotkeys.

---

## 4. Defense, Dodge, Parry & Mobility

- **Smart Attack Parry (Sai E):** `Dangerous Only` (crits, empowered/lethal hits, and hits filling the Madness meter), `Dangerous + Heavy`, and `All Hero Hits`. Includes instant cancel after proc or enemy fake-swing and respects manual pause and invisibility.
- **Auto-Dodge:** coexists with Umbrella's built-in Dodger (yields when built-in Dodger is handling the threat). Prefers stepping off linear threats when possible. Supports `Raven's Veil`, `Raptor Dance`, items (`Blink`, `Flicker`, `Manta`, `Eul`, `Wind Waker`, `BKB`, `Minotaur Horn`), side `Echo Slash`, and tree Grappling Claw (validating flight, pull time, and safe landing).
- **Optional Dodge Modules (under Gear):**
  - `Glimpse and X`: tracks forced return and attempts a safe tree Claw or `Echo Slash`.
  - `Claw vs Tornado`: tries counter-`W` onto Invoker (or angled `Q`) when walking out is not enough.
  - `Supernova and Wheel`: watches visible Phoenix egg detonation timing and turns away from Ringmaster's Wheel.
- **Smart Auto-Save:** verifies real incoming threat before spending `Satanic`, `BKB`, `Manta`, `Flicker`, `Minotaur Horn`, Shard `Katana E`, `Raptor Dance`, or `Raven's Veil`, accounting for healing denial and lethal `Blade Mail` return.
- **Counter-Mechanic Guards:** configurable Linken's pop order (never uses `Urn`, `Vessel`, or `Essence Distiller`), `Lotus Orb` / `Counterspell` awareness, `Nyx` Carapace timing, `Blade Mail`, `Rupture`, `Dream Coil`, `Chronosphere`, enemy `Black Hole`, fresh invis protection, and `Silver Edge` Break opener.
- **Tree Escape:** claws to the best active tree toward cursor with safe fallbacks (optionally swapping to Sai and using `Falcon Rush` against lasting slows).

---

## 5. Optional Manual Triple Stack

- Bind **Triple stack** separately. This is not autofarm: one hold performs at most one attempt.
- **Before :43**, tap the key (with HUD on) to place a starting marker on the minimap without moving Kez.
- Stand on the marker in Katana with `Q`, `W`, and mana for both, then **hold the key at :43-:47**. Releasing stops immediately.
- Displays clear/blocked/unseen box checks separately from confirmed stack counter increases.

---

## 6. Patch 7.42 Items, HUD & Auto-Updater

- **Native Umbrella Items Layout:** 4 right-column rows (`Items Usage` with 5 categories and 18 active Patch 7.42 neutral items, `Team Items`, `Items Conditions`, `Linken Breaker`).
- **Blood Grenade & Essence Distiller:** grenade tracks safe HP after throw and flight time; `Essence Distiller` ally healing has its own independent toggle.
- **Clickable Inventory Badges:** `ON`, `OFF`, and `POP` badges on inventory and neutral slots (optional `Ctrl` modifier) without breaking drag-and-drop or `Alt`-pings.
- **Minimal HUD:** compact off-stance cooldown + Scepter window strip is off by default; clean target marker (`Chevron` / `Ring` / `Off`). Overlays hide under the open menu.
- **6-Source Auto-Updater:** checks GitHub Raw, jsDelivr API, GitHub API, and 3 tagged CDN mirrors, downloads strictly from the release tag, validates syntax/version/size before atomic replacement with backup, and warns about duplicate files in `scripts`.
