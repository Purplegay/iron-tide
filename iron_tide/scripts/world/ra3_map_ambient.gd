extends RefCounted

const Steam := preload("res://scripts/buildings/ra3_building_ambient.gd")

static func xz(meta: Dictionary, obj: Dictionary) -> Vector2:
	return Vector2(obj.x - meta.play_tiles_x * 5.0, meta.play_tiles_z * 5.0 - obj.y) * float(meta.scale_3d_per_sage)

static func populate(stage) -> void:
	var decals := SurfaceTool.new()
	decals.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	var springs := 0
	for obj in stage.retail_scene.get("objects", []):
		var point := xz(stage.meta,obj)
		if obj.name == "Scorch" and not stage._decal_scorch_mats.is_empty():
			_scorch(stage,decals,point,-float(obj.angle),count)
			count += 1
		elif obj.name == "HotSpringsFX":
			var height: float = stage.get_height_at(point.x,point.y) + obj.z * stage.meta.scale_3d_per_sage
			var source := Vector3(point.x,height,point.y)
			_spring(stage._root_3d,source,false)
			_spring(stage._root_3d,source,true)
			springs += 1
	if count > 0:
		var ground := MeshInstance3D.new()
		ground.name = "MapScorch"
		ground.mesh = decals.commit()
		ground.material_override = stage._decal_scorch_mats[0]
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage._root_3d.add_child(ground)
	stage._root_3d.set_meta("map_scorch",count)
	stage._root_3d.set_meta("map_springs",springs)

static func _scorch(stage, surface: SurfaceTool, point: Vector2, yaw: float, index: int) -> void:
	# Scorch markers do not identify an atlas cell. Use the project's neutral variants.
	var cells: PackedInt32Array = stage.SCORCH_NEUTRAL_CELLS
	var tile := cells[index % cells.size()]
	var base := Vector2(tile % 4, floori(tile / 4.0))
	for vertex in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
		var offset: Vector2 = (vertex - Vector2(0.5,0.5)) * 9.2
		var pos := point + offset.rotated(yaw)
		surface.set_normal(Vector3.UP)
		surface.set_uv((base + Vector2(0.03,0.03) + vertex * 0.94) * 0.25)
		surface.add_vertex(Vector3(pos.x,stage.get_height_at(pos.x,pos.y)+0.11,pos.y))

static func _spring(root: Node3D, origin: Vector3, mist: bool) -> void:
	var p := CPUParticles3D.new()
	p.name = "HotSpringsMist" if mist else "HotSpringsSteam"
	p.mesh = Steam._mesh("steam")
	p.position = origin
	p.lifetime = 5.0
	p.lifetime_randomness = 1.0/3.0
	p.amount = 38
	p.preprocess = 2.0
	p.gravity = Vector3.ZERO
	p.direction = Vector3.UP
	p.spread = 45.0 if mist else 26.5
	p.initial_velocity_min = 0.0 if mist else 1.5
	p.initial_velocity_max = 0.42 if mist else 1.68
	p.scale_amount_min = 1.5 if mist else 0.2
	p.scale_amount_max = 5.0 if mist else 0.8
	p.anim_offset_max = 1.0
	p.anim_speed_min = 4.16
	p.anim_speed_max = 4.16
	if mist:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = 5.0
		p.emission_ring_inner_radius = 0.0
		p.emission_ring_height = 0.01
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0,0.19 if mist else 0.09,1.0])
	fade.colors = PackedColorArray([Color(0.91,0.95,1,0),Color(0.91,0.95,1,0.2 if mist else 1.0),Color(1,1,1,0)])
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p)
