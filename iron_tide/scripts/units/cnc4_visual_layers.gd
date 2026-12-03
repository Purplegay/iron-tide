extends RefCounted
## Compose retail secondary skeletons once, before the shared mesh cache is built.

static func construction(folder: String, skin: Dictionary, clips: Dictionary) -> void:
	if not folder.begins_with("res://assets/cnc4/gdi/C4GDI_") or not AssetIO.has_json(folder + "build.json"):
		return
	var layer: Dictionary = AssetIO.load_json(folder + "build.json")
	skin["has_build_layer"] = true
	_append(skin, clips, layer, "BUILD", -1, Transform3D.IDENTITY)

static func kodiak(folder: String, skin: Dictionary, clips: Dictionary) -> void:
	var anchors := {}
	var poses: Array[Transform3D] = []
	for bone: Dictionary in skin.bones:
		var local := Transform3D(Basis(Ra3BoneAnimation.quaternion(bone.rotation)), Ra3BoneAnimation.vector(bone.position))
		anchors[bone.name] = poses.size()
		poses.append(poses[int(bone.parent)] * local if bone.parent >= 0 else local)
	for file in ["main_mount", "air_mount"]:
		var layer: Dictionary = AssetIO.load_json(folder + file + ".json")
		for joint: Dictionary in layer.joints:
			var index := int(anchors.get(joint.hash, anchors.get(joint.name, -1)))
			if index < 0:
				push_error("Missing Kodiak mount " + str(joint.name))
				continue
			_append(skin, clips, layer, str(joint.name).to_upper(), index, poses[index])

static func _append(skin: Dictionary, clips: Dictionary, layer: Dictionary, prefix: String, parent: int, pose: Transform3D) -> void:
	var offset: int = skin.bones.size()
	for src: Dictionary in layer.bones:
		var bone := src.duplicate()
		bone.name = prefix + "_" + str(src.name)
		bone.parent = parent if src.parent < 0 else offset + int(src.parent)
		skin.bones.append(bone)
	for src: Dictionary in layer.meshes:
		var mesh := src.duplicate(true)
		mesh.name = prefix + "." + str(src.name).get_slice(".", 1) + "_" + prefix
		mesh["construction"] = parent < 0
		for i in mesh.bones.size():
			mesh.bones[i] = int(mesh.bones[i]) + offset
		if parent >= 0:
			# The shared Skin binds in hull space, so transform both rest geometry and normals.
			for i in range(0, mesh.vertices.size(), 3):
				var v := pose * Vector3(mesh.vertices[i], mesh.vertices[i+1], mesh.vertices[i+2])
				var n := pose.basis * Vector3(mesh.normals[i], mesh.normals[i+1], mesh.normals[i+2])
				for axis in 3:
					mesh.vertices[i+axis] = v[axis]
					mesh.normals[i+axis] = n[axis]
		skin.meshes.append(mesh)
	for key in layer.clips:
		var clip: Dictionary = layer.clips[key].duplicate(true)
		for channel: Dictionary in clip.channels:
			channel.bone = int(channel.bone) + offset
		clips[key if parent < 0 else prefix + "_" + key] = clip
