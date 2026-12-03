extends Node

# Keep the real battle camera, lighting, shadows and materials, but exclude terrain and HUD
# from the pixel counts by rendering each actor on a temporary camera layer.
const SAMPLE_LAYER := 1 << 10
const IDS := ["C4GDI_CRAWLER", "C4GDI_BUNKER", "C4GDI_HUNTER", "C4GDI_ORCA", "R3S_YARD", "R3S_HAMMER", "R3S_MIG"]
var failures := 0

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_environment("IRON_OUT")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = OS.get_environment("IRON_LIGHT_MAP")
	if cfg.map_layout.is_empty(): cfg.map_layout = "ra3_grinder_gulch"
	cfg.country = "苏联 (RA3)"
	cfg.enemy_country = "苏俄"
	cfg.opening = "prebuilt"
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 5: await get_tree().physics_frame
	var world = screen.battle
	var stage = world.stage_3d
	var yard = world._buildings_for_side("ally")[0]
	var center: Vector2 = yard.global_position
	var actors := {}
	for id: String in IDS:
		var pos := center + Vector2(300 + 120 * actors.size(), 140)
		# Keep the last two aircraft/vehicle samples near the playable Octopon spawn.
		if cfg.map_layout == "ra3_battlebase_octopon" and id in ["R3S_HAMMER", "R3S_MIG"]:
			pos = center + center.direction_to(Vector2.ONE * world.map_size * 0.5) * (230.0 if id == "R3S_HAMMER" else 410.0)
		if id == "R3S_YARD":
			actors[id] = yard
		elif GameData.is_building(id):
			actors[id] = world._place_building(id, "ally", pos, true)
		else:
			actors[id] = world.spawn_unit(id, "ally", pos)
	for frame in 12: await RenderingServer.frame_post_draw
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	stage._viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var normal_layers: int = stage._camera_3d.cull_mask
	stage._camera_extent += Vector2(180, 180)
	print("MAP ", world.map_layout())
	if world.map_layout() != cfg.map_layout:
		failures += 1
	for id: String in IDS:
		var actor = actors[id]
		if not is_instance_valid(actor):
			failures += 1
			print("MISSING ", id)
			continue
		stage.set_camera_pose(actor.global_position, 45.0, stage.CAM_MIN_HEIGHT * 1.5, 60.0)
		stage._sync_entities(0.0)
		var proxies: Dictionary = stage._building_proxies if actor is Building else stage._unit_proxies
		var rec: Dictionary = proxies.get(actor.get_instance_id(), {})
		if not rec.has("root"):
			failures += 1
			print("NO PROXY ", id)
			continue
		var meshes := []
		var shader = Cnc4BuildingModel.CNC4_SHADER if id.begins_with("C4") else Ra3UnitModel.OBJECT_SHADER
		for mesh in rec.root.find_children("*", "MeshInstance3D", true, false):
			var mat = mesh.material_override
			if mat is ShaderMaterial and mat.shader == shader and mesh.is_visible_in_tree():
				if mat.get_shader_parameter("stage_ambient") != stage._map_ambient or mat.get_shader_parameter("stage_cloud") != stage._terrain_mat.get_shader_parameter("cloud_tex"):
					print("LIGHT BINDING FAILED ", id)
					failures += 1
				mesh.layers |= SAMPLE_LAYER
				meshes.append(mesh)
		var focus: Vector3 = rec.root.global_position
		stage._camera_3d.global_position += focus - stage.world_2d_to_3d(actor.global_position)
		# Read the normal opaque scene, then use the isolated alpha pass only for coverage.
		stage._camera_3d.cull_mask = normal_layers
		stage._viewport.transparent_bg = false
		for frame in 3: await RenderingServer.frame_post_draw
		var scene: Image = stage._viewport.get_texture().get_image()
		stage._camera_3d.cull_mask = SAMPLE_LAYER
		stage._viewport.transparent_bg = true
		for frame in 2: await RenderingServer.frame_post_draw
		var image: Image = stage._viewport.get_texture().get_image()
		var rect := image.get_used_rect()
		if rect.has_area():
			var crop := scene.get_region(rect)
			crop.save_png(out.path_join(id + ".png"))
			var stats := _measure(crop, image.get_region(rect))
			print("MODEL ", id, " meshes=", meshes.size(), " ", rect, " ", stats)
			if stats.pixels < 300 or stats.mean < 0.07 or stats.white > 0.01 or stats.clipped > 0.05:
				failures += 1
		else:
			failures += 1
			print("EMPTY ", id, " meshes=", meshes.size())
		for mesh in meshes: mesh.layers &= ~SAMPLE_LAYER
	print("MAP_LIGHT failures=", failures)
	get_tree().quit(1 if failures else 0)

func _measure(image: Image, mask: Image) -> Dictionary:
	var white := 0
	var clipped := 0
	var total := 0
	var lum := 0.0
	var chroma := 0.0
	var squared := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if mask.get_pixel(x, y).a < 0.95: continue
			if minf(c.r, minf(c.g, c.b)) >= 0.97: white += 1
			if maxf(c.r, maxf(c.g, c.b)) >= 0.995: clipped += 1
			var value := c.get_luminance()
			lum += value
			squared += value * value
			chroma += maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
			total += 1
	var count := float(maxi(1, total))
	return {"pixels":total, "white":white/count, "clipped":clipped/count, "mean":lum/count,
		"chroma":chroma/count, "contrast":sqrt(maxf(0.0, squared/count - pow(lum/count, 2.0)))}
