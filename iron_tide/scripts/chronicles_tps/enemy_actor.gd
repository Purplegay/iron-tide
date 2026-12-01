class_name ChroniclesEnemyActor
extends CharacterBody3D
## 英雄列传纯正 RA2 敌军实体：
##   - 步兵与空军（E1 / DOG / GGI / JUMPJET / SNIPE / GHOST / CLEG / GHOST_BOSS）：
##       纯正 RA2 2× 高清细节 8 方向动态贴纸精灵（完整行走/架沙袋/开火/飞行/阵亡流畅原版动作）
##   - 装甲载具（FV / MTNK / MGTK / SREF）：
##       RA2 原版 .vxl/.hva 重烘真 3D 体素网格 + 独立 3D 旋转炮塔 + Layer 8 防穿模实体壳
##   - 完整接入原版红警2 护甲类型（armor_class）与弹头克制（warhead）

signal fired_hitscan(enemy: Node3D, from_pos: Vector3, target_pos: Vector3, damage: float, target_kind: String, weapon_style: String, target_node: Node3D, warhead: String)
signal fired_rocket(enemy: Node3D, from_pos: Vector3, dir: Vector3, damage: float, warhead: String)
signal fired_shell(enemy: Node3D, from_pos: Vector3, dir: Vector3, damage: float, warhead: String)
signal boss_phase_changed(enemy: Node3D, new_phase: int)
signal fired_boss_charge_beam(enemy: Node3D, from_pos: Vector3, target_pos: Vector3, damage: float, radius: float)
signal died(enemy: Node3D, kind: String, score: int)

const VEHICLE_SPAN_MAP := {
	"FV": 3.8,
	"MTNK": 4.5,
	"MGTK": 4.3,
	"SREF": 4.4,
	"PRISM_TITAN_BOSS": 8.2,
}

var kind: String = "E1"
var display_name: String = "美国大兵"
var spec: Dictionary = {}
var armor_class: String = "none"
var warhead: String = "SA"
var max_hp: float = 140.0
var hp: float = 140.0
var alive: bool = true
var airborne: bool = false
var is_boss: bool = false
var is_vehicle: bool = false
var attack_style: String = "bullet"
var hover_altitude: float = 0.0
var is_deployed: bool = false
var deploy_timer: float = 0.0
var fire_cooldown: float = 0.6
var fire_anim_timer: float = 0.0
var death_timer: float = 0.0
var knockback_vel: Vector3 = Vector3.ZERO
var facing_dir: Vector3 = Vector3(0, 0, 1)
var turret_dir: Vector3 = Vector3(0, 0, 1)
var strafe_sign: float = 1.0
var orbit_angle: float = 0.0
var aggro_player: bool = false
var guard_mode: bool = false
var home_pos: Vector3 = Vector3.ZERO
var guard_aggro_range: float = 30.0
var _stuck_timer: float = 0.0
var _detour_timer: float = 0.0
var _detour_sign: float = 1.0
var _visual_height: float = 1.85

# 第四幕多阶段终极 Boss（PRISM_TITAN_BOSS）专属蓄力主炮与三档难度差异化机制参数
var boss_phase: int = 1
var boss_charge_cooldown: float = 8.5
var boss_charge_timer: float = 0.0
var boss_charge_duration: float = 1.85
var boss_charge_duration_base: float = 1.85
var boss_skill_rate: float = 1.0
var boss_salvo_count: int = 2
var boss_charge_target: Vector3 = Vector3.ZERO
var boss_salvo_cooldown: float = 6.5
var boss_charge_orb: MeshInstance3D = null
var boss_halo_ring: MeshInstance3D = null
var _boss_laser_line: MeshInstance3D = null
var _boss_laser_mat: StandardMaterial3D = null

var vxl_model: ChroniclesVxl3D
var billboard: TpsRa2Billboard
var hp_bar_anchor: Node3D
var collider: CollisionShape3D

func setup(p_kind: String, spawn_pos: Vector3) -> void:
	kind = p_kind
	spec = ChroniclesCatalog.archetype(kind)
	display_name = str(spec.get("name", kind))
	armor_class = str(spec.get("armor", ChroniclesCombatRules.armor_for_unit(kind)))
	warhead = str(spec.get("warhead", _default_warhead(kind)))
	max_hp = float(spec.get("hp", 140.0))
	hp = max_hp
	airborne = bool(spec.get("airborne", false))
	is_boss = bool(spec.get("is_boss", false))
	is_vehicle = bool(spec.get("is_vehicle", false))
	attack_style = str(spec.get("attack_style", "bullet"))
	hover_altitude = float(spec.get("hover_altitude", 5.4)) if airborne else 0.0
	strafe_sign = -1.0 if randf() < 0.5 else 1.0
	orbit_angle = randf() * TAU
	# 光棱坦克与狙击手等远程火力进场立刻进入待射状态，防止尚未开出第一炮就被先手击毁
	if kind in ["SREF", "MGTK", "SNIPE", "PRISM_TITAN_BOSS"]:
		fire_cooldown = randf_range(0.22, 0.48)
	else:
		fire_cooldown = randf_range(0.35, 0.85)
	boss_phase = 1
	boss_charge_cooldown = 6.5
	boss_charge_timer = 0.0
	boss_salvo_cooldown = 5.0

	global_position = spawn_pos
	home_pos = spawn_pos
	_detour_sign = strafe_sign
	if airborne:
		global_position.y = hover_altitude

	collision_layer = 4
	collision_mask = 1 if not airborne else 0

	collider = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = float(spec.get("radius", 0.58))
	cap.height = float(spec.get("height", 1.85))
	collider.shape = cap
	collider.position = Vector3(0, cap.height * 0.5, 0)
	add_child(collider)

	var default_house_hex := str(spec.get("house_hex", "#57a8ff"))
	var house_hex := ChroniclesCatalog.enemy_house_hex(default_house_hex)
	var vxl_art := str(spec.get("vxl_art", kind))
	if is_vehicle and ChroniclesVxl3D.has_vxl_3d(vxl_art):
		vxl_model = ChroniclesVxl3D.new()
		vxl_model.name = "EnemyVxl3D"
		add_child(vxl_model)
		vxl_model.setup(vxl_art, house_hex, float(VEHICLE_SPAN_MAP.get(kind, 4.3)))
		_visual_height = vxl_model.get_head_height()
	else:
		billboard = TpsRa2Billboard.new()
		billboard.name = "Ra2Sprite"
		add_child(billboard)
		var base_art := str(spec.get("shp", "E1"))
		var vis_h := float(spec.get("scale", 1.72))
		billboard.setup(base_art, house_hex, vis_h, float(spec.get("radius", 0.55)) * 1.15)
		billboard.play("Fly" if airborne else "Walk", 10.0, true, true)
		if airborne:
			billboard.set_shadow_altitude(hover_altitude)
		_visual_height = billboard.visible_head_y

	if is_boss:
		var halo := MeshInstance3D.new()
		halo.name = "BossHaloRing"
		var tm := TorusMesh.new()
		tm.inner_radius = 4.2 if is_vehicle else 0.72
		tm.outer_radius = 4.65 if is_vehicle else 0.88
		halo.mesh = tm
		halo.position = Vector3(0.0, 0.12 if is_vehicle else 0.06, 0.0)
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.albedo_color = Color(1.0, 0.34, 0.22, 0.90)
		halo.material_override = hm
		add_child(halo)
		boss_halo_ring = halo

		if kind == "PRISM_TITAN_BOSS":
			boss_charge_orb = MeshInstance3D.new()
			boss_charge_orb.name = "BossPrismOrb"
			var sm := SphereMesh.new()
			sm.radius = 0.62
			sm.height = 1.24
			boss_charge_orb.mesh = sm
			boss_charge_orb.position = Vector3(0.0, _visual_height * 0.95 + 0.45, 0.0)
			var omat := StandardMaterial3D.new()
			omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			omat.albedo_color = Color(0.86, 0.96, 1.0)
			omat.emission_enabled = true
			omat.emission = Color(0.42, 0.86, 1.0)
			omat.emission_energy_multiplier = 4.2
			boss_charge_orb.material_override = omat
			add_child(boss_charge_orb)

			_boss_laser_line = MeshInstance3D.new()
			_boss_laser_line.name = "BossTelegraphLaser"
			var bm := BoxMesh.new()
			bm.size = Vector3(0.20, 0.20, 1.0)
			_boss_laser_line.mesh = bm
			_boss_laser_mat = StandardMaterial3D.new()
			_boss_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_boss_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_boss_laser_mat.albedo_color = Color(1.0, 0.28, 0.20, 0.82)
			_boss_laser_mat.emission_enabled = true
			_boss_laser_mat.emission = Color(1.0, 0.36, 0.22)
			_boss_laser_mat.emission_energy_multiplier = 4.5
			_boss_laser_line.material_override = _boss_laser_mat
			_boss_laser_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_boss_laser_line.visible = false
			add_child(_boss_laser_line)

	hp_bar_anchor = Node3D.new()
	hp_bar_anchor.name = "HpBar"
	hp_bar_anchor.position = Vector3(0.0, _visual_height + (0.65 if is_vehicle else 0.42), 0.0)
	add_child(hp_bar_anchor)

func _default_warhead(k: String) -> String:
	match k:
		"DOG": return "ParasiteDog"
		"GGI", "MTNK": return "AP"
		"FV": return "HE"
		"SNIPE", "GHOST", "GHOST_BOSS": return "HollowPoint"
		"MGTK": return "MirageWH"
		"SREF", "PRISM_TITAN_BOSS": return "CometWH"
		"CLEG": return "ChronoBeam"
		_: return "SA"

func get_muzzle_pos() -> Vector3:
	if kind == "PRISM_TITAN_BOSS":
		return global_position + Vector3(0.0, _visual_height * 0.95 + 0.45, 0.0)
	if kind == "SREF":
		return global_position + Vector3(0.0, _visual_height * 0.90 + 0.32, 0.0)
	return get_center_pos() + Vector3(0.0, 0.42 if is_vehicle else 0.15, 0.0)

## 当射击被高墙/沙袋等 3D 掩体阻挡时：退还大部分冷却并立刻横移绕出掩体露出炮口，杜绝光棱/坦克傻站墙后开不出炮
func handle_shot_blocked() -> void:
	if not alive or airborne:
		return
	fire_cooldown = minf(fire_cooldown, 0.45)
	if _detour_timer <= 0.0:
		_detour_sign = -_detour_sign if randf() < 0.45 else _detour_sign
		_detour_timer = 1.15
	if is_deployed:
		is_deployed = false

func boss_charge_ratio() -> float:
	if boss_charge_timer <= 0.0 or boss_charge_duration <= 0.01:
		return 0.0
	return clampf(1.0 - (boss_charge_timer / boss_charge_duration), 0.0, 1.0)

func boss_phase_title() -> String:
	if kind != "PRISM_TITAN_BOSS":
		return ""
	match boss_phase:
		1: return "阶段 I · 极昼光棱压制"
		2: return "阶段 II · 铁幕亲卫驰援"
		_: return "阶段 III · 极昼过载狂暴"

func refresh_house_color() -> void:
	var default_house_hex := str(spec.get("house_hex", "#57a8ff"))
	var col := ChroniclesCatalog.enemy_house_color(default_house_hex)
	if vxl_model != null:
		vxl_model.set_house_color(col)
	if billboard != null:
		billboard.set_house_color(col)

func get_center_pos() -> Vector3:
	return global_position + Vector3(0, _visual_height * 0.52, 0)

func get_head_bar_pos() -> Vector3:
	var off := (0.68 if is_vehicle else (0.50 if is_boss else 0.42))
	if is_deployed:
		return global_position + Vector3(0.0, _visual_height * 0.72 + 0.35, 0.0)
	return global_position + Vector3(0.0, _visual_height + off, 0.0)

func take_damage(amount: float, impulse: Vector3 = Vector3.ZERO) -> bool:
	if not alive or amount <= 0.0:
		return false
	aggro_player = true
	guard_mode = false
	hp = maxf(0.0, hp - amount)
	if vxl_model != null:
		vxl_model.trigger_hit_flash(0.14)
	if billboard != null:
		billboard.trigger_hit_flash(0.14)
	if impulse.length_squared() > 0.01:
		var kb_scale := 0.20 if is_vehicle else (0.35 if is_boss else 1.0)
		knockback_vel += impulse * kb_scale
		if is_deployed:
			is_deployed = false
	if hp <= 0.0:
		_die()
		return true
	if kind == "PRISM_TITAN_BOSS" and max_hp > 1.0:
		var ratio := hp / max_hp
		var next_p := 3 if ratio <= 0.33 else (2 if ratio <= 0.66 else 1)
		if next_p > boss_phase:
			boss_phase = next_p
			boss_phase_changed.emit(self, boss_phase)
	return false

func _die() -> void:
	alive = false
	is_deployed = false
	boss_charge_timer = 0.0
	if is_instance_valid(_boss_laser_line):
		_boss_laser_line.visible = false
	death_timer = 1.45 if is_boss else (1.15 if is_vehicle else 1.65)
	if collider != null:
		collider.disabled = true
	if vxl_model != null:
		vxl_model.set_burnt(0.88)
		vxl_model.set_solid_collider_enabled(false)
	var die_sfx := str(spec.get("sfx_die", "GIDie"))
	if not die_sfx.is_empty():
		Ra2Sfx.play(die_sfx, Vector2.INF)
	if billboard != null:
		billboard.play("AirDeathStart" if airborne else "Die1", 11.0, false, true)
	died.emit(self, kind, int(spec.get("score", 100)))

func step_ai(
	dt: float,
	player_pos: Vector3,
	player_alive: bool,
	radio_pos: Vector3,
	camera_pos: Vector3,
	has_radio_target: bool = true,
	friendly_targets: Array = []
) -> void:
	if not alive:
		death_timer -= dt
		if airborne and global_position.y > 0.15:
			global_position.y = maxf(0.0, global_position.y - dt * 8.5)
			if billboard != null:
				billboard.set_shadow_altitude(global_position.y)
		if billboard != null:
			billboard.set_alpha(clampf(death_timer / 0.6, 0.0, 1.0))
			billboard.update_visual(dt, facing_dir, camera_pos)
		if vxl_model != null:
			vxl_model.set_alpha(clampf(death_timer / 0.65, 0.0, 1.0))
			vxl_model.update_pose(dt, facing_dir, turret_dir)
		if death_timer <= 0.0:
			queue_free()
		return

	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - dt)
	if fire_anim_timer > 0.0:
		fire_anim_timer = maxf(0.0, fire_anim_timer - dt)

	# 目标选择（严格尊重原版克制：军犬不咬坦克/建筑，狙击/海豹不优先打坦克）
	var dist_player := global_position.distance_to(player_pos)
	var dist_radio := global_position.distance_to(radio_pos)
	if guard_mode:
		var triggered_guard := (player_alive and dist_player <= guard_aggro_range)
		if not triggered_guard:
			for ft_chk_raw in friendly_targets:
				var ft_chk: Dictionary = ft_chk_raw
				var fn_chk: Node3D = ft_chk.get("node", null)
				if is_instance_valid(fn_chk):
					var fpos_chk: Vector3 = ft_chk.get("pos", fn_chk.global_position)
					if global_position.distance_to(fpos_chk) <= guard_aggro_range:
						triggered_guard = true
						break
		if triggered_guard:
			guard_mode = false
		else:
			# 基地纵深驻防警戒：保持在防区附近朝向南侧来敌待命，不提前无脑冲出老巢
			var to_home := Vector3(home_pos.x - global_position.x, 0.0, home_pos.z - global_position.z)
			var idle_vel := Vector3.ZERO
			if to_home.length() > 2.0:
				idle_vel = to_home.normalized() * (float(spec.get("speed", 3.5)) * 0.55)
				facing_dir = to_home.normalized()
			else:
				facing_dir = Vector3(0.0, 0.0, 1.0)
			turret_dir = facing_dir
			velocity.x = idle_vel.x + knockback_vel.x
			velocity.z = idle_vel.z + knockback_vel.z
			velocity.y = 0.0 if is_on_floor() else (velocity.y - 20.0 * dt)
			move_and_slide()
			knockback_vel = knockback_vel.lerp(Vector3.ZERO, minf(1.0, dt * 8.0))
			if vxl_model != null:
				vxl_model.update_pose(dt, facing_dir, turret_dir)
			elif billboard != null:
				billboard.play("Walk" if idle_vel.length_squared() > 0.15 else "Guard", 9.0, true)
				billboard.update_visual(dt, facing_dir, camera_pos)
			return

	var can_hurt_radio := ChroniclesCombatRules.can_warhead_hurt(warhead, "steel", false)
	var target_pos := radio_pos if (has_radio_target and can_hurt_radio) else player_pos
	var target_kind := "radio" if (has_radio_target and can_hurt_radio) else "player"
	var target_node: Node3D = null

	var focus_player := player_alive and (
		not has_radio_target
		or not can_hurt_radio
		or is_boss
		or aggro_player
		or bool(spec.get("melee", false))
		or dist_player <= maxf(26.0, float(spec.get("attack_range", 26.0)))
		or dist_player <= dist_radio + 5.0
	)
	if focus_player:
		target_pos = player_pos
		target_kind = "player"

	var best_friendly_dist := (dist_player if target_kind == "player" else dist_radio) - 2.5
	for ft_raw in friendly_targets:
		var ft: Dictionary = ft_raw
		var fnode: Node3D = ft.get("node", null)
		if not is_instance_valid(fnode):
			continue
		var f_armor := str(ft.get("armor", "steel"))
		if not ChroniclesCombatRules.can_warhead_hurt(warhead, f_armor, false):
			continue
		var fpos: Vector3 = ft.get("pos", fnode.global_position)
		var fd := global_position.distance_to(fpos)
		if fd < best_friendly_dist and fd <= float(spec.get("attack_range", 24.0)) + 4.0:
			best_friendly_dist = fd
			target_pos = fpos
			target_kind = str(ft.get("kind", "defense"))
			target_node = fnode

	var to_target := target_pos - global_position
	var horiz := Vector3(to_target.x, 0.0, to_target.z)
	var horiz_dist := horiz.length()
	if horiz_dist > 0.05:
		turret_dir = horiz / horiz_dist
		if not is_vehicle or horiz_dist > float(spec.get("preferred_range", 14.0)):
			facing_dir = turret_dir

	var atk_range := float(spec.get("attack_range", 22.0))
	var pref_range := float(spec.get("preferred_range", 13.0))
	var move_spd := float(spec.get("speed", 3.5))

	if bool(spec.get("can_deploy", false)):
		deploy_timer -= dt
		if is_deployed:
			if deploy_timer <= 0.0 or horiz_dist > atk_range * 1.15:
				is_deployed = false
				deploy_timer = randf_range(4.0, 6.5)
		elif deploy_timer <= 0.0 and horiz_dist <= atk_range * 0.88 and horiz_dist >= 5.5:
			is_deployed = true
			deploy_timer = randf_range(3.8, 5.5)
			Ra2Sfx.play(str(spec.get("sfx_deploy", "GIDeploy")), Vector2.INF)

	var desired_vel := Vector3.ZERO
	if airborne:
		orbit_angle += dt * 0.72 * strafe_sign
		var orbit_target := Vector3(
			target_pos.x + cos(orbit_angle) * pref_range,
			hover_altitude + sin(orbit_angle * 2.0) * 0.55,
			target_pos.z + sin(orbit_angle) * pref_range
		)
		var delta_air := orbit_target - global_position
		if delta_air.length() > 0.3:
			desired_vel = delta_air.normalized() * move_spd
		global_position += (desired_vel + knockback_vel) * dt
		global_position.y = clampf(global_position.y, 4.0, 7.4)
		if billboard != null:
			billboard.set_shadow_altitude(global_position.y)
	else:
		if _detour_timer > 0.0:
			_detour_timer = maxf(0.0, _detour_timer - dt)
		if not is_deployed:
			if horiz_dist > pref_range:
				var adv_dir := turret_dir
				if _detour_timer > 0.0:
					var side_detour := Vector3(-turret_dir.z, 0.0, turret_dir.x) * _detour_sign
					adv_dir = (turret_dir * 0.35 + side_detour * 0.94).normalized()
				desired_vel = adv_dir * move_spd
			elif not bool(spec.get("melee", false)) and horiz_dist < pref_range * 0.45:
				desired_vel = -turret_dir * (move_spd * 0.55)
			elif not bool(spec.get("melee", false)):
				var side := Vector3(-turret_dir.z, 0.0, turret_dir.x) * strafe_sign
				desired_vel = side * (move_spd * 0.42)
		if desired_vel.length_squared() > 0.08:
			facing_dir = Vector3(desired_vel.x, 0.0, desired_vel.z).normalized()
		var prev_xz := Vector2(global_position.x, global_position.z)
		velocity.x = desired_vel.x + knockback_vel.x
		velocity.z = desired_vel.z + knockback_vel.z
		velocity.y = 0.0 if is_on_floor() else (velocity.y - 20.0 * dt)
		move_and_slide()
		# 地面绕障检测：撞到建筑/围墙/沙袋导致前进受阻时自动切向绕行，避免敌军永远卡在老巢里
		if not is_deployed and desired_vel.length_squared() > 0.36 and dt > 0.001:
			var moved_xz := Vector2(global_position.x, global_position.z).distance_to(prev_xz)
			var expected_xz := Vector2(desired_vel.x, desired_vel.z).length() * dt
			if is_on_wall() or moved_xz < expected_xz * 0.28:
				_stuck_timer += dt
				if _stuck_timer >= 0.35:
					_stuck_timer = 0.0
					if _detour_timer > 0.0:
						_detour_sign = -_detour_sign
					_detour_timer = 1.05
			else:
				_stuck_timer = maxf(0.0, _stuck_timer - dt * 1.5)

	knockback_vel = knockback_vel.lerp(Vector3.ZERO, minf(1.0, dt * 8.0))

	# 第四幕终极 Boss「极昼审裁者」专属三阶段聚能光棱主炮 + 重炮齐射循环
	if kind == "PRISM_TITAN_BOSS":
		if is_instance_valid(boss_halo_ring):
			boss_halo_ring.rotation.y += dt * (1.2 + float(boss_phase) * 0.9)
		if is_instance_valid(boss_charge_orb):
			var orb_s := 1.0 + (boss_charge_ratio() * 0.95 if boss_charge_timer > 0.0 else sin(Time.get_ticks_msec() * 0.006) * 0.10)
			boss_charge_orb.scale = Vector3.ONE * orb_s
		if boss_charge_timer > 0.0:
			boss_charge_timer -= dt
			boss_charge_target = target_pos + Vector3(0.0, 1.05, 0.0)
			var b_origin := get_muzzle_pos()
			if is_instance_valid(_boss_laser_line):
				var delta_b := boss_charge_target - b_origin
				var blen := maxf(0.5, delta_b.length())
				_boss_laser_line.visible = true
				_boss_laser_line.global_position = b_origin + delta_b * 0.5
				var up_r := Vector3.RIGHT if absf(delta_b.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
				_boss_laser_line.look_at(boss_charge_target, up_r)
				var prog := boss_charge_ratio()
				var bw := lerpf(0.08, 0.34, prog)
				_boss_laser_line.scale = Vector3(bw, bw, blen)
				if _boss_laser_mat != null:
					var flash := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.028))
					_boss_laser_mat.albedo_color = Color(1.0, lerpf(0.75, 0.18, prog), lerpf(0.92, 0.14, prog), flash)
			if boss_charge_timer <= 0.0:
				if is_instance_valid(_boss_laser_line):
					_boss_laser_line.visible = false
				var beam_dmg := float(spec.get("charge_beam_damage", 42.0)) * (1.15 if boss_phase >= 3 else 1.0)
				if vxl_model != null:
					vxl_model.trigger_recoil(0.35)
				Ra2Sfx.play("PrismTowerAttack", Vector2.INF)
				fired_boss_charge_beam.emit(self, b_origin, boss_charge_target, beam_dmg, 4.4)
				var base_cd := 6.8 if boss_phase >= 3 else (8.4 if boss_phase == 2 else 10.0)
				boss_charge_cooldown = base_cd / maxf(0.5, boss_skill_rate)
				fire_cooldown = maxf(fire_cooldown, 1.3)
		else:
			if is_instance_valid(_boss_laser_line):
				_boss_laser_line.visible = false
			if boss_charge_cooldown > 0.0:
				boss_charge_cooldown = maxf(0.0, boss_charge_cooldown - dt)
			elif horiz_dist <= atk_range * 1.05:
				boss_charge_duration = maxf(1.0, boss_charge_duration_base * (0.85 if boss_phase >= 3 else 1.0))
				boss_charge_timer = boss_charge_duration
				boss_charge_target = target_pos + Vector3(0.0, 1.05, 0.0)
				Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)

		# P2/P3 阶段按难度分级触发重炮齐射（一档单发 / 二档双发 / 三档三连齐射），真正体现三档机制差异
		if boss_phase >= 2 and boss_charge_timer <= 0.0:
			boss_salvo_cooldown -= dt
			if boss_salvo_cooldown <= 0.0 and horiz_dist <= atk_range:
				boss_salvo_cooldown = (6.0 if boss_phase >= 3 else 8.0) / maxf(0.5, boss_skill_rate)
				var s_origin := get_muzzle_pos()
				var base_aim := (target_pos + Vector3(0.0, 1.0, 0.0) - s_origin).normalized()
				var right_a := Vector3(-base_aim.z, 0.0, base_aim.x).normalized()
				var spread_list: Array = [0.0] if boss_salvo_count <= 1 else ([-0.10, 0.10] if boss_salvo_count == 2 else [-0.15, 0.0, 0.15])
				for sp_off in spread_list:
					var sdir := (base_aim + right_a * float(sp_off)).normalized()
					fired_shell.emit(self, s_origin, sdir, 18.0, "AP")
				Ra2Sfx.play("GrizzlyTankAttack", Vector2.INF)

	if horiz_dist <= atk_range and fire_cooldown <= 0.0 and boss_charge_timer <= 0.0:
		var interval := float(spec.get("deploy_fire_interval", 0.56)) if is_deployed else float(spec.get("fire_interval", 1.0))
		if kind == "PRISM_TITAN_BOSS":
			interval *= (0.76 if boss_phase >= 3 else (0.88 if boss_phase == 2 else 1.0)) / maxf(0.6, boss_skill_rate)
		var dmg := float(spec.get("deploy_damage", 8.5)) if is_deployed else float(spec.get("damage", 9.0))
		fire_cooldown = interval * randf_range(0.88, 1.12)
		fire_anim_timer = 0.32
		var sfx := str(spec.get("sfx_fire_deployed", "GIAttackDeployed")) if is_deployed else str(spec.get("sfx_fire", "GIAttack"))
		if not sfx.is_empty():
			Ra2Sfx.play(sfx, Vector2.INF)
		if vxl_model != null:
			vxl_model.trigger_recoil(0.22)
		var origin := get_muzzle_pos()
		var aim_pos := target_pos + Vector3(0, 1.05, 0)
		if attack_style == "rocket" or bool(spec.get("rocket", false)):
			var rdir := (aim_pos - origin).normalized()
			fired_rocket.emit(self, origin, rdir, dmg, warhead)
		elif attack_style == "cannon":
			var sdir := (aim_pos - origin).normalized()
			fired_shell.emit(self, origin, sdir, dmg, warhead)
		else:
			fired_hitscan.emit(self, origin, aim_pos, dmg, target_kind, attack_style, target_node, warhead)

	if vxl_model != null:
		vxl_model.update_pose(dt, facing_dir, turret_dir)
	elif billboard != null:
		var anim := "Guard"
		if airborne:
			anim = "FireFly" if fire_anim_timer > 0.0 else "Fly"
		elif is_deployed:
			anim = "DeployedFire" if fire_anim_timer > 0.0 else "Deployed"
		elif fire_anim_timer > 0.0:
			anim = "FireUp"
		elif desired_vel.length_squared() > 0.15:
			anim = "Walk"
		billboard.play(anim, 11.0 if anim == "Walk" or anim == "Fly" else 9.0, true)
		billboard.update_visual(dt, facing_dir, camera_pos)
