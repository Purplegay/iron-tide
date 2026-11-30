extends RefCounted

const MagnetPull := preload("res://scripts/units/yr_magnetron_pull.gd")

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
			unit._disc_trace("drain.begin", target)
			if target.power > 0:
				var key: String = "blackout_" + target.side
				var was_blackout: bool = world.side_power_blackout(target.side)
				world.allied_state[key] = maxf(4.0, float(world.allied_state.get(key, 0.0)))
				if not was_blackout and target.side == "ally":
					Events.emit_message("镭射幽浮正在吸取电力，基地断电！", Color(1.0, 0.67, 0.35))
			elif target.is_refinery():
				var amount: float = world.transfer_drain_funds(world.economy_owner(target), world.economy_owner(unit), 50.0)
				if amount > 0.0 and (target.side == "ally" or unit.side == "ally"):
					var loss: bool = target.side == "ally"
					var color := Color(1.0, 0.55, 0.4) if loss else Color(0.5, 1.0, 0.75)
					var shown := ("%.2f" % amount).trim_suffix("00").trim_suffix(".") if amount >= 0.01 else "不到 0.01"
					var message := "敌方镭射幽浮从我方采矿场偷走 %s 资金。" if loss else "镭射幽浮从敌方采矿场偷到 %s 资金。"
					Events.emit_message(message % shown, color)
					Effects.spawn_text(target.art_center(), ("−" if loss else "+") + shown, color, Vector2(0, -20))
			elif not target.weapon.is_empty() or target.building_id in ["YAGGUN", "YAPSYT"]:
				var was_drained := float(target.special.get("disk_drain_left", 0.0)) > 0.0
				target.special.disk_drain_left = maxf(4.0, float(target.special.get("disk_drain_left", 0.0)))
				target.queue_redraw()
				if not was_drained and target.side == "ally":
					Events.emit_message("敌方镭射幽浮瘫痪了我方防御设施！", Color(1.0, 0.67, 0.35))
			Effects.spawn_beam(unit._disc_center(), target.art_center(), Color.VIOLET, "laser", 3.0, 0.8, "", null, false, false, false, unit.global_position, target.global_position)
			unit._disc_trace("drain.created", target)
			return true
	return false

static func tick(unit, delta: float) -> void:
	if unit.special.has("chaos_seconds"):
		unit.special.chaos_seconds -= delta
		if unit.special.chaos_seconds<=0:
			unit.special.erase("chaos_seconds")
			unit.order_stop()
	if unit.special.has("mind_links"):
		var links: Array = unit.special.mind_links.filter(func(t):return AlliedAbilities.alive(t) and t.special.get("controller")==unit)
		unit.special.mind_links = links
		if links.size()>3: unit.receive_hit(12.0*(links.size()-3)*delta,"bullet")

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
		if NavalContact.underwater_type(unit) or AlliedAbilities.concealed(unit, tower_building.side): continue
		if unit.special.get("expedition_mission_unit", false): continue
		if AlliedAbilities.flag(unit,"ImmuneToPsionics") or unit.special.has("controller") or unit.position.distance_to(tower_building.position)>385: continue
		links.append(unit)
		AlliedAbilities.apply_mind_control(tower_building, unit)
		preload("res://scripts/world/yuri_support.gd").play_building_fx(tower_building.battle, "psychic_capture", unit.position, tower_building.art_center())
		state.tower_reload = 100.0 / 15.0
		break
