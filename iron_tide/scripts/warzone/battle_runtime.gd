extends Node2D
## 《铁潮：战区指挥》RTS 战场运行时：
## 部署跨战保留的真实军团与敌军单位、执行攻坚/守桥/撤离三类胜负条件、支持战术撤退并回写战损。

const Rules = preload("res://scripts/warzone/rules.gd")

const DEFEND_SECONDS := 120.0
const EVACUATE_RADIUS := 240.0

var world
var ctx: Dictionary = {}
var kind: String = "assault"
var elapsed: float = 0.0
var evacuate_point: Vector2 = Vector2.INF
var status_label: Label
var supply_label: Label
var evacuate_btn: Button
var retreat_dialog: ConfirmationDialog
var _tick_acc: float = 0.0

func setup(battle) -> bool:
	world = battle
	ctx = Rules.context()
	if ctx.is_empty():
		return false
	kind = str(ctx.get("kind", "assault"))
	z_index = DepthLayers.ORDER_PREVIEW
	world.mission.name = "战区指挥 · " + str(ctx.get("title", "战区交战"))
	world.allied_state.warzone_active = true
	world.allied_state.warzone_outcome = ""
	world.allied_state.warzone_extracted_uids = []

	var cut := str(ctx.get("supply_status", "road")) == "cut"
	if cut or kind == "evacuate":
		world.funds = 0.0
		Events.funds_changed.emit(world.funds)

	# 清理遭遇战默认生成的通用初始非矿车步兵/载具，确保开局部队与大地图编制一致
	for u in world.units.duplicate():
		if not world.actor_alive(u):
			continue
		if u.is_harvester:
			if cut or kind == "evacuate":
				u.queue_free()
			continue
		if u.side in ["ally", "enemy"]:
			u.queue_free()

	# 1) 部署我方军团真实单位（精确恢复血量、老兵等级与击杀经验）
	var ally_origin: Vector2 = world.path_service.ground_near_base(world.player_start())
	if not ally_origin.is_finite():
		ally_origin = world.player_start()
	var p_units: Array = ctx.get("player_units", [])
	for i in p_units.size():
		var row: Dictionary = p_units[i]
		var pos := _find_spawn_spot(ally_origin, i, str(row.get("id", "E1")))
		var unit = world.spawn_unit(str(row.get("id", "E1")), "ally", pos)
		if unit == null:
			continue
		unit.special[Rules.MEMBER_TAG] = true
		unit.special[Rules.UID_TAG] = str(row.get("uid", "p_%d" % i))
		var rank := clampi(int(row.get("rank", 0)), 0, 2)
		if rank > 0:
			unit._grant_veteran(rank, false)
		unit._vet_kills = float(row.get("xp", 0.0))
		if bool(ctx.get("airfield_bonus", false)):
			unit.bonuses.attack_bonus *= 1.10
		unit.hp = clampf(unit.max_hp * clampf(float(row.get("hp", 1.0)), 0.08, 1.0), 1.0, unit.max_hp)

	# 2) 部署敌军真实编制（精确血量，不凭空刷兵）
	var enemy_origin: Vector2 = world.path_service.ground_near_base(world.enemy_base_center)
	if not enemy_origin.is_finite():
		enemy_origin = world.enemy_base_center
	var e_units: Array = ctx.get("enemy_units", [])
	var spawned_enemies: Array = []
	for i in e_units.size():
		var row: Dictionary = e_units[i]
		var pos := _find_spawn_spot(enemy_origin, i, str(row.get("id", "E2")))
		var unit = world.spawn_unit(str(row.get("id", "E2")), "enemy", pos)
		if unit == null:
			continue
		unit.special[Rules.ENEMY_TAG] = true
		unit.special[Rules.UID_TAG] = str(row.get("uid", "e_%d" % i))
		unit.special.warzone_force_id = str(row.get("force_id", ""))
		var rank := clampi(int(row.get("rank", 0)), 0, 2)
		if rank > 0:
			unit._grant_veteran(rank, false)
		unit._vet_kills = float(row.get("xp", 0.0))
		unit.hp = clampf(unit.max_hp * clampf(float(row.get("hp", 1.0)), 0.08, 1.0), 1.0, unit.max_hp)
		spawned_enemies.append(unit)

	# 3) 按战斗类型设置目标与初始敌军行为
	match kind:
		"assault":
			var target_b = _primary_building("enemy")
			if target_b != null:
				target_b.special.warzone_target = "enemy_hq"
		"defend_bridge":
			var ally_b = _primary_building("ally")
			if ally_b != null:
				ally_b.special.warzone_target = "ally_hq"
			var goal: Vector2 = ally_b.position if ally_b != null else ally_origin
			for eu in spawned_enemies:
				eu.order_move(goal, true)
		"evacuate":
			# 撤离区设在远离敌军的己方侧后方
			var away_dir := (ally_origin - enemy_origin).normalized()
			if away_dir.length_squared() < 0.01:
				away_dir = Vector2(-1.0, 0.5).normalized()
			var desired := ally_origin + away_dir * 320.0
			evacuate_point = world.path_service.nearest_reachable(desired, ally_origin, false, 48)
			if not evacuate_point.is_finite():
				evacuate_point = ally_origin
			for eu in spawned_enemies:
				eu.order_move(ally_origin, true)

	if cut:
		Events.emit_message("补给已切断：无法在前线生产新单位，临时生产也不会带回战区大地图。", UiKit.COL_WARN)
	else:
		Events.emit_message("战区交战开始：仅带有军团编制的部队会在战后保留血量与军衔，临时造兵默认不带出。", UiKit.COL_GOLD)

	queue_redraw()
	return true

func install_hud(layer: CanvasLayer) -> void:
	var panel := UiKit.make_panel(UiKit.COL_PANEL, UiKit.COL_GOLD, 6, 2, 10)
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.offset_left = 12
	panel.offset_top = 56
	panel.custom_minimum_size = Vector2(330, 0)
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
	retreat_btn.tooltip_text = "主动结束本场交战并带走当前存活的军团单位返回安全节点，不等于战役失败。"
	retreat_btn.pressed.connect(_ask_retreat)
	btn_row.add_child(retreat_btn)

	retreat_dialog = ConfirmationDialog.new()
	retreat_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	retreat_dialog.title = "确认战术撤退"
	retreat_dialog.dialog_text = "立即率领当前战场上存活的军团单位撤离（承受 10% 殿后损耗）并返回安全节点？\n\n主动撤退不会导致战区战役失败，真实战损与敌军残血均会保留到下一回合。"
	retreat_dialog.confirmed.connect(func(): finish("evacuated"))
	layer.add_child(retreat_dialog)

	_refresh_hud()

func _process(delta: float) -> void:
	if not is_instance_valid(world) or world.ended or world.paused:
		return
	_tick_acc += delta
	if _tick_acc < 0.25:
		return
	var step := _tick_acc
	_tick_acc = 0.0
	elapsed += step
	_evaluate_objectives()
	_refresh_hud()
	queue_redraw()

func _evaluate_objectives() -> void:
	if world.ended:
		return
	var allies := alive_member_units()
	var enemies := alive_enemy_units()

	if allies.is_empty():
		finish("defeat")
		return

	match kind:
		"assault":
			var target_b = _tagged_building("enemy_hq")
			if target_b == null or enemies.is_empty():
				finish("victory")
		"defend_bridge":
			var ally_b = _tagged_building("ally_hq")
			if ally_b == null:
				finish("defeat")
			elif enemies.is_empty() or elapsed >= DEFEND_SECONDS:
				finish("victory")
		"evacuate":
			var inside := units_in_evacuate_zone(allies)
			if inside.size() == allies.size() and not inside.is_empty():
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

func alive_enemy_units() -> Array:
	var result: Array = []
	for u in world.units:
		if world.actor_alive(u) and u.side == "enemy" and u.special.get(Rules.ENEMY_TAG, false):
			result.append(u)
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
			world.center_on(b.position if b != null else world.enemy_base_center)
		"defend_bridge":
			var b = _tagged_building("ally_hq")
			world.center_on(b.position if b != null else world.player_start())
		"evacuate":
			if evacuate_point.is_finite():
				world.center_on(evacuate_point)

func _refresh_hud() -> void:
	if not is_instance_valid(status_label):
		return
	var allies := alive_member_units()
	var enemies := alive_enemy_units()
	var sup_status := str(ctx.get("supply_status", "road"))
	if sup_status == "cut":
		supply_label.text = "补给状态：断供（禁止前线生产 · 仅现存部队作战）"
	elif sup_status == "rail":
		supply_label.text = "补给状态：铁路直通（战后可满血整补）"
	else:
		supply_label.text = "补给状态：公路连通（临时造兵不带出）"

	match kind:
		"assault":
			status_label.text = "攻坚目标：摧毁敌方标记指挥部或歼灭敌军主力\n我方军团存活 %d · 敌军残余 %d" % [allies.size(), enemies.size()]
		"defend_bridge":
			var left := maxi(0, ceili(DEFEND_SECONDS - elapsed))
			status_label.text = "守桥解围：保卫桥头指挥所，坚持 %d 秒或击溃敌军\n我方军团存活 %d · 来袭敌军 %d" % [left, allies.size(), enemies.size()]
		"evacuate":
			var inside := units_in_evacuate_zone(allies)
			status_label.text = "撤离目标：将军团部队移入绿色撤离区\n撤离区内 %d / %d 存活编队" % [inside.size(), allies.size()]
			if is_instance_valid(evacuate_btn):
				evacuate_btn.disabled = inside.is_empty()
				evacuate_btn.text = "确认撤离（%d 编队）" % inside.size()

func minimap_markers() -> Array:
	var markers: Array = []
	if not is_instance_valid(world):
		return markers
	match kind:
		"assault":
			var b = _tagged_building("enemy_hq")
			if b != null:
				markers.append({"key": "wz_enemy_hq", "position": b.global_position, "title": "攻坚目标 · 敌军指挥部", "status": "active"})
		"defend_bridge":
			var b = _tagged_building("ally_hq")
			if b != null:
				markers.append({"key": "wz_ally_hq", "position": b.global_position, "title": "守桥目标 · 桥头指挥所", "status": "active"})
		"evacuate":
			if evacuate_point.is_finite():
				markers.append({"key": "wz_evac", "position": evacuate_point, "title": "撤离区", "status": "done"})
	return markers

func _draw() -> void:
	if not is_instance_valid(world):
		return
	match kind:
		"assault":
			var b = _tagged_building("enemy_hq")
			if b != null:
				_draw_ring(b.position, 110.0, Color.GOLD, "攻坚目标 · 摧毁指挥部")
		"defend_bridge":
			var b = _tagged_building("ally_hq")
			if b != null:
				_draw_ring(b.position, 125.0, Color("#57c3ff"), "守桥防线 · 誓死保卫")
		"evacuate":
			if evacuate_point.is_finite():
				_draw_ring(evacuate_point, EVACUATE_RADIUS, Color("#60eb89"), "绿色撤离区 · 部队进入此处撤出")

func _draw_ring(point: Vector2, radius: float, color: Color, title: String) -> void:
	draw_arc(point, radius, 0.0, TAU, 48, Color(color, 0.9), 4.0)
	draw_circle(point, radius, Color(color, 0.08))
	var canvas := get_global_transform_with_canvas()
	draw_set_transform_matrix(canvas.affine_inverse())
	var pos := canvas * point + Vector2(-78, -28)
	draw_string_outline(ThemeDB.fallback_font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color.BLACK)
	draw_string(ThemeDB.fallback_font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _find_spawn_spot(origin: Vector2, index: int, unit_id: String) -> Vector2:
	var radius := float(GameData.get_unit(unit_id).get("radius", 20))
	for ring in range(1, 14):
		var steps := ring * 8
		for s in steps:
			var angle := TAU * float((s + index * 3) % steps) / float(steps)
			var candidate := origin + Vector2.RIGHT.rotated(angle) * (65.0 + ring * 44.0)
			var point: Vector2 = world.path_service.nearest_reachable(candidate, origin, false, 8)
			if not point.is_finite() or world.path_service.is_blocked(point, false, true):
				continue
			if preload("res://scripts/world/economy_cycle.gd").landing_clear(world, point, radius):
				return point
	return origin

func _primary_building(side: String):
	var fallback = null
	for b in world.buildings:
		if not world.actor_alive(b) or b.side != side:
			continue
		if b.is_hq:
			return b
		if fallback == null:
			fallback = b
	return fallback

func _tagged_building(tag: String):
	for b in world.buildings:
		if world.actor_alive(b) and str(b.special.get("warzone_target", "")) == tag:
			return b
	return null
