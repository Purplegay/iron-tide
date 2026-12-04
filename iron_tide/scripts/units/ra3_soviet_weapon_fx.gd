class_name Ra3SovietWeaponFx
extends RefCounted
## Unified retail RA3 Uprising Soviet weapon VFX dispatcher (T1 + Tech, units + defenses).
## Drives real Uprising FXLists, ParticleSystemTemplates, DamageFX, LaserDraws, StreamDraws,
## Drawable 3D bursts, and 12 native W3D 3D projectile meshes across both 2D and 3D battle stages.

const ROOT_FX := "res://assets/ra3/soviet/weapon_fx/"
const TankFX = preload("res://scripts/units/ra3_tank_fx.gd")
const TankBeam = preload("res://scripts/units/ra3_tank_beam.gd")
const GunshipMat = preload("res://scripts/units/ra3_gunship_material.gd")
const Particle = preload("res://scripts/units/ra3_gunship_impact.gd")

static var _bank: Dictionary = {}
static var _proj_cache: Dictionary = {} # model_id -> Array[{mesh: ArrayMesh, part: Dictionary}]
static var _mat_cache: Dictionary = {}  # key -> Material
static var _tex_cache: Dictionary = {}  # name -> Texture2D

# Models whose primary mesh axis in W3D is +Y instead of +X
const VERTICAL_MODELS := {"SUMirvRocket_Missle": true}
const SPIN_MODELS := {"SUMOLOTOV": true, "SUAntiVehicleInfantry_Mine": true}

static func bank() -> Dictionary:
	if _bank.is_empty():
		var raw := FileAccess.get_file_as_string(ROOT_FX + "source.json")
		if not raw.is_empty():
			var parsed = JSON.parse_string(raw)
			if parsed is Dictionary:
				_bank = parsed
	return _bank

static func tex(name: String) -> Texture2D:
	if name.is_empty():
		return null
	if _tex_cache.has(name):
		return _tex_cache[name]
	var fn := name if name.ends_with(".png") else (name + ".png")
	var t: Texture2D = load(ROOT_FX + fn)
	_tex_cache[name] = t
	return t

static func handles_unit(u) -> bool:
	return is_instance_valid(u) and u is Unit and str(u.unit_id).begins_with("R3S_")

static func handles_building(b) -> bool:
	return is_instance_valid(b) and b is Building and str(b.building_id) in ["R3S_SENTRY", "R3S_AA", "R3S_COIL"]

static func _actor_world(actor):
	if actor is Unit:
		return actor._battle_world()
	if actor is Building:
		return actor.battle
	return null

static func _actor_id(actor) -> String:
	if actor is Unit:
		return str(actor.unit_id)
	if actor is Building:
		return str(actor.building_id)
	return ""

static func _actor_elite(actor) -> bool:
	return actor is Unit and int(actor.veteran_level) >= 3

static func _next_barrel(actor, count: int) -> int:
	if count <= 1:
		return 0
	var idx := int(actor.special.get("r3s_barrel", 0)) % count
	actor.special.r3s_barrel = (idx + 1) % count
	return idx

static func _peek_barrel(actor, count: int, barrel_idx: int = -1) -> int:
	if count <= 1:
		return 0
	return posmod(barrel_idx if barrel_idx >= 0 else int(actor.special.get("r3s_barrel", 0)), count)

## Side-effect-free muzzle bone lookup shared by 2D/3D weapon muzzle queries and Ra3World3DStage.
static func muzzle_bone_for(actor, weapon: Dictionary = {}, barrel_idx: int = -1) -> String:
	var aid := _actor_id(actor)
	var alt: bool = actor is Unit and bool(actor.special.get("t1_mode", false))
	var wname := str(weapon.get("name", ""))
	match aid:
		"R3S_ENG":
			var world = _actor_world(actor)
			var afloat: bool = world is Battle and world.in_water_world(actor.global_position)
			return "BOAT_B_WEAPONA_FX" if afloat else "B_WEAPONA_FX"
		"R3S_CONS":
			if alt or str(weapon.get("t1_alt", "")) == "R3S_CONS":
				return "RIGHTHAND"
			return "FXMUZZLE"
		"R3S_FLAK", "R3S_NAT":
			return "B_WEAPONA_FX"
		"R3S_DRONE":
			return "ARM03" if alt else "ARM01"
		"R3S_SICKLE":
			return "B_FX%02d" % (_peek_barrel(actor, 3, barrel_idx) + 1)
		"R3S_FROG":
			return "FX_Weapon_%02d" % (_peek_barrel(actor, 2, barrel_idx) + 1)
		"R3S_RAY":
			return "FX_WEAPON_%02d" % (_peek_barrel(actor, 2, barrel_idx) + 1)
		"R3S_SENTRY":
			return "FXMUZZLEFLASH_01"
		"R3S_AA":
			if actor is Building and actor._cnc4_model != null and actor._cnc4_model.has_method("last_muzzle_bone_name"):
				var last_b: String = actor._cnc4_model.last_muzzle_bone_name()
				if not last_b.is_empty():
					return last_b
			return "FX_Weapon_%02d" % (_peek_barrel(actor, 2, barrel_idx) + 1)
		"R3S_TROOP":
			return "FXBone_01" if _peek_barrel(actor, 2, barrel_idx) == 0 else "FXBONE_02"
		"R3S_HAMMER":
			return "FX_BEAM" if alt else "FX_Weapon_01"
		"R3S_V4":
			return "FX_WEAPON_01"
		"R3S_AKULA":
			return "TurretFX_%02d" % (_peek_barrel(actor, 2, barrel_idx) + 1)
		"R3S_DREAD":
			return "FX_Weapon_%02d" % (_peek_barrel(actor, 3, barrel_idx) + 1)
		"R3S_TWIN":
			if wname == "twin_gun" or str(weapon.get("attack_type", "")) == "bullet":
				var b_tg := barrel_idx if barrel_idx >= 0 else posmod(6 - int(actor.special.get("gun_left", 6)), 2)
				return "FX_WEAPON_%02d" % (b_tg + 1)
			return "FX_WEAPON_ROCKETS_%02d" % (_peek_barrel(actor, 2, barrel_idx) + 1)
		"R3S_MIG":
			return "FX_WEAPON_%02d" % (_peek_barrel(actor, 2, barrel_idx) + 1)
		"R3S_KIROV":
			return "FX_WEAPON"
		"R3S_DESOL":
			return "FX_GunBlast" if alt else "FX_Squirt_01"
		"R3S_GRIND":
			return "FX_Weapon_01"
		"R3S_BIKE":
			return "FX_WEAPON_02" if alt else "FX_WEAPON_01"
		"R3S_COIL":
			return "BONE_CONTACT_POINT_04"
	return ""

# GameObject projectile variants replace their own draw and impact declarations.
# Keep inherited parts of the base profile when the variant omits them.
static func profile_for(actor, weapon: Dictionary, barrel_idx: int = -1) -> Dictionary:
	var profile := _base_profile(actor, weapon, barrel_idx)
	var model: String = profile.get("proj_model", "")
	if model.is_empty():
		return profile
	var heroic := _actor_elite(actor)
	var projectile := ""
	match _actor_id(actor):
		"R3S_MIG": projectile = "SovietFighterAircraftFlakMissileProjectile"
		"R3S_TWIN": projectile = "SovietAntiGroundAircraftWeaponProjectile"
		"R3S_DREAD": projectile = "SovietAntiStructureShipV4RocketProjectile"
		"R3S_V4":
			if model == "SUMirvRocket_Missle":
				profile.trail_ps = bank().projectiles.SovietAntiStructureVehicleMIRVProjectile.particles
				return profile
			projectile = "SovietAntiStructureVehicleV4RocketProjectile"
		"R3S_AKULA": projectile = "SovietAntiNavyShipTech2TorpedoProjectile"
		"R3S_KIROV": projectile = "SovietBomberAircraftBombProjectile"
		"R3S_DESOL": projectile = "SovietBlatGunProjectile"
		"R3S_BIKE":
			if model != "EXSovMortar": return profile
			projectile = "SovietMortarcycleMortarWeaponProjectile"
		_: return profile
	if heroic:
		projectile += "_Vet" if _actor_id(actor) in ["R3S_TWIN", "R3S_DESOL"] else "_Veteran"
	var spec: Dictionary = bank().projectiles[projectile]
	if not spec.models.is_empty(): profile.proj_model = spec.models[0]
	if not spec.particles.is_empty(): profile.trail_ps = spec.particles
	if not spec.impacts.is_empty(): profile.impact_fx = spec.impacts[0]
	if spec.has("ground_impact"): profile.ground_impact = spec.ground_impact
	return profile

static func _base_profile(actor, weapon: Dictionary, barrel_idx: int) -> Dictionary:
	var aid := _actor_id(actor)
	var elite := _actor_elite(actor)
	var alt: bool = actor is Unit and bool(actor.special.get("t1_mode", false))
	var wname := str(weapon.get("name", ""))
	match aid:
		"R3S_ENG":
			var world = _actor_world(actor)
			var afloat: bool = world is Battle and world.in_water_world(actor.global_position)
			return {"fire_fx": "FX_SovietPistolFire_Vet" if elite else "FX_SovietPistolFire",
				"dmg_fx": "SOVIET_AK47", "muzzle_bone": "BOAT_B_WEAPONA_FX" if afloat else "B_WEAPONA_FX"}
		"R3S_BEAR":
			return {"fire_fx": "FX_BearSlashMaul", "dmg_fx": "ALLIED_DOG", "muzzle_bone": "", "tracer": ""}
		"R3S_CONS":
			if alt or str(weapon.get("t1_alt", "")) == "R3S_CONS":
				return {
					"fire_fx": "",
					"impact_fx": "FX_Soviet_MolCocktailHit",
					"proj_model": "SUMOLOTOV",
					"trail_ps": ["Soviet_Mol_BottleFX"],
					"trail_interval": 0.055,
					"muzzle_bone": "RIGHTHAND",
					"proj_scale": 1.35,
					"light_color": Color(1.0, 0.48, 0.12),
					"light_energy": 1.7,
				}
			return {"fire_fx": "FX_MuzzleSoviet", "dmg_fx": "SOVIET_AK47", "muzzle_bone": "FXMUZZLE", "tracer": "bullet"}
		"R3S_FLAK":
			if alt or str(weapon.get("t1_alt", "")) == "R3S_FLAK":
				return {
					"fire_fx": "",
					"impact_fx": "",
					"proj_model": "SUAntiVehicleInfantry_Mine",
					"trail_ps": ["SovietV4Trail"],
					"trail_interval": 0.07,
					"muzzle_bone": "B_WEAPONA_FX",
					"proj_scale": 1.45,
					"light_color": Color(0.45, 0.85, 1.0),
					"light_energy": 1.3,
				}
			return {
				"fire_fx": "FX_SovietFlakTrooperFire_Vet" if elite else "FX_SovietFlakTrooperFire",
				"dmg_fx": "SOVIET_FLAK",
				"muzzle_bone": "B_WEAPONA_FX",
				"tracer": "flak",
			}
		"R3S_MINER":
			return {"fire_fx": "FX_MuzzleSoviet", "dmg_fx": "SOVIET_AK47", "muzzle_bone": "", "tracer": "bullet"}
		"R3S_DRONE":
			return {"fire_fx": "FX_SOV_TerrorDrone_WeaponFire", "dmg_fx": "SOVIET_CANNON", "muzzle_bone": "ARM03" if alt else "ARM01", "tracer": ""}
		"R3S_SICKLE":
			var barrel := barrel_idx if barrel_idx >= 0 else _next_barrel(actor, 3)
			return {
				"fire_fx": "FX_MuzzleSovietSickle",
				"dmg_fx": "SOVIET_MACHINEGUN",
				"muzzle_bone": "B_FX%02d" % (barrel + 1),
				"tracer": "autocannon",
			}
		"R3S_FROG":
			var b_frog := barrel_idx if barrel_idx >= 0 else _next_barrel(actor, 2)
			return {
				"fire_fx": "FX_SovBatteryFire_Vet" if elite else "FX_SovBatteryFire",
				"dmg_fx": "SOVIET_FLAK",
				"muzzle_bone": "FX_Weapon_%02d" % (b_frog + 1),
				"tracer": "flak",
			}
		"R3S_RAY":
			var b_ray := barrel_idx if barrel_idx >= 0 else _next_barrel(actor, 2)
			return {
				"fire_fx": "",
				"lightning_fx": "FX_TeslaBoatFire_Vet" if elite else "FX_TeslaBoatFire",
				"lightning_scale": 1.1,
				"dmg_fx": "SOVIET_TESLA",
				"muzzle_bone": "FX_WEAPON_%02d" % (b_ray + 1),
				"invisible_proj": true,
			}
		"R3S_SENTRY":
			return {
				"fire_fx": "FX_MuzzleSovietSentryGun",
				"dmg_fx": "SOVIET_AK47",
				"muzzle_bone": "FXMUZZLEFLASH_01",
				"tracer": "autocannon",
			}
		"R3S_AA":
			var aa_bone := ""
			if actor is Building and actor._cnc4_model != null and actor._cnc4_model.has_method("last_muzzle_bone_name"):
				aa_bone = actor._cnc4_model.last_muzzle_bone_name()
			if aa_bone.is_empty():
				var b_aa := barrel_idx if barrel_idx >= 0 else _next_barrel(actor, 2)
				aa_bone = "FX_Weapon_%02d" % (b_aa + 1)
			return {
				"fire_fx": "FX_SovBatteryFire",
				"dmg_fx": "SOVIET_FLAK",
				"muzzle_bone": aa_bone,
				"tracer": "flak",
			}
		"R3S_TROOP":
			var b_tr := barrel_idx if barrel_idx >= 0 else _next_barrel(actor, 2)
			return {
				"fire_fx": "",
				"lightning_fx": "FX_TeslaTrooperFire_Vet" if elite else "FX_TeslaTrooperFire",
				"lightning_scale": 0.92,
				"dmg_fx": "SOVIET_TESLA",
				"muzzle_bone": "FXBone_01" if b_tr == 0 else "FXBONE_02",
				"invisible_proj": true,
			}
		"R3S_NAT":
			return {
				"fire_fx": "FX_SovietSniperFireHeroic" if elite else "FX_SovietSniperFire",
				"dmg_fx": "SOVIET_SNIPERRIFLE",
				"muzzle_bone": "B_WEAPONA_FX",
				"tracer": "sniper",
			}
		"R3S_HAMMER":
			if alt:
				return {
					"fire_fx": "",
					"laser_key": "R3S_HAMMER",
					"laser_duration": 2.1,
					"leech_beam": true,
					"dmg_fx": "SOVIET_TESLA",
					"muzzle_bone": "FX_BEAM",
					"invisible_proj": true,
				}
			return {
				"fire_fx": "FX_SovietTankGun_Vet" if elite else "FX_SovietTankGun",
				"impact_fx": "FX_TankImpactMed",
				"dmg_fx": "SOVIET_CANNON",
				"muzzle_bone": "FX_Weapon_01",
				"tracer": "cannon",
			}
		"R3S_V4":
			if alt or int(weapon.get("mirv_count", 0)) > 0:
				return {
					"fire_fx": "FX_V4MissileFire_Vet" if elite else "FX_V4MissileFire",
					"impact_fx": "FX_SOV_V4Explosion_Vet" if elite else "FX_SOV_V4Explosion",
					"proj_model": "SUMirvRocket_Missle",
					"trail_ps": ["SovietShipV4TrailFire", "SovietShipV4TrailSmoke"],
					"trail_interval": 0.05,
					"muzzle_bone": "FX_WEAPON_01",
					"proj_scale": 1.0,
					"light_color": Color(1.0, 0.56, 0.16),
					"light_energy": 2.1,
				}
			return {
				"fire_fx": "FX_V4MissileFire_Vet" if elite else "FX_V4MissileFire",
				"impact_fx": "FX_SOV_V4Explosion_Vet" if elite else "FX_SOV_V4Explosion",
				"proj_model": "SUAntiStructureVehicle_Missle",
				"trail_ps": ["SovietShipV4TrailFire", "SovietShipV4TrailSmoke"],
				"trail_interval": 0.05,
				"muzzle_bone": "FX_WEAPON_01",
				"proj_scale": 1.0,
				"light_color": Color(1.0, 0.56, 0.16),
				"light_energy": 2.1,
			}
		"R3S_AKULA":
			var b_ak := barrel_idx if barrel_idx >= 0 else _next_barrel(actor, 2)
			return {
				"fire_fx": "",
				"impact_fx": "FX_SovWaterTorpedoExplosion_Vet" if elite else "FX_SovWaterTorpedoExplosion",
				"proj_model": "SP_Torpedo",
				"trail_ps": ["SPTorpedoMoveBubbles", "TorpedoWaterWake"],
				"trail_interval": 0.06,
				"muzzle_bone": "TurretFX_%02d" % (b_ak + 1),
				"proj_scale": 1.0,
				"water_level": true,
				"light_color": Color(0.45, 0.90, 1.0),
				"light_energy": 1.1,
			}
		"R3S_DREAD":
			var b_dr := barrel_idx if barrel_idx >= 0 else _next_barrel(actor, 3)
			return {
				"fire_fx": "FX_V4MissileFire_Vet" if elite else "FX_V4MissileFire",
				"impact_fx": "FX_DreadnoughtV4Explosion_Vet" if elite else "FX_DreadnoughtV4Explosion",
				"proj_model": "FX_Bomb",
				"trail_ps": ["SovietShipV4TrailFire", "SovietShipV4TrailSmoke"],
				"trail_interval": 0.05,
				"muzzle_bone": "FX_Weapon_%02d" % (b_dr + 1),
				"proj_scale": 1.35,
				"light_color": Color(1.0, 0.52, 0.16),
				"light_energy": 2.2,
			}
		"R3S_TWIN":
			if wname == "twin_gun" or str(weapon.get("attack_type", "")) == "bullet":
				var b_tg := barrel_idx if barrel_idx >= 0 else posmod(6 - int(actor.special.get("gun_left", 6)), 2)
				return {
					"fire_fx": "FX_MuzzleSovietAir_Vet" if elite else "FX_MuzzleSovietAir",
					"dmg_fx": "SOVIET_MACHINEGUN",
					"muzzle_bone": "FX_WEAPON_%02d" % (b_tg + 1),
					"tracer": "autocannon",
				}
			var b_tr2 := barrel_idx if barrel_idx >= 0 else _next_barrel(actor, 2)
			return {
				"fire_fx": "FX_SOV_Hind_MissleFire",
				"impact_fx": "FX_SOV_Hind_MissleExplosion_Vet" if elite else "FX_SOV_Hind_MissleExplosion",
				"proj_model": "FX_RPG",
				"trail_ps": ["ChopperMissileSmoke", "AlliedMissleHitFire"],
				"trail_interval": 0.055,
				"muzzle_bone": "FX_WEAPON_ROCKETS_%02d" % (b_tr2 + 1),
				"proj_scale": 0.85,
				"light_color": Color(1.0, 0.58, 0.18),
				"light_energy": 1.5,
			}
		"R3S_MIG":
			var b_mg := barrel_idx if barrel_idx >= 0 else _next_barrel(actor, 2)
			return {
				"fire_fx": "FX_SovietMigMissilesFire_Vet" if elite else "FX_SovietMigMissilesFire",
				"impact_fx": "FX_SOV_Mig_MissileImpact",
				"proj_model": "FX_RPG",
				"trail_ps": ["SovietV4Trail"],
				"trail_interval": 0.05,
				"muzzle_bone": "FX_WEAPON_%02d" % (b_mg + 1),
				"proj_scale": 0.95,
				"light_color": Color(1.0, 0.62, 0.22),
				"light_energy": 1.7,
			}
		"R3S_KIROV":
			return {
				"fire_fx": "",
				"impact_fx": "FX_SOV_KirovV4Explosion",
				"proj_model": "SUKirovBomb",
				"trail_ps": [],
				"muzzle_bone": "FX_WEAPON",
				"proj_scale": 1.5,
				"drop_bomb": true,
				"light_color": Color(1.0, 0.45, 0.12),
				"light_energy": 1.1,
			}
		"R3S_DESOL":
			if alt:
				return {
					"fire_fx": "",
					"impact_fx": "FX_SovietDesolatorBlatHit",
					"proj_model": "FXDesolatorBlatProjectile",
					"trail_ps": ["FXDesolatorBlatGunProjectileLight", "SovietToxicStreamDrip"],
					"trail_interval": 0.06,
					"muzzle_bone": "FX_GunBlast",
					"proj_scale": 0.85,
					"light_color": Color(0.45, 1.0, 0.22),
					"light_energy": 1.8,
				}
			return {
				"fire_fx": "FX_SovietDesolatorPrimaryFireVet" if elite else "",
				"stream_key": "R3S_DESOL",
				"stream_duration": 1.0,
				"muzzle_bone": "FX_Squirt_01",
				"invisible_proj": true,
			}
		"R3S_GRIND":
			return {"fire_fx": "FX_Sov_Grinder_Grind", "dmg_fx": "SOVIET_MORTAR", "muzzle_bone": "FX_Weapon_01", "tracer": ""}
		"R3S_BIKE":
			if alt:
				return {
					"fire_fx": "FX_SovietMortarLaunchVet" if elite else "FX_SovietMortarLaunch",
					"impact_fx": "FX_SOV_MortarCycle_MortarExplo1Vet" if elite else "FX_SOV_MortarCycle_MortarExplo1",
					"proj_model": "EXSovMortar",
					"trail_ps": ["SovietGrenadeTrailSlave"],
					"trail_interval": 0.06,
					"muzzle_bone": "FX_WEAPON_02",
					"proj_scale": 1.35,
					"light_color": Color(1.0, 0.62, 0.2),
					"light_energy": 1.4,
				}
			return {
				"fire_fx": "",
				"impact_fx": "FX_Soviet_MolCocktailBIGHitVet" if elite else "FX_Soviet_MolCocktailBIGHit",
				"proj_model": "SUMOLOTOV",
				"trail_ps": ["Soviet_Mol_BottleFX"],
				"trail_interval": 0.055,
				"muzzle_bone": "FX_WEAPON_01",
				"proj_scale": 1.35,
				"light_color": Color(1.0, 0.48, 0.12),
				"light_energy": 1.6,
			}
		"R3S_COIL":
			return {
				"fire_fx": "",
				"lightning_fx": "FX_TeslaBoatFire",
				"lightning_scale": 1.65,
				"dmg_fx": "SOVIET_TESLA",
				"muzzle_bone": "BONE_CONTACT_POINT_04",
				"invisible_proj": true,
			}
	return {}

static func on_fire(actor, target, weapon: Dictionary, muzzle: Vector2, barrel_idx: int = -1) -> Dictionary:
	var prof := profile_for(actor, weapon, barrel_idx)
	if prof.is_empty():
		return {}
	var world = _actor_world(actor)
	var b := bank()
	if not is_instance_valid(world) or b.is_empty():
		return prof
	var embarked: bool = actor is Unit and actor.embarked_in != null
	var bone := "" if embarked else str(prof.get("muzzle_bone", ""))
	if not embarked and actor is Unit and actor._ra3_model != null:
		var mdl = actor._ra3_model
		var cur_clip: String = str(mdl.clip_name) if "clip_name" in mdl else ""
		var in_atk := cur_clip.begins_with("ATK") or cur_clip.begins_with("MATK") or cur_clip.begins_with("SATK") or cur_clip.begins_with("WATK") or cur_clip == "BOAT_ATKB"
		if not in_atk or float(mdl.clip_time) >= 0.28:
			actor.special["cnc4_fire_seq"] = int(actor.special.get("cnc4_fire_seq", 0)) + 1
		if not in_atk and not (cur_clip in ["AIDA", "MAIDA", "SAIDA", "TAIDA", "WAIDA", "BOAT_AIDA"]) and actor.velocity.length_squared() < 4.0 and "rig" in mdl and mdl.rig != null:
			mdl._cnc4_moved = false
			mdl._cnc4_stop_hold = 0.0
			mdl._cnc4_blend_dur = 0.0
			mdl._cnc4_blend_pos.clear()
			mdl._cnc4_blend_rot.clear()
			mdl._cnc4_pose_valid = false
			mdl._sample(0.0)
			mdl.sync_pose(false, mdl._active_st3d)
		if not bone.is_empty() and mdl.has_method("bone_world"):
			var bkey := bone.to_upper()
			if "bone_indices" in mdl and mdl.bone_indices.has(bkey):
				muzzle = mdl.bone_world(bone)
	elif actor is Building and not bone.is_empty() and actor._cnc4_model != null and actor._cnc4_model.has_method("bone_world"):
		var bw_b: Vector2 = actor._cnc4_model.bone_world(bone)
		if bw_b.is_finite():
			muzzle = bw_b
	var stage_active := Ra3World3DStage.is_active_for(world)
	var aim_pos: Vector2
	if is_instance_valid(target):
		aim_pos = target.global_position if stage_active else TankFX.hit_point(target)
	else:
		aim_pos = muzzle + Vector2.RIGHT * 64.0
	var heading: float
	if stage_active and is_instance_valid(target) and actor is Unit and muzzle.distance_squared_to(aim_pos) <= 16.0:
		heading = float(actor.turret_angle)
	elif muzzle.distance_squared_to(aim_pos) > 1.0:
		heading = muzzle.direction_to(aim_pos).angle()
	else:
		heading = float(actor.turret_angle) if actor is Unit else 0.0
	var fx_actor = null if embarked else actor
	if DisplayServer.get_name() != "headless":
		var ffx := str(prof.get("fire_fx", ""))
		if not ffx.is_empty():
			TankFX.event_from(world, muzzle, ffx, b, ROOT_FX, heading, fx_actor, bone, false)
		var lfx := str(prof.get("lightning_fx", ""))
		if not lfx.is_empty() and is_instance_valid(target):
			var wsc := float(prof.get("lightning_scale", 1.0))
			TankBeam.spawn_custom(world, fx_actor, target, muzzle, bone, b, ROOT_FX, [], lfx, -1.0, wsc)
			if _actor_id(actor) == "R3S_COIL":
				# Coil fires a heavier dual-strand Tesla arc
				TankBeam.spawn_custom(world, fx_actor, target, muzzle, bone, b, ROOT_FX, [], lfx, -1.0, wsc * 0.8)
		var lkey := str(prof.get("laser_key", ""))
		if not lkey.is_empty() and b.get("lasers", {}).has(lkey) and is_instance_valid(target):
			var is_leech := bool(prof.get("leech_beam", false))
			var dur_sec := float(prof.get("laser_duration", 0.5))
			var reused := false
			if is_leech and is_instance_valid(actor) and actor.has_meta(&"ra3_leech_beam"):
				var prev = actor.get_meta(&"ra3_leech_beam")
				if is_instance_valid(prev) and not prev.is_queued_for_deletion():
					var prev_tgt = prev.target.get_ref() if prev.target != null else null
					if prev_tgt == target:
						prev.age = 0.0
						prev.custom_duration = dur_sec
						reused = true
					else:
						prev.queue_free()
			if not reused:
				var beam_node = TankBeam.spawn_custom(world, fx_actor, target, muzzle, bone, b, ROOT_FX, b.lasers[lkey], "", dur_sec, 1.0)
				if beam_node != null and is_leech:
					beam_node.leech_mode = true
					beam_node.material = preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.35)
					if is_instance_valid(actor):
						actor.set_meta(&"ra3_leech_beam", beam_node)
		var skey := str(prof.get("stream_key", ""))
		if not skey.is_empty() and b.get("streams", {}).has(skey) and is_instance_valid(target):
			Ra3SovietStreamFx.spawn(world, fx_actor, target, muzzle, bone, b.streams[skey], float(prof.get("stream_duration", 0.65)))
	var meta := prof.duplicate(true)
	meta["actor_id"] = _actor_id(actor)
	meta["muzzle_bone"] = bone
	meta["muzzle_origin"] = muzzle
	meta["heading"] = heading
	meta["elite"] = _actor_elite(actor)
	return meta

static func on_fire_leeched(actor, target, spec: Dictionary, muzzle: Vector2) -> Dictionary:
	var lname := str(spec.get("name", ""))
	var elite := _actor_elite(actor)
	var prof: Dictionary
	match lname:
		"Leech_V4Rocket":
			prof = {
				"fire_fx": "FX_V4MissileFire_Vet" if elite else "FX_V4MissileFire",
				"impact_fx": "FX_SOV_V4Explosion_Vet" if elite else "FX_SOV_V4Explosion",
				"proj_model": "SUAntiStructureVehicle_Missle",
				"trail_ps": ["SovietShipV4TrailFire", "SovietShipV4TrailSmoke"],
				"trail_interval": 0.06,
				"muzzle_bone": "FX_Weapon_06",
				"proj_scale": 0.9,
				"light_color": Color(1.0, 0.56, 0.16),
				"light_energy": 1.8,
			}
		"Leech_FlakMissile", "Leech_StrikerMissile", "Leech_IFVMissile":
			prof = {
				"fire_fx": "FX_SOV_Hind_MissleFire",
				"impact_fx": "FX_SOV_Mig_MissileImpact",
				"proj_model": "FX_RPG",
				"trail_ps": ["SovietV4Trail"],
				"trail_interval": 0.06,
				"muzzle_bone": "FX_Weapon_03",
				"proj_scale": 0.85,
				"light_color": Color(1.0, 0.62, 0.22),
				"light_energy": 1.5,
			}
		"Leech_TeslaCoil":
			prof = {
				"fire_fx": "",
				"lightning_fx": "FX_TeslaBoatFire_Vet" if elite else "FX_TeslaBoatFire",
				"lightning_scale": 1.0,
				"dmg_fx": "SOVIET_TESLA",
				"muzzle_bone": "FX_Weapon_03",
				"invisible_proj": true,
			}
		"Leech_PrismCannon", "Leech_LaserCannon", "Leech_BeamWeapon":
			prof = {
				"fire_fx": "FX_SovietTankGun",
				"dmg_fx": "SOVIET_TESLA",
				"muzzle_bone": "FX_Weapon_03",
				"tracer": "sniper",
			}
		"Leech_FlakCannon", "Leech_AlliedAntiAir_PhalanxGun":
			prof = {
				"fire_fx": "FX_SovBatteryFire",
				"dmg_fx": "SOVIET_FLAK",
				"muzzle_bone": "FX_Weapon_03",
				"tracer": "flak",
			}
		"Leech_AutoCannon":
			prof = {
				"fire_fx": "FX_MuzzleSovietSickle",
				"dmg_fx": "SOVIET_MACHINEGUN",
				"muzzle_bone": "FX_Weapon_03",
				"tracer": "autocannon",
			}
		_:
			prof = {
				"fire_fx": "FX_SovietTankGun_Vet" if elite else "FX_SovietTankGun",
				"impact_fx": "FX_TankImpactMed",
				"dmg_fx": "SOVIET_CANNON",
				"muzzle_bone": "FX_Weapon_03",
				"tracer": "cannon",
			}
	var world = _actor_world(actor)
	var b := bank()
	var aim_pos: Vector2 = TankFX.hit_point(target) if is_instance_valid(target) else (muzzle + Vector2.RIGHT * 64.0)
	var heading := muzzle.direction_to(aim_pos).angle() if muzzle.distance_squared_to(aim_pos) > 1.0 else (float(actor.turret_angle) if actor is Unit else 0.0)
	var bone := str(prof.get("muzzle_bone", "FX_Weapon_03"))
	if DisplayServer.get_name() != "headless" and is_instance_valid(world) and not b.is_empty():
		var ffx := str(prof.get("fire_fx", ""))
		if not ffx.is_empty():
			TankFX.event_from(world, muzzle, ffx, b, ROOT_FX, heading, actor, bone, false)
		var lfx := str(prof.get("lightning_fx", ""))
		if not lfx.is_empty() and is_instance_valid(target):
			TankBeam.spawn_custom(world, actor, target, muzzle, bone, b, ROOT_FX, [], lfx, -1.0, float(prof.get("lightning_scale", 1.0)))
	var meta := prof.duplicate(true)
	meta["actor_id"] = _actor_id(actor)
	meta["muzzle_origin"] = muzzle
	meta["heading"] = heading
	meta["elite"] = elite
	return meta

static func play_fx(world, point: Vector2, fx_id: String, heading: float = 0.0, actor = null, bone: String = "", world_pos_3d: Vector3 = Vector3.INF) -> bool:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world) or fx_id.is_empty():
		return false
	if fx_id == "FX_SovietPilotSnipeFire" and is_instance_valid(actor) and Ra3World3DStage.is_active_for(world):
		world.stage_3d.flash_pilot_snipe(actor)
	var b := bank()
	if not b.get("effects", {}).has(fx_id):
		return false
	TankFX.event_from(world, point, fx_id, b, ROOT_FX, heading, actor, bone, false, false, Vector3.INF, world_pos_3d)
	return true

static func play_damage_fx(world, target, point: Vector2, dmg_type: String, heading: float = 0.0, world_pos_3d: Vector3 = Vector3.INF) -> bool:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world) or dmg_type.is_empty():
		return false
	var b := bank()
	var dmg_map: Dictionary = b.get("damage", {})
	var group := "FactionStructureDamageFX" if (is_instance_valid(target) and target is Building) else "VehicleDamageFX"
	if is_instance_valid(target) and target is Unit:
		if AlliedAbilities.infantry(target):
			group = "InfantryDamageFX"
		elif target.is_air_target():
			group = "AircraftDamageFX"
	var grp_dict: Dictionary = dmg_map.get(group, {})
	if not grp_dict.has(dmg_type):
		grp_dict = dmg_map.get("VehicleDamageFX", {})
	if not grp_dict.has(dmg_type):
		return false
	var rules: Dictionary = grp_dict[dmg_type]
	var fx_id := str(rules.get("MajorFX", ""))
	if rules.has("RearFX") and is_instance_valid(target) and target is Unit:
		var ang := absf(angle_difference(target.hull_angle, heading + PI))
		if ang > 3.0 * PI * 0.25:
			fx_id = str(rules.RearFX)
		elif ang > PI * 0.25 and rules.has("SideFX"):
			fx_id = str(rules.SideFX)
	if fx_id.is_empty() or fx_id == "FX_None":
		return false
	return play_fx(world, point, fx_id, heading, null, "", world_pos_3d)

static func on_impact(world, point: Vector2, target, meta: Dictionary, heading: float = 0.0, ground_point: Vector2 = Vector2.INF, impact_lift: float = 0.0) -> bool:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world) or meta.is_empty():
		return true
	var fx_point := point
	var pos_3d := Vector3.INF
	if Ra3World3DStage.is_active_for(world):
		var gpos: Vector2 = target.global_position if is_instance_valid(target) else (ground_point if ground_point.is_finite() else point)
		var lift_px := float(target._visual_lift()) if (is_instance_valid(target) and target is Unit and (target.is_air or target.is_air_target())) else impact_lift
		var lift_3d := maxf(2.0, lift_px / maxf(0.01, float(world.stage_3d.world_px_per_3d))) if lift_px > 1.0 else (2.2 if (is_instance_valid(target) and target is Building) else 1.2)
		fx_point = gpos
		pos_3d = world.stage_3d.world_2d_to_3d(gpos, true, lift_3d)
	var played := false
	var ifx := str(meta.get("impact_fx", ""))
	if not is_instance_valid(target) and meta.has("ground_impact"): ifx = str(meta.ground_impact)
	if not ifx.is_empty():
		played = play_fx(world, fx_point, ifx, heading, null, "", pos_3d) or played
	var dfx := str(meta.get("dmg_fx", ""))
	if not dfx.is_empty():
		played = play_damage_fx(world, target, fx_point, dfx, heading, pos_3d) or played
	return played or bool(meta.get("invisible_proj", false))

static func spawn_laser(world, actor, target, laser_key: String, muzzle: Vector2, bone: String, duration_sec: float = 0.4, w_scale: float = 1.0):
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world):
		return null
	var b := bank()
	if not b.get("lasers", {}).has(laser_key):
		return null
	return TankBeam.spawn_custom(world, actor, target, muzzle, bone, b, ROOT_FX, b.lasers[laser_key], "", duration_sec, w_scale)

static func spawn_lightning(world, actor, victim_or_point, muzzle: Vector2, bone: String, fx_id: String = "FX_TeslaBoatFire", w_scale: float = 1.0):
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world):
		return null
	var b := bank()
	if not b.get("effects", {}).has(fx_id):
		return null
	return TankBeam.spawn_custom(world, actor, victim_or_point, muzzle, bone, b, ROOT_FX, [], fx_id, -1.0, w_scale)

static func spawn_particle_burst(world, point: Vector2, ps_ids: Array, heading: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world) or ps_ids.is_empty():
		return
	var b := bank()
	var entries: Array = []
	for pid in ps_ids:
		if b.get("particles", {}).has(str(pid)):
			entries.append({"tag": "ParticleSystem", "attrs": {"Particle": str(pid), "OrientToObject": "true"}})
	if not entries.is_empty():
		TankFX.emit_entries_from(world, point, entries, b, ROOT_FX, heading, true, null, "", false)

static func tick_projectile_trail(pr: Projectile, dt: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var meta: Dictionary = pr.splinters.get("ra3_sov_fx", {})
	if meta.is_empty():
		return
	var trail_ps: Array = meta.get("trail_ps", [])
	if trail_ps.is_empty():
		return
	var acc := float(pr.splinters.get("_r3s_trail_t", 0.0)) + dt
	var interval := maxf(0.04, float(meta.get("trail_interval", 0.06)))
	if acc < interval:
		pr.splinters["_r3s_trail_t"] = acc
		return
	pr.splinters["_r3s_trail_t"] = fmod(acc, interval)
	var parent := pr.get_parent()
	var world = parent.get_parent() if parent != null else null
	if world is Battle:
		spawn_particle_burst(world, pr.global_position, trail_ps, pr._heading.angle())

# --- 3D Stage Native W3D Projectile Mounting ---
static func _load_proj_model(model_id: String) -> Array:
	if _proj_cache.has(model_id):
		return _proj_cache[model_id]
	var path := ROOT_FX + "projectiles/" + model_id.to_lower() + ".json"
	if not FileAccess.file_exists(path):
		_proj_cache[model_id] = []
		return []
	var doc = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (doc is Dictionary):
		_proj_cache[model_id] = []
		return []
	var out: Array = []
	for part: Dictionary in doc.get("pieces", []):
		out.append({"mesh": GunshipMat.make_mesh(part), "part": part})
	_proj_cache[model_id] = out
	return out

static func _proj_material(model_id: String, piece_idx: int, part: Dictionary) -> Material:
	var key := "%s:%d" % [model_id, piece_idx]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var native_mat: Dictionary = part.get("material", {})
	var shader_l := str(native_mat.get("shader", "")).to_lower()
	var textures: Dictionary = part.get("textures", {})
	var mat: Material
	if "defaultw3d" in shader_l or "muzzleflash" in shader_l:
		mat = GunshipMat.create(native_mat, textures, ROOT_FX)
	elif shader_l.begins_with("objects") and textures.has("DiffuseTexture"):
		var surface := ShaderMaterial.new()
		var mesh_part := {"native_material":native_mat, "material":textures, "name":model_id}
		preload("res://scripts/render/ra3_surface.gd").setup_ra3_surface(surface, mesh_part, ROOT_FX, Color.WHITE)
		surface.set_shader_parameter("recolor_enabled", false)
		mat = surface
	else:
		var std := StandardMaterial3D.new()
		std.cull_mode = BaseMaterial3D.CULL_DISABLED
		var diff_file := str(textures.get("DiffuseTexture", textures.get("Texture_0", "")))
		if not diff_file.is_empty():
			var dtex := tex(diff_file)
			if dtex != null:
				std.albedo_texture = dtex
		var nrm_file := str(textures.get("NormalMap", ""))
		if not nrm_file.is_empty():
			var ntex := tex(nrm_file)
			if ntex != null:
				std.normal_enabled = true
				std.normal_texture = ntex
		std.metallic = 0.42
		std.roughness = 0.36
		std.emission_enabled = true
		std.emission = Color(0.22, 0.22, 0.22)
		std.emission_energy_multiplier = 0.45
		mat = std
	_mat_cache[key] = mat
	return mat

static func mount_3d_projectile(root: Node3D, model_id: String, world_scale: float, meta: Dictionary = {}) -> bool:
	var pieces := _load_proj_model(model_id)
	if pieces.is_empty():
		return false
	var holder := Node3D.new()
	holder.name = "MeshHolder"
	var sc := world_scale * float(meta.get("proj_scale", 1.0))
	holder.scale = Vector3.ONE * sc
	if VERTICAL_MODELS.has(model_id):
		# Original mesh points along +Y; rotate so nose points along +X forward flight axis
		holder.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	root.add_child(holder)
	for i in pieces.size():
		var entry: Dictionary = pieces[i]
		var mi := MeshInstance3D.new()
		mi.mesh = entry.mesh
		mi.material_override = _proj_material(model_id, i, entry.part)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
	if SPIN_MODELS.has(model_id):
		root.set_meta(&"r3s_spin", model_id)
	var lcol = meta.get("light_color", null)
	if lcol is Color:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 24.0 * world_scale
		lamp.light_color = lcol
		lamp.light_energy = float(meta.get("light_energy", 1.4))
		root.add_child(lamp)
	return true

static func mount_3d_tracer(root: Node3D, tracer_style: String, world_scale: float, elite: bool) -> void:
	var length := 14.0
	var half_w := 2.6
	var tint := Color(1.0, 0.86, 0.48, 1.0)
	var tex_name := "FXMuzzle"
	match tracer_style:
		"bullet":
			length = 11.0; half_w = 1.8; tint = Color(1.0, 0.88, 0.52, 1.0); tex_name = "FXStreak"
		"autocannon":
			length = 15.0; half_w = 2.6; tint = Color(1.0, 0.72, 0.28, 1.0); tex_name = "FXStreak"
		"flak":
			length = 13.0; half_w = 3.2; tint = Color(1.0, 0.60, 0.22, 1.0); tex_name = "FXMuzzle"
		"cannon":
			length = 18.0; half_w = 3.8; tint = Color(1.0, 0.78, 0.34, 1.0); tex_name = "FXMuzzle"
		"sniper":
			length = 28.0; half_w = 2.2; tint = Color(1.0, 0.94, 0.72, 1.0); tex_name = "FXStreak"
	if elite:
		tint = Color(1.0, 0.55, 0.25, 1.0)
	var key := "tracer:%s:%s" % [tracer_style, "1" if elite else "0"]
	var mat: ShaderMaterial
	if _mat_cache.has(key):
		mat = _mat_cache[key]
	else:
		mat = ShaderMaterial.new()
		mat.shader = Cnc4Projectile3D._get_fx_shader()
		var t := tex(tex_name)
		if t == null:
			t = tex("FXFire01")
		if t != null:
			mat.set_shader_parameter("albedo_tex", t)
		mat.set_shader_parameter("tint", tint)
		_mat_cache[key] = mat
	var mkey := "mesh:tracer:%s" % tracer_style
	var mesh: ArrayMesh
	if _mat_cache.has(mkey):
		mesh = _mat_cache[mkey]
	else:
		mesh = preload("res://scripts/world/ra3_stage_projectiles.gd")._build_crossed_strip_mesh(length, half_w)
		_mat_cache[mkey] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.scale = Vector3.ONE * world_scale
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

# Bounded to 32 views per installed model. Keep the 3D stage on the original rig.
const VIEW_COUNT := 32
static var _views: Dictionary = {}
static var _view_ratio := -1.0

static func _iso_diffuse(part: Dictionary, file: String) -> Texture2D:
	var flags: Dictionary = part.material.get("constants", {})
	if flags.get("AlphaTestEnable",true) or int(flags.get("BlendMode",-1)) != 0:
		return tex(file)
	# Opaque BasicW3D uses diffuse alpha as auxiliary data, not transparency.
	var key := "opaque/" + file
	if not _tex_cache.has(key):
		var image := tex(file).get_image()
		if image.is_compressed(): image.decompress()
		image.convert(Image.FORMAT_RGB8)
		_tex_cache[key] = ImageTexture.create_from_image(image)
	return _tex_cache[key]

static func projectile_view(model: String, heading: float) -> Dictionary:
	if not bank().projectile_models.has(model): return {}
	if _view_ratio != Iso.K:
		_views.clear()
		_view_ratio = Iso.K
	var sector := posmod(roundi(heading * VIEW_COUNT / TAU), VIEW_COUNT)
	var key := model + ":" + str(sector)
	if _views.has(key): return _views[key]
	var pieces := _load_proj_model(model)
	if pieces.is_empty(): return {}
	# First piece is the opaque body. The emissive trail uses ParticleSysBone.
	var source: Array = pieces[0].mesh.surface_get_arrays(0)
	var textures: Dictionary = pieces[0].part.textures
	var file := str(textures.get("DiffuseTexture", textures.get("Texture_0", "")))
	if file.is_empty(): return {}
	var projected := PackedVector2Array()
	var depths := PackedFloat32Array()
	var axis := Vector2.from_angle(TAU * sector / VIEW_COUNT)
	var elevation := sqrt(maxf(0.0,1.0 - Iso.K * Iso.K))
	for v: Vector3 in source[Mesh.ARRAY_VERTEX]:
		if VERTICAL_MODELS.has(model): v = Vector3(v.y,-v.x,v.z)
		var ground := axis * v.x + Vector2(-axis.y,axis.x) * v.z
		projected.append(Vector2(ground.x,ground.y * Iso.K - v.y * elevation))
		depths.append(ground.y * elevation + v.y * Iso.K)
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var faces := []
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		faces.append([depths[a]+depths[b]+depths[c],a,b,c])
	faces.sort_custom(func(a,b): return a[0] < b[0])
	var sorted := PackedInt32Array()
	for face in faces:
		sorted.append_array(PackedInt32Array([face[1],face[2],face[3]]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = projected
	arrays[Mesh.ARRAY_TEX_UV] = source[Mesh.ARRAY_TEX_UV]
	arrays[Mesh.ARRAY_INDEX] = sorted
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_views[key] = {"mesh":mesh,"texture":_iso_diffuse(pieces[0].part,file)}
	return _views[key]

# --- 2D Stage Projectile Drawing ---
static func draw_projectile_2d(pr: Projectile, lift: float) -> bool:
	var meta: Dictionary = pr.splinters.get("ra3_sov_fx", {})
	if meta.is_empty():
		return false
	if bool(meta.get("invisible_proj", false)):
		return true
	var dir := Iso.dir(pr._heading)
	if dir.length_squared() < 0.0001:
		dir = Vector2.RIGHT
	else:
		dir = dir.normalized()
	var side := dir.orthogonal()
	var pos := Vector2(0.0, lift)
	var model := str(meta.get("proj_model", ""))
	var tracer := str(meta.get("tracer", ""))
	if not model.is_empty():
		var view := projectile_view(model, pr._heading.angle() - Iso.eff_angle())
		if not view.is_empty():
			var scale_px := float(meta.get("proj_scale",1.0))
			var tint := Color.WHITE
			if model == "FXDesolatorBlatProjectile":
				var constants: Dictionary = _load_proj_model(model)[0].part.material.constants
				var rgb: Array = constants.ColorEmissive
				tint = Color(rgb[0], rgb[1], rgb[2]) * float(constants.EmissiveHDRMultipler[0])
				tint.a = 1.0
			pr.draw_mesh(view.mesh, view.texture, Transform2D(0.0,Vector2.ONE * scale_px,0.0,pos), tint)
			return true
	elif not tracer.is_empty():
		var tlen := 26.0 if tracer == "sniper" else (18.0 if tracer == "cannon" else 13.0)
		var twid := 2.8 if tracer == "cannon" else (2.2 if tracer in ["flak", "autocannon"] else 1.6)
		var tcol := Color(1.0, 0.94, 0.70, 0.95) if tracer == "sniper" else (Color(1.0, 0.78, 0.32, 0.95) if tracer == "cannon" else Color(1.0, 0.68, 0.26, 0.90))
		pr.draw_line(pos - dir * tlen, pos + dir * 3.0, Color(tcol.r, tcol.g, tcol.b, 0.35), twid * 2.2, true)
		pr.draw_line(pos - dir * (tlen * 0.75), pos + dir * 3.0, tcol, twid, true)
		return true
	return false

# --- Native StreamDraw Renderer for SovietDesolatorInfantry ---
class Ra3SovietStreamFx extends Node2D:
	var battle: Battle
	var source_ref: WeakRef
	var target_ref: WeakRef
	var muzzle_bone: String = "FX_Squirt_01"
	var start_pos: Vector2
	var end_pos: Vector2
	var age: float = 0.0
	var duration: float = 0.65
	var stream_tex: Texture2D
	var stream_mat: ShaderMaterial
	var tube_sides := 4
	var radius_px := 2.25
	var arc_factor := 0.0625
	var uv_size := 150.0
	var flow_speed := 150.0
	var drip_timer: float = 0.0
	var spec: Dictionary = {}

	static func spawn(world: Battle, actor, target, muzzle: Vector2, bone: String, stream_spec: Dictionary, dur: float) -> Ra3SovietStreamFx:
		if DisplayServer.get_name() == "headless" or not is_instance_valid(world) or not is_instance_valid(world.effects_root):
			return null
		var node := Ra3SovietStreamFx.new()
		node.battle = world
		node.source_ref = weakref(actor) if is_instance_valid(actor) else null
		node.target_ref = weakref(target) if is_instance_valid(target) else null
		node.muzzle_bone = bone
		node.start_pos = muzzle
		node.end_pos = TankFX.hit_point(target) if is_instance_valid(target) else muzzle + Vector2.RIGHT * 90.0
		node.duration = maxf(0.15, dur)
		node.spec = stream_spec
		var maps: Array = stream_spec.get("maps", [])
		var tname := str(maps[0]) if not maps.is_empty() else "FXCorrupterStream.png"
		node.stream_tex = Ra3SovietWeaponFx.tex(tname)
		var attrs: Dictionary = stream_spec.get("attrs", {})
		# The RA3 map uses 1.5 world pixels per EA distance unit.
		node.radius_px = float(attrs.get("TubeRadius", 1.5)) * 1.5
		node.arc_factor = float(attrs.get("ArcHeightFactor", 0.0625))
		node.uv_size = maxf(1.0, float(attrs.get("UVWorldSize", 100.0)) * 1.5)
		node.flow_speed = float(attrs.get("Velocity", 100.0)) * 1.5
		node.tube_sides = maxi(3, int(attrs.get("NumTubeSides", 4)))
		node.stream_mat = ShaderMaterial.new()
		node.stream_mat.shader = preload("res://shaders/ra3_stream.gdshader")
		node.material = node.stream_mat
		world.effects_root.add_child(node)
		node.add_to_group("reaper_particles")
		return node

	func _process(dt: float) -> void:
		if not is_instance_valid(battle) or battle.paused:
			return
		var step := BattleClock.native_visual_delta(dt)
		age += step
		if age >= duration:
			queue_free()
			return
		var actor = source_ref.get_ref() if source_ref != null else null
		if not AlliedAbilities.alive(actor) or actor.special.get("t1_mode", false):
			queue_free()
			return
		stream_mat.set_shader_parameter("seconds", age)
		start_pos = current_origin()
		var target = target_ref.get_ref() if target_ref != null else null
		if AlliedAbilities.alive(target):
			end_pos = TankFX.hit_point(target)
		visible = battle.position_visible_to("ally", start_pos) or battle.position_visible_to("ally", end_pos)
		drip_timer += step
		if visible and drip_timer >= 0.14:
			drip_timer = 0.0
			var fraction := randf_range(0.45, 0.95)
			var mid := start_pos.lerp(end_pos, fraction)
			mid.y -= 4.0 * fraction * (1.0 - fraction) * start_pos.distance_to(end_pos) * arc_factor
			Ra3SovietWeaponFx.spawn_particle_burst(battle, mid, spec.particles)
		queue_redraw()

	# Animation can advance after _process and before the canvas is drawn.
	func current_origin() -> Vector2:
		var actor = source_ref.get_ref() if source_ref != null else null
		if not AlliedAbilities.alive(actor):
			return start_pos
		var model = actor._ra3_model
		if is_instance_valid(model) and model.bone_indices.has(muzzle_bone.to_upper()):
			return model.bone_world(muzzle_bone)
		return actor._weapon_muzzle()

	func _draw() -> void:
		if stream_tex == null:
			return
		Iso.begin(self)
		start_pos = current_origin()
		var a := Iso.dir(to_local(start_pos))
		var b := Iso.dir(to_local(end_pos))
		draw_stream(get_canvas_item(), a, b, 1.0)

	func draw_stream(item: RID, a: Vector2, b: Vector2, scale_px: float) -> void:
		if a.distance_squared_to(b) < 4.0:
			return
		var length := start_pos.distance_to(end_pos)
		var height := length * arc_factor * scale_px
		var fade := clampf((duration - age) / 0.15, 0.0, 1.0)
		var color := Color(1.0, 1.0, 1.0, fade)
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var indices := PackedInt32Array()
		const SEGMENTS := 16
		for i in SEGMENTS + 1:
			var u := float(i) / SEGMENTS
			var center := a.lerp(b, u) + Vector2.UP * (4.0 * u * (1.0 - u) * height)
			var tangent := b - a + Vector2.UP * (4.0 * (1.0 - 2.0 * u) * height)
			var offset := tangent.normalized().orthogonal() * radius_px * scale_px
			var v := (u * length - age * flow_speed) / uv_size
			# Project the camera-facing half of the tube. Back faces are culled in Stream.fx.
			var faces := maxi(1, tube_sides / 2)
			var stride := faces + 1
			for face in stride:
				var t := float(face) / faces
				points.append(center - offset * cos(PI * t))
				uv.append(Vector2(t * 0.5, v))
				if i > 0 and face > 0:
					var k := i * stride + face
					indices.append_array(PackedInt32Array([k-stride-1, k-stride, k-1, k-1, k-stride, k]))
		RenderingServer.canvas_item_set_default_texture_repeat(item, RenderingServer.CANVAS_ITEM_TEXTURE_REPEAT_ENABLED)
		RenderingServer.canvas_item_add_triangle_array(item, indices, points, PackedColorArray([color]), uv, PackedInt32Array(), PackedFloat32Array(), stream_tex.get_rid())
