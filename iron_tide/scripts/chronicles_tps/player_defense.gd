class_name ChroniclesPlayerDefense
extends Node3D
## 玩家战地建造纯正 RA2 真 3D 防御塔与发电设施：
##   - 苏联哨戒炮（SENTRY / NALASR）：360° 追踪旋转双联机枪与红钢炮盾
##   - 苏联防空炮（FLAK_TOWER / NAFLAK）：360° 旋转炮塔 + 锁定高空目标真实仰角抬头高射炮
##   - 苏联磁暴线圈（TESLA_COIL / TESLA）：三层亮铜绝缘磁暴环 + 顶端高压脉冲充能球
##   - 苏联磁能反应炉（POWER_PLANT / NAPOWR）：双反应塔 + 发光绿磁能涡轮核心 + 旋转叶轮
##   - 完整保留高地 y 坐标贴合、Layer 8 防穿模实体壳（TowerSolidShell）、头顶血条锚点与原版护甲/弹头克制

signal fired_at_enemy(tower: Node3D, from_pos: Vector3, enemy: Node3D, damage: float, weapon_style: String, warhead: String)
signal fired_at_structure(tower: Node3D, from_pos: Vector3, structure: Node3D, damage: float, weapon_style: String, warhead: String)
signal destroyed(tower: Node3D, tower_id: String)
signal construction_finished(tower: Node3D, tower_id: String)

const BUILD_ANIM_DURATION: float = 2.65

var tower_id: String = "SENTRY"
var label_name: String = "哨戒炮"
var spec: Dictionary = {}
var armor_class: String = "steel"
var warhead: String = "SA"
var max_hp: float = 420.0
var hp: float = 420.0
var alive: bool = true
var is_power_plant: bool = false
var is_default_structure: bool = false
var power_delta: int = 0
var powered: bool = true
var fire_cooldown: float = 0.4
var turret_dir: Vector3 = Vector3(0, 0, -1)
var _barrel_pitch: float = 0.0
var spawn_beam_timer: float = 0.65
var smoke_timer: float = 0.0
var ambient_fx_timer: float = 0.0
var _build_fx_timer: float = 0.0
var _build_fx_started: bool = false
var _charge_level: float = 0.0
var _charge_spark_cd: float = 0.0
var model_height: float = 2.6

var struct_3d: ChroniclesRa2Structures3D
var tesla_orb: MeshInstance3D
var power_ring: MeshInstance3D
var beam_mesh: MeshInstance3D
var hp_bar_anchor: Node3D

func setup(p_spec: Dictionary, pos: Vector3, initial_dir: Vector3 = Vector3(0.0, 0.0, -1.0), p_is_default: bool = false) -> void:
	spec = p_spec
	tower_id = str(spec.get("id", "SENTRY"))
	power_delta = int(spec.get("power_delta", 0))
	is_power_plant = str(spec.get("category", "")) == "power" or power_delta > 0
	is_default_structure = p_is_default
	powered = true
	label_name = ("默认%s" % str(spec.get("name", "磁能反应炉"))) if (is_power_plant and is_default_structure) else str(spec.get("name", "防御塔"))
	armor_class = str(spec.get("armor", ChroniclesCombatRules.armor_for_structure(tower_id)))
	warhead = str(spec.get("warhead", "Electric" if tower_id == "TESLA_COIL" else ("FlakWH" if tower_id == "FLAK_TOWER" else "SA")))
	max_hp = float(spec.get("hp", 420.0))
	hp = max_hp
	global_position = pos
	fire_cooldown = 0.35
	spawn_beam_timer = 0.0
	var flat_init := Vector3(initial_dir.x, 0.0, initial_dir.z)
	if flat_init.length_squared() > 0.001:
		turret_dir = flat_init.normalized()
	else:
		turret_dir = Vector3(0.0, 0.0, -1.0)

	var pad := MeshInstance3D.new()
	pad.name = "TowerPad"
	var cm := CylinderMesh.new()
	cm.top_radius = 1.45
	cm.bottom_radius = 1.68
	cm.height = 0.24
	pad.mesh = cm
	pad.position = Vector3(0.0, 0.12, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.32, 0.28, 0.26)
	pmat.metallic = 0.45
	pmat.roughness = 0.65
	pad.material_override = pmat
	add_child(pad)

	# 挂接专用防穿模实体壳（Layer 8），阻止主角与越肩相机穿进炮台内部
	var shell_body := StaticBody3D.new()
	shell_body.name = "TowerSolidShell"
	shell_body.collision_layer = 8
	shell_body.collision_mask = 0
	var shell_cs := CollisionShape3D.new()
	var shell_cyl := CylinderShape3D.new()
	shell_cyl.radius = 1.55
	shell_cyl.height = 3.2 if tower_id == "TESLA_COIL" else 2.4
	shell_cs.shape = shell_cyl
	shell_cs.position = Vector3(0.0, shell_cyl.height * 0.5, 0.0)
	shell_body.add_child(shell_cs)
	add_child(shell_body)

	var model_kind := "POWER_PLANT" if is_power_plant else tower_id
	struct_3d = ChroniclesRa2Structures3D.new()
	struct_3d.name = "Tower3DModel"
	add_child(struct_3d)
	struct_3d.setup(model_kind, ChroniclesCatalog.ally_house_hex(), false)
	struct_3d.position = Vector3(0.0, 0.22, 0.0)
	struct_3d.update_pose(1.0, turret_dir, 0.0)
	model_height = struct_3d.model_height + 0.22

	if tower_id == "TESLA_COIL":
		tesla_orb = struct_3d.charge_orb
	elif is_power_plant:
		power_ring = MeshInstance3D.new()
		power_ring.name = "PowerPlantRing"
		var rtm := TorusMesh.new()
		rtm.inner_radius = 1.68
		rtm.outer_radius = 1.84
		rtm.rings = 32
		power_ring.mesh = rtm
		power_ring.position = Vector3(0.0, 0.10, 0.0)
		var prmat := StandardMaterial3D.new()
		prmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		prmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		prmat.albedo_color = Color(0.38, 0.96, 0.72, 0.82)
		prmat.emission_enabled = true
		prmat.emission = Color(0.30, 0.94, 0.66)
		prmat.emission_energy_multiplier = 1.8
		power_ring.material_override = prmat
		add_child(power_ring)

	beam_mesh = MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 1.2
	bcm.bottom_radius = 1.5
	bcm.height = 9.0
	beam_mesh.mesh = bcm
	beam_mesh.position = Vector3(0.0, 4.5, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(0.38, 0.96, 0.62, 0.45)
	beam_mesh.material_override = bmat
	beam_mesh.visible = spawn_beam_timer > 0.0
	add_child(beam_mesh)

	hp_bar_anchor = Node3D.new()
	hp_bar_anchor.name = "HpBar"
	hp_bar_anchor.position = Vector3(0.0, model_height + 0.60, 0.0)
	add_child(hp_bar_anchor)

	if not is_default_structure:
		if struct_3d != null:
			struct_3d.start_build_animation(BUILD_ANIM_DURATION, ChroniclesCatalog.ally_house_color())
		Ra2Sfx.play("PlaceBuilding", Vector2.INF)

func refresh_house_color() -> void:
	if struct_3d != null:
		struct_3d.set_house_color(ChroniclesCatalog.ally_house_color())

func is_constructing() -> bool:
	return struct_3d != null and struct_3d.is_building()

func build_progress() -> float:
	return struct_3d.build_progress_ratio() if struct_3d != null else 1.0

func set_powered(p_on: bool) -> void:
	powered = true if is_power_plant else p_on
	if struct_3d != null:
		struct_3d.set_powered(powered)
	if tesla_orb != null:
		tesla_orb.visible = powered and not is_constructing()

func get_muzzle_pos() -> Vector3:
	if struct_3d != null:
		return struct_3d.get_muzzle_world_pos()
	if tower_id == "TESLA_COIL":
		return global_position + Vector3(0.0, model_height - 0.50, 0.0)
	return global_position + Vector3(0.0, 1.95, 0.0)

func get_head_bar_pos() -> Vector3:
	return global_position + Vector3(0.0, model_height + 0.60, 0.0)

func take_damage(amount: float) -> bool:
	if not alive or amount <= 0.0:
		return false
	hp = maxf(0.0, hp - amount)
	if struct_3d != null:
		struct_3d.trigger_hit_flash(0.14)
		struct_3d.set_damage_ratio(1.0 - clampf(hp / maxf(1.0, max_hp), 0.0, 1.0))
	if hp <= 0.0:
		alive = false
		Ra2Sfx.play("Explosion09", Vector2.INF)
		destroyed.emit(self, tower_id)
		queue_free()
		return true
	return false

func step_tower(dt: float, enemies: Array, enemy_structures: Array, _camera_pos: Vector3, fx_pool: ChroniclesFxPool = null) -> bool:
	if not alive:
		return false
	if beam_mesh != null and spawn_beam_timer > 0.0:
		spawn_beam_timer = maxf(0.0, spawn_beam_timer - dt)
		beam_mesh.visible = spawn_beam_timer > 0.0
		if beam_mesh.visible:
			var f := spawn_beam_timer / 0.65
			beam_mesh.scale = Vector3(f, 1.0, f)

	if is_constructing():
		if struct_3d != null:
			struct_3d.update_pose(dt, turret_dir, 0.0)
			if fx_pool != null:
				var cfx := struct_3d.get_construction_fx_points()
				var c_span := float(cfx.get("span", 3.8))
				var c_h := float(cfx.get("height", model_height))
				var c_prog := float(cfx.get("progress", build_progress()))
				var c_center: Vector3 = cfx.get("center", global_position)
				var ally_fx_col := ChroniclesCatalog.ally_house_color()
				if not _build_fx_started:
					_build_fx_started = true
					_build_fx_timer = 0.16
					fx_pool.spawn_construction_site_fx(c_center, c_span, c_h, c_prog, ally_fx_col, "start")
				else:
					_build_fx_timer -= dt
					if _build_fx_timer <= 0.0:
						_build_fx_timer = 0.20
						fx_pool.spawn_construction_site_fx(c_center, c_span, c_h, c_prog, ally_fx_col, "loop")
		if not is_constructing():
			fire_cooldown = minf(fire_cooldown, 0.08)
			if fx_pool != null and struct_3d != null:
				fx_pool.spawn_construction_site_fx(global_position + Vector3(0.0, 0.18, 0.0), struct_3d._model_span, model_height, 1.0, ChroniclesCatalog.ally_house_color(), "finish")
			construction_finished.emit(self, tower_id)
		return true

	# 玩家苏联防御塔/磁能反应炉受损焦裂与多点烟火反馈（DAMAGED < 60% / REALLYDAMAGED < 30%）
	var hp_ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	if struct_3d != null:
		struct_3d.set_damage_ratio(1.0 - hp_ratio)
	if hp_ratio < 0.60 and fx_pool != null:
		smoke_timer -= dt
		if smoke_timer <= 0.0:
			smoke_timer = 0.46 if hp_ratio > 0.30 else 0.25
			var pts := struct_3d.get_damage_fx_world_points() if struct_3d != null else [global_position + Vector3(0.0, model_height * 0.65, 0.0)]
			var pt: Vector3 = pts[randi() % pts.size()]
			fx_pool.spawn_puff(pt, Color(0.14, 0.14, 0.16, 0.82), 1.35 if hp_ratio > 0.30 else 1.75, 0.78, 1.45)
			if hp_ratio < 0.42:
				fx_pool.spawn_sparks_burst(pt, 3, Color(1.0, 0.66, 0.18), 2.2, 5.2, 0.38)
			if hp_ratio < 0.30:
				fx_pool.spawn_grid_fx_billboard(
					ChroniclesFxPool.MOLOTOV_FX_FIRE_SCROLL,
					pt + Vector3(randf_range(-0.25, 0.25), 0.20, randf_range(-0.25, 0.25)),
					4, 4, 1.85, true, 18.0, Color(1.0, 0.78, 0.36, 0.94), 1.95, 0.45, 0.10, 0.0
				)
				fx_pool.spawn_ra2_fx_billboard("FIRE02", pt + Vector3(0.0, 0.25, 0.0), 1.65, true)

	# 苏联磁能反应炉通电排烟氛围特效（SovietPowerSmoke）
	if is_power_plant and powered and fx_pool != null:
		ambient_fx_timer -= dt
		if ambient_fx_timer <= 0.0:
			ambient_fx_timer = 0.82
			var vent := global_position + Vector3(randf_range(-0.55, 0.55), model_height * 0.92, randf_range(-0.55, 0.55))
			fx_pool.spawn_puff(vent, Color(0.76, 0.86, 0.82, 0.34), 1.05, 1.10, 1.25)

	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - dt)

	if is_power_plant or not powered:
		_charge_level = 0.0
		if struct_3d != null:
			struct_3d.set_charge_level(0.0)
			struct_3d.update_pose(dt, turret_dir, 0.0)
		return true

	var atk_range := float(spec.get("range", 28.0))
	var anti_air := bool(spec.get("anti_air", false))
	var anti_ground := bool(spec.get("anti_ground", tower_id != "FLAK_TOWER"))
	if tower_id == "FLAK_TOWER":
		anti_ground = false
	var style := str(spec.get("attack_style", "bullet"))
	var base_dmg := float(spec.get("damage", 20.0))

	var best_enemy: ChroniclesEnemyActor = null
	var best_score := 9999.0
	var shielded_boss_fallback: ChroniclesEnemyActor = null
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if not is_instance_valid(e) or not e.alive:
			continue
		if e.airborne and not anti_air:
			continue
		if not e.airborne and not anti_ground:
			continue
		var d := global_position.distance_to(e.global_position)
		var eff_d := maxf(0.0, d - ((float(e.spec.get("radius", 2.8)) + 5.5) if e.is_boss else 0.0))
		if eff_d > atk_range:
			continue
		if e.is_boss and e.boss_shielded:
			shielded_boss_fallback = e
			continue
		var pri := eff_d
		if anti_air and e.airborne:
			pri -= 32.0
		elif tower_id == "TESLA_COIL" and (e.is_vehicle or e.is_boss):
			pri -= 20.0
		elif e.is_boss:
			pri -= 10.0
		elif tower_id == "SENTRY" and not e.is_vehicle:
			pri -= 14.0
		if pri < best_score:
			best_score = pri
			best_enemy = e

	var best_struct: ChroniclesEnemyStructure = null
	if best_enemy == null and anti_ground:
		var s_best := atk_range
		for st_raw in enemy_structures:
			var st := st_raw as ChroniclesEnemyStructure
			if not is_instance_valid(st) or not st.alive or not st.active:
				continue
			if not ChroniclesCombatRules.can_warhead_hurt(warhead, st.armor_class, false):
				continue
			var ds := maxf(0.0, global_position.distance_to(st.global_position) - (st.hit_radius + 2.5))
			if ds <= s_best:
				s_best = ds
				best_struct = st
	if best_enemy == null and best_struct == null and shielded_boss_fallback != null:
		best_enemy = shielded_boss_fallback

	_barrel_pitch = 0.24 if tower_id == "FLAK_TOWER" else 0.0
	var has_target := best_enemy != null or best_struct != null
	# 苏联磁暴线圈预攻击充能前摇（点亮原版 SSBaseDefenseAdvanced_Charge 缠绕电弧壳与顶端高压电球）
	if tower_id == "TESLA_COIL":
		if has_target:
			var charge_win := minf(0.85, float(spec.get("fire_interval", 1.35)) * 0.62)
			_charge_level = clampf(1.0 - fire_cooldown / maxf(0.15, charge_win), 0.0, 1.0)
			if fx_pool != null and _charge_level > 0.35:
				_charge_spark_cd -= dt
				if _charge_spark_cd <= 0.0:
					_charge_spark_cd = 0.16
					fx_pool.spawn_sparks_burst(get_muzzle_pos(), 3, Color(0.48, 0.78, 1.0), 2.2, 5.2, 0.22)
		else:
			_charge_level = maxf(0.0, _charge_level - dt * 2.8)
		if struct_3d != null:
			struct_3d.set_charge_level(_charge_level)

	if best_enemy != null:
		var target_center := best_enemy.get_center_pos()
		var flat := Vector3(target_center.x - global_position.x, 0.0, target_center.z - global_position.z)
		if flat.length_squared() > 0.01:
			turret_dir = flat.normalized()
		if struct_3d != null and struct_3d.has_split_pitch():
			var pivot_y := global_position.y + (model_height * 0.68 if tower_id == "FLAK_TOWER" else 1.45)
			var dy := target_center.y - pivot_y
			var hd := maxf(1.0, flat.length())
			var min_p := 0.0 if tower_id == "FLAK_TOWER" else -0.26
			var max_p := 1.05 if tower_id == "FLAK_TOWER" else 0.45
			_barrel_pitch = clampf(atan2(dy, hd), min_p, max_p)
		if struct_3d != null:
			struct_3d.update_pose(dt, turret_dir, _barrel_pitch)
		if fire_cooldown <= 0.0:
			fire_cooldown = float(spec.get("fire_interval", 0.45))
			_charge_level = 0.0
			var muzzle_pos := get_muzzle_pos()
			if struct_3d != null:
				struct_3d.set_charge_level(0.0)
				struct_3d.trigger_recoil(0.32 if tower_id == "FLAK_TOWER" else 0.26)
			Ra2Sfx.play(str(spec.get("sfx_fire", "SentryGunAttack")), Vector2.INF)
			fired_at_enemy.emit(self, muzzle_pos, best_enemy, base_dmg, style, warhead)
	elif best_struct != null:
		var target_center_s := best_struct.get_center_pos()
		var flat_s := Vector3(target_center_s.x - global_position.x, 0.0, target_center_s.z - global_position.z)
		if flat_s.length_squared() > 0.01:
			turret_dir = flat_s.normalized()
		if struct_3d != null and struct_3d.has_split_pitch():
			var pivot_ys := global_position.y + (model_height * 0.68 if tower_id == "FLAK_TOWER" else 1.45)
			var dys := target_center_s.y - pivot_ys
			var hds := maxf(1.0, flat_s.length())
			_barrel_pitch = clampf(atan2(dys, hds), -0.25, 0.45)
		if struct_3d != null:
			struct_3d.update_pose(dt, turret_dir, _barrel_pitch)
		if fire_cooldown <= 0.0:
			fire_cooldown = float(spec.get("fire_interval", 0.45))
			_charge_level = 0.0
			var muzzle_pos_s := get_muzzle_pos()
			if struct_3d != null:
				struct_3d.set_charge_level(0.0)
				struct_3d.trigger_recoil(0.32 if tower_id == "FLAK_TOWER" else 0.26)
			Ra2Sfx.play(str(spec.get("sfx_fire", "SentryGunAttack")), Vector2.INF)
			fired_at_structure.emit(self, muzzle_pos_s, best_struct, base_dmg, style, warhead)
	elif struct_3d != null:
		struct_3d.update_pose(dt, turret_dir, _barrel_pitch)
	return true
