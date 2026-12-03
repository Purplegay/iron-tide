extends Node
const Economy=preload("res://scripts/world/economy_cycle.gd")
var failed:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func _ready() -> void:
	for layout in ["coast","yr_isleland","yr_dryheat"]:
		await exercise(layout)
	print("T1_ECONOMY ",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)

func exercise(layout:String) -> void:
	seed(20261203)
	BattleRequest.configure_skirmish("ra2",{"country":"苏联 (RA3)","enemy_country":"苏俄","map_layout":layout,"opening":"prebuilt","map_size":3200,"starting_funds":10000,"fog_of_war":false})
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var w=screen.battle
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	var miners=w.units.filter(func(u):return u.unit_id=="R3S_MINER" and u.side=="ally")
	check(not miners.is_empty(),layout+" 初始矿车")
	if miners.is_empty():
		screen.free()
		return
	var miner=miners[0]
	var home=miner.home_base
	if layout=="coast":
		var pos:=Vector2(2890,1750)
		check(w.build_spot_ok(pos,GameData.get_building("R3S_REF"),true,"ally",null,false,null,true,0).ok,"海上矿场选址")
		home.remove_from_group("ore_refineries")
		home=w._place_building("R3S_REF","ally",pos,true)
		var dock:Vector2=home.refinery_dock_point(miner.radius)
		print("SEA ",pos," ",dock," ",w.in_water_world(dock)," ",home.is_operational())
		check(w.in_water_world(dock) and Economy.refinery_accessible(miner,home),"海上矿场可达")
		check(not Economy.landing_clear(w,dock,miner.radius),"普通陆地泊位拒绝水面")
		check(Economy.miner_landing_clear(w,dock,miner.radius,miner),"海上泊位可用")
		for node in get_tree().get_nodes_in_group("resource_nodes"):
			node.amount=0
		var ore:=ResourceNode.new()
		ore.position=Vector2(1640,1750)
		w.add_child(ore)
		check(not w.in_water_world(ore.position),"海岸陆地矿点")
		miner.position=dock+home.dock_outward()*miner.DOCK_STAGE_BACK
		w.select_unit(miner, false)
		check(w.command_cursor.resolve(ore.position) == "harvest", "矿车悬停散矿")
		w._issue_order(ore.position)
		check(miner.resource_node == ore and miner.harvest_state == "to_node", "右键派车采矿")
		w.clear_selection()
	check(is_instance_valid(home),layout+" 有矿场")
	check(is_equal_approx(miner.unload_time,2*BattleClock.NORMAL_SCALE),layout+" 卸矿两秒")
	if is_instance_valid(home):
		home.process_mode=Node.PROCESS_MODE_ALWAYS
		miner.process_mode=Node.PROCESS_MODE_ALWAYS
		await cycles(w,miner,home,layout)
	screen.free()
	await get_tree().process_frame

func cycles(w,miner,home,layout:String) -> void:
	var paid:=0
	var unloading:=false
	var before:float=w.funds_for("ally")
	var expected:=0.0
	var start:=0
	var last:=""
	var saved: Dictionary={}
	var remaining:=0.0
	var held:=0.0
	var balance:=0.0
	for i in 9000:
		await get_tree().physics_frame
		if miner.harvest_state!=last:
			last=miner.harvest_state
			if layout=="coast" and last=="harvesting":
				check(not w.in_water_world(miner.position),"矿车上岸采矿")
			print(layout," ",i," ",last," ",miner.position," ",miner.cargo," ",w.funds_for("ally"))
		if last=="unloading" and not unloading:
			unloading=true
			start=i
			expected=before+miner.cargo_value()
			if layout=="coast":
				check(w.in_water_world(miner.position),"矿车下水卸矿")
			check(miner.home_base==home and miner.cargo>0 and home.refinery_traffic.index_of(home,miner)==0,layout+" 队首卸矿")
			check(w.funds_for("ally")==before,layout+" 卸矿前不结算")
		if layout=="coast" and unloading and paid==1 and saved.is_empty() and miner._unload_timer>0 and miner._unload_timer<=miner.unload_time*0.5:
			remaining=miner._unload_timer
			held=miner.cargo_value()
			balance=w.funds_for("ally")
			var codec=preload("res://scripts/save/battle_snapshot.gd").new()
			saved=bytes_to_var(var_to_bytes(codec.capture(w)))
		if unloading and miner.cargo==0:
			check(is_equal_approx(w.funds_for("ally"),expected) and last=="to_node",layout+" 到账再出发")
			check(absf((i-start)*Engine.time_scale/Engine.physics_ticks_per_second/BattleClock.NORMAL_SCALE-2.0)<=Engine.time_scale/Engine.physics_ticks_per_second/BattleClock.NORMAL_SCALE+0.001,layout+" 实际卸矿时长")
			unloading=false
			before=w.funds_for("ally")
			paid+=1
			if paid==2: break
	print("ROUNDS ",layout," ",paid," ",miner.position," ",miner.harvest_state," ",miner._dock_pt)
	check(paid==2,layout+" 连续两趟")
	if layout!="coast": return
	check(not saved.is_empty(),"海上卸矿中途抓取快照")
	if saved.is_empty(): return
	preload("res://scripts/save/battle_snapshot.gd").new().restore(w,saved)
	var restored=w.units.filter(func(u):return u.unit_id=="R3S_MINER" and u.side=="ally" and u.harvest_state=="unloading")
	check(restored.size()==1,"恢复正在卸矿的矿车")
	get_tree().paused=false
	w.paused=false
	if restored.size()!=1: return
	var truck=restored[0]
	check(truck._dock_locked and truck._dock_home==truck.home_base and w.in_water_world(truck.position),"恢复水上泊位")
	check(is_equal_approx(truck._unload_timer,remaining) and is_equal_approx(truck.cargo_value(),held),"恢复货量和剩余时间")
	check(is_equal_approx(balance,w.funds_for("ally")),"读档不发钱")
	# The parent screen is disabled. Re-enable the restored body in the physics space.
	truck.process_mode=Node.PROCESS_MODE_ALWAYS
	truck.set_physics_process(false)
	await get_tree().physics_frame
	var sounds_before:int=Ra2Sfx.a_plays
	truck._process_harvester(remaining*0.9)
	check(Ra2Sfx.a_plays==sounds_before,"后半程读档不重播托盘和抓矿音效")
	check(truck.cargo>0 and is_equal_approx(balance,w.funds_for("ally")),"剩余时间未到不结算")
	truck._process_harvester(remaining*0.1+0.001)
	check(truck.cargo==0 and is_equal_approx(balance+held,w.funds_for("ally")),"恢复后结清货款")
	var sound_state=truck.home_base.t1_audio()
	check(sound_state.returning==0.0,"读档结算启动回位")
	sounds_before=Ra2Sfx.a_plays
	sound_state.building(truck.home_base,3.0)
	check(Ra2Sfx.a_plays==sounds_before+2,"读档后只播放落矿与回转")
	truck._process_harvester(0.1)
	check(is_equal_approx(balance+held,w.funds_for("ally")),"离场不重复到账")

