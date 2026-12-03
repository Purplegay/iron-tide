extends Node
func _ready() -> void:
	var out := OS.get_environment("IRON_OUT")
	if out.is_empty() or DisplayServer.get_name()=="headless":
		get_tree().quit(2)
		return
	BattleRequest.configure_skirmish("iron_tide",{"country":"苏联 (RA3)","enemy_country":"苏俄","opening":"prebuilt","map_layout":"coast","map_size":3200,"fog_of_war":false})
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var w=screen.battle
	var sheet:=Image.create(1024,768,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("#394251"))
	var row:=0
	for id in ["R3S_MINER","R3S_DESOL","R3S_DRONE"]:
		var u=w.spawn_unit(id,"ally",Vector2(1690,1200+row*100))
		w.center_on(u.global_position)
		await get_tree().process_frame
		var m=u._ra3_model
		m.set_process(false)
		var vp=m.viewport
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		var key:="ARMOR" if id=="R3S_MINER" else "STRANS"
		var half:=0.1 if id=="R3S_DRONE" else (float(m.clips[key].frames)-1.0)/float(m.clips[key].fps)*0.5
		var q:=UnitSkillLayout.index(u,0)
		for col in 4:
			if col==1 or col==3:
				u.ability_at(q).tick(10.0)
				if not u.use_ability(q):
					get_tree().quit(3)
					return
			m._sample([0.0,half,half+0.01,3.0][col])
			m._update_ra3_mode_3d_fx()
			await RenderingServer.frame_post_draw
			var img:Image=vp.get_texture().get_image()
			print(id," ",col," ",m.clip_name," ",m._mode_frame," ",img.get_used_rect())
			if not img.get_used_rect().has_area():
				get_tree().quit(4)
				return
			img.convert(Image.FORMAT_RGBA8)
			img.resize(256,256,Image.INTERPOLATE_LANCZOS)
			sheet.blend_rect(img,Rect2i(0,0,256,256),Vector2i(col*256,row*256))
		row+=1
	sheet.save_png(out+"/poses.png")
	print("MODE_GPU complete")
	get_tree().quit()
