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
var _last_iso_gen: int = -1
static var _active_actor: CanvasItem = null
static var _active_outline = null
static var _active_layers: Array[Layer] = []
static var _active_used: int = 0
static var _active_color: Color = COLOR
static var _active_width: float = SCREEN_WIDTH
static var _empty_layers: Array[Layer] = []
static var _active_outline_ids: Dictionary = {}
static var _iso_pose_angle := NAN
static var _iso_pose_k := NAN
static var _iso_pose := Transform2D()
static var _iso_pose_gen: int = 0
static var _frame_id := -1
static var _frame_w_vp: Viewport = null
static var _frame_w_world: Node = null
static var _frame_w_zoom := Vector2.INF
static var _frame_w_cx := Vector2.INF
static var _frame_w_cy := Vector2.INF
static var _frame_w_pose := Transform2D()
static var _frame_w_val := 0.0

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
	var is_u := actor is Unit
	var is_b := not is_u and actor is Building
	var id: int = (actor._cached_instance_id if (is_u or is_b) and actor._cached_instance_id != 0 else actor.get_instance_id())
	var cached = actor._selection_outline if (is_u or is_b) else _active_outline_ids.get(id)
	_active_outline_ids.erase(id)
	if is_same(_active_actor, actor):
		_active_actor = null
		_active_outline = null
		_active_layers = _empty_layers
		_active_used = 0
	if is_u and actor._ra3_model != null: actor._ra3_model.release_body_mask()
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
	var has_attack: bool = actor.has_meta(ATTACK_META)
	var has_friend: bool = not has_attack and actor.has_meta(FRIEND_META)
	begin_known(actor, has_attack, has_friend)

static func begin_known(actor, has_attack: bool, has_friend: bool) -> void:
	var is_unit := actor is Unit
	var is_bldg := not is_unit and actor is Building
	if (not is_unit and not is_bldg) or actor._dead or actor.hp <= 0.0 or not actor.is_visible_in_tree():
		clear(actor)
		return
	if is_unit:
		var u_chk: Unit = actor
		if u_chk.embarked_in != null or u_chk._is_missile_unit:
			clear(actor)
			return
		if not has_attack and not has_friend and not u_chk.selected:
			clear(actor)
			return
	elif not has_attack and not has_friend:
		clear(actor)
		return
	var outline = actor._selection_outline
	if outline == null or not is_instance_valid(outline):
		var id: int = actor._cached_instance_id if actor._cached_instance_id != 0 else actor.get_instance_id()
		outline = _active_outline_ids.get(id)
		if outline == null or not is_instance_valid(outline):
			outline = actor.get_node_or_null("SelectionOutline")
			if outline == null:
				outline = load("res://scripts/ui/unit_selection_outline.gd").new()
				outline.name = "SelectionOutline"
				outline.show_behind_parent = true
				actor.add_child(outline)
			_active_outline_ids[id] = outline
		actor._selection_outline = outline
	if not outline.visible: outline.visible = true
	outline.recording = true; outline.used = 0
	var col: Color
	if has_attack:
		col = ATTACK_COLOR
	elif has_friend:
		col = OWN_COLOR if actor._is_ally else FRIEND_COLOR
	else:
		col = COLOR
	if outline.color != col: outline.color = col
	var cf := Engine.get_process_frames()
	if cf != _frame_id:
		_frame_id = cf
		var ang := Iso.eff_angle()
		if ang != _iso_pose_angle or Iso.K != _iso_pose_k:
			_iso_pose_angle = ang; _iso_pose_k = Iso.K
			_iso_pose = Transform2D(ang, Iso.up(), 0.0, Vector2.ZERO)
			_iso_pose_gen += 1
		_frame_w_vp = null
		_frame_w_world = null
	var is_iso: bool = not is_unit or (actor as Unit)._rock_t <= 0.0
	var pose: Transform2D
	if is_iso:
		pose = _iso_pose
		if outline._last_iso_gen != _iso_pose_gen:
			if outline.transform != pose: outline.transform = pose
			outline._last_iso_gen = _iso_pose_gen
	else:
		pose = actor.body_draw_transform()
		outline._last_iso_gen = -1
		if outline.transform != pose: outline.transform = pose
	var w_val: float
	if is_iso and actor.rotation == 0.0 and actor.scale == Vector2.ONE:
		var actor_world: Node = (actor as Unit)._combat_world if is_unit else (actor as Building).battle
		var w_cam: Camera2D = (actor_world as Battle).camera if actor_world is Battle else null
		if actor_world != null and is_same(actor_world, _frame_w_world) and w_cam != null and w_cam.zoom == _frame_w_zoom:
			w_val = _frame_w_val
		else:
			var vp: Viewport = actor.get_viewport()
			var ct: Transform2D = vp.get_canvas_transform()
			if not is_same(vp, _frame_w_vp) or ct.x != _frame_w_cx or ct.y != _frame_w_cy or _frame_w_pose != _iso_pose:
				_frame_w_vp = vp
				_frame_w_cx = ct.x
				_frame_w_cy = ct.y
				_frame_w_pose = _iso_pose
				_frame_w_val = SCREEN_WIDTH / maxf(0.1, (ct * _iso_pose).x.length())
			if actor_world != null and w_cam != null:
				_frame_w_world = actor_world
				_frame_w_zoom = w_cam.zoom
			w_val = _frame_w_val
	else:
		var transform: Transform2D = actor.get_global_transform_with_canvas() * pose
		w_val = SCREEN_WIDTH / maxf(0.1, transform.x.length())
	if outline.width != w_val: outline.width = w_val
	_active_actor = actor
	_active_outline = outline
	_active_layers = outline.layers
	_active_used = 0
	_active_color = col
	_active_width = w_val

static func capture_active(texture: Texture2D, destination: Rect2, source: Rect2, alpha := 1.0) -> void:
	if _active_outline == null or texture == null or alpha <= 0.01 or source.size.x <= 0.0 or source.size.y <= 0.0 or destination.size.x <= 0.0 or destination.size.y <= 0.0: return
	var layer: Layer
	var used_idx := _active_used
	if used_idx == _active_layers.size():
		layer = Layer.new()
		var shader := ShaderMaterial.new(); shader.shader = OUTLINE_SHADER
		shader.set_shader_parameter(&"outline_color", COLOR)
		layer.material = shader
		layer.shader_mat = shader
		_active_outline.add_child(layer)
		_active_layers.append(layer)
	else:
		layer = _active_layers[used_idx]
	_active_used = used_idx + 1
	if not layer.visible: layer.visible = true
	var col := _active_color
	var w := _active_width
	var same_tex := is_same(layer.texture, texture)
	if same_tex and layer.last_dest == destination and layer.last_source == source and layer.last_border == w and layer.last_alpha == alpha and layer.last_color == col:
		return
	var mat := layer.shader_mat
	if layer.last_color != col:
		mat.set_shader_parameter(&"outline_color", col)
		layer.last_color = col
	var expanded := destination.grow(w)
	if not same_tex or layer.last_source != source:
		var size := texture.get_size()
		var new_inv := Vector2(1.0 / maxf(1.0, size.x), 1.0 / maxf(1.0, size.y))
		if not same_tex:
			mat.set_shader_parameter(&"silhouette_texture", texture)
		if not same_tex or layer.inv_tex_size != new_inv:
			layer.inv_tex_size = new_inv
			mat.set_shader_parameter(&"texel_size", new_inv)
		mat.set_shader_parameter(&"source_region", Vector4(source.position.x * new_inv.x, source.position.y * new_inv.y, source.size.x * new_inv.x, source.size.y * new_inv.y))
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

static func capture(actor: CanvasItem, texture: Texture2D, destination: Rect2, source: Rect2, alpha := 1.0) -> void:
	if not is_same(_active_actor, actor): return
	var outline = _active_outline
	if outline == null or not is_instance_valid(outline) or not outline.recording: return
	capture_active(texture, destination, source, alpha)

static func end(actor) -> void:
	var matched := is_same(_active_actor, actor)
	var outline
	var used_cnt: int
	var layers_ref: Array[Layer]
	if matched:
		outline = _active_outline
		used_cnt = _active_used
		layers_ref = _active_layers
		_active_actor = null
		_active_outline = null
		_active_layers = _empty_layers
		_active_used = 0
		if outline == null: return
		outline.used = used_cnt
	else:
		var is_ub := actor is Unit or actor is Building
		var id: int = actor._cached_instance_id if is_ub and actor._cached_instance_id != 0 else actor.get_instance_id()
		var cached = actor._selection_outline if is_ub else _active_outline_ids.get(id)
		outline = cached if cached is Node and is_instance_valid(cached) else actor.get_node_or_null("SelectionOutline")
		if outline == null or not is_instance_valid(outline):
			_active_outline_ids.erase(id)
			return
		used_cnt = outline.used
		layers_ref = outline.layers
	outline.recording = false
	var count: int = layers_ref.size()
	if used_cnt < count:
		for i in range(used_cnt, count):
			var layer: Layer = layers_ref[i]
			if layer.visible or layer.texture != null:
				layer.visible = false; layer.texture = null
				layer.shader_mat.set_shader_parameter(&"silhouette_texture", null)
	var should_show: bool = used_cnt > 0 and (matched or eligible(actor))
	if outline.visible != should_show: outline.visible = should_show
	if not should_show:
		var is_ub2 := actor is Unit or actor is Building
		_active_outline_ids.erase(actor._cached_instance_id if is_ub2 and actor._cached_instance_id != 0 else actor.get_instance_id())
