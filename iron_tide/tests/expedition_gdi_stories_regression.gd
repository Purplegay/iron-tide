extends "res://tests/base_recovery_regression.gd"
const Stories=preload("res://scripts/expedition/gdi_stories.gd")
const Patrol=preload("res://scripts/expedition/gdi_patrol.gd")
const Contacts=preload("res://scripts/expedition/contact_catalog.gd")
const Income=preload("res://scripts/expedition/income.gd")

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	MetaProgress.reset_save()
	var used:Dictionary={}
	var regions:Array=[]
	var guide=load("res://scenes/field_guide.tscn").instantiate()
	add_child(guide)
	var tab=guide.find_child("GDI 援军",true,false)
	check(tab!=null,"百科有 GDI 入口")
	if not tab:get_tree().quit(1);return
	var list:ItemList=tab.find_children("*","ItemList",true,false)[0]
	check(list.item_count==8,"八个档案入口")
	for i in 8:
		var entry:Dictionary=Stories.BOOK[i]
		var pic:=Contacts.portrait(Stories.speaker(i)) as AtlasTexture
		check(entry.name==Patrol.ROSTER[i][0] and list.get_item_icon(i)==pic,"头像与人物一致")
		check(pic.region.size.x>300 and Rect2(Vector2.ZERO,pic.atlas.get_size()).encloses(pic.region),"裁切有效")
		for other in regions:check(not pic.region.intersects(other),"头像不串格")
		regions.append(pic.region)
		list.item_selected.emit(i)
		check(not contains(tab,entry.chapters[0][1]),"未收录不剧透")
		for j in 8:
			var chapter:Array=entry.chapters[j]
			for line in chapter:
				check(not used.has(line) and not line.is_empty(),"独立标题及对话")
				used[line]=true
			var row:={"stage":j+1,"income":{"credits":0,"cores":0,"cnc4_xp":500},"gdi_patrol":{"index":i,"due":j+3},"gdi_chapter":j}
			var run:={"id":"stories%d"%i,"history":[row]}
			check(Income.deliver(run,MetaProgress) and Income.deliver(run,MetaProgress) and Stories.count(i)==j+1,"按章领取且不重复")
			list.item_selected.emit(i)
			check(contains(tab,chapter[0]) and contains(tab,chapter[1]) and contains(tab,chapter[2]),"双向通讯可回读")
			if j<7:check(not contains(tab,entry.chapters[j+1][1]),"后续章节隐藏")
		await get_tree().process_frame
	MetaProgress.cnc4_commander.clear()
	MetaProgress.load_save()
	check(MetaProgress.cnc4_commander.GDI.xp==32000,"64 次发奖准确")
	for i in 8:check(Stories.count(i)==8,"八章落盘")
	guide.free()
	guide=load("res://scenes/field_guide.tscn").instantiate()
	add_child(guide)
	check(contains(guide,"64/64"),"完整档案总进度")
	var o:={"pledge":{"index":3},"progress":9.0}
	Stories.progress(o,2,false,1.0,0)
	check(o.progress==0.0,"白芷多人中断")
	o.pledge.index=7
	o.progress=17.0
	Stories.progress(o,0,true,1.0,0)
	check(o.progress==10.0,"唐栖保留第一轮")
	o.pledge.index=5
	Stories.progress(o,1,false,10.0,0)
	check(o.progress==10.0,"纪遥需退圈")
	print("GDI_STORIES checks=",checks.size()," failed=",failed)
	get_tree().quit(0 if failed==0 else 1)

func contains(host:Node,text:String) -> bool:
	return host.find_children("*","Label",true,false).any(func(l):return l.text.contains(text))
