extends RefCounted
const Income=preload("res://scripts/expedition/income.gd")

static func run(t) -> void:
	var total_credits:=0
	var total_cores:=0
	for stage in range(1,31):
		var reward:=Income.quote(stage)
		t.check(reward.credits==[800,1200,1600,2000,2400,2800][(stage-1)/5] and reward.cores==[20,30,40,50,60,70][(stage-1)/5],"income chapter boundary "+str(stage))
		total_credits+=reward.credits
		total_cores+=reward.cores
	t.check(total_credits==54000 and total_cores==1350,"full campaign income totals")
	t.new_ready("美国")
	t.check(Expedition.launch(0),"income test launch")
	if not t.instantiate_battle():await t.finish();return
	var field=t.screen.expedition_runtime.field_ops
	var relays:Array=field.data.objectives.filter(func(o):return o.kind=="gdi_relay")
	t.check(relays.size()==1,"独立 GDI 中继站生成")
	if relays.size()!=1:return
	var relay:Dictionary=relays.front()
	field.track(relay.id)
	t.check(field.markers().any(func(m):return m.key=="gdi_relay" and m.get("tracked",false)) and field.summary().contains("500"),"中继站可追踪并显示经验")
	t.check(not Income.stage_income(1,field.data).has("cnc4_xp"),"未完成不发经验")
	var crew=t.battle.spawn_unit("E1","ally",relay.position)
	var guard=t.battle.spawn_unit("E1","enemy",relay.position)
	field.tick(3.0)
	t.check(relay.progress==0.0,"争夺时暂停")
	guard.position=t.battle.enemy_base_center
	crew.position=relay.position
	field.tick(10.0)
	t.check(relay.progress==10.0,"地面部队累计控制")
	field.data=bytes_to_var(var_to_bytes(field.data))
	t.battle.allied_state.expedition_field_ops=field.data
	field.tick(10.0)
	t.check(Income.stage_income(1,field.data).get("cnc4_xp",0)==500,"进度序列化恢复后完成")
	var prior:Dictionary=MetaProgress.cnc4_commander.duplicate(true)
	var before:Dictionary=MetaProgress.currency.duplicate(true)
	var receipts:Dictionary=MetaProgress.settled_matches.duplicate(true)
	var before_stats:Dictionary=MetaProgress.stats.duplicate(true)
	var original:Dictionary=Expedition.state.duplicate(true)
	t.check(Expedition.settle(t.battle,false) and MetaProgress.cnc4_commander==prior and Expedition.state.history.is_empty(),"已占领但战败不发经验")
	t.check(Expedition.commit(original),"恢复关卡以测试胜利")
	var original_bytes:=var_to_bytes(Expedition.state)
	var exp_tmp:String=Expedition.FILE+".tmp"
	if FileAccess.file_exists(exp_tmp):DirAccess.remove_absolute(exp_tmp)
	t.check(DirAccess.make_dir_absolute(exp_tmp)==OK,"block expedition temporary file")
	var rejected:=not Expedition.settle(t.battle,true)
	var changed_keys:Array=[]
	for key:String in original:
		if original[key]!=Expedition.state.get(key):changed_keys.append(key)
	t.check(rejected and var_to_bytes(Expedition.state)==original_bytes and MetaProgress.currency==before,"failed run write cannot grant income or advance stage",{"rejected":rejected,"changed_keys":changed_keys,"wallet_before":before,"wallet_after":MetaProgress.currency.duplicate(true)})
	t.check(DirAccess.remove_absolute(exp_tmp)==OK,"restore expedition write path")
	var meta_tmp:String=MetaProgress.SAVE_PATH+".tmp"
	if FileAccess.file_exists(meta_tmp):DirAccess.remove_absolute(meta_tmp)
	t.check(DirAccess.make_dir_absolute(meta_tmp)==OK,"block permanent temporary file")
	t.check(Expedition.settle(t.battle,true),"victory remains durable when permanent save fails")
	t.check(Expedition.state.phase=="reward" and Income.has_pending(Expedition.state,MetaProgress),"durable victory retains pending grant")
	t.check(MetaProgress.currency==before and MetaProgress.settled_matches==receipts,"failed permanent write rolls back both wallet and receipt")
	t.check(MetaProgress.cnc4_commander==prior,"永久存档失败回滚经验")
	var pending:Dictionary=Expedition.state.duplicate(true)
	t.check(not Expedition.start("苏俄") and Expedition.state==pending,"cannot overwrite an undelivered reward with a new run")
	t.check(Expedition.load_run() and Income.has_pending(Expedition.state,MetaProgress),"pending reward survives disk reload")
	t.check(DirAccess.remove_absolute(meta_tmp)==OK,"restore permanent write path")
	t.check(Expedition.load_run() and not Income.has_pending(Expedition.state,MetaProgress),"reload automatically delivers saved pending reward")
	t.check(MetaProgress.balance("credits")==float(before.credits)+800 and MetaProgress.balance("cores")==float(before.cores)+20,"recovery pays exact frozen amount")
	var paid:Dictionary=MetaProgress.currency.duplicate(true)
	MetaProgress.load_save()
	t.check(MetaProgress.currency==paid and Expedition.load_run() and MetaProgress.currency==paid,"receipt and wallet survive disk reload without duplicate")
	t.check(Expedition.commit(original) and Expedition.settle(t.battle,true) and MetaProgress.currency==paid,"replaying earlier battle state cannot duplicate permanent grant")
	t.check(MetaProgress.cnc4_commander.get("GDI",{}).get("xp",0)==500,"补发、重读、重放后只到账一次")
	for key:String in ["battles","battles_won","appearance_wins"]:
		t.check(int(MetaProgress.stats.get(key,0))==int(before_stats.get(key,0)),"expedition income does not change ordinary match stat "+key)
	var ui=load("res://scenes/expedition.tscn").instantiate()
	t.add_child(ui)
	await t.get_tree().process_frame
	ui.change_tab(4)
	t.check(contains_text(ui,"远征额外已到账：军需券 800 · 战略核心 20"),"reward page displays actual paid totals")
	ui.tab=3;ui.build_history()
	t.check(contains_text(ui,"军需券 +800 · 战略核心 +20（已到账）"),"history displays persisted receipt")
	t.check(contains_text(ui,"GDI 指挥官经验 +500"),"历史页展示中继站奖励")
	ui.queue_free()
	await t.finish()
	t.new_ready("美国",6)
	ui=load("res://scenes/expedition.tscn").instantiate();t.add_child(ui)
	await t.get_tree().process_frame
	t.check(contains_text(ui,"额外胜利收益：军需券 +1200 · 战略核心 +30"),"route displays next chapter income")
	ui.queue_free()
	await t.get_tree().process_frame

static func contains_text(node:Node,text:String) -> bool:
	if node is Label and node.text.contains(text):return true
	for child:Node in node.get_children():
		if contains_text(child,text):return true
	return false
