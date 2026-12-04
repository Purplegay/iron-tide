extends "res://tests/logistics_regression.gd"

func _ready() -> void:
	if OS.get_environment("IRON_TIDE_REPORT_DIR").is_empty() or not OS.get_user_data_dir().replace("\\","/").begins_with(OS.get_environment("IRON_TIDE_REPORT_DIR").replace("\\","/") + "/"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	stage = SubViewport.new()
	stage.size = Vector2i(1600,900)
	add_child(stage)
	setup_logistics_scene(MatchRules.RA2, "美国")
	var ids := []
	var origin := Vector2(2100,1800)
	var transport = battle.spawn_unit("SHAD","ally",origin)
	check(transport.flight.can_land(),"测试点可供 RA2 运输机降落")
	transport.logistics.tick(20.0)
	check(transport.logistics.air_lift == 0.0,"RA2 运输机仍自动落地")
	remove_actor(transport)
	for classic in ["ORCA","BEAG","ZEP","JUMPJET"]:
		var plane = battle.spawn_unit(classic,"ally",origin)
		plane.logistics.tick(20.0)
		check(plane.logistics.air_lift == 1.0,classic+" 不在空地着陆")
		remove_actor(plane)
	var twin = battle.spawn_unit("R3S_TWIN","ally",origin)
	var rider = battle.spawn_unit("E1","ally",origin+Vector2(8,0))
	check(rider.logistics.request_board(twin),"双刃接客")
	twin.logistics.tick(4.0)
	check(twin.logistics.air_lift == 0.0,"双刃接客允许下降")
	rider.logistics.tick(0.1)
	check(rider.embarked_in == twin,"双刃乘员登机")
	twin.logistics.tick(4.0)
	check(twin.logistics.air_lift == 1.0,"双刃登机后复飞")
	check(twin.logistics.request_unload(),"双刃卸载")
	twin.logistics.tick(4.0)
	check(twin.logistics.air_lift == 0.0 and rider.embarked_in == null,"双刃落地卸客")
	twin.logistics.tick(4.0)
	check(twin.logistics.air_lift == 1.0,"双刃卸载后复飞")
	remove_actor(rider)
	remove_actor(twin)
	const AirportDock = preload("res://scripts/buildings/airport_dock.gd")
	var building_site = battle._place_building("R3S_AIR","ally",Vector2(2600,1750),false,true,true)
	var mig = battle.spawn_unit("R3S_MIG","ally",origin)
	activate(mig)
	battle.select_unit(mig, false)
	await get_tree().physics_frame
	check(building_site.under_construction and building_site.is_building_unfinished() and not building_site.is_operational(),"施工中苏联机场未就绪")
	check(battle.aircraft_capacity("ally","R3S_MIG") == 0 and not building_site.can_queue("R3S_MIG") and AirportDock.free_slot(building_site) == -1,"施工中苏联机场不提供机位与生产")
	check(mig.logistics.return_slot(building_site) == -1 and not mig.logistics.choose_home(building_site) and not mig.logistics.request_return(building_site),"米格拒绝返回施工中机场")
	var site_order: Dictionary = battle.airfield_order_status(building_site)
	check(site_order.get("available", []).is_empty() and site_order.get("reason", "") == "机场尚未建成","施工中机场右键提示未建成")
	mig.logistics.home = building_site
	mig.logistics.dock_slot = 0
	mig.logistics.air_state = "returning"
	mig.position = building_site.position
	mig.logistics.tick(4.0)
	check(mig.logistics.air_state != "parked" and mig.logistics.air_lift == 1.0,"返航米格绝不降落在施工中机场")
	remove_actor(building_site)
	var airport = battle._place_building("R3S_AIR","ally",Vector2(2600,2100),true,true)
	check(not airport.under_construction and airport._cnc4_unpack_left > 0.0 and airport.is_building_unfinished() and not airport.is_operational(),"落地展开中的苏联机场未就绪")
	check(battle.aircraft_capacity("ally","R3S_MIG") == 0 and not airport.can_queue("R3S_MIG") and airport.queue_block_reason("R3S_MIG").contains("施工中") and AirportDock.free_slot(airport) == -1,"落地展开中苏联机场不提供机位与生产")
	check(mig.logistics.return_slot(airport) == -1 and not mig.logistics.choose_home() and not mig.logistics.request_return(airport),"米格拒绝返回展开中机场")
	var mig_q := UnitSkillLayout.index(mig, 0)
	check(mig_q >= 0 and not mig.use_ability(mig_q),"米格主动返航技能拒绝展开中机场")
	var unpack_order: Dictionary = battle.airfield_order_status(airport)
	check(unpack_order.get("available", []).is_empty() and unpack_order.get("reason", "") == "机场尚未建成","展开中机场右键提示未建成")
	mig.logistics.home = airport
	mig.logistics.dock_slot = 0
	mig.logistics.air_state = "returning"
	mig.position = airport.position
	mig.logistics.tick(4.0)
	check(mig.logistics.air_state != "parked" and mig.logistics.air_lift == 1.0,"返航米格绝不降落在展开中机场")
	airport._process(airport._cnc4_unpack_total * BattleClock.NORMAL_SCALE + 0.5)
	check(not airport.is_building_unfinished() and airport.is_operational() and battle.aircraft_capacity("ally","R3S_MIG") == 4 and AirportDock.free_slot(airport) == 0,"展开完成后苏联机场就绪并提供 4 机位")
	mig.position = origin
	mig.logistics.air_state = "flying"
	mig.logistics.air_lift = 1.0
	check(mig.logistics.request_return(airport),"米格主动返航")
	for i in 1200:
		mig.logistics.tick(1.0/30.0)
		if mig.logistics.air_state == "parked": break
	check(mig.logistics.air_state == "parked" and mig.logistics.air_lift == 0.0 and mig.position.distance_to(mig.logistics.dock_destination()) < 0.1,"米格仅在机位着陆",mig.logistics.air_state)
	mig.order_move(origin)
	mig.logistics.tick(4.0)
	check(mig.logistics.air_state == "flying" and mig.logistics.air_lift == 1.0,"米格离场起飞")
	var ra2_unpack = battle._place_building("GAAIRC","ally",Vector2(2200,2100),true)
	var orca = battle.spawn_unit("ORCA","ally",origin)
	activate(orca)
	check(ra2_unpack._buildup_play >= 0.0 and ra2_unpack.is_building_unfinished() and battle.aircraft_capacity("ally","ORCA") == 0 and orca.logistics.return_slot(ra2_unpack) == -1 and not orca.logistics.request_return(ra2_unpack),"RA2 空指部展开动画期间不接受停机")
	remove_actor(orca)
	remove_actor(ra2_unpack)
	battle.clear_selection()
	remove_actor(mig)
	for id in GameData.unit_index:
		if not (id.begins_with("C4") or id.begins_with("R3")) or not GameData.get_unit(id).get("tags",[]).has("air"): continue
		ids.append(id)
		var u = battle.spawn_unit(id,"ally",origin)
		activate(u)
		u.fire_stance = "none"
		u.logistics.tick(20.0)
		check(u.logistics.air_lift == 1.0,id+" 出生待命")
		await get_tree().physics_frame
		u.order_move(origin+Vector2(180,0))
		for i in 600:
			u._physics_process(1.0/30.0)
			if not u.has_move_order: break
		check(not u.has_move_order,id+" 完成移动",[u.position,u.velocity,u.flight.max_speed(),u.logistics.air_lift])
		u.logistics.tick(20.0)
		check(u.logistics.air_lift == 1.0 and u._visual_lift() > 0.0,id+" 到点待命保持高度")
		u.order_stop()
		u.logistics.tick(20.0)
		check(u.logistics.air_lift == 1.0,id+" 停止悬空")
		var enemy = battle.spawn_unit("MTNK","enemy",u.position+Vector2(100,0))
		u.attack_target = enemy
		u.attack_ordered = true
		enemy.hp = 0
		u.logistics.tick(20.0)
		check(u.logistics.air_lift == 1.0,id+" 目标死亡后保持飞行")
		u.order_stop()
		remove_actor(enemy)
		u.logistics.air_lift = 0.0
	check(ids.size() >= 14,"跨游戏空军名单",ids)
	var codec = preload("res://scripts/save/battle_snapshot.gd").new()
	var snapshot = bytes_to_var(var_to_bytes(codec.capture(battle)))
	preload("res://scripts/save/battle_snapshot.gd").new().restore(battle,snapshot)
	for id in ids:
		var found := false
		for u in battle.units:
			if u.unit_id != id: continue
			found = true
			u.logistics.tick(20.0)
			check(u.logistics.air_lift == 1.0,id+" 读档后从误落地恢复")
		check(found,id+" 快照恢复")
	print("CROSS AIR checks=",checks.size()," failed=",failed," ids=",ids)
	screen.free()
	get_tree().paused = false
	get_tree().quit(1 if failed else 0)
