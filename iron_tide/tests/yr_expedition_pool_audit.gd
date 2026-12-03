extends "res://tests/expedition_regression.gd"
## Audit all 89 newly ported YR skirmish maps in Expedition random map pool & real battle startup.
const Native = preload("res://scripts/world/native_maps.gd")

func _new_yr_ids() -> Array:
	var idx := Native.IDS.find("yr_sinkswim")
	var end_idx := Native.IDS.find("ra3_infinity_isle")
	if idx < 0 or end_idx <= idx:
		return []
	return Native.IDS.slice(idx, end_idx)

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	MetaProgress.reset_save()
	var ids := _new_yr_ids()
	check(ids.size() == 89, "expected 89 new YR maps", ids.size())

	# 1. Natural random draw coverage across 4096 seeds (both stage 1 and multi-seat stage 8)
	var drawn: Dictionary = {}
	for n in 4096:
		var st := 1 if (n % 2 == 0) else 8
		var roster: Array = ["E1", "DEST"] if (n % 4 == 0) else ["E1"]
		for route: Dictionary in Campaign.routes({"stage": st, "seed": n, "history": [], "active_roster": roster}):
			drawn[str(route.map)] = true
	var missing_draw: Array = []
	for id: String in ids:
		if not drawn.has(id):
			missing_draw.append(id)
	check(missing_draw.is_empty(), "all 89 new YR maps naturally drawn by Campaign.routes()", missing_draw)

	# 2. Real Expedition battle startup + exact NAVAL shipyard probe + demanding task init on EVERY map
	var naval_ok_ids: Array = []
	var naval_fail_ids: Array = []
	var failed_maps: Array = []
	var stages_cycle: Array[int] = [3, 6, 16, 18, 19]

	for i in ids.size():
		var id: String = ids[i]
		var st: int = stages_cycle[i % stages_cycle.size()]
		# Stage 1 with DEST to verify real GAYARD placement + basic Expedition startup
		new_ready("美国", 1, id)
		var next: Dictionary = Expedition.state.duplicate(true)
		Army.add_unit(next, "DEST", 1)
		next.active_roster = ["E1", "DEST"]
		if not "DEST" in next.licenses:
			next.licenses.append("DEST")
		Expedition.commit(next)
		var launched := Expedition.launch(0)
		var ok1 := false
		var has_yard := false
		if launched:
			ok1 = instantiate_battle()
			if ok1:
				var rt = screen.expedition_runtime
				var tasks = rt.tasks
				has_yard = "GAYARD" in battle.owned_building_ids() and not rt.fleet_in_reserve
				var pts_ok: bool = tasks.state.points.all(func(p): return battle.path_service.same_zone(tasks.state.origin, p))
				ok1 = pts_ok and str(rt.error).is_empty() and str(tasks.error).is_empty()
				if not pts_ok:
					printerr("FAIL_ZONE_S1 ", id)
			else:
				printerr("FAIL_INIT_S1 ", id, " err=", screen.expedition_runtime.error if screen != null and screen.expedition_runtime != null else Expedition.error)
		else:
			printerr("FAIL_LAUNCH_S1 ", id, " err=", Expedition.error)
		await finish()

		if has_yard:
			naval_ok_ids.append(id)
		else:
			naval_fail_ids.append(id)
		var declared_naval: bool = id in Campaign.NAVAL
		check(has_yard == declared_naval, id + " NAVAL tag matches real shipyard placement", {"has_yard": has_yard, "declared": declared_naval})

		# Heavy stage test (escort/control/supply/research/defend)
		new_ready("美国", st, id)
		var launched2 := Expedition.launch(0)
		var ok2 := false
		if launched2:
			ok2 = instantiate_battle()
			if ok2:
				var rt2 = screen.expedition_runtime
				var tasks2 = rt2.tasks
				var pts_ok2: bool = tasks2.state.points.all(func(p): return battle.path_service.same_zone(tasks2.state.origin, p))
				ok2 = pts_ok2 and str(rt2.error).is_empty() and str(tasks2.error).is_empty()
				if not ok2:
					printerr("FAIL_HEAVY ", id, " st=", st, " err=", rt2.error, " terr=", tasks2.error)
			else:
				printerr("FAIL_INIT_HEAVY ", id, " st=", st, " err=", screen.expedition_runtime.error if screen != null and screen.expedition_runtime != null else Expedition.error)
		else:
			printerr("FAIL_LAUNCH_HEAVY ", id, " st=", st, " err=", Expedition.error)
		await finish()

		check(ok1, id + " stage 1 expedition startup & reachable tasks")
		check(ok2, id + " stage %d (%s) expedition startup & reachable tasks" % [st, Campaign.task(st)])
		if not ok1 or not ok2:
			failed_maps.append({"id": id, "s1": ok1, "st": st, "ok_st": ok2})

	var summary := {
		"maps": ids.size(),
		"drawn_count": ids.size() - missing_draw.size(),
		"missing_draw": missing_draw,
		"naval_ok_count": naval_ok_ids.size(),
		"naval_ok_ids": naval_ok_ids,
		"naval_fail_count": naval_fail_ids.size(),
		"failed_maps": failed_maps,
		"checks": checks.size(),
		"failed": failed,
	}
	FileAccess.open(output_dir.path_join("yr_expedition_pool_audit.json"), FileAccess.WRITE).store_string(JSON.stringify(summary, "  "))
	print("YR_EXP_AUDIT SUMMARY: maps=%d drawn=%d naval_ok=%d failed_maps=%d checks=%d failed=%d" % [
		ids.size(), ids.size() - missing_draw.size(), naval_ok_ids.size(), failed_maps.size(), checks.size(), failed
	])
	get_tree().quit(0 if failed == 0 else 1)
