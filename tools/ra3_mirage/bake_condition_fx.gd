extends SceneTree
# Run from the project after extracting W3DMesh:FXDOGSTUN and Texture:FXIONLIGHTNING01.
const OUT := "res://assets/ra3/t1_soviet/"
func texture(path: String) -> ImageTexture:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://../refs/" + path))
	assert(img != null)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _init() -> void:
	var raw := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../refs/ra3-stun-fx/converted/meshes/W3DMesh_FXDOGSTUN.json"))
	var doc: Dictionary = JSON.parse_string(raw)
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	for v in doc.attributes.p0: verts.append(Vector3(v[0],v[2],-v[1]))
	for t in doc.attributes.t0: uv.append(Vector2(t[0],t[1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(doc.indices)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = texture("ra3-stun-fx/converted/textures/Texture_FXStunBeam01.png")
	mesh.surface_set_material(0,mat)
	var result := ResourceSaver.save(mesh,OUT+"FXDogStun.res",ResourceSaver.FLAG_COMPRESS)
	assert(result == OK)
	result = ResourceSaver.save(texture("ra3-condition-fx/converted/textures/Texture_FXIonLightning01.png"),OUT+"FXIonLightning01.res",ResourceSaver.FLAG_COMPRESS)
	assert(result == OK)
	print("RA3_CONDITION_MEDIA_OK ",verts.size())
	quit()

