class_name ChroniclesEnemyStructure
extends Node3D
## 敌方前沿可摧毁真 3D RA2 盟军建筑（告别 2D 纸片 + 受损火焰黑烟 + 连锁殉爆 + 原版护甲克制）：
##   - 盟军机枪碉堡（ENEMY_PILLBOX / GAPILL）：混凝土圆顶 + 盟军蓝顶盖 + 射孔 + 360° 追踪双联机枪
##   - 盟军前进兵营（ENEMY_BARRACKS / GAPILE）：双拱银蓝营房 + 蓝光出兵门 + 自由火炬塔 + 旋转雷达
##   - 盟军前进战车场（ENEMY_WARFACTORY / GAWEAP）：斜顶机库 + 出车坡道巨门 + 旋转工业吊臂

signal spawned_unit(structure: Node3D, unit_kind: String, spawn_pos: Vector3)
signal fired_weapon(structure: Node3D, from_pos: Vector3, target_pos: Vector3, damage: float, target_kind: String, weapon_style: String, target_node: Node3D, warhead: String)
signal destroyed(structure: Node3D, kind: String, scrap_reward: int, score_reward: int)

var kind: String = "ENEMY_BARRACKS"
var label: String = "盟军前进兵营"
var spec: Dictionary = {}
var armor_class: String = "steel"
var warhead: String = "SA"
var max_hp: float = 950.0
var hp: float = 950.0
var alive: bool = true
var active: bool = true
var powered: bool = true
var requires_power: bool = false
var power_delta: int = 0
var is_core_objective: bool = false
var is_conyard: bool = false
var is_refinery: bool = false
var is_power_plant: bool = false
var is_air_spawner: bool = false
var is_build_site: bool = false
var _manual_build_prev_pct: float = 0.0
var _manual_build_initial_hp_ratio: float = 0.20
var activate_wave: int = 0
var spawn_pool: Array = ["E1", "DOG", "GGI"]
var spawn_interval: float = 16.0
var spawn_timer: float = 5.0
var fire_cooldown: float = 0.6
var smoke_timer: float = 0.0
var ambient_fx_timer: float = 0.0
var _build_fx_timer: float = 0.0
var _build_fx_started: bool = false
var _charge_level: float = 0.0
var spawned_refs: Array = []
var aim_dir: Vector3 = Vector3(0.0, 0.0, 1.0)

var struct_3d: ChroniclesRa2Structures3D
var col_body: StaticBody3D
var base_pad: MeshInstance3D
var beacon_light: OmniLight3D
var hp_bar_anchor: Node3D
var hit_radius: float = 2.6
var hit_height: float = 3.8

func setup(cfg: Dictionary, hp_mult: float = 1.0) -> void:
	kind = str(cfg.get("kind", "ENEMY_BARRACKS"))
	spec = ChroniclesCatalog.structure_spec(kind)
	label = str(cfg.get("label", spec.get("name", "盟军建筑")))
	armor_class = str(spec.get("armor", ChroniclesCombatRules.armor_for_structure(kind)))
	warhead = str(spec.get("warhead", "SA"))
	activate_wave = int(cfg.get("activate_wave", 0))
	active = activate_wave <= 0
	powered = true
	requires_power = bool(spec.get("requires_power", false))
	power_delta = int(cfg.get("power_delta", spec.get("power_delta", 0)))
	is_core_objective = bool(cfg.get("is_core", spec.get("is_core", false)))
	is_conyard = kind == "ENEMY_CONYARD"
	is_refinery = kind == "ENEMY_REFINERY"
	is_power_plant = kind == "ENEMY_POWER"
	is_air_spawner = kind == "ENEMY_AIRFIELD"
	max_hp = float(cfg.get("hp", spec.get("hp", 950.0))) * hp_mult
	hp = max_hp
	hit_radius = float(spec.get("radius", 2.6))
	hit_height = float(spec.get("height", 3.8))
	spawn_pool = cfg.get("spawn_pool", spec.get("spawn_pool", ["E1", "DOG"]))
	spawn_interval = float(cfg.get("spawn_interval", spec.get("spawn_interval", 16.0)))
	spawn_timer = randf_range(2.5, 5.5)
	global_position = cfg.get("pos", Vector3.ZERO)

	base_pad = MeshInstance3D.new()
	base_pad.name = "FoundationPad"
	var bm := BoxMesh.new()
	bm.size = Vector3(hit_radius * 2.0, 0.24, hit_radius * 2.0)
	base_pad.mesh = bm
	base_pad.position = Vector3(0.0, 0.12, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.32, 0.36, 0.48) if is_conyard else Color(0.28, 0.34, 0.44)
	bmat.roughness = 0.85
	base_pad.material_override = bmat
	add_child(base_pad)

	col_body = StaticBody3D.new()
	col_body.name = "StructureCollider"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(hit_radius * 1.4, hit_height * 0.75, hit_radius * 1.4)
	cs.shape = shape
	cs.position = Vector3(0.0, hit_height * 0.375, 0.0)
	col_body.add_child(cs)
	add_child(col_body)

	struct_3d = ChroniclesRa2Structures3D.new()
	struct_3d.name = "Structure3D"
	add_child(struct_3d)
	struct_3d.setup(kind, ChroniclesCatalog.enemy_house_hex(str(spec.get("house_hex", "#57a8ff"))), false)
	struct_3d.position = Vector3(0.0, 0.22, 0.0)
	hit_height = maxf(hit_height, struct_3d.model_height + 0.22)

	# 仅核心主基地建造厂保留 1 盏信标点光；其余建筑已有自发光 3D 窗/光棱球，避免 18 座建筑击穿 OpenGL 8 光源上限触发 Multi-Pass
	if is_conyard:
		beacon_light = OmniLight3D.new()
		beacon_light.position = Vector3(0.0, hit_height + 0.5, 0.0)
		beacon_light.omni_attenuation = 1.75
		beacon_light.light_color = Color(1.0, 0.78, 0.28)
		beacon_light.light_energy = 1.05
		beacon_light.omni_range = 11.0
		add_child(beacon_light)

	hp_bar_anchor = Node3D.new()
	hp_bar_anchor.name = "HpBar"
	hp_bar_anchor.position = Vector3(0.0, hit_height + 0.85, 0.0)
	add_child(hp_bar_anchor)

	visible = active

func set_powered(p_on: bool) -> void:
	if powered == p_on:
		return
	powered = p_on
	if struct_3d != null:
		struct_3d.set_powered(powered)
	if beacon_light != null and (requires_power or kind == "ENEMY_PRISM"):
		beacon_light.visible = powered

func repair(amount: float) -> float:
	if not alive or not active or amount <= 0.0 or hp >= max_hp:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount)
	if struct_3d != null:
		struct_3d.set_damage_ratio(1.0 - clampf(hp / maxf(1.0, max_hp), 0.0, 1.0))
	return hp - before

func activate() -> void:
	if active or not alive:
		return
	active = true
	visible = true
	spawn_timer = 2.5

func refresh_house_color() -> void:
	if struct_3d != null:
		struct_3d.set_house_color(ChroniclesCatalog.enemy_house_color(str(spec.get("house_hex", "#57a8ff"))))

func start_build_animation(duration: float = 2.4) -> void:
	_build_fx_started = false
	_build_fx_timer = 0.0
	if struct_3d != null:
		struct_3d.start_build_animation(duration, ChroniclesCatalog.enemy_house_color(str(spec.get("house_hex", "#57a8ff"))))

## 敌方建造厂手动进度施工态（真实存在碰撞体与生命值，玩家/友军/防御塔可直接集火打爆中断施工）
func start_manual_construction(duration: float, initial_hp_ratio: float = 0.20) -> void:
	is_build_site = true
	active = true
	visible = true
	_manual_build_prev_pct = 0.0
	_manual_build_initial_hp_ratio = clampf(initial_hp_ratio, 0.05, 0.95)
	hp = maxf(1.0, max_hp * _manual_build_initial_hp_ratio)
	_build_fx_started = false
	_build_fx_timer = 0.0
	if struct_3d != null:
		var ec := ChroniclesCatalog.enemy_house_color(str(spec.get("house_hex", "#57a8ff")))
		struct_3d.start_build_animation(maxf(1.0, duration), ec, true)
		struct_3d.set_manual_build_progress(0.02, 0.0)
		struct_3d.set_damage_ratio(0.0)

func set_manual_construction_progress(pct: float, dt: float) -> void:
	if not alive or not is_build_site:
		return
	var clamped_pct := clampf(pct, 0.0, 1.0)
	var dp := maxf(0.0, clamped_pct - _manual_build_prev_pct)
	_manual_build_prev_pct = maxf(_manual_build_prev_pct, clamped_pct)
	if dp > 0.0:
		# 随施工推进线性累加剩余血量（保留期间被打掉的伤害，绝不自动回满）
		hp = minf(max_hp, hp + max_hp * (1.0 - _manual_build_initial_hp_ratio) * dp)
	if struct_3d != null:
		struct_3d.set_manual_build_progress(clamped_pct, dt)
		var expected_hp := maxf(1.0, max_hp * (_manual_build_initial_hp_ratio + (1.0 - _manual_build_initial_hp_ratio) * clamped_pct))
		var dmg_r := clampf(1.0 - hp / expected_hp, 0.0, 1.0)
		struct_3d.set_damage_ratio(dmg_r)

func finish_manual_construction() -> void:
	if not is_build_site:
		return
	var rem_dp := maxf(0.0, 1.0 - _manual_build_prev_pct)
	_manual_build_prev_pct = 1.0
	if rem_dp > 0.0 and alive:
		hp = minf(max_hp, hp + max_hp * (1.0 - _manual_build_initial_hp_ratio) * rem_dp)
	is_build_site = false
	if struct_3d != null:
		struct_3d.finish_build_animation()
		struct_3d.set_damage_ratio(1.0 - clampf(hp / maxf(1.0, max_hp), 0.0, 1.0))

func cancel_construction_silently() -> void:
	is_build_site = false
	alive = false
	active = false
	visible = false
	for child in get_children():
		if child is StaticBody3D:
			(child as StaticBody3D).collision_layer = 0
			(child as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED
	queue_free()

func is_constructing() -> bool:
	return is_build_site or (struct_3d != null and struct_3d.is_building())

func build_progress() -> float:
	return struct_3d.build_progress_ratio() if struct_3d != null else 1.0

func get_center_pos() -> Vector3:
	return global_position + Vector3(0.0, hit_height * 0.48, 0.0)

func get_head_bar_pos() -> Vector3:
	return global_position + Vector3(0.0, hit_height + 0.85, 0.0)

func take_damage(amount: float) -> bool:
	if not alive or not active or amount <= 0.0:
		return false
	hp = maxf(0.0, hp - amount)
	if struct_3d != null:
		struct_3d.trigger_hit_flash(0.14)
		struct_3d.set_damage_ratio(1.0 - clampf(hp / maxf(1.0, max_hp), 0.0, 1.0))
	if randf() < 0.25:
		Ra2Sfx.play("BuildingMetalDamaged", Vector2.INF)
	if hp <= 0.0:
		_destroy()
		return true
	return false

func _destroy() -> void:
	alive = false
	active = false
	visible = false
	for child in get_children():
		if child is StaticBody3D:
			(child as StaticBody3D).collision_layer = 0
			(child as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED
	Ra2Sfx.play("Explosion13", Vector2.INF)
	destroyed.emit(self, kind, int(spec.get("scrap_reward", 160)), int(spec.get("score", 450)))

func step_structure(
	dt: float,
	_camera_pos: Vector3,
	player_pos: Vector3,
	player_alive: bool,
	friendly_targets: Array,
	allow_spawning: bool,
	fx_pool: ChroniclesFxPool = null
) -> void:
	if not alive or not active:
		return
	if is_constructing():
		if struct_3d != null:
			struct_3d.update_pose(dt, aim_dir, 0.0)
			if is_build_site:
				# 手动进度工地由建造厂按 build_rate 驱动施工特效，此处保留受击黑烟火星反馈
				var expected_hp_s := maxf(1.0, max_hp * (_manual_build_initial_hp_ratio + (1.0 - _manual_build_initial_hp_ratio) * build_progress()))
				var site_hp_ratio := clampf(hp / expected_hp_s, 0.0, 1.0)
				if site_hp_ratio < 0.65 and fx_pool != null:
					smoke_timer -= dt
					if smoke_timer <= 0.0:
						smoke_timer = 0.42
						var pt_s := get_center_pos() + Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5))
						fx_pool.spawn_puff(pt_s, Color(0.14, 0.14, 0.16, 0.80), 1.45, 0.78, 1.45)
						if site_hp_ratio < 0.45:
							fx_pool.spawn_sparks_burst(pt_s, 3, Color(1.0, 0.64, 0.18), 2.2, 5.2, 0.36)
				return
			if fx_pool != null:
				var cfx := struct_3d.get_construction_fx_points()
				var ec := ChroniclesCatalog.enemy_house_color(str(spec.get("house_hex", "#57a8ff")))
				var c_span := float(cfx.get("span", hit_radius * 2.0))
				var c_h := float(cfx.get("height", hit_height))
				var c_prog := float(cfx.get("progress", build_progress()))
				var c_center: Vector3 = cfx.get("center", global_position)
				if not _build_fx_started:
					_build_fx_started = true
					_build_fx_timer = 0.18
					fx_pool.spawn_construction_site_fx(c_center, c_span, c_h, c_prog, ec, "start")
				else:
					_build_fx_timer -= dt
					if _build_fx_timer <= 0.0:
						_build_fx_timer = 0.24
						fx_pool.spawn_construction_site_fx(c_center, c_span, c_h, c_prog, ec, "loop")
			if not is_constructing() and fx_pool != null:
				var ec2 := ChroniclesCatalog.enemy_house_color(str(spec.get("house_hex", "#57a8ff")))
				fx_pool.spawn_construction_site_fx(global_position + Vector3(0.0, 0.18, 0.0), struct_3d._model_span, hit_height, 1.0, ec2, "finish")
		return

	var hp_ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	if struct_3d != null:
		struct_3d.set_damage_ratio(1.0 - hp_ratio)

	if hp_ratio < 0.60 and fx_pool != null:
		smoke_timer -= dt
		if smoke_timer <= 0.0:
			smoke_timer = 0.44 if hp_ratio > 0.30 else 0.24
			var dmg_pts := struct_3d.get_damage_fx_world_points() if struct_3d != null else [get_center_pos() + Vector3(0.0, 1.0, 0.0)]
			var pt: Vector3 = dmg_pts[randi() % dmg_pts.size()]
			fx_pool.spawn_puff(pt + Vector3(randf_range(-0.4, 0.4), 0.15, randf_range(-0.4, 0.4)), Color(0.14, 0.14, 0.16, 0.84), 1.55 if hp_ratio > 0.30 else 1.95, 0.82, 1.55)
			if hp_ratio < 0.45:
				fx_pool.spawn_sparks_burst(pt, 3, Color(1.0, 0.64, 0.18), 2.4, 5.8, 0.42)
			if hp_ratio < 0.30:
				fx_pool.spawn_grid_fx_billboard(
					ChroniclesFxPool.MOLOTOV_FX_FIRE_SCROLL,
					pt + Vector3(randf_range(-0.35, 0.35), 0.25, randf_range(-0.35, 0.35)),
					4, 4, 2.25, true, 18.0, Color(1.0, 0.78, 0.36, 0.94), 2.0, 0.55, 0.12, 0.0
				)
				fx_pool.spawn_ra2_fx_billboard("FIRE02", pt + Vector3(randf_range(-0.5, 0.5), 0.35, randf_range(-0.5, 0.5)), 1.9, true)

	# 发电厂/矿厂通电运行排烟蒸汽氛围特效（AlliedPowerSmoke / AlliedRefinerySteam）
	if powered and fx_pool != null and (is_power_plant or is_refinery):
		ambient_fx_timer -= dt
		if ambient_fx_timer <= 0.0:
			ambient_fx_timer = 0.72 if is_power_plant else 0.95
			var vent_pos := global_position + Vector3(randf_range(-0.9, 0.9), hit_height * 0.88, randf_range(-0.9, 0.9))
			fx_pool.spawn_puff(vent_pos, Color(0.84, 0.88, 0.94, 0.36), 1.25, 1.15, 1.35)

	if bool(spec.get("is_spawner", false)) and allow_spawning and not spawn_pool.is_empty():
		for i in range(spawned_refs.size() - 1, -1, -1):
			var u = spawned_refs[i]
			if not is_instance_valid(u) or not bool(u.get("alive")):
				spawned_refs.remove_at(i)
		var cap := int(spec.get("max_spawned_alive", 5))
		if spawned_refs.size() < cap:
			# 敌方低电瘫痪时，所有生产建筑产兵速度下降 45%（0.55× 推进速度）
			var rate_mult := 1.0 if powered else 0.55
			spawn_timer -= dt * rate_mult
			if spawn_timer <= 0.0:
				spawn_timer = spawn_interval * randf_range(0.90, 1.12)
				var ukind := str(spawn_pool[randi() % spawn_pool.size()])
				var to_p := Vector3(player_pos.x - global_position.x, 0.0, player_pos.z - global_position.z)
				var exit_dir := to_p.normalized() if to_p.length_squared() > 0.1 else Vector3(0, 0, 1)
				var exit_pos := global_position + exit_dir * (hit_radius + 1.8) + Vector3(randf_range(-1.4, 1.4), 0.0, randf_range(-1.4, 1.4))
				exit_pos.y = 0.0
				if struct_3d != null:
					struct_3d.trigger_production_animation()
				spawned_unit.emit(self, ukind, exit_pos)

	var can_fire_now := bool(spec.get("can_attack", false)) and (powered or not requires_power)
	if can_fire_now:
		fire_cooldown = maxf(0.0, fire_cooldown - dt)
		var atk_range := float(spec.get("attack_range", 25.0))
		var best_pos := Vector3.INF
		var best_kind := ""
		var best_node: Node3D = null
		var best_d := atk_range
		if player_alive:
			var dp := global_position.distance_to(player_pos)
			if dp <= best_d:
				best_d = dp
				best_pos = player_pos
				best_kind = "player"
		for ft_raw in friendly_targets:
			var ft: Dictionary = ft_raw
			var fnode: Node3D = ft.get("node", null)
			if not is_instance_valid(fnode):
				continue
			var fpos: Vector3 = ft.get("pos", fnode.global_position)
			var df := global_position.distance_to(fpos)
			if df < best_d:
				best_d = df
				best_pos = fpos
				best_kind = str(ft.get("kind", "defense"))
				best_node = fnode
		var barrel_pitch := 0.0
		if best_pos.is_finite():
			var aim_target := best_pos + Vector3(0.0, 1.0, 0.0)
			var flat := Vector3(aim_target.x - global_position.x, 0.0, aim_target.z - global_position.z)
			if flat.length_squared() > 0.001:
				aim_dir = flat.normalized()
			if struct_3d != null and struct_3d.has_split_pitch():
				var dy := aim_target.y - (global_position.y + 1.65)
				var hd := maxf(1.0, flat.length())
				barrel_pitch = clampf(atan2(dy, hd), -0.30, 0.50)
			# 盟军光谱塔预攻击聚能前摇（驱动原版 ABBaseDefenseAdvanced_PATK + ATTACKGLOW + 塔顶聚焦环）
			if kind == "ENEMY_PRISM":
				var charge_win := minf(0.85, float(spec.get("fire_interval", 1.8)) * 0.52)
				_charge_level = clampf(1.0 - fire_cooldown / maxf(0.15, charge_win), 0.0, 1.0)
				if struct_3d != null:
					struct_3d.set_charge_level(_charge_level)
				if beacon_light != null:
					beacon_light.light_energy = lerpf(2.8, 6.2, _charge_level)
			if struct_3d != null:
				struct_3d.update_pose(dt, aim_dir, barrel_pitch)
			if fire_cooldown <= 0.0:
				fire_cooldown = float(spec.get("fire_interval", 0.48))
				_charge_level = 0.0
				var muzzle_h := hit_height * 0.86 if kind == "ENEMY_PRISM" else 1.45
				var muzzle_w := struct_3d.get_muzzle_world_pos() if struct_3d != null else (global_position + Vector3(0.0, muzzle_h, 0.0))
				if struct_3d != null:
					struct_3d.set_charge_level(0.0)
					struct_3d.trigger_recoil(0.28)
				Ra2Sfx.play(str(spec.get("sfx_fire", "PillboxAttack")), Vector2.INF)
				fired_weapon.emit(
					self,
					muzzle_w,
					aim_target,
					float(spec.get("damage", 8.0)),
					best_kind,
					str(spec.get("attack_style", "bullet")),
					best_node,
					warhead
				)
		else:
			_charge_level = maxf(0.0, _charge_level - dt * 2.4)
			if struct_3d != null:
				struct_3d.set_charge_level(_charge_level)
				struct_3d.update_pose(dt, aim_dir, barrel_pitch)
			if kind == "ENEMY_PRISM" and beacon_light != null:
				beacon_light.light_energy = lerpf(2.8, 6.2, _charge_level)
	else:
		_charge_level = 0.0
		if struct_3d != null:
			struct_3d.set_charge_level(0.0)
			struct_3d.update_pose(dt, aim_dir, 0.0)
