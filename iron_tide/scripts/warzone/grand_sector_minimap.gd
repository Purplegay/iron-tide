extends Control
## 右侧战情仪内嵌「交互式 4×3 战区单位小地图」
## 职责：高清展示当前选中战区实景与全部双方红警 Cameo 单位/建筑小图标，支持直接点击己方单位格子触发部队分流！

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const WorldState = preload("res://scripts/warzone/grand_world_state.gd")

signal ally_cell_clicked(gx: int, gy: int, kind: String)

var state: Dictionary = {}
var sector_id: String = "s_0_4"
var selected_cell: Vector2i = Vector2i(-1, -1)
var _world_canvas = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(136, 90)

func setup(p_canvas, p_state: Dictionary, p_sector_id: String) -> void:
	_world_canvas = p_canvas
	state = p_state
	if sector_id != p_sector_id:
		selected_cell = Vector2i(-1, -1)
	sector_id = p_sector_id
	queue_redraw()

func _kind_label(kind: String) -> String:
	match kind:
		"mcv": return "MCV"
		"base": return "基"
		"barracks": return "兵"
		"factory": return "厂"
		"refinery": return "矿"
		"harvester": return "车"
		"defense": return "防"
		"infantry": return "步"
		_: return "坦"

func _kind_full_name(kind: String) -> String:
	match kind:
		"mcv": return "机动基地车(MCV)"
		"base": return "建造厂"
		"barracks": return "兵营"
		"factory": return "战车工厂"
		"refinery": return "矿场"
		"harvester": return "采矿车"
		"defense": return "防御工事"
		"infantry": return "步兵"
		_: return "装甲部队"

func _kind_color(kind: String, is_ally: bool) -> Color:
	if not is_ally:
		return Color("#ef4444")
	match kind:
		"mcv": return Color("#fde047")
		"base": return Color("#fbbf24")
		"refinery": return Color("#a3e635")
		"harvester": return Color("#4ade80")
		_: return Color("#38bdf8")

func _gui_input(event: InputEvent) -> void:
	if state.is_empty():
		return
	var sec: Dictionary = state.get("sectors", {}).get(sector_id, {})
	if event is InputEventMouseMotion:
		if not bool(sec.get("explored", false)):
			tooltip_text = "未探索黑幕战区"
			return
		var mm := event as InputEventMouseMotion
		var inner_h := Rect2(Vector2(4, 4), Vector2(maxf(20.0, size.x - 8.0), maxf(20.0, size.y - 8.0)))
		if inner_h.has_point(mm.position):
			var gx_h := clampi(int(floor(((mm.position.x - inner_h.position.x) / inner_h.size.x) * float(WorldState.GRID_COLS))), 0, WorldState.GRID_COLS - 1)
			var gy_h := clampi(int(floor(((mm.position.y - inner_h.position.y) / inner_h.size.y) * float(WorldState.GRID_ROWS))), 0, WorldState.GRID_ROWS - 1)
			var parts: Array[String] = []
			for ic: Dictionary in sec.get("macro_icons", []):
				if int(ic.get("gx", -1)) == gx_h and int(ic.get("gy", -1)) == gy_h:
					var side_p := "我方" if str(ic.get("side", "ally")) == "ally" else "敌方"
					parts.append("%s%s×%d" % [side_p, _kind_full_name(str(ic.get("kind", "tank"))), int(ic.get("count", 1))])
			var header := "%s 战区格 (%d,%d)" % [WorldGrid.sector_name(sector_id), gx_h + 1, gy_h + 1]
			tooltip_text = header + ("\n" + " · ".join(parts) if not parts.is_empty() else "\n该格暂无建筑/单位") + "\n点击我方格可快速选兵分流"
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if not bool(sec.get("explored", false)):
		return
	var inner := Rect2(Vector2(6, 6), Vector2(maxf(40.0, size.x - 12.0), maxf(40.0, size.y - 12.0)))
	if not inner.has_point(mb.position):
		return
	var gx := clampi(int(floor(((mb.position.x - inner.position.x) / inner.size.x) * float(WorldState.GRID_COLS))), 0, WorldState.GRID_COLS - 1)
	var gy := clampi(int(floor(((mb.position.y - inner.position.y) / inner.size.y) * float(WorldState.GRID_ROWS))), 0, WorldState.GRID_ROWS - 1)
	selected_cell = Vector2i(gx, gy)
	var hit_kind := ""
	for ic: Dictionary in sec.get("macro_icons", []):
		if int(ic.get("gx", -1)) == gx and int(ic.get("gy", -1)) == gy and str(ic.get("side", "")) == "ally":
			hit_kind = str(ic.get("kind", "tank"))
			break
	ally_cell_clicked.emit(gx, gy, hit_kind)
	queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color("#040c16"))
	if state.is_empty():
		draw_rect(rect, Color("#1e3a5f"), false, 1.5)
		return

	var sec: Dictionary = state.get("sectors", {}).get(sector_id, {})
	var explored := bool(sec.get("explored", false))
	var inner := Rect2(Vector2(4, 4), Vector2(maxf(20.0, size.x - 8.0), maxf(20.0, size.y - 8.0)))
	var font := ThemeDB.fallback_font

	if not explored:
		draw_rect(inner, Color("#02060c"))
		draw_rect(rect, Color("#1e3a5f"), false, 1.5)
		var txt := "? 纯黑幕未知战区 · 需派兵或卫星扫描"
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, rect.get_center() + Vector2(-tw * 0.5, 4.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#4b6a8a"))
		return

	var tex: Texture2D = null
	if _world_canvas != null:
		if _world_canvas.has_method("preview_texture_for_sector"):
			tex = _world_canvas.preview_texture_for_sector(sector_id)
		elif _world_canvas._preview_textures.has(sector_id):
			tex = _world_canvas._preview_textures[sector_id]
	if tex != null:
		draw_texture_rect(tex, inner, false)
	else:
		draw_rect(inner, Color("#2c4a5e"))
	# 柔和四边内羽化暗角渐变，让战区实景自然融入全息战情仪边框
	for edge_i in 6:
		var ea := 0.28 * pow(1.0 - float(edge_i) / 6.0, 1.8)
		var inset := float(edge_i) * 3.0
		var r_edge := inner.grow(-inset)
		if r_edge.size.x > 8.0 and r_edge.size.y > 8.0:
			draw_rect(r_edge, Color(0.015, 0.045, 0.095, ea), false, 3.2)
	draw_rect(inner, Color(0.02, 0.05, 0.10, 0.18))

	# 4×3 清晰战术格线
	var cw := inner.size.x / float(WorldState.GRID_COLS)
	var ch := inner.size.y / float(WorldState.GRID_ROWS)
	for i in range(1, WorldState.GRID_COLS):
		var lx := inner.position.x + float(i) * cw
		draw_line(Vector2(lx, inner.position.y), Vector2(lx, inner.end.y), Color(0.75, 0.90, 1.0, 0.24), 1.0)
	for j in range(1, WorldState.GRID_ROWS):
		var ly := inner.position.y + float(j) * ch
		draw_line(Vector2(inner.position.x, ly), Vector2(inner.end.x, ly), Color(0.75, 0.90, 1.0, 0.24), 1.0)

	# 选中格子高亮框（提示可直接分流此格单位！）
	if selected_cell.x >= 0 and selected_cell.y >= 0:
		var srect := Rect2(
			Vector2(inner.position.x + float(selected_cell.x) * cw + 2.0, inner.position.y + float(selected_cell.y) * ch + 2.0),
			Vector2(cw - 4.0, ch - 4.0)
		)
		draw_rect(srect, Color(1.0, 0.88, 0.28, 0.20))
		draw_rect(srect, Color("#fde047"), false, 2.0)

	# 绘制该战区全部双方正版红警 Cameo 单位/建筑小图标
	var is_sov := str(state.get("country", "")) == WorldGrid.FACTION_SOVIET
	var seen: Dictionary = {}
	for ic: Dictionary in sec.get("macro_icons", []):
		var gx := clampi(int(ic.get("gx", 1)), 0, WorldState.GRID_COLS - 1)
		var gy := clampi(int(ic.get("gy", 1)), 0, WorldState.GRID_ROWS - 1)
		var ck := "%d:%d" % [gx, gy]
		var slot := int(seen.get(ck, 0))
		seen[ck] = slot + 1
		var center := Vector2(inner.position.x + (float(gx) + 0.5) * cw, inner.position.y + (float(gy) + 0.5) * ch)
		if slot == 1: center += Vector2(14.0, -10.0)
		elif slot >= 2: center += Vector2(-14.0, 10.0)

		var is_ally := str(ic.get("side", "ally")) == "ally"
		var kind := str(ic.get("kind", "tank"))
		var cnt := int(ic.get("count", 1))
		var is_mass := bool(ic.get("massing", false))
		var col := _kind_color(kind, is_ally)

		var irect := Rect2(center - Vector2(16.0, 12.5), Vector2(32.0, 25.0))
		if is_mass:
			draw_arc(center, 20.0, 0.0, TAU, 20, Color("#ef4444"), 2.0, true)
		var ctex: Texture2D = null
		if _world_canvas != null:
			var cid: String = _world_canvas._icon_cameo_id(kind, is_ally, is_sov)
			ctex = _world_canvas.cameo_for(cid)
		draw_rect(irect.grow(1.5), Color(0.03, 0.07, 0.13, 0.94))
		if ctex != null:
			draw_texture_rect(ctex, irect, false)
		else:
			draw_rect(irect, Color("#0a233d") if is_ally else Color("#3f0a0e"))
		draw_rect(irect, col, false, 1.8)

		var tag_s := _kind_label(kind)
		var btxt := "%s%d" % [tag_s, mini(99, cnt)] if (cnt > 1 or kind in ["tank", "infantry", "harvester", "refinery"]) else tag_s
		var bw := maxf(16.0, font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 5.0)
		var b := Rect2(Vector2(irect.end.x - bw + 2.0, irect.position.y - 5.0), Vector2(bw, 11.5))
		draw_rect(b, Color("#040b15"))
		draw_rect(b, col, false, 1.0)
		draw_string(font, b.position + Vector2(2.5, 9.0), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col if is_ally else Color("#fecaca"))

	draw_rect(rect, Color("#38bdf8"), false, 1.8)
