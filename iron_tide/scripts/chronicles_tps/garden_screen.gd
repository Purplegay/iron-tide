extends Control
## 「3D 后花园」现代全屏沉浸式界面（Full-bleed 3D Stage + Floating Glass HUD）：
##   - 底层 100% 全屏 3D 立体场景舞台（彻底告别多层套娃粗边框挤压）
##   - 顶部单行悬浮玻璃胶囊：导航 / 场景名 / 钱包 / 挂机收益一键免费领取 / 右侧抽屉收起开关
##   - 底部居中悬浮 5 场景切换 Dock + 轻量镜头视角药丸
##   - 右侧可收起悬浮玻璃抽屉（严格禁止横向滚动与文字裁切，全文本自动换行零溢出）

const CostIcon = preload("res://scripts/ui/resource_cost_icon.gd")

var canvas: BackyardGardenCanvas
var title_lbl: Label
var sub_lbl: Label
var view_kitchen_btn: Button
var view_yard_btn: Button
var view_apron_btn: Button
var wallet_row: HBoxContainer
var rate_row: HBoxContainer
var scene_bar: HBoxContainer
var claim_btn: Button
var drawer_toggle_btn: Button
var right_drawer: PanelContainer
var sidebar_box: VBoxContainer
var toast_panel: PanelContainer
var status_lbl: Label

var preview_locked_scene_id: String = ""
var drawer_open: bool = true
var rules_expanded: bool = false

func _ready() -> void:
	Music.set_context("menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh_all()

func _make_glass(bg_col: Color, border_col: Color, radius: int = 10, pad_h: int = 12, pad_v: int = 8) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	p.add_theme_stylebox_override("panel", sb)
	return p

func _make_pill_btn(txt: String, fsize: int = 12, accent: Color = Color(0.55, 0.72, 0.85, 0.55)) -> Button:
	var b := UiKit.make_button(txt, fsize)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.11, 0.16, 0.86)
	normal.border_color = accent
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(7)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.14, 0.19, 0.27, 0.94)
	hover.border_color = Color(0.95, 0.78, 0.34, 0.92)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.06, 0.08, 0.11, 0.55)
	disabled.border_color = Color(0.32, 0.36, 0.42, 0.35)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", disabled)
	return b

func _build_ui() -> void:
	# 1. 底层 100% 全屏 3D 立体舞台（占满整个视口，零外框裁剪）
	canvas = BackyardGardenCanvas.new()
	canvas.name = "BackyardGardenCanvas"
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.resident_selected.connect(func(hid: String):
		if not hid.is_empty():
			drawer_open = true
			if right_drawer != null:
				right_drawer.visible = true
		_refresh_sidebar()
	)
	canvas.behavior_updated.connect(func(_id: String, _lbl: String, _line: String): _refresh_sidebar())
	canvas.scene_changed.connect(func(_sid: String): _refresh_scene_header())
	add_child(canvas)

	# 2. 顶部单行悬浮玻璃 HUD（上距 12px，左右距 14px，绝不压出屏幕）
	var top_bar := HBoxContainer.new()
	top_bar.name = "GardenTopFloatingBar"
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_left = 14
	top_bar.offset_right = -14
	top_bar.offset_top = 12
	top_bar.offset_bottom = 60
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bar)

	# 2A. 左上导航 + 当前场景名胶囊
	var nav_glass := _make_glass(Color(0.04, 0.06, 0.10, 0.80), Color(0.84, 0.66, 0.30, 0.65), 10, 10, 6)
	top_bar.add_child(nav_glass)
	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 8)
	nav_glass.add_child(nav_row)

	var back_btn := _make_pill_btn("← 主菜单", 13)
	back_btn.name = "GardenBackButton"
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	nav_row.add_child(back_btn)

	var hub_btn := _make_pill_btn("英雄列传", 13)
	hub_btn.name = "GardenToChroniclesButton"
	hub_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/chronicles_tps.tscn"))
	nav_row.add_child(hub_btn)

	var color_picker := HouseColor.menu_picker()
	color_picker.custom_minimum_size = Vector2(180, 30)
	color_picker.item_selected.connect(func(_idx: int):
		if canvas != null and canvas.has_method("refresh_house_color"):
			canvas.refresh_house_color()
	)
	nav_row.add_child(color_picker)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	nav_row.add_child(title_box)
	title_lbl = UiKit.make_label("阳光后花园", 16, UiKit.COL_GOLD)
	title_box.add_child(title_lbl)
	sub_lbl = UiKit.make_label("48m 庄园 · 小厨房 · 坦克演武坪", 11, UiKit.COL_DIM)
	title_box.add_child(sub_lbl)

	# 中间透明撑开（保持中央 3D 天空通透无遮挡）
	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_spacer)

	# 2B. 右上挂机产出 + 一键免费领取胶囊
	var income_glass := _make_glass(Color(0.05, 0.09, 0.07, 0.82), Color(0.46, 0.78, 0.44, 0.72), 10, 10, 6)
	top_bar.add_child(income_glass)
	var inc_row := HBoxContainer.new()
	inc_row.add_theme_constant_override("separation", 10)
	income_glass.add_child(inc_row)

	rate_row = HBoxContainer.new()
	rate_row.add_theme_constant_override("separation", 8)
	inc_row.add_child(rate_row)

	claim_btn = _make_pill_btn("领收益", 12, Color(0.46, 0.84, 0.48, 0.85))
	claim_btn.name = "GardenClaimIdleButton"
	claim_btn.add_theme_color_override("font_color", Color(0.84, 1.0, 0.84))
	claim_btn.pressed.connect(_on_claim_idle)
	inc_row.add_child(claim_btn)

	# 2C. 右上资源钱包 + 右侧抽屉收起/展开开关
	var wallet_glass := _make_glass(Color(0.04, 0.06, 0.10, 0.80), Color(0.46, 0.68, 0.84, 0.55), 10, 10, 6)
	top_bar.add_child(wallet_glass)
	var wr_outer := HBoxContainer.new()
	wr_outer.add_theme_constant_override("separation", 10)
	wallet_glass.add_child(wr_outer)

	wallet_row = HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 10)
	wr_outer.add_child(wallet_row)

	drawer_toggle_btn = _make_pill_btn("收起面板", 12, Color(0.90, 0.72, 0.34, 0.75))
	drawer_toggle_btn.name = "GardenDrawerToggleButton"
	drawer_toggle_btn.pressed.connect(func():
		drawer_open = not drawer_open
		right_drawer.visible = drawer_open
		drawer_toggle_btn.text = "收起面板" if drawer_open else "展开管理"
	)
	wr_outer.add_child(drawer_toggle_btn)

	# 3. 左上轻量快捷镜头药丸（紧贴导航胶囊下方，不占顶栏宽度、点击即切机位）
	var cam_glass := _make_glass(Color(0.04, 0.06, 0.10, 0.72), Color(0.55, 0.65, 0.75, 0.42), 8, 8, 5)
	cam_glass.name = "GardenCameraPresetBar"
	cam_glass.anchor_left = 0.0
	cam_glass.anchor_top = 0.0
	cam_glass.offset_left = 14
	cam_glass.offset_top = 68
	add_child(cam_glass)

	var cam_row := HBoxContainer.new()
	cam_row.add_theme_constant_override("separation", 6)
	cam_glass.add_child(cam_row)
	cam_row.add_child(UiKit.make_label("视角", 11, UiKit.COL_DIM))

	view_kitchen_btn = _make_pill_btn("小厨房", 11)
	view_kitchen_btn.name = "GardenViewKitchenButton"
	view_kitchen_btn.pressed.connect(func(): canvas.focus_preset("kitchen"))
	cam_row.add_child(view_kitchen_btn)

	view_yard_btn = _make_pill_btn("篝火", 11)
	view_yard_btn.name = "GardenViewCourtyardButton"
	view_yard_btn.pressed.connect(func(): canvas.focus_preset("courtyard"))
	cam_row.add_child(view_yard_btn)

	view_apron_btn = _make_pill_btn("坦克坪", 11)
	view_apron_btn.name = "GardenViewApronButton"
	view_apron_btn.pressed.connect(func(): canvas.focus_preset("tank_apron"))
	cam_row.add_child(view_apron_btn)

	var view_all := _make_pill_btn("全览", 11)
	view_all.name = "GardenViewOverviewButton"
	view_all.pressed.connect(func(): canvas.focus_preset("overview"))
	cam_row.add_child(view_all)

	# 4. 右侧可收起悬浮玻璃抽屉（严格禁用横向滚动、内部全换行防任何文字裁切）
	right_drawer = _make_glass(Color(0.05, 0.07, 0.11, 0.86), Color(0.84, 0.66, 0.30, 0.72), 12, 12, 12)
	right_drawer.name = "GardenRightDrawer"
	right_drawer.anchor_left = 1.0
	right_drawer.anchor_right = 1.0
	right_drawer.anchor_top = 0.0
	right_drawer.anchor_bottom = 1.0
	right_drawer.offset_left = -348
	right_drawer.offset_right = -14
	right_drawer.offset_top = 68
	right_drawer.offset_bottom = -82
	add_child(right_drawer)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_drawer.add_child(scroll)

	sidebar_box = VBoxContainer.new()
	sidebar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar_box.add_theme_constant_override("separation", 10)
	scroll.add_child(sidebar_box)

	# 5. 底部悬浮 5 大 3D 场景切换 Dock + 轻量提示胶囊（绝不溢出底边）
	var bottom_vb := VBoxContainer.new()
	bottom_vb.name = "GardenBottomDock"
	bottom_vb.anchor_left = 0.0
	bottom_vb.anchor_right = 1.0
	bottom_vb.anchor_top = 1.0
	bottom_vb.anchor_bottom = 1.0
	bottom_vb.offset_left = 14
	bottom_vb.offset_right = -14
	bottom_vb.offset_top = -74
	bottom_vb.offset_bottom = -10
	bottom_vb.add_theme_constant_override("separation", 5)
	bottom_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom_vb)

	toast_panel = _make_glass(Color(0.04, 0.06, 0.10, 0.74), Color(0.55, 0.68, 0.78, 0.35), 7, 10, 3)
	toast_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom_vb.add_child(toast_panel)
	status_lbl = UiKit.make_label("拖拽 360° 旋转 · 滚轮缩放 · 点击角色近景特写", 11, Color(0.84, 0.90, 0.96))
	toast_panel.add_child(status_lbl)

	var dock_glass := _make_glass(Color(0.04, 0.07, 0.11, 0.86), Color(0.46, 0.74, 0.90, 0.68), 10, 10, 6)
	dock_glass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_vb.add_child(dock_glass)

	scene_bar = HBoxContainer.new()
	scene_bar.name = "SceneSwitchBar"
	scene_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene_bar.add_theme_constant_override("separation", 8)
	dock_glass.add_child(scene_bar)

func _on_claim_idle() -> void:
	var earned := MetaProgress.claim_idle()
	status_lbl.text = "已领取挂机收益：军需券 +%d · 战略核心 +%d" % [int(earned.get("credits", 0)), int(earned.get("cores", 0))]
	_refresh_all()

func _on_scene_tab_pressed(scene_id: String) -> void:
	if ChroniclesProgress.is_garden_scene_unlocked(scene_id):
		preview_locked_scene_id = ""
		ChroniclesProgress.set_active_garden_scene(scene_id)
		canvas.switch_scene(scene_id)
		var cfg := ChroniclesCatalog.garden_scene(scene_id)
		status_lbl.text = "已切换至「%s」" % str(cfg.get("name", scene_id))
		_refresh_all()
	else:
		preview_locked_scene_id = scene_id
		drawer_open = true
		if right_drawer != null:
			right_drawer.visible = true
			drawer_toggle_btn.text = "收起面板"
		var cfg := ChroniclesCatalog.garden_scene(scene_id)
		status_lbl.text = "预览「%s」：钻石 %d 解锁并永久叠加全园产出 +%d%%" % [
			str(cfg.get("name", scene_id)),
			int(cfg.get("price_diamonds", 0)),
			roundi(float(cfg.get("income_bonus_pct", 0.0)) * 100.0),
		]
		_refresh_scene_bar()
		_refresh_sidebar()

func _on_buy_scene_pressed(scene_id: String) -> void:
	var cfg := ChroniclesCatalog.garden_scene(scene_id)
	if ChroniclesProgress.buy_garden_scene(scene_id):
		preview_locked_scene_id = ""
		canvas.switch_scene(scene_id)
		Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		status_lbl.text = "已解锁并切换至「%s」· 全园产出永久 +%d%%！" % [
			str(cfg.get("name", scene_id)),
			roundi(float(cfg.get("income_bonus_pct", 0.0)) * 100.0),
		]
		_refresh_all()
	else:
		status_lbl.text = "钻石不足，解锁「%s」需要钻石 %d" % [str(cfg.get("name", scene_id)), int(cfg.get("price_diamonds", 0))]

func _refresh_all() -> void:
	canvas.sync_residents()
	_refresh_scene_header()
	_refresh_scene_bar()
	_refresh_wallet_and_rate()
	_refresh_sidebar()

func _refresh_scene_header() -> void:
	if title_lbl == null:
		return
	var sid := canvas.current_scene_id if canvas != null else ChroniclesProgress.active_garden_scene()
	var cfg := ChroniclesCatalog.garden_scene(sid)
	title_lbl.text = str(cfg.get("name", "阳光后花园"))
	if sub_lbl != null:
		sub_lbl.text = str(cfg.get("subtitle", ""))
	var is_garden := sid == ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID
	if view_kitchen_btn != null:
		view_kitchen_btn.visible = is_garden
	if view_yard_btn != null:
		view_yard_btn.visible = is_garden
	if view_apron_btn != null:
		view_apron_btn.visible = is_garden

func _refresh_scene_bar() -> void:
	if scene_bar == null:
		return
	for c in scene_bar.get_children():
		scene_bar.remove_child(c)
		c.queue_free()

	scene_bar.add_child(UiKit.make_label("3D 场景", 12, UiKit.COL_GOLD))
	var active_sid := canvas.current_scene_id if canvas != null else ChroniclesProgress.active_garden_scene()
	for s_raw in ChroniclesCatalog.GARDEN_SCENES:
		var s: Dictionary = s_raw
		var sid := str(s.get("id", ""))
		var sname := str(s.get("name", sid))
		var price := int(s.get("price_diamonds", 0))
		var bonus_pct := roundi(float(s.get("income_bonus_pct", 0.0)) * 100.0)
		var unlocked := ChroniclesProgress.is_garden_scene_unlocked(sid)
		var is_active := sid == active_sid
		var is_preview := sid == preview_locked_scene_id

		var txt := ""
		if unlocked:
			if bonus_pct > 0:
				txt = "%s +%d%%" % [sname, bonus_pct]
			else:
				txt = sname
			if is_active:
				txt += " · 当前"
		else:
			txt = "%s · 钻石 %d (+%d%%)" % [sname, price, bonus_pct]

		var border_col := Color(1.0, 0.82, 0.30, 0.95) if is_active else (Color(0.45, 0.88, 1.0, 0.90) if is_preview else Color(0.42, 0.56, 0.72, 0.55))
		var btn := _make_pill_btn(txt, 12, border_col)
		btn.name = "GardenSceneTab_" + sid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not unlocked:
			btn.icon = CostIcon.texture("diamonds")
			btn.expand_icon = false
		if is_active:
			btn.add_theme_color_override("font_color", UiKit.COL_GOLD)
		elif is_preview:
			btn.add_theme_color_override("font_color", Color(0.56, 0.92, 1.0))
		btn.pressed.connect(_on_scene_tab_pressed.bind(sid))
		scene_bar.add_child(btn)

func _refresh_wallet_and_rate() -> void:
	if wallet_row == null or rate_row == null:
		return
	for c in wallet_row.get_children():
		wallet_row.remove_child(c)
		c.queue_free()
	CostIcon.balance_label(wallet_row, "diamonds", "%d" % int(MetaProgress.balance("diamonds")), 12, Color(0.52, 0.90, 1.0))
	CostIcon.balance_label(wallet_row, "credits", "%d" % int(MetaProgress.balance("credits")), 12, UiKit.COL_OK)
	CostIcon.balance_label(wallet_row, "cores", "%d" % int(MetaProgress.balance("cores")), 12, UiKit.COL_GOLD)

	for c in rate_row.get_children():
		rate_row.remove_child(c)
		c.queue_free()
	var g := ChroniclesProgress.garden_hourly_bonus()
	var smult := float(g.get("scene_mult", 1.0))
	rate_row.add_child(UiKit.make_label("每小时", 12, UiKit.COL_GOLD))
	CostIcon.balance_label(rate_row, "credits", "+%d" % roundi(float(g.get("credits", 0.0))), 12, UiKit.COL_OK)
	CostIcon.balance_label(rate_row, "cores", "+%.1f" % float(g.get("cores", 0.0)), 12, UiKit.COL_GOLD)
	if smult > 1.001:
		rate_row.add_child(UiKit.make_label("×%.2f" % smult, 11, Color(0.56, 0.92, 1.0)))

	MetaProgress.accrue_idle()
	var pending := MetaProgress.pending_rewards()
	claim_btn.text = "领收益 (+%d券/+%d核)" % [int(pending.get("credits", 0.0)), int(pending.get("cores", 0.0))]

func _add_wrap_label(parent: Control, txt: String, fsize: int, col: Color) -> Label:
	var l := UiKit.make_label(txt, fsize, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func _refresh_sidebar() -> void:
	if sidebar_box == null:
		return
	for c in sidebar_box.get_children():
		sidebar_box.remove_child(c)
		c.queue_free()

	# 0. 若点击了未解锁扩展 3D 场景，置顶显示精致钻石购买详情卡（严格换行零裁切）
	if not preview_locked_scene_id.is_empty() and not ChroniclesProgress.is_garden_scene_unlocked(preview_locked_scene_id):
		var scfg := ChroniclesCatalog.garden_scene(preview_locked_scene_id)
		var price := int(scfg.get("price_diamonds", 0))
		var bonus_pct := roundi(float(scfg.get("income_bonus_pct", 0.0)) * 100.0)
		var spanel := _make_glass(Color(0.07, 0.11, 0.16, 0.94), Color(0.42, 0.86, 1.0, 0.90), 9, 10, 10)
		spanel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sidebar_box.add_child(spanel)
		var svb := VBoxContainer.new()
		svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		svb.add_theme_constant_override("separation", 6)
		spanel.add_child(svb)

		_add_wrap_label(svb, "解锁 3D 场景 · %s" % str(scfg.get("name", preview_locked_scene_id)), 15, Color(0.56, 0.92, 1.0))
		_add_wrap_label(svb, str(scfg.get("subtitle", "")), 11, UiKit.COL_GOLD)
		_add_wrap_label(svb, str(scfg.get("desc", "")), 12, UiKit.COL_TEXT)
		_add_wrap_label(svb, "永久增幅：全园每小时产出 +%d%%（多场景叠加）" % bonus_pct, 12, UiKit.COL_OK)

		var can_buy := ChroniclesProgress.can_buy_garden_scene(preview_locked_scene_id)
		var buy_btn := _make_pill_btn("购买解锁 · 钻石 %d" % price, 13, Color(0.46, 0.88, 1.0, 0.92))
		buy_btn.name = "BuyGardenScene_" + preview_locked_scene_id
		buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_btn.icon = CostIcon.texture("diamonds")
		buy_btn.disabled = not can_buy
		buy_btn.pressed.connect(_on_buy_scene_pressed.bind(preview_locked_scene_id))
		svb.add_child(buy_btn)
		if not can_buy:
			_add_wrap_label(svb, "当前钻石 %d / 需要 %d" % [int(MetaProgress.balance("diamonds")), price], 11, Color(1.0, 0.48, 0.44))

		var close_btn := _make_pill_btn("暂不购买", 12)
		close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		close_btn.pressed.connect(func():
			preview_locked_scene_id = ""
			_refresh_scene_bar()
			_refresh_sidebar()
		)
		svb.add_child(close_btn)

	# 1. 若正在单独观察某单位，置顶展示单独特写观察卡
	if not canvas.focused_hero_id.is_empty():
		var fid := canvas.focused_hero_id
		var hero := ChroniclesCatalog.hero(fid)
		var snap := canvas.get_actor_snapshot(fid)
		var bonus := ChroniclesProgress.hero_garden_hourly_bonus(fid)
		var fpanel := _make_glass(Color(0.11, 0.11, 0.07, 0.94), Color(1.0, 0.80, 0.28, 0.92), 9, 10, 10)
		fpanel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sidebar_box.add_child(fpanel)
		var fvb := VBoxContainer.new()
		fvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fvb.add_theme_constant_override("separation", 6)
		fpanel.add_child(fvb)

		_add_wrap_label(fvb, "单独观察 · %s" % str(hero.get("name", fid)), 16, UiKit.COL_GOLD)
		_add_wrap_label(fvb, "当前行为：%s" % str(snap.get("behavior_label", "自在漫步")), 12, Color(0.82, 0.96, 0.84))
		_add_wrap_label(fvb, str(snap.get("bubble", "")), 12, Color(1.0, 0.94, 0.78))

		var p_row := HBoxContainer.new()
		p_row.add_theme_constant_override("separation", 10)
		fvb.add_child(p_row)
		CostIcon.balance_label(p_row, "credits", "+%d/h" % roundi(float(bonus.get("credits", 0.0))), 12, UiKit.COL_OK)
		CostIcon.balance_label(p_row, "cores", "+%.1f/h" % float(bonus.get("cores", 0.0)), 12, UiKit.COL_GOLD)

		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 6)
		fvb.add_child(act_row)
		var b_greet := _make_pill_btn("打招呼", 12)
		b_greet.name = "GardenGreetButton"
		b_greet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_greet.pressed.connect(func():
			canvas.greet_focused()
			_refresh_sidebar()
		)
		act_row.add_child(b_greet)

		var b_next := _make_pill_btn("换行为", 12)
		b_next.name = "GardenCycleBehaviorButton"
		b_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_next.pressed.connect(func():
			canvas.cycle_behavior_focused()
			_refresh_sidebar()
		)
		act_row.add_child(b_next)

		var b_exit := _make_pill_btn("退出特写 · 返回全览", 12)
		b_exit.name = "GardenExitFocusButton"
		b_exit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_exit.pressed.connect(func(): canvas.focus_hero(""))
		fvb.add_child(b_exit)

	# 2. 园区入驻管理列表 + 可折叠收益规则
	var head_row := HBoxContainer.new()
	head_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar_box.add_child(head_row)
	var roster_lbl := UiKit.make_label("英雄入驻名册", 15, UiKit.COL_ACCENT_2)
	roster_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(roster_lbl)
	var rules_btn := _make_pill_btn("▾ 规则" if rules_expanded else "▸ 规则", 11)
	rules_btn.name = "GardenRulesExpandButton"
	rules_btn.pressed.connect(func():
		rules_expanded = not rules_expanded
		_refresh_sidebar()
	)
	head_row.add_child(rules_btn)
	if rules_expanded:
		_add_wrap_label(sidebar_box, "解锁列传即可入驻获得每小时产出；打通列传激活 ×1.50（S级/全收集 ×1.75）、全基地挂机上限 +2h 并点亮红星纪念碑；扩购 4 座 3D 场景最高再叠 +57%。", 11, UiKit.COL_DIM)

	for h_raw in ChroniclesCatalog.HEROES:
		var h: Dictionary = h_raw
		var hid := str(h.get("id", ""))
		if not bool(h.get("playable", false)):
			continue
		var can_in := ChroniclesProgress.can_enter_garden(hid)
		var in_garden := ChroniclesProgress.is_in_garden(hid)
		var bonus := ChroniclesProgress.hero_garden_hourly_bonus(hid)
		var gtier := ChroniclesProgress.hero_garden_clear_tier(hid)
		var card := _make_glass(Color(0.08, 0.11, 0.15, 0.90), Color(0.52, 0.80, 0.48, 0.82) if in_garden else Color(0.36, 0.46, 0.58, 0.55), 8, 10, 8)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sidebar_box.add_child(card)
		var cvb := VBoxContainer.new()
		cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cvb.add_theme_constant_override("separation", 5)
		card.add_child(cvb)

		var status_txt := "在园中" if in_garden else ("可入驻" if can_in else "需解锁列传")
		_add_wrap_label(cvb, "%s  ·  %s" % [str(h.get("name", hid)), status_txt], 14, UiKit.COL_GOLD if in_garden else UiKit.COL_TEXT)
		_add_wrap_label(cvb, str(gtier.get("label", "")), 11, UiKit.COL_DIM)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		cvb.add_child(row)
		row.add_child(UiKit.make_label("产出：", 11, UiKit.COL_DIM))
		CostIcon.balance_label(row, "credits", "+%d/h" % roundi(float(bonus.get("credits", 0.0))), 12, UiKit.COL_OK)
		CostIcon.balance_label(row, "cores", "+%.1f/h" % float(bonus.get("cores", 0.0)), 12, UiKit.COL_GOLD)

		var btn_row := HBoxContainer.new()
		btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_row.add_theme_constant_override("separation", 6)
		cvb.add_child(btn_row)
		var toggle_btn := _make_pill_btn("暂离" if in_garden else "入驻", 12)
		toggle_btn.name = "GardenToggle_" + hid
		toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle_btn.disabled = not can_in
		toggle_btn.pressed.connect(func():
			ChroniclesProgress.set_in_garden(hid, not in_garden)
			_refresh_all()
		)
		btn_row.add_child(toggle_btn)

		if in_garden:
			var watch_btn := _make_pill_btn("特写观察", 12, Color(0.95, 0.78, 0.34, 0.85))
			watch_btn.name = "GardenFocus_" + hid
			watch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			watch_btn.pressed.connect(func(): canvas.focus_hero(hid))
			btn_row.add_child(watch_btn)
