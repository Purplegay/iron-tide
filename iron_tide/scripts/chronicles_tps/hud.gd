class_name ChroniclesTpsHud
extends CanvasLayer
## 英雄列传第三人称射击（TPS）战斗 HUD（v2.1 减负重构版）：
##   - 右侧红警风战地建造侧边栏（雷达 → 建造[1~7] → 精简弹药垂直对齐，释放底部中央视野）
##   - 换弹动态变形瞄准头（环形装填进度弧 + 超载金弧 + 装填完毕收束闪光 + 低弹 [R] 预警）
##   - 主角头顶世界空间血盾条（含准星自动避让与残血 [H] 热汤弹出）+ 玩家身旁弧形耐力条（满耐自动隐身）
##   - 左下角图标化技能冷却栏 + 精简左上任务条 + 2D 导航目标/视野外边缘指针

signal resume_requested
signal restart_requested
signal return_hub_requested
signal open_garden_requested
signal sensitivity_changed(val: float)

const MOLOTOV_ICON_PATH := "res://assets/ra3/uprising_molotov/SUA_Conscript_Molotov.png"
const OVERDRIVE_SPEED_SHADER := preload("res://shaders/tps_overdrive_speed_fx.gdshader")
static var _molotov_icon_tex: Texture2D = null
static var _molotov_icon_loaded: bool = false

static func _get_molotov_icon() -> Texture2D:
	if not _molotov_icon_loaded:
		_molotov_icon_loaded = true
		if ResourceLoader.exists(MOLOTOV_ICON_PATH):
			_molotov_icon_tex = load(MOLOTOV_ICON_PATH) as Texture2D
	return _molotov_icon_tex

var root: Control
var overhead_layer: Control
var player_world_hud: Control
var crosshair: Control
var radar_ctrl: Control
var enemy_seek_card_ctrl: Control
var skill_bar_ctrl: Control
var damage_vignette: ColorRect
var heal_vignette: ColorRect
var shield_vignette: ColorRect
var overdrive_speed_fx: ColorRect
var overdrive_fx_mat: ShaderMaterial

var lbl_chapter: Label
var lbl_objective: Label
var lbl_wave: Label
var bar_radio: ProgressBar
var lbl_radio: Label
var lbl_score: Label

var lbl_ammo: Label
var lbl_weapon_name: Label
var lbl_stance: Label
var lbl_reload_tag: Label
var bar_ammo_reload: ProgressBar

var build_bar_panel: PanelContainer
var build_lock_overlay: Control
var build_lock_fx: Control
var lbl_build_lock_title: Label
var lbl_build_lock_desc: Label
var _build_locked_state: bool = false
var lbl_scrap: Label
var lbl_power: Label
var lbl_power_icon: Label
var ra2_power_bar: PowerBarControl
var build_slot_labels: Array = []
var _build_slot_cards: Array = []          # [{id, panel, style, key_lbl, name_lbl, tag_lbl, cost_lbl, count_lbl, pip_ctrl, flash_timer, item}]
var build_sidebar_on_right: bool = true

var placement_panel: PanelContainer
var lbl_placement: Label
var placement_active: bool = false
var placement_valid: bool = false

# 战地旋转建造盘（Tab / 中键按住拖动 / 轻点保持 + 战术慢动作）
var build_wheel_ctrl: Control
var _build_wheel_state: Dictionary = {}
var _build_wheel_items: Array = []
var _build_wheel_cameos: Array = []
var _build_wheel_scrap: int = 0
var _build_wheel_power: Dictionary = {}
var _build_wheel_open_anim: float = 0.0
var _build_wheel_ring_angle: float = 0.0
var _build_wheel_pointer_angle: float = -PI * 0.5
var _build_wheel_spin_visual: float = 0.0
var build_wheel_visible_now: bool = false

var subtitle_panel: PanelContainer
var lbl_subtitle: Label
var subtitle_timer: float = 0.0

var prompt_panel: PanelContainer
var lbl_prompt: Label

var top_left_panel: PanelContainer
var boss_panel: Control
var boss_bar_ctrl: Control
var lbl_boss: Label
var bar_boss: ProgressBar
var _boss_state: Dictionary = {}
var _boss_hp_trail: float = 1.0
var _boss_last_name: String = ""
var boss_dialogue_panel: PanelContainer
var boss_dialogue_portrait: TextureRect
var boss_dialogue_speaker: Label
var boss_dialogue_text: Label
var boss_dialogue_hint: Label
var _last_boss_dialogue_key: String = ""
var boss_cutscene_top_bar: ColorRect
var boss_cutscene_bot_bar: ColorRect
var lbl_boss_cutscene_banner: Label

var transition_overlay: ColorRect
var lbl_trans_title: Label
var lbl_trans_text: Label

var pause_overlay: Control
var result_overlay: Control
var result_title: Label
var result_body: Label
var result_reward_row: HBoxContainer
var result_garden_btn: Button

var hitmarker_timer: float = 0.0
var hitmarker_kill: bool = false
var damage_flash: float = 0.0
var heal_flash: float = 0.0
var overdrive_fx_active: bool = false
var overdrive_fx_intensity: float = 0.0
var overdrive_burst_flash: float = 0.0
var crosshair_spread: float = 13.0
var crosshair_gold: bool = false
var crosshair_ads: bool = false
var crosshair_overdrive: bool = false
var crosshair_reloading: bool = false
var crosshair_reload_timer: float = 0.0
var crosshair_reload_duration: float = 1.45
var crosshair_reload_progress: float = 0.0
var crosshair_reload_overdrive: bool = false
var crosshair_low_ammo: bool = false
var crosshair_mag_ratio: float = 1.0
var crosshair_shield_ratio: float = 0.0
var _was_reloading: bool = false
var _reload_complete_flash: float = 0.0
var _hud_clock: float = 0.0

var radar_data: Dictionary = {}
var overhead_bars: Array = []
var overhead_camera: Camera3D = null
var _bar_trails: Dictionary = {}
var _damage_floaters: Array = []
var overhead_bar_count: int = 0
var damage_floater_count: int = 0

# 主角头顶血盾条 / 身旁耐力条 / 技能栏 / 导航态数据
var _player_state: Dictionary = {}
var _player_hp_trail: float = 1.0
var player_hp_bar_screen_pos: Vector2 = Vector2.ZERO
var player_hp_bar_drawn: bool = false
var player_stamina_arc_screen_pos: Vector2 = Vector2.ZERO
var player_stamina_alpha: float = 0.0
var _stamina_hold_timer: float = 0.0
var _nav_state: Dictionary = {}
var _enemy_markers: Array = []
var _enemy_seek: Dictionary = {}
var _world_collectibles: Array = []
var _hud_phase: String = ""
var waypoint_hud_active: bool = false
var waypoint_hud_offscreen: bool = false
var collectible_hud_markers_drawn: int = 0
var enemy_offscreen_markers_drawn: int = 0
var enemy_scan_brackets_drawn: int = 0
var enemy_attack_dots_drawn: int = 0
var enemy_overhead_bars_drawn: int = 0

# HUD 脏检测与布局缓存（避免每帧新建 StyleBoxFlat、重复主题覆写与重复 3D->2D 投影）
var _last_ammo_bar_mode: String = ""
var _last_stance_key: String = ""
var _last_power_key: String = ""
var _last_weapon_key: String = ""
var _last_ammo_key: String = ""
var _last_reload_key: String = ""
var _last_score_key: String = ""
var _last_chapter_key: String = ""
var _last_objective_key: String = ""
var _last_wave_key: String = ""
var _last_radio_key: String = ""
var _last_scrap_val: int = -999999
var _slow_redraw_accum: float = 0.0
var _cached_enemy_hud_layout: Dictionary = {}
var _cached_enemy_hud_view_size: Vector2 = Vector2.ZERO

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.name = "HudRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 边缘光效（受击红闪 / 回血绿闪 / 金鳞护盾微金）
	damage_vignette = ColorRect.new()
	damage_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_vignette.color = Color(0.85, 0.12, 0.10, 0.0)
	damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(damage_vignette)

	heal_vignette = ColorRect.new()
	heal_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	heal_vignette.color = Color(0.22, 0.88, 0.42, 0.0)
	heal_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(heal_vignette)

	shield_vignette = ColorRect.new()
	shield_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	shield_vignette.color = Color(0.46, 0.86, 0.92, 0.0)
	shield_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shield_vignette)

	# 战地肾上腺素过载：全屏边缘速度线与赤红疾速光效（中心视区零遮挡，平时隐藏零开销）
	overdrive_speed_fx = ColorRect.new()
	overdrive_speed_fx.name = "OverdriveSpeedFx"
	overdrive_speed_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	overdrive_speed_fx.color = Color.WHITE
	overdrive_speed_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overdrive_fx_mat = ShaderMaterial.new()
	overdrive_fx_mat.shader = OVERDRIVE_SPEED_SHADER
	overdrive_speed_fx.material = overdrive_fx_mat
	overdrive_speed_fx.visible = false
	root.add_child(overdrive_speed_fx)

	# 3D -> 2D 敌友/建筑高清头顶血条与克制飘字层
	overhead_layer = Control.new()
	overhead_layer.name = "OverheadBarsLayer"
	overhead_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	overhead_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overhead_layer.draw.connect(_draw_overhead_bars)
	root.add_child(overhead_layer)

	# 主角头顶血盾条 + 身旁弧形耐力条 + 2D 导航目标/边缘方向标
	player_world_hud = Control.new()
	player_world_hud.name = "PlayerWorldHud"
	player_world_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	player_world_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_world_hud.draw.connect(_draw_player_world_hud)
	root.add_child(player_world_hud)

	# 居中动态准星（含换弹环形进度变形）
	crosshair = Control.new()
	crosshair.name = "Crosshair"
	crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(_draw_crosshair)
	root.add_child(crosshair)

	_build_top_left_panel()
	_build_top_right_radar()
	_build_right_build_sidebar()
	_build_bottom_right_ammo_panel()
	_build_bottom_left_skill_bar()
	_build_subtitle_and_prompt()
	_build_boss_and_transition_ui()
	_build_radial_build_wheel()
	_build_pause_overlay()
	_build_result_overlay()

func _make_tactical_style(bg: Color, border: Color, left_accent: Color = Color(0, 0, 0, 0), corner: int = 5, pad_h: int = 8, pad_v: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	if left_accent.a > 0.01:
		sb.border_width_left = 4
		sb.border_color = left_accent
	sb.set_corner_radius_all(corner)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

func _style_progress_bar(pb: ProgressBar, fill_col: Color, bg_col: Color = Color(0.07, 0.12, 0.17, 0.92), radius: int = 3) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.set_corner_radius_all(radius)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(radius)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)

func _build_boss_and_transition_ui() -> void:
	# 常规主流屏幕最上方超宽横向大 Boss 血条（占屏宽 64%、居中横贯顶部 + 延迟掉血缓冲 + 多阶段刻度 + 蓄力红光预警）
	boss_panel = Control.new()
	boss_panel.name = "BossHealthPanel"
	boss_panel.anchor_left = 0.0
	boss_panel.anchor_right = 1.0
	boss_panel.anchor_top = 0.0
	boss_panel.anchor_bottom = 0.0
	boss_panel.offset_left = 0
	boss_panel.offset_right = 0
	boss_panel.offset_top = 10
	boss_panel.offset_bottom = 104
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.visible = false
	root.add_child(boss_panel)

	boss_bar_ctrl = Control.new()
	boss_bar_ctrl.name = "BossBigBarCanvas"
	boss_bar_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	boss_bar_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar_ctrl.draw.connect(_draw_boss_big_bar)
	boss_panel.add_child(boss_bar_ctrl)

	# 保留兼容引用节点（不显示，用于与既有脚本/测试兼容读取 boss 文本与数值）
	lbl_boss = UiKit.make_label("", 13, Color(1.0, 0.78, 0.34))
	lbl_boss.visible = false
	boss_panel.add_child(lbl_boss)
	bar_boss = ProgressBar.new()
	bar_boss.visible = false
	bar_boss.show_percentage = false
	boss_panel.add_child(bar_boss)

	# Boss 驾驶员无线电实时战术对话面板（位于 Boss 大血条正下方，左侧 AI 电影级头像 + 右侧呼号与对白，不遮准星）
	boss_dialogue_panel = PanelContainer.new()
	boss_dialogue_panel.name = "BossPilotCommsPanel"
	boss_dialogue_panel.anchor_left = 0.5
	boss_dialogue_panel.anchor_right = 0.5
	boss_dialogue_panel.anchor_top = 0.0
	boss_dialogue_panel.anchor_bottom = 0.0
	boss_dialogue_panel.offset_left = -330
	boss_dialogue_panel.offset_right = 330
	boss_dialogue_panel.offset_top = 108
	boss_dialogue_panel.offset_bottom = 204
	boss_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_dialogue_panel.add_theme_stylebox_override("panel", _make_tactical_style(Color(0.04, 0.10, 0.16, 0.90), Color(0.36, 0.84, 1.0, 0.86), Color(0.42, 0.92, 1.0), 6, 10, 8))
	boss_dialogue_panel.visible = false
	root.add_child(boss_dialogue_panel)

	var dlg_row := HBoxContainer.new()
	dlg_row.add_theme_constant_override("separation", 12)
	dlg_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_dialogue_panel.add_child(dlg_row)

	var p_frame := PanelContainer.new()
	p_frame.add_theme_stylebox_override("panel", _make_tactical_style(Color(0.02, 0.06, 0.11, 0.96), Color(0.42, 0.90, 1.0, 0.90), Color(0, 0, 0, 0), 4, 2, 2))
	p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_row.add_child(p_frame)

	boss_dialogue_portrait = TextureRect.new()
	boss_dialogue_portrait.name = "BossPilotPortrait"
	boss_dialogue_portrait.custom_minimum_size = Vector2(96, 76)
	boss_dialogue_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	boss_dialogue_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	boss_dialogue_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_frame.add_child(boss_dialogue_portrait)

	var dlg_col := VBoxContainer.new()
	dlg_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg_col.alignment = BoxContainer.ALIGNMENT_CENTER
	dlg_col.add_theme_constant_override("separation", 4)
	dlg_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_row.add_child(dlg_col)

	boss_dialogue_speaker = UiKit.make_label("📡 加密公频 · 折光师 · 艾琳娜", 13, Color(0.48, 0.94, 1.0))
	boss_dialogue_speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_col.add_child(boss_dialogue_speaker)

	boss_dialogue_text = UiKit.make_label("", 14, Color(0.94, 0.97, 1.0))
	boss_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_dialogue_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg_col.add_child(boss_dialogue_text)

	boss_dialogue_hint = UiKit.make_label("按 [Space / Enter] 推进对话或跳过过场", 11, Color(0.72, 0.88, 1.0, 0.88))
	boss_dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	boss_dialogue_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_dialogue_hint.visible = false
	dlg_col.add_child(boss_dialogue_hint)

	# 二阶段电影级过场上下黑边遮幅（进入 Boss 二阶段血条重置过场时柔和展开，结束收回）
	boss_cutscene_top_bar = ColorRect.new()
	boss_cutscene_top_bar.name = "BossCutsceneTopBar"
	boss_cutscene_top_bar.anchor_left = 0.0
	boss_cutscene_top_bar.anchor_right = 1.0
	boss_cutscene_top_bar.anchor_top = 0.0
	boss_cutscene_top_bar.anchor_bottom = 0.0
	boss_cutscene_top_bar.offset_top = 0
	boss_cutscene_top_bar.offset_bottom = 52
	boss_cutscene_top_bar.color = Color(0.01, 0.02, 0.05, 0.88)
	boss_cutscene_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_cutscene_top_bar.visible = false
	root.add_child(boss_cutscene_top_bar)
	root.move_child(boss_cutscene_top_bar, 0)

	boss_cutscene_bot_bar = ColorRect.new()
	boss_cutscene_bot_bar.name = "BossCutsceneBotBar"
	boss_cutscene_bot_bar.anchor_left = 0.0
	boss_cutscene_bot_bar.anchor_right = 1.0
	boss_cutscene_bot_bar.anchor_top = 1.0
	boss_cutscene_bot_bar.anchor_bottom = 1.0
	boss_cutscene_bot_bar.offset_top = -64
	boss_cutscene_bot_bar.offset_bottom = 0
	boss_cutscene_bot_bar.color = Color(0.01, 0.02, 0.05, 0.90)
	boss_cutscene_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_cutscene_bot_bar.visible = false
	root.add_child(boss_cutscene_bot_bar)

	lbl_boss_cutscene_banner = UiKit.make_label("⚡ 极昼审裁者 · 二阶段核心超载重启中（血条重置 · 1v1 荣耀单挑开启）  —  按 [Space / Enter] 下一句", 14, Color(1.0, 0.84, 0.42))
	lbl_boss_cutscene_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl_boss_cutscene_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_boss_cutscene_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_boss_cutscene_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_cutscene_bot_bar.add_child(lbl_boss_cutscene_banner)

	transition_overlay = ColorRect.new()
	transition_overlay.name = "ZoneTransitionOverlay"
	transition_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	transition_overlay.color = Color(0.02, 0.03, 0.06, 0.92)
	transition_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_overlay.visible = false
	root.add_child(transition_overlay)

	var tcc := CenterContainer.new()
	tcc.set_anchors_preset(Control.PRESET_FULL_RECT)
	transition_overlay.add_child(tcc)
	var tvb := VBoxContainer.new()
	tvb.custom_minimum_size = Vector2(640, 0)
	tvb.add_theme_constant_override("separation", 12)
	tcc.add_child(tvb)
	lbl_trans_title = UiKit.make_label("第二幕 · 冰封补给谷", 28, UiKit.COL_GOLD)
	lbl_trans_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tvb.add_child(lbl_trans_title)
	lbl_trans_text = UiKit.make_label("", 16, Color(0.92, 0.95, 1.0))
	lbl_trans_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_trans_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tvb.add_child(lbl_trans_text)

func show_zone_transition(title: String, body: String) -> void:
	if transition_overlay == null:
		return
	lbl_trans_title.text = title
	lbl_trans_text.text = body
	transition_overlay.visible = true

func hide_zone_transition() -> void:
	if transition_overlay != null:
		transition_overlay.visible = false

func _build_top_right_radar() -> void:
	enemy_seek_card_ctrl = Control.new()
	enemy_seek_card_ctrl.name = "EnemySeekCard"
	enemy_seek_card_ctrl.anchor_left = 1.0
	enemy_seek_card_ctrl.anchor_right = 1.0
	enemy_seek_card_ctrl.anchor_top = 0.0
	enemy_seek_card_ctrl.anchor_bottom = 0.0
	enemy_seek_card_ctrl.offset_left = -286
	enemy_seek_card_ctrl.offset_right = -190
	enemy_seek_card_ctrl.offset_top = 16
	enemy_seek_card_ctrl.offset_bottom = 184
	enemy_seek_card_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_seek_card_ctrl.draw.connect(_draw_enemy_seek_card)
	root.add_child(enemy_seek_card_ctrl)

	radar_ctrl = Control.new()
	radar_ctrl.name = "TacticalRadar"
	radar_ctrl.anchor_left = 1.0
	radar_ctrl.anchor_right = 1.0
	radar_ctrl.anchor_top = 0.0
	radar_ctrl.anchor_bottom = 0.0
	radar_ctrl.offset_left = -184
	radar_ctrl.offset_right = -16
	radar_ctrl.offset_top = 16
	radar_ctrl.offset_bottom = 184
	radar_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_ctrl.draw.connect(_draw_radar)
	root.add_child(radar_ctrl)

func _build_top_left_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "ObjectiveCompactPanel"
	panel.add_theme_stylebox_override("panel", _make_tactical_style(Color(0.05, 0.09, 0.13, 0.86), Color(0.48, 0.22, 0.20), Color(0.88, 0.33, 0.27), 5, 10, 7))
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(332, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_panel = panel
	root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	# Row 1: 精简幕数胶囊 + 右侧战绩微数
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)

	lbl_chapter = UiKit.make_label("第一幕 · 标准", 11, UiKit.COL_GOLD)
	top_row.add_child(lbl_chapter)

	lbl_score = UiKit.make_label("☠ 0 · ★ 0/3 · 0", 11, Color(0.68, 0.78, 0.86))
	lbl_score.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_row.add_child(lbl_score)

	# Row 2: 1 行高亮核心目标 + 右侧波次短标
	var obj_row := HBoxContainer.new()
	obj_row.add_theme_constant_override("separation", 6)
	vb.add_child(obj_row)

	lbl_objective = UiKit.make_label("◆ 靠近野战电台按 [E] 开战", 13, Color(0.96, 0.98, 1.0))
	lbl_objective.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_objective.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	obj_row.add_child(lbl_objective)

	lbl_wave = UiKit.make_label("备战", 11, Color(0.54, 0.88, 1.0))
	lbl_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	obj_row.add_child(lbl_wave)

	# Row 3: 防守目标耐久条（非防守幕自动隐藏）
	var rrow := HBoxContainer.new()
	vb.add_child(rrow)
	lbl_radio = UiKit.make_label("野战电台  1200 / 1200", 11, Color(0.48, 0.94, 0.66))
	rrow.add_child(lbl_radio)

	bar_radio = ProgressBar.new()
	bar_radio.custom_minimum_size = Vector2(0, 8)
	bar_radio.show_percentage = false
	bar_radio.max_value = 1200.0
	bar_radio.value = 1200.0
	_style_progress_bar(bar_radio, Color(0.32, 0.88, 0.56), Color(0.08, 0.14, 0.19, 0.95), 3)
	vb.add_child(bar_radio)

const BUILDABLE_CAMEO_FALLBACK := {
	"SENTRY": "res://assets/ra2/cameo/PLTICON.png",
	"FLAK_TOWER": "res://assets/ra2/cameo/FLAKICON.png",
	"TESLA_COIL": "res://assets/ra2/cameo/TSLAICON.png",
	"POWER_PLANT": "res://assets/ra2/cameo/NPWRICON.png",
	"ALLY_E2": "res://assets/ra2/cameo/E2ICON.png",
	"ALLY_FLAKT": "res://assets/ra2/cameo/FLKTICON.png",
	"ALLY_SHK": "res://assets/ra2/cameo/SHKICON.png",
	"ALLY_HTNK": "res://assets/ra2/cameo/HTNKICON.png",
	"ALLY_TTNK": "res://assets/ra2/cameo/TTNKICON.png",
}

func _resolve_buildable_cameo(b: Dictionary) -> Texture2D:
	var bid := str(b.get("id", ""))
	var candidates: Array[String] = []
	var ra2_id := str(b.get("unit_kind", ""))
	if ra2_id.is_empty():
		ra2_id = str(b.get("art", ""))
	if not ra2_id.is_empty() and GameData != null:
		var gpath := GameData.ra2_cameo_path(ra2_id)
		if not gpath.is_empty():
			candidates.append(gpath)
	var fb := str(BUILDABLE_CAMEO_FALLBACK.get(bid, ""))
	if not fb.is_empty() and not candidates.has(fb):
		candidates.append(fb)
	for p in candidates:
		if ResourceLoader.exists(p):
			var tex := ResourceLoader.load(p) as Texture2D
			if tex != null:
				return tex
	return null

## 右侧栏红警风战地建造 & 增援指挥带（雷达下方、弹药上方，垂直对齐；含 RA2 竖直电量柱与原版红警 2 Cameo 图标）
func _build_right_build_sidebar() -> void:
	build_bar_panel = PanelContainer.new()
	build_bar_panel.name = "BuildQuickBar"
	build_bar_panel.add_theme_stylebox_override("panel", _make_tactical_style(Color(0.04, 0.08, 0.12, 0.86), Color(0.24, 0.54, 0.46), Color(0.0, 0.0, 0.0, 0.0), 6, 8, 6))
	build_bar_panel.anchor_left = 1.0
	build_bar_panel.anchor_right = 1.0
	build_bar_panel.anchor_top = 0.0
	build_bar_panel.anchor_bottom = 0.0
	build_bar_panel.offset_left = -286
	build_bar_panel.offset_right = -16
	build_bar_panel.offset_top = 188
	build_bar_panel.offset_bottom = 626
	build_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(build_bar_panel)
	build_sidebar_on_right = true

	# 与《红色警戒2：尤里的复仇》原版侧栏一致：左侧贯穿全高的竖直分段电量柱 + 右侧建造指令卡区
	var sidebar_hbox := HBoxContainer.new()
	sidebar_hbox.name = "BuildSidebarHBox"
	sidebar_hbox.add_theme_constant_override("separation", 6)
	sidebar_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_bar_panel.add_child(sidebar_hbox)

	var power_col := VBoxContainer.new()
	power_col.name = "Ra2PowerBarColumn"
	power_col.custom_minimum_size = Vector2(14, 0)
	power_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	power_col.add_theme_constant_override("separation", 2)
	power_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sidebar_hbox.add_child(power_col)

	lbl_power_icon = UiKit.make_label("⚡", 11, Color(0.46, 0.98, 0.68))
	lbl_power_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_col.add_child(lbl_power_icon)

	ra2_power_bar = PowerBarControl.new()
	ra2_power_bar.name = "Ra2PowerBar"
	ra2_power_bar.vertical = true
	ra2_power_bar.custom_minimum_size = Vector2(14, 0)
	ra2_power_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ra2_power_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	ra2_power_bar.set_power(150.0, 0.0)
	power_col.add_child(ra2_power_bar)

	var bvb := VBoxContainer.new()
	bvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bvb.add_theme_constant_override("separation", 3)
	sidebar_hbox.add_child(bvb)

	# 顶部战地补给 + 阵地电力精确读数栏
	var scrap_box := PanelContainer.new()
	scrap_box.add_theme_stylebox_override("panel", _make_tactical_style(Color(0.06, 0.15, 0.19, 0.94), Color(0.20, 0.44, 0.46), Color(0.30, 0.92, 0.66), 4, 8, 4))
	scrap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvb.add_child(scrap_box)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 2)
	svb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrap_box.add_child(svb)

	var srow := HBoxContainer.new()
	srow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svb.add_child(srow)
	var stitle := UiKit.make_label("战地补给", 11, Color(0.56, 0.92, 0.78))
	srow.add_child(stitle)
	lbl_scrap = UiKit.make_label("⚙ 360", 16, Color(0.40, 0.98, 0.68))
	lbl_scrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_scrap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	srow.add_child(lbl_scrap)

	var prow := HBoxContainer.new()
	prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svb.add_child(prow)
	var ptitle := UiKit.make_label("阵地电力", 10, Color(0.95, 0.88, 0.46))
	prow.add_child(ptitle)
	lbl_power = UiKit.make_label("⚡ 0 / 150", 12, Color(0.46, 0.98, 0.68))
	lbl_power.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_power.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prow.add_child(lbl_power)

	build_slot_labels.clear()
	_build_slot_cards.clear()

	var hdr_def := "防御与电力 [1~3/8 · Tab/中键]"
	var last_group := ""
	for b_raw in ChroniclesCatalog.PLAYER_BUILDABLES:
		var b: Dictionary = b_raw
		var cat := str(b.get("category", "tower"))
		var grp := "defense" if cat in ["tower", "power"] else "unit"
		if grp != last_group:
			last_group = grp
			var hdr := UiKit.make_label(hdr_def if grp == "defense" else "伞兵援助 [4~7 / 9]", 10, Color(0.52, 0.68, 0.78))
			bvb.add_child(hdr)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0, 35)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cstyle := _make_tactical_style(Color(0.08, 0.16, 0.22, 0.92), Color(0.24, 0.58, 0.50), Color(0.36, 0.95, 0.66), 4, 5, 2)
		card.add_theme_stylebox_override("panel", cstyle)
		bvb.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(row)

		# 原版红警 2 Cameo 单位/建筑图标（42x31）+ 左上角按键微章
		var icon_holder := Control.new()
		icon_holder.name = "BuildIconHolder"
		icon_holder.custom_minimum_size = Vector2(42, 31)
		icon_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon_holder)

		var icon_frame := PanelContainer.new()
		icon_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kstyle := _make_tactical_style(Color(0.05, 0.10, 0.14, 0.96), Color(0.40, 0.88, 0.64), Color(0, 0, 0, 0), 3, 1, 1)
		icon_frame.add_theme_stylebox_override("panel", kstyle)
		icon_holder.add_child(icon_frame)

		var icon_rect := TextureRect.new()
		icon_rect.name = "BuildCameoIcon"
		icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_rect.texture = _resolve_buildable_cameo(b)
		icon_frame.add_child(icon_rect)

		var key_bg := ColorRect.new()
		key_bg.color = Color(0.03, 0.08, 0.12, 0.88)
		key_bg.position = Vector2(1, 1)
		key_bg.size = Vector2(15, 14)
		key_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_holder.add_child(key_bg)

		var key_lbl := UiKit.make_label(str(int(b.get("key", 0))), 10, Color(0.76, 1.0, 0.86))
		key_lbl.position = Vector2(1, 0)
		key_lbl.size = Vector2(15, 14)
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_holder.add_child(key_lbl)

		# Cameo 图标底部状态警示条（没钱时醒目标红底白字「没钱」，缺电时标橙底「缺电」，不遮挡左上角快捷键数字）
		var icon_status_bg := ColorRect.new()
		icon_status_bg.name = "BuildIconStatusBg"
		icon_status_bg.color = Color(0.68, 0.08, 0.12, 0.94)
		icon_status_bg.position = Vector2(1, 17)
		icon_status_bg.size = Vector2(40, 13)
		icon_status_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_status_bg.visible = false
		icon_holder.add_child(icon_status_bg)

		var icon_status_lbl := UiKit.make_label("没钱", 9, Color(1.0, 0.94, 0.92))
		icon_status_lbl.name = "BuildIconNoMoneyBadge"
		icon_status_lbl.position = Vector2(1, 16)
		icon_status_lbl.size = Vector2(40, 14)
		icon_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_status_lbl.visible = false
		icon_holder.add_child(icon_status_lbl)

		# 中间名称 + 费用两行
		var mid := VBoxContainer.new()
		mid.add_theme_constant_override("separation", 0)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(mid)

		var nrow := HBoxContainer.new()
		nrow.add_theme_constant_override("separation", 4)
		nrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.add_child(nrow)

		var name_lbl := UiKit.make_label(str(b.get("name", "")), 12, Color(0.95, 0.98, 1.0))
		nrow.add_child(name_lbl)
		build_slot_labels.append(name_lbl)

		var is_aa := bool(b.get("anti_air", false)) or str(b.get("unit_kind", "")) == "FLAKT"
		var is_pwr := cat == "power"
		var is_ttnk := str(b.get("unit_kind", "")) == "TTNK"
		var tag_txt := "供电" if is_pwr else ("对空" if is_aa else ("磁暴" if is_ttnk else ""))
		var tag_col := Color(1.0, 0.88, 0.36) if is_pwr else (Color(0.54, 0.86, 1.0) if is_ttnk else Color(0.48, 0.92, 1.0))
		var tag_lbl := UiKit.make_label(tag_txt, 9, tag_col)
		tag_lbl.visible = not tag_txt.is_empty()
		nrow.add_child(tag_lbl)

		var pdelta_init := int(b.get("power_delta", 0))
		var pstr_init := (" · ⚡+%d" % pdelta_init) if pdelta_init > 0 else ((" · ⚡%d" % pdelta_init) if pdelta_init < 0 else "")
		var cost_lbl := UiKit.make_label("⚙ %d%s" % [int(b.get("cost", 0)), pstr_init], 10, Color(0.42, 0.96, 0.66))
		mid.add_child(cost_lbl)

		# 右侧上限计数与迷你格点指示
		var right_col := VBoxContainer.new()
		right_col.add_theme_constant_override("separation", 2)
		right_col.alignment = BoxContainer.ALIGNMENT_CENTER
		right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(right_col)

		var count_lbl := UiKit.make_label("0/%d" % int(b.get("max_active", 1)), 10, Color(0.66, 0.82, 0.90))
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right_col.add_child(count_lbl)

		var pip_ctrl := Control.new()
		pip_ctrl.custom_minimum_size = Vector2(44, 6)
		pip_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_col.add_child(pip_ctrl)

		var slot_info := {
			"id": str(b.get("id", "")),
			"name": str(b.get("name", "")),
			"is_aa": is_aa,
			"is_pwr": is_pwr,
			"power_delta": pdelta_init,
			"panel": card,
			"style": cstyle,
			"key_style": kstyle,
			"key_lbl": key_lbl,
			"icon_rect": icon_rect,
			"icon_status_bg": icon_status_bg,
			"icon_status_lbl": icon_status_lbl,
			"name_lbl": name_lbl,
			"tag_lbl": tag_lbl,
			"cost_lbl": cost_lbl,
			"count_lbl": count_lbl,
			"pip_ctrl": pip_ctrl,
			"active": 0,
			"max": int(b.get("max_active", 1)),
			"pip_color": Color(0.42, 0.94, 1.0) if is_aa else Color(0.36, 0.96, 0.66),
			"flash_timer": 0.0,
			"deny_flash_timer": 0.0,
		}
		var slot_idx := _build_slot_cards.size()
		_build_slot_cards.append(slot_info)
		pip_ctrl.draw.connect(_draw_build_pips.bind(slot_idx))

	# 右侧建造面板专属「结界封锁」半透能量锁罩（二阶段 1v1 单挑禁造兵建塔时直接封锁整栏，给玩家明确可视反馈）
	build_lock_overlay = Control.new()
	build_lock_overlay.name = "BuildLockOverlay"
	build_lock_overlay.anchor_left = 1.0
	build_lock_overlay.anchor_right = 1.0
	build_lock_overlay.anchor_top = 0.0
	build_lock_overlay.anchor_bottom = 0.0
	build_lock_overlay.offset_left = -286
	build_lock_overlay.offset_right = -16
	build_lock_overlay.offset_top = 188
	build_lock_overlay.offset_bottom = 626
	build_lock_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_lock_overlay.visible = false
	root.add_child(build_lock_overlay)

	build_lock_fx = Control.new()
	build_lock_fx.name = "BuildLockStripeFx"
	build_lock_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	build_lock_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_lock_fx.draw.connect(_draw_build_lock_overlay)
	build_lock_overlay.add_child(build_lock_fx)

	var lock_cc := CenterContainer.new()
	lock_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	lock_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_lock_overlay.add_child(lock_cc)

	var lock_badge := PanelContainer.new()
	lock_badge.name = "BuildLockBadge"
	lock_badge.custom_minimum_size = Vector2(236, 0)
	lock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_badge.add_theme_stylebox_override("panel", _make_tactical_style(Color(0.08, 0.03, 0.06, 0.94), Color(1.0, 0.34, 0.42, 0.95), Color(0.42, 0.90, 1.0), 6, 12, 10))
	lock_cc.add_child(lock_badge)

	var lock_vb := VBoxContainer.new()
	lock_vb.add_theme_constant_override("separation", 6)
	lock_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_badge.add_child(lock_vb)

	lbl_build_lock_title = UiKit.make_label("🔒 单挑结界封锁", 16, Color(1.0, 0.44, 0.46))
	lbl_build_lock_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_build_lock_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_vb.add_child(lbl_build_lock_title)

	lbl_build_lock_desc = UiKit.make_label("二阶段 1v1 荣耀对决进行中\n已封锁 [1~9] 造兵与防御塔部署", 12, Color(0.84, 0.94, 1.0))
	lbl_build_lock_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_build_lock_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_build_lock_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_vb.add_child(lbl_build_lock_desc)

func _draw_build_lock_overlay() -> void:
	if build_lock_fx == null or not build_lock_overlay.visible:
		return
	var sz := build_lock_fx.size
	var rect := Rect2(Vector2.ZERO, sz)
	var pulse := 0.5 + 0.5 * sin(_hud_clock * 5.2)
	build_lock_fx.draw_rect(rect, Color(0.04, 0.02, 0.05, 0.72))
	# 斜向能量封锁警示斜纹（清晰直观传达“此区域当前被结界封锁”）
	var stripe_col := Color(1.0, 0.24, 0.36, 0.14 + 0.08 * pulse)
	var step := 22.0
	var x := -sz.y
	while x < sz.x + sz.y:
		var p1 := Vector2(x, 0.0)
		var p2 := Vector2(x + sz.y, sz.y)
		build_lock_fx.draw_line(p1, p2, stripe_col, 4.0)
		x += step
	# 外圈赤红/冰蓝脉冲能量封锁框 + 四角加粗角标
	var bcol := Color(1.0, 0.30, 0.38, 0.76 + 0.24 * pulse)
	build_lock_fx.draw_rect(rect.grow(-1.0), bcol, false, 2.2)
	var ccol := Color(0.46, 0.94, 1.0, 0.85 + 0.15 * pulse)
	var clen := 18.0
	build_lock_fx.draw_line(Vector2(2, 2), Vector2(2 + clen, 2), ccol, 3.0)
	build_lock_fx.draw_line(Vector2(2, 2), Vector2(2, 2 + clen), ccol, 3.0)
	build_lock_fx.draw_line(Vector2(sz.x - 2, 2), Vector2(sz.x - 2 - clen, 2), ccol, 3.0)
	build_lock_fx.draw_line(Vector2(sz.x - 2, 2), Vector2(sz.x - 2, 2 + clen), ccol, 3.0)
	build_lock_fx.draw_line(Vector2(2, sz.y - 2), Vector2(2 + clen, sz.y - 2), ccol, 3.0)
	build_lock_fx.draw_line(Vector2(2, sz.y - 2), Vector2(2, sz.y - 2 - clen), ccol, 3.0)
	build_lock_fx.draw_line(Vector2(sz.x - 2, sz.y - 2), Vector2(sz.x - 2 - clen, sz.y - 2), ccol, 3.0)
	build_lock_fx.draw_line(Vector2(sz.x - 2, sz.y - 2), Vector2(sz.x - 2, sz.y - 2 - clen), ccol, 3.0)

func _draw_build_pips(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= _build_slot_cards.size():
		return
	var info: Dictionary = _build_slot_cards[slot_idx]
	var ctrl: Control = info.get("pip_ctrl", null)
	if not is_instance_valid(ctrl):
		return
	var w := ctrl.size.x
	var h := ctrl.size.y
	if bool(info.get("disabled", false)) or int(info.get("max", 0)) <= 0:
		ctrl.draw_rect(Rect2(0.0, 1.0, w, h - 2.0), Color(0.24, 0.08, 0.10, 0.90))
		ctrl.draw_line(Vector2(2.0, h * 0.5), Vector2(maxf(2.0, w - 2.0), h * 0.5), Color(0.86, 0.28, 0.30, 0.85), 1.5)
		return
	var max_n := maxi(1, int(info.get("max", 1)))
	var act_n := clampi(int(info.get("active", 0)), 0, max_n)
	var col: Color = info.get("pip_color", Color(0.36, 0.96, 0.66))
	if max_n <= 4:
		var gap := 3.0
		var pw := (w - gap * float(max_n - 1)) / float(max_n)
		for i in range(max_n):
			var rx := float(i) * (pw + gap)
			var c := col if i < act_n else Color(0.14, 0.22, 0.28, 0.88)
			ctrl.draw_rect(Rect2(rx, 0.5, pw, h - 1.0), c)
	else:
		ctrl.draw_rect(Rect2(0.0, 1.0, w, h - 2.0), Color(0.12, 0.20, 0.26, 0.90))
		var ratio := float(act_n) / float(max_n)
		if ratio > 0.0:
			ctrl.draw_rect(Rect2(0.0, 1.0, w * ratio, h - 2.0), col)

func flash_build_slot(build_id: String) -> void:
	for s_raw in _build_slot_cards:
		var s: Dictionary = s_raw
		if str(s.get("id", "")) == build_id:
			s["flash_timer"] = 0.60
			return

func flash_build_slot_denied(build_id: String) -> void:
	for s_raw in _build_slot_cards:
		var s: Dictionary = s_raw
		if str(s.get("id", "")) == build_id:
			s["deny_flash_timer"] = 0.55
			s["_last_sig"] = ""
			return

## 右下角极简弹药与姿态模块（与右边栏等宽 222px 垂直对齐）
func _build_bottom_right_ammo_panel() -> void:
	var right_panel := PanelContainer.new()
	right_panel.name = "AmmoCompactPanel"
	right_panel.add_theme_stylebox_override("panel", _make_tactical_style(Color(0.05, 0.09, 0.13, 0.88), Color(0.28, 0.48, 0.68), Color(0, 0, 0, 0), 6, 10, 7))
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_top = 1.0
	right_panel.anchor_bottom = 1.0
	right_panel.offset_left = -286
	right_panel.offset_right = -16
	right_panel.offset_top = -104
	right_panel.offset_bottom = -16
	right_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right_panel)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 4)
	right_panel.add_child(rvb)

	var top_r := HBoxContainer.new()
	rvb.add_child(top_r)
	lbl_stance = UiKit.make_label("站立机动", 11, Color(0.76, 0.88, 1.0))
	top_r.add_child(lbl_stance)
	lbl_weapon_name = UiKit.make_label("老兵冲锋步枪", 10, Color(0.65, 0.80, 0.90))
	lbl_weapon_name.name = "HudWeaponNameLabel"
	lbl_weapon_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_weapon_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_r.add_child(lbl_weapon_name)

	var mid_r := HBoxContainer.new()
	rvb.add_child(mid_r)
	lbl_reload_tag = UiKit.make_label("", 12, Color(0.48, 0.92, 1.0))
	lbl_reload_tag.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	mid_r.add_child(lbl_reload_tag)

	lbl_ammo = UiKit.make_label("36 / 288", 26, Color(1.0, 0.96, 0.88))
	lbl_ammo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mid_r.add_child(lbl_ammo)

	var bot_r := HBoxContainer.new()
	bot_r.add_theme_constant_override("separation", 6)
	rvb.add_child(bot_r)
	bar_ammo_reload = ProgressBar.new()
	bar_ammo_reload.custom_minimum_size = Vector2(0, 6)
	bar_ammo_reload.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_ammo_reload.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_ammo_reload.show_percentage = false
	bar_ammo_reload.max_value = 100.0
	bar_ammo_reload.value = 100.0
	_style_progress_bar(bar_ammo_reload, Color(0.96, 0.90, 0.72), Color(0.08, 0.14, 0.20, 0.92), 3)
	bot_r.add_child(bar_ammo_reload)
	var r_hint := UiKit.make_label("[R]", 10, Color(0.52, 0.76, 0.88))
	bot_r.add_child(r_hint)

## 左下角图标化技能冷却条（彻底取代旧版 7 行文字流水账）
func _build_bottom_left_skill_bar() -> void:
	skill_bar_ctrl = Control.new()
	skill_bar_ctrl.name = "SkillIconBar"
	skill_bar_ctrl.anchor_left = 0.0
	skill_bar_ctrl.anchor_right = 0.0
	skill_bar_ctrl.anchor_top = 1.0
	skill_bar_ctrl.anchor_bottom = 1.0
	skill_bar_ctrl.offset_left = 16
	skill_bar_ctrl.offset_right = 508
	skill_bar_ctrl.offset_top = -100
	skill_bar_ctrl.offset_bottom = -16
	skill_bar_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_bar_ctrl.draw.connect(_draw_skill_bar)
	root.add_child(skill_bar_ctrl)

func _build_subtitle_and_prompt() -> void:
	subtitle_panel = PanelContainer.new()
	subtitle_panel.add_theme_stylebox_override("panel", _make_tactical_style(Color(0.04, 0.07, 0.11, 0.86), Color(0.72, 0.56, 0.24), Color(0.96, 0.78, 0.36), 5, 14, 6))
	subtitle_panel.anchor_left = 0.5
	subtitle_panel.anchor_right = 0.5
	subtitle_panel.anchor_top = 0.0
	subtitle_panel.anchor_bottom = 0.0
	subtitle_panel.offset_left = -268
	subtitle_panel.offset_right = 268
	subtitle_panel.offset_top = 16
	subtitle_panel.offset_bottom = 60
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.visible = false
	root.add_child(subtitle_panel)

	lbl_subtitle = UiKit.make_label("", 13, Color(1.0, 0.95, 0.82))
	lbl_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_panel.add_child(lbl_subtitle)

	prompt_panel = UiKit.make_panel(Color(0.08, 0.11, 0.16, 0.88), Color(1.0, 0.82, 0.32))
	prompt_panel.anchor_left = 0.5
	prompt_panel.anchor_right = 0.5
	prompt_panel.anchor_top = 0.68
	prompt_panel.anchor_bottom = 0.68
	prompt_panel.offset_left = -210
	prompt_panel.offset_right = 210
	prompt_panel.offset_top = 0
	prompt_panel.offset_bottom = 42
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_panel.visible = false
	root.add_child(prompt_panel)

	lbl_prompt = UiKit.make_label("[E] 交互", 14, UiKit.COL_GOLD)
	lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_panel.add_child(lbl_prompt)

	# 底部居中已释放，炮台放置横幅独享底部中轴极简提示带
	placement_panel = UiKit.make_panel(Color(0.05, 0.12, 0.10, 0.92), Color(0.32, 0.96, 0.62))
	placement_panel.name = "TowerPlacementBanner"
	placement_panel.anchor_left = 0.5
	placement_panel.anchor_right = 0.5
	placement_panel.anchor_top = 1.0
	placement_panel.anchor_bottom = 1.0
	placement_panel.offset_left = -280
	placement_panel.offset_right = 280
	placement_panel.offset_top = -62
	placement_panel.offset_bottom = -20
	placement_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	placement_panel.visible = false
	root.add_child(placement_panel)

	lbl_placement = UiKit.make_label("", 13, Color(0.42, 1.0, 0.70))
	lbl_placement.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_placement.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	placement_panel.add_child(lbl_placement)

func _build_pause_overlay() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.name = "PauseOverlay"
	pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.color = Color(0.02, 0.03, 0.06, 0.72)
	pause_overlay.visible = false
	root.add_child(pause_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.add_child(cc)

	var box := UiKit.make_panel(Color(0.07, 0.09, 0.13, 0.96), Color(0.88, 0.64, 0.26))
	box.custom_minimum_size = Vector2(440, 0)
	cc.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	box.add_child(vb)

	var title := UiKit.make_label("列传行动已暂停", 24, UiKit.COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sens_lbl := UiKit.make_label("鼠标镜头灵敏度", 13, UiKit.COL_TEXT)
	vb.add_child(sens_lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0008
	slider.max_value = 0.0065
	slider.step = 0.0002
	slider.value = ChroniclesProgress.mouse_sensitivity()
	slider.value_changed.connect(func(v: float): sensitivity_changed.emit(v))
	vb.add_child(slider)

	var color_row := HBoxContainer.new()
	color_row.add_theme_constant_override("separation", 8)
	var color_lbl := UiKit.make_label("阵营涂装色", 13, UiKit.COL_TEXT)
	color_row.add_child(color_lbl)
	var color_picker := HouseColor.menu_picker()
	color_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_row.add_child(color_picker)
	vb.add_child(color_row)

	var controls_tip := UiKit.make_label(
		"WASD 移动 · Space 跳跃 · Shift 冲刺 · Ctrl 滑铲 · Alt/V 翻滚闪避\n左键射击 · 右键精瞄 · R 换弹 · G 投掷起义燃烧瓶 · X 肾上腺素超载 · 被动寻敌（交火即标出 · 久未见敌自动追踪）\nQ / C 切换「金鳞战垒」卧倒开盾与起身破盾 · F 锅盖近战/弹反（反弹炮弹/弹幕及任何激光） · H 喝热汤\n旋转建造盘：按住 Tab 或鼠标中键拖动并松开即建（或轻点 Tab / 中键切出保持 · 滚轮旋转 · 左键确认 · 右键/Esc/Tab/中键取消 · 附带战术慢动作）\n快捷键建造：[1]哨戒炮 [2]防空炮 [3]磁暴线圈 [8]磁能反应炉（左键放置 / 滚轮旋转 / 右键或Esc取消）\n快捷键伞兵：[4]动员兵 [5]防空兵 [6]磁暴兵 [7]犀牛坦克 [9]磁暴坦克（运输机空投 4 秒开伞着陆）",
		12,
		UiKit.COL_DIM
	)
	controls_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(controls_tip)

	var b_resume := UiKit.make_button("继续战斗", 16)
	b_resume.pressed.connect(func(): resume_requested.emit())
	vb.add_child(b_resume)

	var b_restart := UiKit.make_button("重新开始本章", 15)
	b_restart.pressed.connect(func(): restart_requested.emit())
	vb.add_child(b_restart)

	var b_hub := UiKit.make_button("返回英雄列传大厅", 15)
	b_hub.pressed.connect(func(): return_hub_requested.emit())
	vb.add_child(b_hub)

func _build_result_overlay() -> void:
	result_overlay = ColorRect.new()
	result_overlay.name = "ResultOverlay"
	result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_overlay.color = Color(0.02, 0.03, 0.06, 0.80)
	result_overlay.visible = false
	root.add_child(result_overlay)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_overlay.add_child(cc)

	var box := UiKit.make_panel(Color(0.08, 0.09, 0.13, 0.96), Color(0.95, 0.72, 0.28))
	box.custom_minimum_size = Vector2(480, 0)
	cc.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	box.add_child(vb)

	result_title = UiKit.make_label("守卫成功！", 28, UiKit.COL_GOLD)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(result_title)

	result_body = UiKit.make_label("", 15, UiKit.COL_TEXT)
	result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(result_body)

	result_reward_row = HBoxContainer.new()
	result_reward_row.alignment = BoxContainer.ALIGNMENT_CENTER
	result_reward_row.add_theme_constant_override("separation", 18)
	vb.add_child(result_reward_row)

	result_garden_btn = UiKit.make_button("前往「后花园」安排入驻", 15)
	result_garden_btn.name = "ResultOpenGardenButton"
	result_garden_btn.visible = false
	result_garden_btn.pressed.connect(func(): open_garden_requested.emit())
	vb.add_child(result_garden_btn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	var b_retry := UiKit.make_button("再战一局", 16)
	b_retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_retry.pressed.connect(func(): restart_requested.emit())
	row.add_child(b_retry)

	var b_back := UiKit.make_button("返回列传大厅", 16)
	b_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_back.pressed.connect(func(): return_hub_requested.emit())
	row.add_child(b_back)

func show_subtitle(text: String, duration: float = 4.5) -> void:
	lbl_subtitle.text = text
	subtitle_panel.visible = not text.is_empty()
	subtitle_timer = duration

func set_prompt(text: String) -> void:
	lbl_prompt.text = text
	prompt_panel.visible = not text.is_empty()

func flash_hitmarker(is_kill: bool = false) -> void:
	hitmarker_timer = 0.22 if is_kill else 0.13
	hitmarker_kill = is_kill

func flash_damage() -> void:
	damage_flash = 0.45

func flash_heal() -> void:
	heal_flash = 0.42

## 触发战地肾上腺素（过载）瞬间速度冲击波与屏幕四周速度线疾速光效
func trigger_overdrive_burst() -> void:
	overdrive_burst_flash = 1.0
	overdrive_fx_intensity = maxf(overdrive_fx_intensity, 0.72)
	overdrive_fx_active = true
	if overdrive_speed_fx != null and overdrive_fx_mat != null:
		overdrive_fx_mat.set_shader_parameter("intensity", overdrive_fx_intensity)
		overdrive_fx_mat.set_shader_parameter("burst", overdrive_burst_flash)
		overdrive_fx_mat.set_shader_parameter("fx_time", _hud_clock)
		var show_now := not pause_overlay.visible and not result_overlay.visible and not transition_overlay.visible
		overdrive_speed_fx.visible = show_now

func set_paused(paused: bool) -> void:
	pause_overlay.visible = paused

func show_result(won: bool, summary: Dictionary) -> void:
	result_overlay.visible = true
	var diff_name := str(summary.get("difficulty_name", "标准"))
	result_title.text = "守卫胜利 · 评级 %s" % str(summary.get("rank", "A")) if won else "电台失守 · 列传中断"
	result_title.add_theme_color_override("font_color", UiKit.COL_GOLD if won else Color(0.98, 0.36, 0.32))
	var sec := float(summary.get("elapsed", 0.0))
	var mm := int(sec) / 60
	var ss := int(sec) % 60
	var is_diff_first := bool(summary.get("first_clear", false))
	var is_chapter_first := bool(summary.get("chapter_first_clear", false))
	var bonus_lower_names: Array = summary.get("bonus_lower_names", [])
	var extra_note := ""
	if won and is_diff_first:
		if not bonus_lower_names.is_empty():
			var lower_str := "、".join(PackedStringArray(bonus_lower_names))
			extra_note = "\n★ [%s难度] 首次通关并同步解锁低难度「%s」！合计领取首通奖励：军需券 +%d · 战略核心 +%d" % [
				diff_name,
				lower_str,
				int(summary.get("first_credits", 0)),
				int(summary.get("first_cores", 0)),
			]
		else:
			extra_note = "\n★ [%s难度] 首次通关奖励：军需券 +%d · 战略核心 +%d（每难度限领 1 次）" % [
				diff_name,
				int(summary.get("first_credits", 0)),
				int(summary.get("first_cores", 0)),
			]
		if is_chapter_first:
			extra_note += "\n★ 首次通关凯旋特权：后花园每小时产出升至 ×1.50~×1.75、离线挂机上限永久 +2h，并点亮 3D 红星凯旋纪念碑！"
	elif won:
		extra_note = "\n• [%s难度] 首次通关奖励已领取，重复通关不再发放货币（仍更新最高评级、战绩与列传物件收集）。" % diff_name
	else:
		extra_note = "\n• 仅首次通关对应难度发放奖励，本次未通关无货币奖励。"
	if ChroniclesProgress.is_boss_codex_unlocked("elena_voss"):
		extra_note += "\n★ 支线百科更新：已收录第四幕 Boss 驾驶员「艾琳娜·沃斯」无线电单挑实录与密卷（主菜单 → 支线百科 → 列传宿敌）！"
	result_body.text = (
		"章节：%s  [%s难度]  ·  推进幕数 %d / %d\n"
		+ "作战用时：%02d:%02d   |   综合得分：%d\n"
		+ "击退敌军：%d 名   |   金鳞破盾清场：%d 次\n"
		+ "龙卫截空驰援：%d 次   |   收集列传物件：%d / %d\n"
		+ "阵地完好度：%d%%%s\n\n"
		+ "%s"
	) % [
		str(summary.get("chapter_title", "第一章 · 炉边的回音")),
		diff_name,
		int(summary.get("zones_completed", 1)),
		int(summary.get("zones_total", 3)),
		mm, ss,
		int(summary.get("score", 0)),
		int(summary.get("kills", 0)),
		int(summary.get("shield_bursts", 0)),
		int(summary.get("flak_triggers", 0)),
		int(summary.get("collectibles_count", 0)),
		int(summary.get("collectibles_total", 3)),
		int(round(float(summary.get("radio_ratio", 0.0)) * 100.0)),
		extra_note,
		"“锅我背着，天启车队到渡口了——大伙儿收家伙，回营开饭！”" if won else "“别急，锅还在，热汤还没凉。重整阵地再来一次！”"
	]
	if result_reward_row != null:
		for c in result_reward_row.get_children():
			result_reward_row.remove_child(c)
			c.queue_free()
		const CostIcon = preload("res://scripts/ui/resource_cost_icon.gd")
		var rw_cr := int(summary.get("reward_credits", 0))
		var rw_co := int(summary.get("reward_cores", 0))
		if won and is_diff_first and (rw_cr > 0 or rw_co > 0):
			var title_prefix := "[%s+低难度] 首通合计：" % diff_name if not bonus_lower_names.is_empty() else "[%s] 首通奖励：" % diff_name
			result_reward_row.add_child(UiKit.make_label(title_prefix, 14, UiKit.COL_GOLD))
			CostIcon.balance_label(result_reward_row, "credits", "军需券 +%d" % rw_cr, 15, UiKit.COL_OK)
			CostIcon.balance_label(result_reward_row, "cores", "战略核心 +%d" % rw_co, 15, UiKit.COL_GOLD)
		elif won:
			result_reward_row.add_child(UiKit.make_label("[%s难度] 首通奖励已领取（重复通关无货币奖励）" % diff_name, 13, UiKit.COL_DIM))
		else:
			result_reward_row.add_child(UiKit.make_label("未通关 · 仅首次通关对应难度发放奖励", 13, UiKit.COL_DIM))
	if result_garden_btn != null:
		result_garden_btn.visible = won

func update_hud(dt: float, state: Dictionary) -> void:
	_hud_clock += maxf(0.0, dt)
	if subtitle_timer > 0.0:
		subtitle_timer = maxf(0.0, subtitle_timer - dt)
		if subtitle_timer <= 0.0:
			subtitle_panel.visible = false

	if hitmarker_timer > 0.0:
		hitmarker_timer = maxf(0.0, hitmarker_timer - dt)
	if damage_flash > 0.0:
		damage_flash = maxf(0.0, damage_flash - dt * 1.4)
	damage_vignette.color.a = clampf(damage_flash * 0.55, 0.0, 0.35)
	if heal_flash > 0.0:
		heal_flash = maxf(0.0, heal_flash - dt * 1.5)
	heal_vignette.color.a = clampf(heal_flash * 0.45, 0.0, 0.24)

	var shield_hp := float(state.get("shield_hp", 0.0))
	var shield_max := maxf(1.0, float(state.get("shield_max", 120.0)))
	shield_vignette.color.a = 0.06 if shield_hp > 0.0 else 0.0

	# 战地肾上腺素过载：全屏边缘速度线平滑淡入/动态冲刺/收尾闪烁与自动隐藏
	var od_timer_hud := float(state.get("overdrive_timer", 0.0))
	var od_active_now := od_timer_hud > 0.0
	if od_active_now:
		overdrive_fx_intensity = 1.0 if dt <= 0.0 else minf(1.0, overdrive_fx_intensity + dt * 5.8)
	else:
		overdrive_fx_intensity = 0.0 if dt <= 0.0 else maxf(0.0, overdrive_fx_intensity - dt * 3.4)
	if overdrive_burst_flash > 0.0:
		overdrive_burst_flash = maxf(0.0, overdrive_burst_flash - dt * 2.4)
	overdrive_fx_active = od_active_now or overdrive_fx_intensity > 0.002
	if overdrive_speed_fx != null:
		var show_od_fx := overdrive_fx_intensity > 0.002 and not pause_overlay.visible and not result_overlay.visible and not transition_overlay.visible
		overdrive_speed_fx.visible = show_od_fx
		if show_od_fx and overdrive_fx_mat != null:
			var vs_od := root.size if (root != null and root.size.y > 1.0) else Vector2(1600.0, 900.0)
			var od_speed_boost := clampf(float(state.get("overdrive_speed_boost", 0.0)), 0.0, 1.0)
			var od_ending := clampf(1.0 - od_timer_hud / 1.2, 0.0, 1.0) if (od_active_now and od_timer_hud < 1.2) else 0.0
			overdrive_fx_mat.set_shader_parameter("intensity", overdrive_fx_intensity)
			overdrive_fx_mat.set_shader_parameter("burst", overdrive_burst_flash)
			overdrive_fx_mat.set_shader_parameter("speed_boost", od_speed_boost)
			overdrive_fx_mat.set_shader_parameter("fx_time", _hud_clock)
			overdrive_fx_mat.set_shader_parameter("aspect", vs_od.x / maxf(1.0, vs_od.y))
			overdrive_fx_mat.set_shader_parameter("ending_pulse", od_ending)

	# 1. 左上角精简目标卡（仅文本变更时写入，避免每帧触发 Control 布局重排）
	var act_lbl := str(state.get("act_label", "[1/3] 第一幕"))
	var ch_txt := "%s · %s" % [act_lbl.get_slice("·", 0).strip_edges(), str(state.get("difficulty_name", "标准"))]
	if ch_txt != _last_chapter_key:
		_last_chapter_key = ch_txt
		lbl_chapter.text = ch_txt
	var obj_txt := "◆ " + str(state.get("objective", ""))
	if obj_txt != _last_objective_key:
		_last_objective_key = obj_txt
		lbl_objective.text = obj_txt
	var wave_txt := str(state.get("wave_label", ""))
	if wave_txt != _last_wave_key:
		_last_wave_key = wave_txt
		lbl_wave.text = wave_txt

	var has_radio := bool(state.get("has_radio", true))
	if lbl_radio.visible != has_radio:
		lbl_radio.visible = has_radio
	if bar_radio.visible != has_radio:
		bar_radio.visible = has_radio
	if has_radio:
		var radio_hp := float(state.get("radio_hp", 1200.0))
		var radio_max := maxf(1.0, float(state.get("radio_max", 1200.0)))
		if absf(bar_radio.max_value - radio_max) > 0.01:
			bar_radio.max_value = radio_max
		if absf(bar_radio.value - radio_hp) > 0.01:
			bar_radio.value = radio_hp
		var rad_txt := "%s  %d / %d" % [str(state.get("objective_name", "野战电台")), ceili(radio_hp), int(radio_max)]
		if rad_txt != _last_radio_key:
			_last_radio_key = rad_txt
			lbl_radio.text = rad_txt

	if boss_panel != null:
		var boss_name := str(state.get("boss_name", ""))
		var boss_hp := float(state.get("boss_hp", 0.0))
		var boss_max := maxf(1.0, float(state.get("boss_max", 1.0)))
		var show_boss := not boss_name.is_empty() and boss_hp > 0.0
		boss_panel.visible = show_boss
		if show_boss:
			var b_ratio := clampf(boss_hp / boss_max, 0.0, 1.0)
			if _boss_last_name != boss_name:
				_boss_last_name = boss_name
				_boss_hp_trail = b_ratio
			elif _boss_hp_trail < b_ratio:
				_boss_hp_trail = b_ratio
			else:
				_boss_hp_trail = maxf(b_ratio, _boss_hp_trail - dt * 0.32)
			lbl_boss.text = "★ BOSS：%s  %d / %d" % [boss_name, ceili(boss_hp), int(boss_max)]
			bar_boss.max_value = boss_max
			bar_boss.value = boss_hp
			_boss_state = {
				"name": boss_name,
				"hp": boss_hp,
				"max_hp": boss_max,
				"ratio": b_ratio,
				"trail": _boss_hp_trail,
				"phase": int(state.get("boss_phase", 1)),
				"form": int(state.get("boss_form", 1)),
				"bars_total": int(state.get("boss_bars_total", 1)),
				"cutscene": bool(state.get("boss_cutscene", false)),
				"phase_label": str(state.get("boss_phase_label", "")),
				"armor_label": str(state.get("boss_armor_label", "")),
				"charge_ratio": float(state.get("boss_charge_ratio", 0.0)),
				"telegraph": str(state.get("boss_telegraph", "")),
				"shielded": bool(state.get("boss_shielded", false)),
				"duel_1v1": bool(state.get("boss_duel_1v1", false)),
				"counter_focus": float(state.get("boss_counter_focus", 0.0)),
				"alive_towers": int(state.get("boss_alive_towers", 0)),
				"is_major": bool(state.get("is_major_boss", false)),
			}
			if boss_bar_ctrl != null:
				boss_bar_ctrl.queue_redraw()
		else:
			_boss_last_name = ""
			_boss_hp_trail = 1.0
		# 窄屏（如 1280×720）顶部显示超宽大 Boss 血条时，自动将左上精简任务卡下移让位，彻底杜绝遮挡
		if top_left_panel != null:
			var vp_w := get_viewport().get_visible_rect().size.x if get_viewport() != null else 1280.0
			var need_shift := show_boss and vp_w < 1680.0
			top_left_panel.position.y = lerpf(top_left_panel.position.y, 102.0 if need_shift else 16.0, minf(1.0, dt * 12.0))

	var boss_cutscene := bool(state.get("boss_cutscene", false)) and not pause_overlay.visible and not result_overlay.visible
	if boss_cutscene_top_bar != null and boss_cutscene_top_bar.visible != boss_cutscene:
		boss_cutscene_top_bar.visible = boss_cutscene
	if boss_cutscene_bot_bar != null and boss_cutscene_bot_bar.visible != boss_cutscene:
		boss_cutscene_bot_bar.visible = boss_cutscene
	if boss_dialogue_panel != null:
		var bdlg: Dictionary = state.get("boss_dialogue", {})
		var show_dlg := not bdlg.is_empty() and not str(bdlg.get("text", "")).is_empty() and not pause_overlay.visible and not result_overlay.visible
		if boss_dialogue_panel.visible != show_dlg:
			boss_dialogue_panel.visible = show_dlg
		if boss_dialogue_hint != null:
			boss_dialogue_hint.visible = show_dlg and boss_cutscene
		if show_dlg:
			# 过场对话模式下把对话面板居中偏下移出大视野并加宽强化戏剧感；日常无线电对话停在顶部大血条下方不挡准星
			boss_dialogue_panel.offset_top = 136 if boss_cutscene else 108
			boss_dialogue_panel.offset_bottom = 248 if boss_cutscene else 204
			var d_key := "%s|%s|%s" % [str(bdlg.get("pilot_id", "")), str(bdlg.get("role", "pilot")), str(bdlg.get("text", ""))]
			if d_key != _last_boss_dialogue_key:
				_last_boss_dialogue_key = d_key
				var is_hero_line := str(bdlg.get("role", "pilot")) == "hero"
				var spk := str(bdlg.get("speaker", "折光师 · 艾琳娜"))
				boss_dialogue_speaker.text = ("🔥 战地回应 · %s" % spk) if is_hero_line else ("📡 加密公频 · %s" % spk)
				boss_dialogue_speaker.add_theme_color_override("font_color", Color(1.0, 0.82, 0.42) if is_hero_line else Color(0.48, 0.94, 1.0))
				boss_dialogue_text.text = "“%s”" % str(bdlg.get("text", ""))
				if is_hero_line:
					boss_dialogue_portrait.texture = preload("res://scripts/ui/hero_portraits.gd").texture("E2")
				else:
					boss_dialogue_portrait.texture = ChroniclesBossPilots.portrait_texture(str(bdlg.get("pilot_id", "elena_voss")))
		else:
			_last_boss_dialogue_key = ""

	var score_txt := "☠ %d · ★ %d/%d · %d" % [
		int(state.get("kills", 0)),
		int(state.get("collectibles_count", 0)),
		int(state.get("collectibles_total", 3)),
		int(state.get("score", 0)),
	]
	if score_txt != _last_score_key:
		_last_score_key = score_txt
		lbl_score.text = score_txt

	# 2. 炮台选点放置横幅
	var pl: Dictionary = state.get("placement", {})
	placement_active = bool(pl.get("active", false))
	placement_valid = bool(pl.get("valid", false))
	if placement_panel != null and lbl_placement != null:
		if placement_panel.visible != placement_active:
			placement_panel.visible = placement_active
		if placement_active:
			var pname := str(pl.get("name", "防御塔"))
			var pcost := int(pl.get("cost", 0))
			var ppdelta := int(pl.get("power_delta", 0))
			var pinfo := (" · 供+%d⚡" % ppdelta) if ppdelta > 0 else ((" · 耗%d⚡" % (-ppdelta)) if ppdelta < 0 else "")
			if placement_valid:
				lbl_placement.text = "【可放置 · %s (%d%s)】左键部署 · 滚轮旋转 · 右键/Esc 取消" % [pname, pcost, pinfo]
				lbl_placement.add_theme_color_override("font_color", Color(0.40, 1.0, 0.68))
			else:
				var preason := str(pl.get("reason", "位置不可用"))
				lbl_placement.text = "【不可放置 · %s】%s · 右键/Esc 取消" % [pname, preason]
				lbl_placement.add_theme_color_override("font_color", Color(1.0, 0.45, 0.36))

	# 3. 右侧红警风战地建造侧边栏（补给 + 阵地电力状态，带脏检测）
	var scrap_val := int(state.get("field_scrap", 0))
	if lbl_scrap != null and scrap_val != _last_scrap_val:
		_last_scrap_val = scrap_val
		lbl_scrap.text = "⚙ %d" % scrap_val
	var pwr: Dictionary = state.get("power", {})
	var pwr_used := int(pwr.get("consumed", 0))
	var pwr_prod := int(pwr.get("produced", 150))
	var pwr_avail := int(pwr.get("available", pwr_prod - pwr_used))
	var pwr_low := bool(pwr.get("low_power", false))
	var pwr_sig := "%d|%d|%d|%d" % [pwr_used, pwr_prod, pwr_avail, 1 if pwr_low else 0]
	if pwr_sig != _last_power_key:
		_last_power_key = pwr_sig
		if lbl_power != null:
			if pwr_low:
				lbl_power.text = "⚡ 断电 %d/%d!" % [pwr_used, pwr_prod]
				lbl_power.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
			elif pwr_avail < 25:
				lbl_power.text = "⚡ %d/%d (满载)" % [pwr_used, pwr_prod]
				lbl_power.add_theme_color_override("font_color", Color(1.0, 0.76, 0.28))
			else:
				lbl_power.text = "⚡ %d/%d (余%d)" % [pwr_used, pwr_prod, pwr_avail]
				lbl_power.add_theme_color_override("font_color", Color(0.46, 0.98, 0.68))
		if lbl_power_icon != null:
			lbl_power_icon.add_theme_color_override("font_color", Color(1.0, 0.32, 0.28) if pwr_low else (Color(1.0, 0.80, 0.28) if pwr_avail < 25 else Color(0.46, 0.98, 0.68)))
		if ra2_power_bar != null:
			ra2_power_bar.set_power(float(pwr_prod), float(pwr_used))
			if pwr_low:
				ra2_power_bar.tooltip_text = "低电量！耗电 %d / 供电 %d（缺口 %d），全部防御塔离线，按 [8] 补建磁能反应炉" % [pwr_used, pwr_prod, pwr_used - pwr_prod]
			else:
				ra2_power_bar.tooltip_text = "阵地电量：耗电 %d / 供电 %d（余量 +%d）" % [pwr_used, pwr_prod, pwr_avail]
	var build_locked := bool(state.get("build_locked", false))
	_build_locked_state = build_locked
	if build_lock_overlay != null:
		var show_lock := build_locked and not pause_overlay.visible and not result_overlay.visible
		if build_lock_overlay.visible != show_lock:
			build_lock_overlay.visible = show_lock
		if show_lock:
			var lock_reason := str(state.get("build_lock_reason", ""))
			if lbl_build_lock_desc != null and not lock_reason.is_empty():
				lbl_build_lock_desc.text = lock_reason
			if build_lock_fx != null:
				build_lock_fx.queue_redraw()
	var items: Array = state.get("build_bar", [])
	_build_wheel_items = items
	_build_wheel_scrap = scrap_val
	_build_wheel_power = pwr
	var bw_in: Dictionary = state.get("build_wheel", {})
	_build_wheel_state = bw_in
	var bw_open := bool(bw_in.get("open", false)) and not build_locked and not pause_overlay.visible and not result_overlay.visible and not transition_overlay.visible
	var bw_target := 1.0 if bw_open else 0.0
	var bw_rate := 10.5 if bw_open else 12.5
	_build_wheel_open_anim = move_toward(_build_wheel_open_anim, bw_target, maxf(0.0, dt) * bw_rate)
	build_wheel_visible_now = _build_wheel_open_anim > 0.01
	if build_wheel_visible_now:
		_build_wheel_ring_angle = wrapf(_build_wheel_ring_angle + maxf(0.0, dt) * 0.45, 0.0, TAU)
		var spin_target := float(bw_in.get("spin_steps", 0.0)) * (TAU / maxf(1.0, float(ChroniclesCatalog.PLAYER_BUILDABLES.size())))
		_build_wheel_spin_visual = lerpf(_build_wheel_spin_visual, spin_target, clampf(maxf(0.0, dt) * 14.0, 0.0, 1.0))
		var sel_idx := int(bw_in.get("selected_index", -1))
		var cvec: Vector2 = bw_in.get("cursor_vec", Vector2.ZERO)
		var target_ptr := _build_wheel_pointer_angle
		if cvec.length() >= 6.0:
			target_ptr = atan2(cvec.y, cvec.x)
		elif sel_idx >= 0 and ChroniclesCatalog.PLAYER_BUILDABLES.size() > 0:
			target_ptr = -PI * 0.5 + (float(sel_idx) / float(ChroniclesCatalog.PLAYER_BUILDABLES.size())) * TAU
		_build_wheel_pointer_angle = lerp_angle(_build_wheel_pointer_angle, target_ptr, clampf(maxf(0.0, dt) * 20.0, 0.0, 1.0))
	if build_wheel_ctrl != null:
		if build_wheel_ctrl.visible != build_wheel_visible_now:
			build_wheel_ctrl.visible = build_wheel_visible_now
		if build_wheel_visible_now:
			build_wheel_ctrl.queue_redraw()
	for i in mini(items.size(), _build_slot_cards.size()):
		var it: Dictionary = items[i]
		var card: Dictionary = _build_slot_cards[i]
		var act := int(it.get("active", 0))
		var is_disabled := bool(it.get("disabled", false))
		var mx := 0 if is_disabled else maxi(1, int(it.get("max", 1)))
		var cost := int(it.get("cost", 0))
		var pdelta := int(it.get("power_delta", card.get("power_delta", 0)))
		var power_ok := bool(it.get("power_ok", true))
		var is_sel := bool(it.get("selected", false)) and not build_locked and not is_disabled
		var affordable := bool(it.get("affordable", false))
		var maxed := (not is_disabled) and (act >= mx)
		var can_buy := (not is_disabled) and affordable and power_ok and not maxed and not build_locked
		var prev_ft := float(card.get("flash_timer", 0.0))
		var ft := maxf(0.0, prev_ft - dt)
		card["flash_timer"] = ft
		var prev_df := float(card.get("deny_flash_timer", 0.0))
		var df_t := maxf(0.0, prev_df - dt)
		card["deny_flash_timer"] = df_t
		card["active"] = act
		card["max"] = mx
		card["disabled"] = is_disabled
		var is_pwr := bool(card.get("is_pwr", false))
		var missing := maxi(0, cost - scrap_val) if (not is_disabled and not can_buy and not build_locked and not maxed and not is_sel and ft <= 0.0) else 0
		var disabled_icon := (not build_locked) and is_disabled
		var no_money_icon := (not build_locked) and (not is_disabled) and (not maxed) and (not is_sel) and (ft <= 0.0) and (not affordable)
		var no_power_icon := (not build_locked) and (not is_disabled) and (not maxed) and (not is_sel) and (ft <= 0.0) and affordable and (not power_ok)
		var mode_id := 7 if build_locked else (9 if is_disabled else (8 if df_t > 0.0 else (1 if ft > 0.0 else (2 if is_sel else (3 if maxed else (4 if can_buy else (5 if (affordable and not power_ok) else 6)))))))
		var pwr_warn := 1 if (is_pwr and (pwr_low or pwr_avail < 25)) else 0
		var card_sig := "%d|%d|%d|%d|%d|%d|%d|%d|%d|%d" % [mode_id, act, mx, cost, missing, 1 if placement_valid else 0, pwr_warn, 1 if no_money_icon else 0, 1 if no_power_icon else 0, 1 if (is_disabled and df_t > 0.0) else 0]
		if ft <= 0.0 and prev_ft <= 0.0 and df_t <= 0.0 and prev_df <= 0.0 and str(card.get("_last_sig", "")) == card_sig:
			continue
		card["_last_sig"] = card_sig

		var ptag := (" · ⚡+%d" % pdelta) if pdelta > 0 else ((" · ⚡%d" % pdelta) if pdelta < 0 else "")
		var style: StyleBoxFlat = card.style
		var kstyle: StyleBoxFlat = card.key_style
		var key_lbl: Label = card.key_lbl
		var icon_rect: TextureRect = card.get("icon_rect", null)
		var icon_status_bg: ColorRect = card.get("icon_status_bg", null)
		var icon_status_lbl: Label = card.get("icon_status_lbl", null)
		var name_lbl: Label = card.name_lbl
		var cost_lbl: Label = card.cost_lbl
		var count_lbl: Label = card.count_lbl
		var is_aa := bool(card.get("is_aa", false))

		if icon_rect != null:
			if build_locked:
				icon_rect.modulate = Color(0.32, 0.36, 0.44, 0.62)
			elif is_disabled:
				icon_rect.modulate = Color(0.76, 0.30, 0.32, 0.88) if df_t > 0.0 else Color(0.38, 0.34, 0.38, 0.68)
			elif df_t > 0.0:
				icon_rect.modulate = Color(1.0, 0.42, 0.42, 0.96)
			elif ft > 0.0:
				icon_rect.modulate = Color(1.18, 1.10, 0.86, 1.0)
			elif is_sel or can_buy:
				icon_rect.modulate = Color(1.0, 1.0, 1.0, 1.0)
			elif no_money_icon:
				icon_rect.modulate = Color(0.56, 0.42, 0.44, 0.86)
			elif not power_ok:
				icon_rect.modulate = Color(0.82, 0.56, 0.44, 0.88)
			else:
				icon_rect.modulate = Color(0.54, 0.58, 0.64, 0.84)

		# Cameo 图标上的「禁建 / 没钱 / 缺电」醒目底条角标
		if icon_status_bg != null and icon_status_lbl != null:
			if disabled_icon:
				icon_status_bg.visible = true
				icon_status_lbl.visible = true
				icon_status_bg.color = Color(0.88, 0.12, 0.14, 0.98) if df_t > 0.0 else Color(0.54, 0.10, 0.14, 0.94)
				icon_status_lbl.text = "禁建!" if df_t > 0.0 else "禁建"
				icon_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
			elif no_money_icon:
				icon_status_bg.visible = true
				icon_status_lbl.visible = true
				icon_status_bg.color = Color(0.88, 0.12, 0.14, 0.98) if df_t > 0.0 else Color(0.64, 0.08, 0.12, 0.94)
				icon_status_lbl.text = "没钱!" if df_t > 0.0 else "没钱"
				icon_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82) if df_t > 0.0 else Color(1.0, 0.92, 0.90))
			elif no_power_icon:
				icon_status_bg.visible = true
				icon_status_lbl.visible = true
				icon_status_bg.color = Color(0.76, 0.34, 0.06, 0.96) if df_t > 0.0 else Color(0.54, 0.24, 0.05, 0.94)
				icon_status_lbl.text = "缺电!" if df_t > 0.0 else "缺电"
				icon_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
			else:
				icon_status_bg.visible = false
				icon_status_lbl.visible = false

		if build_locked:
			# 二阶段 1v1 单挑结界封锁态：整卡暗红锁死，明示暂禁招兵建塔
			style.bg_color = Color(0.08, 0.04, 0.07, 0.72)
			style.border_color = Color(0.62, 0.22, 0.28, 0.82)
			style.border_width_left = 2
			kstyle.bg_color = Color(0.14, 0.06, 0.09, 0.86)
			kstyle.border_color = Color(0.68, 0.26, 0.32)
			key_lbl.add_theme_color_override("font_color", Color(0.76, 0.42, 0.46))
			name_lbl.add_theme_color_override("font_color", Color(0.52, 0.54, 0.60))
			cost_lbl.text = "🔒 单挑封锁"
			cost_lbl.add_theme_color_override("font_color", Color(0.92, 0.42, 0.46))
			count_lbl.text = "已锁"
			count_lbl.add_theme_color_override("font_color", Color(0.76, 0.36, 0.42))
		elif is_disabled:
			# 最高难度禁建态（绝境难度禁止建造防御塔；误按时瞬闪亮红提示）
			style.bg_color = Color(0.28, 0.06, 0.08, 0.94) if df_t > 0.0 else Color(0.09, 0.04, 0.06, 0.76)
			style.border_color = Color(1.0, 0.28, 0.26) if df_t > 0.0 else Color(0.56, 0.18, 0.22, 0.84)
			style.border_width_left = 4 if df_t > 0.0 else 2
			kstyle.bg_color = Color(0.42, 0.08, 0.10, 0.96) if df_t > 0.0 else Color(0.15, 0.06, 0.08, 0.86)
			kstyle.border_color = Color(1.0, 0.34, 0.30) if df_t > 0.0 else Color(0.64, 0.22, 0.26)
			key_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.82) if df_t > 0.0 else Color(0.74, 0.42, 0.44))
			name_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.84) if df_t > 0.0 else Color(0.54, 0.52, 0.56))
			cost_lbl.text = "🚫 绝境禁建"
			cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.38) if df_t > 0.0 else Color(0.90, 0.38, 0.40))
			count_lbl.text = "禁建"
			count_lbl.add_theme_color_override("font_color", Color(1.0, 0.46, 0.40) if df_t > 0.0 else Color(0.76, 0.34, 0.38))
		elif df_t > 0.0:
			# 没钱/缺电误按瞬闪红框警告反馈（同步 EVA 语音播报）
			style.bg_color = Color(0.28, 0.06, 0.08, 0.96)
			style.border_color = Color(1.0, 0.28, 0.26)
			style.border_width_left = 4
			kstyle.bg_color = Color(0.42, 0.08, 0.10, 0.96)
			kstyle.border_color = Color(1.0, 0.34, 0.30)
			key_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.82))
			name_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.84))
			cost_lbl.text = ("💰 没钱(差%d)" % missing) if not affordable else ("⚡ 缺电(需%d)" % (-pdelta))
			cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
			count_lbl.text = "资金不足" if not affordable else "电力不足"
			count_lbl.add_theme_color_override("font_color", Color(1.0, 0.46, 0.40))
		elif ft > 0.0:
			# 刚部署瞬闪金框反馈
			style.bg_color = Color(0.18, 0.16, 0.08, 0.94)
			style.border_color = Color(1.0, 0.85, 0.38)
			style.border_width_left = 4
			kstyle.bg_color = Color(0.32, 0.24, 0.08, 0.95)
			kstyle.border_color = Color(1.0, 0.88, 0.45)
			key_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
			name_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
			cost_lbl.text = "-%d" % cost
			cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
			count_lbl.text = "已部署 +1"
			count_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52))
		elif is_sel:
			# 选点放置激活态
			var sel_col := Color(0.34, 1.0, 0.68) if placement_valid else Color(1.0, 0.42, 0.36)
			style.bg_color = Color(0.07, 0.22, 0.18, 0.95) if placement_valid else Color(0.22, 0.08, 0.09, 0.95)
			style.border_color = sel_col
			style.border_width_left = 4
			kstyle.bg_color = Color(0.12, 0.34, 0.26, 0.96)
			kstyle.border_color = sel_col
			key_lbl.add_theme_color_override("font_color", sel_col)
			name_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
			cost_lbl.text = "⚙ %d%s" % [cost, ptag]
			cost_lbl.add_theme_color_override("font_color", sel_col)
			count_lbl.text = "放置中"
			count_lbl.add_theme_color_override("font_color", sel_col)
		elif maxed:
			# 满编降噪态
			style.bg_color = Color(0.06, 0.09, 0.12, 0.78)
			style.border_color = Color(0.18, 0.26, 0.32)
			style.border_width_left = 1
			kstyle.bg_color = Color(0.10, 0.14, 0.18, 0.85)
			kstyle.border_color = Color(0.26, 0.34, 0.40)
			key_lbl.add_theme_color_override("font_color", Color(0.50, 0.58, 0.64))
			name_lbl.add_theme_color_override("font_color", Color(0.54, 0.62, 0.68))
			cost_lbl.text = "⚙ %d%s" % [cost, ptag]
			cost_lbl.add_theme_color_override("font_color", Color(0.44, 0.52, 0.58))
			count_lbl.text = "满编 %d/%d" % [act, mx]
			count_lbl.add_theme_color_override("font_color", Color(0.50, 0.76, 0.70))
		elif can_buy:
			# 可买高亮态
			var accent := Color(1.0, 0.86, 0.34) if is_pwr else (Color(0.42, 0.92, 1.0) if is_aa else Color(0.36, 0.96, 0.66))
			style.bg_color = Color(0.14, 0.16, 0.08, 0.92) if (is_pwr and (pwr_low or pwr_avail < 25)) else Color(0.07, 0.16, 0.22, 0.92)
			style.border_color = accent
			style.border_width_left = 4
			kstyle.bg_color = Color(0.26, 0.22, 0.08, 0.96) if is_pwr else (Color(0.09, 0.24, 0.30, 0.96) if is_aa else Color(0.09, 0.26, 0.22, 0.96))
			kstyle.border_color = accent
			key_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.66) if is_pwr else (Color(0.84, 0.98, 1.0) if is_aa else Color(0.76, 1.0, 0.86)))
			name_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
			cost_lbl.text = "⚙ %d%s" % [cost, ptag]
			cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38) if is_pwr else Color(0.42, 0.96, 0.66))
			count_lbl.text = "%d/%d" % [act, mx]
			count_lbl.add_theme_color_override("font_color", Color(0.68, 0.84, 0.92))
		elif affordable and not power_ok:
			# 电力不足拦截态
			style.bg_color = Color(0.14, 0.08, 0.06, 0.82)
			style.border_color = Color(0.86, 0.44, 0.18)
			style.border_width_left = 2
			kstyle.bg_color = Color(0.18, 0.11, 0.08, 0.88)
			kstyle.border_color = Color(0.82, 0.46, 0.22)
			key_lbl.add_theme_color_override("font_color", Color(0.96, 0.68, 0.42))
			name_lbl.add_theme_color_override("font_color", Color(0.66, 0.62, 0.58))
			cost_lbl.text = "⚡ 缺电(需%d·按8)" % (-pdelta)
			cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.58, 0.28))
			count_lbl.text = "%d/%d" % [act, mx]
			count_lbl.add_theme_color_override("font_color", Color(0.62, 0.46, 0.38))
		else:
			# 补给不足态（Cameo 图标已叠红底「没钱」徽标，同步加醒目暗红边提示）
			style.bg_color = Color(0.09, 0.05, 0.07, 0.84)
			style.border_color = Color(0.64, 0.20, 0.24)
			style.border_width_left = 2
			kstyle.bg_color = Color(0.18, 0.07, 0.09, 0.90)
			kstyle.border_color = Color(0.86, 0.26, 0.28)
			key_lbl.add_theme_color_override("font_color", Color(0.92, 0.58, 0.58))
			name_lbl.add_theme_color_override("font_color", Color(0.64, 0.62, 0.66))
			cost_lbl.text = "⚙ %d (差%d)" % [cost, missing]
			cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.40))
			count_lbl.text = "%d/%d" % [act, mx]
			count_lbl.add_theme_color_override("font_color", Color(0.58, 0.46, 0.50))

		(card.pip_ctrl as Control).queue_redraw()

	# 4. 弹药、换弹进度、装备武器名与姿态（按状态变更缓存样式，杜绝每帧新建 StyleBoxFlat）
	if lbl_weapon_name != null:
		var wname := str(state.get("weapon_name", "老兵冲锋步枪"))
		var wmod := int(state.get("weapon_mod_total", 0))
		var wkey := "%s|%d" % [wname, wmod]
		if wkey != _last_weapon_key:
			_last_weapon_key = wkey
			lbl_weapon_name.text = "%s +%d" % [wname, wmod] if wmod > 0 else wname
			lbl_weapon_name.add_theme_color_override("font_color", Color(1.0, 0.84, 0.44) if wmod > 0 else Color(0.62, 0.78, 0.88))
	var mag_ammo := int(state.get("mag_ammo", 0))
	var mag_cap := maxi(1, int(state.get("mag_capacity", 36)))
	var reserve_ammo := int(state.get("reserve_ammo", 0))
	var reload_t := float(state.get("reload_timer", 0.0))
	var reload_dur := maxf(0.15, float(state.get("reload_duration", 1.45)))
	var reload_od := bool(state.get("reload_overdrive", false))

	crosshair_reloading = reload_t > 0.0
	crosshair_reload_timer = reload_t
	crosshair_reload_duration = reload_dur
	crosshair_reload_overdrive = reload_od
	if crosshair_reloading:
		crosshair_reload_progress = clampf(1.0 - reload_t / reload_dur, 0.0, 1.0)
	else:
		if _was_reloading:
			_reload_complete_flash = 0.18
		crosshair_reload_progress = 0.0
	_was_reloading = crosshair_reloading
	if _reload_complete_flash > 0.0:
		_reload_complete_flash = maxf(0.0, _reload_complete_flash - dt)

	crosshair_mag_ratio = clampf(float(mag_ammo) / float(mag_cap), 0.0, 1.0)
	crosshair_low_ammo = (not crosshair_reloading) and crosshair_mag_ratio <= 0.25 and reserve_ammo > 0
	crosshair_shield_ratio = clampf(shield_hp / shield_max, 0.0, 1.0)

	var ammo_bar_mode := ("reload_od" if reload_od else "reload") if crosshair_reloading else ("low" if crosshair_low_ammo else "normal")
	if ammo_bar_mode != _last_ammo_bar_mode:
		_last_ammo_bar_mode = ammo_bar_mode
		match ammo_bar_mode:
			"reload_od":
				_style_progress_bar(bar_ammo_reload, Color(1.0, 0.84, 0.34), Color(0.08, 0.14, 0.20, 0.92), 3)
				lbl_reload_tag.add_theme_color_override("font_color", Color(1.0, 0.85, 0.36))
				lbl_ammo.add_theme_color_override("font_color", Color(1.0, 0.72, 0.36))
			"reload":
				_style_progress_bar(bar_ammo_reload, Color(0.42, 0.92, 1.0), Color(0.08, 0.14, 0.20, 0.92), 3)
				lbl_reload_tag.add_theme_color_override("font_color", Color(0.48, 0.94, 1.0))
				lbl_ammo.add_theme_color_override("font_color", Color(1.0, 0.72, 0.36))
			"low":
				_style_progress_bar(bar_ammo_reload, Color(1.0, 0.40, 0.32), Color(0.08, 0.14, 0.20, 0.92), 3)
				lbl_reload_tag.add_theme_color_override("font_color", Color(1.0, 0.42, 0.34))
				lbl_ammo.add_theme_color_override("font_color", Color(1.0, 0.44, 0.34))
			_:
				_style_progress_bar(bar_ammo_reload, Color(0.95, 0.90, 0.74), Color(0.08, 0.14, 0.20, 0.92), 3)
				lbl_reload_tag.add_theme_color_override("font_color", Color(1.0, 0.42, 0.34))
				lbl_ammo.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))

	var ammo_txt := "%02d / %d" % [mag_ammo, reserve_ammo]
	if ammo_txt != _last_ammo_key:
		_last_ammo_key = ammo_txt
		lbl_ammo.text = ammo_txt
	var rtag_txt := ("超载换弹 %.1fs" % reload_t if reload_od else "换弹 %.1fs" % reload_t) if crosshair_reloading else ("低弹 [R]" if crosshair_low_ammo else "")
	if rtag_txt != _last_reload_key:
		_last_reload_key = rtag_txt
		lbl_reload_tag.text = rtag_txt
	bar_ammo_reload.value = (crosshair_reload_progress if crosshair_reloading else crosshair_mag_ratio) * 100.0

	var is_prone := bool(state.get("is_prone", false))
	var is_ads := bool(state.get("is_ads", false))
	var is_od := float(state.get("overdrive_timer", 0.0)) > 0.0
	var stance_key := "prone" if is_prone else ("od" if is_od else ("slide" if bool(state.get("is_sliding", false)) else ("air" if bool(state.get("is_airborne", false)) else ("sprint" if bool(state.get("is_sprinting", false)) else ("ads" if is_ads else "stand")))))
	if stance_key != _last_stance_key:
		_last_stance_key = stance_key
		match stance_key:
			"prone":
				lbl_stance.text = "金鳞卧倒 ×1.85"
				lbl_stance.add_theme_color_override("font_color", UiKit.COL_GOLD)
			"od":
				lbl_stance.text = "肾上腺超载 +40%"
				lbl_stance.add_theme_color_override("font_color", Color(1.0, 0.34, 0.24))
			"slide":
				lbl_stance.text = "战术滑铲 -40%伤"
				lbl_stance.add_theme_color_override("font_color", Color(0.46, 0.96, 0.84))
			"air":
				lbl_stance.text = "跃起滞空"
				lbl_stance.add_theme_color_override("font_color", Color(0.68, 0.94, 1.0))
			"sprint":
				lbl_stance.text = "战术冲刺"
				lbl_stance.add_theme_color_override("font_color", Color(0.54, 0.90, 1.0))
			"ads":
				lbl_stance.text = "越肩精瞄"
				lbl_stance.add_theme_color_override("font_color", Color(0.62, 0.94, 1.0))
			_:
				lbl_stance.text = "站立机动"
				lbl_stance.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))

	# 5. 缓存主角头顶血盾 / 身旁耐力 / 左下技能栏 / 导航态
	var hp := float(state.get("hp", 160.0))
	var max_hp := maxf(1.0, float(state.get("max_hp", 160.0)))
	var hp_ratio := clampf(hp / max_hp, 0.0, 1.0)
	if _player_hp_trail < hp_ratio:
		_player_hp_trail = hp_ratio
	else:
		_player_hp_trail = maxf(hp_ratio, _player_hp_trail - dt * 0.55)

	var stam := float(state.get("stamina", 100.0))
	var stam_max := maxf(1.0, float(state.get("stamina_max", 100.0)))
	var stam_active := (stam < stam_max - 0.5) or bool(state.get("is_sprinting", false)) or bool(state.get("is_sliding", false))
	if stam_active:
		_stamina_hold_timer = 1.2
		player_stamina_alpha = minf(1.0, player_stamina_alpha + dt * 7.5)
	else:
		if _stamina_hold_timer > 0.0:
			_stamina_hold_timer = maxf(0.0, _stamina_hold_timer - dt)
		else:
			player_stamina_alpha = maxf(0.0, player_stamina_alpha - dt * 2.8)

	_player_state = {
		"hp": hp,
		"max_hp": max_hp,
		"hp_ratio": hp_ratio,
		"shield_hp": shield_hp,
		"shield_max": shield_max,
		"shield_timer": float(state.get("shield_timer", 0.0)),
		"shield_cooldown": float(state.get("shield_cooldown", 0.0)),
		"stamina": stam,
		"stamina_max": stam_max,
		"stamina_ratio": clampf(stam / stam_max, 0.0, 1.0),
		"thermos_charges": int(state.get("thermos_charges", 0)),
		"thermos_max": int(state.get("thermos_max", 3)),
		"campfire_warming": bool(state.get("campfire_warming", false)),
		"vet_rank": int(state.get("vet_rank", 0)),
		"vet_label": str(state.get("vet_label", "新兵")),
		"slide_cooldown": float(state.get("slide_cooldown", 0.0)),
		"grenade_cooldown": float(state.get("grenade_cooldown", 0.0)),
		"overdrive_timer": float(state.get("overdrive_timer", 0.0)),
		"overdrive_cooldown": float(state.get("overdrive_cooldown", 0.0)),
		"flak_cooldown": float(state.get("flak_cooldown", 0.0)),
		"flak_active": int(state.get("flak_active", 0)),
		"roll_cooldown": float(state.get("roll_cooldown", 0.0)),
		"melee_cooldown": float(state.get("melee_cooldown", 0.0)),
		"parry_timer": float(state.get("parry_timer", 0.0)),
		"parry_count": int(state.get("parry_count", 0)),
		"is_prone": is_prone,
		"head_pos": state.get("player_head_pos", Vector3.INF),
		"stamina_pos": state.get("player_stamina_pos", Vector3.INF),
	}
	_nav_state = state.get("nav", {})
	_enemy_markers = state.get("enemy_markers", [])
	_enemy_seek = state.get("enemy_seek", {})
	_world_collectibles = state.get("collectibles_world", [])
	_hud_phase = str(state.get("phase", ""))

	crosshair_gold = is_prone
	crosshair_ads = is_ads
	crosshair_overdrive = is_od
	crosshair_spread = 5.0 if is_prone else (7.0 if is_ads else 13.0)
	crosshair.queue_redraw()
	radar_data = state.get("radar", {})
	# 雷达/寻敌卡/技能栏以 30Hz 节流重绘，视觉零差异并减半 2D 绘制开销
	_slow_redraw_accum += maxf(0.0, dt)
	if _slow_redraw_accum >= 0.032 or dt <= 0.0:
		_slow_redraw_accum = 0.0
		if radar_ctrl != null:
			radar_ctrl.queue_redraw()
		if enemy_seek_card_ctrl != null:
			enemy_seek_card_ctrl.queue_redraw()
		if skill_bar_ctrl != null:
			skill_bar_ctrl.queue_redraw()

	# 6. 刷新 3D -> 2D 敌友头顶血条与伤害飘字
	overhead_bars = state.get("overhead_bars", [])
	overhead_camera = state.get("camera", null) as Camera3D
	overhead_bar_count = overhead_bars.size()
	var seen_ids := {}
	for bar_raw in overhead_bars:
		var bar: Dictionary = bar_raw
		var bid := str(bar.get("id", ""))
		seen_ids[bid] = true
		var ratio := clampf(float(bar.get("hp", 0.0)) / maxf(1.0, float(bar.get("max_hp", 1.0))), 0.0, 1.0)
		var prev_trail := float(_bar_trails.get(bid, ratio))
		if prev_trail < ratio:
			prev_trail = ratio
		else:
			prev_trail = maxf(ratio, prev_trail - dt * 0.65)
		_bar_trails[bid] = prev_trail
	for k in _bar_trails.keys():
		if not seen_ids.has(k):
			_bar_trails.erase(k)

	for i in range(_damage_floaters.size() - 1, -1, -1):
		var fl: Dictionary = _damage_floaters[i]
		fl.ttl = float(fl.ttl) - dt
		fl.world_pos = (fl.world_pos as Vector3) + Vector3(0.0, 1.65 * dt, 0.0)
		if float(fl.ttl) <= 0.0:
			_damage_floaters.remove_at(i)
	if overhead_layer != null:
		overhead_layer.queue_redraw()
	if player_world_hud != null:
		_refresh_enemy_hud_stats(player_world_hud.size)
		player_world_hud.queue_redraw()

func spawn_damage_floater(world_pos: Vector3, amount: float, tag: String = "normal", headshot: bool = false) -> void:
	damage_floater_count += 1
	if _damage_floaters.size() >= 36:
		_damage_floaters.remove_at(0)
	var txt := ""
	var col := Color(1.0, 0.98, 0.92)
	var fsz := 14
	if tag == "dodge":
		txt = "✦ 完美闪避!"
		col = Color(0.42, 1.0, 0.72)
		fsz = 17
	elif tag == "parry":
		txt = "⚡ 锅盖弹反!"
		col = Color(1.0, 0.90, 0.30)
		fsz = 18
	elif tag == "parry_hit":
		txt = "⚡%d 弹反!" % roundi(amount)
		col = Color(1.0, 0.88, 0.28)
		fsz = 18
	elif tag == "heal":
		txt = "+%d" % roundi(amount)
		col = Color(0.32, 1.0, 0.56)
		fsz = 16
	elif tag == "shield":
		txt = "%d 护盾" % roundi(amount)
		col = Color(0.38, 0.88, 1.0)
		fsz = 12
	elif tag == "immune" or amount <= 0.5:
		txt = "免疫"
		col = Color(0.68, 0.74, 0.82)
		fsz = 12
	elif headshot:
		txt = "%d 爆头!" % roundi(amount)
		col = Color(1.0, 0.86, 0.22)
		fsz = 17
	elif tag == "counter":
		txt = "%d 克制!" % roundi(amount)
		col = Color(1.0, 0.80, 0.20)
		fsz = 16
	elif tag == "resist":
		txt = "%d 减伤" % roundi(amount)
		col = Color(0.64, 0.78, 0.94)
		fsz = 12
	else:
		txt = "%d" % roundi(amount)
		col = Color(1.0, 0.96, 0.88)
		fsz = 14
	var jitter := Vector3(randf_range(-0.35, 0.35), randf_range(0.0, 0.35), randf_range(-0.35, 0.35))
	_damage_floaters.append({
		"world_pos": world_pos + jitter,
		"text": txt,
		"color": col,
		"ttl": 0.85,
		"max_ttl": 0.85,
		"font_size": fsz,
	})

## 计算视野外敌军方向标、攻击暴露红点与扫描透视追踪框布局（供绘制层与无头验证共用同一投影逻辑）
func _compute_enemy_hud_layout(view_size: Vector2) -> Dictionary:
	var result := {"offscreen": [], "brackets": [], "attack_dots": [], "waypoint_offscreen": false}
	if overhead_camera == null or not is_instance_valid(overhead_camera):
		return result
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return result
	var center := view_size * 0.5
	var em_margin_l := 44.0
	var em_margin_r := view_size.x - 302.0
	var em_margin_t := 76.0
	var em_margin_b := view_size.y - 116.0
	var em_safe_center := Vector2((em_margin_l + em_margin_r) * 0.5, (em_margin_t + em_margin_b) * 0.5)
	var em_half_w := maxf(40.0, (em_margin_r - em_margin_l) * 0.5)
	var em_half_h := maxf(40.0, (em_margin_b - em_margin_t) * 0.5)

	var nav_pos: Vector3 = _nav_state.get("pos", Vector3.INF)
	var nav_dist := float(_nav_state.get("dist", 0.0))
	var nav_is_enemy := bool(_nav_state.get("is_enemy", false))
	var nav_min_dist := 5.5 if nav_is_enemy else 3.5
	if nav_pos.is_finite() and nav_dist >= nav_min_dist:
		var t3 := nav_pos + Vector3(0.0, 2.2, 0.0)
		var nb := overhead_camera.is_position_behind(t3)
		var ns := overhead_camera.unproject_position(t3)
		var n_on := (not nb) and ns.x >= 48.0 and ns.x <= (view_size.x - 302.0) and ns.y >= 74.0 and ns.y <= (view_size.y - 114.0)
		result["waypoint_offscreen"] = not n_on

	var scan_active := bool(_enemy_seek.get("passive_active", _enemy_seek.get("scan_active", false)))
	var max_offscreen := 6 if scan_active else 4
	var offscreen: Array = []
	var brackets: Array = []
	var attack_dots: Array = []
	for m_raw in _enemy_markers:
		if not (m_raw is Dictionary):
			continue
		var m: Dictionary = m_raw
		var wpos: Vector3 = m.get("world_pos", Vector3.INF)
		if not wpos.is_finite():
			continue
		var behind := overhead_camera.is_position_behind(wpos)
		var spt := overhead_camera.unproject_position(wpos)
		var on_screen := (not behind) and spt.x >= em_margin_l and spt.x <= em_margin_r and spt.y >= em_margin_t and spt.y <= em_margin_b
		if not on_screen:
			if bool(m.get("is_nav_locked", false)) and bool(result.waypoint_offscreen):
				continue
			if offscreen.size() >= max_offscreen:
				continue
			var dir2 := spt - center
			if behind:
				dir2 = -dir2
			if dir2.length_squared() < 0.01:
				dir2 = Vector2(0.0, 1.0)
			else:
				dir2 = dir2.normalized()
			var tx := em_half_w / maxf(0.001, absf(dir2.x))
			var ty := em_half_h / maxf(0.001, absf(dir2.y))
			var edge_pt := em_safe_center + dir2 * minf(tx, ty)
			offscreen.append({"m": m, "dir2": dir2, "edge_pt": edge_pt})
		elif scan_active:
			brackets.append({"m": m, "spt": spt})
		elif bool(m.get("attack_revealed", false)):
			attack_dots.append({"m": m, "spt": spt})
	result["offscreen"] = offscreen
	result["brackets"] = brackets
	result["attack_dots"] = attack_dots
	return result

func _refresh_enemy_hud_stats(view_size: Vector2) -> void:
	var vs := view_size
	if vs.x <= 1.0 or vs.y <= 1.0:
		vs = Vector2(1280.0, 720.0)
	var layout := _compute_enemy_hud_layout(vs)
	_cached_enemy_hud_layout = layout
	_cached_enemy_hud_view_size = vs
	waypoint_hud_offscreen = bool(layout.waypoint_offscreen)
	enemy_offscreen_markers_drawn = (layout.offscreen as Array).size()
	enemy_scan_brackets_drawn = (layout.brackets as Array).size()
	enemy_attack_dots_drawn = (layout.attack_dots as Array).size()

## 绘制主角头顶纯血盾条 + 玩家身旁弧形耐力条 + 2D 导航菱标/视野外边缘箭头
func _draw_player_world_hud() -> void:
	player_hp_bar_drawn = false
	waypoint_hud_active = false
	waypoint_hud_offscreen = false
	if pause_overlay.visible or result_overlay.visible or transition_overlay.visible:
		return
	if overhead_camera == null or not is_instance_valid(overhead_camera):
		return
	var view_size := player_world_hud.size
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var center := view_size * 0.5
	var font := ThemeDB.fallback_font

	# A. 主角头顶纯血盾条（无卡片底板遮罩，含护盾副条、受击缓降尾、准星避让与残血 [H] 热汤弹出）
	var hp_wpos: Vector3 = _player_state.get("head_pos", Vector3.INF)
	if hp_wpos.is_finite() and not overhead_camera.is_position_behind(hp_wpos):
		var spt := overhead_camera.unproject_position(hp_wpos)
		var alpha := 1.0
		var bw := 136.0
		var hp := float(_player_state.get("hp", 160.0))
		var max_hp := maxf(1.0, float(_player_state.get("max_hp", 160.0)))
		var hp_ratio := clampf(float(_player_state.get("hp_ratio", 1.0)), 0.0, 1.0)
		var shield_hp := float(_player_state.get("shield_hp", 0.0))
		var shield_max := maxf(1.0, float(_player_state.get("shield_max", 120.0)))
		var has_shield := shield_hp > 0.0
		var critical := hp_ratio < 0.30
		var pulse := 0.5 + 0.5 * sin(_hud_clock * 11.0)
		var hp_bar_h := 8.5
		var sh_h := 5.5
		var sh_gap := 2.0
		var bars_h := (hp_bar_h + sh_gap + sh_h) if has_shield else hp_bar_h

		# 若离准星过近（如 ADS 精瞄/特殊仰角）则向左上方平滑让位并轻降透明度，绝不挡准星
		var bar_center_est := spt - Vector2(0.0, bars_h * 0.5 + 4.0)
		var aim_dist := bar_center_est.distance_to(center)
		if aim_dist < 92.0:
			var push_t := clampf((92.0 - aim_dist) / 92.0, 0.0, 1.0)
			spt.x -= 46.0 * push_t
			spt.y -= 18.0 * push_t
			alpha = lerpf(1.0, 0.72, push_t)
		var min_x := bw * 0.5 + 16.0
		var max_x := maxf(min_x, view_size.x - 296.0 - bw * 0.5)
		var min_y := bars_h + 68.0
		var max_y := maxf(min_y, view_size.y - 110.0)
		spt.x = clampf(spt.x, min_x, max_x)
		spt.y = clampf(spt.y, min_y, max_y)
		player_hp_bar_screen_pos = spt
		player_hp_bar_drawn = true

		var bx := spt.x - bw * 0.5
		var hp_bar_y := spt.y - hp_bar_h - 4.0
		var top_bar_y := (hp_bar_y - sh_gap - sh_h) if has_shield else hp_bar_y
		var bar_pad := 1.5
		var bar_bdr_col := Color(1.0, 0.36, 0.30, (0.78 + 0.22 * pulse) * alpha) if critical else Color(0.02, 0.04, 0.06, 0.94 * alpha)

		# 顶部浮动精简数值（无背景遮罩，仅文字阴影）：左侧状态微标 + 右侧精确血量
		if font != null:
			var vr := int(_player_state.get("vet_rank", 0))
			var left_txt := ""
			var left_col := Color(1.0, 0.86, 0.42, alpha)
			if bool(_player_state.get("campfire_warming", false)):
				left_txt = "♨+8/s"
				left_col = Color(1.0, 0.68, 0.32, alpha)
			elif vr >= 2:
				left_txt = "★★★"
			elif vr == 1:
				left_txt = "★老兵"
			var text_y := top_bar_y - 4.5
			if not left_txt.is_empty():
				player_world_hud.draw_string(font, Vector2(bx + 1.0, text_y + 1.0), left_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.0, 0.0, 0.0, 0.95 * alpha))
				player_world_hud.draw_string(font, Vector2(bx, text_y), left_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, left_col)

			var hp_txt := "%d/%d" % [ceili(hp), int(max_hp)]
			var sh_txt := (" +%d" % ceili(shield_hp)) if has_shield else ""
			var hp_w := font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var sh_w := font.get_string_size(sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x if has_shield else 0.0
			var rx := bx + bw - hp_w - sh_w
			var num_col := Color(1.0, 0.44, 0.38, alpha) if critical else Color(0.94, 1.0, 0.96, alpha)
			player_world_hud.draw_string(font, Vector2(rx + 1.0, text_y + 1.0), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.0, 0.0, 0.0, 0.95 * alpha))
			player_world_hud.draw_string(font, Vector2(rx, text_y), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, num_col)
			if has_shield:
				player_world_hud.draw_string(font, Vector2(rx + hp_w + 1.0, text_y + 1.0), sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.0, 0.0, 0.0, 0.95 * alpha))
				player_world_hud.draw_string(font, Vector2(rx + hp_w, text_y), sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.54, 0.95, 1.0, alpha))

		# 金鳞护盾横条（激活时紧贴主血条正上方 + 右侧紧凑余时标）
		if has_shield:
			var sh_y := top_bar_y
			var time_w := 28.0
			var sh_bar_w := bw - time_w - 4.0
			var sh_ratio := clampf(shield_hp / shield_max, 0.0, 1.0)
			player_world_hud.draw_rect(Rect2(bx - 1.0, sh_y - 1.0, sh_bar_w + 2.0, sh_h + 2.0), Color(0.02, 0.05, 0.08, 0.92 * alpha))
			player_world_hud.draw_rect(Rect2(bx, sh_y, sh_bar_w, sh_h), Color(0.04, 0.14, 0.20, 0.92 * alpha))
			if sh_ratio > 0.005:
				player_world_hud.draw_rect(Rect2(bx, sh_y, sh_bar_w * sh_ratio, sh_h), Color(0.46, 0.92, 0.98, 0.98 * alpha))
				player_world_hud.draw_rect(Rect2(bx, sh_y, sh_bar_w * sh_ratio, 1.6), Color(0.85, 0.99, 1.0, 0.55 * alpha))
			if font != null:
				var st_txt := "%.1fs" % maxf(0.0, float(_player_state.get("shield_timer", 0.0)))
				var st_x := bx + sh_bar_w + 4.0
				player_world_hud.draw_string(font, Vector2(st_x + 1.0, sh_y + 6.5), st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.0, 0.0, 0.0, 0.95 * alpha))
				player_world_hud.draw_string(font, Vector2(st_x, sh_y + 5.5), st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.68, 0.97, 1.0, alpha))

		# 主血量横条（紧贴细边框 + 底槽 + 白色受击缓降尾 + 主血填充 + 顶部高光 + 5 等分刻线）
		player_world_hud.draw_rect(Rect2(bx - bar_pad, hp_bar_y - bar_pad, bw + bar_pad * 2.0, hp_bar_h + bar_pad * 2.0), bar_bdr_col)
		player_world_hud.draw_rect(Rect2(bx, hp_bar_y, bw, hp_bar_h), Color(0.08, 0.13, 0.17, 0.92 * alpha))
		if _player_hp_trail > hp_ratio + 0.005:
			player_world_hud.draw_rect(Rect2(bx, hp_bar_y, bw * _player_hp_trail, hp_bar_h), Color(1.0, 0.95, 0.85, 0.88 * alpha))
		if hp_ratio > 0.005:
			var hp_col := Color(1.0, 0.28, 0.24, (0.78 + 0.22 * pulse) * alpha) if critical else (Color(0.98, 0.76, 0.26, 0.98 * alpha) if hp_ratio < 0.55 else Color(0.26, 0.92, 0.54, 0.98 * alpha))
			player_world_hud.draw_rect(Rect2(bx, hp_bar_y, bw * hp_ratio, hp_bar_h), hp_col)
			player_world_hud.draw_rect(Rect2(bx, hp_bar_y, bw * hp_ratio, 2.0), Color(1.0, 1.0, 1.0, 0.30 * alpha))
		for seg in range(1, 5):
			var sx := bx + bw * (float(seg) / 5.0)
			player_world_hud.draw_line(Vector2(sx, hp_bar_y), Vector2(sx, hp_bar_y + hp_bar_h), Color(0.02, 0.05, 0.08, 0.58 * alpha), 1.2)

		# 低血危急：紧贴头顶血条外侧弹出紧凑 [H] 热汤急救提示
		if critical and font != null:
			var charges := int(_player_state.get("thermos_charges", 0))
			var pop_w := 68.0
			var pop_h := 28.0
			var pop_x := bx + bw + 6.0
			if pop_x + pop_w > view_size.x - 294.0:
				pop_x = bx - pop_w - 6.0
			var pop_y := top_bar_y + (bars_h - pop_h) * 0.5
			var pop_r := Rect2(pop_x, pop_y, pop_w, pop_h)
			var pop_bg := Color(0.06, 0.22, 0.14, 0.92 * alpha) if charges > 0 else Color(0.24, 0.16, 0.05, 0.92 * alpha)
			var pop_bdr := Color(0.36, 0.98, 0.66, (0.7 + 0.3 * pulse) * alpha) if charges > 0 else Color(1.0, 0.78, 0.30, (0.7 + 0.3 * pulse) * alpha)
			player_world_hud.draw_rect(pop_r, pop_bg)
			player_world_hud.draw_rect(pop_r, pop_bdr, false, 1.4)
			var l1 := "[H]×%d" % charges if charges > 0 else "找热汤箱"
			var l2 := "喝热汤" if charges > 0 else "按 [E]"
			player_world_hud.draw_string(font, Vector2(pop_r.position.x + 7.0, pop_r.position.y + 12.0), l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, pop_bdr)
			player_world_hud.draw_string(font, Vector2(pop_r.position.x + 7.0, pop_r.position.y + 24.0), l2, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.86, 0.98, 0.92, alpha))

	# B. 玩家身旁竖向弧形耐力条（贴合右肩外侧，满耐 1.2s 自动渐隐）
	var stam_wpos: Vector3 = _player_state.get("stamina_pos", Vector3.INF)
	if player_stamina_alpha > 0.02 and stam_wpos.is_finite() and not overhead_camera.is_position_behind(stam_wpos):
		var spt2 := overhead_camera.unproject_position(stam_wpos)
		# 若离准星太近则轻微外推
		if spt2.distance_to(center) < 88.0:
			var push_dir := (spt2 - center).normalized()
			if push_dir.length_squared() < 0.01:
				push_dir = Vector2(-1.0, 0.3).normalized()
			spt2 = center + push_dir * 88.0
		spt2.x = clampf(spt2.x, 36.0, view_size.x - 270.0)
		spt2.y = clampf(spt2.y, 110.0, view_size.y - 125.0)
		player_stamina_arc_screen_pos = spt2

		var stam_ratio := clampf(float(_player_state.get("stamina_ratio", 1.0)), 0.0, 1.0)
		var low_stam := stam_ratio < 0.20
		var sa := player_stamina_alpha
		var arc_r := 62.0
		var arc_center := spt2 + Vector2(-arc_r + 6.0, 0.0)
		var ang_top := -0.68
		var ang_bot := 0.68
		# 暗色外底槽 + 轨道
		player_world_hud.draw_arc(arc_center, arc_r, ang_top, ang_bot, 24, Color(0.03, 0.07, 0.11, 0.88 * sa), 9.5, true)
		player_world_hud.draw_arc(arc_center, arc_r, ang_top, ang_bot, 24, Color(0.14, 0.27, 0.36, 0.92 * sa), 5.5, true)
		# 由下往上充能的弧形高亮条
		if stam_ratio > 0.01:
			var fill_top := lerpf(ang_bot, ang_top, stam_ratio)
			var scol := Color(1.0, 0.38, 0.30, (0.75 + 0.25 * sin(_hud_clock * 14.0)) * sa) if low_stam else Color(0.40, 0.92, 1.0, 0.98 * sa)
			player_world_hud.draw_arc(arc_center, arc_r, fill_top, ang_bot, 24, scol, 5.5, true)
		if font != null:
			var top_pt := arc_center + Vector2(cos(ang_top), sin(ang_top)) * arc_r
			var num_s := "⚡" + "%d" % roundi(float(_player_state.get("stamina", 100.0)))
			var tcol := Color(1.0, 0.56, 0.50, sa) if low_stam else Color(0.72, 0.97, 1.0, sa)
			player_world_hud.draw_string(font, top_pt + Vector2(9.0, 5.0), num_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.0, 0.0, 0.0, 0.90 * sa))
			player_world_hud.draw_string(font, top_pt + Vector2(8.0, 4.0), num_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tcol)
			player_world_hud.draw_string(font, top_pt + Vector2(10.0, 17.0), "Shift", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.0, 0.0, 0.0, 0.85 * sa))
			player_world_hud.draw_string(font, top_pt + Vector2(9.0, 16.0), "Shift", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.56, 0.80, 0.90, 0.92 * sa))

	# C. 2D 导航目标悬浮菱标 & 视野外边缘指针
	var nav_pos: Vector3 = _nav_state.get("pos", Vector3.INF)
	var nav_dist := float(_nav_state.get("dist", 0.0))
	var nav_is_enemy := bool(_nav_state.get("is_enemy", false))
	var nav_min_dist := 5.5 if nav_is_enemy else 3.5
	if nav_pos.is_finite() and nav_dist >= nav_min_dist:
		waypoint_hud_active = true
		var nav_col: Color = _nav_state.get("color", Color(0.42, 0.94, 1.0))
		var nav_lbl := str(_nav_state.get("label", "目标"))
		var target_3d := nav_pos + Vector3(0.0, 2.2, 0.0)
		var behind := overhead_camera.is_position_behind(target_3d)
		var spt := overhead_camera.unproject_position(target_3d)
		var margin_l := 48.0
		var margin_r := view_size.x - 302.0
		var margin_t := 74.0
		var margin_b := view_size.y - 114.0
		var on_screen := (not behind) and spt.x >= margin_l and spt.x <= margin_r and spt.y >= margin_t and spt.y <= margin_b

		if on_screen:
			var dsz := 8.0
			var diamond := PackedVector2Array([
				spt + Vector2(0, -dsz),
				spt + Vector2(dsz, 0),
				spt + Vector2(0, dsz),
				spt + Vector2(-dsz, 0),
			])
			player_world_hud.draw_colored_polygon(diamond, Color(0.14, 0.04, 0.05, 0.90) if nav_is_enemy else Color(0.05, 0.14, 0.19, 0.88))
			player_world_hud.draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), nav_col, 2.0, true)
			player_world_hud.draw_circle(spt, 2.8, Color(1.0, 0.92, 0.56))
			if font != null:
				var txt := "%s %dm" % [nav_lbl, roundi(nav_dist)]
				var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				var pr := Rect2(spt.x - tw * 0.5 - 7.0, spt.y - 28.0, tw + 14.0, 17.0)
				player_world_hud.draw_rect(pr, Color(0.12, 0.04, 0.05, 0.88) if nav_is_enemy else Color(0.04, 0.10, 0.15, 0.86))
				player_world_hud.draw_rect(pr, nav_col, false, 1.0)
				player_world_hud.draw_string(font, Vector2(pr.position.x + 7.0, pr.position.y + 13.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, nav_col)
		else:
			waypoint_hud_offscreen = true
			var dir2 := spt - center
			if behind:
				dir2 = -dir2
			if dir2.length_squared() < 0.01:
				dir2 = Vector2(0.0, 1.0)
			else:
				dir2 = dir2.normalized()
			var safe_center := Vector2((margin_l + margin_r) * 0.5, (margin_t + margin_b) * 0.5)
			var half_w := maxf(40.0, (margin_r - margin_l) * 0.5)
			var half_h := maxf(40.0, (margin_b - margin_t) * 0.5)
			var tx := half_w / maxf(0.001, absf(dir2.x))
			var ty := half_h / maxf(0.001, absf(dir2.y))
			var edge_pt := safe_center + dir2 * minf(tx, ty)
			var perp := Vector2(-dir2.y, dir2.x)
			# 边缘方向尖角
			player_world_hud.draw_colored_polygon(PackedVector2Array([
				edge_pt + dir2 * 10.0,
				edge_pt - dir2 * 5.0 + perp * 7.0,
				edge_pt - dir2 * 5.0 - perp * 7.0,
			]), nav_col)
			if font != null:
				var icon_pfx := "▲ " if nav_is_enemy else "◆ "
				var txt := "%s%dm" % [icon_pfx, roundi(nav_dist)]
				var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				var box_c := edge_pt - dir2 * 26.0
				var pr := Rect2(box_c.x - tw * 0.5 - 6.0, box_c.y - 9.0, tw + 12.0, 18.0)
				player_world_hud.draw_rect(pr, Color(0.14, 0.04, 0.05, 0.90) if nav_is_enemy else Color(0.04, 0.11, 0.16, 0.88))
				player_world_hud.draw_rect(pr, nav_col, false, 1.1)
				player_world_hud.draw_string(font, Vector2(pr.position.x + 6.0, pr.position.y + 13.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, nav_col)

	# D. 列传物件 3D→2D 暖金遗物菱标（近中距或战前/撤离收尾阶段清晰可见，避免满图盲找）
	collectible_hud_markers_drawn = 0
	var show_far := _hud_phase in ["briefing", "zone_extract"]
	var col_gold := Color(1.0, 0.86, 0.34, 0.96)
	var col_pulse := 0.72 + 0.28 * sin(_hud_clock * 4.5)
	for c_raw in _world_collectibles:
		if not (c_raw is Dictionary):
			continue
		var cinfo: Dictionary = c_raw
		var cpos: Vector3 = cinfo.get("pos", Vector3.INF)
		if not cpos.is_finite():
			continue
		var cdist := float(cinfo.get("dist", 0.0))
		if cdist < 2.2:
			continue
		if not show_far and cdist > 48.0:
			continue
		var cname := str(cinfo.get("name", "列传物件"))
		var target_3d := cpos + Vector3(0.0, 1.85, 0.0)
		var behind := overhead_camera.is_position_behind(target_3d)
		var spt := overhead_camera.unproject_position(target_3d)
		var margin_l := 48.0
		var margin_r := view_size.x - 260.0
		var margin_t := 74.0
		var margin_b := view_size.y - 114.0
		var on_screen := (not behind) and spt.x >= margin_l and spt.x <= margin_r and spt.y >= margin_t and spt.y <= margin_b
		if on_screen:
			collectible_hud_markers_drawn += 1
			var dsz := 7.0
			var diamond := PackedVector2Array([
				spt + Vector2(0, -dsz),
				spt + Vector2(dsz, 0),
				spt + Vector2(0, dsz),
				spt + Vector2(-dsz, 0),
			])
			player_world_hud.draw_colored_polygon(diamond, Color(0.14, 0.10, 0.03, 0.88))
			player_world_hud.draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color(1.0, 0.86, 0.34, col_pulse), 1.8, true)
			player_world_hud.draw_circle(spt, 2.4, Color(1.0, 0.96, 0.70))
			if font != null:
				var ctxt := "★ %s %dm" % [cname, roundi(cdist)]
				var tw := font.get_string_size(ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				var pr := Rect2(spt.x - tw * 0.5 - 6.0, spt.y - 25.0, tw + 12.0, 16.0)
				player_world_hud.draw_rect(pr, Color(0.12, 0.09, 0.03, 0.84))
				player_world_hud.draw_rect(pr, Color(1.0, 0.84, 0.30, 0.90), false, 1.0)
				player_world_hud.draw_string(font, Vector2(pr.position.x + 6.0, pr.position.y + 12.0), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col_gold)
		elif _hud_phase == "zone_extract":
			collectible_hud_markers_drawn += 1
			var dir2 := spt - center
			if behind:
				dir2 = -dir2
			if dir2.length_squared() < 0.01:
				dir2 = Vector2(0.0, 1.0)
			else:
				dir2 = dir2.normalized()
			var safe_center := Vector2((margin_l + margin_r) * 0.5, (margin_t + margin_b) * 0.5)
			var half_w := maxf(40.0, (margin_r - margin_l) * 0.5)
			var half_h := maxf(40.0, (margin_b - margin_t) * 0.5)
			var tx := half_w / maxf(0.001, absf(dir2.x))
			var ty := half_h / maxf(0.001, absf(dir2.y))
			var edge_pt := safe_center + dir2 * minf(tx, ty)
			var perp := Vector2(-dir2.y, dir2.x)
			player_world_hud.draw_colored_polygon(PackedVector2Array([
				edge_pt + dir2 * 9.0,
				edge_pt - dir2 * 4.5 + perp * 6.0,
				edge_pt - dir2 * 4.5 - perp * 6.0,
			]), col_gold)
			if font != null:
				var ctxt := "★ %dm" % roundi(cdist)
				var tw := font.get_string_size(ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				var box_c := edge_pt - dir2 * 24.0
				var pr := Rect2(box_c.x - tw * 0.5 - 6.0, box_c.y - 8.5, tw + 12.0, 17.0)
				player_world_hud.draw_rect(pr, Color(0.14, 0.10, 0.03, 0.88))
				player_world_hud.draw_rect(pr, col_gold, false, 1.1)
				player_world_hud.draw_string(font, Vector2(pr.position.x + 6.0, pr.position.y + 12.5), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col_gold)

	# E. 已标出敌军视野外方向标（仅被动寻敌激活或攻击我方暴露时显示）+ 被动寻敌红点追踪框 + 攻击我方直接红点标出
	var enemy_layout: Dictionary = _cached_enemy_hud_layout if (not _cached_enemy_hud_layout.is_empty() and _cached_enemy_hud_view_size.is_equal_approx(view_size)) else _compute_enemy_hud_layout(view_size)
	var offscreen_list: Array = enemy_layout.offscreen
	var bracket_list: Array = enemy_layout.brackets
	var attack_dot_list: Array = enemy_layout.get("attack_dots", [])
	enemy_offscreen_markers_drawn = offscreen_list.size()
	enemy_scan_brackets_drawn = bracket_list.size()
	enemy_attack_dots_drawn = attack_dot_list.size()
	var scan_active := bool(_enemy_seek.get("passive_active", _enemy_seek.get("scan_active", false)))
	var scan_alpha := 1.0 if scan_active else 0.0
	var scan_pulse := 0.65 + 0.35 * sin(_hud_clock * 9.0)

	for item_raw in offscreen_list:
		var item: Dictionary = item_raw
		var m: Dictionary = item.m
		var dir2: Vector2 = item.dir2
		var edge_pt: Vector2 = item.edge_pt
		var mdist := float(m.get("dist", 0.0))
		var is_boss_m := bool(m.get("is_boss", false))
		var is_air_m := bool(m.get("is_air", false))
		var is_veh_m := bool(m.get("is_vehicle", false))
		var is_struct_m := bool(m.get("is_structure", false))
		var is_spawner_m := bool(m.get("is_spawner", false))
		var is_atk_m := bool(m.get("attack_revealed", false))
		var mcol := Color(1.0, 0.24, 0.20, 0.96)
		var tag_pfx := ""
		if is_boss_m:
			mcol = Color(1.0, 0.78, 0.22, 0.98)
			tag_pfx = "★"
		elif is_air_m:
			mcol = Color(1.0, 0.38, 0.92, 0.96)
			tag_pfx = "空"
		elif is_spawner_m:
			mcol = Color(1.0, 0.54, 0.20, 0.96)
			tag_pfx = "营"
		elif is_struct_m:
			mcol = Color(0.96, 0.38, 0.28, 0.94)
			tag_pfx = "堡"
		elif is_veh_m:
			mcol = Color(1.0, 0.52, 0.18, 0.96)
			tag_pfx = "甲"
		var perp := Vector2(-dir2.y, dir2.x)
		var tip_len := 10.5 if is_boss_m else 8.5
		var wing_w := 6.5 if is_boss_m else 5.4
		player_world_hud.draw_colored_polygon(PackedVector2Array([
			edge_pt + dir2 * tip_len,
			edge_pt - dir2 * 4.5 + perp * wing_w,
			edge_pt - dir2 * 4.5 - perp * wing_w,
		]), mcol)
		if is_atk_m:
			player_world_hud.draw_arc(edge_pt, 9.5 + scan_pulse * 3.0, 0.0, TAU, 16, Color(1.0, 0.22, 0.18, 0.78), 1.6, true)
		elif scan_active:
			player_world_hud.draw_arc(edge_pt, 10.0 + scan_pulse * 2.5, 0.0, TAU, 16, Color(0.36, 0.94, 1.0, 0.65 * scan_alpha), 1.3, true)
		if font != null:
			var etxt := "%s%dm" % [tag_pfx, roundi(mdist)]
			var tw := font.get_string_size(etxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			var box_c := edge_pt - dir2 * 22.0
			var pr := Rect2(box_c.x - tw * 0.5 - 5.0, box_c.y - 8.0, tw + 10.0, 15.0)
			player_world_hud.draw_rect(pr, Color(0.14, 0.04, 0.05, 0.88))
			player_world_hud.draw_rect(pr, Color(1.0, 0.28, 0.24, 0.94) if is_atk_m else (Color(0.38, 0.94, 1.0, 0.90 * scan_alpha) if scan_active else mcol), false, 1.0)
			player_world_hud.draw_string(font, Vector2(pr.position.x + 5.0, pr.position.y + 11.5), etxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, mcol)

	if scan_active:
		for b_raw in bracket_list:
			var b: Dictionary = b_raw
			var m: Dictionary = b.m
			var spt: Vector2 = b.spt
			var mdist := float(m.get("dist", 0.0))
			var is_boss_m := bool(m.get("is_boss", false))
			var is_veh_m := bool(m.get("is_vehicle", false))
			var is_struct_m := bool(m.get("is_structure", false))
			var is_atk_m := bool(m.get("attack_revealed", false))
			var mcol := Color(1.0, 0.78, 0.22, 0.98) if is_boss_m else Color(1.0, 0.22, 0.18, 0.98)
			var dist_k := clampf(1.0 - (mdist - 14.0) / 85.0, 0.58, 1.15)
			var half_box := (26.0 if (is_boss_m or is_struct_m) else (22.0 if is_veh_m else 17.0)) * dist_k
			var arm := maxf(5.0, half_box * 0.36)
			var bcol := Color(1.0, 0.32, 0.24, (0.78 + 0.22 * scan_pulse) * scan_alpha) if is_atk_m else Color(0.38, 0.94, 1.0, (0.72 + 0.25 * scan_pulse) * scan_alpha)
			var dot_col := Color(mcol.r, mcol.g, mcol.b, 0.96 * scan_alpha)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var corner := spt + Vector2(sx * half_box, sy * half_box)
					player_world_hud.draw_line(corner, corner + Vector2(-sx * arm, 0.0), bcol, 2.0)
					player_world_hud.draw_line(corner, corner + Vector2(0.0, -sy * arm), bcol, 2.0)
			# 被动寻敌中心醒目追踪红点 + 动态脉冲红环
			player_world_hud.draw_arc(spt, 6.2 + scan_pulse * 2.8, 0.0, TAU, 20, Color(1.0, 0.24, 0.18, 0.72 * scan_alpha), 1.5, true)
			player_world_hud.draw_circle(spt, 4.4 if not is_boss_m else 5.4, dot_col)
			player_world_hud.draw_circle(spt, 1.8, Color(1.0, 0.92, 0.86, 0.95 * scan_alpha))
			if font != null:
				var stxt := "%s %dm" % [str(m.get("name", "敌军")), roundi(mdist)]
				var tw := font.get_string_size(stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				var pr := Rect2(spt.x - tw * 0.5 - 5.0, spt.y + half_box + 4.0, tw + 10.0, 15.0)
				player_world_hud.draw_rect(pr, Color(0.04, 0.11, 0.16, 0.84 * scan_alpha))
				player_world_hud.draw_rect(pr, bcol, false, 1.0)
				player_world_hud.draw_string(font, Vector2(pr.position.x + 5.0, pr.position.y + 11.5), stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.98, 1.0, scan_alpha))
	else:
		# 非被动追踪态：攻击我方的敌人直接标出鲜明红点 + 紧凑交火指示菱环
		for a_raw in attack_dot_list:
			var a: Dictionary = a_raw
			var m: Dictionary = a.m
			var spt: Vector2 = a.spt
			var mdist := float(m.get("dist", 0.0))
			var is_boss_m := bool(m.get("is_boss", false))
			var r_dot := 5.4 if is_boss_m else 4.6
			var atk_col := Color(1.0, 0.76, 0.22, 0.98) if is_boss_m else Color(1.0, 0.20, 0.16, 0.98)
			player_world_hud.draw_arc(spt, r_dot + 3.2 + scan_pulse * 3.0, 0.0, TAU, 18, Color(1.0, 0.24, 0.18, 0.82), 1.7, true)
			player_world_hud.draw_circle(spt, r_dot, atk_col)
			player_world_hud.draw_circle(spt, 1.8, Color(1.0, 0.95, 0.90, 0.96))
			if font != null:
				var atxt := "⚔ %dm" % roundi(mdist)
				var tw := font.get_string_size(atxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
				var pr := Rect2(spt.x - tw * 0.5 - 4.0, spt.y + r_dot + 6.0, tw + 8.0, 14.0)
				player_world_hud.draw_rect(pr, Color(0.16, 0.03, 0.04, 0.84))
				player_world_hud.draw_rect(pr, Color(1.0, 0.28, 0.22, 0.92), false, 1.0)
				player_world_hud.draw_string(font, Vector2(pr.position.x + 4.0, pr.position.y + 10.5), atxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.84, 0.78))

## 绘制右上雷达左侧紧凑「被动寻敌」状态卡（交火自动标出 · 久未见敌自动标出追踪）
func _draw_enemy_seek_card() -> void:
	if pause_overlay.visible or result_overlay.visible or transition_overlay.visible:
		return
	var sz := enemy_seek_card_ctrl.size
	var font := ThemeDB.fallback_font
	var passive_active := bool(_enemy_seek.get("passive_active", _enemy_seek.get("scan_active", false)))
	var passive_delay := maxf(0.1, float(_enemy_seek.get("passive_delay", 6.0)))
	var no_vis_t := maxf(0.0, float(_enemy_seek.get("no_visible_timer", 0.0)))
	var alive_e := int(_enemy_seek.get("alive_enemies", 0))
	var alive_st := int(_enemy_seek.get("alive_structures", 0))
	var nearest_name := str(_enemy_seek.get("nearest_name", ""))
	var nearest_dist := float(_enemy_seek.get("nearest_dist", 0.0))
	var nearest_bearing := str(_enemy_seek.get("nearest_bearing", ""))
	var nearest_arrow := str(_enemy_seek.get("nearest_arrow", ""))
	var nearest_atk := bool(_enemy_seek.get("nearest_attack_revealed", false))
	var pulse := 0.5 + 0.5 * sin(_hud_clock * 8.0)

	var bdr_col := Color(0.38, 0.94, 1.0, 0.76 + 0.24 * pulse) if passive_active else (
		Color(1.0, 0.30, 0.24, 0.92) if nearest_atk else Color(0.24, 0.54, 0.48, 0.85)
	)
	var bg_col := Color(0.05, 0.14, 0.19, 0.90) if passive_active else Color(0.04, 0.08, 0.12, 0.86)
	enemy_seek_card_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), bg_col)
	enemy_seek_card_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), bdr_col, false, 1.8 if passive_active else 1.2)
	enemy_seek_card_ctrl.draw_rect(Rect2(0, 0, 3.0, sz.y), bdr_col)

	if font == null:
		return
	# 顶部标题与被动侦测状态
	enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, 17.0), "被动寻敌", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.76, 0.96, 1.0) if passive_active else Color(0.86, 0.94, 0.98))
	var state_txt := "自动追踪" if passive_active else ("交火暴露" if nearest_atk else ("待机侦测" if (alive_e + alive_st) > 0 else "周边肃清"))
	var state_col := Color(0.42, 0.96, 1.0) if passive_active else (Color(1.0, 0.42, 0.34) if nearest_atk else Color(0.38, 0.96, 0.64))
	enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, 32.0), state_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, state_col)

	# 被动侦测进度条（久未见敌时自动蓄满并标出追踪）
	var bar_r := Rect2(8.0, 38.0, sz.x - 16.0, 4.0)
	enemy_seek_card_ctrl.draw_rect(bar_r, Color(0.09, 0.15, 0.20, 0.92))
	if passive_active:
		enemy_seek_card_ctrl.draw_rect(bar_r, Color(0.38, 0.94, 1.0, 0.72 + 0.28 * pulse))
	elif (alive_e + alive_st) > 0 and no_vis_t > 0.05:
		enemy_seek_card_ctrl.draw_rect(Rect2(bar_r.position, Vector2(bar_r.size.x * clampf(no_vis_t / passive_delay, 0.0, 1.0), bar_r.size.y)), Color(0.40, 0.88, 0.96, 0.85))
	elif nearest_atk:
		enemy_seek_card_ctrl.draw_rect(bar_r, Color(1.0, 0.32, 0.24, 0.88))
	else:
		enemy_seek_card_ctrl.draw_rect(bar_r, Color(0.30, 0.88, 0.58, 0.65))

	enemy_seek_card_ctrl.draw_line(Vector2(8.0, 48.0), Vector2(sz.x - 8.0, 48.0), Color(0.18, 0.30, 0.36, 0.85), 1.0)

	# 实时敌军/敌营计数
	var cnt_txt := "敌 %d · 营 %d" % [alive_e, alive_st]
	enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, 63.0), cnt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.56, 0.46) if (alive_e + alive_st) > 0 else Color(0.54, 0.82, 0.74))

	# 仅当被动寻敌激活或有攻击我方的已暴露目标时才显示精确方位与距离
	if not nearest_name.is_empty():
		var is_boss_n := bool(_enemy_seek.get("nearest_is_boss", false))
		var acol := Color(1.0, 0.80, 0.24) if is_boss_n else (Color(1.0, 0.28, 0.22) if nearest_atk else Color(0.42, 0.96, 1.0))
		enemy_seek_card_ctrl.draw_string(font, Vector2(10.0, 96.0), nearest_arrow, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, acol)
		enemy_seek_card_ctrl.draw_string(font, Vector2(36.0, 90.0), "%dm" % roundi(nearest_dist), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.96, 0.88))
		enemy_seek_card_ctrl.draw_string(font, Vector2(36.0, 104.0), nearest_bearing, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, acol)
		var short_name := nearest_name if nearest_name.length() <= 6 else (nearest_name.substr(0, 5) + "…")
		enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, 124.0), short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.96, 1.0))
	elif (alive_e + alive_st) > 0:
		enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, 94.0), "未标定", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.68, 0.82, 0.88))
		enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, 112.0), "久未见敌自动标", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.46, 0.88, 0.96))
		enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, 128.0), "交火立即标出", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.96, 0.56, 0.48))
	else:
		enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, 96.0), "周边肃清", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.46, 0.90, 0.68))
		enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, 114.0), "按指引推进", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.58, 0.74, 0.80))

	# 底部提示行
	var foot_txt := "红点追踪中" if passive_active else ("交火已标出" if nearest_atk else ("被动侦测待机" if (alive_e + alive_st) > 0 else "Tab/中键建造"))
	var foot_col := Color(0.42, 0.96, 1.0) if passive_active else (Color(1.0, 0.42, 0.34) if nearest_atk else Color(0.54, 0.70, 0.78))
	enemy_seek_card_ctrl.draw_string(font, Vector2(8.0, sz.y - 10.0), foot_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, foot_col)

## 绘制左下角图标化技能冷却栏（5 主技方块 + 3 紧凑机动/被动胶囊）
func _draw_skill_bar() -> void:
	if pause_overlay.visible or result_overlay.visible or transition_overlay.visible:
		return
	var sz := skill_bar_ctrl.size
	var font := ThemeDB.fallback_font
	skill_bar_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.08, 0.12, 0.86))
	skill_bar_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.36, 0.24, 0.24, 0.90), false, 1.2)

	var shield_hp := float(_player_state.get("shield_hp", 0.0))
	var shield_t := float(_player_state.get("shield_timer", 0.0))
	var shield_cd := float(_player_state.get("shield_cooldown", 0.0))
	var thermos := int(_player_state.get("thermos_charges", 0))
	var gren_cd := float(_player_state.get("grenade_cooldown", 0.0))
	var od_t := float(_player_state.get("overdrive_timer", 0.0))
	var od_cd := float(_player_state.get("overdrive_cooldown", 0.0))
	var melee_cd := float(_player_state.get("melee_cooldown", 0.0))
	var parry_t := float(_player_state.get("parry_timer", 0.0))

	var tiles := [
		{
			"key": "Q/C", "name": "金鳞", "icon": "shield",
			"active": shield_hp > 0.0, "active_txt": "%.1fs" % shield_t,
			"cd": 0.0 if shield_hp > 0.0 else shield_cd, "max_cd": 20.0,
			"accent": Color(0.46, 0.90, 0.96) if shield_hp > 0.0 else Color(0.98, 0.80, 0.34),
			"badge": "",
		},
		{
			"key": "H", "name": "热汤", "icon": "soup",
			"active": false, "active_txt": "",
			"cd": 0.0 if thermos > 0 else 99.0, "max_cd": 1.0,
			"accent": Color(0.36, 0.94, 0.62) if thermos > 0 else Color(0.42, 0.48, 0.54),
			"badge": str(thermos),
		},
		{
			"key": "G", "name": "燃烧瓶", "icon": "grenade",
			"active": false, "active_txt": "",
			"cd": gren_cd, "max_cd": 9.0,
			"accent": Color(1.0, 0.56, 0.22),
			"badge": "",
		},
		{
			"key": "X", "name": "超载", "icon": "bolt",
			"active": od_t > 0.0, "active_txt": "%.1fs" % od_t,
			"cd": 0.0 if od_t > 0.0 else od_cd, "max_cd": 18.0,
			"accent": Color(1.0, 0.26, 0.20) if od_t > 0.0 else Color(1.0, 0.80, 0.30),
			"badge": "",
		},
		{
			"key": "F", "name": "锅盖弹反", "icon": "lid",
			"active": parry_t > 0.0, "active_txt": "弹反",
			"cd": 0.0 if parry_t > 0.0 else melee_cd, "max_cd": 0.85,
			"accent": Color(1.0, 0.86, 0.28) if parry_t > 0.0 else Color(0.56, 0.78, 0.94),
			"badge": "",
		},
	]

	var tx := 10.0
	var tw := 58.0
	var th := 66.0
	var ty := 9.0
	for t_raw in tiles:
		var t: Dictionary = t_raw
		var cd := float(t.cd)
		var is_act := bool(t.active)
		var ready := (cd <= 0.0) and (str(t.badge) != "0")
		var acc: Color = t.accent
		var rect := Rect2(tx, ty, tw, th)
		var bg := Color(acc.r * 0.22, acc.g * 0.28, acc.b * 0.32, 0.94) if is_act else (Color(0.08, 0.14, 0.19, 0.92) if ready else Color(0.06, 0.09, 0.12, 0.88))
		var bdr := acc if (is_act or ready) else Color(0.24, 0.30, 0.36, 0.88)
		skill_bar_ctrl.draw_rect(rect, bg)

		# 纵向冷却进度底遮罩
		if cd > 0.0 and cd < 90.0:
			var cd_ratio := clampf(cd / maxf(0.1, float(t.max_cd)), 0.0, 1.0)
			skill_bar_ctrl.draw_rect(Rect2(tx + 1.0, ty + th * (1.0 - cd_ratio), tw - 2.0, th * cd_ratio), Color(0.18, 0.26, 0.34, 0.45))

		skill_bar_ctrl.draw_rect(rect, bdr, false, 1.6 if is_act else 1.2)

		# 按键角标
		var krect := Rect2(tx + 4.0, ty + 4.0, 26.0 if str(t.key).length() > 1 else 18.0, 14.0)
		skill_bar_ctrl.draw_rect(krect, Color(0.04, 0.09, 0.14, 0.92))
		if font != null:
			skill_bar_ctrl.draw_string(font, Vector2(krect.position.x + 4.0, krect.position.y + 11.0), str(t.key), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, acc if (ready or is_act) else Color(0.52, 0.58, 0.64))

		# 右上充能圆章（如热汤次数）
		if not str(t.badge).is_empty():
			var bc := Vector2(tx + tw - 10.0, ty + 11.0)
			skill_bar_ctrl.draw_circle(bc, 7.5, Color(0.16, 0.72, 0.42) if str(t.badge) != "0" else Color(0.32, 0.36, 0.40))
			if font != null:
				skill_bar_ctrl.draw_string(font, bc + Vector2(-3.0, 3.5), str(t.badge), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1))

		# 矢量中心图标
		var ic := Vector2(tx + tw * 0.5, ty + 34.0)
		var icol := acc if (ready or is_act) else Color(0.40, 0.46, 0.52)
		match str(t.icon):
			"shield":
				var sh := PackedVector2Array([
					ic + Vector2(0, -11), ic + Vector2(10, -6), ic + Vector2(8, 7),
					ic + Vector2(0, 13), ic + Vector2(-8, 7), ic + Vector2(-10, -6),
				])
				skill_bar_ctrl.draw_colored_polygon(sh, Color(icol.r, icol.g, icol.b, 0.35))
				skill_bar_ctrl.draw_polyline(PackedVector2Array([sh[0], sh[1], sh[2], sh[3], sh[4], sh[5], sh[0]]), icol, 1.8, true)
			"soup":
				skill_bar_ctrl.draw_arc(ic + Vector2(0, -1), 10.0, 0.0, PI, 14, icol, 2.2, true)
				skill_bar_ctrl.draw_line(ic + Vector2(-10, -1), ic + Vector2(10, -1), icol, 2.0)
				skill_bar_ctrl.draw_line(ic + Vector2(-4, -5), ic + Vector2(-3, -11), Color(1.0, 0.78, 0.46, 0.85 if ready else 0.35), 1.5)
				skill_bar_ctrl.draw_line(ic + Vector2(3, -5), ic + Vector2(4, -11), Color(1.0, 0.78, 0.46, 0.85 if ready else 0.35), 1.5)
			"grenade":
				var mtex := _get_molotov_icon()
				if mtex != null:
					var mrect := Rect2(ic.x - 16.0, ic.y - 16.0, 32.0, 32.0)
					var mtint := Color(1.0, 0.96, 0.92, 1.0) if (ready or is_act) else Color(0.42, 0.44, 0.48, 0.72)
					skill_bar_ctrl.draw_texture_rect(mtex, mrect, false, mtint)
					skill_bar_ctrl.draw_rect(mrect, Color(icol.r, icol.g, icol.b, 0.65 if ready else 0.28), false, 1.0)
				else:
					skill_bar_ctrl.draw_circle(ic + Vector2(0, 3), 7.5, Color(icol.r, icol.g, icol.b, 0.25))
					skill_bar_ctrl.draw_arc(ic + Vector2(0, 3), 7.5, 0.0, TAU, 18, icol, 1.8, true)
					skill_bar_ctrl.draw_rect(Rect2(ic + Vector2(-2.5, -10), Vector2(5, 6)), icol)
					skill_bar_ctrl.draw_circle(ic + Vector2(2, -11), 3.2, Color(1.0, 0.78, 0.22, 0.9 if ready else 0.35))
			"bolt":
				var bolt := PackedVector2Array([
					ic + Vector2(2, -12), ic + Vector2(-7, 1), ic + Vector2(0, 1),
					ic + Vector2(-3, 12), ic + Vector2(8, -2), ic + Vector2(1, -2),
				])
				skill_bar_ctrl.draw_colored_polygon(bolt, icol)
			"lid":
				skill_bar_ctrl.draw_circle(ic, 10.0, Color(icol.r, icol.g, icol.b, 0.22))
				skill_bar_ctrl.draw_arc(ic, 10.0, 0.0, TAU, 20, Color(0.92, 0.74, 0.36) if ready else icol, 2.0, true)
				skill_bar_ctrl.draw_circle(ic, 2.6, Color(0.92, 0.74, 0.36) if ready else icol)

		# 冷却大秒数居中覆盖 / 底部标签
		if font != null:
			if cd > 0.0 and cd < 90.0:
				var ctxt := "%.1f" % cd
				var cw := font.get_string_size(ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				skill_bar_ctrl.draw_string(font, Vector2(ic.x - cw * 0.5, ic.y + 5.0), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.86, 0.46))
			var foot := str(t.active_txt) if is_act else str(t.name)
			var fw := font.get_string_size(foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			skill_bar_ctrl.draw_string(font, Vector2(tx + (tw - fw) * 0.5, ty + th - 5.0), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, acc if (is_act or ready) else Color(0.52, 0.58, 0.64))

		tx += tw + 7.0

	# 分割线与右侧 3 条机动/被动胶囊
	skill_bar_ctrl.draw_line(Vector2(tx + 2.0, 12.0), Vector2(tx + 2.0, sz.y - 12.0), Color(0.18, 0.28, 0.35), 1.0)
	var px := tx + 11.0
	var pw := sz.x - px - 10.0
	var roll_cd := float(_player_state.get("roll_cooldown", 0.0))
	var slide_cd := float(_player_state.get("slide_cooldown", 0.0))
	var flak_cd := float(_player_state.get("flak_cooldown", 0.0))
	var flak_act := int(_player_state.get("flak_active", 0))
	var pills := [
		{"k": "Alt/V", "n": "翻滚", "s": "就绪" if roll_cd <= 0.0 else "%.1fs" % roll_cd, "ok": roll_cd <= 0.0, "c": Color(0.36, 0.96, 0.66)},
		{"k": "Ctrl", "n": "滑铲", "s": "就绪" if slide_cd <= 0.0 else "%.1fs" % slide_cd, "ok": slide_cd <= 0.0, "c": Color(0.46, 0.92, 1.0)},
		{"k": "被动", "n": "龙卫截空", "s": "驰援%d" % flak_act if flak_act > 0 else ("就绪" if flak_cd <= 0.0 else "%.0fs" % flak_cd), "ok": flak_act > 0 or flak_cd <= 0.0, "c": Color(1.0, 0.84, 0.36) if flak_act > 0 else Color(0.46, 0.92, 1.0)},
	]
	var py := 9.0
	for p_raw in pills:
		var p: Dictionary = p_raw
		var pr := Rect2(px, py, pw, 20.0)
		var ok := bool(p.ok)
		var pc: Color = p.c
		skill_bar_ctrl.draw_rect(pr, Color(0.07, 0.14, 0.20, 0.92) if ok else Color(0.06, 0.10, 0.14, 0.84))
		skill_bar_ctrl.draw_rect(pr, Color(pc.r, pc.g, pc.b, 0.55) if ok else Color(0.18, 0.26, 0.32), false, 1.0)
		if font != null:
			skill_bar_ctrl.draw_string(font, Vector2(px + 6.0, py + 13.5), str(p.k), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, pc if ok else Color(0.48, 0.58, 0.66))
			skill_bar_ctrl.draw_string(font, Vector2(px + 42.0, py + 13.5), str(p.n), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.90, 0.96, 1.0) if ok else Color(0.58, 0.66, 0.72))
			var stxt := str(p.s)
			var sw := font.get_string_size(stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			skill_bar_ctrl.draw_string(font, Vector2(px + pw - 6.0 - sw, py + 13.5), stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, pc if ok else Color(1.0, 0.84, 0.44))
		py += 23.0

func _draw_overhead_bars() -> void:
	enemy_overhead_bars_drawn = 0
	if pause_overlay.visible or result_overlay.visible or overhead_camera == null or not is_instance_valid(overhead_camera):
		return
	var view_size := overhead_layer.size
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var center := view_size * 0.5
	var cam_pos := overhead_camera.global_position
	var font := ThemeDB.fallback_font

	var projected: Array = []
	for bar_raw in overhead_bars:
		var bar: Dictionary = bar_raw
		var wpos: Vector3 = bar.get("world_pos", Vector3.ZERO)
		if overhead_camera.is_position_behind(wpos):
			continue
		var dist := cam_pos.distance_to(wpos)
		if dist > 82.0:
			continue
		var spt := overhead_camera.unproject_position(wpos)
		if spt.x < -80.0 or spt.x > view_size.x + 80.0 or spt.y < -60.0 or spt.y > view_size.y + 60.0:
			continue
		projected.append({"bar": bar, "spt": spt, "dist": dist, "aim_d": spt.distance_to(center)})

	projected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dist) > float(b.dist))

	for it_raw in projected:
		var it: Dictionary = it_raw
		var bar: Dictionary = it.bar
		var spt: Vector2 = it.spt
		var dist: float = float(it.dist)
		var aim_d: float = float(it.aim_d)

		var team := str(bar.get("team", "enemy"))
		var is_boss := bool(bar.get("is_boss", false))
		var is_veh := bool(bar.get("is_vehicle", false))
		var is_struct := bool(bar.get("is_structure", false))
		var hp_val := float(bar.get("hp", 0.0))
		var max_hp_val := maxf(1.0, float(bar.get("max_hp", 1.0)))
		var ratio := clampf(hp_val / max_hp_val, 0.0, 1.0)
		var trail := clampf(float(_bar_trails.get(str(bar.get("id", "")), ratio)), ratio, 1.0)
		var focused := aim_d <= 125.0 and dist <= 62.0
		if team == "enemy":
			var is_marked := bool(bar.get("marked", false))
			var has_los := bool(bar.get("has_los", true))
			if not is_marked and ratio >= 0.999 and not (focused and has_los and dist <= 55.0):
				continue
			enemy_overhead_bars_drawn += 1

		var dist_scale := clampf(1.0 - (dist - 12.0) / 72.0, 0.68, 1.15)
		var base_w := 124.0 if is_boss else (102.0 if is_struct else (86.0 if is_veh else 66.0))
		var base_h := 11.0 if is_boss else (10.0 if is_struct else (9.0 if is_veh else 7.5))
		var bw := base_w * dist_scale * (1.16 if focused else 1.0)
		var bh := base_h * (1.15 if focused else 1.0)
		var bx := spt.x - bw * 0.5
		var by := spt.y - bh - 4.0

		var pad := 2.0
		var border_col := Color(1.0, 0.84, 0.24, 0.96) if (is_boss or focused) else Color(0.03, 0.04, 0.06, 0.96)
		overhead_layer.draw_rect(Rect2(bx - pad, by - pad, bw + pad * 2.0, bh + pad * 2.0), border_col)
		overhead_layer.draw_rect(Rect2(bx, by, bw, bh), Color(0.08, 0.10, 0.14, 0.92))

		if trail > ratio + 0.005:
			overhead_layer.draw_rect(Rect2(bx, by, bw * trail, bh), Color(1.0, 0.96, 0.85, 0.88))

		var ally_hc := ChroniclesCatalog.ally_house_color()
		var enemy_hc := ChroniclesCatalog.enemy_house_color()
		var fill_col := Color(enemy_hc.r, enemy_hc.g, enemy_hc.b, 0.98)
		if team == "ally" or team == "flak":
			fill_col = Color(ally_hc.r, ally_hc.g, ally_hc.b, 0.98)
		elif is_boss:
			fill_col = Color(enemy_hc.r, enemy_hc.g, enemy_hc.b, 0.98)
		elif is_struct:
			fill_col = Color(enemy_hc.r, enemy_hc.g, enemy_hc.b, 0.98).lightened(0.06)
		elif is_veh:
			fill_col = Color(enemy_hc.r, enemy_hc.g, enemy_hc.b, 0.98).lightened(0.10)
		overhead_layer.draw_rect(Rect2(bx, by, bw * ratio, bh), fill_col)
		overhead_layer.draw_rect(Rect2(bx, by, bw * ratio, 2.0), Color(1.0, 1.0, 1.0, 0.32))

		var show_label := focused or is_boss or is_struct or is_veh or dist <= 32.0 or ratio < 0.99
		if show_label and font != null:
			var uname := str(bar.get("name", ""))
			var albl := str(bar.get("armor_label", ""))
			var label_txt := "%s [%s]" % [uname, albl] if not albl.is_empty() else uname
			if focused or is_boss or is_struct:
				label_txt += " %d/%d" % [ceili(hp_val), roundi(max_hp_val)]
			var fsz := 12 if (focused or is_boss or is_struct) else 11
			var tw := font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			var tx := spt.x - tw * 0.5
			var ty := by - 5.0
			overhead_layer.draw_string(font, Vector2(tx + 1.0, ty + 1.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.0, 0.0, 0.0, 0.95))
			var ally_txt := ally_hc.lightened(0.32)
			var enemy_txt := enemy_hc.lightened(0.38)
			var txt_col := Color(1.0, 0.88, 0.40) if is_boss else (ally_txt if (team == "ally" or team == "flak") else enemy_txt)
			overhead_layer.draw_string(font, Vector2(tx, ty), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, txt_col)

	if font != null:
		for fl_raw in _damage_floaters:
			var fl: Dictionary = fl_raw
			var fpos: Vector3 = fl.world_pos
			if overhead_camera.is_position_behind(fpos):
				continue
			var fp := overhead_camera.unproject_position(fpos)
			var alpha := clampf(float(fl.ttl) / maxf(0.01, float(fl.max_ttl)), 0.0, 1.0)
			var ftxt := str(fl.text)
			var fsz := int(fl.font_size)
			var col: Color = fl.color
			col.a = alpha
			var tw := font.get_string_size(ftxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			overhead_layer.draw_string(font, Vector2(fp.x - tw * 0.5 + 1.5, fp.y + 1.5), ftxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.0, 0.0, 0.0, alpha * 0.95))
			overhead_layer.draw_string(font, Vector2(fp.x - tw * 0.5, fp.y), ftxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)

func _draw_radar() -> void:
	if pause_overlay.visible or result_overlay.visible or radar_data.is_empty():
		return
	var center := radar_ctrl.size * 0.5
	var rad := minf(center.x, center.y) - 4.0
	radar_ctrl.draw_circle(center, rad, Color(0.04, 0.08, 0.11, 0.86))
	radar_ctrl.draw_arc(center, rad, 0.0, TAU, 48, Color(0.35, 0.72, 0.62, 0.88), 2.0)
	radar_ctrl.draw_arc(center, rad * 0.5, 0.0, TAU, 36, Color(0.24, 0.48, 0.44, 0.45), 1.0)
	radar_ctrl.draw_line(center + Vector2(-rad, 0), center + Vector2(rad, 0), Color(0.24, 0.48, 0.44, 0.35), 1.0)
	radar_ctrl.draw_line(center + Vector2(0, -rad), center + Vector2(0, rad), Color(0.24, 0.48, 0.44, 0.35), 1.0)

	var ppos: Vector3 = radar_data.get("player_pos", Vector3.ZERO)
	var pyaw: float = float(radar_data.get("player_yaw", 0.0))
	var radar_range := maxf(30.0, float(radar_data.get("range", 46.0)))
	var scale_r := rad / radar_range
	var to_radar := func(w: Vector3) -> Vector2:
		var dx := w.x - ppos.x
		var dz := w.z - ppos.z
		var c := cos(-pyaw)
		var s := sin(-pyaw)
		var rx := dx * c - dz * s
		var rz := dx * s + dz * c
		var v := Vector2(rx, rz) * scale_r
		if v.length() > rad - 5.0:
			v = v.normalized() * (rad - 5.0)
		return center + v

	var ally_rc := ChroniclesCatalog.ally_house_color()
	var enemy_rc := ChroniclesCatalog.enemy_house_color()
	if bool(radar_data.get("has_radio", true)):
		var rpt: Vector2 = to_radar.call(radar_data.get("radio_pos", Vector3.ZERO))
		radar_ctrl.draw_rect(Rect2(rpt - Vector2(4, 4), Vector2(8, 8)), ally_rc)
		radar_ctrl.draw_rect(Rect2(rpt - Vector2(2, 2), Vector2(4, 4)), Color(0.95, 1.0, 0.98))
	var wpos: Vector3 = radar_data.get("waypoint_pos", Vector3.INF)
	if wpos.is_finite():
		var wpt: Vector2 = to_radar.call(wpos)
		var wcol: Color = _nav_state.get("color", Color(0.35, 1.0, 0.84))
		radar_ctrl.draw_line(center, wpt, Color(wcol.r, wcol.g, wcol.b, 0.45), 1.4)
		radar_ctrl.draw_colored_polygon(PackedVector2Array([
			wpt + Vector2(0, -6),
			wpt + Vector2(6, 0),
			wpt + Vector2(0, 6),
			wpt + Vector2(-6, 0),
		]), wcol)
	var spt: Vector2 = to_radar.call(radar_data.get("soup_pos", Vector3.ZERO))
	radar_ctrl.draw_circle(spt, 3.5, Color(1.0, 0.68, 0.24))
	var col_radar_pulse := 0.55 + 0.45 * sin(_hud_clock * 5.0)
	for cp in radar_data.get("collectibles", []):
		var cpt: Vector2 = to_radar.call(cp)
		radar_ctrl.draw_arc(cpt, 6.2 + col_radar_pulse * 2.2, 0.0, TAU, 16, Color(1.0, 0.86, 0.30, 0.55 * col_radar_pulse), 1.4)
		radar_ctrl.draw_colored_polygon(PackedVector2Array([
			cpt + Vector2(0, -5.0),
			cpt + Vector2(5.0, 0),
			cpt + Vector2(0, 5.0),
			cpt + Vector2(-5.0, 0),
		]), Color(1.0, 0.90, 0.34))
		radar_ctrl.draw_circle(cpt, 1.6, Color(1.0, 1.0, 0.85))
	for mp in radar_data.get("medkits", []):
		radar_ctrl.draw_circle(to_radar.call(mp), 3.2, Color(0.35, 1.0, 0.45))
	for fp in radar_data.get("flaks", []):
		var fpt: Vector2 = to_radar.call(fp)
		radar_ctrl.draw_circle(fpt, 3.6, ally_rc)
		radar_ctrl.draw_circle(fpt, 1.5, Color(0.95, 1.0, 1.0))
	for dp in radar_data.get("defenses", []):
		var dpt: Vector2 = to_radar.call(dp)
		radar_ctrl.draw_rect(Rect2(dpt - Vector2(3, 3), Vector2(6, 6)), ally_rc)
	var scan_radar_active := bool(radar_data.get("scan_active", false))
	var scan_pulse_age := float(radar_data.get("scan_pulse_age", 99.0))
	if scan_pulse_age < 1.35:
		var pt := clampf(scan_pulse_age / 1.35, 0.0, 1.0)
		var pr_rad := maxf(4.0, rad * pt)
		radar_ctrl.draw_arc(center, pr_rad, 0.0, TAU, 40, Color(0.36, 0.94, 1.0, (1.0 - pt) * 0.88), 2.2)

	for pp in radar_data.get("power_plants", []):
		var ppt: Vector2 = to_radar.call(pp)
		radar_ctrl.draw_rect(Rect2(ppt - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.86, 0.28))
		radar_ctrl.draw_rect(Rect2(ppt - Vector2(4, 4), Vector2(8, 8)), ally_rc, false, 1.3)
	for al in radar_data.get("allies", []):
		var apt: Vector2 = to_radar.call(al.pos)
		var acol := ally_rc.lightened(0.20) if bool(al.get("aa", false)) else ally_rc
		radar_ctrl.draw_circle(apt, 2.5, acol)
		if bool(al.get("paradrop", false)):
			var para_r := 4.5 + 2.2 * (0.5 + 0.5 * sin(_hud_clock * 11.0))
			radar_ctrl.draw_arc(apt, para_r, 0.0, TAU, 16, Color(ally_rc.r, ally_rc.g, ally_rc.b, 0.88), 1.3)
	var scan_ring_p := 0.5 + 0.5 * sin(_hud_clock * 10.0)
	for st in radar_data.get("structures", []):
		var stp: Vector2 = to_radar.call(st.pos)
		var skind := str(st.get("kind", ""))
		var st_pwr := bool(st.get("powered", true))
		var sz := 9.0 if bool(st.get("spawner", false)) else 6.0
		if skind == "ENEMY_CONYARD":
			sz = 13.0
			radar_ctrl.draw_rect(Rect2(stp - Vector2(6.5, 6.5), Vector2(13.0, 13.0)), Color(1.0, 0.82, 0.20))
			radar_ctrl.draw_rect(Rect2(stp - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), enemy_rc)
		elif skind == "ENEMY_POWER":
			sz = 8.0
			radar_ctrl.draw_rect(Rect2(stp - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color(0.98, 0.92, 0.26))
			radar_ctrl.draw_rect(Rect2(stp - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), enemy_rc, false, 1.3)
		elif skind == "ENEMY_REFINERY":
			sz = 9.0
			radar_ctrl.draw_rect(Rect2(stp - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), Color(1.0, 0.64, 0.16))
			radar_ctrl.draw_rect(Rect2(stp - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), enemy_rc, false, 1.1)
		elif skind == "BUILD_SITE":
			sz = 10.0
			var bcol := Color(enemy_rc.r, enemy_rc.g, enemy_rc.b, 0.55 + 0.45 * scan_ring_p)
			radar_ctrl.draw_rect(Rect2(stp - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), bcol, false, 1.6)
			radar_ctrl.draw_line(stp + Vector2(-3.5, 0.0), stp + Vector2(3.5, 0.0), bcol, 1.2)
			radar_ctrl.draw_line(stp + Vector2(0.0, -3.5), stp + Vector2(0.0, 3.5), bcol, 1.2)
		elif skind == "ENEMY_PRISM":
			sz = 10.0
			var pcol := enemy_rc.lightened(0.18) if st_pwr else Color(0.46, 0.50, 0.56)
			radar_ctrl.draw_colored_polygon(PackedVector2Array([
				stp + Vector2(0, -5.0), stp + Vector2(5.0, 0), stp + Vector2(0, 5.0), stp + Vector2(-5.0, 0),
			]), pcol)
		else:
			var scol := enemy_rc.lightened(0.12) if bool(st.get("spawner", false)) else enemy_rc
			radar_ctrl.draw_rect(Rect2(stp - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), scol)
		if bool(st.get("attack_revealed", false)):
			radar_ctrl.draw_arc(stp, sz * 0.72 + scan_ring_p * 2.6, 0.0, TAU, 16, Color(1.0, 0.24, 0.18, 0.88), 1.5)
		elif scan_radar_active:
			radar_ctrl.draw_arc(stp, sz * 0.72 + scan_ring_p * 2.5, 0.0, TAU, 16, Color(0.38, 0.94, 1.0, 0.78), 1.3)
	for e in radar_data.get("enemies", []):
		var ep: Vector2 = to_radar.call(e.pos)
		var is_b := bool(e.get("boss", false))
		var is_v := bool(e.get("veh", false))
		var is_atk_e := bool(e.get("attack_revealed", false))
		var e_rad := 5.2 if is_b else (4.2 if is_v else (3.6 if bool(e.air) else 3.0))
		radar_ctrl.draw_circle(ep, e_rad, enemy_rc)
		if is_b:
			radar_ctrl.draw_arc(ep, e_rad + 1.2, 0.0, TAU, 16, Color(1.0, 0.86, 0.28, 0.96), 1.6)
		if is_atk_e:
			radar_ctrl.draw_arc(ep, e_rad + 2.4 + scan_ring_p * 2.5, 0.0, TAU, 16, Color(1.0, 0.26, 0.20, 0.88), 1.4)
		elif scan_radar_active:
			radar_ctrl.draw_arc(ep, e_rad + 2.4 + scan_ring_p * 2.2, 0.0, TAU, 16, Color(0.38, 0.94, 1.0, 0.82), 1.2)

	var p_tri := PackedVector2Array([center + Vector2(0, -6), center + Vector2(-4, 4), center + Vector2(4, 4)])
	radar_ctrl.draw_colored_polygon(p_tri, ally_rc)
	radar_ctrl.draw_polyline(PackedVector2Array([p_tri[0], p_tri[1], p_tri[2], p_tri[0]]), Color(1.0, 0.96, 0.72), 1.2, true)

## 动态 6 态瞄准头（常规 / ADS / 金鳞卧倒 / 低弹 [R] / 换弹环形进度 / 装填完成收束 & 击杀 X）
func _draw_crosshair() -> void:
	if pause_overlay.visible or result_overlay.visible or transition_overlay.visible or _build_wheel_open_anim > 0.08:
		return
	var c := crosshair.size * 0.5
	var font := ThemeDB.fallback_font

	if crosshair_reloading:
		# 1. 换弹变形：原十字刻度外扩并淡出至 28%（明确告知不可射击）
		var dim_col := Color(0.84, 0.94, 1.0, 0.28)
		var out_gap := 27.0
		var out_len := 7.0
		crosshair.draw_line(c + Vector2(-out_gap - out_len, 0), c + Vector2(-out_gap, 0), dim_col, 1.8)
		crosshair.draw_line(c + Vector2(out_gap, 0), c + Vector2(out_gap + out_len, 0), dim_col, 1.8)
		crosshair.draw_line(c + Vector2(0, -out_gap - out_len), c + Vector2(0, -out_gap), dim_col, 1.8)
		crosshair.draw_line(c + Vector2(0, out_gap), c + Vector2(0, out_gap + out_len), dim_col, 1.8)

		# 2. 中心环形装填进度弧（超载换弹亮琥珀金，常规亮青白）
		var ring_r := 22.0
		var arc_col := Color(1.0, 0.84, 0.34, 0.98) if crosshair_reload_overdrive else Color(0.46, 0.94, 1.0, 0.98)
		crosshair.draw_circle(c, ring_r, Color(0.03, 0.08, 0.12, 0.44))
		crosshair.draw_arc(c, ring_r, 0.0, TAU, 36, Color(0.14, 0.26, 0.34, 0.85), 3.4, true)
		var start_a := -PI * 0.5
		var sweep_a := TAU * clampf(crosshair_reload_progress, 0.02, 1.0)
		crosshair.draw_arc(c, ring_r, start_a, start_a + sweep_a, 36, arc_col, 3.8, true)

		# 进度前缘高光点
		var tip_a := start_a + sweep_a
		crosshair.draw_circle(c + Vector2(cos(tip_a), sin(tip_a)) * ring_r, 3.0, Color(1.0, 1.0, 1.0, 0.98))

		# 反向旋转内层战术双短弧
		var rot := -_hud_clock * (6.2 if crosshair_reload_overdrive else 3.8)
		var inner_col := Color(1.0, 0.88, 0.48, 0.72)
		crosshair.draw_arc(c, 15.0, rot, rot + 1.05, 12, inner_col, 1.5, true)
		crosshair.draw_arc(c, 15.0, rot + PI, rot + PI + 1.05, 12, inner_col, 1.5, true)

		# 中心倒计时秒数 + 下方极简装填标识
		if font != null:
			var rtxt := "%.1fs" % maxf(0.0, crosshair_reload_timer)
			var rw := font.get_string_size(rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			crosshair.draw_string(font, c + Vector2(-rw * 0.5, 4.0), rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.99, 1.0, 0.98))
			var sub := "超载装填" if crosshair_reload_overdrive else "装填中"
			var sw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			crosshair.draw_string(font, c + Vector2(-sw * 0.5, 38.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, arc_col)
	else:
		# 常规 / ADS / 金鳞卧倒 / 过载炽红 / 低弹态
		var col := Color(1.0, 0.84, 0.28, 0.96) if crosshair_gold else (Color(1.0, 0.36, 0.28, 0.96) if crosshair_overdrive else (Color(1.0, 0.72, 0.48, 0.94) if crosshair_low_ammo else Color(0.95, 0.98, 1.0, 0.90)))
		var gap := crosshair_spread
		var len_px := 9.0 if not crosshair_ads else 8.0
		var thick := 2.4 if (crosshair_gold or crosshair_overdrive) else 2.0
		crosshair.draw_line(c + Vector2(-gap - len_px, 0), c + Vector2(-gap, 0), col, thick)
		crosshair.draw_line(c + Vector2(gap, 0), c + Vector2(gap + len_px, 0), col, thick)
		crosshair.draw_line(c + Vector2(0, -gap - len_px), c + Vector2(0, -gap), col, thick)
		crosshair.draw_line(c + Vector2(0, gap), c + Vector2(0, gap + len_px), col, thick)
		var dot_col := Color(1.0, 0.16, 0.12, 0.99) if crosshair_overdrive else (Color(1.0, 0.36, 0.28, 0.98) if crosshair_low_ammo else col)
		crosshair.draw_circle(c, 2.5 if crosshair_overdrive else 2.2, dot_col)

		if crosshair_overdrive:
			# 过载炽红四角斜向疾速刻度（呼吸律动，不遮挡中心目标）
			var od_p := 0.72 + 0.28 * sin(_hud_clock * 14.0)
			var od_r1 := gap + len_px + 4.5 + od_p * 1.5
			var od_r2 := od_r1 + 5.5
			var od_col := Color(1.0, 0.22, 0.16, 0.84 * od_p)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var d_vec := Vector2(sx, sy).normalized()
					crosshair.draw_line(c + d_vec * od_r1, c + d_vec * od_r2, od_col, 1.8)

		if crosshair_ads and not crosshair_gold:
			crosshair.draw_arc(c, 20.0, 0.0, TAU, 32, Color(0.54, 0.92, 1.0, 0.22), 1.0, true)

		if crosshair_gold:
			# 金鳞卧倒四角架枪锚框 + ×2.5 微标
			var b := 15.0
			var bl := 5.0
			var bcol := Color(1.0, 0.84, 0.34, 0.65)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var p := c + Vector2(sx * b, sy * b)
					crosshair.draw_line(p, p + Vector2(-sx * bl, 0), bcol, 1.5)
					crosshair.draw_line(p, p + Vector2(0, -sy * bl), bcol, 1.5)
			if font != null:
				crosshair.draw_string(font, c + Vector2(-11.0, 29.0), "×2.5", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.86, 0.36, 0.90))

		# 左右极淡微弧（右=弹匣余量，左=护盾余量）
		var side_r := 36.0
		var mag_a := lerpf(0.45, -0.45, crosshair_mag_ratio)
		crosshair.draw_arc(c, side_r, -0.45, 0.45, 16, Color(0.92, 0.96, 1.0, 0.14), 2.0, true)
		if crosshair_mag_ratio > 0.01:
			var mcol := Color(1.0, 0.38, 0.30, 0.80) if crosshair_low_ammo else Color(0.92, 0.96, 1.0, 0.42)
			crosshair.draw_arc(c, side_r, mag_a, 0.45, 16, mcol, 2.2, true)
		if crosshair_shield_ratio > 0.01:
			var sh_a := lerpf(PI - 0.45, PI + 0.45, crosshair_shield_ratio)
			crosshair.draw_arc(c, side_r, PI - 0.45, sh_a, 16, Color(0.46, 0.90, 0.96, 0.56), 2.2, true)

		# 低弹预警底部红弧 + 右侧脉冲 [R]
		if crosshair_low_ammo:
			var lp := 0.55 + 0.45 * sin(_hud_clock * 12.0)
			var warn_col := Color(1.0, 0.36, 0.28, lp)
			crosshair.draw_arc(c, 26.0, PI * 0.5 - 0.58, PI * 0.5 + 0.58, 16, warn_col, 2.8, true)
			if font != null:
				var rbox := Rect2(c + Vector2(28.0, -9.0), Vector2(20.0, 18.0))
				crosshair.draw_rect(rbox, Color(0.28, 0.08, 0.08, 0.88 * lp))
				crosshair.draw_rect(rbox, warn_col, false, 1.2)
				crosshair.draw_string(font, rbox.position + Vector2(6.0, 13.0), "R", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.84, 0.80, lp))

	# 换弹完成瞬间“咔哒”收束亮环
	if _reload_complete_flash > 0.0:
		var ft := _reload_complete_flash / 0.18
		var snap_r := lerpf(10.0, 28.0, ft)
		crosshair.draw_arc(c, snap_r, 0.0, TAU, 32, Color(0.74, 0.98, 1.0, ft * 0.85), 2.2, true)

	# 命中 / 击杀反馈 X
	if hitmarker_timer > 0.0:
		var hcol := Color(1.0, 0.30, 0.24, 0.98) if hitmarker_kill else Color(1.0, 0.92, 0.55, 0.95)
		var d1 := 6.0
		var d2 := 15.0 if hitmarker_kill else 12.0
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				crosshair.draw_line(c + Vector2(sx * d1, sy * d1), c + Vector2(sx * d2, sy * d2), hcol, 2.4)

## 常规主流顶部超宽横向大 Boss 血条（占屏宽 62% 居中横贯最上方 + 延迟掉血缓冲 + 多阶段刻度 + 聚能红光预警）
func _draw_boss_big_bar() -> void:
	if boss_bar_ctrl == null or _boss_state.is_empty():
		return
	var bname := str(_boss_state.get("name", ""))
	var bhp := float(_boss_state.get("hp", 0.0))
	var bmax := maxf(1.0, float(_boss_state.get("max_hp", 1.0)))
	if bname.is_empty() or bhp <= 0.0:
		return

	var sz := boss_bar_ctrl.size
	var total_w := sz.x
	var bar_w := clampf(total_w * 0.62, minf(total_w - 40.0, 620.0), 1180.0)
	var x0 := (total_w - bar_w) * 0.5
	var ratio := clampf(float(_boss_state.get("ratio", bhp / bmax)), 0.0, 1.0)
	var trail := clampf(float(_boss_state.get("trail", ratio)), ratio, 1.0)
	var phase_num := int(_boss_state.get("phase", 1))
	var form_num := int(_boss_state.get("form", 1))
	var bars_total := maxi(1, int(_boss_state.get("bars_total", 1)))
	var in_cutscene := bool(_boss_state.get("cutscene", false))
	var phase_lbl := str(_boss_state.get("phase_label", ""))
	var armor_lbl := str(_boss_state.get("armor_label", ""))
	var charge_r := clampf(float(_boss_state.get("charge_ratio", 0.0)), 0.0, 1.0)
	var tele_txt := str(_boss_state.get("telegraph", ""))
	var is_shielded := bool(_boss_state.get("shielded", false))
	var is_duel_1v1 := bool(_boss_state.get("duel_1v1", false))
	var is_major := bool(_boss_state.get("is_major", false))
	var font := ThemeDB.fallback_font
	var pulse := 0.5 + 0.5 * sin(_hud_clock * (12.0 if (charge_r > 0.01 or in_cutscene) else (7.5 if form_num >= 2 else 3.8)))

	# 顶部柔和半透暗幕衬底，保证在雪地亮景中依然具备极高对比度与仪式感
	var bg_rect := Rect2(x0 - 18.0, 0.0, bar_w + 36.0, 66.0 if tele_txt.is_empty() else 90.0)
	boss_bar_ctrl.draw_rect(bg_rect, Color(0.06, 0.03, 0.11, 0.82) if form_num >= 2 else Color(0.05, 0.02, 0.03, 0.72))
	var frame_col := Color(0.34, 0.88, 1.0, 0.78 + 0.22 * pulse) if is_shielded else (Color(0.86, 0.32, 1.0, 0.82 + 0.18 * pulse) if form_num >= 2 else (Color(1.0, 0.32, 0.20, 0.75 + 0.25 * pulse) if charge_r > 0.01 else Color(0.95, 0.66, 0.26, 0.72)))
	boss_bar_ctrl.draw_line(Vector2(bg_rect.position.x, bg_rect.position.y), Vector2(bg_rect.end.x, bg_rect.position.y), frame_col, 2.2)
	boss_bar_ctrl.draw_line(Vector2(bg_rect.position.x + 18.0, bg_rect.end.y), Vector2(bg_rect.end.x - 18.0, bg_rect.end.y), Color(frame_col.r, frame_col.g, frame_col.b, 0.45), 1.4)

	# 1. 标题行：左（BOSS 徽章 + 双血条管数灯 + 名称 + 护甲标签） / 右（阶段徽章 + 精确血量与百分比）
	if font != null:
		var title_y := 22.0
		var badge_rect := Rect2(x0, 5.0, 56.0, 20.0)
		var badge_bg := Color(0.58, 0.14, 0.72, 0.96) if form_num >= 2 else Color(0.62, 0.18, 0.12, 0.94)
		boss_bar_ctrl.draw_rect(badge_rect, badge_bg)
		boss_bar_ctrl.draw_rect(badge_rect, Color(0.54, 0.96, 1.0, 0.95) if form_num >= 2 else Color(1.0, 0.80, 0.36, 0.92), false, 1.3)
		boss_bar_ctrl.draw_string(font, Vector2(x0 + 7.0, 20.0), "★觉醒" if form_num >= 2 else "★BOSS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.94, 0.72))

		# 双血条生命管指示菱珠（只狼/魂系多管血标识：一阶段亮2颗、二阶段亮1颗红紫终极管）
		var name_x_off := 66.0
		if bars_total >= 2:
			var remain_bars := maxi(1, bars_total - form_num + 1)
			for bi in bars_total:
				var cx := x0 + 68.0 + float(bi) * 14.0
				var cy := 15.0
				var lit := bi < remain_bars
				var dcol := (Color(0.96, 0.34, 0.86, 0.98) if form_num >= 2 else Color(1.0, 0.34, 0.24, 0.98)) if lit else Color(0.24, 0.20, 0.28, 0.80)
				var pts := PackedVector2Array([Vector2(cx, cy - 5.0), Vector2(cx + 5.0, cy), Vector2(cx, cy + 5.0), Vector2(cx - 5.0, cy)])
				boss_bar_ctrl.draw_colored_polygon(pts, dcol)
				boss_bar_ctrl.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.0, 0.92, 0.68, 0.92) if lit else Color(0.42, 0.38, 0.48, 0.65), 1.2)
			name_x_off += float(bars_total) * 14.0 + 10.0

		var name_col := Color(0.86, 0.64, 1.0) if form_num >= 2 else Color(1.0, 0.88, 0.54)
		var name_pos := Vector2(x0 + name_x_off, title_y)
		boss_bar_ctrl.draw_string(font, name_pos + Vector2(1.5, 1.5), bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.0, 0.0, 0.0, 0.88))
		boss_bar_ctrl.draw_string(font, name_pos, bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, name_col)

		if not armor_lbl.is_empty():
			var name_w := font.get_string_size(bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var arm_txt := "[%s]" % armor_lbl
			var arm_pos := Vector2(name_pos.x + 10.0 + name_w, title_y - 1.0)
			boss_bar_ctrl.draw_string(font, arm_pos + Vector2(1.0, 1.0), arm_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.0, 0.0, 0.0, 0.82))
			boss_bar_ctrl.draw_string(font, arm_pos, arm_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.68, 0.88, 1.0))

		var hp_txt := "%d / %d  (%d%%)" % [ceili(bhp), int(bmax), roundi(ratio * 100.0)]
		var hp_w := font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var hp_pos := Vector2(x0 + bar_w - hp_w, title_y - 1.0)
		boss_bar_ctrl.draw_string(font, hp_pos + Vector2(1.0, 1.0), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.0, 0.0, 0.0, 0.88))
		boss_bar_ctrl.draw_string(font, hp_pos, hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.94, 0.88))

		if not phase_lbl.is_empty():
			var p_w := font.get_string_size(phase_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var p_col := Color(0.96, 0.46, 1.0) if form_num >= 2 else (Color(1.0, 0.46, 0.30) if phase_num >= 2 else Color(1.0, 0.82, 0.42))
			var p_pos := Vector2(hp_pos.x - p_w - 16.0, title_y - 1.0)
			boss_bar_ctrl.draw_string(font, p_pos + Vector2(1.0, 1.0), phase_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.0, 0.0, 0.0, 0.85))
			boss_bar_ctrl.draw_string(font, p_pos, phase_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, p_col)

	# 2. 24px 厚重超宽横向主血槽（底槽 + 延迟白金缓冲条 + 阶段配色主血条 + 高光玻璃带 + 50% 狂暴刻度）
	var bar_y := 32.0
	var bar_h := 24.0
	var bar_rect := Rect2(x0, bar_y, bar_w, bar_h)
	boss_bar_ctrl.draw_rect(Rect2(x0 - 2.0, bar_y - 2.0, bar_w + 4.0, bar_h + 4.0), Color(0.02, 0.01, 0.02, 0.95))
	boss_bar_ctrl.draw_rect(bar_rect, Color(0.11, 0.04, 0.16, 0.96) if form_num >= 2 else Color(0.14, 0.04, 0.05, 0.96))

	# 延迟掉血白/琥珀缓冲残影
	if trail > ratio + 0.002 and not in_cutscene:
		var trail_rect := Rect2(x0 + 2.0, bar_y + 2.0, maxf(0.0, (bar_w - 4.0) * trail), bar_h - 4.0)
		boss_bar_ctrl.draw_rect(trail_rect, Color(1.0, 0.84, 0.48, 0.88))

	# 真实当前血量填充（护盾态青蓝 / 一阶段绯红 / 二阶段觉醒炫紫电蓝 / 二阶段半血过载炽红紫）
	var fill_w := maxf(0.0, (bar_w - 4.0) * ratio)
	if fill_w > 0.5:
		var base_col := Color(0.24, 0.64, 0.88, 0.96) if is_shielded else (
			Color(0.88, 0.18, 0.56, 0.98) if (form_num >= 2 and phase_num >= 3) else (
				Color(0.56, 0.24, 0.94, 0.98) if form_num >= 2 else Color(0.88, 0.16, 0.16, 0.98)
			)
		)
		var top_col := Color(0.62, 0.94, 1.0, 0.58) if is_shielded else (
			Color(1.0, 0.62, 0.88, 0.56) if (form_num >= 2 and phase_num >= 3) else (
				Color(0.46, 0.92, 1.0, 0.52) if form_num >= 2 else Color(1.0, 0.44, 0.36, 0.48)
			)
		)
		boss_bar_ctrl.draw_rect(Rect2(x0 + 2.0, bar_y + 2.0, fill_w, bar_h - 4.0), base_col)
		boss_bar_ctrl.draw_rect(Rect2(x0 + 2.0, bar_y + 2.0, fill_w, (bar_h - 4.0) * 0.42), top_col)
		# 血条前沿亮刃高光
		boss_bar_ctrl.draw_line(Vector2(x0 + 2.0 + fill_w, bar_y + 2.0), Vector2(x0 + 2.0 + fill_w, bar_y + bar_h - 2.0), Color(1.0, 0.94, 0.78, 0.90), 2.2)

	# 阶段分割刻度线（每管 50% 狂暴节点 + 每 10% 细微刻度）
	for step_i in range(1, 10):
		var frac := float(step_i) * 0.1
		var tx := x0 + bar_w * frac
		boss_bar_ctrl.draw_line(Vector2(tx, bar_y + bar_h - 6.0), Vector2(tx, bar_y + bar_h - 1.0), Color(0.0, 0.0, 0.0, 0.45), 1.0)
	if is_major:
		var nx := x0 + bar_w * 0.50
		boss_bar_ctrl.draw_line(Vector2(nx, bar_y), Vector2(nx, bar_y + bar_h), Color(0.46, 0.94, 1.0, 0.92) if is_duel_1v1 else Color(1.0, 0.86, 0.42, 0.90), 2.0)
		var dia := PackedVector2Array([
			Vector2(nx, bar_y - 3.0),
			Vector2(nx + 4.5, bar_y + 1.5),
			Vector2(nx, bar_y + 6.0),
			Vector2(nx - 4.5, bar_y + 1.5),
		])
		boss_bar_ctrl.draw_colored_polygon(dia, Color(0.46, 0.94, 1.0, 0.96) if is_duel_1v1 else Color(1.0, 0.84, 0.34, 0.95))

	# 主血槽外边框（护盾/1v1单挑青蓝双线 / 常规金红装甲双线）
	var border_col := Color(0.42, 0.92, 1.0, 0.88 + 0.12 * pulse) if (is_shielded or is_duel_1v1) else (Color(1.0, 0.38, 0.24, 0.85 + 0.15 * pulse) if (charge_r > 0.01 or phase_num >= 3) else Color(0.96, 0.72, 0.32, 0.90))
	boss_bar_ctrl.draw_rect(bar_rect, border_col, false, 2.0)

	# 3. Boss 护盾状态 / 聚能大招预警横幅（充能进度条 + 闪烁警报字）
	if not tele_txt.is_empty():
		var wy := bar_y + bar_h + 6.0
		var warn_rect := Rect2(x0 + bar_w * 0.12, wy, bar_w * 0.76, 20.0)
		var warn_bg := Color(0.04, 0.14, 0.22, 0.86) if (is_shielded and charge_r <= 0.01) else Color(0.24, 0.04, 0.04, 0.86)
		var warn_border := Color(0.38, 0.88, 1.0, 0.75 + 0.25 * pulse) if (is_shielded and charge_r <= 0.01) else Color(1.0, 0.40, 0.24, 0.75 + 0.25 * pulse)
		boss_bar_ctrl.draw_rect(warn_rect, warn_bg)
		if charge_r > 0.01:
			boss_bar_ctrl.draw_rect(Rect2(warn_rect.position.x + 1.0, warn_rect.position.y + 1.0, (warn_rect.size.x - 2.0) * charge_r, warn_rect.size.y - 2.0), Color(1.0, 0.32, 0.18, 0.55 + 0.25 * pulse))
		boss_bar_ctrl.draw_rect(warn_rect, warn_border, false, 1.4)
		if font != null:
			var tw := font.get_string_size(tele_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var tp := Vector2(warn_rect.position.x + (warn_rect.size.x - tw) * 0.5, wy + 15.0)
			boss_bar_ctrl.draw_string(font, tp + Vector2(1.0, 1.0), tele_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.0, 0.0, 0.0, 0.9))
			boss_bar_ctrl.draw_string(font, tp, tele_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.92, 0.72, 0.80 + 0.20 * pulse))

## 构建全屏全息旋转建造盘覆盖层（按住 Tab / 鼠标中键拖动或轻点保持，支持滚轮旋转、左键确认、右键/Esc/Tab/中键关闭）
func _build_radial_build_wheel() -> void:
	_build_wheel_cameos.clear()
	for b_raw in ChroniclesCatalog.PLAYER_BUILDABLES:
		_build_wheel_cameos.append(_resolve_buildable_cameo(b_raw as Dictionary))
	build_wheel_ctrl = Control.new()
	build_wheel_ctrl.name = "RadialBuildWheel"
	build_wheel_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	build_wheel_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_wheel_ctrl.visible = false
	build_wheel_ctrl.draw.connect(_draw_radial_build_wheel)
	root.add_child(build_wheel_ctrl)

func _build_wheel_sector_poly(center: Vector2, r_in: float, r_out: float, a0: float, a1: float, segs: int = 8) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize((segs + 1) * 2)
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var a := lerpf(a0, a1, t)
		pts[i] = center + Vector2(cos(a), sin(a)) * r_out
	for i in range(segs + 1):
		var t := float(segs - i) / float(segs)
		var a := lerpf(a0, a1, t)
		pts[segs + 1 + i] = center + Vector2(cos(a), sin(a)) * r_in
	return pts

## 计算旋转建造盘单扇区配色：严格区分「可建造（青绿/战术蓝金，绝不用红底）」与「不可建造（禁建/没钱=红、缺电=橙、已满=灰）」
func _build_wheel_sector_palette(is_def_grp: bool, can_buy: bool, is_disabled: bool, maxed: bool, power_ok: bool, is_sel: bool, anim: float = 1.0) -> Dictionary:
	var fill_col: Color
	var border_col: Color
	var rim_col: Color
	if is_sel:
		if is_disabled:
			fill_col = Color(0.24, 0.06, 0.09, 0.94 * anim)
			border_col = Color(0.96, 0.32, 0.34, anim)
			rim_col = border_col
		elif can_buy:
			# 可建造选中态：防御/电力=亮青绿，苏联单位=战术亮蓝配暖金框（禁用红底防止误判不可建）
			fill_col = Color(0.10, 0.34, 0.36, 0.95 * anim) if is_def_grp else Color(0.10, 0.27, 0.40, 0.95 * anim)
			border_col = Color(0.42, 1.0, 0.80, anim) if is_def_grp else Color(1.0, 0.86, 0.38, anim)
			rim_col = border_col
		elif maxed:
			fill_col = Color(0.16, 0.20, 0.26, 0.92 * anim)
			border_col = Color(0.64, 0.74, 0.84, anim)
			rim_col = border_col
		elif not power_ok:
			fill_col = Color(0.32, 0.16, 0.06, 0.94 * anim)
			border_col = Color(1.0, 0.62, 0.24, anim)
			rim_col = border_col
		else:
			fill_col = Color(0.34, 0.08, 0.11, 0.94 * anim)
			border_col = Color(1.0, 0.36, 0.34, anim)
			rim_col = border_col
	else:
		if is_disabled:
			fill_col = Color(0.09, 0.04, 0.06, 0.78 * anim)
			border_col = Color(0.50, 0.18, 0.22, 0.68 * anim)
			rim_col = Color(0.78, 0.22, 0.26, 0.56 * anim)
		elif can_buy:
			# 可建造常态：防御/电力=深青绿底+翡翠边，苏联单位=深战术蓝底+冰青边与琥珀金外弧（清爽可用，零红色误导）
			fill_col = Color(0.045, 0.125, 0.165, 0.86 * anim) if is_def_grp else Color(0.055, 0.125, 0.195, 0.86 * anim)
			border_col = Color(0.26, 0.72, 0.62, 0.78 * anim) if is_def_grp else Color(0.34, 0.74, 0.92, 0.78 * anim)
			rim_col = Color(0.32, 0.94, 0.68, 0.72 * anim) if is_def_grp else Color(0.98, 0.84, 0.36, 0.76 * anim)
		elif maxed:
			fill_col = Color(0.06, 0.08, 0.11, 0.76 * anim)
			border_col = Color(0.28, 0.34, 0.42, 0.55 * anim)
			rim_col = Color(0.36, 0.42, 0.50, 0.45 * anim)
		elif not power_ok:
			fill_col = Color(0.14, 0.08, 0.04, 0.82 * anim)
			border_col = Color(0.74, 0.40, 0.16, 0.72 * anim)
			rim_col = Color(0.88, 0.50, 0.18, 0.66 * anim)
		else:
			fill_col = Color(0.13, 0.045, 0.06, 0.84 * anim)
			border_col = Color(0.62, 0.18, 0.22, 0.72 * anim)
			rim_col = Color(0.76, 0.22, 0.24, 0.64 * anim)
	return {"fill": fill_col, "border": border_col, "rim": rim_col}

func _draw_radial_build_wheel() -> void:
	if not build_wheel_visible_now or pause_overlay.visible or result_overlay.visible or transition_overlay.visible:
		return
	var view_size := build_wheel_ctrl.size
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var font := ThemeDB.fallback_font
	var anim := clampf(_build_wheel_open_anim, 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - anim, 3.0)
	var ease_scale := lerpf(0.56, 1.0, ease_out)
	var intro_rot := (1.0 - ease_out) * -0.62
	var center := view_size * 0.5
	var s := clampf(minf(view_size.x, view_size.y) / 760.0, 0.72, 1.18)

	var inner_r := 98.0 * s * ease_scale
	var outer_r := 234.0 * s * ease_scale
	var sel_idx := int(_build_wheel_state.get("selected_index", -1))
	var hold_mode := bool(_build_wheel_state.get("hold_mode", false))
	var hold_source := str(_build_wheel_state.get("hold_source", "middle"))
	var cvec: Vector2 = _build_wheel_state.get("cursor_vec", Vector2.ZERO)
	var deadzone := float(_build_wheel_state.get("deadzone", 22.0)) * s * ease_scale
	var t_scale := float(_build_wheel_state.get("time_scale", 1.0))
	var pulse := 0.5 + 0.5 * sin(_hud_clock * 9.5)
	var house_col := ChroniclesCatalog.ally_house_color()

	# 1. 战术慢动作柔暗冷青全屏幕布
	build_wheel_ctrl.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.015, 0.045, 0.075, 0.44 * anim))
	# 顶部慢动作战术状态徽标
	if font != null and t_scale < 0.90:
		var slow_txt := "⏱ 战术慢动作 · %.2f×   |   战地旋转建造盘" % t_scale
		var sw := font.get_string_size(slow_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var pill_w := sw + 28.0
		var pill_h := 26.0
		var pill_r := Rect2(center.x - pill_w * 0.5, maxf(18.0, center.y - outer_r - 58.0 * s), pill_w, pill_h)
		build_wheel_ctrl.draw_rect(pill_r, Color(0.03, 0.11, 0.17, 0.88 * anim))
		build_wheel_ctrl.draw_rect(pill_r, Color(0.34, 0.90, 1.0, (0.72 + 0.24 * pulse) * anim), false, 1.5)
		build_wheel_ctrl.draw_string(font, Vector2(pill_r.position.x + 14.0, pill_r.position.y + 17.5), slow_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.74, 0.96, 1.0, anim))

	# 2. 外圈双层反向旋转全息棘轮刻度环（持续慢转 + 随鼠标/滚轮切换棘轮旋转）
	var rot_outer := _build_wheel_ring_angle + _build_wheel_spin_visual * 0.65 + intro_rot
	var rot_counter := -_build_wheel_ring_angle * 1.35 - _build_wheel_spin_visual * 0.35 + intro_rot
	var gear_r1 := outer_r + 13.0 * s
	var gear_r2 := outer_r + 22.0 * s
	build_wheel_ctrl.draw_arc(center, gear_r1, 0.0, TAU, 72, Color(0.24, 0.72, 0.84, 0.38 * anim), 1.5, true)
	build_wheel_ctrl.draw_arc(center, gear_r2, 0.0, TAU, 72, Color(house_col.r, house_col.g, house_col.b, 0.28 * anim), 1.2, true)
	for ti in range(36):
		var ta := rot_outer + (float(ti) / 36.0) * TAU
		var is_major_t := (ti % 4) == 0
		var t_len := (11.0 if is_major_t else 5.5) * s
		var p0 := center + Vector2(cos(ta), sin(ta)) * gear_r1
		var p1 := center + Vector2(cos(ta), sin(ta)) * (gear_r1 + t_len)
		var tc := Color(0.46, 0.96, 1.0, (0.76 if is_major_t else 0.36) * anim)
		build_wheel_ctrl.draw_line(p0, p1, tc, 2.0 if is_major_t else 1.2, true)
	for ai in range(6):
		var aa0 := rot_counter + float(ai) * (TAU / 6.0)
		build_wheel_ctrl.draw_arc(center, gear_r2 + 4.0 * s, aa0, aa0 + 0.42, 12, Color(0.96, 0.76, 0.34, 0.56 * anim), 2.4, true)

	# 3. 绘制 9 个环形建造扇区
	var catalog := ChroniclesCatalog.PLAYER_BUILDABLES
	var n := catalog.size()
	if n <= 0:
		return
	var step_a := TAU / float(n)
	var gap_a := 0.026
	var pwr_used := int(_build_wheel_power.get("consumed", 0))
	var pwr_prod := int(_build_wheel_power.get("produced", 150))
	var pwr_avail := int(_build_wheel_power.get("available", pwr_prod - pwr_used))
	var pwr_low := bool(_build_wheel_power.get("low_power", false))

	var sel_spec: Dictionary = {}
	var sel_item: Dictionary = {}

	for i in range(n):
		var b: Dictionary = catalog[i]
		var it: Dictionary = _build_wheel_items[i] if i < _build_wheel_items.size() else {}
		var bid := str(b.get("id", ""))
		var bname := str(b.get("name", bid))
		var bkey := int(b.get("key", 0))
		var cat := str(b.get("category", "tower"))
		var is_def_grp := cat in ["tower", "power"]
		var is_pwr := cat == "power"
		var cost := int(it.get("cost", b.get("cost", 100)))
		var pdelta := int(it.get("power_delta", b.get("power_delta", 0)))
		var act := int(it.get("active", 0))
		var is_disabled := bool(it.get("disabled", false))
		var mx := 0 if is_disabled else maxi(1, int(it.get("max", b.get("max_active", 1))))
		var affordable := bool(it.get("affordable", _build_wheel_scrap >= cost))
		var power_ok := bool(it.get("power_ok", true))
		var maxed := (not is_disabled) and (act >= mx)
		var can_buy := (not is_disabled) and affordable and power_ok and not maxed
		var is_sel := (i == sel_idx)
		if is_sel:
			sel_spec = b
			sel_item = it

		var mid_a := -PI * 0.5 + float(i) * step_a + intro_rot
		var a0 := mid_a - step_a * 0.5 + gap_a
		var a1 := mid_a + step_a * 0.5 - gap_a
		var pop_out := (12.0 * s) if is_sel else 0.0
		var r_in := inner_r + (3.0 * s if is_sel else 0.0)
		var r_out := outer_r + pop_out

		# 扇区配色（严格区分可用冷蓝/青绿底色与不可用红/橙/灰底色）
		var pal := _build_wheel_sector_palette(is_def_grp, can_buy, is_disabled, maxed, power_ok, is_sel, anim)
		var fill_col: Color = pal.fill
		var border_col: Color = pal.border
		var rim_col: Color = pal.rim

		var poly := _build_wheel_sector_poly(center, r_in, r_out, a0, a1, 8)
		build_wheel_ctrl.draw_colored_polygon(poly, fill_col)
		# 闭合描边
		var outline := PackedVector2Array(poly)
		outline.append(poly[0])
		build_wheel_ctrl.draw_polyline(outline, border_col, (2.6 if is_sel else 1.2), true)
		if is_sel:
			# 选中外弧双层辉光条
			build_wheel_ctrl.draw_arc(center, r_out + 2.5 * s, a0, a1, 14, Color(border_col.r, border_col.g, border_col.b, (0.65 + 0.35 * pulse) * anim), 3.2, true)
		else:
			# 外沿识别弧（可建造：绿青=防御电力 / 琥珀金=伞兵援助；不可建造：暗红=禁建/没钱 / 警告橙=缺电 / 暗灰=已满）
			build_wheel_ctrl.draw_arc(center, r_out - 2.0 * s, a0 + 0.04, a1 - 0.04, 10, rim_col, 2.2, true)

		# 扇区内 Cameo 图标 + 按键角标 + 名称 + 费用/数量
		var content_r := (r_in + r_out) * 0.5 + (3.0 * s if is_sel else 0.0)
		var slot_c := center + Vector2(cos(mid_a), sin(mid_a)) * content_r
		var ico_w := (52.0 if is_sel else 44.0) * s * ease_scale
		var ico_h := (38.0 if is_sel else 32.0) * s * ease_scale
		var ico_rect := Rect2(slot_c.x - ico_w * 0.5, slot_c.y - ico_h * 0.68, ico_w, ico_h)

		# Cameo 金属底框
		build_wheel_ctrl.draw_rect(ico_rect.grow(1.5), Color(0.02, 0.05, 0.08, 0.92 * anim))
		var tex: Texture2D = _build_wheel_cameos[i] if i < _build_wheel_cameos.size() else null
		if tex != null:
			var mod := Color(1.0, 1.0, 1.0, anim)
			if is_disabled:
				mod = Color(0.56, 0.36, 0.38, 0.78 * anim) if is_sel else Color(0.38, 0.34, 0.38, 0.68 * anim)
			elif not can_buy and not is_sel:
				mod = Color(0.56, 0.48, 0.50, 0.85 * anim) if not affordable else (Color(0.84, 0.60, 0.44, 0.88 * anim) if not power_ok else Color(0.50, 0.54, 0.60, 0.82 * anim))
			elif not can_buy and is_sel:
				mod = Color(0.88, 0.68, 0.68, anim)
			build_wheel_ctrl.draw_texture_rect(tex, ico_rect, false, mod)
		build_wheel_ctrl.draw_rect(ico_rect, border_col, false, 1.6 if is_sel else 1.0)

		# 左上角快捷键数字小标
		if font != null:
			var ksz := Vector2(15.0, 13.0) * s
			var krect := Rect2(ico_rect.position + Vector2(1.0, 1.0), ksz)
			build_wheel_ctrl.draw_rect(krect, Color(0.02, 0.07, 0.11, 0.92 * anim))
			build_wheel_ctrl.draw_string(font, krect.position + Vector2(3.5 * s, 10.5 * s), str(bkey), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(9, roundi(10.0 * s)), Color(0.86, 1.0, 0.90, anim))

			# 图标底部状态条（禁建 / 没钱 / 缺电 / 已满）
			if is_disabled or not can_buy:
				var st_txt := "禁建" if is_disabled else ("已满" if maxed else ("缺电" if not power_ok else "没钱"))
				var st_bg := Color(0.68, 0.10, 0.14, 0.96 * anim) if is_disabled else (Color(0.24, 0.28, 0.34, 0.94 * anim) if maxed else (Color(0.72, 0.32, 0.06, 0.95 * anim) if not power_ok else Color(0.74, 0.10, 0.14, 0.95 * anim)))
				var st_rect := Rect2(ico_rect.position.x, ico_rect.position.y + ico_rect.size.y - 12.0 * s, ico_rect.size.x, 12.0 * s)
				build_wheel_ctrl.draw_rect(st_rect, st_bg)
				var st_w := font.get_string_size(st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, roundi(9.0 * s))).x
				build_wheel_ctrl.draw_string(font, Vector2(st_rect.position.x + (st_rect.size.x - st_w) * 0.5, st_rect.position.y + 9.5 * s), st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, roundi(9.0 * s)), Color(1.0, 0.95, 0.90, anim))

			# 名称与费用行
			var f_name := maxi(10, roundi((12.0 if is_sel else 11.0) * s))
			var nw := font.get_string_size(bname, HORIZONTAL_ALIGNMENT_LEFT, -1, f_name).x
			var ny := ico_rect.position.y + ico_rect.size.y + 13.0 * s
			var npos := Vector2(slot_c.x - nw * 0.5, ny)
			build_wheel_ctrl.draw_string(font, npos + Vector2(1.0, 1.0), bname, HORIZONTAL_ALIGNMENT_LEFT, -1, f_name, Color(0.0, 0.0, 0.0, 0.90 * anim))
			var ncol := Color(1.0, 0.78, 0.78, anim) if (is_disabled and is_sel) else (Color(0.66, 0.56, 0.58, 0.84 * anim) if is_disabled else (Color(1.0, 0.98, 0.90, anim) if is_sel else (Color(0.90, 0.96, 1.0, 0.95 * anim) if can_buy else Color(0.70, 0.72, 0.76, 0.86 * anim))))
			build_wheel_ctrl.draw_string(font, npos, bname, HORIZONTAL_ALIGNMENT_LEFT, -1, f_name, ncol)

			var sub_txt := "🚫 绝境禁建" if is_disabled else ("⚙%d · %d/%d" % [cost, act, mx])
			var f_sub := maxi(9, roundi(9.5 * s))
			var sub_w := font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sub).x
			var sub_pos := Vector2(slot_c.x - sub_w * 0.5, ny + 12.0 * s)
			var sub_col := Color(0.96, 0.42, 0.42, anim) if is_disabled else (Color(1.0, 0.88, 0.40, anim) if (is_pwr and can_buy) else (Color(0.46, 0.98, 0.72, anim) if can_buy else (Color(1.0, 0.48, 0.44, anim) if not affordable else Color(1.0, 0.68, 0.34, anim))))
			build_wheel_ctrl.draw_string(font, sub_pos + Vector2(1.0, 1.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sub, Color(0.0, 0.0, 0.0, 0.85 * anim))
			build_wheel_ctrl.draw_string(font, sub_pos, sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sub, sub_col)

	# 4. 中央全息战术核心（圆心 HUB + 旋转指向翼片 + 虚拟拖拽激光光标）
	var hub_r := inner_r - 4.0 * s
	build_wheel_ctrl.draw_circle(center, hub_r, Color(0.03, 0.08, 0.13, 0.94 * anim))
	build_wheel_ctrl.draw_arc(center, hub_r, 0.0, TAU, 48, Color(0.32, 0.84, 0.96, 0.80 * anim), 2.0, true)
	build_wheel_ctrl.draw_arc(center, deadzone, 0.0, TAU, 28, Color(0.60, 0.82, 0.92, 0.30 * anim), 1.0, true)

	# 旋转对齐指针翼片（跟随鼠标拖动/滚轮平滑旋转，并与选中槽位可建状态同步着色）
	if sel_idx >= 0 and sel_idx < catalog.size():
		var ptr_a := _build_wheel_pointer_angle
		var sel_cat := str((catalog[sel_idx] as Dictionary).get("category", "tower"))
		var sel_is_def := sel_cat in ["tower", "power"]
		var sel_disabled_ptr := bool(sel_item.get("disabled", false))
		var sel_cost_p := int(sel_item.get("cost", sel_spec.get("cost", 100)))
		var sel_aff_p := bool(sel_item.get("affordable", _build_wheel_scrap >= sel_cost_p))
		var sel_pok_p := bool(sel_item.get("power_ok", true))
		var sel_mx_p := 0 if sel_disabled_ptr else maxi(1, int(sel_item.get("max", sel_spec.get("max_active", 1))))
		var sel_max_p := (not sel_disabled_ptr) and (int(sel_item.get("active", 0)) >= sel_mx_p)
		var sel_pal := _build_wheel_sector_palette(sel_is_def, (not sel_disabled_ptr) and sel_aff_p and sel_pok_p and not sel_max_p, sel_disabled_ptr, sel_max_p, sel_pok_p, true, anim)
		var ptr_col: Color = sel_pal.border
		build_wheel_ctrl.draw_arc(center, hub_r + 2.5 * s, ptr_a - step_a * 0.44, ptr_a + step_a * 0.44, 14, ptr_col, 3.6, true)
		var tip := center + Vector2(cos(ptr_a), sin(ptr_a)) * (hub_r + 12.0 * s)
		var left_p := center + Vector2(cos(ptr_a - 0.12), sin(ptr_a - 0.12)) * (hub_r + 1.0 * s)
		var right_p := center + Vector2(cos(ptr_a + 0.12), sin(ptr_a + 0.12)) * (hub_r + 1.0 * s)
		build_wheel_ctrl.draw_colored_polygon(PackedVector2Array([tip, left_p, right_p]), ptr_col)

	# 虚拟拖拽光标连线（让玩家在鼠标捕获态也能直观感知拖动距离与回心位置）
	var draw_cursor := cvec * s * ease_scale
	if draw_cursor.length() > 3.0:
		var c_pt := center + draw_cursor
		var line_col := Color(0.46, 0.98, 1.0, 0.42 * anim) if sel_idx >= 0 else Color(0.80, 0.86, 0.92, 0.28 * anim)
		build_wheel_ctrl.draw_line(center, c_pt, line_col, 1.6, true)
		build_wheel_ctrl.draw_circle(c_pt, 5.0 * s, Color(0.95, 1.0, 1.0, 0.92 * anim))
		build_wheel_ctrl.draw_arc(c_pt, 8.5 * s, 0.0, TAU, 16, Color(0.40, 0.96, 1.0, 0.85 * anim), 1.5, true)

	# 5. 圆心战术读数面板（未选时显示补给/电力；选中时显示该建造项详情）
	if font != null:
		if sel_idx >= 0 and not sel_spec.is_empty():
			var sname := str(sel_spec.get("name", ""))
			var scat := str(sel_spec.get("category", "tower"))
			var sdisabled := bool(sel_item.get("disabled", false))
			var scost := int(sel_item.get("cost", sel_spec.get("cost", 100)))
			var spdelta := int(sel_item.get("power_delta", sel_spec.get("power_delta", 0)))
			var sact := int(sel_item.get("active", 0))
			var smx := 0 if sdisabled else maxi(1, int(sel_item.get("max", sel_spec.get("max_active", 1))))
			var saff := bool(sel_item.get("affordable", _build_wheel_scrap >= scost))
			var spok := bool(sel_item.get("power_ok", true))
			var smaxed := (not sdisabled) and (sact >= smx)
			var role_tag := "防御炮塔 · 绝境禁建" if sdisabled else ("供电反应炉 · 3D选点" if scat == "power" else ("防御炮塔 · 3D选点" if scat == "tower" else "伞兵空降 · 立即增援"))
			var role_col := Color(1.0, 0.46, 0.42, anim) if sdisabled else (Color(1.0, 0.88, 0.42, anim) if scat == "power" else (Color(0.44, 0.98, 0.74, anim) if scat == "tower" else Color(0.48, 0.90, 1.0, anim)))

			var f_tag := maxi(9, roundi(10.0 * s))
			var tw_tag := font.get_string_size(role_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, f_tag).x
			build_wheel_ctrl.draw_string(font, Vector2(center.x - tw_tag * 0.5, center.y - 26.0 * s), role_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, f_tag, role_col)

			var f_title := maxi(13, roundi(16.0 * s))
			var tw_title := font.get_string_size(sname, HORIZONTAL_ALIGNMENT_LEFT, -1, f_title).x
			build_wheel_ctrl.draw_string(font, Vector2(center.x - tw_title * 0.5 + 1.0, center.y - 3.0 * s + 1.0), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, f_title, Color(0.0, 0.0, 0.0, 0.9 * anim))
			build_wheel_ctrl.draw_string(font, Vector2(center.x - tw_title * 0.5, center.y - 3.0 * s), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, f_title, Color(1.0, 0.98, 0.92, anim))

			var p_str := (" · ⚡+%d" % spdelta) if spdelta > 0 else ((" · ⚡%d" % spdelta) if spdelta < 0 else "")
			var stat_line := "🚫 最高难度禁止建造" if sdisabled else ("⚙ %d%s" % [scost, p_str])
			var f_stat := maxi(10, roundi(12.0 * s))
			var tw_stat := font.get_string_size(stat_line, HORIZONTAL_ALIGNMENT_LEFT, -1, f_stat).x
			build_wheel_ctrl.draw_string(font, Vector2(center.x - tw_stat * 0.5, center.y + 18.0 * s), stat_line, HORIZONTAL_ALIGNMENT_LEFT, -1, f_stat, Color(1.0, 0.44, 0.40, anim) if sdisabled else (Color(0.48, 0.98, 0.74, anim) if saff else Color(1.0, 0.42, 0.40, anim)))

			var hint_line := ""
			var hint_col := Color(0.74, 0.96, 1.0, anim)
			if sdisabled:
				hint_line = "绝境仅可用伞兵援助"
				hint_col = Color(1.0, 0.56, 0.50, anim)
			elif smaxed:
				hint_line = "已达上限 (%d/%d)" % [sact, smx]
				hint_col = Color(0.76, 0.80, 0.86, anim)
			elif not saff:
				hint_line = "补给不足 (差 ⚙%d)" % maxi(0, scost - _build_wheel_scrap)
				hint_col = Color(1.0, 0.44, 0.40, anim)
			elif not spok:
				hint_line = "电力不足 (按[8]建电厂)"
				hint_col = Color(1.0, 0.66, 0.30, anim)
			else:
				var hold_lbl := "松开 Tab / 左键确认" if hold_source == "tab" else "松开中键 / 左键确认"
				hint_line = hold_lbl if hold_mode else "左键确认部署"
				hint_col = Color(0.46, 1.0, 0.78, anim)
			var f_hint := maxi(9, roundi(10.5 * s))
			var tw_hint := font.get_string_size(hint_line, HORIZONTAL_ALIGNMENT_LEFT, -1, f_hint).x
			build_wheel_ctrl.draw_string(font, Vector2(center.x - tw_hint * 0.5, center.y + 39.0 * s), hint_line, HORIZONTAL_ALIGNMENT_LEFT, -1, f_hint, hint_col)
		else:
			var h_title := "战地建造盘"
			var f_ht := maxi(13, roundi(15.0 * s))
			var tw_ht := font.get_string_size(h_title, HORIZONTAL_ALIGNMENT_LEFT, -1, f_ht).x
			build_wheel_ctrl.draw_string(font, Vector2(center.x - tw_ht * 0.5, center.y - 22.0 * s), h_title, HORIZONTAL_ALIGNMENT_LEFT, -1, f_ht, Color(0.74, 0.96, 1.0, anim))

			var sc_txt := "⚙ 补给 %d" % _build_wheel_scrap
			var f_sc := maxi(11, roundi(13.0 * s))
			var tw_sc := font.get_string_size(sc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sc).x
			build_wheel_ctrl.draw_string(font, Vector2(center.x - tw_sc * 0.5, center.y + 2.0 * s), sc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sc, Color(0.42, 0.98, 0.70, anim))

			var pw_txt := "⚡ 电力 %d/%d" % [pwr_used, pwr_prod]
			var f_pw := maxi(10, roundi(11.0 * s))
			var tw_pw := font.get_string_size(pw_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_pw).x
			var pw_col := Color(1.0, 0.36, 0.32, anim) if pwr_low else (Color(1.0, 0.80, 0.32, anim) if pwr_avail < 25 else Color(0.62, 0.92, 1.0, anim))
			build_wheel_ctrl.draw_string(font, Vector2(center.x - tw_pw * 0.5, center.y + 20.0 * s), pw_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_pw, pw_col)

			var sub_h := "拖动选定 · 回心取消"
			var f_sh := maxi(9, roundi(10.0 * s))
			var tw_sh := font.get_string_size(sub_h, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sh).x
			build_wheel_ctrl.draw_string(font, Vector2(center.x - tw_sh * 0.5, center.y + 40.0 * s), sub_h, HORIZONTAL_ALIGNMENT_LEFT, -1, f_sh, Color(0.66, 0.80, 0.88, 0.88 * anim))

	# 6. 底部紧凑操作指南胶囊条
	if font != null:
		var hold_key_tag := "Tab" if hold_source == "tab" else "中键"
		var foot_txt := ("【按住 %s 拖动】指向槽位松开即建 · 滚轮旋转 · 左键确认 · 右键/Esc 或拖回圆心取消" % hold_key_tag) if hold_mode else "【旋转建造盘】移动鼠标 / 滚轮旋转选定 · 左键确认建造 · 右键 / Esc / Tab / 中键关闭"
		var f_ft := maxi(10, roundi(12.0 * s))
		var fw := font.get_string_size(foot_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_ft).x
		var fr := Rect2(center.x - (fw + 28.0) * 0.5, minf(view_size.y - 38.0, center.y + outer_r + 36.0 * s), fw + 28.0, 26.0)
		build_wheel_ctrl.draw_rect(fr, Color(0.03, 0.08, 0.13, 0.90 * anim))
		build_wheel_ctrl.draw_rect(fr, Color(0.32, 0.82, 0.92, 0.72 * anim), false, 1.2)
		build_wheel_ctrl.draw_string(font, Vector2(fr.position.x + 14.0, fr.position.y + 17.5), foot_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f_ft, Color(0.86, 0.96, 1.0, anim))
