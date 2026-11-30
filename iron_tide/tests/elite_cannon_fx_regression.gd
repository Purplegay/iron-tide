extends "res://tests/base_recovery_regression.gd"

const CannonFx = preload("res://scripts/core/elite_cannon_fx.gd")

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		start(mode)
		var target: Unit = battle.spawn_unit("HTNK", "enemy", Vector2(1330, 1200))
		for id in ["MTNK", "HTNK", "APOC", "TNKD", "LTNK", "SCHP", "DEST", "CDEST"]:
			var tank: Unit = battle.spawn_unit(id, "ally", Vector2(1200, 1200))
			if id == "SCHP": tank._deployed = true
			for rank in [0, 1, 2]:
				tank._grant_veteran(rank, false)
				tank.attack_target = target
				var weapon := tank._active_weapon()
				check(CannonFx.accepts(id, rank, str(weapon.get("ra2_weapon_id", ""))) == (rank == 2), prefix + id + " rank gate " + str(rank), weapon.get("ra2_weapon_id", ""))
				for shot in range(int(weapon.get("burst", 1))):
					tank._burst_left = int(weapon.get("burst", 1)) - shot
					tank.turret_angle = 0.64
					tank.hull_angle = -1.12
					tank.aim_dir = Vector2.from_angle(tank.turret_angle)
					tank.rock_sideways(1.0)
					tank._rock_t *= 0.7
					var barrel := shot % 2 if id == "APOC" else -1
					var at := tank._weapon_muzzle(barrel)
					var fx_host: Node2D = battle.effects_root
					var holder := tank._pick_projectile_parent()
					var old_shots := holder.get_children()
					var old_fx := fx_host.get_children()
					tank._fire_shot(target, shot == 0)
					var shots := holder.get_children().filter(func(n): return n is Projectile and not old_shots.has(n))
					var fx := fx_host.get_children().filter(func(n): return n is CannonFx and not old_fx.has(n))
					var label := prefix + "%s rank %d shot %d " % [id, rank, shot]
					check(shots.size() == 1 and shots[0].global_position.distance_to(at) < 0.01, label + "stock shell at muzzle")
					check(fx.size() == int(rank == 2), label + "one overlay only at elite rank")
					if fx.size() == 1:
						check(fx[0].barrel_index == barrel and fx[0].global_position.distance_to(at) < 0.01, label + "overlay shares shell socket")
						if barrel >= 0:
							check(at.distance_to(tank._weapon_muzzle(1 - barrel)) > 1.0, label + "opposite barrel has a distinct unlit socket")
						fx[0]._process(CannonFx.LIFE)
						check(fx[0].is_queued_for_deletion(), label + "overlay expires")
					for node in shots: node.free()
					for node in fx_host.get_children():
						if not old_fx.has(node): node.free()
			var fx_root: Node2D = battle.effects_root
			if id == "TNKD":
				MetaProgress.owned_cosmetics.casemate_frame = true
				check(MetaProgress.set_cosmetic(id,"skin","casemate_frame"),prefix + "equip casemate")
				tank.refresh_house_color()
				check(tank.casemate_thruster != null and tank._ra2_tur.is_empty(),prefix + "casemate keeps fixed hull mount")
				check_extra_shot(tank,target,true,"casemate skin")
				MetaProgress.set_cosmetic(id,"skin","stock")
			if id == "SCHP":
				check(tank._elite_cannon_axis().normalized().dot(Iso.dir(Vector2.from_angle(tank.turret_angle)).normalized()) > 0.999, prefix + "deployed gun axis follows turret, not hull")
				MetaProgress.owned_cosmetics.obsidian_night_owl = true
				check(MetaProgress.set_cosmetic(id,"skin","obsidian_night_owl"),prefix + "equip night owl")
				tank.refresh_house_color()
				check(tank.night_skin != null,prefix + "night owl mount loaded")
				check_extra_shot(tank,target,true,"deployed night owl skin")
				tank._deployed = false
				check_extra_shot(tank,target,false,"undeployed chopper")
				MetaProgress.set_cosmetic(id,"skin","stock")
				continue
			if id in ["DEST", "CDEST"]:
				for hull in (["DEST", "DESTWO"] if id == "DEST" else ["CDEST"]):
					tank._ra2 = RA2Art.art(hull)
					tank._rock_t = 0.0
					check(not tank._ra2.is_empty(),prefix + hull + " hull loaded")
					tank.hull_angle = RA2Art.art_dir(Vector2.RIGHT).angle()
					tank.turret_angle = RA2Art.art_dir(Vector2.LEFT).angle()
					var hit := Iso.dir(tank._weapon_muzzle() - tank.global_position)
					var axis := tank._elite_cannon_axis()
					var flh := Vector2(280,120) if id == "DEST" else Vector2(285,130)
					var expected := axis * (flh.x * Ra2Damage.PX_PER_CELL / 256.0) + Vector2.UP * (flh.y * tank.flight.HEIGHT_PIXEL + tank._visual_lift())
					check(hit.distance_to(expected) < 0.01 and axis.x > 0.9,prefix + hull + " forward FLH follows hull not turret",[str(hit),str(expected),str(axis),tank._ra2_tur.get("key","")])
					check_extra_shot(tank,target,true,hull + " 155mm")
				if id == "DEST":
					var submarine: Unit = battle.spawn_unit("SUB","enemy",Vector2(1340,1200))
					tank.attack_target = submarine
					check(not tank._try_fire_ready(),prefix + "destroyer never uses its main gun on submarine")
			var art := tank._ra2 if id in ["TNKD","DEST","CDEST"] else tank._ra2_tur
			var facings := int(art.get("facings", 0))
			var angles := {}
			for facing in facings:
				# Aim at the exact projected axis of each frame, as in the VXL export.
				var az := PI * 0.25 - facing * TAU / facings
				var axis := Vector2(-sin(az), 0.5 * cos(az))
				var heading := RA2Art.art_dir(axis).angle()
				if id in ["TNKD","DEST","CDEST"]: tank.hull_angle = heading
				else: tank.turret_angle = heading
				angles[tank._sprite_facing(art, heading)] = true
				var barrel := facing % 2 if id == "APOC" else -1
				tank._spawn_elite_cannon_fx(tank._weapon_muzzle(barrel), barrel)
				var latest := fx_root.get_child(-1)
				check(latest is CannonFx and latest.axis.dot(tank.rocking_pose().basis_xform(axis).normalized()) > 0.999, prefix + id + " outward barrel axis " + str(facing))
				if latest is CannonFx: latest.free()
			check(angles.size() == 32, prefix + id + " covers all 32 rendered facings")
			if id == "APOC":
				var air: Unit = battle.spawn_unit("ZEP", "enemy", Vector2(1370, 1200))
				tank.attack_target = air
				var aa := tank._active_weapon()
				check(aa.get("ra2_aa", false), prefix + "elite apocalypse selects real air weapon", aa.get("name", ""))
				tank._fire_shot(air)
				check(not battle.effects_root.get_children().any(func(n): return n is CannonFx), prefix + "no cannon overlay on anti-air shot")
				tank.attack_target = null
				tank._fire_shot(null)
				check(not battle.effects_root.get_children().any(func(n): return n is CannonFx), prefix + "no overlay without a target")
		if mode == MatchRules.EXTENDED: check_ra3_mounts(target)
		await finish()
	FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE).store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	get_tree().quit(0 if failed == 0 else 1)

func check_ra3_mounts(target: Unit) -> void:
	var host: Node2D = battle.effects_root
	var holder: Node2D = battle.projectiles_root
	const Gunship = preload("res://scripts/units/ra3_gunship_mounts.gd")
	for id in ["R3FUTURE", "R3HARBINGER"]:
		var actor: Unit = battle.spawn_unit(id,"ally",Vector2(1200,1200))
		if actor._ra3_model == null and DisplayServer.get_name() == "headless":
			# Load the real model into the test tree only; stock headless skips it.
			var rig = load("res://scripts/units/ra3_expansion_model.gd").new()
			rig.actor = actor
			actor.add_child(rig)
			rig._build()
			actor._ra3_model = rig
		check(actor._ra3_model != null,prefix + id + " bone model loaded")
		var cannon_origins: Array[Vector2] = []
		for rank in [2,3]:
			actor._grant_veteran(rank,false)
			for mount: String in (["left","right"] if id == "R3FUTURE" else ["side","rear","front"]):
				var old_fx := host.get_children()
				var old_shots := holder.get_children()
				if id == "R3FUTURE": Ra3Expansion.shoot(actor,target)
				else:
					actor.special.ra3_gun_mode = mount == "front"
					Gunship.fire(actor,target,mount)
				var fx := host.get_children().filter(func(n):return n is CannonFx and not old_fx.has(n))
				var shots := holder.get_children().filter(func(n):return n is Projectile and not old_shots.has(n))
				var label: String = prefix + str(id) + " " + mount + " rank " + str(rank)
				check(shots.size() == 1 and fx.size() == int(rank == 3 and mount != "front"),label + " correct emission")
				if shots.size() == 1 and fx.size() == 1:
					var barrel: int = int(actor.special.ra3_barrel) % 2
					var bone := "FX_LASER0" + str(barrel + 1) if id == "R3FUTURE" else ("FXGUN_FR" if mount == "side" else "FXGUN_BR")
					var socket: Vector2 = actor._ra3_model.bone_world(bone)
					check(actor._ra3_model.bone_indices.has(bone) and fx[0].global_position.distance_to(socket) < 0.01 and shots[0].global_position.distance_to(socket) < 0.01 and fx[0].barrel_index == barrel,label + " shot and overlay share named bone")
					cannon_origins.append(socket)
				for n in fx: n.free()
				for n in shots: n.free()
		check(cannon_origins.size() == 2 and cannon_origins[0].distance_to(cannon_origins[1]) > 1.0,prefix + str(id) + " two distinct cannon sockets")

func check_extra_shot(tank: Unit, target: Unit, expected: bool, label: String) -> void:
	var host: Node2D = battle.effects_root
	var before := host.get_children()
	var origin := tank._weapon_muzzle()
	tank._fire_shot(target)
	var fx := host.get_children().filter(func(n): return n is CannonFx and not before.has(n))
	check(fx.size() == int(expected),prefix + label + " overlay count")
	if fx.size() == 1:
		check(fx[0].global_position.distance_to(origin) < 0.01,prefix + label + " overlay uses the active muzzle")
	for n in host.get_children():
		if not before.has(n): n.free()
