extends RefCounted
## Shared screen-space geometry for the cooldown circles and the adjacent rank badge.
const RADIUS := 6.0
const MULTI_RADIUS := 4.5
const MULTI_PITCH := 14.0

static func center(canvas: Node2D, position: Vector2, bar_right: float, bar_y: float, zoom: float) -> Vector2:
	return canvas.get_global_transform_with_canvas() * canvas.to_local(position) \
		+ Vector2(bar_right * zoom + RADIUS + 4.0, bar_y * zoom)

static func columns(count: int) -> int:
	return 3 if count >= 5 else 2

# Right edge of the first row, including the ring face. Zero mounts uses the single-ring slot.
static func right_edge(ring_center: Vector2, mounts := 0) -> Vector2:
	if mounts <= 0:
		return ring_center + Vector2(ceili(RADIUS + 2.5), 0.0)
	var last_column := mini(mounts, columns(mounts)) - 1
	return ring_center + Vector2(last_column * MULTI_PITCH + ceili(MULTI_RADIUS + 2.5), 0.0)
