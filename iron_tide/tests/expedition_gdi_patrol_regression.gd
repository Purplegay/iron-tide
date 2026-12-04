extends "res://tests/expedition_regression.gd"
const Patrol=preload("res://scripts/expedition/gdi_patrol.gd")
const Income=preload("res://scripts/expedition/income.gd")

func _ready() -> void:
	output_dir=OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	MetaProgress.reset_save()
	var samples:Dictionary={}
	var seen:Dictionary={}
	for cycle in range(1,17):
		for seed_value in range(1,33):
			var last:=0
			var count:=0
			for stage in range(1,31):
				var run:={"cycle":cycle,"seed":seed_value,"stage":stage}
				var offer:=Patrol.offer(run)
				if offer.is_empty():continue
				check(cycle>=Patrol.ROSTER[offer.index][2] and offer.due<=30 and offer.due-stage in [2,3,4] and (last==0 or stage-last>=4),"门槛、间隔、赴约关卡")
				for id in offer.warp.ids:seen[id]=true
				if not samples.has(offer.index):samples[offer.index]=run
				last=stage
				count+=1
			check(count==(0 if cycle<6 else 3 if cycle<8 else 4 if cycle<12 else 5),"周目投放次数")
	check(seen.size()==27,"新增 27 种均自然可抽到")
	check(samples.size()==8,"八名联络人均可出现")
	for i in samples:
		await exercise(samples[i],i,true)
	await exercise(samples[0],0,false)
	print("GDI_PATROL checks=",checks.size()," failed=",failed)
	FileAccess.open(output_dir.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify(checks))
	get_tree().quit(0 if failed==0 else 1)

func crew() -> Array:
	return battle.units.filter(func(u):return battle.actor_alive(u) and u.special.has("gdi_patrol"))

func exercise(sample:Dictionary,index:int,win:bool) -> void:
	var row:Array=Patrol.ROSTER[index]
	var id:String=Campaign.MAPS_3D[index%5] if index<5 else "exp_plain"
	print("PATROL ",index," ",id," ",sample)
	new_ready("美国",sample.stage,id)
	var next:Dictionary=Expedition.state.duplicate(true)
	next.cycle=sample.cycle
	next.seed=sample.seed
	var xp:=int(MetaProgress.cnc4_commander.get("GDI",{}).get("xp",0))
	check(Expedition.commit(next) and Expedition.launch(0),"出发")
	if not instantiate_battle():await finish();return
	var field=screen.expedition_runtime.field_ops
	var missions:Array=field.data.objectives.filter(func(o):return o.kind==Patrol.KIND)
	check(missions.size()==1,"独立 NPC "+str(index))
	if missions.is_empty():await finish();return
	var mission:Dictionary=missions[0]
	for other in field.data.objectives:
		if other.id!=mission.id:check(other.position.distance_to(mission.position)>=field.POINT_GAP,"分散布点")
	check(crew().is_empty() and field.summary().contains(row[0]),"接取时不发兵")
	var u=battle.spawn_unit("E1","ally",mission.position)
	u.position=mission.position
	u.special.gdi_test_crew=true
	check(mission.chapter==Patrol.Stories.count(index) and field.markers().any(func(m):return m.get("contact_id","")==Patrol.Stories.speaker(index)),"人物章节与头像")
	var minimap=screen.hud.minimap
	minimap.show_radio_contact(Patrol.Stories.speaker(index))
	check(minimap._radio_portrait.texture==Patrol.Stories.portrait(Patrol.Stories.speaker(index)),"通讯头像绑定 "+str(index))
	for second in 40:
		if mission.done:break
		if second==6 and win:
			var frozen:Dictionary=mission.duplicate(true)
			check(Expedition.checkpoint(battle),"支线中途保存",Expedition.error)
			await finish()
			check(Expedition.load_run() and Expedition.prepare_battle(),"支线中途恢复")
			if not instantiate_battle():await finish();return
			field=screen.expedition_runtime.field_ops
			mission=field.data.objectives.filter(func(o):return o.kind==Patrol.KIND)[0]
			check(mission.chapter==frozen.chapter and mission.progress==frozen.progress and mission.get("pause",0)==frozen.get("pause",0),"章节及中途进度恢复")
			u=battle.units.filter(func(a):return a.special.has("gdi_test_crew"))[0]
		if index in [0,1,2] and second==10:u.position=battle.player_start()
		if index in [0,1,2] and second==11:u.position=mission.position
		if index==5 and second==10:u.position=battle.player_start()
		field.tick(1.0)
	check(mission.done and field.data.contacts.is_empty(),"完成独立委托")
	var stacked:=Income.stage_income(1,{"objectives":[mission,mission,{"kind":"gdi_relay","done":true}]})
	check(stacked.get("cnc4_xp",0)==1000,"不同来源累加且去重")
	check(Expedition.settle(battle,win),"支线结算")
	await finish()
	check(Expedition.load_run(),"重读胜负")
	MetaProgress.load_save()
	check(Patrol.Stories.count(index)==mission.chapter+(1 if win else 0),"胜利收录一章，失败不推进")
	check(int(MetaProgress.cnc4_commander.get("GDI",{}).get("xp",0))==xp+(500 if win else 0),"永久经验")
	if not win:
		check(Expedition.state.history.is_empty(),"战败不预约")
		return
	var pledge:Dictionary=Expedition.state.history.back().get(Patrol.KIND,{})
	check(pledge==Patrol.offer(sample) and Patrol.due(Expedition.state).is_empty(),"胜利预约且不提前到场")
	if pledge.is_empty():return
	next=Expedition.state.duplicate(true)
	next.stage=pledge.due
	Expedition.ready(next)
	next.routes[0].map=id
	next.routes[0].title=Campaign.map_name(id)
	check(Expedition.commit(next) and Expedition.launch(0),"赴约出发",Expedition.error)
	if not instantiate_battle():await finish();return
	var team:=crew()
	check(team.size()==row[4],"开局人数",team.size())
	check(row[3] not in Expedition.state.licenses and row[3] not in Expedition.state.catalog and row[3] not in Expedition.state.active_roster,"没有许可和编制")
	check(BattleRequest.skirmish_config.get("houses",[]).size()<=2,"不占席位")
	for member in team:
		check(member.unit_id==row[3] and member._col.is_equal_approx(Color("#4ade80")) and ((member.attack_move and member.has_move_order) if pledge.warp.branch=="进攻" else not member.attack_move),"绿色小队按派系行动 "+str(index))
		battle.select_unit(member,false)
		check(member not in battle.selected_units and not Expedition.eligible_survivor(battle,member),"不可操控或继承")
	if not team.is_empty():
		var leader=team[0]
		var hostile=battle.spawn_unit("HTNK","enemy",leader.position+Vector2(90,0))
		hostile.position=leader.position+Vector2(90,0)
		battle.fog._reveal("ally",hostile.position,380,10)
		await get_tree().physics_frame
		leader._refresh_target()
		check(is_instance_valid(leader.attack_target) and not BattleRequest.friendly("ally",leader.attack_target.side),"自主锁定敌军 "+str(index))
		leader._die()
	field=screen.expedition_runtime.field_ops
	field.tick(4.0)
	check(crew().size()==row[4]-1 and battle.allied_state.get("expedition_losses",0)==0,"阵亡不补兵、不扣玩家损失")
	check(Expedition.checkpoint(battle),"部队检查点",Expedition.error)
	await finish()
	check(Expedition.load_run() and Expedition.prepare_battle(),"恢复赴约关卡")
	if not instantiate_battle():await finish();return
	check(crew().size()==row[4]-1 and crew().all(func(a):return a._col.is_equal_approx(Color("#4ade80"))),"读档保留绿色且不重发")
	field=screen.expedition_runtime.field_ops
	check(field.data.has("gdi_warp") and field.data.gdi_warp_left<=8.01,"读档保留倒计时")
	Patrol.advance(field,8.1)
	var expected:int=row[4]-1+pledge.warp.ids.size()
	check(crew().size()==expected and not field.data.has("gdi_warp"),"到点传送一次")
	check(Expedition.checkpoint(battle),"传送后保存")
	await finish()
	check(Expedition.load_run() and Expedition.prepare_battle(),"传送后恢复")
	if not instantiate_battle():await finish();return
	field=screen.expedition_runtime.field_ops
	Patrol.advance(field,13.0)
	check(crew().size()==expected,"二次读档不重复传送")
	if index==0:verify_waves(field)
	check(Expedition.settle(battle,true) and Patrol.due(Expedition.state).is_empty() and not Expedition.state.survivors.any(func(s):return s.id==row[3]),"只支援一关")
	await finish()

func verify_waves(field) -> void:
	var buildings:int=battle.buildings.size()
	for i in Patrol.WAVES.size():
		var team:=Patrol.warp_team(15,i,0)
		field.data.gdi_warp=team
		field.data.gdi_warp_left=1.0
		Patrol.advance(field,1.0)
		for id in team.ids:
			var members:=crew().filter(func(u):return u.unit_id==id)
			check(not members.is_empty(),"超时空到场 "+id)
			if members.is_empty():continue
			var u=members.back()
			battle.select_unit(u,false)
			check(u not in battle.selected_units and not Expedition.eligible_survivor(battle,u) and id not in Expedition.state.licenses and id not in Expedition.state.catalog and id not in Expedition.state.active_roster,"不授予控制和生产 "+id)
			if id=="C4GDI_DOZER":
				check(not preload("res://scripts/units/cnc4_gdi_abilities.gd").use(u,"allied_cnc4_dozer_build"),"援军禁止筑堡")
	for b in battle.buildings.slice(buildings):
		check(b.special.has("gdi_patrol") and not b.building_id.begins_with("C4GDI_CRAWLER") and b.power==0 and field.data.gdi_team.branch=="防御","仅防御系独立供电且无基地")
