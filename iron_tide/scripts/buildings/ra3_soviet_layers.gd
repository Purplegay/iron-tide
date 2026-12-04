extends RefCounted
## Unified 4-way grid facing aligned with Cnc4BuildingModel (default facing=1 -> SE +90°, view yaw -45°/315°).
static func angle(_data: Dictionary, facing: int) -> float:
	return float(posmod(facing, 4)) * (PI * 0.5)

static func visible_part(name: String, layer: String, building: bool, wet: bool, unloading: bool, preview := false) -> bool:
	if name.ends_with(".FX_LIGHTNINGCHARGE"): return false
	if layer=="SBAIRFIELD_LIGHTS": return not building and not preview
	if layer.is_empty(): return true
	if "SCAFFOLD" in layer: return building
	if layer in ["SUMCV_TRANS","SUSURVEYOR_UNPACK"]: return building
	if layer=="ORE_GOLD_SKN": return unloading and not building
	if layer=="SBREFINERY_ARM_SKN":
		if name.ends_with(".TABLE_WATER"): return wet
		if name.ends_with(".TABLE"): return not wet
	if layer.begins_with("SBWALLHUB"): return false
	if "PLATFORM" in layer:
		if preview: return false
		if layer.ends_with("_BLD") and not building: return false
		if layer in ["SBREFINERY_PLATFORM","SBOUTPOST_PLATFORM","SBSUPERWEAPONADVANCED_PLATFORM","SBPOWERPLANTADVANCED_PLATFORM","SBAIRFIELD_PLATFORM"] and building: return false
		if name.ends_with(".BIB"): return not wet
		if layer.begins_with("SBWARFACTORY_PLATFORM") and not name.ends_with(".PLATFORM"): return true
		return wet
	return true

static func additive(part:Dictionary) -> bool:
	return part.get("layer","") in ["SSBASEDEFENSEADVANCED_CHARGE","SBAIRFIELD_LIGHTS"] or str(part.name).ends_with(".COILEFFECTS")

static func update_doors(model,step:float,building:bool) -> void:
	var mask:=0
	var airport=model.actor
	for plane in UnitLogistics.home_members(airport):
		if not is_instance_valid(plane) or plane.hp<=0 or plane.logistics.home!=airport:continue
		var slot:int=plane.logistics.dock_slot
		if slot<0 or slot>=4:continue
		if plane.logistics.air_lift<0.98 or (plane.logistics.air_state=="returning" and plane.global_position.distance_to(airport.global_position)<180.0):
			mask|=1<<slot
	if model._door_left>0:mask|=16
	for i in 5:
		model.air_doors[i]=0.0 if building else move_toward(model.air_doors[i],1.0 if (mask & (1<<i))!=0 else 0.0,step/0.66)

static func on_water(b) -> bool:
	return b._on_water or b.data.get("water_bound",false) or b.battle.in_water_world(b.global_position)

static func wall_pose(model, mask: int) -> void:
	var hub := WallArt.soviet_hub(mask)
	# 原始墙柱宽约 35.16，模型与地图合计缩放 0.96，横向补足一个 40 像素格。
	var width: float = WallArt.CELL / (35.16 * model.model_scale * 1.5) if hub else 1.0
	model.hull.scale = Vector3(width, 1.0, width) * model.model_scale
	for i in model.source.meshes.size():
		var layer: String = model.source.meshes[i].get("layer", "")
		model._mesh_entries[i].node.visible = layer == "SBWALLHUB" if hub else layer.is_empty()

static func sample(model, step: float) -> void:
	if model.actor.building_id == "R3S_WALL":
		if model.t1_state != model.actor.soviet_wall_mask:
			wall_pose(model, model.actor.soviet_wall_mask)
			model.t1_state = model.actor.soviet_wall_mask
		return
	var b = model.actor
	var wet: bool = on_water(b)
	var progress := 1.0
	if b.under_construction: progress = clampf(b.build_elapsed/maxf(0.01,b.build_total),0,1)
	elif b._cnc4_unpack_left>0:
		progress=1.0-clampf(b._cnc4_unpack_left/maxf(0.01,b._cnc4_unpack_total),0,1)
	elif model._buildup_left>0: progress = 1.0-model._buildup_left/maxf(0.01,model._buildup_duration)
	elif model._repack_left>0: progress = model._repack_left/maxf(0.01,model._repack_duration)
	var building := progress<1.0
	if b.building_id=="R3S_VAC" and not building and model.clips.has("OPN"):
		var opening:Dictionary=model.clips.OPN
		var span:=maxf(1.0,float(opening.frames)-1)
		model.vac_open=move_toward(model.vac_open,1.0 if b.sw_ready() else 0.0,step*float(opening.fps)/span)
		if model.vac_open>0 and model.vac_open<1:model._sample_channels(opening,model.vac_open*span)
	var charge:=-1.0
	var online:bool=not building and b.is_operational()
	if b.building_id=="R3S_COIL" and online:
		if b.special.has("coil_windup"):
			charge=clampf(1.0-float(b.special.coil_windup.left)/float(b.data.fire_delay),0,1)
		elif model._attack_left>0:charge=model._attack_left/model._attack_duration
	if b.building_id=="R3S_AIR":update_doors(model,step,building)
	var unload := -1.0
	if b.building_id=="R3S_REF" and not b.refinery_traffic.waiting.is_empty():
		var miner = b.refinery_traffic.waiting[0].get_ref()
		if is_instance_valid(miner) and miner.harvest_state=="unloading":
			unload = 1.0-clampf(miner._unload_timer/maxf(0.001,miner.unload_time),0,1)
	# TRANS_Unload plays the arm and ore return simultaneously after DOCKING_ACTIVE.
	if building or unload>=0:
		model.t1_return=-1.0
	elif model.t1_state in [4,5]:
		model.t1_return=0.0
	if model.t1_return>=0:
		var back: Dictionary=model.clips["SBREFINERY_ARM_SKN:EMPTY"]
		model.t1_return+=step*float(back.fps)/maxf(1.0,float(back.frames)-1.0)
		if model.t1_return>=1.0: model.t1_return=-1.0
	var returning: bool=model.t1_return>=0
	sample_layers(model, b.building_id, wet, progress, building, step, online, charge, unload, returning)

# Detached sale visuals share the construction layers without querying a retired actor.
static func sample_layers(model, id: String, wet: bool, progress: float, building: bool, step: float, online := false, charge := -1.0, unload := -1.0, returning := false) -> void:
	var state := int(wet)+2*int(building)+4*int(unload>=0)+8*int(returning)
	if id in ["R3S_COIL","R3S_AIR","R3S_REACTOR"]:
		state+=16*int(charge>=0)+32*int(online)
	if state!=model.t1_state:
		model.t1_state=state
		for i in model.source.meshes.size():
			var p: Dictionary = model.source.meshes[i]
			var layer_name: String=p.get("layer","")
			var replaced: bool = building and layer_name.is_empty() and id in ["R3S_YARD","R3S_POST"]
			var show:=not replaced and visible_part(p.name,layer_name,building,wet,unload>=0 or returning)
			if layer_name=="SSBASEDEFENSEADVANCED_CHARGE":show=charge>=0
			elif layer_name=="SBAIRFIELD_LIGHTS" or str(p.name).ends_with(".COILEFFECTS"):show=online
			model._mesh_entries[i].node.visible=show
	model.t1_door=0.0 if building else move_toward(model.t1_door,1.0 if model._door_left>0 else 0.0,step/0.66)
	for layer: String in model.source.get("t1_layers",[]):
		var key := layer+":"+layer
		var phase := progress
		if layer=="SSBASEDEFENSEADVANCED_CHARGE":
			if charge<0:continue
			phase=charge
		elif layer=="SBSUPERWEAPONADVANCED_MISSLE_SKN" and not building:
			key=layer+":FIRE"
			phase=0.0
			if model.vac_launch>=0:
				var fire:Dictionary=model.clips[key]
				model.vac_launch+=step*float(fire.fps)/maxf(1,float(fire.frames)-1)
				phase=model.vac_launch
				if phase>=1:model.vac_launch=-1.0
		elif layer.begins_with("SBAIRFIELD_DOOR_") and not building:
			key=layer+":OPN"
			phase=model.air_doors[int(layer.get_slice("_",2))-1]
		elif layer=="SBREFINERY_ARM_SKN" and not building:
			key=layer+(":UNLOAD" if unload>=0 else ":EMPTY")
			phase=unload if unload>=0 else (model.t1_return if returning else 1.0)
		elif layer=="ORE_GOLD_SKN":
			if unload<0 and not returning: continue
			key=layer+(":SBRE" if returning else ":SBRU")
			phase=model.t1_return if returning else unload
		elif building and model.clips.has(layer+":BLD"): key=layer+":BLD"
		elif "DOOR" in layer:
			if model.clips.has(layer+":OPEN"): key=layer+":OPEN"
			phase=model.t1_door
		elif not building and model.clips.has(layer+":IDLA"):
			key=layer+":IDLA"
			var loop: Dictionary=model.clips[key]
			phase=fposmod(model._clip_time*float(loop.fps),maxf(1.0,float(loop.frames)-1.0))/maxf(1.0,float(loop.frames)-1.0)
		elif not building and model.clips.has(layer+":BLD"): key=layer+":BLD"
		elif not building: continue
		if not model.clips.has(key): continue
		var clip: Dictionary=model.clips[key]
		model._sample_channels(clip,clampf(phase,0,1)*maxf(0,float(clip.frames)-1.0))
		if layer=="SSBASEDEFENSEADVANCED_CHARGE":
			var tip:int=model.bone_indices["BONE_CONTACT_POINT_04"]
			var root:int=model.rig.find_bone(layer+"_0_bone_cef3087b")
			if root>=0:model.rig.set_bone_pose_position(root,model.rig.get_bone_global_pose(tip).origin)

static func idle_clip(actor: Building, clips: Dictionary) -> String:
	if actor.building_id=="R3S_VAC" and actor.sw_ready() and clips.has("IDLB"):return "IDLB"
	if actor.building_id=="R3S_POST" and clips.has("SBOUTPOST"): return "SBOUTPOST"
	return ""

static func door_hold(actor: Building, left: float, phase: float, pre_open: bool) -> float:
	if actor.building_id == "R3S_FACT":
		return maxf(left, 0.66 if pre_open else 3.0 + (1.0-phase)*0.66)
	return maxf(left, 1.6 if pre_open else 1.0)
