extends Control
## 《铁潮：战区指挥》自动战斗实景演播面板：
## 真实按战前/战后数据驱动双方红警高清单位阵列、3 轮炮火曳光弹道、爆炸火球、受击红闪、血条衰减与阵亡引爆动画。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const UnitModelView = preload("res://scripts/warzone/unit_model_view.gd")

signal finished

const ROUND_DURATION := 0.78
const TOTAL_ROUNDS := 3

var payload: Dictionary = {}
var _elapsed: float = 0.0
var _done: bool = false
var _last_round_triggered: int = -1

var _stage_label: Label
var _momentum_bar: ProgressBar
var _summary_label: Label
var _action_btn: Button
var _arena: Control

var _ally_slots: Array = []   # [{uid, tex, before_hp, after_hp, cur_hp, dead, die_round, flash, recoil, pos}]
var _enemy_slots: Array = []
var _projectiles: Array = []  # [{from, to, t, dur, col, hit_done, target_side, target_idx, dmg}]
var _explosions: Array = []   # [{pos, t, dur, max_r, col}]
var _float_texts: Array = []  # [{pos, t, dur, text, col}]
var _rng := RandomNumberGenerator.new()

func setup(data: Dictionary) -> void:
	payload = data.duplicate(true)
	_rng.seed = int(hash(str(payload.get("title", "")) + str(payload.get("summary", ""))))
	_prepare_slots()
	if is_inside_tree():
		_build_ui()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _ally_slots.is_empty() and not payload.is_empty():
		_prepare_slots()
	_build_ui()

func is_finished() -> bool:
	return _done

func skip_or_confirm() -> void:
	if not _done:
		_finish_immediately()
	else:
		finished.emit()

func _prepare_slots() -> void:
	_ally_slots.clear()
	_enemy_slots.clear()
	var ally_col: Color = payload.get("ally_color", HouseColor.player_color())
	var is_ft := bool(payload.get("is_futuretech", false))
	var enemy_col := Color(WorldMap.FUTURETECH_HEX) if is_ft else Color("#ff5b4a")
	var ally_before: Array = payload.get("ally_units_before", [])
	var ally_after: Array = payload.get("ally_units_after", [])
	var enemy_before: Array = payload.get("enemy_units_before", [])
	var enemy_after: Array = payload.get("enemy_units_after", [])

	_ally_slots = _build_side_slots(ally_before, ally_after, ally_col, 0.375, true)
	_enemy_slots = _build_side_slots(enemy_before, enemy_after, enemy_col, 0.875, false)

func _build_side_slots(before_units: Array, after_units: Array, col: Color, facing: float, apply_skin: bool) -> Array:
	var after_by_uid: Dictionary = {}
	for u: Dictionary in after_units:
		var k := str(u.get("uid", ""))
		if not k.is_empty():
			after_by_uid[k] = float(u.get("hp", 1.0))

	var alive_count_target := after_units.size()
	var dead_indices: Array = []
	var slots: Array = []

	for i in before_units.size():
		var u: Dictionary = before_units[i]
		var uid := str(u.get("id", "MTNK"))
		var uk := str(u.get("uid", ""))
		var b_hp := clampf(float(u.get("hp", 1.0)), 0.05, 1.0)
		var survived := false
		var a_hp := 0.0
		if not uk.is_empty() and after_by_uid.has(uk):
			survived = true
			a_hp = clampf(float(after_by_uid[uk]), 0.05, 1.0)
		elif uk.is_empty() and i < alive_count_target:
			survived = true
			a_hp = clampf(float(after_units[i].get("hp", 0.65)), 0.05, 1.0)
		if not survived:
			dead_indices.append(i)
		slots.append({
			"uid": uid,
			"name": WorldMap.unit_name(uid),
			"tex": UnitModelView.build_sprite3d_texture(uid, false, col, facing, apply_skin),
			"before_hp": b_hp,
			"after_hp": a_hp,
			"cur_hp": b_hp,
			"dead": false,
			"will_die": not survived,
			"die_round": -1,
			"flash": 0.0,
			"recoil": 0.0,
			"pos": Vector2.ZERO
		})

	# 将真实阵亡单位均匀分配到第 0、1、2 轮中逐一引爆
	for k in dead_indices.size():
		var idx: int = int(dead_indices[k])
		var r_idx: int = mini(TOTAL_ROUNDS - 1, int(floor(float(k) * float(TOTAL_ROUNDS) / maxf(1.0, float(dead_indices.size())))))
		slots[idx].die_round = r_idx
	return slots

func _build_ui() -> void:
	for c in get_children():
		c.queue_free()

	var dim := ColorRect.new()
	dim.name = "AutoBattleDim"
	dim.color = Color(0.02, 0.04, 0.08, 0.42)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.name = "AutoBattleCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := UiKit.make_panel(Color(0.05, 0.09, 0.15, 0.96), UiKit.COL_GOLD, 10, 2, 14)
	card.name = "AutoBattleCard"
	card.custom_minimum_size = Vector2(780.0, 476.0)
	center.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	head.add_child(UiKit.make_label("自动战斗实况 · " + str(payload.get("title", "前线交火")), 18, UiKit.COL_GOLD))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_stage_label = UiKit.make_label("首轮火力齐射…", 13, Color("#7dd3fc"))
	head.add_child(_stage_label)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 8)
	col.add_child(bar_row)
	bar_row.add_child(UiKit.make_label("我方：%s (%d)" % [str(payload.get("ally_name", "我军")), _ally_slots.size()], 12, Color("#60a5fa")))
	_momentum_bar = ProgressBar.new()
	_momentum_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_momentum_bar.custom_minimum_size = Vector2(0, 14)
	_momentum_bar.min_value = 0.0
	_momentum_bar.max_value = 100.0
	_momentum_bar.value = 50.0
	_momentum_bar.show_percentage = false
	bar_row.add_child(_momentum_bar)
	bar_row.add_child(UiKit.make_label("敌方：%s (%d)" % [str(payload.get("enemy_name", "敌军")), _enemy_slots.size()], 12, Color("#ff6b6b")))

	# 中央战术交火实景画布
	var arena_frame := UiKit.make_panel(Color(0.03, 0.06, 0.11, 0.98), Color(0.24, 0.42, 0.60), 8, 1, 2)
	arena_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena_frame.custom_minimum_size = Vector2(0, 290)
	col.add_child(arena_frame)

	_arena = Control.new()
	_arena.name = "AutoBattleArena"
	_arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arena.clip_contents = true
	_arena.draw.connect(_draw_arena)
	arena_frame.add_child(_arena)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	col.add_child(foot)
	_summary_label = UiKit.make_label("双方主力已接火，正在实时演算战损…", 12, UiKit.COL_TEXT)
	_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_summary_label)

	_action_btn = UiKit.make_button("跳过动画 (Space)", 13)
	_action_btn.name = "AutoBattleActionBtn"
	_action_btn.custom_minimum_size = Vector2(168, 38)
	_action_btn.pressed.connect(skip_or_confirm)
	foot.add_child(_action_btn)

func _process(delta: float) -> void:
	if _done:
		_update_vfx_only(delta)
		if is_instance_valid(_arena):
			_arena.queue_redraw()
		return

	_elapsed += delta
	var cur_round := mini(TOTAL_ROUNDS - 1, int(floor(_elapsed / ROUND_DURATION)))
	if cur_round > _last_round_triggered:
		_last_round_triggered = cur_round
		_trigger_round_volley(cur_round)

	_update_vfx_only(delta)
	_update_momentum_bar()

	if _elapsed >= ROUND_DURATION * float(TOTAL_ROUNDS) + 0.35:
		_finish_immediately()

	if is_instance_valid(_arena):
		_arena.queue_redraw()

func _trigger_round_volley(round_idx: int) -> void:
	var labels := ["第 1 轮：首轮远程火力齐射…", "第 2 轮：装甲编队突击交锋…", "第 3 轮：决胜火力压制！"]
	if is_instance_valid(_stage_label):
		_stage_label.text = labels[clampi(round_idx, 0, labels.size() - 1)]

	_layout_unit_positions()
	var alive_allies := _alive_indices(_ally_slots)
	var alive_enemies := _alive_indices(_enemy_slots)

	# 1) 我方齐射敌方（优先命中本轮注定阵亡的敌军）
	var ally_targets := _pick_round_targets(_enemy_slots, round_idx, alive_enemies)
	for i in mini(maxi(2, alive_allies.size()), 6):
		if alive_allies.is_empty() or ally_targets.is_empty():
			break
		var src_idx: int = int(alive_allies[i % alive_allies.size()])
		var dst_idx: int = int(ally_targets[i % ally_targets.size()])
		_ally_slots[src_idx].recoil = -9.0
		_spawn_projectile(_ally_slots[src_idx].pos + Vector2(22.0, -4.0), _enemy_slots[dst_idx].pos + Vector2(-14.0, _rng.randf_range(-10.0, 10.0)), Color("#38bdf8"), "enemy", dst_idx, round_idx)

	# 2) 敌方反击我方（优先命中本轮注定阵亡的我军）
	var enemy_targets := _pick_round_targets(_ally_slots, round_idx, alive_allies)
	for i in mini(maxi(2, alive_enemies.size()), 6):
		if alive_enemies.is_empty() or enemy_targets.is_empty():
			break
		var src_idx: int = int(alive_enemies[i % alive_enemies.size()])
		var dst_idx: int = int(enemy_targets[i % enemy_targets.size()])
		_enemy_slots[src_idx].recoil = 9.0
		var e_fire_col := Color("#e0f2fe") if bool(payload.get("is_futuretech", false)) else Color("#ff6b6b")
		_spawn_projectile(_enemy_slots[src_idx].pos + Vector2(-22.0, -4.0), _ally_slots[dst_idx].pos + Vector2(14.0, _rng.randf_range(-10.0, 10.0)), e_fire_col, "ally", dst_idx, round_idx)

func _pick_round_targets(side_slots: Array, round_idx: int, alive_list: Array) -> Array:
	var result: Array = []
	for idx_v in alive_list:
		var idx: int = int(idx_v)
		if int(side_slots[idx].die_round) == round_idx:
			result.append(idx)
	if result.is_empty():
		return alive_list
	return result

func _spawn_projectile(from_p: Vector2, to_p: Vector2, col: Color, target_side: String, target_idx: int, round_idx: int) -> void:
	_projectiles.append({
		"from": from_p,
		"to": to_p,
		"t": -_rng.randf_range(0.0, 0.24),
		"dur": _rng.randf_range(0.26, 0.40),
		"col": col,
		"hit_done": false,
		"target_side": target_side,
		"target_idx": target_idx,
		"round_idx": round_idx
	})

func _update_vfx_only(delta: float) -> void:
	for s: Dictionary in _ally_slots:
		s.flash = maxf(0.0, float(s.flash) - delta * 3.4)
		s.recoil = lerpf(float(s.recoil), 0.0, minf(1.0, delta * 12.0))
	for s: Dictionary in _enemy_slots:
		s.flash = maxf(0.0, float(s.flash) - delta * 3.4)
		s.recoil = lerpf(float(s.recoil), 0.0, minf(1.0, delta * 12.0))

	var keep_proj: Array = []
	for p: Dictionary in _projectiles:
		p.t = float(p.t) + delta
		if float(p.t) >= float(p.dur):
			if not bool(p.hit_done):
				p.hit_done = true
				_on_projectile_hit(p)
		else:
			keep_proj.append(p)
	_projectiles = keep_proj

	var keep_exp: Array = []
	for e: Dictionary in _explosions:
		e.t = float(e.t) + delta
		if float(e.t) < float(e.dur):
			keep_exp.append(e)
	_explosions = keep_exp

	var keep_ft: Array = []
	for f: Dictionary in _float_texts:
		f.t = float(f.t) + delta
		if float(f.t) < float(f.dur):
			keep_ft.append(f)
	_float_texts = keep_ft

func _on_projectile_hit(p: Dictionary) -> void:
	var slots := _ally_slots if str(p.target_side) == "ally" else _enemy_slots
	var idx: int = int(p.target_idx)
	if idx < 0 or idx >= slots.size():
		return
	var s: Dictionary = slots[idx]
	s.flash = 1.0
	var is_kill: bool = bool(s.will_die) and not bool(s.dead) and int(s.die_round) <= int(p.round_idx)
	if is_kill:
		s.dead = true
		s.cur_hp = 0.0
		_explosions.append({"pos": s.pos, "t": 0.0, "dur": 0.52, "max_r": 34.0, "col": Color("#fb923c")})
		_float_texts.append({"pos": s.pos + Vector2(0.0, -24.0), "t": 0.0, "dur": 0.85, "text": "击毁!", "col": Color("#ff6b6b")})
	else:
		var prog := clampf(float(int(p.round_idx) + 1) / float(TOTAL_ROUNDS), 0.33, 1.0)
		var target_hp := lerpf(float(s.before_hp), float(s.after_hp) if not bool(s.will_die) else 0.18, prog)
		var dmg_pct := maxi(4, int(round((float(s.cur_hp) - target_hp) * 100.0)))
		s.cur_hp = minf(float(s.cur_hp), maxf(0.08, target_hp))
		_explosions.append({"pos": Vector2(p.to), "t": 0.0, "dur": 0.30, "max_r": 16.0, "col": Color("#fde047")})
		_float_texts.append({"pos": s.pos + Vector2(_rng.randf_range(-10.0, 10.0), -18.0), "t": 0.0, "dur": 0.62, "text": "-%d%%" % dmg_pct, "col": Color("#fde047")})

func _finish_immediately() -> void:
	_done = true
	for s: Dictionary in _ally_slots:
		if bool(s.will_die):
			if not bool(s.dead):
				_explosions.append({"pos": s.pos, "t": 0.0, "dur": 0.45, "max_r": 28.0, "col": Color("#fb923c")})
			s.dead = true
			s.cur_hp = 0.0
		else:
			s.cur_hp = float(s.after_hp)
	for s: Dictionary in _enemy_slots:
		if bool(s.will_die):
			if not bool(s.dead):
				_explosions.append({"pos": s.pos, "t": 0.0, "dur": 0.45, "max_r": 28.0, "col": Color("#fb923c")})
			s.dead = true
			s.cur_hp = 0.0
		else:
			s.cur_hp = float(s.after_hp)
	_projectiles.clear()
	_update_momentum_bar()

	var outcome := str(payload.get("outcome", "victory"))
	if is_instance_valid(_stage_label):
		if outcome == "victory":
			_stage_label.text = "战果揭晓：我军获胜！"
			_stage_label.add_theme_color_override("font_color", UiKit.COL_OK)
		elif outcome == "evacuated":
			_stage_label.text = "战果揭晓：部队成功撤离"
			_stage_label.add_theme_color_override("font_color", Color("#7dd3fc"))
		else:
			_stage_label.text = "战果揭晓：进攻受挫 / 我军撤回"
			_stage_label.add_theme_color_override("font_color", UiKit.COL_WARN)
	if is_instance_valid(_summary_label):
		_summary_label.text = str(payload.get("summary", "交战已结算，战损已回写大地图。"))
	if is_instance_valid(_action_btn):
		_action_btn.text = "确认战果 (Space)"
		_action_btn.add_theme_color_override("font_color", UiKit.COL_GOLD)

func _update_momentum_bar() -> void:
	if not is_instance_valid(_momentum_bar):
		return
	var ally_hp := 0.0
	for s: Dictionary in _ally_slots:
		ally_hp += float(s.cur_hp)
	var enemy_hp := 0.0
	for s: Dictionary in _enemy_slots:
		enemy_hp += float(s.cur_hp)
	var total := ally_hp + enemy_hp
	_momentum_bar.value = 50.0 if total <= 0.01 else clampf(ally_hp / total * 100.0, 4.0, 96.0)

func _alive_indices(slots: Array) -> Array:
	var out: Array = []
	for i in slots.size():
		if not bool(slots[i].dead):
			out.append(i)
	return out

func _layout_unit_positions() -> void:
	if not is_instance_valid(_arena):
		return
	var sz := _arena.size
	if sz.x < 100.0 or sz.y < 100.0:
		sz = Vector2(740.0, 290.0)
	_layout_side(_ally_slots, Rect2(Vector2(28.0, 28.0), Vector2(sz.x * 0.36, sz.y - 52.0)), false)
	_layout_side(_enemy_slots, Rect2(Vector2(sz.x * 0.64 - 28.0, 28.0), Vector2(sz.x * 0.36, sz.y - 52.0)), true)

func _layout_side(slots: Array, area: Rect2, right_side: bool) -> void:
	var n := slots.size()
	if n == 0:
		return
	var cols := 2 if n > 4 else 1
	var rows := int(ceil(float(n) / float(cols)))
	var cw := area.size.x / float(cols)
	var ch := area.size.y / float(maxi(1, rows))
	for i in n:
		var r := i % rows
		var c := i / rows
		var cx := area.position.x + ((float(cols - 1 - c) + 0.5) * cw if right_side else (float(c) + 0.5) * cw)
		var cy := area.position.y + (float(r) + 0.5) * ch
		slots[i].pos = Vector2(cx, cy)

func _draw_arena() -> void:
	var c := _arena
	var sz := c.size
	_layout_unit_positions()

	# 战术地形网格与中线战区
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.08, 0.14, 1.0))
	for gx in range(0, int(sz.x), 40):
		c.draw_line(Vector2(gx, 0), Vector2(gx, sz.y), Color(0.14, 0.24, 0.36, 0.22), 1.0)
	for gy in range(0, int(sz.y), 40):
		c.draw_line(Vector2(0, gy), Vector2(sz.x, gy), Color(0.14, 0.24, 0.36, 0.22), 1.0)
	c.draw_dashed_line(Vector2(sz.x * 0.5, 16.0), Vector2(sz.x * 0.5, sz.y - 16.0), Color(0.95, 0.78, 0.30, 0.35), 2.0, 8.0)

	# 绘制双方红警高清单位模型与血条
	_draw_side_units(c, _ally_slots, Color("#38bdf8"))
	_draw_side_units(c, _enemy_slots, Color("#ff6b6b"))

	# 绘制飞行中的炮弹与曳光尾迹
	for p: Dictionary in _projectiles:
		var t := float(p.t)
		if t < 0.0:
			continue
		var frac := clampf(t / maxf(0.01, float(p.dur)), 0.0, 1.0)
		var a := Vector2(p.from)
		var b := Vector2(p.to)
		var arc := sin(frac * PI) * 26.0
		var pos := a.lerp(b, frac) + Vector2(0.0, -arc)
		var prev_frac := maxf(0.0, frac - 0.16)
		var tail := a.lerp(b, prev_frac) + Vector2(0.0, -sin(prev_frac * PI) * 26.0)
		var pcol: Color = p.col
		c.draw_line(tail, pos, Color(pcol.r, pcol.g, pcol.b, 0.55), 3.4, true)
		c.draw_circle(pos, 4.2, Color.WHITE)
		c.draw_circle(pos, 6.2, Color(pcol.r, pcol.g, pcol.b, 0.55))

	# 绘制爆炸火球与冲击波环
	for e: Dictionary in _explosions:
		var frac := clampf(float(e.t) / maxf(0.01, float(e.dur)), 0.0, 1.0)
		var rad := lerpf(4.0, float(e.max_r), sqrt(frac))
		var alpha := 1.0 - frac
		var ep := Vector2(e.pos)
		var ecol: Color = e.col
		c.draw_circle(ep, rad * 0.68, Color(ecol.r, ecol.g, ecol.b, alpha * 0.72))
		c.draw_circle(ep, rad * 0.34, Color(1.0, 0.96, 0.82, alpha * 0.90))
		c.draw_arc(ep, rad, 0.0, TAU, 24, Color(1.0, 0.82, 0.36, alpha * 0.85), 2.4, true)

	# 绘制飘升伤害 / 击毁字样
	var font := ThemeDB.fallback_font
	for f: Dictionary in _float_texts:
		var frac := clampf(float(f.t) / maxf(0.01, float(f.dur)), 0.0, 1.0)
		var fp := Vector2(f.pos) + Vector2(0.0, -frac * 24.0)
		var fcol: Color = f.col
		fcol.a = 1.0 - frac * 0.85
		c.draw_string(font, fp + Vector2(-18.0, 0.0), str(f.text), HORIZONTAL_ALIGNMENT_CENTER, 46, 12, fcol)

func _draw_side_units(c: Control, slots: Array, accent: Color) -> void:
	var font := ThemeDB.fallback_font
	for s: Dictionary in slots:
		var pos := Vector2(s.pos) + Vector2(float(s.recoil), 0.0)
		var dead := bool(s.dead)
		var flash := float(s.flash)

		# 脚底站位圆盘
		c.draw_circle(pos + Vector2(0.0, 12.0), 18.0, Color(0.02, 0.04, 0.07, 0.60))
		if not dead:
			c.draw_arc(pos + Vector2(0.0, 12.0), 19.0, 0.0, TAU, 20, Color(accent.r, accent.g, accent.b, 0.45), 1.4, true)

		var tex: Texture2D = s.tex
		if tex != null:
			var tw := float(tex.get_width())
			var th := float(tex.get_height())
			var sc := minf(56.0 / maxf(1.0, tw), 48.0 / maxf(1.0, th))
			var draw_sz := Vector2(tw * sc, th * sc)
			var draw_rect := Rect2(pos - draw_sz * 0.5, draw_sz)
			var mod := Color(0.28, 0.28, 0.30, 0.45) if dead else Color.WHITE.lerp(Color(1.0, 0.38, 0.32, 1.0), flash * 0.75)
			c.draw_texture_rect(tex, draw_rect, false, mod)

		if dead:
			c.draw_line(pos + Vector2(-14, -12), pos + Vector2(14, 12), Color("#ef4444"), 2.4, true)
			c.draw_line(pos + Vector2(14, -12), pos + Vector2(-14, 12), Color("#ef4444"), 2.4, true)
			c.draw_string(font, pos + Vector2(-18, 26), "阵亡", HORIZONTAL_ALIGNMENT_CENTER, 36, 10, Color("#f87171"))
		else:
			var bar := Rect2(pos + Vector2(-22.0, 18.0), Vector2(44.0, 5.0))
			c.draw_rect(bar, Color(0.06, 0.09, 0.14))
			var hp := clampf(float(s.cur_hp), 0.0, 1.0)
			var hp_col := Color("#4ade80") if hp > 0.66 else (Color("#fbbf24") if hp > 0.33 else Color("#f87171"))
			c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * hp, bar.size.y)), hp_col)
			c.draw_rect(bar, Color(0.45, 0.60, 0.75, 0.55), false, 1.0)
