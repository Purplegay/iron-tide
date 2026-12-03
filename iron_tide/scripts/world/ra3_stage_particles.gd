extends RefCounted
## Only the perspective stage consumes these SDK draw declarations.
const WET=1
const MOVE=2
const ACCEL=4
const HURT=8
const SEVERE=16
const BUILD=32
const SOLD=64
const FROST=128
const DEAD=256
const SHOCK=512
const BURN=1024
const RADIATION=2048
const ENTER=4096
const EXIT=8192
const STUN=16384
const FIRE=32768
const MODE=65536
const SELECTED=131072
const LAUNCH=262144
const DEPLOY=524288
const SPLAT=1048576
const ROOT="res://assets/ra3/"
static var bank: Dictionary = AssetIO.load_json("res://data/ra3_stage_particles.json",{})
static var meshes := {}
static var plans := {}
static var variants := {}

static func setup() -> void:
	if not plans.is_empty(): return
	for id in bank.objects:
		var obj: Dictionary = bank.objects[id]
		if obj.rules.is_empty(): continue
		var mask := 0
		var rows := []
		var seen := {}
		for r in obj.rules:
			var key: String = r[2] + "/" + str(r[3])
			var sig := str(r[0]) + ":" + str(r[1]) + key
			if seen.has(sig): continue
			seen[sig] = true
			var pos: Variant = r[3]
			if pos is Array: pos = Vector3(pos[0],pos[1],pos[2])
			var need := int(r[0])
			var reject := int(r[1])
			mask |= need | reject
			rows.append([need,reject,r[2],pos,key])
		plans[id] = {"mask":mask,"rows":rows}

static func owns_damage(id: String, hp: float, maximum: float) -> bool:
	setup()
	return plans.has(id) and (int(plans[id].mask) & damage(hp,maximum)) != 0

static func mesh_for(fx: String) -> Mesh:
	if meshes.has(fx): return meshes[fx]
	var spec: Array = bank.recipes[fx]
	if fx == "Allied_DogStun01":
		meshes[fx] = load(ROOT+spec[0])
		return meshes[fx]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = load(ROOT+spec[0])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	if spec[7] in ["wave","ground"]:
		quad.orientation = PlaneMesh.FACE_Y
	else:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.particles_anim_h_frames = int(spec[1])
		m.particles_anim_v_frames = int(spec[2])
	if spec[7] in ["light","spark"]: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = m
	meshes[fx] = quad
	return quad

static func make(fx: String) -> Node3D:
	var spec: Array = bank.recipes[fx]
	if fx == "Allied_DogStun01":
		var icon := MeshInstance3D.new()
		icon.mesh = mesh_for(fx)
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return icon
	var p := CPUParticles3D.new()
	p.mesh = mesh_for(fx)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.local_coords = true
	p.gravity = Vector3.ZERO
	p.direction = Vector3.UP
	p.spread = 22
	var life := clampf(float(spec[5])/30.0,0.12,3.0)
	p.lifetime = life
	p.amount = clampi(ceili(life * 30.0 / maxf(1.0,float(spec[6]))),1,12)
	p.scale_amount_min = clampf(float(spec[3]),0.5,42)
	p.scale_amount_max = clampf(float(spec[4]),p.scale_amount_min,65)
	p.initial_velocity_max = 13
	p.initial_velocity_min = 6
	p.anim_speed_min = 0.85
	p.anim_speed_max = 1.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0,0.12,0.55,1])
	fade.colors = PackedColorArray([Color(1,1,1,0),Color.WHITE,Color(1,1,1,0.7),Color(1,1,1,0)])
	p.color_ramp = fade
	match spec[7]:
		"wave","ground":
			p.color = Color(0.75,0.94,1,0.48)
			p.initial_velocity_min = 0
			p.initial_velocity_max = 0
			p.amount = 3
			var expansion := Curve.new()
			expansion.add_point(Vector2(0,0.18))
			expansion.add_point(Vector2(1,1))
			p.scale_amount_curve = expansion
			if spec[7] == "wave":
				var width := clampf(float(spec[3])*2.0 + float(spec[4])*0.7,14,100)
				p.scale_amount_min = width
				p.scale_amount_max = width
				if not "Idle" in fx and not "Helicopter" in fx:
					p.direction = Vector3.LEFT
					p.spread = 0
					p.initial_velocity_max = 24
					p.initial_velocity_min = 20
		"water":
			p.color = Color(0.74,0.91,1,0.56)
			p.spread = 55
			p.gravity = Vector3.DOWN*15
		"spark":
			p.color = Color(1,0.69,0.28)
			p.spread = 82
			p.initial_velocity_max = 38
			p.gravity = Vector3.DOWN*52
		"smoke":
			p.color = Color(0.31,0.30,0.29,0.65)
			if fx.begins_with("Con_"): p.color = Color(0.76,0.67,0.53,0.5)
			if "Frozen" in fx: p.color = Color(0.68,0.9,1,0.65)
			if "Exhaust" in fx: p.direction = Vector3(-1,0.5,0).normalized()
		_:
			p.color = Color(1,0.64,0.24,0.8)
			if "Tesla" in fx or "Stun" in fx: p.color = Color(0.57,0.86,1,0.95)
			if "Con_" in fx or "Flashes" in fx:
				p.scale_amount_min = 8
				p.scale_amount_max = 25
				p.color = Color(1,0.85,0.62,0.8)
	if "Radiation" in fx: p.color = Color(0.4,1,0.14,0.78)
	if fx.begins_with("Con_") or "Buildup" in fx or "Frozen" in fx:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(26,3,26)
	return p

static func matches(id: String, state: int) -> Array:
	var plan: Dictionary = plans[id]
	var bits: int = state & int(plan.mask)
	if not variants.has(id): variants[id] = {}
	var cache: Dictionary = variants[id]
	if cache.has(bits): return cache[bits]
	var selected := {}
	for row in plan.rows:
		if (bits & int(row[0])) != int(row[0]) or (bits & int(row[1])) != 0: continue
		selected[row[4]] = row
	var values := selected.values()
	if cache.size() < 128: cache[bits] = values
	return values

static func clear(rec: Dictionary) -> void:
	if rec.has("sdk_fx"):
		for slot in rec.sdk_fx.values():
			if is_instance_valid(slot[0]):
				slot[0].hide()
				slot[0].queue_free()
		rec.erase("sdk_fx")
	rec.erase("sdk_bits")
	rec.erase("sdk_body")
	rec.erase("sdk_water")
	rec.erase("sdk_shore")
	rec.erase("sdk_speed")
	rec.erase("sdk_accel")
	rec.erase("sdk_snipe")

static func apply(rec: Dictionary, body: Node3D, rig: Skeleton3D, id: String, state: int, dt: float, height := 0.0, progress := 0.5) -> void:
	var bits: int = state & int(plans[id].mask)
	if rec.get("sdk_body",0) != body.get_instance_id():
		if rec.has("sdk_body"): clear(rec)
		rec.sdk_body = body.get_instance_id()
	if rec.get("sdk_bits",-1) != bits:
		rec.sdk_bits = bits
		var old: Dictionary = rec.get("sdk_fx",{})
		var active := {}
		for row in matches(id,bits):
			var key: String = row[4]
			if old.has(key):
				active[key] = old[key]
				old.erase(key)
				continue
			var node := make(row[2])
			var bone := -1
			if row[3] is String and not row[3].is_empty():
				bone = rig.find_bone(row[3])
				if bone < 0: node.free(); continue
			if row[3] is Vector3: node.position = row[3]
			body.add_child(node)
			active[key] = [node,bone,row[2],bank.recipes[row[2]][7]]
		for slot in old.values():
			slot[0].hide()
			slot[0].queue_free()
		rec.sdk_fx = active
	for slot in rec.sdk_fx.values():
		var node: Node3D = slot[0]
		var fx: String = slot[2]
		if slot[1] >= 0: node.position = rig.get_bone_global_pose(slot[1]).origin
		elif slot[3] == "wave" or slot[3] == "water":
			node.position.y = height + 0.6
		elif fx.begins_with("Allied_DogStun"):
			node.position.y = 20
		elif fx.begins_with("Con_") or "Buildup" in fx or "SparksSeed" in fx:
			node.position.y = 3.0 + 36.0 * progress
		elif "Frozen" in fx: node.position.y = 20
		if node is CPUParticles3D:
			node.speed_scale = 1.0 if dt > 0 else 0.0
		else: node.rotate_y(dt * 4.0)

static func damage(hp: float, maximum: float) -> int:
	var ratio := hp/maxf(maximum,1.0)
	return SEVERE if ratio <= 0.28 else (HURT if ratio <= 0.5 else 0)

static func building(rec: Dictionary, b, model, dt: float) -> void:
	setup()
	var id: String = b.building_id
	if not plans.has(id): return
	if b.hp <= 0:
		clear(rec)
		return
	var constructing: bool = b.under_construction or model._buildup_left > 0 or b._cnc4_unpack_left > 0
	var state := BUILD if constructing else damage(b.hp,b.max_hp)
	var progress := 0.5
	if constructing:
		if b.under_construction: progress = clampf(b.build_elapsed/maxf(b.build_total,0.01),0,1)
		elif b._cnc4_unpack_left > 0: progress = 1.0 - b._cnc4_unpack_left/maxf(0.01,b._cnc4_unpack_total)
		else: progress = 1.0 - model._buildup_left/maxf(model._buildup_duration,0.01)
		if preload("res://scripts/buildings/ra3_soviet_layers.gd").on_water(b): state |= WET
	if AlliedAbilities.frozen(b): state |= FROST
	if id == "R3S_VAC" and model.vac_launch >= 0: state |= LAUNCH
	apply(rec,rec.native,model.rig,id,state,dt,0,progress)

static func sale(rec: Dictionary, fx, dt: float) -> void:
	setup()
	if not plans.has(fx.building_id) or fx.collapsing: return
	rec.root.visible = fx.world.position_visible_to("ally",fx.global_position)
	if not rec.root.visible:
		clear(rec)
		return
	apply(rec,rec.native,fx.model.rig,fx.building_id,SOLD | (WET if fx.wet else 0),dt,0,fx.progress)

static func movement(rec: Dictionary, wet: bool, speed: float, dt: float) -> int:
	var state := WET if wet else 0
	if speed > 1: state |= MOVE
	if dt > 0:
		if wet != rec.get("sdk_water",wet): rec.sdk_shore = 0.56
		rec.sdk_water = wet
		if speed > float(rec.get("sdk_speed",0.0)) + 0.1: rec.sdk_accel = 0.32
		rec.sdk_speed = speed
		if rec.get("sdk_accel",0.0)>0:
			state |= ACCEL
			rec.sdk_accel -= dt
		if rec.get("sdk_shore",0.0)>0:
			state |= ENTER if wet else EXIT
			rec.sdk_shore -= dt
	elif rec.has("sdk_bits"):
		state |= int(rec.sdk_bits) & (ENTER|EXIT|ACCEL)
	return state

static func unit(rec: Dictionary, u, body: Node3D, model, stage, dt: float) -> void:
	setup()
	var id: String = u.unit_id
	if not plans.has(id): return
	if u.hp <= 0 or (id == "R3REAPER" and u.special.get("walker_deployed",false)):
		clear(rec)
		return
	var mask: int = plans[id].mask
	var state := damage(u.hp,u.max_hp)
	var height := 0.0
	if mask & (MOVE|ACCEL|WET|ENTER|EXIT):
		var wet: bool = (mask & WET) != 0 and stage.battle.in_water_world(u.global_position)
		state |= movement(rec,wet,u.velocity.length(),dt)
		if wet and u.is_air:
			height = body.to_local(Vector3(body.global_position.x,stage.water_y_3d,body.global_position.z)).y
	if u._stun_timer > 0: state |= STUN
	if u._muzzle > 0 or u.special.has("bomb_target"): state |= FIRE
	if u.selected: state |= SELECTED
	if u.special.get("t1_mode",false) or u.special.has("nitrous"): state |= MODE
	if u.special.has("t1_roar"): state |= LAUNCH
	if rec.get("sdk_snipe",0.0) > 0:
		state |= MODE
		rec.sdk_snipe -= dt
	if mask & FROST and AlliedAbilities.frozen(u): state |= FROST
	apply(rec,body,model.rig,id,state,dt,height)

static func death(rec: Dictionary, fx, rig: Skeleton3D, dt: float) -> void:
	setup()
	if not plans.has(fx._uid): return
	if fx._age >= fx._anim_dur * 0.8:
		clear(rec)
		return
	var state := DEAD
	if fx._in_water: state |= WET
	if fx._death_kind == 5: state |= SHOCK
	if fx._death_kind == 4: state |= BURN
	if fx._death_kind == 7: state |= RADIATION
	if fx._death_kind in [2,3,8] or fx._sdk_crush: state |= SPLAT
	if fx._sdk_mode: state |= MODE
	apply(rec,rec.body,rig,fx._uid,state,dt)

