extends RefCounted
## SovietAntiInfantryInfantry, SovietAntiVehicleInfantry and SovietScoutVehicle.
const Feedback=preload("res://scripts/units/ra3_soviet_feedback.gd")
const PACKERS := ["R3S_CONS","R3S_FLAK"]

static func valid_vehicle(target) -> bool:
	return is_instance_valid(target) and target is Unit and target.hp>0 and target.embarked_in==null and not target.is_air_target() and not AlliedAbilities.infantry(target) and not NavalContact.submerged(target)

static func bomb_target(target) -> bool:
	if not is_instance_valid(target) or target.hp<=0: return false
	if target is Building: return true
	return valid_vehicle(target) and target.unit_id!="R3S_DRONE" and not (target.unit_id=="R3S_MINER" and target.special.get("t1_mode",false))

# The SDK excludes drones and active armor from attachment only. The
# explosion has its own filter and a separate scalar for structures.
static func blast_target(target) -> bool:
	return (is_instance_valid(target) and target is Building and target.hp>0) or valid_vehicle(target)

static func hold(u,target) -> void:
	if u.velocity.length_squared()>1.0 or not valid_vehicle(target) or target.special.has("iron_left") or BattleRequest.friendly(u.side,target.side): return
	var w = u._battle_world()
	if not target.special.has("t1_held"):
		Feedback.cue("drone_fire",u.global_position)
		if w is Battle:
			Ra3SovietWeaponFx.play_fx(w,u._weapon_muzzle(0),"FX_SOV_TerrorDrone_WeaponFire",u.global_position.direction_to(target.global_position).angle(),u,"ARM03")
	target.special.t1_held=0.3
	target._sync_special_flags()
	target.velocity=Vector2.ZERO
	target._spd_cur=0.0
	u._muzzle=0.09
	if is_instance_valid(u._ra3_model):
		u._ra3_model.show_stasis_cycle(float(u.weapon.cooldown))
	u.special.reveal=2.0
	if w is Battle:
		Ra3SovietWeaponFx.spawn_laser(w,u,target,"R3S_DRONE",u._weapon_muzzle(0),"ARM03",0.32,1.0)

static func nearby(world,center:Vector2,radius:float) -> Array:
	if world.units.size()<96: return world.units+world.buildings
	var result:Array=world.neighborhood.nearby(center,radius+world.neighborhood.max_unit_radius,true).duplicate()
	result.append_array(world.neighborhood.nearby_structures(center,radius+world.neighborhood.max_footprint))
	return result

static func impact(p) -> void:
	var target=p.target
	if p.splinters.t1_alt=="R3S_FLAK":
		if not bomb_target(target) or BattleRequest.friendly(p.owner_side,target.side): return
		var charges:Array=target.special.get("t1_charges",[])
		charges.append({"left":1.0,"source":p.shooter(),"damage":p.damage})
		target.special.t1_charges=charges
		return
	if is_instance_valid(target) and target is Building and not BattleRequest.friendly(p.owner_side,target.side):
		for occupant in target.special.get("occupants",[]).duplicate():
			if is_instance_valid(occupant) and occupant.hp>0 and AlliedAbilities.infantry(occupant):
				occupant.receive_hit(50.0,"explosive",p.attacker_bonus,p)
				break
	var world=p.get_parent().get_parent()
	Feedback.cue("cons_hit",p.target_point)
	if world is Battle:
		Feedback.show_at(world,p.target_point,"fire")
		Ra3SovietWeaponFx.play_fx(world,p.target_point,"FX_Soviet_MolCocktailHit")
	var victims:Array=nearby(world,p.target_point,22.5) if world is Battle else ForceFire.impact_candidates(p)
	for victim in victims:
		if not is_instance_valid(victim) or not (victim is Unit or victim is Building) or victim.hp<=0: continue
		if victim is Unit and (victim.is_air_target() or victim.embarked_in!=null or NavalContact.submerged(victim)): continue
		var distance:float=victim.global_position.distance_to(p.target_point)
		if victim is Unit and distance<=15.0 and victim.native_prone_enabled and not BattleRequest.friendly(victim.side,p.owner_side):
			preload("res://scripts/units/hollywood_infantry.gd").suppress(victim)
			victim.special.prone_left=7.5*BattleClock.NORMAL_SCALE
		if distance<=22.5+p._radius_of(victim):
			var edge:=maxf(0.0,distance-p._radius_of(victim))
			var frac:=1.0-clampf(edge/22.5,0,1)*2.0/3.0
			victim.receive_hit(p.damage*frac,"explosive",p.hit_modifiers(victim,edge,frac),p)

static func tick_target(actor,dt:float) -> void:
	var s:Dictionary=actor.special
	if s.has("t1_held"):
		s.t1_held-=dt
		if s.t1_held<=0.000001 or s.has("iron_left"): s.erase("t1_held")
	if not s.has("t1_charges"): return
	var charges:Array=s.t1_charges
	for i in range(charges.size()-1,-1,-1):
		var charge:Dictionary=charges[i]
		charge.left-=dt
		if charge.left>0.000001: continue
		charges.remove_at(i)
		if not blast_target(actor): continue
		var world=actor.battle if actor is Building else actor._battle_world()
		var center:Vector2=actor.global_position
		Feedback.cue("flak_hit",center)
		Feedback.show_at(world,center,"mine")
		if world is Battle:
			Ra3SovietWeaponFx.play_fx(world,center,"FX_SOV_FlakTrooper_MagneticMineExplosion")
		var victims:Array=nearby(world,center,15.0)
		if not victims.has(actor): victims.append(actor)
		for victim in victims:
			if not blast_target(victim): continue
			if victim.global_position.distance_to(center)>15.0+victim.radius: continue
			var source=charge.source if is_instance_valid(charge.source) else null
			var edge:=maxf(0.0,victim.global_position.distance_to(center)-victim.radius)
			var scale:=lerpf(1.0,0.05,clampf(edge/15.0,0,1))
			if victim is Building: scale *= 0.75
			victim.receive_hit(charge.damage*scale,"cannon",{},source)
	if charges.is_empty(): s.erase("t1_charges")

