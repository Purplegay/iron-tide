class_name Cnc4DefenseSystems
extends RefCounted
## C&C4 GDI 防御建筑原版专属机制与主动技能：
## - C4GDI_TUNNEL：阵营共享地下通道网络（任意通道进入，任意通道释放跨图瞬移，毁灭最后一座自动安全弹出）
## - C4GDI_CRYSTAL_SHIELD：周边友军水晶护盾光环 + 主动「停滞力场」（6 秒无敌冻结）
## - C4GDI_FOCUS：切换 EMP 瘫痪光束模式（命中瘫痪 2.5s + 减速）
## - C4GDI_FALCON：主动「火箭弹幕齐射」（8 枚范围高爆火箭）
## - 6 座防御建筑单体强化装甲（C4GDI_GUARDIAN / MISSILE / BUNKER / TUNNEL / FALCON / FOCUS）

const UPGRADEABLE_STRUCTURES: Array[String] = [
	"C4GDI_GUARDIAN", "C4GDI_MISSILE", "C4GDI_BUNKER",
	"C4GDI_TUNNEL", "C4GDI_FALCON", "C4GDI_FOCUS",
]
const TUNNEL_BASE_CAPACITY := 6
const SHIELD_AURA_RADIUS := 260.0
const SHIELD_AURA_CAP := 200.0
const STASIS_CD := 45.0
const STASIS_DURATION := 6.0
const STASIS_RADIUS := 150.0
const BARRAGE_CD := 25.0

static func _root(world) -> Dictionary:
	return Cnc4Progression._root(world).get_or_add("cnc4_defenses", {})

static func _tunnel_pool(world, side: String) -> Array:
	var root := _root(world)
	var pools: Dictionary = root.get_or_add("tunnels", {})
	var arr: Array = pools.get_or_add(side, [])
	# Prune freed or dead units
	for i in range(arr.size() - 1, -1, -1):
		var u = arr[i]
		if not is_instance_valid(u) or not (u is Unit) or u._dead:
			arr.remove_at(i)
	return arr

static func tunnel_capacity(world, side: String) -> int:
	var cap := TUNNEL_BASE_CAPACITY
	if world != null:
		for b in world.buildings:
			if AlliedAbilities.alive(b) and b.side == side and b.building_id == "C4GDI_TUNNEL" and Cnc4GdiAbilities.is_structure_upgraded(b):
				cap += 2
				break
	return cap

static func tunnel_count(world, side: String) -> int:
	if world == null: return 0
	return _tunnel_pool(world, side).size()

static func can_enter_tunnel(unit, building) -> bool:
	if not AlliedAbilities.alive(unit) or not AlliedAbilities.alive(building): return false
	if not (unit is Unit) or not (building is Building): return false
	if building.building_id != "C4GDI_TUNNEL" or building.under_construction or building.is_cnc4_unpacking(): return false
	if not BattleRequest.friendly(unit.side, building.side): return false
	if unit.embarked_in != null or unit.is_air or unit.is_naval: return false
	if unit.unit_id in Cnc4Progression.CRAWLER_MCVS: return false
	var world = building.battle
	if world == null: return false
	return _tunnel_pool(world, building.side).size() < tunnel_capacity(world, building.side)

static func enter_tunnel(unit, building) -> bool:
	if not can_enter_tunnel(unit, building): return false
	var world = building.battle
	var pool := _tunnel_pool(world, building.side)
	if pool.has(unit): return true
	pool.append(unit)
	AlliedAbilities.cancel(unit)
	unit.order_stop()
	unit.attack_target = null
	unit.embarked_in = building
	unit.visible = false
	BattleRequest.sync_unit_target_groups(unit, false)
	if world.selected_units.has(unit):
		unit.set_selected(false)
		world.selected_units.erase(unit)
		world._emit_selection()
	Cnc4GdiFx.spawn_ability_cast_burst(building.global_position, Color(0.42, 0.88, 1.0, 0.90), 38.0)
	Effects.spawn_text(building.global_position, "进入地下通道 (%d/%d)" % [pool.size(), tunnel_capacity(world, building.side)], Color(0.45, 0.92, 1.0))
	Ra2Sfx.play_voice(building.data, "select", building.global_position, 180)
	if world.selected_building == building:
		world._emit_selection()
	return true

static func evacuate_tunnel(building) -> int:
	if not is_instance_valid(building) or not (building is Building) or building.battle == null: return 0
	var world = building.battle
	var pool := _tunnel_pool(world, building.side)
	if pool.is_empty(): return 0
	var released := 0
	var origin: Vector2 = building.global_position
	var total := pool.size()
	for i in total:
		var u = pool[i]
		if not is_instance_valid(u) or u._dead: continue
		var ang := TAU * float(i) / float(maxi(1, total))
		var dist := float(building.radius) + float(u.radius) + 18.0
		var exit_pt := origin + Vector2(cos(ang), sin(ang)) * dist
		if world.path_service != null:
			var near_p: Vector2 = world.path_service.nearest_reachable(exit_pt, origin)
			if near_p.is_finite(): exit_pt = near_p
		u.embarked_in = null
		u.global_position = exit_pt
		u.visible = true
		u.order_stop()
		BattleRequest.sync_unit_target_groups(u, true)
		u.queue_redraw()
		released += 1
	pool.clear()
	if released > 0:
		Cnc4GdiFx.spawn_ability_cast_burst(origin, Color(0.45, 0.94, 1.0, 0.95), 58.0)
		Effects.spawn_text(origin, "地下通道释放 %d 支部队" % released, Color(0.48, 0.96, 1.0))
		Ra2Sfx.play_voice(building.data, "deploy", origin, 180)
		if world.selected_building == building:
			world._emit_selection()
	return released

static func on_tunnel_destroyed(building) -> void:
	if not is_instance_valid(building) or building.battle == null or building.building_id != "C4GDI_TUNNEL":
		return
	var world = building.battle
	var other_alive := false
	for b in world.buildings:
		if b != building and AlliedAbilities.alive(b) and b.side == building.side and b.building_id == "C4GDI_TUNNEL":
			other_alive = true
			break
	if not other_alive:
		evacuate_tunnel(building)

## ---- Crystal Shield Tower: Aura + Stasis Field ----
static func stasis_cd_left(b) -> float:
	if not is_instance_valid(b): return 0.0
	return maxf(0.0, float(b.special.get("cnc4_stasis_cd", 0.0)))

static func is_in_stasis(actor) -> bool:
	return is_instance_valid(actor) and float(actor.special.get("cnc4_stasis_left", 0.0)) > 0.0

static func cast_stasis_field(b, target_pos := Vector2.INF) -> bool:
	if not AlliedAbilities.alive(b) or b.building_id != "C4GDI_CRYSTAL_SHIELD" or b.under_construction:
		return false
	if stasis_cd_left(b) > 0.01 or b.battle == null:
		return false
	var center: Vector2 = target_pos if target_pos.is_finite() else b.global_position
	if center.distance_to(b.global_position) > 420.0:
		center = b.global_position + b.global_position.direction_to(center) * 420.0
	b.special["cnc4_stasis_cd"] = STASIS_CD
	var world = b.battle
	var affected := 0
	for u in world.units:
		if AlliedAbilities.alive(u) and u.embarked_in == null and u.global_position.distance_to(center) <= STASIS_RADIUS + float(u.radius):
			u.special["cnc4_stasis_left"] = STASIS_DURATION
			u.order_stop()
			u.queue_redraw()
			affected += 1
	for bld in world.buildings:
		if AlliedAbilities.alive(bld) and bld.global_position.distance_to(center) <= STASIS_RADIUS + float(bld.radius):
			bld.special["cnc4_stasis_left"] = STASIS_DURATION
			bld.queue_redraw()
			affected += 1
	Cnc4GdiFx.spawn_repair_pulse(center, STASIS_RADIUS, Color(0.35, 0.88, 1.0, 0.96))
	Effects.spawn_text(center, "水晶停滞力场 (6s)", Color(0.45, 0.94, 1.0))
	Ra2Sfx.play_voice(b.data, "select", center, 180)
	if world.selected_building == b:
		world._emit_selection()
	return true

## ---- Focus Beam Tower: EMP Beam Mode Toggle ----
static func is_focus_emp(b) -> bool:
	return is_instance_valid(b) and bool(b.special.get("cnc4_focus_emp", false))

static func toggle_focus_emp(b) -> bool:
	if not AlliedAbilities.alive(b) or b.building_id != "C4GDI_FOCUS" or b.under_construction:
		return false
	var emp_on := not is_focus_emp(b)
	b.special["cnc4_focus_emp"] = emp_on
	var base_w: Dictionary = GameData.get_building("C4GDI_FOCUS").get("weapon", {}).duplicate(true)
	var dmg_mul := 1.25 if Cnc4GdiAbilities.is_structure_upgraded(b) else 1.0
	var rng_add := 45.0 if Cnc4GdiAbilities.is_structure_upgraded(b) else 0.0
	base_w["damage"] = float(base_w.get("damage", 95.0)) * dmg_mul * (0.70 if emp_on else 1.0)
	base_w["range"] = float(base_w.get("range", 440.0)) + rng_add
	base_w["cnc4_emp_beam"] = emp_on
	b.weapon = base_w
	b.attack_range = float(base_w["range"])
	Effects.spawn_text(b.global_position, "EMP 瘫痪光束模式" if emp_on else "高能聚焦激光模式", Color(0.42, 0.90, 1.0) if emp_on else Color(1.0, 0.80, 0.35))
	Cnc4GdiFx.spawn_ability_cast_burst(b.global_position, Color(0.42, 0.90, 1.0, 0.92), 42.0)
	Ra2Sfx.play_voice(b.data, "select", b.global_position, 150)
	if b.battle != null and b.battle.selected_building == b:
		b.battle._emit_selection()
	return true

## ---- Falcon MLRS: Active Rocket Barrage ----
static func barrage_cd_left(b) -> float:
	if not is_instance_valid(b): return 0.0
	return maxf(0.0, float(b.special.get("cnc4_barrage_cd", 0.0)))

static func cast_falcon_barrage(b, target_pos := Vector2.INF) -> bool:
	if not AlliedAbilities.alive(b) or b.building_id != "C4GDI_FALCON" or b.under_construction or b.battle == null:
		return false
	if barrage_cd_left(b) > 0.01:
		return false
	var world = b.battle
	var center := target_pos
	if not center.is_finite():
		if is_instance_valid(b.attack_target):
			center = b.attack_target.global_position
		else:
			var best_d := 540.0
			for u in world.units:
				if AlliedAbilities.alive(u) and not BattleRequest.friendly(u.side, b.side) and u.embarked_in == null:
					var d: float = u.global_position.distance_to(b.global_position)
					if d < best_d:
						best_d = d
						center = u.global_position
			if not center.is_finite():
				for eb in world.buildings:
					if AlliedAbilities.alive(eb) and not BattleRequest.friendly(eb.side, b.side):
						var d2: float = eb.global_position.distance_to(b.global_position)
						if d2 < best_d:
							best_d = d2
							center = eb.global_position
			if not center.is_finite():
				center = b.global_position + Vector2(220.0, 0.0)
	b.special["cnc4_barrage_cd"] = BARRAGE_CD
	var dmg_each := 68.0 * (1.22 if Cnc4GdiAbilities.is_structure_upgraded(b) else 1.0)
	var parent: Node = world.projectiles_root if world.projectiles_root != null else world
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var offset := Vector2(cos(ang), sin(ang)) * (26.0 + float(i % 2) * 28.0)
		var w_barrage := {
			"name": "GDIStructureFRocketBarrage",
			"attack_type": "missile",
			"damage": dmg_each,
			"aoe": 55.0,
			"splash": 55.0,
			"projectile_speed": 840.0,
			"ra2_aa": true,
			"ra2_ag": true,
			"ra2_warhead": "HE",
			"cnc4_fx": "crawler_rocket",
			"cnc4_category": "ROCKET",
			"impact_sound": "CNC4_C4GDI_SANDSTORM_impact",
		}
		var b_muzzle: Vector2 = b._cnc4_model.muzzle_world_at(i) if (b._cnc4_model != null and b._cnc4_model.has_method("muzzle_world_at")) else (b.global_position + b.global_position.direction_to(center + offset) * (b.radius * 0.65))
		Cnc4GdiFx.fire_building_at(b, center + offset, b_muzzle, w_barrage)
		var p := Projectile.new()
		p.setup(b_muzzle, null, w_barrage, dmg_each, {}, b.side, b, true)
		p.target_point = center + offset
		parent.add_child(p)
	Ra2Sfx.play("CNC4_C4GDI_FALCON_fire", b.global_position)
	Effects.spawn_text(b.global_position, "猎鹰火箭弹幕 (×8)", Color(1.0, 0.72, 0.34))
	if world.selected_building == b:
		world._emit_selection()
	return true

## ---- Per-frame Building Tick ----
static func tick_building(b, delta: float) -> void:
	if not AlliedAbilities.alive(b): return
	if b.special.has("cnc4_stasis_left"):
		var sl := float(b.special["cnc4_stasis_left"]) - delta
		if sl <= 0.0: b.special.erase("cnc4_stasis_left")
		else: b.special["cnc4_stasis_left"] = sl
	if b.special.has("cnc4_stasis_cd"):
		var scd := float(b.special["cnc4_stasis_cd"]) - delta
		if scd <= 0.0: b.special.erase("cnc4_stasis_cd")
		else: b.special["cnc4_stasis_cd"] = scd
	if b.special.has("cnc4_barrage_cd"):
		var bcd := float(b.special["cnc4_barrage_cd"]) - delta
		if bcd <= 0.0: b.special.erase("cnc4_barrage_cd")
		else: b.special["cnc4_barrage_cd"] = bcd
	if b.building_id == "C4GDI_CRYSTAL_SHIELD" and not b.under_construction and not is_in_stasis(b) and b.battle != null:
		var acc := float(b.special.get("cnc4_shield_aura_acc", 0.0)) + delta
		if acc >= 0.75:
			b.special["cnc4_shield_aura_acc"] = 0.0
			var cap := SHIELD_AURA_CAP + (80.0 if Cnc4GdiAbilities.is_structure_upgraded(b) else 0.0)
			for u in b.battle.units:
				if AlliedAbilities.alive(u) and BattleRequest.friendly(u.side, b.side) and u.embarked_in == null:
					if u.global_position.distance_to(b.global_position) <= SHIELD_AURA_RADIUS + float(u.radius):
						var cur := float(u.special.get("cnc4_temp_shield", 0.0))
						var nxt := minf(cap, cur + 35.0)
						u.special["cnc4_temp_shield"] = nxt
						u.special["cnc4_temp_shield_max"] = maxf(float(u.special.get("cnc4_temp_shield_max", cap)), cap)
						u.special["cnc4_temp_shield_left"] = maxf(float(u.special.get("cnc4_temp_shield_left", 0.0)), 4.0)
						u.queue_redraw()
			var fx_acc := float(b.special.get("cnc4_shield_fx_acc", 0.0)) + 0.75
			if fx_acc >= 2.25:
				b.special["cnc4_shield_fx_acc"] = 0.0
				Cnc4GdiFx.spawn_repair_pulse(b.global_position, SHIELD_AURA_RADIUS, Color(0.32, 0.82, 1.0, 0.45))
			else:
				b.special["cnc4_shield_fx_acc"] = fx_acc
		else:
			b.special["cnc4_shield_aura_acc"] = acc
