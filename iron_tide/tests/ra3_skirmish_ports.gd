extends Node

const Native := preload("res://scripts/world/native_maps.gd")
const Skirmish := preload("res://scripts/world/skirmish_maps.gd")
const MapPreview := preload("res://scripts/ui/map_preview.gd")
const MAPS := {
	"ra3_infinity_isle": ["map_mp_2_rao1", 6, 7, 2, true],
	"ra3_fire_island": ["map_mp_2_feasel8", 8, 4, 2, true],
	"ra3_industrial_strength": ["map_mp_2_feasel6", 6, 19, 2, true],
	"ra3_au_revoir_reservoir": ["map_mp_2_feasel1_ep1", 8, 34, 2, true],
	"ra3_grinder_gulch": ["map_mp_2_feasel6_ep1", 10, 50, 2, true],
	"ra3_canals_of_carnage": ["map_mp_2_feasel2", 8, 30, 2, true],
	"ra3_snow_plow": ["map_mp_2_feasel5", 2, 44, 2, true],
	"ra3_island_arena": ["map_mp_2_feasel2_ep1", 18, 12, 2, true],
	"ra3_hard_lesson": ["map_mp_2_feasel3_ep1", 6, 50, 2, true],
	"ra3_soundless_hill": ["map_mp_2_feasel4_ep1_sk", 8, 14, 2, true],
	"ra3_pure_oniage": ["map_mp_2_feasel5_ep1", 8, 34, 2, true],
	"ra3_kodiak_lake": ["map_mp_2_feasel7_ep1", 6, 36, 2, true],
	"ra3_twisted_terrace": ["map_mp_2_feasel8_ep1", 6, 30, 2, true],
	"ra3_killington_cove": ["map_mp_2_feasel9_ep1", 6, 75, 2, true],
	"ra3_rival_schools": ["map_mp_2_feasel10_ep1", 6, 42, 2, false],
	"ra3_spring_fever": ["map_mp_2_feasel11_ep1", 6, 34, 2, true],
	"ra3_mirs_landing": ["map_mp_2_feasel12_ep1", 6, 6, 2, true],
	"ra3_wrong_steppe": ["map_mp_promo_feasel1", 6, 93, 2, true],
	"ra3_repair_bay": ["map_mp_3_feasel1", 14, 27, 3, true],
	"ra3_caldera_of_chaos": ["map_mp_3_feasel2", 15, 15, 3, true],
	"ra3_pyroclasm": ["map_mp_3_feasel4", 12, 3, 3, true],
	"ra3_islandgrad": ["map_mp_3_feasel1_ep1", 10, 40, 3, true],
	"ra3_fried_river": ["map_mp_3_feasel2_ep1", 11, 47, 3, false],
	"ra3_hostile_hostel": ["map_mp_4_black_xslice", 16, 18, 4, true],
	"ra3_reef_madness": ["map_mp_4_feasel3", 10, 36, 4, false],
	"ra3_last_resort": ["map_mp_4_feasel4", 12, 85, 4, false],
	"ra3_battlebase_octopon": ["map_mp_4_feasel5", 20, 44, 4, true],
	"ra3_pool_party": ["map_mp_4_feasel6", 12, 32, 4, true],
	"ra3_ring_of_fire": ["map_mp_4_feasel7_sk", 12, 36, 4, false],
	"ra3_death_aquatic": ["map_mp_4_ssmith2-remix", 20, 26, 4, true],
	"ra3_cold_showdown": ["map_mp_4_stewart_1", 20, 31, 4, true],
	"ra3_blitzens_back": ["map_mp_4_feasel1_ep1", 14, 49, 4, true],
	"ra3_oil_slick": ["map_mp_4_feasel2_ep1", 4, 4, 4, false],
	"ra3_florazon_basin": ["map_mp_4_feasel3_ep1", 12, 35, 4, true],
	"ra3_battlebase_quartus": ["map_mp_4_feasel4_ep1", 12, 36, 4, true],
	"ra3_honor_bound": ["map_mp_4_feasel5_ep1_sk", 14, 18, 4, true],
	"ra3_trench_warfare": ["map_mp_4_feasel6_ep1", 8, 0, 4, false],
	"ra3_jungle_stalkers": ["map_mp_4_feasel7_ep1", 12, 36, 4, true],
	"ra3_isla_nooblar": ["map_mp_4_feasel8_ep1", 14, 46, 4, true],
	"ra3_corporate_warfare": ["map_mp_4_feasel9_ep1", 16, 37, 4, true],
	"ra3_shoguns_alley": ["map_mp_4_feasel10_ep1", 19, 71, 4, false],
	"ra3_bear_zamok": ["map_mp_4_feasel11_ep1", 16, 8, 4, true],
	"ra3_assassins_road": ["map_mp_4_feasel12_ep1", 16, 8, 4, false],
	"ra3_desolation": ["map_mp_4_feasel13_ep1", 16, 71, 4, true],
	"ra3_loch_mess": ["map_mp_5_feasel1", 22, 57, 5, true],
	"ra3_swimming_hazard": ["map_mp_6_feasel2", 29, 57, 6, true],
	"ra3_sub_zero_hour": ["map_mp_6_feasel3", 22, 63, 6, true],
	"ra3_apocalypse_mountain": ["map_mp_6_feasel1_ep1", 23, 5, 6, true],
	"ra3_battlebase_hexis": ["map_mp_6_feasel2_ep1", 16, 10, 6, true],
	"ra3_holdout_keep": ["map_mp_6_feasel3_ep1", 22, 54, 6, false],
}
var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", label)

func _ready() -> void:
	call_deferred("run")


func sample_light(st, point: Vector2) -> float:
	for frame in 2: await RenderingServer.frame_post_draw
	var image: Image = st._viewport.get_texture().get_image()
	var center := Vector2i(st._camera_3d.unproject_position(st.world_2d_to_3d(point, true)))
	check(Rect2i(Vector2i.ZERO, image.get_size()).grow(-64).has_point(center), "sample in view " + str(center))
	center = center.clamp(Vector2i(64,64), image.get_size() - Vector2i(65,65))
	var sum := 0.0
	for x in range(-64, 64, 4):
		for y in range(-64, 64, 4):
			sum += image.get_pixelv(center + Vector2i(x,y)).get_luminance()
	return sum / 1024.0

func verify_fog(id: String, world, st, home: Vector2) -> void:
	var fog = world.fog
	check(fog != null and fog.texture != null, id + " fog initialized")
	if fog == null: return
	var base = world.buildings.filter(func(site): return site.side == "enemy")[0]
	var point: Vector2 = base.global_position
	var key: int = base.get_instance_id()
	var enemy = world.spawn_unit("E1", "enemy", point + Vector2(60,0))
	var scout = world.spawn_unit("E1", "ally", home)
	st.set_camera_pose(point, 45.0, st.CAM_MIN_HEIGHT, 65.0)
	for frame in 4: await RenderingServer.frame_post_draw
	var levels := []
	for phase in 4:
		scout.global_position = point + Vector2(80,40) if phase % 2 else home
		if phase == 2: fog._process(fog.SCOUT_SIGHT_SECONDS + 0.1)
		fog.rebuild()
		if phase == 2:
			fog._advance_visual(fog.FOG_RETURN_FADE * 0.5)
			var cell := Vector2i(point / fog.CELL)
			var opacity: float = fog.mask_image.get_pixelv(cell).a
			check(opacity > 0.1 and opacity < 0.35, id + " partial fog return")
		fog._advance_visual(2.0)
		st._sync_entities(0.0)
		st._sync_shroud(0.0)
		var visible := phase % 2 == 1
		check(fog.is_visible_at("ally", point) == visible and fog.is_explored_at("ally", point) == (phase > 0), id + " sight " + str(phase))
		check(st._unit_proxies[enemy.get_instance_id()].root.visible == visible, id + " enemy " + str(phase))
		check(fog.building_memory.shown.has(point) == (phase == 2), id + " memory " + str(phase))
		check(st._building_proxies.has(key) and st._building_proxies[key].root.visible == (phase > 0), id + " building " + str(phase))
		var probe := Control.new()
		add_child(probe)
		var fx = preload("res://scripts/world/ra3_stage_feedback.gd").new()
		probe.draw.connect(func(): fx.beam(st, probe, point, point + Vector2(30,0), Color.WHITE, 2.0), CONNECT_ONE_SHOT)
		probe.queue_redraw()
		levels.append(await sample_light(st, point))
		check((fx.visuals > 0) == visible, id + " beam " + str(phase))
		probe.queue_free()
		if phase == 2:
			base._dead = true
			st._sync_entities(0.0)
			check(st._building_proxies.has(key) and st._building_proxies[key].root.visible, id + " unseen removal")
			base._dead = false
	print("RA3_FOG ", id, " light=", levels)
	check(levels[0] < levels[2] and levels[2] < levels[1] * 0.92 and levels[3] > levels[2], id + " rendered fog")

	await verify_water(id, st, fog)

func verify_water(id: String, st, fog) -> void:
	for rect: Rect2 in Native.water(id):
		var p := rect.get_center()
		var xz: Vector2 = st.world_2d_to_3d_xz(p)
		if fog.is_explored_at("ally", p) or st.get_height_at(xz.x, xz.y) >= st.water_y_3d - 0.1: continue
		if absf(xz.x) > st.span_x_3d * 0.36 or absf(xz.y) > st.span_z_3d * 0.36: continue
		st.set_camera_pose(p, 135.0, st.CAM_MIN_HEIGHT, 65.0)
		var dark := await sample_light(st, p)
		st._fog_quad.hide()
		var clear := await sample_light(st, p)
		st._fog_quad.show()
		print("RA3_WATER ", id, " light=", [dark, clear])
		check(clear > dark + 0.03, id + " fog over water")
		return
	print("RA3_WATER ", id, " no interior unexplored water")
	check(id == "ra3_grinder_gulch" and Native.water(id).is_empty(), id + " dry map")

func _selected_ids() -> Array:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--only="):
			var ids: Array = []
			for part in arg.substr(7).split(","):
				var cleaned := part.strip_edges()
				if not cleaned.is_empty() and MAPS.has(cleaned):
					ids.append(cleaned)
			return ids
	return MAPS.keys()

func verify_sea_ore() -> void:
	var total := 0
	var shown := 0
	for id: String in MAPS:
		var base := Ra3World3DStage.MAPS_3D_ROOT + id + "/"
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "map_meta.json"))
		var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(base + "placements.json"))
		var sea := entries.filter(func(e): return e.prop_id == "orenode")
		total += sea.size()
		var st := Ra3World3DStage.new()
		st.map_id = id
		st.water_y_3d = data.water_y_3d
		st.world_px_per_3d = data.world_px_per_3d_unit
		st.map_center_2d = Vector2.ONE * float(data.side) * float(data.cell_px) * 0.5
		st._root_3d = Node3D.new()
		st.add_child(st._root_3d)
		st._build_prop_instances(base, sea)
		var expected := sea.size() - (8 if id == "ra3_trench_warfare" else 0)
		check(st.prop_instance_count == expected, id + " unique sea sites")
		check(st.prop_mesh_groups == (5 if expected else 0), id + " water model parts")
		if id == "ra3_blitzens_back": check(expected == 4, "Blitzen sea sites")
		shown += st.prop_instance_count
		for child in st._root_3d.get_children():
			check(child.layers == 1 and child.multimesh.instance_count == expected, id + " surface layer")
			check(child.material_override.albedo_texture != null, id + " texture")
			for i in child.multimesh.instance_count:
				var pose: Transform3D = child.multimesh.get_instance_transform(i)
				check(is_equal_approx(pose.origin.y, st.water_y_3d), id + " waterline")
				var match_source := false
				for e in sea:
					if Vector2(pose.origin.x, pose.origin.z).distance_to(Vector2(e.pos[0], e.pos[2])) < 0.001 and pose.basis.is_equal_approx(Basis(Vector3.UP, e.yaw)):
						match_source = true
						break
				check(match_source, id + " XZ and yaw")
		st.free()
	check(total == 213 and shown == 205, "sea totals")
	print("SEA_ORE maps=", MAPS.size(), " sites=", total, " props=", shown, " checks=", checks, " failed=", failed)
	get_tree().quit(1 if failed else 0)

func verify_tree_sway(st, id: String) -> void:
	const Trees := preload("res://scripts/world/ra3_tree_sway.gd")
	var counts := {}
	for node in st._root_3d.get_children():
		if not node is MultiMeshInstance3D or not str(node.name).begins_with("Prop_"): continue
		var pid := str(node.name).trim_prefix("Prop_").rsplit("_", true, 1)[0].trim_suffix("_UW")
		var binding := Trees.binding(pid, int(node.get_meta("source_part", 0)))
		if not node.has_meta("source_part") and not binding.is_empty():
			check(false, id+" unbound plant "+pid)
			continue
		if binding.is_empty(): continue
		var mat := node.material_override as ShaderMaterial
		check(mat != null and mat.shader == Trees.shader_for(binding), id+" TreeSway "+pid)
		if mat == null: continue
		var cliff: bool = binding.shader == "objectsterrain.fx"
		var tex := mat.get_shader_parameter("cliff_color" if cliff else "albedo_tex") as Texture2D
		check(tex == Trees.texture(binding.texture), id+" DDS resource "+pid)
		var img := tex.get_image()
		var entry: Array = Trees.catalog.textures[binding.texture]
		var stream := FileAccess.open(Trees.ROOT + ".bin", FileAccess.READ)
		stream.seek(int(entry[2]))
		var expected := stream.get_buffer(int(entry[3]))
		var levels := 0
		var size := maxi(img.get_width(), img.get_height())
		while size > 1:
			size >>= 1
			levels += 1
		check(img.has_mipmaps() and img.get_mipmap_count() == levels and img.get_data() == expected, id+" DDS chain "+pid+" "+str(img.get_format())+" levels="+str(img.get_mipmap_count()))
		if cliff:
			check(mat.get_shader_parameter("normal_strength") == 0.75, id+" ObjectsTerrain bump "+pid)
		else:
			check(mat.get_shader_parameter("sway") == Trees.vector(binding.sway), id+" wind "+pid)
			check(mat.get_shader_parameter("alpha_test") == binding.alpha_test and mat.get_shader_parameter("cut_back_faces") == binding.cull, id+" cutout "+pid)
		if binding.has("normal"):
			check(node.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TANGENT].size() == str(binding.tangents).length() / 8, id+" tangent frame "+pid)
			for slot in ["normal","spec"]:
				var aux: Texture2D = mat.get_shader_parameter("cliff_"+slot if cliff else slot+"_tex")
				var record: Array = Trees.catalog.textures[binding[slot]]
				stream.seek(int(record[2]))
				check(aux.get_image().get_data() == stream.get_buffer(int(record[3])), id+" "+slot+" DDS "+pid)
		var colors: PackedColorArray = node.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var weights := str(binding.weights).hex_decode()
		var matches := weights.size() == colors.size()
		for i in mini(weights.size(), colors.size()):
			if roundi(colors[i].a * 255.0) != weights[i]: matches = false
		check(matches, id+" W3D vertex weight "+pid)
		counts[pid] = counts.get(pid, 0) + node.multimesh.instance_count
		if pid == "cc_grass07":
			check(binding.texture == "cc_grass01" and tex.get_width() == 128 and tex.get_image().get_mipmap_count() == 7, id+" grass07 native mips")
			check(Trees.vector(binding.sway).is_equal_approx(Vector3(0.1,0.1,1.0)), id+" grass07 native wind")
	if id == "ra3_infinity_isle":
		check(counts.get("cc_grass07") == 490 and counts.get("cc_grass06") == 204, id+" native grass batches")
	print("TREE_SWAY ", id, " ", counts)

func verify_retail_scene(st, id: String) -> void:
	verify_tree_sway(st, id)
	var expected_marks := {"ra3_desolation":35,"ra3_mirs_landing":76,"ra3_death_aquatic":21}
	check(st._root_3d.get_meta("map_scorch") == expected_marks.get(id,0),id+" map scorch")
	check(st._root_3d.get_meta("map_springs") == (59 if id=="ra3_spring_fever" else 0),id+" spring effects")
	if id == "ra3_spring_fever": check(st._wakes != null and st._wakes.get_child_count()==59,id+" spring wakes")
	var data: Dictionary = st.retail_scene
	check(not data.is_empty(), id + " retail scene")
	if data.is_empty(): return
	var wet := id != "ra3_grinder_gulch"
	var sage_center := Vector3(st.meta.play_tiles_x * 5.0, st.meta.play_tiles_z * 5.0, 210.0)
	check(is_equal_approx(st._terrain_mat.get_shader_parameter("tile_repeat"), 1.0 / float(st.meta.texture_period_cells)), id+" terrain tile period")
	check(st._terrain_mat.get_shader_parameter("normal_strength") == 0.75, id+" Terrain.fx BumpScale")
	var macro: Vector3 = st._terrain_mat.get_shader_parameter("macro_basis")
	check(macro.is_equal_approx(Vector3(sage_center.x, -sage_center.y, 10.0) / 660.0), id+" macro projection")
	if wet and st._underwater_mat != null:
		check(st._underwater_mat.get_shader_parameter("sage_origin") == sage_center, id+" absolute caustic origin")
	check(data.global_water.enabled == wet, id+" retail global water flag")
	check((st._ocean_mesh != null) == wet and st._water_cameras.size() == (2 if wet else 0),id+" water passes")
	check((st._underwater_mat != null) == wet and (st._ocean_disp_static_mat != null) == wet,id+" underwater and displacement")
	if wet:
		var water: Array = data.environment_values
		var depth: float = st._ocean_mat.get_shader_parameter("transparent_water_depth")
		var opacity: float = st._ocean_mat.get_shader_parameter("min_water_opacity")
		check(is_equal_approx(depth,water[0]) and is_equal_approx(opacity,water[1]),id+" water parameters")
		if id == "ra3_cold_showdown":
			check(depth == 100.0 and is_equal_approx(opacity,8.0/255.0),id+" marsh transparency")
		if id in ["ra3_sub_zero_hour","ra3_swimming_hazard"]:
			check(depth == 0.0,id+" zero water range")
	var start := (int(data.light_index)-1)*3
	var sun: Array = data.lights[start]
	var basis: Vector4 = st._terrain_mat.get_shader_parameter("retail_cloud_basis")
	var expected_basis := Vector4(1.0,-1.0,float(sun[6])/sun[8],float(sun[7])/sun[8]) / 132.0
	check(basis.is_equal_approx(expected_basis),id+" projected clouds")
	if wet:
		check(st._ocean_mat.get_shader_parameter("retail_cloud_basis") == basis,id+" continuous cloud projection")
	var rain_maps := ["ra3_blitzens_back","ra3_caldera_of_chaos","ra3_fire_island","ra3_hard_lesson","ra3_oil_slick","ra3_sub_zero_hour","ra3_trench_warfare"]
	var weather := 2 if id in rain_maps else (3 if id=="ra3_bear_zamok" else (1 if id=="ra3_desolation" else 0))
	check(data.weather == weather,id+" WorldInfo weather")
	check(st._sun_rgb.is_equal_approx(Vector3(sun[3],sun[4],sun[5])), id + " time group")
	check(bool(data.fog[0]) == (id in ["ra3_desolation","ra3_bear_zamok"]), id + " stored fog flag")
	check(not st._main_env.fog_enabled, id + " Common.fxh disables distance fog")
	var count := 0
	for wave in data.waves:
		if wave.points.size() >= 2 and wave.effect == "FXShorelineDense01": count += 1
	check((st._shoreline != null) == (count > 0), id + " shoreline switch")
	var grade: ShaderMaterial = st.map_color_grade()
	var bloom := 0.0
	for effect in st.meta.post_effects:
		if effect.name == "Bloom": bloom = effect.parameters.Intensity
	if bloom > 0.0:
		check(is_equal_approx(grade.get_shader_parameter("bloom_intensity"),bloom), id + " bloom")
		var tex: Texture2D = grade.get_shader_parameter("bloom_tex")
		check(tex != null and tex.get_width() == 256 and tex.get_height() == int(256.0*st._viewport.size.y/st._viewport.size.x), id + " bloom target")
	if st._shoreline != null:
		check(st._shoreline.get_meta("paths") == count, id + " shoreline count")
		if id == "ra3_apocalypse_mountain":
			var mesh: MeshInstance2D = st._shoreline
			var vp := mesh.get_parent() as SubViewport
			var background := vp.get_child(0) as ColorRect
			var previous := mesh.position
			# Include every path and the full outward travel over 150 frames.
			var bounds := mesh.mesh.get_aabb()
			var center := Vector2(bounds.get_center().x,bounds.get_center().y)
			var travel: float = 225.0 * float(st.meta.scale_3d_per_sage) * st.OCEAN_DISP_SIZE / st.OCEAN_DISP_SPAN
			var extent: float = maxf(bounds.size.x,bounds.size.y) + 2.0*travel
			var original_scale := mesh.scale
			mesh.scale = Vector2.ONE * float(vp.size.x) / extent
			var processing: bool = st.is_processing()
			st.set_process(false)
			var saved_mat := background.material
			background.material = null
			background.color = Color.BLACK
			mesh.position = Vector2(vp.size)*0.5 - center * mesh.scale
			var consecutive := 0
			var samples := PackedFloat32Array()
			# On GL the first frame after a level change can precede the mesh upload.
			for frame in 30:
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var image := vp.get_texture().get_image()
				var value := 0.0
				for y in range(0,image.get_height(),2):
					for x in range(0,image.get_width(),2):
						value = maxf(value,image.get_pixel(x,y).b)
				samples.append(value)
				consecutive = consecutive + 1 if value > 0.001 else 0
				if consecutive == 4: break
			background.color = Color.WHITE
			background.material = saved_mat
			mesh.position = previous
			mesh.scale = original_scale
			st.set_process(processing)
			print("SHORELINE_GPU samples=", samples)
			check(consecutive == 4, id + " sustained displacement writes")
	print("RETAIL_SCENE ",id," waves=",count," bloom=",bloom," fog=",st._main_env.fog_enabled," time=",data.light_index)

func verify_water_curve() -> void:
	var scene := preload("res://scripts/world/ra3_retail_scene.gd")
	var view := SubViewport.new()
	view.size = Vector2i(96, 16)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var strip := ColorRect.new()
	strip.size = view.size
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/ra3_water_transparency.gdshaderinc"
void fragment() {
	float depth = floor(UV.x * 3.0) * 50.0 / 115.0;
	COLOR = vec4(vec3(map_water_opacity(depth)), 1.0);
}
"""
	strip.material = mat
	view.add_child(strip)
	add_child(view)
	for id in ["ra3_cold_showdown", "ra3_swimming_hazard", "ra3_sub_zero_hour", "default"]:
		scene.bind_water(scene.read(id), mat)
		for frame in 2: await RenderingServer.frame_post_draw
		var pixels := view.get_texture().get_image()
		var samples := [pixels.get_pixel(16,8).r, pixels.get_pixel(48,8).r, pixels.get_pixel(80,8).r]
		var expected := [8.0/255.0, 0.5+4.0/255.0, 1.0] if id == "ra3_cold_showdown" else [1.0,1.0,1.0]
		for i in 3:
			check(absf(samples[i]-expected[i]) < 0.006, id+" water curve "+str(samples))
		print("WATER_CURVE ",id," ",samples)
	view.queue_free()


func run() -> void:
	var bloom := preload("res://scripts/world/ra3_map_bloom.gd")
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		check(bloom.pass_size(size,256)==Vector2i(256,144) and bloom.pass_size(size,64)==Vector2i(64,36) and bloom.pass_size(size,16)==Vector2i(16,9),"fixed bloom sizes "+str(size))
	check(bloom.pass_size(Vector2i(1024,768),256)==Vector2i(256,192),"4:3 bloom aspect")
	if DisplayServer.get_name() != "headless":
		await verify_water_curve()
	if OS.get_cmdline_user_args().has("--sea-ore"):
		verify_sea_ore()
		return
	for id: String in _selected_ids():
		await verify(id, MAPS[id])
	print("RA3_PORTS checks=", checks, " failed=", failed)
	get_tree().quit(1 if failed > 0 else 0)

func _snap_path() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--snap="):
			return arg.substr(7).strip_edges()
	return ""

func verify_ore_and_turntable(id: String, spec: Array, row: Dictionary, world, st) -> void:
	var Isle := preload("res://scripts/world/isle_ore.gd")
	var fields: Array = row.ore_rules.get("rear_fields", [])
	check(fields.size() == spec[1], id + " rear_fields count=" + str(fields.size()) + " exp=" + str(spec[1]))
	var seen := {}
	var total_ore_cells := 0
	for fi in fields.size():
		var field: Array = fields[fi]
		check(field.size() == 9, id + " rear_field[" + str(fi) + "] size=" + str(field.size()))
		for cell: Vector2i in field:
			check(not seen.has(cell), id + " rear_field overlap " + str(cell))
			seen[cell] = true
			check(world.native_movement_ore.has(cell), id + " rear_field spawned " + str(cell))
			total_ore_cells += 1
	var drills_layer = world.get_node_or_null("NativeOreDrills")
	var drills: Array = drills_layer.get_children() if drills_layer != null else []
	check(drills.size() == spec[1], id + " drills spawned=" + str(drills.size()))
	for d in drills:
		check(d.has_meta(&"ore_yaw_deg"), id + " drill yaw meta")
	var taken: Dictionary = Isle.take_at_drill(world, 0, 2)
	check(int(taken.get("ore", 0)) + int(taken.get("gems", 0)) == 2, id + " take_at_drill=" + str(taken))
	if st == null or not st.ready_ok:
		return
	st._sync_ore_piles(1.0)
	check(st._ore_piles.size() == world.native_movement_ore.size() and st._ore_piles.size() >= total_ore_cells, id + " 3d ore_piles=" + str(st._ore_piles.size()) + " expected=" + str(world.native_movement_ore.size()))
	for cell in st._ore_piles:
		var pile: MultiMeshInstance3D = st._ore_piles[cell]
		check(is_instance_valid(pile) and pile.position.y >= st.water_y_3d - 0.1, id + " ore_pile elevation " + str(cell))
	for d in drills:
		var rec: Dictionary = st._struct_nodes.get(d.get_instance_id(), {})
		var dock: Dictionary = rec.get("dock", {})
		check(not rec.is_empty() and dock.has("arm") and dock.has("gold") and int(dock.get("table", -1)) >= 0, id + " ore turntable rig")
		check(rec.has("node") and rec.node.get_node_or_null("OreTurntableAndCrane") != null, id + " OreTurntableAndCrane node")
	if not drills.is_empty():
		var d0 = drills[0]
		var t_idle: Transform3D = st.ore_table_transform(d0)
		check(st.set_ore_docking(d0, &"DOCKING_ACTIVE", 0.5, PI * 0.5), id + " set_ore_docking active")
		var t_turn: Transform3D = st.ore_table_transform(d0)
		check(t_idle.origin.distance_to(t_turn.origin) < 0.01 and t_idle.basis.x.dot(t_turn.basis.x) < 0.2, id + " turntable pivot rotate")
		st.set_ore_docking(d0, &"idle", 0.0, 0.0)
		var snap := _snap_path()
		if not snap.is_empty():
			st.set_camera_pose(d0.global_position, 45.0, st.CAM_MIN_HEIGHT + 10.0, 50.0)
			for frame in 6: await RenderingServer.frame_post_draw
			var img: Image = st._viewport.get_texture().get_image()
			img.save_png(snap)
			print("RA3_ORE_SNAP ", id, " -> ", snap)

func verify(id: String, spec: Array) -> void:
	var before := failed
	var expected_starts: int = int(spec[3]) if spec.size() > 3 else 2
	var expect_land_path: bool = bool(spec[4]) if spec.size() > 4 else true
	var headless := DisplayServer.get_name() == "headless"
	var row := Native.data(id)
	check(Native.has(id) and Skirmish.IDS.count(id) == 1 and Skirmish.NAMES.size() == Skirmish.IDS.size(), id + " catalog")
	check(row.archive == "MapsMultiplayer.big:" + spec[0] + ".map" and row.starts.size() == expected_starts, id + " source")
	check(row.structures.size() == spec[2] and row.ore_rules.drills.size() == spec[1], id + " sites")
	var preview := MapPreview.new()
	preview.size = Vector2(360,200)
	add_child(preview)
	preview.show_map(id, Native.size_for(id))
	check(preview.preview != null and preview.pin_positions.size() == expected_starts, id + " preview")
	preview.queue_free()
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = id
	cfg.fog_of_war = OS.get_cmdline_user_args().has("--fog-only")
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 3: await get_tree().physics_frame
	var world = screen.battle
	var st = world.stage_3d
	var a := Native.start(id, false)
	var b := Native.start(id, true)
	check(world.map_layout() == id and world.ground._surface.texture != null, id + " live battle")
	for side in ["ally", "enemy"]:
		check(world.buildings.any(func(site): return site.side == side and world.actor_alive(site)), id + " base " + side)
	if expect_land_path:
		var path: PackedVector2Array = world.path_service.find_path(a, b, false)
		check(path.size() >= 2, id + " land path")
	if not headless:
		check(st != null and st.ready_ok and st.meta.source_map == spec[0] and int(st.meta.side) == int(row.side), id + " perspective")
	if cfg.fog_of_war and st != null and st.ready_ok:
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		await verify_fog(id, world, st, a)
		screen.queue_free()
		for frame in 3: await get_tree().process_frame
		return
	if headless:
		await verify_ore_and_turntable(id, spec, row, world, null)
		var hunter = world.spawn_unit("C4GDI_HUNTER","ally",a + Vector2(90, 90))
		await verify_tech(world, null, id, hunter)
		check(not preload("res://scripts/save/battle_snapshot.gd").new().capture(world).is_empty(), id + " snapshot")
		print("PORT_HEADLESS ", id, " P=", expected_starts, " drills=", spec[1], " sites=", spec[2], " failures=", failed - before)
	elif st != null and st.ready_ok:
		await verify_retail_scene(st, id)
		check(st.native_3d_struct_count == spec[1] + spec[2], id + " live sites " + str(st.native_3d_struct_count) + " expected=" + str(spec[1] + spec[2]))
		await verify_ore_and_turntable(id, spec, row, world, st)
		var hunter = world.spawn_unit("C4GDI_HUNTER","ally",a + Vector2(90, 90))
		world.select_unit(hunter, false)
		for frame in 4: await RenderingServer.frame_post_draw
		var rec: Dictionary = st._unit_proxies.get(hunter.get_instance_id(), {})
		check(rec.has("native") and not rec.quad.visible, id + " native Hunter")
		if rec.has("native"):
			var lowest := INF
			for pair in rec.parts:
				var mi = pair[1]
				if not mi is MeshInstance3D or mi.skin == null or not mi.visible: continue
				var mesh: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
				for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					var p: Vector3 = mi.global_transform * v
					lowest = minf(lowest, p.y - st.get_height_at(p.x,p.z))
				break
			check(lowest > -0.10 and lowest < 0.25, id + " contact " + str(lowest))
		for yaw in [0.0, 45.0, 135.0, 270.0]:
			st.set_camera_pose(a, yaw)
			var point: Vector2 = st.screen_to_world_2d(st.world_2d_to_screen(a))
			check(point.distance_to(a) < 2.0, id + " rotated pick " + str(yaw))
		world._issue_order(a + Vector2(-120, 100), false, false)
		check(hunter.has_move_order, id + " move")
		await verify_tech(world, st, id, hunter)
		check(not preload("res://scripts/save/battle_snapshot.gd").new().capture(world).is_empty(), id + " snapshot")
		print("PORT ", id, " P=", expected_starts, " native=", st.native_3d_struct_count, " props=", st.meta.prop_instance_count, " failures=", failed - before)
	screen.queue_free()
	for frame in 3: await get_tree().process_frame

func verify_tech(world, st, id: String, hunter) -> void:
	var orders := preload("res://scripts/units/allied_abilities.gd")
	var sites := []
	var civil := []
	for site in world.buildings:
		if site.building_id.begins_with("RA3_CIV_"):
			civil.append(site)
			check(site.data.garrison_slots == int(Native.data(id).site_types[site.building_id].maxnumberoccupants), id + " garrison capacity")
		if not Native.RA3_TECH.has(site.building_id): continue
		sites.append(site)
		if st != null:
			check(st._struct_nodes.has(site.get_instance_id()), id + " tech model " + site.building_id)
		check(orders.building_capturable(site), id + " tech capture " + site.building_id)
		var engineer = world.spawn_unit("ENGINEER", "ally", site.position + Vector2(48,0))
		var order: String = orders.default_order(engineer, site)
		check(order == "allied_engineer" and orders.use(engineer, order, site), id + " engineer order " + site.building_id)
	if not civil.is_empty():
		var house = civil[0]
		var gi = world.spawn_unit("E1", "ally", house.position + Vector2(60,0))
		var orders_civ := preload("res://scripts/units/civilian_orders.gd")
		orders_civ.enter(gi, house)
		check(house.side == "ally" and house.special.occupants.size() == 1, id + " garrison")
	if sites.is_empty(): return
	for tick in 120:
		await get_tree().physics_frame
		if sites.all(func(site): return site.side == "ally"): break
	var infantry = world.spawn_unit("E1", "ally", hunter.position + Vector2(35,0))
	var ship = world.spawn_unit("DEST", "ally", hunter.position + Vector2(60,0))
	var aircraft = world.spawn_unit("BEAG", "ally", hunter.position + Vector2(85,0))
	var checked_vet := false
	for site in sites:
		check(site.side == "ally", id + " engineer arrival " + site.building_id)
		if site.building_id == "RA3_VETERANCY":
			if not checked_vet:
				checked_vet = true
				var ally_base = world.buildings.filter(func(b): return b.side == "ally" and world.actor_alive(b))[0]
				var recruit = world.spawn_unit("MTNK", "ally", ally_base.position + Vector2(80, 80), ally_base)
				check(recruit != null and recruit.veteran_level >= 1, id + " veterancy promotion lvl=" + str(recruit.veteran_level if recruit != null else -1))
			continue
		for actor in [hunter, infantry, ship, aircraft]:
			actor.hp = actor.max_hp * 0.5
		site.special.ra3_restore_elapsed = 0.0
		preload("res://scripts/world/civilian_sites.gd").restore_ra3_units(site, 1.0)
		var recipient = {"RA3_HOSPITAL":infantry, "RA3_GARAGE":hunter, "RA3_SHIPYARD":ship, "RA3_AIRPORT":aircraft}[site.building_id]
		for actor in [hunter, infantry, ship, aircraft]:
			check(is_equal_approx(actor.hp / actor.max_hp, 0.52 if actor == recipient else 0.5), id + " heal " + site.building_id + " " + actor.unit_id)

