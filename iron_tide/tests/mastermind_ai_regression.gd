extends Node

const TacticalTargeting = preload("res://scripts/core/tactical_targeting.gd")
const HeadGamesWeapons = preload("res://scripts/units/head_games_weapons.gd")
const SkirmishOperations = preload("res://scripts/world/skirmish_operations.gd")

var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failed += 1
	print(("通过：" if ok else "失败：") + label)

func _ready() -> void:
	run.call_deferred()

func _reveal_all(world: Battle) -> void:
	if world.fog == null: return
	for side_key in world.fog.visible_cells.keys():
		var cells: PackedByteArray = world.fog.visible_cells[side_key]
		cells.fill(1)
		world.fog.visible_cells[side_key] = cells

func run() -> void:
	var tree := get_tree()
	reparent(tree.root)
	var menu = load("res://scenes/campaign_command.tscn").instantiate()
	tree.root.add_child(menu)
	for btn in menu.find_children("*", "Button", true, false):
		if btn.text == "苏军战役": btn.pressed.emit(); break
	for btn in menu.find_children("*", "Button", true, false):
		if btn.text == "首脑游戏": btn.pressed.emit(); break
	var launch: Array = menu.page.find_children("*", "Button", true, false).filter(func(b): return b.text == "出击")
	check(menu.mission.get("id") == "yr_head_games" and not launch.is_empty(), "打开首脑游戏战场")
	if failed:
		tree.quit(1)
		return
	launch[0].pressed.emit()
	await tree.scene_changed
	var world: Battle = tree.current_scene.battle
	world.paused = true
	_reveal_all(world)

	var p := Vector2(2600, 2600)
	var mind: Unit = world.spawn_unit("MIND", "ally", p)
	check(mind != null and mind.attack_range > 0.0, "成功生成玩家脑车")
	if failed:
		tree.quit(1)
		return

	# 1. 高价值目标优先索敌（满血重型载具 >> 残血载具 >> 贴脸残血/满血步兵）
	var r := mind.attack_range
	var foe_e1_low: Unit = world.spawn_unit("E1", "enemy", p + Vector2(r * 0.20, 0))
	var foe_e1_full: Unit = world.spawn_unit("E1", "enemy", p + Vector2(r * 0.30, 15))
	var foe_htnk_low: Unit = world.spawn_unit("HTNK", "enemy", p + Vector2(r * 0.45, -15))
	var foe_htnk_full: Unit = world.spawn_unit("HTNK", "enemy", p + Vector2(r * 0.65, 20))
	var foe_apoc_full: Unit = world.spawn_unit("APOC", "enemy", p + Vector2(r * 0.85, -20))
	foe_e1_low.hp = foe_e1_low.max_hp * 0.15
	foe_htnk_low.hp = foe_htnk_low.max_hp * 0.12

	mind._refresh_target()
	check(mind.attack_target == foe_apoc_full, "射程内优先锁满血天启而非贴脸残血大兵")

	# 控下第 1 个（APOC）后，下一次应选满血犀牛而非残血犀牛或大兵
	mind._fire_shot(foe_apoc_full, true)
	mind._refresh_target()
	check(mind.attack_target == foe_htnk_full, "控完天启后优先锁满血犀牛而非残血犀牛/步兵")

	# 控下第 2 个（满血犀牛）后，测试星级优先级：精英灰熊 > 同距离新兵灰熊
	mind._fire_shot(foe_htnk_full, true)
	var foe_mtnk_rookie: Unit = world.spawn_unit("MTNK", "enemy", p + Vector2(-r * 0.55, 0))
	var foe_mtnk_elite: Unit = world.spawn_unit("MTNK", "enemy", p + Vector2(-r * 0.55, 24))
	foe_mtnk_elite.veteran_level = 2
	var score_rookie := TacticalTargeting.score_at_distance(mind, foe_mtnk_rookie, mind.weapon, null, r * 0.55)
	var score_elite := TacticalTargeting.score_at_distance(mind, foe_mtnk_elite, mind.weapon, null, r * 0.55)
	check(score_elite > score_rookie, "同型同距载具优先精英星级目标")

	# 验证射程外得分不超过剪枝上界，且射程内大兵优先于射程外天启
	var far_apoc: Unit = world.spawn_unit("APOC", "enemy", p + Vector2(r * 1.45, 0))
	var far_score := TacticalTargeting.score_at_distance(mind, far_apoc, mind.weapon, null, r * 1.45)
	var near_e1_score := TacticalTargeting.score_at_distance(mind, foe_e1_full, mind.weapon, null, r * 0.30)
	check(far_score <= TacticalTargeting.OUTSIDE_RANGE_SCORE_CEILING and near_e1_score > far_score, "射程外脑车得分严格受剪枝上界约束，且射程内优先于射程外")

	# 控下第 3 个（精英灰熊）到达安全上限 3
	mind._fire_shot(foe_mtnk_elite, true)
	check(AlliedAbilities.active_mind_links_count(mind) == AlliedAbilities.MASTERMIND_SAFE_LINKS, "已控制满 3 个单位")

	# 2. 控满 3 个后，玩家脑车自动索敌 / 攻击移动 / 自由开火 / 自动反击全部停手，不过载自爆
	mind.attack_target = foe_mtnk_rookie
	mind.attack_ordered = false
	mind.fire_stance = "free"
	mind.attack_move = true
	mind._return_timer = 3.0
	mind.special.retaliation_target = foe_mtnk_rookie
	check(not mind._weapon_target_valid(foe_mtnk_rookie), "控满 3 个时未手动指定禁止自动开火")
	mind._refresh_target()
	check(mind.attack_target == null, "控满 3 个时自动索敌、攻击移动和自动反击均停手")

	var hp_before := mind.hp
	HeadGamesWeapons.tick(mind, 2.0)
	check(is_equal_approx(mind.hp, hp_before), "控满 3 个安全运行 2 秒无过载掉血")

	# 3. 玩家手动右键点选第 4 个目标允许过载；控完第 4 个后立刻停手不自动控第 5 个
	check(mind.attack_domain_valid(foe_mtnk_rookie), "控满 3 个时玩家仍可手动选中第 4 个敌方目标")
	mind.order_target(foe_mtnk_rookie, false, false)
	check(mind.attack_ordered and mind.attack_target == foe_mtnk_rookie and mind._weapon_target_valid(foe_mtnk_rookie), "玩家手动指定第 4 个目标允许过载开火")
	mind._fire_shot(foe_mtnk_rookie, true)
	check(foe_mtnk_rookie.side == "ally" and AlliedAbilities.active_mind_links_count(mind) == 4, "玩家手动成功过载控制第 4 个目标")
	mind._refresh_target()
	check(not mind.attack_ordered and mind.attack_target == null, "手动过载完第 4 个后恢复停手，不会继续自动控第 5 个")
	var hp_overload_before := mind.hp
	HeadGamesWeapons.tick(mind, 1.0)
	check(mind.hp < hp_overload_before, "过载 4 个单位时正常触发原版过载掉血")

	# 4. 释放/阵亡导致链接降回 2 个时，自动索敌立刻恢复并挑最高价值剩余目标
	foe_mtnk_rookie._die()
	foe_mtnk_elite._die()
	check(AlliedAbilities.active_mind_links_count(mind) == 2, "两名受控单位阵亡后实时有效链接降为 2")
	mind._refresh_target()
	check(mind.attack_target == foe_htnk_low, "链接低于 3 后自动恢复索敌并挑剩余最高价值单位")

	# 5. 电脑 AI 脑车：控满 3 个全面拦截（含显式 AI 指令），且遭遇战 preferred 优先挑高价值健康载具
	var p2 := Vector2(3600, 2600)
	var ai_mind: Unit = world.spawn_unit("MIND", "enemy", p2)
	var ally_bldg: Building = world._place_building("GAPOWR", "ally", p2 + Vector2(120, 0), true)
	var ally_e1_low: Unit = world.spawn_unit("E1", "ally", p2 + Vector2(90, 20))
	ally_e1_low.hp = ally_e1_low.max_hp * 0.2
	var ally_apoc: Unit = world.spawn_unit("APOC", "ally", p2 + Vector2(180, -20))
	var ally_t1: Unit = world.spawn_unit("MTNK", "ally", p2 + Vector2(160, 50))
	var ally_t2: Unit = world.spawn_unit("MTNK", "ally", p2 + Vector2(160, -60))
	var ally_t3: Unit = world.spawn_unit("MTNK", "ally", p2 + Vector2(160, 90))
	var ally_t4: Unit = world.spawn_unit("HTNK", "ally", p2 + Vector2(140, -90))
	_reveal_all(world)

	var preferred_target = SkirmishOperations.preferred(null, ai_mind, [ally_bldg, ally_e1_low, ally_apoc, ally_t1])
	check(preferred_target == ally_apoc, "电脑 AI 调度 preferred 为脑车跳过建筑/残血大兵，优先挑满血天启")

	ai_mind._fire_shot(ally_t1, true)
	ai_mind._fire_shot(ally_t2, true)
	ai_mind._fire_shot(ally_t3, true)
	check(AlliedAbilities.active_mind_links_count(ai_mind) == 3, "电脑 AI 脑车控满 3 个单位")
	check(not ai_mind.attack_domain_valid(ally_t4), "电脑 AI 脑车控满 3 个后 attack_domain_valid 拒绝第 4 个目标")
	ai_mind.order_target(ally_t4, false, false)
	check(not ai_mind._weapon_target_valid(ally_t4), "电脑 AI 脑车即使被脚本下达 order_target 也禁止过载第 4 个")
	ai_mind._refresh_target()
	check(not ai_mind.attack_ordered and ai_mind.attack_target == null, "电脑 AI 脑车刷新后自动撤销超限攻击命令")
	var ai_hp_before := ai_mind.hp
	HeadGamesWeapons.tick(ai_mind, 2.0)
	check(is_equal_approx(ai_mind.hp, ai_hp_before), "电脑 AI 脑车控满 3 个持续运行无自爆掉血")

	print("脑车 AI 回归：%d/%d 通过" % [checks - failed, checks])
	tree.quit(int(failed > 0))
