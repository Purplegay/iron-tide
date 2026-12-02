extends Node2D
## 《铁潮：战区指挥》V4 RTS 史诗大兵团战场运行时：
## 1) 50~60 单位联合军团按「前线 / 中坚 / 后排」三层立体纵深布阵
## 2) 敌方 4 级基地体系：野战军队 / 前线军营（波次增援） / 重装副大本营（车厂+军营+后排） / 总司令部超级大本营
## 3) 战略 Buff 实战生效：超时空突袭（前锋直切敌后排）、铁幕无敌护盾、战地超频、间谍断电 EMP、轨道削弱与全部局外军工改造

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const Armory = preload("res://scripts/warzone/armory.gd")
const NativeMaps = preload("res://scripts/world/native_maps.gd")
const SovietSpecials = preload("res://scripts/units/soviet_specials.gd")

const DEFEND_SECONDS := 120.0
const EVACUATE_RADIUS := 240.0
const EMP_DURATION := 25.0

var world
var ctx: Dictionary = {}
var kind: String = "assault"
var enemy_base_mode: String = "army_only"
var enemy_has_hq_target: bool = false
var enemy_emp_active: bool = false
var elapsed: float = 0.0
var evacuate_point: Vector2 = Vector2.INF
var status_label: Label
var supply_label: Label
var evacuate_btn: Button
var retreat_dialog: ConfirmationDialog
var _tick_acc: float = 0.0
var _enemy_ai_acc: float = 0.0
var _enemy_wave_acc: float = 0.0
var _enemy_waves_spawned: int = 0
var _enemy_waves_max: int = 0
var _enemy_alerted: bool = false
var _setup_frame: int = 0

func setup(battle) -> bool:
	world = battle
	ctx = Rules.context()
	if ctx.is_empty():
		return false
	kind = str(ctx.get("kind", "assault"))
	enemy_base_mode = str(ctx.get("enemy_base_mode", "army_only"))
	enemy_emp_active = bool(ctx.get("enemy_emp", false))
	enemy_has_hq_target = false
	_enemy_alerted = kind in ["defend_bridge", "evacuate"]
	_setup_frame = Engine.get_process_frames()
	_enemy_waves_spawned = 0
	_enemy_waves_max = 0 if enemy_emp_active else (3 if enemy_base_mode == "camp" else (4 if enemy_base_mode == "forward_base" else 0))
	z_index = DepthLayers.ORDER_PREVIEW
	world.mission.name = "战区指挥 · " + str(ctx.get("title", "战区交战"))
	world.allied_state.warzone_active = true
	world.allied_state.warzone_outcome = ""
	world.allied_state.warzone_extracted_uids = []

	var cut := str(ctx.get("supply_status", "road")) == "cut"
	var budget := int(ctx.get("rts_budget", 0))
	var tmods: Dictionary = ctx.get("tech_mods", {})
	var ae: Dictionary = ctx.get("armory_effects", {})
	var active_buffs: Dictionary = ctx.get("active_buffs", {})
	var chrono_strike := bool(ctx.get("chrono_strike", false)) or int(active_buffs.get("chrono_strike", 0)) > 0
	var iron_curtain := int(active_buffs.get("iron_curtain", 0)) > 0
	var overclock := int(active_buffs.get("overclock", 0)) > 0
	var airborne_buff := int(active_buffs.get("airborne_assault", 0)) > 0

	var cut_emergency := int(tmods.get("cut_emergency_funds", 0)) if (cut and kind != "evacuate") else 0
	world.funds = float(cut_emergency) if (cut or kind == "evacuate") else float(budget)
	Events.funds_changed.emit(world.funds)

	# 1) 彻底清理遭遇战默认初始单位与白送采矿车
	var has_base := bool(ctx.get("has_base", false))
	var facilities: Array = ctx.get("facilities", [])
	var owned_harvesters := int(ctx.get("harvesters", 0)) if (has_base or "refinery" in facilities or "war_factory" in facilities) else 0
	for u in world.units.duplicate():
		if not world.actor_alive(u):
			continue
		if u.side in ["ally", "enemy"]:
			u.queue_free()

	# 2) 按大地图真实态势部署我方与敌方 4 级基地结构（army_only / camp / forward_base / hq）
	var country := str(ctx.get("country", WorldMap.FACTION_ALLIED))
	var enemy_country := str(ctx.get("enemy_country", WorldMap.FACTION_SOVIET if country == WorldMap.FACTION_ALLIED else WorldMap.FACTION_ALLIED))
	var ally_hq_pos: Vector2 = world.player_start()
	var enemy_hq_pos: Vector2 = world.enemy_base_center
	var mob_mcv_id := str(ctx.get("mobile_mcv_id", ""))
	var defense_slots: Dictionary = ctx.get("defense_slots", {})
	var defense_placements: Array = ctx.get("defense_placements", [])
	var mine_refineries := int(ctx.get("mine_refineries", 0))
	_setup_ally_projection(country, has_base, facilities, defense_slots, defense_placements, owned_harvesters, mob_mcv_id, cut, ally_hq_pos, enemy_hq_pos, mine_refineries, ae)
	_setup_enemy_projection(enemy_country, enemy_base_mode, enemy_hq_pos, ally_hq_pos)
	if world.path_service != null:
		world.path_service.rebuild_terrain(world._path_blockers(), world.allied_state.get("convoy_roads", []))

	# 3) 计算战线方向向量，用于「前线 / 中坚 / 后排」三层立体纵深阵型排布！
	var ally_origin: Vector2 = world.path_service.ground_near_base(ally_hq_pos)
	if not ally_origin.is_finite():
		ally_origin = ally_hq_pos
	var enemy_origin: Vector2 = world.path_service.ground_near_base(enemy_hq_pos)
	if not enemy_origin.is_finite():
		enemy_origin = enemy_hq_pos
	var ally_to_enemy := (enemy_origin - ally_origin).normalized()
	if ally_to_enemy.length_squared() < 0.01:
		ally_to_enemy = Vector2(1.0, 0.0)

	# 4) 部署我方大兵团（支持主力+协同 50~60 单位，按前线/中坚/后排立体布阵 + 超时空切后排突击组！）
	var p_units: Array = ctx.get("player_units", [])
	var p_line_idx := {"front": 0, "mid": 0, "rear": 0}
	var p_naval_idx := 0
	var chrono_flank_slots := 4 if (chrono_strike and kind == "assault") else 0
	var chrono_flank_used := 0
	var tower_chip_ratio := 0.0
	var has_future_aura := false
	for r_chk: Dictionary in p_units:
		var uid_c := str(r_chk.get("id", ""))
		if MetaProgress.is_warzone_unit_mod_active(uid_c):
			var ueff_c: Dictionary = Armory.unit_profile(uid_c).get("effects", {})
			tower_chip_ratio = maxf(tower_chip_ratio, float(ueff_c.get("prebattle_tower_chip", 0.0)))
			if float(ueff_c.get("legion_atk_aura", 0.0)) > 0.0:
				has_future_aura = true

	var ally_atk_global := float(tmods.get("attack_mult", 1.0)) * (1.10 if bool(ctx.get("airfield_bonus", false)) else 1.0)
	if has_future_aura:
		ally_atk_global *= 1.15
	if chrono_strike:
		ally_atk_global *= (1.20 + float(ae.get("chrono_atk_extra", 0.0)))
	if overclock:
		ally_atk_global *= 1.15
	if airborne_buff:
		ally_atk_global *= 1.12
	if float(ae.get("global_sw_atk", 0.0)) > 0.0:
		ally_atk_global *= (1.0 + float(ae.get("global_sw_atk", 0.0)))

	var ally_hp_global := float(tmods.get("hp_mult", 1.0)) * (1.25 if iron_curtain else 1.0) * (1.0 + float(ae.get("global_sw_hp", 0.0)))
	var ic_sum := Vector2.ZERO
	var ic_cnt := 0

	for i in p_units.size():
		var row: Dictionary = p_units[i]
		var uid := str(row.get("id", "E1"))
		var line := Armory.unit_line(uid)
		var pos := Vector2.ZERO
		var is_chrono_flanker := false
		if WorldMap.is_naval_unit(uid):
			pos = _find_naval_spawn_spot(ally_origin, p_naval_idx)
			p_naval_idx += 1
		elif chrono_flank_used < chrono_flank_slots and line in ["front", "mid"]:
			# 超时空突袭前锋小队：直接切入敌方后排侧翼！
			var flank_perp := Vector2(-ally_to_enemy.y, ally_to_enemy.x)
			var flank_center := enemy_origin + ally_to_enemy * 185.0 + flank_perp * (210.0 if chrono_flank_used % 2 == 0 else -210.0)
			pos = _find_layered_spawn_spot(flank_center, -ally_to_enemy, "mid", chrono_flank_used)
			chrono_flank_used += 1
			is_chrono_flanker = true
		else:
			var l_idx := int(p_line_idx.get(line, 0))
			p_line_idx[line] = l_idx + 1
			pos = _find_layered_spawn_spot(ally_origin, ally_to_enemy, line, l_idx)

		var unit = world.spawn_unit(uid, "ally", pos)
		if unit == null:
			continue
		unit.special[Rules.MEMBER_TAG] = true
		unit.special[Rules.UID_TAG] = str(row.get("uid", "p_%d" % i))
		unit.special["warzone_legion_id"] = str(row.get("legion_id", str(ctx.get("legion_id", ""))))
		var rank := clampi(int(row.get("rank", 0)), 0, 2)
		if rank > 0:
			unit._grant_veteran(rank, false)
		unit._vet_kills = float(row.get("xp", 0.0))

		# 综合加成：科技树 + 战略 Buff + 局外建筑/单位改造
		var atk_mult := ally_atk_global
		var hp_mult := ally_hp_global
		var spd_mult := 1.0
		if chrono_strike:
			spd_mult *= 1.25
		if overclock:
			spd_mult *= 1.20
		var is_inf := uid in ["E1", "GGI", "E2", "FLAKT", "SNIPE", "DESO", "CLEG", "TANY", "BORIS", "JUMPJET", "SHK", "INIT", "BRUTE"]
		var is_nav := WorldMap.is_naval_unit(uid)
		if is_inf:
			atk_mult *= float(ae.get("infantry_atk_mult", 1.0))
		elif is_nav:
			atk_mult *= float(ae.get("naval_atk_mult", 1.0))
		else:
			hp_mult *= float(ae.get("vehicle_hp_mult", 1.0))
		if line == "rear" and float(ae.get("rear_attack_mult", 0.0)) > 0.0:
			atk_mult *= (1.0 + float(ae.get("rear_attack_mult", 0.0)))
		if uid in ["SREF", "APOC", "ZEP", "TTNK", "TANY", "BORIS", "R3MIRAGE", "R3FUTURE"]:
			atk_mult *= float(ae.get("hightech_atk_mult", 1.0))
		if MetaProgress.is_warzone_unit_mod_active(uid):
			var ueff: Dictionary = Armory.unit_profile(uid).get("effects", {})
			atk_mult *= (1.0 + float(ueff.get("rts_atk", 0.0)))
			hp_mult *= (1.0 + float(ueff.get("rts_hp", 0.0)))
			spd_mult *= (1.0 + float(ueff.get("rts_speed", 0.0)))
		if rank >= 1:
			var vatk := float(tmods.get("vet_attack_bonus", 0.0))
			var vspd := float(tmods.get("vet_speed_bonus", 0.0))
			if vatk > 0.0:
				atk_mult *= (1.0 + vatk)
			if vspd > 0.0:
				spd_mult *= (1.0 + vspd)

		if atk_mult > 1.001:
			unit._base_atk *= atk_mult
			unit.bonuses.attack_bonus *= atk_mult
		if hp_mult > 1.001:
			unit.max_hp *= hp_mult
		if spd_mult > 1.001:
			unit._base_speed *= spd_mult
			unit.move_speed *= spd_mult
		unit.hp = clampf(unit.max_hp * clampf(float(row.get("hp", 1.0)), 0.08, 1.0), 1.0, unit.max_hp)
		# 铁幕护盾：前排重装开局 15 秒真实铁幕无敌护盾（黑红脉冲 + 受击偏折特效/音效）！
		if iron_curtain and (line == "front" or is_chrono_flanker):
			unit.special["iron_left"] = 15.0
			SovietSpecials.sync_tint(unit)
			unit.queue_redraw()
			ic_sum += unit.position
			ic_cnt += 1

	# 4a) 铁幕护盾开局降临光效（在前排铁幕单位群质心播一次原版 IRONBLST）
	if iron_curtain and ic_cnt > 0 and world.effects_root != null:
		var ic_blast = Ra2Fx.play(world.effects_root, ic_sum / float(ic_cnt), "IRONBLST", 1.6, true)
		if ic_blast != null:
			ic_blast.tint = Color(1.0, 0.72, 0.68, 0.95)

	# 4b) V3 火箭车 / 自爆卡车战前炮击削塔改造生效
	if tower_chip_ratio > 0.0 and kind == "assault":
		for b in world.buildings:
			if is_instance_valid(b) and not b.is_dead() and b.side == "enemy" and bool(b.special.get("warzone_enemy_fort_def", false)):
				b.hp = maxf(b.max_hp * 0.25, b.hp * (1.0 - tower_chip_ratio))

	# 5) 部署敌军真实编制（严格按敌方前线 / 中坚 / 后排三层立体站位！）
	var e_units: Array = ctx.get("enemy_units", [])
	var e_line_idx := {"front": 0, "mid": 0, "rear": 0}
	var spawned_enemies: Array = []
	for i in e_units.size():
		var row: Dictionary = e_units[i]
		var euid := str(row.get("id", "E2"))
		var eline := Armory.unit_line(euid)
		var el_idx := int(e_line_idx.get(eline, 0))
		e_line_idx[eline] = el_idx + 1
		var pos := _find_layered_spawn_spot(enemy_origin, -ally_to_enemy, eline, el_idx)
		var unit = world.spawn_unit(euid, "enemy", pos)
		if unit == null:
			continue
		unit.special[Rules.ENEMY_TAG] = true
		unit.special[Rules.UID_TAG] = str(row.get("uid", "e_%d" % i))
		unit.special.warzone_force_id = str(row.get("force_id", ""))
		if str(row.get("faction", ctx.get("enemy_faction", "enemy"))) == WorldMap.FACTION_FUTURETECH:
			unit.special["expedition_reinforcement_paint"] = true
			unit.refresh_house_color()
		var rank := clampi(int(row.get("rank", 0)), 0, 2)
		if rank > 0:
			unit._grant_veteran(rank, false)
		unit._vet_kills = float(row.get("xp", 0.0))
		unit.hp = clampf(unit.max_hp * clampf(float(row.get("hp", 1.0)), 0.08, 1.0), 1.0, unit.max_hp)
		spawned_enemies.append(unit)

	# 6) 胜负目标与敌军初始动作
	match kind:
		"assault":
			if enemy_base_mode in ["hq", "forward_base"]:
				var target_b = _primary_building("enemy")
				if target_b != null:
					target_b.special.warzone_target = "enemy_hq"
					enemy_has_hq_target = true
		"defend_bridge":
			var ally_b = _primary_building("ally")
			if ally_b != null:
				ally_b.special.warzone_target = "ally_hq"
			var goal: Vector2 = ally_b.position if ally_b != null else ally_origin
			for eu in spawned_enemies:
				eu.order_move(goal, true)
		"evacuate":
			var away_dir := (ally_origin - enemy_origin).normalized()
			if away_dir.length_squared() < 0.01:
				away_dir = Vector2(-1.0, 0.5).normalized()
			var desired := ally_origin + away_dir * 320.0
			evacuate_point = world.path_service.nearest_reachable(desired, ally_origin, false, 48)
			if not evacuate_point.is_finite():
				evacuate_point = ally_origin
			for eu in spawned_enemies:
				eu.order_move(ally_origin, true)

	var enemy_note := "敌方野战军团（前排+后排，无基地建筑）。"
	match enemy_base_mode:
		"hq": enemy_note = "敌方总司令部大本营（前线防塔墙+双军营/车厂+后排核电核心）！"
		"forward_base": enemy_note = "敌方副大本营重工要塞（前线防塔+中军兵营/车厂波次增援+后排电厂副基）！"
		"camp": enemy_note = "敌方前线军营（前沿防塔+敌方兵营波次增援+后排电厂，拔掉军营即可断援）！"
	if enemy_emp_active:
		enemy_note += "【EMP断电生效：敌防塔瘫痪 25 秒且军营停产！】"

	var buff_tags: Array[String] = []
	if chrono_strike:
		buff_tags.append("超时空突袭(切后排)")
	if iron_curtain:
		buff_tags.append("铁幕无敌护盾")
	if overclock:
		buff_tags.append("战地超频")
	if airborne_buff:
		buff_tags.append("空降突击")
	var buff_note := " ｜ 生效 Buff：" + "、".join(buff_tags) if not buff_tags.is_empty() else ""

	if cut:
		Events.emit_message("补给已切断：仅靠现存军团作战。%s%s" % [enemy_note, buff_note], UiKit.COL_WARN)
	else:
		Events.emit_message("大兵团立体会战展开（我方 %d vs 敌方 %d）！%s%s" % [p_units.size(), e_units.size(), enemy_note, buff_note], UiKit.COL_GOLD)

	queue_redraw()
	return true

func _setup_ally_projection(country: String, has_base: bool, facilities: Array, defense_slots: Dictionary, defense_placements: Array, owned_harvesters: int, mob_mcv_id: String, cut: bool, hq_pos: Vector2, enemy_pos: Vector2, mine_refineries: int = 0, ae: Dictionary = {}) -> void:
	var hq_bid := WorldMap.hq_building_id(country)
	var ref_bid := WorldMap.facility_rts_bid(country, "refinery")
	var wf_bid := WorldMap.facility_rts_bid(country, "war_factory")
	var rep_bid := WorldMap.facility_rts_bid(country, "repair_bay")
	var def_bid := WorldMap.facility_rts_bid(country, "defense")
	var pow_bid := "NAPOWR" if country == WorldMap.FACTION_SOVIET else "GAPOWR"
	var harv_uid := WorldMap.harvester_unit_id(country)
	var def_hp_mult := float(ae.get("rts_defense_hp_mult", 1.0))
	var harv_hp_mult := float(ae.get("rts_harv_hp_mult", 1.0))
	var extra_def_towers := int(ae.get("defense_tower_extra", 0))

	if has_base:
		var has_ref := "refinery" in facilities
		var existing_ref = null
		for b in world.buildings.duplicate():
			if not is_instance_valid(b) or b.is_dead() or b.side != "ally":
				continue
			if str(b.building_id) == hq_bid:
				b.special[Rules.PROJECTED_HQ_TAG] = true
			elif str(b.building_id) == ref_bid:
				if has_ref:
					b.special[Rules.PROJECTED_FAC_TAG] = "refinery"
					existing_ref = b
				else:
					_remove_building(b)

		if has_ref and existing_ref == null:
			var b_ref = _spawn_projected_building(ref_bid, hq_pos + Vector2(-190, 180))
			if b_ref != null:
				b_ref.special[Rules.PROJECTED_FAC_TAG] = "refinery"
				existing_ref = b_ref

		if "war_factory" in facilities:
			var b_wf = _spawn_projected_building(wf_bid, hq_pos + Vector2(190, 170))
			if b_wf != null:
				b_wf.special[Rules.PROJECTED_FAC_TAG] = "war_factory"

		if "repair_bay" in facilities:
			var b_rep = _spawn_projected_building(rep_bid, hq_pos + Vector2(-180, -150))
			if b_rep != null:
				b_rep.special[Rules.PROJECTED_FAC_TAG] = "repair_bay"

		if "shipyard" in facilities:
			var sy_bid := WorldMap.facility_rts_bid(country, "shipyard")
			var sy_pos := _find_naval_building_spot(hq_pos)
			var b_sy = world._place_building(sy_bid, "ally", sy_pos, true, false)
			if b_sy != null:
				b_sy.special[Rules.PROJECTED_FAC_TAG] = "shipyard"

		var extra_offsets := {
			"barracks": Vector2(160, -130),
			"radar": Vector2(-90, -210),
			"tech_lab": Vector2(-260, -210),
			"power_plant": Vector2(-280, 40),
			"ore_purifier": Vector2(-260, 220),
			"spy_clone": Vector2(60, -240),
			"tactical_sw": Vector2(-340, -220),
			"super_weapon": Vector2(-320, -120)
		}
		var power_need_extra := 0
		for efid: String in extra_offsets:
			if efid in facilities:
				var ebid := WorldMap.facility_rts_bid(country, efid)
				var b_ex = _spawn_projected_building(ebid, hq_pos + Vector2(extra_offsets[efid]))
				if b_ex != null:
					b_ex.special[Rules.PROJECTED_FAC_TAG] = efid
				if efid in ["radar", "tech_lab", "ore_purifier", "spy_clone", "tactical_sw", "super_weapon"]:
					power_need_extra += 1
		if power_need_extra > 0:
			for pi in power_need_extra:
				_spawn_projected_building(pow_bid, hq_pos + Vector2(-260 - pi * 70, 95))

		if "defense" in facilities:
			_spawn_projected_building(pow_bid, hq_pos + Vector2(-240, -20))
			var toward := (enemy_pos - hq_pos).normalized()
			if toward.length_squared() < 0.01:
				toward = Vector2(1.0, 0.0)
			var perp := Vector2(-toward.y, toward.x)
			var tower_lats: Array = [-115.0, 115.0]
			if extra_def_towers >= 2:
				tower_lats.append_array([-230.0, 230.0])
			for lat_v in tower_lats:
				var tower_pos: Vector2 = hq_pos + toward * 240.0 + perp * float(lat_v)
				var b_def = _spawn_projected_building(def_bid, tower_pos)
				if b_def != null:
					b_def.special[Rules.PROJECTED_FAC_TAG] = "defense"
					if def_hp_mult > 1.01:
						b_def.max_hp *= def_hp_mult
						b_def.hp = b_def.max_hp

		if not defense_slots.is_empty() or not defense_placements.is_empty():
			_spawn_positioned_defenses(country, defense_slots, defense_placements, hq_pos, enemy_pos, pow_bid, def_hp_mult)

		if mine_refineries > 0:
			_spawn_mine_refineries(ref_bid, mine_refineries, hq_pos)

		if owned_harvesters > 0 and not cut and kind != "evacuate":
			var ref_origin: Vector2 = existing_ref.position if existing_ref != null else hq_pos
			for hi in owned_harvesters:
				var hpos := _find_spawn_spot(ref_origin, hi + 1, harv_uid)
				var hu = world.spawn_unit(harv_uid, "ally", hpos, existing_ref)
				if hu != null and harv_hp_mult > 1.01:
					hu.max_hp *= harv_hp_mult
					hu.hp = hu.max_hp
		return

	if not mob_mcv_id.is_empty():
		for b in world.buildings.duplicate():
			if is_instance_valid(b) and not b.is_dead() and b.side == "ally":
				_remove_building(b)
		var mcv_spot := _find_spawn_spot(hq_pos, 0, WorldMap.mcv_unit_id(country))
		var mcv_unit = world.spawn_unit(WorldMap.mcv_unit_id(country), "ally", mcv_spot)
		if mcv_unit != null:
			mcv_unit.special[Rules.MCV_TAG] = true
		if kind == "defend_bridge":
			if mine_refineries > 0:
				_spawn_mine_refineries(ref_bid, mine_refineries, hq_pos)
			if not defense_slots.is_empty() or not defense_placements.is_empty():
				_spawn_positioned_defenses(country, defense_slots, defense_placements, hq_pos, enemy_pos, pow_bid, def_hp_mult)
		return

	for b in world.buildings.duplicate():
		if is_instance_valid(b) and not b.is_dead() and b.side == "ally":
			_remove_building(b)
	if kind == "defend_bridge":
		var existing_ref2 = null
		if "refinery" in facilities:
			existing_ref2 = _spawn_projected_building(ref_bid, hq_pos + Vector2(-190, 180))
			if existing_ref2 != null:
				existing_ref2.special[Rules.PROJECTED_FAC_TAG] = "refinery"
		if "war_factory" in facilities:
			var b_wf2 = _spawn_projected_building(wf_bid, hq_pos + Vector2(190, 170))
			if b_wf2 != null:
				b_wf2.special[Rules.PROJECTED_FAC_TAG] = "war_factory"
		if "barracks" in facilities:
			var b_bar2 = _spawn_projected_building(WorldMap.facility_rts_bid(country, "barracks"), hq_pos + Vector2(160, -130))
			if b_bar2 != null:
				b_bar2.special[Rules.PROJECTED_FAC_TAG] = "barracks"
		if "shipyard" in facilities:
			var sy_bid2 := WorldMap.facility_rts_bid(country, "shipyard")
			var b_sy2 = world._place_building(sy_bid2, "ally", _find_naval_building_spot(hq_pos), true, false)
			if b_sy2 != null:
				b_sy2.special[Rules.PROJECTED_FAC_TAG] = "shipyard"
		if mine_refineries > 0:
			_spawn_mine_refineries(ref_bid, mine_refineries, hq_pos)
		if not defense_slots.is_empty() or not defense_placements.is_empty():
			_spawn_positioned_defenses(country, defense_slots, defense_placements, hq_pos, enemy_pos, pow_bid, def_hp_mult)
		if owned_harvesters > 0 and not cut:
			var ref_origin2: Vector2 = existing_ref2.position if existing_ref2 != null else hq_pos
			for hi in owned_harvesters:
				var hpos2 := _find_spawn_spot(ref_origin2, hi + 1, harv_uid)
				var hu2 = world.spawn_unit(harv_uid, "ally", hpos2, existing_ref2)
				if hu2 != null and harv_hp_mult > 1.01:
					hu2.max_hp *= harv_hp_mult
					hu2.hp = hu2.max_hp

func _spawn_mine_refineries(ref_bid: String, count: int, hq_pos: Vector2) -> void:
	var offsets: Array[Vector2] = [Vector2(-150, 290), Vector2(40, 290)]
	for mi in mini(count, offsets.size()):
		var b_mr = _spawn_projected_building(ref_bid, hq_pos + offsets[mi])
		if b_mr != null:
			b_mr.special[Rules.MINE_REF_TAG] = true

func _spawn_positioned_defenses(country: String, defense_slots: Dictionary, defense_placements: Array, hq_pos: Vector2, enemy_pos: Vector2, pow_bid: String, hp_mult: float = 1.0) -> void:
	var toward := (enemy_pos - hq_pos).normalized()
	if toward.length_squared() < 0.01:
		toward = Vector2(1.0, 0.0)
	var perp := Vector2(-toward.y, toward.x)
	var powered_count := 0

	for row_raw in defense_placements:
		if not (row_raw is Dictionary):
			continue
		var row: Dictionary = row_raw
		var duid := str(row.get("uid", ""))
		var dbid := str(row.get("bid", ""))
		if dbid.is_empty():
			continue
		var z := str(row.get("zone", "front"))
		var pos := Vector2(float(row.get("x", hq_pos.x)), float(row.get("y", hq_pos.y)))
		var wdir := int(row.get("wall_dir", 0))
		if dbid in ["GAWALL", "NAWALL"]:
			var segs := Rules.wall_segment_positions(pos, toward, wdir, 40.0)
			for wp in segs:
				var bw = _spawn_exact_building(dbid, wp)
				if bw != null:
					bw.special["warzone_def_uid"] = duid
					bw.special["warzone_def_zone"] = z
					bw.special["warzone_def_bid"] = dbid
		else:
			var bd = _spawn_exact_building(dbid, pos)
			if bd != null:
				bd.special["warzone_def_uid"] = duid
				bd.special["warzone_def_zone"] = z
				bd.special["warzone_def_bid"] = dbid
				if hp_mult > 1.01:
					bd.max_hp *= hp_mult
					bd.hp = bd.max_hp
			if dbid in ["ATESLA", "TESLA", "NASAM", "NAFLAK", "GTGCAN", "GAGAP", "NAPSIS"]:
				powered_count += 1

	for zone_id: String in WorldMap.DEFENSE_ZONE_ORDER:
		var arr = defense_slots.get(zone_id, [])
		if not (arr is Array) or (arr as Array).is_empty():
			continue
		for idx in (arr as Array).size():
			var dbid := str((arr as Array)[idx])
			var lateral := -85.0 if idx == 0 else 85.0
			var desired := hq_pos
			match zone_id:
				"front":  desired = hq_pos + toward * 310.0 + perp * lateral
				"north":  desired = hq_pos + toward * 120.0 + perp * (-260.0 - float(idx) * 75.0)
				"south":  desired = hq_pos + toward * 120.0 + perp * (260.0 + float(idx) * 75.0)
				"center": desired = hq_pos + toward * 115.0 + perp * lateral
				"rear":   desired = hq_pos - toward * 190.0 + perp * lateral
			if dbid in ["GAWALL", "NAWALL"]:
				for wi in 4:
					var wpos: Vector2 = desired + perp * ((float(wi) - 1.5) * 44.0)
					var bw = _spawn_projected_building(dbid, wpos)
					if bw != null and wi == 0:
						bw.special["warzone_def_zone"] = zone_id
						bw.special["warzone_def_bid"] = dbid
			else:
				var bd = _spawn_projected_building(dbid, desired)
				if bd != null:
					bd.special["warzone_def_zone"] = zone_id
					bd.special["warzone_def_bid"] = dbid
					if hp_mult > 1.01:
						bd.max_hp *= hp_mult
						bd.hp = bd.max_hp
				if dbid in ["ATESLA", "TESLA", "NASAM", "NAFLAK", "GTGCAN", "GAGAP"]:
					powered_count += 1

	if powered_count > 0:
		var needed_pows := clampi(int(ceil(float(powered_count) / 2.0)), 1, 3)
		for pi in needed_pows:
			var ppos: Vector2 = hq_pos - toward * 240.0 + perp * (float(pi - 1) * 90.0)
			_spawn_projected_building(pow_bid, ppos)

func _spawn_exact_building(bid: String, exact_pos: Vector2):
	var clamped := Vector2(clampf(exact_pos.x, 80.0, world.map_size - 80.0), clampf(exact_pos.y, 80.0, world.map_size - 80.0))
	var snapped: Vector2 = world.snap_build_pos(clamped)
	var bd: Dictionary = GameData.get_building(bid)
	if not bd.is_empty() and world.build_spot_ok(snapped, bd, true, "ally", null, true).get("ok", false):
		return world._place_building(bid, "ally", snapped, true, false)
	return _spawn_projected_building(bid, snapped)

## 按大地图敌方 4 级据点态势部署敌方三层立体基地（前线防塔 / 中军军营与车厂 / 后排电厂与副基核心）：
func _setup_enemy_projection(enemy_country: String, mode: String, enemy_pos: Vector2, ally_pos: Vector2) -> void:
	var is_sov := enemy_country == WorldMap.FACTION_SOVIET
	var pow_bid := "NAPOWR" if is_sov else "GAPOWR"
	var bar_bid := "NAHAND" if is_sov else "GAPILE"
	var wf_bid := "NAWEAP" if is_sov else "GAWEAP"
	var hq_bid := "NACNST" if is_sov else "GACNST"
	var light_def := "NALASR" if is_sov else "GAPILL"
	var heavy_def := "TESLA" if is_sov else "ATESLA"
	var aa_def := "NAFLAK" if is_sov else "NASAM"

	var toward := (ally_pos - enemy_pos).normalized()
	if toward.length_squared() < 0.01:
		toward = Vector2(-1.0, 0.0)
	var perp := Vector2(-toward.y, toward.x)

	if mode == "hq":
		# 总司令部：保留遭遇战主基地，并加筑前线双防塔墙！
		for sgn: float in [-1.0, 1.0]:
			var tpos := enemy_pos + toward * 260.0 + perp * (135.0 * sgn)
			var bd = _spawn_projected_building(heavy_def, tpos, "enemy")
			if bd != null:
				bd.special["warzone_enemy_fort_def"] = true
		if enemy_emp_active:
			_apply_enemy_emp_initial()
		return

	# 非 HQ 模式先清空遭遇战默认建筑，严格按本节点层级重建前线/中军/后排！
	for b in world.buildings.duplicate():
		if is_instance_valid(b) and not b.is_dead() and b.side == "enemy":
			_remove_building(b)
	world.enemy_funds = 0.0
	if world.get("enemy_struct_queue") is Array:
		world.enemy_struct_queue.clear()
	if world.get("enemy_struct_ready") is Dictionary:
		world.enemy_struct_ready.clear()
	if is_instance_valid(world.skirmish_ai):
		world.skirmish_ai.set_process(false)

	if mode == "army_only":
		return

	if mode == "camp":
		# 敌方前线军营：前线 2 座碉堡防塔 + 中军 1 座兵营（持续波次出兵！）+ 后排 1 座发电厂
		var p_rear = _spawn_projected_building(pow_bid, enemy_pos - toward * 170.0, "enemy")
		if p_rear != null:
			p_rear.special["warzone_enemy_rear"] = true
		var b_bar = _spawn_projected_building(bar_bid, enemy_pos - toward * 20.0 + perp * 60.0, "enemy")
		if b_bar != null:
			b_bar.special["warzone_enemy_prod"] = "barracks"
		for sgn: float in [-1.0, 1.0]:
			var tpos := enemy_pos + toward * 215.0 + perp * (115.0 * sgn)
			var bd = _spawn_projected_building(light_def, tpos, "enemy")
			if bd != null:
				bd.special["warzone_enemy_fort_def"] = true
	elif mode == "forward_base":
		# 敌方重装副大本营：前线 2 座高能防塔 + 1 防空炮 | 中军兵营 + 战车工厂 | 后排副建造厂 + 2 座电厂！
		var b_hq = _spawn_projected_building(hq_bid, enemy_pos - toward * 165.0, "enemy")
		if b_hq != null:
			b_hq.special["warzone_enemy_base_core"] = true
			b_hq.special["warzone_enemy_rear"] = true
		for sgn_p: float in [-1.0, 1.0]:
			var bp = _spawn_projected_building(pow_bid, enemy_pos - toward * 235.0 + perp * (110.0 * sgn_p), "enemy")
			if bp != null:
				bp.special["warzone_enemy_rear"] = true
		var b_bar2 = _spawn_projected_building(bar_bid, enemy_pos + perp * 125.0, "enemy")
		if b_bar2 != null:
			b_bar2.special["warzone_enemy_prod"] = "barracks"
		var b_wf = _spawn_projected_building(wf_bid, enemy_pos - perp * 125.0, "enemy")
		if b_wf != null:
			b_wf.special["warzone_enemy_prod"] = "war_factory"
		for sgn: float in [-1.0, 1.0]:
			var tpos := enemy_pos + toward * 235.0 + perp * (130.0 * sgn)
			var bd = _spawn_projected_building(heavy_def, tpos, "enemy")
			if bd != null:
				bd.special["warzone_enemy_fort_def"] = true
		var b_aa = _spawn_projected_building(aa_def, enemy_pos + toward * 165.0, "enemy")
		if b_aa != null:
			b_aa.special["warzone_enemy_fort_def"] = true

	if enemy_emp_active:
		_apply_enemy_emp_initial()

func _apply_enemy_emp_initial() -> void:
	for b in world.buildings:
		if not is_instance_valid(b) or b.is_dead() or b.side != "enemy":
			continue
		if b.power > 0:
			b.special["warzone_emp_orig_power"] = b.power
			b.power = 0
		if b.special.get("warzone_enemy_fort_def", false):
			b.powered = true
	if world.has_method("invalidate_building_membership"):
		world.invalidate_building_membership()

func _spawn_projected_building(bid: String, desired_pos: Vector2, side: String = "ally"):
	var clamped := Vector2(clampf(desired_pos.x, 120.0, world.map_size - 120.0), clampf(desired_pos.y, 120.0, world.map_size - 120.0))
	var site: Vector2 = NativeMaps.find_base_site(world, clamped, bid) if NativeMaps.has(world.map_layout()) else clamped
	if not site.is_finite():
		site = clamped
	return world._place_building(bid, side, site, true, false)

func _remove_building(b) -> void:
	world.buildings.erase(b)
	b.queue_free()
	world.invalidate_building_membership()

func install_hud(layer: CanvasLayer) -> void:
	var panel := UiKit.make_panel(UiKit.COL_PANEL, UiKit.COL_GOLD, 6, 2, 10)
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.offset_left = 12
	panel.offset_top = 56
	panel.custom_minimum_size = Vector2(390, 0)
	layer.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	var head := UiKit.make_label("战区指挥 · " + str(ctx.get("title", "")), 15, UiKit.COL_GOLD)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(head)

	supply_label = UiKit.make_label("", 12, UiKit.COL_WARN if str(ctx.get("supply_status", "")) == "cut" else UiKit.COL_OK)
	supply_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(supply_label)

	status_label = UiKit.make_label("", 13, UiKit.COL_TEXT)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	col.add_child(btn_row)

	var focus_btn := UiKit.make_button("定位目标", 12)
	focus_btn.pressed.connect(focus_objective)
	btn_row.add_child(focus_btn)

	if kind == "evacuate":
		evacuate_btn = UiKit.make_button("确认撤离区内单位", 12)
		evacuate_btn.pressed.connect(_trigger_zone_evacuate)
		btn_row.add_child(evacuate_btn)

	var retreat_btn := UiKit.make_button("战术撤退", 12)
	retreat_btn.tooltip_text = "主动结束本场交战并带走存活部队与 80% 结余军费返回安全节点，不等于战役失败。"
	retreat_btn.pressed.connect(_ask_retreat)
	btn_row.add_child(retreat_btn)

	retreat_dialog = ConfirmationDialog.new()
	retreat_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	retreat_dialog.title = "确认战术撤退"
	retreat_dialog.dialog_text = "立即率领当前存活的军团单位撤离（承受 10% 殿后损耗，未花军费 80% 回流大地图）并返回安全节点？\n\n主动撤退不会导致战区战役失败，真实战损与敌军残血均会保留。"
	retreat_dialog.confirmed.connect(func(): finish("evacuated"))
	layer.add_child(retreat_dialog)

	_refresh_hud()

func _process(delta: float) -> void:
	if not is_instance_valid(world) or world.ended or world.paused:
		return
	var eff_delta := minf(delta, 0.05) if (Engine.get_process_frames() <= _setup_frame + 2 and not is_equal_approx(delta, 0.5)) else delta
	_tick_acc += eff_delta
	if _tick_acc < 0.25:
		return
	var step := _tick_acc
	_tick_acc = 0.0
	elapsed += step
	_tick_emp_restore()
	_tick_enemy_base_waves(step)
	_tick_field_enemy_ai(step)
	_evaluate_objectives()
	_refresh_hud()
	queue_redraw()

func _tick_emp_restore() -> void:
	if not enemy_emp_active or elapsed < EMP_DURATION:
		return
	enemy_emp_active = false
	for b in world.buildings:
		if is_instance_valid(b) and not b.is_dead() and b.side == "enemy" and b.special.has("warzone_emp_orig_power"):
			b.power = int(b.special["warzone_emp_orig_power"])
			b.special.erase("warzone_emp_orig_power")
	if world.has_method("invalidate_building_membership"):
		world.invalidate_building_membership()
	Events.emit_message("敌方备用供电恢复，前线防塔重新上线！", UiKit.COL_WARN)

## 敌方前线军营（camp）与副大本营（forward_base）的真实建筑增援：只要兵营/车厂存活且未遭 EMP 断电即定时出兵，拆楼立刻断援！
func _tick_enemy_base_waves(step: float) -> void:
	if enemy_base_mode not in ["camp", "forward_base"] or _enemy_waves_spawned >= _enemy_waves_max or enemy_emp_active:
		return
	var prods := _alive_enemy_prod_buildings()
	if prods.is_empty():
		return
	_enemy_wave_acc += step
	var interval := 24.0 if enemy_base_mode == "camp" else 26.0
	if _enemy_wave_acc < interval:
		return
	_enemy_wave_acc = 0.0
	_enemy_waves_spawned += 1

	var enemy_country := str(ctx.get("enemy_country", WorldMap.FACTION_SOVIET))
	var is_sov := enemy_country == WorldMap.FACTION_SOVIET
	var inf := "E2" if is_sov else "E1"
	var hinf := "FLAKT" if is_sov else "GGI"
	var tk := "HTNK" if is_sov else "MTNK"
	var ifv := "HTK" if is_sov else "FV"
	var spawned_cnt := 0

	for pb in prods:
		var ptype := str(pb.special.get("warzone_enemy_prod", ""))
		var wave_ids: Array = [inf, hinf, inf] if ptype == "barracks" else [tk, ifv]
		for wi in wave_ids.size():
			var uid: String = wave_ids[wi]
			var spos := _find_spawn_spot(pb.position, wi + _enemy_waves_spawned * 3, uid)
			var u = world.spawn_unit(uid, "enemy", spos)
			if u != null:
				u.special[Rules.ENEMY_TAG] = true
				u.special["warzone_camp_wave"] = true
				u.order_move(world.player_start(), true)
				spawned_cnt += 1
	if spawned_cnt > 0:
		Events.emit_message("敌方军营/车厂第 %d/%d 波增援出动（+%d 编队）！优先拔除敌方生产建筑可断绝增援！" % [
			_enemy_waves_spawned, _enemy_waves_max, spawned_cnt
		], UiKit.COL_WARN)

func _tick_field_enemy_ai(step: float) -> void:
	if enemy_base_mode == "hq":
		return
	_enemy_ai_acc += step
	if _enemy_ai_acc < 2.0:
		return
	_enemy_ai_acc = 0.0
	var enemies := alive_enemy_units()
	var allies := alive_all_combat_allies()
	if enemies.is_empty() or allies.is_empty():
		return
	if not _enemy_alerted:
		for eu in enemies:
			if eu.attack_target != null or eu.hp < eu.max_hp * 0.99:
				_enemy_alerted = true
				break
			for au in allies:
				if eu.position.distance_squared_to(au.position) <= 780.0 * 780.0:
					_enemy_alerted = true
					break
			if _enemy_alerted:
				break
	if not _enemy_alerted:
		return
	for eu in enemies:
		if eu.has_move_order or (eu.attack_target != null and world.actor_alive(eu.attack_target)):
			continue
		var nearest = null
		var best_d2 := INF
		for au in allies:
			var d2: float = eu.position.distance_squared_to(au.position)
			if d2 < best_d2:
				best_d2 = d2
				nearest = au
		if nearest != null:
			eu.order_move(nearest.position, true)

func _evaluate_objectives() -> void:
	if world.ended:
		return
	var allies := alive_all_combat_allies()
	var enemies := alive_enemy_units()

	if allies.is_empty():
		finish("defeat")
		return

	match kind:
		"assault":
			if enemy_base_mode == "hq" and enemy_has_hq_target:
				var target_b = _tagged_building("enemy_hq")
				if target_b == null or enemies.is_empty():
					finish("victory")
			elif enemy_base_mode == "forward_base":
				var core_alive := _tagged_building("enemy_hq") != null
				var prod_left := _alive_enemy_prod_buildings().size()
				var fort_left := _alive_enemy_defense_buildings().size()
				if (not core_alive and prod_left == 0 and enemies.is_empty()) or (enemies.is_empty() and prod_left == 0 and fort_left == 0):
					finish("victory")
			elif enemy_base_mode == "camp":
				if enemies.is_empty() and _alive_enemy_prod_buildings().is_empty() and _alive_enemy_defense_buildings().is_empty():
					finish("victory")
			else:
				if enemies.is_empty():
					finish("victory")
		"defend_bridge":
			var ally_b = _tagged_building("ally_hq")
			if ally_b == null and bool(ctx.get("has_base", false)):
				finish("defeat")
			elif enemies.is_empty() or elapsed >= DEFEND_SECONDS:
				finish("victory")
		"evacuate":
			var members := alive_member_units()
			var inside := units_in_evacuate_zone(members)
			if inside.size() == members.size() and not inside.is_empty():
				finish("evacuated", inside)

func _trigger_zone_evacuate() -> void:
	if not is_instance_valid(world) or world.ended:
		return
	var inside := units_in_evacuate_zone(alive_member_units())
	if inside.is_empty():
		Events.emit_message("撤离区内暂无军团单位，请先将部队移入绿色光环区域。", UiKit.COL_WARN)
		return
	finish("evacuated", inside)

func _ask_retreat() -> void:
	if is_instance_valid(retreat_dialog) and is_instance_valid(world) and not world.ended:
		retreat_dialog.popup_centered()

func finish(outcome_kind: String, extracted_uids: Array = []) -> void:
	if not is_instance_valid(world) or world.ended:
		return
	world.allied_state.warzone_outcome = outcome_kind
	world.allied_state.warzone_extracted_uids = extracted_uids.duplicate()
	world.end_battle(outcome_kind == "victory", false)

func alive_member_units() -> Array:
	var result: Array = []
	for u in world.units:
		if world.actor_alive(u) and u.side == "ally" and u.special.get(Rules.MEMBER_TAG, false):
			result.append(u)
	return result

func alive_all_combat_allies() -> Array:
	var result: Array = []
	for u in world.units:
		if world.actor_alive(u) and u.side == "ally" and not u.is_harvester:
			result.append(u)
	return result

func alive_enemy_units() -> Array:
	var result: Array = []
	for u in world.units:
		if world.actor_alive(u) and u.side == "enemy" and u.special.get(Rules.ENEMY_TAG, false):
			result.append(u)
	return result

func _alive_enemy_defense_buildings() -> Array:
	var result: Array = []
	for b in world.buildings:
		if is_instance_valid(b) and not b.is_dead() and b.side == "enemy" and bool(b.special.get("warzone_enemy_fort_def", false)):
			result.append(b)
	return result

func _alive_enemy_prod_buildings() -> Array:
	var result: Array = []
	for b in world.buildings:
		if is_instance_valid(b) and not b.is_dead() and b.side == "enemy" and not str(b.special.get("warzone_enemy_prod", "")).is_empty():
			result.append(b)
	return result

func units_in_evacuate_zone(allies: Array) -> Array:
	var uids: Array = []
	if not evacuate_point.is_finite():
		return uids
	for u in allies:
		if u.position.distance_to(evacuate_point) <= EVACUATE_RADIUS:
			uids.append(str(u.special.get(Rules.UID_TAG, "")))
	return uids

func focus_objective() -> void:
	if not is_instance_valid(world):
		return
	match kind:
		"assault":
			var b = _tagged_building("enemy_hq")
			if b != null:
				world.center_on(b.position)
			else:
				var prods := _alive_enemy_prod_buildings()
				if not prods.is_empty():
					world.center_on(prods[0].position)
				else:
					var enemies := alive_enemy_units()
					if not enemies.is_empty():
						world.center_on(enemies[0].position)
					else:
						var forts := _alive_enemy_defense_buildings()
						world.center_on(forts[0].position if not forts.is_empty() else world.enemy_base_center)
		"defend_bridge":
			var b = _tagged_building("ally_hq")
			world.center_on(b.position if b != null else world.player_start())
		"evacuate":
			if evacuate_point.is_finite():
				world.center_on(evacuate_point)

func _refresh_hud() -> void:
	if not is_instance_valid(status_label):
		return
	var members := alive_member_units()
	var total_allies := alive_all_combat_allies().size()
	var enemies := alive_enemy_units()
	var max_slots := int(ctx.get("max_legion_units", WorldMap.MAX_LEGION_UNITS)) * (1 + (ctx.get("support_legion_ids", []) as Array).size())
	var free_slots := maxi(0, max_slots - members.size())
	var sup_status := str(ctx.get("supply_status", "road"))
	var has_base := bool(ctx.get("has_base", false))
	var facs: Array = ctx.get("facilities", [])

	if sup_status == "cut":
		supply_label.text = "补给切断 · 仅现存部队作战（余款仍按 80% 回流）"
	elif has_base:
		var fac_names: Array[String] = []
		for f in facs:
			fac_names.append(WorldMap.facility_name(str(f)))
		supply_label.text = "基地联合作战（%s · 采矿车 %d）· 空槽带兵 %d" % [
			"、".join(fac_names) if not fac_names.is_empty() else "建造厂", int(ctx.get("harvesters", 0)), free_slots
		]
	elif not str(ctx.get("mobile_mcv_id", "")).is_empty():
		supply_label.text = "MCV 随行展开战 · 空槽带兵 %d" % free_slots
	else:
		supply_label.text = "大兵团立体纵深突击 · 空槽带兵 %d" % free_slots

	match kind:
		"assault":
			if enemy_base_mode == "hq" and enemy_has_hq_target:
				status_label.text = "终局总攻：摧毁敌方总司令部大本营或全歼敌军\n我方参战 %d（常备 %d） · 敌军残余 %d" % [total_allies, members.size(), enemies.size()]
			elif enemy_base_mode == "forward_base":
				var prod_left := _alive_enemy_prod_buildings().size()
				var fort_left := _alive_enemy_defense_buildings().size()
				status_label.text = "副大本营攻坚：拔除兵营/车厂(余 %d)与防塔(余 %d)并歼敌\n我方参战 %d · 敌军残余 %d · 增援波次 %d/%d" % [
					prod_left, fort_left, total_allies, enemies.size(), _enemy_waves_spawned, _enemy_waves_max
				]
			elif enemy_base_mode == "camp":
				var prod_left := _alive_enemy_prod_buildings().size()
				var fort_left := _alive_enemy_defense_buildings().size()
				status_label.text = "前线军营突袭：拔除敌军营(余 %d)与防塔(余 %d)并全歼敌军\n我方参战 %d · 敌军残余 %d · 增援波次 %d/%d" % [
					prod_left, fort_left, total_allies, enemies.size(), _enemy_waves_spawned, _enemy_waves_max
				]
			else:
				status_label.text = "野战歼灭：全歼敌军部队（敌方无基地建筑）\n我方参战 %d（常备 %d） · 敌军残余 %d" % [total_allies, members.size(), enemies.size()]
		"defend_bridge":
			var left := maxi(0, ceili(DEFEND_SECONDS - elapsed))
			status_label.text = "守卫阵地：坚持 %d 秒或击溃来袭敌军\n我方参战 %d（常备 %d） · 敌军 %d" % [left, total_allies, members.size(), enemies.size()]
		"evacuate":
			var inside := units_in_evacuate_zone(members)
			status_label.text = "撤离目标：将部队移入绿色撤离区\n撤离区内 %d / %d 常备编队" % [inside.size(), members.size()]
			if is_instance_valid(evacuate_btn):
				evacuate_btn.disabled = inside.is_empty()
				evacuate_btn.text = "确认撤离（%d 编队）" % inside.size()

func minimap_markers() -> Array:
	var markers: Array = []
	if kind == "evacuate" and evacuate_point.is_finite():
		markers.append({"position": evacuate_point, "status": "active", "title": "战术撤离区", "optional": true, "color": Color("#4ef088")})
	elif kind == "defend_bridge":
		var b = _tagged_building("ally_hq")
		if b != null:
			markers.append({"position": b.position, "status": "base", "title": "我方前线指挥所", "color": Color("#67c8ff")})
	return markers

func _draw() -> void:
	if not is_instance_valid(world) or world.ended:
		return
	if kind == "evacuate" and evacuate_point.is_finite():
		draw_circle(evacuate_point, EVACUATE_RADIUS, Color(0.22, 0.90, 0.45, 0.14))
		draw_arc(evacuate_point, EVACUATE_RADIUS, 0.0, TAU, 48, Color("#56f296"), 3.0)
		draw_string(ThemeDB.fallback_font, evacuate_point + Vector2(-46, -EVACUATE_RADIUS - 10), "战术撤离区", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#8effb8"))
	elif kind == "assault":
		var b = _tagged_building("enemy_hq")
		if b != null:
			draw_arc(b.position, 82.0, 0.0, TAU, 36, Color("#ff6868"), 3.0)
		for pb in _alive_enemy_prod_buildings():
			draw_arc(pb.position, 58.0, 0.0, TAU, 28, Color("#fb923c"), 2.5)
	elif kind == "defend_bridge":
		var b = _tagged_building("ally_hq")
		if b != null:
			draw_arc(b.position, 86.0, 0.0, TAU, 36, Color("#67c8ff"), 3.0)

func _primary_building(side: String):
	var fallback = null
	for b in world.buildings:
		if not is_instance_valid(b) or b.is_dead() or b.side != side:
			continue
		if b.building_id in ["GACNST", "NACNST", "YACNST"]:
			return b
		if fallback == null:
			fallback = b
	return fallback

func _tagged_building(tag: String):
	for b in world.buildings:
		if is_instance_valid(b) and not b.is_dead() and str(b.special.get("warzone_target", "")) == tag:
			return b
	return null

## 前线 / 中坚 / 后排三层立体大兵团阵型落点（支持 50~60 单位无重叠整齐列阵！）
func _find_layered_spawn_spot(origin: Vector2, forward_dir: Vector2, line: String, idx_in_line: int) -> Vector2:
	var fwd := forward_dir.normalized() if forward_dir.length_squared() >= 0.01 else Vector2(1.0, 0.0)
	var perp := Vector2(-fwd.y, fwd.x)
	var cols := 8
	var row_i := int(idx_in_line / cols)
	var col_i := idx_in_line % cols
	var lat_idx := (float(col_i) - float(cols - 1) * 0.5)
	var base_depth := 165.0 if line == "front" else (55.0 if line == "mid" else -85.0)
	var row_step := 44.0 if line != "rear" else -44.0
	var depth := base_depth + float(row_i) * row_step
	var lateral := lat_idx * 46.0
	var candidate := origin + fwd * depth + perp * lateral
	candidate.x = clampf(candidate.x, 90.0, world.map_size - 90.0)
	candidate.y = clampf(candidate.y, 90.0, world.map_size - 90.0)
	var reach: Vector2 = world.path_service.nearest_reachable(candidate, origin, false, 48)
	if reach.is_finite():
		return reach
	return _find_spawn_spot(origin, idx_in_line, "")

func _find_spawn_spot(origin: Vector2, idx: int, _uid: String) -> Vector2:
	var angle := float(idx) * 0.72
	var radius := 58.0 + float(idx / 8) * 46.0
	var candidate := origin + Vector2(cos(angle), sin(angle)) * radius
	var reach: Vector2 = world.path_service.nearest_reachable(candidate, origin, false, 40)
	if reach.is_finite():
		return reach
	return origin + Vector2(float(idx % 6) * 28.0, float(idx / 6) * 28.0)

func _nearest_water_rect(near_pos: Vector2) -> Rect2:
	if world == null or not (world.get("water_rects") is Array) or (world.water_rects as Array).is_empty():
		return Rect2()
	var best: Rect2 = world.water_rects[0]
	var best_d := near_pos.distance_squared_to(best.get_center())
	for r_raw in world.water_rects:
		if r_raw is Rect2:
			var r: Rect2 = r_raw
			var d := near_pos.distance_squared_to(r.get_center())
			if d < best_d:
				best_d = d
				best = r
	return best

func _find_naval_building_spot(hq_pos: Vector2) -> Vector2:
	var wr := _nearest_water_rect(hq_pos)
	if wr.size.x > 40.0 and wr.size.y > 40.0:
		var pad := 56.0
		var x := clampf(hq_pos.x, wr.position.x + pad, maxf(wr.position.x + pad, wr.end.x - pad))
		var y := clampf(hq_pos.y, wr.position.y + pad, maxf(wr.position.y + pad, wr.end.y - pad))
		return Vector2(x, y)
	return Vector2(clampf(hq_pos.x + 260.0, 120.0, world.map_size - 120.0), clampf(hq_pos.y + 80.0, 120.0, world.map_size - 120.0))

func _find_naval_spawn_spot(origin: Vector2, idx: int) -> Vector2:
	var wr := _nearest_water_rect(origin)
	if wr.size.x > 40.0 and wr.size.y > 40.0:
		var pad := 48.0
		var cx := clampf(origin.x, wr.position.x + pad, maxf(wr.position.x + pad, wr.end.x - pad))
		var cy := clampf(origin.y, wr.position.y + pad, maxf(wr.position.y + pad, wr.end.y - pad))
		var row_i := int(idx / 4)
		var col_i := idx % 4
		var cand := Vector2(
			clampf(cx + (float(col_i) - 1.5) * 52.0, wr.position.x + pad, maxf(wr.position.x + pad, wr.end.x - pad)),
			clampf(cy + (float(row_i) - 1.0) * 56.0, wr.position.y + pad, maxf(wr.position.y + pad, wr.end.y - pad))
		)
		return cand
	return _find_spawn_spot(origin, idx, "")
