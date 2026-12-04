extends Node
const T1=preload("res://scripts/units/ra3_soviet_t1.gd")
var failed:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func _ready() -> void:
	seed(20261203)
	BattleRequest.configure_skirmish("ra2",{"country":"苏联 (RA3)","enemy_country":"苏俄","map_layout":"coast","opening":"prebuilt","map_size":3200,"fog_of_war":false})
	var screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	var w=screen.battle
	var pack:Dictionary=GameData.raw_docs["ra3_t1_action_audio.json"].sounds
	check(pack.specs.size()==37 and pack.entries.size()==139,"动作音频清单")
	for key in pack.specs:
		var files:=GameData.ra2_sound_files(key)
		check(not files.is_empty() and files.size()==pack.specs[key].sounds.size(),key+" 事件解析")
	for entry in pack.entries.values():
		var stream=Ra2Sfx._stream(entry.file)
		check(stream!=null and stream.get_length()>0,entry.file+" 音频读回")
	var sparks=GameData.ra2_sound_files("r3sfx_repair_sparks")
	check(sparks.size()==21,"维修声库")
	for file in sparks:
		var clip=Ra2Sfx._stream(file)
		check(clip!=null and clip.get_length()>0,"维修火花 "+str(file))
	var truck=w.spawn_unit("R3S_MINER","ally",Vector2(1650,1700))
	var sound=preload("res://scripts/units/ra3_soviet_audio.gd").new()
	var start:int=Ra2Sfx.a_plays
	sound.movement(truck,w,0.1)
	check(Ra2Sfx.a_plays==start,"出生无水花")
	truck.position=Vector2(2100,1700)
	truck.velocity=Vector2(30,0)
	sound.movement(truck,w,0.1)
	check(Ra2Sfx.a_plays==start+2,"入水双层")
	check(sound.players.size()==1 and sound.players[0].playing,"水上移动循环")
	for i in 10: sound.movement(truck,w,0.1)
	check(Ra2Sfx.a_plays==start+2 and sound.players.size()==1,"连续移动不重播")
	truck.position=Vector2(1650,1700)
	sound.movement(truck,w,0.1)
	check(Ra2Sfx.a_plays==start+3 and sound.players.is_empty(),"上岸换声")
	var frog=w.spawn_unit("R3S_FROG","ally",Vector2(2100,1450))
	var drive=preload("res://scripts/units/ra3_soviet_audio.gd").new()
	frog.velocity=Vector2(25,0)
	start=Ra2Sfx.a_plays
	drive.movement(frog,w,0.1)
	check(Ra2Sfx.a_plays==start and drive.players.size()==2,"水上出生只启动车辆和水声循环")
	frog.velocity=Vector2.ZERO
	drive.movement(frog,w,0.1)
	check(drive.players.is_empty(),"停车同时关闭两层")
	for id in ["R3S_FROG","R3S_SPUT"]:
		var vehicle=w.spawn_unit(id,"ally",Vector2(1600,1500))
		var motor=preload("res://scripts/units/ra3_soviet_audio.gd").new()
		vehicle.velocity=Vector2(30,0)
		motor.movement(vehicle,w,0.1)
		check(motor.loop_key=="tracks" and motor.players.size()==1 and motor.players[0].playing,id+" 陆上履带循环")
		vehicle.position.x=2100
		motor.movement(vehicle,w,0.1)
		check(motor.loop_key==("frog_water" if id=="R3S_FROG" else "ship_water") and not motor.players.is_empty(),id+" 下水切换")
		vehicle.position.x=1600
		motor.movement(vehicle,w,0.1)
		check(motor.loop_key=="tracks" and motor.players.size()==1,id+" 返岸恢复履带")
		motor.stop()
	var b=w._place_building("R3S_REF","ally",Vector2(2890,1750),true)
	var audio=b.t1_audio()
	start=Ra2Sfx.a_plays
	audio.unload(b,2,2,0.1)
	check(Ra2Sfx.a_plays==start,"抓取前")
	audio.unload(b,1.9,2,0.5)
	check(Ra2Sfx.a_plays==start+2,"跨帧抓取转臂")
	audio.unload(b,1.4,2,1.4)
	check(Ra2Sfx.a_plays==start+2,"不重播抓取")
	audio.building(b,0.8)
	check(Ra2Sfx.a_plays==start+2,"尚未落矿")
	audio.building(b,0.1)
	check(Ra2Sfx.a_plays==start+3,"落矿")
	audio.building(b,2.5)
	check(Ra2Sfx.a_plays==start+4 and audio.returning<0,"回转一次")
	var site=w._place_building("R3S_POWER","ally",Vector2(1200,1700),false,true,true)
	site.t1_audio().building(site,0.1)
	check(site.t1_audio().players.size()==1,"施工循环")
	site.under_construction=false
	site.t1_audio().building(site,0.1)
	check(site.t1_audio().players.is_empty(),"完工停声")
	for wet in [false,true]:
		var yard=w._place_building("R3S_YARD","ally",Vector2(2650 if wet else 1300,1400),true)
		start=Ra2Sfx.a_plays
		yard.start_cnc4_unpack()
		yard._process(2.1*BattleClock.NORMAL_SCALE)
		check(Ra2Sfx.a_plays-start==(5 if wet else 3),"建造厂水陆展开 "+str(wet)+" "+str(Ra2Sfx.a_plays-start))
		var post=w._place_building("R3S_POST","ally",Vector2(2530 if wet else 1400,1550),true)
		start=Ra2Sfx.a_plays
		post.start_cnc4_unpack()
		check(Ra2Sfx.a_plays-start==(3 if wet else 1),"前哨站展开 "+str(wet))
	await check_attack_audio(w)
	print("T1_AUDIO checks=",checks," failed=",failed)
	screen.free()
	get_tree().quit(1 if failed else 0)

func check_attack_audio(w) -> void:
	for index in [GameData.unit_index, GameData.building_index]:
		for uid in index:
			if not uid.begins_with("R3") and uid != "YURIKO": continue
			var reports := []
			for key in index[uid]:
				var item = index[uid][key]
				if not item is Dictionary or not key.contains("weapon"): continue
				var report := str(item.get("report", ""))
				reports.append([key, item.get("name",""), report])
				if report.is_empty(): continue
				var files := GameData.ra2_sound_files(report)
				check(not files.is_empty(), uid+" "+report)
				for file in files:
					check(Ra2Sfx._stream(file) != null, uid+" "+file)
			print("RA3_REPORT ",uid," ",JSON.stringify(reports))
	var pos := Vector2(1500,1500)
	var frog = w.spawn_unit("R3S_FROG","ally",pos)
	frog._grant_veteran(2, false)
	var air = w.spawn_unit("R3S_MIG","enemy",pos+Vector2(120,0))
	check(frog._weapon_for_target(air).get("report","") == "ra3_R3S_FROG_fire", "牛蛙精英使用原版对空声")
	frog._vet_elite_weapon = frog._vet_elite_weapon.duplicate()
	frog._vet_elite_weapon.report = "FlakTrackAttackAir"
	frog._ra2_weapon_override.report = "FlakTrackAttackAir"
	preload("res://scripts/rules/native_combat.gd").restore(frog)
	check(frog._weapon_for_target(air).report == "ra3_R3S_FROG_fire" and frog._vet_elite_weapon.report == "ra3_R3S_FROG_fire", "牛蛙读档恢复原版对空声")
	check_continuous_audio(w, pos)
	var target = w.spawn_unit("HTNK", "enemy", pos + Vector2(100,0))
	for key in ["ra3_R3S_SICKLE_fire", "ra3_R3S_SICKLE_fire_layer1", "ra3_R3S_CONS_fire", "ra3_R3S_CONS_fire_layer1", "ra3_R3S_SENTRY_fire", "ra3_R3S_SENTRY_fire_tail"]:
		var spec := GameData.ra2_sound_spec(key)
		for file in GameData.ra2_sound_files(key):
			check(Ra2Sfx._stream(file) != null, "音频解码 "+file)
		check(spec.limit == 3, key+" 并发上限")
	check(GameData.ra2_sound_spec("ra3_R3S_CONS_fire_layer1").delay_ms == [300.0,350.0], "动员兵延时范围")
	var sickle = w.spawn_unit("R3S_SICKLE","ally",pos)
	Ra2Sfx.stop_all()
	var start := Ra2Sfx.a_plays
	sickle._fire_shot(target, true)
	check(Ra2Sfx._pool_sound_id.has("ra3_R3S_SICKLE_fire_layer1") and Ra2Sfx.a_plays == start+2, "镰刀首发双层")
	sickle._fire_shot(target, false)
	check(Ra2Sfx.a_plays == start+2, "镰刀连射不叠播")
	var cons: Dictionary = GameData.unit_index.R3S_CONS.weapon
	start = Ra2Sfx.a_plays
	Ra2Sfx.play_weapon(cons, pos)
	check(Ra2Sfx.a_plays == start+1, "动员兵首层")
	await get_tree().create_timer(0.4, true, false, true).timeout
	check(Ra2Sfx.a_plays == start+2, "动员兵延迟层")
	Ra2Sfx.play_weapon(cons, pos)
	Ra2Sfx.stop_all()
	start = Ra2Sfx.a_plays
	await get_tree().create_timer(0.4, true, false, true).timeout
	check(Ra2Sfx.a_plays == start, "退场取消延迟层")
	var sentry = w._place_building("R3S_SENTRY","ally",pos+Vector2(0,100),true)
	sentry.attack_target = target
	for i in 5:
		sentry.special.ra3_defense_rounds = i
		sentry._fire()
		var voice = sentry.get_node_or_null("SentryAudio")
		if i < 4:
			check(voice != null and voice.stream.stream_count == 5 and voice.stream.loop and not voice.stream.shuffle, "哨戒炮顺序循环")
		else:
			check(voice == null and Ra2Sfx._pool_sound_id.has("ra3_R3S_SENTRY_fire_tail"), "换弹收尾")
	check(Ra2Sfx.a_plays == start+2, "哨戒炮全轮一轨一次收尾")
	sentry.special.ra3_defense_rounds = 0
	sentry._fire()
	var loop = sentry.get_node_or_null("SentryAudio")
	sentry.attack_target = null
	if loop != null: loop._process(0.01)
	check(loop != null and sentry.get_node_or_null("SentryAudio") == null and Ra2Sfx.a_plays == start+4, "丢失目标收尾")
	sentry.attack_target = target
	sentry._fire()
	Ra2Sfx.stop_all()
	check(sentry.get_node_or_null("SentryAudio") == null and Ra2Sfx.a_plays == start+5, "退出战斗静默清理")

func check_continuous_audio(w, pos: Vector2) -> void:
	const Tech = preload("res://scripts/units/ra3_soviet_tech.gd")
	const Parasite = preload("res://scripts/units/soviet_advanced.gd")
	for key in ["hammer","desol","grind","drone","dismantle"]:
		var files := GameData.ra2_sound_files("ra3_attack_"+key)
		check(not files.is_empty(), key+" 原版样本")
		for file in files:
			var stream := Ra2Sfx._stream(file)
			check(stream != null and stream.get_length() > 0, file)
	for uid in ["R3S_HAMMER","R3S_DESOL","R3S_GRIND"]:
		var actor = w.spawn_unit(uid,"ally",pos)
		var victim = w.spawn_unit("HTNK","enemy",pos+Vector2(20,0))
		if uid == "R3S_HAMMER": Tech.apply_mode(actor,true)
		actor.attack_target = victim
		actor._fire_shot(victim,true)
		var voice = actor.get_node_or_null("Ra3AttackAudio")
		check(voice != null and voice.playing and voice.stream.loop, uid+" 实际开火起声")
		if voice == null: continue
		check(voice.stream.shuffle == (uid != "R3S_HAMMER"),uid+" 顺序或随机")
		voice._process(0.01)
		actor._fire_shot(victim,true)
		check(voice == actor.get_node_or_null("Ra3AttackAudio") and not voice.fading,uid+" 连射续播")
		if uid == "R3S_GRIND": actor.attack_target = null
		else: Tech.apply_mode(actor,uid == "R3S_DESOL")
		voice._process(0.01)
		check(not voice.is_inside_tree() or voice.fading,uid+" 模式切换或失去目标停止")
		Ra2Sfx.stop_all()
	var drone = w.spawn_unit("R3S_DRONE","ally",pos)
	var host = w.spawn_unit("HTNK","enemy",pos+Vector2(30,0))
	drone._fire_shot(host,true)
	var loop = host.get_node_or_null("Ra3ParasiteAudio")
	check(loop != null,"寄生启动宿主循环")
	Parasite.burrow_tick(host,0.01)
	var hit = host.get_node_or_null("Ra3DismantleAudio")
	check(hit != null and not hit.stream.loop,"拆解伤害独立声")
	if loop != null and hit != null:
		loop._process(1.0)
		hit._process(1.0)
		check(loop.playing and hit.playing,"延迟后播放")
		Parasite.release_drone(host)
		loop._process(0.01)
		hit._process(0.01)
		check(not loop.is_inside_tree() and not hit.is_inside_tree(),"脱离停止两层")
	Ra2Sfx.stop_all()
	check(get_tree().get_node_count_in_group("ra3_attack_audio")==0,"战斗退出清理持续声")
