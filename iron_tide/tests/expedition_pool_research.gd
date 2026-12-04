extends Node
const R=preload("res://scripts/expedition/research.gd")
var errors:=0
var checks:=0
func check(value:bool, label:String) -> void:
	checks+=1
	if not value:
		errors+=1
		push_error(label)
func _ready() -> void:
	if not OS.get_user_data_dir().contains("IronTidePoolResearchValidation"):
		get_tree().quit(2)
		return
	var ids:=MetaProgress.skill_draw_candidates().map(func(c):return c.id)
	for id in ["ap_carrier_reserve","ap_ivan_trigger","ap_chrono_return","ap_sonar_jam","ap_extra_volley","ps_swimming","ps_flank_cover","ps_rally_guard","ps_emergency_plate","ap_scout_flare"]:
		check(ids.has(id),"draw "+id)
		if GameData.get_skill(id).type=="active":check(preload("res://scripts/units/auto_w.gd").supported(id),"auto "+id)
	BattleRequest.rules_mode=MatchRules.EXTENDED
	BattleRequest.combat_context={"bonuses":MatchRules.neutral_bonuses(),"unit_talents":{"LCRF":{"fleet_cannon":3},"SAPC":{"fleet_rockets":3}},"card_ranks":{"ps_flank_cover":3}}
	var target:=Unit.new()
	var ally:=Unit.new()
	target.side="ally";ally.side="ally"
	add_child(target);add_child(ally)
	target.set_physics_process(false);ally.set_physics_process(false)
	ally.hp=100;ally.passive=GameData.get_skill("ps_flank_cover");ally._apply_passive()
	check(is_equal_approx(Unit.PoolCards.divert(target,100,null),90) and is_equal_approx(ally.hp,92),"cover 100 -> 90/8")
	target.special.sonar_reload_lock=2.5
	check(Unit.PoolCards.clock_rate(target,2)==0 and is_equal_approx(Unit.PoolCards.clock_rate(target,1),0.5),"reload freeze and partial tick")
	for id in ["SAPC","LCRF"]:
		target.unit_id=id;Unit.PoolCards.fleet_setup(target)
		check(target.weapon.has("damage") and target.attack_range>0 and target.special.fleet_ammo==5,"armed "+id)
	check(MetaProgress.talent_options("V3").size()==3,"V3 prior talents retained")
	check_research_dots()
	MetaProgress.academy.expedition_research={};MetaProgress.currency.cores=22300
	for branch in R.BRANCHES:
		check(not R.buy(branch,1),"skip blocked")
		for i in R.NODES[branch].size():check(R.buy(branch,i),"research "+branch+str(i))
		check(not R.buy(branch,R.NODES[branch].size()),"cap")
	check(MetaProgress.balance("cores")==0,"exact total price")
	check_logistics()
	const Income=preload("res://scripts/expedition/income.gd")
	MetaProgress.settled_matches={"expedition:old:1":{"credits":800,"cores":20},"expedition:old:2":{"credits":800,"cores":20,"strategy_points":1}}
	var run:={"id":"old","history":[{"stage":3,"income":{"credits":800,"cores":20}}]}
	var cores:=MetaProgress.balance("cores")
	check(Income.deliver(run,MetaProgress) and MetaProgress.balance("cores")==cores+20,"legacy and pending receipts")
	MetaProgress.load_save()
	check(Income.deliver(run,MetaProgress) and MetaProgress.balance("cores")==cores+20,"repeat settlement after reload")
	MetaProgress.currency.cores=3124
	MetaProgress.academy.expedition_research={}
	check(R.buy("army",0) and MetaProgress.balance("cores")==3024,"direct balance")
	MetaProgress.academy.strategy_points=77
	MetaProgress.save();MetaProgress.load_save();MetaProgress.load_save()
	check(MetaProgress.balance("cores")==3101 and not MetaProgress.academy.has("strategy_points"),"legacy balance folded once")
	const Icon=preload("res://scripts/ui/resource_cost_icon.gd")
	for resource in Icon.SHAPES:check(Icon.texture(resource)!=null,"cost icon "+resource)
	check(Icon.texture("tickets","diamonds").get_width()==48,"mixed cost")
	var rows:=[{"due":100.0},{"due":100.0},{"due":200.0},{"due":300.0},{"due":400.0},{"due":20.0,"hero":"TANY"}]
	var early_rows := rows.duplicate(true)
	R.accelerate(early_rows,{"research":{"army":5}})
	check(early_rows[0].due==90 and early_rows[1].due==90 and early_rows[2].due==180 and early_rows[3].due==270 and early_rows[4].due==400 and early_rows[5].due==20,"10 percent reduction applies to first three non-hero batches")
	R.accelerate(rows,{"research":{"army":10}})
	check(rows[0].due==88 and rows[1].due==88 and rows[2].due==176 and rows[3].due==264 and rows[4].due==400 and rows[5].due==20,"first three batches")
	check_intel_preview()
	print("POOL_RESEARCH checks=",checks," failures=",errors)
	get_tree().quit(int(errors>0))

func check_intel_preview() -> void:
	const Campaign=preload("res://scripts/expedition/campaign.gd")
	var pool := {}
	for cycle in range(1, 31):
		for stage in range(1, 31):
			for task in ["defend", "escort", "attack"]:
				for map_id in ["", Campaign.NAVAL[0]]:
					for tactic in ["", "rapid_raiders", "armor_column"]:
						var route := {"task":task, "map":map_id, "elite":tactic!="", "elite_tactic":tactic}
						for wave in 2:
							for uid in Campaign.preview_wave_units(stage, route, wave, cycle):
								pool[uid] = true
	for uid in ["C4GDI_TROOPER", "C4GDI_BULLDOG"]:
		check(pool.has(uid), "GDI preview reachable " + uid)
	var native_count := 0
	for uid: String in pool.keys() + ["R3APOC"]:
		var folder := R.GreenModel.model_folder(uid)
		if folder.is_empty():
			var sprite := R.GreenModel.preview_parts(uid)
			check(not sprite.is_empty() and sprite.vis.has_area(), "sprite preview " + uid)
			continue
		if pool.has(uid): native_count += 1
		var pack := preload("res://scripts/render/native_assets.gd").mesh_pack(folder)
		check(not pack.skin.get("meshes", []).is_empty(), "native preview mesh " + uid)
		if uid == "C4GDI_SPARTAN":
			# 原始动画表为空，展示控件直接旋转刚体。
			check(pack.skin.meshes.size() == 2 and AssetIO.has_json(folder + "animations.json"), "Spartan rigid model")
		else:
			check(not pack.clips.is_empty(), "native preview clips " + uid)
		var tile := R.GreenModel.new()
		tile.id = uid
		add_child(tile)
		check(tile._portrait != null or tile._live != null, "visible preview source " + uid)
		tile.free()
	print("INTEL_POOL units=",pool.size()," native=",native_count)
	for uid in ["HTNK","HTK","TTNK","APOC","YTNK","DISK"]:
		var parts:Dictionary=R.GreenModel.preview_parts(uid)
		var turned:Dictionary=R.GreenModel.preview_parts(uid, 0.6)
		var full_turn:Dictionary=R.GreenModel.preview_parts(uid, R.GreenModel.VXL_TURN_SEC)
		check(not parts.is_empty() and not parts.tur.is_empty() and parts.tur_src.has_area(),"turreted green model includes turret: "+uid)
		check(parts.frame==parts.tur_frame and parts.vis.has_area(),"turret facing aligns with hull: "+uid)
		check(turned.frame!=parts.frame and turned.frame==turned.tur_frame and turned.vis==parts.vis,"turreted green model rotates with synced turret and stable bounds: "+uid)
		check(full_turn.frame==parts.frame and full_turn.tur_frame==parts.tur_frame,"turreted green model completes full turntable loop: "+uid)
	for uid in ["V3","ZEP","E2","SHK","FLAKT","DESO","DRON","JUMPJET"]:
		var parts:Dictionary=R.GreenModel.preview_parts(uid)
		var later:Dictionary=R.GreenModel.preview_parts(uid, 0.25)
		check(not parts.is_empty() and parts.vis.has_area(),"green model renders visible bounds: "+uid)
		check(later.frame!=parts.frame and later.vis==parts.vis,"green model animates over time with stable bounds: "+uid)
		if str(parts.art.get("kind",""))=="shp":
			check(parts.vis.size.x<parts.src.size.x and parts.vis.size.y<parts.src.size.y,"shp preview crops transparent margin: "+uid)
			var seen:Dictionary={}
			for step in 8:
				seen[R.GreenModel.preview_parts(uid, float(step)/R.GreenModel.SHP_FPS).frame]=true
			check(seen.size()>=4,"shp green model cycles walk animation frames: "+uid)
	var rotor_t0:Dictionary=R.GreenModel.preview_parts("SCHP", 0.0)
	var rotor_t1:Dictionary=R.GreenModel.preview_parts("SCHP", 0.06)
	if not rotor_t0.is_empty():
		check(rotor_t0.frame!=rotor_t1.frame and rotor_t0.vis==rotor_t1.vis,"multi-pose vxl green model animates rotor pose")
	var screen = load("res://scenes/expedition.tscn").instantiate()
	add_child(screen)
	var holder := VBoxContainer.new()
	add_child(holder)
	# Standard elite stage 16 at intel rank 5: single-line unit labels and flow layout.
	var standard_route := {"task":"supply","elite":true,"elite_tactic":"armor_column"}
	R.intel_panel(screen, holder, {"stage":16,"research":{"intel":5}}, standard_route)
	var labels:Array = holder.find_children("*","Label",true,false)
	var unit_count_labels := labels.filter(func(l): return l.text.contains(" ×"))
	check(unit_count_labels.size()>=3 and unit_count_labels.all(func(l): return l.autowrap_mode==TextServer.AUTOWRAP_OFF),"unit name and count stay on a single line")
	check(labels.any(func(l): return l.text.begins_with("光棱坦克 ×")) and labels.any(func(l): return l.text.begins_with("天启坦克 ×")) and labels.any(func(l): return l.text.begins_with("磁电坦克 ×")),"stage 16 preview shows tri-faction mixed units")
	check(labels.any(func(l): return l.text=="首批敌援 · 约45秒") and labels.any(func(l): return l.text=="第二批敌援"),"rank 5 shows first wave time and second wave caption")
	check(holder.find_children("*","HFlowContainer",true,false).size()==2,"wave rows use HFlowContainer")
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	# Defend stage 19 elite at intel rank 10: matches defense_wave, side-by-side expansion, elite markings without black-box leak.
	var defend_route := {"task":"defend","elite":true,"elite_tactic":"armor_column"}
	check(Campaign.wave_intel(19, defend_route).contains("天启坦克") and Campaign.wave_intel(19, defend_route).contains("超时空军团兵") and Campaign.wave_intel(19, defend_route).contains("狂兽人"),"black-box wave intel matches tri-faction defend wave composition")
	R.intel_panel(screen, holder, {"stage":19,"research":{"intel":10}}, defend_route)
	var defend_labels:Array = holder.find_children("*","Label",true,false)
	check(defend_labels.any(func(l): return l.text.begins_with("天启坦克 ×")),"defend wave 1 previews APOC from defense_wave")
	check(defend_labels.any(func(l): return l.text.begins_with("镭射幽浮 ×")),"defend wave 2 previews DISK from defense_wave")
	check(not defend_labels.any(func(l): return l.text.contains("黑匣子情报")),"rank 9 elite summary does not leak black-box text")
	check(defend_labels.any(func(l): return l.text.begins_with("精英标记 · 装甲纵队")),"rank 9 shows elite tactic mark summary")
	var hboxes:Array = holder.find_children("*","HBoxContainer",true,false)
	check(hboxes.size()==1 and hboxes[0].get_child_count()==2 and (hboxes[0].get_child(0).size_flags_horizontal & Control.SIZE_EXPAND_FILL)==Control.SIZE_EXPAND_FILL and (hboxes[0].get_child(1).size_flags_horizontal & Control.SIZE_EXPAND_FILL)==Control.SIZE_EXPAND_FILL,"rank 10 side-by-side columns expand evenly")
	var models:Array = holder.find_children("*","Control",true,false).filter(func(n): return n is R.GreenModel)
	check(models.any(func(m): return m.id=="APOC" and m.elite_marked) and models.any(func(m): return m.id=="CLEG" and not m.elite_marked),"rank 9 marks elite-tactic vehicles without marking infantry")
	var apoc_model:Control = models.filter(func(m): return m.id=="APOC")[0]
	var inf_model:Control = models.filter(func(m): return m.id=="CLEG")[0]
	check(apoc_model.is_processing() and inf_model.is_processing(),"green models run animation process")
	var apoc_f0:int = R.GreenModel.preview_parts("APOC", apoc_model._elapsed).frame
	var inf_f0:int = R.GreenModel.preview_parts("CLEG", inf_model._elapsed).frame
	apoc_model._process(0.45)
	inf_model._process(0.25)
	check(R.GreenModel.preview_parts("APOC", apoc_model._elapsed).frame != apoc_f0 and R.GreenModel.preview_parts("CLEG", inf_model._elapsed).frame != inf_f0,"visible green models advance animation frames in _process")
	var hidden_elapsed:float = apoc_model._elapsed
	apoc_model.visible = false
	apoc_model._process(0.5)
	check(is_equal_approx(apoc_model._elapsed, hidden_elapsed),"hidden green model pauses animation progression")
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	# Escort stage 14 at intel rank 8: shows 70s raid and 95s base wave.
	R.intel_panel(screen, holder, {"stage":14,"research":{"intel":8}}, {"task":"escort","elite":false,"elite_tactic":""})
	var escort_labels:Array = holder.find_children("*","Label",true,false)
	check(escort_labels.any(func(l): return l.text=="首批敌援 · 约70秒") and escort_labels.any(func(l): return l.text=="第二批敌援 · 约95秒"),"escort preview keeps 70s and 95s timings")
	holder.free()
	screen.free()

func check_logistics() -> void:
	var opening := [0,50,50,50,100,100,100,100,130,130,130]
	var victory := [0,0,10,10,10,10,20,20,20,20,20]
	for level in range(11):
		var run := {"research":{"supply":level},"history":[]}
		check(R.opening_supplies(run)==opening[level],"opening supply rank %d"%level)
		check(R.supply_reward(run)==victory[level]+(300 if level>=7 else 0),"first victory supply rank %d"%level)
		run.history.append({"stage":1})
		check(R.supply_reward(run)==victory[level],"later victory supply rank %d"%level)
		check(R.first_camp_supplies(run)==(30 if level>=9 else 0),"first camp supply rank %d"%level)
	check(Expedition.start("美国","",715) and Expedition.state.supplies==290,"full research departure: 160 base + 130 research")
	if Expedition.state.is_empty():return
	var camp:Dictionary=Expedition.state.duplicate(true)
	Expedition.ready(camp)
	check(camp.supplies==320 and camp.free_refresh==2,"first camp pays 30 and still grants two refreshes")
	Expedition.ready(camp)
	check(camp.supplies==320 and camp.free_refresh==3,"later camp only grants the recurring refresh")

func marked(control: Control) -> bool:
	var dot := control.get_node_or_null("UpgradeDot") as Control
	return dot != null and dot.is_visible_in_tree() and dot.mouse_filter == Control.MOUSE_FILTER_IGNORE

func dot_count(tree: Node) -> int:
	return tree.find_children("*", "Button", true, false).filter(marked).size()

func check_research_dots() -> void:
	MetaProgress.academy.expedition_research = {}
	MetaProgress.currency.cores = 99
	var menu = load("res://scenes/main.tscn").instantiate()
	var camp = load("res://scenes/expedition.tscn").instantiate()
	var base = load("res://scenes/expedition_research.tscn").instantiate()
	for scene in [menu, camp, base]: add_child(scene)
	var shortcut: Button = menu.find_children("*","Button",true,false).filter(func(b):return b.text=="远征养成")[0]
	var entry: Button = camp.find_children("*","Button",true,false).filter(func(b):return b.text=="远征研究")[0]
	var entries := [shortcut,entry,base.expedition_tab]
	check(not entries.any(marked) and dot_count(base.expedition_tree)==0,"99 cores: no research reminders")
	entry.pressed.emit()
	var dialog: Node = camp.get_children().filter(func(c):return c is AcceptDialog or c.has_meta("expedition_research_modal"))[0]
	MetaProgress.currency.cores = 100
	Events.meta_changed.emit()
	check(entries.all(marked) and dot_count(base.expedition_tree)==5 and dot_count(dialog)==5,"100 cores: all three entries and each first node marked")
	var first: Button = dialog.find_children("*","Button",true,false).filter(func(b):return b.text.begins_with(R.NODES.army[0]))[0]
	first.pressed.emit()
	check(R.current_level("army")==1 and MetaProgress.balance("cores")==0 and not entries.any(marked) and dot_count(dialog)==0 and dot_count(base.expedition_tree)==0,"purchase refreshes both trees and all entries immediately")
	MetaProgress.currency.cores = 199
	Events.meta_changed.emit()
	check(dot_count(dialog)==4,"second army level needs 200 cores, later levels stay unmarked")
	MetaProgress.currency.cores = 200
	Events.meta_changed.emit()
	check(dot_count(dialog)==5 and dialog.find_children("*","Button",true,false).any(func(b):return b.text.begins_with(R.NODES.army[1]) and marked(b)),"exact cost marks the next army level")
	MetaProgress.academy.expedition_research = {"army":10,"supply":10,"intel":10,"factory":10,"bargain":2}
	MetaProgress.currency.cores = 10000
	Events.meta_changed.emit()
	check(not entries.any(marked) and dot_count(dialog)==0,"completed research stays unmarked")
	var descriptions := ["出征时额外获得50补给","每场胜利额外获得10补给","出征时再多获得50补给","每场胜利再多获得10补给","本轮首胜额外获得300补给","出征时再多获得30补给","进入本轮第一个营地时获得30补给","本轮第一个营地再多一次免费刷新"]
	for batch in ["第一批","第二批","第三批"]:
		descriptions.append(batch+"等待时间缩短10%")
		descriptions.append(batch+"等待缩短12%（原为10%）")
	for text in descriptions:
		for tree in [base.expedition_tree,dialog]:
			check(tree.find_children("*","Button",true,false).any(func(b):return b.text.begins_with(text+"\n")),"research screen shows "+text)
	for scene in [menu,camp,base]: scene.free()
	Events.meta_changed.emit()
