class_name Cnc4GdiFx
extends "res://scripts/render/native_fx.gd"
## Adapted from native C&C4 Tiberian Twilight weapon VFX, projectiles & state-machine driver:
## - EA Shaders/Laser.fx: FXGDILaser x FXEnergyBeam + FXGDILaser_Secondary x FXRailDistort02 (GDIVehicleAE.xml)
##   and FXObeliskLaser x FXLaserOverlay (GDIStructureD.xml)
## - Native C&C4 projectile textures (zero procedural draw_line fakes!):
##   * FXGDICannon / FXGDICannon_Veteran (GDICannonProjectiles.xml: Trooper, Hunter, Guardian, Crawlers)
##   * FXMissileStreak (GDIMissileMedium_TrailThin) + FXSmoke4x (GDIMissileMedium_Trail) + FXFireScroll (Orca & Missile Turret)
## - Native flipbooks & muzzle flashes: FXGDICannonFlash, FXPropaneBlast_6x6_02, FXFlamesOrange_6x6, FXArtilleryBlast02_6x6

const Attack = preload("res://scripts/units/cnc4_attack_profiles.gd")

static func attack_profile(actor, weapon: Dictionary) -> Dictionary:
	if not is_instance_valid(actor):
		return {}
	var id := ""
	if actor is Unit:
		id = actor.unit_id
	elif actor is Building:
		id = actor.building_id
	var key := str(weapon.get("name", ""))
	const aliases := {
		"GDIHunterCannon": "GDIVehicleVPrimary", "GDIZoneTrooperCannon": "GDIInfantryRCannon",
		"GDIOrcaRockets": "GDIAircraftARocketWeapon", "GDIGuardianCannon": "GDIStructureCWeapon",
		"GDIStructureCWeapon_Upgraded": "GDIStructureCWeapon", "GDIMissileTurret": "GDIStructureDRocketPacks",
		"GDIVehicleAShotgunMGUpgraded": "GDIVehicleAShotgunMG", "GDIVehicleABMachineGun_CrateUpgrade": "GDIVehicleABMachineGun",
		"GDIVehicleLSweepWeapon": "GDIVehicleLCannonWeapon", "GDIStructureFRocketBarrage": "GDIStructureFRocketPacks",
		"GDIAircraftPAntiRocketLaser1": "GDIAircraftPMainLaser"
	}
	return Attack.WEAPONS.get(id + "/" + str(aliases.get(key, key)), {})

static func visual_bone(actor, barrel: int, current: String) -> String:
	if not actor is Unit or actor._ra3_model == null:
		return current
	var choices: Array = BONES.get(actor.unit_id, [])
	if choices.is_empty():
		return current
	var bone: String = choices[maxi(0, barrel) % choices.size()]
	return bone if actor._ra3_model.bone_indices.has(bone) else current

const BONES := {
	"C4GDI_ENGINEER": ["FXHEALINGBONE"], "C4GDI_DOZER": ["FXHEALINGBONE"],
	"C4GDI_SPANNER": ["GAO_CLAW"], "C4GDI_ARCHANGEL": ["FXBEAM03", "FXBEAM02", "FXBEAM01"],
	"C4GDI_SHEPPARD": ["BARREL"], "C4GDI_SPARTAN": ["MUZZLEFX"],
	"C4GDI_ENFORCER": ["FX_WEAPON_01", "FX_WEAPON_02"], "C4GDI_DEFENDER": ["FX_WEAPON_01", "FX_WEAPON_02"],
	"C4GDI_RAIDER": ["FX_WEAPON_01"], "C4GDI_CAPTAIN": ["FX_WEAPON_01"],
	"C4GDI_RHINO": ["GAG_MIRROR17"], "C4GDI_JUGGERNAUT": ["FXMUZZLE01", "FXMUZZLE02", "FXMUZZLE03"],
	"C4GDI_HURRICANE": ["FX_WEAPON01", "FX_WEAPON02"], "C4GDI_PALADIN": ["FXWEAPON01"],
	"C4GDI_HAMMERHEAD": ["GAQ_WEAPONFX"], "C4GDI_FIREHAWK": ["FXBEAM01"],
	"C4GDI_CONDUCTOR": ["GVJ_PITCH02"]
}

static func flight_kind(profile: Dictionary, fallback: String) -> String:
	match profile.get("model", ""):
		"FXGDIArtilleryProjectile": return "artillery_shell"
		"GDI_CondorBomb": return "condor_bomb"
		"GDIRocketMedium": return "crawler_rocket" if fallback == "artillery_cannon" else fallback
		"FXSonicProjectile": return "sonic_heavy" if fallback == "artillery_cannon" else fallback
	if profile.get("id") == "C4GDI_RAIDER":
		return "raider_beam"
	return fallback

static func _target_group(target) -> String:
	if is_instance_valid(target):
		if target is Building:
			return "FactionStructure"
		if target is Unit and target.data.get("role") == "infantry":
			return "Infantry"
	return "Vehicle"

# Keep XML world sizes in the same coordinate system as the source model.
# Projected sprites get the camera transform once in Ra3StageFeedback.
static func _particles(layer: Cnc4FxLayer, names: Array, pos: Vector2, scale: float, dir := Vector2.ZERO, lift := 0.0) -> bool:
	var emitted := false
	for key in names:
		var spec: Dictionary = Attack.PARTICLES[key]
		if key.contains("_Threads") or key.contains("_Core"):
			continue
		var tex := _tex(spec.texture)
		if tex == null or spec.shader.contains("distort") or spec.texture in ["FXSphereNRM", "FXNRMStar"]:
			continue
		var cone: bool = spec.shader.contains("perpendicular") and not dir.is_zero_approx()
		var smoke: bool = spec.texture.contains("Smoke") or spec.texture.contains("Cloud") or spec.shader.contains("alpha")
		var size := clampf(spec.size * scale, 1.5, 80.0 if dir.is_zero_approx() else 36.0)
		var vel := Vector2(0, -8) if smoke else Vector2.ZERO
		var count := clampi(int(spec.burst), 1, 5) if size <= 4.0 else 1
		for i in count:
			var fx := Cnc4FlipSprite.new()
			fx.curves = spec
			fx.growth = clampf(spec.growth * scale, -size / maxf(1.0, spec.life), 3.0)
			fx.damping = clampf(spec.damping, 0.0, 1.0)
			var offset := dir * size * 0.42 if cone else Vector2.ZERO
			if count > 1:
				vel = Vector2.from_angle(i * TAU / count + dir.angle()) * 32.0
			fx.setup(tex, pos + offset, size, size, maxf(0.055, spec.life / 30.0), Color.WHITE, not smoke or spec.texture == "FXCloudCR01", clampf(spec.boost, 1.0, 2.2), int(spec.cols), ceili(float(spec.frames)/spec.cols), _iso_angle(dir) + PI if cone else 0.0, vel, lift)
			layer.attach_fx(fx)
			emitted = true
	return emitted

static func _profile_fire(layer: Cnc4FxLayer, profile: Dictionary, muzzle: Vector2, end: Vector2, target, elite: bool, actor_id: int, bone: String, barrel: int, crate := false, is_miss := false) -> bool:
	if profile.is_empty():
		return false
	if profile.model == "GDI_CondorBomb":
		return true
	var dir := muzzle.direction_to(end)
	var actor = instance_from_id(actor_id) if actor_id else null
	var elevated := is_instance_valid(target) and Effects.hit_lift(target) > 0.0 and end.is_equal_approx(Effects.hit_position(target))
	if elevated and is_instance_valid(actor) and Ra3World3DStage.stage_active_for_actor(actor):
		end = target.global_position
	var names: Array = profile.veteran if elite and not profile.veteran.is_empty() else profile.muzzle
	if profile.has("storm_muzzle") and is_instance_valid(actor) and actor.weapon.get("cnc4_storm", false):
		names = profile.storm_muzzle
	var first := layer.get_child_count()
	var emitted := _particles(layer, names, muzzle, profile.scale, dir)
	_anchor_muzzle_sprites(layer, first, actor_id, bone, barrel, muzzle, _iso_angle(dir), dir)
	var gravity_up := false
	if profile.id == "C4GDI_THUNDERHEAD" and is_instance_valid(actor) and actor is Unit:
		gravity_up = Cnc4Progression.Commander.has_upgrade(actor._battle_world(), actor.side, "Upgrade_GDIVehicleAKGravityLaser")
	var emp_focus: bool = profile.id == "C4GDI_FOCUS" and is_instance_valid(actor) and bool(actor.weapon.get("cnc4_emp_beam", false))
	for beam in profile.beams:
		var tex := str(beam[0])
		var tex2 := str(beam[1])
		var bwidth := float(beam[2])
		if gravity_up and tex == "FXGDILaser":
			tex = "FXGravityLaser"
			tex2 = "FXRailDistort02"
			bwidth = 28.0
		elif profile.id == "C4GDI_STRIKER" and elite and tex == "FXGDILaser":
			tex = "FXObeliskLaser"
			tex2 = "FXLaserOverlay"
		elif profile.id == "C4GDI_FOCUS" and elite and tex == "FXGDILaser":
			tex = "FXObeliskLaserHeroic"
			tex2 = "FXLaserOverlay"
		elif elite:
			tex = tex.replace("FXGDILaser", "FXGDILaser_Veteran")
		var secondary := tex.ends_with("_Secondary")
		if profile.category == "refractor_laser" and not elite and secondary != crate:
			continue
		var beam_tint := Color(0.55, 0.90, 1.0, 1.0) if emp_focus else Color.WHITE
		var ray := layer.spawn_laser(tex, tex2, muzzle, end, bwidth * profile.scale / LASER_WIDTH_SCALE, 0.75 if profile.category == "refractor_laser" else 0.30, beam_tint, 3.0 if secondary else 0.8, 1.0 if secondary else 0.24, 0.75 if secondary else 0.0, 0.0 if secondary else -1.6, 1.45)
		_anchor_laser(ray, actor_id, bone, barrel, target)
		emitted = emitted or ray != null
		# EA GDIStructureG.xml: Focus Beam fires dual convergent beams (ForcedBarrel 0 & 1)
		if profile.id == "C4GDI_FOCUS":
			var side_off := dir.orthogonal() * 8.0
			var muzzle2 := muzzle + side_off
			if is_instance_valid(actor) and actor is Building and actor._cnc4_model != null and actor._cnc4_model.muzzle_bones.size() >= 2:
				var mb2: Vector2 = actor._cnc4_model.muzzle_world_at(1)
				if mb2.is_finite() and mb2.distance_to(muzzle) > 2.0:
					muzzle2 = mb2
			var ray2 := layer.spawn_laser(tex, tex2, muzzle2, end, bwidth * profile.scale / LASER_WIDTH_SCALE, 0.30, beam_tint, 0.8, 0.24, 0.0, -1.6, 1.45)
			_anchor_laser(ray2, actor_id, bone, 1, target)
	if not profile.beams.is_empty() and not is_miss and (profile.id != "C4GDI_TITAN" or bone != "FXWEAPON02"):
		var lift := -Effects.hit_lift(target) if elevated and end.is_equal_approx(target.global_position) else 0.0
		if not _particles(layer, profile[_target_group(target)], end, profile.scale, Vector2.ZERO, lift):
			_spawn_blue_sparks(layer, end, -dir, 4)
		if emp_focus:
			spawn_emp_burst(end, 40.0)
		elif profile.id == "C4GDI_CAPTAIN":
			spawn_mini_ion_strike(end)
	return emitted

# ------------------------------------------------------------------ 蓄力 / 移动 / 导弹尾烟状态机挂钩

## GDIVehicleAE.xml PREATTACK_A: 泰坦开火前在 fxweapon01 炮口生成原版三层蓄力粒子
static func tick_titan_chargeup(unit, muzzle: Vector2, delta: float) -> void:
	var layer := _layer()
	if layer == null:
		return
	var acc := float(unit.special.get("_cnc4_charge_acc", 0.0)) + delta
	if acc < 0.14:
		unit.special["_cnc4_charge_acc"] = acc
		return
	unit.special["_cnc4_charge_acc"] = 0.0
	layer.spawn_sprite("FXLenzFlare01", muzzle, 28.0, 14.0, 0.22, Color(0.45, 0.85, 1.0, 0.92), true, 1.4)
	layer.spawn_sprite("FXLenzFlare03", muzzle, 36.0, 8.0, 0.26, Color(0.65, 0.92, 1.0, 0.95), true, 1.45)
	for i in 2:
		var ang := randf() * TAU
		var vel := Vector2.from_angle(ang) * randf_range(26.0, 56.0)
		layer.spawn_sprite("FXEmbersLight_Blue", muzzle + Vector2.from_angle(ang) * 8.0, 12.0, 4.0, 0.24, Color(0.6, 0.9, 1.0, 0.95), true, 1.55, 1, 1, _iso_angle(vel), -vel)

## GDIVehicleV.xml / GDIVehicleD.xml MOVING: 轮式/履带/冲刺移动扬尘 GDIWheelDustLight / GDIWheelDustHeavy
static func tick_wheel_dust(unit, delta: float, heavy := false) -> void:
	var layer := _layer()
	if layer == null:
		return
	var acc := float(unit.special.get("_cnc4_dust_acc", 0.0)) + delta
	var interval := 0.18 if heavy else 0.22
	if acc < interval:
		unit.special["_cnc4_dust_acc"] = acc
		return
	unit.special["_cnc4_dust_acc"] = 0.0
	var fwd := Vector2.from_angle(float(unit.hull_angle))
	var back := -fwd * (float(unit.radius) * 0.7)
	var upos: Vector2 = unit.global_position
	if heavy:
		var side := fwd.orthogonal() * (float(unit.radius) * 0.42)
		for s in [-1.0, 1.0]:
			var p: Vector2 = upos + back + side * s
			layer.spawn_sprite("FXArtilleryBlast_4x4", p, 18.0, 44.0, 0.56, Color(0.76, 0.70, 0.58, 0.48), false, 1.0, 4, 4, randf() * TAU, back * 0.30, 4.0)
	else:
		layer.spawn_xml_sprite(Cnc4Progression.Commander.rules().particles["GDIWheelDustLight"], upos + back, 0.0, back * 0.35)

## EA GDIAircraft* / GDICrawlerC / GDIVehicleAK / GDIVehicleAJ: 空军与悬停单位引擎尾焰与地面下洗尘
static func tick_hover_and_thruster_fx(actor, delta: float, exhaust_world_pts: Array = [], is_heavy_hover := false, is_moving := false) -> void:
	var layer := _layer()
	if layer == null or not is_instance_valid(actor):
		return
	var acc := float(actor.special.get("_cnc4_hover_acc", 0.0)) + delta
	var interval := 0.14 if is_moving else 0.22
	if acc < interval:
		actor.special["_cnc4_hover_acc"] = acc
		return
	actor.special["_cnc4_hover_acc"] = 0.0
	var upos: Vector2 = actor.global_position
	var lift := -float(actor._visual_lift()) if (actor is Unit and actor.is_air) else 0.0
	var flame_col := Color(0.45, 0.86, 1.0, 0.78) if is_heavy_hover else Color(1.0, 0.76, 0.38, 0.75)
	var flame_tex := "FXFlamesBlue_6x6" if is_heavy_hover else "FXFlamesOrange_6x6"
	var flame_sz := 20.0 if is_heavy_hover else 13.0
	if not exhaust_world_pts.is_empty():
		var back_v := -Vector2.from_angle(float(actor.hull_angle)) * (34.0 if is_moving else 14.0) if actor is Unit else Vector2.ZERO
		for pt in exhaust_world_pts:
			layer.spawn_sprite(flame_tex, pt, flame_sz * 0.75, flame_sz * 1.15, 0.20, flame_col, true, 1.35, 6, 6, randf() * TAU, back_v, lift)
	# 地面悬停下洗尘土 (GDIHoverDust_* / OrcaDustDesert)
	if randf() < (0.72 if is_heavy_hover else 0.50):
		var rad := maxf(16.0, float(actor.radius)) * (0.95 if is_heavy_hover else 0.65)
		var ang := randf() * TAU
		var d := Vector2.from_angle(ang)
		var dp := upos + d * randf_range(rad * 0.25, rad * 0.75)
		var s0 := 18.0 if is_heavy_hover else 11.0
		var s1 := 46.0 if is_heavy_hover else 28.0
		layer.spawn_sprite("FXArtilleryBlast_4x4", dp, s0, s1, 0.48, Color(0.75, 0.70, 0.60, 0.36), false, 1.0, 4, 4, randf() * TAU, d * (36.0 if is_heavy_hover else 22.0), 4.0)

## EA GDIVehicleL / GDIVehicleG MOVING FXEvent: 重型步行机甲脚步震尘与碎岩
static func tick_walker_footsteps(unit, delta: float) -> void:
	var layer := _layer()
	if layer == null or not is_instance_valid(unit):
		return
	var acc := float(unit.special.get("_cnc4_step_acc", 0.0)) + delta
	if acc < 0.42:
		unit.special["_cnc4_step_acc"] = acc
		return
	unit.special["_cnc4_step_acc"] = 0.0
	var side_sign := -1.0 if bool(unit.special.get("_cnc4_step_lr", false)) else 1.0
	unit.special["_cnc4_step_lr"] = not bool(unit.special.get("_cnc4_step_lr", false))
	var fwd := Vector2.from_angle(float(unit.hull_angle))
	var foot: Vector2 = unit.global_position + fwd.orthogonal() * (float(unit.radius) * 0.48 * side_sign)
	var heavy: bool = unit.unit_id == "C4GDI_MASTODON"
	var sc := 1.25 if heavy else 0.95
	layer.spawn_sprite("FXArtilleryBlast_4x4", foot, 18.0 * sc, 44.0 * sc, 0.52, Color(0.76, 0.70, 0.58, 0.50), false, 1.0, 4, 4, randf() * TAU, Vector2.ZERO, 4.0)
	layer.spawn_sprite("FXDirtClumps", foot, 12.0 * sc, 24.0 * sc, 0.42, Color(0.65, 0.58, 0.46, 0.68), false, 1.0, 1, 1, randf() * TAU, Vector2(randf_range(-20, 20), -26.0), 2.0)

## EA GDIStructureJ.xml: 离子炮控制中心建筑本体充能/就绪旋转蓝辉与中心能量脉冲
static func tick_ion_cannon_building_fx(building, delta: float) -> void:
	var layer := _layer()
	if layer == null or not is_instance_valid(building) or building.battle == null:
		return
	var cd := Cnc4PlayerPowers.cooldown_left(building.battle, building.side, Cnc4PlayerPowers.ION_SPEC.id)
	var ready := cd <= 0.05
	var acc := float(building.special.get("_cnc4_ion_bld_acc", 0.0)) + delta
	var interval := 0.24 if ready else 0.48
	if acc < interval:
		building.special["_cnc4_ion_bld_acc"] = acc
		return
	building.special["_cnc4_ion_bld_acc"] = 0.0
	var pos: Vector2 = building.global_position
	var phase := float(Time.get_ticks_msec()) * 0.0028
	var ring_r := float(building.radius) * 0.55
	var bpt := pos + Vector2.from_angle(phase) * ring_r
	layer.spawn_sprite("FXLenzFlare01", bpt, 24.0 if ready else 16.0, 8.0, 0.30, Color(0.38, 0.88, 1.0, 0.90 if ready else 0.58), true, 1.50, 1, 1, 0.0, Vector2.ZERO, -26.0)
	if ready:
		layer.spawn_sprite("FXLenzFlare03", pos, 44.0, 16.0, 0.34, Color(0.55, 0.96, 1.0, 0.92), true, 1.65, 1, 1, 0.0, Vector2.ZERO, -34.0)
		_spawn_blue_sparks(layer, pos, Vector2.UP, 2)

## GDIMissileMedium_Trail / GDISonicMed_Trail: 导弹尾烟与声波弹蓝焰尾迹
static func tick_projectile_trail(proj, delta: float) -> void:
	var fx_kind := str(proj.cnc4_fx)
	var is_rocket := fx_kind in ["missile_turret", "orca_rocket", "crawler_rocket", "commando_rocket"]
	var is_sonic := fx_kind in ["sonic_blast", "sonic_heavy"]
	if not is_rocket and not is_sonic and fx_kind != "artillery_shell":
		return
	var layer := _layer()
	if layer == null:
		return
	var interval := 0.040 if is_sonic else 0.045
	var acc := float(proj.splinters.get("_cnc4_trail_acc", 0.0)) + delta
	if acc < interval:
		proj.splinters["_cnc4_trail_acc"] = acc
		return
	proj.splinters["_cnc4_trail_acc"] = 0.0
	var pos: Vector2 = proj.global_position
	var lift: float = -proj.presentation_lift(1.0)
	var profile: Dictionary = proj.cnc4_visual
	if not profile.is_empty():
		_particles(layer, profile.trail, pos, profile.scale, Vector2.ZERO, lift)
		return
	if is_sonic:
		# EA GDISonicSmall_Trail / GDISonicMed_Trail (FXFlamesBlue_6x6 cobalt-blue / Veteran FXFlamesOrange_6x6 magenta)
		var elite := bool(proj.splinters.get("cnc4_elite", false))
		var sc := 1.28 if fx_kind == "sonic_heavy" else 0.92
		var t_tex := "FXFlamesOrange_6x6" if elite else "FXFlamesBlue_6x6"
		var t_col := Color(0.98, 0.28, 1.0, 0.72) if elite else Color(0.44, 0.76, 1.0, 0.72)
		layer.spawn_sprite(t_tex, pos, 14.0 * sc, 28.0 * sc, 0.28, t_col, true, 1.40, 6, 6, randf() * TAU, Vector2.ZERO, lift)
		return
	layer.spawn_xml_sprite(Cnc4Progression.Commander.rules().particles["GDIMissileMedium_Trail"],pos,lift,Vector2.ZERO)

# ------------------------------------------------------------------ 爬行者轨道空降、展开施工尘土 & 战地维修光环

static func spawn_crawler_drop_pod(pos: Vector2, crawler_class: String = "offense", beam_only := false, world_angle := PI * 0.5) -> void:
	var layer := _layer()
	if layer == null:
		return
	var tint := Color(0.72, 0.90, 1.0, 1.0)
	if crawler_class == "defense":
		tint = Color(1.0, 0.82, 0.45, 1.0)
	elif crawler_class == "support":
		tint = Color(0.55, 0.98, 0.80, 1.0)
	var sky_offset := RA2Art.art_dir(Vector2(0.0, -460.0))
	var b1 := layer.spawn_laser("FXGDILaser", "FXEnergyBeam", pos + sky_offset, pos, 26.0, 0.58, tint, 0.8, 0.22, 0.0, -2.4, 1.45, pos, pos)
	if b1 != null:
		b1.sky_lift = 42.0
	# Subtle orbital landing beacon + thin targeting beam (visual spotlight belongs to the true 3D DropPod)
	var b2 := layer.spawn_laser("FXGDILaser_Secondary", "FXRailDistort02", pos + sky_offset, pos, 5.0, 0.72, Color(tint.r, tint.g, tint.b, 0.55), 1.8, 0.8, 0.75, 0.0, 1.15, pos, pos)
	if b2 != null:
		b2.sky_lift = 42.0
	layer.spawn_sprite("FXLenzFlare03", pos, 28.0, 74.0, 0.78, Color(tint.r, tint.g, tint.b, 0.72), true, 1.25, 1, 1, 0.0, Vector2.ZERO, 6.0)
	if DisplayServer.get_name() != "headless":
		var pod := Cnc4DropPod3D.new()
		if pod.setup(pos, crawler_class, Color(0.94, 0.71, 0.16, 1.0), world_angle):
			pod.add_to_group("cnc4_droppods_3d")
			layer.attach_fx(pod)
	if not beam_only:
		spawn_crawler_land_fx(pos, crawler_class)

## EA GDIDropPod_Landing_* / GDICrawlerC_DeployDust: 爬行者触地瞬间脚底外扩烟尘冲击波（不糊住机身，完整展现后续 UT1 展墙升塔）
static func spawn_crawler_land_fx(pos: Vector2, crawler_class: String = "offense") -> void:
	var layer := _layer()
	if layer == null:
		return
	var tint := Color(0.68, 0.90, 1.0, 1.0)
	if crawler_class == "defense":
		tint = Color(1.0, 0.84, 0.48, 1.0)
	elif crawler_class == "support":
		tint = Color(0.55, 0.98, 0.80, 1.0)
	# 脚底四向外扩尘土团，留出中心清晰呈现爬行者本体变形
	for i in 6:
		var ang := TAU * float(i) / 6.0 + randf_range(-0.18, 0.18)
		var dir := Vector2.from_angle(ang)
		var p := pos + dir * randf_range(34.0, 54.0)
		layer.spawn_sprite("FXArtilleryBlast_4x4", p, 24.0, 56.0, 0.65, Color(0.76, 0.70, 0.58, 0.52), false, 1.0, 4, 4, randf() * TAU, dir * 58.0, 6.0)
	layer.spawn_sprite("FXFlamesOrange_6x6", pos, 34.0, 62.0, 0.34, Color(1.0, 0.88, 0.62, 0.72), true, 1.35, 6, 6, 0.0, Vector2.ZERO, 8.0)
	layer.spawn_sprite("FXLenzFlare01", pos, 76.0, 22.0, 0.36, tint, true, 1.55, 1, 1, 0.0, Vector2.ZERO, 4.0)
	spawn_repair_pulse(pos, 115.0, Color(tint.r, tint.g, tint.b, 0.72))
	_spawn_blue_sparks(layer, pos, Vector2.UP, 6)

## EA GDICrawlerB_DrillDust / GDICrawlerB_UnpackDust / GDIStructure Con_Small: 展开、收起或施工拔地期间的脚底持续尘土与焊花
static func tick_crawler_build_fx(actor, pos: Vector2, radius: float, delta: float) -> void:
	var layer := _layer()
	if layer == null:
		return
	var acc := float(actor.special.get("_cnc4_build_fx_acc", 0.0)) + delta
	if acc < 0.34:
		actor.special["_cnc4_build_fx_acc"] = acc
		return
	actor.special["_cnc4_build_fx_acc"] = 0.0
	var bay_off := Vector2(randf_range(-radius * 0.28, radius * 0.28), randf_range(-radius * 0.16, radius * 0.22))
	var sp := pos + bay_off
	layer.spawn_sprite("FXLenzFlare01", sp, 26.0, 8.0, 0.28, Color(0.45, 0.88, 1.0, 0.85), true, 1.45, 1, 1, 0.0, Vector2.ZERO, -16.0)
	for i in 2:
		var ang := randf() * TAU
		var vel := Vector2.from_angle(ang) * randf_range(24.0, 52.0) + Vector2(0, -24.0)
		layer.spawn_sprite("FXEmbersLight_Blue", sp, 9.0, 3.0, 0.26, Color(0.58, 0.92, 1.0, 0.95), true, 1.55, 1, 1, _iso_angle(vel), vel, -14.0)

## 通用锚定/轨道 C&C4 光束（兼容旧 5 参签名，新增自定义贴图、3D 骨骼锚定、目标高度与高空 sky_lift）
static func spawn_laser(from_pos: Vector2, to_pos: Vector2, tint: Color, width: float = 6.0, duration: float = 0.35, tex1 := "FXGDILaser", tex2 := "FXEnergyBeam", anchor_actor = null, anchor_bone := "", anchor_barrel := -1, target = null, sky_lift := 0.0, target_lift_override := -1.0) -> Cnc4LaserNode:
	var layer := _layer()
	if not is_instance_valid(layer):
		return null
	var sight_a := to_pos if sky_lift > 0.0 else from_pos
	var sight_b := to_pos
	var beam := layer.spawn_laser(tex1, tex2, from_pos, to_pos, width, duration, tint, 0.8, 0.25, 0.0, -1.6, 1.45, sight_a, sight_b)
	if beam == null:
		return null
	if sky_lift > 0.0:
		beam.sky_lift = sky_lift
	if is_instance_valid(anchor_actor):
		var aid: int = anchor_actor.get_instance_id()
		var resolved := visual_bone(anchor_actor, anchor_barrel, anchor_bone) if anchor_actor is Unit else anchor_bone
		_anchor_laser(beam, aid, resolved, anchor_barrel, target)
	elif is_instance_valid(target):
		_anchor_laser(beam, 0, "", -1, target)
	if target_lift_override >= 0.0:
		beam.target_lift = target_lift_override
	return beam

## EA GDIStructureJProps.xml: 离子炮 2.4s 聚焦期 6 束旋转合拢副光束（sky_lift 严格垂直垂落）
static func tick_ion_cannon_converge(strike: Dictionary, delta: float) -> void:
	var layer := _layer()
	if layer == null:
		return
	var acc := float(strike.get("_fx_acc", 0.0)) + delta
	if acc < 0.22:
		strike["_fx_acc"] = acc
		return
	strike["_fx_acc"] = 0.0
	var pos: Vector2 = Cnc4PlayerPowers._v2(strike.get("pos", Vector2.ZERO))
	var rad := float(strike.get("radius", 240.0))
	var frac := clampf(float(strike.get("left", 1.0)) / maxf(0.1, float(strike.get("total", 2.4))), 0.0, 1.0)
	var cur_r := maxf(8.0, rad * 0.72 * frac)
	var spin := (1.0 - frac) * TAU * 1.4
	var sky_off := RA2Art.art_dir(Vector2(0.0, -520.0))
	for i in 6:
		var ang := spin + TAU * float(i) / 6.0
		var pt := pos + Vector2.from_angle(ang) * cur_r
		var b := layer.spawn_laser("FXGDILaser", "FXEnergyBeam", pt + sky_off, pt, 8.0, 0.26, Color(0.45, 0.90, 1.0, 0.85), 0.9, 0.24, 0.0, -2.2, 1.50, pt, pt)
		if b != null:
			b.sky_lift = 44.0
		layer.spawn_sprite("FXLenzFlare01", pt, 24.0, 8.0, 0.22, Color(0.50, 0.94, 1.0, 0.90), true, 1.55)

## EA GDIStructureJProps.xml: 轨道离子炮毁灭打击（垂直主光柱 + 能量芯 + 6 束合拢副柱 + 多层蓝白柱状核爆）
static func spawn_ion_cannon_strike(pos: Vector2, radius := 240.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	var sky_off := RA2Art.art_dir(Vector2(0.0, -540.0))
	var main_b := layer.spawn_laser("FXGDILaser", "FXEnergyBeam", pos + sky_off, pos, 44.0, 1.25, Color(0.48, 0.94, 1.0, 1.0), 0.8, 0.20, 0.0, -2.8, 1.75, pos, pos)
	if main_b != null:
		main_b.sky_lift = 48.0
	var core_b := layer.spawn_laser("FXGDILaser_Secondary", "FXRailDistort02", pos + sky_off, pos, 22.0, 1.15, Color(0.86, 0.98, 1.0, 0.96), 2.2, 0.8, 1.1, 0.0, 1.65, pos, pos)
	if core_b != null:
		core_b.sky_lift = 48.0
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var pt := pos + Vector2.from_angle(ang) * 28.0
		var aux := layer.spawn_laser("FXGDILaser", "FXEnergyBeam", pt + sky_off, pt, 10.0, 0.65, Color(0.40, 0.86, 1.0, 0.85), 0.9, 0.24, 0.0, -2.4, 1.55, pt, pt)
		if aux != null:
			aux.sky_lift = 44.0
	spawn_death_explosion(pos, 2.5)
	layer.spawn_sprite("FXSonicShockwave", pos, 48.0, radius * 1.45, 0.65, Color(0.45, 0.92, 1.0, 0.98), true, 1.75)
	layer.spawn_sprite("FXRing01", pos, 36.0, radius * 1.65, 0.72, Color(0.32, 0.82, 1.0, 0.85), true, 1.60)
	layer.spawn_sprite("FXFlamesBlue_6x6", pos, 76.0, 196.0, 0.75, Color(0.48, 0.90, 1.0, 0.98), true, 1.70, 6, 6, 0.0, Vector2(0, -32.0), -26.0)
	layer.spawn_sprite("FXLenzFlare03", pos, 160.0, 42.0, 0.62, Color(0.75, 0.98, 1.0, 1.0), true, 1.85, 1, 1, 0.0, Vector2.ZERO, -20.0)
	spawn_repair_pulse(pos, radius, Color(0.45, 0.95, 1.0, 0.98))
	_spawn_blue_sparks(layer, pos, Vector2.UP, 14)

## EA GDIInfantryWProps.xml: 区域队长 5 束旋转迷你轨道离子炮打击
static func spawn_mini_ion_strike(pos: Vector2) -> void:
	var layer := _layer()
	if layer == null:
		return
	var sky_off := RA2Art.art_dir(Vector2(0.0, -400.0))
	var main_b := layer.spawn_laser("FXGDILaser", "FXEnergyBeam", pos + sky_off, pos, 16.0, 0.42, Color(0.55, 0.94, 1.0, 0.96), 0.9, 0.24, 0.0, -2.4, 1.60, pos, pos)
	if main_b != null:
		main_b.sky_lift = 36.0
	for i in 5:
		var ang := TAU * float(i) / 5.0 + 0.3
		var pt := pos + Vector2.from_angle(ang) * 14.0
		var aux := layer.spawn_laser("FXGDILaser_Secondary", "FXRailDistort02", pt + sky_off, pt, 5.5, 0.34, Color(0.72, 0.96, 1.0, 0.85), 1.8, 0.7, 0.8, 0.0, 1.45, pt, pt)
		if aux != null:
			aux.sky_lift = 34.0
	layer.spawn_sprite("FXSonicShockwave", pos, 18.0, 64.0, 0.34, Color(0.45, 0.90, 1.0, 0.92), true, 1.55)
	layer.spawn_sprite("FXFlamesBlue_6x6", pos, 28.0, 64.0, 0.38, Color(0.52, 0.90, 1.0, 0.95), true, 1.55, 6, 6, 0.0, Vector2(0, -14.0), -10.0)
	layer.spawn_sprite("FXLenzFlare01", pos, 54.0, 16.0, 0.30, Color(0.65, 0.96, 1.0, 1.0), true, 1.65)
	_spawn_blue_sparks(layer, pos, Vector2.UP, 6)

## 轨道空投通用垂直信标光柱 + 落地尘爆（精英工程师 / 补给箱 / EMP 地雷空投）
static func spawn_orbital_drop_beam(pos: Vector2, tint := Color(0.48, 0.90, 1.0, 0.96), radius := 64.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	var sky_off := RA2Art.art_dir(Vector2(0.0, -440.0))
	var b := layer.spawn_laser("FXGDILaser", "FXEnergyBeam", pos + sky_off, pos, 18.0, 0.52, tint, 0.8, 0.22, 0.0, -2.4, 1.50, pos, pos)
	if b != null:
		b.sky_lift = 42.0
	var b2 := layer.spawn_laser("FXGDILaser_Secondary", "FXRailDistort02", pos + sky_off, pos, 6.0, 0.60, Color(tint.r, tint.g, tint.b, 0.65), 1.8, 0.8, 0.75, 0.0, 1.25, pos, pos)
	if b2 != null:
		b2.sky_lift = 42.0
	layer.spawn_sprite("FXArtilleryBlast_4x4", pos, 22.0, 52.0, 0.56, Color(0.76, 0.70, 0.58, 0.50), false, 1.0, 4, 4, randf() * TAU, Vector2.ZERO, 4.0)
	spawn_ability_cast_burst(pos, tint, radius)

## EMP 电磁冲击波与蓝电爆发（聚焦塔 EMP 模式 / 传导者静滞场 / EMP 地雷）
static func spawn_emp_burst(pos: Vector2, radius := 52.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	layer.spawn_sprite("FXEmpDistort", pos, 22.0, maxf(64.0, radius * 1.45), 0.36, Color(0.42, 0.88, 1.0, 0.95), true, 1.65)
	layer.spawn_sprite("FXRing01", pos, 16.0, maxf(56.0, radius * 1.35), 0.38, Color(0.35, 0.84, 1.0, 0.82), true, 1.55)
	layer.spawn_sprite("FXLenzFlare01", pos, 44.0, 14.0, 0.28, Color(0.55, 0.94, 1.0, 1.0), true, 1.65)
	spawn_repair_pulse(pos, radius, Color(0.35, 0.88, 1.0, 0.92))
	_spawn_blue_sparks(layer, pos, Vector2.UP, 7)

## EA GDIVehicleAKGravityLaser FX_GravityLaser_Hit: 雷头重力激光漩涡冲击
static func spawn_gravity_burst(pos: Vector2, radius := 80.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	layer.spawn_sprite("FXEmpDistort", pos, 26.0, radius * 1.55, 0.42, Color(0.56, 0.48, 1.0, 0.95), true, 1.70)
	layer.spawn_sprite("FXSonicShockwave", pos, 22.0, radius * 1.30, 0.38, Color(0.48, 0.72, 1.0, 0.92), true, 1.60)
	layer.spawn_sprite("FXLenzFlare03", pos, 54.0, 18.0, 0.34, Color(0.68, 0.56, 1.0, 1.0), true, 1.65)
	spawn_repair_pulse(pos, radius, Color(0.58, 0.52, 1.0, 0.92))
	_spawn_blue_sparks(layer, pos, Vector2.UP, 6)

## EA GDIInfantryU FX_GDIWelding_Sparks: 推土机工兵前线筑堡焊花
static func spawn_welding_sparks(pos: Vector2) -> void:
	var layer := _layer()
	if layer == null:
		return
	layer.spawn_sprite("FXLenzFlare04", pos, 44.0, 14.0, 0.32, Color(1.0, 0.84, 0.46, 0.98), true, 1.60)
	for i in 8:
		var ang := randf() * TAU
		var vel := Vector2.from_angle(ang) * randf_range(38.0, 88.0) + Vector2(0, -28.0)
		layer.spawn_sprite("FXSparkGDI", pos, 14.0, 5.0, randf_range(0.24, 0.42), Color(1.0, 0.86, 0.48, 0.98), true, 1.65, 1, 1, _iso_angle(vel), vel, -8.0)

## EA GDIVehicleAG FX_SonicEarthquake: 犀牛展开震地冲击波
static func spawn_seismic_deploy_fx(pos: Vector2, radius := 75.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	layer.spawn_sprite("FXSonicShockwave", pos, 24.0, radius * 1.6, 0.42, Color(0.42, 0.80, 1.0, 0.92), true, 1.55)
	for i in 5:
		var ang := TAU * float(i) / 5.0 + randf_range(-0.2, 0.2)
		var d := Vector2.from_angle(ang)
		layer.spawn_sprite("FXArtilleryBlast_4x4", pos + d * 24.0, 20.0, 48.0, 0.56, Color(0.76, 0.70, 0.58, 0.52), false, 1.0, 4, 4, randf() * TAU, d * 42.0, 4.0)
	spawn_repair_pulse(pos, radius, Color(0.45, 0.85, 1.0, 0.88))

## EA GDIVehicleAK FX_Groundpound_Hit: 雷头形态落地砸地尘爆
static func spawn_groundpound_fx(pos: Vector2, radius := 58.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	layer.spawn_sprite("FXRing01", pos, 18.0, radius * 1.4, 0.34, Color(0.55, 0.86, 1.0, 0.85), true, 1.45)
	for i in 4:
		var d := Vector2.from_angle(TAU * float(i) / 4.0 + 0.4)
		layer.spawn_sprite("FXArtilleryBlast_4x4", pos + d * 18.0, 18.0, 44.0, 0.50, Color(0.76, 0.70, 0.58, 0.48), false, 1.0, 4, 4, randf() * TAU, d * 36.0, 4.0)

## EA GDICrawlerA FX_GDICrawlerA_Burrow: 防御爬行者钻地展开碎石尘土
static func spawn_burrow_dust_fx(pos: Vector2, radius := 64.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	for i in 6:
		var d := Vector2.from_angle(TAU * float(i) / 6.0 + randf_range(-0.18, 0.18))
		var p := pos + d * (radius * 0.62)
		layer.spawn_sprite("FXArtilleryBlast_4x4", p, 22.0, 54.0, 0.62, Color(0.72, 0.66, 0.54, 0.54), false, 1.0, 4, 4, randf() * TAU, d * 46.0, 4.0)
		layer.spawn_sprite("FXDirtClumps", p, 14.0, 26.0, 0.48, Color(0.62, 0.56, 0.44, 0.76), false, 1.0, 1, 1, randf() * TAU, d * 34.0 + Vector2(0, -32.0), 2.0)

## 纯表现抛物线弹体 / 倒计时炸药包 / 掠过编队（同步支持 2D 与 3D 舞台）
static func spawn_arc_ordnance(from_pos: Vector2, to_pos: Vector2, duration: float, kind := "depth_charge", follow_target = null, attach_dur := 0.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	var node := Cnc4ArcOrdnanceNode.new()
	node.setup(from_pos, to_pos, duration, kind, follow_target, attach_dur)
	layer.attach_fx(node)

## 火鹰编队空袭超音速 3 机编队拉烟掠过演出
static func spawn_airstrike_flyby(center: Vector2, count := 3) -> void:
	var layer := _layer()
	if layer == null:
		return
	var dir := Vector2(0.88, -0.47).normalized()
	var side := dir.orthogonal()
	for i in count:
		var lane := (float(i) - float(count - 1) * 0.5) * 44.0
		var p_from := center - dir * 560.0 + side * lane
		var p_to := center + dir * 560.0 + side * lane
		spawn_arc_ordnance(p_from, p_to, 1.25 + float(i) * 0.35, "firehawk_flyby")

static func spawn_build_beam(from_pos: Vector2, to_pos: Vector2) -> void:
	var layer := _layer()
	if layer == null:
		return
	var start := from_pos + RA2Art.art_dir(Vector2(0.0, -34.0))
	var tint := Color(0.45, 0.88, 1.0, 0.95)
	layer.spawn_laser("FXGDILaser", "FXEnergyBeam", start, to_pos, 16.0, 0.62, tint, 0.9, 0.25, 0.0, -2.2, 1.45, from_pos, to_pos)
	layer.spawn_sprite("FXLenzFlare01", to_pos, 48.0, 14.0, 0.42, tint, true, 1.55, 1, 1, 0.0, Vector2.ZERO, -6.0)
	_spawn_blue_sparks(layer, to_pos, Vector2.UP, 5)

static func spawn_heal_pulse(pos: Vector2, radius: float, is_support := false) -> void:
	var col := Color(0.32, 0.96, 0.65, 0.72) if is_support else Color(0.45, 0.86, 1.0, 0.65)
	spawn_repair_pulse(pos, radius, col)

static func spawn_repair_pulse(pos: Vector2, radius: float, col: Color) -> void:
	var layer := _layer()
	if layer == null:
		return
	var ring := Cnc4HealRing.new()
	ring.setup(pos, radius, col)
	layer.attach_fx(ring)

## Q 技能开启原生贴图爆发（折射棱镜护盾：双层脉冲环 + 冰青爆闪 + 棱镜十字星芒 + 环绕电弧火花）
static func spawn_refract_shield_burst(pos: Vector2) -> void:
	var layer := _layer()
	if layer == null:
		return
	spawn_repair_pulse(pos, 118.0, Color(0.28, 0.94, 1.0, 0.96))
	spawn_repair_pulse(pos, 64.0, Color(0.70, 0.98, 1.0, 0.92))
	layer.spawn_sprite("FXPropaneBlast_6x6_02", pos, 36.0, 74.0, 0.42, Color(0.32, 0.94, 1.0, 0.96), true, 1.55, 6, 6, 0.0, Vector2.ZERO, -14.0)
	layer.spawn_sprite("FXLenzFlare03", pos, 76.0, 24.0, 0.46, Color(0.55, 0.96, 1.0, 1.0), true, 1.70, 1, 1, 0.0, Vector2.ZERO, -18.0)
	layer.spawn_sprite("FXLenzFlare01", pos, 54.0, 18.0, 0.36, Color(0.35, 0.88, 1.0, 0.95), true, 1.55, 1, 1, 0.0, Vector2.ZERO, -12.0)
	for i in 10:
		var ang := TAU * float(i) / 10.0 + randf_range(-0.14, 0.14)
		var dir := Vector2.from_angle(ang)
		var wvel := dir * randf_range(58.0, 118.0)
		layer.spawn_sprite("FXEmbersLight_Blue", pos + dir * 16.0, 15.0, 5.0, randf_range(0.30, 0.48), Color(0.45, 0.96, 1.0, 1.0), true, 1.70, 1, 1, _iso_angle(wvel), wvel, -14.0)

## 折射棱镜护盾受击折射瞬间闪光与电弧火花
static func spawn_refract_shield_hit(pos: Vector2, from_dir: Vector2) -> void:
	var layer := _layer()
	if layer == null:
		return
	var d := from_dir.normalized() if not from_dir.is_zero_approx() else Vector2.UP
	layer.spawn_sprite("FXLenzFlare03", pos + d * 12.0, 42.0, 14.0, 0.24, Color(0.48, 0.95, 1.0, 1.0), true, 1.65, 1, 1, 0.0, Vector2.ZERO, -16.0)
	_spawn_blue_sparks(layer, pos + d * 12.0, d, 5)

## 猛犸坦克 Mk.IV Q「激光嘲讽护盾」开启爆发
static func spawn_taunt_shield_burst(pos: Vector2, radius := 280.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	spawn_repair_pulse(pos, radius, Color(1.0, 0.44, 0.22, 0.88))
	spawn_repair_pulse(pos, 72.0, Color(1.0, 0.68, 0.32, 0.96))
	layer.spawn_sprite("FXPropaneBlast_6x6_02", pos, 34.0, 72.0, 0.40, Color(1.0, 0.48, 0.22, 0.94), true, 1.55, 6, 6, 0.0, Vector2.ZERO, -14.0)
	layer.spawn_sprite("FXLenzFlare04", pos, 74.0, 22.0, 0.42, Color(1.0, 0.62, 0.28, 1.0), true, 1.70, 1, 1, 0.0, Vector2.ZERO, -16.0)
	for i in 8:
		var ang := TAU * float(i) / 8.0 + randf_range(-0.15, 0.15)
		var dir := Vector2.from_angle(ang)
		var wvel := dir * randf_range(55.0, 110.0)
		layer.spawn_sprite("FXEmbersLight_Blue", pos + dir * 16.0, 14.0, 5.0, randf_range(0.28, 0.44), Color(1.0, 0.56, 0.24, 1.0), true, 1.65, 1, 1, _iso_angle(wvel), wvel, -14.0)

## 通用 C&C4 主动 Q 技能开启原生贴图爆发（超载聚焦 / 双联激光 / 战术冲刺 / 紧急装填）
static func spawn_ability_cast_burst(pos: Vector2, col: Color, radius := 44.0) -> void:
	var layer := _layer()
	if layer == null:
		return
	spawn_repair_pulse(pos, radius, col)
	layer.spawn_sprite("FXLenzFlare03", pos, 54.0, 16.0, 0.34, col, true, 1.65, 1, 1, 0.0, Vector2.ZERO, -14.0)
	for i in 6:
		var ang := TAU * float(i) / 6.0 + randf_range(-0.2, 0.2)
		var dir := Vector2.from_angle(ang)
		var wvel := dir * randf_range(38.0, 82.0)
		layer.spawn_sprite("FXEmbersLight_Blue", pos + dir * 10.0, 12.0, 4.0, randf_range(0.22, 0.36), col, true, 1.60, 1, 1, _iso_angle(wvel), wvel, -12.0)

## C&C4 持续型技能与状态运行期周期流光火花（全覆盖 Q/E 技能、护盾、停滞、镜面、过载、狂暴与重构）
static func tick_ability_aura_fx(unit, delta: float) -> void:
	var layer := _layer()
	if layer == null or not is_instance_valid(unit):
		return
	var st_ab: Dictionary = unit.special.get("cnc4_ab", {})
	var refract_on := Cnc4GdiAbilities.is_active(unit, "allied_cnc4_refract_shield")
	var taunt_on := Cnc4GdiAbilities.is_active(unit, "allied_cnc4_taunt_shield")
	var over_on: bool = Cnc4GdiAbilities.is_active(unit, "allied_cnc4_overcharge") or (unit.has_method("buff_value") and float(unit.buff_value("cnc4_rage")) > 0.0)
	var twin_on := Cnc4GdiAbilities.is_active(unit, "allied_cnc4_twin_laser")
	var sprint_on := Cnc4GdiAbilities.is_active(unit, "allied_cnc4_sprint")
	var reload_on := Cnc4GdiAbilities.is_active(unit, "allied_cnc4_reload")
	var stasis_on := float(unit.special.get("cnc4_stasis_left", 0.0)) > 0.0
	var mirror_on := float(unit.special.get("cnc4_mirror_left", 0.0)) > 0.0
	var temp_sh_on := float(unit.special.get("cnc4_temp_shield", 0.0)) > 0.0
	var rapid_on := float(unit.special.get("cnc4_rapid_left", 0.0)) > 0.0
	var armor_on := bool(st_ab.get("armor_mode", false)) or Cnc4GdiAbilities.is_active(unit, "allied_cnc4_armor_up")
	var repair_on := st_ab.has("repair_elapsed")
	if not (refract_on or taunt_on or over_on or twin_on or sprint_on or reload_on or stasis_on or mirror_on or temp_sh_on or rapid_on or armor_on or repair_on):
		return
	var interval := 0.22 if (refract_on or stasis_on) else (0.30 if (taunt_on or armor_on) else 0.28)
	var acc := float(unit.special.get("_cnc4_ab_fx_acc", 0.0)) + delta
	if acc < interval:
		unit.special["_cnc4_ab_fx_acc"] = acc
		return
	unit.special["_cnc4_ab_fx_acc"] = 0.0
	var pos: Vector2 = unit.global_position
	var rad: float = maxf(14.0, float(unit.radius))
	var lift: float = -float(unit._visual_lift()) if unit.is_air else 0.0
	if stasis_on:
		var ang_st := randf() * TAU
		var d_st := Vector2.from_angle(ang_st)
		layer.spawn_sprite("FXLenzFlare03", pos + d_st * (rad * 0.75), 26.0, 10.0, 0.30, Color(0.35, 0.94, 1.0, 0.92), true, 1.55, 1, 1, 0.0, Vector2(0, -10.0), lift - 14.0)
	elif refract_on or mirror_on:
		var ang := randf() * TAU
		var dir := Vector2.from_angle(ang)
		var rim := pos + dir * (rad * randf_range(0.85, 1.15))
		layer.spawn_sprite("FXLenzFlare01", rim, 28.0, 10.0, 0.26, Color(0.38, 0.95, 1.0, 0.92), true, 1.55, 1, 1, 0.0, Vector2.ZERO, lift - randf_range(10.0, 26.0))
		for i in 2:
			var sa := randf() * TAU
			var sdir := Vector2.from_angle(sa)
			var vel := sdir * randf_range(26.0, 56.0) + Vector2(0.0, -18.0)
			layer.spawn_sprite("FXEmbersLight_Blue", pos + sdir * (rad * 0.9), 11.0, 4.0, 0.30, Color(0.45, 0.96, 1.0, 0.96), true, 1.65, 1, 1, _iso_angle(vel), vel, lift - randf_range(8.0, 24.0))
	elif taunt_on or armor_on:
		var ang_t := randf() * TAU
		var sdir_t := Vector2.from_angle(ang_t)
		var tcol := Color(1.0, 0.78, 0.32, 0.92) if armor_on else Color(1.0, 0.52, 0.24, 0.92)
		layer.spawn_sprite("FXLenzFlare04", pos + sdir_t * (rad * 0.9), 26.0, 10.0, 0.28, tcol, true, 1.55, 1, 1, 0.0, Vector2.ZERO, lift - 16.0)
		var vel_t := sdir_t * randf_range(30.0, 62.0) + Vector2(0.0, -14.0)
		layer.spawn_sprite("FXEmbersLight_Blue", pos + sdir_t * (rad * 0.85), 11.0, 4.0, 0.28, tcol, true, 1.60, 1, 1, _iso_angle(vel_t), vel_t, lift - 14.0)
	elif repair_on:
		var ang_rp := randf() * TAU
		var d_rp := Vector2.from_angle(ang_rp)
		layer.spawn_sprite("FXLenzFlare01", pos + d_rp * (rad * 0.8), 24.0, 10.0, 0.28, Color(0.36, 1.0, 0.68, 0.92), true, 1.50, 1, 1, 0.0, Vector2(0, -16.0), lift - 16.0)
	elif over_on or twin_on or rapid_on:
		var col_o := Color(1.0, 0.56, 0.22, 0.95) if rapid_on else (Color(0.66, 0.46, 1.0, 0.95) if over_on else Color(0.34, 0.84, 1.0, 0.95))
		var ang_o := randf() * TAU
		var sdir_o := Vector2.from_angle(ang_o)
		var vel_o := sdir_o * randf_range(24.0, 52.0) + Vector2(0.0, -16.0)
		layer.spawn_sprite("FXEmbersLight_Blue", pos + sdir_o * (rad * 0.65), 11.0, 4.0, 0.26, col_o, true, 1.60, 1, 1, _iso_angle(vel_o), vel_o, lift - 18.0)
	elif temp_sh_on:
		var ang_sh := randf() * TAU
		var d_sh := Vector2.from_angle(ang_sh)
		layer.spawn_sprite("FXEmbersLight_Blue", pos + d_sh * (rad * 0.9), 10.0, 4.0, 0.28, Color(0.36, 0.84, 1.0, 0.85), true, 1.50, 1, 1, 0.0, Vector2(0, -12.0), lift - 12.0)
	elif sprint_on or reload_on:
		var col_s := Color(0.38, 0.90, 1.0, 0.90)
		var back := -Vector2.from_angle(float(unit.hull_angle)) * (rad * 0.7)
		layer.spawn_sprite("FXEmbersLight_Blue", pos + back, 10.0, 4.0, 0.24, col_s, true, 1.55, 1, 1, _iso_angle(back), back * 1.4, lift - 10.0)

# ------------------------------------------------------------------ 受损烟火 & 死亡/摧毁动画（EA XML 完整复刻）

## EA REALLYDAMAGED / DAMAGED: HP <= 50% 冒原版 FXSmoke4x 黑烟；HP <= 28% 加冒 FXFlamesOrange_6x6 烈焰与火星
static func fire_unit(unit, target, muzzle: Vector2, _barrel_idx: int, miss_override := Vector2.INF, aim_override := Vector2.INF) -> void:
	var fx_kind := str(unit.weapon.get("cnc4_fx", ""))
	if fx_kind.is_empty():
		return
	unit.special["cnc4_fire_seq"] = int(unit.special.get("cnc4_fire_seq", 0)) + 1
	unit.special["cnc4_muzzle_flash"] = 0.22
	unit.special["cnc4_fire_anim"] = 0.52
	unit.special["cnc4_recoil"] = 1.0
	var cur_barrel := _barrel_idx if fx_kind == "repair_beam" else int(unit.special.get("cnc4_barrel", 0)) % 2
	unit.special["cnc4_last_barrel"] = cur_barrel
	unit.special["cnc4_barrel"] = (cur_barrel + 1) % 2
	unit.special["_cnc4_charge_acc"] = 0.0
	var is_miss := miss_override.is_finite()
	var end: Vector2 = miss_override if is_miss else (aim_override if aim_override.is_finite() else (Effects.hit_position(target) if is_instance_valid(target) else muzzle + Vector2.from_angle(float(unit.turret_angle)) * 160.0))
	var extra_muzzle := Vector2.INF
	var elite := int(unit.veteran_level) >= 2
	var twin_laser := Cnc4Progression.titan_dual_laser_unlocked(unit) if fx_kind == "titan_laser" else (elite or Cnc4GdiAbilities.is_active(unit, "allied_cnc4_twin_laser"))
	if fx_kind == "titan_laser":
		if unit.unit_id == "C4GDI_TITAN" and unit._ra3_model != null and unit._ra3_model.has_method("bone_world"):
			# GDIVehicleAE.xml: base Titan MKII fires single primary laser from fxweapon01;
			# USER_1 crate/elite or active Q Twin Overcharge Laser unlocks 2nd barrel fxweapon02.
			muzzle = unit._ra3_model.bone_world("FXWEAPON01")
			if twin_laser:
				extra_muzzle = unit._ra3_model.bone_world("FXWEAPON02")
		if is_miss:
			impact_miss_at(end, "titan_laser")
			if is_instance_valid(target):
				spawn_miss_popup(target.global_position)

	elif fx_kind in ["striker_laser", "refractor_laser"]:
		if is_miss:
			impact_miss_at(end, fx_kind)
			if is_instance_valid(target):
				spawn_miss_popup(target.global_position)
	var strong_cnt := Cnc4GdiAbilities.is_strong_counter(unit.weapon, target)
	var primary_bone := "FXWEAPON01" if fx_kind == "titan_laser" else ""
	_emit_fire(fx_kind, muzzle, end, target, unit.weapon, extra_muzzle, elite or strong_cnt or Cnc4GdiAbilities.is_active(unit, "allied_cnc4_overcharge") or Cnc4GdiAbilities.is_active(unit, "allied_cnc4_twin_laser"), bool(unit.special.get("cnc4_crate_upgrade", false)), unit.get_instance_id(), primary_bone, cur_barrel, is_miss)

static func fire_paired_weapon(unit, target, muzzle: Vector2, paired_weapon: Dictionary) -> void:
	var fx_kind := str(paired_weapon.get("cnc4_fx", ""))
	if fx_kind.is_empty():
		return
	var end: Vector2 = Effects.hit_position(target) if is_instance_valid(target) else muzzle + Vector2.from_angle(float(unit.turret_angle)) * 160.0
	var elite := int(unit.veteran_level) >= 2
	var strong_cnt := Cnc4GdiAbilities.is_strong_counter(paired_weapon, target)
	var pbone := str(paired_weapon.get("muzzle_bone", ""))
	_emit_fire(fx_kind, muzzle, end, target, paired_weapon, Vector2.INF, elite or strong_cnt or Cnc4GdiAbilities.is_active(unit, "allied_cnc4_overcharge"), false, unit.get_instance_id(), pbone, -1)

static func spawn_refractor_arc(from_pos: Vector2, to_pos: Vector2) -> void:
	var layer := _layer()
	if layer == null:
		return
	layer.spawn_laser("FXGDILaser", "FXEnergyBeam", from_pos, to_pos, 15.0, 0.30, Color(0.55, 0.90, 1.0, 1.0), 0.9, 0.28, 0.0, -2.0, 1.50)
	layer.spawn_laser("FXGDILaser_Secondary", "FXRailDistort02", from_pos, to_pos, 8.0, 0.26, Color(0.75, 0.96, 1.0, 0.95), 2.8, 1.0, 0.85, 0.0, 1.35)
	layer.spawn_sprite("FXLenzFlare01", to_pos, 36.0, 12.0, 0.24, Color(0.48, 0.88, 1.0, 1.0), true, 1.55)
	_spawn_blue_sparks(layer, to_pos, from_pos.direction_to(to_pos), 3)

static func spawn_miss_popup(world_pos: Vector2) -> void:
	var layer := _layer()
	if layer == null:
		return
	var pop := Cnc4MissPopupNode.new()
	pop.position = world_pos
	layer.attach_fx(pop)

static func impact_miss_at(pos: Vector2, fx_kind: String) -> void:
	var layer := _layer()
	if layer == null:
		return
	if fx_kind in ["titan_laser", "striker_laser", "refractor_laser"]:
		# EA GDIVehicleAE.xml: HitGroundFX="FX_GDILaser_Medium_Miss"
		layer.spawn_sprite("FXLenzFlare01", pos, 32.0, 12.0, 0.24, Color(0.55, 0.82, 1.0, 0.95), true, 1.45)
		layer.spawn_sprite("FXSmoke4x", pos, 16.0, 38.0, 0.55, Color(0.70, 0.68, 0.62, 0.48), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -14.0))
		_spawn_blue_sparks(layer, pos, Vector2.UP, 4)
	elif fx_kind in ["orca_rocket", "missile_turret", "crawler_rocket", "commando_rocket"]:
		layer.spawn_sprite("FXFlamesOrange_6x6", pos, 18.0, 36.0, 0.32, Color(1.0, 0.80, 0.45, 0.85), true, 1.35, 6, 6)
		layer.spawn_sprite("FXSmoke4x", pos, 18.0, 46.0, 0.62, Color(0.72, 0.70, 0.65, 0.52), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -16.0))
	elif fx_kind in ["sonic_blast", "sonic_heavy"]:
		var msc := 1.25 if fx_kind == "sonic_heavy" else 0.90
		layer.spawn_sprite("FXSonicShockwave", pos, 22.0 * msc, 64.0 * msc, 0.32, Color(0.42, 0.78, 1.0, 0.85), true, 1.45)
		layer.spawn_sprite("FXSmoke4x", pos, 18.0 * msc, 44.0 * msc, 0.56, Color(0.72, 0.70, 0.64, 0.52), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -14.0))
		_spawn_blue_sparks(layer, pos, Vector2.UP, 4)
	else:
		# Overshoot ground dust & ricochet sparks
		layer.spawn_sprite("FXSmoke4x", pos, 16.0, 40.0, 0.52, Color(0.76, 0.72, 0.64, 0.55), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -12.0))
		_spawn_blue_sparks(layer, pos, Vector2.UP, 3)

static func fire_building(building, target, muzzle: Vector2) -> void:
	var fx_kind := str(building.weapon.get("cnc4_fx", ""))
	if fx_kind.is_empty():
		return
	var exhaust := Vector2.INF
	if building._cnc4_model != null:
		building._cnc4_model.trigger_fire()
		if fx_kind == "missile_turret":
			exhaust = building._cnc4_model.exhaust_world()
	var end := Effects.hit_position(target) if is_instance_valid(target) else muzzle + Vector2(100.0, 0.0)
	var strong_cnt := Cnc4GdiAbilities.is_strong_counter(building.weapon, target)
	_emit_fire(fx_kind, muzzle, end, target, building.weapon, exhaust, strong_cnt, false, building.get_instance_id(), "", -1)

static func fire_building_at(building, target_pos: Vector2, muzzle: Vector2, weapon_override: Dictionary = {}) -> void:
	var w: Dictionary = weapon_override if not weapon_override.is_empty() else building.weapon
	var fx_kind := str(w.get("cnc4_fx", ""))
	if fx_kind.is_empty():
		return
	if building._cnc4_model != null:
		building._cnc4_model.trigger_fire()
	_emit_fire(fx_kind, muzzle, target_pos, null, w, Vector2.INF, false, false, building.get_instance_id(), "", -1)

static func _anchor_muzzle_sprites(layer: Cnc4FxLayer, first_idx: int, actor_id: int, bone_name: String, barrel_idx: int, muzzle: Vector2, screen_ang: float, world_dir := Vector2.ZERO) -> void:
	if actor_id == 0:
		return
	for index in range(first_idx, layer.get_child_count()):
		var flash := layer.get_child(index) as Cnc4FlipSprite
		if flash == null:
			continue
		flash.hunter_id = actor_id
		flash.anchor_bone = bone_name
		flash.anchor_barrel = barrel_idx
		flash.bore_distance = muzzle.distance_to(flash.global_position)
		flash.bore_angle = screen_ang
		flash.world_dir = world_dir

static func _anchor_laser(beam: Cnc4LaserNode, actor_id: int, bone_name: String, barrel_idx: int, target) -> void:
	if beam == null:
		return
	beam.anchor_actor_id = actor_id
	beam.anchor_bone = bone_name
	beam.anchor_barrel = barrel_idx
	if is_instance_valid(target):
		if target is Unit and (target as Unit).is_air:
			beam.target_lift = maxf(2.0, float((target as Unit)._visual_lift()) / 11.0)
		elif target is Building:
			beam.target_lift = 2.4
		else:
			beam.target_lift = 1.35

static func _emit_fire(fx_kind: String, muzzle: Vector2, end: Vector2, target, weapon: Dictionary, extra_pos: Vector2, elite: bool, crate_upgrade := false, actor_id := 0, anchor_bone := "", anchor_barrel := -1, is_miss := false) -> void:
	var layer := _layer()
	if layer == null:
		return
	var dir := muzzle.direction_to(end)
	if dir.is_zero_approx():
		dir = Vector2.RIGHT
	var screen_ang := _iso_angle(dir)
	var actor = instance_from_id(actor_id) if actor_id else null
	var profile := attack_profile(actor, weapon)
	var resolved := visual_bone(actor, anchor_barrel, anchor_bone)
	if resolved != anchor_bone and not resolved.is_empty():
		anchor_bone = resolved
		muzzle = actor._ra3_model.bone_world(resolved)
	if _profile_fire(layer, profile, muzzle, end, target, elite, actor_id, anchor_bone, anchor_barrel, crate_upgrade, is_miss):
		if profile.id == "C4GDI_TITAN" and extra_pos.is_finite() and extra_pos.distance_to(muzzle) > 2.0:
			_profile_fire(layer, profile, extra_pos, end, target, elite, actor_id, "FXWEAPON02", 1, crate_upgrade, is_miss)
		if fx_kind == "missile_turret":
			var link := layer.spawn_laser("FXObeliskLaser", "FXLaserOverlay", muzzle, end, 14.0, 0.28, Color.WHITE, 0.5, 0.18, 0.2, 1.0, 1.45)
			_anchor_laser(link, actor_id, anchor_bone, anchor_barrel, target)
		elif profile.id == "C4GDI_FALCON":
			# EA GDIStructureF.xml ModuleTag_LaserDraw: FXObeliskLaser x FXGradientCookie
			var link_f := layer.spawn_laser("FXObeliskLaser", "FXGradientCookie", muzzle, end, 18.0, 0.28, Color.WHITE, 0.5, 0.22, 0.2, 0.8, 1.45)
			_anchor_laser(link_f, actor_id, anchor_bone, anchor_barrel, target)
		if fx_kind == "missile_turret" and extra_pos.is_finite():
			layer.spawn_sprite("FXSmoke4x", extra_pos, 18.0, 38.0, 0.48, Color(0.75, 0.74, 0.72, 0.50), false, 1.0, 2, 2, randf() * TAU, -dir * 26.0)
		return
	match fx_kind:
		"titan_laser":
			# Strict EA GDIVehicleAE.xml LaserDraw:
			#   Primary:   FXGDILaser (VTile=0.8) x FXEnergyBeam (VTile=0.18), Width=20
			#   Secondary: FXGDILaser_Secondary (VTile=3.0, VScroll=0.75) x FXRailDistort02 (VTile=1.0), Width=10
			var origins: Array[Vector2] = [muzzle]
			var bones: Array[String] = ["FXWEAPON01"]
			if extra_pos.is_finite() and extra_pos.distance_to(muzzle) > 2.0:
				origins.append(extra_pos)
				bones.append("FXWEAPON02")
			var tex1 := "FXGDILaser_Veteran" if elite else "FXGDILaser"
			var tex1_sec := "FXGDILaser_Veteran_Secondary" if elite else "FXGDILaser_Secondary"
			for oi in origins.size():
				var orig := origins[oi]
				var obone := bones[oi]
				var bl1 := layer.spawn_laser(tex1, "FXEnergyBeam", orig, end, 22.0, 0.34, Color.WHITE, 0.8, 0.24, 0.0, -1.6, 1.55)
				var bl2 := layer.spawn_laser(tex1_sec, "FXRailDistort02", orig, end, 11.0, 0.30, Color.WHITE, 3.0, 1.0, 0.75, 0.0, 1.35)
				_anchor_laser(bl1, actor_id, obone, oi, target)
				_anchor_laser(bl2, actor_id, obone, oi, target)
				var f0 := layer.get_child_count()
				layer.spawn_sprite("FXPropaneBlast_6x6_02", orig, 22.0, 34.0, 0.26, Color(0.42, 0.78, 1.0, 0.95), true, 1.35, 6, 6, screen_ang)
				layer.spawn_sprite("FXLenzFlare01", orig, 38.0, 14.0, 0.24, Color(0.35, 0.65, 1.0, 1.0), true, 1.55)
				_anchor_muzzle_sprites(layer, f0, actor_id, obone, oi, orig, screen_ang, dir)
				_spawn_blue_sparks(layer, orig, dir, 4)
			layer.spawn_sprite("FXPropaneBlast_6x6_02", end, 26.0, 48.0, 0.34, Color(0.42, 0.78, 1.0, 0.95), true, 1.4, 6, 6)
			layer.spawn_sprite("FXLenzFlare01", end, 44.0, 16.0, 0.30, Color(0.45, 0.75, 1.0, 1.0), true, 1.6)
			layer.spawn_sprite("FXSmokeBallB", end, 16.0, 32.0, 0.50, Color(0.32, 0.34, 0.38, 0.45), false, 1.0, 6, 6, randf() * TAU, Vector2(0, -18))
			_spawn_blue_sparks(layer, end, -dir, 5)
		"trooper_cannon", "commando_cannon", "rail_rifle", "heavy_cannon", "guardian_cannon", "artillery_cannon":
			# Strict EA FX_GDIVehicleVCannon / FX_GDICommandoCannonFire (StartSize=20 vs Med 40) / FX_GDI_Heavy_CannonDust / FX_GDI_ArtilleryFire:
			# GDICannon_Med_GunMuzzleFlash (TWO_QUADS electric cobalt-blue cone: 0.094, 0.310, 0.804 -> 0.329, 0.455, 0.875)
			# + GDICannon_Med_GunFlash (bright white-blue core) + FXSmoke4x (heavy)
			var scale := 0.62 if fx_kind == "commando_cannon" else (0.78 if fx_kind in ["trooper_cannon", "rail_rifle"] else (1.45 if fx_kind in ["guardian_cannon", "artillery_cannon"] else 1.15))
			var first_flash := layer.get_child_count()
			var cone_center := muzzle + dir * (16.0 * scale * FX_SCALE)
			var flash_tint := Color(0.86, 0.56, 1.0, 1.0) if elite else Color(0.35, 0.62, 1.0, 1.0)
			layer.spawn_sprite("FXGDICannonFlash", cone_center, 48.0 * scale, 62.0 * scale, 0.20, flash_tint, true, 1.65, 1, 1, screen_ang + PI)
			layer.spawn_sprite("FXGDICannonFlash", cone_center + dir * (6.0 * scale * FX_SCALE), 36.0 * scale, 48.0 * scale, 0.16, Color(0.85, 0.95, 1.0, 0.95), true, 1.55, 1, 1, screen_ang + PI + 0.12)
			layer.spawn_sprite("FXLenzFlare01", muzzle, 34.0 * scale, 12.0 * scale, 0.18, flash_tint, true, 1.65)
			layer.spawn_sprite("FXFireScroll2", muzzle + dir * (6.0 * scale * FX_SCALE), 18.0 * scale, 28.0 * scale, 0.18, Color(0.75, 0.90, 1.0, 0.92), true, 1.4, 4, 4, screen_ang)
			if fx_kind == "artillery_cannon":
				layer.spawn_sprite("FXFlamesOrange_6x6", muzzle + dir * 10.0, 28.0, 42.0, 0.34, Color(1.0, 0.88, 0.65, 0.95), true, 1.4, 6, 6)
			_anchor_muzzle_sprites(layer, first_flash, actor_id, anchor_bone, anchor_barrel, muzzle, screen_ang, dir)
			if fx_kind in ["guardian_cannon", "artillery_cannon"]:
				layer.spawn_sprite("FXSmoke4x", muzzle + dir * 16.0, 24.0, 52.0, 0.56, Color(0.80, 0.76, 0.68, 0.50), false, 1.0, 2, 2, randf() * TAU, dir * 32.0)
		"missile_turret", "orca_rocket", "crawler_rocket", "commando_rocket":
			# Strict EA GDIStructureD.xml (FXObeliskLaser VTile=0.5 x FXLaserOverlay VTile=0.03)
			# + GDIAircraftA.xml (FX_GDIRocketLightFire) + GDICommandoA.xml (FX_GDI_Commando_RocketWeaponFire) + GDICrawlerC.xml (FX_GDIRocketCrawlerFire)
			var first_r := layer.get_child_count()
			if fx_kind == "missile_turret":
				var bl_m := layer.spawn_laser("FXObeliskLaser", "FXLaserOverlay", muzzle, end, 14.0, 0.28, Color.WHITE, 0.5, 0.18, 0.2, 1.0, 1.45)
				_anchor_laser(bl_m, actor_id, anchor_bone, anchor_barrel, target)
				first_r = layer.get_child_count()
				layer.spawn_sprite("FXLenzFlare04", muzzle, 34.0, 14.0, 0.22, Color(1.0, 0.72, 0.35, 1.0), true, 1.55)
				layer.spawn_sprite("FXFireScroll", muzzle + dir * 6.0, 18.0, 28.0, 0.22, Color(1.0, 0.70, 0.28, 0.95), true, 1.4, 4, 4, screen_ang)
				_anchor_muzzle_sprites(layer, first_r, actor_id, anchor_bone, anchor_barrel, muzzle, screen_ang, dir)
				if extra_pos.is_finite():
					layer.spawn_sprite("FXFireScroll", extra_pos, 18.0, 28.0, 0.24, Color(1.0, 0.62, 0.24, 0.92), true, 1.35, 4, 4, screen_ang + PI)
					layer.spawn_sprite("FXSmoke4x", extra_pos, 18.0, 38.0, 0.48, Color(0.75, 0.74, 0.72, 0.50), false, 1.0, 2, 2, randf() * TAU, -dir * 26.0)
			elif fx_kind == "commando_rocket":
				var r_tint := Color(1.0, 0.66, 0.96, 0.98) if elite else Color(1.0, 0.80, 0.42, 0.98)
				layer.spawn_sprite("FXGDICannonFlash", muzzle + dir * 8.0, 22.0, 28.0, 0.16, r_tint, true, 1.35, 1, 1, screen_ang + PI)
				layer.spawn_sprite("FXFireScroll", muzzle + dir * 5.0, 12.0, 20.0, 0.18, Color(1.0, 0.72, 0.30, 0.95), true, 1.40, 4, 4, screen_ang)
				layer.spawn_sprite("FXLenzFlare04", muzzle, 22.0, 9.0, 0.18, r_tint, true, 1.45)
				_anchor_muzzle_sprites(layer, first_r, actor_id, anchor_bone, anchor_barrel, muzzle, screen_ang, dir)
			else:
				layer.spawn_sprite("FXGDICannonFlash", muzzle + dir * 12.0, 34.0, 42.0, 0.18, Color(1.0, 0.84, 0.52, 0.98), true, 1.4, 1, 1, screen_ang + PI)
				layer.spawn_sprite("FXLenzFlare04", muzzle, 30.0, 12.0, 0.20, Color(1.0, 0.74, 0.36, 0.98), true, 1.5)
				_anchor_muzzle_sprites(layer, first_r, actor_id, anchor_bone, anchor_barrel, muzzle, screen_ang, dir)
		"mg_gun":
			# Bulldog / Wolf rapid-fire autocannon & dual vulcan muzzle flash (amber-gold kinetic burst)
			var mscale := 0.66
			var mcol := Color(1.0, 0.84, 0.45, 0.96) if not elite else Color(0.95, 0.68, 1.0, 0.98)
			var first_mg := layer.get_child_count()
			layer.spawn_sprite("FXGDICannonFlash", muzzle + dir * 10.0, 28.0 * mscale, 38.0 * mscale, 0.12, mcol, true, 1.55, 1, 1, screen_ang + PI)
			layer.spawn_sprite("FXLenzFlare04", muzzle, 22.0, 8.0, 0.12, mcol, true, 1.50)
			layer.spawn_sprite("FXFireScroll", muzzle + dir * 5.0, 12.0, 18.0, 0.12, Color(1.0, 0.78, 0.38, 0.88), true, 1.35, 4, 4, screen_ang)
			_anchor_muzzle_sprites(layer, first_mg, actor_id, anchor_bone, anchor_barrel, muzzle, screen_ang, dir)
		"striker_laser":
			# Striker agile pulse laser: crisp narrow electric cobalt beam
			var tex_s := "FXGDILaser_Veteran" if elite else "FXGDILaser"
			var tex_s2 := "FXGDILaser_Veteran_Secondary" if elite else "FXGDILaser_Secondary"
			var bs1 := layer.spawn_laser(tex_s, "FXEnergyBeam", muzzle, end, 14.0, 0.24, Color(0.58, 0.90, 1.0, 1.0), 0.9, 0.28, 0.0, -2.0, 1.50)
			var bs2 := layer.spawn_laser(tex_s2, "FXRailDistort02", muzzle, end, 7.5, 0.20, Color(0.80, 0.96, 1.0, 0.95), 3.0, 1.0, 0.85, 0.0, 1.30)
			_anchor_laser(bs1, actor_id, anchor_bone, anchor_barrel, target)
			_anchor_laser(bs2, actor_id, anchor_bone, anchor_barrel, target)
			var f_st := layer.get_child_count()
			layer.spawn_sprite("FXLenzFlare01", muzzle, 28.0, 10.0, 0.18, Color(0.45, 0.85, 1.0, 1.0), true, 1.55)
			_anchor_muzzle_sprites(layer, f_st, actor_id, anchor_bone, anchor_barrel, muzzle, screen_ang, dir)
			layer.spawn_sprite("FXPropaneBlast_6x6_02", end, 18.0, 32.0, 0.24, Color(0.42, 0.84, 1.0, 0.95), true, 1.40, 6, 6)
			layer.spawn_sprite("FXLenzFlare01", end, 32.0, 12.0, 0.22, Color(0.55, 0.88, 1.0, 1.0), true, 1.55)
			_spawn_blue_sparks(layer, end, -dir, 3)
		"refractor_laser":
			var strong := Cnc4GdiAbilities.is_strong_counter(weapon, target)
			if strong or not crate_upgrade:
				var beam_tex := "FXGDILaser_Veteran" if strong else "FXGDILaser"
				var br1 := layer.spawn_laser(beam_tex, "FXEnergyBeam", muzzle, end, 40.0, 0.75, Color.WHITE, 0.8, 0.03, 2.0, 1.0)
				_anchor_laser(br1, actor_id, anchor_bone, anchor_barrel, target)
			if strong or crate_upgrade:
				var overlay := "FXGDILaser_Veteran_Secondary" if strong else "FXGDILaser_Secondary"
				var br2 := layer.spawn_laser(overlay, "FXRailDistort02", muzzle, end, 40.0, 0.75, Color.WHITE, 3.0, 1.0, 4.0, 1.0)
				_anchor_laser(br2, actor_id, anchor_bone, anchor_barrel, target)
			var f_rf := layer.get_child_count()
			layer.spawn_sprite("FXPropaneBlast_6x6_02", muzzle, 24.0, 38.0, 0.28, Color(0.40, 0.86, 1.0, 0.96), true, 1.45, 6, 6, screen_ang)
			layer.spawn_sprite("FXLenzFlare01", muzzle, 44.0, 16.0, 0.26, Color(0.45, 0.90, 1.0, 1.0), true, 1.60)
			_anchor_muzzle_sprites(layer, f_rf, actor_id, anchor_bone, anchor_barrel, muzzle, screen_ang, dir)
			layer.spawn_sprite("FXPropaneBlast_6x6_02", end, 28.0, 52.0, 0.34, Color(0.45, 0.90, 1.0, 0.98), true, 1.50, 6, 6)
			layer.spawn_sprite("FXLenzFlare01", end, 50.0, 18.0, 0.30, Color(0.58, 0.94, 1.0, 1.0), true, 1.65)
			_spawn_blue_sparks(layer, end, -dir, 6)
		"sonic_blast", "sonic_heavy":
			# Strict EA FX_GDISonicBlast_Medium_Fire (GDIVehicleP) / FX_GDISonicBlast_Large_Fire (GDIVehicleL Mastodon):
			# Electric cobalt-blue sonic shockwave ring + FXFlamesBlue_6x6 acoustic discharge + FXLenzFlare01 core
			var ssc := 1.38 if fx_kind == "sonic_heavy" else 1.0
			var scol := Color(0.92, 0.44, 1.0, 1.0) if elite else Color(0.36, 0.78, 1.0, 1.0)
			var f_sn := layer.get_child_count()
			layer.spawn_sprite("FXSonicShockwave", muzzle + dir * (10.0 * ssc * FX_SCALE), 18.0 * ssc, 48.0 * ssc, 0.24, scol, true, 1.55, 1, 1, screen_ang)
			layer.spawn_sprite("FXFlamesBlue_6x6", muzzle + dir * (12.0 * ssc * FX_SCALE), 24.0 * ssc, 46.0 * ssc, 0.26, scol, true, 1.50, 6, 6, screen_ang)
			layer.spawn_sprite("FXLenzFlare01", muzzle, 42.0 * ssc, 14.0 * ssc, 0.22, scol, true, 1.65)
			_anchor_muzzle_sprites(layer, f_sn, actor_id, anchor_bone, anchor_barrel, muzzle, screen_ang, dir)
			if fx_kind == "sonic_heavy":
				layer.spawn_sprite("FXSmoke4x", muzzle + dir * 16.0, 22.0, 48.0, 0.50, Color(0.76, 0.76, 0.78, 0.44), false, 1.0, 2, 2, randf() * TAU, dir * 28.0)
			_spawn_blue_sparks(layer, muzzle, dir, 6 if fx_kind == "sonic_heavy" else 4)
		"repair_beam":
			var first := layer.get_child_count()
			_particles(layer, ["HealingBeamFireFlash", "HealingBeamFireSmoke"], muzzle, 1.0, dir)
			_anchor_muzzle_sprites(layer, first, actor_id, anchor_bone, anchor_barrel, muzzle, screen_ang, dir)
			var projected := is_instance_valid(target) and Ra3World3DStage.stage_active_for_actor(actor)
			var hit: Vector2 = target.global_position if projected else end
			var br := layer.spawn_laser("FXGDIHealingBeam", "FXLaserOverlay", muzzle, hit, 5.0 / LASER_WIDTH_SCALE, 0.30, Color.WHITE, 0.9, 0.12, 0.8, 0.0, 1.35)
			_anchor_laser(br, actor_id, anchor_bone, anchor_barrel, target)
			if br != null and is_instance_valid(target):
				br.repair_target_id = target.get_instance_id()
			_particles(layer, ["HealingBeamHit"], hit, 1.0, Vector2.ZERO, -Effects.hit_lift(target) if projected else 0.0)

## 100% 原生 C&C4 贴图弹体渲染（彻底淘汰 draw_line 假弹丸）：已处于 Projectile._draw() 的 Iso.begin(self) 直立空间内
static func draw_projectile(proj: Node2D, fx_kind: String, heading: Vector2, lift: float, elite := false) -> bool:
	if fx_kind == "raider_beam":
		return true
	if fx_kind.is_empty():
		return false
	var sd := Iso.dir(heading)
	if sd.is_zero_approx():
		sd = Vector2.RIGHT
	else:
		sd = sd.normalized()
	var head := Vector2(0.0, lift)
	var perp := Vector2(-sd.y, sd.x)
	var origin = proj.splinters.get("cnc4_origin", Vector2.INF) if proj.get("splinters") is Dictionary else Vector2.INF
	var has_origin := origin is Vector2 and (origin as Vector2).is_finite()
	var traveled_px := Iso.dir(proj.global_position - (origin as Vector2)).length() if has_origin else 9999.0
	var rem_px := Iso.dir(proj.target_point - proj.global_position).length() if proj.get("target_point") is Vector2 else 9999.0
	var has_3d := proj.get("splinters") is Dictionary and bool(proj.splinters.get("cnc4_has_3d", false))
	if fx_kind in ["condor_bomb", "artillery_shell"]:
		if has_3d:
			return true
		var btex := _tex("FXLenzFlare04")
		var ctex := _tex("FXGDICannon")
		if ctex != null:
			var blen := (26.0 if fx_kind == "condor_bomb" else 34.0) * PROJECTILE_FX_SCALE
			var bhw := (6.5 if fx_kind == "condor_bomb" else 8.0) * PROJECTILE_FX_SCALE
			var bback := minf(blen, traveled_px) if has_origin else blen
			var btail := head - sd * bback
			var bpts := PackedVector2Array([btail - perp * bhw, head - perp * bhw, head + perp * bhw, btail + perp * bhw])
			var buvs := PackedVector2Array([Vector2(0.0, 1.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0)])
			var bcol := Color(1.0, 0.78, 0.40, 0.92) if fx_kind == "artillery_shell" else Color(0.85, 0.88, 0.96, 0.92)
			proj.draw_polygon(bpts, PackedColorArray([Color(bcol.r, bcol.g, bcol.b, 0.15), bcol, bcol, Color(bcol.r, bcol.g, bcol.b, 0.15)]), buvs, ctex)
		if btex != null:
			var fsz := 18.0 * PROJECTILE_FX_SCALE
			proj.draw_texture_rect(btex, Rect2(head - Vector2(fsz, fsz) * 0.5, Vector2(fsz, fsz)), false, Color(1.0, 0.80, 0.42, 0.92))
		return true
	match fx_kind:
		"trooper_cannon", "commando_cannon", "rail_rifle", "heavy_cannon", "guardian_cannon", "artillery_cannon":
			# GDICannonProjectiles.xml: 3D W3DMesh FXGDICANNON / _VETERAN is rendered by Cnc4Projectile3D!
			# Only draw a crisp muzzle-clamped glow tail behind the 3D bolt (or fallback bolt in headless/no-3D).
			var tex_name := "FXGDICannon_Veteran" if elite else "FXGDICannon"
			var tex := _tex(tex_name)
			if tex == null:
				return false
			var len_px := (36.0 if fx_kind in ["trooper_cannon", "commando_cannon", "rail_rifle"] else (68.0 if fx_kind in ["guardian_cannon", "artillery_cannon"] else 54.0)) * PROJECTILE_FX_SCALE
			var half_w := (6.5 if fx_kind in ["trooper_cannon", "commando_cannon", "rail_rifle"] else (12.0 if fx_kind in ["guardian_cannon", "artillery_cannon"] else 9.5)) * PROJECTILE_FX_SCALE
			var back_len := minf(len_px, traveled_px) if has_origin else len_px
			var min_front := minf(len_px * 0.42, minf(22.0, maxf(8.0, rem_px)))
			var front_len := maxf(0.0, min_front - back_len) if has_origin else 0.0
			var tip := head + sd * front_len
			var tail := head - sd * back_len
			var span_len := maxf(1.0, tip.distance_to(tail))
			if not has_3d:
				var pts := PackedVector2Array([
					tail - perp * half_w,
					tip - perp * half_w,
					tip + perp * half_w,
					tail + perp * half_w,
				])
				var uvs := PackedVector2Array([
					Vector2(0.0, 1.0),
					Vector2(0.0, 0.0),
					Vector2(1.0, 0.0),
					Vector2(1.0, 1.0),
				])
				var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
				proj.draw_polygon(pts, cols, uvs, tex)
			else:
				# Crisp additive energy wake trailing behind the 3D FXGDICANNON mesh
				var wake_pts := PackedVector2Array([
					tail - perp * (half_w * 0.62),
					head - perp * (half_w * 0.62),
					head + perp * (half_w * 0.62),
					tail + perp * (half_w * 0.62),
				])
				var wake_uvs := PackedVector2Array([Vector2(0.0, 1.0), Vector2(0.0, 0.35), Vector2(1.0, 0.35), Vector2(1.0, 1.0)])
				var wc_h := Color(0.82, 0.56, 1.0, 0.72) if elite else Color(0.45, 0.80, 1.0, 0.72)
				var wc_t := Color(wc_h.r, wc_h.g, wc_h.b, 0.0)
				proj.draw_polygon(wake_pts, PackedColorArray([wc_t, wc_h, wc_h, wc_t]), wake_uvs, tex)
			var flare := _tex("FXLenzFlare01")
			if flare != null:
				var fsz := half_w * 2.1
				proj.draw_texture_rect(flare, Rect2(tip - sd * (span_len * 0.14) - Vector2(fsz, fsz) * 0.5, Vector2(fsz, fsz)), false, Color(0.75, 0.55, 1.0, 0.85) if elite else Color(0.55, 0.82, 1.0, 0.85))
			return true
		"missile_turret", "orca_rocket", "crawler_rocket", "commando_rocket":
			# GDIAircraftAProps.xml / GDIStructureDProps.xml / GDICommandoAProps.xml:
			#   GDIRocketMedium + GDIMissileMedium_TrailThin (FXMissileStreak, Color R=0.11 G=0.47 B=0.91) + FXFireScroll + FXLenzFlare04
			var streak := _tex("FXMissileStreak")
			var flame := _tex("FXFireScroll")
			var flare := _tex("FXLenzFlare04")
			if streak == null:
				return false
			var is_turret := fx_kind == "missile_turret"
			var is_light_r := fx_kind == "commando_rocket"
			var len_s := (44.0 if is_turret else (28.0 if is_light_r else 34.0)) * PROJECTILE_FX_SCALE
			var hw_s := (5.5 if is_turret else (3.8 if is_light_r else 4.5)) * PROJECTILE_FX_SCALE
			var back_s := minf(len_s, traveled_px) if has_origin else len_s
			var front_s := maxf(0.0, minf(12.0, maxf(6.0, rem_px)) - back_s) if has_origin else 0.0
			var tip_s := head + sd * front_s
			var tail_s := head - sd * back_s
			var pts := PackedVector2Array([
				tail_s - perp * hw_s,
				tip_s - perp * hw_s,
				tip_s + perp * hw_s,
				tail_s + perp * hw_s,
			])
			var uvs := PackedVector2Array([
				Vector2(0.0, 1.0),
				Vector2(0.0, 0.0),
				Vector2(1.0, 0.0),
				Vector2(1.0, 1.0),
			])
			# EA GDIMissileMedium_TrailThin authentic GDI ice-blue streak tint (0.114, 0.471, 0.906) x ColorScale 2
			var c_head := Color(0.28, 0.78, 1.0, 0.95)
			var c_tail := Color(0.10, 0.35, 0.85, 0.15)
			proj.draw_polygon(pts, PackedColorArray([c_tail, c_head, c_head, c_tail]), uvs, streak)
			if flame != null:
				var f_len := minf((18.0 if is_turret else 14.0) * PROJECTILE_FX_SCALE, maxf(1.0, tip_s.distance_to(tail_s)))
				var f_hw := (5.5 if is_turret else 4.5) * PROJECTILE_FX_SCALE
				var f_tail := tip_s - sd * f_len
				var f_pts := PackedVector2Array([
					f_tail - perp * f_hw,
					tip_s - perp * f_hw,
					tip_s + perp * f_hw,
					f_tail + perp * f_hw,
				])
				var f_idx := posmod(int(floor(maxf(0.0, Projectile.DEFAULT_LIFETIME - float(proj.life)) * 24.0)), 16)
				var fu0 := float(f_idx % 4) * 0.25
				var fv0 := float(int(f_idx / 4)) * 0.25
				var f_uvs := PackedVector2Array([
					Vector2(fu0, fv0 + 0.25),
					Vector2(fu0, fv0),
					Vector2(fu0 + 0.25, fv0),
					Vector2(fu0 + 0.25, fv0 + 0.25),
				])
				proj.draw_polygon(f_pts, PackedColorArray([Color(1.0, 0.62, 0.2, 0.3), Color(1.0, 0.9, 0.55, 1.0), Color(1.0, 0.9, 0.55, 1.0), Color(1.0, 0.62, 0.2, 0.3)]), f_uvs, flame)
			if flare != null:
				var msz := (20.0 if is_turret else 16.0) * PROJECTILE_FX_SCALE
				proj.draw_texture_rect(flare, Rect2(tip_s - Vector2(msz, msz) * 0.5, Vector2(msz, msz)), false, Color(1.0, 0.84, 0.52, 0.95))
			return true
		"mg_gun":
			# Native EA FXTracerGDI / FXTracerGDIAPAmmoHeroic (horizontal sprite: tail at u=0, bright tip at u=1)
			var tex_m := _tex("FXTracerGDIAPAmmoHeroic" if elite else "FXTracerGDI")
			if tex_m == null:
				tex_m = _tex("FXGDICannon")
			if tex_m == null:
				return false
			var mlen := 28.0 * PROJECTILE_FX_SCALE
			var mhw := 4.4 * PROJECTILE_FX_SCALE
			var mb := minf(mlen, traveled_px) if has_origin else mlen
			var mf := maxf(0.0, minf(8.0, maxf(4.0, rem_px)) - mb) if has_origin else 0.0
			var mtip := head + sd * mf
			var mtail := head - sd * mb
			var mpts := PackedVector2Array([mtail - perp * mhw, mtip - perp * mhw, mtip + perp * mhw, mtail + perp * mhw])
			var muvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
			var mc := Color(1.0, 0.92, 0.62, 0.98) if not elite else Color(0.95, 0.72, 1.0, 0.98)
			proj.draw_polygon(mpts, PackedColorArray([Color(mc.r, mc.g, mc.b, 0.25), mc, mc, Color(mc.r, mc.g, mc.b, 0.25)]), muvs, tex_m)
			return true
		"sonic_blast", "sonic_heavy":
			# GDIVehiclePProps.xml / GDIBlastProjectiles.xml:
			#   True 3D W3DMesh FXSONICPROJECTILE is rendered by Cnc4Projectile3D!
			#   Add subtle cobalt-blue FXLenzFlare01 core light (GDISonicMed_TrailLight) and 2D crescent fallback if headless/no-3D.
			var is_heavy := fx_kind == "sonic_heavy"
			var sc_s := 1.35 if is_heavy else 1.0
			var col_s := Color(0.96, 0.42, 1.0, 0.92) if elite else Color(0.32, 0.74, 1.0, 0.92)
			if not has_3d:
				var tex_sp: Texture2D = load("res://assets/cnc4/gdi/fx3d/FXSonicProjectile.png")
				if tex_sp != null:
					var slen := 34.0 * sc_s * PROJECTILE_FX_SCALE
					var shw := 17.0 * sc_s * PROJECTILE_FX_SCALE
					var sb := minf(slen * 0.65, traveled_px) if has_origin else slen * 0.65
					var stip := head + sd * (slen * 0.35)
					var stail := head - sd * sb
					var spts := PackedVector2Array([stail - perp * shw, stip - perp * shw, stip + perp * shw, stail + perp * shw])
					var suvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
					proj.draw_polygon(spts, PackedColorArray([col_s, col_s, col_s, col_s]), suvs, tex_sp)
			var flare_s := _tex("FXLenzFlare01")
			if flare_s != null:
				var fsz := (28.0 if is_heavy else 21.0) * PROJECTILE_FX_SCALE
				proj.draw_texture_rect(flare_s, Rect2(head - Vector2(fsz, fsz) * 0.5, Vector2(fsz, fsz)), false, Color(col_s.r, col_s.g, col_s.b, 0.78))
			return true
	return false

## 弹体命中原版 C&C4 爆炸序列帧（FXFlamesOrange_6x6 + FXArtilleryBlast02_6x6 + FXLenzFlare04）
static func impact_at(fx_kind: String, pos: Vector2, aoe := 0.0, impact_sound := "", profile: Dictionary = {}, target = null) -> bool:
	if not impact_sound.is_empty():
		Ra2Sfx.play(impact_sound, pos)
	var layer := _layer()
	if layer == null:
		return false
	var lift := 0.0
	if not profile.is_empty() and is_instance_valid(target) and Effects.hit_lift(target) > 0.0 and Ra3World3DStage.stage_active_for_actor(target):
		lift = -Effects.hit_lift(target)
		pos -= RA2Art.art_dir(Vector2(0.0, lift))
	if not profile.is_empty() and _particles(layer, profile[_target_group(target)], pos, profile.scale, Vector2.ZERO, lift):
		return true
	if fx_kind == "mg_gun":
		layer.spawn_sprite("FXLenzFlare04", pos, 18.0, 6.0, 0.14, Color(1.0, 0.84, 0.45, 0.95), true, 1.5)
		layer.spawn_sprite("FXSmoke4x", pos, 10.0, 20.0, 0.30, Color(0.66, 0.64, 0.60, 0.36), false, 1.0, 2, 2, randf() * TAU, Vector2(0, -8))
		return true
	if fx_kind in ["sonic_blast", "sonic_heavy"]:
		var is_heavy := fx_kind == "sonic_heavy"
		var sc_i := (1.35 if is_heavy else 1.0) * clampf(maxf(aoe, 55.0) / 65.0, 0.9, 1.55)
		layer.spawn_sprite("FXSonicShockwave", pos, 26.0 * sc_i, 104.0 * sc_i, 0.36, Color(0.42, 0.80, 1.0, 0.96), true, 1.65)
		layer.spawn_sprite("FXRing01", pos, 20.0 * sc_i, 118.0 * sc_i, 0.40, Color(0.32, 0.72, 1.0, 0.72), true, 1.50)
		layer.spawn_sprite("FXFlamesBlue_6x6", pos, 34.0 * sc_i, 76.0 * sc_i, 0.42, Color(0.48, 0.84, 1.0, 0.98), true, 1.55, 6, 6)
		layer.spawn_sprite("FXPropaneBlast_6x6_02", pos, 26.0 * sc_i, 58.0 * sc_i, 0.32, Color(0.42, 0.82, 1.0, 0.92), true, 1.45, 6, 6)
		layer.spawn_sprite("FXLenzFlare01", pos, 58.0 * sc_i, 18.0 * sc_i, 0.28, Color(0.55, 0.88, 1.0, 1.0), true, 1.65)
		layer.spawn_sprite("FXArtilleryBlast02_6x6", pos, 30.0 * sc_i, 66.0 * sc_i, 0.56, Color(0.76, 0.80, 0.86, 0.58), false, 1.0, 6, 6, 0.0, Vector2(0, -12.0))
		_spawn_blue_sparks(layer, pos, Vector2.UP, 9 if is_heavy else 6)
		return true
	if fx_kind in ["trooper_cannon", "commando_cannon", "rail_rifle"]:
		layer.spawn_sprite("FXPropaneBlast_6x6_02", pos, 18.0, 36.0, 0.28, Color(0.42, 0.82, 1.0, 0.95), true, 1.45, 6, 6)
		layer.spawn_sprite("FXLenzFlare01", pos, 32.0, 12.0, 0.24, Color(0.55, 0.88, 1.0, 1.0), true, 1.6)
		layer.spawn_sprite("FXSmokeBallB", pos, 14.0, 26.0, 0.40, Color(0.42, 0.46, 0.52, 0.42), false, 1.0, 6, 6, randf() * TAU, Vector2(0, -12))
		_spawn_blue_sparks(layer, pos, Vector2.UP, 4)
		return true
	var scale := 1.40 if fx_kind in ["guardian_cannon", "artillery_cannon"] else (0.86 if fx_kind == "commando_rocket" else 1.12)
	if aoe > 35.0:
		scale = maxf(scale, clampf(aoe / 36.0, 1.0, 1.75))
	layer.spawn_sprite("FXArtilleryBlast02_6x6", pos, 34.0 * scale, 68.0 * scale, 0.62, Color(0.88, 0.84, 0.78, 0.80), false, 1.0, 6, 6, 0.0, Vector2(0, -14.0), -6.0 * scale * FX_SCALE)
	layer.spawn_sprite("FXFlamesOrange_6x6", pos, 36.0 * scale, 58.0 * scale, 0.42, Color(1.0, 0.90, 0.72, 1.0), true, 1.5, 6, 6, 0.0, Vector2.ZERO, -8.0 * scale * FX_SCALE)
	layer.spawn_sprite("FXPropaneBlast_6x6_02", pos, 24.0 * scale, 42.0 * scale, 0.30, Color(0.52, 0.84, 1.0, 0.92), true, 1.45, 6, 6)
	layer.spawn_sprite("FXLenzFlare04", pos, 48.0 * scale, 16.0 * scale, 0.24, Color(1.0, 0.82, 0.44, 1.0), true, 1.65)
	return true

class Cnc4MissPopupNode:
	extends Node2D
	var _age := 0.0
	const _DUR := 0.72

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		_age += BattleClock.native_visual_delta(delta)
		if _age >= _DUR:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_age / _DUR, 0.0, 1.0)
		var alpha := 1.0 if k < 0.55 else clampf(1.0 - (k - 0.55) / 0.45, 0.0, 1.0)
		Iso.begin(self)
		var y := -28.0 - k * 24.0
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-18.0, y + 1.0), "MISS", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 13, Color(0.05, 0.08, 0.14, alpha * 0.85))
		draw_string(font, Vector2(-19.0, y), "MISS", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 13, Color(0.86, 0.92, 1.0, alpha))


class Cnc4ArcOrdnanceNode:
	extends Node2D
	var _from := Vector2.ZERO
	var _to := Vector2.ZERO
	var _flight_dur := 0.6
	var _attach_dur := 0.0
	var _age := 0.0
	var _kind := "depth_charge"
	var _follow_id := 0
	var _trail_acc := 0.0
	var _cur_lift := 0.0
	var _peak := 72.0

	func setup(from_pos: Vector2, to_pos: Vector2, flight_dur: float, kind: String, follow_target = null, attach_dur := 0.0) -> void:
		_from = from_pos
		_to = to_pos
		_flight_dur = maxf(0.15, flight_dur)
		_attach_dur = maxf(0.0, attach_dur)
		_kind = kind
		if is_instance_valid(follow_target):
			_follow_id = follow_target.get_instance_id()
		position = from_pos
		if kind == "firehawk_flyby":
			_peak = 128.0
		elif kind == "sticky_mine":
			_peak = clampf(from_pos.distance_to(to_pos) * 0.24, 52.0, 135.0)
		elif kind == "satchel":
			_peak = 46.0
		else:
			_peak = 64.0
		_cur_lift = _peak if kind == "firehawk_flyby" else 8.0

	func current_lift() -> float:
		return _cur_lift

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		var nd := BattleClock.native_visual_delta(delta)
		_age += nd
		if _age >= _flight_dur + _attach_dur:
			queue_free()
			return
		var follow = instance_from_id(_follow_id) if _follow_id != 0 else null
		if is_instance_valid(follow) and AlliedAbilities.alive(follow):
			_to = follow.global_position
		var layer := Cnc4GdiFx._layer()
		if _age <= _flight_dur:
			var t := clampf(_age / _flight_dur, 0.0, 1.0)
			position = _from.lerp(_to, t)
			_cur_lift = _peak if _kind == "firehawk_flyby" else (sin(t * PI) * _peak + 6.0)
			_trail_acc += nd
			var step_t := 0.05 if _kind == "firehawk_flyby" else 0.08
			if _trail_acc >= step_t and layer != null:
				_trail_acc = 0.0
				if _kind == "firehawk_flyby":
					layer.spawn_sprite("FXSmoke4x", position, 18.0, 46.0, 0.52, Color(0.84, 0.86, 0.90, 0.42), false, 1.0, 2, 2, randf() * TAU, Vector2.ZERO, -_cur_lift)
					layer.spawn_sprite("FXFlamesOrange_6x6", position, 16.0, 26.0, 0.16, Color(1.0, 0.76, 0.36, 0.92), true, 1.45, 6, 6, 0.0, Vector2.ZERO, -_cur_lift)
				elif _kind == "depth_charge":
					layer.spawn_sprite("FXFlamesBlue_6x6", position, 12.0, 22.0, 0.22, Color(0.42, 0.84, 1.0, 0.88), true, 1.45, 6, 6, randf() * TAU, Vector2.ZERO, -_cur_lift)
				elif _kind == "sticky_mine":
					layer.spawn_sprite("FXSmoke4x", position, 10.0, 24.0, 0.36, Color(0.74, 0.76, 0.82, 0.45), false, 1.0, 2, 2, randf() * TAU, Vector2.ZERO, -_cur_lift)
				else:
					layer.spawn_sprite("FXEmbersLight_Blue", position, 10.0, 4.0, 0.22, Color(1.0, 0.58, 0.24, 0.95), true, 1.55, 1, 1, randf() * TAU, Vector2.ZERO, -_cur_lift)
		else:
			position = _to
			_cur_lift = 14.0
			_trail_acc += nd
			var rem := maxf(0.1, _flight_dur + _attach_dur - _age)
			var blink_t := clampf(rem / maxf(0.5, _attach_dur) * 0.45, 0.14, 0.45)
			if _trail_acc >= blink_t and layer != null:
				_trail_acc = 0.0
				layer.spawn_sprite("FXLenzFlare04", position, 26.0, 10.0, 0.16, Color(1.0, 0.32, 0.18, 0.98), true, 1.70, 1, 1, 0.0, Vector2.ZERO, -_cur_lift)
		queue_redraw()

	func _draw() -> void:
		Iso.begin(self)
		var p := Vector2(0.0, -_cur_lift)
		if _kind == "firehawk_flyby":
			var sd := Iso.dir(_from.direction_to(_to)).normalized()
			var perp := Vector2(-sd.y, sd.x)
			draw_colored_polygon(PackedVector2Array([p + sd * 18.0, p - sd * 12.0 + perp * 16.0, p - sd * 6.0, p - sd * 12.0 - perp * 16.0]), Color(0.86, 0.74, 0.34, 0.94))
			return
		var col := Color(0.38, 0.88, 1.0, 0.96) if _kind == "depth_charge" else (Color(1.0, 0.38, 0.20, 0.96) if _kind == "satchel" else Color(1.0, 0.72, 0.28, 0.95))
		draw_circle(p, 5.0 if _kind == "satchel" else 4.2, col)
		draw_arc(p, 8.5, 0.0, TAU, 16, Color(col.r, col.g, col.b, 0.65), 1.6, true)

	func draw_projected(canvas: CanvasItem, screen: Vector2, scale_factor: float) -> void:
		if _kind == "firehawk_flyby":
			var col_f := Color(0.92, 0.78, 0.36, 0.95)
			canvas.draw_circle(screen, maxf(3.5, 6.5 * scale_factor), col_f)
			canvas.draw_arc(screen, maxf(6.0, 12.0 * scale_factor), 0.0, TAU, 16, Color(1.0, 0.72, 0.30, 0.75), 1.8, true)
			return
		var col := Color(0.38, 0.88, 1.0, 0.96) if _kind == "depth_charge" else (Color(1.0, 0.38, 0.20, 0.96) if _kind == "satchel" else Color(1.0, 0.72, 0.28, 0.95))
		canvas.draw_circle(screen, maxf(2.6, 4.5 * scale_factor), col)
		canvas.draw_arc(screen, maxf(4.5, 8.0 * scale_factor), 0.0, TAU, 16, Color(col.r, col.g, col.b, 0.72), 1.5, true)

