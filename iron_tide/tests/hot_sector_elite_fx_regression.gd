extends Node

const CannonFx = preload("res://scripts/core/elite_cannon_fx.gd")
const ExpansionRules = preload("res://scripts/units/expansion_rules.gd")

var checks: Array = []
var failed := 0

func check(ok: bool, label: String, details = null) -> void:
	checks.append({"name": label, "passed": ok, "details": details})
	if not ok:
		failed += 1
		print("FAIL ", label, " ", details)

func _suspend_screen(scr: Node) -> void:
	scr.visible = false
	scr.process_mode = Node.PROCESS_MODE_DISABLED

func _resume_screen(scr: Node) -> void:
	scr.process_mode = Node.PROCESS_MODE_INHERIT
	scr.visible = true

func _ready() -> void:
	var output_dir := OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await get_tree().process_frame

	var sector_host := Control.new()
	sector_host.name = "MockSectorHost"
	add_child(sector_host)

	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_size": 3200, "starting_funds": 8000, "fog_of_war": false})
	var scene := load("res://scenes/battle.tscn") as PackedScene
	var sec1 = scene.instantiate()
	sector_host.add_child(sec1)
	await get_tree().process_frame
	_suspend_screen(sec1)

	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_size": 3200, "starting_funds": 8000, "fog_of_war": false})
	var sec2 = scene.instantiate()
	sector_host.add_child(sec2)
	await get_tree().process_frame
	await get_tree().process_frame

	var b1: Battle = sec1.battle
	var b2: Battle = sec2.battle

	check(Effects._host() == b2.effects_root, "Effects._host selects active sector 2 over suspended sector 1")
	check(Effects.active_group_node(get_tree(), &"projectiles_root") == b2.projectiles_root, "active_group_node selects active sector 2 projectiles_root")

	# Pause resilience: paused active sector 2 must still win over disabled sector 1.
	get_tree().paused = true
	check(Effects._host() == b2.effects_root, "Effects._host still selects active sector 2 while paused")
	get_tree().paused = false

	# Spawn North hero (MTNK 3-star) + enemy HARV in sector 2.
	var target: Unit = b2.spawn_unit("HARV", "enemy", Vector2(1420, 1200))
	target.hp = 10000.0
	target.order_stop()

	var mtnk: Unit = b2.spawn_unit("MTNK", "ally", Vector2(1200, 1200))
	mtnk.order_stop()
	MetaProgress.academy.get_or_add("hero_skin", {})["MTNK"] = true
	MetaProgress.Academy.promote(MetaProgress, b2, "MTNK", mtnk, null, true)
	check(mtnk.veteran_level == 2 and str(mtnk._active_weapon().get("ra2_weapon_id", "")) == "105mmE", "North hero uses elite 105mmE")

	mtnk.attack_target = target
	mtnk.hull_angle = 0.0
	mtnk.turret_angle = 0.0
	mtnk.aim_dir = Vector2.RIGHT

	var b1_fx_before := b1.effects_root.get_child_count()
	var b2_fx_before := b2.effects_root.get_children().duplicate()
	var b2_proj_before := b2.projectiles_root.get_children().duplicate()

	check(mtnk._try_fire_ready(), "North hero fires in sector 2")
	var new_projs: Array = b2.projectiles_root.get_children().filter(func(n): return n is Projectile and not b2_proj_before.has(n))
	check(new_projs.size() >= 1, "Active sector 2 spawns 105mmE projectile", new_projs.size())
	await get_tree().process_frame

	check(b1.effects_root.get_child_count() == b1_fx_before, "Suspended sector 1 receives zero leaked muzzle FX", b1.effects_root.get_child_count() - b1_fx_before)
	var new_fx: Array = b2.effects_root.get_children().filter(func(n): return not b2_fx_before.has(n))
	var vt_muzzle_tex: Texture2D = RA2Art.fx("VTMUZZLE").tex
	var vt_explod_tex: Texture2D = RA2Art.fx("VTEXPLOD").tex
	check(new_fx.any(func(n): return n is CannonFx and n.visible), "Active sector 2 spawns visible EliteCannonFx")
	check(new_fx.any(func(n): return n is Ra2Fx and n.anim.tex == vt_muzzle_tex and n.visible), "Active sector 2 spawns visible VTMUZZLE")
	check(new_fx.any(func(n): return n is Effects.Flash and n.visible), "Active sector 2 spawns visible TankHeroSkin flash")

	if new_projs.size() >= 1 and is_instance_valid(new_projs[0]):
		var b1_imp_before := b1.effects_root.get_child_count()
		var b2_imp_before := b2.effects_root.get_children().duplicate()
		new_projs[0]._explode()
		await get_tree().process_frame
		check(b1.effects_root.get_child_count() == b1_imp_before, "Suspended sector 1 receives zero leaked impact FX", b1.effects_root.get_child_count() - b1_imp_before)
		var imp_fx: Array = b2.effects_root.get_children().filter(func(n): return not b2_imp_before.has(n))
		check(imp_fx.any(func(n): return n is Ra2Fx and n.anim.tex == vt_explod_tex and n.visible), "Active sector 2 spawns visible VTEXPLOD impact")

	# Twin summon also spawns VTMUZZLE into active sector 2.
	var twin: Unit = ExpansionRules.summon(mtnk, "MTNK", mtnk.position + Vector2(65, 0), "twin", 15.0, 0.5, 0.5)
	check(twin != null, "Twin summoned in sector 2")
	if twin != null:
		twin.attack_target = target
		twin.hull_angle = 0.0
		twin.turret_angle = 0.0
		twin.aim_dir = Vector2.RIGHT
		var b1_twin_before := b1.effects_root.get_child_count()
		var b2_twin_before := b2.effects_root.get_children().duplicate()
		check(twin._try_fire_ready(), "Twin fires in sector 2")
		await get_tree().process_frame
		check(b1.effects_root.get_child_count() == b1_twin_before, "Suspended sector 1 receives zero leaked twin FX")
		var twin_fx: Array = b2.effects_root.get_children().filter(func(n): return not b2_twin_before.has(n))
		check(twin_fx.any(func(n): return n is Ra2Fx and n.anim.tex == vt_muzzle_tex and n.visible), "Active sector 2 spawns visible twin VTMUZZLE")

	# Building fire in sector 2 must spawn projectiles/FX into b2, never into suspended b1.
	b2._place_building("GAPOWR", "ally", Vector2(1080, 1280), true, false)
	b2._place_building("GAPOWR", "ally", Vector2(1080, 1380), true, false)
	b2._update_power()
	var turret: Building = b2._place_building("GTGCAN", "ally", Vector2(1180, 1320), true, false)
	check(turret != null, "Grand Cannon placed in sector 2")
	if turret != null:
		b2._update_power()
		turret._buildup_play = -1.0
		turret.attack_target = target
		turret._turret_art.angle = (target.global_position - turret.global_position).angle()
		var b1_bproj_before := b1.projectiles_root.get_child_count()
		var b2_bproj_before := b2.projectiles_root.get_child_count()
		var b2_bfx_before := b2.effects_root.get_child_count()
		var b1_bfx_before := b1.effects_root.get_child_count()
		turret._cd = 0.0
		check(turret._fire(), "Defense building fires in sector 2", [turret.is_operational(), turret._valid_weapon_target(target)])
		var b2_bproj_after := b2.projectiles_root.get_child_count()
		await get_tree().process_frame
		check(b1.projectiles_root.get_child_count() == b1_bproj_before and b1.effects_root.get_child_count() == b1_bfx_before, "Suspended sector 1 receives zero leaked building shots/FX")
		check(b2_bproj_after > b2_bproj_before and b2.effects_root.get_child_count() > b2_bfx_before, "Active sector 2 receives building projectile and muzzle FX", [b2_bproj_after - b2_bproj_before, b2.effects_root.get_child_count() - b2_bfx_before])

	# Switch active sector back to sector 1.
	_suspend_screen(sec2)
	_resume_screen(sec1)
	check(Effects._host() == b1.effects_root, "Switching back to sector 1 restores sector 1 effects_root")
	check(Effects.active_group_node(get_tree(), &"projectiles_root") == b1.projectiles_root, "Switching back to sector 1 restores sector 1 projectiles_root")

	var f := FileAccess.open(output_dir.path_join("result.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "failed": failed}, "  "))
	print("HOT_SECTOR_ELITE_FX checks=", checks.size(), " failed=", failed)
	get_tree().quit(0 if failed == 0 else 1)
