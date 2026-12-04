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
	var ships := {}
	var ids := preload("res://scripts/world/ra3_legacy_naval.gd").SHIPS
	if stage == null:
		get_tree().quit(2)
		return
	var center := Vector2.ZERO
	for x in range(-175,176,10):
		for z in range(-135,136,10):
			var clear := true
			for i in ids.size():
				var pt := Vector2(x,z) + offset(i)
				if stage.get_height_at(pt.x,pt.y) > stage.water_y_3d - 2.0 or not world.on_water(stage.xz_3d_to_world_2d(pt)):
					clear = false
					break
			if clear:
				center = Vector2(x,z)
				break
		if center != Vector2.ZERO: break
	check(center != Vector2.ZERO, "real water grid")
	var focus: Vector2 = stage.xz_3d_to_world_2d(center)
	stage._camera_extent += Vector2(150,150)
	stage.set_camera_pose(focus,0,55,62)
	for i in ids.size():
		var id: String = ids[i]
		var at: Vector2 = stage.xz_3d_to_world_2d(center + offset(i))
		if GameData.get_unit(id).is_empty():
			var asset: Dictionary = stage._ordinary._asset(id)
			check(i>=10 and not asset.is_empty() and asset.meshes.body.get_surface_count()>0, id+" asset only")
			# 遭遇战没有定义的任务船，仅在测试舞台预览，不注册虚拟兵种。
			if not asset.is_empty():
				var preview:=MeshInstance3D.new()
				preview.mesh=asset.meshes.body
				var sc: float=1.08/stage.world_px_per_3d
				var mat:=HeroVehicle3DModel._make_vehicle_material(asset.manifest, Color.SKY_BLUE)
				stage._bind_object_lighting(mat,sc)
				preview.material_override=mat
				stage._root_3d.add_child(preview)
				preview.position=stage.world_2d_to_3d(at,true,-minf(4.0,preview.get_aabb().size.y*0.13)*sc)
				preview.rotation.y=-0.64
				preview.scale=Vector3.ONE*sc
				check(preview.is_visible_in_tree() and preview.global_transform.is_finite(),id+" water preview")
			continue
		var u: Unit = world.spawn_unit(id,"ally",at)
		ships[id]=u
		u.global_position=at
		u.hull_angle=Iso.ANGLE+0.28
		u.velocity=Vector2(35,0)
		if u._is_underwater_type: u.special.dive_remaining=3.0
		var rec := update(stage,u)
		check(world.on_water(at) and rec.has("ordinary") and rec.root.visible and not rec.quad.visible and absf(rec.root.position.y-stage.water_y_3d)<0.01, id+" afloat")
		if not rec.has("ordinary"): continue
		check(rec.ordinary.has("foam") and rec.ordinary.foam.visible,id+" wake")
		var before: Basis = rec.vehicle.basis
		u.hull_angle+=0.36
		u.velocity=Vector2.ZERO
		update(stage,u)
		check(not rec.vehicle.basis.is_equal_approx(before) and not rec.ordinary.foam.visible, id+" turn and stop")
		if u._is_underwater_type:
			var height: float=rec.ordinary.hull.position.y
			u.special.erase("dive_remaining")
			update(stage,u)
			check(rec.ordinary.hull.position.y < height-1.0,id+" dive")
			NavalContact.surface(u)
			NavalContact.tick(u,0.55)
			update(stage,u)
			check(rec.ordinary.hull.position.y>=height-0.01, id+" surface")
		if id in ["SAPC","YHVR","LCRF"]:
			u.global_position=base.global_position
			update(stage,u)
			check(rec.root.position.y>stage.water_y_3d and is_zero_approx(rec.ordinary.hull.position.y),id+" land")
			u.global_position=at
			update(stage,u)
	for swimmer in ["DLPH","SQD"]:
		var animal: Unit=world.spawn_unit(swimmer,"ally",focus)
		check(not update(stage,animal).has("ordinary"),swimmer+" original SHP")
	for f in 6: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("sea.png"))
	if ships.has("DRED"):
		var ship: Unit=ships.DRED
		for pair in [[0,0],[1,0],[0,1],[1,1]]:
			ship.special.missile_racks=pair
			var p: Dictionary=update(stage,ship).ordinary.parts
			check(p.left.visible==(pair[0]==0) and p.right.visible==(pair[1]==0),"deck "+str(pair))
	if ships.has("DEST"):
		var dest: Unit=ships.DEST
		dest.logistics.squadron[0].timer=1.0
		dest.logistics.sync_deck_art()
		check(update(stage,dest).ordinary.parts.vacant.visible,"vacant deck")
		dest.logistics.squadron[0].timer=0.0
		dest.logistics.sync_deck_art()
		check(update(stage,dest).ordinary.parts.body.visible,"occupied deck")
	for id in ["CARRIER","DEST"]:
		var parent: Unit=ships[id]
		var target: Unit=world.spawn_unit("SUB" if id=="DEST" else "HYD","enemy",parent.position+Vector2(150,0))
		target.special.dive_remaining=2.0
		parent.attack_target=target
		parent.attack_ordered=true
		parent.logistics.tick_squadron(0.1)
		var plane=parent.logistics.squadron[0].unit
		check(is_instance_valid(plane) and plane.embarked_in==null and update(stage,plane).has("ordinary"),id+" flight")
	print("NAVAL_STAGE ships=",ships.size()," checks=",total," failed=",failures," center=",center)
	get_tree().quit(int(failures>0))

var total:=0
var failures:=0

func check(ok: bool, label: String) -> void:
	total+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func offset(i: int) -> Vector2:
	return Vector2((i%4-1.5)*15.0,(floori(i/4.0)-1.5)*10.0)

func update(stage,u: Unit) -> Dictionary:
	var key:=u.get_instance_id()
	if not stage._unit_proxies.has(key): stage._spawn_unit_proxy(key,u)
	stage._update_unit_proxy(key,u)
	return stage._unit_proxies[key]
