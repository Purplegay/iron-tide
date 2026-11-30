extends "res://tests/base_recovery_regression.gd"

const Engagement := preload("res://scripts/units/ai_engagement.gd")
const STEP := 1.0 / 15.0

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		get_tree().quit(2)
		return
	await get_tree().process_frame
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		await exercise_post(mode)
	FileAccess.open(output_dir.path_join("area-guard.json"), FileAccess.WRITE).store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	print("YR_AREA_GUARD checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)

func exercise_post(mode: String) -> void:
	start(mode)
	if battle.fog != null:
		battle.fog.free()
		battle.fog = null
	for b in battle.buildings.duplicate():
		battle.buildings.erase(b)
		b.free()
	battle._refresh_pathing()
	var post := Vector2(1200, 1200)
	var guard: Unit = battle.spawn_unit("HTNK", "enemy", post)
	guard.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	guard.order_stop()
	guard.set_fire_stance("free")
	var radius := Engagement.area_guard_radius(guard, guard.attack_range)
	check(is_equal_approx(radius, minf(15.0 * Ra2Damage.PX_PER_CELL, 2.0 * guard.attack_range - Ra2Damage.PX_PER_CELL)), prefix + "tank uses reference radius")
	var dolphin: Unit = battle.spawn_unit("DLPH", "enemy", post + Vector2.DOWN * 400)
	check(is_equal_approx(Engagement.area_guard_radius(dolphin, 55.0), 7.0 * Ra2Damage.PX_PER_CELL), prefix + "retail dolphin GuardRange overrides shorter weapon")
	var target: Unit = battle.spawn_unit("MTNK", "ally", post + Vector2.RIGHT * (radius - 10.0))
	target.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	guard.special.campaign_area_guard = post
	check(Engagement.area_guard_active(guard), prefix + "campaign guard active")
	check(is_equal_approx(guard._target_refresh_interval(), 36.0 / BattleClock.RULE_TICKS_PER_SECOND), prefix + "retail scan interval")
	guard._refresh_target()
	check(guard.attack_target == target and not guard._weapon_target_valid(target), prefix + "acquires within post radius but outside weapon range")
	for tick in 180:
		await get_tree().physics_frame
		guard._physics_process(STEP)
		if fired(guard): break
	check(guard.position.distance_to(post) > 10.0 and fired(guard), prefix + "closes distance and fires", {"pos": guard.position, "target": target.position, "goal": guard._chase_goal})
	# From the displaced guard, the target can be within weapon range while outside the post.
	target.position = post + Vector2.RIGHT * (radius + 5.0)
	guard.position = target.position - Vector2.RIGHT * (guard.attack_range * 0.6)
	guard.attack_target = target
	check(guard._weapon_target_valid(target), prefix + "outside post is still physically in weapon range")
	guard.receive_hit(3, "shell", {}, target)
	guard._process_combat(STEP)
	check(guard.attack_target == null and guard._chase_goal == post, prefix + "drops outside target without waiting for scan, even after hit")
	guard._refresh_target()
	check(guard.attack_target == null, prefix + "cannot reacquire outside target")
	for tick in 180:
		await get_tree().physics_frame
		guard._physics_process(STEP)
		if guard.position.distance_to(post) <= Unit.ARRIVE_EPS: break
	check(guard.position.distance_to(post) <= Unit.ARRIVE_EPS, prefix + "returns to original post", guard.position)
	guard.order_target(target, false, false)
	guard._refresh_target()
	check(guard.attack_ordered and guard.attack_target == target and not Engagement.area_guard_active(guard), prefix + "explicit attack can cross post boundary")
	guard.order_guard()
	guard._refresh_target()
	check(guard.hold_position and guard.attack_target == null, prefix + "stand-ground order keeps existing behavior")
	await finish()

func fired(unit: Unit) -> bool:
	return battle.projectiles_root.get_children().any(func(p): return p is Projectile and p.shooter() == unit)
