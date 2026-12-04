extends RefCounted

# EA slot order. Angles in degrees, counterclockwise positive in the model.
# [neutral, clockwise, counterclockwise, turn rate, yaw bone, launch prefix, ports]
const SICKLE := [[0,120,120,180,"B_TURRET03","B_FX01",0],
	[240,120,120,180,"B_TURRET01","B_FX02",0],
	[120,120,120,180,"B_TURRET02","B_FX03",0]]
const MAIN := [
	[0,180,180,100,"ATTACHGUN01_B_TURRET01","ATTACHGUN01_FXMUZZLE",3],
	[0,60,160,100,"ATTACHGUN02_B_TURRET01","ATTACHGUN02_FXMUZZLE",3],
	[0,120,60,100,"ATTACHGUN03_B_TURRET01","ATTACHGUN03_FXMUZZLE",3]]
const AUX := {
	"C4GDI_KODIAK":[
		[0,125,135,200,"ATTACHFRONTAA_B_TURRET","ATTACHFRONTAA_FXMUZZLEAA",2],
		[45,105,90,200,"ATTACHLEFTAA_B_TURRET","ATTACHLEFTAA_FXMUZZLEAA",2],
		[180,180,180,200,"ATTACHBACKAA_B_TURRET","ATTACHBACKAA_FXMUZZLEAA",2]],
	"C4GDI_MASTODON":[[75,180,180,300,"B_TURRET06","AA_L_",2],[-75,180,180,300,"B_TURRET07","AA_R_",2]],
	"C4GDI_MAMMOTH":[[0,20,180,200,"","FXROCKETWEAPON",2],[0,180,20,200,"","FXROCKETUPGRADE",2]]}
const PD := [[0,45,100,200,"GAP_LASER_02_TURRET","GAP_LASER_02",0],
	[0,100,45,200,"GAP_LASER_05_TURRET","GAP_LASER_05",0],
	[90,40,100,200,"GAP_LASER_03_TURRET","GAP_LASER_03",0],
	[-90,100,40,200,"GAP_LASER_04_TURRET","GAP_LASER_04",0]]
const TOP := [0,180,180,300,"T2_TURRET","FXTURRETTOP",2]
const BOTTOM := [180,180,180,300,"T2_TURRET02","FXTURRETBOTTOM",2]
const MG := [0,180,180,50,"TURRET02","FXMG",1]
const ROCKET := [0,5,5,50,"","FXAA",2]

static func bearing(unit, target, slot: Array) -> float:
	var base: float = unit.hull_angle if unit is Unit else unit.cnc4_world_angle()
	if slot[5] in ["FXMG","FXAA"]:
		if unit is Unit: base = unit.turret_angle
		elif is_instance_valid(unit.attack_target): base = unit.global_position.angle_to_point(unit.attack_target.global_position)
	return wrapf(rad_to_deg(base - unit.global_position.angle_to_point(target.global_position)) - slot[0],-180.0,180.0)

static func inside(unit,target,slot: Array) -> bool:
	if slot.is_empty(): return true
	var a := bearing(unit,target,slot)
	return a >= -slot[1]-0.001 and a <= slot[2]+0.001

static func track(unit,slot: Array,target,delta: float) -> void:
	if slot.is_empty() or slot[4] == "": return
	var goal := bearing(unit,target,slot) if is_instance_valid(target) else 0.0
	unit.special.get_or_add("mount_goals",{})[slot[4]] = goal
	advance(unit,slot,delta)

static func advance(unit,slot: Array,delta: float) -> void:
	if slot.is_empty() or slot[4] == "": return
	var angles: Dictionary = unit.special.get_or_add("mount_yaws",{})
	var goal := float(unit.special.get("mount_goals",{}).get(slot[4],0.0))
	var old := float(angles.get(slot[4],slot[0]))-float(slot[0])
	if slot[1]+slot[2] >= 360:
		goal = old + wrapf(goal-old,-180.0,180.0)
	else:
		goal = clampf(goal,-slot[1],slot[2])
	angles[slot[4]] = float(slot[0])+wrapf(move_toward(old,goal,delta*slot[3]),-180.0,180.0)

static func port(slot: Array,index: int) -> String:
	return slot[5] if slot[6] == 0 else slot[5]+"%02d" % (1+index%int(slot[6]))

static func muzzle(unit, bone: String, fallback: Vector2) -> Vector2:
	var model = unit._ra3_model if unit is Unit else unit._cnc4_model
	if model != null and model.rig != null and model.bone_indices.has(bone):
		var point: Vector2 = model.bone_world(bone)
		if point.is_finite(): return point
	return fallback

static var _EMPTY_FOG := PackedByteArray()

static func choose(unit,world,gun: Dictionary,slot: Array,used: Array,assigned):
	var is_u := unit is Unit
	if is_u and unit.fire_stance == "none" and not unit.attack_ordered: return null
	var forced: bool = is_u and unit.attack_ordered
	if is_instance_valid(assigned) and (forced or not used.has(assigned)) and inside(unit,assigned,slot) and valid(unit,assigned,gun):
		if forced or is_same(gun,unit.weapon): return assigned
	if is_u and unit.fire_stance == "none": return null
	var can_ag: bool = gun.get("ra2_ag", true)
	var can_aa: bool = gun.get("ra2_aa", false)
	if not can_ag and not can_aa: return null
	var gun_range: float = float(gun.range)
	var upos: Vector2 = unit.global_position
	var best = null
	var score := -INF
	var api = NativeRuntime.api
	var my_slot: int = unit._side_slot if (is_u or unit is Building) else -1
	if api != null and world is Battle and my_slot >= 0:
		var bw: Battle = world
		var pf := Engine.get_physics_frames()
		if bw.ensure_native_spatial(pf) and (not can_ag or bw.ensure_native_spatial_buildings(pf)):
			var tbs: PackedInt32Array = BattleRequest._team_by_slot
			var my_team: int = tbs[my_slot] if my_slot < tbs.size() else -1
			var ids: PackedInt32Array = api.spatial_query_enemies(
				upos.x, upos.y, gun_range + 96.0, gun_range + 32.0,
				my_slot, my_team, not can_ag, false, not can_aa,
				_EMPTY_FOG, 0, 0.0, 0.0)
			var sp_units: Array = bw._native_spatial_units
			var sp_bldgs: Array = bw._native_spatial_buildings
			var u_sz := sp_units.size()
			var b_sz := sp_bldgs.size()
			var has_used := not used.is_empty()
			for k in ids.size():
				var idx: int = ids[k]
				var cand
				var air := false
				if idx >= 0:
					if idx >= u_sz: continue
					cand = sp_units[idx]
					if not is_instance_valid(cand): continue
					var cu: Unit = cand
					if cu._dead or cu.hp <= 0.0 or cu.is_queued_for_deletion(): continue
					air = cu.is_air_target()
					if not (can_aa if air else can_ag): continue
					var d: float = upos.distance_to(cu.global_position)
					if d > gun_range + cu.radius: continue
					var value := (2000.0 if air else 0.0) - d - (5000.0 if has_used and used.has(cu) else 0.0)
					if value > score and inside(unit, cu, slot) and valid(unit, cu, gun):
						best = cu
						score = value
				else:
					var bi: int = ~idx
					if bi >= b_sz: continue
					cand = sp_bldgs[bi]
					if not is_instance_valid(cand): continue
					var cb: Building = cand
					if cb._dead or cb.hp <= 0.0 or cb.is_queued_for_deletion(): continue
					var d: float = upos.distance_to(cb.global_position)
					if d > gun_range + cb.radius: continue
					var value := -d - (5000.0 if has_used and used.has(cb) else 0.0)
					if value > score and inside(unit, cb, slot) and valid(unit, cb, gun):
						best = cb
						score = value
			return best
	var has_used_fb := not used.is_empty()
	for population in [world.units,world.buildings]:
		var is_bpop := is_same(population,world.buildings)
		if is_bpop and not can_ag: continue
		for cand in population:
			if not AlliedAbilities.alive(cand) or BattleRequest.friendly(cand.side,unit.side): continue
			var air: bool = not is_bpop and cand is Unit and cand.is_air_target()
			if not (can_aa if air else can_ag): continue
			var d: float = upos.distance_to(cand.global_position)
			if d > gun_range + cand.radius: continue
			var value := (2000.0 if air else 0.0) - d - (5000.0 if has_used_fb and used.has(cand) else 0.0)
			if value > score and inside(unit,cand,slot) and valid(unit,cand,gun):
				best = cand
				score = value
	return best

static func valid(unit,target,gun: Dictionary) -> bool:
	if target is Unit and target.is_air_target():
		if not gun.get("ra2_aa",false): return false
	elif not gun.get("ra2_ag",true): return false
	if unit is Building:
		return unit.global_position.distance_squared_to(target.global_position) <= float(gun.range) ** 2 and unit._valid_weapon_target(target)
	return unit._weapon_target_valid(target,gun)
