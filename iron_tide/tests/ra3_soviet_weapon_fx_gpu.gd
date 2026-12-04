extends Node

const Ra3SovietT1 = preload("res://scripts/units/ra3_soviet_t1.gd")
const Ra3SovietTech = preload("res://scripts/units/ra3_soviet_tech.gd")
const Ra3SovietModes = preload("res://scripts/units/ra3_soviet_modes.gd")
const TankBeam = preload("res://scripts/units/ra3_tank_beam.gd")
const TankMuzzle = preload("res://scripts/units/ra3_tank_muzzle.gd")

var _checks := 0
var _failed := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL ", label)

func _ready() -> void:
	call_deferred("_run")

func _check_iso_projectiles(models: Array) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(128 * models.size(), 256)
	view.transparent_bg = true
	view.disable_3d = true
	add_child(view)
	for i in models.size():
		for direction in 2:
			var shot := Projectile.new()
			shot.process_mode = Node.PROCESS_MODE_DISABLED
			shot.splinters.ra3_sov_fx = {"proj_model":models[i],"proj_scale":2.0}
			shot._heading = Vector2.from_angle(Iso.eff_angle() + direction * PI / 2.0)
			shot.position = Vector2(64 + i * 128,64 + direction * 128)
			view.add_child(shot)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	for i in models.size():
		for direction in 2:
			var rect := image.get_region(Rect2i(i*128,direction*128,128,128)).get_used_rect()
			_check(rect.has_area(),str(models[i])+" 等距弹体方向 "+str(direction))
	view.free()

func _check_stream_pixels(fx: Ra3SovietWeaponFx.Ra3SovietStreamFx) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(272, 80)
	view.transparent_bg = true
	view.disable_3d = true
	add_child(view)
	var bg := ColorRect.new()
	bg.size = view.size
	bg.color = Color.WHITE
	view.add_child(bg)
	var strip := Node2D.new()
	strip.material = fx.stream_mat
	view.add_child(strip)
	fx.set_process(false)
	fx.start_pos = Vector2(16, 48)
	fx.end_pos = Vector2(256, 48)
	strip.draw.connect(fx.draw_stream.bind(strip.get_canvas_item(), fx.start_pos, fx.end_pos, 1.0))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	_check(fx.tube_sides == 4 and fx.spec.particles.has("SovietToxicStreamDistortion"), "Tube geometry and distortion source")
	var changed := 0
	for y in img.get_height():
		for x in img.get_width():
			var pixel := img.get_pixel(x, y)
			if minf(pixel.r, minf(pixel.g, pixel.b)) > 0.998:
				img.set_pixel(x, y, Color.TRANSPARENT)
			else:
				changed += 1
	_check(changed > 0 and img.get_pixel(0, 0).a == 0.0, "Inverse source color over white background")
	var box := img.get_used_rect()
	_check(box.size.x >= 234 and box.size.y in range(16, 22), "Stream covers 240 px with the XML arch and radius " + str(box))
	var mid := img.get_region(Rect2i(128, 0, 16, 80)).get_used_rect()
	_check(mid.size.y in range(3, 7) and absf(mid.get_center().y - 33.0) <= 1.0, "Stream has a narrow continuous center " + str(mid))
	view.free()

func _check_toxic_particles(bank: Dictionary) -> void:
	var fx = preload("res://scripts/units/ra3_tank_fx.gd").new()
	fx.texture_folder = Ra3SovietWeaponFx.ROOT_FX
	fx.particle_bank = bank.particles.duplicate(true)
	# Force a nonempty sample even for emitters whose retail burst can be zero.
	for data in fx.particle_bank.values():
		for child in data.children:
			if child.tag == "BurstCount":
				child.attrs.Low = child.attrs.High
	for id in ["SovietToxicStreamDrip", "SovietToxicFireDrip", "SovietToxicHitCloud", "SovietToxicHitCloudVet", "SovietToxicStreamCloud", "SovietToxicStreamDistortion"]:
		var first: int = fx.rows.size()
		fx.burst(id, 0.0)
		_check(fx.rows.size() > first, id + " emitted")
		if fx.rows.size() == first:
			continue
		var sprite: Sprite2D = fx.rows[first].sprite
		var mat: ShaderMaterial = sprite.material
		if id == "SovietToxicStreamDistortion":
			_check(mat.shader == preload("res://shaders/native_particle_distortion.gdshader"), id)
		elif id == "SovietToxicStreamCloud":
			_check(mat.shader.code.contains("blend_add"), id)
		else:
			_check(mat.shader.code.contains("blend_mul"), id + " inverse source color")
		if id == "SovietToxicStreamDrip" and DisplayServer.get_name() != "headless":
			var view := SubViewport.new()
			view.size = Vector2i(256, 256)
			view.disable_3d = true
			add_child(view)
			var bg := ColorRect.new()
			bg.size = view.size
			bg.color = Color(0.5, 0.5, 0.5)
			view.add_child(bg)
			var drop := Sprite2D.new()
			drop.texture = sprite.texture
			drop.material = mat
			drop.position = Vector2(128, 128)
			view.add_child(drop)
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := view.get_texture().get_image()
			_check(absf(img.get_pixel(0, 0).r - 0.5) < 0.02, "Neutral background rendered")
			var dark := 0
			var bright := 0
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					if c.b < 0.42: dark += 1
					if maxf(c.r, maxf(c.g, c.b)) > 0.53: bright += 1
			print("Toxic drip dark=", dark, " bright=", bright)
			_check(dark > 20 and dark < 60000 and bright == 0, "Toxic splash absorbs light without additive flashes")
			view.free()
	fx.free()

func _run() -> void:
	# 1. Verify retail asset bank completeness
	var bank := Ra3SovietWeaponFx.bank()
	await _check_toxic_particles(bank)
	_check(bank.get("effects", {}).size() >= 60, "retail FXList bank loaded (%d)" % bank.get("effects", {}).size())
	_check(bank.get("particles", {}).size() >= 110, "retail ParticleSystem bank loaded (%d)" % bank.get("particles", {}).size())
	_check(bank.get("lasers", {}).has("R3S_HAMMER") and bank.get("lasers", {}).has("R3S_DRONE") and bank.get("lasers", {}).has("R3S_NAT"), "retail LaserDraw specs loaded")
	_check(bank.get("streams", {}).has("R3S_DESOL"), "retail Desolator StreamDraw loaded")
	for mdl in ["EXSovMortar", "FXDesolatorBlatProjectile", "FX_Bomb", "FX_RPG", "FX_RPGHeroic", "SP_Torpedo", "SUAntiStructureVehicle_Missle", "SUAntiVehicleInfantry_Mine", "SUKirovBomb", "SUMOLOTOV", "SUMirvRocket_Missle"]:
		var pieces := Ra3SovietWeaponFx._load_proj_model(mdl)
		_check(not pieces.is_empty(), "3D projectile mesh loaded: " + mdl)
		for i in pieces.size():
			var part: Dictionary = pieces[i].part
			var mat := Ra3SovietWeaponFx._proj_material(mdl, i, part)
			if part.textures.has("SpecMap"):
				for pair in [["DiffuseTexture","diffuse_map"],["NormalMap","normal_map"],["SpecMap","surface_map"]]:
					var tex = mat.get_shader_parameter(pair[1]) if mat is ShaderMaterial else null
					_check(tex != null and tex.get_meta("native_source_path", "") == Ra3SovietWeaponFx.ROOT_FX + part.textures[pair[0]], mdl + " " + pair[0])
			if mdl == "FXDesolatorBlatProjectile":
				var rgb: Array = part.material.constants.ColorEmissive
				_check(mat.get_shader_parameter("tint").is_equal_approx(Vector3(rgb[0],rgb[1],rgb[2])), "Blat uses imported emissive color")

	if DisplayServer.get_name() != "headless":
		await _check_iso_projectiles(bank.projectile_models.keys())
	# 2. Boot 3D stage skirmish on ra3_infinity_isle
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = "ra3_infinity_isle"
	cfg.fog_of_war = false
	cfg.faction = "ra3_soviet"
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for _i in 4:
		await get_tree().physics_frame
	var world = screen.battle
	var st = world.stage_3d
	var is_gpu := DisplayServer.get_name() != "headless"
	if is_gpu:
		_check(st != null and st.ready_ok, "3d stage ready")
		if st == null or not st.ready_ok:
			print("RA3_SOVIET_WEAPON_FX_GPU checks=%d failed=%d" % [_checks, _failed])
			get_tree().quit(1)
			return

	var base_pt: Vector2 = preload("res://scripts/world/native_maps.gd").start("ra3_infinity_isle", false)
	var center := base_pt + Vector2(260, 190)
	if st != null and st.ready_ok:
		st.set_camera_pose(center + Vector2(15, 0), 45.0, 36.0, 82.0)
	world.clear_selection()

	# Spawn targets column on right (wide enough that fast V4/Desolator/Mortar 3D projectiles are mid-flight)
	var targets := []
	for ti in 6:
		var t = world.spawn_unit("HTNK", "enemy", center + Vector2(180, -165 + ti * 65))
		t.max_hp = 50000.0; t.hp = 50000.0; t._cd_timer = 99.0
		targets.append(t)

	# Spawn showcase lineup of RA3 Soviet T1 + Tech units & defenses on left
	var coil = world._place_building("R3S_COIL", "ally", center + Vector2(-175, -155), true)
	var sentry = world._place_building("R3S_SENTRY", "ally", center + Vector2(-175, -90), true)
	var troop = world.spawn_unit("R3S_TROOP", "ally", center + Vector2(-115, -155))
	var ray = world.spawn_unit("R3S_RAY", "ally", center + Vector2(-115, -100))
	var hammer_gun = world.spawn_unit("R3S_HAMMER", "ally", center + Vector2(-115, -45))
	var hammer_leech = world.spawn_unit("R3S_HAMMER", "ally", center + Vector2(-115, 10))
	var drone = world.spawn_unit("R3S_DRONE", "ally", center + Vector2(-115, 65))
	var desol_spray = world.spawn_unit("R3S_DESOL", "ally", center + Vector2(-115, 120))
	var desol_blat = world.spawn_unit("R3S_DESOL", "ally", center + Vector2(-155, 165))
	var sickle = world.spawn_unit("R3S_SICKLE", "ally", center + Vector2(-190, -20))
	var v4 = world.spawn_unit("R3S_V4", "ally", center + Vector2(-245, 45))
	var bike_mortar = world.spawn_unit("R3S_BIKE", "ally", center + Vector2(-215, 105))
	var engineer = world.spawn_unit("R3S_ENG", "ally", center + Vector2(-90, 155))
	var cons_molo = world.spawn_unit("R3S_CONS", "ally", center + Vector2(-50, 155))
	var flak_mine = world.spawn_unit("R3S_FLAK", "ally", center + Vector2(140, 155))
	var nat = world.spawn_unit("R3S_NAT", "ally", center + Vector2(-190, 165))
	var twin = world.spawn_unit("R3S_TWIN", "ally", center + Vector2(-95, -145))
	var kirov = world.spawn_unit("R3S_KIROV", "ally", center + Vector2(-25, -45))
	var dread = world.spawn_unit("R3S_DREAD", "ally", center + Vector2(-260, -110))

	# Switch alt modes
	Ra3SovietTech.apply_mode(hammer_leech, true)
	Ra3SovietT1.set_mode(drone, true)
	Ra3SovietTech.apply_mode(desol_blat, true)
	Ra3SovietTech.apply_mode(bike_mortar, true)
	Ra3SovietT1.set_mode(cons_molo, true)
	Ra3SovietT1.set_mode(flak_mine, true)

	var shooters := [
		[troop, targets[0]], [ray, targets[1]], [hammer_gun, targets[1]], [hammer_leech, targets[2]],
		[drone, targets[3]], [desol_spray, targets[4]], [desol_blat, targets[5]],
		[sickle, targets[2]], [v4, targets[3]], [bike_mortar, targets[4]],
		[engineer, targets[5]], [cons_molo, targets[5]], [flak_mine, targets[5]], [nat, targets[5]],
		[twin, targets[0]], [kirov, targets[2]], [dread, targets[1]],
	]
	for pair in shooters:
		var u = pair[0]; var tgt = pair[1]
		u.max_hp = 50000.0; u.hp = 50000.0; u._cd_timer = 99.0
		var ang: float = u.global_position.direction_to(tgt.global_position).angle()
		u.hull_angle = ang; u.turret_angle = ang
		u.attack_target = tgt

	for _f in 3:
		await get_tree().physics_frame
		if st != null and st.ready_ok:
			st._sync_entities(0.016)

	# Fire all units & buildings simultaneously!
	if coil != null:
		coil.attack_target = targets[0]
		coil._fire()
	if sentry != null:
		sentry.attack_target = targets[1]
		sentry._fire()
	for pair in shooters:
		var u = pair[0]; var tgt = pair[1]
		if u == drone:
			Ra3SovietModes.hold(drone, tgt)
		elif u == nat:
			u.special.bomb_target = tgt
			u.special.bomb_delay = 3.0
		else:
			u._fire_shot(tgt, true)
	# Also trigger an impact blast sample (V4 & Magnetic Mine)
	Ra3SovietWeaponFx.play_fx(world, targets[3].global_position + Vector2(-20, -10), "FX_SOV_V4Explosion")
	Ra3SovietWeaponFx.play_fx(world, targets[5].global_position + Vector2(-10, 12), "FX_SOV_FlakTrooper_MagneticMineExplosion")

	for _s in 1:
		await get_tree().physics_frame
		if st != null and st.ready_ok:
			st._sync_entities(0.016)

	if is_gpu and st != null and st.ready_ok:
		st._overlay_2d.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw

		for sample in [[desol_spray, "FX_SQUIRT_01"], [desol_blat, "FX_GUNBLAST"]]:
			var shooter = sample[0]
			var bone: String = sample[1]
			var model = shooter._ra3_model
			_check(model.bone_indices.has(bone) and shooter._weapon_muzzle().is_equal_approx(model.bone_world(bone)), "Desolator projected muzzle " + bone)
			var explicit_pose: Transform3D = st.actor_muzzle_pose_3d(shooter.get_instance_id(), bone)
			_check(explicit_pose != Transform3D.IDENTITY and st.actor_muzzle_pose_3d(shooter.get_instance_id()).is_equal_approx(explicit_pose), "Desolator stage muzzle " + bone)
		_check(sentry != null and sentry._cnc4_model != null and sentry._cnc4_model.muzzle_bones.size() == 3, "Sentry three native mounts")
		for sample in [[engineer, "B_WEAPONA_FX"], [cons_molo, "RIGHTHAND"], [flak_mine, "B_WEAPONA_FX"], [sickle, "B_FX01"], [sickle, "B_FX02"], [sickle, "B_FX03"]]:
			var unit = sample[0]
			var mount: String = sample[1]
			var index := int(mount.right(1)) - 1 if unit == sickle else 0
			var profile := Ra3SovietWeaponFx.profile_for(unit, unit.weapon, index)
			_check(profile.get("muzzle_bone") == mount and unit._ra3_model.bone_indices.has(mount), unit.unit_id + " native mount " + mount)
		_check(engineer._ra3_model.bone_indices.has("BOAT_B_WEAPONA_FX"), "Engineer amphibious mount")
		var kinds := {}
		for rec in st.projectile_layer._nodes.values():
			var k: String = str(rec.get("kind", ""))
			kinds[k] = int(kinds.get(k, 0)) + 1
		var legacy_spheres := 0
		for sm in st._proj_proxies:
			if is_instance_valid(sm) and sm.visible:
				legacy_spheres += 1
		var beams := 0
		var muzzles := 0
		var streams := 0
		for fx in world.effects_root.get_children():
			if fx is TankBeam: beams += 1
			elif fx is TankMuzzle: muzzles += 1
			elif fx is Ra3SovietWeaponFx.Ra3SovietStreamFx:
				streams += 1
				_check(fx.current_origin().is_equal_approx(desol_spray._ra3_model.bone_world("FX_SQUIRT_01")), "Desolator stream tracks spray socket at draw time")
		print("RA3_SOVIET_WEAPON_FX kinds=", kinds, " legacy_spheres=", legacy_spheres,
			" beams=", beams, " muzzles=", muzzles, " streams=", streams,
			" ra3_fx_visuals=", st.feedback.ra3_fx_visuals)
		_check(legacy_spheres == 0, "zero legacy yellow spheres")
		_check(int(kinds.get("fallback", 0)) == 0, "zero fallback spheres across all R3S weapons")
		_check(beams >= 5, "retail lightning & LaserDraw beams active (coil/troop/ray/hammer/drone)")
		_check(streams >= 1, "retail Desolator StreamDraw active")
		_check(int(kinds.get("ra3_molotov", 0)) >= 1, "retail 3D SUMOLOTOV active")
		_check(int(kinds.get("ra3_sov_suantiStructurevehicle_missle".to_lower(), 0)) >= 1, "retail 3D V4 missile active")
		_check(int(kinds.get("ra3_sov_fxdesolatorblatprojectile", 0)) >= 1, "retail 3D Desolator blat projectile active")
		_check(int(kinds.get("ra3_sov_exsovmortar", 0)) >= 1, "retail 3D Mortarcycle mortar active")
		_check(st.feedback.ra3_fx_visuals >= 15, "all RA3 Soviet FX projected on 3D stage")

		var uargs := OS.get_cmdline_user_args()
		var cap_idx := uargs.find("--capture")
		if cap_idx >= 0 and cap_idx + 1 < uargs.size():
			var img := get_viewport().get_texture().get_image()
			if img != null:
				img.save_png(uargs[cap_idx + 1])
				print("CAPTURED ", uargs[cap_idx + 1])

		for fx in world.effects_root.get_children():
			if fx is Ra3SovietWeaponFx.Ra3SovietStreamFx:
				var profile := Ra3SovietWeaponFx.profile_for(desol_spray, desol_spray.weapon)
				_check(fx.duration == 1.0 and not profile.has("impact_fx"), "Spray lasts one second without a Blat explosion")
				desol_spray.hull_angle += PI * 0.5
				desol_spray._ra3_model.sync_pose(true)
				fx._process(0.001)
				_check(fx.start_pos.is_equal_approx(desol_spray._ra3_model.bone_world("FX_SQUIRT_01")), "Spray follows a 90 degree turn")
				await _check_stream_pixels(fx)
				Ra3SovietTech.apply_mode(desol_spray, true)
				fx._process(0.001)
				_check(fx.is_queued_for_deletion(), "Switching to Blat stops the old spray")
				break
	print("RA3_SOVIET_WEAPON_FX_GPU checks=%d failed=%d" % [_checks, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
