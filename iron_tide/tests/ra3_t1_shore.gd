extends Node
const T1=preload("res://scripts/units/ra3_soviet_t1.gd")
const SPEEDS={
	"R3S_BEAR":[85,85],"R3S_ENG":[40,40],"R3S_MINER":[50,50],"R3S_SPUT":[50,50],
	"R3S_DRONE":[150,125],"R3S_FROG":[100,100],"R3S_RAY":[50,100],"R3S_MCV":[50,50],
}
var failed:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func _ready() -> void:
	seed(20261203)
	BattleRequest.configure_skirmish("ra2",{"country":"苏联 (RA3)","enemy_country":"苏俄","map_layout":"coast","opening":"prebuilt","map_size":3200,"fog_of_war":false})
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	var w=screen.battle
	var actors: Array=[]
	for id in SPEEDS:
		var u=w.spawn_unit(id,"ally",Vector2(1690,950+actors.size()*130))
		u.process_mode=Node.PROCESS_MODE_ALWAYS
		actors.append(u)
		check(u.is_amphibious and not w.in_water_world(u.position),id+" 陆地出生")
		check(is_equal_approx(u.data.speed*T1.speed_scale(u),SPEEDS[id][0]*1.5),id+" 陆速")
	for wet in [true,false]:
		var goals: Array[Vector2]=[]
		for i in actors.size():
			var goal:=Vector2(2070 if wet else 1690,950+i*130)
			goals.append(goal)
			actors[i].order_move(goal)
		var reached: Dictionary={}
		for frame in 900:
			await get_tree().physics_frame
			for i in actors.size():
				var u=actors[i]
				if reached.has(i) or u.position.distance_to(goals[i])>32: continue
				if w.in_water_world(u.position)!=wet: continue
				reached[i]=true
				check(is_equal_approx(u.data.speed*T1.speed_scale(u),SPEEDS[u.unit_id][int(wet)]*1.5),u.unit_id+" 过岸速度")
			if reached.size()==actors.size(): break
		for i in actors.size():
			check(reached.has(i),actors[i].unit_id+(" 入水 " if wet else " 返岸 ")+str(actors[i].position))
		print("CROSS ",wet," ",reached.size())
	screen.free()
	print("T1_SHORE checks=",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)

