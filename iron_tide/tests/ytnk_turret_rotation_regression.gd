extends Node

const HollywoodTurrets = preload("res://scripts/units/hollywood_turret_pose.gd")
const Garrison = preload("res://scripts/units/civilian_orders.gd")
const Snapshot = preload("res://scripts/save/battle_snapshot.gd")

var failures := 0
var passed := 0

func verify(ok: bool, label: String, detail = "") -> void:
	if ok:
		passed += 1
		print("YTNK_TURRET PASS ", label)
	else:
		failures += 1
		print("YTNK_TURRET FAIL ", label, " ", str(detail))

func _ready() -> void:
	await get_tree().process_frame
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		await _run_mode(mode)
	print("YTNK_TURRET SUMMARY passed=", passed, " failures=", failures)
	get_tree().quit(1 if failures > 0 else 0)

func _run_mode(mode: String) -> void:
	var tag := "[%s] " % mode
	BattleRequest.configure_skirmish(mode, {
		"country": "尤里",
		"enemy_country": "美国",
		"map_layout": "coast",
		"map_size": 3200,
		"starting_funds": 50000,
		"opening": "prebuilt",
		"fog_of_war": false
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	var w = screen.battle

	var origin := Vector2(1400, 1400)
	var ytnk = w.spawn_unit("YTNK", "ally", origin)
	ytnk.set_fire_stance("defend")
	ytnk.selected = false
	verify(ytnk._has_turret and not ytnk._weapon_uses_hull() and ytnk.turn_rate_rad() > 0.0,
		tag + "盖特坦克具备独立炮塔与正转速", [ytnk._has_turret, ytnk._weapon_uses_hull(), ytnk.turn_rate_rad()])
	verify(int(ytnk._ra2_tur.get("facings", 0)) == 32 and int(ytnk._ra2_tur.get("poses", 0)) == 2
		and ytnk._ra2_tur.get("detail_tex") != null and float(ytnk._ra2_tur.get("detail_scale", 1.0)) == 2.0,
		tag + "盖特坦克炮塔图集具备 32 朝向 × 2 姿态及双倍细节贴图")

	# 1. 遍历 32 朝向 × 2 炮管姿态，确认帧号、源矩形与炮口均随炮塔旋转
	var frames_pose0 := {}
	var frames_pose1 := {}
	var rects_all := {}
	for i in 32:
		var ang := float(i) * TAU / 32.0
		ytnk.turret_angle = ang
		ytnk.special.erase("barrel_phase")
		var f0 := HollywoodTurrets.frame(ytnk)
		frames_pose0[f0] = true
		rects_all[RA2Art.src_rect(ytnk._ra2_tur, f0)] = true
		ytnk.special["barrel_phase"] = 1.0
		var f1 := HollywoodTurrets.frame(ytnk)
		frames_pose1[f1] = true
		rects_all[RA2Art.src_rect(ytnk._ra2_tur, f1)] = true
		verify(f0 >= 0 and f0 < 32 and f1 == f0 + 32, tag + "朝向索引与双姿态映射 %d" % i, [f0, f1])
	verify(frames_pose0.size() == 32 and frames_pose1.size() == 32 and rects_all.size() == 64,
		tag + "盖特坦克覆盖全部 32 朝向 × 2 姿态（64 个独立帧矩形）", [frames_pose0.size(), frames_pose1.size(), rects_all.size()])
	ytnk.special.erase("barrel_phase")

	ytnk.hull_angle = 0.0
	ytnk.turret_angle = 0.0
	var muzzle_e: Vector2 = ytnk._weapon_muzzle()
	ytnk.turret_angle = PI
	var muzzle_w: Vector2 = ytnk._weapon_muzzle()
	verify(muzzle_e.distance_to(muzzle_w) > 20.0, tag + "盖特坦克炮口随炮塔朝向移动", muzzle_e.distance_to(muzzle_w))

	# 2. 真实物理步进：车体朝东不动，未对准西侧目标前不开火（反例），转正后开火并起转双管（正例）
	var target = w.spawn_unit("MTNK", "enemy", origin + Vector2(-200, 0))
	target.set_fire_stance("none")
	target.order_stop(false)
	ytnk.hull_angle = 0.0
	ytnk.turret_angle = 0.0
	ytnk._hull_prev = 0.0
	ytnk._turret_prev = 0.0
	ytnk._cd_timer = 0.0
	ytnk.special.erase("gatling_charge")
	ytnk.special.erase("barrel_phase")
	var start_frame := HollywoodTurrets.frame(ytnk)
	var hp_before: float = target.hp
	ytnk.order_target(target, false, false)

	var dt := 1.0 / 15.0
	ytnk._physics_process(dt)
	verify(absf(angle_difference(0.0, ytnk.turret_angle)) > 0.05 and is_equal_approx(ytnk.hull_angle, 0.0),
		tag + "首步仅炮塔朝目标旋转，车体保持原朝向", [ytnk.hull_angle, ytnk.turret_angle])
	verify(target.hp == hp_before, tag + "反例：炮塔尚未转正时不提前开火", [target.hp, hp_before])

	var saw_pose1 := false
	var saw_distinct_frames := {start_frame: true}
	var fired := false
	for _step in 60:
		ytnk._physics_process(dt)
		var f := HollywoodTurrets.frame(ytnk)
		saw_distinct_frames[f] = true
		if f >= 32:
			saw_pose1 = true
		if target.hp < hp_before:
			fired = true
		if fired and saw_pose1:
			break
	var final_frame := HollywoodTurrets.frame(ytnk)
	verify(fired and target.hp < hp_before, tag + "正例：炮塔转正后成功开火命中", [target.hp, hp_before])
	verify(is_equal_approx(ytnk.hull_angle, 0.0) and absf(angle_difference(ytnk.turret_angle, PI)) <= deg_to_rad(3.0),
		tag + "开火时车体保持朝东，炮塔对准西侧目标", [ytnk.hull_angle, ytnk.turret_angle])
	verify(saw_distinct_frames.size() >= 6 and (final_frame % 32) != (start_frame % 32),
		tag + "炮塔旋转过程历经多个朝向帧且终帧不同于初帧", [saw_distinct_frames.size(), start_frame, final_frame])
	verify(saw_pose1, tag + "持续射击蓄能后切换至第二炮管旋转姿态（帧 >= 32）", final_frame)

	# 3. 狂风坦克 LTNK 32 朝向炮塔帧与炮口同步
	var ltnk = w.spawn_unit("LTNK", "ally", origin + Vector2(0, 140))
	var ltnk_frames := {}
	for i in 32:
		ltnk.turret_angle = float(i) * TAU / 32.0
		ltnk_frames[HollywoodTurrets.frame(ltnk)] = true
	ltnk.hull_angle = 0.0
	ltnk.turret_angle = 0.0
	var l_e: Vector2 = ltnk._weapon_muzzle()
	ltnk.turret_angle = PI
	var l_w: Vector2 = ltnk._weapon_muzzle()
	verify(ltnk_frames.size() == 32 and l_e.distance_to(l_w) > 20.0,
		tag + "狂风坦克炮塔帧覆盖 32 朝向且炮口随朝向旋转", [ltnk_frames.size(), l_e.distance_to(l_w)])

	# 4. 坦克碉堡 NATBNK 内驻守盖特坦克转动炮塔
	var bunker = w._place_building("NATBNK", "ally", origin + Vector2(0, -180), true)
	if bunker != null:
		bunker._process(10.0)
		var g_bunk = w.spawn_unit("YTNK", "ally", bunker.position)
		Garrison.enter(g_bunk, bunker)
		g_bunk.turret_angle = 0.0
		var bf0 := HollywoodTurrets.frame(g_bunk)
		var bm0: Vector2 = g_bunk._weapon_muzzle()
		var north_foe = w.spawn_unit("MTNK", "enemy", bunker.position + Vector2(0, -160))
		north_foe.set_fire_stance("none")
		for _t in 30:
			if HollywoodTurrets.aim_in_bunker(g_bunk, north_foe, dt):
				break
		var bf1 := HollywoodTurrets.frame(g_bunk)
		var bm1: Vector2 = g_bunk._weapon_muzzle()
		verify(bf1 != bf0 and bm0.distance_to(bm1) > 10.0,
			tag + "坦克碉堡内盖特坦克瞄准时炮塔帧与炮口随朝向转动", [bf0, bf1, bm0.distance_to(bm1)])

	# 5. 快照保存与恢复保持炮塔朝向与帧号
	if mode == MatchRules.RA2:
		var saved_angle: float = ytnk.turret_angle
		var saved_frame: int = HollywoodTurrets.frame(ytnk)
		var y_pos: Vector2 = ytnk.position
		var codec := Snapshot.new()
		var snap := codec.capture(w)
		codec.restore(w, snap)
		var restored_list: Array = w.units.filter(func(u): return u.unit_id == "YTNK" and u.embarked_in == null and u.position.distance_to(y_pos) < 1.0)
		verify(restored_list.size() == 1 and is_equal_approx(restored_list[0].turret_angle, saved_angle)
			and HollywoodTurrets.frame(restored_list[0]) == saved_frame,
			tag + "存读档后盖特坦克保留炮塔朝向与炮塔帧号", [restored_list.size(), saved_frame])

	screen.queue_free()
	await get_tree().process_frame
