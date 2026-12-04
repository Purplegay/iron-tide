extends Cnc4BuildingModel

const Layers = preload("res://scripts/buildings/ra3_soviet_layers.gd")

func _extra_muzzle(bname: String) -> bool:
	if actor.building_id == "R3S_SENTRY": return bname.begins_with("FXMUZZLEFLASH_")
	return actor.building_id == "R3S_COIL" and bname == "BONE_CONTACT_POINT_04"

func _flash_color() -> Color:
	return Color(0.59,0.58,0.93) if actor.building_id == "R3S_COIL" else super._flash_color()

func _fire_duration() -> float:
	return 1.0 if actor.building_id == "R3S_COIL" else 0.45

func _deploy_clip_name() -> String:
	if clips.has("BLD"): return "BLD"
	return super._deploy_clip_name()

func _idle_clip_name() -> String:
	var special := Layers.idle_clip(actor, clips)
	if not special.is_empty(): return special
	return super._idle_clip_name()

func _after_ground_clip() -> void:
	if actor!=null and actor.building_id=="R3S_REF":
		for entry in _mesh_entries:
			if entry.name.ends_with(".TABLE_WATER"): entry.node.material_override.set_shader_parameter("ground_clip_y",-9999.0)

func _sync_ground_clip() -> void:
	if actor != null and actor.data.get("water_bound",false):
		_set_ground_clip_value(-1.0)
	else:
		super._sync_ground_clip()

func trigger_door_open(pre_open := false) -> void:
	_door_left = Layers.door_hold(actor, _door_left, t1_door, pre_open)

func hold_door_open(min_hold := 0.35) -> void:
	if actor.building_id == "R3S_FACT":
		_door_left = maxf(_door_left, min_hold)
		return
	super.hold_door_open(min_hold)

func _sample_layers(step: float) -> void:
	Layers.sample(self,step)

func is_ra3_building() -> bool:
	return true

func _additive_layer(part: Dictionary) -> bool:
	return Layers.additive(part)

func _build_color() -> Color:
	return Color(1.0, 0.72, 0.32)
