extends Node
const Ambient = preload("res://scripts/buildings/ra3_building_ambient.gd")
const EXPECTED = {"R3S_POWER":2,"R3S_REACTOR":6,"R3S_REF":3,"R3S_FACT":2}

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var count := 0
	var total := 0
	for id in GameData.building_index:
		if not str(id).begins_with("R3S_"): continue
		count += 1
		var body := Node3D.new()
		add_child(body)
		var rig := Skeleton3D.new()
		body.add_child(rig)
		var data := GameData.get_building(id)
		var skin: Dictionary = AssetIO.load_json(data.cnc4_model+"skin.json",{})
		for bone in skin.bones:
			var idx := rig.add_bone(bone.name)
			rig.set_bone_parent(idx,int(bone.parent))
			rig.set_bone_rest(idx,Transform3D(Basis(Ra3BoneAnimation.quaternion(bone.rotation)),Ra3BoneAnimation.vector(bone.position)))
		rig.reset_bone_poses()
		rig.force_update_all_bone_transforms()
		var rec := {"native":body}
		var model := {"rig":rig,"_buildup_left":0.0,"_repack_left":0.0,"_dmg_active":false}
		var b := {"building_id":id,"hp":100,"max_hp":100,"under_construction":true,"_power_warning_visible":false}
		Ambient.sync(rec,b,model)
		assert(not body.has_node("AmbientFX"))
		b.under_construction = false
		Ambient.sync(rec,b,model)
		var group := body.get_node_or_null("AmbientFX")
		if not EXPECTED.has(id):
			assert(group == null)
			body.free()
			continue
		assert(group != null and group.get_child_count() == EXPECTED[id])
		for p in group.get_children():
			assert(p.visible and p.emitting and p.position.y > 0 and p.mesh.material.albedo_texture != null)
			if str(p.name).ends_with("_glow"):
				var pivot := rig.find_bone(str(p.name).trim_suffix("_glow"))
				assert(pivot >= 0 and is_equal_approx(p.position.y,rig.get_bone_global_pose(pivot).origin.y + 5.0))
				assert(p.color_ramp.get_point_count() == 3)
			elif str(p.name).ends_with("_smoke"):
				assert(p.gravity.y == -9.0 and p.anim_offset_max == 0.0)
			print(id," ",p.name," ",p.position)
			total += 1
		Ambient.sync(rec,b,model)
		assert(group.get_child_count() == EXPECTED[id])
		b._power_warning_visible = true
		Ambient.sync(rec,b,model,true)
		assert(not group.visible and not body.has_node("ProductionFX"))
		b._power_warning_visible = false
		Ambient.sync(rec,b,model)
		assert(group.visible)
		if id == "R3S_FACT":
			Ambient.sync(rec,b,model,true)
			var extra := body.get_node("ProductionFX")
			assert(extra.visible and extra.get_child_count() == 2)
			Ambient.sync(rec,b,model,false)
			assert(not extra.visible)
		model._repack_left = 1.0
		Ambient.sync(rec,b,model)
		assert(not group.visible)
		model._repack_left = 0.0
		model._dmg_active = true
		b.hp = 20
		Ambient.sync(rec,b,model)
		assert(group.visible == (id == "R3S_POWER"))
		model._dmg_active = false
		b.hp = 100
		Ambient.sync(rec,b,model)
		assert(group.visible)
		b.hp = 0
		Ambient.sync(rec,b,model)
		assert(not group.visible)
		body.free()
		assert(not is_instance_valid(group))
	assert(count == 18 and total == 13)
	print("AMBIENT_OK buildings=",count," emitters=",total)
	get_tree().quit()

