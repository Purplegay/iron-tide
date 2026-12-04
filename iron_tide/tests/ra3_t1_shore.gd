extends Node
const T1=preload("res://scripts/units/ra3_soviet_t1.gd")
const ModelFactory=preload("res://scripts/render/native_unit_model.gd")
const NativeFx=preload("res://scripts/render/native_fx.gd")
const SPEEDS={
	"R3S_BEAR":[85,85],"R3S_ENG":[40,40],"R3S_MINER":[50,50],"R3S_SPUT":[50,50],
	"R3S_DRONE":[150,125],"R3S_FROG":[100,100],"R3S_RAY":[50,100],"R3S_MCV":[50,50],
	"R3S_NAT":[60,60],"R3S_GRIND":[60,50],
}
const EXPECT_STATES={
	"R3S_BEAR":{"to_water":"SWMA","to_water_rev":false,"water_move":"SWMB","water_idle":"WAIDA","to_land":"SWMC","to_land_rev":false},
	"R3S_NAT":{"to_water":"SWMA","to_water_rev":false,"water_move":"SWMB","water_idle":"WAIDA","to_land":"SWMC","to_land_rev":false},
	"R3S_DRONE":{"to_water":"SWMA","to_water_rev":false,"water_move":"SWMB","water_idle":"WAIDA","to_land":"SWMA","to_land_rev":true},
	"R3S_ENG":{"to_water":"","to_water_rev":false,"water_move":"BOAT_MOVA","water_idle":"BOAT_BIDA","to_land":"","to_land_rev":false},
	"R3S_MINER":{"to_water":"WTRA","to_water_rev":false,"water_move":"WMOV","water_idle":"WIDL","to_land":"WTRA","to_land_rev":true},
	"R3S_SPUT":{"to_water":"PONTOON_TRANS","to_water_rev":false,"water_move":"PONTOON_IDLA","water_idle":"PONTOON_TRANS","to_land":"PONTOON_TRANS","to_land_rev":true},
	"R3S_GRIND":{"to_water":"WTRANS","to_water_rev":false,"water_move":"WIDL","water_idle":"WIDL","to_land":"WTRANS","to_land_rev":true},
	"R3S_FROG":{"to_water":"TRANS","to_water_rev":true,"water_move":"TRANS","water_idle":"TRANS","to_land":"TRANS","to_land_rev":false},
	"R3S_MCV":{"to_water":"WTR","to_water_rev":false,"water_move":"WIDL","water_idle":"WIDL","to_land":"WTR2","to_land_rev":true},
	"R3S_RAY":{"to_water":"TRANS1","to_water_rev":false,"water_move":"WIDLA","water_idle":"WIDLA","to_land":"TRANS2","to_land_rev":false},
}
var failed:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func _build_model(u):
	var m=ModelFactory.new_for_data(u.data)
	m.actor=u
	u.add_child(m)
	m._build()
	u._ra3_model=m
	return m

func _step_model(m, moved:bool, step:float=0.05) -> void:
	m._cnc4_moved=moved
	m._sample(step)

func _verify_model_states(w) -> void:
	var land_pos:=Vector2(1690,1200)
	var water_pos:=Vector2(2120,1200)
	check(not w.in_water_world(land_pos) and w.in_water_world(water_pos),"测试陆水点位有效")
	for id in EXPECT_STATES:
		var spec:Dictionary=EXPECT_STATES[id]
		var u=w.spawn_unit(id,"ally",land_pos)
		var m=_build_model(u)
		_step_model(m,false,0.05)
		if id=="R3S_ENG":
			check(not m.parts["BOAT_SUENGINEER"].visible and m.parts["SUENGINEER"].visible,"R3S_ENG 陆地隐藏小艇显示人形")
		# 陆地 -> 入水过渡
		u.global_position=water_pos
		_step_model(m,true,0.05)
		if not str(spec.to_water).is_empty():
			check(m.clip_name==spec.to_water,id+" 入水过渡="+m.clip_name+" 期望 "+spec.to_water)
			check(m._shore_reverse==spec.to_water_rev,id+" 入水方向="+str(m._shore_reverse))
			for _k in 80:
				_step_model(m,true,0.05)
		# 水上移动
		_step_model(m,true,0.05)
		check(m.clip_name==spec.water_move,id+" 水上移动="+m.clip_name+" 期望 "+spec.water_move)
		if id=="R3S_ENG":
			check(m.parts["BOAT_SUENGINEER"].visible and not m.parts["SUENGINEER"].visible,"R3S_ENG 水上显示小艇隐藏人形")
		# 水上待机
		_step_model(m,false,0.05)
		check(m.clip_name==spec.water_idle,id+" 水上待机="+m.clip_name+" 期望 "+spec.water_idle)
		# 水上特例动作验证
		if id=="R3S_DRONE":
			u.special["cnc4_fire_seq"]=int(u.special.get("cnc4_fire_seq",0))+1
			_step_model(m,false,0.05)
			check(m.clip_name=="WATKA","R3S_DRONE 水上攻击步兵=WATKA 实际 "+m.clip_name)
			for _k in 30:
				_step_model(m,false,0.05)
			check(m.clip_name=="WAIDA","R3S_DRONE 水上攻击结束后恢复 WAIDA 实际 "+m.clip_name)
			u.special["t1_mode"]=true
			m.show_stasis_cycle(0.3)
			_step_model(m,false,0.05)
			check(m.clip_name=="ATKB","R3S_DRONE 水上静滞射线=ATKB 实际 "+m.clip_name)
			u.special["t1_mode"]=false
			_step_model(m,false,0.05)
		elif id=="R3S_RAY":
			u.special["cnc4_fire_seq"]=int(u.special.get("cnc4_fire_seq",0))+1
			_step_model(m,false,0.05)
			check(m.clip_name=="WIDLA","R3S_RAY 水上开火保持 WIDLA 不弹出陆地腿 实际 "+m.clip_name)
		elif id=="R3S_NAT":
			u.special["bomb_target"]=land_pos
			_step_model(m,false,0.05)
			check(m.clip_name=="WPNTA","R3S_NAT 水上空袭点标=WPNTA 实际 "+m.clip_name)
			u.special.erase("bomb_target")
			u._stun_timer=2.0
			_step_model(m,false,0.05)
			check(m.clip_name=="WCWRA","R3S_NAT 水上晕眩=WCWRA 实际 "+m.clip_name)
			u._stun_timer=0.0
		elif id=="R3S_BEAR":
			u.special["t1_roar"]=1.0
			_step_model(m,false,0.05)
			check(m.clip_name=="WRORA","R3S_BEAR 水上咆哮=WRORA 实际 "+m.clip_name)
			u.special.erase("t1_roar")
			u._stun_timer=2.0
			_step_model(m,false,0.05)
			check(m.clip_name=="WCWRA","R3S_BEAR 水上晕眩=WCWRA 实际 "+m.clip_name)
			u._stun_timer=0.0
		elif id=="R3S_ENG":
			u._stun_timer=2.0
			_step_model(m,false,0.05)
			check(m.clip_name=="BOAT_CWRA","R3S_ENG 水上晕眩=BOAT_CWRA 实际 "+m.clip_name)
			u._stun_timer=0.0
			u.special["psi_flight"]=true
			_step_model(m,false,0.05)
			check(m.clip_name=="BOAT_WFLYA","R3S_ENG 水上浮空=BOAT_WFLYA 实际 "+m.clip_name)
			u.special.erase("psi_flight")
			u.special["cnc4_fire_seq"]=int(u.special.get("cnc4_fire_seq",0))+1
			_step_model(m,false,0.05)
			check(m.clip_name=="BOAT_ATKB","R3S_ENG 水上开火=BOAT_ATKB 实际 "+m.clip_name)
			for _k in 30:
				_step_model(m,false,0.05)
			check(m.clip_name=="BOAT_BIDA","R3S_ENG 水上开火结束后恢复 BOAT_BIDA 实际 "+m.clip_name)
		elif id=="R3S_SPUT":
			check(m.parts.has("PONTOON_NEWSKIN"),"R3S_SPUT 含浮筒子网格 PONTOON_NEWSKIN")
			var b14:int=m.bone_indices.get("PONTOON_BONE_39648709",-1)
			check(b14>=0 and absf(m.rig.get_bone_pose_position(b14).z-m.rests[b14].origin.z)>10.0,"R3S_SPUT 水上静止浮筒保持展开")
		# 水上 -> 上岸过渡
		u.global_position=land_pos
		_step_model(m,true,0.05)
		if not str(spec.to_land).is_empty():
			check(m.clip_name==spec.to_land,id+" 上岸过渡="+m.clip_name+" 期望 "+spec.to_land)
			check(m._shore_reverse==spec.to_land_rev,id+" 上岸方向="+str(m._shore_reverse))
			for _k in 80:
				_step_model(m,true,0.05)
		if id=="R3S_SPUT":
			var b14_land:int=m.bone_indices.get("PONTOON_BONE_39648709",-1)
			check(b14_land>=0 and absf(m.rig.get_bone_pose_position(b14_land).z-m.rests[b14_land].origin.z)<0.5,"R3S_SPUT 上岸后浮筒收回")
		elif id=="R3S_ENG":
			check(not m.parts["BOAT_SUENGINEER"].visible and m.parts["SUENGINEER"].visible,"R3S_ENG 上岸隐藏小艇恢复人形")
		# 水上死亡检查（R3S_DRONE WDTA / R3S_ENG BOAT_DIEA + 部件显隐）
		if id in ["R3S_DRONE","R3S_ENG"]:
			NativeFx._allow_headless_layer=true
			u.global_position=water_pos
			_step_model(m,false,0.05)
			u._die()
			var layer:=NativeFx._layer()
			var matched_die:=""
			var boat_ok:=true
			for c in layer.get_children():
				if c is NativeFx.Cnc4UnitDeathNode and c._uid==id:
					matched_die=c._die_clip
					if id=="R3S_ENG":
						boat_ok=c._model.parts["BOAT_SUENGINEER"].visible and not c._model.parts["SUENGINEER"].visible
			check(matched_die==("WDTA" if id=="R3S_DRONE" else "BOAT_DIEA"),id+" 水上死亡剪辑="+matched_die)
			if id=="R3S_ENG":
				check(boat_ok,"R3S_ENG 水上死亡保持小艇可见")
			NativeFx._allow_headless_layer=false
		else:
			u.free()

	# 验证百合子水上死亡状态机映射
	var y_model=preload("res://scripts/units/yuriko_model.gd").new()
	y_model.states=y_model.school_states.duplicate()
	var y_unit=w.spawn_unit("R3S_NAT","ally",water_pos)
	y_unit._dead=true
	y_unit._crush_death=false
	y_unit.velocity=Vector2.ZERO
	check(y_model.actor_state(y_unit)=="DYING OVER_WATER","YURIKO 水上静止死亡=DYING OVER_WATER")
	y_unit.velocity=Vector2(40,0)
	check(y_model.actor_state(y_unit)=="DYING OVER_WATER DYING_WASMOVING","YURIKO 水上移动死亡=DYING OVER_WATER DYING_WASMOVING")
	y_unit._crush_death=true
	check(y_model.actor_state(y_unit)=="DYING SPLATTED OVER_WATER","YURIKO 水上摔落死亡=DYING SPLATTED OVER_WATER")
	y_unit.free()
	y_model.free()

func _ready() -> void:
	seed(20261203)
	BattleRequest.configure_skirmish("ra2",{"country":"苏联 (RA3)","enemy_country":"苏俄","map_layout":"coast","opening":"prebuilt","map_size":3200,"fog_of_war":false})
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	var w=screen.battle
	var actors: Array=[]
	for id in SPEEDS:
		var u=w.spawn_unit(id,"ally",Vector2(1690,950+actors.size()*100))
		u.process_mode=Node.PROCESS_MODE_ALWAYS
		actors.append(u)
		check(u.is_amphibious and not w.in_water_world(u.position),id+" 陆地出生")
		check(is_equal_approx(u.data.speed*T1.speed_scale(u),SPEEDS[id][0]*1.5),id+" 陆速")
	for wet in [true,false]:
		var goals: Array[Vector2]=[]
		for i in actors.size():
			var goal:=Vector2(2070 if wet else 1690,950+i*100)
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
	_verify_model_states(w)
	screen.free()
	print("T1_SHORE checks=",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)
