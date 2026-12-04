extends RefCounted
## 三维地图专用。采样的是弹体真实舞台位置，不能重新投影等距地图的美术偏移。
const NativeFx = preload("res://scripts/render/native_fx.gd")
const Visual = preload("res://scripts/units/projectile_visual.gd")
const Tail = preload("res://scripts/units/projectile_tail.gd")
const Look = preload("res://scripts/core/weapon_look.gd")
const Signature = preload("res://scripts/core/yr_signature_fx.gd")
const Blue = preload("res://scripts/core/blue_arc_fx.gd")
const Rifle = preload("res://scripts/core/rifle_fx_batch.gd")
# 范围技能会传入整个作用半径，面向镜头的命中闪光只表现落点。
const MAX_IMPACT_RADIUS := 70.0
var nodes := {}
var materials := {}
var alive := {}
var shots := 0
var flashes := 0

func clear() -> void:
	for n in nodes.values():
		if is_instance_valid(n): n.queue_free()
	nodes.clear()
	materials.clear()
	alive.clear()

static func owns(p) -> bool:
	if p is Tail: return true
	if not p is Projectile or not p.cnc4_fx.is_empty(): return false
	if p.ra2_inviso and not p.is_sonic: return false
	for key in ["ra3_sov_fx", "ra3_expansion", "ra3_hit_delay", "soviet_round", "kirov_crash", "mirv_count", "mirv_child", "t1_alt"]:
		if p.splinters.has(key): return false
	return p.is_sonic or not p.ra2_image.is_empty() or p.splinters.has("bomb_drop") or not str(p.attacker_bonus.get("impact_weapon", "")).is_empty()

func sync(stage) -> void:
	alive.clear()
	shots = 0
	flashes = 0
	var world = stage.battle
	if is_instance_valid(world.projectiles_root):
		for p in world.projectiles_root.get_children():
			if not p is Node2D or not p.visible or p.is_queued_for_deletion() or not owns(p): continue
			if p is Tail:
				if p.has_meta(&"stage_path"):
					_trail(stage, p, p.get_meta(&"stage_path"), p.age * 15.0)
				continue
			if not world.position_visible_to("ally", ground(p)):
				if p.has_meta(&"stage_path"): p.remove_meta(&"stage_path")
				continue
			_shot(stage, p)
	_effects(stage, world)
	_silos(stage, world)
	if is_instance_valid(world.effects_root):
		_effects(stage, world.effects_root)
	for key in nodes.keys():
		if alive.has(key): continue
		if is_instance_valid(nodes[key]): nodes[key].queue_free()
		nodes.erase(key)

static func ground(p: Projectile) -> Vector2:
	return p.ground_position_for_sight()

static func position_of(stage, p: Projectile) -> Vector3:
	var px: float = maxf(0.01, stage.world_px_per_3d)
	var at := ground(p)
	if p.splinters.get("bomb_drop", false):
		return stage.world_2d_to_3d(at, true, 0.25 + maxf(0.0, -Iso.dir(p.global_position - at).y) / px)
	if p.ra2_image == "SUBT" or p.is_sonic:
		return stage.world_2d_to_3d(at, true, 0.18)
	var start: Vector2 = p.get_meta(&"stage_start", p._arc_from if p._arc_len > 0 else at)
	if not p.has_meta(&"stage_start"): p.set_meta(&"stage_start", start)
	var fraction := start.distance_to(at) / maxf(0.001, start.distance_to(at) + at.distance_to(p.target_point))
	var origin: Vector3 = stage.projectile_layer._resolve_launch_3d(stage, p)
	if not origin.is_finite(): origin = stage.world_2d_to_3d(start, true, 1.4)
	var end: Vector3 = stage.world_2d_to_3d(p.target_point, true, stage.projectile_layer._target_lift_3d(stage, p))
	var pos: Vector3 = stage.world_2d_to_3d(at, true, 0.0)
	var start3: Vector3 = stage.world_2d_to_3d(start, true)
	pos.x += (origin.x - start3.x) * (1.0 - fraction)
	pos.z += (origin.z - start3.z) * (1.0 - fraction)
	var arc := p.presentation_lift(1.0)
	if p.ra2_homing and Visual.kind(p) == "line" and not p.ra2_arcing:
		arc = sin(PI * fraction) * p._arc_h
	pos.y = maxf(pos.y + 0.18, lerpf(origin.y, end.y, fraction) + arc / px)
	return pos

func _node(stage, key: int, sprite := false):
	alive[key] = true
	if not nodes.has(key):
		var n: Node3D = Sprite3D.new() if sprite else MeshInstance3D.new()
		stage._root_3d.add_child(n)
		nodes[key] = n
	return nodes[key]

func _material(color: Color, add := false) -> StandardMaterial3D:
	var key := color.to_html() + str(add)
	if not materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		if add:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.vertex_color_use_as_albedo = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		materials[key] = mat
	return materials[key]

func _part(body: MeshInstance3D, radius: float, length: float, offset: float, color: Color, tip := false) -> void:
	var part := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.radial_segments = 8
	shape.rings = 0
	shape.top_radius = 0.0 if tip else radius
	shape.bottom_radius = radius
	shape.height = length
	part.mesh = shape
	part.position.y = offset
	part.material_override = _material(color)
	body.add_child(part)

func _shot(stage, p: Projectile) -> void:
	var point := position_of(stage, p)
	var id := p.get_instance_id()
	var px: float = maxf(0.01, stage.world_px_per_3d)
	shots += 1
	if p.is_sonic:
		var a: Vector3 = stage.world_2d_to_3d(p._sonic_origin, true, 0.18)
		var wave := []
		var steps := maxi(1, ceili(a.distance_to(point) * px / 10.0))
		for i in steps + 1: wave.append(a.lerp(point, float(i) / steps))
		_strip(stage, -id, wave, Color(0.48, 0.87, 1, 0.55), 10.0 / px, 0.0, 0.0, true)
		return
	if p.ra2_image in ["DOGP", "ADOGP", "DRONP", "PULSBALL", "CRYSTAL4", "DISCUS", "CANISTER", "TORPEDO"]:
		var art := RA2Art.fx(p.ra2_image)
		if art.get("tex") != null:
			var sprite: Sprite3D = _node(stage, id, true)
			sprite.texture = art.tex
			sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sprite.pixel_size = 1.15 / px
			sprite.region_enabled = true
			var frame := 0
			if int(art.get("count", 1)) >= 32 and GameData._ra2_flag(Visual.spec(p.ra2_image).get("Rotates")):
				var motion3 := point - sprite.position if sprite.has_meta("placed") else Vector3.ZERO
				if motion3.length_squared() > 0.00001:
					var span: Vector2 = stage.world_3d_to_screen(point) - stage.world_3d_to_screen(point - motion3)
					frame = posmod(roundi((-span.angle() - PI * 0.5) * 32.0 / TAU), 32)
				else: frame = sprite.get_meta("placed", 0)
			sprite.region_rect = RA2Art.fx_rect(art, frame)
			sprite.set_meta("placed", frame)
			sprite.position = point
			return
	var body: MeshInstance3D = _node(stage, id)
	var kind := Visual.kind(p)
	var dir := p._heading.rotated(-Iso.ANGLE)
	var forward := Vector3(dir.x, 0, dir.y)
	if not body.has_meta(&"ready"):
		body.set_meta(&"ready", true)
		body.position = point
		var missile := kind == "line" or kind == "smoke" or p.ra2_image == "SUBT"
		var bomb: bool = p.splinters.get("bomb_drop", false) == true
		if missile or bomb:
			var r := 3.5 if bomb else (2.0 if kind == "smoke" else 1.35)
			var length := 14.0 if bomb else (20.0 if kind == "smoke" else 12.0)
			_part(body, r, length, 0, Color("5f646b") if bomb else Color("dfe5eb"))
			_part(body, r, r * 2.5, length * 0.5 + r * 1.25, Color("343c47") if bomb else Color("bc4932"), true)
			_part(body, r * 1.13, r, -length * 0.5, Color("424750"))
			if bomb:
				_part(body, r * 1.04, 2.0, length * 0.32, Color("e3c267"))
			elif p.ra2_image != "SUBT":
				_part(body, r * 0.76, 2.2, -length * 0.5 - 1.3, Color("ffb449"))
		else:
			_part(body, 1.5, 4.0, 0, p.front_color)
			_part(body, 1.5, 2.0, 3.0, p.front_color.lightened(0.4), true)
	var motion := point - body.position
	if motion.length_squared() > 0.000001:
		forward = motion
	elif p.splinters.get("bomb_drop", false):
		forward = Vector3.DOWN
	elif body.has_meta(&"direction"):
		forward = body.get_meta(&"direction")
	elif p._arc_len > 0.0:
		forward.y = PI * p._arc_h / p._arc_len
	if forward.is_zero_approx(): forward = Vector3.FORWARD
	body.set_meta(&"direction", forward)
	body.transform = Transform3D(Basis(Quaternion(Vector3.UP, forward.normalized())).scaled(Vector3.ONE / px), point)
	if kind.is_empty(): return
	var path: Array = p.get_meta(&"stage_path", [])
	if path.is_empty():
		p.set_meta(&"stage_path", path)
		var launch: Vector3 = stage.projectile_layer._resolve_launch_3d(stage, p)
		if launch.is_finite() and kind != "wake" and launch.distance_to(point) * px < 80.0: path.append(launch)
	if not path.is_empty() and path.back().distance_to(point) * px > 200.0: path.clear()
	if path.size() >= 2 and path[-2].distance_to(point) * px < 6.0:
		path[-1] = point
	elif path.is_empty() or not path.back().is_equal_approx(point):
		path.append(point)
	if path.size() > Visual.MAX_POINTS: path.pop_front()
	_trail(stage, p, path, 0.0)

func _trail(stage, p, path: Array, fade: float) -> void:
	var detached := p is Tail
	var kind := "line" if detached else Visual.kind(p)
	var spec := {} if detached else Visual.spec(p.ra2_image)
	var color: Color = p.color if detached else GameData._ra2_rgb(spec.get("LineTrailColor", "216,216,255"))
	var step: float = p.decrement if detached else maxf(1.0, float(spec.get("LineTrailColorDecrement", 12))) / 255.0
	if kind == "wake": color = Color(0.6,0.84,1.0,0.45)
	if kind == "smoke": color = Color(0.55,0.52,0.49,0.43)
	if kind == "fallback": color = p.tail_color
	_strip(stage, -p.get_instance_id(), path, color, (1.1 if kind == "line" else 2.3) / stage.world_px_per_3d, step, fade)

func _strip(stage, key: int, path: Array, color: Color, width: float, step: float, fade: float, cone := false) -> void:
	if path.size() < 2: return
	var n: MeshInstance3D = _node(stage, key)
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var prev := Vector3.ZERO
	var previous_visible := false
	var camera: Camera3D = stage._camera_3d
	var first := maxi(0, path.size() - 1 - ceili(1.0 / step)) if step > 0 else 0
	for i in range(first, path.size()):
		var at: Vector3 = path[i]
		var visible: bool = stage.battle.position_visible_to("ally", stage.xz_3d_to_world_2d(Vector2(at.x, at.z)))
		if previous_visible and visible and not prev.is_equal_approx(at):
			var side := (at - prev).cross(camera.global_position - at).normalized() * width
			if side.is_zero_approx(): side = camera.global_basis.x * width
			var k := clampf(1.0 - (path.size() - 1 - i + fade) * step, 0.0, 1.0)
			var back := side
			if cone:
				back *= lerpf(0.32, 1.0, float(i - 1) / (path.size() - 1))
				side *= lerpf(0.32, 1.0, float(i) / (path.size() - 1))
			var c0 := Color(color, color.a * (lerpf(0.15, 1.0, float(i - 1) / (path.size() - 1)) if cone else maxf(0, k - step)))
			var c1 := Color(color, color.a * (lerpf(0.15, 1.0, float(i) / (path.size() - 1)) if cone else k))
			for j in [0,1,2,2,1,3]:
				colors.append(c0 if j < 2 else c1)
				verts.append((prev if j < 2 else at) + (back if j < 2 else side) * (-1 if j % 2 else 1))
		prev = at
		previous_visible = visible
	_upload(n, verts, colors)

var _fx_tracked: Dictionary = {}

static func _is_legacy_fx(fx: Node) -> bool:
	if fx is Unit or fx is Building or not (fx is Node2D) or fx is NativeFx.Cnc4FxLayer:
		return false
	return fx is Effects.ElectricBolt or fx is Effects.Beam or fx is Effects.Sparks \
		or fx is Effects.Impact or fx is Effects.Flash or fx is Look or fx is Blue \
		or fx is Signature or fx is Rifle or fx is Ra2Fx

func _on_root_child_entered(node: Node, rid: int) -> void:
	if _is_legacy_fx(node) and _fx_tracked.has(rid):
		(_fx_tracked[rid] as Array).append(node)

func _on_root_child_exiting(node: Node, rid: int) -> void:
	if _fx_tracked.has(rid):
		var arr: Array = _fx_tracked[rid]
		var idx := arr.find(node)
		if idx >= 0:
			arr.remove_at(idx)

func _effects(stage, root: Node) -> void:
	var rid := root.get_instance_id()
	var list: Array
	if _fx_tracked.has(rid):
		list = _fx_tracked[rid]
	else:
		list = []
		for child in root.get_children():
			if _is_legacy_fx(child):
				list.append(child)
		_fx_tracked[rid] = list
		root.child_entered_tree.connect(_on_root_child_entered.bind(rid))
		root.child_exiting_tree.connect(_on_root_child_exiting.bind(rid))
	if list.is_empty():
		return
	var i := list.size() - 1
	while i >= 0:
		var raw = list[i]
		if not is_instance_valid(raw):
			list.remove_at(i)
			i -= 1
			continue
		var fx: Node2D = raw
		i -= 1
		if not fx.visible or fx.is_queued_for_deletion(): continue
		if fx is Effects.ElectricBolt:
			# The overlay draws the strands later using this frame's world origin.
			_resolve_emission(stage, fx, &"stage_a")
		elif fx is Effects.Beam:
			_beam(stage, fx)
		elif fx is Effects.Sparks or fx is Effects.Impact or fx is Effects.Flash:
			_burst(stage, fx)
		elif fx is Look or fx is Blue or fx is Signature:
			_style(stage, fx)
		elif fx is Rifle:
			for e in fx.entries:
				if e.visible: _flash(stage, e, e.point, e.scale, Color.WHITE, Vector2.ZERO, fx.material != null)
		elif fx is Ra2Fx:
			_flash(stage, fx, fx.global_position, fx.node_scale, fx.tint, fx.draw_offset, fx.material != null)

func _flash(stage, fx, point: Vector2, scale: float, tint: Color, offset: Vector2, bright: bool) -> void:
	var height := float(fx.get_meta(&"stage_height", 0.0))
	if height > 0: point -= RA2Art.art_dir(Vector2.UP * height)
	if not stage.point_in_view(point, true, maxf(1.0, height / stage.world_px_per_3d), 260.0): return
	if not stage.battle.position_visible_to("ally", point): return
	var tex: Texture2D = fx.anim.get("tex")
	if tex == null: return
	var sprite: Sprite3D = _node(stage, fx.get_instance_id(), true)
	sprite.texture = tex
	sprite.region_enabled = true
	var src := RA2Art.fx_rect(fx.anim, fx.frame)
	if src.size == Vector2.ZERO: src = Rect2(Vector2.ZERO, fx.anim.cell)
	sprite.region_rect = src
	sprite.modulate = tint
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = scale / stage.world_px_per_3d
	sprite.position = stage.world_2d_to_3d(point, true, maxf(1.0, height / stage.world_px_per_3d) - offset.y / stage.world_px_per_3d)
	if fx.has_meta(&"legacy_emission_point"):
		_resolve_emission(stage, fx, &"legacy_emission_point")
		sprite.position = fx.get_meta(&"legacy_emission_point")
	sprite.offset = Vector2(offset.x / maxf(0.001, scale), 0)
	if bright: _bright(sprite, tex)
	flashes += 1

static func anchor(stage, actor, raw: Vector2, muzzle: bool) -> Vector3:
	if not is_instance_valid(actor):
		return stage.world_2d_to_3d(raw, true, 1.6 if muzzle else 1.3)
	if muzzle:
		var pose: Transform3D = stage.actor_muzzle_pose_3d(actor.get_instance_id())
		if pose != Transform3D.IDENTITY: return pose.origin
	var lift := 2.4 if actor is Building else (1.5 if muzzle else 1.15)
	if actor is Unit:
		lift = maxf(lift, actor._visual_lift() / stage.world_px_per_3d)
	var delta := Iso.dir(raw - actor.global_position)
	var base: Vector3 = stage.world_2d_to_3d(actor.global_position, true, lift)
	if muzzle and delta.length() > 0.01:
		base += stage._camera_3d.global_basis.x * delta.x / stage.world_px_per_3d
		base.y += maxf(0.0, -delta.y / stage.world_px_per_3d - lift)
	return base

# Resolve once after actor interpolation. A flash must not follow later turns.
func _resolve_emission(stage, fx, key: StringName) -> void:
	if not fx.has_meta(&"legacy_source_id"): return
	var id: int = fx.get_meta(&"legacy_source_id")
	fx.remove_meta(&"legacy_source_id")
	var pose: Transform3D = stage.actor_muzzle_pose_3d(id)
	if pose != Transform3D.IDENTITY: fx.set_meta(key, pose.origin)

func _beam(stage, fx: Effects.Beam) -> void:
	_resolve_emission(stage, fx, &"stage_a")
	var a: Vector3 = fx.get_meta(&"stage_a", stage.world_2d_to_3d(fx.from, true, 1.6))
	var b: Vector3 = fx.get_meta(&"stage_b", stage.world_2d_to_3d(fx.to, true, 1.3))
	var color := fx.color
	color.a *= clampf(1.0 - fx.t / fx.duration, 0.0, 1.0)
	var width: float = fx.thickness * 0.5 / stage.world_px_per_3d
	var path := []
	var steps := maxi(2, ceili(a.distance_to(b) * stage.world_px_per_3d / 10.0))
	if fx._jag.size() > 1: steps = fx._jag.size() - 1
	var lateral := (b - a).cross(stage._camera_3d.global_position - a).normalized()
	for i in steps + 1:
		var t := float(i) / steps
		var point := a.lerp(b, t)
		if fx._jag.size() > 1:
			var offset := fx._jag[i] - fx.from.lerp(fx.to, t)
			point += lateral * offset.dot((fx.to - fx.from).normalized().orthogonal()) / stage.world_px_per_3d
		path.append(point)
	var id := fx.get_instance_id()
	if fx.kind in ["rail", "rad"]:
		var ticks: MeshInstance3D = _node(stage, id)
		var verts := PackedVector3Array()
		var colors := PackedColorArray()
		var axis := (b - a).normalized()
		var along := axis * width * (0.5 if fx.kind == "rail" else 1.5)
		var across := lateral * width * (2.6 if fx.kind == "rail" else 1.5)
		for point: Vector3 in path:
			if not stage.battle.position_visible_to("ally", stage.xz_3d_to_world_2d(Vector2(point.x, point.z))): continue
			for delta in [-along, across, along, along, -across, -along]:
				verts.append(point + delta)
				colors.append(color)
		_upload(ticks, verts, colors)
	else:
		_strip(stage, id, path, color.lightened(0.28), width, 0, 0)
	_strip(stage, -id, path, Color(color, color.a * 0.25), width * 2.6, 0, 0)
	flashes += 1

func _burst(stage, fx) -> void:
	var height := float(fx.get_meta(&"stage_height", 0.0))
	var ground_point: Vector2 = fx.global_position - RA2Art.art_dir(Vector2.UP * height)
	if not stage.battle.position_visible_to("ally", ground_point): return
	var n: MeshInstance3D = _node(stage, fx.get_instance_id())
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var k := clampf(fx.t / fx.duration, 0.0, 1.0)
	var px: float = stage.world_px_per_3d
	var offset: Vector2 = fx.visual_offset if fx is Effects.Flash else Vector2.ZERO
	n.position = stage.world_2d_to_3d(ground_point, true, maxf(1.0, height / px) - offset.y / px)
	n.position += stage._camera_3d.global_basis.x * offset.x / px
	n.basis = stage._camera_3d.global_basis
	var color: Color = fx.color
	color.a *= 1.0 - k
	if fx is Effects.Sparks:
		for i in fx._dirs.size():
			var end: Vector2 = fx._dirs[i] * fx._lens[i] * (1.0 + k * 1.6)
			var side := end.normalized().orthogonal()
			for j in 3: colors.append(color)
			for v in [end, end * 0.25 + side, end * 0.25 - side]:
				verts.append(Vector3(v.x, -v.y, 0) / px)
	else:
		var radius: float = minf(fx.max_radius, MAX_IMPACT_RADIUS) if fx is Effects.Impact else fx.max_radius
		var r: float = radius * (0.4 + 0.6 * k) / px
		for i in 24:
			var a := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 24.0) * r
			var b := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / 24.0) * r
			colors.append(Color(Color.WHITE, color.a * 0.8))
			verts.append(Vector3.ZERO)
			for j in 2: colors.append(Color(color, 0.0))
			verts.append(a)
			verts.append(b)
			if fx is Effects.Impact:
				for j in 6: colors.append(color)
				for v in [a, b, a * 0.86, b, b * 0.86, a * 0.86]: verts.append(v)
	_upload(n, verts, colors)
	flashes += 1

func _upload(node: MeshInstance3D, verts: PackedVector3Array, colors: PackedColorArray) -> void:
	if verts.is_empty():
		node.visible = false
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	node.mesh = mesh
	node.material_override = _material(Color.WHITE, true)
	node.visible = true

func _large_body(body: MeshInstance3D, house: Color) -> void:
	_part(body, 4.0, 30.0, 0.0, Color("c4c8cb"))
	_part(body, 4.0, 11.0, 20.5, house, true)
	_part(body, 4.1, 4.0, -8.0, house)
	_part(body, 3.5, 3.0, -16.0, Color("444955"))
	for i in 4:
		var fin := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = Vector3(4.0, 9.0, 0.6)
		fin.mesh = shape
		fin.material_override = _material(house)
		fin.rotation.y = i * PI * 0.5
		fin.position = fin.basis.x * 5.0 - Vector3.UP * 11.0
		body.add_child(fin)

func sync_large(stage, rec: Dictionary, u: Unit) -> void:
	if not rec.has("large_body"):
		var body := MeshInstance3D.new()
		rec.root.add_child(body)
		rec.large_body = body
		_large_body(body, u._col)
	rec.quad.hide()
	rec.tur_quad.hide()
	var flight = preload("res://scripts/units/dread_missile.gd")
	var pitch: float = flight.missile_pitch(u)
	var dir := Vector2.from_angle(flight.visual_heading(u) - Iso.ANGLE) * cos(pitch)
	var axis := Vector3(dir.x, sin(pitch), dir.y).normalized()
	rec.large_body.basis = Basis(Quaternion(Vector3.UP, axis)).scaled(Vector3.ONE / stage.world_px_per_3d)
	rec.large_body.show()

func _silos(stage, world) -> void:
	var index := 0
	for launch in world.allied_state.get("soviet_nukes", []):
		index += 1
		var pose: Dictionary = preload("res://scripts/units/soviet_specials.gd").missile_pose(launch)
		if not pose.get("show", false) or not world.position_visible_to("ally", pose.point): continue
		var key := "silo_%d" % index
		alive[key] = true
		var house: Color = launch.get("house", HouseColor.color_for_side(str(launch.side), "#ff5b4a"))
		var body: MeshInstance3D = nodes.get(key)
		if body == null or body.get_meta("house") != house:
			if body != null: body.queue_free()
			body = MeshInstance3D.new()
			body.set_meta("house", house)
			stage._root_3d.add_child(body)
			nodes[key] = body
			_large_body(body, house)
		var scale := 1.65 / float(stage.world_px_per_3d)
		body.basis = Basis(Vector3.RIGHT, 0.0 if pose.image == "NKMSLUP" else PI).scaled(Vector3.ONE * scale)
		body.position = stage.world_2d_to_3d(pose.point, true, maxf(0, pose.lift) / stage.world_px_per_3d + 16.0 * scale)
		flashes += 1

func _style(stage, fx) -> void:
	if fx.age < 0: return
	var height := float(fx.get_meta(&"stage_height", 0.0))
	var point: Vector2 = fx.global_position - RA2Art.art_dir(Vector2.UP * height)
	if not stage.point_in_view(point, true, maxf(1.0, height / stage.world_px_per_3d), 260.0): return
	if not stage.battle.position_visible_to("ally", point): return
	var tex: Texture2D
	var tint := Color.WHITE
	var size := Vector2.ONE
	if fx is Look:
		if fx.style == "love_peace":
			var k := clampf(fx.age / Look.LOVE_INTRO_SECONDS, 0, 1)
			tex = Look.BIG_HEART
			size = tex.get_size() * (0.45 + 0.55 * k)
			tint.a = 1.0 - smoothstep(0.68, 1.0, k)
		else:
			var k := clampf(fx.age / 0.32, 0, 1)
			tex = Look.BLAST if fx.style == "pixel_blast" else Look.POINTER
			size = tex.get_size() * lerpf(0.43, 0.73, smoothstep(0.0, 0.42, k))
			tint.a = 1.0 - smoothstep(0.62, 1.0, k)
	elif fx is Blue:
		tex = Blue.FLARE
		if fx.muzzle:
			var k := 1.0 - smoothstep(0.23, 0.94, fx.age / Blue.FLAME_SECONDS)
			size = Vector2(80,55) * (0.7 + 0.4 * k)
			tint = Color(Blue.BLUE, 0.88 * k)
		else:
			var k := clampf(fx.age / Blue.IMPACT_LIFE, 0, 1)
			size = Vector2.ONE * lerpf(28,88,k)
			tint = Color(Blue.CYAN, 1.0 - smoothstep(0.35, 1.0, k))
	else:
		var k := clampf(fx.age / 0.55, 0, 1)
		tex = Signature.GLOW
		size = Vector2.ONE * lerpf(20,56,k)
		tint = Color(Signature.GOLD if fx.event == "molten_gold" else Signature.EMBER, 1.0 - k)
		height -= fx.draw_offset.y
	if tint.a <= 0.0: return
	var sprite: Sprite3D = _node(stage, fx.get_instance_id(), true)
	sprite.texture = tex
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 1.0 / stage.world_px_per_3d
	var ratio := size / tex.get_size()
	sprite.scale = Vector3(ratio.x, ratio.y, 1.0)
	sprite.modulate = tint
	sprite.position = stage.world_2d_to_3d(point, true, maxf(1.1, height / stage.world_px_per_3d))
	if not fx is Look: _bright(sprite, tex)
	flashes += 1

func _bright(sprite: Sprite3D, tex: Texture2D) -> void:
	if sprite.material_override != null: return
	var mat := _material(Color.WHITE, true).duplicate() as StandardMaterial3D
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = tex
	sprite.material_override = mat
