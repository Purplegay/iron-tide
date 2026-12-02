extends Node

var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failed += 1
	print("DISK ", ok, " ", label)

func _ready() -> void:
	var isolated := OS.get_environment("IRON_TIDE_DISK_TEST_USER").replace("\\", "/").to_lower()
	if isolated.is_empty() or not OS.get_user_data_dir().replace("\\", "/").to_lower().begins_with(isolated + "/"):
		push_error("Use an isolated APPDATA for this test.")
		get_tree().quit(2)
		return
	call_deferred("run")

func run() -> void:
	BattleRequest.configure_skirmish(MatchRules.RA2, {"map_size": 3200, "starting_funds": 20000, "fog_of_war": false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var world = screen.battle
	GM.god_mode = false
	GM.one_shot_kill = false
	GM.infinite_power = false
	var plant = world._place_building("NANRCT", "ally", Vector2(1800, 1600), true)
	var defense = world._place_building("TESLA", "ally", Vector2(2100, 1600), true)
	var factory = world._place_building("NAWEAP", "ally", Vector2(2100, 1900), true)
	var refinery = world._place_building("NAREFN", "ally", Vector2(1800, 1900), true)
	var disc = world.spawn_unit("DISK", "enemy", Vector2(1860, 1600))
	await get_tree().process_frame
	# The frozen scene does not advance the placement animation of instant buildings.
	defense._buildup_play = -1.0
	world._update_power()
	check(world.power_stats().produced > 0 and defense.is_operational() and is_equal_approx(world.power_build_factor(), 1.0), "基地原本供电充足")
	var plant_hp: float = plant.hp
	var warnings: Array[String] = []
	Events.battle_message.connect(func(text: String, _color: Color):
		if text.begins_with("镭射幽浮正在吸取电力"): warnings.append(text))
	disc.order_target(plant, false, false)
	check(disc._active_weapon().name == "DiskDrain", "核电站走汲取武器")
	disc._fire_shot(plant, true)
	world._update_power()
	check(plant.hp == plant_hp and world.side_power_blackout("ally"), "实际开火造成断电而不扣核电站血量")
	check(not defense.is_operational(), "依赖电力的磁暴线圈停工")
	check(is_equal_approx(world.power_build_factor(), world.POWER_MIN_LOW_SPEED), "电厂账面富余时生产仍按断电减速")
	check(world.power_stats().produced == 0 and "基地断电" in world.hud.power_sub.text, "实际 HUD 显示断电、有效供电为零")
	world.allied_state.blackout_ally = 10.0
	disc._fire_shot(plant, true)
	check(world.allied_state.blackout_ally == 10.0, "吸电不缩短更长的既有停电")
	check(warnings.size() == 1, "断电事件只在首次吸电时提示，不重复刷屏")
	world.allied_state.blackout_ally = 0.01
	world._process(0.02)
	check(not world.side_power_blackout("ally") and defense.is_operational() and is_equal_approx(world.power_build_factor(), 1.0), "停电自然结束后生产及防御恢复")
	check(world.power_stats().produced > 0 and not "基地断电" in world.hud.power_sub.text, "实际 HUD 清除断电提示")
	var factory_hp: float = factory.hp
	disc.order_target(factory, false, false)
	check(disc._active_weapon().name == "DiskLaser", "普通车厂走主激光")
	disc._fire_shot(factory, true)
	check(factory.hp < factory_hp and not world.side_power_blackout("ally"), "主激光实际扣车厂血量但不切断电网")
	var funds: float = world.funds_for("ally")
	var enemy_funds: float = world.funds_for("enemy")
	var refinery_hp: float = refinery.hp
	disc.order_target(refinery, false, false)
	check(disc._active_weapon().name == "DiskDrain", "苏军采矿场走汲取武器")
	disc._fire_shot(refinery, true)
	check(world.funds_for("ally") == funds - 50 and world.funds_for("enemy") == enemy_funds + 50, "实际开火从玩家转给敌方 50 资金")
	check(refinery.hp == refinery_hp and not world.side_power_blackout("ally"), "采矿场不掉血也不断电")
	check(world.hud._logs.back().node.text == "敌方镭射幽浮从我方采矿场偷走 50 资金。", "实际 HUD 日志显示偷款缘由和金额")
	world.funds = 12.0
	GM.infinite_funds = true
	disc._fire_shot(refinery, true)
	GM.infinite_funds = false
	check(world.funds_for("ally") == 0 and world.funds_for("enemy") == enemy_funds + 62, "免费购买开关不使偷款凭空造钱，余额不足只偷实有数")
	var last_log = world.hud._logs.back().node
	disc._fire_shot(refinery, true)
	check(world.funds_for("enemy") == enemy_funds + 62 and world.hud._logs.back().node == last_log, "空余额不转账也不追加提示")
	var enemy_refinery = world._place_building("NAREFN", "enemy", Vector2(1800, 2200), true)
	var friendly_disc = world.spawn_unit("DISK", "ally", Vector2(1860, 2200))
	friendly_disc.order_target(enemy_refinery, false, false)
	friendly_disc._fire_shot(enemy_refinery, true)
	check(world.funds_for("ally") == 50 and world.funds_for("enemy") == enemy_funds + 12 and world.hud._logs.back().node.text == "镭射幽浮从敌方采矿场偷到 50 资金。", "玩家幽浮偷款反向转账并显示收入")

	# --- 原版 DISKRAY 特效、飞行悬停与多机/尤里AI防卡死回归 ---
	const DiskDrain = preload("res://scripts/units/disk_drain.gd")
	var ray_art: Dictionary = RA2Art.fx("DISKRAY")
	check(not ray_art.is_empty() and int(ray_art.get("count", 0)) == 4 and str(ray_art.get("sound", "")) == "FloatingDiscStealLoop", "原版 DISKRAY 四帧动画与吸取循环音效已加载")
	var fx_node = friendly_disc.get_meta(DiskDrain.FX_META, null)
	check(is_instance_valid(fx_node) and fx_node is DiskDrain.DiskRayFx and fx_node.z_index == DepthLayers.AIR - 1, "吸取建筑时挂载持续 DISKRAY 光环锥特效（位于建筑之上、飞碟之下）")
	check(DiskDrain.drainer_of(enemy_refinery, world) == friendly_disc, "建筑记录唯一吸取者引用")
	var second_ally_disc = world.spawn_unit("DISK", "ally", Vector2(1900, 2200))
	check(not DiskDrain.can_drain(second_ally_disc, enemy_refinery) and second_ally_disc._weapon_for_target(enemy_refinery).name == "DiskLaser", "已有幽浮吸取时第二台不重复走汲取，回退主激光")
	# 快照存读档恢复 DISKRAY 特效
	var snap = BattleSaves.Snapshot.new()
	var saved: Dictionary = snap.capture(world)
	check(snap.error.is_empty(), "吸取状态下快照序列化零错误: " + snap.error)
	snap.restore(world, saved)
	var restored_ally_discs: Array = world.units.filter(func(u): return world.actor_alive(u) and u.side == "ally" and u.unit_id == "DISK" and u.special.has(DiskDrain.TARGET_KEY))
	check(restored_ally_discs.size() == 1 and is_instance_valid(restored_ally_discs[0].get_meta(DiskDrain.FX_META, null)), "读档后自动重建 DISKRAY 持续吸取特效")
	restored_ally_discs[0].order_move(Vector2(2100, 2400), false)
	check(not restored_ally_discs[0].special.has(DiskDrain.TARGET_KEY) and not restored_ally_discs[0].has_meta(DiskDrain.FX_META), "幽浮下令移动后立即停止吸取并释放 DISKRAY 特效")

	# 飞行接近与悬停吸取：距电厂 320px 处下令攻击，不再卡在 385px 外围发呆
	for u in world.units.duplicate():
		if is_instance_valid(u):
			world.units.erase(u)
			u.free()
	for b in world.buildings.duplicate():
		if is_instance_valid(b):
			world.buildings.erase(b)
			b.free()
	world.allied_state.erase("blackout_ally")
	var test_plant = world._place_building("GAPOWR", "ally", Vector2(1200, 1200), true)
	var test_ref = world._place_building("GAREFN", "ally", Vector2(1520, 1200), true)
	var test_def = world._place_building("ATESLA", "ally", Vector2(1200, 1520), true)
	var test_fac = world._place_building("GAWEAP", "ally", Vector2(1520, 1520), true)
	for b in [test_plant, test_ref, test_def, test_fac]: b._buildup_play = -1.0
	var approach_disc = world.spawn_unit("DISK", "enemy", Vector2(1200, 880))
	approach_disc.process_mode = Node.PROCESS_MODE_ALWAYS
	approach_disc.set_process(false)
	approach_disc.set_physics_process(false)
	approach_disc.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	approach_disc.logistics.air_lift = 1.0
	await get_tree().physics_frame
	approach_disc.order_target(test_plant, false, false)
	for _tick in 90:
		approach_disc._physics_process(1.0 / 15.0)
	check(approach_disc.position.distance_to(test_plant.position) <= 24.0, "幽浮从 320px 外主动飞到电厂正上方悬停")
	check(DiskDrain.is_draining(approach_disc, world) and world.side_power_blackout("ally"), "幽浮飞抵电厂正上方后自动启动吸电并挂出 DISKRAY")
	check(is_instance_valid(approach_disc.get_meta(DiskDrain.FX_META, null)), "自然飞抵吸电后存在持续 DISKRAY 特效节点")

	# 尤里 AI 原生 3 台 UFO 编队（Yuri Disc - H1，脚本 [0, 9] 攻击电厂 + [49, 0]）：
	# 3 台 UFO 自动分散到电厂、采矿场、光棱塔，不同时吸同一建筑且不卡 180s 超时
	world.allied_state.erase("blackout_ally")
	DiskDrain.stop(approach_disc)
	world.units.erase(approach_disc)
	approach_disc.free()
	var yuri_ai = world.skirmish_ai
	yuri_ai.enemy_base = "yuri"
	var disc1 = world.spawn_unit("DISK", "enemy", Vector2(1180, 1180))
	var disc2 = world.spawn_unit("DISK", "enemy", Vector2(1210, 1180))
	var disc3 = world.spawn_unit("DISK", "enemy", Vector2(1240, 1180))
	for d in [disc1, disc2, disc3]:
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		d.set_process(false)
		d.set_physics_process(false)
		d.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
		d.logistics.air_lift = 1.0
		d.special["yr_skirmish_team"] = "yr_disk_test"
	await get_tree().physics_frame
	const Retail = preload("res://scripts/world/retail_skirmish.gd")
	const Orders = preload("res://scripts/world/retail_team_orders.gd")
	var team_job := {"team": "05FC075C-G", "trigger": "05FC075C-G", "members": [disc1, disc2, disc3], "step": 2, "age": 0.0, "active": true, "success": false}
	for tick in 150:
		if tick % 15 == 0:
			Orders.advance(yuri_ai, "yr_disk_test", team_job, 1.0, Retail)
			world.ai_dispatch.pump(world)
		for d in [disc1, disc2, disc3]:
			d._physics_process(1.0 / 15.0)
	var drained_sites := {}
	for d in [disc1, disc2, disc3]:
		var tgt = d.special.get(DiskDrain.TARGET_KEY)
		if is_instance_valid(tgt): drained_sites[tgt] = true
	check(drained_sites.size() == 3, "尤里 AI 三台幽浮自动分散吸取三座不同建筑（实际=%d）" % drained_sites.size())
	check(team_job.success and float(team_job.get("elapsed", 999.0)) == 0.0, "尤里 AI 幽浮队建立吸取后标记成功且不卡 180s 超时")

	# 仅剩 1 座电厂 + 1 座车厂时，第 2 台 AI 幽浮自动换用主激光打车厂而不卡死
	for b in [test_ref, test_def]:
		world.buildings.erase(b)
		b.free()
	var fac_hp_before: float = test_fac.hp
	for tick in 150:
		if tick % 15 == 0:
			Orders.advance(yuri_ai, "yr_disk_test", team_job, 1.0, Retail)
			world.ai_dispatch.pump(world)
		for d in [disc1, disc2, disc3]:
			d._physics_process(1.0 / 15.0)
	var plant_drainers := [disc1, disc2, disc3].filter(func(d): return is_same(d.special.get(DiskDrain.TARGET_KEY), test_plant))
	check(plant_drainers.size() == 1, "仅剩一座可吸建筑时只有一台幽浮吸取，不扎堆双吸")
	check(test_fac.hp < fac_hp_before, "其余 AI 幽浮自动切换主激光攻击车厂而非卡住")

	# 非编队自由索敌（遭遇战常规波次）：2 台 AI 幽浮共同进攻双可吸建筑时自动分摊目标
	for d in [disc1, disc2, disc3]:
		DiskDrain.stop(d)
		world.units.erase(d)
		d.free()
	var test_ref2 = world._place_building("GAREFN", "ally", Vector2(1460, 1200), true)
	test_ref2._buildup_play = -1.0
	var free1 = world.spawn_unit("DISK", "enemy", Vector2(1240, 1020))
	var free2 = world.spawn_unit("DISK", "enemy", Vector2(1290, 1020))
	for d in [free1, free2]:
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		d.set_process(false)
		d.set_physics_process(false)
		d.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
		d.logistics.air_lift = 1.0
	await get_tree().physics_frame
	for d in [free1, free2]:
		d.order_move(Vector2(1320, 1200), true)
	for _tick in 150:
		for d in [free1, free2]:
			d._physics_process(1.0 / 15.0)
	var free_targets := {}
	for d in [free1, free2]:
		var tgt = d.special.get(DiskDrain.TARGET_KEY)
		if is_instance_valid(tgt): free_targets[tgt] = true
	check(free_targets.size() == 2, "自由进攻波两台 AI 幽浮自动分散吸取两座不同建筑（实际=%d）" % free_targets.size())

	# 悬停防抖回归：DISK 读取原版 JumpjetNoWobbles=yes / JumpjetHeight=750，悬停时高度严格稳定，且 _wobble_freq 按每秒次计算
	check(free1.flight.no_wobbles and is_equal_approx(free1.flight.height, 750.0) and is_equal_approx(free1.flight._wobble_freq, 0.1 * TAU), "幽浮加载原版 JumpjetNoWobbles=yes、高度 750 与每秒晃动频率")
	var steady_lift: float = free1._visual_lift()
	var max_delta := 0.0
	for _tick in 45:
		free1._anim += 1.0 / 15.0
		max_delta = maxf(max_delta, absf(free1._visual_lift() - steady_lift))
	check(max_delta < 0.0001 and is_equal_approx(steady_lift, 750.0 * free1.flight.HEIGHT_PIXEL), "幽浮悬停期间视觉高度恒定无上下抖动")
	# 750 高度坠毁与其余 jumpjet 单位晃动频率回归
	world.paused = false
	world.ended = false
	get_tree().paused = false
	var victim_tank = world.spawn_unit("MTNK", "ally", free1.position + Vector2(12, 0))
	var victim_hp: float = victim_tank.hp
	free1.receive_hit(100000)
	var disc_wreck = null
	for c in world.projectiles_root.get_children():
		if c is Projectile and c.splinters.get("hull_id") == "DISK":
			disc_wreck = c
			break
	check(disc_wreck != null and is_equal_approx(float(disc_wreck.splinters.height), steady_lift), "幽浮 750 高度被击毁后按实际巡航高度起坠")
	if disc_wreck != null:
		disc_wreck._physics_process(0.86)
		check(float(disc_wreck.splinters.height) > 0.0 and float(disc_wreck.splinters.height) < steady_lift, "幽浮坠毁 0.86s 时处于半空旋转下降阶段")
		disc_wreck._physics_process(3.0)
		check(disc_wreck._detonated and victim_tank.hp < victim_hp, "幽浮 750 高度坠毁在 3.0s 内触地引爆并伤害地面目标")
	var zep_unit = world.spawn_unit("ZEP", "ally", Vector2(1600, 1400))
	var jj_unit = world.spawn_unit("JUMPJET", "ally", Vector2(1650, 1400))
	var schp_unit = world.spawn_unit("SCHP", "ally", Vector2(1700, 1400))
	var shad_unit = world.spawn_unit("SHAD", "ally", Vector2(1750, 1400))
	jj_unit.logistics.air_lift = 1.0
	jj_unit._seed = 0
	jj_unit._anim = 0.6
	check(zep_unit.flight.no_wobbles and is_equal_approx(zep_unit.flight.height, 750.0), "基洛夫保持 JumpjetNoWobbles=yes 与高度 750")
	check(jj_unit.flight.no_wobbles and is_equal_approx(jj_unit._visual_lift(), 500.0 * jj_unit.flight.HEIGHT_PIXEL + 2.5), "火箭飞行兵保留专属 2.4s 柔和悬停摆动")
	check(not schp_unit.flight.no_wobbles and is_equal_approx(schp_unit.flight._wobble_freq, 0.01 * TAU) and not shad_unit.flight.no_wobbles and is_equal_approx(shad_unit.flight._wobble_freq, 0.01 * TAU), "武直与夜鹰按每秒摆动频率计算且不再被放大 15 倍")

	Ra2Sfx.stop_all()
	Music.stop()
	Music.player.stream = null
	print("DISK checks=", checks, " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)
