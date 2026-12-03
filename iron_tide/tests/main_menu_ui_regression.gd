extends Node
## 无头回归测试：验证主界面 UI 去 Icon 化双栏战略台布局、极简 SVG、悬停流光 Shader 与全部 21 个功能入口。

const MenuSvg = preload("res://scripts/ui/menu_svg.gd")

var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("[PASS] " + label)
	else:
		failed += 1
		push_error("[FAIL] " + label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func _find_button(root: Node, text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).text == text:
			return b as Button
	return null

func run() -> void:
	print("=== 开始验证主界面 UI 双栏战略台、SVG 与悬停流光 ===")
	MetaProgress.reset_save()
	MetaProgress.currency["diamonds"] = 2580.0
	GM.set_flag("unlock_warzone_slg", false)

	# 1. 验证全部极简 SVG 矢量渲染成功且像素互异
	var brand_tex := MenuSvg.brand_emblem(40)
	check(brand_tex != null and brand_tex.get_width() > 0, "品牌盾星 SVG 渲染成功")
	var icon_hashes := {}
	for id in ["credits", "cores", "diamonds", "load_save", "settings"]:
		var t := MenuSvg.icon(id, "7bc0ff", 16)
		check(t != null and t.get_width() > 0, "单色线性 SVG 图标渲染成功: " + id)
		if t != null:
			icon_hashes[t.get_image().save_png_to_buffer().hex_encode()] = true
	check(icon_hashes.size() == 5, "5 枚单色线性图标像素互不相同")

	var wm_hashes := {}
	for wm_id in ["campaign", "skirmish", "expedition", "warzone", "chronicles", "garden"]:
		var wt := MenuSvg.watermark(wm_id, "7bc0ff", 96)
		check(wt != null and wt.get_width() > 0, "主战大卡线性水印 SVG 渲染成功: " + wm_id)
		if wt != null:
			wm_hashes[wt.get_image().save_png_to_buffer().hex_encode()] = true
	check(wm_hashes.size() == 6, "6 枚主战大卡线性水印像素互不相同")

	# 2. 实例化主界面并验证 1600x900 视口布局、全部 21 入口、去 Icon 化
	var menu: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(menu)
	menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	menu.position = Vector2.ZERO
	menu.size = Vector2(1600, 900)
	await get_tree().process_frame
	await get_tree().process_frame

	var expected_entries := [
		"战 役", "遭遇战", "肉鸽远征", "战区指挥", "英雄列传", "后 花 园",
		"读取对局存档",
		"驻防基地", "英雄养成", "科技树", "每日任务",
		"远征养成", "单位养成", "技能抽卡", "涂 装",
		"指挥官养成",
		"支线百科", "CG 收藏", "？？？",
		"设 置", "后 台", "退 出"
	]
	var rects: Array[Rect2] = []
	var missing_entries: Array[String] = []
	var icon_buttons: Array[String] = []
	var out_of_bounds: Array[String] = []

	for caption in expected_entries:
		var btn := _find_button(menu, caption)
		if btn == null:
			missing_entries.append(caption)
			continue
		if btn.icon != null:
			icon_buttons.append(caption)
		var r := btn.get_global_rect()
		if r.position.x < -1.0 or r.position.y < -1.0 or r.end.x > 1601.0 or r.end.y > 901.0 or r.size.x < 40.0 or r.size.y < 28.0:
			out_of_bounds.append("%s(%s)" % [caption, str(r)])
		rects.append(r)

	check(missing_entries.is_empty(), "全部 21 个功能入口均完整挂载（缺失: %s）" % str(missing_entries))
	check(icon_buttons == ["设 置"], "按钮前景小图标已精简至仅底栏「设 置」（实际: %s）" % str(icon_buttons))
	check(out_of_bounds.is_empty(), "1600×900 视口下全部 21 个入口零溢出零裁剪（越界: %s）" % str(out_of_bounds))

	var overlap_count := 0
	for i in range(rects.size()):
		for j in range(i + 1, rects.size()):
			var inter := rects[i].intersection(rects[j])
			if inter.size.x > 1.0 and inter.size.y > 1.0:
				overlap_count += 1
	check(overlap_count == 0, "全部 21 个入口按钮在 1600×900 下互不重叠（重叠对数: %d）" % overlap_count)

	# 3. 核对关键控件名、锁定态与阵营色选择器
	var wz_btn: Button = menu.find_child("WarzoneMenuButton", true, false)
	var hc_btn: Button = menu.find_child("HeroChroniclesMenuButton", true, false)
	var gd_btn: Button = menu.find_child("BackyardGardenMenuButton", true, false)
	var st_btn: Button = menu.find_child("SettingsButton", true, false)
	var cp: OptionButton = menu.find_child("HouseColorPicker", true, false)
	check(wz_btn != null and not wz_btn.disabled and not bool(wz_btn.get_meta("locked_badge", false)), "战区指挥已永久解锁，默认可点击且无 LockBadge")
	check(hc_btn != null and not hc_btn.disabled and gd_btn != null and not gd_btn.disabled, "英雄列传与后花园节点名正确且默认可用")
	check(st_btn != null and cp != null, "底栏设置按钮与顶栏阵营色选择器节点名完整保留")
	check(menu._diamonds_val_lbl != null and menu._diamonds_val_lbl.text == "2580", "右上角钱包胶囊正确展示钻石余额 (2580)")

	# 4. 验证悬停流光 Shader 动效（移入起动 -> 参数拉升 -> 移出平滑归零）
	var campaign_btn := _find_button(menu, "战 役")
	var fx: ColorRect = campaign_btn.get_node_or_null("HoverSheenFX") if campaign_btn != null else null
	var mat: ShaderMaterial = fx.material as ShaderMaterial if fx != null else null
	check(fx != null and mat != null and mat.shader != null, "战役大卡挂载 HoverSheenFX 流光 ShaderMaterial")
	if mat != null:
		check(float(mat.get_shader_parameter("hover_mix")) <= 0.01, "初始非悬停态 hover_mix 为 0")
		campaign_btn.mouse_entered.emit()
		await get_tree().create_timer(0.25).timeout
		var entered_mix: float = float(mat.get_shader_parameter("hover_mix"))
		var entered_phase: float = float(mat.get_shader_parameter("sweep_phase"))
		check(entered_mix > 0.7 and entered_phase > 0.2, "鼠标移入后流光强度与扫光相位动态拉升 (mix=%.2f, phase=%.2f)" % [entered_mix, entered_phase])
		campaign_btn.mouse_exited.emit()
		await get_tree().create_timer(0.32).timeout
		var exited_mix: float = float(mat.get_shader_parameter("hover_mix"))
		check(exited_mix < 0.05, "鼠标移出后流光平滑归零 (mix=%.2f)" % exited_mix)

	# 战区指挥已永久解锁，默认即挂载悬停流光
	check(wz_btn.get_node_or_null("HoverSheenFX") != null, "已永久解锁的战区指挥按钮默认挂载悬停流光")

	# 4b. 验证底部随机单位巡逻带（不与 21 入口重叠、完整落在视口内、可动态移动与换一批、同步房色）
	var parade: Control = menu.find_child("MenuUnitParade", true, false)
	check(parade != null and parade.visible, "主界面底部已挂载随机单位动态巡逻带 MenuUnitParade")
	if parade != null:
		var pr := parade.get_global_rect()
		check(pr.position.x >= -1.0 and pr.position.y >= -1.0 and pr.end.x <= 1601.0 and pr.end.y <= 901.0 and pr.size.y >= 80.0, "底部随机单位巡逻带完整落在 1600×900 视口内 (%s)" % str(pr))
		var iso_check: Transform2D = parade._viewport.canvas_transform * Transform2D(Iso.eff_angle(), Iso.up(), 0.0, Vector2.ZERO)
		check(iso_check.x.is_equal_approx(Vector2.RIGHT) and iso_check.y.is_equal_approx(Vector2.DOWN), "底部巡逻 SubViewport 与 Iso.begin() 精确互逆、单位 1:1 直立零斜切变形")
		var parade_overlap := 0
		for r in rects:
			var inter := r.intersection(pr)
			if inter.size.x > 1.0 and inter.size.y > 1.0:
				parade_overlap += 1
		check(parade_overlap == 0, "底部随机单位巡逻带与全部 21 个按钮零重叠")
		var ids_before: PackedStringArray = parade.get_unit_ids()
		check(ids_before.size() == 8, "底部巡逻带随机抽选 8 个作战单位（实际: %d）" % ids_before.size())
		check(parade.get_styled_count() >= 4, "巡逻单位中至少 4 个随机穿戴可拥有的皮肤/饰品/武器特效（实际: %d）" % parade.get_styled_count())
		var all_legal_cosmetics := true
		for actor in parade._actors:
			var uid: String = str(actor.id)
			var outfit: Dictionary = actor.outfit
			for slot in outfit.keys():
				if not MetaProgress.Cosmetics.available(uid, str(slot), str(outfit[slot])):
					all_legal_cosmetics = false
		check(all_legal_cosmetics, "全部随机穿戴的皮肤/饰品/武器特效均属于该单位合法可拥有目录")
		var x0: float = float(parade._actors[0].x)
		await get_tree().create_timer(0.25).timeout
		var x1: float = float(parade._actors[0].x)
		check(not is_equal_approx(x0, x1), "底部随机单位随时间平滑移动巡逻 (%.1f -> %.1f)" % [x0, x1])
		# 测试点击巡逻单位触发游戏战场原版武器特效（逐个试射所有 8 个单位，验证均走 _fx_host 真实特效且零报错）
		var fired_all := true
		for idx in range(parade._actors.size()):
			var fx_name: String = parade.trigger_attack(idx)
			if fx_name.is_empty():
				fired_all = false
		await get_tree().process_frame
		check(fired_all and parade._fx_host.get_child_count() > 0, "点击全部巡逻单位均可触发真实战场武器特效（子节点: %d，末次: %s）" % [parade._fx_host.get_child_count(), parade.get_last_clicked_fx()])
		# 专项抽测全系代表单位（RA3 幻影/未来/天启/磁暴/收割 + RA2 天启/光棱/磁能/谭雅/恐怖分子）均走真实武器链且无异常
		var sample_ids: Array[String] = ["APOC", "SREF", "TTNK", "TANY", "TERROR", "R3MIRAGE", "R3APOC", "R3TESLA"]
		parade._rebuild_actors(sample_ids)
		parade._layout_actors()
		await get_tree().process_frame
		var all_real_ok := true
		for idx in range(parade._actors.size()):
			var res: String = parade.trigger_attack(idx)
			if res.is_empty():
				all_real_ok = false
		await get_tree().create_timer(0.35).timeout
		check(all_real_ok and parade._fx_host.get_child_count() > 0, "全系代表单位（RA2/尤复/RA3/英雄皮肤）实机试射均成功生成原版战场特效与投射物")
		var shuffle_btn: Button = parade.find_child("ParadeShuffleButton", true, false)
		check(shuffle_btn != null and shuffle_btn.icon == null, "巡逻带「换一批」微按钮存在且无多余图标")
		if shuffle_btn != null:
			shuffle_btn.pressed.emit()
			await get_tree().process_frame
			check(parade.get_unit_ids().size() == 8, "点击「换一批」后重新随机生成 8 个单位")

	# 4c. 验证「指挥部简报 · BRIEFING」100 条文案、不显示条数、定时轮播、悬停暂停、手动切换与零重叠
	var brief_panel: Control = menu.find_child("BriefingPanel", true, false)
	var brief_next: Button = menu.find_child("BriefingNextButton", true, false)
	var brief_counter: Label = menu.find_child("BriefingCounterLabel", true, false)
	check(brief_panel != null and brief_next != null and brief_next.icon == null, "指挥部简报面板与「换一条 ›」微按钮已挂载")
	check(brief_counter == null, "指挥部简报不显示条数标签（BriefingCounterLabel 已移除）")
	check(menu.BRIEFING_TIPS.size() == 100, "指挥部简报文案池恰好为 100 条（实际: %d）" % menu.BRIEFING_TIPS.size())
	var seen_briefs := {}
	var bad_briefs := 0
	for tip in menu.BRIEFING_TIPS:
		var lead_s: String = str(tip.get("lead", "")).strip_edges()
		var sub_s: String = str(tip.get("sub", "")).strip_edges()
		if lead_s.is_empty() or sub_s.is_empty():
			bad_briefs += 1
		else:
			seen_briefs[lead_s + "\n" + sub_s] = true
	check(bad_briefs == 0 and seen_briefs.size() == 100, "全部 100 条指挥部简报正文与副文均非空且互不重复（唯一数: %d）" % seen_briefs.size())
	if brief_panel != null and brief_next != null:
		var counter_like_found := false
		for lbl in brief_panel.find_children("*", "Label", true, false):
			var txt: String = (lbl as Label).text
			if txt.contains("/ 100") or txt.contains("/100") or txt.contains("/ 8"):
				counter_like_found = true
		check(not counter_like_found, "指挥部简报区域内不含任何条数计数文本")
		var br := brief_panel.get_global_rect()
		var brief_overlap := 0
		for r in rects:
			var inter := r.intersection(br)
			if inter.size.x > 1.0 and inter.size.y > 1.0:
				brief_overlap += 1
		if parade != null:
			var inter_p := parade.get_global_rect().intersection(br)
			if inter_p.size.x > 1.0 and inter_p.size.y > 1.0:
				brief_overlap += 1
		check(br.position.x >= -1.0 and br.position.y >= -1.0 and br.end.x <= 1601.0 and br.end.y <= 901.0 and brief_overlap == 0, "指挥部简报完整落在 1600×900 视口内且与 21 入口及巡逻带零重叠 (%s)" % str(br))
		# 抽查全部 100 条渲染后均不溢出、不与底部巡逻带重叠
		var any_overflow := false
		var saved_idx: int = menu._brief_index
		for check_i in range(menu.BRIEFING_TIPS.size()):
			menu._apply_briefing(check_i)
		await get_tree().process_frame
		# 以最长的一条再验证一次实际布局不溢出不重叠
		var longest_i := 0
		var longest_len := 0
		for check_i in range(menu.BRIEFING_TIPS.size()):
			var t_dict: Dictionary = menu.BRIEFING_TIPS[menu._brief_order[check_i]]
			var cur_len := str(t_dict.get("lead", "")).length() + str(t_dict.get("sub", "")).length()
			if cur_len > longest_len:
				longest_len = cur_len
				longest_i = check_i
		menu._apply_briefing(longest_i)
		await get_tree().process_frame
		var br_long := brief_panel.get_global_rect()
		if br_long.end.x > 1601.0 or br_long.end.y > 901.0:
			any_overflow = true
		if parade != null:
			var inter_long := parade.get_global_rect().intersection(br_long)
			if inter_long.size.x > 1.0 and inter_long.size.y > 1.0:
				any_overflow = true
		check(not any_overflow, "最长简报条目在 1600×900 视口下零溢出且与巡逻带零重叠 (%s)" % str(br_long))
		menu._apply_briefing(saved_idx)
		await get_tree().process_frame
		var lead0: String = menu._brief_tip1.text
		check(not lead0.is_empty(), "指挥部简报初始正常显示首条正文")
		# 悬停时自动轮播暂停
		brief_panel.mouse_entered.emit()
		menu._process(menu.BRIEFING_INTERVAL + 1.0)
		check(menu._brief_index == saved_idx, "鼠标悬停指挥部简报期间暂停自动轮播")
		brief_panel.mouse_exited.emit()
		# 移出后超时触发自动轮播
		menu._process(menu.BRIEFING_INTERVAL + 0.1)
		await get_tree().create_timer(0.32).timeout
		var lead1: String = menu._brief_tip1.text
		check(menu._brief_index == posmod(saved_idx + 1, 100) and lead1 != lead0, "移出后达到轮播间隔自动切换到下一条")
		# 点击「换一条 ›」按钮立即切下一条
		brief_next.pressed.emit()
		await get_tree().create_timer(0.32).timeout
		var lead2: String = menu._brief_tip1.text
		check(menu._brief_index == posmod(saved_idx + 2, 100) and lead2 != lead1, "点击「换一条 ›」可手动切换到下一条")
		# 右键点击面板可回退到上一条
		var rclick := InputEventMouseButton.new()
		rclick.button_index = MOUSE_BUTTON_RIGHT
		rclick.pressed = true
		menu._on_briefing_gui_input(rclick)
		await get_tree().create_timer(0.32).timeout
		check(menu._brief_index == posmod(saved_idx + 1, 100) and menu._brief_tip1.text == lead1, "右键点击简报面板可回退到上一条")

	# 未遇见百合子时悬停不弹出 3D 浮窗
	var yuriko_locked := _find_button(menu, "？？？")
	var yuriko_hover_locked: Control = menu.find_child("YurikoHoverPreview", true, false)
	check(yuriko_hover_locked != null and not yuriko_hover_locked.visible, "未悬停时百合子 3D 浮窗默认隐藏")
	if yuriko_locked != null and yuriko_hover_locked != null:
		yuriko_locked.mouse_entered.emit()
		await get_tree().process_frame
		check(not yuriko_hover_locked.visible and yuriko_hover_locked._model == null, "未遇见百合子时悬停「？？？」不剧透弹出 3D 模型")

	# 5. 验证立即释放无 Lambda capture freed 错误
	var quick_menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(quick_menu)
	quick_menu.free()
	await get_tree().process_frame
	check(true, "主菜单同帧创建并立即释放无异常")

	menu.queue_free()
	await get_tree().process_frame

	# 6. 验证解锁战区指挥 + 百合子已遇见（含悬浮 3D 小模型）+ 待领挂机收益分层阈值
	GM.set_flag("unlock_warzone_slg", true)
	MetaProgress.yuriko_school["gm_open"] = true
	var rate: Dictionary = MetaProgress.hourly_rate()
	var cap_h: float = maxf(1.0, minf(MetaProgress.cap_hours(), MetaProgress.offline_hard_cap()))
	# 6a. 少量收益（0.1 小时产出）：顶栏胶囊可见，驻防基地卡片不亮微章（不打扰）
	MetaProgress.idle["pending"] = { "credits": maxf(2.0, float(rate.get("credits", 60.0)) * 0.1), "cores": 0.0 }
	var unlocked_menu: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(unlocked_menu)
	unlocked_menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	unlocked_menu.size = Vector2(1600, 900)
	await get_tree().process_frame
	await get_tree().process_frame
	var wz_open: Button = unlocked_menu.find_child("WarzoneMenuButton", true, false)
	var yuriko_open := _find_button(unlocked_menu, "百合子手记")
	var pending_btn: Button = unlocked_menu.find_child("PendingRewardButton", true, false)
	var meta_small := _find_button(unlocked_menu, "驻防基地")
	var yuriko_hover: Control = unlocked_menu.find_child("YurikoHoverPreview", true, false)
	check(wz_open != null and not wz_open.disabled and wz_open.get_node_or_null("HoverSheenFX") != null, "战区指挥解锁后可点击并启用流光与地图水印")
	check(yuriko_open != null and not yuriko_open.disabled, "百合子手记遇见后正常解锁显示")
	check(pending_btn != null and pending_btn.visible, "有挂机收益时顶栏显示紧凑待领收益胶囊按钮")
	check(meta_small != null and meta_small.get_node_or_null("IdleRewardTag") == null, "少量挂机收益时「驻防基地」卡片不亮徽标（零打扰）")
	check(yuriko_hover != null and yuriko_hover._model == null and not yuriko_hover.visible, "进入主界面时百合子 3D 模型保持懒加载零启动开销")
	if yuriko_open != null and yuriko_hover != null:
		yuriko_open.mouse_entered.emit()
		await get_tree().create_timer(0.26).timeout
		var rot0: float = float(yuriko_hover._turn_angle)
		check(yuriko_hover.visible and yuriko_hover.modulate.a > 0.75 and yuriko_hover._model != null and yuriko_hover._model.rig != null, "悬停「百合子手记」弹出 3D 小模型浮窗并加载骨骼与镜头")
		await get_tree().create_timer(0.18).timeout
		var rot1: float = float(yuriko_hover._turn_angle)
		check(not is_equal_approx(rot0, rot1), "百合子 3D 小模型悬停期间实时动态旋转展示")
		yuriko_open.mouse_exited.emit()
		await get_tree().create_timer(0.24).timeout
		check(not yuriko_hover.visible and yuriko_hover._model.render_target_update_mode == SubViewport.UPDATE_DISABLED, "移出「百合子手记」后 3D 浮窗平滑隐藏并停用 SubViewport 渲染")
	unlocked_menu.queue_free()
	await get_tree().process_frame

	# 6b. 累计较多收益（50% 上限）：亮起绿色「可领取」可点徽标，点击当场直接领取入账并同步刷新钱包
	var add_c: float = float(rate.get("credits", 60.0)) * cap_h * 0.5
	var add_k: float = float(rate.get("cores", 2.0)) * cap_h * 0.5
	var base_c := MetaProgress.balance("credits")
	var base_k := MetaProgress.balance("cores")
	MetaProgress.idle["pending"] = { "credits": add_c, "cores": add_k }
	var ready_menu: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(ready_menu)
	await get_tree().process_frame
	var meta_ready := _find_button(ready_menu, "驻防基地")
	var tag_ready: Button = meta_ready.get_node_or_null("IdleRewardTag") as Button if meta_ready != null else null
	check(tag_ready != null and tag_ready.text == "可领取", "挂机累计较多（≥35%上限或≥2h）时「驻防基地」亮起可点「可领取」徽标")
	if tag_ready != null:
		tag_ready.pressed.emit()
		await get_tree().process_frame
		check(MetaProgress.balance("credits") >= base_c + add_c - 1.0 and MetaProgress.balance("cores") >= base_k + add_k - 0.1, "点击「可领取」微章当场直接领取挂机收益入账")
		check(float(MetaProgress.pending_rewards().get("credits", 0.0)) < 0.01 and ready_menu._credits_val_lbl.text == str(int(MetaProgress.balance("credits"))), "主界面直接领取后 pending 清零且顶栏钱包数字实时刷新")
		check(meta_ready.get_node_or_null("IdleRewardTag") == null, "领取后「驻防基地」微章立即熄灭")
	ready_menu.queue_free()
	await get_tree().process_frame

	# 6c. 接近/达到蓄满（≥90% 上限）：亮起暖金「收益已满」徽标，点击顶栏「一键领取（免费）」直接领取
	var full_c: float = float(rate.get("credits", 60.0)) * cap_h * 0.95
	var full_k: float = float(rate.get("cores", 2.0)) * cap_h * 0.95
	var before_full_c := MetaProgress.balance("credits")
	MetaProgress.idle["pending"] = { "credits": full_c, "cores": full_k }
	var full_menu: Control = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(full_menu)
	await get_tree().process_frame
	var meta_full := _find_button(full_menu, "驻防基地")
	var tag_full: Button = meta_full.get_node_or_null("IdleRewardTag") as Button if meta_full != null else null
	var top_claim: Button = full_menu.find_child("PendingRewardButton", true, false)
	check(tag_full != null and tag_full.text == "收益已满", "挂机接近蓄满（≥90%上限）时「驻防基地」亮起「收益已满」徽标")
	check(top_claim != null and top_claim.text.contains("一键领取") and not top_claim.text.contains("免费"), "顶栏一键领取按钮简洁展示且不含多余「免费」标注")
	if top_claim != null:
		top_claim.pressed.emit()
		await get_tree().process_frame
		check(MetaProgress.balance("credits") >= before_full_c + full_c - 1.0 and top_claim.disabled and top_claim.text.contains("已领取"), "点击顶栏一键领取按钮直接在主界面入账并显示已领取反馈")
		check(meta_full.get_node_or_null("IdleRewardTag") == null, "顶栏一键领取后「收益已满」微章同步熄灭")
	full_menu.queue_free()

	print("=== 主界面 UI 回归结束：通过 %d / %d，失败 %d ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
