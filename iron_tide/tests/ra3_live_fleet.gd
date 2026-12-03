extends Node
var checks:=0
var failed:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failed+=1
	print("LIVE ",ok," ",label)

func _ready()->void:
	for layout in ["coast","ra3_infinity_isle"]:
		await run(layout)
	check(checks>=30,"both matches ran")
	print("LIVE_DONE checks=",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)

func run(layout:String)->void:
	var native:=layout!="coast"
	var cfg:Dictionary=GameData.skirmish_default_config()
	cfg.merge({"country":"苏联 (RA3)","enemy_country":"美国","map_layout":layout,"opening":"prebuilt","starting_funds":100000,"fog_of_war":false},true)
	if not native:cfg.map_size=3200
	BattleRequest.configure_skirmish(MatchRules.EXTENDED if native else MatchRules.RA2,cfg)
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 4:await get_tree().physics_frame
	var w=screen.battle
	w.paused=false
	var base:Vector2=w._buildings_for_side("ally")[0].global_position
	var spot:Vector2=base+base.direction_to(Vector2.ONE*w.map_size*0.5)*370.0
	w.center_on(spot)
	print("MAP ",layout," base ",base," stage ",Ra3World3DStage.is_active_for(w))
	check(w.map_layout()==layout and Ra3World3DStage.is_active_for(w)==native,"map and camera")
	var crane=w._place_building("R3S_CRANE","ally",spot,true)
	w._place_building("R3S_REACTOR","ally",base+Vector2(0,200),true)
	var client=w.spawn_unit("R3S_HAMMER","ally",spot+Vector2(120,0))
	client.hp-=120
	var hp:float=client.hp
	var sea:=Vector2.ZERO
	for x in range(180,int(w.map_size)-180,100):
		for y in range(180,int(w.map_size)-180,100):
			var p:=Vector2(x,y)
			if w.in_water_world(p) and p.distance_to(spot)>750:
				sea=p
				break
		if sea!=Vector2.ZERO:break
	check(sea!=Vector2.ZERO,"sea")
	var sw=w._place_building("R3S_VAC","ally",base+Vector2(0,-220),true)
	sw._sw_charge=sw.sw_recharge()
	var start:int=Ra2Sfx.a_plays
	check(sw.fire_superweapon(sea),"launch")
	var ev:Dictionary=w.allied_state.ra3_protocol_events.back()
	var bus:=AudioServer.get_bus_index(Ra2Sfx.UNIT_BUS)
	var peak:=-200.0
	var visible_count:=0
	var sparks:=false
	var spark_files:Array=GameData.ra2_sound_files("r3sfx_repair_sparks").map(func(f):return Ra2Sfx._stream(f))
	var rig_ok:=false
	var moved:=false
	var switched:=false
	var repaired:=false
	var debris:=false
	var battle_seen:=false
	var fought:=false
	var wet:=false
	var wave:=false
	var enemy
	var water_material:ShaderMaterial=w.stage_3d._ocean_mat if native else w._water_layer.get_child(0).material
	var field:=false
	var collided:=false
	var samples: Array[float]=[]
	var click_ok:=false
	var opponent=w._place_building("R3S_CRANE","enemy",spot+Vector2(0,-335),true)
	w._place_building("R3S_REACTOR","enemy",spot+Vector2(-430,-330),true)
	var elapsed:=0.0
	while elapsed<15.0 and not w.ended:
		await get_tree().process_frame
		elapsed+=BattleClock.native_delta(get_process_delta_time())
		if elapsed>1.0:samples.append(1000.0*get_process_delta_time()/Engine.time_scale)
		if not click_ok and elapsed>0.6 and is_instance_valid(opponent) and opponent.special.has("repair_fleet"):
			var slot:Dictionary=opponent.special.repair_fleet[0]
			var lift:float=18.0 if slot.delay<=0 else 39.0
			var cursor:Vector2=slot.pos+Iso.lift_world_offset(lift)
			if native:
				var stage=w.stage_3d
				cursor=stage.screen_to_world_2d(stage.world_3d_to_screen(stage.world_2d_to_3d(slot.pos,true,lift/stage.world_px_per_3d)))
			var obj=w._pick_enemy_at(cursor)
			click_ok=is_instance_valid(obj) and obj.has_meta("repair_helper") and is_same(obj.slot,slot)
		if ev.get("over_water",false) and water_material.get_shader_parameter("implosion_count")==1:
			var waves=water_material.get_shader_parameter("implosions")
			field=field or (waves!=null and waves[0].z>0.2 and waves[0].w>0)
		for wreck in get_tree().get_nodes_in_group("ra3_wrecks"):
			if wreck.pair_contacts>0:collided=true
		peak=maxf(peak,maxf(AudioServer.get_bus_peak_volume_left_db(bus,0),AudioServer.get_bus_peak_volume_right_db(bus,0)))
		if not switched and is_instance_valid(crane):
			if native:
				visible_count=maxi(visible_count,w.stage_3d.projectile_layer._nodes.keys().filter(func(k):return str(k).begins_with("drone_%s_"%crane.get_instance_id())).size())
			else:
				visible_count=maxi(visible_count,w.effects_root.get_children().filter(func(n):return n.get_script()==preload("res://scripts/world/ra3_support_view.gd") and n.source==crane and n.kind>=4 and n.visible).size())
			if crane.special.has("repair_fleet"):
				var d:Dictionary=crane.special.repair_fleet[0]
				moved=moved or d.pos.distance_to(spot)>45.0
			if not rig_ok and visible_count==3:
				var root:Node3D
				if native:
					var models:Dictionary=w.stage_3d.projectile_layer._nodes
					root=models["drone_%s_0"%crane.get_instance_id()].root
				else:
					root=w.effects_root.get_children().filter(func(n):return n.get_script()==preload("res://scripts/world/ra3_support_view.gd") and n.source==crane and n.kind==4)[0].body
				var skeleton:Skeleton3D=root.get_meta("drone_rig").skeleton
				rig_ok=skeleton.get_bone_count()==11 and skeleton.get_child(0).mesh.get_surface_count()>0 and skeleton.is_visible_in_tree()
			if client.hp>hp:
				repaired=true
				sparks=Ra2Sfx._pool.any(func(player):return player.stream in spark_files and player.playing)
				switched=true
				crane.receive_hit(100000,"explosive")
				w.center_on(sea)
		if not get_tree().get_nodes_in_group("ra3_wrecks").is_empty():debris=true
		if ev.get("over_water",false):wet=true
		if ev.get("vacuum_flash",false):wave=true
		if elapsed>9.0 and not battle_seen:
			battle_seen=true
			w.center_on(spot)
			enemy=w.spawn_unit("R3MIRAGE","enemy",client.global_position+Vector2(135,0))
			client.order_target(enemy,false,false)
			enemy.order_target(client,false,false)
		if battle_seen and (not w.actor_alive(enemy) or not w.actor_alive(client) or enemy.hp<enemy.max_hp or client.hp<hp):fought=true
	check(click_ok,"manual drone hit test")
	check(collided,"debris pair contact")
	check(field and water_material.get_shader_parameter("implosion_count")==0,"wave field onset and reset")
	samples.sort()
	if samples.size()>0:print("FRAME ",layout," count=",samples.size()," p95_ms=",samples[int(samples.size()*0.95)])
	check(visible_count==3,"rendered drones "+str(visible_count))
	check(moved and rig_ok,"flight and 11-bone mesh")
	check(sparks,"repair clip playback")
	check(repaired and debris,"repair and destruction")
	check(wet and wave,"water effect and flash")
	check(fought,"Soviet vs Allied damage")
	check(Ra2Sfx.a_plays>start and Ra2Sfx._pool.any(func(a):return a.stream!=null and a.attenuation>0 and a.max_distance>0 and a.bus==Ra2Sfx.UNIT_BUS),"spatial sound")
	print("AUDIO peak=",peak," plays=",Ra2Sfx.a_plays-start)
	check(peak > -100 and peak<0.0,"audible mix without peak overload")
	for u in w.units.duplicate():
		if w.actor_alive(u) and u.side=="enemy":u.receive_hit(100000,"explosive")
	for b in w.buildings.duplicate():
		if w.actor_alive(b) and b.side=="enemy":b.receive_hit(100000,"explosive")
	w._check_end()
	check(w.ended,"match settlement")
	screen.queue_free()
	await get_tree().process_frame
