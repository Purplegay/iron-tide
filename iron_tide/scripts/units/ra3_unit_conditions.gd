extends RefCounted
## Secondary W3D draws, in native model coordinates (x,z,-y).
const Ambient = preload("res://scripts/units/ra3_unit_ambient.gd")
const DAMAGE := {
	"R3S_HAMMER": Vector3(-13.047869,12.865267,0.004561),
	"R3S_MCV": Vector3(-21.55,23.594,5.32177)
}
const PELVIS := "bone_341962c5"
const SITES := {
	"R3S_HAMMER": ["smoke","fire","embers"],
	"R3S_MCV": ["smoke","fire","embers"],
	"R3S_ENG": ["splash"],
	"R3S_BEAR": ["stun","stars"],
	"R3S_RAY": ["charge","charge","surge","surge"]
}

static func make_group(body: Node3D, kinds: Array) -> Node3D:
	var group := Node3D.new()
	body.add_child(group)
	for kind in kinds:
		if kind == "stun":
			var icon := MeshInstance3D.new()
			icon.mesh = load("res://assets/ra3/t1_soviet/FXDogStun.res")
			icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(icon)
			continue
		var p := Ambient._particle(kind)
		if kind in ["bite","stars","shock","splash"]:
			p.spread = 65.0
			p.initial_velocity_max = 24.0
		if kind in ["charge","surge","flash"]:
			p.initial_velocity_min = 0
			p.initial_velocity_max = 0
		group.add_child(p)
	return group

static func anchor(rig: Skeleton3D, bone: String) -> Vector3:
	var index := rig.find_bone(bone)
	assert(index >= 0, "Missing FX anchor " + bone)
	return rig.get_bone_global_pose(index).origin if index >= 0 else Vector3.ZERO

static func sync(rec: Dictionary, u, rig: Skeleton3D, dt: float, wet: bool, frozen: bool) -> void:
	var id: String = u.unit_id
	var active := false
	var surge := false
	match id:
		"R3S_HAMMER","R3S_MCV":
			active = u.hp <= u.max_hp * 0.5
		"R3S_ENG":
			active = wet and u.velocity.length_squared() > 1.0 and not frozen
		"R3S_BEAR":
			active = wet and u._stun_timer > 0 and not frozen
		"R3S_RAY":
			surge = u.special.has("t1_wave") and u.special.t1_wave.elapsed < 0.45
			active = not frozen and u._stun_timer <= 0 and (surge or charging(u))
			if rec.has("unit_ambient") and active: rec.unit_ambient.hide()
		_: return
	var group: Node3D = rec.get("condition_fx")
	if not active or u.hp <= 0:
		if is_instance_valid(group): group.hide()
		return
	if not is_instance_valid(group):
		group = make_group(rec.native, SITES[id])
		rec.condition_fx = group
	group.show()
	if DAMAGE.has(id):
		group.position = DAMAGE[id]
		var severe: bool = u.hp <= u.max_hp * 0.28
		group.get_child(1).visible = severe
		group.get_child(2).visible = severe
	elif id == "R3S_ENG":
		group.position = anchor(rig,"BOAT_FX01")
	elif id == "R3S_BEAR":
		group.position = anchor(rig,PELVIS) + Vector3.UP * 12
		group.get_child(0).rotate_y(dt * 4.0)
	elif id == "R3S_RAY":
		for i in 4:
			var emitter := group.get_child(i) as Node3D
			emitter.visible = surge == (i >= 2)
			if emitter.visible: emitter.position = anchor(rig,"FX_Weapon_0" + str(i % 2 + 1))
	for child in group.get_children():
		if child is CPUParticles3D: child.speed_scale = 1.0 if dt > 0 else 0.0

static func charging(u) -> bool:
	# No gameplay windup on this unit. Use the last part of reload and the muzzle cue.
	if u._muzzle > 0: return true
	if u._cd_timer <= 0 or u._cd_timer > 0.25 or not AlliedAbilities.alive(u.attack_target): return false
	if u.fire_stance == "none" and not u.attack_ordered: return false
	return u.global_position.distance_to(u.attack_target.global_position) <= u.attack_range + u.attack_target.radius and u._weapon_aligned(u.attack_target)

static func parasite(rec: Dictionary, host, scale_to_map: float, dt: float) -> void:
	var drone = host.special.get("parasite")
	var group: Node3D = rec.get("parasite_fx")
	if not is_instance_valid(drone) or drone.unit_id != "R3S_DRONE" or drone.embarked_in != host or drone.hp <= 0:
		if is_instance_valid(group):
			group.hide()
			group.queue_free()
			rec.erase("parasite_fx")
		return
	if not is_instance_valid(group):
		group = make_group(rec.root,["bite","flash"])
		rec.parasite_fx = group
		group.scale = Vector3.ONE * scale_to_map
		group.position.y = host.radius * scale_to_map * 0.55
	for p in group.get_children(): p.speed_scale = 1.0 if dt > 0 else 0.0

static func death(rec: Dictionary, fx, rig: Skeleton3D, dt: float) -> void:
	if fx._uid != "R3S_BEAR" or fx._death_kind != 5: return
	if fx._age >= fx._anim_dur * 0.8:
		if rec.has("shock"): rec.shock.hide()
		return
	if not rec.has("shock"): rec.shock = make_group(rec.body,["shock"])
	rec.shock.position = anchor(rig,PELVIS)
	rec.shock.get_child(0).speed_scale = 1.0 if dt > 0 else 0.0

