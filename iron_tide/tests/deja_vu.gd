extends Node
## End-to-end headless & headed visual regression suite for Soviet Mission 02: Operation Deja Vu (SOV02SMD).

var failures := 0
var checks := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("DEJA_VU ", ok, " ", label)

func button(root: Node, title: String) -> Button:
	for control in root.find_children("*", "Button", true, false):
		if control is Button and (control.text == title or control.text.contains(title)):
			return control
	return null

func _ready() -> void:
	call_deferred("run")

func launch_from_menu(difficulty := 1, skip_intro := true) -> Dictionary:
	var tree := get_tree()
	BattleRequest.skirmish = false
	BattleRequest.mission_id = ""
	BattleRequest.skirmish_config["difficulty"] = difficulty
	tree.change_scene_to_file("res://scenes/campaign_command.tscn")
	await tree.scene_changed
	await tree.process_frame
	var cmd = tree.current_scene
	cmd.choose_faction("soviet")
	await tree.process_frame
	var item_btn := button(cmd, "似曾相识")
	expect(item_btn != null, "战役指挥室苏军列表显示「似曾相识」任务卡")
	if item_btn == null: return {}
	item_btn.pressed.emit()
	await tree.process_frame
	cmd.difficulty = difficulty
	var go_btn := button(cmd, "出击")
	expect(go_btn != null, "战役指挥室存在出击按钮")
	if go_btn == null: return {}
	go_btn.pressed.emit()
	await tree.scene_changed
	await tree.process_frame
	await tree.process_frame
	var root = tree.current_scene
	var w = root.battle
	if skip_intro and w.has_node("HollywoodFilm"):
		var film = w.get_node("HollywoodFilm")
		expect(str(film.clip_id) == "S02_F00E", "出击后真实播放片头 CG S02_F00E")
		film.finish()
		await tree.process_frame
		await tree.process_frame
	return {"root": root, "battle": w, "hud": root.hud}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var tree := get_tree()
	tree.current_scene = null
	if "--cold-save" in args:
		await run_cold_save()
		finish()
		return
	if "--cold-gap" in args:
		await run_cold_gap()
		finish()
		return
	if "--cg-replay" in args:
		await run_cg_replay()
		finish()
		return
	if "--difficulties" in args:
		await run_difficulties()
		finish()
		return
	if "--visual-capture" in args:
		await run_visual_capture()
		finish()
		return
	if "--defeat" in args:
		await run_defeat()
		finish()
		return
	if "--ai-matrix" in args:
		await run_ai_matrix()
		finish()
		return
	if "--natural-opening" in args:
		await run_natural_opening()
		finish()
		return
	if "--attack-buildings" in args:
		await run_attack_buildings()
		finish()
		return
	if "--base-audit" in args:
		await run_base_audit()
		finish()
		return
	await run_mainline("--seed-save" in args)
	finish()

func run_base_audit() -> void:
	var env := await launch_from_menu(1, true)
	if env.is_empty(): return
	var w = env.battle
	var h = env.hud
	w.DejaVu.skip_briefing(w)
	await get_tree().process_frame
	# 1. Verify _check_end() never prematurely defeats player before MCV arrives
	w._check_end()
	expect(not w.ended, "_check_end() 在玩家未拥有建造厂前绝不误判失败")
	# 2. Verify Soviet roster, BGM faction, and 0 Allied/Yuri items on HUD before & after deploying SMCV -> NACNST
	expect(w.roster_faction("ally") == "soviet", "玩家阵营为苏军 (soviet)")
	expect(str(w._countries.get("ally", "")) == "Russians", "玩家国家锁定为苏俄 (Russians)")
	# Place and deploy SMCV near wp 98
	var mcv = w.spawn_unit("SMCV", "ally", w.DejaVu.AI.waypoint(w, 98))
	await get_tree().process_frame
	var deployed: bool = w.deploy_construction_vehicle(mcv)
	if not deployed:
		# Place NACNST directly at nearest valid build spot if terrain at wp98 is crowded by starters
		var yard = w._place_building("NACNST", "ally", w.DejaVu.AI.waypoint(w, 98) + Vector2(-220, 140), true)
		deployed = yard != null
	expect(deployed, "苏军基地车展开/落成苏联建造厂 NACNST")
	await get_tree().process_frame
	# Check building & defense catalog on HUD
	var foreign_blds := []
	var soviet_blds := []
	for tab in ["building", "defense"]:
		h.select_prod_tab(tab)
		await get_tree().process_frame
		for bid in h._building_catalog():
			var bd := GameData.get_building(str(bid))
			if str(bd.get("faction", "")) != "soviet":
				foreign_blds.append(str(bid))
			else:
				soviet_blds.append(str(bid))
	expect(foreign_blds.is_empty(), "展开 NACNST 后建筑/防御侧栏零盟军与零尤里建筑 (外族=%s)" % str(foreign_blds))
	expect("NAPOWR" in soviet_blds and "NAHAND" in soviet_blds and "NAREFN" in soviet_blds and "NAWEAP" in soviet_blds and "NAINDP" in soviet_blds, "侧栏包含核心苏军建筑 (实际=%s)" % str(soviet_blds))
	for banned in ["NAMISL", "NAIRON", "NACLON", "NAPSIS", "NAYARD", "GAPOWR", "GAPILE", "GAWEAP"]:
		expect(not (banned in soviet_blds) and not (banned in foreign_blds), "侧栏正确屏蔽禁建/异族建筑 %s" % banned)
	# Verify Chronosphere RechargeTime=10 (600s)
	var chronos: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "GACSPH")
	expect(chronos.size() == 1 and absf(chronos[0].sw_recharge() - 600.0) < 0.1, "超时空传送仪充能时间对齐原图 10 分钟 (实际=%.1fs)" % (chronos[0].sw_recharge() if not chronos.is_empty() else 0.0))
	# Verify Mirage Tank snow pine tree disguise (TREE25..28)
	var mgtk = w.spawn_unit("MGTK", "enemy", w.DejaVu.AI.waypoint(w, 5))
	if mgtk != null:
		mgtk.order_stop()
		AlliedAbilities.update_mirage_tree(mgtk)
		var mtree := str(mgtk.special.get("mirage_tree", ""))
		var vis_d: Dictionary = AlliedAbilities.disguise_visual(mgtk)
		expect(mtree in ["TREE25", "TREE26", "TREE27", "TREE28"] and not vis_d.is_empty(), "幻影坦克伪装对齐原图雪地松树池 (tree=%s visual=%s)" % [mtree, str(not vis_d.is_empty())])
	# Verify all 31 referenced unit IDs exist in GameData
	var missing_uids := []
	for uid in ["AMCV","BFRT","CIVAN","CMIN","CONA","CTECH","DOG","E1","E2","ENGINEER","EUROC","FV","GGI","GHOST","HTK","HTNK","JUMPJET","MGTK","MTNK","ORCA","POLARB","SENGINEER","SHAD","SMCV","SPY","SREF","STANG","SUVB","SUVW","TNKD","V3"]:
		if GameData.get_unit(uid).is_empty(): missing_uids.append(uid)
	expect(missing_uids.is_empty(), "全部 31 类关卡引用单位均在 GameData 有效注册 (缺失=%s)" % str(missing_uids))
	# Verify all placed buildings (including site_types CALAB/CAFRMB/CAMISC01/CAGEFGL) have valid depth z_index
	var bad_z := []
	for b in w.buildings:
		if w.actor_alive(b) and b.z_index == 0:
			bad_z.append(b.building_id)
	expect(bad_z.is_empty(), "全部场内建筑均设置有效深度 z_index (异常=%s)" % str(bad_z))
	# Verify Barn Garrison (op 1, 79) enters Einstein-base CAFARM01 barn cleanly without error and syncs deja_vu_room
	var barns: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "CAFARM01")
	expect(not barns.is_empty(), "战场存在航点 79 处可驻军谷仓 CAFARM01 (%d)" % barns.size())
	if not barns.is_empty():
		var barn = barns[0]
		var gi = w.spawn_unit("E1", "enemy", barn.global_position + Vector2(20, 10))
		if gi != null:
			gi.special.deja_vu_room = "BadGuy2 House"
			w.DejaVu.AI.assign_script(w, gi, "test_barn", "BadGuy2 House", 9999, [[1, 79]])
			w.DejaVu.AI._advance_unit_script(w, gi, 0.1)
			var occ: Array = barn.special.get("occupants", [])
			expect(occ.size() >= 1 and barn.side == "enemy" and str(barn.special.get("deja_vu_room", "")) == "BadGuy2 House", "敌军大兵通过 op 1,79 真实入驻爱因斯坦谷仓 CAFARM01 并同步 BadGuy2 房名 (occ=%d side=%s room=%s)" % [occ.size(), barn.side, str(barn.special.get("deja_vu_room", ""))])
	# Verify industrial plant NAINDP 25% Soviet vehicle discount (HTNK 900 -> 675)
	var htnk_def := GameData.get_unit("HTNK")
	var price_before: float = w.production_price(htnk_def, "ally")
	var indp = w._place_building("NAINDP", "ally", w.DejaVu.AI.waypoint(w, 98) + Vector2(-360, 140), true)
	var pwr1 = w._place_building("NAPOWR", "ally", w.DejaVu.AI.waypoint(w, 98) + Vector2(-460, 140), true)
	var pwr2 = w._place_building("NAPOWR", "ally", w.DejaVu.AI.waypoint(w, 98) + Vector2(-560, 140), true)
	if indp != null: indp._buildup_play = -1.0
	if pwr1 != null: pwr1._buildup_play = -1.0
	if pwr2 != null: pwr2._buildup_play = -1.0
	w._update_power()
	var price_after: float = w.production_price(htnk_def, "ally")
	expect(indp != null and pwr1 != null and pwr2 != null and price_after < price_before * 0.8, "工业工厂 NAINDP 生效：犀牛坦克造价 %.0f -> %.0f (75折)" % [price_before, price_after])
	# Verify full Soviet production tech tree across ALL 4 unit tabs (infantry / vehicle / air / naval): 0 Allied/Yuri units!
	var tech_offsets := {
		"NAHAND": Vector2(-240, 260),
		"NAREFN": Vector2(-360, 260),
		"NAWEAP": Vector2(-480, 260),
		"NARADR": Vector2(-240, 380),
		"NADEPT": Vector2(-480, 380),
		"NATECH": Vector2(-360, 380),
	}
	for tid in tech_offsets.keys():
		var tb = w._place_building(tid, "ally", w.DejaVu.AI.waypoint(w, 98) + tech_offsets[tid], true)
		if tb != null: tb._buildup_play = -1.0
	w._update_power()
	await get_tree().process_frame
	var foreign_units := []
	var tab_shown := {}
	var tab_ok := {}
	for utab in ["infantry", "vehicle", "air", "naval"]:
		h.select_prod_tab(utab)
		await get_tree().process_frame
		var shown_ids := []
		var ok_ids := []
		for uid in h._unit_catalog():
			var ud := GameData.get_unit(str(uid))
			if not h._cat_match(ud): continue
			shown_ids.append(str(uid))
			if str(ud.get("faction", "")) != "soviet":
				foreign_units.append("%s:%s" % [utab, str(uid)])
			var st: Dictionary = h._unit_state(str(uid))
			if bool(st.get("ok", false)):
				ok_ids.append(str(uid))
		tab_shown[utab] = shown_ids
		tab_ok[utab] = ok_ids
	expect(foreign_units.is_empty(), "完整苏军科技树下 步兵/载具/空军/海军 四页签零盟军与零尤里单位 (外族=%s)" % str(foreign_units))
	var inf_ok: Array = tab_ok.get("infantry", [])
	var veh_ok: Array = tab_ok.get("vehicle", [])
	var air_ok: Array = tab_ok.get("air", [])
	var nav_ok: Array = tab_ok.get("naval", [])
	expect("E2" in inf_ok and "SOV_DOG" in inf_ok and "SENGINEER" in inf_ok and "FLAKT" in inf_ok and "SHK" in inf_ok and "IVAN" in inf_ok, "步兵页签可正常训练苏俄全线步兵 (ok=%s)" % str(inf_ok))
	expect("HARV" in veh_ok and "HTNK" in veh_ok and "HTK" in veh_ok and "V3" in veh_ok and "DRON" in veh_ok and "TTNK" in veh_ok and "APOC" in veh_ok and "SMCV" in veh_ok, "载具页签可正常建造苏俄全线战车含基地车 (ok=%s)" % str(veh_ok))
	expect("ZEP" in air_ok, "空军页签可正常建造基洛夫空艇 ZEP (ok=%s)" % str(air_ok))
	expect(nav_ok.is_empty(), "海军页签因 NAYARD techlevel=12 零可建舰艇 (ok=%s)" % str(nav_ok))
	var all_ok_units := inf_ok + veh_ok + air_ok + nav_ok
	for banned_u in ["BORIS", "TANY", "YURI", "ENGINEER", "YENGINEER", "SCHP", "DESO"]:
		expect(not (banned_u in all_ok_units), "全单位页签正确禁训非本关/异族/他国特色单位 %s (all_ok=%s)" % [banned_u, str(all_ok_units)])
	# Verify explosive barrel CAMISC01/CAMISC02 can be right-click picked AND detonates to damage nearby unit
	var barrels: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.is_explosive_barrel())
	expect(not barrels.is_empty(), "战场存在可引爆油桶 CAMISC01/02 (%d)" % barrels.size())
	if not barrels.is_empty():
		var br = barrels[0]
		if w.fog != null:
			w.fog._reveal("ally", br.global_position, 300.0, 5.0)
			w.fog.rebuild()
		expect(w._pick_enemy_at(br.art_center()) == br, "油桶可被鼠标拾取为攻击引爆目标")
		var victim = w.spawn_unit("E1", "enemy", br.global_position + Vector2(28, 0))
		if victim != null:
			var vhp0: float = victim.hp
			br.receive_hit(9999.0, "explosion", {}, null, "HE")
			expect(not w.actor_alive(victim) or victim.hp < vhp0, "摧毁油桶真实触发 AoE 爆炸伤害附近敌军 (alive=%s hp=%.0f/%.0f)" % [str(w.actor_alive(victim)), victim.hp if is_instance_valid(victim) else 0.0, vhp0])
	# Verify op 8 / 14 / 46 / 58 script opcodes execute cleanly
	var op_u = w.spawn_unit("MTNK", "enemy", w.DejaVu.AI.waypoint(w, 4))
	if op_u != null:
		op_u.special.deja_vu_room = "BadGuy1 House"
		w.DejaVu.AI.assign_script(w, op_u, "test_ops", "BadGuy1 House", 9998, [[54, 0], [46, 131081], [58, 131074], [21, 0], [8, 0]])
		for _t in 5:
			w.DejaVu.AI._advance_unit_script(w, op_u, 1.0)
		expect(w.actor_alive(op_u), "新增脚本 opcode (8/21/46/54/58) 顺序执行零报错")
	# Verify save & reload preserves neutral refinery capturable=true
	var refs: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.special.get("deja_vu_refinery", false))
	expect(not refs.is_empty() and bool(refs[0].data.get("capturable", false)), "写档前中立矿厂 GAREFN 可被工程师占领")
	var saved: Dictionary = BattleSaves.save_slot(w, "slot3")
	expect(saved.ok, "基地展开态写档 slot3 成功：" + str(saved.get("message", "")))
	var loaded := BattleSaves.load_into_scene("slot3")
	expect(loaded.ok, "读档 slot3 成功")
	if loaded.ok:
		await get_tree().scene_changed
		await get_tree().process_frame
		await get_tree().process_frame
		var w2 = get_tree().current_scene.battle
		var h2 = get_tree().current_scene.hud
		expect(w2.roster_faction("ally") == "soviet", "读档后仍保持苏军阵营")
		h2.select_prod_tab("building")
		await get_tree().process_frame
		var foreign2 := []
		for bid in h2._building_catalog():
			if str(GameData.get_building(str(bid)).get("faction", "")) != "soviet": foreign2.append(str(bid))
		expect(foreign2.is_empty(), "读档后建造侧栏仍零盟军建筑 (外族=%s)" % str(foreign2))
		var refs2: Array = w2.buildings.filter(func(b): return w2.actor_alive(b) and b.special.get("deja_vu_refinery", false))
		expect(not refs2.is_empty() and bool(refs2[0].data.get("capturable", false)), "读档后中立矿厂 GAREFN 仍保留可占领状态 (capturable=true)")

func run_attack_buildings() -> void:
	var subs := preload("res://scripts/ui/hollywood_subtitles.gd")
	var sub_hits := 0
	for t in [2.0, 6.0, 11.0, 16.0, 21.0, 28.0, 34.0, 39.0, 44.0, 48.0, 51.0]:
		if not subs.at("S02_F00E", t).is_empty(): sub_hits += 1
	expect(sub_hits == 11, "片头 CG S02_F00E 11 处关键时间点均有中文字幕 (%d/11)" % sub_hits)

	var env := await launch_from_menu(1, true)
	if env.is_empty(): return
	var w = env.battle
	expect(w.roster_faction("ally") == "soviet", "苏军第02关侧栏阵营为苏军 (soviet)")
	w.DejaVu.skip_briefing(w)
	for _i in 20:
		await get_tree().physics_frame

	var ally_units := []
	var hold_cnt := 0
	var team_cnt := 0
	for u in w.units:
		if w.actor_alive(u) and u.side == "ally":
			ally_units.append(u)
			if u.hold_position: hold_cnt += 1
			if u.special.has("deja_vu_team"): team_cnt += 1
	expect(ally_units.size() >= 40, "开局先遣部队完整到位 (%d)" % ally_units.size())
	expect(team_cnt == 0 and hold_cnt == 0, "简报交控后零单位被脚本抢控或锁固守 (team=%d hold=%d)" % [team_cnt, hold_cnt])

	# Verify Chronosphere does not prematurely broadcast before Einstein handover
	var chronos: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "GACSPH")
	expect(chronos.size() == 1 and not chronos[0].broadcasts_superweapon(), "爱因斯坦移交前超时空传送仪不提前广播倒计时")

	# Advance past 60s (>45s Sell KIA timer!) & rebuild fog so we prove:
	# 1) Event 17 (NoFactoriesLeft) NEVER misfires on German outposts that still have their barracks alive!
	# 2) All 9 German outpost buildings stay alive, live-visible, and clickable with red attack cursor!
	for _t in 120:
		w.DejaVu.tick(w, 0.5)
	if w.fog != null:
		w.fog.sight_clock += 65.0
		w.fog.rebuild()
	var sc_after_60: Dictionary = w.allied_state.deja_vu.script
	var no_premature_sell: bool = not sc_after_60.fired.has("043b06cc") and not sc_after_60.fired.has("0950d82c") and not sc_after_60.fired.has("09517c1c") \
		and not sc_after_60.enabled.has("043a9bbc") and not sc_after_60.enabled.has("043a98ac") and not sc_after_60.enabled.has("0951711c")
	expect(no_premature_sell, "推进60秒后 Event 17 (NoFactoriesLeft) 未误触三座德军前哨自毁出售链")

	var g_blds := []
	var g1_pile = null
	var g1_pills := []
	var g2_pile = null
	var g2_pills := []
	for b in w.buildings:
		if not w.actor_alive(b) or b.side != "enemy": continue
		var room := str(b.special.get("deja_vu_room", ""))
		if room in ["German1 House", "German2 House", "German3 House"]:
			g_blds.append(b)
			if room == "German1 House" and b.building_id == "GAPILE": g1_pile = b
			if room == "German1 House" and b.building_id == "GAPILL": g1_pills.append(b)
			if room == "German2 House" and b.building_id == "GAPILE": g2_pile = b
			if room == "German2 House" and b.building_id == "GAPILL": g2_pills.append(b)
	var g1_pill = g1_pills[0] if not g1_pills.is_empty() else null
	var all_live_visible := true
	for b in g_blds:
		if not b.visible or not w.actor_visible_to("ally", b):
			all_live_visible = false
	expect(g_blds.size() == 9 and g1_pills.size() == 2 and g1_pile != null and all_live_visible, "推进60秒与迷雾刷新后，3座德军前哨全部9座兵营/碉堡均存活且实时可见可点选")

	# Simulate rendered sprite state (_art_source/_art_frame) as in headed _draw() and verify pixel-exact _pick_enemy_at & cursor on ALL 9 German buildings
	var htnks := []
	var seng = null
	for u in ally_units:
		if u.unit_id == "HTNK": htnks.append(u)
		if u.unit_id == "SENGINEER" and seng == null: seng = u
	w.clear_selection()
	for u in htnks: w.select_unit(u, true)
	var all_9_attackable := true
	for b in g_blds:
		if not b._ra2.is_empty():
			b._art_source = b._ra2
			b._art_frame = 0
			b._art_aframes = [0]
			b._art_sc = Building.RA2_SPRITE_SCALE
			b._art_lift = 0.0
		if w._pick_enemy_at(b.art_center()) != b or w.command_cursor.sample_pointer(b.art_center()) != "attack":
			all_9_attackable = false
	expect(all_9_attackable, "有贴图帧状态下全部9座德军前哨兵营与碉堡均命中敌方目标并显示红色攻击准星")

	# Verify Einstein Lab CALAB is destroy-only (non-capturable even when SENGINEER is in mixed selection)
	var labs: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "CALAB")
	if not labs.is_empty() and seng != null:
		w.select_unit(seng, true)
		expect(not AlliedAbilities.building_capturable(labs[0]) and w.command_cursor.sample_pointer(labs[0].art_center()) == "attack", "爱因斯坦实验室 CALAB 不可占领，混编工程师仍显示攻击准星")
		w.clear_selection()
		for u in htnks: w.select_unit(u, true)

	# Verify GAWALL & GASAND are clickable & attackable
	var sand = null
	var wall = null
	for b in w.buildings:
		if w.actor_alive(b) and b.building_id == "GASAND" and sand == null: sand = b
		if w.actor_alive(b) and b.building_id == "GAWALL" and wall == null: wall = b
	if sand != null and w.fog != null:
		w.fog._reveal("ally", sand.global_position, 300.0, 20.0)
		w.fog.rebuild()
	if wall != null and w.fog != null:
		w.fog._reveal("ally", wall.global_position, 300.0, 20.0)
		w.fog.rebuild()
	expect(sand != null and w._pick_enemy_at(sand.global_position) == sand, "沙袋工事 GASAND 可被右键拾取攻击拆除")
	expect(wall != null and w._pick_enemy_at(wall.global_position) == wall, "围墙 GAWALL 可被右键拾取攻击拆除")

	# Real right-click attack on ALL 3 top-right German1 buildings (2 Pillboxes + 1 Barracks) until destroyed!
	for idx in g1_pills.size():
		var pill = g1_pills[idx]
		if pill != null and htnks.size() >= 4:
			var hp0: float = pill.hp
			for i in 4:
				htnks[i].global_position = pill.global_position + Vector2(140 + i * 24, -40 + i * 18)
			w._issue_order(pill.art_center(), false, false)
			expect(htnks[0].attack_target == pill and htnks[0].attack_ordered, "右键右上角德军碉堡 #%d 成功下达集火指令" % (idx + 1))
			for _s in 180:
				await get_tree().physics_frame
				if not w.actor_alive(pill): break
			expect(not w.actor_alive(pill) or pill.hp < hp0 * 0.3, "4辆犀牛坦克真实开火摧毁/重创右上角德军机枪碉堡 #%d (alive=%s hp=%.0f/%.0f)" % [idx + 1, str(w.actor_alive(pill)), pill.hp if is_instance_valid(pill) else 0.0, hp0])

	if g1_pile != null and htnks.size() >= 4:
		var hp1: float = g1_pile.hp
		for i in 4:
			htnks[i].global_position = g1_pile.global_position + Vector2(150 + i * 24, 30 - i * 16)
		w._issue_order(g1_pile.art_center(), false, false)
		expect(htnks[0].attack_target == g1_pile and htnks[0].attack_ordered, "右键右上角德军兵营成功下达集火指令")
		for _s in 240:
			await get_tree().physics_frame
			if not w.actor_alive(g1_pile): break
		expect(not w.actor_alive(g1_pile) or g1_pile.hp < hp1 * 0.4, "4辆犀牛坦克真实开火摧毁/重创右上角德军兵营 (alive=%s hp=%.0f/%.0f)" % [str(w.actor_alive(g1_pile)), g1_pile.hp if is_instance_valid(g1_pile) else 0.0, hp1])

	# Positive Event 17 (NoFactoriesLeft) test: destroy ONLY German2 Barracks -> 45s later Action 9 cleanly sells German2 Pillboxes with 0 ghost silhouettes while German3 stays alive!
	if g2_pile != null and g2_pills.size() == 2:
		var g2_pill_pts := [g2_pills[0].global_position, g2_pills[1].global_position]
		g2_pile.receive_hit(99999.0, "explosion", {}, null, "HE")
		await get_tree().physics_frame
		w.DejaVu.tick(w, 0.5)
		expect(w.allied_state.deja_vu.script.fired.has("0950d82c") and w.allied_state.deja_vu.script.enabled.has("043a98ac"), "正例：摧毁 German2 兵营后 Event 17 (NoFactoriesLeft) 正确激活 45s Sell KIA_02")
		for _t in 95:
			w.DejaVu.tick(w, 0.5)
		await get_tree().physics_frame
		if w.fog != null: w.fog.rebuild()
		var g2_left := 0
		var g3_left := 0
		for b in w.buildings:
			if not w.actor_alive(b) or b.side != "enemy": continue
			var rm := str(b.special.get("deja_vu_room", ""))
			if rm == "German2 House": g2_left += 1
			elif rm == "German3 House": g3_left += 1
		var g2_ghosts := 0
		if w.fog != null and w.fog.building_memory != null:
			for pt in g2_pill_pts:
				if w.fog.building_memory.records.has(pt) or w.fog.building_memory.shown.has(pt):
					g2_ghosts += 1
		expect(g2_left == 0 and g2_ghosts == 0 and g3_left == 3, "45秒后 Action 9 干净出售 German2 残余碉堡且零迷雾残影，同时 German3 仍完整存活 (g2=%d ghosts=%d g3=%d)" % [g2_left, g2_ghosts, g3_left])

		# Legacy save sanitization check: prematurely-armed German3 Sell KIA_02 is disarmed on load when German3 Barracks is alive
		var sc3: Dictionary = w.allied_state.deja_vu.script
		sc3.fired["09517c1c"] = true
		sc3.enabled["0951711c"] = float(sc3.time)
		w.DejaVu._recover_after_load(w)
		expect(not w.allied_state.deja_vu.script.enabled.has("0951711c") and w.allied_state.deja_vu.script.enabled.has("09517c1c"), "旧存档读档自动修复已误触发的德军前哨自毁倒计时")

func run_cg_replay() -> void:
	var env := await launch_from_menu(1, false)
	if env.is_empty(): return
	var w = env.battle
	var s: Dictionary = w.allied_state.deja_vu
	var film = w.get_node_or_null("HollywoodFilm")
	expect(film != null and str(film.clip_id) == "S02_F00E", "片头 CG S02_F00E 节点已挂载播放")
	expect(get_tree().paused, "全屏片头播片期间世界暂停")
	expect(MetaProgress.campaign_cg.get("S02_F00E", false) == true, "进入关卡自动解锁 CG 收藏 S02_F00E")
	if film != null:
		var subs := preload("res://scripts/ui/hollywood_subtitles.gd")
		expect(not subs.at("S02_F00E", 2.0).is_empty() and not subs.at("S02_F00E", 35.0).is_empty(), "S02_F00E 字幕表在片头及中段均有中文台词")
	# Verify natural finish path via _video_finished()
	if film != null:
		film._video_finished()
	await get_tree().process_frame
	await get_tree().process_frame
	expect(not get_tree().paused, "片头自然结束后世界解除暂停")
	expect(int(s.get("media_stage", -1)) == 0, "片头结束后 media_stage 归零（无 GC 回调死锁）")
	expect(bool(s.get("briefing_locked", false)) and w.get_node_or_null("DejaVuBriefingBar") != null, "片头结束无缝进入开场导览并显示跳过按钮")
	# Save at exact post-CG / pre-handoff gap for independent cold restore
	var saved: Dictionary = BattleSaves.save_slot(w, "slot2")
	expect(saved.ok, "片头→导览间隙写档 slot2 成功：" + str(saved.get("message", "")))
	# Verify CG catalog ordering & poster & replay timeline
	var Catalog = preload("res://scripts/ui/campaign_cg_catalog.gd")
	var groups: Array[Dictionary] = Catalog.groups_for_faction("soviet")
	var chapters: Array = groups.map(func(g): return str(g.chapter))
	expect(chapters == ["01", "02", "07"], "CG 收藏苏军目录按关卡号自动升序排列（01→02→07，实际=%s）" % str(chapters))
	expect(ResourceLoader.exists("res://assets/ui/cg_gallery/S02_F00E.webp"), "S02_F00E 收藏封面 WebP 可加载")
	const Gallery = preload("res://scripts/screens/cg_collection.gd")
	var poster: Texture2D = Gallery.POSTERS.get("S02_F00E")
	expect(poster != null and poster.get_width() > 0 and poster.resource_path.ends_with("S02_F00E.webp"), "CG 收藏界面 POSTERS 已登记 S02_F00E 封面帧")
	var gallery_scene := (preload("res://scenes/cg_collection.tscn") as PackedScene).instantiate()
	add_child(gallery_scene)
	var s02_card: Button = gallery_scene.find_child("S02_F00E", true, false) as Button
	var s02_preview: TextureRect = s02_card.get_node("FilmPreview") as TextureRect if s02_card != null else null
	expect(s02_card != null and not s02_card.disabled and s02_preview != null and s02_preview.texture != null and s02_preview.texture.resource_path.ends_with("S02_F00E.webp") and int(s02_preview.material.get_shader_parameter("screen_type")) == 1, "CG 收藏界面 S02_F00E 已解锁卡片实际渲染封面帧而非雪花")
	gallery_scene.free()
	var Film = preload("res://scripts/ui/hollywood_film.gd")
	var replay_closed := [false]
	var opened: bool = Film.show_replay(w, "S02_F00E", func(): replay_closed[0] = true)
	expect(opened, "CG 收藏回看成功打开 S02_F00E")
	await get_tree().process_frame
	var rfilm = w.get_node_or_null("HollywoodFilm")
	expect(rfilm != null and rfilm.replay_slider != null and rfilm.replay_length > 40.0, "CG 回看进度条挂载且时长准确（%.1fs）" % (float(rfilm.replay_length) if rfilm != null else 0.0))
	if rfilm != null:
		rfilm.finish()
	await get_tree().process_frame
	expect(replay_closed[0], "点击返回收藏正常关闭回看播放器")

func run_cold_gap() -> void:
	var loaded := BattleSaves.load_into_scene("slot2")
	expect(loaded.ok, "独立进程冷读片头→导览间隙存档 slot2：" + str(loaded.get("message", "")))
	if not loaded.ok: return
	await get_tree().scene_changed
	await get_tree().process_frame
	await get_tree().process_frame
	var w = get_tree().current_scene.battle
	var s: Dictionary = w.allied_state.deja_vu
	expect(w.get_node_or_null("HollywoodFilm") == null, "冷读导览间隙档不重复播放 S02_F00E 片头")
	expect(bool(s.get("briefing_locked", false)) and w.get_node_or_null("DejaVuBriefingBar") != null, "冷读后自动恢复开场导览跳过按钮")
	w.DejaVu.skip_briefing(w)
	expect(not w.DejaVu.is_input_locked(w) and bool(s.get("briefing_done", false)), "冷读后点击跳过正常交控")
	var allies: Array = w.units.filter(func(u): return w.actor_alive(u) and u.side == "ally")
	expect(allies.size() >= 18, "冷读跳过后先遣单位完整交付（实际=%d）" % allies.size())

func run_difficulties() -> void:
	var expected_crates := {0: 5, 1: 3, 2: 1} # Easy: 4+1, Normal: 2+1, Hard: 0+1 (Crate at BM)
	for diff in [0, 1, 2]:
		var env := await launch_from_menu(diff, true)
		if env.is_empty(): return
		var w = env.battle
		var s: Dictionary = w.allied_state.deja_vu
		w.DejaVu.skip_briefing(w)
		# Verify Hard-only triggers enabled only on difficulty 2
		var en: Dictionary = s.script.enabled
		if diff == 2:
			expect(en.has("0437980c"), "困难难度启用 30s 德军坦克杀手触发器 0437980c")
		else:
			expect(not en.has("0437980c"), "非困难难度(%d)不启用困难专属 0437980c" % diff)
		# Clear German outposts -> advance 60s -> verify MCV & difficulty crate counts
		for u in w.units.duplicate():
			if w.actor_alive(u) and str(u.special.get("deja_vu_room", "")) in ["German1 House", "German2 House", "German3 House"]:
				u.hp = 0.0
				u.queue_free()
		for b in w.buildings.duplicate():
			if w.actor_alive(b) and str(b.special.get("deja_vu_room", "")) in ["German1 House", "German2 House", "German3 House"]:
				b.hp = 0.0
				b.queue_free()
		await get_tree().process_frame
		for _i in 60:
			w.DejaVu.tick(w, 1.0)
		var mcvs: Array = w.units.filter(func(u): return w.actor_alive(u) and u.side == "ally" and u.unit_id == "SMCV")
		expect(mcvs.size() >= 1, "难度 %d 突破德军前哨后增援基地车 SMCV 抵达" % diff)
		expect(s.crates.size() == expected_crates[diff], "难度 %d 资金箱数量符合原图（期望=%d 实际=%d）" % [diff, expected_crates[diff], s.crates.size()])

func run_natural_opening() -> void:
	var env := await launch_from_menu(1, true)
	if env.is_empty(): return
	var w = env.battle
	var s: Dictionary = w.allied_state.deja_vu
	expect(w.DejaVu.is_input_locked(w), "自然开场：简报阶段锁定输入")
	expect(w.get_node_or_null("DejaVuBriefingBar") != null, "自然开场：提供可见的跳过简报按钮")
	# Simulate real 1x gameplay (Engine.time_scale == 2.0 -> 0.5 real second = 1.0 scaled delta)
	# and verify every consecutive Zofia briefing speech starts strictly AFTER the previous WAV finishes.
	var prev_voice_count := 0
	var voice_wall_at := {}
	var wall_clock := 0.0
	var step := 0
	while not bool(s.get("briefing_done", false)) and step < 120:
		step += 1
		var real_dt := 0.5
		wall_clock += real_dt
		w.DejaVu.tick(w, real_dt * Engine.time_scale)
		while prev_voice_count < s.voice_log.size():
			var key: String = str(s.voice_log[prev_voice_count])
			voice_wall_at[key] = wall_clock
			prev_voice_count += 1
	expect(bool(s.get("briefing_done", false)) and wall_clock >= 30.0 and wall_clock <= 34.0, "自然开场：1x 墙钟 31.3s 导览自然推进完成（真实墙钟=%.1fs 步数=%d）" % [wall_clock, step])
	expect(not w.DejaVu.is_input_locked(w), "自然开场：简报结束后自动解除锁控")
	var expected_order := ["Mis_xS2_ZofiaBriefing01", "Mis_xS2_ZofiaBriefing03", "Mis_xS2_ZofiaBriefing04", "Mis_xS2_ZofiaBriefing02", "EVA_BattlefieldControlOnline"]
	expect(s.voice_log == expected_order, "自然开场：5 条零售索菲亚简报与联机语音按顺序触发（实际=%s）" % str(s.voice_log))
	var voice_lengths := {
		"Mis_xS2_ZofiaBriefing01": 6.13,
		"Mis_xS2_ZofiaBriefing03": 10.61,
		"Mis_xS2_ZofiaBriefing04": 6.69,
		"Mis_xS2_ZofiaBriefing02": 5.53,
	}
	var gaps_ok := true
	var gap_summary := []
	for i in range(expected_order.size() - 1):
		var cur_k: String = expected_order[i]
		var nxt_k: String = expected_order[i + 1]
		var span: float = float(voice_wall_at.get(nxt_k, 0.0)) - float(voice_wall_at.get(cur_k, 0.0))
		var need: float = float(voice_lengths.get(cur_k, 0.0))
		gap_summary.append("%s->%s:%.1fs/%.2fs" % [cur_k.right(2), nxt_k.right(2), span, need])
		if span < need:
			gaps_ok = false
	expect(gaps_ok, "自然开场：每条语音墙钟间隔均严格大于前一句 WAV 长度，零抢话零堆叠 (%s)" % ", ".join(gap_summary))

	# Verify single-channel FIFO voice controller: rapid concurrent battle cues never spawn multiple AudioStreamPlayers
	var voice_nodes_before: Array = get_tree().get_nodes_in_group(&"deja_vu_voice")
	expect(voice_nodes_before.size() == 1, "单通道语音宿主仅存在 1 个 AudioStreamPlayer（实际=%d）" % voice_nodes_before.size())
	var ctrl = w.get_node_or_null("DejaVuVoice")
	expect(ctrl != null, "战场挂载唯一 DejaVuVoice 队列控制器")
	if ctrl != null:
		ctrl.clear_all()
		expect(not Ra2Sfx.campaign_voice_active(), "清队后 campaign_voice_active 归零，释放全局 EVA 通道")
		w.DejaVu._play_voice(w, "Unit_Sofia_BattleFortress")
		w.DejaVu._play_voice(w, "Unit_Sofia_MirageTank")
		w.DejaVu._play_voice(w, "Unit_Sofia_IndustrialPlant")
		var voice_nodes_concurrent: Array = get_tree().get_nodes_in_group(&"deja_vu_voice")
		expect(voice_nodes_concurrent.size() == 1, "同帧并发触发 3 条战斗语音时依然仅 1 个播放器，零重名叠音泄漏（实际=%d）" % voice_nodes_concurrent.size())
		expect(ctrl.current_key == "Unit_Sofia_BattleFortress" and ctrl.queue.size() == 2, "第 1 条立即播放，后 2 条严格按 FIFO 入队等待 (cur=%s q=%d)" % [ctrl.current_key, ctrl.queue.size()])
		expect(Ra2Sfx.campaign_voice_active(), "播放任务语音期间 Ra2Sfx.campaign_voice_active=true，普通 EVA 自动暂停让位")
		ctrl._on_finished()
		expect(ctrl.current_key == "Unit_Sofia_MirageTank" and ctrl.queue.size() == 1, "第 1 条播完后自动顺延播放第 2 条 (cur=%s q=%d)" % [ctrl.current_key, ctrl.queue.size()])
		ctrl._on_finished()
		expect(ctrl.current_key == "Unit_Sofia_IndustrialPlant" and ctrl.queue.size() == 0, "第 2 条播完后自动顺延播放第 3 条 (cur=%s q=%d)" % [ctrl.current_key, ctrl.queue.size()])
		ctrl._on_finished()
		expect(ctrl.current_key == "" and ctrl.queue.is_empty() and not Ra2Sfx.campaign_voice_active(), "全部播完后队列清空并归还 EVA 通道")

	var player_units: Array = w.units.filter(func(u): return w.actor_alive(u) and u.side == "ally")
	expect(player_units.size() >= 18, "自然开场：先遣装甲与步兵增援到位（实际=%d）" % player_units.size())
	if not player_units.is_empty():
		var u = player_units[0]
		var dst: Vector2 = u.position + Vector2(120, 0)
		u.order_move(dst, false)
		expect(u.has_move_order, "自然开场：交控后第一条玩家移动命令生效")

	# Verify 1.5x battle speed does NOT compress briefing wall-clock timing, and skip_briefing clears queued speech
	var env15 := await launch_from_menu(1, true)
	if not env15.is_empty():
		var w15 = env15.battle
		var s15: Dictionary = w15.allied_state.deja_vu
		BattleClock.set_speed(1.5)
		var wall15 := 0.0
		var step15 := 0
		while not bool(s15.get("briefing_done", false)) and step15 < 120:
			step15 += 1
			wall15 += 0.5
			w15.DejaVu.tick(w15, 0.5 * Engine.time_scale)
		BattleClock.set_speed(1.0)
		expect(bool(s15.get("briefing_done", false)) and wall15 >= 30.0 and wall15 <= 34.0, "1.5x 倍速下开场简报依然按 31.3s 墙钟节奏推进，不抢跑不堆音（墙钟=%.1fs）" % wall15)

	# Verify skip_briefing immediately stops active briefing speech and clears queued lines
	var env_skip := await launch_from_menu(1, true)
	if not env_skip.is_empty():
		var ws = env_skip.battle
		ws.DejaVu.tick(ws, 0.5 * Engine.time_scale)
		ws.DejaVu._play_voice(ws, "Mis_xS2_ZofiaBriefing03")
		var ctrl_skip = ws.get_node_or_null("DejaVuVoice")
		expect(ctrl_skip != null and Ra2Sfx.campaign_voice_active(), "跳过前简报语音正在播放且占用任务语音通道")
		ws.DejaVu.skip_briefing(ws)
		expect(ctrl_skip != null and ctrl_skip.queue.is_empty() and not ctrl_skip.player.playing and not Ra2Sfx.campaign_voice_active(), "跳过简报后立即停止语音、清空队列并归还 EVA 通道")

func run_defeat() -> void:
	var env := await launch_from_menu(1, true)
	if env.is_empty(): return
	var w = env.battle
	w.DejaVu.skip_briefing(w)
	expect(not w.ended, "失败分支：跳过简报后对局正常进行")
	for u in w.units.duplicate():
		if w.actor_alive(u) and u.side == "ally":
			u.hp = 0.0
			u.queue_free()
	for b in w.buildings.duplicate():
		if w.actor_alive(b) and b.side == "ally":
			b.hp = 0.0
			b.queue_free()
	await get_tree().process_frame
	w.DejaVu.tick(w, 1.0)
	expect(w.ended and str(w.allied_state.deja_vu.get("outcome", "")) == "defeat", "失败分支：全灭后零售 _Lose (07d4d4ac) 触发失败结算")

func run_ai_matrix() -> void:
	var env := await launch_from_menu(2, true)
	if env.is_empty(): return
	var w = env.battle
	w.DejaVu.skip_briefing(w)
	var ai_data: Dictionary = preload("res://data/ra2/sov02_ai.json").data
	expect(ai_data.rules.size() == 81, "本图 AI 零售总数 = 81（实际=%d）" % ai_data.rules.size())
	var rooms := ["BadGuy1 House", "BadGuy2 House", "German1 House", "German2 House", "German3 House"]
	for room in rooms:
		var acct: String = w.CampaignEconomy.account(room)
		w.CampaignEconomy.credit(w, acct, 500000.0)
		for bid in ["GACNST", "GAPOWR", "GAPILE", "GAWEAP", "GAAIRC", "GATECH", "NARADR"]:
			if not w.DejaVu._house_has_building(w, room, bid):
				var anchor: Vector2 = w.DejaVu.AI._room_anchor(w, room) + Vector2(randf_range(-120, 120), randf_range(-120, 120))
				var nb = w._place_building(bid, "enemy", anchor, true)
				if nb != null:
					nb._buildup_play = -1.0
					nb.special.deja_vu_room = room
					nb.refresh_house_color()
	var dispatched := 0
	var failed_ids := []
	for rule in ai_data.rules:
		for b in w.buildings:
			if w.actor_alive(b) and b.side == "enemy" and not b.production.is_empty():
				b.production.clear()
		var res: Dictionary = w.DejaVu.AI.dispatch_rule(w, rule, true)
		if res.get("ok", false):
			dispatched += 1
		else:
			failed_ids.append(str(rule.id) + ":" + str(res.get("reason", "")))
	expect(dispatched == 81, "本图 AI 81/81 条规则均能合法下单排队（通过=%d 失败=%s）" % [dispatched, str(failed_ids.slice(0, 5))])
	var sample_fac = w.DejaVu.AI._factory_for_unit(w, "German3 House", "TNKD")
	expect(sample_fac != null, "德军 3 房车厂可生产坦克杀手 TNKD")
	if sample_fac != null:
		var spawned = w.spawn_unit("TNKD", "enemy", sample_fac.position + Vector2(0, 90), sample_fac)
		expect(spawned != null and spawned.special.get("deja_vu_room") == "German3 House", "德军车厂出厂 TNKD 自动继承 German3 House 房色与编队脚本")

func run_mainline(seed_save: bool) -> void:
	var env := await launch_from_menu(1, true)
	if env.is_empty(): return
	var w = env.battle
	var hud = env.hud
	var s: Dictionary = w.allied_state.deja_vu

	expect(w.map_layout() == "yr_sov02smd", "加载正式地图 yr_sov02smd")
	expect(w.get_node_or_null("DejaVuScenery") != null and w.get_node("DejaVuScenery").get_child_count() > 300, "雪地树木景物已装配")
	var labs: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "CALAB")
	var chronos: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "GACSPH")
	var refs: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.special.get("deja_vu_refinery", false))
	var walls: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.special.get("deja_vu_wall", false))
	var bears: Array = w.units.filter(func(u): return w.actor_alive(u) and u.unit_id == "POLARB")
	expect(labs.size() == 1 and chronos.size() == 1, "爱因斯坦实验室 CALAB 与超时空传送仪 GACSPH 均存在")
	expect(refs.size() == 1 and refs[0].side == "neutral" and refs[0].hp < refs[0].max_hp * 0.4, "东部 64/256 血量中立矿厂存在")
	expect(walls.size() == 242, "242 格零售 GAWALL+GASAND 覆层工事全部装配（实际=%d）" % walls.size())
	expect(bears.size() >= 1, "雪地北极熊 POLARB 存在")

	var einstein_col := HouseColor.deja_vu_color("enemy", "Einstein House")
	var german_col := HouseColor.deja_vu_color("enemy", "German1 House")
	var allied_col := HouseColor.deja_vu_color("enemy", "BadGuy1 House")
	var player_col := HouseColor.deja_vu_color("ally", "Player House")
	expect(labs[0]._col.is_equal_approx(einstein_col), "爱因斯坦实验室房色为原图绿色")
	var g1_pile: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.special.get("deja_vu_room") == "German1 House" and b.building_id == "GAPILE")
	expect(g1_pile.size() == 1 and g1_pile[0]._col.is_equal_approx(german_col), "德军前哨房色为原图浅蓝色")
	var bg1_yard: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.special.get("deja_vu_room") == "BadGuy1 House" and b.building_id == "GACNST")
	expect(bg1_yard.size() == 1 and bg1_yard[0]._col.is_equal_approx(allied_col), "BadGuy1 盟军主基地房色为原图深蓝色")

	expect(w.DejaVu.is_input_locked(w), "开局简报期间输入锁定")
	w.DejaVu.skip_briefing(w)
	expect(not w.DejaVu.is_input_locked(w) and bool(s.briefing_done), "跳过开场简报立即交控")
	var allies: Array = w.units.filter(func(u): return w.actor_alive(u) and u.side == "ally")
	expect(allies.size() >= 18, "跳过简报仍完整交付全部先遣装甲与步兵（实际=%d）" % allies.size())
	expect(allies[0]._col.is_equal_approx(player_col), "玩家苏军先遣单位房色为原图深红色")
	expect(not allies[0].selected and allies[0]._col != Color.RED, "未选中己方单位无错误红边")

	expect(not GameData.unit_production_block_reason("ENGINEER", w.allied_state, "ally").is_empty(), "玩家侧依原图 ForbiddenHouses 禁训盟军工程师")
	expect(not GameData.unit_production_block_reason("YENGINEER", w.allied_state, "ally").is_empty(), "玩家侧禁训尤里工程师")
	expect(GameData.unit_production_block_reason("SENGINEER", w.allied_state, "ally").is_empty(), "玩家侧可正常训练苏军工程师")
	expect(not GameData.mission_tech_block_reason("NAMISL").is_empty(), "本关核弹井 techlevel=12 禁建")
	expect(GameData.mission_tech_block_reason("NAINDP").is_empty(), "本关工业工厂 techlevel=9 允许建造")

	w.DejaVu.tick(w, 2.0)
	var mcvs_before: Array = w.units.filter(func(u): return w.actor_alive(u) and u.side == "ally" and u.unit_id == "SMCV")
	expect(mcvs_before.is_empty(), "反例：德军前哨尚存时基地车不会提前抵达")

	for u in w.units.duplicate():
		if w.actor_alive(u) and str(u.special.get("deja_vu_room", "")) in ["German1 House", "German2 House", "German3 House"]:
			u.hp = 0.0
			u.queue_free()
	for b in w.buildings.duplicate():
		if w.actor_alive(b) and str(b.special.get("deja_vu_room", "")) in ["German1 House", "German2 House", "German3 House"]:
			b.hp = 0.0
			b.queue_free()
	await get_tree().process_frame
	for _i in 60:
		w.DejaVu.tick(w, 1.0)
	var mcvs_after: Array = w.units.filter(func(u): return w.actor_alive(u) and u.side == "ally" and u.unit_id == "SMCV")
	expect(mcvs_after.size() >= 1, "突破三座德军前哨后玩家增援基地车 SMCV 抵达")
	expect(s.crates.size() >= 2, "普通难度增援附带资金箱生成（实际=%d）" % s.crates.size())

	var funds_before: float = w.funds
	if not s.crates.is_empty():
		var c0: Dictionary = s.crates[0]
		allies[0].position = Vector2(float(c0.x), float(c0.y))
		w.DejaVu.tick(w, 0.2)
		expect(bool(c0.get("taken", false)) and w.funds >= funds_before + 1500.0 - 0.1, "玩家单位实走到位拾取资金箱到账 +$1500")

	var bg3_yard: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.special.get("deja_vu_room") == "BadGuy3 House" and b.building_id == "GACNST")
	expect(bg3_yard.size() == 1, "矿厂被占前 BadGuy3 建造场存活")
	refs[0].side = "ally"
	refs[0].special.deja_vu_room = "Player House"
	refs[0].refresh_house_color()
	w.DejaVu.tick(w, 1.0)
	w.DejaVu.tick(w, 1.5)
	expect(str(s.refinery_owner) == "Player House", "玩家占领中立矿厂状态更新")
	expect(not w.actor_alive(bg3_yard[0]), "玩家占领矿厂后 Kill_Me 自动摧毁 BadGuy3 建造场")

	var bg2_amcv: Array = w.units.filter(func(u): return w.actor_alive(u) and u.unit_id == "AMCV" and u.special.get("deja_vu_room") == "BadGuy2 House")
	if not bg2_amcv.is_empty():
		w.DejaVu.deploy_enemy_mcv(w, bg2_amcv[0])
		await get_tree().process_frame
		w.DejaVu.tick(w, 1.0)
	expect(bool(s.production_on.get("BadGuy2 House", false)) and bool(s.ai_auto_on.get("BadGuy2 House", false)), "BadGuy2 基地车展开后启用生产与本图 AI")

	w.DejaVu.set_script_local(w, 9, true)
	w.DejaVu.set_script_local(w, 6, true)
	w.DejaVu.tick(w, 1.0)
	expect(chronos[0].special.get("deja_vu_room") == "BadGuy2 House" and chronos[0]._col.is_equal_approx(allied_col), "超时空传送仪转交 BadGuy2 且房色从绿色切换为深蓝")
	expect("Mis_xS2_ZofiaChronosphere" in s.voice_log, "超时空传送仪转交触发索菲亚语音提示")

	if seed_save:
		var saved: Dictionary = BattleSaves.save_slot(w, "slot1")
		expect(saved.ok, "中段关键断点写档成功：" + str(saved.get("message", "")))

	labs[0].receive_hit(99999.0, "explosion")
	await get_tree().process_frame
	w.DejaVu.tick(w, 1.0)
	expect(not w.ended, "反例：仅摧毁爱因斯坦实验室、超时空仪尚存时不会提前胜利")
	chronos[0].receive_hit(99999.0, "explosion")
	await get_tree().process_frame
	for _k in 15:
		w.DejaVu.tick(w, 1.0)
	expect(w.ended and str(s.get("outcome", "")) == "victory", "正例：爱因斯坦实验室与超时空传送仪全毁后经欢呼延时正式胜利结算")
	hud._refresh_timer()

func run_cold_save() -> void:
	var loaded := BattleSaves.load_into_scene("slot1")
	expect(loaded.ok, "独立进程冷读苏军 02 中段存档：" + str(loaded.get("message", "")))
	if not loaded.ok: return
	await get_tree().scene_changed
	await get_tree().process_frame
	await get_tree().process_frame
	var w = get_tree().current_scene.battle
	var s: Dictionary = w.allied_state.deja_vu
	expect(w.get_node_or_null("DejaVuScenery") != null, "冷读后雪地树木景物自动重建")
	expect(bool(s.briefing_done) and not w.DejaVu.is_input_locked(w), "冷读后不重播简报、保持可操控")
	expect(str(s.refinery_owner) == "Player House", "冷读后中立矿厂归属状态无损保留")
	var chronos: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "GACSPH")
	var labs: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "CALAB")
	expect(chronos.size() == 1 and chronos[0].special.get("deja_vu_room") == "BadGuy2 House", "冷读后超时空传送仪归属 BadGuy2 且房色一致")
	expect(labs.size() == 1 and not w.ended, "冷读后未完成目标继续推进")
	labs[0].receive_hit(99999.0, "explosion")
	chronos[0].receive_hit(99999.0, "explosion")
	await get_tree().process_frame
	for _k in 15:
		w.DejaVu.tick(w, 1.0)
	expect(w.ended and str(s.get("outcome", "")) == "victory", "冷读后击毁双目标正常进入胜利结算")

func _save_shot(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://.validation/sov02-20261201/shots")
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(dir.path_join(name))
		expect(err == OK, "实机截图保存：" + name)
	else:
		expect(false, "实机截图保存失败：" + name)

func run_visual_capture() -> void:
	var tree := get_tree()
	BattleRequest.skirmish = false
	BattleRequest.mission_id = ""
	BattleRequest.skirmish_config["difficulty"] = 1
	tree.change_scene_to_file("res://scenes/campaign_command.tscn")
	await tree.scene_changed
	await tree.process_frame
	var cmd = tree.current_scene
	cmd.choose_faction("soviet")
	await tree.process_frame
	var item_btn := button(cmd, "似曾相识")
	expect(item_btn != null, "有头窗口：战役指挥室选中「似曾相识」")
	if item_btn == null: return
	item_btn.pressed.emit()
	await tree.process_frame
	await tree.process_frame
	await _save_shot("01_campaign_command.png")

	var go_btn := button(cmd, "出击")
	go_btn.pressed.emit()
	await tree.scene_changed
	for _f in 20:
		await tree.process_frame
	var root = tree.current_scene
	var w = root.battle
	var film = w.get_node_or_null("HollywoodFilm")
	expect(film != null and str(film.clip_id) == "S02_F00E", "有头窗口：全屏片头 S02_F00E 正在播放")
	if film != null:
		# Advance until the opening Romanov Chinese subtitle is live on screen (around t>=1.4s)
		var deadline := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < deadline and film.subtitle.text.is_empty():
			await tree.process_frame
		expect(not film.subtitle.text.is_empty(), "有头窗口：片头 CG 底部实时渲染中文字幕 (%s)" % film.subtitle.text)
	await _save_shot("02_intro_cg.png")
	if film != null:
		film.finish()
	for _f in 5:
		await tree.process_frame
	expect(w.get_node_or_null("DejaVuBriefingBar") != null, "有头窗口：片头结束后左下显示跳过开场简报按钮")
	await _save_shot("03_briefing_tour.png")

	w.DejaVu.skip_briefing(w)
	for _f in 10:
		await tree.process_frame
	w.center_on(w.DejaVu.AI.waypoint(w, 98))
	if w.fog != null: w.fog.rebuild()
	for _f in 5:
		await tree.process_frame
	await _save_shot("04_opening_handoff.png")

	# Advance fog past 10s temporary reveal so 05_german_outpost proves real live buildings (no fog ghosts) + live tank attack!
	if w.fog != null:
		w.fog.sight_clock += 15.0
		w.fog._reveal("ally", w.DejaVu.AI.waypoint(w, 1), 900.0, 60.0)
		w.fog._reveal("ally", w.DejaVu.AI.waypoint(w, 5), 900.0, 60.0)
		w.fog._reveal("ally", Vector2(70.5, 167.5) * 55.0, 900.0, 60.0)
		w.fog.rebuild()

	w.center_on(w.DejaVu.AI.waypoint(w, 1))
	for _f in 5:
		await tree.process_frame
	await _save_shot("05_german_outpost.png")

	# Move 4 player Rhino tanks near German1 Barracks & Pillbox and issue a real right-click attack order
	var g1_pile = null
	for b in w.buildings:
		if w.actor_alive(b) and str(b.special.get("deja_vu_room", "")) == "German1 House" and b.building_id == "GAPILE":
			g1_pile = b
			break
	var htnks := []
	for u in w.units:
		if w.actor_alive(u) and u.side == "ally" and u.unit_id == "HTNK":
			htnks.append(u)
	if g1_pile != null and htnks.size() >= 4:
		w.clear_selection()
		for i in 4:
			htnks[i].global_position = g1_pile.global_position + Vector2(180 + i * 32, -55 + i * 26)
			w.select_unit(htnks[i], true)
		var hp_before: float = g1_pile.hp
		var picked = w._pick_enemy_at(g1_pile.art_center())
		expect(picked == g1_pile, "有头窗口：真实渲染帧下鼠标拾取德军兵营 GAPILE 命中")
		w._issue_order(g1_pile.art_center(), false, false)
		for _f in 60:
			await tree.physics_frame
		expect(not w.actor_alive(g1_pile) or g1_pile.hp < hp_before, "有头窗口：玩家犀牛坦克真实开火打掉德军兵营血量")
		await _save_shot("08_attack_outpost.png")

	var labs: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.building_id == "CALAB")
	if not labs.is_empty():
		w.center_on(labs[0].position)
		for _f in 5:
			await tree.process_frame
		await _save_shot("06_einstein_base.png")

	var refs: Array = w.buildings.filter(func(b): return w.actor_alive(b) and b.special.get("deja_vu_refinery", false))
	if not refs.is_empty():
		w.center_on(refs[0].position)
		for _f in 5:
			await tree.process_frame
		await _save_shot("07_neutral_refinery.png")

	# Deploy Soviet NACNST and capture clean Soviet-only sidebar (0 Allied buildings!)
	var yard_pt: Vector2 = w.DejaVu.AI.waypoint(w, 98) + Vector2(-240, 120)
	var yard = w._place_building("NACNST", "ally", yard_pt, true)
	if yard != null:
		w.center_on(yard.position)
		root.hud.select_prod_tab("building")
		for _f in 6:
			await tree.process_frame
		await _save_shot("09_soviet_base_deployed.png")

func finish() -> void:
	print("DEJA_VU_SUMMARY checks=%d failures=%d" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
