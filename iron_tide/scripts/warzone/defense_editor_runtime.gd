extends Node2D
## 《铁潮：战区指挥》实景地图布防编辑器运行时：
## 直接进入节点真实 RTS 地图，自由选址放置/拆除防御工事（含真实模型幽灵、射程预览与 4 段围墙旋转），
## 实时同步战区军费与存档，突发防守战或基地作战时 100% 按精确坐标原样投影落地！

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const Rules = preload("res://scripts/warzone/rules.gd")
const NativeMaps = preload("res://scripts/world/native_maps.gd")
const UnitModelViewScript = preload("res://scripts/warzone/unit_model_view.gd")
const CostIcon = preload("res://scripts/ui/resource_cost_icon.gd")

const ENEMY_EXCLUSION_RADIUS := 380.0
const WALL_SPACING := 40.0

var world
var ctx: Dictionary = {}
var node_id: String = ""
var country: String = WorldMap.FACTION_ALLIED
var ally_hq_pos: Vector2 = Vector2.ZERO
var enemy_hq_pos: Vector2 = Vector2.ZERO
var toward_enemy: Vector2 = Vector2(1.0, 0.0)

var selected_bid: String = ""
var demolish_mode: bool = false
var wall_dir: int = 0
var session_placed_uids: Dictionary = {}  # 本次进图新建的 uid -> true（拆除按 100% 全额退款）
var placed_buildings_by_uid: Dictionary = {}  # uid -> Array[Building]

var _ui_root: Control
var _funds_label: Label
var _count_label: Label
var _mode_label: Label
var _dock_row: HBoxContainer
var _rotate_btn: Button
var _demolish_btn: Button
var _card_buttons: Dictionary = {}
var _anim_t: float = 0.0
var _exiting: bool = false

func setup(battle) -> bool:
	world = battle
	ctx = Rules.editor_context()
	if ctx.is_empty():
		return false
	node_id = str(ctx.get("node", ""))
	country = str(ctx.get("country", WorldMap.FACTION_ALLIED))
	if node_id.is_empty() or not Warzone.has_active_save():
		return false

	z_index = DepthLayers.ORDER_PREVIEW
	world.mission.name = "实景布防 · " + str(ctx.get("node_name", WorldMap.node_name(node_id)))
	world.funds = float(int(Warzone.state.get("funds", 0)))
	Events.funds_changed.emit(world.funds)

	# 1) 清空遭遇战默认单位和所有敌方建筑（布防编辑不交火、无 AI）
	for u in world.units.duplicate():
		if is_instance_valid(u):
			u.queue_free()
	for b in world.buildings.duplicate():
		if not is_instance_valid(b) or b.is_dead():
			continue
		if b.side == "enemy":
			_remove_world_building(b)

	ally_hq_pos = world.player_start()
	enemy_hq_pos = world.enemy_base_center
	toward_enemy = (enemy_hq_pos - ally_hq_pos).normalized()
	if toward_enemy.length_squared() < 0.01:
		toward_enemy = Vector2(1.0, 0.0)

	# 2) 按与实战完全一致的坐标投影本节点已有基地设施（作为真实地形与占位参照）
	_project_existing_base_facilities()

	# 3) 若节点还有旧 5 扇区快捷布防，自动一次性无缝迁移为实景坐标建筑（免费，且可当场拆除重摆）
	_migrate_and_spawn_existing_defenses()

	if world.path_service != null:
		world.path_service.rebuild_terrain(world._path_blockers(), world.allied_state.get("convoy_roads", []))

	# 4) 绑定战场输入与绘制钩子
	world.warzone_editor_left_click_cb = _on_world_left_click
	world.warzone_editor_right_click_cb = _on_world_right_click
	world.warzone_editor_draw_cb = _on_world_draw
	world.warzone_editor_overlay_cb = _on_world_overlay_draw

	# 5) 镜头自动对准我方防线前沿
	focus_defense_front()
	Events.emit_message("已进入「%s」实景地图布防：点击下方防御建筑直接在地图左键放置，右键取消，X 拆除，R 旋转围墙。" % WorldMap.node_name(node_id), UiKit.COL_GOLD)
	return true

func _project_existing_base_facilities() -> void:
	var has_base := bool(ctx.get("has_base", false))
	var facilities: Array = ctx.get("facilities", [])
	var mine_refineries := int(ctx.get("mine_refineries", 0))
	var hq_bid := WorldMap.hq_building_id(country)
	var ref_bid := WorldMap.facility_rts_bid(country, "refinery")
	var wf_bid := WorldMap.facility_rts_bid(country, "war_factory")
	var rep_bid := WorldMap.facility_rts_bid(country, "repair_bay")
	var def_bid := WorldMap.facility_rts_bid(country, "defense")
	var pow_bid := "NAPOWR" if country == WorldMap.FACTION_SOVIET else "GAPOWR"
	var mr_offsets: Array[Vector2] = [Vector2(-150, 290), Vector2(40, 290)]

	if not has_base and facilities.is_empty():
		for b in world.buildings.duplicate():
			if is_instance_valid(b) and not b.is_dead() and b.side == "ally":
				_remove_world_building(b)
		for mi in mini(mine_refineries, mr_offsets.size()):
			var b_mr = _spawn_base_ref(ref_bid, ally_hq_pos + mr_offsets[mi])
			if b_mr != null:
				b_mr.special["warzone_editor_base"] = true
				b_mr.special[Rules.MINE_REF_TAG] = true
		return

	var has_ref := "refinery" in facilities
	var existing_ref = null
	for b in world.buildings.duplicate():
		if not is_instance_valid(b) or b.is_dead() or b.side != "ally":
			continue
		if str(b.building_id) == hq_bid:
			if has_base:
				b.special["warzone_editor_base"] = true
			else:
				_remove_world_building(b)
		elif str(b.building_id) == ref_bid:
			if has_ref:
				b.special["warzone_editor_base"] = true
				existing_ref = b
			else:
				_remove_world_building(b)
		else:
			_remove_world_building(b)

	if has_ref and existing_ref == null:
		var b_ref = _spawn_base_ref(ref_bid, ally_hq_pos + Vector2(-190, 180))
		if b_ref != null:
			b_ref.special["warzone_editor_base"] = true
	for mi in mini(mine_refineries, mr_offsets.size()):
		var b_mr2 = _spawn_base_ref(ref_bid, ally_hq_pos + mr_offsets[mi])
		if b_mr2 != null:
			b_mr2.special["warzone_editor_base"] = true
			b_mr2.special[Rules.MINE_REF_TAG] = true
	if "war_factory" in facilities:
		var b_wf = _spawn_base_ref(wf_bid, ally_hq_pos + Vector2(190, 170))
		if b_wf != null:
			b_wf.special["warzone_editor_base"] = true
	if "repair_bay" in facilities:
		var b_rep = _spawn_base_ref(rep_bid, ally_hq_pos + Vector2(-180, -150))
		if b_rep != null:
			b_rep.special["warzone_editor_base"] = true

	var extra_offsets := {
		"barracks": Vector2(160, -130),
		"shipyard": Vector2(260, 40),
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
			var b_ex = _spawn_base_ref(WorldMap.facility_rts_bid(country, efid), ally_hq_pos + Vector2(extra_offsets[efid]))
			if b_ex != null:
				b_ex.special["warzone_editor_base"] = true
			if efid in ["radar", "tech_lab", "ore_purifier", "spy_clone", "tactical_sw", "super_weapon"]:
				power_need_extra += 1
	if power_need_extra > 0:
		for pi in power_need_extra:
			var bp = _spawn_base_ref(pow_bid, ally_hq_pos + Vector2(-260 - pi * 70, 95))
			if bp != null:
				bp.special["warzone_editor_base"] = true
	if "defense" in facilities:
		var bp2 = _spawn_base_ref(pow_bid, ally_hq_pos + Vector2(-240, -20))
		if bp2 != null:
			bp2.special["warzone_editor_base"] = true
		var perp := Vector2(-toward_enemy.y, toward_enemy.x)
		for sgn: float in [-1.0, 1.0]:
			var bt = _spawn_base_ref(def_bid, ally_hq_pos + toward_enemy * 240.0 + perp * (115.0 * sgn))
			if bt != null:
				bt.special["warzone_editor_base"] = true

func _migrate_and_spawn_existing_defenses() -> void:
	var slots := Rules.node_defense_slots(Warzone.state, node_id)
	if not slots.is_empty():
		var perp := Vector2(-toward_enemy.y, toward_enemy.x)
		var migrated: Array = []
		for zone_id: String in WorldMap.DEFENSE_ZONE_ORDER:
			var arr = slots.get(zone_id, [])
			if not (arr is Array) or (arr as Array).is_empty():
				continue
			for idx in (arr as Array).size():
				var dbid := str((arr as Array)[idx])
				var lateral := -85.0 if idx == 0 else 85.0
				var desired := ally_hq_pos
				match zone_id:
					"front":  desired = ally_hq_pos + toward_enemy * 310.0 + perp * lateral
					"north":  desired = ally_hq_pos + toward_enemy * 120.0 + perp * (-260.0 - float(idx) * 75.0)
					"south":  desired = ally_hq_pos + toward_enemy * 120.0 + perp * (260.0 + float(idx) * 75.0)
					"center": desired = ally_hq_pos + toward_enemy * 115.0 + perp * lateral
					"rear":   desired = ally_hq_pos - toward_enemy * 190.0 + perp * lateral
				var snapped := _resolve_safe_site(dbid, desired)
				migrated.append({
					"bid": dbid,
					"x": roundf(snapped.x),
					"y": roundf(snapped.y),
					"zone": zone_id,
					"wall_dir": 0
				})
		if not migrated.is_empty():
			Warzone.migrate_slot_defenses_to_placements(node_id, migrated)

	for row_raw in Rules.node_defense_placements(Warzone.state, node_id):
		if row_raw is Dictionary:
			_spawn_defense_entry(row_raw as Dictionary, false)

func _spawn_defense_entry(row: Dictionary, play_sfx: bool) -> Array:
	var uid := str(row.get("uid", ""))
	var dbid := str(row.get("bid", ""))
	var pos := Vector2(float(row.get("x", ally_hq_pos.x)), float(row.get("y", ally_hq_pos.y)))
	var wdir := int(row.get("wall_dir", 0))
	var spawned: Array = []
	if dbid in ["GAWALL", "NAWALL"]:
		var segs := Rules.wall_segment_positions(pos, toward_enemy, wdir, WALL_SPACING)
		for si in segs.size():
			var wp: Vector2 = world.snap_build_pos(segs[si])
			var bw = world._place_building(dbid, "ally", wp, true, play_sfx and si == 0)
			if bw != null:
				bw.special["warzone_editor_def_uid"] = uid
				bw.special["warzone_def_uid"] = uid
				bw.special["warzone_def_bid"] = dbid
				spawned.append(bw)
	else:
		var site := _resolve_safe_site(dbid, pos)
		var bd = world._place_building(dbid, "ally", site, true, play_sfx)
		if bd != null:
			bd.special["warzone_editor_def_uid"] = uid
			bd.special["warzone_def_uid"] = uid
			bd.special["warzone_def_bid"] = dbid
			spawned.append(bd)
	if not uid.is_empty():
		placed_buildings_by_uid[uid] = spawned
	return spawned

func _resolve_safe_site(bid: String, desired: Vector2) -> Vector2:
	var clamped := Vector2(clampf(desired.x, 120.0, world.map_size - 120.0), clampf(desired.y, 120.0, world.map_size - 120.0))
	var snapped: Vector2 = world.snap_build_pos(clamped)
	var bd: Dictionary = GameData.get_building(bid)
	if not bd.is_empty() and world.build_spot_ok(snapped, bd, true, "ally", null, true).get("ok", false):
		return snapped
	var site: Vector2 = NativeMaps.find_base_site(world, snapped, bid) if NativeMaps.has(world.map_layout()) else snapped
	return site if site.is_finite() else snapped

func _spawn_base_ref(bid: String, desired: Vector2):
	var clamped := Vector2(clampf(desired.x, 120.0, world.map_size - 120.0), clampf(desired.y, 120.0, world.map_size - 120.0))
	var site: Vector2 = NativeMaps.find_base_site(world, clamped, bid) if NativeMaps.has(world.map_layout()) else clamped
	if not site.is_finite():
		site = clamped
	return world._place_building(bid, "ally", site, true, false)

func _remove_world_building(b) -> void:
	if not is_instance_valid(b):
		return
	world.buildings.erase(b)
	b.queue_free()
	world.invalidate_building_membership()

func install_hud(layer: CanvasLayer) -> void:
	_ui_root = Control.new()
	_ui_root.name = "WarzoneDefenseEditorHUD"
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(_ui_root)

	# 1) 顶部战术条（左上展开，自动避让右上角小地图）
	var top_panel := UiKit.make_panel(Color(0.04, 0.08, 0.14, 0.94), Color("#38bdf8"), 8, 2, 10)
	top_panel.name = "DefenseEditorTopBar"
	top_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_panel.offset_left = 12
	top_panel.offset_top = 10
	top_panel.offset_right = 880
	top_panel.offset_bottom = 86
	_ui_root.add_child(top_panel)

	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 4)
	top_panel.add_child(top_vb)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 12)
	top_vb.add_child(r1)

	var title := UiKit.make_label("实景地图布防 · %s" % WorldMap.node_name(node_id), 15, Color("#7dd3fc"))
	r1.add_child(title)

	var funds_box := HBoxContainer.new()
	funds_box.add_theme_constant_override("separation", 4)
	var f_ico := TextureRect.new()
	f_ico.texture = CostIcon.texture("credits")
	f_ico.custom_minimum_size = Vector2(18, 18)
	f_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	funds_box.add_child(f_ico)
	_funds_label = UiKit.make_label("", 14, Color("#fde047"))
	funds_box.add_child(_funds_label)
	r1.add_child(funds_box)

	_count_label = UiKit.make_label("", 13, Color("#a7f3d0"))
	r1.add_child(_count_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r1.add_child(sp)

	var focus_btn := UiKit.make_button("定位阵地 (H)", 11)
	focus_btn.tooltip_text = "镜头快速回到我方布防前沿"
	focus_btn.pressed.connect(focus_defense_front)
	r1.add_child(focus_btn)

	var done_btn := UiKit.make_button("✓ 完成布防并返回战区 (Esc)", 12)
	done_btn.name = "DefenseEditorDoneBtn"
	done_btn.add_theme_color_override("font_color", Color("#86efac"))
	done_btn.tooltip_text = "保存所有实景防御坐标并返回战区指挥大地图"
	done_btn.pressed.connect(exit_to_warzone)
	r1.add_child(done_btn)

	_mode_label = UiKit.make_label("", 11, Color("#cbd5e1"))
	top_vb.add_child(_mode_label)

	# 2) 底部居中实景建造坞（带真实模型缩略图与拆除/旋转工具）
	var dock_panel := UiKit.make_panel(Color(0.04, 0.08, 0.14, 0.95), Color("#38bdf8"), 8, 2, 10)
	dock_panel.name = "DefenseEditorDock"
	dock_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock_panel.offset_left = -520
	dock_panel.offset_right = 520
	dock_panel.offset_top = -146
	dock_panel.offset_bottom = -10
	_ui_root.add_child(dock_panel)

	var dock_vb := VBoxContainer.new()
	dock_vb.add_theme_constant_override("separation", 6)
	dock_panel.add_child(dock_vb)

	var dock_head := HBoxContainer.new()
	dock_head.add_theme_constant_override("separation", 8)
	dock_vb.add_child(dock_head)
	dock_head.add_child(UiKit.make_label("选择防御建筑并在地图上直接左键放置（高能防塔开战时自动配属野战电厂）", 11, Color("#93c5fd")))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_head.add_child(sp2)

	_rotate_btn = UiKit.make_button("↻ 旋转围墙方向 (R)", 11)
	_rotate_btn.tooltip_text = "切换 4 段围墙阵的角度（横向拦路 / 45° / 纵向 / 135°）"
	_rotate_btn.pressed.connect(_rotate_wall)
	dock_head.add_child(_rotate_btn)

	_demolish_btn = UiKit.make_button("🔨 拆除防御 (X)", 11)
	_demolish_btn.name = "DefenseEditorDemolishBtn"
	_demolish_btn.tooltip_text = "点击地图上已放置的防御建筑拆除：本次新建退 100%，旧防御退 70%"
	_demolish_btn.pressed.connect(toggle_demolish_mode)
	dock_head.add_child(_demolish_btn)

	_dock_row = HBoxContainer.new()
	_dock_row.add_theme_constant_override("separation", 8)
	_dock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_vb.add_child(_dock_row)

	_refresh_ui()

func _refresh_ui() -> void:
	if not is_instance_valid(_ui_root) or not Warzone.has_active_save():
		return
	var s := Warzone.state
	var funds_now := int(s.get("funds", 0))
	world.funds = float(funds_now)
	var cur_cnt := Rules.node_defense_count(s, node_id)
	var max_cnt := Rules.node_defense_max()
	_funds_label.text = "战区资金 %d" % funds_now
	_count_label.text = "已布防 %d / %d" % [cur_cnt, max_cnt]

	if demolish_mode:
		_mode_label.text = "【拆除模式】左键点击任意已部署防御工事即可拆除（本次新建退 100%，旧防御退 70%）· 右键/Esc 取消"
		_mode_label.add_theme_color_override("font_color", Color("#fca5a5"))
	elif not selected_bid.is_empty():
		var spec := WorldMap.defense_spec(country, selected_bid)
		var extra := " · 按 R 旋转围墙角度" if selected_bid in ["GAWALL", "NAWALL"] else ""
		_mode_label.text = "【正在放置：%s】左键点击绿格放置（可连续放置）· 右键取消%s · 右键拖拽平移 / 滚轮缩放" % [str(spec.get("name", selected_bid)), extra]
		_mode_label.add_theme_color_override("font_color", Color("#86efac"))
	else:
		_mode_label.text = "操作：点下方防御卡片选址放置 · 红色箭头标明敌军主攻来袭方向 · 右键/中键拖图 · 滚轮缩放"
		_mode_label.add_theme_color_override("font_color", Color("#cbd5e1"))

	_rotate_btn.visible = selected_bid in ["GAWALL", "NAWALL"]
	_demolish_btn.add_theme_color_override("font_color", Color("#f87171") if demolish_mode else Color("#e2e8f0"))
	_demolish_btn.text = "🔨 拆除中 (点此退出 · X)" if demolish_mode else "🔨 拆除防御 (X)"

	for ch in _dock_row.get_children():
		ch.queue_free()
	_card_buttons.clear()

	var ally_col := HouseColor.player_color()
	for spec: Dictionary in WorldMap.defense_list(country):
		var dbid := str(spec.id)
		var chk := Warzone.can_place_map_defense(node_id, dbid, s)
		var is_sel := (not demolish_mode) and (selected_bid == dbid)
		var border := Color("#fde047") if is_sel else (Color("#38bdf8") if chk.ok else Color("#334155"))
		var bg := Color(0.11, 0.21, 0.34, 0.98) if is_sel else Color(0.06, 0.11, 0.18, 0.95)
		var card := UiKit.make_panel(bg, border, 6, 2 if is_sel else 1, 6)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(142, 86)
		card.tooltip_text = str(spec.desc) if chk.ok else "%s\n不可建：%s" % [str(spec.desc), str(chk.reason)]
		_dock_row.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		card.add_child(hb)

		var mv := UnitModelViewScript.new()
		mv.custom_minimum_size = Vector2(46, 46)
		mv.setup(dbid, true, ally_col, false, true)
		hb.add_child(mv)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)

		var name_l := UiKit.make_label("%s" % str(spec.name), 11, Color("#fde047") if is_sel else Color.WHITE)
		vb.add_child(name_l)

		var req_t := str(spec.get("req_tech", ""))
		var req_h := int(spec.get("req_hops", 0))
		if not req_t.is_empty():
			var tchk := Rules.tech_coverage_check(s, node_id, req_t, req_h)
			var is_glob := bool(tchk.get("global", false))
			var lbl_t := ("✓ %s[全局]" % str(tchk.tech_name) if is_glob else "✓ %s" % str(tchk.tech_name)) if tchk.ok else ("✗ 需全局「%s」" % str(tchk.tech_name) if is_glob else "✗ 需%s ≤%d跳" % [str(tchk.tech_name), req_h])
			vb.add_child(UiKit.make_label(lbl_t, 9, Color("#86efac") if tchk.ok else Color("#f87171")))
		else:
			vb.add_child(UiKit.make_label("%s · 防力+%.0f" % [str(spec.role), float(spec.power)], 9, UiKit.COL_DIM))

		var btn := UiKit.make_button("已选中 · 资金 %d" % int(spec.cost) if is_sel else "放置 资金 %d" % int(spec.cost), 10)
		btn.name = "DefenseCardBtn_" + dbid
		btn.icon = CostIcon.texture("credits")
		btn.disabled = not chk.ok
		if not chk.ok:
			btn.tooltip_text = str(chk.reason)
		var cap_bid := dbid
		btn.pressed.connect(func(): select_defense_bid(cap_bid))
		vb.add_child(btn)
		_card_buttons[dbid] = btn

func select_defense_bid(bid: String) -> void:
	var chk := Warzone.can_place_map_defense(node_id, bid)
	if not chk.ok:
		Events.emit_message(str(chk.reason), UiKit.COL_WARN)
		return
	demolish_mode = false
	selected_bid = "" if selected_bid == bid else bid
	_refresh_ui()
	world.queue_redraw()

func toggle_demolish_mode() -> void:
	demolish_mode = not demolish_mode
	if demolish_mode:
		selected_bid = ""
	_refresh_ui()
	world.queue_redraw()

func _rotate_wall() -> void:
	wall_dir = posmod(wall_dir + 1, 4)
	world.queue_redraw()

func focus_defense_front() -> void:
	if is_instance_valid(world):
		world.center_on(ally_hq_pos + toward_enemy * 140.0)

func exit_to_warzone() -> void:
	if _exiting:
		return
	_exiting = true
	get_tree().paused = false
	BattleClock.leave_battle()
	BattleRequest.reset()
	get_tree().change_scene_to_file("res://scenes/warzone.tscn")

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var ke := event as InputEventKey
	match ke.keycode:
		KEY_ESCAPE:
			if demolish_mode or not selected_bid.is_empty():
				demolish_mode = false
				selected_bid = ""
				_refresh_ui()
				world.queue_redraw()
			else:
				exit_to_warzone()
			get_viewport().set_input_as_handled()
		KEY_R:
			if selected_bid in ["GAWALL", "NAWALL"]:
				_rotate_wall()
				get_viewport().set_input_as_handled()
		KEY_X:
			toggle_demolish_mode()
			get_viewport().set_input_as_handled()
		KEY_H:
			focus_defense_front()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	_anim_t += delta
	if not selected_bid.is_empty() or demolish_mode:
		world.queue_redraw()
	queue_redraw()

## 校验某世界坐标是否可放置指定防御建筑（含围墙 4 段联动校验与敌军集结禁建区校验）
func check_placement_at(bid: String, world_pos: Vector2) -> Dictionary:
	var rule_chk := Warzone.can_place_map_defense(node_id, bid)
	if not rule_chk.ok:
		return {"ok": false, "reason": str(rule_chk.reason), "snapped": world.snap_build_pos(world_pos), "points": []}
	var bd: Dictionary = GameData.get_building(bid)
	if bd.is_empty():
		return {"ok": false, "reason": "无效的建筑定义", "snapped": world.snap_build_pos(world_pos), "points": []}

	var snapped: Vector2 = world.snap_build_pos(world_pos)
	if bid in ["GAWALL", "NAWALL"]:
		var segs := Rules.wall_segment_positions(snapped, toward_enemy, wall_dir, WALL_SPACING)
		var snapped_pts: Array[Vector2] = []
		for sp in segs:
			var spt: Vector2 = world.snap_build_pos(sp)
			snapped_pts.append(spt)
			if spt.distance_to(enemy_hq_pos) < ENEMY_EXCLUSION_RADIUS:
				return {"ok": false, "reason": "过于靠近敌军集结区，请在己方防线一侧布防", "snapped": snapped, "points": snapped_pts}
			var chk: Dictionary = world.build_spot_ok(spt, bd, true, "ally", null, true)
			if not bool(chk.get("ok", false)):
				return {"ok": false, "reason": str(chk.get("reason", "地形不可建")), "snapped": snapped, "points": snapped_pts}
		return {"ok": true, "reason": "", "snapped": snapped, "points": snapped_pts}

	if snapped.distance_to(enemy_hq_pos) < ENEMY_EXCLUSION_RADIUS:
		return {"ok": false, "reason": "过于靠近敌军集结区，请在己方防线一侧布防", "snapped": snapped, "points": [snapped]}
	var spot: Dictionary = world.build_spot_ok(snapped, bd, true, "ally", null, true)
	if not bool(spot.get("ok", false)):
		return {"ok": false, "reason": str(spot.get("reason", "此处不可建造")), "snapped": snapped, "points": [snapped]}
	return {"ok": true, "reason": "", "snapped": snapped, "points": [snapped]}

## 供点击交互与自动化测试直接调用：在世界坐标放置指定防御建筑
func try_place_at(bid: String, world_pos: Vector2) -> Dictionary:
	var chk := check_placement_at(bid, world_pos)
	if not bool(chk.get("ok", false)):
		Events.emit_message(str(chk.get("reason", "此处无法放置")), UiKit.COL_WARN)
		return {}
	var snapped: Vector2 = chk.snapped
	var zone_id := Rules.classify_defense_zone(snapped, ally_hq_pos, enemy_hq_pos)
	var row := Warzone.place_map_defense(node_id, bid, snapped, zone_id, wall_dir)
	if row.is_empty():
		Events.emit_message(Warzone.error, UiKit.COL_WARN)
		return {}
	var uid := str(row.get("uid", ""))
	session_placed_uids[uid] = true
	_spawn_defense_entry(row, true)
	if world.path_service != null:
		world.path_service.rebuild_terrain(world._path_blockers(), world.allied_state.get("convoy_roads", []))
	var spec := WorldMap.defense_spec(country, bid)
	Events.emit_message("已实景部署「%s」（-%d 资金），开战将按此精确坐标生效！" % [str(spec.get("name", bid)), int(spec.get("cost", 0))], Color("#86efac"))
	# 连续放置：若后续不再满足资金或数量上限则自动退回自由态
	if not Warzone.can_place_map_defense(node_id, bid).ok:
		selected_bid = ""
	_refresh_ui()
	world.queue_redraw()
	return row

## 供点击交互与自动化测试直接调用：拆除指定 uid 的防御工事
func try_demolish_uid(uid: String) -> int:
	if uid.is_empty():
		return -1
	var is_new := session_placed_uids.has(uid)
	var refund := Warzone.remove_map_defense(node_id, uid, is_new)
	if refund < 0:
		Events.emit_message(Warzone.error, UiKit.COL_WARN)
		return -1
	session_placed_uids.erase(uid)
	var group: Array = placed_buildings_by_uid.get(uid, [])
	for b in group:
		_remove_world_building(b)
	placed_buildings_by_uid.erase(uid)
	if world.path_service != null:
		world.path_service.rebuild_terrain(world._path_blockers(), world.allied_state.get("convoy_roads", []))
	Events.emit_message("已拆除防御工事，返还资金 +%d（%s）。" % [refund, "本次新建全额退款" if is_new else "回收 70%"], Color("#fde047"))
	_refresh_ui()
	world.queue_redraw()
	return refund

func _pick_defense_building_at(world_pos: Vector2):
	var best = null
	var best_d := 999999.0
	for b in world.buildings:
		if not is_instance_valid(b) or b.is_dead() or b.side != "ally":
			continue
		var duid := str(b.special.get("warzone_editor_def_uid", ""))
		if duid.is_empty():
			continue
		var poly: PackedVector2Array = world.footprint_of(b)
		if poly.size() >= 3 and Geometry2D.is_point_in_polygon(world_pos - b.global_position, poly):
			return b
		var d: float = b.global_position.distance_to(world_pos)
		if d <= maxf(36.0, float(b.radius) + 12.0) and d < best_d:
			best_d = d
			best = b
	return best

func _on_world_left_click(world_pos: Vector2) -> void:
	if demolish_mode:
		var target = _pick_defense_building_at(world_pos)
		if target != null:
			try_demolish_uid(str(target.special.get("warzone_editor_def_uid", "")))
		else:
			Events.emit_message("请左键点击已部署的防御工事进行拆除（基地主建筑不可在此拆除）。", Color("#94a3b8"))
		return
	if not selected_bid.is_empty():
		try_place_at(selected_bid, world_pos)

func _on_world_right_click(_world_pos: Vector2) -> void:
	if demolish_mode or not selected_bid.is_empty():
		demolish_mode = false
		selected_bid = ""
		_refresh_ui()
		world.queue_redraw()
		Events.emit_message("已取消当前布防工具", Color(0.8, 0.85, 0.9))

func _weapon_range_of(bd: Dictionary) -> float:
	var w = bd.get("weapon", null)
	if w is Dictionary:
		return float((w as Dictionary).get("range", 0.0))
	return 0.0

## 在世界层绘制：放置幽灵 + 绿/红占地格 + 真实射程圆环
func _on_world_draw() -> void:
	if not is_instance_valid(world) or world._pointer_over_ui():
		return
	if selected_bid.is_empty() or demolish_mode:
		return
	var bd: Dictionary = GameData.get_building(selected_bid)
	if bd.is_empty():
		return
	var mpos: Vector2 = world.get_global_mouse_position()
	var chk := check_placement_at(selected_bid, mpos)
	var ok := bool(chk.get("ok", false))
	var col := Color(0.35, 1.0, 0.62) if ok else Color(1.0, 0.38, 0.38)
	var fpoly := Building.placement_poly(bd)

	# 射程预览圈（炮塔类防御）
	var rng := _weapon_range_of(bd)
	if rng > 20.0:
		var snapped: Vector2 = chk.snapped
		world.draw_circle(snapped, rng, Color(col.r, col.g, col.b, 0.07))
		world.draw_arc(snapped, rng, 0.0, TAU, 72, Color(col.r, col.g, col.b, 0.62), 2.2)

	var pts: Array = chk.get("points", [])
	if pts.is_empty():
		pts = [chk.snapped]
	for pt in pts:
		var p: Vector2 = pt
		world._fill_world_poly(fpoly, p, Color(col.r, col.g, col.b, 0.24))
		world._queue_build_ghost(bd, p, ok)
		world._draw_world_poly(fpoly, p, col, 2.5)
		var frect := Placement.aabb(fpoly, p)
		var cl := minf(minf(frect.size.x, frect.size.y) * 0.35, 20.0)
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var corner := frect.get_center() + Vector2(c.x * frect.size.x * 0.5, c.y * frect.size.y * 0.5)
			world.draw_line(corner, corner + Vector2(-c.x * cl, 0.0), col, 3.0)
			world.draw_line(corner, corner + Vector2(0.0, -c.y * cl), col, 3.0)
	var center_p: Vector2 = chk.snapped
	world.draw_line(center_p - Vector2(9, 0), center_p + Vector2(9, 0), col, 1.5)
	world.draw_line(center_p - Vector2(0, 9), center_p + Vector2(0, 9), col, 1.5)

## 在 hp_overlay 层绘制清晰的屏幕水平字幕（建筑放置提示 / 拆除退款提示 / 敌军来袭方向标）
func _on_world_overlay_draw() -> void:
	if not is_instance_valid(world):
		return
	if not world._pointer_over_ui():
		var mpos: Vector2 = world.get_global_mouse_position()
		if not selected_bid.is_empty() and not demolish_mode:
			var bd: Dictionary = GameData.get_building(selected_bid)
			if not bd.is_empty():
				var chk := check_placement_at(selected_bid, mpos)
				var ok := bool(chk.get("ok", false))
				var col := Color(0.45, 1.0, 0.65) if ok else Color(1.0, 0.45, 0.42)
				var spec := WorldMap.defense_spec(country, selected_bid)
				var tip := "%s（资金 %d）· %s" % [str(spec.get("name", selected_bid)), int(spec.get("cost", 0)), "左键放置" if ok else str(chk.reason)]
				if selected_bid in ["GAWALL", "NAWALL"]:
					tip += " · R 旋转"
				world._draw_build_caption(chk.snapped, Building.placement_poly(bd), tip, col)
		elif demolish_mode:
			var hover = _pick_defense_building_at(mpos)
			if hover != null:
				var duid := str(hover.special.get("warzone_editor_def_uid", ""))
				var dbid := str(hover.special.get("warzone_def_bid", hover.building_id))
				var spec := WorldMap.defense_spec(country, dbid)
				var is_new := session_placed_uids.has(duid)
				var refund := int(round(float(spec.get("cost", 120)) * (1.0 if is_new else WorldMap.MCV_PACK_REFUND_RATE)))
				var cap := "点击拆除「%s」· 返还资金 +%d（%s）" % [str(spec.get("name", dbid)), refund, "全额" if is_new else "70%"]
				world._draw_build_caption(hover.global_position, world.footprint_of(hover), cap, Color("#f87171"))

## 本节点世界绘制：敌军集结禁建区 + 敌军主攻方向动态箭头 + 已布防微光高亮框
func _draw() -> void:
	if not is_instance_valid(world):
		return
	# 1) 敌军集结禁建区与来袭主攻方向箭头
	draw_circle(enemy_hq_pos, ENEMY_EXCLUSION_RADIUS, Color(0.95, 0.25, 0.25, 0.08))
	draw_arc(enemy_hq_pos, ENEMY_EXCLUSION_RADIUS, 0.0, TAU, 56, Color(1.0, 0.36, 0.36, 0.55), 3.0)
	draw_string(ThemeDB.fallback_font, enemy_hq_pos + Vector2(-62, -12), "敌军来袭集结区（禁建）", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#fca5a5"))

	var attack_dir := (ally_hq_pos - enemy_hq_pos).normalized()
	if attack_dir.length_squared() >= 0.01:
		var perp := Vector2(-attack_dir.y, attack_dir.x)
		var dist := enemy_hq_pos.distance_to(ally_hq_pos)
		var start_p := enemy_hq_pos + attack_dir * (ENEMY_EXCLUSION_RADIUS + 20.0)
		var end_p := ally_hq_pos - attack_dir * 220.0
		if dist > ENEMY_EXCLUSION_RADIUS + 280.0:
			draw_line(start_p, end_p, Color(1.0, 0.35, 0.35, 0.38), 4.0)
			# 动态流光箭头指示敌军主攻方向
			for k in 3:
				var phase := fmod(_anim_t * 0.38 + float(k) / 3.0, 1.0)
				var ap := start_p.lerp(end_p, phase)
				var tip := ap + attack_dir * 26.0
				var left := ap - attack_dir * 12.0 + perp * 18.0
				var right := ap - attack_dir * 12.0 - perp * 18.0
				draw_colored_polygon(PackedVector2Array([tip, left, right]), Color(1.0, 0.38, 0.32, 0.72 * (1.0 - absf(phase - 0.5) * 1.4)))

	# 2) 已部署防御工事脚下高亮标记（拆除模式悬停时变红）
	var hover_uid := ""
	if demolish_mode and not world._pointer_over_ui():
		var hv = _pick_defense_building_at(world.get_global_mouse_position())
		if hv != null:
			hover_uid = str(hv.special.get("warzone_editor_def_uid", ""))

	for uid: String in placed_buildings_by_uid:
		var is_hover := (not hover_uid.is_empty()) and (uid == hover_uid)
		var col := Color("#f87171") if is_hover else Color(0.22, 0.85, 0.98, 0.72)
		for b in placed_buildings_by_uid[uid]:
			if not is_instance_valid(b) or b.is_dead():
				continue
			var poly: PackedVector2Array = world.footprint_of(b)
			if poly.size() >= 3:
				var pts := PackedVector2Array()
				for p in poly:
					pts.append(p + b.global_position)
				pts.append(pts[0])
				draw_polyline(pts, col, 3.0 if is_hover else 2.0, true)

func minimap_markers() -> Array:
	return [
		{"position": ally_hq_pos, "status": "base", "title": "我方防守阵地", "color": Color("#67c8ff")},
		{"position": enemy_hq_pos, "status": "active", "title": "敌军来袭方向", "optional": true, "color": Color("#ff5b5b")}
	]
