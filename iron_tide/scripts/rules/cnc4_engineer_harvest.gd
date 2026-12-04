extends RefCounted
## GDI 空闲工程师基地范围内自动采集泰伯利亚水晶（绿/蓝晶）。
## 仅在扩展模式且局外科技 `gdi_engineer_auto_tiberium` 已解锁并启用时对己方（"ally"）生效。
##
## 优化设计：
## 1. 门禁与 1 秒轮询在 O(1) 提前短路，未到 1 秒仅累加单个浮点。
## 2. 复用 Battle 预建的 `_gdi_engineers_for_side("ally")` 索引，零工程师时 O(1) 返回，不遍历全场单位。
## 3. 先检查场上绿/蓝水晶与空闲工程师，均存在时才构建己方基地 Rect2 包围盒并做纯数值筛选。
## 4. 仅对筛出的候选目标做一次 `path_for_unit`，校验可达后把路径直接传给 `order_move` 避免二次寻路。
## 5. 不可达水晶按地形 epoch 与 5 秒退避缓存跳过，单次轮询限制最大寻路派发数，防止堵路反复 A* 抖动。

const Tech = preload("res://scripts/rules/production_technology.gd")
const BuildRangePreview = preload("res://scripts/world/build_range_preview.gd")

const TECH_ID := Tech.GDI_ENGINEER_AUTO_TIBERIUM
const ENGINEER_ID := "C4GDI_ENGINEER"
const STATE_KEY := "cnc4_auto_harvest"
const CHECK_INTERVAL := 1.0
const RETURN_RADIUS := 125.0
const UNREACHABLE_BACKOFF := 5.0
const MAX_PATH_DISPATCHES_PER_TICK := 4
const BLUE_DIST_WEIGHT := 0.8
const _META_UNREACHABLE := &"cnc4_eng_harvest_unreachable"


static func enabled_for(world, side: String = "ally") -> bool:
	return world != null \
		and world.skirmish \
		and not world.paused \
		and not world.ended \
		and side == "ally" \
		and BattleRequest.extensions_enabled() \
		and world.production_technology.is_unlocked(TECH_ID, side)


static func tick(world, ground: Dictionary, seconds: float) -> void:
	if not enabled_for(world, "ally"):
		return
	var homes: Dictionary = ground.get("homes", {})
	if not homes.has("ally"):
		return
	var acc := float(ground.get("auto_eng_acc", 0.0)) + seconds
	if acc < CHECK_INTERVAL:
		ground["auto_eng_acc"] = acc
		return
	ground["auto_eng_acc"] = 0.0
	var now := float(ground.get("auto_eng_now", 0.0)) + acc
	ground["auto_eng_now"] = now

	var engineers: Array = _ally_engineers(world)
	if engineers.is_empty():
		return

	var drops: Array = ground.get("drops", [])
	var has_crystals := false
	for d in drops:
		var k: String = str(d.get("kind", ""))
		if k == "green" or k == "blue":
			has_crystals = true
			break
	var has_carriers := bool(ground.get("carriers_active", false))
	if not has_crystals and not has_carriers:
		_cleanup_stale_pickups(engineers)
		return

	var home_pos: Vector2 = homes["ally"]
	var claimed_targets: Array[Vector2] = []
	var returners: Array = []
	var returner_auto: Dictionary = {}
	var idle_pickers: Array = []

	for u in engineers:
		if not _unit_controllable(u):
			continue
		var has_crystal: bool = u.special.has("cnc4_crystal")
		var auto_st = u.special.get(STATE_KEY)
		if auto_st is Dictionary:
			var phase: String = str(auto_st.get("phase", ""))
			var target: Vector2 = auto_st.get("target", Vector2.INF)
			var goal: Vector2 = auto_st.get("goal", target)
			if has_crystal:
				if phase == "return" and u.has_move_order and u.move_target.distance_squared_to(goal) <= 16.0:
					continue
				if _is_idle_for_return(u):
					returners.append(u)
					returner_auto[u.get_instance_id()] = true
				continue
			# 未持有水晶
			if phase == "return":
				# 已完成返还交付，清理状态后继续参与本轮空余检测
				u.special.erase(STATE_KEY)
			elif phase == "pickup":
				var drop_alive := has_crystals and _drop_exists(drops, target)
				if drop_alive and u.has_move_order and u.move_target.distance_squared_to(goal) <= 16.0:
					claimed_targets.append(target)
					continue
				if not drop_alive and u.has_move_order and u.move_target.distance_squared_to(goal) <= 16.0:
					# 目标水晶已被他人拾取，立即停下避免白跑，随后可立即改采下一颗
					u.order_stop(false)
				else:
					u.special.erase(STATE_KEY)
			else:
				u.special.erase(STATE_KEY)

		if has_crystal:
			if _is_idle_for_return(u):
				returners.append(u)
			continue

		if has_crystals and _is_idle_engineer(u):
			idle_pickers.append(u)

	if returners.is_empty() and (idle_pickers.is_empty() or not has_crystals):
		return

	var base_rects := own_base_rects(world, "ally")
	var epoch: int = world.path_epoch() if world.has_method("path_epoch") else 0
	var unreachable := _unreachable_map(world, epoch, now)
	var dispatches := 0

	# 1) 优先将已持晶的空闲工程师运回己方出生返还区
	for u in returners:
		if dispatches >= MAX_PATH_DISPATCHES_PER_TICK:
			break
		var was_auto: bool = returner_auto.has(u.get_instance_id())
		if not was_auto and not point_in_rects(u.global_position, base_rects):
			continue
		if u.global_position.distance_squared_to(home_pos) <= RETURN_RADIUS * RETURN_RADIUS:
			continue
		var rkey := _return_key(u)
		if float(unreachable.get(rkey, -1.0)) > now:
			continue
		dispatches += 1
		if not _dispatch_return(world, u, home_pos):
			unreachable[rkey] = now + UNREACHABLE_BACKOFF

	if idle_pickers.is_empty() or not has_crystals or base_rects.is_empty() or dispatches >= MAX_PATH_DISPATCHES_PER_TICK:
		return

	# 2) 先按基地范围筛选空闲工程师（不拉走基地外前线工程师）
	var in_base_pickers: Array = []
	for u in idle_pickers:
		if point_in_rects(u.global_position, base_rects):
			in_base_pickers.append(u)
	if in_base_pickers.is_empty():
		return

	# 3) 先按基地范围、已探索视野、未认领与退避缓存筛选可采水晶（纯数学过滤，零寻路）
	var available_drops: Array = []
	for d in drops:
		var kind: String = str(d.get("kind", ""))
		if kind != "green" and kind != "blue":
			continue
		var pos: Vector2 = d.pos
		if not point_in_rects(pos, base_rects):
			continue
		if not world.position_explored_by("ally", pos):
			continue
		if _pos_in_list(pos, claimed_targets):
			continue
		var dkey := _drop_key(pos)
		if float(unreachable.get(dkey, -1.0)) > now:
			continue
		available_drops.append(d)

	if available_drops.is_empty():
		return

	# 4) 为每个基地内空闲工程师挑选最优未认领水晶，仅对选定目标求路一次并直传路径
	for u in in_base_pickers:
		if dispatches >= MAX_PATH_DISPATCHES_PER_TICK or available_drops.is_empty():
			break
		var pickup_r := maxf(50.0, float(u.radius) + 26.0)
		var pickup_r2 := pickup_r * pickup_r
		var reach_tol := pickup_r + 18.0
		var reach_tol2 := reach_tol * reach_tol
		var tried := 0
		while tried < 2 and not available_drops.is_empty() and dispatches < MAX_PATH_DISPATCHES_PER_TICK:
			var best_idx := -1
			var best_score := INF
			var already_on_crystal := false
			for i in available_drops.size():
				var cand: Dictionary = available_drops[i]
				var d2: float = u.global_position.distance_squared_to(cand.pos)
				if d2 <= pickup_r2:
					# 已站在水晶拾取圈内，下一次 0.2s 拾取检测会自动捡起，无需寻路
					already_on_crystal = true
					available_drops.remove_at(i)
					break
				var weight := BLUE_DIST_WEIGHT * BLUE_DIST_WEIGHT if str(cand.kind) == "blue" else 1.0
				var score := d2 * weight
				if score < best_score:
					best_score = score
					best_idx = i
			if already_on_crystal or best_idx < 0:
				break
			var chosen: Dictionary = available_drops[best_idx]
			var cpos: Vector2 = chosen.pos
			var path: PackedVector2Array = world.path_for_unit(u, cpos)
			dispatches += 1
			tried += 1
			if path.size() >= 2 and path[path.size() - 1].distance_squared_to(cpos) <= reach_tol2:
				u.order_move(cpos, false, null, path, false)
				u.special[STATE_KEY] = {"phase": "pickup", "target": cpos, "goal": u.move_target}
				available_drops.remove_at(best_idx)
				break
			else:
				unreachable[_drop_key(cpos)] = now + UNREACHABLE_BACKOFF
				available_drops.remove_at(best_idx)


## 刚由自动采晶派出的工程师拾取到水晶后，立即规划一次返航路径（零轮询开销）。
static func on_crystal_picked_up(world, ground: Dictionary, u) -> void:
	if not is_instance_valid(u) or u.unit_id != ENGINEER_ID or u.side != "ally":
		return
	if not u.special.has(STATE_KEY) or not u.special.has("cnc4_crystal"):
		return
	if not enabled_for(world, "ally"):
		u.special.erase(STATE_KEY)
		return
	var homes: Dictionary = ground.get("homes", {})
	if not homes.has("ally"):
		return
	var home_pos: Vector2 = homes["ally"]
	if u.global_position.distance_squared_to(home_pos) <= RETURN_RADIUS * RETURN_RADIUS:
		return
	_dispatch_return(world, u, home_pos)


static func _dispatch_return(world, u, home_pos: Vector2) -> bool:
	var path: PackedVector2Array = world.path_for_unit(u, home_pos)
	var tol := RETURN_RADIUS + 24.0
	if path.size() >= 2 and path[path.size() - 1].distance_squared_to(home_pos) <= tol * tol:
		u.order_move(home_pos, false, null, path, false)
		u.special[STATE_KEY] = {"phase": "return", "target": home_pos, "goal": u.move_target}
		return true
	return false


## 计算己方基地建造覆盖矩形列表（与 BuildRangePreview 选中基地时口径一致，仅含己方建筑与己方移动基地，不含盟友）。
static func own_base_rects(world, side: String = "ally") -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var ref_id: String = world.roster_id("GAPOWR", side) if world.has_method("roster_id") else "C4GDI_CRAWLER"
	var ref_data: Dictionary = GameData.get_building(ref_id)
	if ref_data.is_empty():
		ref_data = GameData.get_building("C4GDI_CRAWLER")
	var base_reach: float = BuildRangePreview.adjacency_distance(world, ref_data)
	var yard_reach: float = maxf(base_reach, Ra2Damage.PX_PER_CELL * BuildRangePreview.YARD_REACH_CELLS)
	var own_bldgs: Array = world._buildings_for_side(side) if world.has_method("_buildings_for_side") else world.buildings
	for cand in own_bldgs:
		if not is_instance_valid(cand):
			continue
		var b: Building = cand
		if b.side != side or b._dead or b.hp <= 0.0 or b.under_construction or b.is_queued_for_deletion():
			continue
		if not BuildRangePreview.provides_range(b.data):
			continue
		var reach := yard_reach if b.is_hq else base_reach
		rects.append(Placement.aabb(world.footprint_of(b), b.global_position).grow(reach))
	if BattleRequest.extensions_enabled():
		for vehicle in world.get_tree().get_nodes_in_group("mobile_construction_yards"):
			if not is_instance_valid(vehicle) or vehicle._combat_world != world or vehicle.side != side:
				continue
			if not world.actor_alive(vehicle) or vehicle.embarked_in != null:
				continue
			var yard: Dictionary = vehicle.mobile_yard
			if yard.is_empty():
				continue
			rects.append(Placement.aabb(Building.placement_poly(yard), vehicle.global_position).grow(yard_reach))
	return rects


static func point_in_rects(p: Vector2, rects: Array[Rect2]) -> bool:
	for r in rects:
		if r.has_point(p):
			return true
	return false


static func _ally_engineers(world) -> Array:
	if world.has_method("_gdi_engineers_for_side"):
		return world._gdi_engineers_for_side("ally")
	var out: Array = []
	var side_units: Array = world._units_for_side("ally") if world.has_method("_units_for_side") else world.units
	for u in side_units:
		if is_instance_valid(u) and u.side == "ally" and u.unit_id == ENGINEER_ID:
			out.append(u)
	return out


static func _unit_controllable(u) -> bool:
	if not AlliedAbilities.alive(u) or u.side != "ally" or u.unit_id != ENGINEER_ID:
		return false
	if u.embarked_in != null or u._stun_timer > 0.0 or u._deployed or u.repairing:
		return false
	if not AlliedAbilities._frozen_candidates.is_empty() and AlliedAbilities.frozen(u):
		return false
	return true


static func _is_idle_for_return(u) -> bool:
	return not u.has_move_order \
		and not u.attack_ordered \
		and not is_instance_valid(u.attack_target) \
		and not u.patrolling \
		and not u.hold_position \
		and u.order_queue.is_empty() \
		and not u.special.has("action") \
		and not u.special.has("production_exit_point") \
		and not u.special.has("cnc4_jump")


static func _is_idle_engineer(u) -> bool:
	if not _is_idle_for_return(u):
		return false
	var ab = u.special.get("cnc4_ability")
	if ab is Dictionary and bool(ab.get("healed_recently", false)):
		return false
	return true


static func _cleanup_stale_pickups(engineers: Array) -> void:
	for u in engineers:
		if not is_instance_valid(u) or u._dead or not u.special.has(STATE_KEY):
			continue
		var auto_st = u.special.get(STATE_KEY)
		if auto_st is Dictionary and str(auto_st.get("phase", "")) == "pickup":
			var goal: Vector2 = auto_st.get("goal", auto_st.get("target", Vector2.INF))
			if u.has_move_order and u.move_target.distance_squared_to(goal) <= 16.0:
				u.order_stop(false)
			else:
				u.special.erase(STATE_KEY)


static func _drop_exists(drops: Array, pos: Vector2) -> bool:
	for d in drops:
		var k: String = str(d.get("kind", ""))
		if (k == "green" or k == "blue") and d.pos == pos:
			return true
	return false


static func _pos_in_list(pos: Vector2, list: Array[Vector2]) -> bool:
	for p in list:
		if p == pos:
			return true
	return false


static func _drop_key(pos: Vector2) -> String:
	return "d:%d:%d" % [int(round(pos.x)), int(round(pos.y))]


static func _return_key(u) -> String:
	return "r:%d" % u.get_instance_id()


static func _unreachable_map(world, epoch: int, now: float) -> Dictionary:
	var cache: Dictionary = world.get_meta(_META_UNREACHABLE, {})
	if int(cache.get("epoch", -1)) != epoch:
		cache = {"epoch": epoch, "until": {}}
		world.set_meta(_META_UNREACHABLE, cache)
		return cache["until"]
	var until: Dictionary = cache.get("until", {})
	if until.size() > 24:
		var stale: Array = []
		for k in until:
			if float(until[k]) <= now:
				stale.append(k)
		for k in stale:
			until.erase(k)
	return until
