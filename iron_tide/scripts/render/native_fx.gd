extends RefCounted
const Death = preload("res://scripts/render/native_death.gd")
const NativeFx = preload("res://scripts/render/native_fx.gd")
## Common render nodes retain their public type names for existing callers.
const FX_DIR := "res://assets/cnc4/gdi/fx/"
const LASER_SHADER = preload("res://shaders/cnc4_laser.gdshader")
const ADD_SHADER = preload("res://shaders/cnc4_fx_additive.gdshader")
## Unified world-scale calibration for native C&C4 2D particles, muzzle cones, blasts & beams.
## Aligns oversized hand-tuned sprites/beams cleanly with Iron Tide unit silhouettes.
const FX_SCALE := 0.68
const LASER_WIDTH_SCALE := 0.68
const PROJECTILE_FX_SCALE := 0.72

static var _tex_cache: Dictionary = {}
static var _prewarmed := false
static var _layers: Dictionary = {}
static var _allow_headless_layer := false

static func _tex(name: String) -> Texture2D:
	if _tex_cache.has(name):
		return _tex_cache[name]
	var path := FX_DIR + name + ".png"
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[name] = t
	return t

static func prewarm_all() -> void:
	if _prewarmed or DisplayServer.get_name() == "headless":
		return
	_prewarmed = true
	var d := DirAccess.open(FX_DIR)
	if d == null:
		return
	d.list_dir_begin()
	var fn := d.get_next()
	while not fn.is_empty():
		if not d.current_is_dir():
			var base := ""
			if fn.ends_with(".png.import"):
				base = fn.substr(0, fn.length() - 11)
			elif fn.ends_with(".png"):
				base = fn.substr(0, fn.length() - 4)
			if not base.is_empty() and not _tex_cache.has(base):
				_tex(base)
		fn = d.get_next()
	d.list_dir_end()

static func _add_material(tint: Color, boost := 1.25) -> ShaderMaterial:
	return preload("res://scripts/render/native_assets.gd").additive(tint, boost)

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

static func beam_endpoint(actor, target) -> Vector2:
	if Ra3World3DStage.stage_active_for_actor(actor):
		return _beam_endpoint_ra3_map(target)
	return _beam_endpoint_ra2_map(target)

static func _beam_endpoint_ra2_map(target) -> Vector2:
	return Effects.hit_position(target)

static func _beam_endpoint_ra3_map(target) -> Vector2:
	return target.global_position

static func _iso_angle(world_dir: Vector2) -> float:
	var sd := Iso.dir(world_dir)
	if sd.is_zero_approx():
		return 0.0
	return sd.angle()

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

## 建筑/单位受损烟火（支持多骨骼挂点；轻损 <=60% 起烟、半血 <=50% 浓烟+电花、重损 <=28% 全点烈焰+黑烟）
static func tick_damage_fx(actor, pos: Vector2, radius: float, hp_frac: float, delta: float, lift := 0.0) -> void:
	tick_damage_fx_points(actor, [{"pos": pos, "lift": lift}], radius, hp_frac, delta)

static func tick_damage_fx_points(actor, points: Array, radius: float, hp_frac: float, delta: float) -> void:
	var layer := _layer()
	if layer == null or points.is_empty():
		return
	var interval := 0.16 if hp_frac <= 0.28 else (0.30 if hp_frac <= 0.50 else 0.48)
	var acc := float(actor.special.get("_cnc4_dmg_acc", 0.0)) + delta
	if acc < interval:
		actor.special["_cnc4_dmg_acc"] = acc
		return
	actor.special["_cnc4_dmg_acc"] = 0.0
	var s_scale := clampf(radius / 22.0, 0.75, 2.1)
	var active_pts: int = points.size() if hp_frac <= 0.28 else (mini(2, points.size()) if hp_frac <= 0.50 else 1)
	var cursor: int = int(actor.special.get("_cnc4_dmg_cursor", 0))
	actor.special["_cnc4_dmg_cursor"] = (cursor + 1) % maxi(1, points.size())
	var emit_count := active_pts if hp_frac <= 0.28 else 1
	for k in emit_count:
		var idx := (cursor + k) % active_pts
		var entry: Dictionary = points[idx]
		var base_pos: Vector2 = entry.get("pos", actor.global_position)
		var base_lift: float = float(entry.get("lift", 0.0))
		var jitter_r := radius * (0.20 if points.size() > 1 else 0.40)
		var jitter := Vector2(randf_range(-jitter_r, jitter_r), randf_range(-jitter_r * 0.78, jitter_r * 0.78))
		var sp := base_pos + jitter
		var slift := -base_lift - (radius * 0.18 if base_lift <= 0.1 else 0.0)
		var smoke_alpha := 0.62 if hp_frac <= 0.50 else 0.42
		var smoke_scale := s_scale * (1.0 if hp_frac <= 0.50 else 0.76)
		layer.spawn_sprite("FXSmoke4x", sp, 18.0 * smoke_scale, 44.0 * smoke_scale, 0.85, Color(0.24, 0.24, 0.26, smoke_alpha), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -24.0), slift)
		if hp_frac <= 0.28:
			layer.spawn_sprite("FXFlamesOrange_6x6", sp, 18.0 * s_scale, 34.0 * s_scale, 0.48, Color(1.0, 0.84, 0.52, 0.95), true, 1.45, 6, 6, 0.0, Vector2(0, -10.0), slift)
			if randf() < 0.50:
				_spawn_blue_sparks(layer, sp, Vector2.UP, 2)
		elif hp_frac <= 0.50 and randf() < 0.26:
			_spawn_blue_sparks(layer, sp, Vector2.UP, 1)

## 多层原版 C&C4 死亡大爆炸（FXArtilleryBlast02_6x6 + FXFlamesOrange_6x6 + FXPropaneBlast_6x6_02 + FXLenzFlare04）
static func spawn_death_explosion(pos: Vector2, scale := 1.0, screen_lift := 0.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	layer.spawn_sprite("FXArtilleryBlast02_6x6", pos, 46.0 * scale, 108.0 * scale, 0.78, Color(0.86, 0.82, 0.76, 0.86), false, 1.0, 6, 6, 0.0, Vector2(0, -18.0), screen_lift - 10.0 * scale * FX_SCALE)
	layer.spawn_sprite("FXFlamesOrange_6x6", pos, 48.0 * scale, 96.0 * scale, 0.54, Color(1.0, 0.88, 0.65, 1.0), true, 1.55, 6, 6, 0.0, Vector2(0, -8.0), screen_lift - 12.0 * scale * FX_SCALE)
	layer.spawn_sprite("FXPropaneBlast_6x6_02", pos, 32.0 * scale, 68.0 * scale, 0.40, Color(0.55, 0.85, 1.0, 0.92), true, 1.45, 6, 6, 0.0, Vector2.ZERO, screen_lift - 6.0 * scale * FX_SCALE)
	layer.spawn_sprite("FXLenzFlare04", pos, 76.0 * scale, 22.0 * scale, 0.34, Color(1.0, 0.82, 0.44, 1.0), true, 1.75, 1, 1, 0.0, Vector2.ZERO, screen_lift - 10.0 * scale * FX_SCALE)
	layer.spawn_sprite("FXSmoke4x", pos, 36.0 * scale, 92.0 * scale, 1.15, Color(0.22, 0.22, 0.24, 0.62), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -28.0), screen_lift - 14.0 * scale * FX_SCALE)
	_spawn_blue_sparks(layer, pos, Vector2.UP, clampi(int(round(5.0 * scale)), 3, 12))

static func _pick_available_clip(clips: Dictionary, candidates: Array) -> String:
	var found: Array[String] = []
	for ck in candidates:
		var k := str(ck)
		if clips.has(k):
			found.append(k)
	if found.is_empty():
		return ""
	return found[randi() % found.size()]

## 按 RA3 原版 XML AnimationState（Soviet*Infantry.xml）与 C&C4 步兵规则匹配死亡动画。
static func pick_infantry_death_clip(uid: String, clips: Dictionary, ctx: Dictionary = {}, profile: Death = null) -> String:
	if clips.is_empty():
		return ""
	if profile == null:
		profile = Death.for_actor(uid, bool(ctx.get("is_ra3", uid.begins_with("R3"))))
	var groups := profile.priorities(uid, ctx)
	groups.append(["DIEA", "DIEB", "DIEC", "DIED"])
	groups.append(["DIEE", "DIEF"])
	groups.append(["DTBA", "DTBB"])
	groups.append(["SDIEA", "SDIA"])
	for g in groups:
		var picked := _pick_available_clip(clips, g)
		if not picked.is_empty():
			return picked
	return ""

## 读档只恢复可接管的受损模型。
static func restore_husks(world) -> void:
	var husks: Array = world.allied_state.get(Cnc4Progression.STATE_KEY, {}).get("powers", {}).get("husks", [])
	if husks.is_empty():
		return
	var layer := _layer()
	if layer == null:
		return
	for h in husks:
		var data: Dictionary = GameData.get_unit(str(h.unit_id))
		if not data.has("cnc4_model"):
			continue
		# 只提供建模属性，不注册战斗单位，也不重放爆炸。
		var template := Unit.new()
		template.unit_id = h.unit_id
		template.side = h.orig_side
		template.data = data
		var model = preload("res://scripts/render/native_unit_model.gd").new_for_data(data)
		model.actor = template
		model._cnc4_detached = true
		model.set_process(false)
		var corpse := Cnc4UnitDeathNode.new()
		corpse._model = model
		corpse.add_child(model)
		model._build()
		model.set_cnc4_damaged(true)
		corpse._uid = h.unit_id
		corpse._death = Death.for_actor(h.unit_id, false)
		corpse.position = Cnc4PlayerPowers._v2(h.pos)
		corpse._heading = h.angle
		corpse.bind_husk(world, h)
		layer.attach_fx(corpse)
		corpse.settle_husk()
		template.free()

## 单位死亡演出：接管已就绪 3D 骨骼模型播放原版步兵倒地/机甲崩塌、空军螺旋坠毁或载具焦黑爆碎
static func spawn_unit_death(unit, killer = null, husk: Dictionary = {}) -> bool:
	var layer := _layer()
	if layer == null:
		return false
	var is_inf := AlliedAbilities.infantry(unit)
	var model = unit._ra3_model
	if model == null or not is_instance_valid(model):
		if not is_inf:
			spawn_death_explosion(unit.global_position, clampf(float(unit.radius) / 18.0, 0.7, 2.2))
		return true
	if model.has_method("death_variant"):
		model = model.death_variant(unit)
	var world = unit._battle_world()
	var in_water: bool = world != null and world.has_method("in_water_world") and bool(world.in_water_world(unit.global_position))
	var killer_unit = killer.shooter() if (killer is Projectile) else killer
	var bitten := is_instance_valid(killer_unit) and killer_unit is Unit and str((killer_unit as Unit).weapon.get("attack_type", "")) == "melee"
	var death_ctx := {
		"is_infantry": is_inf,
		"is_ra3": unit.data.has("ra3_source"),
		"t1_mode": bool(unit.special.get("t1_mode", false)),
		"in_water": in_water,
		"was_moving": unit.velocity.length_squared() > 9.0,
		"suppressed": bool(unit._deployed) or unit.special.has("prone_left"),
		"crush": bool(unit._crush_death),
		"bitten": bitten,
		"death_kind": int(unit.special.get("death_kind", 1)),
		"cam_yaw": Ra3World3DStage.camera_yaw_for_actor(unit),
	}
	unit._ra3_model = null
	model._cnc4_detached = true
	model.set_process(false)
	if not is_inf:
		model.set_cnc4_damaged(true)
	var parent: Node = model.get_parent()
	if parent != null:
		parent.remove_child(model)
	var corpse := Cnc4UnitDeathNode.new()
	corpse.setup(model, unit.unit_id, unit.global_position, float(unit.radius), bool(unit.is_air), float(unit._visual_lift()) if unit.is_air else 0.0, float(unit.hull_angle), unit._col, death_ctx)
	if not husk.is_empty():
		corpse.bind_husk(world, husk)
	layer.attach_fx(corpse)
	return true

## 建筑摧毁演出：接管 3D 建筑模型启用地面裁切与破损贴图 + 双地图真 3D 倾塌下沉 + 连环殉爆 + 原版 3D 物理残骸与燃烧拖尾
static func spawn_building_death(building) -> bool:
	var layer := _layer()
	if layer == null:
		return false
	var model = building._cnc4_model
	if model == null or not is_instance_valid(model):
		spawn_death_explosion(building.global_position, clampf(float(building.radius) / 24.0, 1.2, 2.6))
		return true
	var in_3d := Ra3World3DStage.stage_active_for_actor(building)
	var on_water := bool(building._on_water) or bool(building.data.get("water_bound", false))
	var lift_px := float(building._ground_lift_px()) if building.has_method("_ground_lift_px") else 0.0
	building._cnc4_model = null
	model._detached = true
	model.set_process(false)
	model.actor = null
	if model.has_method("prepare_collapse"):
		model.prepare_collapse(on_water)
	else:
		model.set_damaged(true)
	var parent: Node = model.get_parent()
	if parent != null:
		parent.remove_child(model)
	var collapse := Cnc4BuildingDeathNode.new()
	var bangle: float = building.cnc4_world_angle() if building.has_method("cnc4_world_angle") else Cnc4BuildingModel.angle_for_facing(Cnc4BuildingModel.DEFAULT_FACING)
	collapse.setup(model, building.building_id, building.global_position, float(building.radius), building._col, bangle, building.battle, in_3d, on_water, lift_px)
	layer.attach_fx(collapse)
	collapse.add_to_group("cnc4_building_deaths")
	return true

# ------------------------------------------------------------------ 单位与建筑开火原版特效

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

	func spawn_laser(tex1_name: String, tex2_name: String, from_pos: Vector2, to_pos: Vector2, width: float, duration: float, tint: Color, v_tile1 := 0.8, v_tile2 := 0.25, v_scroll1 := 0.0, v_scroll2 := -1.6, emissive := 1.45, sight_from := Vector2.INF, sight_to := Vector2.INF) -> Cnc4LaserNode:
		var t1 := NativeFx._tex(tex1_name)
		var t2 := NativeFx._tex(tex2_name)
		if t1 == null:
			return null
		var beam := Cnc4LaserNode.new()
		beam.setup(t1, t2 if t2 != null else t1, from_pos, to_pos, width * LASER_WIDTH_SCALE, duration, tint, v_tile1, v_tile2, v_scroll1, v_scroll2, emissive, sight_from, sight_to)
		attach_fx(beam)
		return beam

	func spawn_xml_sprite(spec: Dictionary, pos: Vector2, lift: float, velocity: Vector2) -> void:
		var tex := NativeFx._tex(spec.texture)
		if tex == null: return
		var life := randf_range(spec.lifetime[0],spec.lifetime[1])
		var size := randf_range(spec.size[0],spec.size[1])*FX_SCALE
		var fx := Cnc4FlipSprite.new()
		fx.growth = randf_range(spec.growth[0],spec.growth[1])*FX_SCALE
		fx.damping = randf_range(spec.damping[0],spec.damping[1])
		fx.curves = spec
		fx.setup(tex,pos,size,size,life/30.0,Color.WHITE,false,1.0,int(spec.columns),ceili(spec.frames/spec.columns),randf()*TAU,velocity,lift)
		attach_fx(fx)

	# EA 原版多格序列帧/变体图集权威网格表，防止调用方误传 1x1/2x2 把整张图集拍到屏幕上：
	# - seq: 全网格顺序播放（如 6x6 烟球、4x4 冲击波）
	# - row: 每行一套独立变体动画，随机选 1 行横向播放（如 FXSmoke4x 4x4、FXEmbersLight* 8x8）
	# - single: 静态多变体图集，随机取 1 格固定显示（如 FXRocks 2x2、FX_Debris01 4x4）
	const ATLAS_SPECS := {
		"FXSmokeBallA": {"cols": 6, "rows": 6, "mode": "seq"},
		"FXSmokeBallB": {"cols": 6, "rows": 6, "mode": "seq"},
		"FXBullethitAlien": {"cols": 4, "rows": 4, "mode": "seq"},
		"FXSmoke4x": {"cols": 4, "rows": 4, "mode": "row"},
		"FXEmbersLight": {"cols": 8, "rows": 8, "mode": "row"},
		"FXEmbersLight_Blue": {"cols": 8, "rows": 8, "mode": "row"},
		"FXRocks": {"cols": 2, "rows": 2, "mode": "single"},
		"FX_Debris01": {"cols": 4, "rows": 4, "mode": "single"},
	}

	func spawn_sprite(tex_name: String, pos: Vector2, size0: float, size1: float, duration: float, tint: Color, additive: bool, boost := 1.25, cols := 1, rows := 1, rot := 0.0, vel := Vector2.ZERO, screen_lift := 0.0) -> void:
		var tex := NativeFx._tex(tex_name)
		if tex == null:
			return
		var use_cols := cols
		var use_rows := rows
		var mode := "seq"
		if ATLAS_SPECS.has(tex_name):
			var spec: Dictionary = ATLAS_SPECS[tex_name]
			use_cols = int(spec.cols)
			use_rows = int(spec.rows)
			mode = str(spec.mode)
		var fx := Cnc4FlipSprite.new()
		fx.setup(tex, pos, size0 * FX_SCALE, size1 * FX_SCALE, duration, tint, additive, boost, use_cols, use_rows, rot, vel, screen_lift, mode)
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
	var anchor_actor_id := 0
	var anchor_bone := ""
	var anchor_barrel := -1
	var follow_target_id := 0
	var repair_target_id := 0
	var target_lift := 1.35
	var sky_lift := 0.0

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
		_mat.shader = LASER_SHADER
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
		_age += BattleClock.native_visual_delta(delta)
		if _age >= _dur:
			queue_free()
			return
		var frac := _age / _dur
		var tracked_id := follow_target_id if follow_target_id != 0 else repair_target_id
		if tracked_id != 0:
			var source = instance_from_id(anchor_actor_id)
			var target = instance_from_id(tracked_id)
			if not AlliedAbilities.alive(source) or not AlliedAbilities.alive(target):
				queue_free()
				return
			global_position = source._ra3_model.bone_world(anchor_bone) if not anchor_bone.is_empty() and source._ra3_model != null else source._weapon_muzzle(anchor_barrel)
			_sight_from = source.global_position
			_sight_to = target.global_position
			var hit: Vector2 = NativeFx.beam_endpoint(source, target)
			_world_delta = hit - global_position
		var alpha := 1.0 if follow_target_id != 0 or frac < 0.35 else clampf(1.0 - (frac - 0.35) / 0.65, 0.0, 1.0)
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
		var frac := clampf(_age / _dur, 0.0, 1.0)
		var taper := 1.0 if follow_target_id != 0 or frac < 0.45 else lerpf(1.0, 0.55, (frac - 0.45) / 0.55)
		var perp := Vector2(-fwd.y, fwd.x) * (_width * 0.5 * taper)
		var pts := PackedVector2Array([-perp, span - perp, span + perp, perp])
		var uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
		draw_polygon(pts, cols, uvs, _tex1)

	func draw_projected(item: RID, p0: Vector2, p1: Vector2, scale_factor: float) -> void:
		if _tex1 == null or not item.is_valid():
			return
		var span := p1 - p0
		var slen := span.length()
		if slen < 1.0:
			return
		var fwd := span / slen
		var frac := clampf(_age / _dur, 0.0, 1.0)
		var taper := 1.0 if follow_target_id != 0 or frac < 0.45 else lerpf(1.0, 0.55, (frac - 0.45) / 0.55)
		var half_w := maxf(0.65, _width * 0.5 * taper * scale_factor)
		var perp := Vector2(-fwd.y, fwd.x) * half_w
		var pts := PackedVector2Array([p0 - perp, p1 - perp, p1 + perp, p0 + perp])
		var uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
		var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
		RenderingServer.canvas_item_add_polygon(item, pts, cols, uvs, _tex1.get_rid())


class Cnc4FlipSprite:
	extends Node2D
	var hunter_id := 0
	var anchor_bone := ""
	var anchor_barrel := -1
	var bore_distance := 0.0
	var bore_angle := 0.0
	var world_dir := Vector2.ZERO
	var curves := {}
	var growth := 0.0
	var damping := 1.0

	func _sample(keys: Array, age: float, channel: int) -> float:
		var last := 0.0
		var time := 0.0
		for key in keys:
			if key[0] > age:
				return lerpf(last,key[channel],(age-time)/(key[0]-time))
			time = key[0]
			last = key[channel]
		return last
	var _tex: Texture2D
	var _size0 := 24.0
	var _size1 := 36.0
	var _dur := 0.3
	var _age := 0.0
	var _tint := Color.WHITE
	var _cols := 1
	var _rows := 1
	var _fixed_row := -1
	var _fixed_frame := -1
	var _rot := 0.0
	var _vel := Vector2.ZERO
	var _screen_lift := 0.0

	func setup(tex: Texture2D, pos: Vector2, size0: float, size1: float, duration: float, tint: Color, additive: bool, boost: float, cols: int, rows: int, rot: float, vel: Vector2, screen_lift := 0.0, atlas_mode := "seq") -> void:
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
		_fixed_row = randi() % _rows if (atlas_mode == "row" and _rows > 1) else -1
		_fixed_frame = randi() % (_cols * _rows) if (atlas_mode == "single" and _cols * _rows > 1) else -1
		_vel = vel
		_screen_lift = screen_lift
		if additive:
			material = NativeFx._add_material(Color.WHITE, boost)

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		var nd := BattleClock.native_visual_delta(delta)
		_age += nd
		if _age >= _dur:
			queue_free()
			return
		if not _vel.is_zero_approx():
			position += _vel * nd
		queue_redraw()

	func _draw() -> void:
		if _tex == null:
			return
		var base_xf := Transform2D(Iso.eff_angle(), Iso.up(), 0.0, Vector2.ZERO)
		var local_xf := Transform2D(_rot, Vector2(0.0, _screen_lift))
		draw_set_transform_matrix(base_xf * local_xf)
		_draw_frame(self)

	func draw_projected(item: RID, screen: Vector2, scale_factor: float, angle_delta := 0.0) -> void:
		if _tex == null: return
		var origin := screen + Vector2(0.0, _screen_lift * scale_factor)
		var xf := Transform2D(_rot + angle_delta, Vector2.ONE * scale_factor, 0.0, origin)
		RenderingServer.canvas_item_add_set_transform(item, xf)
		_draw_frame(null, item)
		RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)

	func _draw_frame(canvas: CanvasItem, item := RID()) -> void:
		var frac := clampf(_age / _dur, 0.0, 1.0)
		var sz := lerpf(_size0, _size1, frac)
		var col := 0
		var row := 0
		if _fixed_frame >= 0:
			col = _fixed_frame % _cols
			row = int(_fixed_frame / _cols)
		elif _fixed_row >= 0:
			col = mini(_cols - 1, int(floor(frac * float(_cols))))
			row = _fixed_row
		else:
			var total := _cols * _rows
			var frame := mini(total - 1, int(floor(frac * float(total))))
			col = frame % _cols
			row = int(frame / _cols)
		var tw := _tex.get_width() / float(_cols)
		var th := _tex.get_height() / float(_rows)
		var src := Rect2(col * tw, row * th, tw, th)
		var alpha := _tint.a * (1.0 if frac < 0.55 else clampf(1.0 - (frac - 0.55) / 0.45, 0.0, 1.0))
		var dst := Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
		var color := Color(_tint.r,_tint.g,_tint.b,alpha)
		if not curves.is_empty():
			var ticks := _age * 30.0
			sz += growth * (ticks if is_equal_approx(damping,1.0) else (1.0-pow(damping,ticks))/(1.0-damping))
			dst = Rect2(-sz*0.5,-sz*0.5,sz,sz)
			color = Color(_sample(curves.colors,frac,1),_sample(curves.colors,frac,2),_sample(curves.colors,frac,3),_sample(curves.alphas,frac,1))
		if item.is_valid():
			RenderingServer.canvas_item_add_texture_rect_region(item, dst, _tex.get_rid(), src, color)
		else:
			canvas.draw_texture_rect_region(_tex, dst, src, color)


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
		_age += BattleClock.native_visual_delta(delta)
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
	var _is_inf := false
	var _death: Death
	var _in_water := false
	var _death_kind := 1
	var _start_lift := 0.0
	var _heading := 0.0
	var _col := Color(0.94, 0.71, 0.16)
	var _die_clip := ""
	var _anim_dur := 0.8
	var _fade_start := 0.8
	var _total_dur := 1.6
	var _age := 0.0
	var _exploded := false
	var _sub_blast_t := 0.0
	var _drift := Vector2.ZERO
	var _spin_dir := 1.0
	var _stage_3d_rendered := false
	var _sdk_mode := false
	var _sdk_crush := false
	var _clip_finished_sampled := false
	var _last_sampled_sink := -1.0
	var _husk_world
	var _husk: Dictionary = {}
	var _settled := false

	func bind_husk(world, husk: Dictionary) -> void:
		_husk_world = world
		_husk = husk

	func settle_husk() -> void:
		_settled = true
		if not _stage_3d_rendered:
			_model.sync_death_yaw(_heading)
		_model.sample_cnc4_death("", 0.0, 0.13, 0.07, 2.0, not _stage_3d_rendered)
		queue_redraw()

	func setup(model, uid: String, world_pos: Vector2, radius: float, is_air: bool, start_lift: float, heading := 0.0, col := Color(0.94, 0.71, 0.16), ctx: Dictionary = {}) -> void:
		_model = model
		_uid = uid
		_radius = radius
		_is_air = is_air
		_death = Death.for_actor(uid, bool(ctx.get("is_ra3", uid.begins_with("R3"))))
		_is_inf = bool(ctx.get("is_infantry", _death.infantry))
		_in_water = bool(ctx.get("in_water", false))
		_death_kind = int(ctx.get("death_kind", 1))
		_sdk_mode = bool(ctx.get("t1_mode",false))
		_sdk_crush = bool(ctx.get("crush",false))
		_start_lift = start_lift
		_heading = heading
		_col = col
		position = world_pos
		add_child(model)
		_spin_dir = 1.0 if randf() < 0.5 else -1.0
		if _is_inf:
			_die_clip = NativeFx.pick_infantry_death_clip(uid, model.clips, ctx, _death)
		else:
			if _in_water and model.clips.has("WDTA"):
				_die_clip = "WDTA"
			else:
				var die_clips: Array[String] = []
				for ck in ["DIEA", "DIEB", "DIEC", "DIED"]:
					if model.clips.has(ck):
						die_clips.append(ck)
				if not die_clips.is_empty():
					_die_clip = die_clips[randi() % die_clips.size()]
		if not _die_clip.is_empty():
			var cd: Dictionary = model.clips[_die_clip]
			var raw_dur := float(cd.get("frames", 30)) / maxf(1.0, float(cd.get("fps", 30.0)))
			_anim_dur = maxf(0.32 if _is_inf else 0.55, raw_dur)
			if _is_inf:
				var self_sinking := _die_clip in ["WDIA", "WDIEA", "WLNDA", "BOAT_DIEA"]
				var hold_dur := 0.0 if self_sinking else (0.35 if _anim_dur >= 4.5 else 0.85)
				var fade_dur := 0.40 if self_sinking else 1.05
				_fade_start = _anim_dur + hold_dur
				_total_dur = _fade_start + fade_dur
			else:
				_fade_start = _anim_dur
				_total_dur = _anim_dur + 0.75
				var init_blast := _death.initial
				NativeFx.spawn_death_explosion(position, init_blast)
		elif _is_inf:
			# Fallback for infantry without a dedicated death clip: clean collapse & fade without vehicle blast/wreck.
			_anim_dur = 0.50
			_fade_start = 0.65
			_total_dur = 1.45
		elif is_air:
			# EA GDIAircraftA_Dying: spiraling fiery crash into ground explosion + 3D COL debris
			_anim_dur = 0.85
			_fade_start = 0.85
			_total_dur = 0.90
			_drift = Vector2.from_angle(randf() * TAU) * randf_range(55.0, 95.0)
			NativeFx.spawn_death_explosion(position, 0.85, -start_lift)
		else:
			# Hunter / Defense MCV: immediate vehicle explosion + native 3D COL chunks flying + scorched hulk fade
			_anim_dur = 0.55
			_fade_start = 0.55
			_total_dur = 0.65
			_exploded = true
			NativeFx.spawn_death_explosion(position, clampf(radius / 18.0, 1.05, 1.95))
			var layer := NativeFx._layer()
			if layer != null:
				_death.scatter(layer, position, heading, clampf(radius / 26.0, 0.85, 1.45), col)
		if _model.has_method("sync_death_yaw"):
			_model.sync_death_yaw(_heading, float(ctx.get("cam_yaw", 0.0)))
		_model.sample_cnc4_death(_die_clip, 0.0, 0.0, 0.0, 0.0, not _stage_3d_rendered)
		queue_redraw()

	func current_lift() -> float:
		if not _is_air:
			return 0.0
		var k := clampf(_age / maxf(0.05, _anim_dur), 0.0, 1.0)
		return _start_lift * (1.0 - k * k)

	func render_tint() -> Color:
		var alpha := 1.0
		if _husk.is_empty() and _age > _fade_start:
			alpha = clampf(1.0 - (_age - _fade_start) / maxf(0.08, _total_dur - _fade_start), 0.0, 1.0)
		if _is_inf:
			return Color(1.0, 1.0, 1.0, alpha)
		var dark := 0.55
		return Color(dark, dark * 0.96, dark * 0.92, alpha)

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		var nd := BattleClock.native_visual_delta(delta)
		if not _husk.is_empty():
			if not is_instance_valid(_husk_world) or not Cnc4PlayerPowers.husks_of(_husk_world).has(_husk):
				queue_free()
				return
			if _settled:
				return
			if _age + nd >= _fade_start:
				if not _exploded and not _die_clip.is_empty():
					_age = _fade_start
					_advance_death(nd, false, false, false)
				settle_husk()
				return
		_age += nd
		if _age >= _total_dur:
			queue_free()
			return
		if _stage_3d_rendered:
			_tick_death_ra3_map(nd)
		else:
			_tick_death_ra2_map(nd)

	func _tick_death_ra2_map(nd: float) -> void:
		_advance_death(nd, true, false, false)

	func _tick_death_ra3_map(nd: float) -> void:
		_advance_death(nd, false, _death.stage_burn, _death.stage_sparks)

	func _advance_death(nd: float, render_vp: bool, stage_burn: bool, stage_sparks: bool) -> void:
		var do_sample := visible
		if do_sample and _stage_3d_rendered:
			var p := get_parent()
			var w = p._world() if p != null and p.has_method("_world") else p
			if w is Battle and w.stage_3d != null:
				if not w.stage_3d.point_in_view(position, false, 0.0):
					do_sample = false
		if not _die_clip.is_empty():
			var sink := 0.0
			if _is_inf and _age > _fade_start and not (_die_clip in ["WDIA", "WDIEA", "WLNDA", "BOAT_DIEA"]):
				var k_fade := clampf((_age - _fade_start) / maxf(0.08, _total_dur - _fade_start), 0.0, 1.0)
				sink = k_fade * 14.0
			if do_sample:
				if not _clip_finished_sampled or absf(sink - _last_sampled_sink) > 0.001:
					_model.sample_cnc4_death(_die_clip, _age, 0.0, 0.0, sink, render_vp)
					_last_sampled_sink = sink
					if _age >= _anim_dur:
						_clip_finished_sampled = true
			else:
				_clip_finished_sampled = false
			if _is_inf:
				if _age < _anim_dur * 0.80:
					if stage_burn and _death_kind in [4,5]:
						pass
					elif _die_clip in ["DTFA", "DTFB", "MDTFA", "MDTFB"]:
						_sub_blast_t += nd
						if _sub_blast_t >= 0.18:
							_sub_blast_t = 0.0
							var layer := NativeFx._layer()
							if layer != null:
								var off := Vector2(randf_range(-5.0, 5.0), randf_range(-4.0, 4.0))
								layer.spawn_sprite("FXFlamesOrange_6x6", position + off, 14.0, 22.0, 0.34, Color(1.0, 0.82, 0.45, 0.92), true, 1.4, 6, 6, 0.0, Vector2(0, -10.0), -6.0)
					elif _death_kind == 5 and not stage_sparks:
						_sub_blast_t += nd
						if _sub_blast_t >= 0.16:
							_sub_blast_t = 0.0
							var layer := NativeFx._layer()
							if layer != null:
								NativeFx._spawn_blue_sparks(layer, position, Vector2.UP, 3)
			else:
				_sub_blast_t += nd
				if _age < _anim_dur and _sub_blast_t >= 0.34:
					_sub_blast_t = 0.0
					var off := Vector2(randf_range(-_radius * 0.6, _radius * 0.6), randf_range(-_radius * 0.5, _radius * 0.5))
					var sub_sc := _death.secondary
					NativeFx.spawn_death_explosion(position + off, sub_sc)
				if not _exploded and _age >= _anim_dur * 0.85:
					_exploded = true
					var end_sc := _death.final_blast
					var wreck_sc := _death.wreck
					NativeFx.spawn_death_explosion(position, end_sc)
					var layer := NativeFx._layer()
					if layer != null:
						_death.scatter(layer, position, _heading, wreck_sc, _col)
		elif _is_inf:
			if do_sample:
				var k_inf := clampf(_age / maxf(0.05, _anim_dur), 0.0, 1.0)
				var sink_inf := clampf((_age - _fade_start) / maxf(0.08, _total_dur - _fade_start), 0.0, 1.0) * 14.0 if _age > _fade_start else 0.0
				_model.sample_cnc4_death("", 0.0, _spin_dir * k_inf * 1.35, k_inf * 0.25, sink_inf, render_vp)
		elif _is_air:
			var k := clampf(_age / _anim_dur, 0.0, 1.0)
			position += _drift * nd
			var cur_lift := _start_lift * (1.0 - k * k)
			if do_sample:
				_model.sample_cnc4_death("", 0.0, _spin_dir * k * 2.4, k * 0.9, 0.0, render_vp)
			_sub_blast_t += nd
			if _sub_blast_t >= 0.09:
				_sub_blast_t = 0.0
				var layer := NativeFx._layer()
				if layer != null:
					layer.spawn_sprite("FXSmoke4x", position, 18.0, 44.0, 0.65, Color(0.22, 0.22, 0.24, 0.65), false, 1.0, 2, 2, randf() * TAU, Vector2.ZERO, -cur_lift)
					layer.spawn_sprite("FXFlamesOrange_6x6", position, 20.0, 34.0, 0.38, Color(1.0, 0.85, 0.52, 0.95), true, 1.45, 6, 6, 0.0, Vector2.ZERO, -cur_lift)
			if not _exploded and k >= 0.96:
				_exploded = true
				var air_blast_sc := _death.air_blast
				var air_wreck_sc := _death.air_wreck
				NativeFx.spawn_death_explosion(position, air_blast_sc)
				var layer := NativeFx._layer()
				if layer != null:
					_death.scatter(layer, position, _heading, air_wreck_sc, _col)
		else:
			if do_sample:
				var k2 := clampf(_age / _anim_dur, 0.0, 1.0)
				_model.sample_cnc4_death("", 0.0, _spin_dir * k2 * 0.28, k2 * 0.16, k2 * 6.0, render_vp)
		if render_vp:
			queue_redraw()

	func _draw() -> void:
		if _stage_3d_rendered or _model == null or _model.viewport == null:
			return
		Iso.begin(self)
		var rect: Rect2 = _model.draw_rect
		if _is_air:
			rect.position.y += (_start_lift - current_lift())
		draw_texture_rect(_model.viewport.get_texture(), rect, false, render_tint())


class Cnc4BuildingDeathNode:
	extends Node2D
	var _model = null
	var _death: Death
	var _world = null
	var _bid := ""
	var _radius := 30.0
	var _col := Color(0.94, 0.71, 0.16)
	var _heading := PI * 0.5
	var _dur := 1.0
	var _age := 0.0
	var _blast_acc := 0.0
	var _debris_spawned := false
	var _final_done := false
	var _stage_3d_rendered := false
	var _in_water := false
	var _lift := 0.0
	var _sink_depth := 44.0
	var _tilt_dir := 1.0

	func setup(model, bid: String, world_pos: Vector2, radius: float, col := Color(0.94, 0.71, 0.16), heading := PI * 0.5, world = null, stage_3d := false, in_water := false, lift_px := 0.0) -> void:
		_model = model
		_bid = bid
		_world = world
		_death = Death.for_actor(bid, model.is_ra3_building())
		_radius = radius
		_col = col
		_heading = heading
		_stage_3d_rendered = stage_3d
		_in_water = in_water
		_lift = lift_px
		_tilt_dir = -1.0 if randf() < 0.5 else 1.0
		var box_h: float = float(model._body_box.end.y * model.model_scale) if (model != null and model._body_box.size.y > 1.0) else 0.0
		_sink_depth = clampf(maxf(radius * 0.95, box_h * 0.78), 32.0, 135.0)
		position = world_pos
		add_child(model)
		_dur = _death.collapse_time
		_model.sample_collapse(Vector3.ZERO, 0.0, 0.0, not _stage_3d_rendered, 0.12)
		NativeFx.spawn_death_explosion(position, _death.collapse_start)
		queue_redraw()

	func _visible_to_player() -> bool:
		if not is_instance_valid(_world):
			return true
		return bool(_world.position_visible_to("ally", position))

	func render_tint() -> Color:
		var k := clampf(_age / maxf(0.05, _dur), 0.0, 1.0)
		var alpha := 1.0 if k < 0.62 else clampf(1.0 - (k - 0.62) / 0.38, 0.0, 1.0)
		var dark := lerpf(0.80, 0.32, k)
		return Color(dark, dark * 0.94, dark * 0.90, alpha)

	func _spawn_collapse_debris() -> void:
		if _debris_spawned:
			return
		_debris_spawned = true
		var layer := NativeFx._layer()
		if layer == null:
			return
		_death.scatter(layer, position, _heading, _death.collapse_debris, _col)
		if not _death.extra_debris.is_empty():
			preload("res://scripts/render/native_debris.gd").spawn_profile(layer, _death.extra_debris, position, _heading + 0.65, _death.collapse_debris * 0.92, _col)

	func _process(delta: float) -> void:
		if get_tree().paused or (is_instance_valid(_world) and (_world.paused or _world.ended)):
			return
		var nd := BattleClock.native_visual_delta(delta)
		_age += nd
		if _age >= _dur:
			_spawn_collapse_debris()
			if not _final_done:
				_final_done = true
				NativeFx.spawn_death_explosion(position, _death.collapse_end)
			queue_free()
			return
		var k := clampf(_age / _dur, 0.0, 1.0)
		if not _debris_spawned and k >= 0.14:
			_spawn_collapse_debris()
		var amp := (1.0 - k * 0.25) * (5.0 if _radius >= 40.0 else 3.0)
		var shake := Vector3(randf_range(-amp, amp), 0.0, randf_range(-amp, amp))
		var sink := k * k * _sink_depth
		var tilt := _tilt_dir * (k * k * 0.32)
		if _stage_3d_rendered:
			_tick_collapse_ra3_map(nd, k, shake, sink, tilt)
		else:
			_tick_collapse_ra2_map(nd, k, shake, sink, tilt)

	func _tick_collapse_ra2_map(nd: float, k: float, shake: Vector3, sink: float, tilt: float) -> void:
		var vis := _visible_to_player()
		_model.sample_collapse(shake, sink, tilt, vis, k)
		_tick_collapse_blasts(nd, k)
		queue_redraw()

	func _tick_collapse_ra3_map(nd: float, k: float, shake: Vector3, sink: float, tilt: float) -> void:
		_model.sample_collapse(shake, sink, tilt, false, k)
		_tick_collapse_blasts(nd, k)

	func _tick_collapse_blasts(nd: float, k: float) -> void:
		_blast_acc += nd
		var step_t := 0.24 if _radius >= 40.0 else 0.21
		if _blast_acc >= step_t:
			_blast_acc = 0.0
			var off := Vector2(randf_range(-_radius * 0.72, _radius * 0.72), randf_range(-_radius * 0.62, _radius * 0.62))
			NativeFx.spawn_death_explosion(position + off, 1.18 if _radius >= 40.0 else 0.85)
			var layer := NativeFx._layer()
			if layer != null:
				var dust_dir := off.normalized() if off.length_squared() > 1.0 else Vector2.from_angle(randf() * TAU)
				layer.spawn_sprite("FXArtilleryBlast_4x4", position + dust_dir * (_radius * 0.65), 22.0, 56.0 * (0.85 + 0.4 * k), 0.62, Color(0.66, 0.61, 0.52, 0.56), false, 1.0, 4, 4, randf() * TAU, dust_dir * 42.0, 4.0)

	func _draw() -> void:
		if _stage_3d_rendered or _model == null or _model.viewport == null or not _visible_to_player():
			return
		var k := clampf(_age / maxf(0.05, _dur), 0.0, 1.0)
		Iso.begin_lifted(self, _lift)
		draw_colored_polygon(Iso.ell(Vector2(0.0, _radius * 0.32), _radius * 1.15, _radius * 1.15), Color(0.0, 0.0, 0.0, 0.34 * (1.0 - k)))
		draw_texture_rect(_model.viewport.get_texture(), _model.draw_rect, false, render_tint())
