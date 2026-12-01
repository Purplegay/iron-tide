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

static var active_payload: Dictionary = {}
static var exit_callback: Callable = Callable()

var world
var sector_id: String = ""
var _initial_ally_b: int = 0
var _initial_ally_u: int = 0
var _initial_enemy_total: int = 0
var _exiting: bool = false
var _suspended: bool = false
var _liberated_notified: bool = false
var _status_label: Label = null
var _zoom_hint_label: Label = null
var _hud_panel: PanelContainer = null
var _spawned_airdrop_mcvs: int = 0
var _spawned_raid_enemies: int = 0
var _injected_raid_ids: Dictionary = {}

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
	var sec: Dictionary = active_payload.get("sector_state", {})
	var has_snap := bool(sec.get("has_snapshot", false))
	var is_lib := bool(sec.get("liberated", false))
	var country := str(active_payload.get("country", WorldGrid.FACTION_ALLIED))
	var enemy_country := str(active_payload.get("enemy_country", WorldGrid.FACTION_SOVIET))
	var army_units: Array = active_payload.get("army_units", [])
	var pending_mcvs := int(active_payload.get("pending_airdrop_mcvs", 0))
	var orbital_weakened := bool(active_payload.get("orbital_weakened", false))
	var engaging_raids: Array = active_payload.get("engaging_enemy_armies", [])

	# 1) 同步大世界真实全局军费
	world.funds = float(active_payload.get("funds", 2400))

	# 2) 如果该战区已有历史无损快照，1:1 精确还原上次建造的所有己方建筑与单位！
	var ally_origin := _primary_origin("ally")
	if has_snap:
		_clear_side_entities("ally")
		for brow: Dictionary in sec.get("ally_buildings", []):
			var bpos: Vector2 = brow.get("pos", ally_origin)
			var b = _place_exact_or_near(str(brow.get("id", "GACNST")), "ally", bpos)
			if is_instance_valid(b):
				var hr := clampf(float(brow.get("hp", 1.0)), 0.1, 1.0)
				b.hp = maxf(10.0, b.max_hp * hr)
		if _count_side_buildings("ally") == 0 and pending_mcvs <= 0:
			var mcv_id := "SMCV" if country == WorldGrid.FACTION_SOVIET else "AMCV"
			world.spawn_unit(mcv_id, "ally", _find_land_pos(ally_origin))
		for urow: Dictionary in sec.get("ally_units", []):
			var upos: Vector2 = urow.get("pos", ally_origin)
			var u = world.spawn_unit(str(urow.get("id", "E1")), "ally", _clamp_world_pos(upos))
			if is_instance_valid(u):
				var hr := clampf(float(urow.get("hp", 1.0)), 0.15, 1.0)
				u.hp = maxf(5.0, u.max_hp * hr)
				var rk := clampi(int(urow.get("rank", 0)), 0, 2)
				if rk > 0 and u.has_method("_grant_veteran"):
					u._grant_veteran(rk, false)
	else:
		# 首次进入：保留标准遭遇战初始建造厂，并把大世界调入此战区的编队主力列阵在老家前方！
		var spawned_from_army := 0
		for urow: Dictionary in army_units:
			var ang := float(spawned_from_army) * 0.52
			var rad := 135.0 + float(spawned_from_army / 8) * 58.0
			var offset := Vector2(cos(ang), sin(ang)) * rad
			var pos := _find_land_pos(ally_origin + offset)
			var u = world.spawn_unit(str(urow.get("id", "MTNK")), "ally", pos)
			if is_instance_valid(u):
				var rk := clampi(int(urow.get("rank", 0)), 0, 2)
				if rk > 0 and u.has_method("_grant_veteran"):
					u._grant_veteran(rk, false)
			spawned_from_army += 1

	# 2.5) 场外付费空降的机动基地车（MCV）真实落地在己方主基地前方安全空地！
	_spawned_airdrop_mcvs = 0
	if pending_mcvs > 0:
		var mcv_uid := "SMCV" if country == WorldGrid.FACTION_SOVIET else "AMCV"
		var anchor := _primary_origin("ally")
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

	# 3.6) 若大世界已对该战区发射「轨道轰炸」，重创全场敌方建筑与守军（削血至 55%）
	if orbital_weakened:
		for b in world.buildings:
			if is_instance_valid(b) and b.hp > 0.0 and _is_hostile_side(str(b.side)):
				b.hp = maxf(10.0, float(b.hp) * 0.55)
		for u in world.units:
			if is_instance_valid(u) and u.hp > 0.0 and _is_hostile_side(str(u.side)):
				u.hp = maxf(5.0, float(u.hp) * 0.55)

	if world.has_method("invalidate_building_membership"):
		world.invalidate_building_membership()
	if world.has_method("rebuild_path_grid"):
		world.rebuild_path_grid()

	_initial_ally_b = _count_side_buildings("ally")
	_initial_ally_u = _count_side_units("ally")
	_initial_enemy_total = _count_hostile_total()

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

func install_hud(layer: CanvasLayer) -> void:
	var sdef: Dictionary = active_payload.get("sector_def", {})
	var panel := UiKit.make_panel(Color(0.04, 0.08, 0.14, 0.95), Color("#38bdf8"), 8, 2, 7)
	panel.name = "GrandSectorTopBar"
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = 8
	panel.offset_bottom = 52
	layer.add_child(panel)
	_hud_panel = panel

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var extra_note := ""
	if _spawned_airdrop_mcvs > 0:
		extra_note += " · ✈空降MCV×%d" % _spawned_airdrop_mcvs
	if _spawned_raid_enemies > 0:
		extra_note += " · 🔥敌军突袭×%d" % _spawned_raid_enemies
	var title := "%s [%s]%s" % [str(sdef.get("name", sector_id)), WorldGrid.mode_badge(str(sdef.get("mode", "1v1"))), extra_note]
	_status_label = UiKit.make_label(title, 13, Color("#fca5a5") if _spawned_raid_enemies > 0 else UiKit.COL_GOLD)
	row.add_child(_status_label)

	var back_btn := UiKit.make_button("🗺 退回大世界 (M)", 12)
	back_btn.name = "GrandSectorBackBtn"
	back_btn.add_theme_color_override("font_color", Color("#4ade80"))
	back_btn.tooltip_text = "100% 无损保存当前战区所有建筑与部队并返回 24 战区回合制大世界（也可直接滚轮拉远退回）"
	back_btn.pressed.connect(request_exit_to_world)
	row.add_child(back_btn)

	_zoom_hint_label = UiKit.make_label("滚轮拉远可退回", 11, Color("#93c5fd"))
	row.add_child(_zoom_hint_label)

func _set_tree_canvas_layers_visible(root: Node, vis: bool) -> void:
	if root == null:
		return
	for ch in root.get_children():
		if ch is CanvasLayer:
			(ch as CanvasLayer).visible = vis
		_set_tree_canvas_layers_visible(ch, vis)

## 热驻留挂起：退回大世界时冻结当前真实战区并隐藏其全部 CanvasLayer，不销毁不重载！
func hot_suspend(battle_screen: Node) -> void:
	_suspended = true
	_exiting = false
	if is_instance_valid(world) and is_instance_valid(world.camera):
		world.camera.enabled = false
	if is_instance_valid(battle_screen):
		battle_screen.visible = false
		_set_tree_canvas_layers_visible(battle_screen, false)
		battle_screen.process_mode = Node.PROCESS_MODE_DISABLED
	process_mode = Node.PROCESS_MODE_DISABLED

## 热驻留瞬时恢复：零重加载、零重新建造，原封不动秒回原地图，并增量热注入大世界新增空降 MCV / 分流增援 / 突袭敌军！
func hot_resume(battle_screen: Node, st: Dictionary, on_exit: Callable) -> void:
	exit_callback = on_exit
	_suspended = false
	_exiting = false
	if is_instance_valid(battle_screen):
		battle_screen.process_mode = Node.PROCESS_MODE_INHERIT
		battle_screen.visible = true
		_set_tree_canvas_layers_visible(battle_screen, true)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_instance_valid(world):
		return
	if is_instance_valid(world.camera):
		world.camera.enabled = true
		if world.camera.zoom.x <= 0.52:
			world.camera.zoom = Iso.cam_zoom(0.68)

	var sec: Dictionary = st.get("sectors", {}).get(sector_id, {})
	var country := str(st.get("country", WorldGrid.FACTION_ALLIED))
	var enemy_country := str(st.get("enemy_country", WorldGrid.FACTION_SOVIET))
	world.funds = float(st.get("funds", int(round(world.funds))))

	var dirty_entities := false
	var anchor := _primary_origin("ally")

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

	# 2) 增量热注入大世界刚调入/分流进来的己方新部队
	var pending_inj: Array = sec.get("pending_injected_units", [])
	if not pending_inj.is_empty():
		for idx in pending_inj.size():
			var urow: Dictionary = pending_inj[idx]
			var ang := float(idx) * 0.58
			var rad := 145.0 + float(idx / 8) * 52.0
			var pos := _find_land_pos(anchor + Vector2(cos(ang), sin(ang)) * rad)
			var u = world.spawn_unit(str(urow.get("id", "MTNK")), "ally", pos)
			if is_instance_valid(u):
				dirty_entities = true
		sec["pending_injected_units"] = []

	# 3) 增量热刷出大世界刚杀入本区的敌方跨区突袭纵队
	var engaging_raids := WorldState.enemy_armies_engaging_sector(st, sector_id)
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

	# 4) 若刚在大世界对该区发射了轨道轰炸，直接削弱场上残余敌方 45% 血量
	if bool(sec.get("orbital_weakened", false)):
		for b in world.buildings:
			if is_instance_valid(b) and b.hp > 0.0 and _is_hostile_side(str(b.side)):
				b.hp = maxf(10.0, float(b.hp) * 0.55)
		for u in world.units:
			if is_instance_valid(u) and u.hp > 0.0 and _is_hostile_side(str(u.side)):
				u.hp = maxf(5.0, float(u.hp) * 0.55)
		sec["orbital_weakened"] = false

	_initial_ally_b = _count_side_buildings("ally")
	_initial_ally_u = _count_side_units("ally")
	_initial_enemy_total = _count_hostile_total()

	if dirty_entities and world.fog != null and world.fog.has_method("rebuild"):
		world.fog.rebuild()

func _process(_delta: float) -> void:
	if _suspended or _exiting or not is_instance_valid(world):
		return
	if is_instance_valid(world.camera) and is_instance_valid(_zoom_hint_label):
		var zx := float(world.camera.zoom.x)
		if zx <= 0.48:
			_zoom_hint_label.text = "▲ 再下滚 1 格立刻退回大世界！"
			_zoom_hint_label.add_theme_color_override("font_color", Color("#fde047"))
		elif zx <= 0.58:
			_zoom_hint_label.text = "继续下滚拉远退回大世界..."
			_zoom_hint_label.add_theme_color_override("font_color", Color("#4ade80"))
		else:
			_zoom_hint_label.text = "滚轮拉远 / 按M 退回"
			_zoom_hint_label.add_theme_color_override("font_color", Color("#93c5fd"))

	# 实时检测是否已清光该战区全部敌对势力（含来袭敌军突击群！）
	if not _liberated_notified and _initial_enemy_total > 0:
		if _count_hostile_total() == 0:
			_liberated_notified = true
			if is_instance_valid(_status_label):
				_status_label.text = "★ %s 已解放！（按 M / 拉远退回）" % WorldGrid.sector_name(sector_id)
				_status_label.add_theme_color_override("font_color", Color("#4ade80"))

func _input(event: InputEvent) -> void:
	if _suspended or _exiting or not is_instance_valid(world):
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_M:
			get_viewport().set_input_as_handled()
			request_exit_to_world()
			return
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			# 只要已拉远至最远视距（<=0.48），再往下滚 1 格立刻丝滑退回大世界！
			if is_instance_valid(world.camera) and world.camera.zoom.x <= 0.48:
				get_viewport().set_input_as_handled()
				request_exit_to_world()

func request_exit_to_world() -> void:
	if _exiting:
		return
	_exiting = true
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
		if is_instance_valid(u) and u.hp > 0.0 and _is_hostile_side(str(u.side)):
			n += 1
	return n

func _primary_origin(side: String) -> Vector2:
	for b in world.buildings:
		if is_instance_valid(b) and b.hp > 0.0 and str(b.side) == side:
			return b.global_position
	return Vector2(world.map_size * 0.25, world.map_size * 0.75)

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
