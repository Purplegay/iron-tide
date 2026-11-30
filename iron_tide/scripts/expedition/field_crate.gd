extends StaticBody2D
## Yuri's Revenge ground crate, CRATE.TEM frame 0 with the ISOTEM.PAL palette.
const ART := preload("res://assets/maps/yr/field_crate.png")
const CrateVolume = preload("res://scripts/world/crate_volume.gd")
const ACCENT := Color("#8cdfff")
var missions
var objective: Dictionary
var pulse := 0.0
var hovered := false
var _shape: CollisionShape2D

func setup(owner_missions, mission: Dictionary) -> void:
	missions = owner_missions
	objective = mission
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	collision_mask = 0
	var circle := CircleShape2D.new()
	circle.radius = CrateVolume.SOLID_RADIUS
	_shape = CollisionShape2D.new()
	_shape.shape = circle
	add_child(_shape)
	_sync_body_state()

func _sync_body_state() -> void:
	if missions == null or objective.is_empty():
		return
	var world = missions.world
	if objective.done or objective.failed:
		_set_solid(false)
		return
	var carrying: bool = objective.phase == "carry"
	var holder = missions.box_holder(objective.id) if carrying else null
	if holder != null:
		_set_solid(false)
		position = holder.position
		z_index = DepthLayers.WORLD_HUD
	else:
		position = objective.cargo
		_set_solid(true)
		if world != null and is_instance_valid(world) and world.position_visible_to("ally", position):
			z_index = DepthLayers.entity_z(position, world.map_size)
		else:
			z_index = DepthLayers.ORDER_PREVIEW

func _set_solid(active: bool) -> void:
	collision_layer = 4 if active else 0
	if _shape != null:
		_shape.disabled = not active

func _physics_process(_delta: float) -> void:
	if not missions.world.paused and not missions.world.ended and objective.phase == "open":
		missions.try_pick_box(objective)
	_sync_body_state()

func _process(delta: float) -> void:
	if objective.done or objective.failed:
		_set_solid(false)
		hide()
		queue_free()
		return
	if not missions.world.paused:
		pulse = fposmod(pulse + BattleClock.control_delta(delta), CrateVolume.PULSE_PERIOD)
	_sync_body_state()
	if objective.phase == "open" and missions.world != null and is_instance_valid(missions.world):
		hovered = missions.world.get_global_mouse_position().distance_squared_to(position) <= pow(CrateVolume.PICKUP_RADIUS + 10.0, 2)
	else:
		hovered = false
	queue_redraw()

func _draw() -> void:
	if objective.done or objective.failed:
		return
	var carrying: bool = objective.phase == "carry"
	var holder = missions.box_holder(objective.id) if carrying else null
	var canvas := get_global_transform_with_canvas()
	var anchor := canvas * Vector2.ZERO
	var zoom_scale := maxf(0.55, canvas.x.length())
	var label_top_y := anchor.y
	if holder == null:
		CrateVolume.draw_ground_crate(self, ACCENT, pulse, hovered, true)
		label_top_y = anchor.y - (ART.get_size().y - 10.0) * CrateVolume.WORLD_SCALE * zoom_scale - 6.0
	else:
		Iso.begin(self)
		var size := ART.get_size() * 0.85
		var lift := Vector2(0.0, -34.0)
		var rect := Rect2(lift - Vector2(size.x * 0.5, size.y), size)
		draw_texture_rect(ART, rect, false)
		var frame := rect.grow(2.0)
		var tint := ACCENT.lerp(Color.WHITE, 0.5 + 0.5 * cos(TAU * pulse / CrateVolume.PULSE_PERIOD))
		tint.a = 0.68 + 0.32 * cos(TAU * pulse / CrateVolume.PULSE_PERIOD)
		draw_rect(frame.grow(1.0), Color("#10232c"), false, 2.2)
		draw_rect(frame, tint, false, 1.5)
		label_top_y = anchor.y - (34.0 + size.y) * zoom_scale - 6.0
	var title: String = ("%s · 携带黑匣子" % holder.display_name) if holder != null else "黑匣子 · 拾取"
	var width := ThemeDB.fallback_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_set_transform_matrix(canvas.affine_inverse())
	draw_rect(Rect2(Vector2(anchor.x - width * 0.5 - 5.0, label_top_y - 20.0), Vector2(width + 10.0, 20.0)), Color("182728ed"))
	draw_string(ThemeDB.fallback_font, Vector2(anchor.x - 125.0, label_top_y - 5.0), title, HORIZONTAL_ALIGNMENT_CENTER, 250, 14, UiKit.COL_SIDE_MISSION)
