extends Node

var _passed := 0
var _failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== 开始验证 FPS 起义迫击炮摩托燃烧瓶全链路回归 ===")

	# 1. 原版 SUMOLOTOV 3D 模型与玻璃高光材质
	var m := ChroniclesFxPool._load_molotov_model()
	var mesh: ArrayMesh = m.get("mesh") as ArrayMesh
	var mat: StandardMaterial3D = m.get("mat") as StandardMaterial3D
	var v_cnt := 0
	var i_cnt := 0
	if mesh != null and mesh.get_surface_count() > 0:
		var arrs := mesh.surface_get_arrays(0)
		v_cnt = (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		i_cnt = (arrs[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	check(
		mesh != null and v_cnt == 54 and i_cnt == 180
		and mat != null and mat.albedo_texture != null
		and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and mat.roughness <= 0.25 and mat.metallic_specular >= 0.8,
		"原版 SUMOLOTOV 3D 酒瓶网格（54 顶点 / 60 三角形）与不透明高光玻璃材质加载正常"
	)

	# 2. 原版 4 张火焰/爆炸序列帧贴图
	var t_scroll := ChroniclesFxPool._load_molotov_fx_tex(ChroniclesFxPool.MOLOTOV_FX_FIRE_SCROLL)
	var t_fire01 := ChroniclesFxPool._load_molotov_fx_tex(ChroniclesFxPool.MOLOTOV_FX_FIRE01)
	var t_fire02 := ChroniclesFxPool._load_molotov_fx_tex(ChroniclesFxPool.MOLOTOV_FX_FIRE02)
	var t_embers := ChroniclesFxPool._load_molotov_fx_tex(ChroniclesFxPool.MOLOTOV_FX_EMBERS)
	check(
		t_scroll != null and t_scroll.get_size() == Vector2(256, 256)
		and t_fire01 != null and t_fire01.get_size() == Vector2(512, 512)
		and t_fire02 != null and t_fire02.get_size() == Vector2(512, 512)
		and t_embers != null and t_embers.get_size() == Vector2(128, 128),
		"原版起义燃烧瓶 4 张火焰序列帧贴图（FXFireScroll/FXFire01/FXFire02/FXEmbersLight）尺寸完整"
	)

	# 3. 原版 HUD 按钮图标
	var icon := ChroniclesTpsHud._get_molotov_icon()
	check(icon != null and icon.get_size() == Vector2(82, 82), "原版起义燃烧瓶技能图标 SUA_Conscript_Molotov.png (82x82) 加载正常")

	# 4. 原版音频清单与 WAV 流
	var bank := ChroniclesFxPool._load_molotov_audio()
	check(
		(bank.get("throw", []) as Array).size() == 11
		and (bank.get("explosion", []) as Array).size() == 5,
		"原版起义燃烧瓶音效加载完整（11 条投掷 WAV + 5 条爆燃 WAV）"
	)

	# 5. 克制倍率矩阵校验
	var r_str := ChroniclesCombatRules.resolve_damage(210.0, "HE", "steel", false, {"anti_structure": true})
	var r_inf := ChroniclesCombatRules.resolve_damage(210.0, "HE", "none", false, {"anti_structure": true})
	var r_lgt := ChroniclesCombatRules.resolve_damage(210.0, "HE", "light", false, {"anti_structure": true})
	var r_hvy := ChroniclesCombatRules.resolve_damage(210.0, "HE", "heavy", false, {"anti_structure": true})
	check(
		is_equal_approx(float(r_str.mult), 1.60)
		and is_equal_approx(float(r_inf.mult), 1.25)
		and is_equal_approx(float(r_lgt.mult), 1.05)
		and is_equal_approx(float(r_hvy.mult), 0.95),
		"燃烧瓶护甲×弹头克制倍率精确生效（建筑×1.60 / 步兵×1.25 / 轻甲×1.05 / 重甲×0.95）"
	)

	# 6. 独立 FxPool 起伏山坡（y=2.5m）投掷、翻滚、拖尾、撞坡即碎即燃与残火生命周期校验
	var pool := ChroniclesFxPool.new()
	add_child(pool)
	pool.ground_height_fn = func(_x: float, _z: float) -> float: return 2.5

	var exploded_positions: Array = []
	var burn_ticks: Array = []
	pool.grenade_exploded.connect(func(p: Vector3, rad: float, dmg: float): exploded_positions.append({"pos": p, "rad": rad, "dmg": dmg}))
	pool.molotov_burn_tick.connect(func(p: Vector3, rad: float, dmg: float): burn_ticks.append({"pos": p, "rad": rad, "dmg": dmg}))

	var throw_sfx_ok := pool.play_molotov_throw_sfx()
	pool.spawn_grenade(Vector3(0.0, 4.2, 0.0), Vector3(0.0, 4.5, -14.0), 210.0, 6.5)
	var b_mesh := pool.find_child("SUMolotovMesh", true, false) as MeshInstance3D
	var b_flame := pool.find_child("BottleNeckFlame", true, false) as MeshInstance3D
	var b_light := pool.find_child("BottleFlameLight", true, false) as OmniLight3D
	var b_spin := pool.find_child("BottleSpin", true, false) as Node3D
	check(
		throw_sfx_ok and b_mesh != null and b_flame != null and b_light != null and b_spin != null,
		"掷出后正确生成 SUMolotovMesh、瓶口火焰 BottleNeckFlame、动态火光与原版投掷音效"
	)

	var rot_before := b_spin.basis
	for _i in 3:
		pool.step_fx(0.05, Vector3.ZERO, Vector3.ZERO, false, [])
	check(
		is_instance_valid(b_spin) and not b_spin.basis.is_equal_approx(rot_before) and pool._grid_sprites.size() >= 1,
		"燃烧瓶空中高速翻滚并沿瓶口生成原版 FXFireScroll 火焰拖尾"
	)

	# 持续步进直至撞击 y=2.5m 高地斜坡碎瓶爆燃
	for _i in 24:
		pool.step_fx(0.05, Vector3.ZERO, Vector3.ZERO, false, [])
		if not exploded_positions.is_empty():
			break
	check(
		exploded_positions.size() == 1
		and absf((exploded_positions[0].pos as Vector3).y - 2.58) <= 0.20
		and pool._grenades.is_empty(),
		"燃烧瓶命中 2.5m 起伏高地即刻碎瓶爆燃（贴合真实地表不钻地、不反复弹跳）"
	)
	check(
		int(pool.fx_spawn_counts.get("molotov_explosion", 0)) == 1
		and int(pool.fx_spawn_counts.get("explosion_large", 0)) == 1
		and int(pool.fx_spawn_counts.get("molotov_explosion_sfx", 0)) == 1
		and pool._grid_sprites.size() >= 15
		and pool._fire_zones.size() == 1,
		"碎瓶爆燃完整触发 FX_Soviet_MolCocktailBIGHit 四层原版火焰（>=15 网格焰团）、原版爆燃音效与地面燃烧残火池"
	)

	# 推进 4.0s 校验地面残火多次灼烧 Tick 与到期自动清理
	for _i in 80:
		pool.step_fx(0.05, Vector3.ZERO, Vector3.ZERO, false, [])
	check(burn_ticks.size() >= 6, "地面残火池持续 3.5 秒期间稳定触发多次持续灼烧判定（实测 %d 次）" % burn_ticks.size())
	check(pool._fire_zones.is_empty(), "地面残火池到期后自动释放所有火焰与火光节点（零泄漏）")
	pool.clear_all()
	pool.queue_free()

	# 7. 真实关卡按 [G] 键触发端到端验证（含兵营瞬爆破城 + 残火继续灼烧）
	ChroniclesProgress.active_hero_id = "E2"
	ChroniclesProgress.active_chapter_id = "furnace_ch1_hearth_echo"
	ChroniclesProgress.active_difficulty_id = "standard"
	var stage := ChroniclesTpsStage.new()
	add_child(stage)
	stage.start_radio_defense()
	stage.player.grenade_cooldown = 0.0
	var g_ev := InputEventKey.new()
	g_ev.keycode = KEY_G
	g_ev.pressed = true
	stage._unhandled_input(g_ev)
	check(
		stage.player.grenade_count >= 1
		and stage.player.grenade_cooldown > 0.0
		and int(stage.fx_pool.fx_spawn_counts.get("molotov", 0)) >= 1
		and int(stage.fx_pool.fx_spawn_counts.get("molotov_throw_sfx", 0)) >= 1,
		"实机关卡按 [G] 键完整触发起义燃烧瓶投掷、冷却计数、3D 燃烧瓶生成与原版投掷音效"
	)

	var barracks: ChroniclesEnemyStructure = null
	for st_raw in stage.enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active and st.kind == "ENEMY_BARRACKS":
			barracks = st
			break
	if barracks != null:
		var hp0 := barracks.hp
		stage.fx_pool.spawn_grenade(barracks.global_position + Vector3(0.0, 0.8, 0.5), Vector3.ZERO, 210.0, 6.5)
		for _i in 10:
			stage.step_simulation(0.05)
		var hp_after_blast := barracks.hp
		for _i in 30:
			stage.step_simulation(0.05)
		var hp_after_burn := barracks.hp
		check(
			hp_after_blast <= hp0 - 300.0 and hp_after_burn < hp_after_blast,
			"实战燃烧瓶对敌方兵营造成瞬爆 ×1.6 破城伤（-%.0f）并由残火池继续持续灼烧（再 -%.0f）" % [hp0 - hp_after_blast, hp_after_blast - hp_after_burn]
		)

	stage.queue_free()

	print("=== 燃烧瓶专项回归完成：%d / %d 项通过，%d 失败 ===" % [_passed, _passed + _failed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
