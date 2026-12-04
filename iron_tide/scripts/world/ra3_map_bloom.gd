extends RefCounted

# Independent viewports keep the HUD out of the scene color pyramid.
# Uprising 62bbb0 supplies TextureSizeHigh/Medium/Low to PostFX_Bloom.
static func pass_size(size: Vector2i, width: int) -> Vector2i:
	return Vector2i(width, maxi(2, int(float(width * size.y) / maxi(1,size.x))))

static func setup(layer: CanvasLayer, view: SubViewport, grade: ShaderMaterial, effects: Array) -> void:
	var intensity := 0.0
	for effect in effects:
		if effect.name == "Bloom": intensity = float(effect.parameters.Intensity)
	if intensity <= 0.0: return
	var high := _pass(layer,view,view.get_texture(),256,0)
	var medium := _pass(layer,view,high,64,1)
	var low := _pass(layer,view,medium,16,1)
	low = _blur(layer,view,low,16)
	medium = _blur(layer,view,_pass(layer,view,medium,64,2,low),64)
	high = _blur(layer,view,_pass(layer,view,high,256,2,medium),256)
	grade.set_shader_parameter("bloom_tex",high)
	grade.set_shader_parameter("bloom_intensity",intensity)

static func _blur(layer: CanvasLayer, view: SubViewport, source: Texture2D, width: int) -> Texture2D:
	return _pass(layer,view,_pass(layer,view,source,width,3),width,4)

static func _pass(layer: CanvasLayer, view: SubViewport, source: Texture2D, width: int, kind: int, lower: Texture2D = null) -> Texture2D:
	var target := SubViewport.new()
	target.disable_3d = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	layer.add_child(target)
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.texture = source
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ra3_bloom.gdshader")
	mat.set_shader_parameter("pass_kind",kind)
	if lower != null: mat.set_shader_parameter("lower",lower)
	rect.material = mat
	target.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var resize := func(): target.size = pass_size(view.size, width)
	view.size_changed.connect(resize)
	resize.call()
	return target.get_texture()
