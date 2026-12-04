extends Node
const ReactorBlast := preload("res://scripts/buildings/ra3_reactor_blast.gd")
const Ra3StageFx := preload("res://scripts/world/ra3_stage_ra3_fx.gd")
const ProtocolFx := preload("res://scripts/units/ra3_protocol_fx.gd")

class RingProbe extends RefCounted:
	var disc_radii: Array[float] = []
	var ring_radii: Array[float] = []
	func draw_disc(_stage, _canvas, _pos, radius: float, _fill: Color, _outline: Color, _width: float) -> void:
		disc_radii.append(radius)
	func draw_ring(_stage, _canvas, _pos, radius: float, _color: Color) -> void:
		ring_radii.append(radius)

var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", label)

func _advance(w, seconds: float) -> void:
	var step := 0.05
	var left := seconds
	while left > 0.0001:
		var dt := minf(step, left)
		ReactorBlast.tick(w, dt * BattleClock.NORMAL_SCALE)
		left -= dt

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	BattleRequest.configure_skirmish("ra2", {
		"country": "苏联 (RA3)",
		"enemy_country": "苏联 (RA3)",
		"map_layout": "coast",
		"opening": "prebuilt",
		"map_size": 3200,
		"starting_funds": 100000,
		"fog_of_war": false,
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var w = screen.battle
	screen.process_mode = Node.PROCESS_MODE_DISABLED

	# 1. 原版资源与音效完整性核对
	var fx_bank: Dictionary = Ra3SovietWeaponFx.bank()
	check(fx_bank.get("effects", {}).has("FX_SovPPXP"), "weapon_fx 包含原版 FX_SovPPXP")
	check(fx_bank.get("particles", {}).has("Sov_PP_Flash"), "weapon_fx 包含原版 Sov_PP_Flash")
	check(fx_bank.get("particles", {}).has("Sov_PP_Smoke"), "weapon_fx 包含原版 Sov_PP_Smoke")
	check(not GameData.ra2_sound_files("r3sfx_reactor_die").is_empty(), "r3sfx_reactor_die 音频映射存在")
	check(not GameData.ra2_sound_files("r3sfx_reactor_blast").is_empty(), "r3sfx_reactor_blast 音频映射存在")
	for key in ["r3sfx_reactor_die", "r3sfx_reactor_blast"]:
		var files := GameData.ra2_sound_files(key)
		var stream = Ra2Sfx._stream(files[0]) if not files.is_empty() else null
		check(stream != null and stream.get_length() > 0.0, key + " 音频可正常解码")
	check("核爆" in EntityDescription.text(GameData.get_building("R3S_REACTOR")), "R3S_REACTOR 说明包含核爆提示")

	# 2. 核心核爆机制：0.5s 延时、敌我全伤、距离衰减、对地/对海面/对空/对建筑、潜航与铁幕豁免
	var origin := Vector2(1500, 1500)
	var reactor = w._place_building("R3S_REACTOR", "ally", origin, true)
	check(reactor != null and not reactor.under_construction, "完工超级反应堆部署成功")

	# 友方近距单位（R3S_HAMMER 满血 1000 -> 中心近距满额 1500 直接炸毁）
	var ally_close = w.spawn_unit("R3S_HAMMER", "ally", origin + Vector2(30, 0))
	# 敌方中距单位（R3APOC 满血 2000，距离 200px，半径 22 -> edge=178，frac=178/375，伤害约 930，存活且掉血）
	var enemy_mid = w.spawn_unit("R3APOC", "enemy", origin + Vector2(200, 0))
	var enemy_mid_hp0: float = enemy_mid.hp
	# 敌方远距边界内单位（R3APOC 满血 2000，距离 370px，edge=348 <= 375，伤害约 386）
	var enemy_edge = w.spawn_unit("R3APOC", "enemy", origin + Vector2(370, 0))
	var enemy_edge_hp0: float = enemy_edge.hp
	# 范围外单位（距离 460px，edge > 375 -> 零伤）
	var enemy_far = w.spawn_unit("R3APOC", "enemy", origin + Vector2(460, 0))
	var enemy_far_hp0: float = enemy_far.hp
	# 空中单位（R3S_KIROV 满血 3000，在正上方 -> ANTI_AIRBORNE_VEHICLE，75% 护甲倍率，伤害 1500*0.75=1125）
	var enemy_air = w.spawn_unit("R3S_KIROV", "enemy", origin + Vector2(0, 10))
	var enemy_air_hp0: float = enemy_air.hp
	# 潜航潜艇（R3S_AKULA 潜航态 -> 不受波及）
	var sub = w.spawn_unit("R3S_AKULA", "enemy", origin + Vector2(40, 20))
	sub.special.erase("dive_remaining")
	var sub_hp0: float = sub.hp
	check(NavalContact.submerged(sub), "阿库拉潜艇处于潜航态")
	# 铁幕保护单位 -> 免疫伤害
	var iron_unit = w.spawn_unit("R3APOC", "enemy", origin + Vector2(0, -60))
	iron_unit.special["iron_left"] = 10.0
	var iron_hp0: float = iron_unit.hp
	# 敌方建筑（R3S_POWER 满血 1000，125% 结构护甲倍率 -> 必毁）
	var enemy_bldg = w._place_building("R3S_POWER", "enemy", origin + Vector2(0, 160), true)

	# 摧毁反应堆：t=0 仅入队，尚未造成核爆伤害
	reactor.receive_hit(99999.0, "explosive", {"protocol_side": "enemy"}, null)
	check(not w.actor_alive(reactor), "超级反应堆被摧毁")
	check(w.allied_state.get(ReactorBlast.KEY, []).size() == 1, "摧毁后挂起 1 条延时核爆记录")
	check(w.actor_alive(ally_close) and is_equal_approx(enemy_mid.hp, enemy_mid_hp0), "t=0 尚未结算核爆伤害")

	# 推进 0.35s（未满 0.5s）：仍未引爆
	_advance(w, 0.35)
	check(w.allied_state.get(ReactorBlast.KEY, []).size() == 1, "0.35s 仍在延时倒计时中")
	check(w.actor_alive(ally_close) and is_equal_approx(enemy_mid.hp, enemy_mid_hp0), "0.35s 尚未结算伤害")

	# 再推进 0.20s（累计 0.55s >= 0.50s）：核爆引爆！
	_advance(w, 0.20)
	check(not w.allied_state.has(ReactorBlast.KEY), "0.5s 到期后核爆结算并清空队列")
	check(not w.actor_alive(ally_close), "友方近距单位被核爆摧毁（全阵营波及）")
	check(not w.actor_alive(enemy_bldg), "范围内建筑被核爆摧毁")
	check(w.actor_alive(enemy_mid) and enemy_mid.hp < enemy_mid_hp0 - 700.0, "中距重坦受到高额衰减伤害")
	check(w.actor_alive(enemy_edge) and enemy_edge.hp < enemy_edge_hp0 - 250.0 and enemy_edge.hp > enemy_mid.hp, "边界内目标受衰减伤害且低于中距目标")
	check(is_equal_approx(enemy_far.hp, enemy_far_hp0), "375px 半径外单位零伤")
	check(w.actor_alive(enemy_air) and is_equal_approx(enemy_air_hp0 - enemy_air.hp, 1500.0 * 0.75), "空中单位命中且套用 RA3 75% 空军爆炸护甲")
	check(is_equal_approx(sub.hp, sub_hp0), "潜航潜艇不受核爆伤害")
	check(is_equal_approx(iron_unit.hp, iron_hp0), "铁幕保护目标免疫核爆伤害")

	# 检查冲击波事件已写入 ra3_protocol_events
	var proto_events: Array = w.allied_state.get(ReactorBlast.PROTO_EVENTS_KEY, [])
	var nuke_ev := {}
	for ev in proto_events:
		if str(ev.get("kind", "")) == "reactor_nuke_blast":
			nuke_ev = ev
			break
	check(not nuke_ev.is_empty(), "引爆后写入 reactor_nuke_blast 冲击波呈现事件")

	# 3. 连锁殉爆：相邻半血超级反应堆被第一颗核爆炸毁，触发第二轮 0.5s 延时核爆
	var c1_pos := Vector2(2200, 1500)
	var c2_pos := Vector2(2200, 1650)
	var r1 = w._place_building("R3S_REACTOR", "enemy", c1_pos, true)
	var r2 = w._place_building("R3S_REACTOR", "enemy", c2_pos, true)
	r2.hp = 800.0
	var chain_victim = w.spawn_unit("R3S_HAMMER", "enemy", c2_pos + Vector2(0, 340)) # 距 r1 490px（外），距 r2 340px（内）
	var chain_hp0: float = chain_victim.hp
	r1.receive_hit(99999.0, "explosive", {"protocol_side": "ally"}, null)
	_advance(w, 0.55)
	check(not w.actor_alive(r2), "第一座反应堆核爆炸毁相邻残血反应堆")
	check(w.allied_state.get(ReactorBlast.KEY, []).size() == 1, "连锁摧毁的第二座反应堆排入下一轮 0.5s 核爆")
	check(is_equal_approx(chain_victim.hp, chain_hp0), "第二座反应堆尚未到 0.5s 时远端单位暂未受伤")
	_advance(w, 0.55)
	check(not w.allied_state.has(ReactorBlast.KEY), "第二座反应堆 0.5s 后完成连锁核爆")
	check(chain_victim.hp < chain_hp0 - 200.0, "连锁核爆炸伤仅在第二座范围内的单位")

	# 4. 原版 DieMuxData 豁免核对：施工中、取消建造、出售、超时空抹除、普通反应堆均不核爆
	# 4a. 施工中 / RA3 落地展开中摧毁（ExemptStatus="UNPACKING"）
	var b_build = w._place_building("R3S_REACTOR", "ally", Vector2(900, 2200), false)
	b_build.under_construction = true
	b_build.receive_hit(99999.0, "explosive", {"protocol_side": "enemy"}, null)
	check(not w.allied_state.has(ReactorBlast.KEY), "施工中超级反应堆被毁不触发核爆")
	var b_unpack = w._place_building("R3S_REACTOR", "ally", Vector2(900, 2350), true)
	b_unpack._cnc4_unpack_left = 12.0
	b_unpack.receive_hit(99999.0, "explosive", {"protocol_side": "enemy"}, null)
	check(not w.allied_state.has(ReactorBlast.KEY), "落地展开中超级反应堆被毁不触发核爆")

	# 4b. 出售（retire_sold）
	var b_sell = w._place_building("R3S_REACTOR", "ally", Vector2(900, 2500), true)
	b_sell.retire_sold()
	check(not w.allied_state.has(ReactorBlast.KEY), "出售超级反应堆不触发核爆")

	# 4c. 超时空抹除 / 阵营淘汰（temporal_erasure=true）
	var b_erase = w._place_building("R3S_REACTOR", "enemy", Vector2(1200, 2500), true)
	b_erase._die(null, true)
	check(not w.allied_state.has(ReactorBlast.KEY), "超时空抹除或阵营淘汰不触发核爆")

	# 4d. 普通反应堆（R3S_POWER）被毁不触发核爆
	var b_power = w._place_building("R3S_POWER", "enemy", Vector2(1200, 2200), true)
	b_power.receive_hit(99999.0, "explosive", {"protocol_side": "ally"}, null)
	check(not w.allied_state.has(ReactorBlast.KEY), "普通反应堆 R3S_POWER 被毁不触发核爆")

	# 5. 双地图渲染分流核对（RA2 2D ProtocolFx 与 RA3 3D Ra3StageFx）
	var fx_2d = w.effects_root.get_node_or_null("Ra3ProtocolFx")
	check(fx_2d != null and fx_2d is ProtocolFx and fx_2d.visible, "RA2 2D 地图启用 Ra3ProtocolFx 绘制冲击波")
	var stage := Ra3World3DStage.new()
	stage.ready_ok = true
	var probe := RingProbe.new()
	w.stage_3d = stage
	w.allied_state[ReactorBlast.PROTO_EVENTS_KEY] = [{
		"kind": "reactor_nuke_blast", "side": "ally", "pos": origin,
		"radius": ReactorBlast.RADIUS_PX, "age": 0.4, "duration": ReactorBlast.VISUAL_DURATION,
	}]
	var drawn_3d := Ra3StageFx.draw_protocols(probe, stage, null, w)
	check(drawn_3d == 1 and probe.disc_radii.size() == 1 and probe.ring_radii.size() == 1, "RA3 3D 舞台直驱绘制 reactor_nuke_blast 冲击波双环")
	w.stage_3d = null
	stage.free()

	print("RA3_REACTOR_BLAST checks=%d failed=%d" % [checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
