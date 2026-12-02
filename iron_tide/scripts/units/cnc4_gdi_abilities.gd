class_name Cnc4GdiAbilities
extends RefCounted
## EA C&C4 Tiberian Twilight native unit active/passive abilities & weapon passives:
## - C4GDI_TROOPER: Q 战术冲刺 (Sprint: +50% speed, +50% dodge/armor, 10s, CD 24s)
##                  E 喷气跃迁 (Jump Jets: 300px arc leap over obstacles/cliffs, JMP1/2/3 anims, CD 18s)
##                  Passive 战地急救包 (Medkits: out-of-combat +12 HP/s self-heal)
## - C4GDI_HUNTER:  Q 超载穿甲 (Overcharge AP: +30% atk/rof + Veteran purple-blue 3D FXGDICANNON, 8s, CD 22s)
## - C4GDI_TITAN:   Q 双联过载激光 (Twin Overcharge Laser: unlocks FXWEAPON02 twin beam + +20% atk, 8s, CD 25s)
##                  Passive 穿透致残激光 (EA LineDamageNugget line pierce + 2.0s 25% slow)
## - C4GDI_ORCA:    Q 紧急装填 (Rapid Reload: resets cooldown + 5s rapid salvo & +25% kiting speed, CD 18s)
## - C4GDI_GUARDIAN: Passive 震荡减速重炮 (EA AttributeModifier_GDIStructureCSlowdown: 5.0s 50% slow)

const PRIMARY := {
	"C4GDI_TROOPER": "allied_cnc4_sprint",
	"C4GDI_HUNTER": "allied_cnc4_overcharge",
	"C4GDI_TITAN": "allied_cnc4_twin_laser",
	"C4GDI_ORCA": "allied_cnc4_reload",
}
const SPECIAL := {
	"C4GDI_TROOPER": "allied_cnc4_jump",
}

const SPECS := {
	"allied_cnc4_sprint": {
		"name": "战术冲刺",
		"desc": "EA 原版 GDI 步兵冲刺：持续 10 秒移速提升 50%、闪避率提升 50%（大量触发敌方攻击 MISS，冷却 24 秒）。",
		"cooldown": 24.0,
		"duration": 10.0,
		"targeted": false,
		"glyph": "move",
	},
	"allied_cnc4_jump": {
		"name": "喷气跃迁",
		"desc": "EA 原版突击喷气背包：指定 300px 内空地沿高抛弧线跃过悬崖、围墙或水面（冷却 18 秒）。",
		"cooldown": 18.0,
		"duration": 1.15,
		"targeted": true,
		"range": 300.0,
		"glyph": "deploy",
	},
	"allied_cnc4_overcharge": {
		"name": "超载穿甲",
		"desc": "猎手磁轨炮超载：持续 8 秒伤害与射速各提升 30%，并切换发射强化紫蓝 3D 穿甲弹（冷却 22 秒）。",
		"cooldown": 22.0,
		"duration": 8.0,
		"targeted": false,
		"glyph": "attack",
	},
	"allied_cnc4_twin_laser": {
		"name": "双联过载激光",
		"desc": "激活泰坦 Mk.II 副炮：持续 8 秒切换双联穿透激光齐射、激光伤害 +20% 并强化破闪避（-50%）与减速（冷却 25 秒）。",
		"cooldown": 25.0,
		"duration": 8.0,
		"targeted": false,
		"glyph": "attack",
	},
	"allied_cnc4_reload": {
		"name": "紧急装填",
		"desc": "EA 原版急速装弹：立即补满奥卡 5 发导弹弹匣并重置冷却，获得 5 秒高速游走机动（冷却 18 秒）。",
		"cooldown": 18.0,
		"duration": 5.0,
		"targeted": false,
		"glyph": "attack",
	},
}

const ORCA_CLIP_MAX := 5
const ORCA_SINGLE_RELOAD := 2.00
const TITAN_PREATTACK := 1.00

static func handles_id(skill_id: String) -> bool:
	return SPECS.has(skill_id)

static func primary_for(unit_id: String) -> String:
	return str(PRIMARY.get(unit_id, ""))

static func special_for(unit_id: String) -> String:
	return str(SPECIAL.get(unit_id, ""))

static func definitions_for(unit) -> Array:
	var rows: Array = []
	var pid := primary_for(unit.unit_id)
	if not pid.is_empty():
		var s: Dictionary = SPECS[pid]
		rows.append([pid.trim_prefix("allied_"), s.name, s.desc, bool(s.targeted)])
	var sid := special_for(unit.unit_id)
	if not sid.is_empty():
		var s2: Dictionary = SPECS[sid]
		rows.append([sid.trim_prefix("allied_"), s2.name, s2.desc, bool(s2.targeted)])
	return rows

static func setup_ability(ability: Ability) -> void:
	if not SPECS.has(ability.id):
		return
	var s: Dictionary = SPECS[ability.id]
	ability.cooldown = float(s.cooldown)
	ability.duration = float(s.duration)
	if s.has("range"):
		ability.radius = float(s.range)

static func _state(unit) -> Dictionary:
	if not unit.special.has("cnc4_ab"):
		unit.special["cnc4_ab"] = {}
	return unit.special["cnc4_ab"]

static func _cd_left(unit, id: String) -> float:
	return maxf(0.0, float(_state(unit).get("cd_" + id, 0.0)))

static func _active_left(unit, id: String) -> float:
	return maxf(0.0, float(_state(unit).get("act_" + id, 0.0)))

static func is_active(unit, id: String) -> bool:
	return is_instance_valid(unit) and _active_left(unit, id) > 0.0

static func info(unit, ability: Ability) -> Dictionary:
	var id := ability.id
	var s: Dictionary = SPECS.get(id, {})
	var cd_max := float(s.get("cooldown", 20.0))
	var cd := _cd_left(unit, id)
	var act := _active_left(unit, id)
	var jumping: bool = unit.special.has("cnc4_jump")
	var ready: bool = AlliedAbilities.alive(unit) and unit.embarked_in == null and not AlliedAbilities.frozen(unit) and unit._stun_timer <= 0.0 and cd <= 0.01 and not jumping
	return {
		"id": id,
		"name": str(s.get("name", ability.display_name)),
		"desc": str(s.get("desc", ability.desc)),
		"ready": ready,
		"cd_left": cd,
		"cooldown": cd_max,
		"cd_frac": clampf(cd / maxf(0.1, cd_max), 0.0, 1.0),
		"active": act > 0.0,
		"toggle": false,
		"glyph": str(s.get("glyph", "attack")),
		"icon": GameData.ra2_cameo_path(unit.unit_id),
	}

static func use(unit, id: String, point := Vector2.INF) -> bool:
	if not SPECS.has(id):
		return false
	if not AlliedAbilities.alive(unit) or unit.embarked_in != null or AlliedAbilities.frozen(unit) or unit._stun_timer > 0.0:
		return false
	if unit.special.has("cnc4_jump") or _cd_left(unit, id) > 0.01:
		return false
	var s: Dictionary = SPECS[id]
	var st := _state(unit)
	match id:
		"allied_cnc4_sprint":
			st["cd_" + id] = float(s.cooldown)
			st["act_" + id] = float(s.duration)
			unit.add_buff("speed", float(s.duration), 0.50, "战术冲刺")
			unit.add_buff("defense", float(s.duration), 0.25, "战术冲刺")
			Cnc4GdiFx.spawn_repair_pulse(unit.global_position, 28.0, Color(0.38, 0.85, 1.0, 0.90))
			Ra2Sfx.play_voice(unit.data, "move", unit.global_position, 250)
			return true
		"allied_cnc4_jump":
			var world = unit._battle_world()
			if world == null or not point.is_finite():
				return false
			var dest: Vector2 = point
			var delta: Vector2 = dest - unit.global_position
			var dist: float = delta.length()
			if dist < 24.0:
				return false
			if dist > float(s.range):
				dest = unit.global_position + delta.normalized() * float(s.range)
			if world.path_service != null:
				dest = world.path_service.nearest_reachable(dest, unit.global_position)
			if not dest.is_finite() or dest.distance_to(unit.global_position) < 20.0:
				return false
			st["cd_" + id] = float(s.cooldown)
			st["act_" + id] = float(s.duration)
			unit.order_stop()
			unit.hull_angle = (dest - unit.global_position).angle()
			unit.special["cnc4_jump"] = {
				"start": unit.global_position,
				"end": dest,
				"age": 0.0,
				"dur": clampf(dest.distance_to(unit.global_position) / 265.0, 0.65, 1.18),
				"jet_acc": 0.0,
			}
			Cnc4GdiFx.spawn_repair_pulse(unit.global_position, 32.0, Color(0.45, 0.82, 1.0, 0.92))
			Ra2Sfx.play_voice(unit.data, "move", unit.global_position, 200)
			return true
		"allied_cnc4_overcharge":
			st["cd_" + id] = float(s.cooldown)
			st["act_" + id] = float(s.duration)
			unit.add_buff("attack", float(s.duration), 0.30, "超载穿甲")
			unit._cd_timer = minf(unit._cd_timer, 0.15)
			Cnc4GdiFx.spawn_repair_pulse(unit.global_position, 38.0, Color(0.55, 0.42, 1.0, 0.92))
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
		"allied_cnc4_twin_laser":
			st["cd_" + id] = float(s.cooldown)
			st["act_" + id] = float(s.duration)
			unit.add_buff("attack", float(s.duration), 0.20, "双联过载激光")
			unit._cd_timer = minf(unit._cd_timer, 0.20)
			Cnc4GdiFx.spawn_repair_pulse(unit.global_position, 44.0, Color(0.32, 0.78, 1.0, 0.95))
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
		"allied_cnc4_reload":
			st["cd_" + id] = float(s.cooldown)
			st["act_" + id] = float(s.duration)
			st["clip_ammo"] = clip_max(unit)
			st["clip_reload_acc"] = 0.0
			st["clip_reloading"] = false
			st["orca_ammo"] = ORCA_CLIP_MAX
			st["orca_reload_acc"] = 0.0
			unit._cd_timer = 0.0
			unit.add_buff("speed", float(s.duration), 0.25, "紧急装填")
			Cnc4GdiFx.spawn_repair_pulse(unit.global_position, 36.0, Color(0.42, 0.88, 1.0, 0.90))
			Ra2Sfx.play_voice(unit.data, "ammo_reloaded", unit.global_position, 120)
			Ra2Sfx.play_voice(unit.data, "attack", unit.global_position, 250)
			return true
	return false

static func tick(unit, delta: float) -> void:
	if not AlliedAbilities.alive(unit) or not unit.data.has("cnc4_model"):
		return
	var st := _state(unit)
	for k in st.keys():
		if k.begins_with("cd_") or k.begins_with("act_"):
			var v := float(st[k]) - delta
			if v <= 0.0:
				st.erase(k)
			else:
				st[k] = v

	# Active fire-rate boost for Hunter Overcharge / Orca Rapid Reload
	if is_active(unit, "allied_cnc4_overcharge") and unit._cd_timer > 0.0:
		unit._cd_timer = maxf(0.0, unit._cd_timer - delta * 0.30)
	if is_active(unit, "allied_cnc4_reload") and unit._cd_timer > 0.0:
		unit._cd_timer = maxf(0.0, unit._cd_timer - delta * 0.65)

	# Tick dodge debuffs (applied by Titan laser / Guardian cannon)
	if unit.special.has("cnc4_dodge_debuff_t"):
		var dt_left := float(unit.special["cnc4_dodge_debuff_t"]) - delta
		if dt_left <= 0.0:
			unit.special.erase("cnc4_dodge_debuff_t")
			unit.special.erase("cnc4_dodge_debuff_v")
		else:
			unit.special["cnc4_dodge_debuff_t"] = dt_left

	# Titan Mk.II EA PreAttackDelay (1.0s muzzle charge-up before laser discharge)
	if unit.unit_id == "C4GDI_TITAN" and unit.special.has("cnc4_preattack"):
		var pre_t := float(unit.special["cnc4_preattack"]) - delta
		if pre_t <= 0.0:
			unit.special["cnc4_preattack"] = 0.0
			unit.special["cnc4_preattack_ready"] = true
		else:
			unit.special["cnc4_preattack"] = pre_t
		if not AlliedAbilities.alive(unit.attack_target):
			unit.special.erase("cnc4_preattack")
			unit.special.erase("cnc4_preattack_ready")

	# Unified EA C&C4 Clip / Reload system (Orca ONE_AT_A_TIME + Crawlers/Turrets AUTO clip reload)
	tick_clip(unit, delta)

	# Track time since last HP loss without relying on private Unit internals
	var prev_hp := float(st.get("last_hp", unit.hp))
	var hurt_age := float(st.get("hurt_age", 99.0)) + delta
	if unit.hp < prev_hp - 0.1:
		hurt_age = 0.0
	st["last_hp"] = unit.hp
	st["hurt_age"] = hurt_age

	# Defense Crawler MCV Energy Shield regen
	tick_shield(unit, delta)

	# Zone Trooper EA passive: Medkits out-of-combat auto-heal (+12 HP/s)
	if unit.unit_id == "C4GDI_TROOPER" and unit.hp < unit.max_hp:
		if hurt_age >= 3.0:
			unit.hp = minf(unit.max_hp, unit.hp + 12.0 * delta)

	# Zone Trooper active jump-jet ballistic flight (JMP1 -> JMP2 -> JMP3 + jetpack flames)
	if unit.special.has("cnc4_jump"):
		var j: Dictionary = unit.special["cnc4_jump"]
		j["age"] = float(j["age"]) + delta
		var dur := maxf(0.25, float(j["dur"]))
		var t := clampf(float(j["age"]) / dur, 0.0, 1.0)
		var start: Vector2 = j["start"]
		var dest: Vector2 = j["end"]
		unit.global_position = start.lerp(dest, t)
		unit.velocity = Vector2.ZERO
		# EA BezierProjectile high-arc jump (peak ~92px)
		var height := sin(t * PI) * 92.0
		unit.special["walker_height"] = height
		j["jet_acc"] = float(j.get("jet_acc", 0.0)) + delta
		if float(j["jet_acc"]) >= 0.05:
			j["jet_acc"] = 0.0
			var layer := Cnc4GdiFx._layer()
			if layer != null:
				layer.spawn_sprite("FXPropaneBlast_6x6_02", unit.global_position, 14.0, 26.0, 0.24, Color(0.42, 0.82, 1.0, 0.92), true, 1.4, 6, 6, 0.0, Vector2(0, 10.0), -height)
				layer.spawn_sprite("FXSmoke4x", unit.global_position, 12.0, 28.0, 0.45, Color(0.76, 0.78, 0.82, 0.42), false, 1.0, 2, 2, randf() * TAU, Vector2.ZERO, -height)
		if t >= 1.0:
			unit.global_position = dest
			unit.special.erase("cnc4_jump")
			unit.special.erase("walker_height")
			Cnc4GdiFx.spawn_repair_pulse(dest, 26.0, Color(0.75, 0.85, 0.95, 0.72))
		unit.queue_redraw()
		return

	# AI auto-cast for enemy/AI C&C4 units (player native Q/E stays under player control; suppressed in perf benchmarks)
	if unit.side != "ally" and not preload("res://scripts/units/auto_w.gd").benchmark_suppressed():
		_tick_auto(unit, delta)

static func _tick_auto(unit, delta: float) -> void:
	var st := _state(unit)
	var acc := float(st.get("auto_acc", 0.0)) + delta
	if acc < 0.45:
		st["auto_acc"] = acc
		return
	st["auto_acc"] = 0.0
	var has_target: bool = AlliedAbilities.alive(unit.attack_target)
	var dist: float = unit.global_position.distance_to(unit.attack_target.global_position) if has_target else 9999.0
	var rng := float(unit.weapon.get("range", 280.0))
	match unit.unit_id:
		"C4GDI_TROOPER":
			var hurt_age := float(st.get("hurt_age", 99.0))
			if hurt_age < 1.5 or (has_target and dist > rng * 0.9 and dist < rng * 1.8):
				use(unit, "allied_cnc4_sprint")
			elif has_target and dist > rng * 1.15 and dist <= 310.0 and unit.hp >= unit.max_hp * 0.55:
				var approach_pt: Vector2 = unit.attack_target.global_position + unit.attack_target.global_position.direction_to(unit.global_position) * (rng * 0.72)
				use(unit, "allied_cnc4_jump", approach_pt)
		"C4GDI_HUNTER":
			if has_target and dist <= rng * 1.05:
				use(unit, "allied_cnc4_overcharge")
		"C4GDI_TITAN":
			if has_target and dist <= rng * 1.05:
				use(unit, "allied_cnc4_twin_laser")
		"C4GDI_ORCA":
			var ammo := orca_ammo(unit)
			if has_target and dist <= rng * 1.05 and (ammo <= 1 or unit._cd_timer > 0.6):
				if not use(unit, "allied_cnc4_reload") and ammo <= 0 and not unit.has_move_order:
					# EA GDIAircraftA UseKitingBehavior: kite away while reloading empty clip
					var away: Vector2 = unit.attack_target.global_position.direction_to(unit.global_position)
					if away.is_zero_approx():
						away = Vector2.RIGHT
					unit.order_move(unit.global_position + away * 190.0)

static func clip_spec(actor) -> Dictionary:
	if not is_instance_valid(actor):
		return {}
	var w = actor.get("weapon")
	if w is Dictionary:
		var cs = (w as Dictionary).get("cnc4_clip", null)
		if cs is Dictionary and int((cs as Dictionary).get("size", 0)) > 0:
			return cs
	return {}

static func clip_max(actor) -> int:
	var cs := clip_spec(actor)
	if not cs.is_empty():
		return int(cs.get("size", 1))
	if is_instance_valid(actor) and actor is Unit and (actor as Unit).unit_id == "C4GDI_ORCA":
		return ORCA_CLIP_MAX
	return 0

static func clip_ammo(actor) -> int:
	var cmax := clip_max(actor)
	if cmax <= 0:
		return 0
	var st := _state(actor)
	if st.has("clip_ammo"):
		return int(st["clip_ammo"])
	if st.has("orca_ammo"):
		return int(st["orca_ammo"])
	return cmax

static func clip_reload_frac(actor) -> float:
	var cs := clip_spec(actor)
	if cs.is_empty():
		return 0.0
	var st := _state(actor)
	var mode := str(cs.get("reload_mode", "auto"))
	var reload_t := maxf(0.1, float(cs.get("clip_reload_time", 4.0)))
	if mode == "one_at_a_time":
		var cmax := maxi(1, int(cs.get("size", 5)))
		if clip_ammo(actor) >= cmax:
			return 0.0
		var single_t := reload_t / float(cmax)
		return clampf(float(st.get("clip_reload_acc", 0.0)) / single_t, 0.0, 1.0)
	if not bool(st.get("clip_reloading", false)):
		return 0.0
	return clampf(float(st.get("clip_reload_acc", 0.0)) / reload_t, 0.0, 1.0)

static func tick_clip(actor, delta: float) -> void:
	var cs := clip_spec(actor)
	if cs.is_empty():
		return
	var st := _state(actor)
	var cmax := maxi(1, int(cs.get("size", 1)))
	var ammo := int(st.get("clip_ammo", cmax))
	var mode := str(cs.get("reload_mode", "auto"))
	var reload_t := maxf(0.1, float(cs.get("clip_reload_time", 4.0)))
	var rate := 2.2 if (actor is Unit and is_active(actor, "allied_cnc4_reload")) else 1.0
	if mode == "one_at_a_time":
		if ammo < cmax:
			var single_t := reload_t / float(cmax)
			var racc := float(st.get("clip_reload_acc", 0.0)) + delta * rate
			if racc >= single_t:
				racc -= single_t
				ammo = mini(cmax, ammo + 1)
				st["clip_ammo"] = ammo
				st["orca_ammo"] = ammo
				if ammo >= cmax:
					Ra2Sfx.play_voice(actor.data, "ammo_reloaded", actor.global_position, 180)
				else:
					Ra2Sfx.play_voice(actor.data, "ammo_load", actor.global_position, 180)
				actor.queue_redraw()
			st["clip_reload_acc"] = racc
		else:
			st["clip_ammo"] = ammo
			st["orca_ammo"] = ammo
			st["clip_reload_acc"] = 0.0
	else:
		if bool(st.get("clip_reloading", false)) or ammo <= 0:
			st["clip_reloading"] = true
			var racc := float(st.get("clip_reload_acc", 0.0)) + delta * rate
			if racc >= reload_t:
				st["clip_ammo"] = cmax
				st["clip_reload_acc"] = 0.0
				st["clip_reloading"] = false
				actor.queue_redraw()
			else:
				st["clip_reload_acc"] = racc
				actor.queue_redraw()

static func orca_ammo(unit) -> int:
	if not is_instance_valid(unit) or unit.unit_id != "C4GDI_ORCA":
		return ORCA_CLIP_MAX
	return clip_ammo(unit)

static func on_actor_shot(actor) -> void:
	if not is_instance_valid(actor):
		return
	var cs := clip_spec(actor)
	if not cs.is_empty():
		var st := _state(actor)
		var cmax := maxi(1, int(cs.get("size", 1)))
		var ammo := maxi(0, int(st.get("clip_ammo", cmax)) - 1)
		st["clip_ammo"] = ammo
		if actor is Unit and (actor as Unit).unit_id == "C4GDI_ORCA":
			st["orca_ammo"] = ammo
		st["clip_reload_acc"] = 0.0
		if ammo <= 0 and str(cs.get("reload_mode", "auto")) != "one_at_a_time":
			st["clip_reloading"] = true
		actor.queue_redraw()
	if actor is Unit and (actor as Unit).unit_id == "C4GDI_TITAN":
		actor.special.erase("cnc4_preattack")
		actor.special.erase("cnc4_preattack_ready")

static func on_unit_shot(unit) -> void:
	on_actor_shot(unit)

## Gate called from Unit._try_fire_ready() and Building._fire() for PreAttackDelay & unified C&C4 clip reload
static func prepare_fire(actor, _target) -> bool:
	if not is_instance_valid(actor) or not actor.data.has("cnc4_model"):
		return true
	var cs := clip_spec(actor)
	if not cs.is_empty():
		var st := _state(actor)
		if bool(st.get("clip_reloading", false)) or clip_ammo(actor) <= 0:
			return false
	if actor is Unit and (actor as Unit).unit_id == "C4GDI_TITAN":
		var pre_dur := float((actor as Unit).weapon.get("pre_attack_delay", TITAN_PREATTACK))
		if actor.special.get("cnc4_preattack_ready", false):
			actor.special.erase("cnc4_preattack_ready")
			actor.special.erase("cnc4_preattack")
			return true
		if not actor.special.has("cnc4_preattack"):
			actor.special["cnc4_preattack"] = pre_dur
			actor.special["cnc4_preattack_total"] = pre_dur
		return false
	return true

## EA C&C4 CombatChain (WeaponCategory vs Armor): STRONG (+25% dmg + purple-blue Veteran FX), WEAK (-20%), EQUAL (1.0)
static func combat_chain(weapon: Dictionary, target) -> String:
	var cat := str(weapon.get("cnc4_category", "")).to_upper()
	if cat.is_empty() or not is_instance_valid(target):
		return "EQUAL"
	var is_bldg := target is Building
	var is_air := (target is Unit) and (target as Unit).is_air_target()
	var armor := str(target.get("armor")).to_lower()
	var is_inf := (target is Unit) and str((target as Unit).data.get("role", "")) == "infantry"
	match cat:
		"CANNON":
			if not is_bldg and not is_air and not is_inf and armor in ["heavy", "medium"]:
				return "STRONG"
			if is_inf:
				return "WEAK"
		"MISSILE":
			if is_air or (not is_bldg and armor in ["light", "flak", "none"]):
				return "STRONG"
			if is_bldg:
				return "WEAK"
		"LASER":
			if is_bldg or armor in ["heavy", "steel", "structure"]:
				return "STRONG"
			if is_inf:
				return "WEAK"
		"BLAST":
			if is_bldg or is_inf:
				return "STRONG"
			if is_air:
				return "WEAK"
	return "EQUAL"

static func combat_chain_mult(weapon: Dictionary, target) -> float:
	match combat_chain(weapon, target):
		"STRONG": return 1.25
		"WEAK": return 0.80
	return 1.0

static func is_strong_counter(weapon: Dictionary, target) -> bool:
	return combat_chain(weapon, target) == "STRONG"

## EA Defense Crawler Energy Shield (GDICrawlerA: 600 shield, regens after 4s out of combat)
static func shield_max(actor) -> float:
	if not is_instance_valid(actor):
		return 0.0
	return float(actor.data.get("cnc4_shield_max", 0.0))

static func shield_current(actor) -> float:
	var smax := shield_max(actor)
	if smax <= 0.0:
		return 0.0
	var st := _state(actor)
	if not st.has("shield_hp"):
		st["shield_hp"] = smax
	return clampf(float(st["shield_hp"]), 0.0, smax)

static func shield_frac(actor) -> float:
	var smax := shield_max(actor)
	return clampf(shield_current(actor) / smax, 0.0, 1.0) if smax > 0.0 else 0.0

static func absorb_shield(actor, damage: float) -> float:
	if damage <= 0.0:
		return 0.0
	var smax := shield_max(actor)
	if smax <= 0.0:
		return damage
	var st := _state(actor)
	var cur := shield_current(actor)
	st["shield_hit_age"] = 0.0
	if cur <= 0.0:
		return damage
	var absorbed := minf(cur, damage)
	st["shield_hp"] = cur - absorbed
	st["shield_flash"] = 0.35
	if actor.has_method("queue_redraw"):
		actor.queue_redraw()
	return maxf(0.0, damage - absorbed)

static func tick_shield(actor, delta: float) -> void:
	var smax := shield_max(actor)
	if smax <= 0.0:
		return
	var st := _state(actor)
	if not st.has("shield_hp"):
		st["shield_hp"] = smax
	var hit_age := float(st.get("shield_hit_age", 99.0)) + delta
	st["shield_hit_age"] = hit_age
	var flash := maxf(0.0, float(st.get("shield_flash", 0.0)) - delta)
	st["shield_flash"] = flash
	var cur := float(st["shield_hp"])
	if cur < smax and hit_age >= 4.0:
		var regen := float(actor.data.get("cnc4_shield_regen", 30.0))
		st["shield_hp"] = minf(smax, cur + regen * delta)
		if actor.has_method("queue_redraw"):
			actor.queue_redraw()

static func transfer_shield(from_actor, to_actor) -> void:
	if not is_instance_valid(from_actor) or not is_instance_valid(to_actor):
		return
	if shield_max(from_actor) > 0.0 and shield_max(to_actor) > 0.0:
		var frac := shield_frac(from_actor)
		var st := _state(to_actor)
		st["shield_hp"] = shield_max(to_actor) * frac
		st["shield_hit_age"] = float(_state(from_actor).get("shield_hit_age", 99.0))

## EA C&C4 Dodge percentage (Sprint +50%, Titan laser -25%/-50%, Guardian cannon -50%)
static func dodge_chance(target) -> float:
	if not is_instance_valid(target) or not (target is Unit):
		return 0.0
	var d := 0.0
	if is_active(target, "allied_cnc4_sprint"):
		d += 0.50
	if target.special.has("cnc4_dodge_debuff_v"):
		d += float(target.special["cnc4_dodge_debuff_v"])
	if target.has_method("buff_value"):
		d += float(target.buff_value("dodge"))
	return d

static func apply_dodge_debuff(target, delta_dodge: float, duration: float) -> void:
	if not is_instance_valid(target) or not (target is Unit):
		return
	var cur := float(target.special.get("cnc4_dodge_debuff_v", 0.0))
	target.special["cnc4_dodge_debuff_v"] = minf(cur, delta_dodge)
	target.special["cnc4_dodge_debuff_t"] = maxf(float(target.special.get("cnc4_dodge_debuff_t", 0.0)), duration)

## EA C&C4 Weapon.xml AccuracyParameters:
## - BaseCannonWeapon: HitModifierWhileMoving="-50%", MissType="OVERSHOOT"
## - BaseRocketWeapon: AccuracyDetailVersusMoving="-50%", MissDistance="50"
## - BaseLaserWeapon:  HitGroundFX="FX_GDILaser_Medium_Miss" (misses against high-dodge targets)
static func roll_hit(shooter, target, weapon: Dictionary, forced_roll := -1.0) -> Dictionary:
	var fx := str(weapon.get("cnc4_fx", ""))
	if fx.is_empty() or not is_instance_valid(target) or not (target is Unit):
		return {"hit": true, "chance": 1.0, "miss_point": Vector2.INF, "miss_type": ""}
	var move_mod := 0.0
	var miss_type := "overshoot"
	if fx in ["trooper_cannon", "rail_rifle", "heavy_cannon", "guardian_cannon", "artillery_cannon"]:
		if is_instance_valid(shooter) and shooter is Unit and (shooter as Unit).velocity.length_squared() > 25.0:
			move_mod -= 0.50
		miss_type = "overshoot"
	elif fx in ["orca_rocket", "missile_turret", "crawler_rocket"]:
		if (target as Unit).velocity.length_squared() > 25.0:
			move_mod -= 0.50
		miss_type = "scatter"
	elif fx == "titan_laser":
		miss_type = "laser_miss"
	var dodge := dodge_chance(target)
	var chance := clampf(1.0 + move_mod - dodge, 0.05, 1.0)
	var r := forced_roll if forced_roll >= 0.0 else randf()
	if r < chance:
		return {"hit": true, "chance": chance, "miss_point": Vector2.INF, "miss_type": ""}
	var origin: Vector2 = shooter.global_position if is_instance_valid(shooter) else target.global_position - Vector2.RIGHT * 120.0
	var dir := origin.direction_to(target.global_position)
	if dir.is_zero_approx():
		dir = Vector2.RIGHT
	var side_vec := dir.orthogonal()
	var sign_f := -1.0 if randf() < 0.5 else 1.0
	var miss_pt: Vector2
	match miss_type:
		"scatter":
			var ang := randf() * TAU
			miss_pt = target.global_position + Vector2.from_angle(ang) * randf_range(48.0, 68.0)
		"laser_miss":
			miss_pt = target.global_position + dir * randf_range(40.0, 64.0) + side_vec * (sign_f * randf_range(16.0, 28.0))
		_:
			miss_pt = target.global_position + dir * randf_range(64.0, 98.0) + side_vec * (sign_f * randf_range(14.0, 28.0))
	return {"hit": false, "chance": chance, "miss_point": miss_pt, "miss_type": miss_type}

## Draw EA C&C4 DRAW_AMMO_BAR (unified for Orca 5-shot, Missile Turret 2-shot, Crawlers/MCVs 2/4-shot) + Defense Shield bar
static func draw_ammo_bar(actor) -> void:
	if not is_instance_valid(actor) or actor._dead:
		return
	var lift := -float(actor._visual_lift()) if (actor is Unit and actor.has_method("_visual_lift")) else 0.0
	var is_bldg := actor is Building
	var y_base := -float(actor.radius) * 1.15 - 12.0 if is_bldg else (-34.0 + lift)
	# Defense Crawler energy shield gauge (blue translucent bar)
	var smax := shield_max(actor)
	if smax > 0.0:
		var sf := shield_frac(actor)
		var sw := 58.0 if is_bldg else 44.0
		var sy := y_base - 9.0
		actor.draw_rect(Rect2(-sw * 0.5 - 1.5, sy - 1.5, sw + 3.0, 6.0), Color(0.03, 0.08, 0.16, 0.78))
		actor.draw_rect(Rect2(-sw * 0.5, sy, sw * sf, 3.0), Color(0.32, 0.78, 1.0, 0.96))
	var cs := clip_spec(actor)
	if cs.is_empty() or not bool(cs.get("draw_bar", true)):
		return
	var total := maxi(1, int(cs.get("size", 1)))
	var ammo := clip_ammo(actor)
	var rfrac := clip_reload_frac(actor)
	var cell_w := 7.0 if total <= 4 else 6.0
	var gap := 2.0
	var total_w := float(total) * cell_w + float(total - 1) * gap
	var x0 := -total_w * 0.5
	actor.draw_rect(Rect2(x0 - 2.0, y_base - 2.0, total_w + 4.0, 7.0), Color(0.04, 0.07, 0.12, 0.78))
	for i in total:
		var cx := x0 + float(i) * (cell_w + gap)
		if i < ammo:
			actor.draw_rect(Rect2(cx, y_base, cell_w, 3.5), Color(0.28, 0.85, 1.0, 0.96))
		else:
			actor.draw_rect(Rect2(cx, y_base, cell_w, 3.5), Color(0.20, 0.28, 0.36, 0.55))
			if rfrac > 0.01 and (str(cs.get("reload_mode", "auto")) != "one_at_a_time" or i == ammo):
				actor.draw_rect(Rect2(cx, y_base, cell_w * rfrac, 3.5), Color(0.95, 0.75, 0.28, 0.90))

## EA GDIVehicleAELaser LineDamageNugget (line pierce) + AttributeModifier_GDIVehicleAELaserSlowdown (2s 25% slow, -25%/-50% dodge)
static func on_titan_laser_fire(unit, primary_target, muzzle: Vector2, end: Vector2, twin_active: bool) -> void:
	if not AlliedAbilities.alive(unit):
		return
	var slow_val := 0.35 if twin_active else 0.25
	var dodge_pen := -0.50 if twin_active else -0.25
	if AlliedAbilities.alive(primary_target) and primary_target is Unit:
		(primary_target as Unit).add_buff("electric_slow", 2.0, slow_val, "泰坦激光减速")
		apply_dodge_debuff(primary_target, dodge_pen, 2.5)
	var world = unit._battle_world()
	if world == null:
		return
	var seg := end - muzzle
	var seg_len := seg.length()
	if seg_len < 12.0:
		return
	var dir := seg / seg_len
	var line_w := 30.0 if twin_active else 22.0
	var pierce_dmg := float(unit.weapon.get("damage", 145.0)) * (0.65 if twin_active else 0.50)
	for cand in world.units:
		if cand == primary_target or not AlliedAbilities.alive(cand):
			continue
		if BattleRequest.friendly(cand.side, unit.side) or cand.is_air_target() or cand.embarked_in != null:
			continue
		var rel: Vector2 = cand.global_position - muzzle
		var proj := rel.dot(dir)
		if proj <= 12.0 or proj >= seg_len - 8.0:
			continue
		var perp := absf(rel.cross(dir))
		if perp <= line_w + float(cand.radius) * 0.6:
			cand.receive_hit(pierce_dmg, "laser", unit.bonuses, unit, "GDITitanLaserPierce")
			cand.add_buff("electric_slow", 2.0, slow_val, "泰坦激光减速")
			apply_dodge_debuff(cand, dodge_pen, 2.5)

## EA GDIStructureCWeapon AttributeModifier_GDIStructureCSlowdown (5s 50% seismic slow & -50% dodge)
static func on_guardian_hit(impact_pos: Vector2, shooter_side: String, radius := 48.0) -> void:
	var layer := Cnc4GdiFx._layer()
	if layer != null:
		Cnc4GdiFx.spawn_repair_pulse(impact_pos, 34.0, Color(0.45, 0.78, 1.0, 0.85))
	var host := Effects._host()
	if host == null:
		return
	var world = host.get_parent()
	if world == null or not (world is Battle):
		return
	for u in world.units:
		if not AlliedAbilities.alive(u) or BattleRequest.friendly(u.side, shooter_side):
			continue
		if u.is_air_target() or u.embarked_in != null:
			continue
		if u.global_position.distance_to(impact_pos) <= radius + float(u.radius):
			u.add_buff("electric_slow", 5.0, 0.50, "震荡减速")
			apply_dodge_debuff(u, -0.50, 5.0)
