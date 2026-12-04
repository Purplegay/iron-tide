extends Node2D

const Layers = preload("res://scripts/buildings/ra3_soviet_layers.gd")
const DURATION := 1.45

var model: Cnc4BuildingModel
var world
var building_id: String
var _on_water: bool
var wet: bool
var lift: float
var clip: Dictionary
var progress := 1.0
var reverse_rate := 1.0 / DURATION
var proxy := {}
var collapsing := false
var collapse_age := 0.0
var sink_depth := 0.0

static func play(b, manual_cancel := false) -> Node2D:
	var m: Cnc4BuildingModel = b._cnc4_model
	if not is_instance_valid(m.rig) or not is_instance_valid(m.viewport): return null
	var fx = new()
	fx.world = b.battle
	fx.building_id = b.building_id
	fx._on_water = Layers.on_water(b)
	fx.wet = fx._on_water
	fx.lift = b._ground_lift_px()
	fx.z_as_relative = false
	fx.z_index = b.z_index
	fx.visible = b.visible
	fx.material = b.material
	fx.model = m
	fx.collapsing = manual_cancel
	fx.clip = m.clips.get(m._deploy_clip_name(), {})
	if b.under_construction:
		fx.progress = clampf(b.build_elapsed / maxf(0.01, b.build_total), 0.0, 1.0)
		# Keep early cancellations visible without jumping ahead in the build clip.
		fx.reverse_rate = fx.progress / maxf(0.35, DURATION * fx.progress)
	elif b._cnc4_unpack_left > 0:
		fx.progress = clampf(1.0 - b._cnc4_unpack_left / maxf(0.01, b._cnc4_unpack_total), 0.0, 1.0)
	elif m._buildup_left > 0:
		fx.progress = clampf(1.0 - m._buildup_left / maxf(0.01, m._buildup_duration), 0.0, 1.0)
	b.get_parent().add_child(fx)
	fx.global_position = b.global_position
	fx.add_to_group("ra3_cancel_visuals" if manual_cancel else "ra3_sale_visuals")
	if manual_cancel:
		fx.sink_depth = maxf(45.0, m.frame_size.y * 0.48)
		Ra3Wreck.spawn_building(b, fx.progress)
		fx._dust(b.radius)
	m.set_process(false)
	m._set_ground_clip_value(-1.0 if b.data.get("water_bound", false) else -0.5)
	m.reparent(fx)
	m.actor = null
	b._cnc4_model = null
	for light in [m.fire_light, m.dmg_light, m.build_light]:
		if is_instance_valid(light): light.hide()
	fx._pose()
	return fx

func _process(delta: float) -> void:
	if world.paused or world.ended: return
	var step := BattleClock.native_visual_delta(delta)
	if collapsing:
		collapse_age += step
		if collapse_age >= 0.72:
			queue_free()
			return
		var k := collapse_age / 0.72
		var shake := Vector3(sin(k * 36.0), 0.0, sin(k * 25.0)) * 1.6 * (1.0 - k)
		model.sample_collapse(shake, sink_depth * k * k, 0.48 * k)
		_render_model()
		return
	progress = maxf(0.0, progress - step * reverse_rate)
	if progress <= 0.0:
		queue_free()
		return
	_pose()

func _pose() -> void:
	model.rig.reset_bone_poses()
	if not clip.is_empty():
		model._sample_channels(clip, progress * maxf(0, float(clip.frames) - 1.0))
	# The outpost has only an unpack layer, with no main BLD clip.
	Layers.sample_layers(model, building_id, wet, progress, true, 0.0)
	_render_model()

func _dust(radius: float) -> void:
	var layer := preload("res://scripts/render/native_fx.gd")._layer()
	if layer == null: return
	var spread := clampf(radius, 20.0, 65.0)
	var tint := Color(0.72, 0.79, 0.83, 0.68) if wet else Color(0.78, 0.69, 0.55, 0.72)
	for i in 8:
		var dir := Vector2.from_angle(i * TAU / 8.0 + 0.23)
		var smoke := i % 2 == 0
		var cells := 2 if smoke else 4
		layer.spawn_sprite("FXSmoke4x" if smoke else "FXArtilleryBlast_4x4",
			global_position + dir * spread * 0.7, 0.88 * spread, 3.1 * spread,
			0.88, tint, false, 1.0, cells, cells, i * 2.4, dir * spread * 1.65, -4.0)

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
	preload("res://scripts/world/ra3_stage_particles.gd").sale(proxy,self,get_process_delta_time())
	model.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _render_sale_ra2_map() -> void:
	model.hull.rotation.y = Iso.eff_angle() - model._world_angle
	model.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _draw() -> void:
	if Ra3World3DStage.is_active_for(world): return
	Iso.begin_lifted(self, lift)
	draw_texture_rect(model.viewport.get_texture(), model.draw_rect, false)

func _exit_tree() -> void:
	if is_instance_valid(proxy.get("root")):
		proxy.root.queue_free()
