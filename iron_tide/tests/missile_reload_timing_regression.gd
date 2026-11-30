extends "res://tests/base_recovery_regression.gd"

const Racks = preload("res://scripts/units/soviet_advanced.gd")
var rows := []

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	MetaProgress.reset_save()
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		for pair in [["FV",165],["FV",275],["V3",550],["V3",825],["DRED",550],["DRED",825],["BSUB",550],["BSUB",825]]:
			await probe(mode,pair[0],pair[1])
		await rack_edges(mode)
	FileAccess.open(output_dir.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"checks":checks,"failed":failed},"  "))
	get_tree().quit(0 if failed == 0 else 1)

func probe(mode: String,id: String,distance: int) -> void:
	start(mode)
	BattleClock.set_speed(1.0)
	var origin := Vector2(650,1200)
	var launcher: Unit = battle.spawn_unit(id,"ally",origin)
	var target: Unit = battle.spawn_unit("HTNK","enemy",origin+Vector2(distance,0))
	target.max_hp = 100000.0
	target.hp = target.max_hp
	if battle.fog != null: battle.fog.call("_stamp_sight","ally",target.position,240.0,60.0,false)
	launcher.order_target(target,false,false)
	launcher.hull_angle = 0.0
	launcher.turret_angle = 0.0
	var live := {}
	var shots := []
	var frame := [0]
	var hp_hits := []
	var on_projectile := func(node):
		if node is Projectile:
			var row := {"create":frame[0],"release":frame[0],"impact":-1,"speed":node.speed}
			live[node] = row
			shots.append(row)
	var parent := launcher._pick_projectile_parent()
	parent.child_entered_tree.connect(on_projectile)
	var step := 1.0 / 15.0
	for i in range(1,701):
		frame[0]=i
		launcher._physics_process(step)
		for missile in battle.units:
			if missile == launcher or missile == target or not is_instance_valid(missile) or not missile.special.has("flight") or live.has(missile): continue
			var row := {"create":i,"release":-1,"impact":-1,"rail":missile.special.flight.get("rack_slot",-1)}
			live[missile]=row
			shots.append(row)
		for missile in live.keys():
			var row: Dictionary = live[missile]
			if row.impact != -1: continue
			var old_hp := target.hp
			missile._physics_process(step)
			if missile is Projectile:
				if missile._detonated: row.impact=i
			else:
				if row.release == -1 and (missile.special.flight.get("phase","rack") != "rack" or (id == "BSUB" and float(missile.special.flight.elapsed) >= float(missile.special.flight.windup))): row.release=i
				if missile._dead or missile.is_queued_for_deletion(): row.impact=i
			if target.hp < old_hp:
				row.damage = old_hp-target.hp
				hp_hits.append(i)
		var first_volley_size := 1 if id == "V3" else 2
		if shots.size() > first_volley_size and shots[first_volley_size - 1].impact >= 0: break
	parent.child_entered_tree.disconnect(on_projectile)
	var row := {"unit":id,"mode":mode,"distance":distance,"step_seconds":step,"fire_range":launcher.attack_range,"min_range":launcher.min_range,"rof":launcher.cooldown,"shots":shots,"hp_hits":hp_hits,"order":launcher.attack_ordered,"position":str(launcher.position),"native_speed":GameData.ra2_source_units.get("V3ROCKET" if id=="V3" else "DMISL",{}).get("speed",0) if id!="FV" else launcher.weapon.projectile_speed}
	rows.append(row)
	var volley_size := 1 if id == "V3" else 2
	if shots.size() > volley_size and shots[0].release >= 0:
		var next_frame := int(shots[volley_size].create)
		if id in ["FV","BSUB"]:
			check(next_frame - int(shots[0].create) == (50 if id == "FV" else 120), prefix + id + " preserves next-volley timing", row)
		else:
			var expected := int(shots[0].release) + (400 if id == "V3" else 80)
			check(next_frame == expected, prefix + id + " reload counts from release without extra tick", row)
	if id == "BSUB" and not shots.is_empty():
		# Speed=20 means 165 world units per stored second, or 220/s at Yuri 3.
		check(shots[0].release == 20 and shots[0].impact == (70 if distance == 550 else 95), prefix + "Boomer keeps rise and uses the retail cruise pace", row)
	if id == "FV" and not shots.is_empty():
		check(shots[0].speed == 520.0, prefix + "IFV missile uses the configured base speed", row)
	if id == "DRED" and not shots.is_empty():
		check(shots[0].release == 80 and shots[0].impact == (178 if distance == 550 else 206), prefix + "Dread preserves rail and uses rule-clock cruise", row)
	if id == "V3" and not shots.is_empty():
		check(shots[0].release == 60 and shots[0].impact == (203 if distance == 550 else 242), prefix + "V3 keeps rack time and uses rule-clock cruise", row)
	check(not shots.is_empty() and shots[0].impact >= 0 and not hp_hits.is_empty() and shots.size() >= (2 if id == "V3" else 3), prefix + id + " launches hits and reloads", row)
	await finish()

func rack_edges(mode: String) -> void:
	start(mode)
	for id in ["V3", "DRED"]:
		var launcher: Unit = battle.spawn_unit(id,"ally",Vector2(650,1200))
		var step := 1.0 / 15.0
		var frames := 400 if id == "V3" else 80
		var stock := frames * step
		launcher.special.missile_racks = [stock] if id == "V3" else [stock,stock + 2.0 * step]
		launcher.special.launcher_rof = stock
		for i in range(frames - 1): Racks.tick_racks(launcher,step)
		check(Racks.ready_racks(launcher) == 0 and launcher._cd_timer > 0, prefix + id + " cannot reload one tick early")
		Racks.tick_racks(launcher,step)
		check(Racks.ready_racks(launcher) == 1 and launcher._cd_timer == 0, prefix + id + " rack and ROF zero exactly", launcher.special.missile_racks)
		if id == "DRED":
			Racks.tick_racks(launcher,0.0)
			check(Racks.ready_racks(launcher) == 1, prefix + "no elapsed time leaves second rail pending")
			Racks.tick_racks(launcher,2.0 * step)
			check(Racks.ready_racks(launcher) == 2, prefix + "second rail reloads independently")
	await finish()