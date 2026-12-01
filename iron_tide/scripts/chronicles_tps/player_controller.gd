class_name ChroniclesPlayerController
extends CharacterBody3D
## 英雄列传第三人称越肩射击（TPS）主角控制器。
## 完整还原「炉火」专属外观（背负凹窝炊事铁锅 + 红星棉帽 + 冲锋步枪）与核心战斗机制：
##   - WASD 移动 + Shift 冲刺 + Space 跳跃 + Alt/V 战术翻滚（无敌帧）
##   - 右键 ADS 越肩精瞄 + 中心准星视差校正射击
##   - W / C 无冷却切换「金鳞战垒」卧倒架枪（2.5x 伤害 + 10s 金鳞护盾 + 破盾/带盾起身 7.8m 震荡冲击波）
##   - F 凹窝锅盖近战横扫（击退军犬）
##   - E 互动（敲饭盒开战 / 喝热汤回血补弹 / 拾取列传物件）

signal fired_shot(muzzle_pos: Vector3, aim_point: Vector3, damage: float, is_prone: bool, is_elite: bool)
signal shield_burst_triggered(origin: Vector3, radius: float, damage: float, reason: String)
signal melee_swing_triggered(origin: Vector3, forward: Vector3, radius: float, damage: float)
signal grenade_thrown(origin: Vector3, velocity: Vector3, damage: float, radius: float)
signal overdrive_activated(duration: float)
signal interact_requested(origin: Vector3)
signal damaged(amount: float, from_dir: Vector3, absorbed_by_shield: float)
signal healed(amount: float, source: String)
signal veterancy_promoted(new_rank: int, title: String)
signal died

const GRAVITY := 22.0
const JUMP_VELOCITY := 9.2

var hero_data: Dictionary = {}
var weapon_cfg: Dictionary = {}
var weapon_profile: Dictionary = {}
var stats_cfg: Dictionary = {}
var skills_cfg: Dictionary = {}
var upgrade_bonuses: Dictionary = {}
var weapon_id: String = ChroniclesCatalog.DEFAULT_WEAPON_ID
var weapon_name: String = "老兵冲锋步枪"
var weapon_mod_total: int = 0
var weapon_armor_bonus: float = 0.0
var weapon_headshot_mult: float = 1.45
var weapon_burn_dps: float = 0.0
var weapon_burn_duration: float = 0.0
var weapon_tracer_hot: bool = false
var mag_capacity: int = 36
var reserve_capacity: int = 288
var effective_damage: float = 24.0
var effective_fire_interval: float = 0.105
var effective_range: float = 95.0
var effective_reload_time: float = 1.45
var effective_shield_cooldown: float = 20.0
var effective_burst_damage: float = 135.0
var soup_heal_ratio: float = 0.65

# 角色状态
var max_hp: float = 135.0
var hp: float = 135.0
var alive: bool = true
var mag_ammo: int = 36
var reserve_ammo: int = 288
var reload_timer: float = 0.0
var reload_duration: float = 1.45
var reload_overdrive: bool = false
var fire_cooldown: float = 0.0

# 炉火主动技「金鳞战垒」
var is_prone: bool = false
var shield_hp: float = 0.0
var shield_max: float = 95.0
var shield_timer: float = 0.0
var shield_cooldown: float = 0.0

# 翻滚、冲刺耐力、滑铲、手雷、肾上腺素与锅盖近战
var roll_timer: float = 0.0
var roll_cooldown: float = 0.0
var roll_dir: Vector3 = Vector3.ZERO
var melee_cooldown: float = 0.0
var melee_anim_timer: float = 0.0

var stamina_max: float = 100.0
var stamina: float = 100.0
var stamina_regen_delay: float = 0.0
var is_sprinting: bool = false
var sprint_bob_phase: float = 0.0
var is_airborne: bool = false
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var jump_count: int = 0

var slide_timer: float = 0.0
var slide_cooldown: float = 0.0
var slide_dir: Vector3 = Vector3.ZERO
var slide_count: int = 0

var grenade_cooldown: float = 0.0
var grenade_count: int = 0

var overdrive_timer: float = 0.0
var overdrive_cooldown: float = 0.0
var overdrive_count: int = 0

# 相机与瞄准
var yaw: float = 0.0
var pitch: float = -0.14
var is_ads: bool = false
var mouse_sensitivity: float = 0.0026
var camera_shake: float = 0.0
var input_enabled: bool = true
var weapon_input_suppressed: bool = false
var _wait_fire_release: bool = false
var _wait_ads_release: bool = false

# 节点引用
var visual_root: Node3D
var hero_visual: ChroniclesHero3DVisual
var muzzle_node: Node3D
var muzzle_light: OmniLight3D
var shield_dome: MeshInstance3D
var hero_ring: MeshInstance3D
var cam_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var stand_shape: CollisionShape3D

# 回血体系：随身热汤壶 [H] + 难度分级脱战缓回（一档宽松，二/三档关闭）+ 红警老兵/精英军衔自回血
var thermos_max: int = 3
var thermos_charges: int = 3
var thermos_cooldown: float = 0.0
var time_since_damaged: float = 99.0
var out_of_combat_regen_rate: float = 0.0
var vet_kills: int = 0
var vet_rank: int = 0  # 0=新兵, 1=一星老兵(5杀), 2=三星精英(14杀)

# 统计与动画相位
var fire_anim_timer: float = 0.0
var shots_fired: int = 0
var shield_burst_count: int = 0
var melee_swing_count: int = 0
var roll_count: int = 0
var thermos_used_count: int = 0

func setup(p_hero_data: Dictionary) -> void:
	hero_data = p_hero_data
	var hid := str(hero_data.get("id", "E2"))
	weapon_profile = ChroniclesProgress.equipped_weapon_profile(hid)
	weapon_cfg = weapon_profile if not weapon_profile.is_empty() else hero_data.get("weapon", {})
	stats_cfg = hero_data.get("stats", {})
	skills_cfg = hero_data.get("skills", {})
	upgrade_bonuses = ChroniclesProgress.hero_combat_bonuses(hid)

	weapon_id = str(weapon_cfg.get("id", ChroniclesCatalog.DEFAULT_WEAPON_ID))
	weapon_name = str(weapon_cfg.get("name", "老兵冲锋步枪"))
	weapon_mod_total = int(weapon_cfg.get("total_mod_level", 0))
	weapon_armor_bonus = float(weapon_cfg.get("armor_bonus", 0.0))
	weapon_headshot_mult = float(weapon_cfg.get("headshot_mult", 1.45))
	weapon_burn_dps = float(weapon_cfg.get("burn_dps", 0.0))
	weapon_burn_duration = float(weapon_cfg.get("burn_duration", 0.0))
	weapon_tracer_hot = bool(weapon_cfg.get("tracer_hot", false))

	var hp_mult := maxf(1.0, float(upgrade_bonuses.get("hp_mult", 1.0)))
	var shield_mult := maxf(1.0, float(upgrade_bonuses.get("shield_mult", upgrade_bonuses.get("skill_mult", 1.0))))
	var burst_mult := maxf(1.0, float(upgrade_bonuses.get("burst_mult", upgrade_bonuses.get("skill_mult", 1.0))))
	max_hp = (float(stats_cfg.get("max_hp", 135.0)) + float(upgrade_bonuses.get("extra_hp", 0.0))) * hp_mult
	hp = max_hp
	if weapon_profile.has("mag_size"):
		mag_capacity = int(weapon_profile.get("mag_size", 36))
		reserve_capacity = int(weapon_profile.get("reserve_max", 288))
		effective_damage = float(weapon_profile.get("effective_damage", 24.0))
		effective_fire_interval = float(weapon_profile.get("fire_interval", 0.105))
		effective_reload_time = float(weapon_profile.get("reload_time", 1.45))
		effective_range = float(weapon_profile.get("range", 95.0))
	else:
		mag_capacity = int(weapon_cfg.get("mag_size", 36)) + int(upgrade_bonuses.get("extra_mag", 0))
		reserve_capacity = int(weapon_cfg.get("reserve_max", 288)) + int(upgrade_bonuses.get("extra_mag", 0)) * 6
		effective_damage = float(weapon_cfg.get("damage", 24.0)) * float(upgrade_bonuses.get("damage_mult", 1.0))
		effective_fire_interval = float(weapon_cfg.get("fire_interval", 0.105))
		effective_reload_time = float(weapon_cfg.get("reload_time", 1.45)) / maxf(0.5, float(upgrade_bonuses.get("reload_speed_mult", 1.0)))
		effective_range = float(weapon_cfg.get("range", 95.0))
	mag_ammo = mag_capacity
	reserve_ammo = reserve_capacity
	shield_max = (float(skills_cfg.get("shield_max", 95.0)) + float(upgrade_bonuses.get("extra_shield", 0.0))) * shield_mult
	effective_shield_cooldown = maxf(8.0, float(skills_cfg.get("shield_cooldown", 20.0)) - float(upgrade_bonuses.get("shield_cd_reduce", 0.0)))
	effective_burst_damage = (float(skills_cfg.get("burst_damage", 135.0)) + float(upgrade_bonuses.get("extra_burst_damage", 0.0))) * burst_mult
	soup_heal_ratio = float(upgrade_bonuses.get("soup_heal_ratio", 0.65))
	thermos_max = 3 + int(upgrade_bonuses.get("extra_thermos", 0))
	thermos_charges = thermos_max
	mouse_sensitivity = ChroniclesProgress.mouse_sensitivity()

	collision_layer = 2
	collision_mask = 1 | 8
	floor_snap_length = 0.25

	stand_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.65
	stand_shape.shape = cap
	stand_shape.position = Vector3(0.0, 0.88, 0.0)
	add_child(stand_shape)

	_build_furnace_hero_model()
	_build_tps_camera()

func _build_furnace_hero_model() -> void:
	visual_root = Node3D.new()
	visual_root.name = "HeroModel"
	add_child(visual_root)

	# 脚下红金英雄光环（贴合人物真实站姿足底尺寸）
	hero_ring = MeshInstance3D.new()
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.44
	ring_m.outer_radius = 0.51
	hero_ring.mesh = ring_m
	hero_ring.position = Vector3(0, 0.04, 0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.74, 0.26, 0.85)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hero_ring.material_override = rmat
	visual_root.add_child(hero_ring)

	# 铁潮原生炉火模型（1.76m 真实身高归一化 + 等比双排气炉匣 + 铜钢护肩链坠 + 卧倒金鳞战甲，实时接入玩家阵营色）
	hero_visual = ChroniclesHero3DVisual.new()
	hero_visual.name = "HeroOfficialVisual"
	visual_root.add_child(hero_visual)
	hero_visual.setup(
		str(hero_data.get("id", "E2")),
		ChroniclesCatalog.ally_house_hex(),
		1.76
	)

	# 枪口发光与曳光弹发射锚点（暖琥珀余光，契合炉火英雄皮肤描述）
	muzzle_node = Node3D.new()
	muzzle_node.name = "Muzzle"
	muzzle_node.position = Vector3(0.28, 1.16, -0.78)
	visual_root.add_child(muzzle_node)

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.72, 0.26)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 4.6
	muzzle_light.omni_attenuation = 1.85
	muzzle_light.shadow_enabled = false
	muzzle_light.visible = false
	muzzle_node.add_child(muzzle_light)

	# 金鳞战垒护盾光罩（严格还原原版青蓝能量盾 #77dce8，与金鳞卧甲及破盾金环形成鲜明层次）
	shield_dome = MeshInstance3D.new()
	shield_dome.name = "GoldenScaleShield"
	var sm := SphereMesh.new()
	sm.radius = 1.42
	sm.height = 2.05
	shield_dome.mesh = sm
	shield_dome.position = Vector3(0, 0.78, 0)
	var shmat := StandardMaterial3D.new()
	shmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shmat.albedo_color = Color(0.46, 0.86, 0.92, 0.24)
	shmat.emission_enabled = true
	shmat.emission = Color(0.46, 0.86, 0.92)
	shmat.emission_energy_multiplier = 1.45
	shmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_dome.material_override = shmat
	shield_dome.visible = false
	visual_root.add_child(shield_dome)

func refresh_house_color() -> void:
	if hero_visual != null:
		hero_visual.set_house_color(ChroniclesCatalog.ally_house_color())

func _build_tps_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.name = "CameraPivot"
	cam_pivot.position = Vector3(0.0, 1.62, 0.0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.name = "SpringArm"
	spring_arm.spring_length = 4.2
	spring_arm.collision_mask = 1 | 8
	spring_arm.margin = 0.36
	# 右肩越肩偏移，清晰展示炉火背负的铁锅与前方射击视野
	spring_arm.position = Vector3(0.76, 0.24, 0.0)
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.name = "TpsCamera"
	camera.fov = 68.0
	camera.near = 0.15
	camera.far = 180.0
	spring_arm.add_child(camera)

func _part(parent: Node3D, p_name: String, mesh: BoxMesh, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	mesh.size = sz
	var mi := MeshInstance3D.new()
	mi.name = p_name
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _mat(col: Color, rough: float = 0.8, metallic: float = 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	return m

func handle_mouse_motion(rel: Vector2) -> void:
	if not input_enabled or not alive:
		return
	yaw -= rel.x * mouse_sensitivity
	pitch = clampf(pitch - rel.y * mouse_sensitivity, -0.78, 0.62)

func toggle_bastion_prone() -> void:
	if not alive:
		return
	if not is_prone:
		is_prone = true
		Ra2Sfx.play("GIDeploy", Vector2.INF)
		if shield_cooldown <= 0.0:
			shield_hp = shield_max
			shield_timer = float(skills_cfg.get("shield_duration", 10.0))
			shield_cooldown = effective_shield_cooldown
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	else:
		var had_shield := shield_hp > 0.0
		is_prone = false
		Ra2Sfx.play("GIUndeploy", Vector2.INF)
		if had_shield:
			_trigger_shield_burst("manual_rise")

## 按 [Space] 跳跃（支持土狼时间、预输入缓冲、卧倒起身起跳与越过沙袋/1.7m 高地）
func trigger_jump() -> bool:
	if not alive:
		return false
	_jump_buffer_timer = 0.14
	if is_on_floor() or _coyote_timer > 0.0:
		return _execute_jump()
	return false

func _execute_jump() -> bool:
	if not alive:
		return false
	if is_prone:
		toggle_bastion_prone()
	if slide_timer > 0.0:
		slide_timer = 0.0
	var jump_spd := float(stats_cfg.get("jump_velocity", JUMP_VELOCITY))
	if overdrive_timer > 0.0:
		jump_spd *= 1.08
	velocity.y = jump_spd
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	is_airborne = true
	jump_count += 1
	return true

func trigger_roll(move_vec: Vector3 = Vector3.ZERO) -> bool:
	if not alive or roll_timer > 0.0 or roll_cooldown > 0.0 or slide_timer > 0.0:
		return false
	if is_prone:
		toggle_bastion_prone()
	var dir := move_vec
	if dir.length_squared() < 0.01:
		dir = _forward_flat()
	else:
		dir.y = 0.0
		dir = dir.normalized()
	roll_dir = dir
	roll_timer = float(stats_cfg.get("roll_duration", 0.36))
	roll_cooldown = float(stats_cfg.get("roll_cooldown", 2.2))
	roll_count += 1
	return true

## 现代 FPS 战术滑铲（[Ctrl]）：高速低姿突进 0.42s、期间减伤 40%，可边滑边射
func trigger_slide(move_vec: Vector3 = Vector3.ZERO) -> bool:
	if not alive or slide_timer > 0.0 or slide_cooldown > 0.0 or roll_timer > 0.0 or stamina < 14.0:
		return false
	if is_prone:
		toggle_bastion_prone()
	var dir := move_vec
	if dir.length_squared() < 0.01:
		dir = _forward_flat()
	else:
		dir.y = 0.0
		dir = dir.normalized()
	slide_dir = dir
	slide_timer = float(stats_cfg.get("slide_duration", 0.42))
	slide_cooldown = float(stats_cfg.get("slide_cooldown", 3.5))
	stamina = maxf(0.0, stamina - 18.0)
	stamina_regen_delay = 0.7
	slide_count += 1
	Ra2Sfx.play("GIDeploy", Vector2.INF)
	return true

## 起义迫击炮摩托烈焰燃烧瓶（[G]）：朝准星抛物线掷出原版 SUMOLOTOV 燃烧瓶，落地碎裂爆燃并留存残火（对敌方兵营/碉堡与步兵集群特攻）
func trigger_grenade() -> bool:
	if not alive or grenade_cooldown > 0.0:
		return false
	grenade_cooldown = float(stats_cfg.get("grenade_cooldown", 9.0))
	grenade_count += 1
	var aim_dir := -camera.global_transform.basis.z if camera != null else _forward_flat()
	var throw_dir := (aim_dir + Vector3(0.0, 0.34, 0.0)).normalized()
	var origin := global_position + Vector3(0.0, 1.45, 0.0) + _forward_flat() * 0.65
	var dmg := float(stats_cfg.get("grenade_damage", 210.0)) * float(upgrade_bonuses.get("damage_mult", 1.0))
	var rad := float(stats_cfg.get("grenade_radius", 6.5))
	grenade_thrown.emit(origin, throw_dir * 21.5, dmg, rad)
	return true

## 现代 FPS 战地肾上腺素（[X]）：6 秒射速 +40%、移速 +20%、换弹 +45% 并瞬填弹鼓
func trigger_overdrive() -> bool:
	if not alive or overdrive_cooldown > 0.0 or overdrive_timer > 0.0:
		return false
	var dur := float(stats_cfg.get("overdrive_duration", 6.0))
	overdrive_timer = dur
	overdrive_cooldown = float(stats_cfg.get("overdrive_cooldown", 18.0))
	overdrive_count += 1
	mag_ammo = mag_capacity
	reload_timer = 0.0
	reload_overdrive = false
	stamina = stamina_max
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	overdrive_activated.emit(dur)
	return true

func trigger_melee() -> bool:
	if not alive or melee_cooldown > 0.0:
		return false
	melee_cooldown = float(stats_cfg.get("melee_cooldown", 0.85))
	melee_anim_timer = 0.28
	melee_swing_count += 1
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	melee_swing_triggered.emit(
		global_position + Vector3(0, 0.9, 0),
		_forward_flat(),
		float(stats_cfg.get("melee_range", 3.4)),
		float(stats_cfg.get("melee_damage", 85.0))
	)
	return true

func start_reload() -> bool:
	if not alive or reload_timer > 0.0 or mag_ammo >= mag_capacity or reserve_ammo <= 0:
		return false
	reload_overdrive = overdrive_timer > 0.0
	reload_duration = maxf(0.15, effective_reload_time * (0.55 if reload_overdrive else 1.0))
	reload_timer = reload_duration
	return true

func _hud_screen_right() -> Vector3:
	var right_vec := camera.global_transform.basis.x if camera != null else _right_flat()
	right_vec.y = 0.0
	if right_vec.length_squared() < 0.001:
		return _right_flat()
	return right_vec.normalized()

## 主角血盾条世界锚点：挂在主角身体左侧外缘，避免遮挡头顶上方远处的敌军与建筑血条
func get_head_hud_pos() -> Vector3:
	return global_position - _hud_screen_right() * 1.12 + Vector3(0.0, 0.56 if is_prone else 1.08, 0.0)

## 主角耐力条世界锚点：挂在主角身体右侧外缘（与左侧血盾条镜像环抱角色躯干）
func get_stamina_hud_pos() -> Vector3:
	return global_position + _hud_screen_right() * 1.04 + Vector3(0.0, 0.56 if is_prone else 1.08, 0.0)

func trigger_interact() -> void:
	if not alive:
		return
	interact_requested.emit(global_position)

func refill_soup_and_ammo() -> void:
	var before := hp
	hp = minf(max_hp, hp + max_hp * soup_heal_ratio)
	thermos_charges = thermos_max
	mag_ammo = mag_capacity
	reserve_ammo = reserve_capacity
	reload_timer = 0.0
	reload_overdrive = false
	if hp > before:
		healed.emit(hp - before, "soup_crate")

func heal(amount: float, source: String = "medkit") -> float:
	if not alive or amount <= 0.0 or hp >= max_hp:
		return 0.0
	var gained := minf(max_hp - hp, amount)
	hp += gained
	if source != "regen":
		healed.emit(gained, source)
	return gained

## 按 [H] 喝一口随身热汤壶：原地瞬回 50% 最大生命
func use_thermos() -> bool:
	if not alive or thermos_charges <= 0 or thermos_cooldown > 0.0 or hp >= max_hp:
		return false
	thermos_charges -= 1
	thermos_cooldown = 1.6
	thermos_used_count += 1
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	heal(max_hp * 0.50, "thermos")
	return true

## 局内红警老兵/精英军衔晋升（5杀一星老兵、14杀三星精英）
func register_kill() -> void:
	vet_kills += 1
	if vet_rank == 0 and vet_kills >= 5:
		vet_rank = 1
		heal(max_hp * 0.10, "promote")
		Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		veterancy_promoted.emit(1, "★ 一星老兵（伤害+15% · 微量自回+0.5 HP/s）")
	elif vet_rank == 1 and vet_kills >= 14:
		vet_rank = 2
		heal(max_hp * 0.15, "promote")
		Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		veterancy_promoted.emit(2, "★★★ 三星精英（伤害+30% · 射速+15% · 红星爆燃弹 · 自回+1.0 HP/s）")

func vet_rank_label() -> String:
	if vet_rank >= 2:
		return "★★★ 三星精英"
	if vet_rank == 1:
		return "★ 一星老兵"
	return "新兵 (%d/5 升星)" % vet_kills

func apply_damage(amount: float, from_world_pos: Vector3) -> float:
	if not alive or amount <= 0.0 or roll_timer > 0.0:
		return 0.0
	var base_dr := clampf(float(upgrade_bonuses.get("damage_reduction", 0.0)), 0.0, 0.38)
	var dr := clampf(base_dr + (0.40 if slide_timer > 0.0 else 0.0), 0.0, 0.62)
	var absorbed := 0.0
	var rem := amount * (1.0 - dr)
	if shield_hp > 0.0:
		absorbed = minf(shield_hp, rem)
		shield_hp -= absorbed
		rem -= absorbed
		Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		if shield_hp <= 0.0:
			_trigger_shield_burst("shield_broken")
	if rem > 0.0:
		hp = maxf(0.0, hp - rem)
		time_since_damaged = 0.0
		camera_shake = minf(0.28, camera_shake + 0.12)
	var dir := (from_world_pos - global_position).normalized()
	damaged.emit(rem, dir, absorbed)
	if hp <= 0.0 and alive:
		alive = false
		Ra2Sfx.play("ConscriptDie", Vector2.INF)
		died.emit()
	return rem

func _trigger_shield_burst(reason: String) -> void:
	shield_hp = 0.0
	shield_timer = 0.0
	shield_burst_count += 1
	camera_shake = 0.34
	Ra2Sfx.play("Explosion13", Vector2.INF)
	shield_burst_triggered.emit(
		global_position + Vector3(0, 0.6, 0),
		float(skills_cfg.get("burst_radius", 7.8)),
		effective_burst_damage,
		reason
	)

func set_weapon_input_suppressed(suppressed: bool) -> void:
	weapon_input_suppressed = suppressed
	if suppressed:
		is_ads = false
	else:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_wait_fire_release = true
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_wait_ads_release = true

func get_aim_ray(max_dist: float = 24.0) -> Dictionary:
	if camera == null:
		var fwd := _forward_flat()
		var fallback_origin := global_position + Vector3(0.0, 1.55, 0.0)
		return {
			"origin": fallback_origin,
			"dir": fwd,
			"end": fallback_origin + fwd * max_dist,
		}
	var cam_pos := camera.global_position
	var dir := -camera.global_transform.basis.z
	var forward_skip := maxf(0.0, (global_position - cam_pos).dot(dir)) + 0.55
	var ray_start := cam_pos + dir * forward_skip
	return {
		"origin": ray_start,
		"dir": dir,
		"end": ray_start + dir * max_dist,
	}

func get_aim_world_point() -> Vector3:
	if camera == null:
		return global_position + _forward_flat() * 40.0
	var cam_pos := camera.global_position
	var dir := -camera.global_transform.basis.z
	var max_dist := effective_range
	# 从相机前移到炉火所在平面的前方起射，彻底避免打到炉火身后的墙体导致子弹往回飞
	var forward_skip := maxf(0.0, (global_position - cam_pos).dot(dir)) + 0.65
	var ray_start := cam_pos + dir * forward_skip
	var ray_end := cam_pos + dir * max_dist
	var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end, 1 | 4)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return hit.position
	return ray_end

func try_fire(forced_aim_point: Vector3 = Vector3.INF) -> bool:
	if not alive or fire_cooldown > 0.0 or reload_timer > 0.0:
		return false
	if mag_ammo <= 0:
		start_reload()
		return false
	mag_ammo -= 1
	shots_fired += 1
	var base_interval := effective_fire_interval
	var rof_mult := (float(weapon_cfg.get("prone_rof_mult", 1.18)) if is_prone else 1.0) * (1.15 if vet_rank >= 2 else 1.0) * (1.40 if overdrive_timer > 0.0 else 1.0)
	fire_cooldown = base_interval / maxf(0.2, rof_mult)

	var vet_dmg_mult := 1.30 if vet_rank >= 2 else (1.15 if vet_rank == 1 else 1.0)
	var dmg := effective_damage * vet_dmg_mult
	if is_prone:
		dmg *= float(weapon_cfg.get("prone_damage_mult", 2.5))

	var aim_pt := forced_aim_point if forced_aim_point.is_finite() else get_aim_world_point()
	var muzzle_pos := muzzle_node.global_position if muzzle_node != null else (global_position + Vector3(0, 1.15, 0))
	var spread := float(weapon_cfg.get("spread_prone", 0.004)) if is_prone else (float(weapon_cfg.get("spread_ads", 0.008)) if is_ads else float(weapon_cfg.get("spread_stand", 0.022)))
	var dist := maxf(1.0, muzzle_pos.distance_to(aim_pt))
	if not forced_aim_point.is_finite():
		aim_pt += Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread)) * dist * 0.6

	muzzle_light.light_energy = 1.05
	muzzle_light.visible = true
	fire_anim_timer = 0.24
	camera_shake = minf(0.14, camera_shake + (0.018 if is_prone else 0.036))
	pitch = clampf(pitch + (0.004 if is_prone else 0.011), -0.78, 0.62)
	Ra2Sfx.play(str(weapon_cfg.get("sfx", "ConscriptAttack")), Vector2.INF)

	fired_shot.emit(muzzle_pos, aim_pt, dmg, is_prone, vet_rank >= 2)
	if mag_ammo <= 0 and reserve_ammo > 0:
		start_reload()
	return true

func _forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()

func _right_flat() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()

func _physics_process(dt: float) -> void:
	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - dt)
	if roll_cooldown > 0.0:
		roll_cooldown = maxf(0.0, roll_cooldown - dt)
	if slide_cooldown > 0.0:
		slide_cooldown = maxf(0.0, slide_cooldown - dt)
	if grenade_cooldown > 0.0:
		grenade_cooldown = maxf(0.0, grenade_cooldown - dt)
	if overdrive_cooldown > 0.0:
		overdrive_cooldown = maxf(0.0, overdrive_cooldown - dt)
	if overdrive_timer > 0.0:
		overdrive_timer = maxf(0.0, overdrive_timer - dt)
	if stamina_regen_delay > 0.0:
		stamina_regen_delay = maxf(0.0, stamina_regen_delay - dt)
	if melee_cooldown > 0.0:
		melee_cooldown = maxf(0.0, melee_cooldown - dt)
	if melee_anim_timer > 0.0:
		melee_anim_timer = maxf(0.0, melee_anim_timer - dt)
	if fire_anim_timer > 0.0:
		fire_anim_timer = maxf(0.0, fire_anim_timer - dt)
	if shield_cooldown > 0.0:
		shield_cooldown = maxf(0.0, shield_cooldown - dt)
	if thermos_cooldown > 0.0:
		thermos_cooldown = maxf(0.0, thermos_cooldown - dt)
	if alive:
		time_since_damaged += dt
		# 老兵微量自回 + 按难度分级的脱战自回（一档标准脱战 4.5s 自动回血不喝药也能推进，二档精锐/三档绝境关闭脱战回血）
		var passive_regen := 1.0 if vet_rank >= 2 else (0.5 if vet_rank == 1 else 0.0)
		if out_of_combat_regen_rate > 0.0 and time_since_damaged >= 4.5:
			passive_regen += out_of_combat_regen_rate
		if passive_regen > 0.0 and hp < max_hp:
			heal(passive_regen * dt, "regen")
	if muzzle_light != null and muzzle_light.visible:
		muzzle_light.light_energy = maxf(0.0, muzzle_light.light_energy - dt * 18.0)
		if muzzle_light.light_energy <= 0.005:
			muzzle_light.light_energy = 0.0
			muzzle_light.visible = false

	# 换弹完成
	if reload_timer > 0.0:
		reload_timer = maxf(0.0, reload_timer - dt)
		if reload_timer <= 0.0:
			var need := mag_capacity - mag_ammo
			var take := mini(need, reserve_ammo)
			mag_ammo += take
			reserve_ammo -= take
			reload_overdrive = false

	# 金鳞护盾自然计时（到期保持卧倒，符合原技能设定）
	if shield_hp > 0.0:
		shield_timer = maxf(0.0, shield_timer - dt)
		if shield_timer <= 0.0:
			shield_hp = 0.0

	if not alive:
		velocity.x = lerpf(velocity.x, 0.0, dt * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, dt * 8.0)
		if not is_on_floor():
			velocity.y -= GRAVITY * dt
		move_and_slide()
		_update_visual_and_camera(dt)
		return

	var move_input := Vector3.ZERO
	var sprint_held := false
	if input_enabled:
		var ix := 0.0
		var iz := 0.0
		if Input.is_key_pressed(KEY_A): ix -= 1.0
		if Input.is_key_pressed(KEY_D): ix += 1.0
		# 注意：W 在铁潮默认是主动技能，但 TPS 下 WASD 必须优先保证标准前移；
		# 因此使用 W 前进、S 后退，同时将金鳞战垒默认绑定到 Q / C / 鼠标侧键（并在按 W+不移动时避免冲突）
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): iz += 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): iz -= 1.0
		if Input.is_key_pressed(KEY_LEFT): ix -= 1.0
		if Input.is_key_pressed(KEY_RIGHT): ix += 1.0
		move_input = (_forward_flat() * iz + _right_flat() * ix)
		if move_input.length_squared() > 0.001:
			move_input = move_input.normalized()
		sprint_held = Input.is_key_pressed(KEY_SHIFT) and not is_prone and not is_ads
		var lmb_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		var rmb_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if not lmb_down:
			_wait_fire_release = false
		if not rmb_down:
			_wait_ads_release = false
		if weapon_input_suppressed:
			is_ads = false
		else:
			is_ads = rmb_down and not _wait_ads_release
			if lmb_down and not _wait_fire_release:
				try_fire()

	var on_floor_now := is_on_floor()
	if on_floor_now:
		_coyote_timer = 0.14
	elif _coyote_timer > 0.0:
		_coyote_timer = maxf(0.0, _coyote_timer - dt)
	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - dt)
		if _coyote_timer > 0.0:
			_execute_jump()
			on_floor_now = false

	var sprint_want := sprint_held and move_input.length_squared() > 0.05 and stamina > 1.0 and roll_timer <= 0.0 and slide_timer <= 0.0
	is_sprinting = sprint_want
	if is_sprinting:
		var drain := 13.0 if overdrive_timer > 0.0 else 25.0
		stamina = maxf(0.0, stamina - drain * dt)
		stamina_regen_delay = 0.55
		if on_floor_now:
			sprint_bob_phase += dt * 13.0
	elif stamina_regen_delay <= 0.0 and stamina < stamina_max:
		stamina = minf(stamina_max, stamina + 34.0 * dt)

	if roll_timer > 0.0:
		roll_timer = maxf(0.0, roll_timer - dt)
		var rspeed := float(stats_cfg.get("roll_speed", 13.5))
		velocity.x = roll_dir.x * rspeed
		velocity.z = roll_dir.z * rspeed
	elif slide_timer > 0.0:
		slide_timer = maxf(0.0, slide_timer - dt)
		var sspeed := float(stats_cfg.get("slide_speed", 15.5)) * lerpf(0.65, 1.0, slide_timer / maxf(0.01, float(stats_cfg.get("slide_duration", 0.42))))
		velocity.x = slide_dir.x * sspeed
		velocity.z = slide_dir.z * sspeed
	else:
		var spd := float(stats_cfg.get("prone_speed", 1.9)) if is_prone else (float(stats_cfg.get("sprint_speed", 11.2)) if is_sprinting else float(stats_cfg.get("move_speed", 6.8)))
		if overdrive_timer > 0.0 and not is_prone:
			spd *= 1.20
		if is_ads and not is_prone:
			spd *= 0.68
		var accel := 14.0 if on_floor_now else 7.5
		velocity.x = lerpf(velocity.x, move_input.x * spd, minf(1.0, dt * accel))
		velocity.z = lerpf(velocity.z, move_input.z * spd, minf(1.0, dt * accel))

	if not on_floor_now or velocity.y > 0.0:
		velocity.y -= GRAVITY * dt
	else:
		# 贴地微压确保 Godot 4 CharacterBody3D 在起伏地形与斜坡上稳定维持 is_on_floor()
		velocity.y = -0.25

	move_and_slide()
	is_airborne = not is_on_floor()
	_update_visual_and_camera(dt)

func _update_visual_and_camera(dt: float) -> void:
	# 1. 先更新越肩摄像机最新朝向与位置，确保后续炉火挂件与 GPU 公告板严格共享同一帧相机平面（杜绝甩镜头挂件滞后横飞）
	if cam_pivot != null and spring_arm != null and camera != null:
		camera_shake = maxf(0.0, camera_shake - dt * 1.35)
		var shake_off := Vector3(
			randf_range(-camera_shake, camera_shake),
			randf_range(-camera_shake, camera_shake),
			0.0
		) * 0.35
		var pivot_h := 0.96 if is_prone else (1.02 if slide_timer > 0.0 else (1.62 + (sin(sprint_bob_phase) * 0.055 if is_sprinting else 0.0)))
		cam_pivot.position.y = lerpf(cam_pivot.position.y, pivot_h, minf(1.0, dt * 10.0))
		cam_pivot.rotation = Vector3(pitch, yaw, 0.0)
		var target_arm := 2.35 if is_ads else (3.15 if is_prone else (3.55 if slide_timer > 0.0 else (4.65 if is_sprinting else 4.25)))
		spring_arm.spring_length = lerpf(spring_arm.spring_length, target_arm, minf(1.0, dt * 10.0))
		var target_shoulder := Vector3(0.62 if is_ads else 0.78, 0.14 if is_prone else 0.24, 0.0) + shake_off
		spring_arm.position = spring_arm.position.lerp(target_shoulder, minf(1.0, dt * 12.0))
		var target_fov := 48.0 if is_ads else (60.0 if is_prone else (78.0 if (is_sprinting or slide_timer > 0.0 or overdrive_timer > 0.0) else 68.0))
		camera.fov = lerpf(camera.fov, target_fov, minf(1.0, dt * 10.0))

	if visual_root != null:
		visual_root.rotation.y = yaw
	if muzzle_node != null:
		# 卧倒架枪枪口保持在战壕沙袋架枪高度，视觉清晰且不钻地
		muzzle_node.position = Vector3(0.24, 0.92 if is_prone else 1.18, -0.82)

	# 2. 再刷新原生炉火 8 方向精灵 + 炉匣护肩 + 卧倒金鳞战甲动画（与本帧相机严格同帧零滞后）
	if hero_visual != null:
		var horiz_spd := Vector2(velocity.x, velocity.z).length()
		var anim := "Guard"
		var loop := true
		if not alive:
			anim = "Die1"
			loop = false
		elif is_prone:
			anim = "FireProne" if fire_anim_timer > 0.0 else ("Crawl" if horiz_spd > 0.35 else "Prone")
		elif fire_anim_timer > 0.0:
			anim = "FireUp"
		elif melee_anim_timer > 0.0:
			anim = "Cheer"
		elif horiz_spd > 0.45:
			anim = "Walk"
		hero_visual.set_prone_armor_active(is_prone and alive)
		hero_visual.play(anim, 11.0 if anim in ["Walk", "Crawl", "FireUp", "FireProne"] else 8.0, loop)
		# 翻滚/滑铲时略微压低身姿
		hero_visual.position.y = -0.32 if slide_timer > 0.0 else (-0.26 if roll_timer > 0.0 else 0.0)
		var cam_pos := camera.global_position if camera != null else (global_position + Vector3(0, 2.5, 4.5))
		hero_visual.update_visual(dt, _forward_flat(), cam_pos)

	# 金鳞护盾可见性与呼吸脉冲
	if shield_dome != null:
		shield_dome.visible = shield_hp > 0.0
		if shield_dome.visible:
			var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.035
			shield_dome.scale = Vector3(pulse, 0.72 if is_prone else 1.0, pulse)
			shield_dome.position.y = 0.48 if is_prone else 0.85
