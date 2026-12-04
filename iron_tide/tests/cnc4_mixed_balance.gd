extends "res://tests/cnc4_cross_fire.gd"

func exercise_mode(mode: String) -> void:
	if mode == MatchRules.RA2: return
	setup_logistics_scene(mode,"美国")
	for node in battle.units + battle.buildings: node.free()
	battle.units.clear()
	battle.buildings.clear()
	if battle.fog != null: battle.fog.free(); battle.fog = null
	GM.god_mode = false
	GM.one_shot_kill = false
	var timings := {}
	for unit in ["HUNTER","TITAN","MAMMOTH","REFRACTOR","ORCA","TROOPER","SHEPPARD","SPARTAN"]:
		for victim in ["HTNK","R3S_HAMMER","R3MIRAGE","APOC","R3APOC"]:
			timings[unit+"/"+victim] = time_to_kill("C4GDI_"+unit,victim)
	for unit in ["HTNK","MTNK","R3MIRAGE","R3S_HAMMER"]:
		var reverse := time_to_kill(unit,"C4GDI_HUNTER")
		if unit == "R3S_HAMMER":
			budget_duel("C4GDI_HUNTER",unit,timings["HUNTER/"+unit],reverse)
	for unit in ["WOLF","BULLDOG"]:
		time_to_kill("C4GDI_"+unit,"R3S_CONS")
	for unit in ["SANDSTORM","TALON"]:
		for victim in ["ORCA","R3S_TWIN"]:
			time_to_kill("C4GDI_"+unit,victim)
	for id in ["GAPILL","R3S_SENTRY","GAWEAP","R3S_FACT"]:
		var site = battle._place_building(id,"enemy",Vector2(2100,1800),true)
		site._buildup_play = -1.0
		site.set_process(false)
		for unit in ["HUNTER","JUGGERNAUT"]:
			var gun = actor("C4GDI_"+unit,"ally",Vector2(1800,1800))
			gun.bonuses = {}
			site.hp = site.max_hp
			var before: float = site.hp
			gun._fire_shot(site)
			for p in battle.projectiles_root.get_children():
				if p is Projectile:
					for frame in 360:
						if p.is_queued_for_deletion(): break
						p._physics_process(1.0/60.0)
			print("SITE ",unit,"/",id," ",before-site.hp," / ",before)
			check(site.hp < before,"建筑实发 "+unit+"/"+id)
			remove_actor(gun)
		remove_actor(site)
	screen.free()
	Music.stop()
	Ra2Sfx.stop_all()
	await get_tree().process_frame

# 只对等间隔的单发直伤使用命中次数模型。每辆车独立首发，击毁后不转移溢出。
func budget_duel(a: String, b: String, first: Array, second: Array) -> void:
	check(first.size() == 2 and second.size() == 38,"猎手与铁锤正面命中次数",[first.size(),second.size()])
	var periods := []
	for series in [first,second]:
		if series.size() < 2:
			check(false,"缺少连续命中 "+a+"/"+b)
			return
		var period: float = (series.back()-series.front())/(series.size()-1)
		for i in range(1,series.size()):
			check(absf(series[i]-series[i-1]-period)<0.04,"验证等间隔 "+a+"/"+b)
		periods.append(period)
	for budget in [5000,10000,20000]:
		var wins := 0
		var quantities := [floori(float(budget)/GameData.get_unit(a).cost),floori(float(budget)/GameData.get_unit(b).cost)]
		for sample in 200:
			var state := 48271*(sample+31)
			var clocks := [[],[]]
			for side in 2:
				for u in quantities[side]:
					state = (state*16807)%2147483647
					clocks[side].append(float(state)/2147483647.0*periods[side])
			var required := [second.size(),first.size()]
			var remaining := required.duplicate()
			while not clocks[0].is_empty() and not clocks[1].is_empty():
				var side := 0 if clocks[0].min() <= clocks[1].min() else 1
				var index: int = clocks[side].find(clocks[side].min())
				clocks[side][index] += periods[side]
				var victim := 1-side
				remaining[victim] -= 1
				if remaining[victim] == 0:
					clocks[victim].pop_back()
					remaining[victim] = required[victim]
			if not clocks[0].is_empty(): wins += 1
		if budget >= 10000:
			check(wins >= 50 and wins <= 155,"整万预算未出现一边倒 "+str(budget),wins)
		print("BUDGET ",a,"/",b," ",budget," ",quantities," wins ",wins,"/200 period ",periods)

