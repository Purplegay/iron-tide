extends Node

var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _ready() -> void:
	var stage := Ra3World3DStage.new()
	var camera := Camera3D.new()
	var vehicle := Node3D.new()
	var platform := Node3D.new()
	add_child(camera)
	add_child(vehicle)
	add_child(platform)
	stage._camera_3d = camera
	var u := Unit.new()
	var b := Building.new()
	var arm := ShaderMaterial.new()
	arm.shader = stage.BILLBOARD_SHADER
	stage._building_proxies[b.get_instance_id()] = {
		"root": platform, "quad": platform, "forward_bias": 1.8,
		"anim_layers": [{"quad": platform, "forward_bias": 1.95},
			{"quad": platform, "forward_bias": 1.86, "working_arm": true, "mat": arm}]}
	vehicle.position = Vector3(1, -0.2, -1)
	u.repairing = true
	u.repair_depot = b
	u.special.repair_stage = "approach"
	check(stage._dock_depth_push(u, vehicle, 0.4) == 0.0, "approach")
	u.special.repair_stage = "inside"
	for yaw in [0, 90, 180, 270]:
		camera.rotation_degrees = Vector3(-45, yaw, 0)
		var hull := vehicle.position.dot(camera.global_basis.z) + 0.4 + stage._dock_depth_push(u, vehicle, 0.4)
		check(hull - 0.08 > 1.95, "hull and outline above platform")
		check(1.86 + float(arm.get_shader_parameter("dock_push")) > hull + 0.28, "arm above turret")
	u.repairing = false
	u.special.repair_exit_depot = b
	check(stage._dock_depth_push(u, vehicle, 0.4) > 0.0, "repair exit")
	u.special.clear()
	check(stage._dock_depth_push(u, vehicle, 0.4) == 0.0, "left depot")
	u.is_harvester = true
	u.home_base = b
	u.harvest_state = "unloading"
	check(stage._dock_depth_push(u, vehicle, 0.4) > 0.0, "unloading")
	check(stage._dock_depth_push(u, vehicle, 5.0) == 0.0, "already in front")
	u.harvest_state = "to_mine"
	check(stage._dock_depth_push(u, vehicle, 0.4) == 0.0, "left refinery")
	u.harvest_state = "unloading"
	b.free()
	check(stage._dock_depth_push(u, vehicle, 0.4) == 0.0, "removed refinery")
	u.free()
	stage.free()
	print("DOCK_DEPTH checks=%d failed=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)
