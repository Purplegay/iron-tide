extends RefCounted
## Soviet Hero "Sparkcore (燃芯)" (based on TERROR Cuban Demolitions Sapper).
## NEVER SUICIDES! Uses safe medium-short range timed shaped-charge toss (2.6 cells),
## signature "活体自爆脱壳" lethal-save recoil blast leap, dual 5-rank talents (烈性引信 / 防爆脱壳),
## W Active (定向冲爆 + Auto W), Ultimate Passive (备囊续火), and Contract tracking (最后三秒).

const R := preload("res://scripts/units/expansion_rules.gd")
const Q := preload("res://scripts/rules/expansion_contracts.gd")
const KEY := "sparkcore"
const ACTIVE := "ap_sparkcore_breach"
const PASSIVE := "ps_sparkcore_reserve"
const OPEN_RANK := 5
const TITLES := ["烈性引信", "防爆脱壳"]
const BASE_TEXT := [
	"余烬引信：常态使用定向爆破筒在 2.6 格内安全投掷定时炸药包（绝不自杀、免疫自伤），命中载具或建筑挂上 5 秒「灼烧引信」，再受燃芯爆炸时额外引爆 18% 连锁伤害。",
	"活体自爆脱壳：生命跌破 20% 或遭致命一击时（35 秒冷却），原地甩下焦铜三联背囊引爆强化级大自爆，同时借左臂防爆盾向后疾跃 2.6 格脱壳，保留 30% 生命并隐匿 2.5 秒。",
]
const COMMAND := [
	"基础：安全中近距（2.6 格）投掷定时高爆炸药包并挂 5 秒「灼烧引信」（再受燃芯爆炸额外 +18% 伤害）。",
	"普通炸药包爆炸半径 +0.25 格，对敌方建筑与防御塔伤害 +15%。",
	"挂有「灼烧引信」的目标死亡时触发「殉爆连锁」：1.5 格范围造成 65% 主武器伤害并传染引信（每 2 秒至多 3 次）。",
	"战时每奔跑 3 格叠 1 层「助燃惯性」（上限 3 层），下一次投雷或自爆伤害每层 +12%。",
	"每投出第 3 发普攻自动升级为「双联聚能雷」，附带 1.5 秒载具减速 40% 与额外 35% 对甲爆破。",
	"所有「活体自爆脱壳」与 W「定向冲爆」在地面留下 5 秒「焦铜铝热火场」，持续灼烧敌方地面目标与建筑。",
]
const DEFENSE := [
	"基础：生命跌破 20% 或遭致命伤触发「活体自爆脱壳」（35 秒冷却，留背囊大自爆并后跃 2.6 格保 30% 血 + 2.5 秒隐匿）。",
	"继承步兵英雄防秒杀韧性（犬扑/狙击/毒气封顶，免疫碾压）且基础移速 +12%。",
	"朝敌方目标直线突进满 1.5 秒展开左臂防爆盾，吸收 16% 最大生命伤害（冷却 14 秒）。",
	"「活体自爆脱壳」冷却缩短至 26 秒，且脱壳后跃落地回复至 40% 最大生命。",
	"脱壳甩出的炸药背囊附带 1.6 秒电磁震荡，短暂停火并打断周围敌方载具与防御塔。",
	"脱壳后跃期间获 2.5 秒不可选中高速突围；脱壳爆炸命中 ≥2 个真实敌人时立即返还 W 40% 冷却。",
]

const BASIC_RANGE_CELLS := 2.6
const BASIC_RELOAD := 1.45
const BASIC_BASE_DAMAGE := 95.0

static func active(unit) -> bool:
	return is_instance_valid(unit) and unit is Unit and unit.unit_id == "TERROR" and unit.special.get("academy_hero") == "TERROR" and unit.special.has(KEY) and R.active(unit)

static func command_rank(unit) -> int:
	return clampi(int(unit.special.get("hero_command_rank", 0)), 0, OPEN_RANK) if active(unit) else 0

static func defense_rank(unit) -> int:
	return clampi(int(unit.special.get("hero_survival_rank", 0)), 0, OPEN_RANK) if active(unit) else 0

static func promote(_meta, world, unit) -> void:
	if not BattleRequest.extensions_enabled() or not AlliedAbilities.alive(unit) or unit.side != "ally" or BattleRequest.is_ai_house(unit.side) or unit.unit_id != "TERROR" or R.temporary(unit):
		return
	var deployed: Dictionary = world.allied_state.get_or_add("sparkcore_deployed", {})
	if deployed.has(unit.side):
		return
	deployed[unit.side] = true
	if unit.side == "ally":
		world.allied_state.get_or_add("named_heroes", {})["TERROR"] = 10
	unit.special.academy_hero = "TERROR"
	unit.special.hero_command_rank = clampi(int(BattleRequest.combat_context.get("hero_escort_ranks", {}).get("TERROR", 0)), 0, OPEN_RANK) if unit.side == "ally" else 0
	unit.special.hero_survival_rank = clampi(int(BattleRequest.combat_context.get("hero_survival_ranks", {}).get("TERROR", 0)), 0, OPEN_RANK) if unit.side == "ally" else 0
	unit.display_name = "英雄 · 燃芯"
	unit.equip_hero_cards()

	# Heroic survivability: 3.6x base TERROR HP + safe medium-short range timed shaped-charge launcher!
	var academy = MetaProgress.Academy
	var training: Dictionary = BattleRequest.combat_context.get("hero_training", {}) if unit.side == "ally" else {}
	var scale: float = float(BattleRequest.combat_context.get("hero_training_scale", academy.HERO_TRAINING_SCALE))
	unit._grant_veteran(int(GameData.ra2_veteran_rules().get("cap", 2)), false)
	unit._base_max_hp = maxf(unit._base_max_hp * 3.6, 270.0) * (1.0 + 0.01 * academy.training_percent("health", academy.training_rank(training, "TERROR", "health"), scale))
	unit.max_hp = unit._base_max_hp
	unit.hp = unit.max_hp
	unit._base_atk *= CombatMath.additional_growth_ratio(unit.bonuses, 1.0 + 0.01 * academy.training_percent("firepower", academy.training_rank(training, "TERROR", "firepower"), scale))

	# Replace vanilla 1-cell suicide weapon with safe 2.6-cell directional shaped-charge launcher
	unit.weapon = unit.weapon.duplicate(true)
	unit.weapon["damage"] = BASIC_BASE_DAMAGE
	unit.weapon["range"] = BASIC_RANGE_CELLS * R.CELL
	unit.weapon["reload"] = BASIC_RELOAD
	unit.weapon["warhead"] = "HE"
	unit.attack_range = BASIC_RANGE_CELLS * R.CELL

	unit.special[KEY] = {
		"escape_cd": 0.0,
		"stealth_left": 0.0,
		"untargetable_left": 0.0,
		"leap_left": 0.0,
		"leap_dur": 0.42,
		"leap_from": unit.position,
		"leap_to": unit.position,
		"dash_left": 0.0,
		"dash_dur": 0.34,
		"dash_from": unit.position,
		"dash_to": unit.position,
		"dash_target": null,
		"charge_time": 0.0,
		"shield_hp": 0.0,
		"shield_left": 0.0,
		"shield_cd": 0.0,
		"run_dist": 0.0,
		"run_stacks": 0,
		"shot_counter": 0,
		"blast_counter": 0,
		"reserve_ready": false,
		"haste_left": 0.0,
		"chain_cd": 0.0,
		"chain_used": 0,
		"escapes_match": 0,
		"buildings_match": 0,
		"bombs": [],       # pending timed shaped-charge bombs + reserve aftershocks
		"fires": [],       # Lv.5 thermite fire zones (5s)
		"fuses": {},       # target -> {"left": 5.0}
		"last_pos": unit.position,
		"side": unit.side,
	}
	unit._recompute_bonuses()
	unit._refresh_weapon_derived()
	unit.refresh_house_color()

static func crush_immune(unit) -> bool:
	return defense_rank(unit) >= 1

static func untargetable(unit) -> bool:
	return active(unit) and float(unit.special[KEY].get("untargetable_left", 0.0)) > 0.0

static func speed_bonus(unit) -> float:
	if not active(unit):
		return 0.0
	var s: Dictionary = unit.special[KEY]
	var bonus := 0.12 if defense_rank(unit) >= 1 else 0.0
	if float(s.get("haste_left", 0.0)) > 0.0:
		bonus += 0.25
	if float(s.get("stealth_left", 0.0)) > 0.0:
		bonus += 0.30
	return bonus

static func modify_reload(unit, seconds: float) -> float:
	if not active(unit):
		return seconds
	if float(unit.special[KEY].get("haste_left", 0.0)) > 0.0:
		return seconds * 0.80
	return seconds

# --- Intercept vanilla TERROR suicide in soviet_specials.shoot! NEVER SUICIDES! ---
static func fire_basic(unit, target) -> bool:
	if not active(unit):
		return false
	var s: Dictionary = unit.special[KEY]
	var pt: Vector2 = R.point(unit, target) if target != null else (unit.position + Vector2.from_angle(unit.hull_angle) * (2.0 * R.CELL))
	s.shot_counter = int(s.get("shot_counter", 0)) + 1
	var cr := command_rank(unit)
	var twin: bool = cr >= 4 and (int(s.shot_counter) % 3 == 0)
	var inertia_mult := 1.0 + 0.12 * int(s.get("run_stacks", 0))
	s.run_stacks = 0
	s.run_dist = 0.0
	var radius := (0.90 + (0.25 if cr >= 1 else 0.0)) * R.CELL
	var dmg := BASIC_BASE_DAMAGE * float(unit.bonuses.get("attack_bonus", 1.0)) * inertia_mult
	if twin:
		dmg *= 1.35
		R.label(unit, "双联聚能雷")
	s.bombs.append({
		"kind": "basic",
		"from": unit.position,
		"point": pt,
		"left": 0.60, # 0.25s flight + 0.35s fuse
		"radius": radius,
		"damage": dmg,
		"twin": twin,
		"building_mult": 1.15 if cr >= 1 else 1.0,
	})
	Effects.spawn_beam(unit.position, pt, Color(1.0, 0.58, 0.16, 0.75), "tracer", 2, 0.22)
	Ra2Sfx.play("CrazyIvanAttack", unit.position)
	return true

static func tick(unit, dt: float) -> void:
	if not active(unit) or dt <= 0.0:
		return
	var s: Dictionary = unit.special[KEY]
	var dr := defense_rank(unit)
	var cr := command_rank(unit)

	if s.get("side") != unit.side:
		s.fuses.clear()
		s.bombs.clear()
		s.fires.clear()
		s.side = unit.side

	for k in ["escape_cd", "stealth_left", "untargetable_left", "shield_left", "shield_cd", "haste_left", "chain_cd"]:
		s[k] = maxf(0.0, float(s.get(k, 0.0)) - dt)
	if float(s.shield_left) <= 0.0:
		s.shield_hp = 0.0
	if float(s.chain_cd) <= 0.0:
		s.chain_used = 0
	if unit.is_visible_in_tree() and not unit._dead:
		unit.queue_redraw()

	# Track running distance for Command Lv.3 "助燃惯性" (1 stack per 3 cells, max 3)
	var moved: float = unit.position.distance_to(s.get("last_pos", unit.position))
	s.last_pos = unit.position
	if cr >= 3 and moved > 0.2 and float(s.leap_left) <= 0.0 and float(s.dash_left) <= 0.0:
		s.run_dist = float(s.get("run_dist", 0.0)) + moved
		while float(s.run_dist) >= 3.0 * R.CELL:
			s.run_dist = float(s.run_dist) - 3.0 * R.CELL
			s.run_stacks = mini(3, int(s.get("run_stacks", 0)) + 1)

	# Defense Lv.2: charging toward an enemy for 1.5s raises curved blast shield (16% max HP, 14s CD)
	if dr >= 2 and float(s.shield_cd) <= 0.0 and is_instance_valid(unit.attack_target) and unit.velocity.length_squared() > 25.0:
		var to_t: Vector2 = (unit.attack_target.position - unit.position).normalized()
		if unit.velocity.normalized().dot(to_t) > 0.5:
			s.charge_time = float(s.get("charge_time", 0.0)) + dt
			if float(s.charge_time) >= 1.5:
				s.charge_time = 0.0
				s.shield_hp = unit.max_hp * 0.16
				s.shield_left = 4.0
				s.shield_cd = 14.0
				R.label(unit, "防爆推盾")
		else:
			s.charge_time = 0.0
	else:
		s.charge_time = 0.0

	# Active W dash animation -> detonate super-charge & recoil backflip leap unscathed!
	if float(s.get("dash_left", 0.0)) > 0.0:
		s.dash_left = maxf(0.0, float(s.dash_left) - dt)
		var t := clampf(1.0 - float(s.dash_left) / maxf(0.01, float(s.dash_dur)), 0.0, 1.0)
		unit.position = (s.dash_from as Vector2).lerp(s.dash_to as Vector2, t)
		unit.reset_physics_interpolation()
		if float(s.dash_left) <= 0.0:
			_detonate_breach(unit)

	# Recoil leap movement (used by both W backflip and Passive "活体自爆脱壳")
	if float(s.get("leap_left", 0.0)) > 0.0:
		s.leap_left = maxf(0.0, float(s.leap_left) - dt)
		var t := clampf(1.0 - float(s.leap_left) / maxf(0.01, float(s.leap_dur)), 0.0, 1.0)
		unit.position = (s.leap_from as Vector2).lerp(s.leap_to as Vector2, t)
		unit.reset_physics_interpolation()

	# Tick pending timed bombs & reserve aftershocks
	var remaining_bombs: Array = []
	for bomb in s.bombs:
		bomb.left = float(bomb.left) - dt
		if float(bomb.left) <= 0.0:
			_explode_bomb(unit, bomb)
		else:
			remaining_bombs.append(bomb)
	s.bombs = remaining_bombs

	# Tick Lv.5 Thermite Fire Zones (5s burn)
	var remaining_fires: Array = []
	for zone in s.fires:
		zone.left = float(zone.left) - dt
		zone.tick = float(zone.tick) - dt
		if float(zone.tick) <= 0.0:
			zone.tick = 0.5
			_burn_zone_tick(unit, zone)
		if float(zone.left) > 0.0:
			remaining_fires.append(zone)
	s.fires = remaining_fires

	# Expire "灼烧引信" marks
	var fuses: Dictionary = s.fuses
	for target in fuses.keys():
		if not R.enemy(unit, target) or not AlliedAbilities.alive(target):
			fuses.erase(target)
			continue
		fuses[target].left = float(fuses[target].left) - dt
		if float(fuses[target].left) <= 0.0:
			fuses.erase(target)

static func _burn_zone_tick(unit, zone: Dictionary) -> void:
	var world = R.world(unit)
	if world == null:
		return
	var dmg: float = float(zone.dps) * 0.5
	for e in world.units + world.buildings:
		if not AlliedAbilities.alive(e) or not R.enemy(unit, e):
			continue
		if e is Unit and (e.is_air_target() or e.embarked_in != null):
			continue
		if e.position.distance_to(zone.point) <= float(zone.radius) + e.radius:
			R.hit(unit, e, dmg, zone.point)

static func _explode_bomb(unit, bomb: Dictionary) -> void:
	var s: Dictionary = unit.special[KEY]
	var world = R.world(unit)
	if world == null:
		return
	var pt: Vector2 = bomb.point
	var radius: float = float(bomb.radius)
	var base_dmg: float = float(bomb.damage)
	var kind: String = str(bomb.get("kind", "basic"))
	var b_mult: float = float(bomb.get("building_mult", 1.0))

	Effects.spawn_impact(pt, Color(1.0, 0.48, 0.12), roundi(radius * 0.9))
	if kind in ["escape", "breach"]:
		var fx_node = preload("res://scripts/core/yr_death_fx.gd").play(world, pt, "MININUKE", false, true)
		if fx_node == null:
			Ra2Fx.play(world.effects_root, pt, "MININUKE", 1.0, true)
			Ra2Sfx.play("ExplosionBarrel", pt)
		Effects.spawn_flash(pt, 28.0)
	else:
		Ra2Fx.play(world.effects_root, pt, "TWLT050", 0.85, true)
		Ra2Sfx.play("ExplosionCrazyIvan", pt)

	var hits := 0
	for target in world.units + world.buildings:
		if not AlliedAbilities.alive(target) or not R.enemy(unit, target):
			continue
		if target is Unit and (target.is_air_target() or target.embarked_in != null):
			continue
		if target.position.distance_to(pt) > radius + target.radius:
			continue
		var dmg := base_dmg * (b_mult if target is Building else 1.0)
		# Trigger existing "灼烧引信" (+18% chain bonus!)
		if s.fuses.has(target):
			dmg *= 1.18
		s.fuses[target] = {"left": 5.0}
		if bomb.get("twin", false) and target is Unit and not AlliedAbilities.infantry(target):
			target.special.sparkcore_slow = {"left": 1.5, "mult": 0.60}
			if target.has_method("_recompute_bonuses"):
				target._recompute_bonuses()
		if bomb.get("emp", false):
			if target is Unit:
				target._stun_timer = maxf(target._stun_timer, 1.6)
			elif target is Building:
				target._attack_cd = maxf(target._attack_cd, 1.6)
		target.special.sparkcore_killing_side = unit.side
		var before_hp := float(target.hp)
		R.hit(unit, target, dmg, pt)
		# Contract progress: damage to buildings & vehicles
		if unit.side == "ally" and (target is Building or Q.vehicle(target)) and Q.eligible(world, "TERROR"):
			Q.progress(world, "TERROR").second += minf(before_hp, dmg)
		hits += 1

	# Passive "备囊续火": every 4 basic blasts or every escape/W arms an aftershock echo bomb (+ 4s haste)
	if unit.passive.get("id") == PASSIVE and kind != "aftershock":
		var trigger_echo := false
		if bool(s.get("reserve_ready", false)):
			s.reserve_ready = false
			trigger_echo = true
		if kind == "basic":
			s.blast_counter = int(s.get("blast_counter", 0)) + 1
			if int(s.blast_counter) >= 4:
				s.blast_counter = 0
				s.reserve_ready = true
				R.label(unit, "备囊就绪")
		else:
			s.reserve_ready = true
		if trigger_echo:
			var echo_mult := R.value(unit, PASSIVE, "echo")
			s.bombs.append({
				"kind": "aftershock",
				"point": pt,
				"left": 0.60,
				"radius": radius * 0.92,
				"damage": base_dmg * echo_mult,
				"building_mult": b_mult,
			})
			s.haste_left = 4.0
			unit._recompute_bonuses()
			R.label(unit, "余烬副雷 · 追击")

	# Defense Lv.5: Escape blast hitting >=2 real enemies refunds 40% W cooldown
	if kind == "escape" and defense_rank(unit) >= 5 and hits >= 2:
		for ab in unit.abilities:
			if ab != null and ab.id == ACTIVE and ab.cd_left > 0.0:
				ab.cd_left *= 0.60
		R.label(unit, "脱壳返冷 40%")

static func killed(world, target) -> void:
	if target.special.get("sparkcore_killing_side") != "ally":
		return
	if target.side == "neutral" or BattleRequest.friendly("ally", target.side):
		return
	if Q.eligible(world, "TERROR"):
		if target is Unit or (target is Building and not target.weapon.is_empty()):
			Q.progress(world, "TERROR").first += 1.0
	for u in world.units:
		if not active(u) or u.side != "ally":
			continue
		var s: Dictionary = u.special[KEY]
		if target is Building and (not target.weapon.is_empty() or target.building_id in ["GACNST", "NACNST", "YACNST", "GAWEAP", "NAWEAP", "YAWEAP", "GAREFN", "NAREFN", "YAREFN"]):
			s.buildings_match = int(s.get("buildings_match", 0)) + 1
			if Q.eligible(world, "TERROR"):
				Q.progress(world, "TERROR").defenses = int(Q.progress(world, "TERROR").get("defenses", 0)) + 1
		# Command Lv.2: "殉爆连锁" when a fuse-marked target dies (1.5 cells, 65% dmg, up to 3 per 2s)
		if command_rank(u) >= 2 and s.fuses.has(target) and int(s.get("chain_used", 0)) < 3:
			s.chain_used = int(s.get("chain_used", 0)) + 1
			s.chain_cd = 2.0
			s.fuses.erase(target)
			s.bombs.append({
				"kind": "chain",
				"point": target.position,
				"left": 0.08,
				"radius": 1.5 * R.CELL,
				"damage": BASIC_BASE_DAMAGE * float(u.bonuses.get("attack_bonus", 1.0)) * 0.65,
				"building_mult": 1.0,
			})
			R.label(u, "殉爆连锁")

static func absorb(unit, amount: float, source = null, warhead := "", weapon := "") -> float:
	if amount <= 0.0 or not active(unit):
		return amount
	# Permanent immunity to self & friendly blast damage!
	if source != null:
		var attacker = R.owner(source)
		if attacker == unit or (is_instance_valid(attacker) and BattleRequest.friendly(unit.side, attacker.side)):
			return 0.0
	var s: Dictionary = unit.special[KEY]
	var dr := defense_rank(unit)
	var dmg := amount
	# Defense Lv.1: Infantry hero anti-oneshot toughness
	if dr >= 1 and dmg >= unit.hp:
		match warhead.trim_prefix("YR_SOV_").trim_prefix("YR_CAP_"):
			"ParasiteDog", "Parasite":
				dmg = minf(dmg, unit.max_hp * 0.33)
			"Gas", "RadBeamWarhead", "RadEruptionWarhead", "RadSite":
				dmg = minf(dmg, unit.max_hp * 0.50)
			"TerrorBombWH", "CRTerrorBombWH", "DemobombWH":
				dmg = minf(dmg, unit.max_hp * 0.50)
	# Charge shield absorption
	if float(s.get("shield_hp", 0.0)) > 0.0:
		var used := minf(dmg, float(s.shield_hp))
		s.shield_hp = float(s.shield_hp) - used
		dmg -= used
		if float(s.shield_hp) <= 0.0:
			s.shield_left = 0.0
	# Signature Passive: "活体自爆脱壳" when HP would drop <= 20% or lethal (NEVER dies while ready!)
	var after_hp: float = float(unit.hp) - dmg
	if after_hp <= float(unit.max_hp) * 0.20 and float(s.get("escape_cd", 0.0)) <= 0.0:
		_trigger_escape_blast(unit, source)
		var target_hp: float = float(unit.max_hp) * (0.40 if dr >= 3 else 0.30)
		unit.hp = maxf(unit.hp, target_hp)
		return 0.0
	return dmg

static func _trigger_escape_blast(unit, source = null) -> void:
	var s: Dictionary = unit.special[KEY]
	var dr := defense_rank(unit)
	var cr := command_rank(unit)
	var world = R.world(unit)
	s.escape_cd = 26.0 if dr >= 3 else 35.0
	s.stealth_left = 2.5
	if dr >= 5:
		s.untargetable_left = 2.5
	s.escapes_match = int(s.get("escapes_match", 0)) + 1
	if unit.side == "ally" and Q.eligible(world, "TERROR"):
		Q.progress(world, "TERROR").escapes = int(Q.progress(world, "TERROR").get("escapes", 0)) + 1

	var origin: Vector2 = unit.position
	var blast_dmg := BASIC_BASE_DAMAGE * float(unit.bonuses.get("attack_bonus", 1.0)) * 2.8
	_explode_bomb(unit, {
		"kind": "escape",
		"point": origin,
		"radius": 2.4 * R.CELL,
		"damage": blast_dmg,
		"building_mult": 1.35,
		"emp": dr >= 4,
	})
	if cr >= 5:
		s.fires.append({"point": origin, "radius": 2.2 * R.CELL, "left": 5.0, "tick": 0.25, "dps": BASIC_BASE_DAMAGE * 0.38})

	# Compute safe recoil leap direction (away from attacker or backwards along facing)
	var away := -Vector2.from_angle(unit.hull_angle)
	if source != null:
		var attacker = R.owner(source)
		if is_instance_valid(attacker) and attacker is Node2D and attacker.position.distance_to(origin) > 1.0:
			away = (origin - attacker.position).normalized()
	_start_leap(unit, origin, away, 2.6 * R.CELL)
	unit._recompute_bonuses()
	R.label(unit, "活体自爆脱壳！")

static func _start_leap(unit, origin: Vector2, dir: Vector2, dist: float) -> void:
	var s: Dictionary = unit.special[KEY]
	var world = R.world(unit)
	var dest := origin
	if world != null:
		for step in [1.0, 0.8, 0.6, 0.4, 0.2]:
			var cand: Vector2 = origin + dir * (dist * step)
			if cand.x > 20 and cand.y > 20 and cand.x < world.map_size - 20 and cand.y < world.map_size - 20:
				if not world.path_service.is_blocked(cand) and not world.in_water_world(cand):
					dest = cand
					break
	s.leap_from = origin
	s.leap_to = dest
	s.leap_dur = 0.40
	s.leap_left = 0.40
	unit.order_stop()

# --- W Active: "定向冲爆" (ap_sparkcore_breach) + Auto W (NEVER SUICIDES!) ---
static func cast(unit, ab, at: Vector2) -> bool:
	if ab.id != ACTIVE or not active(unit) or not ab.ready():
		return false
	var s: Dictionary = unit.special[KEY]
	if float(s.get("dash_left", 0.0)) > 0.0 or float(s.get("leap_left", 0.0)) > 0.0:
		return false
	if not at.is_finite():
		return false
	var dist: float = unit.position.distance_to(at)
	if dist > 5.5 * R.CELL:
		return false
	var dir: Vector2 = (at - unit.position).normalized() if dist > 2.0 else Vector2.from_angle(float(unit.hull_angle))
	unit.hull_angle = dir.angle()
	unit.order_stop()
	s.dash_from = unit.position
	s.dash_to = at - dir * minf(dist, 16.0)
	s.dash_dur = clampf(dist / (12.0 * R.CELL), 0.16, 0.36)
	s.dash_left = s.dash_dur
	s.untargetable_left = maxf(float(s.untargetable_left), float(s.dash_dur) + 0.42)
	ab.trigger_cooldown()
	R.label(unit, "定向冲爆！")
	return true

static func _detonate_breach(unit) -> void:
	var s: Dictionary = unit.special[KEY]
	var cr := command_rank(unit)
	var origin: Vector2 = unit.position
	var inertia_mult := 1.0 + 0.12 * int(s.get("run_stacks", 0))
	s.run_stacks = 0
	s.run_dist = 0.0
	var dmg := BASIC_BASE_DAMAGE * float(unit.bonuses.get("attack_bonus", 1.0)) * R.value(unit, ACTIVE, "damage") * inertia_mult
	_explode_bomb(unit, {
		"kind": "breach",
		"point": origin,
		"radius": 2.4 * R.CELL,
		"damage": dmg,
		"building_mult": 1.35,
	})
	if cr >= 5:
		s.fires.append({"point": origin, "radius": 2.2 * R.CELL, "left": 5.0, "tick": 0.25, "dps": BASIC_BASE_DAMAGE * 0.38})
	# Backflip 2.2 cells back toward starting dash position — 100% unscathed!
	var back_dir: Vector2 = (s.dash_from as Vector2) - origin
	back_dir = back_dir.normalized() if back_dir.length_squared() > 1.0 else -Vector2.from_angle(unit.hull_angle)
	_start_leap(unit, origin, back_dir, 2.2 * R.CELL)

static func auto_w_target(unit) -> Vector2:
	if not active(unit):
		return Vector2.INF
	var world = R.world(unit)
	if world == null:
		return Vector2.INF
	var reach := 5.0 * R.CELL
	var best_pt := Vector2.INF
	var best_score := 0.0
	var targets: Array = []
	for e in world.units + world.buildings:
		if not AlliedAbilities.alive(e) or not R.enemy(unit, e):
			continue
		if e is Unit and (e.is_air_target() or e.embarked_in != null):
			continue
		if world.actor_visible_to(unit.side, e) and unit.position.distance_to(e.position) <= reach:
			targets.append(e)
	for cand in targets:
		var cluster := 0
		var score := 0.0
		for other in targets:
			if cand.position.distance_to(other.position) <= 2.4 * R.CELL:
				cluster += 1
				score += (2.5 if other is Building else 1.4 if Q.vehicle(other) else 0.9)
		if cluster >= 2 or cand is Building:
			if score > best_score:
				best_score = score
				best_pt = cand.position
	return best_pt

static func entries(unit) -> Array:
	if not active(unit):
		return []
	const V := preload("res://scripts/units/expansion_visual.gd")
	var s: Dictionary = unit.special[KEY]
	var rows: Array = []
	if float(s.get("escape_cd", 0.0)) <= 0.0:
		rows.append(V.row("活体自爆脱壳 · 就绪", 0.0, false, "guard"))
	else:
		rows.append(V.row("脱壳背囊重装", float(s.escape_cd), false, "guard"))
	if int(s.get("run_stacks", 0)) > 0:
		rows.append(V.row("助燃惯性 ×%d" % int(s.run_stacks), 0.0, false, "attack"))
	if bool(s.get("reserve_ready", false)):
		rows.append(V.row("备囊续火 · 余烬副雷就绪", 0.0, false, "attack"))
	if float(s.get("shield_hp", 0.0)) > 0.0:
		rows.append(V.row("防爆推盾 (%d)" % roundi(float(s.shield_hp)), float(s.shield_left), false, "guard"))
	return rows
