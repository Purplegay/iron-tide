extends Node
const Lines=preload("res://scripts/buildings/ra3_construction.gd")
var checks:=0
var failed:=0
var w
var hud
var origin:Vector2

func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",msg)

func place(id:String):
	hud.select_prod_tab(w.structure_category(id))
	hud._start_build(id)
	check(w.armed_build==id,"侧栏选址 "+id+" "+hud._catalog_block_reason(id))
	if w.armed_build!=id:return null
	for n in 750:
		var p:Vector2=w.snap_build_pos(origin+Vector2.RIGHT.rotated(n*2.4)*(115+n*0.85))
		if not w.build_spot_ok(p,GameData.get_building(id),false,"ally",null,false,null,false,0).ok:continue
		var size:int=w.buildings.size()
		w._try_place_building(p)
		if w.buildings.size()>size:return w.buildings.back()
	check(false,"落地 "+id)
	return null

func _ready()->void:
	BattleRequest.configure_skirmish("iron_tide",{"country":"苏联 (RA3)","enemy_country":"苏俄","map_layout":"coast","map_size":3200,"starting_funds":30000,"fog_of_war":false,"opening":"prebuilt"})
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	w=screen.battle
	hud=screen.hud
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	origin=w._buildings_for_side("ally")[0].global_position
	run()
	print("CRANE checks=",checks," failed=",failed)
	screen.free()
	get_tree().quit(1 if failed or checks<20 else 0)

func prepare_voice(event:String)->int:
	Ra2Sfx.stop_eva()
	Ra2Sfx._eva_last.erase(event.to_upper())
	return Ra2Sfx.a_eva_plays

func check_voice(event:String,previous:int)->void:
	var id:=GameData.ra2_eva_sound_id(event.to_upper(),"soviet")
	var file:=GameData.ra2_eva_file(id)
	check(Ra2Sfx.a_eva_plays==previous+1 and Ra2Sfx._eva_queue.is_empty() and not file.is_empty() and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva(file.file),event+" 播放一次且音频匹配")

func feedback_checks() -> void:
	var fx = preload("res://scripts/ui/ra3_build_feedback.gd")
	check(fx.pulse(0)==0.0 and fx.pulse(495)==1.0 and fx.pulse(990)==0.0 and fx.pulse(1518)==1.0,"原版 31 帧亮度循环")
	check(fx.ground(true,495)==Color.GREEN and fx.ground(false,495)==Color.RED and fx.ground(false,0).a<0.4,"地基合法与非法颜色、明暗")
	check(fx.FLASH.get_size()==Vector2(69,69) and fx.GRID.get_size()==Vector2(64,64) and fx.SELECTED.get_size()==Vector2(64,64),"原版三张贴图")
	hud.select_prod_tab("building")
	var count:=Ra2Sfx.a_plays
	var before:=prepare_voice("Seva_CantDeploHere")
	Ra2Sfx._eva_last.erase("Seva_CantDeploHere")
	hud._prod_buttons["R3S_POWER"].pressed.emit()
	check(Ra2Sfx.a_plays==count+1 and Ra2Sfx.a_eva_plays==before and Ra2Sfx._stream("UButto_sidebara")!=null,"点击一次侧栏音，不提前报开工")
	check(is_instance_valid(hud._build_feedback) and hud._build_feedback.get_parent()==hud._prod_buttons["R3S_POWER"] and hud._build_feedback.mouse_filter==Control.MOUSE_FILTER_IGNORE,"电厂选中框不拦截输入")
	w._try_place_building(origin)
	check(w.armed_build=="R3S_POWER" and Ra2Sfx.a_eva_plays==before+1 and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("build/Seva_CantDeploHere"),"实际拒绝才播失败并保留预览")
	w._try_place_building(origin)
	check(Ra2Sfx.a_eva_plays==before+1 and Ra2Sfx._eva_queue.is_empty(),"连续拒绝节流")
	hud._start_build("R3S_CRANE")
	check(is_instance_valid(hud._build_feedback) and hud._build_feedback.get_parent()==hud._prod_buttons["R3S_CRANE"],"切换建筑时移动提示")
	w._handle_right_click(InputEventMouseButton.new())
	hud._sync_build_feedback()
	check(w.armed_build.is_empty() and not is_instance_valid(hud._build_feedback),"右键取消清理")
	Ra2Sfx.stop_eva()

func run()->void:
	feedback_checks()
	var yard=Lines.builders(w)[0]
	var start_count:=Ra2Sfx.a_eva_plays
	var crane=place("R3S_CRANE")
	hud._sync_build_feedback()
	check(not is_instance_valid(hud._build_feedback) and Ra2Sfx.a_eva_plays==start_count+1 and Ra2Sfx._eva_queue.is_empty() and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("build/Seva_Building"),"真实开工语音且清理选址")
	Ra2Sfx.stop_eva()
	if crane==null:return
	check(Lines.available(w,"R3S_POWER")==null,"施工中的起重机不增加产能")
	crane._process(crane.build_total/crane.construction_work_rate()+0.1)
	check(not crane.under_construction and Lines.builders(w).size()==2,"起重机落成")
	check(Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("build/Seva_ConComplete"),"竣工使用起义原音")
	hud._auto_focus_building_tab(crane)
	check(Lines.preferred(w,"building")==crane and Lines.preferred(w,"defense")==crane,"点选起重机切入专属队列")
	for category in ["building","defense"]:Lines.choose(w,category,null)
	var a=place("R3S_POWER")
	var b=place("R3S_BARR")
	if a==null or b==null:return
	check(a.special.soviet_builder==yard and b.special.soviet_builder==crane,"自动分配")
	check(Lines.available(w,"R3S_REF")==null,"两线占满")
	var c=place("R3S_SENTRY")
	var d=place("R3S_AA")
	if c==null or d==null:return
	check(c.special.soviet_builder==yard and d.special.soviet_builder==crane,"防御独立")
	var before:float=w.funds_for("ally")
	var total:=0.0
	for site in [a,b,c,d]:
		site._process(0.25*site.build_total/site.construction_work_rate())
		check(is_equal_approx(site.build_elapsed/site.build_total,0.25),"并行进度 "+site.building_id)
		total+=site.build_cost*0.25
	check(absf(before-w.funds_for("ally")-total)<0.1,"四笔独立扣费")
	hud.select_prod_tab("building")
	hud._update_production_live()
	check(hud._lane_tabs != null and hud._lane_tabs.visible and hud._lane_tabs.get_parent() == hud.deck_tabs.get_parent() and hud._lane_tabs.get_index() == hud.deck_tabs.get_index() + 1 and not hud.prod_box.is_ancestor_of(hud._lane_tabs),"建造线页签位于分类页签下方")
	check(hud._lane_tab_buttons.size()==3 and hud._display_jobs().size()==2,"自动和两条线")
	check(hud._lane_tab_buttons[0].button_pressed and not hud._lane_tab_buttons[2].button_pressed,"默认高亮自动页签")
	hud._lane_tab_buttons[2].pressed.emit()
	check(hud._display_jobs().size()==1 and hud._display_jobs()[0].site==b and hud._lane_tab_buttons[2].button_pressed,"切换起重机页签")
	hud.select_prod_tab("infantry")
	check(not hud._lane_tabs.visible,"单位页隐藏建造线页签")
	hud.select_prod_tab("building")
	check(hud._lane_tabs.visible and hud._lane_tab_buttons[2].button_pressed,"切回建筑页恢复起重机页签")
	var voice_count:=prepare_voice("EVA_OnHold")
	hud._cancel_build("R3S_BARR")
	check_voice("EVA_OnHold",voice_count)
	var elapsed:float=b.build_elapsed
	b._process(0.2)
	a._process(0.2)
	check(b.build_elapsed==elapsed and a.build_elapsed>a.build_total*0.25,"单线暂停")
	voice_count=prepare_voice("EVA_Building")
	hud._start_build("R3S_BARR")
	check_voice("EVA_Building",voice_count)
	b._process(0.2)
	check(b.build_elapsed>elapsed,"单线继续")
	crane._prism_offline=3.0
	elapsed=b.build_elapsed
	b._process(0.2)
	check(b.build_elapsed==elapsed,"停机不扣费不推进")
	crane._prism_offline=0.0
	w.power_low=true
	b._process(0.2)
	check(b.build_elapsed==elapsed and not Lines.online(crane),"低电停机")
	w.power_low=false
	hud._cancel_build("R3S_BARR")
	var codec=preload("res://scripts/save/battle_snapshot.gd").new()
	var snapshot=bytes_to_var(var_to_bytes(codec.capture(w)))
	check(not snapshot.is_empty() and codec.error.is_empty(),"保存")
	preload("res://scripts/save/battle_snapshot.gd").new().restore(w,snapshot)
	var restored=Lines.find_site(w,"R3S_BARR")
	check(restored!=null and restored.special.get(Lines.PAUSE,false) and is_equal_approx(restored.build_elapsed,elapsed),"恢复暂停进度")
	if restored==null:return
	crane=restored.special[Lines.SOURCE]
	check(w.actor_alive(crane) and crane.building_id=="R3S_CRANE","恢复建造者引用")
	var cash:float=w.funds_for("ally")
	var paid:float=restored.special.soviet_paid
	var site_pos:Vector2=restored.global_position
	var plays:=Ra2Sfx.a_plays
	voice_count=prepare_voice("EVA_Canceled")
	hud._cancel_build("R3S_BARR")
	check_voice("EVA_Canceled",voice_count)
	var crumble:=Ra2Sfx._stream("gmondiea.wav")
	check(Ra2Sfx.a_plays==plays+1 and crumble!=null and Ra2Sfx._pool.any(func(p):return p.stream==crumble and p.global_position.is_equal_approx(site_pos)),"手动取消在工地播放一次坍塌声")
	check(absf(w.funds_for("ally")-cash-paid)<0.1,"取消退已付")
	check(Lines.available(w,"R3S_BARR")==crane and Lines.available(w,"R3S_CRANE")==null,"释放槽位且不能自造")
	d=Lines.find_site(w,"R3S_AA")
	cash=w.funds_for("ally")
	paid=d.special.soviet_paid
	prepare_voice("EVA_Canceled")
	crane.receive_hit(99999,"explosive")
	plays=Ra2Sfx.a_plays
	d._process(0.2)
	check(Ra2Sfx.a_plays==plays,"自动撤回不额外播放坍塌声")
	check(not Ra2Sfx._eva_last.has("EVA_CANCELED"),"自动撤回不播手动取消语音")
	check(not w.actor_alive(d) and absf(w.funds_for("ally")-cash-paid)<0.1,"起重机被毁退已付")
	check(Lines.sites(w,"building").size()==1 and Lines.sites(w,"defense").size()==1,"基地两线保留")
