extends RefCounted
## Local hero-only light spill. Stage proxies own these meshes, never the preview rig.
const SHADER := preload("res://shaders/hero_neon_glow.gdshader")
const TINT := {
	"htnk": Vector3(1.0, 0.165, 0.012), "mtnk": Vector3(0.015, 0.64, 1.0),
	"ttnk": Vector3(0.49, 0.085, 1.0), "tnkd": Vector3(0.01, 0.86, 1.0),
	"orca": Vector3(0.06, 0.46, 1.0), "fv": Vector3(0.01, 1.0, 0.78),
	"harv": Vector3(1.0, 0.34, 0.012), "sentinel": Vector3(0.02, 0.56, 1.0),
	"ember": Vector3(1.0, 0.22, 0.018), "boris": Vector3(1.0, 0.045, 0.015),
	"tanya": Vector3(0.04, 0.92, 1.0), "sparkcore": Vector3(1.0, 0.43, 0.015)
}

# Coordinates in the corresponding gear mesh, before animated bone transforms.
const GEAR := {
	"sentinel": [[Vector3(-1.1, 4.7, -3.1), 2.45, 0.0], [Vector3(-1.1, 4.7, 3.1), 2.45, 0.0]],
	"ember": [[Vector3(-2.4, 4.3, -2.2), 2.8, 0.0], [Vector3(-2.4, 4.3, 2.2), 2.8, 0.0]],
	"boris": [[Vector3(-1.9, 6.2, 1.0), 2.65, 0.0]],
	"tanya": [[Vector3(-0.45, 2.1, -2.1), 1.9, 0.28], [Vector3(-0.45, 2.1, 2.1), 1.9, 0.28]],
	"sparkcore": [[Vector3(-2.6, 3.7, -1.55), 2.3, 0.0], [Vector3(-2.6, 3.7, 1.55), 2.3, 0.0]]
}

static func _batch(parent: Node3D, material: ShaderMaterial, points: Array) -> void:
	if points.is_empty(): return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bounds := AABB(points[0][0], Vector3.ZERO)
	for point in points:
		var pos: Vector3 = point[0]
		var extent := Vector3.ONE * (float(point[1]) * 1.65 + float(point[2]))
		bounds = bounds.expand(pos - extent).expand(pos + extent)
		for uv in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			st.set_uv(uv)
			st.set_uv2(Vector2(point[1], point[2]))
			st.add_vertex(pos)
	var glow := MeshInstance3D.new()
	glow.name = "HeroNeon"
	glow.mesh = st.commit()
	glow.custom_aabb = bounds
	glow.material_override = material
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glow)

static func mount(rec: Dictionary, model) -> void:
	var key: String = model.vehicle_key if model is HeroVehicle3DModel else model.hero_key
	if not TINT.has(key): return
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("neon_tint", TINT[key])
	rec.neon = mat
	rec.neon_cooldowns = {}
	rec.neon_flash = -1.0
	if model is Ra3HeroInfantryModel:
		for pair in rec.vehicle_parts:
			var mesh := pair[1] as MeshInstance3D
			if mesh == null or not mesh.material_override is ShaderMaterial: continue
			var patch = mesh.material_override.get_shader_parameter("patch_id")
			if patch is int and patch > 0:
				_batch(mesh, mat, GEAR[key])
				return
		rec.erase("neon")
		return
	var anchors: Dictionary = model.manifest.anchors
	var points := []
	match key:
		"htnk":
			for pair in rec.vehicle_parts:
				if pair[0] == model.turret_root:
					var vents := []
					for name in ["stack_l", "stack_r"]:
						vents.append([model._vec3(anchors[name]) - model.turret_root.position + Vector3.UP * 0.45, 6.8, 0.0])
					_batch(pair[1], mat, vents)
					break
			for side in [-1, 1]:
				for x in [-12.0, 0.0, 12.0]:
					points.append([Vector3(x, 9.1, side * 18.35), 3.55, 2.65])
		"mtnk":
			for name in ["thruster_l", "thruster_r"]:
				points.append([model._vec3(anchors[name]) - Vector3.RIGHT * 1.1, 7.6, 1.4])
			for side in [-1, 1]:
				for x in [-12.0, -1.0, 10.0]:
					points.append([Vector3(x, 9.1, side * 16.7), 3.4, 2.3])
		"orca":
			for name in ["nozzle_l", "nozzle_r"]:
				points.append([model._vec3(anchors[name]) - Vector3.RIGHT * 1.7, 7.4, 1.4])
			for name in ["wingtip_l", "wingtip_r"]:
				points.append([model._vec3(anchors[name]) + Vector3.UP, 3.8, 0.0])
		"tnkd":
			points.append([model._vec3(anchors.optic) + Vector3.UP * 0.3, 5.8, 0.0])
			points.append([model._vec3(anchors.muzzle) + Vector3.RIGHT * 0.4, 5.0, 0.0])
		"harv":
			points.append([model._vec3(anchors.claw_tip) + Vector3.UP, 6.8, 0.0])
			for side in [-1, 1]:
				points.append([Vector3(-8, 14.5, side * 18.9), 4.8, 4.2])
				points.append([Vector3(28.6, 11.5, side * 12.5), 4.8, 0.0])
		"fv":
			# The baked front fascia extends beyond the original cone anchors.
			for side in [-1, 1]:
				points.append([Vector3(28.6, 10.2, side * 9.6), 5.2, 0.0])
			var prism := ShaderMaterial.new()
			prism.shader = SHADER
			prism.set_shader_parameter("neon_tint", TINT[key])
			rec.neon_prism = prism
			_batch(rec.vehicle, prism, [[model._vec3(anchors.mirror_center) + Vector3.UP * 2.0, 8.5, 0.0]])
		"ttnk":
			for xyz in anchors.electrodes:
				points.append([model._vec3(xyz) + Vector3.UP * 0.3, 5.8, 0.0])
	_batch(rec.vehicle, mat, points)

static func sync(rec: Dictionary, u: Unit, model) -> void:
	var offline: bool = u._dead or u.special.has("hero_wreck")
	var now: float = model._clock
	var cds: Dictionary = rec.neon_cooldowns
	# A cooldown rising edge also catches instant casts. Never change the gameplay timer.
	var boost: bool = u._muzzle > 0.0 or u._fire_anim_time >= 0.0
	for ab: Ability in u.skills:
		if ab == null: continue
		boost = boost or ab.active_left > 0.0
		if ab.cd_left > float(cds.get(ab.id, ab.cd_left)) + 0.001:
			rec.neon_flash = now
		cds[ab.id] = ab.cd_left
	match u.unit_id:
		"TTNK":
			var coil: Dictionary = u.special.get("leizhu", {})
			offline = offline or float(coil.get("shutdown_left", 0.0)) > 0.0
			boost = boost or bool(coil.get("power_active", false))
		"FV":
			var projecting := float(u.special.get("convoy", {}).get("projection_cd", 0.0)) > 12.0
			rec.neon_prism.set_shader_parameter("energy", 1.0 if projecting and not offline else 0.0)
			boost = boost or projecting
		"HARV":
			var convoy: Dictionary = u.special.get("convoy", {})
			boost = boost or convoy.has("press") or convoy.has("press_recoil")
		"TNKD": boost = boost or bool(u.special.get("tungsten", {}).get("gauge_ready", false))
		"TERROR": boost = boost or float(u.special.get("sparkcore", {}).get("dash_left", 0.0)) > 0.0
		"ORCA": boost = boost or u.velocity.length_squared() > 10000.0
	var pulse := 0.66 + 0.12 * sin(now * 2.8 + float(u.get_instance_id() % 17) * 0.37)
	if rec.neon_flash >= 0.0:
		var elapsed := fposmod(now - float(rec.neon_flash), 600.0)
		if elapsed >= 0.48 or offline:
			rec.neon_flash = -1.0
		else:
			pulse = lerpf(1.0, pulse, smoothstep(0.10, 0.48, elapsed))
	rec.neon.set_shader_parameter("energy", 0.0 if offline else (1.0 if boost else pulse))
