extends RefCounted

const StageParticles = preload("res://scripts/world/ra3_stage_particles.gd")
const UnitConditions = preload("res://scripts/units/ra3_unit_conditions.gd")

static func dives(u: Unit) -> bool:
	return u.unit_id == "R3S_AKULA"

static func dock(proxy: Dictionary, u: Unit, buildings: Dictionary) -> void:
	if u.unit_id == "R3S_MINER" and u.special.get("ore_docking", {}).get("leg") == "unload" and is_instance_valid(u.home_base):
		var refinery: Dictionary = buildings.get(u.home_base.get_instance_id(), {})
		var model = u.home_base._cnc4_model
		if refinery.has("native") and model != null and is_instance_valid(model.rig):
			var bone: int = model.bone_indices.get("SBREFINERY_ARM_SKN_5_BONE_TABLE", -1)
			if bone >= 0:
				var pose: Transform3D = model.rig.get_bone_global_pose(bone)
				proxy.root.global_position = refinery.native.global_transform * pose.origin

static func death(rec: Dictionary, fx, rig: Skeleton3D, sim_dt: float) -> void:
	if fx._uid == "R3S_BEAR": UnitConditions.death(rec, fx, rig, sim_dt)
	StageParticles.death(rec, fx, rig, sim_dt)

static func building(rec: Dictionary, b: Building, sim_dt: float) -> void:
	preload("res://scripts/buildings/ra3_building_ambient.gd").sync(rec, b, b._cnc4_model, b.building_id == "R3S_FACT" and b.is_cnc4_producing())
	StageParticles.building(rec,b,b._cnc4_model,sim_dt)

static func hidden(rec: Dictionary, u: Unit) -> void:
	if u.unit_id == "R3S_MIG" and is_instance_valid(rec.get("unit_ambient")):
		rec.unit_ambient.reset_trails()

static func unit(rec: Dictionary, u: Unit, stage, sim_dt: float) -> void:
	const Ambient = preload("res://scripts/units/ra3_unit_ambient.gd")
	if Ambient.SITES.has(u.unit_id):
		if not is_instance_valid(rec.get("unit_ambient")):
			rec.unit_ambient = Ambient.new()
			rec.native.add_child(rec.unit_ambient)
			rec.unit_ambient.mount(u.unit_id, u._ra3_model.rig)
		rec.unit_ambient.update_pose(u, u._ra3_model.rig, sim_dt, AlliedAbilities.frozen(u))
	if UnitConditions.SITES.has(u.unit_id):
		var wet: bool = u.unit_id in ["R3S_BEAR","R3S_ENG"] and stage.battle.in_water_world(u.global_position)
		UnitConditions.sync(rec, u, u._ra3_model.rig, sim_dt, wet, AlliedAbilities.frozen(u))
	StageParticles.unit(rec,u,rec.native,u._ra3_model,stage,sim_dt)

static func legacy(rec: Dictionary, u: Unit, model, stage, sim_dt: float) -> void:
	if u.unit_id == "R3REAPER": StageParticles.unit(rec,u,rec.vehicle,model,stage,sim_dt)
