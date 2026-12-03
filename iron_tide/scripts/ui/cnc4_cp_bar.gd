class_name Cnc4CpBar
extends Control
## C&C4 GDI 人口（指挥点 CP）双段进度条：
## 实心段 = 在场部队已占人口，斜纹/亮段 = 生产队列在训预占，刻度线按 10 点分隔。

const COL_BG := Color(0.03, 0.07, 0.12, 0.92)
const COL_BORDER := Color(0.28, 0.68, 0.92, 0.85)
const COL_BORDER_WARN := Color(0.98, 0.76, 0.24, 0.95)
const COL_BORDER_FULL := Color(0.98, 0.34, 0.28, 0.98)
const COL_LIVING := Color(0.24, 0.78, 1.0, 0.95)
const COL_LIVING_WARN := Color(0.96, 0.74, 0.22, 0.95)
const COL_LIVING_FULL := Color(0.96, 0.32, 0.26, 0.95)
const COL_QUEUED := Color(0.98, 0.86, 0.42, 0.88)
const COL_TICK := Color(0.02, 0.05, 0.09, 0.62)

var living: int = 0
var queued: int = 0
var limit: int = 90

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_meta("ra3_skip", true)

func set_usage(p_living: int, p_queued: int, p_limit: int) -> void:
	var nl := maxi(0, p_living)
	var nq := maxi(0, p_queued)
	var ncap := maxi(1, p_limit)
	if living == nl and queued == nq and limit == ncap:
		return
	living = nl
	queued = nq
	limit = ncap
	queue_redraw()

static func status_color(used: int, cap: int) -> Color:
	if cap <= 0:
		return COL_LIVING
	if used >= cap:
		return Color("#ff6b5e")
	if float(used) / float(cap) >= 0.80:
		return Color("#ffd35a")
	return Color("#9ce6ff")

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 4.0 or h <= 2.0:
		return
	var total := living + queued
	var ratio := float(total) / float(maxi(1, limit))
	var full := total >= limit
	var warn := not full and ratio >= 0.80

	draw_rect(Rect2(0.0, 0.0, w, h), COL_BG)
	var inner_w := w - 2.0
	var inner_h := h - 2.0
	var live_f := clampf(float(living) / float(limit), 0.0, 1.0)
	var tot_f := clampf(float(total) / float(limit), 0.0, 1.0)
	var live_w := roundf(inner_w * live_f)
	var tot_w := roundf(inner_w * tot_f)

	var live_col := COL_LIVING_FULL if full else (COL_LIVING_WARN if warn else COL_LIVING)
	if live_w > 0.0:
		draw_rect(Rect2(1.0, 1.0, live_w, inner_h), live_col)
		# 顶缘微高光，贴合 C&C4 冰蓝全息条观感
		draw_rect(Rect2(1.0, 1.0, live_w, minf(2.0, inner_h * 0.35)), Color(1.0, 1.0, 1.0, 0.24))

	if tot_w > live_w:
		var qx := 1.0 + live_w
		var qw := tot_w - live_w
		draw_rect(Rect2(qx, 1.0, qw, inner_h), COL_QUEUED)
		# 在训预占区叠加细竖纹以和在场部队区分
		var sx := qx + 2.0
		while sx < qx + qw - 1.0:
			draw_rect(Rect2(sx, 1.0, 1.0, inner_h), Color(0.18, 0.12, 0.02, 0.36))
			sx += 4.0

	# 每 10 点画一条刻度线
	if limit >= 20:
		var step := 10
		var v := step
		while v < limit:
			var tx := 1.0 + roundf(inner_w * float(v) / float(limit))
			draw_rect(Rect2(tx, 1.0, 1.0, inner_h), COL_TICK)
			v += step

	var border := COL_BORDER_FULL if full else (COL_BORDER_WARN if warn else COL_BORDER)
	draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), border, false, 1.0)
