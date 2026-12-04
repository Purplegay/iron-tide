extends Node2D
## C&C4 建筑出售视觉动画：在建筑立即逻辑退场并返还资金后，接管其 3D 模型倒放部署剪辑收回地底。
## 双地图路径独立分流：RA2 等距地图驱动离屏 SubViewport + 地面阴影；RA3 三维舞台直接挂载主场景 3D 代理并关闭 SubViewport。

const DEFAULT_DURATION := 1.45

var model: Cnc4BuildingModel
var world
var building_id: String = ""
var radius := 36.0
var _on_water := false
var lift := 0.0
var clip_name: String = ""
var clip: Dictionary = {}
var progress := 1.0
var reverse_rate := 1.0 / DEFAULT_DURATION
var proxy := {}
var sink_root_bones: Array[int] = []
var sink_depth := 0.0
var _dust_acc := 0.0
var _material_map_angle := INF

static func _sale_duration(bid: String, m: Cnc4BuildingModel, dc: String) -> float:
	match bid:
		"C4GDI_MISSILE", "C4GDI_FALCON":
			return 1.00
		"C4GDI_MINING_STATION":
			return 1.25
		"C4GDI_CRAWLER_SUP":
			return 1.15
		"C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF":
			return 1.45
		"C4GDI_GUARDIAN", "C4GDI_BUNKER", "C4GDI_TUNNEL", "C4GDI_FOCUS", "C4GDI_SKYSTRIKE", "C4GDI_CRYSTAL_SHIELD", "C4GDI_ION_CANNON":
			return 1.50
	return clampf(m._ea_unpack_duration(dc), 0.90, 1.60)

static func play(b) -> Node2D:
	var m: Cnc4BuildingModel = b._cnc4_model
	if not is_instance_valid(m) or not is_instance_valid(m.rig) or not is_instance_valid(m.viewport) or not b.is_inside_tree():
		return null
	var dc := m._deploy_clip_name()
	var clip_data: Dictionary = m.clips.get(dc, {})
	if clip_data.is_empty():
		return null
	var start_progress := 1.0
	if b.under_construction:
		start_progress = clampf(b.build_elapsed / maxf(0.01, b.build_total), 0.0, 1.0)
		if start_progress <= 0.01:
			return null
	elif m._buildup_left > 0.0:
		start_progress = clampf(1.0 - m._buildup_left / maxf(0.01, m._buildup_duration), 0.0, 1.0)
	elif b._cnc4_unpack_left > 0.0 and b._cnc4_unpack_total > 0.01:
		start_progress = clampf(1.0 - b._cnc4_unpack_left / maxf(0.01, b._cnc4_unpack_total), 0.0, 1.0)

	var fx = load("res://scripts/buildings/cnc4_sale_fx.gd").new()
	fx.world = b.battle
	fx.building_id = str(b.building_id)
	fx.radius = float(b.radius)
	fx._on_water = bool(b._on_water) or bool(b.data.get("water_bound", false))
	fx.lift = float(b._ground_lift_px())
	fx.z_as_relative = false
	fx.z_index = b.z_index
	fx.visible = b.visible
	fx.model = m
	fx.clip_name = dc
	fx.clip = clip_data
	fx.progress = start_progress
	var duration := _sale_duration(fx.building_id, m, dc)
	fx.reverse_rate = 1.0 / maxf(0.25, duration)

	# 泰伯利亚采矿站（CPTR 剪辑）主塔身高度 ~168 未在骨骼中沉地，倒放期间同步压低根骨配合 ground_clip_y 整齐收入地底。
	if dc == "CPTR":
		for i in m.rig.get_bone_count():
			if m.rig.get_bone_parent(i) < 0:
				fx.sink_root_bones.append(i)
		fx.sink_depth = maxf(96.0, m._body_box.end.y + 8.0)

	b.get_parent().add_child(fx)
	fx.global_position = b.global_position
	fx.add_to_group("cnc4_sale_visuals")

	# 接管 3D 模型所有权，关闭原周期逻辑并切至地下裁切与施工层网格。
	m.set_process(false)
	m._detached = true
	m._set_ground_clip_value(-0.5)
	if m.source.get("has_build_layer", false) and dc in ["BLDA", "BLDB"]:
		for entry in m._mesh_entries:
			var node: MeshInstance3D = entry.get("node")
			if node != null and is_instance_valid(node):
				node.visible = str(entry.get("name", "")).begins_with("BUILD.") and int(entry.get("tier", 1)) <= m._tech_tier
	for light in [m.fire_light, m.dmg_light, m.build_light]:
		if is_instance_valid(light):
			light.hide()
	if is_instance_valid(m.shield_mesh_node):
		m.shield_mesh_node.hide()
	m.reparent(fx)
	m.actor = null
	b._cnc4_model = null

	fx._pose(0.0)
	return fx

func _is_visible_to_player() -> bool:
	if not is_instance_valid(world):
		return false
	return world.position_visible_to("ally", global_position)

func _process(delta: float) -> void:
	if not is_instance_valid(world) or world.paused or world.ended or get_tree().paused:
		return
	var step := BattleClock.native_visual_delta(delta)
	progress = maxf(0.0, progress - step * reverse_rate)
	if progress <= 0.0:
		queue_free()
		return
	_pose(step)

func _pose(step: float) -> void:
	if not is_instance_valid(model) or not is_instance_valid(model.rig):
		queue_free()
		return
	model.rig.reset_bone_poses()
	if not clip.is_empty():
		var max_f := maxf(0.0, float(clip.get("frames", 1)) - 1.0)
		model._sample_channels(clip, progress * max_f)
	if sink_depth > 0.0 and not sink_root_bones.is_empty():
		var sink_y := sink_depth * pow(1.0 - progress, 1.25)
		for bi in sink_root_bones:
			model.rig.set_bone_pose_position(bi, model.rig.get_bone_pose_position(bi) - Vector3(0.0, sink_y, 0.0))
	model.rig.force_update_all_bone_transforms()
	if step > 0.0 and _is_visible_to_player():
		_tick_sale_dust(step)
	_render_model()

func _tick_sale_dust(step: float) -> void:
	var layer := preload("res://scripts/render/native_fx.gd")._layer()
	if layer == null:
		return
	_dust_acc += step
	if _dust_acc < 0.16:
		return
	_dust_acc = 0.0
	var ang := randf() * TAU
	var dir := Vector2.from_angle(ang)
	var edge := global_position + dir * (radius * randf_range(0.50, 0.88))
	layer.spawn_sprite("FXArtilleryBlast_4x4", edge, 14.0, 34.0, 0.48, Color(0.75, 0.69, 0.56, 0.44), false, 1.0, 4, 4, randf() * TAU, dir * randf_range(20.0, 40.0), 4.0)

func _render_model() -> void:
	if Ra3World3DStage.is_active_for(world):
		_render_sale_ra3_map()
	else:
		_render_sale_ra2_map()

func _render_sale_ra3_map() -> void:
	var stage = world.stage_3d
	if not is_instance_valid(proxy.get("root")):
		proxy = {"root": Node3D.new()}
		stage._root_3d.add_child(proxy.root)
	stage._sync_native_geometry(proxy, self, model, model._world_angle, false)
	proxy.root.visible = _is_visible_to_player()
	if is_instance_valid(model.viewport):
		model.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _render_sale_ra2_map() -> void:
	var vis := _is_visible_to_player()
	visible = vis
	if not vis:
		if is_instance_valid(model.viewport):
			model.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var eff := Iso.eff_angle()
	if not is_equal_approx(_material_map_angle, eff):
		_material_map_angle = eff
		for mat in model.materials:
			mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -eff))
	model.hull.rotation.y = eff - model._world_angle
	if is_instance_valid(model.viewport):
		model.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _draw() -> void:
	if Ra3World3DStage.is_active_for(world) or not visible:
		return
	if not is_instance_valid(model) or not is_instance_valid(model.viewport):
		return
	Iso.begin_lifted(self, lift)
	draw_colored_polygon(Iso.ell(Vector2(0.0, radius * 0.32), radius * 1.15, radius * 1.15), Color(0.0, 0.0, 0.0, 0.34 * progress))
	draw_texture_rect(model.viewport.get_texture(), model.draw_rect, false)

func _exit_tree() -> void:
	if is_instance_valid(proxy.get("root")):
		proxy.root.queue_free()
