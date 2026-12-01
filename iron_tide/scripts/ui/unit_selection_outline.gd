extends Node2D
## Selection and attack-target silhouettes under the actual art.
## SDK defines SELECTED separately from HOVER_SELECT/HOVER_ATTACK. Color/width
## below are the Godot adaptation, not recovered SAGE rendering constants.
const OUTLINE_SHADER = preload("res://shaders/selection_outline.gdshader")
const COLOR := Color(0.55, 1.0, 0.64, 0.95)
const ATTACK_COLOR := Color(1.0, 0.22, 0.12, 1.0)
const ATTACK_META := &"attack_target_outline"
const FRIEND_COLOR := Color.WHITE
const OWN_COLOR := Color(1.0, 0.85, 0.1, 1.0)
const FRIEND_META := &"friendly_outline"
const SCREEN_WIDTH := 1.5
const MISSILE_IDS := {"V3ROCKET": true, "DMISL": true, "CMISL": true}
var recording := false
var used := 0
var width := SCREEN_WIDTH
var color := COLOR
var layers: Array[Layer] = []
static var _active_actor: CanvasItem = null
static var _active_outline = null
static var _active_outline_ids: Dictionary = {}
static var _iso_pose_angle := NAN
static var _iso_pose_k := NAN
static var _iso_pose := Transform2D()

class Layer extends Node2D:
	var texture: Texture2D
	var shader_mat: ShaderMaterial
	var inv_tex_size := Vector2.ZERO
	var destination := Rect2()
	var last_dest := Rect2()
	var last_source := Rect2()
	var last_border := 0.0
	var last_alpha := 0.0
	var last_color := Color.TRANSPARENT
	func _draw() -> void:
		if texture != null: draw_texture_rect(texture, destination, false)

static func eligible(actor) -> bool:
	if not (actor is Unit or actor is Building) or actor._dead or actor.hp<=0.0 or not actor.is_visible_in_tree(): return false
	if actor is Unit and (actor.embarked_in != null or MISSILE_IDS.has(actor.unit_id)): return false
	return actor.has_meta(ATTACK_META) or actor.has_meta(FRIEND_META) or (actor is Unit and actor.selected)

static func clear(actor) -> void:
	var id: int = actor.get_instance_id()
	var cached = _active_outline_ids.get(id)
	_active_outline_ids.erase(id)
	if is_same(_active_actor, actor):
		_active_actor = null
		_active_outline = null
	if actor is Unit and actor._ra3_model!=null:actor._ra3_model.release_body_mask()
	var outline = cached if cached is Node and is_instance_valid(cached) else actor.get_node_or_null("SelectionOutline")
	if outline != null and (outline.visible or outline.recording):
		outline.recording = false
		outline.visible = false
		# Release animated SHP pages/viewport textures when deselected or destroyed.
		for child in outline.layers:
			if child.visible or child.texture != null:
				child.texture = null
				child.shader_mat.set_shader_parameter(&"silhouette_texture", null)
				child.visible = false

static func begin(actor) -> void:
	var is_unit := actor is Unit
	if (not is_unit and not actor is Building) or actor._dead or actor.hp <= 0.0 or not actor.is_visible_in_tree():
		clear(actor)
		return
	if is_unit and (actor.embarked_in != null or MISSILE_IDS.has(actor.unit_id)):
		clear(actor)
		return
	var has_attack: bool = actor.has_meta(ATTACK_META)
	var has_friend: bool = not has_attack and actor.has_meta(FRIEND_META)
	if not has_attack and not has_friend and not (is_unit and actor.selected):
		clear(actor)
		return
	var id: int = actor.get_instance_id()
	var outline = _active_outline_ids.get(id)
	if outline == null or not is_instance_valid(outline):
		outline = actor.get_node_or_null("SelectionOutline")
		if outline == null:
			outline = load("res://scripts/ui/unit_selection_outline.gd").new()
			outline.name = "SelectionOutline"
			outline.show_behind_parent = true
			actor.add_child(outline)
		_active_outline_ids[id] = outline
	if not outline.visible: outline.visible = true
	outline.recording = true; outline.used = 0
	if has_attack:
		outline.color = ATTACK_COLOR
	elif has_friend:
		outline.color = OWN_COLOR if actor.side == "ally" else FRIEND_COLOR
	else:
		outline.color = COLOR
	var pose: Transform2D
	if is_unit:
		pose = actor.body_draw_transform()
	else:
		var ang := Iso.eff_angle()
		if ang != _iso_pose_angle or Iso.K != _iso_pose_k:
			_iso_pose_angle = ang; _iso_pose_k = Iso.K
			_iso_pose = Transform2D(ang, Iso.up(), 0.0, Vector2.ZERO)
		pose = _iso_pose
	if outline.transform != pose: outline.transform = pose
	var transform: Transform2D = actor.get_global_transform_with_canvas() * pose
	outline.width = SCREEN_WIDTH / maxf(0.1, transform.x.length())
	_active_actor = actor
	_active_outline = outline

static func capture(actor: CanvasItem, texture: Texture2D, destination: Rect2, source: Rect2, alpha := 1.0) -> void:
	if not is_same(_active_actor, actor): return
	var outline = _active_outline
	if outline == null or not is_instance_valid(outline) or not outline.recording or texture == null or alpha <= 0.01 or source.size.x <= 0.0 or source.size.y <= 0.0 or destination.size.x <= 0.0 or destination.size.y <= 0.0: return
	var layer: Layer
	var used_idx: int = outline.used
	if used_idx == outline.layers.size():
		layer = Layer.new()
		var shader := ShaderMaterial.new(); shader.shader = OUTLINE_SHADER
		shader.set_shader_parameter(&"outline_color", COLOR)
		layer.material = shader
		layer.shader_mat = shader
		outline.add_child(layer)
		outline.layers.append(layer)
	else:
		layer = outline.layers[used_idx]
	outline.used = used_idx + 1
	if not layer.visible: layer.visible = true
	var col: Color = outline.color
	var w: float = outline.width
	var same_tex := is_same(layer.texture, texture)
	if same_tex and layer.last_dest == destination and layer.last_source == source and layer.last_border == w and layer.last_alpha == alpha and layer.last_color == col:
		return
	var mat := layer.shader_mat
	if layer.last_color != col:
		mat.set_shader_parameter(&"outline_color", col)
		layer.last_color = col
	var expanded := destination.grow(w)
	if not same_tex or layer.last_source != source:
		if not same_tex:
			var size := texture.get_size()
			layer.inv_tex_size = Vector2(1.0 / size.x, 1.0 / size.y)
			mat.set_shader_parameter(&"silhouette_texture", texture)
			mat.set_shader_parameter(&"texel_size", layer.inv_tex_size)
		var inv := layer.inv_tex_size
		mat.set_shader_parameter(&"source_region", Vector4(source.position.x * inv.x, source.position.y * inv.y, source.size.x * inv.x, source.size.y * inv.y))
	if layer.last_border != w:
		mat.set_shader_parameter(&"border", w)
	if layer.last_border != w or layer.destination.size != expanded.size:
		mat.set_shader_parameter(&"logical_size", destination.size)
	if layer.last_alpha != alpha:
		mat.set_shader_parameter(&"opacity", clampf(alpha, 0.0, 1.0))
	if not same_tex or layer.destination != expanded: layer.queue_redraw()
	layer.texture = texture
	layer.destination = expanded
	layer.last_dest = destination
	layer.last_source = source
	layer.last_border = w
	layer.last_alpha = alpha

static func end(actor) -> void:
	var matched := is_same(_active_actor, actor)
	var outline
	if matched:
		outline = _active_outline
		_active_actor = null
		_active_outline = null
	else:
		var id: int = actor.get_instance_id()
		var cached = _active_outline_ids.get(id)
		outline = cached if cached is Node and is_instance_valid(cached) else actor.get_node_or_null("SelectionOutline")
		if outline == null or not is_instance_valid(outline):
			_active_outline_ids.erase(id)
			return
	if not is_instance_valid(outline):
		_active_outline_ids.erase(actor.get_instance_id())
		return
	outline.recording = false
	var count: int = outline.layers.size()
	var used_cnt: int = outline.used
	if used_cnt < count:
		for i in range(used_cnt, count):
			var layer: Layer = outline.layers[i]
			if layer.visible or layer.texture != null:
				layer.visible = false; layer.texture = null
				layer.shader_mat.set_shader_parameter(&"silhouette_texture", null)
	var should_show: bool = used_cnt > 0 and (matched or eligible(actor))
	if outline.visible != should_show: outline.visible = should_show
	if not should_show:
		_active_outline_ids.erase(actor.get_instance_id())
