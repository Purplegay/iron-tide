class_name ChroniclesFlakSupport
extends Node3D
## 炉火被动技「龙卫截空」召唤的原版红警2防空履带车（真 3D 重烘 HTK 体素车身 + 独立 3D 旋转高射炮塔）：
## 自动锁定并高射炮压制空中火箭飞行兵，生命值按原版 1 - (age/life)^2 加速衰减，到期金色粒子解体消散。

signal fired_flak(from_pos: Vector3, target_enemy: Node3D, damage: float)
signal dissolved(at_pos: Vector3)

var age: float = 0.0
var max_lifetime: float = 14.0
var fire_cooldown: float = 0.40
var hull_dir: Vector3 = Vector3(0, 0, -1)
var turret_dir: Vector3 = Vector3(0, 0, -1)
var armor_class: String = "heavy"
var warhead: String = "FlakWH"
var label_name: String = "龙卫防空车"

var vxl_model: ChroniclesVxl3D
var beam_mesh: MeshInstance3D
var beam_timer: float = 0.85
var hp_bar_anchor: Node3D

func setup(spawn_pos: Vector3, p_lifetime: float = 14.0) -> void:
	global_position = spawn_pos
	age = 0.0
	max_lifetime = maxf(2.0, p_lifetime)
	fire_cooldown = 0.35

	# 真 3D 原版 HTK 体素车身 + 独立 3D 旋转炮塔（接入玩家阵营色）
	vxl_model = ChroniclesVxl3D.new()
	vxl_model.name = "HtkVxl3D"
	add_child(vxl_model)
	vxl_model.setup("HTK", ChroniclesCatalog.ally_house_hex(), 4.1)

	# 召出瞬间的金色折跃光柱
	beam_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.4
	cm.bottom_radius = 1.65
	cm.height = 12.0
	beam_mesh.mesh = cm
	beam_mesh.position = Vector3(0, 6.0, 0)
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(1.0, 0.82, 0.28, 0.48)
	beam_mesh.material_override = bmat
	add_child(beam_mesh)

	hp_bar_anchor = Node3D.new()
	hp_bar_anchor.name = "HpBar"
	hp_bar_anchor.position = Vector3(0.0, get_head_height() + 0.55, 0.0)
	add_child(hp_bar_anchor)

	Ra2Sfx.play("FlakTrackMoveStart", Vector2.INF)

func refresh_house_color() -> void:
	if vxl_model != null:
		vxl_model.set_house_color(ChroniclesCatalog.ally_house_color())

func get_head_height() -> float:
	return vxl_model.get_head_height() if vxl_model != null else 2.5

func get_head_bar_pos() -> Vector3:
	return global_position + Vector3(0.0, get_head_height() + 0.55, 0.0)

func life_ratio() -> float:
	var frac := clampf(age / maxf(0.01, max_lifetime), 0.0, 1.0)
	return maxf(0.0, 1.0 - frac * frac)

func step_flak(dt: float, enemies: Array, _camera_pos: Vector3) -> bool:
	age += dt
	if beam_mesh != null:
		beam_timer = maxf(0.0, beam_timer - dt)
		beam_mesh.visible = beam_timer > 0.0
		if beam_mesh.visible:
			var f := beam_timer / 0.85
			beam_mesh.scale = Vector3(f, 1.0, f)

	if age >= max_lifetime:
		Ra2Sfx.play("Explosion05", Vector2.INF)
		dissolved.emit(global_position)
		queue_free()
		return false

	fire_cooldown = maxf(0.0, fire_cooldown - dt)
	var target: ChroniclesEnemyActor = null
	var best_d := 52.0
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if not is_instance_valid(e) or not e.alive:
			continue
		var d := global_position.distance_to(e.global_position)
		# 防空履带车绝对优先打空中目标，其次软目标步兵
		var pri := d - (28.0 if e.airborne else (4.0 if not e.is_vehicle else -10.0))
		if d <= 48.0 and pri < best_d:
			best_d = pri
			target = e

	if target != null:
		var flat := Vector3(target.global_position.x - global_position.x, 0.0, target.global_position.z - global_position.z)
		if flat.length_squared() > 0.01:
			turret_dir = flat.normalized()
		if fire_cooldown <= 0.0:
			fire_cooldown = 0.54
			Ra2Sfx.play("FlakTrackAttackAir" if target.airborne else "FlakTrackAttackGround", Vector2.INF)
			if vxl_model != null:
				vxl_model.trigger_recoil(0.16)
			fired_flak.emit(global_position + Vector3(0, get_head_height() * 0.85, 0), target, 34.0)

	if vxl_model != null:
		vxl_model.update_pose(dt, hull_dir, turret_dir)
	return true
