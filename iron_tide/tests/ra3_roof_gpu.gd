extends Node

func _ready()->void:
	var cfg:Dictionary=GameData.skirmish_default_config()
	cfg.merge({"country":"苏联 (RA3)","enemy_country":"美国","map_layout":"ra3_infinity_isle","opening":"prebuilt","fog_of_war":false},true)
	BattleRequest.configure_skirmish(MatchRules.EXTENDED,cfg)
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 5:await get_tree().physics_frame
	var w=screen.battle
	var st=w.stage_3d
	var base:Vector2=w._buildings_for_side("ally")[0].global_position
	var p:Vector2=base+base.direction_to(Vector2.ONE*w.map_size*0.5)*455.0
	var b=w._place_building("R3S_BARR","ally",p,true)
	p=b.global_position
	st.set_camera_pose(p,12.0,20.0,46.0)
	st.focus_world_2d(p,true)
	for i in 14:await get_tree().process_frame
	var sun=st._root_3d.get_node("TropicalSun")
	var rec:Dictionary=st._building_proxies[b.get_instance_id()]
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	st._viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var mats:Array=[]
	for pair in rec.parts:
		if not pair[1] is MeshInstance3D:continue
		var m=pair[1].material_override
		if not m is ShaderMaterial or m.shader!=Ra3UnitModel.OBJECT_SHADER:continue
		print("MAT ",pair[1].visible," ",m.get_shader_parameter("diffuse_map").resource_path," fill=",m.get_shader_parameter("damage_fill")," damaged=",m.get_shader_parameter("damaged")," env=",m.get_shader_parameter("env_mult")," color=",m.get_shader_parameter("house_color"))
		mats.append([pair[1],m,pair[1].visible,m.get_shader_parameter("env_mult"),m.get_shader_parameter("has_normal_map"),m.get_shader_parameter("recolor_enabled")])
	var baseline:Image
	var old_dark:=0
	var old_bright:=0
	var old_noise:=0.0
	var old_chroma:=0.0
	var pass_metrics:=false
	var valid:=not mats.is_empty() and mats.all(func(row):return row[1].get_shader_parameter("architecture")==true)
	for mode in 2:
		sun.shadow_enabled=true
		for row in mats:
			var m:ShaderMaterial=row[1]
			row[0].visible=row[2]
			m.set_shader_parameter("architecture",mode!=0)
			m.set_shader_parameter("env_mult",row[3])
			m.set_shader_parameter("has_normal_map",row[4])
		for j in 3:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im:Image=st._viewport.get_texture().get_image()
		var size:=mini(im.get_width(),im.get_height())*2/3
		var roi:=im.get_region(Rect2i((im.get_width()-size)/2,(im.get_height()-size)/2-32,size,size))
		roi.convert(Image.FORMAT_RGB8)
		roi.resize(320,320,Image.INTERPOLATE_LANCZOS)
		if mode==0:baseline=roi
		var diff:=0.0
		var bright:=0
		var dark:=0
		var noise:=0.0
		var chroma:=0.0
		for y in range(60,250):
			for x in range(50,270):
				var c:=roi.get_pixel(x,y)
				diff+=absf(c.get_luminance()-baseline.get_pixel(x,y).get_luminance())
				if c.v>0.98:bright+=1
				chroma+=maxf(0.0,minf(c.g,c.b)-c.r)
				if c.get_luminance()<0.19:dark+=1
				noise+=absf(2*c.get_luminance()-roi.get_pixel(x-1,y).get_luminance()-roi.get_pixel(x+1,y).get_luminance())
		print("ROOF ",mode," diff=",diff," bright=",bright," dark=",dark," noise=",noise)
		print("TEAM chroma=",chroma)
		if mode==0:
			old_dark=dark
			old_bright=bright
			old_noise=noise
			old_chroma=chroma
		else:
			pass_metrics=diff>0 and bright<old_bright and dark<old_dark and noise<old_noise and chroma>0.0 and chroma<old_chroma
	print("ROOF_DONE material=",valid," metrics=",pass_metrics)
	get_tree().quit(0 if valid and pass_metrics else 1)
