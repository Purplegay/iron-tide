extends RefCounted
## 接地段每模型单位的 U 变化和左右带中心到车轴中线的距离。
## 从起义模型底面量取，多段不等距的履带取代表值。磁暴的四套网格另有方向。
const TRACKS := {
	"R3S_FROG": Vector2(-0.05145, 12.3), "R3S_MCV": Vector2(-0.0424, 22.7),
	"R3S_HAMMER": Vector2(-0.08353, 11.0), "R3S_GRIND": Vector2(-0.07711, 11.2),
	"R3S_V4": Vector2(-0.084, 8.2), "R3APOC": Vector2(-0.0396, 13.55),
	"R3FUTURE": Vector2(-0.10221, 13.04), "R3MIRAGE": Vector2(-0.031905, 9.81),
	"R3TESLA": Vector2(0.03235, 9.63)
}
const WHEELS := {"R3S_FROG": 3.645, "R3S_MINER": 3.8, "R3S_SPUT": 3.625, "R3S_BIKE": 4.125}
const TESLA_SIGNS := {
	"TREADSMOVE": Vector2.ONE, "TREADSSTOP": -Vector2.ONE,
	"TREADSTURNLEFT": Vector2(-1, 1), "TREADSTURNRIGHT": Vector2(1, -1)
}
var previous := Vector2.INF
var heading := 0.0
var phase := Vector2.ZERO
var wheels: Array[int] = []
var radii: Array[float] = []
var lateral: Array[float] = []
var angles: Array[float] = []
var bound := false
var wet := false

func bind(model) -> void:
	bound = true
	var id: String = model.actor.unit_id
	if id == "R3TESLA":
		for key in TESLA_SIGNS:
			# 原材质固定按时间滚动，改由位移驱动，保留各网格的正反向。
			model.parts[key].material_override.set_shader_parameter("coord", Vector4(0, 0, 1, 1))
	if not WHEELS.has(id): return
	var rig: Skeleton3D = model.rig
	for i in rig.get_bone_count():
		var name := rig.get_bone_name(i).to_upper()
		if not (name.begins_with("BONE_TIRE_") or name.begins_with("BONE_WHEEL_") or name.begins_with("BONE_WHEELS_")): continue
		# 牛蛙后部两组 tread_wheels 是整个轮组，不可作为单轮旋转。
		wheels.append(i)
		radii.append(4.415 if id == "R3S_SPUT" and name.ends_with("F") else WHEELS[id])
		lateral.append(rig.get_bone_global_rest(i).origin.z)
		angles.append(0.0)

func advance(model) -> void:
	var u = model.actor
	var id: String = u.unit_id
	if not bound: bind(model)
	var pos: Vector2 = u.global_position
	var delta := pos - previous
	var turn := angle_difference(heading, u.hull_angle)
	var forward := Vector2.from_angle(heading + turn * 0.5)
	previous = pos
	heading = u.hull_angle
	var was_wet := wet
	var bw = u._battle_world()
	wet = u.is_amphibious and bw != null and bw.in_water_world(pos)
	if not wet and not was_wet and delta.is_finite() and delta.length_squared() < 14400.0:
		var travel: float = delta.dot(forward) / (1.5 * model.hull.scale.x)
		if TRACKS.has(id):
			var track: Vector2 = TRACKS[id]
			var arc := turn * track.y
			phase = (phase + Vector2(travel + arc, travel - arc) * track.x).posmod(1.0)
		for j in wheels.size():
			angles[j] = wrapf(angles[j] - (travel - turn * lateral[j]) / radii[j], -PI, PI)
	if id == "R3TESLA":
		for key in TESLA_SIGNS:
			var part = model.parts[key]
			if part.visible: part.material_override.set_shader_parameter("track_phase", phase * TESLA_SIGNS[key])
	elif TRACKS.has(id):
		var mat: ShaderMaterial = model._tread_material if id == "R3MIRAGE" else model.parts.NEWSKIN_TREADS.material_override
		mat.set_shader_parameter("track_phase", phase)
	for j in wheels.size():
		var b := wheels[j]
		var pose: Quaternion = model.rig.get_bone_pose_rotation(b)
		model.rig.set_bone_pose_rotation(b, (pose * Quaternion(Vector3.BACK, angles[j])).normalized())
