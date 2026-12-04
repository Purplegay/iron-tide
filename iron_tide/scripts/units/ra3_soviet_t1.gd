extends RefCounted

const Tech=preload("res://scripts/units/ra3_soviet_tech.gd")
const DEFINITIONS := {
	"R3S_BEAR":["咆哮",60.0,0.0,"震慑附近敌方步兵。"],
	"R3S_CONS":["燃烧瓶",1.0,0.0,"切换需1秒。投掷距离90至300，波及附近单位和一名驻军。"],
	"R3S_FLAK":["磁力地雷",1.0,0.0,"切换需1秒。近距离附着于载具或建筑，1秒后波及周围载具和建筑。"],
	"R3S_ENG":["建造地堡",120.0,45.0,"选择陆地建造地堡，耗资500，施工10秒。"],
	"R3S_MINER":["反应装甲",2.0,0.0,"开启后降低所受伤害，速度减半并暂停采矿。"],
	"R3S_SPUT":["展开前哨站",0.0,0.0,"在当前位置展开前哨站。"],
	"R3S_DRONE":["静滞射线",0.2,0.0,"切换寄生与静滞。持续限制载具移动，目标仍可还击。"],
	"R3S_SICKLE":["跳跃",10.0,450.0,"选择地面落点，跃过障碍并震击附近单位。"],
	"R3S_FROG":["弹射乘员",10.0,1500.0,"选择陆地落点，依次送出乘员。"],
	"R3S_RAY":["特斯拉爆发",60.0,0.0,"向周围水面及水下目标释放扩散电脉冲。"],
	"R3S_MCV":["展开建造厂",0.0,0.0,"在当前位置展开建造厂。"]
}
const Feedback=preload("res://scripts/units/ra3_soviet_feedback.gd")
const Alt=preload("res://scripts/units/ra3_soviet_modes.gd")
const TOGGLES := ["R3S_CONS","R3S_FLAK","R3S_MINER","R3S_DRONE"]

static func install(u) -> void:
	if not DEFINITIONS.has(u.unit_id) and not Tech.DEFINITIONS.has(u.unit_id): return
	var key: String="t1_"+u.unit_id
	for existing in u.skills:
		if existing.id==key: return
	var row: Array=DEFINITIONS.get(u.unit_id,Tech.DEFINITIONS.get(u.unit_id,[]))
	var ab:=Ability.new()
	ab.setup({"id":key,"effect":key,"name":row[0],"desc":row[3],"cooldown":row[1]*BattleClock.NORMAL_SCALE,"radius":row[2],"target":"point" if row[2]>0 else "self"})
	u.skills.push_front(ab)
	u._has_active_skills=true

static func ready(u,ab) -> bool:
	if u.special.has("t1_pack") or u.special.has("para_height") or not ab.ready() or u._dead or u.hp<=0 or u.embarked_in!=null or u._stun_timer>0 or u.repairing or AlliedAbilities.frozen(u): return false
	if u.special.has("t1_jump") or u.special.has("t1_assembly") or u.special.has("t1_eject"): return false
	if u.unit_id in ["R3S_FROG","R3S_TWIN"]: return u.logistics.used_capacity()>0
	if u.unit_id=="R3S_RAY": return u._battle_world().in_water_world(u.global_position)
	return true

static func info(u,ab) -> Dictionary:
	var active: bool=u.special.get("t1_mode",false)
	var alternate: bool = active and (u.unit_id in TOGGLES or u.unit_id in Tech.MODES)
	var icon: String = "res://assets/ra3/t1_soviet/"+u.unit_id+("/q_off.png" if alternate else "/q.png")
	return {"id":ab.id,"icon":icon,"name":ab.display_name+(" · 切换中" if u.special.has("t1_pack") else (" · 开" if active else "")),"desc":ab.desc,"ready":ready(u,ab),"cd_left":ab.cd_left/BattleClock.NORMAL_SCALE,"cooldown":ab.cooldown/BattleClock.NORMAL_SCALE,"cd_frac":ab.cd_frac(),"active":active,"native_seconds":true}

static func valid_point(w,u,ab,p:Vector2) -> bool:
	if not p.is_finite() or not Rect2(Vector2.ZERO,Vector2.ONE*w.map_size).has_point(p) or not ready(u,ab): return false
	var distance: float = u.global_position.distance_to(p)
	if distance > ab.radius: return false
	match u.unit_id:
		"R3S_FROG": return distance >= 22.5 and u.logistics.landing_clear(w,p,8.0)
		"R3S_SICKLE": return distance >= 30.0 and u.logistics.landing_clear(w,p,u.radius,u)
		"R3S_NAT": return Tech.pilot_target(w,u,p) != null
		"R3S_AKULA": return distance >= 10.0 and w.in_water_world(p)
		"R3S_ENG": return w.funds_for(u.side)>=500 and w.build_spot_ok(w.snap_build_pos(p),GameData.get_building("R3S_BUNKER"),true,u.side,null,false,null,true,0).ok
	return false

static func cast(u,ab,point:Vector2) -> bool:
	var w=u._battle_world()
	if not is_instance_valid(w) or not ready(u,ab): return false
	if ab.radius>0 and not valid_point(w,u,ab,point): return false
	if u.unit_id in Tech.DEFINITIONS:
		if not Tech.cast(w,u,point):return false
		ab.trigger_cooldown()
		return true
	match u.unit_id:
		"R3S_BEAR":
			for other in w.units:
				if hostile(u,other) and AlliedAbilities.infantry(other) and u.global_position.distance_to(other.global_position)<=150.0:
					other.stun(10.0*BattleClock.NORMAL_SCALE)
			Feedback.cue("bear_roar",u.global_position)
			Feedback.show_at(w,u.global_position,"roar")
			Ra3SovietWeaponFx.play_fx(w,u.global_position,"FX_DogStun")
			u.special.t1_roar=2.0
			u.stun(2.0*BattleClock.NORMAL_SCALE)
		"R3S_CONS","R3S_FLAK":
			u._cancel_burst()
			u.special.erase("t1_windup")
			u.special.t1_pack=1.0
		"R3S_MINER","R3S_DRONE":
			set_mode(u,not u.special.get("t1_mode",false))
		"R3S_MCV","R3S_SPUT": return u.deploy()
		"R3S_SICKLE":
			u.order_stop()
			Feedback.cue("sickle_leap",u.global_position)
			if u.side=="ally": Feedback.cue("sickle_voice",u.global_position,true)
			u.special.t1_jump={"from":u.global_position,"to":point,"time":0.0,"flight":u.global_position.distance_to(point)/450.0}
		"R3S_FROG":
			u.special.t1_eject={"to":point,"timer":0.0}
		"R3S_RAY":
			Feedback.cue("ray_surge",u.global_position)
			Feedback.show_at(w,u.global_position,"ray")
			u.special.t1_wave={"origin":u.global_position,"elapsed":0.0,"hit":[]}
		"R3S_ENG":
			var target: Vector2=w.snap_build_pos(point)
			var site=w._place_building("R3S_BUNKER",u.side,target,false,true,true,0)
			if not is_instance_valid(site): return false
			u.order_stop()
			u.special.t1_assembly=site
		_: return false
	ab.trigger_cooldown()
	return true

static func hostile(u,v) -> bool:
	return is_instance_valid(v) and not v._dead and v.hp>0 and v.embarked_in==null and not BattleRequest.friendly(u.side,v.side)

static func set_mode(u,on:bool) -> void:
	u.special.t1_mode=on
	Feedback.switch_mode(u,on)
	if u.unit_id=="R3S_MINER": return
	u.weapon=u.data.get("weapon",{}).duplicate(true)
	if on:
		for key in ["ra2_weapon_id","ra2_warhead","ra2_projectile","flak_scatter","report"]:
			u.weapon.erase(key)
		u.weapon.merge({"t1_alt":u.unit_id,"burst":1,"min_range":0.0,"ra2_aa":false},true)
		match u.unit_id:
			"R3S_CONS": u.weapon.merge({"report":"r3sfx_cons_throw","range":300.0,"min_range":90.0,"damage":15.0,"aoe":22.5,"cooldown":1.5,"attack_type":"explosive","projectile_speed":225.0/BattleClock.NORMAL_SCALE},true)
			"R3S_FLAK": u.weapon.merge({"report":"r3sfx_flak_throw","range":30.0,"damage":200.0,"aoe":15.0,"cooldown":2.0,"attack_type":"cannon","projectile_speed":300.0/BattleClock.NORMAL_SCALE},true)
			"R3S_DRONE": u.weapon.merge({"range":450.0,"damage":0.0,"cooldown":0.2},true)
	u.min_range=float(u.weapon.get("min_range",0))
	u._refresh_weapon_derived()
	u._refresh_target()

static func speed_scale(u) -> float:
	var factor := 2.0 if u.special.has("nitrous") else 1.0
	if u.unit_id=="R3S_KIROV" and u.special.get("t1_mode",false):return 2.0
	if u.unit_id=="R3S_MINER" and u.special.get("t1_mode",false):factor*=0.5
	if u.unit_id in ["R3S_RAY","R3S_DRONE","R3S_GRIND"]:
		var water: bool=u._battle_world().in_water_world(u.global_position)
		var speeds: Array=u.data.ra3_speeds
		factor*=float(speeds[1 if water else 0])/maxf(1,float(u.data.speed))
	return factor

static func tick(u,dt:float) -> bool:
	if u._dead or u.hp<=0 or u.embarked_in!=null: return false
	var s:Dictionary=u.special
	if u._battle_world()==null or u._battle_world().paused or u._battle_world().ended: return false
	if u.unit_id in Tech.DEFINITIONS:
		Tech.tick(u,dt)
		if u._dead:return true
	if s.has("t1_windup") and (not is_instance_valid(s.t1_windup) or s.t1_windup!=u.attack_target): s.erase("t1_windup")
	if s.has("t1_pack"):
		s.t1_pack-=dt
		if s.t1_pack<=0.000001:
			s.erase("t1_pack")
			set_mode(u,not s.get("t1_mode",false))
	if s.has("t1_roar"):
		s.t1_roar-=dt
		if s.t1_roar<=0: s.erase("t1_roar")
	if s.has("t1_assembly"):
		var b=s.t1_assembly
		if is_instance_valid(b) and b.under_construction and not b._dead:
			return true
		s.erase("t1_assembly")
	if s.has("t1_jump"):
		var j:Dictionary=s.t1_jump
		j.time+=dt
		var t:=clampf((j.time-0.5)/j.flight,0,1)
		u.global_position=j.from.lerp(j.to,t)
		if t<1: return true
		s.erase("t1_jump")
		if not u.logistics.landing_clear(u._battle_world(),j.to,u.radius,u):
			u.global_position=j.from
			return false
		Ra3SovietWeaponFx.play_fx(u._battle_world(),j.to,"FX_SovietSickleLand")
		for v in u._battle_world().units.duplicate():
			if hostile(u,v) and not v.is_air and v.global_position.distance_to(j.to)<=75:
				v.receive_hit(80,"explosive",u.bonuses,u)
	if s.has("t1_wave"):
		var wave:Dictionary=s.t1_wave
		if wave.elapsed==0.0:
			Feedback.cue("ray_nova",wave.origin)
			var w0=u._battle_world()
			for k in 6:
				var ring_pt:Vector2 = wave.origin + Vector2.from_angle(TAU * float(k) / 6.0) * 140.0
				Ra3SovietWeaponFx.spawn_lightning(w0,u,ring_pt,u._weapon_muzzle(),"FX_WEAPON_01","FX_TeslaBoatFire",1.15)
		wave.elapsed+=dt
		var w=u._battle_world()
		for v in w.units.duplicate():
			if not hostile(u,v) or v.is_air or not w.in_water_world(v.global_position): continue
			if v.global_position.distance_to(wave.origin)<=262.5*minf(1,wave.elapsed) and not wave.hit.has(v):
				wave.hit.append(v)
				Ra3SovietWeaponFx.spawn_lightning(w,u,v,u._weapon_muzzle(),"FX_WEAPON_01","FX_TeslaBoatFire",1.25)
				Ra3SovietWeaponFx.play_damage_fx(w,v,v.global_position,"SOVIET_TESLA")
				v.receive_hit(200,"electric",u.bonuses,u)
		if wave.elapsed>=1: s.erase("t1_wave")
	if s.has("t1_eject"):
		s.t1_eject.timer-=dt
		if s.t1_eject.timer<=0:
			s.t1_eject.timer+=0.5
			if not eject(u,s.t1_eject.to) or u.logistics.used_capacity()==0: s.erase("t1_eject")
	return false

static func eject(u,point:Vector2) -> bool:
	if u.logistics.used_capacity()==0: return false
	var passenger=u.logistics.passengers.front()
	for i in 49:
		var p:=point+Vector2.RIGHT.rotated(i*TAU/12)*ceilf(i/12.0)*26
		if not u.logistics.landing_clear(u._battle_world(),p,passenger.radius,passenger): continue
		u.logistics.passengers.pop_front()
		Feedback.cue("frog_launch",u.global_position)
		Ra3SovietWeaponFx.play_fx(u._battle_world(),u.global_position,"FX_SovietManCannon",u.global_position.direction_to(p).angle(),u,"FX_Weapon_Eject")
		passenger.global_position=u.global_position
		passenger.set_stowed(null)
		passenger.order_stop()
		# SovietAntiAirShip.xml uses Speed=20. Map each step to one rules tick.
		var speed:=20.0*1.5*BattleClock.RULE_TICKS_PER_SECOND
		var duration:=maxf(0.25,u.global_position.distance_to(p)/speed)
		passenger.special.t1_flight={"start":u.global_position,"goal":p,"elapsed":0.0,"duration":duration*BattleClock.NORMAL_SCALE}
		passenger.special.para_height=0.0
		passenger.special.t1_fall_rate=115.0/(2.0*BattleClock.NORMAL_SCALE)
		passenger.special.para_age=0.0
		passenger.special.para_collision=[passenger.collision_layer,passenger.collision_mask]
		mark_airborne(passenger)
		return true
	return false

static func mark_airborne(passenger) -> void:
	passenger.collision_layer=0
	passenger.collision_mask=0
	passenger.remove_from_group("ground_units")
	passenger.add_to_group("air_units")

# Keep the previous chute height at handoff. The arc peaks 20 SDK units above it.
static func advance_flight(passenger,delta:float) -> float:
	var f:Dictionary=passenger.special.t1_flight
	var step:=minf(delta,maxf(0.0,f.duration-f.elapsed))
	f.elapsed+=step
	var t:=clampf(f.elapsed/f.duration,0,1)
	passenger.global_position=f.start.lerp(f.goal,t)
	var apex:=sqrt(220.0)
	var y:=lerpf(-apex,sqrt(20.0),t)
	passenger.special.para_height=maxf(0,220.0-y*y)*115.0/200.0
	passenger.queue_redraw()
	if t<1.0: return 0.0
	passenger.special.erase("t1_flight")
	return maxf(0.0,delta-step)

static func pose(u,base:String,moving:bool) -> String:
	var s:Dictionary=u.special
	if s.has("t1_jump"):
		var j:Dictionary=s.t1_jump
		if j.time<0.5: return "JMPA"
		return "JMPB" if j.time<0.5+j.flight*0.8 else "JMPC"
	if s.has("t1_assembly"): return "BUILD"
	if s.has("t1_pack"): return "MATRA" if s.get("t1_mode",false) else "ATRA"
	if s.get("t1_mode",false) and u.unit_id in ["R3S_CONS","R3S_FLAK"]:
		if base.begins_with("ATK"): return "MATKB" if u.unit_id=="R3S_FLAK" else "MATKA"
		return "MRUNA" if moving else "MAIDA"
	if not u.data.has("ra3_speeds"): return base
	var w=u._battle_world()
	if not is_instance_valid(w): return base
	var wet:bool=w.in_water_world(u.global_position)
	var firing:bool=base.begins_with("ATK") or u._muzzle>0
	match u.unit_id:
		"R3S_BIKE":
			if s.get("t1_mode",false):return "MATKA" if firing else ("MRUNA" if moving else "MAIDA")
		"R3S_DESOL":
			if s.get("t1_mode",false):return "SATKA" if firing else ("SWLKA" if moving else "SAIDA")
		"R3S_TROOP":
			if s.get("t1_mode",false):return "TWLKA" if moving else "TAIDA"
			if firing:return "ATKB1"
		"R3S_NAT":
			if wet:
				if u._stun_timer>0.0:return "WCWRA"
				if s.has("bomb_target"):return "WPNTA"
				return "WATKA" if firing else ("SWMB" if moving else "WAIDA")
			if s.has("bomb_target"):return "PNTA"
		"R3S_GRIND":
			if wet:return "WIDL"
		"R3S_AKULA":
			return "MOV" if moving else "IDLA"
		"R3S_MIG":
			return "MOVA" if moving else "HVRA"
	if u.unit_id=="R3S_BEAR":
		if s.has("t1_roar"): return "WRORA" if wet else "RORA"
		if u._stun_timer>0.0: return "WCWRA" if wet else "CWRA"
	if not wet:
		if u.unit_id=="R3S_RAY" and moving: return "WLKA"
		return base
	match u.unit_id:
		"R3S_BEAR":
			return "WATKA" if firing else ("SWMB" if moving else "WAIDA")
		"R3S_DRONE":
			if not s.get("t1_mode",false) and (base.begins_with("ATK") or firing): return "WATKA"
			return "SWMB" if moving else "WAIDA"
		"R3S_ENG":
			if s.has("psi_flight") or s.has("psi_air_pull") or s.has("psi_burst_push"): return "BOAT_WFLYA"
			if u._stun_timer>0.0: return "BOAT_CWRA"
			if firing: return "BOAT_ATKB"
			if moving: return "BOAT_MOVA"
			if base=="BATA": return "BOAT_BATA"
			if base=="ABTA": return "BOAT_ABTA"
			return "BOAT_AIDA" if u.selected else "BOAT_BIDA"
		"R3S_MINER": return "WMOV" if moving else "WIDL"
		"R3S_SPUT": return "PONTOON_IDLA" if moving else "PONTOON_TRANS"
		"R3S_MCV": return "WIDL"
		"R3S_RAY": return "WIDLA"
	return base

