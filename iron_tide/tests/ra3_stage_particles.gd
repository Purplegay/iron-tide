extends Node
const FX = preload("res://scripts/world/ra3_stage_particles.gd")
var checks := 0
var failures := 0

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func _ready() -> void:
	call_deferred("_run")

func rig_for(id: String) -> Skeleton3D:
	var rig := Skeleton3D.new()
	var folder := "res://assets/ra3/t1_soviet/"+id+"/"
	if id == "R3REAPER": folder = "res://assets/ra3/soviet/R3REAPER/"
	var skin: Dictionary = AssetIO.load_json(folder+"skin.json",{})
	add_child(rig)
	for b in skin.bones:
		var i := rig.add_bone(b.name)
		rig.set_bone_parent(i,int(b.parent))
		rig.set_bone_rest(i,Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)),Ra3BoneAnimation.vector(b.position)))
	rig.reset_bone_poses()
	rig.force_update_all_bone_transforms()
	return rig

class Water:
	extends RefCounted
	var wet := true
	var seen := true
	func in_water_world(_point): return wet
	func position_visible_to(_side,_point): return seen

func transitions() -> void:
	var world := Water.new()
	var body := Node3D.new()
	add_child(body)
	var rec := {"native":body,"root":body}
	var rig := rig_for("R3S_AIR")
	var model := {"rig":rig,"_buildup_left":0.0,"vac_launch":-1.0}
	var b := Building.new()
	b.building_id = "R3S_AIR"
	b.hp = 100
	b.max_hp = 100
	b._on_water = true
	b.under_construction = true
	b.build_total = 10
	b.build_elapsed = 4
	FX.building(rec,b,model,0.03)
	check(rec.sdk_fx.size() >= 5,"water construction")
	var old: Node3D = rec.sdk_fx.values()[0][0]
	b.under_construction = false
	FX.building(rec,b,model,0.03)
	check(rec.sdk_fx.is_empty() and not old.visible and old.is_queued_for_deletion(),"finish")
	b.hp = 45
	FX.building(rec,b,model,0.03)
	var smoke_count: int = rec.sdk_fx.size()
	b.hp = 15
	FX.building(rec,b,model,0.03)
	check(smoke_count > 0 and rec.sdk_fx.size() > smoke_count,"severity")
	b.hp = 100
	FX.building(rec,b,model,0.03)
	check(rec.sdk_fx.is_empty(),"repair")
	const Layers = preload("res://scripts/buildings/ra3_soviet_layers.gd")
	var coast := {"_on_water":true,"data":{},"battle":world,"global_position":Vector2.ZERO}
	world.wet = false
	check(Layers.on_water(coast),"placement water overrides dry path")
	coast._on_water = false
	check(not Layers.on_water(coast),"dry sale")
	coast.data.water_bound = true
	check(Layers.on_water(coast),"water-only platform")
	coast.data.clear()
	world.wet = true
	check(Layers.on_water(coast),"path water")
	var stage_node := Ra3World3DStage.new()
	stage_node.battle = {"fog":{"building_memory":{"shown":{}}}}
	rec.last_seen = Vector2.ZERO
	rec.parts = []
	b.hp = 45
	FX.building(rec,b,model,0.03)
	var hidden: Node3D = rec.sdk_fx.values()[0][0]
	var second := Building.new()
	second.building_id = "R3S_REACTOR"
	second.hp = 100
	second.max_hp = 100
	second.under_construction = true
	second._on_water = true
	second.build_total = 10
	second.build_elapsed = 2
	var other_body := Node3D.new()
	add_child(other_body)
	var other := {"native":other_body}
	var other_model := {"rig":rig_for(second.building_id),"_buildup_left":0.0}
	FX.building(other,second,other_model,0.03)
	check(not other.sdk_fx.is_empty() and rec.sdk_fx.values()[0][0]==hidden and hidden.visible,"placing reactor preserves airfield")
	var reactor_fx: Node3D = other.sdk_fx.values()[0][0]
	check(not stage_node._remembered(rec) and not rec.has("sdk_fx") and hidden.is_queued_for_deletion(),"fog without memory")
	FX.building(rec,b,model,0.03)
	check(rec.sdk_fx.size()==smoke_count and rec.sdk_fx.values()[0][0]!=hidden,"visible again")
	stage_node.battle.fog.building_memory.shown[rec.last_seen] = true
	check(stage_node._remembered(rec) and not rec.has("sdk_fx") and rec.has("frozen"),"fog with memory")
	check(reactor_fx.visible and not reactor_fx.is_queued_for_deletion(),"airfield fog preserves reactor")
	FX.building(rec,b,model,0.03)
	var restored: Node3D = rec.sdk_fx.values()[0][0]
	second.hp = 0
	FX.building(other,second,other_model,0.03)
	check(reactor_fx.is_queued_for_deletion() and restored.visible and not restored.is_queued_for_deletion(),"removing reactor preserves airfield")
	FX.clear(rec)
	other_model.rig.free()
	other_body.free()
	second.free()
	stage_node.free()
	var sold := {"world":world,"building_id":"R3S_AIR","wet":Layers.on_water(coast),"collapsing":false,"global_position":Vector2.ZERO,"model":model,"progress":0.7}
	FX.sale(rec,sold,0.03)
	check(rec.sdk_fx.size()==3,"sale")
	world.seen = false
	FX.sale(rec,sold,0.03)
	check(not body.visible and not rec.has("sdk_fx"),"sale fog")
	body.show()
	b.free()
	rig.free()
	rig = rig_for("R3S_TWIN")
	model.rig = rig
	var u := Unit.new()
	u.unit_id = "R3S_TWIN"
	u.is_air = true
	u.hp = 100
	u.max_hp = 100
	var stage := {"battle":world,"water_y_3d":2.0}
	body.position.y = 32.0
	FX.unit(rec,u,body,model,stage,0.03)
	check(rec.sdk_fx.size()==1,"rotor")
	var wave: Node3D = rec.sdk_fx.values()[0][0]
	check(absf(wave.global_position.y - 2.6)<0.01,"downwash surface")
	world.wet = false
	FX.unit(rec,u,body,model,stage,0.03)
	check(rec.sdk_fx.is_empty() and not wave.visible,"rotor exit")
	FX.clear(rec)
	rig.free()
	rig = rig_for("R3S_CONS")
	rec.body = body
	var death := {"_uid":"R3S_CONS","_age":0.0,"_anim_dur":1.2,"_death_kind":5,"_in_water":false,"_sdk_crush":false,"_sdk_mode":false}
	FX.death(rec,death,rig,0.03)
	check(rec.sdk_fx.size()==1,"shock")
	death._age = 1.0
	FX.death(rec,death,rig,0.03)
	check(not rec.has("sdk_fx"),"death cleanup")
	u.free()
	rig.free()
	body.free()
	print("SDK_TRANSITIONS_DONE")

func _run() -> void:
	FX.setup()
	var declarations := 0
	var reused := 0
	var buildings := 0
	var units := 0
	var bit := 1
	for key in "wet move accel hurt severe build sold frost dead shock burn radiation enter exit stun fire mode selected launch deploy splat".split(" "):
		check(int(FX.bank.flags[key]) == bit,key)
		bit <<= 1
	for name_ in FX.bank.recipes:
		var mesh := FX.mesh_for(name_)
		check(mesh != null and mesh.surface_get_material(0).albedo_texture != null,name_)
	for id in FX.bank.objects:
		var obj: Dictionary = FX.bank.objects[id]
		var n: int = obj.rules.size()+obj.reuse.size()
		if obj.building: buildings += n
		else: units += n
		reused += obj.reuse.size()
		if obj.rules.is_empty(): continue
		var rig := rig_for(id)
		var body := Node3D.new()
		add_child(body)
		var rec := {}
		for row in obj.rules:
			var bits := int(row[0])
			FX.apply(rec,body,rig,id,bits,0.03)
			var found := false
			for slot in rec.sdk_fx.values():
				if slot[2] != row[2]: continue
				if row[3] is String and not row[3].is_empty() and slot[1] != rig.find_bone(row[3]): continue
				if row[3] is Array and not slot[0].position.is_equal_approx(Vector3(row[3][0],row[3][1],row[3][2])): continue
				found = true
			check(found,id+" "+str(row))
			declarations += 1
		FX.clear(rec)
		check(not rec.has("sdk_fx"),id+" cleanup")
		body.free()
		rig.free()
	check(buildings==284 and units==319 and declarations+reused==603,"coverage")
	print("SDK_BINDINGS buildings=",buildings," units=",units," stage=",declarations," reused=",reused)
	var history := {}
	check(FX.movement(history,false,0,0.03)==0,"dry")
	check(FX.movement(history,true,8,0.03)&FX.ENTER != 0,"enter")
	check(FX.movement(history,false,8,0.03)&FX.EXIT != 0,"exit")
	check(FX.damage(50,100)==FX.HURT and FX.damage(28,100)==FX.SEVERE and FX.damage(90,100)==0,"hp")
	for pair in [["R3S_YARD",FX.BUILD],["R3S_POST",FX.BUILD],["R3S_AIR",FX.SOLD|FX.WET],["R3S_VAC",FX.LAUNCH],["R3S_BARR",FX.FROST],["R3S_DREAD",FX.MOVE|FX.WET],["R3S_TWIN",FX.WET],["R3S_GRIND",FX.MODE],["R3REAPER",FX.ACCEL],["R3S_CONS",FX.STUN],["R3S_ENG",FX.DEAD|FX.BURN],["R3S_BEAR",FX.DEAD|FX.RADIATION]]:
		check(not FX.matches(pair[0],pair[1]).is_empty(),str(pair))
	for hp in [100,51,50,29,28,1]:
		check(FX.owns_damage("R3S_POST",hp,100)==(hp<=28),"post damage "+str(hp))
		check(FX.owns_damage("R3S_AIR",hp,100)==(hp<=50),"airfield damage "+str(hp))
	transitions()
	var actors := []
	var rig := rig_for("R3S_GRIND")
	for i in 200:
		var body := Node3D.new()
		add_child(body)
		var rec := {"native":body}
		FX.apply(rec,body,rig,"R3S_GRIND",FX.WET|FX.MOVE|FX.MODE,0.03)
		actors.append(rec)
	var nodes := get_tree().get_node_count()
	var times := PackedInt64Array()
	for frame in 120:
		var start := Time.get_ticks_usec()
		for rec in actors: FX.apply(rec,rec.native,rig,"R3S_GRIND",FX.WET|FX.MOVE|FX.MODE,0.03)
		times.append(Time.get_ticks_usec()-start)
	times.sort()
	check(nodes==get_tree().get_node_count(),"stable node count")
	print("SDK_SYNC 200 x 120 median_us=",times[60]," p95_us=",times[113]," emitters=",actors[0].sdk_fx.size()*200)
	for rec in actors:
		FX.clear(rec)
		rec.native.free()
	rig.free()
	print("STAGE_PARTICLES checks=",checks," failures=",failures)
	get_tree().quit(int(failures>0))

