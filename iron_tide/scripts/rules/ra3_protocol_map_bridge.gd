extends RefCounted
## RA3 苏联指挥官机密协议的地图调用隔离层。
## 明确拆分两套地图调用路径：
## - RA2 2D 地图路径（ra2_*）：2D 平面坐标、2D 单位半径拾取、effects_root/Ra3ProtocolFx 2D 节点、2D 水面着色器。
## - RA3 3D 地图路径（ra3_*）：Ra3World3DStage 3D 射线与屏幕实体拾取、3D 舞台直驱协议渲染、3D 海洋着色器。
## 规则层（ra3_soviet_protocols.gd）只调用本桥接接口，不直接揉杂 2D 节点与 3D 舞台分支。

const FX_SCRIPT := preload("res://scripts/units/ra3_protocol_fx.gd")
const FX_NODE_NAME := "Ra3ProtocolFx"

## 判定当前战场是否处于活跃的 RA3 3D 透视地图管线。
static func is_ra3_3d_map(world) -> bool:
	return Ra3World3DStage.is_active_for(world)

## 判定当前战场底图是否属于 RA3 地图布局（无论当前是有头 3D 舞台还是无头模拟）。
static func is_ra3_map_layout(world) -> bool:
	if not is_instance_valid(world) or not world.has_method("map_layout"):
		return false
	var layout := str(world.map_layout())
	return layout.begins_with("ra3_") or Ra3World3DStage.has_3d_map(layout)

## 返回当前地图管线标签（供测试与诊断核对）。
static func pipeline_kind(world) -> String:
	return "ra3_3d" if is_ra3_3d_map(world) else "ra2_2d"

# ================================================================== 统一按地图管线分派

static func point_in_bounds(world, point: Vector2) -> bool:
	if is_ra3_3d_map(world):
		return ra3_point_in_bounds(world, point)
	return ra2_point_in_bounds(world, point)

static func ensure_presentation(world) -> void:
	if is_ra3_3d_map(world):
		ra3_ensure_presentation(world)
	else:
		ra2_ensure_presentation(world)

static func pick_irradiate_target(world, point: Vector2, search_radius := 44.0, side := "ally", screen_pos := Vector2.INF):
	if is_ra3_3d_map(world):
		return ra3_pick_irradiate_target(world, point, search_radius, side, screen_pos)
	return ra2_pick_irradiate_target(world, point, search_radius, side)

static func sync_water_implosions(world, events: Array) -> void:
	if is_ra3_3d_map(world):
		ra3_sync_water_implosions(world, events)
	else:
		ra2_sync_water_implosions(world, events)

static func reveal_protocol_area(world, side: String, point: Vector2, radius: float, duration: float = 8.0) -> void:
	if not is_instance_valid(world) or world.fog == null or not point.is_finite():
		return
	var r := maxf(radius, world.fog.SUPERWEAPON_REVEAL_RADIUS)
	if world.fog.has_method("reveal_protocol_area"):
		world.fog.reveal_protocol_area(side, point, r, duration)
	elif world.fog.has_method("reveal_superweapon_impact"):
		world.fog.reveal_superweapon_impact(point, r)

# ================================================================== RA2 2D 地图专属调用逻辑

static func ra2_point_in_bounds(world, point: Vector2) -> bool:
	if not is_instance_valid(world) or not point.is_finite():
		return false
	return Rect2(Vector2.ZERO, Vector2.ONE * float(world.map_size)).has_point(point)

static func ra2_ensure_presentation(world) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.effects_root):
		return
	var existing: Node = world.effects_root.get_node_or_null(FX_NODE_NAME)
	if existing != null:
		existing.visible = true
		existing.set_process(true)
		return
	var fx := FX_SCRIPT.new()
	fx.name = FX_NODE_NAME
	fx.world = world
	world.effects_root.add_child(fx)

static func ra2_pick_irradiate_target(world, point: Vector2, search_radius := 44.0, side := "ally"):
	const Protos = preload("res://scripts/rules/ra3_soviet_protocols.gd")
	if not is_instance_valid(world) or not point.is_finite():
		return null
	var best = null
	var best_d := search_radius
	for u in world.units:
		if not Protos._valid_irradiate_actor(world, u, side):
			continue
		var d: float = u.global_position.distance_to(point)
		var reach: float = maxf(24.0, float(u.radius) + 18.0)
		if d <= reach and d < best_d:
			best_d = d
			best = u
	return best

static func ra2_cast_at(world, side: String, slot: String, point: Vector2) -> bool:
	const Protos = preload("res://scripts/rules/ra3_soviet_protocols.gd")
	if not is_instance_valid(world) or not point.is_finite():
		return false
	var entry: Dictionary = Protos.active_node_for_slot(world, side, slot)
	var target = null
	if str(entry.get("target", "LOCATION")) == "OBJECT":
		target = ra2_pick_irradiate_target(world, point, 44.0, side)
	return Protos.cast_slot(world, side, slot, point, target)

static func ra2_sync_water_implosions(world, events: Array) -> void:
	var waves := PackedVector4Array()
	for ev in events:
		if not ev.get("vacuum", false) or not ev.get("over_water", false):
			continue
		var pos: Vector2 = ev.pos
		waves.append(Vector4(pos.x, pos.y, float(ev.age) - float(ev.delay), 1.0))
		if waves.size() == 4:
			break
	var count := waves.size()
	if count == 0 and not world.has_meta("active_implosions"):
		return
	if count > 0:
		world.set_meta("active_implosions", count)
	else:
		world.remove_meta("active_implosions")
	waves.resize(4)
	if is_instance_valid(world._water_layer):
		for surface in world._water_layer.get_children():
			if surface is Polygon2D:
				_set_water_waves(surface.material, waves, count)

# ================================================================== RA3 3D 地图专属调用逻辑

static func ra3_point_in_bounds(world, point: Vector2) -> bool:
	if not is_instance_valid(world) or not point.is_finite():
		return false
	if Rect2(Vector2.ZERO, Vector2.ONE * float(world.map_size)).has_point(point):
		return true
	var stage = world.stage_3d
	if is_instance_valid(stage) and stage.ready_ok:
		var xz: Vector2 = stage.world_2d_to_3d_xz(point)
		var half_x: float = float(stage.span_x_3d) * 0.5
		var half_z: float = float(stage.span_z_3d) * 0.5
		return absf(xz.x) <= half_x and absf(xz.y) <= half_z
	return false

static func ra3_ensure_presentation(world) -> void:
	# RA3 3D 地图直接由 Ra3World3DStage -> Ra3StageFeedback -> Ra3StageFx.draw_protocols 渲染，
	# 不依赖 2D effects_root/Ra3ProtocolFx 节点；若读档或模式切换遗留旧 2D 节点则停用其 2D 绘制。
	if not is_instance_valid(world) or not is_instance_valid(world.effects_root):
		return
	var legacy: Node = world.effects_root.get_node_or_null(FX_NODE_NAME)
	if legacy != null:
		legacy.visible = false
		legacy.set_process(false)

static func ra3_pick_irradiate_target(world, point: Vector2, search_radius := 44.0, side := "ally", screen_pos := Vector2.INF):
	const Protos = preload("res://scripts/rules/ra3_soviet_protocols.gd")
	if not is_instance_valid(world):
		return null
	var stage = world.stage_3d
	if is_instance_valid(stage) and stage.ready_ok:
		var sp: Vector2 = screen_pos if screen_pos.is_finite() else stage.resolve_pick_screen_pos(point)
		if sp.is_finite():
			var picked = stage.pick_actor_at_screen(sp, BattleRequest.friendly(side, "ally"), false)
			if picked != null and Protos._valid_irradiate_actor(world, picked, side):
				return picked
			# 3D 透视下允许屏幕投影近距吸附，避免点击载具车身顶部时射线落到车身后方地面。
			var best_screen = null
			var best_px := 42.0
			for u in world.units:
				if not Protos._valid_irradiate_actor(world, u, side):
					continue
				if not world.actor_visible_to(side, u):
					continue
				var usp: Vector2 = stage.world_2d_to_screen(stage.actor_visual_position(u), stage._unit_extra_y(u) + 0.9)
				if usp.x < -9000.0:
					continue
				var px_d := usp.distance_to(sp)
				var sc: float = maxf(0.5, stage.feedback.pixel_scale(stage, u.global_position))
				var reach_px := maxf(28.0, (float(u.radius) + 16.0) * sc)
				if px_d <= reach_px and px_d < best_px:
					best_px = px_d
					best_screen = u
			if best_screen != null:
				return best_screen
	return ra2_pick_irradiate_target(world, point, maxf(search_radius, 56.0), side)

static func ra3_cast_at_screen(world, side: String, slot: String, screen_pos: Vector2) -> bool:
	if not is_instance_valid(world) or not is_ra3_3d_map(world):
		return false
	var w2: Vector2 = world.stage_3d.screen_to_world_2d(screen_pos)
	return ra3_cast_at(world, side, slot, w2, screen_pos)

static func ra3_cast_at(world, side: String, slot: String, point: Vector2, screen_pos := Vector2.INF) -> bool:
	const Protos = preload("res://scripts/rules/ra3_soviet_protocols.gd")
	if not is_instance_valid(world) or not point.is_finite():
		return false
	var entry: Dictionary = Protos.active_node_for_slot(world, side, slot)
	var target = null
	if str(entry.get("target", "LOCATION")) == "OBJECT":
		target = ra3_pick_irradiate_target(world, point, 44.0, side, screen_pos)
		if target != null:
			point = target.global_position
	return Protos.cast_slot(world, side, slot, point, target)

static func ra3_sync_water_implosions(world, events: Array) -> void:
	var stage = world.stage_3d
	if not is_instance_valid(stage) or not stage.ready_ok:
		return
	var waves := PackedVector4Array()
	for ev in events:
		if not ev.get("vacuum", false) or not ev.get("over_water", false):
			continue
		var pos: Vector2 = stage.world_2d_to_3d_xz(ev.pos)
		var sc: float = 1.0 / maxf(0.01, float(stage.world_px_per_3d))
		waves.append(Vector4(pos.x, pos.y, float(ev.age) - float(ev.delay), sc))
		if waves.size() == 4:
			break
	var count := waves.size()
	if count == 0 and not world.has_meta("active_implosions"):
		return
	if count > 0:
		world.set_meta("active_implosions", count)
	else:
		world.remove_meta("active_implosions")
	waves.resize(4)
	_set_water_waves(stage._ocean_mat, waves, count)

static func _set_water_waves(mat: ShaderMaterial, waves: PackedVector4Array, count: int) -> void:
	if mat == null:
		return
	if count > 0:
		mat.set_shader_parameter("implosions", waves)
	mat.set_shader_parameter("implosion_count", count)
