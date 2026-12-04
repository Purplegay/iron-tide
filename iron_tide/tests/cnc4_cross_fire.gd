extends "res://tests/ra3_damage_adapter_regression.gd"

func exercise_mode(mode: String) -> void:
	if mode == MatchRules.RA2: return
	setup_logistics_scene(mode,"美国")
	for node in battle.units+battle.buildings: node.free()
	battle.units.clear()
	battle.buildings.clear()
	if battle.fog!=null: battle.fog.free(); battle.fog=null
	GM.god_mode=false
	GM.one_shot_kill=false
	check(CombatMath.damage_caption(0.264)=="0.26" and CombatMath.damage_caption(0.001)=="<0.01" and CombatMath.damage_caption(0.0)=="0","正伤害不显示零")
	var same_game := {"C4GDI_TROOPER":36.0,"C4GDI_HUNTER":78.0,"C4GDI_TITAN":45.0,"C4GDI_ORCA":24.0,"C4GDI_BULLDOG":3.2,"C4GDI_TALON":9.0,"C4GDI_STRIKER":9.0,"C4GDI_WOLF":1.76,"C4GDI_COMMANDO":108.0,"C4GDI_SHOCKWAVE":40.1,"C4GDI_SANDSTORM":25.0,"C4GDI_MAMMOTH":80.0,"C4GDI_MASTODON":80.0,"C4GDI_REFRACTOR":75.0}
	var tested:=[]
	for id in preload("res://data/cnc4_commander.json").data.units.keys()+["MTNK","HTNK","HTK","FV","TNKD","MGTK","APOC","E2","GGI"]:
		var data:=GameData.get_unit(id)
		if data.is_empty() or not data.get("weapon",{}).has("damage") or data.get("weapon",{}).get("cnc4_heal_weapon",false):
			print("NONUNIT ",id," ",GameData.get_building(id).get("weapon",{}).get("damage",0))
			continue
		var gun=actor(id,"ally",Vector2(1800,1800))
		gun._grant_veteran(0,false)
		gun.bonuses={}
		var w:Dictionary=gun.weapon
		if not w.has("damage") or w.get("cnc4_heal_weapon",false):
			print("INACTIVE ",id)
			remove_actor(gun)
			continue
		var clip:Dictionary=w.get("cnc4_clip",{})
		var shots:=[]
		for other in ["DOG","E1","HARV","HTK","MTNK","C4GDI_HUNTER"]:
			var target=make_target(other)
			target.hull_angle=PI
			var before:float=target.hp
			gun._fire_shot(target)
			for shot in battle.projectiles_root.get_children():
				if not shot is Projectile or shot.is_queued_for_deletion(): continue
				for tick in 360:
					if shot.is_queued_for_deletion(): break
					shot._physics_process(1.0/60.0)
			if w.get("sonic_charge",false):
				Cnc4GdiAbilities.Native.tick_charges(battle,Cnc4Progression._root(battle),2.2)
			var loss:float=before-target.hp
			if same_game.has(id):
				check(loss>0,"命中扣血 "+id+"/"+other,loss)
				if other=="C4GDI_HUNTER":
					tested.append(id)
					check(is_equal_approx(loss,same_game[id]),"同作对猎手伤害保持 "+id,loss)
			shots.append(snappedf(loss,0.001))
			if id=="C4GDI_WOLF" and other=="DOG":
				check(loss>=5.0,"狼式双管齐射打警犬伤害合理",loss)
			if id=="C4GDI_WOLF" and other in ["HARV","HTK"]:
				check(loss>=1.0,"狼式齐射扣血 "+other,loss)
			remove_actor(target)
		print("FIRE ",id," ",data.cost," ",w.damage," ",gun.cooldown/(1.0 if BattleClock.native_seconds_clock(data) else BattleClock.NORMAL_SCALE)," ",clip.get("size",0)," ",clip.get("clip_reload_time",0)," ",w.get("cnc4_slots",w.get("burst",1))," ",shots)
		remove_actor(gun)
	check(tested.size()==same_game.size(),"覆盖全部作战单位",tested)
	for id in same_game:
		if id!="C4GDI_WOLF": time_to_kill(id,"HARV")
	for id in ["C4GDI_WOLF","C4GDI_BULLDOG","HTNK","MTNK"]:
		for other in ["DOG","E1","HARV","HTK","MTNK"]:
			time_to_kill(id,other)
	screen.free()
	Music.stop()
	Ra2Sfx.stop_all()
	await get_tree().process_frame


func time_to_kill(id:String, other:String) -> Array:
	var hit_times := []
	var gun=actor(id,"ally",Vector2(1800,1800))
	gun._grant_veteran(0,false)
	gun.bonuses={}
	var target=make_target(other)
	target.hull_angle=PI
	gun.attack_target=target
	gun.attack_ordered=true
	gun.hull_angle=0.0
	gun.turret_angle=0.0
	gun._cd_timer=0.0
	var dt:=BattleClock.NORMAL_SCALE/60.0
	var native:=BattleClock.native_seconds_clock(gun.data)
	var elapsed:=0.0
	var hits:=0
	for frame in 60*220:
		var old:float=gun._cd_timer
		var hp:float=target.hp
		if native:
			Cnc4GdiAbilities.tick(gun,1.0/60.0)
			if id=="C4GDI_SHOCKWAVE":
				Cnc4GdiAbilities.Native.tick_charges(battle,Cnc4Progression._root(battle),1.0/60.0)
		gun._cd_timer=maxf(0.0,old-(1.0/60.0 if native else dt))
		gun._advance_firing(dt,old,target,1.0/BattleClock.NORMAL_SCALE if native else 1.0)
		for p in battle.projectiles_root.get_children():
			if p is Projectile and not p.is_queued_for_deletion(): p._physics_process(dt)
		elapsed+=1.0/60.0
		if target.hp<hp:
			hits+=1
			hit_times.append(elapsed)
		if target._dead or target.hp<=0.0: break
	if id=="C4GDI_WOLF":
		var bounds:Array={"R3S_CONS":[0.3,3.0],"DOG":[0.4,2.0],"E1":[0.7,2.5],"HARV":[32.0,52.0],"HTK":[6.0,16.0],"MTNK":[10.0,22.0]}[other]
		check(elapsed>=bounds[0] and elapsed<=bounds[1],"狼式击杀时间 "+other,elapsed)
	if id=="C4GDI_BULLDOG" and other in ["DOG","E1"]:
		check(elapsed<=9.0,"斗牛犬反步击杀时间 "+other,elapsed)
	print("TTK ",id,"/",other," ",elapsed," hits ",hits," hp ",target.hp," DPS ",(float(target.max_hp)-target.hp)/elapsed)
	check(target.hp<=0.0 and hits>0,"实发击杀 "+id+"/"+other,elapsed)
	remove_actor(gun)
	remove_actor(target)
	return hit_times
