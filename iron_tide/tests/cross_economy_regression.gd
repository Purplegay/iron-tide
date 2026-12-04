extends "res://tests/ra3_damage_adapter_regression.gd"
const Econ = preload("res://scripts/core/cross_economy.gd")
const IDS := ["MTNK","R3MIRAGE","C4GDI_HUNTER","HTNK"]
var report := {"catalog":{},"shots":{},"duels":[],"armies":[],"production":[]}

func exercise_mode(mode: String) -> void:
	if mode == MatchRules.RA2: return
	setup_logistics_scene(mode,"美国")
	for node in battle.units+battle.buildings: node.free()
	battle.units.clear()
	battle.buildings.clear()
	if battle.fog!=null: battle.fog.free(); battle.fog=null
	GM.god_mode=false
	GM.one_shot_kill=false
	var rules: Dictionary = Econ.RULES.data
	for id in Econ.index():
		var entry: Array = Econ.index()[id]
		var data: Dictionary = GameData.get_unit(id)
		if data.is_empty(): data=GameData.get_building(id)
		check(not data.is_empty() and float(data.get("hp",0))>0 and float(data.get("cost",0))>0,"有效基础血量与造价 "+id)
		if data.is_empty(): continue
		var kind := Econ.category(data,entry[1],not GameData.unit_index.has(id))
		check(rules.fixed.has(kind),"有效固定类别 "+id)
		var quantities: Array=[]
		for budget in [5000,10000,20000]:
			quantities.append(floori(float(budget)/float(data.cost)))
		report.catalog[id]={"role":entry[1],"cost":data.cost,"hp":data.hp,"category":kind,"quantities":quantities}
	for id in IDS:
		var shooter=actor(id,"ally",Vector2(1600,1800))
		shooter._grant_veteran(0,false)
		shooter.bonuses={}
		for other in IDS:
			var victim=make_target(other)
			victim.hull_angle=PI
			victim.hp=10000.0
			var before: float=victim.hp
			shooter._fire_shot(victim)
			for shot in battle.projectiles_root.get_children():
				if not shot is Projectile or shot.is_queued_for_deletion(): continue
				for tick in 360:
					if shot.is_queued_for_deletion(): break
					shot._physics_process(1.0/60.0)
			var amount: float=before-victim.hp
			report.shots[id+"/"+other]=amount
			check(amount>0.0,"实际命中 "+id+" → "+other,amount)
			check(Econ.factor(victim,{"economy_origin":Econ.game_of(victim)},"AP")==1.0,"同作不换算 "+other)
			remove_actor(victim)
		remove_actor(shooter)
	var baseline: Dictionary={"MTNK/MTNK":65.0,"HTNK/HTNK":90.0,"R3MIRAGE/R3MIRAGE":200.0,"C4GDI_HUNTER/C4GDI_HUNTER":78.0}
	for key in baseline:
		check(is_equal_approx(report.shots[key],baseline[key]),"原有单发伤害 "+key)
	var prism_hit := 200.0*1.3
	check(is_equal_approx(report.shots["R3MIRAGE/MTNK"],prism_hit),"幻影光束只换算一次")
	var apoc=make_target("R3APOC")
	var factor:=Econ.factor(apoc,{"economy_origin":0},"AP")
	check(is_equal_approx(factor,1.8),"RA2 对 RA3 重型固定倍率",factor)
	apoc.data=apoc.data.duplicate(true)
	apoc.data.cost*=3
	apoc.data.hp*=2
	apoc.hp=20
	apoc.max_hp*=2
	check(Econ.factor(apoc,{"economy_origin":0},"AP")==factor,"造价、基础血量、残血和升级不改变比例")
	check(Econ.factor(apoc,{},"")==1.0,"无武器来源的伤害不映射")
	remove_actor(apoc)
	var dog=make_target("DOG")
	var ra3_dog_fac:=Econ.factor(dog,{"economy_origin":1},"YR_SOV_SA")
	check(is_equal_approx(ra3_dog_fac,0.44),"按步兵目标查表",ra3_dog_fac)
	var cnc4_dog_fac:=Econ.factor(dog,{"economy_origin":2,"cnc4_attack":true,"economy_unit":"C4GDI_WOLF"},"SA")
	check(is_equal_approx(cnc4_dog_fac,3.5),"不同射手都按目标类别取值",cnc4_dog_fac)
	remove_actor(dog)
	check(Econ.index()["C4GDI_WOLF"][1]=="anti_infantry" and Econ.index()["C4GDI_TALON"][1]=="light" and Econ.index()["C4GDI_RHINO"][1]=="heavy","狼式/利爪/犀牛定位归属正确")
	for i in IDS.size():
		for j in range(i+1,IDS.size()):
			if IDS[j]=="HTNK" and IDS[i]=="MTNK": continue
			report.duels.append(fight(IDS[i],IDS[j],1,1))
			for budget in [5000,10000,20000]:
				var a:=floori(float(budget)/float(GameData.get_unit(IDS[i]).cost))
				var b:=floori(float(budget)/float(GameData.get_unit(IDS[j]).cost))
				var result:=fight(IDS[i],IDS[j],a,b)
				result.budget=budget
				if IDS[j]=="HTNK" and IDS[i]=="C4GDI_HUNTER":
					result.first_wins_of_200=200-phase_wins(IDS[j],IDS[i],b,a)
					check(result.first_wins_of_200>=65 and result.first_wins_of_200<=135,"同价犀牛猎手胜率 "+str(budget),result.first_wins_of_200)
				else:
					result.first_wins_of_200=phase_wins(IDS[i],IDS[j],a,b)
				report.armies.append(result)
	for id in Econ.index():
		if not GameData.unit_index.has(id): continue
		var data:=GameData.get_unit(id)
		var seconds:=BattleClock.production_real_seconds(GameData.ra2_build_time(data),data)*GM.fast_forward
		check(seconds>0.0,"有效生产时间 "+id)
		if seconds<=0: continue
		for minute in [5,10,15]:
			# Single funded queue, 3000 starting credits and 3000/minute. No discounts.
			var money:int=3000+3000*minute
			var count:=mini(floori(minute*60.0/seconds),floori(float(money)/float(data.cost)))
			check(count*data.cost<=money and count*seconds<=minute*60.0+0.001,"预算和产能上限 "+id)
			report.production.append([id,minute,seconds,count])
	var f:=FileAccess.open(output_dir.path_join("economy.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "))
	f.close()
	screen.free()
	Music.stop()
	Ra2Sfx.stop_all()
	await get_tree().process_frame

# Fixed firing lanes. Simultaneous volleys, focus fire, no shot spillover.
func fight(a:String,b:String,na:int,nb:int) -> Dictionary:
	var ids:=[a,b]
	var alive:=[na,nb]
	var hp:=[float(GameData.get_unit(a).hp),float(GameData.get_unit(b).hp)]
	var left:=hp.duplicate()
	var next:=[0.0,0.0]
	var interval:=[0.0,0.0]
	for i in 2:
		var data:=GameData.get_unit(ids[i])
		interval[i]=float(data.weapon.cooldown)/(BattleClock.NORMAL_SCALE if not BattleClock.native_seconds_clock(data) else 1.0)
	for step in 2000:
		var now:=minf(next[0],next[1])
		var firing:=alive.duplicate()
		for i in 2:
			if next[i]>now+0.00001: continue
			next[i]+=interval[i]
			var j:=1-i
			for shot in firing[i]:
				left[j]-=report.shots[ids[i]+"/"+ids[j]]
				if left[j]<=0.00001:
					alive[j]-=1
					left[j]=hp[j]
					if alive[j]==0: break
		if alive[0]==0 or alive[1]==0:
			return {"ids":ids,"count":[na,nb],"left":alive,"seconds":now}
	check(false,"对射未结束 "+a+b)
	return {}

# Independent opening phases; each live unit keeps its own native cooldown.
func phase_wins(a:String,b:String,na:int,nb:int) -> int:
	var ids:=[a,b]
	var wins:=0
	for sample in 200:
		var state:=48271*(sample+31)
		var clocks:=[[],[]]
		var count:=[na,nb]
		var interval:=[0.0,0.0]
		var hp:=[0.0,0.0]
		var damage:=[float(report.shots[a+"/"+b]),float(report.shots[b+"/"+a])]
		for i in 2:
			var data:=GameData.get_unit(ids[i])
			hp[i]=float(data.hp)
			interval[i]=float(data.weapon.cooldown)/(BattleClock.NORMAL_SCALE if not BattleClock.native_seconds_clock(data) else 1.0)
			for u in count[i]:
				state=(state*16807)%2147483647
				clocks[i].append(float(state)/2147483647.0*interval[i])
		var left:=hp.duplicate()
		for turn in 3000:
			var side:=0
			var index:=0
			var first:=INF
			for i in 2:
				for u in count[i]:
					if clocks[i][u]<first:
						first=clocks[i][u]
						side=i
						index=u
			clocks[side][index]+=interval[side]
			var victim:=1-side
			left[victim]-=damage[side]
			if left[victim]<=0.000001:
				left[victim]=hp[victim]
				count[victim]-=1
				if count[victim]==0: break
		if count[0]>0 and count[1]>0: check(false,"独立首发样本超时")
		if count[0]>0: wins+=1
	return wins

