extends Control
## Retail igm_GadgetFlashStage character 20, milliseconds per frame and alpha bytes.
const ALPHA := [0,16,33,50,67,84,101,118,136,153,170,187,204,221,238,255,238,221,204,187,170,153,136,118,101,84,67,50,33,16,0]
const SELECTED := preload("res://assets/ra3/ui/build/selected.png")
const FLASH := preload("res://assets/ra3/ui/build/flash.png")
const GRID := preload("res://assets/ra3/ui/build/grid.png")
var started_ms := 0

static func pulse(elapsed_ms: int) -> float:
	return float(ALPHA[(maxi(0, elapsed_ms) / 33) % ALPHA.size()]) / 255.0

static func ground(ok: bool, elapsed_ms: int) -> Color:
	# Adapt the HUD pulse to the perimeter. Keep the retail grid at constant opacity.
	return Color(Color.GREEN if ok else Color.RED, 0.35 + 0.65 * pulse(elapsed_ms))

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	draw_texture_rect(SELECTED, Rect2(Vector2.ZERO, size), false)
	var alpha := pulse(Time.get_ticks_msec() - started_ms)
	var cap := minf(23.0, minf(size.x, size.y) * 0.4)
	var xs := [0.0, cap, size.x - cap, size.x]
	var ys := [0.0, cap, size.y - cap, size.y]
	for y in 3:
		for x in 3:
			if x == 1 and y == 1: continue
			var dst := Rect2(xs[x], ys[y], xs[x+1]-xs[x], ys[y+1]-ys[y])
			draw_texture_rect_region(FLASH, dst, Rect2(x*23, y*23, 23, 23), Color(1,1,1,alpha))
