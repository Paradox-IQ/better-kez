local qLocalization = (function()
	local lib = {}

	local a = function(...)
		return ...
	end

	local state = {
		lang = Menu.Find("SettingsHidden", "", "", "", "Main", "Language"),
		instances = {},
	}

	local setters = {
		ToolTip = "tooltip",
	}

	local helpers
	do
		helpers = {
			resolve = a(function(root, path)
				if type(path) ~= "string" or path == "" or path:sub(1, 1) == "." or path:sub(-1) == "." or path:find("..", 1, true) then
					return nil
				end

				for key in path:gmatch("[^.]+") do
					if type(root) ~= "table" then
						return nil
					end

					root = root[key]
				end

				if type(root) == "string" then return root end
				return nil
			end),

			is_object = a(function(value)
				return type(value) == "table" or type(value) == "userdata"
			end),

			has_method = a(function(object, name)
				return helpers.is_object(object) and type(object[name]) == "function"
			end),

			is_menu_object = a(function(value)
				return helpers.has_method(value, "Name") and helpers.has_method(value, "Type")
			end),

			is_list = a(function(value)
				if type(value) ~= "table" or #value == 0 then
					return false
				end

				for i = 1, #value do
					if type(value[i]) ~= "string" then
						return false
					end
				end

				return true
			end),

			is_indexed_list = a(function(object)
				return helpers.has_method(object, "List") and not helpers.has_method(object, "ListEnabled")
			end),
		}
	end

	function lib.new(translations)
		local languages = {}

		for i, name in ipairs(state.lang and state.lang:List() or {}) do
			local code = name:match("%a+")
			if code then languages[i - 1] = code end
		end

		local localization = {
			translations = translations,
			languages = languages,
			objects = {},
			targets = setmetatable({}, { __mode = "k" }),
		}

		local methods
		do
			methods = {
				get_language = a(function(language_index)
					if language_index == nil and state.lang then
						language_index = state.lang:Get()
					end

					local code = localization.languages[language_index]
					if not code then return "en" end
					if localization.translations[code] then return code end
					code = code:lower()
					if localization.translations[code] then return code end
					code = code:sub(1, 2)
					return localization.translations[code] and code or "en"
				end),

				localize = a(function(path, language_index)
					if type(path) ~= "string" then
						return path
					end

					local language = methods.get_language(language_index)

					return helpers.resolve(localization.translations[language], path)
						or helpers.resolve(localization.translations.en, path)
						or path
				end),

				has = a(function(path)
					if type(path) ~= "string" or path == "" then return false end
					for _, dictionary in pairs(localization.translations) do
						if helpers.resolve(dictionary, path) ~= nil then return true end
					end
					return false
				end),

				localize_items = a(function(items, language_index)
					local result, localized = {}, false

					for i = 1, #items do
						local value = items[i]

						if methods.has(value) then
							result[i] = methods.localize(value, language_index)
							localized = true
						else
							result[i] = value
						end
					end

					return result, localized
				end),

				apply = a(function(object, kind, path, language_index)
					if kind == "label" then
						if methods.has(path) then
							object:ForceLocalization(methods.localize(path, language_index))
						end
					elseif kind == "tooltip" then
						object:ToolTip(methods.localize(path, language_index))
					elseif kind == "items" then
						local value = object:Get()

						object:Update((methods.localize_items(path, language_index)))
						object:Set(value)
					end
				end),

				track = a(function(object, kind, path, apply_now)
					local record = localization.objects[object]

					if path == nil then
						if record then
							record[kind] = nil
							if next(record) == nil then localization.objects[object] = nil end
						end
						return
					end

					if record == nil then
						record = {}
						localization.objects[object] = record
					end

					record[kind] = path

					if apply_now then
						methods.apply(object, kind, path)
					end
				end),

				register = a(function(object, path)
					object = localization.targets[object] or object
					if type(path) ~= "string" or path == "" or not helpers.has_method(object, "ForceLocalization") then
						return
					end

					methods.track(object, "label", path, true)
				end),

				update = a(function(language_index)
					for object, record in pairs(localization.objects) do
						for kind, path in pairs(record) do
							methods.apply(object, kind, path, language_index)
						end
					end
				end),

				wrap = a(function(target, bind_self)
					if not helpers.is_object(target) then
						return target
					end
					target = localization.targets[target] or target

					local proxy

					proxy = setmetatable({}, {
						__index = function(_, key)
							local member = target[key]

							if type(member) ~= "function" then
								return member
							end

							return function(...)
								local args = table.pack(...)

								if bind_self and args[1] == proxy then
									table.move(args, 2, args.n, 1)
									args[args.n] = nil
									args.n = args.n - 1
								end

								if key == "Switch" and args.n < 2 then
									args[2] = false
									args.n = 2
								end

								local name_path, item_paths, setter_path
								local update_items = key == "Update" and helpers.is_indexed_list(target)

								if setters[key] then
									if methods.has(args[1]) then
										setter_path = args[1]
										args[1] = methods.localize(args[1])
									end
								else
									local name_index = bind_self and 1 or args.n

									if methods.has(args[name_index]) then
										name_path = args[name_index]
									end

									local items_index

									if key == "Combo" then
										items_index = 2
									elseif update_items then
										items_index = 1
									end

									if items_index ~= nil and helpers.is_list(args[items_index]) then
										local items, localized = methods.localize_items(args[items_index])

										if localized then
											item_paths = table.move(args[items_index], 1, #items, 1, {})
											args[items_index] = items
										end
									end
								end

								local results

								if bind_self then
									results = table.pack(member(target, table.unpack(args, 1, args.n)))
								else
									results = table.pack(member(table.unpack(args, 1, args.n)))
								end

								if setters[key] and args.n > 0 then
									methods.track(target, setters[key], setter_path, false)
								elseif update_items and args.n > 0 then
									methods.track(target, "items", item_paths, false)
									item_paths = nil
								end

								for i = 1, results.n do
									local result = results[i]

									if helpers.is_menu_object(result) then
										if name_path then
											methods.register(result, name_path)
										end

										if item_paths then
											methods.track(result, "items", item_paths, false)
											item_paths = nil
										end

										results[i] = methods.wrap(result, true)
									end
								end

								if item_paths then
									methods.track(target, "items", item_paths, false)
								end

								return table.unpack(results, 1, results.n)
							end
						end,

						__newindex = function(_, key, value)
							target[key] = value
						end,
					})

					localization.targets[proxy] = target
					return proxy
				end),
			}
		end

		state.instances[methods] = true

		return {
			GetLanguage = methods.get_language,

			Get = methods.localize,
			Localize = methods.localize,

			Update = methods.update,
			Register = methods.register,

			Wrap = methods.wrap,

			WrapLibrary = function(library)
				return methods.wrap(library, false)
			end,
		}
	end

	if state.lang then
		state.lang:SetCallback(function(this)
			local language_index = this:Get()

			for methods in pairs(state.instances) do
				methods.update(language_index)
			end
		end, true)
	end

	return lib
end)()

local localization = qLocalization.new({
	en = {
		kez_group_main = "Hero and Keybinds",
		kez_group_items = "Items Settings",
		kez_group_skills = "Kez Abilities",
		kez_group_defense = "Dodge, Parry & Save",
		kez_group_builder = "Custom Combo Builder",
		kez_group_cfg = "Config Presets",
		kez_group_share = "Import and Export",
		kez_group_visuals = "HUD and World Visuals",
		kez_group_inv = "Inventory Badges",
		kez_group_update = "Updates and Changelog",

		kez_enable = "Enable",
		kez_enable_tip = "Master switch for Kez Pro.",
		kez_builtin_kez_warn = "Disable built-in Kez script!",
		kez_builtin_kez_warn_tip = "Turn off Heroes -> Hero List -> Kez -> Main Settings -> Enable so it does not send conflicting orders.",
		kez_ks_warn = "Kill Stealer is enabled.",
		kez_ks_warn_tip = "Kill Stealer may cast or stop attacks during your combo.\nDisable General -> Kill Stealer -> Enable if conflicts occur.",

		kez_gear_extra = "Style and Debug",
		kez_play_preset = "Playstyle Preset",
		kez_play_preset_tip = "Adjusts both ultimates, chase hook and combat thresholds.\nAggressive restores dodges, parries, saves and escapes. Other styles keep those settings.\nExperimental W on Invoker is always your choice.",
		kez_pp_aggro = "Aggressive (Default)",
		kez_pp_balanced = "Balanced",
		kez_pp_safe = "Safe",
		kez_apply_preset = "Apply Preset",
		kez_apply_preset_tip = "Aggressive restores dodges, parries, saves and escapes.\nAll styles keep your hotkeys, spending mode and item permissions.",
		kez_debug_trace = "Debug Combat Trace",
		kez_debug_trace_tip = "Logs combat decisions, defense settings and events, startup and combo summaries to debug.log. Off by default.",
		kez_manual_pause_ms = "Manual Input Pause",
		kez_manual_pause_ms_tip = "Pause duration in milliseconds after manual Stop/Hold.",

		kez_combo_key = "Combo Key",
		kez_combo_key_tip = "Hold to run Auto or the selected slot. Releasing stops new combo orders.\nChanges to the slot apply on the next press.",
		kez_escape_key = "Tree Escape",
		kez_escape_key_tip = "Hold to Grappling Claw to the best active tree toward cursor (with fallbacks).",

		kez_bind_combo_name = "Kez Pro: Combo",
		kez_bind_escape_name = "Kez Pro: Tree Escape",
		kez_stack_key = "Triple stack",
		kez_stack_key_tip = "With HUD on, tap before :43 to mark a starting point on the minimap.\nUse Katana with Q and W ready. Hold again at :43-:47. Release to stop. May switch to Sai on exit.",
		kez_bind_stack_name = "Kez Pro: Triple stack",
		kez_stack_start = "Start near a camp at :43-:47",
		kez_stack_approach = "Get close to the first camp’s creeps",
		kez_stack_clock = "First creeps spawn at 1:00",
		kez_stack_camps = "No camp data here",
		kez_stack_input = "Check movement speed and range",
		kez_stack_katana = "Need Katana without silence",
		kez_stack_buttons = "Need Echo, Claw and mana for both",
		kez_stack_geometry = "No reachable third camp",
		kez_stack_unsafe = "Unsafe route, pull stopped",
		kez_stack_lost = "No safe visible creep",
		kez_stack_timing = "Not enough time for the pull",
		kez_stack_cancel = "Control returned",
		kez_stack_miss = "Hit not confirmed",
		kez_stack_late = "Pull window closed",
		kez_stack_missed = "Camp check missed at :00",
		kez_stack_checking = "Waiting for your stack count",
		kez_stack_echo = "Could not line up Echo",
		kez_stack_claw = "Claw did not reach the camp",
		kez_stack_boxes = "Clear %d  ·  blocked %d  ·  unseen %d",
		kez_stack_preview = "Stand at the marker with Katana · press again at :43-:47",
		kez_stack_credit = "Camps credited to you  +%d",
		kez_stack_first = "First hit  :47",
		kez_stack_ranged = "Ranged camp · one attack  :%04.1f",
		kez_stack_second = "Second hit  :51",
		kez_stack_aim = "Second camp  ·  Echo  :55",
		kez_stack_dash = "Echo  ·  turn back",
		kez_stack_hook = "Third camp  ·  Claw  :56",
		kez_stack_flight = "Pull to third camp",
		kez_stack_exit = "Clear the spawn boxes  :00",

		kez_target_mode = "Target Mode",
		kez_target_mode_tip = "Adaptive can find another enemy near the cursor after losing a target or at over 1850 range.\nHold locks one enemy up to 2200 and never retargets during a press. Cursor follows your aim.",
		kez_tm_adaptive = "Adaptive",
		kez_tm_hold = "Hold",
		kez_tm_cursor = "Cursor",
		kez_cursor_radius = "Target Search Radius",
		kez_cursor_radius_tip = "Maximum distance from cursor to acquire a combat target.",
		kez_combo_slot_active = "Combo Mode",
		kez_combo_slot_active_tip = "Each new press starts from step 1. Strict order waits for the current step.\nChanges to the sequence apply on your next press.",
		kez_cs_auto = "Auto",
		kez_cs_1 = "Custom Slot 1",
		kez_cs_2 = "Custom Slot 2",
		kez_cs_3 = "Custom Slot 3",
		kez_cs_4 = "Custom Slot 4",
		kez_orbwalk = "Orbwalk Between Spells",
		kez_orbwalk_tip = "Weaves attacks and chasing movement without cancelling windup.",

		kez_lbl_items_usage = "Items Usage",
		kez_lbl_items_usage_tip = "Active combat and neutral items grouped by category.",
		kez_gear_items_usage = "Items Usage",
		kez_items_important = "Important Items",
		kez_items_important_tip = "Initiation, hard disables, BKB, Blink and Harpoon.\nDeselect to keep an item manual.",
		kez_items_semi = "Semi-important Items",
		kez_items_semi_tip = "Sustain, dispel, invis initiation, Shiva, Vessel and halberd.",
		kez_items_other = "Other Items",
		kez_items_other_tip = "Situational defense, Phase Boots, MoM, Eul, Atos and Dagon.",
		kez_items_extra = "Additional Items",
		kez_items_extra_tip = "Early charges (Urn, Distiller, Blood Grenade) and team auras.",
		kez_neutral_items = "Neutral Items",
		kez_neutral_items_tip = "Active Patch 7.42 combat neutral items (18 items).",

		kez_lbl_team_items = "Team Items",
		kez_lbl_team_items_tip = "Thresholds for Pipe, Crimson, Greaves, Bearing, Shiva and Distiller heal.",
		kez_gear_team_items = "Team Items",
		kez_team_pipe = "Pipe of Insight (allies)",
		kez_team_pipe_tip = "Minimum allied heroes (including self) in 1200u.",
		kez_team_crimson = "Crimson Guard (allies)",
		kez_team_crimson_tip = "Minimum allied heroes (including self) in 1200u.",
		kez_team_greaves = "Mek / Greaves (injured)",
		kez_team_greaves_tip = "Minimum injured allies (<= 75% HP) in 1200u.",
		kez_team_bearing = "Boots of Bearing (allies)",
		kez_team_bearing_tip = "Minimum allied heroes (including self) in 1200u.",
		kez_team_shivas = "Shiva's Guard (enemies)",
		kez_team_shivas_tip = "Minimum vulnerable enemies within blast radius.",
		kez_distiller_ally = "Essence Distiller Ally Heal",
		kez_distiller_ally_tip = "Independent toggle: heals injured allies even if offense toggle is off.",
		kez_distiller_ally_hp = "Distiller Heal Below, % HP",
		kez_distiller_ally_hp_tip = "Ally HP percentage threshold for Essence Distiller heal.",

		kez_lbl_items_cond = "Items Conditions",
		kez_lbl_items_cond_tip = "Global item switches and HP / distance thresholds.",
		kez_gear_items_cond = "Items Conditions",
		kez_items_enable = "Use Active Items",
		kez_items_enable_tip = "Master switch for active combat items.",
		kez_neutrals_enable = "Use Neutral Items",
		kez_neutrals_enable_tip = "Allow active Patch 7.42 neutral items in combat.",
		kez_bkb_distance = "BKB Threat Range",
		kez_bkb_distance_tip = "Use BKB when a capable enemy is within this range.",
		kez_satanic_hp = "Satanic Below, % HP",
		kez_satanic_hp_tip = "Activate Satanic in melee combat below this HP percentage.",
		kez_bloodstone_hp = "Bloodstone Below, % HP",
		kez_bloodstone_hp_tip = "Activate Bloodstone in combat below this HP percentage.",
		kez_blade_mail_hp = "Blade Mail Below, % HP",
		kez_blade_mail_hp_tip = "Activate Blade Mail in combat below this HP percentage.",
		kez_grenade_hp = "Min HP After Blood Grenade",
		kez_grenade_hp_tip = "Keep at least this much HP after paying 75 HP cost and losing the last grenade bonus.",
		kez_blink_min_dist = "Blink Min Distance",
		kez_blink_min_dist_tip = "Normal entry checks the distance to the enemy.\nBlink behind checks the distance to the landing point, so a nearby enemy can still qualify.",
		kez_blink_max_dist = "Blink Max Engage Distance",
		kez_blink_max_dist_tip = "Maximum range to initiate with Blink.",
		kez_blink_behind_e = "Blink Behind -> Katana E",
		kez_blink_behind_e_tip = "With Shard, blink behind for interrupts, kills, healing or expiring bleed.\nAlso applies to Blink immediately followed by Katana E in a slot. Recheck facing and range on landing.",
		kez_mom_safe = "Safe Mask of Madness",
		kez_mom_safe_tip = "Wait until key spells are on cooldown before casting Mask of Madness.",

		kez_lbl_linken = "Linken Breaker",
		kez_lbl_linken_tip = "Linken's Sphere pop priority and Lotus Orb / Counterspell protection.",
		kez_gear_linken = "Linken Breaker",
		kez_linken_enable = "Break Linken's Sphere",
		kez_linken_enable_tip = "Pop Linken's Sphere before key targeted abilities or items.",
		kez_linken_talon_pop = "Pop Linken with Talon Toss",
		kez_linken_talon_pop_tip = "Allow Talon Toss to pop Linken if no enabled item breaker is ready.",
		kez_reflect_safe = "Respect Lotus / Counterspell",
		kez_reflect_safe_tip = "Skip reflected targeted casts into active Lotus Orb or Counterspell.",
		kez_linken_items = "Linken Pop Order",
		kez_linken_items_tip = "Drag to set priority. Urn, Vessel and Essence Distiller never pop Linken.",

		kez_combo_abilities = "Combo Abilities",
		kez_manual_echo_cursor = "Manual Katana Q to cursor",
		kez_manual_echo_cursor_tip = "Use your normal Echo Slash key. Kez turns towards the cursor with a short step.\nStop or another order cancels the turn. Queued casts or unsafe steps keep normal aim.\nDisable the same option in the original Kez script.",
		kez_combo_abilities_tip = "Auto permissions. Katana R also permits dodging with Raptor. To parry in Auto,\nenable Sai E and Attack Parry. Manual slots and Escape have separate controls.",
		kez_aghs_cycle = "Aghs 3s Cycle",
		kez_aghs_cycle_tip = "After switching weapons, checks the Scepter window before spending a paired cooldown.\nStrict slots keep their step order.",
		kez_first_stance = "First Move Stance",
		kez_first_stance_tip = "Auto accounts for escape spells, distance and attack speed. A chosen stance takes priority\nover preserving a paired cooldown. Urgent kills, interrupts and saves can go first.",
		kez_spend = "Auto combo spending",
		kez_spend_tip = "Aggressive uses the usual opening.\nAdaptive checks up to two attacks, Toss, Toss plus a hit, or one Echo Slash.\nEconomy also considers a third hit on an immobilized target.\nCustom slots keep their order.",
		kez_spend_fast = "Aggressive",
		kez_spend_auto = "Adaptive",
		kez_spend_low = "Economy",
		kez_gear_spend = "Priority targets",
		kez_force_burst = "Do not hold back",
		kez_force_burst_tip = "Use the aggressive opener against the selected enemies this match.\nSurvival checks still apply. Does not switch targets.",
		kez_finish_hits = "Basic hits ×%d · %.1fs",
		kez_finish_toss = "Talon Toss · %.1fs",
		kez_finish_pair = "Toss + hit · %.1fs",
		kez_finish_echo = "Echo Slash · %.1fs",
		kez_finish_area = "Raptor · %d targets",
		kez_finish_lock = "Hex before Blink",
		kez_tp_wait = "TP · waiting for mark · %.1fs",
		kez_tp_contact = "TP · impact in %.1fs",
		kez_bld_block_return = "Lethal return damage",
		kez_fs_auto = "Auto",
		kez_fs_katana = "Katana",
		kez_fs_sai = "Sai",
		kez_falcon_katana_swap = "Falcon -> Katana",
		kez_falcon_katana_swap_tip = "Swaps to Katana after Falcon Rush to keep rush speed with bleed and 225u reach.",
		kez_katana_execute = "Smart Katana (E)",
		kez_katana_execute_tip = "Casts Katana E for lethal bleed burst, Shard backstab TP cancel, or expiring stacks.",
		kez_gear_katana = "Katana Settings",
		kez_katana_min_stacks = "Katana: Min Bleed",
		kez_katana_min_stacks_tip = "Minimum stored bleed damage to spend Katana E before the bleed expires. Lethal hits use their own check.",
		kez_katana_shard_heal_hp = "Shard: Heal Below HP",
		kez_katana_shard_heal_hp_tip = "With Shard, burst bleed stacks to lifesteal when HP drops below this threshold.",
		kez_raptor_mode = "Raptor Dance",
		kez_raptor_mode_tip = "Check where enemies will be at each strike, including when control expires.\nCompares a full Dance and follow-up with attacks, enemy saves and useful healing.",
		kez_gear_raptor = "Raptor Settings",
		kez_rm_smart = "Smart",
		kez_rm_always = "Always in Combo",
		kez_rm_aoe_heal = "Only AoE or Heal",
		kez_raptor_min_enemies = "Raptor: Min Heroes",
		kez_raptor_min_enemies_tip = "Minimum heroes likely to take useful damage. A bystander alone does not count as a fight.",
		kez_raptor_heal_hp = "Raptor: Heal Below HP",
		kez_raptor_heal_hp_tip = "Allow Raptor Dance lifesteal when HP is below this percentage (real heroes only).",
		kez_ravens_veil_mode = "Raven's Veil",
		kez_ravens_veil_mode_tip = "Smart weighs a mark against quick attacks, available mana,\nenemy responses and nearby fighters. A passive bystander does not justify R.",
		kez_gear_veil = "Veil Settings",
		kez_vm_smart = "Smart",
		kez_vm_always = "Always in Combo",
		kez_vm_save = "Save Only",
		kez_ravens_veil_min_enemies = "Veil: Min Heroes",
		kez_ravens_veil_min_enemies_tip = "Minimum unmarked heroes involved in the fight for a group cast.",
		kez_claw_save_for_chase = "Save Claw",
		kez_claw_save_for_chase_tip = "Save Claw at close range against a rooted or stunned enemy, or when a nearby support can push the target away.",

		kez_auto_dodge = "Auto-Dodge",
		kez_auto_dodge_tip = "Checks travel time and the landing area. Prefers a safe step or a basic spell.\nDiagonal Q and the experimental W on Invoker have separate switches.",
		kez_gear_dodge = "Auto-Dodge Settings",
		kez_dodge_special = "Supernova and Wheel",
		kez_dodge_special_tip = "Needs a visible Phoenix egg and a reliable timer. Turn away from the Wheel. If blocked,\nClaw can reach a tree when enabled.",
		kez_dodge_return = "Glimpse and X",
		kez_dodge_return_tip = "Time Katana W to a safe tree or Q around the Glimpse return. Movement clicks are considered.\nDamage can still apply. An early X can be too fast.",
		kez_dodge_return_tree = "Claw to a tree vs Glimpse",
		kez_dodge_return_tree_tip = "Aim W at a tree so the pull starts after the return. If the timing or landing is unsafe, check Q instead.",
		kez_dodge_tornado = "Diagonal Q vs Tornado",
		kez_dodge_tornado_tip = "After checking a sidestep, allow a turn for a diagonal Echo Slash. Requires Q dodges.",
		kez_dodge_tornado_claw = "W on Invoker (experimental)",
		kez_dodge_tornado_claw_tip = "Try W on Invoker only when walking and a safe Q are unavailable.\nA hit may still lift and damage Kez. Off by default.",
		kez_dodge_use_raptor = "Dodge with Raptor Dance",
		kez_dodge_use_raptor_tip = "Also enable Katana R in Combo Abilities. The 0.2 s protection is at the start.\nLow HP saves have a separate switch.",
		kez_dodge_use_veil = "Dodge with Raven's Veil",
		kez_dodge_use_veil_tip = "Disjoints targeted spell projectiles with Raven's Veil.",
		kez_dodge_echo = "Side dash with Q",
		kez_dodge_echo_tip = "Dash off the line or out of the area if there is time. Against Tornado,\nKez may turn towards Invoker at an angle. Checks the exit and reflected damage.",
		kez_dodge_use_claw_tree = "Dodge with Claw to Tree",
		kez_dodge_use_claw_tree_tip = "Only grab a tree if the pull can clear a projectile or an area. Glimpse has its own switch.",
		kez_dodge_use_items = "Dodge with Items",
		kez_dodge_use_items_tip = "Allows Blink, Flicker, Manta, Eul, Wind Waker, BKB and Minotaur Horn for dodging.",

		kez_auto_parry = "Attack Parry (E)",
		kez_auto_parry_tip = "Faces incoming hero attacks, including damaging attack effects. While using Auto,\nE on the Sai row must also be enabled.",
		kez_gear_parry = "Parry Settings",
		kez_parry_mode = "Parry Trigger",
		kez_parry_mode_tip = "Dangerous Only covers crits, empowered and lethal hits. Both selective modes watch for an\nattack that fills the Madness meter.",
		kez_pm_danger = "Dangerous Only",
		kez_pm_heavy = "Dangerous + Heavy",
		kez_pm_all = "All Hero Hits",
		kez_parry_cancel = "Instant Parry Cancel",
		kez_parry_cancel_tip = "Immediately cancels parry disarm right after proc or enemy fake-swing.",
		kez_parry_swap_mode = "Parry Stance Swap",
		kez_parry_swap_mode_tip = "Whether Auto-Parry may swap from Katana into Sai.",
		kez_ps_auto = "Auto Swap",
		kez_ps_aghs = "Only with Aghs",
		kez_ps_sai = "Sai Only",
		kez_parry_min_dmg_pct = "Heavy Hit Threshold, % HP",
		kez_parry_min_dmg_pct_tip = "Minimum HP percentage damage used in Heavy and All Hits modes.",
		kez_parry_melee = "Parry Melee Swings",
		kez_parry_melee_tip = "Detect melee attack animations facing Kez.",
		kez_parry_ranged = "Parry Ranged Projectiles",
		kez_parry_ranged_tip = "Detect incoming ranged hero attack projectiles.",

		kez_auto_save = "Auto-Save",
		kez_auto_save_tip = "Triggers defensive items, Katana Shard heal, Raptor Dance or Veil at low HP.",
		kez_gear_save = "Auto-Save Settings",
		kez_save_hp_pct = "Auto-Save Below, % HP",
		kez_save_hp_pct_tip = "Health percentage threshold for automatic survival reactions.",
		kez_save_use_raptor = "Save with Raptor Dance",
		kez_save_use_raptor_tip = "At low HP, use Katana R to heal off nearby heroes or remove a dispellable effect.\nThis works independently of the dodge switch.",
		kez_save_use_veil = "Save with Raven's Veil",
		kez_save_use_veil_tip = "Allow Raven's Veil dispel and invisibility to escape lethal danger.",
		kez_save_use_items = "Save with Items",
		kez_save_use_items_tip = "Allow Satanic, BKB, Minotaur Horn, Manta, Eul, Wind Waker and Flicker as auto-saves.\nDisabled inventory items stay disabled.",

		kez_bkb_smart = "Smart BKB Timing",
		kez_bkb_smart_tip = "Conserves BKB against isolated disabled enemies. In a safe duel,\nAdaptive and Economy can prefer Disperser or Manta against removable silence or root.",
		kez_bm_safe = "Blade Mail Guard",
		kez_bm_safe_tip = "Checks return damage from Blade Mail and active Spiked Carapace. Checks when Blade Mail, BKB and Satanic expire.",
		kez_rupture_safe = "Rupture / Coil Guard",
		kez_rupture_safe_tip = "Blocks suicidal dashes and blinks during active Rupture or Dream Coil.",
		kez_eul_timing = "Eul / Banish Timing",
		kez_eul_timing_tip = "Times delayed hits for a stationary landing. Targeted Toss waits until the enemy can be targeted.",
		kez_invis_guard = "Invis Guard",
		kez_invis_guard_tip = "Protects newly cast invisibility for 1.35s from accidental break.",
		kez_silver_edge_break = "Silver Edge Break First",
		kez_silver_edge_break_tip = "Opens with a right-click Break attack when invisible with Silver Edge.",
		kez_escape_fallback = "Escape Fallback",
		kez_gear_escape = "Escape speed",
		kez_escape_boost = "Switch to Sai for speed",
		kez_escape_boost_tip = "If you are being chased without a usable hook, switch to Sai for movement speed when this helps the escape.",
		kez_escape_rush = "Falcon Rush vs slows",
		kez_escape_rush_tip = "Spend Q on slow resistance during a retreat if the slow will last. This can put Echo Slash on cooldown.",
		kez_escape_fallback_tip = "If no tree is usable, try available alternatives. Root blocks Blink, Echo and Flicker. Veil may still be possible.",

		kez_builder_toggle = "Open / Close Combo Builder",
		kez_builder_toggle_tip = "Drag the title to move the window. Drag a step to reorder, right-click to remove.\nTabs select the slot to edit. The underline marks the combat mode.\nEdits take effect on the next press.",
		kez_builder_scale = "Builder HUD Scale",
		kez_builder_scale_tip = "Visual scale percentage for the Combo Builder window.",
		kez_builder_preset = "Pro Combo Preset",
		kez_builder_preset_tip = "Q then W opens in range. W then Q closes a gap. Both Katana presets leave R to Auto.\nThe load button shows which slot will change.",
		kez_bp_aghs = "Aghs Full Burst",
		kez_bp_silence = "Fast Silence Gank",
		kez_bp_bleed = "Melee Bleed Shred",
		kez_bp_double_ult = "Double Ult Teamfight",
		kez_bp_qw = "No Aghs · Katana Q then W",
		kez_bp_wq = "No Aghs · Katana W then Q",
		kez_builder_apply_preset = "Load Preset to Slot",
		kez_builder_apply_preset_tip = "Replaces the slot shown on the button. With the editor closed,\nthis is the selected combo slot. Auto uses the last custom slot.",
		kez_builder_apply_to = "Load into slot %d",
		kez_builder_undo = "Undo preset",
		kez_builder_undo_slot = "Restore slot %d",
		kez_builder_undo_tip = "Undo the last preset replacement. Other slots and keybinds stay as they are.",
		kez_builder_restored = "Restored slot %d.",
		kez_cfg_preset = "Selected Config",
		kez_cfg_preset_tip = "Load applies the selected settings. Save updates the selected name.\nType a new name to save a copy. Binds stay local.",
		kez_cfg_std = "Standard",
		kez_cfg_load = "Load Config",
		kez_cfg_name = "Config Name",
		kez_cfg_name_tip = "Name used when saving or renaming a configuration.",
		kez_cfg_save = "Save Config",
		kez_cfg_rename = "Rename Config",
		kez_cfg_delete = "Delete Config",
		kez_cfg_reset_std = "Reset to Standard",
		kez_cfg_st_loaded = "Loaded config: %s",
		kez_cfg_st_saved = "Saved config: %s",
		kez_cfg_st_renamed = "Renamed config to: %s",
		kez_cfg_st_deleted = "Deleted config: %s",
		kez_cfg_st_copied = "Saved as copy: %s",
		kez_cfg_st_reset = "Reset to Standard defaults.",
		kez_bld_block_disabled = "Disabled",
		kez_bld_block_missing = "Missing",
		kez_bld_block_backpack = "In backpack or stash",
		kez_cfg_st_err_name = "Enter a config name.",
		kez_cfg_st_err_std = "Cannot overwrite Standard.",
		kez_cfg_st_err_sel = "Select a saved config first.",
		kez_cfg_st_err_taken = "Select that profile or use a new name.",
		kez_cfg_st_err_field = "Unknown field %s. No changes applied.",
		kez_cfg_st_err_storage = "Storage unavailable. Changes were not saved.",
		kez_cfg_st_changed = "Profiles changed. Check the selection and try again.",
		kez_share_code = "Config / Combo Code",
		kez_share_code_tip = "Full KEZCFG1#... config code or legacy KEZ1:... combo slots code.",
		kez_share_export = "Export Config",
		kez_share_export_tip = "Exports all settings and custom builder slots into the field above.",
		kez_share_import = "Import Code",
		kez_share_import_tip = "Imports a full KEZCFG1#... config or legacy KEZ1:... combo code.",
		kez_builder_status_idle = "Configs & slots saved in db.",
		kez_builder_status_exported = "Exported config (%d chars).",
		kez_builder_status_imported = "Imported %d custom slot(s).",
		kez_builder_status_loaded = "Loaded preset into Slot %d.",
		kez_builder_status_err = "Invalid KEZCFG1 / KEZ1 code.",

		kez_draw_enable = "Enable Visuals",
		kez_draw_enable_tip = "Master switch for Kez Pro HUD and world indicators.",
		kez_hide_under_menu = "Hide Under Menu",
		kez_hide_under_menu_tip = "Hides HUD overlays and badges while Umbrella menu is open.",
		kez_hud_style = "HUD Style",
		kez_hud_style_tip = "Visual frame style synced live with Umbrella Menu.Style() theme.",
		kez_hs_min = "Minimal",
		kez_hs_cls = "Classic",
		kez_hs_glow = "Glow",
		kez_hs_arc = "Arcane",
		kez_hud_drag_mode = "Cooldown Panel Drag",
		kez_hud_drag_mode_tip = "Applies to cooldowns. Drag the quick panel and combo editor by their headers.",
		kez_hd_lock = "Locked",
		kez_hd_ctrl = "Ctrl + Drag",
		kez_hd_free = "Always Drag",
		kez_quick_panel = "Quick Combo Panel",
		kez_quick_panel_tip = "Click the header to expand or collapse. Drag to move.\nChoose Auto or slot 1-4 here. Editor tabs only select what to edit.",
		kez_quick_drag = "Click to expand · Drag to move",
		kez_quick_fold = "Click to collapse · Drag to move",
		kez_quick_auto = "AUTO",
		kez_quick_slot = "Slot %d",
		kez_quick_mode = "Start with %s on the next press",
		kez_quick_tabs = "Edit only · Select combat mode on the quick panel",
		kez_quick_edit = "Edit %s",
		kez_quick_close = "Close editor",
		kez_quick_agh = "%d · Needs Aghs",
		kez_quick_empty = "%d · Empty",
		kez_quick_empty_tip = "Add steps in the editor or select Auto",
		kez_quick_warn = "Two ults need Aghs · Try Auto or a Katana preset",
		kez_quick_skills = "Auto abilities",
		kez_quick_katana = "Katana",
		kez_quick_sai = "Sai",
		kez_quick_wait = "Waiting for saved slots",
		kez_hud_distiller_on = "Offense on · Ally heal on",
		kez_hud_distiller_heal = "HEAL",
		kez_hud_distiller_off = "Offense off · Ally heal on",
		kez_hud_distiller_solo = "Offense only · Ally heal off",
		kez_draw_hud_panel = "Off-Stance CDs Panel",
		kez_draw_hud_panel_tip = "Use the gear to choose which off-stance abilities and Aghanim's timer to show. The strip hides when empty.",
		kez_gear_alt_cd = "Show on the panel",
		kez_alt_cd_q = "Q · Slash / Rush",
		kez_alt_cd_w = "W · Claw / Toss",
		kez_alt_cd_e = "E · Katana / Parry",
		kez_alt_cd_r = "R · Ultimates",
		kez_alt_cd_aghs = "Aghanim's window",
		kez_alt_cd_aghs_tip = "Show the time left to keep the paired ability ready after switching weapons.\nWorks even with all four ability icons hidden.",
		kez_alt_cd_mode = "Off-Stance Display",
		kez_alt_cd_mode_tip = "Show hidden stance abilities only while on cooldown, or always.",
		kez_ac_cd = "Only on CD",
		kez_ac_all = "Always Show",
		kez_target_ind_style = "Target Indicator",
		kez_target_ind_style_tip = "Clean indicator above or around the active Combo target (Chevron matches Earth Spirit Pro).",
		kez_tis_chevron = "Chevron",
		kez_tis_ring = "Glow Ring",
		kez_tis_off = "Off",
		kez_draw_tree_preview = "Tree Escape Preview",
		kez_draw_tree_preview_tip = "Highlights the selected Grappling Claw escape tree.",

		kez_inv_badges = "Inventory ON/OFF Badges",
		kez_inv_badges_tip = "Click to allow automatic use, including saves, dodges and escape where supported.\nPOP means Linken only. Alt passes clicks through. Item and neutral switches still apply.",
		kez_inv_badge_ctrl = "Require Ctrl + LMB",
		kez_inv_badge_ctrl_tip = "When on, hold Ctrl to toggle inventory badges.",

		kez_badge_on = "ON",
		kez_badge_off = "OFF",
		kez_badge_pop = "POP",
		kez_hud_aghs = "AGHS %.1fs",
		kez_hud_items_off = "Items disabled",
		kez_hud_neutral_off = "Neutrals disabled",
		kez_hud_shield_off = "Linken breaker off",
		kez_hud_role_combo = "Combo",
		kez_hud_role_lk = "Linken only",
		kez_hud_role_both = "Combo + Linken",
		kez_hud_role_assist = "Combo and defense",
		kez_hud_role_all = "Combo, defense and Linken",

		kez_bld_title = "Kez Combo Builder",
		kez_bld_mode = "Combo %s",
		kez_bld_next = "Next press %s",
		kez_bld_wait = "Slot %d • Step %d • %s",
		kez_bld_block_wait = "Waiting for step",
		kez_bld_block_pair = "Aghs window needed",
		kez_bld_block_swap = "Waiting for swap",
		kez_bld_block_scepter = "Scepter needed",
		kez_bld_block_mana = "Not enough mana for both",
		kez_bld_block_second = "Second skill on cooldown",
		kez_bld_pair_cost = "Mana %d/%d. Need %d more",
		kez_bld_pair_cd = "Without Scepter the skills share cooldown",
		kez_bld_pair_manual = "Manual swap. Check D before the first cast",
		kez_bld_pair_strict = "Strict order may need two swaps first",
		kez_bld_pair_flex = "No D window. May start with step %d",
		kez_bld_pair_ready = "D window is open. Pair costs %d mana",
		kez_bld_pair_start = "Enter with D. Pair costs %d mana",
		kez_bld_pair_learn = "Learn both skills first",
		kez_bld_first_cd = "First skill on cooldown",
		kez_bld_block_range = "Out of range",
		kez_bld_block_cd = "On cooldown",
		kez_bld_block_cost = "Not enough mana",
		kez_bld_block_stance = "Swap weapons",
		kez_bld_block_silence = "Silenced",
		kez_bld_block_disarmed = "Disarmed",
		kez_bld_block_immune = "Target protected",
		kez_bld_block_path = "Unsafe approach",
		kez_bld_block_back = "No safe Blink + E from behind",
		kez_bld_block_muted = "Items muted",
		kez_bld_auto_tab = "Auto",
		kez_bld_auto_hint = "Select abilities",
		kez_info_title = "D     Katana and Sai",
		kez_info_line1 = "Katana above, Sai below. Hover for details.",
		kez_info_line2 = "Without Scepter each column shares a cooldown.",
		kez_info_paused = "IDLE",
		kez_info_off_e = "Turn on Attack Parry (E) under Defense.",
		kez_wait_disk = "Aeon · holding burst",
		kez_wait_grave = "Grave · attacks only",
		kez_wait_promise = "False Promise · attacks only",
		kez_wait_combo = "Target protected · holding burst",
		kez_wait_clock = "%s · %.1fs",
		kez_label_kez_echo_slash = "Echo",
		kez_use_kez_echo_slash = "Slashes in a line and steps forward.",
		kez_when_kez_echo_slash = "The follow-up strikes the same line.",
		kez_label_kez_grappling_claw = "Claw",
		kez_use_kez_grappling_claw = "Pulls you to an enemy or a tree.",
		kez_when_kez_grappling_claw = "Already in reach? Keep it for the chase.",
		kez_label_kez_kazurai_katana = "Bleed",
		kez_use_kez_kazurai_katana = "Cashes in the bleed stacks on the target.",
		kez_when_kez_kazurai_katana = "Shard heals Kez and adds a stun from behind.",
		kez_label_kez_raptor_dance = "Raptor",
		kez_use_kez_raptor_dance = "Strikes nearby enemies and heals off heroes.",
		kez_when_kez_raptor_dance = "Briefly invulnerable. Targets can walk out.",
		kez_label_kez_falcon_rush = "Rush",
		kez_use_kez_falcon_rush = "Dashes on attack and resists slows.",
		kez_when_kez_falcon_rush = "Switch to Katana to follow up with bleed.",
		kez_label_kez_talon_toss = "Silence",
		kez_use_kez_talon_toss = "Silences the target to stop an escape spell.",
		kez_when_kez_talon_toss = "Stopping a TP needs a mark or a lethal hit.",
		kez_label_kez_shodo_sai = "Parry",
		kez_use_kez_shodo_sai = "Parries frontal attacks and marks enemies.",
		kez_when_kez_shodo_sai = "This switch permits parries during Auto.",
		kez_label_kez_ravens_veil = "Veil",
		kez_use_kez_ravens_veil = "Dispels basic debuffs and turns Kez invisible.",
		kez_when_kez_ravens_veil = "The wave marks heroes. Hit a mark to stun.",
		kez_bld_swap = "Auto D",
		kez_bld_items = "Smart Items",
		kez_bld_strict = "Strict",
		kez_bld_skip = "Skip CD",
		kez_bld_clear = "Clear",
		kez_bld_queue = "Sequence (LMB drag reorder, RMB remove)",
		kez_bld_empty = "Empty slot - click icons below to add steps",
		kez_bld_palette = "Actions (Spells, Swap, Attack, Items)",
		kez_bld_trash = "DROP HERE TO REMOVE",

		kez_upd_mode = "Mode",
		kez_upd_mode_tip = "Ask: shows card with choice. Auto: installs silently in menu. Off: manual only.",
		kez_upd_m_ask = "Ask me",
		kez_upd_m_auto = "Auto",
		kez_upd_m_off = "Off",
		kez_upd_status_lbl = "v1.0.0",
		kez_upd_check = "Check / Update",
		kez_upd_check_tip = "Check GitHub for a newer version and open the update card if available.",
		kez_upd_changelog = "What's New",
		kez_upd_changelog_tip = "Open compact summary of changes for current version.",
		kez_upd_reload = "Reload Scripts",
		kez_upd_reload_tip = "Reload Umbrella scripts now.",
		kez_upd_st_idle = "%s (latest)",
		kez_upd_st_checking = "%s (checking...)",
		kez_upd_st_downloading = "Downloading %s...",
		kez_upd_st_avail = "Available: %s",
		kez_upd_st_ready = "Installed %s (reload)",
		kez_upd_st_err = "%s (no response)",
		kez_upd_st_nowrite = "%s (write error)",
		kez_upd_st_off = "%s (auto off)",
		kez_upd_st_dup = "%s (duplicates: %d)",
		kez_upd_card_title = "Kez Pro",
		kez_upd_card_sub_avail = "Update available",
		kez_upd_card_sub_done = "Updated",
		kez_upd_card_sub_cur = "What's new",
		kez_upd_card_dl = "Downloading update...",
		kez_upd_card_ready = "Update installed. Reload scripts to apply.",
		kez_upd_card_fallback = "Stability fixes and improvements.",
		kez_upd_btn_update = "Update",
		kez_upd_btn_later = "Later",
		kez_upd_btn_skip = "Skip",
		kez_upd_btn_reload = "Reload now",
		kez_upd_btn_ok = "Got it",
		kez_upd_toast_ready = "[Kez Pro] Updated to %s! Reloading...",
		kez_upd_toast_ready_manual = "[Kez Pro] Updated to %s! Click Reload.",
		kez_upd_toast_avail = "[Kez Pro] New version %s is available",
		kez_upd_toast_latest = "[Kez Pro] Already on the latest version (%s)",
		kez_upd_toast_local = "[Kez Pro] Local build %s - update check unavailable",
		kez_upd_toast_dup_found = "[Kez Pro] Found %d duplicate file(s) in scripts/. Remove extra copies manually.",

		kez_nt_ash = "Self armor & slow aura in melee fights.",
		kez_nt_kobold = "Bonus movement speed burst for chase or escape.",
		kez_nt_pogo = "Short forward leap when not rooted.",
		kez_nt_polliwog = "Health regen buff on self in combat.",
		kez_nt_seeds = "Ground heal ring under Kez at < 85% HP.",
		kez_nt_brick = "Breaks enemy barrier or deals impact damage.",
		kez_nt_crossbow = "Slow + heal reduction (skips debuff immune).",
		kez_nt_jidi = "AoE poison aura around Kez when enemy is close.",
		kez_nt_mana = "Restores mana when missing >= 120.",
		kez_nt_mandible = "Magic resist & speed boost against magic threats.",
		kez_nt_headband = "Situational pushback (avoids ruining allied CC).",
		kez_nt_idol = "Evasion & slow resist during right-click trades.",
		kez_nt_demonicon = "Summons units for burst pressure in combat.",
		kez_nt_fallen = "Blink-stun initiation (1200u range).",
		kez_nt_flicker = "Basic dispel and random forward blink. Blocked by roots. Recent player damage can prevent movement.",
		kez_nt_heavy = "AoE point slow/damage & attack speed burst.",
		kez_nt_minotaur = "Temporary debuff immunity under threat or low HP.",
		kez_nt_rift = "Creates combat illusion while HP is safe.",
	},
	ru = {
		kez_group_main = "Герой и бинды",
		kez_group_items = "Настройки предметов",
		kez_group_skills = "Способности Кеза",
		kez_group_defense = "Додж, парирование и сейв",
		kez_group_builder = "Конструктор комбо",
		kez_group_cfg = "Пресеты конфигов",
		kez_group_share = "Импорт и экспорт",
		kez_group_visuals = "HUD и визуалы в мире",
		kez_group_inv = "Метки в инвентаре",
		kez_group_update = "Обновления и история",

		kez_enable = "Включить",
		kez_enable_tip = "Главный переключатель скрипта Kez Pro.",
		kez_builtin_kez_warn = "Отключи встроенный Kez!",
		kez_builtin_kez_warn_tip = "Выключи Heroes -> Hero List -> Kez -> Main Settings -> Enable, чтобы скрипты не спорили за приказы.",
		kez_ks_warn = "Включён Kill Stealer",
		kez_ks_warn_tip = "Kill Stealer может отдавать касты или стопы во время комбо.\nПри конфликте выключи General -> Kill Stealer -> Enable.",

		kez_gear_extra = "Стиль и отладка",
		kez_play_preset = "Пресет стиля",
		kez_play_preset_tip = "Меняет обе ульты, крюк для погони и боевые пороги.\nАгрессивный включает додж, парирование, сейвы и отход. Остальные стили сохраняют эти настройки.\nЭкспериментальный W в Инвокера включается отдельно.",
		kez_pp_aggro = "Агрессивный (по умолчанию)",
		kez_pp_balanced = "Сбалансированный",
		kez_pp_safe = "Осторожный",
		kez_apply_preset = "Применить пресет",
		kez_apply_preset_tip = "Агрессивный стиль включает додж, парирование, сейвы и отход.\nВсе стили сохраняют бинды, режим расхода и запреты на предметы.",
		kez_debug_trace = "Трассировка боя (Debug)",
		kez_debug_trace_tip = "Пишет в debug.log решения в бою, настройки и события защиты, загрузку скрипта и итоги комбо.\nПо умолчанию выключено.",
		kez_manual_pause_ms = "Пауза после ручного стопа",
		kez_manual_pause_ms_tip = "Пауза в миллисекундах после ручного Stop / Hold.",

		kez_combo_key = "Клавиша комбо",
		kez_combo_key_tip = "Пока клавиша зажата, работает \"Авто\" или выбранный слот.\nПосле отпускания новые команды комбо прекратятся. Изменения слота\nвступят в силу при следующем нажатии.",
		kez_escape_key = "Побег к дереву",
		kez_escape_key_tip = "Ищет дерево в сторону курсора и притягивается к нему крюком. Запасные способы выхода включаются отдельно.",

		kez_bind_combo_name = "Kez Pro: Комбо",
		kez_bind_escape_name = "Kez Pro: Побег к дереву",
		kez_stack_key = "Тройной стак",
		kez_stack_key_tip = "Если HUD включён, нажми до :43 для отметки на миникарте.\nВстань там с катаной и готовыми Q и W. Зажми заново с :43 по :47.\nОтпусти для отмены. На выходе возможна смена стойки.",
		kez_bind_stack_name = "Kez Pro: Тройной стак",
		kez_stack_start = "Начни у лагеря в :43-:47",
		kez_stack_approach = "Подойди к крипам первого лагеря",
		kez_stack_clock = "Первые крипы появятся в 1:00",
		kez_stack_camps = "Нет данных о лагерях",
		kez_stack_input = "Проверь скорость и дальность",
		kez_stack_katana = "Нужна катана без сайленса",
		kez_stack_buttons = "Нужны Эхо, крюк и мана на оба",
		kez_stack_geometry = "До третьего лагеря не успеть",
		kez_stack_unsafe = "Опасно, отвод отменён",
		kez_stack_lost = "Нет видимого крипа для удара",
		kez_stack_timing = "Не хватит времени на отвод",
		kez_stack_cancel = "Управление у тебя",
		kez_stack_miss = "Удар не подтверждён",
		kez_stack_late = "Время отвода прошло",
		kez_stack_missed = "Не удалось проверить лагеря к :00",
		kez_stack_checking = "Жду подтверждения стака в статистике",
		kez_stack_echo = "Эхо не прошло по лагерю",
		kez_stack_claw = "Не получилось зацепиться",
		kez_stack_boxes = "Свободно %d  ·  занято %d  ·  не видно %d",
		kez_stack_preview = "К метке с катаной · снова зажми с :43 по :47",
		kez_stack_credit = "Стаков в статистике   +%d",
		kez_stack_first = "Первый удар  :47",
		kez_stack_ranged = "Дальники · один удар  :%04.1f",
		kez_stack_second = "Второй удар  :51",
		kez_stack_aim = "Второй лагерь  ·  Эхо  :55",
		kez_stack_dash = "Эхо  ·  разворот",
		kez_stack_hook = "Третий лагерь  ·  крюк  :56",
		kez_stack_flight = "К третьему лагерю",
		kez_stack_exit = "Выход из лагерей  :00",

		kez_target_mode = "Выбор цели",
		kez_target_mode_tip = "Адаптивный ищет новую цель у курсора, если прежняя потеряна или дальше 1850.\nУдержание берёт одну цель до 2200 и не переключается. \"За курсором\" следует за мышью.",
		kez_tm_adaptive = "Адаптивный",
		kez_tm_hold = "Удержание",
		kez_tm_cursor = "За курсором",
		kez_cursor_radius = "Радиус поиска цели",
		kez_cursor_radius_tip = "Максимальная дистанция от курсора для захвата цели.",
		kez_combo_slot_active = "Режим комбо",
		kez_combo_slot_active_tip = "Новое нажатие начинает связку сначала. Строгий порядок ждёт готовности шага.\nИзменения связки вступают в силу со следующего нажатия.",
		kez_cs_auto = "Авто",
		kez_cs_1 = "Свой слот 1",
		kez_cs_2 = "Свой слот 2",
		kez_cs_3 = "Свой слот 3",
		kez_cs_4 = "Свой слот 4",
		kez_orbwalk = "Орбволк между скиллами",
		kez_orbwalk_tip = "Вставляет тычки и шаг погони между КД без срыва замаха.",

		kez_lbl_items_usage = "Использование предметов",
		kez_lbl_items_usage_tip = "Активные боевые и нейтральные предметы по категориям.",
		kez_gear_items_usage = "Использование предметов",
		kez_items_important = "Важные предметы",
		kez_items_important_tip = "Инициация, контроль, BKB, Blink и Harpoon.\nСними выделение для ручного использования.",
		kez_items_semi = "Полу-важные предметы",
		kez_items_semi_tip = "Отхил, диспел, инвиз-вход, Shiva, Vessel и алебарда.",
		kez_items_other = "Другие предметы",
		kez_items_other_tip = "Ситуативная защита, Phase Boots, MoM, Eul, Atos и Dagon.",
		kez_items_extra = "Дополнительные предметы",
		kez_items_extra_tip = "Ранние заряды (Urn, Distiller, Blood Grenade) и командные ауры.",
		kez_neutral_items = "Нейтральные предметы",
		kez_neutral_items_tip = "Активные боевые нейтральные предметы патча 7.42 (18 шт.).",

		kez_lbl_team_items = "Командные предметы",
		kez_lbl_team_items_tip = "Пороги для Pipe, Crimson, Greaves, Bearing, Shiva и лечения Distiller.",
		kez_gear_team_items = "Командные предметы",
		kez_team_pipe = "Pipe of Insight (союзники)",
		kez_team_pipe_tip = "Минимум союзных героев (включая себя) в радиусе 1200.",
		kez_team_crimson = "Crimson Guard (союзники)",
		kez_team_crimson_tip = "Минимум союзных героев (включая себя) в радиусе 1200.",
		kez_team_greaves = "Mek / Greaves (раненые)",
		kez_team_greaves_tip = "Минимум раненых союзников (<= 75% HP) в радиусе 1200.",
		kez_team_bearing = "Boots of Bearing (союзники)",
		kez_team_bearing_tip = "Минимум союзных героев (включая себя) в радиусе 1200.",
		kez_team_shivas = "Shiva's Guard (враги)",
		kez_team_shivas_tip = "Минимум уязвимых врагов в радиусе волны.",
		kez_distiller_ally = "Лечить союзников Distiller",
		kez_distiller_ally_tip = "Независимый тумблер: лечит раненых союзников даже если атака Distiller выключена.",
		kez_distiller_ally_hp = "Порог лечения Distiller, % HP",
		kez_distiller_ally_hp_tip = "Процент здоровья союзника для применения Essence Distiller.",

		kez_lbl_items_cond = "Условия предметов",
		kez_lbl_items_cond_tip = "Общие переключатели предметов и пороги HP / дистанции.",
		kez_gear_items_cond = "Условия предметов",
		kez_items_enable = "Применять предметы",
		kez_items_enable_tip = "Общий переключатель активных боевых предметов.",
		kez_neutrals_enable = "Нейтральные предметы",
		kez_neutrals_enable_tip = "Разрешить активные нейтральные предметы патча 7.42 в бою.",
		kez_bkb_distance = "BKB при угрозе ближе",
		kez_bkb_distance_tip = "Прожимать BKB, когда рядом есть опасный враг.",
		kez_satanic_hp = "Satanic ниже, % HP",
		kez_satanic_hp_tip = "Активировать Satanic в ближнем бою ниже указанного HP.",
		kez_bloodstone_hp = "Bloodstone ниже, % HP",
		kez_bloodstone_hp_tip = "Активировать Bloodstone в бою ниже указанного HP.",
		kez_blade_mail_hp = "Blade Mail ниже, % HP",
		kez_blade_mail_hp_tip = "Прожимать Blade Mail в бою не выше указанного HP.",
		kez_grenade_hp = "Мин. HP после гранаты",
		kez_grenade_hp_tip = "Сохранять минимум столько HP после цены 75 HP и потери бонуса последней гранаты.",
		kez_blink_min_dist = "Мин. дистанция Blink",
		kez_blink_min_dist_tip = "При обычном входе проверяется расстояние до врага. Для захода за спину учитывается длина\nпрыжка до точки за врагом, даже если сам враг ближе.",
		kez_blink_max_dist = "Макс. дистанция Blink",
		kez_blink_max_dist_tip = "Максимальная дистанция входа через Blink.",
		kez_blink_behind_e = "Blink за спину -> Katana E",
		kez_blink_behind_e_tip = "С Шардом заходит за спину для срыва каста, добивания, отхила или взрыва стаков.\nРаботает и в слоте для Blink сразу перед E катаны. После прыжка снова проверяет угол и дальность.",
		kez_mom_safe = "Безопасный Mask of Madness",
		kez_mom_safe_tip = "Ждёт КД ключевых скиллов, чтобы MoM не заткнул собственное комбо.",

		kez_lbl_linken = "Сбитие Линки",
		kez_lbl_linken_tip = "Порядок сбития Linken's Sphere и защита от Lotus Orb / Counterspell.",
		kez_gear_linken = "Сбитие Линки",
		kez_linken_enable = "Сбивать Linken's Sphere",
		kez_linken_enable_tip = "Сбивает вражескую Линку до ключевых таргетных кнопок.",
		kez_linken_talon_pop = "Сбивать Линку Talon Toss",
		kez_linken_talon_pop_tip = "Разрешить Talon Toss сбивать Линку, если нет готового предмета.",
		kez_reflect_safe = "Учитывать Lotus / Counterspell",
		kez_reflect_safe_tip = "Не кидает отражаемые таргеты в активный Lotus Orb или Counterspell.",
		kez_linken_items = "Порядок сбития Линки",
		kez_linken_items_tip = "Перетащи для смены порядка. Urn, Vessel и Essence Distiller не сбивают Линку.",

		kez_combo_abilities = "Способности в комбо",
		kez_manual_echo_cursor = "Ручной Q катаны по курсору",
		kez_manual_echo_cursor_tip = "Обычная клавиша Echo Slash. Кез делает короткий шаг к курсору в момент нажатия.\nСтоп или другой приказ отменяет доворот. С Shift или при опасном шаге Q работает как в игре.\nВыключи такую же опцию в оригинальном скрипте Кеза.",
		kez_combo_abilities_tip = "Разрешения для \"Авто\". R катаны также разрешает додж ультой.\nДля E в саях включи \"Парирование\" в защите. У побега и ручных слотов свои настройки.",
		kez_aghs_cycle = "Цикл Аганима (3с)",
		kez_aghs_cycle_tip = "После смены стойки проверяет, можно ли нажать скилл без общего КД.\nВ строгом слоте порядок сохраняется, даже если придётся подождать.",
		kez_first_stance = "Стойка первого хода",
		kez_first_stance_tip = "Авто учитывает эскейпы, дистанцию и скорость атаки. Выбор стойки важнее сохранения парного КД.\nСрочное добивание, сбитие ТП и сейв могут сработать раньше.",
		kez_spend = "Расход в \"Авто\"",
		kez_spend_tip = "Агрессивный открывает бой обычным комбо.\nАдаптивный проверяет до двух ударов, сайленс с ударом или без него и первый удар Q.\nЭкономный допускает третий удар по обездвиженной цели.\nПорядок в слотах сохраняется.",
		kez_spend_fast = "Агрессивный",
		kez_spend_auto = "Адаптивный",
		kez_spend_low = "Экономный",
		kez_gear_spend = "Приоритетные цели",
		kez_force_burst = "Не экономить на цели",
		kez_force_burst_tip = "Против отмеченных врагов в этом матче действует агрессивный режим.\nПроверки безопасности остаются. Кез сам на них не переключается.",
		kez_finish_hits = "С руки ×%d · %.1f с",
		kez_finish_toss = "Сайленс · %.1f с",
		kez_finish_pair = "Сайленс + удар · %.1f с",
		kez_finish_echo = "Q катаны · %.1f с",
		kez_finish_area = "Ульт по %d целям",
		kez_finish_lock = "Хекс до Блинка",
		kez_tp_wait = "ТП · жду метку · %.1f с",
		kez_tp_contact = "ТП · попадание через %.1f с",
		kez_bld_block_return = "Смертельная отдача",
		kez_fs_auto = "Авто",
		kez_fs_katana = "Катана",
		kez_fs_sai = "Саи",
		kez_falcon_katana_swap = "Falcon -> Катана",
		kez_falcon_katana_swap_tip = "После Falcon Rush переключает на катану ради скорости раша, дальности 225 и кровотечения.",
		kez_katana_execute = "Умная Katana (E)",
		kez_katana_execute_tip = "Жмёт E для добивания стаками, сбития ТП с Шардом в спину или перед спадением стаков.",
		kez_gear_katana = "Настройки Katana E",
		kez_katana_min_stacks = "E катаны · мин. урон",
		kez_katana_min_stacks_tip = "Сколько урона должно накопиться в кровотечении, чтобы нажать E перед его окончанием.\nДля добивания действует отдельный расчёт.",
		kez_katana_shard_heal_hp = "Шард: хил HP",
		kez_katana_shard_heal_hp_tip = "С Шардом взрывает стаки ради вампиризма при HP ниже порога.",
		kez_raptor_mode = "Raptor Dance",
		kez_raptor_mode_tip = "Оценивает, где будет враг к каждому удару и когда закончится контроль.\nСравнивает серию и добивание с обычными ударами. Учитывает сейвы, отхил и число бойцов.",
		kez_gear_raptor = "Настройки Raptor Dance",
		kez_rm_smart = "Умный",
		kez_rm_always = "Всегда в комбо",
		kez_rm_aoe_heal = "Только AoE или хил",
		kez_raptor_min_enemies = "Raptor: мин. героев",
		kez_raptor_min_enemies_tip = "Сколько героев реально заденет ульта в драке. Стоящий рядом наблюдатель сам по себе не повод тратить R.",
		kez_raptor_heal_hp = "Raptor: хил HP",
		kez_raptor_heal_hp_tip = "При таком HP или ниже разрешает R катаны ради отхила. Нужен хотя бы один настоящий герой в зоне удара.",
		kez_ravens_veil_mode = "Raven's Veil",
		kez_ravens_veil_mode_tip = "Проверяет добивание с руки, ману, сейвы и участие других врагов в драке.\nПротив БКБ нужен доступный удар по метке. Сайленс не подойдёт.",
		kez_gear_veil = "Настройки Raven's Veil",
		kez_vm_smart = "Умный",
		kez_vm_always = "Всегда в комбо",
		kez_vm_save = "Только сейв",
		kez_ravens_veil_min_enemies = "Veil: мин. героев",
		kez_ravens_veil_min_enemies_tip = "Сколько врагов без метки должны участвовать в драке для массового применения.",
		kez_claw_save_for_chase = "Беречь крюк для погони",
		kez_claw_save_for_chase_tip = "Вплотную к цели бережёт крюк, если враг в стане или корнях либо рядом есть саппорт, который может оттолкнуть цель.",

		kez_auto_dodge = "Авто-додж",
		kez_auto_dodge_tip = "Проверяет время до попадания и место выхода. Если хватает шага, Q или W, бережёт ульт и предметы.\nДля Торнадо отдельно настраиваются Q наискосок и экспериментальный W в Инвокера.",
		kez_gear_dodge = "Настройки авто-доджа",
		kez_dodge_special = "Яйцо и колесо",
		kez_dodge_special_tip = "Ждёт взрыва видимого яйца Феникса по таймеру. От колеса Кез отворачивается.\nЕсли путь закрыт, может зацепиться за дерево при включённом додже крюком.",
		kez_dodge_return = "Глимпс и крест Кункки",
		kez_dodge_return_tip = "От Глимпса Кез пробует W в безопасное дерево или Q в момент возврата.\nУчитывает твои клики на движение. Урон остаётся. На ранний возврат Кункки можно не успеть.",
		kez_dodge_return_tree = "W в дерево от Глимпса",
		kez_dodge_return_tree_tip = "Кез зацепится за дерево так, чтобы подтянуться после возврата.\nЕсли нет безопасного дерева или не хватает времени, проверит Q.",
		kez_dodge_tornado = "Q наискосок от Торнадо",
		kez_dodge_tornado_tip = "Если шагом не выйти, разрешить разворот перед рывком. Требуется включить додж через Q.",
		kez_dodge_tornado_claw = "W в Инвокера (эксперимент)",
		kez_dodge_tornado_claw_tip = "Пробовать крюк в Инвокера, когда шагом и через Q не спастись.\nКеза всё равно может подбросить и ранить. По умолчанию выключено.",
		kez_dodge_use_raptor = "Додж через Raptor Dance",
		kez_dodge_use_raptor_tip = "Включи R катаны в \"Способностях в комбо\". Неуязвимость длится 0,2 с в начале ульта.\nАвтосейв при низком HP настраивается отдельно.",
		kez_dodge_use_veil = "Додж через Raven's Veil",
		kez_dodge_use_veil_tip = "Сбрасывает летящие таргетные снаряды скиллов через Raven's Veil.",
		kez_dodge_echo = "Уход через Q катаны",
		kez_dodge_echo_tip = "Рывок из зоны удара, если Кез успевает выйти. Против Торнадо может развернуться по диагонали\nк Инвокеру. Проверяет место выхода и отражение урона.",
		kez_dodge_use_claw_tree = "Додж крюком к дереву",
		kez_dodge_use_claw_tree_tip = "Крюк уводит с пути снаряда или из зоны удара. Для Глимпса есть отдельная настройка.",
		kez_dodge_use_items = "Додж предметами",
		kez_dodge_use_items_tip = "Разрешает Blink, Flicker, Manta, Eul, Wind Waker, BKB и Minotaur Horn для доджа.",

		kez_auto_parry = "Парирование (E)",
		kez_auto_parry_tip = "Блокирует атаки героев и эффекты ударов спереди. Во время \"Авто\" также должна быть разрешена E в ряду саев.",
		kez_gear_parry = "Настройки парирования",
		kez_parry_mode = "Режим парирования",
		kez_parry_mode_tip = "В режиме \"Только опасные\" Кез парирует криты, усиленные и смертельные удары.\nВ обоих выборочных режимах он также реагирует на удар, который заполнит шкалу Бекса.",
		kez_pm_danger = "Только опасные",
		kez_pm_heavy = "Опасные + сильные",
		kez_pm_all = "Все тычки",
		kez_parry_cancel = "Мгновенная отмена парирования",
		kez_parry_cancel_tip = "После блока или ложного замаха отменяет парирование, чтобы Кез снова мог бить. Учитывает серию ударов Бекса.",
		kez_parry_swap_mode = "Свап стойки под парирование",
		kez_parry_swap_mode_tip = "Разрешать ли автопарированию менять катану на саи.",
		kez_ps_auto = "Автосвап",
		kez_ps_aghs = "Только с Аганимом",
		kez_ps_sai = "Только в саях",
		kez_parry_min_dmg_pct = "Порог сильной тычки, % HP",
		kez_parry_min_dmg_pct_tip = "Минимальный урон в % MaxHP для режимов \"Опасные + сильные\" и \"Все тычки\".",
		kez_parry_melee = "Парировать мили-атаки",
		kez_parry_melee_tip = "Ловит замахи ближних героев в сторону Кеза.",
		kez_parry_ranged = "Парировать снаряды",
		kez_parry_ranged_tip = "Ловит летящие тычки дальних героев.",

		kez_auto_save = "Автосейв",
		kez_auto_save_tip = "Прожимает сейв-предметы, отхил Шардом, Raptor Dance или Veil при низком HP.",
		kez_gear_save = "Настройки автосейва",
		kez_save_hp_pct = "Автосейв ниже, % HP",
		kez_save_hp_pct_tip = "Порог здоровья для автоматического спасения.",
		kez_save_use_raptor = "Сейв через Raptor Dance",
		kez_save_use_raptor_tip = "При низком HP Кез может дать R катаны для отхила об героев рядом или для снятия эффекта.\nРаботает независимо от настройки доджа.",
		kez_save_use_veil = "Сейв через Raven's Veil",
		kez_save_use_veil_tip = "Диспел и уход в инвиз при критическом HP.",
		kez_save_use_items = "Сейв предметами",
		kez_save_use_items_tip = "Разрешает Satanic, BKB, Minotaur Horn, Manta, Eul, Wind Waker и Flicker.\nСнятая в инвентаре метка запрещает и автосейв.",

		kez_bkb_smart = "Умный тайминг BKB",
		kez_bkb_smart_tip = "Бережёт БКБ против одиночной цели в контроле. В адаптивном и экономном режимах может снять\nсайленс или корни Дисперсером либо Мантой, если нет другой угрозы.",
		kez_bm_safe = "Защита от Blade Mail",
		kez_bm_safe_tip = "Проверяет возврат урона от Blade Mail и шипов Никса. Учитывает, когда закончатся Blade Mail, БКБ и Satanic.",
		kez_rupture_safe = "Защита от Rupture",
		kez_rupture_safe_tip = "Блокирует суицидальные рывки и блинки под активным Rupture или Dream Coil.",
		kez_eul_timing = "Тайминг Eul / Banish",
		kez_eul_timing_tip = "Прикидывает время удара к приземлению после Еула, если цель остаётся на месте. Сайленс ждёт,\nпока враг станет доступен для каста.",
		kez_invis_guard = "Защита инвиза",
		kez_invis_guard_tip = "Бережёт только что нажатый инвиз 1.35с от случайного сбития.",
		kez_silver_edge_break = "Сначала тычка Silver Edge",
		kez_silver_edge_break_tip = "Из инвиза с Silver Edge сначала даёт удар с Break.",
		kez_escape_fallback = "Запасной побег",
		kez_gear_escape = "Ускорение при отходе",
		kez_escape_boost = "Саи для ускорения",
		kez_escape_boost_tip = "При погоне без доступного крюка сменит катану на саи, если ускорение поможет оторваться.",
		kez_escape_rush = "Фалькон против замедления",
		kez_escape_rush_tip = "При отходе потратит Q в саях, если замедление ещё долго действует. Эхо катаны может уйти на перезарядку.",
		kez_escape_fallback_tip = "Если нет подходящего дерева, ищет другой выход. В корнях пропускает Blink, Эхо и Flicker,\nно может уйти в инвиз через R саев.",

		kez_builder_toggle = "Открыть / закрыть конструктор",
		kez_builder_toggle_tip = "За заголовок можно двигать окно. Перетащи шаг, чтобы сменить порядок,\nили удали его правой кнопкой. Вкладка выбирает слот для правки,\nчерта показывает боевой режим. Изменения действуют со следующего нажатия.",
		kez_builder_scale = "Масштаб конструктора",
		kez_builder_scale_tip = "Масштаб окна конструктора комбо в процентах.",
		kez_builder_preset = "Пресет про-комбо",
		kez_builder_preset_tip = "Q + W для входа с удара, W + Q для сближения. В обоих пресетах катаны R решает Авто.\nНа кнопке загрузки указан слот, который изменится.",
		kez_bp_aghs = "Связка с Аганимом",
		kez_bp_silence = "Вход с сайленсом",
		kez_bp_bleed = "Фалькон и удары катаной",
		kez_bp_double_ult = "Две ульты в драке",
		kez_bp_qw = "Без Аганима · Катана Q + W",
		kez_bp_wq = "Без Аганима · Катана W + Q",
		kez_builder_apply_preset = "Загрузить пресет в слот",
		kez_builder_apply_preset_tip = "Меняет слот, указанный на кнопке. Если редактор закрыт, берётся выбранный слот комбо.\nВ режиме \"Авто\" используется последний ручной слот.",
		kez_builder_apply_to = "Загрузить в слот %d",
		kez_builder_undo = "Отменить замену",
		kez_builder_undo_slot = "Вернуть слот %d",
		kez_builder_undo_tip = "Отменить последнюю замену пресетом. Остальные слоты и бинды сохранятся.",
		kez_builder_restored = "Слот %d восстановлен.",
		kez_cfg_preset = "Выбранный конфиг",
		kez_cfg_preset_tip = "\"Загрузить\" применит настройки. \"Сохранить\" обновит выбранный конфиг.\nДля копии введи новое имя. Бинды сохранятся.",
		kez_cfg_std = "Стандарт",
		kez_cfg_load = "Загрузить конфиг",
		kez_cfg_name = "Имя конфига",
		kez_cfg_name_tip = "Название для сохранения или переименования конфига.",
		kez_cfg_save = "Сохранить конфиг",
		kez_cfg_rename = "Переименовать",
		kez_cfg_delete = "Удалить конфиг",
		kez_cfg_reset_std = "Сброс к стандарту",
		kez_cfg_st_loaded = "Загружен конфиг: %s",
		kez_cfg_st_saved = "Сохранён конфиг: %s",
		kez_cfg_st_renamed = "Переименован в: %s",
		kez_cfg_st_deleted = "Удалён конфиг: %s",
		kez_cfg_st_copied = "Сохранён как копия: %s",
		kez_cfg_st_reset = "Сброшено к стандарту.",
		kez_bld_block_disabled = "Отключён",
		kez_bld_block_missing = "Нет предмета",
		kez_bld_block_backpack = "В рюкзаке или тайнике",
		kez_cfg_st_err_name = "Введи имя конфига.",
		kez_cfg_st_err_std = "Нельзя перезаписать Стандарт.",
		kez_cfg_st_err_sel = "Сначала выбери сохранённый конфиг.",
		kez_cfg_st_err_taken = "Выбери этот профиль или введи новое имя.",
		kez_cfg_st_err_field = "Неизвестное поле %s. Настройки не изменены.",
		kez_cfg_st_err_storage = "Хранилище недоступно. Изменения не сохранены.",
		kez_cfg_st_changed = "Список изменился. Проверь выбранный профиль и повтори.",
		kez_share_code = "Код конфига / комбо",
		kez_share_code_tip = "Полный код KEZCFG1#... или код слотов конструктора KEZ1:...",
		kez_share_export = "Экспорт конфига",
		kez_share_export_tip = "Выгружает все настройки и слоты конструктора в поле выше.",
		kez_share_import = "Импорт кода",
		kez_share_import_tip = "Загружает полный KEZCFG1#... или старый код слотов KEZ1:...",
		kez_builder_status_idle = "Конфиги и слоты хранятся в db.",
		kez_builder_status_exported = "Экспортирован конфиг (%d симв.).",
		kez_builder_status_imported = "Импортировано слотов: %d.",
		kez_builder_status_loaded = "Пресет загружен в слот %d.",
		kez_builder_status_err = "Неверный код KEZCFG1 / KEZ1.",

		kez_draw_enable = "Включить визуалы",
		kez_draw_enable_tip = "Главный переключатель HUD и мировых индикаторов Kez Pro.",
		kez_hide_under_menu = "Скрывать под меню",
		kez_hide_under_menu_tip = "Прячет панели и метки, пока открыто меню Umbrella.",
		kez_hud_style = "Стиль HUD",
		kez_hud_style_tip = "Синхронизируется с темой Menu.Style() Umbrella.",
		kez_hs_min = "Минимал",
		kez_hs_cls = "Классика",
		kez_hs_glow = "Неон",
		kez_hs_arc = "Аркана",
		kez_hud_drag_mode = "Перенос панели КД",
		kez_hud_drag_mode_tip = "Настройка панели перезарядок. Быструю панель и редактор можно двигать за заголовок.",
		kez_hd_lock = "Заблокировано",
		kez_hd_ctrl = "Ctrl + ЛКМ",
		kez_hd_free = "Всегда ЛКМ",
		kez_quick_panel = "Быстрая панель комбо",
		kez_quick_panel_tip = "ЛКМ по заголовку раскрывает и сворачивает панель. Потяни за него, чтобы переместить.\nЗдесь выбирают Авто или слот 1-4. Вкладки редактора только для правки.",
		kez_quick_drag = "ЛКМ раскрыть · Потяни за заголовок",
		kez_quick_fold = "ЛКМ свернуть · Потяни за заголовок",
		kez_quick_auto = "АВТО",
		kez_quick_slot = "Слот %d",
		kez_quick_mode = "При следующем нажатии · %s",
		kez_quick_tabs = "Вкладка для правки · Режим на быстрой панели",
		kez_quick_edit = "Изменить · %s",
		kez_quick_close = "Закрыть редактор",
		kez_quick_agh = "%d · Нужен Аганим",
		kez_quick_empty = "%d · Пусто",
		kez_quick_empty_tip = "Добавь шаги в редакторе или выбери Авто",
		kez_quick_warn = "Для двух ульт нужен Аганим · Выбери Авто или пресет катаны",
		kez_quick_skills = "Умения в Авто",
		kez_quick_katana = "Катана",
		kez_quick_sai = "Саи",
		kez_quick_wait = "Жду загрузки слотов",
		kez_hud_distiller_on = "Атака вкл · Лечение союзников вкл",
		kez_hud_distiller_heal = "ХИЛ",
		kez_hud_distiller_off = "Атака выкл · Лечение союзников вкл",
		kez_hud_distiller_solo = "Только атака · Лечение союзников выкл",
		kez_draw_hud_panel = "Панель КД второй стойки",
		kez_draw_hud_panel_tip = "В шестерёнке выбери, какие кнопки второй стойки и таймер Аганима показывать.\nЕсли показывать нечего, панель исчезает.",
		kez_gear_alt_cd = "Что показывать",
		kez_alt_cd_q = "Q · Эхо / Фалькон",
		kez_alt_cd_w = "W · Крюк / сайленс",
		kez_alt_cd_e = "E · Катана / парирование",
		kez_alt_cd_r = "R · Ульты",
		kez_alt_cd_aghs = "Окно Аганима",
		kez_alt_cd_aghs_tip = "Сколько ещё можно нажать скилл после смены стойки, не отправляя парный скилл на\nКД. Таймер можно оставить без иконок.",
		kez_alt_cd_mode = "Показ КД второй стойки",
		kez_alt_cd_mode_tip = "Показывать скиллы скрытой стойки только на перезарядке или всегда.",
		kez_ac_cd = "Только на КД",
		kez_ac_all = "Всегда",
		kez_target_ind_style = "Индикатор цели",
		kez_target_ind_style_tip = "Аккуратный маркер цели во время удержания комбо (шеврон как в Earth Spirit Pro).",
		kez_tis_chevron = "Шеврон",
		kez_tis_ring = "Кольцо",
		kez_tis_off = "Выкл",
		kez_draw_tree_preview = "Превью дерева Escape",
		kez_draw_tree_preview_tip = "Подсвечивает выбранное дерево для Grappling Claw.",

		kez_inv_badges = "Метки ВКЛ/ВЫКЛ в инвентаре",
		kez_inv_badges_tip = "ЛКМ разрешает автоматическое применение, включая сейв, додж и отход, где они доступны.\nПОП снимает только Линку. Alt отдаёт клик игре. Общие переключатели сохраняют силу.",
		kez_inv_badge_ctrl = "Требовать Ctrl + ЛКМ",
		kez_inv_badge_ctrl_tip = "Если включено, клик по метке работает только с зажатым Ctrl.",

		kez_badge_on = "ВКЛ",
		kez_badge_off = "ВЫКЛ",
		kez_badge_pop = "ПОП",
		kez_hud_aghs = "АГАНИМ %.1fс",
		kez_hud_items_off = "Предметы выключены",
		kez_hud_neutral_off = "Нейтралки выключены",
		kez_hud_shield_off = "Сбитие Линки выкл",
		kez_hud_role_combo = "Комбо",
		kez_hud_role_lk = "Только Линка",
		kez_hud_role_both = "Комбо + Линка",
		kez_hud_role_assist = "Комбо и защита",
		kez_hud_role_all = "Комбо, защита и Линка",

		kez_bld_title = "Конструктор комбо Kez",
		kez_bld_mode = "Комбо %s",
		kez_bld_next = "Далее %s",
		kez_bld_wait = "Слот %d • Шаг %d • %s",
		kez_bld_block_wait = "Ждём готовности",
		kez_bld_block_pair = "Нужно окно Аганима",
		kez_bld_block_swap = "Ждём смены стойки",
		kez_bld_block_scepter = "Нужен Аганим",
		kez_bld_block_mana = "Мало маны на пару",
		kez_bld_block_second = "Вторая кнопка на КД",
		kez_bld_pair_cost = "Мана %d/%d. Не хватает %d",
		kez_bld_pair_cd = "Без Аганима у кнопок общий КД",
		kez_bld_pair_manual = "Ручная смена. Проверь D до старта",
		kez_bld_pair_strict = "Для этого порядка возможны две смены стойки",
		kez_bld_pair_flex = "Нет окна D. Возможен старт с шага %d",
		kez_bld_pair_ready = "Окно D открыто. На пару нужно %d маны",
		kez_bld_pair_start = "Старт через D. На пару нужно %d маны",
		kez_bld_pair_learn = "Сначала изучи оба навыка",
		kez_bld_first_cd = "Первая кнопка на КД",
		kez_bld_block_range = "Вне дальности",
		kez_bld_block_cd = "На КД",
		kez_bld_block_cost = "Мало маны",
		kez_bld_block_stance = "Смени стойку",
		kez_bld_block_silence = "Сайленс",
		kez_bld_block_disarmed = "Обезоруживание",
		kez_bld_block_immune = "Цель защищена",
		kez_bld_block_path = "Опасный вход",
		kez_bld_block_back = "Нет безопасного Blink + E в спину",
		kez_bld_block_muted = "Предметы недоступны",
		kez_bld_auto_tab = "Авто",
		kez_bld_auto_hint = "Выбери способности",
		kez_info_title = "D     Катана и саи",
		kez_info_line1 = "Верхний ряд для катаны, нижний для саев.",
		kez_info_line2 = "Без Аганима у кнопок в одном столбце общий КД.",
		kez_info_paused = "ПАУЗА",
		kez_info_off_e = "Включи \"Парирование (E)\" в разделе защиты.",
		kez_wait_disk = "Эон · жду конца защиты",
		kez_wait_grave = "Крест Даззла · атаки",
		kez_wait_promise = "Ульт Оракла · с руки",
		kez_wait_combo = "Защита цели · берегу прокаст",
		kez_wait_clock = "%s · %.1f с",
		kez_label_kez_echo_slash = "Эхо",
		kez_use_kez_echo_slash = "Удар по линии с коротким шагом вперёд.",
		kez_when_kez_echo_slash = "Следующий удар идёт по той же линии.",
		kez_label_kez_grappling_claw = "Крюк",
		kez_use_kez_grappling_claw = "Подтягивает к врагу или к дереву.",
		kez_when_kez_grappling_claw = "Цель уже рядом? Побереги крюк для погони.",
		kez_label_kez_kazurai_katana = "Кровь",
		kez_use_kez_kazurai_katana = "Ударом снимает накопленное кровотечение.",
		kez_when_kez_kazurai_katana = "С Шардом лечит и оглушает при ударе в спину.",
		kez_label_kez_raptor_dance = "Раптор",
		kez_use_kez_raptor_dance = "Бьёт вокруг и лечит за счёт героев.",
		kez_when_kez_raptor_dance = "Неуязвимость только в начале. Цель может уйти.",
		kez_label_kez_falcon_rush = "Фалькон",
		kez_use_kez_falcon_rush = "Рывки к цели при атаке. Ослабляет замедление.",
		kez_when_kez_falcon_rush = "После смены стойки можно бить катаной.",
		kez_label_kez_talon_toss = "Сайленс",
		kez_use_kez_talon_toss = "Мешает врагу уйти с помощью способностей.",
		kez_when_kez_talon_toss = "Для сбития ТП нужна своя метка или добивание.",
		kez_label_kez_shodo_sai = "Блок",
		kez_use_kez_shodo_sai = "Блокирует атаки спереди и оставляет метку.",
		kez_when_kez_shodo_sai = "Учитывает галочку E, пока зажато \"Авто\".",
		kez_label_kez_ravens_veil = "Инвиз",
		kez_use_kez_ravens_veil = "Снимает часть эффектов и даёт невидимость.",
		kez_when_kez_ravens_veil = "Волна ставит метку. Удар по ней оглушает.",
		kez_bld_swap = "Авто D",
		kez_bld_items = "Умные предм.",
		kez_bld_strict = "Строгий",
		kez_bld_skip = "Пропуск КД",
		kez_bld_clear = "Очистить",
		kez_bld_queue = "Очередь (ЛКМ перетащить, ПКМ убрать)",
		kez_bld_empty = "Пустой слот - нажми иконки ниже",
		kez_bld_palette = "Действия (скиллы, D, тычка, предметы)",
		kez_bld_trash = "ОТПУСТИ ДЛЯ УДАЛЕНИЯ",

		kez_upd_mode = "Режим",
		kez_upd_mode_tip = "Спрашивать: карточка с выбором. Авто: тихо в меню. Выкл: только вручную.",
		kez_upd_m_ask = "Спрашивать",
		kez_upd_m_auto = "Авто",
		kez_upd_m_off = "Выкл",
		kez_upd_status_lbl = "v1.0.0",
		kez_upd_check = "Проверить / Обновить",
		kez_upd_check_tip = "Проверить новую версию на GitHub и открыть карточку обновления.",
		kez_upd_changelog = "Что нового",
		kez_upd_changelog_tip = "Открыть краткий список изменений текущей версии.",
		kez_upd_reload = "Перезагрузить скрипты",
		kez_upd_reload_tip = "Перезагрузить скрипты Umbrella сейчас.",
		kez_upd_st_idle = "%s (последняя)",
		kez_upd_st_checking = "%s (проверка...)",
		kez_upd_st_downloading = "Скачивание %s...",
		kez_upd_st_avail = "Доступна %s",
		kez_upd_st_ready = "Готова %s (релоад)",
		kez_upd_st_err = "%s (нет ответа)",
		kez_upd_st_nowrite = "%s (ошибка записи)",
		kez_upd_st_off = "%s (авто выкл)",
		kez_upd_st_dup = "%s (дубликаты: %d)",
		kez_upd_card_title = "Kez Pro",
		kez_upd_card_sub_avail = "Доступно обновление",
		kez_upd_card_sub_done = "Установлено",
		kez_upd_card_sub_cur = "Что нового",
		kez_upd_card_dl = "Скачиваем обновление...",
		kez_upd_card_ready = "Обновление готово. Перезагрузите скрипты.",
		kez_upd_card_fallback = "Улучшения стабильности и исправления.",
		kez_upd_btn_update = "Обновить",
		kez_upd_btn_later = "Позже",
		kez_upd_btn_skip = "Пропустить",
		kez_upd_btn_reload = "Перезагрузить",
		kez_upd_btn_ok = "Понятно",
		kez_upd_toast_ready = "[Kez Pro] Обновлён до %s! Перезагрузка...",
		kez_upd_toast_ready_manual = "[Kez Pro] Обновлён до %s! Нажмите Перезагрузить.",
		kez_upd_toast_avail = "[Kez Pro] Доступна новая версия %s",
		kez_upd_toast_latest = "[Kez Pro] У вас последняя версия (%s)",
		kez_upd_toast_local = "[Kez Pro] Локальная сборка %s - проверка обновлений недоступна",
		kez_upd_toast_dup_found = "[Kez Pro] Найдены дубликаты (%d шт.) в scripts/. Удали лишние копии вручную.",

		kez_nt_ash = "Броня и аура замедления в ближней драке.",
		kez_nt_kobold = "Рывок скорости бега для погони или отхода.",
		kez_nt_pogo = "Короткий прыжок вперёд без корней.",
		kez_nt_polliwog = "Бафф регенерации здоровья на себя в бою.",
		kez_nt_seeds = "Кольцо лечения под Кезом при HP ниже 85%.",
		kez_nt_brick = "Сбивает барьер врага или наносит урон.",
		kez_nt_crossbow = "Замедление и срез хила (не бьёт BKB).",
		kez_nt_jidi = "Ядовитая аура вокруг Кеза рядом с врагом.",
		kez_nt_mana = "Восстанавливает ману при нехватке >= 120.",
		kez_nt_mandible = "Сопротивление магии и скорость против магов.",
		kez_nt_headband = "Ситуативный толчок (не ломает союзный контроль).",
		kez_nt_idol = "Уклонение и резист к замедлениям в размене.",
		kez_nt_demonicon = "Призывает юнитов для давления в драке.",
		kez_nt_fallen = "Прыжок со станом на 1200 дистанции.",
		kez_nt_flicker = "Базовый диспел и случайный прыжок вперёд. В корнях недоступен. После урона от игрока может оставить на месте.",
		kez_nt_heavy = "Точечное AoE-замедление, урон и скорость атаки.",
		kez_nt_minotaur = "Временный иммунитет к дебаффам при угрозе.",
		kez_nt_rift = "Создаёт иллюзию в бою при безопасном HP.",
	},
})

local UI = localization.WrapLibrary(Menu)
local L = localization.Get

local K = {
	HERO_NAME = "npc_dota_hero_kez",
	HERO_ICON = "panorama/images/heroes/icons/npc_dota_hero_kez_png.vtex_c",
	TAB_NAME = "Kez Pro",
	SCRIPT_TITLE = "Kez Pro",
	DB_KEY = "kez_pro",
	CFG_PREFIX = "KEZCFG1",
	ORDER_TAG = "kez_pro",
	TRACE_BUILD = 17,
	FINGERPRINT_KEY = "kez_group_main",
	VERSION = "v1.1.0",
	CHANGELOG = {
		ru = {
			"Ручная Q катаны и защита: доворот работает на бегу и у стены, не срывается после Blink или W и не блокирует уклонение, парирование и сейвы (в том числе при выключенной опции).",
			"Кинжал PA и автопарирование: резерв бесплатного окна E и D -> E вместо слива Manta на дистанции 520-1200, учёт параллельных непарируемых станов и времени разворота, восстановление после краткого меню.",
			"Додж и Глимпс: добавлена волна Hoodwink Sharpshooter и корректный выход из волны при смещении, исправлена утечка метки Глимпса на союзнике.",
			"Ульты и боевая логика: мгновенное добивание выше Raptor Dance, хил по реальным целям рядом, массовая Raven's Veil, защита от Blade Mail под запретом хила, точный блок Vanguard/Crimson для ближнего боя и Dagon по ethereal.",
			"Конструктор и Быстрая панель: исправлена связка Blink за спину -> E с Шардом (свап до прыжка, fallback и защита от зависания), панель уходит под карточку обновления, не мешает магазину и не пропускает ПКМ.",
			"Обновления и FPS: исправлен повтор загрузки и сравнение версий в автообновлении, адаптация карточки под светлую тему, убраны пустые вызовы и лишние сбросы от крипов.",
		},
		en = {
			"Manual Katana Q and defense: cursor turn handles moving and wall steps, skips stale post-Blink/W casts, and never blocks dodge, parry or saves (even when the option is off).",
			"PA Dagger and Auto-Parry: reserves the free E / D->E window instead of burning Manta at 520-1200 range, checks concurrent unparryable stuns and turn time, and recovers from brief menu interruptions.",
			"Dodge and Glimpse: added Hoodwink Sharpshooter wave with accurate trailing exit checks, and fixed Glimpse attachment leak on allied heroes.",
			"Ultimates and combat math: instant finishes outrank Raptor Dance, low-HP heal uses any real enemy in range, group Raven's Veil ignores single-target flags, Blade Mail safety under heal block, melee Vanguard/Crimson block, and Dagon vs ethereal.",
			"Builder and Quick Panel: fixed Shard Blink-behind -> E slot flow (pre-swap, fallback, no strict deadlock), avoids overlapping the update card, yields to the Dota shop, and blocks right-click pass-through.",
			"Updater and FPS: fixed consecutive version tracking and failed-download retries, themed the update card for light Umbrella themes, removed dead hot-path calls and creep modifier cache churn.",
		},
	},
	CHANGELOG_HISTORY = {
		{
			ver = "v1.1.0",
			ru = {
				"Ручная Q катаны и защита: доворот работает на бегу и у стены, не срывается после Blink или W и не блокирует уклонение, парирование и сейвы (в том числе при выключенной опции).",
				"Кинжал PA и автопарирование: резерв бесплатного окна E и D -> E вместо слива Manta на дистанции 520-1200, учёт параллельных непарируемых станов и времени разворота, восстановление после краткого меню.",
				"Додж и Глимпс: добавлена волна Hoodwink Sharpshooter и корректный выход из волны при смещении, исправлена утечка метки Глимпса на союзнике.",
				"Ульты и боевая логика: мгновенное добивание выше Raptor Dance, хил по реальным целям рядом, массовая Raven's Veil, защита от Blade Mail под запретом хила, точный блок Vanguard/Crimson для ближнего боя и Dagon по ethereal.",
				"Конструктор и Быстрая панель: исправлена связка Blink за спину -> E с Шардом (свап до прыжка, fallback и защита от зависания), панель уходит под карточку обновления, не мешает магазину и не пропускает ПКМ.",
				"Обновления и FPS: исправлен повтор загрузки и сравнение версий в автообновлении, адаптация карточки под светлую тему, убраны пустые вызовы и лишние сбросы от крипов.",
			},
			en = {
				"Manual Katana Q and defense: cursor turn handles moving and wall steps, skips stale post-Blink/W casts, and never blocks dodge, parry or saves (even when the option is off).",
				"PA Dagger and Auto-Parry: reserves the free E / D->E window instead of burning Manta at 520-1200 range, checks concurrent unparryable stuns and turn time, and recovers from brief menu interruptions.",
				"Dodge and Glimpse: added Hoodwink Sharpshooter wave with accurate trailing exit checks, and fixed Glimpse attachment leak on allied heroes.",
				"Ultimates and combat math: instant finishes outrank Raptor Dance, low-HP heal uses any real enemy in range, group Raven's Veil ignores single-target flags, Blade Mail safety under heal block, melee Vanguard/Crimson block, and Dagon vs ethereal.",
				"Builder and Quick Panel: fixed Shard Blink-behind -> E slot flow (pre-swap, fallback, no strict deadlock), avoids overlapping the update card, yields to the Dota shop, and blocks right-click pass-through.",
				"Updater and FPS: fixed consecutive version tracking and failed-download retries, themed the update card for light Umbrella themes, removed dead hot-path calls and creep modifier cache churn.",
			},
		},
		{
			ver = "v1.0.0",
			ru = {
				"Адаптивное комбо в режиме Авто: оценивает добивание с руки, доступные сейвы врага, ману и цену следующего шага, плюс выбор приоритетных целей без экономии.",
				"Две стойки, Аганим и Шард: дисциплина окна Аганима, быстрый переход после Falcon Rush в Катану, умный взрыв кровотечения и прыжок Blink за спину под Шард для срыва ТП или казни.",
				"Умные ульты: Raptor Dance считает попадания с учётом выхода из контроля и рисков отражения, Raven's Veil бережётся от лишней траты на пассивных соседей.",
				"Конструктор комбо и профили: 4 своих слота с автосменой стойки и умными предметами, подсказки для всех способностей и полный экспорт и импорт конфигов без сброса биндов.",
				"Защита и утилиты: парирование опасных ударов с мгновенной отменой, додж скиллов, Глимпса, креста, Торнадо, яйца и колеса без конфликта со штатным Dodger, побег к дереву и ручной тройной стак по одной кнопке.",
				"Предметы патча 7.42, кликабельные метки ВКЛ и ВЫКЛ в инвентаре, компактная полоска перезарядок второй стойки, трассировка боя в debug.log и автообновление через 6 источников.",
			},
			en = {
				"Adaptive Auto combo: weighs quick basic-hit finishes, enemy saves, mana and the cost of the next move, with per-enemy priority overrides.",
				"Two stances, Scepter and Shard: Scepter window discipline, Falcon Rush into Katana swap, smart bleed bursts and Shard Blink behind to cancel TP or execute.",
				"Smart ultimates: Raptor Dance checks each strike against targets leaving control and reflection risks, while Raven's Veil avoids wasting itself on passive bystanders.",
				"Combo Builder and profiles: 4 custom slots with auto-swap and smart items, tooltips for all 8 skills and full config import/export without touching keybinds.",
				"Defense and utilities: dangerous-hit Attack Parry with instant cancel, Auto-Dodge for skillshots, Glimpse, X, Tornado, Supernova and Wheel alongside built-in Dodger, Tree Escape and one-key manual Triple Stack.",
				"Patch 7.42 items, clickable ON/OFF inventory badges, optional off-stance cooldown strip, combat trace in debug.log and 6-source auto-updater.",
			},
		},
	},
	UPD_MIRRORS = {
		{ name = "GitHub Raw", base = "https://raw.githubusercontent.com/Paradox-IQ/better-kez/", bust = true },
		{ name = "jsDelivr GCore", base = "https://gcore.jsdelivr.net/gh/Paradox-IQ/better-kez@", bust = false },
		{ name = "jsDelivr Fastly", base = "https://fastly.jsdelivr.net/gh/Paradox-IQ/better-kez@", bust = false },
		{ name = "jsDelivr CDN", base = "https://cdn.jsdelivr.net/gh/Paradox-IQ/better-kez@", bust = false },
	},
	UPD_VER_SOURCES = {
		{ name = "GitHub Raw", url = "https://raw.githubusercontent.com/Paradox-IQ/better-kez/main/version.txt", kind = "text", bust = true, fresh = true },
		{ name = "jsDelivr API", url = "https://data.jsdelivr.com/v1/packages/gh/Paradox-IQ/better-kez/resolved", kind = "jsdelivr", bust = true, fresh = true },
		{ name = "GitHub API", url = "https://api.github.com/repos/Paradox-IQ/better-kez/releases/latest", kind = "gh_release", bust = false, fresh = true },
		{ name = "jsDelivr Fastly", url = "https://fastly.jsdelivr.net/gh/Paradox-IQ/better-kez@latest/version.txt", kind = "text", bust = false, fresh = false },
		{ name = "jsDelivr CDN", url = "https://cdn.jsdelivr.net/gh/Paradox-IQ/better-kez@latest/version.txt", kind = "text", bust = false, fresh = false },
		{ name = "jsDelivr GCore", url = "https://gcore.jsdelivr.net/gh/Paradox-IQ/better-kez@latest/version.txt", kind = "text", bust = false, fresh = false },
	},
	UPD_FILE = "kez_pro.lua",
	UPD_MIN_BYTES = 10000,
	UPD_CHECK_SEC = 1800,
	ICONS = {
		kez_echo_slash = "panorama/images/spellicons/kez_echo_slash_png.vtex_c",
		kez_grappling_claw = "panorama/images/spellicons/kez_grappling_claw_png.vtex_c",
		kez_kazurai_katana = "panorama/images/spellicons/kez_kazurai_katana_png.vtex_c",
		kez_raptor_dance = "panorama/images/spellicons/kez_raptor_dance_png.vtex_c",
		kez_falcon_rush = "panorama/images/spellicons/kez_falcon_rush_png.vtex_c",
		kez_talon_toss = "panorama/images/spellicons/kez_talon_toss_png.vtex_c",
		kez_shodo_sai = "panorama/images/spellicons/kez_shodo_sai_png.vtex_c",
		kez_ravens_veil = "panorama/images/spellicons/kez_ravens_veil_png.vtex_c",
		kez_switch_weapons = "panorama/images/spellicons/kez_switch_weapons_sai_png.vtex_c",
		kez_shodo_sai_parry_cancel = "panorama/images/spellicons/kez_shodo_sai_parry_cancel_png.vtex_c",
	},
	NEUTRAL_TIPS = {
		item_ash_legion_shield = "kez_nt_ash",
		item_kobold_cup = "kez_nt_kobold",
		item_pogo_stick = "kez_nt_pogo",
		item_polliwog_charm = "kez_nt_polliwog",
		item_seeds_of_serenity = "kez_nt_seeds",
		item_brick = "kez_nt_brick",
		item_crippling_crossbow = "kez_nt_crossbow",
		item_jidi_pollen_bag = "kez_nt_jidi",
		item_mana_draught = "kez_nt_mana",
		item_metamorphic_mandible = "kez_nt_mandible",
		item_psychic_headband = "kez_nt_headband",
		item_idol_of_screeauk = "kez_nt_idol",
		item_demonicon = "kez_nt_demonicon",
		item_fallen_sky = "kez_nt_fallen",
		item_flicker = "kez_nt_flicker",
		item_heavy_blade = "kez_nt_heavy",
		item_minotaur_horn = "kez_nt_minotaur",
		item_riftshadow_prism = "kez_nt_rift",
	},
	SPELL_STANCE = {
		kez_echo_slash = "katana",
		kez_grappling_claw = "katana",
		kez_kazurai_katana = "katana",
		kez_raptor_dance = "katana",
		kez_falcon_rush = "sai",
		kez_talon_toss = "sai",
		kez_shodo_sai = "sai",
		kez_ravens_veil = "sai",
	},
	SPELL_ORDER = {
		"kez_echo_slash",
		"kez_grappling_claw",
		"kez_kazurai_katana",
		"kez_raptor_dance",
		"kez_falcon_rush",
		"kez_talon_toss",
		"kez_shodo_sai",
		"kez_ravens_veil",
	},
	SPELL_HELP = {
		kez_echo_slash = { "Q", "Echo Slash", "kez_label_kez_echo_slash", "kez_use_kez_echo_slash", "kez_when_kez_echo_slash" },
		kez_grappling_claw = { "W", "Grappling Claw", "kez_label_kez_grappling_claw", "kez_use_kez_grappling_claw", "kez_when_kez_grappling_claw" },
		kez_kazurai_katana = { "E", "Kazurai Katana", "kez_label_kez_kazurai_katana", "kez_use_kez_kazurai_katana", "kez_when_kez_kazurai_katana" },
		kez_raptor_dance = { "R", "Raptor Dance", "kez_label_kez_raptor_dance", "kez_use_kez_raptor_dance", "kez_when_kez_raptor_dance" },
		kez_falcon_rush = { "Q", "Falcon Rush", "kez_label_kez_falcon_rush", "kez_use_kez_falcon_rush", "kez_when_kez_falcon_rush" },
		kez_talon_toss = { "W", "Talon Toss", "kez_label_kez_talon_toss", "kez_use_kez_talon_toss", "kez_when_kez_talon_toss" },
		kez_shodo_sai = { "E", "Shodo Sai", "kez_label_kez_shodo_sai", "kez_use_kez_shodo_sai", "kez_when_kez_shodo_sai" },
		kez_ravens_veil = { "R", "Raven's Veil", "kez_label_kez_ravens_veil", "kez_use_kez_ravens_veil", "kez_when_kez_ravens_veil" },
	},
	LINKEN_FORBIDDEN = {
		item_urn_of_shadows = true,
		item_spirit_vessel = true,
		item_essence_distiller = true,
	},
	MS_DEFAULTS = {
		combo_abilities = {
			{ "kez_echo_slash", "panorama/images/spellicons/kez_echo_slash_png.vtex_c", true },
			{ "kez_grappling_claw", "panorama/images/spellicons/kez_grappling_claw_png.vtex_c", true },
			{ "kez_kazurai_katana", "panorama/images/spellicons/kez_kazurai_katana_png.vtex_c", true },
			{ "kez_raptor_dance", "panorama/images/spellicons/kez_raptor_dance_png.vtex_c", true },
			{ "kez_falcon_rush", "panorama/images/spellicons/kez_falcon_rush_png.vtex_c", true },
			{ "kez_talon_toss", "panorama/images/spellicons/kez_talon_toss_png.vtex_c", true },
			{ "kez_shodo_sai", "panorama/images/spellicons/kez_shodo_sai_png.vtex_c", true },
			{ "kez_ravens_veil", "panorama/images/spellicons/kez_ravens_veil_png.vtex_c", true },
		},
		items_important = {
			{ "item_black_king_bar", "panorama/images/items/black_king_bar_png.vtex_c", true },
			{ "item_blink", "panorama/images/items/blink_png.vtex_c", true },
			{ "item_swift_blink", "panorama/images/items/swift_blink_png.vtex_c", true },
			{ "item_overwhelming_blink", "panorama/images/items/overwhelming_blink_png.vtex_c", true },
			{ "item_arcane_blink", "panorama/images/items/arcane_blink_png.vtex_c", true },
			{ "item_abyssal_blade", "panorama/images/items/abyssal_blade_png.vtex_c", true },
			{ "item_sheepstick", "panorama/images/items/sheepstick_png.vtex_c", true },
			{ "item_bloodthorn", "panorama/images/items/bloodthorn_png.vtex_c", true },
			{ "item_orchid", "panorama/images/items/orchid_png.vtex_c", true },
			{ "item_nullifier", "panorama/images/items/nullifier_png.vtex_c", true },
			{ "item_harpoon", "panorama/images/items/harpoon_png.vtex_c", true },
		},
		items_semi = {
			{ "item_satanic", "panorama/images/items/satanic_png.vtex_c", true },
			{ "item_manta", "panorama/images/items/manta_png.vtex_c", true },
			{ "item_disperser", "panorama/images/items/disperser_png.vtex_c", true },
			{ "item_diffusal_blade", "panorama/images/items/diffusal_blade_png.vtex_c", true },
			{ "item_silver_edge", "panorama/images/items/silver_edge_png.vtex_c", true },
			{ "item_invis_sword", "panorama/images/items/invis_sword_png.vtex_c", true },
			{ "item_spirit_vessel", "panorama/images/items/spirit_vessel_png.vtex_c", true },
			{ "item_shivas_guard", "panorama/images/items/shivas_guard_png.vtex_c", true },
			{ "item_heavens_halberd", "panorama/images/items/heavens_halberd_png.vtex_c", true },
			{ "item_skypiercer", "panorama/images/items/skypiercer_png.vtex_c", true },
		},
		items_other = {
			{ "item_blade_mail", "panorama/images/items/blade_mail_png.vtex_c", true },
			{ "item_lotus_orb", "panorama/images/items/lotus_orb_png.vtex_c", false },
			{ "item_phase_boots", "panorama/images/items/phase_boots_png.vtex_c", true },
			{ "item_mask_of_madness", "panorama/images/items/mask_of_madness_png.vtex_c", true },
			{ "item_bloodstone", "panorama/images/items/bloodstone_png.vtex_c", true },
			{ "item_cyclone", "panorama/images/items/cyclone_png.vtex_c", false },
			{ "item_wind_waker", "panorama/images/items/wind_waker_png.vtex_c", false },
			{ "item_rod_of_atos", "panorama/images/items/rod_of_atos_png.vtex_c", true },
			{ "item_gungir", "panorama/images/items/gungir_png.vtex_c", true },
			{ "item_dagon", "panorama/images/items/dagon_png.vtex_c", true },
		},
		items_extra = {
			{ "item_urn_of_shadows", "panorama/images/items/urn_of_shadows_png.vtex_c", true },
			{ "item_essence_distiller", "panorama/images/items/essence_distiller_png.vtex_c", true },
			{ "item_blood_grenade", "panorama/images/items/blood_grenade_png.vtex_c", true },
			{ "item_pipe", "panorama/images/items/pipe_png.vtex_c", false },
			{ "item_crimson_guard", "panorama/images/items/crimson_guard_png.vtex_c", false },
			{ "item_guardian_greaves", "panorama/images/items/guardian_greaves_png.vtex_c", false },
			{ "item_mekansm", "panorama/images/items/mekansm_png.vtex_c", false },
			{ "item_boots_of_bearing", "panorama/images/items/boots_of_bearing_png.vtex_c", false },
		},
		neutral_items = {
			{ "item_ash_legion_shield", "panorama/images/items/ash_legion_shield_png.vtex_c", true },
			{ "item_kobold_cup", "panorama/images/items/kobold_cup_png.vtex_c", true },
			{ "item_pogo_stick", "panorama/images/items/pogo_stick_png.vtex_c", false },
			{ "item_polliwog_charm", "panorama/images/items/polliwog_charm_png.vtex_c", true },
			{ "item_seeds_of_serenity", "panorama/images/items/seeds_of_serenity_png.vtex_c", true },
			{ "item_brick", "panorama/images/items/brick_png.vtex_c", true },
			{ "item_crippling_crossbow", "panorama/images/items/crippling_crossbow_png.vtex_c", true },
			{ "item_jidi_pollen_bag", "panorama/images/items/jidi_pollen_bag_png.vtex_c", true },
			{ "item_mana_draught", "panorama/images/items/mana_draught_png.vtex_c", true },
			{ "item_metamorphic_mandible", "panorama/images/items/metamorphic_mandible_png.vtex_c", false },
			{ "item_psychic_headband", "panorama/images/items/psychic_headband_png.vtex_c", false },
			{ "item_idol_of_screeauk", "panorama/images/items/idol_of_screeauk_png.vtex_c", true },
			{ "item_demonicon", "panorama/images/items/demonicon_png.vtex_c", true },
			{ "item_fallen_sky", "panorama/images/items/fallen_sky_png.vtex_c", false },
			{ "item_flicker", "panorama/images/items/flicker_png.vtex_c", true },
			{ "item_heavy_blade", "panorama/images/items/heavy_blade_png.vtex_c", true },
			{ "item_minotaur_horn", "panorama/images/items/minotaur_horn_png.vtex_c", true },
			{ "item_riftshadow_prism", "panorama/images/items/riftshadow_prism_png.vtex_c", false },
		},
		linken_items = {
			{ "item_diffusal_blade", "panorama/images/items/diffusal_blade_png.vtex_c", true },
			{ "item_disperser", "panorama/images/items/disperser_png.vtex_c", true },
			{ "item_harpoon", "panorama/images/items/harpoon_png.vtex_c", true },
			{ "item_orchid", "panorama/images/items/orchid_png.vtex_c", true },
			{ "item_bloodthorn", "panorama/images/items/bloodthorn_png.vtex_c", true },
			{ "item_rod_of_atos", "panorama/images/items/rod_of_atos_png.vtex_c", true },
			{ "item_cyclone", "panorama/images/items/cyclone_png.vtex_c", true },
			{ "item_force_staff", "panorama/images/items/force_staff_png.vtex_c", true },
			{ "item_hurricane_pike", "panorama/images/items/hurricane_pike_png.vtex_c", true },
			{ "item_heavens_halberd", "panorama/images/items/heavens_halberd_png.vtex_c", false },
			{ "item_skypiercer", "panorama/images/items/skypiercer_png.vtex_c", false },
			{ "item_nullifier", "panorama/images/items/nullifier_png.vtex_c", false },
			{ "item_dagon", "panorama/images/items/dagon_png.vtex_c", false },
			{ "item_sheepstick", "panorama/images/items/sheepstick_png.vtex_c", false },
			{ "item_wind_waker", "panorama/images/items/wind_waker_png.vtex_c", false },
			{ "item_abyssal_blade", "panorama/images/items/abyssal_blade_png.vtex_c", false },
		},
		combo_items = {},
	},
	HUD_INV_ITEMS = {},
	BUILDER_ACTIONS = {
		"kez_echo_slash",
		"kez_grappling_claw",
		"kez_kazurai_katana",
		"kez_raptor_dance",
		"kez_falcon_rush",
		"kez_talon_toss",
		"kez_shodo_sai",
		"kez_ravens_veil",
		"kez_switch_weapons",
		"attack",
		"item_blink",
		"item_black_king_bar",
		"item_abyssal_blade",
		"item_sheepstick",
		"item_nullifier",
		"item_bloodthorn",
		"item_orchid",
		"item_harpoon",
		"item_satanic",
		"item_manta",
		"item_disperser",
		"item_diffusal_blade",
		"item_silver_edge",
		"item_shivas_guard",
		"item_phase_boots",
		"item_blood_grenade",
	},
	BUILDER_PRESETS = {
		{
			name = "aghs",
			auto_swap = true,
			smart_items = true,
			strict = false,
			actions = {
				"item_blink",
				"kez_ravens_veil",
				"kez_raptor_dance",
				"kez_talon_toss",
				"kez_echo_slash",
				"kez_falcon_rush",
				"kez_grappling_claw",
				"attack",
				"kez_kazurai_katana",
			},
		},
		{
			name = "silence",
			auto_swap = true,
			smart_items = true,
			strict = false,
			actions = {
				"item_blink",
				"kez_talon_toss",
				"kez_grappling_claw",
				"kez_echo_slash",
				"kez_falcon_rush",
				"attack",
				"kez_kazurai_katana",
			},
		},
		{
			name = "bleed",
			auto_swap = true,
			smart_items = true,
			strict = false,
			actions = {
				"kez_falcon_rush",
				"kez_echo_slash",
				"kez_grappling_claw",
				"attack",
				"attack",
				"kez_kazurai_katana",
			},
		},
		{
			name = "double_ult",
			auto_swap = true,
			smart_items = true,
			strict = false,
			actions = {
				"item_blink",
				"item_black_king_bar",
				"kez_ravens_veil",
				"kez_raptor_dance",
				"kez_echo_slash",
				"kez_talon_toss",
				"kez_grappling_claw",
				"kez_falcon_rush",
				"kez_kazurai_katana",
			},
		},
		{
			name = "katana_qw", auto_swap = true, smart_items = true, strict = false,
			actions = { "kez_echo_slash", "kez_grappling_claw" },
		},
		{
			name = "katana_wq", auto_swap = true, smart_items = true, strict = false,
			actions = { "kez_grappling_claw", "kez_echo_slash" },
		},
	},
	ACTION_TOKENS = {},
	TOKEN_ACTIONS = {},
	BUILDER_ACTION_MAP = {},
}

do
	local ci = K.MS_DEFAULTS.combo_items
	local cat_keys = { "items_important", "items_semi", "items_other", "items_extra" }
	for c = 1, #cat_keys do
		local list = K.MS_DEFAULTS[cat_keys[c]]
		for i = 1, #list do
			local row = list[i]
			ci[#ci + 1] = row
			local rec = K.HUD_INV_ITEMS[row[1]] or {}
			rec.item = row[1]
			rec.combo = true
			K.HUD_INV_ITEMS[row[1]] = rec
		end
	end
	local lk = K.MS_DEFAULTS.linken_items
	for i = 1, #lk do
		local nm = lk[i][1]
		local rec = K.HUD_INV_ITEMS[nm] or {}
		rec.item = nm
		rec.linken = true
		K.HUD_INV_ITEMS[nm] = rec
	end
	local nt = K.MS_DEFAULTS.neutral_items
	for i = 1, #nt do
		local nm = nt[i][1]
		K.HUD_INV_ITEMS[nm] = { item = nm, neutral = true }
	end
	K.HUD_INV_ITEMS["item_dagon_2"] = K.HUD_INV_ITEMS["item_dagon"]
	K.HUD_INV_ITEMS["item_dagon_3"] = K.HUD_INV_ITEMS["item_dagon"]
	K.HUD_INV_ITEMS["item_dagon_4"] = K.HUD_INV_ITEMS["item_dagon"]
	K.HUD_INV_ITEMS["item_dagon_5"] = K.HUD_INV_ITEMS["item_dagon"]
	local ba = K.BUILDER_ACTIONS
	for i = 1, #ba do
		local tok = string.char(64 + i)
		K.ACTION_TOKENS[ba[i]] = tok
		K.TOKEN_ACTIONS[tok] = ba[i]
		K.BUILDER_ACTION_MAP[ba[i]] = true
	end
end

local H = {}

function H.upd_escape_pat(s)
	return (tostring(s or ""):gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

function H.upd_parse_ver(s)
	local t = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local a, b, c = t:match("^v?(%d+)%.(%d+)%.(%d+)$")
	if not a then
		return nil
	end
	return { tonumber(a), tonumber(b), tonumber(c) }
end

function H.upd_extract_ver(body, kind)
	if type(body) ~= "string" or #body == 0 then
		return nil
	end
	if body:sub(1, 3) == "\239\187\191" then
		body = body:sub(4)
	end
	if body:find("^%s*<") then
		return nil
	end
	if kind == "jsdelivr" then
		local v = body:match('"version"%s*:%s*"([^"]+)"')
		return v and H.upd_parse_ver(v) or nil
	elseif kind == "gh_release" then
		local assets_pos = body:find('"assets"%s*:')
		local head = assets_pos and body:sub(1, assets_pos - 1) or body
		if head:find('"draft"%s*:%s*true') or head:find('"prerelease"%s*:%s*true') then
			return nil
		end
		local v = head:match('"tag_name"%s*:%s*"([^"]+)"')
		return v and H.upd_parse_ver(v) or nil
	end
	if body:find("<", 1, true) then
		return nil
	end
	return H.upd_parse_ver(body)
end

function H.upd_ver_cmp(va, vb)
	if not va or not vb then return nil end
	for i = 1, 3 do
		if va[i] < vb[i] then return -1 end
		if va[i] > vb[i] then return 1 end
	end
	return 0
end

function H.upd_path_safe(path)
	if type(path) ~= "string" or path == "" then
		return false
	end
	if path:find("..", 1, true) then
		return false
	end
	for i = 1, #path do
		local b = path:byte(i)
		if b < 32 or b > 126 then
			return false
		end
	end
	return true
end

function H.upd_read_file(path)
	if not H.upd_path_safe(path) or not io or type(io.open) ~= "function" then
		return nil
	end
	local f = io.open(path, "rb")
	if not f then
		return nil
	end
	local data = f:read("*a")
	f:close()
	return data
end

function H.upd_write_file(path, content)
	if not H.upd_path_safe(path) or type(content) ~= "string" or not io or type(io.open) ~= "function" then
		return false
	end
	local orig = H.upd_read_file(path)
	local bak = path .. ".backup"
	local tmp = path .. ".tmp"
	local bak_ok = false
	if orig and #orig > 0 then
		local fb = io.open(bak, "wb")
		if fb then
			local ok_bw = fb:write(orig)
			local ok_bf = fb:flush()
			local ok_bc = fb:close()
			if ok_bw and ok_bf ~= false and ok_bc ~= false and H.upd_read_file(bak) == orig then
				bak_ok = true
			end
		end
		if not bak_ok then
			return false
		end
	end
	local has_rm = os and type(os.remove) == "function"
	local has_rn = os and type(os.rename) == "function"
	local ft = io.open(tmp, "wb")
	if ft then
		local ok_tw = ft:write(content)
		local ok_tf = ft:flush()
		local ok_tc = ft:close()
		local verify = H.upd_read_file(tmp)
		if ok_tw and ok_tf ~= false and ok_tc ~= false and verify == content then
			if has_rm and has_rn then
				local old_path = path .. ".old"
				os.remove(old_path)
				local moved_old = false
				if orig and #orig > 0 then
					moved_old = os.rename(path, old_path) == true
				end
				local ok_ren = os.rename(tmp, path) == true
				if ok_ren and H.upd_read_file(path) == content then
					if moved_old then
						os.remove(old_path)
					end
					return true
				end
				if moved_old then
					if ok_ren and H.upd_read_file(old_path) == orig and H.upd_can_open(path) then
						os.remove(path)
					end
					os.rename(old_path, path)
				elseif bak_ok and H.upd_read_file(path) ~= orig then
					os.rename(bak, path)
				end
			end
		end
		if has_rm then
			os.remove(tmp)
		end
	end
	return false
end

function H.upd_is_own_script(data)
	if type(data) ~= "string" or #data < K.UPD_MIN_BYTES then return false end
	local head = data:sub(1, math.min(#data, 524288))
	local tail = data:sub(-128)
	if not head:find(K.FINGERPRINT_KEY, 1, true) then return false end
	if not head:find('HERO_NAME%s*=%s*"' .. H.upd_escape_pat(K.HERO_NAME) .. '"') then return false end
	if not head:find('DB_KEY%s*=%s*"' .. H.upd_escape_pat(K.DB_KEY) .. '"') then return false end
	if not tail:find("return%s+script%s*$") then return false end
	return true
end

function H.upd_validate_script(body, target_ver)
	if type(body) ~= "string" or #body < K.UPD_MIN_BYTES then
		return false
	end
	if body:sub(1, 3) == "\239\187\191" then
		body = body:sub(4)
	end
	if body:find("^%s*<") then
		return false
	end
	if not H.upd_is_own_script(body) then
		return false
	end
	local head = body:sub(1, math.min(#body, 524288))
	local rv = head:match('^%s*VERSION%s*=%s*"([^"]+)"') or head:match('\r?\n%s*VERSION%s*=%s*"([^"]+)"')
	local rv_t = H.upd_parse_ver(rv)
	local tv_t = H.upd_parse_ver(target_ver)
	if not rv_t or not tv_t or H.upd_ver_cmp(rv_t, tv_t) ~= 0 then
		return false
	end
	if not body:find("return%s+script%s*$") then
		return false
	end
	if type(load) == "function" then
		local chunk = load(body, K.DB_KEY .. "_upd", "t")
		if not chunk then
			return false
		end
	end
	return true
end

function H.upd_kv_get(key, def)
	if type(db) == "userdata" or type(db) == "table" then
		local v = db[K.DB_KEY .. "_" .. key]
		if v ~= nil and v ~= "" then
			return v
		end
	end
	return def
end

function H.upd_kv_set(key, val)
	if type(db) == "userdata" or type(db) == "table" then
		if val == nil or val == "" then
			db[K.DB_KEY .. "_" .. key] = nil
		else
			db[K.DB_KEY .. "_" .. key] = val
		end
	end
end

function H.upd_can_open(path)
	if not H.upd_path_safe(path) or not io or type(io.open) ~= "function" then
		return false
	end
	local f = io.open(path, "rb")
	if not f then
		return false
	end
	f:close()
	return true
end

function H.upd_scripts_dir()
	if H.upd_can_open("scripts/" .. K.UPD_FILE) or H.upd_can_open("debug.log") or H.upd_can_open("gui.json") then
		return "scripts", "."
	end
	local dir = ""
	if Engine and type(Engine.GetCheatDirectory) == "function" then
		dir = tostring(Engine.GetCheatDirectory() or ""):gsub("\\", "/"):gsub("/+$", "")
	end
	if H.upd_path_safe(dir) then
		return dir .. "/scripts", dir
	end
	return nil, nil
end

function H.upd_is_browser_dup_name(fname)
	local low = tostring(fname or ""):lower()
	local canon_low = K.UPD_FILE:lower()
	if low == "" or low == canon_low then
		return false
	end
	local stem = canon_low:gsub("%.lua$", "")
	local esc = H.upd_escape_pat(stem)
	if low:match("^" .. esc .. "%s*%(%d+%).*%.lua$") then
		return true
	end
	if low:match("^" .. esc .. "[_%-]%d+%.lua$") then
		return true
	end
	if low:match("^" .. esc .. "%s*%-.*%.lua$") then
		return true
	end
	return false
end

function H.upd_read_log_scripts(cheat_dir)
	local out = {}
	if not cheat_dir or not io or type(io.open) ~= "function" then
		return out
	end
	local log_path = (cheat_dir == "." or cheat_dir == "") and "debug.log" or (cheat_dir .. "/debug.log")
	if not H.upd_path_safe(log_path) then
		return out
	end
	local f = io.open(log_path, "rb")
	if not f then
		return out
	end
	local txt = nil
	if type(f.seek) == "function" then
		local sz = f:seek("end")
		if type(sz) == "number" then
			f:seek("set", math.max(0, sz - 65536))
			txt = f:read(65536)
		end
	end
	if not txt then
		txt = f:read("*a")
	end
	f:close()
	if type(txt) ~= "string" or #txt == 0 then
		return out
	end
	local last_pos = nil
	local from = 1
	while true do
		local p = txt:find("loaded userscripts:", from, true)
		if not p then
			break
		end
		last_pos = p + 19
		from = last_pos
	end
	if not last_pos then
		return out
	end
	local chunk = txt:sub(last_pos)
	local started = false
	for raw in chunk:gmatch("([^\r\n]*)[\r\n]?") do
		local line = raw:gsub("^%s+", ""):gsub("%s+$", "")
		if line == "" then
			if started then
				break
			end
		else
			local valid = line:find("%.lua$") and (not line:find('[/\\:%*%?"<>|]')) and (not line:find("..", 1, true)) and H.upd_path_safe(line)
			if not valid then
				if started then
					break
				end
			else
				started = true
				out[#out + 1] = line
			end
		end
	end
	return out
end

function H.upd_inspect_file(path, fname)
	if not H.upd_path_safe(path) or not io or type(io.open) ~= "function" then
		return nil
	end
	local f = io.open(path, "rb")
	if not f then
		return nil
	end
	local sz = nil
	local head_txt, tail_txt = nil, nil
	if type(f.seek) == "function" then
		sz = f:seek("end")
		if type(sz) == "number" then
			if sz < K.UPD_MIN_BYTES then
				f:close()
				return nil
			end
			f:seek("set", 0)
			head_txt = f:read(math.min(sz, 524288))
			f:seek("set", math.max(0, sz - 128))
			tail_txt = f:read(128)
		end
	end
	if not head_txt then
		head_txt = f:read("*a")
		tail_txt = head_txt and head_txt:sub(-128) or ""
		sz = head_txt and #head_txt or 0
	end
	f:close()
	if type(head_txt) ~= "string" or #head_txt < K.UPD_MIN_BYTES or type(tail_txt) ~= "string" then
		return nil
	end
	if not head_txt:find(K.FINGERPRINT_KEY, 1, true) then
		return nil
	end
	if not head_txt:find('HERO_NAME%s*=%s*"' .. H.upd_escape_pat(K.HERO_NAME) .. '"') then
		return nil
	end
	if not head_txt:find('DB_KEY%s*=%s*"' .. H.upd_escape_pat(K.DB_KEY) .. '"') then
		return nil
	end
	if not tail_txt:find("return%s+script%s*$") then
		return nil
	end
	local ver = head_txt:match('\r?\n%s*VERSION%s*=%s*"(v?%d+%.%d+%.%d+)"') or head_txt:match('^%s*VERSION%s*=%s*"(v?%d+%.%d+%.%d+)"')
	local ver_t = H.upd_parse_ver(ver) or { 0, 0, 0 }
	return {
		name = fname,
		path = path,
		size = sz,
		known_ver = ver ~= nil,
		ver = ver or "v0.0.0",
		ver_t = ver_t,
		is_canon = (fname:lower() == K.UPD_FILE:lower()),
	}
end

function H.upd_clean_copies(canon_path, bytes, files)
	local removed, locked = 0, 0
	if not canon_path or not bytes or not H.upd_path_safe(canon_path) then return 0, math.max(0, #files - 1), false end
	local prefix = canon_path:match("^(.*[/])")
	if not prefix or canon_path:lower() ~= (prefix .. K.UPD_FILE):lower() then return 0, math.max(0, #files - 1), false end
	for i = 1, #files do
		local f = files[i]
		if not f.is_canon and f.path:lower() ~= canon_path:lower() then
			local allowed = f.path == prefix .. f.name and H.upd_is_browser_dup_name(f.name)
				and H.upd_path_safe(f.path) and f.known_ver and f.size == #bytes
			if allowed and os and type(os.remove) == "function"
				and H.upd_read_file(canon_path) == bytes and H.upd_read_file(f.path) == bytes
				and os.remove(f.path) and not H.upd_can_open(f.path) then
				removed = removed + 1
			else
				locked = locked + 1
				if Log and type(Log.Write) == "function" then
					Log.Write("[" .. K.SCRIPT_TITLE .. "] Kept unverified, differing or locked copy: " .. f.name)
				end
			end
		end
	end
	return removed, locked, false
end

function H.upd_scan_files(include_log)
	local sdir, cdir = H.upd_scripts_dir()
	if not sdir then
		return {}
	end
	local cands = {}
	local seen = {}
	local function add_cand(nm)
		if type(nm) ~= "string" or nm == "" then
			return
		end
		local low = nm:lower()
		if not seen[low] then
			seen[low] = true
			cands[#cands + 1] = nm
		end
	end
	if include_log and cdir then
		local logged = H.upd_read_log_scripts(cdir)
		for i = 1, #logged do
			add_cand(logged[i])
		end
	end
	local stem = K.UPD_FILE:gsub("%.lua$", "")
	add_cand(K.UPD_FILE)
	for i = 1, 25 do
		add_cand(stem .. " (" .. tostring(i) .. ").lua")
	end
	for i = 1, 15 do
		add_cand(stem .. "(" .. tostring(i) .. ").lua")
		add_cand(stem .. "_" .. tostring(i) .. ".lua")
		add_cand(stem .. "-" .. tostring(i) .. ".lua")
	end
	add_cand(stem .. " (1) (1).lua")
	add_cand(stem .. " - Copy.lua")
	local found = {}
	for i = 1, #cands do
		local nm = cands[i]
		local rec = H.upd_inspect_file(sdir .. "/" .. nm, nm)
		if rec then
			found[#found + 1] = rec
		end
	end
	return found
end

function H.upd_detect_duplicates()
	local files = H.upd_scan_files(true)
	if #files <= 1 then
		return 0, files
	end
	return #files - 1, files
end

do
	local inst_key = "__" .. K.DB_KEY .. "_inst"
	local scan_key = "__" .. K.DB_KEY .. "_scan"
	local g_tbl = type(_G) == "table" and _G or nil
	local cb_mgr = g_tbl and g_tbl["CallbacksManager"] or nil
	local load_gen = (type(cb_mgr) == "table" and tonumber(cb_mgr.load_count)) or 0
	local now_clk = (os and type(os.clock) == "function") and os.clock() or 0
	local prev = g_tbl and g_tbl[inst_key] or nil
	local same_pass = type(prev) == "table" and prev.loaded == false and prev.gen == load_gen and math.abs(now_clk - (prev.at or 0)) < 15.0
	if same_pass then
		prev.blocked = (prev.blocked or 0) + 1
		if Log and type(Log.Write) == "function" then
			Log.Write("[" .. K.SCRIPT_TITLE .. "] Skipped duplicate instance (" .. K.VERSION .. ")")
		end
		return {}
	end
	local scan = g_tbl and g_tbl[scan_key] or nil
	local disk_files = nil
	if type(scan) == "table" and scan.gen == load_gen and math.abs(now_clk - (scan.at or 0)) < 15.0 and type(scan.files) == "table" then
		disk_files = scan.files
	else
		disk_files = H.upd_scan_files(true)
		if g_tbl then
			g_tbl[scan_key] = { gen = load_gen, at = now_clk, files = disk_files }
		end
	end
	local my_ver_t = H.upd_parse_ver(K.VERSION)
	if my_ver_t and #disk_files >= 2 then
		for i = 1, #disk_files do
			local f = disk_files[i]
			if H.upd_ver_cmp(f.ver_t, my_ver_t) > 0 then
				return {}
			end
		end
	end
	local prev_menu = Menu and type(Menu.Find) == "function" and Menu.Find("Heroes", "Hero List", K.TAB_NAME, "Main Settings", K.FINGERPRINT_KEY, "kez_enable") ~= nil
	if prev_menu and #disk_files >= 2 then
		local shim_inst = { gen = load_gen, loaded = false, ver = K.VERSION, at = now_clk, cleanup_only = true }
		if g_tbl then
			g_tbl[inst_key] = shim_inst
		end
		local shim_done = false
		return {
			OnScriptsLoaded = function()
				shim_inst.loaded = true
				if shim_done then return end
				shim_done = true
				if g_tbl then g_tbl[scan_key] = nil end
				local dup_count = #disk_files - 1
				if dup_count > 0 then
					local msg = string.format(L("kez_upd_toast_dup_found"), dup_count)
					if Log and type(Log.Write) == "function" then
						Log.Write(msg)
					end
					if Render and type(Render.CenteredNotification) == "function" then
						Render.CenteredNotification(msg, 7.0)
					end
				end
			end,
		}
	end
	if g_tbl then
		g_tbl[inst_key] = { gen = load_gen, loaded = false, ver = K.VERSION, at = now_clk, cleanup_only = false }
	end
end

local ui = {}

do
	local tab = UI.Create("Heroes", "Hero List", K.TAB_NAME)
	tab:Image(K.HERO_ICON)

	local p_main = tab:Create("Main Settings")
	local g_main = p_main:Create("kez_group_main", Enum.GroupSide.Left)
	local g_items = p_main:Create("kez_group_items", Enum.GroupSide.Right)

	ui.builtin_kez_warn = g_main:Label("kez_builtin_kez_warn", "\u{f05a}")
	ui.builtin_kez_warn:ToolTip("kez_builtin_kez_warn_tip")
	ui.builtin_kez_warn:Visible(false)

	ui.ks_warn = g_main:Label("kez_ks_warn", "\u{f05a}")
	ui.ks_warn:ToolTip("kez_ks_warn_tip")
	ui.ks_warn:Visible(false)

	ui.enable = g_main:Switch("kez_enable", true, "\u{f011}")
	ui.enable:ToolTip("kez_enable_tip")
	local g_extra = ui.enable:Gear("kez_gear_extra", "\u{f0c9}")
	ui.play_preset = g_extra:Combo("kez_play_preset", { "kez_pp_aggro", "kez_pp_balanced", "kez_pp_safe" }, 0)
	ui.play_preset:Icon("\u{f1de}")
	ui.play_preset:ToolTip("kez_play_preset_tip")
	ui.apply_preset = g_extra:Button("kez_apply_preset", function() end)
	ui.apply_preset:Icon("\u{f00c}")
	ui.apply_preset:ToolTip("kez_apply_preset_tip")
	ui.debug_trace = g_extra:Switch("kez_debug_trace", false, "\u{f188}")
	ui.debug_trace:ToolTip("kez_debug_trace_tip")
	ui.manual_pause_ms = g_extra:Slider("kez_manual_pause_ms", 150, 800, 280, "%d ms")
	ui.manual_pause_ms:Icon("\u{f04c}")
	ui.manual_pause_ms:ToolTip("kez_manual_pause_ms_tip")

	ui.combo_key = g_main:Bind("kez_combo_key", Enum.ButtonCode.KEY_NONE, "\u{f0e7}")
	ui.combo_key:ToolTip("kez_combo_key_tip")
	ui.escape_key = g_main:Bind("kez_escape_key", Enum.ButtonCode.KEY_NONE, "\u{f52b}")
	ui.escape_key:ToolTip("kez_escape_key_tip")
	ui.stack_key = g_main:Bind("kez_stack_key", Enum.ButtonCode.KEY_NONE, "\u{f5bb}")
	ui.stack_key:ToolTip("kez_stack_key_tip")

	ui.target_mode = g_main:Combo("kez_target_mode", { "kez_tm_adaptive", "kez_tm_hold", "kez_tm_cursor" }, 0)
	ui.target_mode:Icon("\u{f05b}")
	ui.target_mode:ToolTip("kez_target_mode_tip")
	ui.cursor_radius = g_main:Slider("kez_cursor_radius", 300, 1200, 750, "%d")
	ui.cursor_radius:Icon("\u{f140}")
	ui.cursor_radius:ToolTip("kez_cursor_radius_tip")
	ui.combo_slot_active = g_main:Combo("kez_combo_slot_active", { "kez_cs_auto", "kez_cs_1", "kez_cs_2", "kez_cs_3", "kez_cs_4" }, 0)
	ui.combo_slot_active:Icon("\u{f0cb}")
	ui.combo_slot_active:ToolTip("kez_combo_slot_active_tip")
	ui.orbwalk = g_main:Switch("kez_orbwalk", true, "\u{f554}")
	ui.orbwalk:ToolTip("kez_orbwalk_tip")

	ui.lbl_items_usage = g_items:Label("kez_lbl_items_usage", "\u{f00a}")
	ui.lbl_items_usage:ToolTip("kez_lbl_items_usage_tip")
	local g_usage = ui.lbl_items_usage:Gear("kez_gear_items_usage", "\u{f0c9}")
	ui.items_important = g_usage:MultiSelect("kez_items_important", K.MS_DEFAULTS.items_important, true)
	ui.items_important:ToolTip("kez_items_important_tip")
	ui.items_semi = g_usage:MultiSelect("kez_items_semi", K.MS_DEFAULTS.items_semi, true)
	ui.items_semi:ToolTip("kez_items_semi_tip")
	ui.items_other = g_usage:MultiSelect("kez_items_other", K.MS_DEFAULTS.items_other, true)
	ui.items_other:ToolTip("kez_items_other_tip")
	ui.items_extra = g_usage:MultiSelect("kez_items_extra", K.MS_DEFAULTS.items_extra, true)
	ui.items_extra:ToolTip("kez_items_extra_tip")
	ui.neutral_items = g_usage:MultiSelect("kez_neutral_items", K.MS_DEFAULTS.neutral_items, true)
	ui.neutral_items:ToolTip("kez_neutral_items_tip")

	local cat_widgets = {
		{ ui.items_important, K.MS_DEFAULTS.items_important },
		{ ui.items_semi, K.MS_DEFAULTS.items_semi },
		{ ui.items_other, K.MS_DEFAULTS.items_other },
		{ ui.items_extra, K.MS_DEFAULTS.items_extra },
	}
	local owner_map = {}
	for c = 1, #cat_widgets do
		local w = cat_widgets[c][1]
		local rows = cat_widgets[c][2]
		for i = 1, #rows do
			owner_map[rows[i][1]] = w
		end
	end
	owner_map["item_dagon_2"] = ui.items_other
	owner_map["item_dagon_3"] = ui.items_other
	owner_map["item_dagon_4"] = ui.items_other
	owner_map["item_dagon_5"] = ui.items_other
	ui.combo_items = {
		disabled = false,
		owner_map = owner_map,
		Get = function(_, id)
			local w = id and owner_map[id] or nil
			if not w then return nil end
			local lookup_id = id
			if id == "item_dagon_2" or id == "item_dagon_3" or id == "item_dagon_4" or id == "item_dagon_5" then
				lookup_id = "item_dagon"
			end
			return w:Get(lookup_id)
		end,
		Set = function(_, id, val)
			local w = id and owner_map[id] or nil
			if not w then return end
			local lookup_id = id
			if id == "item_dagon_2" or id == "item_dagon_3" or id == "item_dagon_4" or id == "item_dagon_5" then
				lookup_id = "item_dagon"
			end
			w:Set(lookup_id, val)
		end,
		ListEnabled = function()
			local out = {}
			for c = 1, #cat_widgets do
				local w = cat_widgets[c][1]
				if w and type(w.ListEnabled) == "function" then
					local list = w:ListEnabled()
					if type(list) == "table" then
						for i = 1, #list do
							out[#out + 1] = list[i]
						end
					end
				end
			end
			return out
		end,
		Disabled = function(self, v)
			local flag = (v == true)
			self.disabled = flag
			for c = 1, #cat_widgets do
				cat_widgets[c][1]:Disabled(flag)
			end
		end,
		SetCallback = function(_, fn)
			for c = 1, #cat_widgets do
				local w = cat_widgets[c][1]
				if w and type(w.SetCallback) == "function" then
					w:SetCallback(fn)
				end
			end
		end,
	}

	ui.lbl_team_items = g_items:Label("kez_lbl_team_items", "\u{f0c0}")
	ui.lbl_team_items:ToolTip("kez_lbl_team_items_tip")
	local g_team = ui.lbl_team_items:Gear("kez_gear_team_items", "\u{f0c9}")
	ui.team_pipe = g_team:Slider("kez_team_pipe", 1, 5, 1, "%d")
	ui.team_pipe:Image("panorama/images/items/pipe_png.vtex_c")
	ui.team_pipe:ToolTip("kez_team_pipe_tip")
	ui.team_crimson = g_team:Slider("kez_team_crimson", 1, 5, 1, "%d")
	ui.team_crimson:Image("panorama/images/items/crimson_guard_png.vtex_c")
	ui.team_crimson:ToolTip("kez_team_crimson_tip")
	ui.team_greaves = g_team:Slider("kez_team_greaves", 1, 5, 2, "%d")
	ui.team_greaves:Image("panorama/images/items/guardian_greaves_png.vtex_c")
	ui.team_greaves:ToolTip("kez_team_greaves_tip")
	ui.team_bearing = g_team:Slider("kez_team_bearing", 1, 5, 2, "%d")
	ui.team_bearing:Image("panorama/images/items/boots_of_bearing_png.vtex_c")
	ui.team_bearing:ToolTip("kez_team_bearing_tip")
	ui.team_shivas = g_team:Slider("kez_team_shivas", 1, 5, 1, "%d")
	ui.team_shivas:Image("panorama/images/items/shivas_guard_png.vtex_c")
	ui.team_shivas:ToolTip("kez_team_shivas_tip")
	ui.distiller_ally = g_team:Switch("kez_distiller_ally", true, "panorama/images/items/essence_distiller_png.vtex_c")
	ui.distiller_ally:ToolTip("kez_distiller_ally_tip")
	ui.distiller_ally_hp = g_team:Slider("kez_distiller_ally_hp", 15, 85, 55, "%d%%")
	ui.distiller_ally_hp:Image("panorama/images/items/essence_distiller_png.vtex_c")
	ui.distiller_ally_hp:ToolTip("kez_distiller_ally_hp_tip")

	ui.lbl_items_cond = g_items:Label("kez_lbl_items_cond", "\u{f1de}")
	ui.lbl_items_cond:ToolTip("kez_lbl_items_cond_tip")
	local g_cond = ui.lbl_items_cond:Gear("kez_gear_items_cond", "\u{f0c9}")
	ui.items_enable = g_cond:Switch("kez_items_enable", true, "panorama/images/items/blink_png.vtex_c")
	ui.items_enable:ToolTip("kez_items_enable_tip")
	ui.neutrals_enable = g_cond:Switch("kez_neutrals_enable", true, "panorama/images/items/minotaur_horn_png.vtex_c")
	ui.neutrals_enable:ToolTip("kez_neutrals_enable_tip")
	ui.bkb_smart = g_cond:Switch("kez_bkb_smart", true, "panorama/images/items/black_king_bar_png.vtex_c")
	ui.bkb_smart:ToolTip("kez_bkb_smart_tip")
	ui.bkb_distance = g_cond:Slider("kez_bkb_distance", 250, 900, 600, "%d")
	ui.bkb_distance:Image("panorama/images/items/black_king_bar_png.vtex_c")
	ui.bkb_distance:ToolTip("kez_bkb_distance_tip")
	ui.satanic_hp = g_cond:Slider("kez_satanic_hp", 15, 90, 48, "%d%%")
	ui.satanic_hp:Image("panorama/images/items/satanic_png.vtex_c")
	ui.satanic_hp:ToolTip("kez_satanic_hp_tip")
	ui.bloodstone_hp = g_cond:Slider("kez_bloodstone_hp", 15, 100, 75, "%d%%")
	ui.bloodstone_hp:Image("panorama/images/items/bloodstone_png.vtex_c")
	ui.bloodstone_hp:ToolTip("kez_bloodstone_hp_tip")
	ui.blade_mail_hp = g_cond:Slider("kez_blade_mail_hp", 20, 100, 85, "%d%%")
	ui.blade_mail_hp:Image("panorama/images/items/blade_mail_png.vtex_c")
	ui.blade_mail_hp:ToolTip("kez_blade_mail_hp_tip")
	ui.grenade_hp = g_cond:Slider("kez_grenade_hp", 100, 600, 250, "%d")
	ui.grenade_hp:Image("panorama/images/items/blood_grenade_png.vtex_c")
	ui.grenade_hp:ToolTip("kez_grenade_hp_tip")
	ui.blink_min_dist = g_cond:Slider("kez_blink_min_dist", 150, 650, 320, "%d")
	ui.blink_min_dist:Image("panorama/images/items/blink_png.vtex_c")
	ui.blink_min_dist:ToolTip("kez_blink_min_dist_tip")
	ui.blink_max_dist = g_cond:Slider("kez_blink_max_dist", 700, 1400, 1200, "%d")
	ui.blink_max_dist:Image("panorama/images/items/blink_png.vtex_c")
	ui.blink_max_dist:ToolTip("kez_blink_max_dist_tip")
	ui.blink_behind_e = g_cond:Switch("kez_blink_behind_e", true, "panorama/images/items/aghanims_shard_png.vtex_c")
	ui.blink_behind_e:ToolTip("kez_blink_behind_e_tip")
	ui.silver_edge_break = g_cond:Switch("kez_silver_edge_break", true, "panorama/images/items/silver_edge_png.vtex_c")
	ui.silver_edge_break:ToolTip("kez_silver_edge_break_tip")
	ui.mom_safe = g_cond:Switch("kez_mom_safe", true, "panorama/images/items/mask_of_madness_png.vtex_c")
	ui.mom_safe:ToolTip("kez_mom_safe_tip")

	ui.lbl_linken = g_items:Label("kez_lbl_linken", "")
	ui.lbl_linken:Image("panorama/images/items/sphere_png.vtex_c")
	ui.lbl_linken:ToolTip("kez_lbl_linken_tip")
	local g_lk = ui.lbl_linken:Gear("kez_gear_linken", "\u{f0c9}")
	ui.linken_enable = g_lk:Switch("kez_linken_enable", true, "panorama/images/items/sphere_png.vtex_c")
	ui.linken_enable:ToolTip("kez_linken_enable_tip")
	ui.linken_talon_pop = g_lk:Switch("kez_linken_talon_pop", false, K.ICONS.kez_talon_toss)
	ui.linken_talon_pop:ToolTip("kez_linken_talon_pop_tip")
	ui.reflect_safe = g_lk:Switch("kez_reflect_safe", true, "panorama/images/items/lotus_orb_png.vtex_c")
	ui.reflect_safe:ToolTip("kez_reflect_safe_tip")
	ui.linken_items = g_lk:MultiSelect("kez_linken_items", K.MS_DEFAULTS.linken_items, true)
	ui.linken_items:Image("panorama/images/items/sphere_png.vtex_c")
	ui.linken_items:DragAllowed(true)
	ui.linken_items:ToolTip("kez_linken_items_tip")

	local p_combat = tab:Create("Combo Settings")
	local g_sk = p_combat:Create("kez_group_skills", Enum.GroupSide.Left)
	local g_def = p_combat:Create("kez_group_defense", Enum.GroupSide.Right)

	ui.combo_abilities = g_sk:MultiSelect("kez_combo_abilities", K.MS_DEFAULTS.combo_abilities, true)
	ui.combo_abilities:ToolTip("kez_combo_abilities_tip")
	ui.manual_echo_cursor = g_sk:Switch("kez_manual_echo_cursor", true, K.ICONS.kez_echo_slash)
	ui.manual_echo_cursor:ToolTip("kez_manual_echo_cursor_tip")
	ui.aghs_cycle = g_sk:Switch("kez_aghs_cycle", true, "panorama/images/items/ultimate_scepter_png.vtex_c")
	ui.aghs_cycle:ToolTip("kez_aghs_cycle_tip")
	ui.spend = g_sk:Combo("kez_spend", { "kez_spend_fast", "kez_spend_auto", "kez_spend_low" }, 1)
	ui.spend:Image(K.ICONS.kez_switch_weapons)
	ui.spend:ToolTip("kez_spend_tip")
	local g_spend = ui.spend:Gear("kez_gear_spend", "\u{f0c9}")
	ui.force_burst = g_spend:MultiSelect("kez_force_burst", {}, true)
	ui.force_burst:ToolTip("kez_force_burst_tip")
	ui.force_burst:DragAllowed(false)
	ui.first_stance = g_sk:Combo("kez_first_stance", { "kez_fs_auto", "kez_fs_katana", "kez_fs_sai" }, 0)
	ui.first_stance:Image(K.ICONS.kez_switch_weapons)
	ui.first_stance:ToolTip("kez_first_stance_tip")
	ui.falcon_katana_swap = g_sk:Switch("kez_falcon_katana_swap", true, K.ICONS.kez_falcon_rush)
	ui.falcon_katana_swap:ToolTip("kez_falcon_katana_swap_tip")
	ui.katana_execute = g_sk:Switch("kez_katana_execute", true, K.ICONS.kez_kazurai_katana)
	ui.katana_execute:ToolTip("kez_katana_execute_tip")
	local g_kat = ui.katana_execute:Gear("kez_gear_katana", "\u{f0c9}")
	ui.katana_min_stacks = g_kat:Slider("kez_katana_min_stacks", 100, 1500, 350, "%d")
	ui.katana_min_stacks:Image(K.ICONS.kez_kazurai_katana)
	ui.katana_min_stacks:ToolTip("kez_katana_min_stacks_tip")
	ui.katana_shard_heal_hp = g_kat:Slider("kez_katana_shard_heal_hp", 15, 75, 40, "%d%%")
	ui.katana_shard_heal_hp:Image("panorama/images/items/aghanims_shard_png.vtex_c")
	ui.katana_shard_heal_hp:ToolTip("kez_katana_shard_heal_hp_tip")
	ui.raptor_mode = g_sk:Combo("kez_raptor_mode", { "kez_rm_smart", "kez_rm_always", "kez_rm_aoe_heal" }, 0)
	ui.raptor_mode:Image(K.ICONS.kez_raptor_dance)
	ui.raptor_mode:ToolTip("kez_raptor_mode_tip")
	local g_rap = ui.raptor_mode:Gear("kez_gear_raptor", "\u{f0c9}")
	ui.raptor_min_enemies = g_rap:Slider("kez_raptor_min_enemies", 1, 5, 2, "%d")
	ui.raptor_min_enemies:Image(K.ICONS.kez_raptor_dance)
	ui.raptor_min_enemies:ToolTip("kez_raptor_min_enemies_tip")
	ui.raptor_heal_hp = g_rap:Slider("kez_raptor_heal_hp", 15, 75, 45, "%d%%")
	ui.raptor_heal_hp:Image(K.ICONS.kez_raptor_dance)
	ui.raptor_heal_hp:ToolTip("kez_raptor_heal_hp_tip")
	ui.ravens_veil_mode = g_sk:Combo("kez_ravens_veil_mode", { "kez_vm_smart", "kez_vm_always", "kez_vm_save" }, 0)
	ui.ravens_veil_mode:Image(K.ICONS.kez_ravens_veil)
	ui.ravens_veil_mode:ToolTip("kez_ravens_veil_mode_tip")
	local g_veil = ui.ravens_veil_mode:Gear("kez_gear_veil", "\u{f0c9}")
	ui.ravens_veil_min_enemies = g_veil:Slider("kez_ravens_veil_min_enemies", 1, 5, 1, "%d")
	ui.ravens_veil_min_enemies:Image(K.ICONS.kez_ravens_veil)
	ui.ravens_veil_min_enemies:ToolTip("kez_ravens_veil_min_enemies_tip")
	ui.claw_save_for_chase = g_sk:Switch("kez_claw_save_for_chase", true, K.ICONS.kez_grappling_claw)
	ui.claw_save_for_chase:ToolTip("kez_claw_save_for_chase_tip")
	ui.escape_fallback = g_sk:Switch("kez_escape_fallback", true, "panorama/images/items/blink_png.vtex_c")
	ui.escape_fallback:ToolTip("kez_escape_fallback_tip")
	local g_esc = ui.escape_fallback:Gear("kez_gear_escape", "\u{f0c9}")
	ui.escape_boost = g_esc:Switch("kez_escape_boost", true, K.ICONS.kez_switch_weapons)
	ui.escape_boost:ToolTip("kez_escape_boost_tip")
	ui.escape_rush = g_esc:Switch("kez_escape_rush", true, K.ICONS.kez_falcon_rush)
	ui.escape_rush:ToolTip("kez_escape_rush_tip")

	ui.auto_dodge = g_def:Switch("kez_auto_dodge", true, K.ICONS.kez_echo_slash)
	ui.auto_dodge:ToolTip("kez_auto_dodge_tip")
	local g_ddg = ui.auto_dodge:Gear("kez_gear_dodge", "\u{f0c9}")
	ui.dodge_echo = g_ddg:Switch("kez_dodge_echo", true, K.ICONS.kez_echo_slash)
	ui.dodge_echo:ToolTip("kez_dodge_echo_tip")
	ui.dodge_use_claw_tree = g_ddg:Switch("kez_dodge_use_claw_tree", true, K.ICONS.kez_grappling_claw)
	ui.dodge_use_claw_tree:ToolTip("kez_dodge_use_claw_tree_tip")
	ui.dodge_use_veil = g_ddg:Switch("kez_dodge_use_veil", true, K.ICONS.kez_ravens_veil)
	ui.dodge_use_veil:ToolTip("kez_dodge_use_veil_tip")
	ui.dodge_use_raptor = g_ddg:Switch("kez_dodge_use_raptor", true, K.ICONS.kez_raptor_dance)
	ui.dodge_use_raptor:ToolTip("kez_dodge_use_raptor_tip")
	ui.dodge_special = g_ddg:Switch("kez_dodge_special", true, K.ICONS.kez_switch_weapons)
	ui.dodge_special:ToolTip("kez_dodge_special_tip")
	ui.dodge_return = g_ddg:Switch("kez_dodge_return", true, K.ICONS.kez_echo_slash)
	ui.dodge_return:ToolTip("kez_dodge_return_tip")
	ui.dodge_return_tree = g_ddg:Switch("kez_dodge_return_tree", true, K.ICONS.kez_grappling_claw)
	ui.dodge_return_tree:ToolTip("kez_dodge_return_tree_tip")
	ui.dodge_tornado = g_ddg:Switch("kez_dodge_tornado", true, K.ICONS.kez_echo_slash)
	ui.dodge_tornado:ToolTip("kez_dodge_tornado_tip")
	ui.dodge_tornado_claw = g_ddg:Switch("kez_dodge_tornado_claw", false, K.ICONS.kez_grappling_claw)
	ui.dodge_tornado_claw:ToolTip("kez_dodge_tornado_claw_tip")
	ui.dodge_use_items = g_ddg:Switch("kez_dodge_use_items", true, "panorama/images/items/manta_png.vtex_c")
	ui.dodge_use_items:ToolTip("kez_dodge_use_items_tip")

	ui.auto_save = g_def:Switch("kez_auto_save", true, K.ICONS.kez_raptor_dance)
	ui.auto_save:ToolTip("kez_auto_save_tip")
	local g_sav = ui.auto_save:Gear("kez_gear_save", "\u{f0c9}")
	ui.save_hp_pct = g_sav:Slider("kez_save_hp_pct", 10, 55, 28, "%d%%")
	ui.save_hp_pct:Image("panorama/images/items/heart_png.vtex_c")
	ui.save_hp_pct:ToolTip("kez_save_hp_pct_tip")
	ui.save_use_raptor = g_sav:Switch("kez_save_use_raptor", true, K.ICONS.kez_raptor_dance)
	ui.save_use_raptor:ToolTip("kez_save_use_raptor_tip")
	ui.save_use_veil = g_sav:Switch("kez_save_use_veil", true, K.ICONS.kez_ravens_veil)
	ui.save_use_veil:ToolTip("kez_save_use_veil_tip")
	ui.save_use_items = g_sav:Switch("kez_save_use_items", true, "panorama/images/items/satanic_png.vtex_c")
	ui.save_use_items:ToolTip("kez_save_use_items_tip")

	ui.invis_guard = g_def:Switch("kez_invis_guard", true, K.ICONS.kez_ravens_veil)
	ui.invis_guard:ToolTip("kez_invis_guard_tip")

	ui.auto_parry = g_def:Switch("kez_auto_parry", true, K.ICONS.kez_shodo_sai)
	ui.auto_parry:ToolTip("kez_auto_parry_tip")
	local g_par = ui.auto_parry:Gear("kez_gear_parry", "\u{f0c9}")
	ui.parry_melee = g_par:Switch("kez_parry_melee", true, "panorama/images/items/quelling_blade_png.vtex_c")
	ui.parry_melee:ToolTip("kez_parry_melee_tip")
	ui.parry_ranged = g_par:Switch("kez_parry_ranged", true, "panorama/images/items/dragon_lance_png.vtex_c")
	ui.parry_ranged:ToolTip("kez_parry_ranged_tip")
	ui.parry_mode = g_par:Combo("kez_parry_mode", { "kez_pm_danger", "kez_pm_heavy", "kez_pm_all" }, 0)
	ui.parry_mode:Image(K.ICONS.kez_shodo_sai)
	ui.parry_mode:ToolTip("kez_parry_mode_tip")
	ui.parry_cancel = g_par:Switch("kez_parry_cancel", true, K.ICONS.kez_shodo_sai_parry_cancel)
	ui.parry_cancel:ToolTip("kez_parry_cancel_tip")
	ui.parry_swap_mode = g_par:Combo("kez_parry_swap_mode", { "kez_ps_auto", "kez_ps_aghs", "kez_ps_sai" }, 0)
	ui.parry_swap_mode:Image(K.ICONS.kez_switch_weapons)
	ui.parry_swap_mode:ToolTip("kez_parry_swap_mode_tip")
	ui.parry_min_dmg_pct = g_par:Slider("kez_parry_min_dmg_pct", 6, 35, 18, "%d%%")
	ui.parry_min_dmg_pct:Image(K.ICONS.kez_shodo_sai)
	ui.parry_min_dmg_pct:ToolTip("kez_parry_min_dmg_pct_tip")

	ui.bm_safe = g_def:Switch("kez_bm_safe", true, "panorama/images/items/blade_mail_png.vtex_c")
	ui.bm_safe:ToolTip("kez_bm_safe_tip")
	ui.rupture_safe = g_def:Switch("kez_rupture_safe", true, "panorama/images/spellicons/bloodseeker_rupture_png.vtex_c")
	ui.rupture_safe:ToolTip("kez_rupture_safe_tip")
	ui.eul_timing = g_def:Switch("kez_eul_timing", true, "panorama/images/items/cyclone_png.vtex_c")
	ui.eul_timing:ToolTip("kez_eul_timing_tip")

	local p_cfg = tab:Create("Configs")
	local g_cfg = p_cfg:Create("kez_group_cfg", Enum.GroupSide.Left)
	local g_shr = p_cfg:Create("kez_group_share", Enum.GroupSide.Right)
	local g_bld = p_cfg:Create("kez_group_builder", Enum.GroupSide.Right)

	ui.cfg_preset = g_cfg:Combo("kez_cfg_preset", { "kez_cfg_std" }, 0)
	ui.cfg_preset:Icon("\u{f07c}")
	ui.cfg_preset:ToolTip("kez_cfg_preset_tip")
	ui.cfg_load = g_cfg:Button("kez_cfg_load", function() end)
	ui.cfg_load:Icon("\u{f07c}")
	ui.cfg_name = g_cfg:Input("kez_cfg_name", "", "\u{f040}")
	ui.cfg_name:ToolTip("kez_cfg_name_tip")
	ui.cfg_save = g_cfg:Button("kez_cfg_save", function() end)
	ui.cfg_save:Icon("\u{f0c7}")
	ui.cfg_rename = g_cfg:Button("kez_cfg_rename", function() end)
	ui.cfg_rename:Icon("\u{f304}")
	ui.cfg_delete = g_cfg:Button("kez_cfg_delete", function() end)
	ui.cfg_delete:Icon("\u{f2ed}")
	ui.cfg_reset_std = g_cfg:Button("kez_cfg_reset_std", function() end)
	ui.cfg_reset_std:Icon("\u{f021}")

	ui.share_code = g_shr:Input("kez_share_code", "", "\u{f121}")
	ui.share_code:ToolTip("kez_share_code_tip")
	ui.share_export = g_shr:Button("kez_share_export", function() end)
	ui.share_export:Icon("\u{f56e}")
	ui.share_export:ToolTip("kez_share_export_tip")
	ui.share_import = g_shr:Button("kez_share_import", function() end)
	ui.share_import:Icon("\u{f56f}")
	ui.share_import:ToolTip("kez_share_import_tip")
	ui.builder_status = g_shr:Label("kez_builder_status_idle", "\u{f05a}")

	ui.builder_toggle = g_bld:Button("kez_builder_toggle", function() end)
	ui.builder_toggle:Icon("\u{f0cb}")
	ui.builder_toggle:ToolTip("kez_builder_toggle_tip")
	ui.builder_scale = g_bld:Slider("kez_builder_scale", 75, 135, 100, "%d%%")
	ui.builder_scale:Icon("\u{f065}")
	ui.builder_scale:ToolTip("kez_builder_scale_tip")
	ui.builder_preset = g_bld:Combo("kez_builder_preset", { "kez_bp_aghs", "kez_bp_silence", "kez_bp_bleed", "kez_bp_double_ult", "kez_bp_qw", "kez_bp_wq" }, 0)
	ui.builder_preset:Icon("\u{f02d}")
	ui.builder_preset:ToolTip("kez_builder_preset_tip")
	ui.builder_apply_preset = g_bld:Button("kez_builder_apply_preset", function() end)
	ui.builder_apply_preset:Icon("\u{f019}")
	ui.builder_apply_preset:ToolTip("kez_builder_apply_preset_tip")
	ui.builder_undo = g_bld:Button("kez_builder_undo", function() end)
	ui.builder_undo:Icon("\u{f0e2}")
	ui.builder_undo:ToolTip("kez_builder_undo_tip")
	ui.builder_undo:Disabled(true)

	local p_vis = tab:Create("Panel Settings")
	local g_vis = p_vis:Create("kez_group_visuals", Enum.GroupSide.Left)
	local g_inv = p_vis:Create("kez_group_inv", Enum.GroupSide.Right)
	local g_upd = p_vis:Create("kez_group_update", Enum.GroupSide.Right)

	ui.draw_enable = g_vis:Switch("kez_draw_enable", true, "\u{f06e}")
	ui.draw_enable:ToolTip("kez_draw_enable_tip")
	ui.hide_under_menu = g_vis:Switch("kez_hide_under_menu", true, "\u{f070}")
	ui.hide_under_menu:ToolTip("kez_hide_under_menu_tip")
	ui.hud_style = g_vis:Combo("kez_hud_style", { "kez_hs_min", "kez_hs_cls", "kez_hs_glow", "kez_hs_arc" }, 1)
	ui.hud_style:Icon("\u{f53f}")
	ui.hud_style:ToolTip("kez_hud_style_tip")
	ui.hud_drag_mode = g_vis:Combo("kez_hud_drag_mode", { "kez_hd_lock", "kez_hd_ctrl", "kez_hd_free" }, 1)
	ui.hud_drag_mode:Icon("\u{f0b2}")
	ui.hud_drag_mode:ToolTip("kez_hud_drag_mode_tip")
	ui.quick_panel = g_vis:Switch("kez_quick_panel", true, "\u{f0c9}")
	ui.quick_panel:ToolTip("kez_quick_panel_tip")
	ui.draw_hud_panel = g_vis:Switch("kez_draw_hud_panel", false, "\u{f2d0}")
	ui.draw_hud_panel:ToolTip("kez_draw_hud_panel_tip")
	local g_alt = ui.draw_hud_panel:Gear("kez_gear_alt_cd", "\u{f0c9}")
	ui.alt_cd_q = g_alt:Switch("kez_alt_cd_q", true)
	ui.alt_cd_w = g_alt:Switch("kez_alt_cd_w", true)
	ui.alt_cd_e = g_alt:Switch("kez_alt_cd_e", true)
	ui.alt_cd_r = g_alt:Switch("kez_alt_cd_r", true)
	ui.alt_cd_aghs = g_alt:Switch("kez_alt_cd_aghs", true, "\u{f017}")
	ui.alt_cd_aghs:ToolTip("kez_alt_cd_aghs_tip")
	ui.alt_cd_mode = g_vis:Combo("kez_alt_cd_mode", { "kez_ac_cd", "kez_ac_all" }, 0)
	ui.alt_cd_mode:Icon("\u{f017}")
	ui.alt_cd_mode:ToolTip("kez_alt_cd_mode_tip")
	ui.target_ind_style = g_vis:Combo("kez_target_ind_style", { "kez_tis_chevron", "kez_tis_ring", "kez_tis_off" }, 0)
	ui.target_ind_style:Icon("\u{f05b}")
	ui.target_ind_style:ToolTip("kez_target_ind_style_tip")
	ui.draw_tree_preview = g_vis:Switch("kez_draw_tree_preview", true, "\u{f1bb}")
	ui.draw_tree_preview:ToolTip("kez_draw_tree_preview_tip")

	ui.inv_badges = g_inv:Switch("kez_inv_badges", true, "\u{f02b}")
	ui.inv_badges:ToolTip("kez_inv_badges_tip")
	ui.inv_badge_ctrl = g_inv:Switch("kez_inv_badge_ctrl", false, "\u{f023}")
	ui.inv_badge_ctrl:ToolTip("kez_inv_badge_ctrl_tip")

	ui.upd_mode = g_upd:Combo("kez_upd_mode", { "kez_upd_m_ask", "kez_upd_m_auto", "kez_upd_m_off" }, 0)
	ui.upd_mode:Icon("\u{f021}")
	ui.upd_mode:ToolTip("kez_upd_mode_tip")
	ui.upd_status = g_upd:Label("kez_upd_status_lbl", "\u{f05a}")
	ui.upd_check = g_upd:Button("kez_upd_check", function() end)
	ui.upd_check:Icon("\u{f019}")
	ui.upd_check:ToolTip("kez_upd_check_tip")
	ui.upd_changelog = g_upd:Button("kez_upd_changelog", function() end)
	ui.upd_changelog:Icon("\u{f15c}")
	ui.upd_changelog:ToolTip("kez_upd_changelog_tip")
	ui.upd_reload = g_upd:Button("kez_upd_reload", function() end)
	ui.upd_reload:Icon("\u{f2f1}")
	ui.upd_reload:ToolTip("kez_upd_reload_tip")
	ui.upd_reload:Visible(false)
end

local cfg = {}

local state = {
	upd = {
		st = "idle",
		latest = nil,
		err = nil,
		start_clock = os.clock(),
		busy_since = 0,
		next_tick = 0,
		last_tick = 0,
		first = true,
		reload_at = nil,
		pending_reload = false,
		force_reload = false,
		notified = nil,
		auto_shown = nil,
		last_lang = nil,
		last_mode = nil,
		checked_latest = false,
		dup_warn = nil,
		dup_reload_at = nil,
		layout_cache = nil,
		card_open = false,
		card_mode = "whatsnew",
		card_opened_at = 0,
		card_rect = nil,
		btns = {},
		mouse_down = false,
		remote_notes = nil,
		post_checked = false,
		scroll = 0,
		max_scroll = 0,
		req_id = 0,
		card_gen = 0,
		press = nil,
		sb_rect = nil,
		sb_drag = nil,
		_dl_hb_at = 0,
		_stack_db_at = 0,
		_stack_db_h = 0,
		_stack_op_ep = 0,
		_stack_written = false,
	},
	is_hero_active = false,
	binds_hero_sig = nil,
	last_sim_tick = nil,
	last_sim_now = nil,
	last_game_time = nil,
	last_user_input_at = -999,
	manual_pause_until = 0,
	invis_guard_until = 0,
	invis_guard_repress = false,
	was_in_combo = false,
	was_in_escape = false,
	active_mode = nil,
	target = nil,
	target_lost_at = nil,
	target_locked_once = false,
	stance = "unknown",
	stance_last = "katana",
	expected_stance = nil,
	last_swap_at = -999,
	cast_lock_until = 0,
	parry_started_at = -999,
	parry_procced_at = -999,
	parry_expected_at = 0,
	parry_src = nil,
	parry_external = false,
	parry_own = false,
	attack_swing_until = 0,
	attack_swing_started = false,
	attack_swing_point_at = 0,
	attack_ready_at = 0,
	pending_atk_until = 0,
	grenade_flight_until = 0,
	press_seq = 0,
	first_move_done = false,
	invis_guard_escape_repress = false,
	claw_flight_until = 0,
	claw_flight_pos = nil,
	claw_flight_started_at = 0,
	custom_step_idx = 1,
	custom_step_at = -999,
	custom_step_sent = false,
	custom_step_aid = nil,
	custom_step_ab = nil,
	custom_step_charges = nil,
	custom_step_atk_seen = false,
	custom_step_atk_done = false,
	ab = {},
	vel = {},
	incoming = {},
	dodge_projs = {},
	dodge_linear = {},
	dodge_handled = {},
	dodge_last_at = -999,
	dodge_move_until = 0,
	dodge_save_grace_until = 0,
	dodger_yield = nil,
	cast_phase_at = {},
	save_active_until = 0,
	save_last_kind = nil,
	parry_kind = nil,
	linken_pop_pending = {},
	escape_claw_until = 0,
	escape_claw_pos = nil,
	escape_claw_started_at = 0,
	fountain_scan_at = -999,
	tick_cache = { ab_at = -1, ab_me = nil, self_at = -1, self_serial = -1, self_me = nil, self_info = nil, danger_at = -1, danger_zones = nil },
	enemy_ab_cache = {},
	hook_watch = {},
	hook_particles = {},
	cfg_store = { loaded = false, std_snap = nil, presets = {} },
	orders = {
		internal = false,
		sent = {},
		sent_name = {},
		observed_cast = {},
		observed_cc = {},
		observed_hard_cc = {},
		observed_root = {},
		observed_silence = {},
		external = nil,
		passive = nil,
		next_order_at = 0,
		last_notarget_at = {},
		serial = 0,
	},
	trace_dup_count = 0,
	trace_skip_key = "",
	trace_skip_at = -999,
	trace_skip_dup = 0,
	fight_log = {},
	menu_warn_at = -999,
	lh_cache_at = -999,
	lh_refs = nil,
	dodger_cache_at = -999,
	builder_open = false,
	builder_slot = 1,
	builder_last_custom_slot = 1,
	builder_undo = nil,
	builder_press = nil,
	builder_pos = nil,
	builder_slots = nil,
	builder_drag = nil,
	builder_hits = {},
	builder_queue_rect = nil,
	builder_pal_rect = nil,
	fountain_pos = nil,
	enemy_fountain_pos = nil,
	hud = {
		kb_x = nil,
		kb_y = nil,
		kb_rect = { x = 0, y = 0, w = 0, h = 0 },
		kb_rect_active = false,
		kb_drag = nil,
		tree_prev = nil,
	},
	tips_lang = nil,
}

local R = {
	font_b = nil,
	font_n = nil,
	imgs = {},
	tsz_cache = {},
	tsz_count = 0,
	theme_cache = nil,
	theme_last_at = -999,
	theme_next_at = -999,
	blur_ref = nil,
	dodger_en_ref = nil,
	dodger_cb_on = false,
	panel_blur_strength = 0,
	panel_time = 0,
	panel_dt = 0.016,
	panel_clk = 0,
	lower_hud_panel = nil,
	inv_rects_at = -999,
	inv_rects_w = 0,
	inv_rects_h = 0,
	inv_panels = {},
	inv_slots = { 0, 1, 2, 3, 4, 5, "neutral" },
	inv_badge_cache = {},
	inv_badge_cache_at = -999,
	inv_badge_unit = nil,
	inv_lbl_cache = nil,
	inv_hits = {},
	vis_press = nil,
}

function H.sync_cfg()
	cfg.enable = ui.enable:Get() == true
	cfg.debug_trace = ui.debug_trace:Get() == true
	if not cfg.debug_trace then
		state.tick_cache.defense_profile, state.tick_cache.lift_at = nil, nil
		state.fight_log = nil
		state.trace_skip_key, state.trace_skip_dup = "", 0
	end
	cfg.manual_pause_ms = ui.manual_pause_ms:Get()
	cfg.target_mode = ui.target_mode:Get()
	cfg.cursor_radius = ui.cursor_radius:Get()
	cfg.combo_slot_active = ui.combo_slot_active:Get()
	cfg.orbwalk = ui.orbwalk:Get() == true

	cfg.items_enable = ui.items_enable:Get() == true
	cfg.neutrals_enable = ui.neutrals_enable:Get() == true
	cfg.bkb_distance = ui.bkb_distance:Get()
	cfg.satanic_hp = ui.satanic_hp:Get()
	cfg.bloodstone_hp = ui.bloodstone_hp:Get()
	cfg.blade_mail_hp = ui.blade_mail_hp:Get()
	cfg.grenade_hp = ui.grenade_hp:Get()
	cfg.blink_min_dist = ui.blink_min_dist:Get()
	cfg.blink_max_dist = ui.blink_max_dist:Get()
	cfg.blink_behind_e = ui.blink_behind_e:Get() == true
	cfg.mom_safe = ui.mom_safe:Get() == true

	cfg.team_pipe = ui.team_pipe:Get()
	cfg.team_crimson = ui.team_crimson:Get()
	cfg.team_greaves = ui.team_greaves:Get()
	cfg.team_bearing = ui.team_bearing:Get()
	cfg.team_shivas = ui.team_shivas:Get()
	cfg.distiller_ally = ui.distiller_ally:Get() == true
	cfg.distiller_ally_hp = ui.distiller_ally_hp:Get()

	cfg.linken_enable = ui.linken_enable:Get() == true
	cfg.linken_talon_pop = ui.linken_talon_pop:Get() == true
	cfg.reflect_safe = ui.reflect_safe:Get() == true

	cfg.aghs_cycle = ui.aghs_cycle:Get() == true
	cfg.manual_echo_cursor = ui.manual_echo_cursor:Get() == true
	if not cfg.enable or not cfg.manual_echo_cursor then state.tick_cache.manual_echo = nil end
	cfg.first_stance = ui.first_stance:Get()
	cfg.spend = ui.spend:Get()
	cfg.falcon_katana_swap = ui.falcon_katana_swap:Get() == true
	cfg.katana_execute = ui.katana_execute:Get() == true
	cfg.katana_min_stacks = ui.katana_min_stacks:Get()
	cfg.katana_shard_heal_hp = ui.katana_shard_heal_hp:Get()
	cfg.raptor_mode = ui.raptor_mode:Get()
	cfg.raptor_min_enemies = ui.raptor_min_enemies:Get()
	cfg.raptor_heal_hp = ui.raptor_heal_hp:Get()
	cfg.ravens_veil_mode = ui.ravens_veil_mode:Get()
	cfg.ravens_veil_min_enemies = ui.ravens_veil_min_enemies:Get()
	cfg.claw_save_for_chase = ui.claw_save_for_chase:Get() == true

	cfg.auto_dodge = ui.auto_dodge:Get() == true
	cfg.dodge_use_raptor = ui.dodge_use_raptor:Get() == true
	cfg.dodge_use_veil = ui.dodge_use_veil:Get() == true
	cfg.dodge_special = ui.dodge_special:Get() == true
	cfg.dodge_return = ui.dodge_return:Get() == true
	cfg.dodge_return_tree = ui.dodge_return_tree:Get() == true
	cfg.dodge_tornado = ui.dodge_tornado:Get() == true
	cfg.dodge_tornado_claw = ui.dodge_tornado_claw:Get() == true
	cfg.dodge_echo = ui.dodge_echo:Get() == true
	cfg.dodge_use_claw_tree = ui.dodge_use_claw_tree:Get() == true
	cfg.dodge_use_items = ui.dodge_use_items:Get() == true

	cfg.auto_parry = ui.auto_parry:Get() == true
	cfg.parry_mode = ui.parry_mode:Get()
	cfg.parry_cancel = ui.parry_cancel:Get() == true
	cfg.parry_swap_mode = ui.parry_swap_mode:Get()
	cfg.parry_min_dmg_pct = ui.parry_min_dmg_pct:Get()
	cfg.parry_melee = ui.parry_melee:Get() == true
	cfg.parry_ranged = ui.parry_ranged:Get() == true

	cfg.auto_save = ui.auto_save:Get() == true
	cfg.save_hp_pct = ui.save_hp_pct:Get()
	cfg.save_use_raptor = ui.save_use_raptor:Get() == true
	cfg.save_use_veil = ui.save_use_veil:Get() == true
	cfg.save_use_items = ui.save_use_items:Get() == true

	cfg.bkb_smart = ui.bkb_smart:Get() == true
	cfg.bm_safe = ui.bm_safe:Get() == true
	cfg.rupture_safe = ui.rupture_safe:Get() == true
	cfg.eul_timing = ui.eul_timing:Get() == true
	cfg.invis_guard = ui.invis_guard:Get() == true
	cfg.silver_edge_break = ui.silver_edge_break:Get() == true
	cfg.escape_fallback = ui.escape_fallback:Get() == true
	cfg.escape_boost = ui.escape_boost:Get() == true
	cfg.escape_rush = ui.escape_rush:Get() == true

	cfg.builder_scale = ui.builder_scale:Get()

	cfg.draw_enable = ui.draw_enable:Get() == true
	cfg.hide_under_menu = ui.hide_under_menu:Get() == true
	cfg.hud_style = ui.hud_style:Get()
	cfg.hud_drag_mode = ui.hud_drag_mode:Get()
	cfg.quick_panel = ui.quick_panel:Get() == true
	if not cfg.quick_panel and R.quick then
		R.quick.visible = false
		if R.gesture and R.gesture.owner == "quick" then H.cancel_ui_gesture() end
	end
	cfg.draw_hud_panel = ui.draw_hud_panel:Get() == true
	local filter = (ui.alt_cd_q:Get() and 1 or 0) + (ui.alt_cd_w:Get() and 2 or 0)
		+ (ui.alt_cd_e:Get() and 4 or 0) + (ui.alt_cd_r:Get() and 8 or 0) + (ui.alt_cd_aghs:Get() and 16 or 0)
	if not cfg.enable or not cfg.draw_enable or not cfg.draw_hud_panel or cfg.alt_cd_filter ~= filter then
		R.alt_at = nil
		state.hud.kb_rect_active = false
	end
	cfg.alt_cd_filter = filter
	cfg.alt_cd_mode = ui.alt_cd_mode:Get()
	cfg.target_ind_style = ui.target_ind_style:Get()
	cfg.draw_tree_preview = ui.draw_tree_preview:Get() == true
	cfg.inv_badges = ui.inv_badges:Get() == true
	cfg.inv_badge_ctrl = ui.inv_badge_ctrl:Get() == true
	cfg.defense_profile = cfg.debug_trace and string.format("dodge=%d lineQ=%d treeW=%d glimpse=%d tornado=%d katR=%d saiR=%d items=%d parry=%d save=%d special=%d glimpseW=%d tornadoW=%d",
		cfg.auto_dodge and 1 or 0, cfg.dodge_echo and 1 or 0, cfg.dodge_use_claw_tree and 1 or 0, cfg.dodge_return and 1 or 0,
		cfg.dodge_tornado and 1 or 0, cfg.dodge_use_raptor and 1 or 0, cfg.dodge_use_veil and 1 or 0,
		cfg.dodge_use_items and cfg.items_enable and 1 or 0, cfg.auto_parry and 1 or 0, cfg.auto_save and 1 or 0,
		cfg.dodge_special and 1 or 0, cfg.dodge_return_tree and 1 or 0, cfg.dodge_tornado_claw and 1 or 0) or nil
end

function H.builder_destination()
	local slot = state.builder_open and state.builder_slot or cfg.combo_slot_active
	if slot and slot >= 1 and slot <= 4 then return slot end
	return state.builder_last_custom_slot or 1
end

function H.builder_sync_menu()
	local active = cfg.combo_slot_active or 0
	if not state.builder_open and active >= 1 and active <= 4 then
		state.builder_slot = active
		state.builder_last_custom_slot = active
	end
	local slot = H.builder_destination()
	local text = string.format(L("kez_builder_apply_to"), slot)
	ui.builder_apply_preset:ForceLocalization(text)
	ui.builder_apply_preset:Name(text)
	local undo = state.builder_undo
	local restore = undo and string.format(L("kez_builder_undo_slot"), undo.slot) or L("kez_builder_undo")
	ui.builder_undo:ForceLocalization(restore)
	ui.builder_undo:Name(restore)
	ui.builder_undo:Disabled(not undo)
end

function H.refresh_bind_names()
	ui.combo_key:Properties(L("kez_bind_combo_name"))
	ui.escape_key:Properties(L("kez_bind_escape_name"))
	ui.stack_key:Properties(L("kez_bind_stack_name"))
	H.builder_sync_menu()
	if state.cfg_store.loaded then H.cfg_refresh_dropdown(nil, true) end
end

function H.refresh_disabled()
	if state.cfg_store and state.cfg_store.applying then return end
	H.sync_cfg()
	H.builder_sync_menu()
	local on = cfg.enable
	local items_on = on and cfg.items_enable
	local neut_on = items_on and cfg.neutrals_enable
	local link_on = items_on and cfg.linken_enable
	local draw_on = on and cfg.draw_enable
	local dodge_on = on and cfg.auto_dodge
	local parry_on = on and cfg.auto_parry
	local save_on = on and cfg.auto_save

	ui.debug_trace:Disabled(not on)
	ui.play_preset:Disabled(not on)
	ui.apply_preset:Disabled(not on)
	ui.manual_pause_ms:Disabled(not on)
	ui.target_mode:Disabled(not on)
	ui.cursor_radius:Disabled(not on)
	ui.combo_slot_active:Disabled(not on)
	ui.orbwalk:Disabled(not on)

	ui.lbl_items_usage:Disabled(not on)
	ui.lbl_team_items:Disabled(not on)
	ui.lbl_items_cond:Disabled(not on)
	ui.lbl_linken:Disabled(not on)

	ui.items_enable:Disabled(not on)
	ui.neutrals_enable:Disabled(not items_on)
	ui.combo_items:Disabled(not items_on)
	ui.neutral_items:Disabled(not neut_on)

	ui.bkb_smart:Disabled(not items_on)
	ui.bkb_distance:Disabled(not items_on)
	ui.satanic_hp:Disabled(not items_on)
	ui.bloodstone_hp:Disabled(not items_on)
	ui.blade_mail_hp:Disabled(not items_on)
	ui.grenade_hp:Disabled(not items_on)
	ui.blink_min_dist:Disabled(not items_on)
	ui.blink_max_dist:Disabled(not items_on)
	ui.blink_behind_e:Disabled(not items_on)
	ui.silver_edge_break:Disabled(not items_on)
	ui.mom_safe:Disabled(not items_on)

	ui.team_pipe:Disabled(not items_on)
	ui.team_crimson:Disabled(not items_on)
	ui.team_greaves:Disabled(not items_on)
	ui.team_bearing:Disabled(not items_on)
	ui.team_shivas:Disabled(not items_on)
	ui.distiller_ally:Disabled(not on)
	ui.distiller_ally_hp:Disabled(not (on and cfg.distiller_ally))

	ui.linken_enable:Disabled(not on)
	ui.linken_talon_pop:Disabled(not on)
	ui.reflect_safe:Disabled(not on)
	ui.linken_items:Disabled(not link_on)

	ui.combo_abilities:Disabled(not on)
	ui.manual_echo_cursor:Disabled(not on)
	ui.aghs_cycle:Disabled(not on)
	ui.first_stance:Disabled(not on)
	ui.spend:Disabled(not on)
	ui.force_burst:Disabled(not on or cfg.spend == 0)
	ui.falcon_katana_swap:Disabled(not on)
	ui.katana_execute:Disabled(not on)
	ui.katana_min_stacks:Disabled(not on)
	ui.katana_shard_heal_hp:Disabled(not on)
	ui.raptor_mode:Disabled(not on)
	ui.raptor_min_enemies:Disabled(not on)
	ui.raptor_heal_hp:Disabled(not on)
	ui.ravens_veil_mode:Disabled(not on)
	ui.ravens_veil_min_enemies:Disabled(not on)
	ui.claw_save_for_chase:Disabled(not on)
	ui.escape_fallback:Disabled(not on)
	ui.escape_boost:Disabled(not on or not cfg.escape_fallback)
	ui.escape_rush:Disabled(not on or not cfg.escape_fallback)

	ui.auto_dodge:Disabled(not on)
	ui.dodge_use_raptor:Disabled(not dodge_on)
	ui.dodge_use_veil:Disabled(not dodge_on)
	ui.dodge_special:Disabled(not dodge_on)
	ui.dodge_return:Disabled(not dodge_on)
	ui.dodge_return_tree:Disabled(not dodge_on or not cfg.dodge_return)
	ui.dodge_tornado:Disabled(not dodge_on or not cfg.dodge_echo)
	ui.dodge_tornado_claw:Disabled(not dodge_on)
	ui.dodge_echo:Disabled(not dodge_on)
	ui.dodge_use_claw_tree:Disabled(not dodge_on)
	ui.dodge_use_items:Disabled(not dodge_on)

	ui.auto_parry:Disabled(not on)
	ui.parry_mode:Disabled(not parry_on)
	ui.parry_cancel:Disabled(not parry_on)
	ui.parry_swap_mode:Disabled(not parry_on)
	ui.parry_min_dmg_pct:Disabled(not parry_on)
	ui.parry_melee:Disabled(not parry_on)
	ui.parry_ranged:Disabled(not parry_on)

	ui.auto_save:Disabled(not on)
	ui.save_hp_pct:Disabled(not save_on)
	ui.save_use_raptor:Disabled(not save_on)
	ui.save_use_veil:Disabled(not save_on)
	ui.save_use_items:Disabled(not save_on)

	ui.bm_safe:Disabled(not on)
	ui.rupture_safe:Disabled(not on)
	ui.eul_timing:Disabled(not on)
	ui.invis_guard:Disabled(not on)

	ui.draw_enable:Disabled(not on)
	ui.hide_under_menu:Disabled(not draw_on)
	ui.hud_style:Disabled(not draw_on)
	ui.hud_drag_mode:Disabled(not draw_on)
	ui.quick_panel:Disabled(not draw_on)
	ui.draw_hud_panel:Disabled(not draw_on)
	local panel_on = draw_on and cfg.draw_hud_panel
	ui.alt_cd_q:Disabled(not panel_on)
	ui.alt_cd_w:Disabled(not panel_on)
	ui.alt_cd_e:Disabled(not panel_on)
	ui.alt_cd_r:Disabled(not panel_on)
	ui.alt_cd_aghs:Disabled(not panel_on)
	ui.alt_cd_mode:Disabled(not panel_on)
	ui.target_ind_style:Disabled(not draw_on)
	ui.draw_tree_preview:Disabled(not draw_on)
	ui.inv_badges:Disabled(not draw_on)
	ui.inv_badge_ctrl:Disabled(not (draw_on and cfg.inv_badges))

	state.binds_hero_sig = nil
end

function H.apply_play_preset()
	local idx = ui.play_preset:Get()
	if idx == 0 then
		ui.bkb_distance:Set(600)
		ui.satanic_hp:Set(48)
		ui.blade_mail_hp:Set(85)
		ui.raptor_mode:Set(0)
		ui.raptor_min_enemies:Set(2)
		ui.raptor_heal_hp:Set(45)
		ui.ravens_veil_mode:Set(0)
		ui.ravens_veil_min_enemies:Set(1)
		ui.claw_save_for_chase:Set(true)
		ui.parry_min_dmg_pct:Set(18)
		ui.save_hp_pct:Set(28)
		ui.katana_min_stacks:Set(350)
		for _, option in ipairs({ "auto_dodge", "auto_parry", "auto_save", "dodge_echo", "dodge_use_claw_tree",
			"dodge_use_veil", "dodge_use_raptor", "dodge_special", "dodge_return", "dodge_return_tree", "dodge_tornado",
			"dodge_use_items", "save_use_raptor", "save_use_veil", "save_use_items",
			"parry_melee", "parry_ranged", "parry_cancel", "escape_fallback", "escape_boost", "escape_rush" }) do
			ui[option]:Set(true)
		end
	elseif idx == 1 then
		ui.bkb_distance:Set(520)
		ui.satanic_hp:Set(42)
		ui.blade_mail_hp:Set(70)
		ui.raptor_mode:Set(0)
		ui.raptor_min_enemies:Set(2)
		ui.raptor_heal_hp:Set(40)
		ui.ravens_veil_mode:Set(0)
		ui.ravens_veil_min_enemies:Set(2)
		ui.claw_save_for_chase:Set(true)
		ui.parry_min_dmg_pct:Set(15)
		ui.save_hp_pct:Set(32)
		ui.katana_min_stacks:Set(420)
	else
		ui.bkb_distance:Set(680)
		ui.satanic_hp:Set(58)
		ui.blade_mail_hp:Set(95)
		ui.raptor_mode:Set(2)
		ui.raptor_min_enemies:Set(3)
		ui.raptor_heal_hp:Set(55)
		ui.ravens_veil_mode:Set(2)
		ui.ravens_veil_min_enemies:Set(2)
		ui.claw_save_for_chase:Set(true)
		ui.parry_min_dmg_pct:Set(12)
		ui.save_hp_pct:Set(38)
		ui.katana_min_stacks:Set(500)
	end
	H.refresh_disabled()
end

do
	H.refresh_bind_names()
	local lang_widget = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
	if lang_widget and type(lang_widget.SetCallback) == "function" then
		lang_widget:SetCallback(function()
			state.spend_hint = nil
			H.refresh_bind_names()
		end)
	end
	local sync_widgets = {
		ui.enable, ui.debug_trace, ui.manual_pause_ms, ui.target_mode, ui.cursor_radius,
		ui.combo_slot_active, ui.orbwalk, ui.items_enable, ui.neutrals_enable,
		ui.bkb_smart, ui.bkb_distance, ui.satanic_hp, ui.bloodstone_hp, ui.blade_mail_hp, ui.grenade_hp,
		ui.blink_min_dist, ui.blink_max_dist, ui.blink_behind_e, ui.silver_edge_break, ui.mom_safe, ui.team_pipe, ui.team_crimson,
		ui.team_greaves, ui.team_bearing, ui.team_shivas, ui.distiller_ally, ui.distiller_ally_hp,
		ui.linken_enable, ui.linken_talon_pop, ui.reflect_safe, ui.manual_echo_cursor, ui.aghs_cycle, ui.first_stance, ui.spend, ui.falcon_katana_swap,
		ui.katana_execute, ui.katana_min_stacks, ui.katana_shard_heal_hp, ui.raptor_mode,
		ui.raptor_min_enemies, ui.raptor_heal_hp, ui.ravens_veil_mode, ui.ravens_veil_min_enemies,
		ui.claw_save_for_chase, ui.escape_fallback, ui.escape_boost, ui.escape_rush, ui.auto_dodge, ui.dodge_special, ui.dodge_return, ui.dodge_return_tree, ui.dodge_tornado, ui.dodge_tornado_claw, ui.dodge_use_raptor, ui.dodge_use_veil,
		ui.dodge_echo, ui.dodge_use_claw_tree, ui.dodge_use_items, ui.auto_parry, ui.parry_mode, ui.parry_cancel,
		ui.parry_swap_mode, ui.parry_min_dmg_pct, ui.parry_melee, ui.parry_ranged, ui.auto_save, ui.save_hp_pct,
		ui.save_use_raptor, ui.save_use_veil, ui.save_use_items, ui.bm_safe,
		ui.rupture_safe, ui.eul_timing, ui.invis_guard,
		ui.builder_scale, ui.draw_enable, ui.hide_under_menu, ui.hud_style, ui.hud_drag_mode,
		ui.quick_panel, ui.draw_hud_panel, ui.alt_cd_mode, ui.target_ind_style,
		ui.alt_cd_q, ui.alt_cd_w, ui.alt_cd_e, ui.alt_cd_r, ui.alt_cd_aghs,
		ui.draw_tree_preview, ui.inv_badges, ui.inv_badge_ctrl,
	}
	for i = 1, #sync_widgets do
		local w = sync_widgets[i]
		if w and type(w.SetCallback) == "function" then
			w:SetCallback(H.refresh_disabled)
		end
	end
	ui.apply_preset:SetCallback(H.apply_play_preset)
	H.refresh_disabled()
end

function H.clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

function H.dist2d_xy(ax, ay, bx, by)
	local dx = ax - bx
	local dy = ay - by
	return math.sqrt(dx * dx + dy * dy)
end

function H.unit_xy(u)
	if not u or not Entity.IsEntity(u) then
		return nil, nil, nil
	end
	if type(Entity.GetAbsOriginXYZ) == "function" then
		local x, y, z = Entity.GetAbsOriginXYZ(u)
		if x and y then
			return x, y, z or 0
		end
	end
	local p = Entity.GetAbsOrigin(u)
	if not p then
		return nil, nil, nil
	end
	return p.x, p.y, p.z or 0
end

function H.get_ping()
	if NetChannel and type(NetChannel.GetAvgLatency) == "function" then
		local out_lat = NetChannel.GetAvgLatency(Enum.Flow.FLOW_OUTGOING) or 0
		local in_lat = NetChannel.GetAvgLatency(Enum.Flow.FLOW_INCOMING) or 0
		local sum = out_lat + in_lat
		if sum >= 0 and sum < 1.0 then
			return sum
		end
	end
	return 0.04
end

function H.get_global(name)
	if type(_G) == "table" and _G[name] ~= nil then return _G[name] end
	if name == "DODGER_SLEEPS" then return DODGER_SLEEPS end
	if name == "CallbacksManager" then return CallbacksManager end
	if name == "HudOverlayManager" then return HudOverlayManager end
	if name == "JungleCampsManager" then return JungleCampsManager end
	return nil
end

function H.no_vision(u)
	return Entity.IsDormant(u) or (type(NPC.IsVisible) == "function" and not NPC.IsVisible(u))
end

function H.is_valid_enemy_hero(u, my_team, allow_fog)
	if not u or not Entity.IsEntity(u) or not Entity.IsHero(u) then
		return false
	end
	if Entity.GetTeamNum(u) == my_team then
		return false
	end
	if not Entity.IsAlive(u) then
		return false
	end
	if (not allow_fog) and H.no_vision(u) then
		return false
	end
	if NPC.IsIllusion(u) then
		return false
	end
	return true
end

function H.is_ab_in_phase(ab)
	if not ab or not Entity.IsAbility(ab) then
		return false
	end
	return Ability.IsInAbilityPhase(ab) == true
end

function H.ab_ready(ab, mana, now, ignore_hidden)
	if not ab or not Entity.IsAbility(ab) then
		return false
	end
	if (Ability.GetLevel(ab) or 0) <= 0 then
		return false
	end
	if (not ignore_hidden) and Ability.IsHidden(ab) == true then
		return false
	end
	if not Ability.IsCastable(ab, mana or 0) then
		return false
	end
	if Ability.CanBeExecuted(ab) ~= -1 then
		return false
	end
	local sent = state.orders.sent[ab]
	if sent and now and now < sent then
		return false
	end
	local obs = state.orders.observed_cast[ab]
	if obs and now and now < obs then
		return false
	end
	return true
end

function H.ab_off_cd(ab, mana)
	if not ab or not Entity.IsAbility(ab) then
		return false
	end
	if (Ability.GetLevel(ab) or 0) <= 0 then
		return false
	end
	if (Ability.GetCooldown(ab) or 0) > 0.05 then
		return false
	end
	local mc = Ability.GetManaCost(ab) or 0
	if mana ~= nil and mc > mana then
		return false
	end
	return true
end

function H.ab_enabled_in_ui(name)
	if not name then return false end
	return ui.combo_abilities:Get(name) == true
end
function H.slot_steps_active()
	if not state.locked_slot then return false end
	local plan = state.custom_plan or state.locked_plan
	local actions = plan and plan.actions
	return actions ~= nil and #actions > 0 and (state.custom_step_idx or 1) <= #actions
end
function H.allow_auto_parry()
	return cfg.auto_parry and (state.active_mode ~= "COMBO" or H.slot_steps_active() or H.ab_enabled_in_ui("kez_shodo_sai"))
end


function H.kez_talent(me, name)
	return NPC.GetAbility(me, "special_bonus_unique_kez_" .. name)
end

function H.refresh_abilities(me, now)
	local tc = state.tick_cache
	if now and tc and tc.ab_at == now and tc.ab_me == me and state.ab.switch ~= nil then
		return state.ab
	end
	local ab = state.ab
	ab.echo = NPC.GetAbility(me, "kez_echo_slash")
	ab.claw = NPC.GetAbility(me, "kez_grappling_claw")
	ab.katana = NPC.GetAbility(me, "kez_kazurai_katana")
	ab.raptor = NPC.GetAbility(me, "kez_raptor_dance")
	ab.falcon = NPC.GetAbility(me, "kez_falcon_rush")
	ab.toss = NPC.GetAbility(me, "kez_talon_toss")
	ab.parry = NPC.GetAbility(me, "kez_shodo_sai")
	ab.parry_cancel = NPC.GetAbility(me, "kez_shodo_sai_parry_cancel")
	ab.veil = NPC.GetAbility(me, "kez_ravens_veil")
	ab.switch = NPC.GetAbility(me, "kez_switch_weapons")

	ab.t_echo_extra = H.kez_talent(me, "echo_slash_strike_count")
	ab.t_raptor_rad = H.kez_talent(me, "raptor_dance_radius")
	ab.t_raptor_strikes = H.kez_talent(me, "raptor_dance_strikes")
	if now and tc then
		tc.ab_at = now
		tc.ab_me = me
	end
	return ab
end

function H.is_revealed_invis(me)
	if not me or not Entity.IsEntity(me) then return false end
	return NPC.HasModifier(me, "modifier_item_dustofappearance")
		or NPC.HasModifier(me, "modifier_truesight")
		or NPC.HasModifier(me, "modifier_bounty_hunter_track")
		or NPC.HasModifier(me, "modifier_slardar_amplify_damage")
		or NPC.HasModifier(me, "modifier_gem_active_truesight")
end

function H.talent_learned(t_ab)
	return t_ab ~= nil and Entity.IsAbility(t_ab) and (Ability.GetLevel(t_ab) or 0) > 0
end

function H.detect_stance(me, now)
	local tc = state.tick_cache
	if now and tc and tc.weapon_at == now and tc.weapon_me == me and tc.weapon_serial == state.orders.serial then
		return state.stance
	end
	if now and tc then
		tc.weapon_at, tc.weapon_me, tc.weapon_serial = now, me, state.orders.serial
	end
	local ab = state.ab
	if not ab.switch then
		H.refresh_abilities(me)
		ab = state.ab
	end
	local kat_list = R.st_kat_list
	if not kat_list then
		kat_list = {}
		R.st_kat_list = kat_list
	end
	kat_list[1], kat_list[2], kat_list[3], kat_list[4] = ab.echo, ab.claw, ab.katana, ab.raptor
	local sai_list = R.st_sai_list
	if not sai_list then
		sai_list = {}
		R.st_sai_list = sai_list
	end
	sai_list[1], sai_list[2], sai_list[3], sai_list[4], sai_list[5] = ab.falcon, ab.toss, ab.parry, ab.parry_cancel, ab.veil
	local kat_vis = 0
	local sai_vis = 0
	for i = 1, 4 do
		local a = kat_list[i]
		if a and Entity.IsAbility(a) and Ability.IsHidden(a) == false then
			kat_vis = kat_vis + 1
			if kat_vis == 3 then break end
		end
	end
	for i = 1, 5 do
		local a = sai_list[i]
		if a and Entity.IsAbility(a) and Ability.IsHidden(a) == false then
			sai_vis = sai_vis + 1
			if sai_vis == 3 or kat_vis > 0 then break end
		end
	end
	local t = now or (GameRules and type(GameRules.GetGameTime) == "function" and GameRules.GetGameTime()) or 0
	state.stance_observed = kat_vis >= 3 and sai_vis == 0 and "katana" or (sai_vis >= 3 and kat_vis == 0 and "sai" or nil)
	local swap_pending = state.expected_stance ~= nil and (t - (state.last_swap_at or -999)) <= (H.get_ping() + 0.18)
	if kat_vis >= 3 and sai_vis == 0 then
		if swap_pending and state.expected_stance == "sai" then
			state.stance = "unknown"
			return "unknown"
		end
		state.stance = "katana"
		state.stance_last = "katana"
		state.expected_stance = nil
		return "katana"
	end
	if sai_vis >= 3 and kat_vis == 0 then
		if swap_pending and state.expected_stance == "katana" then
			state.stance = "unknown"
			return "unknown"
		end
		state.stance = "sai"
		state.stance_last = "sai"
		state.expected_stance = nil
		return "sai"
	end
	if state.expected_stance and (t - (state.last_swap_at or -999)) <= (H.get_ping() + 0.35) then
		state.stance = "unknown"
		return "unknown"
	end
	state.expected_stance = nil
	state.stance = state.stance_last or "unknown"
	return state.stance
end

function H.is_self_channeling_or_tp(me)
	if not me or not Entity.IsEntity(me) then return false end
	if NPC.HasModifier(me, "modifier_teleporting") then
		return true
	end
	if type(NPC.GetChannellingAbility) == "function" then
		local ch = NPC.GetChannellingAbility(me)
		if ch and Entity.IsAbility(ch) and Ability.IsChannelling(ch) then
			return true
		end
	end
	return false
end

function H.katana_e_range(me)
	local kat = state.ab.katana
	if kat and Entity.IsAbility(kat) then
		local rng = (Ability.GetCastRange(kat) or 0) + (NPC.GetCastRangeBonus(me) or 0)
		if rng < 200 then rng = 200 end
		return rng + 15
	end
	return 215
end

function H.has_aghs_window(me, now)
	local tc = state.tick_cache
	if tc and tc.window_at == now and tc.window_me == me then return tc.window, tc.window_rem end
	local mod = NPC.GetModifier(me, "modifier_kez_switch_weapons_aghs")
	if mod then
		local die = Modifier.GetDieTime(mod) or 0
		local rem = die - now
		if rem > 0.01 then
			return true, rem
		end
	end
	return false, 0
end

function H.update_weapon_state(me, now)
	H.refresh_abilities(me, now)
	H.detect_stance(me, now)
	local tc = state.tick_cache
	local win, rem = H.has_aghs_window(me, now)
	tc.window_at, tc.window_me, tc.window, tc.window_rem = now, me, win, rem
	local swap = state.swap_probe
	local setup = state.custom_pair_wait
	if setup and not setup.seen then
		if state.stance_observed == setup.stance then
			setup.seen = true
		elseif now >= setup.deadline and state.stance_observed and not state.expected_stance then
			if setup.reversed then state.custom_plan = setup.previous end
			state.custom_pair_wait = nil
		end
	elseif setup and setup.idx == (state.custom_step_idx or 1) and not win and not state.expected_stance
		and state.stance_observed
		and ((not setup.reversed and state.stance_observed ~= setup.stance) or (setup.reversed and setup.seen and not state.custom_step_sent and state.stance_observed == setup.stance))
		and H.ab_ready(state.ab.switch, 0, now) then
		if setup.reversed then state.custom_plan = setup.previous end
		state.custom_pair_wait = nil
	end
	if swap and (now > swap.deadline or (state.stance_observed == swap.stance and win)) then
		state.swap_probe = nil
	end
	local p = state.reset_probe
	if not p then return end
	if p.sw ~= state.ab.switch or not Entity.IsAbility(p.sw) or not Entity.IsAbility(p.ab)
		or now > p.deadline or not NPC.HasScepter(me) then
		state.reset_probe = nil
		return
	end
	if (Ability.GetCooldown(p.ab) or 0) > 0.05 or (p.ab == state.ab.falcon and NPC.HasModifier(me, "modifier_kez_falcon_rush")) then
		p.confirmed = true
	end
	if not p.confirmed and now >= (p.started or 0) + H.get_ping() + 0.24
		and not (type(NPC.IsTurning) == "function" and NPC.IsTurning(me))
		and not Ability.IsInAbilityPhase(p.ab) and (Ability.GetCooldown(p.ab) or 0) <= 0.05 then
		if state.orders.last_ab == p.ab then state.cast_lock_until = 0 end
		state.reset_probe = nil
		return
	end
	if p.confirmed and (Ability.GetCooldown(p.sw) or 0) <= 0.001 and Ability.IsCastable(p.sw, 0) then
		if state.orders.sent[p.sw] == p.guard then
			state.orders.sent[p.sw] = nil
			state.orders.sent_name["kez_switch_weapons"] = nil
		end
		state.reset_probe = nil
	end
end

function H.switch_pending(now)
	local sw = state.ab.switch
	if not sw or not Entity.IsAbility(sw) then return false end
	if state.reset_probe and state.reset_probe.sw == sw and now <= state.reset_probe.deadline then return true end
	return (Ability.GetCooldown(sw) or 0) <= 0.05
		and (now < (state.orders.sent[sw] or -999) or now < (state.orders.observed_cast[sw] or -999))
end

function H.waiting_for_window(now)
	local swap = state.swap_probe
	return swap ~= nil and now <= swap.deadline and state.stance_observed == swap.stance
end

function H.is_parrying(me)
	if NPC.HasModifier(me, "modifier_kez_shodo_sai_parry") then
		return true
	end
	local pc = state.ab.parry_cancel
	if pc and Entity.IsAbility(pc) and Ability.IsHidden(pc) == false then
		return true
	end
	return false
end

function H.is_in_raptor_dance(me)
	if NPC.HasModifier(me, "modifier_kez_raptor_dance_immune") then
		return true
	end
	return H.is_ab_in_phase(state.ab.raptor)
end

function H.is_any_kez_cast_phase(me)
	local ab = state.ab
	if not ab.echo then
		H.refresh_abilities(me)
		ab = state.ab
	end
	return H.is_ab_in_phase(ab.echo)
		or H.is_ab_in_phase(ab.toss)
		or H.is_ab_in_phase(ab.veil)
		or H.is_ab_in_phase(ab.raptor)
end

function H.cache_fountains(me, now)
	if state.fountain_pos and state.enemy_fountain_pos then return end
	local t = now or (GameRules and type(GameRules.GetGameTime) == "function" and GameRules.GetGameTime()) or 0
	local tc = state.tick_cache
	local elapsed = t - (state.fountain_scan_at or -999)
	if elapsed >= 0 and elapsed < (tc.fountain_wait or 2) then return end
	local count = (state.fountain_pos and 1 or 0) + (state.enemy_fountain_pos and 1 or 0)
	state.fountain_scan_at = t
	if not NPCs or type(NPCs.GetAll) ~= "function" then return end
	local my_team = Entity.GetTeamNum(me)
	local list = NPCs.GetAll() or {}
	for i = 1, #list do
		local u = list[i]
		if u and Entity.IsEntity(u) and NPC.GetUnitName(u) == "dota_fountain" then
			local p = Entity.GetAbsOrigin(u)
			if p then
				if Entity.GetTeamNum(u) == my_team then
					state.fountain_pos = p
				else
					state.enemy_fountain_pos = p
				end
				if state.fountain_pos and state.enemy_fountain_pos then return end
			end
		end
	end
	local progress = count == 0 and (state.fountain_pos or state.enemy_fountain_pos)
	tc.fountain_wait = (progress or elapsed < 0) and 2 or math.min(16, (tc.fountain_wait or 1) * 2)
end

local CHRONO_RADIUS_TALENT = "special_bonus_unique_faceless_void_2"

function H.add_zone_point(zones, my_team, kind, ux, uy, mod, victim)
	local chrono = kind == "chronosphere"
	local caster = type(Modifier.GetCaster) == "function" and Modifier.GetCaster(mod) or nil
	local visible = caster and Entity.IsEntity(caster) and Entity.IsNPC(caster) and not H.no_vision(caster)
	if not chrono then
		if visible and Entity.GetTeamNum(caster) == my_team then return end
		if not visible and Entity.GetTeamNum(victim) ~= my_team then return end
	end
	local radius = chrono and 500 or 420
	if visible then
		local spell = type(Modifier.GetAbility) == "function" and Modifier.GetAbility(mod) or nil
		if not spell then
			spell = NPC.GetAbility(caster, chrono and "faceless_void_chronosphere" or "enigma_black_hole")
		end
		if chrono and H.talent_learned(NPC.GetAbility(caster, CHRONO_RADIUS_TALENT)) then
			radius = 625
		end
		if spell and Entity.IsAbility(spell) then
			radius = math.max(radius, Ability.GetLevelSpecialValueFor(spell, "radius", -1) or 0)
		end
	elseif chrono and caster then
		radius = 625
	end
	for z_i = 1, #zones do
		local z = zones[z_i]
		if z.kind == kind and z.x == ux and z.y == uy then
			z.r = math.max(radius, z.r)
			return
		end
	end
	zones[#zones + 1] = { x = ux, y = uy, r = radius, kind = kind }
end

function H.get_danger_zones(me, now)
	if not me or not Entity.IsEntity(me) then
		return {}
	end
	local t = now or (GameRules and type(GameRules.GetGameTime) == "function" and GameRules.GetGameTime()) or 0
	local tc = state.tick_cache
	local zones = tc and tc.danger_zones or nil
	if not tc or tc.danger_at ~= t or tc.danger_me ~= me or tc.danger_serial ~= state.orders.serial or not zones then
		if zones then
			for i = #zones, 1, -1 do zones[i] = nil end
		else
			zones = {}
		end
		local mx, my, mz = H.unit_xy(me)
		if mx and my and Heroes and type(Heroes.InRadius) == "function" then
			local my_team = Entity.GetTeamNum(me)
			local list = Heroes.InRadius(Vector(mx, my, mz or 0), 2150, my_team, Enum.TeamType.TEAM_BOTH, false, true)
			if list then
				for i = 1, #list do
					local u = list[i]
					if u and Entity.IsEntity(u) and not H.no_vision(u) and Entity.IsAlive(u) then
						local chrono = NPC.GetModifier(u, "modifier_faceless_void_chronosphere_freeze")
						local pull = NPC.GetModifier(u, "modifier_enigma_black_hole_pull")
						if chrono or pull then
							local ux, uy = H.unit_xy(u)
							if ux and uy then
								if chrono then H.add_zone_point(zones, my_team, "chronosphere", ux, uy, chrono, u) end
								if pull then H.add_zone_point(zones, my_team, "black_hole", ux, uy, pull, u) end
							end
						end
					end
				end
			end
		end
		if cfg.auto_dodge and state.dodge_casts and next(state.dodge_casts) then
			for _, a in pairs(state.dodge_casts) do
				if a.point_known and a.released and a.sx and a.sy and a.radius and a.release and a.delay then
					local rem = a.release + a.delay - t
					if rem > 0 and ((a.spec and a.spec.pierce) or H.inspect_self(me, t).immune_confirmed <= rem + 0.06) then
						zones[#zones + 1] = { x = a.sx, y = a.sy, r = a.radius, kind = a.name, contact = rem }
					end
				end
			end
		end
		if tc then
			tc.danger_at = t
			tc.danger_me, tc.danger_serial = me, state.orders.serial
			tc.danger_zones = zones
		end
	end
	return zones
end

function H.is_pos_in_danger_zone(me, x, y, now, pad)
	local p = pad or 0
	local ef = state.enemy_fountain_pos
	if ef and H.dist2d_xy(x, y, ef.x, ef.y) <= (1050 + p) then
		return true, "fountain"
	end
	local zones = H.get_danger_zones(me, now)
	for i = 1, #zones do
		local z = zones[i]
		if (not z.contact or z.contact + 0.025 >= H.get_ping()) and H.dist2d_xy(x, y, z.x, z.y) <= (z.r + p) then
			return true, z.kind
		end
	end
	return false, nil
end

function H.is_segment_in_danger_zone(me, x1, y1, x2, y2, now, pad, motion)
	local p = (pad ~= nil) and pad or 24
	local dx, dy = x2 - x1, y2 - y1
	local len2 = dx * dx + dy * dy
	local function hit(cx, cy, rad)
		if len2 < 1 then
			return H.dist2d_xy(x1, y1, cx, cy) <= (rad + p)
		end
		local u = ((cx - x1) * dx + (cy - y1) * dy) / len2
		if u <= 0 and H.dist2d_xy(x2, y2, cx, cy) > rad + p then return false end
		if u < 0 then u = 0 elseif u > 1 then u = 1 end
		return H.dist2d_xy(x1 + dx * u, y1 + dy * u, cx, cy) <= (rad + p)
	end
	local ef = state.enemy_fountain_pos
	if ef and hit(ef.x, ef.y, 1050) then
		return true, "fountain"
	end
	local zones = H.get_danger_zones(me, now)
	for i = 1, #zones do
		local z = zones[i]
		if hit(z.x, z.y, z.r) then
			if not z.contact then return true, z.kind end
			local dest = H.dist2d_xy(x2, y2, z.x, z.y)
			local bound = z.r + p
			local length, wait = math.sqrt(len2), H.get_ping()
			if motion == "echo" then
				local echo = state.ab.echo
				local cp = echo and Entity.IsAbility(echo) and (Ability.GetCastPoint(echo, true) or 0) or 0
				if dest <= bound and z.contact + 0.035 >= wait + (cp > 0 and cp or 0.20) then return true, z.kind end
			else
				local speed = math.max(1, NPC.GetMoveSpeed(me) or 0)
				if motion == "claw" then
					wait = wait + length / H.positive_special(state.ab.claw, "projectile_speed", 3000)
					speed = H.positive_special(state.ab.claw, "grapple_speed", 1800)
				elseif motion == "rush" then
					speed = H.positive_special(state.ab.falcon, "rush_speed", 850)
				end
				local tau = z.contact - wait
				local alpha = H.clamp(tau * speed / math.max(1, length), 0, 1)
				if tau >= -0.035 and H.dist2d_xy(x1 + dx * alpha, y1 + dy * alpha, z.x, z.y) <= bound + speed * 0.035 then
					return true, z.kind
				end
			end
		end
	end
	return false, nil
end

local BANISH_MODS = {
	modifier_eul_cyclone = true,
	modifier_wind_waker = true,
	modifier_obsidian_destroyer_astral_imprisonment_prison = true,
	modifier_shadow_demon_disruption = true,
	modifier_brewmaster_storm_cyclone = true,
	modifier_invoker_tornado = true,
	modifier_puck_phase_shift = true,
}

local MOVING_BANISH_SKIP = {
	modifier_tusk_snowball_movement = true,
	modifier_bex_engorge_victim = true,
	modifier_phoenix_supernova_hiding = true,
}

local BIG_ALLIED_CC = {
	modifier_faceless_void_chronosphere_freeze = true,
	modifier_enigma_black_hole_pull = true,
	modifier_legion_commander_duel = true,
	modifier_mars_arena_of_blood_leash = true,
	modifier_magnataur_reverse_polarity = true,
}

local SPAM_CHANNELS = {
	windrunner_powershot = true,
	monkey_king_primal_spring = true,
	keeper_of_the_light_illuminate = true,
	oracle_fortunes_end = true,
	lion_mana_drain = true,
	ringmaster_impalement = true,
}

local SAVE_BUFFS = {
	modifier_item_aeon_disk_buff = true,
	modifier_item_glimmer_cape_fade = true,
	modifier_item_ghost_state = true,
	modifier_ghost_state = true,
	modifier_item_ethereal_blade_ethereal = true,
	modifier_necrolyte_sadist_active = true,
	modifier_necrolyte_ghost_shroud_active = true,
	modifier_windrunner_windrun = true,
	modifier_pugna_decrepify = true,
}

local ESCAPER_HEROES = {
	npc_dota_hero_antimage = true,
	npc_dota_hero_queenofpain = true,
	npc_dota_hero_puck = true,
	npc_dota_hero_storm_spirit = true,
	npc_dota_hero_ember_spirit = true,
	npc_dota_hero_void_spirit = true,
	npc_dota_hero_slark = true,
	npc_dota_hero_morphling = true,
	npc_dota_hero_faceless_void = true,
	npc_dota_hero_riki = true,
	npc_dota_hero_weaver = true,
	npc_dota_hero_pangolier = true,
}

function H.is_escaper_hero(enemy)
	if not enemy or not Entity.IsEntity(enemy) then return false end
	return ESCAPER_HEROES[NPC.GetUnitName(enemy)] == true
end

do
	local IMMUNE_STATE = Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE
	local IMMUNE_QUERY = { [IMMUNE_STATE] = true }
	function H.known_immunity(unit, fallback)
		if type(NPC.GetStatesDuration) == "function" then
			local durations = NPC.GetStatesDuration(unit, IMMUNE_QUERY, true)
			local left = type(durations) == "table" and durations[IMMUNE_STATE]
			if type(left) == "number" and left > 0 and left < math.huge then return left end
		end
		if fallback and fallback > 0 and fallback < math.huge then return fallback end
	end
end

function H.invalidate_unit_snapshot(unit, clear_danger)
	if not unit then return end
	local tc = state.tick_cache
	if unit == state.life_hero then
		tc.self_at, tc.window_at = nil, nil
	elseif tc.enemies and tc.enemies[unit] then
		tc.enemies[unit] = nil
	end
	if tc.danger_at and (clear_danger or unit == state.life_hero or Entity.IsHero(unit)) then tc.danger_at = nil end
end

function H.modifier_control_mask(tc, mn)
	local cache = tc.control_masks
	if cache and cache[mn] ~= nil then return cache[mn] end
	if not cache or tc.control_mask_count >= 512 then
		cache = {}
		tc.control_masks, tc.control_mask_count = cache, 0
	end
	local mask = 0
	local mlo = mn:lower()
	if mlo:find("stun", 1, true) or mlo:find("bash", 1, true) or mlo:find("shackle", 1, true)
		or mlo:find("dismember", 1, true) or mlo:find("fiends_grip", 1, true) or mlo:find("lasso", 1, true)
		or mlo:find("ravage", 1, true) or mlo:find("berserkers_call", 1, true) or mlo:find("duel", 1, true)
		or mlo:find("hex", 1, true) or mlo:find("voodoo", 1, true) or mlo:find("sheep", 1, true)
	then
		mask = mask + 1
	end
	if mlo:find("silence", 1, true) or mlo:find("orchid", 1, true) or mlo:find("bloodthorn", 1, true)
		or mlo:find("ancient_seal", 1, true) or mlo == "modifier_doom_bringer_doom"
	then
		mask = mask + 2
	end
	if mlo:find("root", 1, true) or mlo:find("atos", 1, true) or mlo:find("entangle", 1, true)
		or mlo:find("frostbite", 1, true) or mlo:find("pit_of_malice", 1, true) or mlo:find("gungir", 1, true)
		or mlo:find("gleipnir", 1, true) or mlo:find("searing_chains", 1, true) or mlo:find("overgrowth", 1, true)
	then
		mask = mask + 4
	end
	cache[mn] = mask
	tc.control_mask_count = tc.control_mask_count + 1
	return mask
end

function H.inspect_enemy(me, enemy, now)
	local tc, serial = state.tick_cache, state.orders.serial
	local cache = tc.enemies
	if not cache then
		cache = {}
		tc.enemies = cache
	end
	if tc.enemy_at ~= now or tc.enemy_tick ~= state.last_sim_tick or tc.enemy_me ~= me or tc.enemy_serial ~= serial then
		for unit in pairs(cache) do cache[unit] = nil end
		tc.enemy_at, tc.enemy_tick, tc.enemy_me, tc.enemy_serial = now, state.last_sim_tick, me, serial
	elseif cache[enemy] then
		local c = cache[enemy]
		if c.linken and not NPC.IsLinkensProtected(enemy) then
			c.linken = NPC.HasModifier(enemy, "modifier_item_sphere_target") == true
		end
		return c
	end
	local info = {
		debuff_immune = NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE) == true,
		linken = NPC.IsLinkensProtected(enemy) == true,
		invuln = NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) == true,
		ethereal = NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE) == true,
		ethereal_rem = 0,
		borrowed = false,
		out_of_game = (Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME ~= nil and NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME) == true) or false,
		untargetable = (Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE ~= nil and NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE) == true)
			or (Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE_ENEMY ~= nil and NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE_ENEMY) == true) or false,
		lotus = false,
		blade_mail = false,
		aeon = false,
		has_dispellable_save = false,
		banish_rem = 0,
		stun_rem = 0,
		stun_unknown = false,
		silence_rem = 0,
		immobile_rem = 0,
		mute_rem = 0,
		silence_unknown = false,
		root_rem = 0,
		hex_rem = 0,
		allied_big_cc = false,
		katana_stacks = 0,
		katana_bleed_rem = 0,
		has_mark = false,
		mark_rem = 0,
		has_urn = false,
		has_vessel = false,
		has_distiller = false,
		is_channeling = false,
		channel_rem = 0,
		is_tp = false,
		moving_banish = false,
		no_damage = false,
	}
	local mods = NPC.GetModifiers(enemy)
	if mods then
		for i = 1, #mods do
			local m = mods[i]
			if m then
				local mn = Modifier.GetName(m) or ""
				local die = Modifier.GetDieTime(m) or 0
				local rem = die > 0 and (die - now) or 0
				if mn == "modifier_stunned" or mn == "modifier_faceless_void_chronosphere_freeze"
					or mn == "modifier_enigma_black_hole_pull" or mn == "modifier_magnataur_reverse_polarity" then
					info.immobile_rem = math.max(info.immobile_rem, rem)
				elseif mn == "modifier_muted" or (mn == "modifier_doom_bringer_doom"
					and NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_MUTED)) then
					info.mute_rem = math.max(info.mute_rem, rem)
				elseif mn == "modifier_item_silver_edge_debuff" or mn == "modifier_viper_viper_strike"
					or mn == "modifier_break" then
					local broken = Enum.ModifierState.MODIFIER_STATE_PASSIVES_DISABLED
					if broken and NPC.HasState(enemy, broken) then info.break_rem = math.max(info.break_rem or 0, rem) end
				end
				if SAVE_BUFFS[mn] then
					info.dispel_rem = math.max(info.dispel_rem or 0, die > 0 and rem or math.huge)
				elseif mn == "modifier_item_nullifier_mute" then
					info.nullify_rem = math.max(info.nullify_rem or 0, die > 0 and rem or math.huge)
				elseif info.debuff_immune and (mn == "modifier_black_king_bar_immune" or mn == "modifier_item_minotaur_horn_immune") then
					info.immune_rem = math.max(info.immune_rem or 0, rem)
				end
				local is_item_prefix = mn:sub(1, 14) == "modifier_item_"
				if is_item_prefix then
					if mn == "modifier_item_lotus_orb_active" then
						info.lotus = true
					elseif mn == "modifier_item_blade_mail_reflect" then
						info.blade_mail = true
						info.bm_rem = math.max(info.bm_rem or 0, die > 0 and rem or math.huge)
					elseif mn == "modifier_item_aeon_disk_buff" then
						info.aeon = true
						info.aeon_rem = math.max(info.aeon_rem or 0, die > 0 and rem or math.huge)
						info.no_damage = true
						info.has_dispellable_save = true
						info.protected_rem = math.max(info.protected_rem or 0, info.aeon_rem)
					elseif mn == "modifier_item_ghost_state" or mn == "modifier_item_ethereal_blade_ethereal" then
						info.ethereal = true
						info.ethereal_rem = math.max(info.ethereal_rem, rem)
						info.has_dispellable_save = true
						info.other_save = true
					elseif mn == "modifier_item_urn_damage" then
						info.has_urn = true
					elseif mn == "modifier_item_spirit_vessel_damage" then
						info.has_vessel = true
					elseif mn:find("essence_distiller", 1, true) and not mn:find("_heal", 1, true) then
						info.has_distiller = true
					elseif mn == "modifier_item_sphere_target" then
						info.linken = true
					elseif SAVE_BUFFS[mn] then
						info.has_dispellable_save = true
					end
				else
					if mn == "modifier_antimage_counterspell" or mn == "modifier_antimage_counterspell_ally" then
						info.lotus = true
					elseif MOVING_BANISH_SKIP[mn] then
						info.moving_banish = true
					elseif BANISH_MODS[mn] and rem > info.banish_rem then
						info.banish_rem = rem
					elseif mn == "modifier_kez_katana_bleed" then
						local caster = Modifier.GetCaster(m)
						if caster == me then
							info.katana_stacks = Modifier.GetStackCount(m) or 0
							if rem > info.katana_bleed_rem then
								info.katana_bleed_rem = rem
							end
						end
					elseif mn == "modifier_kez_talon_toss_silence" then
						if rem > info.silence_rem then info.silence_rem = rem end
					elseif mn:find("kez_", 1, true) and mn:find("mark", 1, true) then
						local caster = Modifier.GetCaster(m)
						if caster == me or caster == nil then
							info.has_mark = true
							if caster == me and mn == "modifier_kez_shodo_sai_mark" then info.own_mark_rem = math.max(info.own_mark_rem or 0, rem) end
							if rem > info.mark_rem then info.mark_rem = rem end
						end
					elseif mn == "modifier_teleporting" then
						info.is_tp = true
						info.is_channeling = true
						if rem > info.channel_rem then info.channel_rem = rem end
					elseif mn == "modifier_abaddon_borrowed_time" or mn == "modifier_dazzle_shallow_grave" or mn == "modifier_oracle_false_promise_timer"
						or (mn == "modifier_oracle_false_promise" and rem > 0) then
						if mn == "modifier_abaddon_borrowed_time" then info.borrowed = true end
						info.protected_rem = math.max(info.protected_rem or 0, die > 0 and rem or math.huge)
						if mn == "modifier_dazzle_shallow_grave" then info.grave = true end
						if mn == "modifier_oracle_false_promise_timer" or mn == "modifier_oracle_false_promise" then info.promise = true end
						info.no_damage = true
					elseif mn == "modifier_ghost_state" or mn == "modifier_pugna_decrepify" or mn == "modifier_necrolyte_sadist_active" or mn == "modifier_necrolyte_ghost_shroud_active" then
						info.ethereal = true
						info.ethereal_rem = math.max(info.ethereal_rem, rem)
						info.has_dispellable_save = true
						info.other_save = true
					elseif mn == "modifier_muerta_pierce_the_veil_buff" then
						info.ethereal = true
						info.ethereal_rem = math.max(info.ethereal_rem, rem)
					elseif mn == "modifier_stunned" and rem > info.stun_rem then
						info.stun_rem = rem
					elseif mn == "modifier_silence" and rem > info.silence_rem then
						info.silence_rem = rem
					elseif mn == "modifier_rooted" and rem > info.root_rem then
						info.root_rem = rem
					elseif mn == "modifier_sheepstick_debuff" or mn == "modifier_lion_voodoo" or mn == "modifier_shadow_shaman_voodoo" then
						if rem > info.hex_rem then info.hex_rem = rem end
						if rem > info.stun_rem then info.stun_rem = rem end
					elseif BIG_ALLIED_CC[mn] then
						info.allied_big_cc = true
						if rem > info.stun_rem and (mn == "modifier_faceless_void_chronosphere_freeze" or mn == "modifier_enigma_black_hole_pull" or mn == "modifier_magnataur_reverse_polarity") then
							info.stun_rem = rem
						end
					elseif SAVE_BUFFS[mn] then
						info.has_dispellable_save = true
					elseif rem > 0 then
						local mask = H.modifier_control_mask(tc, mn)
						if mask & 1 ~= 0 and rem > info.stun_rem then info.stun_rem = rem end
						if mask & 2 ~= 0 and rem > info.silence_rem then info.silence_rem = rem end
						if mask & 4 ~= 0 and rem > info.root_rem then info.root_rem = rem end
					end
				end
			end
		end
	end
	if not info.is_channeling and type(NPC.GetChannellingAbility) == "function" then
		local ch_ab = NPC.GetChannellingAbility(enemy)
		if ch_ab and Entity.IsAbility(ch_ab) and Ability.IsChannelling(ch_ab) then
			local ch_nm = Ability.GetName(ch_ab) or ""
			if not SPAM_CHANNELS[ch_nm] then
				info.is_channeling = true
				local start_t = Ability.GetChannelStartTime(ch_ab)
				if not start_t or start_t <= 0 then start_t = now end
				local dur = Ability.GetLevelSpecialValueFor(ch_ab, "AbilityChannelTime", -1) or 2.0
				if dur <= 0 then dur = 2.0 end
				info.channel_rem = math.max(0.1, (start_t + dur) - now)
			end
		end
	end
	if NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_STUNNED) and info.stun_rem <= 0 then
		info.stun_rem = 0.75
		info.stun_unknown = true
	end
	if NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_SILENCED) and info.silence_rem <= 0 then
		info.silence_rem = 0.75
		info.silence_unknown = true
	end
	if NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_ROOTED) and info.root_rem <= 0 then
		info.root_rem = 0.75
		info.root_unknown = true
	end
	if not info.root_unknown then info.immobile_rem = math.max(info.immobile_rem, info.root_rem) end
	if info.hex_rem <= 0 and not info.stun_unknown and info.stun_rem > 0
		and NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_STUNNED) then
		info.immobile_rem = math.max(info.immobile_rem, info.stun_rem)
	end
	if NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_HEXED) and info.hex_rem <= 0 then
		info.hex_rem = 0.75
		info.stun_unknown = true
	end
	if not info.linken and not Entity.IsDormant(enemy) then
		state.linken_pop_pending[enemy] = nil
	end
	if info.debuff_immune then info.immune_rem = H.known_immunity(enemy, info.immune_rem) end
	cache[enemy] = info
	return info
end

function H.inspect_self(me, now)
	local tc = state.tick_cache
	local ser = state.orders and state.orders.serial or 0
	if tc and tc.self_info and tc.self_at == now and tc.self_serial == ser and tc.self_me == me then
		return tc.self_info
	end
	H.cache_fountains(me, now)
	local hp = Entity.GetHealth(me) or 0
	local max_hp = math.max(1, Entity.GetMaxHealth(me) or 1)
	local info = {
		hp = hp,
		max_hp = max_hp,
		hp_pct = (hp / max_hp) * 100,
		mana = NPC.GetMana(me) or 0,
		max_mana = math.max(1, NPC.GetMaxMana(me) or 1),
		stunned = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_STUNNED) == true,
		hexed = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_HEXED) == true,
		silenced = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_SILENCED) == true,
		rooted = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_ROOTED) == true,
		disarmed = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_DISARMED) == true,
		muted = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_MUTED) == true,
		invis = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVISIBLE) == true,
		is_revealed = H.is_revealed_invis(me),
		debuff_immune = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE) == true,
		bkb_rem = 0,
		has_scepter = NPC.HasScepter(me) == true,
		has_shard = NPC.HasShard(me) == true,
		silver_edge_ready = false,
		ruptured = false,
		coiled = false,
		satanic_active = false,
		in_fountain = false,
		falcon_rush_rem = 0,
		parrying = H.is_parrying(me),
		raptor_active = H.is_in_raptor_dance(me),
		aghs_win = false,
		aghs_win_rem = 0,
		has_aura_fountain = false,
	}
	info.aghs_win, info.aghs_win_rem = H.has_aghs_window(me, now)
	local mods = NPC.GetModifiers(me)
	if info.silenced or info.rooted or info.disarmed then info.control_mods = mods end
	if mods then
		for i = 1, #mods do
			local m = mods[i]
			if m then
				local mn = Modifier.GetName(m) or ""
				local die = Modifier.GetDieTime(m) or 0
				local rem = die > 0 and (die - now) or 0
				if mn == "modifier_item_silver_edge_windwalk" then
					info.silver_edge_ready = true
				elseif mn == "modifier_item_satanic_unholy" then
					info.satanic_active = true
					info.satanic_rem = math.max(info.satanic_rem or 0, rem)
				elseif mn == "modifier_bloodseeker_rupture" then
					info.ruptured = true
				elseif mn == "modifier_puck_coiled" then
					info.coiled = true
				elseif mn == "modifier_fountain_aura_buff" then
					info.has_aura_fountain = true
				elseif mn == "modifier_kez_falcon_rush" and rem > info.falcon_rush_rem then
					info.falcon_rush_rem = rem
				elseif mn == "modifier_black_king_bar_immune" or mn == "modifier_item_minotaur_horn_immune" then
					if rem > info.bkb_rem then info.bkb_rem = rem end
				end
			end
		end
	end
	info.immune_confirmed = info.debuff_immune and H.known_immunity(me, info.bkb_rem) or 0
	info.bkb_rem = info.immune_confirmed
	if info.satanic_active and cfg.bm_safe then info.satanic_heal = not H.healing_disabled(me) end
	if info.has_aura_fountain and state.fountain_pos then
		local mx, my = H.unit_xy(me)
		if mx and my and H.dist2d_xy(mx, my, state.fountain_pos.x, state.fountain_pos.y) <= 1200 then
			info.in_fountain = true
		end
	end
	if tc then
		tc.self_at = now
		tc.self_serial = ser
		tc.self_me = me
		tc.self_info = info
	end
	return info
end

function H.hit_step_done(now)
	if not state.custom_step_atk_seen then return false end
	local point = state.attack_swing_point_at or 0
	return state.custom_step_atk_done or (point > 0 and now >= point + 0.02)
end

function H.clear_step()
	state.custom_step_sent = false
	state.step_blink = nil
	state.custom_step_at = -999
	state.custom_step_aid = nil
	state.custom_step_ab = nil
	state.custom_step_charges = nil
	state.custom_step_atk_seen = false
	state.custom_step_atk_done = false
	state.custom_expected_stance = nil
	state.grenade_hp_before, state.grenade_seen = nil, false
	state.custom_wait = nil
end

function H.reset_sequence(retarget)
	H.clear_step()
	state.step_blink_rear_at = nil
	state.step_blink_rear_target = nil
	state.custom_step_idx = 1
	state.custom_plan = nil
	state.custom_pair_wait = nil
	state.blink_intent = nil
	state.spend_hint = nil
	state.finish_note = nil
	state.finish_failed_target, state.finish_failed_until = nil, nil
	if not retarget then state.press_steps, state.sequence_target = nil, nil end
	state.first_move_done = false
	state.target_locked_once = false
end

function H.begin_sequence()
	H.reset_sequence()
	state.press_seq = (state.press_seq or 0) + 1
	state.locked_slot = nil
	state.locked_plan = nil
	local n = cfg.combo_slot_active or 0
	if n >= 1 and n <= 4 then
		local sl = H.ensure_builder_slots()[n]
		if sl then
			local actions = {}
			for i = 1, #sl.actions do actions[i] = sl.actions[i] end
			local w = state.finish_watch
			if not w or not w.toss or w.serial ~= state.orders.serial then state.finish_watch = nil end
			state.finish_continue = nil
			state.locked_slot = n
			state.locked_plan = { auto_swap = sl.auto_swap, smart_items = sl.smart_items, strict = sl.strict, actions = actions }
		end
	end
	state.trace_skip_key = ""
	state.trace_skip_dup = 0
	state.fight_casts = 0
	state.first_skip = nil
	if cfg.debug_trace then state.fight_log = {} end
end

function H.end_sequence()
	state.trace_skip_key, state.trace_skip_dup = "", 0
	if cfg.debug_trace and state.fight_log and #state.fight_log > 0 then
		H.write_log(string.format("[KezPro][SUMMARY] press=%d casts=%d first_skip=%s", state.press_seq or 0, state.fight_casts or 0, state.first_skip or "none"))
		state.fight_log = {}
	end
	state.invis_guard_repress = false
	state.locked_slot = nil
	state.locked_plan = nil
	H.reset_sequence()
	state.target = nil
	state.target_lost_at = nil
end

function H.end_life()
	state.stack, state.stack_attack, state.return_watch = nil, nil, nil
	state.stack_probe, state.tp_contact = nil, nil
	state.stack_credit, state.stack_notice = nil, nil
	if not state.life_hero then return end
	state.life_hero = nil
	H.end_sequence()
	state.finish_watch, state.finish_continue, state.nullify_watch = nil, nil, nil
	state.stance, state.stance_last, state.expected_stance = "unknown", nil, nil
	state.swap_probe, state.reset_probe = nil, nil
	state.last_swap_at = -999
	state.claw_flight_until, state.claw_flight_started_at, state.claw_flight_pos = 0, 0, nil
	state.escape_claw_until, state.escape_claw_started_at, state.escape_claw_pos = 0, 0, nil
	state.attack_swing_until, state.attack_swing_point_at, state.attack_ready_at, state.pending_atk_until = 0, 0, 0, 0
	state.attack_swing_started, state.attack_impact_ready_at = false, 0
	state.attack_target, state.attack_order_at = nil, nil
	state.orders.last_action, state.orders.last_target, state.orders.last_ab = nil, nil, nil
	state.dodge_move_until, state.cast_lock_until, state.manual_pause_until, state.invis_guard_until = 0, 0, 0, 0
	state.dodger_yield, state.parry_src, state.parry_external, state.parry_own = nil, nil, false, false
	state.incoming, state.dodge_projs, state.dodge_linear, state.dodge_pending, state.dodge_casts, state.cast_phase_at = {}, {}, {}, {}, {}, {}
	state.grenade_flight_until, state.dodge_save_grace_until, state.save_active_until = 0, 0, 0
	state.orders.external, state.orders.passive, state.orders.next_order_at = nil, nil, 0
	state.orders.sent, state.orders.sent_name, state.orders.observed_cast, state.orders.last_notarget_at = {}, {}, {}, {}
	state.orders.observed_cc, state.orders.observed_hard_cc, state.orders.observed_silence, state.orders.observed_root = {}, {}, {}, {}
	state.linken_pop_pending = {}
	state.tick_cache = {}
	state.hud.tree_prev = nil
end

function H.acquire_target(me, now)
	local function set_target(new_t)
		if new_t ~= state.target then
			state.target = new_t
			state.target_lost_at = nil
			if new_t and new_t ~= state.sequence_target then
				local locked_once = state.target_locked_once
				H.reset_sequence(true)
				state.sequence_target = new_t
				state.target_locked_once = locked_once
				local w = state.finish_watch
				if w and (w.target ~= new_t or w.owner ~= me or w.serial ~= state.orders.serial
					or now < w.sent or now > (w.deadline or w.land + 0.1)) then
					state.finish_watch, w = nil, nil
				end
				if not w or w.toss then state.pending_atk_until = 0 end
				local c = state.finish_continue
				if c and (c.target ~= new_t or c.owner ~= me or c.serial ~= state.orders.serial or now > c.until_at) then state.finish_continue = nil end
			end
		end
		if new_t ~= nil then
			state.target_locked_once = true
		end
		return new_t
	end

	local my_team = Entity.GetTeamNum(me)
	local mode = cfg.target_mode or 0
	local cur = state.target
	local cur_valid = cur ~= nil and H.is_valid_enemy_hero(cur, my_team, true)
	if cur_valid then
		local dormant = H.no_vision(cur)
		if dormant then
			if not state.target_lost_at then state.target_lost_at = now end
			if (now - state.target_lost_at) > 0.45 then
				cur_valid = false
			elseif mode ~= 2 then
				return cur
			end
		else
			state.target_lost_at = nil
		end
	else
		state.target_lost_at = nil
	end

	if mode == 1 then
		if cur_valid then
			local mx, my = H.unit_xy(me)
			local ex, ey = H.unit_xy(cur)
			if not mx or not ex or H.dist2d_xy(mx, my, ex, ey) <= 2200 then
				return cur
			end
			return set_target(nil)
		end
		if state.target_locked_once then
			return set_target(nil)
		end
	end
	if mode == 0 and cur_valid then
		local mx, my = H.unit_xy(me)
		local ex, ey = H.unit_xy(cur)
		if mx and my and ex and ey and H.dist2d_xy(mx, my, ex, ey) <= 1850 then
			return cur
		end
		cur_valid = false
	end
	local cpos = Input.GetWorldCursorPos()
	if not cpos then
		return cur_valid and cur or nil
	end
	local reach = mode == 0 and 1850 or (mode == 1 and 2200 or nil)
	local mx, my = H.unit_xy(me)
	local radius = cfg.cursor_radius or 750
	local enemies = Heroes.InRadius(cpos, radius, my_team, Enum.TeamType.TEAM_ENEMY, true, true)
	local best = nil
	local best_d = radius + 1
	if enemies then
		for i = 1, #enemies do
			local e = enemies[i]
			if H.is_valid_enemy_hero(e, my_team, false) then
				local ex, ey = H.unit_xy(e)
				if ex and ey and (not reach or (mx and H.dist2d_xy(mx, my, ex, ey) <= reach)) then
					local d = H.dist2d_xy(ex, ey, cpos.x, cpos.y)
					if d < best_d then
						best_d = d
						best = e
					end
				end
			end
		end
	end
	if best then
		return set_target(best)
	end
	if mode ~= 2 and mode ~= 1 and cur_valid then
		return cur
	end
	return set_target(nil)
end

function H.write_log(msg)
	if not cfg.debug_trace then return end
	if not R.kez_logger and Logger then R.kez_logger=Logger("KezPro") end
	local sink=R.kez_logger
	if sink and type(sink.info)=="function" then sink:info(msg)
	elseif Log and type(Log.Write)=="function" then Log.Write(msg) end
end

function H.defense_log(now, event, skill, why, eta)
	if not cfg.debug_trace then return end
	local detail = ""
	if event == "SEEN" then
		detail = string.format(" Q=%d W=%d lag=%.0fms", H.ab_enabled_in_ui("kez_echo_slash") and 1 or 0,
			H.ab_enabled_in_ui("kez_grappling_claw") and 1 or 0, H.get_ping()*1000)
	elseif event=="ORDER" and (skill=="kez_ravens_veil" or skill=="kez_raptor_dance") then
		local u, target=state.life_hero, state.target
		if u and Entity.IsEntity(u) then
			detail=string.format(" hp=%d mode=%s slot=%d",math.floor(Entity.GetHealth(u) or 0),state.active_mode or "idle",state.locked_slot or 0)
			if target and Entity.IsEntity(target) and Entity.IsHero(target) and not H.no_vision(target) then
				detail=detail..string.format(" target=%s hp_target=%d",NPC.GetUnitName(target) or "?",math.floor(Entity.GetHealth(target) or 0))
			end
		end
	end
	H.write_log(string.format("[KezPro][DEF] build=%d t=%.3f %s %s %s eta=%.3f stance=%s%s",
		K.TRACE_BUILD, now, event, skill, why or "-", eta or -1, state.stance or "-", detail))
end

function H.trace(act, tgt, res, why, now)
	if not cfg.debug_trace then return end
	if res == "CAST" and (act == "kez_raptor_dance" or act == "kez_ravens_veil"
		or (type(why)=="string" and (why:sub(1, 7) == "return_" or why:sub(1, 6) == "dodge_"))) then
		H.defense_log(now, "ORDER", act, why)
	end
	local ser = state.orders and state.orders.serial or 0
	local fl = state.fight_log
	if res ~= "PLAN" and fl and state.active_mode == "COMBO" and why ~= "manual_echo" and why ~= "manual_echo_turn" then
		if res == "CAST" then
			state.fight_casts = (state.fight_casts or 0) + 1
		elseif res == "SKIP" and not state.first_skip then
			state.first_skip = tostring(act) .. ":" .. tostring(why)
		end
		if #fl >= 24 then table.remove(fl, 1) end
		fl[#fl + 1] = { t = now, act = tostring(act), res = tostring(res), why = tostring(why), ser = ser }
	end
	local tname = "none"
	local tidx = 0
	if type(tgt) == "string" then
		tname = tgt
	elseif tgt and Entity.IsEntity(tgt) then
		tname = NPC.GetUnitName(tgt) or "unit"
		tidx = (type(Entity.GetIndex) == "function" and Entity.GetIndex(tgt)) or 0
	end
	local plan = state.custom_plan or state.locked_plan
	local step_s = plan and plan.actions[state.custom_step_idx] and tostring(state.custom_step_idx) or "auto"
	local suffix = ""
	if res == "CAST" then
		state.trace_skip_key, state.trace_skip_dup = "", 0
	elseif res ~= "PLAN" then
		local key = step_s .. "|" .. tostring(act) .. "|" .. tname .. "|" .. tostring(tidx) .. "|" .. tostring(res) .. "|" .. tostring(why)
		if key == state.trace_skip_key and now >= state.trace_skip_at and now - state.trace_skip_at < 0.6 then
			state.trace_skip_dup = (state.trace_skip_dup or 0) + 1
			return
		end
		local dup = key == state.trace_skip_key and (state.trace_skip_dup or 0) or 0
		state.trace_skip_dup, state.trace_skip_key, state.trace_skip_at = 0, key, now
		if dup > 0 then suffix = " dup=" .. tostring(dup) end
	end
	local me, enemy = state.life_hero, state.target
	local owner = me and Entity.IsEntity(me) and Entity.GetIndex and Entity.GetIndex(me) or 0
	local active = state.active_mode or "IDLE"
	local target = active == "COMBO" and enemy and Entity.IsEntity(enemy) and not H.no_vision(enemy)
	local spend = target and not H.slot_steps_active() and H.spend_mode(enemy) or -1
	local stamp = type(GameRules.GetDOTATime) == "function" and GameRules.GetDOTATime(false, false) or nil
	local tick = state.last_sim_tick
	H.write_log(string.format("[KezPro][TRACE] t=%.3f ser=%d st=%s step=%s act=%s tgt=%s#%d res=%s why=%s%s build=%d tick=%s game=%.3f owner=%d mode=%s press=%d slot=%d spend=%d",
		now, ser, tostring(state.stance), step_s, tostring(act), tname, tidx, tostring(res), tostring(why), suffix,
		K.TRACE_BUILD, tostring(tick or "?"), tonumber(stamp) or -1, owner, active, state.press_seq or 0, state.locked_slot or 0, spend))
end

function H.note_sent(ab, now, extra_lock)
	local cp = Ability.GetCastPoint(ab, true) or 0
	local ping = H.get_ping()
	local lock = cp + ping + (extra_lock or 0.16)
	state.orders.sent[ab] = now + lock
	local nm = Ability.GetName(ab) or ""
	if nm ~= "" then
		state.orders.sent_name[nm] = now + lock
	end
	if nm == "kez_switch_weapons" then
		state.reset_probe = nil
		state.swap_probe = { stance = state.stance == "katana" and "sai" or "katana", deadline = now + ping + 0.16 }
	elseif K.SPELL_STANCE[nm] then
		local sw = state.ab.switch
		local tc = state.tick_cache
		if sw and tc and tc.window_at == now and tc.window then
			state.reset_probe = { sw = sw, ab = ab, guard = state.orders.sent[sw], started = now, deadline = now + cp + ping + 0.35 }
		end
		state.swap_probe = nil
	end
	if cp > 0 then
		state.cast_lock_until = math.max(state.cast_lock_until or 0, now + cp + ping + 0.05)
	elseif nm == "kez_grappling_claw" then
		state.cast_lock_until = math.max(state.cast_lock_until or 0, now + ping + 0.14)
	end
	state.orders.next_order_at = math.max(state.orders.next_order_at, now + 0.036)
	state.orders.serial = state.orders.serial + 1
	state.orders.last_ab, state.orders.last_target, state.orders.last_action = ab, nil, nm
	if state.active_mode == "COMBO" and not H.slot_steps_active() and cp == 0 and
		(nm == "kez_switch_weapons" or nm == "kez_falcon_rush" or nm == "item_black_king_bar" or nm == "item_satanic") then
		local tc = state.tick_cache
		tc.fast_at, tc.fast_serial, tc.fast_press = now, state.orders.serial, state.press_seq
		tc.fast_stance = nm == "kez_switch_weapons" and state.swap_probe and state.swap_probe.stance or nil
	end
end

function H.confirmed_step(me, now)
	local tc, orders = state.tick_cache, state.orders
	if not tc.fast_at or tc.fast_serial ~= orders.serial or tc.fast_press ~= state.press_seq
		or state.active_mode ~= "COMBO" or H.slot_steps_active() or now - tc.fast_at < 0.025
		or orders.next_order_at > tc.fast_at + 0.03601 or not orders.last_ab
		or not Entity.IsAbility(orders.last_ab) or H.is_ab_in_phase(orders.last_ab) then return false end
	local nm = orders.last_action
	if nm == "kez_switch_weapons" then
		return tc.fast_stance and state.stance_observed == tc.fast_stance and not state.expected_stance
			and (not NPC.HasScepter(me) or (tc.window_at == now and tc.window_me == me and tc.window))
	end
	local mod = nm == "kez_falcon_rush" and "modifier_kez_falcon_rush"
		or nm == "item_black_king_bar" and "modifier_black_king_bar_immune"
		or nm == "item_satanic" and "modifier_item_satanic_unholy"
	return mod and NPC.HasModifier(me, mod) or false
end

function H.note_combo_skill(name)
	if state.active_mode == "COMBO" and K.SPELL_STANCE[name] then
		state.first_move_done = true
	end
end

function H.issue_cast_no_target(me, ab, now, queue, why)
	if not ab or not Entity.IsAbility(ab) then return false end
	local last_nt = state.orders.last_notarget_at[ab]
	if last_nt and (now - last_nt) < 0.04 then
		return false
	end
	state.orders.last_notarget_at[ab] = now
	state.orders.internal = true
	Ability.CastNoTarget(ab, queue == true, false, true, K.ORDER_TAG)
	state.orders.internal = false
	H.note_sent(ab, now, 0.14)
	local nm = Ability.GetName(ab) or ""
	if nm == "kez_echo_slash" then
		state.tick_cache.echo_line = nil
		if state.active_mode == "COMBO" and state.target and not queue then
			local x,y = H.unit_xy(me)
			local rot = Entity.GetRotation(me)
			local f = rot and rot:GetForward()
			if x and f and (f.x*f.x + f.y*f.y) > 0.9 then
				local count,gap = H.echo_strikes(ab)
				local cp = Ability.GetCastPoint(ab,true) or 0.20
				state.tick_cache.echo_line = { enemy=state.target, owner=me, ab=ab, sent=now,
					launch=now+cp+H.get_ping()+0.10, x=x, y=y, fx=f.x, fy=f.y,
					count=count, gap=gap+0.10, n=0 }
			end
		end
	end
	if nm == "item_black_king_bar" or nm == "item_manta" or nm == "item_satanic" or nm == "item_guardian_greaves"
		or nm == "item_minotaur_horn" or nm == "item_flicker" then H.keep_flying_toss(now) end
	if why ~= "manual_echo" then H.note_combo_skill(nm) end
	H.trace(nm, me, "CAST", why or "no_target", now)
	return true
end

local HARD_CC_ITEMS = {
	item_abyssal_blade = true,
	item_sheepstick = true,
	item_cyclone = true,
	item_wind_waker = true,
}

local ROOT_ITEMS = {
	item_rod_of_atos = true,
	item_gungir = true,
}

local SILENCE_ITEMS = {
	item_orchid = true,
	item_bloodthorn = true,
	kez_talon_toss = true,
}

function H.issue_cast_target(ab, target, now, queue, why)
	if not ab or not target or not Entity.IsAbility(ab) or not Entity.IsEntity(target) then return false end
	if NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) then return false end
	local pop = why == "linken_pop" or why == "linken_talon"
	state.orders.internal = true
	Ability.CastTarget(ab, target, queue == true, false, true, K.ORDER_TAG)
	state.orders.internal = false
	H.note_sent(ab, now, 0.16)
	local nm = Ability.GetName(ab) or ""
	local cp = Ability.GetCastPoint(ab, true) or 0
	local ping = H.get_ping()
	state.orders.last_target = target
	if why == "disperser_self" or why == "disperser_both" then
		state.tick_cache.keep_manta_until = state.orders.sent[ab] + 0.40
		H.keep_flying_toss(now)
	elseif target == state.life_hero and (nm == "item_lotus_orb" or nm == "item_cyclone" or nm == "item_wind_waker") then
		H.keep_flying_toss(now)
	end
	if not pop and HARD_CC_ITEMS[nm] then
		local until_t = now + cp + ping + 0.22
		state.orders.observed_hard_cc[target] = math.max(state.orders.observed_hard_cc[target] or 0, until_t)
		state.orders.observed_cc[target] = math.max(state.orders.observed_cc[target] or 0, until_t)
	elseif not pop and ROOT_ITEMS[nm] then
		local travel = (nm == "item_rod_of_atos") and 0.18 or 0
		local until_t = now + cp + travel + ping + 0.22
		state.orders.observed_root[target] = math.max(state.orders.observed_root[target] or 0, until_t)
	elseif not pop and SILENCE_ITEMS[nm] then
		local travel = 0
		if nm == "kez_talon_toss" then
			travel = 0.25
			local owner = type(Ability.GetOwner) == "function" and Ability.GetOwner(ab) or nil
			local cx, cy = H.unit_xy(owner)
			local tx, ty = H.unit_xy(target)
			if cx and tx then
				travel = H.dist2d_xy(cx, cy, tx, ty) / 2000
			end
		end
		local until_t = now + cp + travel + ping + 0.22
		state.orders.observed_silence[target] = math.max(state.orders.observed_silence[target] or 0, until_t)
	end
	if nm == "kez_grappling_claw" then
		local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
		local mx, my = H.unit_xy(me)
		local tx, ty, tz = H.unit_xy(target)
		local d = (mx and tx) and H.dist2d_xy(mx, my, tx, ty) or 350
		local travel = d / H.positive_special(ab, "projectile_speed", 3000)
			+ math.max(0, d - H.positive_special(ab, "land_distance", 75)) / H.positive_special(ab, "grapple_speed", 1800)
		state.claw_flight_until = now + math.min(1.6, travel + ping + 0.06)
		state.claw_flight_started_at = now
		state.claw_flight_tree = false
		state.claw_flight_pos = tx and ty and Vector(tx, ty, tz or 0) or nil
	end
	H.note_combo_skill(nm)
	H.trace(nm, target, "CAST", why or "target", now)
	return true
end

function H.issue_cast_pos(ab, pos, now, queue, why)
	if not ab or not pos or not Entity.IsAbility(ab) then return false end
	state.orders.internal = true
	Ability.CastPosition(ab, pos, queue == true, false, true, K.ORDER_TAG, true)
	state.orders.internal = false
	H.note_sent(ab, now, 0.16)
	local nm = Ability.GetName(ab) or ""
	H.note_combo_skill(nm)
	H.trace(nm, "pos", "CAST", why or "pos", now)
	return true
end

function H.issue_cast_tree(me, ab, tree, tree_pos, now, why)
	if not ab or not tree or not Entity.IsAbility(ab) then return false end
	local pl = Players.GetLocal()
	if not pl then return false end
	state.orders.internal = true
	Player.PrepareUnitOrders(pl, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET_TREE, tree, tree_pos or Vector(0, 0, 0), ab, Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, me, false, false, false, true, K.ORDER_TAG, false)
	state.orders.internal = false
	H.note_sent(ab, now, 0.22)
	local nm = Ability.GetName(ab) or ""
	if nm == "kez_grappling_claw" and tree_pos then
		local mx, my = H.unit_xy(me)
		local d_t = (mx and my) and H.dist2d_xy(mx, my, tree_pos.x, tree_pos.y) or 500
		local flight_end = now + math.min(1.6, d_t / H.positive_special(ab, "projectile_speed", 3000)
			+ d_t / H.positive_special(ab, "grapple_speed", 1800) + H.get_ping() + 0.14)
		state.claw_flight_until = math.max(state.claw_flight_until or 0, flight_end)
		state.claw_flight_pos = tree_pos
		state.claw_flight_started_at = now
		state.claw_flight_tree = true
	end
	H.trace(nm, "tree", "CAST", why or "tree_escape", now)
	return true
end

function H.ordinary_reach(me, own, target)
	local range = (NPC.GetAttackRange(me) or 150) + (NPC.GetAttackRangeBonus(me) or 0)
	if own.falcon_rush_rem > 0 and range >= H.positive_special(state.ab.falcon, "rush_range", 525) then
		local sai = state.stance == "sai"
		range = H.positive_special(state.ab.switch, sai and "sai_attack_range" or "katana_attack_range", sai and 150 or 225)
	end
	if type(NPC.GetHullRadius) == "function" then
		local h1 = NPC.GetHullRadius(me) or 0
		local h2 = (target and Entity.IsEntity(target)) and (NPC.GetHullRadius(target) or 0) or 0
		range = range + math.max(0, h1) + math.max(0, h2)
	end
	return range
end

function H.safe_attack_route(me, target, now)
	local own = H.inspect_self(me, now)
	if own.disarmed or NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE)
		or NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
		or NPC.HasModifier(target, "modifier_item_ghost_state") or NPC.HasModifier(target, "modifier_item_ethereal_blade_ethereal")
		or NPC.HasModifier(target, "modifier_ghost_state") or NPC.HasModifier(target, "modifier_necrolyte_ghost_shroud_active")
		or NPC.HasModifier(target, "modifier_necrolyte_sadist_active") or NPC.HasModifier(target, "modifier_pugna_decrepify")
		or NPC.HasModifier(target, "modifier_abaddon_borrowed_time") then return false end
	if H.carapace_risk(me, target, own, now) or H.lethal_attack_return(me, target, own, now) then return false end
	local mx, my = H.unit_xy(me)
	local ex, ey = H.unit_xy(target)
	if not mx or not ex then return false end
	if H.dist2d_xy(mx, my, ex, ey) <= H.ordinary_reach(me, own, target) then return true end
	if own.rooted then return false end
	if cfg.rupture_safe and (own.ruptured or own.coiled) then return false end
	return not H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 24, own.falcon_rush_rem > 0 and "rush" or nil)
end

function H.issue_attack(me, target, now, why)
	if not me or not target or not Entity.IsEntity(target) then return false end
	if not H.safe_attack_route(me, target, now) then return false end
	local pl = Players.GetLocal()
	if not pl then return false end
	state.orders.internal = true
	Player.AttackTarget(pl, me, target, false, false, true, K.ORDER_TAG, false)
	state.orders.internal = false
	state.orders.next_order_at = math.max(state.orders.next_order_at, now + 0.05)
	state.orders.serial = state.orders.serial + 1
	state.orders.last_ab, state.orders.last_target, state.orders.last_action = nil, target, "attack"
	state.attack_target, state.attack_order_at = target, now
	if state.active_mode == "COMBO" then
		state.tick_cache.walk = { owner = me, mode = "COMBO", serial = state.orders.serial, sent = now, press = state.press_seq, attack = target }
	end
	state.attack_swing_started = false
	state.pending_atk_until = now + H.get_ping() + 0.18
	H.trace("attack", target, "CAST", why or "attack", now)
	return true
end

function H.keep_flying_toss(now)
	local w = state.finish_watch
	if w and w.toss and w.serial + 1 == state.orders.serial and now >= w.launch and now <= w.deadline
		and Entity.IsAbility(w.toss) and (Ability.GetCooldown(w.toss) or 0) > 0.05 then
		w.serial = state.orders.serial
	end
end

function H.issue_move(me, pos, now, why)
	if not me or not pos then return false end
	local tc, ord, mode = state.tick_cache, state.orders, state.active_mode
	local chase = why == "orb_move" or why == "banish_pos"
	local path = tc.walk
	if chase and path and not next(state.dodge_linear) and path.tag == why and path.owner == me and path.serial == ord.serial and path.mode == mode
		and path.press == state.press_seq and path.focus == state.target and now >= path.sent
		and H.dist2d_xy(pos.x, pos.y, path.x, path.y) <= 16 and now - path.sent < (NPC.IsRunning(me) and 0.21 or 0.12) then
		return true
	end
	state.orders.internal = true
	NPC.MoveTo(me, pos, false, false, false, true, K.ORDER_TAG, false)
	state.orders.internal = false
	state.orders.next_order_at = math.max(state.orders.next_order_at, now + 0.055)
	state.orders.serial = state.orders.serial + 1
	state.orders.last_ab, state.orders.last_target, state.orders.last_action = nil, nil, "move"
	if chase or why == "esc_move" or mode == "STACK" then
		tc.walk = { owner = me, mode = mode, serial = ord.serial, sent = now, x = pos.x, y = pos.y,
			tag = why, press = state.press_seq, focus = state.target }
	else
		tc.walk = nil
	end
	H.keep_flying_toss(now)
	if why then
		H.trace("move", "pos", "CAST", why, now)
	end
	return true
end

function H.is_umbrella_dodger_busy(me, now, urgent)
	local ds = H.get_global("DODGER_SLEEPS")
	if type(ds) == "table" then
		if not urgent and type(ds.ALL) == "number" and ds.ALL > now and (ds.ALL - now) <= 2.0 then
			return true
		end
		if type(ds.is_destroying_mine) == "function" and ds.is_destroying_mine(me) == true then
			return true
		end
	end
	return false
end

function H.is_umbrella_dodger_enabled()
	local clk = os.clock()
	local ttl = (Menu and type(Menu.Opened) == "function" and Menu.Opened()) and 0.65 or 4.0
	if R.dodger_en_ref == nil or (clk - (state.dodger_cache_at or -999)) > ttl then
		state.dodger_cache_at = clk
		local w = Menu and type(Menu.Find) == "function" and (
			Menu.Find("General", "Main", "Dodger", "Main", "General", "Enable")
			or Menu.Find("General", "Main", "Dodger", "Main", "Main Settings", "Enable")
		) or nil
		if w ~= nil then
			R.dodger_en_ref = w
			R.dodger_cb_on = false
		else
			R.dodger_en_ref = false
			local cb_on = false
			local cm = H.get_global("CallbacksManager")
			if type(cm) == "table" and type(cm.callbacks_identifiers) == "table" then
				for _, slot in pairs(cm.callbacks_identifiers) do
					if type(slot) == "table" then
						if slot.dodger ~= nil then
							cb_on = true
							break
						end
						for ident in pairs(slot) do
							if type(ident) == "string" and ident:lower():find("dodger", 1, true) ~= nil then
								cb_on = true
								break
							end
						end
						if cb_on then break end
					end
				end
			end
			R.dodger_cb_on = cb_on
		end
	end
	local ref = R.dodger_en_ref
	if ref ~= nil and ref ~= false and type(ref.Get) == "function" then
		return ref:Get() == true
	end
	return ref == false and R.dodger_cb_on == true
end

function H.foreign_busy(me, now, urgent)
	if H.is_umbrella_dodger_busy(me, now, urgent) then
		return true, "dodger_busy"
	end
	local ord = state.orders
	local ext = ord.external
	if ext then
		if now >= ext.at and now < ext.until_at then
			return true, ext.tag or "external"
		end
		ord.external = nil
	end
	local pas = ord.passive
	if pas then
		if now >= pas.at and now < pas.until_at then
			if not urgent and (not state.active_mode or (now - pas.at) < 0.04) then
				return true, "passive_move"
			end
		else
			ord.passive = nil
		end
	end
	return false, nil
end

function H.dodge_user_busy(me, now, tx, ty, flexible)
	local tc = state.tick_cache
	if now < (tc.manual_guard or 0) then return true end
	local p = tc.manual_move
	if now >= (state.manual_pause_until or 0) and (not p or now - p.at >= 0.18) then return false end
	if not p or now < p.at or now-p.at > 0.181 or not tx then return true end
	if not flexible and not NPC.IsRunning(me) then return true end
	local x,y = H.unit_xy(me)
	if not x or not y then return true end
	local dx,dy,fx,fy = p.x-x,p.y-y,tx-x,ty-y
	local d,f = dx*dx+dy*dy,fx*fx+fy*fy
	if flexible and d < 24*24 then return false end
	local dot = flexible == "return" and -0.65 or flexible and -0.20 or 0.90
	return d < 24*24 or f < 1 or dx*fx + dy*fy < dot * math.sqrt(d*f)
end

function H.defense_busy(me, now, takeover)
	local busy = H.foreign_busy(me, now, true)
	if not busy then return false end
	local ext = state.orders.external
	return not (takeover and ext and ext.dodger_move and now - ext.at >= 0.10
		and not H.is_umbrella_dodger_busy(me, now, true))
end

function H.retreat_direction(x,y,tx,ty)
	if state.active_mode~="ESCAPE" then return true end
	local p=Input.GetWorldCursorPos()
	if not p then return false end
	local dx,dy,fx,fy=p.x-x,p.y-y,tx-x,ty-y
	local d=dx*dx+dy*dy
	return d<60*60 or dx*fx+dy*fy>=0.18*math.sqrt(d*(fx*fx+fy*fy))
end


function H.is_umbrella_lh_busy()
	local clk = os.clock()
	if not R.lh_refs or (clk - state.lh_cache_at) > (Menu.Opened() and 0.65 or 5.0) then
		state.lh_cache_at = clk
		local en = Menu.Find("Creeps", "Main", "[v2]Last Hit Helper", "Main", "Global Settings", "Enable")
		local key = Menu.Find("Creeps", "Main", "[v2]Last Hit Helper", "Main", "Global Settings", "Key")
		local bt = Menu.Find("Creeps", "Main", "[v2]Last Hit Helper", "Main", "Global Settings", "Key", "Key", "Bind Type")
		if not en then
			en = Menu.Find("Creeps", "Main", "Last Hit Helper", "Main", "Global Settings", "Enable")
			key = Menu.Find("Creeps", "Main", "Last Hit Helper", "Main", "Global Settings", "Key")
			bt = Menu.Find("Creeps", "Main", "Last Hit Helper", "Main", "Global Settings", "Key", "Key", "Bind Type")
		end
		R.lh_refs = { en = en, key = key, bt = bt }
	end
	local refs = R.lh_refs
	if not refs or not refs.en or refs.en:Get() ~= true then
		return false
	end
	if refs.key and type(refs.key.IsDown) == "function" then
		if refs.key:IsDown() == true then
			return true
		end
	end
	return false
end

function H.sync_menu_warnings()
	if not Menu or type(Menu.Opened) ~= "function" or not Menu.Opened() then
		return
	end
	local clk = os.clock()
	if (clk - state.menu_warn_at) < 0.75 then
		return
	end
	state.menu_warn_at = clk
	local bk = Menu.Find("Heroes", "Hero List", "Kez", "Main Settings", "Hero Settings", "Enable")
	ui.builtin_kez_warn:Visible(bk ~= nil and bk:Get() == true)
	local ks = Menu.Find("General", "Main", "Kill Stealer", "Main", "Main Settings", "Enable")
	ui.ks_warn:Visible(ks ~= nil and ks:Get() == true)
end

local CC_OBSERVE_ITEMS = {
	item_sheepstick = true,
	item_abyssal_blade = true,
	item_orchid = true,
	item_bloodthorn = true,
	item_rod_of_atos = true,
	item_gungir = true,
	item_cyclone = true,
	item_wind_waker = true,
	item_nullifier = true,
}

local DISPLACE_CAST_NAMES = {
	item_blink = true,
	item_swift_blink = true,
	item_overwhelming_blink = true,
	item_arcane_blink = true,
	item_flicker = true,
	item_force_staff = true,
	item_hurricane_pike = true,
	kez_grappling_claw = true,
}

local INVIS_CAST_NAMES = {
	kez_ravens_veil = true,
	item_invis_sword = true,
	item_silver_edge = true,
	item_glimmer_cape = true,
}

do
	local function facing(me, dx, dy)
		local rotation = Entity.GetRotation(me)
		local f = rotation and rotation:GetForward()
		if not f then return nil end
		local len = math.sqrt(f.x*f.x + f.y*f.y)
		if not (len > 0 and len < math.huge) then return nil end
		return f.x*dx + f.y*dy >= 0.980 * len
	end

	local function owns_input(me)
		if GameRules.IsPaused() or Input.IsInputCaptured() or R.vis_press or R.gesture
			or (type(Input.IsPopupOpen) == "function" and Input.IsPopupOpen())
			or (Menu and type(Menu.Opened) == "function" and Menu.Opened()) then return false end
		if not Players or not Players.GetLocal or not Player or not Player.GetSelectedUnits then return false end
		local pl = Players.GetLocal()
		local selected = pl and Player.GetSelectedUnits(pl)
		if not selected or #selected ~= 1 or selected[1] ~= me then return false end
		local tp = type(Player.GetTeamPlayer) == "function" and Player.GetTeamPlayer(pl)
		return type(tp) ~= "table" or tp.override_selection_entity == nil or tp.override_selection_entity == me
	end

	local function can_turn(me, ab, now)
		if state.stance ~= "katana" or state.stance_observed ~= "katana" or state.expected_stance
			or NPC.GetAbility(me, "kez_echo_slash") ~= ab
			or H.is_any_kez_cast_phase(me) or H.is_self_channeling_or_tp(me) or H.is_parrying(me)
			or H.is_in_raptor_dance(me) or now < state.claw_flight_until or now < state.escape_claw_until
			or now < state.dodge_move_until or now < (state.tick_cache.manual_blink_until or 0) then return false end
		local s = Enum.ModifierState
		if (cfg.rupture_safe and (NPC.HasModifier(me, "modifier_bloodseeker_rupture") or NPC.HasModifier(me, "modifier_puck_coiled")))
			or NPC.HasState(me, s.MODIFIER_STATE_STUNNED) or NPC.HasState(me, s.MODIFIER_STATE_HEXED)
			or NPC.HasState(me, s.MODIFIER_STATE_ROOTED) or NPC.HasState(me, s.MODIFIER_STATE_SILENCED)
			or (s.MODIFIER_STATE_COMMAND_RESTRICTED and NPC.HasState(me, s.MODIFIER_STATE_COMMAND_RESTRICTED))
			or (s.MODIFIER_STATE_OUT_OF_GAME and NPC.HasState(me, s.MODIFIER_STATE_OUT_OF_GAME)) then return false end
		local busy, tag = H.foreign_busy(me, now)
		return not busy or tag == "passive_move"
	end

	local function guard_cast(me, ab, now)
		local until_at = now + (Ability.GetCastPoint(ab, true) or 0) + H.get_ping() + 0.08
		state.tick_cache.manual_echo = { owner=me, ab=ab, serial=state.orders.serial, at=now, deadline=until_at }
		state.tick_cache.manual_guard = until_at
	end

	function H.aim_manual_echo(me, ab, now)
		local tc, ord = state.tick_cache, state.orders
		local prev = tc.manual_echo
		tc.manual_echo = nil
		if state.life_hero ~= me or not owns_input(me) or not Entity.IsAbility(ab) or Ability.IsHidden(ab) then return false end
		if not H.ab_ready(ab, NPC.GetMana(me), now) then
			if prev and not prev.dx then tc.manual_echo = prev end
			return false
		end
		if not cfg.manual_echo_cursor or H.detect_stance(me) ~= "katana" or not can_turn(me, ab, now) then return false end
		local cursor = Input.GetWorldCursorPos()
		local x,y,z = H.unit_xy(me)
		if not x or not cursor or not cursor.x or not cursor.y then return false end
		local dx, dy = cursor.x-x, cursor.y-y
		local d = math.sqrt(dx*dx + dy*dy)
		if not (d >= 16 and d < math.huge) then return false end
		dx, dy = dx/d, dy/d
		if facing(me, dx, dy) ~= false then return false end
		if prev and prev.dx and prev.ab == ab and prev.serial == ord.serial and now >= prev.at and now < prev.deadline
			and dx*prev.dx + dy*prev.dy > 0.999 then
			tc.manual_echo = prev
			return true
		end
		H.cache_fountains(me, now)
		if not GridNav or not GridNav.IsTraversable or not GridNav.IsTraversableFromTo then return false end
		local origin = Vector(x, y, z)
		local running = NPC.IsRunning(me) == true
		local vx, vy = 0, 0
		if running then
			vx, vy = H.predicted_velocity(me, now)
		end
		local lat = running and math.min(0.16, H.get_ping() + 0.034) or 0
		local bx, by = x + vx * lat, y + vy * lat
		local steps = running and { math.min(math.max(d, 96), 120), math.min(d, 48), 28 } or { math.min(d, 48), 28, 18 }
		local pos
		for i = 1, #steps do
			local st = steps[i]
			local cand = Vector(bx + dx * st, by + dy * st, z)
			if GridNav.IsTraversable(cand) and GridNav.IsTraversableFromTo(origin, cand, false) then
				if H.is_segment_in_danger_zone(me, x, y, cand.x, cand.y, now, 24) then
					if i == 1 then return false end
				else
					pos = cand
					break
				end
			end
		end
		if not pos then return false end
		local turn = type(NPC.GetTimeToFacePosition) == "function" and NPC.GetTimeToFacePosition(me, pos) or 0
		local eta = turn + H.get_ping()
		if not (turn >= 0 and eta < 0.65) then return false end
		local p = { owner=me, ab=ab, serial=ord.serial, at=now, deadline=now + H.clamp(eta + 0.14, 0.30, 0.65),
			dx=dx, dy=dy, x=x, y=y, tx=pos.x, ty=pos.y, running=running }
		tc.manual_echo = p
		if not H.issue_move(me, pos, now, "manual_echo_turn") then
			if tc.manual_echo == p then tc.manual_echo = nil end
			return false
		end
		if tc ~= state.tick_cache or tc.manual_echo ~= p then return true end
		tc.walk = nil
		p.serial = ord.serial
		return true
	end

	function H.tick_manual_echo(me, now)
		local tc = state.tick_cache
		local p = tc.manual_echo
		if not p then return false end
		tc.manual_echo = nil
		if p.owner ~= me or p.serial ~= state.orders.serial or now < p.at or now > p.deadline
			or not Entity.IsAbility(p.ab) or p.ab ~= state.ab.echo or Ability.IsHidden(p.ab) then return false end
		if not p.dx then
			if not H.is_ab_in_phase(p.ab) and (Ability.GetCooldown(p.ab) or 0) > 0 then return false end
			tc.manual_echo = p
			return true
		end
		if not cfg.manual_echo_cursor or not owns_input(me) or not can_turn(me, p.ab, now)
			or not H.ab_ready(p.ab, NPC.GetMana(me), now) then return false end
		local x, y = H.unit_xy(me)
		local max_disp = p.running and 140 or 80
		if not x or H.dist2d_xy(x, y, p.x, p.y) > max_disp or H.is_segment_in_danger_zone(me,x,y,p.tx,p.ty,now,24) then return false end
		if not facing(me, p.dx, p.dy) then
			tc.manual_echo = p
			return true
		end
		if H.issue_cast_no_target(me, p.ab, now, false, "manual_echo") then
			guard_cast(me, p.ab, now)
			return true
		end
		return false
	end
end

function H.clear_manual_cast()
	local tc = state.tick_cache
	local p = tc.manual_cast
	if not p then return end
	if tc.manual_guard == p.deadline then tc.manual_guard = nil end
	tc.manual_cast = nil
end

function H.manual_shift_held()
	local bc = Enum and Enum.ButtonCode
	if not bc or not Input or type(Input.IsKeyDown) ~= "function" then return false end
	return (bc.KEY_LSHIFT ~= nil and Input.IsKeyDown(bc.KEY_LSHIFT, true) == true)
		or (bc.KEY_RSHIFT ~= nil and Input.IsKeyDown(bc.KEY_RSHIFT, true) == true)
end

function H.guard_manual_cast(me, ab, nm, now, queued, prior)
	local tick = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick()
	if not tick or tick <= 0 or tick > 0.1 then tick = 1/30 end
	local grace = math.min(0.35, H.get_ping() + (queued and 2 or 1) * tick)
	local tc = state.tick_cache
	tc.manual_guard = now + grace
	tc.manual_cast = {
		ab=ab, owner=me, serial=state.orders.serial, at=now, deadline=tc.manual_guard, grace=grace,
		queued=queued, prior=prior,
		cd=Ability.GetCooldown(ab) or 0, charges=Ability.GetCurrentCharges(ab) or 0,
		wait_bkb=nm == "item_black_king_bar" and not NPC.HasModifier(me, "modifier_black_king_bar_immune"),
	}
end

function H.tick_manual_cast(me, now)
	local tc = state.tick_cache
	local p = tc.manual_cast
	if not p then return false end
	if p.owner == me and p.serial == state.orders.serial and now >= p.at and Entity.IsAbility(p.ab) then
		local phase = H.is_ab_in_phase(p.ab)
		if phase or (p.queued and not p.phase and (H.is_ab_in_phase(p.prior) or H.is_any_kez_cast_phase(me))) then
			p.phase = phase
			p.deadline = now + p.grace
			tc.manual_guard = p.deadline
			return true, true
		end
		if not p.phase and now <= p.deadline + 0.00001
			and (Ability.GetCooldown(p.ab) or 0) <= p.cd
			and (Ability.GetCurrentCharges(p.ab) or 0) >= p.charges
			and not (p.wait_bkb and NPC.HasModifier(me, "modifier_black_king_bar_immune")) then
			return true
		end
	end
	H.clear_manual_cast()
	return false
end

function H.on_prepare_unit_orders(data)
	if not data then
		return true
	end
	local ord = state.orders
	if ord.internal or data.identifier == K.ORDER_TAG then
		return true
	end
	if not cfg.enable or not state.is_hero_active then
		return true
	end
	local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
	if not me or NPC.GetUnitName(me) ~= K.HERO_NAME or not Entity.IsAlive(me) then
		return true
	end
	local unit=data.npc
	if not unit and data.ability and Entity.IsAbility(data.ability) and type(Ability.GetOwner)=="function" then
		unit=Ability.GetOwner(data.ability)
	end
	if unit and unit~=me then
		if data.target==me and data.ability and not data.queue and data.order==Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET then
			H.return_order(me,unit,data.ability)
		end
		return true
	end
	if not unit and Player and type(Player.GetSelectedUnits)=="function" and Players and type(Players.GetLocal)=="function"
		and (not data.identifier or data.identifier=="" or data.identifier=="unknown") then
		local pl=Players.GetLocal()
		local selected=pl and Player.GetSelectedUnits(pl)
		if selected and #selected>0 then
			local ours=false
			for i=1,#selected do if selected[i]==me then ours=true break end end
			if not ours then return true end
		end
	end
	if data.player and Players and type(Players.GetLocal) == "function" and data.player ~= Players.GetLocal() then
		return true
	end
	local uo = Enum and Enum.UnitOrder
	local o = data.order
	if not uo or not o then
		return true
	end
	local now = GameRules.GetGameTime()
	local id = tostring(data.identifier or "")
	local pi = Enum and Enum.PlayerOrderIssuer
	local local_order = (id == "" or id == "unknown") and (not pi or data.orderIssuer ~= pi.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY)
	local age = now - (state.last_user_input_at or -999)
	local is_human = local_order and age >= 0 and age <= 0.30
	if data.ability and Entity.IsAbility(data.ability) and Ability.GetName(data.ability) == "item_power_treads" then
		if is_human and data.queue then state.tick_cache.parry_cancel_at = now end
		return true
	end
	local is_cast = (o == uo.DOTA_UNIT_ORDER_CAST_POSITION or o == uo.DOTA_UNIT_ORDER_CAST_TARGET
		or o == uo.DOTA_UNIT_ORDER_CAST_NO_TARGET or (uo.DOTA_UNIT_ORDER_CAST_TARGET_TREE and o == uo.DOTA_UNIT_ORDER_CAST_TARGET_TREE))
	local is_stop = (o == uo.DOTA_UNIT_ORDER_STOP or o == uo.DOTA_UNIT_ORDER_HOLD_POSITION)
	local is_move = (o == uo.DOTA_UNIT_ORDER_MOVE_TO_POSITION or (uo.DOTA_UNIT_ORDER_MOVE_TO_TARGET and o == uo.DOTA_UNIT_ORDER_MOVE_TO_TARGET))
	if is_cast and not local_order and not data.queue and o == uo.DOTA_UNIT_ORDER_CAST_TARGET
		and data.ability and Entity.IsAbility(data.ability) and data.ability == state.ab.katana
		and Ability.GetName(data.ability) == "kez_kazurai_katana" and not H.is_ab_in_phase(data.ability)
		and (not NPC.HasShard(me) or Ability.IsHidden(data.ability) or (Ability.GetCooldown(data.ability) or 0) > H.get_ping()+0.16) then
		return true
	end
	if state.tick_cache.walk and (is_cast or is_stop or is_move or H.stack_takes_control(o, uo)) then state.tick_cache.walk = nil end
	if (state.stack or state.stack_attack) and (is_cast or is_stop or is_move or H.stack_takes_control(o, uo)) then
		state.stack_attack = nil
		H.cancel_stack(now)
	end
	local queued = data.queue or (is_human and H.manual_shift_held())
	local manual_echo = is_human and not queued and o == uo.DOTA_UNIT_ORDER_CAST_NO_TARGET
		and data.ability and data.ability == state.ab.echo
	local turning = false
	local prior
	if state.tick_cache.manual_cast and (is_cast or is_stop or (not queued and (is_move or H.stack_takes_control(o, uo)))) then
		if is_cast and queued then prior = state.tick_cache.manual_cast.ab end
		if is_stop and local_order then is_human = true end
		H.clear_manual_cast()
	end
	if is_human and (is_cast or is_stop or queued) then state.tick_cache.parry_cancel_at = now end
	if state.tick_cache.manual_echo and not manual_echo and (queued or is_cast or is_stop or is_move or H.stack_takes_control(o, uo)) then
		state.tick_cache.manual_echo = nil
		if local_order and not (is_cast and is_human and data.ability and Entity.IsAbility(data.ability)) then
			local pause = is_stop and (cfg.manual_pause_ms or 280) / 1000 or 0.18
			state.manual_pause_until = math.max(state.manual_pause_until, now + pause)
		end
	end

	if is_cast and data.ability and Entity.IsAbility(data.ability) then
		local ab_nm = Ability.GetName(data.ability) or ""
		if INVIS_CAST_NAMES[ab_nm] and cfg.invis_guard then
			state.invis_guard_until = now + 1.35
			state.invis_guard_repress = false
			state.invis_guard_escape_repress = false
		end
		local cp = Ability.GetCastPoint(data.ability, true) or 0
		if DISPLACE_CAST_NAMES[ab_nm] and not queued then
			local disp_ttl = cp + H.get_ping() + 0.12
			state.tick_cache.manual_blink_until = math.max(state.tick_cache.manual_blink_until or 0, now + disp_ttl)
		end
		if ab_nm == "kez_shodo_sai" then
			state.parry_external = true
			state.parry_own = false
			state.parry_started_at = now
		end
		local ttl = cp + H.get_ping() + 0.16
		local dispel = ab_nm == "item_disperser" and o == uo.DOTA_UNIT_ORDER_CAST_TARGET and data.target and Entity.IsEntity(data.target)
		local self_cast = (ab_nm == "item_manta" or ab_nm == "item_black_king_bar") and o == uo.DOTA_UNIT_ORDER_CAST_NO_TARGET
		if (dispel or self_cast) and not queued and Ability.GetCooldown(data.ability) == 0
			and H.find_ready_item(me, ab_nm, NPC.GetMana(me), now) == data.ability then
			if ab_nm == "item_manta" then
				state.tick_cache.manual_manta = H.dodge_note_disjoint("manta", data.ability, now)
			elseif ab_nm == "item_black_king_bar" or H.cleanse_control(me, H.inspect_self(me, now), now) then
				state.tick_cache.keep_manta_until = now + ttl + 0.40
				if ab_nm == "item_black_king_bar" then
					state.tick_cache.manual_bkb = { item = data.ability, deadline = now + ttl }
				end
			end
		end
		if manual_echo then turning = H.aim_manual_echo(me, data.ability, now) end
		if not turning then ord.observed_cast[data.ability] = now + ttl end
		if is_human and not state.tick_cache.manual_echo then
			H.guard_manual_cast(me, data.ability, ab_nm, now, queued, prior)
		end
		if o == uo.DOTA_UNIT_ORDER_CAST_TARGET and data.target and Entity.IsEntity(data.target) and Entity.IsNPC(data.target)
			and not NPC.IsLinkensProtected(data.target) then
			if HARD_CC_ITEMS[ab_nm] then
				local ut = now + cp + H.get_ping() + 0.22
				ord.observed_hard_cc[data.target] = math.max(ord.observed_hard_cc[data.target] or 0, ut)
				ord.observed_cc[data.target] = math.max(ord.observed_cc[data.target] or 0, ut)
			elseif ROOT_ITEMS[ab_nm] then
				ord.observed_root[data.target] = math.max(ord.observed_root[data.target] or 0, now + cp + H.get_ping() + 0.22)
			elseif SILENCE_ITEMS[ab_nm] then
				ord.observed_silence[data.target] = math.max(ord.observed_silence[data.target] or 0, now + cp + H.get_ping() + 0.22)
			elseif CC_OBSERVE_ITEMS[ab_nm] then
				ord.observed_cc[data.target] = math.max(ord.observed_cc[data.target] or 0, now + H.get_ping() + 0.18)
			end
		end
		if not is_human then
			local low_id = id:lower()
			local is_dodge = low_id:find("dodg", 1, true) ~= nil
			local ext_ttl = is_dodge and (ttl + 0.18) or ttl
			ord.external = { at = now, until_at = now + ext_ttl, tag = id ~= "" and id or "external" }
			H.trace("ext_cast", ab_nm, "SKIP", ord.external.tag, now)
			return true
		end
	end

	if not is_human and is_move and id ~= "" and id ~= "unknown" then
		local low_id = id:lower()
		if low_id:find("dodg", 1, true) ~= nil then
			ord.external = { at = now, until_at = now + 0.24, tag = id, dodger_move = true }
			H.trace("ext_move", "move", "SKIP", ord.external.tag, now)
			return true
		end
	end

	if is_human then
		state.spend_hint, state.finish_watch, state.finish_continue = nil, nil, nil
		state.tp_contact = nil
		local pause_s = (cfg.manual_pause_ms or 280) / 1000
		local tc = state.tick_cache
		if is_cast or is_stop then
			tc.manual_move = nil
			if is_stop then tc.manual_guard = now + pause_s
			elseif not tc.manual_cast then tc.manual_guard = tc.manual_echo and tc.manual_echo.deadline or now + H.get_ping() + 0.1 end
		elseif is_move then
			local p = (o == uo.DOTA_UNIT_ORDER_MOVE_TO_POSITION and not queued) and data.position
			tc.manual_move = p and p.x and p.y and { x=p.x, y=p.y, at=now } or nil
		end
		if is_stop then
			state.manual_pause_until = math.max(state.manual_pause_until, now + pause_s)
			state.dodge_move_until = 0
			state.claw_flight_until = 0
			state.claw_flight_pos = nil
			state.claw_flight_started_at = 0
			state.escape_claw_until = 0
			state.escape_claw_pos = nil
			state.escape_claw_started_at = 0
			state.dodger_yield = nil
			state.blink_intent = nil
			if state.custom_step_aid == "attack" then
				if H.hit_step_done(now) then state.custom_step_atk_done = true else H.clear_step() end
			end
			state.custom_wait = nil
			state.attack_swing_until = 0
			state.attack_swing_started = false
			state.attack_swing_point_at = 0
			state.cast_lock_until = 0
			state.pending_atk_until = 0
			H.trace("human_stop", me, "SKIP", "manual_stop", now)
		elseif is_move and not state.active_mode then
			state.manual_pause_until = math.max(state.manual_pause_until, now + 0.18)
		end
	elseif is_move and id == "unknown" then
		ord.passive = { at = now, until_at = now + 0.12 }
	end
	return not turning
end

function H.physical_barrier(enemy)
	if type(NPC.GetBarriers) ~= "function" then return 0 end
	local bar = NPC.GetBarriers(enemy)
	if type(bar) ~= "table" then return 0 end
	return math.max(0, bar.physical and bar.physical.current or 0) + math.max(0, bar.all and bar.all.current or 0)
end

function H.positive_special(ab, key, fallback)
	local value = ab and Entity.IsAbility(ab) and Ability.GetLevelSpecialValueFor(ab, key, -1) or 0
	return value > 0 and value or fallback
end

local function cast_time_or(ab, fallback)
	local value = ab and Entity.IsAbility(ab) and Ability.GetCastPoint(ab, true) or 0
	return value > 0 and value or fallback
end

function H.reflect_at(own, rem, impact, allow_satanic)
	return not (allow_satanic and own.satanic_heal and (own.satanic_rem or 0) > impact + 0.06)
		and rem and rem + 0.035 >= impact and (own.immune_confirmed or 0) <= impact + 0.06
end

function H.katana_reflect(own, enemy_info, move_delay)
	if not cfg.bm_safe or not enemy_info.blade_mail then return false end
	local kat = state.ab.katana
	local cp = kat and Entity.IsAbility(kat) and (Ability.GetCastPoint(kat, true) or 0) or 0
	local eta = H.get_ping() + cp + (state.stance == "sai" and 0.12 or 0) + (move_delay or 0)
	return H.reflect_at(own, enemy_info.bm_rem or math.huge, eta, true)
end

function H.real_attack_point(me)
	local raw = (type(NPC.GetAttackAnimPoint) == "function" and NPC.GetAttackAnimPoint(me)) or 0
	if raw <= 0 then raw = 0.30 end
	local spd = (type(NPC.GetAttackSpeed) == "function" and NPC.GetAttackSpeed(me, false)) or nil
	if type(spd) == "number" and spd > 0 then
		local scale = spd > 5 and (spd / 100) or spd
		if scale >= 0.1 and scale <= 10 then
			raw = raw / scale
		end
	end
	local at = (type(NPC.GetAttackTime) == "function" and NPC.GetAttackTime(me)) or 0
	if at > 0 and raw > at then raw = at * 0.45 end
	return raw
end

function H.toss_damage(toss)
	local level = math.max(1, math.min(4, Ability.GetLevel(toss) or 1))
	return H.positive_special(toss, "damage", 20 + 60 * level)
end

local function may_avoid_damage(enemy)
	local prop = Enum.ModifierFunction and Enum.ModifierFunction.MODIFIER_PROPERTY_AVOID_DAMAGE
	return prop and type(NPC.GetModifierProperty) == "function" and (NPC.GetModifierProperty(enemy, prop) or 0) > 0
end

local function mana_cover(enemy, t, mult, refill)
	local ab = NPC.GetAbility(enemy, "medusa_mana_shield")
	if not ab or not Entity.IsAbility(ab) or (Ability.GetLevel(ab) or 0) <= 0 then return 0, 0 end
	local mana = math.max(0, NPC.GetMana(enemy) or 0)
	if t > 0 and type(NPC.GetManaRegen) == "function" then
		mana = mana + math.max(0, NPC.GetManaRegen(enemy) or 0) * t
	end
	if refill and refill > 0 then
		local cap = type(NPC.GetMaxMana) == "function" and (NPC.GetMaxMana(enemy) or 0) or 0
		mana = mana + refill
		if cap > 0 then mana = math.min(cap, mana) end
	end
	if mana <= 0 then return 0, 0 end
	local ratio = H.clamp(H.positive_special(ab, "absorption_pct", 98) / 100, 0, 1)
	local limit = mana * H.positive_special(ab, "damage_per_mana", 2) * (mult or H.physical_floor_mult(enemy))
	return limit, ratio
end

function H.mark_crit_factor(me)
	local mark = state.ab.parry
	if not mark or not Entity.IsAbility(mark) then return 1 end
	local level = math.min(4, Ability.GetLevel(mark) or 0)
	if level <= 0 then return 1 end
	local base = 100 + 25 * level
	local crit = H.positive_special(mark, "base_crit_pct", base)
	if crit <= base and H.talent_learned(H.kez_talent(me, "mark_damage")) then crit = crit + 80 end
	return math.max(1, crit / 100)
end

local function return_limit(me, target, own, t, info, aid)
	local item = NPC.GetItem(target, "item_blade_mail", true)
	local active = H.positive_special(item, "active_reflection_pct", 85)
	local raw
	if aid == "kez_talon_toss" then
		local toss = state.ab.toss
		if not toss or not Entity.IsAbility(toss) then return false end
		raw = H.toss_damage(toss) * active * 0.01
	else
		local pct = active + H.positive_special(item, "passive_reflection_pct", 15)
		local attack = NPC.GetTrueDamage(me) or 0
		local dmg = math.max(attack, type(NPC.GetTrueMaximumDamage) == "function" and (NPC.GetTrueMaximumDamage(me) or 0) or 0)
		if info.has_mark and info.mark_rem + 0.035 >= t then
			dmg = dmg * H.mark_crit_factor(me)
		end
		raw = H.positive_special(item, "passive_reflection_constant", 10) + dmg * pct * 0.01
		if aid == "kez_kazurai_katana" then
			local burst = math.max(0, H.calc_katana_execute(me, target, info).raw - attack)
			raw = raw + burst * active * 0.01
		end
	end
	return raw * (NPC.GetArmorDamageMultiplier(me) or 1) >= own.hp + H.physical_barrier(me)
end

function H.lethal_attack_return(me, target, own, now)
	if not cfg.bm_safe or not NPC.HasModifier(target, "modifier_item_blade_mail_reflect") then return false end
	local info = H.inspect_enemy(me, target, now)
	local mx, my = H.unit_xy(me)
	local ex, ey = H.unit_xy(target)
	local rem = info.bm_rem or math.huge
	local t = mx and ex and H.hit_eta(me, target, own, H.dist2d_xy(mx, my, ex, ey), now, H.get_ping()) or math.huge
	if t == math.huge then
		t = H.get_ping() + H.real_attack_point(me) + math.max(0, math.max(state.attack_ready_at or 0, state.attack_impact_ready_at or 0) - now)
		if rem + 0.035 < t or (own.immune_confirmed or 0) > rem + 0.06 then return false end
	elseif not H.reflect_at(own, rem, t) then return false end
	return return_limit(me, target, own, t, info)
end

function H.echo_strikes(echo)
	local talent = H.talent_learned(state.ab.t_echo_extra)
	local strikes = H.positive_special(echo, "katana_strikes", 2)
	local interval = H.positive_special(echo, "strike_interval", 1.2)
	if talent and strikes < 3 then strikes = 3 end
	if talent and interval > 0.9 then interval = 0.6 end
	return strikes, interval
end

function H.calc_katana_execute(me, enemy, enemy_info)
	local res = { raw = 0, net = 0, burst_net = 0, lethal = false, pct_hp = 0, stacks = 0, burst_pct = 0 }
	if not enemy_info or (enemy_info.katana_stacks or 0) <= 0 then
		return res
	end
	local kat = state.ab.katana
	if not kat or not Entity.IsAbility(kat) or (Ability.GetLevel(kat) or 0) <= 0 then
		return res
	end
	local has_shard = NPC.HasShard(me) == true
	local raw_pct = Ability.GetLevelSpecialValueFor(kat, "bleed_as_rupture_pct", -1)
	if not raw_pct or raw_pct <= 0 then
		raw_pct = 50
	end
	if has_shard and raw_pct <= 55 then
		raw_pct = raw_pct + 50
	end
	if raw_pct > 100 then raw_pct = 100 end
	local stacks = enemy_info.katana_stacks
	local max_cap = Ability.GetLevelSpecialValueFor(kat, "max_stacks", -1)
	if not max_cap or max_cap <= 0 then
		max_cap = has_shard and 1000 or 500
	elseif has_shard and max_cap <= 550 then
		max_cap = max_cap + 500
	end
	local bleed_total = math.min(stacks, max_cap)
	local burst_dmg = bleed_total * (raw_pct / 100)
	local atk_dmg = NPC.GetTrueDamage(me) or 0
	local raw = burst_dmg + atk_dmg
	local mult = H.physical_floor_mult(enemy)
	local shield = H.physical_barrier(enemy)
	local limit, ratio = mana_cover(enemy, 0, mult)
	local net = math.max(0, raw * mult - math.min(limit, raw * mult * ratio) - shield)
	local hp = Entity.GetHealth(enemy) or 1
	local max_hp = math.max(1, Entity.GetMaxHealth(enemy) or 1)
	res.raw = raw
	res.net = net
	if has_shard and not may_avoid_damage(enemy) then
		local portion = burst_dmg * mult
		res.burst_net = math.max(0, portion - math.min(limit, portion * ratio) - shield)
	end
	res.stacks = stacks
	res.burst_pct = raw_pct
	res.pct_hp = (net / max_hp) * 100
	res.lethal = (not enemy_info.no_damage) and (not enemy_info.ethereal) and (not enemy_info.invuln)
		and (not enemy_info.out_of_game) and (not enemy_info.untargetable)
		and (not enemy_info.linken) and (not (cfg.reflect_safe and enemy_info.lotus)) and ((enemy_info.banish_rem or 0) <= 0)
		and (not NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_DISARMED)) and (net >= hp) and not may_avoid_damage(enemy)
	return res
end

function H.update_velocity(enemy, now)
	local x, y = H.unit_xy(enemy)
	if not x or not y then return nil end
	local rec = state.vel[enemy]
	if not rec then
		rec = { x = x, y = y, vx = 0, vy = 0, at = now }
		state.vel[enemy] = rec
		return rec
	end
	local dt = now - rec.at
	if dt >= 0.03 and dt <= 0.6 then
		local dist = H.dist2d_xy(x, y, rec.x, rec.y)
		if dist > 400 then
			rec.vx = 0
			rec.vy = 0
		else
			local nvx = (x - rec.x) / dt
			local nvy = (y - rec.y) / dt
			rec.vx = rec.vx * 0.35 + nvx * 0.65
			rec.vy = rec.vy * 0.35 + nvy * 0.65
		end
		rec.x = x
		rec.y = y
		rec.at = now
	elseif dt > 0.6 or dt < 0 then
		rec.x = x
		rec.y = y
		rec.vx = 0
		rec.vy = 0
		rec.at = now
	end
	return rec
end

function H.predicted_velocity(enemy, now, scale, after_cc)
	if not after_cc and (NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_STUNNED)
		or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_ROOTED))
	then return 0, 0 end
	local ms = NPC.GetMoveSpeed(enemy) or 0
	if ms <= 0 or not NPC.IsRunning(enemy) then return 0, 0 end
	local rec = H.update_velocity(enemy, now)
	if rec then
		local spd = math.sqrt(rec.vx * rec.vx + rec.vy * rec.vy)
		if spd >= 40 then
			local clamp_spd = math.min(spd, ms * 1.15)
			return (rec.vx / spd) * clamp_spd, (rec.vy / spd) * clamp_spd
		end
	end
	local rot = Entity.GetRotation(enemy)
	local fwd = rot and type(rot.GetForward) == "function" and rot:GetForward() or nil
	if not fwd then return 0, 0 end
	return fwd.x * ms * (scale or 0.85), fwd.y * ms * (scale or 0.85)
end

function H.predict_pos(enemy, delay, now)
	local x, y, z = H.unit_xy(enemy)
	if not x or not y then return nil end
	if delay <= 0 then return Vector(x, y, z or 0) end
	local vx, vy = H.predicted_velocity(enemy, now)
	return Vector(x + vx * delay, y + vy * delay, z or 0)
end

do
local function shell_duration(u, now)
	local ab = NPC.GetAbility(u, "nyx_assassin_spiked_carapace")
	if not ab or not Entity.IsAbility(ab) then return nil end
	local mods = NPC.GetModifiers(u)
	for i = 1, mods and #mods or 0 do
		local m = mods[i]
		if m and Modifier.GetCaster(m) == u then
			local src = type(Modifier.GetAbility) == "function" and Modifier.GetAbility(m)
			if src == ab or (not src and Modifier.GetName(m) == "modifier_nyx_assassin_spiked_carapace") then
				local expire = Modifier.GetDieTime(m) or 0
				if expire > now then return expire - now end
			end
		end
	end
end

local function echo_carapace_rem(u, now)
	local tc = state.tick_cache
	if not tc then return shell_duration(u, now) end
	if tc.shell_at ~= now then tc.shell_at, tc.shells = now, {} end
	local cached = tc.shells[u]
	if cached == nil then
		cached = shell_duration(u, now) or false
		tc.shells[u] = cached
	end
	return cached
end

function H.carapace_risk(me, enemy, own, now, eta)
	if not cfg.bm_safe or not enemy then return false end
	local rem = echo_carapace_rem(enemy, now)
	if not rem or rem <= 0 then return false end
	if not eta then
		local mx, my = H.unit_xy(me)
		local ex, ey = H.unit_xy(enemy)
		if not mx or not ex then return true end
		eta = H.hit_eta(me, enemy, own, H.dist2d_xy(mx, my, ex, ey), now, H.get_ping())
		if eta == math.huge then eta = H.get_ping() + H.real_attack_point(me) end
	end
	return H.reflect_at(own, rem, eta, false)
end

function H.contact_risk(me, enemy, own, now, aid, dist, info, pre_delay)
	if not cfg.bm_safe or (aid ~= "kez_talon_toss" and aid ~= "kez_grappling_claw" and aid ~= "kez_kazurai_katana") then return false end
	local mail = info and info.blade_mail or (not info and NPC.HasModifier(enemy, "modifier_item_blade_mail_reflect"))
	if not mail and not echo_carapace_rem(enemy, now) then return false end
	info = info or H.inspect_enemy(me, enemy, now)
	local eta
	if aid == "kez_talon_toss" then
		eta = H.toss_eta(me, enemy, dist, H.get_ping(), info, now)
	else
		eta = H.get_ping() + H.face_time(me, enemy) + (state.stance == "sai" and 0.12 or 0)
		if aid == "kez_grappling_claw" then
			local claw = state.ab.claw
			eta = eta + dist / H.positive_special(claw, "projectile_speed", 3000)
				+ math.max(0, dist - H.positive_special(claw, "land_distance", 75)) / H.positive_special(claw, "grapple_speed", 1800)
		end
	end
	eta = eta + (pre_delay or 0)
	if mail and H.reflect_at(own, info.bm_rem or math.huge, eta, false)
		and return_limit(me, enemy, own, eta, info, aid) then return true end
	return H.carapace_risk(me, enemy, own, now, eta)
end

function H.lifesteal_floor(me)
	local prop = Enum.ModifierFunction and Enum.ModifierFunction.MODIFIER_PROPERTY_LIFESTEAL_AMPLIFY_PERCENTAGE
	if not prop or type(NPC.GetModifierProperty) ~= "function" then return 1 end
	return H.clamp(1 + (NPC.GetModifierProperty(me,prop) or 0)*0.01,0,1)
end

function H.mail_cost(me, enemy, own, eta, fixed)
	local sat = own.satanic_heal and (own.satanic_rem or 0) > eta + 0.06
	if not fixed and not sat and own.hp_pct <= 55 then return math.huge end
	local raw, factor, base = fixed
	if not fixed then
		local echo = state.ab.echo
		local level = math.min(4, math.max(1, echo and Entity.IsAbility(echo) and Ability.GetLevel(echo) or 1))
		local pct = H.positive_special(echo, "katana_echo_damage", 15 + level * 15)
		factor = math.min(1, pct > 1 and pct * 0.01 or pct)
		base = H.positive_special(echo, "echo_base_damage", 10 + level * 30)
		raw = math.max(NPC.GetTrueDamage(me) or 0,
			type(NPC.GetTrueMaximumDamage) == "function" and (NPC.GetTrueMaximumDamage(me) or 0) or 0) * factor + base
	end
	local item = NPC.GetItem(enemy, "item_blade_mail", true)
	local pct = H.positive_special(item, "active_reflection_pct", 85) + H.positive_special(item, "passive_reflection_pct", 15)
	local returned = (H.positive_special(item, "passive_reflection_constant", 10) + raw * pct * 0.01) * (NPC.GetArmorDamageMultiplier(me) or 1)
	if (fixed and H.healing_disabled(me)) or (not fixed and not sat) or may_avoid_damage(enemy) then return returned end
	local mult = H.physical_floor_mult(enemy)
	local hit = fixed and raw * mult or H.basic_hit_floor(me, enemy, mult, factor, base)
	local limit, ratio = mana_cover(enemy, eta, mult)
	hit = math.min(Entity.GetHealth(enemy) or 0, math.max(0, hit - math.min(limit, hit * ratio) - H.physical_barrier(enemy)))
	local lift = 1
	if not fixed then
		local s = NPC.GetItem(me, "item_satanic", true)
		lift = math.min(H.positive_special(s, "unholy_lifesteal_total_tooltip", 175),
			H.positive_special(s, "lifesteal_percent", 25) + H.positive_special(s, "unholy_lifesteal_percent", 145)) * 0.01
	end
	return math.max(0, returned - hit * lift * H.lifesteal_floor(me))
end

local function echo_reflect_points(me, enemy, own, now, mx, my, delay, count, gap, spent)
	local team = Entity.GetTeamNum(me)
	local units = Heroes.GetAll()
	local points
	for i = 1, units and #units or 0 do
		local u = units[i]
		if H.is_valid_enemy_hero(u, team, false) then
			local bm = u ~= enemy and NPC.GetModifier(u, "modifier_item_blade_mail_reflect")
			local shell = echo_carapace_rem(u, now)
			if bm or shell then
				local die = bm and (Modifier.GetDieTime(bm) or 0)
				local mail = bm and (die > 0 and die - now or math.huge)
				local x, y = H.unit_xy(u)
				if x and y then
					local protected = 0
					if NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE)
						or NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) then
						local info = H.inspect_enemy(me, u, now)
						protected = math.max(info.ethereal_rem, info.banish_rem)
					end
					local vx, vy = H.predicted_velocity(u, now)
					local pad = math.max(0, type(NPC.GetHullRadius) == "function" and NPC.GetHullRadius(u) or 24)
					for k = 1, count do
						local eta = delay + (k - 1) * gap
						local loss = protected <= eta and (H.reflect_at(own, shell, eta, false) and math.huge
							or H.reflect_at(own, mail, eta, false) and H.mail_cost(me, u, own, eta))
						if loss and loss > 0 then
							if u == enemy then return nil, true end
							points = points or { budget = own.hp + H.physical_barrier(me) - (spent or 0) }
							points[#points + 1] = { x = x - mx + vx * eta, y = y - my + vy * eta, pad = pad, loss = loss }
						end
					end
				end
			end
		end
	end
	return points, false
end

local function echo_exposed(points, nx, ny, length, radius)
	local budget = points.budget
	for i = 1, #points do
		local p = points[i]
		local along = p.x * nx + p.y * ny
		if along >= -p.pad and along <= length + p.pad and math.abs(p.y * nx - p.x * ny) <= radius + p.pad then
			budget = budget - p.loss
			if budget <= 0 then return true end
		end
	end
	return false
end

function H.echo_line_blocked(me, own, q, now, mx, my, fx, fy, delay)
	local count, gap = H.echo_strikes(q)
	local pts = echo_reflect_points(me, nil, own, now, mx, my, delay, count, gap)
	return pts and echo_exposed(pts, fx, fy, H.positive_special(q, "katana_distance", 800),
		H.positive_special(q, "katana_radius", 200)) or false
end

function H.dodge_cost(ab, fallback)
	local cd = type(Ability.GetCooldownLength) == "function" and Ability.GetCooldownLength(ab)
	if type(cd) ~= "number" or cd <= 0 or cd > 180 then cd = fallback end
	return cd + (Ability.GetManaCost(ab) or 0) / 80
end

do
	local glimpse = "modifier_disruptor_glimpse"
	local mark = "modifier_kunkka_x_marks_the_spot"
	local samples, interval = 168, 0.028
	local min, max, abs = math.min, math.max, math.abs
	local empty = {}

	local function finite(n)
		return type(n) == "number" and n > -math.huge and n < math.huge
	end

	local function position(w, t)
		local later
		for i = 0, w.count - 1 do
			local a = w.path[(w.last - i - 1) % samples + 1]
			if abs(t - a.t) < 0.002 then return a.x, a.y, 0 end
			if t >= a.t then
				if not later or later.t - a.t > 0.16 or H.dist2d_xy(a.x, a.y, later.x, later.y) > 95 then return end
				local k = (t - a.t) / (later.t - a.t)
				local uncertainty = min(t - a.t, later.t - t) * 550
				local prior = i + 1 < w.count and w.path[(w.last - i - 2) % samples + 1]
				if prior and a.t > prior.t and a.t - prior.t < 0.16 then
					local h = (later.t - a.t) / (a.t - prior.t)
					local err = H.dist2d_xy(a.x + h * (a.x - prior.x), a.y + h * (a.y - prior.y), later.x, later.y)
					if err < 5 then uncertainty = min(uncertainty, 2 + err * 0.5) end
				end
				return a.x + k * (later.x - a.x), a.y + k * (later.y - a.y), uncertainty
			end
			later = a
		end
	end

	local function active_mod(w, tag)
		local m = NPC.GetModifier(w.me, tag)
		local expected = w[tag .. "_created"]
		if expected and (not m or Modifier.GetCreationTime(m) ~= expected) then
			local list = NPC.GetModifiers(w.me)
			for i = 1, list and #list or 0 do
				local candidate = list[i]
				if Modifier.GetName(candidate) == tag and Modifier.GetCreationTime(candidate) == expected then return candidate end
			end
			if not m or (Modifier.GetCreationTime(m) or 0) < expected then return nil end
		end
		local p = w[tag]
		if m and tag == glimpse and p and p.event then
			local stamp, expiry = Modifier.GetCreationTime(m), Modifier.GetDieTime(m)
			if finite(stamp) and abs(stamp-p.created)>0.14 and (not finite(expiry) or expiry<=0 or expiry-stamp>1.91) then return nil end
			if finite(stamp) and stamp < p.created - 0.18
				and (stamp + 1.90 < p.created or (finite(expiry) and expiry > 0 and expiry < p.created)) then return nil end
		end
		return m
	end

	function H.return_modifier(me, mod, tag, removed)
		if (tag ~= glimpse and tag ~= mark) or not cfg.dodge_return or not cfg.auto_dodge then return end
		local w = state.return_watch
		if not w or w.me ~= me then return end
		local at = Modifier.GetCreationTime(mod)
		if tag==glimpse and not removed and w.g_seen~=at then
			w.g_seen=at
			H.defense_log(GameRules.GetGameTime(),"SEEN","disruptor_glimpse","local_mark")
		end
		if not finite(at) then return end
		if removed then
			if w[tag .. "_created"] == at then w[tag .. "_created"] = nil end
			local p = w[tag]
			if p and (p.created == at or (p.event and abs(at-p.created)<0.12)) then w[tag] = nil end
			w[tag .. "_removed"] = at
		else
			local prev = w[tag .. "_created"]
			if not prev or at >= prev then w[tag .. "_created"] = at end
		end
		w.dirty = true
	end

	local function enemy_caster(me, src, x, y)
		local team = Entity.GetTeamNum(me)
		if src then return H.is_valid_enemy_hero(src, team, true) and src or nil end
		local enemies = Heroes.GetAll()
		local found
		for i=1,enemies and #enemies or 0 do
			local u = enemies[i]
			if H.is_valid_enemy_hero(u, team, true) then
				local fog, name = H.no_vision(u), NPC.GetUnitName(u)
				local a = NPC.GetAbility(u, "disruptor_glimpse")
				local known = a and Entity.IsAbility(a)
				if fog and name == "npc_dota_hero_rubick" and not known then return nil end
				if (known and (Ability.GetLevel(a) or 0) > 0) or (fog and name == "npc_dota_hero_disruptor") then
					local in_range = fog
					if not fog then
						local ux, uy = H.unit_xy(u)
						in_range = ux and H.dist2d_xy(x,y,ux,uy) <= 2550
					end
					if in_range then
						if found and found ~= u then return nil end
						found = u
					end
				end
			end
		end
		return found
	end

	local function charges(a)
		return type(Ability.GetCurrentCharges)=="function" and Ability.GetCurrentCharges(a) or 0
	end

	function H.return_order(me,src,a)
		local w=state.return_watch
		if not w or w.me~=me or not cfg.auto_dodge or not cfg.dodge_return or not Entity.IsAbility(a)
			or Ability.GetName(a)~="disruptor_glimpse" or not H.is_valid_enemy_hero(src,Entity.GetTeamNum(me),false)
			or NPC.GetAbility(src,"disruptor_glimpse")~=a then return end
		local now, cd, n=GameRules.GetGameTime(),Ability.GetCooldown(a) or 0,charges(a)
		if cd>0.05 and n<=0 then return end
		w.cast={at=now,a=a,owner=src,charges=n,mana=NPC.GetMana(src),cd=cd}
		H.defense_log(now,"SEEN","disruptor_glimpse","target_order")
	end

	local function confirm_order(w,me,now)
		local c=w.cast
		if not c then return end
		if w.pending or w[glimpse] then w.cast=nil return end
		if now>c.at+0.95 then
			w.cast=nil
			H.defense_log(now,"SKIP","disruptor_glimpse","order_unconfirmed")
			return
		end
		if now<c.at or not Entity.IsAbility(c.a)
			or not H.is_valid_enemy_hero(c.owner,Entity.GetTeamNum(me),false) then w.cast=nil return end
		if H.is_ab_in_phase(c.a) then
			if type(Ability.GetCastStartTime)=="function" then c.when=Ability.GetCastStartTime(c.a) end
			c.phase=now
			return
		end
		local paid=(Ability.GetCooldown(c.a) or 0)>c.cd+0.12 or charges(c.a)<c.charges
		if not paid and c.phase and now-c.phase<0.09 then
			local cost=Ability.GetManaCost(c.a)
			paid=cost and cost>0 and c.mana and c.mana-(NPC.GetMana(c.owner) or c.mana)>=cost*0.8
		end
		if not paid then return end
		w.cast=nil
		if NPC.IsLinkensProtected(me) or NPC.HasState(me,Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) then return end
		local at=finite(c.when) and c.when>=c.at and c.when<=now and now-c.when<0.10 and c.when or now
		H.return_event({target=me,source=c.owner,ability=c.a,observed_at=at,how="target_confirmed"},false)
	end

	function H.return_thinker(me,unit,mod,now)
		local w=state.return_watch
		if not w or w.me~=me or w.pending or not cfg.auto_dodge or not cfg.dodge_return
			or not Entity.IsNPC(unit) or Entity.IsHero(unit) or NPC.GetUnitName(unit)~="npc_dota_thinker" then return end
		local src=Modifier.GetCaster(mod)
		if not H.is_valid_enemy_hero(src,Entity.GetTeamNum(me),true) then return end
		local at=Modifier.GetCreationTime(mod)
		if not finite(at) or at>now+0.04 or now-at>0.25 then return end
		at=min(now,at)
		local tx,ty=H.unit_xy(unit)
		local hx,hy=position(w,at-4)
		local mx,my=position(w,at)
		if not mx then mx,my=H.unit_xy(me) end
		if not hx or not tx or not mx or H.dist2d_xy(hx,hy,tx,ty)>70 then return end
		local friends=Heroes.InRadius(Vector(mx,my,0),160,Entity.GetTeamNum(me),Enum.TeamType.TEAM_FRIEND,false,true)
		for i=1,friends and #friends or 0 do
			if friends[i]~=me and Entity.IsAlive(friends[i]) then return end
		end
		local die=Modifier.GetDieTime(mod)
		local expected=min(1.8,H.dist2d_xy(mx,my,tx,ty)/600)
		if finite(die) and die>at and die-at<=1.87 and abs(die-at-expected)>0.105 then return end
		H.return_event({target=me,source=src,sourceLoc=Vector(mx,my,0),targetLoc=Vector(tx,ty,0),
			observed_at=at,expireTime=at+expected,name="disruptor_glimpse_travel",how="thinker"},false)
	end

	function H.return_sound(data)
		local w=state.return_watch
		if not w or not data or data.source~=w.me or type(data.name)~="string"
			or data.name:lower()~="hero_disruptor.glimpse.target" then return end
		H.return_event({entity=w.me,name="disruptor_glimpse_targetstart",how="target_sound"},true)
	end

	function H.return_event(data, particle)
		local w = state.return_watch
		if not w or not data or data.isAttack or not cfg.dodge_return or not cfg.auto_dodge then return end
		local me = w.me
		local raw = data.fullName
		if not raw or raw == "" then raw = data.name end
		if not data.ability and (type(raw) ~= "string" or not raw:find("glimpse",1,true)) then return end
		local file = H.dodge_file(raw)
		local named = file == "disruptor_glimpse_travel" or file == "disruptor_glimpse_targetstart"
		local spell = not particle and data.ability
		if not named and not (spell and Entity.IsAbility(spell) and Ability.GetName(spell) == "disruptor_glimpse") then return end
		if particle and data.entity ~= me and data.entityForModifiers ~= me then
			local id = Entity.GetIndex(me)
			if not id or id<=0 or (data.entity_id~=id and data.entity_for_modifiers_id~=id) then
				if data.index and file=="disruptor_glimpse_targetstart" and not (data.entity and Entity.IsEntity(data.entity) and Entity.IsHero(data.entity) and Entity.GetTeamNum(data.entity)==Entity.GetTeamNum(me)) then
					local pending = w.wait_attachment or {}
					w.wait_attachment = pending
					pending[data.index] = pending[data.index] or GameRules.GetGameTime()
				end
				return
			end
		end
		local dummy = data.target and data.target ~= me and data.target
		if dummy and (particle or file ~= "disruptor_glimpse_travel" or not Entity.IsEntity(dummy)
			or not Entity.IsNPC(dummy) or Entity.IsHero(dummy) or NPC.GetUnitName(dummy) ~= "npc_dota_thinker"
			or Entity.GetTeamNum(dummy) == Entity.GetTeamNum(me)) then return end
		local now = GameRules.GetGameTime()
		local prior = w[glimpse]
		local id, tick = data.handle, data.launchTick or data.launch_tick
		local expires = data.maxImpactTime
		if not finite(expires) or expires <= 0 or expires > now + 1.90 then expires = data.expireTime end
		if w.pending or (w.launched and id and id == w.launched.id and tick == w.launched.tick and now < w.launched.until_at)
			or (prior and (prior.sent or not prior.event or not finite(expires) or (prior.timed and data.how~="thinker") or abs(prior.created-now)>0.30))
			or (not prior and w.last_event and now < w.last_event + 0.30) then return end
		local launch, anchored = now, false
		if particle and data.attached_at and now>=data.attached_at and now-data.attached_at<0.16 then launch=data.attached_at end
		if finite(data.observed_at) and data.observed_at<=now and now-data.observed_at<0.3 then launch,anchored=data.observed_at,true end
		if finite(tick) and tick > 0 and GlobalVars and type(GlobalVars.GetServerTick)=="function" then
			local srv = GlobalVars.GetServerTick()
			local step = type(GlobalVars.GetIntervalPerTick)=="function" and GlobalVars.GetIntervalPerTick()
			if not finite(step) or step < 0.005 or step > 0.05 then step = 1/30 end
			local dt = finite(srv) and (srv - tick)*step
			if dt and dt >= 0 and dt <= 0.36 then launch, anchored = now - dt, true end
		end
		local removed = w[glimpse .. "_removed"]
		if anchored and removed and launch <= removed+0.016 then return end
		if finite(expires) and expires > launch-0.8 and expires <= now and expires > 0 then return end
		local x,y = position(w,launch)
		if not x then x,y = H.unit_xy(me) end
		local tx,ty,err = position(w,launch-4)
		local start,dest = data.sourceLoc, data.targetLoc or data.target_loc
		if not x or not y then return end
		local self_launch=data.source==me and data.target~=me
		local sender=data.source
		if self_launch then
			sender=spell and Entity.IsAbility(spell) and type(Ability.GetOwner)=="function" and Ability.GetOwner(spell) or nil
			if sender==me then sender=nil end
		end
		local status=not particle and named and file=="disruptor_glimpse_travel" and not start and dest
			and finite(dest.x) and finite(dest.y) and tx and H.dist2d_xy(tx,ty,dest.x,dest.y)<=44
			and (self_launch or dummy and H.is_valid_enemy_hero(sender,Entity.GetTeamNum(me),true))
		if status then
			local speed=data.moveSpeed or data.original_move_speed
			local dist=H.dist2d_xy(x,y,dest.x,dest.y)
			local dt=min(1.8,dist/600)
			local flight=finite(speed) and speed>0 and abs(dist/speed-dt)<0.065
			local clock=finite(expires) and expires>now and abs(expires-launch-dt)<0.07
			if not clock and not flight then return end
			if dummy then
				local dx,dy=H.unit_xy(dummy)
				if not dx or H.dist2d_xy(dx,dy,dest.x,dest.y)>60 then return end
			end
			start=Vector(x,y,0)
		end
		local at_me = start and finite(start.x) and finite(start.y) and H.dist2d_xy(x,y,start.x,start.y) <= 40
		local exact = at_me and dest and finite(dest.x) and finite(dest.y)
		if not particle and data.target ~= me and (not named or not exact or not tx or H.dist2d_xy(tx,ty,dest.x,dest.y)>50) then return end
		local strong = exact and named and finite(expires) and expires > now and anchored
			and abs(expires-launch-min(1.8,H.dist2d_xy(start.x,start.y,dest.x,dest.y)/600)) < 0.035
		if not particle and data.target ~= me then
			if dummy and not status and (not strong or H.dist2d_xy(start.x,start.y,x,y)>20 or H.dist2d_xy(tx,ty,dest.x,dest.y)>20) then return end
			local friends=Heroes.InRadius(start,125,Entity.GetTeamNum(me),Enum.TeamType.TEAM_FRIEND,false,true)
			for i=1,friends and #friends or 0 do
				if friends[i]~=me and Entity.IsAlive(friends[i]) then return end
			end
		end
		if exact and data.target == me and (strong or not tx or H.dist2d_xy(tx,ty,dest.x,dest.y) <= 40)
			and (dest.x ~= 0 or dest.y ~= 0 or (tx and ty) or finite(expires)) then
			x,y,tx,ty,err = start.x,start.y,dest.x,dest.y,0
		end
		if not tx then
			H.defense_log(now,"SKIP","disruptor_glimpse","no_path")
			return
		end
		local src = enemy_caster(me, sender, x, y)
		if not src then
			H.defense_log(now,"SKIP","disruptor_glimpse","caster_unclear")
			return
		end
		local d = H.dist2d_xy(x, y, tx, ty)
		local delta = min(1.8, d / 600)
		local speed = data.moveSpeed or data.movespeed
		if not finite(speed) or speed <= 0 then speed = data.original_move_speed end
		local how = data.how or (status and "victim_projectile" or particle and "particle" or "projectile")
		local timed = finite(expires) and expires > now and abs(expires-launch-delta) <= 0.055
		if timed then
			delta, how = expires-launch, how .. "_timed"
		elseif exact and finite(speed) and speed > 0 and H.dist2d_xy(tx,ty,dest.x,dest.y) <= 34
			and H.dist2d_xy(x,y,start.x,start.y) <= 34 and abs(H.dist2d_xy(start.x,start.y,dest.x,dest.y)/speed - delta) < 0.04 then
			delta, how = H.dist2d_xy(start.x,start.y,dest.x,dest.y)/speed, how .. "_flight"
		elseif d-err<1080 and err>12 then
			H.defense_log(now,"SKIP","disruptor_glimpse","uncertain_path",delta)
			return
		end
		local due = launch + delta
		if delta<0.15 or delta>1.86 or due<=now then
			H.defense_log(now,"SKIP","disruptor_glimpse","short_or_expired",due-now)
			return
		end
		if (prior and (not timed or prior.source ~= src or abs(prior.created-launch)>0.16)) then return end
		w.last_event = now
		if id then w.launched = {id=id, tick=tick, until_at=due+0.20} end
		w[glimpse] = {event=true, source=src, name="disruptor_glimpse", tag=glimpse,
			x=tx, y=ty, due=due, how=how, created=launch, timed=timed}
		H.defense_log(now,"SEEN","disruptor_glimpse",how,due-now)
	end

	local function track(w, tag, is_x, me, now)
		local prev = w[tag]
		local mod = active_mod(w, tag)
		if not mod then
			if prev and prev.event and prev.due > now then return prev end
			return nil
		end
		local created = Modifier.GetCreationTime(mod)
		if not finite(created) or created <= 0 or created > now+0.04 or now - created > (is_x and 3.10 or 1.90) then
			return prev and prev.event and prev.due>now and prev or nil
		end
		if w[tag .. "_removed"] == created then return nil end
		if prev and prev.created == created and not prev.event then return prev end
		local source = Modifier.GetCaster(mod)
		local paired = not is_x and prev and prev.event and prev.due > now and abs(prev.created-created) < 0.12
		if paired and not source then source = prev.source end
		if not H.is_valid_enemy_hero(source, Entity.GetTeamNum(me), true) then return nil end
		local team = Entity.GetTeamNum(source)
		if team ~= Enum.TeamNum.TEAM_RADIANT and team ~= Enum.TeamNum.TEAM_DIRE then return nil end
		if paired and source == prev.source then
			local expire = Modifier.GetDieTime(mod)
			if not finite(expire) or expire <= 0 or abs(prev.due-expire) <= 0.04 then
				prev.event, prev.paired, prev.created = nil, true, created
				if finite(expire) and expire > 0 then prev.due,prev.how = expire,"expiry" end
				return prev
			end
		end
		local x, y, error_now = position(w, created)
		if not x and now - created <= 0.035 then
			x, y = H.unit_xy(me)
			error_now = (now - created) * 550
		end
		if not x then return nil end
		local die, how = Modifier.GetDieTime(mod), "expiry"
		if not finite(die) or die <= 0 then
			local duration = type(Modifier.GetDuration) == "function" and Modifier.GetDuration(mod)
			if finite(duration) and duration > 0 then die, how = created + duration, "duration"
			else die = nil end
		end
		if is_x then
			if not die then
				local a = type(Modifier.GetAbility) == "function" and Modifier.GetAbility(mod)
				if not a and not H.no_vision(source) then a = NPC.GetAbility(source, "kunkka_x_marks_the_spot") end
				if not a or not Entity.IsAbility(a) or Ability.GetName(a) ~= "kunkka_x_marks_the_spot" then return nil end
				local duration = Ability.GetLevelSpecialValueFor(a, "duration", -1)
				if not finite(duration) or duration <= 0 then return nil end
				die, how = created + duration, "special"
			end
		else
			local tx, ty, error_old = position(w, created - 4)
			if not tx then return nil end
			local distance = H.dist2d_xy(x, y, tx, ty)
			local due = created + min(1.8, distance / 600)
			if die then
				if abs(die - due)>0.13 then
					if paired and prev.source==source and (die-created>1.90 or prev.timed) then return prev end
					return nil
				end
			else
				local error_sum = error_now + error_old
				if distance - error_sum < 1080 and error_sum > 12 then return nil end
				die, how = due, "history"
			end
			x, y = tx, ty
		end
		if die <= now or die - created > (is_x and 3.06 or 1.86) then return nil end
		if not is_x then H.defense_log(now, "SEEN", "disruptor_glimpse", how, die - now) end
		return { created = created, due = die, x = x, y = y, source = source, how = how,
			sent = prev and prev.sent and abs(prev.created - created) < 0.20 or nil,
			name = is_x and "kunkka_x_marks_the_spot" or "disruptor_glimpse", tag = tag }
	end

	local function outcome(w, me, now)
		local p = w.pending
		local x, y = H.unit_xy(me)
		if x and y and now >= p.due - 0.09 and H.dist2d_xy(x, y, p.x, p.y) <= 135 then p.returned = true end
		local check = p.check or p.due + 0.17
		if now < check then return end
		w.pending = nil
		local status = "unknown"
		local spent=Entity.IsAbility(p.q) and (Ability.GetCooldown(p.q) or 0)>0.05
		if not spent then status="unconfirmed" end
		if x and y and now<=check+0.19 then
			if H.dist2d_xy(x,y,p.x,p.y)<=170 then status=spent and "at_return" or "unconfirmed_at_return"
			elseif H.dist2d_xy(x,y,p.ex,p.ey)<=155 then
				if p.returned then status="restored"
				elseif spent then status=p.check and "near_tree" or "near_echo" end
			end
		end
		H.defense_log(now,"CHECK",p.name,status .. "_" .. p.how)
		H.trace("return_dodge", p.name, "CHECK", status .. "_" .. p.how, now)
	end

	function H.return_observe(me, now)
		if not cfg.dodge_return or not cfg.auto_dodge then
			state.return_watch = nil
			return
		end
		local w = state.return_watch
		if not w or w.me ~= me or now < w.at or now - w.at > 0.35 then
			w = { me = me, path = {}, count = 0, last = 0, at = now - 1 }
			state.return_watch = w
		end
		if w.wait_attachment then
			for id, at in pairs(w.wait_attachment) do
				if now < at or now - at >= 0.16 then w.wait_attachment[id] = nil end
			end
			if not next(w.wait_attachment) then w.wait_attachment = nil end
		end
		if w.pending then outcome(w, me, now) end
		if w.cast then confirm_order(w,me,now) end
		local update = now-w.at>=interval
		if update then
			local x,y=H.unit_xy(me)
			if not finite(x) or not finite(y) then state.return_watch=nil return end
			w.last, w.at, w.count = w.last % samples + 1, now, min(samples, w.count + 1)
			local a = w.path[w.last] or {}
			a.x, a.y, a.t = x, y, now
			w.path[w.last] = a
		end
		if not w.dirty and w.scan and now-w.scan<0.09 then return end
		w.dirty,w.scan=nil,now
		local old = w[glimpse]
		w[mark] = track(w, mark, true, me, now)
		w[glimpse] = track(w, glimpse, false, me, now)
		if old and not old.sent and old ~= w[glimpse] and not w[glimpse] then
			H.defense_log(now, "SKIP", old.name, old.reason or (now < old.due and "removed" or "blocked"), old.due-now)
		end
	end

	local function deadline(p, now)
		if p.tag ~= mark or H.no_vision(p.source) then return p.due end
		local ret = NPC.GetAbility(p.source, "kunkka_return")
		if not H.is_ab_in_phase(ret) then return p.due end
		local time = type(Ability.GetCastStartTime) == "function" and Ability.GetCastStartTime(ret)
		local cp = Ability.GetCastPoint(ret, true)
		if not finite(time) or not finite(cp) or cp <= 0 or time <= now or time - now > cp + 0.02 then return nil end
		return min(p.due, time), time
	end

	local function no_extra_danger(own,landing,here,was)
		if landing<=min(here,was) then return true end
		if own.hp_pct<55 then return false end
		return landing<=1 or landing<=here and landing<=2 and own.hp_pct>=75
	end

	local function route(me, p, q, own, now, delay)
		local x, y, z = H.unit_xy(me)
		local rot = Entity.GetRotation(me)
		local f = rot and rot:GetForward()
		if not x or not y or not f or not finite(f.x) or not finite(f.y) then return end
		local norm = math.sqrt(f.x * f.x + f.y * f.y)
		if norm < 0.1 then return end
		local fx, fy = f.x / norm, f.y / norm
		local dash = H.positive_special(q, "travel_distance", 250)
		local ex, ey = x + fx * dash, y + fy * dash
		local diff = H.dist2d_xy(x, y, p.x, p.y)
		local after = H.dist2d_xy(ex, ey, p.x, p.y)
		if p.tag == mark then
			if diff < dash + 175 or after < diff - 40 then return end
		elseif diff < 300 or after < 245 or after < diff - 40 then return end
		if not GridNav or type(GridNav.IsTraversable) ~= "function" or not GridNav.IsTraversable(Vector(ex, ey, z or 0)) then return end
		if H.is_segment_in_danger_zone(me, x, y, ex, ey, now, 48, "echo") then return end
		local danger, maybe = H.dodge_other_areas(empty, ex, ey, now)
		if danger or maybe then return end
		local dst = H.count_capable_threats_at(me, ex, ey, z, 750)
		local here = H.count_capable_threats_at(me,x,y,z,750)
		local old = H.count_capable_threats_at(me, p.x, p.y, z, 850)
		if p.tag==glimpse then
			if not no_extra_danger(own,dst,here,old) or not H.dodge_safe_corridor(me,empty,now,x,y,ex,ey,z,nil) then return end
		elseif dst>here or (not H.is_pos_in_danger_zone(me,p.x,p.y,now,36) and old<=dst) then return end
		if H.dodge_user_busy(me, now,ex,ey,p.tag==glimpse and "return") or not H.retreat_direction(x,y,ex,ey) then return end
		if H.echo_line_blocked(me, own, q, now, x, y, fx, fy, delay) then return end
		return ex, ey
	end

	local function return_tree(me, own, p, now, claw, rem, ping)
		local x,y,z = H.unit_xy(me)
		if not x or not y or not GridNav or not GridNav.IsTraversable or not Tree or not Tree.IsActive
			or type(NPC.GetTimeToFacePosition) ~= "function" then return end
		local turning=type(NPC.IsTurning)=="function" and NPC.IsTurning(me)
		local original = H.dist2d_xy(x,y,p.x,p.y)
		if original < 300 then return end
		local range = H.eff_cast_range(me,claw)
		if range < 280 then return end
		local mp = Vector(x,y,z or 0)
		local trees = Trees and Trees.InRadius and Trees.InRadius(mp,range-15,true) or empty
		local temps = TempTrees and TempTrees.InRadius and TempTrees.InRadius(mp,range-15) or empty
		if #trees + #temps == 0 then return end
		local proj = H.positive_special(claw,"projectile_speed",3000)
		local pull = H.positive_special(claw,"grapple_speed",1800)
		local max_break = H.positive_special(claw,"max_distance_break",2000)
		local cp = Ability.GetCastPoint(claw,true) or 0
		local here = H.count_capable_threats_at(me,x,y,z,750)
		local out = NetChannel and type(NetChannel.GetAvgLatency) == "function" and NetChannel.GetAvgLatency(Enum.Flow.FLOW_OUTGOING)
		local flight_floor = not turning and not NPC.IsRunning(me) and ping <= 0.12 and finite(out) and out <= ping
			and max(0, min(0.045, out - 0.017)) or 0
		local before = H.count_capable_threats_at(me,p.x,p.y,z,850)
		local best, value, best_pos, wait, check
		for i=1,#trees+#temps do
			local t = trees[i] or temps[i-#trees]
			if t and Entity.IsEntity(t) and Tree.IsActive(t) then
				local tx,ty,tz = H.unit_xy(t)
				if tx and ty then
					local d, back = H.dist2d_xy(x,y,tx,ty), H.dist2d_xy(p.x,p.y,tx,ty)
					if d > 260 and d <= range - 15 and back < max_break - 60 and back > max(265, original - 90)
						and not H.dodge_user_busy(me, now, tx, ty,"return") and H.retreat_direction(x,y,tx,ty) then
						local pos = Vector(tx,ty,tz or z or 0)
						local turn = NPC.GetTimeToFacePosition(me,pos)
						if finite(turn) and turn >= 0 and turn < 0.32 then
							local launch = turn + cp + ping
							local latest = max(0,turn-0.017) + cp + flight_floor + (d-18)/proj - 0.024
							local earliest = launch + 0.024
							local score = d + abs((rem - (earliest+latest)*0.5)) * 300 + 50*turn
							if (not turning or (turn<0.16 and ping<=0.08 and rem>=earliest+0.032 and rem<=latest-0.032)) and latest >= earliest + 0.034 and rem >= earliest and (not best or score < value)
								and GridNav.IsTraversable(Vector(tx+(p.x-tx)*75/back,ty+(p.y-ty)*75/back,tz or 0))
								and no_extra_danger(own,H.count_capable_threats_at(me,tx,ty,tz,750),here,before)
								and not H.is_segment_in_danger_zone(me,x,y,tx,ty,now,48,"claw")
								and H.dodge_safe_corridor(me,empty,now,p.x,p.y,tx,ty,tz,nil)
								and not H.crossing_line(empty,now,p.x,p.y,rem,(tx-p.x)*pull/back,(ty-p.y)*pull/back,back/pull) then
								best, value, best_pos, wait = t,score,pos,rem > latest
								check = now + launch + d/proj + back/pull + 0.095
							end
						end
					end
				end
			end
		end
		return best,best_pos,wait,check
	end

	local function verify_clock(w, p, due, manual)
		local m = active_mod(w, p.tag)
		if not m and p.event then return due end
		if not m then return end
		local caster = Modifier.GetCaster(m)
		if caster ~= p.source and not ((p.paired or p.event) and not caster) then return end
		local stamp = Modifier.GetCreationTime(m)
		if stamp ~= p.created and not (p.event and finite(stamp) and abs(stamp-p.created) < 0.12) then return end
		local latest = Modifier.GetDieTime(m)
		if not finite(latest) or latest <= 0 then
			if p.how == "expiry" then return end
			local duration = type(Modifier.GetDuration) == "function" and Modifier.GetDuration(m)
			if finite(duration) and duration > 0 then latest = p.created + duration
			elseif p.how == "duration" then return end
		end
		if finite(latest) and latest > 0 then
			if abs(latest - p.due) > 0.035 then return end
			return manual and min(latest, manual) or latest
		end
		return due
	end

	function H.try_return_dodge(me, now, own, threat)
		local w = state.return_watch
		if not w or w.me ~= me or w.pending or (w[mark] and w[glimpse]) then return false end
		local p = w[mark] or w[glimpse]
		if not p or p.sent or now >= p.due or state.expected_stance then return false end
		local due, manual = deadline(p, now)
		if not due or due <= now then return false end
		local rem, ping = due - now, H.get_ping()
		if rem > 0.63 + ping or rem <= ping + 0.01 or ping > 0.18 then return false end
		if threat and (p.tag ~= glimpse or (threat.edge or threat.rem) <= rem + 0.32) then return false end
		p.reason = "busy"
		if now<(state.tick_cache.manual_guard or 0) then p.reason="manual_stop_or_cast" return false end
		if own.silenced or own.rooted or own.ruptured or own.coiled or own.invis or own.silver_edge_ready
			or now < (state.invis_guard_until or 0) or H.is_umbrella_lh_busy()
			or now < (state.cast_lock_until or 0) or now < (state.dodge_move_until or 0)
			or not H.is_valid_enemy_hero(p.source, Entity.GetTeamNum(me), true)
			or H.is_any_kez_cast_phase(me) or H.is_ab_in_phase(state.ab.claw) or H.defense_busy(me, now)
			or H.save_order_blocked(me) or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
			or NPC.HasModifier(me, p.tag == mark and glimpse or mark)
			or (NPC.HasModifier(me, "modifier_ringmaster_wheel_debuff") and NPC.HasModifier(me, "modifier_ringmaster_wheel_mesmerize_facing"))
			or NPC.HasModifier(me, "modifier_ringmaster_wheel_mesmerize_pull") then return false end
		due = verify_clock(w, p, due, manual)
		if not due or due <= now then p.reason="timer_changed" return false end
		rem = due - now
		if own.debuff_immune and own.bkb_rem >= rem then p.reason="already_immune" return false end
		local q, claw = state.ab.echo, state.ab.claw
		local kat = state.stance == "katana"
		local function ready(a)
			if kat then return H.ab_ready(a,own.mana,now) end
			return H.ab_off_cd(a,own.mana) and now>=(state.orders.sent[a] or 0)
				and now>=(state.orders.observed_cast[a] or 0)
		end
		local can_q=H.ab_enabled_in_ui("kez_echo_slash") and ready(q)
		local can_w=p.tag==glimpse and cfg.dodge_return_tree and H.ab_enabled_in_ui("kez_grappling_claw") and ready(claw)
		if not can_q and not can_w then p.reason="Q_W_unavailable" return false end
		local cp = can_q and Ability.GetCastPoint(q,true) or 0
		local delay = cp + ping
		local margin = rem - delay
		can_q = can_q and cp > 0 and margin >= 0.018 and margin <= 0.33
			and not (type(NPC.IsTurning)=="function" and NPC.IsTurning(me))
		local swap = max(0.08, ping+0.055)
		if not kat and (p.tag ~= glimpse or state.stance ~= "sai" or not H.ab_ready(state.ab.switch,0,now)) then
			p.reason = "no_katana"
			return false
		end
		local ex,ey
		if can_q and (kat or margin >= swap + 0.035) then ex,ey = route(me,p,q,own,now,delay) end
		local tree, pos, wait, check
		if can_w and (not ex or H.dodge_cost(claw,7) < H.dodge_cost(q,12)) then
			tree,pos,wait,check = return_tree(me,own,p,now,claw,rem-(kat and 0 or swap),ping)
		end
		if not tree and not ex then p.reason = "no_safe_window" return false end
		if next(state.incoming) and H.protect_before_echo(me, own, now, tree and max(rem, (check or due) - now) or min(rem,delay), ping) then return true end
		local gap = (state.orders.next_order_at or 0) - now
		if gap > 0 and not (state.orders.last_action == "move" and gap <= 0.025) then
			p.reason="order_gap"
			return false
		end
		if not kat then
			local st = H.want_stance(me,"katana",now)
			return st == "swapped" or st == "wait"
		end
		local chosen = q
		if tree then
			if wait then p.reason="wait_W" return true end
			if not H.issue_cast_tree(me,claw,tree,pos,now,"return_glimpse_tree_"..p.how) then return false end
			chosen, ex, ey = claw, pos.x, pos.y
			state.claw_flight_until = max(state.claw_flight_until or 0, check)
		else
			if margin > 0.072 then p.reason="wait_Q" return true end
			if not H.issue_cast_no_target(me,q,now,false,"return_"..p.name.."_"..p.how) then return false end
		end
		p.sent = true
		if cfg.debug_trace and p.tag==glimpse then
			H.defense_log(now,"COMMIT",p.name,string.format("%s via=%s distance=%.0f",tree and "W" or "Q",p.how,H.dist2d_xy(ex,ey,p.x,p.y)),rem)
		end
		w.pending = { name=p.name, due=due, q=chosen, x=p.x, y=p.y, ex=ex, ey=ey, how=p.how, check=check }
		state.dodge_last_at = now
		state.dodge_save_grace_until = max(state.dodge_save_grace_until or 0, due + 0.09)
		return true
	end
end

local ECHO_OFFSETS = { 0, 0.5, -0.5, 1, -1 }

function H.echo_slash_check(me, enemy, enemy_info, self_info, now)
	local out = { in_range = false, aligned = false, safe = true, pred_pos = nil, turn_pos = nil, dash_end = nil, angle = 0, dist = 9999 }
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return out end
	local echo = state.ab.echo
	local delay = cast_time_or(echo, 0.20) + H.get_ping()
	local dash = H.positive_special(echo, "travel_distance", 250)
	local length = H.positive_special(echo, "katana_distance", 800)
	local radius = H.positive_special(echo, "katana_radius", 200)
	local pred = H.predict_pos(enemy, delay, now)
	if not pred then return out end
	out.pred_pos = pred
	local dx = pred.x - mx
	local dy = pred.y - my
	local dist = math.sqrt(dx * dx + dy * dy)
	out.dist = dist
	local rot = Entity.GetRotation(me)
	local fwd = rot and type(rot.GetForward) == "function" and rot:GetForward() or nil
	local fx, fy = fwd and fwd.x or 1, fwd and fwd.y or 0
	local fl = math.sqrt(fx * fx + fy * fy)
	if fl < 0.01 then fx, fy = 1, 0 else fx, fy = fx / fl, fy / fl end
	local nx, ny = fx, fy
	out.in_range = dist <= length - 30
	out.aligned = true
	if dist >= 1 then
		nx, ny = dx / dist, dy / dist
		out.turn_pos = Vector(mx + nx * 90, my + ny * 90, mz or 0)
		out.angle = NPC.FindRotationAngle(me, pred) or 0
		out.aligned = out.angle <= 0.30 and dx * fx + dy * fy >= 0 and math.abs(dy * fx - dx * fy) <= radius
	end
	out.dash_end = Vector(mx + nx * dash, my + ny * dash, mz or 0)
	if cfg.rupture_safe and self_info and (self_info.ruptured or self_info.coiled) then
		out.safe = false
	end
	if H.is_segment_in_danger_zone(me, mx, my, out.dash_end.x, out.dash_end.y, now, 24, "echo")
		or (out.aligned and dist >= 1 and H.is_segment_in_danger_zone(me, mx, my, mx + dash * fx, my + dash * fy, now, 24, "echo")) then
		out.safe = false
	end
	if out.in_range and out.safe and cfg.bm_safe and enemy_info and self_info then
		local count, gap = H.echo_strikes(echo)
		if not H.reflect_at(self_info, math.huge, delay + (count - 1) * gap, false) then return out end
		local loss = 0
		if enemy_info.blade_mail then
			for i = 1, count do
				local eta = delay + (i - 1) * gap
				if H.reflect_at(self_info, enemy_info.bm_rem or math.huge, eta, false) then
					loss = loss + H.mail_cost(me, enemy, self_info, eta)
					if loss >= self_info.hp + H.physical_barrier(me) then out.safe = false; return out end
				end
			end
		end
		local points, primary = echo_reflect_points(me, enemy, self_info, now, mx, my, delay, count, gap, loss)
		if primary then out.safe = false; return out end
		local ax, ay = out.aligned and fx or nx, out.aligned and fy or ny
		if not points or not echo_exposed(points, ax, ay, length, radius) then return out end

		out.safe = false
		if dist < 1 or self_info.rooted or enemy_info.ethereal or enemy_info.invuln or enemy_info.out_of_game
			or enemy_info.is_channeling or NPC.IsRunning(enemy) then return out end
		local edge = math.min(0.28, 0.8 * radius / dist)
		for i = 1, #ECHO_OFFSETS do
			local s = ECHO_OFFSETS[i] * edge
			local c = math.sqrt(1 - s * s)
			local tx, ty = nx * c - ny * s, ny * c + nx * s
			if not echo_exposed(points, tx, ty, length, radius)
				and not H.is_segment_in_danger_zone(me, mx, my, mx + tx * dash, my + ty * dash, now, 24, "echo") then
				out.safe, out.aligned = true, false
				out.turn_pos = Vector(mx + tx * 90, my + ty * 90, mz or 0)
				out.dash_end = Vector(mx + tx * dash, my + ty * dash, mz or 0)
				break
			end
		end
	end
	return out
end
end

function H.raptor_cast_time()
	return cast_time_or(state.ab.raptor, 1.0)
end

local RAPTOR_ETHEREAL = {
	modifier_item_ghost_state = true,
	modifier_ghost_state = true,
	modifier_item_ethereal_blade_ethereal = true,
	modifier_pugna_decrepify = true,
	modifier_necrolyte_sadist_active = true,
	modifier_necrolyte_ghost_shroud_active = true,
	modifier_muerta_pierce_the_veil_buff = true,
}

function H.banish_cast_ready(me, ab_name, rem, dist, ping)
	if rem <= 0 then return false end
	local lead = ping + 0.035
	if ab_name == "kez_echo_slash" then
		local echo = state.ab.echo
		return rem <= (cast_time_or(echo, 0.20) + lead) and dist <= (H.positive_special(echo, "katana_distance", 800) - 30)
	elseif ab_name == "kez_talon_toss" then
		local toss = state.ab.toss
		local t = cast_time_or(toss, 0.20) + dist / H.positive_special(toss, "speed", 2000)
		local range = toss and Entity.IsAbility(toss) and H.eff_cast_range(me, toss) or 950
		return rem <= (t + lead) and rem >= (t - 0.14) and dist <= range
	elseif ab_name == "kez_ravens_veil" then
		local veil = state.ab.veil
		local t = cast_time_or(veil, 0.30) + dist / H.positive_special(veil, "blast_speed", 1500)
		return rem <= (t + lead) and rem >= (t - 0.18) and dist <= (H.positive_special(veil, "blast_radius", 1500) - 50)
	elseif ab_name == "kez_raptor_dance" then
		local rad = H.raptor_radius(me)
		local t = H.raptor_cast_time()
		return rem <= (t + lead) and rem >= (t - 0.22) and dist <= (rad - 30)
	end
	return false
end

function H.raptor_radius(me)
	local r = 425
	local ab = state.ab.raptor
	if ab and Entity.IsAbility(ab) and (Ability.GetLevel(ab) or 0) > 0 then
		local v = Ability.GetLevelSpecialValueFor(ab, "radius", -1)
		if v and v > 200 then
			r = v
		end
	end
	if H.talent_learned(state.ab.t_raptor_rad) and r < 470 then
		r = r + 50
	end
	return r
end

function H.face_time(me, enemy)
	if type(NPC.GetTimeToFacePosition) ~= "function" then return 0 end
	local p = Entity.GetAbsOrigin(enemy)
	if not p then return 0 end
	return math.max(0, NPC.GetTimeToFacePosition(me, p) or 0)
end

function H.hit_eta(me, enemy, own, dist, now, ping, approach)
	local same = state.attack_target == enemy
	if same and state.attack_swing_started and now < (state.attack_swing_point_at or 0) then
		return state.attack_swing_point_at - now, true, H.ordinary_reach(me, own, enemy)
	end
	local pending = same and now < (state.pending_atk_until or 0)
	if pending then ping = math.max(0, ping - (now - (state.attack_order_at or now))) end
	local reach = H.ordinary_reach(me, own, enemy)
	local ready = math.max(state.attack_ready_at or 0, state.attack_impact_ready_at or 0)
	local eta = math.max(0, ready - now) + ping + H.face_time(me, enemy) + H.real_attack_point(me)
	if dist > reach then
		if own.rooted or (cfg.rupture_safe and (own.ruptured or own.coiled)) then return math.huge, false, reach end
		local gap = dist - reach
		local rush = own.falcon_rush_rem or 0
		if rush > 0 and not own.coiled and dist <= H.positive_special(state.ab.falcon, "rush_range", 525) then
			local t = eta + gap / H.positive_special(state.ab.falcon, "rush_speed", 850)
			if rush > t then return t, pending, dist end
		end
		if gap > 55 and not approach then return math.huge, false, reach end
		eta = eta + gap / math.max(1, NPC.GetMoveSpeed(me) or 0)
		reach = dist
	end
	return eta, pending, reach
end

function H.toss_contact(x, y, enemy, now, launch, speed, immobile)
	local ex, ey = H.unit_xy(enemy)
	if not ex or not x or speed <= 0 then return now end
	local flight = launch + H.dist2d_xy(x, y, ex, ey) / speed
	if flight <= now or not NPC.IsRunning(enemy) then return flight end
	local vx, vy = H.predicted_velocity(enemy, now, 1, true)
	for i = 1, 4 do
		local dt = math.max(0, flight - now - immobile)
		local projected = H.dist2d_xy(x, y, ex + vx * dt, ey + vy * dt)
		flight = launch + projected / speed
	end
	return flight
end

function H.toss_eta(me, enemy, dist, ping, info, now)
	local toss = state.ab.toss
	local delay = ping + H.face_time(me, enemy) + cast_time_or(toss, 0.20) + (state.stance == "sai" and 0 or 0.12)
	local speed = H.positive_special(toss, "speed", 2000)
	if info and now and not info.is_channeling and NPC.IsRunning(enemy) then
		local mx, my = H.unit_xy(me)
		return H.toss_contact(mx, my, enemy, now, now + delay, speed, info.immobile_rem or 0) - now, delay
	end
	return delay + dist / speed, delay
end

function H.finish_hp(enemy, t, heal, refill, multiple, first_damage)
	local regen = type(NPC.GetHealthRegen) == "function" and math.max(0,NPC.GetHealthRegen(enemy) or 0) or 0
	local hp = Entity.GetHealth(enemy) or 0
	local before = first_damage and math.max(0, math.min(t,first_damage)) or t
	hp = math.min(math.max(hp, Entity.GetMaxHealth(enemy) or hp), hp+regen*before) + regen*(t-before)
	if heal and heal > 0 then hp = multiple and hp + heal or math.min(hp + heal, Entity.GetMaxHealth(enemy) or hp) end
	if may_avoid_damage(enemy) then return math.huge end
	local limit, ratio = mana_cover(enemy, t, nil, refill)
	if limit <= 0 then return hp end
	local shield = math.min(limit, (hp + H.physical_barrier(enemy)) * ratio / math.max(0.0001, 1 - ratio))
	return hp + shield, shield
end

local function unit_prop(unit, property)
	if property == nil or type(NPC.GetModifierProperty) ~= "function" then return 0 end
	return NPC.GetModifierProperty(unit, property) or 0
end

local function equipped_passive(unit, name)
	local it = NPC.GetItem(unit, name, true)
	if it and Entity.IsAbility(it) and (type(Item.IsItemEnabled) ~= "function" or Item.IsItemEnabled(it)) then return it end
end

function H.basic_hit_floor(me, enemy, mult, factor, bonus)
	local props = Enum.ModifierFunction
	local pierce = Enum.ModifierState.MODIFIER_STATE_CANNOT_MISS
	local true_hit = pierce and NPC.HasState(me, pierce)
	if not true_hit then
		local blind = Enum.ModifierState.MODIFIER_STATE_BLIND
		if (blind and NPC.HasState(me, blind)) or equipped_passive(enemy, "item_butterfly")
			or NPC.HasModifier(enemy, "modifier_windrunner_windrun") then return 0 end
	end
	local damage = NPC.GetTrueDamage(me) or 0
	if factor then damage = damage * factor + bonus end
	local block = 0
	if props and type(NPC.GetModifierProperty) == "function" then
		if not true_hit and (unit_prop(me, props.MODIFIER_PROPERTY_MISS_PERCENTAGE) > 0
			or unit_prop(enemy, props.MODIFIER_PROPERTY_EVASION_CONSTANT) > 0) then return 0 end
		if unit_prop(enemy, props.MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_PHYSICAL) > 0
			or unit_prop(enemy, props.MODIFIER_PROPERTY_AVOID_DAMAGE) > 0 then return 0 end
		block = math.max(0, unit_prop(enemy, props.MODIFIER_PROPERTY_PHYSICAL_CONSTANT_BLOCK))
		damage = damage * H.clamp(1 + unit_prop(me, props.MODIFIER_PROPERTY_DAMAGEOUTGOING_PERCENTAGE) / 100, 0, 1)
	end
	local item = equipped_passive(enemy, "item_crimson_guard") or equipped_passive(enemy, "item_vanguard")
	if item then
		local ranged = type(NPC.IsRanged) == "function" and NPC.IsRanged(me)
		local crimson = Ability.GetName(item) == "item_crimson_guard"
		local fallback = (crimson and 75 or 50) - (ranged and 25 or 0)
		block = math.max(block, H.positive_special(item, ranged and "block_damage_ranged" or "block_damage_melee", fallback))
	end
	return math.max(0, damage - block) * mult
end

function H.echo_hit_floor(me,enemy,ab,mult)
	local lv = math.min(4,math.max(1,Ability.GetLevel(ab) or 1))
	local pct = H.positive_special(ab,"katana_echo_damage",15+lv*15)
	return H.basic_hit_floor(me,enemy,mult,math.min(1,pct>1 and pct*0.01 or pct),H.positive_special(ab,"echo_base_damage",10+lv*30))
end

function H.physical_floor_mult(enemy)
	local mult = NPC.GetArmorDamageMultiplier(enemy) or 0
	local props = Enum.ModifierFunction
	if props and type(NPC.GetModifierProperty) == "function" then
		if unit_prop(enemy, props.MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_PHYSICAL) > 0 then return 0 end
		mult = mult * H.clamp(1 + unit_prop(enemy, props.MODIFIER_PROPERTY_INCOMING_DAMAGE_PERCENTAGE) / 100, 0, 1)
			* H.clamp(1 + unit_prop(enemy, props.MODIFIER_PROPERTY_INCOMING_PHYSICAL_DAMAGE_PERCENTAGE) / 100, 0, 1)
	end
	return math.max(0, mult)
end

function H.raptor_attack_finishes(me, enemy, now, mx, my, ex, ey, vx, vy, cc_rem, barrier, mult, t1, ping)
	if not cfg.orbwalk or now < math.max(state.attack_ready_at or 0, state.attack_impact_ready_at or 0) or now < (state.attack_swing_until or 0) or now < (state.pending_atk_until or 0) then return false end
	if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_DISARMED)
		or (Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE ~= nil and NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE))
		or (Enum.ModifierState.MODIFIER_STATE_BLIND ~= nil and NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_BLIND))
	then return false end
	local own = H.inspect_self(me, now)
	local dist = H.dist2d_xy(mx, my, ex, ey)
	local t, _, reach = H.hit_eta(me, enemy, own, dist, now, ping)
	if t >= t1 or not H.safe_attack_route(me, enemy, now) then return false end
	local hp = H.finish_hp(enemy, t)
	if hp <= 0 or H.basic_hit_floor(me, enemy, mult) - barrier < hp then return false end
	local move_t = math.max(0, t - cc_rem)
	return H.dist2d_xy(mx, my, ex + vx * move_t, ey + vy * move_t) <= reach
end

function H.dance_velocity(e,now,mx,my,ex,ey,held)
	local speed = NPC.GetMoveSpeed(e) or 0
	local vx,vy = H.predicted_velocity(e,now,1,true)
	local v = math.sqrt(vx*vx+vy*vy)
	if v > 0 then
		local rot = Entity.GetRotation(e)
		local fwd = rot and type(rot.GetForward) == "function" and rot:GetForward() or nil
		if fwd and vx*fwd.x+vy*fwd.y < 0 then return fwd.x*speed,fwd.y*speed end
		local k = math.max(1,speed/v)
		return vx*k,vy*k
	end
	if not held or NPC.IsAttacking(e) or H.is_self_channeling_or_tp(e) then return 0,0 end
	local prev = state.vel[e]
	if prev and now >= prev.at and now-prev.at <= 0.35 and speed > 0 then
		local prior_speed = math.sqrt(prev.vx*prev.vx + prev.vy*prev.vy)
		if prior_speed >= math.max(80,speed*0.40) then
			local f = Entity.GetRotation(e)
			local look = f and type(f.GetForward) == "function" and f:GetForward() or nil
			if look and prev.vx*look.x + prev.vy*look.y >= prior_speed*0.8 then
				return prev.vx*speed/prior_speed, prev.vy*speed/prior_speed
			end
		end
	end
	if speed <= 0 and type(NPC.GetBaseSpeed) == "function" then speed = NPC.GetBaseSpeed(e) or 0 end
	if speed <= 0 then speed = 300 end
	local dist = H.dist2d_xy(mx,my,ex,ey)
	if dist <= 0 then return speed,0 end
	return (ex-mx)*speed/dist,(ey-my)*speed/dist
end

local function fighting_nearby(e,mx,my,now)
	if NPC.HasState(e,Enum.ModifierState.MODIFIER_STATE_STUNNED) or NPC.HasState(e,Enum.ModifierState.MODIFIER_STATE_HEXED)
		or NPC.HasModifier(e,"modifier_teleporting") then return false end
	local x,y = H.unit_xy(e)
	if not x then return false end
	local d = H.dist2d_xy(mx,my,x,y)
	local reach = (NPC.GetAttackRange(e) or 150)+(NPC.GetAttackRangeBonus(e) or 0)+65
	if d > math.max(750,reach) then return false end
	if NPC.IsAttacking(e) and d <= reach then return true end
	if d <= 425 and NPC.HasState(e,Enum.ModifierState.MODIFIER_STATE_ROOTED) then return true end
	if NPC.IsRunning(e) then
		local vx,vy = H.predicted_velocity(e,now)
		local next_d = H.dist2d_xy(mx,my,x+vx*0.45,y+vy*0.45)
		if next_d+25 < d and next_d <= math.max(360,reach) then return true end
	end
	if H.is_self_channeling_or_tp(e) then return true end
	for i=0,7 do
		if H.is_ab_in_phase(NPC.GetAbilityByIndex(e,i)) then return true end
	end
	return false
end

function H.calc_raptor_value(me, now, opts)
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then
		return { real_count = 0, reliable_count = 0, total_hits = 0, tgt_hits = 0, tgt_dmg = 0, tgt_barrier = 0, tgt_can_finish_attack = false, illu_count = 0, total_dmg = 0, est_heal = 0, radius = 425, bm_danger = false }
	end
	local allow_landing = type(opts) == "table" and opts.allow_landing == true
	local target_u = type(opts) == "table" and opts.target or nil
	local rad = H.raptor_radius(me)
	local ab = state.ab.raptor
	local base_dmg = 50
	local max_hp_pct = 2.75
	local strikes = 4
	local interval = 0.25
	if ab and Entity.IsAbility(ab) and (Ability.GetLevel(ab) or 0) > 0 then
		local level = math.min(3, Ability.GetLevel(ab))
		base_dmg = H.positive_special(ab, "base_damage", level * 50)
		max_hp_pct = H.positive_special(ab, "max_health_damage_pct", 2.25 + 0.5 * level)
		strikes = H.positive_special(ab, "strikes", 4)
		interval = H.positive_special(ab, "strike_interval", 0.25)
	end
	if H.talent_learned(state.ab.t_raptor_strikes) and strikes < 5 then
		strikes = strikes + 1
	end
	local ping = H.get_ping()
	local t1 = H.raptor_cast_time() + ping + (target_u and state.stance == "sai" and ping + 0.055 or 0)
	local my_team = Entity.GetTeamNum(me)
	local list = Heroes.InRadius(Vector(mx, my, mz or 0), rad + 320, my_team, Enum.TeamType.TEAM_ENEMY, false, true)
	local real_c = 0
	local linked, distinct, fighting = nil, 0, 0
	local rel_c = 0
	local tot_hits = 0
	local illu_c = 0
	local tot_dmg = 0
	local tgt_hits = 0
	local tgt_dmg = 0
	local tgt_barrier = 0
	local tgt_first,tgt_per,tgt_interval = 0,0,0
	local tgt_can_finish_attack = false
	local secure = opts and opts.secure == true
	local secured, main_secured = 0, false
	local meepos
	local min_kills = secure and math.max(2, cfg.raptor_min_enemies or 2) or 0
	local est_heal = 0
	local bm_danger, shell_danger, bm_lethal, bm_heavy, bm_loss = false, false, false, false, 0
	local own = H.inspect_self(me, now)
	local listed = list and #list or 0
	local seen = listed > 1 and {} or nil
	local extra = H.is_valid_enemy_hero(target_u, my_team, false) and target_u or nil
	if secure and listed + (extra and 1 or 0) < min_kills then secure = false end
	if listed > 0 or extra then
		for i = 1, listed + 1 do
			local e = i <= listed and list[i] or extra
			if e == extra then extra = nil end
			if e and not (seen and seen[e]) and Entity.IsEntity(e) and Entity.IsAlive(e) and not H.no_vision(e) then
				if seen then seen[e] = true end
				local ex, ey = H.unit_xy(e)
				if ex and ey then
					local is_illu = NPC.IsIllusion(e) == true
					local out_of_game = Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME ~= nil and NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME)
					local protected_until = 0
					local invuln = NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) == true
					local atk_imm = NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE) == true
					local ethereal_rem = 0
					local banish_rem = 0
					local cc_rem = 0
					local bm_rem = nil
					local mods = NPC.GetModifiers(e)
					if mods then
						for j = 1, #mods do
							local m = mods[j]
							if m then
								local mn = Modifier.GetName(m) or ""
								local die = Modifier.GetDieTime(m) or 0
								local rem = die > 0 and (die - now) or 0
								if mn == "modifier_item_blade_mail_reflect" then
									bm_rem = math.max(bm_rem or 0, die > 0 and rem or math.huge)
								elseif mn == "modifier_abaddon_borrowed_time" or mn == "modifier_item_aeon_disk_buff"
									or mn == "modifier_dazzle_shallow_grave" or mn == "modifier_oracle_false_promise_timer"
									or (mn == "modifier_oracle_false_promise" and rem > 0) then
									protected_until = math.max(protected_until, die > 0 and rem + 0.035 or math.huge)
								elseif RAPTOR_ETHEREAL[mn] then
									ethereal_rem = math.max(ethereal_rem, die > 0 and rem or math.huge)
								elseif mn == "modifier_eul_cyclone" or mn == "modifier_wind_waker" or mn == "modifier_obsidian_destroyer_astral_imprisonment_prison" or mn == "modifier_shadow_demon_disruption" or mn == "modifier_brewmaster_storm_cyclone" or mn == "modifier_invoker_tornado" or mn == "modifier_puck_phase_shift" then
									if rem > banish_rem then banish_rem = rem end
									if rem > cc_rem then cc_rem = rem end
								elseif mn == "modifier_stunned" or mn == "modifier_rooted" then
									if rem > cc_rem then cc_rem = rem end
								end
							end
						end
					end
					local held = NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_STUNNED) or NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_ROOTED)
					if held then
						local info = e == target_u and opts.primary or H.inspect_enemy(me,e,now)
						cc_rem = math.max(cc_rem,info.immobile_rem)
					end
					local landing_ok = allow_landing and banish_rem > 0 and banish_rem <= (t1 + 0.12)
					local skip_inv = (invuln or out_of_game) and not landing_ok
					local unknown_immune = atk_imm and ethereal_rem <= 0
					if not skip_inv and not unknown_immune and math.max(protected_until, ethereal_rem) <= t1 + (strikes - 1) * interval then
						local vx,vy = H.dance_velocity(e,now,mx,my,ex,ey,held or cc_rem > 0)
						local may_stay = (held or cc_rem > 0) and H.dist2d_xy(mx,my,ex,ey) <= rad
						local e_max = Entity.GetMaxHealth(e) or 1000
						local mult = H.physical_floor_mult(e)
						local per_strike = (base_dmg + e_max * (max_hp_pct / 100)) * mult
						local barrier = H.physical_barrier(e)
						local e_hp_left = (Entity.GetHealth(e) or 0) + barrier
						local hits, last_hit = 0, 0
						local shield_rem, shield_ratio = mana_cover(e, t1 + (strikes - 1) * interval, mult)
						for k = 1, strikes do
							local tk = t1 + (k - 1) * interval
							if tk >= (banish_rem - 0.03) and tk >= ethereal_rem and tk >= protected_until then
								local early,late = math.max(0,tk-0.033-cc_rem),math.max(0,tk+0.033-cc_rem)
								local inside = H.dist2d_xy(mx,my,ex+vx*early,ey+vy*early) <= rad
								local stays = H.dist2d_xy(mx,my,ex+vx*late,ey+vy*late) <= rad
								if inside and stays then hits, last_hit = hits + 1, tk end
								if cfg.bm_safe and not is_illu and (inside or stays or may_stay) then
									if bm_rem and e_hp_left > 0 and H.reflect_at(own, bm_rem, tk, false) then
										bm_loss = bm_loss + H.mail_cost(me, e, own, tk, base_dmg + e_max * max_hp_pct * 0.01)
										bm_lethal = bm_loss >= own.hp + H.physical_barrier(me)
										if bm_lethal or H.reflect_at(own, bm_rem, tk, true) then bm_danger = true end
									end
									if H.carapace_risk(me, e, own, now, tk) then bm_danger, shell_danger = true, true end
								end
								if inside and stays then
									local absorbed = math.min(shield_rem, per_strike * shield_ratio)
									shield_rem = shield_rem - absorbed
									e_hp_left = e_hp_left - math.max(0, per_strike - absorbed)
								end
							end
						end
						if hits > 0 then
							local limit, ratio = mana_cover(e, last_hit, mult)
							local hit_dmg = math.max(0, per_strike * hits - math.min(limit, per_strike * hits * ratio) - barrier)
							local usable = math.min(hit_dmg, math.max(0, Entity.GetHealth(e) or 0))
							if is_illu then
								illu_c = illu_c + 1
								est_heal = est_heal + usable * 0.20
							else
								if hit_dmg > 0 then
									if secure and (not main_secured or secured < min_kills) and hit_dmg >= (Entity.GetHealth(e) or math.huge) then
										local strike = per_strike
										local first_damage = last_hit - interval*(hits-1-math.floor(barrier/strike))
										for n = 1, hits do
											local when = last_hit - interval * (hits - n)
											if strike * n >= H.finish_hp(e, when) + barrier then
												if H.secure_dance_hit(me, e, own, now, when, strike * n - barrier, n, e == target_u and opts.primary or nil, first_damage) then
													if NPC.GetUnitName(e) == "npc_dota_hero_meepo" then
														local owner = Hero.GetPlayerID(e) or -1
														meepos = meepos or {}
														if not meepos[owner] then secured = secured + 1; meepos[owner] = true end
													else
														secured = secured + 1
													end
													if e == target_u then main_secured = true end
												end
												break
											end
										end
									end
									real_c = real_c + 1
									local before = distinct
									if NPC.GetUnitName(e) == "npc_dota_hero_meepo" then
										local owner = Hero.GetPlayerID(e) or -1
										linked = linked or {}
										if not linked[owner] then distinct = distinct + 1; linked[owner] = true end
									else
										distinct = distinct + 1
									end
									if distinct > before and (hits >= 2 or hit_dmg >= H.finish_hp(e,last_hit)) and (not target_u or e == target_u or cc_rem >= t1 + 0.06
										or fighting_nearby(e,mx,my,now)) then fighting = fighting + 1 end
									if hits >= 2 then rel_c = rel_c + 1 end
									tot_hits = tot_hits + hits
									tot_dmg = tot_dmg + hit_dmg
									est_heal = est_heal + usable
								end
								if target_u and e == target_u then
									tgt_hits = hits
									tgt_dmg = hit_dmg
									tgt_barrier = barrier
									tgt_first,tgt_per,tgt_interval = last_hit - interval*(hits-1),per_strike,interval
									tgt_can_finish_attack = not invuln and not out_of_game and banish_rem <= 0 and not atk_imm and ethereal_rem <= 0
										and H.raptor_attack_finishes(me, e, now, mx, my, ex, ey, vx, vy, cc_rem, barrier, mult, t1, ping)
								end
							end
						end
					end
				end
			end
		end
	end
	local no_heal = H.healing_disabled(me)
	if est_heal > 0 then
		est_heal = no_heal and 0 or est_heal*H.lifesteal_floor(me)
	end
	if cfg.bm_safe and no_heal and own.hp_pct <= 70 and bm_loss > 0 and bm_loss >= (own.hp + H.physical_barrier(me)) * 0.75 then
		bm_heavy, bm_danger = true, true
	end
	return { secured = secured, main_secured = main_secured, real_count = real_c, distinct_count = distinct, fighting_count = fighting, reliable_count = rel_c, total_hits = tot_hits, tgt_hits = tgt_hits, tgt_dmg = tgt_dmg, last_strike = t1 + (strikes-1)*interval, strike_count = strikes, tgt_first = tgt_first, tgt_per = tgt_per, tgt_interval = tgt_interval, tgt_barrier = tgt_barrier, tgt_can_finish_attack = tgt_can_finish_attack, illu_count = illu_c, total_dmg = tot_dmg, est_heal = est_heal, radius = rad, bm_danger = bm_danger, shell_danger = shell_danger, bm_lethal = bm_lethal, bm_heavy = bm_heavy }
end

function H.count_unmarked_in_radius(me, radius, enough, focus, now)
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return 0 end
	local my_team = Entity.GetTeamNum(me)
	local list = Heroes.InRadius(Vector(mx, my, mz or 0), radius, my_team, Enum.TeamType.TEAM_ENEMY, true, true)
	local cnt, linked = 0, nil
	if list then
		for i = 1, #list do
			local e = list[i]
			if H.is_valid_enemy_hero(e, my_team, false)
				and not (Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME and NPC.HasState(e,Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME))
				and not NPC.HasState(e,Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
				and (not focus or (not NPC.HasState(e,Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE)
					and (e == focus or fighting_nearby(e,mx,my,now)))) then
				local mods = NPC.GetModifiers(e)
				local marked = false
				if mods then
					for j = 1, #mods do
						local mn = Modifier.GetName(mods[j]) or ""
						if mn:find("kez_", 1, true) and mn:find("mark", 1, true) then
							marked = true
							break
						end
					end
				end
				if not marked then
					if NPC.GetUnitName(e) == "npc_dota_hero_meepo" then
						local id = Hero.GetPlayerID(e) or -1
						linked = linked or {}
						if not linked[id] then linked[id],cnt = true,cnt+1 end
					else
						cnt = cnt + 1
					end
					if enough and cnt >= enough then return cnt end
				end
			end
		end
	end
	return cnt
end

function H.is_behind_target(me, enemy, half_angle_deg)
	local mx, my = H.unit_xy(me)
	local ex, ey = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return false end
	local rot = Entity.GetRotation(enemy)
	if not rot or type(rot.GetForward) ~= "function" then return false end
	local fwd = rot:GetForward()
	if not fwd then return false end
	local dx = mx - ex
	local dy = my - ey
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 1 then return false end
	local dot = (dx / len) * fwd.x + (dy / len) * fwd.y
	local max_dot = -math.cos(math.rad(half_angle_deg or 52.5))
	return dot <= max_dot
end

function H.find_behind_blink_pos(me, enemy, max_blink_rng, now)
	local mx, my = H.unit_xy(me)
	local ex, ey, ez = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return nil end
	local rot = Entity.GetRotation(enemy)
	local fwd = rot and type(rot.GetForward) == "function" and rot:GetForward() or nil
	if not fwd then return nil end
	local fl = math.sqrt((fwd.x or 0) * (fwd.x or 0) + (fwd.y or 0) * (fwd.y or 0))
	if fl < 0.01 then return nil end
	local bx0, by0 = -(fwd.x / fl), -(fwd.y / fl)
	local min_d = cfg.blink_min_dist or 320
	local max_d = max_blink_rng or 1200
	local kat_lim = H.katana_e_range(me) - 20
	if kat_lim < 56 then return nil end
	local offset = math.min(105, kat_lim)
	local vx, vy = H.predicted_velocity(enemy, now, 1)
	local lead = math.min(0.27, H.get_ping() + H.face_time(me, enemy) + 0.065)
	local lx, ly = vx * lead, vy * lead
	local delta = math.sqrt(lx * lx + ly * ly)
	if delta > 64 then lx, ly = lx * 64 / delta, ly * 64 / delta end
	local px, py = ex + lx, ey + ly
	local angles = { 0, 25, -25, 40, -40 }
	for i = 1, #angles do
		local rad = math.rad(angles[i])
		local cs, sn = math.cos(rad), math.sin(rad)
		local rx = bx0 * cs - by0 * sn
		local ry = bx0 * sn + by0 * cs
		local tx = px + rx * offset
		local ty = py + ry * offset
		local d_jump = H.dist2d_xy(mx, my, tx, ty)
		local d_enemy = H.dist2d_xy(tx, ty, ex, ey)
		local behind_now = (tx-ex)*bx0 + (ty-ey)*by0
		if d_jump >= min_d and d_jump <= max_d and d_enemy >= 40 and d_enemy <= kat_lim and behind_now >= 0.61 * d_enemy then
			if not H.is_pos_in_danger_zone(me, tx, ty, now, 24) then
				local bp = Vector(tx, ty, ez or 0)
				if not (GridNav and type(GridNav.IsTraversable) == "function") or GridNav.IsTraversable(bp) then
					return bp
				end
			end
		end
	end
	return nil
end

function H.find_best_escape_tree(me, desired_pos, claw_range, now)
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my or not desired_pos then
		return nil, nil, -999999
	end
	local dir_x = desired_pos.x - mx
	local dir_y = desired_pos.y - my
	local d_len = math.sqrt(dir_x * dir_x + dir_y * dir_y)
	if d_len < 1 then
		dir_x, dir_y = 1, 0
	else
		dir_x = dir_x / d_len
		dir_y = dir_y / d_len
	end
	local mp = Vector(mx, my, mz or 0)
	local trees = Trees and type(Trees.InRadius) == "function" and Trees.InRadius(mp, claw_range - 20, true) or {}
	local temps = TempTrees and type(TempTrees.InRadius) == "function" and TempTrees.InRadius(mp, claw_range - 20) or {}
	local my_team = Entity.GetTeamNum(me)
	local enemies = Heroes.InRadius(mp, 1200, my_team, Enum.TeamType.TEAM_ENEMY, true, true) or {}

	local best_t = nil
	local best_p = nil
	local best_score = -999999

	local function eval_tree(t)
		if not t or not Entity.IsEntity(t) then return end
		if Tree and type(Tree.IsActive) == "function" and not Tree.IsActive(t) then return end
		local tx, ty, tz = H.unit_xy(t)
		if not tx or not ty then return end
		local dx = tx - mx
		local dy = ty - my
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist < 240 or dist > claw_range then return end
		local dot = (dx / dist) * dir_x + (dy / dist) * dir_y
		if dot < 0.25 then return end
		local land_x, land_y = tx, ty
		if H.is_segment_in_danger_zone(me, mx, my, land_x, land_y, now, 24, "claw") then return end
		local min_ed = 9999
		for i = 1, #enemies do
			local e = enemies[i]
			local ex, ey = H.unit_xy(e)
			if ex and ey then
				local ed = H.dist2d_xy(land_x, land_y, ex, ey)
				if ed < min_ed then min_ed = ed end
			end
		end
		local trav_bonus = 0
		if GridNav and type(GridNav.IsTraversable) == "function" then
			if GridNav.IsTraversable(Vector(land_x, land_y, tz or 0)) then
				trav_bonus = 80
			end
		end
		local score = dot * 420 + dist * 0.65 + math.min(min_ed, 900) * 0.25 + trav_bonus
		if score > best_score then
			best_score = score
			best_t = t
			best_p = Vector(tx, ty, tz or 0)
		end
	end

	for i = 1, #trees do
		eval_tree(trees[i])
	end
	for i = 1, #temps do
		eval_tree(temps[i])
	end
	return best_t, best_p, best_score
end

do
	local abs, min, max, sqrt = math.abs, math.min, math.max, math.sqrt
	local function finite(v)
		return type(v) == "number" and v > -math.huge and v < math.huge
	end

	local function point(a)
		return a and finite(a.x) and finite(a.y)
	end

	local function box(c)
		return c and finite(c.minx) and finite(c.miny) and finite(c.maxx) and finite(c.maxy)
			and c.maxx > c.minx and c.maxy > c.miny
	end

	local function inside(c, p, pad)
		return p.x >= c.minx - pad and p.x <= c.maxx + pad and p.y >= c.miny - pad and p.y <= c.maxy + pad
	end

	local function alive(u)
		return point(u) and (u.hp == nil or (finite(u.hp) and u.hp > 0))
	end

	local function dist(a, b)
		local x, y = a.x - b.x, a.y - b.y
		return sqrt(x * x + y * y)
	end

	local function along(a, b, d)
		local t = d / max(0.001, dist(a, b))
		return { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t }
	end

	local function occupied(o, c)
		if c.blocked or (point(o) and inside(c, o, 0)) then return true end
		for _, other in ipairs(o.camps) do
			for _, u in ipairs(other.units or {}) do
				if alive(u) and inside(c, u, 0) then return true end
			end
		end
		for _, u in ipairs(o.blockers or {}) do
			if alive(u) and inside(c, u, 0) then return true end
		end
		return false
	end

	function H.stack_evaluate(o, p)
		local result = { clear = 0, blocked = 0, unknown = 0 }
		local current = {}
		for _, c in ipairs(o.camps) do
			if finite(c.id) then current[c.id] = c end
		end
		for _, expected in ipairs({ p.first, p.q, p.w }) do
			local c = current[expected.id]
			if not box(c) then
				result.unknown = result.unknown + 1
			elseif occupied(o, c) then
				result.blocked = result.blocked + 1
			elseif c.seen == true then
				result.clear = result.clear + 1
			else
				result.unknown = result.unknown + 1
			end
		end
		return result
	end

	local function valid_leg(t, a, b, budget, walk)
		local o = t.input
		local d = dist(a, b)
		if d > budget + 0.01 then return false end
		if o.safe then
			local n = max(1, math.ceil(d / 128))
			for j = 1, n do
				if not o.safe(a.x + (b.x - a.x) * j / n, a.y + (b.y - a.y) * j / n) then return false end
			end
		end
		if walk and o.path and d > 1 then
			if t.checks == 0 then return false end
			t.checks = t.checks - 1
			local len = o.path(a.x, a.y, b.x, b.y)
			if not finite(len) or len <= 0 or len > budget + 0.01 then return false end
		end
		return true
	end

	local function together(row, target, pivot, radius)
		for _, u in ipairs(row.units) do
			if dist(u, target) > 475 then
				if not pivot then return false end
				local x, y = target.x - pivot.x, target.y - pivot.y
				local dx, dy = u.x - pivot.x, u.y - pivot.y
				local dot = dx * x + dy * y
				if dot < 0 or dot > x * x + y * y or abs(dx * y - dy * x) > radius * dist(target, pivot) then return false end
			end
		end
		return true
	end

	local function nearer(list, dest)
		local best, cost
		for _, u in ipairs(list) do
			local score = dist(u, dest)
			if not best or score < cost then best, cost = u, score end
		end
		return best
	end

	local function runout(c, u, target, time)
		local dx, dy = target.x - u.x, target.y - u.y
		local d = sqrt(dx * dx + dy * dy)
		local tx = dx > 0 and c.maxx - u.x or u.x - c.minx
		local ty = dy > 0 and c.maxy - u.y or u.y - c.miny
		local to_edge = d * min((tx + 36) / max(0.01, abs(dx)), (ty + 36) / max(0.01, abs(dy)))
		local speed = finite(u.speed) and u.speed or 270
		local reach = finite(u.range) and u.range or 125
		return min(time * speed, d - reach - 30) - to_edge
	end

	local function exit_score(t, a, b, c, dest)
		local slack = math.huge
		for _, entry in ipairs({ a, b, c }) do
			if inside(entry.c, dest, 95) then return -1 end
			local time = entry == c and t.wchase or (entry == b and t.qchase or 6)
			for _, u in ipairs(entry.units) do
				slack = min(slack, runout(entry.c, u, dest, time))
				if slack < 0 then return slack end
			end
		end
		return slack
	end

	local function rotate(x, y, angle)
		local co, si = math.cos(angle), math.sin(angle)
		return x * co - y * si, x * si + y * co
	end

	function H.stack_live_exit(p, pack, land, speed, left, path)
		local home, exit = p.w, p.exit
		local chase, adjust = left - 0.9, false
		for _, u in ipairs(pack) do
			if finite(u.range) and u.range > 200 and runout(home, u, exit, chase) < 0 then adjust = true; break end
		end
		if not adjust then return exit, path(exit) end
		local len, budget = dist(home, exit), speed * (left - 0.24)
		if len < 1 or budget < 1 then return end
		local dx, dy = (exit.x - home.x) / len, (exit.y - home.y) / len
		local checks = 0
		for _, angle in ipairs({ 0, 0.18, -0.18, 0.36, -0.36, 0.54, -0.54, 0.72, -0.72 }) do
			local x, y = rotate(dx, dy, angle)
			local radius = len
			for i = 1, 3 do
				local candidate = { x = home.x + x * radius, y = home.y + y * radius }
				if dist(land, candidate) > budget then break end
				local slack = math.huge
				for _, u in ipairs(pack) do slack = min(slack, runout(home, u, candidate, chase)) end
				if slack >= 0 then
					if not inside(p.first, candidate, 95) and not inside(p.q, candidate, 95) and not inside(home, candidate, 95) then
						local depth = path(candidate)
						if depth and depth <= budget then return candidate, depth end
						checks = checks + 1
						if checks >= 3 then return end
					end
					break
				end
				radius = radius - slack + 16
			end
		end
	end

	local function exits(t, a, b, c, w)
		local list = {}
		local towards = dist(w, a.c)
		if towards < 1 then return list end
		local dx, dy = (a.c.x - w.x) / towards, (a.c.y - w.y) / towards
		for _, angle in ipairs({ 0, 0.42, -0.42, 0.86, -0.86, 1.35, -1.35, 1.98, -1.98 }) do
			local x, y = rotate(dx, dy, angle)
			local d = min(970, t.out - 75)
			local dest = { x = w.x + x * d, y = w.y + y * d }
			local margin = exit_score(t, a, b, c, dest)
			if margin >= 0 then
				dest.score = abs(angle) * 120 - min(150, margin)
				list[#list + 1] = dest
			end
		end
		table.sort(list, function(p, q) return p.score < q.score end)
		return list
	end

	local function add_route(t, a, b, c, routes)
		local q, w = nearer(b.units, c.c), nearer(c.units, b.c)
		local gap = dist(q, w)
		local qreach = b.hidden and min(t.q, t.vision - 32) or t.q
		local wreach = c.hidden and min(t.w, t.vision - 48) or t.w
		if qreach <= t.dash or wreach <= 0 or gap < 1 or not together(c, w) then return end
		local budget = t.back + min(t.extra, (t.w - wreach) * t.refund)
		if gap > qreach + wreach + budget - t.dash then return end
		local dx, dy = (w.x - q.x) / gap, (w.y - q.y) / gap
		local separation = max(0, dist(w, t.first) - dist(q, t.first)) * 0.5
		local options
		for _, angle in ipairs({ 0, 0.16, -0.16, 0.32, -0.32, 0.55, -0.55, 0.84, -0.84 }) do
			local x, y = rotate(dx, dy, angle)
			local pivot = { x = q.x + x * qreach, y = q.y + y * qreach }
			local walk = dist(t.start, pivot)
			local dash = along(pivot, q, t.dash)
			local back = max(0, dist(dash, w) - wreach)
			if walk <= t.walk1 + t.walk2 and back <= budget and dist(pivot, w) > 290 and together(b, q, pivot, t.width) then
				local d = min(t.walk1, max(walk - t.walk2, walk * 0.5))
				local pull = along(t.start, pivot, d)
				if dist(pull, t.first) > t.follow then
					d = d - (dist(pull, t.first) - t.follow)
					pull = along(t.start, pivot, d)
				end
				if d > 0 and walk - d <= t.walk2 and dist(pull, t.first) <= t.follow + 2 and not inside(a.c, pull, 60) then
					options = options or exits(t, a, b, c, w)
					if #options == 0 then return end
					local hook = along(dash, w, back)
					local land = along(w, hook, min(t.land, dist(w, hook)))
					local score = walk + back * 1.5 + abs(angle) * 80 + (b.hidden and 70 or 0) + (c.hidden and 70 or 0)
					score = score + max(0, 55 - (budget - back)) * 4
					routes[#routes + 1] = {
						first = a.c, q = b.c, w = c.c, firsttarget = t.first, qtarget = q, wtarget = w,
						pull = pull, pivot = pivot, dash = dash, hook = hook, land = land, options = options, budget = budget,
						score = score + options[1].score + separation, provisional = b.hidden or c.hidden or false,
					}
				end
			end
		end
	end

	local function choose(t, routes)
		table.sort(routes, function(p, q)
			if p.score ~= q.score then return p.score < q.score end
			if p.q.id ~= q.q.id then return p.q.id < q.q.id end
			return p.w.id < q.w.id
		end)
		for i = 1, min(10, #routes) do
			local r = routes[i]
			if valid_leg(t, t.start, r.pull, t.walk1, true) and valid_leg(t, r.pull, r.pivot, t.walk2, true)
				and valid_leg(t, r.pivot, r.dash, t.dash, false) and valid_leg(t, r.dash, r.hook, r.budget, true)
				and valid_leg(t, r.hook, r.land, t.w, false) then
				for _, dest in ipairs(r.options) do
					if valid_leg(t, r.land, dest, t.out, true) then
						r.exit, r.options = { x = dest.x, y = dest.y }, nil
						return r
					end
				end
			end
		end
		return nil, #routes == 0 and "geometry" or "unsafe"
	end

	function H.stack_plan(o)
		if not point(o) or type(o.camps) ~= "table" then return nil, "input" end
		for _, k in ipairs({ "speed", "reach", "qrange", "qradius", "dash", "wrange" }) do
			if not finite(o[k]) or o[k] <= 0 then return nil, "input" end
		end
		if not finite(o.ping or 0) or not finite(o.step or 0.034) then return nil, "input" end
		local lag = max(0, o.ping or 0) + max(0, o.step or 0.034) * 2
		local sp = o.speed
		local land, shot, grapple = o.land or 75, o.projectile or 3000, o.grapple or 1800
		if not finite(land) or land < 0 or not finite(shot) or shot <= 0 or not finite(grapple) or grapple <= 0 then return nil, "input" end
		local q_at, w_at = 55, 56.55
		local last = 60 - w_at
		local t = {
			vision = finite(o.vision) and o.vision or math.huge,
			input = o, checks = 20, land = land, q = o.qrange - 32, width = o.qradius - 30, w = o.wrange - 24, dash = o.dash,
			walk1 = sp * (51 - 47 - 0.52 - lag), walk2 = sp * (q_at - 51 - 0.61 - lag),
			back = sp * (w_at - q_at - 0.2 - 0.47 - lag),
			refund = sp * (1 / shot + 1 / grapple), extra = sp * (56.78 - w_at),
			out = sp * (last - o.wrange / shot - max(0, o.wrange - land) / grapple - 0.24 - lag),
			wchase = last - 0.9 - lag, qchase = 60 - q_at - 0.9 - lag,
		}
		if t.q <= t.dash or t.w <= 0 or t.back <= 0 or t.out < 250 or o.qradius < 40 then return nil, "timing" end
		local all, first, nearest = {}, nil, math.huge
		for _, c in ipairs(o.camps) do
			if not c.blocked and finite(c.id) and point(c) and box(c) and inside(c, c, 0)
				and (not o.side or not c.team or c.team == o.side) then
				local row = { c = c, units = {} }
				for _, u in ipairs(c.units or {}) do
					if alive(u) and u.u and inside(c, u, 0) then
						row.units[#row.units + 1] = u
						local d = dist(o, u)
						if d < nearest or (d == nearest and first and c.id < first.c.id) then
							t.first, first, nearest = u, row, d
						end
					end
				end
				if #row.units > 0 then
					all[#all + 1] = row
				elseif not c.seen and #(c.units or {}) == 0 then
					row.units, row.hidden = { { x = c.x, y = c.y } }, true
					all[#all + 1] = row
				end
			end
		end
		if not first or nearest > o.reach + sp * 2 or not together(first, t.first) then return nil, "first" end
		t.start = along(o, t.first, max(0, nearest - max(1, o.reach - 35)))
		t.follow = (finite(t.first.speed) and t.first.speed or 270) * (3.25 - lag) + o.reach - 35
		if (o.safe and not o.safe(o.x, o.y)) or not valid_leg(t, o, t.start, sp * 2 + 35, true) then return nil, "unsafe" end
		local nearby, routes = {}, {}
		for _, row in ipairs(all) do
			if row.c.id ~= first.c.id and dist(t.start, row.c) <= t.walk1 + t.walk2 + max(t.q, t.w + t.dash) + 850
				and (not row.c.team or not first.c.team or first.c.team == row.c.team) then
				nearby[#nearby + 1] = row
			end
		end
		for _, b in ipairs(nearby) do
			for _, c in ipairs(nearby) do
				if b.c.id ~= c.c.id and (not b.c.team or not c.c.team or b.c.team == c.c.team) then
					add_route(t, first, b, c, routes)
				end
			end
		end
		return choose(t, routes)
	end
end

local URN_FAMILY = {
	item_urn_of_shadows = true,
	item_spirit_vessel = true,
	item_essence_distiller = true,
}

function H.urn_ready(me, now)
	local ord = state.orders
	for name in pairs(URN_FAMILY) do
		if now and now < (ord.sent_name[name] or 0) then return false end
		local it = NPC.GetItem(me, name, true)
		if it and Entity.IsAbility(it) then
			if now and (now < (ord.sent[it] or 0) or now < (ord.observed_cast[it] or 0)) then return false end
			if (type(Item.IsItemEnabled) ~= "function" or Item.IsItemEnabled(it)) and (Ability.GetCooldown(it) or 0) > 0 then return false end
		end
	end
	return true
end

function H.item_is_neutral(name)
	return K.NEUTRAL_TIPS[name] ~= nil
end

function H.item_norm_name(name)
	if name == "item_dagon_2" or name == "item_dagon_3" or name == "item_dagon_4" or name == "item_dagon_5" then
		return "item_dagon"
	end
	return name
end

function H.item_allowed_combo(name)
	if not name or not cfg.items_enable then
		return false
	end
	if H.item_is_neutral(name) then
		return cfg.neutrals_enable and (ui.neutral_items:Get(name) == true)
	end
	return ui.combo_items:Get(H.item_norm_name(name)) == true
end

function H.item_permission_mask(name)
	local mask = 0
	if not name then return 0 end
	local norm = H.item_norm_name(name)
	if H.item_is_neutral(name) then
		if ui.neutral_items:Get(name) == true then
			return 2
		end
		return 0
	end
	if not K.LINKEN_FORBIDDEN[norm] and ui.linken_items:Get(norm) == true then
		mask = mask + 1
	end
	if ui.combo_items:Get(norm) == true then
		mask = mask + 2
	end
	return mask
end

function H.flicker_safe(me, item, now)
	local zones = H.get_danger_zones(me, now)
	local f = state.enemy_fountain_pos
	if #zones == 0 and not f then return true end
	local mx, my = H.unit_xy(me)
	if not mx then return false end
	local reach = H.positive_special(item, "max_range", 600)
	local pad = 24
	if NPC.IsRunning(me) then pad = pad + (NPC.GetMoveSpeed(me) or 0) * H.get_ping() end
	local dir
	for i = 0, #zones do
		local z = i == 0 and f or zones[i]
		if z and (i == 0 or not z.contact or z.contact + 0.035 >= H.get_ping()) then
			local r = (i == 0 and 1050 or z.r) + pad
			local dx, dy = z.x - mx, z.y - my
			if dx*dx + dy*dy <= (r + reach) * (r + reach) then
				if not dir then
					local rot = Entity.GetRotation(me)
					dir = rot and type(rot.GetForward) == "function" and rot:GetForward() or nil
				end
				if (not z.contact or dx * dx + dy * dy > z.r * z.r) and (not dir or dx * dir.x + dy * dir.y >= -r) then return false end
			end
		end
	end
	return true
end

function H.find_ready_item(me, name, mana, now, allow_no_charges)
	if not me or not name then return nil end
	local it = NPC.GetItem(me, name, true)
	if not it or not Entity.IsAbility(it) then
		return nil
	end
	if type(Item.IsItemEnabled) == "function" and not Item.IsItemEnabled(it) then
		return nil
	end
	if not Ability.IsCastable(it, mana or 0) then
		return nil
	end
	if Ability.CanBeExecuted(it) ~= -1 or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_MUTED) then
		return nil
	end
	local sent = state.orders.sent[it]
	if sent and now and now < sent then
		return nil
	end
	local obs = state.orders.observed_cast[it]
	if obs and now and now < obs then
		return nil
	end
	if not allow_no_charges and (name == "item_blood_grenade" or URN_FAMILY[name]) and (Ability.GetCurrentCharges(it) or 0) <= 0 then
		return nil
	end
	if URN_FAMILY[name] and not H.urn_ready(me, now) then
		return nil
	end
	if name == "item_flicker" and not H.flicker_safe(me, it, now) then return nil end
	return it
end

function H.find_ready_dagon(me, mana, now)
	local names = { "item_dagon_5", "item_dagon_4", "item_dagon_3", "item_dagon_2", "item_dagon" }
	for i = 1, #names do
		local it = H.find_ready_item(me, names[i], mana, now)
		if it then return it, names[i] end
	end
	return nil, nil
end

function H.blink_cast_range(me, it, nm)
	local rng = 0
	if it and Entity.IsAbility(it) and type(Ability.GetLevelSpecialValueFor) == "function" then
		rng = Ability.GetLevelSpecialValueFor(it, "blink_range", -1) or 0
	end
	if rng < 900 then
		rng = (nm == "item_arcane_blink") and 1400 or 1200
	end
	return rng
end

function H.find_ready_blink(me, mana, now)
	local names = { "item_arcane_blink", "item_swift_blink", "item_overwhelming_blink", "item_blink" }
	for i = 1, #names do
		local nm = names[i]
		if H.item_allowed_combo(nm) then
			local it = H.find_ready_item(me, nm, mana, now)
			if it then return it, nm end
		end
	end
	return nil, nil
end

function H.eff_cast_range(me, ab, target)
	local base = Ability.GetCastRange(ab) or 0
	if target and Entity.IsEntity(target) and Entity.GetTeamNum(target) ~= Entity.GetTeamNum(me) then
		local name = Ability.GetName(ab)
		if name == "item_force_staff" then
			base = H.positive_special(ab, "enemy_cast_range", 850)
		elseif name == "item_hurricane_pike" then
			base = H.positive_special(ab, "cast_range_enemy", 425)
		end
	end
	local bonus = NPC.GetCastRangeBonus(me) or 0
	return base + bonus
end

local function item_target_blocked(info)
	return info.invuln or info.untargetable or info.out_of_game or (info.banish_rem or 0) > 0
		or (info.borrowed and not info.is_channeling)
end

function H.item_impact_point(me, enemy, it, now)
	local mx, my = H.unit_xy(me)
	local ex, ey, ez = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return nil end
	local range = H.eff_cast_range(me, it, enemy)
	if range <= 0 then return nil end
	local nm = Ability.GetName(it)
	local cp = Ability.GetCastPoint(it, true) or 0
	local delay = H.get_ping()
	local radius, speed
	if nm == "item_blood_grenade" then
		delay = delay + (cp > 0 and cp or 0.20)
		radius = H.positive_special(it, "radius", 300)
		speed = H.positive_special(it, "speed", 1100)
	elseif nm == "item_fallen_sky" then
		delay = delay + cp + H.positive_special(it, "land_time", 1.0)
		radius = H.positive_special(it, "impact_radius", 315)
	elseif nm == "item_gungir" then
		delay = delay + cp + 0.15
		radius = H.positive_special(it, "radius", 340)
	elseif nm == "item_heavy_blade" then
		delay = delay + cp + 0.25
		radius = H.positive_special(it, "radius", 300)
	else
		return nil
	end
	local vx, vy = H.predicted_velocity(enemy, now)
	local impact = delay
	if speed then
		impact = delay + math.min(range, H.dist2d_xy(mx, my, ex, ey)) / speed
		for i = 1, 3 do
			local next_t = delay + math.min(range, H.dist2d_xy(mx, my, ex + vx * impact, ey + vy * impact)) / speed
			local delta = math.abs(next_t - impact)
			impact = next_t
			if delta < 0.001 then break end
		end
	end
	local ax, ay = ex + vx * impact, ey + vy * impact
	local dist = H.dist2d_xy(mx, my, ax, ay)
	if dist > range then
		ax, ay = mx + (ax - mx) * range / dist, my + (ay - my) * range / dist
	end
	if speed then impact = delay + math.min(dist, range) / speed end
	if H.dist2d_xy(ax, ay, ex + vx * impact, ey + vy * impact) > radius then return nil end
	local aim = Vector(ax, ay, ez or 0)
	if nm == "item_fallen_sky" then
		if H.dist2d_xy(mx, my, aim.x, aim.y) < 300 or H.is_pos_in_danger_zone(me, aim.x, aim.y, now, 24) then return nil end
		if GridNav and type(GridNav.IsTraversable) == "function" and not GridNav.IsTraversable(aim) then return nil end
	end
	return aim, impact
end

function H.count_allies_in_range(me, radius, injured_pct)
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return 0 end
	local my_team = Entity.GetTeamNum(me)
	local list = Heroes.InRadius(Vector(mx, my, mz or 0), radius, my_team, Enum.TeamType.TEAM_FRIEND, true, true)
	local cnt = 0
	if list then
		for i = 1, #list do
			local a = list[i]
			if a and Entity.IsEntity(a) and Entity.IsAlive(a) and not NPC.IsIllusion(a) then
				if not injured_pct then
					cnt = cnt + 1
				else
					local hp = Entity.GetHealth(a) or 0
					local mhp = math.max(1, Entity.GetMaxHealth(a) or 1)
					if (hp / mhp) * 100 <= injured_pct then
						cnt = cnt + 1
					end
				end
			end
		end
	end
	return cnt
end

function H.count_vulnerable_enemies(me, radius)
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return 0 end
	local my_team = Entity.GetTeamNum(me)
	local list = Heroes.InRadius(Vector(mx, my, mz or 0), radius, my_team, Enum.TeamType.TEAM_ENEMY, true, true)
	local cnt = 0
	if list then
		for i = 1, #list do
			local e = list[i]
			if H.is_valid_enemy_hero(e, my_team, false) then
				if not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE)
					and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
					and not NPC.HasModifier(e, "modifier_abaddon_borrowed_time")
				then
					cnt = cnt + 1
				end
			end
		end
	end
	return cnt
end

function H.count_capable_threats(me, radius)
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return 0 end
	return H.count_capable_threats_at(me, mx, my, mz, radius)
end

function H.count_capable_threats_at(me, x, y, z, radius)
	local my_team = Entity.GetTeamNum(me)
	local list = Heroes.InRadius(Vector(x, y, z or 0), radius, my_team, Enum.TeamType.TEAM_ENEMY, true, true)
	local cnt = 0
	if list then
		for i = 1, #list do
			local e = list[i]
			if H.is_valid_enemy_hero(e, my_team, false) then
				if not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_STUNNED)
					and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_HEXED)
					and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
				then
					cnt = cnt + 1
				end
			end
		end
	end
	return cnt
end

function H.try_break_linken(me, enemy, enemy_info, mana, now, skip_items)
	if not enemy_info or not enemy_info.linken then
		if enemy then state.linken_pop_pending[enemy] = nil end
		return false
	end
	if not cfg.items_enable or not cfg.linken_enable or item_target_blocked(enemy_info) then
		return false
	end
	local pend = state.linken_pop_pending[enemy]
	if pend and now < pend then
		return false
	end
	if cfg.reflect_safe and enemy_info.lotus then
		H.trace("linken_pop", enemy, "SKIP", "lotus", now)
		return false
	end
	local mx, my = H.unit_xy(me)
	local ex, ey = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return false end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	local ping = H.get_ping()
	local list = ui.linken_items:ListEnabled()
	if type(list) == "table" then
		for i = 1, #list do
			local nm = list[i]
			if nm and not K.LINKEN_FORBIDDEN[nm] and not (skip_items and skip_items[nm]) then
				local skip_force = enemy_info.allied_big_cc and (nm == "item_force_staff" or nm == "item_hurricane_pike" or nm == "item_cyclone" or nm == "item_wind_waker")
				if not skip_force then
					local it = (nm == "item_dagon") and H.find_ready_dagon(me, mana, now) or H.find_ready_item(me, nm, mana, now)
					if it then
						local rng = H.eff_cast_range(me, it, enemy)
						if dist <= rng then
							if nm == "item_disperser" and state.active_mode == "COMBO" and not H.slot_steps_active()
								and not enemy_info.is_channeling and not enemy_info.is_tp and H.item_allowed_combo(nm)
								and H.cleanse_control(me, H.inspect_self(me, now), now) then
								return false
							end
							if H.issue_cast_target(it, enemy, now, false, "linken_pop") then
								local cp = Ability.GetCastPoint(it, true) or 0
								local travel = 0
								if nm == "item_rod_of_atos" or nm == "item_nullifier" or nm == "item_harpoon" then
									local speed = nm == "item_harpoon" and 2000 or (nm == "item_nullifier" and 1800 or 1400)
									travel = dist / H.positive_special(it, "projectile_speed", speed)
								end
								state.linken_pop_pending[enemy] = now + cp + travel + ping + 0.18
								return true
							end
						end
					end
				end
			end
		end
	end
	if cfg.linken_talon_pop and state.stance == "sai" and H.ab_enabled_in_ui("kez_talon_toss") then
		local toss = state.ab.toss
		if toss and H.ab_ready(toss, mana, now) and dist <= H.eff_cast_range(me, toss) then
			if H.issue_cast_target(toss, enemy, now, false, "linken_talon") then
				local cp = Ability.GetCastPoint(toss, true) or 0.2
				state.linken_pop_pending[enemy] = now + cp + (dist / H.positive_special(toss, "speed", 2000)) + ping + 0.18
				return true
			end
		end
	end
	return false
end

function H.try_blood_grenade(me, enemy, enemy_info, self_info, mana, now)
	if not H.item_allowed_combo("item_blood_grenade") then return false end
	if now < (state.grenade_flight_until or 0) then return false end
	local it = H.find_ready_item(me, "item_blood_grenade", mana, now)
	if not it then return false end
	local charges = Ability.GetCurrentCharges(it) or 0
	if charges <= 0 then return false end
	local bonus_loss = (charges == 1) and 50 or 0
	local hp_after = (self_info.hp or 0) - 75 - bonus_loss
	if hp_after < (cfg.grenade_hp or 250) then
		H.trace("item_blood_grenade", enemy, "SKIP", "low_hp", now)
		return false
	end
	if enemy_info.debuff_immune or enemy_info.borrowed or item_target_blocked(enemy_info) then return false end
	local pred, impact = H.item_impact_point(me, enemy, it, now)
	if not pred then return false end
	if H.issue_cast_pos(it, pred, now, false, "grenade") then
		state.grenade_flight_until = now + impact + 0.25
		return true
	end
	return false
end

function H.try_distiller_ally_heal(me, now)
	if not cfg.distiller_ally then return false end
	if now < (state.manual_pause_until or 0) or now < (state.dodge_move_until or 0)
		or now < (state.claw_flight_until or 0) or now < (state.escape_claw_until or 0)
		or now < (state.cast_lock_until or 0) or now < (state.orders.next_order_at or 0)
		or now < (state.pending_atk_until or 0) or now < (state.attack_swing_until or 0)
		or (state.dodger_yield and now < (state.dodger_yield.deadline or 0))
		or (cfg.invis_guard and now < (state.invis_guard_until or 0))
	then return false end
	local it = H.find_ready_item(me, "item_essence_distiller", NPC.GetMana(me) or 0, now)
	if not it then return false end
	if H.is_self_channeling_or_tp(me) or H.is_parrying(me) or H.is_in_raptor_dance(me) or H.is_any_kez_cast_phase(me) then return false end
	if H.foreign_busy(me, now) then return false end
	if H.inspect_self(me, now).in_fountain then return false end
	local s = Enum.ModifierState
	if NPC.HasState(me, s.MODIFIER_STATE_INVISIBLE)
		or NPC.HasState(me, s.MODIFIER_STATE_STUNNED)
		or NPC.HasState(me, s.MODIFIER_STATE_HEXED)
		or NPC.HasState(me, s.MODIFIER_STATE_MUTED)
		or (s.MODIFIER_STATE_NIGHTMARED and NPC.HasState(me, s.MODIFIER_STATE_NIGHTMARED))
		or (s.MODIFIER_STATE_COMMAND_RESTRICTED and NPC.HasState(me, s.MODIFIER_STATE_COMMAND_RESTRICTED))
		or (s.MODIFIER_STATE_OUT_OF_GAME and NPC.HasState(me, s.MODIFIER_STATE_OUT_OF_GAME))
	then
		return false
	end
	local rng = H.eff_cast_range(me, it)
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return false end
	local my_team = Entity.GetTeamNum(me)
	local allies = Heroes.InRadius(Vector(mx, my, mz or 0), rng, my_team, Enum.TeamType.TEAM_FRIEND, true, true)
	if not allies then return false end
	local best = nil
	local best_pct = cfg.distiller_ally_hp or 55
	for i = 1, #allies do
		local a = allies[i]
		local ax, ay = H.unit_xy(a)
		local ally_fountain = ax and NPC.HasModifier(a, "modifier_fountain_aura_buff")
			and state.fountain_pos and H.dist2d_xy(ax, ay, state.fountain_pos.x, state.fountain_pos.y) <= 1200
		if a and Entity.IsEntity(a) and Entity.IsAlive(a) and not Entity.IsDormant(a) and not NPC.IsIllusion(a)
			and not NPC.HasState(a, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
			and not ally_fountain
			and not (Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME ~= nil and NPC.HasState(a, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME))
			and not (Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE ~= nil and NPC.HasState(a, Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE))
		then
			if not NPC.HasModifier(a, "modifier_item_essence_distiller_heal") then
				local hp = Entity.GetHealth(a) or 0
				local mhp = math.max(1, Entity.GetMaxHealth(a) or 1)
				local pct = (hp / mhp) * 100
				if pct <= best_pct and not H.healing_disabled(a) then
					best_pct = pct
					best = a
				end
			end
		end
	end
	if best then
		for _, until_at in pairs(state.orders.observed_cast) do
			if now < until_at then return false end
		end
		return H.issue_cast_target(it, best, now, false, "distiller_heal")
	end
	return false
end

function H.satanic_melee_reach(me, self_info)
	local atk_r = (NPC.GetAttackRange(me) or 150) + (NPC.GetAttackRangeBonus(me) or 0)
	return atk_r + ((self_info and self_info.rooted) and 45 or 110)
end

function H.bleed_reason(me, enemy, enemy_info, self_info, exec)
	local stacks = enemy_info.katana_stacks or 0
	local rem = enemy_info.katana_bleed_rem or 0
	local heal = stacks >= 150 and self_info.has_shard and self_info.hp_pct <= (cfg.katana_shard_heal_hp or 40)
	local burst = stacks >= (cfg.katana_min_stacks or 350) and rem <= 1.8
	if (not heal and not burst) or rem <= 0 or enemy_info.no_damage then return end
	local kat = state.ab.katana
	if not kat or not Entity.IsAbility(kat) or (Ability.GetLevel(kat) or 0) < 1 then return end
	local ping = H.get_ping()
	local eta = ping + (Ability.GetCastPoint(kat, true) or 0) + H.face_time(me, enemy)
	if state.stance ~= "katana" then eta = eta + math.max(0.12, ping) end
	if rem <= eta then return end
	if heal and not H.healing_disabled(me) and (exec or H.calc_katana_execute(me, enemy, enemy_info)).burst_net > 0 then return "shard_heal" end
	if burst then return "bleed_burst" end
end

function H.satanic_reflect_gap(me, enemy, own, now, info)
	if not own.satanic_active or not H.lethal_attack_return(me, enemy, own, now) then return false, nil end
	if own.silenced or own.disarmed then return true, nil end
	local ab = state.ab
	if state.stance ~= "katana" and not H.ab_ready(ab.switch, 0, now) then return true, nil end
	info = info or H.inspect_enemy(me, enemy, now)
	local function plan_has_step(nm)
		local plan = state.custom_plan or state.locked_plan
		if state.active_mode ~= "COMBO" or not plan or not plan.actions or (state.custom_step_idx or 1) > #plan.actions then return true end
		if plan.strict then return plan.actions[state.custom_step_idx or 1] == nm end
		for pi = (state.custom_step_idx or 1), #plan.actions do
			if plan.actions[pi] == nm then return true end
		end
		return false
	end
	if H.ab_off_cd(ab.raptor, own.mana) then
		local val = H.calc_raptor_value(me, now, { target = enemy })
		local combo_rap = state.active_mode == "COMBO" and H.ab_enabled_in_ui("kez_raptor_dance") and plan_has_step("kez_raptor_dance") and H.raptor_allowed(me, enemy, info, own, val, own.mana)
		local save_rap = cfg.auto_save and cfg.save_use_raptor and val.real_count >= 1 and not H.raptor_reflect_unsafe(val, own)
		if (combo_rap or save_rap) and val.tgt_hits > 0 and not val.bm_danger then return false, "raptor" end
	end
	if state.active_mode == "COMBO" and not own.rooted and not own.coiled
		and H.ab_enabled_in_ui("kez_echo_slash") and plan_has_step("kez_echo_slash") and H.ab_off_cd(ab.echo, own.mana)
		and H.echo_can_connect(me, enemy, info, now) then
		local echo = H.echo_slash_check(me, enemy, info, own, now)
		if echo.safe and echo.in_range and echo.aligned then return false, "echo" end
	end
	if own.has_shard and plan_has_step("kez_kazurai_katana") and H.bleed_reason(me, enemy, info, own) and H.can_finish_behind_e(me, enemy, info, own, own.mana, now, info.katana_bleed_rem) then
		local x, y = H.unit_xy(me)
		local tx, ty = H.unit_xy(enemy)
		if x and tx and H.dist2d_xy(x, y, tx, ty) <= H.katana_e_range(me) then return false, "katana" end
	end
	return true, nil
end

local function blink_for_katana_e(me, enemy, enemy_info, self_info, mana, now, dist)
	if not cfg.blink_behind_e or not self_info.has_shard or enemy_info.no_damage then return false end
	if dist <= H.katana_e_range(me) and H.is_behind_target(me, enemy, 52.5) then return false end
	local channel = enemy_info.is_channeling and enemy_info.channel_rem > 0
	if not channel and (enemy_info.katana_stacks or 0) <= 0 then return false end
	local rem = channel and enemy_info.channel_rem or enemy_info.katana_bleed_rem
	if not H.can_finish_behind_e(me, enemy, enemy_info, self_info, mana, now, rem) then return false end
	return channel or H.bleed_reason(me, enemy, enemy_info, self_info) ~= nil or H.calc_katana_execute(me, enemy, enemy_info).lethal
end

function H.keep_satanic_window(me, enemy, own, info, dist, now)
	if own.rooted or own.silenced or own.disarmed or not (own.satanic_active
		or (state.save_last_kind == "satanic" and now < (state.save_active_until or 0))) then return false end
	local reach = H.satanic_melee_reach(me, own)
	if dist > reach then return true end
	if info.blade_mail and H.satanic_reflect_gap(me, enemy, own, now, info) then return false end
	if H.satanic_target(me, enemy, own, now, info) then return true end
	local team = Entity.GetTeamNum(me)
	local p = Entity.GetAbsOrigin(me)
	local list = p and Heroes.InRadius(p, reach, team, Enum.TeamType.TEAM_ENEMY, true, true)
	for i = 1, list and #list or 0 do
		local u = list[i]
		if u ~= enemy and H.is_valid_enemy_hero(u, team, false) and H.satanic_target(me, u, own, now)
			and not H.lethal_attack_return(me, u, own, now) then return true end
	end
	return false
end

function H.satanic_cleanse(me, own, now)
	if not own.disarmed and not own.rooted and not own.silenced then return false end
	if H.healing_disabled(me) or (own.disarmed and NPC.HasModifier(me, "modifier_heavens_halberd_debuff")) then return false end
	if H.cleanse_control(me, own, now) then return true end
	if not own.disarmed then return false end
	local debuff = NPC.GetModifier(me, "modifier_invoker_deafening_blast_disarm") or NPC.GetModifier(me, "modifier_oracle_fates_edict")
	return debuff and (Modifier.GetDieTime(debuff) or 0) > now + H.get_ping() + 0.06
end

function H.bkb_engage_needed(me, enemy, own, info, dist, now, from, landing)
	if math.max(from, landing) >= 2 then return true end
	if from < 1 and (landing < 1 or cfg.bkb_smart) then return false end
	if cfg.bkb_smart and own.hp * 100 > own.max_hp * 58 and not info.blade_mail and not own.rooted then
		if not own.silenced or NPC.HasModifier(me, "modifier_doom_bringer_doom")
			or NPC.HasModifier(me, "modifier_doom_bringer_doom_aura_enemy") or NPC.HasModifier(me, "modifier_item_mask_of_madness_berserk") then return false end
	end
	return not H.keep_satanic_window(me, enemy, own, info, dist, now)
end

do
	local function dual_target(me, enemy, own, info, dist, item, now)
		if not info.has_dispellable_save or state.active_mode ~= "COMBO" or H.slot_steps_active()
			or state.target ~= enemy or not own.basic_complete or own.basic_relief <= 0.25 or own.hp_pct <= 58
			or own.invis or own.debuff_immune or own.disarmed or own.coiled or own.ruptured or own.muted
			or info.is_tp or info.is_channeling or info.linken or info.lotus or info.debuff_immune or info.blade_mail or info.no_damage
			or info.nullify_rem or item_target_blocked(info) or not H.is_valid_enemy_hero(enemy, Entity.GetTeamNum(me), false)
			or type(NPC.IsVisible) ~= "function" or not NPC.IsVisible(enemy)
			or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_INVISIBLE) then return false end
		local tc, ping = state.tick_cache, H.get_ping()
		local ally = tc.ally_cleanse
		if (ally and ally.me == me and now >= ally.at and now <= ally.hit + 0.06 and ally.hit - now <= ping + 0.18)
			or ping > 0.18 or tc.cleanse_danger_at == now or now < (tc.cleanse_unknown_until or 0)
			or (tc.save_pending and now < tc.save_pending.deadline) or next(state.dodge_projs) or next(state.incoming)
			or now < (state.save_active_until or 0) or now < (state.dodge_save_grace_until or 0) then return false end
		local mirror = NPC.GetItem(enemy, "item_mirror_shield", true)
		if mirror and Entity.IsAbility(mirror) and (Ability.GetCooldown(mirror) or 0) <= ping + 0.12 then return false end
		local pos = Entity.GetAbsOrigin(enemy)
		if not pos or type(NPC.FindRotationAngle) ~= "function" or type(NPC.GetTimeToFacePosition) ~= "function" or (NPC.GetTimeToFacePosition(me, pos) or 1) > 0.02
			or (NPC.FindRotationAngle(me, pos) or 1) > 0.12 then return false end
		local eta = ping + (Ability.GetCastPoint(item, true) or 0) + 0.06
		local drift = NPC.IsRunning(enemy) and (NPC.GetMoveSpeed(enemy) or 550) * eta or 0
		if dist + drift + 32 > H.eff_cast_range(me, item, enemy) or H.can_answer_soon(enemy, info, own, dist, eta + 0.12)
			or H.count_capable_threats(me, math.max(600, dist + 40)) ~= 1 then return false end
		local buff = NPC.GetModifier(enemy, "modifier_item_ghost_state") or NPC.GetModifier(enemy, "modifier_ghost_state")
			or NPC.GetModifier(enemy, "modifier_windrunner_windrun")
		if not buff or (Modifier.GetDieTime(buff) or 0) <= now + eta + 0.15 or (Modifier.IsDebuff and Modifier.IsDebuff(buff))
			or (Modifier.GetProvidedByAura and Modifier.GetProvidedByAura(buff)) then return false end
		local source = Modifier.GetAbility and Modifier.GetAbility(buff)
		if source and Entity.IsAbility(source) then
			if Enum.DispellableTypes and Ability.GetDispellableType
				and Ability.GetDispellableType(source) ~= Enum.DispellableTypes.SPELL_DISPELLABLE_YES then return false end
			if Ability.GetName(source) == "windrunner_windrun" and (Ability.GetLevelSpecialValueFor(source, "cannot_be_dispelled", -1) or 0) > 0 then return false end
		end
		return true
	end

	function H.cleanse_disperser(me, enemy, own, info, dist, item, now, both_only)
		if dual_target(me, enemy, own, info, dist, item, now) then
			return H.issue_cast_target(item, enemy, now, false, "disperser_both")
		end
		if both_only then return false end
		return H.issue_cast_target(item, me, now, false, "disperser_self")
	end
end

function H.dispel_active_save(me, enemy, info, item, now, dist)
	local ord = state.orders
	if not info.is_channeling and ord.last_action == "item_disperser" and ord.last_target == enemy
		and now < (ord.sent_name.item_disperser or 0) then return false end
	if state.active_mode == "COMBO" and not H.slot_steps_active() and info.has_dispellable_save and H.item_allowed_combo("item_disperser") then
		local own = H.inspect_self(me, now)
		if H.cleanse_control(me, own, now) then
			local disp = H.find_ready_item(me, "item_disperser", own.mana, now)
			if disp and H.cleanse_disperser(me, enemy, own, info, dist, disp, now, true) then return true end
		end
	end
	if dist > H.eff_cast_range(me, item, enemy) then return false end
	local speed = H.positive_special(item, "projectile_speed", 1800)
	local eta = H.get_ping() + H.face_time(me, enemy) + (Ability.GetCastPoint(item, true) or 0) + dist / speed
	if info.debuff_immune and (not info.immune_rem or info.immune_rem + 0.045 >= eta) then return false end
	if info.nullify_rem and info.nullify_rem >= eta then return false end
	if info.dispel_rem and info.dispel_rem <= eta + 0.045 then return false end
	if H.issue_cast_target(item, enemy, now, false, "nullify_save") then
		state.nullify_watch = { enemy = enemy, owner = me, item = item, hit = now + eta, sent = now, serial = state.orders.serial }
		return true
	end
	return false
end

function H.await_dispel(me, enemy, info, own, dist, now)
	local w = state.nullify_watch
	if not w or w.owner ~= me or w.enemy ~= enemy or w.serial ~= state.orders.serial or now < w.sent
		or now >= w.hit + 0.07 or not Entity.IsAbility(w.item) or info.is_channeling or not info.aeon then return false end
	if now > w.sent + H.get_ping() + 0.10 and (Ability.GetCooldown(w.item) or 0) <= 0.05 then return false end
	return not H.can_answer_soon(enemy, info, own, dist, w.hit - now + 0.12)
end

function H.try_combat_items(me, enemy, enemy_info, self_info, mana, now, phase, skip_items)
	if not cfg.items_enable or self_info.muted then return false end
	local function skipped(nm)
		return skip_items ~= nil and skip_items[nm] == true
	end
	local mx, my, mz = H.unit_xy(me)
	local ex, ey, ez = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return false end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	local blocked_hard = (state.orders.observed_hard_cc[enemy] and now < state.orders.observed_hard_cc[enemy])
		or (state.orders.observed_cc[enemy] and now < state.orders.observed_cc[enemy])
	local blocked_root = state.orders.observed_root and state.orders.observed_root[enemy] and now < state.orders.observed_root[enemy]
	local blocked_sil = state.orders.observed_silence[enemy] and now < state.orders.observed_silence[enemy]
	local blocked_target = item_target_blocked(enemy_info)

	if phase == "pre_engage" then
		local blink, blink_nm = nil, nil
		local tp_leaving = enemy_info.is_tp and (enemy_info.channel_rem or 0) <= H.get_ping() + 0.14
		local can_blink_move = not blocked_target and not tp_leaving and not self_info.rooted and not self_info.coiled and not (cfg.rupture_safe and self_info.ruptured)
		local blink_min = cfg.blink_min_dist or 320
		local blink_max = cfg.blink_max_dist or 1200
		local blink_rng = 0
		if can_blink_move then
			blink, blink_nm = H.find_ready_blink(me, mana, now)
			if blink and skipped(blink_nm) then
				blink, blink_nm = nil, nil
			end
			if blink then
				blink_rng = H.blink_cast_range(me, blink, blink_nm)
			end
		end
		local planned_bpos = nil
		local planned_reason = nil
		if blink ~= nil and dist >= blink_min and dist <= blink_max then
			local max_jump = math.min(blink_max, blink_rng)
			local rear = blink_for_katana_e(me, enemy, enemy_info, self_info, mana - (Ability.GetManaCost(blink) or 0), now, dist)
			if rear then
				local behind_pos = H.find_behind_blink_pos(me, enemy, max_jump, now)
				if behind_pos then
					planned_bpos = behind_pos
					planned_reason = blink_nm .. "_behind_e"
				end
			end
			if not planned_bpos and not rear then
				local want_d = math.max(0, dist - 105)
				if want_d > max_jump then want_d = max_jump end
				if want_d >= blink_min - 105 and want_d > 100 then
					local nx, ny = (ex - mx) / dist, (ey - my) / dist
					local tx, ty = mx + nx * want_d, my + ny * want_d
					if not H.is_pos_in_danger_zone(me, tx, ty, now, 24) then
						local bpos = Vector(tx, ty, ez or mz or 0)
						if not (GridNav and type(GridNav.IsTraversable) == "function") or GridNav.IsTraversable(bpos) then
							planned_bpos = bpos
							planned_reason = blink_nm
						end
					end
				end
			end
		end
		if cfg.bkb_smart and not planned_bpos and not skip_items and (self_info.silenced or self_info.rooted)
			and H.prefer_basic_cleanse(me, enemy, self_info, enemy_info, dist, now) then return true end
		if not skipped("item_black_king_bar") and H.item_allowed_combo("item_black_king_bar") and not self_info.debuff_immune then
			local bkb = H.find_ready_item(me, "item_black_king_bar", mana, now)
			if bkb then
				local bkb_r = cfg.bkb_distance or 600
				local threats_me = H.count_capable_threats_at(me, mx, my, mz, bkb_r)
				local threats_dst = planned_bpos and H.count_capable_threats_at(me, planned_bpos.x, planned_bpos.y, planned_bpos.z, bkb_r) or 0
				local need_bkb = H.bkb_engage_needed(me, enemy, self_info, enemy_info, dist, now, threats_me, threats_dst)
				if need_bkb then
					return H.issue_cast_no_target(me, bkb, now, false, "bkb_engage")
				end
			end
		end
		if planned_bpos then
			if not skipped("item_sheepstick") and H.try_open_hex(me, enemy, enemy_info, self_info, dist, mana, now, blink, planned_bpos) then return true end
			local sent = H.issue_cast_pos(blink, planned_bpos, now, false, planned_reason)
			if sent and planned_reason == blink_nm .. "_behind_e" and not enemy_info.is_channeling then
				local ping = H.get_ping()
				state.blink_intent = { target = enemy, pos = planned_bpos, land_by = now + ping + 0.09, expires = now + 2 * ping + 0.32 }
			end
			return sent
		end
		if not skipped("item_phase_boots") and H.item_allowed_combo("item_phase_boots") and dist > 210 and not self_info.rooted then
			local pb = H.find_ready_item(me, "item_phase_boots", mana, now)
			if pb then
				return H.issue_cast_no_target(me, pb, now, false, "phase_chase")
			end
		end
		if not blocked_target and not enemy_info.borrowed and not skipped("item_harpoon") and H.item_allowed_combo("item_harpoon") and not self_info.coiled and not enemy_info.debuff_immune and not enemy_info.linken and not (cfg.reflect_safe and enemy_info.lotus) and not (cfg.rupture_safe and self_info.ruptured) and not H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 24) then
			local hp_it = H.find_ready_item(me, "item_harpoon", mana, now)
			if hp_it and dist > 250 and dist <= H.eff_cast_range(me, hp_it) then
				return H.issue_cast_target(hp_it, enemy, now, false, "harpoon")
			end
		end
		return false
	end

	if phase == "lockdown" then
		if enemy_info.is_tp and enemy_info.channel_rem > 0 and enemy_info.channel_rem <= (H.get_ping() + 0.08) then
			return false
		end
		local prevent_target = blocked_target or (cfg.reflect_safe and enemy_info.lotus)
		local hard_cc_rem = math.max(enemy_info.stun_rem or 0, enemy_info.hex_rem or 0)
		if not enemy_info.borrowed and not skipped("item_nullifier") and H.item_allowed_combo("item_nullifier") and not enemy_info.linken and not prevent_target then
			if enemy_info.aeon or enemy_info.has_dispellable_save then
				local nf = H.find_ready_item(me, "item_nullifier", mana, now)
				if nf and H.dispel_active_save(me, enemy, enemy_info, nf, now, dist) then return true end
			end
		end
		if H.await_dispel(me, enemy, enemy_info, self_info, dist, now) then return true end
		if not blocked_hard and not enemy_info.linken and not prevent_target then
			if not skipped("item_abyssal_blade") and H.item_allowed_combo("item_abyssal_blade") and hard_cc_rem < 0.35 then
				local ab = H.find_ready_item(me, "item_abyssal_blade", mana, now)
				if ab and dist <= H.eff_cast_range(me, ab) then
					return H.issue_cast_target(ab, enemy, now, false, "abyssal")
				end
			end
			if not enemy_info.debuff_immune then
				if not skipped("item_sheepstick") and H.item_allowed_combo("item_sheepstick") and hard_cc_rem < 0.35 then
					local hx = H.find_ready_item(me, "item_sheepstick", mana, now)
					if hx and dist <= H.eff_cast_range(me, hx) then
						return H.issue_cast_target(hx, enemy, now, false, "hex")
					end
				end
				if enemy_info.is_channeling and enemy_info.channel_rem > 0.25 and not enemy_info.allied_big_cc and hard_cc_rem < 0.25 then
					if not skipped("item_wind_waker") and H.item_allowed_combo("item_wind_waker") then
						local ww = H.find_ready_item(me, "item_wind_waker", mana, now)
						if ww and dist <= H.eff_cast_range(me, ww) then
							return H.issue_cast_target(ww, enemy, now, false, "wind_waker_cancel")
						end
					end
					if not skipped("item_cyclone") and H.item_allowed_combo("item_cyclone") then
						local cyc = H.find_ready_item(me, "item_cyclone", mana, now)
						if cyc and dist <= H.eff_cast_range(me, cyc) then
							return H.issue_cast_target(cyc, enemy, now, false, "eul_cancel")
						end
					end
				end
				if not blocked_sil and not enemy_info.is_tp and hard_cc_rem < 0.50 and enemy_info.silence_rem < 0.5 then
					local bt = (not skipped("item_bloodthorn")) and H.item_allowed_combo("item_bloodthorn") and H.find_ready_item(me, "item_bloodthorn", mana, now) or nil
					if bt and dist <= H.eff_cast_range(me, bt) then
						return H.issue_cast_target(bt, enemy, now, false, "bloodthorn")
					end
					local orc = (not skipped("item_orchid")) and H.item_allowed_combo("item_orchid") and H.find_ready_item(me, "item_orchid", mana, now) or nil
					if orc and dist <= H.eff_cast_range(me, orc) then
						return H.issue_cast_target(orc, enemy, now, false, "orchid")
					end
				end
				if not enemy_info.is_tp and not blocked_root and not skipped("item_gungir") and H.item_allowed_combo("item_gungir") and enemy_info.root_rem < 0.35 and hard_cc_rem < 0.35 then
					local gg = H.find_ready_item(me, "item_gungir", mana, now)
					if gg then
						local pred, impact = H.item_impact_point(me, enemy, gg, now)
						if pred and H.issue_cast_pos(gg, pred, now, false, "gungir") then
							local ut = now + impact + 0.22
							state.orders.observed_root[enemy] = math.max(state.orders.observed_root[enemy] or 0, ut)
							return true
						end
					end
				end
				if not enemy_info.is_tp and not blocked_root and not skipped("item_rod_of_atos") and H.item_allowed_combo("item_rod_of_atos") and enemy_info.root_rem < 0.35 and hard_cc_rem < 0.35 then
					local ra = H.find_ready_item(me, "item_rod_of_atos", mana, now)
					if ra and dist <= H.eff_cast_range(me, ra) then
						return H.issue_cast_target(ra, enemy, now, false, "atos")
					end
				end
			end
		end
		if not skipped("item_disperser") and H.item_allowed_combo("item_disperser") then
			local disp = H.find_ready_item(me, "item_disperser", mana, now)
			if disp then
				if H.cleanse_control(me, self_info, now) then
					return H.cleanse_disperser(me, enemy, self_info, enemy_info, dist, disp, now)
				elseif not enemy_info.debuff_immune and not enemy_info.linken and not prevent_target and dist <= H.eff_cast_range(me, disp) then
					return H.issue_cast_target(disp, enemy, now, false, "disperser_slow")
				end
			end
		end
		if not skipped("item_diffusal_blade") and H.item_allowed_combo("item_diffusal_blade") and not enemy_info.debuff_immune and not enemy_info.linken and not prevent_target then
			local df = H.find_ready_item(me, "item_diffusal_blade", mana, now)
			if df and dist <= H.eff_cast_range(me, df) then
				return H.issue_cast_target(df, enemy, now, false, "diffusal")
			end
		end
		return false
	end

	if phase == "burst_sustain" then
		blocked_target = blocked_target or enemy_info.borrowed
		local reflect = cfg.reflect_safe and enemy_info.lotus
		if not self_info.satanic_active and not blocked_target and not enemy_info.ethereal and self_info.hp_pct <= (cfg.satanic_hp or 48)
			and not self_info.rooted and not self_info.disarmed and H.item_allowed_combo("item_satanic")
			and dist <= H.satanic_melee_reach(me, self_info) and H.satanic_target(me, enemy, self_info, now, enemy_info)
			and not H.lethal_attack_return(me, enemy, self_info, now) then
			local sat = H.find_ready_item(me, "item_satanic", mana, now)
			if sat then
				if H.issue_cast_no_target(me, sat, now, false, "satanic") then
					state.save_last_kind = "satanic"
					state.save_active_until = math.max(state.save_active_until or 0, now + 1.6)
					return true
				end
			end
		end
		if H.item_allowed_combo("item_manta") then
			local manta = H.find_ready_item(me, "item_manta", mana, now)
			if manta and (H.cleanse_control(me, self_info, now) or (dist <= 260 and not self_info.invis
				and (now >= (state.tick_cache.keep_manta_until or 0) or H.spend_mode(enemy) == 0))) then
				return H.combo_manta(me, manta, now)
			end
		end
		if H.item_allowed_combo("item_blade_mail") and self_info.hp_pct <= (cfg.blade_mail_hp or 85) and dist <= 700 then
			local bm = H.find_ready_item(me, "item_blade_mail", mana, now)
			if bm then
				return H.issue_cast_no_target(me, bm, now, false, "blade_mail")
			end
		end
		if H.item_allowed_combo("item_bloodstone") and self_info.hp_pct <= (cfg.bloodstone_hp or 75) and dist <= 550 then
			local bs = H.find_ready_item(me, "item_bloodstone", mana, now)
			if bs then
				return H.issue_cast_no_target(me, bs, now, false, "bloodstone")
			end
		end
		if H.item_allowed_combo("item_shivas_guard") and H.count_vulnerable_enemies(me, 900) >= (cfg.team_shivas or 1) then
			local sh = H.find_ready_item(me, "item_shivas_guard", mana, now)
			if sh then
				return H.issue_cast_no_target(me, sh, now, false, "shivas")
			end
		end
		if not blocked_target and not enemy_info.debuff_immune and not enemy_info.linken and not reflect then
			if H.item_allowed_combo("item_spirit_vessel") and not enemy_info.has_vessel then
				local sv = H.find_ready_item(me, "item_spirit_vessel", mana, now)
				if sv and dist <= H.eff_cast_range(me, sv) then
					return H.issue_cast_target(sv, enemy, now, false, "vessel")
				end
			end
			if H.item_allowed_combo("item_urn_of_shadows") and not enemy_info.has_urn and not enemy_info.has_vessel then
				local urn = H.find_ready_item(me, "item_urn_of_shadows", mana, now)
				if urn and dist <= H.eff_cast_range(me, urn) then
					return H.issue_cast_target(urn, enemy, now, false, "urn")
				end
			end
			if H.item_allowed_combo("item_essence_distiller") and not enemy_info.has_distiller then
				local ed = H.find_ready_item(me, "item_essence_distiller", mana, now)
				if ed and dist <= H.eff_cast_range(me, ed) then
					return H.issue_cast_target(ed, enemy, now, false, "distiller_enemy")
				end
			end
			if H.item_allowed_combo("item_heavens_halberd") and dist <= 650 then
				local hh = H.find_ready_item(me, "item_heavens_halberd", mana, now)
				if hh and dist <= H.eff_cast_range(me, hh) then
					return H.issue_cast_target(hh, enemy, now, false, "halberd")
				end
			end
			if H.item_allowed_combo("item_skypiercer") then
				local sp = H.find_ready_item(me, "item_skypiercer", mana, now)
				if sp and dist <= H.eff_cast_range(me, sp) then
					return H.issue_cast_target(sp, enemy, now, false, "skypiercer")
				end
			end
			if H.item_allowed_combo("item_dagon") and not enemy_info.no_damage then
				local dg = H.find_ready_dagon(me, mana, now)
				if dg and dist <= H.eff_cast_range(me, dg) then
					return H.issue_cast_target(dg, enemy, now, false, "dagon")
				end
			end
		end
		if H.try_blood_grenade(me, enemy, enemy_info, self_info, mana, now) then
			return true
		end
		if not blocked_target and not enemy_info.ethereal and H.item_allowed_combo("item_mask_of_madness") and dist <= 260 and not self_info.disarmed then
			local mom = H.find_ready_item(me, "item_mask_of_madness", mana, now)
			if mom then
				local safe_ok = not cfg.mom_safe
				if not safe_ok then
					local ab = state.ab
					local key_ready = H.ab_off_cd(ab.echo, mana) or H.ab_off_cd(ab.raptor, mana) or H.ab_off_cd(ab.veil, mana) or H.ab_off_cd(ab.toss, mana)
					safe_ok = not key_ready
				end
				if safe_ok then
					return H.issue_cast_no_target(me, mom, now, false, "mom")
				end
			end
		end
		if H.item_allowed_combo("item_lotus_orb") and (self_info.hp_pct <= 60 or H.cleanse_control(me, self_info, now)) then
			local lo = H.find_ready_item(me, "item_lotus_orb", mana, now)
			if lo then
				return H.issue_cast_target(lo, me, now, false, "lotus_self")
			end
		end
		if H.item_allowed_combo("item_silver_edge") and dist > 260 and dist <= 750 and not self_info.invis then
			local se = H.find_ready_item(me, "item_silver_edge", mana, now)
			if se then
				return H.issue_cast_no_target(me, se, now, false, "silver_edge")
			end
		end
		if H.item_allowed_combo("item_invis_sword") and dist > 260 and dist <= 750 and not self_info.invis then
			local sb = H.find_ready_item(me, "item_invis_sword", mana, now)
			if sb then
				return H.issue_cast_no_target(me, sb, now, false, "shadow_blade")
			end
		end
		return false
	end
	return false
end

function H.try_team_items(me, self_info, mana, now)
	if not cfg.items_enable or self_info.muted then return false end
	if H.item_allowed_combo("item_pipe") and H.count_allies_in_range(me, 1200) >= (cfg.team_pipe or 1) then
		local it = H.find_ready_item(me, "item_pipe", mana, now)
		if it then return H.issue_cast_no_target(me, it, now, false, "pipe") end
	end
	if H.item_allowed_combo("item_crimson_guard") and H.count_allies_in_range(me, 1200) >= (cfg.team_crimson or 1) then
		local it = H.find_ready_item(me, "item_crimson_guard", mana, now)
		if it then return H.issue_cast_no_target(me, it, now, false, "crimson") end
	end
	if H.item_allowed_combo("item_guardian_greaves") then
		local inj = H.count_allies_in_range(me, 1200, 75)
		if inj >= (cfg.team_greaves or 2) or (self_info.hp_pct <= 55 and not H.healing_disabled(me)) or H.cleanse_control(me, self_info, now) then
			local it = H.find_ready_item(me, "item_guardian_greaves", mana, now)
			if it then return H.issue_cast_no_target(me, it, now, false, "greaves") end
		end
	end
	if H.item_allowed_combo("item_mekansm") then
		local inj = H.count_allies_in_range(me, 1200, 75)
		if inj >= (cfg.team_greaves or 2) or (self_info.hp_pct <= 55 and not H.healing_disabled(me)) then
			local it = H.find_ready_item(me, "item_mekansm", mana, now)
			if it then return H.issue_cast_no_target(me, it, now, false, "mek") end
		end
	end
	if H.item_allowed_combo("item_boots_of_bearing") and H.count_allies_in_range(me, 1200) >= (cfg.team_bearing or 2) then
		local it = H.find_ready_item(me, "item_boots_of_bearing", mana, now)
		if it then return H.issue_cast_no_target(me, it, now, false, "bearing") end
	end
	return false
end

function H.try_neutral_items(me, enemy, enemy_info, self_info, mana, now)
	if not cfg.items_enable or not cfg.neutrals_enable or self_info.muted then return false end
	local mx, my, mz = H.unit_xy(me)
	local ex, ey, ez = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return false end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	local mp = Vector(mx, my, mz or 0)

	local no_target_rules = {
		{ "item_minotaur_horn", function() return not self_info.debuff_immune and (self_info.hp_pct <= 65 or H.count_capable_threats(me, cfg.bkb_distance or 600) >= 1) end },
		{ "item_flicker", function() return not self_info.rooted and not self_info.coiled and not (cfg.rupture_safe and self_info.ruptured)
			and (self_info.hp_pct <= 45 or (self_info.hp_pct <= 70 and H.cleanse_control(me, self_info, now))) end },
		{ "item_ash_legion_shield", function() return dist <= 450 end },
		{ "item_kobold_cup", function() return dist <= 750 end },
		{ "item_jidi_pollen_bag", function(it)
			local r = (it and Entity.IsAbility(it) and Ability.GetLevelSpecialValueFor(it, "debuff_radius", -1)) or 0
			if r <= 0 then r = 900 end
			return dist <= math.max(300, r - 50) and (not enemy_info.borrowed or H.count_vulnerable_enemies(me, r) > 0)
		end },
		{ "item_metamorphic_mandible", function() return dist <= 600 and self_info.hp_pct <= 75 end },
		{ "item_idol_of_screeauk", function() return dist <= 450 end },
		{ "item_demonicon", function() return dist <= 800 end },
		{ "item_riftshadow_prism", function() return dist <= 550 and self_info.hp_pct >= 45 end },
		{ "item_pogo_stick", function(it)
			if self_info.rooted or self_info.coiled or (cfg.rupture_safe and self_info.ruptured) or dist < 260 or dist > 620 then return false end
			if (NPC.FindRotationAngle(me, Vector(ex, ey, ez or 0)) or 3) > 0.35 then return false end
			local leap_d = (it and Entity.IsAbility(it) and Ability.GetLevelSpecialValueFor(it, "leap_distance", -1)) or 0
			if leap_d <= 0 then leap_d = 350 end
			local rot = Entity.GetRotation(me)
			local fwd = rot and type(rot.GetForward) == "function" and rot:GetForward() or nil
			if fwd and H.is_segment_in_danger_zone(me, mx, my, mx + fwd.x * leap_d, my + fwd.y * leap_d, now, 24) then return false end
			return true
		end },
	}
	for i = 1, #no_target_rules do
		local nm = no_target_rules[i][1]
		if H.item_allowed_combo(nm) then
			local it = H.find_ready_item(me, nm, mana, now)
			if it and no_target_rules[i][2](it) then
				return H.issue_cast_no_target(me, it, now, false, nm)
			end
		end
	end

	if H.item_allowed_combo("item_polliwog_charm") and self_info.hp_pct <= 90 then
		local it = H.find_ready_item(me, "item_polliwog_charm", mana, now)
		if it then return H.issue_cast_target(it, me, now, false, "polliwog") end
	end
	if H.item_allowed_combo("item_mana_draught") and (self_info.max_mana - self_info.mana) >= 120 then
		local it = H.find_ready_item(me, "item_mana_draught", mana, now)
		if it then return H.issue_cast_no_target(me, it, now, false, "mana_draught") end
	end
	if not item_target_blocked(enemy_info) and not enemy_info.debuff_immune and not enemy_info.linken and not (cfg.reflect_safe and enemy_info.lotus) then
		if not enemy_info.borrowed and H.item_allowed_combo("item_brick") then
			local it = H.find_ready_item(me, "item_brick", mana, now)
			if it and dist <= H.eff_cast_range(me, it) then
				return H.issue_cast_target(it, enemy, now, false, "brick")
			end
		end
		if not enemy_info.borrowed and H.item_allowed_combo("item_crippling_crossbow") then
			local it = H.find_ready_item(me, "item_crippling_crossbow", mana, now)
			if it and dist <= H.eff_cast_range(me, it) then
				return H.issue_cast_target(it, enemy, now, false, "crossbow")
			end
		end
		if H.item_allowed_combo("item_psychic_headband") and not enemy_info.allied_big_cc and dist <= 650 and dist >= 320 and self_info.hp_pct <= 35 then
			local it = H.find_ready_item(me, "item_psychic_headband", mana, now)
			if it then return H.issue_cast_target(it, enemy, now, false, "headband_peel") end
		end
	end
	if H.item_allowed_combo("item_seeds_of_serenity") and self_info.hp_pct <= 85 and not H.healing_disabled(me) then
		local it = H.find_ready_item(me, "item_seeds_of_serenity", mana, now)
		if it then return H.issue_cast_pos(it, mp, now, false, "seeds") end
	end
	if enemy_info.borrowed or item_target_blocked(enemy_info) then return false end
	if H.item_allowed_combo("item_heavy_blade") and not enemy_info.debuff_immune then
		local it = H.find_ready_item(me, "item_heavy_blade", mana, now)
		if it then
			local pred = H.item_impact_point(me, enemy, it, now)
			if pred then return H.issue_cast_pos(it, pred, now, false, "heavy_blade") end
		end
	end
	if H.item_allowed_combo("item_fallen_sky") and not self_info.rooted and not self_info.coiled and not (cfg.rupture_safe and self_info.ruptured) and dist >= 300 then
		local it = H.find_ready_item(me, "item_fallen_sky", mana, now)
		if it then
			local pred = H.item_impact_point(me, enemy, it, now)
			if pred then
				return H.issue_cast_pos(it, pred, now, false, "fallen_sky")
			end
		end
	end
	return false
end

function H.want_stance(me, target_stance, now)
	local cur = H.detect_stance(me, now)
	if cur == "unknown" then
		return "wait"
	end
	if cur == target_stance then
		return "ready"
	end
	local sw = state.ab.switch
	if not sw or not H.ab_ready(sw, 0, now) then
		if H.switch_pending(now) then return "wait" end
		return "cd"
	end
	if H.issue_cast_no_target(me, sw, now, false, "swap_to_" .. target_stance) then
		state.last_swap_at = now
		state.expected_stance = target_stance
		return "swapped"
	end
	return "wait"
end

function H.can_finish_behind_e(me, enemy, enemy_info, self_info, mana, now, max_rem, slot)
	if (not slot and not cfg.katana_execute) or not self_info.has_shard then return false end
	if self_info.silenced or self_info.disarmed then return false end
	if self_info.hp_pct <= 55 and H.katana_reflect(self_info, enemy_info, 0.14) then return false end
	if H.contact_risk(me,enemy,self_info,now,"kez_kazurai_katana",0,enemy_info,0.14) then return false end
	if enemy_info.out_of_game or enemy_info.untargetable then return false end
	if not slot and not H.ab_enabled_in_ui("kez_kazurai_katana") then return false end
	if enemy_info.linken or (cfg.reflect_safe and enemy_info.lotus) or enemy_info.ethereal or enemy_info.invuln then
		return false
	end
	local kat = state.ab.katana
	if not kat or not H.ab_off_cd(kat, mana) then return false end
	local stance = H.detect_stance(me, now)
	if stance == "katana" then
		if not H.ab_ready(kat, mana, now) then return false end
	else
		if stance ~= "sai" or (slot and not slot.auto_swap) then return false end
		local sw = state.ab.switch
		if not sw or not H.ab_ready(sw, 0, now) then
			return false
		end
	end
	if max_rem ~= nil then
		local swap_t = (stance == "katana") and 0 or 0.12
		local kat_cp = (Entity.IsAbility(kat) and (Ability.GetCastPoint(kat, true) or 0)) or 0
		if max_rem <= (swap_t + kat_cp + H.get_ping() + 0.14) then
			return false
		end
	end
	return true
end

function H.raptor_reflect_unsafe(val, own, allow_heavy)
	return cfg.bm_safe and val.bm_danger and (val.shell_danger or val.bm_lethal or (not allow_heavy and val.bm_heavy) or own.hp_pct <= 60)
end

function H.raptor_allowed(me, enemy, enemy_info, self_info, val, mana)
	if not val or val.real_count <= 0 or H.raptor_reflect_unsafe(val,self_info) then return false end
	if enemy_info and enemy_info.no_damage and val.real_count < 2 and (val.tgt_hits or 0) <= 0 then return false end
	local mode = cfg.raptor_mode or 0
	if mode == 1 then return (val.tgt_dmg or 0) > 0, "always" end
	local count = val.fighting_count or val.distinct_count or val.real_count
	local heal = math.min(val.est_heal or 0, math.max(0,self_info.max_hp - self_info.hp))
	if self_info.hp_pct <= (cfg.raptor_heal_hp or 45) and heal >= math.min(100, self_info.max_hp*0.06)
		and (not val.tgt_can_finish_attack or count >= 2 or self_info.hp_pct <= (cfg.save_hp_pct or 28)) then return true, "heal" end
	local group = count >= math.max(2,cfg.raptor_min_enemies or 2)
		and ((val.reliable_count or 0) >= 1 or (val.total_hits or 0) >= 3)
	if group then
		if count == 2 and self_info.hp_pct > (cfg.raptor_heal_hp or 45) and not enemy_info.is_channeling
			and not val.main_secured and (val.tgt_dmg or 0) > 0 then
			if val.tgt_can_finish_attack then return false end
			local mult = H.physical_floor_mult(enemy)
			local hp = (Entity.GetHealth(enemy) or math.huge) + (val.tgt_barrier or 0)
			if hp <= (NPC.GetTrueDamage(me) or 0)*4*mult then
				local mx,my = H.unit_xy(me)
				local ex,ey = H.unit_xy(enemy)
				local need = math.min(val.tgt_hits,math.ceil(hp/math.max(1,val.tgt_per)))
				local deadline = math.min(1.40,val.tgt_first+math.max(0,need-1)*val.tgt_interval)
				if mx and ex and H.spare_r_for_attacks(me,enemy,enemy_info,self_info,H.dist2d_xy(mx,my,ex,ey),
					GameRules.GetGameTime(),deadline,mult,val.tgt_barrier or 0) then return false end
			end
		end
		return true,"group"
	end
	if mode == 2 or (val.tgt_hits or 0) <= 0 or (val.tgt_dmg or 0) <= 0
		or enemy_info.borrowed or enemy_info.no_damage then return false end
	return H.dance_finishes(me, enemy, enemy_info, self_info, val, mana, GameRules.GetGameTime())
end

function H.echo_can_connect(me, enemy, info, now)
	if not info.ethereal and not info.no_damage then return true end
	if info.borrowed then return false end
	local echo = state.ab.echo
	local strikes, interval = H.echo_strikes(echo)
	local cp = (echo and (Ability.GetCastPoint(echo, true) or 0)) or 0
	local mx, my, mz = H.unit_xy(me)
	local aim = H.predict_pos(enemy, cp + H.get_ping(), now)
	if not mx or not aim then return false end
	local dx, dy = aim.x - mx, aim.y - my
	local len = math.sqrt(dx * dx + dy * dy)
	local dist = H.positive_special(echo, "katana_distance", 800)
	local radius = H.positive_special(echo, "katana_radius", 200)
	local shield_until = math.max(info.protected_rem or 0, info.ethereal_rem or 0)
	if shield_until > 0 and not (info.ethereal and info.ethereal_rem <= 0) then
		for i = 1, strikes do
			local t = cp + (i - 1) * interval
			if shield_until < t then
				local p = H.predict_pos(enemy, t + H.get_ping(), now)
				if p then
					local x, y = p.x - mx, p.y - my
					if len < 1 then
						if x * x + y * y <= radius * radius then return true end
					else
						local along = (x * dx + y * dy) / len
						if along >= 0 and along <= dist and math.abs(x * dy - y * dx) <= radius * len then return true end
					end
				end
			end
		end
	end
	if len < 1 then return false end
	local team = Entity.GetTeamNum(me)
	local list = Heroes.InRadius(Vector(mx, my, mz or 0), dist + radius, team, Enum.TeamType.TEAM_ENEMY, true, true)
	if not list then return false end
	for i = 1, #list do
		local u = list[i]
		if u ~= enemy and H.is_valid_enemy_hero(u, team, false) then
			local p = H.predict_pos(u, cp + H.get_ping(), now)
			if p then
				local x, y = p.x - mx, p.y - my
				local along = (x * dx + y * dy) / len
				if along >= 0 and along <= dist and math.abs(x * dy - y * dx) <= radius * len then
					local other = H.inspect_enemy(me, u, now)
					if not other.no_damage and not other.ethereal and not other.invuln and not other.out_of_game and not other.untargetable then return true end
				end
			end
		end
	end
	return false
end

function H.ghost_item(me, enemy, info, own, dist, mana, now)
	if not cfg.items_enable or own.muted or info.linken or info.borrowed or (info.no_damage and not info.aeon) or (cfg.reflect_safe and info.lotus) then return false end
	if (info.has_dispellable_save or info.aeon) and H.item_allowed_combo("item_nullifier") then
		local null = H.find_ready_item(me, "item_nullifier", mana, now)
		if null and H.dispel_active_save(me, enemy, info, null, now, dist) then return true end
	end
	if not info.no_damage and not info.debuff_immune and H.item_allowed_combo("item_dagon") then
		local dg = H.find_ready_dagon(me, mana, now)
		if dg and dist <= H.eff_cast_range(me, dg, enemy) then
			return H.issue_cast_target(dg, enemy, now, false, "ghost_dagon")
		end
	end
	return false
end

function H.force_intervention(me, enemy, own, now)
	local tc = state.tick_cache
	if tc.force_at == now and tc.force_enemy == enemy then return tc.force_ready end
	tc.force_at, tc.force_enemy, tc.force_ready = now, enemy, false
	local mx, my, mz = H.unit_xy(me)
	local ex, ey = H.unit_xy(enemy)
	if not mx or not ex then return false end
	local team = Entity.GetTeamNum(me)
	local near = Heroes.InRadius(Vector(mx, my, mz or 0), 1600, team, Enum.TeamType.TEAM_ENEMY, true, true)
	if not near then return false end
	local function ready(sup, it, sx, sy, is_pike)
		if not it or not Entity.IsAbility(it) then return false end
		if type(Item.IsItemEnabled) == "function" and not Item.IsItemEnabled(it) then return false end
		if (Ability.GetCooldown(it) or 0) > 0.10 or (NPC.GetMana(sup) or 0) < (Ability.GetManaCost(it) or 0) then return false end
		if sup == enemy then return true end
		local ally_range = H.eff_cast_range(sup, it, enemy)
		if ally_range <= 0 then ally_range = (is_pike and 650 or 550) + (NPC.GetCastRangeBonus(sup) or 0) end
		if H.dist2d_xy(sx, sy, ex, ey) <= ally_range then return true end
		return not own.debuff_immune and H.dist2d_xy(sx, sy, mx, my) <= H.eff_cast_range(sup, it, me)
	end
	for i = 1, #near do
		local sup = near[i]
		if H.is_valid_enemy_hero(sup, team, false) then
			local staff = NPC.GetItem(sup, "item_force_staff", true)
			local pike = NPC.GetItem(sup, "item_hurricane_pike", true)
			if (staff or pike) and not NPC.HasState(sup, Enum.ModifierState.MODIFIER_STATE_STUNNED)
				and not NPC.HasState(sup, Enum.ModifierState.MODIFIER_STATE_HEXED)
				and not NPC.HasState(sup, Enum.ModifierState.MODIFIER_STATE_MUTED)
				and not NPC.HasState(sup, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
				and not H.is_self_channeling_or_tp(sup) then
				local sx, sy = H.unit_xy(sup)
				if sx and (ready(sup, staff, sx, sy, false) or ready(sup, pike, sx, sy, true)) then
					tc.force_ready = true
					return true
				end
			end
		end
	end
	return false
end

function H.would_waste_link(me, ab_name, enemy, enemy_info, self_info, dist, mana, now)
	if not cfg.aghs_cycle or not NPC.HasScepter(me) then
		return false
	end
	local ab = state.ab
	local cur_ab = nil
	if ab_name == "kez_echo_slash" then cur_ab = ab.echo
	elseif ab_name == "kez_falcon_rush" then cur_ab = ab.falcon
	elseif ab_name == "kez_grappling_claw" then cur_ab = ab.claw
	elseif ab_name == "kez_talon_toss" then cur_ab = ab.toss
	elseif ab_name == "kez_raptor_dance" then cur_ab = ab.raptor
	elseif ab_name == "kez_ravens_veil" then cur_ab = ab.veil
	end
	local cp = (cur_ab and Entity.IsAbility(cur_ab) and (Ability.GetCastPoint(cur_ab, true) or 0)) or 0
	local aghs_ok, aghs_rem = H.has_aghs_window(me, now)
	if aghs_ok and aghs_rem >= (cp + H.get_ping() + 0.08) then
		return false
	end
	local sw = ab.switch
	if not sw then
		return false
	end
	local sw_cd = Ability.GetCooldown(sw) or 0
	local sw_ready = H.ab_ready(sw, 0, now)
	local sw_near = (not sw_ready) and ((sw_cd > 0.05 and sw_cd <= 0.35) or H.switch_pending(now))
	if H.waiting_for_window(now) then sw_near = true end
	if not sw_ready and not sw_near then
		return false
	end
	if cur_ab and Entity.IsAbility(cur_ab) then mana = mana - (Ability.GetManaCost(cur_ab) or 0) end
	local pair_ok = false
	if ab_name == "kez_echo_slash" then
		pair_ok = H.ab_enabled_in_ui("kez_falcon_rush") and H.ab_off_cd(ab.falcon, mana)
			and self_info.falcon_rush_rem <= 0.4 and dist <= 620
			and not (cfg.rupture_safe and (self_info.ruptured or self_info.coiled))
	elseif ab_name == "kez_falcon_rush" then
		if H.ab_enabled_in_ui("kez_echo_slash") and H.ab_off_cd(ab.echo, mana) and H.echo_can_connect(me, enemy, enemy_info, now) then
			local chk = H.echo_slash_check(me, enemy, enemy_info, self_info, now)
			pair_ok = chk.in_range and chk.safe
		end
	elseif ab_name == "kez_grappling_claw" then
		pair_ok = H.ab_enabled_in_ui("kez_talon_toss") and H.ab_off_cd(ab.toss, mana)
			and not enemy_info.debuff_immune and not enemy_info.linken and not (cfg.reflect_safe and enemy_info.lotus)
			and dist <= H.eff_cast_range(me, ab.toss)
	elseif ab_name == "kez_talon_toss" then
		local mx_w, my_w = H.unit_xy(me)
		local ex, ey = H.unit_xy(enemy)
		pair_ok = H.ab_enabled_in_ui("kez_grappling_claw") and H.ab_off_cd(ab.claw, mana)
			and not self_info.rooted and not self_info.coiled and not (cfg.rupture_safe and self_info.ruptured)
			and not enemy_info.linken and not (cfg.reflect_safe and enemy_info.lotus)
			and not (cfg.claw_save_for_chase and dist < 240 and (enemy_info.stun_rem > 0.3 or enemy_info.root_rem > 0.3))
			and not (mx_w and ex and H.is_segment_in_danger_zone(me, mx_w, my_w, ex, ey, now, 24, "claw"))
			and dist <= H.eff_cast_range(me, ab.claw)
	elseif ab_name == "kez_raptor_dance" then
		pair_ok = H.veil_value(me,enemy,enemy_info,self_info,mana,now)
	elseif ab_name == "kez_ravens_veil" then
		if H.ab_enabled_in_ui("kez_raptor_dance") and H.ab_off_cd(ab.raptor, mana) then
			local val = H.calc_raptor_value(me, now, { target = enemy })
			pair_ok = H.raptor_allowed(me, enemy, enemy_info, self_info, val, mana)
		end
	end
	if not pair_ok then return false end
	if sw_near then return "wait_d" end
	return true
end

function H.try_aghs_preserve(me, ab_name, cur_stance, enemy, enemy_info, self_info, dist, mana, now, urgent)
	if urgent then return false end
	if not state.first_move_done and ((cfg.first_stance == 1 and cur_stance == "katana")
		or (cfg.first_stance == 2 and cur_stance == "sai")) then return false end
	local wl = H.would_waste_link(me, ab_name, enemy, enemy_info, self_info, dist, mana, now)
	if not wl then
		return false
	end
	if wl == "wait_d" then
		return true
	end
	local opp = (cur_stance == "katana") and "sai" or "katana"
	if H.want_stance(me, opp, now) == "swapped" then
		return true
	end
	return false
end

function H.tick_orbwalk(me, enemy, self_info, now)
	if not cfg.orbwalk or not enemy or not Entity.IsEntity(enemy) then
		return false
	end
	if now < (state.attack_swing_until or 0) or now < (state.pending_atk_until or 0) then
		return false
	end
	local mx, my = H.unit_xy(me)
	local ex, ey, ez = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return false end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	local atk_r = (NPC.GetAttackRange(me) or 150) + (NPC.GetAttackRangeBonus(me) or 0)
	local can_atk = not self_info.disarmed and not NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE)
	if can_atk and now >= (state.attack_ready_at or 0) then
		if self_info.falcon_rush_rem > H.get_ping() and state.ab.falcon and not self_info.rooted and not self_info.coiled and not (cfg.rupture_safe and self_info.ruptured) then
			local rush_r = H.positive_special(state.ab.falcon, "rush_range", 525)
			if dist <= rush_r and dist > 225 and not H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 24, "rush") then
				return H.issue_attack(me, enemy, now, "orb_rush")
			end
			if atk_r >= rush_r then atk_r = state.stance == "sai" and 150 or 225 end
		end
		local hit_r = math.max(atk_r, H.ordinary_reach(me, self_info, enemy))
		if dist <= hit_r + 55 and (dist <= hit_r or not H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 24)) then
			return H.issue_attack(me, enemy, now, "orb_hit")
		end
	end
	if not self_info.rooted and not (cfg.rupture_safe and (self_info.ruptured or self_info.coiled)) then
		if dist > atk_r * 0.72 then
			local pred = H.predict_pos(enemy, 0.14, now) or Vector(ex, ey, ez or 0)
			if not H.is_segment_in_danger_zone(me, mx, my, pred.x, pred.y, now, 24) then
				return H.issue_move(me, pred, now, "orb_move")
			end
		elseif can_atk and now >= (state.attack_ready_at or 0) then
			return H.issue_attack(me, enemy, now, "orb_stay")
		end
	elseif can_atk and dist <= H.ordinary_reach(me, self_info, enemy) + 20 and now >= (state.attack_ready_at or 0) then
		return H.issue_attack(me, enemy, now, "orb_static")
	end
	return false
end

function H.try_cast_katana_e(me, enemy, enemy_info, self_info, exec_info, mana, now, reason)
	if self_info.silenced or self_info.disarmed then return false end
	if not H.ab_enabled_in_ui("kez_kazurai_katana") then return false end
	if cfg.reflect_safe and enemy_info.lotus then return false end
	if enemy_info.linken or enemy_info.invuln or enemy_info.ethereal then return false end
	local kat = state.ab.katana
	if not kat or not H.ab_off_cd(kat, mana) then return false end
	local mx, my = H.unit_xy(me)
	local ex, ey = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return false end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	local rng = H.eff_cast_range(me, kat)
	if rng < 180 then rng = 200 end
	if dist > rng + 15 then return false end
	if H.contact_risk(me, enemy, self_info, now, "kez_kazurai_katana", dist, enemy_info) then return false end
	if self_info.hp_pct <= 55 and H.katana_reflect(self_info, enemy_info) then
		return false
	end
	if enemy_info.no_damage and reason ~= "tp_shard" then
		return false
	end
	local st = H.want_stance(me, "katana", now)
	if st == "swapped" or st == "wait" then
		return true
	elseif st ~= "ready" then
		return false
	end
	if H.ab_ready(kat, mana, now) then
		return H.issue_cast_target(kat, enemy, now, false, reason or "katana_e")
	end
	return false
end

function H.try_cast_echo_slash(me, enemy, enemy_info, self_info, mana, now, urgent)
	if self_info.silenced then return false end
	if not H.ab_enabled_in_ui("kez_echo_slash") then return false end
	local echo = state.ab.echo
	if not echo or not H.ab_off_cd(echo, mana) then return false end
	if not H.echo_can_connect(me, enemy, enemy_info, now) then return false end
	local chk = H.echo_slash_check(me, enemy, enemy_info, self_info, now)
	if not chk.in_range or not chk.safe then return false end
	if not urgent and state.stance == "katana" and H.try_aghs_preserve(me, "kez_echo_slash", "katana", enemy, enemy_info, self_info, chk.dist, mana, now, false) then
		return true
	end
	local st = H.want_stance(me, "katana", now)
	if st == "swapped" or st == "wait" then
		return true
	elseif st ~= "ready" then
		return false
	end
	if not chk.aligned and chk.turn_pos then
		return H.issue_move(me, chk.turn_pos, now, "echo_turn")
	end
	if H.ab_ready(echo, mana, now) then
		return H.issue_cast_no_target(me, echo, now, false, "echo_slash")
	end
	return false
end

function H.try_cast_falcon_rush(me, enemy, enemy_info, self_info, mana, now, urgent)
	if self_info.silenced then return false end
	if not H.ab_enabled_in_ui("kez_falcon_rush") then return false end
	local fal = state.ab.falcon
	if not fal or not H.ab_off_cd(fal, mana) then return false end
	if enemy_info.borrowed or (enemy_info.ethereal and (enemy_info.ethereal_rem <= 0 or enemy_info.ethereal_rem > 0.4)) then return false end
	if self_info.falcon_rush_rem > 0.4 then return false end
	if cfg.rupture_safe and (self_info.ruptured or self_info.coiled) then return false end
	local mx, my = H.unit_xy(me)
	local ex, ey = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return false end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	if dist > 620 then return false end
	if not urgent and state.stance == "sai" and H.try_aghs_preserve(me, "kez_falcon_rush", "sai", enemy, enemy_info, self_info, dist, mana, now, false) then
		return true
	end
	local st = H.want_stance(me, "sai", now)
	if st == "swapped" or st == "wait" then
		return true
	elseif st ~= "ready" then
		return false
	end
	if H.ab_ready(fal, mana, now) then
		return H.issue_cast_no_target(me, fal, now, false, "falcon_rush")
	end
	return false
end

function H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, urgent, tp_contact)
	if self_info.silenced then return false end
	if not tp_contact and enemy_info.is_tp and H.spend_mode(enemy) ~= 0 then return false end
	if not H.ab_enabled_in_ui("kez_talon_toss") then return false end
	if enemy_info.invuln or enemy_info.debuff_immune or enemy_info.linken or (cfg.reflect_safe and enemy_info.lotus) or enemy_info.out_of_game or enemy_info.untargetable then
		return false
	end
	local toss = state.ab.toss
	if not toss or not H.ab_off_cd(toss, mana) then return false end
	local mx, my = H.unit_xy(me)
	local ex, ey = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return false end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	if dist > H.eff_cast_range(me, toss) then return false end
	if H.contact_risk(me, enemy, self_info, now, "kez_talon_toss", dist, enemy_info) then return false end
	if not urgent and state.stance == "sai" and H.try_aghs_preserve(me, "kez_talon_toss", "sai", enemy, enemy_info, self_info, dist, mana, now, false) then
		return true
	end
	local st = H.want_stance(me, "sai", now)
	if st == "swapped" or st == "wait" then
		return true
	elseif st ~= "ready" then
		return false
	end
	if H.ab_ready(toss, mana, now) then
		local sent = H.issue_cast_target(toss, enemy, now, false, "talon_toss")
		if sent and state.active_mode == "COMBO" and not enemy_info.is_channeling and H.spend_mode(enemy) ~= 0 then
			H.observe_toss(me, enemy, enemy_info, dist, now, toss)
		end
		return sent
	end
	return false
end

function H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, urgent)
	if cfg.dodge_tornado_claw and H.keep_tornado_claw(enemy, now) then return false end
	if self_info.silenced then return false end
	if not H.ab_enabled_in_ui("kez_grappling_claw") then return false end
	if self_info.rooted or self_info.coiled then return false end
	if cfg.rupture_safe and self_info.ruptured then return false end
	if enemy_info.borrowed or enemy_info.ethereal or enemy_info.invuln or enemy_info.linken or (cfg.reflect_safe and enemy_info.lotus) then return false end
	local claw = state.ab.claw
	if not claw or not H.ab_off_cd(claw, mana) then return false end
	local mx, my = H.unit_xy(me)
	local ex, ey = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return false end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	if dist > H.eff_cast_range(me, claw) then return false end
	if H.contact_risk(me, enemy, self_info, now, "kez_grappling_claw", dist, enemy_info) then return false end
	if not urgent and cfg.claw_save_for_chase then
		if dist < 240 and (enemy_info.stun_rem > 0.3 or enemy_info.root_rem > 0.3) then
			return false
		end
		local atk_r = (NPC.GetAttackRange(me) or 150) + (NPC.GetAttackRangeBonus(me) or 0)
		local e_hp_pct = (Entity.GetHealth(enemy) or 1) / math.max(1, Entity.GetMaxHealth(enemy) or 1) * 100
		if dist <= atk_r + 25 and not self_info.disarmed and e_hp_pct > 25 and H.force_intervention(me, enemy, self_info, now) then
			H.trace("kez_grappling_claw", enemy, "SKIP", "save_for_force", now)
			return false
		end
	end
	if H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 24, "claw") then return false end
	if not urgent and state.stance == "katana" and H.try_aghs_preserve(me, "kez_grappling_claw", "katana", enemy, enemy_info, self_info, dist, mana, now, false) then
		return true
	end
	local st = H.want_stance(me, "katana", now)
	if st == "swapped" or st == "wait" then
		return true
	elseif st ~= "ready" then
		return false
	end
	if H.ab_ready(claw, mana, now) then
		return H.issue_cast_target(claw, enemy, now, false, "grappling_claw")
	end
	return false
end

function H.veil_value(me, enemy, info, own, mana, now, checked)
	local ab = state.ab
	local veil = ab.veil
	if not checked and (not H.ab_enabled_in_ui("kez_ravens_veil") or cfg.ravens_veil_mode == 2 or not H.ab_off_cd(veil,mana)) then return false end
	local mx,my = H.unit_xy(me)
	local ex,ey = H.unit_xy(enemy)
	if not mx or not ex then return false end
	local dist = H.dist2d_xy(mx,my,ex,ey)
	local radius = H.positive_special(veil,"blast_radius",1500)-48
	if dist > radius then return false end
	if cfg.ravens_veil_mode == 1 then return H.count_unmarked_in_radius(me,radius,1) > 0, dist, "always" end
	if own.invis or not ab.parry or not Entity.IsAbility(ab.parry) or (Ability.GetLevel(ab.parry) or 0) < 1 then return false end
	local broken = Enum.ModifierState.MODIFIER_STATE_PASSIVES_DISABLED
	if broken and NPC.HasState(me,broken) then return false end
	local ping = H.get_ping()
	local wave = ping+(Ability.GetCastPoint(veil,true) or 0.30)+dist/H.positive_special(veil,"blast_speed",1500)
	local need = cfg.ravens_veil_min_enemies or 1
	local count = H.count_unmarked_in_radius(me,radius,math.max(3,need),enemy,now)
	if count >= 3 and count >= need and not H.carapace_risk(me,enemy,own,now,wave) then return true,dist,"group" end
	if info.has_mark or info.no_damage or info.invuln or info.untargetable
		or info.out_of_game or info.ethereal or info.borrowed or info.blade_mail or info.aeon
		or NPC.HasState(enemy,Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE) then return false end
	if H.carapace_risk(me,enemy,own,now,wave) then return false end
	local after = mana-(Ability.GetManaCost(veil) or 0)
	local reach = H.ordinary_reach(me,own,enemy)
	if state.stance ~= "sai" then
		reach = math.max(100,reach-H.positive_special(ab.switch,"katana_attack_range",225)+H.positive_special(ab.switch,"sai_attack_range",150))
	end
	local melee = not own.disarmed and cfg.orbwalk and dist <= reach+35 and H.safe_attack_route(me,enemy,now)
	local toss = not info.debuff_immune and not info.linken and not (cfg.reflect_safe and info.lotus) and H.ab_enabled_in_ui("kez_talon_toss")
		and H.ab_off_cd(ab.toss,after) and dist < H.eff_cast_range(me,ab.toss,enemy)-25
		and (state.stance ~= "sai" or H.ab_ready(ab.toss,after,now))
		and (state.orders.observed_silence[enemy] or 0) <= now
	local rush = not own.disarmed and not own.rooted and not own.coiled and not own.ruptured
		and cfg.orbwalk and own.falcon_rush_rem > wave+0.18 and dist <= H.positive_special(ab.falcon,"rush_range",525)
		and H.safe_attack_route(me,enemy,now)
	if not melee and not rush and not toss then return false end
	local held = math.max(info.stun_rem, info.hex_rem) > wave+0.55
		or (state.orders.observed_hard_cc[enemy] or 0) > now+wave
	local barrier = H.physical_barrier(enemy)
	local hp = H.finish_hp(enemy,wave) + barrier
	local mult = H.physical_floor_mult(enemy)
	local hit = (melee or rush) and H.basic_hit_floor(me,enemy,mult) or 0
	local thrown = toss and H.toss_damage(ab.toss)*mult or 0
	if toss and (info.is_channeling or H.silence_before_escape(me,enemy,info,dist)) then return false end
	if not melee and not rush and NPC.IsRunning(enemy) then
		local vx,vy = H.predicted_velocity(enemy,now)
		local dt = ping + (Ability.GetCastPoint(veil,true) or 0.30) + H.face_time(me,enemy)
		if H.dist2d_xy(mx,my,ex+vx*dt,ey+vy*dt) > H.eff_cast_range(me,ab.toss,enemy)-25 then return false end
	end
	if count < need then return false end
	if math.max(hit,thrown) >= hp then return false end
	if count == 1 and H.echo_finishes(me,enemy,own,info,now,dist,wave+H.real_attack_point(me),mult,barrier) then return false end
	local crit = H.mark_crit_factor(me)
	local finisher = hit > 0 and hit*crit >= hp and H.veil_can_finish(me,enemy,own,info,now,dist,reach,wave,hit*crit,barrier,rush)
	if hit > 0 and hp <= hit*5 and own.hp_pct > 55 and not info.is_channeling
		and H.spare_r_for_attacks(me,enemy,info,own,dist,now,math.min(1.3,math.max(wave+0.28,1.1)),mult,barrier,nil,nil,hit) then return false end
	if held and not melee and not rush then return false end
	if count >= 2 then return true,dist,"group" end
	if held then
		local locked = math.max(info.stun_rem, info.hex_rem)
		local time = math.max(wave, locked - 0.2)
		if melee and hit > 0 and hp <= hit * 2 and locked > wave + (NPC.GetAttackTime(me) or 0.8) * 1.5 then return false end
		local early = math.max(0,locked - wave) > H.positive_special(ab.parry,"vuln_duration",8)-0.25
		local follow = own.has_scepter and cfg.aghs_cycle and H.ab_enabled_in_ui("kez_raptor_dance")
			and H.ab_off_cd(ab.raptor,after) and dist < H.raptor_radius(me)-40 and info.immobile_rem > wave+H.raptor_cast_time()+0.12
			and (own.aghs_win or (state.stance == "katana" and H.ab_ready(ab.switch,0,now)))
		if early or not (finisher or follow or (melee and crit >= 2 and time <= 1.4 and NPC.IsAttacking(enemy))) then return false end
		return true,dist,finisher and "mark_finish" or "lockdown"
	end
	local punish = (melee or rush) and ((info.is_channeling and info.channel_rem > wave+0.15)
		or H.can_answer_soon(enemy,info,own,dist,wave+0.55,wave+0.12))
	local duel = melee and own.hp_pct <= 55 and NPC.IsAttacking(enemy) and (H.estimate_attack_dmg(enemy,me)) >= own.hp*0.12
	return finisher or punish or duel, dist, finisher and "mark_finish" or punish and "interrupt" or "duel"
end

function H.try_cast_ravens_veil(me, enemy, enemy_info, self_info, mana, now, urgent)
	if self_info.silenced then return false end
	if not urgent and enemy_info.is_tp and H.spend_mode(enemy) ~= 0 then return false end
	if not H.ab_enabled_in_ui("kez_ravens_veil") then return false end
	if cfg.ravens_veil_mode == 2 and not urgent then return false end
	local veil = state.ab.veil
	if not veil or not H.ab_off_cd(veil, mana) then return false end
	local sw = state.ab.switch
	if state.stance == "katana" and not state.reset_probe and sw and Entity.IsAbility(sw)
		and (Ability.GetCooldown(sw) or 0) > 0.05 then return false end
	local useful, dist, reason
	if not urgent then
		useful, dist, reason = H.veil_value(me,enemy,enemy_info,self_info,mana,now,true)
		if not useful then return false end
	end
	if not urgent and reason ~= "group" and state.stance == "sai" and H.try_aghs_preserve(me, "kez_ravens_veil", "sai", enemy, enemy_info, self_info, dist, mana, now, false) then
		return true
	end
	local st = H.want_stance(me, "sai", now)
	if st == "swapped" or st == "wait" then
		return true
	elseif st ~= "ready" then
		return false
	end
	if H.ab_ready(veil, mana, now) then
		local ok=H.issue_cast_no_target(me, veil, now, false, "ravens_veil")
		if ok then H.defense_log(now,"DECISION","kez_ravens_veil",reason or "urgent") end
		return ok
	end
	return false
end

local function dance_trace(me,enemy,val,now,issued,reason)
	if not cfg.debug_trace then return end
	local tc = state.tick_cache
	if issued then
		tc.dance_hold = nil
	else
		if state.active_mode ~= "COMBO" then return end
		local last = tc.dance_hold
		if last and last.enemy==enemy and last.reason==reason and last.press==state.press_seq
			and now>=last.at and now-last.at<0.85 then return end
		tc.dance_hold = { enemy=enemy,reason=reason,press=state.press_seq,at=now }
	end
	H.defense_log(now,issued and "DECISION" or "HOLD","kez_raptor_dance",
		string.format("%s hits=%d dmg=%.0f fighting=%d hp_target=%d barrier=%.0f atk_period=%.2f ready=%.2f spend=%d slot=%d",
			reason or (issued and "smart" or "no_gain"),val.tgt_hits or 0,val.tgt_dmg or 0,val.fighting_count or 0,
			math.floor(Entity.GetHealth(enemy) or 0),val.tgt_barrier or 0,NPC.GetAttackTime(me) or 0,
			math.max(0,math.max(state.attack_ready_at or 0,state.attack_impact_ready_at or 0)-now),
			H.spend_mode(enemy),state.locked_slot or 0),val.tgt_first)
end

function H.try_cast_raptor_dance(me, enemy, enemy_info, self_info, mana, now, urgent, allow_landing, prediction)
	if self_info.silenced then return false end
	if not H.ab_enabled_in_ui("kez_raptor_dance") then return false end
	local rd = state.ab.raptor
	if not rd or not H.ab_off_cd(rd, mana) then return false end
	local sw = state.ab.switch
	if state.stance == "sai" and not state.reset_probe and sw and Entity.IsAbility(sw)
		and (Ability.GetCooldown(sw) or 0) > 0.05 then return false end
	local val = prediction or H.calc_raptor_value(me, now, { target = enemy, allow_landing = allow_landing == true })
	if val.real_count <= 0 or (enemy_info.no_damage and val.real_count < 2 and (val.tgt_hits or 0) <= 0) then
		dance_trace(me,enemy,val,now,false,"no_contact")
		return false
	end
	if H.raptor_reflect_unsafe(val,self_info) then
		dance_trace(me,enemy,val,now,false,"reflect")
		return false
	end
	local allow, reason = urgent,"multi_finish"
	if not urgent then allow,reason = H.raptor_allowed(me, enemy, enemy_info, self_info, val, mana) end
	if not allow then
		dance_trace(me,enemy,val,now,false,reason)
		return false
	end
	local flexible = reason == "finish" or reason == "always"
	if not urgent and flexible and state.stance == "katana" and H.try_aghs_preserve(me, "kez_raptor_dance", "katana", enemy, enemy_info, self_info, val.radius, mana, now, false) then
		return true
	end
	local st = H.want_stance(me, "katana", now)
	if st == "swapped" or st == "wait" then
		return true
	elseif st ~= "ready" then
		return false
	end
	if H.ab_ready(rd, mana, now) then
		local ok=H.issue_cast_no_target(me, rd, now, false, "raptor_dance")
		if ok then dance_trace(me,enemy,val,now,true,reason) end
		return ok
	end
	return false
end

function H.mark_hit_time(me, enemy, now, own, dist)
	return H.hit_eta(me, enemy, own, dist, now, H.get_ping())
end

function H.try_interrupt_channel(me, enemy, enemy_info, self_info, exec_info, dist, mana, now, skip_items, hard_only)
	if not enemy_info.is_channeling or enemy_info.channel_rem <= 0.12 then
		return false
	end
	local function skipped(nm)
		return skip_items ~= nil and skip_items[nm] == true
	end
	local ping = H.get_ping()
	local ch_rem = enemy_info.channel_rem
	local is_tp = enemy_info.is_tp == true
	local turn = H.face_time(me, enemy)
	local kat_e_rng = H.katana_e_range(me)
	local reflect = cfg.reflect_safe and enemy_info.lotus

	if not hard_only and enemy_info.linken and ch_rem > (ping + 0.20) then
		if H.try_break_linken(me, enemy, enemy_info, mana, now, skip_items) then return true end
	end

	local blocked_hard = (state.orders.observed_hard_cc[enemy] and now < state.orders.observed_hard_cc[enemy])
		or (state.orders.observed_cc[enemy] and now < state.orders.observed_cc[enemy])
	if blocked_hard and ch_rem > (ping + 0.12) then
		return false
	end

	if cfg.items_enable and not enemy_info.linken and not reflect and not self_info.muted then
		if not blocked_hard and ch_rem > (ping + turn + 0.08) then
			if not skipped("item_abyssal_blade") and H.item_allowed_combo("item_abyssal_blade") then
				local ab = H.find_ready_item(me, "item_abyssal_blade", mana, now)
				if ab and dist <= H.eff_cast_range(me, ab) then
					return H.issue_cast_target(ab, enemy, now, false, "int_abyssal")
				end
			end
			if not enemy_info.debuff_immune then
				if not skipped("item_sheepstick") and H.item_allowed_combo("item_sheepstick") then
					local hx = H.find_ready_item(me, "item_sheepstick", mana, now)
					if hx and dist <= H.eff_cast_range(me, hx) then
						return H.issue_cast_target(hx, enemy, now, false, "int_hex")
					end
				end
				if not enemy_info.allied_big_cc then
					if not skipped("item_wind_waker") and H.item_allowed_combo("item_wind_waker") then
						local ww = H.find_ready_item(me, "item_wind_waker", mana, now)
						if ww and dist <= H.eff_cast_range(me, ww) then
							return H.issue_cast_target(ww, enemy, now, false, "int_wind_waker")
						end
					end
					if not skipped("item_cyclone") and H.item_allowed_combo("item_cyclone") then
						local cyc = H.find_ready_item(me, "item_cyclone", mana, now)
						if cyc and dist <= H.eff_cast_range(me, cyc) then
							return H.issue_cast_target(cyc, enemy, now, false, "int_eul")
						end
					end
				end
			end
		end
	end
	if hard_only then return false end

	if enemy_info.has_mark and not enemy_info.ethereal and not enemy_info.invuln and not enemy_info.borrowed then
		local window = math.min(ch_rem, enemy_info.mark_rem or 0)
		if is_tp and H.spend_mode(enemy) ~= 0 then window = math.min(window, enemy_info.own_mark_rem or 0) end
		if not self_info.disarmed then
			local eta, committed = H.mark_hit_time(me, enemy, now, self_info, dist)
			if window > eta then
				if committed then return true end
				if now >= (state.attack_ready_at or 0) and now >= (state.pending_atk_until or 0) and now >= (state.attack_swing_until or 0) then
					if H.issue_attack(me, enemy, now, "tp_mark_proc") then
						if is_tp then H.track_tp(me, enemy, now, eta, "attack", true) end
						return true
					end
				end
			end
		end
		local toss_t = H.toss_eta(me, enemy, dist, ping)
		if window > toss_t and H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, true, true) then
			if is_tp and state.orders.last_action == "kez_talon_toss" then H.track_tp(me, enemy, now, toss_t, "toss", true) end
			return true
		end
	end

	local swap_kat_t = (state.stance == "katana") and 0 or 0.12
	local kat_cp = (state.ab.katana and Entity.IsAbility(state.ab.katana) and (Ability.GetCastPoint(state.ab.katana, true) or 0)) or 0
	if cfg.katana_execute and self_info.has_shard and dist <= kat_e_rng and H.is_behind_target(me, enemy, 52.5) and ch_rem > (swap_kat_t + kat_cp + turn + ping + 0.08) then
		if H.try_cast_katana_e(me, enemy, enemy_info, self_info, exec_info, mana, now, "tp_shard") then
			return true
		end
	end

	if not is_tp and not enemy_info.debuff_immune and not enemy_info.linken and not reflect then
		local blocked_sil = state.orders.observed_silence[enemy] and now < state.orders.observed_silence[enemy]
		if cfg.items_enable and not self_info.muted and not blocked_sil and ch_rem > (ping + turn + 0.08) then
			local bt = (not skipped("item_bloodthorn")) and H.item_allowed_combo("item_bloodthorn") and H.find_ready_item(me, "item_bloodthorn", mana, now) or nil
			if bt and dist <= H.eff_cast_range(me, bt) then
				return H.issue_cast_target(bt, enemy, now, false, "int_bloodthorn")
			end
			local orc = (not skipped("item_orchid")) and H.item_allowed_combo("item_orchid") and H.find_ready_item(me, "item_orchid", mana, now) or nil
			if orc and dist <= H.eff_cast_range(me, orc) then
				return H.issue_cast_target(orc, enemy, now, false, "int_orchid")
			end
		end
		local toss_t = H.toss_eta(me, enemy, dist, ping)
		if not blocked_sil and ch_rem > toss_t and H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, true) then
			return true
		end
	end

	if cfg.blink_behind_e and cfg.items_enable and not self_info.muted
		and not self_info.rooted and not self_info.coiled and not (cfg.rupture_safe and self_info.ruptured)
		and not (dist <= kat_e_rng and H.is_behind_target(me, enemy, 52.5))
		and H.can_finish_behind_e(me, enemy, enemy_info, self_info, mana, now, ch_rem)
	then
		local bk, bk_nm = H.find_ready_blink(me, mana, now)
		if bk and not skipped(bk_nm) then
			local max_jump = math.min(cfg.blink_max_dist or 1200, H.blink_cast_range(me, bk, bk_nm))
			local bpos = H.find_behind_blink_pos(me, enemy, max_jump, now)
			if bpos then
				if state.stance ~= "katana" then
					local st = H.want_stance(me, "katana", now)
					if st == "swapped" or st == "wait" then
						return true
					elseif st ~= "ready" then
						return false
					end
				end
				return H.issue_cast_pos(bk, bpos, now, false, bk_nm .. "_int_behind")
			end
		end
	end

	return false
end

function H.finish_blink_e(me, enemy, enemy_info, self_info, exec_info, dist, mana, now)
	local jump = state.blink_intent
	if not jump then return false end
	state.blink_intent = nil
	if jump.target ~= enemy or now > jump.expires or not cfg.blink_behind_e or not self_info.has_shard
		or enemy_info.is_channeling or enemy_info.no_damage then return false end
	local reason = (exec_info and exec_info.lethal and "execute") or H.bleed_reason(me, enemy, enemy_info, self_info, exec_info)
	if not reason then return false end
	local mx, my = H.unit_xy(me)
	if not mx then return false end
	if now < jump.land_by and H.dist2d_xy(mx, my, jump.pos.x, jump.pos.y) > 85 then
		state.blink_intent = jump
		return true
	end
	if dist > H.katana_e_range(me) or not H.is_behind_target(me, enemy, 52.5) then return false end
	if state.stance == "unknown" and state.expected_stance == "katana" then
		state.blink_intent = jump
		return true
	end
	if not H.can_finish_behind_e(me, enemy, enemy_info, self_info, mana, now) then return false end
	if H.try_cast_katana_e(me, enemy, enemy_info, self_info, exec_info, mana, now, reason) then
		if state.stance ~= "katana" then state.blink_intent = jump end
		return true
	end
	return false
end

do
	local INF = math.huge
	local REACTION = {
		antimage_blink = "move", antimage_counterspell = "reflect", queenofpain_blink = "move",
		puck_phase_shift = "save", puck_ethereal_jaunt = "move", storm_spirit_ball_lightning = "move",
		ember_spirit_sleight_of_fist = "save", ember_spirit_activate_fire_remnant = "move",
		void_spirit_dissimilate = "save", void_spirit_astral_step = "move", slark_pounce = "move",
		phantom_lancer_doppelwalk = "move", sandking_burrowstrike = "move", tusk_snowball = "move",
		phantom_assassin_phantom_strike = "move", slark_depth_shroud = "save", naga_siren_mirror_image = "save",
		troll_warlord_battle_trance = "save", ursa_enrage = "reduction",
		slark_shadow_dance = "save", morphling_waveform = "move", faceless_void_time_walk = "move",
		riki_blink_strike = "move", riki_tricks_of_the_trade = "save", weaver_shukuchi = "save",
		weaver_time_lapse = "save", pangolier_swashbuckle = "move", mirana_leap = "move",
		phoenix_icarus_dive = "move", monkey_king_mischief = "save", juggernaut_omni_slash = "save",
		dark_willow_shadow_realm = "save", windrunner_windrun = "evade", templar_assassin_refraction = "save",
		necrolyte_sadist = "save", necrolyte_ghost_shroud = "save", muerta_pierce_the_veil = "save", nyx_assassin_spiked_carapace = "save",
		kez_shodo_sai = "evade", kez_raptor_dance = "save", kez_ravens_veil = "save",
		faceless_void_chronosphere = "disable", lion_voodoo = "disable", shadow_shaman_voodoo = "disable",
		lion_impale = "disable", axe_berserkers_call = "disable", tidehunter_ravage = "disable",
		centaur_hoof_stomp = "disable", enigma_black_hole = "disable", bane_nightmare = "save",
		pugna_decrepify = "save", oracle_false_promise = "save", dazzle_shallow_grave = "save",
		abaddon_borrowed_time = "save", shadow_demon_disruption = "save",
		obsidian_destroyer_astral_imprisonment = "save", winter_wyvern_cold_embrace = "save",
		omniknight_guardian_angel = "save",
	}
	local COUNTER_ITEM = {
		item_ghost = "save", item_ethereal_blade = "save", item_manta = "save",
		item_cyclone = "save", item_wind_waker = "save", item_force_staff = "save",
		item_hurricane_pike = "save", item_blink = "move", item_swift_blink = "move",
		item_overwhelming_blink = "move", item_arcane_blink = "move",
		item_black_king_bar = "immune", item_minotaur_horn = "immune", item_lotus_orb = "reflect",
		item_blade_mail = "save", item_sheepstick = "disable", item_abyssal_blade = "disable",
		item_glimmer_cape = "save", item_invis_sword = "save", item_silver_edge = "save",
		item_aeon_disk = "passive", item_magic_wand = "wand", item_magic_stick = "wand",
		item_arcane_boots = "mana",
		item_holy_locket = "wand", item_mekansm = "save", item_guardian_greaves = "save",
	}
	local RESCUE = {
		dazzle_shallow_grave = true, oracle_false_promise = true, winter_wyvern_cold_embrace = true,
		vengefulspirit_nether_swap = true, shadow_demon_disruption = true, pugna_decrepify = true,
		obsidian_destroyer_astral_imprisonment = true, abaddon_aphotic_shield = true,
		bane_nightmare = true, tinker_defense_matrix = true, ringmaster_the_box = true,
		item_wind_waker = true, item_force_staff = true, item_hurricane_pike = true,
		item_ethereal_blade = true, item_glimmer_cape = true,
	}
	local CURE = {
		chen_hand_of_god = {"heal_amount", 100, 100}, dazzle_shadow_wave = {"damage", 65, 20},
		omniknight_purification = {"heal", 20, 70}, abaddon_death_coil = {"damage_heal", 20, 75},
	}
	local function encounter()
		local tc = state.tick_cache
		if not tc.encounter then tc.encounter = {} end
		return tc.encounter
	end

	local function kit(u)
		local actors = encounter()
		local row = actors[u]
		if not row then
			row = {}
			actors[u] = row
		end
		return row
	end

	local function inventory(u, row, index)
		local it = row[index]
		if it == nil then
			it = NPC.GetItemByIndex(u, index == 6 and 16 or index)
			if it and Entity.IsAbility(it) then
				row[index], row[it] = it, Ability.GetName(it)
			else row[index] = false return nil end
		end
		return it, it and row[it]
	end

	local function spell(u, row, index)
		local key = -index - 1
		local ab = row[key]
		if ab == nil then
			ab = NPC.GetAbilityByIndex(u, index)
			if ab and Entity.IsAbility(ab) then row[key], row[ab] = ab, Ability.GetName(ab)
			else row[key] = false return nil end
		end
		return ab, ab and row[ab]
	end

	local function item_unlock(ab, lock)
		if type(Item.IsItemEnabled) == "function" and not Item.IsItemEnabled(ab) then
			if type(Item.GetEnableTime) ~= "function" then return INF end
			local delay = (Item.GetEnableTime(ab) or 0) - GameRules.GetGameTime()
			if delay <= 0 then return INF end
			lock = math.max(lock, delay)
		end
		return lock
	end

	local function can_charge(r, it)
		if not r or (r.here or INF) > H.positive_special(it, "charge_radius", 1200) then return false end
		if r.seen == nil then
			local me = Heroes.GetLocal()
			r.seen = not me or type(NPC.IsVisibleToEnemies) ~= "function" or NPC.IsVisibleToEnemies(me) ~= false
		end
		return r.seen
	end

	local function mana_time(u, cost, mana, horizon, earliest, r)
		local regen = type(NPC.GetManaRegen) == "function" and (NPC.GetManaRegen(u) or 0) or 0
		local cap = type(NPC.GetMaxMana) == "function" and (NPC.GetMaxMana(u) or 0) or 0
		if cap > 0 and cost > cap then return INF end
		local need = cost - mana
		local best = regen > 0 and need / regen or INF
		if best <= earliest then return best end
		local row = kit(u)
		local lock = row.item_lock or 0
		if lock > horizon then return best end
		for i = 0, 5 do
			local it, nm = inventory(u, row, i)
			local gain
			if nm == "item_magic_wand" or nm == "item_magic_stick" or nm == "item_holy_locket" then
				local locket = nm == "item_holy_locket"
				local charges = math.max(0, Ability.GetCurrentCharges(it) or 0)
				local per = H.positive_special(it, locket and "mana_restore_per_charge" or "restore_per_charge", 15)
				gain = charges * per
				if gain < need and gain + per + math.max(0, regen) * horizon >= need
					and charges < H.positive_special(it, "max_charges", locket and 25 or nm == "item_magic_stick" and 10 or 20)
					and can_charge(r, it) then
					if r.charge_at then
						local tick = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick()
						local due = math.max(r.charge_at, item_unlock(it, lock), Ability.GetCooldown(it) or 0) + (tick and tick > 0 and tick or 0.034)
						if gain + per < need and regen > 0 then due = math.max(due, (need - gain - per) / regen) end
						best = math.min(best, due)
					else r.recheck = true end
				end
			elseif nm == "item_arcane_boots" then
				gain = H.positive_special(it, "replenish_amount", 150)
			elseif nm == "item_guardian_greaves" then
				gain = H.positive_special(it, "replenish_mana", 200)
			end
			if gain and gain > 0 and (gain >= need or regen > 0) then
				local tick = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick()
				local due = math.max(item_unlock(it, lock), Ability.GetCooldown(it) or 0) + (tick and tick > 0 and tick or 0.034)
				if gain < need then due = math.max(due, (need - gain) / regen) end
				best = math.min(best, due)
			end
		end
		return best
	end

	local function ready_time(u, ab, is_item, lock, horizon, cd, start, r)
		if is_item then lock = item_unlock(ab, lock) end
		if lock > horizon then return INF end
		if not is_item and ((Ability.GetLevel(ab) or 0) <= 0 or Ability.IsHidden(ab)
			or (type(Ability.IsActivated) == "function" and not Ability.IsActivated(ab))) then return INF end
		local t = math.max(lock, cd or Ability.GetCooldown(ab) or 0)
		if t > horizon then return INF end
		local cost, mana = Ability.GetManaCost(ab) or 0, NPC.GetMana(u) or 0
		if cost > mana then
			t = math.max(t, mana_time(u, cost, mana, horizon, t, r))
		end
		if t > horizon then return INF end
		if Ability.IsInAbilityPhase(ab) then return 0 end
		if start then return t end
		return t + math.max(0, Ability.GetCastPoint(ab, true) or 0)
	end

	local function locks(info)
		local hard = info.stun_unknown and 0 or math.max(info.stun_rem, info.hex_rem)
		local sil = info.silence_unknown and 0 or info.silence_rem
		local root = info.root_unknown and 0 or info.root_rem
		return hard, math.max(hard, sil), math.max(hard, root)
	end

	local function reaches_kez(unit, ab, distance)
		local range = H.eff_cast_range(unit, ab)
		local radius = H.positive_special(ab, "radius", 0)
		if (Ability.GetCastRange(ab) or 0) <= 0 then return distance <= (radius > 0 and radius or 350) end
		return distance <= range + radius
	end

	local function stop_time(own, name, t)
		if name == "item_abyssal_blade" or name == "axe_berserkers_call" or name == "enigma_black_hole"
			or name == "faceless_void_chronosphere" then return t end
		return math.max(t, own.immune_confirmed or 0)
	end

	local function heal_value(u, it, nm, distance, extra_charge)
		local entry = CURE[nm]
		if entry then
			return H.positive_special(it, entry[1], entry[2] + entry[3] * (Ability.GetLevel(it) or 0))
		elseif nm == "item_mekansm" then
			return distance <= H.positive_special(it, "heal_radius", 1200) and H.positive_special(it, "heal_amount", 250) or 0
		elseif nm == "item_guardian_greaves" then
			return distance <= H.positive_special(it, "replenish_radius", 1200) and H.positive_special(it, "replenish_health", 325) or 0
		end
		local charges = Ability.GetCurrentCharges(it) or 0
		if nm == "item_holy_locket" then
			if distance > H.eff_cast_range(u, it) then return 0 end
			return math.min(H.positive_special(it, "max_charges", 25), charges + extra_charge) * H.positive_special(it, "health_restore_per_charge", 17)
		end
		if distance > 0 then return 0 end
		local limit = H.positive_special(it, "max_charges", nm == "item_magic_stick" and 10 or 20)
		return math.min(limit, charges + extra_charge) * H.positive_special(it, "restore_per_charge", 15)
	end

	local function instant_mana(r, u, enemy, it, nm, t, distance, gather)
		if nm ~= "item_arcane_boots" and nm ~= "item_guardian_greaves" and nm ~= "item_holy_locket"
			and nm ~= "item_magic_wand" and nm ~= "item_magic_stick" then return end
		if r.uses_mana == nil then
			local ab = NPC.GetAbility(enemy, "medusa_mana_shield")
			r.uses_mana = ab ~= nil and Entity.IsAbility(ab) and (Ability.GetLevel(ab) or 0) > 0
		end
		if not r.uses_mana then return end
		local normal, cast
		if nm == "item_arcane_boots" or nm == "item_guardian_greaves" then
			if distance > H.positive_special(it, "replenish_radius", 1200) then return end
			normal = nm == "item_arcane_boots" and H.positive_special(it, "replenish_amount", 150) or H.positive_special(it, "replenish_mana", 200)
		else
			local locket = nm == "item_holy_locket"
			if u ~= enemy and (not locket or distance > H.eff_cast_range(u, it, enemy)) then return end
			local count = math.max(0, Ability.GetCurrentCharges(it) or 0)
			local per = H.positive_special(it, locket and "mana_restore_per_charge" or "restore_per_charge", 15)
			normal = count * per
			if gather then
				local limit = H.positive_special(it, "max_charges", locket and 25 or nm == "item_magic_stick" and 10 or 20)
				cast = math.min(limit, count + 1) * per
			end
		end
		if (cast or normal) <= 0 then return end
		local gains = r.refills or {}
		gains[#gains+1] = { at = t, attack = normal, spell = cast or normal, owner = u }
		r.refills = gains
	end

	local function record_heal(r, u, enemy, it, nm, t, distance, gather)
		if not r or t == INF or t > r.horizon then return end
		instant_mana(r, u, enemy, it, nm, t, distance, gather)
		if nm == "item_arcane_boots" then return end
		local shared
		if nm == "item_mekansm" or nm == "item_guardian_greaves" then
			shared = "restore"
			local m = NPC.GetModifier(enemy, "modifier_item_mekansm_noheal")
			if m then
				local dies = Modifier.GetDieTime(m) or 0
				if dies <= 0 then return end
				t = math.max(t, dies - GameRules.GetGameTime())
				if t > r.horizon then return end
			end
		elseif nm == "item_magic_wand" or nm == "item_magic_stick" or nm == "item_holy_locket" then
			shared = u
		end
		local props = Enum.ModifierFunction
		local amp = 1
		if props and type(NPC.GetModifierProperty) == "function" then
			if props.MODIFIER_PROPERTY_DISABLE_HEALING and (NPC.GetModifierProperty(enemy, props.MODIFIER_PROPERTY_DISABLE_HEALING) or 0) > 0 then return end
			if props.MODIFIER_PROPERTY_HEAL_AMPLIFY_PERCENTAGE_SOURCE then
				amp = amp * math.max(1, 1 + (NPC.GetModifierProperty(u, props.MODIFIER_PROPERTY_HEAL_AMPLIFY_PERCENTAGE_SOURCE) or 0) / 100)
			end
			if props.MODIFIER_PROPERTY_HEAL_AMPLIFY_PERCENTAGE_TARGET then
				amp = amp * math.max(1, 1 + (NPC.GetModifierProperty(enemy, props.MODIFIER_PROPERTY_HEAL_AMPLIFY_PERCENTAGE_TARGET) or 0) / 100)
			end
		end
		if nm == "item_holy_locket" then amp = math.max(amp, 1 + H.positive_special(it, "heal_increase_passive", 10) / 100) end
		local normal = heal_value(u, it, nm, distance, 0)
		local on_spell = gather and heal_value(u, it, nm, distance, 1) or normal
		if on_spell <= 0 then return end
		local heals = r.heals or {}
		r.heals = heals
		heals[#heals + 1] = { at = t, attack = normal * amp, spell = on_spell * amp, shared = shared }
	end

	local function ability_heal(r, u, enemy, ab, nm, lock, time, dist, cd)
		if u == enemy and nm == "abaddon_death_coil" then return end
		if nm ~= "chen_hand_of_god" and dist > H.eff_cast_range(u, ab, enemy) then return end
		local t = ready_time(u, ab, false, lock, time, cd, nil, r)
		if nm == "abaddon_death_coil" then t = t + dist / H.positive_special(ab, "missile_speed", 1300) end
		if t <= time then record_heal(r, u, enemy, ab, nm, t, dist, false) end
	end

	local function health_at(r, enemy, t, spell, multiple, first_damage)
		if multiple and r.borrow and r.borrow <= t + 0.04 then return INF end
		local heal, refill = 0, 0
		local factor = r.guard_at and r.guard_at <= t + 0.04 and r.guard_factor or 1
		if r.refills then
			local known = #r.refills > 1 and {} or nil
			for i = 1, #r.refills do
				local h = r.refills[i]
				if h.at <= t + 0.04 then
					local amount = spell and h.spell or h.attack
					local prior = known and known[h.owner] or 0
					if amount > prior then
						if known then known[h.owner] = amount end
						refill = refill + amount - prior
					end
				end
			end
		end
		local used
		for i = 1, r.heals and #r.heals or 0 do
			local h = r.heals[i]
			if h.at <= t + 0.04 then
				local gain = spell and h.spell or h.attack
				if h.shared and #r.heals > 1 then
					used = used or {}
					local prior = used[h.shared] or 0
					used[h.shared] = math.max(prior, gain)
					gain = math.max(0, gain - prior)
				end
				heal = heal + gain
			end
		end
		local health = H.finish_hp(enemy, t, heal, refill, multiple, first_damage)
		if cfg.debug_trace then
			r.gain_note = factor > 1 and "guard" or (refill > 0 and "refill" or (heal > 0 and "heal" or "other"))
		end
		if factor <= 1 then return health end
		return health * factor + H.physical_barrier(enemy) * (factor - 1)
	end

	local function response(enemy, info, horizon, own, dist, landing, land_at, charge_at, breaks_blink_at)
		local hard, spell_lock, move_lock = locks(info)
		local row = kit(enemy)
		row.item_lock = math.max(hard, info.mute_rem or 0)
		local r = { charge_at = charge_at, here = dist, hit = INF, toss = INF, stop = INF, block = INF, earliest = INF, horizon = horizon }
		local function note(kind, t, name)
			if kind == "disable" then t = stop_time(own, name, t) end
			if t > horizon then return end
			if t < r.earliest then r.earliest, r.name = t, name end
			if kind == "disable" then r.stop = math.min(r.stop, t) end
			if kind ~= "immune" and kind ~= "reflect" then r.hit = math.min(r.hit, t) end
			if kind ~= "evade" and kind ~= "disable" then r.toss = math.min(r.toss, t) end
			if kind ~= "evade" and kind ~= "passive" then r.block = math.min(r.block, t) end
		end
		if spell_lock > 0 then
			local bt = NPC.GetAbility(enemy, "abaddon_borrowed_time")
			if bt and Entity.IsAbility(bt) and (Ability.GetLevel(bt) or 0) > 0 then
				local manual_lock = math.max(info.silence_unknown and 0 or info.silence_rem, info.hex_rem or 0)
				local active = ready_time(enemy, bt, false, manual_lock, horizon, nil, nil, r)
				note("save", active, "abaddon_borrowed_time")
				local cd = math.max(0, Ability.GetCooldown(bt) or 0)
				local passive = math.max(cd, info.break_rem or 0)
				if passive <= horizon then r.borrow = passive end
			end
		end
		local item_lock = row.item_lock
		for index = 0, 6 do
			local it, nm = inventory(enemy, row, index)
			local kind = COUNTER_ITEM[nm]
			if kind then
				local lock = kind == "passive" and 0 or (kind == "move" and math.max(move_lock, item_lock) or item_lock)
				if kind == "disable" and dist > H.eff_cast_range(enemy, it) then
					if landing and landing <= H.eff_cast_range(enemy, it) then lock = math.max(land_at, lock)
					else kind = nil end
				end
				if kind then
					local t = ready_time(enemy, it, true, lock, horizon, nil, nil, r)
					if kind == "wand" or kind == "mana" or nm == "item_mekansm" or nm == "item_guardian_greaves" then
						record_heal(r, enemy, enemy, it, nm, t, 0, kind == "wand" and can_charge(r, it))
					elseif kind == "move" and breaks_blink_at and t > breaks_blink_at+0.05 and t <= horizon
						and t < breaks_blink_at+H.positive_special(it,"blink_damage_cooldown",3) then
						r.late_blink = math.min(r.late_blink or INF,t)
					else note(kind, t, nm) end
				end
			end
		end
		local known_escape = false
		if spell_lock > horizon and NPC.HasScepter(enemy) then
			local rage = NPC.GetAbility(enemy, "ursa_enrage")
			if rage and Entity.IsAbility(rage) then
				local t = ready_time(enemy, rage, false, math.max(info.silence_rem, info.hex_rem), horizon, nil, nil, r)
				if t <= horizon then
					r.guard_at = t
					r.guard_factor = 100 / math.max(1, 100 - H.positive_special(rage, "damage_reduction", 80))
				end
			end
		end
		if spell_lock <= horizon then
			for i = 0, 7 do
				local ab, nm = spell(enemy, row, i)
				if ab then
					local kind = REACTION[nm]
					if CURE[nm] then
						ability_heal(r, enemy, enemy, ab, nm, spell_lock, horizon, 0)
					elseif kind then
						if kind == "move" or kind == "save" then known_escape = true end
						local lock = kind == "move" and math.max(move_lock, spell_lock) or spell_lock
						if nm == "ursa_enrage" and NPC.HasScepter(enemy) then
							lock = math.max(info.silence_rem, info.hex_rem)
						end
						if (kind == "disable" or nm == "tusk_snowball") and not reaches_kez(enemy, ab, dist) then
							if landing and reaches_kez(enemy, ab, landing) then lock = math.max(land_at, lock)
							else kind = nil end
						end
						if kind then
							local t = ready_time(enemy, ab, false, lock, horizon, nil, nil, r)
							if kind == "reduction" and t <= horizon then
								r.guard_at = t
								r.guard_factor = 100 / math.max(1, 100 - H.positive_special(ab, "damage_reduction", 80))
							elseif kind ~= "reduction" then note(kind, t, nm) end
						end
					end
				end
			end
			if not known_escape and H.is_escaper_hero(enemy) then
				r.hit, r.toss = math.min(r.hit, spell_lock), math.min(r.toss, spell_lock)
			end
		end
		return r
	end

	function H.silence_before_escape(me, enemy, info, dist)
		if info.debuff_immune then return false end
		if H.spend_mode(enemy) == 0 then return H.is_escaper_hero(enemy) and info.silence_rem < 0.4 end
		if not H.ab_enabled_in_ui("kez_talon_toss") or not H.ab_off_cd(state.ab.toss, NPC.GetMana(me))
			or dist > H.eff_cast_range(me, state.ab.toss) then return false end
		local window = H.toss_eta(me, enemy, dist, H.get_ping()) + 0.25
		local hard, spell_lock, move_lock = locks(info)
		if spell_lock > window then return false end
		local row, known = kit(enemy), false
		row.item_lock = math.max(hard, info.mute_rem or 0)
		for i = 0, 7 do
			local ab, name = spell(enemy, row, i)
			local kind = REACTION[name]
			if kind == "move" or kind == "save" or kind == "evade" or kind == "reflect" then
				known = true
				local lock = kind == "move" and math.max(move_lock, spell_lock) or spell_lock
				if lock <= window and ready_time(enemy, ab, false, lock, window, nil, true) <= window
					and (name ~= "tusk_snowball" or reaches_kez(enemy, ab, dist)) then return true end
			end
		end
		return not known and H.is_escaper_hero(enemy) and math.max(spell_lock, move_lock) <= window
	end

	function H.can_answer_soon(enemy, info, own, dist, horizon, mark_at)
		local r = response(enemy, info, horizon, own, dist)
		if mark_at then return r.name and REACTION[r.name] and r.earliest >= mark_at and r.earliest <= horizon end
		return r.block <= horizon or r.stop <= horizon or r.toss <= horizon
	end

	local function support_window(me, enemy, own, horizon, now, r)
		local pos = Entity.GetAbsOrigin(enemy)
		if not pos then return 0, false, 0 end
		local team = Entity.GetTeamNum(me)
		local current = encounter()
		local nearby = current.nearby or Heroes.GetAll()
		current.nearby = nearby
		local mx, my = H.unit_xy(me)
		local outside, extra, stop = INF, false, INF
		for i = 1, #(nearby or {}) do
			local u = nearby[i]
			if u ~= enemy and H.is_valid_enemy_hero(u, team, false) then
				local x, y = H.unit_xy(u)
				local dist = x and H.dist2d_xy(x, y, pos.x, pos.y) or INF
				local here = x and mx and H.dist2d_xy(mx, my, x, y) or INF
				local near = dist <= 1650 or here <= 1650
				if near or NPC.GetAbility(u, "chen_hand_of_god") or NPC.GetAbility(u, "omniknight_guardian_angel") then
					if dist <= 1650 then extra = true end
					local row = kit(u)
					local info = row.info or H.inspect_enemy(me, u, now)
					row.info = info
					local hard, spell_lock = locks(info)
					local lifted = info.banish_rem or 0
					if r and r.check_pressure and not r.pressure and hard <= 0 and lifted <= 0 and not info.is_channeling
						and not info.invuln and not info.out_of_game and not info.is_tp and NPC.IsAttacking(u)
						and here <= (NPC.GetAttackRange(u) or 150)+(NPC.GetAttackRangeBonus(u) or 0)+65
						and not NPC.HasState(u,Enum.ModifierState.MODIFIER_STATE_DISARMED)
						and H.estimate_attack_dmg(u,me) >= own.hp*0.25 then r.pressure = true end
					if info.is_channeling and not info.is_tp then
						hard = math.max(hard, info.channel_rem or 0)
						spell_lock = math.max(spell_lock, hard)
					end
					if lifted > 0 then
						hard = math.max(hard, lifted)
						spell_lock = math.max(spell_lock, lifted)
					end
					if (lifted > 0 or (not info.invuln and not info.out_of_game)) and not info.is_tp and hard <= horizon then
						local item_lock = math.max(hard, info.mute_rem or 0)
						row.item_lock = item_lock
						if r then r.here = here end
						if near and item_lock <= horizon then
							for j = 0, 6 do
								local it, nm = inventory(u, row, j)
								if it then
									local heal = nm == "item_mekansm" or nm == "item_guardian_greaves" or nm == "item_holy_locket" or nm == "item_arcane_boots"
									local stop_kez = nm == "item_cyclone" or nm == "item_wind_waker" or nm == "item_sheepstick"
										or nm == "item_force_staff" or nm == "item_hurricane_pike" or nm == "item_abyssal_blade"
									if heal or RESCUE[nm] or stop_kez then
										local cd = Ability.GetCooldown(it) or 0
										if cd <= horizon then
											local save = RESCUE[nm] and dist <= H.eff_cast_range(u, it, enemy)
											local cc = stop_kez and here <= H.eff_cast_range(u, it, me)
											if heal or save or cc then
												local t = ready_time(u, it, true, item_lock, horizon, cd, nil, r)
												if heal then record_heal(r, u, enemy, it, nm, t, dist, nm == "item_holy_locket" and can_charge(r, it)) end
												if save then outside = math.min(outside, t) end
												if cc then stop = math.min(stop, stop_time(own, nm, t)) end
											end
										end
									end
								end
							end
						end
						if spell_lock <= horizon then
							for j = 0, 7 do
								local ab, name = spell(u, row, j)
								if ab and (CURE[name] or RESCUE[name] or REACTION[name] == "disable" or name == "omniknight_guardian_angel") then
									local cd = Ability.GetCooldown(ab) or 0
									if cd <= horizon then
										if CURE[name] then
											ability_heal(r, u, enemy, ab, name, spell_lock, horizon, dist, cd)
										elseif name == "omniknight_guardian_angel" then
											if dist <= H.positive_special(ab, "radius", 700) or NPC.HasScepter(u)
												or H.positive_special(ab, "is_global", 0) > 0 then
												outside = math.min(outside, ready_time(u, ab, false, spell_lock, horizon, cd, nil, r))
											end
										elseif RESCUE[name] and dist <= H.eff_cast_range(u, ab, enemy) then
											outside = math.min(outside, ready_time(u, ab, false, spell_lock, horizon, cd, nil, r))
										end
										if REACTION[name] == "disable" and reaches_kez(u, ab, here) then
											local t = ready_time(u, ab, false, spell_lock, horizon, cd, nil, r)
											stop = math.min(stop, stop_time(own, name, t))
										end
									end
								end
							end
						end
					end
				end
				if outside == 0 then return 0, extra, stop end
			end
		end
		return outside, extra, stop
	end

	function H.echo_finishes(me,enemy,own,info,now,dist,deadline,mult,barrier,react,stop)
		local line = state.tick_cache.echo_line
		if not line or not line.hit or not line.tx or not line.pulse or now < line.hit
			or math.abs(line.hit-line.pulse) > 0.07 or line.owner ~= me or line.enemy ~= enemy
			or own.disarmed or own.hp_pct <= 55 or info.no_damage or info.ethereal or info.untargetable
			or info.stun_unknown or info.borrowed or info.blade_mail or info.invuln or H.spend_mode(enemy) == 0 then return false end
		local t = line.hit+line.gap-now
		if t < 0 or t+0.055 >= deadline or info.stun_rem < t+0.08 or info.immobile_rem < t+0.08
			or not NPC.HasState(enemy,Enum.ModifierState.MODIFIER_STATE_STUNNED) then return false end
		local ab = line.ab
		if ab ~= state.ab.echo or not Entity.IsAbility(ab) or (Ability.GetCooldown(ab) or 0) <= 0.05 then return false end
		local x,y = H.unit_xy(enemy)
		if not x or H.dist2d_xy(line.tx,line.ty,x,y)>32 then return false end
		local dx,dy = x-line.x,y-line.y
		local d = dx*line.fx+dy*line.fy
		if d < 0 or d > H.positive_special(ab,"katana_distance",800)-45
			or math.abs(dx*line.fy-dy*line.fx) > H.positive_special(ab,"katana_radius",200)-45 then return false end
		local dmg = H.echo_hit_floor(me,enemy,ab,mult)
		if dmg < (Entity.GetHealth(enemy) or 0)+barrier then return false end
		if not react then
			react = response(enemy,info,t+0.07,own,dist)
			local outside,_,interrupt = support_window(me,enemy,own,t+0.07,now,react)
			stop = math.min(react.hit,outside,interrupt)
		end
		return stop > t+0.055 and dmg >= health_at(react,enemy,t,false)+barrier
	end

	function H.veil_can_finish(me,enemy,own,info,now,dist,reach,wave,damage,barrier,rush)
		if (type(NPC.IsKillable)=="function" and not NPC.IsKillable(enemy)) then return false end
		local swap = state.stance == "sai" and 0 or H.get_ping()+0.055
		local eta = math.max(wave+swap, (state.attack_ready_at or 0)-now, (state.attack_impact_ready_at or 0)-now)
			+ H.get_ping()+H.face_time(me,enemy)+H.real_attack_point(me)
		local mx,my = H.unit_xy(me)
		local x,y = H.unit_xy(enemy)
		if not mx or not x then return false end
		local vx,vy = H.dance_velocity(enemy,now,mx,my,x,y,info.immobile_rem > 0)
		for pass=1,2 do
			local move = math.max(0,eta-info.immobile_rem)
			local d = H.dist2d_xy(mx,my,x+vx*move,y+vy*move)
			if d <= reach+5 then break end
			if pass==2 or not rush or d > H.positive_special(state.ab.falcon,"rush_range",525) then return false end
			eta = eta+(d-reach)/H.positive_special(state.ab.falcon,"rush_speed",850)
			if own.falcon_rush_rem < eta+0.05 then return false end
		end
		local r = response(enemy,info,eta+0.06,own,dist)
		local rescue,_,interrupt = support_window(me,enemy,own,eta+0.06,now,r)
		if math.min(r.hit,rescue,interrupt) <= eta+0.05 then return false end
		return damage >= health_at(r,enemy,eta,true,false)+barrier
	end

	function H.spare_r_for_attacks(me,enemy,info,own,dist,now,deadline,mult,barrier,react,stop,damage,compare)
		if not cfg.orbwalk or own.disarmed or info.invuln or info.untargetable or info.ethereal
			or info.out_of_game or not H.safe_attack_route(me,enemy,now) then return false end
		local t,_,reach = H.hit_eta(me,enemy,own,dist,now,H.get_ping(),true)
		local mode = H.spend_mode(enemy)
		local rush = own.falcon_rush_rem or 0
		local standing = not NPC.IsRunning(enemy)
		local steady = standing and not NPC.IsAttacking(enemy)
		local grace = mode == 2 and 0.28 or (mode == 1 and 0.19 or 0)
		if own.hp_pct > 55 and rush > deadline and steady and grace > 0 then
			deadline = math.max(deadline,math.min(2.05,rush-0.05,deadline+grace))
		end
		if t > deadline then return false end
		damage = damage or H.basic_hit_floor(me,enemy,mult)
		if damage <= 0 then return false end
		local extra_hit = 0
		if rush > t and state.ab.falcon and Entity.IsAbility(state.ab.falcon) then
			local level = math.min(4,math.max(1,Ability.GetLevel(state.ab.falcon) or 1))
			local echo = H.positive_special(state.ab.falcon,"base_echo_damage",25+level*5)
			extra_hit = H.basic_hit_floor(me,enemy,mult,math.min(1,echo*0.01),0)
		end
		local period = NPC.GetAttackTime(me) or 0
		local cap = period > 0 and math.min(14,1+math.floor((deadline-t+0.001)/period)) or 1
		if not compare and damage*cap + extra_hit*(cap-1) < (Entity.GetHealth(enemy) or 0)+barrier then return false end
		if not react or react.horizon < deadline+0.04 then
			react = response(enemy,info,deadline+0.04,own,dist)
			local outside,_,interrupt = support_window(me,enemy,own,deadline+0.04,now,react)
			stop = math.min(react.hit,outside,interrupt)
		end
		local mx,my = H.unit_xy(me)
		local x,y = H.unit_xy(enemy)
		if not mx or not x then return false end
		local vx,vy = H.dance_velocity(enemy,now,mx,my,x,y,info.immobile_rem > 0)
		if react.late_blink and (damage <= barrier or t+0.05 >= react.late_blink) then
			stop = math.min(stop,react.late_blink)
		end
		local challenged = not steady and standing and cap > 2
			and ((own.hp_pct <= 55 and H.estimate_attack_dmg(enemy,me) >= own.hp*0.08) or H.estimate_attack_dmg(enemy,me) >= own.hp*0.25)
		local total,first_damage,landed = 0,nil,0
		for n=1,cap do
			if t > deadline or t+0.04 >= stop then break end
			if n > 2 and t > info.immobile_rem and (not standing or challenged
				or (t > 1.10 and t+0.045 > deadline and (rush <= t or own.hp_pct <= 55))) then break end
			local move = math.max(0,t-info.immobile_rem)
			if H.dist2d_xy(mx,my,x+vx*move,y+vy*move) > reach+5 then break end
			total,landed = total+damage,n
			if n > 1 and t <= rush and period >= 0.25 then total = total + extra_hit end
			if total > barrier and not first_damage then first_damage=t end
			if total >= health_at(react,enemy,t,false,n>1,first_damage)+barrier then return true,t,n end
			if period <= 0 then break end
			t = t+period
		end
		return false,nil,landed,total,first_damage
	end

	function H.spend_mode(enemy)
		if H.slot_steps_active() then return 0 end
		local mode = cfg.spend or 1
		if mode ~= 0 and state.roster then
			local name = NPC.GetUnitName(enemy)
			if state.roster[name] and ui.force_burst:Get(name) then return 0 end
		end
		return mode
	end

	function H.combo_manta(me, manta, now)
		local ok = H.issue_cast_no_target(me, manta, now, false, "manta")
		if ok then H.dodge_note_disjoint("manta", manta, now) end
		return ok
	end

	function H.prefer_basic_cleanse(me, enemy, own, info, dist, now)
		if state.active_mode ~= "COMBO" or H.spend_mode(enemy) == 0 or own.hp_pct <= 58
			or own.debuff_immune or own.invis or info.blade_mail or info.is_channeling
			or not H.cleanse_control(me, own, now) or not own.basic_complete then return false end
		local tc, ord, ping = state.tick_cache, state.orders, H.get_ping()
		local pending = tc.save_pending
		if H.save_order_blocked(me) or (pending and pending.me == me and now < pending.deadline)
			or (ord.last_ab and now < (ord.sent[ord.last_ab] or 0)) then return true end
		for _, until_at in pairs(ord.observed_cast) do
			if now < until_at then return true end
		end
		if tc.cleanse_danger_at == now or now < (tc.cleanse_unknown_until or 0) then return false end
		local need_manta = false
		for key, p in pairs(state.dodge_projs) do
			if p.impact_at > now and not state.dodge_handled["proj_" .. tostring(key)] then
				if p.response and now < p.response.verify then return true end
				if not cfg.auto_dodge or not cfg.dodge_use_items or not p.disjoint or p.impact_at <= now + ping + 0.02 then return false end
				need_manta = true
			end
		end
		local ally = not need_manta and tc.ally_cleanse
		local wait = ally and ally.me == me and now >= ally.at and ally.hit - now <= ping + 0.18 and now <= ally.hit + 0.06
		local disp = not need_manta and now >= (ord.sent_name.item_disperser or -1) + 0.40
			and H.item_allowed_combo("item_disperser") and H.find_ready_item(me, "item_disperser", own.mana, now)
		local manta = not disp and now >= (ord.sent_name.item_manta or -1) + 0.40
			and H.item_allowed_combo("item_manta") and H.find_ready_item(me, "item_manta", own.mana, now)
		if not wait and not disp and not manta then return false end
		local radius = cfg.bkb_distance or 600
		if dist > radius or info.stun_rem > 0 or info.hex_rem > 0 or H.count_capable_threats(me, radius) ~= 1 then return false end
		local horizon = ping + 0.40
		local r = response(enemy, info, horizon, own, dist)
		if r.earliest <= horizon or r.toss <= horizon then return false end
		local outside, _, stop = support_window(me, enemy, own, horizon, now, r)
		if outside <= horizon or stop <= horizon then return false end
		if r.heals then
			local increase = health_at(r,enemy,horizon,false,true) - H.finish_hp(enemy,horizon)
			local per_hit = H.basic_hit_floor(me,enemy,H.physical_floor_mult(enemy))
			if increase >= math.max(60,per_hit) then return false end
		end
		if wait then return true end
		if disp then return H.cleanse_disperser(me, enemy, own, info, dist, disp, now) end
		return H.combo_manta(me, manta, now)
	end

	local function hint(enemy, now, key, a, b)
		local text = a and string.format(L(key), a, b) or L(key)
		state.spend_hint = { target = enemy, text = text, until_at = now + 0.72, serial = state.orders.serial, mode = H.spend_mode(enemy) }
	end

	local function show_protection(enemy, info, mode, now)
		if not state.builder_open or state.builder_slot ~= 0 or not cfg.draw_enable then return end
		local both = (info.aeon and (info.grave or info.promise)) or (info.grave and info.promise) or info.ethereal
		local key = both and "kez_wait_combo" or info.aeon and "kez_wait_disk"
			or info.grave and "kez_wait_grave" or info.promise and "kez_wait_promise" or "kez_wait_combo"
		local h = state.spend_hint
		if not h or h.duration_key ~= key then
			h = { duration_key = key, text = L(key) }
			state.spend_hint = h
		end
		local left = math.max(info.protected_rem or 0, info.ethereal_rem or 0)
		h.target, h.serial, h.mode = enemy, state.orders.serial, mode
		h.until_at = now + 0.18
		h.due = left > 0 and left < math.huge and now + left or nil
	end

	function H.current_spend_hint()
		local h = state.spend_hint
		if not h or state.active_mode ~= "COMBO" or H.slot_steps_active() or h.target ~= state.target
			or h.serial ~= state.orders.serial then return end
		local now = GameRules.GetGameTime()
		if now > h.until_at or not Entity.IsEntity(h.target) or not Entity.IsAlive(h.target)
			or H.no_vision(h.target) or h.mode ~= H.spend_mode(h.target) then return end
		if h.due then
			local tenth = math.ceil((h.due - now) * 10)
			if tenth <= 0 then return end
			if tenth ~= h.tenth then
				h.tenth = tenth
				h.timed = h.duration_key and string.format(L("kez_wait_clock"), h.text, tenth / 10)
					or string.format(L(h.tp_key), tenth / 10)
			end
			return h.timed
		end
		return h.text
	end

	function H.try_open_hex(me, enemy, info, own, dist, mana, now, blink, landing)
		if H.spend_mode(enemy) == 0 or info.linken or info.debuff_immune or info.ethereal or info.no_damage
			or info.is_channeling or info.lotus or info.stun_unknown or info.stun_rem > 0.05 or info.hex_rem > 0.05
			or not H.item_allowed_combo("item_sheepstick") or (state.orders.observed_hard_cc[enemy] or 0) > now
			or (state.orders.observed_cc[enemy] or 0) > now then return false end
		local hex = H.find_ready_item(me, "item_sheepstick", mana, now)
		if not hex or dist > H.eff_cast_range(me, hex, enemy) or mana < (Ability.GetManaCost(hex) or 0) + (Ability.GetManaCost(blink) or 0) then return false end
		local direct = H.get_ping() + H.face_time(me, enemy) + math.max(0, Ability.GetCastPoint(hex, true) or 0)
		local tick = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick() or 0
		local gap = tick > 0 and tick < 0.25 and math.ceil(0.036 / tick) * tick or 0.036
		local after_jump = direct + math.max(gap, H.get_ping()) + math.max(0, Ability.GetCastPoint(blink, true) or 0)
		local ex, ey = H.unit_xy(enemy)
		local gap_after = landing and ex and H.dist2d_xy(ex, ey, landing.x, landing.y)
		local crisis = response(enemy, info, after_jump, own, dist, gap_after, H.get_ping() + (Ability.GetCastPoint(blink, true) or 0))
		if crisis.block > after_jump or (crisis.block > 0 and crisis.block < direct - 0.001) then return false end
		if H.issue_cast_target(hex, enemy, now, false, "preempt_" .. (crisis.name or "response")) then
			hint(enemy, now, "kez_finish_lock")
			return true
		end
		return false
	end

	function H.secure_dance_hit(me, e, own, now, eta, damage, hits, primary, first_damage)
		local row = kit(e)
		local info = primary or row.info or H.inspect_enemy(me, e, now)
		row.info = info
		if (type(NPC.IsKillable) == "function" and not NPC.IsKillable(e)) or info.stun_unknown
			or info.immobile_rem < eta + 0.06 or math.max(info.stun_rem, info.hex_rem) < eta + 0.06
			or info.no_damage or info.ethereal or info.is_channeling or info.untargetable then return false end
		local mx, my = H.unit_xy(me)
		local ex, ey = H.unit_xy(e)
		if not mx or not ex then return false end
		local r = response(e, info, eta + 0.06, own, H.dist2d_xy(mx, my, ex, ey))
		local rescue, _, stop = support_window(me, e, own, eta + 0.06, now, r)
		if math.min(r.hit, rescue, stop) <= eta + 0.06 then return false end
		return damage >= health_at(r, e, eta, true, hits > 1, first_damage)
	end

	local function follow_katana(kat, left, now, last)
		if not kat or not Entity.IsAbility(kat) or (Ability.GetLevel(kat) or 0) <= 0
			or left < (Ability.GetManaCost(kat) or 0) or (state.stance == "katana" and Ability.IsHidden(kat)) then return false end
		local cd = Ability.GetCooldown(kat) or 0
		if cd > 0.05 then return cd+0.07 < last end
		return state.stance == "sai" or H.ab_ready(kat,left,now)
	end

	local function post_dance(me, enemy, info, own, val, mana, now, dist, reach, mult, react, until_t, after)
		if val.tgt_hits < 2 or own.disarmed or info.untargetable or info.ethereal or info.invuln or info.out_of_game then return false end
		if after + 0.045 >= until_t then return false,"save_before_follow" end
		local mx,my = H.unit_xy(me)
		local x,y = H.unit_xy(enemy)
		if not mx or not x then return false end
		local vx,vy = H.dance_velocity(enemy,now,mx,my,x,y,info.immobile_rem > 0)
		local move = math.max(0,after+0.033-info.immobile_rem)
		local end_dist = H.dist2d_xy(mx,my,x+vx*move,y+vy*move)
		if end_dist > val.radius or not H.safe_attack_route(me,enemy,now) then return false,"unsafe_follow" end
		local hit = H.basic_hit_floor(me,enemy,mult)
		local can_hit = cfg.orbwalk and hit > 0 and end_dist <= reach
		local hand = can_hit and hit or 0
		local follow = hand
		local kat = state.ab.katana
		local left = mana - (Ability.GetManaCost(state.ab.raptor) or 0)
		if hit > 0 and cfg.katana_execute and (info.katana_stacks or 0) > 0 and (info.katana_bleed_rem or 0) > after+0.12
			and end_dist <= H.katana_e_range(me) and not info.linken and not (cfg.reflect_safe and info.lotus) and not info.blade_mail
			and H.ab_enabled_in_ui("kez_kazurai_katana") and follow_katana(kat,left,now,val.last_strike) then
			local exec = H.calc_katana_execute(me,enemy,info)
			local keep = math.max(0,1-after/info.katana_bleed_rem)
			local stored = math.max(0,exec.raw - (NPC.GetTrueDamage(me) or 0))
			follow = math.max(follow,hit+stored*keep*mult)
		end
		if follow <= 0 then return false,"no_follow" end
		local hp = health_at(react,enemy,after,true,true,val.tgt_first+math.floor(val.tgt_barrier/val.tgt_per)*val.tgt_interval) + val.tgt_barrier
		local dealt = val.tgt_per*val.tgt_hits
		if hp == INF then return false end
		local direct = dealt+follow >= hp
		local mode = H.spend_mode(enemy)
		if not direct and (mode == 2 or not can_hit or val.tgt_hits < 3 or dealt < hp*0.50) then return false end
		local spare,_,count,raw,first_damage = H.spare_r_for_attacks(me,enemy,info,own,dist,now,after,mult,val.tgt_barrier,react,until_t,hit,not direct)
		if spare then return false,"faster_attacks" end
		if direct then return true,"burst" end
		if not count or count == 0 then return false end
		local first = H.hit_eta(me,enemy,own,dist,now,H.get_ping(),true)
		local period = NPC.GetAttackTime(me) or 0
		local gain = 0
		local regen = type(NPC.GetHealthRegen) == "function" and math.max(0,NPC.GetHealthRegen(enemy) or 0) or 0
		if regen*period >= hit then return false end
		if first < INF and period > 0 and hand > 0 then
			local no_r_hp = health_at(react,enemy,after,false,count>1,first_damage)+val.tgt_barrier
			if no_r_hp == INF or raw >= no_r_hp then return false end
			local extra_hit = 0
			if own.falcon_rush_rem > after and state.ab.falcon and Entity.IsAbility(state.ab.falcon) then
				local flv = math.min(4,math.max(1,Ability.GetLevel(state.ab.falcon) or 1))
				local epct = H.positive_special(state.ab.falcon,"base_echo_damage",25+flv*5)
				extra_hit = H.basic_hit_floor(me,enemy,mult,math.min(1,epct*0.01),0)
			end
			local per_step = hit + ((period >= 0.25 and own.falcon_rush_rem > after) and extra_hit or 0)
			local step = math.max(1,per_step-regen*period)
			local no_r_time = first + math.max(0,math.ceil((no_r_hp-raw)/step)+count-1)*period
			local with_r_time = after + math.max(0,math.ceil((hp-dealt-follow)/step))*period
			gain = no_r_time - with_r_time
			if dealt + follow - raw < hit*2 or gain < 0.4 then return false end
		end
		if gain > 0 and (mode == 0 or (gain >= math.max(0.9,period) and dist < reach and not NPC.IsRunning(enemy))
			or (NPC.IsAttacking(enemy) and (gain >= math.max(0.75,period) or H.estimate_attack_dmg(enemy,me) >= own.hp*0.12))
			or info.immobile_rem >= val.tgt_first+0.06
			or (not NPC.IsRunning(enemy) and dist < reach and own.hp_pct <= 65)) then return true,"pressure" end
		return false
	end

	function H.dance_finishes(me, enemy, info, own, val, mana, now)
		if (type(NPC.IsKillable) == "function" and not NPC.IsKillable(enemy)) or not val.tgt_per or val.tgt_per <= 0 then return false end
		local mx,my = H.unit_xy(me)
		local x,y = H.unit_xy(enemy)
		if not mx or not x then return false end
		local dist = H.dist2d_xy(mx,my,x,y)
		local swap = state.stance == "sai" and H.get_ping()+0.055 or 0
		local first = val.tgt_first
		local last = first + (val.tgt_hits-1)*val.tgt_interval
		local follow = val.last_strike and val.tgt_hits >= 2 and not own.disarmed
		local after = follow and (math.max(val.last_strike,(state.attack_ready_at or 0)-now,(state.attack_impact_ready_at or 0)-now)
			+H.get_ping()+H.face_time(me,enemy)+H.real_attack_point(me))
		local horizon = follow and after+0.06 or last+0.045
		local first_damage = first + math.floor(val.tgt_barrier/val.tgt_per)*val.tgt_interval
		local clear = val.tgt_per > val.tgt_barrier and val.tgt_dmg+0.01 >= val.tgt_per*val.tgt_hits-val.tgt_barrier
		local react = response(enemy,info,horizon,own,dist,nil,nil,nil,clear and first or nil)
		local outside,_,interrupt = support_window(me,enemy,own,horizon,now,react)
		local until_t = math.min(react.hit,outside,interrupt)
		local mult = H.physical_floor_mult(enemy)
		if H.echo_finishes(me,enemy,own,info,now,dist,math.min(first+0.20,horizon),mult,val.tgt_barrier,react,until_t) then return false,"echo_pending" end
		if not info.ethereal and not info.invuln and not info.out_of_game then
			local t_e = H.get_ping() + swap + (Ability.GetCastPoint(state.ab.katana, true) or 0)
			local p_e = H.predict_pos(enemy, t_e, now)
			local d_e = p_e and H.dist2d_xy(mx, my, p_e.x, p_e.y) or dist
			if not own.disarmed and cfg.katana_execute and info.katana_stacks > 0 and info.katana_bleed_rem > t_e
				and not info.linken and not info.untargetable and not (cfg.reflect_safe and info.lotus)
				and d_e <= H.katana_e_range(me) and H.ab_enabled_in_ui("kez_kazurai_katana")
				and (state.stance == "katana" and H.ab_ready(state.ab.katana,mana,now)
					or state.stance == "sai" and H.ab_off_cd(state.ab.katana,mana) and H.ab_ready(state.ab.switch,0,now) and not H.switch_pending(now))
				and not (own.hp_pct <= 55 and H.katana_reflect(own,info))
				and not H.contact_risk(me,enemy,own,now,"kez_kazurai_katana",dist,info,0) then
				local exec_e = H.calc_katana_execute(me,enemy,info)
				if exec_e.lethal and (exec_e.burst_net or 0) >= health_at(react,enemy,t_e,true) then return false,"faster_E" end
			end
			if H.ab_enabled_in_ui("kez_talon_toss") and H.ab_off_cd(state.ab.toss,mana)
				and (state.orders.observed_silence[enemy] or 0) <= now
				and not info.linken and not info.debuff_immune and not (cfg.reflect_safe and info.lotus) and not info.untargetable
				and not H.contact_risk(me,enemy,own,now,"kez_talon_toss",dist,info)
				and dist <= H.eff_cast_range(me,state.ab.toss,enemy)
				and (state.stance=="sai" and H.ab_ready(state.ab.toss,mana,now)
					or state.stance=="katana" and H.ab_ready(state.ab.switch,0,now) and not H.switch_pending(now)) then
				local t_cast = (state.stance=="katana" and (H.get_ping()+0.055) or H.get_ping()) + (Ability.GetCastPoint(state.ab.toss,true) or 0.2)
				local p_toss = H.predict_pos(enemy, t_cast, now)
				local d_toss = p_toss and H.dist2d_xy(mx, my, p_toss.x, p_toss.y) or dist
				local t = H.toss_eta(me,enemy,dist,H.get_ping(),info,now)
				if d_toss <= H.eff_cast_range(me,state.ab.toss,enemy)
					and t+0.035 < math.min(first,react.toss,outside) and H.toss_damage(state.ab.toss)*mult
					>= health_at(react,enemy,t,true) + val.tgt_barrier then return false,"faster_toss" end
			end
			local q = state.ab.echo
			if not own.disarmed and not own.rooted and not own.coiled and not own.ruptured
				and H.ab_enabled_in_ui("kez_echo_slash")
				and (state.stance == "katana" and H.ab_ready(q,mana,now)
					or state.stance == "sai" and H.ab_off_cd(q,mana) and H.ab_ready(state.ab.switch,0,now) and not H.switch_pending(now)) then
				local t = H.get_ping() + (Ability.GetCastPoint(q,true) or 0.2) + swap
				local dmg = H.echo_hit_floor(me,enemy,q,mult)
				if t+0.035 < math.min(until_t,first) and dmg >= health_at(react,enemy,t,true) + val.tgt_barrier
					and H.echo_can_connect(me,enemy,info,now) and not H.carapace_risk(me,enemy,own,now,t) then
					local aim = H.echo_slash_check(me,enemy,info,own,now)
					if aim.in_range and aim.safe and aim.aligned then return false,"faster_echo" end
				end
			end
		end
		for i=1,val.tgt_hits do
			local at = first+(i-1)*val.tgt_interval
			if at+0.035 >= until_t then return false,"save_before_hit" end
			if val.tgt_per*i-val.tgt_barrier >= health_at(react,enemy,at,true,i>1,first_damage) then
				local spare = H.spare_r_for_attacks(me,enemy,info,own,dist,now,at,mult,val.tgt_barrier,react,until_t)
				return not spare,spare and "faster_attacks" or "finish"
			end
		end
		if follow then
			return post_dance(me,enemy,info,own,val,mana,now,dist,H.ordinary_reach(me,own,enemy),mult,react,until_t,after)
		end
		return false
	end

	local function try_multi(me, enemy, info, own, dist, now)
		if state.stance ~= "katana" or own.silenced or info.stun_unknown or not H.ab_enabled_in_ui("kez_raptor_dance")
			or not H.ab_ready(state.ab.raptor, own.mana, now) or dist > H.raptor_radius(me)
			or math.max(info.stun_rem, info.hex_rem) < H.raptor_cast_time() + H.get_ping() + 0.06 then return false end
		if info.immobile_rem < H.raptor_cast_time() + H.get_ping() + 0.06 then return false end
		local val = H.calc_raptor_value(me, now, { target = enemy, secure = true, primary = info })
		if (val.secured or 0) < math.max(2, cfg.raptor_min_enemies or 2) or not val.main_secured or val.bm_danger then return false end
		if H.try_cast_raptor_dance(me, enemy, info, own, own.mana, now, true, false, val) then
			hint(enemy, now, "kez_finish_area", val.secured)
			return true
		end
		return false
	end

	local function needs_bkb(me, enemy, own, info, dist, now, quick)
		if not own.debuff_immune and not own.muted and cfg.items_enable and H.item_allowed_combo("item_black_king_bar")
			and H.find_ready_item(me, "item_black_king_bar", own.mana, now) then
			local mx, my, mz = H.unit_xy(me)
			local count = H.count_capable_threats_at(me, mx, my, mz, cfg.bkb_distance or 600)
			if quick and count == 2 and cfg.bkb_smart and own.hp * 100 > own.max_hp * 58 and not own.rooted
				and not own.silenced and not info.blade_mail and info.stun_rem <= 0 and info.hex_rem <= 0
				and dist <= (cfg.bkb_distance or 600) then return false end
			return H.bkb_engage_needed(me, enemy, own, info, dist, now, count, 0)
		end
		return false
	end

	function H.try_priority_r(me,enemy,info,own,dist,mana,now,phase)
		if own.silenced or own.silver_edge_ready or info.is_channeling or info.borrowed or info.no_damage
			or state.blink_intent or now < (state.attack_swing_until or 0) or now < (state.pending_atk_until or 0)
			or H.switch_pending(now) then return false end
		local hp_low = own.hp_pct <= (cfg.raptor_heal_hp or 45)
		local low = hp_low and (phase ~= "urgent" or own.hp_pct <= (cfg.save_hp_pct or 28))
		if phase == "heal" and not low then return false end
		local ready = H.ab_off_cd(state.ab.raptor,mana) and H.ab_enabled_in_ui("kez_raptor_dance")
		local veil = phase ~= "heal" and not low and state.stance == "sai" and cfg.ravens_veil_mode == 0
			and H.ab_off_cd(state.ab.veil,mana) and H.ab_enabled_in_ui("kez_ravens_veil")
		if not ready and not veil then return false end
		if not low then
			if not state.first_move_done and (cfg.first_stance or 0) ~= 0 then return false end
			local cache = encounter()
			local enemies = cache.nearby or Heroes.GetAll()
			cache.nearby = enemies
			if not enemies or #enemies < 3 then return false end
			local team,c = Entity.GetTeamNum(me),0
			local x,y = H.unit_xy(me)
			if not x then return false end
			local reach = veil and H.positive_special(state.ab.veil,"blast_radius",1500) or H.raptor_radius(me)+320
			for i=1,#enemies do
				local u = enemies[i]
				if H.is_valid_enemy_hero(u,team,false) then
					local ex,ey = H.unit_xy(u)
					if ex and H.dist2d_xy(x,y,ex,ey) <= reach then c = c + 1 end
					if c >= 3 then break end
				end
			end
			if c < 3 then return false end
		end
		if ready and (state.stance == "katana" or H.ab_ready(state.ab.switch,0,now)) then
			local val = H.calc_raptor_value(me,now,{target=enemy,primary=info})
			if (low and val.real_count > 0) or (val.fighting_count >= 3 and val.tgt_hits > 0) then
				local ok,why = H.raptor_allowed(me,enemy,info,own,val,mana)
				if ok and (why=="heal" or why=="group" or (why=="always" and low))
					and not needs_bkb(me,enemy,own,info,dist,now) then
					if H.try_cast_raptor_dance(me,enemy,info,own,mana,now,false,false,val) then return true end
				end
			end
		end
		if veil and H.count_unmarked_in_radius(me,H.positive_special(state.ab.veil,"blast_radius",1500)-48,3,enemy,now) >= 3
			and not needs_bkb(me,enemy,own,info,dist,now) then
			return H.try_cast_ravens_veil(me,enemy,info,own,mana,now,false)
		end
		return false
	end

	local function save_defense(me, own, info, now)
		if own.silver_edge_ready then return true end
		if own.hp * 100 <= (cfg.raptor_heal_hp or 45) * own.max_hp and not own.silenced
			and H.ab_enabled_in_ui("kez_raptor_dance") and H.ab_off_cd(state.ab.raptor, own.mana)
			and (state.stance == "katana" or H.ab_ready(state.ab.switch, 0, now)) then
			local val = H.calc_raptor_value(me, now)
			return val.real_count > 0 and val.est_heal > 0 and not (cfg.bm_safe and val.bm_danger)
		end
		return false
	end

	local function toss_available(me, enemy, info, own, dist, now)
		local ab = state.ab.toss
		if own.silenced or info.debuff_immune or info.linken or (cfg.reflect_safe and info.lotus) or info.ethereal or info.no_damage
			or not H.ab_enabled_in_ui("kez_talon_toss") or not H.ab_off_cd(ab, own.mana)
			or dist > H.eff_cast_range(me, ab, enemy) or (state.orders.observed_silence[enemy] or 0) > now then return false end
		if state.stance == "sai" then return H.ab_ready(ab, own.mana, now) end
		return state.stance == "katana" and H.ab_ready(state.ab.switch, 0, now) and not H.switch_pending(now)
	end

	local function echo_opener(me, enemy, own, info, dist, hp, mult, now)
		local ab = state.ab.echo
		if state.stance ~= "katana" or own.silenced or own.disarmed or own.rooted or own.ruptured or own.coiled
			or (cfg.first_stance == 2 and not state.first_move_done) or not H.ab_enabled_in_ui("kez_echo_slash")
			or not H.ab_ready(ab, own.mana, now)
			or dist > H.positive_special(ab, "katana_distance", 800) - 30 then return INF, 0 end
		local level = math.max(1, math.min(4, Ability.GetLevel(ab) or 1))
		local pct = H.positive_special(ab, "katana_echo_damage", 15 + level * 15)
		local factor = math.min(1, pct > 1 and pct * 0.01 or pct)
		local base = H.positive_special(ab, "echo_base_damage", 10 + level * 30)
		if ((NPC.GetTrueDamage(me) or 0) * factor + base) * mult < hp then return INF, 0 end
		local dmg = H.basic_hit_floor(me, enemy, mult, factor, base)
		if dmg < hp then return INF, 0 end
		local dt = H.get_ping() + math.max(0, Ability.GetCastPoint(ab, true) or 0)
		if H.carapace_risk(me, enemy, own, now, dt) then return INF, 0 end
		local aim = H.echo_slash_check(me, enemy, info, own, now)
		if not aim.in_range or not aim.safe or not aim.aligned then return INF, 0 end
		return dt, dmg
	end

	function H.track_tp(me, enemy, now, duration, tag, mark_required)
		if H.spend_mode(enemy) == 0 then return end
		state.tp_contact = { owner = me, target = enemy, sent = now, serial = state.orders.serial,
			until_at = now + duration + (tag == "mark" and 0.17 or 0.06), kind = tag,
			contact_at = now + duration, mark_required = mark_required }
		local key = tag == "mark" and "kez_tp_wait" or "kez_tp_contact"
		hint(enemy, now, key, duration)
		state.spend_hint.tp_key, state.spend_hint.due, state.spend_hint.until_at = key, now + duration, now + duration
	end

	function H.tp_pending(me, enemy, info, now)
		local w = state.tp_contact
		if not w then return false end
		if w.owner ~= me or w.target ~= enemy or not info.is_tp or w.serial ~= state.orders.serial or now < w.sent
			or now >= w.until_at or H.spend_mode(enemy) == 0 then
			state.tp_contact = nil
			return false
		end
		if w.kind == "mark" then
			if (info.own_mark_rem or 0) > 0 then state.tp_contact = nil end
			return false
		end
		local left = w.contact_at - now
		local check = left > H.get_ping() + 0.05 and (not w.mark_required or (info.own_mark_rem or 0) <= left)
		if w.kind == "toss" then
			local ab = state.ab.toss
			if info.debuff_immune or info.linken or info.ethereal or not ab or not Entity.IsAbility(ab)
				or (check and (info.no_damage or H.toss_damage(ab) * H.physical_floor_mult(enemy) < H.finish_hp(enemy, left) + H.physical_barrier(enemy)))
				or (now >= w.sent + H.get_ping() + (Ability.GetCastPoint(ab, true) or 0) + 0.12
				and (Ability.GetCooldown(ab) or 0) < 0.05) then
				state.tp_contact = nil
				return false
			end
		elseif w.kind == "echo" then
			return true
		elseif w.mark_required and check then
			state.tp_contact = nil
			return false
		elseif state.attack_target ~= enemy or (not state.attack_swing_started and now >= (state.pending_atk_until or 0)) then
			state.tp_contact = nil
			return false
		end
		return true
	end

	function H.tp_window(me, enemy, info, own, dist, now)
		if not info.is_tp or H.spend_mode(enemy) == 0 then return false end
		local rem, ping = info.channel_rem, H.get_ping()
		if info.borrowed or info.ethereal or save_defense(me, own, info, now) or needs_bkb(me, enemy, own, info, dist, now, false) then return false end
		if rem <= ping + 0.08 then return true end
		local pending = state.tp_contact
		local casting = pending and pending.kind == "mark"
		local hit, committed = INF, false
		if cfg.orbwalk and not own.disarmed and dist <= H.ordinary_reach(me, own, enemy) and H.safe_attack_route(me, enemy, now) then
			hit, committed = H.hit_eta(me, enemy, own, dist, now, ping)
			if committed and hit + 0.02 < rem then return true end
		end
		local toss = toss_available(me, enemy, info, own, dist, now)
			and not H.contact_risk(me, enemy, own, now, "kez_talon_toss", dist, info)
		local throw = toss and H.toss_eta(me, enemy, dist, ping) or INF
		if not info.no_damage and (hit + 0.04 < rem or throw + 0.04 < rem or state.stance == "katana") then
			local mult, barrier = H.physical_floor_mult(enemy), H.physical_barrier(enemy)
			if hit + 0.04 < rem and H.basic_hit_floor(me, enemy, mult) >= H.finish_hp(enemy, hit) + barrier then
				if now < (state.attack_ready_at or 0) or now < (state.pending_atk_until or 0) or now < (state.attack_swing_until or 0) then return true end
				if H.issue_attack(me, enemy, now, "tp_finish") then
					H.track_tp(me, enemy, now, hit, "attack")
					return true
				end
			end
			if state.stance == "katana" and not info.blade_mail then
				local eta, damage = echo_opener(me, enemy, own, info, dist, Entity.GetHealth(enemy) + barrier, mult, now)
				if eta + 0.14 < math.min(rem, throw) and damage >= H.finish_hp(enemy, eta + 0.10) + barrier
					and H.issue_cast_no_target(me, state.ab.echo, now, false, "tp_finish_echo") then
					H.track_tp(me, enemy, now, eta + 0.10, "echo")
					return true
				end
			end
			if throw + 0.04 < rem and H.toss_damage(state.ab.toss) * mult >= H.finish_hp(enemy, throw) + barrier
				and H.try_cast_talon_toss(me, enemy, info, own, own.mana, now, true, true) then
				if state.orders.last_action == "kez_talon_toss" then H.track_tp(me, enemy, now, throw, "toss") end
				return true
			end
		end
		if casting then return true end
		local function conserve()
			if info.linken or info.blade_mail or info.has_mark or info.no_damage or NPC.IsRunning(enemy) then return false end
			if rem > 0.9 and H.spend_mode(enemy) == 1 then
				local hp = (Entity.GetHealth(enemy) or 0) + H.physical_barrier(enemy)
				local interval = math.max(0.1, NPC.GetAttackTime(me) or 1)
				local hits = math.ceil(rem / interval)
				local damage = NPC.GetTrueDamage(me) or 0
				local budget = damage * hits
				if throw + 0.05 < rem then budget = budget + H.toss_damage(state.ab.toss) end
				local q = state.ab.echo
				if not own.silenced and H.ab_enabled_in_ui("kez_echo_slash") and H.ab_off_cd(q, own.mana) then
					local lvl = math.max(1, math.min(4, Ability.GetLevel(q) or 1))
					local pct = H.positive_special(q, "katana_echo_damage", 15 + lvl * 15)
					local strike = damage * (pct > 1 and pct * 0.01 or pct) + H.positive_special(q, "echo_base_damage", 10 + lvl * 30)
					local total, gap = H.echo_strikes(q)
					budget = budget + strike * math.min(total, math.ceil(rem / gap))
				end
				if hp <= budget * H.physical_floor_mult(enemy) then return false end
			end
			if hit + 0.03 < rem and not committed then H.tick_orbwalk(me, enemy, own, now) end
			return true
		end
		local swap = state.stance == "katana"
		local veil, e = state.ab.veil, state.ab.parry
		local broken = Enum.ModifierState.MODIFIER_STATE_PASSIVES_DISABLED
		if (state.stance ~= "sai" and not swap) or own.silenced or own.invis or info.has_mark
			or (broken and NPC.HasState(me, broken)) or info.blade_mail or info.no_damage or cfg.ravens_veil_mode == 2
			or not H.ab_enabled_in_ui("kez_ravens_veil") or (not swap and not H.ab_ready(veil, own.mana, now))
			or (swap and (not H.ab_off_cd(veil, own.mana) or not H.ab_ready(state.ab.switch, 0, now) or H.switch_pending(now)))
			or not e or not Entity.IsAbility(e) or (Ability.GetLevel(e) or 0) < 1
			or (state.orders.observed_hard_cc[enemy] or 0) > now or (state.orders.observed_cc[enemy] or 0) > now
			or dist > H.positive_special(veil, "blast_radius", 1500) - 48 then return conserve() end
		local after = own.mana - (Ability.GetManaCost(veil) or 0)
		if toss and after < (Ability.GetManaCost(state.ab.toss) or 0) then throw = INF end
		local cp = Ability.GetCastPoint(veil, true)
		local wave = ping + (cp and cp > 0 and cp or 0.30) + dist / H.positive_special(veil, "blast_speed", 1500)
		if swap and dist > H.positive_special(state.ab.switch, "sai_attack_range", 150) then hit = INF end
		if wave + math.min(hit, throw) + 0.12 + (swap and ping + 0.10 or 0) >= rem then return conserve() end
		local need = cfg.ravens_veil_mode == 1 and 1 or (cfg.ravens_veil_min_enemies or 1)
		if need > 1 and H.count_unmarked_in_radius(me, H.positive_special(veil, "blast_radius", 1500) - 48, need) < need then return conserve() end
		if swap then
			if H.want_stance(me, "sai", now) == "swapped" then return true end
			return conserve()
		end
		if H.issue_cast_no_target(me, veil, now, false, "tp_veil") then
			H.track_tp(me, enemy, now, wave, "mark")
			return true
		end
		return false
	end

	local function watch(me, enemy, own, info, dist, now, hp, shield)
		local w = state.finish_watch
		if not w then return false end
		if w.target ~= enemy or w.serial ~= state.orders.serial or now < w.sent then
			state.finish_watch, state.spend_hint = nil, nil
			return false
		end
		if w.toss then
			if now >= w.launch and now <= w.deadline and Entity.IsAbility(w.toss) then
				local t = H.toss_contact(w.x, w.y, enemy, now, w.launch, w.speed, info.immobile_rem)
				w.land = math.min(w.deadline, t)
			end
			local left = math.max(0, w.land - now)
			local confirmed = Entity.IsAbility(w.toss) and (Ability.GetCooldown(w.toss) or 0) > 0.05
			if not info.debuff_immune and not info.linken and not (cfg.reflect_safe and info.lotus) and (not info.blade_mail or not cfg.bm_safe)
				and now <= w.land + 0.045 and (confirmed or now < w.ack) and Entity.IsAbility(w.toss) then
				local mult = H.physical_floor_mult(enemy)
				local dmg = H.toss_damage(w.toss) * mult
				if w.observed and not w.pair and dmg < hp + shield then return false end
				if needs_bkb(me, enemy, own, info, dist, now) then return false end
				local r = response(enemy, info, left + 0.04, own, dist)
				if r.toss > left + 0.04 and support_window(me, enemy, own, left + 0.04, now, r) > left + 0.04
					and not save_defense(me, own, info, now) then
					if w.pair and hp + shield < w.hp + w.shield and left <= 0.04 then
					elseif dmg >= health_at(r, enemy, left, false) + shield then return true
					elseif w.pair and not own.disarmed and cfg.orbwalk and dist <= H.ordinary_reach(me, own, enemy)
						and info.immobile_rem >= left + H.real_attack_point(me) + H.get_ping() + 0.06
						and dmg + H.basic_hit_floor(me, enemy, mult) >= health_at(r, enemy, left, false, true) + shield then
						return true
					end
				end
			end
			if w.observed and now <= w.land + 0.045 and (confirmed or now < w.ack) then return false end
			if not confirmed then
				state.finish_failed_target, state.finish_failed_until = enemy, now + 0.65
			end
		else
			if now < (state.attack_swing_until or 0) or now < (state.pending_atk_until or 0) then return true end
			if not w.swing or w.cancelled or hp + shield >= w.hp + w.shield then
				if w.swing and not w.cancelled and now < w.land + 0.055 then return true end
				state.finish_failed_target, state.finish_failed_until = enemy, now + 0.65
			else
				state.finish_continue = { owner = me, target = enemy, serial = w.serial, until_at = w.next_attack or now }
			end
		end
		state.finish_watch, state.spend_hint = nil, nil
		return false
	end

	local function remember(enemy, now, t, hp, shield, toss, release, me)
		local w = { owner = me, target = enemy, sent = now, land = now + t, hp = hp, shield = shield, serial = state.orders.serial }
		if toss then
			w.toss, w.speed = toss, H.positive_special(toss, "speed", 2000)
			w.x, w.y = H.unit_xy(me)
			w.launch, w.ack, w.deadline = now + release, now + release + 0.07, now + t + 0.25
		end
		state.finish_watch = w
	end

	function H.observe_toss(me, enemy, info, dist, now, toss)
		local t, release = H.toss_eta(me, enemy, dist, H.get_ping(), info, now)
		remember(enemy, now, t, Entity.GetHealth(enemy) or 0, H.physical_barrier(enemy), toss, release, me)
		state.finish_watch.observed = true
	end

	local function protect_budget(me, enemy, own, info, dist, now, mode)
		if info.borrowed or info.is_channeling or state.blink_intent or state.stance == "unknown"
			or not cfg.orbwalk or own.disarmed or own.rooted or own.silenced or own.silver_edge_ready
			or own.hp_pct <= 58 or info.blade_mail or dist > 800 or cfg.raptor_mode == 1 then return false end
		local budget = H.basic_hit_floor(me, enemy, H.physical_floor_mult(enemy)) * (mode == 2 and 3 or 2)
		if budget <= 0 or (Entity.GetHealth(enemy) or 0) > budget then return false end
		local r = response(enemy, info, 0.45, own, dist)
		if r.earliest <= 0.45 then return false end
		local outside, extra, stop = support_window(me, enemy, own, 0.45, now, r)
		if extra or outside <= 0.45 or stop <= 0.45 or health_at(r, enemy, 0.45, false) + H.physical_barrier(enemy) > budget
			or needs_bkb(me, enemy, own, info, dist, now) then return false end
		if now < (state.attack_swing_until or 0) or now < (state.pending_atk_until or 0) then return true end
		if info.has_dispellable_save and cfg.items_enable and not own.muted and not info.linken
			and not (cfg.reflect_safe and info.lotus) and H.item_allowed_combo("item_nullifier") then
			local it = H.find_ready_item(me, "item_nullifier", own.mana, now)
			if it and H.dispel_active_save(me, enemy, info, it, now, dist) then return true end
		end
		if info.ethereal and cfg.items_enable and not own.muted and not info.linken
			and not (cfg.reflect_safe and info.lotus) and H.item_allowed_combo("item_dagon")
			and H.find_ready_dagon(me, own.mana, now) then
			return false
		end
		if info.ethereal or (info.aeon and info.aeon_rem + 0.04 >= H.get_ping() + H.real_attack_point(me)) then
			if own.falcon_rush_rem <= 0 and dist > H.ordinary_reach(me, own, enemy) + 55 then H.tick_orbwalk(me, enemy, own, now) end
			return true
		end
		H.tick_orbwalk(me, enemy, own, now)
		return true
	end

	local function feedback(me, enemy, info, own)
		local lock = locks(info)
		if lock <= 0 or info.debuff_immune then return end
		local it = NPC.GetItem(me, "item_disperser", true)
		if not it or not Entity.IsAbility(it) or (type(Item.IsItemEnabled) == "function" and not Item.IsItemEnabled(it)) then
			it = NPC.GetItem(me, "item_diffusal_blade", true)
		end
		if not it or not Entity.IsAbility(it) or (type(Item.IsItemEnabled) == "function" and not Item.IsItemEnabled(it)) then return end
		local mana = NPC.GetMana(enemy) or 0
		if mana <= 0 or NPC.GetAbility(enemy, "medusa_mana_shield") then return end
		return { lock = lock, mana = mana, burn = H.positive_special(it, "feedback_mana_burn", 40),
			rate = H.positive_special(it, "damage_per_burn", 1) }
	end

	local function hand_total(me, enemy, bonus, hits, t, per_hit, mult)
		if not bonus or bonus.lock < t + 0.06 then return hits * per_hit end
		local extra = math.min(bonus.mana, hits * bonus.burn) * bonus.rate
		return hits * H.basic_hit_floor(me, enemy, mult, 1, extra / hits)
	end

	local function candidate(plan, name, hits, t, dealt, required, r, save_at, stop_at)
		local at = math.min(r.earliest, save_at, stop_at)
		local source = at == INF and "none" or (at == save_at and "ally_save" or (at == stop_at and "ally_disable" or r.name or "target"))
		local gain = required and required > plan.hp and (required == INF and "blocked" or r.gain_note or "other") or "none"
		local c = { name = name, hits = hits, t = t, dmg = dealt, need = required, reply = at, src = source, gain = gain }
		plan[name] = c
		if not plan.best or (required and not plan.best.need) or ((not required) == (not plan.best.need) and t < plan.best.t) then
			plan.best = c
		end
	end

	local function explain_finish(plan, enemy, now, action, kind)
		local c = kind and plan[kind] or plan.best
		if not c then return end
		local enough = c.need and c.dmg and c.dmg >= c.need
		local key = table.concat({ action, c.name, c.hits, c.src, c.gain, tostring(enough), tostring(cfg.spend) }, "/")
		local old = state.finish_note
		if old and old.key == key and old.target == enemy and old.press == state.press_seq then return end
		state.finish_note = { key = key, target = enemy, press = state.press_seq }
		local function amount(v)
			return v and (v < INF and string.format("%.2f", v) or "inf") or "na"
		end
		local why = string.format("%s via=%s hits=%d eta=%.3f floor=%s hp_barrier=%s need=%s reply=%s src=%s gain=%s",
			action, c.name, c.hits, c.t, amount(c.dmg), amount(plan.hp), amount(c.need), amount(c.reply), c.src, c.gain)
		H.trace("budget", enemy, "PLAN", why, now)
	end

	function H.try_finish(me, enemy, info, own, exec, dist, now)
		local mode = H.spend_mode(enemy)
		if mode == 0 then
			state.finish_watch, state.finish_continue, state.spend_hint = nil, nil, nil
			return false
		end
		if info.no_damage and protect_budget(me, enemy, own, info, dist, now, mode) then
			show_protection(enemy, info, mode, now)
			return true
		end
		if state.spend_hint and (state.spend_hint.duration_key or (state.spend_hint.tp_key and not info.is_tp)) then state.spend_hint = nil end
		if info.is_channeling or info.borrowed or info.ethereal or info.no_damage
			or info.banish_rem > 0 or state.blink_intent or state.stance == "unknown"
			or (type(NPC.IsKillable) == "function" and not NPC.IsKillable(enemy)) then return false end
		local hp = Entity.GetHealth(enemy) or 0
		if hp <= 0 then return false end
		local shield = H.physical_barrier(enemy)
		if watch(me, enemy, own, info, dist, now, hp, shield) then return true end
		if now < (state.attack_swing_until or 0) or now < (state.pending_atk_until or 0) then return false end
		if state.finish_failed_target == enemy and now < (state.finish_failed_until or 0) then return false end
		if info.blade_mail and cfg.bm_safe and own.immune_confirmed <= 0 then return false end
		if not info.stun_unknown and info.stun_rem > 0.45 and not needs_bkb(me, enemy, own, info, dist, now)
			and try_multi(me, enemy, info, own, dist, now) then return true end
		local max_hits = mode == 2 and 3 or 2
		local can_hit = cfg.orbwalk and not own.disarmed and (dist <= H.ordinary_reach(me, own, enemy) + 55
			or (own.falcon_rush_rem > 0 and dist <= H.positive_special(state.ab.falcon, "rush_range", 525)))
		local gross = can_hit and (NPC.GetTrueDamage(me) or 0) * max_hits or 0
		local bonus = can_hit and feedback(me, enemy, info, own)
		local hand_cap = gross + (bonus and math.min(bonus.mana, max_hits * bonus.burn) * bonus.rate or 0)
		local can_echo = state.stance == "katana" and dist <= 1000 and not own.disarmed and not own.silenced
			and H.ab_off_cd(state.ab.echo, own.mana)
			and (dist > H.ordinary_reach(me,own,enemy) or NPC.IsRunning(enemy) or H.is_escaper_hero(enemy)
				or (info.immobile_rem > 0 and info.immobile_rem < 0.45))
		if not can_hit and not can_echo and not H.ab_off_cd(state.ab.toss, own.mana) then return false end
		local can_toss = toss_available(me, enemy, info, own, dist, now)
		if not can_echo and not can_toss and not can_hit then return false end
		local toss_dmg = can_toss and H.toss_damage(state.ab.toss) or 0
		local mult = H.physical_floor_mult(enemy)
		local pair = can_toss and can_hit and state.stance == "sai" and info.immobile_rem > 0.40
			and dist <= H.ordinary_reach(me, own, enemy)
		local budget = toss_dmg + (pair and gross / max_hits or 0)
		local echo_t, echo_dmg = INF, 0
		if can_echo then echo_t, echo_dmg = echo_opener(me, enemy, own, info, dist, hp + shield, mult, now) end
		if echo_t == INF and math.max(hand_cap, budget) * mult < hp + shield then return false end
		if save_defense(me, own, info, now) then return false end
		if cfg.raptor_mode == 1 and dist <= H.raptor_radius(me) and H.ab_enabled_in_ui("kez_raptor_dance")
			and H.ab_off_cd(state.ab.raptor, own.mana) then return false end
		if cfg.ravens_veil_mode == 1 and not own.silenced and not info.is_tp
			and (state.stance == "sai" and H.ab_ready(state.ab.veil,own.mana,now)
				or state.stance == "katana" and H.ab_ready(state.ab.switch,0,now) and not H.switch_pending(now))
			and H.veil_value(me,enemy,info,own,own.mana,now) then return false end

		local ping = H.get_ping()
		local first, reach, hits, hit_t = INF, 0, 0, INF
		local per_hit, interval = 0, 0
		if can_hit and (pair or hand_cap * mult >= hp + shield) then
			local committed
			first, committed, reach = H.hit_eta(me, enemy, own, dist, now, ping)
			if committed then return true end
			interval = NPC.GetAttackTime(me) or 0
			per_hit = H.basic_hit_floor(me, enemy, mult)
			if first < INF and per_hit > 0 then
				for count = 1, interval > 0 and max_hits or 1 do
					local t = first + (count - 1) * interval
					if hand_total(me, enemy, bonus, count, t, per_hit, mult) >= H.finish_hp(enemy, t) + shield then
						hits, hit_t = count, t
						break
					end
				end
			end
		end
		local locked, quick, last = false, false, 0
		if hit_t < INF then
			for i = hits, interval > 0 and max_hits or 1 do
				local t = first + (i - 1) * interval
				if info.immobile_rem >= t + 0.06 or (i == 1 and t <= 0.46)
					or (i == 2 and t <= (mode == 2 and 0.65 or 0.52) and not NPC.IsRunning(enemy)) then
					last, hit_t = i, t
				else
					break
				end
			end
			if last == 0 then hit_t = INF end
		end
		local toss_t, release, pair_t = INF, INF, INF
		if can_toss and (toss_dmg * mult >= hp + shield or (pair and toss_dmg * mult + per_hit >= hp + shield)) then
			local t, launched = H.toss_eta(me, enemy, dist, ping, info, now)
			if toss_dmg * mult >= H.finish_hp(enemy, t) + shield then
				toss_t, release = t, launched
			end
			if pair and first < INF and per_hit > 0 then
				local tail = math.max(t + 0.08, launched + 0.10, math.max(state.attack_ready_at or 0, state.attack_impact_ready_at or 0) - now)
					+ ping + H.real_attack_point(me)
				if tail + 0.06 <= info.immobile_rem and tail <= 1.15
					and toss_dmg * mult + per_hit >= H.finish_hp(enemy, tail) + shield then
					toss_t, release, pair_t = t, launched, tail
				end
			end
		end
		if echo_t == INF and hit_t == INF and toss_t == INF then return false end
		local horizon = math.max(echo_t < INF and echo_t or 0, hit_t < INF and hit_t or 0, toss_t < INF and toss_t or 0, pair_t < INF and pair_t or 0) + 0.04
		local projection = toss_t < INF and hit_t == INF and echo_t == INF and release or nil
		local r = response(enemy, info, horizon, own, dist, nil, nil, projection)
		r.check_pressure = mode == 1 and hit_t < INF and hit_t > 1.5 and cfg.raptor_mode == 0
		local outside, extra, stop = support_window(me, enemy, own, horizon, now, r)
		local attack_ok = false
		local plan = cfg.debug_trace and { hp = hp + shield } or nil
		if last > 0 then
			for i = hits, last do
				local t = first + (i - 1) * interval
				if t + 0.04 >= math.min(r.hit, outside, stop) then
					if plan then candidate(plan, "hit", i, t, nil, nil, r, outside, stop) end
					break
				end
				locked = info.immobile_rem >= t + 0.06
				if locked or i == 1 or mode == 2 or (i == 2 and t <= 0.42 and not NPC.IsRunning(enemy)) then
					local dealt = hand_total(me, enemy, bonus, i, t, per_hit, mult)
					local required = health_at(r, enemy, t, false, i > 1, first+math.floor(shield/math.max(1,per_hit))*interval) + shield
					if plan then candidate(plan, "hit", i, t, dealt, required, r, outside, stop) end
					if dealt >= required then
						attack_ok, hits, hit_t = true, i, t
						quick = (i == 1 and t <= 0.46) or (i == 2 and t <= (mode == 2 and 0.65 or 0.52) and not NPC.IsRunning(enemy))
						break
					end
				end
			end
		end
		local shot, rescue, prevent = r, outside, stop
		if toss_t < INF and r.recheck and not projection then
			shot = response(enemy, info, horizon, own, dist, nil, nil, release)
			local projected, _, interrupt = support_window(me, enemy, own, horizon, now, shot)
			rescue, prevent = projected, interrupt
		end
		local toss_ok = toss_t + 0.04 < math.min(shot.toss, rescue) and release + 0.035 < math.min(shot.stop, prevent)
		local shot_need, pair_need
		if toss_ok then shot_need = health_at(shot, enemy, toss_t, true) + shield end
		if toss_ok and toss_dmg * mult >= shot_need then
			pair_t = INF
		elseif toss_ok then
			toss_ok = pair_t + 0.04 < math.min(shot.hit, rescue, prevent)
			if toss_ok then
				pair_need = health_at(shot, enemy, pair_t, true, true, toss_dmg*mult > shield and toss_t or nil) + shield
				toss_ok = toss_dmg * mult + per_hit >= pair_need and H.safe_attack_route(me, enemy, now)
			end
		end
		if plan and toss_t < INF then
			if pair_t < INF then
				candidate(plan, "toss_hit", 1, pair_t, toss_dmg * mult + per_hit, pair_need, shot, rescue, prevent)
			else
				candidate(plan, "toss", 0, toss_t, toss_dmg * mult, shot_need, shot, rescue, prevent)
			end
		end
		if info.blade_mail and cfg.bm_safe then
			if own.immune_confirmed < hit_t + 0.06 then attack_ok = false end
			if own.immune_confirmed < (pair_t < INF and pair_t or toss_t) + 0.06 then toss_ok = false end
		end
		local instant = attack_ok and hits == 1 and hit_t <= 0.38 and dist <= reach and not NPC.IsRunning(enemy)
			and now >= (state.attack_ready_at or 0) and r.earliest > hit_t + 0.04
		if needs_bkb(me, enemy, own, info, dist, now, instant) then
			if plan then explain_finish(plan, enemy, now, "defense") end
			return false
		end
		if attack_ok then
			if locked and r.pressure and hit_t > 1.5 and state.stance == "katana" and not own.silenced
				and not own.silver_edge_ready and H.ab_enabled_in_ui("kez_raptor_dance")
				and H.ab_ready(state.ab.raptor,own.mana,now) and dist <= H.raptor_radius(me) then
				local val = H.calc_raptor_value(me,now,{target=enemy,primary=info})
				if val.tgt_hits > 0 and val.tgt_per and val.tgt_per > 0 then
					local due = math.min(hit_t-0.42,echo_t,toss_t)
					local need = health_at(r,enemy,due,true,true,val.tgt_first)+shield
					local n = math.ceil(need/val.tgt_per)
					if n >= 1 and n <= val.tgt_hits and val.tgt_first+(n-1)*val.tgt_interval < due
						and H.try_cast_raptor_dance(me,enemy,info,own,own.mana,now,false,false,val) then return true end
				end
			end
			if attack_ok and not locked then
				local mx, my = H.unit_xy(me)
				local p = H.predict_pos(enemy, hit_t, now)
				if not mx or not p or H.dist2d_xy(mx, my, p.x, p.y) > reach then attack_ok = false end
			end
			if attack_ok and extra and dist <= H.raptor_radius(me) and H.ab_ready(state.ab.raptor, own.mana, now)
				and H.ab_enabled_in_ui("kez_raptor_dance") and not H.ab_off_cd(state.ab.echo, own.mana)
				and not H.ab_off_cd(state.ab.falcon, own.mana) and not can_toss then
				local val = H.calc_raptor_value(me, now, { target = enemy, distinct = true })
				if (val.fighting_count or val.distinct_count or val.real_count) >= math.max(2, cfg.raptor_min_enemies or 2) and H.raptor_allowed(me, enemy, info, own, val, own.mana) then return false end
			end
			if attack_ok and H.safe_attack_route(me, enemy, now) then
				if now < (state.attack_ready_at or 0) then
					local next_hit = state.finish_continue
					local chain = next_hit and next_hit.target == enemy and next_hit.serial == state.orders.serial
						and next_hit.until_at >= now and quick and not NPC.IsRunning(enemy)
					local wait = state.attack_ready_at - now
					local soon = math.max(0.10, ping + 0.06)
					local certain = locked and (hits == 1 or mode == 2) and not info.stun_unknown and not info.root_unknown
						and info.immobile_rem > hit_t+0.12 and own.hp_pct > 58
					local faster = wait > soon and not certain and ((toss_ok and (pair_t < INF and pair_t or toss_t) + 0.04 < hit_t)
						or (echo_t + 0.04 < math.min(hit_t,r.hit,outside,stop))
						or (state.stance == "katana" and H.ab_enabled_in_ui("kez_echo_slash")
							and H.ab_ready(state.ab.echo,own.mana,now) and not own.rooted and not own.silenced and not own.disarmed))
					if (locked or chain) and not faster and state.attack_target == enemy and wait < (NPC.GetAttackTime(me) or 0) then
						hint(enemy, now, "kez_finish_hits", hits, hit_t)
						if plan then explain_finish(plan, enemy, now, "wait", "hit") end
						return true
					end
				elseif H.issue_attack(me, enemy, now, "finish_hit_" .. hits) then
					remember(enemy, now, first, hp, shield, nil, nil, me)
					hint(enemy, now, "kez_finish_hits", hits, hit_t)
					if plan then explain_finish(plan, enemy, now, "commit", "hit") end
					return true
				end
			end
		end
		local echo_need
		if echo_t + 0.04 < math.min(r.hit, outside, stop) and echo_t < toss_t then
			echo_need = health_at(r, enemy, echo_t, true) + shield
		end
		if plan and echo_t < INF then candidate(plan, "echo", 0, echo_t, echo_dmg, echo_need, r, outside, stop) end
		if echo_need and echo_dmg >= echo_need
			and (not info.blade_mail or not cfg.bm_safe or own.immune_confirmed > echo_t + 0.06)
			and not (exec.lethal and dist <= H.katana_e_range(me) and cfg.katana_execute and H.ab_enabled_in_ui("kez_kazurai_katana") and H.ab_off_cd(state.ab.katana, own.mana))
			and H.issue_cast_no_target(me, state.ab.echo, now, false, "finish_echo") then
			hint(enemy, now, "kez_finish_echo", echo_t)
			if plan then explain_finish(plan, enemy, now, "commit", "echo") end
			return true
		end
		if toss_ok and not (exec.lethal and cfg.katana_execute and dist <= H.katana_e_range(me)
			and H.ab_enabled_in_ui("kez_kazurai_katana") and H.ab_off_cd(state.ab.katana, own.mana))
			and not (state.stance == "katana" and not state.first_move_done and cfg.first_stance == 1) then
			if H.try_cast_talon_toss(me, enemy, info, own, own.mana, now, true) then
				if state.finish_watch and state.finish_watch.toss == state.ab.toss and state.orders.last_target == enemy then
					state.finish_watch.observed = false
					if pair_t < INF then
						state.finish_watch.pair = true
						hint(enemy, now, "kez_finish_pair", pair_t)
					else hint(enemy, now, "kez_finish_toss", toss_t) end
				end
				if plan then explain_finish(plan, enemy, now, "commit", pair_t < INF and "toss_hit" or "toss") end
				return true
			end
		end
		if plan then explain_finish(plan, enemy, now, "resume") end
		if cfg.debug_trace then H.trace("finish", enemy, "SKIP", outside <= horizon and "ally_save" or (r.name or "no_window"), now) end
		return false
	end
end

function H.try_silver_break(me, enemy, own, info, now, dist, custom)
	if not own.silver_edge_ready or not cfg.silver_edge_break or own.disarmed or info.borrowed
		or info.ethereal or info.invuln or info.out_of_game or info.untargetable then return false end
	if not dist then
		local x,y = H.unit_xy(me)
		local tx,ty = H.unit_xy(enemy)
		if not x or not tx then return false end
		dist = H.dist2d_xy(x, y, tx, ty)
	end
	local reach = (NPC.GetAttackRange(me) or 150) + (NPC.GetAttackRangeBonus(me) or 0)
	if dist > reach + 180 then return false end
	local eta, marked
	if info.is_channeling then
		if info.channel_rem <= 0.12 then return false end
		eta = H.hit_eta(me, enemy, own, dist, now, H.get_ping())
		if eta + 0.04 >= info.channel_rem or not H.safe_attack_route(me, enemy, now) then return false end
		marked = (info.own_mark_rem or 0) > eta + 0.035
		if not marked and (info.no_damage or H.basic_hit_floor(me, enemy, H.physical_floor_mult(enemy))
			< H.finish_hp(enemy, eta) + H.physical_barrier(enemy)) then return false end
	end
	if now < (state.attack_swing_until or 0) or now < (state.pending_atk_until or 0) or now < (state.attack_ready_at or 0) then
		return not info.is_channeling or state.attack_target == enemy
	end
	if not H.issue_attack(me, enemy, now, custom and "custom_se_break" or "se_break") then return false end
	if info.is_tp and eta then H.track_tp(me, enemy, now, eta, "attack", marked) end
	return true
end

function H.falcon_opener(me, enemy, own, info, dist, mana, now)
	if state.first_move_done or own.has_scepter or own.disarmed or own.rooted or own.silenced or own.coiled
		or (cfg.rupture_safe and own.ruptured) or not cfg.orbwalk or own.falcon_rush_rem > 0.4 or info.blade_mail
		or info.no_damage or info.ethereal or info.invuln or info.untargetable or info.is_channeling then return false end
	local rush, echo = state.ab.falcon, state.ab.echo
	if not H.ab_enabled_in_ui("kez_falcon_rush") or not H.ab_off_cd(rush,mana) then return false end
	local reach = H.positive_special(rush,"rush_range",525)
	if dist > reach-12 then return false end
	local gap = state.stance == "sai" and dist > H.ordinary_reach(me,own,enemy)+55
		and (not H.ab_enabled_in_ui("kez_grappling_claw") or not H.ab_off_cd(state.ab.claw,mana))
	if not (gap or NPC.IsAttacking(enemy) or info.immobile_rem >= 0.85 or NPC.IsRunning(enemy)) then return false end
	local interval = NPC.GetAttackTime(me) or 0
	if interval <= 0 or own.hp_pct <= (cfg.raptor_heal_hp or 45) then return false end
	local mx,my = H.unit_xy(me)
	local ex,ey = H.unit_xy(enemy)
	if not mx or not ex or H.is_segment_in_danger_zone(me,mx,my,ex,ey,now,24,"rush") then return false end
	local lag = H.get_ping()
	local swap = state.stance == "sai" and 0 or lag+0.045
	local start = swap+lag+H.face_time(me,enemy)+0.05
	local vx,vy = H.predicted_velocity(enemy,now,1)
	local future = H.dist2d_xy(mx,my,ex+vx*start,ey+vy*start)
	if future > reach-8 then return false end
	local chase = NPC.IsRunning(enemy) and future > dist+15
	if gap and future <= reach and (Entity.GetHealth(enemy) or 0) > (NPC.GetTrueDamage(me) or 0)*3 then return true end
	if not chase and info.immobile_rem < 0.85 and not NPC.IsAttacking(enemy) then return false end
	local rush_lv = math.min(4,math.max(1,Ability.GetLevel(rush) or 1))
	local travel = math.max(0,future-150)/H.positive_special(rush,"rush_speed",850)
	local first = start+travel+H.real_attack_point(me)
	local duration = H.positive_special(rush,"duration",3+0.75*rush_lv)
	local horizon = math.min(duration, chase and 2.15 or math.max(2.4,math.min(info.immobile_rem,3)))
	local n = 1+math.floor((horizon-first)/interval)
	if n < 3 or (rush_lv == 1 and not chase and n < 5) then return false end
	local mult = H.physical_floor_mult(enemy)
	local hit = H.basic_hit_floor(me,enemy,mult)
	if hit <= 0 then return false end
	local hp = H.finish_hp(enemy,first) + H.physical_barrier(enemy)
	if hp <= 3*hit then return false end
	if H.ab_enabled_in_ui("kez_echo_slash") and H.ab_off_cd(echo,mana) then
		local slash = H.echo_hit_floor(me,enemy,echo,mult)
		local strikes, spacing = H.echo_strikes(echo)
		local waves = math.min(strikes,1+math.floor(math.max(0,horizon-0.25)/math.max(0.1,spacing)))
		if hp <= slash*waves+hit then return false end
		local bonus = H.basic_hit_floor(me,enemy,mult,H.positive_special(rush,"base_echo_damage",25+5*rush_lv)*0.01,0)
		local gained = bonus*math.max(0,n-1)+hit*(chase and 1 or 0.45)
		if gained < slash*(chase and 1 or waves) then return false end
	end
	if H.can_answer_soon(enemy,info,own,dist,first+0.32)
		or H.count_capable_threats(me,650) > 1 then return false end
	return true
end

function H.tick_combo(me, now)
	if now < (state.manual_pause_until or 0) then
		return
	end
	if now < (state.dodge_move_until or 0) or (cfg.auto_dodge and cfg.dodge_special and state.tick_cache.special_wait_at == now) then
		return
	end
	local ab = H.refresh_abilities(me, now)
	H.detect_stance(me, now)
	local self_info = H.inspect_self(me, now)
	if self_info.stunned or self_info.hexed then
		return
	end
	if self_info.raptor_active then
		return
	end
	if H.is_any_kez_cast_phase(me) or now < (state.cast_lock_until or 0) then
		return
	end
	local ext_busy, ext_tag = H.foreign_busy(me, now)
	if ext_busy then
		return
	end
	if self_info.invis and cfg.invis_guard and not state.invis_guard_repress and now < (state.invis_guard_until or 0) then
		return
	end
	if self_info.parrying then
		return
	end
	if now < (state.orders.next_order_at or 0) and not H.confirmed_step(me, now) then
		return
	end
	local enemy = H.acquire_target(me, now)
	if not enemy then
		return
	end
	if H.no_vision(enemy) then
		return
	end
	local enemy_info = H.inspect_enemy(me, enemy, now)
	local mx, my = H.unit_xy(me)
	local ex, ey, ez = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	local mana = self_info.mana
	local atk_r = (NPC.GetAttackRange(me) or 150) + (NPC.GetAttackRangeBonus(me) or 0)
	local kat_e_rng = H.katana_e_range(me)

	if now < (state.claw_flight_until or 0) then
		return
	end
	if H.try_silver_break(me, enemy, self_info, enemy_info, now, dist) then return end

	if enemy_info.banish_rem > 0 and not enemy_info.moving_banish and cfg.eul_timing then
		local ping = H.get_ping()
		if H.banish_cast_ready(me, "kez_raptor_dance", enemy_info.banish_rem, dist, ping) and H.try_cast_raptor_dance(me, enemy, enemy_info, self_info, mana, now, false, true) then return end
		if H.banish_cast_ready(me, "kez_ravens_veil", enemy_info.banish_rem, dist, ping) and H.try_cast_ravens_veil(me, enemy, enemy_info, self_info, mana, now, false) then return end
		if H.banish_cast_ready(me, "kez_talon_toss", enemy_info.banish_rem, dist, ping) and H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, false) then return end
		if H.banish_cast_ready(me, "kez_echo_slash", enemy_info.banish_rem, dist, ping) and H.try_cast_echo_slash(me, enemy, enemy_info, self_info, mana, now, false) then return end
		if dist > 220 and not self_info.rooted and not self_info.coiled and (not cfg.rupture_safe or not self_info.ruptured) and not H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 24) then
			H.issue_move(me, Vector(ex, ey, ez or 0), now, "banish_pos")
		end
		return
	end

	if enemy_info.invuln or enemy_info.out_of_game or enemy_info.untargetable then
		return
	end

	local exec_info = H.calc_katana_execute(me, enemy, enemy_info)
	if state.tp_contact and H.tp_pending(me, enemy, enemy_info, now) then return end
	if H.try_priority_r(me, enemy, enemy_info, self_info, dist, mana, now, "urgent") then return end
	if H.try_finish(me, enemy, enemy_info, self_info, exec_info, dist, now) then return end
	if cfg.katana_execute and exec_info.lethal and dist <= kat_e_rng then
		if H.try_cast_katana_e(me, enemy, enemy_info, self_info, exec_info, mana, now, "execute") then return end
	end
	if H.try_priority_r(me, enemy, enemy_info, self_info, dist, mana, now, "heal") then return end

	if enemy_info.is_channeling and enemy_info.channel_rem > 0.12 then
		if H.try_interrupt_channel(me, enemy, enemy_info, self_info, exec_info, dist, mana, now) then return end
	end
	if enemy_info.is_tp and H.tp_window(me, enemy, enemy_info, self_info, dist, now) then return end

	if now < (state.attack_swing_until or 0) or now < (state.pending_atk_until or 0) then
		return
	end

	if state.blink_intent and H.finish_blink_e(me, enemy, enemy_info, self_info, exec_info, dist, mana, now) then return end
	if enemy_info.borrowed then
		if H.try_cast_raptor_dance(me, enemy, enemy_info, self_info, mana, now, false) then return end
		return
	end
	if enemy_info.linken and H.try_break_linken(me, enemy, enemy_info, mana, now) then
		return
	end

	if enemy_info.ethereal and (enemy_info.ethereal_rem <= 0 or enemy_info.ethereal_rem > 0.4) then
		if H.ghost_item(me, enemy, enemy_info, self_info, dist, mana, now) then return end
	end
	if H.try_combat_items(me, enemy, enemy_info, self_info, mana, now, "pre_engage") then return end
	if H.try_combat_items(me, enemy, enemy_info, self_info, mana, now, "lockdown") then return end

	if enemy_info.has_mark and not enemy_info.ethereal and not enemy_info.invuln then
		local remaining = enemy_info.mark_rem or 0
		local atk_t = self_info.disarmed and math.huge or H.mark_hit_time(me, enemy, now, self_info, dist)
		local toss_t = H.toss_eta(me, enemy, dist, H.get_ping(), enemy_info, now)
		if now >= (state.attack_ready_at or 0) and remaining > atk_t
			and (dist <= atk_r + 35 or toss_t >= remaining or atk_t <= toss_t)
		then
			if H.issue_attack(me, enemy, now, "mark_proc") then return end
		end
		if ab.toss and dist <= H.eff_cast_range(me, ab.toss) and remaining > toss_t then
			local mark_urg = not (self_info.has_scepter and cfg.aghs_cycle and not self_info.aghs_win)
			if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, mark_urg) then return end
		end
	end

	if self_info.has_scepter and cfg.aghs_cycle and H.waiting_for_window(now) then
		return
	end
	if cfg.falcon_katana_swap and self_info.falcon_rush_rem > 0.6 and state.stance == "sai" and dist <= 460
		and (state.first_move_done or cfg.first_stance ~= 2) then
		local sai_ready = (H.ab_enabled_in_ui("kez_talon_toss") and H.ab_off_cd(ab.toss, mana))
			or H.veil_value(me,enemy,enemy_info,self_info,mana,now)
		local kat_ready = (H.ab_enabled_in_ui("kez_echo_slash") and H.ab_off_cd(ab.echo, mana))
			or (H.ab_enabled_in_ui("kez_kazurai_katana") and H.ab_off_cd(ab.katana, mana))
			or (H.ab_enabled_in_ui("kez_raptor_dance") and H.ab_off_cd(ab.raptor, mana)
				and H.raptor_allowed(me,enemy,enemy_info,self_info,H.calc_raptor_value(me,now,{target=enemy}),mana))
		if not (self_info.aghs_win and sai_ready) and (kat_ready or (dist <= 260 and not sai_ready)) then
			if H.want_stance(me, "katana", now) == "swapped" then
				return
			end
		end
	end

	local fs = (not state.first_move_done) and (cfg.first_stance or 0) or 0
	if self_info.has_scepter and cfg.aghs_cycle then
		if fs == 1 then
			if H.try_cast_echo_slash(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_falcon_rush(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_ravens_veil(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_raptor_dance(me, enemy, enemy_info, self_info, mana, now, false) then return end
		elseif fs == 2 then
			if H.try_cast_falcon_rush(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_ravens_veil(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_echo_slash(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_raptor_dance(me, enemy, enemy_info, self_info, mana, now, false) then return end
		else
			if self_info.aghs_win and state.stance == "katana" then
				local rem = self_info.aghs_win_rem or 0
				if H.ab_off_cd(ab.echo,mana) and H.pair_window(ab.echo,true,rem)
					and H.try_cast_echo_slash(me,enemy,enemy_info,self_info,mana,now,false) then return end
				if H.ab_off_cd(ab.claw,mana) and H.pair_window(ab.claw,true,rem)
					and H.try_cast_grappling_claw(me,enemy,enemy_info,self_info,mana,now,false) then return end
			end
			if not self_info.aghs_win and state.stance ~= "unknown" then
				if dist <= 1350 and H.try_cast_ravens_veil(me, enemy, enemy_info, self_info, mana, now, false) then return end
			end
			if H.try_cast_falcon_rush(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if dist > atk_r + 50 then
				if state.stance == "sai" then
					if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, false) then return end
					if H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, false) then return end
				else
					if H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, false) then return end
					if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, false) then return end
				end
			end
			if H.try_cast_ravens_veil(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_echo_slash(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.silence_before_escape(me, enemy, enemy_info, dist) then
				if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, false) then return end
			end
			if H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_raptor_dance(me, enemy, enemy_info, self_info, mana, now, false) then return end
		end
	else
		if fs == 2 then
			if H.try_cast_falcon_rush(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, true) then return end
			if H.try_cast_ravens_veil(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_echo_slash(me, enemy, enemy_info, self_info, mana, now, true) then return end
			if H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_raptor_dance(me, enemy, enemy_info, self_info, mana, now, false) then return end
		elseif fs == 1 then
			if H.try_cast_echo_slash(me, enemy, enemy_info, self_info, mana, now, true) then return end
			if H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_falcon_rush(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_raptor_dance(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, true) then return end
			if H.try_cast_ravens_veil(me, enemy, enemy_info, self_info, mana, now, false) then return end
		else
			if H.silence_before_escape(me, enemy, enemy_info, dist) then
				if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, true) then return end
				if H.try_cast_falcon_rush(me, enemy, enemy_info, self_info, mana, now, false) then return end
			end
			if H.falcon_opener(me,enemy,self_info,enemy_info,dist,mana,now)
				and H.try_cast_falcon_rush(me,enemy,enemy_info,self_info,mana,now,false) then return end
			if dist > atk_r + 55 then
				if H.ab_off_cd(ab.echo,mana) and dist <= H.positive_special(ab.echo,"katana_distance",800)-30 then
					if H.try_cast_echo_slash(me, enemy, enemy_info, self_info, mana, now, true) then return end
				end
				if H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, true) then return end
				if H.try_cast_falcon_rush(me, enemy, enemy_info, self_info, mana, now, false) then return end
				if H.try_cast_talon_toss(me, enemy, enemy_info, self_info, mana, now, true) then return end
			end
			if H.try_cast_echo_slash(me, enemy, enemy_info, self_info, mana, now, true) then return end
			if H.try_cast_grappling_claw(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_falcon_rush(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if H.try_cast_raptor_dance(me, enemy, enemy_info, self_info, mana, now, false) then return end
			if dist <= atk_r + 55 and H.ab_off_cd(ab.toss,mana) and not enemy_info.no_damage and not enemy_info.ethereal
				and (state.orders.observed_silence[enemy] or 0) <= now
				and H.toss_damage(ab.toss)*H.physical_floor_mult(enemy) >= H.finish_hp(enemy,(H.toss_eta(me,enemy,dist,H.get_ping(),enemy_info,now)))+H.physical_barrier(enemy)
				and H.try_cast_talon_toss(me,enemy,enemy_info,self_info,mana,now,true) then return end
			if H.try_cast_ravens_veil(me, enemy, enemy_info, self_info, mana, now, false) then return end
		end
	end

	if cfg.katana_execute and exec_info.stacks > 0 and dist <= kat_e_rng then
		local reason = H.bleed_reason(me, enemy, enemy_info, self_info, exec_info)
		if reason and H.try_cast_katana_e(me, enemy, enemy_info, self_info, exec_info, mana, now, reason) then return end
	end

	if H.try_combat_items(me, enemy, enemy_info, self_info, mana, now, "burst_sustain") then return end
	if H.try_neutral_items(me, enemy, enemy_info, self_info, mana, now) then return end
	if H.try_team_items(me, self_info, mana, now) then return end

	if H.tick_orbwalk(me, enemy, self_info, now) then
	else
	end
end

function H.default_builder_slots()
	local slots = {}
	for i = 1, 4 do
		local p = K.BUILDER_PRESETS[i]
		local acts = {}
		if p and p.actions then
			for j = 1, #p.actions do
				acts[#acts + 1] = p.actions[j]
			end
		end
		slots[i] = {
			auto_swap = not p or p.auto_swap ~= false,
			smart_items = not p or p.smart_items ~= false,
			strict = p and p.strict == true or false,
			actions = acts,
		}
	end
	return slots
end

function H.ensure_builder_slots()
	if not state.builder_slots then
		H.load_builder_slots()
	end
	return state.builder_slots
end

function H.encode_kez_code(slots)
	local list = slots or H.ensure_builder_slots()
	local parts = {}
	for i = 1, 4 do
		local sl = list[i] or { auto_swap = true, smart_items = true, strict = false, actions = {} }
		local flags = (sl.auto_swap and 1 or 0) + (sl.smart_items and 2 or 0) + (sl.strict and 4 or 0)
		local toks = {}
		local acts = sl.actions or {}
		for j = 1, #acts do
			local tk = K.ACTION_TOKENS[acts[j]]
			if tk then toks[#toks + 1] = tk end
		end
		parts[#parts + 1] = tostring(flags) .. ":" .. table.concat(toks)
	end
	return "KEZ1:" .. table.concat(parts, ";")
end

function H.decode_kez_code(code)
	if type(code) ~= "string" then return nil end
	local body = code:gsub("^%s+", ""):gsub("%s+$", "")
	if body:sub(1, 5) ~= "KEZ1:" then return nil end
	local rest = body:sub(6)
	if rest:sub(-1) == ";" then
		rest = rest:sub(1, -2)
	end
	if rest == "" then return nil end
	local slots = {}
	local idx = 0
	for seg in (rest .. ";"):gmatch("([^;]*);") do
		idx = idx + 1
		if idx > 4 then return nil end
		local fl_s, tk_s = seg:match("^(%d+):([A-Za-z]*)$")
		if not fl_s then return nil end
		local fl = tonumber(fl_s)
		if not fl or fl < 0 or fl > 7 then return nil end
		if #tk_s > 14 then return nil end
		local acts = {}
		for k = 1, #tk_s do
			local ch = tk_s:sub(k, k)
			local aid = K.TOKEN_ACTIONS[ch]
			if not aid then return nil end
			acts[#acts + 1] = aid
		end
		slots[idx] = {
			auto_swap = (fl % 2) >= 1,
			smart_items = (math.floor(fl / 2) % 2) >= 1,
			strict = (math.floor(fl / 4) % 2) >= 1,
			actions = acts,
		}
	end
	if idx < 1 or idx > 4 then return nil end
	return slots, idx
end

function H.save_builder_slots()
	if not state.builder_slots or not H.cfg_storage_ready() then return end
	local unread = state.builder_unread
	if unread then
		local key, i = "builder_v1_backup", 1
		local previous = H.upd_kv_get(key)
		while previous ~= nil and previous ~= unread do
			i = i + 1
			key = "builder_v1_backup_" .. i
			previous = H.upd_kv_get(key)
		end
		if previous == nil then H.upd_kv_set(key, unread) end
		state.builder_unread = nil
	end
	H.upd_kv_set("builder_v1", H.encode_kez_code(state.builder_slots))
	R.builder_hits_dirty = true
end

function H.load_builder_slots()
	local raw = H.upd_kv_get("builder_v1", "")
	local slots = H.default_builder_slots()
	state.builder_unread = nil
	if type(raw) == "string" and raw ~= "" then
		local decoded, cnt = H.decode_kez_code(raw)
		if decoded then
			for i = 1, cnt do slots[i] = decoded[i] end
		else
			state.builder_unread = raw
			local body = raw:match("^%s*KEZ1:(.-)%s*$")
			if body then
				local idx = 0
				for seg in (body:gsub(";$", "") .. ";"):gmatch("([^;]*);") do
					idx = idx + 1
					if idx > 4 then break end
					local part = H.decode_kez_code("KEZ1:" .. seg)
					if part then slots[idx] = part[1] else slots[idx].actions = {} end
				end
			end
		end
	end
	if state.builder_slots and H.encode_kez_code(state.builder_slots) ~= H.encode_kez_code(slots) then
		R.builder_hits_dirty = true
	end
	state.builder_slots = slots
	state.builder_slots_loaded = true
end

function H.apply_builder_preset(slot_idx, preset_idx)
	local slots = H.ensure_builder_slots()
	local p = K.BUILDER_PRESETS[preset_idx]
	if not p or slot_idx < 1 or slot_idx > 4 then return false end
	local acts = {}
	for i = 1, #p.actions do
		acts[#acts + 1] = p.actions[i]
	end
	slots[slot_idx] = {
		auto_swap = p.auto_swap ~= false,
		smart_items = p.smart_items ~= false,
		strict = p.strict == true,
		actions = acts,
	}
	H.save_builder_slots()
	return true
end

function H.custom_spell_eligible(me, aid, ab, enemy, enemy_info, self_info, dist, mana, reflect, ex, ey, now, shard_cancel)
	if self_info.silenced then return false end
	if H.contact_risk(me, enemy, self_info, now, aid, dist, enemy_info) then return false end
	if aid == "kez_echo_slash" then
		if not ab.echo or not H.ab_off_cd(ab.echo, mana) or not H.echo_can_connect(me, enemy, enemy_info, now) then return false end
		local chk = H.echo_slash_check(me, enemy, enemy_info, self_info, now)
		return chk.in_range and chk.safe
	elseif aid == "kez_grappling_claw" then
		local mx_c, my_c = H.unit_xy(me)
		return not enemy_info.ethereal and ab.claw ~= nil and H.ab_off_cd(ab.claw, mana) and dist <= H.eff_cast_range(me, ab.claw)
			and not self_info.rooted and not self_info.coiled and (not cfg.rupture_safe or not self_info.ruptured)
			and not enemy_info.linken and not reflect and (not mx_c or not H.is_segment_in_danger_zone(me, mx_c, my_c, ex, ey, now, 24, "claw"))
	elseif aid == "kez_kazurai_katana" then
		return ab.katana ~= nil and H.ab_off_cd(ab.katana, mana) and dist <= H.katana_e_range(me)
			and not self_info.disarmed and not enemy_info.linken and not reflect and (not enemy_info.no_damage or shard_cancel == true) and not enemy_info.ethereal
			and not (self_info.hp_pct <= 55 and H.katana_reflect(self_info, enemy_info))
	elseif aid == "kez_raptor_dance" then
		if not ab.raptor or not H.ab_off_cd(ab.raptor, mana) then return false end
		local val = H.calc_raptor_value(me, now, { target = enemy })
		return (val.tgt_dmg > 0 or (enemy_info.borrowed and val.distinct_count and val.distinct_count >= 2)) and not H.raptor_reflect_unsafe(val,self_info,true)
	elseif aid == "kez_falcon_rush" then
		return ab.falcon ~= nil and H.ab_off_cd(ab.falcon, mana) and dist <= 620
			and not (cfg.rupture_safe and (self_info.ruptured or self_info.coiled))
	elseif aid == "kez_talon_toss" then
		return ab.toss ~= nil and H.ab_off_cd(ab.toss, mana) and dist <= H.eff_cast_range(me, ab.toss)
			and not enemy_info.debuff_immune and not enemy_info.linken and not reflect
	elseif aid == "kez_shodo_sai" then
		return ab.parry ~= nil and H.ab_off_cd(ab.parry, mana)
	elseif aid == "kez_ravens_veil" then
		return ab.veil ~= nil and H.ab_off_cd(ab.veil, mana) and dist <= 1450
	end
	return false
end

local SELF_STEP = {
	item_black_king_bar = true, item_satanic = true, item_manta = true,
	item_phase_boots = true, item_silver_edge = true,
	kez_raptor_dance = true, kez_ravens_veil = true, kez_shodo_sai = true,
	kez_falcon_rush = true, kez_switch_weapons = true,
}

local BORROWED_ALLOW_SELF = {
	item_black_king_bar = true, item_manta = true,
	item_phase_boots = true, item_silver_edge = true,
	kez_switch_weapons = true, kez_ravens_veil = true, kez_shodo_sai = true,
}

function H.record_step(aid, ab, charges, now)
	if SELF_STEP[aid] then
		state.press_steps = state.press_steps or {}
		state.press_steps[state.custom_step_idx] = { name = aid, ab = ab, at = now, stance = state.custom_expected_stance }
	end
	state.custom_step_sent = true
	state.custom_step_at = now
	state.custom_step_aid = aid
	state.custom_step_ab = ab
	state.custom_step_charges = charges
	state.custom_wait = nil
end

function H.consume_interrupt(aid, enemy, now, before)
	local orders = state.orders
	if orders.serial ~= before and orders.last_action == aid and orders.last_target == enemy then
		H.record_step(aid, orders.last_ab, nil, now)
	end
end

local STANCE_PAIR = {
	kez_echo_slash = "kez_falcon_rush", kez_falcon_rush = "kez_echo_slash",
	kez_grappling_claw = "kez_talon_toss", kez_talon_toss = "kez_grappling_claw",
	kez_raptor_dance = "kez_ravens_veil", kez_ravens_veil = "kez_raptor_dance",
}

local STEP_AB = {
	kez_echo_slash = "echo", kez_falcon_rush = "falcon",
	kez_grappling_claw = "claw", kez_talon_toss = "toss",
	kez_raptor_dance = "raptor", kez_ravens_veil = "veil",
	kez_kazurai_katana = "katana", kez_shodo_sai = "parry",
}

function H.wait_step(idx, key)
	state.custom_wait = { slot = state.locked_slot, step = idx, key = key }
	return true
end

function H.capture_defense_step(me, now, before)
	local orders = state.orders
	if not state.locked_slot or orders.serial == before then return end
	local name = orders.last_action
	local targeted = name == "kez_kazurai_katana"
	if not targeted and (not SELF_STEP[name] or name == "kez_switch_weapons") then return end
	local enemy = H.acquire_target(me, now)
	if targeted and (not enemy or orders.last_target ~= enemy) then return end
	local idx = state.custom_step_idx or 1
	local plan = state.custom_plan or state.locked_plan
	if not plan then return end
	for i = idx + (state.custom_step_sent and 1 or 0), #plan.actions do
		if plan.actions[i] == name and not (state.press_steps and state.press_steps[i] and state.press_steps[i].done) then
			if i == idx then
				H.record_step(name, orders.last_ab, nil, now)
			else
				state.press_steps = state.press_steps or {}
				state.press_steps[i] = { name = name, ab = orders.last_ab, at = now, target = targeted and enemy or nil }
			end
			return
		end
	end
end

function H.resume_steps(sl, idx, enemy)
	local steps = state.press_steps
	if not steps or state.custom_step_sent then return idx end
	while steps[idx] do
		local prior = steps[idx]
		if prior.name ~= sl.actions[idx] or (prior.target and prior.target ~= enemy) then break end
		if not prior.done then
			state.custom_expected_stance = prior.stance
			H.record_step(prior.name, prior.ab, nil, prior.at)
			break
		end
		idx = idx + 1
	end
	state.custom_step_idx = idx
	return idx
end

function H.pair_window(a, win, rem)
	return win and rem >= (Ability.GetCastPoint(a, true) or 0) + H.get_ping() + 0.08
end

function H.update_pair_hint(me, now)
	local sl = state.builder_slots and state.builder_slots[state.builder_slot]
	local acts = sl and sl.actions
	local old = R.pair_hint
	if not acts or #acts < 2 or state.active_mode == "COMBO" then R.pair_hint = nil; return end
	local at
	for i = 1, #acts - 1 do
		if STANCE_PAIR[acts[i]] == acts[i + 1] then at = i; break end
	end
	if not at then R.pair_hint = nil; return end
	local first, second = acts[at], acts[at + 1]
	local win, rem = H.has_aghs_window(me, now)
	if old and old.me == me and old.slot == sl and old.pos == at and old.first == first and old.second == second
		and old.strict == sl.strict and old.swap == sl.auto_swap and old.cycle == cfg.aghs_cycle and old.stance == state.stance
		and old.win == win and now >= old.at and now < old.at + 0.15 then return end
	local token = (first == "kez_echo_slash" or first == "kez_falcon_rush") and "Q+Q"
		or ((first == "kez_grappling_claw" or first == "kez_talon_toss") and "W+W" or "R+R")
	local a, b = state.ab[STEP_AB[first]], state.ab[STEP_AB[second]]
	local key, x, y, z
	local warn = true
	if not a or not b or not Entity.IsAbility(a) or not Entity.IsAbility(b)
		or (Ability.GetLevel(a) or 0) <= 0 or (Ability.GetLevel(b) or 0) <= 0 then
		key = "kez_bld_pair_learn"
	elseif not NPC.HasScepter(me) then
		key = "kez_bld_pair_cd"
	elseif not H.ab_off_cd(a) then
		key = "kez_bld_first_cd"
	elseif not H.ab_off_cd(b) then
		key = "kez_bld_block_second"
	else
		local total = (Ability.GetManaCost(a) or 0) + (Ability.GetManaCost(b) or 0)
		local mana = math.floor(NPC.GetMana(me) or 0)
		if mana < total then
			key, x, y, z = "kez_bld_pair_cost", mana, total, total - mana
		elseif not sl.auto_swap or not cfg.aghs_cycle or not state.stance_observed then
			key = "kez_bld_pair_manual"
		elseif state.stance ~= K.SPELL_STANCE[first] then
			key, x, warn = "kez_bld_pair_start", total, false
		elseif H.pair_window(a, win, rem) then
			key, x, warn = "kez_bld_pair_ready", total, false
		elseif sl.strict then
			key = "kez_bld_pair_strict"
		else
			key, x = "kez_bld_pair_flex", at + 1
		end
	end
	R.pair_hint = { slot = sl, me = me, at = now, pos = at, first = first, second = second, strict = sl.strict, swap = sl.auto_swap,
		cycle = cfg.aghs_cycle, stance = state.stance, win = win, warn = warn, token = token, key = key, x = x, y = y, z = z }
end

function H.prepare_pair(me, sl, idx, enemy, enemy_info, self_info, dist, mana, reflect, ex, ey, now)
	if not sl.auto_swap or not cfg.aghs_cycle then return false end
	local first, second = sl.actions[idx], sl.actions[idx + 1]
	if not second or STANCE_PAIR[first] ~= second then return false end
	if not self_info.has_scepter then return sl.strict and H.wait_step(idx, "kez_bld_block_scepter") end
	local a, b = state.ab[STEP_AB[first]], state.ab[STEP_AB[second]]
	if not H.ab_off_cd(a) then return false end
	if not H.ab_off_cd(b) then return sl.strict and H.wait_step(idx, "kez_bld_block_second") end
	local left = mana - (Ability.GetManaCost(a) or 0)
	if left < (Ability.GetManaCost(b) or 0) then return sl.strict and H.wait_step(idx, "kez_bld_block_mana") end
	if state.stance ~= K.SPELL_STANCE[first] then return false end
	if H.pair_window(a, self_info.aghs_win, self_info.aghs_win_rem) then return false end
	if not sl.strict and (enemy_info.is_channeling or (first == "kez_raptor_dance" and self_info.hp_pct <= (cfg.raptor_heal_hp or 45))) then
		return false
	end
	if H.waiting_for_window(now) or H.switch_pending(now) then return H.wait_step(idx, "kez_bld_block_pair") end
	if state.custom_pair_wait and state.custom_pair_wait.idx == idx then
		return sl.strict and H.wait_step(idx, "kez_bld_block_pair")
	end
	if not H.custom_spell_eligible(me, first, state.ab, enemy, enemy_info, self_info, dist, mana, reflect, ex, ey, now) then
		return false
	end
	if not sl.strict and not H.custom_spell_eligible(me, second, state.ab, enemy, enemy_info, self_info, dist, left, reflect, ex, ey, now) then
		return false
	end
	local swap = H.want_stance(me, K.SPELL_STANCE[second], now)
	if swap == "wait" then return H.wait_step(idx, "kez_bld_block_swap") end
	if swap ~= "swapped" then return sl.strict and H.wait_step(idx, "kez_bld_block_pair") end
	state.custom_pair_wait = {
		idx = idx, stance = K.SPELL_STANCE[second], deadline = now + H.get_ping() + 0.18,
		reversed = not sl.strict, previous = state.custom_plan,
	}
	if not sl.strict then
		local actions = {}
		for i = 1, #sl.actions do actions[i] = sl.actions[i] end
		actions[idx], actions[idx + 1] = second, first
		state.custom_plan = { auto_swap = sl.auto_swap, smart_items = sl.smart_items, strict = false, actions = actions }
		H.trace("pair_order", enemy, "PLAN", second .. ">" .. first, now)
	end
	return H.wait_step(idx, "kez_bld_block_pair")
end

function H.strict_block_reason(me, enemy, own, info, aid, dist, reflect, item)
	if aid == "attack" then
		if own.disarmed then return "kez_bld_block_disarmed" end
		if H.carapace_risk(me, enemy, own, GameRules.GetGameTime()) then return "kez_bld_block_immune" end
		if info.blade_mail and H.lethal_attack_return(me, enemy, own, GameRules.GetGameTime()) then return "kez_bld_block_return" end
		return info.ethereal and "kez_bld_block_immune" or "kez_bld_block_path"
	end
	local part = STEP_AB[aid]
	local ab = item or (part and state.ab[part]) or (aid == "kez_switch_weapons" and state.ab.switch)
	if part and own.silenced then return "kez_bld_block_silence" end
	if item and own.muted then return "kez_bld_block_muted" end
	if not ab or not Entity.IsAbility(ab) then return "kez_bld_block_wait" end
	if (Ability.GetCooldown(ab) or 0) > 0.05 then return "kez_bld_block_cd" end
	if (Ability.GetManaCost(ab) or 0) > own.mana then return "kez_bld_block_cost" end
	if part == "katana" and own.disarmed then return "kez_bld_block_disarmed" end
	if aid == "item_blink" then
		if dist < (cfg.blink_min_dist or 320) or dist > (cfg.blink_max_dist or 1200) then return "kez_bld_block_range" end
		return "kez_bld_block_path"
	end
	local rng
	if part == "falcon" then rng = 620
	elseif part == "echo" then rng = H.positive_special(ab, "katana_distance", 800) - 30
	elseif part == "raptor" then rng = H.raptor_radius(me)
	elseif part == "veil" then rng = 1450
	elseif part == "katana" then rng = H.katana_e_range(me)
	elseif part == "claw" or part == "toss" or (item and not SELF_STEP[aid]) then rng = H.eff_cast_range(me, ab, enemy) end
	if rng and rng > 0 and dist > rng then return "kez_bld_block_range" end
	if (info.linken or reflect) and (part == "claw" or part == "katana" or part == "toss" or (item and rng and rng > 0)) then
		return "kez_bld_block_immune"
	end
	if (part == "toss" and info.debuff_immune) or (info.ethereal and (part == "katana" or part == "claw")) then return "kez_bld_block_immune" end
	if (part == "claw" or part == "echo" or part == "falcon") and (own.coiled or (cfg.rupture_safe and own.ruptured)) then return "kez_bld_block_path" end
	if part and state.stance ~= K.SPELL_STANCE[aid] then return "kez_bld_block_stance" end
	return "kez_bld_block_wait"
end

local function reserved_for_slot(sl, idx)
	local reserved_items = nil
	if sl.smart_items then
		reserved_items = {}
		for ri = idx, #sl.actions do
			local ra = sl.actions[ri]
			if ra == "item_blink" then
				reserved_items["item_blink"] = true
				reserved_items["item_swift_blink"] = true
				reserved_items["item_overwhelming_blink"] = true
				reserved_items["item_arcane_blink"] = true
			elseif ra:sub(1, 5) == "item_" then
				reserved_items[ra] = true
			end
		end
	end
	return reserved_items
end

local function interrupt_before_hit(me, enemy, own, info, now, sl, idx)
	if not sl.smart_items or not info.is_channeling or not cfg.items_enable or info.channel_rem <= 0.12
		or own.muted or info.linken or (cfg.reflect_safe and info.lotus) then return false end
	local left = (state.attack_swing_point_at or 0) - now
	if state.attack_target == enemy and state.attack_swing_started and left > 0 then
		local window = info.channel_rem - left
		if window > H.get_ping() + H.face_time(me, enemy) + 0.14 then return false end
		if window >= 0.035 and not own.disarmed and not info.ethereal then
			if (info.own_mark_rem or 0) > left + 0.035 then return false end
			if not info.no_damage and H.basic_hit_floor(me, enemy, H.physical_floor_mult(enemy))
				>= H.finish_hp(enemy, left) + H.physical_barrier(enemy) then return false end
		end
	end
	local x,y = H.unit_xy(me)
	local tx,ty = H.unit_xy(enemy)
	if not x or not tx then return false end
	local locks = reserved_for_slot(sl, idx)
	if not H.try_interrupt_channel(me, enemy, info, own, nil, H.dist2d_xy(x,y,tx,ty), own.mana, now, locks, true) then return false end
	if state.press_steps then state.press_steps[idx] = nil end
	H.clear_step()
	state.pending_atk_until, state.attack_swing_until, state.attack_swing_point_at = 0, 0, 0
	state.attack_swing_started = false
	state.attack_ready_at, state.attack_impact_ready_at = 0, 0
	return true
end

function H.tick_custom_combo(me, slot_idx, now)
	if now < (state.manual_pause_until or 0) then return end
	if now < (state.dodge_move_until or 0) then
		return
	end
	state.custom_wait = nil
	local sl = state.locked_plan
	if not sl or not sl.actions or #sl.actions == 0 then
		return
	end
	local ab = H.refresh_abilities(me, now)
	H.detect_stance(me, now)
	local self_info = H.inspect_self(me, now)
	if self_info.stunned or self_info.hexed or self_info.raptor_active or H.is_self_channeling_or_tp(me) or H.is_any_kez_cast_phase(me) or now < (state.cast_lock_until or 0) then
		return
	end
	local ext_busy = H.foreign_busy(me, now)
	if ext_busy or now < (state.orders.next_order_at or 0) then
		return
	end
	local enemy = H.acquire_target(me, now)
	sl = state.custom_plan or sl
	if not enemy then
		return
	end
	if H.no_vision(enemy) then
		return
	end
	local enemy_info = H.inspect_enemy(me, enemy, now)
	if self_info.invis and cfg.invis_guard and not state.invis_guard_repress and now < (state.invis_guard_until or 0) then
		return
	end
	if self_info.parrying then
		return
	end
	if now < (state.claw_flight_until or 0) then
		return
	end
	if state.tp_contact and H.tp_pending(me, enemy, enemy_info, now) then return end
	if H.try_silver_break(me, enemy, self_info, enemy_info, now, nil, true) then return end
	if enemy_info.banish_rem > 0 and not enemy_info.moving_banish and cfg.eul_timing then
		return
	end
	if enemy_info.invuln or enemy_info.out_of_game or enemy_info.untargetable then
		return
	end
	local mana = self_info.mana
	local idx = H.resume_steps(sl, state.custom_step_idx or 1, enemy)
	if idx > #sl.actions then
		H.tick_combo(me, now)
		return
	end
	if state.custom_step_sent then
		local prev_aid = state.custom_step_aid or sl.actions[idx]
		local elapsed = now - (state.custom_step_at or now)
		local ping = H.get_ping()
		local done = false
		local retry = false
		if prev_aid == "attack" then
			if state.custom_step_atk_seen == true then
				done = H.hit_step_done(now)
			else
				local wait_lim = math.max(0.55, math.max(0, (state.attack_ready_at or now) - (state.custom_step_at or now)) + ping + 0.35)
				if elapsed >= wait_lim and now >= (state.attack_swing_until or 0) and now >= (state.pending_atk_until or 0) then
					retry = true
				end
			end
			if not done and not retry and interrupt_before_hit(me, enemy, self_info, enemy_info, now, sl, idx) then return end
		elseif prev_aid == "item_blink" and state.step_blink then
			local b = state.step_blink
			local step_ab = state.custom_step_ab
			local cd = (step_ab and Entity.IsAbility(step_ab)) and (Ability.GetCooldown(step_ab) or 0) or 0
			local x, y = H.unit_xy(me)
			if x and y then
				local landed = H.dist2d_xy(x, y, b.tx, b.ty) <= math.min(145, b.dist * 0.42)
				local moved_d = H.dist2d_xy(x, y, b.x, b.y)
				done = (landed and moved_d >= b.dist * 0.58) or (cd > 3.5 and moved_d >= 40)
			end
			if not done and elapsed >= ping + 0.22 then
				if cd > 3.5 or not sl.strict then done = true else retry = true end
			end
		elseif prev_aid == "kez_switch_weapons" then
			done = state.custom_expected_stance ~= nil and state.stance == state.custom_expected_stance and state.stance_observed == state.custom_expected_stance
			retry = not done and elapsed >= ping + 0.18 and state.stance_observed ~= nil
		else
			local step_ab = state.custom_step_ab
			if not step_ab then
				if STEP_AB[prev_aid] then step_ab = ab[STEP_AB[prev_aid]]
				elseif prev_aid and prev_aid:sub(1, 5) == "item_" then
					step_ab = (prev_aid == "item_blink") and (H.find_ready_item(me, "item_arcane_blink", mana, now) or H.find_ready_item(me, "item_swift_blink", mana, now) or H.find_ready_item(me, "item_overwhelming_blink", mana, now) or H.find_ready_item(me, "item_blink", mana, now)) or NPC.GetItem(me, prev_aid, true)
				end
			end
			local cd = (step_ab and Entity.IsAbility(step_ab)) and (Ability.GetCooldown(step_ab) or 0) or 0
			local cp = (step_ab and Entity.IsAbility(step_ab)) and (Ability.GetCastPoint(step_ab, true) or 0) or 0
			local in_ph = step_ab and Entity.IsAbility(step_ab) and Ability.IsInAbilityPhase(step_ab) == true
			local ch_drop = (state.custom_step_charges ~= nil and step_ab and Entity.IsAbility(step_ab) and (Ability.GetCurrentCharges(step_ab) or 0) < state.custom_step_charges)
			local buff_ok = (prev_aid == "kez_falcon_rush" and self_info.falcon_rush_rem > 0)
				or (prev_aid == "kez_shodo_sai" and self_info.parrying)
				or (prev_aid == "kez_raptor_dance" and self_info.raptor_active)
				or (prev_aid == "kez_ravens_veil" and self_info.invis)
				or (prev_aid == "item_black_king_bar" and self_info.debuff_immune)
				or (prev_aid == "item_satanic" and self_info.satanic_active)
			local grenade_spent = false
			if prev_aid == "item_blood_grenade" and state.custom_step_charges == 1 and not ch_drop and cd <= 0.05 then
				local elapsed_ok = elapsed >= 0.2 and elapsed <= ping + 0.80
				local paid = state.grenade_hp_before and self_info.hp <= state.grenade_hp_before - 65
				grenade_spent = state.grenade_seen or (elapsed_ok and paid and not NPC.GetItem(me, prev_aid, false))
			end
			if cd > 0.05 or ch_drop or buff_ok or grenade_spent then
				done = true
			elseif not in_ph and elapsed >= cp + ping + 0.22 then
				if sl.strict then retry = true else done = true end
			end
		end
		if done then
			local prior = state.press_steps and state.press_steps[idx]
			if prior and prior.name == prev_aid and (not prior.target or prior.target == enemy) then prior.done = true end
			if state.custom_pair_wait and state.custom_pair_wait.idx == idx then
				state.custom_pair_wait = nil
			end
			idx = idx + 1
			state.custom_step_idx = idx
			H.clear_step()
			state.attack_swing_point_at = 0
			state.attack_swing_started = false
			state.attack_swing_until = 0
			idx = H.resume_steps(sl, idx, enemy)
			if state.custom_step_sent then return end
		elseif retry then
			if state.press_steps then state.press_steps[idx] = nil end
			H.clear_step()
			H.trace("custom_retry", prev_aid, "SKIP", "unconfirmed", now)
		else
			return
		end
	end
	if now < (state.attack_swing_until or 0) or now < (state.pending_atk_until or 0) then
		return
	end
	if idx > #sl.actions then
		H.tick_combo(me, now)
		return
	end
	local aid = sl.actions[idx]
	local mx, my, mz = H.unit_xy(me)
	local ex, ey, ez = H.unit_xy(enemy)
	if not mx or not my or not ex or not ey then return end
	local dist = H.dist2d_xy(mx, my, ex, ey)
	local atk_r = (NPC.GetAttackRange(me) or 150) + (NPC.GetAttackRangeBonus(me) or 0)
	local reflect = cfg.reflect_safe and enemy_info.lotus
	local reserved_items = reserved_for_slot(sl, idx)
	local shard_cancel = enemy_info.is_channeling and enemy_info.channel_rem > 0.12 and self_info.has_shard and H.is_behind_target(me, enemy, 52.5)
	if enemy_info.borrowed and not BORROWED_ALLOW_SELF[aid]
		and not (aid == "item_satanic" and H.satanic_cleanse(me, self_info, now)) then
		local allow_borrowed = false
		if aid == "kez_raptor_dance" and H.calc_raptor_value(me, now, { target = enemy }).real_count >= 2 then
			allow_borrowed = true
		elseif enemy_info.is_channeling and enemy_info.channel_rem > 0.12 then
			if sl.smart_items then
				local before = state.orders.serial
				local exec_c = H.calc_katana_execute(me, enemy, enemy_info)
				if H.try_interrupt_channel(me, enemy, enemy_info, self_info, exec_c, dist, mana, now, reserved_items) then
					H.consume_interrupt(aid, enemy, now, before)
					return
				end
			end
			if aid == "item_abyssal_blade" or aid == "item_sheepstick" or aid == "item_cyclone" or aid == "item_wind_waker"
				or (aid == "kez_kazurai_katana" and shard_cancel)
			then
				allow_borrowed = true
			end
		end
		if not allow_borrowed then
			if not sl.strict and idx < #sl.actions then
				H.trace("custom_skip", aid, "SKIP", "borrowed", now)
				state.custom_step_idx = idx + 1
				return
			end
			H.wait_step(idx, "kez_bld_block_immune")
			return
		end
	end

	local slot_item
	if aid:sub(1, 5) == "item_" then
		local block_why = nil
		if aid == "item_blink" then
			local bnames = { "item_arcane_blink", "item_swift_blink", "item_overwhelming_blink", "item_blink" }
			local any_owned, any_active, any_allowed = false, false, false
			for bi = 1, #bnames do
				local bn = bnames[bi]
				local bit = NPC.GetItem(me, bn, true)
				if bit then
					any_owned = true
					if type(Item.IsItemEnabled) ~= "function" or Item.IsItemEnabled(bit) then
						any_active = true
						if H.item_allowed_combo(bn) then
							any_allowed = true
							slot_item = slot_item or bit
						end
					end
				elseif not any_owned and NPC.GetItem(me, bn, false) then
					any_owned = true
				end
			end
			if not any_owned then block_why = "missing"
			elseif not any_active then block_why = "backpack"
			elseif not any_allowed then block_why = "disabled"
			end
		else
			local iit = NPC.GetItem(me, aid, true)
			slot_item = iit
			if not iit then block_why = NPC.GetItem(me, aid, false) and "backpack" or "missing"
			elseif type(Item.IsItemEnabled) == "function" and not Item.IsItemEnabled(iit) then block_why = "backpack"
			elseif not H.item_allowed_combo(aid) then block_why = "disabled"
			end
		end
		if block_why then
			if sl.strict then
				local bkey = (block_why == "disabled" and "kez_bld_block_disabled") or ((block_why == "backpack" and "kez_bld_block_backpack") or "kez_bld_block_missing")
				state.custom_wait = { slot = slot_idx, step = idx, key = bkey }
				H.trace("custom_block", aid, "SKIP", block_why, now)
				return
			else
				H.trace("custom_skip", aid, "SKIP", block_why, now)
				state.custom_step_idx = idx + 1
				return
			end
		end
	end

	if sl.smart_items then
		local before = state.orders.serial
		if enemy_info.linken and H.try_break_linken(me, enemy, enemy_info, mana, now, reserved_items) then
			H.consume_interrupt(aid, enemy, now, before)
			return
		end
		if enemy_info.is_channeling and enemy_info.channel_rem > 0.12 then
			local exec_c = H.calc_katana_execute(me, enemy, enemy_info)
			if H.try_interrupt_channel(me, enemy, enemy_info, self_info, exec_c, dist, mana, now, reserved_items) then
				H.consume_interrupt(aid, enemy, now, before)
				return
			end
		end
		local cur_is_cc = (aid == "item_sheepstick" or aid == "item_abyssal_blade" or aid == "item_orchid" or aid == "item_bloodthorn" or aid == "item_rod_of_atos" or aid == "item_gungir")
		if not cur_is_cc and H.try_combat_items(me, enemy, enemy_info, self_info, mana, now, "lockdown", reserved_items) then return end
	end

	if self_info.silenced and STEP_AB[aid] then
		if sl.strict then
			H.wait_step(idx, "kez_bld_block_silence")
		else
			H.trace("custom_skip", aid, "SKIP", "silenced", now)
			state.custom_step_idx = idx + 1
		end
		return
	end
	if H.contact_risk(me, enemy, self_info, now, aid, dist, enemy_info) then
		if sl.strict then H.wait_step(idx, "kez_bld_block_immune")
		else state.custom_step_idx = idx + 1 end
		return
	end
	if aid == "kez_kazurai_katana" and state.step_blink_rear_target == enemy and state.step_blink_rear_at
		and now >= state.step_blink_rear_at and (now - state.step_blink_rear_at) <= 0.40
		and self_info.has_shard and cfg.blink_behind_e
		and (not H.is_behind_target(me, enemy, 52.5) or dist > H.katana_e_range(me)
			or H.carapace_risk(me, enemy, self_info, now, H.get_ping()+0.14)) then
		if sl.strict then H.wait_step(idx, "kez_bld_block_back")
		else state.custom_step_idx = idx + 1 end
		return
	end
	if aid ~= "kez_kazurai_katana" and state.step_blink_rear_at then
		state.step_blink_rear_at, state.step_blink_rear_target = nil, nil
	end
	if H.prepare_pair(me, sl, idx, enemy, enemy_info, self_info, dist, mana, reflect, ex, ey, now) then return end
	local req_st = K.SPELL_STANCE[aid]
	if req_st and sl.auto_swap and state.stance ~= req_st then
		if H.custom_spell_eligible(me, aid, ab, enemy, enemy_info, self_info, dist, mana, reflect, ex, ey, now, shard_cancel) then
			local sw_res = H.want_stance(me, req_st, now)
			if sw_res == "swapped" or sw_res == "wait" or (sl.strict and sw_res == "cd") then
				H.wait_step(idx, "kez_bld_block_swap")
				return
			end
		end
	end
	local sent = false
	local sent_ab = nil
	local sent_charges = nil
	if aid == "attack" then
		local chase_bad = dist > (atk_r + 25) and H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 24)
		if not self_info.disarmed and not enemy_info.ethereal and not enemy_info.invuln and not chase_bad then
			state.custom_step_atk_seen = false
			state.custom_step_atk_done = false
			sent = H.issue_attack(me, enemy, now, "custom_atk")
		end
	elseif aid == "kez_switch_weapons" then
		if state.stance_observed and state.stance == state.stance_observed and ab.switch and H.ab_ready(ab.switch, 0, now) then
			sent = H.issue_cast_no_target(me, ab.switch, now, false, "custom_swap")
			if sent then
				state.last_swap_at = now
				state.expected_stance = (state.stance == "katana") and "sai" or "katana"
				state.custom_expected_stance = state.expected_stance
			end
		end
	elseif aid == "kez_echo_slash" then
		local echo = ab.echo
		if echo and H.ab_ready(echo, mana, now) and H.echo_can_connect(me, enemy, enemy_info, now) then
			local chk = H.echo_slash_check(me, enemy, enemy_info, self_info, now)
			if chk.in_range and chk.safe then
				if not chk.aligned and chk.turn_pos then
					H.issue_move(me, chk.turn_pos, now, "custom_echo_turn")
					return
				end
				sent = H.issue_cast_no_target(me, echo, now, false, "custom_echo")
			end
		end
	elseif aid == "kez_grappling_claw" then
		if not enemy_info.borrowed and not enemy_info.ethereal and ab.claw and H.ab_ready(ab.claw, mana, now) and dist <= H.eff_cast_range(me, ab.claw)
			and not self_info.rooted and not self_info.coiled and (not cfg.rupture_safe or not self_info.ruptured)
			and not enemy_info.linken and not reflect and not H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 24, "claw")
		then
			sent = H.issue_cast_target(ab.claw, enemy, now, false, "custom_claw")
		end
	elseif aid == "kez_kazurai_katana" then
		if not enemy_info.ethereal and not self_info.disarmed and ab.katana and H.ab_ready(ab.katana, mana, now) and dist <= H.katana_e_range(me)
			and not enemy_info.linken and not reflect and (not enemy_info.no_damage or shard_cancel)
			and not (self_info.hp_pct <= 55 and H.katana_reflect(self_info, enemy_info))
		then
			sent = H.issue_cast_target(ab.katana, enemy, now, false, "custom_katana")
		end
	elseif aid == "kez_raptor_dance" then
		if ab.raptor and H.ab_ready(ab.raptor, mana, now) then
			local val = H.calc_raptor_value(me, now, { target = enemy })
			if (val.tgt_dmg > 0 or (enemy_info.borrowed and val.distinct_count and val.distinct_count >= 2))
				and not H.raptor_reflect_unsafe(val,self_info,true) then
				sent = H.issue_cast_no_target(me, ab.raptor, now, false, "custom_raptor")
			end
		end
	elseif aid == "kez_falcon_rush" then
		if ab.falcon and H.ab_ready(ab.falcon, mana, now) and dist <= 620
			and not (cfg.rupture_safe and (self_info.ruptured or self_info.coiled))
		then
			sent = H.issue_cast_no_target(me, ab.falcon, now, false, "custom_falcon")
		end
	elseif aid == "kez_talon_toss" then
		if ab.toss and H.ab_ready(ab.toss, mana, now) and dist <= H.eff_cast_range(me, ab.toss)
			and not enemy_info.debuff_immune and not enemy_info.linken and not reflect
		then
			sent = H.issue_cast_target(ab.toss, enemy, now, false, "custom_toss")
			if sent and not enemy_info.is_channeling then
				H.observe_toss(me, enemy, enemy_info, dist, now, ab.toss)
			end
		end
	elseif aid == "kez_shodo_sai" then
		if ab.parry and H.ab_ready(ab.parry, mana, now) then
			sent = H.issue_cast_pos(ab.parry, Vector(ex, ey, ez or 0), now, false, "custom_parry")
			if sent then
				state.parry_started_at = now
				state.parry_external = true
				state.parry_own = false
			end
		end
	elseif aid == "kez_ravens_veil" then
		if ab.veil and H.ab_ready(ab.veil, mana, now) and dist <= 1450 then
			sent = H.issue_cast_no_target(me, ab.veil, now, false, "custom_veil")
		end
	elseif aid == "item_blink" then
		if not self_info.rooted and not self_info.coiled and not (cfg.rupture_safe and self_info.ruptured) then
			local bk, bk_nm = H.find_ready_blink(me, mana, now)
			local blink_min = cfg.blink_min_dist or 320
			local blink_max = cfg.blink_max_dist or 1200
			if bk and dist >= blink_min and dist <= blink_max then
				local max_jump = math.min(blink_max, H.blink_cast_range(me, bk, bk_nm))
				local rear = cfg.blink_behind_e and self_info.has_shard and sl.actions[idx + 1] == "kez_kazurai_katana"
				local bp
				local used_rear = false
				if rear then
					local rem = enemy_info.is_channeling and enemy_info.channel_rem or nil
					local left = mana - (Ability.GetManaCost(bk) or 0)
					local can_rear = (not enemy_info.no_damage or rem) and not enemy_info.linken
						and not (cfg.reflect_safe and enemy_info.lotus) and not enemy_info.ethereal and not enemy_info.invuln
						and H.can_finish_behind_e(me, enemy, enemy_info, self_info, left, now, rem, sl)
					if can_rear and state.stance == "sai" and sl.auto_swap and H.ab_ready(ab.switch, 0, now)
						and H.ab_off_cd(ab.katana, left) and not H.switch_pending(now) then
						local sw_res = H.want_stance(me, "katana", now)
						if sw_res == "swapped" or sw_res == "wait" then
							H.wait_step(idx, "kez_bld_block_swap")
							return
						end
					end
					if can_rear then
						bp = H.find_behind_blink_pos(me, enemy, max_jump, now)
						if bp then used_rear = true end
					end
					if not bp and can_rear and not sl.strict then
						local wd = math.min(max_jump, math.max(0, dist - 100))
						if wd >= 100 then
							local bx, by = mx + (ex - mx) * wd / dist, my + (ey - my) * wd / dist
							local p = Vector(bx, by, ez or mz or 0)
							if H.dist2d_xy(bx, by, ex, ey) <= H.katana_e_range(me)
								and not H.is_pos_in_danger_zone(me, bx, by, now, 24)
								and (not GridNav or type(GridNav.IsTraversable) ~= "function" or GridNav.IsTraversable(p)) then bp = p end
						end
					end
					if not bp and sl.strict then
						H.wait_step(idx, "kez_bld_block_back")
						return
					end
				else
					local wd = math.min(max_jump, math.max(0, dist - 100))
					if wd >= 100 then
						local bx, by = mx + (ex - mx) * wd / dist, my + (ey - my) * wd / dist
						local p = Vector(bx, by, ez or mz or 0)
						if not H.is_pos_in_danger_zone(me, bx, by, now, 24)
							and (not GridNav or type(GridNav.IsTraversable) ~= "function" or GridNav.IsTraversable(p)) then bp = p end
					end
				end
				if bp then
					sent = H.issue_cast_pos(bk, bp, now, false, used_rear and "custom_blink_behind" or "custom_blink")
					if sent then
						sent_ab = bk
						state.step_blink = { x = mx, y = my, tx = bp.x, ty = bp.y, dist = H.dist2d_xy(mx, my, bp.x, bp.y) }
						if used_rear then
							state.step_blink_rear_at = now
							state.step_blink_rear_target = enemy
						end
					end
				end
			end
		end
	elseif aid == "item_blood_grenade" then
		local gr_it = NPC.GetItem(me, "item_blood_grenade", true)
		if gr_it and Entity.IsAbility(gr_it) then sent_charges = Ability.GetCurrentCharges(gr_it) end
		sent = H.try_blood_grenade(me, enemy, enemy_info, self_info, mana, now)
		if sent then
			sent_ab = gr_it
			state.grenade_hp_before = self_info.hp
		end
	elseif aid:sub(1, 5) == "item_" then
		if not self_info.muted and H.item_allowed_combo(aid) then
			local it = H.find_ready_item(me, aid, mana, now)
			if it then
				if aid == "item_urn_of_shadows" or aid == "item_spirit_vessel" or aid == "item_essence_distiller" then
					sent_charges = Ability.GetCurrentCharges(it)
				end
				local pair = aid == "item_satanic" and sl.actions[idx + 1] == "attack"
				local lethal = pair and H.lethal_attack_return(me, enemy, self_info, now)
				if pair and (lethal or (not H.satanic_cleanse(me, self_info, now)
					and (self_info.disarmed or not H.satanic_target(me, enemy, self_info, now, enemy_info)))) then
					if sl.strict then
						H.wait_step(idx, lethal and "kez_bld_block_return" or "kez_bld_block_immune")
						H.trace("custom_block", aid, "SKIP", lethal and "lethal_return" or "no_lifesteal", now)
						return
					end
				elseif aid == "item_black_king_bar" or aid == "item_satanic" or aid == "item_manta" or aid == "item_shivas_guard" or aid == "item_phase_boots" or aid == "item_silver_edge" then
					sent = H.issue_cast_no_target(me, it, now, false, "custom_" .. aid)
					if sent and aid == "item_satanic" then
						state.save_last_kind = "satanic"
						state.save_active_until = math.max(state.save_active_until or 0, now + 1.6)
					end
				elseif not enemy_info.linken and not reflect and dist <= H.eff_cast_range(me, it, enemy) and not (aid == "item_harpoon" and (self_info.coiled or (cfg.rupture_safe and self_info.ruptured) or H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 24))) then
					local pierce = (aid == "item_abyssal_blade" or aid == "item_nullifier")
					if pierce or not enemy_info.debuff_immune then
						sent = H.issue_cast_target(it, enemy, now, false, "custom_" .. aid)
					end
				end
				if sent then sent_ab = it end
			end
		end
	end
	if sent then
		H.record_step(aid, sent_ab or state.orders.last_ab, sent_charges, now)
	elseif not sl.strict then
		H.trace("custom_skip", aid, "SKIP", "unready", now)
		state.custom_step_idx = idx + 1
		H.clear_step()
	else
		local reason = H.strict_block_reason(me, enemy, self_info, enemy_info, aid, dist, reflect, slot_item)
		H.wait_step(idx, reason)
		H.trace("custom_block", aid, "SKIP", reason, now)
	end
end

function H.cfg_schema()
	local schema = {
		{ k = "mp", w = "manual_pause_ms", t = "i", def = 280, min = 150, max = 800 },
		{ k = "tm", w = "target_mode", t = "i", def = 0, min = 0, max = 2 },
		{ k = "cr", w = "cursor_radius", t = "i", def = 750, min = 300, max = 1200 },
		{ k = "csa", w = "combo_slot_active", t = "i", def = 0, min = 0, max = 4 },
		{ k = "ow", w = "orbwalk", t = "b", def = true },
		{ k = "dt", w = "debug_trace", t = "b", def = false },
		{ k = "ie", w = "items_enable", t = "b", def = true },
		{ k = "ne", w = "neutrals_enable", t = "b", def = true },
		{ k = "bsm", w = "bkb_smart", t = "b", def = true },
		{ k = "bd", w = "bkb_distance", t = "i", def = 600, min = 250, max = 900 },
		{ k = "sh", w = "satanic_hp", t = "i", def = 48, min = 15, max = 90 },
		{ k = "bsh", w = "bloodstone_hp", t = "i", def = 75, min = 15, max = 100 },
		{ k = "bmh", w = "blade_mail_hp", t = "i", def = 85, min = 20, max = 100 },
		{ k = "gh", w = "grenade_hp", t = "i", def = 250, min = 100, max = 600 },
		{ k = "bmn", w = "blink_min_dist", t = "i", def = 320, min = 150, max = 650 },
		{ k = "bmx", w = "blink_max_dist", t = "i", def = 1200, min = 700, max = 1400 },
		{ k = "bbe", w = "blink_behind_e", t = "b", def = true },
		{ k = "seb", w = "silver_edge_break", t = "b", def = true },
		{ k = "ms", w = "mom_safe", t = "b", def = true },
		{ k = "tp", w = "team_pipe", t = "i", def = 1, min = 1, max = 5 },
		{ k = "tc", w = "team_crimson", t = "i", def = 1, min = 1, max = 5 },
		{ k = "tg", w = "team_greaves", t = "i", def = 2, min = 1, max = 5 },
		{ k = "tb", w = "team_bearing", t = "i", def = 2, min = 1, max = 5 },
		{ k = "ts", w = "team_shivas", t = "i", def = 1, min = 1, max = 5 },
		{ k = "da", w = "distiller_ally", t = "b", def = true },
		{ k = "dah", w = "distiller_ally_hp", t = "i", def = 55, min = 15, max = 85 },
		{ k = "le", w = "linken_enable", t = "b", def = true },
		{ k = "ltp", w = "linken_talon_pop", t = "b", def = false },
		{ k = "rs", w = "reflect_safe", t = "b", def = true },
		{ k = "ac", w = "aghs_cycle", t = "b", def = true },
		{ k = "fs", w = "first_stance", t = "i", def = 0, min = 0, max = 2 },
		{ k = "sp", w = "spend", t = "i", def = 1, min = 0, max = 2 },
		{ k = "fks", w = "falcon_katana_swap", t = "b", def = true },
		{ k = "ke", w = "katana_execute", t = "b", def = true },
		{ k = "kms", w = "katana_min_stacks", t = "i", def = 350, min = 100, max = 1500 },
		{ k = "ksh", w = "katana_shard_heal_hp", t = "i", def = 40, min = 15, max = 75 },
		{ k = "rm", w = "raptor_mode", t = "i", def = 0, min = 0, max = 2 },
		{ k = "rme", w = "raptor_min_enemies", t = "i", def = 2, min = 1, max = 5 },
		{ k = "rhh", w = "raptor_heal_hp", t = "i", def = 45, min = 15, max = 75 },
		{ k = "vm", w = "ravens_veil_mode", t = "i", def = 0, min = 0, max = 2 },
		{ k = "vme", w = "ravens_veil_min_enemies", t = "i", def = 1, min = 1, max = 5 },
		{ k = "csc", w = "claw_save_for_chase", t = "b", def = true },
		{ k = "ef", w = "escape_fallback", t = "b", def = true },
		{ k = "eb", w = "escape_boost", t = "b", def = true },
		{ k = "er", w = "escape_rush", t = "b", def = true },
		{ k = "ad", w = "auto_dodge", t = "b", def = true },
		{ k = "deq", w = "dodge_echo", t = "b", def = true },
		{ k = "dct", w = "dodge_use_claw_tree", t = "b", def = true },
		{ k = "dv", w = "dodge_use_veil", t = "b", def = true },
		{ k = "dr", w = "dodge_use_raptor", t = "b", def = true },
		{ k = "ds", w = "dodge_special", t = "b", def = true },
		{ k = "dx", w = "dodge_return", t = "b", def = true },
		{ k = "dtn", w = "dodge_tornado", t = "b", def = true },
		{ k = "mec", w = "manual_echo_cursor", t = "b", def = true },
		{ k = "qhp", w = "quick_panel", t = "b", def = true },
		{ k = "dwt", w = "dodge_tornado_claw", t = "b", def = false },
		{ k = "dgt", w = "dodge_return_tree", t = "b", def = true },
		{ k = "di", w = "dodge_use_items", t = "b", def = true },
		{ k = "ap", w = "auto_parry", t = "b", def = true },
		{ k = "pm", w = "parry_mode", t = "i", def = 0, min = 0, max = 2 },
		{ k = "pc", w = "parry_cancel", t = "b", def = true },
		{ k = "psm", w = "parry_swap_mode", t = "i", def = 0, min = 0, max = 2 },
		{ k = "pmd", w = "parry_min_dmg_pct", t = "i", def = 18, min = 6, max = 35 },
		{ k = "pml", w = "parry_melee", t = "b", def = true },
		{ k = "prg", w = "parry_ranged", t = "b", def = true },
		{ k = "as", w = "auto_save", t = "b", def = true },
		{ k = "shp", w = "save_hp_pct", t = "i", def = 28, min = 10, max = 55 },
		{ k = "sr", w = "save_use_raptor", t = "b", def = true },
		{ k = "sv", w = "save_use_veil", t = "b", def = true },
		{ k = "si", w = "save_use_items", t = "b", def = true },
		{ k = "bms", w = "bm_safe", t = "b", def = true },
		{ k = "rup", w = "rupture_safe", t = "b", def = true },
		{ k = "et", w = "eul_timing", t = "b", def = true },
		{ k = "ig", w = "invis_guard", t = "b", def = true },
		{ k = "bs", w = "builder_scale", t = "i", def = 100, min = 75, max = 135 },
		{ k = "de", w = "draw_enable", t = "b", def = true },
		{ k = "hum", w = "hide_under_menu", t = "b", def = true },
		{ k = "hs", w = "hud_style", t = "i", def = 1, min = 0, max = 3 },
		{ k = "hdm", w = "hud_drag_mode", t = "i", def = 1, min = 0, max = 2 },
		{ k = "dhp", w = "draw_hud_panel", t = "b", def = false },
		{ k = "acm", w = "alt_cd_mode", t = "i", def = 0, min = 0, max = 1 },
		{ k = "acdq", w = "alt_cd_q", t = "b", def = true },
		{ k = "acdw", w = "alt_cd_w", t = "b", def = true },
		{ k = "acde", w = "alt_cd_e", t = "b", def = true },
		{ k = "acdr", w = "alt_cd_r", t = "b", def = true },
		{ k = "acda", w = "alt_cd_aghs", t = "b", def = true },
		{ k = "tis", w = "target_ind_style", t = "i", def = 0, min = 0, max = 2 },
		{ k = "dtp", w = "draw_tree_preview", t = "b", def = true },
		{ k = "ib", w = "inv_badges", t = "b", def = true },
		{ k = "ibc", w = "inv_badge_ctrl", t = "b", def = false },
	}
	local ms_groups = {
		{ pref = "a_", w = "combo_abilities", rows = K.MS_DEFAULTS.combo_abilities },
		{ pref = "i1_", w = "items_important", rows = K.MS_DEFAULTS.items_important },
		{ pref = "i2_", w = "items_semi", rows = K.MS_DEFAULTS.items_semi },
		{ pref = "i3_", w = "items_other", rows = K.MS_DEFAULTS.items_other },
		{ pref = "i4_", w = "items_extra", rows = K.MS_DEFAULTS.items_extra },
		{ pref = "n_", w = "neutral_items", rows = K.MS_DEFAULTS.neutral_items },
		{ pref = "l_", w = "linken_items", rows = K.MS_DEFAULTS.linken_items },
	}
	for g = 1, #ms_groups do
		local mg = ms_groups[g]
		for i = 1, #mg.rows do
			local row = mg.rows[i]
			schema[#schema + 1] = { k = mg.pref .. row[1], w = mg.w, item = row[1], t = "b", def = (row[3] == true) }
		end
	end
	return schema
end

function H.cfg_crc16(s)
	local crc = 0xFFFF
	for i = 1, #s do
		crc = crc ~ string.byte(s, i)
		for _ = 1, 8 do
			if (crc & 1) ~= 0 then
				crc = (crc >> 1) ~ 0xA001
			else
				crc = crc >> 1
			end
		end
	end
	return string.format("%04X", crc & 0xFFFF)
end

function H.cfg_clean_name(name, limit)
	local s = tostring(name or ""):gsub("[%z\1-\31:;=%|#]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	local cut = limit or 28
	if #s > cut then
		while cut > 0 and (string.byte(s, cut + 1) or 0) >= 0x80 and (string.byte(s, cut + 1) or 0) < 0xC0 do
			cut = cut - 1
		end
		s = s:sub(1, cut):gsub("%s+$", "")
	end
	return s
end

function H.cfg_key(nm)
	local s = nm:gsub("[A-Z]", string.lower)
	s = s:gsub("\208[\144-\175]", function(c)
		local b = c:byte(2)
		if b < 160 then return string.char(208, b + 32) end
		return string.char(209, b - 32)
	end)
	return (s:gsub("Ё", "ё"))
end

function H.cfg_copy_name(base, seq)
	local suffix = " (" .. tostring(seq) .. ")"
	return H.cfg_clean_name(base, math.min(22, 28 - #suffix)) .. suffix
end

function H.cfg_unique_name(nm, used)
	local base = H.cfg_clean_name(nm)
	if not used[H.cfg_key(base)] then return base end
	local seq = 2
	while true do
		local candidate = H.cfg_copy_name(base, seq)
		if not used[H.cfg_key(candidate)] then return candidate end
		seq = seq + 1
	end
end

function H.cfg_set_status(text)
	if ui.builder_status then
		local s = tostring(text or "")
		ui.builder_status:ForceLocalization(s)
		ui.builder_status:Name(s)
		ui.builder_status:ToolTip(s)
	end
end

function H.cfg_slot_code(slot)
	return H.encode_kez_code({ slot }):match("^KEZ1:([^;]+)")
end

function H.cfg_set_undo(undo)
	state.builder_undo = undo
	H.upd_kv_set("builder_undo", undo and table.concat({ undo.slot, undo.before, undo.after }, "|") or "")
	H.builder_sync_menu()
end

function H.cfg_check_undo()
	local undo = state.builder_undo
	if not undo then return end
	local slots = H.ensure_builder_slots()
	if not slots[undo.slot] or H.cfg_slot_code(slots[undo.slot]) ~= undo.after then H.cfg_set_undo(nil) end
end

function H.cfg_load_undo()
	local raw = tostring(H.upd_kv_get("builder_undo", ""))
	local slot, before, after = raw:match("^([1-4])|([0-7]:[A-Za-z]*)|([0-7]:[A-Za-z]*)$")
	if slot and H.decode_kez_code("KEZ1:" .. before) and H.decode_kez_code("KEZ1:" .. after) then
		state.builder_undo = { slot = tonumber(slot), before = before, after = after }
		H.cfg_check_undo()
	else
		state.builder_undo = nil
	end
	H.builder_sync_menu()
end

function H.cfg_linken_default_order()
	local parts = {}
	for i = 1, #K.MS_DEFAULTS.linken_items do
		parts[#parts + 1] = tostring(i)
	end
	return table.concat(parts, ".")
end

function H.cfg_linken_current_order()
	local rows = K.MS_DEFAULTS.linken_items
	local idx_by_nm = {}
	for i = 1, #rows do
		idx_by_nm[rows[i][1]] = i
	end
	local cur_list = (ui.linken_items and type(ui.linken_items.List) == "function") and ui.linken_items:List() or nil
	if type(cur_list) ~= "table" or #cur_list == 0 then
		return H.cfg_linken_default_order()
	end
	local seen = {}
	local out = {}
	for i = 1, #cur_list do
		local id = idx_by_nm[cur_list[i]]
		if id and not seen[id] then
			seen[id] = true
			out[#out + 1] = tostring(id)
		end
	end
	for i = 1, #rows do
		if not seen[i] then
			out[#out + 1] = tostring(i)
		end
	end
	return table.concat(out, ".")
end

function H.cfg_ensure_std()
	local cs = state.cfg_store
	if cs.std_snap then return cs.std_snap end
	local sch = H.cfg_schema()
	local snap = {}
	for i = 1, #sch do
		snap[sch[i].k] = sch[i].def
	end
	snap._cs = H.encode_kez_code(H.default_builder_slots())
	snap._lo = H.cfg_linken_default_order()
	cs.std_snap = snap
	return snap
end

function H.cfg_capture_current()
	H.ensure_builder_slots()
	local sch = H.cfg_schema()
	local snap = {}
	for i = 1, #sch do
		local e = sch[i]
		local w = ui[e.w]
		if w then
			if e.item then
				snap[e.k] = w:Get(e.item) == true
			else
				snap[e.k] = w:Get()
			end
		end
	end
	snap._cs = H.encode_kez_code(state.builder_slots)
	snap._lo = H.cfg_linken_current_order()
	return snap
end

function H.cfg_is_reserved_name(nm)
	local low = H.cfg_key(nm)
	return low == "standard" or low == "стандарт"
end

function H.cfg_apply_snapshot(snap)
	if type(snap) ~= "table" then return end
	local std = H.cfg_ensure_std()
	local sch = H.cfg_schema()
	local prev_busy = state.cfg_store.applying
	state.cfg_store.applying = true
	local lo_spec = (type(snap._lo) == "string" and snap._lo ~= "") and snap._lo or std._lo
	if type(lo_spec) == "string" and lo_spec ~= "" and ui.linken_items and type(ui.linken_items.Update) == "function" then
		local rows = K.MS_DEFAULTS.linken_items
		local ordered = {}
		local seen = {}
		for tok in lo_spec:gmatch("[^%.]+") do
			local idx = tonumber(tok)
			if idx and rows[idx] and not seen[idx] then
				seen[idx] = true
				local nm = rows[idx][1]
				local en = snap["l_" .. nm]
				if en == nil then en = rows[idx][3] == true end
				ordered[#ordered + 1] = { nm, rows[idx][2], en == true }
			end
		end
		for i = 1, #rows do
			if not seen[i] then
				local nm = rows[i][1]
				local en = snap["l_" .. nm]
				if en == nil then en = rows[i][3] == true end
				ordered[#ordered + 1] = { nm, rows[i][2], en == true }
			end
		end
		ui.linken_items:Update(ordered, true, true)
	end
	for i = 1, #sch do
		local e = sch[i]
		local w = ui[e.w]
		if w then
			local v = snap[e.k]
			if v == nil then v = std[e.k] end
			if v ~= nil then
				if e.item then
					w:Set(e.item, v == true or v == 1 or v == "1")
				elseif e.t == "b" then
					w:Set(v == true or v == 1 or v == "1")
				elseif e.t == "i" then
					local n = tonumber(v)
					if n then
						local iv = math.floor(n + 0.5)
						if e.min and iv < e.min then iv = e.min end
						if e.max and iv > e.max then iv = e.max end
						w:Set(iv)
					end
				end
			end
		end
	end
	state.cfg_store.applying = prev_busy
	local cs_spec = (type(snap._cs) == "string" and snap._cs ~= "") and snap._cs or std._cs
	if type(cs_spec) == "string" and cs_spec ~= "" then
		local decoded, cnt = H.decode_kez_code(cs_spec)
		if decoded then
			local defs = H.default_builder_slots()
			for i = (cnt or 0) + 1, 4 do
				decoded[i] = defs[i]
			end
			state.builder_slots = decoded
			H.save_builder_slots()
			H.cfg_check_undo()
		end
	end
	H.refresh_disabled()
end

function H.cfg_encode(name, snap)
	local std = H.cfg_ensure_std()
	local nm = H.cfg_clean_name(name)
	if nm == "" then nm = "KezConfig" end
	local sch = H.cfg_schema()
	local kv = {}
	for i = 1, #sch do
		local e = sch[i]
		local v = snap[e.k]
		if v ~= nil and v ~= std[e.k] then
			if e.t == "b" then
				kv[#kv + 1] = e.k .. "=" .. (v and "1" or "0")
			elseif e.t == "i" then
				kv[#kv + 1] = e.k .. "=" .. tostring(math.floor(tonumber(v) or 0))
			end
		end
	end
	if type(snap._cs) == "string" and snap._cs ~= "" and snap._cs ~= std._cs then
		kv[#kv + 1] = "_cs=" .. snap._cs
	end
	if type(snap._lo) == "string" and snap._lo ~= "" and snap._lo ~= std._lo then
		kv[#kv + 1] = "_lo=" .. snap._lo
	end
	local body = K.CFG_PREFIX .. "#" .. nm .. "#" .. table.concat(kv, ",")
	return body .. "#" .. H.cfg_crc16(body)
end

function H.cfg_decode(code)
	if type(code) ~= "string" then return nil, nil end
	local trim = code:gsub("^%s+", ""):gsub("%s+$", "")
	local body, crc = trim:match("^(.*)#([0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f])$")
	if not body or not crc then return nil, nil end
	if H.cfg_crc16(body) ~= crc:upper() then return nil, nil end
	local pref, nm, payload = body:match("^([^#]+)#([^#]+)#(.*)$")
	nm = H.cfg_clean_name(nm)
	if pref ~= K.CFG_PREFIX or not nm or nm == "" then return nil, nil end
	local sch = H.cfg_schema()
	local by_k = {}
	for i = 1, #sch do by_k[sch[i].k] = sch[i] end
	local snap = {}
	if payload and payload ~= "" then
		for pair in (payload .. ","):gmatch("([^,]*),") do
			local k, v = pair:match("^([^=]+)=(.*)$")
			if not k or v == "" or snap[k] ~= nil then return nil, nil end
			if k == "_cs" then
				if not H.decode_kez_code(v) then return nil, nil end
				snap._cs = v
			elseif k == "_lo" then
				if type(v) ~= "string" or v == "" or v:sub(1, 1) == "." or v:sub(-1) == "." or v:find("..", 1, true) then
					return nil, nil
				end
				local seen_lo = {}
				local max_lo = #K.MS_DEFAULTS.linken_items
				for tok in v:gmatch("[^%.]+") do
					local iv = tonumber(tok)
					if not tok:match("^%d+$") or not iv or iv < 1 or iv > max_lo or seen_lo[iv] then
						return nil, nil
					end
					seen_lo[iv] = true
				end
				snap._lo = v
			elseif by_k[k] then
				local entry = by_k[k]
				if entry.t == "b" then
					if v ~= "1" and v ~= "0" and v ~= "true" and v ~= "false" then return nil, nil end
					snap[k] = (v == "1" or v == "true")
				elseif entry.t == "i" then
					if not v:match("^%-?%d+$") then return nil, nil end
					local n = tonumber(v)
					if not n or (entry.min and n < entry.min) or (entry.max and n > entry.max) then return nil, nil end
					snap[k] = n
				end
			else
				return nil, nil, k:match("^[%w_]+$") and k:sub(1, 24) or "?"
			end
		end
	end
	return nm, snap
end

function H.cfg_sync_selection()
	local cs = state.cfg_store
	if cs.refreshing or not cs.loaded then return end
	local p = cs.presets[ui.cfg_preset:Get() or 0]
	if ui.cfg_name then ui.cfg_name:Set(p and p.name or "") end
	if ui.share_code then ui.share_code:Set(p and p.code or "") end
end

function H.cfg_refresh_dropdown(sel_name, keep_draft)
	if not ui.cfg_preset then return end
	local cs = state.cfg_store
	local items = { L("kez_cfg_std") }
	local sel_idx = 0
	local target_lo = type(sel_name) == "string" and H.cfg_key(sel_name) or nil
	for i = 1, #cs.presets do
		local p = cs.presets[i]
		items[#items + 1] = p.name
		if target_lo and H.cfg_key(p.name) == target_lo then
			sel_idx = i
		end
	end
	if keep_draft and not target_lo then sel_idx = H.clamp(ui.cfg_preset:Get() or 0, 0, #cs.presets) end
	cs.refreshing = true
	ui.cfg_preset:Update(items, sel_idx)
	if ui.cfg_preset:Get() ~= sel_idx then ui.cfg_preset:Set(sel_idx) end
	cs.refreshing = false
	if not keep_draft then H.cfg_sync_selection() end
end

function H.cfg_save_store()
	local cs = state.cfg_store
	local lines = {}
	for i = 1, #cs.presets do
		local p = cs.presets[i]
		if type(p.code) == "string" and p.code ~= "" then
			lines[#lines + 1] = p.code
		end
	end
	for i = 1, #(cs.unread or {}) do lines[#lines + 1] = cs.unread[i] end
	H.upd_kv_set("user_presets", table.concat(lines, "\n"))
end

function H.cfg_storage_ready()
	if type(db) == "table" or type(db) == "userdata" then return true end
	state.cfg_store.waiting = true
	H.cfg_set_status(L("kez_cfg_st_err_storage"))
	return false
end

function H.cfg_load_store()
	if not H.cfg_storage_ready() then return false end
	local cs = state.cfg_store
	if cs.loaded and not cs.waiting and cs.storage == db then return true end
	local reconnect = cs.loaded or cs.waiting
	local selected = reconnect and cs.presets[ui.cfg_preset:Get() or 0]
	if reconnect then H.load_builder_slots() end
	cs.storage, cs.waiting = db, nil
	cs.loaded = true
	H.cfg_ensure_std()
	H.cfg_load_undo()
	cs.presets = {}
	cs.unread = {}
	local raw = tostring(H.upd_kv_get("user_presets", "") or "")
	if raw ~= "" then
		local seen = {}
		for line in raw:gmatch("[^\r\n]+") do
			local nm, snap = H.cfg_decode(line)
			if nm and snap and not H.cfg_is_reserved_name(nm) then
				nm = H.cfg_unique_name(nm, seen)
				seen[H.cfg_key(nm)] = true
				cs.presets[#cs.presets + 1] = { name = nm, code = H.cfg_encode(nm, snap), snap = snap }
			else
				cs.unread[#cs.unread + 1] = line
			end
		end
	end
	H.cfg_refresh_dropdown(reconnect and (selected and selected.name or "") or nil, reconnect)
	if selected then
		local current = cs.presets[ui.cfg_preset:Get() or 0]
		if not current or current.code ~= selected.code then
			H.cfg_set_status(L("kez_cfg_st_changed"))
			return false
		end
	end
	return true
end

function H.cfg_bind_callbacks()
	if ui.cfg_preset then ui.cfg_preset:SetCallback(H.cfg_sync_selection) end
	if ui.cfg_load then
		ui.cfg_load:SetCallback(function()
			if not H.cfg_load_store() then return end
			local cs = state.cfg_store
			local idx = ui.cfg_preset and ui.cfg_preset:Get() or 0
			if idx <= 0 then
				H.cfg_apply_snapshot(cs.std_snap)
				H.cfg_sync_selection()
				H.cfg_set_status(string.format(L("kez_cfg_st_loaded"), L("kez_cfg_std")))
				return
			end
			local p = cs.presets[idx]
			if not p then
				H.cfg_set_status(L("kez_cfg_st_err_sel"))
				return
			end
			H.cfg_apply_snapshot(p.snap)
			H.cfg_sync_selection()
			H.cfg_set_status(string.format(L("kez_cfg_st_loaded"), p.name))
		end)
	end
	if ui.cfg_save then
		ui.cfg_save:SetCallback(function()
			local typed = ui.cfg_name and ui.cfg_name:Get() or ""
			if not H.cfg_load_store() then return end
			local cs = state.cfg_store
			local nm = H.cfg_clean_name(typed)
			if nm == "" then
				H.cfg_set_status(L("kez_cfg_st_err_name"))
				return
			end
			if H.cfg_is_reserved_name(nm) then
				H.cfg_set_status(L("kez_cfg_st_err_std"))
				return
			end
			local low = H.cfg_key(nm)
			local snap = H.cfg_capture_current()
			local code = H.cfg_encode(nm, snap)
			local found = nil
			for i = 1, #cs.presets do
				if H.cfg_key(cs.presets[i].name) == low then
					found = i
					break
				end
			end
			if found then
				if ui.cfg_preset:Get() ~= found or typed ~= nm then
					H.cfg_set_status(L("kez_cfg_st_err_taken"))
					return
				end
				cs.presets[found] = { name = nm, code = code, snap = snap }
			else
				cs.presets[#cs.presets + 1] = { name = nm, code = code, snap = snap }
			end
			H.cfg_save_store()
			H.cfg_refresh_dropdown(nm)
			H.cfg_set_status(string.format(L("kez_cfg_st_saved"), nm))
		end)
	end
	if ui.cfg_rename then
		ui.cfg_rename:SetCallback(function()
			if not H.cfg_load_store() then return end
			local cs = state.cfg_store
			local idx = ui.cfg_preset and ui.cfg_preset:Get() or 0
			if idx <= 0 then
				H.cfg_set_status(L("kez_cfg_st_err_std"))
				return
			end
			local p = cs.presets[idx]
			if not p then
				H.cfg_set_status(L("kez_cfg_st_err_sel"))
				return
			end
			local nm = H.cfg_clean_name(ui.cfg_name and ui.cfg_name:Get() or "")
			if nm == "" then
				H.cfg_set_status(L("kez_cfg_st_err_name"))
				return
			end
			if H.cfg_is_reserved_name(nm) then
				H.cfg_set_status(L("kez_cfg_st_err_std"))
				return
			end
			local low = H.cfg_key(nm)
			for j = 1, #cs.presets do
				if j ~= idx and H.cfg_key(cs.presets[j].name) == low then
					H.cfg_set_status(L("kez_cfg_st_err_taken"))
					return
				end
			end
			p.name = nm
			p.code = H.cfg_encode(nm, p.snap)
			H.cfg_save_store()
			H.cfg_refresh_dropdown(nm)
			H.cfg_set_status(string.format(L("kez_cfg_st_renamed"), nm))
		end)
	end
	if ui.cfg_delete then
		ui.cfg_delete:SetCallback(function()
			if not H.cfg_load_store() then return end
			local cs = state.cfg_store
			local idx = ui.cfg_preset and ui.cfg_preset:Get() or 0
			if idx <= 0 then
				H.cfg_set_status(L("kez_cfg_st_err_std"))
				return
			end
			local p = cs.presets[idx]
			if not p then
				H.cfg_set_status(L("kez_cfg_st_err_sel"))
				return
			end
			local dname = p.name
			table.remove(cs.presets, idx)
			H.cfg_save_store()
			H.cfg_refresh_dropdown()
			H.cfg_set_status(string.format(L("kez_cfg_st_deleted"), dname))
		end)
	end
	if ui.cfg_reset_std then
		ui.cfg_reset_std:SetCallback(function()
			if not H.cfg_load_store() then return end
			H.cfg_apply_snapshot(H.cfg_ensure_std())
			H.cfg_refresh_dropdown()
			if ui.cfg_name then ui.cfg_name:Set("") end
			if ui.share_code then ui.share_code:Set("") end
			H.cfg_set_status(L("kez_cfg_st_reset"))
		end)
	end
	if ui.share_export then
		ui.share_export:SetCallback(function()
			if not H.cfg_load_store() then return end
			local cs = state.cfg_store
			local idx = ui.cfg_preset and ui.cfg_preset:Get() or 0
			local nm = H.cfg_clean_name(ui.cfg_name and ui.cfg_name:Get() or "")
			if nm == "" and idx > 0 and cs.presets[idx] then
				nm = cs.presets[idx].name
			end
			if nm == "" or H.cfg_is_reserved_name(nm) then
				nm = "MyKez"
			end
			local code = H.cfg_encode(nm, H.cfg_capture_current())
			if ui.share_code then ui.share_code:Set(code) end
			H.cfg_set_status(string.format(L("kez_builder_status_exported"), #code))
		end)
	end
	if ui.share_import then
		ui.share_import:SetCallback(function()
			local raw = tostring(ui.share_code and ui.share_code:Get() or "")
			local trim = raw:gsub("^%s+", ""):gsub("%s+$", "")
			if trim:sub(1, 5) == "KEZ1:" then
				local decoded, count = H.decode_kez_code(trim)
				if decoded and count then
					if not H.cfg_load_store() then return end
					local cur_slots = H.ensure_builder_slots()
					for i = 1, count do
						if decoded[i] then
							cur_slots[i] = decoded[i]
						end
					end
					state.builder_slots = cur_slots
					H.save_builder_slots()
					H.cfg_check_undo()
					H.cfg_set_status(string.format(L("kez_builder_status_imported"), count))
				else
					H.cfg_set_status(L("kez_builder_status_err"))
				end
				return
			end
			local nm, snap, unknown = H.cfg_decode(trim)
			if not nm or not snap then
				H.cfg_set_status(unknown and string.format(L("kez_cfg_st_err_field"), unknown) or L("kez_builder_status_err"))
				return
			end
			if not H.cfg_load_store() then return end
			if H.cfg_is_reserved_name(nm) then nm = "Imported" end
			local code = H.cfg_encode(nm, snap)
			local cs = state.cfg_store
			local used = {}
			for i = 1, #cs.presets do
				used[H.cfg_key(cs.presets[i].name)] = i
			end
			local found = used[H.cfg_key(nm)]
			local function matches(p)
				return p and H.cfg_encode(nm, p.snap) == code
			end
			local copied = found and not matches(cs.presets[found])
			if copied then
				for i = 1, #cs.presets do
					local p = cs.presets[i]
					local seq = tonumber(p.name:match(" %((%d+)%)$"))
					if seq and seq >= 2 and H.cfg_key(p.name) == H.cfg_key(H.cfg_copy_name(nm, seq)) and matches(p) then
						nm, copied = p.name, false
						break
					end
				end
				if copied then
					nm = H.cfg_unique_name(nm, used)
					code = H.cfg_encode(nm, snap)
				end
			elseif found then
				nm = cs.presets[found].name
			end
			if not found or copied then
				cs.presets[#cs.presets + 1] = { name = nm, code = code, snap = snap }
				H.cfg_save_store()
			end
			H.cfg_refresh_dropdown(nm)
			H.cfg_apply_snapshot(snap)
			H.cfg_set_status(string.format(L(copied and "kez_cfg_st_copied" or "kez_cfg_st_loaded"), nm))
		end)
	end
end

local HIGH_THREAT_MODS = {
	modifier_phantom_assassin_coup_de_grace = true,
	modifier_templar_assassin_meld = true,
	modifier_sven_gods_strength = true,
	modifier_ursa_fury_swipes_damage_increase = true,
	modifier_tusk_walrus_punch_crit = true,
	modifier_kunkka_tidebringer = true,
	modifier_earthshaker_enchant_totem = true,
	modifier_juggernaut_blade_dance = true,
	modifier_tiny_tree_grab = true,
	modifier_dawnbreaker_fire_wreath_caster = true,
	modifier_mars_gods_rebuke_crit = true,
	modifier_bounty_hunter_jinada = true,
	modifier_monkey_king_quadruple_tap_bonuses = true,
	modifier_weaver_geminate_attack = true,
	modifier_sniper_headshot = true,
}

local DODGE_PROJ_SPELLS = {
	sven_storm_bolt = { disjoint = true, pierce = false, parryable = false },
	vengefulspirit_magic_missile = { disjoint = true, pierce = false, parryable = false },
	chaos_knight_chaos_bolt = { disjoint = true, pierce = false, parryable = false },
	skeleton_king_hellfire_blast = { disjoint = true, pierce = false, parryable = false },
	alchemist_unstable_concoction_throw = { disjoint = true, pierce = false, parryable = false },
	ogre_magi_fireblast = { disjoint = false, pierce = false, parryable = false },
	sniper_assassinate = { disjoint = true, pierce = true, parryable = false },
	windrunner_shackleshot = { disjoint = true, pierce = false, parryable = false },
	lich_chain_frost = { disjoint = false, pierce = false, parryable = false },
	gyrocopter_homing_missile = { disjoint = false, pierce = false, parryable = false },
	necrolyte_death_pulse = { disjoint = false, pierce = false, parryable = false },
	queenofpain_shadow_strike = { disjoint = true, pierce = false, parryable = false },
	skywrath_mage_concussive_shot = { disjoint = true, pierce = false, parryable = false },
	oracle_fortunes_end = { disjoint = true, pierce = false, parryable = false },
	bounty_hunter_shuriken_toss = { disjoint = true, pierce = false, parryable = false },
	visage_soul_assumption = { disjoint = true, pierce = false, parryable = false },
	phantom_assassin_stifling_dagger = { disjoint = true, pierce = false, parryable = true },
	tusk_snowball = { disjoint = false, pierce = false, parryable = false },
	medusa_mystic_snake = { disjoint = false, pierce = false, parryable = false },
	hoodwink_acorn_shot = { disjoint = true, pierce = false, parryable = true },
	rubick_fade_bolt = { disjoint = true, pierce = false, parryable = false },
}

local DODGE_CAST_SPELLS = {
	axe_berserkers_call = { aoe_rad = 315, radius_key = "radius", pierce = true, self_aoe = true },
	magnataur_reverse_polarity = { aoe_rad = 430, radius_key = "pull_radius", pierce = true, self_aoe = true },
	tidehunter_ravage = { aoe_rad = 1250, radius_key = "radius", self_aoe = true, wave = 725, initial = 250 },
	centaur_hoof_stomp = { aoe_rad = 325, radius_key = "radius", self_aoe = true, windup = 0.50 },
	slardar_slithereen_crush = { aoe_rad = 325, radius_key = "crush_radius", self_aoe = true },
	enigma_black_hole = { rad = 275, aoe_rad = 420, radius_key = "radius", pierce = true, point = true },
	faceless_void_chronosphere = { rad = 500, aoe_rad = 500, radius_key = "radius", pierce = true, point = true },
	sandking_burrowstrike = { rad = 775, aoe_rad = 150, radius_key = "burrow_width" },
	earthshaker_fissure = { rad = 1600, aoe_rad = 225, radius_key = "fissure_radius" },
	lina_light_strike_array = { rad = 700, aoe_rad = 250, radius_key = "light_strike_array_aoe", point = true, delay_key = "light_strike_array_delay_time", delay = 0.50, needs_center = true },
	leshrac_split_earth = { rad = 650, aoe_rad = 210, radius_key = "radius", point = true, delay_key = "delay", delay = 0.35 },
	mars_arena_of_blood = { rad = 400, aoe_rad = 550, radius_key = "radius", point = true, delay_key = "formation_time", delay = 0.10, early = true },
	queenofpain_sonic_wave = { rad = 900, aoe_rad = 450, radius_key = "final_aoe", pierce = true, length_key = "distance", start_width = 100 },
	dark_willow_terrorize = { rad = 1200, aoe_rad = 550, radius_key = "destination_radius", point = true },
	lion_impale = { rad = 650, aoe_rad = 140, radius_key = "width", length_bonus = 275 },
	nyx_assassin_impale = { rad = 750, aoe_rad = 140, radius_key = "width", length_key = "length" },
}

local DODGE_MELEE_CASTS = {
	pudge_dismember = { extra_rad = 80, pierce = true, hits_creeps = true },
	legion_commander_duel = { extra_rad = 70, pierce = true, hits_creeps = false },
	primal_beast_pulverize = { extra_rad = 80, pierce = true, hits_creeps = true },
}

local LINEAR_SPELL_RAD = {
	pudge_meat_hook = 150,
	rattletrap_hookshot = 170,
	mirana_arrow = 160,
	lion_impale = 170,
	nyx_assassin_impale = 170,
	mars_spear = 170,
	jakiro_ice_path = 200,
	invoker_tornado = 250,
	windrunner_shackleshot = 170,
	hoodwink_bushwhack = 170,
	meepo_earthbind = 260,
	magnataur_shockwave = 200,
	windrunner_powershot = 155,
	hoodwink_sharpshooter = 155,
	morphling_waveform = 230,
	drow_ranger_wave_of_silence = 280,
	tusk_ice_shards = 230,
	shadow_demon_shadow_poison = 230,
}

local LINEAR_HERO_FALLBACK = {
	npc_dota_hero_pudge = { name = "pudge_meat_hook", pierce = true },
}

function H.match_proj_spell_name(pname)
	if type(pname) ~= "string" or pname == "" then return nil end
	local lo = pname:lower()
	if lo:find("storm_bolt", 1, true) then return "sven_storm_bolt"
	elseif lo:find("magic_missile", 1, true) then return "vengefulspirit_magic_missile"
	elseif lo:find("chaos_bolt", 1, true) then return "chaos_knight_chaos_bolt"
	elseif lo:find("hellfire_blast", 1, true) then return "skeleton_king_hellfire_blast"
	elseif lo:find("unstable_concoction", 1, true) then return "alchemist_unstable_concoction_throw"
	elseif lo:find("assassinate", 1, true) then return "sniper_assassinate"
	elseif lo:find("shackleshot", 1, true) then return "windrunner_shackleshot"
	elseif lo:find("chain_frost", 1, true) then return "lich_chain_frost"
	elseif lo:find("homing_missile", 1, true) then return "gyrocopter_homing_missile"
	elseif lo:find("death_pulse", 1, true) then return "necrolyte_death_pulse"
	elseif lo:find("shadow_strike", 1, true) then return "queenofpain_shadow_strike"
	elseif lo:find("concussive_shot", 1, true) then return "skywrath_mage_concussive_shot"
	elseif lo:find("fortunes_end", 1, true) then return "oracle_fortunes_end"
	elseif lo:find("shuriken_toss", 1, true) then return "bounty_hunter_shuriken_toss"
	elseif lo:find("soul_assumption", 1, true) then return "visage_soul_assumption"
	elseif lo:find("stifling_dagger", 1, true) then return "phantom_assassin_stifling_dagger"
	elseif lo:find("mystic_snake", 1, true) then return "medusa_mystic_snake"
	elseif lo:find("acorn_shot", 1, true) then return "hoodwink_acorn_shot"
	elseif lo:find("fade_bolt", 1, true) then return "rubick_fade_bolt"
	end
	return nil
end

function H.match_linear_spell_name(pname)
	if not pname or pname == "" then return nil end
	local lo = pname:lower()
	if lo:find("meat_hook", 1, true) or lo:find("meathook", 1, true) or (lo:find("pudge", 1, true) and lo:find("hook", 1, true)) then return "pudge_meat_hook", true
	elseif lo:find("hookshot", 1, true) then return "rattletrap_hookshot", true
	elseif lo:find("powershot", 1, true) or lo:find("power_shot", 1, true) then return "windrunner_powershot", false
	elseif lo:find("sharpshooter", 1, true) then return "hoodwink_sharpshooter", false
	elseif lo:find("morphling_waveform", 1, true) then return "morphling_waveform", false
	elseif lo:find("drow_silence_wave",1,true) then return "drow_ranger_wave_of_silence",false
	elseif lo:find("tusk_ice_shards_projectile",1,true) then return "tusk_ice_shards",false
	elseif lo:find("shadow_demon_shadow_poison_projectile",1,true) then return "shadow_demon_shadow_poison",false
	elseif lo:find("spell_arrow", 1, true) or lo:find("mirana_arrow", 1, true) then return "mirana_arrow", false
	elseif lo:find("lion_spell_impale", 1, true) or lo:find("lion_impale", 1, true) then return "lion_impale", false
	elseif lo:find("nyx_assassin_impale", 1, true) or lo:find("nyx_impale", 1, true) then return "nyx_assassin_impale", false
	elseif lo:find("mars_spear", 1, true) then return "mars_spear", false
	elseif lo:find("ice_path", 1, true) then return "jakiro_ice_path", false
	elseif lo:find("tornado", 1, true) then return "invoker_tornado", false
	elseif lo:find("shackleshot", 1, true) then return "windrunner_shackleshot", false
	elseif lo:find("bushwhack", 1, true) then return "hoodwink_bushwhack", false
	elseif lo:find("earthbind", 1, true) then return "meepo_earthbind", false
	elseif lo:find("shockwave", 1, true) then return "magnataur_shockwave", false
	end
	return nil, false
end

function H.estimate_attack_dmg(src, me)
	local dmg = NPC.GetTrueDamage(src) or 80
	if type(NPC.GetTrueMaximumDamage) == "function" then
		local hi = NPC.GetTrueMaximumDamage(src)
		if hi and hi > dmg then dmg = (dmg + hi) * 0.5 end
	end
	local mult = NPC.GetArmorDamageMultiplier(me) or 0.75
	local est = dmg * mult
	local high = false
	local mods = NPC.GetModifiers(src)
	if mods then
		for i = 1, #mods do
			local mn = Modifier.GetName(mods[i]) or ""
			if HIGH_THREAT_MODS[mn] then
				high = true
				est = est * 1.8
				break
			end
		end
	end
	if not high then
		if NPC.HasModifier(src, "modifier_item_silver_edge_windwalk") then
			high = true
		else
			local gcrit = NPC.GetItem(src, "item_greater_crit", true)
			local crit = (gcrit and (not Item.IsItemEnabled or Item.IsItemEnabled(gcrit))) and gcrit or nil
			if not crit then
				local lcrit = NPC.GetItem(src, "item_lesser_crit", true)
				if lcrit and (not Item.IsItemEnabled or Item.IsItemEnabled(lcrit)) then crit = lcrit end
			end
			if crit then
				local mult_crit = H.positive_special(crit, "crit_multiplier", Ability.GetName(crit) == "item_greater_crit" and 225 or 160)
				local potential = est * mult_crit / 100
				high = potential >= math.min(Entity.GetHealth(me) * 0.9, Entity.GetMaxHealth(me) * (cfg.parry_min_dmg_pct or 18) / 100)
			end
		end
	end
	return est, high
end

local function start_flight(r, data, now, mx, my, sx, sy, speed, hit)
	r.flight_at, r.flight_speed, r.flight_handle = now, speed, data.handle
	r.fx, r.fy, r.last_mx, r.last_my = sx, sy, mx, my
	r.impact_at = hit
	local cap = data.maxImpactTime
	if cap and cap ~= 0 and cap > now then r.flight_limit = cap end
	r.flight_timeout = r.flight_limit or now + math.max(4, (hit - now) * 3 + 1)
end

local function flight_left(dx, dy, speed, vx, vy, distance)
	if distance < 0.001 then return 0 end
	local dot = dx * vx + dy * vy
	local diff = speed * speed - vx * vx - vy * vy
	if diff > speed * speed * 0.01 then return (distance * speed - dot) / diff end
	return distance / math.max(speed * 0.25, speed + dot / distance)
end

local function track_flight(r, now, mx, my)
	local prev, speed = r.flight_at, r.flight_speed
	local dt = now - prev
	if dt <= 0 then return r.impact_at end
	if now >= r.flight_timeout then return math.min(now, r.flight_timeout) end
	local jump = r.guard_blink
	if jump then
		if now > jump.deadline then
			r.guard_blink = nil
		elseif H.dist2d_xy(mx, my, jump.tx, jump.ty) <= math.min(145, jump.dist * 0.42)
			and H.dist2d_xy(mx, my, jump.x, jump.y) >= jump.dist * 0.58 then
			r.guard_at, r.guard_blink = r.impact_at, nil
		end
	end
	if r.sample_at == now then r.guard_at = nil end
	local vx, vy = (mx - r.last_mx) / dt, (my - r.last_my) / dt
	if dt > 0.20 or dt < 0.005 or vx * vx + vy * vy > 2400 * 2400 then vx, vy = 0, 0 end
	if r.sample_at ~= now then
		local dx, dy = r.fx - r.last_mx, r.fy - r.last_my
		local d = math.sqrt(dx * dx + dy * dy)
		local contact = flight_left(dx, dy, speed, vx, vy, d)
		if contact <= dt then return prev + contact end
		local step = speed * dt / d
		r.fx, r.fy = r.fx - dx * step, r.fy - dy * step
	end
	r.flight_at, r.last_mx, r.last_my = now, mx, my
	local dx, dy = r.fx - mx, r.fy - my
	local d = math.sqrt(dx * dx + dy * dy)
	local left = flight_left(dx, dy, speed, vx, vy, d)
	return math.min(r.flight_limit or math.huge, now + math.min(left, d / speed + 0.14))
end

local function sample_flights(me, now, ally)
	if not TargetProjectiles or type(TargetProjectiles.GetAll) ~= "function" then return end
	local list = TargetProjectiles.GetAll()
	if not list then return end
	for i = 1, #list do
		local p = list[i]
		if p.target == me and p.handle ~= nil then
			local records = p.attack and state.incoming or state.dodge_projs
			local r = records[p.handle]
			if not p.attack and ally and ally.flight_handle == p.handle and ally.src == p.source then r = ally end
			if r and r.flight_at and r.src == p.source and p.attack == (r.is_ranged == true) and now > r.flight_at then
				if p.evaded then
					r.flight_timeout = now
				else
					if p.dodgeable == false then r.disjoint, r.response = false, nil end
					local cap = p.max_impact_time
					if cap and cap ~= 0 and cap > now then
						r.flight_limit = math.min(cap, r.flight_limit or math.huge)
						r.flight_timeout = r.flight_limit
					end
					local pos = p.current_position
					if pos and pos.x and pos.y and (pos.x ~= r.sample_x or pos.y ~= r.sample_y) then
						r.sample_x, r.sample_y = pos.x, pos.y
						r.fx, r.fy, r.sample_at = pos.x, pos.y, now
						if p.speed and p.speed > 50 then r.flight_speed = p.speed end
					end
				end
			end
		end
	end
end

local function check_projectile_parry(me, key, rec, now)
	local p, orders = rec.parry_probe, state.orders
	local tc, ext = state.tick_cache, orders.external
	local ab = p.ab
	local confirmed = H.is_parrying(me) or H.is_ab_in_phase(ab) or (Ability.GetCooldown(ab) or 0) > 0.05
		or (p.cost > 0 and p.mana - (NPC.GetMana(me) or p.mana) >= p.cost * 0.8)
	if confirmed or now < p.at or now >= rec.impact_at or not Entity.IsAbility(ab)
		or state.ab.parry ~= ab or NPC.GetAbility(me, "kez_shodo_sai") ~= ab then
		if now >= p.at then rec.parry_probe = nil end
		return
	end
	if not cfg.auto_dodge or not H.allow_auto_parry() or not state.parry_own or state.parry_external
		or state.parry_kind ~= "proj" or state.parry_started_at ~= p.at
		or (tc.parry_cancel_at or -1) >= p.at or (rec.response and rec.response ~= p.response)
		or (ext and (ext.at or -1) >= p.at) or state.active_mode == "ESCAPE"
		or H.is_self_channeling_or_tp(me) then
		rec.parry_probe = nil
		return
	end
	local ui_interrupted = R.vis_press or Input.IsInputCaptured() or Menu.Opened()
		or (type(Input.IsPopupOpen) == "function" and Input.IsPopupOpen())
	local serial_changed = p.serial ~= orders.serial
	if now < p.verify then
		if ui_interrupted then
			rec.parryable = false
		end
		return
	end
	rec.parry_probe = nil
	if ui_interrupted then
		rec.parryable = false
		H.defense_log(now, "CHECK", rec.ab_name, "E_ui_cancel", rec.impact_at - now)
		return
	end
	state.dodge_handled["proj_" .. tostring(key)] = nil
	if orders.sent[ab] == p.lock then orders.sent[ab] = nil end
	if orders.sent_name["kez_shodo_sai"] == p.lock then orders.sent_name["kez_shodo_sai"] = nil end
	if p.grace and state.dodge_save_grace_until == p.grace then state.dodge_save_grace_until = p.previous_grace end
	local reset = state.reset_probe
	if reset and reset.ab == ab and reset.started == p.at and not reset.confirmed then state.reset_probe = nil end
	state.parry_own, state.parry_src, state.parry_kind, state.parry_expected_at = false, nil, nil, 0
	if serial_changed then
		H.defense_log(now, "CHECK", rec.ab_name, "E_serial_retry", rec.impact_at - now)
	else
		H.defense_log(now, "CHECK", rec.ab_name, "E_unconfirmed", rec.impact_at - now)
	end
end

function H.refresh_tracking_etas(me, now)
	local ally = state.tick_cache.ally_cleanse
	if ally and (ally.me ~= me or now < ally.at or (not ally.flight_at and now > ally.hit + 0.06)) then
		ally, state.tick_cache.ally_cleanse = nil, nil
	end
	local ranged = false
	for _, r in pairs(state.incoming) do
		if r.flight_at then ranged = true break end
	end
	if not ranged and not next(state.dodge_projs) and not (ally and ally.flight_at) then return end
	local mx, my = H.unit_xy(me)
	if not mx then return end
	sample_flights(me, now, ally)
	for i = 1, 2 do
		local records = i == 1 and state.dodge_projs or state.incoming
		for key, r in pairs(records) do
			if r.flight_at then
				local hit = track_flight(r, now, mx, my)
				if state.parry_own and state.parry_kind == (i == 1 and "proj" or "ranged")
					and state.parry_src == r.src and math.abs((state.parry_expected_at or 0) - r.impact_at) < 0.002 then
					state.parry_expected_at = hit
				end
				r.impact_at = hit
				if r.parry_swap and not r.parry_attempts and not r.manual_takeover and
					(r.parry_swap <= (state.tick_cache.parry_cancel_at or -1) or R.vis_press or Input.IsInputCaptured()
						or Menu.Opened() or (type(Input.IsPopupOpen) == "function" and Input.IsPopupOpen())) then
					r.manual_takeover, r.parryable = true, false
					H.defense_log(now, "SKIP", r.ab_name, "manual_after_D", hit - now)
				end
				if r.manual_takeover then state.dodge_handled["proj_" .. tostring(key)] = hit + 0.18 end
				if r.parry_probe then check_projectile_parry(me, key, r, now) end
				if hit <= now or now < r.created_at then records[key] = nil end
			end
		end
	end
	if ally and ally.flight_at then
		ally.hit = track_flight(ally, now, mx, my)
		ally.impact_at = ally.hit
		if ally.hit <= now then ally.flight_at = nil end
	end
end

function H.on_projectile_attack(data)
	if not state.is_hero_active or not data then return end
	local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
	if not me or not Entity.IsAlive(me) then return end
	if data.target ~= me then return end
	local src = data.source
	if not src or not Entity.IsEntity(src) or not Entity.IsHero(src) then return end
	if NPC.IsIllusion(src) then return end
	local friendly = Entity.GetTeamNum(src) == Entity.GetTeamNum(me)
	if friendly and (data.isAttack or not data.ability or not Entity.IsAbility(data.ability)
		or Ability.GetName(data.ability) ~= "oracle_fortunes_end" or (data.moveSpeed or 0) <= 50) then return end
	local now = GameRules.GetGameTime()
	local existing = data.isAttack and data.handle and state.incoming[data.handle]
	if existing and existing.src == src and now >= existing.created_at and now < existing.impact_at
		and (not data.launch_tick or existing.launch_tick == data.launch_tick) then return end
	local mx, my = H.unit_xy(me)
	local sx, sy, sz = H.unit_xy(src)
	if not mx or not my or not sx or not sy then return end
	local spd = data.moveSpeed or 0
	if spd <= 50 then spd = (data.original_move_speed or 0) > 50 and data.original_move_speed or 900 end
	local dist = H.dist2d_xy(mx, my, sx, sy)
	local impact_at = now + (dist / spd)
	if data.maxImpactTime and data.maxImpactTime ~= 0 then
		if data.maxImpactTime <= now then return end
		impact_at = math.min(impact_at, data.maxImpactTime)
	end
	if friendly then
		local rec = { me = me, at = now, hit = impact_at, src = src }
		start_flight(rec, data, now, mx, my, sx, sy, spd, impact_at)
		state.tick_cache.ally_cleanse = rec
		return
	end
	if data.isAttack == true then
		local dmg_est, high = H.estimate_attack_dmg(src, me)
		local ikey = data.handle or (tostring(src) .. "_" .. tostring(math.floor(now * 1000)) .. "_" .. tostring(math.floor(impact_at * 1000)))
		local rec = { launch_tick = data.launch_tick, disjoint = data.dodgeable ~= false }
		state.incoming[ikey] = rec
		rec.src = src
		rec.is_ranged = true
		start_flight(rec, data, now, mx, my, sx, sy, spd, impact_at)
		rec.created_at = now
		rec.dmg_est = dmg_est
		rec.high = high
		rec.sx, rec.sy, rec.sz = sx, sy, sz
		return
	end
	if not cfg.auto_dodge then
		state.tick_cache.cleanse_unknown_until = math.max(state.tick_cache.cleanse_unknown_until or 0, impact_at)
		return
	end
	local ab_name = nil
	if data.ability and Entity.IsAbility(data.ability) and type(Ability.GetName) == "function" then
		ab_name = Ability.GetName(data.ability)
	end
	if not ab_name or not DODGE_PROJ_SPELLS[ab_name] then
		ab_name = H.match_proj_spell_name(data.fullName) or H.match_proj_spell_name(data.name)
	end
	local spec = ab_name and DODGE_PROJ_SPELLS[ab_name] or nil
	if not spec then
		state.tick_cache.cleanse_unknown_until = math.max(state.tick_cache.cleanse_unknown_until or 0, impact_at)
		return
	end
	local pkey = data.handle or (tostring(src) .. "_" .. ab_name .. "_" .. tostring(now))
	local rec = state.dodge_projs[pkey]
	if rec and rec.src == src and rec.ab_name == ab_name and (rec.created_at == now or (now < rec.impact_at and (not data.launch_tick or rec.launch_tick == data.launch_tick))) then return end
	state.dodge_handled["proj_" .. tostring(pkey)] = nil
	rec = { created_at = now, launch_tick = data.launch_tick }
	state.dodge_projs[pkey] = rec
	rec.src = src
	rec.ab_name = ab_name
	start_flight(rec, data, now, mx, my, sx, sy, spd, impact_at)
	rec.disjoint = spec.disjoint == true and data.dodgeable ~= false
	rec.pierce = spec.pierce == true
	rec.parryable = spec.parryable == true
	rec.sx = sx
	rec.sy = sy
end

function H.dodge_clear_pending(key)
	local pending = state.dodge_pending and state.dodge_pending[key]
	if not pending then return end
	state.dodge_pending[key] = nil
	for _, other in pairs(state.dodge_pending) do
		if other.previous == pending.hold then other.previous = pending.previous end
	end
	if pending.hold == state.dodge_move_until then
		state.dodge_move_until = pending.previous
		for _, other in pairs(state.dodge_pending) do
			state.dodge_move_until = math.max(state.dodge_move_until or 0, other.hold or 0)
		end
	end
end

function H.dodge_interrupt_walk(now)
	local check_at = now + H.get_ping() + 0.075
	for _, step in pairs(state.dodge_pending or {}) do
		if step.walk and now < step.hold then
			step.verify_at = check_at
			step.interrupted = true
		end
	end
end

function H.dodge_note_disjoint(kind, ab, now, mx, my, dest, turn)
	if not next(state.dodge_projs) and not next(state.incoming) then return end
	local ping = H.get_ping()
	local cast = kind == "veil" and (Ability.GetCastPoint(ab, true) or 0.30) or 0
	local expected = now + (turn or 0) + ping
	local probe = { kind = kind, ab = ab, verify = expected + 0.055, deadline = expected + cast + 0.16 }
	if dest then
		probe.x, probe.y, probe.tx, probe.ty = mx, my, dest.x, dest.y
		probe.dist = H.dist2d_xy(mx, my, dest.x, dest.y)
	elseif kind == "veil" then
		probe.finish = expected + cast
	end
	for _, rec in pairs(state.dodge_projs) do
		if rec.disjoint and rec.impact_at > now then
			rec.response = probe
			if kind == "blink" then rec.tried_blink = true end
		elseif kind == "blink" and dest and rec.impact_at > now then
			rec.guard_blink = probe
		end
	end
	for _, rec in pairs(state.incoming) do
		if rec.is_ranged and rec.disjoint and rec.impact_at > now then rec.response = probe end
	end
	return probe
end

local function recent_veil(now)
	local v = state.ab.veil
	local at = v and state.orders.last_notarget_at[v]
	if at and now >= at and now - at <= 0.7 and at > (state.tick_cache.parry_cancel_at or -1)
		and Entity.IsAbility(v) then return at end
end

function H.dodge_check_disjoint(me, rec, now, ping, mx, my, invisible, revealed)
	local probe = rec.response
	if not probe and rec.disjoint and not revealed then
		local veil = state.ab.veil
		local cast_at = recent_veil(now)
		if cast_at then
			local finish = cast_at + ping + (Ability.GetCastPoint(veil, true) or 0.30)
			local verify = cast_at + ping + 0.055
			if finish < rec.impact_at and now < finish and (H.is_ab_in_phase(veil)
				or (now < verify and state.orders.last_ab == veil)) then
				probe = { kind = "veil", ab = veil, finish = finish, verify = verify, deadline = finish + 0.16 }
				rec.response = probe
			end
		end
	end
	if not probe then return false, false end
	if probe.manual_done ~= nil then
		rec.response = nil
		return probe.manual_done, false
	end
	local ab = probe.ab
	local wait = now < probe.verify
	if now > probe.deadline then
		rec.response = nil
		return false, false
	end
	if probe.kind == "blink" then
		local landed = H.dist2d_xy(mx, my, probe.tx, probe.ty) <= math.min(145, probe.dist * 0.42)
		if landed and H.dist2d_xy(mx, my, probe.x, probe.y) >= probe.dist * 0.58 then return true end
	elseif probe.kind == "veil" then
		if invisible and not revealed then return true end
		if revealed or state.ab.veil ~= ab or not Entity.IsAbility(ab) then
			rec.response = nil
			return false, false
		end
		if (Ability.GetCooldown(ab) or 0) > 0.05 then return true end
		if H.is_ab_in_phase(ab) then
			probe.started = true
			return false, now < probe.finish + 0.055
		elseif probe.started and now + 0.05 >= probe.finish and now < probe.finish + 0.055 then
			return false, true
		elseif probe.started or not wait then
			rec.response = nil
			return false, false
		end
	elseif NPC.GetItem(me, "item_manta", true) ~= ab or not Entity.IsAbility(ab) then
		rec.response = nil
		return false, false
	elseif (Ability.GetCooldown(ab) or 0) > 0.05 then
		return true
	end
	return false, wait and now < rec.impact_at - ping - 0.055
end

function H.dodge_forget_linear(key)
	local tkey = "lin_" .. tostring(key)
	local line=state.dodge_linear[key]
	if line and line.ab_name=="invoker_tornado" and not line.tornado_try and not line.defended then
		H.defense_log(GameRules.GetGameTime(),"SKIP","invoker_tornado",line.defense_reason or "no_contact_or_blocked")
	end
	H.dodge_clear_pending(tkey)
	state.dodge_linear[key] = nil
	state.dodge_handled[tkey] = nil
	if state.dodger_yield and state.dodger_yield.key == tkey then state.dodger_yield = nil end
end

function H.dodge_travel_time(lp, distance)
	local a = lp.accel
	if not a then return distance / lp.spd end
	if distance > lp.accel_dist then
		if lp.end_spd <= 0 then return math.huge end
		return lp.accel_t + (distance - lp.accel_dist) / lp.end_spd
	end
	return 2 * distance / (lp.spd + math.sqrt(math.max(0, lp.spd * lp.spd + 2 * a * distance)))
end

function H.dodge_linear_contact(lp, mx, my, now, min_time, max_time)
	local dt = now - (lp.observed_start or lp.created_at)
	local spd = lp.spd
	if dt < 0 or spd < 100 then return end
	local nx, ny = lp.vx / spd, lp.vy / spd
	local along = (mx - lp.ox) * nx + (my - lp.oy) * ny
	if along <= 0 or along > lp.max_dist + 80 then return end
	local rem = H.dodge_travel_time(lp, along) - dt
	if rem < min_time or rem > max_time then return end
	local offset = (my - lp.oy) * nx - (mx - lp.ox) * ny
	if math.abs(offset) >= (lp.line_radius or LINEAR_SPELL_RAD[lp.ab_name] or 165) then return end
	local travel = dt * spd
	if lp.accel then
		local t = math.min(dt, lp.accel_t)
		travel = spd * t + 0.5 * lp.accel * t * t + math.max(0, dt - t) * lp.end_spd
		spd = spd + lp.accel * t
	end
	return rem, offset, lp.ox + nx * travel, lp.oy + ny * travel, lp.ox + nx * along, lp.oy + ny * along, spd
end

function H.dodge_same_hook(lp, src, x, y, nx, ny, now)
	if not lp or lp.ab_name ~= "pudge_meat_hook" or (lp.src and src and lp.src ~= src) then return false end
	if now < lp.created_at or now - lp.created_at > 0.35 then return false end
	if (nx * lp.vx + ny * lp.vy) / lp.spd < 0.98 then return false end
	local dt = now - lp.created_at
	return H.dist2d_xy(lp.ox, lp.oy, x, y) <= 120 or H.dist2d_xy(lp.ox + lp.vx * dt, lp.oy + lp.vy * dt, x, y) <= 160
end

do
	local aliases = {
		morphling_crown_waveform="morphling_waveform", morphling_dark_carnival_waveform="morphling_waveform",
		mars_ti9_immortal_spear="mars_spear", mars_ti9_immortal_crimson_spear="mars_spear",
		magnataur_shockanvil="magnataur_shockwave", lion_spell_impale_ti9="lion_impale",
		nyx_monster_impale="nyx_assassin_impale", nyx_assassin_impale_ti6="nyx_assassin_impale",
		nyx_assassin_impale_ti6_gold="nyx_assassin_impale", nyx_assassin_impale_ti6_witness="nyx_assassin_impale",
		clockwerk_ti10_immortal_hookshot="rattletrap_hookshot",
		windranger_arcana_spell_powershot="windrunner_powershot", windranger_arcana_spell_powershot_v2="windrunner_powershot",
		windrunner_spell_powershot_rainmaker="windrunner_powershot", windrunner_spell_powershot_sparrowhawk="windrunner_powershot",
		windrunner_spell_powershot_ti6="windrunner_powershot", windrunner_spell_powershot_rubick="windrunner_powershot",
		wr_zinogre_powershot="windrunner_powershot", tusk_ice_shards_projectile_stout="tusk_ice_shards_projectile",
		sd_ti7_shadow_poison_proj="shadow_demon_shadow_poison_projectile", sd_ti7_golden_shadow_poison_proj="shadow_demon_shadow_poison_projectile",
	}
	for _,suffix in ipairs({"","_crimson","_blossom"}) do
		aliases["hoodwink_2022_immortal_sharpshooter"..suffix]="hoodwink_sharpshooter"
		aliases["hoodwink_2022_immortal_sharpshooter_projectile"..suffix]="hoodwink_sharpshooter"
	end
	local shapes = {
		drow_ranger_wave_of_silence = { "drow_ranger", "wave_width", 250, 2000, drow_silence_wave=true },
		tusk_ice_shards = { "tusk", "shard_width", 200, 1200, tusk_ice_shards_projectile=true },
		shadow_demon_shadow_poison = { "shadow_demon", "radius", 200, 1200, shadow_demon_shadow_poison_projectile=true },
		windrunner_powershot = { "windrunner", "arrow_width", 125, 3000, windrunner_powershot=true, windrunner_spell_powershot=true, windrunner_power_shot=true },
		hoodwink_sharpshooter = { "hoodwink", "arrow_width", 125, 2200, hoodwink_sharpshooter=true, hoodwink_sharpshooter_projectile=true, hoodwink_sharpshooter_arrow=true },
		morphling_waveform = { "morphling", "width", 200, 1250, morphling_waveform=true, morphling_waveform_projectile=true },
		lion_impale = { "lion", "width", 140, 2800, lion_impale=true, lion_spell_impale=true },
		nyx_assassin_impale = { "nyx_assassin", "width", 140, 1600, nyx_assassin_impale=true, nyx_impale=true },
		mars_spear = { "mars", "spear_width", 125, 1400, mars_spear=true, mars_spear_projectile=true },
		magnataur_shockwave = { "magnataur", "shock_width", 200, 1200, magnataur_shockwave=true, magnus_shockwave=true },
		rattletrap_hookshot = { "rattletrap", "stun_radius", 175, 0, rattletrap_hookshot=true, rattletrap_hookshot_projectile=true },
	}
	function H.dodge_file(name)
		local f = type(name) == "string" and name:lower():match("([^/\\]+)$")
		if f then
			f = f:gsub("%.vpcf_c$", ""):gsub("%.vpcf$", "")
			return aliases[f] or f
		end
	end
	function H.line_aoe_bonus(src)
		return (NPC.GetItem(src, "item_shivas_guard", true) or NPC.GetItem(src, "item_gungir", true)) and 60
			or NPC.GetItem(src, "item_chasm_stone", true) and 40 or 0
	end
	function H.line_shape(me, rec, name)
		local spec = shapes[rec.ab_name]
		if not spec or rec.accel or not spec[H.dodge_file(name)]
			or (spec[4] > 0 and math.abs(rec.spd - spec[4]) > 50
				and not (rec.ab_name=="hoodwink_sharpshooter" and math.abs(rec.spd-2750)<=50))
			or not H.is_valid_enemy_hero(rec.src, Entity.GetTeamNum(me), false) then return end
		local spell = NPC.GetAbility(rec.src, rec.ab_name)
		local unit = NPC.GetUnitName(rec.src)
		if unit ~= "npc_dota_hero_" .. spec[1] and not (unit=="npc_dota_hero_rubick" and spell and Entity.IsAbility(spell)
			and Ability.GetName(spell)==rec.ab_name and (Ability.GetLevel(spell) or 0)>0 and not Ability.IsHidden(spell)) then return end
		local width = H.positive_special(spell, spec[2], spec[3])
		if width < spec[3] * 0.6 or width > spec[3] + 130 then return end
		rec.front_radius = width
		rec.outer_radius = math.max(width, spec[3] + H.line_aoe_bonus(rec.src))
		local hull = math.max(24, type(NPC.GetHullRadius) == "function" and NPC.GetHullRadius(me) or 0)
		rec.line_radius = math.max(LINEAR_SPELL_RAD[rec.ab_name], rec.outer_radius + hull)
	end
	local function clearance(px, py, vx, vy, span)
		local s = vx * vx + vy * vy
		local t = s > 1 and math.max(0, math.min(span, -(px * vx + py * vy) / s)) or 0
		local x, y = px + t * vx, py + t * vy
		return x * x + y * y
	end
	function H.line_clear(thr, x, y, start, vx, vy, duration, pad)
		if not thr.collision then return nil end
		local r = thr.collision + pad
		local px, py = x - thr.sx, y - thr.sy
		if start > 0 and clearance(px, py, -thr.vx, -thr.vy, start) <= r * r then return false end
		px, py = px - start * thr.vx, py - start * thr.vy
		local rvx, rvy = vx - thr.vx, vy - thr.vy
		if clearance(px, py, rvx, rvy, duration) <= r * r then return false end
		return clearance(px + duration * rvx, py + duration * rvy, -thr.vx, -thr.vy, 2) > r * r
	end
	function H.crossing_line(thr, now, mx, my, start, vx, vy, span)
		for key, line in pairs(state.dodge_linear) do
			if key ~= thr.lin_key and now < line.expires_at and line.spd > 0 then
				local elapsed = now - (line.observed_start or line.created_at)
				local ox, oy = line.ox + elapsed * line.vx, line.oy + elapsed * line.vy
				local radius = (line.tornado_outer or line.outer_radius or line.front_radius or
					LINEAR_SPELL_RAD[line.ab_name] or 165) + 35
				if line.accel then
					for j=0,4 do
						local t = span * j / 4
						if H.dodge_linear_contact(line, mx + t*vx, my + t*vy, now, start + t - 0.18, start + t + 0.18) then return true end
					end
				else
					local px, py = mx-ox-start*line.vx, my-oy-start*line.vy
					if clearance(mx-ox,my-oy,-line.vx,-line.vy,start) < radius*radius
						or clearance(px,py,vx-line.vx,vy-line.vy,span) < radius*radius then return true end
				end
			end
		end
		return false
	end
	function H.line_motion(me, now, mx, my)
		local tc = state.tick_cache
		local m = tc.line_motion
		if not m or now < m.t or now - m.t > 0.14 then
			m = { x=mx, y=my, t=now }
			tc.line_motion = m
		elseif now - m.t > 0.009 then
			local vx, vy = (mx - m.x) / (now - m.t), (my - m.y) / (now - m.t)
			local spd = math.sqrt(vx * vx + vy * vy)
			local ms = NPC.GetMoveSpeed(me) or 0
			local stable = m.dx and m.dx * vx + m.dy * vy >= 0.94 * (m.speed or 0) * spd
			m.vx, m.vy = nil, nil
			if stable and spd >= 50 and spd <= ms * 1.16 and (m.speed or 0) > 40 and m.speed <= ms * 1.16
				and NPC.IsRunning(me) and not (type(NPC.IsTurning) == "function" and NPC.IsTurning(me)) then
				local k = math.min(ms, spd, m.speed) / spd
				m.vx, m.vy = vx * k, vy * k
			end
			m.dx, m.dy, m.speed, m.t, m.x, m.y = vx, vy, spd, now, mx, my
		end
		return m
	end
	function H.sync_lines(now)
		local tc = state.tick_cache
		if tc.lines_at == now or not LinearProjectiles or type(LinearProjectiles.GetAll) ~= "function" then return end
		tc.lines_at = now
		local list = LinearProjectiles.GetAll()
		if type(list) ~= "table" then return end
		for _, raw in pairs(list) do
			local rec = raw.handle and state.dodge_linear[raw.handle]
			if rec and not rec.accel and rec.front_radius and raw.position and raw.velocity
				and (not raw.source or raw.source == rec.src)
				and math.abs(raw.velocity.x - rec.vx) < 12 and math.abs(raw.velocity.y - rec.vy) < 12 then
				local dx, dy = raw.position.x - rec.ox, raw.position.y - rec.oy
				local t = (dx * rec.vx + dy * rec.vy) / (rec.spd * rec.spd)
				if t > 0.005 and math.abs(dx * rec.vy - dy * rec.vx) < 20 * rec.spd
					and t <= rec.max_dist / rec.spd and math.abs(now - rec.created_at - t) < 0.18
					and (not rec.measured or t > rec.measured + 0.003) then
					rec.measured, rec.observed_start = t, now - t
				end
			end
		end
	end
end

function H.clock_threat(me,lp,rx,ry,mx,my,offset,now)
	if lp.ab_name~="rattletrap_hookshot" or not lp.front_radius then return true end
	local hull=math.max(24,type(NPC.GetHullRadius)=="function" and NPC.GetHullRadius(me) or 0)
	if math.abs(offset)<=125+hull or NPC.IsRunning(me) then return true end
	if not NPCs or not NPCs.InRadius or not Enum.TeamType.TEAM_BOTH then return true end
	if lp.clock_at and now-lp.clock_at<0.062 then return lp.clock_near end
	local nx,ny=lp.vx/lp.spd,lp.vy/lp.spd
	local projection=(mx-lp.ox)*nx+(my-lp.oy)*ny
	local front=(rx-lp.ox)*nx+(ry-lp.oy)*ny
	local from=math.max(0,math.max(front-170,projection-300))
	local to=lp.max_dist+90
	local mid=(from+to)/2
	local pos=Vector(lp.ox+mid*nx,lp.oy+mid*ny,0)
	local function can_latch(list)
		for i=1,list and #list or 0 do
			local u=list[i]
			if u~=me and u~=lp.src and Entity.IsEntity(u) and Entity.IsAlive(u)
				and not NPC.HasState(u,Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
				and not (NPC.IsTower and NPC.IsTower(u)) then
				local x,y=H.unit_xy(u)
				if x and y then
					local along,side=(x-lp.ox)*nx+(y-lp.oy)*ny, math.abs((y-lp.oy)*nx-(x-lp.ox)*ny)
					local pad=NPC.IsRunning(u) and math.min(200,(NPC.GetMoveSpeed(u) or 300)*math.max(0,along-front)/lp.spd) or 0
					if along>=from-pad and along<=to+pad and side<=(lp.outer_radius or 175)+48+pad then return true end
				end
			end
		end
		return false
	end
	local radius,team=(to-from)/2+435, Entity.GetTeamNum(me)
	lp.clock_at=now
	lp.clock_near=can_latch(Heroes.InRadius(pos,radius,team,Enum.TeamType.TEAM_BOTH,false,true))
		or can_latch(NPCs.InRadius(pos,radius,team,Enum.TeamType.TEAM_BOTH,false,true))
	return lp.clock_near
end

local THROUGH_WAVES = {
	invoker_tornado = true, drow_ranger_wave_of_silence = true, shadow_demon_shadow_poison = true,
	magnataur_shockwave = true, morphling_waveform = true, tusk_ice_shards = true,
	windrunner_powershot = true, hoodwink_sharpshooter = true,
}

function H.dodge_line_front(me, line, rem, offset, ping)
	local r, d = line.front_radius, math.abs(offset)
	local drift = NPC.IsRunning(me) and (NPC.GetMoveSpeed(me) or 0) * ping or 0
	local hull = math.max(24, type(NPC.GetHullRadius) == "function" and NPC.GetHullRadius(me) or 0)
	local outer = (line.tornado_outer or line.outer_radius or r) + hull + drift
	if d >= outer then
		if drift > 0 then return end
		return 0, 0
	end
	local half = math.sqrt(outer * outer - d * d) / line.spd
	if drift >= r then
		return rem - half, rem, THROUGH_WAVES[line.ab_name] and rem + half or nil
	end
	return rem - half, rem - math.sqrt(math.max(0, (r - drift) ^ 2 - d * d)) / line.spd,
		THROUGH_WAVES[line.ab_name] and rem + half or nil
end

function H.on_linear_proj_create(data)
	if not state.is_hero_active or not cfg.auto_dodge or not data then return end
	if data.handle and state.dodge_linear[data.handle] then H.dodge_forget_linear(data.handle) end
	if not data.origin or not data.velocity then return end
	local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
	if not me or not Entity.IsAlive(me) then return end
	if data.source and Entity.IsEntity(data.source) and Entity.GetTeamNum(data.source) == Entity.GetTeamNum(me) then return end
	local vx, vy = data.velocity.x or 0, data.velocity.y or 0
	local spd = math.sqrt(vx * vx + vy * vy)
	if not (spd >= 100 and spd <= 15000) then return end
	local fn = type(data.fullName) == "string" and data.fullName or ""
	local nm = type(data.name) == "string" and data.name or ""
	local raw_nm = (fn ~= "" and nm ~= "") and (fn .. " " .. nm) or (fn ~= "" and fn or nm)
	local raw_lo = raw_nm:lower()
	if raw_lo:find("rocket_flare", 1, true) or raw_lo:find("flare", 1, true) or raw_lo:find("boomerang", 1, true) then
		return
	end
	local file = H.dodge_file(fn ~= "" and fn or nm)
	local ab_name, pierce = H.match_linear_spell_name(file)
	if not ab_name then ab_name,pierce=H.match_linear_spell_name(raw_nm) end
	if ab_name == "invoker_tornado" then
		local file = H.dodge_file(fn ~= "" and fn or nm)
		if file ~= "invoker_tornado" and file ~= "invoker_tornado_ti6" then return end
	end
	if not ab_name and data.source and Entity.IsEntity(data.source) and Entity.IsHero(data.source) and not NPC.IsIllusion(data.source) and spd >= 1100 then
		local fb = LINEAR_HERO_FALLBACK[NPC.GetUnitName(data.source) or ""]
		if fb then
			ab_name = fb.name
			pierce = fb.pierce
		end
	end
	if not ab_name then return end
	local max_dist = data.distance
	if type(max_dist) ~= "number" or not (max_dist > 50 and max_dist <= 12000) then
		max_dist = (ab_name == "mirana_arrow" or ab_name == "windrunner_powershot" or ab_name == "hoodwink_sharpshooter"
			or ab_name=="rattletrap_hookshot") and 3000 or ab_name == "invoker_tornado" and 3900
			or ab_name=="lion_impale" and 1525 or ab_name=="shadow_demon_shadow_poison" and 1500
			or ab_name=="drow_ranger_wave_of_silence" and 900 or 1400
	end
	local now = GameRules.GetGameTime()
	local key = data.handle or (tostring(data.source) .. "_" .. ab_name .. "_" .. tostring(now))
	local rec = {}
	local accel = data.acceleration
	if accel then
		local ax, ay = accel.x or 0, accel.y or 0
		local a = (vx * ax + vy * ay) / spd
		local lateral = math.abs(vx * ay - vy * ax) / spd
		if lateral < 1 and math.abs(a) <= 20000 and math.abs(a) > 0.01 then
			local cap = data.maxSpeed
			if type(cap) ~= "number" or not (cap > 0 and cap <= 15000) then cap = 15000 end
			rec.accel = a
			rec.end_spd = a < 0 and 0 or math.max(cap, spd)
			rec.accel_t = (rec.end_spd - spd) / a
			rec.accel_dist = (spd + rec.end_spd) * rec.accel_t * 0.5
			if a < 0 then max_dist = math.min(max_dist, rec.accel_dist) end
		end
	end
	if ab_name == "pudge_meat_hook" then
		for old_key, old in pairs(state.dodge_linear) do
			if old.synthetic and H.dodge_same_hook(old, data.source, data.origin.x, data.origin.y, vx / spd, vy / spd, now) then
				local old_id = "lin_" .. tostring(old_key)
				local new_id = "lin_" .. tostring(key)
				state.dodge_handled[new_id] = state.dodge_handled[old_id]
				if state.dodge_pending and state.dodge_pending[old_id] then
					state.dodge_pending[new_id] = state.dodge_pending[old_id]
					state.dodge_pending[old_id] = nil
				end
				if state.dodger_yield and state.dodger_yield.key == old_id then
					state.dodger_yield.key = new_id
					state.dodger_yield.lin_key = key
				end
				H.dodge_forget_linear(old_key)
			end
		end
	end
	state.dodge_linear[key] = rec
	rec.handle = data.handle
	if (ab_name == "mirana_arrow" or ab_name == "pudge_meat_hook") and rec.handle
		and (not accel or ((accel.x or 0) == 0 and (accel.y or 0) == 0))
		and H.is_valid_enemy_hero(data.source, Entity.GetTeamNum(me), false)
		and NPC.GetUnitName(data.source) == (ab_name == "mirana_arrow" and "npc_dota_hero_mirana" or "npc_dota_hero_pudge") then
		local file = (fn ~= "" and fn or nm):lower():match("([^/]+)$")
		if file then file = file:gsub("%.vpcf_c$", ""):gsub("%.vpcf$", "") end
		local key = ab_name == "mirana_arrow" and (file == "mirana_arrow" or file == "mirana_spell_arrow") and "arrow_width"
			or ab_name == "pudge_meat_hook" and (file == "pudge_meat_hook" or file == "pudge_meathook") and "hook_width"
		local spell = key and NPC.GetAbility(data.source, ab_name)
		local width = spell and Entity.IsAbility(spell) and Ability.GetLevelSpecialValueFor(spell, key, -1)
		if type(width) == "number" and width > 0 and width <= LINEAR_SPELL_RAD[ab_name] then rec.front_radius = width end
	end
	rec.src = data.source
	rec.ab_name = ab_name
	rec.pierce = pierce == true
	rec.ox = data.origin.x
	rec.oy = data.origin.y
	rec.vx = vx
	rec.vy = vy
	rec.spd = spd
	rec.max_dist = max_dist
	rec.created_at = now
	H.line_shape(me, rec, fn ~= "" and fn or nm)
	if ab_name == "invoker_tornado" and (not accel or ((accel.x or 0) == 0 and (accel.y or 0) == 0)) then
		H.note_tornado(rec, data.source, fn, nm)
		if rec.tornado_main then H.tornado_front(me, rec) end
		H.defense_log(now,"SEEN","invoker_tornado",rec.tornado_estimated and "base_radius" or rec.front_radius and "front" or "unconfirmed")
	end
	if (ab_name == "windrunner_powershot" or ab_name == "hoodwink_sharpshooter" or ab_name == "morphling_waveform"
		or ab_name=="drow_ranger_wave_of_silence" or ab_name=="tusk_ice_shards" or ab_name=="shadow_demon_shadow_poison")
		and not rec.front_radius then state.dodge_linear[key]=nil return end
	local ttl = H.dodge_travel_time(rec, max_dist + 120)
	if rec.end_spd == 0 then ttl = math.min(rec.accel_t + 0.1, ttl) end
	rec.expires_at = now + math.min(10, ttl)
end

function H.on_linear_proj_destroy(data)
	if not data or not data.handle then return end
	H.dodge_forget_linear(data.handle)
end

function H.on_dodge_particle_create(data)
	if not state.is_hero_active or not cfg.auto_dodge or not data or data.index == nil then return end
	local fn = type(data.fullName) == "string" and data.fullName or nil
	local nm = type(data.name) == "string" and data.name or nil
	local cand = nil
	if fn and (fn:find("hook", 1, true) or fn:find("Hook", 1, true)) then
		cand = fn
	elseif nm and (nm:find("hook", 1, true) or nm:find("Hook", 1, true)) then
		cand = nm
	end
	if not cand then return end
	local lo = cand:lower()
	if not (lo:find("pudge", 1, true) and lo:find("hook", 1, true)) then return end
	if lo:find("ambient", 1, true) or lo:find("impact", 1, true) or lo:find("hit", 1, true)
		or lo:find("blood", 1, true) or lo:find("loadout", 1, true) or lo:find("wearable", 1, true)
		or lo:find("icon", 1, true)
	then
		return
	end
	local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
	local src_ent = (data.entity and Entity.IsEntity(data.entity)) and data.entity or nil
	if src_ent and me and Entity.GetTeamNum(src_ent) == Entity.GetTeamNum(me) then
		return
	end
	local now = GameRules.GetGameTime()
	state.hook_particles[data.index] = {
		idx = data.index,
		src = src_ent,
		created = now,
		x0 = nil,
		y0 = nil,
		x1 = nil,
		y1 = nil,
		fired = false,
	}
end

function H.on_dodge_particle_update(data)
	if not state.is_hero_active or not cfg.auto_dodge or not data or data.index == nil then return end
	local rec = state.hook_particles[data.index]
	if not rec or rec.fired or not data.position then return end
	local now = GameRules.GetGameTime()
	if (now - (rec.created or now)) > 3.0 then
		state.hook_particles[data.index] = nil
		return
	end
	if data.controlPoint == 0 then
		rec.x0 = data.position.x
		rec.y0 = data.position.y
	elseif data.controlPoint == 1 then
		rec.x1 = data.position.x
		rec.y1 = data.position.y
	else
		return
	end
	if not rec.x0 or not rec.y0 or not rec.x1 or not rec.y1 then return end
	local dx = rec.x1 - rec.x0
	local dy = rec.y1 - rec.y0
	local d01 = math.sqrt(dx * dx + dy * dy)
	if d01 < 220 then return end
	local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
	if not rec.src and me and Entity.IsAlive(me) then
		local my_team = Entity.GetTeamNum(me)
		local allies = Heroes.InRadius(Vector(rec.x0, rec.y0, 0), 200, my_team, Enum.TeamType.TEAM_FRIEND, true, true)
		if allies then
			for i = 1, #allies do
				if NPC.GetUnitName(allies[i]) == "npc_dota_hero_pudge" then
					rec.fired = true
					return
				end
			end
		end
	end
	local spd = 1600
	local nx, ny = dx / d01, dy / d01
	for _, lp in pairs(state.dodge_linear) do
		if H.dodge_same_hook(lp, rec.src, rec.x0, rec.y0, nx, ny, now) then
			rec.fired = true
			return
		end
	end
	local max_dist = math.min(1600, math.max(900, d01))
	local key = "pt_" .. tostring(data.index)
	state.dodge_linear[key] = {
		synthetic = true,
		handle = key,
		src = rec.src,
		ab_name = "pudge_meat_hook",
		pierce = true,
		ox = rec.x0,
		oy = rec.y0,
		vx = nx * spd,
		vy = ny * spd,
		spd = spd,
		max_dist = max_dist,
		created_at = rec.created or now,
		expires_at = (rec.created or now) + math.min(2.0, (max_dist + 120) / spd),
	}
	rec.fired = true
end

function H.on_dodge_particle_destroy(data)
	if not data or data.index == nil then return end
	state.hook_particles[data.index] = nil
	H.dodge_forget_linear("pt_" .. tostring(data.index))
end

function H.observe_enemy_hooks(my_team, enemies, now)
	if not enemies then return end
	local units = state.tick_cache.dodge_units
	if not units then
		units = {}
		state.tick_cache.dodge_units = units
	end
	for i = 1, #enemies do
		local e = enemies[i]
		local unit = H.is_valid_enemy_hero(e, my_team, false) and (NPC.GetUnitName(e) or "")
		units[i] = unit
		if unit == "npc_dota_hero_pudge" then
			local ab = NPC.GetAbility(e, "pudge_meat_hook")
			if ab and Entity.IsAbility(ab) and (Ability.GetLevel(ab) or 0) > 0 then
				local cd = Ability.GetCooldown(ab) or 0
				local phase = Ability.IsInAbilityPhase(ab) == true
				local age = (type(Ability.SecondsSinceLastUse) == "function") and (Ability.SecondsSinceLastUse(ab) or -1) or -1
				local fx, fy = nil, nil
				local rot = Entity.GetRotation(e)
				if rot and type(rot.GetForward) == "function" then
					local fwd = rot:GetForward()
					if fwd then
						fx, fy = fwd.x, fwd.y
					end
				end
				local prev = state.hook_watch[e]
				local recent = prev and now >= prev.t and (now - prev.t) <= 0.30
				local started = recent and prev.cd == 0 and cd > 0 and not phase
				local used = recent and age >= 0 and age <= 0.15 and prev.age and (prev.age < 0 or prev.age > age + 0.01)
				state.hook_watch[e] = { cd = cd, age = age, phase = phase, t = now, fx = fx, fy = fy }
				if started or used then
					local has_lp = false
					for _, lp in pairs(state.dodge_linear) do
						if lp and lp.src == e and lp.ab_name == "pudge_meat_hook" and now <= lp.expires_at then
							has_lp = true
							break
						end
					end
					if not has_lp then
						local ex, ey = H.unit_xy(e)
						local dx = (recent and prev.phase and prev.fx) and prev.fx or fx
						local dy = (recent and prev.phase and prev.fy) and prev.fy or fy
						local dl = (dx and dy) and math.sqrt(dx * dx + dy * dy) or 0
						if ex and ey and dl > 0.01 then
							local spd = 1600
							local rng = 1300 + (NPC.GetCastRangeBonus(e) or 0) + (NPC.HasShard(e) and 100 or 0)
							local sidx = type(Entity.GetIndex) == "function" and Entity.GetIndex(e) or 0
							local key = "hook_" .. tostring(sidx)
							local born = now - ((used and age >= 0 and age <= 0.15) and age or 0)
							state.dodge_linear[key] = {
							synthetic = true,
								handle = key,
								src = e,
								ab_name = "pudge_meat_hook",
								pierce = true,
								ox = ex,
								oy = ey,
								vx = (dx / dl) * spd,
								vy = (dy / dl) * spd,
								spd = spd,
								max_dist = rng,
								created_at = born,
								expires_at = born + (rng / spd) + 0.15,
							}
						end
					end
				end
			end
		end
	end
	return units
end

function H.dodge_valid_ability(ab, e, name)
	return ab and Entity.IsAbility(ab) and Ability.GetOwner(ab) == e and Ability.GetName(ab) == name
end

function H.dodge_enemy_abilities(e, now, unit)
	local cache = state.enemy_ab_cache[e]
	if not cache or cache.unit ~= unit then
		local variable = unit == "npc_dota_hero_rubick" or unit == "npc_dota_hero_morphling"
		cache = { unit = unit, list = {}, slots = variable and {} or nil, names = variable and {} or nil, at = -999 }
		state.enemy_ab_cache[e] = cache
	end
	local dirty = now < cache.at or now - cache.at >= 2.0
	if cache.slots then
		for i = 0, 7 do
			local ab = NPC.GetAbilityByIndex(e, i)
			if ab and not Entity.IsAbility(ab) then ab = nil end
			local name = ab and Ability.GetName(ab)
			if cache.slots[i] ~= ab or cache.names[i] ~= name then
				cache.slots[i], cache.names[i] = ab, name
				dirty = true
			end
		end
	end
	local list = cache.list
	if not dirty then
		for j = 1, #list do
			local entry = list[j]
			if not H.dodge_valid_ability(entry.ab, e, entry.name) or (cache.slots and NPC.GetAbility(e, entry.name) ~= entry.ab) then
				dirty = true
				break
			end
		end
	end
	if dirty then
		for i = #list, 1, -1 do list[i] = nil end
		for i = 1, 2 do
			for name, spec in pairs(i == 1 and DODGE_CAST_SPELLS or DODGE_MELEE_CASTS) do
				local ab = NPC.GetAbility(e, name)
				if H.dodge_valid_ability(ab, e, name) then
					list[#list + 1] = { ab = ab, name = name, key = "cast_" .. tostring(e) .. "_" .. name, spec = spec, melee = i == 2 }
				end
			end
		end
		cache.at = now
	end
	return list
end

function H.dodge_special(ab, name, fallback)
	if not name or not ab then return fallback end
	local value = Ability.GetLevelSpecialValueFor(ab, name, -1)
	if type(value) == "number" and value > 0 and value < 10000 then return value end
	return fallback
end

function H.dodge_melee_target(me, e, spec, mx, my, mz, ex, ey, dist, check_rad)
	local my_team = Entity.GetTeamNum(me)
	local ok_tgt = false
	if (NPC.FindRotationAngle(e, Vector(mx, my, mz or 0)) or 3) <= 0.70 then
		ok_tgt = true
		local allies = Heroes.InRadius(Vector(ex, ey, 0), check_rad + 80, my_team, Enum.TeamType.TEAM_FRIEND, true, true)
		if allies then
			for k = 1, #allies do
				local al = allies[k]
				if al ~= me and Entity.IsAlive(al) then
					local ax, ay = H.unit_xy(al)
					if ax and ay and H.dist2d_xy(ex, ey, ax, ay) < (dist - 20) then
						ok_tgt = false
						break
					end
				end
			end
		end
		if ok_tgt and spec.hits_creeps and NPCs and type(NPCs.InRadius) == "function" then
			local f_units = NPCs.InRadius(Vector(ex, ey, 0), dist, my_team, Enum.TeamType.TEAM_FRIEND, false, true)
			if f_units then
				for k = 1, #f_units do
					local u = f_units[k]
					if u and u ~= me and Entity.IsEntity(u) and Entity.IsAlive(u) and not Entity.IsHero(u)
						and (type(NPC.IsStructure) ~= "function" or not NPC.IsStructure(u))
						and (type(NPC.IsWard) ~= "function" or not NPC.IsWard(u))
						and (type(NPC.IsCourier) ~= "function" or not NPC.IsCourier(u))
					then
						local ux, uy = H.unit_xy(u)
						if ux and uy and H.dist2d_xy(ex, ey, ux, uy) < (dist - 20) and (NPC.FindRotationAngle(e, Vector(ux, uy, 0)) or 3) <= 0.55 then
							ok_tgt = false
							break
						end
					end
				end
			end
		end
	end
	return ok_tgt
end

function H.dodge_drop_cast(key)
	state.dodge_casts[key] = nil
	state.cast_phase_at[key] = nil
	H.dodge_clear_pending(key)
end

H.ground_spells = {
	modifier_lina_light_strike_array = { name="lina_light_strike_array", config=DODGE_CAST_SPELLS.lina_light_strike_array },
	modifier_kunkka_torrent_thinker = { name="kunkka_torrent",
		config={ point=true, aoe_rad=250, radius_key="radius", delay=1.6, delay_key="delay" } },
	modifier_invoker_sun_strike = { name="invoker_sun_strike",
		config={ point=true, aoe_rad=175, radius_key="area_of_effect", delay=1.7, delay_key="delay", pierce=true } },
}

function H.on_dodge_area_modifier(me, unit, mod, mn, now)
	local entry = H.ground_spells[mn]
	if not cfg.auto_dodge or not entry or Entity.IsHero(unit) or Entity.IsDormant(unit)
		or not Entity.IsNPC(unit) or NPC.GetUnitName(unit) ~= "npc_dota_thinker" then return end
	local src = Modifier.GetCaster(mod)
	if not src or not Entity.IsEntity(src) or not Entity.IsHero(src) or Entity.GetTeamNum(src) == Entity.GetTeamNum(me) then return end
	local name, spec = entry.name, entry.config
	local lina = name == "lina_light_strike_array"
	local ab = type(Modifier.GetAbility) == "function" and Modifier.GetAbility(mod) or nil
	if ab and not H.dodge_valid_ability(ab, src, name) then return end
	if not ab then ab = NPC.GetAbility(src, name) end
	if not H.dodge_valid_ability(ab, src, name) then ab = nil end
	if not lina and (not ab or (Ability.GetLevel(ab) or 0) <= 0 or NPC.IsIllusion(src)) then return end
	local x, y = H.unit_xy(unit)
	if not x or not y then return end
	local delay = H.dodge_special(ab, spec.delay_key, spec.delay)
	local dies = Modifier.GetDieTime(mod) or 0
	local created = Modifier.GetCreationTime(mod)
	if created and created > now+0.07 then return end
	if not lina then
		if not created or created <= 0 or math.abs(delay-spec.delay)>0.20 then return end
		if dies>0 and math.abs(dies-created-delay)>0.085 then return end
		if dies<=0 then dies=created+delay end
	elseif dies<=0 then
		dies=(created and created>0 and created or now)+delay
	end
	if dies <= now or dies > now + delay + 0.1 then return end
	local key = "cast_" .. tostring(src) .. "_" .. name
	if not lina then key=key.."_"..tostring(unit) end
	state.dodge_casts = state.dodge_casts or {}
	local old=state.dodge_casts[key]
	if old and old.unit==unit and old.stamp==created and math.abs(dies-old.expire+0.06)<0.04 then return end
	if old then H.dodge_clear_pending(key) end
	local radius=H.dodge_special(ab,spec.radius_key,spec.aoe_rad)
	if ab then radius=math.max(radius,spec.aoe_rad+H.line_aoe_bonus(src)) end
	state.dodge_casts[key] = {
		key = key, src = src, spec = spec, name = name, sx = x, sy = y, point_known = true,
		unit=unit, stamp=created, radius=radius, release=dies-delay, delay=delay, released=true, expire=dies+0.06,
	}
	state.cast_phase_at[key] = nil
	state.dodge_handled[key] = nil
end

function H.forget_ground(unit, mod)
	local entry = H.ground_spells[Modifier.GetName(mod)]
	if not entry then return end
	local stamp = Modifier.GetCreationTime(mod)
	for key, rec in pairs(state.dodge_casts) do
		if rec.unit == unit and rec.name == entry.name and rec.stamp == stamp then
			H.dodge_drop_cast(key)
			state.tick_cache.danger_at = nil
			return
		end
	end
end

function H.dodge_observe_cast(e, entry, ex, ey, now, phase)
	local ab, key, spec = entry.ab, entry.key, entry.spec
	local rec = state.dodge_casts[key]
	if rec and rec.point_known then return end
	local delayed = spec.wave or (spec.delay and not spec.needs_center)
	local restarted = rec and rec.await_at and phase
	if rec and (rec.src ~= e or rec.ab ~= ab or restarted) then
		H.dodge_drop_cast(key)
		rec = nil
	end
	if not phase then
		if not rec or rec.released then return end
		if delayed and (NPC.GetAbility(e, entry.name) ~= ab
			or (rec.await_at and (now < rec.await_at or now - rec.await_at > 0.075))
			or (rec.restarted and now < rec.release - 0.075)) then
			H.dodge_drop_cast(key)
			return
		end
		local age = type(Ability.SecondsSinceLastUse) == "function" and (Ability.SecondsSinceLastUse(ab) or -1) or -1
		local cd = Ability.GetCooldown(ab) or 0
		local used = age >= 0 and age < 0.20 and now - age >= rec.started - 0.04
		if delayed and used then
			used = now - age >= rec.seen - 0.04 and now - age <= (rec.await_at or now) + 0.035
				and (not rec.prior_age or rec.prior_age < 0 or age < rec.prior_age)
		end
		if not used and cd <= rec.cd then
			if delayed and (rec.await_at or math.abs(now - rec.release) <= 0.075) then
				if not rec.await_at then
					rec.await_at = now
					if spec.self_aoe then rec.sx, rec.sy = ex, ey end
					state.cast_phase_at[key] = nil
				end
				rec.await_seen = now
				if age >= 0 then rec.prior_age = age end
				return
			end
			H.dodge_drop_cast(key)
			return
		end
		rec.released = true
		rec.release = used and (now - age) or math.min(rec.await_at or now, math.max(rec.seen, rec.release))
		if spec.self_aoe and not rec.await_at then rec.sx, rec.sy = ex, ey end
		rec.await_at, rec.await_seen = nil, nil
		state.cast_phase_at[key] = nil
	else
		if not rec or rec.released or now < rec.started or now - rec.started > 2.5 then
			local cp = Ability.GetCastPoint(ab, true) or 0
			if cp <= 0 then cp = H.dodge_special(ab, spec.windup and "windup_time", spec.windup or (entry.melee and 0.28 or 0.30)) end
			local release = now + cp
			local cast_at = type(Ability.GetCastStartTime) == "function" and Ability.GetCastStartTime(ab) or nil
			if cast_at and cast_at > now and cast_at <= release + 0.06 then release = cast_at end
			local range = Ability.GetCastRange(ab) or 0
			if range < 1 then range = entry.melee and 200 or spec.rad or 0 end
			range = H.dodge_special(ab, spec.length_key, range) + (spec.length_bonus or 0) + (NPC.GetCastRangeBonus(e) or 0)
			rec = {
				key = key, ab = ab, src = e, name = entry.name, started = now, spec = spec, melee = entry.melee,
				range = range, radius = H.dodge_special(ab, spec.radius_key, spec.aoe_rad),
				release = release, cd = Ability.GetCooldown(ab) or 0, restarted = restarted,
				speed = spec.wave and H.dodge_special(ab, "speed", spec.wave),
				delay = H.dodge_special(ab, spec.delay_key, spec.delay or 0),
			}
			state.dodge_casts[key] = rec
			state.cast_phase_at[key] = now
			state.dodge_handled[key] = nil
		end
		rec.seen, rec.sx, rec.sy = now, ex, ey
		if delayed then
			if rec.restarted then rec.cd = Ability.GetCooldown(ab) or 0 end
			rec.prior_age = type(Ability.SecondsSinceLastUse) == "function" and Ability.SecondsSinceLastUse(ab) or nil
		end
		if not spec.self_aoe and not entry.melee then
			local rot = Entity.GetRotation(e)
			local fwd = rot and rot:GetForward()
			if fwd then
				local len = math.max(0.001, math.sqrt(fwd.x * fwd.x + fwd.y * fwd.y))
				rec.fx, rec.fy = fwd.x / len, fwd.y / len
			end
		end
	end
	local expand = rec.speed and math.max(0, rec.radius - spec.initial) / rec.speed or 0
	rec.expire = rec.release + rec.delay + expand + 0.06
end

function H.dodge_cast_threat(rec, me, mx, my, mz, now)
	local spec, sx, sy = rec.spec, rec.sx, rec.sy
	local dx, dy = mx - sx, my - sy
	local dist = math.sqrt(dx * dx + dy * dy)
	local rem = rec.release + rec.delay - now
	local radius = rec.radius
	local fx, fy, length, offset
	if rec.melee then
		local reach = rec.range + (spec.extra_rad or 75)
		if rec.released or dist > reach or not H.dodge_melee_target(me, rec.src, spec, mx, my, mz, sx, sy, dist, reach) then return end
	elseif spec.self_aoe or rec.point_known then
		if dist > radius then return end
		if rec.speed then
			rem = rem + math.max(0, dist - spec.initial) / rec.speed
			if NPC.IsRunning(me) and rem > 0 then
				local pred = H.predict_pos(me, math.min(0.25, rem), now)
				if pred then
					local next_dist = H.dist2d_xy(pred.x, pred.y, sx, sy)
					local forecast = rec.release - now + math.max(0, next_dist - spec.initial) / rec.speed
					rem = math.max(0.02, (rem + forecast) * 0.5)
				end
			end
		end
	elseif spec.point then
		if spec.needs_center or (spec.delay and not spec.early and not rec.released) or not rec.fx then return end
		local px, py = rec.point_x, rec.point_y
		if not px then
			local along = dx * rec.fx + dy * rec.fy
			local aim = math.max(0, math.min(rec.range, along))
			local lat = math.abs(dy * rec.fx - dx * rec.fy)
			local close = dist <= radius * 0.65 and along >= -radius * 0.35
			if close then
				if lat > radius * 0.75 then return end
			elseif aim < 1 or lat > math.min(radius, math.max(radius * 0.45, dist * 0.35)) then
				return
			end
			px, py = sx + rec.fx * aim, sy + rec.fy * aim
			if rec.released then rec.point_x, rec.point_y = px, py end
		end
		sx, sy = px, py
		dx, dy = mx - sx, my - sy
		dist = math.sqrt(dx * dx + dy * dy)
		if dist > radius then return end
	else
		if not rec.fx then return end
		fx, fy, length = rec.fx, rec.fy, rec.range
		local along = dx * fx + dy * fy
		offset = dy * fx - dx * fy
		if along < 0 or along > length then return end
		local width = spec.start_width and spec.start_width + (radius - spec.start_width) * along / math.max(length, 1) or radius
		if math.abs(offset) > width then return end
	end
	if rem < 0.02 then return end
	local ax, ay = dx / math.max(1, dist), dy / math.max(1, dist)
	if fx then
		local side = offset >= 0 and 1 or -1
		ax, ay = -fy * side, fx * side
	elseif dist < 1 then
		ax, ay = -(rec.fx or -1), -(rec.fy or 0)
	end
	return {
		key = rec.key, kind = "cast", src = rec.src, ab_name = rec.name, rem = rem, hold = rec.expire,
		pierce = spec.pierce, targeted = rec.melee, cast_break_dist = rec.melee and (rec.range + 260) or nil,
		aoe_rad = radius, self_aoe = spec.self_aoe or rec.point_known,
		ground = rec.point_known and rec, area_offset=rec.point_known and dist, safe_rad=rec.point_known and radius+32,
		 sx = sx, sy = sy, fx = fx, fy = fy, length = length,
		away_pos = Vector(mx + ax * 700, my + ay * 700, mz or 0),
	}
end

do
	local function acting(me, own, invis, now)
		local ext = state.orders.external
		return not invis and not own.invis and now >= (state.invis_guard_until or 0)
			and now >= (state.cast_lock_until or 0) and now >= (state.orders.next_order_at or 0)
			and not (ext and ext.dodger_move and now >= ext.at and now < ext.until_at)
			and not H.is_any_kez_cast_phase(me)
			and not NPC.HasModifier(me, "modifier_ringmaster_wheel_mesmerize_pull")
			and not NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
			and not (Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME and NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME))
			and not (Enum.ModifierState.MODIFIER_STATE_COMMAND_RESTRICTED and NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_COMMAND_RESTRICTED))
	end

	local function visible(u, name, enemy)
		return u and Entity.IsEntity(u) and Entity.IsNPC(u) and not Entity.IsDormant(u) and Entity.IsAlive(u)
			and Entity.GetTeamNum(u) == enemy and NPC.GetUnitName(u) == name
			and (type(NPC.IsVisible) ~= "function" or NPC.IsVisible(u))
	end

	local function source(me, aura, name, radius, now)
		local team = Entity.GetTeamNum(me)
		local enemy = team == Enum.TeamNum.TEAM_RADIANT and Enum.TeamNum.TEAM_DIRE or Enum.TeamNum.TEAM_RADIANT
		local u = type(Modifier.GetAuraOwner) == "function" and Modifier.GetAuraOwner(aura) or nil
		if u and Entity.IsEntity(u) and Entity.IsNPC(u) and not Entity.IsDormant(u) and NPC.GetUnitName(u) == name then
			if visible(u, name, enemy) then return u end
			return
		end
		local caster = Modifier.GetCaster(aura)
		if caster and (not Entity.IsEntity(caster) or Entity.GetTeamNum(caster) ~= enemy) then return end
		if visible(caster, name, enemy) then return caster end
		local cache = state.tick_cache[name]
		if cache and cache.team == team and now >= cache.at and now - cache.at < 0.18 then
			if visible(cache.unit, name, enemy) then return cache.unit end
			return
		end
		if not NPCs or type(NPCs.InRadius) ~= "function" then return end
		local pos = Entity.GetAbsOrigin(me)
		local near = pos and NPCs.InRadius(pos, radius, team, Enum.TeamType.TEAM_ENEMY, true, true)
		local found
		for i = 1, near and #near or 0 do
			if visible(near[i], name, enemy) then
				if found then found = nil break end
				found = near[i]
			end
		end
		state.tick_cache[name] = { at = now, team = team, unit = found }
		return found
	end

	local function special_value(mod, ability, key, fallback)
		local ab = type(Modifier.GetAbility) == "function" and Modifier.GetAbility(mod) or nil
		if ab and Entity.IsAbility(ab) and Ability.GetName(ab) == ability then
			return H.dodge_special(ab, key, fallback)
		end
		return fallback
	end

	function H.collect_supernova(me, own, invis, now, mx, my, ping, push)
		local burn = NPC.GetModifier(me, "modifier_phoenix_sun_debuff")
		if not burn or not acting(me, own, invis, now) then return end
		local egg = source(me, burn, "npc_dota_phoenix_sun", 1900, now)
		if not egg then return end
		local sun = NPC.GetModifier(egg, "modifier_phoenix_sun")
		if not sun then return end
		local dies = Modifier.GetDieTime(sun)
		if not dies or not (dies > now + ping + 0.02) then return end
		local near = dies <= now + ping + 0.29
		local watch = dies <= now + 0.65 and state.active_mode == "COMBO" and not H.slot_steps_active()
			and cfg.dodge_use_raptor and not own.silenced and H.ab_enabled_in_ui("kez_raptor_dance")
		if not near and not watch then return end
		local x, y = H.unit_xy(egg)
		local radius = type(Modifier.GetAuraRadius) == "function" and Modifier.GetAuraRadius(sun) or 0
		if radius <= 0 then radius = special_value(sun, "phoenix_supernova", "aura_radius", 1200) end
		if not x or not (H.dist2d_xy(mx, my, x, y) <= radius) then return end
		local key = "sun_" .. tostring(Entity.GetIndex(egg))
		if state.dodge_handled[key] then return end
		if watch then
			local r = state.ab.raptor
			local ready = state.stance == "katana" and H.ab_ready(r, own.mana, now)
				or (state.stance == "sai" and dies - now >= ping + math.max(ping, 0.035) + 0.02 + 0.034
					and H.ab_off_cd(r, own.mana) and H.ab_ready(state.ab.switch, 0, now))
			if ready then
				local window = (H.dodge_special(r, "invuln_period", 0.20) + ping) * 0.75
				if window >= ping + 0.02 and dies - now > window
					and (not cfg.bm_safe or not H.raptor_reflect_unsafe(H.calc_raptor_value(me, now), own)) then
					state.tick_cache.special_wait_at = now
				end
			end
		end
		if not near then return end
		push({ key = key, kind = "sun", ab_name = "phoenix_supernova", rem = dies - now, pierce = true,
			sx = x, sy = y, aoe_rad = radius, src = egg })
	end

	local wheel_check = {}

	local function straight_path(start, p, ax, ay)
		if not GridNav.IsTraversableFromTo(start, p, false) then return false end
		if type(GridNav.IsTraversable) == "function" then
			for i = 1, 4 do
				local x = start.x + (p.x - start.x) * i * 0.25
				local y = start.y + (p.y - start.y) * i * 0.25
				if not GridNav.IsTraversable(Vector(x, y, start.z)) then return false end
			end
		end
		if type(GridNav.BuildPath) == "function" then
			local route = GridNav.BuildPath(start, p, false)
			if not route or #route == 0 then return false end
			local prev = start
			for i = 1, #route do
				local q = route[i]
				local dx, dy = q.x - prev.x, q.y - prev.y
				local side = (q.x - start.x) * (p.y - start.y) - (q.y - start.y) * (p.x - start.x)
				if dx * ax + dy * ay < 0 or math.abs(side) > 112 * 16 then return false end
				prev = q
			end
		end
		return true
	end

	local function safe_turn(me, x, y, z, ax, ay, now)
		local start = Vector(x, y, z)
		local best, turn
		for i = -1, 1 do
			local dx = i == 0 and ax or (0.50 * ax - 0.866 * ay * i)
			local dy = i == 0 and ay or (0.50 * ay + 0.866 * ax * i)
			local p = Vector(x + dx * 112, y + dy * 112, z)
			local t = NPC.GetTimeToFacePosition(me, p)
			if t and t >= 0 and (not turn or t < turn or (t == turn and i == 0))
				and not H.is_segment_in_danger_zone(me, x, y, p.x, p.y, now, 24)
				and straight_path(start, p, ax, ay) then
				local blocked, possible = H.dodge_other_areas(wheel_check, p.x, p.y, now)
				local mid, uncertain = H.dodge_other_areas(wheel_check, x + dx * 56, y + dy * 56, now)
				if not blocked and not possible and not mid and not uncertain then best, turn = p, t end
			end
		end
		return best, turn
	end

	function H.turn_from_wheel(me, own, invis, now)
		local face = NPC.GetModifier(me, "modifier_ringmaster_wheel_mesmerize_facing")
		if not face or own.debuff_immune or own.rooted or own.coiled or (cfg.rupture_safe and own.ruptured) then return false end
		local aura = NPC.GetModifier(me, "modifier_ringmaster_wheel_debuff")
		if not aura or not acting(me, own, invis, now) or now < (state.dodge_move_until or 0)
			or not GridNav or type(GridNav.IsTraversableFromTo) ~= "function"
			or type(NPC.GetTimeToFacePosition) ~= "function" then return false end
		local wheel = source(me, aura, "npc_dota_ringmaster_wheel", 1100, now)
		if not wheel then return false end
		local when = Modifier.GetCreationTime(face)
		if not when or when > now then return false end
		local tc = state.tick_cache
		local last = tc.wheel_turn
		if own.hp * 100 <= own.max_hp * (cfg.save_hp_pct or 28) then
			if next(state.incoming) and H.tick_auto_parry(me, state.active_mode == "COMBO", now) then return true end
			if H.tick_auto_save(me, now) then return true end
		end
		local settling = last and last.unit == wheel and now >= last.at and (last.when == when or now - last.at < 0.35)
		if settling then
			if state.orders.serial ~= last.serial then return false end
			if state.active_mode ~= "COMBO" or H.slot_steps_active() or last.when ~= when then return now < last.hold end
			if now >= math.min(last.hold + 0.09, last.at + 0.30) then return now < last.hold end
		end
		local ping = H.get_ping()
		local rem = special_value(face, "ringmaster_wheel", "face_duration", 0.5) - (now - when)
		local deadline = Modifier.GetDieTime(face)
		if deadline and deadline > 0 then rem = math.min(rem, deadline - now) end
		if rem <= ping + 0.04 or (not settling and NPC.IsTurning(me)) then return false end
		local x, y, z = H.unit_xy(me)
		local wx, wy = H.unit_xy(wheel)
		if not x or not wx then return false end
		local dist = H.dist2d_xy(x, y, wx, wy)
		local radius = special_value(aura, "ringmaster_wheel", "mesmerize_radius", 0)
		if dist < 1 or dist > (radius > 0 and radius or 500) then return false end
		local rot = Entity.GetRotation(me)
		local f = rot and rot:GetForward()
		local ax, ay = (x - wx) / dist, (y - wy) / dist
		if not f or -(ax * f.x + ay * f.y) <= 0.08715 then return false end
		if settling then
			tc.special_wait_at = now
			return false
		end
		local pos, turn = safe_turn(me, x, y, z or 0, ax, ay, now)
		if not pos and cfg.dodge_use_claw_tree then
			return H.try_wheel_claw(me, own, now, wheel, when, rem, radius > 0 and radius or 650)
		end
		if not pos or turn + ping + 0.04 >= rem then return false end
		local hit = state.attack_swing_started and state.attack_swing_point_at or state.pending_atk_until
		if hit and hit > now and hit - now + turn + ping + 0.08 < rem then return true end
		if not H.issue_move(me, pos, now, "dodge_ringmaster_wheel") then return false end
		tc.wheel_turn = { unit = wheel, when = when, at = now, serial = state.orders.serial, hold = now + turn + ping + 0.05 }
		state.pending_atk_until = 0
		state.dodge_last_at = now
		return true
	end
end

function H.find_dodge_threats(me, self_info, invis_protected, now, escape_walk)
	local ping = H.get_ping()
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return {}, nil end
	local my_team = Entity.GetTeamNum(me)
	local enemies = not escape_walk and Heroes.InRadius(Vector(mx, my, mz or 0), 2000, my_team, Enum.TeamType.TEAM_ENEMY, true, true)
	state.dodge_casts = state.dodge_casts or {}
	state.dodge_pending = state.dodge_pending or {}
	local clear_keys = nil
	for key, rec in pairs(state.dodge_pending) do
		local clear = now >= rec.hold
		if not clear and rec.reloc and rec.dest and H.dist2d_xy(mx, my, rec.dest.x, rec.dest.y) <= 160 and H.dodge_landing_safe(rec, mx, my) then
			if rec.targeted then
				clear = true
			elseif rec.kind == "cast" and rec.self_aoe and H.dist2d_xy(mx, my, rec.sx, rec.sy) > (rec.aoe_rad or 0) + 32 then
				clear = true
			elseif rec.kind == "linear" and rec.spd and rec.spd > 0 and math.abs((my - rec.sy) * rec.vx - (mx - rec.sx) * rec.vy) / rec.spd > (rec.safe_rad or 180) + 80 then
				clear = true
			end
		end
		if clear then
			clear_keys = clear_keys or {}
			clear_keys[#clear_keys + 1] = key
		end
	end
	if clear_keys then
		for i = 1, #clear_keys do
			H.dodge_clear_pending(clear_keys[i])
		end
	end
	local units = not escape_walk and H.observe_enemy_hooks(my_team, enemies, now)
	for idx, rec in pairs(state.hook_particles) do
		if not rec or (now - (rec.created or now)) > 3.0 then
			state.hook_particles[idx] = nil
		end
	end
	for hkey, exp in pairs(state.dodge_handled) do
		if not exp or now >= exp then
			state.dodge_handled[hkey] = nil
		end
	end
	local bkb_rem = (self_info and self_info.bkb_rem) or 0
	local threats = {}
	local motion
	if not escape_walk and (next(state.dodge_linear) or next(state.dodge_casts)) then
		if next(state.dodge_linear) then H.sync_lines(now) end
		motion = H.line_motion(me, now, mx, my)
	end
	local function push_threat(thr)
		local line = thr.kind == "linear" and state.dodge_linear[thr.lin_key]
		if line and line.front_radius then
			if thr.ab_name=="shadow_demon_shadow_poison" then
				local tox=NPC.GetModifier(me,"modifier_shadow_demon_shadow_poison")
				local n=tox and math.max(0,Modifier.GetStackCount(tox) or 0) or 0
				thr.budget=math.max(160,70*(1+2^math.min(4,n)+math.max(0,n-4)))
				thr.no_spend=n<2 and self_info.hp_pct>45 and self_info.hp>thr.budget*1.5
			end
			local hull = math.max(24, type(NPC.GetHullRadius) == "function" and NPC.GetHullRadius(me) or 0)
			thr.collision = (line.tornado_outer or line.outer_radius or line.front_radius) + hull
			if math.abs(thr.offset) >= thr.collision and not NPC.IsRunning(me) then return end
			if motion and motion.vx and not self_info.rooted and not self_info.coiled
				and thr.offset * (motion.vy * thr.vx - motion.vx * thr.vy) >= 0
				and H.line_clear(thr, mx, my, 0, motion.vx, motion.vy, thr.rem + 0.15, 11) then
				line.defense_reason = "moving_clear"
				return
			end
			thr.edge, thr.latest, thr.trail = H.dodge_line_front(me, line, thr.rem, thr.d_line, ping)
			if line.tornado_main and not (motion and motion.vx) and now - line.created_at < 0.12
				and thr.edge and thr.edge > ping + 0.30 and NPC.IsRunning(me) and not self_info.rooted and not self_info.coiled
				and not (type(NPC.IsTurning)=="function" and NPC.IsTurning(me)) then
				local rot = Entity.GetRotation(me)
				local f = rot and rot:GetForward()
				local ms = NPC.GetMoveSpeed(me) or 0
				if f and thr.offset * (f.y*thr.vx - f.x*thr.vy) > 0
					and H.line_clear(thr,mx,my,0,f.x*ms,f.y*ms,thr.rem+0.12,14) then
					line.defense_reason = "checking_run"
					return
				end
			end
			if thr.edge and (thr.edge < ping + 0.02 or (not thr.pierce and self_info and self_info.debuff_immune and bkb_rem > (thr.trail or thr.latest) + 0.05)) then
				if line.tornado_main and not line.defense_reason then line.defense_reason = thr.edge < ping + 0.02 and "too_late" or "immune" end
				return
			end
		end
		local pending = state.dodge_pending[thr.key]
		if pending and pending.walk and thr.d_line then
			local offset = thr.offset * pending.side
			if offset >= pending.offset + 3 then
				pending.offset, pending.moved = offset, now
			end
			local blocked = self_info.rooted or self_info.coiled or (cfg.rupture_safe and self_info.ruptured)
			if not blocked then
				if now < pending.verify_at then return end
				local speed = math.max(1, NPC.GetMoveSpeed(me) or 310)
				local moving = pending.moved and now - pending.moved < 0.095
				local can_clear = thr.safe_rad - offset <= speed * thr.rem
				if thr.collision then
					can_clear = moving and not (motion and motion.vx)
						and H.line_clear(thr, mx, my, 0, -pending.side * speed * thr.vy / thr.spd,
							pending.side * speed * thr.vx / thr.spd, thr.rem + 0.12, 14)
				end
				if moving and can_clear then return end
				if not pending.interrupted and not pending.moved and speed >= pending.speed then
					if not thr.collision and can_clear then return end
					thr.walk_unverified = true
				end
			end
			thr.walk_retry = pending.interrupted and not pending.retried and not blocked
			pending.verify_at = now
		end
		if pending and pending.echo and now >= pending.echo_check and not pending.echo_checked then
			local q = pending.echo
			if not H.is_ab_in_phase(q) then
				pending.echo_checked = true
				if Entity.IsAbility(q) and (Ability.GetCooldown(q) or 0) <= 0.05
					and H.dist2d_xy(mx,my,pending.start_x,pending.start_y) < 70 then
					pending.verify_at, pending.echo_missed = now, true
					H.defense_log(now,"CHECK",thr.ab_name,"Q_unconfirmed",thr.edge or thr.rem)
				end
			end
		end
		if pending and now < pending.verify_at then return end
		thr.relocated = pending ~= nil or escape_walk == true
		if self_info and self_info.debuff_immune and not thr.pierce and bkb_rem > ((thr.trail or thr.rem) + 0.05) then
			return
		end
		local user_bkb = state.tick_cache.manual_bkb
		if user_bkb and thr.kind == "proj" and not thr.pierce and now < user_bkb.deadline
			and thr.rem > ping + 0.13
			and Entity.IsAbility(user_bkb.item) and NPC.GetItem(me, "item_black_king_bar", true) == user_bkb.item
			and (not Item.IsItemEnabled or Item.IsItemEnabled(user_bkb.item)) then return end
		local save = state.tick_cache.save_pending
		if save and save.me == me and save.deadline == state.save_active_until and thr.kind == "proj"
			and (save.kind == "cyclone" or (save.kind == "bkb" and not thr.pierce)) and now < save.deadline
			and now + thr.rem > save.deadline + ping + 0.06 then return end
		if invis_protected and not thr.hits_invis and (thr.targeted or (thr.kind == "proj" and thr.disjoint) or (thr.kind ~= "proj" and not thr.pierce)) then
			return
		end
		if thr.kind ~= "proj" then state.tick_cache.cleanse_danger_at = now end
		threats[#threats + 1] = thr
	end

	for pkey, rec in pairs(state.dodge_projs) do
		local done, waiting = H.dodge_check_disjoint(me, rec, now, ping, mx, my, invis_protected, self_info.is_revealed)
		if now > rec.impact_at + 0.08 or done then
			state.dodge_projs[pkey] = nil
		elseif not waiting then
			local tkey = "proj_" .. tostring(pkey)
			local rem = rec.impact_at - now
			local guard = rec.guard_at and rec.guard_at - now
			if guard and (guard < ping + 0.02 or guard >= rem or rem > 1.65) then guard = nil end
			if not state.dodge_handled[tkey] and rem >= 0.02 and (guard or rem) <= (0.62 + ping) then
				push_threat({
					key = tkey,
					kind = "proj",
					src = rec.src,
					ab_name = rec.ab_name,
					rem = rem,
					disjoint = rec.disjoint, guard = guard,
					manta_pending = rec.response and rec.response.kind == "manta",
					tried_blink = rec.tried_blink,
					pierce = rec.pierce,
					parryable = not escape_walk and rec.parryable,
					projectile = rec,
					sx = rec.sx,
					sy = rec.sy,
					away_pos = Vector(mx + (mx - rec.sx), my + (my - rec.sy), mz or 0),
				})
			end
		end
	end

	if escape_walk then
		if #threats > 1 then table.sort(threats, function(a, b) return a.rem < b.rem end) end
		return threats
	end
	for key, lp in pairs(state.dodge_linear) do
		if not lp or now > lp.expires_at or (lp.src and Entity.IsEntity(lp.src) and Entity.GetTeamNum(lp.src) == my_team) then
			H.dodge_forget_linear(key)
		else
			local tkey = "lin_" .. tostring(key)
			if not state.dodge_handled[tkey] then
				if lp.tornado_main and (not lp.front_radius or lp.tornado_estimated) and now - lp.created_at <= 0.35 then H.tornado_front(me, lp) end
				local rem, offset, rx, ry, cx, cy, speed = H.dodge_linear_contact(lp, mx, my, now, 0.04, 0.85 + ping)
				if rem and H.clock_threat(me,lp,rx,ry,mx,my,offset,now) then
					local px, py = -lp.vy / lp.spd, lp.vx / lp.spd
					local side = offset >= 0 and 1 or -1
					push_threat({
						key = tkey,
						lin_key = key,
						kind = "linear",
						src = lp.src,
						ab_name = lp.ab_name,
						rem = rem,
						d_line = math.abs(offset),
						offset = offset,
						safe_rad = (lp.line_radius or LINEAR_SPELL_RAD[lp.ab_name] or 165) + 15,
						cx = cx,
						cy = cy,
						disjoint = false,
						pierce = lp.pierce,
						hits_invis = lp.ab_name == "mirana_arrow" or lp.ab_name == "drow_ranger_wave_of_silence",
						parryable = false,
						sx = rx,
						sy = ry,
						vx = py * speed,
						vy = -px * speed,
						spd = speed,
						away_pos = Vector(mx + px * side * 650, my + py * side * 650, mz or 0),
					})
				end
			end
		end
	end

	if units then
		for i = 1, #enemies do
			local e = enemies[i]
			if units[i] then
				local list = H.dodge_enemy_abilities(e, now, units[i])
				local ex, ey
				for j = 1, #list do
					local entry = list[j]
					if (Ability.GetLevel(entry.ab) or 0) > 0 and not Ability.IsHidden(entry.ab) then
						local phase = Ability.IsInAbilityPhase(entry.ab) == true
						if phase or state.dodge_casts[entry.key] then
							if not ex then ex, ey = H.unit_xy(e) end
							if not ex or not ey then break end
							H.dodge_observe_cast(e, entry, ex, ey, now, phase)
						end
					end
				end
			end
		end
	end
	for key, rec in pairs(state.dodge_casts) do
		if now >= rec.expire or (not rec.released and rec.seen ~= now and rec.await_seen ~= now) then
			H.dodge_drop_cast(key)
		elseif not rec.await_at and not state.dodge_handled[key] then
			local thr = H.dodge_cast_threat(rec, me, mx, my, mz, now)
			if thr then push_threat(thr) end
		end
	end
	if cfg.dodge_special then H.collect_supernova(me, self_info, invis_protected, now, mx, my, ping, push_threat) end
	if #threats > 1 then
		table.sort(threats, function(a, b) return (a.edge or a.rem) < (b.edge or b.rem) end)
	end
	return threats, enemies
end

function H.try_dodge_sidestep(me, thr, self_info, mx, my, mz, ping, now, check_time)
	if not thr or not thr.away_pos then return nil, 99 end
	if self_info.rooted or self_info.coiled or (cfg.rupture_safe and self_info.ruptured) then
		return nil, 99
	end
	local dx = thr.away_pos.x - mx
	local dy = thr.away_pos.y - my
	local dl = math.sqrt(dx * dx + dy * dy)
	if dl < 1 then return nil, 99 end
	local ux, uy = dx / dl, dy / dl
	local safe_rad = thr.safe_rad or 165
	local d_line = thr.d_line or thr.area_offset or 0
	local ms = math.max(thr.ground and 1 or 150, NPC.GetMoveSpeed(me) or 310)
	local p_start = Vector(mx, my, mz or 0)
	local has_ft = GridNav and type(GridNav.IsTraversableFromTo) == "function"
	local has_tr = GridNav and type(GridNav.IsTraversable) == "function"
	local has_turn = type(NPC.GetTimeToFacePosition) == "function"
	local sides = { 1, -1 }
	local backup, backup_walk, backup_turn
	for i = 1, 2 do
		local s = sides[i]
		local need_walk = (s == 1) and math.max(35, safe_rad - d_line) or (safe_rad + d_line)
		local step_d = thr.ground and math.max(95, need_walk + 32) or math.max(220, need_walk + 80)
		local sx, sy = ux * s, uy * s
		local mid_x, mid_y = mx + sx * (step_d * 0.5), my + sy * (step_d * 0.5)
		local tx, ty = mx + sx * step_d, my + sy * step_d
		local blocked, possible = H.dodge_other_areas(thr, tx, ty, now)
		local mid_blocked, mid_possible = H.dodge_other_areas(thr, mid_x, mid_y, now)
		if not blocked and H.retreat_direction(mx,my,tx,ty) and not H.is_segment_in_danger_zone(me, mx, my, tx, ty, now, 24)
			and not (mid_blocked and not H.dodge_other_areas(thr, mx, my, now)) then
			local p_end = Vector(tx, ty, mz or 0)
			local nav_ok = true
			if has_ft then
				nav_ok = GridNav.IsTraversableFromTo(p_start, p_end, false) == true
			elseif has_tr then
				nav_ok = GridNav.IsTraversable(Vector(mid_x, mid_y, mz or 0)) == true and GridNav.IsTraversable(p_end) == true
			end
			if nav_ok then
				local turn_t = has_turn and (NPC.GetTimeToFacePosition(me, p_end) or 0) or 0
				if turn_t < 0 then turn_t = 0 elseif turn_t > 0.6 then turn_t = 0.6 end
				local walk_t = (need_walk / ms) + turn_t + ping + 0.06
				local fits = walk_t <= thr.rem
				if check_time and thr.collision then
					fits = H.line_clear(thr, mx, my, turn_t + ping + 0.035, sx * ms, sy * ms, step_d / ms, 14)
					if fits then walk_t = math.min(walk_t, thr.rem) end
				end
				if (not check_time or fits) and not H.crossing_line(thr, now, mx, my, turn_t + ping, sx*ms, sy*ms, step_d/ms) then
					if not possible and not mid_possible then return p_end, walk_t, turn_t end
					if not backup then backup, backup_walk, backup_turn = p_end, walk_t, turn_t end
				end
			end
		end
	end
	return backup, backup_walk or 99, backup_turn
end

function H.find_best_dodge_tree(me, thr, claw_range, mx, my, mz, ping, swap_t, enemies, now)
	local mp = Vector(mx, my, mz or 0)
	local trees = Trees and type(Trees.InRadius) == "function" and Trees.InRadius(mp, claw_range - 20, true) or {}
	local temps = TempTrees and type(TempTrees.InRadius) == "function" and TempTrees.InRadius(mp, claw_range - 20) or {}
	if #trees == 0 and #temps == 0 then return end
	local projectile = H.positive_special(state.ab.claw, "projectile_speed", 3000)
	local grapple = H.positive_special(state.ab.claw, "grapple_speed", 1800)
	local my_team = Entity.GetTeamNum(me)
	local has_turn = type(NPC.GetTimeToFacePosition) == "function"
	local has_tr = GridNav and type(GridNav.IsTraversable) == "function"
	local best_t = nil
	local best_p = nil
	local best_score = -999999
	local best_possible = false

	local function eval_tree(t)
		if not t or not Entity.IsEntity(t) then return end
		if Tree and type(Tree.IsActive) == "function" and not Tree.IsActive(t) then return end
		local tx, ty, tz = H.unit_xy(t)
		if not tx or not ty or not H.retreat_direction(mx,my,tx,ty) then return end
		local dx = tx - mx
		local dy = ty - my
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist < 220 or dist > claw_range then return end
		local ux, uy = dx / dist, dy / dist
		local land_x, land_y = tx, ty
		if H.dist2d_xy(land_x, land_y, thr.sx, thr.sy) < 280 then return end
		local tp = Vector(tx, ty, tz or 0)
		local turn_t = has_turn and (NPC.GetTimeToFacePosition(me, tp) or 0) or 0
		if turn_t < 0 then turn_t = 0 elseif turn_t > 0.6 then turn_t = 0.6 end
		local clear_t = 99

		if thr.kind == "linear" and thr.spd and thr.spd > 1 then
			local px_n = -thr.vy / thr.spd
			local py_n = thr.vx / thr.spd
			local fx_n = thr.vx / thr.spd
			local fy_n = thr.vy / thr.spd
			local side_sign = ((mx - (thr.cx or mx)) * px_n + (my - (thr.cy or my)) * py_n) >= 0 and 1 or -1
			local signed_dot = (ux * px_n + uy * py_n) * side_sign
			local abs_dot = math.abs(signed_dot)
			if abs_dot < 0.65 then return end
			local safe_rad = thr.safe_rad or 165
			local d_line = thr.d_line or 0
			local need_perp = (signed_dot >= 0) and math.max(90, safe_rad - d_line) or (safe_rad + d_line)
			local pull_dist = need_perp / abs_dot
			if dist < pull_dist then return end
			local along = ux * fx_n + uy * fy_n
			local eff_rem = (along < 0) and (thr.rem - ((-along) * pull_dist / thr.spd)) or thr.rem
			clear_t = turn_t + swap_t + ping + dist / projectile + pull_dist / grapple
			if thr.collision then
				local start = turn_t + swap_t + ping + (Ability.GetCastPoint(state.ab.claw, true) or 0) + dist / projectile
				if not H.line_clear(thr, mx, my, start, ux * grapple, uy * grapple, dist / grapple, 15) then return end
			elseif clear_t > eff_rem then return end
			local perp_l = math.abs((land_x - thr.sx) * (-thr.vy) + (land_y - thr.sy) * thr.vx) / thr.spd
			if perp_l < (safe_rad + 25) then return end
		elseif thr.kind == "cast" and thr.self_aoe then
			local cur_d = H.dist2d_xy(mx, my, thr.sx, thr.sy)
			local ox, oy = mx - thr.sx, my - thr.sy
			local along = ux * ox + uy * oy
			if cur_d > 1 and along < 0.60 * cur_d then return end
			local target_r = (thr.aoe_rad or 360) + 35
			if H.dist2d_xy(land_x, land_y, thr.sx, thr.sy) <= target_r then return end
			local pull_dist = math.max(90, math.sqrt(math.max(0, target_r * target_r - cur_d * cur_d + along * along)) - along)
			if dist < pull_dist then return end
			clear_t = turn_t + swap_t + ping + dist / projectile + pull_dist / grapple
			if clear_t > thr.rem then return end
		else
			return
		end

		local moving_at = turn_t + swap_t + ping + (Ability.GetCastPoint(state.ab.claw, true) or 0) + dist / projectile
		if H.crossing_line(thr, now, mx, my, moving_at, ux*grapple, uy*grapple, dist/grapple)
			or H.crossing_line(thr, now, mx, my, moving_at-swap_t, ux*grapple, uy*grapple, dist/grapple) then return end
		local blocked, possible = H.dodge_other_areas(thr, land_x, land_y, now)
		if blocked or H.is_segment_in_danger_zone(me, mx, my, land_x, land_y, now, 24, "claw") then return end
		if enemies then
			for i = 1, #enemies do
				local en = enemies[i]
				if H.is_valid_enemy_hero(en, my_team, false)
					and not NPC.HasState(en, Enum.ModifierState.MODIFIER_STATE_STUNNED)
					and not NPC.HasState(en, Enum.ModifierState.MODIFIER_STATE_HEXED)
				then
					local enx, eny = H.unit_xy(en)
					if enx and eny then
						local d_land = H.dist2d_xy(land_x, land_y, enx, eny)
						local d_cur = H.dist2d_xy(mx, my, enx, eny)
						if d_land < 280 and d_land < (d_cur - 40) then
							return
						end
					end
				end
			end
		end

		local trav_bonus = 0
		if has_tr and GridNav.IsTraversable(Vector(land_x, land_y, tz or 0)) then
			trav_bonus = 80
		end
		local score = -clear_t * 1000 - dist * 0.25 + trav_bonus
		if not best_t or (best_possible and not possible) or (best_possible == possible and score > best_score) then
			best_possible = possible
			best_score = score
			best_t = t
			best_p = tp
		end
	end

	for i = 1, #trees do
		eval_tree(trees[i])
	end
	for i = 1, #temps do
		eval_tree(temps[i])
	end
	return best_t, best_p
end

function H.dodge_landing_safe(thr, bx, by)
	local dx, dy = bx - thr.sx, by - thr.sy
	if thr.targeted then return dx * dx + dy * dy >= (thr.cast_break_dist or 460) ^ 2 end
	if thr.kind == "linear" then return math.abs(dy * thr.vx - dx * thr.vy) > (thr.safe_rad + 24) * thr.spd end
	if thr.fx then
		local along = math.max(0, math.min(thr.length, dx * thr.fx + dy * thr.fy))
		dx, dy = dx - along * thr.fx, dy - along * thr.fy
	end
	return not thr.aoe_rad or dx * dx + dy * dy > (thr.aoe_rad + 32) ^ 2
end

function H.dodge_other_areas(thr, bx, by, now)
	local possible = false
	for key, rec in pairs(state.dodge_casts) do
		if key ~= thr.key and now < rec.expire and not rec.melee and not rec.await_at then
			if rec.spec.self_aoe or rec.point_known or rec.point_x then
				local x, y = rec.point_x or rec.sx, rec.point_y or rec.sy
				if H.dist2d_xy(bx, by, x, y) <= rec.radius + 32 then return true end
			elseif rec.fx and not rec.spec.point then
				local along = math.max(0, math.min(rec.range, (bx - rec.sx) * rec.fx + (by - rec.sy) * rec.fy))
				if H.dist2d_xy(bx, by, rec.sx + rec.fx * along, rec.sy + rec.fy * along) <= rec.radius + 32 then return true end
			end
			if not possible and rec.spec.point and not rec.point_known and rec.fx and rec.range > 0 then
				local dx, dy = bx - rec.sx, by - rec.sy
				local along = math.min(rec.range, dx * rec.fx + dy * rec.fy)
				if along > 0 then
					local px, py = dx - rec.fx * along, dy - rec.fy * along
					possible = px * px + py * py <= (rec.radius + 32) ^ 2
				end
			end
		end
	end
	for key, lp in pairs(state.dodge_linear) do
		if key ~= thr.lin_key and H.dodge_linear_contact(lp, bx, by, now, 0.02, 0.85) then return true end
	end
	return false, possible
end

function H.line_echo(me, own, thr, now, ping, x, y, z, enemies, planned)
	local prep=state.stance=="sai" and H.ab_ready(state.ab.switch,0,now) and not H.switch_pending(now)
	if not cfg.dodge_echo or (state.stance~="katana" and not prep) or state.expected_stance or own.silenced or own.ruptured
		or own.rooted or own.coiled or own.invis or own.silver_edge_ready or H.save_order_blocked(me)
		or now < (state.cast_lock_until or 0) or H.is_any_kez_cast_phase(me)
		or now < (state.invis_guard_until or 0) or H.is_ab_in_phase(state.ab.claw)
		or (not planned and type(NPC.IsTurning)=="function" and NPC.IsTurning(me))
		or not GridNav or not GridNav.IsTraversable or not H.ab_enabled_in_ui("kez_echo_slash") then return end
	local q = state.ab.echo
	if not (prep and H.ab_off_cd(q,own.mana) or not prep and H.ab_ready(q, own.mana, now)) then return end
	local cp = Ability.GetCastPoint(q,true)
	if not cp or cp <= 0 or cp > 0.6 then return end
	local delay = ping + cp + 0.10 + (planned and planned.dt or 0) + (prep and math.max(0.11,ping+0.07) or 0)
	local tornado=thr.ab_name=="invoker_tornado"
	if (thr.edge or thr.rem) < delay + (tornado and 0.070 or 0.035) then return end
	local rot = Entity.GetRotation(me)
	local f = planned or rot and rot:GetForward()
	local norm = f and math.sqrt(f.x*f.x + f.y*f.y)
	if not norm or norm < 0.2 then return end
	local fx,fy = f.x/norm,f.y/norm
	local d = H.positive_special(q,"travel_distance",250)
	local tx,ty = x+d*fx, y+d*fy
	if tornado then
		local aim=state.dodge_linear[thr.lin_key]
		if aim and aim.aim_at and (-fx*thr.vx-fy*thr.vy)<0.035*thr.spd then return end
		if H.dodge_user_busy(me,now,tx,ty,true) then return end
	end
	if not H.retreat_direction(x,y,tx,ty) then return end
	if thr.kind == "linear" then
		if not thr.collision or math.abs((ty-thr.sy)*thr.vx - (tx-thr.sx)*thr.vy) / thr.spd <= thr.collision+16 then return end
		if not H.line_clear(thr,x,y,delay-0.045,fx*d/0.08,fy*d/0.08,0.08,12) then return end
		if tornado and not H.line_clear(thr,x,y,delay+0.022,fx*d/0.10,fy*d/0.10,0.10,16) then return end
	elseif thr.kind ~= "cast" or not thr.self_aoe or not thr.aoe_rad
		or H.dist2d_xy(tx,ty,thr.sx,thr.sy) <= thr.aoe_rad + 48 then return end
	local pos = Vector(tx,ty,z or 0)
	if not GridNav.IsTraversable(pos) or H.is_segment_in_danger_zone(me, x,y,tx,ty,now,40,"echo")
		or H.count_capable_threats_at(me,tx,ty,z,600) > H.count_capable_threats_at(me,x,y,z,600)
		or not H.dodge_safe_corridor(me,thr,now,x,y,tx,ty,z,nil)
		or H.crossing_line(thr,now,x,y,delay-0.045,fx*d/0.08,fy*d/0.08,0.08)
		or H.echo_line_blocked(me,own,q,now,x,y,fx,fy,delay) then return end
	return pos
end

function H.aim_tornado_echo(me, own, thr, now, ping, x,y,z,enemies)
	local line=state.dodge_linear[thr.lin_key]
	if not line or not line.tornado_main or line.tornado_try or not thr.edge or not thr.collision
		or not cfg.dodge_echo or not H.ab_enabled_in_ui("kez_echo_slash") or not H.ab_ready(state.ab.echo,own.mana,now)
		or state.stance~="katana" or state.expected_stance or own.invis or own.silenced or own.ruptured
		or own.rooted or own.coiled or own.silver_edge_ready or H.save_order_blocked(me) or H.is_any_kez_cast_phase(me)
		or now<(state.cast_lock_until or 0) or not H.is_valid_enemy_hero(thr.src,Entity.GetTeamNum(me),false)
		or not GridNav or not GridNav.IsTraversable or type(NPC.GetTimeToFacePosition)~="function" then return end
	local cp=Ability.GetCastPoint(state.ab.echo,true)
	if not cp or cp<=0 or thr.edge<cp+ping+0.17 then return end
	local ep=H.line_echo(me,own,thr,now,ping,x,y,z,enemies)
	if ep and (ep.x-x)*thr.vx+(ep.y-y)*thr.vy<=0 then return "ready" end
	if line.aim_at then
		if now<line.aim_until and state.orders.serial==line.aim_seq and not ep then return "turn" end
		return ep and "ready" or nil
	end
	if thr.edge<cp+2*ping+0.235 then return ep and "ready" or nil end
	local dx,dy=thr.vx/thr.spd,thr.vy/thr.spd
	local d=H.positive_special(state.ab.echo,"travel_distance",250)
	local side=thr.offset>=0 and 1 or -1
	local aim, best
	for i=1,2 do
		local cross=math.max(0.20,(thr.collision+23-side*thr.offset)/d)
		if cross<0.999 then
			local along=math.sqrt(1-cross*cross)
			local fx,fy=-dx*along-dy*cross*side,-dy*along+dx*cross*side
			local p=Vector(x+fx*88,y+fy*88,z or 0)
			local t=NPC.GetTimeToFacePosition(me,p)
			if t and t>=0 and t<0.25 and (not best or t<best) and GridNav.IsTraversable(p)
				and H.line_echo(me,own,thr,now,ping,x,y,z,enemies,{x=fx,y=fy,dt=t+ping+0.04}) then
				aim,best=p,t
			end
		end
		side=-side
	end
	if aim and H.issue_move(me,aim,now,"dodge_align_echo") then
		line.aim_at,line.aim_until,line.aim_seq=now,now+best+ping+0.08,state.orders.serial
		line.defense_reason="align_Q"
		return "turn"
	end
	return ep and "ready" or nil
end

function H.dodge_blink_target(me, thr, mx, my, mz, max_r, now, ping)
	local reach = max_r - 20
	if reach < 100 then return end
	local dx, dy = thr.away_pos.x - mx, thr.away_pos.y - my
	local dl = math.sqrt(dx * dx + dy * dy)
	if dl < 1 and state.fountain_pos then
		dx, dy = state.fountain_pos.x - mx, state.fountain_pos.y - my
		dl = math.sqrt(dx * dx + dy * dy)
	end
	if dl < 1 then dx, dy, dl = 1, 0, 1 end
	local nx, ny = dx / dl, dy / dl
	local wd = math.max(450, dl)
	if thr.targeted or (thr.aoe_rad and not thr.fx) then
		local radius = thr.targeted and thr.cast_break_dist or thr.aoe_rad
		wd = math.max(wd, radius - H.dist2d_xy(mx, my, thr.sx, thr.sy) + 70)
	end
	wd = math.min(reach, wd)
	local backup
	local function candidate(ux, uy, d)
		local x, y = mx + ux * d, my + uy * d
		if not H.retreat_direction(mx,my,x,y) or not H.dodge_landing_safe(thr, x, y) then return end
		local blocked, possible = H.dodge_other_areas(thr, x, y, now)
		if blocked or H.is_pos_in_danger_zone(me, x, y, now, 24) then return end
		local bp = Vector(x, y, mz or 0)
		if GridNav and type(GridNav.IsTraversable) == "function" and not GridNav.IsTraversable(bp) then return end
		local turn = type(NPC.GetTimeToFacePosition) == "function" and NPC.GetTimeToFacePosition(me, bp) or 0
		if (turn or 0) + ping + 0.02 > (thr.edge or thr.rem) then return end
		if possible then
			backup = backup or bp
			return
		end
		return bp
	end
	local lateral = thr.kind == "linear" or thr.fx
	local point = candidate(nx, ny, wd)
	if not point and lateral then point = candidate(-nx, -ny, wd) end
	if not point and wd < reach - 1 then
		point = candidate(nx, ny, reach)
		if not point and lateral then point = candidate(-nx, -ny, reach) end
	end
	if not point and thr.fx then
		point = candidate(-thr.fx, -thr.fy, reach) or candidate(thr.fx, thr.fy, reach)
	elseif not point and not lateral then
		local k = math.sqrt(0.5)
		point = candidate((nx - ny) * k, (ny + nx) * k, reach) or candidate((nx + ny) * k, (ny - nx) * k, reach)
	end
	return point or backup
end

do
	local function ready(me, own, now, after_move)
		local gap = (state.orders.next_order_at or 0) - now
		if gap > 0 and not (after_move and gap <= 0.025 and state.orders.last_action == "move") then return nil, "previous_order" end
		local prep=after_move and state.stance=="sai" and H.ab_ready(state.ab.switch,0,now) and not H.switch_pending(now)
		if (state.stance ~= "katana" and not prep) or state.expected_stance then return nil, "wrong_stance" end
		if own.silenced or own.rooted or own.coiled
			or own.ruptured or own.invis or own.silver_edge_ready or own.debuff_immune or own.satanic_active then return nil, "protected_or_controlled" end
		if now < (state.save_active_until or 0) or now < (state.invis_guard_until or 0)
			or now < (state.cast_lock_until or 0)
			or (not after_move and now < (state.manual_pause_until or 0)) or now < (state.claw_flight_until or 0)
			or (not after_move and H.is_umbrella_dodger_enabled()) or H.is_umbrella_lh_busy()
			or H.defense_busy(me, now, after_move) or H.save_order_blocked(me)
			or H.is_any_kez_cast_phase(me) or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
			or NPC.HasModifier(me, "modifier_ringmaster_wheel_mesmerize_pull")
			or NPC.HasModifier(me, "modifier_dazzle_shallow_grave") or NPC.HasModifier(me, "modifier_oracle_false_promise_timer")
			or NPC.HasModifier(me, "modifier_item_aeon_disk_buff") or NPC.HasModifier(me, "modifier_kez_ravens_veil_invis")
			or not GridNav or type(GridNav.IsTraversable) ~= "function"
			or type(NPC.GetTimeToFacePosition) ~= "function"
			or (not after_move and (type(NPC.IsTurning) ~= "function" or NPC.IsTurning(me))) then return nil, "busy_or_locked" end
		local claw = state.ab.claw
		if not H.ab_enabled_in_ui("kez_grappling_claw") then return nil, "claw_disabled" end
		if (prep and H.ab_off_cd(claw,own.mana) or not prep and H.ab_ready(claw, own.mana, now))
			and not H.is_ab_in_phase(claw) then return claw end
		return nil, "claw_not_ready"
	end

	function H.dodge_safe_corridor(me, thr, now, mx, my, ex, ey, ez, enemies, target)
		if H.is_segment_in_danger_zone(me, mx, my, ex, ey, now, 48, "claw") then return false end
		local team = Entity.GetTeamNum(me)
		local dx, dy = ex - mx, ey - my
		local len2 = dx * dx + dy * dy
		if len2 < 1 then return false end
		local function near(u, r)
			local x, y = H.unit_xy(u)
			if not x then return true end
			local t = math.max(0, math.min(1, ((x - mx) * dx + (y - my) * dy) / len2))
			return H.dist2d_xy(mx + dx * t, my + dy * t, x, y) <= r
		end
		local exposed = 0
		for i = 1, enemies and #enemies or 0 do
			local u = enemies[i]
			if u ~= target and H.is_valid_enemy_hero(u, team, false) then
				if not target then
					if near(u, 380) then return false end
				elseif not NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_STUNNED)
					and not NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_HEXED)
					and not NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) then
					local ux, uy = H.unit_xy(u)
					if not ux then return false end
					local before, after = H.dist2d_xy(mx,my,ux,uy), H.dist2d_xy(ex,ey,ux,uy)
					if after < 700 then
						exposed = exposed + 1
						if exposed > 1 then return false end
					end
					if after + 60 < before and (after < 430 or near(u,190)) then return false end
					if NPC.IsAttacking(u) and after <= (NPC.GetAttackRange(u) or 150) + (NPC.GetAttackRangeBonus(u) or 0) + 72 then return false end
				end
			end
		end
		if NPCs and type(NPCs.InRadius) == "function" and type(NPC.IsTower) == "function" then
			local units = NPCs.InRadius(Vector(ex, ey, ez or 0), 1100 + math.sqrt(len2), team, Enum.TeamType.TEAM_ENEMY, true, true)
			for i = 1, units and #units or 0 do
				local u = units[i]
				if NPC.IsTower(u) and Entity.IsAlive(u) and near(u, math.max(700, NPC.GetAttackRange(u) or 0) + 80) then return false end
			end
		end
		for i = 1, 4 do
			local blocked, possible = H.dodge_other_areas(thr, mx + dx * i / 4, my + dy * i / 4, now)
			if blocked or possible then return false end
		end
		return true
	end

	function H.note_tornado(line, src, full, short)
		local file = H.dodge_file(full ~= "" and full or short)
		if not src or (file ~= "invoker_tornado" and file ~= "invoker_tornado_ti6") then return end
		line.tornado_main = true
		line.tornado_press = state.active_mode == "COMBO" and state.press_seq or nil
	end

	function H.tornado_front(me, line)
		local src = line.src
		if not H.is_valid_enemy_hero(src, Entity.GetTeamNum(me), false) or NPC.GetUnitName(src) ~= "npc_dota_hero_invoker" then return end
		local ab = NPC.GetAbility(src, "invoker_tornado")
		if not ab or not Entity.IsAbility(ab) or (Ability.GetLevel(ab) or 0) <= 0 then return end
		local r = Ability.GetLevelSpecialValueFor(ab, "area_of_effect", -1)
		local inferred = (not r or r == 0) and line.tornado_main and math.abs(line.spd - 1000) <= 20
		if inferred then r = 200 end
		local speed = H.positive_special(ab, "travel_speed", 1000)
		if type(r) ~= "number" or not (r >= 150 and r <= 360) or math.abs(speed-line.spd) > 20 then return end
		line.front_radius, line.tornado_estimated = r, inferred
		line.tornado_outer = math.max(r, 200 + H.line_aoe_bonus(src))
		local hull = math.max(24, type(NPC.GetHullRadius) == "function" and NPC.GetHullRadius(me) or 0)
		line.line_radius = math.max(LINEAR_SPELL_RAD.invoker_tornado, line.tornado_outer + hull)
	end

	local function timing(me, thr, claw, ping, dist, target_speed, turn, now)
		local line = state.dodge_linear[thr.lin_key]
		local radius, speed = line.front_radius, thr.spd
		local cp = Ability.GetCastPoint(claw, true)
		if not radius or radius < 180 or radius > 300 or speed < 900 or speed > 1100
			or not thr.edge or not thr.latest or thr.d_line > radius * 0.73
			or not turn or turn < 0 or turn > 0.23 or not cp or cp < 0 or cp > 0.08 then return false end
		local launch = turn + cp + ping
		local drift = NPC.IsRunning(me) and (NPC.GetMoveSpeed(me) or 0) * ping or 0
		local projectile = H.positive_special(claw, "projectile_speed", 3000)
		if NPC.IsRunning(me) and thr.d_line > 32 then
			local rot = Entity.GetRotation(me)
			local f = rot and rot:GetForward()
			if not f then return false end
			local px, py = H.unit_xy(me)
			local side = (f.y*thr.vx - f.x*thr.vy) / speed
			if thr.offset * side > 0 and H.line_clear(thr,px,py,0,
				f.x * NPC.GetMoveSpeed(me), f.y * NPC.GetMoveSpeed(me), thr.rem + 0.12,12) then return false end
		end
		local flight = (dist - drift - 24 - target_speed * launch) / (projectile + target_speed)
		local attach = math.max(0, turn - 0.02) + cp + flight
		local latest = thr.latest
		local motion = state.tick_cache.line_motion
		local closing = motion and motion.vx and motion.t == now and -(motion.vx*thr.vx+motion.vy*thr.vy)/speed or 0
		if drift > 0 and closing > 0.75 * (NPC.GetMoveSpeed(me) or 0) then
			local across = math.abs(motion.vy*thr.vx - motion.vx*thr.vy) / speed
			local offset = thr.d_line + across * ping + 3
			if offset < radius then latest = math.min(latest, thr.rem - math.sqrt(radius*radius-offset*offset) / speed + 0.002) end
		end
		local step = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick()
		if type(step) ~= "number" or step < 0.005 or step > 0.05 then step = 1/30 end
		local guard = math.max(0.055, step * (1 + math.max(0, closing / speed)))
		local first = latest - attach + math.max(0.018, math.min(0.035, flight * 0.18))
		local last = thr.edge - launch - guard
		if last < 0 or first > 0.65 or first > last then return false end
		if first > 0 and last-first < step and not NPC.IsRunning(me) and target_speed == 0 then
			if math.ceil((first - 0.0001)/step)*step > last+0.0001 then return false end
		end
		return true, first > 0
	end

	function H.keep_tornado_claw(enemy, now)
		local tc = state.tick_cache
		if tc.tornado_at ~= now or not tc.tornado_key then return false end
		local line = state.dodge_linear[tc.tornado_key]
		return line and line.src == enemy and state.target == enemy and state.active_mode == "COMBO" and not H.slot_steps_active()
	end

	function H.try_tornado_claw(me, own, now, thr, enemies)
		local src = thr.src
		local lp = state.dodge_linear[thr.lin_key]
		if not lp or not lp.tornado_main or not lp.front_radius or lp.tornado_try or lp.accel or lp.src ~= src
			or now < lp.created_at or now >= lp.expires_at then return false end
		if state.active_mode and (state.active_mode ~= "COMBO" or H.slot_steps_active()
			or (state.target and src ~= state.target) or state.target_lost_at) then lp.defense_reason = "mode_or_target" return false end
		if not src or NPC.HasModifier(me, "modifier_ringmaster_wheel_debuff")
			or not H.is_valid_enemy_hero(src, Entity.GetTeamNum(me), false) or NPC.GetUnitName(src) ~= "npc_dota_hero_invoker"
			or (type(NPC.IsVisible) == "function" and not NPC.IsVisible(src)) then lp.defense_reason = "invalid_invoker" return false end
		for key, p in pairs(state.dodge_pending) do
			if key ~= thr.key or not (p.walk or p.echo_missed) or p.interrupted then lp.defense_reason = "pending_defense" return false end
		end
		local ping = H.get_ping()
		if ping > 0.14 then lp.defense_reason = "latency" return false end
		local claw, reason = ready(me, own, now, true)
		if not claw then lp.defense_reason = reason return false end
		local mx, my, mz = H.unit_xy(me)
		local ex, ey, ez = H.unit_xy(src)
		if not mx or not ex or H.dodge_user_busy(me, now, ex, ey, true) then lp.defense_reason = "manual_or_position" return false end
		local speed = math.max(0, NPC.GetMoveSpeed(src) or 0)
		if H.dist2d_xy(ex, ey, lp.ox, lp.oy) > 155 + speed * (now - lp.created_at) then lp.defense_reason = "caster_moved" return false end
		local dist = H.dist2d_xy(mx, my, ex, ey)
		local target_speed = NPC.IsRunning(src) and speed or 0
		local turn = NPC.GetTimeToFacePosition(me, Entity.GetAbsOrigin(src))
		if not turn or dist < 1 or dist + target_speed * (ping + turn) > H.eff_cast_range(me, claw) - 12 then
			lp.defense_reason = "claw_range"
			return false
		end
		local ok, wait = timing(me, thr, claw, ping, dist, target_speed, turn, now)
		if not ok then lp.defense_reason = "no_attachment_window" return false end
		if state.active_mode == "COMBO" and cfg.target_mode == 2 then
			local pos = Input.GetWorldCursorPos()
			if not pos or H.dist2d_xy(pos.x, pos.y, ex, ey) > math.min(300, cfg.cursor_radius or 750) then lp.defense_reason = "cursor" return false end
		end
		local tornado = NPC.GetAbility(src, "invoker_tornado")
		local damage = H.positive_special(tornado, "base_damage", 70) + H.positive_special(tornado, "wex_damage", 240)
		if own.hp <= damage + math.max(100, (H.estimate_attack_dmg(src, me))) or own.hp_pct <= 28 then
			lp.defense_reason = "unsafe_hp"
			return false
		end
		local info = H.inspect_enemy(me, src, now)
		if info.invuln or info.untargetable or info.out_of_game or info.ethereal or info.linken or info.lotus or info.blade_mail
			or info.debuff_immune or info.no_damage or info.borrowed or info.has_dispellable_save or info.moving_banish
			or H.contact_risk(me, src, own, now, "kez_grappling_claw", dist, info) then lp.defense_reason = "protected_target" return false end
		local land = H.positive_special(claw, "land_distance", 75) / dist
		local x, y = ex + (mx - ex) * land, ey + (my - ey) * land
		if not GridNav.IsTraversable(Vector(x, y, ez or 0))
			or not H.dodge_safe_corridor(me, thr, now, mx, my, ex, ey, ez, enemies, src) then
			lp.defense_reason = "unsafe_landing"
			return false
		end
		local flight = turn + ping + dist / H.positive_special(claw, "projectile_speed", 3000)
		local grapple = H.positive_special(claw, "grapple_speed", 1800)
		if H.crossing_line(thr, now, mx, my, flight, (ex-mx)*grapple/dist, (ey-my)*grapple/dist, dist/grapple) then lp.defense_reason = "crossing" return false end
		if target_speed > 0 then
			local rot = Entity.GetRotation(src)
			local f = rot and rot:GetForward()
			if not f then lp.defense_reason = "target_motion" return false end
			local shift = math.min(340, target_speed * (turn + ping + dist / H.positive_special(claw, "projectile_speed", 3000)
				+ dist / H.positive_special(claw, "grapple_speed", 1800)))
			local px, py = ex + shift*f.x, ey + shift*f.y
			if not GridNav.IsTraversable(Vector(px, py, ez or 0))
				or not H.dodge_safe_corridor(me, thr, now, mx, my, px, py, ez, enemies, src) then lp.defense_reason = "future_landing" return false end
		end
		if next(state.incoming) and H.protect_before_echo(me,own,now,thr.latest or thr.rem,ping) then return true end
		if state.stance=="sai" then
			lp.defense_reason = "switch_window"
			if not wait or thr.edge < turn+ping+math.max(0.11,ping+0.07)+0.085 then return false end
			local st=H.want_stance(me,"katana",now)
			return st=="swapped" or st=="wait"
		end
		if wait then
			local tc = state.tick_cache
			tc.tornado_at, tc.tornado_key = now, thr.lin_key
			lp.defense_reason = "wait_claw"
			return false, true
		end
		if not H.issue_cast_target(claw, src, now, false, "dodge_tornado_claw") then lp.defense_reason = "order_rejected" return false end
		lp.tornado_try, lp.trial_at, lp.trial_mana = claw, now, own.mana
		lp.trial_check = now + turn + (Ability.GetCastPoint(claw,true) or 0) + ping + 0.06
		state.tick_cache.tornado_trial = thr.lin_key
		lp.defense_reason = "order_claw"
		H.defense_log(now, "ORDER", "invoker_tornado", "W_invoker", thr.edge)
		if cfg.debug_trace then
			H.defense_log(now, "CHECK", "invoker_tornado",
				string.format("W_turn=%.3f cast=%.3f rtt=%.3f flight=%.3f", turn, Ability.GetCastPoint(claw,true), ping, flight-turn-ping), thr.latest)
		end
		state.orders.sent[claw] = math.max(state.orders.sent[claw], now + thr.rem + 0.05)
		H.dodge_clear_pending(thr.key)
		state.dodge_save_grace_until = math.max(state.dodge_save_grace_until or 0, now + thr.rem + 0.08)
		state.dodge_last_at = now
		return true
	end

	function H.try_wheel_claw(me, own, now, wheel, when, rem, radius)
		local tc = state.tick_cache
		local last = tc.wheel_claw
		if last and last.unit == wheel and (last.when == when or now - last.at < 0.35) then return false end
		local ping = H.get_ping()
		if rem < 0.25 + ping or ping > 0.10 or radius < 500 or radius > 700 then return false end
		local claw = ready(me, own, now)
		if not claw then return false end
		local mx, my, mz = H.unit_xy(me)
		local wx, wy = H.unit_xy(wheel)
		local range = H.eff_cast_range(me, claw)
		local cp = Ability.GetCastPoint(claw, true)
		if not mx or not wx or range < 400 or not cp or cp < 0 then return false end
		local thr = { kind = "cast", self_aoe = true, sx = wx, sy = wy, aoe_rad = radius, rem = rem - 0.045 - cp }
		local enemies = Heroes.InRadius(Vector(mx, my, mz or 0), range + 400, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, true, true)
		local tree, p = H.find_best_dodge_tree(me, thr, range, mx, my, mz, ping, 0, enemies, now)
		if not tree or not p or not Tree or type(Tree.IsActive) ~= "function" or not Tree.IsActive(tree)
			or not H.dodge_safe_corridor(me, thr, now, mx, my, p.x, p.y, p.z, enemies) then return false end
		local d = H.dist2d_xy(mx, my, p.x, p.y)
		local turn = NPC.GetTimeToFacePosition(me, p)
		if d < 1 or not turn or turn < 0 or turn > 0.6 or d > range - 20 then return false end
		local before = Vector(p.x + (mx - p.x) * 55 / d, p.y + (my - p.y) * 55 / d, p.z or 0)
		if not GridNav.IsTraversable(before) or H.dist2d_xy(before.x, before.y, wx, wy) <= radius + 24 then return false end
		if not H.issue_cast_tree(me, claw, tree, p, now, "dodge_ringmaster_wheel_claw") then return false end
		tc.wheel_claw = { unit = wheel, when = when, at = now }
		state.pending_atk_until = 0
		state.dodge_last_at = now
		return true
	end
end

local function note_cyclone(me, ab, now, ping)
	local expected = now + ping + math.max(0, Ability.GetCastPoint(ab, true) or 0)
	local until_at = expected + 0.34
	state.orders.sent[ab] = math.max(state.orders.sent[ab] or 0, until_at)
	state.tick_cache.cyclone_probe = {
		me = me, ab = ab, name = Ability.GetName(ab), last = now,
		verify = expected + 0.09, deadline = expected + 0.13, until_at = until_at,
	}
end

local function cyclone_wait(me, own, now, threats)
	local p = state.tick_cache.cyclone_probe
	if not p then return false end
	if p.me ~= me or now < p.last then
		state.tick_cache.cyclone_probe = nil
		return false
	end
	if NPC.HasModifier(me, "modifier_eul_cyclone") or NPC.HasModifier(me, "modifier_wind_waker") then
		p.active = true
		return true
	end
	if p.active or now >= p.until_at then
		state.tick_cache.cyclone_probe = nil
		return false
	end
	if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) then return true end
	local valid = Entity.IsAbility(p.ab) and NPC.GetItem(me, p.name, true) == p.ab
		and (not Item.IsItemEnabled or Item.IsItemEnabled(p.ab))
	if valid and (Ability.GetCooldown(p.ab) or 0) > 0.05 then return true end
	local waiting = now < p.deadline
	if not threats then return waiting end
	if not waiting and #threats < 2 then return false end
	local ping = H.get_ping()
	local step = H.clamp(now - p.last, 0.034, 0.067)
	p.last = now
	local latest = ping + 0.022 + step
	local reserve = latest
	local dance = cfg.dodge_use_raptor and not own.silenced and not own.invis and H.ab_enabled_in_ui("kez_raptor_dance")
		and H.ab_off_cd(state.ab.raptor, own.mana)
	local swap = state.stance == "sai" and dance and math.max(ping, 0.035) + step or 0
	local window = dance and (H.dodge_special(state.ab.raptor, "invuln_period", 0.20) + ping) * 0.75 or 0
	if not valid or now >= p.verify then reserve = math.max(reserve, math.min(0.18, window)) end
	local pierce, due
	local at, through = math.huge, math.huge
	for i = 1, #threats do
		local thr = threats[i]
		local t = thr.edge or thr.rem
		thr.await_cyclone = waiting and (t < ping + 0.02 or t > reserve + (thr.pierce and swap or 0))
		if not thr.await_cyclone then due = true end
		if t >= ping + 0.02 then
			at = math.min(at, t)
			if thr.pierce and t < through then pierce, through = i, t end
		end
	end
	if due or not waiting then
		if pierce and through <= at + 0.034 and dance and not threats[1].pierce then
			if through > window and at > latest then return true end
			if through <= window then
				threats[pierce].await_cyclone = false
				threats[1], threats[pierce] = threats[pierce], threats[1]
			end
		end
		return false
	end
	for _, hit in pairs(state.incoming) do
		local t = hit.impact_at - now
		if t >= ping + 0.02 and t <= latest and H.allow_auto_parry() and H.ab_off_cd(state.ab.parry, own.mana) then
			return true, true
		end
	end
	return true
end

do
	local minor = {
		invoker_sun_strike=590,
		windrunner_powershot=530, morphling_waveform=460, magnataur_shockwave=455, tusk_ice_shards=355, shadow_demon_shadow_poison=160, necrolyte_death_pulse=340, rubick_fade_bolt=370,
		visage_soul_assumption=650, bounty_hunter_shuriken_toss=420, medusa_mystic_snake=700,
		phantom_assassin_stifling_dagger=650, queenofpain_shadow_strike=420,
		skywrath_mage_concussive_shot=360, hoodwink_acorn_shot=500,
	}
	local light = {visage_soul_assumption=true,rubick_fade_bolt=true,necrolyte_death_pulse=true}
	function H.defer_light_hit(own,threats)
		local budget = 0
		for i=1,#threats do
			local t = threats[i]
			if t.kind == "proj" and light[t.ab_name] then budget=budget+minor[t.ab_name] end
		end
		if budget<=0 or own.hp_pct<=45 or own.hp<=budget*1.5 then return end
		local kept=0
		for i=1,#threats do
			local t=threats[i]
			if t.kind~="proj" or not light[t.ab_name] then
				kept=kept+1
				threats[kept]=t
			end
		end
		for i=#threats,kept+1,-1 do threats[i]=nil end
	end
	function H.dodge_commit(own, thr, threats)
		local budget = thr.budget or minor[thr.ab_name]
		if not budget then return true end
		local hp = own.hp
		for i=1,#threats do
			local other = threats[i]
			if other ~= thr then
				if not minor[other.ab_name] then return false end
				hp = hp - (other.budget or minor[other.ab_name])
			end
		end
		return hp <= budget or own.hp_pct <= 32
	end
end

local function parry_has_concurrent_threat(thr, threats)
	if not threats then return false end
	local window = thr.rem + 0.45
	for i = 1, #threats do
		local other = threats[i]
		if other ~= thr and (other.edge or other.rem or math.huge) <= window then
			if other.kind ~= "proj" or not other.parryable then
				return true
			end
			if other.src ~= thr.src then
				return true
			end
		end
	end
	return false
end

function H.parry_proj_reserved(me, own, thr, threats, now, ping, stance)
	local rec, parry = thr.projectile, state.ab.parry
	if not rec or thr.kind ~= "proj" or not thr.parryable or rec.manual_takeover or rec.parry_short
		or (rec.parry_attempts or 0) > 0 or not H.allow_auto_parry() or own.silenced
		or not H.ab_off_cd(parry, own.mana) or now < (state.tick_cache.manual_guard or 0)
		or H.is_any_kez_cast_phase(me) or H.save_order_blocked(me)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
		or thr.rem <= 0.35 + ping or thr.rem > 1.25 + ping then
		return false
	end
	if parry_has_concurrent_threat(thr, threats) then return false end
	if stance == "sai" then
		return H.ab_ready(parry, own.mana, now)
	end
	if stance ~= "katana" then return false end
	local mode = cfg.parry_swap_mode or 0
	if mode == 2 or (mode == 1 and not own.has_scepter) then return false end
	local out = NetChannel and type(NetChannel.GetAvgLatency) == "function" and NetChannel.GetAvgLatency(Enum.Flow.FLOW_OUTGOING)
	if type(out) ~= "number" or out < 0 or out > ping then out = ping end
	local _, _, mz = H.unit_xy(me)
	local pos = Vector(rec.fx or thr.sx, rec.fy or thr.sy, mz or 0)
	local turn = type(NPC.GetTimeToFacePosition) == "function" and (NPC.GetTimeToFacePosition(me, pos) or 0) or 0
	if type(turn) ~= "number" or turn < 0 then turn = 0 end
	if turn > 0.25 then turn = 0.25 end
	local tick = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick()
	if type(tick) ~= "number" or tick < 1/30 or tick > 0.067 then tick = 1/30 end
	local refresh = (math.ceil(ping / tick - 0.00001) + 1) * tick
	if out + 0.02 + turn + refresh > 0.35 + ping then return false end
	if rec.parry_swap then
		return state.expected_stance == "sai" and now < rec.parry_swap + ping + 0.12
	end
	return H.ab_ready(state.ab.switch, 0, now)
end

function H.parry_projectile(me, own, thr, now, ping, stance, z, threats)
	local tc, rec, parry = state.tick_cache, thr.projectile, state.ab.parry
	if not rec or not thr.parryable or not H.allow_auto_parry() or own.silenced
		or (rec.parry_attempts and (rec.parry_attempts >= 2 or stance ~= "sai"))
		or not H.ab_off_cd(parry, own.mana) or now < (tc.manual_guard or 0)
		or (rec.parry_swap and rec.parry_swap <= (tc.parry_cancel_at or -1))
		or H.is_any_kez_cast_phase(me) or H.save_order_blocked(me)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
		or thr.rem > 0.35 + ping then return false end
	if parry_has_concurrent_threat(thr, threats) then return false end
	local out = NetChannel and type(NetChannel.GetAvgLatency) == "function" and NetChannel.GetAvgLatency(Enum.Flow.FLOW_OUTGOING)
	if type(out) ~= "number" or out < 0 or out > ping then out = ping end
	local pos = Vector(rec.fx or thr.sx, rec.fy or thr.sy, z or 0)
	local turn = type(NPC.GetTimeToFacePosition) == "function" and (NPC.GetTimeToFacePosition(me, pos) or 0) or 0
	if type(turn) ~= "number" or turn < 0 then turn = 0 end
	if turn > 0.25 then turn = 0.25 end
	local lead = out + 0.02 + turn
	if thr.rem < lead then return false end
	if stance ~= "sai" then
		local mode = cfg.parry_swap_mode or 0
		if mode == 2 or (mode == 1 and not own.has_scepter) then return false end
		if rec.parry_swap then
			return state.expected_stance == "sai" and now < rec.parry_swap + ping + 0.12
		end
		if stance ~= "katana" then return false end
		local tick = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick()
		if type(tick) ~= "number" or tick < 1/30 or tick > 0.067 then tick = 1/30 end
		local refresh = (math.ceil(ping / tick - 0.00001) + 1) * tick
		if thr.rem < lead + refresh then
			if not rec.parry_short then H.defense_log(now, "SKIP", thr.ab_name, "short_for_D", thr.rem) end
			rec.parry_short = true
			return false
		end
		if H.want_stance(me, "sai", now) ~= "swapped" then return false end
		rec.parry_swap = now
		H.defense_log(now, "ORDER", thr.ab_name, "D_parry", thr.rem)
		return true
	end
	if not H.ab_ready(parry, own.mana, now) then return false end
	if not H.issue_cast_pos(parry, pos, now, false, "dodge_parry_" .. thr.ab_name) then return false end
	rec.parry_attempts = (rec.parry_attempts or 0) + 1
	local expected = now + ping + (Ability.GetCastPoint(parry, true) or 0)
	local verify = math.min(expected + 0.055, now + thr.rem - (out + 0.02) - 1/30)
	rec.parry_probe = { ab = parry, at = now, serial = state.orders.serial, lock = state.orders.sent[parry],
		cost = Ability.GetManaCost(parry) or 0, mana = own.mana,
		verify = math.max(expected + 0.015, verify), response = rec.response }
	state.parry_started_at, state.parry_procced_at, state.parry_expected_at = now, -999, now + thr.rem
	state.parry_src, state.parry_kind = thr.src, "proj"
	state.parry_external, state.parry_own = false, true
	H.defense_log(now, "ORDER", thr.ab_name, "E_parry", thr.rem)
	return true, true
end

function H.tick_auto_dodge(me, now, escape_walk, urgent_limit)
	if not cfg.auto_dodge then
		state.dodge_move_until = 0
		if state.dodge_casts and next(state.dodge_casts) ~= nil then state.dodge_casts = {} end
		if state.dodge_pending and next(state.dodge_pending) ~= nil then state.dodge_pending = {} end
		if next(state.dodge_projs) ~= nil then state.dodge_projs = {} end
		if next(state.dodge_linear) ~= nil then state.dodge_linear = {} end
		if next(state.dodge_handled) ~= nil then state.dodge_handled = {} end
		if next(state.cast_phase_at) ~= nil then state.cast_phase_at = {} end
		if next(state.hook_watch) ~= nil then state.hook_watch = {} end
		if next(state.hook_particles) ~= nil then state.hook_particles = {} end
		state.dodger_yield = nil
		return false
	end
	local ab = H.refresh_abilities(me, now)
	local self_info = H.inspect_self(me, now)
	if self_info.in_fountain or self_info.raptor_active or self_info.stunned or self_info.hexed or self_info.parrying or H.is_self_channeling_or_tp(me) then
		return false
	end
	local ext = state.orders.external
	local ext_move = ext and ext.dodger_move and now >= ext.at and now - ext.at <= 0.30
	local watch = state.return_watch
	local special = (watch and (watch["modifier_disruptor_glimpse"] or watch["modifier_kunkka_x_marks_the_spot"]))
	if not special and (cfg.dodge_tornado or cfg.dodge_tornado_claw) then
		for _, line in pairs(state.dodge_linear) do
			if line.tornado_main and line.front_radius then special = true break end
		end
	end
	local user_busy = now < (state.manual_pause_until or 0) or (special and H.dodge_user_busy(me, now))
	local move = user_busy and state.tick_cache.manual_move
	local moving_parry = move and now >= move.at and now-move.at <= 0.181 and now >= (state.tick_cache.manual_guard or 0)
		and next(state.dodge_projs) and H.allow_auto_parry()
	if user_busy and not moving_parry and (not special or not move) then return false end
	if H.foreign_busy(me, now, special) and (not ext_move or H.is_umbrella_dodger_busy(me, now, special)) then return false end
	if now < (state.claw_flight_until or 0) and not self_info.rooted and not self_info.coiled then
		local line = state.dodge_linear[state.tick_cache.tornado_trial]
		local claw = line and line.tornado_try
		if not claw or not line.trial_check or now < line.trial_check or state.claw_flight_started_at ~= line.trial_at
			or state.orders.last_ab ~= claw or not Entity.IsAbility(claw) or H.is_ab_in_phase(claw)
			or (Ability.GetCooldown(claw) or 0) > 0.05 or line.trial_mana - self_info.mana > 10 then return false end
		state.tick_cache.tornado_trial = nil
		local list = TargetProjectiles and type(TargetProjectiles.GetAll) == "function" and TargetProjectiles.GetAll()
		if list then
			for i = 1, #list do
				local p = list[i]
				if p.source == me and p.target == line.src and not p.evaded then return false end
			end
		end
		state.claw_flight_until, state.claw_flight_started_at, state.claw_flight_pos = 0, 0, nil
		H.defense_log(now,"CHECK","invoker_tornado","W_unconfirmed")
	end
	local invis_protected = not self_info.is_revealed and (self_info.invis or
		(now < (state.invis_guard_until or 0) and NPC.HasModifier(me, "modifier_kez_ravens_veil_invis")))
	local threats, near_enemies = H.find_dodge_threats(me, self_info, invis_protected, now, escape_walk)
	if special and #threats > 0 then H.defer_light_hit(self_info,threats) end
	if urgent_limit then
		while #threats > 0 and (threats[#threats].edge or threats[#threats].rem) > urgent_limit do threats[#threats] = nil end
	end
	if state.tick_cache.cyclone_probe then
		local wait, parry = cyclone_wait(me, self_info, now, threats)
		if wait then return not parry end
	end
	if user_busy and #threats==1 and threats[1].ab_name=="invoker_tornado" and threats[1].edge
		and (cfg.dodge_tornado or cfg.dodge_tornado_claw) and state.tick_cache.manual_move and now>=(state.tick_cache.manual_guard or 0)
		and now-state.tick_cache.manual_move.at<=0.181 and threats[1].src
		and H.is_valid_enemy_hero(threats[1].src,Entity.GetTeamNum(me),false) then
		local sx,sy=H.unit_xy(threats[1].src)
		user_busy=H.dodge_user_busy(me,now,sx,sy,true)
	end
	if user_busy and not (moving_parry and threats[1] and threats[1].parryable) then
		if #threats == 0 then return not escape_walk and cfg.dodge_return and H.try_return_dodge(me, now, self_info) or false end
		return false
	end
	if not threats or #threats == 0 then
		if escape_walk then return false end
		state.dodger_yield = nil
		if cfg.dodge_special and H.turn_from_wheel(me, self_info, invis_protected, now) then return true end
		return cfg.dodge_return and H.try_return_dodge(me, now, self_info) or false
	end
	if not escape_walk and cfg.dodge_return and watch and watch["modifier_disruptor_glimpse"]
		and H.try_return_dodge(me,now,self_info,threats[1]) then return true end
	local ping = H.get_ping()
	local mana = self_info.mana
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return false end
	local cur_stance = H.detect_stance(me, now)
	local dodger_on = H.is_umbrella_dodger_enabled()
	local yield_hold = false
	local dy = state.dodger_yield
	if dy then
		local tracking = false
		for i = 1, #threats do
			if threats[i].key == dy.key then tracking = true break end
		end
		if not tracking then
			state.dodger_yield = nil
			dy = nil
		end
	end

	for ti = 1, #threats do
		local thr = threats[ti]
		if cfg.debug_trace then
			H.trace("dodge_thr", thr.ab_name, "SEEN", thr.kind, now)
		end
		local edge, latest = thr.edge, thr.trail or thr.latest
		local unknown_tornado = thr.kind == "linear" and thr.ab_name == "invoker_tornado" and not edge
		local inferred = thr.lin_key and state.dodge_linear[thr.lin_key] and state.dodge_linear[thr.lin_key].tornado_estimated
		local commit = not inferred and H.dodge_commit(self_info, thr, threats)
		if state.active_mode=="ESCAPE" and thr.kind=="linear" and edge then state.tick_cache.line_escape_at=now end
		local function mark_handled(relocation, dest, turn, cyclone)
			state.dodge_last_at = now
			local line = thr.lin_key and state.dodge_linear[thr.lin_key]
			if line then
				if relocation=="walk" then line.defense_reason = line.defense_reason or "walking" else line.defended=true end
			end
			if relocation and thr.kind ~= "proj" then
				local hold = thr.hold or (now + thr.rem + 0.035)
				if relocation == true and thr.self_aoe and thr.rem then
					hold = math.min(hold, now + thr.rem + 0.06)
				end
				H.dodge_clear_pending(thr.key)
				local previous = state.dodge_move_until or 0
				state.dodge_move_until = math.max(previous, hold)
				local pending = { verify_at = now + ping + (turn or 0) + 0.09, previous = previous, hold = hold }
				if relocation == true and dest then
					pending.reloc = true
					pending.dest = dest
					pending.kind = thr.kind
					pending.targeted = thr.targeted
					pending.cast_break_dist = thr.cast_break_dist
					pending.self_aoe = thr.self_aoe
					pending.aoe_rad = thr.aoe_rad
					pending.sx = thr.sx
					pending.sy = thr.sy
					pending.vx = thr.vx
					pending.vy = thr.vy
					pending.spd = thr.spd
					pending.safe_rad = thr.safe_rad
					pending.fx = thr.fx
					pending.fy = thr.fy
					pending.length = thr.length
				elseif relocation == "walk" then
					pending.walk = true
					if edge and edge > 0 then
						local extra = cur_stance == "sai" and math.max(ping, 0.035) + 0.04 or 0
						pending.verify_at = math.min(pending.verify_at, now + math.max(0.03, edge - ping - 0.11 - extra))
					end
					pending.retried = thr.walk_retry
					pending.lin_key = thr.lin_key
					pending.speed = NPC.GetMoveSpeed(me) or 310
					pending.side = ((dest.y - my) * thr.vx - (dest.x - mx) * thr.vy) >= 0 and 1 or -1
					pending.offset = thr.offset * pending.side
				end
				state.dodge_pending[thr.key] = pending
			else
				if cyclone then
					note_cyclone(me, cyclone, now, ping)
				elseif not (relocation == "disjoint" and thr.disjoint) then
					state.dodge_handled[thr.key] = now + thr.rem + 0.18
				end
				if thr.kind == "proj" then H.dodge_interrupt_walk(now) end
			end
			if not cyclone then state.dodge_save_grace_until = math.max(state.dodge_save_grace_until or 0, now + math.min(0.8, thr.rem + 0.25)) end
			if state.dodger_yield and state.dodger_yield.key == thr.key then
				state.dodger_yield = nil
			end
		end

		if thr.ground and not escape_walk and not invis_protected and not self_info.invis and not self_info.rooted
			and not self_info.ruptured and not self_info.coiled and not H.save_order_blocked(me)
			and now >= (state.cast_lock_until or 0) and not H.is_any_kez_cast_phase(me) then
			local pending = state.dodge_pending[thr.key]
			local motion = state.tick_cache.line_motion
			local span = thr.rem - 0.055
			if motion and motion.t==now and motion.vx and span>0
				and (mx-thr.sx)*motion.vx+(my-thr.sy)*motion.vy>=0
				and H.dist2d_xy(mx+span*motion.vx,my+span*motion.vy,thr.sx,thr.sy)>thr.safe_rad then
				if #threats==1 then return true end
				thr.walking_clear = true
			elseif not thr.relocated and #threats==1 and not pending then
				local dest,t,turn=H.try_dodge_sidestep(me,thr,self_info,mx,my,mz,ping,now,true)
				if dest and H.dodge_safe_corridor(me,thr,now,mx,my,dest.x,dest.y,mz,near_enemies,nil) then
					if (dodger_on or ext_move) and thr.rem-t>0.065 then
						thr.ground.give_way = thr.ground.give_way or now+0.065
						if now<thr.ground.give_way then return true end
					end
					if H.issue_move(me,dest,now,"dodge_area_"..thr.ab_name) then
						mark_handled(true,dest,turn)
						local step=state.dodge_pending[thr.key]
						step.walk=true
						step.verify_at=now+math.max(0.035,math.min(ping+turn+0.095,thr.rem-0.395))
						return true
					end
				end
			end
		end
		local skip_yield = thr.await_cyclone or thr.walking_clear
		local is_takeover = false
		if thr.kind == "linear" and ext_move and not dy and ext.at >= state.dodge_linear[thr.lin_key].created_at - 0.08 then
			dy = { key = thr.key, lin_key = thr.lin_key, deadline = ext.at, issued_at = ext.at, offset = thr.d_line }
			state.dodger_yield = dy
		end
		if dy and dy.key == thr.key then
			if ext_move and not dy.ext_at then
				dy.ext_at = ext.at
				dy.deadline = math.max(dy.deadline, ext.at + 0.13)
			end
			local offset = thr.d_line
			local progress = offset - (dy.offset or 0)
			local speed = math.max(1, NPC.GetMoveSpeed(me) or 310)
			local clear_t = (thr.safe_rad - offset) / speed
			if progress >= 3 then
				dy.progress_at = now
				dy.offset = offset
			elseif progress < -3 then
				dy.progress_at = nil
				dy.offset = offset
			end
			local exiting = dy.progress_at and now - dy.progress_at < 0.065 and clear_t + 0.025 <= thr.rem
			if exiting or (now < dy.deadline and thr.rem > ping + 0.10) then
				yield_hold = true
				skip_yield = true
			else
				is_takeover = true
			end
		end
		if not skip_yield and thr.kind == "linear" and thr.away_pos and (not thr.relocated or thr.walk_retry) then
			local s_pos, walk_t, turn = H.try_dodge_sidestep(me, thr, self_info, mx, my, mz, ping, now, true)
			if s_pos then
				if dodger_on and not dy and not is_takeover then
					local margin = thr.rem - walk_t
					if margin >= 0.05 then
						local grace = math.min(0.08, math.max(0.035, margin * 0.6))
						state.dodger_yield = { key = thr.key, lin_key = thr.lin_key, offset = thr.d_line, deadline = now + grace, issued_at = now }
						dy = state.dodger_yield
						if cfg.debug_trace then
							H.trace("dodge_yield", thr.ab_name, "SKIP", "umbrella_dodger", now)
						end
						yield_hold = true
						skip_yield = true
					end
				end
				if not skip_yield then
					local tag = is_takeover and ("dodge_sidestep_takeover_" .. thr.ab_name) or ("dodge_sidestep_" .. thr.ab_name)
					if H.issue_move(me, s_pos, now, tag) then
						mark_handled("walk", s_pos, turn)
						return true
					end
				end
			end
		end
		if not skip_yield and #threats==1 and not escape_walk and not invis_protected and not thr.relocated
			and thr.ab_name=="invoker_tornado" and thr.kind=="linear" and thr.edge and cfg.dodge_tornado then
			local posed=H.aim_tornado_echo(me,self_info,thr,now,ping,mx,my,mz,near_enemies)
			if posed=="turn" then return true end
		end

		if not skip_yield then
			if not invis_protected and thr.kind == "proj" and thr.parryable then
				local took, cast = H.parry_projectile(me, self_info, thr, now, ping, cur_stance, mz, threats)
				if cast then
					local p = thr.projectile.parry_probe
					p.previous_grace = state.dodge_save_grace_until or 0
					mark_handled()
					p.grace = state.dodge_save_grace_until
				end
				if took then return true end
			end
			if user_busy then return false end

			local pending = state.dodge_pending[thr.key]
			local walk_failed = pending and (pending.walk or pending.echo_missed)
			if not thr.no_spend and not unknown_tornado and (commit or #threats == 1) and (not thr.relocated or walk_failed)
				and not invis_protected and not self_info.invis and not self_info.silver_edge_ready
				and (thr.kind == "linear" or (thr.kind == "cast" and thr.self_aoe))
				and not self_info.silenced and not self_info.rooted and not self_info.coiled and not self_info.ruptured
				and not H.save_order_blocked(me) and now >= (state.cast_lock_until or 0)
				and not H.is_any_kez_cast_phase(me) and not state.expected_stance then
				local claw, tree, tpos = ab.claw
				if cfg.dodge_use_claw_tree and H.ab_enabled_in_ui("kez_grappling_claw")
					and claw and (cur_stance=="katana" and H.ab_ready(claw,mana,now) or cur_stance=="sai" and H.ab_off_cd(claw,mana) and H.ab_ready(ab.switch,0,now)) then
					local claw_rng = H.eff_cast_range(me, claw)
					if claw_rng < 400 then claw_rng = 650 end
					local swap_t = cur_stance == "katana" and 0.02 or math.max(0.14,ping+0.08)
					tree,tpos = H.find_best_dodge_tree(me,thr,claw_rng,mx,my,mz,ping,swap_t,near_enemies,now)
				end
				local ep = not (pending and pending.echo) and not escape_walk and H.line_echo(me,self_info,thr,now,ping,mx,my,mz,near_enemies)
				if ep and (not tree or H.dodge_cost(ab.echo,12) <= H.dodge_cost(claw,7)) then
					if next(state.incoming) and H.protect_before_echo(me,self_info,now,Ability.GetCastPoint(ab.echo,true)+ping,ping) then return true end
					if cur_stance=="sai" then
						local st=H.want_stance(me,"katana",now)
						if st=="swapped" or st=="wait" then return true end
					end
					if H.ab_ready(ab.echo,mana,now) and H.issue_cast_no_target(me,ab.echo,now,false,"dodge_echo_"..thr.ab_name) then
						mark_handled(true,ep,Ability.GetCastPoint(ab.echo,true)+0.045)
						local step = state.dodge_pending[thr.key]
						step.echo, step.echo_check = ab.echo, now + ping + Ability.GetCastPoint(ab.echo,true) + 0.032
						step.start_x, step.start_y = mx, my
						return true
					end
				end
				if tree and tpos then
					if next(state.incoming) and H.protect_before_echo(me,self_info,now,thr.edge or thr.rem,ping) then return true end
					local st = H.want_stance(me,"katana",now)
					if st == "swapped" or st == "wait" then return true end
					if st == "ready" and H.ab_ready(claw,mana,now)
						and H.issue_cast_tree(me,claw,tree,tpos,now,"dodge_tree_"..thr.ab_name) then
						mark_handled(true,tpos)
						return true
					end
				end
			end

			if cfg.dodge_tornado_claw and #threats == 1 and not escape_walk and not invis_protected
				and not unknown_tornado and thr.kind == "linear" and thr.ab_name == "invoker_tornado" then
				local cast, wait = H.try_tornado_claw(me, self_info, now, thr, near_enemies)
				if cast then return true end
				if wait then
					if not thr.relocated and not ext_move and not dodger_on and state.active_mode=="COMBO"
						and state.target==thr.src and self_info.falcon_rush_rem<=0 and now>=(state.orders.next_order_at or 0)
						and thr.rem>0.48 and NPC.IsRunning(thr.src)==false then
						local lp=state.dodge_linear[thr.lin_key]
						if lp and lp.follow~=state.orders.serial then
							local n=state.orders.serial
							H.tick_orbwalk(me,thr.src,self_info,now)
							if state.orders.serial~=n then lp.follow=state.orders.serial end
						end
					end
					return true
				end
			end

			local wait_parry = not invis_protected and H.parry_proj_reserved(me, self_info, thr, threats, now, ping, cur_stance)
			local use_items=commit and not wait_parry and not unknown_tornado and not invis_protected and cfg.dodge_use_items and cfg.items_enable and not self_info.muted
			local proj_near=thr.kind~="proj" or thr.rem<=0.45+ping
			if use_items then
				if not thr.relocated and not thr.tried_blink and (thr.kind == "linear" or thr.kind == "cast" or (thr.kind == "proj" and thr.disjoint)) and (proj_near or (cfg.dodge_use_veil and thr.rem<=0.62+ping)) and (thr.edge or thr.rem) >= (ping + 0.02) and not self_info.rooted and not self_info.coiled and (not cfg.rupture_safe or not self_info.ruptured) then
					local bk, bk_nm = H.find_ready_blink(me, mana, now)
					if bk then
						local max_r = math.min(cfg.blink_max_dist or 1200, H.blink_cast_range(me, bk, bk_nm))
						local bp = H.dodge_blink_target(me, thr, mx, my, mz, max_r, now, ping)
						if bp and H.issue_cast_pos(bk, bp, now, false, "dodge_blink_" .. thr.ab_name) then
							local turn = type(NPC.GetTimeToFacePosition) == "function" and NPC.GetTimeToFacePosition(me, bp) or 0
							H.dodge_note_disjoint("blink", bk, now, mx, my, bp, turn)
							mark_handled(thr.kind == "proj" and "disjoint" or true, bp, turn)
							return true
						end
					end
				end
			end
			if commit and not wait_parry and not escape_walk and thr.kind == "proj" and thr.disjoint and cfg.dodge_use_veil and H.ab_enabled_in_ui("kez_ravens_veil") and not self_info.silenced and not self_info.invis and not self_info.is_revealed then
				local swap_t = (cur_stance == "sai") and 0.03 or 0.14
				if ab.veil and H.ab_off_cd(ab.veil, mana) and thr.rem >= (0.30 + ping + swap_t) and thr.rem <= (0.62 + ping) then
					local st = H.want_stance(me, "sai", now)
					if st == "swapped" or st == "wait" then return true end
					if st == "ready" and H.ab_ready(ab.veil, mana, now) then
						if H.issue_cast_no_target(me, ab.veil, now, false, "dodge_veil_" .. thr.ab_name) then
							state.invis_guard_until = now + 1.35
							state.invis_guard_repress = false
							H.dodge_note_disjoint("veil", ab.veil, now)
							mark_handled("disjoint")
							return true
						end
					end
				end
			end

			if use_items then
				if not thr.relocated and not thr.aoe_rad and (thr.kind == "linear" or thr.kind == "cast" or (thr.kind == "proj" and thr.disjoint)) and proj_near and thr.rem >= (ping + 0.02) and cfg.neutrals_enable and H.item_allowed_combo("item_flicker") and not self_info.rooted and not self_info.coiled and (not cfg.rupture_safe or not self_info.ruptured) then
					local fl = H.find_ready_item(me, "item_flicker", mana, now)
					if fl and H.issue_cast_no_target(me, fl, now, false, "dodge_flicker_" .. thr.ab_name) then
						mark_handled()
						return true
					end
				end
				local contact = thr.edge or thr.rem
				local manta_ok = (thr.targeted and thr.rem <= (0.32 + ping))
					or (thr.kind == "proj" and thr.disjoint and thr.rem <= (0.45 + ping))
					or ((not thr.pierce) and (not self_info.debuff_immune) and contact <= (0.14 + ping))
				if manta_ok and not thr.manta_pending and thr.rem >= (ping + 0.02) and H.item_allowed_combo("item_manta") then
					local manta = H.find_ready_item(me, "item_manta", mana, now)
					local last_hit = thr.trail or thr.latest or (thr.kind == "proj" and not thr.disjoint and contact)
					if manta and (not last_hit or last_hit <= ping + H.dodge_special(manta, "invuln_duration", 0.1) - 0.010)
						and H.issue_cast_no_target(me, manta, now, false, "dodge_manta_" .. thr.ab_name) then
						H.dodge_note_disjoint("manta", manta, now)
						mark_handled(thr.kind == "proj" and "disjoint" or nil)
						return true
					end
				end
				if contact >= (ping + 0.02) and (thr.guard or contact) <= (0.28 + ping) then
					if H.item_allowed_combo("item_wind_waker") then
						local ww = H.find_ready_item(me, "item_wind_waker", mana, now)
						if ww and H.issue_cast_target(ww, me, now, false, "dodge_ww_" .. thr.ab_name) then
							mark_handled(nil, nil, nil, ww)
							return true
						end
					end
					if H.item_allowed_combo("item_cyclone") then
						local cyc = H.find_ready_item(me, "item_cyclone", mana, now)
						if cyc and H.issue_cast_target(cyc, me, now, false, "dodge_eul_" .. thr.ab_name) then
							mark_handled(nil, nil, nil, cyc)
							return true
						end
					end
					if not thr.pierce and not self_info.debuff_immune then
						local mh = cfg.neutrals_enable and H.item_allowed_combo("item_minotaur_horn") and H.find_ready_item(me, "item_minotaur_horn", mana, now) or nil
						if mh and H.issue_cast_no_target(me, mh, now, false, "dodge_mh_" .. thr.ab_name) then
							mark_handled()
							return true
						end
						local bkb = H.item_allowed_combo("item_black_king_bar") and H.find_ready_item(me, "item_black_king_bar", mana, now) or nil
						if bkb and H.issue_cast_no_target(me, bkb, now, false, "dodge_bkb_" .. thr.ab_name) then
							mark_handled()
							return true
						end
					end
				end
			end

			if commit and not unknown_tornado and not invis_protected and cfg.dodge_use_raptor and not self_info.silenced and not self_info.invis
				and H.ab_off_cd(ab.raptor, mana) and H.ab_enabled_in_ui("kez_raptor_dance") then
				local rem = edge or thr.rem
				local invuln = H.dodge_special(ab.raptor, "invuln_period", 0.20)
				local window = (invuln + ping) * 0.75
				if edge then window = math.min(window, invuln + ping - 0.035 - (latest - edge)) end
				local swap = (cur_stance == "sai") and math.max(ping, 0.035) or 0
				local lead = swap > 0 and swap + 0.04 or 0
				local eligible = edge and not (not thr.pierce and self_info.debuff_immune and self_info.bkb_rem >= latest + 0.025)
				local min_time = ping + swap + 0.02 + (((edge or thr.kind == "sun") and swap > 0) and 0.034 or 0)
				if (eligible or (not edge and not thr.walk_unverified)) and rem >= min_time and rem <= window + lead then
				local bm_ok = not cfg.bm_safe or not H.raptor_reflect_unsafe(H.calc_raptor_value(me, now), self_info)
					if bm_ok then
						local st = H.want_stance(me, "katana", now)
						if st == "swapped" or st == "wait" then
							state.dodge_move_until = math.max(state.dodge_move_until or 0, now + math.max(0, rem - window) + 0.04)
							return true
						end
						if st == "ready" and rem <= window and H.ab_ready(ab.raptor, mana, now) then
							if H.issue_cast_no_target(me, ab.raptor, now, false, "dodge_raptor_" .. thr.ab_name) then
								mark_handled()
								return true
							end
						end
					end
				end
			end
			if (commit or #threats == 1) and not thr.relocated and thr.kind == "linear" and (not dodger_on or is_takeover) and thr.rem >= 0.12 and thr.away_pos then
				local s_pos, _, turn = H.try_dodge_sidestep(me, thr, self_info, mx, my, mz, ping, now, false)
				local tag = is_takeover and ("dodge_sidestep_takeover_" .. thr.ab_name) or ("dodge_sidestep_" .. thr.ab_name)
				if s_pos and H.issue_move(me, s_pos, now, tag) then
					mark_handled("walk", s_pos, turn)
					return true
				end
			end
			if is_takeover and state.dodger_yield and state.dodger_yield.key == thr.key then
				state.dodger_yield = nil
				dy = nil
			end
		end
	end
	if yield_hold then
		return true
	end
	return false
end

function H.on_unit_animation_event(data)
	if not state.is_hero_active or not data or not data.unit then return end
	local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
	if not me or not Entity.IsAlive(me) then return end
	local u = data.unit
	local seq = tostring(data.sequenceName or ""):lower()
	local is_atk = seq:find("attack", 1, true) ~= nil
	if not is_atk then return end
	local now = GameRules.GetGameTime()
	if u == me then
		local cp = (data.castpoint and data.castpoint > 0) and data.castpoint or 0.30
		local at = NPC.GetAttackTime(me) or 1.4
		local swing_dur = math.min(cp, 1.50)
		state.attack_swing_until = now + swing_dur
		state.attack_swing_point_at = now + swing_dur
		state.attack_ready_at = now + math.max(0.25, at * 0.85)
		state.attack_impact_ready_at = now + math.max(0.25, at)
		state.attack_swing_started = true
		state.pending_atk_until = 0
		local watch = state.finish_watch
		if watch and not watch.toss and watch.target == state.attack_target and watch.serial == state.orders.serial then
			watch.swing, watch.land = true, state.attack_swing_point_at
			watch.next_attack = state.attack_impact_ready_at
		end
		state.custom_step_atk_seen = true
		return
	end
	if not cfg.auto_parry or not cfg.parry_melee then return end
	if not Entity.IsHero(u) or Entity.GetTeamNum(u) == Entity.GetTeamNum(me) or NPC.IsIllusion(u) then return end
	local mx, my = H.unit_xy(me)
	local ux, uy = H.unit_xy(u)
	if not mx or not my or not ux or not uy then return end
	local base_atk_rng = (NPC.GetAttackRange(u) or 150) + (NPC.GetAttackRangeBonus(u) or 0)
	if base_atk_rng > 350 or (type(NPC.IsRanged) == "function" and NPC.IsRanged(u)) then return end
	if H.dist2d_xy(mx, my, ux, uy) > (base_atk_rng + 145) then return end
	local ang = NPC.FindRotationAngle(u, Vector(mx, my, 0)) or 3
	if ang > 0.80 then return end
	local cp = (data.castpoint and data.castpoint > 0) and data.castpoint or (0.35 * (NPC.GetAttackTime(u) or 1.3))
	local dmg_est, high = H.estimate_attack_dmg(u, me)
	local rec = state.incoming[u]
	if not rec then
		rec = {}
		state.incoming[u] = rec
	end
	rec.src = u
	rec.is_ranged = false
	rec.impact_at = now + cp
	rec.created_at = now
	rec.dmg_est = dmg_est
	rec.high = high
	rec.sx = ux
	rec.sy = uy
end

local function pending_hit(me, key, rec, now)
	if not rec or not rec.src or now >= rec.impact_at or now < rec.created_at
		or (not rec.is_ranged and (not Entity.IsEntity(rec.src) or not Entity.IsAlive(rec.src))) then
		state.incoming[key] = nil
		return false
	end
	if rec.response or (rec.is_ranged and rec.disjoint and recent_veil(now)) then
		local mx, my = H.unit_xy(me)
		if not mx then return false end
		local veil = (not rec.response or rec.response.kind == "veil") and H.inspect_self(me, now)
		local done, waiting = H.dodge_check_disjoint(me, rec, now, H.get_ping(), mx, my, veil and veil.invis, veil and veil.is_revealed)
		if done then state.incoming[key] = nil end
		return not done and not waiting
	end
	return true
end

function H.bex_parry_hit(me, rec, now)
	if not cfg.auto_parry or not me or not rec.is_ranged or not cfg.parry_ranged or rec.bex == false then return false end
	local rem = rec.impact_at - now
	local src = rec.src
	if not src or not Entity.IsEntity(src) or H.no_vision(src) then return false end
	if rec.bex == nil then rec.bex = NPC.GetUnitName(src) == "npc_dota_hero_bex" end
	if not rec.bex then return false end
	local tracker = NPC.GetModifier(me, "modifier_bex_madness_tracker")
	if not tracker then return false end
	local stacks = Modifier.GetStackCount(tracker) or 0
	local die = Modifier.GetDieTime(tracker) or 0
	if stacks <= 0 or (die > 0 and die <= rec.impact_at) then return false end
	local caster = Modifier.GetCaster(tracker)
	if caster and caster ~= src then return false end
	local innate = NPC.GetAbility(src, "bex_madness")
	if not innate or not Entity.IsAbility(innate) or (Ability.GetLevel(innate) or 0) <= 0 then return false end
	local cap = H.positive_special(innate, "max_madness", 100)
	local gain = H.positive_special(innate, "madness_on_hit", 5)
	if gain == 5 and type(NPC.GetCurrentLevel) == "function" then
		gain = gain + math.floor(H.clamp(NPC.GetCurrentLevel(src) or 1, 1, 30) / 3)
	end
	if stacks >= cap or stacks + gain < cap then return false end
	local states = Enum.ModifierState
	if (states.MODIFIER_STATE_PASSIVES_DISABLED and NPC.HasState(src, states.MODIFIER_STATE_PASSIVES_DISABLED))
		or (states.MODIFIER_STATE_ATTACK_IMMUNE and NPC.HasState(me, states.MODIFIER_STATE_ATTACK_IMMUNE))
		or NPC.HasState(me, states.MODIFIER_STATE_INVISIBLE)
		or NPC.HasModifier(me, "modifier_bex_madness_debuff") then return false end
	if NPC.HasState(me, states.MODIFIER_STATE_DEBUFF_IMMUNE) and H.inspect_self(me, now).bkb_rem >= rem then return false end
	local timeout = NPC.GetModifier(me, "modifier_bex_madness_timeout")
	local from = rec.bex_decay_at
	if timeout then
		from = Modifier.GetDieTime(timeout) or 0
		rec.bex_decay_at = from
	elseif not from then
		local applied = type(Modifier.GetLastAppliedTime) == "function" and Modifier.GetLastAppliedTime(tracker) or Modifier.GetCreationTime(tracker)
		from = (applied or 0) + H.positive_special(innate, "madness_recovery_delay", 6)
	end
	if from >= rec.impact_at then return true end
	local decay = H.positive_special(innate, "madness_recovery_rate", 20)
	return stacks + gain - math.ceil((rec.impact_at - math.max(now, from)) * decay) >= cap
end

function H.parry_next_hit(me, now)
	local best, kind
	local pmode = cfg.parry_mode or 0
	local max_hp = (me and Entity.IsEntity(me)) and math.max(1, Entity.GetMaxHealth(me) or 1) or 1
	local hp = (me and Entity.IsEntity(me)) and (Entity.GetHealth(me) or max_hp) or max_hp
	local min_pct = (cfg.parry_min_dmg_pct or 18) / 100
	for key, rec in pairs(state.incoming) do
		local rem = rec.impact_at - now
		local lethal = (rec.dmg_est or 0) >= (hp * 0.90)
		local danger_ok = (pmode == 0 and (rec.high or lethal))
			or (pmode == 1 and (rec.high or lethal or (rec.dmg_est or 0) >= max_hp * min_pct))
			or (pmode >= 2 and (rec.high or lethal or state.active_mode == nil or (rec.dmg_est or 0) >= max_hp * min_pct))
		if pending_hit(me, key, rec, now) and rem <= 0.65 and (not best or rec.impact_at < best.impact_at)
			and (danger_ok or H.bex_parry_hit(me, rec, now))
			and ((rec.is_ranged and cfg.parry_ranged) or (not rec.is_ranged and cfg.parry_melee)) then
			best, kind = rec, rec.is_ranged and "ranged" or "melee"
		end
	end
	for _, rec in pairs(state.dodge_projs) do
		local rem = rec.impact_at - now
		if rec.parryable and rem > 0 and rem <= 0.65 and (not best or rec.impact_at < best.impact_at) then
			best, kind = rec, "proj"
		end
	end
	state.parry_expected_at = best and best.impact_at or 0
	state.parry_src = best and best.src or nil
	state.parry_kind = kind
	return best ~= nil
end

local function earlier_parry_hit(me, now, hit, other)
	if hit.response or other.response or not hit.flight_handle or not other.flight_handle
		or hit.flight_handle == other.flight_handle or (hit.flight_timeout or 0) <= now or (other.flight_timeout or 0) <= now then return false end
	local active = NPC.GetModifier(me, "modifier_kez_shodo_sai_parry")
	if not active or (Modifier.GetDieTime(active) or 0) <= hit.impact_at then return false end
	if not TargetProjectiles or type(TargetProjectiles.GetAll) ~= "function" then
		return other.created_at < (hit.parry_order_at or -1)
	end
	local list = TargetProjectiles.GetAll()
	if not list then return false end
	local mx, my = H.unit_xy(me)
	if not mx then return false end
	local early, later
	for i = 1, #list do
		local p = list[i]
		if p.attack and p.source == hit.src and p.target == me and not p.evaded
			and (p.handle == hit.flight_handle or p.handle == other.flight_handle)
			and (not p.expire_time or p.expire_time <= 0 or p.expire_time > now)
			and (not p.max_impact_time or p.max_impact_time <= 0 or p.max_impact_time > now) then
			local pos, speed = p.current_position, p.speed
			if pos and pos.x and pos.y and speed and speed > 50 then
				local dist = H.dist2d_xy(mx, my, pos.x, pos.y)
				if p.handle == hit.flight_handle and dist > 40 then later = dist / speed
				elseif p.handle == other.flight_handle then early = dist / speed end
			end
		end
	end
	return early and later and early <= 0.034 and later > early + 0.034 and math.abs(later - (hit.impact_at - now)) <= 0.05
end

function H.on_parry_mark(me, unit, now)
	if not state.parry_own or state.parry_external or unit ~= state.parry_src then return end
	local expected = state.parry_expected_at or 0
	local since = now - (state.parry_started_at or -999)
	if since < 0 or now > expected + 0.12 or (not H.is_parrying(me) and since > H.get_ping() + 0.30) then return end
	local kind = state.parry_kind
	if kind ~= "melee" and expected - now > math.min(0.10, H.get_ping() + 0.035) then return end
	local records = kind == "proj" and state.dodge_projs or state.incoming
	local match, first
	for key, rec in pairs(records) do
		if rec.src == unit and math.abs(rec.impact_at - expected) < 0.002
			and ((kind == "proj" and rec.parryable) or (kind ~= "proj" and rec.is_ranged == (kind == "ranged"))) then
			match = key
			if kind ~= "ranged" then break end
		elseif kind == "ranged" and rec.src == unit and rec.is_ranged and not rec.response
			and rec.impact_at >= now and rec.impact_at < expected - 0.002 and rec.created_at <= now
			and (not first or rec.impact_at < first.impact_at) then first = rec end
	end
	if match then
		if first and earlier_parry_hit(me, now, records[match], first) then return end
		records[match] = nil
	end
	if not H.parry_next_hit(me, now) then state.parry_procced_at = now end
end

function H.on_unit_animation_end_event(data)
	if not state.is_hero_active or not data or not data.unit then return end
	local u = data.unit
	local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
	local now = GameRules.GetGameTime()
	if u == me then
		if state.attack_swing_started then
			local pt = state.attack_swing_point_at or 0
			local landed = (pt > 0) and (now >= (pt - 0.025))
			state.attack_swing_started = false
			state.attack_swing_until = 0
			state.attack_swing_point_at = 0
			state.pending_atk_until = 0
			if landed then
				if state.custom_step_sent and state.custom_step_aid == "attack" then
					state.custom_step_atk_done = true
				end
			else
				state.attack_ready_at, state.attack_impact_ready_at = 0, 0
				if state.finish_watch and state.finish_watch.swing then state.finish_watch.cancelled = true end
				if state.custom_step_sent and state.custom_step_aid == "attack" then
					state.custom_step_atk_seen = false
					state.custom_step_atk_done = false
					state.custom_step_sent = false
					state.custom_step_at = -999
					state.custom_step_aid = nil
				end
			end
		end
		return
	end
	local rec = state.incoming[u]
	if rec and not rec.is_ranged then
		if now < (rec.impact_at - 0.10) then
			state.incoming[u] = nil
			if state.parry_src == u and state.parry_kind == "melee" then
				H.parry_next_hit(me, now)
			end
		end
	end
end

function H.find_best_parry_threat(me, in_combo, now)
	local max_hp = math.max(1, Entity.GetMaxHealth(me) or 1)
	local hp = Entity.GetHealth(me) or max_hp
	local pmode = cfg.parry_mode or 0
	local min_pct = (cfg.parry_min_dmg_pct or 18) / 100
	local ping = H.get_ping()
	for idx, rec in pairs(state.hook_particles) do
		if not rec or (now - (rec.created or now)) > 3.0 then
			state.hook_particles[idx] = nil
		end
	end
	local lead = ping + 0.02
	if state.stance ~= "sai" then
		local step = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick() or 0
		lead = ping + math.max(0.14, ping + 0.02 + H.clamp(step, 0.034, 0.067))
	end
	local best, best_bex, best_lethal
	local best_rem = 99
	for key, rec in pairs(state.incoming) do
		if pending_hit(me, key, rec, now) then
			local rem = rec.impact_at - now
			local kind_ok = (rec.is_ranged and cfg.parry_ranged) or ((not rec.is_ranged) and cfg.parry_melee)
			if kind_ok and rem >= lead and rem <= (0.28 + ping) then
				local lethal = (rec.dmg_est or 0) >= (hp * 0.90)
				local enough_dmg = false
				if pmode == 0 then
					enough_dmg = rec.high or lethal
				elseif pmode == 1 then
					enough_dmg = rec.high or lethal or ((rec.dmg_est or 0) >= max_hp * min_pct)
				else
					enough_dmg = rec.high or lethal or (not in_combo) or ((rec.dmg_est or 0) >= max_hp * min_pct)
				end
				if lethal and (not best_lethal or rec.impact_at < best_lethal.impact_at) then best_lethal = rec end
				if (not best_bex or rec.impact_at < best_bex.impact_at) and H.bex_parry_hit(me, rec, now) then best_bex = rec end
				if enough_dmg and rem < best_rem then
					best_rem = rem
					best = rec
				end
			end
		end
	end
	return best_bex and (best_lethal or best_bex) or best
end

function H.dodge_walk_active(me, now)
	if now >= (state.dodge_move_until or 0) then return false end
	local mx, my = H.unit_xy(me)
	if not mx then return true end
	for _, step in pairs(state.dodge_pending or {}) do
		local line = step.walk and state.dodge_linear[step.lin_key]
		if line and now < step.hold and H.dodge_linear_contact(line, mx, my, now, 0, 1.85) then
			return true
		end
	end
	return false
end

function H.tick_auto_parry(me, in_combo, now, flight)
	if not state.parry_own and not state.parry_external and not next(state.incoming) then return false end
	local ab = H.refresh_abilities(me, now)
	local stance = H.detect_stance(me, now)
	if H.is_parrying(me) then
		if state.parry_own and state.parry_kind == "ranged" then
			state.tick_cache.parry_seen_at = state.parry_started_at
			for _, rec in pairs(state.incoming) do rec.parry_serial = nil end
		end
		if cfg.parry_cancel and state.parry_own and not state.parry_external and not NPC.HasModifier(me, "modifier_bex_madness_debuff")
			and now >= (state.manual_pause_until or 0) then
			local procced = (state.parry_procced_at or -999) >= (state.parry_started_at or -999) - 0.02 and (now - state.parry_procced_at) <= 0.40
			local awaiting_impact = (state.parry_expected_at or 0) > 0 and now < state.parry_expected_at + 0.06
			if not awaiting_impact and H.parry_next_hit(me, now) then
				awaiting_impact = true
				state.parry_procced_at = -999
			end
			local safe_cancel = not awaiting_impact and (procced or now - (state.parry_started_at or 0) >= 0.14)
			if safe_cancel and ab.parry_cancel and H.ab_ready(ab.parry_cancel, 0, now) then
				if H.issue_cast_no_target(me, ab.parry_cancel, now, false, procced and "parry_proc_cancel" or "parry_fake_cancel") then
					state.parry_own = false
					state.parry_external = false
					state.parry_expected_at = 0
					state.parry_src = nil
					state.parry_kind = nil
					return true
				end
			end
		end
		return false
	elseif (now - (state.parry_started_at or -999)) > (H.get_ping() + 0.30) then
		state.parry_own = false
		state.parry_external = false
		state.parry_expected_at = 0
		state.parry_src = nil
		state.parry_kind = nil
	elseif (state.parry_own or state.parry_external) and ab.parry and state.orders.sent[ab.parry] and now < state.orders.sent[ab.parry] then
		if state.parry_own and state.parry_kind == "ranged" then
			if state.tick_cache.parry_seen_at == state.parry_started_at then return false end
			local ping = H.get_ping()
			local lead = (state.parry_expected_at or 0) - now - ping
			if lead >= 0.02 and lead < 0.02 + 0.034 and now >= state.parry_started_at + ping + 0.015
				and Entity.IsAbility(ab.parry) and (Ability.GetCooldown(ab.parry) or 1) <= 0.05
				and not H.is_ab_in_phase(ab.parry) then return false end
		end
		return true
	end

	if not cfg.auto_parry then
		for key, rec in pairs(state.incoming) do pending_hit(me, key, rec, now) end
		return false
	end
	if now < (state.manual_pause_until or 0) then return false end
	if now < (state.claw_flight_until or 0) or now < (state.escape_claw_until or 0) then return false end
	if cfg.invis_guard and not state.invis_guard_repress and now < (state.invis_guard_until or 0) then return false end
	if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVISIBLE) and not H.is_revealed_invis(me) then return false end
	if H.is_in_raptor_dance(me) or H.is_any_kez_cast_phase(me) or H.is_self_channeling_or_tp(me) then return false end
	if H.foreign_busy(me, now) then return false end
	if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_STUNNED) or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_HEXED)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_SILENCED) or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) then
		return false
	end
	local threat = flight or H.find_best_parry_threat(me, in_combo, now)
	if not threat or not H.allow_auto_parry() then return false end
	local walking = H.dodge_walk_active(me, now)
	if walking and (stance ~= "sai" or (threat.dmg_est or 0) < (Entity.GetHealth(me) or math.huge)
		or threat.impact_at - now < H.get_ping() + 0.02) then return false end
	if not ab.parry or not H.ab_off_cd(ab.parry, NPC.GetMana(me) or 0) then
		return false
	end
	local swap_mode = cfg.parry_swap_mode or 0
	if stance ~= "sai" then
		if swap_mode == 2 then return false end
		if swap_mode == 1 and not NPC.HasScepter(me) then return false end
		local st = H.want_stance(me, "sai", now)
		if st == "swapped" or st == "wait" then
			return true
		elseif st ~= "ready" then
			return false
		end
	end
	local tx, ty, tz = threat.sx, threat.sy, threat.sz or 0
	if not threat.is_ranged and threat.src and Entity.IsEntity(threat.src) then
		local ux, uy, uz = H.unit_xy(threat.src)
		if ux and uy then tx, ty, tz = ux, uy, uz or 0 end
	end
	if tx and ty and H.ab_ready(ab.parry, NPC.GetMana(me) or 0, now) then
		if H.issue_cast_pos(ab.parry, Vector(tx, ty, tz), now, false, "auto_parry") then
			if threat.is_ranged then threat.parry_serial, threat.parry_order_at = state.orders.serial, now end
			if walking then H.dodge_interrupt_walk(now) end
			state.parry_started_at = now
			state.parry_procced_at = -999
			state.parry_expected_at = threat.impact_at or (now + 0.25)
			state.parry_src = threat.src
			state.parry_kind = threat.is_ranged and "ranged" or "melee"
			state.parry_external = false
			state.parry_own = true
			return true
		end
	end
	return false
end

local function check_save_result(me, own, now)
	local p = state.tick_cache.save_pending
	if not p then return end
	if p.me ~= me or p.kind ~= state.save_last_kind or p.deadline ~= state.save_active_until then
		state.tick_cache.save_pending = nil
		return
	end
	local ab = p.ab
	local valid = ab and Entity.IsAbility(ab) and (not p.item or NPC.GetItem(me, p.name, true) == ab)
	local cyclone = p.kind == "cyclone" and (NPC.HasModifier(me, "modifier_eul_cyclone") or NPC.HasModifier(me, "modifier_wind_waker"))
	local confirmed = (p.kind == "satanic" and own.satanic_active) or (p.kind == "bkb" and own.debuff_immune)
		or (p.kind == "veil" and own.invis) or (p.kind == "raptor" and NPC.HasModifier(me, "modifier_kez_raptor_dance_immune"))
		or cyclone or (valid and (Ability.GetCooldown(ab) or 0) > 0.05)
	if confirmed then
		if now < p.deadline and ((p.kind == "bkb" and not own.debuff_immune) or (p.kind == "cyclone" and not cyclone)) then return end
		state.save_active_until = p.expires
	elseif valid and Ability.IsInAbilityPhase(ab) then
		p.phase_at = now
		return
	elseif now < p.deadline and (not p.phase_at or now < p.phase_at + H.get_ping() + 0.06) then
		return
	else
		state.save_active_until, state.save_last_kind = 0, nil
		if valid then state.orders.sent[ab] = math.max(state.orders.sent[ab] or 0, now + 0.10) end
		H.trace(p.name, me, "SKIP", "save_unconfirmed", now)
	end
	state.tick_cache.save_pending = nil
end

function H.healing_disabled(me)
	local prop = Enum.ModifierFunction and Enum.ModifierFunction.MODIFIER_PROPERTY_DISABLE_HEALING
	if prop and type(NPC.GetModifierProperty) == "function" and (NPC.GetModifierProperty(me, prop) or 0) > 0 then return true end
	return NPC.HasModifier(me, "modifier_ice_blast") or NPC.HasModifier(me, "modifier_ancient_apparition_ice_blast") or NPC.HasModifier(me, "modifier_doom_bringer_doom")
		or NPC.HasModifier(me, "modifier_doom_bringer_doom_aura_enemy")
end

local function sustain_eta(me, enemy, own, now, distance)
	if not distance then
		local x, y = H.unit_xy(me)
		local tx, ty = H.unit_xy(enemy)
		if not x or not tx then return math.huge end
		distance = H.dist2d_xy(x, y, tx, ty)
	end
	return H.hit_eta(me, enemy, own, distance, now, H.get_ping(), true)
end

function H.satanic_target(me, enemy, own, now, info, distance)
	if H.healing_disabled(me) then return false end
	info = info or H.inspect_enemy(me, enemy, now)
	if info.invuln or info.out_of_game or info.untargetable or info.ethereal or info.no_damage
		or info.banish_rem > 0 or H.carapace_risk(me, enemy, own, now) then return false end
	local eta
	if own.satanic_active and (own.satanic_rem or 0) > 0 then
		eta = sustain_eta(me, enemy, own, now, distance)
		if own.satanic_rem <= eta + 0.035 then return false end
	end
	local props = Enum.ModifierFunction
	local get = type(NPC.GetModifierPropertyHighest) == "function" and NPC.GetModifierPropertyHighest or NPC.GetModifierProperty
	local dodge = false
	if props and type(get) == "function" then
		local phys = props.MODIFIER_PROPERTY_ABSOLUTE_NO_DAMAGE_PHYSICAL
		if phys and (get(enemy, phys) or 0) > 0 then return false end
		local evade = props.MODIFIER_PROPERTY_EVASION_CONSTANT
		dodge = evade and (get(enemy, evade) or 0) >= 100
	end
	local wind = NPC.GetModifier(enemy, "modifier_windrunner_windrun")
	if not wind and not dodge then return true end
	local pierce = Enum.ModifierState.MODIFIER_STATE_CANNOT_MISS
	if pierce and NPC.HasState(me, pierce) then return true end
	local mkb = NPC.GetItem(me, "item_monkey_king_bar", true)
	if mkb and (type(Item.IsItemEnabled) ~= "function" or Item.IsItemEnabled(mkb)) then return true end
	local die = wind and (Modifier.GetDieTime(wind) or 0) or 0
	if die <= 0 then return false end
	eta = eta or sustain_eta(me, enemy, own, now, distance)
	return eta < math.huge and die - now + 0.035 < eta
end

local function save_spell_contact(me, own, mx, my, now, ping)
	local first, pierces = math.huge, false
	local window = ping + 0.28
	local step = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick() or 0
	local limit = window + H.clamp(step, 0.034, 0.067)
	local function watch(rec, rem, latest)
		if not rem or rem < ping + 0.02 or rem > limit then return end
		if not rec.pierce and own.debuff_immune and own.bkb_rem > (latest or rem) + 0.05 then return end
		first = math.min(first, rem)
		pierces = pierces or rec.pierce == true
	end
	for key, rec in pairs(state.dodge_projs) do
		if not state.dodge_handled["proj_" .. tostring(key)] and (not rec.response or now >= rec.response.deadline) then
			watch(rec, rec.impact_at - now)
		end
	end
	for key, rec in pairs(state.dodge_linear) do
		local id = "lin_" .. tostring(key)
		if not state.dodge_handled[id] and not state.dodge_pending[id] and now < rec.expires_at then
			local rem, offset = H.dodge_linear_contact(rec, mx, my, now, ping + 0.02, limit + (rec.front_radius and 0.45 or 0))
			local edge, latest, trail
			if rem and rec.front_radius then edge, latest, trail = H.dodge_line_front(me, rec, rem, offset, ping) end
			if edge or rec.ab_name ~= "invoker_tornado" then watch(rec, edge or rem, trail or latest) end
		end
	end
	return first <= window, pierces
end

local function best_katana_heal(me, own, enemies, now, mx, my)
	local kat = state.ab.katana
	local team = Entity.GetTeamNum(me)
	local range = H.eff_cast_range(me, kat)
	if range <= 0 then range = H.katana_e_range(me) end
	local ping = H.get_ping()
	local delay = ping + (Ability.GetCastPoint(kat, true) or 0) + (state.stance == "sai" and math.max(0.12, ping) or 0)
	local function score(e)
		if not H.is_valid_enemy_hero(e, team, false) then return end
		local x, y, z = H.unit_xy(e)
		if not x then return end
		local d = H.dist2d_xy(mx, my, x, y)
		if d > range then return end
		local info = H.inspect_enemy(me, e, now)
		if info.katana_stacks < 150 or info.linken or (cfg.reflect_safe and info.lotus) or info.ethereal or info.invuln
			or info.out_of_game or info.untargetable or info.no_damage or info.banish_rem > 0 then return end
		local turn = type(NPC.GetTimeToFacePosition) == "function" and NPC.GetTimeToFacePosition(me, Vector(x, y, z or 0)) or 0
		local eta = delay + math.max(0, turn)
		if info.katana_bleed_rem <= eta or H.carapace_risk(me, e, own, now, eta)
			or H.contact_risk(me, e, own, now, "kez_kazurai_katana", d, info) or H.katana_reflect(own, info, turn) then return end
		if NPC.IsRunning(e) then
			local pos = H.predict_pos(e, eta, now)
			if not pos or H.dist2d_xy(mx, my, pos.x, pos.y) > range then return end
		end
		local net = H.calc_katana_execute(me, e, info).burst_net
		local useful = math.min(net, Entity.GetHealth(e) or 0, own.max_hp - own.hp)
		if useful > 0 then return useful, eta, d, Entity.GetIndex(e) end
	end
	local best, value, eta, dist, id
	for i = 1, #enemies do
		local v, t, d, k = score(enemies[i])
		if v and (not best or v > value or (v == value and (t < eta or (t == eta and (d < dist or (d == dist and k < id)))))) then
			best, value, eta, dist, id = enemies[i], v, t, d, k
		end
	end
	if best and score(best) then return best, eta end
end

do
	local ms = Enum.ModifierState
	local S, R = 1 << ms.MODIFIER_STATE_SILENCED, 1 << ms.MODIFIER_STATE_ROOTED
	local fixed = {
		modifier_orchid_malevolence_debuff = S,
		modifier_bloodthorn_debuff = S,
		modifier_silencer_global_silence = S,
		modifier_silencer_last_word_disarm = S,
		modifier_skywrath_mage_ancient_seal = S,
		modifier_death_prophet_silence = S,
		modifier_drowranger_wave_of_silence = S,
		modifier_muerta_the_calling_silence = S,
		modifier_earth_spirit_geomagnetic_grip_debuff = S,
		modifier_kez_talon_toss_silence = S,
		modifier_rod_of_atos_debuff = R,
		modifier_gungir_debuff = R,
		modifier_gungnir_debuff = R,
		modifier_crystal_maiden_frostbite = R,
		modifier_treant_overgrowth = R,
		modifier_naga_siren_ensnare = R,
		modifier_meepo_earthbind = R,
		modifier_ember_spirit_searing_chains = R,
		modifier_lone_druid_spirit_bear_entangle_effect = R,
		modifier_troll_warlord_berserkers_rage_ensnare = R,
		modifier_abyssal_underlord_pit_of_malice_ensare = R,
		modifier_dark_willow_bramble_maze = R,
		modifier_oracle_fortunes_end_purge = R,
		modifier_bex_cosmic_horrors_rooted = R,
		modifier_rooted_undispellable = -R,
		modifier_doom_bringer_doom = -S,
		modifier_doom_bringer_doom_aura_enemy = -S,
		modifier_disruptor_static_storm = -S,
		modifier_riki_smoke_screen = -S,
		modifier_night_stalker_crippling_fear = -S,
		modifier_grimstroke_ink_creature_debuff = -S,
		modifier_item_mask_of_madness_berserk = -S,
	}

	local function source(m, name, active)
		local channel = fixed[name]
		if channel then return channel end
		local generic = name == "modifier_silence" and S or name == "modifier_rooted" and R
		if generic then
			channel = generic
		else
			local mask = Modifier.GetState and Modifier.GetState(m)
			if type(mask) ~= "number" or mask % 1 ~= 0 then return 0 end
			channel = mask & active
			if channel == 0 then return 0 end
		end
		if (Modifier.GetProvidedByAura and Modifier.GetProvidedByAura(m))
			or (Modifier.IsDebuff and not Modifier.IsDebuff(m)) then return -channel end
		local ab = Modifier.GetAbility and Modifier.GetAbility(m)
		local dt = Enum.DispellableTypes
		if ab and Entity.IsAbility(ab) and dt and Ability.GetDispellableType then
			local kind = Ability.GetDispellableType(ab)
			if kind == dt.SPELL_DISPELLABLE_NO or kind == dt.SPELL_DISPELLABLE_YES_STRONG then return -channel end
			if kind ~= nil and kind == dt.SPELL_DISPELLABLE_YES and Modifier.IsDebuff and Modifier.GetProvidedByAura then return channel end
		end
		return generic or -channel
	end

	function H.cleanse_control(me, own, now, extra)
		if not own.silenced and not own.rooted then return false end
		if own.basic_relief == nil then
			local active = (own.silenced and S or 0) | (own.rooted and R or 0)
			local blocked, root, silence = 0, 0, 0
			local delay = H.get_ping() + 0.06
			local mods = own.control_mods or NPC.GetModifiers(me)
			for i = 1, mods and #mods or 0 do
				local m = mods[i]
				local flag = m and source(m, Modifier.GetName(m), active) or 0
				if flag < 0 then
					blocked = blocked | -flag
				elseif flag > 0 then
					local die = Modifier.GetDieTime(m) or 0
					local left = die > 0 and die - now - delay or math.huge
					if flag & active & S ~= 0 then silence = math.max(silence, left) end
					if flag & active & R ~= 0 then root = math.max(root, left) end
				end
			end
			own.basic_complete = blocked & active == 0 and (not own.silenced or silence > 0) and (not own.rooted or root > 0)
			own.basic_relief = math.max(blocked & S == 0 and silence or 0, blocked & R == 0 and root or 0)
		end
		return own.basic_relief > (extra or 0)
	end

	function H.save_order_blocked(me)
		local st = Enum.ModifierState
		return (st.MODIFIER_STATE_NIGHTMARED and NPC.HasState(me, st.MODIFIER_STATE_NIGHTMARED))
			or (st.MODIFIER_STATE_COMMAND_RESTRICTED and NPC.HasState(me, st.MODIFIER_STATE_COMMAND_RESTRICTED))
			or (st.MODIFIER_STATE_OUT_OF_GAME and NPC.HasState(me, st.MODIFIER_STATE_OUT_OF_GAME))
	end

	function H.save_disarm_rem(me, own, now, ping)
		if NPC.HasModifier(me, "modifier_heavens_halberd_debuff") or H.healing_disabled(me) then return false end
		local mods, left = own.control_mods or NPC.GetModifiers(me), 0
		local flag = 1 << ms.MODIFIER_STATE_DISARMED
		for i = 1, mods and #mods or 0 do
			local m = mods[i]
			local name = m and Modifier.GetName(m)
			if name == "modifier_invoker_deafening_blast_disarm" or name == "modifier_oracle_fates_edict" then
				local caster = Modifier.GetCaster(m)
				if (name == "modifier_oracle_fates_edict" and not caster) or (caster and (not Entity.IsEntity(caster) or Entity.GetTeamNum(caster) == Entity.GetTeamNum(me)))
					or (Modifier.IsDebuff and not Modifier.IsDebuff(m)) or (Modifier.GetProvidedByAura and Modifier.GetProvidedByAura(m)) then return false end
				local ab = Modifier.GetAbility and Modifier.GetAbility(m)
				if ab and Entity.IsAbility(ab) and Enum.DispellableTypes and Ability.GetDispellableType
					and Ability.GetDispellableType(ab) ~= Enum.DispellableTypes.SPELL_DISPELLABLE_YES then return false end
				left = math.max(left, (Modifier.GetDieTime(m) or 0) - now)
			elseif m and Modifier.GetState then
				local mask = Modifier.GetState(m)
				if type(mask) == "number" and mask % 1 == 0 and mask & flag ~= 0 then return false end
			end
		end
		return left > ping + 0.10 and left or false
	end

	function H.pending_freeze(me, now, ping)
		local cold = NPC.GetModifier(me, "modifier_cold_feet")
		if not cold then return false end
		local left = (Modifier.GetDieTime(cold) or 0) - now - ping
		return left > 0.035 and left < 0.34
	end
end

function H.protect_before_echo(me, own, now, delay, ping)
	local st = Enum.ModifierState
	if st.MODIFIER_STATE_ATTACK_IMMUNE and NPC.HasState(me, st.MODIFIER_STATE_ATTACK_IMMUNE) then return false end
	local total, ranged, first, last = 0, 0, math.huge, 0
	for key, rec in pairs(state.incoming) do
		local t = rec.impact_at - now
		if t >= ping + 0.02 and t <= delay and pending_hit(me, key, rec, now) then
			total = total + (rec.dmg_est or 0)
			first = math.min(first, rec.impact_at)
			if rec.is_ranged then
				ranged = ranged + (rec.dmg_est or 0)
				last = math.max(last, t)
			end
		end
	end
	if first == math.huge then return false end
	local hp = own.hp + H.physical_barrier(me)
	local combo, later = state.active_mode == "COMBO", nil
	if H.allow_auto_parry() and H.ab_ready(state.ab.switch, 0, now) then
		local hit = H.find_best_parry_threat(me, combo, now)
		if hit and hit.impact_at <= now + delay and (total >= hp or H.bex_parry_hit(me, hit, now)) then
			if hit.impact_at > first then later = hit.impact_at
			elseif H.tick_auto_parry(me, combo, now) then return true end
		end
	end
	if ranged >= hp and H.tick_auto_save(me, now, last) then return true end
	if not later then return false end
	for key, rec in pairs(state.incoming) do
		if rec.impact_at < later and rec.impact_at - now >= ping + 0.02 and pending_hit(me, key, rec, now) then
			hp = hp - (rec.dmg_est or 0)
		end
	end
	return hp > 0 and H.tick_auto_parry(me, combo, now)
end

function H.tick_auto_save(me, now, echo_last)
	if not cfg.auto_save then return false end
	local threshold = cfg.save_hp_pct or 28
	if not cfg.auto_dodge and not state.tick_cache.save_pending
		and (Entity.GetHealth(me) or 0) * 100 > math.max(1, Entity.GetMaxHealth(me) or 1) * threshold then return false end
	local ab = H.refresh_abilities(me, now)
	local self_info = H.inspect_self(me, now)
	if state.tick_cache.save_pending then check_save_result(me, self_info, now) end
	if state.tick_cache.cyclone_probe and cyclone_wait(me, self_info, now) then return false end
	if self_info.hp * 100 > self_info.max_hp * threshold then return false end
	local in_lock = now < (state.save_active_until or 0)
	local sat_lock = in_lock and state.save_last_kind == "satanic"
	local in_grace = now < (state.dodge_save_grace_until or 0)
	local needs_dispel = H.cleanse_control(me, self_info, now)
	if not needs_dispel and (in_grace or (in_lock and not sat_lock)) then return false end
	if H.save_order_blocked(me) or self_info.in_fountain or self_info.raptor_active or self_info.parrying or (self_info.invis and not self_info.is_revealed) or self_info.stunned or self_info.hexed or H.is_self_channeling_or_tp(me) or H.is_any_kez_cast_phase(me) then
		return false
	end
	if now < (state.claw_flight_until or 0) and not self_info.rooted and not self_info.coiled then
		return false
	end
	if now < (state.manual_pause_until or 0) then
		return false
	end
	if H.foreign_busy(me, now) then
		return false
	end
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return false end
	local my_team = Entity.GetTeamNum(me)
	local enemies = Heroes.InRadius(Vector(mx, my, mz or 0), 900, my_team, Enum.TeamType.TEAM_ENEMY, true, true) or {}
	local ping = H.get_ping()
	local incoming, shots, shot = 0, 0, nil
	local has_threat = false
	for key, rec in pairs(state.incoming) do
		if pending_hit(me, key, rec, now) and rec.impact_at - now <= 0.65 then
			if not rec.is_ranged then
				has_threat = true
			elseif rec.impact_at - now >= ping + 0.02 or (rec.parry_serial and rec.parry_serial == state.orders.serial) then
				incoming = incoming + (rec.dmg_est or 0)
				shots, shot = shots + 1, rec
			end
		end
	end
	local lethal_flight = incoming >= self_info.hp and incoming >= self_info.hp + H.physical_barrier(me)
	local spell_contact, pierces = false, false
	if next(state.dodge_projs) or next(state.dodge_linear) then
		spell_contact, pierces = save_spell_contact(me, self_info, mx, my, now, ping)
	end
	if #enemies == 0 and not has_threat and not lethal_flight and not spell_contact then return false end
	local melee_target = false
	local melee_atk_safe = false
	local sat_dispel = false
	local echo_cover = false
	local mana = self_info.mana
	local parry_later = false
	if lethal_flight and shots == 1 and not spell_contact and not self_info.silenced and not needs_dispel and H.allow_auto_parry() and cfg.parry_ranged then
		if shot.parry_serial and shot.parry_serial == state.orders.serial and state.parry_own and ab.parry and Entity.IsAbility(ab.parry) then
			parry_later = (Ability.GetCooldown(ab.parry) or 0) > 0.05
		elseif shot.impact_at - now > ping + 0.28 then
			parry_later = (state.stance == "sai" and H.ab_ready(ab.parry, mana, now))
				or (state.stance == "katana" and (cfg.parry_swap_mode == 0 or (cfg.parry_swap_mode == 1 and self_info.has_scepter))
					and H.ab_off_cd(ab.parry, mana) and H.ab_ready(ab.switch, 0, now))
		end
	end
	local use_items = cfg.save_use_items and cfg.items_enable and not self_info.muted
	local disarm_rem = self_info.disarmed and use_items and not self_info.rooted and not self_info.silenced and not self_info.invis
		and #enemies == 1 and not H.slot_steps_active() and state.active_mode ~= "ESCAPE" and not in_lock and not in_grace
		and not state.tick_cache.save_pending and not state.orders.external
		and not has_threat and not spell_contact and not lethal_flight and shots == 0 and not next(state.dodge_projs)
		and not next(state.dodge_linear) and H.save_disarm_rem(me, self_info, now, ping)
	local sat = use_items and not self_info.satanic_active and (not self_info.disarmed or disarm_rem) and H.item_allowed_combo("item_satanic")
		and H.find_ready_item(me, "item_satanic", mana, now)
	local melee_reach = (sat or sat_lock or self_info.satanic_active or disarm_rem) and H.satanic_melee_reach(me, self_info)
	for i = 1, #enemies do
		if has_threat and (not melee_reach or melee_atk_safe) then break end
		local e = enemies[i]
		if H.is_valid_enemy_hero(e, my_team, false) then
			local ex, ey = H.unit_xy(e)
			if ex and ey then
				local d = H.dist2d_xy(mx, my, ex, ey)
				local invuln = NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) == true
				local out_g = (Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME ~= nil and NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME) == true) or false
				if melee_reach and d <= melee_reach and not invuln and not out_g then
					if needs_dispel and sat then sat_dispel = true end
					local info = H.inspect_enemy(me, e, now)
					if (not disarm_rem or (d <= H.ordinary_reach(me, self_info, e) and not info.blade_mail and not info.is_channeling and not NPC.IsRunning(e)
						and type(NPC.IsVisible) == "function" and NPC.IsVisible(e) and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_INVISIBLE)
						and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE)
						and disarm_rem > H.hit_eta(me, e, self_info, d, now, ping) + 0.10
						and not H.can_answer_soon(e, info, self_info, d, ping + 0.20)))
						and H.satanic_target(me, e, self_info, now, info, d) then
						local gap, cover = H.satanic_reflect_gap(me, e, self_info, now, info)
						if not gap then
							melee_target = true
							if cover == "echo" then echo_cover = true end
							if not H.lethal_attack_return(me, e, self_info, now) then
								melee_atk_safe = true
							end
						end
					end
				end
				if not has_threat and not (parry_later and e == shot.src) and not invuln and not out_g and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_STUNNED)
					and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_HEXED) then
					local e_atk_r = (NPC.GetAttackRange(e) or 150) + (NPC.GetAttackRangeBonus(e) or 0)
					if (d <= e_atk_r + 260 and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_DISARMED))
						or (d <= 650 and (NPC.FindRotationAngle(e, Vector(mx, my, mz or 0)) or 3) <= 0.85) then
						has_threat = true
					end
				end
			end
		end
	end
	if not has_threat and not lethal_flight and not spell_contact then
		return false
	end
	if parry_later and not has_threat then return false end
	local can_heal = (self_info.has_shard or sat or sat_lock or self_info.satanic_active) and not H.healing_disabled(me)
	local sat_out_of_range = sat_lock and (not melee_target or not can_heal)
	if in_lock and not needs_dispel and not sat_out_of_range then return false end
	local function reserve(sec, kind, ok, eta)
		if ok then
			local cast = state.orders.last_ab
			local name = state.orders.last_action
			if kind == "cyclone" then note_cyclone(me, cast, now, ping) end
			local deadline = now + (eta or (ping + (Ability.GetCastPoint(cast, true) or 0))) + 0.12
			state.tick_cache.save_pending = {
				me = me, ab = cast, kind = kind, name = name, item = name:sub(1, 5) == "item_",
				deadline = deadline, expires = now + sec,
			}
			state.save_active_until = deadline
			state.save_last_kind = kind
		end
		return ok
	end
	local function try_cyclone()
		if not use_items or self_info.debuff_immune then return false end
		local ww = H.item_allowed_combo("item_wind_waker") and H.find_ready_item(me, "item_wind_waker", mana, now)
		if ww then
			return reserve(1.2, "cyclone", H.issue_cast_target(ww, me, now, false, "save_wind_waker"))
		end
		local cyc = H.item_allowed_combo("item_cyclone") and H.find_ready_item(me, "item_cyclone", mana, now)
		if cyc then
			return reserve(1.2, "cyclone", H.issue_cast_target(cyc, me, now, false, "save_eul"))
		end
		return false
	end
	if lethal_flight and not in_grace and (not in_lock or sat_out_of_range) then
		if try_cyclone() then return true end
	end
	if spell_contact and pierces and not in_grace and (not in_lock or sat_out_of_range) and try_cyclone() then return true end
	if not has_threat and (not spell_contact or pierces) then return false end
	if use_items and (needs_dispel or H.pending_freeze(me, now, ping) or (disarm_rem and melee_atk_safe)) then
		local manta = H.item_allowed_combo("item_manta") and H.find_ready_item(me, "item_manta", mana, now) or nil
		if manta then
			local ok = H.issue_cast_no_target(me, manta, now, false, "save_manta")
			if ok then H.dodge_note_disjoint("manta", manta, now) end
			return reserve(0.6, "manta", ok)
		end
	end
	if in_lock and not sat_out_of_range then
		return false
	end
	if in_grace then
		return false
	end
	local satanic_hold = can_heal and (self_info.satanic_rem or 0) > ping + 0.12 and melee_target and not self_info.disarmed and not self_info.silenced and not self_info.rooted
	local function try_raptor_save()
		if not cfg.save_use_raptor or self_info.silenced or not ab.raptor or not H.ab_off_cd(ab.raptor, mana) then return false end
		local val = H.calc_raptor_value(me, now)
		if H.raptor_reflect_unsafe(val, self_info) or ((val.real_count < 1 or val.est_heal <= 0) and not H.cleanse_control(me, self_info, now, H.raptor_cast_time())) then return false end
		local st = H.want_stance(me, "katana", now)
		if st == "swapped" or st == "wait" then return true end
		if st == "ready" and H.ab_ready(ab.raptor, mana, now) then
			return reserve(1.2, "raptor", H.issue_cast_no_target(me, ab.raptor, now, false, "save_raptor"))
		end
		return false
	end
	if echo_last then
		return lethal_flight and cfg.save_use_raptor and H.ab_ready(ab.raptor, mana, now)
			and echo_last <= (ping + H.dodge_special(ab.raptor, "invuln_period", 0.20)) * 0.75
			and try_raptor_save()
	end
	if satanic_hold and not melee_atk_safe then
		if try_raptor_save() then return true end
	end
	local allow_fallback = (not satanic_hold) or (not melee_atk_safe and not echo_cover)
	if use_items then
		if sat and can_heal and has_threat and (sat_dispel or melee_atk_safe) then
			return reserve(1.6, "satanic", H.issue_cast_no_target(me, sat, now, false, "save_satanic"))
		end
		if allow_fallback then
			local mh = cfg.neutrals_enable and H.item_allowed_combo("item_minotaur_horn") and H.find_ready_item(me, "item_minotaur_horn", mana, now) or nil
			if mh and not self_info.debuff_immune then
				return reserve(1.6, "bkb", H.issue_cast_no_target(me, mh, now, false, "save_minotaur"))
			end
			local bkb = H.item_allowed_combo("item_black_king_bar") and H.find_ready_item(me, "item_black_king_bar", mana, now) or nil
			if bkb and not self_info.debuff_immune then
				return reserve(1.6, "bkb", H.issue_cast_no_target(me, bkb, now, false, "save_bkb"))
			end
			local fl = cfg.neutrals_enable and H.item_allowed_combo("item_flicker") and H.find_ready_item(me, "item_flicker", mana, now) or nil
			if fl and has_threat and not self_info.rooted and not self_info.coiled and not (cfg.rupture_safe and self_info.ruptured) then
				return reserve(0.6, "flicker", H.issue_cast_no_target(me, fl, now, false, "save_flicker"))
			end
		end
		if allow_fallback and try_cyclone() then return true end
	end
	if not has_threat then return false end
	if can_heal and self_info.has_shard and not self_info.silenced and not self_info.disarmed and ab.katana and H.ab_off_cd(ab.katana, mana) then
		local target, eta = best_katana_heal(me, self_info, enemies, now, mx, my)
		if target then
			local st = H.want_stance(me, "katana", now)
			if st == "swapped" or st == "wait" then return true end
			if st == "ready" and H.ab_ready(ab.katana, mana, now) then
				return reserve(0.6, "katana_heal", H.issue_cast_target(ab.katana, target, now, false, "save_katana_heal"), eta)
			end
		end
	end
	if not satanic_hold and try_raptor_save() then return true end
	if allow_fallback and cfg.save_use_veil and not self_info.silenced and ab.veil and H.ab_off_cd(ab.veil, mana) and not self_info.invis then
		local st = H.want_stance(me, "sai", now)
		if st == "swapped" or st == "wait" then return true end
		if st == "ready" and H.ab_ready(ab.veil, mana, now) then
			local ok = H.issue_cast_no_target(me, ab.veil, now, false, "save_veil")
			if ok then
				state.invis_guard_until = now + 1.35
				state.invis_guard_repress = false
				H.dodge_note_disjoint("veil", ab.veil, now)
			end
			return reserve(1.2, "veil", ok)
		end
	end
	return false
end

local function escape_walk_guard(me, own, now, urgent_limit)
	if own.in_fountain or own.invis or own.silver_edge_ready then return false end
	if own.parrying then
		if state.parry_own and state.parry_kind == "ranged" then
			for _, rec in pairs(state.incoming) do rec.parry_serial = nil end
		end
		return true
	end
	if NPC.HasModifier(me, "modifier_wind_waker") then return false end
	if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) or H.save_order_blocked(me) then return true end
	if now < (state.cast_lock_until or 0) and state.orders.last_action == "kez_raptor_dance" then return true end
	local low = own.hp * 100 <= own.max_hp * (cfg.save_hp_pct or 28)
	local spells = low and cfg.auto_dodge and next(state.dodge_projs) ~= nil
	local items = low and cfg.auto_save and cfg.save_use_items and cfg.items_enable and not own.muted
	local parry = cfg.parry_ranged and H.allow_auto_parry() and state.stance == "sai" and not own.silenced
	local tc = state.tick_cache
	if tc.save_pending then check_save_result(me, own, now) end
	local wait = tc.cyclone_probe and cyclone_wait(me, own, now)
	local shot, rem
	local immune = Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE
	if (items or parry) and next(state.incoming) and not (immune and NPC.HasState(me, immune)) then
		local ping = H.get_ping()
		local total, count, disjoint, first = 0, 0, true, math.huge
		for key, rec in pairs(state.incoming) do
			if rec.is_ranged and pending_hit(me, key, rec, now) then
				local t = rec.impact_at - now
				if t >= ping + 0.02 and t <= (urgent_limit or 0.65) then
					count, shot, rem, first = count + 1, rec, t, math.min(first, t)
					total = total + (rec.dmg_est or 0)
					disjoint = disjoint and rec.disjoint and not (rec.response and rec.response.kind == "manta")
				end
			end
		end
		if total >= own.hp and total >= own.hp + H.physical_barrier(me) then
			if wait and first <= ping + 0.10 then
				wait = cyclone_wait(me, own, now, { { rem = first } })
			end
			if count == 1 and not spells and state.parry_own and shot.parry_serial == state.orders.serial
				and state.ab.parry and Entity.IsAbility(state.ab.parry) then
				local pending = now < (state.parry_started_at or 0) + ping + 0.09 and rem > ping + 0.09
				if pending or (Ability.GetCooldown(state.ab.parry) or 0) > 0.05 then return true end
			end
			if parry and count == 1 and H.ab_ready(state.ab.parry, own.mana, now) then
				local turn = type(NPC.GetTimeToFacePosition) == "function" and NPC.GetTimeToFacePosition(me, Vector(shot.sx, shot.sy, shot.sz or 0)) or 0
				parry = rem >= ping + 0.02 + math.max(0, turn) and (not wait or rem <= ping + 0.09)
			else
				parry = false
			end
			if not wait and items and (not parry or spells) and now >= (state.save_active_until or 0)
				and now >= (state.dodge_save_grace_until or 0) then
				if not own.debuff_immune then
					local ww = H.item_allowed_combo("item_wind_waker") and H.find_ready_item(me, "item_wind_waker", own.mana, now)
					local cyc = ww or (H.item_allowed_combo("item_cyclone") and H.find_ready_item(me, "item_cyclone", own.mana, now))
					if cyc and H.issue_cast_target(cyc, me, now, false, "esc_cyclone") then
						note_cyclone(me, cyc, now, ping)
						return true
					end
				end
				local manta = disjoint and H.item_allowed_combo("item_manta") and H.find_ready_item(me, "item_manta", own.mana, now)
				if manta and H.issue_cast_no_target(me, manta, now, false, "esc_manta") then
					H.dodge_note_disjoint("manta", manta, now)
					return true
				end
			end
		else
			parry = false
		end
	else
		parry = false
	end
	if spells and H.tick_auto_dodge(me, now, true, urgent_limit) then return true end
	if parry and rem <= H.get_ping() + 0.28 and H.tick_auto_parry(me, false, now, shot) then return true end
	return wait
end

function H.tick_tree_escape(me, now)
	local ab = H.refresh_abilities(me, now)
	local self_info = H.inspect_self(me, now)
	if self_info.stunned or self_info.hexed or self_info.raptor_active or H.is_self_channeling_or_tp(me) or H.is_any_kez_cast_phase(me) then
		return
	end
	if now < (state.manual_pause_until or 0) then
		return
	end
	if now < (state.escape_claw_until or 0) and not self_info.rooted and not self_info.coiled then
		return
	end
	if now < (state.claw_flight_until or 0) and not self_info.rooted and not self_info.coiled then
		return
	end
	if (state.orders.last_action=="kez_raptor_dance" or state.orders.last_action=="kez_ravens_veil")
		and now<(state.cast_lock_until or 0) and state.orders.last_ab and Entity.IsAbility(state.orders.last_ab) then
		local cast=state.orders.last_ab
		if now<state.cast_lock_until-(Ability.GetCastPoint(cast,true) or 0)+0.085 or (Ability.GetCooldown(cast) or 0)>0.05 then return end
	end
	if cfg.auto_dodge and not self_info.rooted then
		local w = state.return_watch
		local glimpse = w and w["modifier_disruptor_glimpse"]
		local guard = glimpse and not glimpse.sent and glimpse.due>now and glimpse.due-now<=0.65+H.get_ping()
		if not guard and next(state.dodge_linear) then
			local x,y=H.unit_xy(me)
			for _,lp in pairs(state.dodge_linear) do
				if lp.front_radius and x and y and now<lp.expires_at and H.dodge_linear_contact(lp,x,y,now,0.04,0.85+H.get_ping()) then
					guard=true
					break
				end
			end
		end
		if guard and H.tick_auto_dodge(me,now) then return end
		if now<(state.dodge_move_until or 0) or (w and w.pending and now<w.pending.due+0.12) then return end
		if guard and state.tick_cache.line_escape_at==now then
			if now >= (state.orders.next_order_at or 0) and not H.foreign_busy(me,now) and not H.is_any_kez_cast_phase(me) then
				local pos=Input.GetWorldCursorPos()
				local x,y=H.unit_xy(me)
				if x and y and pos and not H.is_segment_in_danger_zone(me,x,y,pos.x,pos.y,now,24) then H.issue_move(me,pos,now,"esc_move") end
			end
			return
		end
	end
	if H.foreign_busy(me, now) then return end
	local invis_protected = cfg.invis_guard and (not self_info.is_revealed) and (not state.invis_guard_escape_repress) and (now < (state.invis_guard_until or 0))
	if now < (state.orders.next_order_at or 0) then
		local path = state.tick_cache.walk
		if cfg.escape_fallback and not self_info.rooted and not invis_protected
			and path and path.tag == "esc_move" and path.owner == me and path.serial == state.orders.serial
			and now > path.sent and (next(state.incoming) or next(state.dodge_projs)) then
			local step = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick() or 0
			local delay = math.max(state.orders.next_order_at - now, H.clamp(step, 0.034, 0.067))
			escape_walk_guard(me, self_info, now, H.get_ping() + 0.02 + delay)
		end
		return
	end
	if self_info.rooted then
		state.hud.tree_prev = nil
		if H.tick_auto_dodge(me, now) then return end
	end
	local cpos = Input.GetWorldCursorPos()
	if not cpos then return end
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return end
	local mana = self_info.mana
	local claw = ab.claw
	local claw_rng = claw and H.eff_cast_range(me, claw) or 650
	if claw_rng < 400 then claw_rng = 650 end
	local tree, tpos = nil, nil
	if not self_info.rooted and not self_info.coiled and (not cfg.rupture_safe or not self_info.ruptured) then
		tree, tpos = H.find_best_escape_tree(me, cpos, claw_rng, now)
	end
	state.hud.tree_prev = tpos
	if not invis_protected and not self_info.silenced and tree and tpos and claw and H.ab_off_cd(claw, mana) then
		local st = H.want_stance(me, "katana", now)
		if st == "swapped" or st == "wait" then
			return
		end
		if st == "ready" and H.ab_ready(claw, mana, now) then
			if H.issue_cast_tree(me, claw, tree, tpos, now, "tree_escape") then
				state.escape_claw_until = state.claw_flight_until
				state.escape_claw_pos = tpos
				state.escape_claw_started_at = now
			end
			return
		end
	end
	if cfg.escape_fallback then
		if not invis_protected and not self_info.rooted and not self_info.coiled and not (cfg.rupture_safe and self_info.ruptured) and cfg.items_enable then
			local bk, bk_nm = H.find_ready_blink(me, mana, now)
			if bk then
				local d = H.dist2d_xy(mx, my, cpos.x, cpos.y)
				if d >= 120 then
					local nx, ny = (cpos.x - mx) / d, (cpos.y - my) / d
					local wd = math.min(cfg.blink_max_dist or 1200, H.blink_cast_range(me, bk, bk_nm), d)
					local bx, by = mx + nx * wd, my + ny * wd
					if wd >= 100 and not H.is_pos_in_danger_zone(me, bx, by, now, 24) then
						local bp = Vector(bx, by, mz or 0)
						if not (GridNav and type(GridNav.IsTraversable) == "function") or GridNav.IsTraversable(bp) then
							if H.issue_cast_pos(bk, bp, now, false, "esc_blink") then
								local turn = type(NPC.GetTimeToFacePosition) == "function" and NPC.GetTimeToFacePosition(me, bp) or 0
								H.dodge_note_disjoint("blink", bk, now, mx, my, bp, turn)
							end
							return
						end
					end
				end
			end
			if cfg.neutrals_enable and H.item_allowed_combo("item_flicker") then
				local fl = H.find_ready_item(me, "item_flicker", mana, now)
				if fl then
					H.issue_cast_no_target(me, fl, now, false, "esc_flicker")
					return
				end
			end
		end
		if not invis_protected and not self_info.silenced and ab.veil and H.ab_off_cd(ab.veil, mana) and not self_info.invis then
			local st = H.want_stance(me, "sai", now)
			if st == "swapped" or st == "wait" then return end
			if st == "ready" and H.ab_ready(ab.veil, mana, now) then
				if H.issue_cast_no_target(me, ab.veil, now, false, "esc_veil") then
					state.invis_guard_until = now + 1.35
					state.invis_guard_repress = false
					state.invis_guard_escape_repress = false
					H.dodge_note_disjoint("veil", ab.veil, now)
				end
				return
			end
		end
		if not invis_protected and not self_info.silenced and ab.echo and H.ab_off_cd(ab.echo, mana) and not self_info.coiled and (not cfg.rupture_safe or not self_info.ruptured) then
			local d = H.dist2d_xy(mx, my, cpos.x, cpos.y)
			if d <= 1 or self_info.rooted then return end
			local nx, ny = (cpos.x - mx) / d, (cpos.y - my) / d
			local ang = NPC.FindRotationAngle(me, cpos) or 0
			local rot = ang <= 0.30 and Entity.GetRotation(me)
			local fwd = rot and rot:GetForward()
			local fx, fy = fwd and fwd.x or nx, fwd and fwd.y or ny
			local dash = H.positive_special(ab.echo, "travel_distance", 250)
			local blocked = H.is_segment_in_danger_zone(me, mx, my, mx + fx * dash, my + fy * dash, now, 24, "echo")
			if not blocked and cfg.bm_safe then
				local cp = Ability.GetCastPoint(ab.echo, true) or 0
				blocked = H.echo_line_blocked(me, self_info, ab.echo, now, mx, my, fx, fy, H.get_ping() + (cp > 0 and cp or 0.20))
			end
			if not blocked and (ang > 0.30 or fwd) then
				local st = H.want_stance(me, "katana", now)
				if st == "swapped" or st == "wait" then return end
				if st == "ready" then
					if ang > 0.30 then
						local step = math.min(d, 90)
						if not H.is_segment_in_danger_zone(me, mx, my, mx + nx * step, my + ny * step, now, 24) then
							H.issue_move(me, Vector(mx + nx * step, my + ny * step, mz or 0), now, "esc_echo_turn")
						end
						return
					end
					if H.ab_ready(ab.echo, mana, now) then
						H.issue_cast_no_target(me, ab.echo, now, false, "esc_echo")
						return
					end
				end
			end
		end
	end
	if cfg.escape_fallback and not self_info.rooted and not invis_protected
		and (next(state.dodge_projs) or next(state.incoming) or state.tick_cache.cyclone_probe)
		and escape_walk_guard(me, self_info, now) then return end
	if not self_info.rooted and not H.is_segment_in_danger_zone(me, mx, my, cpos.x, cpos.y, now, 24) then
		local tc = state.tick_cache
		local boost = cfg.escape_boost and state.stance == "katana"
			and (self_info.silenced or mana == 0 or (claw and Entity.IsAbility(claw) and mana < (Ability.GetManaCost(claw) or 0)))
		local rush = cfg.escape_rush and state.stance == "sai" and not self_info.silenced and self_info.falcon_rush_rem <= 0
		if (boost or rush) and cfg.escape_fallback and tc.escape_move_serial == state.orders.serial
			and tc.escape_move_at and now >= tc.escape_move_at and now - tc.escape_move_at <= 0.20
			and not self_info.coiled and not self_info.ruptured and not self_info.invis and not invis_protected
			and now >= (state.invis_guard_until or 0) and now >= (state.dodge_move_until or 0)
			and now >= (state.save_active_until or 0) and now >= (state.dodge_save_grace_until or 0)
			and NPC.IsRunning(me) and not H.switch_pending(now)
			and ((boost and H.ab_ready(ab.switch, 0, now)) or (rush and H.ab_ready(ab.falcon, mana, now))) then
			local function switch_gain(speed, base, dist, regen, cap)
				local sw = ab.switch
				local duration = H.positive_special(sw, "sai_swap_duration", 2)
				local cd = type(Ability.GetCooldownLength) == "function" and (Ability.GetCooldownLength(sw) or 0) or 0
				if cd <= 0 and type(NPC.GetCurrentLevel) == "function" then
					cd = 8 - 0.25 * (NPC.GetCurrentLevel(me) or 0)
				end
				if cd <= 0 or cd > 2 * duration or now < (state.last_swap_at or -999) + duration then return false end
				if dist < speed * duration * 0.75 then return false end
				local until_swap = cd + H.get_ping() + 0.10
				local available = regen and mana + math.max(0, regen) * until_swap or math.huge
				local silence = self_info.silenced and NPC.GetModifier(me, "modifier_silence")
				local blocked = silence and (Modifier.GetDieTime(silence) or 0) > now + until_swap
				local function soon(spell)
					return spell and Entity.IsAbility(spell) and (Ability.GetLevel(spell) or 0) > 0
						and (Ability.GetCooldown(spell) or 0) <= until_swap and (Ability.GetManaCost(spell) or 0) <= available
				end
				if not blocked and (soon(claw) or soon(ab.echo)) then return false end
				local bonus = H.positive_special(sw, "sai_swap_bonus_movement_speed", 12)
				if bonus <= 12 then
					local talent = H.kez_talent(me, "switch_weapons_swap_bonus")
					if H.talent_learned(talent) then bonus = bonus + H.positive_special(talent, "value", 6) end
				end
				local gain = math.min(cap - speed, math.min(speed, base) * bonus * 0.01)
				return gain * math.min(duration, dist / (speed + gain))
			end
			local props = Enum.ModifierFunction
			local function prop(key)
				return key and type(NPC.GetModifierProperty) == "function" and NPC.GetModifierProperty(me, key) or 0
			end
			local function rush_gain(speed, base, dist, regen, cap)
				local falcon = ab.falcon
				local level = math.min(4, Ability.GetLevel(falcon) or 0)
				local duration = H.positive_special(falcon, "duration", 3 + 0.75 * level)
				if speed > base * 0.80 or now < (state.orders.last_notarget_at[falcon] or -999) + duration then return false end
				local immune = Enum.ModifierState.MODIFIER_STATE_UNSLOWABLE
				if immune and NPC.HasState(me, immune) then return false end
				local resist = H.positive_special(falcon, "slow_resist", 15 * level)
				local lost = base - speed
				local measured = false
				if props and type(NPC.GetModifierProperty) == "function" then
					local slow = math.max(-prop(props.MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE),
						-prop(props.MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE_UNIQUE), prop(props.MODIFIER_PROPERTY_MOVESPEED_REDUCTION_PERCENTAGE))
					if props.MODIFIER_PROPERTY_MOVESPEED_BONUS_PERCENTAGE and slow <= 0 then return false end
					if slow > 0 then
						lost = math.min(lost, base * slow * 0.01)
						measured = slow >= 20
					end
					resist = math.max(0, resist - math.max(0, prop(props.MODIFIER_PROPERTY_SLOW_RESISTANCE_UNIQUE)))
						* H.clamp(1 - prop(props.MODIFIER_PROPERTY_SLOW_RESISTANCE_STACKING) * 0.01, 0, 1)
				end
				if lost < base * 0.20 or resist <= 0 then return false end
				local mods = NPC.GetModifiers(me)
				local rem = math.huge
				for i = 1, mods and #mods or 0 do
					local m = mods[i]
					local name = Modifier.GetName(m) or ""
					local named = name:sub(-5) == "_slow" and not name:find("attack_speed", 1, true) and not name:find("turn_rate", 1, true)
					local debuff = type(Modifier.IsDebuff) == "function" and Modifier.IsDebuff(m)
					if named or (measured and debuff) then
						local source = Modifier.GetCaster(m)
						local duration_left = (Modifier.GetDieTime(m) or 0) - now
						if duration_left > 0 and (debuff or (source and Entity.IsEntity(source) and Entity.GetTeamNum(source) ~= Entity.GetTeamNum(me))) then
							rem = math.min(rem, duration_left)
						end
					end
				end
				if rem == math.huge then return false end
				local gain = math.min(cap - speed, lost * resist * 0.01)
				local window = math.min(rem - H.get_ping() - 0.05, duration, dist / (speed + gain))
				if window < 1 then return false end
				local cost = Ability.GetManaCost(falcon) or 0
				local function reserved(spell, shared)
					if not spell or not Entity.IsAbility(spell) or (Ability.GetLevel(spell) or 0) <= 0 then return false end
					local ready = Ability.GetCooldown(spell) or 0
					if ready > duration then return false end
					local price = Ability.GetManaCost(spell) or 0
					local rate = math.max(0, regen or 0)
					return price <= mana + rate * duration and (shared or mana - cost + rate * ready < price)
				end
				if reserved(claw) or reserved(ab.veil) or reserved(ab.raptor) or reserved(ab.echo, not self_info.has_scepter) then return false end
				return gain * window
			end
			local function worth_speed()
				local sent = state.orders.sent_name
				if now < math.max(sent.item_blink or 0, sent.item_overwhelming_blink or 0, sent.item_arcane_blink or 0, sent.item_swift_blink or 0) then return false end
				local speed = NPC.GetMoveSpeed(me) or 0
				local dx, dy = cpos.x - mx, cpos.y - my
				local dist = math.sqrt(dx * dx + dy * dy)
				if speed <= 0 or speed >= 550 or dist < speed * 1.5 or (NPC.FindRotationAngle(me, cpos) or 3) > 0.30 then return false end
				local base = type(NPC.GetBaseSpeed) == "function" and NPC.GetBaseSpeed(me) or 310
				local regen = type(NPC.GetManaRegen) == "function" and NPC.GetManaRegen(me)
				local cap = 550
				if props then
					if prop(props.MODIFIER_PROPERTY_MOVESPEED_ABSOLUTE) > 0 then return false end
					local limit = prop(props.MODIFIER_PROPERTY_MOVESPEED_LIMIT)
					local maximum = prop(props.MODIFIER_PROPERTY_MOVESPEED_ABSOLUTE_MAX)
					if limit > 0 then cap = math.min(cap, limit) end
					if maximum > 0 then cap = math.min(cap, maximum) end
					if speed >= cap then return false end
				end
				local estimate = (boost and switch_gain or rush_gain)(speed, base, dist, regen, cap)
				local step = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick() or 0
				local gap = step > 0 and math.ceil(0.036 / step) * step or 0.067
				if not estimate or estimate - speed * gap < (boost and 40 or 75) then return false end
				if H.is_pos_in_danger_zone(me, mx, my, now, 24) then return false end
				local origin = Vector(mx, my, mz or 0)
				if GridNav and type(GridNav.IsTraversableFromTo) == "function" and not GridNav.IsTraversableFromTo(origin, cpos, false) then return false end
				local team = Entity.GetTeamNum(me)
				local enemies = Heroes.InRadius(origin, 900, team, Enum.TeamType.TEAM_ENEMY, true, true)
				for i = 1, enemies and #enemies or 0 do
					local e = enemies[i]
					if H.is_valid_enemy_hero(e, team, false) and NPC.IsRunning(e)
						and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
						and not (Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME and NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME))
						and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_ROOTED)
						and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_STUNNED)
						and not NPC.HasState(e, Enum.ModifierState.MODIFIER_STATE_HEXED)
						and (NPC.FindRotationAngle(e, origin) or 3) <= 0.65 then
						local ex, ey = H.unit_xy(e)
						if ex and (mx - ex) * dx + (my - ey) * dy > dist * H.dist2d_xy(mx, my, ex, ey) * 0.5 then return true end
					end
				end
				return false
			end
			if worth_speed() then
				if boost and H.want_stance(me, "sai", now) == "swapped" then return end
				if rush and H.issue_cast_no_target(me, ab.falcon, now, false, "esc_rush") then return end
			end
		end
		if H.issue_move(me, cpos, now, "esc_move") and (cfg.escape_boost or cfg.escape_rush) then
			tc.escape_move_serial, tc.escape_move_at = state.orders.serial, now
		end
	end
end

function H.panel_style()
	local v = cfg.hud_style
	if type(v) ~= "number" or v < 0 or v > 3 then
		return 1
	end
	return math.floor(v)
end

function H.panel_alpha(col, mul)
	if not col then
		return Color(255, 255, 255, math.floor(H.clamp(255 * (mul or 1), 0, 255)))
	end
	local a = math.floor(H.clamp((col.a or 255) * (mul or 1), 0, 255))
	return Color(col.r or 255, col.g or 255, col.b or 255, a)
end

function H.panel_lerp_col(c1, c2, t, alpha_mul)
	local k = H.clamp(t or 0, 0, 1)
	local am = H.clamp(alpha_mul or 1, 0, 1)
	local r = math.floor(((c1 and c1.r) or 255) + (((c2 and c2.r) or 255) - ((c1 and c1.r) or 255)) * k + 0.5)
	local g = math.floor(((c1 and c1.g) or 255) + (((c2 and c2.g) or 255) - ((c1 and c1.g) or 255)) * k + 0.5)
	local b = math.floor(((c1 and c1.b) or 255) + (((c2 and c2.b) or 255) - ((c1 and c1.b) or 255)) * k + 0.5)
	local a = math.floor((((c1 and c1.a) or 255) + (((c2 and c2.a) or 255) - ((c1 and c1.a) or 255)) * k) * am + 0.5)
	return Color(r, g, b, H.clamp(a, 0, 255))
end

function H.panel_orb_colors(t, alpha)
	local p = (t or 0) * 1.35
	local c1 = R.orb_c1
	local c2 = R.orb_c2
	local c3 = R.orb_c3
	if not c1 then
		c1 = Color(86, 178, 255, 240)
		c2 = Color(196, 108, 255, 240)
		c3 = Color(245, 198, 92, 240)
		R.orb_c1 = c1
		R.orb_c2 = c2
		R.orb_c3 = c3
	end
	local function sample(ph)
		local m = ph % 3
		if m < 1 then return H.panel_lerp_col(c1, c2, m, alpha) end
		if m < 2 then return H.panel_lerp_col(c2, c3, m - 1, alpha) end
		return H.panel_lerp_col(c3, c1, m - 2, alpha)
	end
	return sample(p), sample(p + 0.85), sample(p + 1.70), sample(p + 2.45)
end

function H.panel_theme(force)
	local clk = (os and type(os.clock) == "function") and os.clock() or 0
	if not force and R.theme_cache and clk < R.theme_next_at and clk >= R.theme_last_at then
		return R.theme_cache
	end
	local st = nil
	if Menu and type(Menu.Style) == "function" then
		st = Menu.Style()
	end
	if type(st) ~= "table" then
		st = {}
	end
	local primary_col = st.primary
	if not primary_col and Menu and type(Menu.Style) == "function" then
		primary_col = Menu.Style("primary")
	end
	if not R.blur_ref and Menu and type(Menu.Find) == "function" then
		R.blur_ref = Menu.Find("SettingsHidden", "", "", "", "Visual", "Menu Blur Factor")
	end
	local blur_val = 0
	if R.blur_ref and type(R.blur_ref.Get) == "function" then
		local raw_b = R.blur_ref:Get()
		if type(raw_b) == "number" then
			blur_val = H.clamp(raw_b, 0, 1.5)
		end
	end
	R.panel_blur_strength = blur_val
	local t = {
		main_background = st.main_background or Color(15, 16, 20, 240),
		left_tabs_background = st.left_tabs_background or Color(19, 22, 29, 244),
		group_background = st.group_background or Color(22, 24, 30, 235),
		button_background = st.button_background or Color(32, 35, 44, 235),
		button_active_background = st.button_active_background or Color(46, 54, 70, 235),
		input_text_bg = st.input_text_bg or Color(18, 21, 28, 230),
		outline = st.outline or Color(255, 255, 255, 28),
		primary = primary_col or Color(120, 190, 255, 255),
		primary_widgets_text = st.primary_widgets_text or Color(236, 240, 246, 255),
		active_widgets_text = st.active_widgets_text or Color(255, 255, 255, 255),
		section_group_text = st.section_group_text or Color(148, 156, 170, 225),
		indication_active = st.indication_active or Color(94, 224, 140, 240),
		indication_inactive = st.indication_inactive or Color(232, 92, 86, 235),
	}
	R.theme_cache = t
	R.theme_last_at = clk
	R.theme_next_at = clk + 0.15
	return t
end

function H.panel_fill(x, y, w, h, color, radius)
	local ix = math.floor(x + 0.5)
	local iy = math.floor(y + 0.5)
	local iw = math.max(1, math.floor(w + 0.5))
	local ih = math.max(1, math.floor(h + 0.5))
	Render.FilledRect(Vec2(ix, iy), Vec2(ix + iw, iy + ih), color, radius or 0, Enum.DrawFlags.RoundCornersAll)
end

function H.panel_frame(x, y, w, h, theme, color, radius, alpha, frameless, no_blur)
	local ix = math.floor(x + 0.5)
	local iy = math.floor(y + 0.5)
	local iw = math.max(2, math.floor(w + 0.5))
	local ih = math.max(2, math.floor(h + 0.5))
	local rad = radius or 0
	local al = H.clamp(alpha or 1, 0, 1)
	local st = H.panel_style()
	local a = Vec2(ix, iy)
	local b = Vec2(ix + iw, iy + ih)
	local o1, o2, o3, o4 = nil, nil, nil, nil
	if st == 3 then
		o1, o2, o3, o4 = H.panel_orb_colors(R.panel_time, al * 0.88)
	end
	if st >= 1 and al >= 0.08 and iw >= 6 and ih >= 6 and type(Render.Shadow) == "function" then
		if st == 1 then
			Render.Shadow(a, b, Color(0, 0, 0, math.floor(105 * al + 0.5)), 12, rad, Enum.DrawFlags.ShadowCutOutShapeBackground, Vec2(0, 2))
		elseif st == 2 then
			Render.Shadow(a, b, H.panel_alpha(theme.primary, 0.40 * al), 16, rad, Enum.DrawFlags.ShadowCutOutShapeBackground, Vec2(0, 0))
		elseif st == 3 then
			Render.Shadow(a, b, H.panel_alpha(o1, 0.43), 18, rad, Enum.DrawFlags.ShadowCutOutShapeBackground, Vec2(0, 0))
		end
	end
	if st >= 1 and (not no_blur) and al >= 0.08 and iw >= 6 and ih >= 6 and (R.panel_blur_strength or 0) > 0.02 and ((color and color.a) or 255) < 255 and type(Render.Blur) == "function" then
		Render.Blur(a, b, R.panel_blur_strength, al, rad, Enum.DrawFlags.RoundCornersAll)
	end
	Render.FilledRect(a, b, H.panel_alpha(color, al), rad, Enum.DrawFlags.RoundCornersAll)
	if st >= 1 and iw > (rad * 2 + 8) and al >= 0.15 and type(Render.Gradient) == "function" then
		local sheen = math.floor(18 * al + 0.5)
		Render.Gradient(Vec2(ix + rad, iy + 1), Vec2(ix + iw - rad, iy + 2), Color(255, 255, 255, 0), Color(255, 255, 255, sheen), Color(255, 255, 255, 0), Color(255, 255, 255, sheen))
	end
	if st == 2 and type(Render.OutlineGradient) == "function" then
		local pulse = 0.48 + 0.34 * math.sin((R.panel_time or 0) * 2.4)
		local c_pri = H.panel_alpha(theme.primary, pulse * al)
		local c_out = H.panel_alpha(theme.outline, al)
		Render.OutlineGradient(a, b, c_pri, c_out, c_out, c_pri, rad, Enum.DrawFlags.RoundCornersAll, 1.2)
	elseif st == 3 and type(Render.OutlineGradient) == "function" then
		Render.OutlineGradient(a, b, o1, o2, o4, o3, rad, Enum.DrawFlags.RoundCornersAll, 1.35)
	elseif not frameless then
		Render.Rect(a, b, H.panel_alpha(theme.outline, al), rad, Enum.DrawFlags.RoundCornersAll, 1)
	end
end

function H.ctrl_held()
	if not Input or type(Input.IsKeyDown) ~= "function" then return false end
	local bc = Enum and Enum.ButtonCode
	if not bc then return false end
	local lc = (bc.KEY_LCONTROL ~= nil) and Input.IsKeyDown(bc.KEY_LCONTROL, true) == true
	local rc = (bc.KEY_RCONTROL ~= nil) and Input.IsKeyDown(bc.KEY_RCONTROL, true) == true
	return lc or rc
end

function H.can_toggle_badge()
	return (not cfg.inv_badge_ctrl) or H.ctrl_held()
end

function H.can_drag_panel()
	return cfg.hud_drag_mode == 2 or (cfg.hud_drag_mode == 1 and H.ctrl_held())
end

function H.move_cd_panel(mx, my, w, h, scr)
	local hud = state.hud
	local drag = hud.kb_drag
	if not drag then return end
	hud.kb_x = H.clamp(mx - drag.ox, 6, math.max(6, scr.x - w - 6))
	hud.kb_y = H.clamp(my - drag.oy, 6, math.max(6, scr.y - h - 6))
	drag.ox, drag.oy = mx - hud.kb_x, my - hud.kb_y
end

function H.hud_input_open()
	if not cfg.enable or not cfg.draw_enable or not state.is_hero_active or R.hud_suspended then return false end
	if Menu and type(Menu.Opened) == "function" and Menu.Opened() then return false end
	if Input.IsInputCaptured() then return false end
	if type(Input.IsPopupOpen) == "function" and Input.IsPopupOpen() then return false end
	local bc = Enum and Enum.ButtonCode
	if bc then
		if bc.KEY_LALT and Input.IsKeyDown(bc.KEY_LALT, true) then return false end
		if bc.KEY_RALT and Input.IsKeyDown(bc.KEY_RALT, true) then return false end
	end
	return true
end

function H.hud_inside(rect, x, y)
	if not rect then return false end
	return x >= rect.x and x < rect.x + rect.w and y >= rect.y and y < rect.y + rect.h
end

function H.fit_text(font, sz, text, max_w)
	local s = tostring(text or "")
	if max_w <= 8 or s == "" then return "" end
	if H.text_size(font, sz, s).x <= max_w then return s end
	local lo, hi, best = 1, #s, ".."
	while lo <= hi do
		local mid = math.floor((lo + hi) * 0.5)
		local cut = mid
		while cut > 0 and cut < #s and s:byte(cut + 1) >= 128 and s:byte(cut + 1) < 192 do
			cut = cut - 1
		end
		local cand = s:sub(1, cut) .. ".."
		if H.text_size(font, sz, cand).x <= max_w then
			best = cand
			lo = mid + 1
		else
			hi = mid - 1
		end
	end
	return best
end

function H.draw_hud_tag(scr, theme, pos, title, col)
	if not pos or not title or title == "" then return end
	local ts = H.text_size(R.font_b, 10, title)
	local w = math.ceil(ts.x + 12)
	local h = math.ceil(ts.y + 6)
	local x = math.floor(H.clamp(pos.x - w * 0.5, 4, math.max(4, scr.x - w - 4)) + 0.5)
	local y = math.floor(H.clamp(pos.y - h * 0.5, 4, math.max(4, scr.y - h - 4)) + 0.5)
	H.panel_fill(x, y, w, h, H.panel_alpha(theme.main_background, 0.90), 4)
	Render.Rect(Vec2(x, y), Vec2(x + w, y + h), H.panel_alpha(col or theme.primary, 0.72), 4, Enum.DrawFlags.RoundCornersAll, 1)
	Render.Text(R.font_b, 10, title, Vec2(x + 6, y + 3), col or theme.active_widgets_text)
end

function H.draw_tactical_hud(me, scr, theme, now)
	local hud = state.hud
	local stance = state.stance
	local filter = cfg.alt_cd_filter
	if not cfg.draw_hud_panel or not filter or filter == 0 or stance ~= state.stance_observed or (stance ~= "katana" and stance ~= "sai") then
		hud.kb_rect_active = false
		if hud.kb_drag then H.cancel_ui_gesture() end
		hud.kb_drag = nil
		R.alt_at = nil
		return
	end
	local is_kat = stance == "katana"
	local alt_mode = cfg.alt_cd_mode or 0
	if not R.alt_cd_rows then
		R.alt_cd_rows = { {}, {}, {}, {} }
		R.alt_keys_kat = { "falcon", "toss", "parry", "veil" }
		R.alt_keys_sai = { "echo", "claw", "katana", "raptor" }
	end
	local alt_list = R.alt_cd_rows
	if not R.alt_at or R.alt_at > now or now - R.alt_at >= 0.05 or R.alt_me ~= me or R.alt_stance ~= stance or R.alt_mode ~= alt_mode then
		R.alt_at, R.alt_me, R.alt_stance, R.alt_mode = now, me, stance, alt_mode
		local mod = (filter & 16) ~= 0 and NPC.GetModifier(me, "modifier_kez_switch_weapons_aghs")
		R.alt_expires = mod and Modifier.GetDieTime(mod) or nil
		local keys = is_kat and R.alt_keys_kat or R.alt_keys_sai
		local n = 0
		for i = 1, 4 do
			local a = (filter & (1 << (i - 1))) ~= 0 and state.ab[keys[i]]
			if a and Entity.IsAbility(a) and (Ability.GetLevel(a) or 0) > 0 then
				local cd = Ability.GetCooldown(a) or 0
				if alt_mode == 1 or cd > 0.05 then
					n = n + 1
					local row = alt_list[n]
					row.name, row.cd = Ability.GetName(a), cd
				end
			end
		end
		R.alt_count = n
	end
	local alt_n = R.alt_count
	local aghs_rem = R.alt_expires and R.alt_expires - now or 0
	local show_aghs = aghs_rem > 0.01
	if alt_n == 0 and not show_aghs then
		hud.kb_rect_active = false
		if hud.kb_drag then H.cancel_ui_gesture() end
		return
	end

	local alt_col = is_kat and Color(204, 118, 255, 255) or Color(78, 178, 255, 255)
	local sz = 26
	local gap = 5
	local pad = 6
	local aghs_h = show_aghs and 14 or 0
	local icons_h = (alt_n > 0) and sz or 0
	local w = alt_n > 0 and (alt_n * sz + (alt_n - 1) * gap + pad * 2) or 128
	local h = pad * 2 + icons_h + ((alt_n > 0 and show_aghs) and 5 or 0) + aghs_h

	if hud.kb_x == nil or hud.kb_y == nil then
		hud.kb_x = tonumber(H.upd_kv_get("hud_kb_x", "")) or math.floor(scr.x * 0.015)
		hud.kb_y = tonumber(H.upd_kv_get("hud_kb_y", "")) or math.floor(scr.y * 0.56)
	end
	if hud.kb_drag then
		if H.hud_input_open() and H.can_drag_panel() and Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1, true) then
			local mx, my = Input.GetCursorPos()
			H.move_cd_panel(mx, my, w, h, scr)
		end
	end
	local px = math.floor(H.clamp(hud.kb_x, 6, math.max(6, scr.x - w - 6)) + 0.5)
	local py = math.floor(H.clamp(hud.kb_y, 6, math.max(6, scr.y - h - 6)) + 0.5)
	local kr = hud.kb_rect
	if not kr then
		kr = { x = px, y = py, w = w, h = h }
		hud.kb_rect = kr
	else
		kr.x, kr.y, kr.w, kr.h = px, py, w, h
	end
	hud.kb_rect_active = true

	H.panel_frame(px, py, w, h, theme, theme.main_background, 6, 0.90, false, false)

	local cy = py + pad
	if alt_n > 0 then
		local row_w = alt_n * sz + (alt_n - 1) * gap
		local ax = px + math.floor((w - row_w) * 0.5)
		for i = 1, alt_n do
			local ent = alt_list[i]
			local img = H.img(K.ICONS[ent.name])
			local bx = ax + (i - 1) * (sz + gap)
			if img then
				local gs = ent.cd > 0.05 and 0.65 or 0
				Render.Image(img, Vec2(bx, cy), Vec2(sz, sz), Color(255, 255, 255, ent.cd > 0.05 and 165 or 255), 4, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), gs)
			end
			if ent.cd > 0.05 then
				H.panel_fill(bx, cy, sz, sz, Color(0, 0, 0, 120), 4)
				local ctxt = ent.cd >= 10 and string.format("%d", math.ceil(ent.cd)) or string.format("%.1f", ent.cd)
				local cts = H.text_size(R.font_b, 10, ctxt)
				Render.Text(R.font_b, 10, ctxt, Vec2(bx + math.floor((sz - cts.x) * 0.5), cy + math.floor((sz - cts.y) * 0.5)), Color(255, 240, 210, 255))
			end
			Render.Rect(Vec2(bx, cy), Vec2(bx + sz, cy + sz), ent.cd > 0.05 and theme.outline or H.panel_alpha(alt_col, 0.78), 4, Enum.DrawFlags.RoundCornersAll, 1)
		end
		cy = cy + sz + 5
	end

	if show_aghs then
		local bar_w = w - pad * 2
		local frac = H.clamp(aghs_rem / 3.0, 0, 1)
		H.panel_fill(px + pad, cy, bar_w, aghs_h, H.panel_alpha(theme.input_text_bg, 0.85), 3)
		H.panel_fill(px + pad, cy, math.max(2, math.floor(bar_w * frac)), aghs_h, H.panel_alpha(theme.primary, 0.62), 3)
		local at = string.format(L("kez_hud_aghs"), aghs_rem)
		local ats = H.text_size(R.font_b, 9, at)
		if ats.x > bar_w - 4 then
			at = string.format("%.1f", aghs_rem)
			ats = H.text_size(R.font_b, 9, at)
		end
		Render.Text(R.font_b, 9, at, Vec2(px + pad + math.floor((bar_w - ats.x) * 0.5), cy + 1), theme.active_widgets_text)
	end
end

function H.draw_world_visuals(me, scr, theme, now)
	local ind_style = cfg.target_ind_style or 0
	local target = ind_style ~= 2 and state.active_mode == "COMBO" and state.target
	local tree = cfg.draw_tree_preview and state.active_mode == "ESCAPE" and state.hud.tree_prev
	if not target and not tree then return end
	local mx, my, mz = H.unit_xy(me)
	if not mx or not my then return end

	if target and H.is_valid_enemy_hero(target, Entity.GetTeamNum(me), false) then
		local t = state.target
		local tx, ty, tz = H.unit_xy(t)
		if tx and ty then
			if ind_style == 0 then
				local hbo = type(NPC.GetHealthBarOffset) == "function" and NPC.GetHealthBarOffset(t, true)
				if type(hbo) ~= "number" or hbo <= 0 then hbo = 190 end
				local sp, ok = Render.WorldToScreen(Vector(tx, ty, (tz or 0) + hbo + 28))
				if ok and sp and sp.x >= 14 and sp.x <= scr.x - 14 and sp.y >= 20 and sp.y <= scr.y - 4 then
					local x = math.floor(sp.x + 0.5)
					local y = math.floor(sp.y + 0.5) - 12
					if not R.marker_edge then
						R.marker_edge = Color(16, 20, 29, 250)
						R.marker_gold = Color(255, 190, 43, 255)
						R.marker_glint = Color(255, 255, 241, 210)
					end
					local left, tip, right = Vec2(x - 9, y - 7), Vec2(x, y), Vec2(x + 9, y - 7)
					Render.Line(left, tip, R.marker_edge, 7)
					Render.Line(right, tip, R.marker_edge, 7)
					Render.Line(left, tip, R.marker_gold, 4)
					Render.Line(right, tip, R.marker_gold, 4)
					local shine = Vec2(x, y - 1)
					Render.Line(Vec2(x - 8, y - 7), shine, R.marker_glint, 1)
					Render.Line(Vec2(x + 8, y - 7), shine, R.marker_glint, 1)
				end
			else
				local sp, ok = Render.WorldToScreen(Vector(tx, ty, tz or 0))
				if ok and sp then
					local pr = 22 + 2.5 * math.sin((R.panel_time or 0) * 4.2)
					if type(Render.ShadowCircle) == "function" then
						Render.ShadowCircle(sp, pr, H.panel_alpha(theme.primary, 0.45), 10, 24, Enum.DrawFlags.ShadowCutOutShapeBackground, Vec2(0, 0))
					end
					if type(Render.Circle) == "function" then
						Render.Circle(sp, pr, H.panel_alpha(theme.primary, 0.90), 2.2, 0, 1.0, false, 32)
					end
				end
			end
		end
	end

	if tree then
		local tp = tree
		local p0, ok0 = Render.WorldToScreen(Vector(mx, my, mz or 0))
		local p1, ok1 = Render.WorldToScreen(tp)
		if ok0 and ok1 and p0 and p1 then
			Render.Line(p0, p1, Color(94, 224, 140, 200), 1.8)
			if type(Render.ShadowCircle) == "function" then
				Render.ShadowCircle(p1, 20, Color(94, 224, 140, 110), 10, 20, Enum.DrawFlags.ShadowCutOutShapeBackground, Vec2(0, 0))
			end
			if type(Render.Circle) == "function" then
				Render.Circle(p1, 20, Color(94, 224, 140, 230), 2.0, 0, 1.0, false, 24)
			end
		end
	end
end

function H.builder_action_icon(aid)
	if aid == "attack" then
		return K.HERO_ICON
	end
	if K.ICONS[aid] then
		return K.ICONS[aid]
	end
	if aid:sub(1, 5) == "item_" then
		return "panorama/images/items/" .. aid:sub(6) .. "_png.vtex_c"
	end
	return K.HERO_ICON
end

function H.builder_pending(active, slots)
	if not state.was_in_combo then return false end
	if (state.locked_slot or 0) ~= active then return true end
	local old = state.locked_plan
	local new = slots[active]
	if not old or not new then return false end
	if old.strict ~= new.strict or old.auto_swap ~= new.auto_swap or old.smart_items ~= new.smart_items or #old.actions ~= #new.actions then return true end
	for i = 1, #old.actions do
		if old.actions[i] ~= new.actions[i] then return true end
	end
	return false
end

function H.shop_open()
	return Engine and type(Engine.IsShopOpen) == "function" and Engine.IsShopOpen() == true
end

function H.quick_layout(scr)
	local q = R.quick
	if not q then
		q = {
			hits = {}, rx = 0.986, ry = 0.29, open = false,
			amber = Color(255, 195, 110, 255), ice = Color(115, 209, 250, 255),
			c_white = Color(255, 255, 255, 255), c_dim = Color(255, 255, 255, 110),
			uv0 = Vec2(0, 0), uv1 = Vec2(1, 1),
		}
		for i = 1, 15 do q.hits[i] = {} end
		R.quick = q
	end
	if q.storage ~= db and (type(db) == "table" or type(db) == "userdata") then
		q.storage, q.sw = db, nil
		if not state.builder_slots and type(H.load_builder_slots) == "function" then
			H.load_builder_slots()
		end
		if q.moved then
			H.quick_save(q, true)
		else
			q.rx = H.clamp(tonumber(H.upd_kv_get("quick_x")) or 0.986, 0, 1)
			q.ry = H.clamp(tonumber(H.upd_kv_get("quick_y")) or 0.29, 0, 1)
		end
		if q.toggled then
			H.quick_save(q, false)
		else
			q.open = H.upd_kv_get("quick_open") == "1"
		end
	elseif db == nil then
		q.storage = nil
	end
	if q.sw ~= scr.x or q.sh ~= scr.y or q.expanded ~= q.open or q.scale ~= cfg.builder_scale then
		q.sw, q.sh, q.expanded, q.scale = scr.x, scr.y, q.open, cfg.builder_scale
		local sc = math.min(H.clamp((q.scale or 100) / 100, 0.85, 1.4), (scr.x - 12) / 246, (scr.y - 12) / 196)
		q.sc = sc
		q.w, q.h = math.floor((q.open and 246 or 162) * sc), math.floor((q.open and 196 or 30) * sc)
		q.dx, q.dy = math.max(1, scr.x - q.w - 12), math.max(1, scr.y - q.h - 12)
		q.base_x = 6 + math.floor(q.rx * q.dx + 0.5)
		q.base_y = 6 + math.min(q.dy, math.floor(q.ry * (scr.y - 12) + 0.5))
		q.x, q.y = q.base_x, q.base_y
		for id = 1, q.open and 15 or 1 do
			local h = q.hits[id]
			local x, y, w, height = 0, 0, 162, 30
			if id == 1 then
				if q.open then w = 246 end
			elseif id <= 6 then
				x, y, w, height = id == 2 and 10 or 76 + 41 * (id - 3), 34, id == 2 and 61 or 37, 25
			elseif id <= 14 then
				x, y, w, height = 68 + 43 * ((id - 7) % 4), id <= 10 and 84 or 118, 39, 29
			else
				x, y, w, height = 10, 157, 226, 29
			end
			h.x, h.y, h.w, h.h = math.floor(x * sc), math.floor(y * sc), math.floor(w * sc), math.floor(height * sc)
		end
	end
	if not (R.gesture and R.gesture.owner == "quick" and R.gesture.drag) then
		local draw_y = q.base_y
		local cr = state.upd and state.upd.card_open and state.upd.card_rect
		if cr and q.base_x < cr.x + cr.w + 8 and q.base_x + q.w + 8 > cr.x
			and draw_y < cr.y + cr.h + 8 and draw_y + q.h + 8 > cr.y then
			draw_y = math.min(q.dy + 6, cr.y + cr.h + 10)
		end
		q.x, q.y = q.base_x, draw_y
	end
	return q
end

function H.quick_save(q, moved)
	if type(db) ~= "table" and type(db) ~= "userdata" then
		q.storage = nil
		if moved then q.moved = true else q.toggled = true end
		return
	end
	if moved then
		q.moved = nil
		H.upd_kv_set("quick_x", tostring(q.rx))
		H.upd_kv_set("quick_y", tostring(q.ry))
	else
		q.toggled = nil
		H.upd_kv_set("quick_open", q.open and "1" or "0")
	end
end

function H.quick_hit(mx, my)
	local q = R.quick
	if not cfg.quick_panel or not q or not q.visible or H.shop_open() or not H.hud_inside(q, mx, my) then return nil end
	if Menu and type(Menu.Opened) == "function" and Menu.Opened() then return nil end
	if Input.IsInputCaptured() or (type(Input.IsPopupOpen) == "function" and Input.IsPopupOpen()) then return nil end
	mx, my = mx - q.x, my - q.y
	for i = 1, q.open and 15 or 1 do
		if H.hud_inside(q.hits[i], mx, my) then return i end
	end
	return 0
end

function H.quick_blocked(mx, my)
	return (state.builder_open and H.hud_inside(state.builder_rect, mx, my)) or H.badge_at(mx, my)
		or (state.upd.card_open and H.hud_inside(state.upd.card_rect, mx, my))
end

function H.quick_press(g, id)
	local q = R.quick
	g.id, g.x, g.y, g.storage = id, q.x, q.y, db
	g.active, g.open, g.editor = ui.combo_slot_active:Get(), q.open, state.builder_open
	if id >= 7 and id <= 14 then
		g.name = K.SPELL_ORDER[id - 6]
		g.on = ui.combo_abilities:Get(g.name)
	end
end

function H.quick_poll(g, mx, my)
	local q, scr = R.quick, Render.ScreenSize()
	if not cfg.quick_panel or not q.visible or q.open ~= g.open or q.sw ~= scr.x or q.sh ~= scr.y
		or cfg.builder_scale ~= q.scale or state.builder_open ~= g.editor or g.active ~= ui.combo_slot_active:Get()
		or g.storage ~= db or H.shop_open() or (not g.drag and H.quick_blocked(mx, my)) then
		H.cancel_ui_gesture()
		return
	end
	if g.drag or H.dist2d_xy(mx, my, g.sx, g.sy) > 5 then
		if g.id ~= 1 then H.cancel_ui_gesture() return end
		g.drag = true
		q.x = math.floor(H.clamp(g.x + mx - g.sx, 6, q.dx + 6))
		q.y = math.floor(H.clamp(g.y + my - g.sy, 6, q.dy + 6))
	elseif g.id ~= H.quick_hit(mx, my) then
		H.cancel_ui_gesture()
	end
end

function H.quick_release(g)
	local q = R.quick
	if g.drag then
		q.rx, q.ry = (q.x - 6) / q.dx, (q.y - 6) / math.max(1, q.sh - 12)
		q.base_x, q.base_y = q.x, q.y
		H.quick_save(q, true)
	elseif g.id == 1 then
		q.open, q.visible = not q.open, false
		H.quick_save(q, false)
	elseif g.id >= 2 and g.id <= 6 then
		if g.active ~= g.id - 2 then ui.combo_slot_active:Set(g.id - 2) end
	elseif g.name then
		if ui.combo_abilities:Get(g.name) == g.on then ui.combo_abilities:Set(g.name, not g.on) end
	elseif g.id == 15 then
		if state.builder_open and state.builder_slot == g.active then
			state.builder_open = false
		elseif H.cfg_load_store() then
			H.ensure_builder_slots()
			state.builder_open, state.builder_slot = true, g.active
			if g.active > 0 then state.builder_last_custom_slot = g.active end
		else
			q.wait = os.clock() + 2
			return
		end
		state.builder_drag, state.builder_press, state.builder_rect = nil, nil, nil
		H.builder_sync_menu()
	end
end

function H.quick_mode(i)
	return i == 0 and L("kez_bld_auto_tab") or string.format(L("kez_quick_slot"), i)
end

function H.quick_warning(active)
	if active < 1 then return false end
	local slot = state.builder_slots and state.builder_slots[active]
	local actions = slot and slot.actions
	if not actions then return false end
	if #actions == 0 then return "empty" end
	if state.quick_has_aghs ~= false then return false end
	local kat,sai = false,false
	for i = 1,#actions do
		if actions[i]=="kez_raptor_dance" then kat=true end
		if actions[i]=="kez_ravens_veil" then sai=true end
		if kat and sai then return "aghs" end
	end
	return false
end

function H.quick_text(q, txt, size, x, y, w, h, color, center)
	local fs = math.max(8, math.floor(size * q.sc + 0.5))
	local ts = H.text_size(R.font_b, fs, txt)
	if ts.x > w and fs > 8 then
		fs = math.max(8, math.floor(fs * w / ts.x))
		ts = H.text_size(R.font_b, fs, txt)
	end
	if ts.x > w then
		txt = H.fit_text(R.font_b, fs, txt, w)
		ts = H.text_size(R.font_b, fs, txt)
	end
	local tx = x + (center and (w - ts.x) * 0.5 or 0)
	Render.Text(R.font_b, fs, txt, Vec2(math.floor(q.x + tx + 0.5), math.floor(q.y + y + (h - ts.y) * 0.5 + 0.5)), color)
end

function H.draw_quick_panel(scr, theme)
	if not cfg.quick_panel then return end
	local q = H.quick_layout(scr)
	q.visible = true
	local active = cfg.combo_slot_active or 0
	local current = state.was_in_combo and (state.locked_slot or 0) or active
	local warn = H.quick_warning(active)
	local hint = warn == "empty" and "kez_quick_empty_tip" or "kez_quick_warn"
	local pending = state.was_in_combo and H.builder_pending(active, state.builder_slots or K.BUILDER_PRESETS)
	local mx, my = Input.GetCursorPos()
	local hover = H.quick_hit(mx, my)
	if hover and (R.gesture or not H.hud_input_open() or H.quick_blocked(mx, my) or Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1, true)) then hover = nil end
	local x, y, sc, w = q.x, q.y, q.sc, q.w
	local fg, muted = theme.active_widgets_text, theme.section_group_text
	local accent = warn and q.amber or theme.primary
	local tip, label = nil, active == 0 and L("kez_quick_auto") or H.quick_mode(active)
	if pending then
		label = current ~= active and (H.quick_mode(current) .. " > " .. (active == 0 and L("kez_bld_auto_tab") or tostring(active))) or (label .. " *")
	elseif warn then
		label = string.format(L(warn == "empty" and "kez_quick_empty" or "kez_quick_agh"),active)
	end
	if hover == 1 then
		tip = warn and L(hint) or pending and string.format(L("kez_quick_mode"), H.quick_mode(active)) or L(q.open and "kez_quick_fold" or "kez_quick_drag")
	end
	H.panel_frame(x, y, w, q.h, theme, theme.main_background, math.floor(8 * sc), 0.97, false, not q.open)
	local header = q.hits[1]
	H.panel_fill(x + 9 * sc, y + 9 * sc, 3 * sc, 12 * sc, accent, 2)
	H.quick_text(q, "Kez", 11, 18 * sc, 0, 26 * sc, header.h, accent)
	H.quick_text(q, label, 11, 44 * sc, 0, w - 68 * sc, header.h, warn and q.amber or fg)
	local dx, dy, sign = x + w - 15 * sc, y + 15 * sc, q.open and -1 or 1
	local col = hover == 1 and accent or muted
	local mid = Vec2(dx, dy + sign * 2 * sc)
	Render.Line(Vec2(dx - 4 * sc, dy - sign * 2 * sc), mid, col, 1.5)
	Render.Line(mid, Vec2(dx + 4 * sc, dy - sign * 2 * sc), col, 1.5)
	local p = theme.primary
	local pr, pg, pb, pa = p and p.r or 120, p and p.g or 190, p and p.b or 255, p and p.a or 255
	if q.pr ~= pr or q.pg ~= pg or q.pb ~= pb or q.pa ~= pa then
		q.pr, q.pg, q.pb, q.pa = pr, pg, pb, pa
		q.c_bright = H.panel_alpha(p, 0.26)
		q.c_soft_pri = H.panel_alpha(p, 0.15)
		q.c_amber_b = H.panel_alpha(q.amber, 0.62)
		q.c_ice_b = H.panel_alpha(q.ice, 0.62)
	end
	if q.open then
		local bright = q.c_bright
		for id = 2, 6 do
			local h, idx = q.hits[id], id - 2
			local sel = idx == active
			local c = sel and warn and q.amber or theme.primary
			H.panel_fill(x + h.x, y + h.y, h.w, h.h, (sel or hover == id) and bright or theme.button_background, 5)
			if sel then Render.Rect(Vec2(x + h.x, y + h.y), Vec2(x + h.x + h.w, y + h.y + h.h), c, 5, Enum.DrawFlags.RoundCornersAll, 1) end
			if idx == current then H.panel_fill(x + h.x + 7, y + h.y + h.h - 3, h.w - 14, 2, c, 1) end
			H.quick_text(q, idx == 0 and L("kez_bld_auto_tab") or tostring(idx), 11, h.x, h.y - 1, h.w, h.h, sel and fg or muted, true)
			if hover == id then tip = sel and warn and L(hint) or string.format(L("kez_quick_mode"), H.quick_mode(idx)) end
		end
		H.quick_text(q, L("kez_quick_skills"), 10, 10 * sc, 62 * sc, 220 * sc, 19 * sc, muted)
		for id = 7, 14 do
			local h, nm = q.hits[id], K.SPELL_ORDER[id - 6]
			local card, c = K.SPELL_HELP[nm], id <= 10 and q.amber or q.ice
			if id == 7 or id == 11 then
				H.quick_text(q, L(id == 7 and "kez_quick_katana" or "kez_quick_sai"), 11, 10 * sc, h.y, 54 * sc, h.h, c)
			end
			local on = ui.combo_abilities:Get(nm) == true
			local paused = on and nm == "kez_shodo_sai" and not cfg.auto_parry
			local live = on and not paused
			local bx, by = x + h.x, y + h.y
			H.panel_fill(bx, by, h.w, h.h, hover == id and bright or theme.button_background, 4)
			local img = H.img(K.ICONS[nm])
			if img then
				local side = h.h - 6
				Render.Image(img, Vec2(bx + h.w - side - 3, by + 3), Vec2(side, side), live and q.c_white or q.c_dim, 3, Enum.DrawFlags.RoundCornersAll, q.uv0, q.uv1, live and 0 or 0.9)
			end
			H.quick_text(q, card[1], 10, h.x + 1, h.y, h.w - h.h + 2, h.h, live and c or muted, true)
			if live or hover == id then
				Render.Rect(Vec2(bx, by), Vec2(bx + h.w, by + h.h), hover == id and theme.primary or (id <= 10 and q.c_amber_b or q.c_ice_b), 4, Enum.DrawFlags.RoundCornersAll, 1)
			end
			if not live then
				Render.Line(Vec2(bx + h.w - h.h + 4, by + h.h - 4), Vec2(bx + h.w - 4, by + 4), paused and q.amber or muted, 1.5)
			end
			if hover == id then tip = L(card[3]) .. " · " .. L(paused and "kez_info_paused" or on and "kez_badge_on" or "kez_badge_off") end
		end
		local h = q.hits[15]
		local closing = state.builder_open and state.builder_slot == active
		local waiting = q.wait and os.clock() < q.wait
		local caption = waiting and L("kez_quick_wait") or closing and L("kez_quick_close") or string.format(L("kez_quick_edit"), H.quick_mode(active))
		H.panel_fill(x + h.x, y + h.y, h.w, h.h, hover == 15 and bright or q.c_soft_pri, 5)
		H.quick_text(q, caption, 11, h.x, h.y, h.w, h.h, waiting and q.amber or fg, true)
		if hover == 15 and not closing then tip = L("kez_quick_tabs") end
	end
	if tip then H.draw_hud_tag(scr, theme, Vec2(x + w * 0.5, y > 32 and y - 15 or y + q.h + 15), tip, warn and q.amber or fg) end
end

function H.draw_combo_builder(scr, theme)
	R.builder_hover = nil
	if not state.builder_open then
		state.builder_rect = nil
		if #state.builder_hits > 0 then state.builder_hits = {} end
		state.builder_queue_rect = nil
		state.builder_pal_rect = nil
		state.builder_press = nil
		return
	end
	local slots = H.ensure_builder_slots()
	local sc_raw = cfg.builder_scale or 100
	if R.builder_last_scale ~= nil and (R.builder_last_scale ~= sc_raw or R.builder_screen_x ~= scr.x or R.builder_screen_y ~= scr.y) then
		if state.builder_press or state.builder_drag then H.cancel_ui_gesture() end
	end
	R.builder_last_scale = sc_raw
	R.builder_screen_x, R.builder_screen_y = scr.x, scr.y
	local sc = sc_raw / 100
	local pad = math.floor(10 * sc)
	local gap = math.floor(5 * sc)
	local isz = math.floor(34 * sc)
	local cols = 9
	local w = math.max(math.floor(380 * sc), pad * 2 + cols * isz + (cols - 1) * gap)
	local h = math.floor(326 * sc)
	if not state.builder_pos then
		local bx = tonumber(H.upd_kv_get("builder_x", ""))
		local by = tonumber(H.upd_kv_get("builder_y", ""))
		local q = R.quick
		if not bx and q and q.visible and q.x - w >= 16 then
			bx = math.min(math.floor((scr.x - w) * 0.5), q.x - w - 8)
		end
		state.builder_pos = {
			x = bx or math.floor((scr.x - w) * 0.5),
			y = by or math.floor((scr.y - h) * 0.42),
		}
	end
	local px = H.clamp(math.floor(state.builder_pos.x), 8, math.max(8, scr.x - w - 8))
	local py = H.clamp(math.floor(state.builder_pos.y), 8, math.max(8, scr.y - h - 8))
	state.builder_pos.x, state.builder_pos.y = px, py
	state.builder_rect = { x = px, y = py, w = w, h = h }
	local hits = {}
	state.builder_hits = hits
	R.builder_hits_dirty = false

	H.panel_frame(px, py, w, h, theme, theme.main_background, 10, 0.96, false, false)

	local hdr_h = math.floor(28 * sc)
	hits[#hits + 1] = { x = px, y = py, w = w - math.floor(30 * sc), h = hdr_h, kind = "drag" }
	local hsz = math.max(11, math.floor(13 * sc))
	Render.Text(R.font_b, hsz, H.fit_text(R.font_b, hsz, L("kez_bld_title"), w - pad * 2 - math.floor(24 * sc)), Vec2(px + pad, py + math.floor(6 * sc)), theme.active_widgets_text)
	local cx = px + w - pad - math.floor(18 * sc)
	local cy = py + math.floor(5 * sc)
	H.panel_fill(cx, cy, math.floor(18 * sc), math.floor(18 * sc), Color(220, 82, 82, 130), 4)
	Render.Text(R.font_b, math.max(9, math.floor(11 * sc)), "X", Vec2(cx + math.floor(5 * sc), cy + math.floor(2 * sc)), Color(255, 255, 255, 255))
	hits[#hits + 1] = { x = cx, y = cy, w = math.floor(18 * sc), h = math.floor(18 * sc), kind = "close" }

	local y = py + hdr_h + math.floor(4 * sc)
	local th = math.floor(22 * sc)
	local tw_auto = math.floor(50 * sc)
	local tw_num = math.floor(28 * sc)
	local tx = px + pad
	local tab_x, tab_y = Input.GetCursorPos()
	local active = cfg.combo_slot_active or 0
	local current = state.was_in_combo and (state.locked_slot or 0) or active
	for i = 0, 4 do
		local tw = (i == 0) and tw_auto or tw_num
		local sel = (state.builder_slot == i)
		H.panel_fill(tx, y, tw, th, sel and H.panel_alpha(theme.primary, 0.34) or theme.button_background, 5)
		Render.Rect(Vec2(tx, y), Vec2(tx + tw, y + th), sel and theme.primary or theme.outline, 5, Enum.DrawFlags.RoundCornersAll, 1)
		local lbl = (i == 0) and L("kez_bld_auto_tab") or tostring(i)
		local ls = H.text_size(R.font_b, math.max(9, math.floor(11 * sc)), lbl)
		Render.Text(R.font_b, math.max(9, math.floor(11 * sc)), lbl, Vec2(tx + math.floor((tw - ls.x) * 0.5), y + math.floor((th - ls.y) * 0.5)), theme.active_widgets_text)
		if current == i then H.panel_fill(tx + 4, y + th - 2, tw - 8, 2, theme.primary, 1) end
		hits[#hits + 1] = { x = tx, y = y, w = tw, h = th, kind = "tab", val = i }
		if H.hud_inside(hits[#hits], tab_x, tab_y) and not R.gesture then R.builder_hover = hits[#hits] end
		tx = tx + tw + math.floor(4 * sc)
	end
	local mode = string.format(L(H.builder_pending(active, slots) and "kez_bld_next" or "kez_bld_mode"), active == 0 and L("kez_bld_auto_tab") or tostring(active))
	local mode_size = math.max(9, math.floor(10 * sc))
	local wait = state.active_mode == "COMBO" and state.custom_wait
	local plan = state.active_mode == "COMBO" and (state.custom_plan or state.locked_plan)
	local action = plan and plan.actions and plan.actions[wait and wait.step or state.custom_step_idx]
	local icon = action and H.img(H.builder_action_icon(action))
	local mode_end = px + w - pad
	if icon then
		mode_end = mode_end - th
		Render.Image(icon, Vec2(mode_end, y), Vec2(th, th), Color(255, 255, 255, 255), 3, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
		mode_end = mode_end - 4
	end
	Render.Text(R.font_b, mode_size, H.fit_text(R.font_b, mode_size, mode, mode_end - tx - 4), Vec2(tx + 4, y + math.floor((th - mode_size) * 0.5) - 1), theme.section_group_text)
	y = y + th + math.floor(8 * sc)
	local reason = wait and string.format(L("kez_bld_wait"), wait.slot, wait.step, L(wait.key or "kez_bld_block_wait"))
	if reason and H.text_size(R.font_n, 10, reason).x > w - pad * 2 then
		reason = string.format("%d/%d  %s", wait.slot, wait.step, L(wait.key or "kez_bld_block_wait"))
	end
	local hint_color = reason and Color(255, 195, 110, 255) or theme.section_group_text

	if state.builder_slot == 0 then
		state.builder_queue_rect = nil
		state.builder_pal_rect = nil
		local hint_size = math.max(9, math.floor(11 * sc))
		local spend_hint = not reason and current == 0 and state.active_mode == "COMBO" and H.current_spend_hint()
		local hint = reason or spend_hint or L("kez_bld_auto_hint")
		Render.Text(R.font_n, hint_size, H.fit_text(R.font_n, hint_size, hint, w - pad * 2), Vec2(px + pad, y), spend_hint and theme.primary_widgets_text or hint_color)
		y = y + math.floor(18 * sc)
		local ag, ch, dsz = math.floor(8 * sc), math.floor(78 * sc), math.floor(36 * sc)
		local cw = math.floor((w - pad * 2 - 3 * ag) / 4)
		local small, normal = math.max(8, math.floor(9 * sc)), math.max(9, math.floor(11 * sc))
		local mx, my = Input.GetCursorPos()
		local can_hover = H.hud_inside(state.builder_rect, mx, my) and not state.builder_drag and H.hud_input_open()
			and not H.badge_at(mx, my) and not (state.upd.card_open and H.hud_inside(state.upd.card_rect, mx, my))
		local focus
		local hot = H.panel_alpha(theme.primary, 0.22)
		local enabled, muted = H.panel_alpha(theme.primary, 0.105), H.panel_alpha(theme.input_text_bg, 0.64)
		local off = Color(236, 137, 134, 255)
		local edge = H.panel_alpha(theme.primary, 0.58)
		for i = 1, #K.SPELL_ORDER do
			local nm = K.SPELL_ORDER[i]
			local card = K.SPELL_HELP[nm]
			local bx = px + pad + ((i - 1) % 4) * (cw + ag)
			local by = y + math.floor((i - 1) / 4) * (ch + ag)
			local on = ui.combo_abilities:Get(nm) == true
			local paused = on and nm == "kez_shodo_sai" and not cfg.auto_parry
			local live = on and not paused
			local rect = { x = bx, y = by, w = cw, h = ch, kind = "toggle_auto", val = nm, on = on }
			hits[#hits + 1] = rect
			local hover = can_hover and H.hud_inside(rect, mx, my)
			if hover then focus = nm end
			H.panel_fill(bx, by, cw, ch, hover and hot or live and enabled or muted, 6)
			Render.Rect(Vec2(bx, by), Vec2(bx + cw, by + ch), hover and theme.primary or live and edge or theme.outline, 6, Enum.DrawFlags.RoundCornersAll, hover and 1.5 or 1)
			local bt = L(paused and "kez_info_paused" or on and "kez_badge_on" or "kez_badge_off")
			local status = live and theme.primary or paused and theme.section_group_text or off
			local bts = H.text_size(R.font_b, small, bt)
			local ty = by + math.floor(4 * sc)
			Render.Text(R.font_b, small, card[1], Vec2(bx + ag, ty), theme.active_widgets_text)
			Render.Text(R.font_b, small, bt, Vec2(bx + cw - ag - bts.x, ty), status)
			local img = H.img(K.ICONS[nm])
			if img then
				local pos = Vec2(bx + math.floor((cw - dsz) * 0.5), by + math.floor(19 * sc))
				Render.Image(img, pos, Vec2(dsz, dsz), Color(255, 255, 255, live and 255 or 125), 5, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), live and 0 or 0.8)
			end
			local label = H.fit_text(R.font_b, normal, L(card[3]), cw - 6)
			local sz = H.text_size(R.font_b, normal, label)
			local c = live and theme.active_widgets_text or theme.section_group_text
			Render.Text(R.font_b, normal, label, Vec2(bx + math.floor((cw - sz.x) * 0.5), by + math.floor(58 * sc)), c)
		end
		local title, use, note = L("kez_info_title"), L("kez_info_line1"), L("kez_info_line2")
		if focus then
			local card = K.SPELL_HELP[focus]
			local weapon = L(K.SPELL_STANCE[focus] == "katana" and "kez_fs_katana" or "kez_fs_sai")
			title, use, note = weapon .. "   " .. card[1] .. "    " .. card[2], L(card[4]), L(card[5])
			if focus == "kez_shodo_sai" and not cfg.auto_parry then note = L("kez_info_off_e") end
		end
		local top = y + (ch + ag) * 2
		local space = py + h - pad - top
		local strip = w - pad * 2
		H.panel_fill(px + pad, top, strip, space, H.panel_alpha(theme.input_text_bg, 0.72), 5)
		local left, usable = px + 2 * pad, strip - 2 * pad
		local dy = math.max(12, math.floor(space / 3))
		local y0 = top + math.floor((dy - normal) * 0.5)
		local body = math.max(9, math.floor(10 * sc))
		Render.Text(R.font_b, normal, H.fit_text(R.font_b, normal, title, usable), Vec2(left, y0), focus and theme.primary or theme.active_widgets_text)
		Render.Text(R.font_n, body, H.fit_text(R.font_n, body, use, usable), Vec2(left, y0 + dy), theme.active_widgets_text)
		Render.Text(R.font_n, body, H.fit_text(R.font_n, body, note, usable), Vec2(left, y0 + 2 * dy), theme.section_group_text)
		return
	end

	local sl = slots[state.builder_slot]
	if not sl then return end
	local hint = R.pair_hint
	if not reason and hint and hint.slot == sl and not state.was_in_combo
		and hint.strict == sl.strict and hint.swap == sl.auto_swap
		and sl.actions[hint.pos] == hint.first and sl.actions[hint.pos + 1] == hint.second then
		reason = hint.token .. "  •  " .. string.format(L(hint.key), hint.x, hint.y, hint.z)
		if hint.warn then hint_color = Color(255, 195, 110, 255) end
	end
	local mh = math.floor(22 * sc)
	local bfsz = math.max(9, math.floor(10 * sc))
	local bgap = math.max(3, math.floor(5 * sc))
	local inner_w = w - pad * 2 - bgap * 3
	local b1w = math.floor(inner_w * 0.22)
	local b2w = math.floor(inner_w * 0.32)
	local b3w = math.floor(inner_w * 0.25)
	local clw = inner_w - b1w - b2w - b3w
	local bx = px + pad
	local by_txt = y + math.floor((mh - bfsz) * 0.5) - 1
	H.panel_fill(bx, y, b1w, mh, sl.auto_swap and H.panel_alpha(theme.primary, 0.30) or theme.button_background, 4)
	Render.Text(R.font_b, bfsz, H.fit_text(R.font_b, bfsz, L("kez_bld_swap"), b1w - 8), Vec2(bx + 4, by_txt), theme.active_widgets_text)
	hits[#hits + 1] = { x = bx, y = y, w = b1w, h = mh, kind = "opt", val = "auto_swap" }
	bx = bx + b1w + bgap
	H.panel_fill(bx, y, b2w, mh, sl.smart_items and H.panel_alpha(theme.primary, 0.30) or theme.button_background, 4)
	Render.Text(R.font_b, bfsz, H.fit_text(R.font_b, bfsz, L("kez_bld_items"), b2w - 8), Vec2(bx + 4, by_txt), theme.active_widgets_text)
	hits[#hits + 1] = { x = bx, y = y, w = b2w, h = mh, kind = "opt", val = "smart_items" }
	bx = bx + b2w + bgap
	H.panel_fill(bx, y, b3w, mh, sl.strict and Color(235, 168, 72, 95) or theme.button_background, 4)
	Render.Text(R.font_b, bfsz, H.fit_text(R.font_b, bfsz, sl.strict and L("kez_bld_strict") or L("kez_bld_skip"), b3w - 8), Vec2(bx + 4, by_txt), theme.active_widgets_text)
	hits[#hits + 1] = { x = bx, y = y, w = b3w, h = mh, kind = "opt", val = "strict" }
	local clx = px + w - pad - clw
	H.panel_fill(clx, y, clw, mh, Color(220, 82, 82, 80), 4)
	Render.Text(R.font_b, bfsz, H.fit_text(R.font_b, bfsz, L("kez_bld_clear"), clw - 8), Vec2(clx + 4, by_txt), theme.active_widgets_text)
	hits[#hits + 1] = { x = clx, y = y, w = clw, h = mh, kind = "clear" }

	y = y + mh + math.floor(8 * sc)
	Render.Text(R.font_n, 10, H.fit_text(R.font_n, 10, reason or L("kez_bld_queue"), w - pad * 2), Vec2(px + pad, y), hint_color)
	y = y + math.floor(15 * sc)
	local qh = math.floor(42 * sc)
	H.panel_fill(px + pad, y, w - pad * 2, qh, H.panel_alpha(theme.input_text_bg, 0.72), 6)
	state.builder_queue_rect = { x = px + pad, y = y, w = w - pad * 2, h = qh }
	local acts = sl.actions or {}
	if #acts == 0 then
		Render.Text(R.font_n, 10, H.fit_text(R.font_n, 10, L("kez_bld_empty"), w - pad * 2 - 16), Vec2(px + pad + 8, y + math.floor(13 * sc)), theme.section_group_text)
	else
		local qsz = math.min(isz - 4, qh - 11, math.floor((w - pad * 2 - (#acts - 1) * 4 - 8) / math.max(1, #acts)))
		local qx0 = px + pad + 4
		local qy0 = y + math.floor((qh - qsz - 10) * 0.5)
		for i = 1, #acts do
			local ax = qx0 + (i - 1) * (qsz + 4)
			local aid = acts[i]
			local img = H.img(H.builder_action_icon(aid))
			if img then
				Render.Image(img, Vec2(ax, qy0), Vec2(qsz, qsz), Color(255, 255, 255, (state.builder_drag and state.builder_drag.idx == i) and 110 or 255), 4, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
			end
			if aid == "attack" then
				H.panel_fill(ax, qy0, qsz, qsz, Color(0, 0, 0, 90), 4)
				local aa = H.text_size(R.font_b, 9, "AA")
				Render.Text(R.font_b, 9, "AA", Vec2(ax + math.floor((qsz - aa.x) * 0.5), qy0 + math.floor((qsz - aa.y) * 0.5)), Color(255, 220, 120, 255))
			end
			local number = tostring(i)
			local nts = H.text_size(R.font_b, 8, number)
			Render.Text(R.font_b, 8, number, Vec2(ax + math.floor((qsz - nts.x) * 0.5), qy0 + qsz), theme.active_widgets_text)
			hits[#hits + 1] = { x = ax, y = qy0, w = qsz, h = qsz + 10, kind = "qitem", val = i }
		end
	end

	y = y + qh + math.floor(10 * sc)
	Render.Text(R.font_n, 10, H.fit_text(R.font_n, 10, L("kez_bld_palette"), w - pad * 2), Vec2(px + pad, y), theme.section_group_text)
	y = y + math.floor(15 * sc)
	local pal_h = (py + h - pad) - y
	state.builder_pal_rect = { x = px + pad, y = y, w = w - pad * 2, h = pal_h }
	if state.builder_drag and state.builder_drag.kind == "reorder" then
		H.panel_fill(px + pad, y, w - pad * 2, pal_h, Color(220, 65, 65, 48), 6)
		Render.Rect(Vec2(px + pad, y), Vec2(px + w - pad, y + pal_h), Color(235, 80, 80, 210), 6, Enum.DrawFlags.RoundCornersAll, 1.5)
		local trs = H.text_size(R.font_b, 12, L("kez_bld_trash"))
		Render.Text(R.font_b, 12, L("kez_bld_trash"), Vec2(px + math.floor((w - trs.x) * 0.5), y + math.floor((pal_h - trs.y) * 0.5)), Color(255, 190, 190, 255))
		return
	end
	local pal = K.BUILDER_ACTIONS
	local mx, my = Input.GetCursorPos()
	for i = 1, #pal do
		local aid = pal[i]
		local c = (i - 1) % cols
		local r = math.floor((i - 1) / cols)
		local ix = px + pad + c * (isz + gap)
		local iy = y + r * (isz + gap)
		local img = H.img(H.builder_action_icon(aid))
		if img then
			Render.Image(img, Vec2(ix, iy), Vec2(isz, isz), Color(255, 255, 255, 255), 5, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
		end
		if aid == "attack" then
			H.panel_fill(ix, iy, isz, isz, Color(0, 0, 0, 100), 5)
			Render.Text(R.font_b, 10, "AA", Vec2(ix + 7, iy + 10), Color(255, 220, 120, 255))
		else
			local st = K.SPELL_STANCE[aid]
			if st then
				local stag = (st == "katana") and "K" or "S"
				local scol = (st == "katana") and Color(78, 178, 255, 255) or Color(204, 118, 255, 255)
				H.panel_fill(ix + 1, iy + 1, 11, 11, Color(10, 12, 16, 210), 2)
				Render.Text(R.font_b, 8, stag, Vec2(ix + 3, iy + 1), scol)
			end
		end
		hits[#hits + 1] = { x = ix, y = iy, w = isz, h = isz, kind = "add", val = aid }
		if H.hud_inside(hits[#hits], mx, my) then R.builder_hover = hits[#hits] end
	end
end

function H.builder_edits_slot(kind)
	return kind == "qitem" or kind == "qitem_rmb" or kind == "reorder" or kind == "opt" or kind == "clear" or kind == "add"
end

function H.builder_on_key(data)
	if not state.builder_open or not data then return true end
	if not state.builder_rect or not H.hud_input_open() then return true end
	if data.key == Enum.ButtonCode.KEY_ESCAPE and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		state.builder_open = false
		state.builder_drag = nil
		state.builder_press = nil
		H.builder_sync_menu()
		return false
	end
	if data.key ~= Enum.ButtonCode.KEY_MOUSE1 and data.key ~= Enum.ButtonCode.KEY_MOUSE2 then
		return true
	end
	local mx, my = Input.GetCursorPos()
	local br = state.builder_rect
	local inside = H.hud_inside(br, mx, my)
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		if not inside then return true end
		local hits = state.builder_hits or {}
		for i = #hits, 1, -1 do
			local h = hits[i]
			if H.hud_inside(h, mx, my) then
				if H.builder_edits_slot(h.kind) and (not H.cfg_load_store() or R.builder_hits_dirty) then return false end
				if data.key == Enum.ButtonCode.KEY_MOUSE2 and h.kind == "qitem" then
					state.builder_press = {
						key = data.key, kind = "qitem_rmb", val = h.val, slot = state.builder_slot,
						sx = mx, sy = my, x = h.x, y = h.y, w = h.w, h = h.h,
					}
					return false
				elseif data.key == Enum.ButtonCode.KEY_MOUSE1 then
					if h.kind == "drag" then
						state.builder_press = nil
						state.builder_drag = { kind = "move", ox = mx - br.x, oy = my - br.y, x = br.x, y = br.y }
					elseif h.kind == "qitem" then
						state.builder_press = nil
						state.builder_drag = { kind = "reorder", idx = h.val }
					else
						state.builder_press = {
							key = data.key, kind = h.kind, val = h.val, slot = state.builder_slot, on = h.on,
							sx = mx, sy = my, x = h.x, y = h.y, w = h.w, h = h.h,
						}
					end
					return false
				end
			end
		end
		return false
	elseif data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
		local dr = state.builder_drag
		if dr and dr.kind == "move" then H.builder_move(mx, my) end
		state.builder_drag = nil
		if dr and dr.kind == "move" and state.builder_pos then
			state.builder_press = nil
			H.upd_kv_set("builder_x", tostring(math.floor(state.builder_pos.x)))
			H.upd_kv_set("builder_y", tostring(math.floor(state.builder_pos.y)))
			return false
		end
		if dr and dr.kind == "reorder" then
			state.builder_press = nil
			local sl = state.builder_slots and state.builder_slots[state.builder_slot]
			if sl and sl.actions and sl.actions[dr.idx] ~= nil then
				local pr = state.builder_pal_rect
				if pr and H.hud_inside(pr, mx, my) then
					table.remove(sl.actions, dr.idx)
					H.save_builder_slots()
					H.cfg_check_undo()
				else
					local hits = state.builder_hits or {}
					for i = 1, #hits do
						local h = hits[i]
						if h.kind == "qitem" and H.hud_inside(h, mx, my) and h.val ~= dr.idx and sl.actions[h.val] ~= nil then
							local item = table.remove(sl.actions, dr.idx)
							table.insert(sl.actions, h.val, item)
							H.save_builder_slots()
							H.cfg_check_undo()
							break
						end
					end
				end
			end
			return false
		end
		if dr then
			state.builder_press = nil
			return false
		end
		local p = state.builder_press
		state.builder_press = nil
		if not p or p.key ~= data.key then return true end
		if p.cancel or p.slot ~= state.builder_slot or not inside or not H.hud_inside(p, mx, my) or H.dist2d_xy(mx, my, p.sx, p.sy) > 6 then
			return false
		end
		if p.kind == "qitem_rmb" then
			local sl = state.builder_slots and state.builder_slots[state.builder_slot]
			if sl and sl.actions and sl.actions[p.val] ~= nil then
				table.remove(sl.actions, p.val)
				H.save_builder_slots()
			end
		elseif p.kind == "close" then
			state.builder_open = false
			H.builder_sync_menu()
		elseif p.kind == "tab" then
			if p.val ~= state.builder_slot then state.builder_rect = nil end
			state.builder_slot = p.val
			if p.val >= 1 and p.val <= 4 then
				state.builder_last_custom_slot = p.val
			end
			H.builder_sync_menu()
		elseif p.kind == "toggle_auto" then
			if ui.combo_abilities:Get(p.val) == p.on then ui.combo_abilities:Set(p.val, not p.on) end
		elseif p.kind == "opt" then
			local sl = state.builder_slots and state.builder_slots[state.builder_slot]
			if sl then
				sl[p.val] = not sl[p.val]
				H.save_builder_slots()
			end
		elseif p.kind == "clear" then
			local sl = state.builder_slots and state.builder_slots[state.builder_slot]
			if sl then
				sl.actions = {}
				H.save_builder_slots()
			end
		elseif p.kind == "add" then
			local sl = state.builder_slots and state.builder_slots[state.builder_slot]
			if sl and sl.actions and #sl.actions < 14 then
				sl.actions[#sl.actions + 1] = p.val
				H.save_builder_slots()
			end
		end
		H.cfg_check_undo()
		return false
	end
	return true
end

function H.builder_move(mx, my)
	local dr = state.builder_drag
	local br = state.builder_rect
	if not dr or dr.kind ~= "move" or not br then return end
	local scr = Render.ScreenSize()
	local pos = state.builder_pos
	pos.x = H.clamp(mx - dr.ox, 8, math.max(8, scr.x - br.w - 8))
	pos.y = H.clamp(my - dr.oy, 8, math.max(8, scr.y - br.h - 8))
	dr.ox, dr.oy = mx - pos.x, my - pos.y
end

function H.selected_hud_unit(me)
	if not me or not Entity.IsEntity(me) or NPC.GetUnitName(me) ~= K.HERO_NAME then return nil end
	if not Players or type(Players.GetLocal) ~= "function" or not Player or type(Player.GetSelectedUnits) ~= "function" then return nil end
	local pl = Players.GetLocal()
	if not pl then return nil end
	local sel = Player.GetSelectedUnits(pl)
	if type(sel) ~= "table" or #sel ~= 1 or sel[1] ~= me then return nil end
	if type(Player.GetTeamPlayer) ~= "function" then return nil end
	local tp = Player.GetTeamPlayer(pl)
	if type(tp) ~= "table" or (tp.override_selection_entity ~= nil and tp.override_selection_entity ~= me) then return nil end
	local lower = R.lower_hud_panel
	if not lower or not lower:IsValid() or not lower:IsVisible() then return nil end
	return me
end

function H.inv_panel_bounds(p, scr)
	if not p or not p:IsValid() or not p:IsVisible() then return nil end
	local b = p:GetBounds()
	if not b or not b.w or not b.h or b.w < 18 or b.h < 18 or b.x < 0 or b.y < 0 or b.x + b.w > scr.x or b.y + b.h > scr.y then return nil end
	return b
end

function H.refresh_inv_rects(scr, clk)
	local lower = R.lower_hud_panel
	local same_res = (R.inv_rects_w == scr.x and R.inv_rects_h == scr.y)
	if same_res and clk >= R.inv_rects_at and (clk - R.inv_rects_at) < 0.35 then
		return
	end
	local hom = H.get_global("HudOverlayManager")
	if type(hom) ~= "table" then hom = nil end
	lower = hom and type(hom.lower_hud_panel) == "function" and hom:lower_hud_panel() or nil
	if not (lower and lower:IsValid()) and Panorama and type(Panorama.GetPanelByPath) == "function" then
		lower = Panorama.GetPanelByPath({ "DotaHud", "Hud", "HUDElements", "lower_hud" })
	end
	R.lower_hud_panel = lower
	R.inv_rects_at = clk
	R.inv_rects_w = scr.x
	R.inv_rects_h = scr.y
	R.inv_badge_cache_at = -999
	if not lower or not lower:IsValid() or not lower:IsVisible() then return end
	for i = 1, #R.inv_slots do
		local slot = R.inv_slots[i]
		local id = (slot == "neutral") and "inventory_neutral_slot" or ("inventory_slot_" .. tostring(slot))
		local p = nil
		if slot ~= "neutral" and hom and type(hom.GetInventorySlotPanel) == "function" then
			p = hom:GetInventorySlotPanel(slot)
			if p and type(hom.is_inventory_slot_panel_valid) == "function" and not hom:is_inventory_slot_panel_valid(slot) then
				p = nil
			end
		end
		if not (p and p:IsValid()) then
			p = lower:FindChildTraverse(id)
			if not p and Panorama and type(Panorama.GetPanelByName) == "function" then
				p = Panorama.GetPanelByName(id, false)
			end
		end
		local b = H.inv_panel_bounds(p, scr)
		R.inv_panels[slot] = b and p or nil
	end
end

function H.is_neutral_slot_item(unit, it)
	if not it or not Entity.IsAbility(it) then return false end
	if type(Item.IsItemEnabled) == "function" and Item.IsItemEnabled(it) == false then
		return false
	end
	if type(NPC.GetItemByIndex) == "function" then
		for s = 0, 8 do
			if NPC.GetItemByIndex(unit, s) == it then
				return false
			end
		end
	end
	return true
end

function H.hud_slot_item(unit, slot, known)
	if slot ~= "neutral" then
		return NPC.GetItemByIndex(unit, slot)
	end
	if type(NPC.GetItem) ~= "function" then return nil end
	if known then
		local it = NPC.GetItem(unit, known, true)
		if H.is_neutral_slot_item(unit, it) then
			return it
		end
		return nil
	end
	local defs = K.MS_DEFAULTS.neutral_items
	for i = 1, #defs do
		local nm = defs[i][1]
		local it = NPC.GetItem(unit, nm, true)
		if H.is_neutral_slot_item(unit, it) and Ability.GetName(it) == nm then
			return it
		end
	end
	return nil
end

function H.neutral_badge_item(unit, clk, previous)
	local empty_at = R.neutral_empty_at
	if empty_at and clk >= empty_at and clk - empty_at < 0.30 then return nil end
	local it
	if previous and previous.unit == unit then
		it = H.hud_slot_item(unit, "neutral", previous.item_nm)
	end
	if not it then it = H.hud_slot_item(unit, "neutral") end
	if it then R.neutral_empty_at = nil else R.neutral_empty_at = clk end
	return it
end

function H.hud_slot_status(permission, info)
	local cause = nil
	if not cfg.items_enable then
		cause = "kez_hud_items_off"
	elseif info.neutral and not cfg.neutrals_enable then
		cause = "kez_hud_neutral_off"
	elseif (permission == 1) and not cfg.linken_enable then
		cause = "kez_hud_shield_off"
	end
	local paused = (cause ~= nil)
	local label = (permission == 0) and "kez_badge_off" or ((permission == 1) and "kez_badge_pop" or "kez_badge_on")
	return label, paused, cause
end

local badge_defense = {
	item_blink = true, item_swift_blink = true, item_arcane_blink = true, item_overwhelming_blink = true,
	item_black_king_bar = true, item_satanic = true, item_manta = true, item_flicker = true,
	item_minotaur_horn = true, item_wind_waker = true, item_cyclone = true,
}

function H.hud_badge_role(h)
	if h.permission == 1 or (h.info.linken and not h.info.combo) then return "kez_hud_role_lk" end
	local linked = h.permission == 3 and cfg.linken_enable
	if badge_defense[h.item_nm] then
		return linked and "kez_hud_role_all" or "kez_hud_role_assist"
	end
	return linked and "kez_hud_role_both" or "kez_hud_role_combo"
end

function H.hud_badge_valid(h)
	if not (cfg.enable and state.is_hero_active and cfg.draw_enable and cfg.inv_badges and H.hud_input_open() and H.can_toggle_badge()) then
		return false
	end
	local mx, my = Input.GetCursorPos()
	if not H.hud_inside(h, mx, my) then return false end
	if h.kind == "item" then
		local hit = H.badge_at(mx, my)
		if not hit or hit.slot ~= h.slot or hit.item ~= h.item or hit.unit ~= h.unit or hit.panel ~= h.panel then return false end
	end
	local current = H.selected_hud_unit(Heroes.GetLocal())
	if not current or current ~= h.unit or h.panel ~= R.inv_panels[h.slot] then return false end
	local b = H.inv_panel_bounds(h.panel, Render.ScreenSize())
	if not b or b.x ~= h.bx or b.y ~= h.by or b.w ~= h.bw or b.h ~= h.bh then return false end
	local it = H.hud_slot_item(current, h.slot, h.item_nm)
	if not it or it ~= h.item or not Entity.IsAbility(it) or Ability.GetName(it) ~= h.item_nm then return false end
	if type(Ability.GetOwner) == "function" and Ability.GetOwner(it) ~= current then return false end
	return true
end

function H.draw_inventory_badges(me, scr, theme, clk)
	local hits = R.inv_hits
	for i = #hits, 1, -1 do hits[i] = nil end
	if not cfg.inv_badges then return end
	H.refresh_inv_rects(scr, clk)
	local unit = H.selected_hud_unit(me)
	if not unit then
		R.inv_badge_unit = nil
		return
	end
	local cache = R.inv_badge_cache
	if unit ~= R.inv_badge_unit or clk < R.inv_badge_cache_at or (clk - R.inv_badge_cache_at) >= 0.08 then
		if unit ~= R.inv_badge_unit then R.neutral_empty_at = nil end
		R.inv_badge_unit = unit
		R.inv_badge_cache_at = clk
		for i = 1, #R.inv_slots do
			local slot = R.inv_slots[i]
			local panel = R.inv_panels[slot]
			local b = H.inv_panel_bounds(panel, scr)
			local it
			if b then
				if slot == "neutral" then it = H.neutral_badge_item(unit, clk, cache[slot])
				else it = H.hud_slot_item(unit, slot) end
			end
			local name = (it and Entity.IsAbility(it)) and Ability.GetName(it) or nil
			local info = name and K.HUD_INV_ITEMS[name] or nil
			if info and ((slot == "neutral") == (info.neutral == true))
				and (type(Ability.GetOwner) ~= "function" or Ability.GetOwner(it) == unit)
			then
				local ent = cache[slot] or {}
				ent.item = it
				ent.info = info
				ent.item_nm = name
				ent.unit = unit
				ent.slot = slot
				ent.panel = panel
				ent.permission = H.item_permission_mask(name)
				ent.bx, ent.by, ent.bw, ent.bh = b.x, b.y, b.w, b.h
				cache[slot] = ent
			else
				cache[slot] = nil
			end
		end
	end
	if not next(cache) then return end
	local accent = theme.primary
	local size = math.max(9, math.floor(scr.y / 102))
	local lang = localization.GetLanguage()
	local labels = R.inv_lbl_cache
	if not labels or labels.lang ~= lang or labels.size ~= size then
		labels = { lang = lang, size = size }
		local keys = { "kez_badge_on", "kez_badge_off", "kez_badge_pop", "kez_hud_distiller_heal" }
		for i = 1, #keys do
			local k = keys[i]
			local lbl = L(k)
			labels[k] = { text = lbl, ts = H.text_size(R.font_b, size, lbl) }
		end
		labels.width = math.max(30, math.floor(math.max(labels.kez_badge_on.ts.x, labels.kez_badge_off.ts.x) + 10), math.ceil(labels.kez_badge_pop.ts.x + 8))
		R.inv_lbl_cache = labels
	end
	local mx, my = Input.GetCursorPos()
	local input_open, can_click
	for i = 1, #R.inv_slots do
		local ent = cache[R.inv_slots[i]]
		if ent and ent.panel:IsValid() and ent.panel:IsVisible() then
			if mx >= ent.bx and mx < ent.bx + ent.bw and my >= ent.by and my < ent.by + ent.bh then
				if input_open == nil then
					input_open = H.hud_input_open() and not (state.upd.card_open and H.hud_inside(state.upd.card_rect, mx, my))
						and not Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1, true)
					can_click = input_open and H.can_toggle_badge()
				end
				if input_open then ent.permission = H.item_permission_mask(ent.item_nm) end
			end
			local key, paused, cause = H.hud_slot_status(ent.permission, ent.info)
			local on_flag = (ent.permission ~= 0)
			local ally = ent.item_nm == "item_essence_distiller" and cfg.distiller_ally
			local heal_only = ally and (paused or not on_flag)
			if heal_only then key = "kez_hud_distiller_heal" end
			local text = labels[key].text
			local ts = labels[key].ts
			local w = math.min(ent.bw - 2, heal_only and math.max(labels.width, math.ceil(ts.x + 6)) or labels.width)
			local h = math.min(ent.bh - 2, math.max(16, math.floor(ts.y + 5)))
			local x = math.floor(ent.bx + ent.bw - w - 1)
			local y = math.floor(ent.by + 1)
			ent.x, ent.y, ent.w, ent.h = x, y, w, h
			local hover = H.hud_inside(ent, mx, my)
			local alpha = paused and 0.57 or 1
			H.panel_fill(x, y, w, h, H.panel_alpha(theme.main_background, 0.92), 3)
			if on_flag then
				H.panel_fill(x, y, w, h, H.panel_alpha(accent, 0.16 * alpha), 3)
			end
			local border = (hover and can_click) and accent or (on_flag and H.panel_alpha(accent, 0.58 * alpha) or H.panel_alpha(theme.outline, alpha))
			Render.Rect(Vec2(x, y), Vec2(x + w, y + h), border, 3, Enum.DrawFlags.RoundCornersAll, 1.0)
			local color = heal_only and theme.indication_active or H.panel_alpha(on_flag and accent or theme.primary_widgets_text, alpha)
			local fit, mt = text, ts
			if ts.x > w - 2 then
				fit = H.fit_text(R.font_b, size, text, w - 2)
				mt = H.text_size(R.font_b, size, fit)
			end
			Render.Text(R.font_b, size, fit, Vec2(x + math.floor((w - mt.x) * 0.5), y + math.floor((h - mt.y) * 0.5)), color)
			if ally then
				H.panel_fill(x + 3, y + h - 3, w - 6, 2, theme.indication_active, 1)
			elseif cause then
				H.panel_fill(x + 3, y + h - 2, w - 6, 1, theme.indication_inactive, 0)
			end
			if hover and input_open then
				local tip = cause or H.hud_badge_role(ent)
				if ally then
					tip = on_flag and not paused and "kez_hud_distiller_on" or "kez_hud_distiller_off"
				elseif ent.item_nm == "item_essence_distiller" and on_flag and not paused then
					tip = "kez_hud_distiller_solo"
				end
				H.draw_hud_tag(scr, theme, Vec2(x + w * 0.5, y - 16), L(tip), ally and theme.indication_active or cause and theme.indication_inactive or accent)
			end
			hits[#hits + 1] = ent
		end
	end
end

function H.badge_at(mx, my)
	if not cfg.inv_badges then return nil end
	for i = #R.inv_hits, 1, -1 do
		local h = R.inv_hits[i]
		if H.hud_inside(h, mx, my) then return h end
	end
end

function H.cancel_ui_gesture()
	if R.gesture and R.gesture.owner == "quick" and R.gesture.drag and R.quick then
		R.quick.x, R.quick.y = R.gesture.x, R.gesture.y
	end
	local move = state.builder_drag
	if move and move.kind == "move" and state.builder_pos then
		state.builder_pos.x, state.builder_pos.y = move.x, move.y
		state.builder_rect = nil
	end
	local kb = state.hud.kb_drag
	if kb then
		state.hud.kb_x, state.hud.kb_y = kb.x, kb.y
		state.hud.kb_rect_active = false
	end
	if R.gesture and R.ui_keys and not Input.IsKeyDown(R.gesture.key, true) then
		R.ui_keys[R.gesture.key] = nil
	end
	R.gesture = nil
	R.vis_press = nil
	state.hud.kb_drag = nil
	state.builder_press = nil
	state.builder_drag = nil
	state.upd.mouse_down = false
	state.upd.press = nil
	state.upd.sb_drag = nil
end

function H.held_ui_keys(release_ui)
	local held = R.ui_keys
	if not held or not next(held) then return nil end
	if Input and type(Input.IsKeyDown) == "function" then
		for key, consumed in pairs(held) do
			if (release_ui or not consumed) and not Input.IsKeyDown(key, true) then held[key] = nil end
		end
	end
	return held
end

function H.suspend_ui()
	H.held_ui_keys(false)
	if R.gesture and R.gesture.owner ~= "card" then H.cancel_ui_gesture() end
	if not R.hud_suspended then
		R.hud_suspended = true
		R.alt_at = nil
		H.clear_visual_hits()
	end
end

function H.poll_ui_gesture(clk)
	local g = R.gesture
	if not g then return end
	if g.owner ~= "card" and (GameRules.IsPaused() or Heroes.GetLocal() ~= g.hero or not Entity.IsAlive(g.hero)) then
		H.cancel_ui_gesture()
		return
	end
	local mx, my = Input.GetCursorPos()
	if g.owner == "card" then
		if not state.upd.card_open or Input.IsInputCaptured() or (type(Input.IsPopupOpen) == "function" and Input.IsPopupOpen()) or (not state.upd.sb_drag and H.dist2d_xy(mx, my, g.sx, g.sy) > 6) then
			H.cancel_ui_gesture()
			return
		end
	else
		local active_drag = (g.owner == "quick" and g.drag)
			or (g.owner == "builder" and state.builder_drag ~= nil)
			or (g.owner == "visual" and R.vis_press ~= nil and R.vis_press.kind == "panel")
		if not H.hud_input_open() or (not active_drag and state.upd.card_open and H.hud_inside(state.upd.card_rect, mx, my)) then
			H.cancel_ui_gesture()
			return
		elseif g.owner == "quick" then
			H.quick_poll(g, mx, my)
			if not R.gesture then return end
		elseif g.owner == "builder" then
			local scr = Render.ScreenSize()
			if R.builder_screen_x ~= scr.x or R.builder_screen_y ~= scr.y then
				H.cancel_ui_gesture()
				return
			end
			local edit = state.builder_press or state.builder_drag
			if edit and H.builder_edits_slot(edit.kind) and (not H.cfg_load_store() or R.builder_hits_dirty) then
				H.cancel_ui_gesture()
				return
			end
			if not state.builder_rect or not state.builder_open or state.builder_slot ~= g.slot or state.builder_slots[g.slot] ~= g.ref or R.builder_last_scale ~= cfg.builder_scale then
				H.cancel_ui_gesture()
				return
			end
			local p = state.builder_press
			if p and H.dist2d_xy(mx, my, p.sx, p.sy) > 6 then p.cancel = true end
			if state.builder_drag then H.builder_move(mx, my) end
		else
			local p = R.vis_press
			if not p then
				H.cancel_ui_gesture()
				return
			end
			if p.kind == "item" and not p.cancel then
				if H.dist2d_xy(mx, my, p.sx, p.sy) > 5 or not H.hud_badge_valid(p) then p.cancel = true end
			elseif p.kind == "panel" then
				local scr = Render.ScreenSize()
				if not cfg.draw_hud_panel or not H.can_drag_panel() or p.sw ~= scr.x or p.sh ~= scr.y then
					H.cancel_ui_gesture()
					return
				end
			end
		end
	end
	if not Input.IsKeyDown(g.key, true) then
		if not g.released_at then
			g.released_at = clk
		elseif clk < g.released_at or (clk - g.released_at) > 0.2 then
			H.cancel_ui_gesture()
		end
	end
end

function H.combat_bind_down(w)
	local down = w:IsDown()
	local held = H.held_ui_keys(down and not R.gesture)
	if not down or not held then return down end
	if type(w.Buttons) == "function" then
		local a, b = w:Buttons()
		if held[a] or held[b] then return false end
	end
	return type(w.Get) ~= "function" or not held[w:Get()]
end

function H.route_ui_key(data)
	if not data then return true end
	if state.upd.card_open then
		local ev = data.event
		local k = data.key
		local is_scroll = (ev == Enum.EKeyEvent.EKeyEvent_SCROLL_UP)
			or (ev == Enum.EKeyEvent.EKeyEvent_SCROLL_DOWN)
			or ((k == Enum.ButtonCode.KEY_MWHEELUP or k == Enum.ButtonCode.KEY_MWHEELDOWN) and ev == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
		local is_skey = (ev == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
			and (k == Enum.ButtonCode.KEY_UP or k == Enum.ButtonCode.KEY_DOWN
				or k == Enum.ButtonCode.KEY_PAGEUP or k == Enum.ButtonCode.KEY_PAGEDOWN)
		if is_scroll or is_skey then
			return H.upd_on_key(data)
		end
	end
	local key = data.key
	local mouse = key == Enum.ButtonCode.KEY_MOUSE1 or key == Enum.ButtonCode.KEY_MOUSE2
	if not mouse and key ~= Enum.ButtonCode.KEY_ESCAPE then return true end
	local down = data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN
	local up = data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP
	if not down and not up then return true end
	local held = R.ui_keys
	if not held then
		held = {}
		R.ui_keys = held
	end
	local g = R.gesture
	local consumed = held[key]
	if mouse and down and consumed and not g and Input.IsKeyDown(key, true) then return false end
	if mouse and consumed == false and (up or Input.IsKeyDown(key, true)) then
		if up then held[key] = nil end
		return true
	end
	if down and g and (g.released_at or (g.key ~= key and not Input.IsKeyDown(g.key, true))) then
		held[g.key] = nil
		H.cancel_ui_gesture()
		g = nil
	end
	if down and g and g.key == key then
		H.poll_ui_gesture(os.clock())
		return false
	end
	held[key] = nil
	if up and (not g or g.key ~= key) then return not consumed end
	if down and g then
		H.cancel_ui_gesture()
		held[key] = true
		return false
	end
	local mx, my = Input.GetCursorPos()
	if up then
		H.poll_ui_gesture(os.clock())
		if not R.gesture then return false end
		R.gesture = nil
		if g.owner == "card" then
			H.upd_on_key(data)
		elseif g.owner == "quick" then
			H.quick_release(g)
		elseif g.owner == "builder" then
			if H.badge_at(mx, my) and not (state.builder_drag and state.builder_drag.kind == "move") then
				H.cancel_ui_gesture()
			else
				H.builder_on_key(data)
			end
		else
			return H.on_vis_key(data)
		end
		return false
	end
	if mouse then held[key] = false end
	local owner, quick
	if not H.upd_on_key(data) then
		owner = "card"
	elseif H.hud_input_open() then
		if state.upd.card_open and H.hud_inside(state.upd.card_rect, mx, my) then return true end
		local me = Heroes.GetLocal()
		if not me or not Entity.IsAlive(me) or NPC.GetUnitName(me) ~= K.HERO_NAME or GameRules.IsPaused() then return true end
		local badge = mouse and H.badge_at(mx, my)
		quick = mouse and H.quick_hit(mx, my)
		if badge then
			if key ~= Enum.ButtonCode.KEY_MOUSE1 or not H.hud_badge_valid(badge) then return true end
			if not H.on_vis_key(data, badge) then owner = "visual" end
		elseif not H.builder_on_key(data) then
			owner = "builder"
		elseif quick then
			if key == Enum.ButtonCode.KEY_MOUSE2 then return false end
			if key ~= Enum.ButtonCode.KEY_MOUSE1 then return true end
			owner = "quick"
		elseif not H.on_vis_key(data) then
			owner = "visual"
		end
	end
	if not owner then return true end
	held[key] = true
	if mouse then
		local slot = state.builder_slot
		R.gesture = { key = key, owner = owner, hero = Heroes.GetLocal(), sx = mx, sy = my, slot = slot, ref = state.builder_slots and state.builder_slots[slot] }
		if owner == "quick" then H.quick_press(R.gesture, quick) end
	end
	return false
end

function H.on_unit_inventory_updated(data)
	local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
	if data == nil or data == me then
		state.tick_cache.ab_at = -1
		state.tick_cache.self_at = -1
		R.neutral_empty_at = nil
		R.inv_badge_cache_at = -999
		local p = R.vis_press
		if p and p.kind == "item" and not H.hud_badge_valid(p) then
			p.cancel = true
		end
	end
end

function H.on_vis_key(data, badge)
	if not data or data.key ~= Enum.ButtonCode.KEY_MOUSE1 then return true end
	local mx, my = Input.GetCursorPos()
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		if R.vis_press then return true end
		if badge then
			local h = badge
			R.vis_press = {
				kind = "item",
				slot = h.slot,
				item = h.item,
				item_nm = h.item_nm,
				unit = h.unit,
				panel = h.panel,
				info = h.info,
				orig_perm = H.item_permission_mask(h.item_nm),
				x = h.x, y = h.y, w = h.w, h = h.h,
				bx = h.bx, by = h.by, bw = h.bw, bh = h.bh,
				sx = mx, sy = my,
				cancel = false,
			}
			return false
		end
		local kr = state.hud.kb_rect
		if state.hud.kb_rect_active and kr and cfg.draw_hud_panel and H.can_drag_panel() and H.hud_inside(kr, mx, my) then
			local scr = Render.ScreenSize()
			state.hud.kb_drag = { ox = mx - kr.x, oy = my - kr.y, x = state.hud.kb_x, y = state.hud.kb_y }
			R.vis_press = { kind = "panel", sx = mx, sy = my, sw = scr.x, sh = scr.y }
			return false
		end
		return true
	elseif data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
		local p = R.vis_press
		R.vis_press = nil
		if not p then return true end
		if p.kind == "panel" then
			local kr = state.hud.kb_rect
			if kr then H.move_cd_panel(mx, my, kr.w, kr.h, Render.ScreenSize()) end
			if state.hud.kb_x ~= nil and state.hud.kb_y ~= nil then
				H.upd_kv_set("hud_kb_x", tostring(math.floor(state.hud.kb_x)))
				H.upd_kv_set("hud_kb_y", tostring(math.floor(state.hud.kb_y)))
			end
			state.hud.kb_drag = nil
			return false
		end
		if p.kind == "item" then
			if p.cancel or H.dist2d_xy(mx, my, p.sx or mx, p.sy or my) > 5 or not H.hud_badge_valid(p) then
				return true
			end
			if p.orig_perm ~= nil and H.item_permission_mask(p.item_nm) ~= p.orig_perm then
				return true
			end
			local norm = H.item_norm_name(p.item_nm)
			if p.info.neutral then
				local cur = ui.neutral_items:Get(norm) == true
				ui.neutral_items:Set(norm, not cur)
			elseif p.info.combo then
				local cur = ui.combo_items:Get(norm) == true
				ui.combo_items:Set(norm, not cur)
			elseif p.info.linken then
				local cur = ui.linken_items:Get(norm) == true
				ui.linken_items:Set(norm, not cur)
			end
			R.inv_badge_cache_at = -999
			return false
		end
	end
	return true
end

function H.clear_visual_hits()
	if R.quick then R.quick.visible = false end
	if R.gesture and R.gesture.owner ~= "card" then H.cancel_ui_gesture() end
	if #R.inv_hits > 0 then R.inv_badge_cache_at = -999 end
	for i = #R.inv_hits, 1, -1 do R.inv_hits[i] = nil end
	state.hud.kb_rect_active = false
	state.hud.kb_drag = nil
	state.builder_rect = nil
	if #state.builder_hits > 0 then state.builder_hits = {} end
	state.builder_queue_rect = nil
	state.builder_pal_rect = nil
	state.builder_drag = nil
	state.builder_press = nil
end

function H.draw_visuals()
	H.ensure_render()
	local me = Heroes.GetLocal()
	if R.hud_suspended or not me or not Entity.IsEntity(me) then
		H.clear_visual_hits()
		return
	end
	local scr = Render.ScreenSize()
	local theme = H.panel_theme(false)
	local now = GameRules.GetGameTime()
	local clk = os.clock()
	if R.panel_clk > 0 and clk >= R.panel_clk then
		R.panel_dt = H.clamp(clk - R.panel_clk, 0.001, 0.1)
	end
	R.panel_clk = clk
	R.panel_time = R.panel_time + R.panel_dt

	H.held_ui_keys(not R.gesture)
	if R.gesture then H.poll_ui_gesture(clk) end
	H.draw_world_visuals(me, scr, theme, now)
	H.draw_tactical_hud(me, scr, theme, now)
	local s = H.stack_display(me, now)
	if s and (not s.end_at or now <= s.end_at) then
		local reason = L("kez_stack_" .. (s.why or s.phase))
		if s.phase == "first" and s.ranged_at then reason = string.format(L("kez_stack_ranged"), s.ranged_at) end
		local count = s.result
		if count then reason = string.format(reason, count.clear, count.blocked, count.unknown) end
		if s.credit then reason = string.format(reason, s.credit) end
		local stamp = s.sec and s.phase ~= "done" and string.format(":%04.1f   ", s.sec) or ""
		local point = s.goal
		if point and s.phase ~= "done" then
			local z = World and World.GetGroundZ and World.GetGroundZ(point.x, point.y) or 0
			local sp, ok = Render.WorldToScreen(Vector(point.x, point.y, z))
			if ok and sp and sp.x > 10 and sp.y > 10 and sp.x < scr.x - 10 and sp.y < scr.y - 10 then
				Render.Line(Vec2(sp.x-6, sp.y-4), Vec2(sp.x, sp.y+2), theme.primary, 2)
				Render.Line(Vec2(sp.x+6, sp.y-4), Vec2(sp.x, sp.y+2), theme.primary, 2)
			end
		end
		H.draw_hud_tag(scr, theme, Vec2(scr.x * 0.5, scr.y * 0.78), stamp .. reason, theme.active_widgets_text)
	end
	H.draw_quick_panel(scr, theme)
	H.draw_combo_builder(scr, theme)
	H.draw_inventory_badges(me, scr, theme, clk)
	local h = R.builder_hover
	if h and H.hud_input_open() then
		local mx, my = Input.GetCursorPos()
		if not H.badge_at(mx, my) and not (state.upd.card_open and H.hud_inside(state.upd.card_rect, mx, my)) then
			if h.kind == "tab" and cfg.quick_panel then
				H.draw_hud_tag(scr, theme, Vec2(h.x + h.w * 0.5, h.y - 15), L("kez_quick_tabs"), theme.active_widgets_text)
			end
			Render.Rect(Vec2(h.x, h.y), Vec2(h.x + h.w, h.y + h.h), theme.primary, 5, Enum.DrawFlags.RoundCornersAll, 1.5)
		end
	end
end

local script = {}

function H.ensure_render()
	if not R.font_b then
		R.font_b = Render.LoadFont("Inter", Enum.FontCreate.FONTFLAG_ANTIALIAS, Enum.FontWeight.BOLD)
		R.font_n = Render.LoadFont("Inter", Enum.FontCreate.FONTFLAG_ANTIALIAS, Enum.FontWeight.NORMAL)
	end
end

function H.img(path)
	if not path then return nil end
	local h = R.imgs[path]
	if h == nil then
		h = Render.LoadImage(path)
		R.imgs[path] = h
	end
	return h
end

function H.text_size(font, sz, txt)
	local k = (font == R.font_b and "b:" or "n:") .. tostring(sz) .. ":" .. tostring(txt)
	local v = R.tsz_cache[k]
	if v then return v end
	if R.tsz_count > 512 then
		R.tsz_cache = {}
		R.tsz_count = 0
	end
	v = Render.TextSize(font, sz, txt)
	R.tsz_cache[k] = v
	R.tsz_count = R.tsz_count + 1
	return v
end

function H.primary_color()
	local t = H.panel_theme(false)
	return t.primary
end

function H.refresh_neutral_tips()
	if not ui.neutral_items or type(ui.neutral_items.UpdateToolTips) ~= "function" then return end
	if not Menu or type(Menu.Opened) ~= "function" or not Menu.Opened() then return end
	local lang = localization.GetLanguage()
	if state.tips_lang == lang then return end
	state.tips_lang = lang
	local tips = {}
	for item_id, tip_key in pairs(K.NEUTRAL_TIPS) do
		tips[item_id] = L(tip_key)
	end
	ui.neutral_items:UpdateToolTips(tips)
end

function H.sync_hero_binds(me)
	local is_hero = me ~= nil and NPC.GetUnitName(me) == K.HERO_NAME
	local on = cfg.enable == true
	local show_island = is_hero and on
	local allow_bind = on and (me == nil or is_hero)
	local sig = (show_island and 1 or 0) + (allow_bind and 2 or 0)
	if state.binds_hero_sig == sig then return end
	state.binds_hero_sig = sig
	local binds = { ui.combo_key, ui.escape_key, ui.stack_key }
	for i = 1, #binds do
		local b = binds[i]
		if b then
			b:ShowInBindIsland(show_island)
			b:Disabled(not allow_bind)
		end
	end
end

function H.refresh_priority_targets(me, now)
	if now < (state.roster_next or -math.huge) then return end
	state.roster_next = now + 0.6
	local roster = state.roster or {}
	local team = Entity.GetTeamNum(me)
	local all = Heroes.GetAll()
	local changed = false
	for i = 1, #(all or {}) do
		local hero = all[i]
		if hero and Entity.IsEntity(hero) and Entity.IsHero(hero) and Entity.GetTeamNum(hero) ~= team and not NPC.IsIllusion(hero) then
			local nm = NPC.GetUnitName(hero)
			if nm and nm:match("^npc_dota_hero_[%w_]+$") and not roster[nm] then
				roster[nm], changed = false, true
			end
		end
	end
	if not changed then return end
	local rows = {}
	for nm in pairs(roster) do
		rows[#rows + 1] = { nm, "panorama/images/heroes/icons/" .. nm .. "_png.vtex_c", roster[nm] and ui.force_burst:Get(nm) == true }
		roster[nm] = true
	end
	table.sort(rows, function(a, b) return a[1] < b[1] end)
	state.roster = roster
	ui.force_burst:Update(rows, true, false)
end

function H.reset_match_state()
	state.life_hero, state.life_team = nil, nil
	state.stack, state.stack_attack, state.stack_consumed, state.return_watch = nil, nil, false, nil
	state.stack_minute = nil
	state.stack_probe = nil
	state.stack_credit, state.stack_notice, state.tp_contact = nil, nil, nil
	state.quick_has_aghs = nil
	if state.roster then ui.force_burst:Update({}, true, false) end
	state.roster, state.roster_next = nil, nil
	state.stance, state.stance_last, state.last_swap_at = "unknown", nil, -999
	state.swap_probe, state.reset_probe = nil, nil
	state.locked_slot, state.locked_plan = nil, nil
	state.finish_watch, state.finish_continue, state.nullify_watch = nil, nil, nil
	H.reset_sequence()
	R.pair_hint = nil
	state.is_hero_active = false
	state.was_in_combo = false
	state.was_in_escape = false
	state.active_mode = nil
	state.target = nil
	state.target_lost_at = nil
	state.target_locked_once = false
	state.last_sim_tick = nil
	state.last_sim_now = nil
	state.last_game_time = nil
	state.binds_hero_sig = nil
	state.manual_pause_until = 0
	state.invis_guard_until = 0
	state.invis_guard_repress = false
	state.invis_guard_escape_repress = false
	state.first_move_done = false
	state.expected_stance = nil
	state.cast_lock_until = 0
	state.parry_started_at = -999
	state.parry_procced_at = -999
	state.parry_expected_at = 0
	state.parry_src = nil
	state.parry_kind = nil
	state.parry_external = false
	state.parry_own = false
	state.attack_swing_until = 0
	state.attack_swing_started = false
	state.attack_swing_point_at = 0
	state.attack_ready_at, state.attack_impact_ready_at = 0, 0
	state.pending_atk_until = 0
	state.grenade_flight_until = 0
	state.claw_flight_until = 0
	state.claw_flight_pos = nil
	state.claw_flight_started_at = 0
	state.claw_flight_tree = false
	state.builder_drag = nil
	state.builder_press = nil
	state.hud.tree_prev = nil
	state.fountain_pos = nil
	state.enemy_fountain_pos = nil
	state.fountain_scan_at = -999
	state.tick_cache = { ab_at = -1, ab_me = nil, self_at = -1, self_serial = -1, self_me = nil, self_info = nil, danger_at = -1, danger_zones = nil }
	state.vel = {}
	state.incoming = {}
	state.dodge_projs = {}
	state.dodge_linear = {}
	state.dodge_handled = {}
	state.dodge_last_at = -999
	state.dodge_move_until = 0
	state.dodge_save_grace_until = 0
	state.dodger_yield = nil
	state.cast_phase_at = {}
	state.dodge_casts = {}
	state.dodge_pending = {}
	state.save_active_until = 0
	state.save_last_kind = nil
	state.linken_pop_pending = {}
	state.escape_claw_until = 0
	state.escape_claw_pos = nil
	state.escape_claw_started_at = 0
	state.enemy_ab_cache = {}
	state.hook_watch = {}
	state.hook_particles = {}
	state.orders.sent = {}
	state.orders.sent_name = {}
	state.orders.observed_cast = {}
	state.orders.observed_cc = {}
	state.orders.observed_hard_cc = {}
	state.orders.observed_root = {}
	state.orders.observed_silence = {}
	state.orders.external = nil
	state.orders.passive = nil
	state.orders.next_order_at = 0
	state.orders.last_notarget_at = {}
	state.trace_dup_count = 0
	state.trace_skip_key = ""
	state.trace_skip_at = -999
	state.trace_skip_dup = 0
	state.fight_log = {}
	R.tsz_cache = {}
	R.tsz_count = 0
	R.inv_badge_unit = nil
	R.inv_badge_cache = {}
	R.inv_badge_cache_at = -999
	R.neutral_empty_at = nil
	R.vis_press = nil
	R.gesture = nil
	R.ui_keys = nil
	R.hud_suspended = false
	H.sync_hero_binds(nil)
end

function H.upd_script_path()
	local sdir = H.upd_scripts_dir()
	if debug and type(debug.getinfo) == "function" then
		local info = debug.getinfo(1, "S")
		local src = info and info.source
		if type(src) == "string" and src:sub(1, 1) == "@" then
			local cand = src:sub(2):gsub("\\", "/")
			local base = cand:match("([^/]+)$")
			if cand ~= "" and cand:find("%.lua$") and base and not H.upd_is_browser_dup_name(base) and H.upd_read_file(cand) ~= nil then
				return cand
			end
		end
	end
	local files = H.upd_scan_files(true)
	if #files == 1 and not H.upd_is_browser_dup_name(files[1].name) then
		return files[1].path
	end
	if sdir then
		return sdir .. "/" .. K.UPD_FILE
	end
	return nil
end

function H.upd_refresh_ui()
	if not ui.upd_status then return end
	local u = state.upd
	local st = u.st
	local cur = K.VERSION
	local lat = u.latest or cur
	local mode = ui.upd_mode and ui.upd_mode:Get() or 0
	local text = cur
	if (u.dup_warn or 0) > 0 then
		text = string.format(L("kez_upd_st_dup"), cur, u.dup_warn)
	elseif u.checked_latest then
		text = string.format(L("kez_upd_st_idle"), cur)
	elseif #K.UPD_MIRRORS == 0 then
		text = cur
	elseif mode == 2 then
		text = string.format(L("kez_upd_st_off"), cur)
	end
	if st == "checking" then text = string.format(L("kez_upd_st_checking"), cur)
	elseif st == "downloading" then text = string.format(L("kez_upd_st_downloading"), lat)
	elseif st == "avail" then text = string.format(L("kez_upd_st_avail"), lat)
	elseif st == "ready" then text = string.format(L("kez_upd_st_ready"), lat)
	elseif st == "err" then text = string.format(L("kez_upd_st_err"), cur)
	elseif st == "nowrite" then text = string.format(L("kez_upd_st_nowrite"), lat)
	end
	u.last_lang = localization.GetLanguage()
	u.last_mode = mode
	ui.upd_status:ForceLocalization(text)
	ui.upd_status:Name(text)
	if ui.upd_reload then
		ui.upd_reload:Visible(u.pending_reload == true or u.dup_reload_at ~= nil)
	end
end

function H.upd_mirror_url(mirror, ref, file)
	local url = mirror.base .. ref .. "/" .. file
	if mirror.bust and ref == "main" and os and type(os.time) == "function" then
		url = url .. "?t=" .. tostring(math.floor(os.time()))
	end
	return url
end

function H.upd_fetch(urls, idx, timeout_sec, validate_fn, on_done, is_stale_fn)
	if is_stale_fn and is_stale_fn() then
		return
	end
	if not HTTP or type(HTTP.Request) ~= "function" then
		on_done(false, "no_http")
		return
	end
	local url = urls[idx]
	if not url then
		on_done(false, "no_url")
		return
	end
	local settled = false
	local sent = HTTP.Request("GET", url, { timeout = timeout_sec or 8, headers = { ["User-Agent"] = "Umbrella-" .. K.DB_KEY } }, function(res)
		if settled or (is_stale_fn and is_stale_fn()) then
			return
		end
		settled = true
		local body = res and res.response or nil
		local ok = res and tonumber(res.code) == 200 and type(body) == "string" and #body > 0
		if ok and validate_fn then
			ok = validate_fn(body) == true
		end
		if ok then
			on_done(true, body)
			return
		end
		if idx < #urls then
			H.upd_fetch(urls, idx + 1, timeout_sec, validate_fn, on_done, is_stale_fn)
		else
			local err = res and (res.error_message or tostring(res.code or "err")) or "err"
			on_done(false, err)
		end
	end, K.DB_KEY .. "_upd_" .. tostring(idx))
	if sent == false and not settled then
		settled = true
		if idx < #urls then
			H.upd_fetch(urls, idx + 1, timeout_sec, validate_fn, on_done, is_stale_fn)
		else
			on_done(false, "send_fail")
		end
	end
end

function H.upd_fetch_ver(sources, idx, timeout_sec, cv_t, best_vt, last_err, on_done, is_stale_fn)
	if is_stale_fn and is_stale_fn() then
		return
	end
	if not HTTP or type(HTTP.Request) ~= "function" then
		on_done(false, "no_http")
		return
	end
	local src = sources[idx]
	if not src or type(src.url) ~= "string" then
		if best_vt then
			on_done(true, best_vt)
		else
			on_done(false, last_err or "no_url")
		end
		return
	end
	local url = src.url
	if src.bust and os and type(os.time) == "function" then
		url = url .. "?t=" .. tostring(math.floor(os.time()))
	end
	local next_is_fresh = sources[idx + 1] ~= nil and sources[idx + 1].fresh == true
	local function advance(next_best, next_err)
		if src.fresh and (not next_is_fresh) and next_best and cv_t and H.upd_ver_cmp(next_best, cv_t) > 0 then
			on_done(true, next_best)
			return
		end
		if idx < #sources then
			H.upd_fetch_ver(sources, idx + 1, timeout_sec, cv_t, next_best, next_err, on_done, is_stale_fn)
		elseif next_best then
			on_done(true, next_best)
		else
			on_done(false, next_err or "ver")
		end
	end
	local settled = false
	local sent = HTTP.Request("GET", url, {
		timeout = timeout_sec or 4,
		headers = {
			["User-Agent"] = "Umbrella-" .. K.DB_KEY,
			["Cache-Control"] = "no-cache",
		},
	}, function(res)
		if settled then
			return
		end
		settled = true
		if is_stale_fn and is_stale_fn() then
			return
		end
		local body = res and res.response or nil
		local vt = nil
		if res and tonumber(res.code) == 200 and type(body) == "string" and #body > 0 then
			vt = H.upd_extract_ver(body, src.kind)
		end
		local next_best = best_vt
		local next_err = last_err
		if vt then
			if not next_best or H.upd_ver_cmp(vt, next_best) > 0 then
				next_best = vt
			end
		else
			next_err = res and (res.error_message or tostring(res.code or "ver")) or "ver"
		end
		advance(next_best, next_err)
	end, K.DB_KEY .. "_updv_" .. tostring(idx))
	if sent == false and not settled then
		settled = true
		advance(best_vt, last_err or "send_fail")
	end
end

function H.upd_parse_changelog(body, target_ver)
	if type(body) ~= "string" or #body == 0 then
		return nil
	end
	local ru_list, en_list = {}, {}
	local tgt_v = H.upd_parse_ver(target_ver)
	local in_target = false
	local matched_any = false
	local saw_hdr = false
	local cur_lang = nil
	for raw in body:gmatch("[^\r\n]+") do
		local line = raw:gsub("^%s+", ""):gsub("%s+$", "")
		local hdr = line:match("^%[(.-)%]$")
		if hdr then
			saw_hdr = true
			local hv = H.upd_parse_ver(hdr)
			if tgt_v and hv and H.upd_ver_cmp(hv, tgt_v) == 0 then
				in_target = true
				matched_any = true
				cur_lang = nil
			elseif not tgt_v and not matched_any then
				in_target = true
				matched_any = true
				cur_lang = nil
			elseif in_target then
				break
			end
		elseif in_target or (not saw_hdr and not tgt_v) then
			local low = line:lower()
			if low == "ru:" then
				cur_lang = "ru"
			elseif low == "en:" then
				cur_lang = "en"
			elseif cur_lang and (line:sub(1, 1) == "-" or line:sub(1, 1) == "*") then
				local item = line:sub(2):gsub("^%s+", ""):gsub("%s+$", "")
				if item ~= "" then
					local dst = (cur_lang == "ru") and ru_list or en_list
					if #dst < 6 then
						dst[#dst + 1] = item
					end
				end
			end
		end
	end
	if #ru_list == 0 and #en_list == 0 then
		return nil
	end
	if #ru_list == 0 then
		ru_list = en_list
	end
	if #en_list == 0 then
		en_list = ru_list
	end
	return { ru = ru_list, en = en_list }
end

function H.upd_fetch_changelog(target_ver, on_done, is_stale_fn)
	local urls = {}
	for _, m in ipairs(K.UPD_MIRRORS) do
		urls[#urls + 1] = H.upd_mirror_url(m, target_ver, "changelog.txt")
	end
	for _, m in ipairs(K.UPD_MIRRORS) do
		urls[#urls + 1] = H.upd_mirror_url(m, "main", "changelog.txt")
	end
	H.upd_fetch(urls, 1, 3, function(body)
		return type(body) == "string" and #body > 0 and not body:find("^%s*<") and H.upd_parse_changelog(body, target_ver) ~= nil
	end, function(ok, body)
		if ok then
			on_done(H.upd_parse_changelog(body, target_ver))
		else
			on_done(nil)
		end
	end, is_stale_fn)
end

function H.upd_open_card(mode)
	local u = state.upd
	u._stack_list = nil
	u.card_gen = (u.card_gen or 0) + 1
	u.card_open = true
	u.card_mode = mode or "whatsnew"
	u.card_opened_at = os.clock()
	u.mouse_down = false
	u.press = nil
	u.scroll = 0
	u.max_scroll = 0
	u.sb_rect = nil
	u.sb_drag = nil
end

function H.upd_notes_for_card()
	local u = state.upd
	local lang = localization.GetLanguage()
	local is_ru = (lang == "ru")
	if u.card_mode == "avail" or u.card_mode == "downloading" or u.card_mode == "ready" then
		if u.remote_notes then
			local list = is_ru and u.remote_notes.ru or u.remote_notes.en
			if list and #list > 0 then
				return list
			end
		end
		return { L("kez_upd_card_fallback") }
	end
	local local_list = is_ru and K.CHANGELOG.ru or K.CHANGELOG.en
	if local_list and #local_list > 0 then
		return local_list
	end
	return K.CHANGELOG.en or { L("kez_upd_card_fallback") }
end

function H.upd_sections_for_card()
	local u = state.upd
	if u.card_mode == "avail" or u.card_mode == "downloading" or u.card_mode == "ready" then
		return { { ver = tostring(u.latest or K.VERSION), items = H.upd_notes_for_card() } }
	end
	local is_ru = (localization.GetLanguage() == "ru")
	local hist = K.CHANGELOG_HISTORY
	if type(hist) == "table" and #hist > 0 then
		local out = {}
		for i = 1, #hist do
			local e = hist[i]
			local list = (is_ru and e.ru or e.en) or e.en
			if list and #list > 0 then
				out[#out + 1] = { ver = e.ver, items = list }
			end
		end
		if #out > 0 then
			return out
		end
	end
	return { { ver = K.VERSION, items = H.upd_notes_for_card() } }
end

function H.upd_get_layout(text_w)
	local u = state.upd
	local lang = localization.GetLanguage()
	local c = u.layout_cache
	if c
		and c.mode == u.card_mode
		and c.latest == u.latest
		and c.notes == u.remote_notes
		and c.lang == lang
		and c.text_w == text_w
		and c.font_n == R.font_n
		and c.font_b == R.font_b
	then
		return c
	end
	local sections = H.upd_sections_for_card()
	local multi_ver = (#sections > 1)
	local wrapped_secs = {}
	local y = 0
	for s_i = 1, #sections do
		local sec = sections[s_i]
		local s_items = sec.items or {}
		local sy0 = y
		local v_lbl = tostring(sec.ver or "")
		local vpw = 0
		if multi_ver then
			vpw = Render.TextSize(R.font_b, 11, v_lbl).x + 12
			y = y + 24
		end
		local w_bullets = {}
		for b_i = 1, #s_items do
			local lines = H.upd_wrap_lines(R.font_n, 13, s_items[b_i], text_w)
			local bh = #lines * 17
			local by0 = y
			w_bullets[#w_bullets + 1] = { lines = lines, bh = bh, y0 = by0, y1 = by0 + bh }
			y = y + bh + 6
		end
		if multi_ver and s_i < #sections then
			y = y + 8
		end
		wrapped_secs[#wrapped_secs + 1] = { ver = v_lbl, vpw = vpw, y0 = sy0, y1 = y, bullets = w_bullets }
	end
	c = {
		mode = u.card_mode,
		latest = u.latest,
		notes = u.remote_notes,
		lang = lang,
		text_w = text_w,
		font_n = R.font_n,
		font_b = R.font_b,
		multi_ver = multi_ver,
		content_h = y,
		sections = wrapped_secs,
	}
	u.layout_cache = c
	return c
end

function H.upd_dl_mark(active)
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if not has_db then return end
	local k = "__better_dl_" .. K.DB_KEY
	if active then
		local now_ep = (os and type(os.time) == "function") and os.time() or math.floor(os.clock())
		db[k] = tostring(now_ep)
		local idx_s = db["__better_uc_ids"]
		if type(idx_s) ~= "string" or idx_s == "" then
			db["__better_uc_ids"] = K.DB_KEY
		elseif not (("," .. idx_s .. ","):find("," .. K.DB_KEY .. ",", 1, true)) then
			db["__better_uc_ids"] = idx_s .. "," .. K.DB_KEY
		end
	elseif db[k] ~= nil then
		db[k] = nil
	end
end

function H.upd_any_other_downloading()
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if not has_db then return false end
	local now_ep = (os and type(os.time) == "function") and os.time() or math.floor(os.clock())
	local ids = { "invoker_pro", "tinker_pro", "arc_pro", "pudge_pro", "chen_pro", "meepo_pro", "techies_pro", "rubick_pro", "earth_spirit_pro", "kez_pro" }
	local idx_s = db["__better_uc_ids"]
	if type(idx_s) == "string" and idx_s ~= "" then
		for tok in idx_s:gmatch("[^,]+") do
			if tok ~= "" then
				ids[#ids + 1] = tok
			end
		end
	end
	local seen = {}
	for i = 1, #ids do
		local id = ids[i]
		if id ~= K.DB_KEY and not seen[id] then
			seen[id] = true
			local raw = db["__better_dl_" .. id]
			local ts = tonumber(raw)
			if ts and math.abs(now_ep - ts) <= 15 then
				return true
			elseif ts and math.abs(now_ep - ts) > 30 then
				db["__better_dl_" .. id] = nil
			end
		end
	end
	return false
end

function H.upd_install(target_ver, manual)
	local u = state.upd
	local clk_now = os.clock()
	if u.st == "downloading" and clk_now >= (u.busy_since or 0) and (clk_now - (u.busy_since or 0)) <= 125 then
		return
	end
	if u.pending_reload and u.installed_ver then
		local tv_t = H.upd_parse_ver(target_ver)
		local lv_t = H.upd_parse_ver(u.installed_ver)
		if tv_t and lv_t and H.upd_ver_cmp(tv_t, lv_t) <= 0 then
			u.st = "ready"
			H.upd_refresh_ui()
			return
		end
	end
	u.req_id = (u.req_id or 0) + 1
	local my_id = u.req_id
	u.st = "downloading"
	u.busy_since = clk_now
	u.dl_ver = target_ver
	u._dl_hb_at = u.busy_since
	H.upd_dl_mark(true)
	H.upd_refresh_ui()
	local urls = {}
	for _, m in ipairs(K.UPD_MIRRORS) do
		urls[#urls + 1] = H.upd_mirror_url(m, target_ver, K.UPD_FILE)
	end
	H.upd_fetch(urls, 1, 15, function(body)
		return H.upd_validate_script(body, target_ver)
	end, function(ok, body)
		if u.req_id ~= my_id then
			return
		end
		H.upd_dl_mark(false)
		if not ok then
			u.dl_ver = nil
			u.st = "err"
			u.err = tostring(body or "dl")
			H.upd_refresh_ui()
			return
		end
		if body:sub(1, 3) == "\239\187\191" then
			body = body:sub(4)
		end
		local path = H.upd_script_path()
		local owned = path and H.upd_inspect_file(path, K.UPD_FILE)
		local wrote = owned and owned.known_ver and H.upd_ver_cmp(owned.ver_t, H.upd_parse_ver(target_ver)) == -1
			and H.upd_write_file(path, body) and H.upd_read_file(path) == body
		if not wrote then
			if Log and type(Log.Write) == "function" then
				local fail_why = (not path and "no_path")
					or ((not owned or not owned.known_ver) and "not_owned")
					or (H.upd_ver_cmp(owned.ver_t, H.upd_parse_ver(target_ver)) ~= -1 and "ver_not_older")
					or "write_fail"
				Log.Write("[" .. K.SCRIPT_TITLE .. "] Update write failed (" .. fail_why .. "): " .. tostring(path or "nil"))
			end
			u.dl_ver = nil
			u.st = "nowrite"
			u.err = "write"
			H.upd_refresh_ui()
			return
		end
		local _, kept = H.upd_clean_copies(path, body, H.upd_scan_files(true))
		u.dup_warn = kept > 0 and kept or nil
		H.upd_kv_set("upd_post_ver", target_ver)
		u.installed_ver = target_ver
		u.latest = target_ver
		u.dl_ver = nil
		u.st = "ready"
		u.pending_reload = true
		local in_game_now = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
		local cur_mode = ui.upd_mode and ui.upd_mode:Get() or 0
		local auto_reload = (not manual) and (cur_mode == 1)
		u.force_reload = false
		u.reload_at = auto_reload and (os.clock() + 1.5) or nil
		if u.card_open then
			u.card_mode = "ready"
		end
		H.upd_refresh_ui()
		if Render and type(Render.CenteredNotification) == "function" then
			local toast_key = (auto_reload and not in_game_now) and "kez_upd_toast_ready" or "kez_upd_toast_ready_manual"
			Render.CenteredNotification(string.format(L(toast_key), target_ver), 5.0)
		end
	end, function()
		return u.req_id ~= my_id
	end)
end

function H.upd_check(manual)
	local u = state.upd
	local clk = os.clock()
	if u.st == "downloading" and clk >= (u.busy_since or 0) and (clk - (u.busy_since or 0)) <= 125 then
		return
	end
	if u.st == "checking" and clk >= (u.busy_since or 0) and (clk - (u.busy_since or 0)) <= 30 then
		return
	end
	local has_ver_src = type(K.UPD_VER_SOURCES) == "table" and #K.UPD_VER_SOURCES > 0
	local has_mirrors = type(K.UPD_MIRRORS) == "table" and #K.UPD_MIRRORS > 0
	if not has_ver_src and not has_mirrors then
		if manual and Render and type(Render.CenteredNotification) == "function" then
			Render.CenteredNotification(string.format(L("kez_upd_toast_local"), K.VERSION), 4.0)
		end
		return
	end
	local mode = ui.upd_mode and ui.upd_mode:Get() or 0
	if not manual and mode == 2 then
		return
	end
	local cv_t = H.upd_parse_ver(K.VERSION)
	if not cv_t then
		u.st = "err"
		u.err = "ver"
		H.upd_refresh_ui()
		return
	end
	u.req_id = (u.req_id or 0) + 1
	local my_id = u.req_id
	local is_stale = function()
		return u.req_id ~= my_id
	end
	u.st = "checking"
	u.busy_since = clk
	H.upd_refresh_ui()
	local sources = {}
	if has_ver_src then
		for i = 1, #K.UPD_VER_SOURCES do
			sources[#sources + 1] = K.UPD_VER_SOURCES[i]
		end
	else
		for i = 1, #K.UPD_MIRRORS do
			local m = K.UPD_MIRRORS[i]
			sources[#sources + 1] = { name = m.name, url = m.base .. "main/version.txt", kind = "text", bust = m.bust == true, fresh = m.bust == true }
		end
	end
	H.upd_fetch_ver(sources, 1, 4, cv_t, nil, nil, function(ok, rv_t)
		if u.req_id ~= my_id then
			return
		end
		if not ok or type(rv_t) ~= "table" then
			u.st = "err"
			u.err = tostring(rv_t or "ver")
			H.upd_refresh_ui()
			return
		end
		local rv = string.format("v%d.%d.%d", rv_t[1], rv_t[2], rv_t[3])
		if u.pending_reload and u.installed_ver then
			local lv_t = H.upd_parse_ver(u.installed_ver)
			if lv_t and H.upd_ver_cmp(rv_t, lv_t) <= 0 then
				u.st = "ready"
				H.upd_refresh_ui()
				if manual then
					H.upd_open_card("ready")
				end
				return
			end
		end
		if H.upd_ver_cmp(rv_t, cv_t) <= 0 then
			u.checked_latest = true
			u.st = u.pending_reload and "ready" or "idle"
			H.upd_refresh_ui()
			if manual and not u.pending_reload and Render and type(Render.CenteredNotification) == "function" then
				Render.CenteredNotification(string.format(L("kez_upd_toast_latest"), K.VERSION), 4.0)
			end
			return
		end
		u.latest = rv
		local cur_mode = ui.upd_mode and ui.upd_mode:Get() or 0
		if not manual and cur_mode == 1 then
			H.upd_install(rv, false)
			return
		end
		u.st = "avail"
		H.upd_refresh_ui()
		if manual then
			u.auto_shown = rv
			H.upd_open_card("avail")
		end
		H.upd_fetch_changelog(rv, function(notes)
			if u.req_id ~= my_id then
				return
			end
			u.remote_notes = notes
			u.layout_cache = nil
			local skip_ver = tostring(H.upd_kv_get("upd_skip_ver", "") or "")
			local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
			if not manual then
				if (not in_game) and rv ~= skip_ver and u.auto_shown ~= rv then
					u.auto_shown = rv
					H.upd_open_card("avail")
				elseif u.notified ~= rv then
					u.notified = rv
					if Render and type(Render.CenteredNotification) == "function" then
						Render.CenteredNotification(string.format(L("kez_upd_toast_avail"), rv), 6.0)
					end
				end
			end
		end, is_stale)
	end, is_stale)
end

function H.upd_stack_clear()
	local u = state.upd
	if u then u._stack_list = nil end
	if not u or not u._stack_written then
		return
	end
	u._stack_written = false
	local g_tbl = type(_G) == "table" and _G or nil
	local reg = g_tbl and g_tbl.__better_upd_cards
	if type(reg) == "table" and reg[K.DB_KEY] ~= nil then
		reg[K.DB_KEY] = nil
	end
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if has_db and db["__better_uc_" .. K.DB_KEY] ~= nil then
		db["__better_uc_" .. K.DB_KEY] = nil
	end
	u._stack_db_at = 0
	u._stack_db_h = 0
	u._stack_op_ep = 0
end

function H.upd_stack_collect(clk, force)
	local u = state.upd
	if not force and u._stack_list and clk >= u._stack_read_at and clk - u._stack_read_at < 0.25 then return u._stack_list end
	local out = {}
	local seen = {}
	local now_ep = (os and type(os.time) == "function") and os.time() or math.floor(clk)
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if has_db then
		local ids = { "invoker_pro", "tinker_pro", "arc_pro", "pudge_pro", "earth_spirit_pro", "techies_pro", "rubick_pro", K.DB_KEY }
		local idx_s = db["__better_uc_ids"]
		if type(idx_s) == "string" and idx_s ~= "" then
			for tok in idx_s:gmatch("[^,]+") do
				if tok ~= "" then ids[#ids + 1] = tok end
			end
		end
		for i = 1, #ids do
			local id = ids[i]
			if not seen[id] then
				local raw = db["__better_uc_" .. id]
				if type(raw) == "string" and raw ~= "" then
					local hs, os_s, ts_s = raw:match("^(%d+)|([%d%.]+)|(%d+)$")
					local h_v, op_v, ts_v = tonumber(hs), tonumber(os_s), tonumber(ts_s)
					if h_v and op_v and ts_v and math.abs(now_ep - ts_v) <= 3 then
						seen[id] = true
						out[#out + 1] = { id = id, h = h_v, opened_at = op_v }
					elseif ts_v and math.abs(now_ep - ts_v) > 8 then
						db["__better_uc_" .. id] = nil
					end
				end
			end
		end
	end
	local g_tbl = type(_G) == "table" and _G or nil
	local reg = g_tbl and g_tbl.__better_upd_cards
	if type(reg) == "table" then
		for k, v in pairs(reg) do
			if type(v) == "table" and clk >= (v.ts or 0) and (clk - (v.ts or 0)) <= 0.45 then
				if not seen[v.id] then
					seen[v.id] = true
					out[#out + 1] = { id = v.id, h = v.h or 260, opened_at = v.opened_at or 0 }
				end
			else
				reg[k] = nil
			end
		end
	end
	table.sort(out, function(a, b)
		if a.opened_at ~= b.opened_at then return (a.opened_at or 0) < (b.opened_at or 0) end
		return tostring(a.id) < tostring(b.id)
	end)
	u._stack_list, u._stack_read_at = out, clk
	return out
end

function H.upd_stack_pos(w, h, scr, clk)
	local now_ep = (os and type(os.time) == "function") and os.time() or math.floor(clk)
	local op_ep = state.upd and state.upd._stack_op_ep
	if not op_ep or op_ep <= 0 then
		op_ep = now_ep
		if state.upd then state.upd._stack_op_ep = op_ep end
	end
	local g_tbl = type(_G) == "table" and _G or nil
	if g_tbl then
		if type(g_tbl.__better_upd_cards) ~= "table" then
			g_tbl.__better_upd_cards = {}
		end
		local own = g_tbl.__better_upd_cards[K.DB_KEY]
		if type(own) ~= "table" or own.id ~= K.DB_KEY then
			own = { id = K.DB_KEY }
			g_tbl.__better_upd_cards[K.DB_KEY] = own
		end
		own.w, own.h, own.opened_at, own.ts = w, h, op_ep, clk
		if state.upd then state.upd._stack_written = true end
	end
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if has_db and state.upd then
		local h_i = math.floor(h)
		if clk < (state.upd._stack_db_at or 0) or (clk - (state.upd._stack_db_at or 0)) >= 0.45 or state.upd._stack_db_h ~= h_i then
			if (state.upd._stack_db_at or 0) == 0 then
				local idx_s = db["__better_uc_ids"]
				local cur_i = (type(idx_s) == "string") and idx_s or ""
				if not ("," .. cur_i .. ","):find("," .. K.DB_KEY .. ",", 1, true) then
					db["__better_uc_ids"] = (cur_i == "") and K.DB_KEY or (cur_i .. "," .. K.DB_KEY)
				end
			end
			state.upd._stack_db_at = clk
			state.upd._stack_db_h = h_i
			state.upd._stack_written = true
			db["__better_uc_" .. K.DB_KEY] = string.format("%d|%.2f|%d", h_i, op_ep, now_ep)
		end
	end
	local list = H.upd_stack_collect(clk, state.upd._stack_height ~= h)
	state.upd._stack_height = h
	if #list == 0 then return math.max(12, math.floor(scr.x - w - 20)), 64 end
	local col, y_cur = 0, 64
	for i = 1, #list do
		local it = list[i]
		if it.id == K.DB_KEY then
			if y_cur > 64 and (y_cur + h) > (scr.y - 24) then
				col = col + 1
				y_cur = 64
			end
			break
		end
		local ih = it.h or 260
		if y_cur > 64 and (y_cur + ih) > (scr.y - 24) then
			col = col + 1
			y_cur = 64
		end
		y_cur = y_cur + ih + 12
	end
	return math.max(12, math.floor(scr.x - w - 20 - col * (w + 14))), y_cur
end

function H.upd_is_top_card(clk, cached)
	local list = H.upd_stack_collect(clk, not cached)
	if #list == 0 then return true end
	return list[#list].id == K.DB_KEY
end

function H.upd_dedup_on_load()
	local g_tbl = type(_G) == "table" and _G or nil
	local inst_key = "__" .. K.DB_KEY .. "_inst"
	local scan_key = "__" .. K.DB_KEY .. "_scan"
	local inst = g_tbl and g_tbl[inst_key] or nil
	if type(inst) == "table" then inst.loaded = true end
	if g_tbl then g_tbl[scan_key] = nil end
	local dup_count = H.upd_detect_duplicates()
	state.upd.dup_warn = (dup_count > 0) and dup_count or nil
	if dup_count > 0 then
		local msg = string.format(L("kez_upd_toast_dup_found"), dup_count)
		if Log and type(Log.Write) == "function" then
			Log.Write(msg)
		end
		if Render and type(Render.CenteredNotification) == "function" then
			Render.CenteredNotification(msg, 7.0)
		end
	end
end

function H.upd_tick()
	local u = state.upd
	local clk = os.clock()
	if clk < (u.last_tick or 0) then
		u.next_tick = clk + K.UPD_CHECK_SEC
	elseif (clk - (u.last_tick or 0)) < 0.05 then
		return
	end
	u.last_tick = clk
	local lang = localization.GetLanguage()
	local cur_mode_ui = ui.upd_mode and ui.upd_mode:Get() or 0
	if u.last_lang ~= lang or u.last_mode ~= cur_mode_ui then
		H.upd_refresh_ui()
	end
	local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
	if (not u.post_checked) and not in_game then
		u.post_checked = true
		local pv = tostring(H.upd_kv_get("upd_post_ver", "") or "")
		if pv == K.VERSION then
			H.upd_kv_set("upd_post_ver", nil)
			H.upd_open_card("done")
		end
	end
	if u.dup_reload_at and clk >= u.dup_reload_at and not in_game then
		if H.upd_any_other_downloading() then
			u.dup_reload_at = clk + 1.0
			return
		end
		u.dup_reload_at = nil
		local now_ts = (os and type(os.time) == "function") and os.time() or 0
		if now_ts > 0 then
			H.upd_kv_set("dup_reload_at", now_ts)
		end
		H.upd_dl_mark(false)
		H.upd_stack_clear()
		if Engine and type(Engine.ReloadScriptSystem) == "function" then
			Engine.ReloadScriptSystem()
		end
		return
	end
	if u.st == "downloading" and (clk < (u._dl_hb_at or 0) or (clk - (u._dl_hb_at or 0)) >= 1.5) then
		u._dl_hb_at = clk
		H.upd_dl_mark(true)
	end
	if u.pending_reload and u.reload_at and clk >= u.reload_at then
		if cur_mode_ui ~= 1 then
			u.reload_at = nil
		elseif not in_game then
			if H.upd_any_other_downloading() then
				u.reload_at = clk + 1.0
				return
			end
			u.reload_at = nil
			H.upd_dl_mark(false)
			H.upd_stack_clear()
			if Engine and type(Engine.ReloadScriptSystem) == "function" then
				Engine.ReloadScriptSystem()
			end
			return
		end
	end
	if cur_mode_ui == 2 or #K.UPD_MIRRORS == 0 then
		return
	end
	if u.first then
		if clk < (u.start_clock or 0) or (clk - (u.start_clock or 0)) >= 2.0 then
			u.first = false
			u.next_tick = clk + K.UPD_CHECK_SEC
			H.upd_check(false)
		end
	elseif clk >= u.next_tick or u.next_tick > (clk + K.UPD_CHECK_SEC) then
		u.next_tick = clk + K.UPD_CHECK_SEC
		H.upd_check(false)
	end
end

function H.upd_wrap_lines(font, fsz, text, max_w)
	local lines = {}
	local cur = ""
	for word in tostring(text or ""):gmatch("%S+") do
		local cand = (cur == "") and word or (cur .. " " .. word)
		if cur ~= "" and Render.TextSize(font, fsz, cand).x > max_w then
			lines[#lines + 1] = cur
			cur = word
		else
			cur = cand
		end
	end
	if cur ~= "" then lines[#lines + 1] = cur end
	if #lines == 0 then lines[1] = "" end
	return lines
end

function H.upd_hide_card()
	local u = state.upd
	if R.gesture and R.gesture.owner == "card" then H.cancel_ui_gesture() end
	u.card_gen = (u.card_gen or 0) + 1
	u.card_open, u.mouse_down, u.can_hover = false, false, false
	u.card_rect, u.press, u.sb_rect, u.sb_drag, u.btns = nil, nil, nil, nil, {}
	H.upd_stack_clear()
end

function H.upd_draw_btn(id, bx, by, bw, bh, label, accent_fill, e, ac, theme)
	local u = state.upd
	local hov = u.can_hover and Input.IsCursorInRect(bx, by, bw, bh)
	u.btns[#u.btns + 1] = { id = id, x = bx, y = by, w = bw, h = bh }
	theme = theme or H.panel_theme(false)
	local fg = theme.active_widgets_text
	local muted = theme.section_group_text
	local base_bg = theme.button_background
	local bdr_base = theme.outline
	local bg, bdr, txt
	if accent_fill == "primary" then
		local boost = hov and 18 or 0
		bg = Color(math.min(255, ac.r + boost), math.min(255, ac.g + boost), math.min(255, ac.b + boost), math.floor((hov and 245 or 220) * e))
		bdr = Color(math.min(255, ac.r + 25), math.min(255, ac.g + 25), math.min(255, ac.b + 25), math.floor(235 * e))
		txt = Color(255, 255, 255, math.floor(255 * e))
	elseif accent_fill == "soft" then
		bg = H.panel_alpha(base_bg, (hov and 0.98 or 0.80) * e)
		bdr = H.panel_alpha(hov and ac or bdr_base, (hov and 0.72 or 0.50) * e)
		txt = H.panel_alpha(fg, (hov and 1.0 or 0.94) * e)
	else
		bg = H.panel_alpha(base_bg, (hov and 0.72 or 0.40) * e)
		bdr = H.panel_alpha(bdr_base, (hov and 0.55 or 0.30) * e)
		txt = H.panel_alpha(hov and fg or muted, (hov and 0.96 or 0.85) * e)
	end
	Render.FilledRect(Vec2(bx, by), Vec2(bx + bw, by + bh), bg, 6, Enum.DrawFlags.RoundCornersAll)
	Render.Rect(Vec2(bx, by), Vec2(bx + bw, by + bh), bdr, 6, Enum.DrawFlags.RoundCornersAll, 1)
	local tsz = H.text_size(R.font_b, 12, label)
	Render.Text(R.font_b, 12, label, Vec2(bx + math.floor((bw - tsz.x) * 0.5), by + math.floor((bh - tsz.y) * 0.5)), txt)
end

function H.upd_draw_card()
	local u = state.upd
	if not u.card_open then
		H.upd_stack_clear()
		if u.card_rect ~= nil then
			u.card_rect = nil
			u.btns = {}
			u.sb_rect = nil
			u.sb_drag = nil
		end
		return
	end
	local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
	if in_game and u.card_mode == "done" then
		H.upd_hide_card()
		return
	end
	H.ensure_render()
	local scr = Render.ScreenSize()
	local ac = H.primary_color()
	local clk = os.clock()
	local t = H.clamp((clk - (u.card_opened_at or clk)) / 0.18, 0, 1)
	local inv_t = 1 - t
	local e = 1 - inv_t * inv_t * inv_t

	local w = 368
	local pad = 16
	local text_w = w - pad * 2 - 26
	local layout = H.upd_get_layout(text_w)
	local wrapped_secs = layout.sections
	local multi_ver = layout.multi_ver
	local content_h = layout.content_h
	local max_view_h = math.max(150, math.min(310, math.floor(scr.y * 0.42)))
	local view_h = math.min(content_h, max_view_h)
	u.max_scroll = math.max(0, content_h - view_h)
	u.scroll = H.clamp(u.scroll or 0, 0, u.max_scroll)

	local is_dl = (u.st == "downloading")
	local lv_t = u.latest and H.upd_parse_ver(u.latest) or nil
	local iv_t = u.installed_ver and H.upd_parse_ver(u.installed_ver) or nil
	local has_newer = u.pending_reload and lv_t and iv_t and H.upd_ver_cmp(lv_t, iv_t) > 0
	local is_ready = (u.pending_reload == true and not has_newer) or (u.card_mode == "ready" and not has_newer)
	local is_avail = (u.card_mode == "avail" or has_newer) and (not is_ready) and (not is_dl)
	local extra_h = (is_dl or is_ready) and 28 or 0
	local header_h = 46
	local footer_h = 30
	local h = pad + header_h + 10 + view_h + extra_h + 10 + footer_h + pad

	local px_s, py_s = H.upd_stack_pos(w, h, scr, clk)
	local px = px_s
	local py = math.floor(py_s + (1 - e) * 8)
	u.card_rect = { x = px, y = py, w = w, h = h }
	u.btns = {}
	u.can_hover = Input.IsCursorInRect(px, py, w, h) and not Input.IsInputCaptured()
		and not (type(Input.IsPopupOpen) == "function" and Input.IsPopupOpen()) and H.upd_is_top_card(clk, true)
	local theme = H.panel_theme(false)
	local fg = theme.active_widgets_text
	local muted = theme.section_group_text
	local bg_soft = theme.button_background
	local outline = theme.outline

	Render.FilledRect(Vec2(px - 2, py + 3), Vec2(px + w + 2, py + h + 5), Color(0, 0, 0, math.floor(110 * e)), 12, Enum.DrawFlags.RoundCornersAll)
	Render.FilledRect(Vec2(px, py), Vec2(px + w, py + h), H.panel_alpha(theme.main_background, e), 10, Enum.DrawFlags.RoundCornersAll)
	Render.Rect(Vec2(px, py), Vec2(px + w, py + h), H.panel_alpha(outline, e), 10, Enum.DrawFlags.RoundCornersAll, 1)

	local ih = H.img(K.HERO_ICON)
	local ix = px + pad
	local iy = py + pad + 2
	if ih then
		Render.Image(ih, Vec2(ix, iy), Vec2(24, 24), Color(255, 255, 255, math.floor(255 * e)), 5, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
	end

	local tx = ix + 34
	Render.Text(R.font_b, 14, L("kez_upd_card_title"), Vec2(tx, py + pad - 1), H.panel_alpha(fg, e))
	local sub_key = "kez_upd_card_sub_cur"
	if u.card_mode == "done" or is_ready then
		sub_key = "kez_upd_card_sub_done"
	elseif is_avail then
		sub_key = "kez_upd_card_sub_avail"
	end
	Render.Text(R.font_n, 12, L(sub_key), Vec2(tx, py + pad + 17), H.panel_alpha(muted, 0.90 * e))

	local pill_text = K.VERSION
	local pill_col = Color(ac.r, ac.g, ac.b, math.floor(235 * e))
	local pill_bg = Color(ac.r, ac.g, ac.b, math.floor(38 * e))
	if is_avail or is_dl then
		pill_text = K.VERSION .. " -> " .. tostring(u.dl_ver or u.latest or K.VERSION)
	elseif is_ready or u.card_mode == "done" then
		pill_text = tostring(u.installed_ver or u.latest or K.VERSION)
		pill_col = Color(48, 178, 102, math.floor(245 * e))
		pill_bg = Color(48, 178, 102, math.floor(36 * e))
	end
	local psz = H.text_size(R.font_b, 11, pill_text)
	local pw = psz.x + 14
	local ph = 20
	local cx = px + w - pad - 20
	local cy = py + pad + 1
	local pbx = cx - pw - 8
	local pby = cy + 1
	Render.FilledRect(Vec2(pbx, pby), Vec2(pbx + pw, pby + ph), pill_bg, 5, Enum.DrawFlags.RoundCornersAll)
	Render.Text(R.font_b, 11, pill_text, Vec2(pbx + 7, pby + 3), pill_col)

	local xhov = u.can_hover and Input.IsCursorInRect(cx, cy, 20, 20)
	u.btns[#u.btns + 1] = { id = "close", x = cx, y = cy, w = 20, h = 20 }
	Render.FilledRect(Vec2(cx, cy), Vec2(cx + 20, cy + 20), H.panel_alpha(bg_soft, (xhov and 0.98 or 0.65) * e), 5, Enum.DrawFlags.RoundCornersAll)
	Render.Text(R.font_b, 11, "X", Vec2(cx + 6, cy + 3), H.panel_alpha(xhov and fg or muted, e))

	local div_y = py + pad + header_h
	Render.FilledRect(Vec2(px + pad, div_y), Vec2(px + w - pad, div_y + 1), H.panel_alpha(outline, 0.45 * e))

	local body_top = div_y + 10
	local body_bot = body_top + view_h
	if (u.max_scroll or 0) > 0 and content_h > 0 then
		local trk_x = px + w - 12
		local trk_y0 = body_top + 2
		local trk_h = math.max(24, view_h - 4)
		local th_h = math.max(24, math.floor(trk_h * (view_h / content_h)))
		local travel = math.max(1, trk_h - th_h)
		if u.sb_drag then
			if Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1, true) then
				local _, cur_my = Input.GetCursorPos()
				local new_ty = H.clamp(cur_my - (u.sb_drag.grab or 0), trk_y0, trk_y0 + travel)
				u.scroll = H.clamp(((new_ty - trk_y0) / travel) * u.max_scroll, 0, u.max_scroll)
			else
				u.sb_drag = nil
			end
		end
		local th_y = trk_y0 + math.floor(travel * ((u.scroll or 0) / u.max_scroll))
		u.sb_rect = {
			x = trk_x - 8,
			y = trk_y0 - 4,
			w = 20,
			h = trk_h + 8,
			trk_x = trk_x,
			trk_y0 = trk_y0,
			trk_h = trk_h,
			th_y = th_y,
			th_h = th_h,
			travel = travel,
		}
	else
		u.sb_rect = nil
		u.sb_drag = nil
	end
	local scroll_px = math.floor(u.scroll or 0)
	local base_y = body_top - scroll_px
	local vis_top = scroll_px - 24
	local vis_bot = scroll_px + view_h + 24
	local col_cur_bg = Color(ac.r, ac.g, ac.b, math.floor(38 * e))
	local col_cur_fg = Color(ac.r, ac.g, ac.b, math.floor(240 * e))
	local col_old_bg = H.panel_alpha(bg_soft, 0.72 * e)
	local col_old_fg = H.panel_alpha(muted, 0.90 * e)
	local col_rule = H.panel_alpha(outline, 0.40 * e)
	local col_dot = Color(ac.r, ac.g, ac.b, math.floor(235 * e))
	local col_txt = H.panel_alpha(fg, 0.96 * e)
	Render.PushClip(Vec2(px + pad, body_top), Vec2(px + w - pad, body_bot), false)
	for s_i = 1, #wrapped_secs do
		local sec = wrapped_secs[s_i]
		if sec.y0 > vis_bot then break end
		if sec.y1 >= vis_top then
			if multi_ver then
				local sy = base_y + sec.y0
				if sy + 20 >= body_top and sy <= body_bot then
					local vpw = sec.vpw
					local is_cur_v = (s_i == 1)
					Render.FilledRect(Vec2(px + pad, sy), Vec2(px + pad + vpw, sy + 18), is_cur_v and col_cur_bg or col_old_bg, 4, Enum.DrawFlags.RoundCornersAll)
					Render.Text(R.font_b, 11, sec.ver, Vec2(px + pad + 6, sy + 2), is_cur_v and col_cur_fg or col_old_fg)
					Render.FilledRect(Vec2(px + pad + vpw + 8, sy + 9), Vec2(px + w - pad - 10, sy + 10), col_rule)
				end
			end
			local w_bullets = sec.bullets
			for b_i = 1, #w_bullets do
				local b = w_bullets[b_i]
				if b.y0 > vis_bot then break end
				if b.y1 >= vis_top then
					local by = base_y + b.y0
					Render.FilledCircle(Vec2(px + pad + 4, by + 8), 2.5, col_dot)
					local lines = b.lines
					for j = 1, #lines do
						local ly = by + (j - 1) * 17
						if ly + 17 >= body_top and ly <= body_bot then
							Render.Text(R.font_n, 13, lines[j], Vec2(px + pad + 14, ly), col_txt)
						end
					end
				end
			end
		end
	end
	Render.PopClip()

	if u.sb_rect then
		local sb = u.sb_rect
		local sb_hov = u.can_hover and ((u.sb_drag ~= nil) or Input.IsCursorInRect(sb.x, sb.y, sb.w, sb.h))
		Render.FilledRect(Vec2(sb.trk_x, sb.trk_y0), Vec2(sb.trk_x + 6, sb.trk_y0 + sb.trk_h), H.panel_alpha(bg_soft, (sb_hov and 0.90 or 0.60) * e), 3, Enum.DrawFlags.RoundCornersAll)
		Render.FilledRect(Vec2(sb.trk_x, sb.th_y), Vec2(sb.trk_x + 6, sb.th_y + sb.th_h), Color(ac.r, ac.g, ac.b, math.floor((sb_hov and 245 or 185) * e)), 3, Enum.DrawFlags.RoundCornersAll)
	end

	local fy_base = body_bot
	if is_dl then
		Render.Text(R.font_n, 12, L("kez_upd_card_dl"), Vec2(px + pad, fy_base), H.panel_alpha(muted, 0.94 * e))
		local bar_y = fy_base + 17
		local bar_w = w - pad * 2
		Render.FilledRect(Vec2(px + pad, bar_y), Vec2(px + pad + bar_w, bar_y + 4), H.panel_alpha(bg_soft, 0.72 * e), 2, Enum.DrawFlags.RoundCornersAll)
		local seg_w = math.floor(bar_w * 0.35)
		local travel = bar_w - seg_w
		local phase = (clk * 1.4) % 1
		local sx = px + pad + math.floor(travel * phase)
		Render.FilledRect(Vec2(sx, bar_y), Vec2(sx + seg_w, bar_y + 4), Color(ac.r, ac.g, ac.b, math.floor(235 * e)), 2, Enum.DrawFlags.RoundCornersAll)
	elseif is_ready then
		Render.Text(R.font_n, 12, L("kez_upd_card_ready"), Vec2(px + pad, fy_base + 4), Color(48, 178, 102, math.floor(245 * e)))
	end

	local fy = py + h - pad - footer_h
	local inner_w = w - pad * 2
	if is_ready then
		local bw1 = math.floor((inner_w - 8) * 0.6)
		local bw2 = inner_w - 8 - bw1
		H.upd_draw_btn("reload", px + pad, fy, bw1, footer_h, L("kez_upd_btn_reload"), "primary", e, ac, theme)
		H.upd_draw_btn("later", px + pad + bw1 + 8, fy, bw2, footer_h, L("kez_upd_btn_later"), "soft", e, ac, theme)
	elseif is_dl then
		H.upd_draw_btn("later", px + pad, fy, inner_w, footer_h, L("kez_upd_btn_later"), "soft", e, ac, theme)
	elseif is_avail then
		local gap = 6
		local bw3 = math.floor((inner_w - gap * 2) * 0.30)
		local bw2 = math.floor((inner_w - gap * 2) * 0.28)
		local bw1 = inner_w - gap * 2 - bw2 - bw3
		H.upd_draw_btn("update", px + pad, fy, bw1, footer_h, L("kez_upd_btn_update"), "primary", e, ac, theme)
		H.upd_draw_btn("later", px + pad + bw1 + gap, fy, bw2, footer_h, L("kez_upd_btn_later"), "soft", e, ac, theme)
		H.upd_draw_btn("skip", px + pad + bw1 + gap + bw2 + gap, fy, bw3, footer_h, L("kez_upd_btn_skip"), "ghost", e, ac, theme)
	else
		H.upd_draw_btn("ok", px + pad, fy, inner_w, footer_h, L("kez_upd_btn_ok"), "soft", e, ac, theme)
	end
end

function H.upd_on_key(data)
	local u = state.upd
	if not u.card_open or not data then return true end
	if Input.IsInputCaptured() or (type(Input.IsPopupOpen) == "function" and Input.IsPopupOpen()) then
		u.press = nil
		u.mouse_down = false
		u.sb_drag = nil
		return true
	end
	if data.key == Enum.ButtonCode.KEY_ESCAPE and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		if not H.upd_is_top_card(os.clock()) then return true end
		u.reload_at = nil
		u.force_reload = false
		u.card_open = false
		u.card_gen = (u.card_gen or 0) + 1
		u.press = nil
		u.mouse_down = false
		u.sb_drag = nil
		H.upd_stack_clear()
		return false
	end
	local mx, my = Input.GetCursorPos()
	local r = u.card_rect
	local inside = r and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h
	local is_scroll_up = (data.event == Enum.EKeyEvent.EKeyEvent_SCROLL_UP)
		or (data.key == Enum.ButtonCode.KEY_MWHEELUP and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
	local is_scroll_down = (data.event == Enum.EKeyEvent.EKeyEvent_SCROLL_DOWN)
		or (data.key == Enum.ButtonCode.KEY_MWHEELDOWN and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
	if (is_scroll_up or is_scroll_down) and inside then
		if (u.max_scroll or 0) > 0 then
			local step = is_scroll_up and -42 or 42
			u.scroll = H.clamp((u.scroll or 0) + step, 0, u.max_scroll)
		end
		return false
	end
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN and (u.max_scroll or 0) > 0 and (inside or ((not Heroes or type(Heroes.GetLocal) ~= "function" or not Heroes.GetLocal()) and H.upd_is_top_card(os.clock()))) then
		if data.key == Enum.ButtonCode.KEY_UP or data.key == Enum.ButtonCode.KEY_DOWN
			or data.key == Enum.ButtonCode.KEY_PAGEUP or data.key == Enum.ButtonCode.KEY_PAGEDOWN
		then
			local kstep = (data.key == Enum.ButtonCode.KEY_UP) and -34
				or (data.key == Enum.ButtonCode.KEY_DOWN) and 34
				or (data.key == Enum.ButtonCode.KEY_PAGEUP) and -140
				or 140
			u.scroll = H.clamp((u.scroll or 0) + kstep, 0, u.max_scroll)
			return false
		end
	end
	if data.key ~= Enum.ButtonCode.KEY_MOUSE1 then return true end
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		local sb = u.sb_rect
		if sb and (u.max_scroll or 0) > 0 and mx >= sb.x and mx <= sb.x + sb.w and my >= sb.y and my <= sb.y + sb.h then
			if my >= sb.th_y and my <= sb.th_y + sb.th_h then
				u.sb_drag = { grab = my - sb.th_y }
			else
				local new_ty = H.clamp(my - sb.th_h * 0.5, sb.trk_y0, sb.trk_y0 + sb.travel)
				u.scroll = H.clamp(((new_ty - sb.trk_y0) / sb.travel) * u.max_scroll, 0, u.max_scroll)
				u.sb_drag = { grab = sb.th_h * 0.5 }
			end
			u.press = { gen = u.card_gen or 0, kind = "sb" }
			u.mouse_down = true
			return false
		end
		if inside then
			local hit_id = nil
			for i = 1, #u.btns do
				local b = u.btns[i]
				if H.hud_inside(b, mx, my) then
					hit_id = b.id
					break
				end
			end
			u.press = { gen = u.card_gen or 0, kind = hit_id and "btn" or "body", btn_id = hit_id }
			u.mouse_down = true
			return false
		end
		u.press = nil
		return true
	elseif data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
		local pr = u.press
		u.press = nil
		u.mouse_down = false
		if u.sb_drag then
			u.sb_drag = nil
			return false
		end
		if not pr then return true end
		if pr.kind == "btn" and pr.gen == (u.card_gen or 0) and inside and pr.btn_id then
			for i = 1, #u.btns do
				local b = u.btns[i]
				if b.id == pr.btn_id and H.hud_inside(b, mx, my) then
					if b.id == "close" or b.id == "later" or b.id == "ok" then
						u.reload_at = nil
						u.force_reload = false
						u.card_open = false
						u.card_gen = (u.card_gen or 0) + 1
						H.upd_stack_clear()
					elseif b.id == "skip" then
						if u.latest then
							H.upd_kv_set("upd_skip_ver", u.latest)
						end
						u.reload_at = nil
						u.force_reload = false
						u.card_open = false
						u.card_gen = (u.card_gen or 0) + 1
						H.upd_stack_clear()
					elseif b.id == "update" then
						if u.latest then
							H.upd_install(u.latest, true)
						end
					elseif b.id == "reload" then
						u.reload_at = nil
						H.upd_dl_mark(false)
						if Engine and type(Engine.ReloadScriptSystem) == "function" then
							H.upd_stack_clear()
							Engine.ReloadScriptSystem()
						end
					end
					break
				end
			end
		end
		return false
	end
	return true
end

do
	ui.builder_toggle:SetCallback(function()
		if not state.builder_open and not H.cfg_load_store() then return end
		if not state.builder_open then H.builder_sync_menu() end
		state.builder_open = not state.builder_open
		state.builder_drag = nil
		state.builder_press = nil
		state.builder_rect = nil
		if state.builder_open then H.ensure_builder_slots() end
		H.builder_sync_menu()
	end)
	ui.builder_apply_preset:SetCallback(function()
		if not H.cfg_load_store() then return end
		local slot = H.builder_destination()
		local preset_idx = ui.builder_preset:Get() + 1
		local slots = H.ensure_builder_slots()
		local before = H.cfg_slot_code(slots[slot])
		if H.apply_builder_preset(slot, preset_idx) then
			state.builder_slot = slot
			state.builder_last_custom_slot = slot
			local after = H.cfg_slot_code(slots[slot])
			if before ~= after then H.cfg_set_undo({ slot = slot, before = before, after = after }) end
			H.cfg_set_status(string.format(L("kez_builder_status_loaded"), slot))
		end
	end)
	ui.builder_undo:SetCallback(function()
		if not H.cfg_load_store() then return end
		H.cfg_check_undo()
		local undo = state.builder_undo
		if not undo then return end
		local old = H.decode_kez_code("KEZ1:" .. undo.before)
		if not old then return end
		state.builder_slots[undo.slot] = old[1]
		H.save_builder_slots()
		H.cfg_set_undo(nil)
		H.cfg_set_status(string.format(L("kez_builder_restored"), undo.slot))
	end)
	H.cfg_bind_callbacks()
	ui.upd_check:SetCallback(function()
		H.upd_check(true)
	end)
	ui.upd_changelog:SetCallback(function()
		local u = state.upd
		if u.card_open then
			H.upd_hide_card()
			return
		end
		local mode = u.pending_reload and "ready" or ((u.st == "avail") and "avail" or "whatsnew")
		H.upd_open_card(mode)
	end)
	ui.upd_reload:SetCallback(function()
		state.upd.reload_at = nil
		H.upd_dl_mark(false)
		H.upd_stack_clear()
		if Engine and type(Engine.ReloadScriptSystem) == "function" then
			Engine.ReloadScriptSystem()
		end
	end)
end

do
	local min, max, abs, dist = math.min, math.max, math.abs, H.dist2d_xy
	local function ground(x, y)
		return Vector(x, y, World and type(World.GetGroundZ) == "function" and World.GetGroundZ(x, y) or 0)
	end

	local function time_on_map()
		if type(GameRules.GetDOTATime) == "function" then
			local t = GameRules.GetDOTATime(false, false)
			if type(t) == "number" and t == t then return t end
		end
		if type(GameRules.GetGameStartTime) == "function" then
			local start = GameRules.GetGameStartTime()
			if type(start) == "number" then return GameRules.GetGameTime() - start end
		end
	end

	local function camp_counter()
		local player = Players and type(Players.GetLocal) == "function" and Players.GetLocal()
		if not player or not Player or type(Player.GetTeamPlayer) ~= "function" then return end
		local data = Player.GetTeamPlayer(player)
		local n = type(data) == "table" and data.camps_stacked
		if type(n) == "number" and n >= 0 and n % 1 == 0 then return n end
	end

	local function watch_credit(me, s, now, t)
		local n = camp_counter()
		if not n then return end
		state.stack_credit = { owner = me, start = n, next_at = now + math.max(0, 60 - t), minute = s.minute,
			until_at = now + math.max(0, 60 - t) + 2.8, total = 0 }
	end

	function H.update_stack_credit(me, now)
		local w = state.stack_credit
		if not w then return end
		if w.owner ~= me or now > w.until_at or now < w.next_at - 6 then state.stack_credit = nil; return end
		if now < w.next_at then return end
		w.next_at = now + 0.26
		local stamp = time_on_map()
		local age = stamp and (stamp - (w.minute+1)*60)
		if not age or age > 2.8 then state.stack_credit = nil; return end
		if age < 0 then return end
		local n = camp_counter()
		if not n then return end
		if n < w.start then state.stack_credit = nil; return end
		local delta = n - w.start
		if delta > w.total then
			w.total = delta
			state.stack_notice = { phase = "done", why = "credit", credit = delta, minute = w.minute, end_at = now + 2.1 }
			H.trace("stack", "camp", "CHECK", "camps_stacked+" .. tostring(delta), now)
			if delta >= 3 then state.stack_credit = nil end
		end
	end

	local function visible(u)
		return u and Entity.IsEntity(u) and Entity.IsNPC(u) and not Entity.IsDormant(u) and Entity.IsAlive(u)
			and type(NPC.IsVisible) == "function" and NPC.IsVisible(u)
	end

	local function boss(u)
		return (type(NPC.IsBoss) == "function" and NPC.IsBoss(u)) or (type(NPC.IsRoshan) == "function" and NPC.IsRoshan(u))
	end

	local function neutral(u)
		return visible(u) and NPC.IsNeutral(u) and not Entity.IsHero(u) and not boss(u)
			and not NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
			and not NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE)
			and not (type(NPC.IsWaitingToSpawn) == "function" and NPC.IsWaitingToSpawn(u))
	end

	local function inside(c, x, y)
		return x >= c.minx and x <= c.maxx and y >= c.miny and y <= c.maxy
	end

	local function units_at(me, c, check_box)
		local units, blocked = {}, false
		local radius = dist(c.minx, c.miny, c.maxx, c.maxy) * 0.5 + 72
		local list = NPCs.InRadius(ground(c.x, c.y), radius, Entity.GetTeamNum(me), Enum.TeamType.TEAM_BOTH, false, true)
		for i = 1, #(list or {}) do
			local u = list[i]
			if u ~= me and visible(u) then
				local x, y = H.unit_xy(u)
				if x and inside(c, x, y) then
					if neutral(u) then
						units[#units + 1] = { x = x, y = y, u = u, hp = Entity.GetHealth(u),
							speed = NPC.GetMoveSpeed(u), range = NPC.GetAttackRange(u) }
					elseif boss(u) or Entity.IsHero(u) or (type(NPC.IsCreep) == "function" and NPC.IsCreep(u)) or
						(type(NPC.IsWard) == "function" and NPC.IsWard(u)) or (check_box and NPC.IsNeutral(u)) then
						blocked = true
					end
				end
			end
		end
		return units, blocked
	end

	local function box_visible(c)
		local test = FogOfWar and FogOfWar.IsPointVisible
		if type(test) ~= "function" or not test(ground(c.x, c.y)) then return false end
		for i = 0, 2 do
			for j = 0, 2 do
				if (i ~= 1 or j ~= 1) and not test(ground(c.minx + (c.maxx-c.minx)*i*0.5, c.miny + (c.maxy-c.miny)*j*0.5)) then return false end
			end
		end
		return true
	end

	local function camp_point(v)
		return (type(v) == "table" or type(v) == "userdata") and type(v.x) == "number" and type(v.y) == "number"
			and abs(v.x) < math.huge and abs(v.y) < math.huge
	end

	local function bind_camp_side(row, boxes, by_ref)
		if type(row) ~= "table" or (row.team_ ~= 2 and row.team_ ~= 3) then return end
		local direct, hit = by_ref[row.ref], nil
		local p = camp_point(row.position_) and row.position_
		local box = type(row.box) == "table" and row.box
		local a, b = box and box.min, box and box.max
		local boxed = camp_point(a) and camp_point(b) and a.x < b.x and a.y < b.y
		if not direct and not p and not boxed then return end
		for i = 1, direct and 1 or #boxes do
			local c = direct or boxes[i]
			local at = p and inside(c, p.x, p.y)
			local same = boxed and abs(c.minx - a.x) <= 1 and abs(c.miny - a.y) <= 1
				and abs(c.maxx - b.x) <= 1 and abs(c.maxy - b.y) <= 1
			if direct or at or same then
				if (p and not at) or (boxed and not same) then
					c.conflict = true
				elseif hit then
					hit.conflict, c.conflict = true, true
				else hit = c end
			end
		end
		if hit then
			if hit.team and hit.team ~= row.team_ then hit.conflict = true else hit.team = row.team_ end
		end
	end

	local function load_boxes(me, mx, my, preview)
		local raw = Camps and type(Camps.GetAll) == "function" and Camps.GetAll()
		if not raw or not Camp or type(Camp.GetCampBox) ~= "function" or not NPCs or type(NPCs.InRadius) ~= "function"
			or type(NPC.IsNeutral) ~= "function" or type(NPC.IsVisible) ~= "function" then return end
		local side, boxes, by_ref, camps = Entity.GetTeamNum(me), {}, {}, {}
		if side ~= 2 and side ~= 3 then return end
		for i = 1, #raw do
			local ref = raw[i]
			local b = ref and Camp.GetCampBox(ref)
			local a, z = b and b.min, b and b.max
			if a and z and a.x < z.x and a.y < z.y then
				local team = Entity.IsEntity(ref) and Entity.GetTeamNum(ref)
				if team ~= 2 and team ~= 3 then team = nil end
				local c = { id = i, x = (a.x + z.x) * 0.5, y = (a.y + z.y) * 0.5,
					minx = a.x, miny = a.y, maxx = z.x, maxy = z.y, team = team }
				boxes[#boxes + 1], by_ref[ref] = c, c
			end
		end
		local mgr = H.get_global("JungleCampsManager")
		if type(mgr) == "table" and type(mgr.camps) == "table" then
			for _, row in pairs(mgr.camps) do bind_camp_side(row, boxes, by_ref) end
		end
		for _, c in ipairs(boxes) do
			if not c.conflict and (not c.team or c.team == side) and (preview or dist(c.x, c.y, mx, my) <= 4600) then
				if not preview then
					c.units, c.blocked = units_at(me, c, false)
					c.seen = #c.units == 0 and box_visible(c)
				end
				camps[#camps + 1] = c
			end
		end
		return camps
	end

	local function walk_len(me, now, ax, ay, bx, by)
		if not GridNav or not GridNav.BuildPath then return false end
		local to = ground(bx, by)
		if type(GridNav.IsTraversable) == "function" and not GridNav.IsTraversable(to) then return false end
		local path = GridNav.BuildPath(ground(ax, ay), to, false)
		if not path or #path == 0 then return false end
		local len, x, y = 0, ax, ay
		for i = 1, #path do
			local p = path[i]
			if p.x ~= x or p.y ~= y then
				if H.is_segment_in_danger_zone(me, x, y, p.x, p.y, now, 48) then return false end
				len, x, y = len + dist(x, y, p.x, p.y), p.x, p.y
			end
		end
		local tail = dist(x, y, bx, by)
		if tail > 128 or H.is_segment_in_danger_zone(me, x, y, bx, by, now, 48) then return false end
		return len + tail
	end

	local function stack_vision(me)
		local xn = type(XHelpers) == "table" and XHelpers.XNPC
		local night = (type(GameRules.IsNightstalkerNight) == "function" and GameRules.IsNightstalkerNight())
			or (type(GameRules.IsTemporaryNight) == "function" and GameRules.IsTemporaryNight())
		local day = not night and type(GameRules.IsTemporaryDay) == "function" and GameRules.IsTemporaryDay()
		if not night and not day then
			local v = type(xn) == "table" and type(xn.GetCurrentVisionRange) == "function" and xn:GetCurrentVisionRange(me)
			if type(v) == "number" and v > 0 and v < math.huge then return v end
			local t = type(GameRules.GetTimeOfDay) == "function" and GameRules.GetTimeOfDay()
			local a = type(GameRules.GetDaytimeStart) == "function" and GameRules.GetDaytimeStart()
			local b = type(GameRules.GetNighttimeStart) == "function" and GameRules.GetNighttimeStart()
			if type(t) ~= "number" or type(a) ~= "number" or type(b) ~= "number" or a == b then return end
			day = (a < b and t >= a and t < b) or (a > b and (t >= a or t < b))
		end
		local f = day and NPC.GetDayTimeVisionRange or (not day and NPC.GetNightTimeVisionRange)
		local v = type(f) == "function" and f(me)
		if type(v) == "number" and v > 0 and v < math.huge then return v end
	end

	local function make_plan(me, now, own, preview)
		local x, y = H.unit_xy(me)
		if not x then return nil, "input" end
		local camps = load_boxes(me, x, y, preview)
		if not camps or #camps == 0 then return nil, "camps" end
		if #camps < 3 then return nil, "geometry" end
		local q, w = state.ab.echo, state.ab.claw
		local t = GlobalVars and type(GlobalVars.GetIntervalPerTick) == "function" and GlobalVars.GetIntervalPerTick()
		local o = { x = x, y = y, camps = camps, side = Entity.GetTeamNum(me), reach = H.ordinary_reach(me, own),
			vision = stack_vision(me),
			speed = NPC.GetMoveSpeed(me), ping = H.get_ping(), step = t and t > 0 and t or 0.034,
			qrange = H.positive_special(q, "katana_distance", 800), qradius = H.positive_special(q, "katana_radius", 200),
			dash = H.positive_special(q, "travel_distance", 250), wrange = H.eff_cast_range(me, w),
			land = H.positive_special(w, "land_distance", 75), projectile = H.positive_special(w, "projectile_speed", 3000),
			grapple = H.positive_special(w, "grapple_speed", 1800),
			safe = function(px, py) return not H.is_pos_in_danger_zone(me, px, py, now, 48) end,
			path = function(ax, ay, bx, by) return walk_len(me, now, ax, ay, bx, by) end }
		if preview then return H.stack_start_point(me, o) end
		return H.stack_plan(o)
	end

	function H.stack_start_point(me, o)
		local candidates, home, away = {}, state.fountain_pos, state.enemy_fountain_pos
		local function our_side(camp)
			if camp.team then return camp.team == o.side end
			return home and away and dist(camp.x, camp.y, home.x, home.y) + 600 < dist(camp.x, camp.y, away.x, away.y)
		end
		for _, camp in ipairs(o.camps) do
			if our_side(camp) then
				camp.distance = dist(camp.x, camp.y, o.x, o.y)
				candidates[#candidates + 1] = camp
			end
		end
		table.sort(candidates, function(a, b)
			if a.distance ~= b.distance then return a.distance < b.distance end
			if a.x ~= b.x then return a.x < b.x end
			return a.y < b.y
		end)
		local start_x, start_y = o.x, o.y
		local safe, path, paths, checks = o.safe, o.path, 0, 0
		local function checked_path(ax, ay, bx, by)
			if paths >= 18 then return false end
			paths = paths + 1
			return path(ax, ay, bx, by)
		end
		for _, camp in ipairs(candidates) do
			if paths >= 18 or checks >= 3 then break end
			o.x, o.y, o.safe, o.path = camp.x, camp.y, nil, nil
			camp.units = { { u = camp.id, x = camp.x, y = camp.y, hp = 1, speed = 270 } }
			local route = H.stack_plan(o)
			if route and (camp.team or our_side(route.q) or our_side(route.w)) then
				checks = checks + 1
				local clear = true
				for _, c in ipairs({ camp, route.q, route.w }) do
					local units, blocked = units_at(me, c, false)
					if blocked or (#units == 0 and box_visible(c)) then clear = false; break end
				end
				if clear then
					local d = max(1, dist(camp.x, camp.y, route.pull.x, route.pull.y))
					local step = min(145, max(0, o.reach - 55)) / d
					o.x, o.y = camp.x + (route.pull.x - camp.x) * step, camp.y + (route.pull.y - camp.y) * step
					local point = ground(o.x, o.y)
					o.safe, o.path = safe, checked_path
					if GridNav.IsTraversable(point) then
						local checked = H.stack_plan(o)
						if checked and checked.first == camp and checked.q == route.q and checked.w == route.w then
							local d = dist(start_x, start_y, point.x, point.y)
							if d < 60 or checked_path(start_x, start_y, point.x, point.y) then return point end
						end
					end
				end
			end
			camp.units = nil
		end
		return nil, checks > 0 and "unsafe" or "geometry"
	end

	local function preview_stack(me, s, now, sec)
		local tc = state.tick_cache
		local previous = tc.stack_preview
		tc.stack_preview = nil
		if not cfg.draw_enable or not MiniMap or type(MiniMap.DrawCircle) ~= "function" then return end
		if not GridNav or type(GridNav.IsTraversable) ~= "function" or type(GridNav.BuildPath) ~= "function" then
			s.why = "unsafe"
			return
		end
		local own, q, w = H.inspect_self(me, now), state.ab.echo, state.ab.claw
		if state.stance ~= "katana" or state.expected_stance or own.silenced then s.why = "katana"; return end
		local function available(ab, name)
			return ab and Entity.IsAbility(ab) and H.ab_enabled_in_ui(name) and (Ability.GetLevel(ab) or 0) > 0
				and (Ability.GetCooldown(ab) or 0) <= 47 - sec
		end
		if not available(q, "kez_echo_slash") or not available(w, "kez_grappling_claw")
			or own.mana < (Ability.GetManaCost(q) or 0) + (Ability.GetManaCost(w) or 0) then
			s.why = "buttons"
			return
		end
		local team = Entity.GetTeamNum(me)
		local point, why
		local repeated = tc.stack_scan_at and now >= tc.stack_scan_at and now - tc.stack_scan_at < 1
		if repeated then
			if not previous or previous.owner ~= me or previous.team ~= team then return end
			point = previous.goal
		else
			tc.stack_scan_at = now
			point, why = make_plan(me, now, own, true)
			if not point then s.why = why or "geometry"; return end
		end
		local enemies = Heroes.InRadius(point, 1350, team, Enum.TeamType.TEAM_ENEMY, true, true)
		for i = 1, #(enemies or {}) do
			if H.is_valid_enemy_hero(enemies[i], team, false) then s.why = "unsafe"; return end
		end
		if repeated then tc.stack_preview = previous; return true end
		tc.stack_preview = { owner = me, team = team, phase = "preview", goal = point, since = now, end_at = now + 2.3 }
		if cfg.debug_trace then H.trace("stack_preview", "camp", "POINT", string.format("xy=%.0f,%.0f", point.x, point.y), now) end
		return true
	end

	function H.stack_display(me, now)
		local tc = state.tick_cache
		local p = tc.stack_preview
		if p then
			if p.owner == me and p.team == Entity.GetTeamNum(me) and now >= p.since and now <= p.end_at and Entity.IsAlive(me)
				and MiniMap and type(MiniMap.DrawCircle) == "function" then
				if Menu.Opened() then return end
				MiniMap.DrawCircle(p.goal, 80, 225, 193, 245, 650)
				return p
			end
			tc.stack_preview = nil
		end
		if state.stack_notice and now <= state.stack_notice.end_at and not Menu.Opened()
			and (not state.active_mode or state.active_mode == "STACK") then return state.stack_notice end
		if state.active_mode == "STACK" then return state.stack end
		local feedback = tc.stack_feedback
		if feedback and now <= feedback.end_at and not Menu.Opened() and not state.active_mode and Entity.IsAlive(me) then return feedback end
	end

	local function point_toward(ax, ay, x, y, length)
		local d = max(1, dist(ax, ay, x, y))
		return { x = ax + (x-ax)*length/d, y = ay + (y-ay)*length/d }
	end

	local function finish(s, why, now)
		local note = why
		if cfg.debug_trace then
			note = why .. " phase=" .. tostring(s.phase)
			if s.result then
				note = note .. string.format(" clear=%d blocked=%d unseen=%d", s.result.clear, s.result.blocked, s.result.unknown)
			end
		end
		s.phase, s.why, s.end_at = "done", why, now + 2.3
		s.goal, s.hit, s.plan, s.hook_target, s.last_pos = nil, nil, nil, nil, nil
		H.trace("stack", "camp", (why == "boxes" or why == "missed") and "CHECK" or "SKIP", note, now)
	end

	function H.cancel_stack(now, why)
		local s = state.stack
		if s and s.phase ~= "done" then finish(s, why or "cancel", now) end
	end

	local function move(me, s, p, now, reason, tolerance)
		local x, y = H.unit_xy(me)
		if not x or not p then finish(s, "unsafe", now); return false end
		if H.is_segment_in_danger_zone(me, x, y, p.x, p.y, now, 48) then finish(s, "unsafe", now); return false end
		if dist(x, y, p.x, p.y) <= (tolerance or 26) then return true end
		local prior, dt = s.last_pos, now - (s.sent or -math.huge)
		if prior and dist(prior.x, prior.y, p.x, p.y) < 30 and state.orders.last_action == "move" then
			if dt < 0.32 then return false end
			if dist(s.from_x, s.from_y, x, y) >= 16 then
				s.from_x, s.from_y, s.sent = x, y, now
				return false
			end
			if s.retry then finish(s, "unsafe", now); return false end
			s.retry = true
		else s.retry = false end
		local where = ground(p.x, p.y)
		if GridNav and GridNav.IsTraversable and not GridNav.IsTraversable(where) then finish(s, "unsafe", now); return false end
		if H.issue_move(me, where, now, "stack_" .. reason) then
			s.goal, s.last_pos, s.sent, s.from_x, s.from_y = p, p, now, x, y
		end
		return false
	end

	local function danger(me, mx, my, now)
		if H.is_pos_in_danger_zone(me, mx, my, now, 48) then return true end
		local team = Entity.GetTeamNum(me)
		local enemies = Heroes.InRadius(Entity.GetAbsOrigin(me), 1350, team, Enum.TeamType.TEAM_ENEMY, false, true)
		for i = 1, #(enemies or {}) do
			local u = enemies[i]
			if H.is_valid_enemy_hero(u, team, false) and visible(u) then return true end
		end
		return false
	end

	local function live_tag(me, s, own, x, y, again)
		local best, cost
		local high = type(NPC.GetTrueMaximumDamage) == "function" and NPC.GetTrueMaximumDamage(me) or 0
		local hit = max(high or 0, NPC.GetTrueDamage(me) or 0)
		for _, row in ipairs(s.plan.first.units) do
			local u = row.u
			if neutral(u) then
				local tx, ty = H.unit_xy(u)
				local loss = hit * (NPC.GetArmorDamageMultiplier(u) or 1)
				if tx and (Entity.GetHealth(u) or 0) > loss * (again and 1.05 or 1.20) then
					local d = dist(x, y, tx, ty)
					local score = d + (s.marked and u ~= s.marked and 25 or 0)
					if not cost or score < cost then
						best, cost = { u = u, loss = loss, x = tx, y = ty, range = H.ordinary_reach(me, own, u), d = d }, score
					end
				end
			end
		end
		return best
	end

	local function pull_ready(mana, now)
		local q, w = state.ab.echo, state.ab.claw
		return H.ab_enabled_in_ui("kez_echo_slash") and H.ab_enabled_in_ui("kez_grappling_claw")
			and H.ab_ready(q, mana, now) and H.ab_ready(w, mana, now)
			and mana >= (Ability.GetManaCost(q) or 0) + (Ability.GetManaCost(w) or 0)
	end

	local function blocked_at(me, c)
		local _, blocked = units_at(me, c, false)
		return blocked
	end

	local function fresh_bleed(me, hit)
		local m = NPC.GetModifier(hit.u, "modifier_kez_katana_bleed")
		if not m or Modifier.GetCaster(m) ~= me then return false end
		local at = (type(Modifier.GetLastAppliedTime) == "function" and Modifier.GetLastAppliedTime(m)) or 0
		if at <= 0 then at = Modifier.GetCreationTime(m) or 0 end
		return at >= hit.sent
	end

	local function ranged_start(me, own, s, rows, target, now, x, y)
		if #rows < 2 then return end
		local found = false
		for _, row in ipairs(rows) do
			if not neutral(row.u) or NPC.IsRunning(row.u)
				or (row.range or 0) - H.ordinary_reach(me, own, row.u) + 12 <= 170 then return end
			if row.u == target then found = true end
		end
		local p = s.plan
		if not found or not box_visible(p.first) then return end
		if H.is_segment_in_danger_zone(me, x, y, p.pivot.x, p.pivot.y, now, 48) then return 0 end
		local len = walk_len(me, now, x, y, p.pivot.x, p.pivot.y)
		if not len then return 0 end
		return min(50.55, 54.85 - H.real_attack_point(me) - H.get_ping() - len / max(1, NPC.GetMoveSpeed(me) or 0))
	end

	local function tag(me, s, now, t, own, x, y, again)
		local at = again and 51 or s.ranged_at or 47
		local hit = s.hit
		if hit then
			if not neutral(hit.u) then finish(s, "lost", now); return end
			local hp = Entity.GetHealth(hit.u) or hit.hp
			local hurt = hit.hp - hp >= hit.min_loss
			hit.hp = hp
			local impact = state.attack_swing_point_at or 0
			local swing = state.attack_target == hit.u and impact > hit.sent and state.attack_swing_started
			if swing then hit.impact = impact end
			if (hit.impact and now >= hit.impact + 0.014 and (swing or (state.attack_impact_ready_at or 0) > now))
				or (hurt and now >= hit.earliest and (not swing or now >= impact)
					and ((hit.impact and now >= hit.impact) or fresh_bleed(me, hit))) then
				s.marked, s.hit = hit.u, nil
				state.stack_minute = s.minute
				s.phase = (again or s.ranged_at) and "aim" or "second"
				if cfg.debug_trace then
					local proof = hurt and "damage" or "swing_point"
					H.trace("stack_tag", hit.u, "CHECK", string.format("%s tag=%d dt=%.3f", proof, again and 2 or 1, now - hit.sent), now)
				end
				s.goal = (again or s.ranged_at) and s.plan.pivot or s.plan.pull
				move(me, s, s.goal, now, s.phase)
			elseif now > hit.deadline or t >= at + 1.1 then
				finish(s, "miss", now)
			end
			return
		end
		if t > at + 0.53 then finish(s, "late", now); return end
		if again and t < 50.55 then
			move(me, s, s.plan.pull, now, "pull")
			return
		end
		local u = live_tag(me, s, own, x, y, again)
		if not u then finish(s, "lost", now); return end
		local gap = max(0, u.d - u.range + 12)
		local speed, ping = max(1, NPC.GetMoveSpeed(me) or 0), H.get_ping()
		if not again and t + gap / speed > at + 0.45 then finish(s, "late", now); return end
		if not again and gap > 32 then
			s.approach = s.approach or point_toward(x, y, u.x, u.y, gap + 25)
			move(me, s, s.approach, now, "approach", 16)
			return
		end
		if not again and not s.ranged_checked then
			s.ranged_checked = true
			s.ranged_at = ranged_start(me, own, s, s.plan.first.units, u.u, now, x, y)
			if s.ranged_at then
				if s.ranged_at < 47 then finish(s, "timing", now); return end
				at = s.ranged_at
			end
		end
		if again and gap > 57 and gap <= 170 and (NPC.GetAttackRange(u.u) or 0) > u.range + 45 then
			if not s.retag_step then
				local back = point_toward(x, y, u.x, u.y, min(gap + 5, (NPC.GetAttackRange(u.u) or 0) - u.range + 15))
				local next_leg = walk_len(me, now, back.x, back.y, s.plan.pivot.x, s.plan.pivot.y)
				local step = walk_len(me, now, x, y, back.x, back.y)
				local eta = H.face_time(me, u.u) + ping + H.real_attack_point(me) + 0.15
				if not step or not next_leg or t + eta + (step + next_leg) / speed > 55.02 then finish(s, "timing", now); return end
				s.retag_step = back
			end
			move(me, s, s.retag_step, now, "retag_step", 8)
			return
		end
		if t < at - min(0.20, ping + H.face_time(me, u.u)) or (again and gap > 57) then return end
		if own.disarmed or u.d > u.range + 52 or now < (state.attack_impact_ready_at or 0) then return end
		if not pull_ready(own.mana, now) then finish(s, "buttons", now); return end
		local live, blocked = units_at(me, s.plan.first, false)
		if blocked then finish(s, "unsafe", now); return end
		if s.ranged_at then
			local latest = ranged_start(me, own, s, live, u.u, now, x, y)
			if not latest or t > latest + 0.12 then finish(s, "timing", now); return end
			if latest > at + 0.18 then s.ranged_at = latest; return end
		end
		local point = H.real_attack_point(me)
		local face = H.face_time(me, u.u)
		if H.issue_attack(me, u.u, now, again and "stack_retag" or "stack_tag") then
			s.last_pos, s.goal = nil, u
			s.hit = { u = u.u, sent = now, min_loss = max(6, u.loss*0.36), hp = Entity.GetHealth(u.u), earliest = now + max(0.06, point - 0.04),
				deadline = now + ping + face + point + gap/speed + 0.34 }
			s.hit.owner, s.hit.serial = me, state.orders.serial
			state.stack_attack = s.hit
			if not again then
				state.stack_probe = { target = u.u, owner = me, minute = s.minute, sent = now, until_at = s.hit.deadline + 0.10,
					min_loss = s.hit.min_loss, hp = s.hit.hp }
			end
		else finish(s, "miss", now) end
	end

	local function find_unit(me, c, at, x, y, range)
		local list, blocked = units_at(me, c, false)
		if blocked then return nil, true end
		local best, cost
		for i = 1, #list do
			local u = list[i]
			local d = dist(x, y, u.x, u.y)
			local score = max(0, d - range + 15) * 2 + dist(at.x, at.y, u.x, u.y)
			if not cost or score < cost then best, cost = u, score end
		end
		return best, false, list
	end

	local function aim(me, s, now, t, x, y, own)
		local p, q = s.plan, state.ab.echo
		if t > 55.42 or not H.ab_ready(q, own.mana, now) then finish(s, "echo", now); return end
		if not s.turning and not move(me, s, p.pivot, now, "pivot", 22) then return end
		if t < 54.45 then return end
		local len, radius = H.positive_special(q, "katana_distance", 800), H.positive_special(q, "katana_radius", 200)
		local u, blocked = find_unit(me, p.q, p.qtarget, x, y, len)
		if blocked then finish(s, "unsafe", now); return end
		if not u then
			if t >= 55.12 then finish(s, "lost", now) end
			return
		end
		local rot = Entity.GetRotation(me)
		local f = rot and rot:GetForward()
		if not f then finish(s, "echo", now); return end
		local dx, dy = u.x - x, u.y - y
		local forward = dx * f.x + dy * f.y
		s.goal = u
		if forward < 1 or forward > len - 12 or abs(dx * f.y - dy * f.x) > radius - 28 then
			if s.turning and now - s.turning < max(0.13, H.get_ping() + 0.07) then return end
			if (s.turns or 0) >= 2 then return end
			local push = max(68, dist(x, y, u.x, u.y) - len + 48)
			if push > 180 then finish(s, "echo", now); return end
			s.turns, s.turning = (s.turns or 0) + 1, now
			move(me, s, point_toward(x, y, u.x, u.y, push), now, "turn", 12)
			return
		end
		if t < 54.87 - min(0.14, H.get_ping()) then return end
		local dash = H.positive_special(q, "travel_distance", 250)
		local ex, ey = x + f.x * dash, y + f.y * dash
		if H.is_segment_in_danger_zone(me, x, y, ex, ey, now, 48, "echo") or
			H.is_segment_in_danger_zone(me, ex, ey, p.hook.x, p.hook.y, now, 48) then finish(s, "unsafe", now); return end
		local wrange = H.eff_cast_range(me, state.ab.claw)
		local w, blocked_w = find_unit(me, p.w, p.wtarget, ex, ey, wrange)
		if blocked_w then finish(s, "unsafe", now); return end
		if not w and box_visible(p.w) then finish(s, "lost", now); return end
		local target = w or p.wtarget
		local reach = wrange - 18
		if not w then reach = min(reach, (stack_vision(me) or 800) - 48) end
		local need = max(0, dist(ex, ey, target.x, target.y) - reach)
		local cp = Ability.GetCastPoint(q, true) or 0.2
		if t + cp + need / max(1, NPC.GetMoveSpeed(me) or 0) + 0.30 + H.get_ping()*2 > 56.9 then
			finish(s, "timing", now); return
		end
		if blocked_at(me, p.first) or (cfg.bm_safe and H.echo_line_blocked(me, own, q, now, x, y, f.x, f.y, cp + H.get_ping())) then
			finish(s, "unsafe", now); return
		end
		if H.issue_cast_no_target(me, q, now, false, "stack_echo") then
			s.phase, s.cast_at, s.cast_deadline, s.last_pos = "dash", now, now + cp + H.get_ping() + 0.34, nil
			s.before_x, s.before_y, s.end_x, s.end_y = x, y, ex, ey
		end
	end

	local function claw(me, s, now, t, x, y, mana)
		local p, w = s.plan, state.ab.claw
		if t > 56.9 or not H.ab_ready(w, mana, now) then finish(s, "claw", now); return end
		local range = H.eff_cast_range(me, w)
		local target, blocked, pack = find_unit(me, p.w, p.wtarget, x, y, range)
		if blocked then finish(s, "unsafe", now); return end
		if not target then
			if box_visible(p.w) or t >= 56.78 then finish(s, "lost", now); return end
			if not s.sight_checked then
				s.sight_checked = true
				local sight = (stack_vision(me) or 800) - 48
				local a, b = p.wtarget, p.hook
				if sight < 1 then finish(s, "lost", now); return end
				if dist(a.x, a.y, b.x, b.y) > sight + 1 then
					local hook = point_toward(a.x, a.y, b.x, b.y, sight)
					local len = walk_len(me, now, s.end_x, s.end_y, hook.x, hook.y)
					if not len then finish(s, "unsafe", now); return end
					if len > (56.78 - t - H.get_ping() - 0.20) * max(1, NPC.GetMoveSpeed(me) or 0) then finish(s, "timing", now); return end
					p.hook = hook
				end
			end
			move(me, s, p.hook, now, "hook", 15)
			return
		end
		local d = dist(x, y, target.x, target.y)
		if d > range - 9 then
			local leg = point_toward(x, y, target.x, target.y, d - range + 32)
			if not s.hook_goal or dist(leg.x, leg.y, s.hook_goal.x, s.hook_goal.y) > 55
				or dist(x, y, s.hook_goal.x, s.hook_goal.y) <= 9 then s.hook_goal = leg end
			move(me, s, s.hook_goal, now, "hook", 9)
			return
		end
		if t < 55.86 then return end
		local land = point_toward(x, y, target.x, target.y, max(0, d - H.positive_special(w, "land_distance", 75)))
		local eta = H.face_time(me, target.u) + H.get_ping() + d / H.positive_special(w, "projectile_speed", 3000)
			+ dist(x, y, land.x, land.y) / H.positive_special(w, "grapple_speed", 1800)
		local speed = max(1, NPC.GetMoveSpeed(me) or 0)
		local exit, depth = H.stack_live_exit(p, pack, land, speed, 60 - t - eta, function(dest)
			if dest ~= p.exit and H.is_segment_in_danger_zone(me, land.x, land.y, dest.x, dest.y, now, 48) then return false end
			return walk_len(me, now, land.x, land.y, dest.x, dest.y)
		end)
		if not depth or H.is_segment_in_danger_zone(me, x, y, land.x, land.y, now, 48, "claw")
			or depth / speed + eta + 0.13 > 60.08 - t then
			finish(s, "unsafe", now); return
		end
		if blocked_at(me, p.first) or blocked_at(me, p.q) then finish(s, "unsafe", now); return end
		if H.issue_cast_target(w, target.u, now, false, "stack_claw") then
			p.exit = exit
			s.phase, s.goal, s.last_pos, s.cast_at, s.land = "flight", target, nil, now, land
			s.cast_deadline = now + eta + 0.30
			s.arrival = now + eta - 0.016
		else finish(s, "claw", now) end
	end

	local function settle(me, s, now, x, y)
		local current = {}
		local p = s.plan
		for _, c in ipairs({ p.first, p.q, p.w }) do
			c.units, c.blocked = units_at(me, c, true)
			c.seen = box_visible(c)
			current[#current+1] = c
		end
		s.result = H.stack_evaluate({ x = x, y = y, camps = current }, p)
		finish(s, "boxes", now)
	end

	function H.stack_tick(me, now)
		local s = state.stack
		if s and s.phase == "done" then return end
		if not s then s = { phase = "start" }; state.stack = s end
		local stamp = time_on_map()
		if not stamp or stamp < 60 then finish(s, "clock", now); return end
		local minute = math.floor(stamp / 60)
		local t = stamp - (s.minute or minute) * 60
		if not s.minute then
			if t < 43 then
				if preview_stack(me, s, now, t) then s.phase, s.why, s.end_at = "done", "preview", now
				else finish(s, s.why or "start", now) end
				return
			end
			state.tick_cache.stack_preview = nil
			if t > 47.52 then finish(s, "start", now); return end
			local last = state.stack_probe
			if last and last.owner == me and last.minute == minute and now >= last.sent and now <= last.until_at then
				if visible(last.target) and last.hp - (Entity.GetHealth(last.target) or last.hp) >= last.min_loss then
					state.stack_minute = minute
				elseif state.stack_minute ~= minute then
					last.settle = last.settle or min(last.until_at, now + H.get_ping() + 0.04)
					if now < last.settle then return end
				end
			end
			state.stack_probe = nil
			if state.stack_minute == minute then finish(s, "late", now); return end
			s.minute = minute
		elseif s.phase == "checking" or (s.phase == "exit" and t >= 60) then
			local credit, watch = state.stack_notice, state.stack_credit
			s.goal, s.plan, s.sec = nil, nil, nil
			if credit and credit.minute == s.minute and credit.credit then
				s.phase, s.why, s.end_at = "done", "credit", now
			elseif watch and watch.owner == me and watch.minute == s.minute and now <= watch.until_at then
				s.phase = "checking"
			else
				finish(s, "missed", now)
			end
			return
		elseif t < 43 or t > 60.25 or (s.sec and t + 0.04 < s.sec) then finish(s, "late", now); return end
		s.sec = t
		local x, y = H.unit_xy(me)
		if not x or H.is_umbrella_lh_busy() or H.foreign_busy(me, now) or now < (state.manual_pause_until or 0)
			or now < (state.dodge_move_until or 0) then finish(s, "cancel", now); return end
		if s.phase == "exit" and t >= 59.90 and t < 60 then settle(me, s, now, x, y); return end
		if t >= 60 then finish(s, "late", now); return end
		local own = H.inspect_self(me, now)
		if own.invis or now < (state.invis_guard_until or 0) or own.stunned or own.hexed or own.rooted or own.ruptured or own.coiled
			or own.raptor_active or own.parrying or own.falcon_rush_rem > 0 or danger(me, x, y, now) then
			finish(s, "unsafe", now); return
		end
		if now < (state.orders.next_order_at or 0) or now < (state.cast_lock_until or 0) or H.is_any_kez_cast_phase(me) then return end
		if s.phase == "exit" then
			if t > 59.85 then return end
			local far = dist(x, y, s.plan.exit.x, s.plan.exit.y) > 430
			if far and s.last_pos and not s.swapped and state.stance == "katana" and H.ab_ready(state.ab.switch, 0, now) then
				s.swapped = true
				if H.want_stance(me, "sai", now) == "swapped" then return end
			end
			move(me, s, s.plan.exit, now, "exit", 34)
			return
		end
		if s.phase == "flight" then
			if now > s.cast_deadline or t >= 58.2 then finish(s, "claw", now); return end
			if now < s.arrival or now < (state.claw_flight_until or 0) then return end
			local w = state.ab.claw
			if not w or not Entity.IsAbility(w) then finish(s, "claw", now); return end
			if (Ability.GetCooldown(w) or 0) <= 0.05 then
				local age = type(Ability.SecondsSinceLastUse) == "function" and (Ability.SecondsSinceLastUse(w) or -1) or -1
				if age < 0 or age > now - s.cast_at + 0.04 then return end
			end
			local gap = dist(x, y, s.land.x, s.land.y)
			if gap > 165 then return end
			if gap > 0.1 then
				local pulling = not s.last_land_x or dist(x, y, s.last_land_x, s.last_land_y) > 8
				s.last_land_x, s.last_land_y = x, y
				if pulling then return end
			end
			s.phase, s.goal = "exit", s.plan.exit
			if cfg.debug_trace then H.trace("stack_w", "camp", "CHECK", string.format("landed xy=%.0f,%.0f dt=%.3f", x, y, now - s.cast_at), now) end
			watch_credit(me, s, now, t)
			move(me, s, s.goal, now, "exit", 34)
			return
		end
		if state.stance ~= "katana" or state.expected_stance or own.silenced then finish(s, "katana", now); return end
		if s.phase == "start" then
			if own.disarmed or not pull_ready(own.mana, now) then finish(s, "buttons", now); return end
			if now < (state.claw_flight_until or 0) or now < (state.escape_claw_until or 0) then finish(s, "cancel", now); return end
			local p, why = make_plan(me, now, own)
			if not p then finish(s, why == "first" and "approach" or why or "geometry", now); return end
			s.plan, s.phase, s.goal = p, "first", p.firsttarget
			if cfg.debug_trace then
				local note = string.format("team=%d start=%.0f,%.0f camps=%.0f,%.0f/%.0f,%.0f/%.0f,%.0f exit=%.0f,%.0f ms=%.0f ping=%.3f",
					Entity.GetTeamNum(me), x, y, p.first.x, p.first.y, p.q.x, p.q.y, p.w.x, p.w.y, p.exit.x, p.exit.y, NPC.GetMoveSpeed(me) or 0, H.get_ping())
				H.trace("stack_plan", "camp", "PLAN", note, now)
			end
		end
		if s.phase == "first" or s.phase == "second" then
			tag(me, s, now, t, own, x, y, s.phase == "second")
		elseif s.phase == "aim" then
			if not pull_ready(own.mana, now) then
				finish(s, "buttons", now); return
			end
			aim(me, s, now, t, x, y, own)
		elseif s.phase == "dash" or s.phase == "hook" then
			if s.phase == "dash" then
				local q = state.ab.echo
				if not q or not Entity.IsAbility(q) then finish(s, "echo", now); return end
				local cd = (Ability.GetCooldown(q) or 0) > 0.05
				if not cd then
					local age = type(Ability.SecondsSinceLastUse) == "function" and (Ability.SecondsSinceLastUse(q) or -1) or -1
					if age < 0 or age > now - s.cast_at + 0.04 or dist(x, y, s.before_x, s.before_y) < 120 then
						if now >= s.cast_deadline then finish(s, "echo", now) end
						return
					end
				end
				s.phase = "hook"
				if cfg.debug_trace then H.trace("stack_q", "camp", "CHECK", string.format("%s dt=%.3f", cd and "cooldown" or "use_and_dash", now - s.cast_at), now) end
			end
			if not H.ab_enabled_in_ui("kez_grappling_claw") then finish(s, "buttons", now); return end
			claw(me, s, now, t, x, y, own.mana)
		end
	end
end

function H.hold_owned(me, now, target, reason)
	local ord = state.orders
	local pl = Players.GetLocal()
	if not pl or type(Player.HoldPosition) ~= "function" then return false end
	ord.internal = true
	Player.HoldPosition(pl, me, false, false, true, K.ORDER_TAG)
	ord.internal = false
	ord.serial = ord.serial + 1
	ord.last_ab, ord.last_target, ord.last_action = nil, nil, "hold"
	state.attack_target, state.attack_order_at, state.pending_atk_until = nil, nil, 0
	H.trace("hold", target, "CAST", reason, now)
	return true
end

function H.stop_unsafe_walk(me, now)
	local tc, ord = state.tick_cache, state.orders
	local path = tc.walk
	if not path then return end
	local avatar = path.serial + 1 == ord.serial and ord.last_action == "item_black_king_bar"
	if (path.serial ~= ord.serial and not avatar) or path.mode ~= state.active_mode or path.owner ~= me or now < path.sent
		or (path.mode == "COMBO" and path.press ~= state.press_seq) then
		tc.walk = nil
		return
	end
	if path.sent == now or ord.internal then return end
	local attack = path.attack
	if avatar then
		if now < (ord.next_order_at or 0) then return end
		if not NPC.IsRunning(me) or NPC.IsAttacking(me) or (attack and state.attack_target ~= attack) then
			tc.walk = nil
			return
		end
	elseif attack then
		if ord.last_action ~= "attack" or ord.last_target ~= attack or not NPC.IsRunning(me) or NPC.IsAttacking(me) then return end
	elseif ord.last_action ~= "move" then return end
	if attack and (not Entity.IsEntity(attack) or H.no_vision(attack) or not Entity.IsAlive(attack)) then return end
	local zones = H.get_danger_zones(me, now)
	if #zones == 0 then return end
	local x, y = H.unit_xy(me)
	if not x then return end
	local xx, yy = path.x, path.y
	if attack then
		xx, yy = H.unit_xy(attack)
		if not xx or H.dist2d_xy(x, y, xx, yy) <= H.ordinary_reach(me, H.inspect_self(me, now), attack) then return end
	end
	local pad = path.mode == "STACK" and 48 or 24
	local blocked, kind = H.is_segment_in_danger_zone(me, x, y, xx, yy, now, pad)
	if not blocked or (kind ~= "black_hole" and kind ~= "chronosphere")
		or H.is_pos_in_danger_zone(me, x, y, now, 0) or now < (state.manual_pause_until or 0)
		or now < (state.dodge_move_until or 0) or now < (state.claw_flight_until or 0) or now < (state.escape_claw_until or 0)
		or H.foreign_busy(me, now) or H.is_umbrella_lh_busy()
		or H.is_any_kez_cast_phase(me) or H.is_parrying(me) or H.is_in_raptor_dance(me) then return end
	if H.hold_owned(me, now, attack or "pos", "stop_" .. kind) then
		tc.walk = nil
		if path.mode == "STACK" and state.stack and state.stack.phase ~= "done" then H.cancel_stack(now) end
	end
end

function H.run_update()
	local me = Heroes.GetLocal()
	H.sync_hero_binds(me)
	H.sync_menu_warnings()
	if not cfg.enable or not me or NPC.GetUnitName(me) ~= K.HERO_NAME then
		H.suspend_ui()
		H.end_life()
		state.is_hero_active = false
		state.was_in_combo = false
		state.was_in_escape = false
		state.active_mode = nil
		return
	end
	state.is_hero_active = true
	local menu_open = Menu and type(Menu.Opened) == "function" and Menu.Opened()
	if menu_open then H.refresh_priority_targets(me, GameRules.GetGameTime()) end
	if not Entity.IsAlive(me) then
		H.suspend_ui()
		H.end_life()
		state.was_in_combo = false
		state.was_in_escape = false
		state.active_mode = nil
		return
	end
	if GameRules.IsPaused() then
		state.tick_cache.manual_echo = nil
		if state.tick_cache.manual_cast then H.clear_manual_cast() end
		if state.stack then H.cancel_stack(GameRules.GetGameTime()) end
		H.suspend_ui()
		return
	end
	R.hud_suspended = false
	local now = GameRules.GetGameTime()
	if state.last_game_time and (now + 5.0) < state.last_game_time then
		H.reset_match_state()
		state.is_hero_active = true
	elseif state.last_game_time and now + 0.20 < state.last_game_time then
		H.end_life()
		state.was_in_combo, state.was_in_escape, state.active_mode = false, false, nil
		state.last_sim_tick, state.last_sim_now, state.roster_next = nil, nil, nil
	end
	state.last_game_time = now
	if R.gesture then H.poll_ui_gesture(os.clock()) elseif R.ui_keys then H.held_ui_keys(true) end

	local srv_tick = (GlobalVars and type(GlobalVars.GetServerTick) == "function") and GlobalVars.GetServerTick() or nil
	local new_sim_tick
	if srv_tick and srv_tick > 0 then
		new_sim_tick = (srv_tick ~= state.last_sim_tick) or (state.last_sim_now == nil) or (now < state.last_sim_now) or ((now - state.last_sim_now) >= 0.04)
	else
		new_sim_tick = (state.last_sim_now == nil) or (now ~= state.last_sim_now)
	end
	if new_sim_tick then
		if state.last_sim_now == now then
			local tc = state.tick_cache
			tc.ab_at, tc.weapon_at, tc.window_at, tc.self_at, tc.danger_at, tc.shell_at = nil, nil, nil, nil, nil, nil
		end
		state.tick_cache.tornado_key = nil
		state.tick_cache.encounter = nil
		state.last_sim_tick = srv_tick
		state.last_sim_now = now
	end

	local captured = Input.IsInputCaptured() or menu_open or (type(Input.IsPopupOpen) == "function" and Input.IsPopupOpen())
	local vis_busy = R.vis_press ~= nil
	local can_act = (not captured) and (not vis_busy)
	if not can_act then state.tick_cache.manual_echo = nil end
	local phys_combo_down = H.combat_bind_down(ui.combo_key)
	local phys_escape_down = H.combat_bind_down(ui.escape_key)
	local phys_stack_down = H.combat_bind_down(ui.stack_key)

	local side = (new_sim_tick or state.life_hero ~= me or phys_stack_down) and Entity.GetTeamNum(me) or state.life_team
	if state.life_hero ~= me or state.life_team ~= side then
		local changed = state.life_team and state.life_team ~= side
		H.end_life()
		if changed then
			state.fountain_pos, state.enemy_fountain_pos, state.fountain_scan_at = nil, nil, -999
			state.stack_minute, state.stack_consumed = nil, phys_stack_down
			state.roster_next = nil
		end
		state.life_hero, state.life_team = me, side
	end
	local stack_pressed = phys_stack_down and not state.stack_consumed
	state.stack_consumed = phys_stack_down or not can_act
	if (not can_act and not menu_open) or phys_combo_down or phys_escape_down or not cfg.draw_enable then state.tick_cache.stack_preview = nil end
	if not phys_stack_down or not can_act or phys_escape_down or phys_combo_down then
		local last = state.stack
		if last and last.phase == "done" and last.why ~= "preview" and last.why ~= "cancel"
			and last.end_at and last.end_at > now and state.active_mode == "STACK" then
			state.tick_cache.stack_feedback = { phase = "done", why = last.why, result = last.result, end_at = last.end_at }
		end
		if cfg.debug_trace and state.stack and state.stack.phase ~= "done" then
			local why = not can_act and "input" or phys_escape_down and "escape" or phys_combo_down and "combo" or "release"
			H.trace("stack", "camp", "STOP", why .. " phase=" .. tostring(state.stack.phase), now)
		end
		state.stack = nil
		stack_pressed = false
	end
	if not can_act or phys_escape_down or phys_combo_down or stack_pressed or not cfg.draw_enable then state.tick_cache.stack_feedback = nil end
	local combo_pressed = phys_combo_down and (not state.was_in_combo)
	local escape_pressed = phys_escape_down and (not state.was_in_escape)
	if combo_pressed then
		H.begin_sequence()
		if can_act then state.invis_guard_repress = true end
	end
	if escape_pressed and can_act then
		state.invis_guard_escape_repress = true
		if state.tick_cache.manual_echo and state.tick_cache.manual_echo.dx then state.tick_cache.manual_echo = nil end
	end
	if not phys_combo_down and state.was_in_combo then
		H.end_sequence()
	end
	if not phys_escape_down then
		state.hud.tree_prev = nil
		state.invis_guard_escape_repress = false
	end
	state.was_in_combo = phys_combo_down
	state.was_in_escape = phys_escape_down

	local flying = (state.claw_flight_until or 0) > 0
	local escaping = (state.escape_claw_until or 0) > 0
	local mx_f, my_f, ping_f
	if flying or escaping then
		mx_f, my_f = H.unit_xy(me)
		ping_f = H.get_ping()
	end
	if flying then
		local claw_failed = (state.claw_flight_started_at or 0) > 0
			and (now - state.claw_flight_started_at) >= (ping_f + 0.20)
			and state.ab.claw and Entity.IsAbility(state.ab.claw)
			and (Ability.GetCooldown(state.ab.claw) or 0) <= 0.05
			and not Ability.IsInAbilityPhase(state.ab.claw)
		if now >= state.claw_flight_until or claw_failed or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_ROOTED) or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_STUNNED)
			or (mx_f and state.claw_flight_pos and H.dist2d_xy(mx_f, my_f, state.claw_flight_pos.x, state.claw_flight_pos.y) <= (state.claw_flight_tree and 90 or 170))
		then
			state.claw_flight_until = 0
			state.claw_flight_pos = nil
			state.claw_flight_started_at = 0
		end
	end
	if escaping then
		local esc_claw_failed = (state.escape_claw_started_at or 0) > 0
			and (now - state.escape_claw_started_at) >= (ping_f + 0.20)
			and state.ab.claw and Entity.IsAbility(state.ab.claw)
			and (Ability.GetCooldown(state.ab.claw) or 0) <= 0.05
			and not Ability.IsInAbilityPhase(state.ab.claw)
		if now >= state.escape_claw_until or esc_claw_failed or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_ROOTED) or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_STUNNED)
			or (mx_f and state.escape_claw_pos and H.dist2d_xy(mx_f, my_f, state.escape_claw_pos.x, state.escape_claw_pos.y) <= 90)
		then
			state.escape_claw_until = 0
			state.escape_claw_pos = nil
			state.escape_claw_started_at = 0
		end
	end

	local mode = nil
	if can_act and phys_escape_down then mode = "ESCAPE"
	elseif can_act and phys_combo_down then mode = "COMBO"
	elseif can_act and phys_stack_down and (stack_pressed or state.stack) then mode = "STACK"
	end
	state.active_mode = mode
	if not mode and state.tick_cache.walk then state.tick_cache.walk = nil end

	if not new_sim_tick and not (can_act and (combo_pressed or escape_pressed or stack_pressed)) then
		return
	end

	if new_sim_tick and (next(state.dodge_projs) or next(state.incoming) or state.tick_cache.ally_cleanse) then
		H.refresh_tracking_etas(me, now)
	end
	local p = state.tick_cache.manual_manta
	if p then
		local item = p.ab
		if now > p.deadline or not Entity.IsAbility(item) or NPC.GetItem(me, "item_manta", true) ~= item
			or (type(Item.IsItemEnabled) == "function" and not Item.IsItemEnabled(item)) then
			p.manual_done = false
		elseif (Ability.GetCooldown(item) or 0) > 0.05 then
			p.manual_done = true
		end
		if p.manual_done ~= nil then state.tick_cache.manual_manta = nil end
	end
	H.update_weapon_state(me, now)
	if cfg.draw_enable and cfg.quick_panel and (cfg.combo_slot_active or 0) > 0 then
		state.quick_has_aghs = NPC.HasScepter(me) == true
	else
		state.quick_has_aghs = nil
	end
	if cfg.debug_trace and state.tick_cache.defense_profile ~= cfg.defense_profile then
		state.tick_cache.defense_profile = cfg.defense_profile
		H.defense_log(now,"READY","settings",cfg.defense_profile)
	end
	H.return_observe(me, now)
	if state.stack_credit then H.update_stack_credit(me, now) end
	if state.stack_notice and (stack_pressed or mode == "ESCAPE" or mode == "COMBO" or now > state.stack_notice.end_at) then state.stack_notice = nil end
	if state.builder_open and cfg.draw_enable then H.update_pair_hint(me, now) else R.pair_hint = nil end
	if H.is_self_channeling_or_tp(me) then
		state.tick_cache.manual_echo = nil
		if state.tick_cache.manual_cast then H.clear_manual_cast() end
		H.cancel_stack(now)
		return
	end

	local me_echo = state.tick_cache.manual_echo
	if me_echo and not me_echo.dx and H.tick_manual_echo(me, now) then return end
	local manual_cast, casting
	if state.tick_cache.manual_cast then
		manual_cast, casting = H.tick_manual_cast(me, now)
		if casting then return end
	end
	if mode == "ESCAPE" then
		state.tick_cache.manual_echo = nil
		local prior = state.orders.serial
		H.tick_tree_escape(me, now)
		if prior == state.orders.serial and cfg.auto_save and cfg.escape_fallback
			and now >= (state.orders.next_order_at or 0) and NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_ROOTED)
			and not H.is_any_kez_cast_phase(me) then
			local v = state.ab.veil
			local veil_pending = now < (state.invis_guard_until or 0) and v and Entity.IsAbility(v)
				and not H.is_revealed_invis(me) and ((Ability.GetCooldown(v) or 0) > 0.05
					or now < (state.orders.sent[v] or 0))
			if not veil_pending then H.tick_auto_save(me, now) end
		end
		if state.tick_cache.walk then H.stop_unsafe_walk(me, now) end
		return
	end

	local before = state.orders.serial
	if H.tick_auto_dodge(me, now) or H.tick_auto_parry(me, mode == "COMBO", now) or H.tick_auto_save(me, now) then
		state.tick_cache.manual_echo = nil
		if mode == "STACK" then H.cancel_stack(now) end
		if mode == "COMBO" then H.capture_defense_step(me, now, before) end
		return
	end
	if state.tick_cache.manual_echo and H.tick_manual_echo(me, now) then return end
	if manual_cast then return end
	if mode == "STACK" and (stack_pressed or (state.stack and state.stack.phase ~= "done")) then
		H.stack_tick(me, now)
		if state.tick_cache.walk then H.stop_unsafe_walk(me, now) end
		return
	end
	if mode == "COMBO" then
		local slot = state.locked_slot or 0
		if slot >= 1 and slot <= 4 then
			H.tick_custom_combo(me, slot, now)
		else
			H.tick_combo(me, now)
		end
		if state.tick_cache.walk then H.stop_unsafe_walk(me, now) end
		return
	end
	if new_sim_tick and not H.is_umbrella_lh_busy() then
		H.try_distiller_ally_heal(me, now)
	end
end

function H.stack_takes_control(o, uo)
	return o == uo.DOTA_UNIT_ORDER_ATTACK_TARGET or o == uo.DOTA_UNIT_ORDER_ATTACK_MOVE
		or o == uo.DOTA_UNIT_ORDER_MOVE_TO_DIRECTION or o == uo.DOTA_UNIT_ORDER_MOVE_RELATIVE
		or o == uo.DOTA_UNIT_ORDER_PATROL or o == uo.DOTA_UNIT_ORDER_PICKUP_ITEM
		or o == uo.DOTA_UNIT_ORDER_PICKUP_RUNE or o == uo.DOTA_UNIT_ORDER_GIVE_ITEM
		or o == uo.DOTA_UNIT_ORDER_DROP_ITEM or o == uo.DOTA_UNIT_ORDER_CAST_RUNE
		or o == uo.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION
end

function script.OnUpdate()
	H.run_update()
	local hit = state.stack_attack
	if not hit or (state.stack and state.stack.hit == hit) then return end
	if GameRules.IsPaused() then return end
	state.stack_attack = nil
	local ord, me = state.orders, state.life_hero
	if not cfg.enable or not state.is_hero_active or not me or me ~= hit.owner or ord.internal
		or ord.serial ~= hit.serial or ord.last_action ~= "attack" or ord.last_target ~= hit.u
		or state.attack_target ~= hit.u or not Entity.IsEntity(hit.u) or not Entity.IsAlive(hit.u) then return end
	local now = GameRules.GetGameTime()
	if now < hit.sent or now < (state.manual_pause_until or 0) or H.foreign_busy(me, now) or H.is_umbrella_lh_busy()
		or H.is_self_channeling_or_tp(me) or H.is_any_kez_cast_phase(me) or H.is_parrying(me)
		or H.is_in_raptor_dance(me) then return end
	if now > (state.pending_atk_until or 0) and not state.attack_swing_started and not hit.impact
		and not NPC.IsAttacking(me) and not NPC.IsRunning(me) then return end
	H.hold_owned(me, now, hit.u, "stack_cancel")
end

function script.OnDraw()
	if not state.is_hero_active or not cfg.draw_enable or (cfg.hide_under_menu and Menu.Opened()) then
		H.clear_visual_hits()
		return
	end
	H.draw_visuals()
end

function script.OnFrame()
	H.refresh_neutral_tips()
	H.upd_draw_card()
end

function script.OnPrepareUnitOrders(data)
	return H.on_prepare_unit_orders(data)
end

function script.OnProjectile(data)
	H.return_event(data, false)
	if data and data.source == state.life_hero and data.ability and state.custom_step_aid == "item_blood_grenade"
		and data.ability == state.custom_step_ab then
		state.grenade_seen = true
	end
	H.on_projectile_attack(data)
end

function script.OnProjectileLoc(data)
	H.return_event(data, false)
end

function script.OnStartSound(data)
	H.return_sound(data)
end

function script.OnLinearProjectileCreate(data)
	H.on_linear_proj_create(data)
end

function script.OnLinearProjectileDestroy(data)
	H.on_linear_proj_destroy(data)
end

function script.OnParticleCreate(data)
	H.return_event(data, true)
	H.on_dodge_particle_create(data)
end

function script.OnParticleUpdate(data)
	H.on_dodge_particle_update(data)
end

function script.OnParticleUpdateFallback(data)
	H.on_dodge_particle_update(data)
end

function script.OnParticleUpdateEntity(data)
	local w=state.return_watch
	local pending = w and w.wait_attachment
	local at = pending and data and pending[data.index]
	if not at then return end
	local now = GameRules.GetGameTime()
	if now < at or now-at >= 0.16 then
		pending[data.index] = nil
		return
	end
	local is_me = data.entity == w.me or (data.entIdx and data.entIdx>0 and data.entIdx==Entity.GetIndex(w.me))
	if is_me then
		pending[data.index] = nil
		H.return_event({entity=w.me,attached_at=at,name="disruptor_glimpse_targetstart"},true)
	elseif (data.controlPoint == nil or data.controlPoint == 0)
		and (data.entity ~= nil or (data.entIdx and data.entIdx > 0)) then
		pending[data.index] = nil
	end
end

function script.OnParticleDestroy(data)
	local w=state.return_watch
	if w and w.wait_attachment and data and data.index then w.wait_attachment[data.index] = nil end
	H.on_dodge_particle_destroy(data)
end

function script.OnUnitAnimation(data)
	H.on_unit_animation_event(data)
end

function script.OnUnitAnimationEnd(data)
	H.on_unit_animation_end_event(data)
end

function script.OnModifierCreate(unit, mod)
	if not state.is_hero_active or not mod or not unit or not Entity.IsEntity(unit) then return end
	H.invalidate_unit_snapshot(unit)
	local me = Heroes and type(Heroes.GetLocal) == "function" and Heroes.GetLocal() or nil
	if not me then return end
	local mn = Modifier.GetName(mod) or ""
	local now = GameRules.GetGameTime()
	if mn=="modifier_disruptor_glimpse_thinker" then
		H.return_thinker(me,unit,mod,now)
	elseif H.ground_spells[mn] then
		H.on_dodge_area_modifier(me, unit, mod, mn, now)
		state.tick_cache.danger_at = nil
	elseif unit == me then
		H.return_modifier(me, mod, mn, false)
		if mn == "modifier_invoker_tornado" and cfg.auto_dodge and cfg.debug_trace then
			state.tick_cache.lift_at = now
			H.defense_log(now,"CHECK","invoker_tornado","lift_start")
		end
		if mn == "modifier_kez_echo_slash_echo_damage" and Modifier.GetCaster(mod) == me then
			local line = state.tick_cache.echo_line
			if line and line.owner == me then line.pulse = now end
		elseif mn == "modifier_kez_shodo_sai_parry" then
			state.parry_started_at = now
		end
	elseif Entity.IsHero(unit) and Entity.GetTeamNum(unit) ~= Entity.GetTeamNum(me) then
		if mn == "modifier_kez_echo_slash_slow" and Modifier.GetCaster(mod) == me then
			local line = state.tick_cache.echo_line
			if line and line.owner == me and line.enemy == unit and now >= line.sent then
				if not line.hit or now-line.hit > 0.18 then
					local expected = line.hit and line.hit+line.gap or line.launch
					if math.abs(now-expected) > 0.21 or line.n+1 >= line.count then
						state.tick_cache.echo_line = nil
					else
						line.n,line.hit = line.n+1,now
						line.tx,line.ty = H.unit_xy(unit)
					end
				end
			end
		elseif mn == "modifier_kez_shodo_sai_mark" and Modifier.GetCaster(mod) == me then
			H.on_parry_mark(me, unit, now)
		end
	end
end

function script.OnModifierUpdate(unit, mod)
	if not state.is_hero_active or not unit then return end
	H.invalidate_unit_snapshot(unit)
	if unit == state.life_hero and mod and state.return_watch then
		H.return_modifier(unit, mod, Modifier.GetName(mod), false)
	end
end

function script.OnModifierDestroy(unit, mod)
	H.invalidate_unit_snapshot(unit)
	if unit and unit ~= state.life_hero and mod and state.dodge_casts and next(state.dodge_casts) then
		H.forget_ground(unit,mod)
	end
	if unit and unit == state.life_hero and mod and (state.return_watch or state.tick_cache.lift_at) then
		local name=Modifier.GetName(mod)
		if name=="modifier_invoker_tornado" and cfg.debug_trace and state.tick_cache.lift_at then
			local now=GameRules.GetGameTime()
			H.defense_log(now,"CHECK","invoker_tornado",string.format("lift_end_%.3fs",now-state.tick_cache.lift_at))
			state.tick_cache.lift_at=nil
		end
		H.return_modifier(unit, mod, name, true)
	end
end

function script.OnKeyEvent(data)
	if not H.route_ui_key(data) then return false end
	if state.is_hero_active and data and (data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN or data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP) and not Input.IsInputCaptured() then
		state.last_user_input_at = GameRules.GetGameTime()
	end
	return true
end

function script.OnUnitInventoryUpdated(data)
	H.on_unit_inventory_updated(data)
end

function script.OnUpdateEx()
	H.upd_tick()
end

function script.OnGameEnd()
	H.reset_match_state()
end

function script.OnScriptsLoaded()
	H.upd_dedup_on_load()
	H.upd_refresh_ui()
	H.sync_cfg()
	H.load_builder_slots()
	H.cfg_load_store()
	if cfg.debug_trace then
		H.write_log("[KezPro][DEF] build="..K.TRACE_BUILD.." LOADED enabled="..(cfg.enable and "1" or "0"))
	end
end

return script
