extends Node
const Commander=preload("res://scripts/rules/cnc4_commander.gd")
var failed:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	MetaProgress.reset_save()
	BattleRequest.configure_skirmish("iron_tide",{"country":"GDI (C&C4)","enemy_country":"苏俄","map_layout":"coast","map_size":3200,"opening":"prebuilt","starting_funds":25000,"cnc4_crawler_class":"offense"})
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	var world=screen.battle
	var trial:=Commander.trial(world)
	check(not trial.is_empty(),"新手可试用")
	if not trial.is_empty():
		world.cnc4_crawler_class={"HEAVY":"offense","DEFENSE":"defense","SUPPORT":"support"}[trial["class"]]
		# 抽到其他职业时，职业字段和场上的生产建筑必须一致。
		var required := str(GameData.get_unit(trial.unit).built_at)
		if required != "C4GDI_CRAWLER":
			world._place_building(required,"ally",Vector2(1200,1200),true)
		check(Commander.production_reason(world,trial.unit,"ally")=="" and world.production_prereqs_ok(trial.unit,"ally"),"试用单位通过职业和科技检查")
		check(not Commander.owned(Commander.side_state(world,"ally").trial_id),"未永久授权")
		world.allied_state=bytes_to_var(var_to_bytes(world.allied_state))
		check(Commander.trial(world)==trial,"恢复后试用不变")
	var state:=Commander.side_state(world,"ally")
	# 补给箱拾取与 C&C4 3 级老兵晋升回归
	var Supplies:=preload("res://scripts/rules/cnc4_supplies.gd")
	var DisplayScript:=preload("res://scripts/world/cnc4_supply_display.gd")
	var root:=Cnc4Progression._root(world)
	Supplies.initialize(world,root)
	var ground:Dictionary=root[Supplies.KEY]
	var spot:=Vector2(1500,1500)
	var hunter=world.spawn_unit("C4GDI_HUNTER","ally",spot)
	check(hunter.can_gain_veterancy() and HpBar.uses_ra3_ranks(hunter.data),"C&C4 单位支持 3 级老兵体系")
	var mcv=world.spawn_unit("C4GDI_MCV","ally",spot+Vector2(180,0))
	check(not mcv.can_gain_veterancy(),"爬行者 MCV 不可晋升")
	ground.drops.append({"kind":"veterancy","pos":mcv.global_position})
	ground.clock=0.0
	Supplies.tick(world,root,0.25)
	check(ground.drops.size()==1,"爬行者 MCV 不拾取绿色经验箱")
	ground.drops.clear()
	# 连续拾取 4 个绿色经验箱：0->1->2->3 级并验证每级 EA 属性倍率与满级回血 20%
	var expected_def:=[1.0/0.9, 1.0/0.8, 1.0/0.7, 1.0/0.7]
	for step in 4:
		hunter.hp=hunter.max_hp*0.5
		ground.drops.append({"kind":"veterancy","pos":hunter.global_position+Vector2(20,0)})
		ground.clock=0.0
		Supplies.tick(world,root,0.25)
		var expected_rank:=mini(3,step+1)
		var expected_heal:=0.20 if step==3 else 0.10
		check(ground.drops.is_empty(),"绿色经验箱第 %d 次被正常吃掉"%(step+1))
		check(hunter.veteran_level==expected_rank,"绿色经验箱晋升到 %d 级"%expected_rank)
		check(is_equal_approx(float(hunter.bonuses.get("veteran_defense",1.0)),expected_def[step]),"C&C4 %d 级减伤倍率匹配 EA AttributeModifier"%expected_rank)
		check(is_equal_approx(hunter.hp,hunter.max_hp*(0.5+expected_heal)),"绿色经验箱第 %d 次回血正确"%(step+1))
	check(is_equal_approx(float(hunter.bonuses.get("veteran_attack",1.0)),1.1),"3 级英雄获得 +10% 伤害")
	check(hunter.veterancy_status().name=="英雄" and hunter.veterancy_status().maxed,"3 级状态显示为满级英雄")
	# 蓝色装备箱：进攻职业可见可吃，防御职业不可吃且隐藏显示
	world.cnc4_crawler_class="defense"
	var disp=DisplayScript.new()
	world.add_child(disp)
	ground.drops.append({"kind":"equipment","pos":hunter.global_position})
	disp.sync(ground,world)
	check(disp.items.is_empty(),"非进攻职业隐藏蓝色装备箱")
	ground.clock=0.0
	Supplies.tick(world,root,0.25)
	check(ground.drops.size()==1 and not bool(hunter.special.get("cnc4_crate_upgrade",false)),"非进攻职业不拾取蓝色装备箱")
	world.cnc4_crawler_class="offense"
	disp.sync(ground,world)
	check(disp.items.size()==1,"进攻职业可见蓝色装备箱")
	hunter.hp=hunter.max_hp*0.6
	ground.clock=0.0
	Supplies.tick(world,root,0.25)
	check(ground.drops.is_empty() and bool(hunter.special.get("cnc4_crate_upgrade",false)),"进攻职业单位吃蓝箱触发装备升级")
	check(is_equal_approx(hunter.hp,hunter.max_hp*0.7),"蓝箱装备升级回血 10%")
	disp.queue_free()
	# 非 GDI 敌方单位（苏俄犀牛坦克）在混战中也可拾取绿色经验箱，但不可拾取水晶
	var rhino=world.spawn_unit("HTK","enemy",spot+Vector2(360,0))
	ground.drops.append({"kind":"green","pos":rhino.global_position})
	ground.drops.append({"kind":"veterancy","pos":rhino.global_position})
	rhino.hp=rhino.max_hp*0.5
	ground.clock=0.0
	Supplies.tick(world,root,0.25)
	check(ground.drops.size()==1 and ground.drops[0].kind=="green","非 GDI 单位可吃绿经验箱但不拾取 GDI 水晶")
	check(rhino.veteran_level==1 and is_equal_approx(rhino.hp,rhino.max_hp*0.6),"非 GDI 单位吃绿经验箱正常晋升并回血 10%")
	ground.drops.clear()
	hunter.queue_free(); mcv.queue_free(); rhino.queue_free()
	var result:={"match_id":"test","win":true,"gm_forced":false}
	Commander.settle(world,result)
	check(not result.has("cnc4_xp"),"无操作不发奖")
	world._add_order_mark(Vector2.ZERO,"move")
	state.quit=true
	Commander.settle(world,result)
	check(not result.has("cnc4_xp"),"主动退出不发奖")
	state.quit=false
	result.gm_forced=true
	Commander.settle(world,result)
	check(not result.has("cnc4_xp"),"GM 不发奖")
	result.gm_forced=false
	BattleRequest.skirmish_config={"difficulty":1}
	for i in 22:
		result.match_id="growth%d"%i
		Commander.settle(world,result)
		check(result.get("cnc4_xp",0)==(2500 if i<3 else 2000),"新手奖励与完赛 %d"%i)
		MetaProgress.settled_matches[result.match_id]=true
		var xp:int=MetaProgress.cnc4_commander.GDI.xp
		Commander.settle(world,result)
		check(MetaProgress.cnc4_commander.GDI.xp==xp,"同局防重")
		if i==8:check(Commander.level()==12,"第九局达到猛犸等级")
	check(Commander.level()==20,"22 局满级")
	state.erase("trial_id")
	check(Commander.trial(world).is_empty(),"全解锁无试用")
	state.earned_xp=1000
	BattleRequest.skirmish_config={"houses":[{"team":1},{"team":2,"difficulty":2},{"team":2,"difficulty":3}]}
	result.match_id="loss"
	result.win=false
	Commander.settle(world,result)
	check(result.cnc4_xp==2400,"战败、最高难度仅一次、表现封顶")
	MetaProgress.save()
	MetaProgress.cnc4_commander.clear()
	MetaProgress.load_save()
	check(MetaProgress.cnc4_commander.GDI.completed==23 and Commander.level()==20,"局数和等级读档")
	print("CNC4_GROWTH checks=",checks," failed=",failed)
	get_tree().quit(0 if failed==0 else 1)
