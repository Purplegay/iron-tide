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
	var views := {}
	var i := 0
	for id in ["R3MIRAGE","R3FUTURE","R3HARBINGER","R3APOC","R3TESLA","R3REAPER","R3S_AA","R3S_AIR","R3S_AKULA","R3S_BARR","R3S_BEAR","R3S_BIKE","R3S_BUNKER","R3S_COIL","R3S_CONS","R3S_CRANE","R3S_DESOL","R3S_DREAD","R3S_DRONE","R3S_ENG","R3S_FACT","R3S_FLAK","R3S_FROG","R3S_GRIND","R3S_HAMMER","R3S_IRON","R3S_KIROV","R3S_LAB","R3S_MCV","R3S_MIG","R3S_MINER","R3S_NAT","R3S_NAV","R3S_POST","R3S_POWER","R3S_RAY","R3S_REACTOR","R3S_REF","R3S_SENTRY","R3S_SICKLE","R3S_SPUT","R3S_TROOP","R3S_TWIN","R3S_V4","R3S_VAC","R3S_WALL","R3S_YARD"]:
		var item={"id":id}
		var p := center + Vector2((i%5-2)*125,(i/5-2)*110)
		var building := GameData.is_building(item.id)
		var actor = w._place_building(item.id,"ally",p,true) if building else w.spawn_unit(item.id,"ally",p)
		i+=1
		if actor==null: continue
		var model = actor._cnc4_model if building else actor._ra3_model
		if model==null: continue
		var shaders:Dictionary={}
		if building:
			var arch:=false
			for m in model.materials:
				if m!=null and m.shader==Ra3UnitModel.OBJECT_SHADER and m.get_shader_parameter("architecture")==true:arch=true
			if not arch:failures.append(id+" architecture")
		for mat in ([model._body_material,model._tread_material] if id=="R3MIRAGE" else model.materials):
			if mat==null or mat.shader==null: continue
			shaders[mat.shader.resource_path]=true
			if mat.shader == Ra3UnitModel.OBJECT_SHADER or mat.shader == preload("res://shaders/ra3_gunship_fx.gdshader"):
				if mat.get_shader_parameter("diffuse_map")==null: failures.append(id+" diffuse_map")
		if not shaders.has("res://shaders/ra3_object_surface.gdshader"): failures.append(id)
		print("SURFACE ",id," ",shaders.keys())
		views[id] = model.viewport
		model.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var support = preload("res://scripts/world/ra3_support_models.gd")
	for id in support.IDS:
		var vp := SubViewport.new()
		vp.size = Vector2i(256,256)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var body := Node3D.new()
		vp.add_child(body)
		support.mount(body,id,1.0,null,Color.ROYAL_BLUE)
		var cam := Camera3D.new()
		vp.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		var meshes:=body.find_children("*","MeshInstance3D",true,false)
		if meshes.is_empty():
			failures.append(id+" missing mesh")
			continue
		var bounds:AABB=meshes[0].get_aabb()
		for mesh in meshes:bounds=bounds.merge(mesh.get_aabb())
		cam.size = bounds.size.length() * 1.08
		cam.position = bounds.get_center() + Vector3(45,120,135)
		cam.look_at(bounds.get_center())
		preload("res://scripts/units/ra3_lighting.gd").install(body)
		views[id]=vp
	for j in 15: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var count:=0
	var sheet:=Image.create(1280,1260,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("#394251"))
	for key in views:
		var img: Image = views[key].get_texture().get_image()
		var rect:=img.get_used_rect()
		print(key," ",img.get_size()," ",rect)
		if key in support.IDS and (rect.position.x<=0 or rect.position.y<=0 or rect.end.x>=img.get_width() or rect.end.y>=img.get_height()): failures.append(key)
		if rect.has_area():
			if OS.get_environment("IRON_SAVE_IMAGES")!="1":
				count+=1
				continue
			img.save_png(out+"/"+key+".png")
			var crop:=img.get_region(rect)
			crop.convert(Image.FORMAT_RGBA8)
			var scale:=minf(150.0/rect.size.x,150.0/rect.size.y)
			crop.resize(maxi(1,int(rect.size.x*scale)),maxi(1,int(rect.size.y*scale)),Image.INTERPOLATE_LANCZOS)
			var pos:=Vector2i(count%8*160,count/8*180)
			sheet.blend_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),pos+(Vector2i(160,160)-crop.get_size())/2)
			count+=1
	if OS.get_environment("IRON_SAVE_IMAGES")=="1":sheet.save_png(out+"/sheet.png")
	print("MATERIAL_GPU ",count," shader_or_crop_errors=",failures)
	get_tree().quit(0 if count==47+support.IDS.size() and failures.is_empty() else 1)
