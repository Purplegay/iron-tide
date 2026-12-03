extends Node3D
## SDK ParticleSysBone on the native perspective proxy, outside its outline meshes.
const SITES := {
	"R3S_AKULA": [["IdleFX01","idle"],["IdleFX02","idle"],["Propeller01","moving"],["Propeller02","moving"]],
	"R3S_BIKE": [["Molotov","flame"]],
	"R3S_DESOL": [["NONE","cloud"]],
	"R3S_RAY": [["FX_Weapon_01","arc"],["FX_Weapon_02","arc"]],
	"R3S_MIG": [["FX_bone1","trail"],["FX_bone2","trail"]]
}
# FX_MigBones is a separate meshless W3D hierarchy. Converted from (x,y,z) to (x,z,-y).
const WINGS := [Vector3(-17.60237,2.92515,-16.95634), Vector3(-17.60237,2.92515,16.63402)]
# texture, size range, lifetime, count, tint, atlas width
const SPECS := {
	"smoke": ["mirage/damage/FXFire02",6,10,1.17,8,Color(0.3,0.3,0.32,0.65),6],
	"fire": ["mirage/damage/FXFireScroll3",5,10,0.67,7,Color(1,0.66,0.3),1],
	"embers": ["mirage/damage/FXFireGrid",4,10,0.33,4,Color(1,0.7,0.32),4],
	"shock": ["soviet/tank_fx/FXLightningHitMJ01",5,15,0.1,3,Color(0.6,0.85,1),1],
	"stars": ["yuriko/powers/FXStreak",3,6,0.33,5,Color(1,0.9,0.46),1],
	"bite": ["yuriko/powers/FXStreak",1,3,0.5,10,Color(1,0.72,0.3),1],
	"flash": ["soviet/weapon_fx/FXLenzFlare04",10,25,0.5,2,Color(1,0.52,0.15,0.75),1],
	"splash": ["soviet/weapon_fx/FXWaterFall",8,20,1.0,8,Color(0.8,0.95,1,0.6),1],
	"charge": ["t1_soviet/FXIonLightning01",3,5,0.33,4,Color(0.56,0.87,1),1],
	"surge": ["soviet/tank_fx/FXLightningHitMJ01",16,40,1.33,3,Color(0.64,0.88,1),1],
	"idle": ["soviet/weapon_fx/FXBubbles",5,5,3.33,12,Color(0.7,0.92,1,0.65),1],
	"moving": ["soviet/weapon_fx/FXBubbles",5,15,1.67,32,Color(0.75,0.94,1,0.58),1],
	"flame": ["uprising_molotov/fx/FXFireScroll",3,5,0.5,12,Color(1,0.64,0.25),4],
	"cloud": ["soviet/weapon_fx/FXIonCannonFire",15,25,1.333,6,Color(0.45,0.93,0.18,0.34),4],
	"arc": ["chronicles_animated/_fx/FXLightningHitMJ01",5,15,1.67,1,Color(0.55,0.8,1),1]
}
static var meshes := {}
var bones: Array[int] = []
var paths: Array = [[],[]]
var clock := 0.0

static func _particle(kind: String) -> CPUParticles3D:
	var spec: Array = SPECS[kind]
	if not meshes.has(kind):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.billboard_keep_scale = true
		mat.vertex_color_use_as_albedo = true
		mat.particles_anim_h_frames = spec[6]
		mat.particles_anim_v_frames = spec[6]
		mat.albedo_texture = load("res://assets/ra3/%s.%s" % [spec[0], "res" if kind == "charge" else "png"])
		if kind in ["flame","arc","fire","embers","shock","stars","bite","flash","charge","surge"]: mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		quad.material = mat
		meshes[kind] = quad
	var p := CPUParticles3D.new()
	p.mesh = meshes[kind]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = spec[4]
	p.lifetime = spec[3]
	p.scale_amount_min = spec[1]
	p.scale_amount_max = spec[2]
	p.color = spec[5]
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = 18.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_max = 0.0 if kind == "arc" else 9.0
	p.initial_velocity_min = p.initial_velocity_max * 0.6
	p.anim_speed_max = 0.5 if kind == "flame" else 0.2
	p.anim_speed_min = p.anim_speed_max
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0,0.04,0.06,1] if kind == "arc" else [0,0.12,0.55,1])
	ramp.colors = PackedColorArray([Color.WHITE,Color.WHITE,Color.TRANSPARENT,Color.TRANSPARENT] if kind == "arc" else [Color.TRANSPARENT,Color.WHITE,Color.WHITE,Color.TRANSPARENT])
	p.color_ramp = ramp
	return p

func mount(id: String, rig: Skeleton3D) -> void:
	name = "UnitAmbient"
	for site in SITES[id]:
		var node: Node3D
		if site[1] == "trail":
			var strip := MeshInstance3D.new()
			strip.mesh = ImmediateMesh.new()
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.vertex_color_use_as_albedo = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.albedo_texture = load("res://assets/ra3/expansion/fx/FXMissileStreak.png")
			strip.material_override = mat
			node = strip
			bones.append(-1)
		else:
			node = _particle(site[1])
			var index := rig.find_bone(site[0]) if site[0] != "NONE" else -1
			assert(index >= 0 or site[0] == "NONE")
			bones.append(index)
		node.name = site[0]
		add_child(node)

func reset_trails() -> void:
	for i in 2:
		paths[i].clear()
		get_child(i).mesh.clear_surfaces()

func _trail(i: int, returning: bool) -> void:
	var points: Array = paths[i]
	var pos := to_global(WINGS[i])
	var strip: ImmediateMesh = get_child(i).mesh
	strip.clear_surfaces()
	if not points.is_empty() and to_local(points.back()[0]).distance_to(WINGS[i]) > 120.0:
		points.clear()
	while not points.is_empty() and clock - points.front()[1] > 0.5:
		points.pop_front()
	if points.is_empty() or clock - points.back()[1] >= 1.0 / 60.0:
		points.append([pos,clock])
	if points.size() < 2: return
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for j in points.size():
		var age: float = (clock - points[j][1]) * 2.0
		var local := to_local(points[j][0])
		strip.surface_set_color(Color(1,1,1,0.7*(1.0-age)))
		for side in 2:
			strip.surface_set_uv(Vector2(1.0-age,side))
			strip.surface_add_vertex(local + Vector3.BACK * (float(side)-0.5) * (5.0 if returning else 1.0))
	strip.surface_end()

func update_pose(u, rig: Skeleton3D, dt: float, frozen: bool) -> void:
	var moving: bool = u.velocity.length_squared() > 1.0
	var healthy: bool = u.hp > 0.5 * u.max_hp
	var id: String = u.unit_id
	visible = u.hp > 0 and not frozen
	if id == "R3S_MIG":
		visible = visible and u.logistics.air_lift > 0.1
		if not visible:
			reset_trails()
		elif dt > 0:
			clock += dt
			for i in 2: _trail(i, u.logistics.air_state == "returning")
		return
	if id == "R3S_BIKE": visible = visible and not u.special.get("t1_mode",false)
	if id == "R3S_DESOL": visible = visible and u._stun_timer <= 0
	if id == "R3S_RAY": visible = visible and healthy
	for i in bones.size():
		var p := get_child(i) as CPUParticles3D
		var active := visible
		if id == "R3S_AKULA": active = active and (moving if i >= 2 else healthy)
		p.visible = active
		p.speed_scale = 1.0 if active and dt > 0 else 0.0
		if active and bones[i] >= 0:
			p.position = rig.get_bone_global_pose(bones[i]).origin

