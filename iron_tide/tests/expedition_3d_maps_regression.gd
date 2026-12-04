extends "res://tests/expedition_regression.gd"
const StageMarks=preload("res://scripts/expedition/stage_markers.gd")

class TerrainProbe extends Ra3World3DStage:
	func screen_to_world_2d(pixel: Vector2) -> Vector2:
		return Vector2(1100,850) + Vector2(-pixel.y,pixel.x)*2.0

func check_projection_and_chute() -> void:
	var order = preload("res://scripts/expedition/keepsake_orders.gd").new()
	order.world = battle
	var probe := TerrainProbe.new()
	probe.ready_ok = true
	battle.stage_3d = probe
	var pixel := Vector2(120,90)
	order.aim_anchor = order.aim_point(pixel)
	order.aim_press_screen = pixel
	order.aim_cursor_screen = pixel + Vector2(60,0)
	check(order.aim_anchor == Vector2(920,1090) and order.aim_heading(order.aim_anchor).is_equal_approx(Vector2.DOWN),prefix+"地形拾取与拖拽方向")
	battle.stage_3d = null
	check(order.aim_point(pixel).is_equal_approx(battle.get_canvas_transform().affine_inverse()*pixel),prefix+"二维坐标回退")
	probe.free()
	order.free()
	var sheet := Image.load_from_file("res://assets/ra2/shp/PARACH.png")
	var original: Image = sheet.duplicate()
	preload("res://scripts/world/american_paradrop.gd").whiten_canopy(sheet)
	var white := 0
	var intact := true
	for y in range(372,465):
		for x in range(102):
			var a := original.get_pixel(x,y)
			var b := sheet.get_pixel(x,y)
			if a.a != b.a or (y >= 436 and a != b): intact = false
			if b.a > 0.8 and b.r == b.g and b.g == b.b and b.r > 0.72: white += 1
	check(intact and white > 100,prefix+"白色伞面保留透明度和伞绳",white)

func check_stranded_box(runtime) -> void:
	var nav = battle.path_service
	var home: Vector2 = runtime.tasks.state.origin
	var blocked := Vector2.INF
	for i in range(1,101):
		var p: Vector2 = home.lerp(Vector2.ZERO,i/100.0)
		if nav.is_blocked(p):
			blocked = p
			break
	check(blocked.is_finite(),prefix+"找到不可通行的黑匣子测试点")
	if not blocked.is_finite(): return
	var box := {"phase":"open","cargo":blocked,"position":runtime.tasks.state.points[1],"depot":home,"id":"probe_box","done":false,"failed":false}
	var missions = runtime.field_ops.missions
	missions.ensure_box_site(box)
	var route: PackedVector2Array = nav.find_path(home,box.cargo)
	check(not nav.is_blocked(box.cargo) and not route.is_empty() and route[-1].distance_to(box.cargo)<=missions.BOX_HALF_WIDTH,prefix+"黑匣子落点可抵达")
	var carrier = battle.spawn_unit("HTK","ally",box.cargo)
	carrier.position = box.cargo
	missions.try_pick_box(box)
	check(box.phase=="carry" and carrier.special.get("field_box","")==box.id,prefix+"防空履带车接触拾取")
	if box.phase=="carry":
		missions.send_box(box,carrier,0)
		check(missions.near(carrier.position,home) or (carrier.has_move_order and missions.near(carrier.move_target,home)),prefix+"履带车获可达交付目标")
		missions.drop_box(box,carrier)
	carrier.queue_free()

func _ready() -> void:
	output_dir=OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	MetaProgress.reset_save()
	var found:Dictionary={}
	for n in 2048:
		for route in Campaign.routes({"stage":1,"seed":n,"history":[],"active_roster":["E1"]}):
			if route.map in Campaign.MAPS_3D:found[route.map]=true
	var safe:=true
	var multi_3d_seen:=false
	for n in 256:
		var sample:={"stage":8,"seed":n,"history":[],"active_roster":["E1"],"field_contacts":[{"stage":8}]}
		var rs:=Campaign.routes(sample)
		for i in rs.size():
			var route:Dictionary=rs[i]
			var need:int=mini(4,1+Campaign.hostile_houses(8,i)+1)
			if int(Campaign.STARTS.get(route.map,2))<need or route.support_contacts.is_empty():safe=false
			if route.map in Campaign.MAPS_3D:multi_3d_seen=true
		sample.field_contacts=[]
		var r1:Dictionary=Campaign.routes(sample)[1]
		if int(Campaign.STARTS.get(r1.map,2))<3:safe=false
		if r1.map in Campaign.MAPS_3D:multi_3d_seen=true
	check(safe and multi_3d_seen,"多阵营与援军保留席位且纳入多席3D图")
	check(found.size()==Campaign.MAPS_3D.size(),"全量3D图自然抽取",{"got":found.size(),"expected":Campaign.MAPS_3D.size()})
	var selected:Array=Campaign.MAPS_3D
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			selected=[]
			for part in arg.substr(7).split(","):
				var cleaned:=part.strip_edges()
				if cleaned in Campaign.MAPS_3D:selected.append(cleaned)
	var deep_maps:=["ra3_infinity_isle","ra3_hard_lesson","ra3_repair_bay","ra3_desolation","ra3_sub_zero_hour"]
	for id:String in selected:
		check(Ra3World3DStage.has_3d_map(id) and Campaign.map_name(id).contains("红警3"),id+" 资源与名称")
		var stages:Array=[1,2,3,4,6,8,9,11,13,17,20] if id in deep_maps else [1,3,16,20]
		for stage in stages:
			await exercise_map(id,stage)
		if id in deep_maps:
			await exercise_map(id,11,true)
	print("EXP3D checks=",checks.size()," failed=",failed)
	FileAccess.open(output_dir.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify(checks))
	get_tree().quit(0 if failed==0 else 1)

func exercise_map(id:String,stage:int,lose:=false) -> void:
	prefix=id+" "+str(stage)+" "
	print("START ",prefix)
	new_ready("美国",stage,id)
	if stage==1:
		var next:Dictionary=Expedition.state.duplicate(true)
		Army.add_unit(next,"DEST",1)
		next.active_roster=["E1","DEST"]
		if not "DEST" in next.licenses:next.licenses.append("DEST")
		Expedition.commit(next)
	if not Expedition.launch(0):
		check(false,prefix+"出发",Expedition.error)
		return
	if not instantiate_battle():
		await finish()
		return
	if stage==1: check_projection_and_chute()
	var runtime=screen.expedition_runtime
	var tasks=runtime.tasks
	if stage==1: check_stranded_box(runtime)
	check(battle.map_layout()==id and battle.path_service.native_map_id==id,prefix+"地图与寻路")
	check(tasks.state.points.all(func(p):return battle.path_service.same_zone(tasks.state.origin,p)),prefix+"任务点可达")
	var marks:=StageMarks.markers(tasks)
	check(not marks.is_empty() and marks.all(func(m):return m.position.is_finite()),prefix+"世界标记")
	if stage==3:
		tasks.state.escort_pending={"position":tasks.state.points[1],"due":tasks.state.elapsed+5.0}
		check(StageMarks.markers(tasks).any(func(m):return m.key=="escort_raid" and m.countdown==5),prefix+"护送倒计时")
		tasks.state.erase("escort_pending")
	if stage==1:
		print("NAVY ",id," reserve=",runtime.fleet_in_reserve," yard=","GAYARD" in battle.owned_building_ids())
		check(runtime.fleet_in_reserve==(id not in Campaign.NAVAL),prefix+"船厂或预备队")
		runtime.reinforcement_clock=9999.0
		runtime._process_reinforcements()
		var deployed:bool=battle.units.any(func(u):return u.side=="ally" and u.unit_id=="DEST" and battle.actor_alive(u))
		check(deployed==(id in Campaign.NAVAL),prefix+"舰艇实际部署")
		var relay:Array=runtime.field_ops.data.objectives.filter(func(o):return o.kind=="gdi_relay")
		check(relay.size()==1,prefix+"中继站")
		if not relay.is_empty():
			runtime.field_ops.track("gdi_relay")
			var stage_view:=Ra3World3DStage.new()
			stage_view.map_center_2d=Vector2.ONE*battle.map_size*0.5
			stage_view.expedition_tasks=tasks
			stage_view.ready_ok=true
			battle.stage_3d=stage_view
			runtime.field_ops.focus_next()
			check(stage_view.xz_3d_to_world_2d(stage_view.cam_goal_xz).distance_to(relay[0].position)<0.1,prefix+"3D 支线定位")
			tasks.focus_next()
			check(stage_view.xz_3d_to_world_2d(stage_view.cam_goal_xz).distance_to(tasks.state.points[1])<0.1,prefix+"3D 主线定位")
			battle.stage_3d=null
			stage_view.free()
			var crew=battle.spawn_unit("E1","ally",relay[0].position)
			crew.position=relay[0].position
			runtime.field_ops.tick(5.0)
			check(StageMarks.markers(tasks).any(func(m):return m.key=="gdi_relay" and m.get("tracked",false) and m.meter>0),prefix+"追踪与进度")
			check(screen.hud.minimap.objective_marks().any(func(m):return m.key=="gdi_relay" and m.position==relay[0].position),prefix+"小地图同步")
		check(Expedition.checkpoint(battle),prefix+"存档",Expedition.error)
		await finish()
		check(Expedition.load_run() and Expedition.prepare_battle(),prefix+"读档",Expedition.error)
		if not instantiate_battle():
			await finish()
			return
		tasks=screen.expedition_runtime.tasks
		check(battle.map_layout()==id and StageMarks.markers(tasks).any(func(m):return m.key=="gdi_relay" and m.get("tracked",false) and m.meter>0),prefix+"恢复中继站")
		screen.expedition_runtime.field_ops.tick(16.0)
	if lose:
		battle.end_battle(false)
		check(Expedition.state.phase=="failed" and Expedition.state.history.is_empty(),prefix+"战败不发奖")
	else:
		satisfy_objective(tasks)
		check(battle.ended and Expedition.state.stage==stage+1 and Expedition.state.phase=="reward",prefix+"胜利推进",Expedition.error)
		if stage==1 and battle.ended:
			check(Expedition.state.history.back().income.get("cnc4_xp",0)==500,prefix+"中继站奖励")
			check(Expedition.choose(0) and Expedition.choose(0) and Expedition.resolve_event(0,Expedition.event_token()) and Expedition.state.phase=="ready",prefix+"进入下一关营地")
	await finish()
