extends Node
const Ambient = preload("res://scripts/units/ra3_unit_ambient.gd")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var total := 0
	for id in Ambient.SITES:
		var body := Node3D.new()
		add_child(body)
		var rig := Skeleton3D.new()
		body.add_child(rig)
		var data := GameData.get_unit(id)
		var skin: Dictionary = AssetIO.load_json(data.cnc4_model+"skin.json",{})
		for bone in skin.bones:
			var idx := rig.add_bone(bone.name)
			rig.set_bone_parent(idx,int(bone.parent))
			rig.set_bone_rest(idx,Transform3D(Basis(Ra3BoneAnimation.quaternion(bone.rotation)),Ra3BoneAnimation.vector(bone.position)))
		rig.reset_bone_poses()
		rig.force_update_all_bone_transforms()
		var fx := Ambient.new()
		body.add_child(fx)
		fx.mount(id,rig)
		var u := {"unit_id":id,"hp":100,"max_hp":100,"velocity":Vector2.ZERO,"special":{},"logistics":{"air_lift":1.0,"air_state":"flying"},"_stun_timer":0}
		fx.update_pose(u,rig,0.03,false)
		assert(fx.visible)
		for p in fx.get_children():
			if p.visible: total += 1
			if p is CPUParticles3D:
				assert(p.mesh.material.albedo_texture != null and p.emitting)
				if p.visible and p.name != &"NONE":
					var bone := rig.find_bone(p.name)
					assert(bone >= 0 and p.position.is_equal_approx(rig.get_bone_global_pose(bone).origin))
			else:
				assert(p.material_override.albedo_texture != null)
		match id:
			"R3S_BIKE":
				var idx := rig.find_bone("Molotov")
				var before: Vector3 = fx.get_child(0).position
				rig.set_bone_pose_position(idx,rig.get_bone_pose_position(idx)+Vector3.UP)
				rig.force_update_all_bone_transforms()
				fx.update_pose(u,rig,0.03,false)
				assert(before.distance_to(fx.get_child(0).position)>0.5)
				u.special.t1_mode = true
				fx.update_pose(u,rig,0.03,false)
				assert(not fx.visible)
			"R3S_MIG":
				for i in 40:
					body.position.x += 1.0
					fx.update_pose(u,rig,0.03,false)
				assert(fx.paths[0].size() <= 18 and fx.paths[1].size() > 1)
				assert(fx.get_child(0).mesh.get_surface_count()==1)
				assert(fx.paths[0].back()[0].z * fx.paths[1].back()[0].z < 0)
				u.logistics.air_state = "returning"
				fx.update_pose(u,rig,0.03,false)
				assert(fx.get_child(0).mesh.get_surface_count()==1)
				body.position.x += 200
				fx.update_pose(u,rig,0.03,false)
				assert(fx.paths[0].size()==1)
				u.logistics.air_lift = 0
				fx.update_pose(u,rig,0.03,false)
				assert(not fx.visible and fx.paths[0].is_empty() and fx.paths[1].is_empty())
			"R3S_AKULA":
				assert(not fx.get_child(2).visible)
				u.velocity = Vector2(20,0)
				fx.update_pose(u,rig,0.03,false)
				assert(fx.get_child(2).visible and fx.get_child(3).visible)
				u.hp = 30
				fx.update_pose(u,rig,0.03,false)
				assert(not fx.get_child(0).visible)
			"R3S_DESOL":
				u._stun_timer = 1
				fx.update_pose(u,rig,0.03,false)
				assert(not fx.visible)
			"R3S_RAY":
				u.hp = 40
				fx.update_pose(u,rig,0.03,false)
				assert(not fx.visible)
		fx.update_pose(u,rig,0.03,true)
		assert(not fx.visible)
		u.hp = 0
		fx.update_pose(u,rig,0.03,false)
		assert(not fx.visible)
		body.free()
		assert(not is_instance_valid(fx))
		print("UNIT_FX_OK ",id)
	assert(total == 8)
	print("UNIT_AMBIENT_OK base=",total," moving=2")
	get_tree().quit()

