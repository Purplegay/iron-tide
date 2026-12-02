extends Node
## 《铁潮：无缝大世界》V7 1v1 / 多人真实红警战区运行时桥接
## 职责：
## - 1:1 无损还原战区历史建筑/单位快照，启用原版纯黑幕（fog_of_war=true）
## - 真实落地场外付费空降的 MCV 基地车（AMCV / SMCV）
## - 真实落位大世界敌军 AI 跨区进攻纵队（按来袭方向进场强攻！）与轨道轰炸削弱效果
## - 支持滚轮拉远 1 格 / 按 M / 顶栏按钮 100% 无损采集快照并回传 4×3 大格子坐标

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")
const WorldState = preload("res://scripts/warzone/grand_world_state.gd")
const NativeMaps = preload("res://scripts/world/native_maps.gd")
const BuildRangePreview = preload("res://scripts/world/build_range_preview.gd")
const MAX_RELAY_QUEUE_PER_LINE := 10
const REMOTE_BUILD_REACH_CELLS := 7.5

static var active_payload: Dictionary = {}
static var exit_callback: Callable = Callable()

var world
var sector_id: String = ""
var _initial_ally_b: int = 0
var _initial_ally_u: int = 0
var _initial_enemy_total: int = 0
var _exiting: bool = false
var _suspended: bool = false
var _saved_battle_speed: float = -1.0
var _saved_skirmish_config: Dictionary = {}
var _saved_combat_context: Dictionary = {}
var _liberated_notified: bool = false
var _defeated_notified: bool = false
var _was_liberated_on_entry: bool = false
var _enter_wheel_guard_until_ms: int = 0
var _last_zoom_above_edge_ms: int = 0
var _overlay_layer: CanvasLayer = null
var _outcome_overlay: Control = null
var _status_label: Label = null
var _mode_label: Label = null
var _locate_enemy_btn: Button = null
var _locate_enemy_idx: int = 0
var _last_hostile_ui: int = -1
var _zoom_hint_label: Label = null
var _hud_dock: VBoxContainer = null
var _hud_panel: PanelContainer = null
var _relay_bar: PanelContainer = null
var _relay_row: HFlowContainer = null
var _relay_buttons: Dictionary = {}
var _relay_queues: Dictionary = {"infantry": [], "vehicle": []}
var _relay_ui_accum: float = 0.0
var _last_building_count_ui: int = -1
var _relay_collapsed: bool = false
var _hud_layout_signals_wired: bool = false
var _last_funds_ui: int = -1
var _cameo_cache: Dictionary = {}
var _country: String = WorldGrid.FACTION_ALLIED
var _coverage: Dictionary = {}
var _recruit_catalog: Array = []
var _buff_mods: Dictionary = {}
var _buff_sig: String = ""
var _spawn_anchor: Vector2 = Vector2.ZERO
var _custom_spawn_pos: Vector2 = Vector2.ZERO
var _picking_spawn_pos: bool = false
var _spawn_point_btn: Button = null
var _spawn_beacon: Node2D = null
var _spawned_airdrop_mcvs: int = 0
var _spawned_raid_enemies: int = 0
var _injected_raid_ids: Dictionary = {}
var _suspended_process_modes: Dictionary = {}
var _suspended_canvas_visible: Dictionary = {}

static func is_active() -> bool:
	return not active_payload.is_empty()

static func clear_active() -> void:
	active_payload = {}
	exit_callback = Callable()

## 为指定战区配置完整 1v1 或多人 BattleRequest（支持原版纯黑幕 fog_of_war=true）
static func prepare_battle_request(st: Dictionary, p_sector_id: String, on_exit: Callable) -> bool:
	var sdef := WorldGrid.sector(p_sector_id)
	if sdef.is_empty():
		return false
	var sec: Dictionary = st.get("sectors", {}).get(p_sector_id, {})
	var country := str(st.get("country", WorldGrid.FACTION_ALLIED))
	var enemy := str(st.get("enemy_country", WorldGrid.FACTION_SOVIET))
	var houses := WorldGrid.build_houses_for_sector(p_sector_id, country, enemy)
	var army_units: Array = []
	for a: Dictionary in WorldState.armies_in_sector(st, p_sector_id):
		army_units.append_array(a.get("units", []))
	var engaging_raids := WorldState.enemy_armies_engaging_sector(st, p_sector_id)

	BattleRequest.skirmish = true
	BattleRequest.mission_id = "skirmish"
	BattleRequest.rules_mode = MatchRules.EXTENDED
	BattleRequest.combat_context = {}
	BattleRequest.skirmish_config = {
		"map_layout": str(sdef.map_id),
		"country": country,
		"enemy_country": enemy,
		"difficulty": clampi(int(sdef.get("difficulty", 1)), 0, 2),
		"start_funds": maxi(1000, int(st.get("funds", 2400))),
		"fog_of_war": true,
		"superweapons": true,
		"houses": houses
	}
	BattleRequest.refresh_houses()

	var cov := WorldState.sector_production_coverage(st, p_sector_id)
	var rcat := WorldState.recruit_catalog_for_sector(st, p_sector_id, int(st.get("funds", 2400)))
	var bmods := WorldState.buff_mods(st)
	var extra_entry_funds := 0
	if not bool(sec.get("liberated", false)) and int(bmods.get("entry_funds_bonus", 0)) > 0:
		var paid_map: Dictionary = st.get("forward_budget_paid", {})
		if not paid_map.has(p_sector_id):
			paid_map[p_sector_id] = true
			st["forward_budget_paid"] = paid_map
			extra_entry_funds = int(bmods.get("entry_funds_bonus", 0))
			st["funds"] = int(st.get("funds", 2400)) + extra_entry_funds
	active_payload = {
		"sector_id": p_sector_id,
		"sector_def": sdef.duplicate(true),
		"sector_state": sec.duplicate(true),
		"country": country,
		"enemy_country": enemy,
		"funds": int(st.get("funds", 2400)),
		"army_units": army_units.duplicate(true),
		"pending_airdrop_mcvs": int(sec.get("pending_airdrop_mcvs", 0)),
		"pending_injected_units": (sec.get("pending_injected_units", []) as Array).duplicate(true),
		"orbital_weakened": bool(sec.get("orbital_weakened", false)),
		"engaging_enemy_armies": engaging_raids.duplicate(true),
		"coverage": cov.duplicate(true),
		"recruit_catalog": rcat.duplicate(true),
		"buff_mods": bmods.duplicate(true),
		"extra_entry_funds": extra_entry_funds,
		"armory_effects": WorldState.armory_effects()
	}
	exit_callback = on_exit
	return true

func setup(battle) -> bool:
	if not is_active():
		return false
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = battle
	world.grand_sector_mode = true
	sector_id = str(active_payload.get("sector_id", ""))
	_saved_skirmish_config = BattleRequest.skirmish_config.duplicate(true)
	if BattleRequest.combat_context.is_empty():
		BattleRequest.freeze_combat_context()
	_saved_combat_context = BattleRequest.combat_context.duplicate(true)
	_enter_wheel_guard_until_ms = 0 if DisplayServer.get_name() == "headless" else (Time.get_ticks_msec() + 450)
	var sec: Dictionary = active_payload.get("sector_state", {})
	var has_snap := bool(sec.get("has_snapshot", false))
	var is_lib := bool(sec.get("liberated", false))
	_was_liberated_on_entry = is_lib
	var country := str(active_payload.get("country", WorldGrid.FACTION_ALLIED))
	var enemy_country := str(active_payload.get("enemy_country", WorldGrid.FACTION_SOVIET))
	var army_units: Array = active_payload.get("army_units", [])
	var pending_mcvs := int(active_payload.get("pending_airdrop_mcvs", 0))
	var orbital_weakened := bool(active_payload.get("orbital_weakened", false))
	var engaging_raids: Array = active_payload.get("engaging_enemy_armies", [])
	_country = country
	_coverage = (active_payload.get("coverage", {}) as Dictionary).duplicate(true)
	_recruit_catalog = (active_payload.get("recruit_catalog", []) as Array).duplicate(true)
	_set_buff_mods(active_payload.get("buff_mods", {}))

	# 1) 同步大世界真实全局军费
	world.funds = float(active_payload.get("funds", 2400))

	# 2) 如果该战区已有历史无损快照，1:1 精确还原上次建造的所有己方建筑与单位（绝不再白送免费 MCV！）
	var ally_origin := _primary_origin("ally")
	var saved_anchor = sec.get("spawn_anchor", Vector2.ZERO)
	if saved_anchor is Vector2 and (saved_anchor as Vector2).length_squared() > 1.0:
		_spawn_anchor = _clamp_world_pos(saved_anchor as Vector2)
	else:
		_spawn_anchor = ally_origin
	var saved_custom = sec.get("relay_spawn_pos", Vector2.ZERO)
	if saved_custom is Vector2 and (saved_custom as Vector2).length_squared() > 1.0:
		_custom_spawn_pos = _clamp_world_pos(saved_custom as Vector2)
	else:
		_custom_spawn_pos = Vector2.ZERO
	var is_home := sector_id == WorldGrid.home_sector_id()
	if has_snap:
		_clear_side_entities("ally")
		for brow: Dictionary in sec.get("ally_buildings", []):
			var bpos: Vector2 = brow.get("pos", ally_origin)
			var b = _place_exact_or_near(str(brow.get("id", "GACNST")), "ally", bpos)
			if is_instance_valid(b):
				var hr := clampf(float(brow.get("hp", 1.0)), 0.1, 1.0)
				b.hp = maxf(10.0, b.max_hp * hr)
		for urow: Dictionary in sec.get("ally_units", []):
			var upos: Vector2 = urow.get("pos", ally_origin)
			var u = world.spawn_unit(str(urow.get("id", "E1")), "ally", _clamp_world_pos(upos))
			if is_instance_valid(u):
				var rk := clampi(int(urow.get("rank", 0)), 0, 2)
				if rk > 0 and u.has_method("_grant_veteran"):
					u._grant_veteran(rk, false)
				_apply_hero_and_buffs_to_unit(u, urow)
				if not bool(_buff_mods.get("entry_heal_full", false)):
					var hr := clampf(float(urow.get("hp", 1.0)), 0.15, 1.0)
					u.hp = maxf(5.0, u.max_hp * hr)
		# 暗雷修复：冷读/淘汰重载历史快照时，同样同步落地待注入的增援部队，确保与热驻留 100% 一致！
		var cold_anchor := relay_spawn_origin()
		var pending_inj_cold: Array = active_payload.get("pending_injected_units", [])
		for idx_c in pending_inj_cold.size():
			var urow_c: Dictionary = pending_inj_cold[idx_c]
			var ang_c := float(idx_c) * 0.58
			var rad_c := 72.0 + float(idx_c / 8) * 48.0
			var pos_c := _find_land_pos(cold_anchor + Vector2(cos(ang_c), sin(ang_c)) * rad_c)
			var uc = world.spawn_unit(str(urow_c.get("id", "MTNK")), "ally", pos_c)
			if is_instance_valid(uc):
				var rk_c := clampi(int(urow_c.get("rank", 0)), 0, 2)
				if rk_c > 0 and uc.has_method("_grant_veteran"):
					uc._grant_veteran(rk_c, false)
				_apply_hero_and_buffs_to_unit(uc, urow_c)
	else:
		# 首次进入：
		# - 仅开局总指挥部（霜港）保留标准遭遇战初始建造厂、基础建筑与采矿车（清理多余默认战斗单位）
		# - 所有其他新战区彻底清空遭遇战默认白送基地与采矿车，严格只落地大世界调入部队与付费空降 MCV！
		if is_home:
			var harv_ids := ["CMIN", "HARV", "SMIN"]
			for u0 in world.units.duplicate():
				if is_instance_valid(u0) and str(u0.side) == "ally" and not (str(u0.unit_id) in harv_ids):
					world.units.erase(u0)
					u0.queue_free()
		else:
			_clear_side_entities("ally")
		var spawn_roster: Array = army_units
		if spawn_roster.is_empty():
			spawn_roster = active_payload.get("pending_injected_units", [])
		var spawned_from_army := 0
		for urow: Dictionary in spawn_roster:
			var ang := float(spawned_from_army) * 0.52
			var rad := (135.0 if is_home else 52.0) + float(spawned_from_army / 8) * 54.0
			var offset := Vector2(cos(ang), sin(ang)) * rad
			var pos := _find_land_pos(_spawn_anchor + offset)
			var u = world.spawn_unit(str(urow.get("id", "MTNK")), "ally", pos)
			if is_instance_valid(u):
				var rk := clampi(int(urow.get("rank", 0)), 0, 2)
				if rk > 0 and u.has_method("_grant_veteran"):
					u._grant_veteran(rk, false)
				_apply_hero_and_buffs_to_unit(u, urow)
			spawned_from_army += 1

	# 2.5) 场外付费空降的机动基地车（MCV）真实落地在固定出生点前方安全空地！
	_spawned_airdrop_mcvs = 0
	if pending_mcvs > 0:
		var mcv_uid := "SMCV" if country == WorldGrid.FACTION_SOVIET else "AMCV"
		var anchor := relay_spawn_origin()
		for k in pending_mcvs:
			var drop_pos := _find_land_pos(anchor + Vector2(125.0 + float(k) * 72.0, 88.0 - float(k) * 32.0))
			var mcv = world.spawn_unit(mcv_uid, "ally", drop_pos)
			if is_instance_valid(mcv):
				_spawned_airdrop_mcvs += 1

	# 3) 处理敌方状态：已解放战区清空原驻军；若有跨区杀入的敌方 AI 进攻纵队，按来袭方向真实刷出攻城！
	if is_lib:
		_clear_all_hostile_entities_and_ai()
		_liberated_notified = engaging_raids.is_empty()
	elif has_snap:
		var saved_eb: Array = sec.get("enemy_buildings", [])
		var saved_eu: Array = sec.get("enemy_units", [])
		if not saved_eb.is_empty() or not saved_eu.is_empty():
			_clear_all_hostile_entities_only()
			for eb: Dictionary in saved_eb:
				var side_e := str(eb.get("side", "enemy"))
				var b = _place_exact_or_near(str(eb.get("id", "NACNST")), side_e, eb.get("pos", Vector2(world.map_size * 0.7, world.map_size * 0.3)))
				if is_instance_valid(b):
					b.hp = maxf(10.0, b.max_hp * clampf(float(eb.get("hp", 1.0)), 0.1, 1.0))
			for eu: Dictionary in saved_eu:
				var side_u := str(eu.get("side", "enemy"))
				var u = world.spawn_unit(str(eu.get("id", "HTNK")), side_u, _clamp_world_pos(eu.get("pos", Vector2(world.map_size * 0.7, world.map_size * 0.3))))
				if is_instance_valid(u):
					u.hp = maxf(5.0, u.max_hp * clampf(float(eu.get("hp", 1.0)), 0.15, 1.0))

	# 3.5) 刷出大世界敌军 AI 跨区杀入本战区的装甲突击纵队！
	_spawned_raid_enemies = 0
	if not engaging_raids.is_empty():
		var e_tk := "HTNK" if enemy_country == WorldGrid.FACTION_SOVIET else "MTNK"
		var e_inf := "E2" if enemy_country == WorldGrid.FACTION_SOVIET else "E1"
		var e_aa := "HTK" if enemy_country == WorldGrid.FACTION_SOVIET else "FV"
		var target_base := _primary_origin("ally")
		for raid: Dictionary in engaging_raids:
			_injected_raid_ids[str(raid.get("id", ""))] = true
			var from_sid := str(raid.get("from_sector", ""))
			var entry := _raid_entry_point(from_sid)
			var strength := clampi(int(raid.get("strength", 6)), 4, 14)
			var tk_cnt := maxi(2, int(round(float(strength) * 0.55)))
			var aa_cnt := maxi(1, int(round(float(strength) * 0.20)))
			var inf_cnt := maxi(1, strength - tk_cnt - aa_cnt)
			var roster: Array[String] = []
			for _i in tk_cnt: roster.append(e_tk)
			for _i in aa_cnt: roster.append(e_aa)
			for _i in inf_cnt: roster.append(e_inf)
			for idx in roster.size():
				var ang := float(idx) * 0.65
				var rad := 46.0 + float(idx / 5) * 44.0
				var sp_pos := _find_land_pos(entry + Vector2(cos(ang), sin(ang)) * rad)
				var eu = world.spawn_unit(roster[idx], "enemy", sp_pos)
				if is_instance_valid(eu):
					_spawned_raid_enemies += 1
					if eu.has_method("order_attack_move"):
						eu.order_attack_move(target_base)
					elif eu.has_method("move_to"):
						eu.move_to(target_base)
		_liberated_notified = false

	# 3.6) 若大世界已对该战区发射「轨道轰炸」或「闪电风暴/战术核弹」，或持有传说 Buff 牌「焦土先手轰击」，重创全场敌方建筑与守军！
	var strike_ratio := float(sec.get("superweapon_hp_ratio", 0.55 if orbital_weakened else 1.0))
	var pre_barrage := float(_buff_mods.get("pre_strike_ratio", 1.0)) if (not is_lib and not has_snap) else 1.0
	if orbital_weakened or strike_ratio < 0.99 or pre_barrage < 0.99:
		var mult := clampf(strike_ratio * pre_barrage, 0.25, 0.85)
		for b in world.buildings:
			if is_instance_valid(b) and b.hp > 0.0 and _is_hostile_side(str(b.side)):
				b.hp = maxf(10.0, float(b.hp) * mult)
		for u in world.units:
			if is_instance_valid(u) and u.hp > 0.0 and _is_hostile_side(str(u.side)):
				u.hp = maxf(5.0, float(u.hp) * mult)
	_apply_buffs_to_all_ally_units()

	if world.has_method("invalidate_building_membership"):
		world.invalidate_building_membership()
	if world.has_method("rebuild_path_grid"):
		world.rebuild_path_grid()

	_initial_ally_b = _count_side_buildings("ally")
	_initial_ally_u = _count_side_units("ally")
	_initial_enemy_total = _count_hostile_total()

	# 在所有建筑/单位/固定锚点落地后再同步全局科技共享、远程建造前置与初始地建造空间
	_apply_shared_tech_to_world()

	# 若该战区无我方建筑（如前线分流/调兵进攻战区），自动把镜头对准我方先头部队或固定登陆点
	if _initial_ally_b == 0 and world.has_method("center_on"):
		world.center_on(_initial_ally_focus_pos())

	_install_spawn_beacon()

	# 刷新一次战争黑幕，使已还原基地/部队/空降 MCV 立即点亮周边视野
	if world.fog != null and world.fog.has_method("rebuild"):
		world.fog.rebuild()

	return true

func _raid_entry_point(from_sid: String) -> Vector2:
	var a := WorldGrid.sector(sector_id)
	var b := WorldGrid.sector(from_sid)
	var ms := float(world.map_size) if is_instance_valid(world) else 2400.0
	if a.is_empty() or b.is_empty():
		return Vector2(ms * 0.82, ms * 0.22)
	var dx := int(b.col) - int(a.col)
	var dy := int(b.row) - int(a.row)
	if dx > 0: return Vector2(ms * 0.86, ms * 0.48)
	if dx < 0: return Vector2(ms * 0.14, ms * 0.48)
	if dy < 0: return Vector2(ms * 0.52, ms * 0.14)
	if dy > 0: return Vector2(ms * 0.52, ms * 0.86)
	return Vector2(ms * 0.80, ms * 0.25)

func _hud_accent() -> Color:
	return Ra3Skin.RED if _country == WorldGrid.FACTION_SOVIET else Ra3Skin.CYAN

func _make_ra3_tile(accent: Color, state: String, pad_x: int = 8, pad_y: int = 3) -> StyleBoxTexture:
	var sb: StyleBoxTexture = Ra3Skin.tile(accent, state).duplicate()
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb

func _style_hud_button(btn: Button, accent: Color, height: int = 26, pad_x: int = 8) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0, height)
	btn.add_theme_stylebox_override("normal", _make_ra3_tile(accent, "normal", pad_x, 3))
	btn.add_theme_stylebox_override("hover", _make_ra3_tile(accent, "hover", pad_x, 3))
	btn.add_theme_stylebox_override("pressed", _make_ra3_tile(accent, "pressed", pad_x, 3))
	btn.add_theme_stylebox_override("disabled", _make_ra3_tile(accent, "disabled", pad_x, 3))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	Ra3Skin.apply_font(btn)
	btn.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	btn.add_theme_constant_override("shadow_offset_x", 1)
	btn.add_theme_constant_override("shadow_offset_y", 1)

func _style_hud_label(lbl: Label) -> void:
	Ra3Skin.apply_font(lbl)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)

func _make_vsep(accent: Color) -> ColorRect:
	var sep := ColorRect.new()
	sep.color = Color(accent.r, accent.g, accent.b, 0.30)
	sep.custom_minimum_size = Vector2(1, 16)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep

func _refresh_status_header() -> void:
	var sdef: Dictionary = WorldGrid.sector(sector_id)
	if sdef.is_empty():
		sdef = active_payload.get("sector_def", {})
	var extra_note := ""
	if _spawned_airdrop_mcvs > 0:
		extra_note += " · 空降MCV×%d" % _spawned_airdrop_mcvs
	if _spawned_raid_enemies > 0:
		extra_note += " · 敌军突袭×%d" % _spawned_raid_enemies
	if is_instance_valid(_status_label):
		_status_label.text = "%s%s" % [str(sdef.get("name", sector_id)), extra_note]
		_status_label.add_theme_color_override("font_color", Color("#fca5a5") if _spawned_raid_enemies > 0 else Ra3Skin.GOLD)
	if is_instance_valid(_mode_label):
		_mode_label.text = "[%s]" % WorldGrid.mode_badge(str(sdef.get("mode", "1v1")))
		_mode_label.visible = true

func _wire_hud_layout_signals() -> void:
	if _hud_layout_signals_wired:
		return
	_hud_layout_signals_wired = true
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_hud_bars):
		vp.size_changed.connect(_layout_hud_bars)
	if is_instance_valid(world) and is_instance_valid(world.hud):
		var tb: Control = world.hud._topbar as Control
		if is_instance_valid(tb):
			if not tb.visibility_changed.is_connected(_layout_hud_bars):
				tb.visibility_changed.connect(_layout_hud_bars)
			if not tb.resized.is_connected(_layout_hud_bars):
				tb.resized.connect(_layout_hud_bars)

func _layout_hud_bars() -> void:
	if not is_instance_valid(_hud_dock) or not is_inside_tree():
		return
	var vp := get_viewport()
	if vp == null:
		return
	var view_size := vp.get_visible_rect().size
	var top_y := 6.0
	var sidebar_w := 272.0
	if is_instance_valid(world) and is_instance_valid(world.hud):
		sidebar_w = float(world.hud.SIDEBAR_WIDTH)
		var tb: Control = world.hud._topbar as Control
		if is_instance_valid(tb) and tb.is_visible_in_tree():
			var tb_end: float = float(tb.get_global_rect().end.y)
			if tb_end > 10.0:
				top_y = tb_end + 6.0
			else:
				top_y = 56.0
	var safe_right := maxf(440.0, view_size.x - sidebar_w - 12.0)
	var safe_left := 144.0 if (safe_right - 144.0 >= 520.0) else 96.0
	var avail_w := maxf(300.0, safe_right - safe_left)

	_hud_dock.offset_left = safe_left
	_hud_dock.offset_right = safe_right
	_hud_dock.offset_top = top_y
	_hud_dock.offset_bottom = top_y

	if is_instance_valid(_relay_bar) and is_instance_valid(_relay_row) and _relay_bar.visible:
		var h_sep := float(_relay_row.get_theme_constant("h_separation"))
		var natural_w := 0.0
		var vis_cnt := 0
		for ch in _relay_row.get_children():
			if ch is Control and not ch.is_queued_for_deletion() and ch.visible:
				if vis_cnt > 0:
					natural_w += h_sep
				natural_w += (ch as Control).get_combined_minimum_size().x
				vis_cnt += 1
		var max_flow_w := maxf(200.0, avail_w - 20.0)
		_relay_row.custom_minimum_size.x = minf(ceilf(natural_w) + 2.0, max_flow_w)
		_relay_bar.reset_size()

	if is_instance_valid(_hud_panel):
		_hud_panel.reset_size()

	if is_instance_valid(world) and is_instance_valid(world.hud) and world.hud.has_method("set_extra_top_clearance"):
		var dock_h := 0.0
		if is_instance_valid(_hud_panel) and _hud_panel.visible:
			dock_h += maxf(_hud_panel.size.y, _hud_panel.get_combined_minimum_size().y)
		if is_instance_valid(_relay_bar) and _relay_bar.visible:
			dock_h += 4.0 + maxf(_relay_bar.size.y, _relay_bar.get_combined_minimum_size().y)
		world.hud.set_extra_top_clearance(dock_h + 6.0 if dock_h > 0.0 else 0.0)

func install_hud(layer: CanvasLayer) -> void:
	_overlay_layer = layer
	var accent := _hud_accent()

	var dock := VBoxContainer.new()
	dock.name = "GrandSectorHudDock"
	dock.process_mode = Node.PROCESS_MODE_ALWAYS
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_theme_constant_override("separation", 4)
	dock.set_anchors_preset(Control.PRESET_TOP_LEFT)
	layer.add_child(dock)
	_hud_dock = dock

	# 主战区顶栏：紧凑 RA3 铬合金条，严格自适应内容宽度，自动避让标准顶栏与战术地图
	var panel := PanelContainer.new()
	panel.name = "GrandSectorTopBar"
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var top_sb: StyleBoxTexture = Ra3Skin.plate_from(Color(0.055, 0.078, 0.110, 0.96), accent, 3, 5, true, false).duplicate()
	top_sb.texture_margin_top = 16.0
	top_sb.texture_margin_bottom = 16.0
	top_sb.content_margin_left = 10.0
	top_sb.content_margin_right = 10.0
	top_sb.content_margin_top = 4.0
	top_sb.content_margin_bottom = 4.0
	panel.add_theme_stylebox_override("panel", top_sb)
	dock.add_child(panel)
	_hud_panel = panel

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)

	var title_box := HBoxContainer.new()
	title_box.add_theme_constant_override("separation", 5)
	row.add_child(title_box)

	_status_label = UiKit.make_label("", 13, Ra3Skin.GOLD)
	_style_hud_label(_status_label)
	title_box.add_child(_status_label)

	_mode_label = UiKit.make_label("", 11, Color("#7dd3fc"))
	_style_hud_label(_mode_label)
	title_box.add_child(_mode_label)
	_refresh_status_header()

	row.add_child(_make_vsep(accent))

	var locate_btn := UiKit.make_button("残敌", 11)
	locate_btn.name = "GrandSectorLocateEnemyBtn"
	_style_hud_button(locate_btn, Ra3Skin.RED, 26, 8)
	locate_btn.add_theme_color_override("font_color", Color("#fca5a5"))
	locate_btn.add_theme_color_override("font_hover_color", Color("#ffe4e6"))
	locate_btn.tooltip_text = "轮询定位场上残余敌方目标（战场与小地图同步标出战役同款红色菱形标记点）"
	locate_btn.pressed.connect(focus_next_enemy)
	row.add_child(locate_btn)
	_locate_enemy_btn = locate_btn
	_refresh_locate_enemy_btn()

	var back_btn := UiKit.make_button("退回大世界 (M)", 11)
	back_btn.name = "GrandSectorBackBtn"
	_style_hud_button(back_btn, Ra3Skin.GREEN, 26, 10)
	back_btn.add_theme_color_override("font_color", Color("#4ade80"))
	back_btn.add_theme_color_override("font_hover_color", Color("#dcfce7"))
	back_btn.tooltip_text = "100% 无损保存当前战区所有建筑与部队并返回 108 战区回合制大世界（也可直接滚轮拉远退回）"
	back_btn.pressed.connect(request_exit_to_world)
	row.add_child(back_btn)

	row.add_child(_make_vsep(accent))

	_zoom_hint_label = UiKit.make_label("滚轮拉远退回", 11, Color("#8fb8d8"))
	_style_hud_label(_zoom_hint_label)
	row.add_child(_zoom_hint_label)

	# 顶栏正下方：覆盖范围共享「后方范围直造」增援条（下沉金属暗槽，自适应宽度并在窄屏自动折行）
	var relay := PanelContainer.new()
	relay.name = "GrandSectorRelayBar"
	relay.process_mode = Node.PROCESS_MODE_ALWAYS
	relay.mouse_filter = Control.MOUSE_FILTER_STOP
	relay.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var relay_sb: StyleBoxTexture = Ra3Skin.inset_from(Color(0.042, 0.062, 0.090, 0.94), accent, 3, 4).duplicate()
	relay_sb.content_margin_left = 8.0
	relay_sb.content_margin_right = 8.0
	relay_sb.content_margin_top = 4.0
	relay_sb.content_margin_bottom = 4.0
	relay.add_theme_stylebox_override("panel", relay_sb)
	dock.add_child(relay)
	_relay_bar = relay

	_relay_row = HFlowContainer.new()
	_relay_row.add_theme_constant_override("h_separation", 5)
	_relay_row.add_theme_constant_override("v_separation", 4)
	relay.add_child(_relay_row)

	if is_instance_valid(world) and is_instance_valid(world.hud) and world.hud.has_method("register_overlay_panel"):
		world.hud.register_overlay_panel(_hud_panel)
		world.hud.register_overlay_panel(_relay_bar)
	_wire_hud_layout_signals()
	_rebuild_relay_bar()
	_layout_hud_bars.call_deferred()

func _suspend_tree_nodes(root: Node, capture_state: bool) -> void:
	if root == null:
		return
	for ch in root.get_children():
		var cid := ch.get_instance_id()
		if ch is CanvasLayer:
			var cl := ch as CanvasLayer
			if capture_state and cl.visible:
				_suspended_canvas_visible[cid] = true
			cl.visible = false
		if ch.process_mode != Node.PROCESS_MODE_INHERIT and ch.process_mode != Node.PROCESS_MODE_DISABLED:
			if capture_state and not _suspended_process_modes.has(cid):
				_suspended_process_modes[cid] = ch.process_mode
			ch.process_mode = Node.PROCESS_MODE_DISABLED
		_suspend_tree_nodes(ch, capture_state)

func _resume_tree_nodes(root: Node) -> void:
	if root == null:
		return
	for ch in root.get_children():
		var cid := ch.get_instance_id()
		if _suspended_process_modes.has(cid):
			ch.process_mode = int(_suspended_process_modes[cid])
		if ch is CanvasLayer and _suspended_canvas_visible.has(cid):
			(ch as CanvasLayer).visible = true
		_resume_tree_nodes(ch)

func is_suspended() -> bool:
	return _suspended

## 热驻留挂起：退回大世界时彻底冻结当前真实战区（含所有 PROCESS_MODE_ALWAYS 节点与自定义光标）并隐藏其 CanvasLayer，不销毁不重载！
func hot_suspend(battle_screen: Node, from_prewarm: bool = false) -> void:
	var first_suspend := not _suspended
	if not from_prewarm and first_suspend:
		if DisplayPreferences.battle_speeds.has(GM.fast_forward):
			_saved_battle_speed = GM.fast_forward
		else:
			_saved_battle_speed = DisplayPreferences.battle_speeds[0]
	_suspended = true
	_exiting = false
	cancel_pick_spawn_pos(true)
	_refund_and_clear_relay_queues()
	_dismiss_outcome_modal()
	if is_instance_valid(world):
		world.paused = false
		if world.has_method("cancel_pointer_gestures"):
			world.cancel_pointer_gestures()
		if is_instance_valid(world.camera):
			world.camera.enabled = false
		if "command_cursor" in world and is_instance_valid(world.command_cursor) and world.command_cursor.has_method("release_pointer"):
			world.command_cursor.release_pointer()
	if is_instance_valid(battle_screen):
		if "frame_pacing" in battle_screen and is_instance_valid(battle_screen.frame_pacing):
			battle_screen.frame_pacing.suspend()
		battle_screen.visible = false
		if first_suspend:
			_suspended_process_modes.clear()
			_suspended_canvas_visible.clear()
		_suspend_tree_nodes(battle_screen, first_suspend)
		battle_screen.process_mode = Node.PROCESS_MODE_DISABLED
	process_mode = Node.PROCESS_MODE_DISABLED

## 派遣离开本战区时立即从热驻留战场中真实撤离对应单位（绝不允许派走后仍在本地能动！）
func apply_pending_departures(st: Dictionary) -> int:
	if not is_instance_valid(world) or st.is_empty():
		return 0
	var sec: Dictionary = st.get("sectors", {}).get(sector_id, {})
	if sec.is_empty():
		return 0
	var dep: Array = sec.get("pending_departed_units", [])
	if dep.is_empty():
		return 0
	var removed := 0
	var harv_ids := ["CMIN", "HARV", "SMIN"]
	for raw_uid in dep:
		var uid := str(raw_uid)
		if uid.is_empty() or uid in harv_ids:
			continue
		var victim = null
		for u in world.units:
			if is_instance_valid(u) and u.hp > 0.0 and str(u.side) == "ally" and str(u.unit_id) == uid:
				victim = u
				break
		if victim != null:
			world.units.erase(victim)
			if "selected_units" in world and world.selected_units is Array:
				world.selected_units.erase(victim)
			victim.queue_free()
			removed += 1
	sec["pending_departed_units"] = []
	if removed > 0 and world.fog != null and world.fog.has_method("rebuild"):
		world.fog.rebuild()
	return removed

## 热驻留瞬时恢复：零重加载、零重新建造，原封不动秒回原地图，并恢复专属 BattleRequest 势力表 + 同步撤离/增援/空降/突袭！
func hot_resume(battle_screen: Node, st: Dictionary, on_exit: Callable) -> void:
	exit_callback = on_exit
	_suspended = false
	_exiting = false
	_defeated_notified = false
	_dismiss_outcome_modal()
	_enter_wheel_guard_until_ms = 0 if DisplayServer.get_name() == "headless" else (Time.get_ticks_msec() + 450)
	_last_zoom_above_edge_ms = Time.get_ticks_msec()

	# 0) 关键修复：多战区热驻留并存时，第一时间恢复本战区专属的 BattleRequest 1v1/2v2/3方/4方势力表与冻结 combat_context（保留全部单位天赋、技能卡等级、科技与加成！）
	if not _saved_skirmish_config.is_empty():
		BattleRequest.skirmish = true
		BattleRequest.mission_id = "skirmish"
		BattleRequest.rules_mode = MatchRules.EXTENDED
		BattleRequest.skirmish_config = _saved_skirmish_config.duplicate(true)
		BattleRequest.refresh_houses()
		if not _saved_combat_context.is_empty():
			BattleRequest.combat_context = _saved_combat_context.duplicate(true)
		else:
			BattleRequest.freeze_combat_context()
			_saved_combat_context = BattleRequest.combat_context.duplicate(true)

	get_tree().paused = false
	if get_viewport() != null:
		get_viewport().gui_release_focus()
	if is_instance_valid(world):
		world.paused = false
		world._window_focused = true if DisplayServer.get_name() == "headless" else get_window().has_focus()

	if is_instance_valid(battle_screen):
		battle_screen.process_mode = Node.PROCESS_MODE_INHERIT
		battle_screen.visible = true
		_resume_tree_nodes(battle_screen)
		_suspended_process_modes.clear()
		_suspended_canvas_visible.clear()
		if "hud" in battle_screen and is_instance_valid(battle_screen.hud):
			battle_screen.hud.process_mode = Node.PROCESS_MODE_ALWAYS
			battle_screen.hud.visible = true
		if "overlay_layer" in battle_screen and is_instance_valid(battle_screen.overlay_layer):
			battle_screen.overlay_layer.visible = true
		if is_instance_valid(_hud_dock):
			_hud_dock.process_mode = Node.PROCESS_MODE_ALWAYS
		if is_instance_valid(_hud_panel):
			_hud_panel.process_mode = Node.PROCESS_MODE_ALWAYS
		if is_instance_valid(_relay_bar):
			_relay_bar.process_mode = Node.PROCESS_MODE_ALWAYS
		if "frame_pacing" in battle_screen and is_instance_valid(battle_screen.frame_pacing):
			battle_screen.frame_pacing.resume()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var resume_speed: float = _saved_battle_speed if (_saved_battle_speed > 0.0 and DisplayPreferences.battle_speeds.has(_saved_battle_speed)) else DisplayPreferences.battle_speeds[0]
	BattleClock.set_speed(resume_speed)
	if is_instance_valid(battle_screen) and "hud" in battle_screen and is_instance_valid(battle_screen.hud):
		battle_screen.hud.refresh_speed_button()
		if is_instance_valid(battle_screen.hud.pause_btn):
			battle_screen.hud.pause_btn.text = "暂停"
	if not is_instance_valid(world):
		return
	if not world.ended:
		preload("res://scripts/world/battle_music_director.gd").begin(world, true)
	if is_instance_valid(world.camera):
		world.camera.enabled = true
		if world.camera.zoom.x < 0.65:
			world.view_zoom = world.DEFAULT_VIEW_ZOOM
			world.camera.zoom = Iso.cam_zoom(world.view_zoom)

	var sec: Dictionary = st.get("sectors", {}).get(sector_id, {})
	_was_liberated_on_entry = bool(sec.get("liberated", false))
	cancel_pick_spawn_pos(true)
	var saved_custom_r = sec.get("relay_spawn_pos", Vector2.ZERO)
	if saved_custom_r is Vector2 and (saved_custom_r as Vector2).length_squared() > 1.0:
		_custom_spawn_pos = _clamp_world_pos(saved_custom_r as Vector2)
	var country := str(st.get("country", WorldGrid.FACTION_ALLIED))
	var enemy_country := str(st.get("enemy_country", WorldGrid.FACTION_SOVIET))
	world.funds = float(st.get("funds", int(round(world.funds))))

	var dirty_entities := false
	var anchor := relay_spawn_origin()

	# 0.5) 立刻撤离已在大世界被派遣/分流离开本战区的己方作战单位（绝不允许原地残留还能动！）
	if apply_pending_departures(st) > 0:
		dirty_entities = true

	# 1) 增量热落地大世界新空降的 MCV
	var pending_mcvs := int(sec.get("pending_airdrop_mcvs", 0))
	if pending_mcvs > 0:
		var mcv_uid := "SMCV" if country == WorldGrid.FACTION_SOVIET else "AMCV"
		for k in pending_mcvs:
			var drop_pos := _find_land_pos(anchor + Vector2(125.0 + float(k) * 72.0, 88.0 - float(k) * 32.0))
			var mcv = world.spawn_unit(mcv_uid, "ally", drop_pos)
			if is_instance_valid(mcv):
				_spawned_airdrop_mcvs += 1
				dirty_entities = true
		sec["pending_airdrop_mcvs"] = 0

	# 2) 增量热注入大世界刚调入/分流/事件招募进来的己方新部队（含英雄单位！）
	_set_buff_mods(WorldState.buff_mods(st))
	var pending_inj: Array = sec.get("pending_injected_units", [])
	if not pending_inj.is_empty():
		for idx in pending_inj.size():
			var urow: Dictionary = pending_inj[idx]
			var ang := float(idx) * 0.58
			var rad := 145.0 + float(idx / 8) * 52.0
			var pos := _find_land_pos(anchor + Vector2(cos(ang), sin(ang)) * rad)
			var u = world.spawn_unit(str(urow.get("id", "MTNK")), "ally", pos)
			if is_instance_valid(u):
				var rk := clampi(int(urow.get("rank", 0)), 0, 2)
				if rk > 0 and u.has_method("_grant_veteran"):
					u._grant_veteran(rk, false)
				_apply_hero_and_buffs_to_unit(u, urow)
				dirty_entities = true
		sec["pending_injected_units"] = []
	_apply_buffs_to_all_ally_units()

	# 3) 若该战区已解放且无敌军突袭，确保敌方 AI 彻底关闭；若有跨区杀入的敌方突袭纵队，增量热刷出攻城！
	var engaging_raids := WorldState.enemy_armies_engaging_sector(st, sector_id)
	if bool(sec.get("liberated", false)) and engaging_raids.is_empty():
		_clear_all_hostile_entities_and_ai()
		_liberated_notified = true
	if not engaging_raids.is_empty():
		var e_tk := "HTNK" if enemy_country == WorldGrid.FACTION_SOVIET else "MTNK"
		var e_inf := "E2" if enemy_country == WorldGrid.FACTION_SOVIET else "E1"
		var e_aa := "HTK" if enemy_country == WorldGrid.FACTION_SOVIET else "FV"
		for raid: Dictionary in engaging_raids:
			var rid := str(raid.get("id", ""))
			if not rid.is_empty() and _injected_raid_ids.has(rid):
				continue
			_injected_raid_ids[rid] = true
			var entry := _raid_entry_point(str(raid.get("from_sector", "")))
			var strength := clampi(int(raid.get("strength", 6)), 4, 14)
			var tk_cnt := maxi(2, int(round(float(strength) * 0.55)))
			var aa_cnt := maxi(1, int(round(float(strength) * 0.20)))
			var inf_cnt := maxi(1, strength - tk_cnt - aa_cnt)
			var roster: Array[String] = []
			for _i in tk_cnt: roster.append(e_tk)
			for _i in aa_cnt: roster.append(e_aa)
			for _i in inf_cnt: roster.append(e_inf)
			for idx in roster.size():
				var ang := float(idx) * 0.65
				var rad := 46.0 + float(idx / 5) * 44.0
				var sp_pos := _find_land_pos(entry + Vector2(cos(ang), sin(ang)) * rad)
				var eu = world.spawn_unit(roster[idx], "enemy", sp_pos)
				if is_instance_valid(eu):
					_spawned_raid_enemies += 1
					dirty_entities = true
					if eu.has_method("order_attack_move"):
						eu.order_attack_move(anchor)
					elif eu.has_method("move_to"):
						eu.move_to(anchor)
		_liberated_notified = false

	# 4) 若刚在大世界对该区发射了轨道轰炸/闪电风暴/核弹打击，直接削弱场上残余敌方血量
	var hot_ratio := float(sec.get("superweapon_hp_ratio", 0.55 if bool(sec.get("orbital_weakened", false)) else 1.0))
	if bool(sec.get("orbital_weakened", false)) or hot_ratio < 0.99:
		var hmult := clampf(hot_ratio, 0.25, 0.75)
		for b in world.buildings:
			if is_instance_valid(b) and b.hp > 0.0 and _is_hostile_side(str(b.side)):
				b.hp = maxf(10.0, float(b.hp) * hmult)
		for u in world.units:
			if is_instance_valid(u) and u.hp > 0.0 and _is_hostile_side(str(u.side)):
				u.hp = maxf(5.0, float(u.hp) * hmult)
		sec["orbital_weakened"] = false
		sec["superweapon_hp_ratio"] = 1.0

	_initial_ally_b = _count_side_buildings("ally")
	_initial_ally_u = _count_side_units("ally")
	_initial_enemy_total = _count_hostile_total()

	# 5) 同步大世界最新全局科技共享与基地/兵营/车厂覆盖范围（支持场内共享科技前置 + 远程建造 + 后方范围直造增援！）
	var prev_remote_reach := float(world.grand_remote_build_reach_cells)
	_country = country
	_coverage = WorldState.sector_production_coverage(st, sector_id)
	_recruit_catalog = WorldState.recruit_catalog_for_sector(st, sector_id, int(round(world.funds)))
	_apply_shared_tech_to_world()
	if not is_equal_approx(prev_remote_reach, float(world.grand_remote_build_reach_cells)):
		dirty_entities = true
	_rebuild_relay_bar()

	_refresh_status_header()

	if dirty_entities and world.fog != null and world.fog.has_method("rebuild"):
		world.fog.rebuild()
	if world.campaign_mark_overlay != null:
		world.campaign_mark_overlay.queue_redraw()
	_last_hostile_ui = -1
	_refresh_locate_enemy_btn()
	_layout_hud_bars.call_deferred()
	if is_instance_valid(battle_screen) and "hud" in battle_screen and is_instance_valid(battle_screen.hud):
		battle_screen.hud._refresh_funds()
		battle_screen.hud._refresh_top()
		battle_screen.hud._refresh_production()
		battle_screen.hud._refresh_selection()

func _process(delta: float) -> void:
	if _suspended or _exiting or not is_instance_valid(world):
		return
	var spawned_now := tick_relay_queues(delta)
	var cur_funds_i := int(floor(float(world.funds)))
	var cur_b_cnt: int = int(world.buildings.size())
	var has_active_relay := not (_relay_queues.get("infantry", []) as Array).is_empty() or not (_relay_queues.get("vehicle", []) as Array).is_empty()
	var need_relay_refresh: bool = spawned_now > 0 or cur_funds_i != _last_funds_ui or cur_b_cnt != _last_building_count_ui
	if has_active_relay:
		_relay_ui_accum += BattleClock.control_delta(delta)
		if _relay_ui_accum >= 0.12:
			_relay_ui_accum = 0.0
			need_relay_refresh = true
	else:
		_relay_ui_accum = 0.0
	if need_relay_refresh:
		_last_funds_ui = cur_funds_i
		_last_building_count_ui = cur_b_cnt
		_refresh_relay_buttons()
	var cur_hostile := _count_hostile_total()
	if cur_hostile != _last_hostile_ui:
		_last_hostile_ui = cur_hostile
		_refresh_locate_enemy_btn()
	if not _buff_sig.is_empty():
		_apply_buffs_to_all_ally_units()
	if is_instance_valid(world.camera):
		var zx := float(world.camera.zoom.x)
		if zx > 0.485:
			_last_zoom_above_edge_ms = Time.get_ticks_msec()
		if is_instance_valid(_zoom_hint_label):
			var next_hint := "滚轮拉远退回"
			var next_col := Color("#8fb8d8")
			if zx <= 0.48:
				next_hint = "▲ 再下滚 1 格退回大世界"
				next_col = Color("#fde047")
			elif zx <= 0.58:
				next_hint = "继续拉远退回大世界..."
				next_col = Color("#4ade80")
			if _zoom_hint_label.text != next_hint:
				_zoom_hint_label.text = next_hint
				_zoom_hint_label.add_theme_color_override("font_color", next_col)
				_layout_hud_bars.call_deferred()

	# 实时检测是否已清光该战区全部敌对势力（含来袭敌军突击群！）
	if not _liberated_notified and _initial_enemy_total > 0:
		if _count_hostile_total() == 0 and (_count_side_buildings("ally") + _count_side_units("ally")) > 0:
			_liberated_notified = true
			if is_instance_valid(_status_label):
				if _was_liberated_on_entry:
					_status_label.text = "★ %s 敌袭已击退 · 按 M 返回大世界" % WorldGrid.sector_name(sector_id)
				else:
					_status_label.text = "★ %s 已解放 · 按 M 返回领空投" % WorldGrid.sector_name(sector_id)
				_status_label.add_theme_color_override("font_color", Color("#4ade80"))
			if is_instance_valid(_mode_label):
				_mode_label.visible = false
			_layout_hud_bars.call_deferred()
			if _was_liberated_on_entry:
				Events.emit_message("★ 来袭敌军已全部肃清！按 M 或点击弹窗按钮返回大世界。", Color("#4ade80"))
			else:
				Events.emit_message("★ 战区已解放！按 M 或点击弹窗「返回大世界领空投奖励」！", Color("#4ade80"))
			Ra2Sfx.play_victory_eva(_country)
			_show_outcome_modal(true)

	# 实时检测玩家是否在该战区全军覆没（避免死局干等！）
	if not _defeated_notified and (_initial_ally_b + _initial_ally_u) > 0:
		if _count_side_buildings("ally") == 0 and _count_side_units("ally") == 0:
			_defeated_notified = true
			if is_instance_valid(_status_label):
				_status_label.text = "☠ %s 我军全灭 · 按 M 返回大世界" % WorldGrid.sector_name(sector_id)
				_status_label.add_theme_color_override("font_color", Color("#f87171"))
			if is_instance_valid(_mode_label):
				_mode_label.visible = false
			_layout_hud_bars.call_deferred()
			Events.emit_message("本战区我军已全部阵亡，按 M 或点击弹窗按钮返回大世界重整防线！", Color("#f87171"))
			Ra2Sfx.play_player_eva(world, "EVA_PlayerDefeated", 0)
			_show_outcome_modal(false)

func _dismiss_outcome_modal() -> void:
	if is_instance_valid(_outcome_overlay):
		if is_instance_valid(world) and is_instance_valid(world.hud) and "extra_overlay_panels" in world.hud and world.hud.extra_overlay_panels is Array:
			world.hud.extra_overlay_panels.erase(_outcome_overlay)
		_outcome_overlay.visible = false
		_outcome_overlay.queue_free()
	_outcome_overlay = null

func _show_outcome_modal(win: bool) -> void:
	cancel_pick_spawn_pos(true)
	_dismiss_outcome_modal()
	if not is_instance_valid(_overlay_layer) or _suspended or _exiting:
		return
	if is_instance_valid(world) and world.has_method("cancel_pointer_gestures"):
		world.cancel_pointer_gestures()
	_refresh_locate_enemy_btn()

	var sdef: Dictionary = WorldGrid.sector(sector_id)
	if sdef.is_empty():
		sdef = active_payload.get("sector_def", {})
	var sname := str(sdef.get("name", sector_id))
	var mode_str := str(sdef.get("mode", "1v1"))
	var is_hq := (sector_id == WorldGrid.hq_sector_id())
	var first_lib := win and (not _was_liberated_on_entry)
	var lib_bonus := 600 if mode_str == "1v1" else 950

	var ally_b := _count_side_buildings("ally") if is_instance_valid(world) else 0
	var ally_u := _count_side_units("ally") if is_instance_valid(world) else 0
	var enemy_rem := _count_hostile_total() if is_instance_valid(world) else 0
	var ally_losses := maxi(0, (_initial_ally_b + _initial_ally_u) - (ally_b + ally_u))
	var enemy_kills := maxi(0, _initial_enemy_total - enemy_rem)
	var rem_funds := int(round(float(world.funds))) if is_instance_valid(world) else int(active_payload.get("funds", 0))

	var border_col: Color = Ra3Skin.GOLD if (win and is_hq) else (Ra3Skin.GREEN if win else Ra3Skin.RED)
	var backdrop := ColorRect.new()
	backdrop.name = "GrandSectorOutcomeOverlay"
	backdrop.process_mode = Node.PROCESS_MODE_ALWAYS
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.045, 0.085, 0.52)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_layer.add_child(backdrop)
	_outcome_overlay = backdrop

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(center)

	var modal := PanelContainer.new()
	modal.name = "GrandSectorOutcomeModal"
	modal.process_mode = Node.PROCESS_MODE_ALWAYS
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	modal.custom_minimum_size = Vector2(540, 290)
	var modal_sb: StyleBoxTexture = Ra3Skin.plate_from(Color(0.055, 0.082, 0.120, 0.98), border_col, 4, 6, true, false).duplicate()
	modal_sb.content_margin_left = 22.0
	modal_sb.content_margin_right = 22.0
	modal_sb.content_margin_top = 18.0
	modal_sb.content_margin_bottom = 18.0
	modal.add_theme_stylebox_override("panel", modal_sb)
	center.add_child(modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	modal.add_child(vb)

	var heading_text := "☠ 本战区我军已全灭"
	var heading_col := Color("#f87171")
	if win:
		if is_hq:
			heading_text = "🏆 敌军总司令部已攻克！"
			heading_col = Ra3Skin.GOLD
		elif first_lib:
			heading_text = "★ 战区解放胜利！"
			heading_col = Color("#4ade80")
		else:
			heading_text = "★ 战区防卫胜利！"
			heading_col = Color("#4ade80")
	var title_lbl := UiKit.make_label(heading_text, 26, heading_col)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(title_lbl)
	vb.add_child(title_lbl)

	var sub_lbl := UiKit.make_label("%s [%s]" % [sname, WorldGrid.mode_badge(mode_str)], 14, Color("#93c5fd"))
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(sub_lbl)
	vb.add_child(sub_lbl)

	vb.add_child(UiKit.divider())

	var stat_text := ("场上敌军已全部肃清！击毁敌方目标 %d · 我方战损 %d\n幸存建筑 %d · 幸存部队 %d · 当前军费 $%d" % [enemy_kills, ally_losses, ally_b, ally_u, rem_funds]) if win else ("击毁敌方目标 %d · 我方战损 %d · 剩余军费 $%d" % [enemy_kills, ally_losses, rem_funds])
	var stat_lbl := UiKit.make_label(stat_text, 14, Color("#e2e8f0"))
	stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_hud_label(stat_lbl)
	vb.add_child(stat_lbl)

	var reward_text := "本战区已无存活我方建筑与部队，请返回大世界重整防线并调遣援军。"
	var reward_col := Color("#fca5a5")
	if win:
		if is_hq:
			reward_text = "返回大世界立即结算全战区全面大捷（含光复奖金 +$%d）！" % lib_bonus
			reward_col = Ra3Skin.GOLD
		elif first_lib:
			reward_text = "返回大世界立得光复奖金 +$%d，并弹出「3 选 1 战地空投强化」！" % lib_bonus
			reward_col = Ra3Skin.GOLD
		else:
			reward_text = "来袭敌军纵队已全数歼灭，战区防线稳固，可返回大世界继续推进！"
			reward_col = Color("#86efac")
	var reward_lbl := UiKit.make_label(reward_text, 14, reward_col)
	reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_hud_label(reward_lbl)
	vb.add_child(reward_lbl)

	var tip_text := "也可先点「继续留守建设」留在战区采矿/建厂/整编，随时按 M 或点顶栏按钮返回大世界。" if win else "战损与剩余军费将同步回大世界，不会丢失其他战区的基地与主力编队。"
	var tip_lbl := UiKit.make_label(tip_text, 12, Color("#94a3b8"))
	tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_hud_label(tip_lbl)
	vb.add_child(tip_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(btn_row)

	var ret_label := "返回大世界重整防线 (M)"
	if win:
		if is_hq:
			ret_label = "🏆 返回大世界结算大捷 (M)"
		elif first_lib:
			ret_label = "🎁 返回大世界领空投奖励 (M)"
		else:
			ret_label = "返回大世界 (M)"
	var ret_btn := UiKit.make_button(ret_label, 14)
	ret_btn.name = "GrandSectorOutcomeReturnBtn"
	ret_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_hud_button(ret_btn, border_col, 40, 14)
	ret_btn.add_theme_color_override("font_color", Color("#fef08a") if (win and (is_hq or first_lib)) else (Color("#86efac") if win else Color("#fecaca")))
	ret_btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	ret_btn.pressed.connect(request_exit_to_world)
	btn_row.add_child(ret_btn)

	var stay_btn := UiKit.make_button("继续留守建设" if win else "查看战场", 13)
	stay_btn.name = "GrandSectorOutcomeStayBtn"
	_style_hud_button(stay_btn, _hud_accent(), 40, 14)
	stay_btn.add_theme_color_override("font_color", Color("#cbd5e1"))
	stay_btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	stay_btn.pressed.connect(_dismiss_outcome_modal)
	btn_row.add_child(stay_btn)

	if is_instance_valid(world) and is_instance_valid(world.hud) and world.hud.has_method("register_overlay_panel"):
		world.hud.register_overlay_panel(backdrop)

func _input(event: InputEvent) -> void:
	if _suspended or _exiting or not is_instance_valid(world):
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		var kc: int = ke.keycode if ke.keycode != KEY_NONE else ke.physical_keycode
		if ke.pressed and not ke.echo and kc == KEY_ESCAPE and _picking_spawn_pos:
			get_viewport().set_input_as_handled()
			cancel_pick_spawn_pos()
			return
		if ke.pressed and not ke.echo and kc == KEY_M:
			get_viewport().set_input_as_handled()
			request_exit_to_world()
			return
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if _picking_spawn_pos and mb.pressed:
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				get_viewport().set_input_as_handled()
				cancel_pick_spawn_pos()
				return
			if mb.button_index == MOUSE_BUTTON_LEFT:
				var over_ui := get_viewport() != null and get_viewport().gui_get_hovered_control() != null
				if not over_ui:
					get_viewport().set_input_as_handled()
					var wp: Vector2 = world.get_global_mouse_position()
					var sr := set_relay_spawn_pos(wp)
					if not bool(sr.get("ok", false)):
						Events.emit_message(str(sr.get("reason", "该位置不可设为出生点")), Color("#f87171"))
					return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if is_instance_valid(_outcome_overlay) and _outcome_overlay.visible:
				return
			var now_ms := Time.get_ticks_msec()
			# 入场防滚轮穿透保护（避免刚从大世界滚轮放大进图时被惯性滚轮反踢回去）
			if now_ms < _enter_wheel_guard_until_ms:
				return
			if is_instance_valid(world.camera) and world.camera.zoom.x <= 0.48:
				# 刚连续猛滚拉远到最远视距边缘（<180ms）时先挡停 1 格，防止想看全景被误踢；停稳后再下滚立刻丝滑退回！
				if DisplayServer.get_name() != "headless" and (now_ms - _last_zoom_above_edge_ms) < 180:
					get_viewport().set_input_as_handled()
					return
				get_viewport().set_input_as_handled()
				request_exit_to_world()

func request_exit_to_world() -> void:
	if _exiting:
		return
	_exiting = true
	cancel_pick_spawn_pos(true)
	_refund_and_clear_relay_queues()
	_dismiss_outcome_modal()
	get_tree().paused = false
	var snap := capture_snapshot()
	var cb := exit_callback
	if cb.is_valid():
		cb.call(sector_id, snap)

## 100% 无损采集当前 1v1 / 多人战区全部建筑、单位、血量、位置、矿车、资金与地图尺寸快照！
func capture_snapshot() -> Dictionary:
	var ally_b: Array = []
	var ally_u: Array = []
	var enemy_b: Array = []
	var enemy_u: Array = []
	if is_instance_valid(world):
		for b in world.buildings:
			if not is_instance_valid(b) or b.hp <= 0.0:
				continue
			var row := {
				"id": str(b.building_id),
				"side": str(b.side),
				"pos": b.global_position,
				"hp": clampf(float(b.hp) / maxf(1.0, float(b.max_hp)), 0.05, 1.0)
			}
			if str(b.side) == "ally":
				ally_b.append(row)
			elif _is_hostile_side(str(b.side)):
				enemy_b.append(row)
		for u in world.units:
			if not is_instance_valid(u) or u.hp <= 0.0:
				continue
			var urow := {
				"id": str(u.unit_id),
				"side": str(u.side),
				"pos": u.global_position,
				"hp": clampf(float(u.hp) / maxf(1.0, float(u.max_hp)), 0.05, 1.0),
				"rank": int(u.veteran_level)
			}
			var hid := str(u.special.get("academy_hero", ""))
			if not hid.is_empty():
				urow["hero"] = hid
			if str(u.side) == "ally":
				ally_u.append(urow)
			elif _is_hostile_side(str(u.side)):
				enemy_u.append(urow)

	var newly_built := maxi(0, ally_b.size() - _initial_ally_b)
	var ally_losses := maxi(0, (_initial_ally_b + _initial_ally_u) - (ally_b.size() + ally_u.size()))
	var enemy_kills := maxi(0, _initial_enemy_total - (enemy_b.size() + enemy_u.size()))
	var rem_funds := int(round(float(world.funds))) if is_instance_valid(world) else int(active_payload.get("funds", 0))
	var map_sz := float(world.map_size) if is_instance_valid(world) else 2400.0

	return {
		"sector_id": sector_id,
		"map_size": map_sz,
		"ally_buildings": ally_b,
		"ally_units": ally_u,
		"enemy_buildings": enemy_b,
		"enemy_units": enemy_u,
		"newly_built_count": newly_built,
		"ally_losses": ally_losses,
		"enemy_kills": enemy_kills,
		"remaining_funds": rem_funds,
		"relay_spawn_pos": _custom_spawn_pos,
		"spawn_anchor": _spawn_anchor,
		"liberated": enemy_b.is_empty() and enemy_u.is_empty() and (not ally_b.is_empty() or not ally_u.is_empty())
	}

func _is_hostile_side(side: String) -> bool:
	if side == "ally" or side == "neutral" or side.is_empty():
		return false
	return not BattleRequest.friendly("ally", side)

func _count_side_buildings(side: String) -> int:
	var n := 0
	for b in world.buildings:
		if is_instance_valid(b) and b.hp > 0.0 and str(b.side) == side:
			n += 1
	return n

func _count_side_units(side: String) -> int:
	var n := 0
	for u in world.units:
		if is_instance_valid(u) and u.hp > 0.0 and str(u.side) == side:
			n += 1
	return n

func _count_hostile_total() -> int:
	var n := 0
	for b in world.buildings:
		if is_instance_valid(b) and b.hp > 0.0 and _is_hostile_side(str(b.side)):
			n += 1
	for u in world.units:
		if is_instance_valid(u) and u.hp > 0.0 and _is_hostile_side(str(u.side)) and u.embarked_in == null:
			n += 1
	return n

func _refresh_locate_enemy_btn() -> void:
	if not is_instance_valid(_locate_enemy_btn):
		return
	var cnt := _count_hostile_total() if is_instance_valid(world) else 0
	var was_visible := _locate_enemy_btn.visible
	var prev_text := _locate_enemy_btn.text
	_last_hostile_ui = cnt
	_locate_enemy_btn.visible = cnt > 0
	if cnt > 0:
		_locate_enemy_btn.text = "残敌×%d" % cnt
	if was_visible != _locate_enemy_btn.visible or prev_text != _locate_enemy_btn.text:
		_layout_hud_bars.call_deferred()

## 一键轮询定位场上残余敌军（优先建筑再单位），同步拉镜头并在小地图闪烁雷达红环
func focus_next_enemy() -> bool:
	if not is_instance_valid(world):
		return false
	var targets: Array = []
	for b in world.buildings:
		if world.actor_alive(b) and _is_hostile_side(str(b.side)):
			targets.append(b)
	for u in world.units:
		if world.actor_alive(u) and _is_hostile_side(str(u.side)) and u.embarked_in == null:
			targets.append(u)
	if targets.is_empty():
		return false
	var idx := _locate_enemy_idx % targets.size()
	_locate_enemy_idx = (idx + 1) % targets.size()
	var actor = targets[idx]
	var pos: Vector2 = actor.global_position
	if world.has_method("center_on"):
		world.center_on(pos)
	Events.emit_radar_ping(pos, "campaign_site")
	var label := str(actor.display_name) if "display_name" in actor and not str(actor.display_name).is_empty() else "敌方目标"
	Events.emit_message("🎯 已定位残余敌军：%s（场上共剩 %d 个红标目标）" % [label, targets.size()], Color("#fca5a5"))
	return true

const RELAY_SPAWN_MIN_ENEMY_DIST: float = 240.0

class SpawnBeacon extends Node2D:
	var runtime = null
	var pulse: float = 0.0

	func _process(delta: float) -> void:
		if runtime == null or not is_instance_valid(runtime) or runtime.is_suspended():
			visible = false
			return
		var show_now: bool = runtime.is_spawn_beacon_visible()
		visible = show_now
		if not show_now:
			return
		pulse = fmod(pulse + maxf(0.0, delta) * 2.2, TAU)
		queue_redraw()

	func _draw() -> void:
		if runtime == null or not is_instance_valid(runtime) or not is_instance_valid(runtime.world):
			return
		var wave: float = 0.5 + 0.5 * sin(pulse)
		var fnt := ThemeDB.fallback_font

		# 基地覆盖远程建造：在固定初始登陆地绘制清晰的「初始建造区」战术外框（部署本地建造厂后自动隐藏）
		if runtime.has_remote_build_zone():
			var bpos: Vector2 = runtime.world.grand_remote_build_anchor
			var r: float = Ra2Damage.PX_PER_CELL * (float(runtime.world.grand_remote_build_reach_cells) + BuildRangePreview.GRAND_REMOTE_PAD_HALF_CELLS)
			var corners := PackedVector2Array([
				bpos + Vector2(-r, -r),
				bpos + Vector2(r, -r),
				bpos + Vector2(r, r),
				bpos + Vector2(-r, r)
			])
			var zcol := Color("#34d399")
			draw_colored_polygon(corners, Color(zcol.r, zcol.g, zcol.b, 0.045))
			Iso.outline(self, corners, Color(zcol.r, zcol.g, zcol.b, 0.34 + 0.16 * wave), 1.8)
			# 四角强化 L 形角标
			var clen: float = minf(66.0, r * 0.22)
			var corner_col := Color(zcol.r, zcol.g, zcol.b, 0.78 + 0.18 * wave)
			for ci in 4:
				var c: Vector2 = corners[ci]
				var p_prev: Vector2 = corners[(ci + 3) % 4]
				var p_next: Vector2 = corners[(ci + 1) % 4]
				draw_line(c, c + (p_prev - c).normalized() * clen, corner_col, 2.8)
				draw_line(c, c + (p_next - c).normalized() * clen, corner_col, 2.8)
			var tag_pos := bpos + Vector2(0.0, -r)
			draw_set_transform(tag_pos, Iso.eff_angle(), Iso.up())
			var ztxt := "基地覆盖 · 初始建造区（电力本图独立）"
			var ztw: float = fnt.get_string_size(ztxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x
			var zrect := Rect2(-ztw * 0.5 - 7.0, -22.0, ztw + 14.0, 17.0)
			draw_rect(zrect, Color(0.03, 0.09, 0.10, 0.84), true)
			draw_rect(zrect, Color(zcol.r, zcol.g, zcol.b, 0.72), false, 1.0)
			draw_string(fnt, Vector2(-ztw * 0.5, -10.0), ztxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#a7f3d0"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if not runtime._picking_spawn_pos and not bool(runtime._coverage.get("can_recruit", false)):
			return
		var pos: Vector2 = runtime.relay_spawn_origin()
		var custom: bool = runtime.has_custom_spawn_pos()
		var base_col: Color = Color("#fbbf24") if custom else Color("#38bdf8")
		var ring_pts := Iso.ground_circle(pos, 38.0 + wave * 6.0, 28)
		var inner_pts := Iso.ground_circle(pos, 22.0, 24)
		Iso.outline(self, ring_pts, Color(base_col.r, base_col.g, base_col.b, 0.36 + 0.30 * wave), 2.0)
		Iso.outline(self, inner_pts, Color(base_col.r, base_col.g, base_col.b, 0.88), 2.0)
		draw_line(pos + Vector2(-14.0, 0.0), pos + Vector2(14.0, 0.0), Color(base_col.r, base_col.g, base_col.b, 0.78), 1.6)
		draw_line(pos + Vector2(0.0, -14.0), pos + Vector2(0.0, 14.0), Color(base_col.r, base_col.g, base_col.b, 0.78), 1.6)

		# 直立全息信标柱与正向水平标签
		draw_set_transform(pos, Iso.eff_angle(), Iso.up())
		var pole_h: float = 34.0 + wave * 3.0
		draw_line(Vector2.ZERO, Vector2(0.0, -pole_h), Color(base_col.r, base_col.g, base_col.b, 0.92), 2.0)
		var tip := Vector2(0.0, -pole_h)
		var diamond := PackedVector2Array([tip + Vector2(0, -8), tip + Vector2(7, 0), tip + Vector2(0, 8), tip + Vector2(-7, 0)])
		draw_colored_polygon(diamond, Color(base_col.r, base_col.g, base_col.b, 0.95))
		var lbl_txt := "已设出生点" if custom else "建造出生点"
		var tw: float = fnt.get_string_size(lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x
		var bg_rect := Rect2(-tw * 0.5 - 6.0, -pole_h - 26.0, tw + 12.0, 16.0)
		draw_rect(bg_rect, Color(0.03, 0.06, 0.11, 0.82), true)
		draw_rect(bg_rect, Color(base_col.r, base_col.g, base_col.b, 0.75), false, 1.0)
		draw_string(fnt, Vector2(-tw * 0.5, -pole_h - 14.0), lbl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, base_col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 选点模式下在鼠标位置实时绘制合法/非法地面预览圈
		if runtime._picking_spawn_pos:
			var mp: Vector2 = runtime.world.get_global_mouse_position()
			var vr: Dictionary = runtime.validate_relay_spawn_pos(mp)
			var ok: bool = bool(vr.get("ok", false))
			var pcol: Color = Color("#4ade80") if ok else Color("#f87171")
			Iso.outline(self, Iso.ground_circle(mp, 44.0, 28), Color(pcol.r, pcol.g, pcol.b, 0.88), 2.4)
			Iso.outline(self, Iso.ground_circle(mp, 18.0, 20), Color(pcol.r, pcol.g, pcol.b, 0.95), 2.0)
			draw_set_transform(mp, Iso.eff_angle(), Iso.up())
			var hint_txt: String = "左键设为出生点" if ok else str(vr.get("short", "不可设"))
			var hw: float = fnt.get_string_size(hint_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x
			var hrect := Rect2(-hw * 0.5 - 6.0, -34.0, hw + 12.0, 16.0)
			draw_rect(hrect, Color(0.03, 0.06, 0.11, 0.88), true)
			draw_rect(hrect, pcol, false, 1.0)
			draw_string(fnt, Vector2(-hw * 0.5, -22.0), hint_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, pcol)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _install_spawn_beacon() -> void:
	if not is_instance_valid(world) or is_instance_valid(_spawn_beacon):
		return
	var beacon := SpawnBeacon.new()
	beacon.name = "GrandRelaySpawnBeacon"
	beacon.runtime = self
	beacon.z_index = 45
	world.add_child(beacon)
	_spawn_beacon = beacon

func is_spawn_beacon_visible() -> bool:
	if _suspended or _exiting or not is_instance_valid(world):
		return false
	return _picking_spawn_pos or bool(_coverage.get("can_recruit", false)) or has_remote_build_zone()

func has_local_ally_yard() -> bool:
	if not is_instance_valid(world):
		return false
	for b in world.buildings:
		if is_instance_valid(b) and not b._dead and not b.is_queued_for_deletion() and b.hp > 0.0 and str(b.side) == "ally" and str(b.building_id) in WorldState.BASE_YARD_IDS:
			return true
	return false

func has_remote_build_zone() -> bool:
	if not is_instance_valid(world):
		return false
	return bool(_coverage.get("can_remote_build", false)) and float(world.grand_remote_build_reach_cells) > 0.0 and world.grand_remote_build_anchor.length_squared() > 1.0 and not has_local_ally_yard()

func has_custom_spawn_pos() -> bool:
	return _custom_spawn_pos.length_squared() > 1.0

## SLG 范围直造与增援的固定出生点：优先玩家手动设定点，其次本战区固定登陆锚点，绝不跟随移动中的部队漂移！
func relay_spawn_origin() -> Vector2:
	if _custom_spawn_pos.length_squared() > 1.0:
		return _find_land_pos(_custom_spawn_pos)
	if _spawn_anchor.length_squared() > 1.0:
		return _find_land_pos(_spawn_anchor)
	if is_instance_valid(world):
		for b in world.buildings:
			if is_instance_valid(b) and b.hp > 0.0 and str(b.side) == "ally":
				return _find_land_pos(b.global_position)
		return _find_land_pos(Vector2(world.map_size * 0.25, world.map_size * 0.75))
	return Vector2.ZERO

func _initial_ally_focus_pos() -> Vector2:
	if is_instance_valid(world):
		for u in world.units:
			if is_instance_valid(u) and u.hp > 0.0 and str(u.side) == "ally":
				return u.global_position
	return relay_spawn_origin()

func validate_relay_spawn_pos(desired: Vector2) -> Dictionary:
	if not is_instance_valid(world):
		return {"ok": false, "short": "无效战场", "reason": "当前不在活跃战区"}
	var ms := float(world.map_size)
	if not desired.is_finite() or desired.x < 90.0 or desired.y < 90.0 or desired.x > ms - 90.0 or desired.y > ms - 90.0:
		return {"ok": false, "short": "超出边界", "reason": "出生点必须在战区可通行陆地边界内"}
	if world.in_water_world(desired):
		return {"ok": false, "short": "水域不可设", "reason": "出生点必须设在陆地上，不能设在水域中"}
	if world.path_service != null and world.path_service.is_blocked(desired):
		return {"ok": false, "short": "地形受阻", "reason": "该处为悬崖或障碍，无法作为部队出生点"}
	if world.fog != null and world.fog.has_method("is_explored_at") and not world.fog.is_explored_at("ally", desired):
		return {"ok": false, "short": "未探索黑幕", "reason": "不能将出生点设在未探索的战争黑幕中"}
	for b in world.buildings:
		if is_instance_valid(b) and b.hp > 0.0 and _is_hostile_side(str(b.side)):
			if b.global_position.distance_to(desired) < RELAY_SPAWN_MIN_ENEMY_DIST:
				return {"ok": false, "short": "距敌过近", "reason": "出生点距敌方建筑过近，请选在更安全的区域"}
	for u in world.units:
		if is_instance_valid(u) and u.hp > 0.0 and _is_hostile_side(str(u.side)) and u.embarked_in == null:
			if u.global_position.distance_to(desired) < RELAY_SPAWN_MIN_ENEMY_DIST:
				return {"ok": false, "short": "距敌过近", "reason": "出生点距敌方部队过近，请选在更安全的区域"}
	return {"ok": true, "pos": desired}

func set_relay_spawn_pos(desired: Vector2) -> Dictionary:
	var vr := validate_relay_spawn_pos(desired)
	if not bool(vr.get("ok", false)):
		return vr
	_custom_spawn_pos = _clamp_world_pos(desired)
	_picking_spawn_pos = false
	_refresh_spawn_point_btn()
	if is_instance_valid(_spawn_beacon):
		_spawn_beacon.queue_redraw()
	Events.emit_radar_ping(_custom_spawn_pos, "campaign_site")
	Ra2Sfx.play("UnitReady", Vector2.INF)
	Events.emit_message("📍 已设定本战区建造出生点！范围直造与增援部队将固定在此投放。", Color("#4ade80"))
	return {"ok": true, "pos": _custom_spawn_pos}

func begin_pick_spawn_pos() -> void:
	if _suspended or _exiting or not is_instance_valid(world):
		return
	if _picking_spawn_pos:
		cancel_pick_spawn_pos()
		return
	_picking_spawn_pos = true
	if "armed_build" in world:
		world.armed_build = ""
	if world.has_method("arm_command"):
		world.arm_command("")
	if world.has_method("cancel_pointer_gestures"):
		world.cancel_pointer_gestures()
	_refresh_spawn_point_btn()
	if is_instance_valid(_spawn_beacon):
		_spawn_beacon.queue_redraw()
	Events.emit_message("📍 请左键点击已探明的安全陆地设定「范围直造」固定出生点（右键 / Esc 取消）", Color("#fbbf24"))

func cancel_pick_spawn_pos(silent: bool = false) -> void:
	var was_picking := _picking_spawn_pos
	_picking_spawn_pos = false
	_refresh_spawn_point_btn()
	if is_instance_valid(_spawn_beacon):
		_spawn_beacon.queue_redraw()
	if was_picking and not silent:
		Events.emit_message("已取消设定建造出生点", Color("#94a3b8"))

func focus_relay_spawn_pos() -> void:
	if not is_instance_valid(world):
		return
	var p := relay_spawn_origin()
	if world.has_method("center_on"):
		world.center_on(p)
	Events.emit_radar_ping(p, "campaign_site")
	Events.emit_message("📍 已定位当前建造出生点（%s）" % ("自定义固定点" if has_custom_spawn_pos() else "战区初始登陆点"), Color("#7dd3fc"))

func _refresh_spawn_point_btn() -> void:
	if not is_instance_valid(_spawn_point_btn):
		return
	if _picking_spawn_pos:
		_spawn_point_btn.text = "点地设点..."
		_style_hud_button(_spawn_point_btn, Ra3Skin.GOLD, 26, 7)
		_spawn_point_btn.add_theme_color_override("font_color", Color("#fef08a"))
	else:
		_spawn_point_btn.text = "已设出生点" if has_custom_spawn_pos() else "设出生点"
		_style_hud_button(_spawn_point_btn, Ra3Skin.GOLD if has_custom_spawn_pos() else _hud_accent(), 26, 7)
		_spawn_point_btn.add_theme_color_override("font_color", Color("#fde68a") if has_custom_spawn_pos() else Color("#bae6fd"))
	_spawn_point_btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	_layout_hud_bars.call_deferred()

func _primary_origin(side: String) -> Vector2:
	for b in world.buildings:
		if is_instance_valid(b) and b.hp > 0.0 and str(b.side) == side:
			return b.global_position
	if side == "ally":
		if _spawn_anchor.length_squared() > 1.0:
			return _spawn_anchor
		for u in world.units:
			if is_instance_valid(u) and u.hp > 0.0 and str(u.side) == "ally":
				return u.global_position
	return Vector2(world.map_size * 0.25, world.map_size * 0.75)

## 将大世界全图共享科技建筑、基地覆盖远程建造前置/初始建造空间与统一 SLG 造价折扣注入当前战区（普通遭遇战/战役不受影响）
func _apply_shared_tech_to_world() -> void:
	if not is_instance_valid(world):
		return
	var shared: Array[String] = []
	for raw_id in _coverage.get("global_tech_ids", []):
		var sid_b := str(raw_id)
		if not sid_b.is_empty() and not (sid_b in shared):
			shared.append(sid_b)
	var remote_build := bool(_coverage.get("can_remote_build", false))
	if remote_build:
		# 基地覆盖内开放远程建建筑/防御：共享覆盖到的建造厂/兵营/车厂/矿场前置；严禁共享电厂（各图电力独立计算）
		for key in ["base_building_ids", "bar_building_ids", "wf_building_ids", "refinery_building_ids"]:
			for raw_bid in _coverage.get(key, []):
				var bid := str(raw_bid)
				if not bid.is_empty() and not (bid in shared):
					shared.append(bid)
	world.grand_shared_tech_ids = shared
	if remote_build and int(_coverage.get("base_hops", 999)) > 0 and not has_local_ally_yard():
		var base_anchor := _spawn_anchor if _spawn_anchor.length_squared() > 1.0 else _primary_origin("ally")
		world.grand_remote_build_anchor = _find_land_pos(base_anchor)
		world.grand_remote_build_reach_cells = REMOTE_BUILD_REACH_CELLS
	else:
		world.grand_remote_build_anchor = Vector2.ZERO
		world.grand_remote_build_reach_cells = 0.0
	var profile := WorldState.grand_cost_profile({}, _coverage)
	world.grand_unit_cost_mult = float(profile.get("unit_cost_mult", 1.0))
	world.grand_facility_cost_mult = float(profile.get("facility_cost_mult", 1.0))
	world.grand_defense_cost_mult = float(profile.get("defense_cost_mult", 1.0))
	world.grand_has_clone_discount = bool(profile.get("has_clone_discount", false))
	world.grand_has_indp_discount = bool(profile.get("has_indp_discount", false))

func _relay_cameo(uid: String) -> Texture2D:
	if _cameo_cache.has(uid):
		return _cameo_cache[uid]
	var tex: Texture2D = null
	var p := GameData.ra2_cameo_path(uid)
	if not p.is_empty() and ResourceLoader.exists(p):
		var res = load(p)
		if res is Texture2D:
			tex = res
	_cameo_cache[uid] = tex
	return tex

## 构建/刷新战场顶栏下方的「后方覆盖范围直造」增援条（处于覆盖范围内时进图即可直接花钱出兵！）
func _rebuild_relay_bar() -> void:
	if not is_instance_valid(_relay_bar) or not is_instance_valid(_relay_row):
		return
	for ch in _relay_row.get_children():
		_relay_row.remove_child(ch)
		ch.queue_free()
	_relay_buttons.clear()
	_spawn_point_btn = null
	_last_funds_ui = -1

	var can_rec := bool(_coverage.get("can_recruit", false))
	var gtech: Array = _coverage.get("global_tech_ids", [])
	if not can_rec and gtech.is_empty():
		_relay_bar.visible = false
		_layout_hud_bars.call_deferred()
		return
	_relay_bar.visible = true

	var accent := _hud_accent()
	var tags: Array[String] = []
	if bool(_coverage.get("in_base", false)):
		var bh := int(_coverage.get("base_hops", 0))
		tags.append("基地%d跳(可建)" % bh if bh > 0 else "基地本区")
	if bool(_coverage.get("in_barracks", false)):
		tags.append("兵营%d跳" % int(_coverage.get("bar_hops", 0)))
	if bool(_coverage.get("in_war_factory", false)):
		tags.append("车厂%d跳" % int(_coverage.get("wf_hops", 0)))
	if bool(_coverage.get("has_tech_lab", false)):
		tags.append("高科共享")
	elif bool(_coverage.get("has_radar", false)):
		tags.append("雷达共享")

	var toggle_btn := UiKit.make_button(("范围直造 ▸" if _relay_collapsed else "范围直造 ▾"), 11)
	toggle_btn.name = "GrandRelayToggleBtn"
	_style_hud_button(toggle_btn, accent, 26, 8)
	toggle_btn.add_theme_color_override("font_color", Color("#7dd3fc"))
	toggle_btn.add_theme_color_override("font_hover_color", Color("#e0f2fe"))
	toggle_btn.tooltip_text = "后方生产覆盖：%s（点击展开或收起现场直造条）" % (" / ".join(tags) if not tags.is_empty() else "仅全局科技共享")
	toggle_btn.pressed.connect(func():
		_relay_collapsed = not _relay_collapsed
		_rebuild_relay_bar())
	_relay_row.add_child(toggle_btn)

	if _relay_collapsed:
		var summary := UiKit.make_label(" · ".join(tags), 11, Color("#94a3b8"))
		_style_hud_label(summary)
		summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_relay_row.add_child(summary)
		_layout_hud_bars.call_deferred()
		return

	if not can_rec:
		var info := UiKit.make_label("全图科技共享生效（%s）· 当前超出后方基地/工厂覆盖范围" % " / ".join(tags), 11, Color("#93c5fd"))
		_style_hud_label(info)
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_relay_row.add_child(info)
		_layout_hud_bars.call_deferred()
		return

	var sp_btn := UiKit.make_button("已设出生点" if has_custom_spawn_pos() else "设出生点", 11)
	sp_btn.name = "GrandRelaySpawnBtn"
	sp_btn.tooltip_text = "左键点击后在已探明安全陆地设定「范围直造」固定出生点（默认位于本战区固定登陆点，绝不跟随部队移动）；右键聚焦查看当前出生点。"
	sp_btn.pressed.connect(begin_pick_spawn_pos)
	sp_btn.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				sp_btn.accept_event()
				focus_relay_spawn_pos())
	_relay_row.add_child(sp_btn)
	_spawn_point_btn = sp_btn
	_refresh_spawn_point_btn()

	for row: Dictionary in _recruit_catalog:
		var uid := str(row.get("id", ""))
		var nm := str(row.get("name", uid))
		var cost := _relay_unit_cost(uid, int(row.get("cost", 500)))
		var btn := UiKit.make_button("%s $%d" % [nm, cost], 11)
		btn.name = "GrandRelayUnitBtn_%s" % uid
		_style_hud_button(btn, accent, 26, 6)
		var ctex := _relay_cameo(uid)
		if ctex != null:
			btn.icon = ctex
			btn.expand_icon = false
			btn.add_theme_constant_override("icon_max_width", 24)
			btn.add_theme_constant_override("h_separation", 5)
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var cap_uid := uid
		btn.pressed.connect(func():
			var r := spawn_relay_unit(cap_uid)
			if bool(r.get("ok", false)):
				Events.emit_message(str(r.get("message", "")), Color("#4ade80"))
			else:
				Events.emit_message(str(r.get("reason", "无法增援")), Color("#f87171")))
		btn.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
					btn.accept_event()
					var cr := cancel_relay_unit(cap_uid)
					if bool(cr.get("ok", false)):
						Events.emit_message(str(cr.get("message", "")), Color("#fbbf24")))
		_relay_row.add_child(btn)
		_relay_buttons[uid] = {"btn": btn, "entry": row.duplicate(true)}

	_refresh_relay_buttons()
	_layout_hud_bars.call_deferred()

func _relay_unit_cost(uid: String, fallback_cost: int) -> int:
	if is_instance_valid(world) and world.has_method("production_price"):
		var ud := GameData.get_unit(uid)
		if not ud.is_empty():
			var p := int(round(float(world.production_price(ud, "ally"))))
			if p > 0:
				return p
	return fallback_cost

func _relay_unit_build_time(uid: String) -> float:
	var ud := GameData.get_unit(uid)
	if ud.is_empty():
		return 8.0
	return maxf(1.0, float(GameData.ra2_build_time(ud, 1)))

func _relay_real_seconds(uid: String, rule_seconds: float) -> float:
	if GM.no_build_time:
		return GM.FAST_BUILD_SECONDS * clampf(rule_seconds / maxf(0.01, _relay_unit_build_time(uid)), 0.0, 1.0)
	return BattleClock.production_real_seconds(rule_seconds, GameData.get_unit(uid))

func relay_queue_count(uid: String = "") -> int:
	var total := 0
	for line_key in ["infantry", "vehicle"]:
		var line: Array = _relay_queues.get(line_key, [])
		if uid.is_empty():
			total += line.size()
		else:
			for job: Dictionary in line:
				if str(job.get("id", "")) == uid:
					total += 1
	return total

func relay_line_head(cat: String) -> Dictionary:
	var line_key := "infantry" if cat == "infantry" else "vehicle"
	var line: Array = _relay_queues.get(line_key, [])
	return (line[0] as Dictionary) if not line.is_empty() else {}

func _refund_and_clear_relay_queues() -> float:
	var refunded := 0.0
	for line_key in ["infantry", "vehicle"]:
		var line: Array = _relay_queues.get(line_key, [])
		for job: Dictionary in line:
			refunded += maxf(0.0, float(job.get("paid", 0.0)))
		line.clear()
	if refunded > 0.001 and is_instance_valid(world):
		world.funds = float(world.funds) + refunded
	return refunded

func _refresh_relay_buttons() -> void:
	if not is_instance_valid(world) or _relay_buttons.is_empty():
		return
	var cur_funds := int(floor(float(world.funds)))
	var text_changed := false
	for uid in _relay_buttons.keys():
		var pair: Dictionary = _relay_buttons[uid]
		var btn: Button = pair.get("btn")
		if not is_instance_valid(btn):
			continue
		var row: Dictionary = pair.get("entry", {})
		var nm := str(row.get("name", uid))
		var cat := str(row.get("cat", "vehicle"))
		var cost := _relay_unit_cost(str(uid), int(row.get("cost", 500)))
		var bt := _relay_unit_build_time(str(uid))
		var real_bt := _relay_real_seconds(str(uid), bt)
		var reason := str(row.get("reason", ""))
		# 重新按当前战场实时资金判断（如果原 reason 仅因大世界入场前军费不足，则以当前战场资金为准）
		var locked_by_prereq := (not bool(row.get("ok", false))) and (not reason.begins_with("军费不足"))
		var q_cnt := relay_queue_count(str(uid))
		var head := relay_line_head(cat)
		var is_head := (not head.is_empty()) and str(head.get("id", "")) == str(uid)
		var can_buy := (not locked_by_prereq) and (GM.infinite_funds or cur_funds >= cost)
		var next_text := "%s $%d" % [nm, cost]
		if is_head:
			var pct := clampi(int(round(float(head.get("progress", 0.0)) / maxf(0.01, float(head.get("build_time", bt))) * 100.0)), 0, 99)
			var rem_s := _relay_real_seconds(str(uid), maxf(0.0, float(head.get("build_time", bt)) - float(head.get("progress", 0.0))))
			var mult_tag := (" ×%d" % q_cnt) if q_cnt > 1 else ""
			if bool(head.get("stalled", false)):
				next_text = "%s 缺钱%d%%%s" % [nm, pct, mult_tag]
			else:
				next_text = "%s %d%% %ds%s" % [nm, pct, maxi(1, int(ceil(rem_s))), mult_tag]
		elif q_cnt > 0:
			next_text = "%s 队列×%d $%d" % [nm, q_cnt, cost]
		if btn.text != next_text:
			btn.text = next_text
			text_changed = true

		btn.disabled = locked_by_prereq or (q_cnt == 0 and not can_buy)
		if is_head and bool(head.get("stalled", false)):
			btn.add_theme_color_override("font_color", Color("#fbbf24"))
			btn.add_theme_color_override("font_hover_color", Color("#fef3c7"))
			btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		elif is_head or q_cnt > 0:
			btn.add_theme_color_override("font_color", Color("#38bdf8"))
			btn.add_theme_color_override("font_hover_color", Color("#e0f2fe"))
			btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		elif can_buy:
			btn.add_theme_color_override("font_color", Color("#4ade80"))
			btn.add_theme_color_override("font_hover_color", Color("#ecfdf5"))
			btn.add_theme_color_override("icon_normal_color", Color.WHITE)
			btn.add_theme_color_override("icon_hover_color", Color(1.08, 1.08, 1.08))
		elif not locked_by_prereq:
			btn.add_theme_color_override("font_disabled_color", Color("#fbbf24"))
			btn.add_theme_color_override("icon_disabled_color", Color(0.90, 0.86, 0.76, 0.80))
		else:
			btn.add_theme_color_override("font_disabled_color", Color("#64748b"))
			btn.add_theme_color_override("icon_disabled_color", Color(0.45, 0.50, 0.58, 0.45))

		if locked_by_prereq:
			btn.tooltip_text = reason
		elif is_head:
			var pct2 := clampi(int(round(float(head.get("progress", 0.0)) / maxf(0.01, float(head.get("build_time", bt))) * 100.0)), 0, 99)
			var rem2 := _relay_real_seconds(str(uid), maxf(0.0, float(head.get("build_time", bt)) - float(head.get("progress", 0.0))))
			btn.tooltip_text = "正在后方生产 %s（进度 %d%% · 剩余约 %.1fs · 队列 %d · 总价 $%d）\n左键追加排队 · 右键取消并全额退还已扣费用" % [nm, pct2, rem2, q_cnt, cost]
		elif q_cnt > 0:
			btn.tooltip_text = "%s 已排队 ×%d（单价 $%d · 耗时约 %.1fs）\n左键追加排队 · 右键取消队尾订单" % [nm, q_cnt, cost, real_bt]
		elif can_buy:
			btn.tooltip_text = "点击开始后方范围建造 %s（造价 $%d · 建造耗时约 %.1fs · 随进度分期扣款 · 右键取消）" % [nm, cost, real_bt]
		else:
			btn.tooltip_text = "军费不足（需 $%d，当前 $%d · 建造耗时约 %.1fs）" % [cost, cur_funds, real_bt]
	if text_changed:
		_layout_hud_bars.call_deferred()

## 在战区内通过后方基地/兵营/车厂覆盖范围下单造兵（遵循原版红警建造时间与分期扣款，建完投放进场！）
func spawn_relay_unit(uid: String) -> Dictionary:
	if not is_instance_valid(world) or _suspended or _exiting:
		return {"ok": false, "reason": "当前不在活跃战区"}
	if not bool(_coverage.get("can_recruit", false)):
		return {"ok": false, "reason": "当前战区超出后方基地/兵营/战车工厂覆盖范围"}
	var entry: Dictionary = {}
	for row: Dictionary in _recruit_catalog:
		if str(row.get("id", "")) == uid:
			entry = row
			break
	if entry.is_empty():
		return {"ok": false, "reason": "不支持的增援兵种：%s" % uid}
	var reason := str(entry.get("reason", ""))
	if (not bool(entry.get("ok", false))) and (not reason.begins_with("军费不足")):
		return {"ok": false, "reason": reason}
	var cat := "infantry" if str(entry.get("cat", "vehicle")) == "infantry" else "vehicle"
	var line: Array = _relay_queues.get(cat, [])
	if line.size() >= MAX_RELAY_QUEUE_PER_LINE:
		return {"ok": false, "reason": "后方%s生产队列已满（上限 %d）" % ["步兵" if cat == "infantry" else "载具", MAX_RELAY_QUEUE_PER_LINE]}
	var cost := _relay_unit_cost(uid, int(entry.get("cost", 500)))
	if not GM.infinite_funds and line.is_empty() and float(world.funds) + 0.001 < float(cost):
		return {"ok": false, "reason": "军费不足（需 $%d）" % cost}
	if not GM.infinite_funds and not line.is_empty() and float(world.funds) < 1.0:
		return {"ok": false, "reason": "军费不足，无法继续排队（需 $%d）" % cost}

	var bt := _relay_unit_build_time(uid)
	var real_bt := _relay_real_seconds(uid, bt)
	var was_empty := line.is_empty()
	line.append({
		"id": uid,
		"name": str(entry.get("name", uid)),
		"cat": cat,
		"cost": float(cost),
		"build_time": bt,
		"progress": 0.0,
		"paid": 0.0,
		"stalled": false
	})
	_relay_queues[cat] = line
	if was_empty:
		Ra2Sfx.play_player_eva(world, "EVA_Training" if cat == "infantry" else "EVA_Building", 500)
	_refresh_relay_buttons()
	return {
		"ok": true,
		"queued": true,
		"unit_id": uid,
		"cost": cost,
		"build_time": bt,
		"real_seconds": real_bt,
		"queue_count": relay_queue_count(uid),
		"message": "📡 后方范围直造已排产：%s（耗时约 %.1fs · 造价 $%d · 右键可取消）" % [str(entry.get("name", uid)), real_bt, cost]
	}

## 右键取消指定兵种队尾 1 个范围直造订单，并全额退还该订单已扣除的费用
func cancel_relay_unit(uid: String) -> Dictionary:
	if not is_instance_valid(world) or _suspended or _exiting:
		return {"ok": false, "reason": "当前不在活跃战区"}
	for line_key in ["infantry", "vehicle"]:
		var line: Array = _relay_queues.get(line_key, [])
		for i in range(line.size() - 1, -1, -1):
			var job: Dictionary = line[i]
			if str(job.get("id", "")) == uid:
				var refunded := maxf(0.0, float(job.get("paid", 0.0)))
				if refunded > 0.0:
					world.funds = float(world.funds) + refunded
				var nm := str(job.get("name", uid))
				line.remove_at(i)
				Ra2Sfx.play_player_eva(world, "EVA_Canceled", 400)
				_last_funds_ui = int(floor(float(world.funds)))
				_refresh_relay_buttons()
				return {
					"ok": true,
					"unit_id": uid,
					"refunded": refunded,
					"message": "已取消后方直造 %s（退还 $%d）" % [nm, int(round(refunded))]
				}
	return {"ok": false, "reason": "队列中无该兵种"}

## 按原版红警建造速率与分期扣款推进步兵/载具两条范围直造产线；返回本步完工投放数量
func tick_relay_queues(delta: float) -> int:
	if _suspended or _exiting or not is_instance_valid(world) or delta <= 0.0:
		return 0
	if get_tree().paused or bool(world.ended):
		return 0
	var spawned := 0
	for line_key in ["infantry", "vehicle"]:
		var line: Array = _relay_queues.get(line_key, [])
		if line.is_empty():
			continue
		var job: Dictionary = line[0]
		var uid := str(job.get("id", ""))
		var ud := GameData.get_unit(uid)
		var bt := maxf(0.1, float(job.get("build_time", 8.0)))
		var ucost := maxf(0.0, float(job.get("cost", 500.0)))
		var rate: float = (bt / GM.FAST_BUILD_SECONDS) if GM.no_build_time else BattleClock.production_scale(ud)
		var step := minf(maxf(0.0, delta * rate), maxf(0.0, bt - float(job.get("progress", 0.0))))
		var need := minf(ucost / bt * step, maxf(0.0, ucost - float(job.get("paid", 0.0))))
		var pay := need if GM.infinite_funds else minf(need, maxf(0.0, float(world.funds)))
		if pay > 0.0 and not GM.infinite_funds:
			world.funds = maxf(0.0, float(world.funds) - pay)
		job["paid"] = float(job.get("paid", 0.0)) + pay
		if need > 0.0001:
			var frac := pay / need
			job["stalled"] = frac < 0.05
			step *= frac
		else:
			job["stalled"] = false
		job["progress"] = float(job.get("progress", 0.0)) + step

		if float(job.get("progress", 0.0)) >= bt - 0.0001 and (GM.infinite_funds or float(job.get("paid", 0.0)) >= ucost - 0.01):
			if _deploy_completed_relay_unit(job):
				line.remove_at(0)
				spawned += 1
			else:
				# 出生点暂时受阻，下一帧重试投放（不丢单不重扣）
				job["progress"] = bt
	return spawned

func _deploy_completed_relay_unit(job: Dictionary) -> bool:
	var uid := str(job.get("id", ""))
	var anchor := relay_spawn_origin()
	var rng_ang := float(Time.get_ticks_msec() % 360) * (PI / 180.0)
	var drop_pos := _find_land_pos(anchor + Vector2(cos(rng_ang), sin(rng_ang)) * 58.0)
	var u = world.spawn_unit(uid, "ally", drop_pos)
	if not is_instance_valid(u):
		return false
	var vet_rk := int(_buff_mods.get("recruit_vet_rank", 0))
	if vet_rk > 0 and u.has_method("_grant_veteran"):
		u._grant_veteran(vet_rk, false)
	_apply_hero_and_buffs_to_unit(u, {})
	if world.fog != null and world.fog.has_method("rebuild"):
		world.fog.rebuild()
	Ra2Sfx.play("UnitReady", Vector2.INF)
	Events.emit_message("📡 后方范围直造完成：%s 已投放至建造出生点！" % str(job.get("name", uid)), Color("#4ade80"))
	return true

func _clear_side_entities(side: String) -> void:
	for b in world.buildings.duplicate():
		if is_instance_valid(b) and str(b.side) == side:
			world.buildings.erase(b)
			b.queue_free()
	for u in world.units.duplicate():
		if is_instance_valid(u) and str(u.side) == side:
			world.units.erase(u)
			u.queue_free()

func _clear_all_hostile_entities_only() -> void:
	for b in world.buildings.duplicate():
		if is_instance_valid(b) and _is_hostile_side(str(b.side)):
			world.buildings.erase(b)
			b.queue_free()
	for u in world.units.duplicate():
		if is_instance_valid(u) and _is_hostile_side(str(u.side)):
			world.units.erase(u)
			u.queue_free()

func _clear_all_hostile_entities_and_ai() -> void:
	_clear_all_hostile_entities_only()
	if world.skirmish_ai != null:
		world.skirmish_ai.set_process(false)
		world.skirmish_ai.set_physics_process(false)
	if "house_ai" in world and world.house_ai is Dictionary:
		for k in world.house_ai:
			var hai = world.house_ai[k]
			if hai is Node:
				hai.set_process(false)
				hai.set_physics_process(false)

func _clamp_world_pos(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 90.0, world.map_size - 90.0), clampf(p.y, 90.0, world.map_size - 90.0))

func _find_land_pos(desired: Vector2) -> Vector2:
	var base := _clamp_world_pos(desired)
	if not world.in_water_world(base) and (world.path_service == null or not world.path_service.is_blocked(base)):
		return base
	for r_step in range(1, 7):
		var rad := float(r_step) * 48.0
		for k in 12:
			var a := float(k) * (TAU / 12.0)
			var cand := _clamp_world_pos(base + Vector2(cos(a), sin(a)) * rad)
			if not world.in_water_world(cand) and (world.path_service == null or not world.path_service.is_blocked(cand)):
				return cand
	return base

func _place_exact_or_near(bid: String, side: String, desired: Vector2):
	var clamped := _clamp_world_pos(desired)
	var b = world._place_building(bid, side, clamped, true, false)
	if is_instance_valid(b):
		return b
	var site: Vector2 = NativeMaps.find_base_site(world, clamped, bid) if NativeMaps.has(world.map_layout()) else clamped
	return world._place_building(bid, side, site if site.is_finite() else clamped, true, false)

func _set_buff_mods(mods: Dictionary) -> void:
	_buff_mods = mods.duplicate(true) if mods is Dictionary else {}
	var atk := float(_buff_mods.get("atk_mult", 1.0))
	var hp := float(_buff_mods.get("hp_mult", 1.0))
	var spd := float(_buff_mods.get("speed_mult", 1.0))
	var fr := float(_buff_mods.get("fire_rate_mult", 1.0))
	var rng := float(_buff_mods.get("range_mult", 1.0))
	var sh := float(_buff_mods.get("entry_shield_ratio", 0.0))
	if absf(atk - 1.0) < 0.001 and absf(hp - 1.0) < 0.001 and absf(spd - 1.0) < 0.001 and absf(fr - 1.0) < 0.001 and absf(rng - 1.0) < 0.001 and sh <= 0.001:
		_buff_sig = ""
	else:
		_buff_sig = "%.3f|%.3f|%.3f|%.3f|%.3f|%.3f" % [atk, hp, spd, fr, rng, sh]

## 显式晋升大世界地图事件招募的英雄单位 + 无重复叠加应用 SLG 战术 Buff 牌加成
func _apply_hero_and_buffs_to_unit(u, urow: Dictionary = {}) -> void:
	if not is_instance_valid(u) or not is_instance_valid(world) or str(u.side) != "ally":
		return
	var hid := str(urow.get("hero", ""))
	if not hid.is_empty() and str(u.special.get("academy_hero", "")).is_empty():
		MetaProgress.Academy.promote(MetaProgress, world, hid, u, null, true)
	if _buff_sig.is_empty():
		return
	if str(u.special.get("grand_buff_sig", "")) == _buff_sig:
		return
	var prev: Dictionary = u.special.get("grand_buff_applied", {"atk": 1.0, "hp": 1.0, "spd": 1.0, "rng": 1.0})
	var new_atk := float(_buff_mods.get("atk_mult", 1.0))
	var new_hp := float(_buff_mods.get("hp_mult", 1.0))
	var new_spd := float(_buff_mods.get("speed_mult", 1.0))
	var new_fr := float(_buff_mods.get("fire_rate_mult", 1.0))
	var new_rng := float(_buff_mods.get("range_mult", 1.0))

	var hp_ratio := clampf(float(u.hp) / maxf(1.0, float(u.max_hp)), 0.05, 1.0)
	u._base_atk = float(u._base_atk) * (new_atk / maxf(0.1, float(prev.get("atk", 1.0))))
	u._base_max_hp = float(u._base_max_hp) * (new_hp / maxf(0.1, float(prev.get("hp", 1.0))))
	u._base_speed = float(u._base_speed) * (new_spd / maxf(0.1, float(prev.get("spd", 1.0))))
	if float(u.attack_range) > 1.0:
		u.attack_range = float(u.attack_range) * (new_rng / maxf(0.1, float(prev.get("rng", 1.0))))
	if new_fr > 1.001 and u.has_method("add_buff"):
		u.add_buff("fire_rate", 99999.0, new_fr - 1.0, "SLG 装填超频")
	if u.has_method("_recompute_bonuses"):
		u._recompute_bonuses()
	if u.has_method("_refresh_weapon_derived"):
		u._refresh_weapon_derived()
	u.hp = u.max_hp if bool(_buff_mods.get("entry_heal_full", false)) else clampf(u.max_hp * hp_ratio, 5.0, u.max_hp)

	var shield_r := float(_buff_mods.get("entry_shield_ratio", 0.0))
	if shield_r > 0.001 and not bool(u.special.get("grand_entry_shield_given", false)):
		u.special["expedition_shield"] = maxf(float(u.special.get("expedition_shield", 0.0)), float(u.max_hp) * shield_r)
		u.special["grand_entry_shield_given"] = true

	u.special["grand_buff_applied"] = {"atk": new_atk, "hp": new_hp, "spd": new_spd, "rng": new_rng}
	u.special["grand_buff_sig"] = _buff_sig

func _apply_buffs_to_all_ally_units() -> void:
	if not is_instance_valid(world) or _buff_sig.is_empty():
		return
	for u in world.units:
		if is_instance_valid(u) and not u._dead and u.hp > 0.0 and str(u.side) == "ally":
			if str(u.special.get("grand_buff_sig", "")) != _buff_sig:
				_apply_hero_and_buffs_to_unit(u, {})
