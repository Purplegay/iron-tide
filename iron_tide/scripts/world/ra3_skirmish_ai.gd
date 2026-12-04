extends Node
## 独立《红色警戒 3：起义时刻》遭遇战 AI（与 RA2/YR AI 彻底分离）。
## 规则数据源自 data/ra3/skirmish_ai.json（提炼自 EA 官方 Uprising/Xml/SkirmishAI）。

const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
const BaseAccess = preload("res://scripts/world/ai_base_access.gd")
const Brutal = preload("res://scripts/world/brutal_three.gd")
const Assembly = preload("res://scripts/world/skirmish_assembly.gd")
const Operations = preload("res://scripts/world/skirmish_operations.gd")
const Tactics = preload("res://scripts/world/skirmish_tactics.gd")
const Economy = preload("res://scripts/world/skirmish_economy.gd")
const Protocols = preload("res://scripts/rules/ra3_soviet_protocols.gd")

const CONFIG_PATH := "res://data/ra3/skirmish_ai.json"
const LARGE_DECISION_INTERVAL := 0.5
const RA3_BUILD_ORDER := [
	"R3S_POWER", "R3S_REF", "R3S_BARR", "R3S_FACT",
	"R3S_REACTOR", "R3S_AIR", "R3S_NAV", "R3S_CRANE",
	"R3S_LAB", "R3S_IRON", "R3S_VAC"
]
const RA3_DEFENSE_ORDER := ["R3S_SENTRY", "R3S_AA", "R3S_COIL"]
const RA3_LINE_CHOICES := {
	"R3S_BARR": ["R3S_CONS", "R3S_FLAK", "R3S_BEAR", "R3S_BIKE", "R3S_TROOP", "R3S_DESOL", "R3S_NAT"],
	"R3S_FACT": ["R3S_SICKLE", "R3S_DRONE", "R3S_FROG", "R3S_HAMMER", "R3S_GRIND", "R3S_V4"],
	"R3S_NAV": ["R3S_RAY", "R3S_FROG", "R3S_AKULA", "R3S_DREAD"],
	"R3S_AIR": ["R3S_TWIN", "R3S_MIG", "R3S_KIROV"]
}
const RA3_TECH_GATED := ["R3S_REACTOR", "R3S_LAB", "R3S_IRON", "R3S_VAC"]

static var _cfg_cache: Dictionary = {}
static var _ring_offsets := PackedVector2Array()

var house_id := "enemy"
var battle: Battle
var difficulty := 1
var enemy_base := "ra3_soviet"
var tuning: Dictionary = {}
var base_center: Vector2 = Vector2.ZERO
var rally: Vector2 = Vector2.ZERO
var homes: Dictionary = {}
var a_spawned := 0
var a_attacks := 0
var brutal_elapsed := 0.0
var _train_t := 2.0
var _refill_t := 0.5
var _attack_t := 45.0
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

static func income_multiplier(diff: int, ore := false) -> float:
	var mult := float(profile(diff).get("resource_mult", 1.0))
	if diff == 6:
		mult *= 1.5
	return mult

static func starting_funds_multiplier(diff: int) -> float:
	return float(profile(diff).get("starting_funds_mult", 1.0))

static func build_speed_multiplier(diff: int) -> float:
	return float(profile(diff).get("build_speed_mult", 1.0))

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
	return bool(profile(difficulty).get("micro", {}).get("use_superweapons", true))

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

func _resolve_personality_id() -> String:
	var rows: Array = BattleRequest.skirmish_config.get("houses", [])
	for i in range(1, rows.size()):
		if BattleRequest.Houses.id(i) == house_id:
			var cname := BattleRequest.Houses.commander_name(rows[i], i)
			if cname == "夏娜":
				return "zhana"
			if cname == "莫斯克文":
				return "moskvin"
			return "oleg"
	var idx := absi(house_id.hash()) % 3
	return ["oleg", "zhana", "moskvin"][idx]

func personality() -> Dictionary:
	var pid := str(ai_state.get("ra3_personality", ""))
	if pid.is_empty():
		pid = _resolve_personality_id()
		ai_state["ra3_personality"] = pid
	var all_p: Dictionary = config().get("personalities", {})
	return all_p.get(pid, all_p.get("oleg", {}))

func setup(p_battle, p_diff: int, p_enemy_base: String = "ra3_soviet", home := Vector2.INF) -> void:
	battle = p_battle
	difficulty = clampi(p_diff, 0, GameData.DIFFICULTY_NAMES.size() - 1)
	enemy_base = "ra3_soviet" if p_enemy_base.is_empty() else p_enemy_base
	tuning = profile(difficulty).duplicate(true)
	_rng.randomize()
	base_center = home if home.is_finite() else battle.enemy_base_center
	rally = base_center + Vector2(0.0, battle.map_size * 0.075)
	_train_t = float(tuning.get("decision_interval", 2.0))
	_refill_t = 0.5
	var wave_cfg: Dictionary = tuning.get("wave", {})
	_attack_t = float(wave_cfg.get("cooldown", 38.0))
	_build_unit_pool()
	var st := ai_state
	st["ra3_personality"] = _resolve_personality_id()
	if not st.has("ra3_elapsed"):
		st["ra3_elapsed"] = 0.0
	if not st.has("ra3_open_idx"):
		st["ra3_open_idx"] = 0
	if not st.has("ra3_exp_elapsed"):
		st["ra3_exp_elapsed"] = 0.0
	if not st.has("ra3_proto_cd"):
		st["ra3_proto_cd"] = float(tuning.get("micro", {}).get("protocol_delay", 24.0))
	if not st.has("ra3_wave_cd"):
		st["ra3_wave_cd"] = float(wave_cfg.get("cooldown", 38.0)) * 0.65

func on_snapshot_restored() -> void:
	tuning = profile(difficulty).duplicate(true)
	_build_unit_pool()

func _build_unit_pool() -> void:
	_unit_pool.clear()
	for id: String in GameData.unit_index:
		var unit := GameData.get_unit(id)
		if unit.get("faction") == "ra3_soviet" and not str(unit.get("built_at", "")).is_empty() \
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
	st["ra3_elapsed"] = float(st.get("ra3_elapsed", 0.0)) + delta
	st["ra3_exp_elapsed"] = float(st.get("ra3_exp_elapsed", 0.0)) + delta
	BaseAccess.tick(self, delta)
	if _is_multi_house():
		advance_construction(delta)
	if difficulty == 6:
		Brutal.tick(self, delta)
	Economy.relief(self, delta)
	_army = _army.filter(func(u): return Tactics.fighter(battle, u, house_id))
	if _is_multi_house():
		st["army"] = _army

	var micro_cfg: Dictionary = prof.get("micro", {})
	if bool(micro_cfg.get("refill_fast", false)):
		_refill_t -= delta
		if _refill_t <= 0.0:
			_refill_t = 0.35
			_refill_idle_lines()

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
		_tick_protocols(delta + dec_iv, prof)
		_tick_pullback_injured(units, prof)
		_tick_harassment(units, prof)

	var wave_cd := float(st.get("ra3_wave_cd", _attack_t)) - delta
	st["ra3_wave_cd"] = wave_cd
	_attack_t = wave_cd
	if wave_cd <= 0.0:
		_launch_ra3_wave(prof)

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

func _manage_base(state: Dictionary, buildings: Array, units: Array) -> void:
	var prof := profile(difficulty)
	if _is_multi_house():
		place_ready_construction(buildings)
		if difficulty == 6:
			Brutal.house_opening(battle, house_id, Brutal.wall_id(self), state)
	else:
		_deliver_single_ready_structures()
	if bool(prof.get("repair_buildings", false)):
		_repair_damaged_buildings(buildings)
	var owned: Array = battle.owned_building_ids(house_id)
	if not owned.has("R3S_YARD"):
		_recover_base()
	else:
		_step_opening_or_build(state, buildings, owned, prof)
	_replace_ra3_miners(prof)
	Economy.manage(self)
	_try_train_ra3(buildings, units, prof)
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

func _enemy_value_near_base(radius: float) -> float:
	var r2 := radius * radius
	var total := 0.0
	for u in Tactics.visible_opponents(battle, house_id):
		if u.global_position.distance_squared_to(base_center) <= r2:
			total += float(u.data.get("cost", 300.0))
	return total

func _opening_orders(prof: Dictionary) -> Array:
	var p := personality()
	var opens: Dictionary = p.get("openings", {})
	var tier := str(prof.get("opening_tier", "standard"))
	return opens.get(tier, opens.get("standard", []))

func _is_opening_complete(state: Dictionary, prof: Dictionary) -> bool:
	var orders := _opening_orders(prof)
	return int(state.get("ra3_open_idx", 0)) >= orders.size()

func _has_pending_structure(category := "") -> bool:
	if _is_multi_house():
		if category.is_empty():
			return not ai_state.get("construction_jobs", []).is_empty()
		return construction_pending(category)
	if category.is_empty():
		return not battle.structure_jobs("building", house_id).is_empty() or not battle.structure_jobs("defense", house_id).is_empty() \
			or battle.structure_ready_count("building", house_id) > 0 or battle.structure_ready_count("defense", house_id) > 0
	return not battle.structure_jobs(category, house_id).is_empty() or battle.structure_ready_count(category, house_id) > 0

func _request_ra3_structure(bid: String, is_defense := false) -> bool:
	var data := GameData.get_building(bid)
	if data.is_empty():
		return false
	var cat := "defense" if is_defense else battle.structure_category(bid)
	if _has_pending_structure(cat):
		return false
	var cost := float(data.get("cost", 0.0))
	if funds - Tactics.committed(battle, house_id) < cost:
		return false
	if _is_multi_house():
		var pt := Economy.placement(self) if bid == "R3S_REF" else building_site(data)
		if not pt.is_finite() and bid == "R3S_REF":
			pt = building_site(data)
		if not pt.is_finite():
			return false
		queue_construction(data, pt)
		return true
	var before: int = battle.enemy_struct_queue.size()
	battle.request_structure(bid, house_id)
	return battle.enemy_struct_queue.size() > before

func _step_opening_or_build(state: Dictionary, buildings: Array, owned: Array, prof: Dictionary) -> void:
	var elapsed := float(state.get("ra3_elapsed", 0.0))
	var orders := _opening_orders(prof)
	var idx := int(state.get("ra3_open_idx", 0))
	if idx < orders.size():
		var step: Dictionary = orders[idx]
		var req_time := float(step.get("time", 0.0))
		if elapsed < req_time:
			return
		if step.has("build"):
			var bid := str(step["build"])
			if owned.has(bid):
				state["ra3_open_idx"] = idx + 1
				return
			if not battle.production_prereqs_ok(bid, house_id):
				state["ra3_open_idx"] = idx + 1
				return
			if _request_ra3_structure(bid):
				state["ra3_open_idx"] = idx + 1
			return
		if step.has("unit"):
			var uid := str(step["unit"])
			if _enqueue_specific_unit(buildings, uid):
				state["ra3_open_idx"] = idx + 1
			elif elapsed > req_time + 25.0:
				state["ra3_open_idx"] = idx + 1
			return

	# Opening complete: apply RA3 BudgetState & TechBuildState rules.
	var power: Dictionary = battle._side_power(house_id)
	if power.low or (power.produced - power.drain < 50.0):
		_request_ra3_structure("R3S_POWER")
		return

	var threat_700 := _enemy_value_near_base(700.0)
	var threat_400 := _enemy_value_near_base(400.0)
	var defense_cap := int(prof.get("defense_cap", 5))
	var cur_defenses := _count_defenses(buildings)
	var want_defense := (threat_700 >= 1000.0 or threat_400 >= 2500.0 or cur_defenses < mini(2, defense_cap)) and cur_defenses < defense_cap
	if want_defense and not _has_pending_structure("defense"):
		var def_id := _pick_defense_structure(owned, buildings)
		if not def_id.is_empty():
			_request_ra3_structure(def_id, true)

	if _has_pending_structure("building"):
		return

	# Expansion state (MEDIUM=240s, HARD=120s, BRUTAL=60s; EASY disabled)
	var exp_iv := float(prof.get("expansion_interval", -1.0))
	var max_refs := int(prof.get("max_refineries", 1))
	if exp_iv > 0.0 and threat_700 < 1000.0 and Economy.refineries(self).size() < max_refs \
			and float(state.get("ra3_exp_elapsed", 0.0)) >= exp_iv:
		if _request_ra3_structure("R3S_REF"):
			state["ra3_exp_elapsed"] = 0.0
			return

	var next_id := ra3_next_structure(owned, elapsed, threat_700, prof)
	if not next_id.is_empty():
		_request_ra3_structure(next_id)

func _count_defenses(buildings: Array) -> int:
	var n := 0
	for b in buildings:
		if b.building_id in RA3_DEFENSE_ORDER:
			n += 1
	return n

func _pick_defense_structure(owned: Array, buildings: Array) -> String:
	var has_air := false
	for u in Tactics.visible_opponents(battle, house_id):
		if u.is_air_target():
			has_air = true
			break
	var order := ["R3S_AA", "R3S_COIL", "R3S_SENTRY"] if has_air else ["R3S_COIL", "R3S_SENTRY", "R3S_AA"]
	var best := ""
	var best_cnt := 999
	for id in order:
		if not battle.production_prereqs_ok(id, house_id):
			continue
		var c := 0
		for b in buildings:
			if b.building_id == id:
				c += 1
		if has_air and id == "R3S_AA" and c < 2:
			return id
		if c < best_cnt:
			best_cnt = c
			best = id
	return best

func ra3_next_structure(owned: Array, elapsed: float, threat_near: float, prof: Dictionary) -> String:
	var power: Dictionary = battle._side_power(house_id)
	var tech_times: Dictionary = prof.get("tech_min_times", {})
	var use_sw := bool(prof.get("micro", {}).get("use_superweapons", true))
	for id in RA3_BUILD_ORDER:
		if id in owned:
			continue
		if id in ["R3S_IRON", "R3S_VAC"] and not use_sw:
			continue
		if id in RA3_TECH_GATED:
			# Original SovietTechBuildState: pause tech while enemies are nearby base (<700, val>=1000)
			if threat_near >= 1000.0:
				continue
			if elapsed < float(tech_times.get(id, 0.0)):
				continue
		if id == "R3S_CRANE" and (difficulty == 0 or elapsed < 300.0):
			continue
		if not battle.production_prereqs_ok(id, house_id):
			continue
		if id == "R3S_NAV" and not Operations.has_build_spot(self, id):
			continue
		var spec := GameData.get_building(id)
		if spec.is_empty():
			continue
		if power.produced - power.drain + float(spec.get("power", 0.0)) < 0.0:
			return "R3S_POWER"
		return id
	return ""

func _enqueue_specific_unit(buildings: Array, uid: String) -> bool:
	var data := GameData.get_unit(uid)
	if data.is_empty():
		return false
	var cost: float = battle.production_price(data, house_id)
	if funds - Tactics.committed(battle, house_id) < cost:
		return false
	for b in buildings:
		if b.is_operational() and not b.under_construction and b.production.is_empty() and not b.exit_blocked and b.can_queue(uid):
			return b.enqueue(uid)
	return false

func _replace_ra3_miners(prof: Dictionary) -> void:
	var max_miners := mini(int(prof.get("max_miners", 2)), maxi(1, Economy.refineries(self).size() * 2))
	if Economy.miners(self) >= max_miners:
		return
	var cost: float = battle.production_price(GameData.get_unit("R3S_MINER"), house_id)
	if funds - Tactics.committed(battle, house_id) < cost:
		return
	for b in _own_buildings():
		if b.building_id == "R3S_FACT" and b.is_operational() and b.production.is_empty() and b.can_queue("R3S_MINER"):
			b.enqueue("R3S_MINER")
			return

func _unit_count_including_queue(uid: String, units: Array, buildings: Array) -> int:
	var n := 0
	for u in units:
		if u.unit_id == uid:
			n += 1
	for b in buildings:
		n += b.production.count(uid)
	return n

func _try_train_ra3(buildings: Array, units: Array, prof: Dictionary) -> void:
	if battle.ai_population_full(house_id):
		return
	if battle.mcv_opening() and Economy.miners(self, false) == 0 and Economy.refineries(self).size() > 0:
		return
	# During EASY opening, do not bypass OpeningMove pacing with extra spam.
	if difficulty == 0 and not _is_opening_complete(ai_state, prof):
		return
	var available: float = funds - Tactics.committed(battle, house_id)
	if available <= 0.0:
		return
	var mode := str(prof.get("unit_selection", "counter"))
	var caps: Dictionary = prof.get("unit_caps", {})
	var base_mods: Dictionary = config().get("base_unit_modifiers", {})
	var pers_mods: Dictionary = personality().get("unit_modifiers", {})
	var preferred := str(ai_state.get("preferred_recruit", ""))
	var opponents := Tactics.visible_opponents(battle, house_id)
	var counts := {}
	for u in units:
		counts[u.unit_id] = int(counts.get(u.unit_id, 0)) + 1
	for b in buildings:
		for uid in b.production:
			counts[uid] = int(counts.get(uid, 0)) + 1

	var matchups := {}
	for line in buildings:
		if not RA3_LINE_CHOICES.has(line.building_id):
			continue
		if not line.is_operational() or line.under_construction or line.exit_blocked or line.production_paused():
			continue
		if line.production.size() >= (2 if difficulty >= 3 else 1):
			continue
		var candidates: Array = []
		for uid in RA3_LINE_CHOICES[line.building_id]:
			if not line.can_queue(uid):
				continue
			if caps.has(uid) and int(counts.get(uid, 0)) >= int(caps[uid]):
				continue
			var data := GameData.get_unit(uid)
			if data.is_empty():
				continue
			var price: float = battle.production_price(data, house_id)
			if price > available:
				continue
			candidates.append({"uid": uid, "data": data, "price": price})
		if candidates.is_empty():
			continue

		var chosen: Dictionary = {}
		if mode == "random":
			# Original EASY: Soviet*BuildState_RANDOM — no smart counter-picking.
			chosen = candidates[_rng.randi() % candidates.size()]
		else:
			var best_score := -INF
			for cand in candidates:
				var uid: String = cand.uid
				var cnt := int(counts.get(uid, 0))
				var score := Tactics.production_score(uid, cand.data, opponents, cnt, matchups)
				score *= float(base_mods.get(uid, 1.0)) * float(pers_mods.get(uid, 1.0))
				if uid == preferred:
					score *= 1.35
				if mode == "counter_limited":
					score *= _rng.randf_range(0.75, 1.25)
				if score > best_score:
					best_score = score
					chosen = cand
		if not chosen.is_empty() and line.enqueue(chosen.uid):
			available -= float(chosen.price)
			counts[chosen.uid] = int(counts.get(chosen.uid, 0)) + 1

func _refill_idle_lines() -> void:
	if battle.ai_population_full(house_id):
		return
	var buildings := _own_buildings()
	var units := _own_units()
	_try_train_ra3(buildings, units, profile(difficulty))

func _tick_protocols(elapsed_step: float, prof: Dictionary) -> void:
	var micro_cfg: Dictionary = prof.get("micro", {})
	if not bool(micro_cfg.get("use_protocols", false)):
		return
	if preload("res://scripts/units/auto_w.gd").benchmark_suppressed():
		return
	if not Protocols.enabled_for(battle, house_id):
		return
	var st := Protocols.side_state(battle, house_id, true)
	# Unlock protocols according to commander personality preferences
	if int(st.get("points", 0)) > 0:
		var prefs: Array = personality().get("protocol_preferences", [])
		for pid in prefs:
			var nidx := Protocols.node_index(str(pid))
			if nidx >= 0 and Protocols.can_unlock(battle, house_id, nidx).ok:
				Protocols.unlock(battle, house_id, nidx)
				break
		if int(st.get("points", 0)) > 0:
			var all_nodes := Protocols.nodes()
			for i in all_nodes.size():
				if Protocols.can_unlock(battle, house_id, i).ok:
					Protocols.unlock(battle, house_id, i)
					break

	var cd := float(ai_state.get("ra3_proto_cd", 10.0)) - elapsed_step
	ai_state["ra3_proto_cd"] = cd
	if cd > 0.0:
		return
	var targets := Operations.targets(self)
	if targets.is_empty():
		return
	var strike_pt: Vector2 = targets[0].global_position
	for slot in ["singularity", "orbital", "desolator", "magsat", "kickbacks"]:
		if Protocols.can_cast_slot(battle, house_id, slot):
			if Protocols.cast_slot(battle, house_id, slot, strike_pt):
				ai_state["ra3_proto_cd"] = float(micro_cfg.get("protocol_delay", 12.0))
				return

func _tick_pullback_injured(units: Array, prof: Dictionary) -> void:
	if not bool(prof.get("micro", {}).get("pullback_injured", false)):
		return
	for u in units:
		if u.is_harvester or u.is_air or u.repairing:
			continue
		if u.hp < u.max_hp * 0.35 and u.global_position.distance_to(base_center) > 480.0:
			if not u.special.get("ra3_pullback", false):
				u.special["ra3_pullback"] = true
				u.ai_order("move", rally, false)
		elif u.special.get("ra3_pullback", false) and u.hp >= u.max_hp * 0.7:
			u.special.erase("ra3_pullback")

func _tick_harassment(units: Array, prof: Dictionary) -> void:
	var wave_cfg: Dictionary = prof.get("wave", {})
	if not bool(wave_cfg.get("harass", false)):
		return
	if float(ai_state.get("ra3_elapsed", 0.0)) < float(wave_cfg.get("harass_after", 180.0)):
		return
	var harassers: Array = []
	for u in units:
		if u.unit_id in ["R3S_SICKLE", "R3S_DRONE", "R3S_TWIN"] and not u.has_move_order and not battle.actor_alive(u.attack_target):
			harassers.append(u)
	if harassers.size() < 2:
		return
	var target_pos := objective()
	for u in Tactics.visible_opponents(battle, house_id):
		if u.is_harvester:
			target_pos = u.global_position
			break
	Assembly.advance(self, harassers.slice(0, mini(4, harassers.size())), target_pos)

func _launch_ra3_wave(prof: Dictionary) -> void:
	var wave_cfg: Dictionary = prof.get("wave", {})
	var min_u := int(wave_cfg.get("min_units", 8))
	var max_u := int(wave_cfg.get("max_units", 16))
	var max_types := int(wave_cfg.get("max_types", 0))
	var guard_keep := int(wave_cfg.get("home_guard", 4))
	var cooldown := float(wave_cfg.get("cooldown", 35.0))

	var ready: Array = []
	for u in _own_units():
		if not Tactics.fighter(battle, u, house_id) or u.repairing or u.special.has("ai_deploy_mission"):
			continue
		if u.special.get("ra3_pullback", false):
			continue
		if u.has_move_order and u.attack_move and not u.special.has("ai_defense_goal"):
			continue
		ready.append(u)

	if ready.size() < min_u + guard_keep:
		ai_state["ra3_wave_cd"] = 6.0
		_attack_t = 6.0
		return

	# Keep closest units as home guard, send the rest up to max_u.
	ready.sort_custom(func(a, b): return a.position.distance_squared_to(base_center) < b.position.distance_squared_to(base_center))
	var pool: Array = ready.slice(guard_keep)
	var attackers: Array = []
	if max_types > 0:
		var chosen_types: Array = []
		for u in pool:
			if attackers.size() >= max_u:
				break
			if not chosen_types.has(u.unit_id):
				if chosen_types.size() >= max_types:
					continue
				chosen_types.append(u.unit_id)
			attackers.append(u)
	else:
		attackers = pool.slice(0, mini(max_u, pool.size()))

	if attackers.size() < min_u:
		ai_state["ra3_wave_cd"] = 6.0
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
	ai_state["ra3_wave_cd"] = next_cd
	_attack_t = next_cd
	a_attacks += 1
	if attackers.size() > 0 and battle.fog == null:
		Events.emit_message("敌军发起进攻（%d 台）" % attackers.size(), Color(1.0, 0.55, 0.42))

func _recruit_idle(max_orders := -1) -> void:
	for u in _own_units():
		if not Tactics.fighter(battle, u, house_id) or u.repairing or u.special.has("action"):
			continue
		if u.logistics.ammo_max > 0 or u.special.get("ra3_pullback", false):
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
	for factory in _own_buildings():
		if factory.is_operational() and factory.production.is_empty() and factory.can_queue("R3S_MCV"):
			factory.enqueue("R3S_MCV")
			return

func _deliver_single_ready_structures() -> void:
	for id in battle.enemy_struct_ready.keys():
		var sid := str(id)
		var point := Economy.placement(self) if sid == "R3S_REF" else Operations.build_spot(self, sid)
		if not point.is_finite() and sid == "R3S_REF":
			point = Operations.build_spot(self, sid)
		if point.is_finite():
			battle.deliver_ready_structure(sid, house_id, point)

func queue_construction(data: Dictionary, point: Vector2) -> void:
	var jobs: Array = ai_state.get_or_add("construction_jobs", [])
	jobs.append({"id": data.id, "site": point, "cost": data.cost, "time": GameData.ra2_build_time(data), "paid": 0.0, "elapsed": 0.0})

func construction_pending(category: String) -> bool:
	for job in ai_state.get("construction_jobs", []):
		if battle.structure_category(job.id) == category:
			return true
	return false

func advance_construction(delta: float) -> void:
	for job in ai_state.get("construction_jobs", []):
		if job.get("ready", false):
			continue
		var ready := {}
		battle._tick_structure_jobs(delta, [job], ready, house_id)
		if ready.has(job.id):
			job.ready = true

func place_ready_construction(buildings: Array) -> void:
	var jobs: Array = ai_state.get("construction_jobs", [])
	if jobs.is_empty():
		return
	for job in jobs.duplicate():
		if not job.get("ready", false):
			continue
		var data := GameData.get_building(job.id)
		var point: Vector2 = job.site
		if not Tactics.expansion_site_ok(battle, house_id, data, point):
			point = building_site(data)
		if not point.is_finite():
			continue
		var site = battle._place_building(job.id, house_id, point, true, true)
		if site != null:
			buildings.append(site)
			jobs.erase(job)

func building_site(data: Dictionary) -> Vector2:
	if data.get("water_bound", false):
		return Operations.build_spot(self, data.id)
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
	if u.is_harvester:
		return
	if u.is_naval or u.logistics.ammo_max > 0:
		u.ai_order("stop")
		if u.is_naval and not u.weapon.is_empty():
			Operations.naval_orders(self, u, Operations.targets(self))
		a_spawned += 1
		return
	if not u.deploy_building_id().is_empty():
		u.ai_order("stop")
		return
	Assembly.assemble(self, u)
	_army.append(u)
	a_spawned += 1

# Compatibility wrappers for unit tests calling standard AI entrypoints.
func _try_build() -> void:
	var buildings := _own_buildings()
	var owned: Array = battle.owned_building_ids(house_id)
	if not _is_multi_house():
		_deliver_single_ready_structures()
	_step_opening_or_build(ai_state, buildings, owned, profile(difficulty))

func _try_train(_construction_reserve := 0.0) -> void:
	_try_train_ra3(_own_buildings(), _own_units(), profile(difficulty))

func train_army(buildings: Array, units: Array, _next: Dictionary, _defense_reserve := 0.0) -> void:
	_try_train_ra3(buildings, units, profile(difficulty))

func stats() -> Dictionary:
	return {"spawned": a_spawned, "attacks": a_attacks, "pool": _unit_pool.size(), "funds": int(funds)}
