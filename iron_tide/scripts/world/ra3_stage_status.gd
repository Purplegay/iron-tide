extends RefCounted

# Reuse the simulation-driven presentation clock, including restored and paused games.
# Detailed actors can have hundreds of pieces. Only affected stage proxies
# need status materials. Keep the source materials shared by portraits intact.
const BILLBOARD := preload("res://shaders/ra3_unit_billboard_3d.gdshader")
static var _status_shaders := {}

static func _enable_status(mesh: MeshInstance3D, variants: Dictionary) -> void:
	var mat := mesh.material_override as ShaderMaterial
	if mat == null or mat.shader == null or mesh.has_meta(&"stage_base_material"):
		return
	var source := mat.shader
	if not _status_shaders.has(source):
		if not source.code.contains("#define PASSIVE_STAGE_MESH"):
			return
		var shader := Shader.new()
		shader.code = source.code.replace("#define PASSIVE_STAGE_MESH", "")
		_status_shaders[source] = shader
	# Billboard materials belong to one layer. Animation and outlines keep
	# writing to the same material while the effect is active.
	if source == BILLBOARD:
		mat.shader = _status_shaders[source]
		return
	if not variants.has(mat):
		var variant := mat.duplicate() as ShaderMaterial
		variant.shader = _status_shaders[source]
		variants[mat] = variant
	mesh.set_meta(&"stage_base_material", mat)
	mesh.material_override = variants[mat]

static func active(actor) -> bool:
	return actor != null and (actor.has_meta(&"temporal_visual") or actor.has_meta(&"psi_lift_material"))

static func read(actor) -> Vector4:
	var value := Vector4.ZERO
	if actor == null:
		return value
	if actor.has_meta(&"temporal_visual"):
		var effect: ShaderMaterial = actor.get_meta(&"temporal_visual").effect
		if effect.get_shader_parameter(&"temporal_active"):
			value.x = 1.0 + float(effect.get_shader_parameter(&"temporal_progress"))
			value.y = float(effect.get_shader_parameter(&"temporal_phase"))
		if effect.get_shader_parameter(&"airstrike_high_red"):
			value.w = 1.0
		value.z = float(effect.get_shader_parameter(&"c4_flash"))
	if actor.has_meta(&"psi_lift_material"):
		value.w += 2.0
	return value

static func sync(rec: Dictionary, actor, parts: Array) -> void:
	var value := Vector4(0, 0, 0, 4) if rec.has("flash_left") else read(actor)
	var split: bool = value.x > 0.0 and actor.has_meta(&"time_fracture")
	var previous: Array = rec.get("status_targets", [])
	if value == Vector4.ZERO or previous != parts or rec.get("status_split", false) != split:
		for item in previous:
			var old = item[1] if item is Array else item
			if is_instance_valid(old) and old is MeshInstance3D:
				var mat := old.material_override as ShaderMaterial
				if mat != null and mat.shader != null and mat.shader == _status_shaders.get(BILLBOARD):
					mat.set_shader_parameter(&"stage_status", Vector4.ZERO)
					mat.shader = BILLBOARD
				elif old.has_meta(&"stage_base_material"):
					old.material_override = old.get_meta(&"stage_base_material")
					old.remove_meta(&"stage_base_material")
		for ghost in rec.get("status_ghosts", []):
			if is_instance_valid(ghost):
				ghost.hide()
				ghost.queue_free()
		rec.erase("status_ghosts")
		rec.erase("status_value")
	elif rec.get("status_value") == value:
		if split:
			_sync_ghosts(rec.status_ghosts, value)
		return
	if value == Vector4.ZERO:
		rec.erase("status_targets")
		rec.erase("status_split")
		rec.erase("status_value")
		return
	rec.status_targets = parts
	rec.status_split = split
	rec.status_value = value
	var build: bool = split and not rec.has("status_ghosts")
	if build:
		rec.status_ghosts = []
	var variants := {}
	for item in parts:
		var mesh := (item[1] if item is Array else item) as MeshInstance3D
		if not Ra3World3DStage._is_outlineable_mesh(mesh):
			continue
		_enable_status(mesh, variants)
		var mat := mesh.material_override as ShaderMaterial
		if mat == null or not (mesh.has_meta(&"stage_base_material") or (mat.shader != null and mat.shader == _status_shaders.get(BILLBOARD))):
			continue
		mat.set_shader_parameter(&"stage_status", value)
		if build:
			for side in [-1.0, 1.0]:
				rec.status_ghosts.append(_ghost(mesh, side))
	if split:
		_sync_ghosts(rec.status_ghosts, value)

static func _sync_ghosts(ghosts: Array, value: Vector4) -> void:
	for ghost in ghosts:
		var mat := ghost.material_override as ShaderMaterial
		mat.set_shader_parameter(&"stage_status", value)
		# Animated layers can change frames even while fracture progress is paused.
		if mat.shader == _status_shaders.get(BILLBOARD):
			var live := ghost.get_parent().material_override as ShaderMaterial
			for key in [&"sprite_tex", &"region_uv", &"anchor_x", &"anchor_y", &"forward_bias", &"alpha_scale"]:
				mat.set_shader_parameter(key, live.get_shader_parameter(key))

static func _ghost(source: MeshInstance3D, side: float) -> MeshInstance3D:
	var ghost := MeshInstance3D.new()
	ghost.name = "FractureLeft" if side < 0 else "FractureRight"
	ghost.mesh = source.mesh
	ghost.material_override = source.material_override.duplicate()
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source.add_child(ghost)
	if source.skin != null:
		var rig := source.get_node_or_null(source.skeleton) as Skeleton3D
		if rig != null:
			ghost.skin = source.skin
			ghost.skeleton = ghost.get_path_to(rig)
	ghost.material_override.set_shader_parameter(&"fracture_side", side)
	return ghost
