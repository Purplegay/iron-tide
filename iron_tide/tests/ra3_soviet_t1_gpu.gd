extends Node
func _ready() -> void:
	var out := OS.get_environment("IRON_OUT")
	if out.is_empty() or DisplayServer.get_name()=="headless":
		get_tree().quit(2)
		return
	BattleRequest.configure_skirmish("iron_tide",{"country":"苏联 (RA3)","enemy_country":"苏俄","opening":"prebuilt","map_layout":"coast","map_size":3200,"fog_of_war":false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	var w = screen.battle
	var pack: Dictionary = GameData.raw_docs["ra3_soviet_t1.json"]
	var center: Vector2 = w._buildings_for_side("ally")[0].global_position
	w.center_on(center)
	print("HUD ",screen.hud._building_catalog()," ",screen.hud.prod_tab," ",screen.hud.prod_box.get_child_count())
	
	for i in 35: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("HUD ready ",screen.hud._prod_buttons.keys())
	var base := get_viewport().get_texture().get_image()
	base.resize(1166,656,Image.INTERPOLATE_LANCZOS)
	base.save_png(out+"/base.png")
	var views := {}
	var roster := {}
	var refinery
	var i := 0
	for item in pack.buildings+pack.units:
		var p := center + Vector2((i%5-2)*125,(i/5-2)*110)
		var building := GameData.is_building(item.id)
		var actor = w._place_building(item.id,"ally",p,true) if building else w.spawn_unit(item.id,"ally",p)
		i+=1
		if actor==null: continue
		roster[item.id]=actor
		if item.id=="R3S_REF": refinery=actor
		var model = actor._cnc4_model if building else actor._ra3_model
		if model==null: continue
		if item.id=="R3S_CONS": print("CONS ",model.clip_name," ",model.parts["MOLOTOV"].visible," ",model._ra3_visibility_parts.keys())
		var vp = model.find_children("*","SubViewport",true,false)
		if not vp.is_empty():
			views[item.id]=vp[0]
			vp[0].render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for j in 15: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var count:=0
	var sheet:=Image.create(960,720,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("#394251"))
	for key in views:
		var img: Image = views[key].get_texture().get_image()
		var rect:=img.get_used_rect()
		print(key," ",img.get_size()," ",rect)
		if rect.has_area():
			img.save_png(out+"/"+key+".png")
			var crop:=img.get_region(rect)
			crop.convert(Image.FORMAT_RGBA8)
			var scale:=minf(150.0/rect.size.x,150.0/rect.size.y)
			crop.resize(maxi(1,int(rect.size.x*scale)),maxi(1,int(rect.size.y*scale)),Image.INTERPOLATE_LANCZOS)
			var pos:=Vector2i(count%6*160,count/6*180)
			sheet.blend_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),pos+(Vector2i(160,160)-crop.get_size())/2)
			count+=1
	sheet.save_png(out+"/sheet.png")
	var board := SubViewport.new()
	board.size=sheet.get_size()
	add_child(board)
	var bg:=TextureRect.new()
	bg.texture=ImageTexture.create_from_image(sheet)
	board.add_child(bg)
	var index:=0
	for id in views:
		var label:=Label.new()
		label.text=GameData.building_index.get(id,GameData.unit_index.get(id,{})).name
		label.position=Vector2(index%6*160,index/6*180+153)
		label.size=Vector2(160,24)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		board.add_child(label)
		index+=1
	board.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	board.get_texture().get_image().save_png(out+"/roster.png")
	var model=refinery._cnc4_model
	refinery.set_physics_process(false)
	refinery.set_process(false)
	refinery.under_construction=true
	refinery.build_total=20
	refinery.build_elapsed=9
	for k in 12:
		model._sample(0.1)
		await RenderingServer.frame_post_draw
	views.R3S_REF.get_texture().get_image().save_png(out+"/construction.png")
	print("REF_BUILD ",model._clip_name," ",model.t1_state)
	refinery.under_construction=false
	var miner=w.spawn_unit("R3S_MINER","ally",refinery.global_position)
	miner.set_physics_process(false)
	miner.harvest_state="unloading"
	miner._unload_timer=miner.unload_time*0.5
	refinery.refinery_traffic.waiting.push_front(weakref(miner))
	for k in 12:
		model._sample(0.1)
		await RenderingServer.frame_post_draw
	views.R3S_REF.get_texture().get_image().save_png(out+"/unload.png")
	print("REF_UNLOAD ",model.t1_state)
	var sea=w._place_building("R3S_REF","ally",Vector2(2990,1750),true)
	var marine=sea._cnc4_model
	var sv=marine.find_children("*","SubViewport",true,false)[0]
	sv.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for k in 8:
		marine._sample(0.1)
		await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png(out+"/water.png")
	print("REF_WATER ",marine.t1_state)
	var rider=w.spawn_unit("R3S_CONS","ally",center)
	var walker=w.spawn_unit("R3S_SICKLE","ally",center)
	var lifts_ok:=true
	for actor in [rider,walker]:
		actor.set_physics_process(false)
		var mesh=actor._ra3_model
		mesh.sync_pose(true)
		var base_y:float=mesh.draw_rect.position.y
		if actor==rider:
			actor.special.para_height=115.0
			actor.special.para_age=0.0
			actor.special.t1_fall_rate=1.0
		else:
			actor.special.t1_jump={"time":1.0,"flight":1.0}
		mesh.sync_pose(true)
		var offset:float=base_y-mesh.draw_rect.position.y
		print("T1_LIFT ",actor.unit_id," ",offset)
		lifts_ok=lifts_ok and is_equal_approx(offset,115.0 if actor==rider else 90.0)
	var canvas:=SubViewport.new()
	canvas.size=Vector2i(1024,320)
	canvas.transparent_bg=true
	canvas.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(canvas)
	var samples:Array=[]
	for kind in ["fire","mine","roar","ray"]:
		var sample=preload("res://scripts/units/ra3_soviet_feedback.gd").new()
		sample.kind=kind
		sample.position=Vector2(128+samples.size()*256,160)
		sample.age=0.35*sample.duration
		canvas.add_child(sample)
		sample.set_process(false)
		samples.append(sample)
	for k in 3: await RenderingServer.frame_post_draw
	var result:Image=canvas.get_texture().get_image()
	result.save_png(out+"/skill-feedback.png")
	for k in 4:
		var bounds:=result.get_region(Rect2i(k*256,0,256,320)).get_used_rect()
		print("T1_FX ",samples[k].kind," ",bounds)
		lifts_ok=lifts_ok and bounds.has_area()
		samples[k]._process(2.1*BattleClock.NORMAL_SCALE)
		lifts_ok=lifts_ok and samples[k].is_queued_for_deletion()
	var phases_ok: bool=model.t1_state==4
	miner.harvest_state="to_node"
	model._sample(1.5)
	phases_ok=phases_ok and model.t1_state==8 and is_equal_approx(model.t1_return,0.5)
	print("REF_RETURN ",model.t1_state," ",model.t1_return)
	model._sample(1.5)
	phases_ok=phases_ok and model.t1_state==0 and model.t1_return<0
	for id in ["R3S_YARD","R3S_POST"]:
		var site=roster[id]
		var visual=site._cnc4_model
		site.start_cnc4_unpack()
		site._cnc4_unpack_left=site._cnc4_unpack_total*0.5
		visual._sample(0.1)
		var half:bool=deployment_visible(visual,true)
		site._cnc4_unpack_left=0
		visual._sample(0.1)
		var complete:bool=deployment_visible(visual,false)
		print("DEPLOY ",id," ",half," ",complete)
		phases_ok=phases_ok and half and complete
	var factory=roster.R3S_FACT._cnc4_model
	factory._door_left=0
	factory.t1_door=0
	factory.trigger_door_open()
	factory._sample(0.66)
	var door_ok:bool=is_equal_approx(factory.t1_door,1.0) and is_equal_approx(factory._door_left,3.66)
	factory._door_left=0
	factory._sample(0.33)
	door_ok=door_ok and is_equal_approx(factory.t1_door,0.5)
	factory._sample(0.33)
	door_ok=door_ok and is_zero_approx(factory.t1_door)
	print("FACT_DOOR ",door_ok)
	phases_ok=phases_ok and door_ok
	var crossings:={"R3S_FROG":["TRANS","TRANS",true,false],"R3S_MINER":["WTRA","WTRA",false,true],"R3S_MCV":["WTR","WTR2",false,true],"R3S_RAY":["TRANS1","TRANS2",false,false]}
	for id in crossings:
		var vehicle=roster[id]
		var visual=vehicle._ra3_model
		var expected:Array=crossings[id]
		var origin:Vector2=vehicle.position
		vehicle.position=Vector2(1650,1750)
		visual._sample(5.0)
		var ok:=true
		for j in 2:
			vehicle.position=Vector2(2050 if j==0 else 1650,1750)
			visual._sample(0.02)
			ok=ok and visual.clip_name==expected[j] and visual._shore_reverse==expected[j+2]
			var first:float=visual._shore_frame
			visual._sample(0.02)
			ok=ok and (visual._shore_frame<first if expected[j+2] else visual._shore_frame>first)
			visual._sample(5.0)
			ok=ok and visual._shore_clip.is_empty()
		vehicle.position=origin
		print("SHORE_POSE ",id," ",ok)
		phases_ok=phases_ok and ok
	print("T1_GPU ",count," lifts_and_fx=",lifts_ok," phases=",phases_ok)
	get_tree().quit(0 if lifts_ok and count==22 and marine.t1_state==1 and phases_ok else 1)

func deployment_visible(model, unpacking:bool) -> bool:
	var main:=false
	var transition:=false
	for i in model.source.meshes.size():
		if not model._mesh_entries[i].node.visible: continue
		var layer:String=model.source.meshes[i].get("layer","")
		if layer.is_empty(): main=true
		if layer in ["SUMCV_TRANS","SUSURVEYOR_UNPACK"]: transition=true
	return transition==unpacking and main!=unpacking

