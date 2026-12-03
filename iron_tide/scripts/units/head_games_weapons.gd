extends RefCounted

const MagnetPull := preload("res://scripts/units/yr_magnetron_pull.gd")
const DiskDrain := preload("res://scripts/units/disk_drain.gd")

static func eligible(unit, target) -> bool:
	if target is ForceFirePoint: return false
	if target.special.get("expedition_protected",false): return false
	if unit.unit_id == "VIRUS": return AlliedAbilities.infantry(target)
	if unit.unit_id == "TELE": return target is Building or target is Unit and not target.is_air and not AlliedAbilities.infantry(target)
	if unit.unit_id == "CAOS": return target is Unit and not target.is_air and not AlliedAbilities.flag(target,"ImmuneToPsionics")
	return true

static func shot(unit, target, gun: Dictionary) -> bool:
	var world = unit._battle_world()
	match gun.get("name", ""):
		"MagneticBeam", "MagneticBeamE":
			if target is Unit and eligible(unit,target) and target.embarked_in == null:
				MagnetPull.start(unit, target, gun)
			return true
		"ChaosAttack":
			# AreaFire: the native CDGAS sprite expands from the firing vehicle.
			# Keep the existing target-centred gameplay effect independent of the art.
			var cloud := Ra2Fx.play(world.effects_root, unit.global_position, "CDGAS") as Ra2Fx
			if cloud != null: cloud.visible = world.position_visible_to("ally", unit.global_position)
			for victim in world.units.duplicate():
				if not world.actor_alive(victim) or victim.side != target.side or not eligible(unit,victim): continue
				if victim.position.distance_to(target.position)>165.0: continue
				for other in world.units:
					if world.actor_alive(other) and other!=victim and victim.side==other.side and other.position.distance_to(victim.position)<450:
						victim.order_target(other,true,false)
						victim.special.chaos_seconds = 5.0
						break
			return true
		"DiskDrain":
			DiskDrain.apply_shot(unit, target)
			return true
	return false

static func tick(unit, delta: float) -> void:
	if unit.special.has(DiskDrain.TARGET_KEY):
		DiskDrain.tick(unit, delta)
	if unit.special.has("chaos_seconds"):
		unit.special.chaos_seconds -= delta
		if unit.special.chaos_seconds<=0:
			unit.special.erase("chaos_seconds")
			unit.order_stop()
	if unit.special.has("mind_links"):
		var links: Array = unit.special.mind_links.filter(func(t):return AlliedAbilities.alive(t) and t.special.get("controller")==unit)
		unit.special.mind_links = links
		if links.size()>AlliedAbilities.MASTERMIND_SAFE_LINKS: unit.receive_hit(12.0*(links.size()-AlliedAbilities.MASTERMIND_SAFE_LINKS)*delta,"bullet")

static func tower(tower_building, delta: float) -> void:
	if tower_building.battle.paused: return
	var state: Dictionary = tower_building.special
	if not tower_building.is_operational():
		if state.has("tower_links") and not (state.tower_links as Array).is_empty():
			AlliedAbilities.release_control(tower_building)
		return
	state.tower_reload = maxf(0.0, float(state.get("tower_reload", 0.0)) - delta)
	if state.tower_reload > 0.0: return
	var links: Array = state.get("tower_links",[]).filter(func(t):return AlliedAbilities.alive(t) and t.special.get("controller")==tower_building)
	state.tower_links = links
	if links.size()>=3: return
	for unit in tower_building.battle.units:
		if not AlliedAbilities.alive(unit) or unit.is_air or unit.embarked_in!=null or unit.side=="neutral" or BattleRequest.friendly(unit.side,tower_building.side): continue
		if NavalContact.submerged(unit) or AlliedAbilities.concealed(unit, tower_building.side): continue
		if unit.special.get("expedition_mission_unit", false): continue
		if AlliedAbilities.flag(unit,"ImmuneToPsionics") or unit.special.has("controller") or unit.position.distance_to(tower_building.position)>385: continue
		links.append(unit)
		AlliedAbilities.apply_mind_control(tower_building, unit)
		preload("res://scripts/world/yuri_support.gd").play_building_fx(tower_building.battle, "psychic_capture", unit.position, tower_building.art_center())
		state.tower_reload = 100.0 / 15.0
		break
