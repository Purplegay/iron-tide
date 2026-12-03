extends Node3D

func _ready() -> void:
	var camera := Camera3D.new()
	camera.position.z = 5
	add_child(camera)
	var parts := []
	var quad := QuadMesh.new()
	for i in 640:
		var part := MeshInstance3D.new()
		part.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/ra3_unit_billboard_3d.gdshader")
		part.material_override = mat
		part.position = Vector3((i % 32 - 16) * 0.15, (floori(i / 32.0) - 10) * 0.15, 0)
		add_child(part)
		parts.append(part)
	for frame in 4:
		await RenderingServer.frame_post_draw
	print("BILLBOARD_CAPACITY parts=640")
	const Status = preload("res://scripts/world/ra3_stage_status.gd")
	for start in range(0, 640, 64):
		var batch := parts.slice(start, start + 64)
		var rec := {"flash_left": 0.1}
		Status.sync(rec, self, batch)
		await RenderingServer.frame_post_draw
		for mesh in batch:
			if mesh.material_override.shader == Status.BILLBOARD or mesh.material_override.get_shader_parameter(&"stage_status") != Vector4(0, 0, 0, 4):
				push_error("Billboard effect missing")
				get_tree().quit(1)
				return
		rec.erase("flash_left")
		Status.sync(rec, self, batch)
		await RenderingServer.frame_post_draw
		for mesh in batch:
			if mesh.material_override.shader != Status.BILLBOARD:
				push_error("Billboard shader not restored")
				get_tree().quit(1)
				return
	print("BILLBOARD_RECOVERY batches=10 restored=640")
	get_tree().quit()

