extends RefCounted
## 仅由 RA3 舞台持有，不创建英雄视口或特效。
const ConstructionTransition = preload("res://scripts/world/construction_transition.gd")
# Local centers of the forward faces in the baked meshes. Paired heads share
# their midpoint. Use authored anchors first, then the visible variant here.
const TIPS := {
	"APOC": {"turret": Vector3(33.88,15.11,0.38)},
	"HTK": {"turret": Vector3(16.93,21.97,0.07)},
	"LTNK": {"turret": Vector3(32.49,23.84,0.12)},
	"ROBO": {"turret": Vector3(22.79,14.73,2.73)},
	"SCHD": {"turret": Vector3(32.50,47.11,0.18)},
	"YTNK": {"turret": Vector3(21.31,23.52,0.24), "turret_alt": Vector3(21.93,23.46,2.96)},
	"TELE": {"turret": Vector3(24.63,26.98,0.29)},
	"DISK": {"turret": Vector3(36.84,12.84,0.50)},
	"SMIN": {"turret": Vector3(21.91,32.18,0.10)},
}
const ORIGINAL_TIPS = preload("res://assets/ra3/legacy_fleet/original_tips.json")
const IFV_HEADS := {"FV_tur":"turret", "FV_tur1":"turret1", "FV_tur2":"turret2", "FV_tur3":"turret3"}
const ROOT := "res://assets/ra3/legacy_fleet/"
const ROSTER = preload("res://assets/ra3/legacy_fleet/roster.json")
var naval := preload("res://scripts/world/ra3_legacy_naval.gd").new()
var materials := {}
var baked := {}

func _asset(id: String) -> Dictionary:
	if not ROSTER.data.has(id): return {}
	if not baked.has(id):
		var meshes := {}
		for part: String in ROSTER.data[id]:
			var path := ROOT + id + "_" + part + ".bin"
			if not FileAccess.file_exists(path):
				return {}
			var raw := FileAccess.get_file_as_bytes(path).decompress_dynamic(67108864, FileAccess.COMPRESSION_GZIP)
			meshes[part] = HeroVehicle3DModel.mesh_from_vertices(raw)
		baked[id] = {"meshes": meshes, "manifest": {"turret_pivot": [0,0,0], "frame_size": [108,108], "camera_size": 100}}
	return baked[id]

func sync(stage, rec: Dictionary, u: Unit) -> bool:
	if rec.get("not_ordinary", false):
		return false
	if not ROSTER.data.has(u.unit_id):
		rec.not_ordinary = true
		return false
	if not u.special.is_empty() and (u.special.get("hero_skin", false) or u.special.get("convoy_projected_skin", false)):
		return false
	if u.powered_unit.offline or u._ra2.get("key","") == "SCHPDEPL":
		return false
	if (not u.special.is_empty() or not Ra3Mirage.CloakVisual._active_ids.is_empty()) and Ra3Mirage.CloakVisual.opacity(u) < 0.999:
		return false
	if (u.unit_id == "MGTK" or not u.special.is_empty()) and (not ConstructionTransition.repack_visual(u).is_empty() or not AlliedAbilities.disguise_visual(u).is_empty()):
		return false
	var id := "SCHD" if u.unit_id == "SCHP" and u._ra2.get("key","") == "SCHD" else u.unit_id
	if id == "HARV" and u.harvest_state == "unloading": id = "HORV"
	if not rec.has("ordinary") or rec.ordinary.id != id:
		var key := id.to_lower()
		var asset := _asset(id)
		if asset.is_empty():
			return false
		for mesh: Mesh in asset.meshes.values():
			if mesh.get_surface_count() == 0:
				return false
		if asset.meshes.is_empty():
			return false
		stage._clear_vehicle(rec)
		var body := Node3D.new()
		rec.root.add_child(body)
		var hull := Node3D.new()
		body.add_child(hull)
		var pivot := Node3D.new()
		hull.add_child(pivot)
		var man: Dictionary = asset.manifest
		var xyz: Array = man.turret_pivot
		pivot.position = Vector3(xyz[0], xyz[1], xyz[2])
		var nodes := {}
		rec.vehicle = body
		rec.vehicle_parts = []
		for name: String in asset.meshes:
			var part := MeshInstance3D.new()
			part.mesh = asset.meshes[name]
			if str(name).begins_with("turret"):
				pivot.add_child(part)
				if not man.get("turret_local", false):
					part.position = -pivot.position
			else:
				hull.add_child(part)
			nodes[name] = part
			rec.vehicle_parts.append([part, part])
		rec.ordinary = {"id": id, "key": key, "hull": hull, "pivot": pivot, "parts": nodes, "manifest": man,
			"scale": float(man.frame_size[1]) / float(man.camera_size) / stage.world_px_per_3d}
		rec.erase("outline_color")
	var data: Dictionary = rec.ordinary
	if data.get("color") != u._col:
		var token := str(data.key) + u._col.to_html()
		if not materials.has(token):
			var mat := HeroVehicle3DModel._make_vehicle_material(data.manifest, u._col)
			mat.set_shader_parameter("stage_aircraft", u.is_air)
			mat.set_shader_parameter("emissive_boost", 0.0)
			stage._bind_object_lighting(mat, data.scale)
			materials[token] = mat
		for part in data.parts.values():
			part.material_override = materials[token]
		data.color = u._col
	var parts: Dictionary = data.parts
	if parts.has("body_alt"):
		var pose := 0
		if u.logistics.air_lift > 0.1:
			pose = u._siege_rotor.phase(u._ra2) if u._siege_rotor != null else posmod(int(u._anim * float(u._ra2.get("fps",20.0))),2)
		parts.body_alt.visible = pose != 0
		parts.body.visible = pose == 0
	if parts.has("turret_alt"):
		parts.turret_alt.visible = int(u.special.get("barrel_phase",0)) % 2 == 1
		parts.turret.visible = not parts.turret_alt.visible
	match u.unit_id:
		"V3":
			var is_vac: bool = u._ra2.get("key","") == "V3WO"
			if parts.vacant.visible != is_vac: parts.vacant.visible = is_vac
			if parts.body.visible == is_vac: parts.body.visible = not is_vac
		"FV":
			var active: String = IFV_HEADS.get(u._ra2_tur.get("key","FV_tur"),"turret")
			for head in IFV_HEADS.values():
				var want_vis: bool = (head == active)
				if parts[head].visible != want_vis: parts[head].visible = want_vis
	if rec.quad.visible: rec.quad.hide()
	if rec.tur_quad.visible: rec.tur_quad.hide()
	var facing: float = stage.unit_visual_hull(u)
	if u.uses_missile_pitch():
		facing = Unit.SovietWeapons.DreadFlight.visual_heading(u)
	var turret: float = stage.unit_visual_turret(u)
	if u.unit_id == "FV" and parts.turret2.visible and u.special.get("action","") == "allied_repair":
		var recipient = u.special.get("target")
		if is_instance_valid(recipient):
			var toward: Vector2 = stage.actor_visual_position(recipient) - stage.actor_visual_position(u)
			if not toward.is_zero_approx(): turret = toward.angle()
	var next_py: float = facing - turret
	if data.pivot.rotation.y != next_py:
		data.pivot.rotation.y = next_py
	if id == "DISK":
		# Cancel the aiming pivot's world yaw on the outer ring only.
		# Simulation time freezes with pause and advances at game speed.
		parts.turret.rotation.y = turret + fposmod(u._anim * PI, TAU)
	var marine: bool = u.unit_id in naval.SHIPS
	var is_special_flight: bool = marine or u._is_missile_unit or u.unit_id in ["V3ROCKET","DMISL","CMISL","ASW"]
	var vis_pos: Vector2 = stage.actor_visual_position(u)
	var out_col: Color = stage._actor_outline_color(u)
	var rock_on: bool = u._rock_t > 0.0 and not u.special.is_empty() and u.special.has("parasite") and u._rock_amp > 0.0
	if not is_special_flight and not rock_on and data.get("f_ok", false) and data.f_pos == vis_pos and data.f_fac == facing \
			and data.f_air == u.is_air and (not u.is_air or (rec.get("u_pos_ok", false) and rec.root.position == rec.u_pos3)):
		if rec.get("outline_color", Color.TRANSPARENT) != out_col:
			stage._apply_model_outline(rec, rec.vehicle_parts, out_col)
		return true
	if marine or u._is_missile_unit:
		data.hull.transform = Transform3D.IDENTITY
	var terrain := not u.is_air and (not u.is_naval or u.unit_id in naval.TRANSPORT)
	stage._place_world_model(rec, u, data.hull, rec.vehicle, facing, terrain, data.scale)
	if marine:
		naval.sync(stage, rec, u)
	if u.unit_id in ["V3ROCKET","DMISL","CMISL"]:
		data.hull.rotation.z = Unit.SovietWeapons.DreadFlight.missile_pitch(u) if u.uses_missile_pitch() else 0.0
	if u.is_air or u._is_missile_unit:
		if rec.get("u_pos_ok", false):
			if rec.root.position != rec.u_pos3:
				rec.root.position = rec.u_pos3
		else:
			rec.root.position = stage.world_2d_to_3d(vis_pos, stage._actor_uses_water_surface(u), stage._unit_extra_y(u))
	if u.unit_id in ["ASW","DMISL","V3ROCKET"]:
		_align_departure(stage, rec, u)
	stage._apply_model_outline(rec, rec.vehicle_parts, out_col)
	data.f_ok = not is_special_flight and not rock_on
	data.f_pos = vis_pos
	data.f_fac = facing
	data.f_air = u.is_air
	return true


# 优先使用模型给出的局部挂点；只有独立转动部件才以其顶端作近似。
func socket(rec: Dictionary, _bone: String, _index: int) -> Transform3D:
	var d: Dictionary = rec.ordinary
	if d.id == "DISK":
		# Keep the laser emitter on the aiming pivot, independent of ring spin.
		return d.pivot.global_transform * Transform3D(Basis.IDENTITY, TIPS.DISK.turret)
	if ORIGINAL_TIPS.data.has(d.id):
		var tips: Dictionary = ORIGINAL_TIPS.data[d.id]
		for name in tips:
			var mesh: MeshInstance3D = d.parts[name]
			if not mesh.visible: continue
			var point: Array = tips[name]
			return mesh.global_transform * Transform3D(Basis.IDENTITY,Vector3(point[0],point[1],point[2]))
		return Transform3D.IDENTITY
	for name in ["turret","turret_alt"]:
		var part := d.parts.get(name) as MeshInstance3D
		if part == null or not part.visible: continue
		if TIPS.has(d.id) and TIPS[d.id].has(name):
			return part.global_transform * Transform3D(Basis.IDENTITY,TIPS[d.id][name])
		var box := part.get_aabb()
		return part.global_transform * Transform3D(Basis.IDENTITY,Vector3(box.end.x,box.get_center().y,box.get_center().z))
	return Transform3D.IDENTITY

# Centers in baked model space, measured on the loaded hull before the mesh swap.
const V3_LOADED_CENTER := Vector3(2.23, 23.1, 0)
const DEST_PLANE_CENTER := Vector3(-35.7, 17.9, 0)

func _align_departure(stage, rec: Dictionary, u: Unit) -> void:
	var plane := u.unit_id == "ASW"
	var flight: Dictionary = u.special.get("flight", {})
	var source = u.logistics.carrier_owner if plane else flight.get("source")
	var d: Dictionary = rec.ordinary
	var root: Node3D = rec.root
	if plane:
		if not is_instance_valid(source) or source.unit_id != "DEST": return
		var gap: float = u.global_position.distance_to(source.global_position)
		var blend := smoothstep(0.0, 1.0, maxf(u.logistics.air_lift, gap / 55.0))
		if blend >= 1.0: return
		var parent: Dictionary = stage._unit_proxies.get(source.get_instance_id(), {})
		if not parent.has("ordinary"): return
		var deck: Vector3 = parent.ordinary.parts.body.global_transform * DEST_PLANE_CENTER
		var model: MeshInstance3D = d.parts.body
		var center: Vector3 = model.global_transform * model.get_aabb().get_center()
		root.global_position += (deck - center) * (1.0 - blend)
		return
	if flight.get("phase","") == "rack" and is_instance_valid(source):
		var parent: Dictionary = stage._unit_proxies.get(source.get_instance_id(), {})
		if not parent.has("ordinary"): return
		var parts: Dictionary = parent.ordinary.parts
		var v3 := u.unit_id == "V3ROCKET"
		var slot := int(flight.get("rack_slot",0))
		var part: MeshInstance3D = parts.body if v3 else parts.get("left" if slot==0 else "right")
		if part == null: return
		var seat: Vector3 = part.global_transform * (V3_LOADED_CENTER if v3 else part.get_aabb().get_center())
		var model: MeshInstance3D = d.parts.body
		var midpoint := model.get_aabb().get_center()
		var pitch := deg_to_rad(90.0 * Unit.SovietWeapons.DreadFlight.Native.general("V3RocketPitchInitial" if v3 else "DMislPitchInitial",0))
		var initial := Basis(Vector3.BACK, pitch) * midpoint
		var lift := (75.0 if v3 else Unit.SovietWeapons.DreadFlight.RAIL.z) * Unit.SovietWeapons.DreadFlight.LEPTON
		var desired: Vector3 = seat - rec.vehicle.global_basis * initial + Vector3.UP * (u.logistics.air_lift - lift) / stage.world_px_per_3d
		d.release_offset = desired - root.global_position
		d.release_height = u.logistics.air_lift
	if d.has("release_offset"):
		var weight := 1.0 - smoothstep(0.0, 42.0, u.logistics.air_lift - float(d.release_height))
		if flight.get("phase","") not in ["rack","boost"] or weight <= 0.0:
			d.erase("release_offset")
			d.erase("release_height")
		else:
			root.global_position += d.release_offset * weight
