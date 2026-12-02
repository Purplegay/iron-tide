extends Node
## 无头回归测试：《铁潮：战区指挥》V4 史诗大兵团全面升级端到端验证：
## 1) 40 分钟快节奏大兵团：批量征兵 ×5 + 双军团联合参战，真实把 50+ 单位拉进 RTS 战场并按前线/中坚/后排立体布阵与精准分军团回写
## 2) 敌方 4 级基地分层：army_only / camp（前线军营+防塔+波次增援） / forward_base（副大本营+车厂+兵营+后排电厂） / hq（总司令部）
## 3) 6 大战区战略指令与 Buff：超时空转移（无视距离跃迁 + 切后排）、铁幕无敌护盾、空降伞兵、战地超频、间谍 EMP 断电、轨道轰炸夷平军营
## 4) 战局外「军工改造局」：3 套战略学说 + 12 类基地建筑 2 选 1 改装 + 28 种兵种专属改造持久化与实战生效
## 5) UI 全量节点挂载验证（军工改造局弹窗 / 战略指令条 / 批量招募 / 联合参战勾选）

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const Armory = preload("res://scripts/warzone/armory.gd")

var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("[FAIL] " + label)
		print("[FAIL] " + label)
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

func _find_by_name(root: Node, target: String) -> Node:
	if root.name == target:
		return root
	for c in root.get_children():
		var hit := _find_by_name(c, target)
		if hit != null:
			return hit
	return null

func run() -> void:
	print("=== 开始验证《铁潮：战区指挥》V4 史诗大兵团 / 敌方大本营军营 / 超时空 Buff / 局外军工改造 ===")
	MetaProgress.reset_save()
	Warzone.reset_campaign()
	GM.cmd_set_warzone_slg_unlocked(true)

	# 1. 验证局外「军工改造局」目录完整性（3 学说 / 13 建筑×2 路线含造船厂 / 34 单位含 6 种主力舰船）
	check(Armory.DOCTRINE_ORDER.size() == 3, "战略学说包含 3 套完整流派")
	var bmod_total := 0
	for fid: String in WorldMap.FACILITY_ORDER:
		var list := Armory.building_mods_for(fid)
		bmod_total += list.size()
	check(bmod_total == 26, "全部 13 类基地建筑（含造船厂）均配置 2 选 1 专属改造（共 26 项）")
	check(Armory.all_unit_mod_ids().size() == 34, "全部 34 种作战单位（含 6 种海军舰船 + 8 种特色蓝图）均配置前线/中坚/后排与专属改造")
	check(Armory.STRATEGIC_POWER_ORDER.size() == 6, "战区战略指令完整包含 6 大技能（含超时空转移与铁幕护盾）")

	# 2. 验证局外购买/装配/持久化（战略学说 + 建筑改造 + 单位改造）
	MetaProgress.currency["credits"] = 5000.0
	MetaProgress.currency["cores"] = 500.0
	check(MetaProgress.set_warzone_doctrine("blitz"), "切换战略学说为「闪电超时空学说」成功")
	check(MetaProgress.buy_warzone_building_mod("bar_horde"), "解锁并装配兵营「动员人海编制」成功")
	check(MetaProgress.buy_warzone_building_mod("wf_assembly"), "解锁并装配战车厂「集群流水线总装」成功")
	check(MetaProgress.buy_warzone_building_mod("pur_interest"), "解锁并装配精炼器「战时国债红利」成功")
	check(MetaProgress.buy_warzone_building_mod("def_artillery"), "解锁并装配防塔阵「远程要塞炮击网」成功")
	check(MetaProgress.buy_warzone_building_mod("sw_orbital"), "解锁并装配超武「天基毁灭充能」成功")
	check(MetaProgress.buy_warzone_unit_mod("CLEG"), "解锁超时空军团兵「时空信标锚点」改造成功")
	check(MetaProgress.buy_warzone_unit_mod("V3"), "解锁 V3「超视距齐射洗地」改造成功")
	check(MetaProgress.buy_warzone_unit_mod("TANY"), "解锁谭雅「C4 斩首爆破手」改造成功")
	MetaProgress.load_save()
	check(MetaProgress.warzone_doctrine == "blitz" and MetaProgress.equipped_warzone_building_mod("barracks") == "bar_horde" and MetaProgress.is_warzone_unit_mod_active("CLEG"), "局外军工改造与战略学说重载存档后 100% 持久化保留")

	# 3. 验证「闪电超时空学说」开局预设 + 批量征兵 ×5 + 50+ 单位联合参战！
	check(Warzone.start_new(WorldMap.FACTION_ALLIED, 20261201), "以闪电超时空学说开启新战区成功")
	var s0 := Warzone.state
	check(int(s0.max_turns) == 36 and int(s0.funds) >= 1800, "40 分钟快节奏配置生效（36 回合上限，起手军费 ≥$1800）")
	check(s0.player_mcvs.size() == 2, "闪电学说开局额外配发 1 辆机动 MCV（共 2 辆）")
	check(int(s0.command_energy) >= 4, "闪电学说开局获得额外战略能量")
	var s0_rev := s0.duplicate(true)
	s0_rev.nodes.rail_hub.explored = true
	check(Warzone.can_cast_strategic_power("chrono_shift", "rail_hub", "legion", "legion_1", s0_rev).ok, "闪电学说开局即解锁「超时空转移」（目标探明后可立刻突袭）")

	# 批量征兵 ×5 测试 + 堆满双军团到 52 单位联合攻打敌方前线军营 rail_hub！
	var st_boost := Warzone.state.duplicate(true)
	st_boost.funds = 25000
	var l1_init := Warzone.get_legion("legion_1", st_boost)
	var l2_init := Warzone.get_legion("legion_2", st_boost)
	l1_init.node = "west_hq"
	l2_init.node = "west_hq"
	Warzone.commit(st_boost)
	var batch_cnt := Warzone.recruit_at_base_batch("west_hq", "MTNK", 5, "legion_1")
	check(batch_cnt == 5, "批量征兵 ×5 一次成功出厂 5 编队主战坦克（实产 %d）" % batch_cnt)
	# 将两支主力扩充至 24 + 24 = 48 + 空降 3 = 51 单位，并移动至 iron_bridge 准备联合攻打红松枢纽（敌方前线军营）
	var st_big := Warzone.state.duplicate(true)
	var leg1 := Warzone.get_legion("legion_1", st_big)
	var leg2 := Warzone.get_legion("legion_2", st_big)
	leg1.node = "iron_bridge"
	leg2.node = "iron_bridge"
	leg1.ap = 2
	leg2.ap = 2
	while leg1.units.size() < 24:
		var uid_p := "SREF" if leg1.units.size() % 3 == 0 else ("MTNK" if leg1.units.size() % 2 == 0 else "FV")
		leg1.units.append({"uid": "big1_%d" % leg1.units.size(), "id": uid_p, "hp": 1.0, "rank": 0, "xp": 0.0})
	while leg2.units.size() < 24:
		var uid_p := "MGTK" if leg2.units.size() % 3 == 0 else ("GGI" if leg2.units.size() % 2 == 0 else "E1")
		leg2.units.append({"uid": "big2_%d" % leg2.units.size(), "id": uid_p, "hp": 1.0, "rank": 0, "xp": 0.0})
	# 在霜港建雷达/战术超武/间谍卫星/终极超武以测试全部 6 大战略指令
	st_big.nodes.west_hq.facilities = ["refinery", "war_factory", "barracks", "radar", "tech_lab", "spy_clone", "tactical_sw", "super_weapon", "ore_purifier", "defense"]
	st_big.command_energy = 10
	st_big.command_energy_max = 10
	st_big.nodes.rail_hub.explored = true
	st_big.nodes.east_bastion.explored = true
	Warzone.commit(st_big)

	# 4. 测试 6 大战略指令（铁幕护盾 / 战地超频 / 间谍断电 / 空降伞兵 / 轨道轰炸 / 超时空转移）
	check(Warzone.cast_strategic_power("iron_curtain", "", "legion", "legion_1"), "战略指令【铁幕护盾】施放成功")
	check(int(Warzone.get_legion("legion_1").get("buffs", {}).get("iron_curtain", 0)) >= 2, "第一装甲集团军获得 2 回合铁幕护盾 Buff")
	check(Warzone.cast_strategic_power("overclock_blitz", "", "legion", "legion_1"), "战略指令【战地超频】施放成功（+2 AP 与超频 Buff）")
	check(int(Warzone.get_legion("legion_1").ap) == 4, "战地超频立即为军团回复 +2 AP（2 → 4 AP）")
	# 空降伞兵到未满的第三临时军团或直接给 leg1 留空位测试
	var st_air := Warzone.state.duplicate(true)
	Warzone.get_legion("legion_2", st_air).units.pop_back()
	Warzone.get_legion("legion_2", st_air).units.pop_back()
	Warzone.get_legion("legion_2", st_air).units.pop_back()
	Warzone.commit(st_air)
	var before_air: int = Warzone.get_legion("legion_2").units.size()
	check(Warzone.cast_strategic_power("airborne_drop", "", "legion", "legion_2"), "战略指令【空降伞兵】施放成功")
	check(Warzone.get_legion("legion_2").units.size() == before_air + 3, "空降伞兵直接向前线军团空投 +3 编队精锐伞兵")

	# 5. 测试【敌方前线军营 camp】+ 【50+ 单位双军团联合参战】+ 【立体三层站位 + 铁幕护盾】真实 RTS 闭环！
	check(Warzone.move_or_attack_legion("legion_1", "rail_hub"), "第一装甲集团军进攻敌方前线军营「红松铁路枢纽」触发战前简报")
	var eng_camp := Warzone.active_engagement()
	check(Warzone.toggle_engagement_support(str(eng_camp.id), "legion_2"), "战前简报成功勾选「第二合成机动师」联合协同参战！")
	var prev_camp := Rules.preview_auto_resolve(Warzone.state, Warzone.active_engagement())
	check(int(prev_camp.get("player_units_count", 0)) >= 48, "联合参战我方总编制达到 48~50+ 单位大兵团（实测 %d）" % int(prev_camp.get("player_units_count", 0)))
	check(str(prev_camp.get("enemy_base_mode", "")) == "camp", "敌方红松铁路枢纽正确识别为「敌方前线军营 camp」")

	check(Warzone.launch_rts_battle(str(eng_camp.id), 0), "50 单位大军团启动 RTS 实战成功")
	var scr_camp = load("res://scenes/battle.tscn").instantiate()
	add_child(scr_camp)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var world_camp = scr_camp.battle
	var rt_camp = scr_camp.warzone_runtime
	check(rt_camp != null and rt_camp.enemy_base_mode == "camp", "RTS 运行时按 camp 敌方前线军营模式初始化")
	var camp_eb := _enemy_buildings(world_camp)
	var camp_has_bar := false
	var camp_has_def := false
	var camp_has_pow := false
	for b in camp_eb:
		if str(b.special.get("warzone_enemy_prod", "")) == "barracks":
			camp_has_bar = true
		if bool(b.special.get("warzone_enemy_fort_def", false)):
			camp_has_def = true
		if b.power > 0:
			camp_has_pow = true
	check(camp_has_bar and camp_has_def and camp_has_pow, "敌方前线军营真实生成前线防塔 + 中军兵营 + 后排电厂（敌建筑总数 %d）" % camp_eb.size())

	var ally_members: Array = rt_camp.alive_member_units()
	check(ally_members.size() >= 48, "RTS 战场真实展开 ≥48 个我方作战单位（实测 %d）" % ally_members.size())

	# 校验前线/中坚/后排立体纵深站位 + 铁幕护盾无敌 Buff
	var fwd: Vector2 = (world_camp.enemy_base_center - world_camp.player_start()).normalized()
	var front_proj := 0.0
	var front_n := 0
	var rear_proj := 0.0
	var rear_n := 0
	var invuln_cnt := 0
	var iron_sample = null
	for u in ally_members:
		var line := Armory.unit_line(str(u.unit_id))
		var d: float = (u.position - world_camp.player_start()).dot(fwd)
		if line == "front":
			front_proj += d
			front_n += 1
		elif line == "rear":
			rear_proj += d
			rear_n += 1
		if u.special.has("iron_left") and float(u.special.get("iron_left", 0.0)) > 0.0:
			invuln_cnt += 1
			if iron_sample == null:
				iron_sample = u
	check(front_n > 0 and rear_n > 0 and (front_proj / float(front_n)) > (rear_proj / float(rear_n)) + 40.0, "我方 50 单位大军团在 RTS 中严格按前线靠前、后排靠后立体纵深排阵")
	check(invuln_cnt >= 6, "铁幕护盾在 RTS 开局为前排单位真实附加原版铁幕护盾（共 %d 单位受保护）" % invuln_cnt)
	if iron_sample != null:
		var hp_before: float = iron_sample.hp
		iron_sample.receive_hit(120.0)
		var deflect_fx = iron_sample.get_meta("iron_deflection", null)
		check(is_equal_approx(iron_sample.hp, hp_before) and deflect_fx is Ra2Fx and deflect_fx.anim.image == "IRONFX", "战区铁幕单位受击无伤并触发真实 IRONFX 铁幕偏折特效")

	# 推进军营波次计时器，验证敌方军营在未摧毁前真实刷出波次增援！
	var enemy_before_wave: int = rt_camp.alive_enemy_units().size()
	rt_camp._tick_enemy_base_waves(26.0)
	var enemy_after_wave: int = rt_camp.alive_enemy_units().size()
	check(enemy_after_wave > enemy_before_wave, "敌方前线军营存活时真实派出波次增援（%d → %d）" % [enemy_before_wave, enemy_after_wave])

	# 胜利结算并校验双军团分别精确回写！
	var summary_camp := Warzone.settle_rts_battle(world_camp, "victory")
	check(int(summary_camp.get("player_after", 0)) >= 48, "50 单位联合参战胜利后全部存活单位精准回写（带回 %d 编队）" % int(summary_camp.get("player_after", 0)))
	check(Warzone.get_legion("legion_1").units.size() == 24 and Warzone.get_legion("legion_2").units.size() >= 24, "主力与协同军团分别独立保留各自编制（主力 %d / 协同 %d）" % [
		Warzone.get_legion("legion_1").units.size(), Warzone.get_legion("legion_2").units.size()
	])
	scr_camp.queue_free()
	BattleRequest.combat_context.erase("warzone")
	await get_tree().process_frame

	# 6. 测试【超时空转移切敌后排】+ 【间谍 EMP 断电】+ 【敌方重装副大本营 forward_base】！
	var st_fb := Warzone.state.duplicate(true)
	st_fb.command_energy = 10
	st_fb.power_cooldowns = {}
	st_fb.nodes.east_bastion.explored = true
	Warzone.commit(st_fb)

	var funds_before_spy := int(Warzone.state.funds)
	check(Warzone.cast_strategic_power("spy_emp", "east_bastion"), "战略指令【间谍断电】渗透敌方副大本营「黑铁要塞」成功")
	check(int(Warzone.state.funds) >= funds_before_spy + 290, "间谍断电窃取敌军军费入库")
	check(Warzone.cast_strategic_power("chrono_shift", "east_bastion", "legion", "legion_1"), "战略指令【超时空转移】跨越半张地图直接奇袭「黑铁要塞」触发超时空突袭！")
	var eng_fb := Warzone.active_engagement()
	check(bool(eng_fb.get("chrono_strike", false)), "超时空转移遇敌自动标记 chrono_strike 超时空突袭切后排状态")
	check(Warzone.launch_rts_battle(str(eng_fb.id), 0), "超时空突袭副大本营进入 RTS 成功")

	var scr_fb = load("res://scenes/battle.tscn").instantiate()
	add_child(scr_fb)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var world_fb = scr_fb.battle
	var rt_fb = scr_fb.warzone_runtime
	check(rt_fb != null and rt_fb.enemy_base_mode == "forward_base", "黑铁要塞正确按「敌方副大本营 forward_base」部署")
	var fb_eb := _enemy_buildings(world_fb)
	var fb_has_core := false
	var fb_has_bar := false
	var fb_has_wf := false
	var fb_emp_zero_pow := false
	for b in fb_eb:
		if bool(b.special.get("warzone_enemy_base_core", false)):
			fb_has_core = true
		if str(b.special.get("warzone_enemy_prod", "")) == "barracks":
			fb_has_bar = true
		if str(b.special.get("warzone_enemy_prod", "")) == "war_factory":
			fb_has_wf = true
		if b.special.has("warzone_emp_orig_power") and b.power == 0:
			fb_emp_zero_pow = true
	check(fb_has_core and fb_has_bar and fb_has_wf, "敌方副大本营真实部署副建造厂核心 + 兵营 + 战车工厂 + 防塔与电厂（共 %d 座）" % fb_eb.size())
	check(fb_emp_zero_pow and rt_fb._enemy_waves_max == 0, "间谍 EMP 断电真实瘫痪敌电厂供电且使敌军营/车厂本场停产")

	# 校验超时空突袭前锋小队直接切入敌方后排侧翼！
	var flankers := 0
	for u in rt_fb.alive_member_units():
		if u.position.distance_to(world_fb.enemy_base_center) < 460.0:
			flankers += 1
	check(flankers >= 3, "超时空突袭前锋小队直接切入敌方后排侧翼（%d 单位抵达敌基地旁）" % flankers)

	Warzone.settle_rts_battle(world_fb, "evacuated")
	scr_fb.queue_free()
	BattleRequest.combat_context.erase("warzone")
	await get_tree().process_frame

	# 7. 测试【轨道轰炸夷平敌前线军营】+ 【回合末防塔炮击与国库利息】
	var st_orb := Warzone.state.duplicate(true)
	st_orb.command_energy = 10
	st_orb.power_cooldowns = {}
	st_orb.nodes.north_airfield.explored = true
	st_orb.nodes.north_airfield.owner = "enemy"
	Warzone.commit(st_orb)
	check(Warzone.cast_strategic_power("orbital_strike", "north_airfield"), "战略指令【轨道轰炸】打击敌方前线机场军营成功")
	check(bool(Warzone.state.nodes.north_airfield.get("camp_razed", false)), "装配「天基毁灭充能」改装后轨道轰炸直接夷平敌方前线军营")
	check(Rules.enemy_battle_mode(Warzone.state, "north_airfield", "assault", "enemy") == "army_only", "前线军营被轨道夷平后降级为无建筑野战 army_only")

	# 8. UI 实机挂载验证（顶部军工改造局 / 左侧战略指令条 / 军工改造局 3 页签 / 招募弹窗批量按钮 / 全界面无多余「免费」文案）
	var scr = load("res://scenes/warzone.tscn").instantiate()
	add_child(scr)
	await get_tree().process_frame
	await get_tree().process_frame
	check(_find_by_name(scr, "WarzoneArmoryBtn") != null, "顶部 HUD 成功挂载「军工改造局」入口按钮")
	check(_find_by_name(scr, "StrategicPowersBar") != null and _find_by_name(scr, "StrategicPowerBtn_chrono_shift") != null, "左侧悬浮「战略指令条」与「超时空转移」按钮正常渲染")
	var free_hud := _find_free_text_nodes(scr)
	check(free_hud.is_empty(), "战区主界面与战略指令条不含多余「免费」文案（命中：%s）" % ", ".join(free_hud))
	scr.show_armory_popup = true
	scr._rebuild()
	await get_tree().process_frame
	check(_find_by_name(scr, "WarzoneArmoryModal") != null and _find_by_name(scr, "DoctrinePickBtn_swarm") != null, "军工改造局「战略学说」页签正常打开")
	var free_doc := _find_free_text_nodes(scr)
	check(free_doc.is_empty(), "军工改造局「战略学说」页签不含多余「免费」文案（命中：%s）" % ", ".join(free_doc))
	scr.armory_tab = "buildings"
	scr._rebuild()
	await get_tree().process_frame
	check(_find_by_name(scr, "BuildingModBtn_ref_centrifuge") != null, "军工改造局「12 类建筑 2 选 1 改装」页签正常渲染")
	var free_bld := _find_free_text_nodes(scr)
	check(free_bld.is_empty(), "军工改造局「12 类建筑改装」页签不含多余「免费」文案（命中：%s）" % ", ".join(free_bld))
	scr.armory_tab = "units"
	scr._rebuild()
	await get_tree().process_frame
	check(_find_by_name(scr, "UnitModBtn_SREF") != null and _find_by_name(scr, "UnitModBtn_R3FUTURE") != null, "军工改造局「28 种单位专属改造」页签正常渲染")
	var free_unit := _find_free_text_nodes(scr)
	check(free_unit.is_empty(), "军工改造局「28 种单位改造」页签不含多余「免费」文案（命中：%s）" % ", ".join(free_unit))
	scr.show_armory_popup = false
	scr.show_recruit_popup = true
	scr._rebuild()
	await get_tree().process_frame
	check(_find_by_name(scr, "RecruitBatchBtn_5") != null, "基地招募弹窗「×5 批量出兵」按钮正常渲染")
	scr.show_recruit_popup = false
	Warzone.reset_campaign()
	scr._rebuild()
	await get_tree().process_frame
	var free_intro := _find_free_text_nodes(scr)
	check(free_intro.is_empty(), "战区开局选单界面不含多余「免费」文案（命中：%s）" % ", ".join(free_intro))
	scr.queue_free()
	await get_tree().process_frame

	print("=== V4 史诗大兵团验证完成：通过 %d / %d，失败 %d ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _find_free_text_nodes(node: Node, out: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	if node is Button:
		var b := node as Button
		if b.text.contains("免费") or b.tooltip_text.contains("免费"):
			out.append("%s:'%s'" % [b.name, b.text])
	elif node is Label:
		var l := node as Label
		if l.text.contains("免费") or l.tooltip_text.contains("免费"):
			out.append("%s:'%s'" % [l.name, l.text])
	for child in node.get_children():
		_find_free_text_nodes(child, out)
	return out
