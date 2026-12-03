extends Node

const Mining = preload("res://scripts/rules/cnc4_mining.gd")
var errors := 0

func check(ok: bool,label: String) -> void:
	print("MINE ",ok," ",label)
	if not ok: errors+=1

func _ready() -> void:
	await get_tree().process_frame
	BattleRequest.configure_skirmish("iron_tide",{"country":"GDI (C&C4)","enemy_country":"GDI (C&C4)","map_layout":"coast","map_size":3200,"starting_funds":25000,"opening":"prebuilt","fog_of_war":false,"cnc4_crawler_class":"offense"})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 3: await get_tree().process_frame
	var w = screen.battle
	var hud = screen.hud
	var id := Mining.STATION
	var data := GameData.get_building(id)
	hud.select_prod_tab("building")
	check(id in hud._building_catalog(),"station catalog")
	check(not preload("res://scripts/world/build_range_preview.gd").provides_range(data),"no remote base range")
	print("MINE map ",Mining.has_mines(w)," block ",w.structure_production_block_reason(id)," nodes ",get_tree().get_nodes_in_group("resource_nodes").size()," AI ",w.house_controllers.keys())
	var site := Mining.expansion_site({"battle":w,"house_id":"ally","base_center":w.player_start()})
	check(site.is_finite(),"usable field")
	if not site.is_finite():
		get_tree().quit(1)
		return
	var funds: float = w.funds_for("ally")
	w.request_structure(id,"ally")
	var jobs: Array = w.structure_jobs("building","ally")
	check(not jobs.is_empty() and jobs[0].time==10.0,"10s queue")
	var rate: float = w.structure_work_rate("ally",id)
	w._tick_structure_jobs(9.0/rate,w.struct_queue,w.struct_ready,"ally","building")
	check(not w.struct_ready.has(id) and is_equal_approx(funds-w.funds_for("ally"),900.0),"9 seconds paid 900")
	w._tick_structure_jobs(1.01/rate,w.struct_queue,w.struct_ready,"ally","building")
	w.armed_build=id
	w.preview_override=site
	w.build_range_preview.update(w)
	check(not w.build_range_preview.edges.is_empty() and w.build_range_preview.expansion_edges.is_empty(),"station build preview shows own range without expansion")
	w.preview_override=Vector2.INF
	w._try_place_building(site)
	var stations: Array = w._buildings_for_side("ally").filter(func(b): return b.building_id==id)
	check(stations.size()==1 and is_equal_approx(funds-w.funds_for("ally"),1000.0),"placed for 1000")
	if stations.is_empty():
		get_tree().quit(1)
		return
	var b = stations[0]
	print("MINE station ",b.under_construction," ",b.is_operational()," ",b.global_position)
	var node = Mining.target(w,b.global_position)
	w.select_building(b)
	check(w.command_cursor.resolve(node.global_position) == "harvest", "station hover harvest")
	w._issue_order(node.global_position)
	check(b.special.get("cnc4_mining", {}).get("priority") == node.global_position, "station priority assigned")
	for far in get_tree().get_nodes_in_group("resource_nodes"):
		if not Mining.usable(far) or far.global_position.distance_to(b.global_position) < 400: continue
		check(w.command_cursor.resolve(far.global_position) == "blocked", "station blocks distant ore")
		w._issue_order(far.global_position)
		check(b.special.cnc4_mining.priority == node.global_position, "invalid order keeps priority")
		break
	var preferred: Dictionary = b.special.cnc4_mining
	check(Mining.next_ore(w, b, preferred) == node, "station follows priority")
	var original_amount: float = node.amount
	node.amount = 0.0
	check(Mining.next_ore(w, b, preferred) == Mining.target(w, b.global_position) and not preferred.has("priority"), "depleted priority returns to auto")
	node.amount = original_amount
	w._issue_order(node.global_position)
	w.clear_selection()
	var stock: float = node.amount
	funds = w.funds_for("ally")
	Mining.tick_station(b,2.0)
	var st: Dictionary = b.special.get("cnc4_mining",{})
	print("MINE flight ",st," stock ",stock," -> ",node.amount)
	check(st.get("cargo",0)>0 and node.amount<stock and w.funds_for("ally")==funds,"stock taken before deposit")
	var saved := st.duplicate(true)
	b.special.cnc4_mining=saved
	Mining.tick_station(b,2.0)
	check(w.funds_for("ally")==funds+st.get("cargo",0) and saved.get("cargo",-1)==0,"restored cargo paid once")
	var min_before: float = 0
	for ore in w.ore_neighborhood.nearby(site,Mining.RANGE):
		if site.distance_squared_to(ore.global_position)<=Mining.RANGE*Mining.RANGE: min_before+=ore.amount
	Mining.tick_station(b,56.0)
	var min_after: float = 0
	for ore in w.ore_neighborhood.nearby(site,Mining.RANGE):
		if site.distance_squared_to(ore.global_position)<=Mining.RANGE*Mining.RANGE: min_after+=ore.amount
	print("MINE minute ",w.funds_for("ally")-funds," before ",min_before," after ",min_after)
	check(is_equal_approx(w.funds_for("ally")-funds,min_before-min_after+200.0),"finite vein conservation")
	for kind in ["ore","gems"]:
		node.resource_kind=kind
		node.amount=6000
		b.special.erase("cnc4_mining")
		funds=w.funds_for("ally")
		Mining.tick_station(b,60.0)
		check(is_equal_approx(w.funds_for("ally")-funds,Mining.TRIP_VALUE[kind]*15),"full minute "+kind)
	node.resource_kind="ore"
	b.special.erase("cnc4_mining")
	Mining.tick_station(b,2.0)
	funds=w.funds_for("ally")
	var snapshot := BattleSaves.save_slot(w,"slot10")
	print("MINE SAVE ",snapshot.get("ok")," ",snapshot.get("reason",""))
	check(snapshot.ok and BattleSaves.prepare_load("slot10").ok,"save during return")
	if snapshot.ok:
		BattleSaves.restore_pending(w)
		w.paused=false
		get_tree().paused=false
		b=w._buildings_for_side("ally").filter(func(x):return x.building_id==id)[0]
		check(b.special.get("cnc4_mining",{}).get("cargo",0)==200,"load cargo")
		Mining.tick_station(b,2.0)
		Mining.tick_station(b,0.2)
		check(is_equal_approx(w.funds_for("ally")-funds,200.0),"load and pay once")
	var hq = Cnc4Progression.find_crawler(w)
	for tier in [1,2,3]:
		Cnc4Progression.set_tech_tier(w,"ally",tier)
		funds=w.funds_for("ally")
		hq._process(4.0)
		check(w.funds_for("ally")-funds==[0,60,80,100][tier],"deployed tier %d"%tier)
	var mcv = w.spawn_unit("C4GDI_MCV","ally",site+Vector2(160,0))
	funds=w.funds_for("ally")
	Cnc4GdiAbilities.tick(mcv,2.0)
	check(w.funds_for("ally")-funds==30,"mobile income")
	var state: Dictionary = b.special.cnc4_mining
	var elapsed: float = state.elapsed
	w.paused=true
	b._process(8.0)
	check(state.elapsed==elapsed,"pause freezes drone")
	w.paused=false
	var contested = Mining.target(w,site)
	contested.extract(contested.amount)
	funds=w.funds_for("ally")
	Mining.tick_station(b,3.8)
	check(w.funds_for("ally")==funds,"no payout if another miner took the target")
	contested.amount=200
	Mining.tick_station(b,4.0)
	check(is_equal_approx(w.funds_for("ally")-funds,200.0),"resume after regrowth")
	var ai = w.house_controllers.get("enemy",w.skirmish_ai)
	print("MINE AI ",ai.enemy_base," ",w.structure_production_block_reason(id,"enemy"))
	for i in 2:
		if ai.has_method("_manage_base"):
			ai._manage_base(ai.ai_state,w._buildings_for_side("enemy"),[])
			ai.advance_construction(20.0/w.structure_work_rate("enemy",id))
			ai.place_ready_construction(w._buildings_for_side("enemy").duplicate())
		else:
			ai._try_build()
			w._tick_structure_jobs(20.0/w.structure_work_rate("enemy",id),w.enemy_struct_queue,w.enemy_struct_ready,"enemy","building")
			ai._try_build()
		var mines: Array = w._buildings_for_side("enemy").filter(func(x):return x.building_id==id)
		check(mines.size()==i+1,"AI station %d"%i)
		check(not Mining.plan(ai).is_finite(),"expansion cooldown %d"%i)
		Mining.ai_tick(ai,Mining.EXPANSION_DELAY*BattleClock.NORMAL_SCALE)
	var remote: Array=w._buildings_for_side("enemy").filter(func(x): return x.building_id==id and x.global_position.distance_to(ai.base_center)>Mining.RANGE)
	check(not remote.is_empty(),"remote field")
	check(not w.build_spot_ok(site,data,true,"enemy").ok,"enemy cannot drop station in ally base")
	if not remote.is_empty():
		var post: Vector2=remote.back().global_position
		var guard=w.spawn_unit("C4GDI_HUNTER","enemy",ai.base_center,null,false,false)
		w.spawn_unit("C4GDI_HUNTER","ally",post+Vector2(135,0))
		Mining.secure_resources(ai)
		check(guard.has_move_order and guard.attack_move and guard.move_target.distance_to(post)<120,"AI guards remote mine")
	# 自动采集站只能在己方建造范围内建造：超出己方建造范围（含敌方基地矿区与野外远矿）一律禁止；
	# 在己方建造范围内且非重叠、有视野、300 范围内有矿时，附近存在敌方部队/建筑仍允许手动部署
	var ally_home_site := Mining.expansion_site({"battle":w,"house_id":"ally","base_center":w.player_start()})
	if ally_home_site.is_finite():
		var nearby_foe = w.spawn_unit("C4GDI_HUNTER","enemy",ally_home_site+Vector2(140,0),null,false,false)
		var ally_near_foe: Dictionary = w.build_spot_ok(ally_home_site, data, true, "ally")
		check(ally_near_foe.ok, "nearby hostile unit inside own build range does not block mining station (%s)" % str(ally_near_foe.reason))
		var enemy_out_of_range: Dictionary = w.build_spot_ok(ally_home_site, data, true, "enemy")
		check((not enemy_out_of_range.ok) and str(enemy_out_of_range.reason) == "超出建造范围，请靠近己方建筑或盟友建造场",
			"enemy cannot build mining station outside own build range (%s)" % str(enemy_out_of_range.reason))
		if is_instance_valid(nearby_foe): nearby_foe.queue_free()
	var enemy_home_site := Mining.expansion_site(ai)
	if enemy_home_site.is_finite():
		var ally_out_of_range: Dictionary = w.build_spot_ok(enemy_home_site, data, true, "ally")
		check((not ally_out_of_range.ok) and str(ally_out_of_range.reason) == "超出建造范围，请靠近己方建筑或盟友建造场",
			"ally cannot build mining station outside own build range (%s)" % str(ally_out_of_range.reason))
	var ai_next_site := Mining.expansion_site(ai)
	check((not ai_next_site.is_finite()) or (ai_next_site.distance_to(w.player_start()) >= Mining.HOSTILE_HOME_CLEARANCE and not Mining._near_hostile_building(w, "enemy", ai_next_site)), "AI expansion_site still avoids hostile home and buildings")
	var ground_root := Cnc4Progression._root(w)
	var supplies = preload("res://scripts/rules/cnc4_supplies.gd")
	supplies.tick(w,ground_root,0.25)
	var ground: Dictionary=ground_root.supply_ground
	var home: Vector2=ground.homes.enemy
	var courier=w.spawn_unit("C4GDI_HUNTER","enemy",home+Vector2(-170,0),null,false,false)
	ground.drops=[{"kind":"green","pos":courier.global_position+Vector2(0,-75)}]
	Mining.secure_resources(ai)
	var assigned: Array=w.units.filter(func(u):return AlliedAbilities.alive(u) and u.side=="enemy" and u.special.has("mine_pickup"))
	print("MINE dispatch ",assigned.size()," ",courier.special.keys()," moving ",courier.has_move_order)
	if assigned.size()==1: courier=assigned[0]
	for frame in 3:
		if courier.has_move_order: break
		await get_tree().process_frame
		w.ai_dispatch.pump(w)
	check(assigned.size()==1 and courier.has_move_order and courier.move_target.distance_to(ground.drops[0].pos)<55,"AI dispatch for crystal")
	courier.global_position=ground.drops[0].pos
	supplies.tick(w,ground_root,0.25)
	Mining.secure_resources(ai)
	check(courier.special.has("cnc4_crystal") and courier.special.has("mine_return"),"AI returns with crystal")
	courier.global_position=home
	supplies.tick(w,ground_root,0.25)
	check(Cnc4Progression.Commander.side_state(w,"enemy").get("points",0)>0,"AI crystal yields research")
	for ore in get_tree().get_nodes_in_group("resource_nodes"):
		if w.is_ancestor_of(ore): ore.remove_from_group("resource_nodes")
	check(Mining.has_mines(w),"depletion does not unlock subsidy")
	b.special.cnc4_mining={"side":"ally","elapsed":3.9,"destination":site,"kind":"ore","cargo":200.0}
	b.hp=0.0
	funds=w.funds_for("ally")
	Mining.tick_station(b,0.2)
	check(w.funds_for("ally")==funds,"no payout after destruction")
	w.allied_state.erase("cnc4_mine_map")
	w.radar_ore_struct_revision+=1
	funds=w.funds_for("ally")
	hq._process(4.0)
	check(not Mining.has_mines(w) and w.funds_for("ally")-funds==195 and not w.structure_production_block_reason(id).is_empty(),"no ore T3 fallback")
	screen.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	for layout in ["yr_crctbrd","ra3_infinity_isle"]:
		var chosen := "support" if layout=="ra3_infinity_isle" else "defense"
		var rows := [{"country":"GDI (C&C4)","team":1},{"country":"GDI (C&C4)","team":2}]
		if layout=="yr_crctbrd": rows.append({"country":"美国","team":1})
		BattleRequest.configure_skirmish("iron_tide",{"houses":rows,"country":"GDI (C&C4)","enemy_country":"GDI (C&C4)","map_layout":layout,"starting_funds":25000,"opening":"prebuilt","fog_of_war":false,"cnc4_crawler_class":chosen})
		screen=load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		for frame in 3: await get_tree().process_frame
		w=screen.battle
		print("MINE layout ",w.map_layout()," AI ",w.house_controllers.keys()," nodes ",get_tree().get_nodes_in_group("resource_nodes").size())
		check(w.map_layout()==layout and Mining.has_mines(w),"map "+layout)
		if layout == "ra3_infinity_isle":
			var drills = w.get_node_or_null("NativeOreDrills")
			check(drills != null and drills.get_child_count() > 0, "RA3 drill fixture")
			if drills != null and drills.get_child_count() > 0:
				var rig = drills.get_child(0)
				var miner = w.spawn_unit("R3S_MINER", "ally", w.player_start())
				w.select_unit(miner, false)
				check(w.command_cursor.resolve(rig.global_position) == "harvest", "RA3 drill hover")
				w._issue_order(rig.global_position)
				check(miner.special.get("ore_docking", {}).get("index") == rig.get_index(), "RA3 drill assignment")
				w.clear_selection()
				miner.queue_free()
		check(w.structure_production_block_reason(id).is_empty(),chosen+" access "+layout)
		check(w.house_controllers.has("enemy") == (layout=="yr_crctbrd"),"controller "+layout)
		ai=w.house_controllers.get("enemy",w.skirmish_ai)
		if ai.has_method("_manage_base"):
			ai._manage_base(ai.ai_state,w._buildings_for_side("enemy").duplicate(),[])
			ai.advance_construction(20.0/w.structure_work_rate("enemy",id))
			ai.place_ready_construction(w._buildings_for_side("enemy").duplicate())
		else:
			ai._try_build()
			w._tick_structure_jobs(20.0/w.structure_work_rate("enemy",id),w.enemy_struct_queue,w.enemy_struct_ready,"enemy","building")
			ai._try_build()
		var ms: Array=w._buildings_for_side("enemy").filter(func(x): return x.building_id==id)
		check(ms.size()==1,"house AI "+layout)
		if not ms.is_empty():
			funds=w.funds_for("enemy")
			Mining.tick_station(ms[0],4.0)
			check(w.funds_for("enemy")>funds,"house delivery "+layout)
			if layout=="ra3_infinity_isle":
				for _extra in 6:
					Mining.ai_tick(ai,Mining.EXPANSION_DELAY*BattleClock.NORMAL_SCALE)
					ai._try_build()
					w._tick_structure_jobs(20.0/w.structure_work_rate("enemy",id),w.enemy_struct_queue,w.enemy_struct_ready,"enemy","building")
					ai._try_build()
				var all_ms: Array = w._buildings_for_side("enemy").filter(func(x): return x.building_id==id)
				var near_player: Array = all_ms.filter(func(x): return x.global_position.distance_to(w.player_start()) < Mining.HOSTILE_HOME_CLEARANCE)
				check(near_player.is_empty(), "ra3_infinity_isle AI never drops station in player home base (total=%d)" % all_ms.size())
			if layout=="yr_crctbrd":
				Mining.ai_tick(ai,Mining.EXPANSION_DELAY*BattleClock.NORMAL_SCALE)
				ai._manage_base(ai.ai_state,w._buildings_for_side("enemy").duplicate(),[])
				ai.advance_construction(20.0/w.structure_work_rate("enemy",id))
				ai.place_ready_construction(w._buildings_for_side("enemy").duplicate())
				check(w._buildings_for_side("enemy").filter(func(x):return x.building_id==id).size()==2,"multi house second mine")
				var cell = Mining.target(w,ms[0].global_position)
				cell.amount=2
				check(cell.native_variant>=0 and Mining.load_ore(cell)==GameData.resource_value(cell.resource_kind) and cell.amount==0,"last overlay not paid")
		screen.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	# Fog-of-war guard: cannot drop remote mining station into unseen fogged ore field
	BattleRequest.configure_skirmish("iron_tide",{"country":"GDI (C&C4)","enemy_country":"GDI (C&C4)","map_layout":"ra3_infinity_isle","starting_funds":25000,"opening":"prebuilt","fog_of_war":true,"cnc4_crawler_class":"offense"})
	screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 4: await get_tree().process_frame
	w=screen.battle
	var fog_blocked := false
	for ore in get_tree().get_nodes_in_group("resource_nodes"):
		if not w.is_ancestor_of(ore) or not Mining.usable(ore): continue
		var p_ore: Vector2 = ore.global_position
		if not w.position_visible_to("ally", p_ore):
			var chk_fog: Dictionary = w.build_spot_ok(p_ore + Vector2(120, 0), data, true, "ally")
			if not chk_fog.ok:
				fog_blocked = true
				break
	check(fog_blocked, "fog of war blocks blind remote mining station placement")
	screen.queue_free()
	await get_tree().process_frame
	print("MINE DONE errors=",errors)
	get_tree().quit(1 if errors else 0)
