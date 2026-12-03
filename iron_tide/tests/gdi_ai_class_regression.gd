extends Node
const P = preload("res://scripts/rules/cnc4_progression.gd")
const Strategy = preload("res://scripts/world/gdi_ai_class.gd")
var errors := 0

func check(ok: bool, label: String) -> void:
	print("GDI_AI ",ok," ",label)
	if not ok: errors += 1

func _ready() -> void:
	await get_tree().process_frame
	for multi in [false,true]:
		var rows := [{"country":"GDI (C&C4)","team":1},{"country":"GDI (C&C4)","team":2}]
		if multi: rows.append({"country":"美国","team":1})
		BattleRequest.configure_skirmish("iron_tide",{"houses":rows,"country":"GDI (C&C4)","enemy_country":"GDI (C&C4)","map_layout":"yr_crctbrd" if multi else "coast","starting_funds":25000,"opening":"prebuilt","fog_of_war":false,"cnc4_crawler_class":"offense"})
		var screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		for frame in 3: await get_tree().process_frame
		var w = screen.battle
		var ai = w.house_controllers.get("enemy",w.skirmish_ai)
		check(w.house_controllers.has("enemy")==multi,"controller")
		ai.difficulty = 6
		ai.Brutal.opening(ai)
		if multi: ai._manage_base(ai.ai_state,w._buildings_for_side("enemy"),[])
		check(not w.buildings.any(func(b):return b.side=="enemy" and b.building_id=="GAWALL"),"no perimeter")
		var b = P.find_crawler(w,"enemy")
		P.set_tech_tier(w,"enemy",2)
		b.hp = b.max_hp * 0.6
		var near = w.spawn_unit("C4GDI_HUNTER","ally",b.position.move_toward(w.player_start(),260))
		var far = w.spawn_unit("C4GDI_ORCA","ally",b.position.move_toward(w.player_start(),850))
		if b.production.is_empty(): check(b.enqueue("C4GDI_HUNTER"),"queue")
		Strategy.tick(ai,21)
		check(ai.ai_state.get("gdi_wait_queue",false) and not b.production.is_empty(),"wait paid queue")
		var count: int = w._units_for_side("enemy").size()
		for i in 20:
			if b.production.is_empty(): break
			b._tick_unit_queues(10.0)
		check(w._units_for_side("enemy").size()>count,"produced")
		Strategy.tick(ai,2)
		b = P.find_crawler(w,"enemy")
		check(P.crawler_class_of(b)=="defense","defense priority")
		check(is_equal_approx(b.hp/b.max_hp,0.6) and P.tech_tier(w,"enemy")==2,"hp and tech")
		near.hp = 0
		Strategy.tick(ai,10)
		check(P.find_crawler(w,"enemy")==b,"cooldown")
		Strategy.tick(ai,10)
		b = P.find_crawler(w,"enemy")
		check(P.crawler_class_of(b)=="support","support")
		far.hp = 0
		Strategy.tick(ai,20)
		b = P.find_crawler(w,"enemy")
		check(P.crawler_class_of(b)=="offense","return")
		check(w._units_for_side("enemy").size()>count,"retained army")
		if multi: ai.train_army([b],w._units_for_side("enemy"),{})
		else: ai._try_train()
		check(not b.production.is_empty(),"AI resumed production")
		check(w._buildings_for_side("enemy").filter(func(x):return x.building_id in Battle.GDI_CRAWLER_BUILDINGS).size()==1,"single crawler")
		screen.queue_free()
		await get_tree().process_frame
	print("GDI_AI_DONE ",errors)
	get_tree().quit(int(errors>0))
