extends Node
## Headed visual audit capture (authorized by user):
## Captures all 23 terrain slope/cliff alert clusters across ALL02/ALL07/SOV07
## plus new visual features (POLARB + 2x detail, smudges, ALL07 FreeRadar/subtitles,
## SOV07 4 ORCA, vehicle slope pitch) into .validation/five-mission-visual-20261130/.

const OUT_DIR := "res://../.validation/five-mission-visual-20261130"
const CELL := 55.0

const CLUSTERS := {
	"yr_hollywood": [
		["A02_G01", 47, 85, 47, 86],
		["A02_G02", 48, 108, 48, 109],
		["A02_G03", 59, 108, 61, 110],
		["A02_G04", 60, 85, 62, 90],
		["A02_G05", 60, 117, 61, 117],
		["A02_G06", 80, 25, 81, 26],
		["A02_G07", 108, 28, 108, 29],
		["A02_G08", 142, 123, 142, 124],
		["A02_G09", 152, 135, 153, 141],
		["A02_G10", 153, 123, 155, 125],
		["A02_G11", 154, 132, 155, 132],
	],
	"yr_allied_finale": [
		["A07_G01", 152, 48, 153, 48],
	],
	"yr_head_games": [
		["S07_G01", 103, 45, 104, 45],
		["S07_G02", 105, 47, 107, 47],
		["S07_G03", 114, 23, 119, 23],
		["S07_G04", 116, 25, 121, 25],
		["S07_G05", 130, 83, 130, 83],
		["S07_G06", 137, 75, 138, 77],
		["S07_G07", 151, 68, 152, 70],
		["S07_G08", 154, 63, 155, 67],
		["S07_G09", 157, 114, 158, 116],
		["S07_G10", 164, 108, 165, 109],
		["S07_G11", 171, 99, 172, 101],
	],
}

var out_abs := ""

func _ready() -> void:
	call_deferred("run")

func _reveal_all(w: Battle) -> void:
	if w.fog == null: return
	w.fog.visible_cells["ally"].fill(1)
	w.fog.explored_cells["ally"].fill(1)
	w.fog._publish_combat_sight()

func _shot(w: Battle, world_pos: Vector2, filename: String, zoom_val := 1.0) -> void:
	if w != null and is_instance_valid(w.camera):
		w.camera.zoom = Vector2.ONE * zoom_val
		w.center_on(world_pos)
		w.camera.reset_smoothing()
		if w.fog != null:
			w.fog._reveal("ally", world_pos, 1200.0, 60.0)
			w.fog.rebuild()
		_refresh_visible_actors(w)
	await get_tree().process_frame
	await get_tree().process_frame
	if w != null:
		if w.fog != null:
			w.fog._reveal("ally", world_pos, 1200.0, 60.0)
			w.fog.rebuild()
		_refresh_visible_actors(w)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_abs.path_join(filename)
	img.save_png(path)
	print("SHOT ", filename, " ", img.get_width(), "x", img.get_height())

func _launch(mission_id: String, country: String, keep_film := false) -> Battle:
	BattleRequest.configure_mission(mission_id, {"campaign_growth": false, "country": country, "difficulty": 1})
	get_tree().change_scene_to_file("res://scenes/battle.tscn")
	await get_tree().scene_changed
	await get_tree().process_frame
	var screen = get_tree().current_scene
	var world: Battle = screen.battle
	if not keep_film:
		for _i in 6:
			var film = screen.get_node_or_null("HollywoodFilm")
			if film == null: film = world.get_node_or_null("HollywoodFilm")
			if film == null: break
			film.finish()
			await get_tree().process_frame
	if world.paused and not keep_film:
		screen.hud._toggle_pause()
	return world

func _clear_briefings(w: Battle) -> void:
	var screen = get_tree().current_scene
	for _round in 3:
		if w.allied_state.has("allied_finale"):
			w.allied_state.allied_finale.media_stage = 0
		if w.allied_state.has("hollywood"):
			w.allied_state.hollywood.briefing = false
			w.allied_state.hollywood.erase("resume_briefing_clip")
		if w.allied_state.has("head_brief_stage"):
			w.allied_state.erase("head_brief_stage")
			w.allied_state.erase("head_resume_clip")
			w.allied_state.head_intro_done = true
		for _i in 6:
			var film = screen.get_node_or_null("HollywoodFilm")
			if film == null: film = w.get_node_or_null("HollywoodFilm")
			if film == null: break
			film.finish()
			await get_tree().process_frame
		await get_tree().process_frame
	if w.paused:
		screen.hud._toggle_pause()

func _refresh_visible_actors(w: Battle) -> void:
	w._update_depth_order()
	for u in w.units:
		if w.actor_alive(u):
			u.visible = true
			u.queue_redraw()
	for b in w.buildings:
		if w.actor_alive(b):
			b.visible = true
			b.queue_redraw()

func run() -> void:
	get_tree().current_scene = null
	var out_rel := OUT_DIR
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_rel = arg.substr(6)
	out_abs = ProjectSettings.globalize_path(out_rel)
	DirAccess.make_dir_recursive_absolute(out_abs)
	var features_only := "--features-only" in OS.get_cmdline_user_args()
	print("OUT_DIR ", out_abs, " features_only=", features_only)

	# 1. ALL07: first capture A07_F00E subtitle, then clear briefings for FreeRadar=no & POLARB
	var w := await _launch("yr_allied_finale", "美国", true)
	await get_tree().process_frame
	await get_tree().process_frame
	if not features_only:
		var film = w.get_node_or_null("HollywoodFilm")
		if film != null:
			film._update_subtitle(1.5)
			await _shot(null, Vector2.ZERO, "feat_all07_a07_f00e_subtitle.png")
	await _clear_briefings(w)
	_reveal_all(w)
	await _shot(w, Vector2(114.5, 53.5) * CELL, "feat_all07_freeradar_offline.png", 1.0)
	var bears := w.units.filter(func(u): return w.actor_alive(u) and u.unit_id == "POLARB")
	print("POLARB count=", bears.size())
	if not bears.is_empty():
		var b0: Unit = bears[0]
		b0.visible = true
		print("POLARB[0] pos=", b0.position, " visible=", b0.visible, " ra2_keys=", b0._ra2.keys())
		await _shot(w, b0.position, "feat_all07_polarb_closeup.png", 2.0)
	if not features_only:
		for c in CLUSTERS["yr_allied_finale"]:
			var pt := Vector2((float(c[1]) + float(c[3]) + 1.0) * 0.5, (float(c[2]) + float(c[4]) + 1.0) * 0.5) * CELL
			await _shot(w, pt, "alert_%s.png" % c[0], 1.15)

	# 2. ALL02: vehicle slope pitch demo (+ 11 alerts if full)
	w = await _launch("yr_hollywood", "美国", false)
	await _clear_briefings(w)
	_reveal_all(w)
	var hrow: Dictionary = w.NativeMaps.data("yr_all02umd")
	for tile in hrow.cells:
		var u := int(tile[0]); var v := int(tile[1]); var kind := int(tile[2]); var ramp := int(tile[6])
		if ramp in [1, 2, 3, 4] and kind not in [0, 7, 9, 10, 15] and hrow.bridge_cell_mask[v * int(hrow.side) + u] == 0:
			var rpos := Vector2(u + 0.5, v + 0.5) * CELL
			var t1 = w.spawn_unit("MTNK", "ally", rpos)
			var t2 = w.spawn_unit("MTNK", "ally", rpos + Vector2(120.0, 0.0))
			if t1 != null: t1.order_stop()
			if t2 != null: t2.order_stop()
			print("SLOPE_PITCH ramp=", ramp, " t1_has=", t1.has_slope_pose(), " t2_has=", t2.has_slope_pose())
			await _shot(w, rpos + Vector2(40, 0), "feat_all02_slope_pitch.png", 1.8)
			break
	if not features_only:
		for c in CLUSTERS["yr_hollywood"]:
			var pt := Vector2((float(c[1]) + float(c[3]) + 1.0) * 0.5, (float(c[2]) + float(c[4]) + 1.0) * 0.5) * CELL
			await _shot(w, pt, "alert_%s.png" % c[0], 1.15)

	# 3. SOV07: 4 pre-placed ORCA + Castle & Smudge (+ 11 alerts if full)
	w = await _launch("yr_head_games", "苏俄", false)
	await _clear_briefings(w)
	_reveal_all(w)
	var airfields := w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "GAAIRC" and int(b.special.get("head_games_wing", -1)) == 1)
	var orcas := w.units.filter(func(u): return w.actor_alive(u) and u.unit_id == "ORCA" and int(u.special.get("head_games_wing", -1)) == 1)
	print("SOV07 ORCA count=", orcas.size(), " positions=", orcas.map(func(u): return [u.position, u.visible, u.logistics.air_state]))
	if not airfields.is_empty():
		await _shot(w, airfields[0].position, "feat_sov07_west_4orca.png", 1.6)
	if not features_only:
		var castles := w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "CATRAN03")
		if not castles.is_empty():
			await _shot(w, castles[0].position, "feat_sov07_castle_smudge.png", 1.2)
		for c in CLUSTERS["yr_head_games"]:
			var pt := Vector2((float(c[1]) + float(c[3]) + 1.0) * 0.5, (float(c[2]) + float(c[4]) + 1.0) * 0.5) * CELL
			await _shot(w, pt, "alert_%s.png" % c[0], 1.15)
		w = await _launch("yr_time_shift", "苏俄", false)
		await _clear_briefings(w)
		_reveal_all(w)
		await _shot(w, Vector2(95.0, 55.0) * CELL, "feat_sov01_smudge.png", 1.1)

	print("VISUAL_AUDIT_DONE")
	get_tree().quit(0)
