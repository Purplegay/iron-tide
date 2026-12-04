extends Node
var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ",label)

func check_shore(w, land: Vector2, water: Vector2) -> void:
	var training := GameData.get_skill("ps_swimming")
	for id in training.allowed_units:
		var trainee = w.spawn_unit(id,"ally",land)
		check(not trainee._trained_swimmer(),id+" 未训练")
		trainee.passive = training
		trainee._apply_passive()
		check(not trainee._trained_swimmer(),id+" 陆地不裁切")
		trainee.global_position = water
		check(trainee._trained_swimmer(),id+" 训练后渡水")
		trainee.global_position = land
		check(not trainee._trained_swimmer(),id+" 上岸恢复")
		trainee._apply_passive(true)
		trainee.global_position = water
		check(not trainee._trained_swimmer(),id+" 移除训练")
		trainee.free()
	var count := 0
	for d in GameData.unit_index.values():
		if d.get("role","") != "infantry": continue
		count += 1
		var extra:Dictionary = GameData.allied_capabilities.get("units",{}).get(d.id,GameData.ra2_source_units.get(d.id,{}).get("extra",{}))
		if str(d.get("movement_zone","")).to_lower() != "amphibious" and extra.get("SpeedType","") != "Amphibious": continue
		var u = w.spawn_unit(d.id,"ally",land)
		print("SHORE ",d.id," ",d.name," swim=",u._seq.has("Swim")," tread=",u._seq.has("Tread"))
		if d.id in ["GHOST","TANY"]:
			check(u._seq.has("Swim") and u._seq.has("Tread"),d.id+" 游泳和踩水帧")
		if d.id in ["R3S_BEAR","R3S_NAT","R3S_ENG"]:
			check_swimmer(u,land,water)
		u.free()
	print("SHORE infantry=",count)

func check_swimmer(u, land:Vector2, water:Vector2) -> void:
	var model = preload("res://scripts/units/ra3_expansion_model.gd").new()
	model.actor = u
	u.add_child(model)
	model._build()
	var boat:bool = u.unit_id=="R3S_ENG"
	var swim := "BOAT_MOVA" if boat else "SWMB"
	var idle := "BOAT_BIDA" if boat else "WAIDA"
	model._cnc4_moved = true
	model._sample(0.1)
	var run:String = model.clip_name
	u.global_position = water
	model._sample(0.01)
	check(model.clip_name==("BOAT_MOVA" if boat else "SWMA"),u.unit_id+" 入水 "+model.clip_name)
	for i in 90: model._sample(0.05)
	check(model.clip_name==swim,u.unit_id+" 持续移动 "+model.clip_name)
	if boat:
		check(model.parts.size()==3 and model.parts.BOAT_MESH02.visible and model.parts.BOAT_SUENGINEER.visible and not model.parts.SUENGINEER.visible,"艇身和乘员")
	model._cnc4_moved = false
	model._sample(0.1)
	check(model.clip_name==idle,u.unit_id+" 水中待机 "+model.clip_name)
	model._cnc4_moved = true
	model._sample(0.1)
	check(model.clip_name==swim,u.unit_id+" 再次移动")
	u.global_position = land
	model._sample(0.01)
	if not boat: check(model.clip_name=="SWMC" and not model._shore_reverse,u.unit_id+" 上岸正放")
	for i in 60: model._sample(0.05)
	check(model.clip_name==run,u.unit_id+" 恢复陆地 "+model.clip_name)
	if boat:
		check(not model.parts.BOAT_MESH02.visible and not model.parts.BOAT_SUENGINEER.visible and model.parts.SUENGINEER.visible,"上岸收艇")
	else:
		u.global_position = water
		model._sample(0.01)
		check(model._shore_pose(u.T1.pose(u,"ATKA",false),0.1)=="WATKA",u.unit_id+" 攻击打断入水")
		check(model._shore_pose(swim,0.1)==swim,u.unit_id+" 攻击后继续游泳")
		if u.unit_id=="R3S_BEAR":
			u.special.t1_roar = 1.0
			model._sample(0.1)
			check(model.clip_name=="WRORA","水中咆哮")
	model.free()

func _ready() -> void:
	print("T1 version ",ProjectSettings.get_setting("application/config/version"))
	var sounds:Dictionary=GameData.raw_docs["ra3_t1_skill_audio.json"].sounds
	check(sounds.specs.size()==21 and sounds.entries.size()==75,"技能音频清单")
	for key in sounds.specs:
		var files:=GameData.ra2_sound_files(key)
		check(not files.is_empty() and files.size()==sounds.specs[key].sounds.size(),key+" 事件解析")
	for entry in sounds.entries.values():
		var stream=Ra2Sfx._stream(entry.file)
		check(stream!=null and stream.get_length()>0,entry.file+" 音频读回")
	var lobby = load("res://scenes/lobby.tscn").instantiate()
	add_child(lobby)
	for control in [lobby._country_opt,lobby._enemy_opt]:
		check(range(control.item_count).any(func(i): return control.get_item_text(i) == "苏联 (RA3)"),"大厅阵营")
	lobby.queue_free()
	await get_tree().process_frame
	var pack: Dictionary = GameData.raw_docs["ra3_soviet_t1.json"]
	check(pack.units.size()==11 and pack.buildings.size()==11,"清单")
	for obj in pack.units + pack.buildings:
		check(AssetIO.has_json(obj.cnc4_model+"skin.json"),obj.id+" mesh")
		check(ResourceLoader.exists(obj.cnc4_model+"button.png"),obj.id+" icon")
		check(ResourceLoader.exists(obj.cnc4_model+"portrait.png"),obj.id+" portrait")
		check(GameData.ra2_country_block_reason(obj.id,"RA3Soviet").is_empty(),obj.id+" 本国")
		check(not GameData.ra2_country_block_reason(obj.id,"Russians").is_empty(),obj.id+" 不串原版")
	for map_id in ["yr_isleland","yr_dryheat","coast"]:
		BattleRequest.configure_skirmish("iron_tide",{"country":"苏联 (RA3)","enemy_country":"GDI (C&C4)" if map_id=="yr_isleland" else "苏俄","map_layout":map_id,"map_size":3200,"starting_funds":30000,"opening":"prebuilt","fog_of_war":false})
		var screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		await get_tree().process_frame
		var w = screen.battle
		check(screen.hud._prod_buttons.size()==9,"初始建筑目录")
		screen.hud.select_prod_tab("building")
		check(screen.hud._building_catalog().size()==9 and screen.hud._prod_buttons.size()>=9,"建筑侧栏")
		screen.hud.select_prod_tab("defense")
		check(screen.hud._building_catalog().size()==6,"防御侧栏")
		screen.hud.select_prod_tab("infantry")
		check(screen.hud._prod_buttons.size()==8 and screen.hud._prod_buttons.has("R3S_CONS") and screen.hud._prod_buttons.has("R3S_BIKE"),"步兵侧栏")
		screen.hud.select_prod_tab("vehicle")
		check(screen.hud._prod_buttons.size()==12 and screen.hud._prod_buttons.has("R3S_FROG") and not screen.hud._prod_buttons.has("R3S_BIKE"),"载具侧栏")
		screen.hud.select_prod_tab("naval")
		check(screen.hud._prod_buttons.size()==7 and screen.hud._prod_buttons.has("R3S_FROG"),"海军侧栏")
		screen.hud.select_prod_tab("building")
		print(map_id," ",w.map_layout()," ",w.owned_building_ids()," ",w.roster_faction("enemy"))
		check(w.map_layout()==map_id and w.roster_faction()=="ra3_soviet",map_id+" 选图")
		check(w.roster_faction("enemy")==("gdi" if map_id=="yr_isleland" else "soviet"),"混战")
		for id in ["R3S_YARD","R3S_POWER","R3S_BARR","R3S_REF"]:
			check(id in w.owned_building_ids(),map_id+id)
		check(w.units.any(func(u):return u.side=="ally" and u.unit_id=="R3S_MINER"),map_id+" 矿车")
		check(w.production_prereqs_ok("R3S_FACT","ally"),"工厂解锁")
		check(not w.production_prereqs_ok("R3S_FROG","ally"),"无工厂时禁止牛蛙")
		if map_id=="coast":

			screen.hud._start_build("R3S_POWER")
			check(w.armed_build=="R3S_POWER" and w._build_facing==Cnc4BuildingModel.DEFAULT_FACING,"侧栏进入现场施工")
			for ob in w._buildings_for_side("ally"):
				if ob.building_id in ["R3S_YARD","R3S_POWER","R3S_BARR","R3S_REF"]:
					check(ob.cnc4_facing==Cnc4BuildingModel.DEFAULT_FACING and is_equal_approx(ob.cnc4_world_angle(),PI*0.5),ob.building_id+" 默认朝向东南")
			var power=GameData.get_building("R3S_POWER")
			var before:int=w.buildings.size()
			var origin:Vector2=w._buildings_for_side("ally")[0].position
			for n in 300:
				var p:Vector2=w.snap_build_pos(origin+Vector2.RIGHT.rotated(n*2.4)*(125+n*1.2))
				if w.build_spot_ok(p,power,false,"ally",null,false,null,false,0).ok:
					w._try_place_building(p)
					break
			check(w.buildings.size()==before+1 and w.buildings.back().under_construction,"选址后开始施工")
			if w.buildings.size()>before:
				var site=w.buildings.back()
				var cash:float=w.funds_for("ally")
				site._process(0.5*site.build_total/site.construction_work_rate())
				check(site.under_construction and is_equal_approx(site.build_elapsed,site.build_total*0.5) and absf(cash-w.funds_for("ally")-float(power.cost)*0.5)<0.1,"半程扣半价")
				site._process(0.51*site.build_total/site.construction_work_rate())
				check(not site.under_construction and absf(cash-w.funds_for("ally")-float(power.cost))<0.1,"完工只扣一次")
			var refdata=GameData.get_building("R3S_REF")

			check(w.build_spot_ok(Vector2(2990,1750),refdata,true,"ally",null,false,null,true,0).ok,"水上地基")
			check(not w.build_spot_ok(Vector2(2990,1750),GameData.get_building("R3S_BARR"),true,"ally",null,false,null,true,0).ok,"兵营不可下水")
		for b in w._buildings_for_side("ally"):
			if b.building_id=="R3S_BARR":
				for id in ["R3S_BEAR","R3S_CONS","R3S_FLAK","R3S_ENG"]:
					check(b.can_queue(id),id+" "+b.queue_block_reason(id))
				check(b.enqueue("R3S_CONS"),"入队")
				for i in 39: b._tick_unit_queues(0.1*BattleClock.NORMAL_SCALE)
				check(b.production.has("R3S_CONS") and is_equal_approx(b.queue_elapsed(),3.9),"4 秒前未出厂")
				b._tick_unit_queues(0.1*BattleClock.NORMAL_SCALE)
				check(w.units.any(func(u):return u.side=="ally" and u.unit_id=="R3S_CONS"),"动员兵出厂")
		w.request_structure("R3S_FACT")
		for i in 200: w._tick_structure_queue(0.1*BattleClock.NORMAL_SCALE)
		check(w.struct_ready.get("R3S_FACT",0)==1,"战车工厂建造20秒")
		if map_id=="coast":
			check(GameData.get_building("R3S_NAV").foundation=="6x3","造船厂放置框")
			check(GameData.get_building("R3S_BARR").foundation=="3x3","兵营占地")
			var factory = w._place_building("R3S_FACT","ally",Vector2(750,2100),true)
			check(factory!=null and factory.can_queue("R3S_FROG"),"牛蛙陆地生产")
			var naval = w._place_building("R3S_NAV","ally",Vector2(3050,1500),true)
			check(naval!=null and naval.can_queue("R3S_FROG") and naval.can_queue("R3S_RAY"),"海军生产")
			check(naval.enqueue("R3S_FROG"),"造船厂牛蛙入队")
			for i in 110: naval._tick_unit_queues(0.1*BattleClock.NORMAL_SCALE)
			check(w.units.any(func(u):return u.unit_id=="R3S_FROG" and u.is_amphibious and w.in_water_world(u.global_position)),"牛蛙下水")
			var mcv = w.spawn_unit("R3S_MCV","ally",Vector2(800,2000))
			check(mcv.deploy_building_id()=="R3S_YARD","基地车展开目标")
			var group:Dictionary={}
			for id in preload("res://scripts/units/ra3_soviet_t1.gd").DEFINITIONS:
				var actor=w.spawn_unit(id,"ally",Vector2(1200+group.size()*65,1800))
				group[id]=actor
				var q:=UnitSkillLayout.index(actor,0)
				check(q>=0 and actor.ability_at(q).id=="t1_"+id and not actor.ability_info(q).is_empty(),id+" 主技能")
				if id in actor.T1.TOGGLES:
					check(actor.use_ability(q),id+" 切换指令")
					if id in actor.T1.Alt.PACKERS:
						actor.T1.tick(actor,0.99)
						check(not actor.special.get("t1_mode",false) and not actor._try_fire_ready(),id+" 切换未完成")
						actor.T1.tick(actor,0.01)
					check(actor.special.get("t1_mode",false),id+" 切换")
			var drone=group.R3S_DRONE
			var vehicle=w.spawn_unit("R3S_SICKLE","enemy",Vector2(1630,1900))
			var flak=group.R3S_FLAK
			var cons=group.R3S_CONS
			check(not flak.T1.Alt.bomb_target(drone) and flak.T1.Alt.blast_target(drone),"恐怖机器人只参与范围结算")
			var armored=group.R3S_MINER
			var saved_mode:bool=armored.special.get("t1_mode",false)
			armored.special.t1_mode=true
			check(not flak.T1.Alt.bomb_target(armored) and flak.T1.Alt.blast_target(armored),"装甲矿车不可附着但接收范围结算")
			armored.special.t1_mode=saved_mode
			drone.velocity=Vector2(30,0)
			drone._fire_shot(vehicle)
			check(not vehicle.special.has("t1_held"),"移动中无法开始静滞")
			drone.velocity=Vector2.ZERO
			var plays:int=Ra2Sfx.a_plays
			drone._fire_shot(vehicle)
			check(Ra2Sfx.a_plays==plays+1,"静滞音效启动")
			drone._fire_shot(vehicle)
			check(Ra2Sfx.a_plays==plays+1,"连续静滞不重复启动音效")
			vehicle.velocity=Vector2(45,0)
			vehicle._move_water_safe()
			check(vehicle.velocity.is_zero_approx(),"静滞阻止绕过常规加速的位移")
			check(vehicle._stun_timer==0 and vehicle._ramped_speed(0.1)==0,"静滞只限移动")
			vehicle.attack_target=drone
			vehicle.hull_angle=vehicle.position.angle_to_point(drone.position)
			vehicle.turret_angle=vehicle.hull_angle
			vehicle._cd_timer=0
			vehicle.attack_ordered=true
			check(vehicle._try_fire_ready(),"被静滞的目标能还击")
			drone.T1.Alt.tick_target(vehicle,0.29)
			check(vehicle.special.has("t1_held"),"静滞持续")
			drone.T1.Alt.tick_target(vehicle,0.01)
			check(vehicle._ramped_speed(0.1)>0,"静滞解除")
			check(not drone.attack_domain_valid(cons) and not flak.attack_domain_valid(cons),"拒绝步兵")
			check(cons.min_range==90 and cons.attack_range==300,"燃烧瓶最小最大距离")
			var victim=w.spawn_unit("R3S_SICKLE","enemy",flak.position+Vector2(0,28))
			var health:float=victim.hp
			plays=Ra2Sfx.a_plays
			flak._fire_shot(victim)
			check(Ra2Sfx.a_plays==plays+1,"磁力地雷投掷声")
			var shots=w.projectiles_root.get_children().filter(func(p):return p is Projectile and p.splinters.get("t1_alt")=="R3S_FLAK")
			check(shots.size()==1,"磁力地雷投射物")
			if shots.size()==1:
				var initial_fx:=get_tree().get_nodes_in_group("t1_skill_fx").size()
				plays=Ra2Sfx.a_plays
				shots[0]._explode()
				check(Ra2Sfx.a_plays==plays,"附着阶段无爆炸声")
				check(get_tree().get_nodes_in_group("t1_skill_fx").size()==initial_fx,"附着阶段不提前爆炸")
				check(victim.special.has("t1_charges") and victim.hp==health,"附着不立即扣血")
				victim.position+=Vector2(0,90)
				var nearby_vehicle=w.spawn_unit("R3S_SICKLE","ally",victim.position+Vector2(10,0))
				var bystander=w.spawn_unit("R3S_CONS","enemy",victim.position+Vector2(0,8))
				flak.T1.Alt.tick_target(victim,0.99)
				check(victim.hp==health,"移动后仍在倒计时")
				plays=Ra2Sfx.a_plays
				flak.T1.Alt.tick_target(victim,0.01)
				check(Ra2Sfx.a_plays>plays,"倒计时结束播放爆炸声")
				var mine_fx=get_tree().get_nodes_in_group("t1_skill_fx").filter(func(f):return f.kind=="mine")
				check(mine_fx.size()==1 and mine_fx[0].global_position==victim.global_position,"延时表现随目标移动")
				check(not victim.special.has("t1_charges") and victim.hp<health,"跟随目标一秒后结算")
				check(nearby_vehicle.hp<nearby_vehicle.max_hp and bystander.hp==bystander.max_hp,"磁力地雷波及友方载具并排除步兵")
			var room=w._place_building("R3S_BUNKER","enemy",Vector2(1250,1550),true)
			var guard=w.spawn_unit("R3S_CONS","enemy",room.position)
			guard.set_stowed(room)
			var second=w.spawn_unit("R3S_CONS","enemy",room.position)
			second.set_stowed(room)
			room.special.occupants=[guard,second]
			var nearby_ally=w.spawn_unit("R3S_CONS","ally",room.position+Vector2(12,0))
			var hp_before:float=guard.hp
			cons.attack_target=room
			cons.attack_ordered=true
			cons.hull_angle=cons.position.angle_to_point(room.position)
			cons.turret_angle=cons.hull_angle
			cons._cd_timer=0
			cons.velocity=Vector2(25,0)
			check(not cons._try_fire_ready() and not cons.special.has("t1_windup"),"移动中不开始燃烧瓶前摇")
			cons.velocity=Vector2.ZERO
			check(not cons._try_fire_ready() and is_equal_approx(cons._cd_timer,0.25),"燃烧瓶前摇")
			cons._advance_firing(0.26,0.25,room)
			var bottles=w.projectiles_root.get_children().filter(func(p):return p is Projectile and p.splinters.get("t1_alt")=="R3S_CONS")
			check(bottles.size()==1,"燃烧瓶投射物")
			if bottles.size()==1:
				check(bottles[0].ra2_arcing,"燃烧瓶抛物线")
				bottles[0]._step_arc(bottles[0]._arc_dur)
				check(second.hp==hp_before,"第二名驻军不受伤")
				check(nearby_ally.hp<hp_before,"落点波及友军")
				var after:float=room.hp
				bottles[0]._explode()
				check(room.hp==after,"命中只结算一次")
				check(get_tree().get_nodes_in_group("t1_skill_fx").filter(func(f):return f.kind=="fire").size()==1,"单次燃烧表现")
				check(guard.hp<hp_before and room.hp<room.max_hp,"燃烧瓶伤及一名驻军和建筑")
			var ray=group.R3S_RAY
			check(not ray.ability_ready(0) and is_equal_approx(ray.T1.speed_scale(ray),0.5),"黄貂鱼陆地")
			ray.position=Vector2(3050,1500)
			check(ray.ability_ready(0) and is_equal_approx(ray.T1.speed_scale(ray),1.0) and ray.use_ability(0),"黄貂鱼水面")
			ray.T1.tick(ray,1.1)
			check_shore(w,Vector2(800,2000),Vector2(3050,1500))
			var bear=group.R3S_BEAR
			var foe=w.spawn_unit("R3S_CONS","enemy",bear.position+Vector2(0,60))
			check(bear.use_ability(0) and foe._stun_timer>0,"咆哮震慑")
			var frog=group.R3S_FROG
			var rider=group.R3S_CONS
			check(frog.logistics.capacity==5 and frog.logistics.can_board(rider) and not frog.logistics.can_board(ray),"牛蛙装载限制")
			rider.set_stowed(frog)
			frog.logistics.passengers.append(rider)
			var landing:=Vector2(1500,2000)
			check(frog.use_ability(0,landing),"弹射指令")
			frog.T1.tick(frog,0.1)
			var chute=preload("res://scripts/world/ra3_parachute.gd")
			check(rider.embarked_in==null and rider.position==frog.position and rider.special.has("t1_flight"),"从牛蛙起飞")
			var flight_time:float=rider.special.t1_flight.duration
			chute.descend(rider,flight_time*0.5)
			check(rider.position.distance_to(frog.position.lerp(landing,0.5))<0.1 and rider._visual_lift()>0 and rider.collision_layer==0,"弹射中途")
			chute.descend(rider,flight_time*0.5)
			check(rider.position.distance_to(landing)<30,"弹射落点")
			check(not rider.special.has("t1_flight") and is_equal_approx(rider.special.para_height,115.0),"乘员开伞")
			chute.descend(rider,BattleClock.NORMAL_SCALE)
			check(is_equal_approx(rider.special.para_height,57.5) and rider.collision_mask==0,"乘员下降中")
			chute.descend(rider,BattleClock.NORMAL_SCALE)
			check(not rider.special.has("para_height") and not rider.special.has("t1_fall_rate") and rider.hp>0 and rider.is_in_group("ground_units"),"乘员落地")

			var sickle=group.R3S_SICKLE
			var goal:Vector2=sickle.position+Vector2(0,-140)
			plays=Ra2Sfx.a_plays
			check(sickle.use_ability(0,goal),"跳跃起跳")
			check(Ra2Sfx.a_plays==plays+3,"镰刀两层起跳音效和己方语音")
			sickle.T1.tick(sickle,2)
			check(sickle.position.distance_to(goal)<1,"跳跃落地")
			var eng=group.R3S_ENG
			eng.position=Vector2(1200,2350)
			check(eng.use_ability(0,eng.position+Vector2(0,40)),"工程师施工")
			var wet=w._place_building("R3S_REF","ally",Vector2(2990,1750),false,true,true,0)
			check(wet.under_construction and wet.data.get("water_bound",false),"海上矿场施工")
			var memory:Dictionary=wet.fog_model_3d()
			var fog=preload("res://scripts/world/fog_building_memory.gd")
			check(memory.t1_water and fog.valid_model_3d(memory),"水上矿场迷雾记忆")
			memory.folder=GameData.get_building("R3S_BARR").cnc4_model
			check(not fog.valid_model_3d(memory),"拒绝错配模型")
			var old_dir:Vector2=wet.dock_outward()
			wet.set_cnc4_facing(1)
			check(absf(wet.dock_outward().dot(old_dir))<0.001 and wet.dock_outward().dot(wet.refinery_dock_point(10)-wet.position)>0,"托盘泊位随旋转")
			var codec = preload("res://scripts/save/battle_snapshot.gd").new()
			rider.set_stowed(frog)
			frog.logistics.passengers.append(rider)
			check(frog.T1.eject(frog,landing),"第二次弹射")
			chute.descend(rider,rider.special.t1_flight.duration*0.3)
			var airborne_pos:Vector2=rider.position
			flak.ability_at(0).tick(2.0*BattleClock.NORMAL_SCALE)
			check(flak.use_ability(0),"防空步兵切回普通模式")
			flak.T1.tick(flak,0.4)
			drone._fire_shot(vehicle)
			drone.T1.Alt.tick_target(vehicle,0.1)
			var snapshot = bytes_to_var(var_to_bytes(codec.capture(w)))
			preload("res://scripts/save/battle_snapshot.gd").new().restore(w,snapshot)
			var switching=w.units.filter(func(u):return u.special.has("t1_pack"))
			check(switching.size()==1 and is_equal_approx(switching[0].special.t1_pack,0.6),"读档保留切换剩余时间")
			var held=w.units.filter(func(u):return u.special.has("t1_held"))
			check(held.size()==1 and is_equal_approx(held[0].special.t1_held,0.2),"读档保留静滞剩余时间")
			var airborne=w.units.filter(func(u):return u.special.has("t1_flight"))
			check(airborne.size()==1,"读档保留飞行")
			if airborne.size()==1:
				var restored=airborne[0]
				check(restored.position.distance_to(airborne_pos)<0.1 and restored.is_in_group("air_units") and restored.collision_mask==0,"读档恢复弹射位置和碰撞")
				chute.descend(restored,1.0)
				check(w.paused and get_tree().paused and restored.position==airborne_pos,"读档暂停时保持飞行进度")
				screen.hud._toggle_pause()
				if switching.size()==1:
					var back=switching[0]
					back.T1.tick(back,0.6)
					check(not back.special.t1_mode and not back.weapon.has("t1_alt") and back.attack_range==back.data.weapon.range,"恢复原有攻击和射程")
				if held.size()==1:
					held[0].T1.Alt.tick_target(held[0],0.2)
					check(not held[0].special.has("t1_held"),"读档后如期解除静滞")
				chute.descend(restored,restored.special.t1_flight.duration+2.0*BattleClock.NORMAL_SCALE)
				check(restored.is_in_group("ground_units") and not restored.special.has("para_height") and restored.hp>0,"跨阶段大步长落地")
			check(w.units.any(func(u):return u.unit_id=="R3S_CONS" and u.special.get("t1_mode",false) and u._active_weapon().damage==15),"读档保留切换状态")
			check("R3S_FACT" in w.owned_building_ids() and w.struct_ready.get("R3S_FACT",0)==1,"读档工厂")
			check(w.units.any(func(u):return u.unit_id=="R3S_MCV" and u.deploy_building_id()=="R3S_YARD"),"读档基地车")
		screen.queue_free()
		await get_tree().process_frame
	BattleRequest.configure_skirmish("ra2",{"country":"苏联 (RA3)","enemy_country":"苏联 (RA3)","opening":"mcv","map_layout":"yr_dryheat"})
	var opening = load("res://scenes/battle.tscn").instantiate()
	add_child(opening)
	await get_tree().process_frame
	var world = opening.battle
	check(world.roster_faction("enemy")=="ra3_soviet","RA3 对手")
	if world.skirmish_ai!=null:
		check(world.skirmish_ai.enemy_base=="ra3_soviet","AI 阵营")
		var ai_mcvs=world.units.filter(func(u):return u.side=="enemy" and u.unit_id=="R3S_MCV")
		if not ai_mcvs.is_empty(): check(world.deploy_construction_vehicle(ai_mcvs[0],true),"AI 展开")
		check("R3S_YARD" in world.owned_building_ids("enemy"),"AI 基地")
		var ai = world.skirmish_ai
		var profile: Dictionary = ai.profile(ai.difficulty).duplicate(true)
		var next: String = ai.ra3_next_structure(world.owned_building_ids("enemy"),0.0,0.0,profile)
		check(next=="R3S_POWER","AI 电力前置")
		ai._request_ra3_structure(next)
		check(world.structure_jobs("building","enemy").any(func(job):return job.id=="R3S_POWER"),"AI 发起建设")
		var enemy_barracks = world._place_building("R3S_BARR","enemy",world.enemy_base_center+Vector2(200,0),true)
		# 当前 AI 按克制关系选兵。用编制上限分别验证兵营的两条合法生产路径。
		profile.unit_caps = {}
		for uid in ai.RA3_LINE_CHOICES["R3S_BARR"]:
			if uid != "R3S_CONS": profile.unit_caps[uid] = 0
		ai._try_train_ra3([enemy_barracks],ai._own_units(),profile)
		check(enemy_barracks.production.has("R3S_CONS"),"AI 兵营生产")
		var enemy_factory = world._place_building("R3S_FACT","enemy",world.enemy_base_center+Vector2(450,0),true)
		enemy_barracks.cancel_queue()
		profile.unit_caps["R3S_CONS"] = 0
		profile.unit_caps.erase("R3S_BIKE")
		ai._try_train_ra3([enemy_barracks],ai._own_units(),profile)
		check(enemy_barracks.production.has("R3S_BIKE"),"AI 建厂后从兵营训练摩托")
		check(not enemy_factory.can_queue("R3S_BIKE"),"AI 工厂不接受摩托订单")
	var mcvs = world.units.filter(func(u):return u.side=="ally" and u.unit_id=="R3S_MCV")
	check(mcvs.size()==1 and mcvs[0].can_deploy(),"原图基地车开局")
	if not mcvs.is_empty():
		check(mcvs[0].deploy(),"展开基地车")
		await get_tree().process_frame
		check("R3S_YARD" in world.owned_building_ids(),"展开为苏联建造厂")
		for b in world._buildings_for_side("ally"):
			if b.building_id=="R3S_YARD":
				check(world.ConstructionRepack.execute(world,b,true),"建造厂收起")
				check(world.units.any(func(u):return u.side=="ally" and u.unit_id=="R3S_MCV"),"收起后基地车")
	opening.queue_free()
	await get_tree().process_frame
	print("RA3_T1 checks=",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)

