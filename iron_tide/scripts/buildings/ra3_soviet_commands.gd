extends RefCounted
## Command_SovietRecallAllAircraft and Command_RepairVehicle.
const MODE := "ra3_crane_repair"
const RANGE := 300.0
const LEASH := 450.0

static func available(b) -> bool:
	return is_instance_valid(b) and b.side=="ally" and not b.is_dead() and b.building_id in ["R3S_AIR","R3S_CRANE"]

static func cast(w) -> void:
	var b = w.selected_building
	if not available(b) or not b.is_operational() or b.is_building_unfinished():
		Events.emit_message("建筑尚未就绪")
		return
	if b.building_id=="R3S_AIR":
		var count := 0
		for plane in UnitLogistics.home_members(b).duplicate():
			if not w.actor_alive(plane) or plane.side!=b.side or plane.logistics.home!=b: continue
			if plane.logistics.air_state=="flying" and plane.logistics.request_return(b): count+=1
		Events.emit_message("已召回 %d 架飞机" % count)
		return
	if b.special.get("crane_reload",0.0)>0:
		Events.emit_message("维修指令正在冷却")
		return
	w.arm_command(MODE)

static func valid(b,u) -> bool:
	return b.battle.actor_alive(u) and BattleRequest.friendly(b.side,u.side) and u.embarked_in==null and not u.is_air and not u.is_air_target() and not AlliedAbilities.infantry(u) and not NavalContact.submerged(u) and u.hp<u.max_hp and u.can_receive_healing()

static func confirm(w,p: Vector2) -> void:
	var b = w.selected_building
	if not available(b) or b.building_id!="R3S_CRANE" or not b.is_operational() or b.under_construction or b.special.get("crane_reload",0.0)>0:
		w.arm_command("")
		return
	var target = null
	var best := INF
	for u in w.units:
		if not valid(b,u) or not w.actor_visible_to(b.side,u): continue
		var d := p.distance_to(u.global_position)
		if d < best and d <= u.radius+10 and b.global_position.distance_to(u.global_position)<=RANGE:
			target=u
			best=d
	if target==null:
		Events.emit_message("请选择范围内受损的友方载具")
		return
	if b.special.get("crane_target")!=target:
		b.special.crane_target=target
		b.special.crane_attach=4.0
	b.special.crane_order=target
	b.special.crane_reload=1.0
	w.arm_command("")

static func fleet(b) -> Array:
	var s: Dictionary = b.special
	if s.get("drone_side","") != b.side:
		s.erase("crane_target")
		if s.has("drone_side"):s.erase("crane_order")
		s.erase("repair_fleet")
		s.drone_side = b.side
	if not s.has("repair_fleet"):
		s.repair_fleet = []
		for i in 3:
			s.repair_fleet.append({"pos":b.global_position,"dir":Vector2.RIGHT,"hp":200.0,"left":0.0,"delay":4.0})
	if not b.is_in_group("ra3_cranes"): b.add_to_group("ra3_cranes")
	return s.repair_fleet

static func detach(d: Dictionary) -> void:
	d.erase("client")
	d.erase("spark_left")
	d.delay = 4.0

static func destroy(d: Dictionary) -> void:
	detach(d)
	d.hp = 0.0
	d.left = 10.0

static func pick(w,p:Vector2):
	var stage=w.stage_3d
	var native:bool=is_instance_valid(stage) and stage.ready_ok
	var cursor:Vector2=stage.resolve_pick_screen_pos(p) if native else p
	var best:=15.0
	var owner
	var index:=-1
	for b in w.get_tree().get_nodes_in_group("ra3_cranes"):
		if b.battle!=w or b.is_dead() or BattleRequest.friendly("ally",b.side) or not b.is_operational():continue
		var drones:Array=b.special.get("repair_fleet",[])
		for i in drones.size():
			var d:Dictionary=drones[i]
			if d.hp<=0:continue
			var lift:=18.0 if d.delay<=0 else 39.0
			var point:Vector2=d.pos+Iso.lift_world_offset(lift)
			if native:point=stage.world_3d_to_screen(stage.world_2d_to_3d(d.pos,true,lift/stage.world_px_per_3d))
			var distance:=cursor.distance_to(point)
			if distance>=best or not w.position_visible_to("ally",d.pos):continue
			best=distance
			owner=b
			index=i
	if index<0:return null
	var key:="RepairTarget%d"%index
	var proxy=owner.get_node_or_null(key)
	if is_instance_valid(proxy) and not proxy.is_queued_for_deletion():return proxy
	var target=load("res://scripts/units/ra3_repair_target.gd").new()
	target.name=key
	target.bind(owner,owner.special.repair_fleet[index])
	return target

static func sync_targets(b)->void:
	for i in 3:
		var proxy=b.get_node_or_null("RepairTarget%d"%i)
		if is_instance_valid(proxy) and not proxy.is_queued_for_deletion():proxy.refresh()

static func blast(world, p: Vector2, radius: float, damage: float, side: String, direct=null) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree(): return
	for b in world.get_tree().get_nodes_in_group("ra3_cranes"):
		if b.battle != world or b.is_dead() or BattleRequest.friendly(side,b.side): continue
		for d in b.special.get("repair_fleet",[]):
			if is_instance_valid(direct) and direct.has_meta("repair_helper") and is_same(d,direct.slot):continue
			if d.hp <= 0 or d.pos.distance_to(p) > radius+6.0: continue
			d.hp -= damage
			if d.hp <= 0: destroy(d)
		sync_targets(b)

static func claimed(b, u) -> bool:
	for crane in b.get_tree().get_nodes_in_group("ra3_cranes"):
		if crane.battle != b.battle or crane.is_dead(): continue
		for d in crane.special.get("repair_fleet",[]):
			if d.get("client")==u: return true
	return false

static func tick(b,dt:float) -> void:
	var s: Dictionary=b.special
	if s.has("crane_reload"):
		s.crane_reload-=dt
		if s.crane_reload<=0:s.erase("crane_reload")
	if b.under_construction:return
	var drones := fleet(b)
	if not b.is_operational():
		for d in drones:
			if d.hp>0: destroy(d)
		s.erase("crane_target")
		sync_targets(b)
		return
	var priority = s.get("crane_order")
	s.erase("crane_order")
	s.erase("crane_target")
	var scan := float(s.get("crane_scan",0.0))-dt
	for d in drones:
		if d.hp<=0 and d.left<=dt: scan=0.0
	s.crane_scan = 0.5 if scan<=0 else scan
	var nearby = preload("res://scripts/units/ra3_soviet_modes.gd").nearby(b.battle,b.global_position,LEASH) if scan<=0 else []
	for i in drones.size():
		var d: Dictionary = drones[i]
		var step := dt
		if d.hp<=0:
			step -= d.left
			d.left = maxf(0,-step)
			if step<0:continue
			d.hp=200.0
			d.pos=b.global_position
		d.age=float(d.get("age",0.0))+step
		var u = d.get("client")
		if not is_instance_valid(u) or not valid(b,u) or b.global_position.distance_to(u.global_position)>LEASH:
			detach(d)
			u=null
		if is_instance_valid(priority) and valid(b,priority) and b.global_position.distance_to(priority.global_position)<=LEASH and not claimed(b,priority):
			detach(d)
			u=priority
		if u==null:
			var best := LEASH*LEASH
			for candidate in nearby:
				if not candidate is Unit or not valid(b,candidate):continue
				var dist:float=b.global_position.distance_squared_to(candidate.global_position)
				if dist>best or claimed(b,candidate):continue
				u=candidate
				best=dist
		var goal:Vector2=b.global_position+Vector2.from_angle(TAU*i/3.0)*36.0
		if u!=null:
			d.client=u
			if not s.has("crane_target"):s.crane_target=u
			goal=u.global_position+(b.global_position-u.global_position).normalized()*(u.radius+12.0)
		var travel:float=d.pos.distance_to(goal)/225.0
		if travel>0.001:d.dir=d.pos.direction_to(goal)
		d.pos=d.pos.move_toward(goal,225.0*step)
		if u==null:continue
		var wait:float=maxf(d.delay,maxf(0.0,travel-18.0/225.0))
		d.delay=maxf(0.0,d.delay-step)
		if step>wait:
			u.heal((step-wait)*20.0,b)
			d.spark_left=float(d.get("spark_left",0.0))-(step-wait)
			if d.spark_left<=0:
				# Stagger the original short clips without advancing combat RNG.
				d.spark_left=0.45+0.5*fposmod(d.age*0.618+i*0.37,1.0)
				if b.battle.position_visible_to("ally",d.pos):
					Ra2Sfx.play("r3sfx_repair_sparks",d.pos)
		if u==s.crane_target:s.crane_attach=d.delay
	sync_targets(b)
	if not s.has("crane_target"):s.erase("crane_attach")
	if DisplayServer.get_name()!="headless" and not Ra3World3DStage.is_active_for(b.battle) and not b.has_meta("drone_views"):
		b.set_meta("drone_views",true)
		for i in 3:preload("res://scripts/world/ra3_support_view.gd").attach(b,b.battle,4+i)
