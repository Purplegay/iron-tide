extends Node2D
## 需真实 GPU。波纹之后的局部复制完全离屏时，后续图层仍须按透明度合成。
const WAVES := [preload("res://shaders/yr_sonic_wave.gdshader"),
	preload("res://scripts/core/yr_magnetic_wave.gdshader")]

class AlphaProbe extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 160, 160), Color.GREEN)
		draw_rect(Rect2(0, 0, 160, 160), Color(1, 0, 0, 0.1))

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("需要 GPU 渲染")
		get_tree().quit(2)
		return
	var background := ColorRect.new()
	background.size = Vector2(320, 180)
	background.color = Color(0.3, 0.5, 0.4)
	add_child(background)
	var source := BackBufferCopy.new()
	source.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(source)
	var wave := ColorRect.new()
	wave.size = Vector2(64, 64)
	var mat := ShaderMaterial.new()
	wave.material = mat
	add_child(wave)
	var clipped := BackBufferCopy.new()
	clipped.copy_mode = BackBufferCopy.COPY_MODE_RECT
	clipped.rect = Rect2(12000, 12000, 100, 100)
	add_child(clipped)
	var probe := AlphaProbe.new()
	probe.position = Vector2(100, 0)
	add_child(probe)
	var failures := 0
	for shader in WAVES:
		mat.shader = shader
		for i in 8:
			wave.visible = i % 2 == 1
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var point := get_viewport().get_screen_transform() * Vector2(180, 80)
			var pixel := image.get_pixelv(Vector2i(point))
			if absf(pixel.r - 0.1) > 0.02 or absf(pixel.g - 0.9) > 0.02:
				failures += 1
				print("异常 ", shader.resource_path, " frame=", i, " pixel=", pixel)
	print("wave_alpha_gpu frames=16 failures=", failures)
	get_tree().quit(1 if failures else 0)
