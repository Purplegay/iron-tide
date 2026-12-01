extends Node
## 用系统字体构建全局主题，保证中文在 Godot 默认字体缺失 CJK 字形时仍可正常显示。

const FONT_CANDIDATES := [
	"Microsoft YaHei UI", "Microsoft YaHei", "微软雅黑",
	"SimHei", "黑体", "SimSun",
	"Noto Sans CJK SC", "Noto Sans SC", "Source Han Sans SC",
	"PingFang SC", "Hiragino Sans GB",
	"Malgun Gothic", "sans-serif"
]

func _ready() -> void:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(FONT_CANDIDATES)
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	theme.default_font = font
	theme.default_font_size = 14
	var root := get_tree().root
	root.theme = theme
	# 常用控件字号
	theme.set_font_size("font_size", "Button", 14)
	theme.set_font_size("font_size", "Label", 14)
	theme.set_font_size("font_size", "LineEdit", 14)
	theme.set_font_size("font_size", "SpinBox", 14)
	theme.set_font_size("font_size", "OptionButton", 14)
	theme.set_font_size("font_size", "CheckBox", 14)
	theme.set_font_size("font_size", "TabContainer", 14)
	_apply_slim_scrollbars(theme)

static func _make_empty_icon() -> ImageTexture:
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)

static func _make_scrollbar_grabber(color: Color, vertical: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(3)
	if vertical:
		sb.content_margin_left = 3
		sb.content_margin_right = 3
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
	else:
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
	return sb

static func _make_scrollbar_track(vertical: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.14, 0.36)
	sb.set_corner_radius_all(3)
	if vertical:
		sb.content_margin_left = 3
		sb.content_margin_right = 3
	else:
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
	return sb

static func _apply_slim_scrollbars(theme: Theme) -> void:
	# 军工极细 6px 滚动条：隐去粗灰底槽与上下箭头，悬停高亮战术青
	var empty_icon := _make_empty_icon()
	for bar_type: String in ["VScrollBar", "HScrollBar"]:
		var vertical := bar_type == "VScrollBar"
		var track := _make_scrollbar_track(vertical)
		theme.set_stylebox("scroll", bar_type, track)
		theme.set_stylebox("scroll_focus", bar_type, track)
		theme.set_stylebox("grabber", bar_type, _make_scrollbar_grabber(Color(0.24, 0.62, 0.86, 0.56), vertical))
		theme.set_stylebox("grabber_highlight", bar_type, _make_scrollbar_grabber(Color(0.32, 0.78, 1.0, 0.88), vertical))
		theme.set_stylebox("grabber_pressed", bar_type, _make_scrollbar_grabber(Color(0.55, 0.90, 1.0, 0.98), vertical))
		for icon_name: String in ["increment", "increment_highlight", "increment_pressed", "decrement", "decrement_highlight", "decrement_pressed"]:
			theme.set_icon(icon_name, bar_type, empty_icon)
