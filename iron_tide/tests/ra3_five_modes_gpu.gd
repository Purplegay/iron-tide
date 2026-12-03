extends Node

var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ",label)

func _ready() -> void:
	var out := OS.get_environment("IRON_OUT")
	if out.is_empty() or DisplayServer.get_name()=="headless":
		get_tree().quit(2)
		return
	BattleRequest.configure_skirmish("iron_tide",{"country":"苏联 (RA3)","enemy_country":"苏俄","opening":"prebuilt","map_layout":"coast","map_size":3200,"fog_of_war":false})
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var w=screen.battle
	var sheet:=Image.create(1200,1000,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("#394251"))
	var row:=0
	for id in ["R3S_DRONE","R3S_HAMMER","R3S_DREAD","R3S_KIROV","R3TESLA"]:
		var pos:=Vector2(2290 if id=="R3S_DREAD" else 1600,1050+row*165)
		var u=w.spawn_unit(id,"ally",pos)
		var t=w.spawn_unit("DEST" if id=="R3S_DREAD" else "MTNK","enemy",pos+Vector2(60 if id=="R3TESLA" else 170,0))
		t.hp=50000
		t.max_hp=50000
		t.set_physics_process(false)
		u.set_physics_process(false)
		u.hull_angle=0.0
		u.turret_angle=0.0
		w.center_on(u.global_position)
		await get_tree().process_frame
		var m=u._ra3_model
		m.set_process(false)
		var vp=m.viewport
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		var q:=UnitSkillLayout.index(u,0)
		var frames: Array[Image] = []
		var bounds := Rect2i()
		for col in 5:
			if col==1 or col==4:
				u.ability_at(q).tick(10.0)
				check(u.use_ability(q),id+" Q")
			var active:=col>0 and col<4
			var moving:bool=col==2 and id!="R3TESLA"
			u.velocity=Vector2.RIGHT*60 if moving else Vector2.ZERO
			m._cnc4_moved=moving
			if moving: u.position.x+=8
			if col==3:
				u.attack_target=t
				if id=="R3TESLA":
					preload("res://scripts/units/ra3_soviet.gd").tick(u,0.05)
					check(t._stun_timer>0.0,"EMP target")
				else:
					u._fire_shot(t,true)
				if id=="R3S_HAMMER": check(u.has_meta(&"ra3_leech_beam"),"leech beam")
				if id=="R3S_DRONE": check(t.special.has("t1_held"),"stasis")
			if col==4:
				u.attack_target=null
				check(not u.has_meta(&"ra3_leech_beam"),id+" beam cleared")
			for i in (36 if col==4 else 4):
				m._cnc4_flow_time+=1.0/30.0
				m._sample(1.0/30.0)
				m._update_ra3_mode_3d_fx()
			check(UnitSkillLayout.info(u,0).active==active,id+" state")
			if id=="R3TESLA":
				check(u._deployed==active and (not m.tank_pose.rings.is_empty())==active,"EMP deployment and rings")
			else:
				for entry in m._ra3_mode_fx:
					check(entry.bone>=0 and entry.node.visible==active,id+" bone and visibility")
				if id=="R3S_DRONE": check((m.clip_name=="ATKB")== (col==3),"stasis clip")
				if id in ["R3S_KIROV","R3S_DREAD"]:
					var keys:=["FX_FIRE_02"] if id=="R3S_KIROV" else ["FX_SECONDARY_01","FX_SECONDARY_02"]
					check(m._ra3_mode_fx.size()==keys.size(),id+" plume count")
					for i in keys.size():
						var fx = m._ra3_mode_fx[i]
						check(fx.bone==m.bone_indices[keys[i]] and fx.plume.get_shader_parameter("vent")== (id=="R3S_KIROV"),id+" outlet")
			await RenderingServer.frame_post_draw
			var img:Image=vp.get_texture().get_image()
			var rect:=img.get_used_rect()
			check(rect.has_area(),id+" render")
			print(id," ",col," ",m.clip_name," ",rect)
			frames.append(img)
			bounds = rect if not bounds.has_area() else bounds.merge(rect)
		if bounds.has_area():
			var scale:=minf(224.0/bounds.size.x,184.0/bounds.size.y)
			for col in frames.size():
				var crop:=frames[col].get_region(bounds)
				crop.convert(Image.FORMAT_RGBA8)
				crop.resize(maxi(1,int(bounds.size.x*scale)),maxi(1,int(bounds.size.y*scale)),Image.INTERPOLATE_LANCZOS)
				sheet.blend_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),Vector2i(col*240,row*200)+(Vector2i(240,200)-crop.get_size())/2)
		row+=1
	sheet.save_png(out+"/five.png")
	print("FIVE_GPU checks=",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)
