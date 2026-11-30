extends RefCounted

const ROUTES := ["0","1","2"]
const SPACING := 46.0
const LENGTH := 4
const INTERVAL := 5.0
const ENTER_REACH := 28.0
const ENTER_TIMEOUT := 3.0

static func slots(world, plant, street:Vector2) -> Array:
	if plant.special.has("civilian_queue_slots"): return plant.special.civilian_queue_slots
	var direction:Vector2 = plant.position.direction_to(street)
	for turn in [0,1,-1,2,-2,3,-3,4]:
		var axis := direction.rotated(float(turn)*PI/4)
		var gate:Vector2 = plant.position + axis*(plant.footprint_clearance(axis)+30.0)
		var points:Array = []
		for i in LENGTH+1:
			var point := gate+axis*SPACING*i
			if world.path_service.is_blocked(point,false): break
			points.append(point)
		if points.size()==LENGTH+1:
			plant.special.civilian_queue_slots=points
			return points
	return []

static func advance(world,plant,line:Array,elapsed:float) -> void:
	var points:Array=plant.special.get("civilian_queue_slots",[])
	if points.is_empty(): return
	var key:String=str(plant.special.get("hollywood_plant",""))
	var wait:=maxf(0.0,float(plant.special.get("civilian_queue_wait",INTERVAL))-elapsed)
	var entering:=false
	var waiting:Array=[]
	for u in line:
		if u.special.has("hollywood_entering_plant"): entering=true
		else: waiting.append(u)
	# World.units retains creation order, including on restore.
	for i in waiting.size():
		var u=waiting[i]
		var goal:Vector2=points[mini(i,points.size()-1)]
		if u.position.distance_to(goal)>18.0:
			if not u.has_move_order or u.move_target.distance_to(goal)>10.0:
				u.order_move(goal,false,null,world.path_for_unit(u,goal))
		elif i==0 and not entering and wait<=0.0 and (not u.special.has("hollywood_resident_trigger") or u.special.has("hollywood_resident_change")):
			wait=INTERVAL
			entering=true
			u.special.hollywood_entering_plant=key
			u.special.hollywood_enter_elapsed=0.0
			u.order_stop(false)
	plant.special.civilian_queue_wait=wait

static func tick_entries(world, dt:float) -> void:
	if dt <= 0.0: return
	var active:Dictionary={}
	for b in world.buildings:
		if world.actor_alive(b) and b.side=="enemy" and b.special.has("hollywood_plant") and not b.special.get("hollywood_infiltrated",false):
			active[str(b.special.hollywood_plant)]=b
	for u in world.units.duplicate():
		if not world.actor_alive(u) or not u.special.has("hollywood_entering_plant"): continue
		var key:String=str(u.special.get("hollywood_entering_plant",""))
		var plant=active.get(key)
		if plant==null:
			u.special.erase("hollywood_entering_plant")
			u.special.erase("hollywood_enter_elapsed")
			u.velocity=Vector2.ZERO
			continue
		u.has_move_order=false
		var elapsed:float=float(u.special.get("hollywood_enter_elapsed",0.0))+dt
		u.special.hollywood_enter_elapsed=elapsed
		var target_pos:Vector2=plant.position
		var dist:float=u.position.distance_to(target_pos)
		if dist>ENTER_REACH and elapsed<ENTER_TIMEOUT:
			var step:float=minf(u.move_speed*dt,dist)
			var motion:Vector2=u.position.direction_to(target_pos)*step
			u._face(target_pos)
			u.velocity=motion/maxf(dt,0.001)
			var already_excluded:bool=u.get_collision_exceptions().has(plant)
			if not already_excluded: u.add_collision_exception_with(plant)
			u.move_with_traffic_exceptions(motion)
			if not already_excluded: u.remove_collision_exception_with(plant)
			continue
		plant.play_special()
		preload("res://scripts/world/yuri_support.gd").play_building_fx(world, "grinder", plant.art_center(), plant.position, 100.0)
		world.allied_state.hollywood.lost+=1
		world.credit_side("enemy",100)
		AlliedAbilities.consume(u)
