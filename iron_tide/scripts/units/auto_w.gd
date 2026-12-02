extends RefCounted
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
## Only equipped W cards. Native Q/E and player orders remain authoritative.
const TECH := "auto_w"
const PREFS := "user://auto_w_preferences.cfg"
# Process-local benchmark switch; never read or write player preferences.
static var _benchmark_suppressed := OS.get_environment("IRON_DISABLE_AUTO_W") == "1" and not OS.get_environment("IRON_OUT").is_empty() and OS.get_user_data_dir().contains("CodexIronTideValidation")

static func benchmark_suppressed() -> bool:
	return _benchmark_suppressed
const DEFAULT := "__all__"
const SPLIT = preload("res://scripts/units/ra3_reaper_split.gd")
const TESLA = preload("res://scripts/buildings/tesla_pulse.gd")
const Expansion=preload("res://scripts/units/auto_w_expansion.gd")
const Tactical=preload("res://scripts/units/auto_w_tactical.gd")
const Maneuvers=preload("res://scripts/units/auto_w_maneuvers.gd")
const MANUAL_ONLY={"ap_convoy_crew":"乘员由玩家手动选择。","ap_furnace_bastion":"卧倒／起身由玩家控制，避免无冷却姿态反复切换。"}
const SUPPORTED := ["ap_convoy_press","ap_bilge_repair", "ap_wing_guard", "ap_smoke", "ap_overdrive", "ap_focus_fire", "ap_tesla_chain", "ap_shock_pulse", "ap_twin", "ap_slope", "ap_decoy", "reaper_split_fire"]
const INTERVAL := 0.25
const CELL := 256.0
const INV_CELL := 1.0 / CELL
const _CELL_STRIDE := 65536
const _CELL_BIAS := 32768
const _META_THINK: StringName = &"auto_w_think"
const _META_CONTACTS: StringName = &"auto_w_contacts"
const EMPTY_DICT: Dictionary = {}
const EMPTY_ARR: Array = []
const _TACTICAL_NEEDS_FIRE := {
	"ap_gun_ballast": true,
	"ap_observer_line": true,
	"ap_tractor_warhead": true,
}
const _EXPANSION_NEEDS_FIRE := {
	"ap_flak_fan": true,
	"ap_anchor_pin": true,
	"ap_tracer_mark": true,
	"ap_mirror_fork": true,
	"ap_watch_posts": true,
	"ap_north_twin": true,
}
static var _clock_scale: float = -1.0
static var _clock_hz: int = -1
static var _cached_inv_div: float = 1.0
static var _cached_think_steps: int = 2
static var _cached_fire_window: float = INTERVAL
static var _sets_ready := false
static var _supported_set: Dictionary = {}
static var _maneuver_set: Dictionary = {}
static var _tactical_set: Dictionary = {}
static var _expansion_set: Dictionary = {}

static func _ensure_sets() -> void:
	if _sets_ready: return
	_sets_ready = true
	for k in Unit.PoolCards.ACTIVES: _supported_set[k] = true
	for k in SUPPORTED: _supported_set[k] = true
	for k in Expansion.SUPPORTED:
		_supported_set[k] = true
		_expansion_set[k] = true
	for k in Tactical.SUPPORTED:
		_supported_set[k] = true
		_tactical_set[k] = true
	for k in Maneuvers.SUPPORTED:
		_supported_set[k] = true
		_maneuver_set[k] = true
const HINTS := {
	"ap_bilge_repair":"生命低于 85% 时施放，移动不打断抢修。",
	"ap_wing_guard":"空中最近 3 秒受到攻击时施放。",
	"ap_smoke":"最近 3 秒受伤且生命低于 70% 时施放。",
	"ap_overdrive":"正在移动且距离当前目的地超过 5 格时施放。",
	"ap_focus_fire":"已有可攻击目标、武器对准且即将开火时施放。",
	"ap_tesla_chain":"即将开火，且主目标周围 2 格内还有可见地面敌人时施放。",
	"ap_shock_pulse":"范围内至少 2 名可见地面敌人；生命低于 40% 时，1 名即可。",
	"ap_twin":"主炮模式下，即将开始下一轮双炮攻击时施放。",
	"ap_slope":"停车且最近 3 秒遭到车首左右 60° 内敌人攻击时施放。",
	"ap_decoy":"最近 3 秒受伤且正在执行移动指令时施放，不自动撤退。",
	"reaper_split_fire":"保留主目标；生命至少 80%，或剩余血量至少为副目标的 2 倍时，向侧炮射界内低血量敌人分火。有效的手动副目标优先。",
}

static func preferences() -> Dictionary:
	var cfg := ConfigFile.new()
	var result := {}
	if cfg.load(PREFS) == OK and cfg.has_section("units"):
		for id in cfg.get_section_keys("units"):
			var value = cfg.get_value("units", id)
			if value is bool: result[id] = value
	return result

static func world_of(actor):
	return actor.battle if actor is Building else actor._battle_world()

static func type_id(actor) -> String:
	return actor.building_id if actor is Building else actor.unit_id

static func unlocked(actor) -> bool:
	if not is_instance_valid(actor) or actor.side != "ally" or not BattleRequest.extensions_enabled(): return false
	var world = world_of(actor)
	return world != null and world.production_technology.is_unlocked(TECH, actor.side)

static func card_id(actor) -> String:
	if actor is Building: return TESLA.card_id(actor) if TESLA.available(actor) else ""
	var ability: Ability = actor.ability_at(UnitSkillLayout.index(actor, 1))
	return ability.id if ability != null else ""

static func enabled(actor) -> bool:
	if not unlocked(actor) or not supported(card_id(actor)): return false
	return preference_enabled(actor, world_of(actor))

static func preference_enabled(actor, world) -> bool:
	var state = world.allied_state.get("auto_w_preferences")
	if state == null:
		state = BattleRequest.combat_context.get("auto_w_preferences", EMPTY_DICT)
	var d: Dictionary = state
	if d.is_empty(): return true
	var tid: String = actor.building_id if actor is Building else actor.unit_id
	return bool(d.get(tid, d.get(DEFAULT, true)))

static func set_group(world, actors: Array, value: bool) -> bool:
	var types := {}
	for actor in actors:
		if is_instance_valid(actor) and unlocked(actor) and supported(card_id(actor)): types[type_id(actor)] = value
	if types.is_empty(): return false
	var saved := preferences()
	saved.merge(types, true)
	var state: Dictionary = world.allied_state.get("auto_w_preferences", BattleRequest.combat_context.get("auto_w_preferences", {})).duplicate()
	state.merge(types, true)
	return _save(world,saved,state)

static func available(world) -> bool:
	return world!=null and BattleRequest.extensions_enabled() and world.production_technology.is_unlocked(TECH,"ally")

static func set_all(world,value:bool) -> bool:
	if not available(world):return false
	# Replace type overrides as well as the default, including unbuilt/future types.
	var state := {DEFAULT:value}
	return _save(world,state,state.duplicate())

static func _save(world,saved:Dictionary,state:Dictionary) -> bool:
	var cfg := ConfigFile.new()
	for id in saved: cfg.set_value("units", id, saved[id])
	if cfg.save(PREFS + ".tmp") != OK or DirAccess.rename_absolute(PREFS + ".tmp", PREFS) != OK:
		Events.emit_message("Auto W 开关未保存，请重试。")
		return false
	world.allied_state.auto_w_preferences = state
	return true

static func add_global_control(box:Control,hud) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.name="AutoWGlobalControls"
	row.hide()
	box.add_child(row)
	row.add_child(UiKit.make_label("Auto W",12,UiKit.COL_ACCENT_2))
	var silver := Ra3Skin.plate_from(Color("#bfc5cb"), Color("#e7eaed"), 3, 4, false)
	for value in [true,false]:
		var button:=UiKit.make_button("全开" if value else "全关",12)
		button.custom_minimum_size = Vector2(0, 26)
		button.name="AutoWAllOn" if value else "AutoWAllOff"
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		for slot in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(slot, silver)
		for slot in ["font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(slot, Color("#18212a"))
		button.tooltip_text="统一设置所有己方兵种，包括后续生产单位；之后仍可单独调整。只控制已支持 Auto 的 W，手动 W 与 Q/E 不受影响。"
		button.pressed.connect(func():
			if set_all(hud.battle,value):
				hud._rebuild_ability_bar()
				Events.emit_message("Auto W 已全开" if value else "Auto W 已全关")
			refresh_global_selection(row, hud.battle))
		row.add_child(button)
	return row

static func refresh_global_selection(row: HBoxContainer, world) -> void:
	var state: Dictionary = world.allied_state.get("auto_w_preferences", BattleRequest.combat_context.get("auto_w_preferences", {}))
	var default_on := bool(state.get(DEFAULT, true))
	var mixed := state.values().has(not default_on)
	var on: Button = row.get_node("AutoWAllOn")
	var off: Button = row.get_node("AutoWAllOff")
	on.set_pressed_no_signal(default_on and not mixed)
	off.set_pressed_no_signal(not default_on and not mixed)

static func add_control(box: Control, actor, w_button: Button, hud) -> void:
	if not unlocked(actor):return
	if not supported(card_id(actor)):
		if MANUAL_ONLY.has(card_id(actor)):
			w_button.tooltip_text += "\n" + str(MANUAL_ONLY[card_id(actor)])
		return
	var button := Button.new()
	button.flat = true
	button.set_meta("ra3_skip", true)
	button.toggle_mode = true
	button.set_pressed_no_signal(enabled(actor))
	button.focus_mode = Control.FOCUS_NONE
	for slot in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(slot, StyleBoxEmpty.new())
	button.custom_minimum_size = Vector2(12, 12)
	button.draw.connect(func():
		var center := Vector2(6, 6)
		var tint := Color("8ce3b6") if button.button_pressed else Color("c2c8cf")
		var fill := Color("244d39a8") if button.button_pressed else Color("22282f99")
		button.draw_circle(center, 5.5, fill, true, -1, true)
		button.draw_arc(center, 5.25, 0, TAU, 24, Color(tint, 0.75), 0.8, true)
		button.draw_string(ThemeDB.fallback_font, Vector2(0, 9), "A", HORIZONTAL_ALIGNMENT_CENTER, 12, 8, tint))
	button.size = button.custom_minimum_size
	button.name = "AutoWToggle"
	button.tooltip_text = ("Auto W 已开\n" if enabled(actor) else "Auto W 已关\n") + hint(card_id(actor)) + "\n按兵种记住 Auto W 开关；多选统一切换。仅自动释放当前 W，不改变 Q/E 或移动命令。也可右键 W 图标切换。"
	var toggle := func():
		if not is_instance_valid(actor): return
		var actors: Array = hud.battle.selected_units.duplicate()
		if actors.is_empty(): actors = [actor]
		if set_group(hud.battle, actors, not enabled(actor)):
			refresh_global_selection(hud.auto_w_controls, hud.battle)
			hud._rebuild_ability_bar()
	button.pressed.connect(toggle)
	w_button.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			w_button.accept_event()
			toggle.call())
	w_button.add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	button.offset_left = -12
	button.offset_right = 0
	button.offset_top = 0

static func record_hit(actor, damage: float, source) -> void:
	if _benchmark_suppressed or damage <= 0 or not unlocked(actor): return
	actor.special.auto_w_hit_left = 3.0
	actor.special.erase("auto_w_attacker")
	var attacker = source.shooter() if is_instance_valid(source) and source is Projectile else source
	if is_instance_valid(attacker) and (attacker is Unit or attacker is Building) and AlliedAbilities.alive(attacker) and not BattleRequest.friendly(attacker.side,actor.side): actor.special.auto_w_attacker = attacker

static func _sync_clock() -> void:
	var ts := Engine.time_scale
	var hz_i := Engine.physics_ticks_per_second
	if ts == _clock_scale and hz_i == _clock_hz:
		return
	_clock_scale = ts
	_clock_hz = hz_i
	var div := maxf(1.0, ts / BattleClock.NORMAL_SCALE)
	_cached_inv_div = 1.0 / div
	var hz := maxf(1.0, float(hz_i))
	var step_rule := maxf(0.0, ts) / hz
	if step_rule <= 0.0:
		_cached_think_steps = maxi(1, roundi(INTERVAL * hz))
		_cached_fire_window = INTERVAL
	else:
		var think_step := step_rule * _cached_inv_div
		_cached_think_steps = maxi(1, ceili(INTERVAL / maxf(0.0001, think_step)))
		_cached_fire_window = maxf(INTERVAL, _cached_think_steps * step_rule + 0.001)

static func think_divisor() -> float:
	_sync_clock()
	return 1.0 / _cached_inv_div

static func _think_steps() -> int:
	_sync_clock()
	return _cached_think_steps

static func firing_window() -> float:
	_sync_clock()
	return _cached_fire_window

static func _resolve_unit_w(u: Unit) -> int:
	var skills := u.skills
	var n := skills.size()
	if n == 0:
		return -1
	var cached_idx := u._auto_w_slot
	if cached_idx >= 0:
		if cached_idx < n and is_same(skills[cached_idx], u._auto_w_ab):
			return cached_idx
	elif cached_idx == -1:
		if n == u._auto_w_sig_len and u.special.has("academy_hero") == u._auto_w_sig_hero and is_same(skills[0], u._auto_w_ab):
			return -1
	var idx := UnitSkillLayout.index(u, 1)
	u._auto_w_slot = idx
	if idx >= 0 and idx < n:
		u._auto_w_ab = skills[idx]
	else:
		u._auto_w_ab = skills[0]
		u._auto_w_sig_len = n
		u._auto_w_sig_hero = u.special.has("academy_hero")
	return idx

static func tick(actor, delta: float) -> bool:
	if _benchmark_suppressed: return false
	var _call_log_scope = _COUNTERS.enter(29) if _COUNTERS.owner != 0 else null
	if actor is Unit:
		var u: Unit = actor
		var s: Dictionary = u.special
		if not s.is_empty() and s.has("auto_w_hit_left"):
			s.auto_w_hit_left = maxf(0.0, float(s.auto_w_hit_left) - delta)
		if not u._is_ally or not BattleRequest.extensions_enabled(): return false
		_sync_clock()
		var uid_i := u._cached_instance_id if u._cached_instance_id != 0 else u.get_instance_id()
		var left := float(u.get_meta(_META_THINK, float(uid_i % 15) / 60.0)) - delta * _cached_inv_div
		u.set_meta(_META_THINK, left if left > 0.0 else INTERVAL)
		if left > 0.0: return false
		if u.embarked_in == null and u.skills.is_empty(): return false
		return evaluate(u)
	if actor.special.has("auto_w_hit_left"):
		actor.special.auto_w_hit_left = maxf(0.0, float(actor.special.auto_w_hit_left) - delta)
	# evaluate() checks the live card, owner, tech and preference on the think tick.
	if actor.side != "ally" or not BattleRequest.extensions_enabled(): return false
	_sync_clock()
	var left_b := float(actor.get_meta(_META_THINK, float(actor.get_instance_id() % 15) / 60.0)) - delta * _cached_inv_div
	actor.set_meta(_META_THINK, left_b if left_b > 0.0 else INTERVAL)
	return evaluate(actor) if left_b <= 0.0 else false

static func _hostile_sides() -> Array[String]:
	var sides: Array[String] = []
	var ht := BattleRequest.house_teams
	if ht.is_empty():
		sides.append("enemy")
		return sides
	if not BattleRequest.friendly("enemy", "ally"):
		sides.append("enemy")
	for s_key in ht:
		var s := str(s_key)
		if s == "enemy" or s == "ally" or s == "neutral": continue
		if not BattleRequest.friendly(s, "ally"):
			sides.append(s)
	return sides

static func contact_cells(world) -> Dictionary:
	_sync_clock()
	var epoch := Engine.get_physics_frames() / _cached_think_steps
	var cache: Dictionary = world.get_meta(_META_CONTACTS, EMPTY_DICT)
	if cache.get("epoch", -1) != epoch:
		var cells := {}
		for hs in _hostile_sides():
			for target in world._units_for_side(hs):
				if not is_instance_valid(target): continue
				var u: Unit = target
				if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion(): continue
				if u.embarked_in != null or u.is_air_target(): continue
				var p: Vector2 = u.global_position
				var cell := (floori(p.x * INV_CELL) + _CELL_BIAS) * _CELL_STRIDE + (floori(p.y * INV_CELL) + _CELL_BIAS)
				var bucket = cells.get(cell)
				if bucket == null: cells[cell] = [u]
				else: bucket.append(u)
			for target in world._buildings_for_side(hs):
				if not is_instance_valid(target): continue
				var b: Building = target
				if b._dead or b.hp <= 0.0 or b.is_queued_for_deletion(): continue
				var p: Vector2 = b.global_position
				var cell := (floori(p.x * INV_CELL) + _CELL_BIAS) * _CELL_STRIDE + (floori(p.y * INV_CELL) + _CELL_BIAS)
				var bucket = cells.get(cell)
				if bucket == null: cells[cell] = [b]
				else: bucket.append(b)
		cache = {"epoch": epoch, "cells": cells}
		world.set_meta(_META_CONTACTS, cache)
	return cache.cells

static func contacts(actor, center: Vector2, radius: float, prepared_cells = null) -> Array:
	var world = world_of(actor)
	var cells: Dictionary = contact_cells(world) if prepared_cells == null else prepared_cells
	var result: Array = []
	if cells.is_empty(): return result
	var aside: String = actor.side
	var is_battle := world is Battle
	var obs_slot: int = actor._side_slot if is_battle else -1
	var vis_cells: PackedByteArray = (world.fog.visible_cells.get(aside, world._empty_bytes) if world.fog != null else world._empty_bytes) if is_battle else PackedByteArray()
	var r2 := radius * radius
	# Building foundation edges can be inside the query while their center is outside.
	var margin := radius + 256.0
	var low_x := floori((center.x - margin) * INV_CELL)
	var low_y := floori((center.y - margin) * INV_CELL)
	var high_x := floori((center.x + margin) * INV_CELL)
	var high_y := floori((center.y + margin) * INV_CELL)
	var cx := center.x
	var cy := center.y
	for x in range(low_x, high_x + 1):
		var row_key := (x + _CELL_BIAS) * _CELL_STRIDE + _CELL_BIAS
		for y in range(low_y, high_y + 1):
			var bucket = cells.get(row_key + y)
			if bucket == null: continue
			for target in bucket:
				if not is_instance_valid(target): continue
				if target is Unit:
					var u: Unit = target
					if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion(): continue
					if u._is_ally or u._is_neutral or u.embarked_in != null or u.is_air_target(): continue
					var up: Vector2 = u.global_position
					var dx := up.x - cx
					var dy := up.y - cy
					if dx * dx + dy * dy > r2: continue
					if (world.actor_visible_to_slot(obs_slot, aside, u, null, false, null, vis_cells) if is_battle else world.actor_visible_to(aside, u)): result.append(u)
				else:
					var b: Building = target
					if b._dead or b.hp <= 0.0 or b.is_queued_for_deletion(): continue
					if b._is_ally or b._is_neutral: continue
					if center.distance_squared_to(b.closest_footprint_point(center)) > r2: continue
					if (world.actor_visible_to_slot(obs_slot, aside, b, null, false, null, vis_cells) if is_battle else world.actor_visible_to(aside, b)): result.append(b)
	return result

static func has_ground_enemies(actor, center: Vector2, radius: float, needed: int, exclude = null, prepared_cells = null) -> bool:
	if needed <= 0: return true
	var world = world_of(actor)
	var cells: Dictionary = contact_cells(world) if prepared_cells == null else prepared_cells
	if cells.is_empty(): return false
	var aside: String = actor.side
	var is_battle := world is Battle
	var obs_slot: int = actor._side_slot if is_battle else -1
	var vis_cells: PackedByteArray = (world.fog.visible_cells.get(aside, world._empty_bytes) if world.fog != null else world._empty_bytes) if is_battle else PackedByteArray()
	var r2 := radius * radius
	var margin := radius + 256.0
	var low_x := floori((center.x - margin) * INV_CELL)
	var low_y := floori((center.y - margin) * INV_CELL)
	var high_x := floori((center.x + margin) * INV_CELL)
	var high_y := floori((center.y + margin) * INV_CELL)
	var cx := center.x
	var cy := center.y
	var found := 0
	for x in range(low_x, high_x + 1):
		var row_key := (x + _CELL_BIAS) * _CELL_STRIDE + _CELL_BIAS
		for y in range(low_y, high_y + 1):
			var bucket = cells.get(row_key + y)
			if bucket == null: continue
			for target in bucket:
				if exclude != null and is_same(target, exclude): continue
				if not is_instance_valid(target): continue
				if target is Unit:
					var u: Unit = target
					if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion(): continue
					if u._is_ally or u._is_neutral or u.embarked_in != null or u.is_air_target(): continue
					var up: Vector2 = u.global_position
					var dx := up.x - cx
					var dy := up.y - cy
					if dx * dx + dy * dy > r2: continue
					if (world.actor_visible_to_slot(obs_slot, aside, u, null, false, null, vis_cells) if is_battle else world.actor_visible_to(aside, u)):
						found += 1
						if found >= needed: return true
				else:
					var b: Building = target
					if b._dead or b.hp <= 0.0 or b.is_queued_for_deletion(): continue
					if b._is_ally or b._is_neutral: continue
					if center.distance_squared_to(b.closest_footprint_point(center)) > r2: continue
					if (world.actor_visible_to_slot(obs_slot, aside, b, null, false, null, vis_cells) if is_battle else world.actor_visible_to(aside, b)):
						found += 1
						if found >= needed: return true
	return false

static func firing_soon(unit) -> bool:
	var target = unit.attack_target
	if target == null: return false
	if unit.fire_stance == "none" and not unit.attack_ordered: return false
	_sync_clock()
	var window := _cached_fire_window
	if unit.unit_id == "R3APOC":
		var mount: Dictionary = unit.special.get("soviet_mounts", EMPTY_DICT).get("R3APOC", EMPTY_DICT)
		if unit.special.get("soviet_mode", false) or float(mount.get("left", 0.0)) > window or int(mount.get("used", 0)) != 0:
			return false
	elif unit._burst_left != 0 or unit._cd_timer > window:
		return false
	if not AlliedAbilities.alive(target) or BattleRequest.friendly(target.side, unit.side): return false
	var world = unit._battle_world()
	if not (world.actor_visible_to_slot(unit._side_slot, unit.side, target) if world is Battle else world.actor_visible_to(unit.side, target)): return false
	return unit._weapon_target_valid(target) and unit._weapon_aligned(target) and unit.logistics.can_start_volley()

static func evaluate(actor) -> bool:
	if _benchmark_suppressed: return false
	var _call_log_scope = _COUNTERS.enter(30) if _COUNTERS.owner != 0 else null
	if not is_instance_valid(actor): return false
	var is_building := actor is Building
	if not is_building:
		if not (actor is Unit): return false
		var u: Unit = actor
		# Cargo cannot cast W. Keep the think/hit clocks in tick(), but reject this
		# state before resolving equipped cards, technology and preferences.
		if u.embarked_in != null:
			if _COUNTERS.owner != 0: _COUNTERS.iterations(79,1)
			return false
		if not u._is_ally or not BattleRequest.extensions_enabled(): return false
		if u._dead or u.hp <= 0.0 or u.is_queued_for_deletion(): return false
		if u.skills.is_empty(): return false
		var index := _resolve_unit_w(u)
		if index < 0: return false
		var ability: Ability = u.skills[index]
		if ability == null or ability.active_left > 0.0 or ability.cd_left > 0.0: return false
		if u._stun_timer > 0.0 or u.repairing: return false
		var id := ability.id
		if not _sets_ready: _ensure_sets()
		if not _supported_set.has(id): return false
		var world = u._battle_world()
		if world == null: return false
		var ally_nodes = world.production_technology.unlocked.get("ally")
		if ally_nodes == null or not ally_nodes.has(TECH): return false
		if world.paused or world.ended or world.cast_slot >= 0 or not world.command_mode.is_empty(): return false
		if not preference_enabled(u, world): return false
		if world.get_tree().paused: return false
		if not AlliedAbilities._frozen_candidates.is_empty() and id != "ap_chrono_return" and AlliedAbilities.frozen(u): return false
		if u._has_powered_by and not u.power_disabled_reason().is_empty(): return false
		var s: Dictionary = u.special
		if not s.is_empty():
			if s.has("hero_wreck") or s.has("walker_jump") or s.has("para_height") or s.get("gm_stationary", false): return false
		if not u.ability_ready(index): return false
		if id == "ap_convoy_press": return preload("res://scripts/units/convoy_cards.gd").automatic(u, ability)
		if Unit.PoolCards.ACTIVES.has(id): return Unit.PoolCards.automatic(u, ability, index)
		var hurt := not s.is_empty() and float(s.get("auto_w_hit_left", 0.0)) > 0.0
		if _maneuver_set.has(id):
			var visible_contacts: Array = contacts(u, u.position, preload("res://scripts/rules/progression_parameters.gd").number("mechanic/faction", "buoy_range")) if id == "ap_buoy" and not s.has("buoy_left") else EMPTY_ARR
			return Maneuvers.evaluate(u, index, hurt, visible_contacts)
		if _tactical_set.has(id):
			return Tactical.evaluate(u, index, firing_soon(u) if _TACTICAL_NEEDS_FIRE.has(id) else false)
		if _expansion_set.has(id):
			# Preserve first-query bucket membership within the epoch, even when
			# this card does not need to traverse the snapshot itself.
			return Expansion.evaluate(u, index, hurt, firing_soon(u) if _EXPANSION_NEEDS_FIRE.has(id) else false, contact_cells(world))
		var trigger := false
		match id:
			"ap_bilge_repair": trigger = u.hp < u.max_hp * 0.85
			"ap_wing_guard": trigger = hurt and u.is_air_target()
			"ap_smoke": trigger = hurt and u.hp < u.max_hp * 0.7
			"ap_overdrive": trigger = u.has_move_order and u._moving() and u.global_position.distance_squared_to(u.move_target) > (5.0 * Ra2Damage.PX_PER_CELL) * (5.0 * Ra2Damage.PX_PER_CELL)
			"ap_focus_fire", "ap_twin": trigger = firing_soon(u)
			"ap_tesla_chain":
				if firing_soon(u):
					trigger = has_ground_enemies(u, u.attack_target.global_position, 2.0 * Ra2Damage.PX_PER_CELL, 1, u.attack_target)
			"ap_shock_pulse":
				if u.fire_stance == "none" and not u.attack_ordered: return false
				trigger = has_ground_enemies(u, u.global_position, ability.radius, 1 if u.hp < u.max_hp * 0.4 else 2)
			"ap_slope":
				if hurt and not u._moving():
					var attacker = s.get("auto_w_attacker")
					if AlliedAbilities.alive(attacker) and (world.actor_visible_to_slot(u._side_slot, u.side, attacker) if world is Battle else world.actor_visible_to(u.side, attacker)):
						trigger = absf(angle_difference(u.hull_angle, u.global_position.angle_to_point(attacker.global_position))) <= PI / 3.0
			"ap_decoy": trigger = hurt and u.has_move_order and u._moving() and not s.has("echo_cloaked") and not s.has("decoy_origin")
			"reaper_split_fire":
				if not SPLIT.engaged(u) or SPLIT.secondary(u) != null: return false
				var best = null
				var radius := float(SPLIT.Pose.definitions.rounds.grenade.max_range) * 1.5 + float(s.get("hero_range_aura", 0))
				for target in contacts(u, u.global_position, radius):
					if not SPLIT.valid_enemy(u, target) or SPLIT.choose_side(u, target) < 0: continue
					if u.hp < u.max_hp * 0.8 and u.hp < target.hp * 2: continue
					if best == null or target.hp < best.hp or (target.hp == best.hp and target.get_instance_id() < best.get_instance_id()): best = target
				return SPLIT.assign(u, best) if best != null else false
		return u.use_ability(index) if trigger else false
	var b: Building = actor
	if not b._is_ally or not BattleRequest.extensions_enabled(): return false
	if b._dead or b.hp <= 0.0 or b.is_queued_for_deletion(): return false
	var tp = b.special.get(TESLA.STATE)
	if tp == null or float(tp.left) > 0.0: return false
	var id := str(tp.get("id", TESLA.ID))
	if not _sets_ready: _ensure_sets()
	if not _supported_set.has(id): return false
	var bworld = b.battle
	if bworld == null: return false
	var b_ally_nodes = bworld.production_technology.unlocked.get("ally")
	if b_ally_nodes == null or not b_ally_nodes.has(TECH): return false
	if bworld.paused or bworld.ended or bworld.cast_slot >= 0 or not bworld.command_mode.is_empty(): return false
	if not preference_enabled(b, bworld): return false
	if bworld.get_tree().paused: return false
	if not AlliedAbilities._frozen_candidates.is_empty() and id != "ap_chrono_return" and AlliedAbilities.frozen(b): return false
	if not b.is_operational(): return false
	if id == "ap_focus_fire":
		_sync_clock()
		var window := _cached_fire_window
		if b.data.has("garrison_weapons"):
			for occupant in b.special.get("occupants", EMPTY_ARR):
				if AlliedAbilities.alive(occupant) and occupant._cd_timer <= window and AlliedAbilities.alive(occupant.attack_target) and preload("res://scripts/units/civilian_orders.gd").order_block_reason(b, occupant.attack_target).is_empty(): return TESLA.use(b)
			return false
		return TESLA.use(b) if b._cd <= window and b._valid_weapon_target(b.attack_target) and (b._turret_turn_speed <= 0 or b._turret_art.aligned(b.attack_target.global_position - b.global_position)) else false
	return TESLA.use(b) if has_ground_enemies(b, b.global_position, 275.0, 1 if b.hp < b.max_hp * 0.4 else 2) else false

static func supported(id:String) -> bool:
	if not _sets_ready: _ensure_sets()
	return _supported_set.has(id)

static func hint(id:String) -> String:
	if id in Unit.PoolCards.ACTIVES: return Unit.PoolCards.ACTIVES[id]
	return str(HINTS.get(id,Expansion.HINTS.get(id,Tactical.HINTS.get(id,Maneuvers.HINTS.get(id,MANUAL_ONLY.get(id,""))))))
