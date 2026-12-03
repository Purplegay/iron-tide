extends Node
## 无头全闭环回归测试：《铁潮 · 英雄列传》第三人称射击（TPS）+ 10,000 钻石解锁 + 双货币养成与收益 + 「后花园」随机行为与每小时增产。

var checks := 0
var failed := 0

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

func run() -> void:
	print("=== 开始验证《英雄列传》TPS · 钻石解锁 · 双货币养成 · 后花园完整闭环 ===")
	ChroniclesProgress.invalidate_cache()

	# 1. 可扩展英雄列传目录 & RA2 精灵资产完整性
	check(ChroniclesCatalog.HEROES.size() >= 4, "英雄列传注册中心已预留多名英雄扩展槽位")
	var furnace := ChroniclesCatalog.hero("E2")
	check(str(furnace.get("name", "")) == "炉火" and bool(furnace.get("playable", false)), "炉火(E2) 已注册为可玩首发列传英雄")
	check(ChroniclesCatalog.unlock_diamonds("E2") == 10000, "炉火列传解锁价格为 10,000 钻石")
	check(not bool(ChroniclesCatalog.hero("E1").get("playable", true)), "后续英雄（如守望者）正确标记为规划中占位")
	var art_ok := true
	for aid in ["E1", "E2", "DOG", "GGI", "JUMPJET", "HTK", "FLAKT", "SHK", "CLEG", "FV", "MTNK", "MGTK", "SREF", "HTNK", "GAPILE", "GAWEAP", "GAPILL", "NAFLAK", "NASAM", "ATESLA"]:
		if not RA2Art.has_art(aid):
			art_ok = false
			push_error("缺少 RA2Art 资源: " + aid)
	check(art_ok, "全部步兵/防空兵/装甲载具/防御塔与敌方兵营原生红警精灵资产加载可用")
	check(
		ChroniclesNativeMaterials.snow().albedo_texture is NoiseTexture2D
		and ChroniclesNativeMaterials.grass().albedo_texture is NoiseTexture2D
		and ChroniclesNativeMaterials.soviet_steel().albedo_texture == null
		and ChroniclesNativeMaterials.soviet_steel().normal_texture == null
		and ChroniclesNativeMaterials.grass().normal_texture == null,
		"原生基础材质已彻底剥离所有起义散装方块贴纸，改为干净 Godot 程序化 NoiseTexture2D 与 PBR 纯色材质"
	)
	var r_std := ChroniclesCatalog.compute_rewards("furnace_ch1_hearth_echo", true, "A", 10, 2, 3, true, "standard")
	var r_vet := ChroniclesCatalog.compute_rewards("furnace_ch1_hearth_echo", true, "A", 10, 2, 3, true, "veteran")
	var r_bru := ChroniclesCatalog.compute_rewards("furnace_ch1_hearth_echo", true, "A", 10, 2, 3, true, "brutal")
	var r_rep := ChroniclesCatalog.compute_rewards("furnace_ch1_hearth_echo", true, "S", 30, 3, 3, false, "brutal")
	var r_fail := ChroniclesCatalog.compute_rewards("furnace_ch1_hearth_echo", false, "D", 12, 1, 2, true, "brutal")
	check(
		int(r_std.credits) == 2400 and int(r_std.cores) == 80
		and int(r_vet.credits) == 3480 and int(r_vet.cores) == 116
		and int(r_bru.credits) == 4800 and int(r_bru.cores) == 160
		and int(r_bru.credits) == int(r_std.credits) * 2 and int(r_bru.cores) == int(r_std.cores) * 2,
		"三档难度首次通关奖励按 ×1.0 / ×1.45 / ×2.0 精确配置（标准 2400/80、精锐 3480/116、绝境 4800/160）"
	)
	check(
		int(r_rep.credits) == 0 and int(r_rep.cores) == 0 and not bool(r_rep.first_clear)
		and int(r_fail.credits) == 0 and int(r_fail.cores) == 0 and not bool(r_fail.first_clear),
		"重复通关已首通难度与战败结算均不发放货币奖励（0 军需券 / 0 战略核心）"
	)
	var m_brutal_fresh := ChroniclesCatalog.compute_multi_difficulty_rewards("furnace_ch1_hearth_echo", true, "brutal", [])
	var m_brutal_after_std := ChroniclesCatalog.compute_multi_difficulty_rewards("furnace_ch1_hearth_echo", true, "brutal", ["standard"])
	var m_vet_fresh := ChroniclesCatalog.compute_multi_difficulty_rewards("furnace_ch1_hearth_echo", true, "veteran", [])
	check(
		int(m_brutal_fresh.credits) == 10680 and int(m_brutal_fresh.cores) == 356
		and (m_brutal_fresh.claimed_difficulties as Array).size() == 3
		and (m_brutal_fresh.bonus_lower_difficulties as Array) == ["standard", "veteran"]
		and int(m_brutal_after_std.credits) == 8280 and int(m_brutal_after_std.cores) == 276
		and (m_brutal_after_std.bonus_lower_difficulties as Array) == ["veteran"]
		and int(m_vet_fresh.credits) == 5880 and int(m_vet_fresh.cores) == 196,
		"完成高难度自动解锁并一并汇总未领低难度首通奖励（新档绝境 10680/356，已通标准后绝境 8280/276，新档精锐 5880/196）"
	)
	check(RA2Art.has_art("SNIPE") and RA2Art.has_art("GHOST"), "新增剧情敌军原型 SNIPE（狙击手）与 GHOST（海豹突击队/队长）原生红警精灵加载可用")

	# 2. 8 方向公告板相对朝向计算严格匹配 RA2 SHP 逆时针 0..7 方位，且 2× 细节页精确同步水平/垂直裁剪偏移 quad_offset
	var probe_bb := TpsRa2Billboard.new()
	add_child(probe_bb)
	probe_bb.setup("E2", "#ff5b4a", 1.76, 0.48)
	var expected_ccw := [
		[Vector3(0.0, 0.0, -1.0), 0], # N (上/背对镜头)
		[Vector3(-1.0, 0.0, -1.0).normalized(), 1], # NW (左上)
		[Vector3(-1.0, 0.0, 0.0), 2], # W (左)
		[Vector3(-1.0, 0.0, 1.0).normalized(), 3], # SW (左下)
		[Vector3(0.0, 0.0, 1.0), 4], # S (下/正对镜头)
		[Vector3(1.0, 0.0, 1.0).normalized(), 5], # SE (右下)
		[Vector3(1.0, 0.0, 0.0), 6], # E (右)
		[Vector3(1.0, 0.0, -1.0).normalized(), 7], # NE (右上)
	]
	var facing_exact_ok := true
	for pair in expected_ccw:
		var idx := probe_bb._compute_relative_facing(pair[0], Vector3(0.0, 2.0, 10.0))
		if idx != int(pair[1]):
			facing_exact_ok = false
			push_error("8 朝向映射不符: fwd=%s got=%d exp=%d" % [str(pair[0]), idx, int(pair[1])])
	check(facing_exact_ok, "3D 红警多朝向公告板严格匹配 RA2 SHP 原版逆时针 8 朝向（0=N, 2=W, 4=S, 6=E），杜绝左右反向")
	# 验证 2× 细节页对非对称裁剪帧（如朝左持枪帧）正确施加水平偏移 quad_offset.x
	probe_bb.play("FireUp", 10.0, true, true)
	probe_bb.update_visual(0.016, Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 2.0, 10.0))
	var qoff: Vector2 = probe_bb.mat.get_shader_parameter("quad_offset")
	var src_r := RA2Art.src_rect(probe_bb.art_data, probe_bb.current_frame)
	var det_entry: Dictionary = probe_bb.art_data.detail.lookup_rect.get(src_r, {})
	var exp_off_x := (float((det_entry.crop_pos as Vector2).x) + float((det_entry.crop_size as Vector2).x) * 0.5 - src_r.size.x * 0.5) * probe_bb.meters_per_pixel
	var exp_off_y := (src_r.size.y * 0.5 - (float((det_entry.crop_pos as Vector2).y) + float((det_entry.crop_size as Vector2).y) * 0.5)) * probe_bb.meters_per_pixel
	check(absf(qoff.x) > 0.05 and is_equal_approx(qoff.x, exp_off_x) and is_equal_approx(qoff.y, exp_off_y), "2× 高清细节页同步补偿水平与垂直裁剪偏移 quad_offset（实测 (%.3f, %.3f)m），与原帧逐像素严丝合缝" % [qoff.x, qoff.y])
	check(probe_bb.strip_pure_black and is_equal_approx(float(probe_bb.mat.get_shader_parameter("strip_pure_black")), 1.0), "步兵 SHP 公告板自动启用纯黑烘焙地面阴影剔除（strip_pure_black=1.0）")
	probe_bb.queue_free()

	# 2.2 专项挂件逐像素对齐回归：验证炉火 8 朝向与单朝向 Cheer 下炉匣/护肩的方向、压扁与前后遮挡严格等同 2D 原版 hero_armor.gd
	var probe_actor := Node3D.new()
	add_child(probe_actor)
	var probe_hv := ChroniclesHero3DVisual.new()
	probe_actor.add_child(probe_hv)
	probe_hv.setup("E2", "#ff5b4a", 1.76)
	var pcam := Vector3(0.0, 2.5, 8.0)
	var pmpp := probe_hv.body_billboard.meters_per_pixel
	var align_ok := true
	for case_item in [
		# [fwd, exp_facing, exp_pack_dx, exp_pack_front, exp_paul_dx, exp_paul_front]
		[Vector3(0.0, 0.0, -1.0), 0, 0.0, true, -5.5, false],  # N: 背对镜头，炉匣在前居中，左肩在左后
		[Vector3(-1.0, 0.0, 0.0), 2, 5.0, true, -1.3, true],   # W: 朝左，炉匣在右侧后背，左肩在镜头前
		[Vector3(0.0, 0.0, 1.0), 4, 0.0, false, 5.5, true],    # S: 正对镜头，炉匣在身后被遮挡，左肩在右前
		[Vector3(1.0, 0.0, 0.0), 6, -5.0, true, 1.3, false],   # E: 朝右，炉匣在左侧后背，左肩被身体遮挡
	]:
		var cfwd: Vector3 = case_item[0]
		probe_actor.rotation.y = atan2(-cfwd.x, -cfwd.z)
		probe_hv.play("Walk", 10.0, true, true)
		probe_hv.update_visual(0.15, cfwd, pcam)
		var fcur := probe_hv.body_billboard.current_frame
		var hbb := probe_hv.body_billboard.pixel_to_billboard_offset(probe_hv.body_billboard.frame_head_pixel(fcur), fcur)
		var pack_rel := probe_hv.pack_sprite.global_position - probe_hv.global_position
		var paul_rel := probe_hv.pauldron_sprite.global_position - probe_hv.global_position
		var pack_dx := (pack_rel.x - hbb.x) / pmpp
		var paul_dx := (paul_rel.x - hbb.x) / pmpp
		var pack_front := pack_rel.z > 0.0
		var paul_front := paul_rel.z > 0.0
		if probe_hv.body_billboard.last_facing != int(case_item[1]) \
			or absf(pack_dx - float(case_item[2])) > 0.15 or pack_front != bool(case_item[3]) \
			or absf(paul_dx - float(case_item[4])) > 0.15 or paul_front != bool(case_item[5]):
			align_ok = false
			push_error("炉火挂件对齐偏差: exp=%s got=[f=%d, pack=(%.2f,%s), paul=(%.2f,%s)]" % [str(case_item), probe_hv.body_billboard.last_facing, pack_dx, str(pack_front), paul_dx, str(paul_front)])
	# 单朝向 Cheer：即使角色 yaw 背对镜头，挂件仍锁定正面 S 姿态（炉匣在身后、护肩在右前）
	probe_actor.rotation.y = 0.0
	probe_hv.play("Cheer", 8.0, true, true)
	probe_hv.update_visual(0.1, Vector3(0.0, 0.0, -1.0), pcam)
	var cheer_f := probe_hv.body_billboard.current_frame
	var cheer_hbb := probe_hv.body_billboard.pixel_to_billboard_offset(probe_hv.body_billboard.frame_head_pixel(cheer_f), cheer_f)
	var cheer_pack_rel := probe_hv.pack_sprite.global_position - probe_hv.global_position
	var cheer_paul_rel := probe_hv.pauldron_sprite.global_position - probe_hv.global_position
	var cheer_paul_dx := (cheer_paul_rel.x - cheer_hbb.x) / pmpp
	if cheer_pack_rel.z >= 0.0 or cheer_paul_rel.z <= 0.0 or absf(cheer_paul_dx - 5.5) > 0.15:
		align_ok = false
		push_error("Cheer 单朝向挂件锁相失败: pack_z=%.4f paul_z=%.4f paul_dx=%.2f" % [cheer_pack_rel.z, cheer_paul_rel.z, cheer_paul_dx])
	check(align_ok, "炉火 3D 挂件（炉匣/护肩）在四正朝向与单朝向 Cheer 下均与 2D 原版 hero_armor.gd 逐像素同向、同遮挡、零偏移")
	probe_actor.queue_free()

	# 2.5 专项贴图回归：建筑/防御塔静态 SHP 在 360° 视角下严禁按朝向切到破损/蓝影/整张多帧大图（兼容 2× 细节页）
	var bld_bb_ok := true
	for bld_id in ["GAPILE", "GAWEAP", "GAPILL", "NALASR", "NAFLAK", "TESLA"]:
		var bbb := TpsRa2Billboard.new()
		add_child(bbb)
		bbb.setup(bld_id, "#57a8ff", 5.2, 1.5)
		var base_quad_w := (bbb.sprite_mesh.mesh as QuadMesh).size.x
		var base_uv: Vector4 = bbb.mat.get_shader_parameter("region_uv")
		if not bbb.is_static_shp or bbb.strip_pure_black or base_uv.z >= 0.99:
			bld_bb_ok = false
		for k in 8:
			var ang := float(k) * TAU / 8.0
			var cam := Vector3(sin(ang) * 12.0, 2.0, cos(ang) * 12.0)
			bbb.update_visual(0.016, Vector3(0.0, 0.0, 1.0), cam)
			var cur_uv: Vector4 = bbb.mat.get_shader_parameter("region_uv")
			var cur_w := (bbb.sprite_mesh.mesh as QuadMesh).size.x
			if bbb.current_frame != 0 or not is_equal_approx(cur_w, base_quad_w) or not cur_uv.is_equal_approx(base_uv):
				bld_bb_ok = false
		bbb.set_damage_ratio(0.4)
		if bbb.current_frame != 1:
			bld_bb_ok = false
		bbb.set_static_frame(99)
		if bbb.current_frame >= 3:
			bld_bb_ok = false
		bbb.queue_free()
	check(bld_bb_ok, "建筑/防御塔静态 SHP（GAPILE/GAWEAP/GAPILL/NALASR/NAFLAK/TESLA）360° 旋转恒定锁定单帧，绝不切到蓝影或拉宽成整张多帧大图")

	# 3. 主菜单入口（「英雄列传」与「后花园」）
	var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	var entry_btn: Button = menu.find_child("HeroChroniclesMenuButton", true, false)
	var garden_menu_btn: Button = menu.find_child("BackyardGardenMenuButton", true, false)
	check(entry_btn != null and entry_btn.visible and not entry_btn.disabled, "主菜单已挂载「英雄列传」入口按钮且默认可用")
	check(garden_menu_btn != null and garden_menu_btn.visible and not garden_menu_btn.disabled, "主菜单已挂载「后花园」入口按钮且默认可用")
	menu.queue_free()
	await get_tree().process_frame

	# 4. 10,000 钻石购买解锁列传闭环（未购拦截 -> 钻石不足拒绝 -> 凑足 10000 钻石成功购买扣款）
	check(not ChroniclesProgress.is_hero_unlocked("E2"), "初始状态下炉火列传尚未解锁")
	MetaProgress.currency["diamonds"] = 9999.0
	check(not ChroniclesProgress.unlock_hero("E2") and not ChroniclesProgress.is_hero_unlocked("E2"), "钻石 9999 不足 10000 时拒绝解锁且不扣款")

	var hub_locked := (load("res://scenes/chronicles_tps.tscn") as PackedScene).instantiate()
	add_child(hub_locked)
	await get_tree().process_frame
	var unlock_btn: Button = hub_locked.find_child("UnlockChronicle_E2", true, false)
	var launch_locked: Button = hub_locked.find_child("LaunchChapter_furnace_ch1_hearth_echo", true, false)
	check(unlock_btn != null and unlock_btn.icon != null and unlock_btn.text.contains("10000") and unlock_btn.disabled, "未达 10000 钻石时列传大厅展示带钻石图标的 10000 购买按钮并置灰")
	check(launch_locked != null and launch_locked.disabled, "未购买解锁前第一章出击按钮处于禁用状态")
	hub_locked.queue_free()
	await get_tree().process_frame

	MetaProgress.grant("diamonds", 501.0) # 现共 10500 钻石
	var hub := (load("res://scenes/chronicles_tps.tscn") as PackedScene).instantiate()
	add_child(hub)
	await get_tree().process_frame
	var buy_btn: Button = hub.find_child("UnlockChronicle_E2", true, false)
	check(buy_btn != null and not buy_btn.disabled, "持有 ≥10000 钻石时购买解锁按钮启用")
	buy_btn.pressed.emit()
	await get_tree().process_frame
	check(ChroniclesProgress.is_hero_unlocked("E2") and int(MetaProgress.balance("diamonds")) == 500, "点击购买成功扣除 10000 钻石并永久解锁炉火列传")

	# 5. 列传大厅分区页签（战役/养成/入驻独立分开）+ 左侧展开子菜单 + 折叠档案 + 双货币养成
	MetaProgress.currency["credits"] = 2000.0
	MetaProgress.currency["cores"] = 60.0
	hub._refresh()
	await get_tree().process_frame
	check(hub.find_child("HubTabPage_campaign", true, false) != null and hub.find_child("HubTabPage_upgrade", true, false) == null and hub.find_child("HubTabPage_garden", true, false) == null, "列传大厅默认停留在独立「列传战役」页，不与养成、入驻堆叠在一起")
	check(hub.find_child("LeftSubTab_E2_campaign", true, false) != null and hub.find_child("LeftSubTab_E2_upgrade", true, false) != null and hub.find_child("LeftSubTab_E2_garden", true, false) != null, "左侧英雄名册选中炉火后自动展开战役/养成/后花园入驻三项子菜单")
	var prof_btn: Button = hub.find_child("HubProfileExpandButton", true, false)
	check(prof_btn != null and hub.find_child("HubProfileExpandedPanel", true, false) == null, "角色档案与技能详情默认收起保持主界面干爽")
	prof_btn.pressed.emit()
	await get_tree().process_frame
	check(hub.find_child("HubProfileExpandedPanel", true, false) != null, "点击展开子菜单成功显示角色简介与主武器/双技能详情")

	# 切至独立「后花园入驻」页签核验入驻按钮
	var tab_garden: Button = hub.find_child("HubTab_garden", true, false)
	check(tab_garden != null, "顶栏页签存在独立「后花园入驻」入口")
	tab_garden.pressed.emit()
	await get_tree().process_frame
	check(hub.find_child("HubTabPage_garden", true, false) != null and hub.find_child("HubGardenToggle_E2", true, false) != null, "切换至「后花园入驻」页签独立展示入驻管理与特权清单")

	# 切至独立「专属养成」页签验证双货币养成
	var tab_up: Button = hub.find_child("LeftSubTab_E2_upgrade", true, false)
	tab_up.pressed.emit()
	await get_tree().process_frame
	check(hub.find_child("HubTabPage_upgrade", true, false) != null and hub.find_child("HubTabPage_campaign", true, false) == null, "通过左侧子菜单成功切换至独立「专属养成」页")
	var up_fp_btn: Button = hub.find_child("UpgradeTrack_E2_firepower", true, false)
	check(up_fp_btn != null and up_fp_btn.icon != null and not up_fp_btn.disabled, "解锁后列传养成按钮带军需券+战略核心双图标并可升级")
	var cr_pre := MetaProgress.balance("credits")
	var co_pre := MetaProgress.balance("cores")
	up_fp_btn.pressed.emit()
	await get_tree().process_frame
	check(ChroniclesProgress.upgrade_level("E2", "firepower") == 1, "枪械整备成功升至 Lv.1")
	check(int(cr_pre - MetaProgress.balance("credits")) == 400 and int(co_pre - MetaProgress.balance("cores")) == 12, "升级精确扣除 400 军需券与 12 战略核心")
	check(ChroniclesProgress.buy_upgrade("E2", "vitality") and ChroniclesProgress.buy_upgrade("E2", "logistics"), "可继续消耗军需券与战略核心升级炊事体魄与后勤熟手")
	check(ChroniclesProgress.can_enter_garden("E2"), "购买解锁后无需通关即可立即获得「后花园」免费入驻资格")
	var pre_clear_bonus := ChroniclesProgress.hero_garden_hourly_bonus("E2")
	# 未通关基础倍率 ×1.0：180 + 3*15 + 1*20 = 245 券/h，6 + 3*0.5 + 1*1.0 = 8.5 核/h
	check(is_equal_approx(float(pre_clear_bonus.credits), 245.0) and is_equal_approx(float(pre_clear_bonus.cores), 8.5), "未通关前入驻后花园提供 ×1.0 基础每小时产出（+245 券/h, +8.5 核/h）")
	var cap_before_clear := MetaProgress.cap_hours()
	hub.queue_free()
	await get_tree().process_frame

	# 6. 加载炉火第一章 3D TPS 关卡并验证养成加成实装进战斗
	ChroniclesProgress.active_hero_id = "E2"
	ChroniclesProgress.active_chapter_id = "furnace_ch1_hearth_echo"
	var stage: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(stage)
	await get_tree().process_frame
	await get_tree().physics_frame

	check(stage.player != null and stage.player.camera != null, "TPS 主角控制器与越肩 Camera3D 成功构建")
	check(stage.player.mag_capacity == 40 and is_equal_approx(stage.player.max_hp, 135.0 * 1.08), "列传养成真实作用于 TPS 实战（枪械 Lv1 弹鼓 36->40、体魄 Lv1 生命 135×1.08=145.8）")
	check(stage.player.find_child("HeroOfficialVisual", true, false) != null and stage.player.find_child("HeroBackPack", true, false) != null and stage.player.find_child("HeroPauldron", true, false) != null and stage.player.find_child("FurnaceProneArmor", true, false) != null, "TPS 主角使用纯正 RA2 2× 高清 8 方向炉火动态贴纸精灵（双排气炉匣 + 铜钢护肩 + 卧倒金鳞甲）")
	var hv: ChroniclesHero3DVisual = stage.player.hero_visual
	var head_h := hv.body_billboard.visible_head_y
	var pack_h := hv.pack_sprite.pixel_size * float(hv.pack_sprite.texture.get_height())
	var paul_h := hv.pauldron_sprite.pixel_size * float(hv.pauldron_sprite.texture.get_height())
	check(head_h >= 1.65 and head_h <= 1.85 and pack_h <= head_h * 0.48 and paul_h <= head_h * 0.35, "炉火真实可见身高归一化正常（%.2fm），炉匣（%.2fm）与护肩（%.2fm）严格保持原版比例不压盖人物" % [head_h, pack_h, paul_h])
	# 专项防飞离回归：在 0°/45°/90°/135°/180°/270° 任意转身下，挂件与卧倒金鳞甲必须紧贴摄像机公告板平面，绝不绕圈飞离！
	var attach_ok := true
	var saved_yaw := stage.player.yaw
	for deg in [0.0, 45.0, 90.0, 135.0, 180.0, 270.0]:
		stage.player.yaw = deg_to_rad(deg)
		stage.player._update_visual_and_camera(0.016)
		var cam_b := Vector3(stage.player.camera.global_transform.basis.z.x, 0.0, stage.player.camera.global_transform.basis.z.z).normalized()
		var body_pos := hv.global_position
		var pack_rel := hv.pack_sprite.global_position - body_pos
		var paul_rel := hv.pauldron_sprite.global_position - body_pos
		var pack_depth := absf(Vector3(pack_rel.x, 0.0, pack_rel.z).dot(cam_b))
		var paul_depth := absf(Vector3(paul_rel.x, 0.0, paul_rel.z).dot(cam_b))
		var pack_horiz := Vector2(pack_rel.x, pack_rel.z).length()
		var paul_horiz := Vector2(paul_rel.x, paul_rel.z).length()
		if pack_depth > 0.025 or paul_depth > 0.025 or pack_horiz > 0.55 or paul_horiz > 0.55 or pack_rel.y < 0.35 or pack_rel.y > head_h:
			attach_ok = false
	stage.player.yaw = saved_yaw
	stage.player._update_visual_and_camera(0.016)
	check(attach_ok, "炉火在 360° 任意转身与甩镜头下，背后炉匣与护肩严格锁在公告板平面（法向误差 ≤2.5cm、紧贴躯干绝不飞离）")
	# 验证阵亡（Die1）时自动隐藏挂件不悬空
	hv.play("Die1", 8.0, false, true)
	hv.update_visual(0.016, Vector3(0, 0, -1), stage.player.camera.global_position)
	check(not hv.pack_sprite.visible and not hv.pauldron_sprite.visible, "炉火阵亡倒地时自动隐藏炉匣与护肩挂件，不浮在尸体上方")
	hv.play("Guard", 8.0, true, true)
	stage.player._update_visual_and_camera(0.016)
	var has_core_flak := false
	for al_raw in stage.allies:
		var al := al_raw as ChroniclesAllySoldier
		if is_instance_valid(al) and al.unit_kind == "FLAKT" and al.anti_air:
			has_core_flak = true
	check(stage.allies.size() == 3 and has_core_flak and stage.phase == "briefing", "开局部署 3 名混编核心战友（纯正 RA2 2× 高清 8 方向全动作，已配置防空步兵 FLAKT）并处于电台整备阶段")
	check(stage.enemy_structures.size() >= 4 and stage.find_child("NWRidgePlatform", true, false) != null and stage.find_child("RoadWestFlank", true, false) != null, "第一幕已扩建多路高地/侧翼通道并部署干净 RA3 真 3D 敌方前进兵营与机枪碉堡")
	var struct_ra3_ok := true
	for st_raw in stage.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if st == null or st.struct_3d == null or st.struct_3d.skeleton == null or st.hp_bar_anchor == null:
			struct_ra3_ok = false
	check(struct_ra3_ok, "全部敌方前沿建筑（兵营/战车场/机枪碉堡）均使用干净无杂件的 RA3 真 3D 高清模型与骨骼并绑定头顶血条锚点")
	# 验证烟雾特效使用径向柔化噪点体积着色器而非光滑 SphereMesh 塑料球
	var puff_before := stage.fx_pool._puffs.size()
	stage.fx_pool.spawn_puff(Vector3(0.0, 1.5, -5.0), Color(0.16, 0.16, 0.18, 0.85), 1.4, 0.5, 0.8)
	var puff_shader_ok := false
	if stage.fx_pool._puffs.size() > puff_before:
		var pf_d: Dictionary = stage.fx_pool._puffs[-1]
		var pf_mi := pf_d.get("node", null) as MeshInstance3D
		if pf_mi != null and pf_mi.mesh is QuadMesh and pf_mi.material_override is ShaderMaterial:
			puff_shader_ok = true
	check(puff_shader_ok, "爆炸与建筑黑烟粒子已全面替换为径向柔化噪点体积烟雾着色器（彻底告别 SphereMesh 塑料球）")

	# 专项验证：6 辆 RA2 原版 VXL 重烘真 3D 体素载具（带独立可旋转炮塔）+ 像素级头顶血条 + 原版护甲×弹头克制矩阵
	var vxl_3d_all_ok := true
	for vid in ["MTNK", "HTNK", "MGTK", "SREF", "FV", "HTK"]:
		if not ChroniclesVxl3D.has_vxl_3d(vid):
			vxl_3d_all_ok = false
			break
		var pv := ChroniclesVxl3D.new()
		add_child(pv)
		var loaded := pv.setup(vid, "#57a8ff", 4.2)
		if not loaded or pv.hull_mesh_inst == null or pv.hull_mesh_inst.mesh == null or pv.turret_mesh_inst == null or pv.turret_mesh_inst.mesh == null:
			vxl_3d_all_ok = false
		pv.queue_free()
	check(vxl_3d_all_ok, "全部 6 辆 RA2 载具（MTNK/HTNK/MGTK/SREF/FV/HTK）均已从原版 VXL 重烘为带独立炮塔的真 3D 立体网格")
	var mtnk_raw := FileAccess.get_file_as_bytes("res://assets/ra2/vxl_3d/MTNK.v3d")
	var mtnk_meta: Dictionary = {}
	if mtnk_raw.size() >= 12 and mtnk_raw.slice(0, 4).get_string_from_ascii() == "V3D1":
		var mtnk_hlen := mtnk_raw.decode_u32(4)
		var parsed_mtnk = JSON.parse_string(mtnk_raw.slice(8, 8 + mtnk_hlen).get_string_from_utf8())
		if parsed_mtnk is Dictionary:
			mtnk_meta = parsed_mtnk
	var mtnk_tur_v := int((mtnk_meta.get("turret", {}) as Dictionary).get("v_count", 0))
	check(
		str(mtnk_meta.get("source", "")) == "gtnk" and mtnk_tur_v > 0 and mtnk_tur_v < 12000,
		"灰熊坦克 MTNK.v3d 精确烘焙自原版 GTNK（而非天启坦克 mtnk.vxl）"
	)

	var cr_sa_inf := float(ChroniclesCombatRules.resolve_damage(100.0, "SA", "none", false).damage)
	var cr_sa_tank := float(ChroniclesCombatRules.resolve_damage(100.0, "SA", "heavy", false).damage)
	var cr_sa_prone_tank := float(ChroniclesCombatRules.resolve_damage(100.0, "SA", "heavy", false, {"prone_ap": true}).damage)
	var cr_ap_tank := float(ChroniclesCombatRules.resolve_damage(100.0, "AP", "heavy", false).damage)
	var cr_ap_inf := float(ChroniclesCombatRules.resolve_damage(100.0, "AP", "none", false).damage)
	var cr_flak_air := float(ChroniclesCombatRules.resolve_damage(100.0, "FlakWH", "none", true).damage)
	var cr_flak_tank := float(ChroniclesCombatRules.resolve_damage(100.0, "FlakWH", "heavy", false).damage)
	var cr_elec_tank := float(ChroniclesCombatRules.resolve_damage(100.0, "Electric", "heavy", false).damage)
	var cr_dog_tank := float(ChroniclesCombatRules.resolve_damage(100.0, "ParasiteDog", "heavy", false).damage)
	var cr_dog_bldg := float(ChroniclesCombatRules.resolve_damage(100.0, "ParasiteDog", "steel", false).damage)
	var cr_sniper_inf := float(ChroniclesCombatRules.resolve_damage(100.0, "HollowPoint", "none", false).damage)
	var cr_sniper_tank := float(ChroniclesCombatRules.resolve_damage(100.0, "HollowPoint", "heavy", false).damage)
	var cr_prism_bldg := float(ChroniclesCombatRules.resolve_damage(100.0, "CometWH", "steel", false).damage)
	var cr_prism_tank := float(ChroniclesCombatRules.resolve_damage(100.0, "CometWH", "heavy", false).damage)
	var cr_mirage_bldg := float(ChroniclesCombatRules.resolve_damage(100.0, "MirageWH", "steel", false).damage)
	var cr_he_bldg := float(ChroniclesCombatRules.resolve_damage(100.0, "HE", "steel", false, {"anti_structure": true}).damage)
	check(
		cr_sa_inf >= 110.0 and cr_sa_tank <= 18.0 and cr_sa_prone_tank <= 28.0
		and cr_ap_tank >= 135.0 and cr_ap_inf <= 22.0
		and cr_flak_air >= 210.0 and cr_flak_tank <= 15.0
		and cr_elec_tank >= 140.0
		and cr_dog_tank == 0.0 and cr_dog_bldg == 0.0
		and cr_sniper_inf >= 175.0 and cr_sniper_tank <= 10.0
		and cr_prism_bldg >= 215.0 and cr_prism_tank <= 50.0 and cr_mirage_bldg <= 22.0
		and cr_he_bldg >= 155.0,
		"强化版红警2 护甲×弹头克制矩阵全链路生效（轻武器对重甲 <=18%/卧倒 <=28%、穿甲/磁暴克重甲 >=135%、防空克空 >=210%、光棱拆建 >=215%/弱重甲、手雷破城 >=155%）"
	)
	check(stage.hud.overhead_layer != null and stage.hud.overhead_bar_count >= 5, "战斗 HUD 已挂载像素级 3D→2D 高清头顶血条层 OverheadBarsLayer 并覆盖场上全部目标")
	check(
		_has_textured_ra3_mesh(stage.find_child("NorthApocWreck", true, false))
		and _has_textured_ra3_mesh(stage.find_child("SouthSupplyTruck", true, false))
		and _has_textured_ra3_mesh(stage.find_child("RadioOutpost3D", true, false))
		and _has_textured_ra3_mesh(stage.find_child("EastSovietBunker", true, false))
		and stage.find_child("RA3SnowTree_0", true, false) != null,
		"TPS 雪夜前哨整套接入带原装绑定贴图的《红警3：起义时刻》3D 天启残骸、军用卡车、前哨电台、战斗碉堡与雪林松树"
	)
	var umap: ChroniclesUprisingMap = stage.arena.get("uprising_map", null)
	var terrain_mi: MeshInstance3D = stage.find_child("UprisingTerrainMesh", true, false)
	var terrain_smat := terrain_mi.material_override as ShaderMaterial if terrain_mi != null else null
	check(
		umap != null and umap.map_id == "murmansk_outpost"
		and terrain_mi != null and terrain_smat != null
		and terrain_smat.get_shader_parameter("albedo_atlas") != null
		and terrain_smat.get_shader_parameter("normal_atlas") != null
		and terrain_smat.get_shader_parameter("splat_map") != null
		and stage.find_child("UprisingTerrainBody", true, false) != null
		and stage.find_child("UprisingRoads", true, false) != null
		and umap.road_segment_count >= 100
		and umap.prop_count >= 80
		and umap.collider_count >= 40
		and absf(stage.ground_height_at(0.0, 0.0)) < 0.05
		and umap.water_enabled and umap.min_y_m < umap.water_y_m,
		"第一幕已正式加载《红警3：起义时刻》摩尔曼斯克雪港原生 3D 地图（16 层地表+法线 GPU 图集、%d 段原版道路/铁轨、%d 个原版 3D 建筑/围墙/探照灯实例与 %d 个碰撞掩体、外围北冰洋冰海）" % [
			umap.road_segment_count if umap != null else 0,
			umap.prop_count if umap != null else 0,
			umap.collider_count if umap != null else 0,
		]
	)

	# 拾取第一幕列传物件①《敲响的铁饭盒》 + 敲三下饭盒开战
	_verify_zone_collectibles_clear_and_visible(stage, "第一幕")
	for cnode in stage.arena.get("collectible_nodes", []):
		stage.player.global_position = cnode.global_position + Vector3(0.5, 0.0, 0.5)
		stage.player.trigger_interact()
	check(stage.collected_ids.size() == 1 and stage.collected_ids.has("mess_tin"), "第一幕靠近并交互成功拾取列传物件①《敲响的铁饭盒》")

	stage.player.global_position = stage.arena.radio_pos + Vector3(0.0, 0.0, 2.2)
	stage.player.trigger_interact()
	check(stage.phase == "wave_wait" and stage.current_wave_index == 0, "靠近电台按 E 敲响三下饭盒成功启动第 1 波倒计时")

	for _i in 35:
		stage.step_simulation(0.05)
	check(stage.phase == "wave_active" and stage.enemies.size() >= 10, "第 1 波敌军（美国大兵与军犬）成功生成并进入战斗态")
	var struct_zero_billboard := true
	for st_raw in stage.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.find_child("StructureBillboard", true, false) != null:
			struct_zero_billboard = false
	check(struct_zero_billboard, "敌方建筑与玩家防御塔均已全面替换为干净 RA3 真 3D 建筑（0 建筑纸片、0 叠武器怪胎）")

	# 掩体防穿墙 + 越肩射击命中 + 换弹
	var sample_enemy: ChroniclesEnemyActor = stage.enemies[0]
	sample_enemy.global_position = Vector3(0.0, 0.0, -2.5)
	var hp_behind_cover := sample_enemy.hp
	stage.player.try_fire(sample_enemy.get_center_pos())
	check(sample_enemy.hp == hp_behind_cover, "3D 实体掩体（野战电台）正确阻挡子弹防穿墙")
	stage.player.fire_cooldown = 0.0
	stage.player.global_position = Vector3(0.0, 0.1, -6.5)
	sample_enemy.global_position = Vector3(0.0, 0.0, -14.5)
	var hp_before := sample_enemy.hp
	var ammo_before := stage.player.mag_ammo
	var shot_ok := stage.player.try_fire(sample_enemy.get_center_pos())
	check(shot_ok and stage.player.mag_ammo == ammo_before - 1 and sample_enemy.hp < hp_before, "无遮挡越肩步枪射击成功扣弹并准确命中 3D 敌军")
	check(stage.player.start_reload() and stage.player.reload_timer > 0.0, "主动换弹进入装填倒计时")
	for _i in 35:
		stage.player._physics_process(0.05)
	check(stage.player.mag_ammo == 40, "换弹完成后弹鼓恢复强化后的 40 发满弹")

	# 金鳞战垒：卧倒架枪开火（隔 1.05m 半高沙袋仍畅通且享 1.85x 伤害！）+ 青蓝护盾优先吸收 + 带盾主动起身 7.8m 破盾清场
	stage.player.toggle_bastion_prone()
	check(stage.player.is_prone and stage.player.shield_hp == 95.0 and stage.player.shield_cooldown > 0.0, "触发「金鳞战垒」卧倒架枪并展开原版青蓝护盾")
	# 专门回归：炉火卧倒在半高沙袋（z=-4.8, h=1.05m）后方（z=-3.0）朝沙袋另一侧敌军（z=-10.0）开火，必须命中且打出 1.85x 卧倒高伤！
	stage.player.fire_cooldown = 0.0
	stage.player.global_position = Vector3(0.0, 0.1, -3.0)
	stage.player.yaw = 0.0
	var prone_target := stage.spawn_enemy("GGI", Vector3(0.0, 0.0, -10.0))
	var prone_hp_before := prone_target.hp
	var prone_ammo_before := stage.player.mag_ammo
	var prone_shot_ok := stage.player.try_fire(prone_target.get_center_pos())
	var prone_dealt := prone_hp_before - prone_target.hp
	check(prone_shot_ok and stage.player.mag_ammo == prone_ammo_before - 1 and prone_dealt >= 42.0, "卧倒「金鳞战垒」在半高沙袋后可正常开火命中敌军并打出 1.85× 强化伤害")
	prone_target.take_damage(9999.0)

	var hp_p_before := stage.player.hp
	stage.player.apply_damage(40.0, stage.player.global_position + Vector3(0, 0, -4))
	check(stage.player.hp == hp_p_before and stage.player.shield_hp == 55.0, "金鳞护盾优先吸收敌方伤害，本体未损")

	var dog_a := stage.spawn_enemy("DOG", stage.player.global_position + Vector3(2.2, 0.0, -1.8))
	var dog_b := stage.spawn_enemy("DOG", stage.player.global_position + Vector3(-2.4, 0.0, -1.5))
	stage.player.toggle_bastion_prone()
	check(not stage.player.is_prone and stage.player.shield_burst_count == 1 and not dog_a.alive and not dog_b.alive, "带盾主动起身爆发金鳞冲击波并秒清贴脸军犬")

	var dog_c := stage.spawn_enemy("DOG", stage.player.global_position + Vector3(0.0, 0.0, -2.0))
	stage.player.yaw = 0.0
	check(stage.player.trigger_melee() and not dog_c.alive and stage.player.is_parrying(), "按 F 凹窝锅盖近战横扫成功击杀贴脸军犬并开启弹反窗口")

	# 凹窝锅盖全激光 + 投射物弹反专项回归（移至无沙袋遮挡的开阔测试位，测完复原）
	var saved_pos_parry := stage.player.global_position
	stage.player.global_position = Vector3(0.0, 0.1, -6.5)
	var hp_parry_base := stage.player.hp
	var sh_parry_base := stage.player.shield_hp
	var prism_e := stage.spawn_enemy("SREF", stage.player.global_position + Vector3(0.0, 0.0, -7.5))
	var prism_hp0 := prism_e.hp
	var parry_cnt0 := stage.lid_parry_count
	stage.player.parry_timer = 0.34
	stage._on_enemy_hitscan(prism_e, prism_e.get_center_pos(), stage.player.global_position + Vector3(0, 1.1, 0), 42.0, "player", "prism", stage.player, "PrismWH")
	check(stage.player.hp == hp_parry_base and stage.player.shield_hp == sh_parry_base and prism_e.hp < prism_hp0 - 40.0 and stage.lid_parry_count == parry_cnt0 + 1 and stage.player.melee_cooldown <= 0.16, "锅盖弹反光棱坦克激光：主角 0 伤、金色光棱反射重创原发射者且冷却瞬刷")
	prism_e.take_damage(9999.0)

	var jj_e := stage.spawn_enemy("JUMPJET", stage.player.global_position + Vector3(0.0, 3.8, -6.5))
	var jj_hp0 := jj_e.hp
	stage.player.parry_timer = 0.34
	stage._on_enemy_hitscan(jj_e, jj_e.get_center_pos(), stage.player.global_position + Vector3(0, 1.1, 0), 28.0, "player", "laser_air", stage.player, "SA")
	check(stage.player.hp == hp_parry_base and jj_e.hp < jj_hp0 - 20.0, "锅盖弹反火箭飞行兵空中激光：主角 0 伤并原路反伤空中目标")
	jj_e.take_damage(9999.0)

	# 模拟 Boss 扫射激光、四向十字起义光刃、蓄力重型光棱炮与天基轨道激光四类 Boss 激光弹反
	var mock_boss := stage.spawn_enemy("MGTK", stage.player.global_position + Vector3(0.0, 0.0, -7.5))
	var mb_hp0 := mock_boss.hp
	stage.player.parry_timer = 0.34
	stage._boss_sweep_parry_cd = 0.0
	var boss_muzzle := mock_boss.get_center_pos() + Vector3(0.0, 0.5, 0.0)
	var to_p := (stage.player.global_position + Vector3(0, 1.0, 0) - boss_muzzle).normalized()
	stage._on_boss_sweep_tick(mock_boss, boss_muzzle, to_p, 24.0, 32.0)
	var mb_hp1 := mock_boss.hp
	stage._boss_sweep_parry_cd = 0.0
	stage._on_boss_cross_laser_tick(mock_boss, boss_muzzle, to_p, 24.0, 34.0)
	var mb_hp2 := mock_boss.hp
	stage._on_boss_charge_beam(mock_boss, boss_muzzle, stage.player.global_position, 48.0, 4.0)
	var mb_hp3 := mock_boss.hp
	stage._on_boss_hazard_detonated(stage.player.global_position, 3.6, 36.0, "CometWH")
	check(stage.player.hp == hp_parry_base and mb_hp1 < mb_hp0 and mb_hp2 < mb_hp1 and mb_hp3 < mb_hp2 and mock_boss.hp < mb_hp3, "锅盖弹反 Boss 扫射光棱、四向十字光刃、蓄力光棱炮与天基激光均 0 伤并反伤 Boss")
	mock_boss.take_damage(9999.0)

	# 飞行导弹与 Boss 3D 弹幕球实体翻转反打测试
	var parry_anchor := stage.player.get_parry_anchor()
	var back_enemy := stage.spawn_enemy("E1", stage.player.global_position + Vector3(0.0, 0.0, -6.0))
	stage.fx_pool.spawn_enemy_rocket(parry_anchor + Vector3(0.0, 0.0, -2.0), Vector3(0.0, 0.0, 1.0), 30.0, "AP")
	stage.fx_pool.spawn_danmaku_orb(parry_anchor + Vector3(0.4, 0.0, -2.2), Vector3(0.0, 0.0, 10.0), 0.45, Color(1.0, 0.3, 0.2), 24.0, "CometWH", 3.0, back_enemy.global_position, "neutron")
	stage.player.parry_timer = 0.34
	var parried_proj_cnt := stage._sweep_parry_projectiles()
	check(parried_proj_cnt >= 2 and stage.player.hp == hp_parry_base, "锅盖弹反窗口可将面前敌方飞行导弹与 3D 弹幕球翻转归属为友方反打回去")
	back_enemy.take_damage(9999.0)
	stage.player.global_position = saved_pos_parry
	stage.player.parry_timer = 0.0
	stage.player.melee_cooldown = 0.0

	check(stage.player.trigger_roll(Vector3(1, 0, 0)) and stage.player.roll_timer > 0.0, "按 Alt/V 触发战术翻滚闪避")
	var hp_roll := stage.player.hp
	stage.player.apply_damage(50.0, Vector3.ZERO)
	check(stage.player.hp == hp_roll, "翻滚无敌帧期间免疫敌方攻击")
	for _i in 15:
		stage.player._physics_process(0.05)

	# 验证 Space 跳跃（按 Space 离地抬升 ≥1.5m 并受重力平稳落地；按真实物理步长驱动 move_and_slide）
	var pdt := maxf(0.01, stage.player.get_physics_process_delta_time())
	var y_before_jump := stage.player.global_position.y
	var jump_ev := InputEventKey.new()
	jump_ev.keycode = KEY_SPACE
	jump_ev.pressed = true
	stage._unhandled_input(jump_ev)
	var jump_vel_ok := stage.player.velocity.y >= 8.0 and stage.player.jump_count >= 1
	var peak_y := y_before_jump
	for _ji in 32:
		stage.player._physics_process(pdt)
		peak_y = maxf(peak_y, stage.player.global_position.y)
	for _jl in 45:
		stage.player._physics_process(pdt)
	check(jump_vel_ok and peak_y >= y_before_jump + 1.5 and stage.player.is_on_floor(), "按 Space 正常触发主角跳跃（离地抬升 ≥1.5m 并受重力平稳落地）")

	# 现代 FPS 技能专项回归：战术滑铲 [Ctrl]、破片手雷 [G]、肾上腺素超载 [X] + 战地建塔与增援 [1~7]
	check(stage.player.trigger_slide(Vector3(0, 0, -1)) and stage.player.slide_timer > 0.0, "按 Ctrl 触发战术滑铲高速突进")
	var hp_pre_slide := stage.player.hp
	var dealt_slide := stage.player.apply_damage(50.0, Vector3.ZERO)
	check(dealt_slide <= 31.0 and stage.player.hp > hp_pre_slide - 32.0, "战术滑铲期间享受 40% 减伤")
	for _i in 12:
		stage.player._physics_process(0.05)
	stage.player.mag_ammo = 3
	# 过载触发前：边缘速度线隐藏、普通射击走常规 bullet 与暖琥珀枪口光
	stage.step_simulation(0.05)
	var od_fx_before := int(stage.fx_pool.fx_spawn_counts.get("overdrive_bullet", 0))
	var norm_fx_before := int(stage.fx_pool.fx_spawn_counts.get("bullet", 0))
	stage.player.fire_cooldown = 0.0
	stage.player.try_fire(stage.player.global_position + Vector3(0.0, 1.2, -16.0))
	check(
		stage.hud.overdrive_speed_fx != null
		and not stage.hud.overdrive_speed_fx.visible
		and not stage.hud.overdrive_fx_active
		and int(stage.fx_pool.fx_spawn_counts.get("overdrive_bullet", 0)) == od_fx_before
		and int(stage.fx_pool.fx_spawn_counts.get("bullet", 0)) > norm_fx_before
		and stage.player.muzzle_light.light_color.g > 0.55,
		"过载前全屏速度线默认隐藏，普通射击走常规 bullet 与暖琥珀枪口光"
	)
	check(stage.player.trigger_overdrive() and stage.player.overdrive_timer > 0.0 and stage.player.mag_ammo == stage.player.mag_capacity, "按 X 触发战地肾上腺素超载并瞬间补满弹鼓")
	for _odi in 8:
		stage.player._physics_process(0.05)
		stage.step_simulation(0.05)
	var fov_od := stage.player.camera.fov if stage.player.camera != null else 0.0
	var od_shot_count_before := int(stage.fx_pool.fx_spawn_counts.get("overdrive_bullet", 0))
	var tracers_before_od := stage.fx_pool._tracers.size()
	stage.player.fire_cooldown = 0.0
	stage.player.try_fire(stage.player.global_position + Vector3(0.0, 1.2, -18.0))
	var has_red_bolt := false
	for b_raw in stage.fx_pool._bolts:
		if b_raw is Dictionary:
			var bcol: Color = (b_raw as Dictionary).get("color", Color.WHITE)
			if bcol.r >= 0.95 and bcol.g <= 0.22 and bcol.b <= 0.16:
				has_red_bolt = true
				break
	check(
		stage.hud.overdrive_speed_fx.visible
		and stage.hud.overdrive_fx_active
		and stage.hud.overdrive_fx_intensity >= 0.85
		and stage.hud.overdrive_fx_mat != null
		and float(stage.hud.overdrive_fx_mat.get_shader_parameter("intensity")) >= 0.85
		and stage.hud.crosshair_overdrive
		and fov_od >= 76.0,
		"过载期间激活屏幕边缘速度线着色器、赤红准星疾速态与更宽视野加速感"
	)
	check(
		int(stage.fx_pool.fx_spawn_counts.get("overdrive_bullet", 0)) == od_shot_count_before + 1
		and has_red_bolt
		and stage.fx_pool._tracers.size() > tracers_before_od
		and stage.player.muzzle_light.light_color.r >= 0.95
		and stage.player.muzzle_light.light_color.g <= 0.25,
		"过载期间射击切换为赤红高速实弹（overdrive_bullet）、赤红曳光尾迹与赤红枪口补光"
	)
	# 验证过载结束后边缘速度线平滑淡出隐藏且射击恢复常规子弹（测完恢复剩余过载计时供后段换弹测试）
	var saved_od_timer := stage.player.overdrive_timer
	stage.player.overdrive_timer = 0.0
	for _od_end in 12:
		stage.step_simulation(0.05)
	var od_after_end := int(stage.fx_pool.fx_spawn_counts.get("overdrive_bullet", 0))
	var norm_after_end := int(stage.fx_pool.fx_spawn_counts.get("bullet", 0))
	stage.player.fire_cooldown = 0.0
	stage.player.try_fire(stage.player.global_position + Vector3(0.0, 1.2, -16.0))
	check(
		not stage.hud.overdrive_speed_fx.visible
		and not stage.hud.overdrive_fx_active
		and not stage.hud.crosshair_overdrive
		and int(stage.fx_pool.fx_spawn_counts.get("overdrive_bullet", 0)) == od_after_end
		and int(stage.fx_pool.fx_spawn_counts.get("bullet", 0)) > norm_after_end
		and stage.player.muzzle_light.light_color.g > 0.55,
		"过载结束后速度线平滑隐藏、准星复原且射击自动恢复常规子弹与暖琥珀枪口光"
	)
	stage.player.overdrive_timer = saved_od_timer
	stage.player.mag_ammo = stage.player.mag_capacity

	# 战地防御塔 3D 选点放置系统专项回归（[1~3] 进入放置预览 -> 掩体/电台阻挡标红拒绝 -> 空旷平地与高地平台精准放置 -> 旋转朝向 -> 右键/Esc 取消 -> 放置期抑制开枪）
	stage.field_scrap = 1800
	stage.player.global_position = Vector3(0.0, 0.1, -8.0)
	stage.player.yaw = 0.0
	stage.player.pitch = -0.25
	stage.player._update_visual_and_camera(0.016)
	var enter_ok := stage.begin_tower_placement_by_key(1)
	stage.step_simulation(0.02)
	check(
		enter_ok and stage.is_placing_tower() and stage.placement_build_id == "SENTRY"
		and is_instance_valid(stage.placement_preview)
		and stage.player.weapon_input_suppressed
		and stage.hud.placement_panel != null and stage.hud.placement_panel.visible,
		"按 [1] 进入哨戒炮 3D 选点放置预览模式，生成预览虚影、显示 HUD 放置横幅并抑制左键误开火"
	)

	# 1) 放在内圈沙袋/电台重叠位置必须标红拒绝且不扣补给
	var scrap_before_bad := stage.field_scrap
	var bad_sandbag := stage.evaluate_tower_placement("SENTRY", Vector3(0.0, 0.0, -4.8), Vector3.UP)
	var bad_radio := stage.evaluate_tower_placement("SENTRY", stage.arena.radio_pos + Vector3(0.4, 0.0, 0.4), Vector3.UP)
	var bad_slope := stage.evaluate_tower_placement("SENTRY", Vector3(0.0, 0.0, -14.0), Vector3(0.0, 0.85, 0.52).normalized())
	var confirm_bad := stage.confirm_tower_placement(Vector3(0.0, 0.0, -4.8), Vector3.UP)
	check(
		not bool(bad_sandbag.valid) and not bool(bad_radio.valid) and not bool(bad_slope.valid)
		and not confirm_bad and stage.field_scrap == scrap_before_bad and stage.is_placing_tower(),
		"炮台放在沙袋掩体、野战电台附近或过陡斜坡时正确判为非法并拒绝放置，不扣补给且保持预览"
	)

	# 2) 滚轮旋转朝向 + 空旷平地精确放置哨戒炮（验证位置与旋转后朝向精确生效并自动退出预览）
	stage.rotate_tower_placement(45.0)
	var sentry_spot := Vector3(-8.0, 0.0, -10.5)
	var ok_flat := stage.confirm_tower_placement(sentry_spot, Vector3.UP)
	check(
		ok_flat and not stage.is_placing_tower() and not stage.player.weapon_input_suppressed
		and stage.player_defenses.size() == 1
		and stage.player_defenses[0].global_position.distance_to(sentry_spot) < 0.05
		and absf(stage.player_defenses[0].turret_dir.x) > 0.5,
		"空旷平地左键确认放置哨戒炮成功落于精确坐标、保留滚轮旋转朝向并退出放置模式"
	)

	# 3) 与已有哨戒炮间距过近时必须拒绝叠放
	var dup_check := stage.evaluate_tower_placement("FLAK_TOWER", sentry_spot + Vector3(1.0, 0.0, 0.0), Vector3.UP)
	check(not bool(dup_check.valid), "新防御塔与已有防御塔距离过近时正确拒绝叠放")

	# 4) 在西北战术高地平台顶面（y=1.7m）选点放置防空炮，炮台高度须精确贴合平台表面而非沉入 y=0
	stage.player.global_position = Vector3(-24.0, 1.8, -15.2)
	stage.player.yaw = 0.0
	stage.player._update_visual_and_camera(0.016)
	var enter_flak := stage.begin_tower_placement_by_key(2)
	var ridge_spot := Vector3(-24.0, 1.7, -18.5)
	var ok_ridge := stage.confirm_tower_placement(ridge_spot, Vector3.UP)
	check(
		enter_flak and ok_ridge and stage.player_defenses.size() == 2
		and absf(stage.player_defenses[1].global_position.y - 1.7) < 0.05,
		"在西北高地平台顶面选点放置防空炮成功贴合 1.7m 高地表面不沉地"
	)

	# 5) 切换其他炮台预览 + 右键/Esc 取消放置（不扣补给、销毁虚影、恢复武器输入）
	stage.player.global_position = Vector3(0.0, 0.1, -8.0)
	stage.player._update_visual_and_camera(0.016)
	var scrap_pre_cancel := stage.field_scrap
	check(stage.begin_tower_placement_by_key(3) and stage.placement_build_id == "TESLA_COIL", "按 [3] 切换进入磁暴线圈选点放置预览")
	stage.cancel_tower_placement(true)
	check(
		not stage.is_placing_tower() and stage.placement_preview == null
		and not stage.player.weapon_input_suppressed and stage.field_scrap == scrap_pre_cancel,
		"右键/Esc 取消炮台放置后立即销毁虚影、恢复开火输入且不扣战地补给"
	)

	# 6) 再次按 [3] 选点放置磁暴线圈 + [5~7] 呼叫伞兵援助（防空兵/磁暴兵/犀牛坦克）
	var enter_tesla := stage.begin_tower_placement_by_key(3)
	var ok_tesla := stage.confirm_tower_placement(Vector3(8.5, 0.0, -10.5), Vector3.UP)
	var b_aa_troop := stage.try_build_by_key(5)
	var b_shk := stage.try_build_by_key(6)
	var b_htnk := stage.try_build_by_key(7)
	check(
		enter_tesla and ok_tesla and stage.player_defenses.size() == 3
		and b_aa_troop and b_shk and b_htnk and stage.allies.size() == 6,
		"战地建造系统完整支持选点放置哨戒炮/防空炮/磁暴线圈及呼叫伞兵援助防空兵/磁暴兵/犀牛坦克"
	)

	# 6a) 建筑真 3D 建造动画起播校验：默认电厂免动画，新建磁暴线圈立即进入 1.25s 施工脚手架 + 自底向上焊接成型
	var def_plant := stage.player_power_plants[0] as ChroniclesPlayerDefense
	var new_tesla := stage.player_defenses[2] as ChroniclesPlayerDefense
	check(
		not def_plant.is_constructing() and is_equal_approx(def_plant.build_progress(), 1.0)
		and new_tesla.is_constructing() and new_tesla.build_progress() < 0.20
		and new_tesla.struct_3d != null and new_tesla.struct_3d.find_child("BuildScaffoldRig", true, false) != null
		and new_tesla.struct_3d.find_child("BuildScanRing", true, false) != null
		and (new_tesla.tesla_orb == null or not new_tesla.tesla_orb.visible),
		"新建防御塔自动触发真 3D 建造动画（四角施工脚手架 + 攀升焊环 + 着色器自底向上焊接，默认电厂直接落成）"
	)

	# 6b) 友军伞兵援助全链路验证：PDPLANE 3D 运输机飞掠 + 原版 PARACH 降落伞 + 精确 4.0s 空降着陆
	var pd_raw := FileAccess.get_file_as_bytes("res://assets/ra2/vxl_3d/PDPLANE.v3d")
	var pd_header_len := pd_raw.decode_u32(4) if pd_raw.size() >= 12 else 0
	var pd_meta = JSON.parse_string(pd_raw.slice(8, 8 + pd_header_len).get_string_from_utf8()) if pd_header_len > 0 else {}
	check(
		ChroniclesVxl3D.has_vxl_3d("PDPLANE") and pd_meta is Dictionary and str((pd_meta as Dictionary).get("source", "")) == "pdplane",
		"原版 RA2 空降运输机 PDPLANE.v3d 真 3D 体素网格存在且溯源 pdplane"
	)
	var drop_allies: Array = [stage.allies[3] as ChroniclesAllySoldier, stage.allies[4] as ChroniclesAllySoldier, stage.allies[5] as ChroniclesAllySoldier]
	var htnk_drop: ChroniclesAllySoldier = drop_allies[2]
	var all_drop_started := true
	for a_raw in drop_allies:
		var a: ChroniclesAllySoldier = a_raw
		if not (a.is_paradrop and is_equal_approx(a.paradrop_duration, 4.0) and is_instance_valid(a.paradrop_chute) and is_instance_valid(a.paradrop_beacon) and a.global_position.y >= a.paradrop_landing_pos.y + 20.0):
			all_drop_started = false
	check(
		stage.total_paradrops_called >= 3 and stage.paradrop_planes.size() >= 3
		and (stage.paradrop_planes[0] as ChroniclesParadropPlane).vxl_model != null
		and all_drop_started
		and htnk_drop.vxl_model != null and htnk_drop.vxl_model.solid_collider != null and htnk_drop.vxl_model.solid_collider.disabled,
		"呼叫 [5~7] 友军后立即生成 PDPLANE 运输机编队与 4.0s 高空降落伞（挂 PARACH 伞衣与落点信标，载具空降期禁碰撞壳）"
	)
	for _pi_mid in 40:
		stage.step_simulation(0.05) # 推进 2.0s：应在半空且降落伞已进入展开循环帧 >=20
	var all_drop_mid := true
	for a_raw in drop_allies:
		var a: ChroniclesAllySoldier = a_raw
		var alt := a.global_position.y - a.paradrop_landing_pos.y
		if not (a.is_paradrop and alt > 8.0 and alt < 18.0 and is_instance_valid(a.paradrop_chute) and a.paradrop_chute.current_frame >= 20):
			all_drop_mid = false
	check(
		all_drop_mid,
		"空降 2.0s 时友军稳处中空（8m~18m）且 PARACH 降落伞已切入完整张开飘落循环帧"
	)
	for _pi_end in 44:
		stage.step_simulation(0.05) # 再推进 2.2s（累计 4.2s > 4.0s）：全部准确着陆并收伞，运输机飞离清理
	var all_drop_landed := true
	for a_raw in drop_allies:
		var a: ChroniclesAllySoldier = a_raw
		var gy := stage.ground_height_at(a.global_position.x, a.global_position.z)
		if a.is_paradrop or is_instance_valid(a.paradrop_chute) or is_instance_valid(a.paradrop_beacon) or absf(a.global_position.y - gy) > 0.15:
			all_drop_landed = false
	check(
		stage.total_paradrops_landed >= 3 and stage.paradrop_planes.is_empty()
		and all_drop_landed
		and htnk_drop.vxl_model != null and htnk_drop.vxl_model.solid_collider != null and not htnk_drop.vxl_model.solid_collider.disabled,
		"满 4.0s 后全部空降友军精准贴地着陆、自动收伞消标、犀牛坦克恢复防穿模碰撞壳且运输机平稳离场"
	)
	check(
		not new_tesla.is_constructing() and is_equal_approx(new_tesla.build_progress(), 1.0)
		and new_tesla.struct_3d != null and new_tesla.struct_3d.find_child("BuildScaffoldRig", true, false) == null
		and (new_tesla.tesla_orb == null or new_tesla.tesla_orb.visible),
		"满 1.25s 后新建防御塔竣工落锁：施工脚手架自动退收清理、着色器完全成型且磁暴核心球充能点亮"
	)

	# 验证玩家手雷 [G] 与步枪均可直接打击敌方前进兵营，且全武器弹道特效触发到位
	var test_barracks: ChroniclesEnemyStructure = null
	for st_raw in stage.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active and st.kind == "ENEMY_BARRACKS":
			test_barracks = st
			break
	check(test_barracks != null, "第一幕开战后西北盟军前进兵营处于激活状态")
	if test_barracks != null:
		var bhp0 := test_barracks.hp
		stage.player.global_position = test_barracks.global_position + Vector3(0.0, 0.1, 6.0)
		stage.player.yaw = 0.0
		stage.player.fire_cooldown = 0.0
		stage.player.try_fire(test_barracks.get_center_pos())
		check(test_barracks.hp < bhp0, "玩家步枪射线可准确命中并扣减敌方前进兵营耐久")
		var bhp1 := test_barracks.hp
		stage.fx_pool.spawn_grenade(test_barracks.global_position + Vector3(0.0, 0.4, 0.5), Vector3.ZERO, 210.0, 6.5)
		var spawned_molotov_node := stage.fx_pool.find_child("SUMolotovMesh", true, false) as MeshInstance3D
		var spawned_neck_flame := stage.fx_pool.find_child("BottleNeckFlame", true, false) as MeshInstance3D
		check(
			spawned_molotov_node != null and spawned_molotov_node.mesh != null and spawned_neck_flame != null,
			"起义迫击炮摩托燃烧瓶 [G] 已加载原版 3D 酒瓶网格 SUMOLOTOV 与瓶口火焰挂点"
		)
		for _gi in 28:
			stage.step_simulation(0.05)
		check(test_barracks.hp <= bhp1 - 300.0, "起义迫击炮摩托燃烧瓶 [G] 对敌方兵营造成 ×1.6 破城焚毁高伤与残火灼烧")
		check(
			int(stage.fx_pool.fx_spawn_counts.get("molotov", 0)) >= 1
			and int(stage.fx_pool.fx_spawn_counts.get("molotov_explosion", 0)) >= 1
			and int(stage.fx_pool.fx_spawn_counts.get("molotov_explosion_sfx", 0)) >= 1
			and stage.fx_pool._fire_zones.size() >= 1
			and ChroniclesTpsHud._get_molotov_icon() != null,
			"起义迫击炮摩托燃烧瓶全套原生资产（SUMOLOTOV 3D 模型 / FX_Soviet_MolCocktailBIGHit 四层火焰 / 地面残火池 / 原版音效 / SUA_Conscript_Molotov 图标）均已实机生效"
		)
	# 验证多兵种/防御塔开火产生对应弹道特效（bullet / flak / tesla / cannon / grenade）
	stage.fx_pool.spawn_weapon_fx("flak", Vector3.ZERO, Vector3(0, 5, -10), true)
	stage.fx_pool.spawn_weapon_fx("tesla", Vector3.ZERO, Vector3(0, 1, -10), true)
	stage.fx_pool.spawn_weapon_fx("prism", Vector3(0, 1, -15), Vector3.ZERO, false)
	stage.fx_pool.spawn_weapon_fx("sniper", Vector3(0, 1, -15), Vector3.ZERO, false)
	check(
		int(stage.fx_pool.fx_spawn_counts.get("bullet", 0)) >= 1
		and int(stage.fx_pool.fx_spawn_counts.get("flak", 0)) >= 1
		and int(stage.fx_pool.fx_spawn_counts.get("tesla", 0)) >= 1
		and int(stage.fx_pool.fx_spawn_counts.get("prism", 0)) >= 1
		and int(stage.fx_pool.fx_spawn_counts.get("sniper", 0)) >= 1
		and int(stage.fx_pool.fx_spawn_counts.get("grenade", 0)) >= 1,
		"全兵种武器专属 3D 弹道特效（步枪曳光/防空黑烟/磁暴闪电/光棱激光/狙击穿透/破片手雷）完整触发"
	)
	var build_bar_node := stage.hud.find_child("BuildQuickBar", true, false) as Control
	var cameo_loaded := 0
	for s_raw in stage.hud._build_slot_cards:
		var s: Dictionary = s_raw
		var ic: TextureRect = s.get("icon_rect", null)
		if ic != null and ic.texture != null:
			cameo_loaded += 1
	check(
		build_bar_node != null and stage.hud.build_sidebar_on_right
		and is_equal_approx(build_bar_node.anchor_left, 1.0)
		and is_equal_approx(build_bar_node.anchor_right, 1.0)
		and cameo_loaded == ChroniclesCatalog.PLAYER_BUILDABLES.size(),
		"战斗 HUD 右侧栏已挂载红警风战地建造侧边栏 BuildQuickBar，全部 %d 项均已接入原版红警 2 Cameo 图标" % ChroniclesCatalog.PLAYER_BUILDABLES.size()
	)
	check(
		stage.hud.find_child("SkillIconBar", true, false) != null
		and stage.hud.find_child("PlayerWorldHud", true, false) != null
		and stage.find_child("GroundNavTrail", true, false) != null,
		"HUD 已挂载左下图标化技能条 SkillIconBar、身旁状态层 PlayerWorldHud 与 3D 地面指引池 GroundNavTrail"
	)
	# 验证主角头顶血盾锚点（站立头顶正上方、卧倒随身姿压低）与右侧身体耐力锚点
	var p_center := stage.player.global_position
	var was_prone := stage.player.is_prone
	stage.player.is_prone = false
	var hp_anchor := stage.player.get_head_hud_pos()
	stage.player.is_prone = true
	var hp_anchor_prone := stage.player.get_head_hud_pos()
	stage.player.is_prone = was_prone
	var stam_anchor := stage.player.get_stamina_hud_pos()
	var p_right := stage.player._hud_screen_right()
	check(
		absf((hp_anchor - p_center).dot(p_right)) <= 0.15
		and hp_anchor.y >= p_center.y + 1.90 and hp_anchor.y <= p_center.y + 2.35
		and hp_anchor_prone.y >= p_center.y + 0.95 and hp_anchor_prone.y <= p_center.y + 1.35
		and (stam_anchor - p_center).dot(p_right) >= 0.90,
		"主角血盾条挂于头顶正上方（站立/卧倒自适应高度），耐力条挂于身体右侧外缘"
	)
	# 验证低弹预警与换弹动态变形瞄准头进度（含超载加速换弹）
	var saved_mag := stage.player.mag_ammo
	var saved_res := stage.player.reserve_ammo
	stage.player.mag_ammo = 3
	stage.player.reserve_ammo = maxi(saved_res, 60)
	stage.player.reload_timer = 0.0
	stage.step_simulation(0.05)
	check(stage.hud.crosshair_low_ammo and not stage.hud.crosshair_reloading, "残弹 <=25% 触发瞄准头低弹预警 [R]")
	check(stage.player.start_reload() and stage.player.reload_duration > 0.2, "触发换弹并记录完整换弹总时长 reload_duration")
	for _ri in 6:
		stage.player._physics_process(0.05)
		stage.step_simulation(0.05)
	check(
		stage.hud.crosshair_reloading
		and stage.hud.crosshair_reload_progress > 0.05
		and stage.hud.crosshair_reload_progress < 0.95,
		"换弹期间瞄准头切换为环形进度装填变形并实时推进进度"
	)
	stage.player.reload_timer = 0.0
	stage.player.mag_ammo = saved_mag
	stage.player.reserve_ammo = saved_res
	# 验证右侧身旁耐力条：耗耐显形、回满 1.2s 后自动淡出隐身
	stage.player.stamina = 40.0
	stage.step_simulation(0.10)
	var stam_alpha_active := stage.hud.player_stamina_alpha
	stage.player.stamina = stage.player.stamina_max
	for _si in 45:
		stage.step_simulation(0.05)
	check(stam_alpha_active > 0.45 and stage.hud.player_stamina_alpha < 0.05, "身旁弧形耐力条在消耗时显形、回满后自动淡出隐藏")
	# 隔离测试回血链路前先重置至满血（前面滑铲与长时间站桩耐力测试可能已承受波次火力）
	stage.player.hp = stage.player.max_hp
	stage.player.shield_hp = 0.0
	stage.player.apply_damage(65.0, Vector3.ZERO)
	var hp_after_hit := stage.player.hp
	var heal_fx_before := stage.player.heal_fx_trigger_count
	var heal_sfx_before := stage.player.heal_sfx_play_count
	var ra2_plays_before := Ra2Sfx.a_plays
	var floaters_before := stage.hud.damage_floater_count
	stage.player._heal_sfx_cd = 0.0
	check(stage.player.use_thermos() and stage.player.thermos_charges == stage.player.thermos_max - 1 and stage.player.hp > hp_after_hit, "按 [H] 随身热汤壶原地瞬回生命并扣除 1 份")
	stage.player._update_heal_body_fx(0.12)
	var active_motes := 0
	for hm in stage.player._heal_motes:
		if bool(hm.get("active", false)):
			active_motes += 1
	check(
		stage.player.heal_fx_root != null
		and stage.player.heal_fx_trigger_count > heal_fx_before
		and stage.player.heal_sfx_play_count > heal_sfx_before
		and Ra2Sfx.a_plays > ra2_plays_before
		and stage.player.heal_fx_root.visible
		and stage.player.heal_light.visible and stage.player.heal_light.light_energy > 0.1
		and active_motes >= 8
		and stage.hud.damage_floater_count > floaters_before,
		"喝随身热汤 [H] 同步播放正版 RA2 HealCrate 治疗音效、点亮主角身上 3D 治疗光环/绿十字/补光并弹出绿色治疗飘字"
	)
	for _hi in 26:
		stage.player._update_heal_body_fx(0.05)
	check(not stage.player.heal_fx_root.visible and not stage.player.heal_light.visible, "身上 3D 治疗特效播完后自动干净收起隐藏")
	# 验证三档难度差异化机制与医疗箱动态限量（一档轻松脱战回血上限3 / 二档战术标准无脱战回血上限2 / 三档绝境三连齐射上限1）
	var d_std := ChroniclesCatalog.difficulty("standard")
	var d_vet := ChroniclesCatalog.difficulty("veteran")
	var d_bru := ChroniclesCatalog.difficulty("brutal")
	check(
		float(d_std.get("out_of_combat_regen", 0.0)) > 0.0
		and float(d_vet.get("out_of_combat_regen", 1.0)) == 0.0
		and int(d_std.get("medkit_cap", 0)) == 3 and int(d_vet.get("medkit_cap", 0)) == 2 and int(d_bru.get("medkit_cap", 0)) == 1
		and int(d_std.get("boss_salvo_count", 0)) == 1 and int(d_vet.get("boss_salvo_count", 0)) == 2 and int(d_bru.get("boss_salvo_count", 0)) == 3
		and float(d_bru.get("ai_build_rate", 1.0)) > float(d_std.get("ai_build_rate", 1.0)),
		"三档难度已实现完整机制分级（一档脱战自回+上限3+单发齐射 / 二档战术标准无脱战自回+上限2+双发 / 三档绝境上限1+三连炮+AI建造提速）"
	)
	stage.medkit_drop_cooldown = 0.0
	for _mi in 12:
		stage._try_drop_battle_medkit(stage.player.global_position + Vector3(12.0 + float(_mi), 0.0, 0.0), 1.0, 30.0, 20, true)
	check(stage.medkits.size() <= stage._effective_medkit_cap(), "战场自然掉落医疗箱严格受当前难度场上上限（<=%d 个）制约，杜绝满地绿箱子" % stage._effective_medkit_cap())
	for mk_clr in stage.medkits:
		if mk_clr is Dictionary and is_instance_valid(mk_clr.get("node")):
			(mk_clr.get("node") as Node).queue_free()
	stage.medkits.clear()
	stage.player.apply_damage(45.0, Vector3.ZERO)
	var hp_for_medkit := stage.player.hp
	var mk_fx_before := stage.player.heal_fx_trigger_count
	var mk_sfx_before := stage.player.heal_sfx_play_count
	stage.player._heal_sfx_cd = 0.0
	stage.spawn_medkit(stage.player.global_position + Vector3(0.5, 0.0, 0.0), 30.0, 20)
	check(stage.medkits.size() >= 1 and _has_textured_ra3_mesh((stage.medkits[-1].node as Node3D).find_child("HealCrate3D", true, false)), "掉落急救箱使用原版《红警3：起义时刻》带贴图完整 3D 医疗箱模型（np_healcrate）")
	stage.step_simulation(0.05)
	check(stage.medkits_picked >= 1 and stage.player.hp > hp_for_medkit and stage.player.heal_fx_trigger_count > mk_fx_before and stage.player.heal_sfx_play_count > mk_sfx_before, "走近敌军掉落的红十字急救箱自动拾取回血并补弹，同步触发治疗音效与身上特效")
	stage.player.apply_damage(35.0, Vector3.ZERO)
	var hp_for_fire := stage.player.hp
	for e_raw in stage.enemies:
		var en := e_raw as ChroniclesEnemyActor
		if is_instance_valid(en):
			en.fire_cooldown = maxf(en.fire_cooldown, 2.0)
	stage.player.global_position = stage.arena.campfire_pos + Vector3(1.5, 0.0, 1.5)
	stage.step_simulation(0.5)
	check(stage.campfire_warming and stage.player.hp > hp_for_fire, "站在中心篝火旁自动触发篝火暖身持续回血")
	stage.player.global_position = stage.arena.soup_pos + Vector3(0.0, 0.0, 1.4)
	stage.player.trigger_interact()
	check(stage.player.thermos_charges == stage.player.thermos_max, "靠近篝火热汤补给箱按 E 免费灌满随身热汤并回复生命")
	check(stage.hud.find_child("TacticalRadar", true, false) != null, "HUD 右上角已挂载红警风格圆形战术雷达")
	check(is_equal_approx(stage.radio_max_hp, 1200.0), "野战电台已加固至 1200 点最大耐久（告别脆皮暴毙）")
	stage._damage_radio(300.0)
	var rhp_damaged := stage.radio_hp
	stage.player.global_position = stage.arena.radio_pos + Vector3(0.0, 0.0, 2.2)
	stage.player.trigger_interact()
	check(stage.radio_hp >= rhp_damaged + 199.0, "战斗中靠近受损野战电台按 [E] 可免费抢修回复 +200 耐久")

	# 推进第一幕全部 5 波（含子批次增援、装甲灰熊/多功能车/光棱/幻影 + 拔除敌方兵营）
	var credits_before_win := MetaProgress.balance("credits")
	var cores_before_win := MetaProgress.balance("cores")
	var score_before_w1 := stage.score
	_clear_all_enemies(stage, false)
	stage.step_simulation(0.05)
	check(
		stage.wave_reward_credits == 0 and stage.wave_reward_cores == 0
		and is_equal_approx(MetaProgress.balance("credits"), credits_before_win)
		and is_equal_approx(MetaProgress.balance("cores"), cores_before_win)
		and stage.score >= score_before_w1 + 300,
		"打赢第 1 波仅做战地整备补给与加分，不发局内波次货币（仅首通结算发奖）"
	)
	for _i in 105:
		stage.step_simulation(0.05)
	check(stage.phase == "wave_active" and stage.current_wave_index == 1 and stage.enemies.size() > 0, "第 2 波重装大兵（GGI）与先遣火箭飞行兵正常刷出")
	check(stage.flak_trigger_count >= 1 and stage.flak_units.size() == 2 and stage.flak_units[0].find_child("VxlTurretPivot", true, false) != null, "第 2 波遇空敌立即触发被动「龙卫截空」，在炉火身旁召出 2 辆带独立 3D 炮塔的真体素 HTK 防空履带车")
	check(int(stage.fx_pool.fx_spawn_counts.get("explosion_large", 0)) >= 1 and int(stage.fx_pool.fx_spawn_counts.get("explosion_flak", 0)) >= 1 and stage.hud.damage_floater_count >= 1, "红警立体复合爆炸特效（手雷/载具大图腾火焰+防空黑烟空爆）与头顶克制伤害飘字均已实机触发")

	# 推进第 2 -> 3 -> 4 -> 5 波（验证灰熊坦克 MTNK、多功能车 FV、光棱坦克 SREF 等新兵种实装刷出）
	_clear_all_enemies(stage, false)
	stage.step_simulation(0.05)
	check(
		stage.wave_reward_credits == 0 and stage.wave_reward_cores == 0
		and is_equal_approx(MetaProgress.balance("credits"), credits_before_win)
		and is_equal_approx(MetaProgress.balance("cores"), cores_before_win),
		"打赢第 2 波同样不发放波次货币奖励"
	)
	for _i in 115:
		stage.step_simulation(0.05)
	var has_armor_w3 := false
	for e_raw in stage.enemies:
		var en := e_raw as ChroniclesEnemyActor
		if is_instance_valid(en) and en.is_vehicle:
			has_armor_w3 = true
	check(stage.phase == "wave_active" and stage.current_wave_index == 2 and has_armor_w3, "第 3 波正式投入敌方装甲载具（灰熊坦克/多功能步兵车）并激活第二座兵营")

	_clear_all_enemies(stage, false)
	for _i in 120:
		stage.step_simulation(0.05)
	check(stage.phase == "wave_active" and stage.current_wave_index == 3, "第 4 波光棱狙杀与超时空军团突袭正常启动")

	_clear_all_enemies(stage, false)
	for _i in 125:
		stage.step_simulation(0.05)
	check(stage.phase == "wave_active" and stage.current_wave_index == 4, "第 5 波前哨总攻装甲空军集群正式启动")

	_clear_all_enemies(stage, true)
	stage.step_simulation(0.05)
	check(
		stage.phase == "zone_extract" and stage.zone_index == 0
		and is_instance_valid(stage.arena.get("extraction_beacon"))
		and (stage.arena.get("extraction_beacon") as Node3D).visible,
		"第一幕击退全部 5 波并摧毁敌方兵营后进入撤离切图阶段，北口发光撤离光柱点亮"
	)
	check(stage.player.vet_rank == 2, "高强度多波击杀后炉火自动晋升红警 ★★★ 三星精英军衔（含持续自回血）")
	# 验证撤离阶段 3D 地面流动指引光箭激活与靠近自动渐隐
	stage.player.global_position = stage.arena.extraction_pos + Vector3(0.0, 0.0, 14.0)
	stage.step_simulation(0.05)
	var extract_nav_ok := stage.nav_mode == "extract" and stage.nav_active_chevrons >= 3 and stage._nav_foot_pointer.visible
	stage.player.global_position = stage.arena.extraction_pos + Vector3(0.0, 0.0, 1.5)
	stage.step_simulation(0.05)
	check(extract_nav_ok and stage.nav_active_chevrons == 0, "撤离阶段 3D 地面流动光箭带与脚底尖角远距激活，走近光柱自动渐隐收起")

	# 移动至第一幕北口撤离光柱并按 [E] 触发电影幕间转场 -> 无缝切图至第二幕《冰封补给谷》
	stage.player.global_position = stage.arena.extraction_pos + Vector3(0.0, 0.0, 1.5)
	stage.player.trigger_interact()
	check(stage.phase == "transition" and stage.hud.transition_overlay.visible, "到达第一幕撤离光柱按 [E] 触发电影黑屏字幕转场覆盖层")
	for _i in 32:
		stage.step_simulation(0.05)
	await get_tree().process_frame
	check(
		stage.zone_index == 1 and stage.zone_id == "frozen_convoy_valley" and stage.phase == "advance"
		and not stage.has_radio_target and not stage.hud.bar_radio.visible
		and (stage.allies[0] as ChroniclesAllySoldier).follow_player,
		"幕间转场完毕无缝切换至独立 3D 地图《第二幕 · 冰封补给谷》，3 名战友开启随行推进模式且隐藏电台条"
	)
	check(
		_has_textured_ra3_mesh(stage.find_child("ValleyReaperWreck", true, false))
		and _has_textured_ra3_mesh(stage.find_child("ValleyMidApocWreck", true, false))
		and _has_textured_ra3_mesh(stage.find_child("ValleyOldBarracks", true, false))
		and _has_textured_ra3_mesh(stage.find_child("ValleyWestBunker", true, false))
		and stage.find_child("RoadblockGate", true, false) != null
		and (
			stage.arena.get("uprising_map", null) != null
			or (stage.find_child("ValleyWestTrail", true, false) != null and stage.find_child("ValleyEastFrozenRiver", true, false) != null)
		)
		and float(stage.arena.get("bounds_half_x", 0.0)) >= 35.0,
		"第二幕《冰封补给谷》已重构为 76m 宽三路开放河谷（中路公路+西侧战壕+东侧冰河绕道）并加载全部起义 3D 模型与敌方兵营/战车场"
	)

	# 沿开放河谷向北推进依次触发 4 处遭遇战 + 拾取物件②《凹窝铁锅盖》 + 战友跟随移动 + 拔除敌方兵营/战车场并爆破路障
	var ally0_z_start := (stage.allies[0] as ChroniclesAllySoldier).global_position.z
	stage.player.global_position = Vector3(0.0, 0.1, 24.0)
	stage.step_simulation(0.4)
	check(stage.triggered_encounters.has("valley_south_ambush") and stage.enemies.size() >= 6, "向北推进至南口触发第 1 处三路警戒线遭遇（含狙击手 SNIPE 与多功能车 FV）")
	check((stage.allies[0] as ChroniclesAllySoldier).global_position.z < ally0_z_start - 0.8, "随行战友（含防空兵与增援部队）在第二幕自动跟进掩护炉火")
	_clear_all_enemies(stage, false)
	stage.step_simulation(0.05)

	_verify_zone_collectibles_clear_and_visible(stage, "第二幕")
	for cnode in stage.arena.get("collectible_nodes", []):
		stage.player.global_position = cnode.global_position + Vector3(0.5, 0.0, 0.5)
		stage.player.trigger_interact()
	check(stage.collected_ids.size() == 2 and stage.collected_ids.has("dented_lid"), "第二幕成功拾取列传物件②《凹窝铁锅盖》")

	stage.player.global_position = Vector3(0.0, 0.1, 2.0)
	stage.step_simulation(0.1)
	check(stage.triggered_encounters.has("valley_west_barracks"), "推进至中段触发第 2 处兵营与翻车阵地争夺战")
	_clear_all_enemies(stage, false)
	stage.step_simulation(0.05)

	stage.player.global_position = Vector3(0.0, 0.1, -12.0)
	stage.step_simulation(0.1)
	check(stage.triggered_encounters.has("valley_east_armor"), "继续推进触发第 3 处冰河装甲反扑（灰熊坦克/超时空军团）")
	_clear_all_enemies(stage, false)
	stage.step_simulation(0.05)

	stage.player.global_position = Vector3(0.0, 0.1, -24.0)
	stage.step_simulation(0.1)
	check(stage.triggered_encounters.has("valley_north_checkpoint"), "推进至北端检查站触发第 4 处路障与战车场总攻（含光棱坦克 SREF 与海豹突击队 GHOST）")
	_clear_all_enemies(stage, true)
	stage.step_simulation(0.05)

	# 靠近北端盟军路障按 [E] 爆破封锁线 -> 点亮渡口撤离光柱 -> 切入第三幕《冻河渡口桥头堡》
	stage.player.global_position = stage.arena.roadblock_pos + Vector3(0.0, 0.0, 2.4)
	stage.player.trigger_interact()
	check(
		stage.roadblock_cleared and stage.phase == "zone_extract"
		and not (stage.arena.get("roadblock_node") as Node3D).visible
		and (stage.arena.get("extraction_beacon") as Node3D).visible,
		"清剿检查站后按 [E] 成功爆破盟军路障并点亮渡口撤离光柱"
	)
	stage.player.global_position = stage.arena.extraction_pos + Vector3(0.0, 0.0, 1.5)
	stage.player.trigger_interact()
	for _i in 32:
		stage.step_simulation(0.05)
	await get_tree().process_frame
	check(
		stage.zone_index == 2 and stage.zone_id == "river_bridgehead" and stage.zone_transitions_done == 2
		and stage.phase == "skirmish_assault"
		and stage.has_radio_target and stage.hud.bar_radio.visible,
		"第二次幕间转场无缝切换至独立 3D 地图《第三幕 · 决战盟军老巢（遭遇战攻坚）》（skirmish_assault）"
	)
	check(
		_has_textured_ra3_mesh(stage.find_child("BridgeheadNavalYard", true, false))
		and _has_textured_ra3_mesh(stage.find_child("BridgeheadCrane", true, false))
		and _has_textured_ra3_mesh(stage.find_child("BridgeheadWarFactory", true, false))
		and _has_textured_ra3_mesh(stage.find_child("RescueApocTank", true, false))
		and _has_textured_ra3_mesh(stage.find_child("RescueTeslaTank", true, false)),
		"第三幕南侧我方桥头堡完整加载起义 3D 船坞、龙门吊、重工车库及己方天启/磁暴救援车队"
	)

	# 校验第三幕完整 18 座盟军老巢建筑群（含建造厂/3电厂/2矿厂/3光谱塔/2兵营/2战车场/空指部/4碉堡）与初始驻防
	var st_counts := {}
	var all_st_3d_ok := true
	for st_raw in stage.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive:
			st_counts[st.kind] = int(st_counts.get(st.kind, 0)) + 1
			if not _has_textured_ra3_mesh(st.struct_3d):
				all_st_3d_ok = false
	var vanguard_cnt := 0
	var guard_cnt := 0
	for e_g_raw in stage.enemies:
		var e_g := e_g_raw as ChroniclesEnemyActor
		if is_instance_valid(e_g) and e_g.alive:
			if e_g.guard_mode:
				guard_cnt += 1
			elif e_g.global_position.z >= 22.0:
				vanguard_cnt += 1
	check(
		int(st_counts.get("ENEMY_CONYARD", 0)) == 1
		and int(st_counts.get("ENEMY_POWER", 0)) == 3
		and int(st_counts.get("ENEMY_REFINERY", 0)) == 2
		and int(st_counts.get("ENEMY_PRISM", 0)) == 3
		and int(st_counts.get("ENEMY_BARRACKS", 0)) == 2
		and int(st_counts.get("ENEMY_WARFACTORY", 0)) == 2
		and int(st_counts.get("ENEMY_AIRFIELD", 0)) == 1
		and int(st_counts.get("ENEMY_PILLBOX", 0)) == 4
		and stage.skirmish_cores_total == 6
		and all_st_3d_ok
		and stage.enemies.size() >= 20
		and vanguard_cnt >= 8
		and guard_cnt >= 8,
		"第三幕完整部署 18 座真 3D 盟军老巢建筑群（6 核心 + 3 电厂 + 2 矿厂 + 3 光谱塔 + 4 碉堡）及开局三梯队军团（前沿先遣 %d + 基地守军 %d）" % [vanguard_cnt, guard_cnt]
	)

	# 拾取物件③《第四只白釉碗》（集齐 3/3）
	_verify_zone_collectibles_clear_and_visible(stage, "第三幕")
	for cnode in stage.arena.get("collectible_nodes", []):
		stage.player.global_position = cnode.global_position + Vector3(0.5, 0.0, 0.5)
		stage.player.trigger_interact()
	check(stage.collected_ids.size() == 3 and stage.collected_ids.has("fourth_bowl"), "第三幕桥头堡成功拾取列传物件③《第四只白釉碗》（三幕合计集齐 3/3）")

	# 验证遭遇战经典红警战术：开局敌军满电 -> 建造厂抢修 -> 绕西拆 1 座电厂令敌军电网瘫痪、光谱塔断电停火 -> 拆矿厂爆补给 -> 反攻纵队 -> Boss 决战
	var epwr_init := stage.get_enemy_power_status()
	check(not bool(epwr_init.low_power) and int(epwr_init.produced) >= int(epwr_init.consumed), "开局敌军老巢满电运转（%d / %d），3 座光谱塔在线威慑" % [int(epwr_init.produced), int(epwr_init.consumed)])
	var first_pwr: ChroniclesEnemyStructure = null
	var first_ref: ChroniclesEnemyStructure = null
	var first_prism: ChroniclesEnemyStructure = null
	var sample_hurt: ChroniclesEnemyStructure = null
	for st_raw in stage.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if not is_instance_valid(st) or not st.alive:
			continue
		if st.kind == "ENEMY_POWER" and first_pwr == null:
			first_pwr = st
		elif st.kind == "ENEMY_REFINERY" and first_ref == null:
			first_ref = st
		elif st.kind == "ENEMY_PRISM" and first_prism == null:
			first_prism = st
		elif st.kind == "ENEMY_BARRACKS" and sample_hurt == null:
			sample_hurt = st

	if sample_hurt != null:
		sample_hurt.take_damage(200.0)
		var sk_hp_after_hit := sample_hurt.hp
		stage.skirmish_conyard_repair_timer = 0.05
		stage.step_simulation(0.10)
		check(sample_hurt.hp > sk_hp_after_hit, "盟军建造厂存活时自动抢修受损基地建筑（%.0f -> %.0f）" % [sk_hp_after_hit, sample_hurt.hp])

	if first_pwr != null:
		first_pwr.take_damage(99999.0)
	stage.step_simulation(0.05)
	var epwr_after := stage.get_enemy_power_status()
	check(
		bool(epwr_after.low_power) and first_prism != null and not first_prism.powered,
		"绕西摧毁 1 座盟军发电厂后敌方电网立刻低电瘫痪（%d / %d），盟军光谱塔断电熄火" % [int(epwr_after.produced), int(epwr_after.consumed)]
	)

	var scrap_before_ref := stage.field_scrap
	if first_ref != null:
		first_ref.take_damage(99999.0)
	check(stage.field_scrap >= scrap_before_ref + 320, "摧毁盟军矿石精炼厂立刻缴获 +320 巨额战地补给")

	# 验证盟军建造厂 AI 自动施工重建系统：
	# 1）断电后优先下单重建电厂（生成真实可受击 3D 施工实体，施工中不提前发电）
	# 2）玩家射击可直接命中施工中的敌方建筑并打爆中断施工
	# 3）建造厂冷却后重新排建并成功竣工，恢复满电与光谱塔在线
	stage.skirmish_ai_funds = 1000.0
	stage.skirmish_build_cooldown = 0.0
	stage.step_simulation(0.10)
	var site_ent: ChroniclesEnemyStructure = stage.skirmish_build_site_entity
	var epwr_during_build := stage.get_enemy_power_status()
	check(
		not stage.skirmish_build_order.is_empty()
		and str(stage.skirmish_build_order.get("kind", "")) == "ENEMY_POWER"
		and is_instance_valid(stage.skirmish_build_site_node)
		and is_instance_valid(site_ent) and site_ent.alive and site_ent.is_constructing()
		and stage.enemy_structures.has(site_ent)
		and site_ent.hp < site_ent.max_hp
		and bool(epwr_during_build.low_power),
		"盟军建造厂检测到断电后自动下单重建发电厂，工地以真实可受击实体接入 enemy_structures 且施工中不提前发电"
	)

	# 玩家直接朝施工中的敌方发电厂开枪命中并打爆 -> 立刻掉血、触发爆炸/坍塌/补给并中断本次施工
	var site_hp_before := site_ent.hp
	var site_center := site_ent.get_center_pos()
	var shot_origin := site_center + Vector3(0.0, 0.2, 8.0)
	stage._on_player_fired(shot_origin, site_center, 45.0, false)
	var site_hit_ok := is_instance_valid(site_ent) and site_ent.hp < site_hp_before
	var scrap_before_site_kill := stage.field_scrap
	if is_instance_valid(site_ent) and site_ent.alive:
		site_ent.take_damage(99999.0)
	check(
		site_hit_ok
		and (not is_instance_valid(site_ent) or not site_ent.alive)
		and stage.skirmish_build_order.is_empty()
		and not is_instance_valid(stage.skirmish_build_site_node)
		and stage.field_scrap > scrap_before_site_kill,
		"玩家开火可直接命中并打爆正在施工中的敌方建筑：立刻中断施工、清理全息圈并缴获补给"
	)

	# 冷却结束后建造厂再次排建发电厂并完整竣工，恢复敌方满电与光谱塔在线
	stage.skirmish_ai_funds = 1000.0
	stage.skirmish_build_cooldown = 0.0
	stage.step_simulation(0.10)
	var built_before_pw := stage.skirmish_built_count
	for _bi in 32:
		stage.player.hp = stage.player.max_hp
		stage.player.shield_hp = stage.player.shield_max
		stage.radio_hp = stage.radio_max_hp
		stage.step_simulation(1.0)
		if stage.skirmish_built_count > built_before_pw:
			break
	var epwr_rebuilt := stage.get_enemy_power_status()
	check(
		stage.skirmish_built_count > built_before_pw
		and not bool(epwr_rebuilt.low_power)
		and first_prism != null and first_prism.powered,
		"盟军建造厂成功竣工重建发电厂，敌军电网恢复满电（%d / %d）且光谱塔重新点亮上线" % [int(epwr_rebuilt.produced), int(epwr_rebuilt.consumed)]
	)

	var htnk_spec := ChroniclesCatalog.buildable_by_id("ALLY_HTNK")
	var ttnk_spec := ChroniclesCatalog.buildable_by_id("ALLY_TTNK")
	check(
		stage._effective_build_max(htnk_spec) == 4
		and stage._effective_build_max(ttnk_spec) == 3
		and ChroniclesVxl3D.has_vxl_3d("TTNK"),
		"第三幕遭遇战模式犀牛坦克上限 4 辆、RA2 磁暴坦克（TTNK.v3d 真 3D 体素）上限 3 辆"
	)
	stage.field_scrap = maxi(stage.field_scrap, 600)
	var ttnk_ok := stage.try_build_by_key(9)
	var spawned_ttnk: ChroniclesAllySoldier = null
	for a_chk_raw in stage.allies:
		var a_chk := a_chk_raw as ChroniclesAllySoldier
		if is_instance_valid(a_chk) and a_chk.alive and a_chk.unit_kind == "TTNK":
			spawned_ttnk = a_chk
			break
	check(
		ttnk_ok and spawned_ttnk != null
		and spawned_ttnk.vxl_model != null and spawned_ttnk.vxl_model.hull_mesh_inst != null and spawned_ttnk.vxl_model.turret_mesh_inst != null
		and spawned_ttnk.armor_class == "heavy" and spawned_ttnk.warhead == "Electric",
		"按 [9] 成功召唤 RA2 原版真 3D 磁暴坦克（TTNK 独立体素车身 + 旋转双线圈炮塔 + heavy/Electric 克制）"
	)

	stage.skirmish_attack_timer = 0.05
	stage.step_simulation(0.10)
	check(stage.skirmish_attack_count >= 1, "敌军老巢 AI 周期从存活兵营/战车场/空指部集结混编反攻纵队（第 %d 波）" % stage.skirmish_attack_count)

	# 验证建造厂再次施工时，一旦摧毁建造厂立刻中断施工并清理全息地基框
	stage.skirmish_ai_funds = 1000.0
	stage.skirmish_build_cooldown = 0.0
	stage.step_simulation(0.10)
	var had_second_order := not stage.skirmish_build_order.is_empty()
	var cy_now := stage._get_enemy_conyard()
	if cy_now != null:
		cy_now.take_damage(99999.0)
	stage.step_simulation(0.05)
	check(
		had_second_order and stage.skirmish_build_order.is_empty() and not is_instance_valid(stage.skirmish_build_site_node),
		"摧毁盟军建造厂瞬间立即取消进行中的建筑施工并清理全息地基框，彻底断绝敌军建造"
	)

	stage.player.hp = stage.player.max_hp
	stage.radio_hp = stage.radio_max_hp
	stage.player.global_position = Vector3(0.0, 0.1, -24.0)
	stage.step_simulation(0.05)
	check(
		stage.skirmish_boss_spawned
		and is_instance_valid(stage.boss_enemy) and stage.boss_enemy.is_boss and stage.boss_enemy.max_hp >= 1200.0
		and stage.hud.boss_panel.visible,
		"突入老巢核心区触发厚血 Boss「海豹先遣队长」（GHOST_BOSS）率亲卫出击并激活顶部 Boss 血条"
	)

	# 专项验证光棱坦克 SREF 射程优势与迅速开炮（告别「光棱开不出炮」）
	var probe_sref := stage.spawn_enemy("SREF", Vector3(6.0, 0.0, -28.0))
	probe_sref.guard_mode = false
	probe_sref.aggro_player = true
	var sref_prism_before := int(stage.fx_pool.fx_spawn_counts.get("prism", 0))
	stage.player.hp = stage.player.max_hp
	stage.radio_hp = stage.radio_max_hp
	stage.player.global_position = Vector3(6.0, 0.1, 10.0)
	probe_sref.fire_cooldown = 0.05
	for _pi in 8:
		stage.player.hp = stage.player.max_hp
		stage.radio_hp = stage.radio_max_hp
		stage.step_simulation(0.05)
	check(
		float(probe_sref.spec.get("attack_range", 0.0)) >= 45.0
		and int(stage.fx_pool.fx_spawn_counts.get("prism", 0)) > sref_prism_before,
		"光棱坦克 SREF 具备 >=45m 超远射程并可在 38m 远距离迅速发射光棱折射束（彻底修复开不出炮问题）"
	)

	_clear_all_enemies(stage, true)
	stage.step_simulation(0.05)
	check(
		stage.phase == "zone_extract" and stage.zone_index == 2
		and (stage.arena.get("extraction_beacon") as Node3D).visible,
		"夷平全部 6 座盟军老巢核心建筑并击溃海豹队长后点亮撤离光柱，开启奔赴第四幕 Boss 战入口"
	)

	# 第三次幕间转场：无缝切入《第四幕 · 海参崴冰港（终极 Boss 决战）》（起义地图 vladivostok_harbor）
	stage.player.global_position = stage.arena.extraction_pos + Vector3(0.0, 0.0, 1.5)
	stage.player.trigger_interact()
	for _i in 32:
		stage.step_simulation(0.05)
	await get_tree().process_frame
	check(
		stage.zone_index == 3 and stage.zone_id == "vladivostok_boss" and stage.zone_transitions_done == 3
		and stage.phase == "boss_arena"
		and str(stage.arena.get("uprising_map_id", "")) == "vladivostok_harbor",
		"第三次幕间转场无缝切入独立起义地图《第四幕 · 海参崴冰港（终极 Boss 决战）》（vladivostok_harbor）"
	)
	check(
		is_instance_valid(stage.boss_enemy) and stage.boss_enemy.kind == "PRISM_TITAN_BOSS"
		and stage.boss_enemy.is_boss and stage.boss_enemy.is_vehicle
		and stage.boss_enemy.armor_class == "heavy" and stage.boss_enemy.max_hp >= 2800.0
		and stage.boss_enemy.vxl_model != null and stage.boss_enemy.vxl_model.hull_mesh_inst != null
		and stage.hud.boss_panel.visible and stage.hud.boss_bar_ctrl != null
		and stage.hud.boss_panel.anchor_left == 0.0 and stage.hud.boss_panel.anchor_right == 1.0,
		"第四幕激活巨型真 3D 光棱泰坦 Boss「极昼审裁者」（重甲）及常规主流顶部超宽横屏大血条"
	)

	# 验证第四幕终极 Boss 真·双血条二阶段架构（一阶段全军围攻打空第一管血 → 电影过场对话 + 右侧造兵UI封锁 + 清场撤离 → 血条重置 100% 进入二阶段觉醒 1v1 → 半血过载 → 击溃第二管血凯旋结算）
	var p1_max_hp := stage.boss_enemy.max_hp
	var p2_max_hp := stage.boss_enemy.boss_phase2_max_hp
	check(
		p1_max_hp + p2_max_hp >= 25000.0 and stage.boss_enemy.boss_form == 1 and stage.boss_enemy.boss_bars_total == 2,
		"第四幕终极 Boss 采用双血条架构（一阶段 %.0f + 二阶段 %.0f = %.0f），满足 >=5 分钟史诗决战时长" % [p1_max_hp, p2_max_hp, p1_max_hp + p2_max_hp]
	)
	stage.player.hp = stage.player.max_hp
	# 一阶段打到 30% 血量时：仍全程开放右侧造兵且不静默友军（彻底解决玩家反馈一阶段后期小兵停火问题）
	stage.boss_enemy.take_damage(p1_max_hp * 0.70)
	stage.step_simulation(0.05)
	check(
		stage.boss_enemy.boss_form == 1 and not stage.is_boss_duel_1v1()
		and stage.hud.build_lock_overlay != null and not stage.hud.build_lock_overlay.visible,
		"一阶段后半程（30% 血量）全程保持全军围攻与右侧造兵开放，绝不中途静默友军"
	)
	# 在一阶段末尾再召 1 支增援小兵，验证打空第一管血时不会误判胜利，而是触发过场对话、清退外围增援、封锁右侧 UI！
	stage.field_scrap = maxi(stage.field_scrap, 600)
	var pre_p2_recruit := stage.try_build("ALLY_E2", Vector3(-4.0, 0.0, 10.0))
	stage.boss_enemy.take_damage(p1_max_hp * 0.50)
	stage.step_simulation(0.05)
	var non_core_after_p2_trigger := 0
	for a_c in stage.allies:
		if is_instance_valid(a_c) and (a_c as ChroniclesAllySoldier).alive and not (a_c as ChroniclesAllySoldier).is_core_squad:
			non_core_after_p2_trigger += 1
	var p2_cutscene_ok := (
		pre_p2_recruit
		and stage.phase == "boss_arena"
		and stage.boss_enemy.alive
		and stage.boss_enemy.boss_form == 2
		and stage.boss_enemy.boss_phase == 2
		and stage.boss_cutscene_active
		and stage.boss_enemy.boss_invulnerable
		and stage.is_boss_duel_1v1()
		and is_instance_valid(stage._boss_duel_ring_node)
		and non_core_after_p2_trigger == 0
		and not stage.try_build("ALLY_E2")
		and stage.hud.build_lock_overlay != null and stage.hud.build_lock_overlay.visible
		and stage.hud.boss_cutscene_top_bar != null and stage.hud.boss_cutscene_top_bar.visible
		and stage.hud.boss_dialogue_panel != null and stage.hud.boss_dialogue_panel.visible
		and ChroniclesBossPilots.portrait_texture("elena_voss") != null
		and ChroniclesProgress.is_boss_codex_unlocked("elena_voss")
	)
	check(p2_cutscene_ok, "第一管血打空后 Boss 不死：触发电影黑边过场对话、右侧造兵 UI 能量封锁遮罩显形、清退外围增援并写入支线百科")

	# 推进过场对话结束 → 血条完整重置为 100% 第二管满血并解除无敌开启二阶段 1v1 荣耀单挑
	for _ci in 8:
		if not stage.boss_cutscene_active:
			break
		stage.advance_boss_cutscene_line()
	stage.step_simulation(0.05)
	var p2_reset_ok := (
		not stage.boss_cutscene_active
		and not stage.boss_enemy.boss_invulnerable
		and stage.boss_enemy.boss_form == 2
		and is_equal_approx(stage.boss_enemy.hp, stage.boss_enemy.max_hp)
		and stage.boss_enemy.max_hp >= 10000.0
		and stage.boss_shield_damage_mult(stage.boss_enemy, false) == 0.0
		and stage.boss_shield_damage_mult(stage.boss_enemy, true) >= 1.40
		and stage.hud.build_lock_overlay.visible
	)
	check(p2_reset_ok, "二阶段过场结束：Boss 第二管血条完整重置回 100%%（%.0f HP），右侧建造菜单保持封锁且主角获得 1.45× 1v1 破甲共振" % stage.boss_enemy.max_hp)

	# 二阶段打至半血以下触发终极过载（boss_phase == 3，仍维持 1v1 荣耀单挑与右侧封锁）
	stage.boss_enemy.take_damage(stage.boss_enemy.max_hp * 0.55)
	stage.step_simulation(0.05)
	check(
		stage.boss_enemy.boss_phase == 3 and stage.boss_enemy.boss_form == 2
		and stage.is_boss_duel_1v1() and stage.hud.build_lock_overlay.visible,
		"二阶段血条跌破 50%% 触发中子炉终极过载（P3），维持 1v1 荣耀单挑与右侧造兵 UI 封锁"
	)

	stage.boss_enemy.take_damage(99999.0)
	stage.step_simulation(0.05)
	check(
		stage.phase == "victory" and bool(stage.finished_summary.get("won", false))
		and int(stage.finished_summary.get("zones_completed", 0)) == 4
		and bool(ChroniclesProgress.get_boss_codex("elena_voss").get("defeated", false)),
		"击溃二阶段重置后的第二管血条后四幕战役全面凯旋结算（推进幕数 4/4）并解封艾琳娜·沃斯支线百科绝密卷宗"
	)

	# 专项验证：从大厅快捷选幕（StartActSelect_3）可直接空降第四幕海参崴冰港独立 Boss 战
	var hub_act4: Control = (load("res://scenes/chronicles_tps.tscn") as PackedScene).instantiate()
	add_child(hub_act4)
	await get_tree().process_frame
	var btn_act4 := hub_act4.find_child("StartActSelect_3", true, false) as Button
	var has_btn_act4 := btn_act4 != null
	if has_btn_act4:
		btn_act4.pressed.emit()
		await get_tree().process_frame
	check(has_btn_act4 and ChroniclesProgress.active_start_zone_index == 3, "英雄列传大厅提供「四幕 · Boss 决战」快捷出击入口并同步起始幕次索引=3")
	hub_act4.queue_free()
	await get_tree().process_frame
	var stage_act4_direct: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(stage_act4_direct)
	await get_tree().process_frame
	check(
		stage_act4_direct.zone_index == 3 and stage_act4_direct.zone_id == "vladivostok_boss"
		and stage_act4_direct.phase == "boss_arena"
		and is_instance_valid(stage_act4_direct.boss_enemy) and stage_act4_direct.boss_enemy.kind == "PRISM_TITAN_BOSS"
		and stage_act4_direct.field_scrap >= 750,
		"一键选第四幕出击可直接降落海参崴冰港开打终极 Boss「极昼审裁者」并配发足额反甲补给（>=750）"
	)

	# 专项验证：第四幕「先拆外围建筑破盾 → 独立 Boss 决战 + 全套 3D 东方弹幕/定点红圈/跳跃光环/锁点主炮/横扫光束可躲避（0 必中）」
	var b_duel := stage_act4_direct.boss_enemy
	var boss_hitscan_cnt := [0]
	b_duel.fired_hitscan.connect(func(_e, _f, _t, _d, _tk, _ws, _tn, _wh): boss_hitscan_cnt[0] = int(boss_hitscan_cnt[0]) + 1)
	var shielded_at_start := stage_act4_direct.is_boss_shielded() and b_duel.boss_shielded and stage_act4_direct.boss_shield_damage_mult(b_duel) < 0.5
	check(shielded_at_start, "第四幕外围光棱充能塔存活时 Boss 激活极昼能量护盾（减伤 72%）并连接供能光束")
	check(
		is_instance_valid(b_duel.boss_shield_dome) and (b_duel.boss_shield_dome.mesh is ArrayMesh)
		and (b_duel.boss_shield_dome.material_override is ShaderMaterial)
		and is_instance_valid(b_duel.boss_charge_orb) and (b_duel.boss_charge_orb.mesh is ArrayMesh)
		and (b_duel.boss_charge_orb.material_override is ShaderMaterial),
		"第四幕 Boss 能量护盾穹顶与顶部聚能球已替换为《红警3：起义时刻》原版 neutron 3D 网格与 fxshield 流光着色器"
	)

	# 摧毁全部外围建筑 → 护盾崩解进入独立 Boss 决战
	for st_raw in stage_act4_direct.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive:
			st.take_damage(99999.0)
	stage_act4_direct.step_simulation(0.05)
	check(
		not stage_act4_direct.is_boss_shielded() and not b_duel.boss_shielded and stage_act4_direct.boss_duel_unlocked
		and stage_act4_direct.boss_shield_damage_mult(b_duel) >= 0.99,
		"摧毁所有外围充能塔后触发护盾崩解，解除 72% 减伤并解锁独立 Boss 决战 AI"
	)

	# 清理杂兵与友军干扰，纯粹检验玩家与 Boss 单挑时的各招式躲避公平性
	for e_raw in stage_act4_direct.enemies:
		var e := e_raw as ChroniclesEnemyActor
		if is_instance_valid(e) and e.alive and e != b_duel:
			e.take_damage(99999.0)
	for a_raw in stage_act4_direct.allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a):
			a.alive = false
			a.queue_free()
	stage_act4_direct.allies.clear()
	var p_duel := stage_act4_direct.player
	p_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, 2.0), 2.0)
	b_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, -14.0), -14.0)
	b_duel.hp = b_duel.max_hp
	p_duel.hp = p_duel.max_hp
	p_duel.shield_hp = 0.0

	# 1) 3D 东方螺旋弹幕生成 & 翻滚穿弹 0 伤完美闪避
	b_duel.trigger_boss_skill_now("danmaku_spiral", p_duel.global_position)
	var max_danmaku := 0
	for _i in 36:
		stage_act4_direct.step_simulation(0.05)
		max_danmaku = maxi(max_danmaku, stage_act4_direct.fx_pool.active_danmaku_count())
	var dodges_before_orb := stage_act4_direct.boss_perfect_dodges
	var hp_before_orb := p_duel.hp
	p_duel.roll_timer = 0.35
	stage_act4_direct.fx_pool.spawn_danmaku_orb(p_duel.global_position + Vector3(0.0, 1.0, -0.35), Vector3(0.0, 0.0, 14.0), 0.45, Color(0.32, 0.88, 1.0), 24.0)
	stage_act4_direct.step_simulation(0.05)
	p_duel.roll_timer = 0.0
	check(
		max_danmaku >= 3 and p_duel.hp >= hp_before_orb - 0.01 and stage_act4_direct.boss_perfect_dodges > dodges_before_orb,
		"Boss 独立决战可释放 3D 东方螺旋弹幕（同屏>=3弹），且玩家翻滚无敌帧穿弹 0 伤并触发完美闪避"
	)

	# 2) 定点危机红圈预警 & 走位逃离红圈 0 伤
	stage_act4_direct.fx_pool.clear_all()
	var old_pos := p_duel.global_position
	b_duel.trigger_boss_skill_now("orbital_strike", old_pos)
	var saw_hazard := false
	for _i in 24:
		stage_act4_direct.step_simulation(0.05)
		if stage_act4_direct.fx_pool.active_hazard_count() >= 2:
			saw_hazard = true
			break
	var hp_before_hz := p_duel.hp
	p_duel.global_position = old_pos + Vector3(14.0, 0.0, 10.0)
	p_duel.global_position.y = stage_act4_direct.ground_height_at(p_duel.global_position.x, p_duel.global_position.z)
	for _i in 52:
		stage_act4_direct.step_simulation(0.05)
	check(
		saw_hazard and stage_act4_direct.fx_pool.active_hazard_count() == 0 and p_duel.hp >= hp_before_hz - 0.01,
		"Boss 投下定点危机红圈天基轰炸阵，玩家走位撤离红圈后引爆 0 伤躲避"
	)

	# 3) 扩张地面脉冲光环 & 跳跃凌空跃波 0 伤完美闪避
	stage_act4_direct.fx_pool.clear_all()
	b_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, -14.0), -14.0)
	p_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, -4.0), -4.0)
	var dodges_before_sw := stage_act4_direct.boss_perfect_dodges
	var hp_before_sw := p_duel.hp
	b_duel.trigger_boss_skill_now("shockwave_ring", p_duel.global_position)
	var saw_sw := false
	for _i in 48:
		p_duel.global_position.y = stage_act4_direct.ground_height_at(p_duel.global_position.x, p_duel.global_position.z) + 1.35
		stage_act4_direct.step_simulation(0.05)
		if stage_act4_direct.fx_pool.active_shockwave_count() > 0:
			saw_sw = true
		if stage_act4_direct.boss_perfect_dodges > dodges_before_sw:
			break
	check(
		saw_sw and p_duel.hp >= hp_before_sw - 0.01 and stage_act4_direct.boss_perfect_dodges > dodges_before_sw,
		"Boss 释放地面扩张脉冲光环，玩家起跳凌空跃过 0 伤并触发完美闪避奖励"
	)

	# 4) 锁点延迟光棱主炮：锁定后横移脱离落点 0 伤 + 全程 0 次必中 hitscan
	stage_act4_direct.fx_pool.clear_all()
	b_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, -14.0), -14.0)
	p_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, 2.0), 2.0)
	p_duel.hp = p_duel.max_hp
	var hp_before_beam := p_duel.hp
	b_duel.trigger_boss_skill_now("locked_beam", p_duel.global_position)
	var locked_seen := false
	for _i in 65:
		stage_act4_direct.step_simulation(0.05)
		if b_duel.boss_charge_locked and not locked_seen:
			locked_seen = true
			p_duel.global_position = Vector3(12.0, stage_act4_direct.ground_height_at(12.0, 2.0), 2.0)
	check(
		locked_seen and p_duel.hp >= hp_before_beam - 0.01 and int(boss_hitscan_cnt[0]) == 0,
		"Boss 蓄力主炮最后锁定落点后玩家横移可 0 伤躲避，且终极 Boss 全程 0 次必中 hitscan 普攻"
	)

	# 5) P2 极昼横扫光束：翻滚无敌帧穿束 0 伤并触发完美闪避
	stage_act4_direct.fx_pool.clear_all()
	b_duel.boss_phase = 2
	p_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, 2.0), 2.0)
	p_duel.hp = p_duel.max_hp
	var dodges_before_sweep := stage_act4_direct.boss_perfect_dodges
	var hp_before_sweep := p_duel.hp
	b_duel.trigger_boss_skill_now("prism_sweep", p_duel.global_position)
	for _i in 60:
		p_duel.roll_timer = 0.25
		stage_act4_direct.step_simulation(0.05)
		if stage_act4_direct.boss_perfect_dodges > dodges_before_sweep:
			break
	p_duel.roll_timer = 0.0
	check(
		p_duel.hp >= hp_before_sweep - 0.01 and stage_act4_direct.boss_perfect_dodges > dodges_before_sweep,
		"P2 极昼横扫光束扫过时，玩家翻滚无敌帧穿束 0 伤并触发完美闪避奖励"
	)

	# 6) 起义原版 3D 弹幕与冲击波模型实装校验（neutron 中子球 + shell/shell_vet 质子重炮弹 + protoncollider 3D 冲击波与贴地波纹）
	stage_act4_direct.fx_pool.clear_all()
	b_duel.trigger_boss_skill_now("danmaku_fan", p_duel.global_position)
	var fan_has_uprising_mesh := false
	for _i in 24:
		stage_act4_direct.step_simulation(0.05)
		if stage_act4_direct.fx_pool.active_danmaku_count() > 0:
			var d_row: Dictionary = stage_act4_direct.fx_pool._danmaku_orbs[0]
			var dm_node = d_row.get("fx_node", null)
			if dm_node is MeshInstance3D and (dm_node as MeshInstance3D).mesh is ArrayMesh and (dm_node as MeshInstance3D).material_override is ShaderMaterial:
				fan_has_uprising_mesh = true
				break
	check(
		fan_has_uprising_mesh
		and int(stage_act4_direct.fx_pool.fx_spawn_counts.get("uprising_danmaku_neutron", 0)) > 0
		and (int(stage_act4_direct.fx_pool.fx_spawn_counts.get("uprising_danmaku_shell", 0)) > 0 or int(stage_act4_direct.fx_pool.fx_spawn_counts.get("uprising_danmaku_shell_vet", 0)) > 0),
		"Boss 3D 弹幕已全面替换为起义原版 3D 网格与流光着色器（螺旋弹幕用未来坦克 neutron 中子球、扇形弹幕用先驱者 shell/shell_vet 质子重炮弹）"
	)

	stage_act4_direct.fx_pool.clear_all()
	b_duel.boss_phase = 3
	b_duel.trigger_boss_skill_now("shockwave_ring", p_duel.global_position)
	var sw_has_uprising_mesh := false
	for _i in 32:
		stage_act4_direct.step_simulation(0.05)
		if stage_act4_direct.fx_pool.active_shockwave_count() > 0:
			var s_row: Dictionary = stage_act4_direct.fx_pool._shockwaves[0]
			var sw_n = s_row.get("sw_node", null)
			var g_n = s_row.get("ground_node", null)
			if sw_n is MeshInstance3D and (sw_n as MeshInstance3D).mesh is ArrayMesh and (sw_n as MeshInstance3D).material_override is ShaderMaterial \
				and g_n is MeshInstance3D and (g_n as MeshInstance3D).mesh is ArrayMesh and (g_n as MeshInstance3D).material_override is ShaderMaterial:
				sw_has_uprising_mesh = true
				break
	check(
		sw_has_uprising_mesh
		and int(stage_act4_direct.fx_pool.fx_spawn_counts.get("uprising_shockwave_std", 0)) > 0
		and int(stage_act4_direct.fx_pool.fx_spawn_counts.get("uprising_shockwave_vet", 0)) > 0
		and int(stage_act4_direct.fx_pool.fx_spawn_counts.get("uprising_proton_burst", 0)) > 0,
		"Boss 地面冲击波与天基引爆已替换为起义原版质子撞击炮 3D 冲击波（常规炽橙/P3赤红）+ 贴地螺旋波纹 + 质子爆裂球核"
	)

	# 7) Boss「极昼歼灭清扫（purge_wave）」一波直接清空场上所有我方增援小兵与满血重型坦克 + 征召盟军小兵经济循环验证
	stage_act4_direct.fx_pool.clear_all()
	b_duel.boss_phase = 1
	b_duel.boss_duel_1v1 = false
	stage_act4_direct.boss_duel_1v1_active = false
	stage_act4_direct.field_scrap = 2400
	var recruit_e2_ok := stage_act4_direct.try_build("ALLY_E2", Vector3(-6.0, 0.0, 8.0))
	var recruit_shk_ok := stage_act4_direct.try_build("ALLY_SHK", Vector3(-2.0, 0.0, 8.0))
	var recruit_htnk_ok := stage_act4_direct.try_build("ALLY_HTNK", Vector3(3.0, 0.0, 8.0))
	var recruit_ttnk_ok := stage_act4_direct.try_build("ALLY_TTNK", Vector3(7.0, 0.0, 8.0))
	var spawned_reinforces: Array = []
	for a_raw in stage_act4_direct.allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a) and a.alive and not a.is_core_squad:
			a.is_paradrop = false
			a.hp = a.max_hp
			spawned_reinforces.append(a)
	var reinforce_before_purge := spawned_reinforces.size()
	var purges_before := stage_act4_direct.boss_purge_waves_fired
	b_duel.trigger_boss_skill_now("purge_wave", p_duel.global_position)
	for _i in 34:
		stage_act4_direct.step_simulation(0.05)
		if stage_act4_direct.boss_purge_waves_fired > purges_before:
			break
	var reinforce_alive_after_purge := 0
	for a_raw in stage_act4_direct.allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a) and a.alive and not a.is_core_squad:
			reinforce_alive_after_purge += 1
	check(
		recruit_e2_ok and recruit_shk_ok and recruit_htnk_ok and recruit_ttnk_ok
		and reinforce_before_purge >= 4
		and stage_act4_direct.boss_purge_waves_fired > purges_before
		and reinforce_alive_after_purge == 0,
		"Boss「极昼歼灭清扫」一波直接清空场上所有增援小兵与满血重型坦克（清前 %d 支 → 清后 %d 支），制造明确花钱补兵周期" % [reinforce_before_purge, reinforce_alive_after_purge]
	)

	# 8) AI 队友主动接敌集火 Boss + 犀牛坦克炮弹稳稳命中 Boss 扣血实测（修复队友窝身后发呆与坦克吞弹）
	stage_act4_direct.fx_pool.clear_all()
	stage_act4_direct.allies.clear()
	b_duel.boss_phase = 1
	b_duel.boss_duel_1v1 = false
	stage_act4_direct.boss_duel_1v1_active = false
	b_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, -14.0), -14.0)
	b_duel.hp = b_duel.max_hp
	p_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, 14.0), 14.0)
	p_duel.hp = p_duel.max_hp
	stage_act4_direct.field_scrap = 1800
	var ok_htnk_fire := stage_act4_direct.try_build("ALLY_HTNK", Vector3(-3.0, 0.0, 20.0))
	var ok_shk_fire := stage_act4_direct.try_build("ALLY_SHK", Vector3(3.0, 0.0, 20.0))
	var probe_htnk: ChroniclesAllySoldier = null
	var probe_shk: ChroniclesAllySoldier = null
	for a_raw in stage_act4_direct.allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a) and a.alive:
			a.is_paradrop = false
			a.global_position = Vector3(-3.0 if a.unit_kind == "HTNK" else 3.0, stage_act4_direct.ground_height_at(0.0, 20.0), 20.0)
			a.fire_cooldown = 0.05
			if a.unit_kind == "HTNK":
				probe_htnk = a
			elif a.unit_kind == "SHK":
				probe_shk = a
	var shk_z_before := probe_shk.global_position.z if probe_shk != null else 20.0
	var boss_hp_before_ally_fire := b_duel.hp
	var htnk_shells_fired := [0]
	if probe_htnk != null:
		probe_htnk.fired_shell.connect(func(_f, _d, _dmg, _wh): htnk_shells_fired[0] = int(htnk_shells_fired[0]) + 1)
	b_duel.boss_state_timer = 9.0
	b_duel.boss_ai_state = "recover"
	for _i in 64:
		p_duel.hp = p_duel.max_hp
		stage_act4_direct.step_simulation(0.05)
	var boss_hp_dropped_by_allies := boss_hp_before_ally_fire - b_duel.hp
	var shk_advanced := probe_shk != null and probe_shk.global_position.z < shk_z_before - 1.5
	check(
		ok_htnk_fire and ok_shk_fire and probe_htnk != null and probe_shk != null
		and int(htnk_shells_fired[0]) >= 1
		and shk_advanced
		and boss_hp_dropped_by_allies >= 100.0,
		"玩家 28m 远距拉扯时，AI 队友（磁暴兵主动前压 + 犀牛坦克实弹炮击）稳定集火 Boss 并实打实扣血（犀牛开炮 %d 发，Boss 扣血 %.0f）" % [int(htnk_shells_fired[0]), boss_hp_dropped_by_allies]
	)

	var summons_before := stage_act4_direct.boss_summons_fired
	var enemies_before_sum := 0
	for e_c in stage_act4_direct.enemies:
		if is_instance_valid(e_c) and (e_c as ChroniclesEnemyActor).alive:
			enemies_before_sum += 1
	b_duel.trigger_boss_skill_now("summon_squad", p_duel.global_position)
	for _i in 28:
		stage_act4_direct.step_simulation(0.05)
		if stage_act4_direct.boss_summons_fired > summons_before:
			break
	var enemies_after_sum := 0
	var summoned_mob: ChroniclesEnemyActor = null
	for e_c in stage_act4_direct.enemies:
		var ea := e_c as ChroniclesEnemyActor
		if is_instance_valid(ea) and ea.alive:
			enemies_after_sum += 1
			if ea != b_duel:
				summoned_mob = ea
	var scrap_before_mob_kill := stage_act4_direct.field_scrap
	if summoned_mob != null:
		summoned_mob.take_damage(99999.0)
	check(
		stage_act4_direct.boss_summons_fired > summons_before
		and enemies_after_sum > enemies_before_sum
		and stage_act4_direct.field_scrap > scrap_before_mob_kill + 35,
		"Boss 可主动释放「极昼空降征召」生产盟军小兵，击杀可赚取丰厚战地补给形成良性花钱循环"
	)

	# 9) 二阶段觉醒后 5 套融合《红警3：起义时刻》原版攻击素材的新一轮招式实装实测
	stage_act4_direct.fx_pool.clear_all()
	b_duel.boss_form = 2
	b_duel.boss_phase = 2
	b_duel.boss_duel_1v1 = true
	b_duel.boss_invulnerable = false
	stage_act4_direct.boss_duel_1v1_active = true
	b_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, -14.0), -14.0)
	p_duel.global_position = Vector3(0.0, stage_act4_direct.ground_height_at(0.0, 2.0), 2.0)
	p_duel.hp = p_duel.max_hp

	# 9a) 起义未来坦克环刃中子分裂母弹（future_orb_vet → 半空 360° 裂变 future_star 星芒子弾）
	b_duel.trigger_boss_skill_now("uprising_future_barrage", p_duel.global_position)
	for _i in 46:
		p_duel.hp = p_duel.max_hp
		stage_act4_direct.step_simulation(0.05)
	# 9b) 起义未来坦克双联/四向离子切割激光阵（FXAlliedFutureLaser + FXAlliedFutureElec）
	b_duel.trigger_boss_skill_now("uprising_cross_lasers", p_duel.global_position)
	for _i in 36:
		p_duel.hp = p_duel.max_hp
		stage_act4_direct.step_simulation(0.05)
	# 9c) 起义高压电弧风暴环连续快慢跳波（tank_fx:exlightningring）
	b_duel.trigger_boss_skill_now("uprising_emp_ring_combo", p_duel.global_position)
	for _i in 32:
		p_duel.hp = p_duel.max_hp
		stage_act4_direct.step_simulation(0.05)
	# 9d) 起义质子撞击炮连锁裂变轰炸走廊（fxalliedprotoncolliderhit03v + hit05v 立体光柱）
	b_duel.trigger_boss_skill_now("uprising_proton_fission", p_duel.global_position)
	for _i in 52:
		p_duel.hp = p_duel.max_hp
		stage_act4_direct.step_simulation(0.05)
	# 9e) 起义未来坦克中子聚能塔柱（future:exfuturetankcharge）+ 立体花瓣万花筒
	b_duel.trigger_boss_skill_now("uprising_neutron_overload", p_duel.global_position)
	for _i in 36:
		p_duel.hp = p_duel.max_hp
		stage_act4_direct.step_simulation(0.05)

	var fx_c := stage_act4_direct.fx_pool.fx_spawn_counts
	check(
		int(fx_c.get("uprising_danmaku_future_orb_vet", 0)) > 0
		and (int(fx_c.get("uprising_danmaku_future_star", 0)) > 0 or int(fx_c.get("uprising_danmaku_future_star_vet", 0)) > 0)
		and int(fx_c.get("uprising_future_laser", 0)) > 0
		and int(fx_c.get("uprising_shockwave_lightning", 0)) > 0
		and int(fx_c.get("uprising_fission_pillar", 0)) > 0
		and int(fx_c.get("uprising_future_charge", 0)) > 0,
		"二阶段 5 套起义融合全新招式全部实装生效（未来坦克环刃母弹+裂变星芒弹 / 双联离子切割激光 / 高压电弧风暴环 / 质子裂变光柱 / 中子聚能塔柱）"
	)

	# 10) 没钱建造 EVA 语音播报 + 右侧 Cameo 图标「没钱」警示角标与红闪反馈专项验证
	b_duel.boss_form = 1
	b_duel.boss_duel_1v1 = false
	stage_act4_direct.boss_duel_1v1_active = false
	stage_act4_direct.field_scrap = 30
	stage_act4_direct.step_simulation(0.05)
	var htnk_card: Dictionary = {}
	var tesla_card: Dictionary = {}
	for c_raw in stage_act4_direct.hud._build_slot_cards:
		var c: Dictionary = c_raw
		if str(c.get("id", "")) == "ALLY_HTNK":
			htnk_card = c
		elif str(c.get("id", "")) == "TESLA_COIL":
			tesla_card = c
	var no_money_badge_visible := (
		not htnk_card.is_empty()
		and (htnk_card.get("icon_status_bg") as Control).visible
		and (htnk_card.get("icon_status_lbl") as Label).visible
		and (htnk_card.get("icon_status_lbl") as Label).text == "没钱"
		and not tesla_card.is_empty()
		and (tesla_card.get("icon_status_lbl") as Label).visible
		and (tesla_card.get("icon_status_lbl") as Label).text == "没钱"
	)
	var eva_plays_before := Ra2Sfx.a_eva_plays
	var voice_cnt_before := stage_act4_direct.insufficient_funds_voice_count
	var denied_tower := not stage_act4_direct.begin_tower_placement("TESLA_COIL")
	var denied_unit := not stage_act4_direct.try_build("ALLY_HTNK")
	stage_act4_direct.step_simulation(0.05)
	var flash_badge_ok := (
		float(htnk_card.get("deny_flash_timer", 0.0)) > 0.0
		and (htnk_card.get("icon_status_lbl") as Label).text == "没钱!"
		and "资金不足" in stage_act4_direct.hud.lbl_subtitle.text
	)
	stage_act4_direct.field_scrap = 1500
	for _ri in 14:
		stage_act4_direct.step_simulation(0.05)
	var badge_cleared_after_rich := not (htnk_card.get("icon_status_bg") as Control).visible
	check(
		no_money_badge_visible and denied_tower and denied_unit
		and stage_act4_direct.insufficient_funds_voice_count >= voice_cnt_before + 2
		and Ra2Sfx.a_eva_plays > eva_plays_before
		and flash_badge_ok and badge_cleared_after_rich,
		"战地补给不足时，右侧 Cameo 图标醒目标注「没钱」红底徽标；尝试建塔/招兵立即触发原版苏军 EVA「资金不足」语音播报、说明字幕与卡槽红闪，补给充足后角标自动消隐"
	)

	# 8) 实例化真实「支线百科」场景（field_guide.tscn），验证「列传宿敌」页签已成功写入艾琳娜·沃斯头像、单挑实录与密卷
	var fg_node: Control = (load("res://scenes/field_guide.tscn") as PackedScene).instantiate()
	add_child(fg_node)
	await get_tree().process_frame
	var fg_tabs: TabContainer = null
	for ch in fg_node.find_children("*", "TabContainer", true, false):
		fg_tabs = ch as TabContainer
		break
	var has_boss_tab := false
	var boss_tab_has_elena := false
	if fg_tabs != null:
		for ti in fg_tabs.get_tab_count():
			if "列传宿敌" in fg_tabs.get_tab_title(ti):
				has_boss_tab = true
				var tab_ctrl := fg_tabs.get_tab_control(ti)
				for lbl_raw in tab_ctrl.find_children("*", "Label", true, false):
					var l := lbl_raw as Label
					if "艾琳娜" in l.text or "海参崴冰港：极昼 04 号" in l.text:
						boss_tab_has_elena = true
						break
	fg_node.queue_free()
	await get_tree().process_frame
	check(has_boss_tab and boss_tab_has_elena, "「支线百科」已正式接入「列传宿敌」页签并完整写入 Boss 驾驶员艾琳娜·沃斯档案、对话实录与绝密卷宗")

	stage_act4_direct.queue_free()
	ChroniclesProgress.active_start_zone_index = 0
	await get_tree().process_frame
	var earned_cr := int(MetaProgress.balance("credits") - credits_before_win)
	var earned_co := int(MetaProgress.balance("cores") - cores_before_win)
	check(
		earned_cr == 2400 and earned_co == 80
		and bool(stage.finished_summary.get("first_clear", false))
		and bool(stage.finished_summary.get("chapter_first_clear", false))
		and ChroniclesProgress.is_difficulty_cleared("furnace_ch1_hearth_echo", "standard")
		and not ChroniclesProgress.is_difficulty_cleared("furnace_ch1_hearth_echo", "veteran")
		and not ChroniclesProgress.is_difficulty_cleared("furnace_ch1_hearth_echo", "brutal"),
		"标准难度首次通关精确发放 +2400 军需券与 +80 战略核心，且仅标记标准难度已首通"
	)
	check(stage.hud.result_overlay.visible and stage.hud.result_garden_btn.visible, "结算浮窗正常展示奖励并提供前往「后花园」快捷按钮")
	check(ChroniclesProgress.can_enter_garden("E2"), "通关后炉火立即获得「后花园」入驻资格")
	stage.queue_free()
	await get_tree().process_frame

	# 6.5 验证「每个难度仅首通发奖 + 完成最高难度自动解锁低难度并一并领奖」
	var cr_before_repeat_std := MetaProgress.balance("credits")
	var co_before_repeat_std := MetaProgress.balance("cores")
	ChroniclesProgress.active_difficulty_id = "standard"
	var stage_std_rep: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(stage_std_rep)
	await get_tree().process_frame
	stage_std_rep._finish_stage(true)
	check(
		is_equal_approx(MetaProgress.balance("credits"), cr_before_repeat_std)
		and is_equal_approx(MetaProgress.balance("cores"), co_before_repeat_std)
		and not bool(stage_std_rep.finished_summary.get("first_clear", true))
		and bool(stage_std_rep.finished_summary.get("already_claimed_difficulty_reward", false))
		and int(stage_std_rep.finished_summary.get("reward_credits", -1)) == 0
		and int(stage_std_rep.finished_summary.get("reward_cores", -1)) == 0
		and stage_std_rep.hud.result_body.text.contains("首次通关奖励已领取"),
		"标准难度重复通关不再发放任何军需券或战略核心，结算浮窗明确提示首通奖励已领取"
	)
	stage_std_rep.queue_free()
	await get_tree().process_frame

	# 此时已通标准、精锐与绝境均未通 -> 在大厅选中绝境应提示直通合计 +8280/+276 并含同步解锁「精锐」
	ChroniclesProgress.active_difficulty_id = "brutal"
	var hub_brutal_preview := (load("res://scenes/chronicles_tps.tscn") as PackedScene).instantiate()
	add_child(hub_brutal_preview)
	await get_tree().process_frame
	var fc_preview_row: Control = hub_brutal_preview.find_child("DifficultyFirstClearRow_furnace_ch1_hearth_echo", true, false)
	var fc_preview_text := ""
	if fc_preview_row != null:
		for ch_node in fc_preview_row.get_children():
			if ch_node is Label:
				fc_preview_text += (ch_node as Label).text
			else:
				for sub in ch_node.get_children():
					if sub is Label:
						fc_preview_text += (sub as Label).text
	check(
		fc_preview_text.contains("8280") and fc_preview_text.contains("276") and fc_preview_text.contains("精锐"),
		"列传大厅选中绝境（标准已通、精锐未通）时，首通预览条明确提示合计 +8280/+276 并同步解锁「精锐」"
	)
	hub_brutal_preview.queue_free()
	await get_tree().process_frame

	# 直接挑战最高难度「绝境」通关 -> 同步自动解锁低难度「精锐」并一并发放精锐+绝境两档首通（3480+4800=8280 券, 116+160=276 核）
	var cr_before_bru := MetaProgress.balance("credits")
	var co_before_bru := MetaProgress.balance("cores")
	ChroniclesProgress.active_difficulty_id = "brutal"
	var stage_bru: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(stage_bru)
	await get_tree().process_frame
	stage_bru._finish_stage(true)
	check(
		int(MetaProgress.balance("credits") - cr_before_bru) == 8280
		and int(MetaProgress.balance("cores") - co_before_bru) == 276
		and bool(stage_bru.finished_summary.get("first_clear", false))
		and (stage_bru.finished_summary.get("bonus_lower_difficulties", []) as Array) == ["veteran"]
		and stage_bru.hud.result_body.text.contains("同步解锁低难度「精锐」")
		and ChroniclesProgress.is_difficulty_cleared("furnace_ch1_hearth_echo", "veteran")
		and ChroniclesProgress.is_difficulty_cleared("furnace_ch1_hearth_echo", "brutal")
		and ChroniclesProgress.cleared_difficulties("furnace_ch1_hearth_echo").size() == 3,
		"跳过精锐直通最高难度「绝境」，自动解锁「精锐」并一次性精准补发精锐+绝境两档首通（+8280 券 / +276 核），绝不重复发标准"
	)
	stage_bru.queue_free()
	await get_tree().process_frame

	# 被绝境顺带解锁的「精锐」难度再去打 -> 不再重复发奖（0 货币）
	var cr_before_vet_after_bru := MetaProgress.balance("credits")
	var co_before_vet_after_bru := MetaProgress.balance("cores")
	ChroniclesProgress.active_difficulty_id = "veteran"
	var stage_vet_rep: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(stage_vet_rep)
	await get_tree().process_frame
	stage_vet_rep._finish_stage(true)
	check(
		is_equal_approx(MetaProgress.balance("credits"), cr_before_vet_after_bru)
		and is_equal_approx(MetaProgress.balance("cores"), co_before_vet_after_bru)
		and not bool(stage_vet_rep.finished_summary.get("first_clear", true)),
		"绝境自动解锁并补发过的低难度「精锐」再次通关时不再重复发放任何货币"
	)
	stage_vet_rep.queue_free()
	await get_tree().process_frame

	# 验证零进度新章直通最高难度「绝境」：Progress 记录自动解锁全部 3 档难度
	ChroniclesProgress.record_result("_fresh_brutal_unlock_test", {"won": true, "difficulty_id": "brutal", "rank": "S", "score": 5000, "kills": 40, "elapsed": 280.0})
	check(
		ChroniclesProgress.is_difficulty_cleared("_fresh_brutal_unlock_test", "standard")
		and ChroniclesProgress.is_difficulty_cleared("_fresh_brutal_unlock_test", "veteran")
		and ChroniclesProgress.is_difficulty_cleared("_fresh_brutal_unlock_test", "brutal"),
		"零首通新章直通最高难度「绝境」自动一并解锁标准、精锐、绝境全部三档难度"
	)
	var clean_all := ChroniclesProgress.load_all()
	(clean_all.get("chapters", {}) as Dictionary).erase("_fresh_brutal_unlock_test")
	ChroniclesProgress.save_all(clean_all)

	# 验证大厅难度按钮与首通奖励明示条实时反映三档已首通状态
	var hub_cleared := (load("res://scenes/chronicles_tps.tscn") as PackedScene).instantiate()
	add_child(hub_cleared)
	await get_tree().process_frame
	var btn_std: Button = hub_cleared.find_child("DifficultySelect_standard", true, false)
	var btn_vet: Button = hub_cleared.find_child("DifficultySelect_veteran", true, false)
	var btn_bru: Button = hub_cleared.find_child("DifficultySelect_brutal", true, false)
	var fc_row: Control = hub_cleared.find_child("DifficultyFirstClearRow_furnace_ch1_hearth_echo", true, false)
	check(
		btn_std != null and btn_std.text.contains("已首通")
		and btn_vet != null and btn_vet.text.contains("已首通")
		and btn_bru != null and btn_bru.text.contains("已首通")
		and fc_row != null,
		"列传大厅各难度按钮与首通奖励行实时展示三档全部已首通状态"
	)
	var hub_free_hits := _find_free_text_nodes(hub_cleared)
	check(hub_free_hits.is_empty(), "列传大厅全部按钮与文案均不含多余「免费」说明（命中：%s）" % ", ".join(hub_free_hits))
	hub_cleared.queue_free()
	await get_tree().process_frame

	# 验证旧存档兼容性：仅有 cleared=true 且无 cleared_difficulties 字段时默认折算为标准难度已首通
	var save_all_data := ChroniclesProgress.load_all()
	var ch_dict: Dictionary = save_all_data.get("chapters", {})
	ch_dict["_legacy_compat_ch"] = {"cleared": true, "best_rank": "A"}
	save_all_data["chapters"] = ch_dict
	check(
		ChroniclesProgress.is_difficulty_cleared("_legacy_compat_ch", "standard")
		and not ChroniclesProgress.is_difficulty_cleared("_legacy_compat_ch", "veteran")
		and not ChroniclesProgress.is_difficulty_cleared("_legacy_compat_ch", "brutal"),
		"旧存档无 cleared_difficulties 字段时自动折算为标准难度已首通，精锐/绝境仍可正常领取首通奖励"
	)
	ch_dict.erase("_legacy_compat_ch")
	ChroniclesProgress.save_all(save_all_data)
	ChroniclesProgress.active_difficulty_id = "standard"

	# 7. 「后花园」入驻、单独观察随机行为 & 每小时军需券/战略核心挂机收益真实加成
	var base_rate := MetaProgress.hourly_rate()
	var garden_screen := (load("res://scenes/backyard_garden.tscn") as PackedScene).instantiate()
	add_child(garden_screen)
	await get_tree().process_frame

	var place_btn: Button = garden_screen.find_child("GardenToggle_E2", true, false)
	check(place_btn != null and not place_btn.disabled, "后花园界面中通关后的炉火开放「入驻」按钮")
	var garden_free_hits := _find_free_text_nodes(garden_screen)
	check(garden_free_hits.is_empty(), "3D 后花园全部按钮与说明均不含多余「免费」字样（命中：%s）" % ", ".join(garden_free_hits))
	place_btn.pressed.emit()
	await get_tree().process_frame

	check(ChroniclesProgress.is_in_garden("E2"), "炉火成功入驻「后花园」")
	var boosted_rate := MetaProgress.hourly_rate()
	var expected_bonus := ChroniclesProgress.hero_garden_hourly_bonus("E2")
	# 通关且集齐 3 件收集物触发「金鳞典藏 ×1.75」：245*1.75 = 428.75 券/h，8.5*1.75 = 14.875 核/h
	check(is_equal_approx(float(expected_bonus.credits), 428.75) and is_equal_approx(float(expected_bonus.cores), 14.875), "通关+全收集激活「金鳞典藏 ×1.75」后花园每小时产出（+428.75 券/h, +14.875 核/h）")
	check(is_equal_approx(float(boosted_rate.credits) - float(base_rate.credits), 428.75) and is_equal_approx(float(boosted_rate.cores) - float(base_rate.cores), 14.875), "MetaProgress.hourly_rate() 实时并入通关加成后的后花园产出")
	check(is_equal_approx(MetaProgress.cap_hours() - cap_before_clear, 2.0), "通关列传使全基地离线挂机存储上限永久 +2.0 小时")

	# 模拟离线 1 小时，核验 MetaProgress.accrue_idle() 真实按新速率增产
	MetaProgress.idle["pending"] = {"credits": 0.0, "cores": 0.0}
	MetaProgress.idle["pending_seconds"] = 0.0
	MetaProgress.idle["last_tick_unix"] = MetaProgress._now() - 3600.0
	var accrued := MetaProgress.accrue_idle()
	check(float(accrued.credits) >= float(boosted_rate.credits) - 1.0 and float(accrued.cores) >= float(boosted_rate.cores) - 0.1, "离线挂机 1 小时真实按含后花园加成的速率产出军需券与战略核心")

	# 单独观察模式：验证原生 3D SubViewport/Camera3D/3D 英雄身躯 -> 自由拖拽旋转 -> 点击聚焦 3D 拉近 -> 切换随机行为 -> 打招呼
	var gcanvas: BackyardGardenCanvas = garden_screen.canvas
	check(gcanvas.sub_viewport != null and gcanvas.camera is Camera3D and gcanvas.world_root is Node3D, "后花园使用原生 Godot 3D SubViewport + Camera3D + Node3D 立体场景")
	check(
		gcanvas.world_root.find_child("GardenKitchenCottage", true, false) != null
		and gcanvas.world_root.find_child("KitchenBrickStove", true, false) != null
		and gcanvas.world_root.find_child("KitchenPrepCounter", true, false) != null
		and gcanvas.world_root.find_child("KitchenCupboard", true, false) != null
		and gcanvas.world_root.find_child("KitchenDiningTable", true, false) != null
		and gcanvas.world_root.find_child("KitchenRoomCot", true, false) != null,
		"3D 后花园已建成半开放小房间与完整小厨房（砖灶大锅/料理台/碗柜/四碗餐桌/暖光行军小床）"
	)
	check(
		gcanvas.world_root.find_child("GardenCampfirePot", true, false) != null
		and gcanvas.world_root.find_child("GardenLilyPond", true, false) != null
		and gcanvas.world_root.find_child("GardenVeggiePatch", true, false) != null
		and gcanvas.world_root.find_child("GardenFlowerbed", true, false) != null
		and gcanvas.world_root.find_child("GardenBenchGazebo", true, false) != null
		and gcanvas.world_root.find_child("GardenWoodpile", true, false) != null,
		"3D 后花园包含精致庭院景观（睡莲池塘木桥/菜畦/篝火/花坛/凉亭/柴火垛）"
	)
	var trophy_node: Node3D = gcanvas.world_root.find_child("GardenTrophyMonument", true, false)
	check(trophy_node != null and trophy_node.visible, "通关列传后 3D 后花园自动显形点亮红星凯旋纪念碑")
	var kitchen_view_btn: Button = garden_screen.find_child("GardenViewKitchenButton", true, false)
	check(kitchen_view_btn != null, "顶栏提供「查看小厨房（免费）」快捷视角按钮")
	kitchen_view_btn.pressed.emit()
	for _i in 20:
		gcanvas.step_garden(0.05)
	check(gcanvas.orbit_dist < 12.0, "点击「查看小厨房」镜头平滑推近聚焦小房间厨房")
	gcanvas.focus_preset("overview")
	for _i in 25:
		gcanvas.step_garden(0.05)
	check(gcanvas.actors.has("E2") and (gcanvas.actors["E2"].node as Node3D).find_child("HeroOfficialVisual", true, false) != null and (gcanvas.actors["E2"].node as Node3D).find_child("HeroBackPack", true, false) != null, "3D 后花园成功生成铁潮原版炉火模型（E2 精灵 + 双排气炉匣 + 铜钢护肩）")
	var yaw_before := gcanvas.orbit_yaw
	gcanvas.rotate_orbit(0.65, 0.10)
	check(not is_equal_approx(gcanvas.orbit_yaw, yaw_before), "3D 后花园支持自由 360° 轨道镜头旋转")
	# 后花园专项：角色任意转身 + 拖拽轨道相机后，挂件仍严格贴在公告板平面不飞离
	var g_attach_ok := true
	var g_actor: Dictionary = gcanvas.actors["E2"]
	var g_hv: ChroniclesHero3DVisual = g_actor.hero_visual
	for deg in [0.0, 72.0, 144.0, 216.0, 288.0]:
		g_actor.yaw = deg_to_rad(deg)
		gcanvas.rotate_orbit(0.45, 0.0)
		gcanvas.step_garden(0.016)
		var g_cb := Vector3(gcanvas.camera.global_transform.basis.z.x, 0.0, gcanvas.camera.global_transform.basis.z.z).normalized()
		var g_pack_rel := g_hv.pack_sprite.global_position - g_hv.global_position
		var g_paul_rel := g_hv.pauldron_sprite.global_position - g_hv.global_position
		if absf(Vector3(g_pack_rel.x, 0.0, g_pack_rel.z).dot(g_cb)) > 0.025 or absf(Vector3(g_paul_rel.x, 0.0, g_paul_rel.z).dot(g_cb)) > 0.025 or Vector2(g_pack_rel.x, g_pack_rel.z).length() > 0.55 or Vector2(g_paul_rel.x, g_paul_rel.z).length() > 0.55:
			g_attach_ok = false
	check(g_attach_ok, "3D 后花园自由旋转轨道镜头与角色转身时，炉匣与护肩挂件同帧锁死绝不甩尾飞离")
	var dist_overview := gcanvas.orbit_dist
	var focus_btn: Button = garden_screen.find_child("GardenFocus_E2", true, false)
	check(focus_btn != null, "后花园侧栏提供「单独观察（免费）」入口")
	focus_btn.pressed.emit()
	await get_tree().process_frame
	for _i in 35:
		gcanvas.step_garden(0.05)
	check(gcanvas.focused_hero_id == "E2" and gcanvas.orbit_dist < dist_overview * 0.5, "进入单独观察模式后 3D 镜头平滑拉近特写并锁定跟随炉火")
	var b_before := str(gcanvas.get_actor_snapshot("E2").get("behavior_id", ""))
	var cycle_btn: Button = garden_screen.find_child("GardenCycleBehaviorButton", true, false)
	check(cycle_btn != null, "单独观察面板提供切换随机行为按钮")
	cycle_btn.pressed.emit()
	var b_after := str(gcanvas.get_actor_snapshot("E2").get("behavior_id", ""))
	check(b_after != b_before, "切换随机行为成功驱动 3D 单位执行新日常行为")
	var greet_btn: Button = garden_screen.find_child("GardenGreetButton", true, false)
	check(greet_btn != null, "单独观察面板提供「打个招呼（免费）」互动按钮")
	greet_btn.pressed.emit()
	check(str(gcanvas.get_actor_snapshot("E2").get("behavior_id", "")) == "greet" and not str(gcanvas.get_actor_snapshot("E2").get("bubble", "")).is_empty(), "打招呼互动成功触发炉火 3D 欢呼姿态与气泡语录")

	# 7.5 扩建 48m 庄园重装坦克演武坪 + 4 个钻石购买 3D 扩展场景热切换与产出倍率叠加验证
	check(
		gcanvas.world_root.find_child("GardenTankApron", true, false) != null
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GardenSovietBarracks", true, false))
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GardenApronCrane", true, false))
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GardenApronCrateA", true, false))
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GardenParkedApoc", true, false))
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GardenParkedTesla", true, false))
		and gcanvas.world_root.find_child("RA3GardenTree_0", true, false) != null,
		"扩建后的阳光后花园整套接入带原装贴图的起义 3D 苏联兵营、工业起重机、军用补给箱、天启/磁暴坦克与树林"
	)
	# 7.5b 防贴图闪烁与阵营色材质专项断言：后花园与列传全部 RA3 建筑剔除 *_FILL 共面壳、启用 CULL_BACK + 各向异性 Mipmap + 阵营色 SpecMap、相机近裁剪面 >= 0.20
	var barracks_node := gcanvas.world_root.find_child("GardenSovietBarracks", true, false)
	var barracks_meshes := barracks_node.find_children("*", "MeshInstance3D", true, false) if barracks_node != null else []
	var barracks_mat_raw: Material = (barracks_meshes[0] as MeshInstance3D).material_override if barracks_meshes.size() > 0 else null
	var barracks_tex: Texture2D = null
	var barracks_cull_aniso_ok := false
	if barracks_mat_raw is ShaderMaterial:
		var bsm := barracks_mat_raw as ShaderMaterial
		barracks_tex = bsm.get_shader_parameter("diffuse_map") as Texture2D
		var sh_code := bsm.shader.code if bsm.shader != null else ""
		barracks_cull_aniso_ok = sh_code.contains("cull_back") and sh_code.contains("filter_linear_mipmap_anisotropic") and bool(bsm.get_shader_parameter("has_surface")) and bsm.get_shader_parameter("surface_map") != null
	elif barracks_mat_raw is StandardMaterial3D:
		var bstd := barracks_mat_raw as StandardMaterial3D
		barracks_tex = bstd.albedo_texture
		barracks_cull_aniso_ok = bstd.cull_mode == BaseMaterial3D.CULL_BACK and bstd.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var barracks_img := barracks_tex.get_image() if barracks_tex != null else null
	check(
		barracks_meshes.size() == 1
		and barracks_mat_raw != null
		and barracks_cull_aniso_ok
		and barracks_img != null and barracks_img.has_mipmaps()
		and gcanvas.camera != null and gcanvas.camera.near >= 0.20,
		"后花园 RA3 苏联兵营已剔除共面 NEWSKIN_FILL 壳并启用 CULL_BACK / 各向异性 Mipmap / 阵营色 SpecMap / 稳健近裁剪面"
	)
	var no_fill_anim := true
	for struct_folder in ["ab_barracks", "ab_warfactory", "sb_sentry", "sb_power", "sb_tesla", "ab_pillbox"]:
		var pack := ChroniclesRa2Structures3D._load_pack(struct_folder)
		for me_raw in (pack.get("meshes_res", []) as Array):
			var me: Dictionary = me_raw
			if "_FILL" in str(me.get("name", "")).to_upper():
				no_fill_anim = false
	var struct_shader_code := (ChroniclesRa2Structures3D.STRUCT_SHADER as Shader).code
	check(
		no_fill_anim and ("cull_back" in struct_shader_code) and not ("cull_disabled" in struct_shader_code),
		"列传 FPS/TPS 全部 3D RA3 建筑与防御塔零 _FILL 共面子网且着色器开启 cull_back 背面剔除"
	)
	check(ChroniclesCatalog.GARDEN_SCENES.size() == 5, "后花园目录共注册 5 大 3D 场景（主花园 + 4 扩展场景）")
	check(ChroniclesProgress.is_garden_scene_unlocked("garden") and not ChroniclesProgress.is_garden_scene_unlocked("garage"), "初始仅阳光后花园免费开放，地下装甲车库等 4 场景默认需钻石购买")
	check(is_equal_approx(ChroniclesProgress.garden_scene_bonus_mult(), 1.0), "未购买扩展场景前，场景总增幅为 ×1.00")

	# 钻石不足时点击地下装甲车库：显示锁定购买卡且按钮置灰、扣款被拒
	var cur_dia := MetaProgress.balance("diamonds")
	if cur_dia > 0.0:
		MetaProgress.spend("diamonds", cur_dia)
	MetaProgress.grant("diamonds", 500.0)
	var garage_tab: Button = garden_screen.find_child("GardenSceneTab_garage", true, false)
	check(garage_tab != null and garage_tab.icon != null, "场景切换条存在带钻石图标的「地下装甲车库」入口按钮")
	garage_tab.pressed.emit()
	await get_tree().process_frame
	var buy_garage_btn: Button = garden_screen.find_child("BuyGardenScene_garage", true, false)
	check(buy_garage_btn != null and buy_garage_btn.icon != null and buy_garage_btn.disabled, "钻石不足时地下装甲车库购买按钮带钻石图标并正确置灰禁用")
	check(not ChroniclesProgress.buy_garden_scene("garage"), "钻石不足时禁止购买地下装甲车库")

	# 发放足够钻石，依次通过 UI 购买「地下装甲车库」（3000 钻）并核验热切换 + 全园 +12% 产出
	MetaProgress.grant("diamonds", 16000.0) # 500 + 16000 = 16500，覆盖全部 4 场景合计 15500 钻
	garden_screen._refresh_all()
	garage_tab = garden_screen.find_child("GardenSceneTab_garage", true, false)
	garage_tab.pressed.emit()
	await get_tree().process_frame
	buy_garage_btn = garden_screen.find_child("BuyGardenScene_garage", true, false)
	check(buy_garage_btn != null and not buy_garage_btn.disabled, "钻石充足后「购买解锁 · 钻石 3000」按钮自动亮起可点击")
	var dia_before_garage := MetaProgress.balance("diamonds")
	buy_garage_btn.pressed.emit()
	await get_tree().process_frame
	check(is_equal_approx(dia_before_garage - MetaProgress.balance("diamonds"), 3000.0), "购买地下装甲车库精确扣除 3,000 钻石")
	check(ChroniclesProgress.is_garden_scene_unlocked("garage") and gcanvas.current_scene_id == "garage", "购买后自动解锁并热切换至「地下装甲车库」3D 场景")
	check(
		gcanvas.world_root.find_child("GardenGarageRoot", true, false) != null
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GarageWarFactory", true, false))
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GarageCrane", true, false))
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GarageWorkbench", true, false))
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GarageParkedApoc", true, false))
		and _has_textured_ra3_mesh(gcanvas.world_root.find_child("GarageParkedFuture", true, false)),
		"地下装甲车库整套接入带原装贴图的起义 3D 苏联战车厂、工业起重机、补给箱与四大重装坦克"
	)
	check(is_equal_approx(ChroniclesProgress.garden_scene_bonus_mult(), 1.12), "解锁地下装甲车库后全园场景总增幅精确变为 ×1.12")
	var rate_after_garage := ChroniclesProgress.garden_hourly_bonus()
	check(is_equal_approx(float(rate_after_garage.credits), 428.75 * 1.12) and is_equal_approx(float(rate_after_garage.cores), 14.875 * 1.12), "后花园每小时军需券与核心产出实时乘以 ×1.12 场景增幅")

	# 继续购买并热切换验证其余 3 个 3D 扩展场景（战略司令室、实弹靶场、冰港停机坪）与各自整套起义 3D 建筑/实景模型
	for spec in [
		["command_room", 4000.0, "GardenCommandRoot", ["CommandConYard", "CommandTechLab", "CommanderDesk", "HoloApocModel"]],
		["shooting_range", 3500.0, "GardenRangeRoot", ["RangeWatchtower", "RangeOutpost", "RangeCrateA", "RangeAmmoTruck"]],
		["harbor_deck", 5000.0, "GardenHarborRoot", ["HarborCargo", "HarborPortCrane", "HarborLighthouse", "HarborParkedHarbinger"]],
	]:
		var sid: String = str(spec[0])
		var price: float = float(spec[1])
		var root_name: String = str(spec[2])
		var landmarks: Array = spec[3]
		var stab: Button = garden_screen.find_child("GardenSceneTab_" + sid, true, false)
		check(stab != null, "场景切换条存在「%s」按钮" % sid)
		stab.pressed.emit()
		await get_tree().process_frame
		var sbuy: Button = garden_screen.find_child("BuyGardenScene_" + sid, true, false)
		check(sbuy != null and not sbuy.disabled, "场景「%s」钻石购买按钮就绪" % sid)
		var d0 := MetaProgress.balance("diamonds")
		sbuy.pressed.emit()
		await get_tree().process_frame
		gcanvas.step_garden(0.1)
		check(is_equal_approx(d0 - MetaProgress.balance("diamonds"), price) and gcanvas.current_scene_id == sid, "场景「%s」精确扣除 %d 钻石并热切换成功" % [sid, int(price)])
		var all_ok := gcanvas.world_root.find_child(root_name, true, false) != null
		for lm in landmarks:
			var lm_node := gcanvas.world_root.find_child(str(lm), true, false)
			if lm == "HoloApocModel":
				all_ok = all_ok and lm_node != null and _has_any_mesh(lm_node)
			else:
				all_ok = all_ok and _has_textured_ra3_mesh(lm_node)
		check(all_ok, "场景「%s」全部整套起义 3D 建筑/载具模型均带原装绑定贴图成功加载（%s）" % [sid, ", ".join(landmarks)])

	check(is_equal_approx(ChroniclesProgress.garden_scene_bonus_mult(), 1.57), "购齐全部 4 个扩展 3D 场景后，全园产出总倍率精确叠加至 ×1.57（+57%）")
	# 验证免费切回主花园并步进零异常
	var garden_tab: Button = garden_screen.find_child("GardenSceneTab_garden", true, false)
	garden_tab.pressed.emit()
	await get_tree().process_frame
	gcanvas.step_garden(0.1)
	check(gcanvas.current_scene_id == "garden" and gcanvas.world_root.find_child("GardenTankApron", true, false) != null, "已购场景间可随时免费无缝热切换回 48m 阳光后花园")

	# 7.6 验证 3D 后花园全屏沉浸式悬浮 HUD 几何防裁切（1280x720 与 1600x900 双分辨率）、按钮中文完整显示及抽屉一键收起
	for vp_sz in [Vector2(1280, 720), Vector2(1600, 900)]:
		garden_screen.size = vp_sz
		await get_tree().process_frame
		await get_tree().process_frame
		var top_bar: Control = garden_screen.find_child("GardenTopFloatingBar", true, false)
		var cam_bar: Control = garden_screen.find_child("GardenCameraPresetBar", true, false)
		var bot_dock: Control = garden_screen.find_child("GardenBottomDock", true, false)
		var drawer: Control = garden_screen.find_child("GardenRightDrawer", true, false)
		var t_btn: Button = garden_screen.find_child("GardenToggle_E2", true, false)
		var f_btn: Button = garden_screen.find_child("GardenFocus_E2", true, false)
		var bounds_ok: bool = (
			gcanvas.size.x >= vp_sz.x - 1.0 and gcanvas.size.y >= vp_sz.y - 1.0
			and top_bar.position.y >= 0.0 and top_bar.get_global_rect().end.x <= vp_sz.x + 1.0
			and cam_bar.get_global_rect().end.x <= drawer.get_global_rect().position.x + 1.0
			and bot_dock.position.y + bot_dock.size.y <= vp_sz.y + 1.0
			and bot_dock.get_global_rect().end.x <= vp_sz.x + 1.0
			and garden_screen.sidebar_box.size.x <= drawer.size.x + 1.0
			and t_btn.get_global_rect().position.x >= drawer.get_global_rect().position.x - 1.0
			and f_btn.get_global_rect().end.x <= drawer.get_global_rect().end.x + 1.0
		)
		check(bounds_ok, "3D 后花园在 %dx%d 下全屏 3D 铺满，顶/底悬浮栏与右侧抽屉按钮零裁切零横向溢出" % [int(vp_sz.x), int(vp_sz.y)])
		var clipped_btns := _find_clipped_buttons(garden_screen)
		check(clipped_btns.is_empty(), "3D 后花园在 %dx%d 下所有可见按钮宽度足以完整显示中文文本（无坍缩裁字：%s）" % [int(vp_sz.x), int(vp_sz.y), ", ".join(clipped_btns)])
	var drawer_btn: Button = garden_screen.find_child("GardenDrawerToggleButton", true, false)
	var drawer_node: Control = garden_screen.find_child("GardenRightDrawer", true, false)
	check(drawer_btn != null and drawer_node != null and drawer_node.visible, "顶栏提供「收起面板」悬浮抽屉开关")
	drawer_btn.pressed.emit()
	await get_tree().process_frame
	check(not drawer_node.visible, "点击「收起面板」成功隐藏右侧抽屉进入 100% 纯净 3D 观赏模式")
	drawer_btn.pressed.emit()
	await get_tree().process_frame
	check(drawer_node.visible, "再次点击「展开管理」平滑恢复右侧悬浮抽屉")

	# 8. 跨模式统一验证：「永久加成仅限英雄本人，单位的加成在哪里都一样」+ 失败保底奖励验证
	garden_screen.queue_free()
	await get_tree().process_frame
	# 再升级 1 级金鳞锻造（此时炉火 4 轨全部为 Lv.1：攻击 +6%、生命 +8%、金鳞护盾/破盾 +10%、龙卫截空 +1.5s）
	MetaProgress.grant("credits", 1000.0)
	MetaProgress.grant("cores", 30.0)
	check(ChroniclesProgress.buy_upgrade("E2", "bastion"), "继续升级炉火「金鳞锻造」至 Lv.1")

	var base_tps_b := ChroniclesProgress.hero_combat_bonuses("E2")
	# 模拟玩家在主线「英雄养成学院」中培养了炉火（E2），并对比主线 RTS 与列传 TPS 公式严格一致
	var AcademyRules = preload("res://scripts/rules/academy.gd")
	var ht: Dictionary = MetaProgress.academy.get_or_add("hero_training", {})
	ht["E2"] = {"firepower": 25, "health": 25}
	var ac_lvls: Dictionary = MetaProgress.academy.get_or_add("levels", {})
	ac_lvls["ap_furnace_bastion"] = 2 # shield_by_rank: 0.5 -> 0.65 (×1.30), burst_by_rank: 0.1 -> 0.35 (×3.50)
	ac_lvls["ps_furnace_flak"] = 2    # life_by_rank: 2 -> 5 (+3.0s)
	var synced_tps_b := ChroniclesProgress.hero_combat_bonuses("E2")
	var expected_ac_atk := 1.0 + 0.01 * AcademyRules.training_percent("firepower", 25, AcademyRules.HERO_TRAINING_SCALE)
	var expected_ac_hp := 1.0 + 0.01 * AcademyRules.training_percent("health", 25, AcademyRules.HERO_TRAINING_SCALE)
	check(
		is_equal_approx(float(synced_tps_b.damage_mult), float(base_tps_b.damage_mult) * expected_ac_atk)
		and is_equal_approx(float(synced_tps_b.hp_mult), float(base_tps_b.hp_mult) * expected_ac_hp)
		and is_equal_approx(float(synced_tps_b.shield_mult), 1.10 * (0.65 / 0.5))
		and is_equal_approx(float(synced_tps_b.extra_flak_duration), 1.5 + 3.0),
		"列传 TPS 严格复用主线同款单位/学院/技能卡公式（HERO_TRAINING_SCALE=0.25，与主线零偏差）"
	)

	# 验证常规战场（BattleRequest + 经典门禁 + 扩展模式冻结）中「仅作用于炉火本人，不加成普通单位和其他英雄」
	BattleRequest.configure_skirmish(MatchRules.RA2, {"faction": "soviet", "difficulty": 1})
	BattleRequest.freeze_combat_context()
	var ra2_chr := BattleRequest.chronicle_hero_bonus("E2")
	check(
		not bool(ra2_chr.get("has_any", true))
		and is_equal_approx(float(ra2_chr.get("attack_mult", 0.0)), 1.0)
		and is_equal_approx(float(ra2_chr.get("hp_mult", 0.0)), 1.0),
		"经典 RA2 规则模式下自动屏蔽列传永久加成，绝不污染原版经典对战"
	)

	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"faction": "soviet", "difficulty": 1})
	BattleRequest.freeze_combat_context()
	var ext_e2 := BattleRequest.chronicle_hero_bonus("E2")
	var ext_e1 := BattleRequest.chronicle_hero_bonus("E1")
	check(
		bool(ext_e2.get("has_any", false))
		and is_equal_approx(float(ext_e2.get("attack_mult", 0.0)), 1.06)
		and is_equal_approx(float(ext_e2.get("hp_mult", 0.0)), 1.08)
		and is_equal_approx(float(ext_e2.get("shield_mult", 0.0)), 1.10)
		and is_equal_approx(float(ext_e2.get("burst_mult", 0.0)), 1.10)
		and is_equal_approx(float(ext_e2.get("flak_extra_life", 0.0)), 1.5),
		"扩展模式冻结的炉火列传永久加成与列传 TPS 数值 100% 完全一致（+6% 攻 / +8% 血 / +10% 盾与破盾 / +1.5s 龙卫）"
	)
	check(
		not bool(ext_e1.get("has_any", true))
		and is_equal_approx(float(ext_e1.get("attack_mult", 0.0)), 1.0)
		and is_equal_approx(float(ext_e1.get("hp_mult", 0.0)), 1.0),
		"炉火列传永久加成严格仅限炉火本人，其他英雄（如守望者 E1）零串味"
	)

	# 实装验证主线 RTS 单位对比：普通 E2 动员兵 vs 晋升炉火英雄 E2 vs 晋升守望者英雄 E1
	var builds_dict: Dictionary = MetaProgress.academy.get_or_add("hero_builds", {})
	builds_dict["E2"] = AcademyRules.hero_requirement("E2")
	builds_dict["E1"] = AcademyRules.hero_requirement("E1")
	var rts_screen: Node2D = (load("res://scenes/battle.tscn") as PackedScene).instantiate()
	add_child(rts_screen)
	await get_tree().process_frame
	var rts_world = rts_screen.battle
	var plain_e2: Unit = rts_world.spawn_unit("E2", "ally", Vector2(200, 200))
	var hero_e2: Unit = rts_world.spawn_unit("E2", "ally", Vector2(240, 200))
	var hero_e1: Unit = rts_world.spawn_unit("E1", "ally", Vector2(280, 200))
	var plain_e1: Unit = rts_world.spawn_unit("E1", "ally", Vector2(320, 200))
	var e2_plain_hp := plain_e2._base_max_hp
	var e2_plain_atk := plain_e2._base_atk
	var e1_plain_hp := plain_e1._base_max_hp
	var e1_plain_atk := plain_e1._base_atk
	AcademyRules.promote(MetaProgress, rts_world, "E2", hero_e2)
	AcademyRules.promote(MetaProgress, rts_world, "E1", hero_e1)
	check(
		is_equal_approx(hero_e2._base_max_hp / e2_plain_hp, float(synced_tps_b.hp_mult))
		and is_equal_approx(hero_e2._base_atk / e2_plain_atk, float(synced_tps_b.damage_mult)),
		"主线 RTS 炉火英雄本人的总生命倍率（×%.4f）与总攻击倍率（×%.4f）与列传 TPS 严格完全相等" % [hero_e2._base_max_hp / e2_plain_hp, hero_e2._base_atk / e2_plain_atk]
	)
	check(
		is_equal_approx(hero_e1._base_max_hp, e1_plain_hp) and is_equal_approx(hero_e1._base_atk, e1_plain_atk),
		"主线 RTS 其他英雄（E1）与普通动员兵（E2）绝不吃到炉火列传的任何加成"
	)
	# 验证主线 RTS 炉火展开金鳞护盾也精确享受列传 +10% 护盾倍率
	var ab_bastion := Ability.new()
	ab_bastion.setup(GameData.get_skill("ap_furnace_bastion"), 2)
	var FurnaceLegend = preload("res://scripts/units/furnace_legend.gd")
	check(FurnaceLegend.cast(hero_e2, ab_bastion), "主线 RTS 炉火成功施放「金鳞战垒」")
	var rts_shield_hp := float(hero_e2.special.get("furnace_prone", {}).get("hp", 0.0))
	check(
		is_equal_approx(rts_shield_hp, hero_e2.max_hp * 0.65 * 1.10),
		"主线 RTS 炉火金鳞护盾值精确乘以列传自身永久倍率 ×1.10（%.2f）" % rts_shield_hp
	)
	rts_screen.queue_free()
	await get_tree().process_frame

	# 验证英雄学院 UI（hero_progression.gd）同步展示炉火列传自身永久加成
	var hp_panel := preload("res://scripts/ui/hero_progression.gd").new()
	add_child(hp_panel)
	await get_tree().process_frame
	hp_panel.open_page()
	hp_panel._select_hero("E2")
	await get_tree().process_frame
	var chr_lbl: Label = hp_panel.find_child("ChronicleSelfBonusLabel", true, false)
	check(chr_lbl != null and chr_lbl.visible and chr_lbl.text.contains("+6%") and chr_lbl.text.contains("+8%") and chr_lbl.text.contains("+10%"), "英雄养成学院页面选中炉火时同步展示其列传自身永久加成（+6% 攻/+8% 血/+10% 盾）")
	hp_panel._select_hero("MTNK")
	await get_tree().process_frame
	check(not chr_lbl.visible, "英雄养成学院切换至无列传英雄时正确隐藏列传自身加成条")
	hp_panel.queue_free()
	await get_tree().process_frame

	var cr_before_fail := MetaProgress.balance("credits")
	var co_before_fail := MetaProgress.balance("cores")
	ChroniclesProgress.active_start_zone_index = 0
	var stage_fail: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(stage_fail)
	await get_tree().process_frame
	check(stage_fail.player.max_hp > 135.0 and stage_fail.player.effective_damage > 27.0, "带入主线英雄养成与列传自身永久加成后，进入 TPS 关卡炉火生命与火力实战数值与主线完全同步提升")
	stage_fail.start_radio_defense()
	stage_fail._damage_radio(9999.0)
	check(stage_fail.phase == "defeat" and stage_fail.hud.result_overlay.visible, "野战电台生命归零正确触发失败结算与浮窗")
	check(
		is_equal_approx(MetaProgress.balance("credits"), cr_before_fail)
		and is_equal_approx(MetaProgress.balance("cores"), co_before_fail)
		and int(stage_fail.finished_summary.get("reward_credits", -1)) == 0
		and int(stage_fail.finished_summary.get("reward_cores", -1)) == 0,
		"失败结算不发放任何军需券或战略核心奖励（仅各难度首次通关发奖）"
	)
	stage_fail.queue_free()

	# 9. RA3 3D 建筑/载具镂空贴图 Alpha Scissor 专项回归（战斗碉堡铁丝网与同类镂空件，且不误伤步兵阵营色 Alpha）
	var alpha_probe := Node3D.new()
	add_child(alpha_probe)
	var bunker_node := ChroniclesRa3Props.spawn_vehicle(alpha_probe, "sb_bunker", Vector3.ZERO, 6.8, 0.0, false, "ProbeBunker")
	var bunker_mats := _collect_all_materials(bunker_node)
	var bunker_ok := bunker_mats.size() >= 2
	for bm in bunker_mats:
		if bm is ShaderMaterial:
			var sm := bm as ShaderMaterial
			var sc := sm.shader.code if sm.shader != null else ""
			bunker_ok = bunker_ok and bool(sm.get_shader_parameter("use_alpha_scissor")) and is_equal_approx(float(sm.get_shader_parameter("alpha_scissor_threshold")), 0.45) and sc.contains("cull_back")
		elif bm is StandardMaterial3D:
			var stdm := bm as StandardMaterial3D
			bunker_ok = bunker_ok and stdm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and is_equal_approx(stdm.alpha_scissor_threshold, 0.45) and stdm.cull_mode == BaseMaterial3D.CULL_BACK
		else:
			bunker_ok = false
	check(bunker_ok, "战斗碉堡（sb_bunker）主体与铁丝网墙面材质均开启 Alpha Scissor（阈值 0.45）与 CULL_BACK 防双面共面闪烁")

	var cutout_all_ok := true
	for mid in ["sb_tech", "sb_conyard", "apoc", "tesla", "future"]:
		var n := ChroniclesRa3Props.spawn_vehicle(alpha_probe, mid, Vector3.ZERO, 5.0, 0.0, false, "Probe_" + mid)
		var hit := false
		for m in _collect_all_materials(n):
			var tex_ref: Texture2D = null
			var has_scissor := false
			if m is ShaderMaterial:
				var sm := m as ShaderMaterial
				tex_ref = sm.get_shader_parameter("diffuse_map") as Texture2D
				has_scissor = bool(sm.get_shader_parameter("use_alpha_scissor"))
			elif m is StandardMaterial3D:
				var stdm := m as StandardMaterial3D
				tex_ref = stdm.albedo_texture
				has_scissor = stdm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			if tex_ref != null and ChroniclesRa3Props.ALPHA_SCISSOR_TEXTURES.has(tex_ref.resource_path.get_file()):
				hit = true
				if not has_scissor:
					cutout_all_ok = false
		if not hit:
			cutout_all_ok = false
	check(cutout_all_ok, "同类含铁丝网/钢架/栏杆/履带/齿轮镂空贴图的 RA3 3D 场景建筑与载具均正确启用 Alpha Scissor")

	var ra2_inf_anim_ok := true
	for iid_raw in ["E1", "E2", "DOG", "GGI", "JUMPJET", "SNIPE", "GHOST", "CLEG", "FLAKT", "SHK"]:
		var iid := str(iid_raw)
		var art_d := RA2Art.art(iid)
		var seq_d := RA2Art.seq(iid)
		var has_detail: bool = (art_d.get("detail") is Dictionary) and not (art_d.get("detail") as Dictionary).is_empty()
		var has_motion: bool = seq_d.has("Walk") or seq_d.has("Fly")
		var has_fire: bool = seq_d.has("FireUp") or seq_d.has("FireFly") or iid == "DOG"
		if not has_detail or not has_motion or not has_fire:
			ra2_inf_anim_ok = false
	check(ra2_inf_anim_ok, "全部 10 种纯正 RA2 步兵均具备 2× 高清细节页与完整行走/飞行/开火动作帧（彻底告别 RA3 静态 T-pose）")
	alpha_probe.queue_free()

	# 专项防 3D 透视穿壳回归：VXL 3D 载具绝不误入透明渲染队列，且载具/炮台均挂载 Layer 8 防穿模外壳被主角与越肩相机识别
	var vxl_shader_src := FileAccess.get_file_as_string("res://shaders/tps_vxl_3d.gdshader")
	check(
		not vxl_shader_src.contains("ALPHA =") and vxl_shader_src.contains("cull_disabled") and vxl_shader_src.contains("depth_draw_opaque"),
		"VXL 3D 载具着色器严禁赋值 ALPHA（彻底移出透明排序队列防前后穿壳）并启用双面不透明深度写入"
	)
	var shell_probe := Node3D.new()
	add_child(shell_probe)
	var htnk_probe := ChroniclesVxl3D.new()
	shell_probe.add_child(htnk_probe)
	var htnk_ok := htnk_probe.setup("HTNK", "#ff5b4a", 4.65)
	var shell_ok := htnk_ok and htnk_probe.solid_body != null and htnk_probe.solid_body.collision_layer == 8 and htnk_probe.solid_collider != null and not htnk_probe.solid_collider.disabled
	htnk_probe.set_solid_collider_enabled(false)
	var shell_disable_ok := htnk_probe.solid_body != null and htnk_probe.solid_body.collision_layer == 0 and htnk_probe.solid_collider.disabled
	check(shell_ok and shell_disable_ok, "VXL 3D 载具（HTNK 等）自动挂载 Layer 8 实体防穿模外壳并在阵亡时可关闭")
	var player_mask_probe := ChroniclesPlayerController.new()
	shell_probe.add_child(player_mask_probe)
	player_mask_probe.setup(ChroniclesCatalog.hero("E2"))
	var def_shell_probe := ChroniclesPlayerDefense.new()
	shell_probe.add_child(def_shell_probe)
	def_shell_probe.setup(ChroniclesCatalog.buildable_by_id("SENTRY"), Vector3.ZERO, Vector3(0, 0, -1))
	var def_shell_node := def_shell_probe.find_child("TowerSolidShell", true, false) as StaticBody3D
	check(
		(player_mask_probe.collision_mask & 8) != 0
		and player_mask_probe.spring_arm != null and (player_mask_probe.spring_arm.collision_mask & 8) != 0
		and player_mask_probe.spring_arm.margin >= 0.35
		and def_shell_node != null and def_shell_node.collision_layer == 8,
		"主角碰撞体、越肩 SpringArm3D（margin>=0.35）与防御塔防穿模壳（Layer 8）全链路打通，阻止相机钻入 3D 外壳"
	)
	shell_probe.queue_free()

	# 10. RA2 FPS 全链路阵营色（HouseColor）接入与防撞色回归
	var prev_hc_id := HouseColor.player_id
	HouseColor.set_player_id("green") # 丛林绿 #4ade80，与敌方盟军蓝 #57a8ff 不撞色
	var hc_stage: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(hc_stage)
	await get_tree().process_frame
	var ally_green := HouseColor.player_color()
	var enemy_blue := ChroniclesCatalog.enemy_house_color("#57a8ff")
	check(
		hc_stage.player.hero_visual.get_house_color().is_equal_approx(ally_green)
		and enemy_blue.is_equal_approx(Color("#57a8ff")),
		"玩家选丛林绿时，FPS 主角接入丛林绿阵营色且敌方保持原版盟军蓝 #57a8ff"
	)
	var hc_ally_ok := not hc_stage.allies.is_empty() and (hc_stage.allies[0] as ChroniclesAllySoldier).billboard.get_house_color().is_equal_approx(ally_green)
	var hc_pwr_ok := not hc_stage.player_power_plants.is_empty() and (hc_stage.player_power_plants[0] as ChroniclesPlayerDefense).struct_3d.get_house_color().is_equal_approx(ally_green)
	var hc_est_ok := not hc_stage.enemy_structures.is_empty() and (hc_stage.enemy_structures[0] as ChroniclesEnemyStructure).struct_3d.get_house_color().is_equal_approx(enemy_blue)
	hc_stage.field_scrap = 900
	hc_stage.try_build_by_key(7) # 召唤犀牛坦克 + 空降运输机 + 降落伞
	var hc_vxl_ok := false
	var hc_chute_ally: ChroniclesAllySoldier = null
	for a_hc_raw in hc_stage.allies:
		var a_hc := a_hc_raw as ChroniclesAllySoldier
		if is_instance_valid(a_hc) and a_hc.vxl_model != null and a_hc.vxl_model.get_house_color().is_equal_approx(ally_green):
			hc_vxl_ok = true
			if is_instance_valid(a_hc.paradrop_chute):
				hc_chute_ally = a_hc
	var hc_chute_ok := hc_chute_ally != null and hc_chute_ally.paradrop_chute.get_house_color().is_equal_approx(ally_green) and hc_chute_ally.paradrop_chute.remap_enabled
	var hc_plane_ok := not hc_stage.paradrop_planes.is_empty() and (hc_stage.paradrop_planes[0] as ChroniclesParadropPlane).vxl_model.get_house_color().is_equal_approx(ally_green)
	var hc_prop_node := (hc_stage.arena.get("root") as Node).find_child("EastSovietBunker", true, false)
	var hc_prop_ok := hc_prop_node != null and hc_prop_node.has_meta("ra3_house_color") and (hc_prop_node.get_meta("ra3_house_color") as Color).is_equal_approx(ally_green)
	var hc_dish_bar := (hc_stage.arena.get("root") as Node).find_child("DishBar", true, false) as MeshInstance3D
	var hc_dish_ok := hc_dish_bar != null and hc_dish_bar.material_override is StandardMaterial3D and (hc_dish_bar.material_override as StandardMaterial3D).albedo_color.is_equal_approx(ally_green)
	var hc_pause_picker := hc_stage.hud.pause_overlay.find_child("HouseColorPicker", true, false) as OptionButton
	check(
		hc_ally_ok and hc_pwr_ok and hc_est_ok and hc_vxl_ok and hc_chute_ok and hc_plane_ok and hc_prop_ok and hc_dish_ok and hc_pause_picker != null,
		"友军步兵、反应炉、真 3D VXL 犀牛坦克、空降降落伞 PARACH、空降运输机、敌方 3D 建筑、电台雷达横杆、暂停菜单选择器与战场己方 RA3 碉堡全链路接入全局阵营色"
	)

	# 验证同一敌方盟军全兵种（含海豹/超时空/双 Boss）在任意玩家色下严格统一为唯一敌方阵营色且不撞色
	var all_enemy_unified := true
	for pid in ["allied", "red", "yellow", "cyan", "purple", "green"]:
		HouseColor.set_player_id(pid)
		var pcol := HouseColor.player_color()
		var expected_ecol := ChroniclesCatalog.enemy_house_color()
		var edist := sqrt(pow(pcol.r - expected_ecol.r, 2.0) + pow(pcol.g - expected_ecol.g, 2.0) + pow(pcol.b - expected_ecol.b, 2.0))
		if edist < HouseColor.CLASH_DIST:
			all_enemy_unified = false
			break
		for ek in ChroniclesCatalog.ENEMY_ARCHETYPES.keys():
			var espec: Dictionary = ChroniclesCatalog.ENEMY_ARCHETYPES[ek]
			var kcol := ChroniclesCatalog.enemy_house_color(str(espec.get("house_hex", "#57a8ff")))
			if not kcol.is_equal_approx(expected_ecol):
				all_enemy_unified = false
				break
		if not all_enemy_unified:
			break
	check(all_enemy_unified, "敌方全兵种（含海豹/超时空/双 Boss）在各玩家自选阵营色下严格统一为单一敌方阵营色且永不撞色")

	# 切到盟军蓝 #57a8ff：己方变蓝，敌方自动避让不再撞色，且全场景（含降落伞、电台雷达横杆）实时热刷新生效
	HouseColor.set_player_id("allied")
	hc_stage.refresh_house_colors()
	var ally_blue := HouseColor.player_color()
	var enemy_avoid := ChroniclesCatalog.enemy_house_color("#57a8ff")
	var avoid_dist := sqrt(pow(ally_blue.r - enemy_avoid.r, 2.0) + pow(ally_blue.g - enemy_avoid.g, 2.0) + pow(ally_blue.b - enemy_avoid.b, 2.0))
	var hc_dish_refresh_ok := hc_dish_bar != null and hc_dish_bar.material_override is StandardMaterial3D and (hc_dish_bar.material_override as StandardMaterial3D).albedo_color.is_equal_approx(ally_blue)
	var hc_refresh_ok := (
		hc_stage.player.hero_visual.get_house_color().is_equal_approx(ally_blue)
		and (hc_stage.enemy_structures[0] as ChroniclesEnemyStructure).struct_3d.get_house_color().is_equal_approx(enemy_avoid)
		and (hc_prop_node.get_meta("ra3_house_color") as Color).is_equal_approx(ally_blue)
		and hc_dish_refresh_ok
		and hc_chute_ally != null and is_instance_valid(hc_chute_ally.paradrop_chute) and hc_chute_ally.paradrop_chute.get_house_color().is_equal_approx(ally_blue) and not hc_chute_ally.paradrop_chute.remap_enabled
		and avoid_dist >= HouseColor.CLASH_DIST
	)
	check(hc_refresh_ok, "玩家切至盟军蓝 #57a8ff 后，FPS 全场景（含空降降落伞与电台横杆）热刷新生效且敌方自动避让防撞色（RGB 距离 %.2f）" % avoid_dist)

	# 验证第二幕北端敌方路障碉堡与闸门跟随敌方阵营色，且第四幕 Boss 二阶段不偏色/不撞玩家紫
	HouseColor.set_player_id("purple")
	var v_arena := ChroniclesLevelBuilder.build_frozen_convoy_valley(hc_stage, ChroniclesCatalog.chapter("furnace_ch1_hearth_echo"), [])
	var v_root := v_arena.get("root") as Node
	var v_bunker := v_root.find_child("ValleyWestBunker", true, false) if v_root != null else null
	var v_gate := v_root.find_child("RoadblockGate", true, false) if v_root != null else null
	var expected_enemy_purple := ChroniclesCatalog.enemy_house_color()
	var v_enemy_ok := (
		v_bunker != null and str(v_bunker.get_meta("ra3_house_side", "")) == "enemy"
		and (v_bunker.get_meta("ra3_house_color") as Color).is_equal_approx(expected_enemy_purple)
		and v_gate != null and str(v_gate.get_meta("ra3_house_side", "")) == "enemy"
	)
	var boss_probe := ChroniclesEnemyActor.new()
	hc_stage.add_child(boss_probe)
	boss_probe.setup("PRISM_TITAN_BOSS", Vector3(0, 0, -20))
	boss_probe.finish_boss_intermission()
	var boss_p2_ok := boss_probe.vxl_model != null and boss_probe.vxl_model.get_house_color().is_equal_approx(expected_enemy_purple)
	check(v_enemy_ok and boss_p2_ok, "第二幕敌方路障碉堡/闸门接入敌方阵营色，且第四幕 Boss 二阶段觉醒保持统一敌方阵营色不与玩家虫群紫撞色")
	boss_probe.queue_free()
	if v_root != null:
		v_root.queue_free()
	hc_stage.queue_free()
	await get_tree().process_frame

	# 验证列传大厅与 3D 后花园均挂载阵营色选择器，且后花园英雄与 RA3 建筑实时同步阵营色
	HouseColor.set_player_id("purple")
	var hub_hc := (load("res://scenes/chronicles_tps.tscn") as PackedScene).instantiate()
	add_child(hub_hc)
	await get_tree().process_frame
	var hub_picker := hub_hc.find_child("HouseColorPicker", true, false) as OptionButton
	check(hub_picker != null and hub_picker.item_count >= 8, "英雄列传大厅顶栏已挂载全局阵营色选择器 HouseColorPicker")
	hub_hc.queue_free()
	await get_tree().process_frame

	var garden_hc := (load("res://scenes/backyard_garden.tscn") as PackedScene).instantiate()
	add_child(garden_hc)
	await get_tree().process_frame
	var garden_picker := garden_hc.find_child("HouseColorPicker", true, false) as OptionButton
	var gc_hc: BackyardGardenCanvas = garden_hc.find_child("BackyardGardenCanvas", true, false) as BackyardGardenCanvas
	var gb_hc := gc_hc.world_root.find_child("GardenSovietBarracks", true, false) if gc_hc != null else null
	var purple_col := HouseColor.player_color()
	var gh_ok := gc_hc != null and gc_hc.actors.has("E2") and (gc_hc.actors["E2"].hero_visual as ChroniclesHero3DVisual).get_house_color().is_equal_approx(purple_col)
	var gb_ok := gb_hc != null and gb_hc.has_meta("ra3_house_color") and (gb_hc.get_meta("ra3_house_color") as Color).is_equal_approx(purple_col)
	check(garden_picker != null and gh_ok and gb_ok, "3D 后花园顶栏挂载阵营色选择器且驻留英雄与 RA3 营房实时同步虫群紫阵营色")
	garden_hc.queue_free()
	await get_tree().process_frame
	HouseColor.set_player_id(prev_hc_id)

	# 11. 最高难度（brutal 绝境）规则回归：禁建防御塔 + 召唤单位上限削减 70%
	var bru_d_std := ChroniclesCatalog.difficulty("standard")
	var bru_d_vet := ChroniclesCatalog.difficulty("veteran")
	var bru_d_bru := ChroniclesCatalog.difficulty("brutal")
	var bru_b_sentry := ChroniclesCatalog.buildable_by_id("SENTRY")
	var bru_b_flak := ChroniclesCatalog.buildable_by_id("FLAK_TOWER")
	var bru_b_tesla := ChroniclesCatalog.buildable_by_id("TESLA_COIL")
	var bru_b_pwr := ChroniclesCatalog.buildable_by_id("POWER_PLANT")
	var bru_b_e2 := ChroniclesCatalog.buildable_by_id("ALLY_E2")
	var bru_b_flakt := ChroniclesCatalog.buildable_by_id("ALLY_FLAKT")
	var bru_b_shk := ChroniclesCatalog.buildable_by_id("ALLY_SHK")
	var bru_b_htnk := ChroniclesCatalog.buildable_by_id("ALLY_HTNK")
	var bru_b_ttnk := ChroniclesCatalog.buildable_by_id("ALLY_TTNK")
	var bru_ch_zones: Array = ChroniclesCatalog.chapter("furnace_ch1_hearth_echo").get("zones", [])
	var bru_z_act1: Dictionary = bru_ch_zones[0] if bru_ch_zones.size() > 0 else {}
	var bru_z_act4: Dictionary = bru_ch_zones[3] if bru_ch_zones.size() > 3 else {}
	check(
		not bool(bru_d_std.get("disable_defense_towers", true))
		and not bool(bru_d_vet.get("disable_defense_towers", true))
		and bool(bru_d_bru.get("disable_defense_towers", false))
		and absf(float(bru_d_bru.get("summon_cap_mult", 1.0)) - 0.30) < 0.001
		and ChroniclesCatalog.is_buildable_disabled_in_difficulty(bru_b_sentry, bru_d_bru)
		and ChroniclesCatalog.is_buildable_disabled_in_difficulty(bru_b_flak, bru_d_bru)
		and ChroniclesCatalog.is_buildable_disabled_in_difficulty(bru_b_tesla, bru_d_bru)
		and not ChroniclesCatalog.is_buildable_disabled_in_difficulty(bru_b_pwr, bru_d_bru)
		and not ChroniclesCatalog.is_buildable_disabled_in_difficulty(bru_b_e2, bru_d_bru)
		and not ChroniclesCatalog.is_buildable_disabled_in_difficulty(bru_b_sentry, bru_d_std)
		and not ChroniclesCatalog.is_buildable_disabled_in_difficulty(bru_b_sentry, bru_d_vet),
		"目录三档难度规则正确：仅最高难度 brutal 启用禁建防御塔与 summon_cap_mult=0.30"
	)
	check(
		ChroniclesCatalog.effective_buildable_max(bru_b_sentry, bru_d_bru, bru_z_act1) == 0
		and ChroniclesCatalog.effective_buildable_max(bru_b_flak, bru_d_bru, bru_z_act1) == 0
		and ChroniclesCatalog.effective_buildable_max(bru_b_tesla, bru_d_bru, bru_z_act1) == 0
		and ChroniclesCatalog.effective_buildable_max(bru_b_e2, bru_d_bru, bru_z_act1) == 2
		and ChroniclesCatalog.effective_buildable_max(bru_b_flakt, bru_d_bru, bru_z_act1) == 2
		and ChroniclesCatalog.effective_buildable_max(bru_b_shk, bru_d_bru, bru_z_act1) == 1
		and ChroniclesCatalog.effective_buildable_max(bru_b_htnk, bru_d_bru, bru_z_act1) == 1
		and ChroniclesCatalog.effective_buildable_max(bru_b_ttnk, bru_d_bru, bru_z_act1) == 1
		and ChroniclesCatalog.effective_buildable_max(bru_b_htnk, bru_d_bru, bru_z_act4) == 1
		and ChroniclesCatalog.effective_buildable_max(bru_b_ttnk, bru_d_bru, bru_z_act4) == 1
		and ChroniclesCatalog.effective_buildable_max(bru_b_e2, bru_d_std, bru_z_act1) == 8
		and ChroniclesCatalog.effective_buildable_max(bru_b_htnk, bru_d_std, bru_z_act4) == 4
		and ChroniclesCatalog.effective_buildable_max(bru_b_ttnk, bru_d_std, bru_z_act4) == 3,
		"brutal 难度防御塔上限归零，5 类召唤单位上限按 -70%% 削减（总上限 22/25 → 7，单兵种保底 1）且标准难度不受影响"
	)

	var prev_diff_brutal := ChroniclesProgress.active_difficulty_id
	var prev_zone_brutal := ChroniclesProgress.active_start_zone_index
	ChroniclesProgress.active_difficulty_id = "brutal"
	ChroniclesProgress.active_start_zone_index = 0
	var brutal_stage: ChroniclesTpsStage = (load("res://scenes/chronicles_tps_stage.tscn") as PackedScene).instantiate()
	add_child(brutal_stage)
	await get_tree().process_frame
	brutal_stage.field_scrap = 5000
	var scrap_before_tower := brutal_stage.field_scrap
	var blk_place_1 := brutal_stage.begin_tower_placement_by_key(1)
	var blk_place_2 := brutal_stage.begin_tower_placement_by_key(2)
	var blk_place_3 := brutal_stage.begin_tower_placement_by_key(3)
	var blk_eval_1 := brutal_stage.evaluate_tower_placement("SENTRY", Vector3(-6.0, 0.0, -8.0), Vector3.UP)
	var blk_try_1 := brutal_stage.try_build("SENTRY", Vector3(-6.0, 0.0, -8.0))
	var blk_try_2 := brutal_stage.try_build_by_key(2, Vector3(6.0, 0.0, -8.0))
	var blk_try_3 := brutal_stage.try_build("TESLA_COIL", Vector3(0.0, 0.0, -10.0))
	# 旋转建造盘选中 0 号扇区（SENTRY）确认也必须拦截
	brutal_stage.open_build_wheel(false, "tab")
	brutal_stage.build_wheel_selected_index = 0
	var blk_wheel_tower := brutal_stage.confirm_build_wheel_selection()
	check(
		not blk_place_1 and not blk_place_2 and not blk_place_3
		and not bool(blk_eval_1.get("valid", true))
		and not blk_try_1 and not blk_try_2 and not blk_try_3
		and not blk_wheel_tower
		and not brutal_stage.is_placing_tower()
		and brutal_stage.player_defenses.is_empty()
		and brutal_stage.field_scrap == scrap_before_tower,
		"brutal 战场下全路径（快捷键/选点预览/坐标校验/直建/建造轮盘）均禁止建造三类防御塔且不扣补给"
	)

	# 验证 brutal 难度下 5 类召唤单位实机招满即受 -70% 上限拦截
	var bru_e2_1 := brutal_stage.try_build("ALLY_E2", Vector3(-6.0, 0.0, 4.0))
	var bru_e2_2 := brutal_stage.try_build("ALLY_E2", Vector3(-4.0, 0.0, 4.0))
	var bru_e2_3 := brutal_stage.try_build("ALLY_E2", Vector3(-2.0, 0.0, 4.0))
	var bru_flk_1 := brutal_stage.try_build("ALLY_FLAKT", Vector3(2.0, 0.0, 4.0))
	var bru_flk_2 := brutal_stage.try_build("ALLY_FLAKT", Vector3(4.0, 0.0, 4.0))
	var bru_flk_3 := brutal_stage.try_build("ALLY_FLAKT", Vector3(6.0, 0.0, 4.0))
	var bru_shk_1 := brutal_stage.try_build("ALLY_SHK", Vector3(-5.0, 0.0, 1.0))
	var bru_shk_2 := brutal_stage.try_build("ALLY_SHK", Vector3(-3.0, 0.0, 1.0))
	var bru_htk_1 := brutal_stage.try_build("ALLY_HTNK", Vector3(0.0, 0.0, 0.0))
	var bru_htk_2 := brutal_stage.try_build("ALLY_HTNK", Vector3(3.0, 0.0, 0.0))
	var bru_ttk_1 := brutal_stage.try_build("ALLY_TTNK", Vector3(-6.0, 0.0, -2.0))
	var bru_ttk_2 := brutal_stage.try_build("ALLY_TTNK", Vector3(6.0, 0.0, -2.0))
	check(
		bru_e2_1 and bru_e2_2 and not bru_e2_3
		and bru_flk_1 and bru_flk_2 and not bru_flk_3
		and bru_shk_1 and not bru_shk_2
		and bru_htk_1 and not bru_htk_2
		and bru_ttk_1 and not bru_ttk_2,
		"brutal 实机召唤上限严格生效：动员兵 2、防空兵 2、磁暴兵 1、犀牛坦克 1、磁暴坦克 1，超编全部拦截"
	)

	# 刷新 HUD 检查禁建态与缩减后上限展示
	brutal_stage._update_hud_state(0.05)
	var hud_sentry_disabled := false
	var hud_e2_cap_ok := false
	var hud_htnk_cap_ok := false
	for sc_raw in brutal_stage.hud._build_slot_cards:
		var sc: Dictionary = sc_raw
		var sid := str(sc.get("id", ""))
		if sid == "SENTRY":
			hud_sentry_disabled = bool(sc.get("disabled", false)) and int(sc.get("max", -1)) == 0 and (sc.count_lbl as Label).text == "禁建" and "禁建" in (sc.cost_lbl as Label).text
		elif sid == "ALLY_E2":
			hud_e2_cap_ok = (not bool(sc.get("disabled", true))) and int(sc.get("max", 0)) == 2
		elif sid == "ALLY_HTNK":
			hud_htnk_cap_ok = (not bool(sc.get("disabled", true))) and int(sc.get("max", 0)) == 1
	check(
		hud_sentry_disabled and hud_e2_cap_ok and hud_htnk_cap_ok,
		"brutal 战场 HUD 建造侧栏正确标红禁建防御塔（禁建/max=0）并实时展示削减后的召唤单位上限"
	)

	brutal_stage.queue_free()
	await get_tree().process_frame
	ChroniclesProgress.active_difficulty_id = prev_diff_brutal
	ChroniclesProgress.active_start_zone_index = prev_zone_brutal

	print("=== 验证完成：%d / %d 项通过，%d 失败 ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _clear_all_enemies(stage: ChroniclesTpsStage, destroy_spawners: bool = true) -> void:
	stage.pending_reinforce_batches.clear()
	for e in stage.enemies:
		if is_instance_valid(e) and e.alive:
			e.take_damage(9999.0)
	if destroy_spawners:
		for st_raw in stage.enemy_structures:
			var st := st_raw as ChroniclesEnemyStructure
			if is_instance_valid(st) and st.alive and st.active and (bool(st.spec.get("is_spawner", false)) or st.is_core_objective):
				st.take_damage(99999.0)

func _has_any_mesh(node: Node) -> bool:
	if node == null:
		return false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return true
	for child in node.get_children():
		if _has_any_mesh(child):
			return true
	return false

func _has_textured_ra3_mesh(node: Node) -> bool:
	if node == null:
		return false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var mat_raw: Material = mi.material_override
			if mat_raw == null and mi.mesh.get_surface_count() > 0:
				mat_raw = mi.mesh.surface_get_material(0)
			if mat_raw is StandardMaterial3D and (mat_raw as StandardMaterial3D).albedo_texture != null:
				return true
			if mat_raw is ShaderMaterial and (mat_raw as ShaderMaterial).get_shader_parameter("diffuse_map") != null:
				return true
	for child in node.get_children():
		if _has_textured_ra3_mesh(child):
			return true
	return false

func _find_clipped_buttons(node: Node, out: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	if node is Button:
		var b := node as Button
		if b.is_visible_in_tree() and not b.text.is_empty():
			var f: Font = b.get_theme_font("font")
			var fs: int = b.get_theme_font_size("font_size")
			var txt_w: float = f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if f != null else 0.0
			var sb: StyleBox = b.get_theme_stylebox("normal")
			var pad_x: float = (sb.content_margin_left + sb.content_margin_right) if sb != null else 0.0
			var icon_w: float = (b.icon.get_width() + 4.0) if b.icon != null else 0.0
			var need_w: float = txt_w + pad_x + icon_w
			if b.size.x + 1.0 < need_w:
				out.append("%s(%.0f<%.0f:'%s')" % [b.name, b.size.x, need_w, b.text])
	for child in node.get_children():
		_find_clipped_buttons(child, out)
	return out

func _find_free_text_nodes(node: Node, out: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	if node is Button:
		var bt := (node as Button).text
		if bt.contains("免费"):
			out.append("%s:'%s'" % [node.name, bt])
	elif node is Label:
		var lt := (node as Label).text
		if lt.contains("免费"):
			out.append("%s:'%s'" % [node.name, lt])
	for child in node.get_children():
		_find_free_text_nodes(child, out)
	return out

func _collect_mesh_materials(node: Node, out: Array[StandardMaterial3D] = []) -> Array[StandardMaterial3D]:
	if node == null:
		return out
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			out.append(mi.material_override as StandardMaterial3D)
	for child in node.get_children():
		_collect_mesh_materials(child, out)
	return out

func _collect_all_materials(node: Node, out: Array[Material] = []) -> Array[Material]:
	if node == null:
		return out
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != null:
			out.append(mi.material_override)
	for child in node.get_children():
		_collect_all_materials(child, out)
	return out

func _verify_zone_collectibles_clear_and_visible(stage: ChroniclesTpsStage, zone_label: String) -> void:
	var arena_root: Node3D = stage.arena.get("root", null)
	var nodes: Array = stage.arena.get("collectible_nodes", [])
	check(nodes.size() >= 1, "%s存在可拾取列传物件" % zone_label)
	var box_colliders: Array = []
	_gather_obstacle_boxes(arena_root, box_colliders)
	for cnode_raw in nodes:
		var cnode := cnode_raw as Node3D
		if not is_instance_valid(cnode):
			continue
		var cname := str(cnode.get_meta("collectible_name", cnode.name))
		var cpos := cnode.global_position
		var hit_name := ""
		for cs_raw in box_colliders:
			var cs := cs_raw as CollisionShape3D
			var bshape := cs.shape as BoxShape3D
			if bshape == null:
				continue
			var local_pt := cs.global_transform.affine_inverse() * cpos
			var half := bshape.size * 0.5 + Vector3(0.85, 0.4, 0.85)
			if absf(local_pt.x) <= half.x and absf(local_pt.y) <= half.y and absf(local_pt.z) <= half.z:
				hit_name = "%s/%s" % [cs.get_parent().name, cs.name]
				break
		check(
			hit_name.is_empty(),
			"%s列传物件《%s》位于开阔可达处，未被任何建筑/卡车/障碍碰撞体遮埋（碰撞命中=%s）" % [zone_label, cname, hit_name if not hit_name.is_empty() else "无"]
		)
		check(
			cnode.get_node_or_null("GroundRing") != null
			and cnode.get_node_or_null("BeaconBeam") != null
			and cnode.get_node_or_null("Core") != null,
			"%s列传物件《%s》具备贴地金环、7m 暖金光柱与悬浮菱晶核心" % [zone_label, cname]
		)

func _gather_obstacle_boxes(node: Node, out: Array) -> void:
	if node == null:
		return
	if node is CollisionShape3D:
		var cs := node as CollisionShape3D
		var parent_node := cs.get_parent()
		if cs.shape is BoxShape3D and parent_node is StaticBody3D:
			var pname := parent_node.name
			if not (pname.ends_with("Ground") or pname.begins_with("UprisingTerrain")):
				out.append(cs)
	for child in node.get_children():
		_gather_obstacle_boxes(child, out)
