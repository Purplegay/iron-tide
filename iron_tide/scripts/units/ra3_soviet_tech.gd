extends RefCounted

const DEFINITIONS={
	"R3S_TROOP":["短路放电",1.0,0.0,"切换为持续干扰周围敌方机械单位，停止普通攻击。"],
	"R3S_NAT":["狙击驾驶员",60.0,450.0,"指定敌方地面车辆，清除驾驶员。步兵接近后可占领空车。"],
	"R3S_HAMMER":["吸取光束",1.0,0.0,"切换到吸取模式，攻击车辆时修复自身，摧毁目标可取得副武器。"],
	"R3S_V4":["多弹头模式",1.0,0.0,"切换为多枚小范围弹头，降低单发伤害。"],
	"R3S_AKULA":["超级鱼雷",60.0,675.0,"向指定水面方向发射两枚直行鱼雷。"],
	"R3S_DREAD":["快速发射",1.0,0.0,"加快发射速度，每秒消耗 50 生命。"],
	"R3S_TWIN":["卸载乘员",0.0,0.0,"在当前位置卸下搭载的步兵或载具。"],
	"R3S_MIG":["返回机场",0.0,0.0,"主动返航时飞行速度提高 25%，最长 30 秒，到达机场后补充弹药并维修。"],
	"R3S_KIROV":["不惜代价",1.0,0.0,"以每秒 200 生命为代价加速飞行。"],
	"R3S_DESOL":["溅射模式",1.0,0.0,"切换近距离喷洒与远距离抛射。"],
	"R3S_GRIND":["氮气加速",30.0,0.0,"短时间内加速接敌。"],
	"R3S_BIKE":["迫击炮模式",1.0,0.0,"切换燃烧瓶与远程迫击炮。"]
}
const MODES=["R3S_TROOP","R3S_HAMMER","R3S_V4","R3S_DREAD","R3S_KIROV","R3S_DESOL","R3S_BIKE"]

static func apply_mode(u,on:bool) -> void:
	u._cancel_burst()
	u.special.t1_mode=on
	if not on and u.has_meta(&"ra3_leech_beam"):
		var old_beam = u.get_meta(&"ra3_leech_beam")
		if is_instance_valid(old_beam): old_beam.queue_free()
		u.remove_meta(&"ra3_leech_beam")
	u.weapon=u.data.weapon.duplicate(true)
	if on:
		match u.unit_id:
			"R3S_HAMMER":u.weapon.merge({"report":"","damage":20.0,"range":450.0,"cooldown":1.0,"attack_type":"tesla"},true)
			"R3S_V4":u.weapon.merge({"report":"r3sfx_tech_v41","burst":1,"mirv_count":10,"damage":100.0,"aoe":37.5,"projectile_speed":225.0,"cooldown":6.0},true)
			"R3S_DREAD":u.weapon.cooldown*=0.5
			"R3S_DESOL":u.weapon.merge({"report":"r3sfx_tech_desol1","damage":22.0,"range":375.0,"aoe":45.0,"cooldown":1.0},true)
			"R3S_BIKE":u.weapon.merge({"report":"r3sfx_tech_bike1","damage":100.0,"range":495.0,"aoe":75.0,"cooldown":4.0},true)
	u.min_range=float(u.weapon.get("min_range",0))
	u._refresh_weapon_derived()
	u._refresh_target()

static func pilot_target(w,u,p:Vector2):
	for v in w.units:
		if not w.actor_alive(v) or BattleRequest.friendly(u.side,v.side) or v.embarked_in!=null:continue
		if v.is_air_target() or v.is_naval or AlliedAbilities.infantry(v) or v.special.has("iron_left"):continue
		if not w.actor_visible_to(u.side,v) or v.global_position.distance_to(p)>v.radius+12:continue
		return v
	return null

static func cast(w,u,p:Vector2) -> bool:
	var s:Dictionary=u.special
	match u.unit_id:
		"R3S_TWIN":return u.logistics.request_unload()
		"R3S_MIG":
			if not u.logistics.choose_home() or not u.logistics.request_return():
				return false
			s.mig_return_left = 30.0
			return true
		"R3S_GRIND":
			s.nitrous=5.0
			Ra2Sfx.play("r3sfx_grind_boost" if u.side=="ally" else "r3sfx_grind_other",u.global_position)
		"R3S_NAT":
			var v = pilot_target(w,u,p)
			if v != null:
				v.order_stop()
				v.special.empty_cab=true
				Ra2Sfx.play("r3sfx_nat_pilot",u.global_position)
				var ang:float = u.global_position.direction_to(v.global_position).angle()
				Ra3SovietWeaponFx.play_fx(w,u._weapon_muzzle(),"FX_SovietPilotSnipeFire",ang,u,"B_WEAPONA_FX")
				Ra3SovietWeaponFx.play_fx(w,v.global_position,"FX_SOV_Natasha_PilotSnipe",ang)
				return true
			return false
		"R3S_AKULA":
			if not w.in_water_world(p) or p.distance_to(u.global_position)<10:return false
			var dir=u.global_position.direction_to(p)
			NavalContact.surface(u)
			Ra2Sfx.play("r3sfx_akula_launch",u.global_position)
			for signum in [-1,1]:
				var start=u.global_position+dir.orthogonal()*signum*12.0
				w.allied_state.get_or_add("ra3_torpedoes",[]).append({"pos":start,"dir":dir,"side":u.side,"left":675.0})
		_:
			if u.unit_id not in MODES:return false
			apply_mode(u,not s.get("t1_mode",false))
			if u.unit_id=="R3S_V4":Ra2Sfx.play("r3sfx_tech_v4_on" if s.t1_mode else "r3sfx_tech_v4_off",u.global_position)
			if u.unit_id=="R3S_HAMMER":
				Ra2Sfx.play("r3sfx_tech_hammer_switch" if s.t1_mode else "r3sfx_hammer_off",u.global_position)
			if u.unit_id in ["R3S_DREAD","R3S_KIROV","R3S_DESOL","R3S_BIKE"]:
				var cue: String = u.unit_id.trim_prefix("R3S_").to_lower()
				Ra2Sfx.play("r3sfx_"+cue+("_on" if s.t1_mode else "_off"),u.global_position)
	return true

static func tick_cab(u,dt:float) -> bool:
	var s:Dictionary=u.special
	s.cab_poll=s.get("cab_poll",0.0)-dt
	if s.cab_poll>0:return true
	s.cab_poll=0.2
	var w=u._battle_world()
	for v in w.units:
		if not w.actor_alive(v) or v.embarked_in!=null or not AlliedAbilities.infantry(v):continue
		if v.global_position.distance_to(u.global_position)>v.radius+u.radius+12:continue
		s.erase("empty_cab")
		s.erase("cab_poll")
		if v.side!=u.side: AlliedAbilities.change_side(u,v.side)
		v._die(null,true)
		break
	return true

# SovietCommandoCallBombingRun uses a separate designation against vehicles and structures.
static func can_designate(u,t) -> bool:
	if not AlliedAbilities.alive(t) or u.attack_target!=t or BattleRequest.friendly(u.side,t.side):return false
	if t is Building and t.is_wall_type:return false
	if t is Unit and (t.is_air_target() or t.embarked_in!=null or NavalContact.submerged(t)):return false
	var distance:float=u.global_position.distance_to(t.global_position)
	return distance>=75.0 and distance<=450.0+t.radius and u._battle_world().actor_visible_to(u.side,t)

static func designate(u,t) -> void:
	if not can_designate(u,t) or u.special.get("bomb_target")==t:return
	u.special.bomb_target=t
	u.special.bomb_delay=5.0 # OCL_SovietBombingRun: InitialDelay 3.5s + ApproachTime 1.5s.
	preload("res://scripts/rules/ra3_soviet_protocols.gd").track_status_actor(u)

static func support_impact(u) -> String:
	return "FX_DreadnoughtV4Explosion_Vet" if Ra3SovietWeaponFx._actor_elite(u) else "FX_DreadnoughtV4Explosion"

static func advance_designation(u,dt:float) -> void:
	var t=u.special.bomb_target
	if can_designate(u,t) and u._stun_timer<=0 and u.velocity.length_squared()<1.0:
		u.special.bomb_delay-=dt
		if u.special.bomb_delay <= 1.5:
			var entering: bool = not u.is_in_group(&"ra3_support_run")
			u.set_meta(&"ra3_flight", {"pos":t.global_position, "dir":u.global_position.direction_to(t.global_position), "time":minf(0.0,-u.special.bomb_delay)})
			if entering:
				u.add_to_group(&"ra3_support_run")
				for i in 2: preload("res://scripts/world/ra3_support_view.gd").attach(u,u._battle_world(),i)
		if u.special.bomb_delay>0:return
		var w_bomb = u._battle_world()
		if not Ra3SovietWeaponFx.play_fx(w_bomb,t.global_position,support_impact(u)):
			u._spawn_impact_anim(t.global_position,99999.0)
		t.receive_hit(99999.0,"shell",{},u)
	elif u.is_in_group(&"ra3_support_run"):
		u.remove_from_group(&"ra3_support_run")
		u.remove_meta(&"ra3_flight")
	u.special.erase("bomb_target")
	u.special.erase("bomb_delay")

static func capture_mount(u,victim) -> void:
	var source_id:String=victim.data.get("ra3_source","")
	match victim.unit_id:
		"R3APOC":source_id="SovietAntiVehicleVehicleTech3"
		"R3MIRAGE":source_id="AlliedAntiVehicleVehicleTech3"
		"R3TESLA":source_id="SovietAntiNavyShipTech1"
		"MTNK","HTNK":source_id="AlliedAntiVehicleVehicleTech1" if victim.unit_id=="MTNK" else "SovietAntiVehicleVehicleTech1"
		"APOC":source_id="SovietAntiVehicleVehicleTech3"
		"V3","DRED":source_id="SovietAntiStructureVehicle"
		"HTK":source_id="SovietAntiAirShip"
	if not u.data.leech_catalog.has(source_id):return
	var spec:Dictionary=u.data.leech_catalog[source_id]
	u.special.erase("stolen_damage")
	u.special.stolen_model=spec.models[0]
	Ra2Sfx.play("r3sfx_tech_hammer_gain",u.global_position)
	u.special.mount={"source":source_id,"wait":spec.windup,"left":spec.burst}

static func tick_mount(u,dt:float) -> void:
	var mount:Dictionary=u.special.mount
	var spec:Dictionary=u.data.leech_catalog.get(mount.source,{})
	if spec.is_empty():return
	mount.wait=maxf(0.0,mount.wait-dt)
	if mount.wait>0 or u._stun_timer>0 or u.special.get("t1_mode",false):return
	var t=u.attack_target
	if spec.air and not spec.ground:
		mount.wait=0.2
		if u.fire_stance=="none":return
		t=null
		for a in u._battle_world().units:
			if not AlliedAbilities.alive(a) or not a.is_air_target() or BattleRequest.friendly(u.side,a.side):continue
			if u.global_position.distance_to(a.global_position)>spec.range or not u._battle_world().actor_visible_to(u.side,a):continue
			t=a
			break
	elif not AlliedAbilities.alive(t) or not u._weapon_target_valid(t,spec) or not u._weapon_aligned(t):return
	if not AlliedAbilities.alive(t) or not (t is Unit or t is Building):return
	var dist:float=u.global_position.distance_to(t.global_position)
	if dist<spec.min_range or dist>spec.range+t.radius or u._cliff_blocks_weapon(t,spec):return
	var bonus:Dictionary=u.bonuses.duplicate()
	bonus.economy_origin=CombatMath.Economy.game_of(u)
	var m_bone := "FX_Weapon_06" if str(spec.get("name","")) == "Leech_V4Rocket" else "FX_Weapon_03"
	var muzzle:Vector2 = u._ra3_model.bone_world(m_bone) if (u._ra3_model != null and u._ra3_model.has_method("bone_world")) else u.global_position
	if not muzzle.is_finite() or muzzle.is_zero_approx(): muzzle = u.global_position
	var leech_fx := Ra3SovietWeaponFx.on_fire_leeched(u, t, spec, muzzle)
	var shot:=Projectile.new()
	shot.setup(muzzle,t,spec,CombatMath.full_damage(spec,t.armor,bonus,null,t.ra2_armor,0.0,t),bonus,u.side,u)
	shot.splinters.leeched=spec.name
	if not leech_fx.is_empty(): shot.splinters["ra3_sov_fx"] = leech_fx
	u._battle_world().projectiles_root.add_child(shot)
	mount.left-=1
	mount.wait=spec.interval
	if mount.left<=0:
		mount.left=spec.burst
		mount.wait+=float(spec.reload)+float(spec.windup)

## Independent of the eight-shot salvo.
static func tick_twin(u,dt:float) -> void:
	var s:Dictionary=u.special
	s.gun_wait=maxf(0.0,float(s.get("gun_wait",0))-dt)
	var t=u.attack_target
	if s.gun_wait>0 or u._stun_timer>0 or u.logistics.air_lift<0.95 or not AlliedAbilities.alive(t):return
	if not u._weapon_target_valid(t) or not u._weapon_aligned(t) or u._cliff_blocks_weapon(t,u.weapon):return
	if u.fire_stance=="none" and not u.attack_ordered:return
	var left:int=s.get("gun_left",6)
	if left==6:Ra2Sfx.play("r3sfx_tech_twin1",u.global_position)
	s.gun_wait=0.5 if left==1 else 0.1
	s.gun_left=6 if left==1 else left-1
	var gun:Dictionary={"name":"twin_gun","damage":5.0,"attack_type":"bullet","projectile_speed":950.0}
	var bonus:Dictionary=u.bonuses.duplicate()
	bonus.economy_origin=CombatMath.Economy.game_of(u)
	var muzzle:Vector2 = u._weapon_muzzle()
	var gun_fx := Ra3SovietWeaponFx.on_fire(u, t, gun, muzzle, posmod(6 - left, 2))
	muzzle = gun_fx.get("muzzle_origin", muzzle)
	var hit:=Projectile.new()
	hit.setup(muzzle,t,gun,CombatMath.full_damage(gun,t.armor,bonus,null,t.ra2_armor,0.0,t),bonus,u.side,u)
	hit.splinters.twin_gun=true
	if not gun_fx.is_empty(): hit.splinters["ra3_sov_fx"] = gun_fx
	u._battle_world().projectiles_root.add_child(hit)

# SovietAntiStructureVehicleMIRVLauncher has ten distinct ProjectileNugget entries.
static func split_mirv(parent) -> void:
	var count:int=parent.splinters.mirv_count
	var center:Vector2=parent.target_point
	var pworld = parent.get_parent().get_parent() if parent.get_parent() != null else null
	if pworld is Battle:
		Ra3SovietWeaponFx.play_fx(pworld, parent.global_position, "FX_SOV_V4MissileLauncher_MIRVmissileSplit")
	var w:Dictionary={"damage":100.0,"attack_type":"shell","aoe":37.5,"projectile_speed":175.0}
	var mini_spec: Dictionary = Ra3SovietWeaponFx.bank().projectiles.SovietAntiStructureVehicleMIRVMiniRocketProjectile
	var axis:float=(center-parent._arc_from).angle()
	for i in count:
		var child:=Projectile.new()
		child.setup(parent.global_position,null,w,parent.damage,parent.attacker_bonus,parent.owner_side,parent.shooter())
		child.splinters.mirv_child=true
		child.splinters["ra3_sov_fx"]={"impact_fx":mini_spec.ground_impact,"trail_ps":mini_spec.particles,"trail_interval":0.06,"actor_id":"R3S_V4"}
		child.target_point=center+Vector2.from_angle(axis+2.39996323*i)*150.0*sqrt(float(i)/count)
		child.ra2_arcing=true
		child._arc_from=parent.global_position
		child._arc_to=child.target_point
		child._arc_len=child._arc_from.distance_to(child._arc_to)
		child._arc_dur=maxf(0.45,child._arc_len/child.speed)
		child._arc_h=parent._arc_z*0.25
		child.splinters.mirv_height=parent._arc_z
		parent.get_parent().add_child(child)

static func tick(u,dt:float) -> void:
	if u.unit_id=="R3S_HAMMER" and u.special.has("mount"):tick_mount(u,dt)
	if u.unit_id=="R3S_TWIN":tick_twin(u,dt)
	if u.unit_id == "R3S_NAT" and u.is_in_group(&"ra3_support_run"):
		if not u.has_meta(&"ra3_flight"):
			u.remove_from_group(&"ra3_support_run")
		else:
			var run: Dictionary = u.get_meta(&"ra3_flight")
			run.time += dt
			if run.time >= 2.25:
				u.remove_from_group(&"ra3_support_run")
				u.remove_meta(&"ra3_flight")
	if u.special.has("bomb_target"):advance_designation(u,dt)
	var s:Dictionary=u.special
	if s.has("mig_return_left"):
		s.mig_return_left -= dt
		if s.mig_return_left <= 0.0 or u.logistics.air_state != "returning":
			s.erase("mig_return_left")
	if s.has("nitrous"):
		s.nitrous-=dt
		if s.nitrous<=0:s.erase("nitrous")
	if not s.get("t1_mode",false):return
	match u.unit_id:
		"R3S_KIROV","R3S_DREAD":
			var loss=200.0 if u.unit_id=="R3S_KIROV" else 50.0
			u.hp=maxf(0.0,u.hp-loss*dt)
			if u.hp<=0:u._die()
		"R3S_TROOP":
			s.zap=s.get("zap",0.0)-dt
			if s.zap>0:return
			s.zap=0.35
			var w=u._battle_world()
			var zapped := 0
			for v in w.units:
				if w.actor_alive(v) and not BattleRequest.friendly(u.side,v.side) and v.embarked_in==null and not v.is_air_target() and not AlliedAbilities.infantry(v) and v.global_position.distance_to(u.global_position)<=105:
					v.stun(0.45*BattleClock.NORMAL_SCALE)
					var zbone := "FXBone_01" if (zapped % 2 == 0) else "FXBONE_02"
					Ra3SovietWeaponFx.spawn_lightning(w, u, v, u._weapon_muzzle(), zbone, "FX_TeslaTrooperFire", 0.85)
					zapped += 1
			if zapped == 0 and w.position_visible_to("ally", u.global_position):
				s.zap_pulse = int(s.get("zap_pulse", 0)) + 1
				if s.zap_pulse % 3 == 1:
					var ang := randf() * TAU
					var tip: Vector2 = u.global_position + Vector2.from_angle(ang) * 58.0
					Ra3SovietWeaponFx.spawn_lightning(w, u, tip, u._weapon_muzzle(), "FXBone_01", "FX_TeslaTrooperFire", 0.65)

static func tick_torpedoes(w,dt:float) -> void:
	var shots=w.allied_state.ra3_torpedoes
	for i in range(shots.size()-1,-1,-1):
		var shot=shots[i]
		var distance=minf(shot.left,300.0*dt)
		var last=shot.pos
		shot.pos+=shot.dir*distance
		shot.left-=distance
		shot.wake_t = float(shot.get("wake_t", 0.0)) + dt
		if shot.wake_t >= 0.06:
			shot.wake_t = 0.0
			Ra3SovietWeaponFx.spawn_particle_burst(w, shot.pos, ["SPTorpedoMoveBubbles", "TorpedoWaterWake", "SovietTorpedoTrail"], shot.dir.angle())
		for a in w.units+w.buildings:
			if not w.actor_alive(a) or BattleRequest.friendly(a.side,shot.side) or not w.in_water_world(a.global_position):continue
			if a is Unit and (a.embarked_in!=null or a.is_air_target()):continue
			if Geometry2D.get_closest_point_to_segment(a.global_position,last,shot.pos).distance_to(a.global_position)>a.radius+8:continue
			Ra2Sfx.play("r3sfx_akula_hit",shot.pos)
			Ra3SovietWeaponFx.play_fx(w, shot.pos, "FX_SovietAntiNavyShipTech2SuperTorpedoWarhead")
			a.receive_hit(300.0,"shell",{})
			shot.left=0.0
			break
		if shot.left<=0 or not w.in_water_world(shot.pos):shots.remove_at(i)
	if shots.is_empty():w.allied_state.erase("ra3_torpedoes")
