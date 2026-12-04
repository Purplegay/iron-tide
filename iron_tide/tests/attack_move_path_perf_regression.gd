extends Node

var checks: Array = []
var failed := 0

func check(ok: bool, label: String, detail = null) -> void:
	checks.append({"name": label, "passed": ok, "details": str(detail) if detail != null else ""})
	if not ok:
		failed += 1
		print("FAIL: ", label, " ", detail)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_test_native_map_temp_blockers_and_epoch()
	_test_ally_pacing_quotas()
	await _test_ctrl_rmb_formation_corridor("yr_bayopigs")
	await _test_ctrl_rmb_formation_corridor("ra3_infinity_isle")
	var out_dir := OS.get_environment("IRON_TIDE_REPORT_DIR")
	if not out_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(out_dir)
		var f := FileAccess.open(out_dir.path_join("attack_move_path_perf.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
			f.close()
	print("ATTACK_MOVE_PATH_PERF checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)

func _test_native_map_temp_blockers_and_epoch() -> void:
	var nav := PathService.new()
	nav.configure(4000.0, 40.0)
	# 建立中段障碍墙留两处缺口，确保跨出 64×64 窗口走 _native_maps
	for y in range(nav.rows):
		if y != 12 and y != 85:
			nav.cost[y * nav.cols + 50] = -1.0
	nav.epoch += 1
	var from := Vector2(100.0, 1200.0)
	var to := Vector2(3800.0, 1200.0)
	var route := nav.find_path(from, to, false, 6000, false, [], false, true)
	check(route.size() >= 2 and route[-1].is_equal_approx(to) and nav.stats_map_paths >= 1, "long route uses cached native AStarGrid2D", {"size": route.size(), "map": nav.stats_map_paths})
	# 用临时障碍堵住近处缺口 y=12，验证绕行远处缺口 y=85 且调用后临时实心格被完整还原
	var gap_pos := Vector2(50.5 * nav.cell, 12.5 * nav.cell)
	var gap_cell := nav._cell_of(gap_pos)
	var detour := nav.find_path(from, to, false, 6000, false, [{"position": gap_pos, "radius": 44.0}], false, true)
	check(detour.size() >= 3 and detour[-1].is_equal_approx(to), "native map supports temporary blockers detour", detour.size())
	var solver: AStarGrid2D = nav._native_maps.get(0)
	check(solver != null and not solver.is_point_solid(gap_cell), "temporary blocker cells restored on native map solver")
	# 直接编辑 cost 封死全部通道并推进 epoch，确认 _native_maps_epoch 触发失效
	for y in range(nav.rows):
		nav.cost[y * nav.cols + 50] = -1.0
	nav.epoch += 1
	var blocked := nav.find_path(from, to, false, 6000, false, [], false, true)
	check(blocked.is_empty() or not blocked[-1].is_equal_approx(to), "direct grid edit with epoch bump invalidates cached native map")
	nav.free()

func _test_ally_pacing_quotas() -> void:
	var nav := PathService.new()
	nav.configure(1200.0, 40.0)
	for i in PathService.ROUTE_REFRESHES_PER_TICK:
		nav.take_route_refresh()
	check(not nav.take_route_refresh(), "AI route refresh quota exhausted")
	var ally_ok := 0
	for i in 10:
		if nav.take_ally_route_refresh(6):
			ally_ok += 1
	check(ally_ok == 6, "ally route refresh quota is independent of AI and caps per tick", ally_ok)
	nav.free()
	var pacing = preload("res://scripts/world/battle_frame_pacing.gd").new()
	var stuck_ok := 0
	for i in 10:
		if pacing.allow_ally_stuck_retry(4):
			stuck_ok += 1
	check(stuck_ok == 4, "ally stuck retry pacing caps per tick", stuck_ok)
	pacing.free()

func _test_ctrl_rmb_formation_corridor(map_layout: String) -> void:
	seed(20261204)
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_layout": map_layout, "starting_funds": 12000, "enemy_base": "allied", "fog_of_war": false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	var world: Battle = screen.battle
	await get_tree().process_frame
	await get_tree().process_frame
	world.paused = false
	if world.skirmish_ai != null:
		world.skirmish_ai.set_process(false)
		world.skirmish_ai.set_physics_process(false)
	var ps: PathService = world.path_service
	var ally_hq := Vector2(world.map_size * 0.25, world.map_size * 0.25)
	var enemy_hq := Vector2(world.map_size * 0.75, world.map_size * 0.75)
	for b in world.buildings:
		if is_instance_valid(b) and b.is_hq:
			if b.side == "ally": ally_hq = b.global_position
			elif b.side != "ally": enemy_hq = b.global_position
	var start_base: Vector2 = ps.nearest_reachable(ally_hq + (enemy_hq - ally_hq).normalized() * 200.0, ally_hq, false, 20)
	var army: Array = []
	for i in 48:
		var pos := start_base + Vector2((i % 8) * 34.0 - 120.0, int(i / 8) * 34.0 - 90.0)
		pos = ps.nearest_reachable(pos, start_base, false, 15)
		var u = world.spawn_unit("MTNK" if i < 32 else "E1", "ally", pos)
		army.append(u)
	await get_tree().physics_frame
	world.clear_selection()
	for u in army:
		world.select_unit(u, true)
	ps._routes_by_goal.clear()
	ps.stats_paths = 0
	ps.stats_route_reuse = 0
	ps.stats_path_fail = 0
	var t0 := Time.get_ticks_usec()
	world._issue_order(enemy_hq, false, true)
	var elapsed_ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(ps.stats_route_reuse >= 24, map_layout + " Ctrl+RMB formation shares corridors", {"reuse": ps.stats_route_reuse, "paths": ps.stats_paths, "ms": elapsed_ms})
	check(ps.stats_paths < army.size(), map_layout + " Ctrl+RMB skips per-unit full A*", {"paths": ps.stats_paths, "units": army.size()})
	var all_attack_move := true
	var all_segments_walkable := true
	var bad_detail := ""
	var grid: PackedFloat32Array = ps._movement_grid(false, false, false)
	for u in army:
		if not u.has_move_order or not u.attack_move:
			all_attack_move = false
			bad_detail = "missing attack_move on " + str(u.unit_id)
			break
		if u._path_pts.size() < 2:
			all_segments_walkable = false
			bad_detail = "empty path on " + str(u.unit_id)
			break
		for idx in range(1, u._path_pts.size()):
			if not ps.line_walkable(u._path_pts[idx - 1], u._path_pts[idx], grid, true):
				all_segments_walkable = false
				bad_detail = "unwalkable segment %s -> %s" % [u._path_pts[idx - 1], u._path_pts[idx]]
				break
		if not all_segments_walkable:
			break
	check(all_attack_move, map_layout + " all selected units enter attack_move state", bad_detail)
	check(all_segments_walkable, map_layout + " every shared/native corridor segment passes slope-aware line_walkable", bad_detail)
	print("  [", map_layout, "] 48u Ctrl+RMB: %.2f ms  paths=%d  reuse=%d" % [elapsed_ms, ps.stats_paths, ps.stats_route_reuse])
	screen.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
