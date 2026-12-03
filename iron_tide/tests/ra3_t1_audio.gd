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
	print("T1_AUDIO checks=",checks," failed=",failed)
	screen.free()
	get_tree().quit(1 if failed else 0)
