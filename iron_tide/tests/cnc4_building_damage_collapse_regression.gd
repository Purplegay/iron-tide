extends Node

const NativeFx = preload("res://scripts/render/native_fx.gd")
const ALL_CNC4_BUILDINGS := [
	"C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP",
	"C4GDI_GUARDIAN", "C4GDI_MISSILE", "C4GDI_BUNKER",
	"C4GDI_TUNNEL", "C4GDI_FALCON", "C4GDI_FOCUS",
	"C4GDI_SKYSTRIKE", "C4GDI_CRYSTAL_SHIELD", "C4GDI_ION_CANNON",
	"C4GDI_MINING_STATION",
]

var checks := 0
var failed := 0

func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + msg)

func _attach_model(b: Building) -> Cnc4BuildingModel:
	var m := Cnc4BuildingModel.new_for_data(b.data)
	m.actor = b
	b.add_child(m)
	m._build(false)
	b._cnc4_model = m
	return m

func _ready() -> void:
	call_deferred(&"_run")

func _run() -> void:
	var cfg := GameData.skirmish_default_config()
	cfg.fog_of_war = true
	BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	for i in 4:
		await get_tree().physics_frame
	var world = screen.battle
	NativeFx._allow_headless_layer = true
	var base_pt: Vector2 = world.player_start()
	var stage := Ra3World3DStage.new()
	stage.ready_ok = true
	stage.battle = world
	stage._root_3d = Node3D.new()
	stage.add_child(stage._root_3d)
	add_child(stage)
	stage.set_process(false)

	# 1. 全 13 座 C&C4 建筑连续战损、贴图平滑过渡、多点烟火挂点与修复恢复校验
	for idx in ALL_CNC4_BUILDINGS.size():
		var bid: String = ALL_CNC4_BUILDINGS[idx]
		var pos := base_pt + Vector2(120.0 + float(idx % 5) * 90.0, float(idx / 5) * 90.0)
		var b: Building = world._place_building(bid, "ally", pos, true)
		_check(b != null, bid + " placed")
		if b == null:
			continue
		var m := _attach_model(b)
		b.under_construction = false
		m._buildup_left = 0.0
		m._drop_left = 0.0

		# 1a. 满血态
		b.hp = b.max_hp
		m._anim_accum = 0.1
		m._advance_building_pose(false)
		var cnc4_mats: Array[ShaderMaterial] = []
		for mat in m.materials:
			if mat.shader == Cnc4BuildingModel.CNC4_SHADER:
				cnc4_mats.append(mat)
		_check(not cnc4_mats.is_empty(), bid + " has CNC4 shader mat")
		if not cnc4_mats.is_empty():
			_check(is_zero_approx(float(cnc4_mats[0].get_shader_parameter("damage_amount"))), bid + " full hp damage_amount=0")
			if m._dmg_tex != null:
				_check(bool(cnc4_mats[0].get_shader_parameter("has_damaged_diffuse")) == true, bid + " has_damaged_diffuse bound")
				_check(cnc4_mats[0].get_shader_parameter("damaged_diffuse_map") == m._dmg_tex, bid + " damaged_diffuse_map matches _dmg_tex")
		_check(not m._dmg_active, bid + " full hp _dmg_active=false")

		# 1b. 轻损 58% HP：连续 damage_amount > 0.35，未硬切 _dmg_active，且开始冒烟
		b.hp = b.max_hp * 0.58
		b.special["_cnc4_dmg_acc"] = 1.0
		m._anim_accum = 0.1
		m._advance_building_pose(false)
		if not cnc4_mats.is_empty():
			var d_light := float(cnc4_mats[0].get_shader_parameter("damage_amount"))
			_check(d_light > 0.38 and d_light < 0.46, bid + " 58% hp continuous damage_amount=" + str(d_light))
		_check(not m._dmg_active, bid + " 58% hp keeps _dmg_active=false")

		# 1c. 半血 45% HP (DAMAGED)：切 _dmg_active + 亮 dmg_light + 双地图多点受损挂点合法
		b.hp = b.max_hp * 0.45
		b.special["_cnc4_dmg_acc"] = 1.0
		m._anim_accum = 0.1
		m._advance_building_pose(false)
		_check(m._dmg_active, bid + " 45% hp activates _dmg_active")
		_check(m.dmg_light != null and m.dmg_light.visible, bid + " 45% hp lights dmg_light")
		var pts_ra2 := m._cnc4_damage_points(false)
		var pts_ra3 := m._cnc4_damage_points(true)
		_check(not pts_ra2.is_empty() and pts_ra2[0].pos.is_finite(), bid + " ra2 damage points valid")
		_check(not pts_ra3.is_empty() and pts_ra3[0].pos.is_finite() and float(pts_ra3[0].lift) >= 0.0, bid + " ra3 damage points valid")
		if bid in ["C4GDI_BUNKER", "C4GDI_TUNNEL", "C4GDI_FALCON", "C4GDI_FOCUS", "C4GDI_SKYSTRIKE", "C4GDI_CRYSTAL_SHIELD", "C4GDI_ION_CANNON", "C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF", "C4GDI_CRAWLER_SUP"]:
			_check(pts_ra2.size() >= 2 and pts_ra3.size() >= 2, bid + " multi-point damage smoke >=2")

		# 1d. 重损 20% HP (REALLYDAMAGED)：验证产生火焰+黑烟粒子
		var layer := NativeFx._layer()
		var before_fx := layer.get_child_count() if layer != null else 0
		b.hp = b.max_hp * 0.20
		b.special["_cnc4_dmg_acc"] = 1.0
		m._anim_accum = 0.1
		m._advance_building_pose(false)
		var after_fx := layer.get_child_count() if layer != null else 0
		_check(after_fx > before_fx, bid + " 20% hp spawns damage fire/smoke")

		# 1e. 修复回 70% HP：关闭 _dmg_active 与 dmg_light
		b.hp = b.max_hp * 0.70
		m._anim_accum = 0.1
		m._advance_building_pose(false)
		_check(not m._dmg_active, bid + " 70% hp clears _dmg_active")
		_check(m.dmg_light != null and not m.dmg_light.visible, bid + " 70% hp hides dmg_light")
		b.free()

	# 2. 双地图摧毁倒塌动画全生命周期校验（RA2 等距地图 vs RA3 三维舞台）
	var sample_bids := ["C4GDI_GUARDIAN", "C4GDI_CRAWLER_DEF", "C4GDI_ION_CANNON", "C4GDI_MINING_STATION", "C4GDI_CRYSTAL_SHIELD"]
	for use_stage in [false, true]:
		world.stage_3d = stage if use_stage else null
		world.visible = not use_stage
		for bid in sample_bids:
			var b: Building = world._place_building(bid, "ally", base_pt + Vector2(140.0, 40.0), true)
			var m := _attach_model(b)
			if m.shield_mesh_node != null:
				m.shield_mesh_node.visible = true
			if m.build_light != null:
				m.build_light.visible = true
			if m.dmg_light != null:
				m.dmg_light.visible = true
			var ok := NativeFx.spawn_building_death(b)
			_check(ok, bid + " spawn_building_death ok stage=" + str(use_stage))
			_check(b._cnc4_model == null, bid + " transfers model ownership")
			var deaths := get_tree().get_nodes_in_group("cnc4_building_deaths")
			_check(not deaths.is_empty(), bid + " death node registered")
			if deaths.is_empty():
				b.free()
				continue
			var fx = deaths.back()
			_check(fx._stage_3d_rendered == use_stage, bid + " _stage_3d_rendered matches map mode=" + str(use_stage))
			_check(m._ground_clip_val >= -1.0, bid + " prepare_collapse enables ground_clip_y")
			_check(m._dmg_active, bid + " prepare_collapse sets damaged=true")
			if m.shield_mesh_node != null:
				_check(not m.shield_mesh_node.visible, bid + " hides shield dome during collapse")
			if m.build_light != null:
				_check(not m.build_light.visible, bid + " hides build_light during collapse")
			if m.dmg_light != null:
				_check(not m.dmg_light.visible, bid + " hides dmg_light during collapse")

			# 推进 ~0.35s 真实模拟帧步长：验证下沉、倾斜、焦黑、早期残骸触发及双地图渲染分流
			var scale_dt := 1.0 / maxf(0.001, BattleClock.native_visual_delta(1.0))
			for _si in 7:
				fx._process(0.05 * scale_dt)
			_check(fx._debris_spawned, bid + " spawns collapse debris early")
			_check(m.hull.position.y < -1.0, bid + " sinks vertically y=" + str(m.hull.position.y))
			_check(absf(m.hull.rotation.x) > 0.005, bid + " tilts during collapse")
			var first_mat: ShaderMaterial = null
			for mat in m.materials:
				if mat.shader == Cnc4BuildingModel.CNC4_SHADER:
					first_mat = mat
					break
			if first_mat != null:
				_check(float(first_mat.get_shader_parameter("collapse_darken")) > 0.05, bid + " collapse_darken advances")
			if use_stage:
				stage._sync_death_proxies(0.03)
				var did: int = fx.get_instance_id()
				_check(stage._death_proxies.has(did), bid + " ra3 stage creates 3D death proxy")
				_check(m.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, bid + " ra3 stage disables SubViewport")
				if stage._death_proxies.has(did):
					var rec: Dictionary = stage._death_proxies[did]
					_check(is_instance_valid(rec.root) and rec.root.visible, bid + " 3D death proxy visible in sight")
					_check(not rec.parts.is_empty(), bid + " 3D death proxy mirrors meshes")
				if first_mat != null:
					_check(float(first_mat.get_shader_parameter("ground_clip_y")) >= -0.5, bid + " 3D stage ground_clip_y active")
			else:
				_check(m.viewport.render_target_update_mode == SubViewport.UPDATE_ONCE, bid + " ra2 map updates SubViewport")

			# 暂停冻结校验
			var age_before: float = fx._age
			world.paused = true
			fx._process(0.40)
			_check(is_equal_approx(fx._age, age_before), bid + " pause freezes collapse progress")
			world.paused = false

			# 播完自然释放与 3D 代理清理
			for _ei in 30:
				if fx.is_queued_for_deletion():
					break
				fx._process(0.10 * scale_dt)
			_check(fx.is_queued_for_deletion(), bid + " collapse node queues free at end")
			if use_stage:
				stage._sync_death_proxies(0.03)
				_check(not stage._death_proxies.has(fx.get_instance_id()), bid + " 3D death proxy cleaned up after free")
			fx.free()
			b.free()

	# 3. 战争迷雾隐身校验（双地图）
	var ms := float(world.map_size)
	var dark_pos := Vector2(ms - 240.0, 240.0)
	for cand in [Vector2(ms - 240.0, 240.0), Vector2(240.0, 240.0), Vector2(ms - 240.0, ms - 240.0), Vector2(240.0, ms - 240.0)]:
		if not world.position_visible_to("ally", cand):
			dark_pos = cand
			break
	if world.fog != null and not world.position_visible_to("ally", dark_pos):
		for use_stage in [false, true]:
			world.stage_3d = stage if use_stage else null
			world.visible = not use_stage
			var bf: Building = world._place_building("C4GDI_GUARDIAN", "enemy", dark_pos, true)
			var mf := _attach_model(bf)
			NativeFx.spawn_building_death(bf)
			var fx_fog = get_tree().get_nodes_in_group("cnc4_building_deaths").back()
			fx_fog._process(0.20)
			if use_stage:
				stage._sync_death_proxies(0.03)
				var rec_fog: Dictionary = stage._death_proxies.get(fx_fog.get_instance_id(), {})
				_check(not rec_fog.is_empty() and not rec_fog.root.visible, "fog hides 3D collapse proxy")
			else:
				_check(mf.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "fog disables 2D collapse viewport")
			fx_fog.free()
			if use_stage:
				stage._sync_death_proxies(0.03)
			bf.free()

	NativeFx._allow_headless_layer = false
	world.stage_3d = null
	remove_child(stage)
	stage.free()
	print("CNC4_BLDG_DMG_COLLAPSE checks=", checks, " failed=", failed)
	get_tree().quit(1 if failed else 0)
