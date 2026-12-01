extends RefCounted
const P=preload("res://scripts/rules/progression_parameters.gd")
## Second expansion. All state is snapshot-owned actor.special data.
const R=preload("res://scripts/units/expansion_rules.gd")
const Ground=preload("res://scripts/units/expansion_2_ground.gd")
const Soviet=preload("res://scripts/units/expansion_2_soviet.gd")
const Drone=preload("res://scripts/units/expansion_2_drone.gd")
const Infantry=preload("res://scripts/units/expansion_2_infantry.gd")
const Armor=preload("res://scripts/units/expansion_2_armor.gd")
const Naval=preload("res://scripts/units/expansion_2_naval.gd")
const Air=preload("res://scripts/units/expansion_2_air.gd")
const NavalFire=preload("res://scripts/units/expansion_2_naval_fire.gd")
const Submarine=preload("res://scripts/units/expansion_2_submarine.gd")
const Calibration=preload("res://scripts/units/expansion_2_calibration.gd")
const Convoy=preload("res://scripts/units/expansion_2_convoy.gd")
const Infiltration=preload("res://scripts/units/expansion_2_infiltration.gd")
const Aircraft=preload("res://scripts/units/expansion_2_aircraft.gd")
const Dread=preload("res://scripts/units/expansion_2_dread.gd")
const Overload=preload("res://scripts/units/expansion_2_overload.gd")
const Tractor=preload("res://scripts/units/expansion_2_tractor.gd")
const KEY:="progression_v2"
const ACTIVE:=["ap_anchor_pin","ap_observer_line","ap_battle_breather","ap_prism_cross","ap_flak_fan","ap_lure_pounce","ap_escort_water","ap_gun_ballast","ap_overload_seal","ap_tractor_warhead"]
const EMPTY:Dictionary={}
const _V2_GROUND := 1 << 0
const _V2_INF := 1 << 1
const _V2_ARMOR := 1 << 2
const _V2_NAVAL := 1 << 3
const _V2_INFIL := 1 << 4
const _V2_CORE := 1 << 5
const _V2_KEY_BITS := {
	"mirage_guard": _V2_GROUND, "mirage_gap_cd": _V2_GROUND, "prism_guard_cd": _V2_GROUND,
	"ranging_left": _V2_GROUND, "ranging_target": _V2_GROUND, "prism_shield": _V2_GROUND, "prism_cross": _V2_GROUND,
	"relocate_left": _V2_INF, "relocate_cd": _V2_INF, "advance_left": _V2_INF, "advance_cd": _V2_INF, "shard_cd": _V2_INF, "following_mark": _V2_INF,
	"archive_left": _V2_ARMOR, "bulkhead_cd": _V2_ARMOR, "armor_incoming": _V2_ARMOR, "archive_target": _V2_ARMOR, "bulkhead_shield": _V2_ARMOR,
	"water_hit": _V2_NAVAL, "water_guards": _V2_NAVAL, "ballast_left": _V2_NAVAL,
	"shore_speed": _V2_INFIL, "shore_cloak": _V2_INFIL, "escort_cd": _V2_INFIL, "escort_buffs": _V2_INFIL,
	"observer_left": _V2_CORE, "breather_left": _V2_CORE, "module_cd": _V2_CORE, "rotation_cd": _V2_CORE, "module_shield": _V2_CORE,
}
const UNIT_TYPES := {
	"E1": true, "E2": true, "SNIPE": true, "FLAKT": true, "FV": true, "GGI": true,
	"SREF": true, "MGTK": true, "SHK": true, "HTK": true, "DRON": true, "V3": true,
	"APOC": true, "JUMPJET": true, "SHAD": true, "SCHP": true, "HYD": true, "AEGIS": true,
	"SUB": true, "MTNK": true, "HTNK": true, "GHOST": true, "TANY": true, "BORIS": true,
}

static func state(unit) -> Dictionary:
	return unit.special.get_or_add(KEY,{"side":unit.side})

static func eligible(unit, live_checked := false) -> bool:
	var has_key: bool = unit.special.has(KEY)
	var has_passive: bool = not unit.passive.is_empty()
	# Non-player actors cannot own unit talents. Keep live cards and saved effects.
	if unit.side != "ally" and not has_passive and not has_key: return false
	var id: String = unit.unit_id
	if (id == "ORCA" or id == "BEAG") and Aircraft.eligible(unit):return true
	if id=="DRED" and Dread.enabled(unit):return true
	if not has_key and not UNIT_TYPES.has(id):return false
	# Only the immediate caller in generation one supplies this proof.
	# Timed summons retain their original exclusion; other callers resolve live state.
	if live_checked:
		if unit.special.has("expansion_temporary"):return false
	elif not R.active(unit):return false
	# Saved effects and the two type-independent cards retain the full tick path.
	# Only dispatch is narrowed; card ranks, ownership and status remain live.
	if has_key:return true
	if has_passive:
		var pid = unit.passive.get("id")
		if pid == "ps_mirage_gap" or pid == "ps_module_shell":return true
	match id:
		"GHOST","TANY","BORIS":return Infiltration.eligible(unit)
		"SCHP":return Calibration.equipped(unit) or Air.eligible(unit)
		"MTNK","HTNK","HTK":return Convoy.eligible(unit)
		"FV":return Convoy.eligible(unit) or R.talent_rank(unit,"steady_seat")>=0
		"SUB":return Submarine.eligible(unit)
		"HYD","AEGIS":return NavalFire.eligible(unit)
		"JUMPJET","SHAD":return Air.eligible(unit)
		"GGI","SREF":return Ground.eligible(unit)
		"SHK":return Soviet.eligible(unit) or Infantry.eligible(unit)
		"DRON":return Drone.enabled(unit)
		"E2","SNIPE","FLAKT":return Infantry.eligible(unit)
		"V3","APOC":return Armor.eligible(unit)
		"E1":return R.talent_rank(unit,"position_rotation")>=0
	return false

static func tick(unit,dt:float, live_checked := false) -> void:
	if not eligible(unit,live_checked):return
	var s: Dictionary = _tick_state(unit)
	var was_boosted:=s.has("breather_left")
	if s.get("side",unit.side)!=unit.side:
		unit.special.erase(KEY)
		if was_boosted or s.has("pounce_left") or s.has("relocate_left") or s.has("advance_left") or s.has("ballast_left") or s.has("shore_speed") or s.has("escort_buffs"):unit._recompute_bonuses()
		return
	var bits := 0
	for k in s:
		var b = _V2_KEY_BITS.get(k)
		if b != null: bits |= int(b)
	var uid: String = unit.unit_id
	if (bits & _V2_GROUND) != 0: Ground.tick(unit,dt)
	if uid == "SHK" or uid == "HTK": Soviet.tick(unit,dt)
	if uid == "DRON" or s.has("hunt_tears"): Drone.tick(unit,dt)
	if (bits & _V2_INF) != 0 or uid == "E2": Infantry.tick(unit,dt)
	if (bits & _V2_ARMOR) != 0 or uid == "APOC": Armor.tick(unit,dt)
	if (bits & _V2_NAVAL) != 0: Naval.tick(unit,dt)
	if uid == "AEGIS" or s.has("cross_cd"): NavalFire.tick(unit,dt)
	if s.has("pressure_cd") or s.has("pressure_shield"): Submarine.tick(unit,dt)
	if s.has("calibration_cd"): Calibration.tick(unit,dt)
	if uid == "MTNK" or uid == "HTNK" or uid == "FV" or uid == "HTK": Convoy.tick(unit,dt)
	if (bits & _V2_INFIL) != 0 or uid == "GHOST": Infiltration.tick(unit,dt)
	if Air.AIR_UNITS.has(uid): Air.tick(unit,dt)
	if s.has(Tractor.ARM): Tractor.tick(unit,dt)
	if (bits & _V2_CORE) != 0:
		_tick_core_timers(s,dt)
		if was_boosted and not s.has("breather_left"):unit._recompute_bonuses()
		if unit._moving() or unit.embarked_in!=null:s.erase("observer_left")
		if s.has("module_shield"):
			s.module_shield.left-=dt
			if s.module_shield.left<=0.000001:
				s.erase("module_shield");unit.queue_redraw()
	if unit.unit_id=="FV":
		crew_changed(unit)
		if AlliedAbilities.alive(s.get("crew")):s.crew_age=minf(P.number("mechanic/core_v2","crew_prepare"),float(s.get("crew_age",0))+dt)
	if unit.unit_id=="E1" and R.talent_rank(unit,"position_rotation")>=0:
		if not unit.is_deployed():
			s.rotation_charges=0;s.rotation_idle=0.0
		elif int(s.get("rotation_charges",0))==0:
			s.rotation_idle=float(s.get("rotation_idle",0))+dt
			if s.rotation_idle>=P.number("mechanic/core_v2","rotation_prepare") and not s.has("rotation_cd"):
				s.rotation_charges=P.count("mechanic/core_v2","rotation_count");s.rotation_idle=0.0;s.rotation_cd=P.number("mechanic/core_v2","rotation_cd")
				unit.queue_redraw()

static func crew_changed(unit) -> void:
	if unit.unit_id!="FV" or not eligible(unit):return
	var s:=state(unit)
	var passenger=unit.logistics.passengers[0] if not unit.logistics.passengers.is_empty() else null
	if not AlliedAbilities.alive(passenger):passenger=null
	if not is_same(s.get("crew"),passenger):s.crew=passenger;s.crew_age=0.0
	var mode:int=int(AlliedAbilities.source(passenger).get("IFVMode",0)) if passenger!=null else 0
	var previous:int=int(s.get("crew_mode",0))
	s.crew_mode=mode
	if mode==previous or unit.passive.get("id")!="ps_module_shell" or s.has("module_cd"):return
	var hp:float=unit.max_hp*R.value(unit,"ps_module_shell","shield")
	var card:=GameData.get_skill("ps_module_shell")
	s.module_shield={"hp":hp,"maximum":hp,"left":float(card.duration)};s.module_cd=float(card.trigger_interval)
	unit.queue_redraw()

static func ready(unit,ab) -> bool:
	if not R.active(unit) or not ab.ready() or unit.embarked_in!=null or unit._stun_timer>0 or AlliedAbilities.frozen(unit):return false
	if ab.id in Naval.ACTIVE:return Naval.ready(unit,ab.id)
	if ab.id==Overload.CARD:return unit.unit_id in Overload.CASTERS
	if ab.id==Tractor.CARD:return Tractor.ready(unit)
	match ab.id:
		"ap_anchor_pin":return anchor_target(unit)!=null
		"ap_observer_line":return not unit._moving()
		"ap_battle_breather":return not unit.is_deployed()
		"ap_prism_cross":return unit.unit_id=="SREF" and not state(unit).has("prism_cross")
		"ap_flak_fan":return unit.unit_id=="HTK" and not state(unit).has("flak_arm")
		"ap_lure_pounce":return Drone.ready(unit)
	return false

static func cast(unit,ab,point:=Vector2.INF) -> bool:
	if not ready(unit,ab):return false
	if ab.id in Naval.ACTIVE:return Naval.cast(unit,ab)
	if ab.id==Overload.CARD:return Overload.cast(unit,ab,point)
	if ab.id==Tractor.CARD:return Tractor.cast(unit,ab)
	if ab.id=="ap_prism_cross":return Ground.cast_cross(unit,ab,point)
	if ab.id=="ap_anchor_pin":return cast_anchor(unit,ab)
	if ab.id=="ap_lure_pounce":return Drone.cast(unit,ab)
	var s:=state(unit)
	match ab.id:
		"ap_flak_fan":s.flak_arm=P.number("mechanic/core_v2","flak_duration")
		"ap_observer_line":s.observer_left=P.number("mechanic/core_v2","observer_duration");s.observer_cells=R.value(unit,ab.id,"sight")
		"ap_battle_breather":
			s.breather_left=P.number("mechanic/core_v2","breather_duration");s.breather_speed=R.value(unit,ab.id,"speed")
			unit._cancel_burst()
	ab.trigger_cooldown();unit._recompute_bonuses();unit.queue_redraw()
	return true

static func shot(unit) -> void:
	if not R.active(unit) or unit.unit_id!="E1" or R.talent_rank(unit,"position_rotation")<0:return
	state(unit).rotation_idle=0.0

static func modify_reload(unit,seconds:float) -> float:
	if not R.active(unit):return seconds
	seconds=Infantry.modify_reload(unit,seconds)
	seconds=Naval.reload_time(unit,seconds)
	seconds=NavalFire.reload_time(unit,seconds)
	seconds=Armor.begin_volley(unit,seconds)
	var s:Dictionary=unit.special.get(KEY,EMPTY)
	if unit.unit_id=="E1" and unit.is_deployed() and int(s.get("rotation_charges",0))>0 and R.talent_rank(unit,"position_rotation")>=0:
		s.rotation_charges-=1;s.rotation_idle=0.0
		seconds*=1.0-R.talent(unit,"position_rotation","reload")
	if unit.unit_id=="FV" and R.talent_rank(unit,"steady_seat")>=0 and float(s.get("crew_age",0))>=P.number("mechanic/core_v2","crew_prepare") and not AlliedAbilities.is_repair_ifv(unit):
		var passengers:Array=unit.logistics.passengers
		if not passengers.is_empty() and AlliedAbilities.alive(passengers[0]) and is_same(passengers[0],s.get("crew")):
			seconds*=1.0-R.talent(unit,"steady_seat","reload")
	return seconds

static func anchor_target(unit):
	var target=unit.attack_target
	if unit.unit_id!="GGI" or not unit.is_deployed() or not R.enemy(unit,target) or not target is Unit:return null
	if target.is_air_target() or target.is_naval or AlliedAbilities.infantry(target) or target.embarked_in!=null:return null
	return target if unit._weapon_target_valid(target) else null

static func cast_anchor(unit,ab) -> bool:
	var target=anchor_target(unit)
	if target==null:return false
	var weapon:Dictionary=unit._active_weapon().duplicate(true)
	var bonus:Dictionary=unit.bonuses.duplicate(true)
	bonus.expansion_extra=true;bonus.expansion_anchor_slow=R.value(unit,ab.id,"slow")
	bonus.reference_weapon=weapon.duplicate(true)
	var muzzle:Vector2=unit._weapon_muzzle()
	var damage:=CombatMath.full_damage(weapon,target.armor,bonus,null,target.ra2_armor,0.0,target)
	var projectile:=Projectile.new()
	projectile.setup(muzzle,target,weapon,damage,bonus,unit.side,unit)
	unit._pick_projectile_parent().add_child(projectile)
	R.world(unit).reveal_attack(unit,target)
	unit._muzzle=.09;unit._fire_anim_time=0.0;unit._recoil=1.0;unit.special.reveal=2.0
	unit._spawn_muzzle_fx(muzzle,str(weapon.get("ra2_weapon_id","")));Ra2Sfx.play_weapon(weapon,muzzle)
	ab.trigger_cooldown();unit.queue_redraw()
	return true

static func hit(target,source,bonus:Dictionary) -> void:
	# The launched skill missile owns its slow, even after its shooter undeploys.
	if not source is Projectile or source.target!=target or not bonus.has("expansion_anchor_slow"):return
	if not target is Unit or target.is_air_target() or target.is_naval or AlliedAbilities.infantry(target) or target.embarked_in!=null:return
	if not AlliedAbilities.alive(target) or BattleRequest.friendly(source.owner_side,target.side):return
	target.add_buff("electric_slow",P.number("mechanic/core_v2","anchor_slow_seconds"),float(bonus.expansion_anchor_slow),"锚钉导弹")

static func absorb(unit,damage:float) -> float:
	if damage<=0 or not R.active(unit):return damage
	damage=Ground.absorb(unit,damage)
	damage=Armor.absorb(unit,damage)
	damage=Submarine.absorb(unit,damage)
	damage=Dread.absorb(unit,damage)
	damage=Naval.Relay.absorb(unit,damage)
	var s:Dictionary=unit.special.get(KEY,EMPTY)
	if not s.has("module_shield"):return damage
	var shield:Dictionary=s.module_shield
	var absorbed:=minf(damage,float(shield.hp))
	shield.hp-=absorbed
	if shield.hp<=0:s.erase("module_shield")
	unit.queue_redraw()
	return damage-absorbed

static func can_attack(unit) -> bool:
	if not unit.special.has(KEY):return true
	return not R.active(unit) or float(unit.special.get(KEY,EMPTY).get("breather_left",0))<=0.0

static func speed(unit) -> float:
	var s = unit.special.get(KEY)
	return speed_from_state(unit, s) if s is Dictionary else 1.0

# The caller has just resolved this actor's live state; do not fetch it again.
static func speed_from_state(unit, s: Dictionary) -> float:
	if not R.active(unit):return 1.0
	var factor := 1.0 + float(s.get("breather_speed", 0)) if float(s.get("breather_left", 0)) > 0 else 1.0
	if unit.unit_id == "DRON" and s.has("pounce_left"):
		factor *= Drone.speed(unit)
	if unit.unit_id == "SNIPE" and s.has("relocate_left"):
		factor *= Infantry.speed(unit)
	if s.has("ballast_left"):
		factor *= Naval.speed(unit)
	if s.has("shore_speed") or s.has("escort_buffs"):
		factor *= Infiltration.speed(unit)
	return factor

static func sight(unit) -> float:
	if not unit.special.has(KEY):return 0.0
	if not R.active(unit) or unit.embarked_in!=null:return 0.0
	var s:Dictionary=unit.special.get(KEY,EMPTY)
	return Air.sight(unit)+(float(s.get("observer_cells",0))*R.CELL if float(s.get("observer_left",0))>0 and not unit._moving() else 0.0)

const CORE_ENTRY_SPECS := [["observer_left","观察哨线"],["breather_left","战线换气 · 停火加速"],["module_cd","模块封装冷却"],["rotation_cd","阵地轮值冷却"]]

static func entries(unit) -> Array:
	var sp: Dictionary = unit.special
	if sp.is_empty() or not sp.has(KEY): return []
	var s: Dictionary = sp[KEY]
	var uid: String = unit.unit_id
	var s_has_extra := not (s.size() == 1 and s.has("side"))
	var out: Array = []
	if s_has_extra:
		if s.has(Tractor.ARM): out.append_array(Tractor.entries(unit))
		if s.has("ranging_left") or s.has("mirage_guard") or s.has("mirage_gap_cd") or s.has("prism_guard_cd") or s.has("prism_cross") or s.has("prism_shield"):
			out.append_array(Ground.entries(unit))
		if uid == "SHK" or uid == "HTK": out.append_array(Soviet.entries(unit))
		if uid == "DRON" or s.has("hunt_tears") or s.has("pounce_left") or s.has("pounce_guard") or s.has("pounce_burrow") or s.has("hunt_cd"):
			out.append_array(Drone.entries(unit))
		if s.has("relocate_left") or s.has("relocate_cd") or s.has("advance_cd") or s.has("shard_cd") or s.has("transfer_damage") or s.has("advance_left") or s.has("advance_moving") or s.has("following_mark"):
			out.append_array(Infantry.entries(unit))
		if s.has("archive_left") or s.has("bulkhead_cd") or s.has("bulkhead_shield") or s.has("armor_credit") or s.has("armor_ready") or s.has("armor_still"):
			out.append_array(Armor.entries(unit))
		if s.has("water_guards") or s.has(Naval.Relay.SHIELD) or s.has("ballast_left"):
			out.append_array(Naval.entries(unit))
		if s.has("cross_cd") or (uid == "AEGIS" and s.has("gauge_target")):
			out.append_array(NavalFire.entries(unit))
		if uid == "SUB" or s.has("pressure_shield") or s.has("pressure_cd"):
			out.append_array(Submarine.entries(unit))
		if s.has("calibration_cd"): out.append_array(Calibration.entries(unit))
		if s.has("convoy_left") or s.has("convoy_age") or s.has("convoy_cd"):
			out.append_array(Convoy.entries(unit))
		if s.has("shore_speed") or s.has("shore_cloak") or s.has("escort_cd") or s.has("shore_ready") or s.has("shore_age") or s.has("escort_buffs"):
			out.append_array(Infiltration.entries(unit))
	else:
		if uid == "SHK" or uid == "HTK": out.append_array(Soviet.entries(unit))
		if uid == "DRON": out.append_array(Drone.entries(unit))
		if uid == "SUB": out.append_array(Submarine.entries(unit))
	if uid == "ORCA" or uid == "BEAG": out.append_array(Aircraft.entries(unit))
	if uid == "DRED" or uid == "DMISL": out.append_array(Dread.entries(unit))
	if Air.AIR_UNITS.has(uid): out.append_array(Air.entries(unit))
	if s_has_extra:
		const V=preload("res://scripts/units/expansion_visual.gd")
		for spec in CORE_ENTRY_SPECS:
			if float(s.get(spec[0],0))>0:out.append(V.row(spec[1],s[spec[0]],false,spec[0]))
		if int(s.get("rotation_charges",0))>0:
			var item:=V.row("阵地轮值",0,false,"reload");item.stacks=s.rotation_charges;item.limit=P.count("mechanic/core_v2","rotation_count");out.append(item)
		if s.has("module_shield"):
			var item:=V.row("模块封装护盾",s.module_shield.left,false,"guard");item.text="剩余护盾 %.0f"%s.module_shield.hp;out.append(item)
		if uid=="FV" and R.talent_rank(unit,"steady_seat")>=0 and AlliedAbilities.alive(s.get("crew")):
			out.append(V.row("稳座支架 · 维修模式不加速" if AlliedAbilities.is_repair_ifv(unit) else ("稳座支架 · 装填加速" if s.crew_age>=P.number("mechanic/core_v2","crew_prepare") else "稳座支架 · 乘坐计时"),maxf(0,P.number("mechanic/core_v2","crew_prepare")-float(s.crew_age)),false,"reload"))
	return out

static func draw(unit) -> void:
	var s: Dictionary = unit.special.get(KEY, EMPTY)
	var uid: String = unit.unit_id
	if not s.is_empty():
		if s.has("mirage_guard") or s.has("prism_cross"): Ground.draw(unit)
		if (uid == "SHK" or uid == "HTK") and (s.has("flak_arm") or s.has("polar_link")): Soviet.draw(unit)
		if uid == "DRON" and float(s.get("pounce_guard", 0)) > 0: Drone.draw(unit)
		if s.has("advance_left") or s.has("following_mark"): Infantry.draw(unit)
		if int(s.get("armor_credit", 0)) > 0 or s.get("armor_ready", false): Armor.draw(unit)
		if s.has("water_guards") or s.has("ballast_left"): Naval.draw(unit)
		if int(s.get("gauge_charges", 0)) > 0: NavalFire.draw(unit)
		if s.has("convoy_left"): Convoy.draw(unit)
		if s.has("shore_speed") or s.has("escort_buffs"): Infiltration.draw(unit)
		if uid == "DMISL" and s.has("escort_shield"): Dread.draw(unit)
		if int(s.get("rotation_charges",0))>0:
			for i in P.count("mechanic/core_v2","rotation_count"):
				unit.draw_circle(Vector2(-7+i*7,-unit.radius-8-unit._visual_lift()),2.0,Color.GOLD if i<int(s.rotation_charges) else Color.DIM_GRAY)
	if Air.AIR_UNITS.has(uid): Air.draw(unit)

const CORE_TIMERS := ["observer_left", "breather_left", "module_cd", "rotation_cd"]

static func _tick_core_timers(s: Dictionary, dt: float) -> void:
	for key: String in CORE_TIMERS:
		if not s.has(key): continue
		var left := maxf(0.0, float(s[key]) - dt)
		s[key] = left
		if left <= 0.0 or (key == "module_cd" and left <= .000001): s.erase(key)

# The default dictionary is only needed at first entry, not for every tick.
static func _tick_state(unit) -> Dictionary:
	var existing = unit.special.get(KEY)
	return existing if existing != null else state(unit)
