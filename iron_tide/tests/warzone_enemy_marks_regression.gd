extends Node
## 无头回归测试：验证 SLG 战区 RTS 战场「每个战场敌人使用战役同款红色标记」完整闭环：
## 1) 纯野战（army_only）：CampaignObjectiveCanvas 挂在 layer=1，每个存活敌方单位均带 Color.TOMATO 战役同款菱形红标，
##    小地图同步无重影，敌军移动时投影点实时跟随，击杀后红标即时消失，战斗结束后清空。
## 2) 重装要塞（fortress）：存活敌军单位 + 要塞防塔/电厂均带 Color.TOMATO 红标，摧毁后逐个消失。
## 3) 总司令部（hq）：存活敌军单位 + 敌方基地建筑全带红标，核心建造厂标明「（总司令部）」，小地图无双层重影。
## 4) 撤离战（evacuate）：小地图同时保留绿色撤离区与全部敌方红标。
## 5) 隔离验证：非战区普通遭遇战保持无 CampaignObjectiveCanvas 且 CampaignMarks 返回空数组。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const CampaignMarks = preload("res://scripts/ui/campaign_objective_marks.gd")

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

func _alive_enemy_units(world) -> Array:
	var out: Array = []
	for u in world.units:
		if world.actor_alive(u) and u.side == "enemy" and u.embarked_in == null:
			out.append(u)
	return out

func _alive_enemy_buildings(world) -> Array:
	var out: Array = []
	for b in world.buildings:
		if world.actor_alive(b) and b.side == "enemy":
			out.append(b)
	return out

func _run_warzone_case(eng: Dictionary, verify_fn: Callable) -> void:
	var s := Warzone.state.duplicate(true)
	s.engagements = [eng]
	s.phase = "engagements"
	Warzone.commit(s)
	check(Warzone.launch_rts_battle(str(eng.id), 0), "启动战区战场：" + str(eng.title))
	var battle_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(battle_scene)
	await get_tree().process_frame
	await get_tree().process_frame
	verify_fn.call(battle_scene, battle_scene.battle, battle_scene.warzone_runtime)
	if not battle_scene.battle.ended:
		battle_scene.warzone_runtime.finish("evacuated")
	await get_tree().process_frame
	battle_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

func run() -> void:
	print("=== 开始验证战区 SLG 全敌战役同款红色标记专项回归 ===")
	Warzone.reset_campaign()
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130), "初始化卡斯蒂尔战区")

	# 1. 纯野战（stone_pass / army_only）：每个敌方单位带战役同款红标 + 移动同步 + 击杀消退 + 小地图无重影
	var eng_rail := {
		"id": "marks_pass_assault", "kind": "assault", "node": "stone_pass", "from_node": "south_mine",
		"legion_id": "legion_1", "enemy_ids": ["e_pass_watch"], "supply_status": "road",
		"fallback_node": "south_mine", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "攻坚：石门隘口", "resolved": false, "outcome": "", "summary": ""
	}
	await _run_warzone_case(eng_rail, func(scene, world, rt):
		var overlay: Node2D = world.campaign_mark_overlay
		var canvas: CanvasLayer = overlay.get_parent() if overlay != null else null
		check(overlay != null and canvas != null and canvas.name == "CampaignObjectiveCanvas" and canvas.layer == 1,
			"纯野战：已挂载 CampaignObjectiveCanvas（layer=1，位于世界与迷雾之上）")
		check(CampaignMarks.eligible(world), "纯野战：CampaignMarks.eligible 返回 true")

		var enemies := _alive_enemy_units(world)
		var eb := _alive_enemy_buildings(world)
		var world_marks := CampaignMarks.marks(world, false)
		var radar_marks := CampaignMarks.marks(world, true)
		check(eb.is_empty() and enemies.size() > 0, "纯野战：0 敌方建筑且存在 %d 个存活敌方单位" % enemies.size())
		check(world_marks.size() == enemies.size() and radar_marks.size() == enemies.size(),
			"纯野战：战役红标数量与存活敌方单位 1:1 对应（%d == %d）" % [world_marks.size(), enemies.size()])

		var all_tomato := true
		var marked_actors: Array = []
		for m: Dictionary in world_marks:
			if m.get("color") != Color.TOMATO or str(m.get("status", "")) != "active" or not str(m.get("title", "")).begins_with("消灭"):
				all_tomato = false
			marked_actors.append(m.get("actor"))
		var every_enemy_covered := true
		for eu in enemies:
			if not marked_actors.has(eu):
				every_enemy_covered = false
		check(all_tomato and every_enemy_covered, "纯野战：所有敌方单位均使用战役同款 Color.TOMATO 红标且标题为「消灭XXX」")

		# 核对小地图标记与无重影
		var mini_marks: Array = scene.hud.minimap.objective_marks()
		var mini_tomato := 0
		for mm: Dictionary in mini_marks:
			if mm.get("color") == Color.TOMATO:
				mini_tomato += 1
		check(rt.minimap_markers().is_empty() and mini_tomato == enemies.size() and mini_marks.size() == enemies.size(),
			"纯野战：小地图同步显示全部 %d 个红菱形且无重复旧敌军红点" % mini_tomato)

		# 验证敌军移动时红标坐标与屏幕投影点实时更新
		var target_u = enemies[0]
		var before_pt := CampaignMarks.screen_point(overlay, world, world_marks[0])
		target_u.position += Vector2(160.0, 90.0)
		var moved_marks := CampaignMarks.marks(world, false)
		var moved_mark: Dictionary = {}
		for m: Dictionary in moved_marks:
			if m.get("actor") == target_u:
				moved_mark = m
				break
		var after_pt := CampaignMarks.screen_point(overlay, world, moved_mark)
		check(not moved_mark.is_empty() and before_pt.distance_to(after_pt) > 5.0,
			"纯野战：敌军移动后红标位置与屏幕投影点实时同步（偏移 %.1fpx）" % before_pt.distance_to(after_pt))

		# 验证击杀 1 名敌军后红标即时减少 1 个
		target_u._dead = true
		target_u.hp = 0.0
		var after_kill := CampaignMarks.marks(world, false)
		var dead_still_present := after_kill.any(func(m): return m.get("actor") == target_u)
		check(after_kill.size() == enemies.size() - 1 and not dead_still_present,
			"纯野战：击杀 1 名敌军后红标即时移除（%d -> %d）" % [enemies.size(), after_kill.size()])

		# 验证全部击杀并结束战斗后红标清空
		for eu in _alive_enemy_units(world):
			eu._dead = true
			eu.hp = 0.0
		rt._process(0.5)
		check(world.ended and CampaignMarks.marks(world, false).is_empty(), "纯野战：战斗胜利结束后红标完全清空")
	)

	# 2. 重装要塞（east_bastion / fortress）：存活敌军 + 3 座要塞建筑全部带 Color.TOMATO 红标
	Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130)
	var eng_fort := {
		"id": "marks_fortress", "kind": "assault", "node": "east_bastion", "from_node": "mid_bastion",
		"legion_id": "legion_1", "enemy_ids": ["e_reserve"], "supply_status": "rail",
		"fallback_node": "mid_bastion", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "要塞攻坚：黑铁要塞", "resolved": false, "outcome": "", "summary": ""
	}
	await _run_warzone_case(eng_fort, func(_scene, world, _rt):
		var eu_cnt := _alive_enemy_units(world).size()
		var eb := _alive_enemy_buildings(world)
		var marks := CampaignMarks.marks(world, false)
		var b_marks := 0
		var u_marks := 0
		for m: Dictionary in marks:
			if m.get("color") != Color.TOMATO:
				continue
			if str(m.get("title", "")).begins_with("摧毁"):
				b_marks += 1
			elif str(m.get("title", "")).begins_with("消灭"):
				u_marks += 1
		check(eb.size() == 8 and b_marks == 8 and u_marks == eu_cnt and marks.size() == eb.size() + eu_cnt,
			"重装副大本营：8 座基地/防塔建筑（摧毁）+ %d 个守军单位（消灭）全带战役同款红标" % eu_cnt)
		eb[0]._dead = true
		eb[0].hp = 0.0
		check(CampaignMarks.marks(world, false).size() == eb.size() + eu_cnt - 1, "重装要塞：摧毁要塞建筑后对应红标即时移除")
	)

	# 3. 敌方总司令部（east_hq / hq）：所有敌方建筑与单位带红标，核心建筑带「（总司令部）」，小地图无重复
	Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130)
	var eng_hq := {
		"id": "marks_hq", "kind": "assault", "node": "east_hq", "from_node": "citadel_bridge",
		"legion_id": "legion_1", "enemy_ids": ["e_hq_guard"], "supply_status": "rail",
		"fallback_node": "citadel_bridge", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "总攻：铁幕战区司令部", "resolved": false, "outcome": "", "summary": ""
	}
	await _run_warzone_case(eng_hq, func(scene, world, rt):
		var eu_cnt := _alive_enemy_units(world).size()
		var eb_cnt := _alive_enemy_buildings(world).size()
		var marks := CampaignMarks.marks(world, false)
		var has_hq_title := marks.any(func(m): return m.get("color") == Color.TOMATO and str(m.get("title", "")).contains("（总司令部）"))
		var mini_marks: Array = scene.hud.minimap.objective_marks()
		check(marks.size() == eu_cnt + eb_cnt and has_hq_title,
			"敌方总司令部：%d 单位 + %d 建筑全部带红标，且核心建造厂注明「（总司令部）」" % [eu_cnt, eb_cnt])
		check(rt.minimap_markers().is_empty() and mini_marks.size() == marks.size(),
			"敌方总司令部：小地图标记数与红标总数严格一致（无旧单点重影）")
	)

	# 4. 战术撤离战（evacuate）：小地图保留绿色撤离区 + 全部敌方红标
	Warzone.start_new(WorldMap.FACTION_ALLIED, 20261130)
	var eng_evac := {
		"id": "marks_evac", "kind": "evacuate", "node": "iron_bridge", "from_node": "iron_bridge",
		"legion_id": "legion_1", "enemy_ids": ["e_raider"], "supply_status": "cut",
		"fallback_node": "north_depot", "has_base": false, "has_mobile_mcv": false, "mobile_mcv_id": "",
		"rts_budget": 0, "title": "战术撤离：铁河大桥", "resolved": false, "outcome": "", "summary": ""
	}
	await _run_warzone_case(eng_evac, func(scene, world, _rt):
		var eu_cnt := _alive_enemy_units(world).size()
		var mini_marks: Array = scene.hud.minimap.objective_marks()
		var has_green := mini_marks.any(func(m): return str(m.get("title", "")) == "战术撤离区")
		var red_cnt := 0
		for mm: Dictionary in mini_marks:
			if mm.get("color") == Color.TOMATO:
				red_cnt += 1
		check(has_green and red_cnt == eu_cnt and mini_marks.size() == eu_cnt + 1,
			"战术撤离战：小地图同时显示绿色撤离区与全部 %d 个敌方红标" % red_cnt)
	)

	# 5. 非战区普通遭遇战隔离验证：绝不误挂战役红标
	Warzone.reset_campaign()
	BattleRequest.reset()
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {
		"player_country": "usa",
		"enemy_country": "russia",
		"map_layout": "open",
		"starting_funds": 10000,
		"superweapons": false,
		"mcv_opening": false,
	})
	var skirmish_scene = load("res://scenes/battle.tscn").instantiate()
	add_child(skirmish_scene)
	await get_tree().process_frame
	await get_tree().process_frame
	check(skirmish_scene.battle.campaign_mark_overlay == null and not CampaignMarks.eligible(skirmish_scene.battle) and CampaignMarks.marks(skirmish_scene.battle, false).is_empty(),
		"普通遭遇战隔离验证：不创建 CampaignObjectiveCanvas，CampaignMarks 返回空数组")
	skirmish_scene.queue_free()
	BattleRequest.reset()
	await get_tree().process_frame

	print("=== 战区全敌红标回归结束：通过 %d / %d，失败 %d ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
