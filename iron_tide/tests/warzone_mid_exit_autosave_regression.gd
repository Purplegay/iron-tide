extends Node
## 无头回归测试：单机 SLG 中途退出自动保存（含小世界定时静默保存、直接关窗 NOTIFICATION_WM_CLOSE_REQUEST、_exit_tree 与 .bak 兜底恢复）

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const WorldState = preload("res://scripts/warzone/grand_world_state.gd")
const WarzoneScene = preload("res://scenes/warzone.tscn")

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		push_error("[FAIL] %s" % msg)
		print("[FAIL] %s" % msg)

func _ready() -> void:
	call_deferred("_run")

func _count_building_id(arr: Array, bid: String) -> int:
	var n := 0
	for row in arr:
		if row is Dictionary and str(row.get("id", "")) == bid:
			n += 1
	return n

func _count_unit_id(arr: Array, uid: String) -> int:
	var n := 0
	for row in arr:
		if row is Dictionary and str(row.get("id", "")) == uid:
			n += 1
	return n

func _run() -> void:
	print("=== 开始 warzone_mid_exit_autosave_regression ===")
	WorldState.disable_autosave = false
	WorldState.delete_save()

	# 1) 启动新 SLG 战役并确认立即写入主存档
	var host := WarzoneScene.instantiate()
	add_child(host)
	await get_tree().process_frame
	await host.wait_until_ready()

	var start_btn: Button = host.find_child("GrandStartBtn", true, false)
	_check(start_btn != null, "开局按钮存在")
	if start_btn == null:
		get_tree().quit(1)
		return
	start_btn.pressed.emit()
	await get_tree().process_frame
	await host.wait_until_ready()
	_check(FileAccess.file_exists(WorldState.SAVE_FILE), "开局后立即落盘 warzone_grand_world.itgw 主存档")

	# 2) 进入霜港战区 s_0_4，在战区内真实新增建筑/单位并修改资金
	var home_sid := WorldGrid.home_sector_id()
	host.enter_sector(home_sid)
	for _i in 8:
		await get_tree().process_frame
	_check(host._in_sector and host._active_sector_id == home_sid, "成功进入首发战区 %s" % home_sid)

	var b = host._active_battle_node.battle
	var rt = host._active_battle_node.grand_sector_runtime
	var anchor: Vector2 = rt._primary_origin("ally")
	var base_wf_before := 0
	for bld in b.buildings:
		if is_instance_valid(bld) and bld.hp > 0.0 and str(bld.side) == "ally" and str(bld.building_id) == "GAWEAP":
			base_wf_before += 1
	var base_sref_before := 0
	for u in b.units:
		if is_instance_valid(u) and u.hp > 0.0 and str(u.side) == "ally" and str(u.unit_id) == "SREF":
			base_sref_before += 1

	var placed_wf = rt._place_exact_or_near("GAWEAP", "ally", anchor + Vector2(180.0, 90.0))
	var spawned_sref = b.spawn_unit("SREF", "ally", rt._find_land_pos(anchor + Vector2(210.0, -70.0)))
	b.funds = 4321.0
	await get_tree().process_frame
	_check(is_instance_valid(placed_wf) and is_instance_valid(spawned_sref), "战区内真实建造盟军战车工厂 GAWEAP 与光棱坦克 SREF")

	# 3) 验证战区内定时静默自动保存（不增加 battle_count，立即落盘新建建筑/单位/资金）
	var bc_before := int(host.state.sectors[home_sid].get("battle_count", 0))
	var live_ok: bool = host._autosave_active_sector_live()
	var disk_live := WorldState.load_state()
	var live_sec: Dictionary = disk_live.get("sectors", {}).get(home_sid, {})
	_check(live_ok and not disk_live.is_empty(), "战区内定时静默自动保存成功写入磁盘")
	_check(
		int(live_sec.get("battle_count", -1)) == bc_before and int(disk_live.get("funds", 0)) == 4321,
		"战区内定时静默保存同步最新资金(4321)且不误增 battle_count(%d)" % bc_before
	)
	_check(
		_count_building_id(live_sec.get("ally_buildings", []), "GAWEAP") == base_wf_before + 1
		and _count_unit_id(live_sec.get("ally_units", []), "SREF") == base_sref_before + 1,
		"战区内定时静默保存完整记录新增 GAWEAP 与光棱坦克 SREF"
	)

	# 4) 继续修改战局（再新增 1 辆光棱坦克 + 改资金 5678），不按 M 退回大世界，直接模拟关闭窗口（WM_CLOSE_REQUEST + 场景销毁 _exit_tree）
	var spawned_sref2 = b.spawn_unit("SREF", "ally", rt._find_land_pos(anchor + Vector2(240.0, -30.0)))
	b.funds = 5678.0
	await get_tree().process_frame
	_check(is_instance_valid(spawned_sref2), "中途退出前再新增第 2 辆光棱坦克 SREF 并修改资金为 5678")

	host.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	host.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	var disk_after := WorldState.load_state()
	var sec_after: Dictionary = disk_after.get("sectors", {}).get(home_sid, {})
	_check(
		not disk_after.is_empty() and int(disk_after.get("funds", 0)) == 5678,
		"小世界直接关窗触发自动保存：最新资金 5678 完整落盘"
	)
	_check(
		int(sec_after.get("battle_count", -1)) == bc_before + 1,
		"WM_CLOSE_REQUEST + _exit_tree 幂等防重：battle_count 精准递增 1 次（%d -> %d）" % [bc_before, int(sec_after.get("battle_count", -1))]
	)
	_check(
		str(disk_after.get("last_sector_id", "")) == home_sid
		and _count_building_id(sec_after.get("ally_buildings", []), "GAWEAP") == base_wf_before + 1
		and _count_unit_id(sec_after.get("ally_units", []), "SREF") == base_sref_before + 2,
		"小世界直接关窗自动保存完整留存全部新增建筑(GAWEAP)与 2 辆新增 SREF 及上次所在战区"
	)

	# 5) 模拟重开游戏重新进入 SLG，校验自动续档并进入战区还原全部进度
	var host2 := WarzoneScene.instantiate()
	add_child(host2)
	await get_tree().process_frame
	await host2.wait_until_ready()
	_check(
		not host2.state.is_empty() and int(host2.state.get("funds", 0)) == 5678 and host2.selected_sector_id == home_sid,
		"重启进入 SLG 自动续档成功，资金=5678 且自动聚焦上次战区 %s" % home_sid
	)

	host2.enter_sector(home_sid)
	for _i in 8:
		await get_tree().process_frame
	var b2 = host2._active_battle_node.battle
	var wf_restored := 0
	for bld2 in b2.buildings:
		if is_instance_valid(bld2) and bld2.hp > 0.0 and str(bld2.side) == "ally" and str(bld2.building_id) == "GAWEAP":
			wf_restored += 1
	var sref_restored := 0
	for u2 in b2.units:
		if is_instance_valid(u2) and u2.hp > 0.0 and str(u2.side) == "ally" and str(u2.unit_id) == "SREF":
			sref_restored += 1
	_check(
		wf_restored == base_wf_before + 1 and sref_restored == base_sref_before + 2 and int(round(b2.funds)) == 5678,
		"重启续档再进战区 100%% 还原中途退出前的建筑(GAWEAP=%d)、单位(SREF=%d)与资金(%d)" % [wf_restored, sref_restored, int(round(b2.funds))]
	)

	host2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 6) 验证主档缺失时自动从 .bak 兜底恢复
	_check(FileAccess.file_exists(WorldState.SAVE_FILE + ".bak"), "存在 .bak 备份存档")
	DirAccess.remove_absolute(WorldState.SAVE_FILE)
	var recovered := WorldState.load_state()
	_check(not recovered.is_empty() and int(recovered.get("funds", 0)) == 5678, "主档缺失时自动从 .bak 备份存档无损恢复")

	WorldState.delete_save()
	print("=== warzone_mid_exit_autosave_regression 结束：PASS=%d FAIL=%d ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
