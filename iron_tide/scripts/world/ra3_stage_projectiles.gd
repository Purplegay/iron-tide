extends RefCounted
## Native 3D projectile renderer for Ra3World3DStage.
## Replaces the placeholder yellow SphereMesh with real 3D EA C&C4 meshes
## (FXGDICANNON / GDIROCKETMEDIUM / FXSONICPROJECTILE / FXTracerGDI) and
## shares the stage with depth-tested legacy attacks.

const Legacy = preload("res://scripts/world/legacy_attack_3d.gd")
var legacy := Legacy.new()
const Support = preload("res://scripts/world/ra3_support_models.gd")
const SCALE_RATIO := 1.5
const CANNON_FX := ["trooper_cannon", "commando_cannon", "rail_rifle", "heavy_cannon", "guardian_cannon", "artillery_cannon"]
const ROCKET_FX := ["orca_rocket", "missile_turret", "crawler_rocket", "commando_rocket"]
const SONIC_FX := ["sonic_blast", "sonic_heavy"]

var _nodes: Dictionary = {}        # projectile instance_id -> {root: Node3D, kind: String, prev_pos: Vector3}
var _tracer_mesh: ArrayMesh = null
var _orb_mesh: ArrayMesh = null
var _fallback_mesh: SphereMesh = null
var _mat_cache: Dictionary = {}    # key -> Material

func clear() -> void:
	legacy.clear()
	for rec in _nodes.values():
		var root: Node3D = rec.get("root")
		if is_instance_valid(root):
			root.queue_free()
	_nodes.clear()

static func is_feedback_handled(pr: Node) -> bool:
	if not (pr is Projectile):
		return false
	if pr.splinters.has("mirv_count") or pr.splinters.has("mirv_child"): return false
	if pr.splinters.has("ra3_sov_fx"):
		return bool(pr.splinters.ra3_sov_fx.get("invisible_proj", false))
	if pr.ra2_inviso or pr.is_sonic or pr.splinters.has("ra3_hit_delay") or pr.splinters.has("soviet_round") or pr.splinters.has("kirov_crash"):
		return true
	if not str(pr.cnc4_fx).is_empty():
		return false
	if pr.splinters.has("ra3_expansion"):
		var mode := str(pr.splinters.get("ra3_expansion", ""))
		if mode in ["riot", "gun", "crash"]:
			return true
		if pr.get_node_or_null("NativeFlightFx") != null or pr.get_node_or_null("NativeFx") != null:
			return true
		return false
	return false

func sync(stage) -> void:
	legacy.sync(stage)
	var battle = stage.battle
	var proot = battle.projectiles_root if is_instance_valid(battle) else null
	var alive: Dictionary = {}
	if proot != null:
		for pr in proot.get_children():
			if not is_instance_valid(pr) or not (pr is Node2D) or pr.is_queued_for_deletion() or not pr.visible:
				continue
			if Legacy.owns(pr): continue
			if not battle.position_visible_to("ally", pr.global_position):
				continue
			if is_feedback_handled(pr):
				continue
			var pid: int = pr.get_instance_id()
			alive[pid] = true
			var rec: Dictionary
			if not _nodes.has(pid):
				rec = _spawn_visual(stage, pr)
				if rec.is_empty():
					continue
				_nodes[pid] = rec
			else:
				rec = _nodes[pid]
			_update_visual(stage, pr, rec)
	Support.sync(stage, _nodes, alive)
	Ra3ProtocolNativeFx.sync_stage_3d(stage, _nodes, alive)
	_sync_ra3_torpedoes(stage, alive)
	for pid in _nodes.keys():
		if not alive.has(pid):
			var rec: Dictionary = _nodes[pid]
			var root: Node3D = rec.get("root")
			if is_instance_valid(root):
				root.queue_free()
			_nodes.erase(pid)

func _spawn_visual(stage, pr: Node2D) -> Dictionary:
	var root := Node3D.new()
	root.name = "Proj3D_%d" % pr.get_instance_id()
	stage._root_3d.add_child(root)
	var scale_to_map: float = SCALE_RATIO / maxf(0.01, float(stage.world_px_per_3d))
	var kind := "fallback"
	if pr is Projectile and (pr.splinters.has("mirv_count") or pr.splinters.has("mirv_child")):
		kind = "mini" if pr.splinters.has("mirv_child") else "SUMIRVROCKET_MISSLE"
		var source = pr.shooter()
		Support.mount(root, kind, scale_to_map, stage, source._col if is_instance_valid(source) else Color.WHITE)
	elif pr is Projectile and not str(pr.cnc4_fx).is_empty():
		var fx: String = str(pr.cnc4_fx)
		var elite: bool = bool(pr.splinters.get("cnc4_elite", false))
		if fx == "raider_beam":
			kind = "cnc4_beam_only"
		elif fx in ["condor_bomb", "artillery_shell"]:
			kind = "cnc4_" + fx
			_mount_cnc4_pack(root, fx, fx, elite, Cnc4Projectile3D.calibrated_scale(pr, 0.65) * scale_to_map)
		elif fx in CANNON_FX:
			kind = "cnc4_cannon"
			var sc := Cnc4Projectile3D.CANNON_SCALE_MEDIUM
			if fx in ["trooper_cannon", "commando_cannon", "rail_rifle"]:
				sc = Cnc4Projectile3D.CANNON_SCALE_LIGHT
			elif fx in ["guardian_cannon", "artillery_cannon"]:
				sc = Cnc4Projectile3D.CANNON_SCALE_HEAVY
			_mount_cnc4_pack(root, "cannon_bolt_vet" if elite else "cannon_bolt", "cannon", elite, Cnc4Projectile3D.calibrated_scale(pr, sc) * scale_to_map)
		elif fx in ROCKET_FX:
			kind = "cnc4_rocket"
			var sc_r := Cnc4Projectile3D.ROCKET_SCALE_LIGHT if fx == "commando_rocket" else Cnc4Projectile3D.ROCKET_SCALE
			_mount_cnc4_pack(root, "rocket_medium_vet" if elite else "rocket_medium", "rocket", elite, Cnc4Projectile3D.calibrated_scale(pr, sc_r) * scale_to_map)
		elif fx in SONIC_FX:
			kind = "cnc4_sonic"
			var sc_s := Cnc4Projectile3D.SONIC_SCALE_HEAVY if fx == "sonic_heavy" else Cnc4Projectile3D.SONIC_SCALE_MEDIUM
			_mount_cnc4_pack(root, "sonic_projectile", "sonic", elite, Cnc4Projectile3D.calibrated_scale(pr, sc_s) * scale_to_map)
		elif fx == "mg_gun":
			kind = "cnc4_mg"
			_mount_mg_tracer(root, elite, scale_to_map)
		else:
			_mount_fallback_bolt(root, pr.front_color, scale_to_map)
	elif pr is Projectile and pr.splinters.has("ra3_sov_fx"):
		var rmeta: Dictionary = pr.splinters.ra3_sov_fx
		var pmodel := str(rmeta.get("proj_model", ""))
		var ptracer := str(rmeta.get("tracer", ""))
		if not pmodel.is_empty() and Ra3SovietWeaponFx.mount_3d_projectile(root, pmodel, scale_to_map, rmeta):
			if str(pr.splinters.get("t1_alt", "")) == "R3S_CONS":
				kind = "ra3_molotov"
			elif str(pr.splinters.get("t1_alt", "")) == "R3S_FLAK":
				kind = "ra3_magmine"
			else:
				kind = "ra3_sov_" + pmodel.to_lower()
		elif not ptracer.is_empty():
			kind = "ra3_sov_tracer_" + ptracer
			Ra3SovietWeaponFx.mount_3d_tracer(root, ptracer, scale_to_map, bool(rmeta.get("elite", false)))
		else:
			kind = "ra3_sov_inviso"
	elif pr is Projectile and pr.splinters.has("ra3_expansion"):
		kind = "ra3_expansion"
		_mount_ra3_orb(root, pr, scale_to_map)
	elif pr is Projectile and str(pr.splinters.get("t1_alt", "")) in ["R3S_CONS", "R3S_FLAK"]:
		var alt := str(pr.splinters.get("t1_alt", ""))
		var alt_model := "SUMOLOTOV" if alt == "R3S_CONS" else "SUAntiVehicleInfantry_Mine"
		kind = "ra3_molotov" if alt == "R3S_CONS" else "ra3_magmine"
		var alt_meta := {"proj_scale": 1.35 if alt == "R3S_CONS" else 1.45, "light_color": Color(1.0, 0.50, 0.14) if alt == "R3S_CONS" else Color(0.45, 0.86, 1.0), "light_energy": 1.6 if alt == "R3S_CONS" else 1.3}
		if not Ra3SovietWeaponFx.mount_3d_projectile(root, alt_model, scale_to_map, alt_meta):
			_mount_soviet_t1_alt(root, alt == "R3S_CONS", scale_to_map)
	else:
		var col: Color = pr.front_color if pr is Projectile else Color(1.0, 0.85, 0.35)
		_mount_fallback_bolt(root, col, scale_to_map)
	return {"root": root, "kind": kind, "prev_pos": Vector3.INF}

func _mount_cnc4_pack(root: Node3D, pack_id: String, mode: String, elite: bool, world_scale: float) -> void:
	var pack := Cnc4Projectile3D._load_model(pack_id)
	if pack.is_empty():
		_mount_fallback_bolt(root, Color(0.55, 0.88, 1.0), world_scale)
		return
	var holder := Node3D.new()
	holder.scale = Vector3.ONE * world_scale
	root.add_child(holder)
	var is_cannon := mode == "cannon"
	var is_sonic := mode == "sonic"
	var is_additive_fx := is_cannon or is_sonic
	var pieces: Array = pack.doc.pieces
	var meshes: Array = pack.meshes
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pmat: Dictionary = p.get("material", {})
		var is_fx := is_additive_fx or pmat.has("Texture_0")
		var tex_key := "Texture_0" if pmat.has("Texture_0") else ("DiffuseTexture" if pmat.has("DiffuseTexture") else "")
		var tex_file := str(pmat[tex_key]) if not tex_key.is_empty() else ""
		var mat_key := "%s:%s:%s:%s" % [mode, "1" if elite else "0", "fx" if is_fx else "body", tex_file]
		mi.material_override = _cached_cnc4_material(mat_key, mode, is_fx, elite, tex_file)
		if mode == "rocket":
			mi.position = Cnc4Projectile3D.ROCKET_CENTER_OFFSET
		holder.add_child(mi)
	if mode == "condor_bomb":
		return
	var lamp := OmniLight3D.new()
	lamp.omni_range = (42.0 if not is_additive_fx else 32.0) * world_scale
	if is_sonic:
		lamp.light_color = Color(0.92, 0.38, 1.0) if elite else Color(0.40, 0.82, 1.0)
		lamp.light_energy = 2.0
	elif is_cannon:
		lamp.light_color = Color(0.76, 0.44, 1.0) if elite else Color(0.38, 0.78, 1.0)
		lamp.light_energy = 1.6
	else:
		lamp.light_color = Color(0.72, 0.36, 1.0) if elite else Color(0.45, 0.82, 1.0)
		lamp.light_energy = 2.2
	lamp.position = Vector3(-2.0, 0.0, 0.0) if not is_additive_fx else Vector3.ZERO
	holder.add_child(lamp)

func _cached_cnc4_material(key: String, mode: String, is_fx: bool, elite: bool, tex_file: String) -> Material:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var tex: Texture2D = Cnc4BuildingModel.load_mip_texture(Cnc4Projectile3D.ROOT + tex_file) if not tex_file.is_empty() else null
	var mat: Material
	if is_fx:
		var smat := ShaderMaterial.new()
		smat.shader = Cnc4Projectile3D._get_fx_shader()
		if tex != null:
			smat.set_shader_parameter("albedo_tex", tex)
		if mode == "sonic":
			smat.set_shader_parameter("tint", Color(0.96, 0.42, 1.0, 1.0) if elite else Color(0.72, 0.90, 1.0, 1.0))
		elif mode == "cannon":
			smat.set_shader_parameter("tint", Color(0.88, 0.62, 1.0, 1.0) if elite else Color(0.58, 0.88, 1.0, 1.0))
		else:
			smat.set_shader_parameter("tint", Color(0.88, 0.56, 1.0, 1.0) if elite else Color(0.52, 0.86, 1.0, 1.0))
		mat = smat
	else:
		var std := StandardMaterial3D.new()
		std.cull_mode = BaseMaterial3D.CULL_DISABLED
		if tex != null:
			std.albedo_texture = tex
		std.metallic = 0.45
		std.roughness = 0.35
		std.emission_enabled = true
		std.emission = Color(0.18, 0.32, 0.55)
		std.emission_energy_multiplier = 0.65
		mat = std
	_mat_cache[key] = mat
	return mat

func _mount_mg_tracer(root: Node3D, elite: bool, scale_to_map: float) -> void:
	if _tracer_mesh == null:
		_tracer_mesh = _build_crossed_strip_mesh(16.0, 3.2)
	var key := "mg_tracer:" + ("1" if elite else "0")
	var mat: ShaderMaterial
	if _mat_cache.has(key):
		mat = _mat_cache[key]
	else:
		mat = ShaderMaterial.new()
		mat.shader = Cnc4Projectile3D._get_fx_shader()
		var tex := Cnc4GdiFx._tex("FXTracerGDIAPAmmoHeroic" if elite else "FXTracerGDI")
		if tex == null:
			tex = Cnc4GdiFx._tex("FXGDICannon")
		if tex != null:
			mat.set_shader_parameter("albedo_tex", tex)
		mat.set_shader_parameter("tint", Color(0.95, 0.72, 1.0, 1.0) if elite else Color(1.0, 0.92, 0.62, 1.0))
		_mat_cache[key] = mat
	var mi := MeshInstance3D.new()
	mi.mesh = _tracer_mesh
	mi.material_override = mat
	mi.scale = Vector3.ONE * scale_to_map
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

func _mount_ra3_orb(root: Node3D, pr: Projectile, scale_to_map: float) -> void:
	if _orb_mesh == null:
		_orb_mesh = _build_crossed_orb_mesh(9.0)
	var heroic := bool(pr.splinters.get("heroic", false))
	var key := "ra3_orb:" + ("1" if heroic else "0")
	var mat: ShaderMaterial
	if _mat_cache.has(key):
		mat = _mat_cache[key]
	else:
		mat = ShaderMaterial.new()
		mat.shader = Cnc4Projectile3D._get_fx_shader()
		if Ra3Expansion.shell_texture != null:
			mat.set_shader_parameter("albedo_tex", Ra3Expansion.shell_texture)
		mat.set_shader_parameter("tint", Color(1.0, 0.65, 0.35, 1.0) if heroic else Color(0.45, 0.90, 1.0, 1.0))
		_mat_cache[key] = mat
	var mi := MeshInstance3D.new()
	mi.mesh = _orb_mesh
	mi.material_override = mat
	mi.scale = Vector3.ONE * scale_to_map
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

func _mount_soviet_t1_alt(root: Node3D, is_molotov: bool, scale_to_map: float) -> void:
	if _orb_mesh == null:
		_orb_mesh = _build_crossed_orb_mesh(9.0)
	var key := "ra3_t1_alt:" + ("molotov" if is_molotov else "magmine")
	var mat: ShaderMaterial
	if _mat_cache.has(key):
		mat = _mat_cache[key]
	else:
		mat = ShaderMaterial.new()
		mat.shader = Cnc4Projectile3D._get_fx_shader()
		var tex: Texture2D = Cnc4GdiFx._tex("FXGDICannon")
		if tex == null:
			tex = Ra3Expansion.shell_texture
		if tex != null:
			mat.set_shader_parameter("albedo_tex", tex)
		mat.set_shader_parameter("tint", Color(1.0, 0.56, 0.16, 1.0) if is_molotov else Color(0.45, 0.86, 1.0, 1.0))
		_mat_cache[key] = mat
	var mi := MeshInstance3D.new()
	mi.mesh = _orb_mesh
	mi.material_override = mat
	mi.scale = Vector3.ONE * scale_to_map * (0.72 if is_molotov else 0.58)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 16.0 * scale_to_map
	lamp.light_color = Color(1.0, 0.52, 0.14) if is_molotov else Color(0.35, 0.82, 1.0)
	lamp.light_energy = 1.6 if is_molotov else 1.4
	root.add_child(lamp)

func _mount_fallback_bolt(root: Node3D, color: Color, _scale_to_map: float) -> void:
	if _fallback_mesh == null:
		_fallback_mesh = SphereMesh.new()
		_fallback_mesh.radius = 0.22
		_fallback_mesh.height = 0.44
	var key := "fallback:" + color.to_html(false)
	var mat: StandardMaterial3D
	if _mat_cache.has(key):
		mat = _mat_cache[key]
	else:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		_mat_cache[key] = mat
	var mi := MeshInstance3D.new()
	mi.mesh = _fallback_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

static func _build_crossed_strip_mesh(length: float, half_w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -length * 0.8
	var x1 := length * 0.2
	# Horizontal plane (Y=0, width along Z) + vertical plane (Z=0, width along Y)
	for plane in 2:
		var v0: Vector3
		var v1: Vector3
		var v2: Vector3
		var v3: Vector3
		var nrm: Vector3
		if plane == 0:
			v0 = Vector3(x0, 0.0, -half_w)
			v1 = Vector3(x1, 0.0, -half_w)
			v2 = Vector3(x1, 0.0, half_w)
			v3 = Vector3(x0, 0.0, half_w)
			nrm = Vector3.UP
		else:
			v0 = Vector3(x0, -half_w, 0.0)
			v1 = Vector3(x1, -half_w, 0.0)
			v2 = Vector3(x1, half_w, 0.0)
			v3 = Vector3(x0, half_w, 0.0)
			nrm = Vector3.BACK
		st.set_normal(nrm); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(v0)
		st.set_normal(nrm); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(v1)
		st.set_normal(nrm); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(v2)
		st.set_normal(nrm); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(v0)
		st.set_normal(nrm); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(v2)
		st.set_normal(nrm); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(v3)
	return st.commit()

static func _build_crossed_orb_mesh(half_sz: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		var a := Vector3(half_sz, 0, 0) if axis != 0 else Vector3(0, half_sz, 0)
		var b := Vector3(0, 0, half_sz) if axis != 2 else Vector3(0, half_sz, 0)
		var n := a.cross(b).normalized()
		st.set_normal(n); st.set_uv(Vector2(0, 0)); st.add_vertex(-a - b)
		st.set_normal(n); st.set_uv(Vector2(1, 0)); st.add_vertex(a - b)
		st.set_normal(n); st.set_uv(Vector2(1, 1)); st.add_vertex(a + b)
		st.set_normal(n); st.set_uv(Vector2(0, 0)); st.add_vertex(-a - b)
		st.set_normal(n); st.set_uv(Vector2(1, 1)); st.add_vertex(a + b)
		st.set_normal(n); st.set_uv(Vector2(0, 1)); st.add_vertex(-a + b)
	return st.commit()

func _resolve_launch_3d(stage, pr: Projectile) -> Vector3:
	if pr.has_meta(&"ra3_visual_launch"):
		return pr.get_meta(&"ra3_visual_launch")
	var launch := Vector3.INF
	var shooter = pr.shooter()
	if is_instance_valid(shooter):
		var bone := str(pr.splinters.get("cnc4_muzzle_bone", ""))
		if bone.is_empty() and pr.splinters.has("ra3_sov_fx"):
			bone = str(pr.splinters.ra3_sov_fx.get("muzzle_bone", ""))
		var barrel := int(pr.splinters.get("cnc4_barrel", -1))
		var pose: Transform3D = stage.actor_muzzle_pose_3d(shooter.get_instance_id(), bone, barrel)
		if pose != Transform3D.IDENTITY:
			launch = pose.origin
		elif shooter is Unit and stage._unit_proxies.get(shooter.get_instance_id(), {}).has("ordinary"):
			var data: Dictionary = stage._unit_proxies[shooter.get_instance_id()].ordinary
			launch = data.pivot.global_position
			for name in ["rack", "gun", "turret"]:
				var part: MeshInstance3D = data.parts.get(name)
				if not is_instance_valid(part) or not part.visible: continue
				var box := part.get_aabb()
				var dir := pr._heading.rotated(-Iso.ANGLE)
				var axis := Vector3(dir.x, 0.0, dir.y)
				var front := -INF
				var center := part.global_transform * box.get_center()
				for i in 8:
					front = maxf(front, axis.dot(part.global_transform * box.get_endpoint(i) - center))
				launch = center + axis * maxf(0.0, front)
				break
		elif shooter is Unit and shooter.is_air:
			var air_lift := maxf(2.0, float(shooter._visual_lift()) / maxf(0.01, float(stage.world_px_per_3d)))
			var orig_2d: Vector2 = pr.splinters.get("cnc4_origin", pr.splinters.ra3_sov_fx.get("muzzle_origin", pr.global_position) if pr.splinters.has("ra3_sov_fx") else pr.global_position)
			launch = stage.world_2d_to_3d(orig_2d, true, air_lift)
	pr.set_meta(&"ra3_visual_launch", launch)
	return launch

func _target_lift_3d(stage, pr: Projectile) -> float:
	if is_instance_valid(pr.target) and pr.target is Unit and (pr.target.is_air or pr.target.is_air_target()):
		return maxf(2.0, float(pr.target._visual_lift()) / maxf(0.01, float(stage.world_px_per_3d)))
	var v_lift := float(pr.splinters.get("visual_target_lift", 0.0))
	if v_lift > 1.0:
		return v_lift / maxf(0.01, float(stage.world_px_per_3d))
	if is_instance_valid(pr.target) and pr.target is Building:
		return 2.4
	return 1.35

func _update_visual(stage, pr: Node2D, rec: Dictionary) -> void:
	var root: Node3D = rec.root
	var lift := 1.6
	var pos_3d: Vector3
	var fwd_3d := Vector3.ZERO
	if pr is Projectile:
		var r3s_meta: Dictionary = pr.splinters.get("ra3_sov_fx", {})
		var is_water_proj: bool = bool(r3s_meta.get("water_level", false))
		lift = 0.25 if is_water_proj else (1.6 + maxf(0.0, pr._arc_z / maxf(0.01, float(stage.world_px_per_3d))))
		var tgt_lift := 0.25 if is_water_proj else _target_lift_3d(stage, pr)
		var end_3d: Vector3 = stage.world_2d_to_3d(pr.target_point, true, tgt_lift)
		var origin_3d := _resolve_launch_3d(stage, pr)
		var has_origin: bool = pr.splinters.has("cnc4_origin") or r3s_meta.has("muzzle_origin")
		var start_2d_any: Vector2 = pr.splinters.cnc4_origin if pr.splinters.has("cnc4_origin") else r3s_meta.get("muzzle_origin", pr.global_position)
		var visual_arc := 0.0
		var r3s_mdl := str(r3s_meta.get("proj_model", ""))
		if not pr.ra2_arcing and r3s_mdl in ["SUAntiStructureVehicle_Missle", "FX_Bomb", "EXSovMortar", "SUMOLOTOV", "FXDesolatorBlatProjectile"]:
			visual_arc = 14.0 if r3s_mdl in ["SUAntiStructureVehicle_Missle", "FX_Bomb"] else 6.5
		if origin_3d.is_finite() and has_origin and not pr.ra2_arcing and not pr.ra2_homing and not is_water_proj:
			var total_d := maxf(0.01, start_2d_any.distance_to(pr.target_point))
			var frac := clampf(start_2d_any.distance_to(pr.global_position) / total_d, 0.0, 1.0)
			pos_3d = origin_3d.lerp(end_3d, frac)
			if visual_arc > 0.0:
				pos_3d.y += sin(frac * PI) * visual_arc
				var dy := cos(frac * PI) * PI * visual_arc
				fwd_3d = (end_3d - origin_3d) + Vector3(0.0, dy, 0.0)
			else:
				fwd_3d = end_3d - origin_3d
		else:
			if origin_3d.is_finite() and has_origin and not is_water_proj:
				var td_h := maxf(0.01, start_2d_any.distance_to(pr.target_point))
				var f_h := clampf(start_2d_any.distance_to(pr.global_position) / td_h, 0.0, 1.0)
				var base_y := lerpf(origin_3d.y, end_3d.y, f_h) + maxf(0.0, pr._arc_z / maxf(0.01, float(stage.world_px_per_3d)))
				var xz: Vector2 = stage.world_2d_to_3d_xz(pr.global_position)
				var surf_y: float = maxf(stage.get_height_at(xz.x, xz.y), stage.water_y_3d)
				pos_3d = Vector3(xz.x, maxf(surf_y + 0.4, base_y), xz.y)
			else:
				pos_3d = stage.world_2d_to_3d(pr.global_position, true, lift)
			var prev: Vector3 = rec.prev_pos
			if prev.is_finite() and prev.distance_squared_to(pos_3d) > 0.0004:
				fwd_3d = pos_3d - prev
			else:
				var h2: Vector2 = (pr._heading as Vector2).rotated(-Iso.ANGLE)
				fwd_3d = Vector3(h2.x, 0.0, h2.y)
	else:
		pos_3d = stage.world_2d_to_3d(pr.global_position, true, lift)
	root.position = pos_3d
	rec.prev_pos = pos_3d
	if fwd_3d.length_squared() > 0.00001:
		var fwd := fwd_3d.normalized()
		var up := Vector3.UP if absf(fwd.y) < 0.96 else Vector3.FORWARD
		var right := fwd.cross(up).normalized()
		var real_up := right.cross(fwd).normalized()
		root.basis = Basis(fwd, real_up, right)
	if root.has_meta(&"r3s_spin"):
		var holder := root.get_node_or_null("MeshHolder") as Node3D
		if holder != null:
			var t_sec := float(Time.get_ticks_msec()) * 0.001
			if str(root.get_meta(&"r3s_spin")) == "SUMOLOTOV":
				holder.rotation = Vector3(0.0, 0.0, -t_sec * 11.0)
			else:
				holder.rotation = Vector3(0.0, t_sec * 9.0, 0.0)

func _sync_ra3_torpedoes(stage, alive: Dictionary) -> void:
	var world = stage.battle
	if not is_instance_valid(world):
		return
	var shots: Array = world.allied_state.get("ra3_torpedoes", [])
	if shots.is_empty():
		return
	var scale_to_map: float = SCALE_RATIO / maxf(0.01, float(stage.world_px_per_3d))
	for i in shots.size():
		var shot: Dictionary = shots[i]
		var pos2: Vector2 = shot.pos
		if not world.position_visible_to("ally", pos2):
			continue
		var key := "r3s_supertorp_%d" % i
		alive[key] = true
		var root: Node3D
		if not _nodes.has(key):
			root = Node3D.new()
			root.name = key
			stage._root_3d.add_child(root)
			Ra3SovietWeaponFx.mount_3d_projectile(root, "SP_Torpedo", scale_to_map, {"proj_scale": 1.25, "light_color": Color(0.45, 0.92, 1.0), "light_energy": 1.6})
			_nodes[key] = {"root": root, "kind": "ra3_sov_sp_torpedo", "prev_pos": Vector3.INF}
		else:
			root = _nodes[key].root
		root.position = stage.world_2d_to_3d(pos2, true, 0.28)
		var h2: Vector2 = (shot.dir as Vector2).rotated(-Iso.ANGLE)
		var fwd := Vector3(h2.x, 0.0, h2.y).normalized()
		if fwd.length_squared() > 0.001:
			var right := fwd.cross(Vector3.UP).normalized()
			root.basis = Basis(fwd, Vector3.UP, right)
