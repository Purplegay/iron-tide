extends Node
## 无头回归测试：验证 SLG 战区 RTS 战场中「敌人只有军队时不生成兵营与其他建筑」的完整闭环：
## 1) 普通节点进攻（rail_hub）→ army_only：0 敌方建筑、0 敌方资金、禁用 SkirmishAI 建厂爆兵、不误判速胜、全歼敌军才胜利
## 2) 未来公司野区/骚扰军团（futuretech）→ army_only：0 敌方建筑、0 资金
## 3) 敌方主动来袭防守战（defend_bridge）→ army_only：0 敌方建筑、0 资金
## 4) 断供战术撤离战（evacuate）→ army_only：0 敌方建筑、0 资金
## 5) 敌方重装要塞（fortress / east_bastion）→ 0 建造厂/兵营/战车厂/精炼厂，仅 2 座要塞防塔 + 1 座配套电厂，需歼灭守军并拔塔才胜
## 6) 敌方总司令部（hq / east_hq）→ 保留完整总司令部基地并标记 enemy_hq 目标

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")

var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("[FAIL] " + label)
	else:
		print("[PASS] " + label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func _enemy_buildings(world) -> Array:
	var out: Array = []
	for b in world.buildings:
		if is_instance_valid(b) and not b.is_dead() and not b.is_queued_for_deletion() and b.side == "enemy":
			out.append(b)
	return out

func _run_rts_case(eng: Dictionary, verify_fn: Callable) -> void:
	var s := Warzone.state.duplicate(true)
	s.engagements = [eng]
	s.phase = "engagements"
	Warzone.commit(s)
	check(Warzone.launch_rts_battle(str(eng.id), 0), "启动测试战场：" + str(eng.title))
	var battle_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(battle_scene)
	await get_tree().process_frame
	await get_tree().process_frame
	verify_fn.call(battle_scene.battle, battle_scene.warzone_runtime)
	if not battle_scene.battle.ended:
		battle_scene.warzone_runtime.finish("evacuated")
	await get_tree().process_frame
	battle_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

func run() -> void:
	print("=== 开始验证 SLG 敌方纯军队无兵营与其他建筑专项回归 ===")
	Warzone.reset_campaign()
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130), "初始化卡斯蒂尔战区")

	# 1. 野外无基地节点进攻（石门隘口 stone_pass）：敌人只有军队 → 0 敌方建筑，推进帧不误判速胜，全歼敌军后正常判定胜利
	var eng_pass := {
		"id": "case_pass_assault", "kind": "assault", "node": "stone_pass", "from_node": "south_mine",
		"legion_id": "legion_1", "enemy_ids": ["e_pass_watch"], "supply_status": "road",
		"fallback_node": "south_mine", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "攻坚：石门隘口", "resolved": false, "outcome": "", "summary": ""
	}
	var prev_pass := Rules.preview_auto_resolve(Warzone.state, eng_pass)
	check(str(prev_pass.get("enemy_base_mode", "")) == "army_only" and str(prev_pass.get("rts_mode", "")).contains("无基地建筑"), "战前简报正确预告野外节点敌方为野战军队（无基地建筑）")
	await _run_rts_case(eng_pass, func(world, rt):
		var eb := _enemy_buildings(world)
		check(eb.is_empty(), "野外节点进攻（stone_pass）：敌方 0 建筑（无兵营/建造厂/战车厂/精炼厂/电厂/防塔）")
		check(is_equal_approx(float(world.enemy_funds), 0.0) and (world.skirmish_ai == null or not world.skirmish_ai.is_processing()), "野外节点进攻：敌方资金为 0 且关闭 SkirmishAI 建厂爆兵")
		rt._process(0.5)
		rt._process(2.5)
		check(not world.ended and rt.enemy_base_mode == "army_only" and not rt.enemy_has_hq_target, "野外节点 0 敌方建筑推进多帧不误判速胜")
		check(rt.alive_enemy_units().size() > 0, "野外节点正常生成大地图编制的敌方守军")
		for eu in rt.alive_enemy_units():
			eu._dead = true
			eu.hp = 0.0
		rt._process(0.5)
		check(world.ended and str(world.allied_state.get("warzone_outcome", "")) == "victory", "歼灭全部敌方野战部队后准确判定胜利")
	)

	# 2. 未来公司野区卫队（futuretech）：只有军队 → 0 敌方建筑
	Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130)
	var ft_force: Dictionary = {}
	for ef: Dictionary in Warzone.state.enemy_forces:
		if str(ef.get("faction", "")) == WorldMap.FACTION_FUTURETECH and not ef.units.is_empty():
			ft_force = ef
			break
	check(not ft_force.is_empty(), "找到初始未来公司野区卫队用于实测")
	var eng_ft := {
		"id": "case_ft_wild", "kind": "assault", "node": str(ft_force.node), "from_node": "west_hq",
		"legion_id": "legion_2", "enemy_ids": [str(ft_force.id)], "supply_status": "road",
		"fallback_node": "west_hq", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "清剿未来公司野区卫队", "resolved": false, "outcome": "", "summary": ""
	}
	await _run_rts_case(eng_ft, func(world, rt):
		check(_enemy_buildings(world).is_empty() and is_equal_approx(float(world.enemy_funds), 0.0) and rt.enemy_base_mode == "army_only", "未来公司野区卫队战斗：0 敌方建筑、0 资金")
	)

	# 3. 敌军主动来袭防守战（defend_bridge）：来袭敌军只有军队 → 0 敌方建筑
	var eng_def := {
		"id": "case_defend", "kind": "defend_bridge", "node": "iron_bridge", "from_node": "iron_bridge",
		"legion_id": "legion_1", "enemy_ids": ["e_raider"], "supply_status": "rail",
		"fallback_node": "north_depot", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "防御反击：铁河大桥", "resolved": false, "outcome": "", "summary": ""
	}
	await _run_rts_case(eng_def, func(world, rt):
		check(_enemy_buildings(world).is_empty() and is_equal_approx(float(world.enemy_funds), 0.0) and rt.enemy_base_mode == "army_only", "敌军来袭防守战（defend_bridge）：0 敌方兵营与其他建筑、0 资金")
	)

	# 4. 断供撤离战（evacuate）：追击敌军只有军队 → 0 敌方建筑
	var eng_evac := {
		"id": "case_evac", "kind": "evacuate", "node": "iron_bridge", "from_node": "iron_bridge",
		"legion_id": "legion_1", "enemy_ids": ["e_raider"], "supply_status": "cut",
		"fallback_node": "north_depot", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "战术撤离：铁河大桥", "resolved": false, "outcome": "", "summary": ""
	}
	await _run_rts_case(eng_evac, func(world, rt):
		check(_enemy_buildings(world).is_empty() and is_equal_approx(float(world.enemy_funds), 0.0) and rt.enemy_base_mode == "army_only", "战术撤离战（evacuate）：0 敌方建筑、0 资金")
	)

	# 5. 敌方重装要塞副大本营（forward_base / east_bastion）：前线防塔网 + 中军兵营/车厂 + 后排副建造厂/双电厂
	var eng_fort := {
		"id": "case_fortress", "kind": "assault", "node": "east_bastion", "from_node": "mid_bastion",
		"legion_id": "legion_1", "enemy_ids": ["e_reserve"], "supply_status": "rail",
		"fallback_node": "mid_bastion", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "要塞攻坚：黑铁要塞", "resolved": false, "outcome": "", "summary": ""
	}
	await _run_rts_case(eng_fort, func(world, rt):
		var eb := _enemy_buildings(world)
		var prod_cnt := 0
		var fort_def_cnt := 0
		var has_core := false
		for b in eb:
			if not str(b.special.get("warzone_enemy_prod", "")).is_empty():
				prod_cnt += 1
			if bool(b.special.get("warzone_enemy_fort_def", false)):
				fort_def_cnt += 1
			if bool(b.special.get("warzone_enemy_base_core", false)):
				has_core = true
		check(rt.enemy_base_mode == "forward_base" and has_core and prod_cnt == 2 and fort_def_cnt == 3 and eb.size() == 8, "敌方重装副大本营（east_bastion）：副建造厂 + 兵营 + 战车厂 + 3 座防塔 + 2 座电厂（总计 %d 座）" % eb.size())
		# 仅清敌军部队时，因还有生产设施与防塔，不应提前判胜；拔除军营/车厂与防塔后判胜
		for eu in rt.alive_enemy_units():
			eu._dead = true
			eu.hp = 0.0
		rt._process(0.5)
		check(not world.ended, "副大本营守军全灭但兵营/防塔尚存时继续战斗，不提前判胜")
		for pb in rt._alive_enemy_prod_buildings():
			pb._dead = true
			pb.hp = 0.0
		for fb in rt._alive_enemy_defense_buildings():
			fb._dead = true
			fb.hp = 0.0
		rt._process(0.5)
		check(world.ended and str(world.allied_state.get("warzone_outcome", "")) == "victory", "歼灭守军并拔除全部军营/车厂与防塔后判定胜利")
	)

	# 6. 敌方总司令部（hq / east_hq）：保留完整总司令部基地并标记 enemy_hq 目标
	Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130)
	var eng_hq := {
		"id": "case_hq", "kind": "assault", "node": "east_hq", "from_node": "citadel_bridge",
		"legion_id": "legion_1", "enemy_ids": ["e_hq_guard"], "supply_status": "rail",
		"fallback_node": "citadel_bridge", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "总攻：铁幕战区司令部", "resolved": false, "outcome": "", "summary": ""
	}
	await _run_rts_case(eng_hq, func(world, rt):
		var eb := _enemy_buildings(world)
		check(rt.enemy_base_mode == "hq" and rt.enemy_has_hq_target and rt._tagged_building("enemy_hq") != null and eb.size() >= 5, "敌方总司令部（east_hq）：保留完整总司令部基地（%d 座建筑）并标记核心指挥部目标" % eb.size())
	)

	Warzone.reset_campaign()
	print("=== 专项回归结束：通过 %d / %d，失败 %d ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
