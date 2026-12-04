extends RefCounted
const P=preload("res://scripts/rules/progression_parameters.gd")
# Read-only defaults: do not allocate an empty dictionary on every live lookup.
const EMPTY_STATE: Dictionary = {}
const R=preload("res://scripts/units/expansion_rules.gd")
const Heroes=preload("res://scripts/units/expansion_heroes.gd")
const Cards=preload("res://scripts/units/expansion_cards.gd")
const Talents=preload("res://scripts/units/expansion_talents.gd")
const Contracts=preload("res://scripts/rules/expansion_contracts.gd")
const Visual=preload("res://scripts/units/expansion_visual.gd")
const Mirror=preload("res://scripts/units/mirror_fork.gd")
const Second=preload("res://scripts/units/progression_expansion_2.gd")
const IdleTick=preload("res://scripts/units/unit_expansion_idle.gd")
const EXP1_UNITS := {
	"E1": true, "MTNK": true, "HTNK": true, "MGTK": true, "TTNK": true,
	"V3": true, "HTK": true, "DLPH": true, "CARRIER": true, "BEAG": true, "DEST": true,
}
static var _passive_exp_cache: Dictionary = {}

static func _passive_is_expansion(pid: String) -> bool:
	var cached = _passive_exp_cache.get(pid)
	if cached != null: return cached
	var res := bool(GameData.get_skill(pid).get("expansion", false))
	_passive_exp_cache[pid] = res
	return res

static func tick(unit: Unit, dt: float, live_checked := false) -> bool:
	if not BattleRequest._ext_enabled: return false
	if live_checked:
		if unit._dead: return false
	elif not AlliedAbilities.alive(unit): return false
	var sp: Dictionary = unit.special
	var sp_has := not sp.is_empty()
	if sp_has and sp.has("hero_wreck"): return false
	var has_passive := not unit.passive.is_empty()
	if unit._is_ally or (sp_has and sp.has(Second.KEY)):
		Second.tick(unit, dt, true)
	elif has_passive and not is_same(unit.passive, unit._v2_ineligible_passive):
		if Second.eligible(unit, true):
			Second.tick(unit, dt, true)
		else:
			unit._v2_ineligible_passive = unit.passive
	if sp_has and sp.has("expansion_temporary"):
		if Heroes.temporary_tick(unit, dt): return true
		if Cards.mine_tick(unit, dt): return true
	var existing = sp.get(R.KEY) if sp_has else null
	if existing != null and not unit._is_ally and not unit._passive_is_spine_scrap and is_same(existing, unit._v1_inert_ref):
		var ex_d: Dictionary = existing
		if ex_d.size() == unit._v1_inert_sz and float(ex_d.get("prism_damage", 0.0)) == 0.0:
			var prev_a := int(ex_d.get("arc_count", 0))
			if prev_a != 0: ex_d["arc_count"] = 0
			ex_d["shot_idle"] = float(ex_d["shot_idle"]) + dt
			if prev_a > 0 or unit.hp < unit.max_hp * 0.42: unit._request_pose_redraw()
			return false
	if existing == null and not unit._is_gen1_unit and (not has_passive or not _passive_is_expansion(str(unit.passive.get("id", "")))):
		return false
	var previous_arcs := int(existing.get("arc_count", 0)) if existing != null else 0
	var idle := IdleTick.try_tick_with_state(unit, dt, existing)
	if not idle:
		Cards.tick(unit,dt);Talents.tick(unit,dt)
		if Heroes.tick(unit,dt):return true
		unit._recompute_bonuses()
	# Idle bookkeeping has no animated overlay; normal movement, turning,
	# damage, selection and weapon animations keep their own redraw requests.
	# The fallback low-health smoke still needs its original continuous refresh.
	if not idle or previous_arcs > 0 or unit.hp < unit.max_hp * 0.42: unit.queue_redraw()
	return false

static func ready(unit,ab) -> bool:
	if ab.id=="ap_leizhu_court":return preload("res://scripts/units/leizhu_cards.gd").ready(unit,ab)
	if ab.id=="ap_peregrine_hunt":return preload("res://scripts/units/peregrine_cards.gd").ready(unit,ab)
	if ab.id=="ap_boris_corridor":return preload("res://scripts/units/boris_fire_control.gd").ready(unit,ab)
	if ab.id=="ap_tanya_breach":return preload("res://scripts/units/tanya_breach.gd").ready(unit,ab)
	if ab.id=="ap_tungsten_lance":return preload("res://scripts/units/tungsten_hero.gd").active(unit) and ab.ready() and unit.embarked_in==null and unit._stun_timer<=0 and not AlliedAbilities.frozen(unit)
	if ab.id=="ap_sparkcore_breach":return preload("res://scripts/units/sparkcore_hero.gd").active(unit) and ab.ready() and unit.embarked_in==null and unit._stun_timer<=0 and not AlliedAbilities.frozen(unit)
	if not R.active(unit) or unit.embarked_in!=null or unit._stun_timer>0 or AlliedAbilities.frozen(unit) or unit.special.has("hero_wreck") or R.state(unit).has("succession"):return false
	if ab.id in Second.ACTIVE:return Second.ready(unit,ab)
	if ab.id=="ap_north_twin" and AlliedAbilities.alive(R.state(unit).get("twin")):return not R.state(unit).has("swap_cd")
	if ab.id==Mirror.ID and Mirror.target(unit)!=null:return not unit.special.has("parasite")
	if ab.id=="ap_seismic_anchor" and not unit._deployed:return false
	return ab.ready()

static func cast(unit,ab,point:Vector2) -> bool:
	if not ready(unit,ab):return false
	if ab.id=="ap_leizhu_court":return preload("res://scripts/units/leizhu_cards.gd").cast(unit,ab,point)
	if ab.id=="ap_peregrine_hunt":return preload("res://scripts/units/peregrine_cards.gd").cast(unit,ab,point)
	if ab.id=="ap_boris_corridor":return preload("res://scripts/units/boris_fire_control.gd").cast(unit,ab,point)
	if ab.id=="ap_tanya_breach":return preload("res://scripts/units/tanya_breach.gd").cast(unit,ab,point)
	if ab.id=="ap_tungsten_lance":return preload("res://scripts/units/tungsten_hero.gd").cast(unit,ab,point)
	if ab.id=="ap_sparkcore_breach":return preload("res://scripts/units/sparkcore_hero.gd").cast(unit,ab,point)
	if ab.id in Second.ACTIVE:return Second.cast(unit,ab,point)
	return Heroes.cast(unit,ab,point) if ab.id in Heroes.ACTIVE else Cards.cast(unit,ab,point)

static func target_allowed(unit: Unit,target) -> bool:
	if not Second.can_attack(unit):return false
	var s:Dictionary=unit.special.get(R.KEY,EMPTY_STATE)
	if s.has("succession") or s.has("rebirth_lock") or s.has("dive"):return false
	if s.has("taunt") and AlliedAbilities.alive(s.taunt) and not is_same(target,s.taunt):return false
	if is_instance_valid(target) and (target is Unit or target is Building):
		var t:Dictionary=target.special.get(R.KEY,EMPTY_STATE)
		if t.has("succession") or (t.has("dive") and not BattleRequest.friendly(unit.side,target.side)):return false
	return true

static func shot(unit,target,bonus:Dictionary) -> void:
	if not BattleRequest.extensions_enabled():return
	if unit.special.has("leizhu"):preload("res://scripts/units/leizhu.gd").shot(unit,bonus,target)
	if unit.special.has("tungsten"):preload("res://scripts/units/tungsten_hero.gd").shot(unit,bonus,target)
	Second.shot(unit)
	Second.Ground.shot(unit,target,bonus)
	Second.Soviet.shot(unit,bonus)
	Second.Infantry.shot(unit,bonus)
	Second.Armor.shot(unit,target,bonus)
	Second.Air.shot(unit,bonus)
	Talents.shot(unit,target,bonus)
	var s:=R.state(unit)
	bonus.expansion_origin=unit.position;bonus.expansion_volley=s.get("volley",0)
	Second.NavalFire.shot(unit,bonus)
	Second.Submarine.shot(unit,bonus)
	Second.Calibration.shot(unit,bonus)
	Second.Aircraft.shot(unit,target,bonus)
	if preload("res://scripts/units/peregrine.gd").active(unit):
		preload("res://scripts/units/peregrine_command.gd").shot(unit,target,bonus)
	if unit.passive.get("id")=="ps_north_echo":bonus.expansion_echo_weapon=R.weapon(unit).duplicate(true)
	if float(s.get("prism_damage",0))>0:
		bonus.expansion_prism_multiplier=1.0+s.prism_damage
		bonus.attack_bonus=float(bonus.get("attack_bonus",1))*bonus.expansion_prism_multiplier

static func modify_reload(unit,seconds:float) -> float:
	if not R.active(unit):return seconds
	seconds = preload("res://scripts/units/tungsten_hero.gd").modify_reload(unit, seconds)
	seconds = preload("res://scripts/units/sparkcore_hero.gd").modify_reload(unit, seconds)
	return preload("res://scripts/units/boris_command.gd").modify_reload(unit,Second.modify_reload(unit,Talents.modify_reload(unit,Cards.modify_reload(unit,seconds))))

static func impact(target,source,amount:float,bonus:Dictionary) -> float:
	if bonus.get("leizhu_primary",false):
		preload("res://scripts/units/leizhu_command.gd").hit(target,source,amount,bonus)
		preload("res://scripts/units/leizhu_cards.gd").contact(target,source,amount,bonus)
		amount=preload("res://scripts/units/leizhu.gd").impact(target,source,amount,bonus)
	if bonus.get("tungsten_primary",false):
		amount=preload("res://scripts/units/tungsten_hero.gd").impact(target,source,amount,bonus)
	if not BattleRequest.extensions_enabled():return amount
	preload("res://scripts/units/peregrine_command.gd").hit(target,source,amount,bonus)
	amount=preload("res://scripts/units/boris_fire_control.gd").impact(target,amount,bonus)
	amount=preload("res://scripts/units/boris_command.gd").impact(target,source,amount,bonus)
	Second.hit(target,source,bonus)
	Second.Submarine.hit(target,source,amount,bonus)
	Second.Aircraft.hit(target,source,amount,bonus)
	if bonus.get("peregrine_normal",false):preload("res://scripts/units/peregrine.gd").hit(target,source,amount,bonus)
	amount=Second.Air.impact(target,source,amount,bonus)
	amount=Second.Calibration.impact(target,source,amount,bonus)
	var actor=R.owner(source)
	if not is_instance_valid(actor) or not (actor is Unit or actor is Building):return amount
	var extra:bool=bonus.get("expansion_extra",false)
	if source is Projectile and source.target!=target and not source.is_sonic:extra=true
	Second.Soviet.impact(actor,target,source,amount,bonus)
	var damage:=Cards.impact(actor,target,Second.Ground.impact(actor,target,amount,extra),extra)
	if target is Unit and Cards.passive(target)=="ps_formation_cover" and target.is_air_target():
		var count:=0
		for neighbor in R.world(target).units:
			if neighbor!=target and AlliedAbilities.alive(neighbor) and neighbor.unit_id in ["ORCA","BEAG"] and neighbor.is_air_target() and neighbor.side==target.side and neighbor.position.distance_to(target.position)<=P.number("mechanic/ps_formation_cover","radius")*R.CELL:count+=1
		R.state(target).cover=mini(count,P.count("mechanic/ps_formation_cover","count"));damage*=1.0-mini(count,P.count("mechanic/ps_formation_cover","count"))*R.value(target,"ps_formation_cover","defense")
	return damage

static func damaged(target,source,amount:float,bonus:Dictionary) -> void:
	if amount<=0 or not BattleRequest.extensions_enabled():return
	preload("res://scripts/units/boris_fire_control.gd").damaged(target,source,amount,bonus)
	Contracts.damaged(target,source,amount)
	Second.Naval.damaged(target,source,amount)
	Second.Convoy.damaged(target,source,amount)
	Second.Infiltration.damaged(target,amount)
	var actor=R.owner(source)
	if not is_instance_valid(actor) or not (actor is Unit or actor is Building):return
	Second.Ground.damaged(actor,target,bonus,source)
	Second.Soviet.damaged(actor,target,source,amount,bonus)
	Second.Infantry.damaged(actor,target,source,amount,bonus)
	Second.NavalFire.damaged(actor,target,source,amount,bonus)
	var s:=R.state(actor)
	if is_same(s.get("taunt"),target):s.erase("taunt");R.label(actor,"嘲讽解除")
	var extra:bool=bonus.get("expansion_extra",false) or (source is Projectile and source.target!=target)
	if actor is Unit:
		if bonus.has("expansion_origin"):s.shot_origin=bonus.expansion_origin
		Heroes.hit(actor,target,extra,bonus.get("expansion_echo_weapon",{}));Talents.hit(actor,target,extra)

static func before_death(unit,killer) -> bool:
	if R.temporary(unit):
		if unit.special.expansion_temporary.kind=="mirror":Mirror.detonate(unit)
		else:R.dissolve(unit)
		return true
	if not BattleRequest.extensions_enabled():return false
	Mirror.clear(unit)
	if not unit.special.get("house_eliminated",false) and Heroes.pending_death(unit):return true
	var state:=R.state(unit)
	R.dissolve(state.get("twin"));state.erase("twin")
	state.erase("echoes");state.erase("scrap");state.erase("nests");state.erase("crown")
	Talents.missile_destroyed(unit,killer)
	return false

static func killed(world,target,source) -> void:
	if world==null or not BattleRequest.extensions_enabled():return
	preload("res://scripts/units/tungsten_hero.gd").killed(world,target)
	preload("res://scripts/units/sparkcore_hero.gd").killed(world,target)
	Second.Infantry.killed(world,target,source)
	Contracts.killed(world,target,source);Cards.killed(world,target,source)

static func speed(unit: Unit) -> float:
	if unit.special.has("leizhu_control") and preload("res://scripts/units/leizhu_command.gd").controlled(unit):return 0.0
	var s:Dictionary=unit.special.get(R.KEY,EMPTY_STATE)
	if s.has("move_lock"):return 0.0
	var multiplier:float=1.0+float(s.get("speed_bonus",0))
	if unit.special.has("tungsten"):multiplier*=1.0+preload("res://scripts/units/tungsten_hero.gd").speed_bonus(unit)
	if unit.special.has("sparkcore"):multiplier*=1.0+preload("res://scripts/units/sparkcore_hero.gd").speed_bonus(unit)
	if unit.special.has("tungsten_slow") and float(unit.special.tungsten_slow.get("left",0))>0:multiplier*=float(unit.special.tungsten_slow.get("mult",1.0))
	if unit.special.has("sparkcore_slow") and float(unit.special.sparkcore_slow.get("left",0))>0:multiplier*=float(unit.special.sparkcore_slow.get("mult",1.0))
	if s.has("afterburn"):multiplier*=1.0+s.afterburn.speed
	if s.has("dive_boost"):multiplier*=1.0+R.talent(unit,"dive_momentum","speed")
	# Without live second-generation state, its speed factor is exactly one.
	var state_v2 = unit.special.get(Second.KEY)
	return multiplier * Second.speed_from_state(unit, state_v2) if state_v2 is Dictionary else multiplier

static func info(unit,ab) -> Dictionary:
	var s:=R.state(unit)
	if ab.id==Mirror.ID:
		var chosen=Mirror.target(unit)
		var active:bool=chosen!=null
		var description:=MetaProgress.Academy.skill_description(GameData.get_skill(ab.id),R.rank(unit,ab.id))
		if active:description+="\n再次按 W：转移至血量较高的镜像，获得 %.0f 护盾；引爆两辆镜像。"%chosen.hp
		return {"id":ab.id,"name":"转移并引爆" if active else ab.display_name,"desc":description,"ready":ready(unit,ab),"cd_left":0.0 if active else ab.cd_left,"cooldown":ab.cooldown,"cd_frac":0.0 if active else ab.cd_frac(),"active":active,"active_frame":active}
	var twin:bool=ab.id=="ap_north_twin" and AlliedAbilities.alive(s.get("twin"))
	var left:float=float(s.get("swap_cd",0)) if twin else ab.cd_left
	var duration:float=R.value(unit,ab.id,"swap") if twin else ab.cooldown
	var result:Dictionary={"id":ab.id,"name":"交换 · 双星易位" if twin else ab.display_name,"desc":MetaProgress.Academy.skill_description(GameData.get_skill(ab.id),R.rank(unit,ab.id))+("\n交换 %.2fs；下次召唤 %.1fs"%[left,ab.cd_left] if twin else ""),"ready":ready(unit,ab),"cd_left":left,"cooldown":duration,"cd_frac":left/maxf(.01,duration),"active":twin}
	if ab.id=="ap_north_twin":result.active_frame=twin
	return result

static func contact(target,source) -> void:
	var actor=R.owner(source)
	if not is_instance_valid(actor) or not (actor is Unit or actor is Building):return
	var s:Dictionary=actor.special.get(R.KEY,{})
	if is_same(s.get("taunt"),target):s.erase("taunt");R.label(actor,"嘲讽解除")
