extends RefCounted
## One atlas quad at the actor's depth, updated by the existing visible-health pass.
const ATLAS := preload("res://assets/ra3/yuriko/unit_shield_atlas.png")
static var additive: CanvasItemMaterial

# The combat getter initializes HP. Rendering must only read existing state.
static func has_extra_pool(actor) -> bool:
	if float(actor.special.get("cnc4_temp_shield", 0.0)) > 0.0:
		return true
	var maximum := float(actor.data.get("cnc4_shield_max", 0.0))
	return maximum > 0.0 and float(actor.special.get("cnc4_ab", {}).get("shield_hp", maximum)) > 0.0

static func sync(unit, amount: float) -> void:
	var sprite: Sprite2D = unit.shield_sprite
	var building := unit is Building
	var native_shell: bool = not building and unit.yuriko_model != null and unit.special.has("psi_shield")
	var model = unit._cnc4_model if building else unit._ra3_model
	if model != null:
		var dome = model.shield_mesh_node if building else (model._cnc4_shield_mesh if "_cnc4_shield_mesh" in model else null)
		native_shell = native_shell or (is_instance_valid(dome) and dome.visible)
	var active: bool = not native_shell and not unit._dead and not unit.special.has("hero_wreck") and (amount > 0 or unit.special.has("rescue_shield"))
	if not active:
		if sprite != null: sprite.hide()
		return
	if sprite == null:
		if additive == null:
			additive = CanvasItemMaterial.new()
			additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		sprite = Sprite2D.new()
		sprite.texture = ATLAS
		sprite.hframes = 8
		sprite.vframes = 4
		sprite.material = additive
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		unit.add_child(sprite)
		unit.shield_sprite = sprite
	var bounds: Rect2 = Rect2() if building else unit._body_bounds
	if building:
		var top := absf(unit.hp_bar_rect().position.y)
		var width := maxf(unit.radius * 2.3, unit.foundation_half().length() * 2.0 * Building.FP_ART_SCALE)
		bounds = Rect2(-width * 0.5, -top, width, top + width * 0.28)
	if not bounds.has_area():
		var extent := Vector2.ONE * float(unit.radius)
		var center := Iso.dir(unit.art_center() - unit.global_position)
		bounds = Rect2(center - extent, extent * 2)
	var shell_size := bounds.size * 1.2 + Vector2(8,8)
	# The baked 160px tile has 114px of visible shell across its diameter.
	var basis := Transform2D(Iso.eff_angle(), Iso.up(), 0, Vector2.ZERO)
	sprite.transform = basis.translated_local(bounds.get_center()).scaled_local(shell_size / 114.0)
	sprite.frame = int(Time.get_ticks_msec() * 0.012) % 32
	sprite.show()
