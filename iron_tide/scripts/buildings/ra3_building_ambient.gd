extends RefCounted

# SDK ModelConditionState / ParticleSysBone. The factory's separate PARTICLES
# hierarchy has no mesh, so its two static W3D pivots use converted (x,z,-y).
const SITES := {
	"R3S_POWER": [["FXBone01", "glow"], ["FXBone01", "steam"]],
	"R3S_REACTOR": [["FXBone01", "glow"], ["FXBone01", "steam"], ["FXBone02", "glow"], ["FXBone02", "steam"], ["FXBone03", "glow"], ["FXBone03", "steam"]],
	"R3S_REF": [["FX_Smoke01", "smoke"], ["FX_Smoke02", "smoke"], ["FX_GLOW01", "glow"]],
	"R3S_FACT": [["FX_Smoke01", "smoke"], ["FX_Smoke02", "smoke"]]
}
const FACTORY := {"FX_Smoke01": Vector3(29.52125,89.2171,0.147324), "FX_Smoke02": Vector3(11.74369,89.2171,-0.172967)}
const TEXTURES := {"glow":"FXLenzflareHDR01", "steam":"FXFactorySteam01", "smoke":"FXFactorySmoke01"}
static var meshes := {}

static func _mesh(kind: String) -> QuadMesh:
	if meshes.has(kind):
		return meshes[kind]
	var glow := kind == "glow"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if glow else BaseMaterial3D.BLEND_MODE_MIX
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = load("res://assets/ra3/soviet/weapon_fx/%s.png" % TEXTURES[kind])
	if not glow:
		mat.particles_anim_h_frames = 6
		mat.particles_anim_v_frames = 6
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	mesh.material = mat
	meshes[kind] = mesh
	return mesh

static func _emitter(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.local_coords = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.mesh = _mesh(kind)
	p.gravity = Vector3.ZERO
	p.direction = Vector3.UP
	p.spread = 0.0
	if kind == "glow":
		p.amount = 1
		p.lifetime = 0.5
		p.scale_amount_min = 70.0
		p.scale_amount_max = 70.0
		# SovietPowerGlow, SAGE radians and 30 Hz angular speed.
		p.angle_min = rad_to_deg(1.0)
		p.angle_max = rad_to_deg(3.0)
		p.angular_velocity_min = rad_to_deg(-3.0)
		p.angular_velocity_max = rad_to_deg(3.0)
		var pulse := Gradient.new()
		pulse.offsets = PackedFloat32Array([0.0,0.1,1.0])
		var base := Color(1.0,0.501961,0.25098)
		pulse.colors = PackedColorArray([base,Color(0.94902,0.482353,0.258824),base])
		p.color_ramp = pulse
		p.color = Color(1,1,1,0.85)
	else:
		var steam := kind == "steam"
		p.amount = 50 if steam else 100
		p.lifetime = 5.0 if steam else 100.0 / 30.0
		p.lifetime_randomness = 70.0 / 150.0 if steam else 0.4
		p.angle_min = rad_to_deg(-0.5)
		p.angle_max = rad_to_deg(0.5)
		if not steam:
			p.gravity.y = -0.01 * 30.0 * 30.0
		p.initial_velocity_min = 30.0
		p.initial_velocity_max = 30.0
		p.scale_amount_min = 10.0 if steam else 7.0
		p.scale_amount_max = 30.0 if steam else 12.0
		p.anim_offset_max = 1.0 if steam else 0.0
		p.anim_speed_max = 0.001 if steam else 0.4
		p.anim_speed_min = p.anim_speed_max
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0,0.1,0.29,0.5,1.0])
		if steam:
			ramp.colors = PackedColorArray([Color(0.78,0.47,0,0),Color(0.145,0.145,0.145,0.34),Color(0.19,0.19,0.19,1),Color(0.18,0.18,0.18,0.5),Color(0.16,0.16,0.16,0)])
		else:
			ramp.offsets = PackedFloat32Array([0.0,0.09,1.0])
			ramp.colors = PackedColorArray([Color(1,1,1,0),Color(1,1,1,0.5),Color(1,1,1,0)])
		p.color_ramp = ramp
	return p

static func sync(rec: Dictionary, b, model, producing := false) -> void:
	var id: String = b.building_id
	if not SITES.has(id): return
	var body: Node3D = rec.native
	var group := body.get_node_or_null("AmbientFX") as Node3D
	var active: bool = not b._power_warning_visible and b.hp > 0 and not b.under_construction and b._cnc4_unpack_left <= 0 and model._buildup_left <= 0 and model._repack_left <= 0
	if not active:
		if group: group.hide()
		if body.has_node("ProductionFX"): body.get_node("ProductionFX").hide()
		return
	if not group:
		group = Node3D.new()
		group.name = "AmbientFX"
		body.add_child(group)
		for site in SITES[id]:
			var p := _emitter(site[1])
			p.name = site[0] + "_" + site[1]
			group.add_child(p)
			if id == "R3S_FACT":
				p.position = FACTORY[site[0]]
			else:
				var bone: int = model.rig.find_bone(site[0])
				assert(bone >= 0, id + " missing " + site[0])
				if bone < 0:
					p.hide()
					continue
				p.position = model.rig.get_bone_global_pose(bone).origin
				if site[1] == "glow":
					p.position.y += 5.0 # SovietPowerGlow cylinder offset, SAGE Z -> Godot Y.
	group.show()
	# The damage draw replaces these ambient layers. The small reactor keeps its main draw.
	var damaged: bool = model._dmg_active and id != "R3S_POWER"
	group.visible = not damaged or (id == "R3S_FACT" and b.hp > b.max_hp * 0.25)
	if id == "R3S_FACT":
		group.get_child(1).visible = not damaged
		# ACTIVELY_CONSTRUCTING uses the LIGHTS rig, independent of the idle draw.
		var extra := body.get_node_or_null("ProductionFX") as Node3D
		if producing and not extra:
			extra = Node3D.new()
			extra.name = "ProductionFX"
			body.add_child(extra)
			for pivot in [Vector3(11.80643,92.28038,-0.031427), Vector3(29.42157,92.28038,0.015052)]:
				var smoke := _emitter("smoke")
				smoke.position = pivot
				extra.add_child(smoke)
		if extra: extra.visible = producing

