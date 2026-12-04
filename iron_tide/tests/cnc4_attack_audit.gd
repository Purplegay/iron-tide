extends Node

const Profiles = preload("res://scripts/units/cnc4_attack_profiles.gd")
var capture := OS.get_environment("IRON_ATTACK_CAPTURE") == "1"
var overview := Image.create(1500, 1800, false, Image.FORMAT_RGB8)
var hits := Image.create(1500, 1800, false, Image.FORMAT_RGB8)
var failures := 0
var world
var stage
var label: Label
var folder := OS.get_environment("IRON_OUT")
var center: Vector2

func _ready() -> void:
	call_deferred("_run")

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", msg)

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	cfg.faction = "gdi"
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 5:
		await get_tree().physics_frame
	world = screen.battle
	stage = world.stage_3d
	if stage == null or not stage.ready_ok or folder.is_empty():
		get_tree().quit(2)
		return
	Cnc4Progression.set_tech_tier(world, "ally", 3, false)
	world.clear_selection()
	center = preload("res://scripts/world/native_maps.gd").start("ra3_infinity_isle", false) + Vector2(340, 240)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var canvas := CanvasLayer.new()
	canvas.layer = 120
	add_child(canvas)
	label = Label.new()
	label.position = Vector2(32, 82)
	label.add_theme_font_size_override("font_size", 25)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 7)
	canvas.add_child(label)
	for key in Profiles.PARTICLES:
		check(Cnc4GdiFx._tex(Profiles.PARTICLES[key].texture) != null, key)
	var fx_layer := Cnc4GdiFx._layer()
	var before := fx_layer.get_child_count()
	check(Cnc4GdiFx._particles(fx_layer, Profiles.EFFECTS.FX_SystemRestore, center, 1.0), "System restore FX")
	check(fx_layer.get_child_count() == before + 3, "System restore XML particle groups")
	check(Cnc4GdiFx._particles(fx_layer, Profiles.EFFECTS.FX_GDISpecialPowerCast, center, 1.0), "System restore cast rings")
	var distortions := 0
	for name in Profiles.PARTICLES:
		if Profiles.PARTICLES[name].shader != "gpuparticledistortion.fx": continue
		distortions += 1
		check(Cnc4GdiFx._particles(fx_layer, [name], center, 1.0), name + " emitted")
		check(fx_layer.get_child(-1).material == Cnc4GdiFx.distortion_material and Cnc4GdiFx.distortion_material != null, name + " screen distortion")
	check(distortions == 8, "Distortion templates")
	await RenderingServer.frame_post_draw
	for i in range(fx_layer.get_child_count()-1, before-1, -1): fx_layer.get_child(i).free()
	var count := 0
	for key in Profiles.WEAPONS:
		count += 1
		await _shot(key, count)
	if capture: overview.save_png(folder.path_join("overview.png"))
	if capture: hits.save_png(folder.path_join("impacts.png"))
	check(count == 53, "roster")
	await _repair_beams()
	print("ATTACK_AUDIT weapons=", count, " samples=", count * 6, " capture=", capture, " failures=", failures)
	screen.queue_free()
	await get_tree().process_frame
	get_tree().quit(int(failures > 0))

func _shot(key: String, index: int) -> void:
	var profile: Dictionary = Profiles.WEAPONS[key]
	var id: String = profile.id
	var data := GameData.get_unit(id)
	var building := data.is_empty()
	if building:
		data = GameData.get_building(id)
	var start := center - Vector2(105, 0)
	var focus := center
	if id == "C4GDI_MCV_SUP":
		focus.y -= 100.0
	elif data.get("role") == "aircraft" or id in ["C4GDI_KODIAK", "C4GDI_HURRICANE", "C4GDI_ORCA", "C4GDI_HAMMERHEAD", "C4GDI_FIREHAWK", "C4GDI_THUNDERHEAD", "C4GDI_PALADIN"]:
		focus.y -= 42.0
	var actor = world._place_building(id, "ally", start, true) if building else world.spawn_unit(id, "ally", start)
	if building:
		actor._process(3.0 * BattleClock.NORMAL_SCALE)
	var enemy = world.spawn_unit("FV", "enemy", center + Vector2(105, 0))
	enemy.hp = 50000
	enemy.max_hp = 50000
	var w: Dictionary = data.weapon
	var suffix := ""
	if key.ends_with("/GDICommandoCannonWeapon"):
		w = w.cnc4_paired_weapon
		suffix = " · 副炮"
	elif data.has("cnc4_machine_gun") and key.get_slice("/",1) == data.cnc4_machine_gun.name:
		w = data.cnc4_machine_gun
		suffix = " · 机枪"
	elif data.has("cnc4_secondary_weapon") and key.get_slice("/",1) == data.cnc4_secondary_weapon.name:
		w = data.cnc4_secondary_weapon
		suffix = " · 副武器"
	elif id == "C4GDI_COMMANDO":
		w = w.duplicate()
		w.erase("cnc4_paired_weapon")
	if not building:
		actor.hull_angle = 0.0
		actor.turret_angle = 0.0
		actor.special["cnc4_preattack_ready"] = true
	actor.weapon = w
	actor.attack_target = enemy
	stage.set_camera_pose(focus, 45.0, 44.0, 52.0)
	stage._sync_entities(0.016)
	await RenderingServer.frame_post_draw
	check(Cnc4GdiFx.attack_profile(actor, w) == profile, key + " active " + str(w.name))
	var layer := Cnc4GdiFx._layer()
	check(not profile.Vehicle.is_empty() and not profile.FactionStructure.is_empty() and not profile.Infantry.is_empty(), key + " impacts")
	if not profile.beams.is_empty():
		for beam in profile.beams:
			for texture in beam.slice(0, 2):
				if not str(texture).is_empty():
					check(Cnc4GdiFx._tex(texture) != null, key + " beam texture " + str(texture))
	if id in ["C4GDI_JUGGERNAUT","C4GDI_MCV_SUP"]:
		var ports: Array = Cnc4GdiFx.BONES[id]
		for i in ports.size():
			check(actor._ra3_model.bone_indices.has(ports[i]) and actor._ra3_model._cnc4_muzzle_bone_name(i) == ports[i], key + " port " + ports[i])
	if id == "C4GDI_MASTODON":
		for bone in ["AA_L_01","AA_R_01","AA_L_02","AA_R_02"]:
			check(actor._ra3_model.bone_indices.has(bone), key + " missile pod " + bone)
	for child in layer.get_parent().get_children():
		if child != layer and child is Node2D:
			child.visible = false
	for child in layer.get_children():
		child.free()
	if building and suffix.is_empty():
		check(actor._fire(), key + " building")
	elif suffix.is_empty():
		actor._fire_shot(enemy, true)
	else:
		var pos: Vector2 = actor._weapon_muzzle() if building else actor._weapon_muzzle(0)
		if w.has("muzzle_bone"):
			pos = actor._ra3_model.bone_world(w.muzzle_bone)
		Cnc4GdiFx.fire_paired_weapon(actor, enemy, pos, w)
		var p := Projectile.new()
		p.setup(pos, enemy, w, float(w.damage), {}, "ally", actor, true)
		world.projectiles_root.add_child(p)
	var shots := []
	for p in world.projectiles_root.get_children():
		if p is Projectile and p.shooter() == actor:
			shots.append(p)
			check(p.cnc4_visual == profile, key + " profile")
			p._physics_process(0.085)
	for child in layer.get_children():
		if child.has_method("_process"):
			child._process(0.025)
	var beams := 0
	for child in layer.get_children():
		if child is Cnc4GdiFx.Cnc4LaserNode:
			beams += 1
	var expected_beams: int = 1 if id == "C4GDI_REFRACTOR" else profile.beams.size()
	check(not profile.muzzle.is_empty() or profile.model == "GDI_CondorBomb", key + " muzzle")
	check(beams >= expected_beams, key + " beam")
	check(not shots.is_empty() or beams > 0, key + " fire")
	var heights := [34.0 if id == "C4GDI_MCV_SUP" else 30.0, 44.0, 78.0]
	var sheet := Image.create(1920, 800, false, Image.FORMAT_RGB8)
	var tile := Vector2i((index-1)%5*300, floori((index-1)/5.0)*200)
	var sizes := []
	var measured := []
	var span := 0.0
	for fx in layer.get_children():
		if fx is Cnc4GdiFx.Cnc4FlipSprite and fx.hunter_id == actor.get_instance_id():
			span = maxf(span, fx._size0)
		if fx is Cnc4GdiFx.Cnc4LaserNode:
			span = maxf(span, fx._width)
	check(span > 0.0, key + " active muzzle or laser")
	if profile.model == "GDI_CondorBomb":
		var smoke := 0
		for fx in layer.get_children():
			if fx is Cnc4GdiFx.Cnc4FlipSprite and fx.hunter_id == 0 and fx._tex == Cnc4GdiFx._tex("FXArtilleryBlast_4x4"):
				smoke += 1
		check(smoke > 0, key + " falling bomb smoke")
	check(span <= 36.0, key + " muzzle exceeds calibrated bound")
	for j in heights.size():
		stage.set_camera_pose(focus, 45.0, heights[j], 52.0)
		stage._sync_entities(0.016)
		stage._overlay_2d.queue_redraw()
		label.text = "%02d  %s%s    %s" % [index, data.name, suffix, ["近景", "常规", "远景"][j]]
		await RenderingServer.frame_post_draw
		if capture:
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(640, 400, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, 640, 400), Vector2i(j * 640, 0))
			if j == 0:
				overview.blit_rect(img, Rect2i(130, 80, 300, 200), tile)
		var scale: float = stage.feedback.pixel_scale(stage, start)
		sizes.append(snappedf(scale * profile.scale, 0.001))
		measured.append(snappedf(span * scale, 0.01))
		for p in shots:
			var rec: Dictionary = stage.projectile_layer._nodes.get(p.get_instance_id(), {})
			var kind: String = {"FXGDICannon":"cannon","FXSonicProjectile":"sonic","GDIRocketMedium":"rocket","FXGDIArtilleryProjectile":"artillery_shell","GDI_CondorBomb":"condor_bomb"}.get(profile.model,"mg")
			check(rec.get("kind") == "cnc4_" + kind, key + " expected " + kind + " got " + str(rec.get("kind")))
			check(str(rec.get("kind", "")).begins_with("cnc4_"), key + " render " + str(j))
	if span > 0.0:
		check(measured[0] > measured[1] and measured[1] > measured[2], key + " measured projection")
	check(sizes[0] > sizes[1] and sizes[1] > sizes[2], key + " projection")
	var file := "%02d_%s.png" % [index, id]

	print("SHOT ", key, " projectiles=", shots.size(), " beams=", beams, " projected=", sizes, " flash_or_beam_px=", measured)
	for p in shots:
		if is_instance_valid(p):
			for n in 80:
				if p.is_queued_for_deletion() or p._detonated:
					break
				p._physics_process(0.016)
			check(p._detonated or p.is_queued_for_deletion(), key + " impact")
			p.queue_free()
	for child in layer.get_children():
		if child.has_method("_process"):
			child._process(0.048)
	for j in heights.size():
		stage.set_camera_pose(focus, 45.0, heights[j], 52.0)
		stage._sync_entities(0.016)
		stage._overlay_2d.queue_redraw()
		label.text = "%02d  %s%s · 命中阶段    %s" % [index, data.name, suffix, ["近景", "常规", "远景"][j]]
		await RenderingServer.frame_post_draw
		if capture:
			var frame := get_viewport().get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			frame.resize(640, 400, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(frame, Rect2i(0, 0, 640, 400), Vector2i(j * 640, 400))
			if j == 0:
				hits.blit_rect(frame, Rect2i(200, 67, 300, 200), tile)
	if capture: check(sheet.save_png(folder.path_join(file)) == OK, file)
	actor.queue_free()
	enemy.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _repair_beams() -> void:
	var layer := Cnc4GdiFx._layer()
	var ids := ["C4GDI_ENGINEER", "C4GDI_DOZER", "C4GDI_SPANNER", "C4GDI_ARCHANGEL"]
	for i in ids.size():
		var id: String = ids[i]
		var actor = world.spawn_unit(id, "ally", center - Vector2(75, 0))
		var target = world.spawn_unit("C4GDI_HUNTER", "ally", center + Vector2(75, 0))
		target.hp -= 100.0
		var before: float = target.hp
		stage.set_camera_pose(center, 45.0, 32.0, 52.0)
		stage._sync_entities(0.016)
		await RenderingServer.frame_post_draw
		for child in layer.get_children(): child.free()
		check(actor.order_interaction("allied_repair", target, false), id + " repair order")
		Cnc4GdiAbilities.tick(actor, 1.01)
		check(target.hp > before, id + " repair HP")
		var anchored := false
		for child in layer.get_children():
			if child is Cnc4GdiFx.Cnc4LaserNode and child.repair_target_id == target.get_instance_id():
				anchored = not child.anchor_bone.is_empty() and child.anchor_actor_id == actor.get_instance_id() and child._tex1 == Cnc4GdiFx._tex("FXGDIHealingBeam")
			child._process(0.055)
		stage._sync_entities(0.016)
		stage._overlay_2d.queue_redraw()
		label.text = actor.display_name + " · 维修光束"
		await RenderingServer.frame_post_draw
		check(anchored and stage.feedback.laser_visuals > 0, id + " native repair beam")
		if OS.get_environment("IRON_REPAIR_CAPTURE") == "1":
			var image := get_viewport().get_texture().get_image()
			image.resize(800,450,Image.INTERPOLATE_LANCZOS)
			check(image.save_png(folder.path_join(id + ".png")) == OK, id + " capture")
		print("REPAIR_GPU ", id, " hp=", target.hp-before, " anchored=", anchored, " projected=", stage.feedback.laser_visuals)
		actor.queue_free()
		target.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
