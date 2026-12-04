extends Node
var failed=0
var checks=0
func check(ok,label):
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func _ready():
	BattleRequest.configure_skirmish("ra2",{"country":"苏联 (RA3)","enemy_country":"苏俄","map_layout":"coast","opening":"prebuilt","map_size":3200,"starting_funds":100000,"fog_of_war":false})
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var w=screen.battle
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	var hud=screen.hud
	for tab in ["building","defense","infantry","vehicle","naval","air"]:
		hud.select_prod_tab(tab)
		var expected={"building":["R3S_LAB","R3S_REACTOR","R3S_AIR"],"defense":["R3S_COIL","R3S_IRON","R3S_VAC"],"infantry":["R3S_TROOP","R3S_NAT","R3S_DESOL","R3S_BIKE"],"vehicle":["R3REAPER","R3APOC","R3TESLA","R3S_HAMMER","R3S_GRIND","R3S_V4"],"naval":["R3S_AKULA","R3S_DREAD"],"air":["R3S_TWIN","R3S_MIG","R3S_KIROV"]}
		for id in expected[tab]:check(hud._prod_buttons.has(id),tab+" "+id)
		if tab=="vehicle":check(not hud._prod_buttons.has("R3S_BIKE"),"载具栏不列摩托")
	var pack=GameData.raw_docs["ra3_soviet_tech.json"]
	var audio=GameData.raw_docs["ra3_t1_tech_audio.json"].sounds
	for key in audio.specs:
		check(not GameData.ra2_sound_files(key).is_empty(),key+" 音频映射")
	for entry in audio.entries.values():
		var stream=Ra2Sfx._stream(entry.file)
		check(stream!=null and stream.get_length()>0,entry.file+" 音频读回")
	check(pack.units.size()==12 and pack.buildings.size()==6,"科技清单")
	var lines={"R3S_BARR":w._buildings_for_side("ally").filter(func(b):return b.building_id=="R3S_BARR")[0]}
	check(not lines.R3S_BARR.can_queue("R3S_BIKE"),"无工厂时兵营不能生产摩托")
	lines.R3S_FACT=w._place_building("R3S_FACT","ally",Vector2(800,2150),true)
	lines.R3S_NAV=w._place_building("R3S_NAV","ally",Vector2(3030,1530),true)
	check(not lines.R3S_FACT.can_queue("R3REAPER") and not lines.R3S_FACT.can_queue("R3S_HAMMER"),"前置不可绕过")
	check(lines.R3S_BARR.can_queue("R3S_BIKE"),"建厂后兵营解锁摩托")
	check(not lines.R3S_FACT.can_queue("R3S_BIKE"),"工厂不能生产摩托")
	var idx=0
	for id in ["REACTOR","POWER","AIR","COIL","CRANE","LAB","IRON","VAC"]:
		var bid="R3S_"+id
		check(w.production_prereqs_ok(bid,"ally"),bid+" 解锁")
		var b=w._place_building(bid,"ally",Vector2(650+idx%4*350,800+floori(idx/4.0)*400),true)
		idx+=1
		lines[bid]=b
		if id=="REACTOR":
			check(lines.R3S_FACT.can_queue("R3REAPER"),"复用收割者")
			check(not lines.R3S_FACT.can_queue("R3APOC"),"天启需实验室")
			check(not lines.R3S_FACT.can_queue("R3S_GRIND"),"粉碎者需起重机")
	for uid in Unit.T1.DEFINITIONS.keys()+Unit.T1.Tech.DEFINITIONS.keys():
		var prefix="res://assets/ra3/t1_soviet/"+uid+"/"
		check(ResourceLoader.exists(prefix+"q.png"),uid+" 原版技能图")
		if uid in Unit.T1.TOGGLES or uid in Unit.T1.Tech.MODES:
			check(ResourceLoader.exists(prefix+"q_off.png"),uid+" 原版切回图")
	var col_count := 0
	for file in ["ra3_soviet_t1.json","ra3_soviet_tech.json","ra3_t1_support.json"]:
		for spec in GameData.raw_docs[file].buildings:
			var debris: Dictionary = AssetIO.load_json(Ra3Wreck.COLLAPSE+spec.id+".json",{})
			check(not debris.get("pieces",[]).is_empty(),spec.id+" 倒塌模型")
			for part in debris.pieces:
				col_count += 1
				check(debris.profile.bodies.has(part.name) and ResourceLoader.exists(Ra3Wreck.COLLAPSE+part.material.DiffuseTexture) and part.uv2.size()==part.uv.size(),spec.id+" 骨骼、贴图、破损坐标")
	check(col_count>250,"原版建筑残骸")
	var skill_audio: Dictionary = GameData.raw_docs["ra3_t1_extra_audio.json"].sounds
	check(skill_audio.specs.size()==16,"额外技能音效")
	for sound in skill_audio.entries.values():
		var clip=Ra2Sfx._stream(sound.file)
		check(clip!=null and clip.get_length()>0,sound.file)
	for key in skill_audio.specs.keys()+["r3sfx_vacuum_start","r3sfx_vacuum_flash"]:
		var files = GameData.ra2_sound_files(key)
		check(not files.is_empty() and Ra2Sfx._stream(files[0])!=null,key+" 音效读回")
	var coil=lines.R3S_COIL
	var dummy=w.spawn_unit("MTNK","enemy",coil.global_position+Vector2(140,0))
	dummy.hp=10000
	coil._think=100
	coil.attack_target=dummy
	w.power_low=false
	coil._process(0.01)
	check(coil.special.has("coil_windup"),"进入蓄能")
	coil._process(2.4*BattleClock.NORMAL_SCALE)
	check(dummy.hp==10000,"蓄能未结束")
	w.power_low=true
	coil._process(0.1)
	check(not coil.special.has("coil_windup") and dummy.hp==10000,"停电打断")
	w.power_low=false
	coil._process(0.01)
	coil._process(2.5*BattleClock.NORMAL_SCALE)
	check(dummy.hp<10000 and is_equal_approx(coil._cd,0.6),"恢复供电后重新蓄能并命中")
	for item in pack.units+pack.buildings:
		check(ResourceLoader.exists(item.cnc4_model+"button.png") and ResourceLoader.exists(item.cnc4_model+"portrait.png"),item.id+" 图标")
		check(AssetIO.has_json(item.cnc4_model+"skin.json"),item.id+" 骨骼")
		check(not GameData.ra2_country_block_reason(item.id,"Russians").is_empty(),item.id+" 不串阵营")
		if not item.has("built_at"):continue
		var producer=lines[item.built_at]
		check(producer.can_queue(item.id),item.id+" 生产 "+producer.queue_block_reason(item.id))
		check(producer.enqueue(item.id),item.id+" 入队")
		for j in roundi(item.build_time*10)+3: producer._tick_unit_queues(0.1*BattleClock.NORMAL_SCALE)
		var made=w.units.filter(func(u):return u.unit_id==item.id)
		check(not made.is_empty(),item.id+" 出厂 "+str(producer.production))
		if made.is_empty():continue
		var actor=made[0]
		# This fixture disables the battle tree. Advance the real departure before reusing the lane.
		if actor.special.has("production_exit_point"):
			var prior_mode = actor.process_mode
			actor.process_mode = Node.PROCESS_MODE_ALWAYS
			for frame in 250:
				if not preload("res://scripts/buildings/production_exit.gd").tick_rollout(actor, 1.0 / 60.0): break
			actor.order_stop()
			actor.velocity = Vector2.ZERO
			actor.process_mode = prior_mode
			check(not actor.special.has("production_exit_point"), item.id+" 驶离生产出口")
		check(UnitSkillLayout.index(actor,0)>=0,item.id+" 主技能")
		var q=UnitSkillLayout.index(actor,0)
		if item.id in actor.T1.Tech.MODES:
			var before=actor.weapon.duplicate(true)
			check(actor.use_ability(q) and actor.special.t1_mode,item.id+" 开启")
			check(str(UnitSkillLayout.info(actor,0).get("icon","")).ends_with("/q_off.png"),item.id+" 开启后的切回图")
			actor.ability_at(q).cd_left=0
			check(actor.use_ability(q) and not actor.special.t1_mode and actor.weapon==before,item.id+" 恢复")
			check(str(UnitSkillLayout.info(actor,0).get("icon","")).ends_with("/q.png"),item.id+" 恢复技能图")
		match item.id:
			"R3S_GRIND":check(actor.use_ability(q) and actor.special.nitrous>0,"加速")
			"R3S_MIG":
				var cruise: float = actor.flight.max_speed()
				check(actor.logistics.ammo_max==16 and actor.use_ability(q),"米格返航")
				check(is_equal_approx(actor.flight.max_speed(), cruise * 1.25),"米格主动返航提速")
				actor.T1.Tech.tick(actor,29.9)
				check(actor.special.has("mig_return_left"),"返航加速持续到 30 秒前")
				actor.T1.Tech.tick(actor,0.11)
				check(is_equal_approx(actor.flight.max_speed(), cruise),"返航加速到期")
				actor.special.mig_return_left = 5.0
				actor.logistics.air_state = "rearming"
				actor.T1.Tech.tick(actor,0.01)
				check(not actor.special.has("mig_return_left"),"米格补给时清除返航加速")
			"R3S_TWIN":check(actor.logistics.capacity==5 and not actor.use_ability(q),"双刃空载")
			"R3S_NAT":
				var t=w.spawn_unit("HTNK","enemy",actor.global_position+Vector2(130,0))
				check(actor.use_ability(q,t.global_position) and t.special.has("empty_cab"),"驾驶员")
			"R3S_AKULA":
				var dest=actor.global_position+Vector2(0,160)
				check(actor.use_ability(q,dest) and w.allied_state.get("ra3_torpedoes",[]).size()==2,"双鱼雷")
	for key in ["R3S_IRON","R3S_VAC"]:
		var sw=lines[key]
		check(w.single_structure(key),key+" 唯一")
		sw._sw_charge=sw.sw_recharge()
		var pos=Vector2(1740,1900)
		var t=w.spawn_unit("HTNK","ally" if key=="R3S_IRON" else "enemy",pos)
		if key=="R3S_VAC": t.global_position+=Vector2(340,0)
		check(sw.fire_superweapon(t.global_position),key+" 施放 "+str(sw.sw_type())+" "+str(sw.sw_ready()))
		if key=="R3S_IRON":
			check(t.special.get("iron_left",0)==20*BattleClock.NORMAL_SCALE,"铁幕保护")
		else:
			var seed_fx = preload("res://scripts/units/ra3_vacuum_seed.gd")
			var event: Dictionary = w.allied_state.ra3_protocol_events.back().duplicate()
			check(event.vacuum and seed_fx.height(event) < 0.0, "发射井动画期间不重复绘制落弹")
			event.age = 2.5
			check(is_equal_approx(seed_fx.height(event), 598.1393), "原版落弹起始高度")
			event.age = 2.75
			check(is_equal_approx(seed_fx.height(event), 299.06965), "落弹中点")
			event.age = 3.0
			check(seed_fx.height(event) < 0.0, "吸附开始即清除弹体和尾迹")
			var seed_mesh: ArrayMesh = seed_fx.mesh()
			check(seed_mesh != null and seed_mesh.get_surface_count() == 1 and seed_mesh.surface_get_array_index_len(0) > 0 and seed_mesh == seed_fx.mesh(), "独立弹体使用缓存原版网格")
			var air=w.spawn_unit("ZEP","enemy",t.global_position+Vector2(270,0))
			var before: Vector2=air.global_position
			for i in 32:preload("res://scripts/rules/ra3_soviet_protocols.gd").tick(w,0.1*BattleClock.NORMAL_SCALE)
			check(air.global_position.x<before.x and air.special.get("r3p_mag_lift",0.0)>0.0,"内爆吸附空中单位")
			for i in 13:preload("res://scripts/rules/ra3_soviet_protocols.gd").tick(w,0.1*BattleClock.NORMAL_SCALE)
			check(not w.actor_alive(t),"真空内爆")
	for id in GameData.RA3_SHARED_FACTORY:
		check(lines.R3S_FACT.can_queue(id),id+" 共用工厂 "+lines.R3S_FACT.queue_block_reason(id))
	check(not lines.R3S_BARR.can_queue("R3S_NAT"),"娜塔莎唯一")
	var nat=w.units.filter(func(u):return u.unit_id=="R3S_NAT")[0]
	var stage := Ra3World3DStage.new()
	stage.battle = w
	stage._root_3d = Node3D.new()
	stage.add_child(stage._root_3d)
	screen.add_child(stage)
	var layer = stage.projectile_layer
	var nat_rank: int = nat.veteran_level
	for rank in [0,3]:
		nat.veteran_level = rank
		var event: String = nat.T1.Tech.support_impact(nat)
		check(event == ("FX_DreadnoughtV4Explosion_Vet" if rank == 3 else "FX_DreadnoughtV4Explosion") and Ra3SovietWeaponFx.bank().effects.has(event), "娜塔莎支援机按等级调用原版事件")
	nat.veteran_level = nat_rank
	var marked=w.spawn_unit("MTNK","enemy",nat.global_position+Vector2(190,0))
	nat.attack_target=marked
	nat._fire_shot(marked)
	check(nat.special.has("bomb_target") and marked.hp==marked.max_hp,"娜塔莎标记载具")
	nat.T1.Tech.tick(nat,3.6)
	check(nat.is_in_group(&"ra3_support_run"),"支援机进场")
	nat.attack_target=null
	nat.T1.Tech.tick(nat,0.1)
	check(not nat.has_meta(&"ra3_flight"),"取消标记回收支援机")
	check(not nat.special.has("bomb_target") and marked.hp==marked.max_hp,"切换目标取消标记")
	nat.attack_target=marked
	nat._fire_shot(marked)
	nat.T1.Tech.tick(nat,3.5)
	check(w.actor_alive(marked) and nat.special.bomb_delay==1.5,"标记结束后进入接近阶段")
	# Snapshot groups can be restored before transient presentation metadata.
	nat.remove_meta(&"ra3_flight")
	nat.T1.Tech.tick(nat,1.25)
	check(nat.has_meta(&"ra3_flight"),"读取标记后重建进场表现")
	layer.sync(stage)
	var plane_key = "SUSUPPORTBOMBER_%s" % nat.get_instance_id()
	var bomb_key = "SUSUPPORTBOMBERBOMB_%s" % nat.get_instance_id()
	check(layer._nodes.has(plane_key) and layer._nodes.has(bomb_key),"3D 支援机投放")
	var support = preload("res://scripts/world/ra3_support_models.gd")
	var root: Node3D=layer._nodes[plane_key].root
	var start_pose=root.get_child(0).transform
	support.animate(root,0.0,1.5/stage.world_px_per_3d)
	check(not start_pose.is_equal_approx(root.get_child(0).transform),"支援机原版骨骼位移")
	var run={"dir":Vector2.RIGHT,"pos":Vector2.ZERO,"time":-0.75}
	check(is_equal_approx(support.pose(run,false).height,237.5),"原版高度抛物线")
	check(w.effects_root.get_children().any(func(n):return n.get_script()==preload("res://scripts/world/ra3_support_view.gd") and n.kind==0),"二维支援机挂接")
	nat.T1.Tech.tick(nat,0.25)
	layer.sync(stage)
	check(layer._nodes.has(plane_key) and not layer._nodes.has(bomb_key),"3D 投放结束")
	check(not w.actor_alive(marked),"持续锁定呼叫轰炸")
	check(nat.get_meta(&"ra3_flight").time==0.0,"轰炸结束离场")
	nat.T1.Tech.tick(nat,2.3)
	layer.sync(stage)
	check(not layer._nodes.has(plane_key),"3D 支援机离场")
	check(not nat.is_in_group(&"ra3_support_run"),"离场回收")
	var mig=w.units.filter(func(u):return u.unit_id=="R3S_MIG")[0]
	var fx_bank := Ra3SovietWeaponFx.bank()
	for model in fx_bank.projectile_models:
		var view := Ra3SovietWeaponFx.projectile_view(model,0.0)
		check(not view.is_empty() and view.texture != null and view.mesh.get_surface_count()==1,model+" 等距原网格投影")
		var projectile_root := Node3D.new()
		check(Ra3SovietWeaponFx.mount_3d_projectile(projectile_root,model,1.0),model+" 三维模型加载")
		projectile_root.free()
	for uid in ["R3S_MIG","R3S_TWIN","R3S_KIROV","R3S_V4","R3S_AKULA","R3S_DREAD","R3S_DESOL"]:
		var shooter = w.units.filter(func(u):return u.unit_id==uid)[0]
		var old_rank: int = shooter.veteran_level
		var old_mode: bool = shooter.special.get("t1_mode",false)
		shooter.special.t1_mode = uid == "R3S_DESOL"
		for rank in [0,2,3]:
			shooter.veteran_level = rank
			var spec := Ra3SovietWeaponFx.profile_for(shooter,{},0)
			check(fx_bank.effects.has(spec.impact_fx),uid+" 命中特效 "+str(rank))
			for trail in spec.trail_ps: check(fx_bank.particles.has(trail),uid+" 尾迹 "+trail)
			if uid=="R3S_MIG":
				check(spec.proj_model==("FX_RPGHeroic" if rank==3 else "FX_RPG"),"米格弹体军衔门槛")
				check(spec.impact_fx==("FX_SOV_Mig_MissileImpact_Vet" if rank==3 else "FX_SOV_Mig_MissileImpact"),"米格命中特效军衔门槛")
		shooter.veteran_level = old_rank
		shooter.special.t1_mode = old_mode
	var old_slot=mig.logistics.dock_slot
	mig.logistics.air_state="flying"
	w.selected_building=lines.R3S_AIR
	hud._rebuild_ability_bar()
	check(hud.ability_box.get_node_or_null("SovietBuildingQ")!=null,"机场召回按钮")
	hud._cast_ability(0)
	check(mig.logistics.air_state=="returning" and mig.logistics.dock_slot==old_slot,"机场 Q 保留机位")
	var part:Dictionary={"start":Vector3(0,3,0),"velocity":Vector3(12,-14,0),"spin":Vector3(0.1,0.2,0.3),"bounds":AABB(-Vector3.ONE,Vector3.ONE*2)}
	Ra3Wreck.start_debris(part,800)
	var wet:Dictionary=part.duplicate(true)
	Ra3Wreck.debris_step(part,0.2,false)
	check(part.contacts==1 and part.v.y>0 and part.v.x<12,"陆地弹起和摩擦")
	Ra3Wreck.debris_step(part,2.0,false)
	Ra3Wreck.debris_step(wet,2.2,true)
	check(part.p.y>=1.19 and absf(part.v.y)<0.01,"残骸落稳")
	check(wet.contacts==1 and wet.p.y<0,"水上残骸入水下沉")
	var a_chunk:Dictionary=part.duplicate(true)
	var b_chunk:Dictionary=part.duplicate(true)
	a_chunk.start=Vector3(-0.8,8,0)
	b_chunk.start=Vector3(0.8,8,0.5)
	a_chunk.velocity=Vector3(12,0,0)
	b_chunk.velocity=Vector3(-12,0,0)
	a_chunk.spin=Vector3.ZERO
	b_chunk.spin=Vector3.ZERO
	for chunk in [a_chunk,b_chunk]:Ra3Wreck.start_debris(chunk,800)
	var pair=[a_chunk,b_chunk]
	check(Ra3Wreck.step_chunks(pair,0.04,false)>0,"相向残骸互撞")
	check(a_chunk.v.x<0 and b_chunk.v.x>0 and absf(a_chunk.v.x+b_chunk.v.x)<0.001,"交换冲量并守恒")
	check(a_chunk.omega.length()>0 and b_chunk.omega.length()>0,"偏心碰撞产生旋转")
	Ra3Wreck.step_chunks(pair,4.0,false)
	check(a_chunk.v.length()<0.1 and b_chunk.v.length()<0.1,"互撞后落稳")
	var stack=[]
	for i in 3:
		var piece:Dictionary=part.duplicate(true)
		piece.start=Vector3(0,1.2+2.05*i,0)
		piece.velocity=Vector3.ZERO
		piece.spin=Vector3.ZERO
		Ra3Wreck.start_debris(piece,800)
		stack.append(piece)
	Ra3Wreck.step_chunks(stack,3.0,false)
	check(stack[2].p.y>4.7 and absf(stack[2].v.y)<1.0,"三层堆叠 "+str(stack[2].p))
	# Paired CPU sample on identical authored centers, isolated from global RNG.
	var model:Dictionary=AssetIO.load_json(Ra3Wreck.COLLAPSE+"R3S_CRANE.json",{})
	var rng:=RandomNumberGenerator.new()
	rng.seed=38
	var fragments:Array=[]
	var keys:Dictionary={}
	for row in model.pieces:
		if keys.has(row.name):continue
		keys[row.name]=true
		var fragment:=Ra3Wreck.sample_motion(model.profile,row,Vector3.ZERO,rng)
		var box:=AABB(Ra3BoneAnimation.vector(row.vertices),Vector3.ZERO)
		for j in range(0,row.vertices.size(),3):
			box=box.expand(Vector3(row.vertices[j],row.vertices[j+1],row.vertices[j+2]))
		fragment.bounds=box
		Ra3Wreck.start_debris(fragment,model.profile.bodies[row.name].mass)
		fragments.append(fragment)
	var baseline=fragments.duplicate(true)
	var begin:=Time.get_ticks_usec()
	for i in 120:
		for chunk in baseline:Ra3Wreck.debris_step(chunk,1.0/60.0,false)
	var mid:=Time.get_ticks_usec()
	var hits:=0
	for i in 120:hits+=Ra3Wreck.step_chunks(fragments,1.0/60.0,false)
	var end:=Time.get_ticks_usec()
	print("COLLISION chunks=",fragments.size()," contacts=",hits," baseline_us=",(mid-begin)/120.0," pair_us=",(end-mid)/120.0)
	check(hits>0 and fragments.all(func(c):return c.p.is_finite() and c.omega.is_finite()),"真实起重机分块稳定")
	var vacuum=preload("res://scripts/rules/ra3_soviet_protocols.gd")
	var p0:=Vector2(240,0)
	var p1:Vector2=vacuum.gather_position(p0,Vector2.ZERO,0.5,0.5)
	var p2:Vector2=vacuum.gather_position(p1,Vector2.ZERO,1.0,0.5)
	check(p1.y>0 and p1.length()-p2.length()>p0.length()-p1.length(),"内爆加速旋转")
	check(is_equal_approx(p2.length(),vacuum.gather_position(p0,Vector2.ZERO,1.0,1.0).length()),"吸附径向步长一致")
	var crane=lines.R3S_CRANE
	w.selected_building=crane
	var client=w.spawn_unit("HTNK","ally",crane.global_position+Vector2(190,0))
	client.hp=client.max_hp-100
	var initial=client.hp
	hud._cast_ability(0)
	check(w.command_mode=="ra3_crane_repair","起重机 Q")
	w._issue_command_at(crane.global_position+Vector2(610,0))
	check(w.command_mode=="ra3_crane_repair" and not crane.special.has("crane_target"),"拒绝超出指令范围的落点")
	w._issue_command_at(client.global_position)
	check(crane.special.get("crane_target")==client,"指定友军载具")
	var cmd=preload("res://scripts/buildings/ra3_soviet_commands.gd")
	cmd.tick(crane,4.0)
	check(client.hp==initial,"等待维修机")
	cmd.tick(crane,0.5)
	check(is_equal_approx(client.hp,initial+10.0),"单目标只附着一架，每秒20")
	client.global_position+=Vector2(400,0)
	cmd.tick(crane,0.1)
	check(not crane.special.has("crane_target"),"离开维修范围")
	client.global_position=crane.global_position+Vector2(30,0)
	cmd.tick(crane,0.6)
	check(crane.special.get("crane_target")==client,"起重机自动维修")
	crane._prism_offline=1.0
	cmd.tick(crane,1.0)
	var fleet:Array=crane.special.repair_fleet
	check(fleet.size()==3 and fleet.all(func(d):return d.hp==0 and not d.has("client")),"停用清除三架")
	crane._prism_offline=0.0
	var clients: Array=[client]
	for i in 2:
		var other=w.spawn_unit("HTNK","ally",crane.global_position+Vector2(-100,100*i))
		other.hp-=100
		clients.append(other)
	cmd.tick(crane,9.9)
	check(fleet.all(func(d):return d.hp==0),"补充前等待")
	cmd.tick(crane,0.2)
	check(fleet.all(func(d):return d.hp==200 and d.get("client") in clients),"三架各自派遣")
	var old_hp: Array=clients.map(func(u):return u.hp)
	cmd.tick(crane,4.4)
	for i in 3:check(is_equal_approx(clients[i].hp,old_hp[i]+10.0),"分开附着 %d"%i)
	cmd.blast(w,fleet[0].pos,1.0,210.0,"enemy")
	check(fleet[0].hp==0 and fleet[1].hp==200 and fleet[2].hp==200,"单机受损")
	cmd.tick(crane,10.1)
	check(fleet[0].hp==200,"独立补充")
	w.selected_building=null
	for i in 3:check(lines.R3S_AIR.enqueue("R3S_MIG"),"米格预留机位")
	check(not lines.R3S_AIR.can_queue("R3S_MIG") and lines.R3S_AIR.can_queue("R3S_TWIN"),"第五架米格受限，双刃不占用机位")
	var hammer=w.units.filter(func(u):return u.unit_id=="R3S_HAMMER")[0]
	var ability=UnitSkillLayout.index(hammer,0)
	hammer.ability_at(ability).cd_left=0
	check(hammer.use_ability(ability),"存档前开启吸取")
	var codec=preload("res://scripts/save/battle_snapshot.gd").new()
	var snap=bytes_to_var(var_to_bytes(codec.capture(w)))
	codec.restore(w,snap)
	get_tree().paused=false
	w.paused=false
	hammer=w.units.filter(func(u):return u.unit_id=="R3S_HAMMER")[0]
	check(hammer.special.get("t1_mode",false) and hammer.weapon.range==450 and hammer.ability_at(ability).cd_left>0,"恢复吸取和冷却")
	check(w.aircraft_population("ally","R3S_MIG")==4 and w.aircraft_capacity("ally","R3S_MIG")==4,"读档恢复机位")
	check(w.allied_state.get("ra3_torpedoes",[]).size()==2,"恢复航行状态")
	for item in pack.units:
		var shooter=w.units.filter(func(u):return u.unit_id==item.id)[0]
		var tid={"R3S_MIG":"ZEP","R3S_NAT":"E1","R3S_DESOL":"E1","R3S_BIKE":"E1","R3S_AKULA":"DEST","R3S_DREAD":"DEST"}.get(item.id,"MTNK")
		var victim=w.spawn_unit(tid,"enemy",shooter.global_position+Vector2(110,0))
		victim.hp=10000.0
		shooter._fire_shot(victim)
		for shot in w.projectiles_root.get_children():
			if not shot is Projectile or shot.is_queued_for_deletion():continue
			for tick in 360:
				if shot.is_queued_for_deletion():break
				shot._physics_process(1.0/60.0)
		print("SHOT ",item.id," ",tid," ",10000.0-victim.hp)
		check(victim.hp<10000.0,item.id+" 实际命中")
	var v4=w.units.filter(func(u):return u.unit_id=="R3S_V4")[0]
	var mark=w.spawn_unit("MTNK","enemy",v4.global_position+Vector2(340,0))
	mark.hp=10000
	v4.T1.Tech.apply_mode(v4,true)
	v4._fire_shot(mark)
	var parent=w.projectiles_root.get_children().back()
	v4.T1.Tech.apply_mode(v4,false)
	layer.sync(stage)
	check(layer._nodes.get(parent.get_instance_id(),{}).get("kind")=="SUMIRVROCKET_MISSLE","V4 主体模型")
	parent._physics_process(parent._arc_dur*0.75)
	layer.sync(stage)
	var children=w.projectiles_root.get_children().filter(func(p):return p is Projectile and p.splinters.has("mirv_child"))
	check(children.size()==10 and parent.is_queued_for_deletion() and mark.hp==10000,"V4 飞行中切回仍分裂十枚，母弹不重复伤害")
	var points={}
	for p in children:
		check(layer._nodes.get(p.get_instance_id(),{}).get("kind")=="mini","V4 子体模型")
		check(p.splinters.ra3_sov_fx.impact_fx=="FX_V4BitsExplosion" and p.splinters.ra3_sov_fx.trail_ps==["SovietV4Trail"],"V4 子体独立爆炸与尾迹")
		points[p.target_point]=true
		p._physics_process(p._arc_dur+0.01)
	check(points.size()==10 and mark.hp<10000,"V4 独立落点")
	layer.clear()
	stage.queue_free()
	var twin=w.units.filter(func(u):return u.unit_id=="R3S_TWIN")[0]
	var ground=w.spawn_unit("MTNK","enemy",twin.global_position+Vector2(100,0))
	twin.attack_target=ground
	twin.attack_ordered=true
	twin.hull_angle=0
	twin.turret_angle=0
	twin.logistics.air_lift=1.0
	twin._cd_timer=5.0
	for j in 6:twin.T1.Tech.tick(twin,0.1)
	var rounds=w.projectiles_root.get_children().filter(func(p):return p is Projectile and p.splinters.has("twin_gun"))
	check(rounds.size()==6 and twin.special.gun_wait==0.5 and twin._cd_timer==5.0,"双刃独立六发与装填")
	for sample in [["R3S_SICKLE","Leech_AutoCannon"],["R3S_V4","Leech_V4Rocket"],["R3APOC","Leech_ApocCannon"]]:
		var donor=w.spawn_unit(sample[0],"enemy",hammer.global_position+Vector2(120,0))
		donor.hp=1.0
		hammer.T1.Tech.apply_mode(hammer,true)
		hammer._fire_shot(donor)
		var beam=w.projectiles_root.get_children().back()
		hammer.T1.Tech.apply_mode(hammer,false)
		beam._physics_process(1.0)
		check(hammer.special.has("mount") and hammer.data.leech_catalog[hammer.special.mount.source].name==sample[1],sample[0]+" 吸取与覆盖")
		if not hammer.special.has("mount"):continue
		var distance=350 if sample[0]=="R3S_V4" else 120
		var foe=w.spawn_unit("MTNK","enemy",hammer.global_position+Vector2(distance,0))
		hammer.attack_target=foe
		hammer.attack_ordered=true
		hammer.turret_angle=0
		hammer.hull_angle=0
		hammer.T1.Tech.tick(hammer,1.0)
		var extra=w.projectiles_root.get_children().back()
		check(extra.splinters.get("leeched","")==sample[1],sample[0]+" 独立副武器")
	var hostile=w._place_building("R3S_CRANE","enemy",Vector2(1970,1630),true)
	w._place_building("R3S_REACTOR","enemy",Vector2(2110,1230),true)
	cmd.tick(hostile,1.0)
	var drone:Dictionary=hostile.special.repair_fleet[0]
	var aim:Vector2=drone.pos+Iso.lift_world_offset(39)
	var picked=cmd.pick(w,aim)
	check(picked!=null,"点选敌方无人机")
	if picked!=null:
		check(picked==w._pick_enemy_at(aim) and not w.units.has(picked) and not picked.is_in_group("ally_targets"),"手动选敌且不自动索敌")
		var aa=w.spawn_unit("FV","ally",drone.pos+Vector2(-90,0))
		check(aa.attack_domain_valid(picked) and not client.attack_domain_valid(picked),"对空域过滤")
		w.selected_units.clear()
		w.selected_units.append(aa)
		w._issue_order(aim)
		check(aa.attack_target==picked,"右键锁定维修机")
		var prior:int=w.projectiles_root.get_child_count()
		aa._fire_shot(picked)
		if w.projectiles_root.get_child_count()>prior:
			var shot=w.projectiles_root.get_child(-1)
			shot._physics_process(1.0)
		check(drone.hp<200,"对空实发命中 "+str(drone.hp))
		picked.receive_hit(200)
		check(not w.actor_alive(picked) and drone.hp==0,"点杀清除")
		cmd.tick(hostile,10.1)
		check(drone.hp==200 and not w.actor_alive(picked),"补机不继承旧锁定")
	print("TECH checks=",checks," failed=",failed)
	screen.free()
	get_tree().quit(1 if failed else 0)
