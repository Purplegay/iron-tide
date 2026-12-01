extends PanelContainer
## 百合子手记悬浮 3D 小模型浮窗：鼠标悬停「百合子手记」按钮时懒加载原版起义时刻 3D 百合子模型并柔和旋转展示。

const Book = preload("res://scripts/units/yuriko_school.gd")
const Psi = preload("res://scripts/units/yuriko.gd")
const YurikoModelScript = preload("res://scripts/units/yuriko_model.gd")

const PANEL_SIZE := Vector2(204, 246)
const FLOAT_GAP := 12.0

var _anchor_ref: WeakRef = null
var _model = null
var _photo: TextureRect = null
var _caption: Label = null
var _active: bool = false
var _tween: Tween = null
var _base_pos: Vector2 = Vector2.ZERO
var _turn_angle: float = -0.32

func setup(anchor_btn: Button) -> void:
	name = "YurikoHoverPreview"
	_anchor_ref = weakref(anchor_btn)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 40
	visible = false
	modulate.a = 0.0
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	set_process(false)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.075, 0.125, 0.94)
	sb.border_color = Color(0.56, 0.44, 0.86, 0.88)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0.02, 0.03, 0.06, 0.65)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)

	# 底部灵能光环托盘装饰层
	var glow := Control.new()
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.draw.connect(_draw_pedestal.bind(glow))
	add_child(glow)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	add_child(vb)

	var header := UiKit.make_label("YURIKO · 3D 档案", 10, Color(0.76, 0.64, 0.96))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(header)

	_photo = TextureRect.new()
	_photo.name = "Yuriko3DViewportTexture"
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_photo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_photo)

	_caption = UiKit.make_label("百合子 · 灵能待机", 12, Color(0.88, 0.92, 0.98))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_caption)

	anchor_btn.mouse_entered.connect(_on_hover_enter)
	anchor_btn.mouse_exited.connect(_on_hover_exit)

func _ensure_model() -> void:
	var skin_idx: int = Book.usable_outfit(int(MetaProgress.yuriko_school.get("skin", 0)))
	if _model == null or not is_instance_valid(_model):
		_model = YurikoModelScript.new()
		_photo.add_child(_model)
		_model.size = Vector2i(384, 384)
		_photo.texture = _model.get_texture()
	_model.set_skin(skin_idx)
	if is_instance_valid(_model.body):
		_model.body.rotation.y = _turn_angle
	_model.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_frame_model()
	var skin_name := "百合子"
	if skin_idx >= 0 and skin_idx < Psi.SKINS.size():
		skin_name = str(Psi.SKINS[skin_idx])
	_caption.text = "百合子 · %s" % skin_name

func _frame_model() -> void:
	if _model == null or not is_instance_valid(_model) or _model.rig == null:
		return
	var rig: Skeleton3D = _model.rig
	if rig.get_bone_count() <= 0:
		return
	var bounds := AABB(rig.to_global(rig.get_bone_global_pose(0).origin), Vector3.ZERO)
	for bone in range(1, rig.get_bone_count()):
		bounds = bounds.expand(rig.to_global(rig.get_bone_global_pose(bone).origin))
	var center := bounds.get_center()
	var camera: Camera3D = _model.get_camera_3d()
	if camera == null:
		return
	camera.position = center + Vector3(0.0, 2.5, 62.0)
	camera.look_at(center)
	var up := camera.global_basis.y.abs()
	var safe_size := maxf(bounds.size.x, up.dot(bounds.size)) + 7.5
	camera.size = maxf(37.0, safe_size)

func _sync_position() -> void:
	if _anchor_ref == null:
		return
	var btn: Button = _anchor_ref.get_ref()
	if btn == null or not is_instance_valid(btn):
		return
	var host := get_parent() as Control
	var host_size := host.size if host != null and host.size.x > 0.0 else get_viewport_rect().size
	var r := btn.get_global_rect()
	var px := r.position.x + (r.size.x - PANEL_SIZE.x) * 0.5
	var py := r.position.y - PANEL_SIZE.y - FLOAT_GAP
	px = clampf(px, 16.0, maxf(16.0, host_size.x - PANEL_SIZE.x - 16.0))
	if py < 78.0:
		py = r.end.y + FLOAT_GAP
	_base_pos = Vector2(px, py)

func _on_hover_enter() -> void:
	if _anchor_ref == null:
		return
	var btn: Button = _anchor_ref.get_ref()
	if btn == null or not is_instance_valid(btn) or btn.disabled:
		return
	_ensure_model()
	_sync_position()
	_active = true
	visible = true
	set_process(true)
	if _tween != null and is_instance_valid(_tween):
		_tween.kill()
	position = _base_pos + Vector2(0.0, 10.0)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", _base_pos, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _on_hover_exit() -> void:
	_active = false
	if _tween != null and is_instance_valid(_tween):
		_tween.kill()
	if not visible:
		return
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "position", _base_pos + Vector2(0.0, 8.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(func():
		if not _active:
			visible = false
			set_process(false)
			if _model != null and is_instance_valid(_model):
				_model.render_target_update_mode = SubViewport.UPDATE_DISABLED)

func _process(dt: float) -> void:
	if not _active or _model == null or not is_instance_valid(_model):
		return
	_turn_angle = fmod(_turn_angle + dt * 0.65, TAU)
	if is_instance_valid(_model.body):
		_model.body.rotation.y = _turn_angle
	_model.pose("SELECTED", dt, false, true)
	_frame_model()
	if _model.hover_fx != null and is_instance_valid(_model.hover_fx):
		var col: Color = Psi.COLORS[clampi(_model.outfit, 0, Psi.COLORS.size() - 1)]
		_model.hover_fx.advance(dt, col, true)

func _draw_pedestal(ctrl: Control) -> void:
	var s := ctrl.size
	var cx := s.x * 0.5
	var cy := s.y - 46.0
	# 柔和灵能全息底座双椭圆
	ctrl.draw_set_transform(Vector2(cx, cy), 0.0, Vector2(1.0, 0.34))
	ctrl.draw_circle(Vector2.ZERO, 64.0, Color(0.58, 0.42, 0.96, 0.10))
	ctrl.draw_arc(Vector2.ZERO, 62.0, 0.0, TAU, 48, Color(0.68, 0.56, 1.0, 0.32), 1.4, true)
	ctrl.draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 36, Color(0.52, 0.86, 1.0, 0.25), 1.0, true)
	ctrl.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
