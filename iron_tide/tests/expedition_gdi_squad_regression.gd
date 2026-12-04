extends "res://tests/expedition_gdi_patrol_regression.gd"
const Squad=preload("res://scripts/expedition/gdi_squad.gd")

func _ready() -> void:
	output_dir=OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	MetaProgress.reset_save()
	var pool:={}
	var parity:=true
	var preview_matches:=true
	var bounded:=true
	for cycle in [1,5,6,8,10,12,15]:
		pool[cycle]={}
		for stage in range(1,31):
			for wave in range(1,5):
				for task in ["defend","escort","assault"]:
					var naval:bool=stage%2==0
					var route:={"task":task,"map":"exp_plain" if naval else "land_only","elite":false}
					var ids:=Campaign.preview_wave_units(stage,route,wave-1,cycle)
					var base:=Campaign.preview_wave_units(stage,route,wave-1)
					var raid:bool=task=="escort" and wave==1
					var actual:=Campaign.defense_wave(stage,wave,false,"",naval,cycle) if task=="defend" else Campaign.wave_units(stage,false,"",raid,1 if task=="escort" else wave,naval and not raid,cycle)
					if ids!=actual:preview_matches=false
					if cycle<6 and ids!=base:parity=false
					var cost:=0
					var old:=0
					for id in ids:
						if id.begins_with("C4GDI_"):pool[cycle][id]=true
						cost+=int(GameData.get_unit(id).cost)
					for id in base:old+=int(GameData.get_unit(id).cost)
					if ids.size()!=base.size() or cost>old*1.15+0.01:bounded=false
		print("CYCLE ",cycle," ",pool[cycle].keys())
	check(preview_matches,"预览与出兵接口一致")
	check(parity and pool[5].is_empty(),"前五周目不变")
	check(bounded,"编队数量不变、造价浮动上限")
	check(pool[6].size()==2 and pool[8].has("C4GDI_TITAN") and pool[10].has("C4GDI_SPARTAN") and pool[12].has("C4GDI_MAMMOTH") and pool[15].has("C4GDI_KODIAK"),"分周目解锁")
	new_ready("美国",16)
	var next:Dictionary=Expedition.state.duplicate(true)
	next.cycle=15
	check(Expedition.commit(next) and Expedition.launch(0),"高周目出发")
	if not instantiate_battle():await finish();get_tree().quit(1);return
	var field=screen.expedition_runtime.field_ops
	check(battle.units.any(func(u):return u.side=="enemy" and u.unit_id.begins_with("C4GDI_")),"高周目初始守军")
	field.data.gdi_deployed=0
	Patrol.spawn_team(field,"C4GDI_HUNTER",2,false)
	var leader=crew()[0]
	var hostile=battle.spawn_unit("HTNK","enemy",leader.position+Vector2(110,0))
	var team:={"branch":"进攻","energy":100.0,"cds":{},"spent":0,"built":0}
	field.data.gdi_team=team
	Squad.advance(field,2.0)
	Squad.advance(field,2.0)
	check(team.get("strike",false) and team.cds.has("RapidFire") and leader.special.has("cnc4_rapid_left"),"进攻空袭和火力过载")
	var patient=battle.spawn_unit("E1","ally",leader.position+Vector2(60,0))
	patient.hp=patient.max_hp*0.2
	team.branch="支援"
	team.energy=100.0
	Squad.advance(field,2.0)
	check(patient.hp>patient.max_hp*0.5 and team.cds.has("Restoration"),"支援抢救重伤员")
	team.branch="防御"
	team.energy=100.0
	hostile.position=battle.player_start()+Vector2(100,0)
	var task:Dictionary=battle.allied_state.expedition_task
	if task.kind in ["capture","control","research"]:hostile.position=task.points[1 if task.kind=="capture" else 0]
	check(not Cnc4GdiAbilities.expedition_locked("allied_cnc4_thunder_mode") and not Cnc4GdiAbilities.expedition_locked("allied_cnc4_paladin_pd") and Cnc4GdiAbilities.expedition_locked("allied_cnc4_rhino_deploy") and not Cnc4GdiAbilities.expedition_locked("allied_cnc4_jump"),"空地与反导切换开放，犀牛部署仍锁定")
	var cash:float=battle.current_funds()
	for i in 7:
		Squad.advance(field,2.0)
		var towers:Array=battle.buildings.filter(func(b):return b.special.has("gdi_patrol"))
		check(towers.size()==i+1,"逐座施工 "+str(i))
		if towers.size()!=i+1:break
		var tower=towers.back()
		check(tower.under_construction and tower.build_cost==0 and tower.power==0 and not tower.powered,"免费独立供电")
		tower._process(200.0)
		check(not tower.under_construction and not battle.building_action_reason("sell",tower).is_empty(),"竣工不可出售")
	check(battle.current_funds()==cash and team.spent==320 and team.cds.has("EMPMineDrop"),"320 电量、无扣款、防守技能")
	check(Expedition.checkpoint(battle),"保存阵地",Expedition.error)
	await finish()
	check(Expedition.load_run() and Expedition.prepare_battle(),"读档阵地")
	if not instantiate_battle():await finish();get_tree().quit(1);return
	field=screen.expedition_runtime.field_ops
	team=field.data.gdi_team
	var saved:Array=battle.buildings.filter(func(b):return b.special.has("gdi_patrol"))
	check(team.spent==320 and saved.size()==7 and saved.all(func(b):return b.power==0 and b.build_cost==0),"恢复预算与独立电网")
	if not saved.is_empty():
		saved[0]._die()
		Squad.advance(field,10.0)
		check(battle.buildings.filter(func(b):return battle.actor_alive(b) and b.special.has("gdi_patrol")).size()==6 and team.spent==320,"防线损毁不重造")
	for u in crew():u._die()
	Squad.advance(field,5.0)
	var frozen:=team.duplicate(true)
	Squad.advance(field,90.0)
	check(team==frozen and team.get("finished",false) and crew().is_empty(),"全灭不补、不再施法")
	await finish()
	print("GDI_SQUAD checks=",checks.size()," failed=",failed)
	FileAccess.open(output_dir.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify(checks))
	get_tree().quit(0 if failed==0 else 1)
