extends RefCounted

# 仅给 RA3 舞台使用，采样原有海军状态，不修改单位或可见性。
const SHIPS := ["DEST","AEGIS","CARRIER","LCRF","SUB","HYD","DRED","SAPC","BSUB","YHVR","CDEST","VLAD","CRUISE","TUG"]
const TRANSPORT := ["LCRF","YHVR","SAPC"]
var foam: ArrayMesh

func _foam() -> ArrayMesh:
	if foam != null:
		return foam
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1,1]:
		for i in 12:
			for offset: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var t := (i + offset.x) / 12.0
				var z := 0.16 + t * 0.43 + offset.y * (0.04 + 0.1 * t) + sin(t * 24.0) * 0.012
				surface.set_color(Color(0.76,0.96,1, (1.0-t) * (0.68 if offset.y > 0 else 0.15)))
				surface.add_vertex(Vector3(-0.22 - t * 1.24,0,z * side))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(mat)
	foam = surface.commit()
	return foam

func _wake(rec: Dictionary, u: Unit, enabled: bool, span: float) -> void:
	var data: Dictionary = rec.ordinary
	if not enabled:
		if data.has("foam"): data.foam.hide()
		return
	if not data.has("foam"):
		var trail := MeshInstance3D.new()
		trail.mesh = _foam()
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rec.vehicle.add_child(trail)
		data.foam = trail
	data.foam.show()
	data.foam.scale = Vector3(span * (1.0 + 0.06 * sin(u._anim * 6.0)), 1, span)
	data.foam.position.y = 0.84

func sync(stage, rec: Dictionary, u: Unit) -> void:
	var d: Dictionary = rec.ordinary
	var parts: Dictionary = d.parts
	var id := u.unit_id
	var bounds: AABB = parts.body.get_aabb()
	var surface: Vector3 = stage.world_2d_to_3d(stage.actor_visual_position(u), true)
	var afloat: bool = surface.y <= stage.water_y_3d + 0.001
	var depth := NavalContact.dive_fraction(u) if u._is_underwater_type else 0.0
	var draft := minf(4.0, bounds.size.y * (0.29 if id in ["SUB","BSUB"] else 0.13))
	match id:
		"DEST":
			parts.vacant.visible = u._ra2.get("key","") == "DESTWO"
			parts.body.visible = not parts.vacant.visible
		"DRED":
			var racks: Array = u.special.get("missile_racks",[])
			parts.left.visible = racks.is_empty() or float(racks[0]) <= 0
			parts.right.visible = racks.size() < 2 or float(racks[1]) <= 0
	if afloat and not stage._unit_is_elevated(u):
		var sink := maxf(NavalContact.DIVE_DEPTH_PIXELS, bounds.end.y - draft + 1.0) * depth
		d.hull.position.y = -draft - sink
	else:
		d.hull.position.y = 0
	_wake(rec, u, afloat and depth < 0.4 and u._moving(), bounds.size.x)
