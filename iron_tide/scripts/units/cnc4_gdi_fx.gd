class_name Cnc4GdiFx
extends RefCounted
## 100% Native C&C4 Tiberian Twilight weapon VFX, projectiles & state-machine driver:
## - EA Shaders/Laser.fx: FXGDILaser x FXEnergyBeam + FXGDILaser_Secondary x FXRailDistort02 (GDIVehicleAE.xml)
##   and FXObeliskLaser x FXLaserOverlay (GDIStructureD.xml)
## - Native C&C4 projectile textures (zero procedural draw_line fakes!):
##   * FXGDICannon / FXGDICannon_Veteran (GDICannonProjectiles.xml: Trooper, Hunter, Guardian, Crawlers)
##   * FXMissileStreak (GDIMissileMedium_TrailThin) + FXSmoke4x (GDIMissileMedium_Trail) + FXFireScroll (Orca & Missile Turret)
## - Native flipbooks & muzzle flashes: FXGDICannonFlash, FXPropaneBlast_6x6_02, FXFlamesOrange_6x6, FXArtilleryBlast02_6x6

const FX_DIR := "res://assets/cnc4/gdi/fx/"
const LASER_SHADER = preload("res://shaders/cnc4_laser.gdshader")
const ADD_SHADER = preload("res://shaders/cnc4_fx_additive.gdshader")

static var _tex_cache: Dictionary = {}
static var _add_mat_cache: Dictionary = {}
static var _layers: Dictionary = {}
static var _allow_headless_layer := false

static func _tex(name: String) -> Texture2D:
	if _tex_cache.has(name):
		return _tex_cache[name]
	var path := FX_DIR + name + ".png"
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[name] = t
	return t

static func _add_material(tint: Color, boost := 1.25) -> ShaderMaterial:
	var key := "%s:%.2f" % [tint.to_html(true), boost]
	if _add_mat_cache.has(key):
		return _add_mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = ADD_SHADER
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("boost", boost)
	_add_mat_cache[key] = m
	return m

static func projectile_material(fx_kind: String) -> ShaderMaterial:
	if fx_kind.is_empty():
		return null
	return _add_material(Color.WHITE, 1.35)

static func _layer() -> Cnc4FxLayer:
	if DisplayServer.get_name() == "headless" and not _allow_headless_layer:
		return null
	var host := Effects._host()
	if host == null or not is_instance_valid(host):
		return null
	var hid := host.get_instance_id()
	var existing = _layers.get(hid)
	if existing != null and is_instance_valid(existing) and existing.get_parent() == host:
		return existing
	var layer := Cnc4FxLayer.new()
	layer.name = "Cnc4NativeFxLayer"
	layer.z_as_relative = false
	layer.z_index = DepthLayers.FX + 2
	host.add_child(layer)
	_layers[hid] = layer
	return layer

static func _iso_angle(world_dir: Vector2) -> float:
	var sd := Iso.dir(world_dir)
	if sd.is_zero_approx():
		return 0.0
	return sd.angle()

# ------------------------------------------------------------------ 蓄力 / 移动 / 导弹尾烟状态机挂钩

## GDIVehicleAE.xml PREATTACK_A: 泰坦开火前在 fxweapon01 炮口生成原版三层蓄力粒子
static func tick_titan_chargeup(unit, muzzle: Vector2, delta: float) -> void:
	var layer := _layer()
	if layer == null:
		return
	var acc := float(unit.special.get("_cnc4_charge_acc", 0.0)) + delta
	if acc < 0.14:
		unit.special["_cnc4_charge_acc"] = acc
		return
	unit.special["_cnc4_charge_acc"] = 0.0
	layer.spawn_sprite("FXLenzFlare01", muzzle, 28.0, 14.0, 0.22, Color(0.45, 0.85, 1.0, 0.92), true, 1.4)
	layer.spawn_sprite("FXLenzFlare03", muzzle, 36.0, 8.0, 0.26, Color(0.65, 0.92, 1.0, 0.95), true, 1.45)
	for i in 2:
		var ang := randf() * TAU
		var vel := Vector2.from_angle(ang) * randf_range(26.0, 56.0)
		layer.spawn_sprite("FXEmbersLight_Blue", muzzle + Vector2.from_angle(ang) * 8.0, 12.0, 4.0, 0.24, Color(0.6, 0.9, 1.0, 0.95), true, 1.55, 1, 1, _iso_angle(vel), -vel)

## GDIVehicleV.xml MOVING: 猎手坦克移动扬尘 GDIWheelDustLight (FXArtilleryBlast_4x4)
static func tick_wheel_dust(unit, delta: float) -> void:
	var layer := _layer()
	if layer == null:
		return
	var acc := float(unit.special.get("_cnc4_dust_acc", 0.0)) + delta
	if acc < 0.22:
		unit.special["_cnc4_dust_acc"] = acc
		return
	unit.special["_cnc4_dust_acc"] = 0.0
	var back: Vector2 = -Vector2.from_angle(float(unit.hull_angle)) * (float(unit.radius) * 0.7)
	var upos: Vector2 = unit.global_position
	layer.spawn_sprite("FXArtilleryBlast_4x4", upos + back, 20.0, 38.0, 0.55, Color(0.76, 0.68, 0.54, 0.34), false, 1.0, 4, 4, randf() * TAU, back * 0.35)

## GDIMissileMedium_Trail: 导弹飞行途中周期生成原版 FXSmoke4x 尾烟团
static func tick_projectile_trail(proj, delta: float) -> void:
	var fx_kind := str(proj.cnc4_fx)
	if not (fx_kind in ["missile_turret", "orca_rocket", "crawler_rocket"]):
		return
	var layer := _layer()
	if layer == null:
		return
	var acc := float(proj.splinters.get("_cnc4_trail_acc", 0.0)) + delta
	if acc < 0.045:
		proj.splinters["_cnc4_trail_acc"] = acc
		return
	proj.splinters["_cnc4_trail_acc"] = 0.0
	var pos: Vector2 = proj.global_position
	var lift: float = -proj.presentation_lift(1.0)
	layer.spawn_sprite("FXSmoke4x", pos, 11.0, 26.0, 0.48, Color(0.68, 0.68, 0.68, 0.28), false, 1.0, 2, 2, randf() * TAU, Vector2.ZERO, lift)

# ------------------------------------------------------------------ 爬行者轨道空降、展开施工尘土 & 战地维修光环

static func spawn_crawler_drop_pod(pos: Vector2, crawler_class: String = "offense", beam_only := false) -> void:
	var layer := _layer()
	if layer == null:
		return
	var tint := Color(0.72, 0.90, 1.0, 1.0)
	if crawler_class == "defense":
		tint = Color(1.0, 0.82, 0.45, 1.0)
	elif crawler_class == "support":
		tint = Color(0.55, 0.98, 0.80, 1.0)
	var sky_offset := RA2Art.art_dir(Vector2(0.0, -460.0))
	layer.spawn_laser("FXGDILaser", "FXEnergyBeam", pos + sky_offset, pos, 26.0, 0.58, tint, 0.8, 0.22, 0.0, -2.4, 1.45, pos, pos)
	layer.spawn_laser("FXGDILaser_Secondary", "FXRailDistort02", pos + sky_offset, pos, 12.0, 0.52, tint, 2.5, 1.0, 0.75, 0.0, 1.30, pos, pos)
	layer.spawn_sprite("FXLenzFlare03", pos, 32.0, 96.0, 0.46, tint, true, 1.35, 1, 1, 0.0, Vector2.ZERO, 6.0)
	if DisplayServer.get_name() != "headless":
		var pod := Cnc4DropPod3D.new()
		if pod.setup(pos, crawler_class):
			pod.add_to_group("cnc4_droppods_3d")
			layer.attach_fx(pod)
	if not beam_only:
		spawn_crawler_land_fx(pos, crawler_class)

## EA GDIDropPod_Landing_* / GDICrawlerC_DeployDust: 爬行者触地瞬间脚底外扩烟尘冲击波（不糊住机身，完整展现后续 UT1 展墙升塔）
static func spawn_crawler_land_fx(pos: Vector2, crawler_class: String = "offense") -> void:
	var layer := _layer()
	if layer == null:
		return
	var tint := Color(0.68, 0.90, 1.0, 1.0)
	if crawler_class == "defense":
		tint = Color(1.0, 0.84, 0.48, 1.0)
	elif crawler_class == "support":
		tint = Color(0.55, 0.98, 0.80, 1.0)
	# 脚底四向外扩尘土团，留出中心清晰呈现爬行者本体变形
	for i in 6:
		var ang := TAU * float(i) / 6.0 + randf_range(-0.18, 0.18)
		var dir := Vector2.from_angle(ang)
		var p := pos + dir * randf_range(34.0, 54.0)
		layer.spawn_sprite("FXArtilleryBlast_4x4", p, 24.0, 56.0, 0.65, Color(0.76, 0.70, 0.58, 0.52), false, 1.0, 4, 4, randf() * TAU, dir * 58.0, 6.0)
	layer.spawn_sprite("FXFlamesOrange_6x6", pos, 34.0, 62.0, 0.34, Color(1.0, 0.88, 0.62, 0.72), true, 1.35, 6, 6, 0.0, Vector2.ZERO, 8.0)
	layer.spawn_sprite("FXLenzFlare01", pos, 76.0, 22.0, 0.36, tint, true, 1.55, 1, 1, 0.0, Vector2.ZERO, 4.0)
	spawn_repair_pulse(pos, 115.0, Color(tint.r, tint.g, tint.b, 0.72))
	_spawn_blue_sparks(layer, pos, Vector2.UP, 6)

## EA GDICrawlerB_DrillDust / GDICrawlerB_UnpackDust / GDIStructure Con_Small: 展开、收起或施工拔地期间的脚底持续尘土与焊花
static func tick_unpack_dust(actor, pos: Vector2, radius: float, delta: float, is_crawler := false) -> void:
	var layer := _layer()
	if layer == null:
		return
	var interval := 0.14 if is_crawler else 0.16
	var acc := float(actor.special.get("_cnc4_unpack_dust_acc", 0.0)) + delta
	if acc < interval:
		actor.special["_cnc4_unpack_dust_acc"] = acc
		return
	actor.special["_cnc4_unpack_dust_acc"] = 0.0
	var count := 2 if is_crawler else 1
	for i in count:
		var ang := randf() * TAU
		var dir := Vector2.from_angle(ang)
		var edge := pos + dir * (radius * randf_range(0.55, 0.92))
		var s0 := 18.0 if is_crawler else 14.0
		var s1 := 46.0 if is_crawler else 34.0
		layer.spawn_sprite("FXArtilleryBlast_4x4", edge, s0, s1, 0.52, Color(0.75, 0.69, 0.56, 0.46), false, 1.0, 4, 4, randf() * TAU, dir * randf_range(22.0, 44.0), 4.0)
	if randf() < 0.48:
		var spark_ang := randf() * TAU
		var sp := pos + Vector2.from_angle(spark_ang) * (radius * randf_range(0.25, 0.65))
		layer.spawn_sprite("FXEmbersLight_Blue", sp, 10.0, 4.0, 0.28, Color(0.62, 0.92, 1.0, 0.95), true, 1.55, 1, 1, spark_ang, Vector2.from_angle(spark_ang) * 42.0 + Vector2(0, -18.0), -8.0)

## 爬行者基地正在生产单位或建造防御塔时的机库构建脉冲与蓝白焊接火花
static func tick_crawler_build_fx(actor, pos: Vector2, radius: float, delta: float) -> void:
	var layer := _layer()
	if layer == null:
		return
	var acc := float(actor.special.get("_cnc4_build_fx_acc", 0.0)) + delta
	if acc < 0.34:
		actor.special["_cnc4_build_fx_acc"] = acc
		return
	actor.special["_cnc4_build_fx_acc"] = 0.0
	var bay_off := Vector2(randf_range(-radius * 0.28, radius * 0.28), randf_range(-radius * 0.16, radius * 0.22))
	var sp := pos + bay_off
	layer.spawn_sprite("FXLenzFlare01", sp, 26.0, 8.0, 0.28, Color(0.45, 0.88, 1.0, 0.85), true, 1.45, 1, 1, 0.0, Vector2.ZERO, -16.0)
	for i in 2:
		var ang := randf() * TAU
		var vel := Vector2.from_angle(ang) * randf_range(24.0, 52.0) + Vector2(0, -24.0)
		layer.spawn_sprite("FXEmbersLight_Blue", sp, 9.0, 3.0, 0.26, Color(0.58, 0.92, 1.0, 0.95), true, 1.55, 1, 1, _iso_angle(vel), vel, -14.0)

## 防御爬行者远程部署防御塔时的 GDI 构建能量光束
static func spawn_build_beam(from_pos: Vector2, to_pos: Vector2) -> void:
	var layer := _layer()
	if layer == null:
		return
	var start := from_pos + RA2Art.art_dir(Vector2(0.0, -34.0))
	var tint := Color(0.45, 0.88, 1.0, 0.95)
	layer.spawn_laser("FXGDILaser", "FXEnergyBeam", start, to_pos, 16.0, 0.62, tint, 0.9, 0.25, 0.0, -2.2, 1.45, from_pos, to_pos)
	layer.spawn_sprite("FXLenzFlare01", to_pos, 48.0, 14.0, 0.42, tint, true, 1.55, 1, 1, 0.0, Vector2.ZERO, -6.0)
	_spawn_blue_sparks(layer, to_pos, Vector2.UP, 5)

static func spawn_heal_pulse(pos: Vector2, radius: float, is_support := false) -> void:
	var col := Color(0.32, 0.96, 0.65, 0.72) if is_support else Color(0.45, 0.86, 1.0, 0.65)
	spawn_repair_pulse(pos, radius, col)

static func spawn_repair_pulse(pos: Vector2, radius: float, col: Color) -> void:
	var layer := _layer()
	if layer == null:
		return
	var ring := Cnc4HealRing.new()
	ring.setup(pos, radius, col)
	layer.attach_fx(ring)

# ------------------------------------------------------------------ 受损烟火 & 死亡/摧毁动画（EA XML 完整复刻）

## EA REALLYDAMAGED / DAMAGED: HP <= 50% 冒原版 FXSmoke4x 黑烟；HP <= 28% 加冒 FXFlamesOrange_6x6 烈焰与火星
static func tick_damage_fx(actor, pos: Vector2, radius: float, hp_frac: float, delta: float, lift := 0.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	var interval := 0.16 if hp_frac <= 0.28 else 0.34
	var acc := float(actor.special.get("_cnc4_dmg_acc", 0.0)) + delta
	if acc < interval:
		actor.special["_cnc4_dmg_acc"] = acc
		return
	actor.special["_cnc4_dmg_acc"] = 0.0
	var jitter := Vector2(randf_range(-radius * 0.45, radius * 0.45), randf_range(-radius * 0.35, radius * 0.35))
	var sp := pos + jitter
	var slift := -lift - radius * 0.28
	var s_scale := clampf(radius / 22.0, 0.75, 2.1)
	layer.spawn_sprite("FXSmoke4x", sp, 18.0 * s_scale, 44.0 * s_scale, 0.85, Color(0.24, 0.24, 0.26, 0.58), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -24.0), slift)
	if hp_frac <= 0.28:
		layer.spawn_sprite("FXFlamesOrange_6x6", sp, 18.0 * s_scale, 32.0 * s_scale, 0.48, Color(1.0, 0.84, 0.52, 0.95), true, 1.45, 6, 6, 0.0, Vector2(0, -10.0), slift)
		if randf() < 0.45:
			_spawn_blue_sparks(layer, sp, Vector2.UP, 2)

## 多层原版 C&C4 死亡大爆炸（FXArtilleryBlast02_6x6 + FXFlamesOrange_6x6 + FXPropaneBlast_6x6_02 + FXLenzFlare04）
static func spawn_death_explosion(pos: Vector2, scale := 1.0, screen_lift := 0.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	layer.spawn_sprite("FXArtilleryBlast02_6x6", pos, 46.0 * scale, 108.0 * scale, 0.78, Color(0.86, 0.82, 0.76, 0.86), false, 1.0, 6, 6, 0.0, Vector2(0, -18.0), screen_lift - 10.0 * scale)
	layer.spawn_sprite("FXFlamesOrange_6x6", pos, 48.0 * scale, 96.0 * scale, 0.54, Color(1.0, 0.88, 0.65, 1.0), true, 1.55, 6, 6, 0.0, Vector2(0, -8.0), screen_lift - 12.0 * scale)
	layer.spawn_sprite("FXPropaneBlast_6x6_02", pos, 32.0 * scale, 68.0 * scale, 0.40, Color(0.55, 0.85, 1.0, 0.92), true, 1.45, 6, 6, 0.0, Vector2.ZERO, screen_lift - 6.0 * scale)
	layer.spawn_sprite("FXLenzFlare04", pos, 76.0 * scale, 22.0 * scale, 0.34, Color(1.0, 0.82, 0.44, 1.0), true, 1.75, 1, 1, 0.0, Vector2.ZERO, screen_lift - 10.0 * scale)
	layer.spawn_sprite("FXSmoke4x", pos, 36.0 * scale, 92.0 * scale, 1.15, Color(0.22, 0.22, 0.24, 0.62), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -28.0), screen_lift - 14.0 * scale)
	_spawn_blue_sparks(layer, pos, Vector2.UP, clampi(int(round(5.0 * scale)), 3, 12))

## 单位死亡演出：接管已就绪 3D 骨骼模型播放原版 DIEA/DIEB/DIEC 倒地/崩塌、空军螺旋坠毁或载具焦黑爆碎
static func spawn_unit_death(unit) -> bool:
	var layer := _layer()
	if layer == null:
		return false
	var model = unit._ra3_model
	if model == null or not is_instance_valid(model):
		spawn_death_explosion(unit.global_position, clampf(float(unit.radius) / 18.0, 0.7, 2.2))
		return true
	unit._ra3_model = null
	model._cnc4_detached = true
	model.set_process(false)
	model.set_cnc4_damaged(true)
	var parent: Node = model.get_parent()
	if parent != null:
		parent.remove_child(model)
	var corpse := Cnc4UnitDeathNode.new()
	corpse.setup(model, unit.unit_id, unit.global_position, float(unit.radius), bool(unit.is_air), float(unit._visual_lift()) if unit.is_air else 0.0, float(unit.hull_angle), unit._col)
	layer.attach_fx(corpse)
	return true

## 建筑摧毁演出：接管 3D 建筑模型切换破损贴图 + 震动倾塌下沉 + 3~5 次连环 6x6 殉爆 + 原版 3D 物理残骸炸飞
static func spawn_building_death(building) -> bool:
	var layer := _layer()
	if layer == null:
		return false
	var model = building._cnc4_model
	if model == null or not is_instance_valid(model):
		spawn_death_explosion(building.global_position, clampf(float(building.radius) / 24.0, 1.2, 2.6))
		return true
	building._cnc4_model = null
	model._detached = true
	model.set_process(false)
	model.set_damaged(true)
	var parent: Node = model.get_parent()
	if parent != null:
		parent.remove_child(model)
	var collapse := Cnc4BuildingDeathNode.new()
	collapse.setup(model, building.building_id, building.global_position, float(building.radius), building._col)
	layer.attach_fx(collapse)
	return true

# ------------------------------------------------------------------ 单位与建筑开火原版特效

static func fire_unit(unit, target, muzzle: Vector2, _barrel_idx: int, miss_override := Vector2.INF) -> void:
	var fx_kind := str(unit.weapon.get("cnc4_fx", ""))
	if fx_kind.is_empty():
		return
	unit.special["cnc4_fire_anim"] = 0.52
	unit.special["cnc4_recoil"] = 1.0
	unit.special["cnc4_barrel"] = (int(unit.special.get("cnc4_barrel", 0)) + 1) % 2
	unit.special["_cnc4_charge_acc"] = 0.0
	var is_miss := miss_override.is_finite()
	var end: Vector2 = miss_override if is_miss else (Effects.hit_position(target) if is_instance_valid(target) else muzzle + Vector2.from_angle(float(unit.turret_angle)) * 160.0)
	var extra_muzzle := Vector2.INF
	var elite := int(unit.veteran_level) >= 2
	var twin_laser := elite or Cnc4GdiAbilities.is_active(unit, "allied_cnc4_twin_laser")
	if fx_kind == "titan_laser":
		if unit._ra3_model != null and unit._ra3_model.has_method("bone_world"):
			# GDIVehicleAE.xml: base Titan MKII fires single primary laser from fxweapon01;
			# USER_1 crate/elite or active Q Twin Overcharge Laser unlocks 2nd barrel fxweapon02.
			muzzle = unit._ra3_model.bone_world("FXWEAPON01")
			if twin_laser:
				extra_muzzle = unit._ra3_model.bone_world("FXWEAPON02")
		if is_miss:
			impact_miss_at(end, "titan_laser")
			if is_instance_valid(target):
				spawn_miss_popup(target.global_position)
		else:
			Cnc4GdiAbilities.on_titan_laser_fire(unit, target, muzzle, end, twin_laser)
	var strong_cnt := Cnc4GdiAbilities.is_strong_counter(unit.weapon, target)
	_emit_fire(fx_kind, muzzle, end, target, unit.weapon, extra_muzzle, elite or strong_cnt or Cnc4GdiAbilities.is_active(unit, "allied_cnc4_overcharge") or Cnc4GdiAbilities.is_active(unit, "allied_cnc4_twin_laser"))

static func spawn_miss_popup(world_pos: Vector2) -> void:
	var layer := _layer()
	if layer == null:
		return
	var pop := Cnc4MissPopupNode.new()
	pop.position = world_pos
	layer.attach_fx(pop)

static func impact_miss_at(pos: Vector2, fx_kind: String) -> void:
	var layer := _layer()
	if layer == null:
		return
	if fx_kind == "titan_laser":
		# EA GDIVehicleAE.xml: HitGroundFX="FX_GDILaser_Medium_Miss"
		layer.spawn_sprite("FXLenzFlare01", pos, 32.0, 12.0, 0.24, Color(0.55, 0.82, 1.0, 0.95), true, 1.45)
		layer.spawn_sprite("FXSmoke4x", pos, 16.0, 38.0, 0.55, Color(0.70, 0.68, 0.62, 0.48), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -14.0))
		_spawn_blue_sparks(layer, pos, Vector2.UP, 4)
	elif fx_kind in ["orca_rocket", "missile_turret", "crawler_rocket"]:
		layer.spawn_sprite("FXFlamesOrange_6x6", pos, 18.0, 36.0, 0.32, Color(1.0, 0.80, 0.45, 0.85), true, 1.35, 6, 6)
		layer.spawn_sprite("FXSmoke4x", pos, 18.0, 46.0, 0.62, Color(0.72, 0.70, 0.65, 0.52), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -16.0))
	else:
		# Overshoot ground dust & ricochet sparks
		layer.spawn_sprite("FXSmoke4x", pos, 16.0, 40.0, 0.52, Color(0.76, 0.72, 0.64, 0.55), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -12.0))
		_spawn_blue_sparks(layer, pos, Vector2.UP, 3)

static func fire_building(building, target, muzzle: Vector2) -> void:
	var fx_kind := str(building.weapon.get("cnc4_fx", ""))
	if fx_kind.is_empty():
		return
	var exhaust := Vector2.INF
	if building._cnc4_model != null:
		building._cnc4_model.trigger_fire()
		if fx_kind == "missile_turret":
			exhaust = building._cnc4_model.exhaust_world()
	var end := Effects.hit_position(target) if is_instance_valid(target) else muzzle + Vector2(100.0, 0.0)
	_emit_fire(fx_kind, muzzle, end, target, building.weapon, exhaust, false)

static func _emit_fire(fx_kind: String, muzzle: Vector2, end: Vector2, target, weapon: Dictionary, extra_pos: Vector2, elite: bool) -> void:
	var layer := _layer()
	if layer == null:
		return
	var dir := muzzle.direction_to(end)
	if dir.is_zero_approx():
		dir = Vector2.RIGHT
	var screen_ang := _iso_angle(dir)
	match fx_kind:
		"titan_laser":
			# Strict EA GDIVehicleAE.xml LaserDraw:
			#   Primary:   FXGDILaser (VTile=0.8) x FXEnergyBeam (VTile=0.18), Width=20
			#   Secondary: FXGDILaser_Secondary (VTile=3.0, VScroll=0.75) x FXRailDistort02 (VTile=1.0), Width=10
			var origins: Array[Vector2] = [muzzle]
			if extra_pos.is_finite() and extra_pos.distance_to(muzzle) > 2.0:
				origins.append(extra_pos)
			var tex1 := "FXGDILaser_Veteran" if elite else "FXGDILaser"
			var tex1_sec := "FXGDILaser_Veteran_Secondary" if elite else "FXGDILaser_Secondary"
			for orig in origins:
				layer.spawn_laser(tex1, "FXEnergyBeam", orig, end, 22.0, 0.34, Color.WHITE, 0.8, 0.24, 0.0, -1.6, 1.55)
				layer.spawn_laser(tex1_sec, "FXRailDistort02", orig, end, 11.0, 0.30, Color.WHITE, 3.0, 1.0, 0.75, 0.0, 1.35)
				layer.spawn_sprite("FXPropaneBlast_6x6_02", orig, 22.0, 34.0, 0.26, Color(0.42, 0.78, 1.0, 0.95), true, 1.35, 6, 6, screen_ang)
				layer.spawn_sprite("FXLenzFlare01", orig, 38.0, 14.0, 0.24, Color(0.35, 0.65, 1.0, 1.0), true, 1.55)
				_spawn_blue_sparks(layer, orig, dir, 4)
			layer.spawn_sprite("FXPropaneBlast_6x6_02", end, 26.0, 48.0, 0.34, Color(0.42, 0.78, 1.0, 0.95), true, 1.4, 6, 6)
			layer.spawn_sprite("FXLenzFlare01", end, 44.0, 16.0, 0.30, Color(0.45, 0.75, 1.0, 1.0), true, 1.6)
			layer.spawn_sprite("FXSmokeBallB", end, 16.0, 32.0, 0.50, Color(0.32, 0.34, 0.38, 0.45), false, 1.0, 6, 6, randf() * TAU, Vector2(0, -18))
			_spawn_blue_sparks(layer, end, -dir, 5)
		"trooper_cannon", "rail_rifle", "heavy_cannon", "guardian_cannon", "artillery_cannon":
			# Strict EA FX_GDIVehicleVCannon / FX_GDI_Heavy_CannonDust / FX_GDI_ArtilleryFire:
			# GDICannon_Med_GunMuzzleFlash (TWO_QUADS electric cobalt-blue cone: 0.094, 0.310, 0.804 -> 0.329, 0.455, 0.875)
			# + GDICannon_Med_GunFlash (bright white-blue core) + FXSmoke4x (heavy)
			var scale := 0.78 if fx_kind in ["trooper_cannon", "rail_rifle"] else (1.45 if fx_kind in ["guardian_cannon", "artillery_cannon"] else 1.15)
			var cone_center := muzzle + dir * (16.0 * scale)
			var flash_tint := Color(0.86, 0.56, 1.0, 1.0) if elite else Color(0.35, 0.62, 1.0, 1.0)
			layer.spawn_sprite("FXGDICannonFlash", cone_center, 48.0 * scale, 62.0 * scale, 0.20, flash_tint, true, 1.65, 1, 1, screen_ang + PI)
			layer.spawn_sprite("FXGDICannonFlash", cone_center + dir * (6.0 * scale), 36.0 * scale, 48.0 * scale, 0.16, Color(0.85, 0.95, 1.0, 0.95), true, 1.55, 1, 1, screen_ang + PI + 0.12)
			layer.spawn_sprite("FXLenzFlare01", muzzle, 34.0 * scale, 12.0 * scale, 0.18, flash_tint, true, 1.65)
			layer.spawn_sprite("FXFireScroll2", muzzle + dir * (6.0 * scale), 18.0 * scale, 28.0 * scale, 0.18, Color(0.75, 0.90, 1.0, 0.92), true, 1.4, 4, 4, screen_ang)
			if fx_kind in ["guardian_cannon", "artillery_cannon"]:
				layer.spawn_sprite("FXSmoke4x", muzzle + dir * 16.0, 24.0, 52.0, 0.56, Color(0.80, 0.76, 0.68, 0.50), false, 1.0, 2, 2, randf() * TAU, dir * 32.0)
			if fx_kind == "artillery_cannon":
				layer.spawn_sprite("FXFlamesOrange_6x6", muzzle + dir * 10.0, 28.0, 42.0, 0.34, Color(1.0, 0.88, 0.65, 0.95), true, 1.4, 6, 6)
		"missile_turret", "orca_rocket", "crawler_rocket":
			# Strict EA GDIStructureD.xml (FXObeliskLaser VTile=0.5 x FXLaserOverlay VTile=0.03)
			# + GDIAircraftA.xml (FX_GDIRocketLightFire) + GDICrawlerC.xml (FX_GDIRocketCrawlerFire)
			if fx_kind == "missile_turret":
				layer.spawn_laser("FXObeliskLaser", "FXLaserOverlay", muzzle, end, 14.0, 0.28, Color.WHITE, 0.5, 0.18, 0.2, 1.0, 1.45)
				layer.spawn_sprite("FXLenzFlare04", muzzle, 34.0, 14.0, 0.22, Color(1.0, 0.72, 0.35, 1.0), true, 1.55)
				layer.spawn_sprite("FXFireScroll", muzzle + dir * 6.0, 18.0, 28.0, 0.22, Color(1.0, 0.70, 0.28, 0.95), true, 1.4, 4, 4, screen_ang)
				if extra_pos.is_finite():
					layer.spawn_sprite("FXFireScroll", extra_pos, 18.0, 28.0, 0.24, Color(1.0, 0.62, 0.24, 0.92), true, 1.35, 4, 4, screen_ang + PI)
					layer.spawn_sprite("FXSmoke4x", extra_pos, 18.0, 38.0, 0.48, Color(0.75, 0.74, 0.72, 0.50), false, 1.0, 2, 2, randf() * TAU, -dir * 26.0)
			else:
				layer.spawn_sprite("FXGDICannonFlash", muzzle + dir * 12.0, 34.0, 42.0, 0.18, Color(1.0, 0.84, 0.52, 0.98), true, 1.4, 1, 1, screen_ang + PI)
				layer.spawn_sprite("FXLenzFlare04", muzzle, 30.0, 12.0, 0.20, Color(1.0, 0.74, 0.36, 0.98), true, 1.5)

## 100% 原生 C&C4 贴图弹体渲染（彻底淘汰 draw_line 假弹丸）：已处于 Projectile._draw() 的 Iso.begin(self) 直立空间内
static func draw_projectile(proj: Node2D, fx_kind: String, heading: Vector2, lift: float, elite := false) -> bool:
	if fx_kind.is_empty():
		return false
	var sd := Iso.dir(heading)
	if sd.is_zero_approx():
		sd = Vector2.RIGHT
	else:
		sd = sd.normalized()
	var head := Vector2(0.0, lift)
	var perp := Vector2(-sd.y, sd.x)
	var origin = proj.splinters.get("cnc4_origin", Vector2.INF) if proj.get("splinters") is Dictionary else Vector2.INF
	var has_origin := origin is Vector2 and (origin as Vector2).is_finite()
	var traveled_px := Iso.dir(proj.global_position - (origin as Vector2)).length() if has_origin else 9999.0
	var rem_px := Iso.dir(proj.target_point - proj.global_position).length() if proj.get("target_point") is Vector2 else 9999.0
	var has_3d := proj.get("splinters") is Dictionary and bool(proj.splinters.get("cnc4_has_3d", false))
	match fx_kind:
		"trooper_cannon", "rail_rifle", "heavy_cannon", "guardian_cannon", "artillery_cannon":
			# GDICannonProjectiles.xml: 3D W3DMesh FXGDICANNON / _VETERAN is rendered by Cnc4Projectile3D!
			# Only draw a crisp muzzle-clamped glow tail behind the 3D bolt (or fallback bolt in headless/no-3D).
			var tex_name := "FXGDICannon_Veteran" if elite else "FXGDICannon"
			var tex := _tex(tex_name)
			if tex == null:
				return false
			var len_px := 36.0 if fx_kind in ["trooper_cannon", "rail_rifle"] else (68.0 if fx_kind in ["guardian_cannon", "artillery_cannon"] else 54.0)
			var half_w := 6.5 if fx_kind in ["trooper_cannon", "rail_rifle"] else (12.0 if fx_kind in ["guardian_cannon", "artillery_cannon"] else 9.5)
			var back_len := minf(len_px, traveled_px) if has_origin else len_px
			var min_front := minf(len_px * 0.42, minf(22.0, maxf(8.0, rem_px)))
			var front_len := maxf(0.0, min_front - back_len) if has_origin else 0.0
			var tip := head + sd * front_len
			var tail := head - sd * back_len
			var span_len := maxf(1.0, tip.distance_to(tail))
			if not has_3d:
				var pts := PackedVector2Array([
					tail - perp * half_w,
					tip - perp * half_w,
					tip + perp * half_w,
					tail + perp * half_w,
				])
				var uvs := PackedVector2Array([
					Vector2(0.0, 1.0),
					Vector2(0.0, 0.0),
					Vector2(1.0, 0.0),
					Vector2(1.0, 1.0),
				])
				var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
				proj.draw_polygon(pts, cols, uvs, tex)
			else:
				# Crisp additive energy wake trailing behind the 3D FXGDICANNON mesh
				var wake_pts := PackedVector2Array([
					tail - perp * (half_w * 0.62),
					head - perp * (half_w * 0.62),
					head + perp * (half_w * 0.62),
					tail + perp * (half_w * 0.62),
				])
				var wake_uvs := PackedVector2Array([Vector2(0.0, 1.0), Vector2(0.0, 0.35), Vector2(1.0, 0.35), Vector2(1.0, 1.0)])
				var wc_h := Color(0.82, 0.56, 1.0, 0.72) if elite else Color(0.45, 0.80, 1.0, 0.72)
				var wc_t := Color(wc_h.r, wc_h.g, wc_h.b, 0.0)
				proj.draw_polygon(wake_pts, PackedColorArray([wc_t, wc_h, wc_h, wc_t]), wake_uvs, tex)
			var flare := _tex("FXLenzFlare01")
			if flare != null:
				var fsz := half_w * 2.1
				proj.draw_texture_rect(flare, Rect2(tip - sd * (span_len * 0.14) - Vector2(fsz, fsz) * 0.5, Vector2(fsz, fsz)), false, Color(0.75, 0.55, 1.0, 0.85) if elite else Color(0.55, 0.82, 1.0, 0.85))
			return true
		"missile_turret", "orca_rocket", "crawler_rocket":
			# GDIAircraftAProps.xml / GDIStructureDProps.xml:
			#   GDIRocketMedium + GDIMissileMedium_TrailThin (FXMissileStreak, Color R=0.11 G=0.47 B=0.91) + FXFireScroll + FXLenzFlare04
			var streak := _tex("FXMissileStreak")
			var flame := _tex("FXFireScroll")
			var flare := _tex("FXLenzFlare04")
			if streak == null:
				return false
			var is_turret := fx_kind == "missile_turret"
			var len_s := 44.0 if is_turret else 34.0
			var hw_s := 5.5 if is_turret else 4.5
			var back_s := minf(len_s, traveled_px) if has_origin else len_s
			var front_s := maxf(0.0, minf(12.0, maxf(6.0, rem_px)) - back_s) if has_origin else 0.0
			var tip_s := head + sd * front_s
			var tail_s := head - sd * back_s
			var pts := PackedVector2Array([
				tail_s - perp * hw_s,
				tip_s - perp * hw_s,
				tip_s + perp * hw_s,
				tail_s + perp * hw_s,
			])
			var uvs := PackedVector2Array([
				Vector2(0.0, 1.0),
				Vector2(0.0, 0.0),
				Vector2(1.0, 0.0),
				Vector2(1.0, 1.0),
			])
			# EA GDIMissileMedium_TrailThin authentic GDI ice-blue streak tint (0.114, 0.471, 0.906) x ColorScale 2
			var c_head := Color(0.28, 0.78, 1.0, 0.95)
			var c_tail := Color(0.10, 0.35, 0.85, 0.15)
			proj.draw_polygon(pts, PackedColorArray([c_tail, c_head, c_head, c_tail]), uvs, streak)
			if flame != null:
				var f_len := minf(18.0 if is_turret else 14.0, maxf(1.0, tip_s.distance_to(tail_s)))
				var f_hw := 5.5 if is_turret else 4.5
				var f_tail := tip_s - sd * f_len
				var f_pts := PackedVector2Array([
					f_tail - perp * f_hw,
					tip_s - perp * f_hw,
					tip_s + perp * f_hw,
					f_tail + perp * f_hw,
				])
				var f_idx := posmod(int(floor(maxf(0.0, Projectile.DEFAULT_LIFETIME - float(proj.life)) * 24.0)), 16)
				var fu0 := float(f_idx % 4) * 0.25
				var fv0 := float(int(f_idx / 4)) * 0.25
				var f_uvs := PackedVector2Array([
					Vector2(fu0, fv0 + 0.25),
					Vector2(fu0, fv0),
					Vector2(fu0 + 0.25, fv0),
					Vector2(fu0 + 0.25, fv0 + 0.25),
				])
				proj.draw_polygon(f_pts, PackedColorArray([Color(1.0, 0.62, 0.2, 0.3), Color(1.0, 0.9, 0.55, 1.0), Color(1.0, 0.9, 0.55, 1.0), Color(1.0, 0.62, 0.2, 0.3)]), f_uvs, flame)
			if flare != null:
				var msz := 20.0 if is_turret else 16.0
				proj.draw_texture_rect(flare, Rect2(tip_s - Vector2(msz, msz) * 0.5, Vector2(msz, msz)), false, Color(1.0, 0.84, 0.52, 0.95))
			return true
	return false

## 弹体命中原版 C&C4 爆炸序列帧（FXFlamesOrange_6x6 + FXArtilleryBlast02_6x6 + FXLenzFlare04）
static func impact_at(fx_kind: String, pos: Vector2, aoe := 0.0, impact_sound := "") -> bool:
	if not impact_sound.is_empty():
		Ra2Sfx.play(impact_sound, pos)
	var layer := _layer()
	if layer == null:
		return false
	if fx_kind in ["trooper_cannon", "rail_rifle"]:
		layer.spawn_sprite("FXPropaneBlast_6x6_02", pos, 18.0, 36.0, 0.28, Color(0.42, 0.82, 1.0, 0.95), true, 1.45, 6, 6)
		layer.spawn_sprite("FXLenzFlare01", pos, 32.0, 12.0, 0.24, Color(0.55, 0.88, 1.0, 1.0), true, 1.6)
		layer.spawn_sprite("FXSmokeBallB", pos, 14.0, 26.0, 0.40, Color(0.42, 0.46, 0.52, 0.42), false, 1.0, 6, 6, randf() * TAU, Vector2(0, -12))
		_spawn_blue_sparks(layer, pos, Vector2.UP, 4)
		return true
	var scale := 1.40 if fx_kind in ["guardian_cannon", "artillery_cannon"] else 1.12
	if aoe > 35.0:
		scale = maxf(scale, clampf(aoe / 36.0, 1.0, 1.75))
	layer.spawn_sprite("FXArtilleryBlast02_6x6", pos, 34.0 * scale, 68.0 * scale, 0.62, Color(0.88, 0.84, 0.78, 0.80), false, 1.0, 6, 6, 0.0, Vector2(0, -14.0), -6.0 * scale)
	layer.spawn_sprite("FXFlamesOrange_6x6", pos, 36.0 * scale, 58.0 * scale, 0.42, Color(1.0, 0.90, 0.72, 1.0), true, 1.5, 6, 6, 0.0, Vector2.ZERO, -8.0 * scale)
	layer.spawn_sprite("FXPropaneBlast_6x6_02", pos, 24.0 * scale, 42.0 * scale, 0.30, Color(0.52, 0.84, 1.0, 0.92), true, 1.45, 6, 6)
	layer.spawn_sprite("FXLenzFlare04", pos, 48.0 * scale, 16.0 * scale, 0.24, Color(1.0, 0.82, 0.44, 1.0), true, 1.65)
	return true

static func _spawn_blue_sparks(layer: Cnc4FxLayer, pos: Vector2, base_dir: Vector2, count: int) -> void:
	for i in count:
		var ang := base_dir.angle() + randf_range(-0.9, 0.9)
		var wvel := Vector2.from_angle(ang) * randf_range(45.0, 115.0)
		layer.spawn_sprite("FXEmbersLight_Blue", pos, 14.0, 5.0, randf_range(0.22, 0.38), Color(0.55, 0.92, 1.0, 1.0), true, 1.65, 1, 1, _iso_angle(wvel), wvel)


# ------------------------------------------------------------------ 内部原生贴图渲染层

class Cnc4FxLayer:
	extends Node2D

	func _init() -> void:
		# Container lives at world origin (0, 0); opt out of whole-layer FogOfWar culling
		# and filter each child FX by its real world position / endpoints instead.
		add_to_group(&"per_piece_fog_visibility")

	func _world():
		var p := get_parent()
		if p == null:
			return null
		var w := p.get_parent()
		return w if (w != null and w.has_method("position_visible_to")) else null

	func _child_visible(child: Node, world) -> bool:
		if world == null:
			return true
		if child is Cnc4LaserNode:
			var ln := child as Cnc4LaserNode
			return world.position_visible_to("ally", ln._sight_from) or world.position_visible_to("ally", ln._sight_to)
		if child is Node2D:
			return world.position_visible_to("ally", (child as Node2D).global_position)
		return true

	func attach_fx(node: CanvasItem) -> void:
		add_child(node)
		node.visible = _child_visible(node, _world())

	func _process(_delta: float) -> void:
		if get_child_count() == 0:
			return
		var world = _world()
		if world == null:
			return
		for child in get_children():
			if child is CanvasItem:
				(child as CanvasItem).visible = _child_visible(child, world)

	func spawn_laser(tex1_name: String, tex2_name: String, from_pos: Vector2, to_pos: Vector2, width: float, duration: float, tint: Color, v_tile1 := 0.8, v_tile2 := 0.25, v_scroll1 := 0.0, v_scroll2 := -1.6, emissive := 1.45, sight_from := Vector2.INF, sight_to := Vector2.INF) -> void:
		var t1 := Cnc4GdiFx._tex(tex1_name)
		var t2 := Cnc4GdiFx._tex(tex2_name)
		if t1 == null:
			return
		var beam := Cnc4LaserNode.new()
		beam.setup(t1, t2 if t2 != null else t1, from_pos, to_pos, width, duration, tint, v_tile1, v_tile2, v_scroll1, v_scroll2, emissive, sight_from, sight_to)
		attach_fx(beam)

	func spawn_sprite(tex_name: String, pos: Vector2, size0: float, size1: float, duration: float, tint: Color, additive: bool, boost := 1.25, cols := 1, rows := 1, rot := 0.0, vel := Vector2.ZERO, screen_lift := 0.0) -> void:
		var tex := Cnc4GdiFx._tex(tex_name)
		if tex == null:
			return
		var fx := Cnc4FlipSprite.new()
		fx.setup(tex, pos, size0, size1, duration, tint, additive, boost, cols, rows, rot, vel, screen_lift)
		attach_fx(fx)


class Cnc4LaserNode:
	extends Node2D
	var _mat: ShaderMaterial
	var _tex1: Texture2D
	var _world_delta := Vector2.RIGHT
	var _sight_from := Vector2.ZERO
	var _sight_to := Vector2.ZERO
	var _width := 20.0
	var _age := 0.0
	var _dur := 0.32

	func setup(t1: Texture2D, t2: Texture2D, from_pos: Vector2, to_pos: Vector2, width: float, duration: float, tint: Color, v_tile1: float, v_tile2: float, v_scroll1: float, v_scroll2: float, emissive: float, sight_from := Vector2.INF, sight_to := Vector2.INF) -> void:
		_tex1 = t1
		_world_delta = to_pos - from_pos
		_sight_from = sight_from if sight_from.is_finite() else from_pos
		_sight_to = sight_to if sight_to.is_finite() else to_pos
		var screen_len := maxf(8.0, Iso.dir(_world_delta).length())
		_width = width
		_dur = maxf(0.06, duration)
		position = from_pos
		rotation = 0.0
		_mat = ShaderMaterial.new()
		_mat.shader = Cnc4GdiFx.LASER_SHADER
		_mat.set_shader_parameter("tex1", t1)
		_mat.set_shader_parameter("tex2", t2)
		_mat.set_shader_parameter("v_tile1", maxf(0.4, (screen_len / 180.0) * v_tile1))
		_mat.set_shader_parameter("v_tile2", maxf(0.15, (screen_len / 180.0) * v_tile2))
		_mat.set_shader_parameter("v_scroll1", v_scroll1)
		_mat.set_shader_parameter("v_scroll2", v_scroll2)
		_mat.set_shader_parameter("emissive", emissive)
		_mat.set_shader_parameter("tint", tint)
		_mat.set_shader_parameter("opacity", 1.0)
		material = _mat

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		_age += delta
		if _age >= _dur:
			queue_free()
			return
		var frac := _age / _dur
		var alpha := 1.0 if frac < 0.35 else clampf(1.0 - (frac - 0.35) / 0.65, 0.0, 1.0)
		_mat.set_shader_parameter("elapsed", _age)
		_mat.set_shader_parameter("opacity", alpha)
		queue_redraw()

	func _draw() -> void:
		if _tex1 == null:
			return
		Iso.begin(self)
		var span := Iso.dir(_world_delta)
		var slen := maxf(4.0, span.length())
		var fwd := span / slen
		var perp := Vector2(-fwd.y, fwd.x) * (_width * 0.5)
		var pts := PackedVector2Array([-perp, span - perp, span + perp, perp])
		var uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
		draw_polygon(pts, cols, uvs, _tex1)


class Cnc4FlipSprite:
	extends Node2D
	var _tex: Texture2D
	var _size0 := 24.0
	var _size1 := 36.0
	var _dur := 0.3
	var _age := 0.0
	var _tint := Color.WHITE
	var _cols := 1
	var _rows := 1
	var _rot := 0.0
	var _vel := Vector2.ZERO
	var _screen_lift := 0.0

	func setup(tex: Texture2D, pos: Vector2, size0: float, size1: float, duration: float, tint: Color, additive: bool, boost: float, cols: int, rows: int, rot: float, vel: Vector2, screen_lift := 0.0) -> void:
		_tex = tex
		position = pos
		rotation = 0.0
		_rot = rot
		_size0 = size0
		_size1 = size1
		_dur = maxf(0.05, duration)
		_tint = tint
		_cols = maxi(1, cols)
		_rows = maxi(1, rows)
		_vel = vel
		_screen_lift = screen_lift
		if additive:
			material = Cnc4GdiFx._add_material(Color.WHITE, boost)

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		_age += delta
		if _age >= _dur:
			queue_free()
			return
		if not _vel.is_zero_approx():
			position += _vel * delta
		queue_redraw()

	func _draw() -> void:
		if _tex == null:
			return
		var base_xf := Transform2D(Iso.eff_angle(), Iso.up(), 0.0, Vector2.ZERO)
		var local_xf := Transform2D(_rot, Vector2(0.0, _screen_lift))
		draw_set_transform_matrix(base_xf * local_xf)
		var frac := clampf(_age / _dur, 0.0, 1.0)
		var sz := lerpf(_size0, _size1, frac)
		var total := _cols * _rows
		var frame := mini(total - 1, int(floor(frac * float(total))))
		var col := frame % _cols
		var row := int(frame / _cols)
		var tw := _tex.get_width() / float(_cols)
		var th := _tex.get_height() / float(_rows)
		var src := Rect2(col * tw, row * th, tw, th)
		var alpha := _tint.a * (1.0 if frac < 0.55 else clampf(1.0 - (frac - 0.55) / 0.45, 0.0, 1.0))
		var dst := Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
		draw_texture_rect_region(_tex, dst, src, Color(_tint.r, _tint.g, _tint.b, alpha))


class Cnc4HealRing:
	extends Node2D
	var _radius := 220.0
	var _col := Color(0.35, 0.95, 0.65, 0.7)
	var _age := 0.0
	var _dur := 0.68

	func setup(pos: Vector2, radius: float, col: Color) -> void:
		position = pos
		_radius = radius
		_col = col

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		_age += delta
		if _age >= _dur:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_age / _dur, 0.0, 1.0)
		var r := lerpf(_radius * 0.25, _radius, 1.0 - pow(1.0 - k, 2.0))
		var a := _col.a * (1.0 - k)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(_col.r, _col.g, _col.b, a), 3.0, true)
		draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 36, Color(_col.r, _col.g, _col.b, a * 0.45), 1.6, true)


class Cnc4UnitDeathNode:
	extends Node2D
	var _model = null
	var _uid := ""
	var _radius := 18.0
	var _is_air := false
	var _start_lift := 0.0
	var _heading := 0.0
	var _col := Color(0.94, 0.71, 0.16)
	var _die_clip := ""
	var _anim_dur := 0.8
	var _total_dur := 1.6
	var _age := 0.0
	var _exploded := false
	var _sub_blast_t := 0.0
	var _drift := Vector2.ZERO
	var _spin_dir := 1.0

	func setup(model, uid: String, world_pos: Vector2, radius: float, is_air: bool, start_lift: float, heading := 0.0, col := Color(0.94, 0.71, 0.16)) -> void:
		_model = model
		_uid = uid
		_radius = radius
		_is_air = is_air
		_start_lift = start_lift
		_heading = heading
		_col = col
		position = world_pos
		add_child(model)
		_spin_dir = 1.0 if randf() < 0.5 else -1.0
		var die_clips: Array[String] = []
		for ck in ["DIEA", "DIEB", "DIEC"]:
			if model.clips.has(ck):
				die_clips.append(ck)
		if not die_clips.is_empty():
			_die_clip = die_clips[randi() % die_clips.size()]
			var cd: Dictionary = model.clips[_die_clip]
			_anim_dur = maxf(0.55, float(cd.get("frames", 30)) / maxf(1.0, float(cd.get("fps", 30.0))))
			# Infantry: full fall + 1.1s fade; Titan / Crawler MCV: full collapse + final blast + 3D COL debris + fade
			_total_dur = _anim_dur + (1.15 if uid == "C4GDI_TROOPER" else 0.75)
			if uid != "C4GDI_TROOPER":
				Cnc4GdiFx.spawn_death_explosion(position, 0.75 if uid == "C4GDI_TITAN" else 1.25)
		elif is_air:
			# EA GDIAircraftA_Dying: spiraling fiery crash into ground explosion + 3D COL debris
			_anim_dur = 0.85
			_total_dur = 0.90
			_drift = Vector2.from_angle(randf() * TAU) * randf_range(55.0, 95.0)
			Cnc4GdiFx.spawn_death_explosion(position, 0.85, -start_lift)
		else:
			# Hunter / Defense MCV: immediate vehicle explosion + native 3D COL chunks flying + scorched hulk fade
			_anim_dur = 0.55
			_total_dur = 0.65
			_exploded = true
			Cnc4GdiFx.spawn_death_explosion(position, clampf(radius / 18.0, 1.05, 1.95))
			var layer := Cnc4GdiFx._layer()
			if layer != null:
				Cnc4Wreck3D.spawn(layer, uid, position, heading, clampf(radius / 26.0, 0.85, 1.45), col)
		_model.sample_cnc4_death(_die_clip, 0.0)
		queue_redraw()

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		_age += delta
		if _age >= _total_dur:
			queue_free()
			return
		if not _die_clip.is_empty():
			_model.sample_cnc4_death(_die_clip, _age)
			if _uid != "C4GDI_TROOPER":
				_sub_blast_t += delta
				if _age < _anim_dur and _sub_blast_t >= 0.34:
					_sub_blast_t = 0.0
					var off := Vector2(randf_range(-_radius * 0.6, _radius * 0.6), randf_range(-_radius * 0.5, _radius * 0.5))
					Cnc4GdiFx.spawn_death_explosion(position + off, 0.65 if _uid == "C4GDI_TITAN" else 1.05)
				if not _exploded and _age >= _anim_dur * 0.85:
					_exploded = true
					Cnc4GdiFx.spawn_death_explosion(position, 1.45 if _uid == "C4GDI_TITAN" else 2.15)
					var layer := Cnc4GdiFx._layer()
					if layer != null:
						Cnc4Wreck3D.spawn(layer, _uid, position, _heading, 1.05 if _uid == "C4GDI_TITAN" else 1.35, _col)
		elif _is_air:
			var k := clampf(_age / _anim_dur, 0.0, 1.0)
			position += _drift * delta
			var cur_lift := _start_lift * (1.0 - k * k)
			_model.sample_cnc4_death("", 0.0, _spin_dir * k * 2.4, k * 0.9, 0.0)
			_sub_blast_t += delta
			if _sub_blast_t >= 0.09:
				_sub_blast_t = 0.0
				var layer := Cnc4GdiFx._layer()
				if layer != null:
					layer.spawn_sprite("FXSmoke4x", position, 18.0, 44.0, 0.65, Color(0.22, 0.22, 0.24, 0.65), false, 1.0, 2, 2, randf() * TAU, Vector2.ZERO, -cur_lift)
					layer.spawn_sprite("FXFlamesOrange_6x6", position, 20.0, 34.0, 0.38, Color(1.0, 0.85, 0.52, 0.95), true, 1.45, 6, 6, 0.0, Vector2.ZERO, -cur_lift)
			if not _exploded and k >= 0.96:
				_exploded = true
				Cnc4GdiFx.spawn_death_explosion(position, 1.45 if _uid == "C4GDI_ORCA" else 2.25)
				var layer := Cnc4GdiFx._layer()
				if layer != null:
					Cnc4Wreck3D.spawn(layer, _uid, position, _heading, 0.95 if _uid == "C4GDI_ORCA" else 1.35, _col)
		else:
			var k2 := clampf(_age / _anim_dur, 0.0, 1.0)
			_model.sample_cnc4_death("", 0.0, _spin_dir * k2 * 0.28, k2 * 0.16, k2 * 6.0)
		queue_redraw()

	func _draw() -> void:
		if _model == null or _model.viewport == null:
			return
		Iso.begin(self)
		var rect: Rect2 = _model.draw_rect
		if _is_air:
			var k := clampf(_age / maxf(0.05, _anim_dur), 0.0, 1.0)
			var cur_lift := _start_lift * (1.0 - k * k)
			rect.position.y += (_start_lift - cur_lift)
		var fade_start := _anim_dur
		var alpha := 1.0
		if _age > fade_start:
			alpha = clampf(1.0 - (_age - fade_start) / maxf(0.08, _total_dur - fade_start), 0.0, 1.0)
		var dark := 0.55 if _uid != "C4GDI_TROOPER" else 0.85
		var tint := Color(dark, dark * 0.96, dark * 0.92, alpha)
		draw_texture_rect(_model.viewport.get_texture(), rect, false, tint)


class Cnc4BuildingDeathNode:
	extends Node2D
	var _model = null
	var _bid := ""
	var _radius := 30.0
	var _col := Color(0.94, 0.71, 0.16)
	var _dur := 1.0
	var _age := 0.0
	var _blast_acc := 0.0
	var _final_done := false

	func setup(model, bid: String, world_pos: Vector2, radius: float, col := Color(0.94, 0.71, 0.16)) -> void:
		_model = model
		_bid = bid
		_radius = radius
		_col = col
		position = world_pos
		add_child(model)
		var is_crawler := bid in ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"]
		_dur = 1.40 if is_crawler else 0.85
		Cnc4GdiFx.spawn_death_explosion(position, 1.45 if is_crawler else 1.05)
		queue_redraw()

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		_age += delta
		if _age >= _dur:
			if not _final_done:
				_final_done = true
				var is_c := _bid in ["C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"]
				Cnc4GdiFx.spawn_death_explosion(position, 2.35 if is_c else 1.55)
				var layer := Cnc4GdiFx._layer()
				if layer != null:
					Cnc4Wreck3D.spawn(layer, _bid, position, -PI * 0.25, 1.40 if is_c else 1.05, _col)
			queue_free()
			return
		var k := clampf(_age / _dur, 0.0, 1.0)
		var amp := (1.0 - k * 0.3) * (4.5 if _radius >= 40.0 else 2.5)
		var shake := Vector3(randf_range(-amp, amp), 0.0, randf_range(-amp, amp))
		_model.sample_collapse(shake, k * k * (_radius * 0.72), k * 0.18)
		_blast_acc += delta
		var step_t := 0.28 if _radius >= 40.0 else 0.24
		if _blast_acc >= step_t:
			_blast_acc = 0.0
			var off := Vector2(randf_range(-_radius * 0.75, _radius * 0.75), randf_range(-_radius * 0.65, _radius * 0.65))
			Cnc4GdiFx.spawn_death_explosion(position + off, 1.25 if _radius >= 40.0 else 0.90)
		queue_redraw()

	func _draw() -> void:
		if _model == null or _model.viewport == null:
			return
		Iso.begin(self)
		var k := clampf(_age / maxf(0.05, _dur), 0.0, 1.0)
		var alpha := 1.0 if k < 0.62 else clampf(1.0 - (k - 0.62) / 0.38, 0.0, 1.0)
		var dark := lerpf(0.75, 0.32, k)
		draw_texture_rect(_model.viewport.get_texture(), _model.draw_rect, false, Color(dark, dark * 0.94, dark * 0.90, alpha))


class Cnc4MissPopupNode:
	extends Node2D
	var _age := 0.0
	const _DUR := 0.72

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		_age += delta
		if _age >= _DUR:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_age / _DUR, 0.0, 1.0)
		var alpha := 1.0 if k < 0.55 else clampf(1.0 - (k - 0.55) / 0.45, 0.0, 1.0)
		Iso.begin(self)
		var y := -28.0 - k * 24.0
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-18.0, y + 1.0), "MISS", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 13, Color(0.05, 0.08, 0.14, alpha * 0.85))
		draw_string(font, Vector2(-19.0, y), "MISS", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 13, Color(0.86, 0.92, 1.0, alpha))

