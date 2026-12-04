class_name Ra2Building3DStage
extends RefCounted
## Real-time 3D PBR building loader, animation controller & 3D fire/smoke FX driver
## for RA2 structures inside Iron Tide's RA3 3D Stage (pure RA3 3D stage path; leaves RA2 2D maps untouched).

const ASSET_ROOT := "res://assets/ra3/ra2_buildings/"
const DECAL_ROOT := "res://assets/ra3/ra2_buildings/decals/"
const GLB_ROOT := "res://assets/ra3/ra2_buildings_glb/"
const TEX_ROOT := "res://assets/ra3/hero_vehicles/tex/"
const FX_ROOT := "res://assets/ra3/soviet/weapon_fx/"
const BUILDING_SHADER := preload("res://shaders/ra2_building_3d.gdshader")
const NEON_SHADER := preload("res://shaders/hero_neon_glow.gdshader")
const ENV_DEFAULT := preload("res://assets/ra3/EVDefault.dds")
const DamageFire := preload("res://scripts/buildings/building_damage_fire.gd")
const FLOATS_PER_VERT := 14

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _panel_cache: Dictionary = {}
static var _decal_tex_cache: Dictionary = {}
static var _fx_meshes: Dictionary = {}
static var _avail_cache: Dictionary = {}
static var _glb_registry_loaded := false
static var _glb_registry: Dictionary = {}
static var _glb_scene_cache: Dictionary = {}


static func key_for(building_id: String) -> String:
	return building_id.strip_edges().to_lower()


static func _get_glb_registry() -> Dictionary:
	if _glb_registry_loaded:
		return _glb_registry
	_glb_registry_loaded = true
	var rpath := GLB_ROOT + "registry.json"
	if FileAccess.file_exists(rpath):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(rpath))
		if parsed is Dictionary:
			_glb_registry = parsed.get("models", {}) as Dictionary
	return _glb_registry


static func _external_glb_spec(building_id: String) -> Dictionary:
	var base_id := building_id.strip_edges().to_upper().trim_suffix("_DAMAGED")
	if base_id.is_empty():
		return {}
	var reg := _get_glb_registry()
	if not reg.has(base_id):
		return {}
	var entry: Dictionary = reg[base_id]
	var fname := str(entry.get("file", ""))
	if fname.is_empty():
		return {}
	var fpath := GLB_ROOT + fname
	if not FileAccess.file_exists(fpath):
		return {}
	var out := entry.duplicate(true)
	out["glb_path"] = fpath
	return out


static func available(building_id: String) -> bool:
	var k := key_for(building_id)
	if k.is_empty():
		return false
	if _avail_cache.has(k):
		return bool(_avail_cache[k])
	var ok := DisplayServer.get_name() != "headless" and (
		(not _external_glb_spec(building_id).is_empty())
		or FileAccess.file_exists(ASSET_ROOT + k + "/building.json")
	)
	_avail_cache[k] = ok
	return ok


static func has_damaged_variant(building_id: String) -> bool:
	var dk := key_for(building_id) + "_damaged"
	if _avail_cache.has(dk):
		return bool(_avail_cache[dk])
	var ok := FileAccess.file_exists(ASSET_ROOT + dk + "/building.json")
	_avail_cache[dk] = ok
	return ok


## Non-square 3x2 RA2 buildings rotated +90 deg to face SE in RA3 3D maps (leaving RA2 2D maps untouched).
static func should_rotate_fp_se(building_id: String) -> bool:
	return building_id == "GAPILE" or building_id == "NAPOWR"


static func muzzle_world_pos(handle: Dictionary) -> Vector3:
	if handle.is_empty():
		return Vector3.INF
	var root: Node3D = handle.get("root")
	if root == null or not is_instance_valid(root):
		return Vector3.INF
	var man: Dictionary = handle.get("manifest", {})
	var ml = man.get("muzzle_local")
	if not (ml is Array) or (ml as Array).size() < 3:
		return root.global_transform * Vector3(0.0, float(man.get("build_max_y", 40.0)) * 0.85, 0.0)
	var mpos := Vector3(float(ml[0]), float(ml[1]), float(ml[2]))
	var mpart := str(man.get("muzzle_part", ""))
	var holders: Dictionary = handle.get("part_holders", {})
	var pivots: Dictionary = handle.get("part_pivots", {})
	if not mpart.is_empty() and holders.has(mpart):
		var h: Node3D = holders[mpart]
		if is_instance_valid(h):
			var piv: Vector3 = pivots.get(mpart, h.position)
			return h.global_transform * (mpos - piv)
	return root.global_transform * mpos


static func muzzle_world_pose(handle: Dictionary) -> Transform3D:
	var p := muzzle_world_pos(handle)
	if not p.is_finite():
		return Transform3D.IDENTITY
	var root: Node3D = handle.get("root")
	var basis := root.global_transform.basis.orthonormalized() if is_instance_valid(root) else Basis.IDENTITY
	var man: Dictionary = handle.get("manifest", {})
	var mpart := str(man.get("muzzle_part", ""))
	var holders: Dictionary = handle.get("part_holders", {})
	if not mpart.is_empty() and holders.has(mpart):
		var h: Node3D = holders[mpart]
		if is_instance_valid(h):
			basis = h.global_transform.basis.orthonormalized()
	return Transform3D(basis, p)


static func _load_bin_mesh(path: String) -> ArrayMesh:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ArrayMesh.new()
	var vert_count := int(f.get_32())
	if vert_count <= 0:
		f.close()
		return ArrayMesh.new()
	var raw_bytes: PackedByteArray = f.get_buffer(vert_count * FLOATS_PER_VERT * 4)
	f.close()
	return _mesh_from_vertices(raw_bytes)


static func _mesh_from_vertices(raw_bytes: PackedByteArray) -> ArrayMesh:
	if raw_bytes.is_empty() or raw_bytes.size() % (FLOATS_PER_VERT * 12) != 0:
		return ArrayMesh.new()
	var vert_count := raw_bytes.size() / (FLOATS_PER_VERT * 4)
	var data: PackedFloat32Array = raw_bytes.to_float32_array()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uv1 := PackedVector2Array()
	var uv2 := PackedVector2Array()
	verts.resize(vert_count)
	norms.resize(vert_count)
	cols.resize(vert_count)
	uv1.resize(vert_count)
	uv2.resize(vert_count)
	var p := 0
	for i in vert_count:
		verts[i] = Vector3(data[p], data[p + 1], data[p + 2])
		norms[i] = Vector3(data[p + 3], data[p + 4], data[p + 5])
		cols[i] = Color(data[p + 6], data[p + 7], data[p + 8], data[p + 9])
		uv1[i] = Vector2(data[p + 10], data[p + 11])
		uv2[i] = Vector2(data[p + 12], data[p + 13])
		p += FLOATS_PER_VERT
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uv1
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _load_tex(fname: String) -> Texture2D:
	if fname.is_empty():
		return null
	if _tex_cache.has(fname):
		return _tex_cache[fname]
	var path := TEX_ROOT + fname
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[fname] = tex
	return tex


static func _load_panel(fname: String) -> Texture2D:
	if fname.is_empty():
		return null
	if _panel_cache.has(fname):
		return _panel_cache[fname]
	var path := TEX_ROOT + fname
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_panel_cache[fname] = tex
	return tex


static func load_pack(building_id: String) -> Dictionary:
	var k := key_for(building_id)
	if _cache.has(k):
		return _cache[k]
	var dir := ASSET_ROOT + k + "/"
	var json_path := dir + "building.json"
	if not FileAccess.file_exists(json_path):
		return {}
	var man = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not (man is Dictionary):
		return {}
	var meshes: Dictionary = {}
	for pinfo in man.get("parts", []):
		if pinfo is Dictionary:
			var pname := str(pinfo.get("name", ""))
			var pfile := str(pinfo.get("file", ""))
			if not pname.is_empty() and not pfile.is_empty():
				meshes[pname] = _load_bin_mesh(dir + pfile)
	var entry := {"manifest": man, "meshes": meshes, "dir": dir}
	_cache[k] = entry
	return entry


static func _load_pbr_tex(full_path: String) -> Texture2D:
	if full_path.is_empty():
		return null
	if _tex_cache.has(full_path):
		return _tex_cache[full_path]
	var tex: Texture2D = null
	if ResourceLoader.exists(full_path):
		tex = load(full_path)
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(full_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	_tex_cache[full_path] = tex
	return tex


static func _make_material(man: Dictionary, house_col: Color, asset_dir: String = "") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BUILDING_SHADER
	mat.set_shader_parameter("environment_map", ENV_DEFAULT)
	var atex := _load_tex(str(man.get("armor_tex", "heavy_industrial_armor_tex.png")))
	if atex != null:
		mat.set_shader_parameter("armor_tex", atex)
	var ptex := _load_panel(str(man.get("panel_map", "htnk_surface.res")))
	mat.set_shader_parameter("has_panels", ptex != null)
	if ptex != null:
		mat.set_shader_parameter("panel_map", ptex)
	var pbr_alb_name := str(man.get("pbr_albedo_tex", ""))
	if not pbr_alb_name.is_empty() and not asset_dir.is_empty():
		var alb_t := _load_pbr_tex(asset_dir + pbr_alb_name)
		var nrm_t := _load_pbr_tex(asset_dir + str(man.get("pbr_normal_tex", "")))
		var orm_t := _load_pbr_tex(asset_dir + str(man.get("pbr_orm_tex", "")))
		if alb_t != null and nrm_t != null and orm_t != null:
			mat.set_shader_parameter("has_pbr_maps", true)
			mat.set_shader_parameter("pbr_albedo_tex", alb_t)
			mat.set_shader_parameter("pbr_normal_tex", nrm_t)
			mat.set_shader_parameter("pbr_orm_tex", orm_t)
	mat.set_shader_parameter("house_color", house_col)
	mat.set_shader_parameter("tex_scale", 26.0)
	mat.set_shader_parameter("bump_strength", 0.68)
	mat.set_shader_parameter("emissive_boost", 2.45)
	mat.set_shader_parameter("power_level", 1.0)
	mat.set_shader_parameter("offline", false)
	mat.set_shader_parameter("damage_ratio", 0.0)
	mat.set_shader_parameter("build_progress", 1.0)
	mat.set_shader_parameter("build_base_y", float(man.get("build_base_y", 3.0)))
	mat.set_shader_parameter("build_max_y", float(man.get("build_max_y", 64.0)))
	var glow_arr: Array = man.get("build_glow", [0.35, 0.84, 1.0])
	if glow_arr.size() >= 3:
		mat.set_shader_parameter("build_glow_col", Vector3(float(glow_arr[0]), float(glow_arr[1]), float(glow_arr[2])))
	return mat


static func _build_neon_mesh(parent: Node3D, neons: Array, part_holders: Dictionary = {}, part_pivots: Dictionary = {}) -> Array:
	var mats: Array = []
	for entry in neons:
		if not (entry is Dictionary):
			continue
		var p: Array = entry.get("pos", [0, 0, 0])
		var c: Array = entry.get("col", [1, 1, 1])
		var rad := float(entry.get("rad", 6.0))
		if p.size() < 3 or c.size() < 3:
			continue
		var target_parent: Node3D = parent
		var pos := Vector3(float(p[0]), float(p[1]), float(p[2]))
		var attach_part := str(entry.get("attachPart", ""))
		if not attach_part.is_empty() and part_holders.has(attach_part):
			var holder: Node3D = part_holders[attach_part]
			target_parent = holder
			pos -= (part_pivots.get(attach_part, holder.position) as Vector3)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for uv in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			st.set_uv(uv)
			st.set_uv2(Vector2(rad, 0.0))
			st.add_vertex(pos)
		var mat := ShaderMaterial.new()
		mat.shader = NEON_SHADER
		mat.set_shader_parameter("neon_tint", Vector3(float(c[0]), float(c[1]), float(c[2])))
		mat.set_shader_parameter("energy", 0.92)
		var mi := MeshInstance3D.new()
		mi.name = "BuildingNeon"
		mi.mesh = st.commit()
		var extent := Vector3.ONE * (rad * 1.8)
		mi.custom_aabb = AABB(pos - extent, extent * 2.0)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		target_parent.add_child(mi)
		mats.append({
			"mat": mat,
			"node": mi,
			"power_driven": bool(entry.get("powerDriven", true)),
			"charge_driven": bool(entry.get("chargeDriven", false)),
			"muzzle_driven": bool(entry.get("muzzleDriven", false)),
			"idle_energy": float(entry.get("idle_energy", 0.85)),
		})
	return mats


static func _fx_quad_mesh(kind: String) -> QuadMesh:
	if _fx_meshes.has(kind):
		return _fx_meshes[kind]
	var is_fire := kind == "fire"
	var is_glow := kind == "glow"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if (is_fire or is_glow) else BaseMaterial3D.BLEND_MODE_MIX
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false
	var tex_file := "FXFire02.png" if is_fire else ("FXFireBurstGlow01.png" if is_glow else "FXFactorySmoke01.png")
	if ResourceLoader.exists(FX_ROOT + tex_file):
		mat.albedo_texture = load(FX_ROOT + tex_file)
	if is_fire or not is_glow:
		mat.particles_anim_h_frames = 6
		mat.particles_anim_v_frames = 6
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = mat
	_fx_meshes[kind] = q
	return q


static func _make_fire_site_node(site: Dictionary) -> Node3D:
	var p_arr: Array = site.get("pos", [0, 12, 0])
	var sc := float(site.get("scale", 1.0))
	var holder := Node3D.new()
	holder.position = Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
	holder.visible = false

	# 1. Rising dynamic 3D flames (additive billboard particles)
	var fire := CPUParticles3D.new()
	fire.name = "Flame"
	fire.local_coords = true
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.mesh = _fx_quad_mesh("fire")
	fire.amount = 18
	fire.lifetime = 0.85
	fire.lifetime_randomness = 0.30
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 2.8 * sc
	fire.direction = Vector3.UP
	fire.spread = 16.0
	fire.gravity = Vector3(0.0, 12.0, 0.0)
	fire.initial_velocity_min = 7.5 * sc
	fire.initial_velocity_max = 15.5 * sc
	fire.angle_min = -35.0
	fire.angle_max = 35.0
	fire.angular_velocity_min = -35.0
	fire.angular_velocity_max = 35.0
	fire.scale_amount_min = 13.0 * sc
	fire.scale_amount_max = 22.0 * sc
	fire.anim_speed_min = 0.85
	fire.anim_speed_max = 1.15
	var fire_ramp := Gradient.new()
	fire_ramp.offsets = PackedFloat32Array([0.0, 0.18, 0.60, 1.0])
	fire_ramp.colors = PackedColorArray([
		Color(1.0, 0.96, 0.65, 0.0),
		Color(1.0, 0.72, 0.22, 1.0),
		Color(0.98, 0.34, 0.06, 0.85),
		Color(0.32, 0.08, 0.02, 0.0),
	])
	fire.color_ramp = fire_ramp
	holder.add_child(fire)

	# 2. Billowing dark battlefield smoke plume above the flame
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.local_coords = true
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.mesh = _fx_quad_mesh("smoke")
	smoke.position = Vector3(0.0, 3.8 * sc, 0.0)
	smoke.amount = 18
	smoke.lifetime = 2.4
	smoke.lifetime_randomness = 0.32
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 2.2 * sc
	smoke.direction = Vector3(0.18, 1.0, -0.12).normalized()
	smoke.spread = 20.0
	smoke.gravity = Vector3(1.5, 2.5, -1.0)
	smoke.initial_velocity_min = 8.0 * sc
	smoke.initial_velocity_max = 15.0 * sc
	smoke.angle_min = -90.0
	smoke.angle_max = 90.0
	smoke.angular_velocity_min = -25.0
	smoke.angular_velocity_max = 25.0
	smoke.scale_amount_min = 9.0 * sc
	smoke.scale_amount_max = 20.0 * sc
	smoke.anim_speed_min = 0.35
	smoke.anim_speed_max = 0.55
	var smoke_ramp := Gradient.new()
	smoke_ramp.offsets = PackedFloat32Array([0.0, 0.16, 0.55, 1.0])
	smoke_ramp.colors = PackedColorArray([
		Color(0.18, 0.16, 0.14, 0.0),
		Color(0.12, 0.11, 0.10, 0.62),
		Color(0.10, 0.10, 0.10, 0.42),
		Color(0.14, 0.14, 0.14, 0.0),
	])
	smoke.color_ramp = smoke_ramp
	holder.add_child(smoke)

	# 3. Flickering warm fire core glow at the breach base
	var glow := CPUParticles3D.new()
	glow.name = "FireGlow"
	glow.local_coords = true
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.mesh = _fx_quad_mesh("glow")
	glow.amount = 3
	glow.lifetime = 0.45
	glow.gravity = Vector3.ZERO
	glow.initial_velocity_min = 0.0
	glow.initial_velocity_max = 0.5
	glow.scale_amount_min = 12.0 * sc
	glow.scale_amount_max = 18.0 * sc
	var glow_ramp := Gradient.new()
	glow_ramp.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	glow_ramp.colors = PackedColorArray([
		Color(1.0, 0.45, 0.08, 0.0),
		Color(1.0, 0.52, 0.12, 0.55),
		Color(1.0, 0.30, 0.04, 0.0),
	])
	glow.color_ramp = glow_ramp
	holder.add_child(glow)

	return holder


static func _build_fire_group(parent: Node3D, sites: Array) -> Dictionary:
	var group := Node3D.new()
	group.name = "AmbientFX" # Reuses Ra3World3DStage._remembered() fog-freeze hide hook!
	parent.add_child(group)
	var nodes: Array = []
	for site in sites:
		if site is Dictionary:
			var n := _make_fire_site_node(site)
			group.add_child(n)
			nodes.append(n)
	return {"group": group, "nodes": nodes}


static func _tesla_spark_mesh() -> QuadMesh:
	if _fx_meshes.has("tesla_spark"):
		return _fx_meshes["tesla_spark"]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	var tpath := "res://assets/ra3/chronicles_animated/_fx/FXLightningHitMJ01.png"
	if ResourceLoader.exists(tpath):
		mat.albedo_texture = load(tpath)
		mat.particles_anim_h_frames = 5
		mat.particles_anim_v_frames = 3
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = mat
	_fx_meshes["tesla_spark"] = q
	return q


static func _build_tesla_arc_rig(fx_group: Node3D, orb_pos: Vector3, spec: Dictionary = {}) -> Dictionary:
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "TeslaArcLines"
	mi.mesh = im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-42.0, 0.0, -42.0), Vector3(84.0, 120.0, 84.0))
	fx_group.add_child(mi)

	var orb := orb_pos
	var spec_orb = spec.get("orb")
	if spec_orb is Array and (spec_orb as Array).size() >= 3:
		orb = Vector3(float(spec_orb[0]), float(spec_orb[1]), float(spec_orb[2]))
	var orb_r := float(spec.get("orb_radius", 8.2))
	var axis := Vector3.UP
	var spec_axis = spec.get("axis")
	if spec_axis is Array and (spec_axis as Array).size() >= 3:
		var av := Vector3(float(spec_axis[0]), float(spec_axis[1]), float(spec_axis[2]))
		if av.length_squared() > 0.001:
			axis = av.normalized()
	var ref_v := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var ring_u := axis.cross(ref_v).normalized()
	var ring_v := axis.cross(ring_u).normalized()

	var rings: Array = []
	var spec_rings = spec.get("rings")
	if spec_rings is Array and not (spec_rings as Array).is_empty():
		for rinfo in spec_rings:
			if rinfo is Dictionary:
				var rp = rinfo.get("pos")
				if rp is Array and (rp as Array).size() >= 3:
					rings.append({
						"pos": Vector3(float(rp[0]), float(rp[1]), float(rp[2])),
						"radius": float(rinfo.get("radius", 9.0)),
					})
	if rings.is_empty():
		rings = [
			{"pos": Vector3(0.0, 34.0, 0.0), "radius": 10.6},
			{"pos": Vector3(0.0, 41.0, 0.0), "radius": 9.2},
			{"pos": Vector3(0.0, 48.0, 0.0), "radius": 7.6},
		]

	var sparks := CPUParticles3D.new()
	sparks.name = "TeslaOrbSparks"
	sparks.position = orb
	sparks.local_coords = true
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.mesh = _tesla_spark_mesh()
	sparks.amount = 18
	sparks.lifetime = 0.26
	sparks.lifetime_randomness = 0.35
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = orb_r * 1.15
	sparks.direction = axis
	sparks.spread = 180.0
	sparks.gravity = Vector3.ZERO
	sparks.initial_velocity_min = 4.5
	sparks.initial_velocity_max = 19.0
	sparks.angle_min = -180.0
	sparks.angle_max = 180.0
	sparks.scale_amount_min = 11.0
	sparks.scale_amount_max = 21.0
	sparks.anim_speed_min = 1.15
	sparks.anim_speed_max = 1.65
	sparks.emitting = false
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(0.92, 0.98, 1.0, 0.0),
		Color(0.58, 0.90, 1.0, 1.0),
		Color(0.24, 0.62, 1.0, 0.85),
		Color(0.14, 0.36, 1.0, 0.0),
	])
	sparks.color_ramp = grad
	fx_group.add_child(sparks)

	var mid_ring: Dictionary = rings[rings.size() / 2]
	var coil_sparks := CPUParticles3D.new()
	coil_sparks.name = "TeslaCoilSparks"
	coil_sparks.position = mid_ring.pos as Vector3
	coil_sparks.local_coords = true
	coil_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coil_sparks.mesh = _tesla_spark_mesh()
	coil_sparks.amount = 12
	coil_sparks.lifetime = 0.24
	coil_sparks.lifetime_randomness = 0.35
	coil_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	coil_sparks.emission_sphere_radius = float(mid_ring.radius) * 1.12
	coil_sparks.direction = axis
	coil_sparks.spread = 140.0
	coil_sparks.gravity = Vector3.ZERO
	coil_sparks.initial_velocity_min = 3.0
	coil_sparks.initial_velocity_max = 14.0
	coil_sparks.angle_min = -180.0
	coil_sparks.angle_max = 180.0
	coil_sparks.scale_amount_min = 9.0
	coil_sparks.scale_amount_max = 16.0
	coil_sparks.anim_speed_min = 1.1
	coil_sparks.anim_speed_max = 1.6
	coil_sparks.emitting = false
	coil_sparks.color_ramp = grad
	fx_group.add_child(coil_sparks)

	return {
		"mesh": im, "node": mi, "sparks": sparks, "coil_sparks": coil_sparks,
		"orb": orb, "orb_radius": orb_r, "rings": rings,
		"axis": axis, "ring_u": ring_u, "ring_v": ring_v,
		"timer": 0.0, "seed": 17,
	}


static func _tesla_ring_pt(rig: Dictionary, ring_idx: int, ang: float, r_mul: float = 1.0) -> Vector3:
	var rings: Array = rig.rings
	var rinfo: Dictionary = rings[clampi(ring_idx, 0, rings.size() - 1)]
	var r: float = float(rinfo.radius) * r_mul
	return (rinfo.pos as Vector3) + ((rig.ring_u as Vector3) * cos(ang) + (rig.ring_v as Vector3) * sin(ang)) * r


static func _add_jagged_arc(
	im: ImmediateMesh,
	rng: RandomNumberGenerator,
	p_start: Vector3,
	p_end: Vector3,
	segs: int,
	jag_amp: float,
	out_bow: Vector3,
	w_outer: float,
	w_core: float,
	col_outer: Color,
	col_core: Color
) -> void:
	var pts := PackedVector3Array()
	pts.resize(segs + 1)
	for k in range(segs + 1):
		var t := float(k) / float(segs)
		var p := p_start.lerp(p_end, t)
		if k > 0 and k < segs:
			var env := sin(t * PI)
			p += out_bow * env + Vector3(
				rng.randf_range(-jag_amp, jag_amp),
				rng.randf_range(-jag_amp * 0.65, jag_amp * 0.65),
				rng.randf_range(-jag_amp, jag_amp)
			) * env
		pts[k] = p
	_add_ribbon_bolt(im, pts, w_outer, col_outer)
	_add_ribbon_bolt(im, pts, w_core, col_core)


static func _add_ribbon_bolt(im: ImmediateMesh, pts: PackedVector3Array, half_w: float, col: Color) -> void:
	if pts.size() < 2:
		return
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg := b - a
		if seg.length_squared() < 0.001:
			continue
		var dir := seg.normalized()
		var side_a := dir.cross(Vector3.UP)
		if side_a.length_squared() < 0.01:
			side_a = dir.cross(Vector3.RIGHT)
		side_a = side_a.normalized() * half_w
		var side_b := dir.cross(side_a).normalized() * half_w
		for s in [side_a, side_b]:
			im.surface_set_color(col)
			im.surface_add_vertex(a - s)
			im.surface_set_color(col)
			im.surface_add_vertex(a + s)
			im.surface_set_color(col)
			im.surface_add_vertex(b + s)
			im.surface_set_color(col)
			im.surface_add_vertex(a - s)
			im.surface_set_color(col)
			im.surface_add_vertex(b + s)
			im.surface_set_color(col)
			im.surface_add_vertex(b - s)


static func _update_tesla_arcs(rig: Dictionary, dt: float, intensity: float, offline: bool, operational: bool = true) -> void:
	if rig.is_empty():
		return
	var im: ImmediateMesh = rig.mesh
	var node: MeshInstance3D = rig.node
	var sparks: CPUParticles3D = rig.sparks
	var coil_sparks: CPUParticles3D = rig.get("coil_sparks")
	var powered := (not offline) and operational
	var active := powered and intensity > 0.08
	if sparks.emitting != active:
		sparks.emitting = active
	if coil_sparks != null and coil_sparks.emitting != active:
		coil_sparks.emitting = active
	if not powered:
		if node.visible:
			im.clear_surfaces()
			node.visible = false
		return

	rig.timer = float(rig.timer) + maxf(0.0, dt)
	var orb: Vector3 = rig.orb
	var orb_r: float = float(rig.get("orb_radius", 8.2))
	var axis: Vector3 = rig.get("axis", Vector3.UP)
	var ring_u: Vector3 = rig.get("ring_u", Vector3.RIGHT)
	var ring_v: Vector3 = rig.get("ring_v", Vector3.FORWARD)
	var rings: Array = rig.get("rings", [])
	var ring_cnt: int = rings.size()

	# Powered idle state: crisp intermittent high-voltage filaments snapping across the 3 chrome rings
	if not active:
		var idle_step := int(floor(float(rig.timer) * 10.0))
		var rng_i := RandomNumberGenerator.new()
		rng_i.seed = int(rig.seed) + idle_step * 131
		# Subtle natural static pulse (active ~70% of ticks so it crackles organically without busy noise)
		if rng_i.randf() > 0.72:
			if node.visible:
				im.clear_surfaces()
				node.visible = false
			return
		node.visible = true
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var c_out_i := Color(0.22, 0.68, 1.0, 0.44)
		var c_core_i := Color(0.86, 0.97, 1.0, 0.68)
		if ring_cnt >= 2:
			var r_a := rng_i.randi_range(0, ring_cnt - 2)
			var ang_i := rng_i.randf_range(0.0, TAU)
			var p0 := _tesla_ring_pt(rig, r_a, ang_i, 1.02)
			var p1 := _tesla_ring_pt(rig, r_a + 1, ang_i + rng_i.randf_range(-0.55, 0.55), 1.02)
			var rad_out := (ring_u * cos(ang_i) + ring_v * sin(ang_i)) * 1.8
			_add_jagged_arc(im, rng_i, p0, p1, 5, 1.25, rad_out, 0.52, 0.18, c_out_i, c_core_i)
		var ang_top := rng_i.randf_range(0.0, TAU)
		var p_top := _tesla_ring_pt(rig, maxi(0, ring_cnt - 1), ang_top, 1.02)
		var rad_dir := ring_u * cos(ang_top) + ring_v * sin(ang_top)
		var p_orb_i := orb + rad_dir * (orb_r * 0.88) - axis * (orb_r * 0.45)
		_add_jagged_arc(im, rng_i, p_top, p_orb_i, 6, 1.45, rad_dir * 2.2, 0.58, 0.20, c_out_i, c_core_i)
		im.surface_end()
		return

	node.visible = true
	var step_idx := int(floor(float(rig.timer) * 26.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rig.seed) + step_idx * 97
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_outer := Color(0.08, 0.44, 1.0, clampf(0.68 + intensity * 0.32, 0.0, 1.0))
	var col_core := Color(0.88, 0.97, 1.0, clampf(0.86 + intensity * 0.14, 0.0, 1.0))

	# 1. Cascading ring-to-ring step-up arcs climbing the 3 stacked chrome induction rings
	if ring_cnt >= 2:
		var hop_cnt := 2 + int(round(intensity * 2.0))
		for _h in hop_cnt:
			var r0 := rng.randi_range(0, ring_cnt - 2)
			var ang_h := rng.randf_range(0.0, TAU)
			var p_a := _tesla_ring_pt(rig, r0, ang_h, 1.03)
			var p_b := _tesla_ring_pt(rig, r0 + 1, ang_h + rng.randf_range(-0.85, 0.85), 1.03)
			var bow_h := (ring_u * cos(ang_h) + ring_v * sin(ang_h)) * (2.2 + intensity * 2.4)
			_add_jagged_arc(im, rng, p_a, p_b, 5, 1.5 + intensity * 1.8, bow_h, 0.56 + intensity * 0.36, 0.18 + intensity * 0.13, col_outer, col_core)

	# 2. Main high-voltage coil-to-sphere surges anchored directly to the 3 chrome rings -> chrome orb
	var strand_count := 4 + int(round(intensity * 3.0))
	for s in strand_count:
		var r_idx: int = s % maxi(1, ring_cnt)
		var ang0 := rng.randf_range(0.0, TAU)
		var p_start := _tesla_ring_pt(rig, r_idx, ang0, 1.03)
		var ang_end := ang0 + rng.randf_range(-0.85, 0.85)
		var rad_end := ring_u * cos(ang_end) + ring_v * sin(ang_end)
		var p_end := orb + rad_end * (orb_r * 0.96) + axis * rng.randf_range(-orb_r * 0.35, orb_r * 0.65)
		var bow_s := (ring_u * cos(ang0) + ring_v * sin(ang0)) * (3.2 + intensity * 3.5)
		_add_jagged_arc(im, rng, p_start, p_end, 7, 2.0 + intensity * 3.2, bow_s, 0.70 + intensity * 0.48, 0.22 + intensity * 0.18, col_outer, col_core)

	# 3. Crackling corona lightning whips radiating off the chrome discharge sphere during peak charge / fire
	if intensity > 0.25:
		var whip_cnt := 3 + int(round(intensity * 2.0))
		for _c in whip_cnt:
			var d := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.18, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
			var p0 := orb + d * (orb_r * 0.94)
			var p1 := orb + d * (orb_r + 8.0 + intensity * 13.5)
			_add_jagged_arc(im, rng, p0, p1, 5, 2.2 + intensity * 2.4, Vector3.ZERO, 0.56 + intensity * 0.36, 0.18 + intensity * 0.14, col_outer, col_core)
			# Micro-fork branch off mid-whip for authentic high-voltage discharge silhouette
			if intensity > 0.55:
				var p_mid := p0.lerp(p1, 0.52)
				var fork_d := (d + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.4, 0.7), rng.randf_range(-0.7, 0.7))).normalized()
				var p_fork := p_mid + fork_d * (5.5 + intensity * 6.5)
				_add_jagged_arc(im, rng, p_mid, p_fork, 3, 1.5, Vector3.ZERO, 0.38 + intensity * 0.22, 0.12 + intensity * 0.08, col_outer, col_core)
	im.surface_end()


static func _load_decal_tex(fname: String) -> Texture2D:
	if fname.is_empty():
		return null
	if _decal_tex_cache.has(fname):
		return _decal_tex_cache[fname]
	var path := DECAL_ROOT + fname
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_decal_tex_cache[fname] = tex
	return tex


static func _build_decal_nodes(root: Node3D, decals: Array, part_holders: Dictionary = {}) -> Array:
	var out: Array = []
	for entry in decals:
		if not (entry is Dictionary):
			continue
		var tex := _load_decal_tex(str(entry.get("tex", "")))
		if tex == null:
			continue
		var p_arr: Array = entry.get("pos", [0, 0, 0])
		var n_arr: Array = entry.get("normal", [0, 1, 0])
		var s_arr: Array = entry.get("size", [8, 8])
		if p_arr.size() < 3 or n_arr.size() < 3 or s_arr.size() < 2:
			continue
		var pos := Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		var nrm := Vector3(float(n_arr[0]), float(n_arr[1]), float(n_arr[2])).normalized()
		if nrm.length_squared() < 0.01:
			nrm = Vector3.UP
		var up_ref := Vector3.UP
		if entry.has("up"):
			var u_arr: Array = entry.get("up", [0, 1, 0])
			if u_arr.size() >= 3:
				up_ref = Vector3(float(u_arr[0]), float(u_arr[1]), float(u_arr[2])).normalized()
		if absf(nrm.dot(up_ref)) > 0.96:
			up_ref = Vector3(0.0, 0.0, -1.0)
		var right_v := up_ref.cross(nrm).normalized()
		var up_v := nrm.cross(right_v).normalized()
		var target_parent: Node3D = root
		var attach_part := str(entry.get("part", ""))
		if not attach_part.is_empty() and part_holders.has(attach_part):
			var h: Node3D = part_holders[attach_part]
			target_parent = h
			pos -= h.position
		var q := QuadMesh.new()
		q.size = Vector2(float(s_arr[0]), float(s_arr[1]))
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.62
		mat.metallic = 0.14
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var mi := MeshInstance3D.new()
		mi.name = "BuildingDecal"
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(Basis(right_v, up_v, nrm), pos + nrm * 0.36)
		target_parent.add_child(mi)
		out.append({"node": mi, "mat": mat})
	return out


static func _collect_glb_meshes(node: Node, out_meshes: Array) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out_meshes.append(node)
	for child in node.get_children():
		_collect_glb_meshes(child, out_meshes)


static func _compute_tree_aabb(node: Node3D, base_xform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var combined := AABB()
	var has_any := false
	var stack: Array = [[node, base_xform]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var cur: Node = pair[0]
		var xf: Transform3D = pair[1]
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var a := xf * mi.mesh.get_aabb()
				combined = a if not has_any else combined.merge(a)
				has_any = true
		for ch in cur.get_children():
			if ch is Node3D:
				stack.append([ch, xf * (ch as Node3D).transform])
	return combined if has_any else AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))


static func _create_external_glb_instance(
	building_id: String,
	spec: Dictionary,
	parent: Node3D,
	world_px_per_3d: float
) -> Dictionary:
	var glb_path := str(spec.get("glb_path", ""))
	var loaded_node: Node3D = null
	if ResourceLoader.exists(glb_path):
		var res = ResourceLoader.load(glb_path)
		if res is PackedScene:
			loaded_node = (res as PackedScene).instantiate() as Node3D
	if loaded_node == null:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var abs_path := ProjectSettings.globalize_path(glb_path)
		if doc.append_from_file(abs_path, state) == OK:
			loaded_node = doc.generate_scene(state) as Node3D
	if loaded_node == null:
		return {}

	var fp: Array = spec.get("footprint", [2, 2])
	var span_x := float(fp[0]) * 30.0
	var span_z := float(fp[1]) * 30.0
	var cell_2d_px := 34.0
	var target_x_3d := float(fp[0]) * cell_2d_px / maxf(1.0, world_px_per_3d)
	var scale_f := target_x_3d / maxf(1.0, span_x)

	var root := Node3D.new()
	root.name = "Ra2Glb3D_%s" % building_id
	root.scale = Vector3.ONE * scale_f
	root.rotation.y = Iso.ANGLE + deg_to_rad(float(spec.get("yaw_offset_deg", 0.0)))
	parent.add_child(root)

	# Normalize external GLB bounding box into our standard model-unit footprint (centered XZ, feet on Y=0)
	var aabb := _compute_tree_aabb(loaded_node)
	var max_horiz := maxf(0.001, maxf(aabb.size.x, aabb.size.z))
	var target_horiz := maxf(span_x, span_z) * 0.94
	var norm_scale := target_horiz / max_horiz
	var holder := Node3D.new()
	holder.name = "GlbNormalized"
	holder.scale = Vector3.ONE * norm_scale
	var ctr := aabb.position + aabb.size * 0.5
	loaded_node.position = Vector3(-ctr.x, -aabb.position.y, -ctr.z)
	holder.add_child(loaded_node)
	root.add_child(holder)

	var mesh_nodes: Array = []
	_collect_glb_meshes(loaded_node, mesh_nodes)
	var norm_height := aabb.size.y * norm_scale
	var decals := _build_decal_nodes(root, spec.get("decals", []))
	var fx_pack := _build_fire_group(root, spec.get("fire_sites", []))
	var tesla_rig: Dictionary = {}
	if bool(spec.get("tesla_arcs", false)):
		var ml = spec.get("muzzle_local")
		var orb_p := Vector3(float(ml[0]), float(ml[1]), float(ml[2])) if (ml is Array and (ml as Array).size() >= 3) else Vector3(0.0, norm_height * 0.9, 0.0)
		tesla_rig = _build_tesla_arc_rig(fx_pack.group as Node3D, orb_p)

	return {
		"id": building_id,
		"external_glb": true,
		"root": root,
		"mat": null,
		"meshes": mesh_nodes,
		"anim_parts": [],
		"part_holders": {},
		"neons": [],
		"decals": decals,
		"fire_nodes": fx_pack.nodes,
		"tesla_rig": tesla_rig,
		"manifest": spec,
		"scale_factor": scale_f,
		"top_y_3d": norm_height * scale_f,
		"damaged_variant": false,
		"prev_cd": 0.0,
		"fire_kick": 0.0,
		"last_turret_yaw": 0.0,
	}


static func create_instance(
	building_id: String,
	parent: Node3D,
	house_col: Color,
	world_px_per_3d: float = 11.0,
	stage_lighting_binder: Callable = Callable()
) -> Dictionary:
	var ext_spec := _external_glb_spec(building_id)
	if not ext_spec.is_empty():
		var glb_h := _create_external_glb_instance(building_id, ext_spec, parent, world_px_per_3d)
		if not glb_h.is_empty():
			return glb_h
	var pack := load_pack(building_id)
	if pack.is_empty():
		return {}
	var man: Dictionary = pack.manifest
	var meshes_map: Dictionary = pack.meshes
	var root := Node3D.new()
	root.name = "Ra2Bld3D_%s" % building_id

	var fp: Array = man.get("footprint", [2, 2])
	var span: Array = man.get("base_span", [60.0, 60.0])
	var cell_2d_px := 34.0
	var target_x_3d := float(fp[0]) * cell_2d_px / maxf(1.0, world_px_per_3d)
	var scale_f := target_x_3d / maxf(1.0, float(span[0]))
	root.scale = Vector3.ONE * scale_f
	root.rotation.y = Iso.ANGLE + deg_to_rad(float(man.get("yaw_offset_deg", 0.0)))
	parent.add_child(root)

	var mat := _make_material(man, house_col, str(pack.get("dir", "")))
	if stage_lighting_binder.is_valid():
		stage_lighting_binder.call(mat, scale_f)
	var extra_mats: Array = []
	var missile_mat: ShaderMaterial = null

	var mesh_nodes: Array = []
	var anim_parts: Array = []
	var part_holders: Dictionary = {}
	var part_pivots: Dictionary = {}
	for pinfo in man.get("parts", []):
		if not (pinfo is Dictionary):
			continue
		var pname := str(pinfo.get("name", ""))
		var amesh: ArrayMesh = meshes_map.get(pname)
		if amesh == null or amesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = pname
		mi.mesh = amesh
		var anim = pinfo.get("anim")
		var atype_chk := str((anim as Dictionary).get("type", "")) if (anim is Dictionary) else ""
		if atype_chk == "silo_missile":
			# Dedicated cloned material so rising underground missile clips cleanly at silo shaft floor!
			missile_mat = mat.duplicate() as ShaderMaterial
			if stage_lighting_binder.is_valid():
				stage_lighting_binder.call(missile_mat, scale_f)
			mi.material_override = missile_mat
			extra_mats.append(missile_mat)
		else:
			mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

		var parent_part := str(pinfo.get("parent", ""))
		var target_parent: Node3D = root
		var parent_pivot := Vector3.ZERO
		if not parent_part.is_empty() and part_holders.has(parent_part):
			target_parent = part_holders[parent_part]
			parent_pivot = part_pivots.get(parent_part, target_parent.position)

		if anim is Dictionary and not anim.is_empty():
			var holder := Node3D.new()
			holder.name = pname + "_anim"
			var pivot := Vector3.ZERO
			if anim.has("pivot"):
				var piv_arr: Array = anim.get("pivot", [0, 0, 0])
				pivot = Vector3(float(piv_arr[0]), float(piv_arr[1]), float(piv_arr[2]))
			holder.position = pivot - parent_pivot
			mi.position = -pivot
			holder.add_child(mi)
			target_parent.add_child(holder)
			part_holders[pname] = holder
			part_pivots[pname] = pivot
			anim_parts.append({
				"name": pname, "holder": holder, "mesh": mi, "anim": anim, "phase": 0.0,
				"base_pos": holder.position, "base_mi_pos": mi.position,
				"door_k": 0.0, "prod_k": 0.0, "yaw_cur": 0.0, "has_yaw": false,
			})
		else:
			mi.position = -parent_pivot
			target_parent.add_child(mi)
		mesh_nodes.append(mi)

	var neons := _build_neon_mesh(root, man.get("neons", []), part_holders, part_pivots)
	var decals := _build_decal_nodes(root, man.get("decals", []), part_holders)
	var fx_pack := _build_fire_group(root, man.get("fire_sites", []))
	var fire_nodes: Array = fx_pack.nodes
	var tesla_rig: Dictionary = {}
	if bool(man.get("tesla_arcs", false)):
		var ml = man.get("muzzle_local")
		var orb_p := Vector3(float(ml[0]), float(ml[1]), float(ml[2])) if (ml is Array and (ml as Array).size() >= 3) else Vector3(0.0, 74.5, 0.0)
		var arc_spec: Dictionary = man.get("tesla_arc_spec", {}) as Dictionary
		tesla_rig = _build_tesla_arc_rig(fx_pack.group as Node3D, orb_p, arc_spec)
	return {
		"id": building_id,
		"root": root,
		"mat": mat,
		"extra_mats": extra_mats,
		"missile_mat": missile_mat,
		"meshes": mesh_nodes,
		"anim_parts": anim_parts,
		"part_holders": part_holders,
		"part_pivots": part_pivots,
		"neons": neons,
		"decals": decals,
		"fire_nodes": fire_nodes,
		"tesla_rig": tesla_rig,
		"manifest": man,
		"scale_factor": scale_f,
		"top_y_3d": float(man.get("build_max_y", 50.0)) * scale_f,
		"damaged_variant": building_id.to_lower().ends_with("_damaged"),
		"prev_cd": 0.0,
		"fire_kick": 0.0,
		"last_turret_yaw": 0.0,
		"silo_door_k": 0.0,
		"silo_missile_k": 0.0,
	}


## Compute canonical RA2 NAMISL 4-stage silo animation state:
## 1. Closed/Recharging (superanim):     door_open=0, has_missile=false
## 2. Opening/Raising   (superanimtwo):  doors open first (0..52%), then missile rises from shaft (42..100%)
## 3. Ready/Armed       (superanimthree):door_open=1, missile_lift=1, has_missile=true
## 4. Fired/Closing     (superanimfour): missile GONE immediately (has_missile=false!), doors hold briefly then close!
static func compute_silo_state(b: Building) -> Dictionary:
	if b == null or b.under_construction or b._buildup_play >= 0.0:
		return {"door_open": 0.0, "missile_lift": 0.0, "has_missile": false}
	if b.special.has("sw_discharge_age"):
		var age := float(b.special.get("sw_discharge_age", 0.0))
		var dur := maxf(0.8, b.sw_anim_seconds("superanimfour"))
		var p := clampf(age / dur, 0.0, 1.0)
		var close_t := smoothstep(0.20, 0.96, p)
		return {"door_open": 1.0 - close_t, "missile_lift": 0.0, "has_missile": false}
	if b.superweapon.is_empty():
		return {"door_open": 0.0, "missile_lift": 0.0, "has_missile": false}
	var elapsed := b.sw_recharge() - b._sw_charge
	var lead := float(preload("res://scripts/core/yr_death_rules.gd").type_data(b.building_id).get("chargedanimtime", 1)) * 60.0
	if elapsed > lead:
		return {"door_open": 0.0, "missile_lift": 0.0, "has_missile": false}
	var open_dur := maxf(0.8, b.sw_anim_seconds("superanimtwo"))
	var open_age := lead - elapsed
	if open_age < open_dur:
		var p := clampf(open_age / open_dur, 0.0, 1.0)
		var door_k := smoothstep(0.0, 0.52, p)
		var lift_k := smoothstep(0.42, 1.0, p)
		return {"door_open": door_k, "missile_lift": lift_k, "has_missile": p > 0.42}
	return {"door_open": 1.0, "missile_lift": 1.0, "has_missile": true}


static func update_state(
	handle: Dictionary,
	dt: float,
	house_col: Color,
	offline: bool,
	damage_ratio: float,
	build_progress: float = 1.0,
	door_target: float = 0.0,
	prod_progress: float = -1.0,
	fire_count: int = 0,
	turret_yaw: float = NAN,
	charge_level: float = 0.0,
	fire_kick: float = 0.0,
	silo_door_open: float = 0.0,
	silo_missile_lift: float = 0.0,
	silo_has_missile: bool = false,
	roof_door_target: float = 0.0
) -> void:
	if handle.is_empty():
		return
	var mat = handle.get("mat")
	var bp := clampf(build_progress, 0.0, 1.0)
	var all_mats: Array = []
	if mat is ShaderMaterial:
		all_mats.append(mat)
	for em in handle.get("extra_mats", []):
		if em is ShaderMaterial:
			all_mats.append(em)
	for sm: ShaderMaterial in all_mats:
		sm.set_shader_parameter("house_color", house_col)
		sm.set_shader_parameter("offline", offline)
		sm.set_shader_parameter("damage_ratio", clampf(damage_ratio, 0.0, 1.0))
		sm.set_shader_parameter("build_progress", bp)
	# Crisp mechanical rise-from-ground + subtle settle during construction (bp < 0.998)
	var root_n: Node3D = handle.get("root")
	var sf := float(handle.get("scale_factor", 1.0))
	if root_n != null and is_instance_valid(root_n) and sf > 0.0:
		if bp < 0.998:
			var rise := 1.0 - pow(1.0 - bp, 2.2)
			var settle := 1.0 + sin(bp * PI) * 0.035
			root_n.scale = Vector3(sf, sf * lerpf(0.22, 1.0, rise) * settle, sf)
		elif absf(root_n.scale.y - sf) > 0.0001:
			root_n.scale = Vector3.ONE * sf

	var mmat = handle.get("missile_mat")
	if mmat is ShaderMaterial and root_n != null and is_instance_valid(root_n):
		var man: Dictionary = handle.get("manifest", {})
		var clip_local_y := float(man.get("silo_base_clip_y", 10.0))
		(mmat as ShaderMaterial).set_shader_parameter("world_clip_min_y", root_n.global_position.y + clip_local_y * root_n.scale.y)

	var anim_rate := 0.0 if (offline or build_progress < 0.99) else 1.0
	var prod_bell := 0.0
	if prod_progress >= 0.0 and prod_progress <= 1.0:
		# Smooth open -> hold -> close bell curve across production animation window
		prod_bell = sin(clampf(prod_progress, 0.0, 1.0) * PI)
	var chg := clampf(charge_level, 0.0, 1.0)
	var kick := clampf(fire_kick, 0.0, 1.0)
	handle["silo_door_k"] = clampf(silo_door_open, 0.0, 1.0)
	handle["silo_missile_k"] = clampf(silo_missile_lift, 0.0, 1.0)

	for ap in handle.anim_parts:
		var anim: Dictionary = ap.anim
		var holder: Node3D = ap.holder
		var mi: MeshInstance3D = ap.mesh
		var atype := str(anim.get("type", ""))
		if atype == "spin_y":
			ap.phase = float(ap.phase) + dt * float(anim.get("speed", 1.0)) * anim_rate
			holder.rotation.y = float(ap.phase)
		elif atype == "sway_y":
			ap.phase = float(ap.phase) + dt * float(anim.get("speed", 1.0)) * anim_rate
			holder.rotation.y = sin(float(ap.phase)) * float(anim.get("amp", 0.2))
		elif atype == "crane_prod":
			ap.phase = float(ap.phase) + dt * float(anim.get("speed", 0.42)) * anim_rate
			var idle_sway := sin(float(ap.phase)) * float(anim.get("amp", 0.14))
			var work_sway := prod_bell * float(anim.get("prod_amp", 0.65))
			holder.rotation.y = idle_sway + work_sway
			var prod_dip := float(anim.get("prod_dip", 2.4))
			holder.position = (ap.base_pos as Vector3) + Vector3(0.0, -prod_bell * prod_dip, 0.0)
		elif atype == "crane_cable_stretch" or atype == "crane_hoist":
			ap.phase = float(ap.phase) + dt * float(anim.get("speed", 0.95)) * anim_rate
			var sp_sw := float(anim.get("swing_speed", 0.52))
			var sw_phase := float(ap.phase) * (sp_sw / maxf(0.01, float(anim.get("speed", 0.95))))
			var drop := (0.5 - 0.5 * cos(float(ap.phase))) * float(anim.get("idle_drop", 4.5)) * anim_rate + prod_bell * float(anim.get("prod_drop", 18.0))
			var pend := cos(sw_phase) * float(anim.get("swing_amp", 0.05)) * anim_rate
			var stat_off := Vector3.ZERO
			if anim.has("offset_static"):
				var oa: Array = anim.get("offset_static", [0, 0, 0])
				if oa.size() >= 3:
					stat_off = Vector3(float(oa[0]), float(oa[1]), float(oa[2]))
			holder.position = (ap.base_pos as Vector3) + stat_off
			holder.rotation.x = pend
			if atype == "crane_cable_stretch":
				var blen := maxf(1.0, float(anim.get("base_len", 30.0)))
				holder.scale = Vector3(1.0, (blen + drop) / blen, 1.0)
			else:
				mi.position = (ap.base_mi_pos as Vector3) + Vector3(0.0, -drop, 0.0)
		elif atype == "door_lift":
			var cur := float(ap.door_k)
			var step := minf(1.0, dt * 5.2) if dt > 0.0 else 1.0
			cur = lerpf(cur, clampf(door_target, 0.0, 1.0), step)
			ap.door_k = cur
			var lift := float(anim.get("lift", 10.0)) * cur
			holder.position = (ap.base_pos as Vector3) + Vector3(0.0, lift, 0.0)
			# Hide door cleanly once tucked inside lintel so it never pokes through roof arch!
			holder.visible = cur < 0.96
		elif atype == "door_slide":
			var cur_s := float(ap.door_k)
			var step_s := minf(1.0, dt * 5.0) if dt > 0.0 else 1.0
			cur_s = lerpf(cur_s, clampf(door_target, 0.0, 1.0), step_s)
			ap.door_k = cur_s
			var sv: Array = anim.get("slide", [0, 0, 0])
			var off := Vector3(float(sv[0]), float(sv[1]), float(sv[2])) * cur_s
			holder.position = (ap.base_pos as Vector3) + off
		elif atype == "roof_door_hinge":
			var cur_r := float(ap.door_k)
			var step_r := minf(1.0, dt * 4.6) if dt > 0.0 else 1.0
			cur_r = lerpf(cur_r, clampf(roof_door_target, 0.0, 1.0), step_r)
			ap.door_k = cur_r
			holder.rotation.z = float(anim.get("angle", 1.75)) * cur_r
		elif atype == "prod_gate":
			var ang := float(anim.get("angle", -1.15)) * prod_bell
			holder.rotation.x = ang
		elif atype == "prod_arm":
			var svp: Array = anim.get("slide", [0, 0, 14.0])
			var extend := clampf((prod_bell - 0.15) / 0.85, 0.0, 1.0)
			holder.position = (ap.base_pos as Vector3) + Vector3(float(svp[0]), float(svp[1]), float(svp[2])) * extend
			holder.visible = extend > 0.02
		elif atype == "turret_track":
			var target_y := float(ap.yaw_cur)
			if not is_nan(turret_yaw):
				target_y = turret_yaw
				if not bool(ap.has_yaw):
					ap.yaw_cur = target_y
					ap.has_yaw = true
				else:
					var alpha := minf(1.0, dt * 16.0) if dt > 0.0 else 1.0
					ap.yaw_cur = lerp_angle(float(ap.yaw_cur), target_y, alpha)
			elif bool(anim.get("track_target", false)) and anim_rate > 0.0:
				# Pillbox idle sentry sweep inside firing slit when no target locked
				ap.phase = float(ap.phase) + dt * 0.55
				ap.yaw_cur = -PI * 0.5 + sin(float(ap.phase)) * 0.65
			holder.rotation.y = float(ap.yaw_cur)
			handle["last_turret_yaw"] = float(ap.yaw_cur)
			# Crisp recoil kickback along barrel axis (-X in local turret space, tilted by recoil_pitch)
			var rdist := float(anim.get("recoil_dist", 2.5)) * kick * kick
			var rpitch := float(anim.get("recoil_pitch", 0.0))
			var recoil_off := Vector3(-cos(rpitch) * rdist, -sin(rpitch) * rdist, 0.0)
			mi.position = (ap.base_mi_pos as Vector3) + recoil_off
		elif atype == "barrel_recoil":
			# Dedicated linear barrel recoil nested under rotating turret holder
			var br_dist := float(anim.get("recoil_dist", 12.0)) * pow(kick, 1.35)
			var br_pitch := float(anim.get("recoil_pitch", 0.0))
			var br_off := Vector3(-cos(br_pitch) * br_dist, -sin(br_pitch) * br_dist, 0.0)
			holder.position = (ap.base_pos as Vector3) + br_off
		elif atype == "charge_spin":
			var sp_idle := float(anim.get("idle_speed", 1.0))
			var sp_chg := float(anim.get("charge_speed", 8.0))
			var boost := maxf(chg, kick)
			var spd := lerpf(sp_idle, sp_chg, boost) * anim_rate
			ap.phase = float(ap.phase) + dt * spd
			holder.rotation.y = float(ap.phase)
		elif atype == "charge_pulse_y":
			ap.phase = float(ap.phase) + dt * float(anim.get("speed", 2.4)) * anim_rate
			var idle_y := sin(float(ap.phase)) * float(anim.get("idle_amp", 0.8)) * anim_rate
			var boost_y := maxf(chg, kick) * float(anim.get("charge_lift", 4.0))
			holder.position = (ap.base_pos as Vector3) + Vector3(0.0, idle_y + boost_y, 0.0)
		elif atype == "silo_door":
			var k_open := clampf(silo_door_open, 0.0, 1.0)
			var sv_d: Array = anim.get("slide", [0.0, 0.0, 0.0])
			var slide_v := Vector3(float(sv_d[0]), float(sv_d[1]), float(sv_d[2])) * k_open
			holder.position = (ap.base_pos as Vector3) + slide_v
			holder.rotation.y = deg_to_rad(float(anim.get("yaw_deg", 0.0))) * k_open
		elif atype == "silo_missile":
			var show_m := silo_has_missile and silo_missile_lift > 0.002 and bp >= 0.96
			holder.visible = show_m
			if show_m:
				var y_ret := float(anim.get("retract_y", -96.0))
				var y_rdy := float(anim.get("ready_y", 0.0))
				var y_cur := lerpf(y_ret, y_rdy, clampf(silo_missile_lift, 0.0, 1.0))
				holder.position = (ap.base_pos as Vector3) + Vector3(0.0, y_cur, 0.0)

	var neon_on := (not offline) and build_progress >= 0.96
	var dmg_mul := lerpf(1.0, 0.45, clampf(damage_ratio, 0.0, 1.0))
	for nentry in handle.neons:
		var nnode: MeshInstance3D = nentry.node
		var nmat: ShaderMaterial = nentry.mat
		if bool(nentry.get("muzzle_driven", false)):
			var mz_vis := kick > 0.12 and build_progress >= 0.98
			nnode.visible = mz_vis
			if mz_vis:
				nmat.set_shader_parameter("energy", clampf(kick * 2.6, 0.2, 3.0))
		elif bool(nentry.get("charge_driven", false)):
			nnode.visible = neon_on
			if neon_on:
				var base_e := float(nentry.get("idle_energy", 0.85))
				var e := (base_e + chg * 1.85 + kick * 1.75) * dmg_mul
				nmat.set_shader_parameter("energy", e)
		else:
			nnode.visible = neon_on or (not bool(nentry.power_driven))
			if nnode.visible:
				nmat.set_shader_parameter("energy", 0.92 * dmg_mul)

	var fires: Array = handle.get("fire_nodes", [])
	for i in fires.size():
		var fnode: Node3D = fires[i]
		var on := i < fire_count and build_progress >= 0.98
		if fnode.visible != on:
			fnode.visible = on
			for child in fnode.get_children():
				if child is CPUParticles3D:
					child.emitting = on

	var decals: Array = handle.get("decals", [])
	var decal_col := Color.WHITE.lerp(Color(0.32, 0.30, 0.28, 1.0), clampf(damage_ratio, 0.0, 1.0) * 0.70)
	if offline:
		decal_col = decal_col.darkened(0.22)
	var decal_vis := build_progress >= 0.96
	for dentry in decals:
		var dnode: MeshInstance3D = dentry.node
		var dmat: StandardMaterial3D = dentry.mat
		dnode.visible = decal_vis
		if decal_vis:
			dmat.albedo_color = decal_col

	var trig: Dictionary = handle.get("tesla_rig", {})
	if not trig.is_empty():
		var op_ready := build_progress >= 0.98
		var arc_intensity := maxf(chg, kick) if op_ready else 0.0
		_update_tesla_arcs(trig, dt, arc_intensity, offline, op_ready)


## Synchronize a live Building actor onto its Ra3World3DStage proxy dictionary.
static func sync_stage_proxy(rec: Dictionary, b: Building, stage, sim_dt: float) -> bool:
	if bool(rec.get("sold_anim", false)):
		return true
	if not available(b.building_id):
		return false
	var hp_frac := clampf(b.hp / maxf(1.0, b.max_hp), 0.0, 1.0)
	var want_damaged := hp_frac <= DamageFire.yellow_threshold and has_damaged_variant(b.building_id)
	var target_id := (b.building_id + "_DAMAGED") if want_damaged else b.building_id

	var existing: Dictionary = rec.get("ra2_3d", {})
	var carry_yaw := float(existing.get("last_turret_yaw", 0.0)) if not existing.is_empty() else 0.0
	var carry_cd := float(existing.get("prev_cd", 0.0)) if not existing.is_empty() else float(b._cd)
	var carry_kick := float(existing.get("fire_kick", 0.0)) if not existing.is_empty() else 0.0
	if existing.is_empty() or str(existing.get("id", "")) != target_id or not is_instance_valid(existing.get("root")):
		if not existing.is_empty() and is_instance_valid(existing.get("root")):
			(existing.root as Node3D).queue_free()
		var binder := func(mat: ShaderMaterial, scale_f: float) -> void:
			stage._bind_object_lighting(mat, scale_f)
		var house_col := Color(0.76, 0.78, 0.76, 1.0) if b.side == "neutral" else Color(b._col.r, b._col.g, b._col.b, 1.0)
		var h := create_instance(target_id, rec.root, house_col, stage.world_px_per_3d, binder)
		if h.is_empty():
			return false
		h["prev_cd"] = carry_cd
		h["fire_kick"] = carry_kick
		h["last_turret_yaw"] = carry_yaw
		for ap in h.anim_parts:
			if str((ap.anim as Dictionary).get("type", "")) == "turret_track":
				ap.yaw_cur = carry_yaw
				ap.has_yaw = true
		rec["ra2_3d"] = h
		rec["native"] = h.root
		var part_pairs: Array = []
		for m in h.meshes:
			part_pairs.append([m, m])
		rec["parts"] = part_pairs
		rec.erase("outline_color")
		existing = h

	# Anchor to footprint centroid so 3D foundation aligns identically with placement grid & selection ring
	var fp_anchor := b.depth_anchor()
	rec.root.position = stage.world_2d_to_3d(fp_anchor, stage._actor_uses_water_surface(b), 0.0)

	# Build progress (0..1) during placement buildup or initial construction
	var build_prog := 1.0
	if b._buildup_play >= 0.0:
		build_prog = clampf(b._buildup_play / maxf(0.01, GameData.ra2_buildup_seconds()), 0.0, 1.0)
	elif b.under_construction:
		build_prog = clampf(b.build_elapsed / maxf(0.01, b.build_total), 0.0, 1.0)

	# Power offline status
	var offline := b._power_warning_visible
	var dmg_ratio := clampf(1.0 - hp_frac, 0.0, 1.0)
	var house_col := Color(0.76, 0.78, 0.76, 1.0) if b.side == "neutral" else Color(b._col.r, b._col.g, b._col.b, 1.0)

	# Ground vs Aircraft roof door trigger (NAWEAP flips open twin clamshell roof hatches for Kirov/Chopper!)
	var is_air_exit := bool(b._exit_air)
	if b._exit_anim_left <= 0.0 and not b.production.is_empty():
		is_air_exit = (GameData.get_unit(str(b.production[0])).get("tags", []) as Array).has("air")
	var door_frac := b._door_fraction() if b.has_method("_door_fraction") else 0.0
	var door_open_any := maxf(door_frac, 1.0 if (b._exit_anim_left > 0.0 or b._production_anim_t >= 0.0) else 0.0)
	var door_target := 0.0 if is_air_exit else door_open_any
	var roof_door_target := door_open_any if is_air_exit else 0.0

	# Construction Yard production animation normalized progress (0..1)
	var prod_prog := -1.0
	if b._production_anim_t >= 0.0 and b._production_anim_duration > 0.01:
		prod_prog = clampf(b._production_anim_t / b._production_anim_duration, 0.0, 1.0)

	# Defense turret tracking angle (local yaw = -2D_angle, matching root.rotation.y = Iso.ANGLE)
	var turret_yaw := NAN
	if b._turret_art != null and not b._turret_art.art.is_empty():
		turret_yaw = -float(b._turret_art.angle)
	elif b.building_id == "GAPILL" and is_instance_valid(b.attack_target):
		var d2: Vector2 = b.attack_target.global_position - b.global_position
		if not d2.is_zero_approx():
			turret_yaw = -d2.angle()

	# Universal defense fire-kick detection (cooldown jump, recoil start, or special anim trigger)
	var cur_cd := float(b._cd)
	var prev_cd := float(existing.get("prev_cd", cur_cd))
	var fire_kick := maxf(0.0, float(existing.get("fire_kick", 0.0)) - maxf(0.0, sim_dt) * 4.5)
	if cur_cd > prev_cd + 0.04:
		fire_kick = 1.0
	elif b._turret_art != null and b._turret_art._recoil_elapsed >= 0.0 and b._turret_art._recoil_elapsed < 0.06:
		fire_kick = 1.0
	existing["prev_cd"] = cur_cd
	existing["fire_kick"] = fire_kick

	# Energy defense charge level (Tesla Coil windup / trooper boost & Prism Tower fire/support pulse)
	var charge_level := 0.0
	if b.building_id == "TESLA":
		if b.special.has("coil_windup"):
			var windup: Dictionary = b.special.coil_windup
			var fd := maxf(0.05, float(b.data.get("fire_delay", 0.6)))
			charge_level = clampf(1.0 - float(windup.get("left", 0.0)) / fd, 0.0, 1.0)
		var chargers: Array = b.special.get("tesla_chargers", [])
		if not chargers.is_empty():
			charge_level = maxf(charge_level, clampf(0.45 + 0.18 * float(chargers.size() - 1), 0.45, 0.82))
	elif b.building_id == "ATESLA":
		if b._anim_state == "special":
			charge_level = 1.0
		elif b._prism_offline > 0.0:
			charge_level = clampf(b._prism_offline * 0.25, 0.15, 0.55)
	var silo_door_open := 0.0
	var silo_missile_lift := 0.0
	var silo_has_missile := false
	if b.building_id == "NAMISL":
		var sst := compute_silo_state(b)
		silo_door_open = float(sst.door_open)
		silo_missile_lift = float(sst.missile_lift)
		silo_has_missile = bool(sst.has_missile)
		charge_level = 1.0 if silo_has_missile else (silo_door_open * 0.55)

	# 3D fire & smoke count matching building_damage_fire.json yellow/red thresholds
	var fire_count := 0
	var total_sites: int = (existing.get("fire_nodes", []) as Array).size()
	if total_sites > 0 and not b._dead and b.hp > 0.0 and build_prog >= 0.98 and hp_frac <= float(DamageFire.config.yellow):
		var frozen := not AlliedAbilities._frozen_candidates.is_empty() and AlliedAbilities.frozen(b)
		if not frozen:
			fire_count = total_sites if hp_frac <= float(DamageFire.config.red) else ceili(float(total_sites) * 0.5)

	update_state(
		existing, sim_dt, house_col, offline, dmg_ratio, build_prog,
		door_target, prod_prog, fire_count, turret_yaw, charge_level, fire_kick,
		silo_door_open, silo_missile_lift, silo_has_missile, roof_door_target
	)
	return true


## Detach a live RA2 3D building visual right before sell retirement and play a crisp 0.82s reverse dismantle animation.
static func spawn_sell_anim(stage, b: Building) -> bool:
	if stage == null or not is_instance_valid(b):
		return false
	if b.has_meta(&"_ra2_3d_sold_anim"):
		return true
	var proxies = stage.get("_building_proxies")
	if not (proxies is Dictionary):
		return false
	var rec: Dictionary = (proxies as Dictionary).get(b.get_instance_id(), {})
	if rec.is_empty():
		return false
	var h: Dictionary = rec.get("ra2_3d", {})
	if h.is_empty():
		return false
	var root_n: Node3D = h.get("root")
	if root_n == null or not is_instance_valid(root_n):
		return false
	var stage_parent: Node3D = root_n.get_parent().get_parent() as Node3D if root_n.get_parent() != null else null
	if stage_parent == null or not is_instance_valid(stage_parent):
		return false
	b.set_meta(&"_ra2_3d_sold_anim", true)
	var gxf := root_n.global_transform
	root_n.get_parent().remove_child(root_n)
	stage_parent.add_child(root_n)
	root_n.global_transform = gxf
	# Mark proxy sold and hide 2D fallback quads so no legacy sprite flashes during the 3D sell dismantle
	rec["sold_anim"] = true
	if rec.has("quad") and is_instance_valid(rec.quad):
		rec.quad.visible = false
	if rec.has("tur_quad") and is_instance_valid(rec.tur_quad):
		rec.tur_quad.visible = false
	rec.erase("ra2_3d")
	rec.erase("native")
	# Hide fires, neons, decals & Tesla arcs/sparks cleanly during dismantle so nothing floats in midair
	for fnode in h.get("fire_nodes", []):
		if is_instance_valid(fnode):
			fnode.visible = false
			for fch in fnode.get_children():
				if fch is CPUParticles3D:
					(fch as CPUParticles3D).emitting = false
	for nentry in h.get("neons", []):
		var nn = nentry.get("node")
		if is_instance_valid(nn):
			nn.visible = false
	for dentry in h.get("decals", []):
		var dn = dentry.get("node")
		if is_instance_valid(dn):
			dn.visible = false
	var trig: Dictionary = h.get("tesla_rig", {})
	if not trig.is_empty():
		var t_im = trig.get("mesh")
		if t_im is ImmediateMesh:
			(t_im as ImmediateMesh).clear_surfaces()
		var t_node = trig.get("node")
		if is_instance_valid(t_node):
			t_node.visible = false
		for skey in ["sparks", "coil_sparks"]:
			var sp = trig.get(skey)
			if sp is CPUParticles3D and is_instance_valid(sp):
				(sp as CPUParticles3D).emitting = false
				(sp as CPUParticles3D).visible = false
	var all_mats: Array = []
	var mat = h.get("mat")
	if mat is ShaderMaterial:
		all_mats.append(mat)
	for em in h.get("extra_mats", []):
		if em is ShaderMaterial:
			all_mats.append(em)
	var start_bp := 1.0
	if b._buildup_play >= 0.0:
		start_bp = clampf(b._buildup_play / maxf(0.01, GameData.ra2_buildup_seconds()), 0.12, 1.0)
	elif b.under_construction:
		start_bp = clampf(b.build_elapsed / maxf(0.01, b.build_total), 0.12, 1.0)
	var sf := float(h.get("scale_factor", root_n.scale.x))
	var dur := maxf(0.28, 0.82 * start_bp)
	var tw := root_n.create_tween()
	tw.set_parallel(true)
	for sm: ShaderMaterial in all_mats:
		sm.set_shader_parameter("build_glow_col", Vector3(1.0, 0.72, 0.24))
		tw.tween_method(func(v: float) -> void:
			if is_instance_valid(sm):
				sm.set_shader_parameter("build_progress", v)
		, start_bp, 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# If selling an open NAMISL silo, swiftly retract the missile & close the blast doors as it dismantles!
	for ap in h.get("anim_parts", []):
		var anim: Dictionary = ap.get("anim", {})
		var holder: Node3D = ap.get("holder")
		var atype := str(anim.get("type", ""))
		if holder == null or not is_instance_valid(holder):
			continue
		if atype == "silo_missile":
			holder.visible = false
		elif atype == "silo_door":
			tw.tween_property(holder, "position", ap.base_pos as Vector3, dur * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(holder, "rotation:y", 0.0, dur * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root_n, "scale", Vector3(sf, sf * 0.14, sf), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root_n.queue_free)
	return true


## Fallback 3D sale proxy sync for legacy BuildingSaleFx nodes (keeps ra3_world_3d_stage.gd compile-safe).
static func sync_sale_proxy(rec: Dictionary, fx, stage, sim_dt: float = 0.0) -> bool:
	if fx == null or not is_instance_valid(fx) or stage == null:
		return false
	var bid := str(fx.get("building_id")) if fx.get("building_id") != null else ""
	if bid.is_empty() or not available(bid):
		return false
	var prog := clampf(float(fx.call("progress_01")), 0.0, 1.0) if fx.has_method("progress_01") else 0.0
	var existing: Dictionary = rec.get("ra2_3d", {})
	if existing.is_empty() or not is_instance_valid(existing.get("root")):
		var binder := func(mat: ShaderMaterial, scale_f: float) -> void:
			stage._bind_object_lighting(mat, scale_f)
		var hcol: Color = fx.house_color if fx.get("house_color") is Color else Color.WHITE
		var h := create_instance(bid, rec.root, hcol, stage.world_px_per_3d, binder)
		if h.is_empty():
			return false
		rec["ra2_3d"] = h
		existing = h
	rec.root.position = stage.world_2d_to_3d(fx.global_position, bool(fx.get("on_water")), 0.0)
	var hcol2: Color = fx.house_color if fx.get("house_color") is Color else Color.WHITE
	update_state(existing, sim_dt, hcol2, false, 0.0, prog)
	return true
