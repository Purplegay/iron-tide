extends "res://tests/commando_hero_regression.gd"
## Real-GPU isolated-desktop verification & visual capture for all 10 upgraded legacy heroes:
##   HARV (老秤), FV (引片), TTNK (雷铸), ORCA (游隼), MTNK (北辰), HTNK (铁脊),
##   E1 (守望者), E2 (炉火), TANY (谭雅), BORIS (鲍里斯).

const Convoy := preload("res://scripts/units/convoy_heroes.gd")
const Leizhu := preload("res://scripts/units/leizhu.gd")
const Peregrine := preload("res://scripts/units/peregrine.gd")
const TungstenArt := preload("res://scripts/units/tungsten_art.gd")
const SparkcoreArt := preload("res://scripts/units/sparkcore_art.gd")
const Portraits := preload("res://scripts/ui/hero_portraits.gd")
const TankHeroSkin := preload("res://scripts/units/tank_hero_skin.gd")

func _rendered() -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	var out_dir := output_dir
	if out_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	MetaProgress.reset_save()
	var hb: Dictionary = MetaProgress.academy.get_or_add("hero_builds", {})
	var hs: Dictionary = MetaProgress.academy.get_or_add("hero_skin", {})
	var all_ids := ["HARV", "FV", "TTNK", "ORCA", "MTNK", "HTNK", "TNKD", "TERROR", "E1", "E2", "TANY", "BORIS"]
	for id in all_ids:
		hb[id] = 50
		hs[id] = true

	# 1. Gallery 960x432 HD Showcase Verification & Real-GPU Screenshots
	var page = preload("res://scripts/ui/hero_progression.gd").new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(page)
	page.open_page()
	for id in all_ids:
		page.selected = id
		page.refresh()
		page._try_skin(true)
		await _rendered()
		check(page.preview.viewport.size == Vector2i(960, 432), "gallery unlocks 960x432 HD viewport for " + id, page.preview.viewport.size)
		var img: Image = page.preview.viewport.get_texture().get_image()
		var opaque := 0
		for y in range(0, img.get_height(), 4):
			for x in range(0, img.get_width(), 4):
				if img.get_pixel(x, y).a > 0.1:
					opaque += 1
		check(opaque > 25, "gallery renders non-empty hero pixels for " + id, opaque)
		if id in ["HARV", "FV", "TTNK", "ORCA", "MTNK", "HTNK", "TNKD", "TERROR", "E1", "E2", "TANY", "BORIS"]:
			img.save_png(out_dir.path_join("gallery_" + id.to_lower() + ".png"))
		if id in ["MTNK", "HTNK"]:
			check(TankHeroSkin.uses_full_pbr(page.preview.actor) and not TankHeroSkin.is_pixel_variant(page.preview.actor), "vehicle portrait uses full PBR tank skin for " + id)
			var m_tank := HeroVehicle3DModel.current(page.preview.actor)
			check(m_tank != null and not m_tank.is_queued_for_deletion(), "3D tank hero model stays alive after refresh + _try_skin for " + id)
			var yaw_before: float = m_tank.hull.rotation.y if (m_tank != null and m_tank.hull != null) else 0.0
			var rot_img0: Image = page.preview.viewport.get_texture().get_image()
			var spin_t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - spin_t0 < 350:
				await get_tree().process_frame
			await _rendered()
			var m_tank_after := HeroVehicle3DModel.current(page.preview.actor)
			check(m_tank_after != null and is_same(m_tank, m_tank_after), "3D tank hero model persists during auto-spin for " + id)
			var yaw_after: float = m_tank_after.hull.rotation.y if (m_tank_after != null and m_tank_after.hull != null) else yaw_before
			check(absf(angle_difference(yaw_before, yaw_after)) > 0.12, "3D tank hero model auto-spins yaw in gallery for " + id, [yaw_before, yaw_after])
			var rot_img1: Image = page.preview.viewport.get_texture().get_image()
			var spin_diff := 0
			for y in range(0, mini(rot_img0.get_height(), rot_img1.get_height()), 4):
				for x in range(0, mini(rot_img0.get_width(), rot_img1.get_width()), 4):
					var ca := rot_img0.get_pixel(x, y)
					var cb := rot_img1.get_pixel(x, y)
					if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) + absf(ca.a - cb.a) > 0.10:
						spin_diff += 1
			check(spin_diff > 40, "3D tank hero gallery pixels visibly rotate during spin for " + id, spin_diff)
			page.preview.view_heading = wrapf(page.preview.view_heading + 1.45, -PI, PI)
			page.preview._display_heading()
			await _rendered()
			await _rendered()
			var yaw_drag: float = m_tank_after.hull.rotation.y if (m_tank_after != null and m_tank_after.hull != null) else yaw_after
			check(absf(angle_difference(yaw_after, yaw_drag)) > 0.9, "3D tank hero responds to manual heading drag for " + id, [yaw_after, yaw_drag])
			MetaProgress.hero_story_archive[id] = {"1": true}
			page._switch_portrait()
			await _rendered()
			await _rendered()
			check(Portraits.showing_driver(id), "driver portrait enabled after unlock for " + id)
			check(TankHeroSkin.is_pixel_variant(page.preview.actor) and not TankHeroSkin.uses_full_pbr(page.preview.actor), "driver portrait switches tank hero to classic pixel skin for " + id)
			check(page.skin_description.text.contains("经典像素风"), "skin description indicates classic pixel skin for " + id)
			var pix_img: Image = page.preview.viewport.get_texture().get_image()
			pix_img.save_png(out_dir.path_join("gallery_" + id.to_lower() + "_pixel.png"))
			var diff_px := 0
			for y in range(0, mini(img.get_height(), pix_img.get_height()), 2):
				for x in range(0, mini(img.get_width(), pix_img.get_width()), 2):
					var c1 := img.get_pixel(x, y)
					var c2 := pix_img.get_pixel(x, y)
					if absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) + absf(c1.a - c2.a) > 0.12:
						diff_px += 1
			check(diff_px > 200, "classic pixel tank skin visually differs from PBR version for " + id, diff_px)
			page._switch_portrait()
			await _rendered()
			await _rendered()
			var m_restored := HeroVehicle3DModel.current(page.preview.actor)
			check(not Portraits.showing_driver(id) and TankHeroSkin.uses_full_pbr(page.preview.actor) and m_restored != null, "switching back to vehicle portrait restores live 3D PBR tank skin for " + id)
		if id in ["E1", "E2"]:
			check(SparkcoreArt.handles(page.preview.actor) and not bool(page.preview.actor.special.get("hero_skin_pixel", false)), "default infantry hero skin uses HD 3D for " + id)
			check(page.pixel_skin_switch.visible and page.pixel_skin_switch.disabled, "classic pixel skin locked before expedition chronicle for " + id)
			MetaProgress.hero_story_archive[id] = {"1": true}
			page.refresh()
			check(not page.pixel_skin_switch.disabled, "classic pixel skin unlocked after expedition chronicle for " + id)
			page._switch_pixel_skin()
			await _rendered()
			await _rendered()
			check(MetaProgress.Academy.using_classic_pixel_skin(MetaProgress, id), "classic pixel skin enabled after toggle for " + id)
			check(not SparkcoreArt.handles(page.preview.actor) and page.preview.actor.hero_art == null and bool(page.preview.actor.special.get("hero_skin_pixel", false)), "classic pixel skin switches infantry preview to native RA2 pixel armor for " + id)
			check(page.skin_description.text.contains("经典像素风"), "infantry skin description indicates classic pixel skin for " + id)
			var inf_pix_img: Image = page.preview.viewport.get_texture().get_image()
			inf_pix_img.save_png(out_dir.path_join("gallery_" + id.to_lower() + "_pixel.png"))
			var inf_diff := 0
			for y in range(0, mini(img.get_height(), inf_pix_img.get_height()), 2):
				for x in range(0, mini(img.get_width(), inf_pix_img.get_width()), 2):
					var c1 := img.get_pixel(x, y)
					var c2 := inf_pix_img.get_pixel(x, y)
					if absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) + absf(c1.a - c2.a) > 0.12:
						inf_diff += 1
			check(inf_diff > 200, "classic pixel infantry skin visually differs from HD 3D for " + id, inf_diff)
			page._switch_pixel_skin()
			await _rendered()
			await _rendered()
			check(not MetaProgress.Academy.using_classic_pixel_skin(MetaProgress, id) and SparkcoreArt.handles(page.preview.actor), "switching back restores HD 3D infantry skin for " + id)
		if id in ["FV", "ORCA", "TERROR", "E1", "E2", "TANY", "BORIS"]:
			page.preview.view_heading = PI * 0.72
			page.preview._display_heading()
			if id == "FV" and page.preview.actor.hero_art != null:
				page.preview.actor.special.convoy_preview = {"projection_cd": 16.0}
				page.preview.actor.hero_art.tick(page.preview.actor, 0.05)
			await _rendered()
			await _rendered()
			page.preview.viewport.get_texture().get_image().save_png(out_dir.path_join("gallery_" + id.to_lower() + "_front.png"))
			if id == "E2" and page.preview.actor.hero_art != null and page.preview.actor.hero_art.model_3d != null:
				var em3d = page.preview.actor.hero_art.model_3d
				check(em3d.clips.has("prone_idle") and em3d.clips.has("prone_crawl") and em3d.clips.has("prone_attack") and em3d.clips.has("prone_down") and em3d.clips.has("prone_up"), "ember loads all native RA3 prone animation clips")
				check(em3d.conditional_gear.has("ember_prone") and not em3d.conditional_gear["ember_prone"].is_empty(), "ember builds 3D golden scale bastion gear")
				check(not em3d.conditional_gear["ember_prone"][0].visible, "ember golden scales hidden while standing")
				page.preview.actor.special.furnace_prone = {"hp": 120.0, "left": 10.0, "rank": 3}
				em3d._was_prone = true
				em3d._sample_clip("prone_idle", 0.1)
				em3d._sync_hero_fx()
				check(em3d.conditional_gear["ember_prone"][0].visible, "ember golden scales visible while prone via W")
				em3d.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
				await _rendered()
				await _rendered()
				page.preview.viewport.get_texture().get_image().save_png(out_dir.path_join("gallery_e2_prone_idle.png"))
				page.preview.actor.velocity = Vector2(3.0, 0.0)
				em3d.tick_model(0.05)
				check(em3d.clip_name == "prone_crawl", "gallery slow-moving prone furnace selects prone_crawl", em3d.clip_name)
				em3d._sample_clip("prone_crawl", 0.45)
				em3d.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
				await _rendered()
				await _rendered()
				page.preview.viewport.get_texture().get_image().save_png(out_dir.path_join("gallery_e2_prone_crawl.png"))
				page.preview.actor.velocity = Vector2.ZERO
				page.preview.view_heading = PI * 1.45
				page.preview._display_heading()
				em3d._sample_clip("prone_attack", 0.12)
				em3d.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
				await _rendered()
				await _rendered()
				page.preview.viewport.get_texture().get_image().save_png(out_dir.path_join("gallery_e2_prone_back.png"))
				page.preview.actor.special.erase("furnace_prone")
				em3d._was_prone = false
				em3d._sync_hero_fx()
				check(not em3d.conditional_gear["ember_prone"][0].visible, "ember golden scales hide again after standing up")
			if id == "TANY" and page.preview.actor.hero_art != null and page.preview.actor.hero_art.model_3d != null:
				var m3d = page.preview.actor.hero_art.model_3d
				m3d._sample_clip("run", 0.25)
				m3d.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
				await _rendered()
				await _rendered()
				page.preview.viewport.get_texture().get_image().save_png(out_dir.path_join("gallery_tany_run.png"))
				m3d._sample_clip("attack", 0.12)
				m3d.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
				await _rendered()
				await _rendered()
				page.preview.viewport.get_texture().get_image().save_png(out_dir.path_join("gallery_tany_attack.png"))
	page.queue_free()
	await _rendered()

	# 2. Pure Grass Battlefield Real-GPU Lineup of All 10 Heroes (Allied Blue + Soviet Red Faction Remap Check)
	boot("TANY")
	await _rendered()
	battle.paused = true
	if screen.hud != null:
		screen.hud.visible = false
	for u in battle.units.duplicate():
		if is_instance_valid(u):
			u.queue_free()
	for b in battle.buildings.duplicate():
		if is_instance_valid(b):
			b.queue_free()
	await _rendered()

	var center := Vector2(1200, 1000)
	var lineup_veh := [
		["HARV", "enemy", Vector2(-220, -75)],
		["HARV", "ally", Vector2(-105, -75)],
		["FV", "ally", Vector2(5, -75)],
		["MTNK", "ally", Vector2(105, -75)],
		["HTNK", "enemy", Vector2(205, -75)],
		["TNKD", "ally", Vector2(-215, 45)],
		["TTNK", "enemy", Vector2(-115, 45)],
		["ORCA", "ally", Vector2(-15, 45)],
	]
	var lineup_inf := [
		["E1", "ally", Vector2(65, 45)],
		["E2", "enemy", Vector2(115, 45)],
		["TERROR", "enemy", Vector2(165, 45)],
		["TANY", "ally", Vector2(215, 45)],
		["BORIS", "enemy", Vector2(265, 45)],
	]
	for spec in lineup_veh:
		var uid: String = spec[0]
		var side: String = spec[1]
		var u = battle.spawn_unit(uid, side, center + spec[2])
		u.special.academy_hero = uid
		u.special.hero_skin = true
		if uid == "HARV":
			u.cargo = u.cargo_cap
			u.special.convoy = {"base_hold": u.cargo_cap * 0.5, "heat": 3.0, "volume": 140}
		elif uid == "FV":
			u.special.convoy = {"projection_cd": 16.0}
		elif uid == "TTNK":
			Leizhu.promote(MetaProgress, battle, u)
		elif uid == "ORCA":
			Peregrine.promote(MetaProgress, battle, u)
		elif uid == "TNKD":
			TungstenArt.install_preview(u)
		u.hull_angle = Iso.eff_angle() + PI * 0.25
		u.turret_angle = u.hull_angle
		u.refresh_house_color()
		u.queue_redraw()
		check(is_instance_valid(u), "spawned battlefield hero " + uid + "_" + side)
	for spec in lineup_inf:
		var uid: String = spec[0]
		var side: String = spec[1]
		var u = battle.spawn_unit(uid, side, center + spec[2])
		u.special.academy_hero = uid
		u.special.hero_skin = true
		if uid == "TERROR":
			SparkcoreArt.install_preview(u)
		u.hull_angle = Iso.eff_angle() + PI * 0.35
		u.refresh_house_color()
		u.queue_redraw()
		check(is_instance_valid(u), "spawned battlefield infantry hero " + uid + "_" + side)

	battle.camera.position = center
	battle.camera.reset_smoothing()
	Iso.apply_to(battle.camera, 2.2)
	battle.camera.force_update_scroll()
	await _rendered()
	await _rendered()
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("battlefield_all10_heroes.png"))

	# 2.5. Pure Grass Close-Up: Furnace (E2) Standing vs W Prone (Shielded) vs W Prone Crawling (Unshielded)
	for u in battle.units.duplicate():
		if is_instance_valid(u):
			u.queue_free()
	await _rendered()
	var e2_stand = battle.spawn_unit("E2", "ally", center + Vector2(-90, 0))
	var e2_prone = battle.spawn_unit("E2", "ally", center + Vector2(0, 0))
	var e2_crawl = battle.spawn_unit("E2", "enemy", center + Vector2(90, 0))
	for eu in [e2_stand, e2_prone, e2_crawl]:
		eu.special.academy_hero = "E2"
		eu.special.hero_skin = true
		eu.hull_angle = Iso.eff_angle() + PI * 0.30
		eu.refresh_house_color()
	e2_prone.special.furnace_prone = {"hp": e2_prone.max_hp * 0.8, "left": 10.0, "rank": 3}
	e2_crawl.special.furnace_prone = {"hp": 0.0, "left": 0.0, "rank": 0}
	e2_crawl.velocity = Vector2(3.0, 0.0)
	if e2_prone.hero_art != null and e2_prone.hero_art.model_3d != null:
		var m_p = e2_prone.hero_art.model_3d
		m_p._was_prone = true
		m_p.tick_model(0.05)
		check(m_p.clip_name == "prone_idle", "battlefield shielded W furnace enters prone_idle", m_p.clip_name)
	if e2_crawl.hero_art != null and e2_crawl.hero_art.model_3d != null:
		var m_c = e2_crawl.hero_art.model_3d
		m_c._was_prone = true
		m_c.tick_model(0.05)
		check(m_c.clip_name == "prone_crawl", "battlefield slow-moving rank0 W furnace enters prone_crawl", m_c.clip_name)
	battle.camera.position = center
	battle.camera.reset_smoothing()
	Iso.apply_to(battle.camera, 3.4)
	battle.camera.force_update_scroll()
	await _rendered()
	await _rendered()
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("battlefield_e2_prone_showcase.png"))

	# 3. Pure Grass Side-by-Side Comparison: PBR (Vehicle Portrait) vs Classic Pixel (Driver NPC Portrait) via Academy.promote
	for u in battle.units.duplicate():
		if is_instance_valid(u):
			u.queue_free()
	await _rendered()
	var dual_specs := [
		["MTNK", false, Vector2(-120, -45)],
		["MTNK", true, Vector2(120, -45)],
		["HTNK", false, Vector2(-120, 65)],
		["HTNK", true, Vector2(120, 65)],
	]
	for spec in dual_specs:
		var uid: String = spec[0]
		var use_driver: bool = spec[1]
		MetaProgress.hero_story_archive[uid] = {"1": true}
		Portraits.choose_driver(uid, use_driver)
		battle.allied_state.get_or_add("named_heroes", {}).erase(uid)
		var u = battle.spawn_unit(uid, "ally", center + spec[2])
		MetaProgress.Academy.promote(MetaProgress, battle, uid, u, null, true)
		check(TankHeroSkin.enabled(u), "battlefield promoted tank enables hero skin " + uid)
		check(TankHeroSkin.is_pixel_variant(u) == use_driver, "battlefield promoted tank pixel variant matches driver portrait for " + uid + "_" + str(use_driver))
		u.hull_angle = Iso.eff_angle() + PI * 0.25
		u.turret_angle = u.hull_angle
		u.refresh_house_color()
		u.queue_redraw()
		if not use_driver:
			var bm := HeroVehicle3DModel.current(u)
			check(bm != null and not bm.is_queued_for_deletion(), "battlefield 3D tank model survives refresh_house_color for " + uid)
			if bm != null and bm.hull != null and bm.turret_root != null:
				var by0 := bm.hull.rotation.y
				var ty0 := bm.turret_root.rotation.y
				u.hull_angle += 1.15
				u.turret_angle = u.hull_angle + 0.95
				TankHeroSkin.tick(u, 0.05)
				check(absf(angle_difference(by0, bm.hull.rotation.y)) > 0.9, "battlefield 3D tank hull rotates with hull_angle for " + uid, [by0, bm.hull.rotation.y])
				check(absf(angle_difference(ty0, bm.turret_root.rotation.y)) > 0.7, "battlefield 3D tank turret rotates independently with turret_angle for " + uid, [ty0, bm.turret_root.rotation.y])
				u.hull_angle = Iso.eff_angle() + PI * 0.25
				u.turret_angle = u.hull_angle
				TankHeroSkin.tick(u, 0.05)
	battle.camera.position = center
	battle.camera.reset_smoothing()
	Iso.apply_to(battle.camera, 3.0)
	battle.camera.force_update_scroll()
	await _rendered()
	await _rendered()
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("battlefield_tank_dual_versions.png"))

	# 4. Pure Grass Side-by-Side Comparison: E1 & E2 HD 3D vs Classic Pixel (with E2 prone pixel scales) via Academy.promote
	for u in battle.units.duplicate():
		if is_instance_valid(u):
			u.queue_free()
	await _rendered()
	var inf_dual_specs := [
		["E1", false, false, Vector2(-110, -40)],
		["E1", true, false, Vector2(110, -40)],
		["E2", false, false, Vector2(-110, 45)],
		["E2", true, false, Vector2(30, 45)],
		["E2", true, true, Vector2(130, 45)],
	]
	for spec in inf_dual_specs:
		var uid: String = spec[0]
		var use_pixel: bool = spec[1]
		var make_prone: bool = spec[2]
		MetaProgress.hero_story_archive[uid] = {"1": true}
		MetaProgress.Academy.set_classic_pixel_skin(MetaProgress, uid, use_pixel)
		battle.allied_state.get_or_add("named_heroes", {}).erase(uid)
		var u = battle.spawn_unit(uid, "ally", center + spec[3])
		MetaProgress.Academy.promote(MetaProgress, battle, uid, u, null, true)
		check(bool(u.special.get("hero_skin", false)), "battlefield promoted infantry enables hero skin " + uid)
		check(bool(u.special.get("hero_skin_pixel", false)) == use_pixel, "battlefield promoted infantry pixel flag matches setting for " + uid + "_" + str(use_pixel))
		check(SparkcoreArt.handles(u) == (not use_pixel), "battlefield promoted infantry 3D vs pixel routing matches for " + uid + "_" + str(use_pixel))
		if make_prone:
			u.special.furnace_prone = {"hp": u.max_hp * 0.8, "left": 10.0, "rank": 3}
		u.hull_angle = Iso.eff_angle() + PI * 0.30
		u.refresh_house_color()
		u.queue_redraw()
	battle.camera.position = center
	battle.camera.reset_smoothing()
	Iso.apply_to(battle.camera, 3.2)
	battle.camera.force_update_scroll()
	await _rendered()
	await _rendered()
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("battlefield_infantry_dual_versions.png"))
	await finish()

	FileAccess.open(out_dir.path_join("result.json"), FileAccess.WRITE).store_string(
		JSON.stringify({"checks": checks, "failed": failed}, "  ")
	)
	print("ALL_HEROES_HD_RESULT checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)
