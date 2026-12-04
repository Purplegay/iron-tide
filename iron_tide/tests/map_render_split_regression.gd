extends Node

# Exercise the actual map dispatch and capture policy without a GPU or model assets.
class NativeProbe extends "res://scripts/render/native_unit_model.gd":
	var advances := 0
	func _advance_native_pose(_stage_damage: bool) -> void:
		advances += 1
		_animation_delta = 0.0
	func update_model_resolution(_width: float, _on_screen: bool) -> void:
		pass
	func _update_cnc4_resolution(_on_screen: bool) -> void:
		pass

class MirageProbe extends Ra3UnitModel:
	var advances := 0
	func advance_disguise(_delta: float) -> void:
		pass
	func _advance_mirage_pose(_nd: float) -> void:
		advances += 1
		_render_requested = true
	func update_model_resolution(_width: float, _on_screen: bool) -> void:
		pass

class BuildingProbe extends Cnc4BuildingModel:
	var advances := 0
	func _advance_building_pose(_stage_damage: bool) -> void:
		advances += 1
		_anim_accum = 0.0
	func _update_resolution(_on_screen: bool) -> void:
		pass

class RingProbe extends RefCounted:
	var radii: Array[float] = []
	var fill_alpha := 0.0
	var decal_paths: Array[String] = []
	func draw_disc(_stage, _canvas, _pos, radius: float, fill: Color, _outline: Color, _width: float) -> void:
		radii.append(radius)
		fill_alpha = fill.a
	func draw_ring(_stage, _canvas, _pos, radius: float, _color) -> void:
		radii.append(radius)
	func draw_protocol_decal(_stage, _canvas, _pos, radius: float, tex: Texture2D, tint: Color, _angle: float) -> void:
		radii.append(radius)
		fill_alpha = tint.a
		decal_paths.append(tex.resource_path if tex != null else "")

var checks := 0
var failed := 0

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", label)

func _ready() -> void:
	call_deferred("_run")

func _check_event_captures(world, stage, unit, building) -> void:
	var structure := Cnc4BuildingModel.new()
	var vehicle := preload("res://scripts/units/cnc4_unit_model.gd").new()
	var infantry := Ra3HeroInfantryModel.new()
	var hero := HeroVehicle3DModel.new()
	for model in [structure, vehicle, infantry, hero]:
		model.actor = building if model == structure else unit
		model.viewport = SubViewport.new()
		model.add_child(model.viewport)
	for use_stage in [false, true, false]:
		world.stage_3d = stage if use_stage else null
		world.visible = not use_stage
		var expected := SubViewport.UPDATE_DISABLED if use_stage else SubViewport.UPDATE_ONCE
		structure.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		structure.set_world_angle(0.42)
		_check(structure.viewport.render_target_update_mode == expected, "building rotation")
		structure.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		structure.set_tech_tier(2)
		_check(structure.viewport.render_target_update_mode == expected, "building tech")
		structure.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		structure.trigger_fire()
		_check(structure.viewport.render_target_update_mode == expected, "building firing")
		vehicle.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vehicle.set_cnc4_damaged(not vehicle._cnc4_dmg_active)
		_check(vehicle.viewport.render_target_update_mode == expected, "vehicle damage")
		vehicle.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vehicle.sync_cnc4_tech_tier(2)
		_check(vehicle.viewport.render_target_update_mode == expected, "vehicle tech")
		infantry.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		infantry.set_house_color(Color.RED if infantry._last_color != Color.RED else Color.BLUE)
		_check(infantry.viewport.render_target_update_mode == expected, "infantry team color")
		hero.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		hero._render_needed = true
		_check(hero.sync_physics_pose() == (not use_stage), "physics redraw owner")
		_check(hero.viewport.render_target_update_mode == expected, "hero physics pose")
	for model in [structure, vehicle, infantry, hero]:
		model.free()

func _check_protocol_projection(world, stage) -> void:
	var rings := RingProbe.new()
	var key := preload("res://scripts/units/ra3_protocol_fx.gd").EVENTS_KEY
	var saved = world.allied_state.get(key)
	world.stage_3d = stage
	world.allied_state[key] = [{"kind": "bounty_pulse", "age": 0.5, "duration": 1.0, "radius": 80.0, "pos": world.player_start()}]
	var count := preload("res://scripts/world/ra3_stage_ra3_fx.gd").draw_protocols(rings, stage, null, world)
	_check(count == 1 and rings.radii.size() == 1, "one direct protocol draw without legacy canvas")
	_check(rings.radii.size() == 1 and is_equal_approx(rings.radii[0], 56.8), "protocol native decal radius at half time")
	_check(is_equal_approx(rings.fill_alpha, 0.45), "bounty pulse native decal fades at half time")
	_check(rings.decal_paths.size() == 1 and rings.decal_paths[0].ends_with("Target_Soviet_CashBounty.png"), "bounty pulse uses native Target_Soviet_CashBounty decal")
	if saved == null: world.allied_state.erase(key)
	else: world.allied_state[key] = saved
	world.stage_3d = null

func _check_supply_maps(world, stage) -> void:
	var supply := preload("res://scripts/world/cnc4_supply_display.gd").new()
	world.add_child(supply)
	var ground := {"drops": [{"kind": "green", "pos": Vector2.ZERO}], "homes": {}}
	stage._root_3d = Node3D.new()
	stage.add_child(stage._root_3d)
	world.stage_3d = stage
	supply.sync(ground, world)
	_check(supply.views.is_empty(), "3D supply sync skips offscreen cameras")
	supply.sync_stage(stage)
	_check(supply.models.size() == 1 and is_instance_valid(supply.models[0]) and supply.models[0].get_child_count() > 0, "3D supply meshes built directly")
	ground.drops.clear()
	supply.sync(ground, world)
	supply.sync_stage(stage)
	_check(supply.models.is_empty(), "3D supply removed after pickup")
	world.stage_3d = null
	ground.drops.append({"kind": "green", "pos": Vector2.ZERO})
	supply.sync(ground, world)
	_check(supply.views.has("green"), "2D supply creates texture")
	_check(not supply.is_processing(), "2D supply stays idle without carriers")
	var carrier = world.spawn_unit("C4GDI_HUNTER", "ally", Vector2(200, 120))
	carrier.special["cnc4_crystal"] = "green"
	supply.sync(ground, world)
	_check(supply.is_processing(), "2D supply redraws every frame while carrying crystal")
	carrier.global_position = Vector2(260, 160)
	var carried_items := supply.items.filter(func(it): return it.has("carrier"))
	_check(carried_items.size() == 1 and supply._item_draw_pos_ra2(carried_items[0]).is_equal_approx(Iso.dir(carrier.global_position) - Vector2(0, 50)), "2D carried crystal tracks carrier without 0.2s jump")
	world.stage_3d = stage
	supply.sync(ground, world)
	_check(not supply.is_processing(), "3D supply disables 2D per-frame redraw")
	supply.sync_stage(stage)
	var carried_idx := supply.items.find(carried_items[0])
	_check(carried_idx >= 0 and supply.models[carried_idx].visible, "3D carried crystal visible on stage")
	carrier.special.erase("cnc4_crystal")
	supply.sync_stage(stage)
	_check(not supply.models[carried_idx].visible, "3D carried crystal hides immediately after delivery")
	world.stage_3d = null
	supply.sync(ground, world)
	_check(not supply.is_processing(), "2D supply stops per-frame redraw after delivery")
	carrier.queue_free()
	supply.free()

func _check_exhaust(world, stage, point: Vector2) -> void:
	for uid in ["C4GDI_ORCA", "C4GDI_HURRICANE", "C4GDI_HAMMERHEAD", "C4GDI_FIREHAWK", "C4GDI_KODIAK", "C4GDI_PALADIN", "C4GDI_SPANNER", "C4GDI_ARCHANGEL", "C4GDI_THUNDERHEAD"]:
		var plane = world.spawn_unit(uid, "ally", point)
		var model := preload("res://scripts/units/cnc4_unit_model.gd").new()
		model.actor = plane
		plane.add_child(model)
		model._build()
		var body := Node3D.new()
		add_child(body)
		world.stage_3d = null
		var count := model._cnc4_exhaust_world_points().size()
		var expected_count := 4 if uid in ["C4GDI_HAMMERHEAD", "C4GDI_KODIAK", "C4GDI_THUNDERHEAD"] else 2
		_check(count == expected_count, uid + " real exhaust sockets")
		print("EXHAUST ", uid, " sockets=", count)
		world.stage_3d = stage
		_check(model._cnc4_exhaust_world_points().is_empty(), uid + " no duplicate 2D flame")
		for i in 3:
			body.position = Vector3(4, 8, -3) * i
			body.rotation = Vector3(0.15, 0.8, 0.2) * i
			body.scale = model.hull.scale * 1.5 / stage.world_px_per_3d
			if i == 2:
				var idx: int = body.get_meta("cnc4_exhaust")[0][0]
				model.rig.set_bone_pose_position(idx, model.rig.get_bone_pose_position(idx) + Vector3.UP)
				model.rig.force_update_all_bone_transforms()
			model.sync_stage_exhaust(body, i * 0.13, stage.world_px_per_3d)
			_check(body.get_child_count() == count, uid + " stable jet count")
			for jet in body.get_meta("cnc4_exhaust"):
				var expected := body.global_transform * model.rig.get_bone_global_pose(jet[0]).origin
				_check(jet[1].global_position.is_equal_approx(expected), uid + " follows socket")
		world.stage_3d = null
		_check(model._cnc4_exhaust_world_points().size() == count, uid + " restored 2D")
		body.free()
		model.free()

func _check_stage_shields(stage, unit, building) -> void:
	var proxy := {"root": Node3D.new()}
	var original: Dictionary = unit.special
	unit.special = {}
	stage._sync_unit_shield(proxy, unit)
	_check(not proxy.has("shield_shell"), "no shell before shielding")
	for key in ["tungsten", "sparkcore"]:
		unit.special = {key: {"shield_hp": 35.0}}
		stage._sync_unit_shield(proxy, unit)
		_check(proxy.shield_state.amount == 35.0, key + " standalone shield")
		_check(proxy.has("shield_shell") and proxy.shield_shell.visible, key + " visible")
	unit.special = {"rescue_shield": true}
	stage._sync_unit_shield(proxy, unit)
	_check(proxy.shield_state.protected and proxy.root.get_child_count() == 1, "rescue reuses one shield")
	var shell: MeshInstance3D = proxy.shield_shell
	_check(shell.mesh != null and shell.material_override != null and shell.scale.is_finite(), "shield mesh and material")
	unit.special = {}
	stage._sync_unit_shield(proxy, unit)
	_check(not shell.visible, "shield broken")
	unit.special = {"rescue_shield": true}
	stage._sync_unit_shield(proxy, unit)
	_check(shell.visible and shell == proxy.shield_shell, "shield restored")
	unit._dead = true
	stage._sync_unit_shield(proxy, unit)
	_check(not shell.visible, "shield hidden on death")
	unit._dead = false
	unit.special = {"cnc4_temp_shield": 25.0}
	stage._sync_unit_shield(proxy, unit)
	_check(shell.visible, "temporary unit shield")
	proxy.native = Node3D.new()
	proxy.root.add_child(proxy.native)
	proxy.native_shield = MeshInstance3D.new()
	proxy.native.add_child(proxy.native_shield)
	stage._sync_unit_shield(proxy, unit)
	_check(not shell.visible, "native shield takes precedence")
	proxy.native_shield.hide()
	stage._sync_unit_shield(proxy, unit)
	_check(shell.visible, "generic fallback")
	unit.special = original
	proxy.root.free()
	var old: Dictionary = building.special
	building.special = {"force_shield_left": 3.0}
	_check(stage.ShieldReadout.summary(building, false).protected, "building protection")
	var side: String = building.side
	building.side = "enemy"
	building.special = {"brutal_shield": 30.0}
	stage.ShieldVisual.sync(building, 30.0)
	_check(building.shield_sprite.visible, "isometric building shield")
	stage.ShieldVisual.sync(building, 0.0)
	_check(not building.shield_sprite.visible, "isometric building shield broken")
	for key in ["root", "node"]:
		var anchor := Node3D.new()
		anchor.scale = Vector3.ONE * (0.2 if key == "node" else 1.0)
		var rec := {key: anchor}
		building.special = {"brutal_shield": 40.0}
		stage._sync_building_shield(rec, building)
		var dome: MeshInstance3D = rec.shield_shell
		_check(dome.visible and dome.get_parent() == anchor, "building shield " + key)
		_check(is_equal_approx(dome.scale.x * anchor.scale.x * dome.mesh.get_aabb().size.x, stage.building_selection_ring(building).radius * 2.0 / stage.world_px_per_3d), "scaled building shield")
		for hp in [5.0, 0.0, 25.0]:
			building.special.brutal_shield = hp
			stage._sync_building_shield(rec, building)
			_check(dome.visible == (hp > 0) and anchor.get_child_count() == 1, "building damage and recharge")
		stage._hide_shield(rec)
		_check(not dome.visible, "fog hides shield")
		anchor.free()
	building.side = side
	building.special = old

func _check_shield_pixels(stage, unit, building) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 320)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	viewport.world_3d = World3D.new()
	viewport.world_3d.environment = environment
	add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.environment = environment
	camera.position = Vector3(0, 7, 15)
	camera.look_at(Vector3.UP)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.0
	var left := {"root": Node3D.new()}
	var right := {"root": Node3D.new()}
	viewport.add_child(left.root)
	viewport.add_child(right.root)
	left.root.position.x = -4.0
	right.root.position.x = 4.0
	var saved_unit: Dictionary = unit.special
	var saved_building: Dictionary = building.special
	var side: String = building.side
	building.side = "enemy"
	for hp in [50.0, 25.0, 0.0, 10.0]:
		unit.special = {"tungsten": {"shield_hp": hp}}
		building.special = {"brutal_shield": hp}
		stage._sync_unit_shield(left, unit)
		stage._sync_building_shield(right, building)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame := viewport.get_texture().get_image()
		var counts := [0, 0]
		for y in frame.get_height():
			for x in frame.get_width():
				var color := frame.get_pixel(x, y)
				if maxf(color.r, maxf(color.g, color.b)) > 0.06:
					counts[int(x >= 320)] += 1
		print("SHIELD_GPU hp=", hp, " pixels=", counts)
		for count in counts:
			_check(count > 150 if hp > 0 else count == 0, "GPU shield pixels " + str(count))
	unit.special = saved_unit
	building.special = saved_building
	building.side = side
	viewport.queue_free()

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 4:
		await get_tree().physics_frame
	var world = screen.battle
	var point: Vector2 = world.player_start()
	var unit = world.spawn_unit("C4GDI_HUNTER", "ally", point)
	var building = world._place_building("NALASR", "ally", point + Vector2(80, 0), true)
	var stage := Ra3World3DStage.new()
	stage.ready_ok = true
	stage.battle = world
	var cnc := NativeProbe.new()
	cnc._is_cnc4 = true
	for model in [cnc, NativeProbe.new(), MirageProbe.new(), BuildingProbe.new()]:
		model.actor = building if model is BuildingProbe else unit
		model.viewport = SubViewport.new()
		model.add_child(model.viewport)
		model.actor.visible = true
		for use_stage in [false, true, false]:
			world.stage_3d = stage if use_stage else null
			world.visible = not use_stage
			model.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			var before: int = model.advances
			model._process(0.1)
			var expected := SubViewport.UPDATE_DISABLED if use_stage else SubViewport.UPDATE_ONCE
			_check(model.advances == before + 1, "one pose update " + str(model) + str(use_stage))
			_check(model.viewport.render_target_update_mode == expected, "capture policy " + str(model) + str(use_stage))
		model.free()
	_check_stage_shields(stage, unit, building)
	if DisplayServer.get_name() != "headless":
		await _check_shield_pixels(stage, unit, building)
	_check_event_captures(world, stage, unit, building)
	_check_protocol_projection(world, stage)
	_check_supply_maps(world, stage)
	_check_exhaust(world, stage, point)
	_check_cnc4_sale_split(world, stage, point)
	_check_cnc4_collapse_split(world, stage, point)
	stage.free()
	print("MAP_RENDER_SPLIT checks=", checks, " failed=", failed)
	get_tree().quit(1 if failed else 0)

func _check_cnc4_sale_split(world, stage, point: Vector2) -> void:
	var added_stage: bool = not stage.is_inside_tree()
	if added_stage:
		add_child(stage)
		stage.set_process(false)
	for use_stage in [false, true]:
		world.stage_3d = stage if use_stage else null
		world.visible = not use_stage
		var b = world._place_building("C4GDI_GUARDIAN", "ally", point + Vector2(180, 0), true)
		var m := Cnc4BuildingModel.new_for_data(b.data)
		m.actor = b
		b.add_child(m)
		m._build(false)
		b._cnc4_model = m
		var fx = preload("res://scripts/buildings/building_sale_fx.gd").play(b)
		_check(fx != null and fx.is_in_group("cnc4_sale_visuals"), "cnc4 sale split spawns fx stage=" + str(use_stage))
		if fx != null:
			var expected := SubViewport.UPDATE_DISABLED if use_stage else SubViewport.UPDATE_ONCE
			_check(m.viewport.render_target_update_mode == expected, "cnc4 sale viewport policy stage=" + str(use_stage))
			_check(is_instance_valid(fx.proxy.get("root")) == use_stage, "cnc4 sale 3d proxy split stage=" + str(use_stage))
			fx.free()
		b.free()
	world.stage_3d = null
	if added_stage:
		remove_child(stage)

func _check_husks(world, stage, point: Vector2, use_stage: bool) -> void:
	var native := preload("res://scripts/render/native_fx.gd")
	for id in ["C4GDI_MAMMOTH", "C4GDI_MASTODON", "C4GDI_RHINO"]:
		var u = world.spawn_unit(id, "ally", point)
		u.hull_angle = 0.68
		if u._ra3_model == null:
			var m = preload("res://scripts/render/native_unit_model.gd").new_for_data(u.data)
			m.actor = u
			u.add_child(m)
			m._build()
			u._ra3_model = m
		var h := Cnc4PlayerPowers.on_unit_killed(world, u)
		_check(not h.is_empty() and native.spawn_unit_death(u, null, h), "husk death " + id)
		var layer = native._layer()
		var fx = layer.get_child(-1)
		for restored in [false, true]:
			if restored:
				native.restore_husks(world)
				fx = layer.get_child(-1)
			if use_stage:
				stage._sync_death_proxies(0.03)
			fx._age = fx._total_dur + 2.0
			fx._process(0.1)
			var label := "%s stage=%s restored=%s" % [id, use_stage, restored]
			_check(fx._settled and not fx.is_queued_for_deletion() and fx.render_tint().a == 1.0, "persistent " + label)
			_check(fx._uid == id and fx.position == h.pos and is_equal_approx(fx._heading, h.angle) and fx._model._cnc4_dmg_active, "damaged " + label)
			if use_stage:
				stage._sync_death_proxies(0.03)
				_check(not stage._death_proxies[fx.get_instance_id()].parts.is_empty(), "geometry " + label)
			else:
				_check(fx._model.viewport.render_target_update_mode == SubViewport.UPDATE_ONCE, "capture " + label)
			if restored:
				if id == "C4GDI_MAMMOTH":
					var engineer = world.spawn_unit("C4GDI_ENGINEER", "enemy", h.pos)
					h.capture_side = "enemy"
					h.capture_prog = 0.99
					Cnc4PlayerPowers.tick(world, 0.1)
					_check(h.capture_prog >= 1.0, "capture " + label)
					engineer.free()
				elif id == "C4GDI_RHINO":
					h.left = 0.05
					Cnc4PlayerPowers.tick(world, 0.1)
					_check(h.left <= 0.0, "timeout " + label)
				else:
					Cnc4PlayerPowers.damage_husks_in_radius(world, h.pos, 20.0, 999999.0, "enemy")
				_check(not Cnc4PlayerPowers.husks_of(world).has(h), "state removed " + label)
				fx._process(0.1)
				_check(fx.is_queued_for_deletion(), "removed " + label)
			var key: int = fx.get_instance_id()
			fx.free()
			if use_stage:
				stage._sync_death_proxies(0.03)
				_check(not stage._death_proxies.has(key), "proxy removed " + label)
		u.free()

func _check_cnc4_collapse_split(world, stage, point: Vector2) -> void:
	var native_fx := preload("res://scripts/render/native_fx.gd")
	var prev_headless: bool = native_fx._allow_headless_layer
	native_fx._allow_headless_layer = true
	var added_stage: bool = not stage.is_inside_tree()
	if added_stage:
		add_child(stage)
		stage.set_process(false)
	if not is_instance_valid(stage._root_3d):
		stage._root_3d = Node3D.new()
		stage.add_child(stage._root_3d)
	for use_stage in [false, true]:
		world.stage_3d = stage if use_stage else null
		world.visible = not use_stage
		_check_husks(world, stage, point, use_stage)
		var b = world._place_building("C4GDI_GUARDIAN", "ally", point + Vector2(220, 0), true)
		var m := Cnc4BuildingModel.new_for_data(b.data)
		m.actor = b
		b.add_child(m)
		m._build(false)
		b._cnc4_model = m
		var ok: bool = native_fx.spawn_building_death(b)
		var deaths := get_tree().get_nodes_in_group("cnc4_building_deaths")
		_check(ok and not deaths.is_empty(), "cnc4 collapse split spawns death node stage=" + str(use_stage))
		if not deaths.is_empty():
			var fx = deaths.back()
			fx._process(0.15)
			if use_stage:
				stage._sync_death_proxies(0.03)
			var expected := SubViewport.UPDATE_DISABLED if use_stage else SubViewport.UPDATE_ONCE
			_check(m.viewport.render_target_update_mode == expected, "cnc4 collapse viewport policy stage=" + str(use_stage))
			_check(stage._death_proxies.has(fx.get_instance_id()) == use_stage, "cnc4 collapse 3d proxy split stage=" + str(use_stage))
			fx.free()
			if use_stage:
				stage._sync_death_proxies(0.03)
		b.free()
	native_fx._allow_headless_layer = prev_headless
	world.stage_3d = null
	if added_stage:
		remove_child(stage)
