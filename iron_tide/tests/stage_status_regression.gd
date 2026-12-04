extends Node

var _checks := 0
var _failed := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL ", label)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	Cnc4GdiFx._allow_headless_layer = true
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	cfg.faction = "gdi"
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for _i in 4:
		await get_tree().physics_frame
	var world = screen.battle
	var st = world.stage_3d
	_check(st != null and st.ready_ok, "3d stage ready")
	if st == null or not st.ready_ok:
		get_tree().quit(1)
		return
	var base_pt: Vector2 = preload("res://scripts/world/native_maps.gd").start("ra3_infinity_isle", false)
	var center := base_pt + Vector2(210, 150)
	st.set_camera_pose(center, 45.0, 32.0, 52.0)
	Cnc4Progression.set_tech_tier(world, "ally", 3, false)
	world.clear_selection()

	var unit = world.spawn_unit("C4GDI_HUNTER", "ally", center + Vector2(-60, -45))
	var other = world.spawn_unit("C4GDI_HUNTER", "ally", center + Vector2(-65, 52))
	var tank = world.spawn_unit("MTNK", "ally", center + Vector2(0, 65))
	var lab = world._place_building("GAPOWR", "ally", center + Vector2(65, -50), true)
	var charge = world._place_building("GAPOWR", "ally", center + Vector2(110, 65), true)
	for i in 3:
		await get_tree().physics_frame
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	st._sync_entities(0.0)
	var temporal = preload("res://scripts/units/temporal_visual.gd")
	other.special.temporal_target = unit
	other.special.temporal_work = unit.max_hp * 0.35
	other.special.temporal_skin = "time_fracture"
	unit.special.temporal_by = other
	lab.special.airstrike_mark = {}
	charge.special.c4_left = 1.0
	for obj in [unit, lab, charge]:
		temporal.sync(obj)
	var parts: Dictionary = st._unit_proxies[tank.get_instance_id()].ordinary.parts
	var hull: MeshInstance3D = parts.body
	var turret: MeshInstance3D = parts.turret
	var passive := hull.material_override as ShaderMaterial
	var texture_before = passive.get_shader_parameter("armor_tex")
	var lift = preload("res://scripts/units/yuriko.gd")
	lift.apply_lift_material(tank)
	st._sync_entities(0.0)
	var model: Dictionary = st._unit_proxies[unit.get_instance_id()]
	var peer: Dictionary = st._unit_proxies[other.get_instance_id()]
	var sprite: Dictionary = st._unit_proxies[tank.get_instance_id()]
	var red: Dictionary = st._building_proxies[lab.get_instance_id()]
	var c4: Dictionary = st._building_proxies[charge.get_instance_id()]
	_check(model.has("native") and model.has("status_value") and is_equal_approx(model.status_value.x, 1.35), "frozen model")
	_check(not peer.has("status_value"), "peer isolated")
	_check(model.get("status_ghosts", []).size() >= 2, "split pair")
	var active := hull.material_override as ShaderMaterial
	_check(active != passive and active.shader != passive.shader, "lift isolates visible vehicle material")
	_check(texture_before != null and active.get_shader_parameter("armor_tex") == texture_before, "active texture retained")
	_check(active.get_shader_parameter("stage_status") == Vector4(0,0,0,2), "lift hull")
	_check(turret.material_override.get_shader_parameter("stage_status") == Vector4(0,0,0,2), "lift turret")
	_check(red.quad.material_override.get_shader_parameter("stage_status") == Vector4(0,0,0,1), "HighRed")
	_check(c4.quad.material_override.get_shader_parameter("stage_status") == Vector4(0,0,1,0), "charge")
	if model.get("status_ghosts", []).size() >= 2:
		var left: ShaderMaterial = model.status_ghosts[0].material_override
		var right: ShaderMaterial = model.status_ghosts[1].material_override
		_check(left.get_shader_parameter("fracture_side") == -1.0 and right.get_shader_parameter("fracture_side") == 1.0, "independent fracture sides")
		_check(left.get_shader_parameter("stage_status") == model.status_value and right.get_shader_parameter("stage_status") == model.status_value, "fracture progress")
	var before: Vector4 = model.status_value
	st._sync_entities(0.0)
	_check(model.status_value == before, "paused")
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("IRON_OUT") + "/status.png")
	other.special.erase("temporal_target")
	other.special.erase("temporal_work")
	other.special.erase("temporal_skin")
	unit.special.erase("temporal_by")
	lab.special.erase("airstrike_mark")
	charge.special.c4_left = 0.875
	lift.clear_lift_material(tank)
	for obj in [unit, lab, charge]:
		temporal.sync(obj)
	st._sync_entities(0.0)
	_check(hull.material_override == passive and passive.get_shader_parameter("armor_tex") == texture_before, "passive hull restored")
	_check(not model.has("status_ghosts") and not model.has("status_value"), "thawed")
	_check(red.quad.material_override.get_shader_parameter("stage_status") == Vector4.ZERO, "mark cleared")
	_check(is_equal_approx(c4.status_value.z, 0.1), "countdown pulse")
	_check(turret.material_override == passive and not sprite.has("status_value"), "lift cleared")
	var crawler = world._place_building("C4GDI_CRAWLER", "ally", center + Vector2(260, 140), true)
	crawler.special.airstrike_mark = {}
	temporal.sync(crawler)
	st._sync_entities(0.0)
	var base: Dictionary = st._building_proxies[crawler.get_instance_id()]
	_check(base.has("native") and base.get("status_value", Vector4.ZERO).w == 1.0, "3D building HighRed")
	var active_mesh: MeshInstance3D
	for item in base.status_targets:
		var candidate = item[1] if item is Array else item
		if candidate.has_meta(&"stage_base_material"):
			active_mesh=candidate
			break
	_check(is_instance_valid(active_mesh),"detailed mesh enabled its status shader")
	var original: ShaderMaterial
	if is_instance_valid(active_mesh):
		original=active_mesh.get_meta(&"stage_base_material")
		var current:=active_mesh.material_override as ShaderMaterial
		_check(current!=original and current.shader!=original.shader and active_mesh.material_override.get_shader_parameter(&"stage_status")==base.status_value,"status isolated on stage proxy")
		_check(original.get_shader_parameter("diffuse_map")!=null and current.get_shader_parameter("diffuse_map")==original.get_shader_parameter("diffuse_map"),"status preserves diffuse texture")
	crawler.special.erase("airstrike_mark")
	temporal.sync(crawler)
	st._sync_entities(0.0)
	_check(not base.has("status_value"), "3D building restored")
	_check(is_instance_valid(active_mesh) and active_mesh.material_override==original and not active_mesh.has_meta(&"stage_base_material"),"detailed mesh released its status shader")
	unit._die(null, false, true)
	st._sync_entities(0.0)
	_check(model.get("status_value", Vector4.ZERO).w == 4.0, "3D death flash")
	tank._die(null, false, true)
	st._sync_entities(0.0)
	_check(sprite.get("status_value", Vector4.ZERO).w == 4.0, "death flash")
	st._sync_entities(Unit.SAPPER_FLASH_SECONDS + 0.001)
	_check(not st._unit_proxies.has(tank.get_instance_id()), "flash expired")
	print("STATUS_3D checks=", _checks, " failed=", _failed)
	screen.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if _failed > 0 else 0)
