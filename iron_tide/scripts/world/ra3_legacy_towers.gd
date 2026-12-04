extends RefCounted
const ROOT := "res://assets/ra3/legacy_fleet/"
const TABLE = preload("res://assets/ra3/legacy_fleet/defenses.json")
var meshes := {}
const FRONT := {"YAGGUN": Vector3(28.13,27,-0.08), "YAREFN": Vector3(21.91,32.07,0.10)}

func sync(stage, rec: Dictionary, b: Building, offset: Vector2, bias: float, outline: Color) -> void:
	var id := b.building_id
	if not rec.tur_quad.visible or not TABLE.data.has(id):
		if rec.has("tower"): rec.tower.hide()
		return
	var info: Dictionary = TABLE.data[id]
	var sc: float = 1.10 / stage.world_px_per_3d
	if not rec.has("tower"):
		for key in info.parts:
			var path := ROOT + id + "_" + str(key) + ".bin"
			if not meshes.has(path):
				if not FileAccess.file_exists(path): return
				var raw := FileAccess.get_file_as_bytes(path).decompress_dynamic(67108864,FileAccess.COMPRESSION_GZIP)
				var mesh := HeroVehicle3DModel.mesh_from_vertices(raw)
				if mesh.get_surface_count()==0: return
				meshes[path]=mesh
		var tower := Node3D.new()
		rec.root.add_child(tower)
		rec.tower = tower
		rec.tower_parts = {}
		rec.tower_outline = {}
		var mat := HeroVehicle3DModel._make_vehicle_material({},b._col)
		stage._bind_object_lighting(mat,sc)
		mat.set_shader_parameter("emissive_boost",0.0)
		for key in info.parts:
			var part := MeshInstance3D.new()
			part.mesh = meshes[ROOT + id + "_" + str(key) + ".bin"]
			part.material_override = mat
			tower.add_child(part)
			rec.tower_parts[key] = part
		var box: AABB = rec.tower_parts.base.get_aabb()
		var pt: Array = info.tip
		rec.tower_tip = Vector3(pt[0],pt[1],pt[2]) if pt.size()==3 else FRONT.get(id,Vector3(box.end.x,box.get_center().y,box.get_center().z))
	var parts: Dictionary = rec.tower_parts
	var tur: BuildingTurretArt = b._turret_art
	var axes: Basis = stage._camera_3d.global_basis
	var tower: Node3D = rec.tower
	tower.show()
	# 底座仍为随镜头转动的 SHP。转轴落在原贴图锚点，方向单独取战场方位。
	tower.position = (axes.x * offset.x - axes.y * offset.y) * sc + axes.z * (bias + 0.28)
	tower.basis = Basis(Vector3.UP,Iso.ANGLE-tur.angle).scaled(Vector3.ONE*sc)
	parts.base.material_override.set_shader_parameter("house_color",b._col)
	if parts.has("alternate"):
		parts.alternate.visible = tur.spin_pose != 0
		parts.base.visible = not parts.alternate.visible
	if parts.has("barrel"):
		parts.barrel.position.x = -float(tur.recoil.get("travel",0)) * tur.recoil_pose() / maxf(1,float(tur.recoil.get("steps",1)))
	rec.tur_quad.hide()
	rec.tur_mat.next_pass = null
	stage._apply_model_outline(rec.tower_outline,parts.values(),outline)

func socket(rec: Dictionary) -> Transform3D:
	var part: Node3D = rec.tower_parts.get("barrel",rec.tower_parts.base)
	if rec.tower_parts.has("alternate") and rec.tower_parts.alternate.visible:
		return rec.tower_parts.alternate.global_transform * Transform3D(Basis.IDENTITY,Vector3(28.13,26.43,-0.08))
	return part.global_transform * Transform3D(Basis.IDENTITY,rec.tower_tip)
