extends Node
const Native = preload("res://scripts/world/native_maps.gd")
var checks: Array=[]
var failed := 0
var exports: Array=[]

func check(ok: bool, name: String) -> void:
	checks.append({"name":name,"passed":ok})
	if not ok: failed+=1;print("FAIL ",name)

func report_progress(step: String, current: int, total: int, detail: String = "") -> void:
	print("PACKAGE_SMOKE_PROGRESS " + JSON.stringify({
		"step": step,
		"current": current,
		"total": maxi(1, total),
		"detail": detail,
	}))

func _ready() -> void:
	if DisplayServer.get_name()!="headless" or OS.get_environment("IRON_OUT").is_empty() or not OS.get_user_data_dir().contains("profile"):
		get_tree().quit(2);return
	get_tree().current_scene=null
	run.call_deferred()

func verify_export(path: String) -> void:
	var report=JSON.parse_string(FileAccess.get_file_as_string(path))
	check(report is Dictionary and report.get("summary",{}).get("export_complete",false),"packaged battle exports JSON")
	if not report is Dictionary:return
	check(float(report.summary.get("session_sim_s",0.0))>0.0,"packaged battle advances simulation")
	var measured := false
	for row in report.summary.functions:
		if row.name=="fog.expire_held": measured=row.has("iterations") and row.calls>0
	check(measured,"packaged JSON contains fog calls and iteration counters")
	var bridge_recorded := false
	for window in report.get("windows",[]):
		var traffic:Dictionary=window.get("bridge_traffic",{})
		if traffic.has("bridges") and traffic.has("detail_policy") and traffic.get("sample_budget_per_frame")==16:
			bridge_recorded = true
	check(bridge_recorded,"packaged JSON contains bounded bridge diagnostics")
	exports.append(path)

func verify_battle_assets() -> void:
	var documents := ["ra2_allied.json"]
	for name in ["warheads", "general", "economy", "units", "buildings", "factions", "weapons", "projectiles", "animations", "sound_specs", "sfx_index", "eva_specs", "eva_index"]:
		documents.append("ra2/%s.json" % name)
	for document in documents:
		check(not GameData.raw_docs.get(document, {}).is_empty(), "rules loaded from package: " + document)
	check(not GameData.get_unit("E1").is_empty(), "GI definition available")
	for id in ["GACNST", "GAPILE", "GAPILL", "GAPOWR", "GAREFN", "GAWEAP"]:
		check(not GameData.get_building(id).is_empty(), "building definition available: " + id)
	var images := ["cursors/mouse", "ui/top-0", "ui/soviet/top-0"]
	for kind in ["ore", "gems"]:
		for variant in range(1, 4):
			images.append("resources/%s-%d" % [kind, variant])
	for image in images:
		var path := "res://assets/ra2/%s.png" % image
		check(ResourceLoader.exists(path) and load(path) is Texture2D, "battle texture available: " + path)
	for vxl_id: String in ["FV", "HTK", "HTNK", "MGTK", "MTNK", "PDPLANE", "SREF", "TTNK"]:
		var vpath := "res://assets/ra2/vxl_3d/%s.v3d" % vxl_id
		var vbytes := FileAccess.get_file_as_bytes(vpath)
		check(FileAccess.file_exists(vpath) and vbytes.size() >= 12 and vbytes.slice(0, 4).get_string_from_ascii() == "V3D1", "fps 3d vehicle v3d packaged: " + vxl_id)
	var hero_bins: Array[String] = [
		"fv/cruise.bin", "fv/gun.bin", "fv/open.bin", "fv/rack.bin", "fv/repair.bin",
		"harv/empty.bin", "harv/gun.bin", "harv/laden.bin", "harv/press.bin",
		"htnk/hull.bin", "htnk/turret.bin",
		"mtnk/hull.bin", "mtnk/turret.bin",
		"orca/body.bin",
		"tnkd/braced.bin", "tnkd/mobile.bin",
		"ttnk/body.bin",
	]
	for bin_rel: String in hero_bins:
		var bpath := "res://assets/ra3/hero_vehicles/" + bin_rel
		check(FileAccess.file_exists(bpath) and FileAccess.get_file_as_bytes(bpath).size() > 1024, "hero 3d vehicle bin packaged: " + bin_rel)
	for hero_key: String in ["fv", "harv", "htnk", "mtnk", "orca", "tnkd", "ttnk"]:
		var vjson := "res://assets/ra3/hero_vehicles/%s/vehicle.json" % hero_key
		check(FileAccess.file_exists(vjson), "hero 3d vehicle manifest packaged: " + hero_key)
	for tex_path: String in [
		"res://assets/ra3/hero_vehicles/tex/heavy_industrial_armor_tex.png",
		"res://assets/ra3/hero_vehicles/tex/tactical_composite_armor_tex.png",
		"res://assets/ra3/EVDefault.dds",
		"res://assets/ra3/FXLenzflareHDR01.dds",
		"res://assets/cnc4/gdi/GDI_ENV_cube.dds",
		"res://assets/ra3/yuriko/JapanYurikoTech1.glb",
		"res://assets/ra2/allied_first/A01_F00E.ogv",
	]:
		check(ResourceLoader.exists(tex_path) and load(tex_path) != null, "packaged 3d/cg asset available: " + tex_path)
	# Verify RA3 3D skirmish backdrop + map structure + uprising texture loaders preserve mipmaps from PCK
	var BackdropScript = load("res://scripts/world/ra3_skirmish_backdrop_3d.gd")
	var MapStructScript = load("res://scripts/buildings/ra3_map_structure_3d.gd")
	var UprisingMapScript = load("res://scripts/chronicles_tps/uprising_map_loader.gd")
	const MAP_ID := "ra3_infinity_isle"
	const MAP_DIR := "res://assets/ra3/skirmish_3d/" + MAP_ID + "/"
	var meta = null
	if BackdropScript != null and BackdropScript.has_3d_map(MAP_ID):
		meta = JSON.parse_string(FileAccess.get_file_as_string(MAP_DIR + "map_meta.json"))
	check(meta is Dictionary and meta.get("map_id") == MAP_ID, "ra3_infinity_isle 3d backdrop metadata packaged")
	var ore_dir: String = MapStructScript._resolve_struct_folder(MAP_ID, "nb_orenode") if MapStructScript != null else ""
	check(not ore_dir.is_empty(), "ra3_infinity_isle 3d structures packaged")
	if BackdropScript != null:
		var bd = BackdropScript.new()
		var normal_path: String = BackdropScript._resolve_asset(MAP_DIR, "ea_fx/octave3_nrm.png")
		var mip_t: Texture2D = bd._load_tex(normal_path, true)
		var splat_t: Texture2D = bd._load_lossless_tex(MAP_DIR + "terrain_splat.png")
		var extra_splat_path := MAP_DIR + "terrain_splat_extra.png"
		var extra_splat_t: Texture2D = bd._load_lossless_tex(extra_splat_path) if ResourceLoader.exists(extra_splat_path) else null
		var cols := int(meta.get("atlas_cols", meta.get("atlas_grid", 0))) if meta is Dictionary else 0
		var rows := int(meta.get("atlas_rows", meta.get("atlas_grid", 0))) if meta is Dictionary else 0
		var arr_t: Texture2DArray = null
		if cols > 0 and rows > 0:
			arr_t = bd._load_atlas_as_array(MAP_DIR + "terrain_albedo_atlas.png", cols, rows)
		check(_tex_has_mipmaps(mip_t), "packaged ra3_infinity_isle forced mipmap texture retains mipmaps")
		check(splat_t != null, "packaged ra3_infinity_isle splat texture loads via ResourceLoader")
		check(extra_splat_t != null, "packaged ra3_infinity_isle extra splat texture loads via ResourceLoader")
		check(arr_t != null and arr_t.get_layers() == cols * rows, "packaged ra3_infinity_isle terrain albedo array builds cleanly")
		bd.free()
	var Stage3DScript = load("res://scripts/world/ra3_world_3d_stage.gd")
	if Stage3DScript != null:
		var stage_normal_path: String = Stage3DScript._resolve_asset(MAP_DIR, "ea_fx/octave3_nrm.png")
		var stage_mip_t: Texture2D = Stage3DScript._load_tex(stage_normal_path, true)
		check(_tex_has_mipmaps(stage_mip_t), "packaged ra3_world_3d_stage forced mipmap texture retains mipmaps")
	if MapStructScript != null:
		var ore_t: Texture2D = MapStructScript._load_mip_tex(ore_dir + "NBOreNode.png") if not ore_dir.is_empty() else null
		check(_tex_has_mipmaps(ore_t), "packaged ra3_infinity_isle 3d structure texture retains mipmaps")
	if UprisingMapScript != null:
		var up_t: Texture2D = UprisingMapScript._load_tex("res://assets/ra3/uprising_maps/blacksite_base/terrain_albedo_atlas.png", true)
		check(_tex_has_mipmaps(up_t), "packaged uprising map texture retains mipmaps")

func _tex_has_mipmaps(tex: Texture2D) -> bool:
	if tex == null:
		return false
	if tex.has_mipmaps():
		return true
	var img := tex.get_image()
	return img != null and not img.is_empty() and img.has_mipmaps()

func disable_autosave(screen: Node) -> void:
	var autosave := screen.get_node_or_null("BattleAutosave")
	if autosave != null: autosave.set_process(false)
	check(autosave != null and not autosave.is_processing(), "isolated smoke autosave disabled")

func create_fixture(path: String) -> void:
	report_progress("load_map", 0, 1, "加载测试地图 yr_blood_feud")
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_layout":"yr_blood_feud", "country":"美国", "enemy_country":"苏俄", "fog_of_war":true, "difficulty":5})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	disable_autosave(screen)
	await get_tree().physics_frame
	report_progress("load_map", 1, 1, "测试地图已就绪")
	var world = screen.battle
	report_progress("spawn_units", 0, 310, "批量生成单位")
	for i in 310:
		world.spawn_unit("E1", "ally", world.player_start() + Vector2((i % 20) * 24, (i / 20.0) * 24))
		if (i + 1) % 50 == 0 or i + 1 == 310:
			report_progress("spawn_units", i + 1, 310, "已生成 %d/310 个测试单位" % (i + 1))
	report_progress("place_buildings", 0, 215, "批量放置建筑")
	for i in 215:
		world._place_building("GAPOWR", "ally", Vector2(200 + (i % 20) * 100, 300 + (i / 20.0) * 100), true)
		if (i + 1) % 50 == 0 or i + 1 == 215:
			report_progress("place_buildings", i + 1, 215, "已放置 %d/215 座测试建筑" % (i + 1))
	check(world.units.size() >= 300 and world.buildings.size() >= 190, "large fixture population")
	report_progress("save_fixture", 0, 2, "写入隔离存档槽 slot2")
	var saved := BattleSaves.save_slot(world, "slot2")
	check(saved.ok, "create fixture with current release: " + saved.message)
	if saved.ok:
		report_progress("save_fixture", 1, 2, "导出测试存档夹具")
		check(DirAccess.copy_absolute(ProjectSettings.globalize_path(BattleSaves.slot_path("slot2")), path) == OK, "copy fixture out of isolated profile")
	report_progress("save_fixture", 2, 2, "测试存档夹具就绪")
	get_tree().quit(int(failed != 0))

func run() -> void:
	var fixture := OS.get_environment("IRON_PACKAGE_CREATE_FIXTURE")
	if not fixture.is_empty():
		await create_fixture(fixture)
		return
	report_progress("verify_assets", 0, 3, "校验规则文档与贴图")
	verify_battle_assets()
	report_progress("verify_assets", 1, 3, "校验发布版特征与版本号")
	check(not OS.has_feature("editor"),"running actual exported release executable")
	check(ProjectSettings.get_setting("application/config/version")==OS.get_environment("IRON_PACKAGE_VERSION"),"package version")
	report_progress("verify_assets", 2, 3, "校验音乐与特效媒体")
	for path in ["res://assets/music/rock-and-awe.mp3","res://assets/ra2/fx/CRIVEXP.png"]:
		check(ResourceLoader.exists(path) and load(path)!=null,"packaged media "+path)
	report_progress("verify_assets", 3, 3, "基础资源校验完成 (%d 项)" % checks.size())
	var index := 0
	var map_total := Native.IDS.size()
	report_progress("native_maps", 0, map_total, "开始遍历 %d 张原生地图" % map_total)
	for id: String in Native.IDS:
		report_progress("native_maps", index, map_total, "加载地图 %s" % id)
		var country := "美国" if index%2==0 else "苏俄"
		BattleRequest.configure_skirmish(MatchRules.EXTENDED,{"map_layout":id,"country":country,"enemy_country":"苏俄" if country=="美国" else "美国","fog_of_war":true,"difficulty":5})
		var screen=load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		disable_autosave(screen)
		for i in 30:await get_tree().physics_frame
		var world=screen.battle
		check(world!=null and world.fog!=null and world.skirmish_ai!=null,"native map opens "+id)
		check(world.map_layout()==id and world.map_size==Native.size_for(id),"native map data "+id)
		# Logic cadence is 15 Hz with a 1-step-per-frame cap (battle_frame_pacing.gd)
		# so overload slows simulation rather than batching catch-up steps and stalling FPS.
		check(Engine.physics_ticks_per_second==15 and Engine.max_physics_steps_per_frame==1,"packaged fixed logic cadence")
		var path: String=screen.call_log.base_path+".json"
		screen.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		verify_export(path)
		index+=1
		report_progress("native_maps", index, map_total, "已通过地图 %s" % id)
	# Load only a copied fixture into this isolated profile, never a player slot.
	report_progress("load_checkpoint", 0, 3, "导入测试存档到隔离槽位")
	DirAccess.make_dir_recursive_absolute(BattleSaves.DIRECTORY)
	check(DirAccess.copy_absolute(OS.get_environment("IRON_SAVE"),ProjectSettings.globalize_path(BattleSaves.slot_path("slot1")))==OK,"copy checkpoint into isolated profile")
	report_progress("load_checkpoint", 1, 3, "回读大人口测试存档")
	var loaded: Dictionary=BattleSaves.load_into_scene("slot1")
	check(loaded.ok,"packaged build accepts the test checkpoint: " + loaded.message)
	if loaded.ok:
		while get_tree().current_scene==null:await get_tree().process_frame
		var screen=get_tree().current_scene
		disable_autosave(screen)
		check(screen.battle.units.size()>=300 and screen.battle.buildings.size()>=190,"large checkpoint population restored")
		report_progress("load_checkpoint", 2, 3, "大人口战场推进 30 物理帧")
		BattleClock.set_speed(1.0)
		get_tree().paused=false
		screen.battle.paused=false
		for i in 30:await get_tree().physics_frame
		var path: String=screen.call_log.base_path+".json"
		screen.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		verify_export(path)
	report_progress("load_checkpoint", 3, 3, "存档回读与模拟校验完成")
	report_progress("write_report", 0, 1, "写入 smoke.json")
	FileAccess.open(OS.get_environment("IRON_OUT").path_join("smoke.json"),FileAccess.WRITE).store_string(JSON.stringify({"failed":failed,"checks":checks,"exports":exports,"visual_acceptance":"not measured headless"},"  "))
	report_progress("write_report", 1, 1, "全部冒烟检查完成 (%d 项, 失败 %d)" % [checks.size(), failed])
	print("PACKAGE_SMOKE_DONE ",failed)
	get_tree().quit(0 if failed==0 else 1)
