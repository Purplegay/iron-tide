class_name Ra3Wreck
extends Node2D
## Native COL geometry; SDK lifetime/sink parameters, cosmetic Godot motion.
const ROOT := "res://assets/ra3/mirage/native/"
const MAX_WRECKS := 24
const GRAVITY := 24.0 # Cosmetic Godot units/s², not a recovered SAGE constant.
const GROUND_DRAG := 4.0 # Cosmetic exponential damping, not native ContactTag friction.
static var dynamics: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ra3/wreck_dynamics.json")).profiles
static var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "wreck.json"))
static var meshes: Array[ArrayMesh] = []
static var expansion_meshes: Dictionary = {}
var model_source: Dictionary = source
var model_meshes: Array = []
var expansion_folder := ""
var dynamics_key := "mirage"
var death_age := 4.5
var motion_rng := RandomNumberGenerator.new()
var world
var viewport: SubViewport
var root: Node3D
var camera: Camera3D
var falling_ref: WeakRef
var falling_offset := Vector2.ZERO
var age := 0.0
var heading_angle := 0.0
var parts: Array[Dictionary] = []
var rect := Rect2(-64, -89, 128, 128)

const COLLAPSE := "res://assets/ra3/t1_soviet/collapse/"
static var building_sources := {}
var water_surface:=false
var pair_contacts:=0
var building_tint := Color.WHITE

static func spawn_building(b, cancelled_progress := -1.0) -> bool:
	var id: String = b.building_id
	var battle = b.battle
	if not is_instance_valid(battle) or not AssetIO.has_json(COLLAPSE+id+".json"): return false
	if DisplayServer.get_name()=="headless": return true
	var live: Array = battle.get_tree().get_nodes_in_group("ra3_wrecks").filter(func(n): return not n.is_queued_for_deletion() and battle.is_ancestor_of(n))
	for key in ([id,id+"_PLATFORM"] if b._on_water else [id]):
		if not AssetIO.has_json(COLLAPSE+key+".json"): continue
		if not building_sources.has(key): building_sources[key] = AssetIO.load_json(COLLAPSE+key+".json",{})
		if building_sources[key].get("pieces",[]).is_empty(): continue
		if live.size() >= MAX_WRECKS: live.pop_front().queue_free()
		var w := Ra3Wreck.new()
		w.world = battle
		w.expansion_folder = COLLAPSE
		w.model_source = building_sources[key]
		w.model_meshes = expansion_meshes.get_or_add(key,[])
		w.water_surface=b._on_water
		w.building_tint = b._col
		battle.effects_root.add_child(w)
		w.global_position = b.global_position
		w.add_to_group("ra3_wrecks")
		live.append(w)
		w._build(b.cnc4_world_angle(),Vector2.ZERO)
		if cancelled_progress >= 0.0:
			w._scatter_site(cancelled_progress)
	return true

# Break up the completed COL mesh before its first draw. Never display a finished
# structure over a partial scaffold or mutate the cached full-building asset.
func _scatter_site(progress: float) -> void:
	add_to_group("ra3_cancel_debris")
	model_source = model_source.duplicate()
	model_source.draw_delay = 0.78
	model_source.fade_seconds = 0.58
	var size := lerpf(0.24, 0.69, progress)
	for part in parts:
		part.node.scale = Vector3.ONE * size
		part.bounds = AABB(part.bounds.position * size, part.bounds.size * size)
		part.p.y *= progress * 0.65
		part.angles = random_direction(motion_rng) * 0.65
		part.v += Vector3(part.p.x, 0.0, part.p.z) * 0.55
	_process(0.0)

static func spawn(unit) -> Ra3Wreck:
	if (unit.unit_id != Ra3Mirage.ID and not Ra3Expansion.handles(unit) and not unit.data.has("soviet_ra3")) or DisplayServer.get_name() == "headless": return null
	var battle = unit._battle_world()
	if battle == null: return null
	return spawn_from(battle,unit.unit_id,unit.global_position,unit.hull_angle,unit.velocity)

static func spawn_from(battle, unit_id: String, point: Vector2, heading: float, velocity: Vector2, falling = null) -> Ra3Wreck:
	if DisplayServer.get_name()=="headless":return null
	var live: Array[Node] = battle.get_tree().get_nodes_in_group("ra3_wrecks").filter(func(n): return not n.is_queued_for_deletion() and battle.is_ancestor_of(n))
	if live.size() >= MAX_WRECKS: live[0].queue_free()
	var wreck := Ra3Wreck.new()
	wreck.model_meshes = meshes
	if unit_id in [Ra3Expansion.FUTURE,Ra3Expansion.HARBINGER] or unit_id=="R3REAPERTURRET" or GameData.get_unit(unit_id).has("soviet_ra3"):
		wreck.dynamics_key = "future" if unit_id == "R3FUTURE" else "harbinger"
		wreck.expansion_folder = "res://assets/ra3/expansion/" + ("future/" if unit_id == "R3FUTURE" else "harbinger/")
		if unit_id=="R3REAPERTURRET" or GameData.get_unit(unit_id).has("soviet_ra3"):wreck.expansion_folder="res://assets/ra3/soviet/"+unit_id+"/"
		wreck.model_source = JSON.parse_string(FileAccess.get_file_as_string(wreck.expansion_folder + "wreck.json"))
		if not expansion_meshes.has(unit_id): expansion_meshes[unit_id] = []
		wreck.model_meshes = expansion_meshes[unit_id]
	wreck.world = battle
	wreck.position = point
	if falling != null:wreck.falling_ref=weakref(falling)
	# Keep ownership local to the battle; never add a combatant/obstacle.
	battle.add_child(wreck)
	wreck.add_to_group("ra3_wrecks")
	wreck._build(heading, velocity)
	return wreck

static func spawn_custom_collapse(battle, folder: String, key: String, point: Vector2, heading: float, velocity: Vector2) -> Ra3Wreck:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(battle): return null
	var wreck_file := folder + "wreck.json"
	if not FileAccess.file_exists(wreck_file): return null
	var live: Array[Node] = battle.get_tree().get_nodes_in_group("ra3_wrecks").filter(func(n): return not n.is_queued_for_deletion() and battle.is_ancestor_of(n))
	if live.size() >= MAX_WRECKS: live[0].queue_free()
	var wreck := Ra3Wreck.new()
	wreck.expansion_folder = folder
	if not building_sources.has(key):
		building_sources[key] = JSON.parse_string(FileAccess.get_file_as_string(wreck_file))
	wreck.model_source = building_sources[key]
	if wreck.model_source == null or wreck.model_source.get("pieces", []).is_empty(): return null
	if not expansion_meshes.has(key): expansion_meshes[key] = []
	wreck.model_meshes = expansion_meshes[key]
	wreck.world = battle
	wreck.position = point
	wreck.water_surface = battle.in_water_world(point)
	battle.add_child(wreck)
	wreck.add_to_group("ra3_wrecks")
	wreck._build(heading, velocity)
	return wreck

static func clear(battle: Node) -> void:
	for node in battle.get_tree().get_nodes_in_group("ra3_wrecks"):
		if battle.is_ancestor_of(node): node.free()
	for node in battle.get_tree().get_nodes_in_group("ra3_audio_timers"):
		if battle.is_ancestor_of(node): node.free()

func _build(heading: float, velocity: Vector2) -> void:
	# Cosmetic randomness must not advance the combat/global RNG.
	motion_rng.randomize()
	var profile: Dictionary = model_source.get("profile",dynamics[dynamics_key])
	death_age = motion_rng.randf_range(float(profile.min_lifetime), float(profile.max_lifetime))
	viewport = SubViewport.new()
	viewport.size = Vector2i(768, 768)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	var space := Node3D.new()
	viewport.add_child(space)
	root = Node3D.new()
	space.add_child(root)
	heading_angle = heading
	root.rotation.y = Iso.eff_angle() - heading
	camera = Camera3D.new()
	space.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 170.666667
	camera.position = Vector3(0, 58, 86.60254)
	camera.rotation_degrees.x = -30
	# Same pixel/world scale and ground anchor as the living 96px model.
	# Larger capture area for random trajectories, unchanged pixel/world scale.
	rect.size = Vector2(256, 256)
	rect.position = -Vector2(128, 128 + 8 * sqrt(0.75) * 1.5) + Vector2(0, 19 * 0.35)
	preload("res://scripts/units/ra3_lighting.gd").install(space)
	var bodies: Dictionary = {}
	for i in model_source.pieces.size():
		var piece: Dictionary = model_source.pieces[i]
		if model_meshes.size() <= i: model_meshes.append(make_mesh(piece))
		if not bodies.has(piece.name):
			var body := Node3D.new()
			body.position = Ra3BoneAnimation.vector(piece.center)
			root.add_child(body)
			bodies[piece.name] = body
			var inherited := root.basis.inverse() * Vector3(velocity.x, 0, -velocity.y) * 0.05
			var motion := sample_motion(profile, piece, inherited, motion_rng)
			motion.node = body
			motion.bounds = model_meshes[i].get_aabb()
			parts.append(motion)
		else:
			for part: Dictionary in parts:
				if part.node == bodies[piece.name]:
					part.bounds = part.bounds.merge(model_meshes[i].get_aabb())
		var mesh := MeshInstance3D.new()
		mesh.mesh = model_meshes[i]
		if expansion_folder == COLLAPSE:
			var debris := ShaderMaterial.new()
			var part: Dictionary = piece.duplicate()
			part.native_material = {"shader":"BuildingsSoviet.fx"}
			preload("res://scripts/render/ra3_surface.gd").setup_ra3_surface(debris,part,COLLAPSE,building_tint)
			debris.set_shader_parameter("damaged",true)
			mesh.material_override = debris
			bodies[piece.name].add_child(mesh)
			continue
		var material := Ra3UnitModel._material(bool(piece.treads))
		if not piece.treads: material.set_shader_parameter("diffuse_map", load(ROOT + "burnt.png"))
		if piece.has("material"):
			material.set_shader_parameter("diffuse_map",load(expansion_folder+(str(piece.material.get("DiffuseTexture",piece.material.get("Texture_0","burnt.png"))) if piece.treads else "burnt.png")))
			for channel in ["NormalMap","SpecMap"]:
				if piece.material.has(channel):material.set_shader_parameter("normal_map" if channel=="NormalMap" else "surface_map",load(expansion_folder+str(piece.material[channel])))
		elif not expansion_folder.is_empty():
			var stem := "AUTreads" if piece.treads else ("AUFutureTank" if "future" in expansion_folder else "AUGunship")
			material.set_shader_parameter("diffuse_map", load(expansion_folder + (stem + ".png" if piece.treads else "burnt.png")))
			material.set_shader_parameter("normal_map", load(expansion_folder + stem + "_NRM.png"))
			material.set_shader_parameter("surface_map", load(expansion_folder + stem + "_SPM.png"))
		material.set_shader_parameter("house_color", Color("32363b"))
		mesh.material_override = material
		bodies[piece.name].add_child(mesh)
	if expansion_folder==COLLAPSE:
		for part in parts:start_debris(part,float(profile.bodies[String(part.name).to_upper()].mass))
	_process(0)

static func random_direction(rng: RandomNumberGenerator) -> Vector3:
	var y := rng.randf_range(-1.0, 1.0)
	var angle := rng.randf_range(0.0, TAU)
	var radius := sqrt(maxf(0.0, 1.0 - y * y))
	return Vector3(radius * cos(angle), y, radius * sin(angle))

static func sample_motion(profile: Dictionary, piece: Dictionary, inherited: Vector3, rng: RandomNumberGenerator) -> Dictionary:
	var body: Dictionary = profile.bodies[String(piece.name).to_upper()]
	var start := Ra3BoneAnimation.vector(piece.center)
	var radial_offset := Vector3(start.x, 0, start.z)
	# SDK: outward Explodiness + independent random FlingPerturbation per bone,
	# and random angular momentum from Spinniness. Conversion below is a bounded
	# Godot cosmetic adapter, not SAGE's impulse/inertia or OCL velocity solver.
	var weight := clampf(800.0 / float(body.mass), 0.5, 1.0)
	# Preserve model-scale radial separation. The old normalized direction plus
	# attenuations moved 30-unit pieces only 3-7 units: still assembled.
	# This positional expansion is an explicit Godot adapter, not recovered CPU.
	var perturb := random_direction(rng) * float(profile.fling_perturbation)
	var fling := radial_offset * float(profile.explodiness) * 0.5 + perturb
	fling.y = 9.0 + absf(perturb.y)
	var velocity := Vector3(fling.x * weight, fling.y, fling.z * weight) + inherited
	var spin := random_direction(rng) * float(body.spinniness) * weight * 0.2
	var flight := (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * GRAVITY * maxf(0.0, start.y - 0.2))) / GRAVITY
	return {"name":piece.name, "start":start, "velocity":velocity, "spin":spin, "flight_time":flight}

static func make_mesh(row: Dictionary) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in range(0, row.vertices.size(), 3):
		vertices.append(Vector3(row.vertices[i], row.vertices[i+1], row.vertices[i+2]))
		normals.append(Vector3(row.normals[i], row.normals[i+1], row.normals[i+2]).normalized())
	for i in range(0, row.uv.size(), 2): uv.append(Vector2(row.uv[i], row.uv[i+1]))
	var indices := PackedInt32Array()
	for i in range(0, row.indices.size(), 3): indices.append_array([int(row.indices[i]), int(row.indices[i+2]), int(row.indices[i+1])])
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if row.has("uv2"): preload("res://scripts/units/ra3_gunship_material.gd").attributes(arrays,row)
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var surface := SurfaceTool.new()
	surface.create_from(mesh, 0)
	surface.generate_tangents()
	return surface.commit()

static func debris_step(part: Dictionary, dt: float, water: bool) -> void:
	# Partition a long render frame at 60 Hz, independent of combat physics.
	var left := dt
	while left>0.000001:
		var h:=minf(left,1.0/60.0)
		left-=h
		var v:Vector3=part.v
		var omega:Vector3=part.omega
		var p:Vector3=part.p
		var rotation:Vector3=part.angles
		if water and part.contacts>0:
			v=v.lerp(Vector3.DOWN*7.0,1.0-exp(-4.5*h))
			omega*=exp(-3.0*h)
		else:
			v.y-=GRAVITY*h
		p+=v*h
		rotation+=omega*h
		var basis:=Basis.from_euler(rotation)
		var bounds:AABB=Transform3D(basis,Vector3.ZERO)*part.bounds
		part.rotated=bounds
		var floor_y:=0.2-bounds.position.y
		if p.y<=floor_y and (not water or part.contacts==0):
			p.y=floor_y
			if v.y<0.0:
				var impact:float=-v.y
				if water or impact>1.5:
					part.contacts+=1
				if water:
					v*=0.32
				else:
					var rebound:float=clampf(0.36/sqrt(part.inertia),0.12,0.45)
					v.y=impact*rebound if impact*rebound>1.0 else 0.0
					var drag:=exp(-GROUND_DRAG*h)
					v.x*=drag
					v.z*=drag
					omega*=drag
					if impact>1.5:
						v.x*=0.68
						v.z*=0.68
						omega=omega*0.55+Vector3(v.z,0,-v.x)*0.04/part.inertia
		part.p=p
		part.v=v
		part.angles=rotation
		part.omega=omega

static func left_first(a:Dictionary,b:Dictionary)->bool:
	return a.box.position.x<b.box.position.x

static func resolve_pair(a:Dictionary,b:Dictionary)->bool:
	var overlap:AABB=a.box.intersection(b.box)
	if not overlap.has_volume():return false
	var n:=Vector3.ZERO
	var axis:=overlap.size.min_axis_index()
	n[axis]=1.0 if b.box.get_center()[axis]>=a.box.get_center()[axis] else -1.0
	var wa:float=a.inv_mass
	var wb:float=b.inv_mass
	if axis==1:
		if n.y>0 and a.grounded:wa=0.0
		if n.y<0 and b.grounded:wb=0.0
	var total:=wa+wb
	if total<=0.0:return false
	# Limit correction on the first few frames when authored chunks interlock.
	var correction:=n*(clampf(overlap.size[axis]-0.025,0.0,0.65)*0.76/total)
	a.p-=correction*wa
	b.p+=correction*wb
	a.box.position-=correction*wa
	b.box.position+=correction*wb
	var point:=overlap.get_center()
	var ra:Vector3=point-a.p
	var rb:Vector3=point-b.p
	var relative:Vector3=b.v+b.omega.cross(rb)-a.v-a.omega.cross(ra)
	var approach:=relative.dot(n)
	if approach>=0.0:return true
	var denom:float=total+ra.cross(n).length_squared()*a.inv_moment+rb.cross(n).length_squared()*b.inv_moment
	var j:=-(1.22 if approach < -2.0 else 1.0)*approach/denom
	var tangent:=relative-n*approach
	var impulse:=n*j-(tangent/denom).limit_length(j*0.32)
	a.v-=impulse*wa
	b.v+=impulse*wb
	a.omega-=ra.cross(impulse)*a.inv_moment
	b.omega+=rb.cross(impulse)*b.inv_moment
	return true

static func step_chunks(chunks:Array,dt:float,water:bool)->int:
	var left:=dt
	var contacts:=0
	var order:Array=[]
	while left>0.000001:
		var h:=minf(left,1.0/60.0)
		left-=h
		order.clear()
		for part:Dictionary in chunks:
			debris_step(part,h,water)
			if water and part.contacts>0:continue
			var box:AABB=part.rotated
			box.position+=part.p
			part.grounded=box.position.y<=0.205
			# Inset loose corners of the rotated bounds on irregular fragments.
			var inset:=box.size*Vector3(0.12,0.025,0.12)
			part.box=AABB(box.position+inset,box.size-2.0*inset)
			order.append(part)
		order.sort_custom(left_first)
		for i in order.size():
			var a:Dictionary=order[i]
			for k in range(i+1,order.size()):
				var b:Dictionary=order[k]
				if b.box.position.x>a.box.end.x:break
				if resolve_pair(a,b):contacts+=1
	return contacts

static func start_debris(part:Dictionary,mass:float) -> void:
	var size:Vector3=part.bounds.size
	part.inv_mass=1.0/maxf(1.0,mass)
	part.inv_moment=6.0*part.inv_mass/maxf(1.0,size.length_squared())
	part.inertia=clampf(mass/800.0*size.length_squared()/600.0,0.45,4.0)
	part.p=part.start
	part.v=part.velocity
	part.omega=part.spin/part.inertia
	part.angles=Vector3.ZERO
	part.contacts=0

func opacity() -> float:
	return 1.0 - clampf((age - float(model_source.draw_delay)) / float(model_source.fade_seconds), 0, 1)

func _process(delta: float) -> void:
	if falling_ref != null:
		var shot=falling_ref.get_ref()
		if is_instance_valid(shot): position=shot.position
		if is_instance_valid(shot) and not shot.is_queued_for_deletion():
			position=shot.position
			var state: Dictionary=shot.splinters
			var altitude: float=preload("res://scripts/units/ra3_gunship_crash.gd").altitude(state)
			falling_offset=Vector2(0,-altitude*sqrt(0.75))
			root.rotation=Vector3(deg_to_rad(state.spin.x)*float(state.age),Iso.eff_angle()-heading_angle,deg_to_rad(state.spin.y)*float(state.age))
			for part in parts:part.node.position=part.start;part.node.rotation=Vector3.ZERO
			visible=world.position_visible_to("ally",position)
			z_index=DepthLayers.entity_z(position,world.map_size)+1
			viewport.render_target_update_mode=SubViewport.UPDATE_ONCE if visible else SubViewport.UPDATE_DISABLED
			_request_wreck_redraw();return
		falling_ref=null;falling_offset=Vector2.ZERO;age=0.0;root.rotation=Vector3.ZERO
	var step:float=BattleClock.native_visual_delta(delta) if expansion_folder == COLLAPSE else delta
	age+=step
	root.rotation.y = Iso.eff_angle() - heading_angle
	if age >= float(model_source.draw_delay) + float(model_source.fade_seconds):
		queue_free()
		return
	visible = is_instance_valid(world) and world.position_visible_to("ally", global_position)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if visible else SubViewport.UPDATE_DISABLED
	if expansion_folder==COLLAPSE:pair_contacts+=step_chunks(parts,step,water_surface)
	var half_size := 128.0
	for part: Dictionary in parts:
		var body: Node3D = part.node
		if expansion_folder==COLLAPSE:
			body.position=part.p
			body.rotation=part.angles
		else:
			var t := minf(age, float(part.flight_time))
			var grounded_time := maxf(0.0, age-float(part.flight_time))
			var motion_time := t+(1.0-exp(-GROUND_DRAG*grounded_time))/GROUND_DRAG
			body.rotation = part.spin * motion_time
			body.position = part.start + part.velocity * motion_time
			body.position.y = part.start.y + part.velocity.y*t - 0.5*GRAVITY*t*t
			# Conservative rotated mesh bounds keep settled pieces above ground.
			var rotated_bounds: AABB = Transform3D(body.basis, Vector3.ZERO) * part.bounds
			body.position.y = maxf(0.2 - rotated_bounds.position.y, body.position.y)
		body.position.y -= maxf(0, age - death_age - float(model_source.sink_delay)) * float(model_source.sink_rate)
		# Fit the dispersed geometry without changing its pixel/world scale or
		# silently clipping parts that have left the original vehicle rectangle.
		for corner in 8:
			var p: Vector3 = root.transform * (body.transform * part.bounds.get_endpoint(corner))
			half_size=maxf(half_size,maxf(absf(p.x*1.5),absf((p.z*0.5-(p.y-8.0)*sqrt(0.75))*1.5))+12.0)
	rect.size=Vector2.ONE*ceilf(half_size*2.0)
	rect.position=-rect.size*0.5-Vector2(0,8*sqrt(0.75)*1.5)+Vector2(0,19*0.35)
	camera.size=rect.size.y/1.5
	var capture_size:=clampi(ceili(rect.size.y*2.0/128.0)*128,768,1536)
	# Grow in coarse steps and never shrink during this wreck's short lifetime.
	if capture_size>viewport.size.y:viewport.size=Vector2i(capture_size,capture_size)
	z_index = DepthLayers.entity_z(global_position, world.map_size)
	_request_wreck_redraw()

func _request_wreck_redraw() -> void:
	if not Ra3World3DStage.is_active_for(world): queue_redraw()

func _draw() -> void:
	if viewport == null: return
	Iso.begin(self)
	draw_texture_rect(viewport.get_texture(), Rect2(rect.position+falling_offset,rect.size), false, Color(1,1,1,opacity()))
