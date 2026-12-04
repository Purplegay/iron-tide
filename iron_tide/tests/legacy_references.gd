extends Node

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
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	var center: Vector2=base.global_position+Vector2(220,150)
	var drop=preload("res://scripts/world/american_paradrop.gd")
	var point: Vector2=drop.open_ground(world,center)
	var started: bool=drop.launch_story(world,point,"E1",3,point-Vector2(200,0))
	check(started,"launch")
	if not started:
		get_tree().quit(1)
		return
	var plane: Unit=world.units.back()
	var rec:=update(stage,plane)
	check(plane.unit_id=="PDPLANE" and rec.has("ordinary") and not rec.quad.visible,"PDPLANE mesh")
	var before: Vector3=rec.root.position
	world.paused=false
	for i in 150:
		drop.fly(plane,0.05)
		if plane.special.para_left==0: break
	world.paused=true
	stage._sync_entities(0.0)
	var falling:=0
	var soldiers:=[]
	for u in world.units:
		if u.special.has("para_height") and stage._unit_proxies.get(u.get_instance_id(),{}).has("chute"):
			falling+=1
			soldiers.append(u)
	check(falling==3 and rec.root.position.distance_to(before)>2.0,"three parachutes and moving plane")
	print("DROP ",falling," travel=",rec.root.position.distance_to(before))
	world.paused=false
	for i in 12:
		for soldier in soldiers: drop.descend(soldier,0.05)
	stage._sync_entities(0.05)
	world.paused=true
	stage.set_camera_pose(point,45,48,60)
	for frame in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("drop.png"))
	world.paused=false
	for i in 1200:
		for soldier in soldiers:
			if soldier.special.has("para_height"): drop.descend(soldier,0.1)
		if not soldiers.is_empty() and not soldiers[0].special.has("para_height"): break
	world.paused=true
	stage._sync_entities(0.1)
	for soldier in soldiers:
		var proxy: Dictionary=stage._unit_proxies[soldier.get_instance_id()]
		check(proxy.has("chute") and proxy.chute.top_level, "landing clip detaches")
		if proxy.has("chute"):
			var clip: Dictionary=proxy.chute.get_meta("clips").LAND
			var seconds := float(clip.frames)/float(clip.fps)
			preload("res://scripts/world/ra3_parachute.gd").sync(proxy,soldier,stage,(seconds+0.1)*BattleClock.NORMAL_SCALE)
	for soldier in soldiers:
		check(not soldier.special.has("para_height") and not stage._unit_proxies[soldier.get_instance_id()].has("chute"),"land and release")
	var buildings: Array = []
	var ids:=["NAFLAK","NALASR","NASAM","GTGCAN","YAGGUN","CAOUTP","YAREFN"]
	for i in ids.size():
		var b=world._place_building(ids[i],"ally",center+Vector2((i%4-1.5)*175,(floori(i/4.0)-0.5)*190),true)
		b._buildup_play=-1.0
		b.under_construction=false
		buildings.append(b)
	var tanks: Array=[]
	for i in 8:
		var u=world.spawn_unit(["MTNK","HTNK","FV","HARV","SREF","YTNK","TNKD","TTNK"][i],"ally",center+Vector2((i-3.5)*78,235))
		tanks.append(u)
	stage.set_camera_pose(center,45,61,60)
	stage._sync_entities(0.0)
	var effects: Array=[]
	for actor in buildings+tanks:
		var k: int=actor.get_instance_id()
		var pose: Transform3D=stage.actor_muzzle_pose_3d(k)
		var id: String=actor.building_id if actor is Building else actor.unit_id
		check(pose!=Transform3D.IDENTITY and pose.origin.is_finite(),id+" socket")
		var count: int=world.effects_root.get_child_count()
		var emitted: bool=stage.legacy_flash(actor,world.effects_root,actor.global_position,"GUNFIRE",true)
		check(emitted and world.effects_root.get_child_count()>count,id+" emission")
		if emitted: effects.append([world.effects_root.get_child(-1),pose.origin,id])
	stage.projectile_layer.legacy.sync(stage)
	for entry in effects:
		var sprite=stage.projectile_layer.legacy.nodes.get(entry[0].get_instance_id())
		check(sprite!=null and sprite.global_position.distance_to(entry[1])<0.002,entry[2]+" flash position")
	for frame in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("sockets.png"))
	print("STAGE_REFERENCES checks=",total," failed=",failures)
	get_tree().quit(int(failures>0))

var total:=0
var failures:=0

func check(ok: bool, label: String) -> void:
	total+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func update(stage,u: Unit) -> Dictionary:
	var key:=u.get_instance_id()
	if not stage._unit_proxies.has(key): stage._spawn_unit_proxy(key,u)
	stage._update_unit_proxy(key,u)
	return stage._unit_proxies[key]
