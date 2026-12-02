class_name ChroniclesAllySoldier
extends Node3D
## 友军作战单位（纯正 RA2 兵种 + 犀牛坦克真 3D 原版体素网格 + 原版护甲/弹头克制）：
##   - E2 动员兵 / FLAKT 防空步兵 / SHK 磁暴步兵：纯正 RA2 2× 高清 8 方向全动作动态贴纸精灵
##   - HTNK 犀牛坦克 / TTNK 磁暴坦克：RA2 原版 .vxl/.hva 重烘真 3D 体素坦克 + 独立 3D 旋转炮塔 + Layer 8 防穿模壳

signal fired_at_enemy(from_pos: Vector3, enemy: Node3D, damage: float, weapon_style: String, warhead: String)
signal fired_shell(from_pos: Vector3, dir: Vector3, damage: float, warhead: String)
signal fired_at_structure(from_pos: Vector3, structure: Node3D, damage: float, weapon_style: String, warhead: String)
signal died(ally: Node3D, unit_kind: String)
signal paradrop_landed(ally: Node3D, unit_kind: String, pos: Vector3)

const PARADROP_DURATION: float = 4.0
const PARADROP_ALTITUDE: float = 26.0
const CHUTE_OPEN_FRAMES: int = 20
const CHUTE_OPEN_FPS: float = 18.0
const CHUTE_LOOP_START: int = 20
const CHUTE_LOOP_END: int = 39
const CHUTE_LOOP_FPS: float = 6.6666667

const UNIT_SPECS: Dictionary = {
	"E2": {
		"name": "动员兵",
		"art": "E2",
		"armor": "flak",
		"warhead": "SA",
		"hp": 220.0,
		"height": 1.68,
		"shadow": 0.44,
		"range": 26.0,
		"fire_interval": 0.72,
		"damage": 18.0,
		"anti_air": false,
		"attack_style": "bullet",
		"sfx_fire": "ConscriptAttack",
		"sfx_die": "ConscriptDie",
		"move_speed": 6.4,
		"is_vehicle": false,
	},
	"FLAKT": {
		"name": "防空步兵",
		"art": "FLAKT",
		"armor": "none",
		"warhead": "FlakWH",
		"hp": 250.0,
		"height": 1.78,
		"shadow": 0.48,
		"range": 42.0,
		"fire_interval": 0.58,
		"damage": 26.0,
		"anti_air": true,
		"attack_style": "flak",
		"sfx_fire": "FlakCannonAttack",
		"sfx_die": "FlakTroopDie",
		"move_speed": 6.2,
		"is_vehicle": false,
	},
	"SHK": {
		"name": "磁暴步兵",
		"art": "SHK",
		"armor": "plate",
		"warhead": "Electric",
		"hp": 360.0,
		"height": 1.84,
		"shadow": 0.52,
		"range": 23.0,
		"fire_interval": 1.15,
		"damage": 72.0,
		"anti_air": false,
		"attack_style": "tesla",
		"sfx_fire": "TeslaTroopAttack",
		"sfx_die": "TeslaTroopDie",
		"move_speed": 5.5,
		"is_vehicle": false,
	},
	"HTNK": {
		"name": "犀牛坦克",
		"art": "HTNK",
		"armor": "heavy",
		"warhead": "AP",
		"hp": 960.0,
		"height": 2.45,
		"shadow": 1.35,
		"range": 34.0,
		"fire_interval": 1.85,
		"damage": 135.0,
		"anti_air": false,
		"attack_style": "cannon",
		"sfx_fire": "RhinoTankAttack",
		"sfx_die": "Explosion13",
		"move_speed": 5.2,
		"is_vehicle": true,
	},
	"TTNK": {
		"name": "磁暴坦克",
		"art": "TTNK",
		"armor": "heavy",
		"warhead": "Electric",
		"hp": 860.0,
		"height": 2.55,
		"shadow": 1.35,
		"range": 32.0,
		"fire_interval": 1.60,
		"damage": 168.0,
		"anti_air": false,
		"attack_style": "tesla",
		"sfx_fire": "TeslaTankAttack",
		"sfx_die": "Explosion13",
		"move_speed": 5.6,
		"is_vehicle": true,
	},
}

var callsign: String = "新兵一号"
var unit_kind: String = "E2"
var spec: Dictionary = {}
var armor_class: String = "flak"
var warhead: String = "SA"
var is_core_squad: bool = false
var max_hp: float = 220.0
var hp: float = 220.0
var alive: bool = true
var is_vehicle: bool = false
var anti_air: bool = false
var attack_style: String = "bullet"

var vxl_model: ChroniclesVxl3D
var billboard: TpsRa2Billboard
var hp_bar_anchor: Node3D

var facing_dir: Vector3 = Vector3(0, 0, -1)
var turret_dir: Vector3 = Vector3(0, 0, -1)
var fire_cooldown: float = 0.8
var fire_anim_timer: float = 0.0
var damage: float = 18.0
var attack_range: float = 26.0
var follow_player: bool = false
var follow_offset: Vector3 = Vector3.ZERO
var move_speed: float = 6.2
var _visual_height: float = 1.68

# 伞兵空降状态（[4~7] / [9] 友军增援从运输机开伞空降，精确 4.0s 着陆投入战斗）
var is_paradrop: bool = false
var paradrop_elapsed: float = 0.0
var paradrop_duration: float = PARADROP_DURATION
var paradrop_start_alt: float = PARADROP_ALTITUDE
var paradrop_landing_pos: Vector3 = Vector3.ZERO
var paradrop_chute: TpsRa2Billboard = null
var paradrop_beacon: MeshInstance3D = null
var _paradrop_beacon_mat: StandardMaterial3D = null
var _paradrop_sway_seed: float = 0.0

func setup(p_callsign: String, pos: Vector3, p_kind: String = "E2", p_is_core: bool = true) -> void:
	callsign = p_callsign
	unit_kind = p_kind if UNIT_SPECS.has(p_kind) else "E2"
	spec = UNIT_SPECS[unit_kind]
	armor_class = str(spec.get("armor", ChroniclesCombatRules.armor_for_unit(unit_kind)))
	warhead = str(spec.get("warhead", "SA"))
	is_core_squad = p_is_core
	max_hp = float(spec.get("hp", 220.0)) * (1.8 if is_core_squad else 1.0)
	hp = max_hp
	alive = true
	is_vehicle = bool(spec.get("is_vehicle", false))
	anti_air = bool(spec.get("anti_air", false))
	attack_style = str(spec.get("attack_style", "bullet"))
	damage = float(spec.get("damage", 18.0))
	attack_range = float(spec.get("range", 26.0))
	move_speed = float(spec.get("move_speed", 6.2))
	global_position = Vector3(pos.x, 0.0, pos.z)
	fire_cooldown = randf_range(0.3, 0.85)

	var ally_hex := ChroniclesCatalog.ally_house_hex()
	var vis_h := float(spec.get("height", 1.68))
	if is_vehicle and ChroniclesVxl3D.has_vxl_3d(unit_kind):
		vxl_model = ChroniclesVxl3D.new()
		vxl_model.name = "AllyVxl3D"
		add_child(vxl_model)
		var vxl_span := 4.55 if unit_kind == "TTNK" else 4.65
		vxl_model.setup(unit_kind, ally_hex, vxl_span)
		_visual_height = vxl_model.get_head_height()
	else:
		var art_id := str(spec.get("art", "E2"))
		billboard = TpsRa2Billboard.new()
		billboard.name = "AllySprite"
		add_child(billboard)
		billboard.setup(art_id, ally_hex, vis_h, float(spec.get("shadow", 0.44)))
		billboard.play("Guard", 8.0, true, true)
		_visual_height = billboard.visible_head_y

	hp_bar_anchor = Node3D.new()
	hp_bar_anchor.name = "HpBar"
	hp_bar_anchor.position = Vector3(0.0, _visual_height + (0.65 if is_vehicle else 0.42), 0.0)
	add_child(hp_bar_anchor)

func refresh_house_color() -> void:
	var col := ChroniclesCatalog.ally_house_color()
	if vxl_model != null:
		vxl_model.set_house_color(col)
	if billboard != null:
		billboard.set_house_color(col)
	if is_instance_valid(paradrop_chute):
		paradrop_chute.set_house_color(col)
	if _paradrop_beacon_mat != null:
		_paradrop_beacon_mat.albedo_color = Color(col.r, col.g, col.b, 0.78)
		_paradrop_beacon_mat.emission = col

func get_head_bar_pos() -> Vector3:
	return global_position + Vector3(0.0, _visual_height + (0.65 if is_vehicle else 0.42), 0.0)

func paradrop_remaining() -> float:
	if not is_paradrop:
		return 0.0
	return maxf(0.0, paradrop_duration - paradrop_elapsed)

func start_paradrop(landing_pos: Vector3, duration: float = PARADROP_DURATION, altitude: float = PARADROP_ALTITUDE) -> void:
	_clear_paradrop_visuals()
	is_paradrop = true
	paradrop_elapsed = 0.0
	paradrop_duration = maxf(0.1, duration)
	paradrop_start_alt = maxf(2.0, altitude)
	paradrop_landing_pos = landing_pos
	_paradrop_sway_seed = randf() * TAU
	global_position = Vector3(landing_pos.x, landing_pos.y + paradrop_start_alt, landing_pos.z)

	if vxl_model != null:
		vxl_model.set_solid_collider_enabled(false)
	if billboard != null:
		billboard.play("Paradrop", 6.0, true, true)
		billboard.set_shadow_altitude(paradrop_start_alt)

	# 原版 RA2 PARACH 降落伞公告板（优先使用 2× 细节页 PARACH_0.png，保留原画白伞明暗，16..31 号伞面条纹严格跟随己方阵营色，伞绳底端像素级对齐头顶/车顶）
	var chute_mpp := 0.105 if is_vehicle else 0.056
	var ally_col := ChroniclesCatalog.ally_house_color()
	paradrop_chute = TpsRa2Billboard.new()
	paradrop_chute.name = "ParadropChute"
	add_child(paradrop_chute)
	paradrop_chute.setup("PARACH", ChroniclesCatalog.ally_house_hex(), 3.6, 0.0, chute_mpp, -5.0 * chute_mpp)
	paradrop_chute.allow_full_shp_frames = true
	paradrop_chute.position = Vector3(0.0, _visual_height * (0.86 if is_vehicle else 0.90), 0.0)
	paradrop_chute.set_static_frame(0)

	# 地面空降落点脉冲信标光环（随降落伞下降而收缩对焦，同步己方阵营色，着陆自动销毁）
	paradrop_beacon = MeshInstance3D.new()
	paradrop_beacon.name = "ParadropLandingBeacon"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.95 if is_vehicle else 1.05
	ring_mesh.outer_radius = 2.35 if is_vehicle else 1.32
	ring_mesh.rings = 18
	ring_mesh.ring_segments = 10
	paradrop_beacon.mesh = ring_mesh
	_paradrop_beacon_mat = StandardMaterial3D.new()
	_paradrop_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paradrop_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paradrop_beacon_mat.albedo_color = Color(ally_col.r, ally_col.g, ally_col.b, 0.78)
	_paradrop_beacon_mat.emission_enabled = true
	_paradrop_beacon_mat.emission = ally_col
	_paradrop_beacon_mat.emission_energy_multiplier = 1.4
	paradrop_beacon.material_override = _paradrop_beacon_mat
	paradrop_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paradrop_beacon.position = Vector3(0.0, -paradrop_start_alt + 0.08, 0.0)
	add_child(paradrop_beacon)

func complete_paradrop_immediately(emit_signal: bool = false) -> void:
	if not is_paradrop:
		return
	_finish_paradrop(emit_signal)

func _clear_paradrop_visuals() -> void:
	if is_instance_valid(paradrop_chute):
		paradrop_chute.queue_free()
	paradrop_chute = null
	if is_instance_valid(paradrop_beacon):
		paradrop_beacon.queue_free()
	paradrop_beacon = null
	_paradrop_beacon_mat = null

func _finish_paradrop(emit_signal: bool = true) -> void:
	is_paradrop = false
	paradrop_elapsed = paradrop_duration
	global_position = paradrop_landing_pos
	_clear_paradrop_visuals()
	if vxl_model != null:
		vxl_model.set_solid_collider_enabled(true)
	if billboard != null:
		billboard.set_shadow_altitude(0.0)
		billboard.play("Guard", 8.0, true, true)
	if emit_signal:
		paradrop_landed.emit(self, unit_kind, paradrop_landing_pos)

func _step_paradrop(dt: float, camera_pos: Vector3) -> void:
	paradrop_elapsed += dt
	var progress := clampf(paradrop_elapsed / maxf(0.01, paradrop_duration), 0.0, 1.0)
	var cur_alt := paradrop_start_alt * (1.0 - progress)
	var sway_amp := (1.0 - progress) * (0.28 if is_vehicle else 0.52)
	var sway_x := sin(paradrop_elapsed * 2.5 + _paradrop_sway_seed) * sway_amp
	var sway_z := cos(paradrop_elapsed * 2.0 + _paradrop_sway_seed * 0.7) * sway_amp * 0.65
	global_position = Vector3(
		paradrop_landing_pos.x + sway_x,
		paradrop_landing_pos.y + cur_alt,
		paradrop_landing_pos.z + sway_z
	)

	if is_instance_valid(paradrop_chute):
		var frame_idx := 0
		var open_sec := float(CHUTE_OPEN_FRAMES) / CHUTE_OPEN_FPS
		if paradrop_elapsed < open_sec:
			frame_idx = clampi(floori(paradrop_elapsed * CHUTE_OPEN_FPS), 0, CHUTE_OPEN_FRAMES - 1)
		else:
			var loop_span := CHUTE_LOOP_END - CHUTE_LOOP_START + 1
			var loop_age := paradrop_elapsed - open_sec
			frame_idx = CHUTE_LOOP_START + posmod(floori(loop_age * CHUTE_LOOP_FPS), loop_span)
		paradrop_chute.set_static_frame(frame_idx)
		paradrop_chute.update_visual(dt, facing_dir, camera_pos)

	if is_instance_valid(paradrop_beacon):
		paradrop_beacon.position = Vector3(-sway_x, -cur_alt + 0.08, -sway_z)
		var pulse := 1.0 + 0.08 * sin(paradrop_elapsed * 9.0)
		var shrink := lerpf(1.18, 0.78, progress) * pulse
		paradrop_beacon.scale = Vector3(shrink, 1.0, shrink)
		if _paradrop_beacon_mat != null:
			_paradrop_beacon_mat.albedo_color.a = lerpf(0.82, 0.35, progress)

	if vxl_model != null:
		vxl_model.update_pose(dt, facing_dir, turret_dir)
	elif billboard != null:
		billboard.set_shadow_altitude(cur_alt)
		billboard.play("Paradrop", 6.0, true)
		billboard.update_visual(dt, facing_dir, camera_pos)

	if paradrop_elapsed >= paradrop_duration:
		_finish_paradrop(true)

func reposition(pos: Vector3, p_follow: bool = false, p_offset: Vector3 = Vector3.ZERO) -> void:
	complete_paradrop_immediately(false)
	global_position = Vector3(pos.x, pos.y, pos.z)
	follow_player = p_follow
	follow_offset = p_offset
	fire_anim_timer = 0.0
	hp = max_hp

func take_damage(amount: float) -> bool:
	if not alive or amount <= 0.0:
		return false
	hp = maxf(0.0, hp - amount)
	if vxl_model != null:
		vxl_model.trigger_hit_flash(0.14)
	if billboard != null:
		billboard.trigger_hit_flash(0.14)
	if is_core_squad and hp < max_hp * 0.20:
		hp = max_hp * 0.20
	if hp <= 0.0 and not is_core_squad:
		alive = false
		if vxl_model != null:
			vxl_model.set_solid_collider_enabled(false)
		Ra2Sfx.play(str(spec.get("sfx_die", "ConscriptDie")), Vector2.INF)
		died.emit(self, unit_kind)
		queue_free()
		return true
	return false

func step_ally(
	dt: float,
	enemies: Array,
	camera_pos: Vector3,
	player_pos: Vector3 = Vector3.INF,
	enemy_structures: Array = [],
	arena_half_x: float = 38.0,
	arena_half_z: float = 44.0
) -> void:
	if not alive:
		return
	if is_paradrop:
		_step_paradrop(dt, camera_pos)
		return
	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - dt)
	if fire_anim_timer > 0.0:
		fire_anim_timer = maxf(0.0, fire_anim_timer - dt)
	if is_core_squad and hp < max_hp:
		hp = minf(max_hp, hp + 8.0 * dt)

	var nearest: ChroniclesEnemyActor = null
	var best_pri := 9999.0
	var shielded_boss_fallback: ChroniclesEnemyActor = null
	var chase_target_pos := Vector3.INF
	var chase_best_pri := 9999.0
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if not is_instance_valid(e) or not e.alive:
			continue
		if e.airborne and not anti_air and warhead in ["AP", "Electric"]:
			continue
		var d := global_position.distance_to(e.global_position)
		# 巨型 Boss（如终极光棱泰坦）拥有超大体型外壳与高耸轮廓，计入体型半径与中远距集火宽容，防止拉扯躲弹幕时友军够不着发呆
		var boss_range_bonus := (float(e.spec.get("radius", 2.8)) + 7.5) if e.is_boss else 0.0
		var eff_d := maxf(0.0, d - boss_range_bonus)
		if eff_d > attack_range:
			# 记录射程外的高优先追击目标（用于主动前压接敌，不再窝在主角身后发呆）
			var c_pri := eff_d - (14.0 if (e.is_boss and not e.boss_shielded) else 0.0)
			if e.is_boss and e.boss_shielded:
				c_pri += 18.0
			if c_pri < chase_best_pri:
				chase_best_pri = c_pri
				chase_target_pos = e.global_position
			continue
		if e.is_boss and e.boss_shielded:
			shielded_boss_fallback = e
			continue
		var pri := eff_d
		if anti_air and e.airborne:
			pri -= 32.0
		elif unit_kind in ["SHK", "HTNK", "TTNK"] and (e.is_vehicle or e.is_boss):
			pri -= 20.0
		elif e.is_boss:
			pri -= 12.0
		elif unit_kind == "E2" and not e.is_vehicle and not e.airborne:
			pri -= 10.0
		if pri < best_pri:
			best_pri = pri
			nearest = e

	var target_struct: ChroniclesEnemyStructure = null
	if nearest == null and not enemy_structures.is_empty():
		var best_s := attack_range
		for st_raw in enemy_structures:
			var st := st_raw as ChroniclesEnemyStructure
			if not is_instance_valid(st) or not st.alive or not st.active:
				continue
			if not ChroniclesCombatRules.can_warhead_hurt(warhead, st.armor_class, false):
				continue
			var ds := maxf(0.0, global_position.distance_to(st.global_position) - (st.hit_radius + 3.5))
			if ds <= best_s:
				best_s = ds
				target_struct = st
			elif ds - 10.0 < chase_best_pri:
				chase_best_pri = ds - 10.0
				chase_target_pos = st.global_position
	if nearest == null and target_struct == null and shielded_boss_fallback != null:
		nearest = shielded_boss_fallback

	var moving := false
	if follow_player and player_pos.is_finite():
		var desired := Vector3(player_pos.x + follow_offset.x, 0.0, player_pos.z + follow_offset.z)
		var dist_to_player_now := Vector2(global_position.x - player_pos.x, global_position.z - player_pos.z).length()
		var has_active_target := nearest != null or target_struct != null
		var active_tpos := nearest.global_position if nearest != null else (target_struct.global_position if target_struct != null else Vector3.INF)
		var active_tdist := global_position.distance_to(active_tpos) if active_tpos.is_finite() else 9999.0
		if has_active_target and dist_to_player_now <= 16.0:
			# 已经伴随在主角 16m 内并锁定目标：若处于射程临界外沿则向前贴近至舒适火力位，否则原地稳态架炮输出不后撤
			if active_tdist > attack_range * 0.82 and active_tpos.is_finite():
				var to_t := Vector3(active_tpos.x - global_position.x, 0.0, active_tpos.z - global_position.z)
				if to_t.length_squared() > 1.0:
					var t_dir := to_t.normalized()
					var side_t := Vector3(-t_dir.z, 0.0, t_dir.x)
					desired = active_tpos - t_dir * maxf(8.5, attack_range * 0.72) + side_t * clampf(follow_offset.x, -6.5, 6.5)
				else:
					desired = global_position
			else:
				desired = global_position
		elif not has_active_target and chase_target_pos.is_finite():
			# 若当前射程内无任何可打目标但场上存在敌方 Boss/充能塔/敌兵，则主动向目标方向前压至有效射程内展开扇形火力
			var to_c := Vector3(chase_target_pos.x - global_position.x, 0.0, chase_target_pos.z - global_position.z)
			if to_c.length_squared() > 1.0:
				var c_dir := to_c.normalized()
				var side_vec := Vector3(-c_dir.z, 0.0, c_dir.x)
				var stand_off := maxf(8.5, attack_range * 0.72)
				var engage_pt := chase_target_pos - c_dir * stand_off + side_vec * clampf(follow_offset.x * 1.15, -7.5, 7.5)
				# 放宽前压伴随上限至 36m，确保玩家在 Boss 战拉远躲 3D 弹幕时，步兵与坦克依然能够牢牢顶到射程内输出
				var p_to_e := Vector3(engage_pt.x - player_pos.x, 0.0, engage_pt.z - player_pos.z)
				if p_to_e.length() > 36.0:
					engage_pt = player_pos + p_to_e.normalized() * 36.0
				desired = engage_pt
		desired.x = clampf(desired.x, -arena_half_x, arena_half_x)
		desired.z = clampf(desired.z, -arena_half_z, arena_half_z)
		var to_slot := desired - global_position
		to_slot.y = 0.0
		var dist := to_slot.length()
		if dist > 2.0:
			var step_dir := to_slot / dist
			var step_len := minf(dist, move_speed * dt)
			var next_pos := global_position + step_dir * step_len
			# 重型载具跟随时保持与主角的安全距离，绝不直接碾入主角/相机内部导致穿壳
			var min_player_gap := 3.6 if is_vehicle else 1.2
			var to_next_player := Vector2(next_pos.x - player_pos.x, next_pos.z - player_pos.z)
			if to_next_player.length() >= min_player_gap or to_next_player.length() > Vector2(global_position.x - player_pos.x, global_position.z - player_pos.z).length():
				global_position = next_pos
				facing_dir = step_dir
				moving = true

	var muzzle := global_position + Vector3(0.0, _visual_height * 0.72, 0.0)
	if is_vehicle:
		muzzle += turret_dir * 1.85
	if nearest != null:
		var delta := nearest.global_position - global_position
		var flat := Vector3(delta.x, 0.0, delta.z)
		if flat.length_squared() > 0.01:
			turret_dir = flat.normalized()
			if not is_vehicle or not moving:
				facing_dir = turret_dir
		if fire_cooldown <= 0.0:
			var base_iv := float(spec.get("fire_interval", 0.78))
			fire_cooldown = base_iv * randf_range(0.90, 1.12)
			fire_anim_timer = 0.28
			var fire_style := attack_style
			var fire_sfx := str(spec.get("sfx_fire", "ConscriptAttack"))
			if unit_kind == "FLAKT":
				fire_style = "flak" if nearest.airborne else "flak_ground"
				fire_sfx = "FlakTrackAttackAir" if nearest.airborne else "FlakTrackAttackGround"
			Ra2Sfx.play(fire_sfx, Vector2.INF)
			if vxl_model != null:
				vxl_model.trigger_recoil(0.22)
			if fire_style == "cannon":
				var sdir := (nearest.get_center_pos() - muzzle).normalized()
				fired_shell.emit(muzzle, sdir, damage, warhead)
			else:
				fired_at_enemy.emit(muzzle, nearest, damage, fire_style, warhead)
	elif target_struct != null:
		var delta_s := target_struct.global_position - global_position
		var flat_s := Vector3(delta_s.x, 0.0, delta_s.z)
		if flat_s.length_squared() > 0.01:
			turret_dir = flat_s.normalized()
			if not is_vehicle or not moving:
				facing_dir = turret_dir
		if fire_cooldown <= 0.0:
			fire_cooldown = float(spec.get("fire_interval", 0.78)) * randf_range(0.92, 1.10)
			fire_anim_timer = 0.28
			var fire_style_s := "flak_ground" if unit_kind == "FLAKT" else attack_style
			var fire_sfx_s := "FlakTrackAttackGround" if unit_kind == "FLAKT" else str(spec.get("sfx_fire", "ConscriptAttack"))
			Ra2Sfx.play(fire_sfx_s, Vector2.INF)
			if vxl_model != null:
				vxl_model.trigger_recoil(0.22)
			if fire_style_s == "cannon":
				var sdir := (target_struct.get_center_pos() - muzzle).normalized()
				fired_shell.emit(muzzle, sdir, damage, warhead)
			else:
				fired_at_structure.emit(muzzle, target_struct, damage, fire_style_s, warhead)

	if vxl_model != null:
		vxl_model.update_pose(dt, facing_dir, turret_dir)
	elif billboard != null:
		var anim := "FireUp" if fire_anim_timer > 0.0 else ("Walk" if moving else "Guard")
		billboard.play(anim, 10.0 if moving else 9.0, true)
		billboard.update_visual(dt, facing_dir, camera_pos)
