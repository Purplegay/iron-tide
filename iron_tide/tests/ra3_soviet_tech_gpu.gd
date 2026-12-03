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
	var pack: Dictionary = GameData.raw_docs["ra3_soviet_tech.json"]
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
	var sheet:=Image.create(960,540,false,Image.FORMAT_RGBA8)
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
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	var coil=roster.R3S_COIL
	var model=coil._cnc4_model
	w.power_low=false
	var seq:=Image.create(800,240,false,Image.FORMAT_RGBA8)
	seq.fill(Color("#394251"))
	var fx=model._mesh_entries.filter(func(e):return e.name.begins_with("SSBASEDEFENSEADVANCED_CHARGE."))[0].node
	var passed:=true
	for j in 4:
		if j==1:coil.special.coil_windup={"left":0.45}
		if j==2:
			coil.special.erase("coil_windup")
			model.trigger_fire()
			model._attack_left=0.55
		if j==3:w.power_low=true
		model._sample(0.0)
		views.R3S_COIL.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		await get_tree().process_frame
		print("COIL ",j," operational=",coil.is_operational()," fx=",fx.visible)
		var tex = fx.material_override.get_shader_parameter("diffuse_map")
		passed=passed and tex!=null and tex.resource_path.ends_with("/FXLightning.png")
		passed=passed and fx.visible==(j in [1,2])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img:Image=views.R3S_COIL.get_texture().get_image()
		var rect:=img.get_used_rect()
		print("COIL_IMAGE ",j," ",hash(img.get_data()))
		var cropped:=img.get_region(rect)
		cropped.convert(Image.FORMAT_RGBA8)
		cropped.resize(roundi(210.0*rect.size.x/rect.size.y),210,Image.INTERPOLATE_LANCZOS)
		seq.blend_rect(cropped,Rect2i(Vector2i.ZERO,cropped.get_size()),Vector2i(j*200+100-cropped.get_width()/2,15))
	seq.save_png(out+"/coil.png")
	print("TECH_GPU ",count," states=",passed)
	get_tree().quit(0 if count==18 and passed else 1)
