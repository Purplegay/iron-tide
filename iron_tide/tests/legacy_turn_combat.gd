extends Node

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ",label)


func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_environment("IRON_OUT")
	if not OS.get_user_data_dir().contains("CodexIronTideValidation") or out.is_empty() or not preload("res://scripts/units/auto_w.gd").benchmark_suppressed():
		get_tree().quit(2)
		return
	var cfg := GameData.skirmish_default_config()
	cfg.map_layout = OS.get_environment("IRON_LIGHT_MAP")
	if cfg.map_layout.is_empty(): cfg.map_layout = "ra3_infinity_isle"
	cfg.country = "美国"
	cfg.enemy_country = "苏俄"
	cfg.opening = "prebuilt"
	cfg.fog_of_war = false
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for frame in 5: await get_tree().physics_frame
	var world = screen.battle
	world.paused = true
	var stage = world.stage_3d
	var base = world._buildings_for_side("ally")[0]
	process_mode = Node.PROCESS_MODE_ALWAYS
	screen.process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().paused = true
	var center: Vector2=base.global_position+Vector2(220,150)
	var spot: Vector2=preload("res://scripts/world/american_paradrop.gd").open_ground(world,center)
	stage._camera_extent += Vector2(160,160)
	world.paused=false
	BattleClock.set_speed(1.0)
	var sea:=Vector2.ZERO
	for x in range(-160,161,10):
		for z in range(-130,131,10):
			if stage.get_height_at(x,z)<stage.water_y_3d-3 and world.on_water(stage.xz_3d_to_world_2d(Vector2(x,z))):
				sea=stage.xz_3d_to_world_2d(Vector2(x,z))
				break
		if sea!=Vector2.ZERO: break
	for support in ["GAPOWR","GAPOWR","GAROBO"]:
		var facility=world._place_building(support,"ally",spot+Vector2(-350,world.buildings.size()*10),true)
		facility._buildup_play=-1.0
		facility.under_construction=false
	if OS.get_environment("IRON_TURN_LIVE")=="1":
		get_tree().paused=false
		await live(world,stage,spot,out)
		get_tree().quit(1 if failures else 0)
		return
	var report:=FileAccess.open(out.path_join("turn.jsonl"),FileAccess.WRITE)
	for id in ["DISK","APOC","HTK","JEEP","LTNK","MGTK","ROBO","SCHP","SMIN","SREF","TELE","XCOMET","YTNK","FV","FV_E1","FV_ENGINEER","FV_SHK","HARV","MTNK","HTNK","TNKD","TTNK","ORCA","YAGGUN","YAREFN","GTGCAN","V3","DRED","BSUB","DEST","CARRIER","DISK_DRAIN"]:
		var origin: Vector2=sea if id in ["DRED","BSUB","DEST","CARRIER"] else spot
		await probe(world,stage,id,origin,report,out)
	report.close()
	print("TURN_DONE failures=",failures)
	get_tree().quit(1 if failures else 0)

func sync_actor(stage,a) -> Dictionary:
	var k:int=a.get_instance_id()
	if a is Building:
		if not stage._building_proxies.has(k): stage._spawn_building_proxy(k,a)
		stage._update_building_proxy(k,a)
		return stage._building_proxies[k]
	if not stage._unit_proxies.has(k): stage._spawn_unit_proxy(k,a)
	stage._update_unit_proxy(k,a)
	return stage._unit_proxies[k]

func visible_parts(rec:Dictionary) -> String:
	var names:=PackedStringArray()
	var parts:Dictionary=rec.get("tower_parts",rec.get("ordinary",{}).get("parts",{}))
	for key in parts:
		if parts[key].is_visible_in_tree(): names.append(key)
	return ",".join(names)

func probe(w,st,id:String,p:Vector2,report,out:String) -> void:
	var tower:bool=id in ["YAGGUN","YAREFN","GTGCAN"]
	var key:=id.get_slice("_",0)
	if not tower and GameData.get_unit(key).is_empty():
		report.store_line(JSON.stringify({"id":id,"skip":"no_unit"}))
		print("NO_UNIT ",id)
		return
	var a=w._place_building(key,"ally",p,true) if tower else w.spawn_unit(key,"ally",p)
	if tower:
		a._buildup_play=-1.0
		a.under_construction=false
	elif id=="SCHP":  
		print("DEPLOY ",a.set_deployed(true,false))
		for j in 160: a._physics_process(1.0/15)
		print("DEPLOYED ",a._deployed," ",a._ra2.get("key")," ",a.attack_range)
	elif id.begins_with("FV_"):
		var crew=w.spawn_unit(id.get_slice("_",1),"ally",p)
		crew.logistics.request_board(a)
		crew.logistics.tick(0.1)
		check(crew.embarked_in==a,id+" boarded")
	st.set_camera_pose(p,45,48,38)
	var rec:=sync_actor(st,a)
	var heads:={"FV":"turret","FV_E1":"turret1","FV_ENGINEER":"turret2","FV_SHK":"turret3"}
	if heads.has(id):
		check(rec.has("ordinary") and rec.ordinary.parts.size()==5 and visible_parts(rec)=="body,"+heads[id],id+" original head "+visible_parts(rec))
	if key in ["MTNK","HTNK","FV","HARV","TNKD","TTNK","ORCA"]:
		check(rec.has("ordinary") and HeroVehicle3DModel.current(a)==null and st._ordinary.baked.has(key),id+" original mesh")
		for name in rec.ordinary.parts:
			check(rec.ordinary.parts[name].mesh==st._ordinary.baked[key].meshes[name],id+" mesh "+name)
		st._sync_entities(0.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(id+"_original.png"))
	var distance:=clampf(float(a.attack_range)*0.68,85,650)
	if id in ["V3","DRED","BSUB","GTGCAN"]: distance=520
	if id=="ORCA":
		a.logistics.air_lift=1.0
		a.logistics.air_state="flying"
		a.logistics.ammo=a.logistics.ammo_max
	if id=="DISK_DRAIN": distance=8
	if id=="FV_ENGINEER": distance=45
	var target=w._place_building("GAPOWR","enemy",p+Vector2.RIGHT*distance,true) if id=="DISK_DRAIN" else w.spawn_unit("SUB" if id=="DEST" else "HTNK","ally" if id=="FV_ENGINEER" else "enemy",p+Vector2.RIGHT*distance)
	target.max_hp=100000
	target.hp=50000
	if target is Building:
		target._buildup_play=-1.0
		target.under_construction=false
	print("INFO ",id," range=",a.attack_range," d=",distance," name=",a.weapon.get("name",""))
	var parent=w.effects_root if tower else a._pick_projectile_parent()
	var dt:=1.0/15.0
	var previous:=visible_parts(rec)
	var changes:=[]
	var flight:=[]
	var single:=id in ["V3","DRED","BSUB","CARRIER","DEST","DISK_DRAIN"]
	for direction in ([0] if single else [3,6,1,4,7,2,5,0]):
		if id=="ORCA" and direction!=3:
			# One sortie consumes the original payload. Start each bearing with a fresh aircraft.
			a.queue_free()
			a=w.spawn_unit("ORCA","ally",p)
			a.logistics.air_lift=1.0
			a.logistics.air_state="flying"
			a.logistics.ammo=a.logistics.ammo_max
			a.hull_angle=direction*PI/4-PI/2
			a.turret_angle=a.hull_angle
			parent=a._pick_projectile_parent()
			rec=sync_actor(st,a)
		target.global_position=p+Vector2.from_angle(direction*PI/4)*distance
		if tower:
			a.attack_target=target
			a._think=100.0
		elif id=="FV_ENGINEER": a.order_interaction("allied_repair",target,false)
		else: a.order_target(target,false,false)
		var hp_before:float=target.hp
		var start:float=a._turret_art.angle if tower else a.turret_angle
		var shots:=[]
		var seen:=[]
		var turn:=0.0
		if single:
			st._sync_entities(0.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(id+"_before.png"))
		for tick in (750 if single else 120):
			if tick==10 and single and id!="DISK_DRAIN":
				a.order_stop()
				a.fire_stance="none"
			var old:float=a._cd if tower else a._cd_timer
			var n:int=w.effects_root.get_child_count()
			var m:int=parent.get_child_count()
			var prev:Transform3D=st.actor_muzzle_pose_3d(a.get_instance_id())
			if tower: a._process(dt)
			else: a._physics_process(dt)
			rec=sync_actor(st,a)
			var now:=visible_parts(rec)
			if now!=previous:
				changes.append([direction,tick,previous,now])
				previous=now
			if not now in seen: seen.append(now)
			var angle:float=a._turret_art.angle if tower else a.turret_angle
			turn=maxf(turn,absf(angle_difference(start,angle)))
			var cd:float=a._cd if tower else a._cd_timer
			var pose:Transform3D=st.actor_muzzle_pose_3d(a.get_instance_id())
			var fx:=[]
			for i in range(n,w.effects_root.get_child_count()):
				var node=w.effects_root.get_child(i)
				if node.has_meta("legacy_emission_point") or node is Effects.Beam:
					var at:Vector3
					if node is Effects.Beam:
						st.projectile_layer.legacy.sync(st)
						at=node.get_meta("stage_a",st.world_2d_to_3d(node.from,true,1.6))
						if node is Effects.ElectricBolt:
							var strands:=preload("res://scripts/world/ra3_stage_feedback.gd").projected_strands(st,node)
							check(not strands.is_empty() and strands[0][0].distance_to(st.world_3d_to_screen(pose.origin))<0.25,id+" projected arc")
					else:
						st.projectile_layer.legacy.sync(st)
						var sprite=st.projectile_layer.legacy.nodes.get(node.get_instance_id())
						if sprite==null:
							fx.append(["missing_sprite"])
							continue
						at=sprite.global_position
					var camera:Camera3D=st._camera_3d
					var screen_pos:=camera.unproject_position(at)
					fx.append(["beam" if node is Effects.Beam else "flash",snappedf(screen_pos.distance_to(camera.unproject_position(pose.origin)),0.01),snappedf(screen_pos.distance_to(camera.unproject_position(prev.origin)),0.01)])
			for i in range(m,parent.get_child_count()):
				var pr=parent.get_child(i)
				if pr is Projectile:
					var launch:Vector3=st.projectile_layer._resolve_launch_3d(st,pr)
					fx.append(["projectile",snappedf(launch.distance_to(pose.origin)*st.world_px_per_3d,0.01)])
			if cd>old or not fx.is_empty():
				shots.append([tick,snappedf(rad_to_deg(angle),0.1),now,fx])
			if direction==3 and shots.size()==1 and shots[0][0]==tick and id in ["DISK","APOC","YTNK","SCHP","YAGGUN","SMIN","YAREFN","FV_ENGINEER"]:
				st._sync_entities(dt)
				st.projectile_layer.legacy.sync(st)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out.path_join(id+".png"))
			if single:
				for child in w.units.duplicate():
					if not is_instance_valid(child) or child==a or child.is_queued_for_deletion(): continue
					if child.special.has("flight") or (child.unit_id in ["ASW","HORNET"] and child.embarked_in==null):
						if not child.get_instance_id() in tracked:
							tracked[child.get_instance_id()]=id
							var child_rec:=sync_actor(st,child)
							var delta:=[]
							if id in ["V3","DEST"] and child_rec.has("ordinary"):
								var obj=child_rec.ordinary.parts.body
								var location:Vector3=obj.global_transform*obj.get_aabb().get_center()
								var seat:Vector3=rec.ordinary.parts.body.global_transform*(Vector3(2.23,23.1,0) if id=="V3" else Vector3(-35.7,17.9,0))
								delta.append(st._camera_3d.unproject_position(location).distance_to(st._camera_3d.unproject_position(seat)))
							if id=="DRED" and child_rec.has("ordinary"):
								var tip=child_rec.ordinary.parts.body
								var pos:Vector3=tip.global_transform*tip.get_aabb().get_center()
								for side in ["left","right"]:
									var part=rec.ordinary.parts[side]
									var middle:Vector3=part.global_transform*part.get_aabb().get_center()
									delta.append(st._camera_3d.unproject_position(pos).distance_to(st._camera_3d.unproject_position(middle)))
							flight.append([tick,child.unit_id,now,visible_parts(child_rec),child.position.distance_to(a.position),child.special.get("flight",{}).get("rack_slot",-1),delta])
						if tracked[child.get_instance_id()]==id: child._physics_process(dt)
				if tick in [0,2,14,749]:
					st._sync_entities(dt)
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(out.path_join(id+"_"+str(tick)+".png"))
				if a.special.has("disk_drain_target"):
					st._sync_entities(dt)
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(out.path_join(id+".png"))
					break
			elif shots.size()>=2: break
		var row:={"id":id,"hp_delta":target.hp-hp_before,"dir":direction,"parts":seen,"turn":rad_to_deg(turn),"shots":shots,"flight":flight,"changes":changes,"drain":a.special.has("disk_drain_target")}
		for shot in shots:
			for sample in shot[3]:
				check(sample.size()>=2 and sample[1]<0.25,id+" "+sample[0]+" dir="+str(direction))
		if single and id!="DISK_DRAIN":
			check(not flight.is_empty(),id+" detached model")
			for item in flight:
				check(item[3]!="",id+" visible")
				if id in ["DRED","DEST","V3"]:
					check(not item[6].is_empty() and item[6][maxi(0,item[5])]<0.25,id+" handoff")
			if id in ["V3","DEST","DRED"]: check(previous==("body,left,right" if id=="DRED" else "body"),id+" restored")
		elif id=="DISK_DRAIN": check(row.drain,id)
		elif id!="JEEP":
			check(not shots.is_empty(),id+" action "+str(direction))
			if id=="FV_ENGINEER":
				check(row.hp_delta>0,id+" heal")
				var heading:float=st.unit_visual_hull(a)-rec.ordinary.pivot.rotation.y
				check(absf(angle_difference(heading,a.global_position.direction_to(target.global_position).angle()))<0.01,id+" direction")
		report.store_line(JSON.stringify(row))
		report.flush()
		if direction==3 or single:
			print("TURN ",id," ",seen," ",shots.slice(0,2)," ",flight," drain=",row.drain)
			await RenderingServer.frame_post_draw
		if shots.is_empty() and direction==3 and a.attack_range<=0: break
	if id.begins_with("FV_"):
		var passenger=a.logistics.passengers[0]
		a.logistics.unload_one()
		check(visible_parts(sync_actor(st,a))=="body,turret" and passenger.embarked_in==null,id+" unload")
		passenger.queue_free()
	print("END ",id," racks=",a.special.get("missile_racks",[])," model=",a._ra2.get("key") if not tower else id)
	for node in w.effects_root.get_children(): node.queue_free()
	for child in w.units.duplicate():
		if is_instance_valid(child) and (tracked.has(child.get_instance_id()) or child.embarked_in==a): child.queue_free()
	a.queue_free()
	target.queue_free()
	await get_tree().process_frame

var tracked:={}

func live(w,st,p:Vector2,out:String) -> void:
	var report:=FileAccess.open(out.path_join("live.jsonl"),FileAccess.WRITE)
	var camera:Camera3D=st._camera_3d
	for id in ["SCHP","YAREFN","GTGCAN","DISK","APOC","SMIN","YTNK","HARV","ROBO","HTK","LTNK","SREF","YAGGUN","MTNK","HTNK","TNKD","TTNK","FV","FV_E1","FV_ENGINEER","FV_SHK","ORCA"]:
		var tower:bool=id in ["YAGGUN","YAREFN","GTGCAN"]
		var a=w._place_building(id,"ally",p,true) if tower else w.spawn_unit(id.get_slice("_",0),"ally",p)
		var crew=null
		if id.begins_with("FV_"):
			crew=w.spawn_unit(id.get_slice("_",1),"ally",p)
			crew.logistics.request_board(a)
			crew.logistics.tick(0.1)
			check(crew.embarked_in==a,id+" live boarding")
		if tower:
			a.under_construction=false
			a._buildup_play=-1.0
		elif id=="SCHP":
			check(a.set_deployed(true,false),"live deployment")
		st.set_camera_pose(p,45,48,38)
		for j in (480 if id=="SCHP" else 8):
			await RenderingServer.frame_post_draw
			if id=="SCHP" and a._ra2.get("key")=="SCHD": break
		var distance:=float(a.attack_range)*0.7
		if id=="GTGCAN": distance=520
		if id=="FV_ENGINEER": distance=85
		if id=="ORCA":
			a.logistics.air_state="flying"
			a.logistics.air_lift=1.0
			a.logistics.ammo=a.logistics.ammo_max
		if id.begins_with("FV") or id=="ORCA":
			get_viewport().get_texture().get_image().save_png(out.path_join(id+"_model.png"))
		var target=w.spawn_unit("HTNK","ally" if id=="FV_ENGINEER" else "enemy",a.global_position+Vector2(-0.707,0.707)*distance)
		target.max_hp=100000
		target.hp=100000
		target.fire_stance="none"
		target.hold_position=true
		if tower:
			a.attack_target=target
			a._think=100.0
		elif id=="FV_ENGINEER":
			target.hp=50000
			a.order_interaction("allied_repair",target,false)
		else: a.order_target(target,false,false)
		var old:Transform3D=st.actor_muzzle_pose_3d(a.get_instance_id())
		var seen:={}
		for existing in w.effects_root.get_children(): seen[existing.get_instance_id()]=true
		var results:=[]
		var first:float=a._turret_art.angle if tower else a.turret_angle
		# Use elapsed time so a high render rate cannot cut off the first turn.
		var deadline := Time.get_ticks_msec()+18000
		for frame in 6000:
			if Time.get_ticks_msec()>=deadline: break
			await RenderingServer.frame_post_draw
			var now:Transform3D=st.actor_muzzle_pose_3d(a.get_instance_id())
			if id in ["FV","ORCA"]:
				for pr in a._pick_projectile_parent().get_children():
					if not pr is Projectile or pr.shooter()!=a or not pr.has_meta("ra3_visual_launch") or seen.has(pr.get_instance_id()): continue
					seen[pr.get_instance_id()]=true
					var origin:Vector3=pr.get_meta("ra3_visual_launch")
					results.append([frame,"projectile",camera.unproject_position(origin).distance_to(camera.unproject_position(now.origin))])
					if results.size()==1: get_viewport().get_texture().get_image().save_png(out.path_join(id+".png"))
			for node in w.effects_root.get_children():
				if seen.has(node.get_instance_id()): continue
				if not node.has_meta("legacy_emission_point") and not node is Effects.Beam: continue
				var sprite=st.projectile_layer.legacy.nodes.get(node.get_instance_id())
				if sprite==null and not node is Effects.ElectricBolt: continue
				seen[node.get_instance_id()]=true
				var at:Vector3=node.get_meta("stage_a",st.world_2d_to_3d(node.from,true,1.6)) if node is Effects.Beam else sprite.global_position
				if at.distance_to(now.origin)>16: continue
				var point:=camera.unproject_position(at)
				var angle:float=a._turret_art.angle if tower else a.turret_angle
				results.append([frame,"beam" if node is Effects.Beam else "flash",point.distance_to(camera.unproject_position(now.origin)),point.distance_to(camera.unproject_position(old.origin)),rad_to_deg(angle_difference(first,angle)),str(point),str(camera.unproject_position(now.origin))])
				if results.size()==1: get_viewport().get_texture().get_image().save_png(out.path_join(id+".png"))
			old=now
			if not results.is_empty() and frame>=results[0][0]+8: break
		check(not results.is_empty(),id+" live emission")
		for sample in results: check(sample[2]<0.25,id+" live "+sample[1])
		print("LIVE ",id," ",results," vp=",st._viewport.size)
		report.store_line(JSON.stringify({"id":id,"events":results,"viewport":str(st._viewport.size)}))
		report.flush()
		if is_instance_valid(crew): crew.queue_free()
		a.queue_free()
		target.queue_free()
		for j in 12: await RenderingServer.frame_post_draw
	report.close()
	print("LIVE_DONE failures=",failures)
