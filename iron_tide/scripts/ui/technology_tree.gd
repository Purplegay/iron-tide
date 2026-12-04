extends VBoxContainer
## 驻防基地科技树（方案 A · 军工战术蓝图树状图）
## Progression view; purchases always go through MetaProgress's durable entry.

# 保留旧类名兼容任何历史引用
class BunkerOpticsIcon extends Control:
	var tier := 1
	func _draw() -> void:
		draw_rect(Rect2(1, 1, 43, 35), Color("#182936"))
		draw_colored_polygon(PackedVector2Array([Vector2(5, 25), Vector2(10, 14), Vector2(27, 14), Vector2(33, 25)]), Color("#adbfcc"))
		draw_rect(Rect2(11, 18, 12, 3), Color("#243442"))
		for radius in [7, 12]:
			draw_arc(Vector2(28, 15), radius, -1.35, -0.12, 12, Color("#ffc55a"), 2, true)
		for i in tier:
			var x := 7.0 + i * 8
			draw_polyline(PackedVector2Array([Vector2(x, 32), Vector2(x + 3, 29), Vector2(x + 6, 32)]), Color("#ffc55a"), 2, true)


## 纯矢量军工科技图标（零外链，按尺寸自适应缩放）
class TechVectorIcon extends Control:
	var tech_id: String = ""
	var accent: Color = Color("#38bdf8")

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s <= 4.0:
			return
		var k := s / 40.0
		var ox := (size.x - s) * 0.5
		var oy := (size.y - s) * 0.5
		var p := func(vx: float, vy: float) -> Vector2:
			return Vector2(ox + vx * k, oy + vy * k)
		var fill_soft := Color(accent.r, accent.g, accent.b, 0.22)
		var fill_mid := Color(accent.r, accent.g, accent.b, 0.38)
		var hi := Color("#e0f2fe")
		var gold := Color("#fde047")

		match tech_id:
			"structure_queue":
				draw_rect(Rect2(p.call(5, 19), Vector2(14 * k, 15 * k)), fill_soft)
				draw_rect(Rect2(p.call(5, 19), Vector2(14 * k, 15 * k)), accent, false, 1.8 * k)
				draw_polyline(PackedVector2Array([p.call(5, 19), p.call(12, 12), p.call(19, 19)]), accent, 1.8 * k, true)
				draw_rect(Rect2(p.call(21, 11), Vector2(14 * k, 23 * k)), Color(accent.r, accent.g, accent.b, 0.14))
				draw_rect(Rect2(p.call(21, 11), Vector2(14 * k, 23 * k)), accent, false, 1.6 * k)
				draw_line(p.call(25, 22), p.call(31, 22), hi, 2.0 * k, true)
				draw_line(p.call(28, 19), p.call(28, 25), hi, 2.0 * k, true)
				draw_line(p.call(9, 25), p.call(15, 25), hi, 1.5 * k)
				draw_line(p.call(9, 29), p.call(13, 29), hi, 1.5 * k)
			"unit_queue_1":
				draw_rect(Rect2(p.call(4, 21), Vector2(22 * k, 10 * k)), fill_soft)
				draw_rect(Rect2(p.call(4, 21), Vector2(22 * k, 10 * k)), accent, false, 1.8 * k)
				draw_rect(Rect2(p.call(10, 14), Vector2(11 * k, 7 * k)), fill_mid)
				draw_rect(Rect2(p.call(10, 14), Vector2(11 * k, 7 * k)), accent, false, 1.6 * k)
				draw_line(p.call(21, 17), p.call(34, 17), hi, 2.4 * k, true)
				for cx in [9.0, 15.0, 21.0]:
					draw_circle(p.call(cx, 26), 2.0 * k, hi)
				draw_line(p.call(27, 8), p.call(35, 8), gold, 2.0 * k, true)
				draw_line(p.call(31, 4), p.call(31, 12), gold, 2.0 * k, true)
			"refinery_miner":
				var body := PackedVector2Array([p.call(7, 12), p.call(24, 12), p.call(29, 22), p.call(7, 22)])
				draw_colored_polygon(body, fill_soft)
				draw_polyline(PackedVector2Array([p.call(7, 12), p.call(24, 12), p.call(29, 22), p.call(7, 22), p.call(7, 12)]), accent, 1.8 * k, true)
				draw_colored_polygon(PackedVector2Array([p.call(10, 12), p.call(16, 6), p.call(22, 12)]), Color("#fbbf24", 0.78))
				draw_rect(Rect2(p.call(25, 16), Vector2(10 * k, 11 * k)), fill_mid)
				draw_rect(Rect2(p.call(25, 16), Vector2(10 * k, 11 * k)), accent, false, 1.6 * k)
				draw_rect(Rect2(p.call(5, 22), Vector2(22 * k, 6 * k)), fill_mid)
				for wx in [11.0, 21.0, 31.0]:
					draw_circle(p.call(wx, 31), 3.0 * k, Color("#0b1520"))
					draw_arc(p.call(wx, 31), 3.0 * k, 0.0, TAU, 16, hi, 1.8 * k, true)
			"joint_ra2_production":
				var jet := PackedVector2Array([
					p.call(20, 5), p.call(23, 14), p.call(34, 17), p.call(23, 19),
					p.call(22, 24), p.call(18, 24), p.call(17, 19), p.call(6, 17), p.call(17, 14)
				])
				draw_colored_polygon(jet, fill_mid)
				draw_polyline(jet + PackedVector2Array([p.call(20, 5)]), hi, 1.4 * k, true)
				draw_line(p.call(6, 27), p.call(34, 27), accent, 1.4 * k, true)
				draw_rect(Rect2(p.call(9, 29), Vector2(22 * k, 6 * k)), fill_soft)
				draw_rect(Rect2(p.call(9, 29), Vector2(22 * k, 6 * k)), accent, false, 1.6 * k)
				draw_line(p.call(20, 32), p.call(33, 32), gold, 2.0 * k, true)
			"repair_all":
				draw_line(p.call(10, 30), p.call(24, 16), accent, 4.6 * k, true)
				draw_arc(p.call(26, 14), 7.0 * k, 0.4, TAU - 0.6, 20, accent, 2.4 * k, true)
				draw_circle(p.call(10, 30), 3.0 * k, Color("#0b1520"))
				draw_arc(p.call(10, 30), 3.0 * k, 0.0, TAU, 16, accent, 1.6 * k, true)
				draw_line(p.call(26, 28), p.call(35, 28), Color("#bbf7d0"), 2.4 * k, true)
				draw_line(p.call(30.5, 23.5), p.call(30.5, 32.5), Color("#bbf7d0"), 2.4 * k, true)
			"production_recipes":
				draw_rect(Rect2(p.call(6, 5), Vector2(21 * k, 30 * k)), fill_soft)
				draw_rect(Rect2(p.call(6, 5), Vector2(21 * k, 30 * k)), accent, false, 1.8 * k)
				draw_rect(Rect2(p.call(12, 3), Vector2(9 * k, 4.5 * k)), Color("#0c1c28"))
				draw_rect(Rect2(p.call(12, 3), Vector2(9 * k, 4.5 * k)), accent, false, 1.4 * k)
				for ly in [14.0, 21.0]:
					draw_polyline(PackedVector2Array([p.call(10, ly), p.call(12.5, ly + 2.5), p.call(16.5, ly - 2)]), Color("#86efac"), 1.8 * k, true)
					draw_line(p.call(19, ly), p.call(23.5, ly), Color("#d1fae5"), 1.6 * k, true)
				draw_colored_polygon(PackedVector2Array([p.call(26, 22), p.call(36, 28), p.call(26, 34)]), Color("#fbbf24"))
			"auto_w":
				draw_circle(p.call(20, 20), 13.5 * k, fill_soft)
				draw_arc(p.call(20, 20), 13.5 * k, 0.0, TAU, 28, accent, 2.0 * k, true)
				draw_polyline(PackedVector2Array([
					p.call(11, 14), p.call(14.5, 26), p.call(20, 17.5), p.call(25.5, 26), p.call(29, 14)
				]), gold, 2.4 * k, true)
				draw_circle(p.call(31, 10), 3.4 * k, Color("#4ade80"))
			"gdi_engineer_auto_tiberium":
				# 泰伯利亚绿/蓝晶簇 + 工程师自动采集环
				draw_arc(p.call(20, 20), 15.0 * k, 0.35, TAU - 0.65, 24, Color(accent.r, accent.g, accent.b, 0.55), 1.6 * k, true)
				var mid_cry := PackedVector2Array([p.call(20, 6), p.call(25, 16), p.call(22, 31), p.call(18, 31), p.call(15, 16)])
				draw_colored_polygon(mid_cry, Color("#4ade80", 0.72))
				draw_polyline(mid_cry + PackedVector2Array([p.call(20, 6)]), Color("#bbf7d0"), 1.5 * k, true)
				var left_cry := PackedVector2Array([p.call(11, 14), p.call(15, 20), p.call(15, 31), p.call(9, 28)])
				draw_colored_polygon(left_cry, Color("#22c55e", 0.58))
				draw_polyline(left_cry + PackedVector2Array([p.call(11, 14)]), Color("#86efac"), 1.3 * k, true)
				var right_cry := PackedVector2Array([p.call(29, 13), p.call(32, 27), p.call(25, 31), p.call(25, 19)])
				draw_colored_polygon(right_cry, Color("#38bdf8", 0.68))
				draw_polyline(right_cry + PackedVector2Array([p.call(29, 13)]), hi, 1.3 * k, true)
				# 右上角工程师扳手标识
				draw_line(p.call(27, 13), p.call(33, 7), gold, 2.4 * k, true)
				draw_arc(p.call(34, 6), 3.2 * k, 0.6, TAU - 0.8, 12, gold, 1.6 * k, true)
			"superweapon_damage_1":
				draw_circle(p.call(20, 20), 14.0 * k, Color(accent.r, accent.g, accent.b, 0.16))
				draw_arc(p.call(20, 20), 14.0 * k, 0.0, TAU, 28, accent, 1.8 * k, true)
				for base_a in [-PI * 0.5, PI / 6.0, 5.0 * PI / 6.0]:
					var pts := PackedVector2Array([p.call(20, 20)])
					for step in 7:
						var a: float = base_a - 0.45 + 0.9 * float(step) / 6.0
						pts.append(p.call(20.0 + cos(a) * 12.5, 20.0 + sin(a) * 12.5))
					draw_colored_polygon(pts, Color(accent.r, accent.g, accent.b, 0.72))
				draw_circle(p.call(20, 20), 4.2 * k, Color("#0b131d"))
				draw_arc(p.call(20, 20), 4.2 * k, 0.0, TAU, 16, gold, 1.6 * k, true)
			_:
				draw_circle(p.call(20, 20), 12.0 * k, fill_soft)
				draw_arc(p.call(20, 20), 12.0 * k, 0.0, TAU, 24, accent, 1.8 * k, true)


## 节点分段等级进度槽
class TierPipBar extends Control:
	var max_segments: int = 1
	var filled_segments: int = 0
	var active_segments: int = 0
	var fill_color: Color = Color("#38bdf8")
	var maxed: bool = false

	func _draw() -> void:
		var count := maxi(1, mini(max_segments, 10))
		var gap := 4.0
		var seg_w := (size.x - gap * float(count - 1)) / float(count)
		var h := minf(size.y, 7.0)
		var y := (size.y - h) * 0.5
		for i in count:
			var x := float(i) * (seg_w + gap)
			var rect := Rect2(x, y, maxf(4.0, seg_w), h)
			if i < filled_segments:
				var col := Color("#4ade80") if maxed else fill_color
				if i >= active_segments:
					col = col.darkened(0.45)
				draw_rect(rect, col)
				draw_rect(rect, Color(1, 1, 1, 0.25), false, 1.0)
			else:
				draw_rect(rect, Color("#122030"))
				draw_rect(rect, Color("#243e59"), false, 1.0)


## 中央左侧「后勤指挥网络」枢纽徽章
class NexusCoreBadge extends Control:
	var researched_total: int = 0
	var max_total: int = 36

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.44
		draw_arc(c, r + 6.0, 0.0, TAU, 40, Color("#38bdf8", 0.22), 1.5, true)
		draw_circle(c, r, Color("#09192a"))
		draw_arc(c, r, 0.0, TAU, 40, Color("#38bdf8", 0.9), 2.2, true)
		var ratio := clampf(float(researched_total) / float(maxi(1, max_total)), 0.0, 1.0)
		if ratio > 0.0:
			draw_arc(c, r - 5.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 36, Color("#4ade80"), 3.2, true)
		var hex := PackedVector2Array()
		var hex_in := PackedVector2Array()
		for i in 6:
			var a := -PI * 0.5 + float(i) * TAU / 6.0
			hex.append(c + Vector2(cos(a), sin(a)) * (r * 0.48))
			hex_in.append(c + Vector2(cos(a), sin(a)) * (r * 0.26))
		draw_colored_polygon(hex, Color("#0f2c47"))
		draw_polyline(hex + PackedVector2Array([hex[0]]), Color("#7dd3fc"), 1.8, true)
		draw_colored_polygon(hex_in, Color("#38bdf8", 0.55))


## 军工蓝图网格 + 三干线发光脉络连线背景（含轻柔流动脉冲光点）
class BlueprintBackdrop extends Control:
	var hub_anchor: Control
	var branch_boxes: Dictionary = {} # branch_id -> Control
	var branch_colors: Dictionary = {
		"production": Color("#38bdf8"),
		"defense": Color("#4ade80"),
		"tactical": Color("#f87171"),
	}
	var _flow_t: float = 0.0

	func _ready() -> void:
		set_process(DisplayServer.get_name() != "headless")

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_flow_t = fmod(_flow_t + delta * 0.36, 1.0)
		queue_redraw()

	func _sample_polyline(pts: PackedVector2Array, frac: float) -> Vector2:
		var total := 0.0
		for i in range(pts.size() - 1):
			total += pts[i].distance_to(pts[i + 1])
		if total <= 0.01:
			return pts[0]
		var target := clampf(frac, 0.0, 1.0) * total
		var acc := 0.0
		for i in range(pts.size() - 1):
			var seg := pts[i].distance_to(pts[i + 1])
			if acc + seg >= target and seg > 0.001:
				return pts[i].lerp(pts[i + 1], (target - acc) / seg)
			acc += seg
		return pts[pts.size() - 1]

	func _draw() -> void:
		# 深海蓝图微网格
		var step := 36.0
		var grid_col := Color("#1e3a5f", 0.22)
		var x := 0.0
		while x < size.x:
			draw_line(Vector2(x, 0.0), Vector2(x, size.y), grid_col, 1.0)
			x += step
		var y := 0.0
		while y < size.y:
			draw_line(Vector2(0.0, y), Vector2(size.x, y), grid_col, 1.0)
			y += step

		if hub_anchor == null or not hub_anchor.is_visible_in_tree():
			return
		var self_pos := global_position
		var hub_rect := hub_anchor.get_global_rect()
		var hub_right := Vector2(hub_rect.end.x - self_pos.x, hub_rect.get_center().y - self_pos.y)
		var bus_x := hub_right.x + 14.0

		var offsets := {"production": -22.0, "defense": 0.0, "tactical": 22.0}
		var phase_shift := {"production": 0.0, "defense": 0.33, "tactical": 0.66}
		for bid in ["production", "defense", "tactical"]:
			var target: Control = branch_boxes.get(bid)
			if target == null or not target.is_visible_in_tree():
				continue
			var trect := target.get_global_rect()
			var dst := Vector2(trect.position.x - self_pos.x, trect.get_center().y - self_pos.y)
			if dst.x <= hub_right.x + 8.0:
				continue
			var src := Vector2(hub_right.x, hub_right.y + float(offsets.get(bid, 0.0)))
			var col: Color = branch_colors.get(bid, Color("#38bdf8"))
			var pts := PackedVector2Array([src, Vector2(bus_x, src.y), Vector2(bus_x, dst.y), dst])
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.26), 6.0, true)
			draw_polyline(pts, col, 2.2, true)
			draw_circle(Vector2(bus_x, dst.y), 3.6, col.lightened(0.25))
			draw_circle(dst, 3.6, col)
			var p_flow := _sample_polyline(pts, fmod(_flow_t + float(phase_shift[bid]), 1.0))
			draw_circle(p_flow, 6.2, Color(col.r, col.g, col.b, 0.28))
			draw_circle(p_flow, 2.8, Color(1, 1, 1, 0.92))


const Tech = preload("res://scripts/rules/production_technology.gd")
const SuperDamage = preload("res://scripts/rules/superweapon_damage.gd")
const CostIcon = preload("res://scripts/ui/resource_cost_icon.gd")
const TechFX = preload("res://scripts/ui/tech_tree_fx.gd")

const TECH_ORDER := [
	"structure_queue", "unit_queue_1", "refinery_miner", "joint_ra2_production",
	"repair_all", "production_recipes", "gdi_engineer_auto_tiberium", "auto_w", "superweapon_damage_1"
]
const BRANCH_SPECS := [
	{
		"id": "production",
		"code": "BRANCH 01 · 生产与产能扩编",
		"color": "#38bdf8",
		"bg": Color(0.05, 0.12, 0.20, 0.42),
		"ids": ["structure_queue", "unit_queue_1", "refinery_miner", "joint_ra2_production"]
	},
	{
		"id": "defense",
		"code": "BRANCH 02 · 防御维修与配方自动化",
		"color": "#4ade80",
		"bg": Color(0.05, 0.16, 0.12, 0.38),
		"ids": ["repair_all", "production_recipes", "gdi_engineer_auto_tiberium"]
	},
	{
		"id": "tactical",
		"code": "BRANCH 03 · 战术自动化与超武打击",
		"color": "#f87171",
		"bg": Color(0.18, 0.08, 0.10, 0.36),
		"ids": ["auto_w", "superweapon_damage_1"]
	}
]

var cosmetic_progress: Label
var cards: Dictionary = {}
var result_label: Label
var grid: GridContainer

var _selected_id: String = "structure_queue"
var _main_split: BoxContainer
var _branch_grids: Array[GridContainer] = []
var _backdrop: BlueprintBackdrop
var _nexus_badge: NexusCoreBadge
var _nexus_summary_labels: Dictionary = {}
var _milestone_bar: ProgressBar
var _total_progress_pill: Label
var _inspector_box: VBoxContainer
var _inspector_border_panel: PanelContainer
var _inspector_header_badge: Label
var _inspector_icon: TechVectorIcon
var _inspector_title: Label
var _inspector_sub: Label
var _inspector_desc: Label
var _inspector_tiers_box: VBoxContainer
var _inspector_levels_box: VBoxContainer
var _inspector_preset_wrap: PanelContainer
var _inspector_research_btn: Button
var _inspector_next_btn: Button
var _inspector_ai_panel: PanelContainer
var _inspector_ai_label: Label


func _ready() -> void:
	var kit = UiKit
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	# ==================== 1. 顶部战略里程碑与摘要带 ====================
	var top_strip := kit.make_panel(Color(0.055, 0.095, 0.15, 0.96), Color("#244769"), 8, 1, 12)
	top_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(top_strip)
	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 6)
	top_strip.add_child(top_vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top_vb.add_child(top_row)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	top_row.add_child(title_vb)
	title_vb.add_child(kit.make_label("生产、防御与战术科技", 22, kit.COL_ACCENT_2))
	var intro := kit.make_label("永久研究 · 消耗战略核心 · 同类数值升级合并展示，每级只购买一次 · 已解锁科技支持免费开关与等级切换", 13, kit.COL_GOLD)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_vb.add_child(intro)

	# 右侧总研究进度胶囊
	var prog_pill := kit.make_panel(Color("#0d1d2f"), Color("#38bdf8"), 6, 1, 8)
	prog_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(prog_pill)
	_total_progress_pill = kit.make_label("已研究 0 / 36 级", 13, Color("#bae6fd"))
	prog_pill.add_child(_total_progress_pill)

	# 第二行：外观奖励里程碑条 + 范围提示
	var mile_row := HBoxContainer.new()
	mile_row.add_theme_constant_override("separation", 12)
	top_vb.add_child(mile_row)

	var mile_panel := kit.make_panel(Color(0.09, 0.10, 0.08, 0.96), Color("#a16207"), 6, 1, 8)
	mile_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mile_row.add_child(mile_panel)
	var mile_hb := HBoxContainer.new()
	mile_hb.add_theme_constant_override("separation", 10)
	mile_panel.add_child(mile_hb)
	cosmetic_progress = kit.make_label("", 13, kit.COL_GOLD)
	cosmetic_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cosmetic_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mile_hb.add_child(cosmetic_progress)
	_milestone_bar = ProgressBar.new()
	_milestone_bar.max_value = 5.0
	_milestone_bar.show_percentage = false
	_milestone_bar.custom_minimum_size = Vector2(140, 12)
	_milestone_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#09111a")
	bar_bg.set_corner_radius_all(5)
	var bar_fg := StyleBoxFlat.new()
	bar_fg.bg_color = Color("#fbbf24")
	bar_fg.set_corner_radius_all(5)
	_milestone_bar.add_theme_stylebox_override("background", bar_bg)
	_milestone_bar.add_theme_stylebox_override("fill", bar_fg)
	mile_hb.add_child(_milestone_bar)

	var scope := kit.make_label("RA2 模式不加载养成 · 读取旧对局沿用当时科技状态", 12, Color("#8aa9c5"))
	scope.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mile_row.add_child(scope)

	# ==================== 2. 主体左右双栏：左侧蓝图树状网络 + 右侧指挥检视舱 ====================
	_main_split = BoxContainer.new()
	_main_split.vertical = false
	_main_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_split.add_theme_constant_override("separation", 14)
	add_child(_main_split)

	# ---------- 左侧：军工蓝图画布 ----------
	var canvas_panel := kit.make_panel(Color(0.035, 0.065, 0.11, 0.96), Color("#1e3d5c"), 10, 2, 12)
	canvas_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_panel.size_flags_stretch_ratio = 2.15
	_main_split.add_child(canvas_panel)

	# 使用 MarginContainer 叠加背景连线与前景节点
	var overlay_root := MarginContainer.new()
	overlay_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_panel.add_child(overlay_root)

	_backdrop = BlueprintBackdrop.new()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backdrop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay_root.add_child(_backdrop)

	var canvas_vb := VBoxContainer.new()
	canvas_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_vb.add_theme_constant_override("separation", 10)
	overlay_root.add_child(canvas_vb)

	var sector_lbl := kit.make_label("SECTOR 01 // LOGISTICS COMMAND NETWORK — TOPOLOGY VIEW", 11, Color("#4c7ca3"))
	canvas_vb.add_child(sector_lbl)

	var tree_hb := HBoxContainer.new()
	tree_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_hb.add_theme_constant_override("separation", 22)
	canvas_vb.add_child(tree_hb)

	# 左列：后勤指挥网络枢纽 + 当前新对局生效概览
	var hub_col := VBoxContainer.new()
	hub_col.custom_minimum_size = Vector2(168, 0)
	hub_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hub_col.add_theme_constant_override("separation", 12)
	tree_hb.add_child(hub_col)

	var hub_card := kit.make_panel(Color(0.045, 0.095, 0.16, 0.96), Color("#38bdf8"), 10, 2, 10)
	hub_col.add_child(hub_card)
	_backdrop.hub_anchor = hub_card
	var hub_vb := VBoxContainer.new()
	hub_vb.add_theme_constant_override("separation", 6)
	hub_card.add_child(hub_vb)
	_nexus_badge = NexusCoreBadge.new()
	_nexus_badge.custom_minimum_size = Vector2(116, 116)
	_nexus_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hub_vb.add_child(_nexus_badge)
	var hub_title := kit.make_label("后勤指挥网络", 15, Color("#e0f2fe"))
	hub_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hub_vb.add_child(hub_title)
	var hub_sub := kit.make_label("CORE NEXUS · ONLINE", 10, Color("#7dd3fc"))
	hub_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hub_vb.add_child(hub_sub)

	var ov_panel := kit.make_panel(Color(0.045, 0.085, 0.14, 0.96), Color("#1e3c5a"), 8, 1, 10)
	hub_col.add_child(ov_panel)
	var ov_vb := VBoxContainer.new()
	ov_vb.add_theme_constant_override("separation", 5)
	ov_panel.add_child(ov_vb)
	ov_vb.add_child(kit.make_label("新对局生效概览", 12, Color("#7dd3fc")))
	ov_vb.add_child(kit.divider())
	for row_spec in [
		["struct", "建筑/防御上限", "#38bdf8"],
		["unit", "单位队列上限", "#38bdf8"],
		["sw", "超武伤害倍率", "#f87171"],
		["auto", "自动化/维修", "#4ade80"]
	]:
		var rhb := HBoxContainer.new()
		ov_vb.add_child(rhb)
		var lk := kit.make_label(row_spec[1], 11, Color("#9eb7cf"))
		lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rhb.add_child(lk)
		var lv := kit.make_label("--", 11, Color(row_spec[2]))
		rhb.add_child(lv)
		_nexus_summary_labels[row_spec[0]] = lv

	# 右列：三大分支域容器
	var branches_vb := VBoxContainer.new()
	branches_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	branches_vb.add_theme_constant_override("separation", 12)
	tree_hb.add_child(branches_vb)

	for bspec in BRANCH_SPECS:
		var bcol := Color(str(bspec.color))
		var bpanel := kit.make_panel(bspec.bg, Color(bcol.r, bcol.g, bcol.b, 0.45), 8, 1, 10)
		bpanel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		branches_vb.add_child(bpanel)
		_backdrop.branch_boxes[str(bspec.id)] = bpanel

		var bvb := VBoxContainer.new()
		bvb.add_theme_constant_override("separation", 8)
		bpanel.add_child(bvb)

		var bhb := HBoxContainer.new()
		bvb.add_child(bhb)
		var bbadge := kit.make_panel(Color(bcol.r * 0.18, bcol.g * 0.18, bcol.b * 0.22, 0.95), bcol, 4, 1, 4)
		bhb.add_child(bbadge)
		bbadge.add_child(kit.make_label(str(bspec.code), 11, bcol.lightened(0.25)))

		var bgrid := GridContainer.new()
		bgrid.columns = 2
		bgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bgrid.add_theme_constant_override("h_separation", 12)
		bgrid.add_theme_constant_override("v_separation", 10)
		bvb.add_child(bgrid)
		_branch_grids.append(bgrid)
		if grid == null:
			grid = bgrid

		for id in bspec.ids:
			_build_tech_card(str(id), bgrid, bcol)

	# ---------- 右侧：指挥检视舱 ----------
	_inspector_border_panel = kit.make_panel(Color(0.055, 0.105, 0.165, 0.98), Color("#38bdf8"), 10, 2, 12)
	_inspector_border_panel.custom_minimum_size = Vector2(340, 0)
	_inspector_border_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_border_panel.size_flags_stretch_ratio = 1.0
	_main_split.add_child(_inspector_border_panel)
	_build_inspector(_inspector_border_panel)

	# 底部操作回执栏
	result_label = kit.make_label("", 13, kit.COL_OK)
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(result_label)

	Events.meta_changed.connect(refresh)
	resized.connect(_update_responsive_layout)
	call_deferred("_enhance_parent_scroll")
	_update_responsive_layout()
	refresh()


func _enhance_parent_scroll() -> void:
	var p := get_parent()
	while p != null:
		if p is ScrollContainer:
			TechFX.enhance_scroll(p as ScrollContainer, Color("#38bdf8"), 104.0)
			return
		p = p.get_parent()


func _accent_for(id: String) -> Color:
	if id in ["structure_queue", "unit_queue_1", "refinery_miner", "joint_ra2_production"]:
		return Color("#38bdf8")
	if id in ["repair_all", "production_recipes", "gdi_engineer_auto_tiberium"]:
		return Color("#4ade80")
	if id == "auto_w":
		return Color("#fbbf24")
	return Color("#f87171")


func _build_tech_card(id: String, parent_grid: GridContainer, _branch_col: Color) -> void:
	var kit = UiKit
	var accent := _accent_for(id)
	var definition := MetaProgress.technology_definition(id)

	var panel := kit.make_panel(Color(0.065, 0.11, 0.17, 0.97), Color("#254361"), 8, 1, 10)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_select_node(id))
	parent_grid.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)

	# 顶行：图标槽 + 名称 + 等级胶囊
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	content.add_child(head)

	var icon_box := kit.make_panel(Color("#08121d"), Color(accent.r, accent.g, accent.b, 0.65), 6, 1, 4)
	icon_box.custom_minimum_size = Vector2(40, 40)
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon_box)
	var icon := TechVectorIcon.new()
	icon.tech_id = id
	icon.accent = accent
	icon.custom_minimum_size = Vector2(30, 30)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.add_child(icon)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	head.add_child(title_col)

	var name_label := kit.make_label(str(definition.get("name", id)), 16, Color("#f1f5f9"))
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_col.add_child(name_label)

	var status := kit.make_label("", 12, kit.COL_WARN)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_col.add_child(status)

	# 简明说明（完整保留全部测试需要的关键文案）
	var desc := kit.make_label(str(definition.get("desc", "")), 12, Color("#b8cfe5"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(desc)

	var requirement := kit.make_label("前置科技：无", 11, kit.COL_DIM)
	requirement.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(requirement)

	# 分段进度槽
	var pips := TierPipBar.new()
	pips.custom_minimum_size = Vector2(0, 9)
	pips.fill_color = accent
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(pips)

	# 按钮与开关区（确保 card.button 和 OpeningOrders 位于同一父级容器且始终可见）
	var act_vb := VBoxContainer.new()
	act_vb.add_theme_constant_override("separation", 4)
	content.add_child(act_vb)

	var button := kit.make_button("", 13)
	button.custom_minimum_size.y = 32
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func():
		_selected_id = id
		_research(id))
	act_vb.add_child(button)

	var toggle := CheckButton.new()
	toggle.text = "立即启用" if id == "production_recipes" else "在新对局中启用"
	toggle.add_theme_font_size_override("font_size", 12)
	toggle.toggled.connect(func(enabled: bool):
		_selected_id = id
		if not MetaProgress.set_effect_enabled("tech", id, "", enabled):
			refresh()
			result_label.text = "开关未保存，请重试。")
	act_vb.add_child(toggle)

	var levels: OptionButton
	if Tech.UPGRADE_GROUPS.has(id):
		levels = OptionButton.new()
		levels.add_theme_font_size_override("font_size", 12)
		levels.item_selected.connect(func(idx: int):
			_selected_id = id
			_set_group_level(idx, id))
		act_vb.add_child(levels)

	if id == "production_recipes":
		var preset := kit.make_button("预设开局出兵…", 12)
		preset.name = "OpeningOrders"
		preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act_vb.add_child(preset)
		preset.pressed.connect(_open_opening_orders)
		TechFX.attach_fx(preset, Color("#38bdf8"), false, false)

	var card_fx := TechFX.attach_fx(panel, accent, false, false)
	var btn_fx := TechFX.attach_fx(button, Color("#fde047"), false, false)

	cards[id] = {
		"panel": panel,
		"fx": card_fx,
		"btn_fx": btn_fx,
		"pips": pips,
		"toggle": toggle,
		"button": button,
		"status": status,
		"requirement": requirement,
		"title": name_label,
		"desc": desc,
		"levels": levels
	}


func _build_inspector(host: PanelContainer) -> void:
	var kit = UiKit
	_inspector_box = VBoxContainer.new()
	_inspector_box.add_theme_constant_override("separation", 10)
	host.add_child(_inspector_box)

	var head := HBoxContainer.new()
	_inspector_box.add_child(head)
	var h_lbl := kit.make_label("INSPECTOR // 节点控制与分级档案", 12, Color("#7dd3fc"))
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h_lbl)
	_inspector_header_badge = kit.make_label("Lv.0", 12, Color("#4ade80"))
	head.add_child(_inspector_header_badge)
	_inspector_box.add_child(kit.divider())

	# 顶部大图标 + 名称
	var hero_hb := HBoxContainer.new()
	hero_hb.add_theme_constant_override("separation", 12)
	_inspector_box.add_child(hero_hb)
	var ibox := kit.make_panel(Color("#08131f"), Color("#38bdf8"), 8, 1, 6)
	ibox.custom_minimum_size = Vector2(64, 64)
	hero_hb.add_child(ibox)
	_inspector_icon = TechVectorIcon.new()
	_inspector_icon.custom_minimum_size = Vector2(50, 50)
	ibox.add_child(_inspector_icon)

	var hvb := VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.add_theme_constant_override("separation", 4)
	hero_hb.add_child(hvb)
	_inspector_title = kit.make_label("", 20, Color.WHITE)
	_inspector_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(_inspector_title)
	_inspector_sub = kit.make_label("", 12, Color("#7dd3fc"))
	_inspector_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(_inspector_sub)

	# 机制详述面板
	var desc_panel := kit.make_panel(Color("#08131e"), Color("#1f3b54"), 6, 1, 10)
	_inspector_box.add_child(desc_panel)
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 4)
	desc_panel.add_child(dvb)
	dvb.add_child(kit.make_label("战术机制说明", 12, Color("#7dd3fc")))
	_inspector_desc = kit.make_label("", 12, Color("#dce8f5"))
	_inspector_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dvb.add_child(_inspector_desc)

	# AI 超武难度说明面板（仅选中超武时显示）
	_inspector_ai_panel = kit.make_panel(Color("#1a1014"), Color("#7f1d1d"), 6, 1, 8)
	_inspector_box.add_child(_inspector_ai_panel)
	_inspector_ai_label = kit.make_label("", 11, Color("#fecaca"))
	_inspector_ai_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_ai_panel.add_child(_inspector_ai_label)

	# 研究阶梯路线
	_inspector_box.add_child(kit.make_label("研究阶梯路线", 13, Color("#cbd5e1")))
	_inspector_tiers_box = VBoxContainer.new()
	_inspector_tiers_box.add_theme_constant_override("separation", 5)
	_inspector_box.add_child(_inspector_tiers_box)

	# 分段生效等级快捷控制
	_inspector_box.add_child(kit.make_label("生效等级快捷控制（已解锁档位免费切换）", 13, Color("#cbd5e1")))
	_inspector_levels_box = VBoxContainer.new()
	_inspector_levels_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_levels_box.add_theme_constant_override("separation", 8)
	_inspector_box.add_child(_inspector_levels_box)

	# 生产配方专属：开局自动出兵快捷卡片
	_inspector_preset_wrap = kit.make_panel(Color("#0b1a29"), Color("#38bdf8"), 6, 1, 10)
	_inspector_box.add_child(_inspector_preset_wrap)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 6)
	_inspector_preset_wrap.add_child(pvb)
	pvb.add_child(kit.make_label("开局自动出兵预设队列（Lv.2 解锁）", 12, Color("#7dd3fc")))
	var pbtn := kit.make_button("打开开局出兵编排器…", 13)
	pbtn.name = "InspectorOpeningOrdersBtn"
	pbtn.pressed.connect(_open_opening_orders)
	pvb.add_child(pbtn)

	# 主研究大按钮 + 定位下一可研究项
	_inspector_research_btn = kit.make_button("", 15)
	_inspector_research_btn.custom_minimum_size.y = 42
	_inspector_research_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_research_btn.pressed.connect(func(): _research(_selected_id))
	_inspector_box.add_child(_inspector_research_btn)
	TechFX.attach_fx(_inspector_research_btn, Color("#fde047"), false, false)

	_inspector_next_btn = kit.make_button("定位下一项可研究科技 →", 12)
	_inspector_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_next_btn.pressed.connect(_jump_next_researchable)
	_inspector_box.add_child(_inspector_next_btn)
	TechFX.attach_fx(_inspector_next_btn, Color("#38bdf8"), false, false)


func _open_opening_orders() -> void:
	var editor = preload("res://scripts/ui/opening_orders.gd").new()
	add_child(editor)
	editor.popup_centered()


func _select_node(id: String) -> void:
	if not cards.has(id):
		return
	_selected_id = id
	_refresh_selection_visuals()
	_refresh_inspector()


func _jump_next_researchable() -> void:
	for id: String in TECH_ORDER:
		if Tech.UPGRADE_GROUPS.has(id):
			var next := _next_tier(id)
			if not next.is_empty() and MetaProgress.technology_block_reason(next).is_empty():
				_select_node(id)
				return
		elif not MetaProgress.technology_owned(id) and MetaProgress.technology_block_reason(id).is_empty():
			_select_node(id)
			return


func _update_responsive_layout() -> void:
	var w := size.x
	if w <= 1.0:
		w = get_viewport_rect().size.x
	var stacked := w < 1080.0
	_main_split.vertical = stacked
	var cols := 1 if w < 780.0 else 2
	for g in _branch_grids:
		g.columns = cols
	if _backdrop != null:
		_backdrop.queue_redraw()


func refresh() -> void:
	var rewards := PackedStringArray()
	var target_count := 5
	for value: String in GameData.meta_config.get("cosmetic_research_rewards", {}):
		var cname := MetaProgress.Cosmetics.display_name(value)
		var count := MetaProgress.Cosmetics.research_required(value)
		target_count = maxi(target_count, count)
		rewards.append("%s（%d 项%s）" % [cname, count, " · 已解锁" if MetaProgress.cosmetic_owned(value) else ""])
	var done_cnt := MetaProgress.researched_count()
	cosmetic_progress.text = "外观奖励 · 累计研究 %d 项　%s" % [done_cnt, "　".join(rewards)]
	if _milestone_bar != null:
		_milestone_bar.max_value = float(target_count)
		_milestone_bar.value = minf(float(done_cnt), float(target_count))

	var total_levels := 0
	var researched_levels := 0
	for id in cards:
		var card: Dictionary = cards[id]
		if Tech.UPGRADE_GROUPS.has(id):
			var tiers: Array = Tech.UPGRADE_GROUPS[id]
			total_levels += tiers.size()
			var r_cnt := 0
			var a_cnt := 0
			for i in tiers.size():
				if MetaProgress.technology_owned(tiers[i]):
					r_cnt = i + 1
				if MetaProgress.technology_active(tiers[i]):
					a_cnt = i + 1
			researched_levels += r_cnt
			_refresh_group(str(id), card)
			var next := _next_tier(id)
			card.button.icon = null if next.is_empty() else CostIcon.texture(MetaProgress.technology_definition(next).currency)
			_update_card_pips(card, tiers.size(), r_cnt, a_cnt)
			_style_card_button(card.button, next.is_empty(), not card.button.disabled)
			continue

		total_levels += 1
		var definition := MetaProgress.technology_definition(id)
		var owned := MetaProgress.technology_owned(id)
		if owned:
			researched_levels += 1
		var reason := MetaProgress.technology_block_reason(id)
		card.button.disabled = not reason.is_empty()
		card.button.text = "✓ 已永久解锁" if owned else "研究 · %d %s" % [int(definition.get("cost", 0)), MetaProgress.currency_name(str(definition.get("currency", "credits")))]
		card.button.icon = null if owned else CostIcon.texture(definition.currency)
		card.button.tooltip_text = reason if not reason.is_empty() else "立即研究并永久保存；在下一场扩展模式对局启用。"
		if id == "production_recipes" and reason.is_empty():
			card.button.tooltip_text = "研究后立即在当前扩展对局启用。"
		card.toggle.visible = owned
		card.toggle.set_pressed_no_signal(MetaProgress.effect_enabled("tech", id))
		if owned:
			card.status.text = "● 已启用" if MetaProgress.technology_active(id) else ("前置已关闭，暂不生效" if card.toggle.button_pressed else "○ 已关闭")
			card.status.add_theme_color_override("font_color", Color("#4ade80") if MetaProgress.technology_active(id) else Color("#94a3b8"))
		else:
			card.status.text = reason if not reason.is_empty() else "◆ 可研究 · 尚未解锁"
			card.status.add_theme_color_override("font_color", Color("#fde047") if reason.is_empty() else UiKit.COL_WARN)
		if id == "refinery_miner" and GM.unlock_production_tech and not owned:
			card.status.text += "\n当前矿车调试开关已开启，临时可用不代表永久解锁。"
		var prerequisites := PackedStringArray()
		for dependency in definition.get("requires", []):
			prerequisites.append(str(MetaProgress.technology_definition(str(dependency)).get("name", dependency)))
		card.requirement.text = "前置科技：" + ("无" if prerequisites.is_empty() else "、".join(prerequisites))
		_update_card_pips(card, 1, 1 if owned else 0, 1 if MetaProgress.technology_active(id) else 0)
		_style_card_button(card.button, owned, not card.button.disabled)

	if _total_progress_pill != null:
		_total_progress_pill.text = "已研究 %d / %d 级" % [researched_levels, total_levels]
	if _nexus_badge != null:
		_nexus_badge.researched_total = researched_levels
		_nexus_badge.max_total = maxi(1, total_levels)
		_nexus_badge.queue_redraw()

	_refresh_nexus_summary()
	_refresh_selection_visuals()
	_refresh_inspector()
	if _backdrop != null:
		_backdrop.call_deferred("queue_redraw")


func _update_card_pips(card: Dictionary, total: int, researched: int, active: int) -> void:
	var pips: TierPipBar = card.get("pips")
	if pips == null:
		return
	var segs := mini(total, 10)
	pips.max_segments = segs
	pips.filled_segments = int(round(float(researched) / float(maxi(1, total)) * float(segs))) if total > 10 else researched
	pips.active_segments = int(round(float(active) / float(maxi(1, total)) * float(segs))) if total > 10 else active
	pips.maxed = researched >= total
	pips.queue_redraw()


func _style_card_button(btn: Button, is_maxed: bool, can_buy: bool) -> void:
	if is_maxed:
		btn.add_theme_stylebox_override("disabled", UiKit.panel_style(Color("#113122"), Color("#369964"), 5, 1, 6))
		btn.add_theme_color_override("font_disabled_color", Color("#86efac"))
	elif can_buy:
		btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color("#6b3c0b"), Color("#f59e0b"), 5, 1, 6))
		btn.add_theme_stylebox_override("hover", UiKit.panel_style(Color("#8c4f0d"), Color("#fde047"), 5, 1, 6))
		btn.add_theme_color_override("font_color", Color("#fffbeb"))
	else:
		btn.add_theme_stylebox_override("disabled", UiKit.panel_style(Color("#0f1724"), Color("#29394d"), 5, 1, 6))
		btn.add_theme_color_override("font_disabled_color", Color("#64748b"))


func _refresh_nexus_summary() -> void:
	var s_active := _active_group_level(Tech.STRUCTURE_QUEUE)
	var u_active := _active_group_level("unit_queue_1")
	var sw_active := _active_group_level(SuperDamage.ID)
	var rep_active := _active_group_level("repair_all")
	var rec_active := _active_group_level("production_recipes")
	if _nexus_summary_labels.has("struct"):
		_nexus_summary_labels.struct.text = "%d 项" % _capacity(Tech.STRUCTURE_QUEUE, s_active)
	if _nexus_summary_labels.has("unit"):
		_nexus_summary_labels.unit.text = "%d 项" % _capacity("unit_queue_1", u_active)
	if _nexus_summary_labels.has("sw"):
		_nexus_summary_labels.sw.text = "%d%%" % SuperDamage.percent(sw_active)
	if _nexus_summary_labels.has("auto"):
		_nexus_summary_labels.auto.text = "配方%d · 维修%d" % [rec_active, rep_active]


func _active_group_level(id: String) -> int:
	var tiers: Array = Tech.UPGRADE_GROUPS.get(id, [])
	var active := 0
	for i in tiers.size():
		if MetaProgress.technology_active(str(tiers[i])):
			active = i + 1
	return active


func _researched_group_level(id: String) -> int:
	var tiers: Array = Tech.UPGRADE_GROUPS.get(id, [])
	var r := 0
	for i in tiers.size():
		if MetaProgress.technology_owned(str(tiers[i])):
			r = i + 1
	return r


func _refresh_selection_visuals() -> void:
	for id: String in cards:
		var card: Dictionary = cards[id]
		var panel: PanelContainer = card.get("panel")
		if panel == null:
			continue
		var accent := _accent_for(id)
		var is_sel := id == _selected_id
		var is_max := false
		if Tech.UPGRADE_GROUPS.has(id):
			is_max = _next_tier(id).is_empty()
		else:
			is_max = MetaProgress.technology_owned(id)
		var border := Color("#fde047") if is_sel else (Color("#4ade80") if is_max else Color(accent.r, accent.g, accent.b, 0.55))
		var bg := Color(0.09, 0.16, 0.25, 0.98) if is_sel else (Color(0.055, 0.125, 0.105, 0.96) if is_max else Color(0.065, 0.11, 0.17, 0.97))
		panel.add_theme_stylebox_override("panel", UiKit.panel_style(bg, border, 8, 2 if is_sel else 1, 10))
		var can_buy: bool = not bool(card.button.disabled)
		var cfx: TechFX.PulseRippleOverlay = card.get("fx")
		if cfx != null:
			cfx.accent = Color("#fde047") if is_sel else (Color("#4ade80") if is_max else accent)
			cfx.strong_breath = is_sel
			cfx.breathing = (not is_sel) and can_buy
		var bfx: TechFX.PulseRippleOverlay = card.get("btn_fx")
		if bfx != null:
			bfx.breathing = can_buy
			bfx.accent = Color("#fde047") if can_buy else Color("#4ade80")


func _refresh_inspector() -> void:
	if _inspector_box == null or not cards.has(_selected_id):
		return
	var id := _selected_id
	var accent := _accent_for(id)
	var card: Dictionary = cards[id]

	_inspector_border_panel.add_theme_stylebox_override("panel", UiKit.panel_style(Color(0.055, 0.105, 0.165, 0.98), accent, 10, 2, 12))
	_inspector_icon.tech_id = id
	_inspector_icon.accent = accent
	_inspector_icon.queue_redraw()
	_inspector_title.text = card.title.text
	_inspector_sub.text = card.status.text
	_inspector_desc.text = card.desc.text

	# 超武专属 AI 说明区
	_inspector_ai_panel.visible = id == SuperDamage.ID
	if _inspector_ai_panel.visible:
		_inspector_ai_label.text = SuperDamage.ai_description()

	# 阶梯路线刷新（先 remove_child 再 queue_free，避免同帧布局残留）
	for c in _inspector_tiers_box.get_children():
		_inspector_tiers_box.remove_child(c)
		c.queue_free()
	var is_group := Tech.UPGRADE_GROUPS.has(id)
	var tiers: Array = Tech.UPGRADE_GROUPS[id] if is_group else [id]
	var researched := _researched_group_level(id) if is_group else (1 if MetaProgress.technology_owned(id) else 0)
	var active := _active_group_level(id) if is_group else (1 if MetaProgress.technology_active(id) else 0)
	_inspector_header_badge.text = ("已满级 · Lv.%d" % tiers.size()) if researched >= tiers.size() else ("Lv.%d / %d" % [researched, tiers.size()])

	var display_indices: Array[int] = []
	if tiers.size() <= 5:
		for i in tiers.size():
			display_indices.append(i)
	else:
		# 超武 20 级展示前后窗口（当前附近 + 满级）
		var start_i := maxi(0, researched - 2)
		var end_i := mini(tiers.size() - 1, start_i + 4)
		for i in range(start_i, end_i + 1):
			display_indices.append(i)
		if end_i < tiers.size() - 1:
			display_indices.append(tiers.size() - 1)

	for i in display_indices:
		var tid := str(tiers[i])
		var tdef := MetaProgress.technology_definition(tid)
		var owned := MetaProgress.technology_owned(tid)
		var is_next := (not owned) and (i == researched)
		var row_bg := Color("#0d221c") if owned else (Color("#231c0e") if is_next else Color("#0a1420"))
		var row_bd := Color("#4ade80") if owned else (Color("#f59e0b") if is_next else Color("#1f354d"))
		var rp := UiKit.make_panel(row_bg, row_bd, 5, 1, 7)
		_inspector_tiers_box.add_child(rp)
		var rhb := HBoxContainer.new()
		rhb.add_theme_constant_override("separation", 8)
		rp.add_child(rhb)
		var lv_tag := UiKit.make_label("Lv.%d" % (i + 1), 12, row_bd)
		lv_tag.custom_minimum_size = Vector2(38, 0)
		rhb.add_child(lv_tag)
		var tname := UiKit.make_label(_tier_summary_label(id, i, tdef), 12, Color("#ecfdf5") if owned else (Color("#fef3c7") if is_next else Color("#8da4bd")))
		tname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tname.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rhb.add_child(tname)
		var cost_lbl := UiKit.make_label("✓ 已解锁" if owned else "%d 核心" % int(tdef.get("cost", 0)), 12, Color("#4ade80") if owned else (Color("#fde047") if is_next else Color("#64748b")))
		rhb.add_child(cost_lbl)

	# 分段生效等级快捷控制（先 remove_child 再 queue_free，防止同帧挤压裁切）
	for c in _inspector_levels_box.get_children():
		_inspector_levels_box.remove_child(c)
		c.queue_free()

	var style_active_pill := func(btn: Button) -> void:
		btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color("#14452f"), Color("#4ade80"), 5, 2, 6))
		btn.add_theme_stylebox_override("hover", UiKit.panel_style(Color("#19593c"), Color("#86efac"), 5, 2, 6))
		btn.add_theme_stylebox_override("pressed", UiKit.panel_style(Color("#103b27"), Color("#4ade80"), 5, 2, 6))
		btn.add_theme_color_override("font_color", Color("#ecfdf5"))
		btn.add_theme_color_override("font_hover_color", Color.WHITE)

	if is_group:
		# 超武等高阶多级科技（>5 级）：额外提供精确 0..已解锁 军工滑动条 + -/+ 微调
		if tiers.size() > 5:
			var slider_panel := UiKit.make_panel(Color("#08131f"), Color("#24425e"), 6, 1, 8)
			slider_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_inspector_levels_box.add_child(slider_panel)
			var svb := VBoxContainer.new()
			svb.add_theme_constant_override("separation", 6)
			slider_panel.add_child(svb)

			var shb := HBoxContainer.new()
			shb.add_theme_constant_override("separation", 6)
			svb.add_child(shb)
			var cur_lbl := UiKit.make_label("当前生效：关闭（100%）" if active == 0 else "当前生效：Lv.%d / %d（%d%%）" % [active, researched, SuperDamage.percent(active)], 12, Color("#4ade80") if active > 0 else Color("#94a3b8"))
			cur_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			shb.add_child(cur_lbl)

			var minus_b := UiKit.make_button("－", 12)
			minus_b.custom_minimum_size = Vector2(30, 26)
			minus_b.disabled = active <= 0
			var cap_id_m := id
			var cap_lv_m := maxi(0, active - 1)
			minus_b.pressed.connect(func():
				if not MetaProgress.set_technology_group_level(cap_id_m, cap_lv_m):
					result_label.text = "科技等级开关未保存，请重试。"
				refresh())
			shb.add_child(minus_b)

			var plus_b := UiKit.make_button("＋", 12)
			plus_b.custom_minimum_size = Vector2(30, 26)
			plus_b.disabled = active >= researched
			var cap_id_p := id
			var cap_lv_p := mini(researched, active + 1)
			plus_b.pressed.connect(func():
				if not MetaProgress.set_technology_group_level(cap_id_p, cap_lv_p):
					result_label.text = "科技等级开关未保存，请重试。"
				refresh())
			shb.add_child(plus_b)

			var slider := HSlider.new()
			slider.min_value = 0
			slider.max_value = maxi(1, researched)
			slider.step = 1
			slider.value = active
			slider.editable = researched > 0
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var s_track := StyleBoxFlat.new()
			s_track.bg_color = Color("#0c1c2e")
			s_track.border_color = Color("#244769")
			s_track.set_border_width_all(1)
			s_track.set_corner_radius_all(4)
			s_track.content_margin_top = 4
			s_track.content_margin_bottom = 4
			var s_fill := StyleBoxFlat.new()
			s_fill.bg_color = Color(accent.r, accent.g, accent.b, 0.85)
			s_fill.set_corner_radius_all(4)
			var s_fill_hi := StyleBoxFlat.new()
			s_fill_hi.bg_color = accent.lightened(0.2)
			s_fill_hi.set_corner_radius_all(4)
			slider.add_theme_stylebox_override("slider", s_track)
			slider.add_theme_stylebox_override("grabber_area", s_fill)
			slider.add_theme_stylebox_override("grabber_area_highlight", s_fill_hi)
			var cap_id_s := id
			var cap_res := researched
			var is_dragging := [false]
			slider.drag_started.connect(func(): is_dragging[0] = true)
			slider.value_changed.connect(func(v: float):
				var lv_i := int(round(v))
				cur_lbl.text = "当前生效：关闭（100%）" if lv_i == 0 else "当前生效：Lv.%d / %d（%d%%）" % [lv_i, cap_res, SuperDamage.percent(lv_i)]
				if not is_dragging[0] and lv_i != _active_group_level(cap_id_s):
					if not MetaProgress.set_technology_group_level(cap_id_s, lv_i):
						result_label.text = "科技等级开关未保存，请重试。"
					refresh())
			slider.drag_ended.connect(func(changed: bool):
				is_dragging[0] = false
				var lv_i := int(round(slider.value))
				if changed and lv_i != _active_group_level(cap_id_s):
					if not MetaProgress.set_technology_group_level(cap_id_s, lv_i):
						result_label.text = "科技等级开关未保存，请重试。"
					refresh())
			svb.add_child(slider)

		var choice_levels: Array[int] = []
		if tiers.size() <= 5:
			for lv in range(0, tiers.size() + 1):
				choice_levels.append(lv)
		else:
			for lv in [0, 1, 5, 10, 15, 20]:
				if lv <= researched or lv == 0:
					choice_levels.append(lv)
			if researched > 0 and not (researched in choice_levels):
				choice_levels.append(researched)
				choice_levels.sort()

		var pill_grid := GridContainer.new()
		pill_grid.columns = 3
		pill_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill_grid.add_theme_constant_override("h_separation", 6)
		pill_grid.add_theme_constant_override("v_separation", 6)
		_inspector_levels_box.add_child(pill_grid)

		for lv in choice_levels:
			var unlocked := lv <= researched
			var is_cur := lv == active
			var txt := "关闭" if lv == 0 else ("Lv.%d" % lv)
			var b := UiKit.make_button(txt, 12)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(72, 30)
			b.disabled = not unlocked
			if is_cur:
				style_active_pill.call(b)
			var cap_id := id
			var cap_lv := lv
			b.pressed.connect(func():
				if not MetaProgress.set_technology_group_level(cap_id, cap_lv):
					result_label.text = "科技等级开关未保存，请重试。"
				refresh())
			TechFX.attach_fx(b, Color("#4ade80") if is_cur else accent, false, false)
			pill_grid.add_child(b)
	else:
		var owned := MetaProgress.technology_owned(id)
		var enabled := MetaProgress.effect_enabled("tech", id)
		var single_grid := GridContainer.new()
		single_grid.columns = 2
		single_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		single_grid.add_theme_constant_override("h_separation", 8)
		_inspector_levels_box.add_child(single_grid)
		for opt in [[false, "关闭"], [true, "新对局启用"]]:
			var is_cur := owned and (enabled == bool(opt[0]))
			var b := UiKit.make_button(str(opt[1]), 12)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(90, 30)
			b.disabled = not owned
			if is_cur:
				style_active_pill.call(b)
			var cap_id := id
			var cap_en := bool(opt[0])
			b.pressed.connect(func():
				if not MetaProgress.set_effect_enabled("tech", cap_id, "", cap_en):
					result_label.text = "开关未保存，请重试。"
				refresh())
			TechFX.attach_fx(b, Color("#4ade80") if is_cur else accent, false, false)
			single_grid.add_child(b)

	# 生产配方专属预设入口
	_inspector_preset_wrap.visible = id == "production_recipes"
	if _inspector_preset_wrap.visible:
		var pbtn: Button = _inspector_preset_wrap.find_child("InspectorOpeningOrdersBtn", true, false)
		if pbtn != null:
			pbtn.disabled = researched < 2

	# 同步主研究按钮
	_inspector_research_btn.text = card.button.text
	_inspector_research_btn.icon = card.button.icon
	_inspector_research_btn.disabled = card.button.disabled
	_inspector_research_btn.tooltip_text = card.button.tooltip_text
	_style_card_button(_inspector_research_btn, researched >= tiers.size(), not card.button.disabled)


func _tier_summary_label(group_id: String, idx: int, tdef: Dictionary) -> String:
	match group_id:
		Tech.STRUCTURE_QUEUE:
			return "建筑与防御上限扩至 %d 项" % _capacity(group_id, idx + 1)
		"unit_queue_1":
			return "单位生产建筑上限扩至 %d 项" % _capacity(group_id, idx + 1)
		Tech.REFINERY_MINER:
			return "每座矿场独立制造矿车" if idx == 0 else "矿车复数预约最多 %d 辆" % Tech.MINER_CAPACITY
		"repair_all":
			return "一键维修所有受损建筑" if idx == 0 else "自动抢修持续维护受损建筑"
		"production_recipes":
			return "战场保存配方并整组下单" if idx == 0 else "预设开局自动排队出兵"
		SuperDamage.ID:
			return "超武总伤害提升至 %d%%" % SuperDamage.percent(idx + 1)
		_:
			return str(tdef.get("name", group_id))


func _research(id: String) -> void:
	var orig_id := id
	if Tech.UPGRADE_GROUPS.has(id):
		id = _next_tier(id)
		if id.is_empty():
			return
	if MetaProgress.research_technology(id):
		result_label.text = "已永久解锁「%s」。开始新的扩展模式对局即可生效。" % MetaProgress.technology_definition(id).name
		if id == "production_recipes":
			result_label.text = "已解锁生产配方，当前扩展对局即可使用。"
		if cards.has(orig_id):
			var cfx: TechFX.PulseRippleOverlay = cards[orig_id].get("fx")
			if cfx != null:
				cfx.trigger_ripple(cfx.size * 0.5, Color("#4ade80"), true)
	else:
		var reason := MetaProgress.technology_block_reason(id)
		result_label.text = reason if not reason.is_empty() else "保存失败，未扣除核心，请重试。"
	refresh()


func _next_tier(id: String) -> String:
	for tier: String in Tech.UPGRADE_GROUPS[id]:
		if not MetaProgress.technology_owned(tier):
			return tier
	return ""


func _capacity(id: String, level: int) -> int:
	if id == Tech.REFINERY_MINER:
		return [0, 1, Tech.MINER_CAPACITY][level]
	var preview := Tech.new()
	preview.unlocked["ally"] = Tech.UPGRADE_GROUPS[id].slice(0, level)
	return preview.structure_capacity("ally") if id == Tech.STRUCTURE_QUEUE else preview.unit_capacity("ally")


func _refresh_group(id: String, card: Dictionary) -> void:
	if id == SuperDamage.ID:
		_refresh_superweapon_damage(card)
		return
	var tiers: Array = Tech.UPGRADE_GROUPS[id]
	var researched := 0
	var active := 0
	for i in tiers.size():
		if MetaProgress.technology_owned(tiers[i]):
			researched = i + 1
		if MetaProgress.technology_active(tiers[i]):
			active = i + 1
	var next := _next_tier(id)
	if id == "production_recipes":
		_refresh_repair_group(card, researched, active, next)
		card.title.text = "生产配方 · Lv.%d / 2" % researched
		card.desc.text = "一级可在战场保存配方并整组下单。二级可在此预设出兵，新的扩展对局会在工厂就绪时自动排队，按生产进度付费。"
		card.requirement.text = "先研究生产配方，再研究开局自动出兵。"
		card.button.get_parent().get_node("OpeningOrders").disabled = researched < 2
		return
	if id == "repair_all":
		_refresh_repair_group(card, researched, active, next)
		return
	var title := "建筑预约" if id == Tech.STRUCTURE_QUEUE else "单位预约"
	card.title.text = "%s · Lv.%d / %d" % [title, researched, tiers.size()]
	var scope := "建筑与防御各自的订单上限" if id == Tech.STRUCTURE_QUEUE else "每座单位生产建筑的订单上限"
	card.desc.text = "%s：%d 项" % [scope, _capacity(id, researched)]
	if not next.is_empty():
		card.desc.text += " → %d 项（下一等级）" % _capacity(id, tiers.find(next) + 1)
	card.desc.text += "。\n" + ("研究后，已就绪建筑不阻塞后续生产。" if id == Tech.STRUCTURE_QUEUE else "包含正在生产的一项；矿场容量由矿场科技决定。")
	var progression := PackedStringArray()
	for i in tiers.size():
		progression.append("Lv.%d：%d 项" % [i + 1, _capacity(id, i + 1)])
	card.requirement.text = "各级容量：" + " / ".join(progression)
	if id == Tech.REFINERY_MINER:
		card.title.text = "矿场矿车制造 · Lv.%d / 2" % researched
		card.desc.text = "1级可在每座矿场付费制造一辆矿车，出厂后自动采矿。\n2级解锁矿车复数预约，连续点击可排入最多 %d 辆（含在产），逐辆制造。" % Tech.MINER_CAPACITY
		card.requirement.text = "研究1级后可升级至2级。"
	card.requirement.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var reason := "" if next.is_empty() else MetaProgress.technology_block_reason(next)
	card.button.disabled = next.is_empty() or not reason.is_empty()
	if next.is_empty():
		card.button.text = "✓ 已满级 · 永久解锁"
	else:
		var definition := MetaProgress.technology_definition(next)
		card.button.text = "%s Lv.%d · %d %s" % ["研究" if researched == 0 else "升级至", tiers.find(next) + 1, int(definition.cost), MetaProgress.currency_name(str(definition.currency))]
	card.button.tooltip_text = reason if not reason.is_empty() else "逐级研究并永久保存；仅新扩展对局生效。"
	card.status.text = "新对局：%s · 当前上限 %d 项" % ["关闭" if active == 0 else "启用 Lv.%d" % active, _capacity(id, active)]
	card.status.add_theme_color_override("font_color", Color("#4ade80") if active > 0 else (Color("#fde047") if reason.is_empty() else UiKit.COL_WARN))
	if not reason.is_empty():
		card.status.text += "\n" + reason
	if id == Tech.REFINERY_MINER and GM.unlock_production_tech and researched == 0:
		card.status.text += "\n调试开关临时启用1级。"
	card.toggle.hide()
	card.levels.clear()
	card.levels.add_item("在新对局中关闭", 0)
	for i in tiers.size():
		if not MetaProgress.technology_owned(tiers[i]):
			break
		card.levels.add_item("在新对局中启用 Lv.%d · %d 项" % [i + 1, _capacity(id, i + 1)], i + 1)
	card.levels.select(card.levels.get_item_index(active))
	card.levels.visible = researched > 0


func _refresh_repair_group(card: Dictionary, researched: int, active: int, next: String) -> void:
	var labels := ["关闭", "生产配方", "开局自动出兵"] if card == cards.production_recipes else ["关闭", "一键维修", "自动抢修"]
	card.title.text = "一键维修 · Lv.%d / 2" % researched
	card.desc.text = "1级同时维修当前受损的己方建筑。2级可切换自动抢修，持续维修新受损的建筑，按实际维修量付费。"
	card.requirement.text = "研究一键维修后可升级自动抢修。"
	var reason := "" if next.is_empty() else MetaProgress.technology_block_reason(next)
	card.button.disabled = next.is_empty() or not reason.is_empty()
	card.button.text = "✓ 已满级" if next.is_empty() else "研究%s · %d 战略核心" % [labels[researched + 1], MetaProgress.technology_definition(next).cost]
	card.status.text = "新对局 · " + str(labels[active])
	card.status.add_theme_color_override("font_color", Color("#4ade80") if active > 0 else (Color("#fde047") if reason.is_empty() else UiKit.COL_WARN))
	if not reason.is_empty():
		card.status.text += "\n" + reason
	card.toggle.hide()
	card.levels.clear()
	for i in range(researched + 1):
		card.levels.add_item(labels[i], i)
	card.levels.select(active)
	card.levels.visible = researched > 0


func _set_group_level(index: int, id: String) -> void:
	var level: int = cards[id].levels.get_item_id(index)
	if not MetaProgress.set_technology_group_level(id, level):
		refresh()
		result_label.text = "科技等级开关未保存，请重试。"


func _refresh_superweapon_damage(card: Dictionary) -> void:
	var rule = SuperDamage
	var researched := 0
	var active := 0
	for i in rule.LEVELS.size():
		if MetaProgress.technology_owned(rule.LEVELS[i]):
			researched = i + 1
		if MetaProgress.technology_active(rule.LEVELS[i]):
			active = i + 1
	var next := _next_tier(rule.ID)
	card.title.text = "超级武器伤害强化 · Lv.%d / 20" % researched
	card.desc.text = "总伤害：%d%%" % rule.percent(researched)
	if not next.is_empty():
		card.desc.text += " → %d%%（下一等级）" % rule.percent(researched + 1)
	card.desc.text += "。\n强化己方核弹爆炸、核弹辐射和闪电风暴；不改变范围、持续时间及充能时间。仅新扩展对局生效。"
	card.desc.text += "\n" + rule.ai_description()
	card.requirement.text = "每级 +20 个百分点，满级总伤害 500%（5 倍）；逐级研究。"
	card.requirement.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var reason := "" if next.is_empty() else MetaProgress.technology_block_reason(next)
	card.button.disabled = next.is_empty() or not reason.is_empty()
	card.button.text = "✓ 已满级 · 永久解锁" if next.is_empty() else "升级至 Lv.%d · %d 战略核心" % [researched + 1, MetaProgress.technology_definition(next).cost]
	card.button.tooltip_text = reason if not reason.is_empty() else "逐级研究并永久保存；仅新扩展对局生效。"
	card.status.text = "新对局：%s · 总伤害 %d%%" % ["关闭" if active == 0 else "启用 Lv.%d" % active, rule.percent(active)]
	card.status.add_theme_color_override("font_color", Color("#4ade80") if active > 0 else (Color("#fde047") if reason.is_empty() else UiKit.COL_WARN))
	if not reason.is_empty():
		card.status.text += "\n" + reason
	card.toggle.hide()
	card.levels.clear()
	card.levels.add_item("在新对局中关闭", 0)
	for i in researched:
		card.levels.add_item("启用 Lv.%d · 总伤害 %d%%" % [i + 1, rule.percent(i + 1)], i + 1)
	card.levels.select(card.levels.get_item_index(active))
	card.levels.visible = researched > 0
