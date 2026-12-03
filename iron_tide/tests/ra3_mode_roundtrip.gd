extends Node

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func model_for(u):
	if is_instance_valid(u._ra3_model): return u._ra3_model
	var m = preload("res://scripts/render/native_unit_model.gd").new_for_data(u.data)
	m.actor = u
	u.add_child(m)
	m._build()
	u._ra3_model = m
	return m

func _ready() -> void:
	BattleRequest.configure_skirmish("ra2", {"country":"苏联 (RA3)", "enemy_country":"苏俄", "map_layout":"coast", "opening":"prebuilt", "map_size":3200, "fog_of_war":false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var w = screen.battle
	var ids = Unit.T1.TOGGLES + Unit.T1.Tech.MODES + ["R3TESLA","R3APOC","R3MIRAGE","R3HARBINGER"]
	var actors := {}
	for id in ids:
		var u = w.spawn_unit(id,"ally",Vector2(1690,1000+actors.size()*55))
		actors[id] = u
		if id in ["R3S_MINER","R3S_DESOL"]:
			model_for(u)._sample(0.0)
		switch(u,true)
	var miner = actors.R3S_MINER
	var m = miner._ra3_model
	miner.cargo = 1
	m._cnc4_moved = true
	miner.global_position.x = 2070
	m._sample(0.1)
	check(m.parts.ARMOR.visible and m.parts.CARGO.visible and m.clip_name=="WTRA","armor + cargo crossing")
	m._sample(4.0)
	check(m.clip_name=="WMOV" and m.parts.ARMOR.visible,"armored on water")
	miner.global_position.x = 1690
	m._sample(0.1)
	m._sample(4.0)
	check(m.parts.ARMOR.visible and m.clip_name!="WMOV","armored on land")
	var titan = w.spawn_unit("C4GDI_TITAN","ally",Vector2(1540,1090))
	check_mixed(miner, titan)
	for pair in [["R3S_FACT", Vector2(1220, 1680)], ["C4GDI_GUARDIAN", Vector2(980, 1420)]]:
		var structure = w._place_building(pair[0], "ally", pair[1], true)
		check_structure(structure, pair[0])
	var codec = preload("res://scripts/save/battle_snapshot.gd").new()
	var snapshot = bytes_to_var(var_to_bytes(codec.capture(w)))
	preload("res://scripts/save/battle_snapshot.gd").new().restore(w,snapshot)
	w.paused = false
	get_tree().paused = false
	for id in ["R3S_FACT", "C4GDI_GUARDIAN"]:
		var matches = w._buildings_for_side("ally").filter(func(b): return b.building_id == id)
		check(not matches.is_empty(), id+" restored")
		if not matches.is_empty(): check_structure(matches.back(), id)
	var titans = w.units.filter(func(u): return u.unit_id=="C4GDI_TITAN" and u.side=="ally")
	check(titans.size()==1, "mixed GDI restored")
	for id in ids:
		var found = w.units.filter(func(u): return u.unit_id==id and u.side=="ally" and UnitSkillLayout.info(u,0).get("active",false))
		check(found.size()==1,id+" saved active")
		if found.is_empty(): continue
		var u = found[0]
		if id in ["R3S_MINER","R3S_DESOL"]:
			var model = model_for(u)
			model._sample(0.0)
			check(model._mode_frame==model.clips["ARMOR" if id=="R3S_MINER" else "STRANS"].frames-1,id+" restored pose")
		if id=="R3S_MINER" and titans.size()==1:
			check_mixed(u,titans[0])
		switch(u,false)
	print("RA3_MODE units=",ids.size()," checks=",checks," failed=",failures)
	screen.free()
	get_tree().quit(1 if failures else 0)

func switch(u,on:bool) -> void:
	var id = u.unit_id
	var q := UnitSkillLayout.index(u,0)
	check(q>=0,id+" Q slot")
	if q<0: return
	if not on:
		u.ability_at(q).tick(10.0)
		if id=="R3MIRAGE": preload("res://scripts/units/ra3_mirage.gd").tick(u,3.0)
	check(u.use_ability(q),id+" cast "+str(on))
	if id in Unit.T1.Alt.PACKERS: Unit.T1.tick(u,1.1)
	check(UnitSkillLayout.info(u,0).get("active",null)==on,id+" active "+str(on))
	if id in ["R3S_DRONE","R3S_KIROV","R3S_HAMMER","R3S_TROOP","R3S_DREAD"]:
		var fx_model = model_for(u)
		fx_model._update_ra3_mode_3d_fx()
		check(not fx_model._ra3_mode_fx.is_empty(),id+" mode effects")
		if id in ["R3S_DREAD","R3S_KIROV"]:
			var outlets := ["FX_FIRE_02"] if id=="R3S_KIROV" else ["FX_SECONDARY_01","FX_SECONDARY_02"]
			check(fx_model._ra3_mode_fx.size()==outlets.size(),id+" outlet count")
			for i in outlets.size():
				var fx = fx_model._ra3_mode_fx[i]
				check(fx.bone==fx_model.bone_indices[outlets[i]] and fx.has("plume"),id+" plume attachment")
		if id=="R3S_DRONE" and on:
			var target = u._battle_world().spawn_unit("MTNK","enemy",u.global_position+Vector2(140,0))
			u._fire_shot(target,true)
			fx_model._sample(0.05)
			check(fx_model.clip_name=="ATKB" and target.special.has("t1_held"),"stasis actual shot")
			fx_model._sample(0.1)
			check(fx_model.clip_name=="ATKB","stasis reload")
			fx_model._sample(0.1)
			fx_model._sample(0.05)
			check(fx_model.clip_name!="ATKB","stasis expired")
			target.free()
		for entry in fx_model._ra3_mode_fx:
			check(entry.node.visible==on,id+" mode visibility")
			if id=="R3S_DRONE": check(entry.bone>=0 and entry.bone==fx_model.bone_indices.ARM03,id+" Arm03")
	if id not in ["R3S_MINER","R3S_DESOL"]: return
	var m = u._ra3_model
	var key := "ARMOR" if id=="R3S_MINER" else "STRANS"
	var last := float(m.clips[key].frames)-1.0
	m._sample(last/float(m.clips[key].fps)*0.5)
	check(is_equal_approx(m._mode_frame,last*0.5),id+" midpoint")
	check(m.parts.ARMOR.visible if key=="ARMOR" else m.clip_name==key,id+" transition")
	m._sample(3.0)
	check(m._mode_frame==(last if on else 0.0),id+" endpoint")
	check(m.parts.ARMOR.visible==on if key=="ARMOR" else m.clip_name!=key,id+" settled")

func check_mixed(miner: Unit, titan: Unit) -> void:
	var ra = model_for(miner)
	var gdi = model_for(titan)
	check(ra.has_method("_attach_ra3_mode_3d_fx") and not ra.has_method("_update_cnc4_ability_3d_fx"), "RA3 renderer")
	check(gdi.has_method("_update_cnc4_ability_3d_fx") and not gdi.has_method("_attach_ra3_mode_3d_fx"), "GDI renderer")
	gdi._sample(0.1)
	check(gdi.rig != null and gdi.rig != ra.rig and not gdi.clips.is_empty(), "independent rigs")
	check(ra.parts.ARMOR.visible, "GDI sampling preserves miner armor")

func check_structure(b, id: String) -> void:
	check(is_instance_valid(b), id+" placed")
	if not is_instance_valid(b): return
	var model = b._cnc4_model
	if model == null:
		model = Cnc4BuildingModel.new_for_data(b.data)
		model.actor = b
		b.add_child(model)
		model._build()
		b._cnc4_model = model
	check(model.is_ra3_building() == (id=="R3S_FACT"), id+" renderer")
	check(model.rig != null and not model.clips.is_empty(), id+" rig")
	model.trigger_door_open()
	model._sample(0.1)
	if id == "R3S_FACT":
		check(model._door_left>0.0 and model.shield_mesh_node==null, id+" native door")
	else:
		check(is_equal_approx(model._ea_unpack_duration("BLDA"),1.5), id+" deploy time")
	var death = preload("res://scripts/render/native_death.gd").for_actor(id, model.is_ra3_building())
	check(death.get_script().resource_path.ends_with("ra3_death.gd" if id=="R3S_FACT" else "cnc4_death.gd"), id+" death")
