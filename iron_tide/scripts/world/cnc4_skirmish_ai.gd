extends Node
## 独立《命令与征服 4：泰伯利亚黄昏》GDI 遭遇战 AI（与 RA2/YR 及 RA3 AI 彻底分离）。
## 规则数据源自 data/cnc4/skirmish_ai.json（提炼自 EA 官方 Tiberian Twilight/Xml/SkirmishAI）。

const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
const BaseAccess = preload("res://scripts/world/ai_base_access.gd")
const Brutal = preload("res://scripts/world/brutal_three.gd")
const Assembly = preload("res://scripts/world/skirmish_assembly.gd")
const Operations = preload("res://scripts/world/skirmish_operations.gd")
const Tactics = preload("res://scripts/world/skirmish_tactics.gd")
const ClassSwitch = preload("res://scripts/world/gdi_ai_class.gd")

const CONFIG_PATH := "res://data/cnc4/skirmish_ai.json"
const LARGE_DECISION_INTERVAL := 0.5
const DEFENSIVE_SUPPORT_POWERS := [
	"SpecialPower_GDI_RepairZone",
	"SpecialPower_GDI_PersonalShields",
	"SpecialPower_GDI_MirrorCoat",
	"SpecialPower_GDI_RapidFire"
]

static var _cfg_cache: Dictionary = {}
static var _ring_offsets := PackedVector2Array()

var house_id := "enemy"
var battle: Battle
var difficulty := 1
var enemy_base := "gdi"
var tuning: Dictionary = {}
var base_center: Vector2 = Vector2.ZERO
var rally: Vector2 = Vector2.ZERO
var homes: Dictionary = {}
var a_spawned := 0
var a_attacks := 0
var brutal_elapsed := 0.0
var _train_t := 2.0
var _refill_t := 0.5
var _attack_t := 35.0
var _army: Array = []
var _rng := RandomNumberGenerator.new()
var _unit_pool: Array[String] = []
var _miss_sfx := false
var _site_candidates: Dictionary = {}
var _decision_elapsed := 0.0
var _decision_wall := 0.0
var _decision_phase_set := false

var ai_state: Dictionary:
	get: return battle.ai_decisions(house_id)

var funds: float:
	get: return battle.funds_for(house_id) if is_instance_valid(battle) else 0.0

static func config() -> Dictionary:
	if _cfg_cache.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
		if parsed is Dictionary:
			_cfg_cache = parsed
	return _cfg_cache

static func profile(diff: int) -> Dictionary:
	var cfg := config()
	var diffs: Dictionary = cfg.get("difficulties", {})
	var key := str(clampi(diff, 0, 3))
	return diffs.get(key, diffs.get("1", {}))

static func income_multiplier(diff: int, tech_tier := 1) -> float:
	var prof := profile(diff)
	var by_tier: Dictionary = prof.get("resource_mult_by_tier", {})
	var mult := float(by_tier.get(str(clampi(tech_tier, 1, 3)), 1.0))
	if diff == 6:
		mult *= 1.5
	return mult

static func starting_funds_multiplier(diff: int) -> float:
	return float(profile(diff).get("starting_funds_mult", 1.0))

static func build_speed_multiplier(diff: int, tech_tier := 1) -> float:
	var prof := profile(diff)
	var by_tier: Dictionary = prof.get("build_time_mult_by_tier", {})
	var time_mult := maxf(0.25, float(by_tier.get(str(clampi(tech_tier, 1, 3)), 1.0)))
	return 1.0 / time_mult

static func mining_expansion_delay(diff: int) -> float:
	return float(profile(diff).get("mining_expansion_delay", 28.0))

static func can_switch_class(diff: int) -> bool:
	return bool(profile(diff).get("allow_class_switch", false))

static func can_research_tier(ai, target_tier: int) -> bool:
	var diff := int(ai.difficulty) if ai != null else 1
	var prof := profile(diff)
	var times: Dictionary = prof.get("tech_min_times", {})
	var req := float(times.get(str(target_tier), 0.0))
	if req <= 0.0:
		return true
	var elapsed := float(ai.ai_state.get("cnc4_elapsed", 0.0)) if ai != null else 0.0
	return elapsed >= req

static func can_collect_crystals(ai) -> bool:
	var diff := int(ai.difficulty) if ai != null else 1
	return bool(profile(diff).get("micro", {}).get("collect_crystals", true))

static func _side_difficulty(world, side: String) -> int:
	if world != null:
		if world.house_controllers.has(side) and is_instance_valid(world.house_controllers[side]):
			return int(world.house_controllers[side].difficulty)
		if side == "enemy" and is_instance_valid(world.skirmish_ai):
			return int(world.skirmish_ai.difficulty)
	return BattleRequest.house_difficulty(side)

static func unit_ability_delay_range(world, side: String) -> Vector2:
	var diff := _side_difficulty(world, side)
	var micro: Dictionary = profile(diff).get("micro", {})
	if not bool(micro.get("use_special_powers", false)):
		return Vector2(-1.0, -1.0)
	return Vector2(float(micro.get("power_delay_min", 0.45)), float(micro.get("power_delay_max", 0.85)))

static func support_power_allowed(world, side: String, power_id: String) -> bool:
	if preload("res://scripts/units/auto_w.gd").benchmark_suppressed():
		return false
	var diff := _side_difficulty(world, side)
	var mode := str(profile(diff).get("micro", {}).get("support_powers_mode", "none"))
	if mode == "none":
		return false
	if mode == "defensive":
		return power_id in DEFENSIVE_SUPPORT_POWERS
	return true

static func _get_ring_offsets() -> PackedVector2Array:
	if _ring_offsets.is_empty():
		var arr := PackedVector2Array()
		for ring in range(1, 7):
			for i in 12:
				arr.append(Vector2.RIGHT.rotated(TAU * i / 12.0) * ring * 75.0)
		_ring_offsets = arr
	return _ring_offsets

func _exit_tree() -> void:
	if is_instance_valid(battle) and battle.ai_strategy_budget != null:
		battle.ai_strategy_budget.forget(house_id)

func _is_multi_house() -> bool:
	return not BattleRequest.house_teams.is_empty()

func uses_yr_strategy() -> bool:
	return false

func allows_building_repair() -> bool:
	return bool(profile(difficulty).get("repair_buildings", false))

func allows_superweapons() -> bool:
	return str(profile(difficulty).get("micro", {}).get("support_powers_mode", "none")) == "full"

func objective() -> Vector2:
	if not homes.is_empty():
		var nearest := INF
		var goal := base_center
		for side in homes:
			if BattleRequest.friendly(house_id, side) or not battle.has_surviving_assets(side):
				continue
			var d := base_center.distance_squared_to(homes[side])
			if d < nearest:
				nearest = d
				goal = homes[side]
		return goal
	return battle._player_target()

func setup(p_battle, p_diff: int, p_enemy_base: String = "gdi", home := Vector2.INF) -> void:
	battle = p_battle
	difficulty = clampi(p_diff, 0, GameData.DIFFICULTY_NAMES.size() - 1)
	enemy_base = "gdi" if p_enemy_base.is_empty() else p_enemy_base
	tuning = profile(difficulty).duplicate(true)
	_rng.randomize()
	base_center = home if home.is_finite() else battle.enemy_base_center
	rally = base_center + Vector2(0.0, battle.map_size * 0.075)
	_train_t = float(tuning.get("decision_interval", 2.0))
	_refill_t = 0.5
	var wave_cfg: Dictionary = tuning.get("wave", {})
	_attack_t = float(wave_cfg.get("cooldown", 32.0))
	_build_unit_pool()
	var st := ai_state
	if not st.has("cnc4_elapsed"):
		st["cnc4_elapsed"] = 0.0
	if not st.has("cnc4_open_idx"):
		st["cnc4_open_idx"] = 0
	if not st.has("cnc4_build_delay"):
		st["cnc4_build_delay"] = 0.0
	if not st.has("cnc4_wave_cd"):
		st["cnc4_wave_cd"] = float(wave_cfg.get("cooldown", 32.0)) * 0.7

func on_snapshot_restored() -> void:
	tuning = profile(difficulty).duplicate(true)
	_build_unit_pool()

func _build_unit_pool() -> void:
	_unit_pool.clear()
	for id: String in GameData.unit_index:
		var unit := GameData.get_unit(id)
		if unit.get("faction") == "gdi" and not str(unit.get("built_at", "")).is_empty() \
				and GameData.ai_product_allowed(id) and GameData.unit_in_production_catalog(id) \
				and battle.country_block_reason(id, house_id).is_empty():
			_unit_pool.append(id)

func _count_buildings() -> int:
	var n := 0
	for b in battle._buildings_for_side(house_id):
		if is_instance_valid(b) and not b._dead and b.hp > 0.0 and not b.is_queued_for_deletion() and b.side == house_id:
			n += 1
	return n

func _process(delta: float) -> void:
	if battle == null or not is_instance_valid(battle) or battle.ended or battle.paused or get_tree().paused:
		return
	if battle.path_service == null:
		return
	if _is_multi_house():
		_decision_elapsed += delta
		_decision_wall += BattleClock.control_delta(delta)
		if not _decision_phase_set and battle.units.size() >= 128:
			var keys: Array = BattleRequest.house_teams.keys()
			var ai_total := maxi(1, keys.size() - 1)
			var seat := maxi(0, keys.find(house_id) - 1)
			_decision_wall += LARGE_DECISION_INTERVAL * float(seat % ai_total) / float(ai_total)
			_decision_phase_set = true
		var interval := LARGE_DECISION_INTERVAL if battle.units.size() >= 128 else 1.0 / 15.0
		if _decision_wall < interval:
			return
		delta = _decision_elapsed
		_decision_elapsed = 0.0
		_decision_wall = fmod(_decision_wall, interval)
	else:
		if _count_buildings() <= 0 and not battle.has_base_assets(house_id):
			return
	battle.ai_prerequisite_scan = true
	run_decisions(delta)
	battle.ai_prerequisite_scan = false
	battle.clear_ai_decision_cache()

func run_decisions(delta: float, _nbuild: int = 0) -> void:
	var _call_log_scope = _COUNTERS.enter(19) if _COUNTERS.owner != 0 else null
	var prof := profile(difficulty)
	var st := ai_state
	if _is_multi_house():
		_army = st.get_or_add("army", [])
	st["cnc4_elapsed"] = float(st.get("cnc4_elapsed", 0.0)) + delta
	st["cnc4_build_delay"] = maxf(0.0, float(st.get("cnc4_build_delay", 0.0)) - delta)
	BaseAccess.tick(self, delta)
	if _is_multi_house():
		advance_construction(delta)
	Cnc4Progression.Mining.ai_tick(self, delta)
	if can_switch_class(difficulty):
		ClassSwitch.tick(self, delta)
	if difficulty == 6:
		Brutal.tick(self, delta)
	_army = _army.filter(func(u): return Tactics.fighter(battle, u, house_id))
	if _is_multi_house():
		st["army"] = _army

	var micro_cfg: Dictionary = prof.get("micro", {})
	if bool(micro_cfg.get("refill_fast", false)):
		_refill_t -= delta
		if _refill_t <= 0.0:
			_refill_t = 0.35
			_refill_idle_crawler()

	_train_t -= delta
	if _train_t <= 0.0:
		if _is_multi_house() and not battle.ai_strategy_budget.claim(house_id, Engine.get_process_frames()):
			return
		var dec_iv := float(prof.get("decision_interval", 2.0))
		_train_t = dec_iv * _rng.randf_range(0.85, 1.15)
		if not battle.has_surviving_assets(house_id):
			return
		battle.update_ai_strength(house_id, battle.ai_living_count(house_id))
		var buildings := _own_buildings()
		var units := _own_units()
		_manage_base(st, buildings, units)
		_tick_pullback_injured(units, prof)

	var wave_cd := float(st.get("cnc4_wave_cd", _attack_t)) - delta
	st["cnc4_wave_cd"] = wave_cd
	_attack_t = wave_cd
	if wave_cd <= 0.0:
		_launch_cnc4_wave(prof)

func _own_buildings() -> Array:
	var out: Array = []
	for item in battle._buildings_for_side(house_id):
		var b: Building = item
		if is_instance_valid(b) and not b.is_queued_for_deletion() and b.hp > 0.0 and not b._dead and b.side == house_id:
			out.append(b)
	return out

func _own_units() -> Array:
	var out: Array = []
	for item in battle._units_for_side(house_id):
		var u: Unit = item
		if is_instance_valid(u) and not u.is_queued_for_deletion() and u.hp > 0.0 and not u._dead and u.side == house_id and u.embarked_in == null:
			out.append(u)
	return out

func _crawler_class_key(crawler_bid: String) -> String:
	if crawler_bid == "C4GDI_CRAWLER_DEF":
		return "defense"
	if crawler_bid == "C4GDI_CRAWLER_SUP":
		return "support"
	return "offense"

func _manage_base(state: Dictionary, buildings: Array, units: Array) -> void:
	var prof := profile(difficulty)
	if _is_multi_house():
		place_ready_construction(buildings)
	if Cnc4Progression.find_crawler(battle, house_id) is Unit:
		_recover_base()
		return
	if bool(prof.get("repair_buildings", false)):
		_repair_damaged_buildings(buildings)

	var next := {}
	if _is_multi_house():
		if not construction_pending("building"):
			var mine := Cnc4Progression.Mining.plan(self)
			if mine.is_finite():
				next = GameData.get_building(Cnc4Progression.Mining.STATION)
				if funds - Tactics.committed(battle, house_id) >= float(next.cost):
					queue_construction(next, mine)
					next = {}
		if next.is_empty():
			next = next_defense_structure(buildings, prof)
			if not next.is_empty() and funds - Tactics.committed(battle, house_id) >= float(next.cost):
				var point := building_site(next)
				if point.is_finite():
					queue_construction(next, point)
					next = {}
	else:
		Cnc4Progression.Mining.single_build(self)
		_single_defense_build(buildings, prof)

	state["reserve"] = float(next.get("cost", 0.0))
	train_army(buildings, units, next, 0.0)
	_recruit_idle(6)
	_defend_base()
	Operations.tick(self)

func _repair_damaged_buildings(buildings: Array) -> void:
	if funds < 250.0:
		return
	for b in buildings:
		if b.under_construction or b.repairing:
			continue
		if b.hp < b.max_hp * 0.85:
			b.set_repairing(true)

func _single_defense_build(buildings: Array, prof: Dictionary) -> void:
	for id in battle.enemy_struct_ready.keys():
		var sid := str(id)
		if sid == Cnc4Progression.Mining.STATION:
			continue
		var pt := Operations.build_spot(self, sid)
		if pt.is_finite():
			battle.deliver_ready_structure(sid, house_id, pt)
	if not battle.structure_jobs("defense", house_id).is_empty() or battle.structure_ready_count("defense", house_id) > 0:
		return
	var next := next_defense_structure(buildings, prof)
	if not next.is_empty() and funds - Tactics.committed(battle, house_id) >= float(next.get("cost", 0.0)):
		battle.request_structure(str(next.id), house_id)

func next_defense_structure(buildings: Array, prof: Dictionary) -> Dictionary:
	if _is_multi_house() and construction_pending("defense"):
		return {}
	var owned_g: Array = battle.owned_building_ids(house_id)
	if not owned_g.has("C4GDI_CRAWLER_DEF"):
		return {}
	var gdi_tier := Cnc4Progression.tech_tier(battle, house_id)
	var allow_t3 := bool(prof.get("allow_t3_defenses", true))
	var pwr: Dictionary = battle._side_power(house_id)
	var free_p: float = pwr.produced - pwr.drain
	var plan: Array = config().get("classes", {}).get("defense", {}).get("defense_plan", [])
	for row in plan:
		var bid := str(row.get("id", ""))
		var req_t := int(row.get("tier", 1))
		if req_t >= 3 and not allow_t3:
			continue
		var lim := int(row.get("easy_limit", row.get("limit", 1))) if difficulty == 0 else int(row.get("limit", 1))
		if lim <= 0 or gdi_tier < req_t or free_p < float(row.get("power", 35.0)):
			continue
		var cnt := 0
		for b in buildings:
			if b.building_id == bid:
				cnt += 1
		if cnt < lim:
			var bdata := GameData.get_building(bid)
			if not bdata.is_empty():
				return bdata
	return {}

func _roll_build_delay(prof: Dictionary) -> float:
	var rng_arr: Array = prof.get("build_delay_range", [0.0, 0.0])
	if rng_arr.size() < 2:
		return 0.0
	var lo := float(rng_arr[0])
	var hi := float(rng_arr[1])
	if hi <= 0.0:
		return 0.0
	return _rng.randf_range(lo, hi)

func train_army(buildings: Array, units: Array, next: Dictionary, _defense_reserve := 0.0) -> void:
	if battle.ai_population_full(house_id):
		return
	if ai_state.get("gdi_wait_queue", false):
		return
	var prof := profile(difficulty)
	if float(ai_state.get("cnc4_build_delay", 0.0)) > 0.0:
		return

	var avail_g: float = funds - Tactics.committed(battle, house_id) - float(next.get("cost", 0.0))
	if avail_g <= 0.0:
		return
	var gdi_tier := Cnc4Progression.tech_tier(battle, house_id)
	var mode := str(prof.get("unit_selection", "counter"))
	var easy_caps: Dictionary = config().get("easy_unit_caps", {})
	var opponents := Tactics.visible_opponents(battle, house_id)
	var counts := {}
	for u in units:
		counts[u.unit_id] = int(counts.get(u.unit_id, 0)) + 1
	for b in buildings:
		for uid in b.production:
			counts[uid] = int(counts.get(uid, 0)) + 1

	var elapsed := float(ai_state.get("cnc4_elapsed", 0.0))
	var classes_cfg: Dictionary = config().get("classes", {})
	var open_tier := str(prof.get("opening_tier", "medium"))
	var matchups := {}

	for b in buildings:
		if not (b.building_id in Battle.GDI_CRAWLER_BUILDINGS) or not b.is_operational() or b.under_construction:
			continue
		if not b.production.is_empty():
			continue
		var cls_key := _crawler_class_key(b.building_id)
		var cls_cfg: Dictionary = classes_cfg.get(cls_key, {})

		# Execute original GDIOpeningMoves before normal build state.
		var openings: Array = cls_cfg.get("openings", {}).get(open_tier, [])
		var open_idx := int(ai_state.get("cnc4_open_idx", 0))
		if open_idx < openings.size():
			var step: Dictionary = openings[open_idx]
			if elapsed < float(step.get("time", 0.0)):
				return
			var o_uid := str(step.get("unit", ""))
			var o_data := GameData.get_unit(o_uid)
			var o_price: float = battle.production_price(o_data, house_id) if not o_data.is_empty() else 0.0
			if o_price > 0.0 and avail_g >= o_price and b.can_queue(o_uid) and b.enqueue(o_uid):
				ai_state["cnc4_open_idx"] = open_idx + 1
				ai_state["cnc4_build_delay"] = _roll_build_delay(prof)
				avail_g -= o_price
				continue
			if elapsed > float(step.get("time", 0.0)) + 20.0:
				ai_state["cnc4_open_idx"] = open_idx + 1
			else:
				return

		var pool: Array = []
		var pools_cfg: Dictionary = cls_cfg.get("pools", {})
		for t in range(1, gdi_tier + 1):
			for uid in pools_cfg.get(str(t), []):
				pool.append(str(uid))

		var candidates: Array = []
		for uid in pool:
			if not b.can_queue(uid):
				continue
			if mode == "worst_capped" and easy_caps.has(uid) and int(counts.get(uid, 0)) >= int(easy_caps[uid]):
				continue
			var ud := GameData.get_unit(uid)
			if ud.is_empty():
				continue
			var price: float = battle.production_price(ud, house_id)
			if price <= 0.0 or price > avail_g:
				continue
			candidates.append({"uid": uid, "data": ud, "price": price})

		if candidates.is_empty():
			continue

		var chosen: Dictionary = {}
		var unit_mods: Dictionary = cls_cfg.get("unit_modifiers", {})
		if mode == "worst_capped":
			# Original EASY: GDIOnlyTier*UnitsBuildState_Worst — prefer lower counter score / basic hulls.
			var worst_score := INF
			for cand in candidates:
				var uid: String = cand.uid
				var cnt := int(counts.get(uid, 0))
				var s := Tactics.production_score(uid, cand.data, opponents, cnt, matchups)
				s *= _rng.randf_range(0.7, 1.3)
				# Avoid spamming engineers exclusively even on Easy
				if uid == "C4GDI_ENGINEER":
					s += 50.0
				if s < worst_score:
					worst_score = s
					chosen = cand
		elif mode == "random":
			# Original MEDIUM: GDIOnlyTier*UnitsBuildState_Random
			chosen = candidates[_rng.randi() % candidates.size()]
		else:
			# Original HARD/BRUTAL: BEST_UNIT_EXPECTED + class unit modifiers
			var best_score := -INF
			for cand in candidates:
				var uid: String = cand.uid
				var cnt := int(counts.get(uid, 0))
				var s := Tactics.production_score(uid, cand.data, opponents, cnt, matchups)
				s *= float(unit_mods.get(uid, 1.0))
				if s > best_score:
					best_score = s
					chosen = cand

		if not chosen.is_empty() and b.enqueue(chosen.uid):
			ai_state["cnc4_build_delay"] = _roll_build_delay(prof)
			avail_g -= float(chosen.price)
			counts[chosen.uid] = int(counts.get(chosen.uid, 0)) + 1

func _refill_idle_crawler() -> void:
	if battle.ai_population_full(house_id):
		return
	train_army(_own_buildings(), _own_units(), {}, 0.0)

func _tick_pullback_injured(units: Array, prof: Dictionary) -> void:
	if not bool(prof.get("micro", {}).get("pullback_injured", false)):
		return
	for u in units:
		if u.is_air or u.repairing or u.unit_id in Cnc4Progression.CRAWLER_MCVS:
			continue
		if u.hp < u.max_hp * 0.35 and u.global_position.distance_to(base_center) > 420.0:
			if not u.special.get("cnc4_pullback", false):
				u.special["cnc4_pullback"] = true
				u.ai_order("move", base_center, false)
		elif u.special.get("cnc4_pullback", false) and u.hp >= u.max_hp * 0.72:
			u.special.erase("cnc4_pullback")

func _launch_cnc4_wave(prof: Dictionary) -> void:
	var wave_cfg: Dictionary = prof.get("wave", {})
	var min_u := int(wave_cfg.get("min_units", 7))
	var max_u := int(wave_cfg.get("max_units", 12))
	var guard_keep := int(wave_cfg.get("home_guard", 3))
	var cooldown := float(wave_cfg.get("cooldown", 32.0))

	var ready: Array = []
	for u in _own_units():
		if not Tactics.fighter(battle, u, house_id) or u.repairing:
			continue
		if u.special.has("mine_pickup") or u.special.has("cnc4_crystal") or u.special.get("cnc4_pullback", false):
			continue
		if u.has_move_order and u.attack_move and not u.special.has("ai_defense_goal"):
			continue
		ready.append(u)

	if ready.size() < min_u + guard_keep:
		ai_state["cnc4_wave_cd"] = 6.0
		_attack_t = 6.0
		return

	ready.sort_custom(func(a, b): return a.position.distance_squared_to(base_center) < b.position.distance_squared_to(base_center))
	var attackers: Array = ready.slice(guard_keep, mini(guard_keep + max_u, ready.size()))
	if attackers.size() < min_u:
		ai_state["cnc4_wave_cd"] = 6.0
		_attack_t = 6.0
		return

	var tgt: Vector2 = Tactics.attack_position(self, attackers)
	for u in attackers:
		u.special.erase("ai_defense_goal")
		_army.erase(u)
	if difficulty == 6:
		Brutal.advance(self, attackers, tgt)
	else:
		Assembly.advance(self, attackers, tgt)
	var next_cd := cooldown * _rng.randf_range(0.85, 1.15)
	ai_state["cnc4_wave_cd"] = next_cd
	_attack_t = next_cd
	a_attacks += 1
	if attackers.size() > 0 and battle.fog == null:
		Events.emit_message("敌军发起进攻（%d 台）" % attackers.size(), Color(1.0, 0.55, 0.42))

func _recruit_idle(max_orders := -1) -> void:
	for u in _own_units():
		if not Tactics.fighter(battle, u, house_id) or u.repairing or u.special.has("action"):
			continue
		if u.special.has("mine_pickup") or u.special.has("cnc4_crystal") or u.special.get("cnc4_pullback", false):
			continue
		if u.logistics.ammo_max > 0:
			continue
		var reassign: bool = _army.has(u) and Assembly.needs_new_slot(self, u)
		if not reassign and (u.has_move_order or (_army.has(u) and Assembly.ready(u, rally))):
			continue
		if not _army.has(u):
			_army.append(u)
		u.cancel_stance()
		Assembly.assemble(self, u)
		if max_orders > 0:
			max_orders -= 1
			if max_orders == 0:
				break

func _defend_base() -> bool:
	if difficulty == 6 and ai_state.has("brutal_alarm"):
		return true
	var threat = Tactics.base_threat(self)
	if threat == null:
		return false
	var responders: Array = []
	for u in _army:
		if not Tactics.fighter(battle, u, house_id) or not u.attack_domain_valid(threat):
			continue
		var previous: Vector2 = u.special.get("ai_defense_goal", Vector2.INF)
		if not u.attack_move or previous.distance_to(threat.position) > 100.0:
			u.special.ai_defense_goal = threat.position
			responders.append(u)
	if not responders.is_empty():
		Assembly.advance(self, responders, threat.position)
	return not responders.is_empty()

func _recover_base() -> void:
	for unit in _own_units():
		if unit.deploy_building_id().is_empty():
			continue
		if battle.construction_deploy_check(unit).ok:
			battle.deploy_construction_vehicle(unit)
			return
		if unit.has_move_order and battle.construction_deploy_check(unit, unit.move_target).ok:
			return
		for distance in [160.0, 240.0, 320.0, 480.0]:
			for direction in 16:
				var pos: Vector2 = battle.snap_build_pos(unit.global_position + Vector2.RIGHT.rotated(TAU * direction / 16.0) * distance)
				if not battle.construction_deploy_check(unit, pos).ok:
					continue
				unit.ai_order("move", pos, false)
				return
		return

func queue_construction(data: Dictionary, point: Vector2) -> void:
	var jobs: Array = ai_state.get_or_add("construction_jobs", [])
	jobs.append({"id": data.id, "site": point, "cost": data.cost, "time": GameData.ra2_build_time(data), "paid": 0.0, "elapsed": 0.0})

func construction_pending(category: String) -> bool:
	for job in ai_state.get("construction_jobs", []):
		if battle.structure_category(job.id) == category:
			return true
	return false

func advance_construction(delta: float) -> void:
	if not _is_multi_house():
		battle._tick_structure_jobs(delta, battle.enemy_struct_queue, battle.enemy_struct_ready, house_id, "building")
		battle._tick_structure_jobs(delta, battle.enemy_struct_queue, battle.enemy_struct_ready, house_id, "defense")
		return
	for job in ai_state.get("construction_jobs", []):
		if job.get("ready", false):
			continue
		var ready := {}
		battle._tick_structure_jobs(delta, [job], ready, house_id)
		if ready.has(job.id):
			job.ready = true

func place_ready_construction(buildings: Array) -> void:
	if not _is_multi_house():
		Cnc4Progression.Mining.single_build(self)
		_single_defense_build(buildings, profile(difficulty))
		return
	var jobs: Array = ai_state.get("construction_jobs", [])
	if jobs.is_empty():
		return
	for job in jobs.duplicate():
		if not job.get("ready", false):
			continue
		var data := GameData.get_building(job.id)
		var point: Vector2 = job.site
		if job.id == Cnc4Progression.Mining.STATION:
			if not battle.build_spot_ok(point, data, true, house_id).ok:
				point = Cnc4Progression.Mining.expansion_site(self)
			if not point.is_finite():
				battle.credit_side(house_id, float(job.paid), true)
				jobs.erase(job)
				continue
		elif not Tactics.expansion_site_ok(battle, house_id, data, point):
			point = building_site(data)
		if not point.is_finite():
			continue
		var site = battle._place_building(job.id, house_id, point, true, true)
		if site != null:
			buildings.append(site)
			if job.id == Cnc4Progression.Mining.STATION:
				ai_state["mining_delay"] = mining_expansion_delay(difficulty)
			jobs.erase(job)

func building_site(data: Dictionary) -> Vector2:
	if not battle.limit_reason(data.id, house_id, true).is_empty():
		return Vector2.INF
	var region = preload("res://scripts/world/build_range_preview.gd")
	var zones: Array = battle.cached_placement_zones(data, house_id)
	var local: Rect2 = battle.cached_placement_aabb(data)
	if not zones.is_empty():
		var offsets := _get_ring_offsets()
		var map_sz: float = battle.map_size
		for oi in range(offsets.size()):
			var point: Vector2 = battle.snap_build_pos(base_center + offsets[oi])
			var rx0 := local.position.x + point.x
			var ry0 := local.position.y + point.y
			if rx0 < 0.0 or ry0 < 0.0 or rx0 + local.size.x > map_sz or ry0 + local.size.y > map_sz:
				continue
			if not region.zones_allow(Rect2(rx0, ry0, local.size.x, local.size.y), zones):
				continue
			if Tactics.expansion_site_ok(battle, house_id, data, point, "", true):
				return point
	var entry: Dictionary = _site_candidates.get(data.id, {})
	if entry.get("zones") != zones or entry.get("local") != local or entry.get("size") != battle.map_size:
		entry = {"zones": zones, "local": local, "size": battle.map_size, "sites": region.zone_coverage(battle, zones, local).keys()}
		if _site_candidates.size() >= 16:
			_site_candidates.clear()
		_site_candidates[data.id] = entry
	var sites: Array = entry.sites
	if not sites.is_empty():
		var start := int(ai_state.get("site_cursor", 0)) % sites.size()
		for offset in mini(32, sites.size()):
			var pt: Vector2 = Vector2(sites[(start + offset) % sites.size()]) * battle.BUILD_GRID
			if Tactics.expansion_site_ok(battle, house_id, data, pt, "", true):
				return pt
		ai_state["site_cursor"] = (start + 32) % sites.size()
	return Vector2.INF

func unit_produced(u) -> void:
	if _is_multi_house():
		_army = ai_state.get_or_add("army", [])
	if u.logistics.ammo_max > 0:
		u.ai_order("stop")
		a_spawned += 1
		return
	if not u.deploy_building_id().is_empty():
		u.ai_order("stop")
		return
	Assembly.assemble(self, u)
	_army.append(u)
	a_spawned += 1

# Compatibility wrappers for regression tests.
func _try_build() -> void:
	if Cnc4Progression.find_crawler(battle, house_id) is Unit:
		_recover_base()
		return
	if _is_multi_house():
		_manage_base(ai_state, _own_buildings(), _own_units())
	else:
		Cnc4Progression.Mining.single_build(self)
		_single_defense_build(_own_buildings(), profile(difficulty))

func _try_train(_construction_reserve := 0.0) -> void:
	train_army(_own_buildings(), _own_units(), {}, 0.0)

func stats() -> Dictionary:
	return {"spawned": a_spawned, "attacks": a_attacks, "pool": _unit_pool.size(), "funds": int(funds)}
