extends RefCounted
## Allied Hero "Tungsten Edge (钨锋)" (based on TNKD Tank Destroyer).
## Full dual 5-rank talents (冷锋伏击 / 稳态驻锄), W Active (贯穿钨箭 + Auto W),
## Ultimate Passive (冷膛校表), and Contract tracking (零度校准).

const R := preload("res://scripts/units/expansion_rules.gd")
const Q := preload("res://scripts/rules/expansion_contracts.gd")
const KEY := "tungsten"
const ACTIVE := "ap_tungsten_lance"
const PASSIVE := "ps_tungsten_gauge"
const OPEN_RANK := 5
const TITLES := ["冷锋伏击", "稳态驻锄"]
const BASE_TEXT := [
	"穿甲标尺：普通主炮命中敌方战斗地面载具后刻下「钨芯裂口」（持续 5 秒，上限 2 层），每层使目标受钨锋主炮穿甲伤害 +10% 并轻微标定轮廓。",
	"驻锄稳姿：原地静止满 2.5 秒后自动放下液压驻锄进入「稳态狙击」，获得 15% 减伤与 +0.8 格射程；原地转向不破除稳态，位移收锄后保留 1.5 秒余韵。",
]
const COMMAND := [
	"基础：主炮命中敌方地面载具刻下「钨芯裂口」（5 秒，最多 2 层，每层 +10% 穿甲增伤）。",
	"稳态狙击下首发射击附带「破盾穿刺」，无视目标 25% 护盾与常规减伤。",
	"「钨芯裂口」叠加上限提升至 3 层，且每层附带 -8% 敌车移速（最高 -24%）。",
	"击杀带有 ≥2 层裂口的敌方地面载具时，立即返还 50% 主炮装填并使下次装填提速 25%。",
	"主炮命中满层（3 层）裂口目标触发「背板崩裂」：沿弹道后穿 1.6 格，对后方敌车造成 45% 穿甲伤害。",
	"稳态狙击射程再 +0.7 格（合计 +1.5 格），主炮对重型/英雄级地面载具额外增伤 +18%。",
]
const DEFENSE := [
	"基础：原地静止满 2.5 秒放下液压驻锄进入「稳态狙击」，获 15% 减伤与 +0.8 格射程。",
	"稳态狙击准备时间缩短至 1.8 秒，稳态基础减伤提升至 20%。",
	"稳态下免疫击退与碾压，来自正面 120° 扇区的反装甲直击伤害再减免 15%。",
	"收锄机动后 3 秒内移速 +22% 并获得 12% 最大生命偏折护盾（冷却 16 秒）。",
	"敌方地面单位突进至 2.2 格内时自动引爆微型震爆弹，减速 40% 并打断转向 1.2 秒（冷却 18 秒）。",
	"稳态期间每秒缓修 1.8% 已损生命；稳态下受致命伤锁血 1 点并触发震爆 + 3 秒 25% 护盾（每 60 秒 1 次）。",
]

static func active(unit) -> bool:
	return is_instance_valid(unit) and unit is Unit and unit.unit_id == "TNKD" and unit.special.get("academy_hero") == "TNKD" and unit.special.has(KEY) and R.active(unit)

static func command_rank(unit) -> int:
	return clampi(int(unit.special.get("hero_command_rank", 0)), 0, OPEN_RANK) if active(unit) else 0

static func defense_rank(unit) -> int:
	return clampi(int(unit.special.get("hero_survival_rank", 0)), 0, OPEN_RANK) if active(unit) else 0

static func promote(_meta, world, unit) -> void:
	if not BattleRequest.extensions_enabled() or not AlliedAbilities.alive(unit) or unit.side != "ally" or BattleRequest.is_ai_house(unit.side) or unit.unit_id != "TNKD" or R.temporary(unit):
		return
	var deployed: Dictionary = world.allied_state.get_or_add("tungsten_deployed", {})
	if deployed.has(unit.side):
		return
	deployed[unit.side] = true
	if unit.side == "ally":
		world.allied_state.get_or_add("named_heroes", {})["TNKD"] = 10
	unit.special.academy_hero = "TNKD"
	unit.special.hero_command_rank = clampi(int(BattleRequest.combat_context.get("hero_escort_ranks", {}).get("TNKD", 0)), 0, OPEN_RANK) if unit.side == "ally" else 0
	unit.special.hero_survival_rank = clampi(int(BattleRequest.combat_context.get("hero_survival_ranks", {}).get("TNKD", 0)), 0, OPEN_RANK) if unit.side == "ally" else 0
	unit.display_name = "英雄 · 钨锋"
	unit.equip_hero_cards()
	var academy = MetaProgress.Academy
	var training: Dictionary = BattleRequest.combat_context.get("hero_training", {}) if unit.side == "ally" else {}
	var scale: float = float(BattleRequest.combat_context.get("hero_training_scale", academy.HERO_TRAINING_SCALE))
	unit._grant_veteran(int(GameData.ra2_veteran_rules().get("cap", 2)), false)
	unit._base_max_hp *= 1.0 + 0.01 * academy.training_percent("health", academy.training_rank(training, "TNKD", "health"), scale)
	unit.max_hp = unit._base_max_hp
	unit.hp = unit.max_hp
	unit._base_atk *= CombatMath.additional_growth_ratio(unit.bonuses, 1.0 + 0.01 * academy.training_percent("firepower", academy.training_rank(training, "TNKD", "firepower"), scale))
	unit.special[KEY] = {
		"still": 0.0,
		"braced": false,
		"grace": 0.0,
		"first_braced_shot": false,
		"marks": {},
		"move_boost": 0.0,
		"move_shield_cd": 0.0,
		"shield_hp": 0.0,
		"shield_left": 0.0,
		"shock_cd": 0.0,
		"cheat_death_cd": 0.0,
		"reload_fast": false,
		"gauge_hits": 0,
		"gauge_ready": false,
		"idle_combat": 0.0,
		"lance_charge": 0.0,
		"lance_dir": Vector2.RIGHT,
		"lance_ab_id": "",
		"side": unit.side,
	}
	unit._recompute_bonuses()
	unit._refresh_weapon_derived()
	unit.refresh_house_color()

static func is_braced(unit) -> bool:
	if not active(unit):
		return false
	var s: Dictionary = unit.special[KEY]
	return bool(s.get("braced", false)) or float(s.get("grace", 0.0)) > 0.0

static func range_bonus_cells(unit) -> float:
	if not is_braced(unit):
		return 0.0
	return 1.5 if command_rank(unit) >= 5 else 0.8

static func speed_bonus(unit) -> float:
	if not active(unit):
		return 0.0
	return 0.22 if float(unit.special[KEY].get("move_boost", 0.0)) > 0.0 else 0.0

static func crush_immune(unit) -> bool:
	return defense_rank(unit) >= 2 and is_braced(unit)

static func tick(unit, dt: float) -> void:
	if not active(unit) or dt <= 0.0:
		return
	var s: Dictionary = unit.special[KEY]
	var dr := defense_rank(unit)
	if s.get("side") != unit.side:
		s.marks.clear()
		s.braced = false
		s.still = 0.0
		s.grace = 0.0
		s.shield_hp = 0.0
		s.shield_left = 0.0
		s.lance_charge = 0.0
		s.side = unit.side
	for k in ["grace", "move_boost", "move_shield_cd", "shield_left", "shock_cd", "cheat_death_cd"]:
		s[k] = maxf(0.0, float(s.get(k, 0.0)) - dt)
	if float(s.shield_left) <= 0.0:
		s.shield_hp = 0.0

	# Expire armor rift marks
	var marks: Dictionary = s.marks
	for target in marks.keys():
		if not R.enemy(unit, target) or not AlliedAbilities.alive(target):
			marks.erase(target)
			continue
		marks[target].left = float(marks[target].left) - dt
		if float(marks[target].left) <= 0.0:
			marks.erase(target)

	# Handle W Tungsten Lance windup & fire
	if float(s.get("lance_charge", 0.0)) > 0.0:
		if unit._stun_timer > 0.0 or AlliedAbilities.frozen(unit) or unit.embarked_in != null:
			s.lance_charge = 0.0
		else:
			s.lance_charge = maxf(0.0, float(s.lance_charge) - dt)
			if float(s.lance_charge) <= 0.0:
				_release_lance(unit)

	# Out-of-combat pre-arm for Passive "冷膛校表" (6s)
	if unit.passive.get("id") == PASSIVE:
		s.idle_combat = float(s.get("idle_combat", 0.0)) + dt
		if float(s.idle_combat) >= 6.0 and not bool(s.get("gauge_ready", false)):
			s.gauge_ready = true
			R.label(unit, "冷膛预装")

	# Stabilizer Spade bracing state machine (turning in place does NOT break bracing!)
	var moving: bool = unit.velocity.length_squared() > 9.0 or unit.embarked_in != null
	var brace_wait := 1.8 if dr >= 1 else 2.5
	var was_braced := bool(s.get("braced", false))
	if moving:
		s.still = 0.0
		if was_braced:
			s.braced = false
			s.grace = 1.5
			if dr >= 3 and float(s.move_shield_cd) <= 0.0:
				s.move_boost = 3.0
				s.shield_hp = maxf(float(s.shield_hp), unit.max_hp * 0.12)
				s.shield_left = maxf(float(s.shield_left), 3.0)
				s.move_shield_cd = 16.0
				R.label(unit, "收锄机动 · 护盾")
			unit._recompute_bonuses()
			unit._refresh_weapon_derived()
	else:
		s.still = minf(brace_wait + 0.5, float(s.still) + dt)
		if not was_braced and float(s.still) >= brace_wait:
			s.braced = true
			s.grace = 0.0
			s.first_braced_shot = true
			R.label(unit, "驻锄稳态")
			unit._recompute_bonuses()
			unit._refresh_weapon_derived()

	# Defense Lv.5: slow self-repair while braced (1.8% missing HP/s)
	if dr >= 5 and bool(s.braced) and unit.hp > 0.0 and unit.hp < unit.max_hp:
		unit.restore_hp_direct((unit.max_hp - unit.hp) * 0.018 * dt)

	# Defense Lv.4: automatic proximity shockwave when enemy ground unit closes within 2.2 cells
	if dr >= 4 and float(s.shock_cd) <= 0.0 and unit.embarked_in == null:
		var world = R.world(unit)
		if world != null:
			var close := _nearby_ground_enemies(unit, 2.2 * R.CELL)
			if not close.is_empty():
				_trigger_proximity_shock(unit, close)
				s.shock_cd = 18.0

static func _nearby_ground_enemies(unit, radius_px: float) -> Array:
	var result: Array = []
	var world = R.world(unit)
	if world == null:
		return result
	for enemy in world.units:
		if AlliedAbilities.alive(enemy) and R.enemy(unit, enemy) and not enemy.is_air_target() and enemy.embarked_in == null:
			if unit.position.distance_to(enemy.position) <= radius_px:
				result.append(enemy)
	return result

static func _trigger_proximity_shock(unit, victims: Array) -> void:
	Effects.spawn_impact(unit.position, Color(0.35, 0.92, 1.0), 46)
	R.label(unit, "近身震退")
	for enemy in victims:
		enemy._stun_timer = maxf(enemy._stun_timer, 0.35)
		enemy.special.tungsten_slow = {"left": 1.2, "mult": 0.60}
		if enemy.has_method("_recompute_bonuses"):
			enemy._recompute_bonuses()

static func shot(unit, bonus: Dictionary, target = null) -> void:
	if not active(unit):
		return
	var s: Dictionary = unit.special[KEY]
	s.idle_combat = 0.0
	bonus.tungsten_primary = true
	bonus.tungsten_side = unit.side
	bonus.tungsten_braced = is_braced(unit)
	if bool(s.get("first_braced_shot", false)) and command_rank(unit) >= 1 and is_braced(unit):
		s.first_braced_shot = false
		bonus.tungsten_pierce_shield = true
	if bool(s.get("gauge_ready", false)) and unit.passive.get("id") == PASSIVE:
		s.gauge_ready = false
		bonus.tungsten_gauge = true
		var mult := 1.0 + R.value(unit, PASSIVE, "damage")
		bonus.attack_bonus = float(bonus.get("attack_bonus", 1.0)) * mult
		R.label(unit, "精校钨弹")

static func modify_reload(unit, seconds: float) -> float:
	if not active(unit):
		return seconds
	var s: Dictionary = unit.special[KEY]
	if bool(s.get("reload_fast", false)):
		s.reload_fast = false
		return seconds * 0.75
	return seconds

static func impact(target, source, amount: float, bonus: Dictionary) -> float:
	if amount <= 0.0 or not bonus.get("tungsten_primary", false) or bonus.get("expansion_extra", false):
		return amount
	var unit = R.owner(source)
	if not active(unit) or unit.side != bonus.get("tungsten_side") or not R.enemy(unit, target):
		return amount
	var s: Dictionary = unit.special[KEY]
	var cr := command_rank(unit)
	var out_dmg := amount

	# Apply existing Tungsten Rift stacks (+10% per stack)
	var is_veh := Q.vehicle(target)
	if is_veh:
		var marks: Dictionary = s.marks
		var entry: Dictionary = marks.get(target, {"stacks": 0, "left": 0.0})
		var prev_stacks := int(entry.get("stacks", 0))
		if prev_stacks > 0:
			out_dmg *= (1.0 + 0.10 * prev_stacks)
		# Command Lv.5: +18% vs heavy/hero ground vehicles
		if cr >= 5 and (float(target.max_hp) >= 400.0 or target.special.has("academy_hero")):
			out_dmg *= 1.18
		# Command Lv.1: bypass 25% of target shield/extra reduction via bonus boost on shielded targets
		if bonus.get("tungsten_pierce_shield", false):
			out_dmg *= 1.20
		# Stack up to 2 (or 3 at Lv.2)
		var max_stacks := 3 if cr >= 2 else 2
		var next_stacks := mini(max_stacks, prev_stacks + 1)
		marks[target] = {"stacks": next_stacks, "left": 5.0}
		if cr >= 2:
			target.special.tungsten_slow = {"left": 5.0, "mult": 1.0 - 0.08 * next_stacks}
			if target.has_method("_recompute_bonuses"):
				target._recompute_bonuses()
		# Command Lv.4: Spalling punch-through on max-stack (3-stack) target (1.6 cells behind)
		if cr >= 4 and prev_stacks >= 3:
			_apply_spall_pierce(unit, target, out_dmg * 0.45)

	# Passive "冷膛校表" hit counter & CD reduction
	if unit.passive.get("id") == PASSIVE:
		if bonus.get("tungsten_gauge", false):
			_reduce_w_cooldown(unit, R.value(unit, PASSIVE, "cd"))
		elif bool(bonus.get("tungsten_braced", false)):
			s.gauge_hits = int(s.get("gauge_hits", 0)) + 1
			if int(s.gauge_hits) >= 3:
				s.gauge_hits = 0
				s.gauge_ready = true
				R.label(unit, "冷膛就绪")

	# Contract progress: braced armor-piercing damage
	var world = R.world(unit)
	if unit.side == "ally" and bool(bonus.get("tungsten_braced", false)) and Q.eligible(world, "TNKD"):
		Q.progress(world, "TNKD").second += minf(target.hp, out_dmg)

	return out_dmg

static func _apply_spall_pierce(unit, primary_target, dmg: float) -> void:
	var world = R.world(unit)
	if world == null:
		return
	var dir: Vector2 = (primary_target.position - unit.position).normalized()
	if dir.length_squared() < 0.01:
		return
	var max_dist := 1.6 * R.CELL
	var end_p: Vector2 = primary_target.position + dir * max_dist
	Effects.spawn_beam(primary_target.position, end_p, Color(0.42, 0.94, 1.0), "laser", 2, 0.22)
	for enemy in world.units:
		if enemy == primary_target or not AlliedAbilities.alive(enemy) or not R.enemy(unit, enemy) or not Q.vehicle(enemy):
			continue
		var rel: Vector2 = enemy.position - primary_target.position
		var proj := rel.dot(dir)
		if proj > 0.0 and proj <= max_dist:
			var perp := (rel - dir * proj).length()
			if perp <= enemy.radius + 16.0:
				R.hit(unit, enemy, dmg, primary_target.position)

static func prepare_death(target, source, bonus: Dictionary) -> void:
	target.special.erase("tungsten_killing_side")
	if not bonus.get("tungsten_primary", false) or bonus.get("expansion_extra", false):
		return
	var owner = R.owner(source)
	if not active(owner) or owner.side != bonus.get("tungsten_side"):
		return
	target.special.tungsten_killing_side = owner.side

static func killed(world, target) -> void:
	if target.special.get("tungsten_killing_side") != "ally":
		return
	if not Q.vehicle(target) or target.side == "neutral" or BattleRequest.friendly("ally", target.side):
		return
	if Q.eligible(world, "TNKD"):
		Q.progress(world, "TNKD").first += 1.0
	# Command Lv.3: kill >=2-stack rift vehicle refunds 50% reload + speeds next reload 25%
	for u in world.units:
		if active(u) and u.side == "ally":
			var marks: Dictionary = u.special[KEY].marks
			var entry: Dictionary = marks.get(target, {})
			if command_rank(u) >= 3 and int(entry.get("stacks", 0)) >= 2:
				u._cd_timer *= 0.5
				u.special[KEY].reload_fast = true
				R.label(u, "连狙刷新")
			marks.erase(target)

static func absorb(unit, amount: float, source = null) -> float:
	if amount <= 0.0 or not active(unit):
		return amount
	var s: Dictionary = unit.special[KEY]
	var dr := defense_rank(unit)
	var dmg := amount
	# Braced damage reduction: 15% base -> 20% at Lv.1
	if is_braced(unit):
		dmg *= (0.80 if dr >= 1 else 0.85)
		# Lv.2: extra 15% reduction from frontal 120° arc
		if dr >= 2 and source != null:
			var attacker = R.owner(source)
			if is_instance_valid(attacker) and attacker is Node2D:
				var to_src: Vector2 = (attacker.position - unit.position).normalized()
				var fwd := Vector2.from_angle(unit.hull_angle)
				if fwd.dot(to_src) >= 0.5:
					dmg *= 0.85
	# Deflection shield absorption
	if float(s.get("shield_hp", 0.0)) > 0.0:
		var used := minf(dmg, float(s.shield_hp))
		s.shield_hp = float(s.shield_hp) - used
		dmg -= used
		if float(s.shield_hp) <= 0.0:
			s.shield_left = 0.0
	# Defense Lv.5: Braced lethal save (lock at 1 HP + shockwave + 3s 25% shield, 60s CD)
	if dr >= 5 and is_braced(unit) and dmg >= unit.hp and float(s.get("cheat_death_cd", 0.0)) <= 0.0:
		s.cheat_death_cd = 60.0
		s.shield_hp = unit.max_hp * 0.25
		s.shield_left = 3.0
		_trigger_proximity_shock(unit, _nearby_ground_enemies(unit, 2.6 * R.CELL))
		R.label(unit, "稳态保底 · 25% 护盾")
		return maxf(0.0, unit.hp - 1.0)
	return dmg

# --- W Active: "贯穿钨箭" (ap_tungsten_lance) + Auto W ---
static func cast(unit, ab, at: Vector2) -> bool:
	if ab.id != ACTIVE or not active(unit) or not ab.ready():
		return false
	var s: Dictionary = unit.special[KEY]
	if float(s.get("lance_charge", 0.0)) > 0.0:
		return false
	if not at.is_finite():
		return false
	var dist: float = unit.position.distance_to(at)
	if dist < 4.0 or dist > 8.5 * R.CELL:
		return false
	var dir: Vector2 = (at - unit.position).normalized()
	unit.hull_angle = dir.angle()
	unit.order_stop()
	s.lance_dir = dir
	s.lance_charge = 0.65
	s.lance_ab_id = ab.id
	s.idle_combat = 0.0
	ab.trigger_cooldown()
	R.label(unit, "贯穿钨箭 · 校准")
	return true

static func _release_lance(unit) -> void:
	var s: Dictionary = unit.special[KEY]
	var world = R.world(unit)
	if world == null:
		return
	var dir: Vector2 = s.get("lance_dir", Vector2.from_angle(unit.hull_angle)).normalized()
	var reach := 9.0 * R.CELL
	var end_p: Vector2 = unit.position + dir * reach
	var base_atk: float = float(unit._active_weapon().get("damage", 100.0)) * float(unit.bonuses.get("attack_bonus", 1.0))
	var mult := R.value(unit, ACTIVE, "damage")
	var used_gauge := false
	if bool(s.get("gauge_ready", false)) and unit.passive.get("id") == PASSIVE:
		s.gauge_ready = false
		used_gauge = true
		mult *= (1.0 + R.value(unit, PASSIVE, "damage"))
	var raw_dmg := base_atk * mult
	# Visual hyper-velocity lance beam + sonic shockwave rings!
	Effects.spawn_beam(unit.position, end_p, Color(0.40, 0.94, 1.0), "laser", 4, 0.36)
	Effects.spawn_beam(unit.position, end_p, Color(1.0, 0.92, 0.62), "laser", 2, 0.28)
	for frac in [0.14, 0.32, 0.54]:
		Effects.spawn_impact(unit.position + dir * (reach * frac), Color(0.45, 0.96, 1.0), 22)
	Ra2Sfx.play("TankDestroyerAttack", unit.position)

	var hits := 0
	var max_stacks := 3 if command_rank(unit) >= 2 else 2
	for candidate in world.units + world.buildings:
		if not AlliedAbilities.alive(candidate) or not R.enemy(unit, candidate):
			continue
		if candidate is Unit and (candidate.is_air_target() or candidate.embarked_in != null):
			continue
		var rel: Vector2 = candidate.position - unit.position
		var proj := rel.dot(dir)
		if proj < 0.0 or proj > reach + candidate.radius:
			continue
		var perp := (rel - dir * proj).length()
		if perp > candidate.radius + 18.0:
			continue
		var dmg := raw_dmg
		if candidate is Building:
			dmg *= 0.65
		elif AlliedAbilities.infantry(candidate):
			dmg *= 0.45
		elif Q.vehicle(candidate):
			dmg *= 1.25
			s.marks[candidate] = {"stacks": maxi(3, max_stacks), "left": 5.0}
		# Shatter regular shields on hit
		if candidate.special.has("shield_hp"):
			candidate.special.shield_hp = 0.0
		R.hit(unit, candidate, dmg, unit.position)
		if unit.side == "ally" and is_braced(unit) and Q.eligible(world, "TNKD"):
			Q.progress(world, "TNKD").second += minf(candidate.hp, dmg)
		hits += 1
	if used_gauge and hits > 0:
		_reduce_w_cooldown(unit, R.value(unit, PASSIVE, "cd"))
	R.label(unit, "贯穿钨箭 · 贯通 %d" % hits)

static func _reduce_w_cooldown(unit, seconds: float) -> void:
	for ab in unit.abilities:
		if ab != null and ab.id == ACTIVE and ab.cd_left > 0.0:
			ab.cd_left = maxf(0.0, ab.cd_left - seconds)

static func auto_w_target(unit) -> Vector2:
	if not active(unit):
		return Vector2.INF
	var world = R.world(unit)
	if world == null:
		return Vector2.INF
	var best_pt := Vector2.INF
	var best_score := 0.0
	var reach := 8.5 * R.CELL
	var candidates: Array = []
	for e in world.units:
		if AlliedAbilities.alive(e) and R.enemy(unit, e) and not e.is_air_target() and e.embarked_in == null:
			if world.actor_visible_to(unit.side, e) and unit.position.distance_to(e.position) <= reach:
				candidates.append(e)
	if candidates.is_empty():
		return Vector2.INF
	for primary in candidates:
		var dir: Vector2 = (primary.position - unit.position).normalized()
		if dir.length_squared() < 0.01:
			continue
		var score := 0.0
		var line_hits := 0
		for other in candidates:
			var rel: Vector2 = other.position - unit.position
			var proj := rel.dot(dir)
			if proj > 0.0 and proj <= 9.0 * R.CELL:
				if (rel - dir * proj).length() <= other.radius + 18.0:
					line_hits += 1
					score += (2.2 if Q.vehicle(other) else 0.7) + (1.2 if other.special.has("academy_hero") else 0.0)
		# Auto W triggers on >=2 lined targets or any heavy/hero vehicle
		if line_hits >= 2 or (Q.vehicle(primary) and float(primary.max_hp) >= 350.0):
			if score > best_score:
				best_score = score
				best_pt = primary.position
	return best_pt

static func entries(unit) -> Array:
	if not active(unit):
		return []
	const V := preload("res://scripts/units/expansion_visual.gd")
	var s: Dictionary = unit.special[KEY]
	var rows: Array = []
	if bool(s.get("braced", false)):
		rows.append(V.row("稳态驻锄 · 已展开 (+%.1f格)" % range_bonus_cells(unit), 0.0, false, "guard"))
	else:
		var wait := 1.8 if defense_rank(unit) >= 1 else 2.5
		rows.append(V.row("驻锄准备", maxf(0.0, wait - float(s.get("still", 0.0))), false, "guard"))
	if bool(s.get("gauge_ready", false)):
		rows.append(V.row("冷膛校表 · 精校弹就绪", 0.0, false, "attack"))
	if float(s.get("shield_hp", 0.0)) > 0.0:
		rows.append(V.row("偏折护盾 (%d)" % roundi(float(s.shield_hp)), float(s.shield_left), false, "guard"))
	return rows
