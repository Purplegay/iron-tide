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
signal boss_danmaku_orb_requested(enemy: Node3D, origin: Vector3, velocity: Vector3, radius: float, color: Color, damage: float, ttl: float, style: String)
signal boss_hazard_requested(enemy: Node3D, pos: Vector3, radius: float, warning_dur: float, damage: float, color: Color)
signal boss_shockwave_requested(enemy: Node3D, origin: Vector3, max_radius: float, speed: float, ring_height: float, damage: float, color: Color, variant: String)
signal boss_sweep_tick(enemy: Node3D, from_pos: Vector3, aim_dir: Vector3, max_range: float, damage: float)
signal boss_purge_wave_requested(enemy: Node3D, origin: Vector3, ally_damage: float, tower_damage: float, player_damage: float)
signal boss_summon_squad_requested(enemy: Node3D, count: int, boss_phase: int)
signal boss_split_orb_requested(enemy: Node3D, origin: Vector3, velocity: Vector3, radius: float, color: Color, damage: float, ttl: float, style: String, split_after: float, split_count: int)
signal boss_future_charge_requested(enemy: Node3D, pos: Vector3, max_radius: float, duration: float, color: Color)
signal boss_cross_laser_tick(enemy: Node3D, from_pos: Vector3, aim_dir: Vector3, max_range: float, damage: float)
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

# 第四幕双血条二阶段终极 Boss（PRISM_TITAN_BOSS）专属护盾、二阶段觉醒重置、自主 AI 招式状态机与三档难度参数
var boss_form: int = 1                     # 1=第一管血（全军围攻+清兵产兵）；2=第二管血（血条重置·二阶段觉醒1v1荣耀单挑+全新起义招式）
var boss_bars_total: int = 2
var boss_phase: int = 1                    # 1=一阶段；2=二阶段觉醒 1v1；3=二阶段半血终极过载（仍为 1v1）
var boss_phase2_max_hp: float = 16500.0
var boss_invulnerable: bool = false
var boss_shielded: bool = false
var boss_duel_1v1: bool = false
var boss_p2_ratio: float = 0.0
var boss_p3_ratio: float = 0.50
var boss_purge_interval: float = 18.0
var boss_summon_interval: float = 24.0
var boss_purge_cd: float = 8.0
var boss_summon_cd: float = 14.0
var boss_ally_reinforce_count: int = 0
var boss_player_tower_count: int = 0
var boss_cross_center_yaw: float = 0.0
var boss_fission_origin: Vector3 = Vector3.ZERO
var boss_fission_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var boss_fission_step: int = 0
var boss_charge_cooldown: float = 8.5
var boss_charge_timer: float = 0.0
var boss_charge_duration: float = 1.85
var boss_charge_duration_base: float = 1.85
var boss_hazard_warning_base: float = 1.48
var boss_danmaku_density: float = 1.0
var boss_skill_rate: float = 1.0
var boss_salvo_count: int = 2
var boss_charge_target: Vector3 = Vector3.ZERO
var boss_charge_locked: bool = false
var boss_charge_lock_marker_sent: bool = false
var boss_salvo_cooldown: float = 6.5

var boss_ai_state: String = "recover"     # "recover" | "telegraph" | "active"
var boss_current_skill: String = ""       # "danmaku_fan" | "orbital_strike" | "danmaku_spiral" | "shockwave_ring" | "locked_beam" | "prism_sweep"
var boss_last_skill: String = ""
var boss_skill_index: int = 0
var boss_state_timer: float = 1.6
var boss_state_duration: float = 1.6
var boss_sub_timer: float = 0.0
var boss_burst_left: int = 0
var boss_spiral_angle: float = 0.0
var boss_sweep_start_yaw: float = 0.0
var boss_sweep_end_yaw: float = 0.0
var boss_strafe_flip_timer: float = 3.2
var _boss_prev_target_pos: Vector3 = Vector3.INF
var _boss_target_vel_est: Vector3 = Vector3.ZERO

var boss_charge_orb: MeshInstance3D = null
var _boss_charge_mat: Material = null
var _boss_charge_base_scale: float = 1.0
var boss_halo_ring: MeshInstance3D = null
var boss_shield_dome: MeshInstance3D = null
var _boss_shield_mat: Material = null
var _boss_shield_base_scale: Vector3 = Vector3.ONE
var _boss_shield_hit_flash: float = 0.0
var _boss_fx_age: float = 0.0
var _boss_laser_line: MeshInstance3D = null
var _boss_laser_mat: StandardMaterial3D = null
var _boss_lock_ring: MeshInstance3D = null
var _boss_lock_ring_mat: StandardMaterial3D = null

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
	boss_shielded = false
	boss_charge_cooldown = 6.5
	boss_charge_timer = 0.0
	boss_charge_locked = false
	boss_salvo_cooldown = 5.0
	boss_ai_state = "recover"
	boss_current_skill = ""
	boss_last_skill = ""
	boss_skill_index = 0
	boss_state_timer = 1.45
	boss_state_duration = 1.45
	boss_sub_timer = 0.0
	boss_burst_left = 0
	boss_spiral_angle = 0.0
	boss_strafe_flip_timer = randf_range(2.6, 4.4)
	_boss_prev_target_pos = Vector3.INF
	_boss_target_vel_est = Vector3.ZERO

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
			var neutron_asset := ChroniclesFxPool.load_uprising_fx_asset("neutron")
			boss_charge_orb = MeshInstance3D.new()
			boss_charge_orb.name = "BossPrismOrb"
			boss_charge_orb.position = Vector3(0.0, _visual_height * 0.95 + 0.45, 0.0)
			boss_charge_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not neutron_asset.is_empty() and neutron_asset.get("mesh") is ArrayMesh:
				boss_charge_orb.mesh = neutron_asset.get("mesh") as ArrayMesh
				_boss_charge_base_scale = 0.82 / 13.612405
				boss_charge_orb.scale = Vector3.ONE * _boss_charge_base_scale
				_boss_charge_mat = ChroniclesFxPool.create_uprising_fx_material("neutron", Color(0.42, 0.88, 1.0), 0.72)
				boss_charge_orb.material_override = _boss_charge_mat
			else:
				var sm := SphereMesh.new()
				sm.radius = 0.62
				sm.height = 1.24
				boss_charge_orb.mesh = sm
				_boss_charge_base_scale = 1.0
				var omat := StandardMaterial3D.new()
				omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				omat.albedo_color = Color(0.86, 0.96, 1.0)
				omat.emission_enabled = true
				omat.emission = Color(0.42, 0.86, 1.0)
				omat.emission_energy_multiplier = 4.2
				_boss_charge_mat = omat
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

			boss_shield_dome = MeshInstance3D.new()
			boss_shield_dome.name = "BossPrismShieldDome"
			boss_shield_dome.position = Vector3(0.0, 2.4, 0.0)
			boss_shield_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not neutron_asset.is_empty() and neutron_asset.get("mesh") is ArrayMesh:
				# 采用《红警3：起义时刻》未来坦克原版 3D 中子电弧护盾罩（fxshield.fx 菲涅尔扭曲流光）
				boss_shield_dome.mesh = neutron_asset.get("mesh") as ArrayMesh
				boss_shield_dome.scale = Vector3(4.95 / 13.612405, 4.35 / 13.612405, 4.95 / 13.612405)
				_boss_shield_mat = ChroniclesFxPool.create_uprising_fx_material("neutron", Color(0.36, 0.86, 1.0), 0.56)
				boss_shield_dome.material_override = _boss_shield_mat
			else:
				var sd_m := SphereMesh.new()
				sd_m.radius = 4.95
				sd_m.height = 8.4
				sd_m.radial_segments = 24
				sd_m.rings = 14
				boss_shield_dome.mesh = sd_m
				var sm_fb := StandardMaterial3D.new()
				sm_fb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				sm_fb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				sm_fb.albedo_color = Color(0.32, 0.84, 1.0, 0.24)
				sm_fb.emission_enabled = true
				sm_fb.emission = Color(0.38, 0.88, 1.0)
				sm_fb.emission_energy_multiplier = 2.0
				sm_fb.cull_mode = BaseMaterial3D.CULL_DISABLED
				_boss_shield_mat = sm_fb
				boss_shield_dome.material_override = sm_fb
			boss_shield_dome.visible = false
			_boss_shield_base_scale = boss_shield_dome.scale
			add_child(boss_shield_dome)

			_boss_lock_ring = MeshInstance3D.new()
			_boss_lock_ring.name = "BossBeamLockRing"
			var lrm := TorusMesh.new()
			lrm.inner_radius = 3.85
			lrm.outer_radius = 4.25
			lrm.rings = 28
			lrm.ring_segments = 8
			_boss_lock_ring.mesh = lrm
			_boss_lock_ring.top_level = true
			_boss_lock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_boss_lock_ring_mat = StandardMaterial3D.new()
			_boss_lock_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_boss_lock_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_boss_lock_ring_mat.albedo_color = Color(1.0, 0.34, 0.20, 0.88)
			_boss_lock_ring_mat.emission_enabled = true
			_boss_lock_ring_mat.emission = Color(1.0, 0.32, 0.18)
			_boss_lock_ring_mat.emission_energy_multiplier = 3.2
			_boss_lock_ring.material_override = _boss_lock_ring_mat
			_boss_lock_ring.visible = false
			add_child(_boss_lock_ring)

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

func set_boss_shielded(active: bool) -> void:
	if kind != "PRISM_TITAN_BOSS":
		return
	var was_shielded := boss_shielded
	boss_shielded = active
	if is_instance_valid(boss_shield_dome):
		boss_shield_dome.visible = active and alive
	if was_shielded and not active and alive:
		# 周围充能塔全毁 -> 护盾崩解，立即切入高燃独立 Boss 决战节奏
		boss_ai_state = "recover"
		boss_current_skill = ""
		boss_state_timer = 1.05
		boss_state_duration = 1.05
		boss_charge_timer = 0.0
		boss_charge_locked = false
		if is_instance_valid(_boss_laser_line):
			_boss_laser_line.visible = false
		if is_instance_valid(_boss_lock_ring):
			_boss_lock_ring.visible = false

func boss_charge_ratio() -> float:
	if kind != "PRISM_TITAN_BOSS":
		return 0.0
	if boss_ai_state == "telegraph" and boss_state_duration > 0.01:
		return clampf(1.0 - (boss_state_timer / boss_state_duration), 0.0, 1.0)
	if boss_ai_state == "active" and boss_current_skill in ["danmaku_spiral", "prism_sweep"] and boss_state_duration > 0.01:
		return clampf(boss_state_timer / boss_state_duration, 0.0, 1.0)
	if boss_charge_timer > 0.0 and boss_charge_duration > 0.01:
		return clampf(1.0 - (boss_charge_timer / boss_charge_duration), 0.0, 1.0)
	return 0.0

func boss_telegraph_text() -> String:
	if kind != "PRISM_TITAN_BOSS" or not alive:
		return ""
	if boss_ai_state == "intermission" or boss_invulnerable:
		return "⚡ 二阶段中子核心觉醒重燃 —— 血条重置 100%，1v1 单挑结界正在闭合！"
	if boss_ai_state == "telegraph":
		match boss_current_skill:
			"danmaku_fan":
				return "⚠ 光棱扇形弹幕聚能 —— 穿缝走位 / 掩体遮挡！"
			"orbital_strike":
				return "⚠ 定点危机 · 天基光棱轰炸阵锁定 —— 速离地面红圈！"
			"danmaku_spiral":
				return "⚠ 3D 东方螺旋弹幕展开 —— 走位穿缝 / 滑铲 / [Alt/V] 翻滚穿弹！"
			"shockwave_ring":
				return "⚠ 极昼脉冲光环蓄能 —— 按 [Space] 起跳 或 [Alt/V] 翻滚越波！"
			"locked_beam":
				if boss_charge_locked:
					return "🔥 主炮落点已锁定！立刻横移 / 翻滚离开红圈或躲重钢掩体！"
				return "⚠ 极昼光棱主炮充能锁定中 —— 准备横向闪避或掩体遮挡！"
			"prism_sweep":
				return "⚠ 极昼横扫光束即将启动 —— 躲重钢掩体或抓准时机 [Alt/V] 翻滚穿束！"
			"purge_wave":
				return "⚡ 极昼歼灭清扫聚能 —— Boss 即将一波清空我方增援小兵，主角按 [Space] 跳波躲避！"
			"summon_squad":
				return "📡 极昼空降征召 —— Boss 正在召唤盟军精锐小兵，击杀可赚取丰厚战地补给！"
			"uprising_future_barrage":
				return "⚠【起义未来科技】环刃中子分裂母弹蓄能 —— 预判半空 360° 星芒裂变走位！"
			"uprising_cross_lasers":
				return "⚠【起义未来科技】四向十字离子光刃蓄能 —— 绕转走位 / [Alt/V] 翻滚穿束！" if boss_phase >= 3 else "⚠【起义未来科技】双联剪刀切割激光蓄能 —— [Alt/V] 翻滚穿束躲避！"
			"uprising_emp_ring_combo":
				return "⚠【起义高压电弧】快慢连环 EMP 冲击波 —— 连续按 [Space] 节奏跳波！"
			"uprising_proton_fission":
				return "⚠【起义质子撞击炮】连锁裂变轰炸走廊 —— 横切冲刺脱离紫红光柱轨迹！"
			"uprising_neutron_overload":
				return "⚠【起义未来科技】中子聚能花瓣万花筒 —— 立体双层摆动弹幕，滑铲/翻滚穿缝！"
	elif boss_ai_state == "active":
		match boss_current_skill:
			"danmaku_spiral":
				return "✦ 3D 螺旋弹幕释放中 —— 保持侧移穿缝，抓停火窗口反击！"
			"prism_sweep":
				return "🔥 极昼光束横扫中 —— 掩体规避或 [Alt/V] 无敌翻滚穿束！"
			"uprising_future_barrage":
				return "✦ 起义环刃中子分裂弹幕 —— 留神半空 360° 星芒裂变！"
			"uprising_cross_lasers":
				return "✦ 起义离子切割光刃旋转中 —— 顺向绕转或 [Alt/V] 翻滚穿束！"
			"uprising_emp_ring_combo":
				return "✦ 起义 EMP 电弧风暴连环 —— 连续 [Space] 跳波触发完美闪避！"
			"uprising_proton_fission":
				return "✦ 起义质子裂变光柱连锁引爆 —— 横移脱离红圈！"
			"uprising_neutron_overload":
				return "✦ 起义中子花瓣万花筒全开 —— 闪避回弹 +12 发并触发破甲反击！"
	return ""

func boss_phase_title() -> String:
	if kind != "PRISM_TITAN_BOSS":
		return ""
	if boss_shielded:
		return "一阶段 [1/2] · 充能护盾态（先拆塔）"
	if boss_ai_state == "intermission" or boss_invulnerable:
		return "二阶段觉醒过场 · 血条重置中"
	if boss_form >= 2:
		return "二阶段 [2/2] · 终极过载 1v1（艾琳娜·沃斯）" if boss_phase >= 3 else "二阶段 [2/2] · 觉醒 1v1 荣耀单挑（艾琳娜·沃斯）"
	return "一阶段 [1/2] · 全军围攻狂暴" if (max_hp > 1.0 and hp / max_hp <= 0.50) else "一阶段 [1/2] · 全军围攻（清兵 / 征召）"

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

func trigger_shield_hit_flash(strength: float = 1.0) -> void:
	_boss_shield_hit_flash = clampf(maxf(_boss_shield_hit_flash, strength), 0.0, 1.5)

func take_damage(amount: float, impulse: Vector3 = Vector3.ZERO) -> bool:
	if not alive or amount <= 0.0:
		return false
	if boss_invulnerable:
		trigger_shield_hit_flash(1.2)
		return false
	if boss_shielded:
		trigger_shield_hit_flash(1.0)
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
	# 第四幕终极 Boss 双血条二阶段觉醒机制：一阶段第一管血打空时不死，进入无敌过场对话并重置满第二管血开启全新招式 1v1！
	if kind == "PRISM_TITAN_BOSS" and boss_form == 1 and hp <= 0.0:
		hp = 1.0
		boss_invulnerable = true
		boss_shielded = false
		boss_form = 2
		boss_phase = 2
		boss_duel_1v1 = true
		boss_ai_state = "intermission"
		boss_current_skill = ""
		boss_last_skill = ""
		boss_skill_index = 0
		boss_charge_timer = 0.0
		boss_charge_locked = false
		if is_instance_valid(_boss_laser_line):
			_boss_laser_line.visible = false
		if is_instance_valid(_boss_lock_ring):
			_boss_lock_ring.visible = false
		if is_instance_valid(boss_shield_dome):
			boss_shield_dome.visible = false
		boss_phase_changed.emit(self, 2)
		return false
	if hp <= 0.0:
		_die()
		return true
	# 二阶段觉醒态血条跌破 50% 时进入终极过载狂暴（保持 1v1 荣耀单挑并升级四向光刃与高频连招）
	if kind == "PRISM_TITAN_BOSS" and boss_form >= 2 and max_hp > 1.0:
		var ratio2 := hp / max_hp
		if ratio2 <= boss_p3_ratio and boss_phase < 3:
			boss_phase = 3
			boss_duel_1v1 = true
			boss_phase_changed.emit(self, 3)
	return false

## 二阶段过场对话结束：正式满血重置第二管血条并解除无敌开始新一轮起义融合招式
func finish_boss_intermission() -> void:
	if kind != "PRISM_TITAN_BOSS" or not alive:
		return
	boss_form = 2
	boss_phase = maxi(2, boss_phase)
	boss_duel_1v1 = true
	boss_invulnerable = false
	max_hp = maxf(1000.0, boss_phase2_max_hp)
	hp = max_hp
	boss_ai_state = "recover"
	boss_current_skill = ""
	boss_state_duration = 0.85
	boss_state_timer = 0.85
	if vxl_model != null:
		# 二阶段仍保持与敌方军团统一的阵营涂装，避免与玩家自选色（如虫群紫）撞色
		vxl_model.set_house_color(ChroniclesCatalog.enemy_house_color(str(spec.get("house_hex", "#57a8ff"))))

func _die() -> void:
	alive = false
	is_deployed = false
	boss_shielded = false
	boss_charge_timer = 0.0
	boss_charge_locked = false
	boss_ai_state = "recover"
	boss_current_skill = ""
	if is_instance_valid(_boss_laser_line):
		_boss_laser_line.visible = false
	if is_instance_valid(_boss_lock_ring):
		_boss_lock_ring.visible = false
	if is_instance_valid(boss_shield_dome):
		boss_shield_dome.visible = false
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
			if kind == "PRISM_TITAN_BOSS":
				desired_vel = _compute_boss_movement(dt, target_pos, turret_dir, horiz_dist, move_spd)
			elif horiz_dist > pref_range:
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

	# 第四幕终极 Boss「极昼审裁者」自主 AI 战术状态机（彻底取消必中 hitscan，全部改为可躲避 3D 东方弹幕 / 定点红圈 / 跳跃光环 / 锁点主炮 / 横扫激光）
	if kind == "PRISM_TITAN_BOSS":
		_step_prism_titan_ai(dt, target_pos, horiz_dist, atk_range)

	if kind != "PRISM_TITAN_BOSS" and horiz_dist <= atk_range and fire_cooldown <= 0.0 and boss_charge_timer <= 0.0:
		var interval := float(spec.get("deploy_fire_interval", 0.56)) if is_deployed else float(spec.get("fire_interval", 1.0))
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

## 第四幕 Boss 自主战术机动：根据距离拉扯/环绕/变向，施放大招时稳姿便于玩家读招，软限位在冰港广场
func _compute_boss_movement(dt: float, _target_pos: Vector3, aim_flat: Vector3, horiz_dist: float, move_spd: float) -> Vector3:
	if boss_ai_state == "intermission" or boss_invulnerable:
		return Vector3.ZERO
	boss_strafe_flip_timer -= dt
	if boss_strafe_flip_timer <= 0.0:
		boss_strafe_flip_timer = randf_range(2.6, 4.2) if boss_form >= 2 else randf_range(2.8, 4.6)
		strafe_sign = -strafe_sign
	var spd_scale := 1.0 + (0.24 if boss_phase >= 3 else (0.14 if boss_form >= 2 else 0.0))
	if boss_shielded:
		spd_scale *= 0.65
	elif boss_ai_state == "active" and boss_current_skill in ["danmaku_spiral", "prism_sweep", "uprising_cross_lasers", "uprising_neutron_overload"]:
		spd_scale *= 0.25
	elif boss_ai_state == "telegraph" and boss_current_skill in ["locked_beam", "prism_sweep", "shockwave_ring", "uprising_cross_lasers", "uprising_emp_ring_combo", "uprising_neutron_overload"]:
		spd_scale *= 0.32

	var side := Vector3(-aim_flat.z, 0.0, aim_flat.x) * strafe_sign
	var vel := Vector3.ZERO
	if horiz_dist > 28.0:
		vel = (aim_flat * 0.78 + side * 0.55).normalized() * (move_spd * spd_scale)
	elif horiz_dist < 11.5:
		vel = (-aim_flat * 0.72 + side * 0.68).normalized() * (move_spd * spd_scale * 0.92)
	else:
		var radial := 0.22 if horiz_dist > 21.0 else (-0.18 if horiz_dist < 15.0 else 0.0)
		vel = (side * 0.92 + aim_flat * radial).normalized() * (move_spd * spd_scale * 0.88)

	# 软限位在中央冰港决战广场内，防止卡边或压入南侧出生篝火区
	var arena_center := Vector3(0.0, 0.0, -14.0)
	if absf(global_position.x) > 25.0 or global_position.z < -31.0 or global_position.z > 6.5:
		var back := Vector3(arena_center.x - global_position.x, 0.0, arena_center.z - global_position.z)
		if back.length_squared() > 0.1:
			vel = (vel * 0.35 + back.normalized() * (move_spd * spd_scale) * 0.85)
	return vel

## 允许测试/外部精准触发指定 Boss 招式
func trigger_boss_skill_now(skill_name: String, target_pos: Vector3) -> void:
	if kind != "PRISM_TITAN_BOSS" or not alive:
		return
	_begin_boss_skill(skill_name, target_pos)

func _choose_next_boss_skill(horiz_dist: float) -> String:
	if boss_shielded:
		# 外围光棱充能塔未拆完时：温和交替扇形光弹与小规模红圈，让玩家有空间清塔
		var shield_pool: Array = ["danmaku_fan", "orbital_strike"]
		var picked := str(shield_pool[boss_skill_index % shield_pool.size()])
		boss_skill_index += 1
		return picked

	# 二阶段（血条重置 · 觉醒 1v1 荣耀单挑）：完全切换为 5 套融合《红警3：起义时刻》原版攻击素材的新一轮招式！
	if boss_form >= 2:
		if horiz_dist <= 11.5 and boss_last_skill != "uprising_emp_ring_combo":
			return "uprising_emp_ring_combo"
		var p2_cycle: Array = [
			"uprising_future_barrage",
			"uprising_cross_lasers",
			"uprising_proton_fission",
			"uprising_emp_ring_combo",
			"uprising_neutron_overload",
		]
		var chosen2 := str(p2_cycle[boss_skill_index % p2_cycle.size()])
		boss_skill_index += 1
		if chosen2 == boss_last_skill:
			chosen2 = str(p2_cycle[boss_skill_index % p2_cycle.size()])
			boss_skill_index += 1
		return chosen2

	# 一阶段（血条 1 · 全军围攻）：周期释放「极昼歼灭清扫」一波清空我方增援小兵/坦克并重创防塔，同时征召盟军小兵提供赚军费循环
	if not boss_duel_1v1:
		var has_clearable_friendlies := boss_ally_reinforce_count > 0 or boss_player_tower_count > 0
		if boss_purge_cd <= 0.0 and has_clearable_friendlies and boss_last_skill != "purge_wave":
			return "purge_wave"
		if boss_summon_cd <= 0.0 and boss_last_skill != "summon_squad":
			return "summon_squad"

	# 一阶段破盾后自主 AI 决战逻辑（血条 1 半血以下解锁极昼横扫光束）
	if horiz_dist <= 11.5 and boss_last_skill != "shockwave_ring":
		return "shockwave_ring"

	var p1_enraged := max_hp > 1.0 and (hp / max_hp) <= 0.50
	var cycle: Array = (
		["danmaku_spiral", "orbital_strike", "prism_sweep", "shockwave_ring", "danmaku_fan", "locked_beam"]
		if p1_enraged
		else ["danmaku_fan", "orbital_strike", "danmaku_spiral", "shockwave_ring", "locked_beam"]
	)

	var chosen := str(cycle[boss_skill_index % cycle.size()])
	boss_skill_index += 1
	if chosen == boss_last_skill:
		chosen = str(cycle[boss_skill_index % cycle.size()])
		boss_skill_index += 1
	return chosen

func _begin_boss_skill(skill_name: String, target_pos: Vector3) -> void:
	boss_current_skill = skill_name
	boss_last_skill = skill_name
	boss_ai_state = "telegraph"
	boss_charge_locked = false
	boss_charge_timer = 0.0
	boss_sub_timer = 0.0
	boss_burst_left = 0
	var rate := maxf(0.65, boss_skill_rate)
	match skill_name:
		"danmaku_fan":
			boss_state_duration = clampf(0.62 / rate, 0.42, 0.85)
			boss_burst_left = 2 if boss_shielded else (3 if (boss_form >= 2 or (max_hp > 1.0 and hp / max_hp <= 0.50)) else 2)
		"orbital_strike":
			boss_state_duration = clampf(0.65 / rate, 0.45, 0.85)
			boss_burst_left = 1
		"danmaku_spiral":
			boss_state_duration = clampf(0.92 / rate, 0.65, 1.15)
			boss_spiral_angle = atan2(turret_dir.z, turret_dir.x)
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		"shockwave_ring":
			boss_state_duration = clampf(1.02 / rate, 0.72, 1.25)
			boss_burst_left = 2 if (max_hp > 1.0 and hp / max_hp <= 0.50) else 1
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		"locked_beam":
			boss_charge_duration = maxf(1.15, boss_charge_duration_base * (0.88 if boss_phase >= 3 else 1.0))
			boss_state_duration = boss_charge_duration
			boss_charge_timer = boss_charge_duration
			boss_charge_target = target_pos + Vector3(0.0, 1.05, 0.0)
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		"prism_sweep":
			boss_state_duration = clampf(1.15 / rate, 0.82, 1.38)
			var base_y := atan2(target_pos.x - global_position.x, target_pos.z - global_position.z)
			var sweep_dir := 1.0 if strafe_sign >= 0.0 else -1.0
			boss_sweep_start_yaw = base_y - sweep_dir * 0.72
			boss_sweep_end_yaw = base_y + sweep_dir * 0.72
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		"purge_wave":
			boss_state_duration = clampf(1.18 / rate, 0.85, 1.38)
			var p_base_iv := boss_purge_interval * (0.80 if (max_hp > 1.0 and hp / max_hp <= 0.50) else 1.0)
			boss_purge_cd = maxf(12.0, p_base_iv / rate)
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		"summon_squad":
			boss_state_duration = clampf(0.95 / rate, 0.65, 1.15)
			boss_summon_cd = maxf(16.0, boss_summon_interval / rate)
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		# === 二阶段专属起义融合 5 套新招式 ===
		"uprising_future_barrage":
			boss_state_duration = clampf(0.88 / rate, 0.62, 1.05)
			boss_burst_left = 3 if boss_phase >= 3 else 2
			boss_future_charge_requested.emit(self, global_position + Vector3(0.0, 0.4, 0.0), 5.6, boss_state_duration + 0.35, Color(0.82, 0.38, 1.0))
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		"uprising_cross_lasers":
			boss_state_duration = clampf(1.12 / rate, 0.80, 1.30)
			boss_cross_center_yaw = atan2(target_pos.x - global_position.x, target_pos.z - global_position.z)
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		"uprising_emp_ring_combo":
			boss_state_duration = clampf(0.95 / rate, 0.68, 1.12)
			boss_burst_left = 3 if boss_phase >= 3 else 2
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		"uprising_proton_fission":
			boss_state_duration = clampf(0.70 / rate, 0.48, 0.90)
			boss_fission_origin = target_pos
			var est_v := Vector3(_boss_target_vel_est.x, 0.0, _boss_target_vel_est.z)
			if est_v.length() > 1.0:
				boss_fission_dir = est_v.normalized()
			else:
				boss_fission_dir = Vector3(-turret_dir.z, 0.0, turret_dir.x) * strafe_sign
			boss_fission_step = 0
			boss_burst_left = 5 if boss_phase >= 3 else 4
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		"uprising_neutron_overload":
			boss_state_duration = clampf(1.08 / rate, 0.78, 1.25)
			boss_spiral_angle = atan2(turret_dir.z, turret_dir.x)
			boss_future_charge_requested.emit(self, global_position + Vector3(0.0, 0.5, 0.0), 7.2, boss_state_duration + 0.55, Color(0.42, 0.86, 1.0))
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		_:
			boss_state_duration = 0.60
	boss_state_timer = boss_state_duration

func _enter_boss_recovery(base_sec: float) -> void:
	boss_ai_state = "recover"
	boss_current_skill = ""
	boss_charge_timer = 0.0
	boss_charge_locked = false
	if is_instance_valid(_boss_laser_line):
		_boss_laser_line.visible = false
	if is_instance_valid(_boss_lock_ring):
		_boss_lock_ring.visible = false
	var phase_mult := 0.78 if boss_phase >= 3 else (0.90 if boss_phase == 2 else 1.0)
	var shield_mult := 1.35 if boss_shielded else 1.0
	boss_state_duration = clampf(base_sec * phase_mult * shield_mult / maxf(0.65, boss_skill_rate), 1.05, 3.8)
	boss_state_timer = boss_state_duration

func _update_boss_laser_visual(origin: Vector3, end_pt: Vector3, width: float, col: Color) -> void:
	if not is_instance_valid(_boss_laser_line):
		return
	var delta_b := end_pt - origin
	var blen := maxf(0.5, delta_b.length())
	_boss_laser_line.visible = true
	_boss_laser_line.global_position = origin + delta_b * 0.5
	var up_r := Vector3.RIGHT if absf(delta_b.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
	_boss_laser_line.look_at(end_pt, up_r)
	_boss_laser_line.scale = Vector3(width, width, blen)
	if _boss_laser_mat != null:
		_boss_laser_mat.albedo_color = col
		_boss_laser_mat.emission = Color(col.r, col.g, col.b)

func _emit_boss_danmaku_fan(target_pos: Vector3, wave_idx: int) -> void:
	var origin := get_muzzle_pos()
	var aim_y := target_pos.y + 1.08
	var flat_dir := Vector3(target_pos.x - origin.x, 0.0, target_pos.z - origin.z)
	if flat_dir.length_squared() < 0.01:
		flat_dir = Vector3(0.0, 0.0, 1.0)
	var base_yaw := atan2(flat_dir.x, flat_dir.z)
	var base_cnt := 4 if boss_shielded else (7 if boss_phase >= 3 else (6 if boss_phase == 2 else 5))
	var cnt := maxi(3, roundi(float(base_cnt) * boss_danmaku_density))
	if wave_idx % 2 == 1:
		cnt += 1
	var half_arc := deg_to_rad(30.0 if boss_shielded else (42.0 if boss_phase >= 2 else 36.0))
	var spd := 13.5 if boss_shielded else (16.2 if boss_phase >= 3 else 14.8)
	var dmg := float(spec.get("danmaku_damage", 16.0))
	var col := Color(0.32, 0.88, 1.0) if (wave_idx % 2 == 0) else Color(1.0, 0.62, 0.24)
	var h_dist := maxf(4.0, flat_dir.length())
	var y_slope := clampf((aim_y - origin.y) / h_dist, -0.55, 0.12)
	var fan_style := "shell" if (wave_idx % 2 == 0) else "shell_vet"
	for i in cnt:
		var frac := (float(i) / float(maxi(1, cnt - 1))) * 2.0 - 1.0
		var ang := base_yaw + frac * half_arc
		var d3 := Vector3(sin(ang), y_slope, cos(ang)).normalized()
		boss_danmaku_orb_requested.emit(self, origin, d3 * spd, 0.44, col, dmg, 4.4, fan_style)
	if vxl_model != null:
		vxl_model.trigger_recoil(0.16)
	Ra2Sfx.play("PrismTankAttack", Vector2.INF)

func _emit_boss_orbital_strikes(target_pos: Vector3) -> void:
	var warn_dur := maxf(0.95, boss_hazard_warning_base * (0.86 if boss_phase >= 3 else 1.0))
	var dmg := float(spec.get("hazard_damage", 34.0)) * (1.12 if boss_phase >= 3 else 1.0)
	var strike_cnt := 2 if boss_shielded else (5 if boss_phase >= 3 else (4 if boss_phase == 2 else 3))
	strike_cnt = clampi(roundi(float(strike_cnt) * clampf(boss_danmaku_density, 0.75, 1.25)), 2, 6)
	var rad := 3.45 if boss_shielded else (3.85 if boss_phase >= 3 else 3.60)
	var pts: Array[Vector3] = []
	# 第 1 枚定点锁定玩家当前位置
	pts.append(target_pos)
	# 第 2 枚预判玩家当前移动方向前方封位
	var lead := Vector3(_boss_target_vel_est.x, 0.0, _boss_target_vel_est.z)
	if lead.length() > 1.2:
		pts.append(target_pos + lead.normalized() * 5.2)
	else:
		var side_v := Vector3(-turret_dir.z, 0.0, turret_dir.x) * strafe_sign
		pts.append(target_pos + side_v * 5.4)
	# 其余交错分布在周边扇区，确保必有清晰可跑出的安全走廊
	var ring_angles := [0.7, -0.7, 2.2, -2.2]
	var idx_a := 0
	while pts.size() < strike_cnt and idx_a < ring_angles.size():
		var ang := atan2(turret_dir.x, turret_dir.z) + float(ring_angles[idx_a])
		var cand := target_pos + Vector3(sin(ang), 0.0, cos(ang)) * randf_range(6.4, 9.2)
		cand.x = clampf(cand.x, -36.0, 36.0)
		cand.z = clampf(cand.z, -36.0, 34.0)
		pts.append(cand)
		idx_a += 1
	for p in pts:
		boss_hazard_requested.emit(self, p, rad, warn_dur, dmg, Color(1.0, 0.24, 0.16))
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)

func _emit_boss_spiral_ring(target_pos: Vector3) -> void:
	var origin := Vector3(global_position.x, target_pos.y + 1.12, global_position.z)
	var arms := 5 if boss_phase >= 3 else (4 if boss_phase == 2 else 3)
	arms = maxi(3, roundi(float(arms) * clampf(boss_danmaku_density, 0.75, 1.25)))
	var spd := 12.6 if boss_phase >= 3 else 11.4
	var dmg := float(spec.get("danmaku_damage", 16.0)) * 0.92
	# 正旋臂（起义未来坦克 3D 中子电弧球 · 冰蓝）
	for i in arms:
		var a := boss_spiral_angle + (TAU * float(i) / float(arms))
		var dir := Vector3(cos(a), 0.0, sin(a))
		boss_danmaku_orb_requested.emit(self, origin + dir * 2.8, dir * spd, 0.42, Color(0.28, 0.88, 1.0), dmg, 4.2, "neutron")
	# P2+ 反旋第二旋臂（起义未来坦克 3D 中子电弧球 · 炽金）形成经典东方双螺旋弹花
	if boss_phase >= 2:
		var rev_arms := maxi(2, arms - 1)
		var rev_spd := spd * 0.86
		var layer_y := (target_pos.y + 0.68) if boss_phase >= 3 else (target_pos.y + 1.18)
		var origin_b := Vector3(global_position.x, layer_y, global_position.z)
		for j in rev_arms:
			var a2 := -boss_spiral_angle * 1.15 + (TAU * float(j) / float(rev_arms)) + 0.35
			var dir2 := Vector3(cos(a2), 0.0, sin(a2))
			boss_danmaku_orb_requested.emit(self, origin_b + dir2 * 2.8, dir2 * rev_spd, 0.40, Color(1.0, 0.56, 0.20), dmg, 4.4, "neutron")
	boss_spiral_angle += 0.36 if boss_phase >= 3 else 0.31

func _step_prism_titan_ai(dt: float, target_pos: Vector3, horiz_dist: float, atk_range: float) -> void:
	# 估算玩家水平移动速度供定点危机预判封位使用
	if _boss_prev_target_pos.is_finite() and dt > 0.001:
		var raw_v := (target_pos - _boss_prev_target_pos) / dt
		raw_v.y = 0.0
		_boss_target_vel_est = _boss_target_vel_est.lerp(raw_v.limit_length(14.0), minf(1.0, dt * 6.0))
	_boss_prev_target_pos = target_pos

	# 顶部起义中子聚能球、底部光环、起义菲涅尔电弧护盾穹顶动态视觉
	_boss_fx_age += dt
	if not boss_shielded and not boss_duel_1v1 and boss_form == 1:
		# 一阶段全军围攻：我方增援铺得越多（>=4 支），Boss 极昼清扫冷却越快，迫使玩家把握节奏合理花钱分批增援
		var purge_accel := 1.45 if boss_ally_reinforce_count >= 4 else 1.0
		boss_purge_cd = maxf(0.0, boss_purge_cd - dt * purge_accel)
		boss_summon_cd = maxf(0.0, boss_summon_cd - dt)
	var t_sec := float(Time.get_ticks_msec()) * 0.001
	if is_instance_valid(boss_halo_ring):
		boss_halo_ring.rotation.y += dt * (1.2 + float(boss_phase) * 0.9 + (1.8 if boss_ai_state == "active" else 0.0))
	if _boss_shield_hit_flash > 0.0:
		_boss_shield_hit_flash = maxf(0.0, _boss_shield_hit_flash - dt * 3.8)
	if is_instance_valid(boss_shield_dome):
		boss_shield_dome.visible = boss_shielded and alive
		if boss_shielded:
			boss_shield_dome.rotation.y += dt * (0.75 + _boss_shield_hit_flash * 2.2)
			var pulse_s := 1.0 + _boss_shield_hit_flash * 0.09
			boss_shield_dome.scale = _boss_shield_base_scale * pulse_s
			if _boss_shield_mat is ShaderMaterial:
				var s_mat := _boss_shield_mat as ShaderMaterial
				s_mat.set_shader_parameter("age", _boss_fx_age)
				s_mat.set_shader_parameter("opacity", clampf(0.64 + 0.16 * sin(t_sec * 4.5) + _boss_shield_hit_flash * 0.34, 0.2, 1.0))
			elif _boss_shield_mat is StandardMaterial3D:
				var sm_b := _boss_shield_mat as StandardMaterial3D
				sm_b.albedo_color.a = clampf(0.20 + 0.07 * sin(t_sec * 4.5) + _boss_shield_hit_flash * 0.28, 0.12, 0.68)
				sm_b.emission_energy_multiplier = 2.0 + _boss_shield_hit_flash * 3.2
	if is_instance_valid(boss_charge_orb):
		var cr := boss_charge_ratio()
		var orb_s := _boss_charge_base_scale * (1.0 + (cr * 1.05 if cr > 0.01 else sin(t_sec * 6.0) * 0.12))
		if boss_form >= 2:
			orb_s *= 1.18
		boss_charge_orb.scale = Vector3.ONE * orb_s
		boss_charge_orb.rotation.y += dt * (2.6 if boss_form >= 2 else 1.6 + cr * 4.2)
		if _boss_charge_mat is ShaderMaterial:
			var c_mat := _boss_charge_mat as ShaderMaterial
			c_mat.set_shader_parameter("age", _boss_fx_age * (1.4 if boss_form >= 2 else 1.0 + cr * 1.5))
			var base_orb_col := Color(0.84, 0.34, 1.0) if boss_form >= 2 else Color(0.42, 0.88, 1.0)
			var orb_col := base_orb_col.lerp(Color(1.0, 0.36, 0.18), cr)
			c_mat.set_shader_parameter("tint", Vector3(orb_col.r, orb_col.g, orb_col.b))

	# 二阶段过场对话与血条重置期间：Boss 静止蓄能不攻击
	if boss_ai_state == "intermission" or boss_invulnerable:
		if is_instance_valid(_boss_laser_line):
			_boss_laser_line.visible = false
		if is_instance_valid(_boss_lock_ring):
			_boss_lock_ring.visible = false
		return

	if boss_ai_state == "recover":
		if is_instance_valid(_boss_laser_line):
			_boss_laser_line.visible = false
		if is_instance_valid(_boss_lock_ring):
			_boss_lock_ring.visible = false
		boss_state_timer -= dt
		if boss_state_timer <= 0.0 and horiz_dist <= atk_range * 1.15:
			var next_sk := _choose_next_boss_skill(horiz_dist)
			_begin_boss_skill(next_sk, target_pos)
		return

	if boss_ai_state == "telegraph":
		boss_state_timer -= dt
		var b_origin := get_muzzle_pos()
		if boss_current_skill == "locked_beam":
			boss_charge_timer = maxf(0.0, boss_state_timer)
			var lock_window := maxf(0.55, boss_charge_duration * 0.32)
			if not boss_charge_locked:
				if boss_state_timer <= lock_window:
					boss_charge_locked = true
					Ra2Sfx.play("PrismTankAttack", Vector2.INF)
				else:
					# 追踪阶段温和跟随，保证玩家能看清落点
					boss_charge_target = boss_charge_target.lerp(target_pos + Vector3(0.0, 1.05, 0.0), minf(1.0, dt * 4.2))
			var prog := boss_charge_ratio()
			var flash := 0.55 + 0.45 * absf(sin(t_sec * (32.0 if boss_charge_locked else 16.0)))
			var lcol := Color(1.0, 0.96, 0.72, 0.96) if (boss_charge_locked and flash > 0.75) else Color(1.0, lerpf(0.72, 0.16, prog), lerpf(0.88, 0.12, prog), flash)
			_update_boss_laser_visual(b_origin, boss_charge_target, lerpf(0.09, 0.36, prog), lcol)
			if is_instance_valid(_boss_lock_ring):
				_boss_lock_ring.visible = true
				_boss_lock_ring.global_position = Vector3(boss_charge_target.x, maxf(0.08, target_pos.y + 0.08), boss_charge_target.z)
				if _boss_lock_ring_mat != null:
					_boss_lock_ring_mat.albedo_color = Color(1.0, 0.94, 0.70, 0.98) if (boss_charge_locked and flash > 0.72) else Color(1.0, 0.24, 0.16, 0.65 + 0.30 * flash)
		elif boss_current_skill == "prism_sweep":
			var start_dir := Vector3(sin(boss_sweep_start_yaw), -0.05, cos(boss_sweep_start_yaw)).normalized()
			var end_pt := b_origin + start_dir * 40.0
			var pulse_s := 0.50 + 0.50 * absf(sin(t_sec * 22.0))
			_update_boss_laser_visual(b_origin, end_pt, 0.14, Color(1.0, 0.52, 0.18, 0.45 + 0.45 * pulse_s))
		elif boss_current_skill == "uprising_cross_lasers":
			var pre_dir := Vector3(sin(boss_cross_center_yaw), -0.05, cos(boss_cross_center_yaw)).normalized()
			var end_cl := b_origin + pre_dir * 42.0
			var pulse_cl := 0.50 + 0.50 * absf(sin(t_sec * 26.0))
			_update_boss_laser_visual(b_origin, end_cl, 0.16, Color(0.72, 0.42, 1.0, 0.55 + 0.42 * pulse_cl))
		else:
			if is_instance_valid(_boss_laser_line):
				_boss_laser_line.visible = false
			if is_instance_valid(_boss_lock_ring):
				_boss_lock_ring.visible = false

		if boss_state_timer <= 0.0:
			boss_ai_state = "active"
			match boss_current_skill:
				"danmaku_fan":
					boss_state_duration = 1.6
					boss_state_timer = 1.6
					boss_sub_timer = 0.0
				"orbital_strike":
					_emit_boss_orbital_strikes(target_pos)
					_enter_boss_recovery(2.35)
				"danmaku_spiral":
					boss_state_duration = 3.6 if boss_phase >= 3 else (3.2 if boss_phase == 2 else 2.8)
					boss_state_timer = boss_state_duration
					boss_sub_timer = 0.0
					Ra2Sfx.play("PrismTankAttack", Vector2.INF)
				"shockwave_ring":
					boss_state_duration = 1.35 if boss_burst_left >= 2 else 0.35
					boss_state_timer = boss_state_duration
					boss_sub_timer = 0.0
				"locked_beam":
					if is_instance_valid(_boss_laser_line):
						_boss_laser_line.visible = false
					if is_instance_valid(_boss_lock_ring):
						_boss_lock_ring.visible = false
					var beam_dmg := float(spec.get("charge_beam_damage", 44.0)) * (1.15 if boss_phase >= 3 else 1.0)
					if vxl_model != null:
						vxl_model.trigger_recoil(0.38)
					Ra2Sfx.play("PrismTowerAttack", Vector2.INF)
					fired_boss_charge_beam.emit(self, b_origin, boss_charge_target, beam_dmg, 4.2)
					_enter_boss_recovery(2.45)
				"prism_sweep":
					boss_state_duration = 1.75 if boss_phase >= 3 else 2.0
					boss_state_timer = boss_state_duration
					boss_sub_timer = 0.0
					Ra2Sfx.play("PrismTowerAttack", Vector2.INF)
				"purge_wave":
					var a_dmg := float(spec.get("purge_ally_damage", 480.0)) * (1.20 if boss_phase >= 3 else 1.0)
					var t_dmg := float(spec.get("purge_tower_damage", 440.0)) * (1.20 if boss_phase >= 3 else 1.0)
					var p_dmg := float(spec.get("shockwave_damage", 24.0))
					boss_purge_wave_requested.emit(self, global_position, a_dmg, t_dmg, p_dmg)
					Ra2Sfx.play("Explosion13", Vector2.INF)
					_enter_boss_recovery(2.35)
				"summon_squad":
					var sq_cnt := 4 if boss_phase >= 3 else 3
					boss_summon_squad_requested.emit(self, sq_cnt, boss_phase)
					Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
					_enter_boss_recovery(2.05)
				# === 二阶段专属起义融合招式执行激活 ===
				"uprising_future_barrage":
					boss_state_duration = 2.4
					boss_state_timer = 2.4
					boss_sub_timer = 0.0
					Ra2Sfx.play("PrismTankAttack", Vector2.INF)
				"uprising_cross_lasers":
					if is_instance_valid(_boss_laser_line):
						_boss_laser_line.visible = false
					boss_state_duration = 2.25 if boss_phase >= 3 else 2.0
					boss_state_timer = boss_state_duration
					boss_sub_timer = 0.0
					Ra2Sfx.play("PrismTowerAttack", Vector2.INF)
				"uprising_emp_ring_combo":
					boss_state_duration = 2.45 if boss_phase >= 3 else 1.65
					boss_state_timer = boss_state_duration
					boss_sub_timer = 0.0
				"uprising_proton_fission":
					boss_state_duration = 1.65
					boss_state_timer = 1.65
					boss_sub_timer = 0.0
					Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
				"uprising_neutron_overload":
					boss_state_duration = 3.6 if boss_phase >= 3 else 3.1
					boss_state_timer = boss_state_duration
					boss_sub_timer = 0.0
					Ra2Sfx.play("PrismTankAttack", Vector2.INF)
				_:
					_enter_boss_recovery(2.0)
		return

	# boss_ai_state == "active"
	boss_state_timer -= dt
	boss_sub_timer -= dt
	match boss_current_skill:
		"danmaku_fan":
			if boss_sub_timer <= 0.0 and boss_burst_left > 0:
				var wave_i := 3 - boss_burst_left
				_emit_boss_danmaku_fan(target_pos, wave_i)
				boss_burst_left -= 1
				boss_sub_timer = 0.44 if boss_phase >= 3 else 0.54
			if boss_burst_left <= 0 or boss_state_timer <= 0.0:
				_enter_boss_recovery(2.10)
		"danmaku_spiral":
			if boss_sub_timer <= 0.0:
				_emit_boss_spiral_ring(target_pos)
				boss_sub_timer = (0.24 if boss_phase >= 3 else 0.29) / clampf(boss_skill_rate, 0.75, 1.35)
			if boss_state_timer <= 0.0:
				_enter_boss_recovery(2.55)
		"shockwave_ring":
			if boss_sub_timer <= 0.0 and boss_burst_left > 0:
				var sw_spd := 14.8 if boss_phase >= 3 else 13.0
				var sw_dmg := float(spec.get("shockwave_damage", 24.0))
				var sw_col := Color(1.0, 0.34, 0.16) if boss_phase >= 3 else Color(1.0, 0.56, 0.18)
				var sw_variant := "veteran" if boss_phase >= 3 else "normal"
				boss_shockwave_requested.emit(self, global_position, 32.0, sw_spd, 0.82, sw_dmg, sw_col, sw_variant)
				Ra2Sfx.play("Explosion09", Vector2.INF)
				boss_burst_left -= 1
				boss_sub_timer = 0.92
			if boss_burst_left <= 0 or boss_state_timer <= 0.0:
				_enter_boss_recovery(2.15)
		"prism_sweep":
			var prog_sw := clampf(1.0 - boss_state_timer / maxf(0.1, boss_state_duration), 0.0, 1.0)
			var cur_yaw := lerpf(boss_sweep_start_yaw, boss_sweep_end_yaw, prog_sw)
			var b_origin_s := get_muzzle_pos()
			var aim_h := target_pos.y + 1.02
			var s_dir := Vector3(sin(cur_yaw), clampf((aim_h - b_origin_s.y) / maxf(4.0, horiz_dist), -0.58, 0.06), cos(cur_yaw)).normalized()
			var sweep_dmg := float(spec.get("sweep_damage", 24.0))
			boss_sweep_tick.emit(self, b_origin_s, s_dir, 46.0, sweep_dmg)
			_update_boss_laser_visual(b_origin_s, b_origin_s + s_dir * 42.0, 0.34, Color(1.0, 0.42, 0.18, 0.94))
			if boss_state_timer <= 0.0:
				_enter_boss_recovery(2.40)
		# === 二阶段全新起义招式 1：未来坦克 3D 环刃中子分裂弹幕 ===
		"uprising_future_barrage":
			if boss_sub_timer <= 0.0 and boss_burst_left > 0:
				var orig_f := get_muzzle_pos()
				var flat_f := Vector3(target_pos.x - orig_f.x, 0.0, target_pos.z - orig_f.z)
				if flat_f.length_squared() < 0.01:
					flat_f = Vector3(0.0, 0.0, 1.0)
				var base_yaw_f := atan2(flat_f.x, flat_f.z)
				var mother_cnt := 4 if boss_phase >= 3 else 3
				var half_arc_f := deg_to_rad(32.0)
				var y_sl := clampf((target_pos.y + 1.12 - orig_f.y) / maxf(4.0, flat_f.length()), -0.45, 0.10)
				var dmg_f := float(spec.get("danmaku_damage", 16.0)) * 1.08
				var split_n := 8 if boss_phase >= 3 else 6
				for mi in mother_cnt:
					var fr := (float(mi) / float(maxi(1, mother_cnt - 1))) * 2.0 - 1.0
					var ang_m := base_yaw_f + fr * half_arc_f
					var d3_m := Vector3(sin(ang_m), y_sl, cos(ang_m)).normalized()
					boss_split_orb_requested.emit(
						self, orig_f, d3_m * 13.4, 0.56,
						Color(0.88, 0.36, 1.0) if (mi % 2 == 0) else Color(0.36, 0.92, 1.0),
						dmg_f, 3.8,
						"future_orb_vet" if (mi % 2 == 0) else "future_orb",
						0.85 + float(mi) * 0.08, split_n
					)
				if vxl_model != null:
					vxl_model.trigger_recoil(0.24)
				Ra2Sfx.play("PrismTankAttack", Vector2.INF)
				boss_burst_left -= 1
				boss_sub_timer = 0.72
			if boss_burst_left <= 0 or boss_state_timer <= 0.0:
				_enter_boss_recovery(2.05)
		# === 二阶段全新起义招式 2：未来坦克双联剪刀 / 十字四向离子切割激光阵 ===
		"uprising_cross_lasers":
			var prog_cl := clampf(1.0 - boss_state_timer / maxf(0.1, boss_state_duration), 0.0, 1.0)
			var b_orig_cl := get_muzzle_pos()
			var aim_h_cl := target_pos.y + 1.05
			var y_cl := clampf((aim_h_cl - b_orig_cl.y) / maxf(4.0, horiz_dist), -0.55, 0.06)
			var cl_dmg := float(spec.get("sweep_damage", 24.0)) * 1.08
			if boss_phase >= 3:
				# 二阶段半血狂暴升级：四向十字旋转起义离子光刃
				var spin_base := boss_cross_center_yaw + prog_cl * (PI * 0.95) * strafe_sign
				for ki in 4:
					var yaw_k := spin_base + float(ki) * (PI * 0.5)
					var dir_k := Vector3(sin(yaw_k), y_cl, cos(yaw_k)).normalized()
					boss_cross_laser_tick.emit(self, b_orig_cl, dir_k, 46.0, cl_dmg)
			else:
				# 二阶段标准：双联剪刀交叉合拢激光（左右双向向中央夹击后再张开）
				var scissor := lerpf(0.82, 0.08, prog_cl) if prog_cl < 0.55 else lerpf(0.08, 0.72, (prog_cl - 0.55) / 0.45)
				for sgn in [-1.0, 1.0]:
					var yaw_s: float = boss_cross_center_yaw + float(sgn) * scissor
					var dir_s := Vector3(sin(yaw_s), y_cl, cos(yaw_s)).normalized()
					boss_cross_laser_tick.emit(self, b_orig_cl, dir_s, 46.0, cl_dmg)
			if boss_state_timer <= 0.0:
				_enter_boss_recovery(2.10)
		# === 二阶段全新起义招式 3：起义高压电弧风暴环连续快慢跳波 ===
		"uprising_emp_ring_combo":
			if boss_sub_timer <= 0.0 and boss_burst_left > 0:
				var wave_n := (3 if boss_phase >= 3 else 2) - boss_burst_left
				var emp_spd := 12.6 if (wave_n % 2 == 0) else 16.2
				var emp_dmg := float(spec.get("shockwave_damage", 24.0)) * 1.05
				var emp_col := Color(0.54, 0.88, 1.0) if (wave_n % 2 == 0) else Color(0.92, 0.36, 1.0)
				boss_shockwave_requested.emit(self, global_position, 36.0, emp_spd, 0.84, emp_dmg, emp_col, "lightning")
				Ra2Sfx.play("Explosion09", Vector2.INF)
				boss_burst_left -= 1
				boss_sub_timer = 0.72
			if boss_burst_left <= 0 or boss_state_timer <= 0.0:
				_enter_boss_recovery(1.95)
		# === 二阶段全新起义招式 4：质子撞击炮连锁裂变轰炸走廊（冲天 3D 裂变塔柱） ===
		"uprising_proton_fission":
			if boss_sub_timer <= 0.0 and boss_burst_left > 0:
				var idx_f := boss_fission_step
				boss_fission_step += 1
				var pt_f := boss_fission_origin + boss_fission_dir * (float(idx_f) * 4.6)
				pt_f.x = clampf(pt_f.x, -34.0, 34.0)
				pt_f.z = clampf(pt_f.z, -34.0, 32.0)
				var warn_f := maxf(0.92, boss_hazard_warning_base * 0.78)
				var dmg_pf := float(spec.get("hazard_damage", 34.0)) * 1.12
				# 紫蓝高蓝通道颜色自动触发 fx_pool 起义 3D 质子裂变能量塔柱（hit03v + hit05v）！
				boss_hazard_requested.emit(self, pt_f, 3.85, warn_f, dmg_pf, Color(0.76, 0.28, 1.0))
				Ra2Sfx.play("PrismTankAttack", Vector2.INF)
				boss_burst_left -= 1
				boss_sub_timer = 0.24
			if boss_burst_left <= 0 or boss_state_timer <= 0.0:
				_enter_boss_recovery(2.15)
		# === 二阶段全新起义招式 5：未来坦克中子聚能花瓣万花筒（正弦摆动立体双层星芒弹幕） ===
		"uprising_neutron_overload":
			if boss_sub_timer <= 0.0:
				var arms_n := 6 if boss_phase >= 3 else 5
				var sway := sin(_boss_fx_age * 3.8) * 0.55
				var spd_n := 13.8 if boss_phase >= 3 else 12.4
				var dmg_no := float(spec.get("danmaku_damage", 16.0)) * 0.96
				var orig_hi := Vector3(global_position.x, target_pos.y + 1.18, global_position.z)
				var orig_lo := Vector3(global_position.x, target_pos.y + 0.68, global_position.z)
				for ai in arms_n:
					var a_hi := boss_spiral_angle + sway + TAU * float(ai) / float(arms_n)
					var d_hi := Vector3(cos(a_hi), 0.0, sin(a_hi))
					boss_danmaku_orb_requested.emit(self, orig_hi + d_hi * 2.8, d_hi * spd_n, 0.44, Color(0.38, 0.92, 1.0), dmg_no, 4.2, "future_star")
					var a_lo := -boss_spiral_angle - sway + TAU * float(ai) / float(arms_n) + 0.28
					var d_lo := Vector3(cos(a_lo), 0.0, sin(a_lo))
					boss_danmaku_orb_requested.emit(self, orig_lo + d_lo * 2.8, d_lo * (spd_n * 0.86), 0.44, Color(0.92, 0.34, 1.0), dmg_no, 4.4, "future_orb_vet")
				boss_spiral_angle += 0.34
				boss_sub_timer = (0.28 if boss_phase >= 3 else 0.34) / clampf(boss_skill_rate, 0.75, 1.35)
			if boss_state_timer <= 0.0:
				_enter_boss_recovery(2.25)
		_:
			_enter_boss_recovery(2.0)
