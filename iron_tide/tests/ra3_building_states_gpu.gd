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
	var failures := []
	var center: Vector2 = w._buildings_for_side("ally")[0].global_position
	w.center_on(center)
	for i in 35: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var list := []
	for file in ["ra3_soviet_t1.json","ra3_soviet_tech.json","ra3_t1_support.json"]:
		for item in GameData.raw_docs[file].buildings:
			var b=w._place_building(item.id,"ally",center+Vector2(list.size()%5*170,list.size()/5*160),true)
			if b==null or b._cnc4_model==null:
				failures.append(item.id)
				continue
			list.append(b)
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	var nat=w.spawn_unit("R3S_NAT","ally",center+Vector2(150,0))
	var target=w.spawn_unit("MTNK","enemy",nat.global_position+Vector2(190,0))
	nat.attack_target=target
	nat.T1.Tech.designate(nat,target)
	nat.T1.Tech.tick(nat,4.8)
	var v4=w.spawn_unit("R3S_V4","ally",center+Vector2(0,300))
	var mark=w.spawn_unit("MTNK","enemy",v4.global_position+Vector2(340,0))
	v4.T1.Tech.apply_mode(v4,true)
	v4._fire_shot(mark)
	var parent=w.projectiles_root.get_child(-1)
	var support_sheet:=Image.create(640,160,false,Image.FORMAT_RGBA8)
	support_sheet.fill(Color("#394251"))
	var captures: Dictionary={}
	for phase in 2:
		if phase==1: parent._physics_process(parent._arc_dur*0.75)
		for item in w.effects_root.get_children():
			if item.get_script()==preload("res://scripts/world/ra3_support_view.gd"):
				item._process(0.0)
				item.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for item in w.effects_root.get_children():
			if item.get_script()!=preload("res://scripts/world/ra3_support_view.gd") or not item.visible or captures.has(item.kind): continue
			var frame: Image=item.vp.get_texture().get_image()
			var used:=frame.get_used_rect()
			if not used.has_area(): continue
			captures[item.kind]=true
			var tile:=frame.get_region(used)
			tile.convert(Image.FORMAT_RGBA8)
			var zoom:=minf(135.0/used.size.x,135.0/used.size.y)
			tile.resize(maxi(1,roundi(used.size.x*zoom)),maxi(1,roundi(used.size.y*zoom)),Image.INTERPOLATE_LANCZOS)
			support_sheet.blend_rect(tile,Rect2i(Vector2i.ZERO,tile.get_size()),Vector2i(item.kind*160,0)+(Vector2i(160,160)-tile.get_size())/2)
	support_sheet.save_png(out+"/support.png")
	print("SUPPORT_2D ",captures)
	if captures.size()!=4: failures.append("2D support")
	var sheet:=Image.create(1440,1600,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("#394251"))
	var previous := {}
	var count := 0
	for state in 4:
		var views := {}
		for b in list:
			var m=b._cnc4_model
			b.under_construction=state==0
			b.build_total=10.0
			b.build_elapsed=4.0 if state==0 else 10.0
			m._buildup_left=0.0
			m._sample(0.1)
			m.set_damaged(state>=2)
			if state==3:
				b._on_water=false
				if not Ra3Wreck.spawn_building(b):
					failures.append(b.building_id+" wreck")
					continue
				var debris=w.effects_root.get_child(-1)
				debris._process(0.34*BattleClock.NORMAL_SCALE)
				views[b.building_id]=debris.viewport
			else:
				views[b.building_id]=m.viewport
			views[b.building_id].render_target_update_mode=SubViewport.UPDATE_ALWAYS
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var index := 0
		for key in views:
			var img: Image=views[key].get_texture().get_image()
			var rect := img.get_used_rect()
			var digest := hash(img.get_data())
			print("BUILDING ",key," state=",state," rect=",rect," hash=",digest)
			if rect.has_area():
				var crop:=img.get_region(rect)
				crop.convert(Image.FORMAT_RGBA8)
				var sc:=minf(154.0/rect.size.x,187.0/rect.size.y)
				crop.resize(maxi(1,roundi(rect.size.x*sc)),maxi(1,roundi(rect.size.y*sc)),Image.INTERPOLATE_LANCZOS)
				var pos:=Vector2i(index%9*160,(state*2+index/9)*200)
				sheet.blend_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),pos+(Vector2i(160,200)-crop.get_size())/2)
				count+=1
			if previous.get(key)==digest: failures.append(key+" identical "+str(state))
			previous[key]=digest
			index+=1
			views[key].render_target_update_mode=SubViewport.UPDATE_DISABLED
	sheet.save_png(out+"/buildings.png")
	var vp:=SubViewport.new()
	vp.size=Vector2i(1200,240)
	vp.transparent_bg=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var fx:=Node2D.new()
	vp.add_child(fx)
	fx.draw.connect(func():
		for i in 5:
			preload("res://scripts/units/ra3_protocol_fx.gd").vacuum_art(fx,Vector2(120+i*240,120),108.0,{"age":[1.0,4.5,6.0,8.25,9.2][i],"delay":3.0,"duration":8.0})
	)
	fx.queue_redraw()
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:=vp.get_texture().get_image()
	image.save_png(out+"/vacuum.png")
	for i in 5:
		if not image.get_region(Rect2i(i*240,0,240,240)).get_used_rect().has_area(): failures.append("vacuum "+str(i))
	print("BUILDING_GPU ",count," failures=",failures)
	get_tree().quit(0 if count==72 and failures.is_empty() else 1)
