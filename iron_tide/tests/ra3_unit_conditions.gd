extends Node
const FX = preload("res://scripts/units/ra3_unit_conditions.gd")

class Drone:
	extends RefCounted
	var unit_id := "R3S_DRONE"
	var embarked_in
	var hp := 100

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	for id in FX.SITES:
		var body := Node3D.new()
		add_child(body)
		var rig := Skeleton3D.new()
		body.add_child(rig)
		var skin: Dictionary = AssetIO.load_json("res://assets/ra3/t1_soviet/"+id+"/skin.json",{})
		for bone in skin.bones:
			var index := rig.add_bone(bone.name)
			rig.set_bone_parent(index,int(bone.parent))
			rig.set_bone_rest(index,Transform3D(Basis(Ra3BoneAnimation.quaternion(bone.rotation)),Ra3BoneAnimation.vector(bone.position)))
		rig.reset_bone_poses()
		rig.force_update_all_bone_transforms()
		var rec := {"native":body,"body":body}
		var u := {"unit_id":id,"hp":100,"max_hp":100,"velocity":Vector2.ZERO,"_stun_timer":0.0,"_muzzle":0.0,"_cd_timer":0.0,"special":{}}
		FX.sync(rec,u,rig,0.03,false,false)
		assert(not rec.has("condition_fx"))
		match id:
			"R3S_MCV","R3S_HAMMER":
				u.hp = 45
				FX.sync(rec,u,rig,0.03,false,false)
				assert(rec.condition_fx.position == FX.DAMAGE[id] and rec.condition_fx.get_child(0).visible and not rec.condition_fx.get_child(1).visible)
				u.hp = 20
				FX.sync(rec,u,rig,0.03,false,false)
				assert(rec.condition_fx.get_child(1).visible and rec.condition_fx.get_child(2).visible)
				u.hp = 100
			"R3S_ENG":
				u.velocity = Vector2(12,0)
				FX.sync(rec,u,rig,0.03,false,false)
				assert(not rec.has("condition_fx"))
				FX.sync(rec,u,rig,0.03,true,false)
				assert(rec.condition_fx.position == FX.anchor(rig,"BOAT_FX01"))
				u.velocity = Vector2.ZERO
			"R3S_BEAR":
				u._stun_timer = 1.0
				FX.sync(rec,u,rig,0.03,false,false)
				assert(not rec.has("condition_fx"))
				FX.sync(rec,u,rig,0.03,true,false)
				assert(rec.condition_fx.get_child(0).mesh.get_surface_count() == 1)
				u._stun_timer = 0
				var fx := {"_uid":id,"_death_kind":1,"_age":0.1,"_anim_dur":1.0,"_in_water":false}
				FX.death(rec,fx,rig,0.03)
				assert(not rec.has("shock"))
				fx._death_kind = 5
				for wet in [false,true]:
					fx._in_water = wet
					FX.death(rec,fx,rig,0.03)
					assert(rec.shock.visible and rec.shock.position == FX.anchor(rig,FX.PELVIS))
				fx._age = 0.85
				FX.death(rec,fx,rig,0.03)
				assert(not rec.shock.visible)
			"R3S_RAY":
				u._muzzle = 0.1
				FX.sync(rec,u,rig,0.03,true,false)
				assert(rec.condition_fx.get_child(0).visible and rec.condition_fx.get_child(1).visible)
				assert(rec.condition_fx.get_child(0).position != rec.condition_fx.get_child(1).position)
				u._muzzle = 0.0
				u.special.t1_wave = {"elapsed":0.1}
				FX.sync(rec,u,rig,0.03,true,false)
				assert(not rec.condition_fx.get_child(0).visible and rec.condition_fx.get_child(2).visible and rec.condition_fx.get_child(3).visible)
				u.special.t1_wave.elapsed = 0.6
		var group: Node3D = rec.condition_fx
		assert(group.visible and group.get_child_count() == FX.SITES[id].size())
		for p in group.get_children():
			if p is CPUParticles3D: assert(p.mesh.material.albedo_texture != null)
		FX.sync(rec,u,rig,0.03,true,false)
		assert(not group.visible)
		body.free()
		assert(not is_instance_valid(group))
		print("CONDITION_OK ",id)
	var host := Unit.new()
	host.radius = 20
	var drone := Drone.new()
	drone.embarked_in = host
	host.special.parasite = drone
	var root := Node3D.new()
	add_child(root)
	var proxy := {"root":root}
	FX.parasite(proxy,host,0.1,0.03)
	var sparks: Node3D = proxy.parasite_fx
	assert(sparks.get_child_count() == 2)
	root.position.x = 19
	assert(sparks.global_position.x == 19)
	host.special.erase("parasite")
	FX.parasite(proxy,host,0.1,0.03)
	assert(not proxy.has("parasite_fx") and sparks.is_queued_for_deletion())
	root.free()
	host.free()
	print("UNIT_CONDITIONS_OK six units")
	get_tree().quit()

