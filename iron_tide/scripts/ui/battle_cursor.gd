extends CanvasLayer
const Uprising = preload("res://scripts/ui/ra3_targeting.gd")
const Cnc4Cursor = preload("res://scripts/ui/cnc4_targeting.gd")
var retail_key := ""
var cursor_era := "ra2"
## Screen-space command cursor. It never handles input or changes an order.

const SOVIET_CURSORS := preload("res://assets/ra2/cursors/soviet_superweapons.png")
const MOUSE_SHEET_PATH := "res://assets/ra2/cursors/mouse.png"
const MOUSE_ATLAS_PATH := "res://assets/ra2/cursors/mouse_atlas.png"
const MOUSE_ATLAS_META_PATH := "res://assets/ra2/cursors/mouse_atlas.json"
const ReaperSplit = preload("res://scripts/units/ra3_reaper_split.gd")
const NAME_DELAY := 0.14
const NAME_POINTER_SLOP_SQ := 16.0
const NAME_OFFSET := Vector2(20, 26)
const BADGE_SIZE := Vector2(34, 34)
const BADGE_OFFSET := Vector2(18, -32)
var battle
var sprite: Sprite2D
var state := ""
var frame := 0
var elapsed := 0.0
var metadata: Dictionary = {}
var textures: Dictionary = {}
var _owns_pointer := false
var _native_frames: Dictionary = {}
var _native_sheets: Dictionary = {}
var _installed_frame: AtlasTexture
var _previous_mode := Input.MOUSE_MODE_VISIBLE
var _name_plate: PanelContainer
var _name_label: Label
var _armor_label: Label
var _counter_row: HBoxContainer
var _counter_labels: Array[Label] = []
var _counter_text := ""
var _name_elapsed := 0.0
var _name_actor_id := 0
var _name_anchor := Vector2.ZERO
var _counter_badge: Control
var _counter_grade := ""
var _eval_cache_key := ""
var _eval_cache_time := 0.0
var _eval_cache: Dictionary = {}

class _CursorCounterBadge extends Control:
	var grade := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = BADGE_SIZE
		size = BADGE_SIZE
		visible = false

	func set_grade(next_grade: String) -> void:
		if grade == next_grade:
			return
		grade = next_grade
		visible = grade in ["strong", "weak", "blocked"]
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var plate_radius := size.x * 0.46
		var ring_radius := plate_radius - 0.8
		match grade:
			"strong":
				draw_circle(center, plate_radius, Color(0.04, 0.08, 0.06, 0.90))
				draw_arc(center, ring_radius, 0.0, TAU, 32, Color(0.24, 0.95, 0.52, 0.96), 2.2, true)
				var pts := PackedVector2Array([Vector2(17.0, 5.5), Vector2(27.5, 24.5), Vector2(6.5, 24.5)])
				draw_colored_polygon(pts, Color(0.16, 0.90, 0.44, 1.0))
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0.02, 0.15, 0.07, 0.96), 2.0, true)
			"weak":
				draw_circle(center, plate_radius, Color(0.10, 0.04, 0.05, 0.90))
				draw_arc(center, ring_radius, 0.0, TAU, 32, Color(1.0, 0.34, 0.45, 0.96), 2.2, true)
				var pts := PackedVector2Array([Vector2(6.5, 9.5), Vector2(27.5, 9.5), Vector2(17.0, 28.5)])
				draw_colored_polygon(pts, Color(1.0, 0.24, 0.36, 1.0))
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0.20, 0.03, 0.06, 0.96), 2.0, true)
			"blocked":
				draw_circle(center, plate_radius, Color(0.06, 0.08, 0.11, 0.90))
				draw_arc(center, ring_radius, 0.0, TAU, 32, Color(0.64, 0.72, 0.82, 0.92), 2.0, true)
				draw_line(Vector2(9.5, 9.5), Vector2(24.5, 24.5), Color(0.05, 0.07, 0.10, 0.95), 5.6, true)
				draw_line(Vector2(24.5, 9.5), Vector2(9.5, 24.5), Color(0.05, 0.07, 0.10, 0.95), 5.6, true)
				draw_line(Vector2(9.5, 9.5), Vector2(24.5, 24.5), Color(0.76, 0.82, 0.90, 0.98), 3.4, true)
				draw_line(Vector2(24.5, 9.5), Vector2(9.5, 24.5), Color(0.76, 0.82, 0.90, 0.98), 3.4, true)

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	sprite.hide()
	_create_name_plate()
	_load_classic()

func _load_classic() -> void:
	var sheet := ResourceLoader.load(MOUSE_SHEET_PATH) as Texture2D if ResourceLoader.exists(MOUSE_SHEET_PATH) else null
	if sheet == null or not FileAccess.file_exists("res://assets/ra2/cursors/mouse.json"):
		push_warning("战场光标资源缺失，已使用系统鼠标。")
		return
	metadata = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ra2/cursors/mouse.json"))
	# YR MouseCursorType::SpyPlane, MOUSE.SHA 504..511, interval 4 at 15 ticks/s.
	# YR MouseCursorType::AirStrike, MOUSE.SHA frames 480..487.
	metadata.sequences["boris_airstrike"] = {"count":8,"offset":0,"hotspot":[27,21],"fps":3.75}
	metadata.sequences["spy_plane"] = {"count":8,"offset":0,"hotspot":[27,21],"fps":3.75}
	metadata.sequences["para_drop"] = {"count":10,"offset":0,"hotspot":[27,21],"fps":3.75}
	# MOUSE.SHA, YR mouse table entries 0x35 and 0x39. Iron has no timed advance.
	metadata.sequences["nuke"] = {"count":10,"offset":0,"hotspot":[27,21],"fps":3.75}
	metadata.sequences["iron"] = {"count":5,"offset":10,"hotspot":[27,21],"fps":0.0}
	for key in metadata.sequences:
		var sequence: Dictionary = metadata.sequences[key]
		var frames: Array = []
		for index in int(sequence.count):
			var cell := int(sequence.offset) + index
			var texture := AtlasTexture.new()
			texture.atlas = preload("res://assets/ra2/cursors/spy_plane.png") if key == "spy_plane" else sheet
			if key == "boris_airstrike": texture.atlas = preload("res://assets/ra2/cursors/boris_airstrike.png")
			if key in ["nuke","iron"]: texture.atlas = SOVIET_CURSORS
			if key == "para_drop": texture.atlas = preload("res://assets/ra2/cursors/american_paradrop.png")
			texture.region = Rect2((cell % int(metadata.cols)) * int(metadata.cell[0]), (cell / int(metadata.cols)) * int(metadata.cell[1]), metadata.cell[0], metadata.cell[1])
			frames.append(texture)
		textures[key] = frames
	_load_atlas_aliases()

func _create_name_plate() -> void:
	_counter_badge = _CursorCounterBadge.new()
	_counter_badge.name = "CursorCounterBadge"
	add_child(_counter_badge)
	_name_plate = PanelContainer.new()
	_name_plate.name = "HoveredActorName"
	_name_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.075, 0.106, 0.129, 0.94)
	panel.border_color = Color("#a5a37c")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(4)
	panel.content_margin_left = 8
	panel.content_margin_right = 8
	panel.content_margin_top = 4
	panel.content_margin_bottom = 4
	_name_plate.add_theme_stylebox_override("panel", panel)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 2)
	_name_plate.add_child(stack)
	var title_row := HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 6)
	stack.add_child(title_row)
	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_color_override("font_color", Color("#fff1b0"))
	_name_label.add_theme_font_size_override("font_size", 14)
	title_row.add_child(_name_label)
	_armor_label = Label.new()
	_armor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_armor_label.add_theme_font_size_override("font_size", 13)
	_armor_label.hide()
	title_row.add_child(_armor_label)
	_counter_row = HBoxContainer.new()
	_counter_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter_row.add_theme_constant_override("separation", 8)
	_counter_row.hide()
	stack.add_child(_counter_row)
	_counter_labels.clear()
	for i in 4:
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.07, 0.92))
		lbl.hide()
		_counter_row.add_child(lbl)
		_counter_labels.append(lbl)
	add_child(_name_plate)
	_name_plate.hide()

func counter_hint_text() -> String:
	return _counter_text

func _clear_hover_name() -> void:
	_name_actor_id = 0
	_name_elapsed = 0.0
	_counter_grade = ""
	_counter_text = ""
	if is_instance_valid(_counter_badge):
		_counter_badge.set_grade("")
	if is_instance_valid(_name_plate):
		_name_plate.hide()

func _is_concealed_enemy(actor) -> bool:
	return actor is Unit and actor.side != "ally" and (actor.unit_id in ["MGTK", "R3MIRAGE"] or actor.special.has("disguise")) and AlliedAbilities.concealed(actor, "ally")

func _active_attackers() -> Array:
	if battle.has_selected_attack_building():
		return [battle.selected_building]
	if not battle.selected_units.is_empty():
		return battle.selected_units
	return []

func _evaluate_hover_counter(actor, cursor_state: String) -> Dictionary:
	if actor == null or actor.side == "ally":
		return {}
	if not (cursor_state in ["attack", "blocked", "c4", "sabotage", "boris_airstrike"]):
		return {}
	var attackers := _active_attackers()
	if attackers.is_empty():
		return {}
	var now := Time.get_ticks_msec() * 0.001
	var first_id: int = attackers[0].get_instance_id() if is_instance_valid(attackers[0]) else 0
	var last_id: int = attackers[attackers.size() - 1].get_instance_id() if is_instance_valid(attackers[attackers.size() - 1]) else 0
	var key := "%d|%s|%d|%d|%d" % [actor.get_instance_id(), cursor_state, attackers.size(), first_id, last_id]
	if key == _eval_cache_key and (now - _eval_cache_time) < 0.2:
		return _eval_cache
	_eval_cache_key = key
	_eval_cache_time = now
	_eval_cache = CombatMath.evaluate_attackers(attackers, actor)
	return _eval_cache

func _apply_counter_row(ev: Dictionary) -> bool:
	var total := int(ev.get("total", 0))
	var entries: Array = []
	if total == 1:
		var g := str(ev.get("single_grade", ""))
		var r := float(ev.get("single_ratio", -1.0))
		match g:
			"strong": entries.append(["▲ 克制 %d%%" % roundi(r * 100.0), Color("#4ade80")])
			"weak": entries.append(["▼ 刮痧 %d%%" % roundi(r * 100.0), Color("#fb7185")])
			"blocked": entries.append(["✕ 不可防空" if bool(ev.get("is_air", false)) else "✕ 无法攻击", Color("#94a3b8")])
			_: entries.append(["＝ 普通 %d%%" % roundi(r * 100.0), Color("#facc15")])
	elif total > 1:
		var n_s := int(ev.get("strong", 0))
		var n_n := int(ev.get("normal", 0))
		var n_w := int(ev.get("weak", 0))
		var n_b := int(ev.get("blocked", 0))
		if n_s > 0: entries.append(["▲%d" % n_s, Color("#4ade80")])
		if n_n > 0: entries.append(["＝%d" % n_n, Color("#facc15")])
		if n_w > 0: entries.append(["▼%d" % n_w, Color("#fb7185")])
		if n_b > 0:
			var suffix := " 不可防空" if bool(ev.get("is_air", false)) and n_s == 0 and n_n == 0 and n_w == 0 else ""
			entries.append(["✕%d%s" % [n_b, suffix], Color("#94a3b8")])
	var changed := false
	var plain := PackedStringArray()
	for i in _counter_labels.size():
		var lbl := _counter_labels[i]
		if i < entries.size():
			var txt: String = entries[i][0]
			var col: Color = entries[i][1]
			plain.append(txt)
			if lbl.text != txt:
				lbl.text = txt
				changed = true
			if not lbl.visible:
				lbl.show()
				changed = true
			lbl.add_theme_color_override("font_color", col)
		else:
			if lbl.visible:
				lbl.hide()
				changed = true
	var want_row := not entries.is_empty()
	if _counter_row.visible != want_row:
		_counter_row.visible = want_row
		changed = true
	_counter_text = " ".join(plain)
	return changed

func _refresh_hover_name(actor, mouse: Vector2, delta: float, cursor_state: String = "") -> void:
	# Use the cursor's existing visible-pixel pick. Never query or reveal actors
	# separately just to render a name.
	var effective_state := cursor_state if not cursor_state.is_empty() else state
	if not battle.actor_alive(actor):
		_clear_hover_name()
		return
	if _is_concealed_enemy(actor):
		_counter_grade = ""
		_counter_text = ""
		if is_instance_valid(_counter_badge):
			_counter_badge.set_grade("")
		_name_plate.hide()
		return
	var ev := _evaluate_hover_counter(actor, effective_state)
	var next_grade := str(ev.get("cursor_grade", ""))
	_counter_grade = next_grade
	if is_instance_valid(_counter_badge):
		_counter_badge.set_grade(next_grade)
		if _counter_badge.visible:
			var bpos := mouse + BADGE_OFFSET
			var vrect := get_viewport().get_visible_rect()
			_counter_badge.position = bpos.clamp(vrect.position, (vrect.end - _counter_badge.size).max(vrect.position)).floor()
	var id: int = actor.get_instance_id()
	if id != _name_actor_id or mouse.distance_squared_to(_name_anchor) > NAME_POINTER_SLOP_SQ:
		_name_actor_id = id
		_name_anchor = mouse
		_name_elapsed = 0.0
		_name_plate.hide()
		return
	if _name_elapsed < NAME_DELAY:
		_name_elapsed += BattleClock.control_delta(delta)
		if _name_elapsed < NAME_DELAY: return
	var title: String = actor.display_name
	if title.is_empty():
		_name_plate.hide()
		return
	var dirty := false
	if _name_label.text != title:
		_name_label.text = title
		dirty = true
	var armor_lbl := CombatMath.tactical_armor_label(actor) if actor.side != "ally" else ""
	if not armor_lbl.is_empty():
		if _armor_label.text != armor_lbl:
			_armor_label.text = armor_lbl
			dirty = true
		_armor_label.add_theme_color_override("font_color", CombatMath.tactical_armor_color(CombatMath.tactical_armor_id(actor)))
		if not _armor_label.visible:
			_armor_label.show()
			dirty = true
	elif _armor_label.visible:
		_armor_label.hide()
		dirty = true
	if _apply_counter_row(ev):
		dirty = true
	if dirty:
		_name_plate.reset_size()
	var extent := _name_plate.get_combined_minimum_size()
	var bounds := get_viewport().get_visible_rect().grow(-4.0)
	var at := mouse + NAME_OFFSET
	if at.x + extent.x > bounds.end.x: at.x = mouse.x - NAME_OFFSET.x - extent.x
	if at.y + extent.y > bounds.end.y: at.y = mouse.y - NAME_OFFSET.y - extent.y
	_name_plate.position = at.clamp(bounds.position, (bounds.end - extent).max(bounds.position)).floor()
	_name_plate.show()

func _load_atlas_aliases() -> void:
	if not ResourceLoader.exists(MOUSE_ATLAS_PATH) or not FileAccess.file_exists(MOUSE_ATLAS_META_PATH):
		return
	var atlas := ResourceLoader.load(MOUSE_ATLAS_PATH) as Texture2D
	var atlas_meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MOUSE_ATLAS_META_PATH))
	var states: Dictionary = atlas_meta.get("states", {})
	for source_name in states:
		var range: Array = states[source_name]
		var key := _atlas_key(source_name)
		if key.is_empty() or textures.has(key):
			continue
		var frames: Array = []
		for cell in range(int(range[0]), int(range[1]) + 1):
			var texture := AtlasTexture.new()
			texture.atlas = atlas
			texture.region = Rect2((cell % int(atlas_meta.cols)) * int(atlas_meta.fw), (cell / int(atlas_meta.cols)) * int(atlas_meta.fh), int(atlas_meta.fw), int(atlas_meta.fh))
			frames.append(texture)
		textures[key] = frames
		metadata.sequences[key] = {"count": frames.size(), "hotspot": [27, 21], "fps": 15.0}
	# These are the semantic names used by the battle resolver. They retain the
	# original atlas art while keeping the older cursor API stable.
	_alias_cursor("blocked", "no_action")
	_alias_cursor("patrol", "guard")
	_alias_cursor("reverse_attack", "attack_move")
	_alias_cursor("reverse_cover", "guard")
	_alias_cursor("reaper_split", "attack_range")
	_alias_cursor("repair", "side_repair")
	_alias_cursor("repair_blocked", "no_repair")
	_alias_cursor("sell_blocked", "no_sell")
	_alias_cursor("enter", "occupy")
	_alias_cursor("enter_blocked", "no_occupy")
	_alias_cursor("deploy", "deploy")
	_alias_cursor("undeploy", "deploy")

func _atlas_key(source_name: String) -> String:
	return source_name.to_snake_case()

func _alias_cursor(alias: String, source: String) -> void:
	if textures.has(alias) or not textures.has(source):
		return
	textures[alias] = textures[source]
	metadata.sequences[alias] = metadata.sequences[source].duplicate(true)

func _process(delta: float) -> void:
	refresh(delta)

func _exit_tree() -> void:
	release_pointer()

func release_pointer() -> void:
	if _owns_pointer:
		if _installed_frame != null:
			Input.set_custom_mouse_cursor(null)
			_installed_frame = null
		else: Input.mouse_mode = _previous_mode
		_owns_pointer = false

func refresh(delta: float) -> void:
	if sprite == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var active: bool = is_instance_valid(battle) and battle.world_input_enabled() \
		and not battle._pointer_over_ui() and get_viewport().get_visible_rect().has_point(mouse)
	if not active:
		sprite.hide()
		_clear_hover_name()
		if is_instance_valid(battle): battle._set_hover(null)
		state = ""
		retail_key = ""
		cursor_era = "ra2"
		elapsed = 0.0
		release_pointer()
		return
	var next := sample_pointer(battle.world_mouse_pos())
	_refresh_hover_name(battle.hover_entity, mouse, delta, next)
	var era := "ra2"
	var key := Uprising.pointer(battle, next)
	if not key.is_empty():
		era = "ra3"
	else:
		key = Cnc4Cursor.pointer(battle, next, _counter_grade)
		if not key.is_empty():
			era = "cnc4"
	if next != state or key != retail_key or era != cursor_era:
		cursor_era = era
		retail_key = key
		state = next
		elapsed = 0.0
	else:
		elapsed += delta
	var hotspot: Vector2
	if era == "ra3":
		var item := Uprising.sample(key, elapsed)
		frame = item.index
		sprite.texture = item.texture
		hotspot = item.hotspot
	elif era == "cnc4":
		var item := Cnc4Cursor.sample(key, elapsed)
		if item.is_empty():
			sprite.hide()
			release_pointer()
			return
		frame = item.index
		sprite.texture = item.texture
		hotspot = item.hotspot
	else:
		if not textures.has(state):
			sprite.hide()
			release_pointer()
			return
		var sequence: Dictionary = metadata.sequences[state]
		frame = int(elapsed * float(sequence.get("fps",metadata.fps))) % int(sequence.count)
		sprite.texture = textures[state][frame]
		hotspot = Vector2(sequence.hotspot[0],sequence.hotspot[1])
	sprite.position = mouse - hotspot
	# Keep the 3D command sprite on the HUD canvas above the SubViewport.
	# Release the previous pointer owner when switching rendering paths.
	if Ra3World3DStage.is_active_for(battle):
		_show_hud_pointer()
	else:
		_refresh_ra2_pointer(hotspot)

func _refresh_ra2_pointer(hotspot: Vector2) -> void:
	if not (get_viewport() is Window and DisplayServer.get_name() == "Windows"):
		_show_hud_pointer()
		return
	if _owns_pointer and _installed_frame == null: release_pointer()
	sprite.hide()
	var texture: AtlasTexture = sprite.texture
	if _installed_frame != texture:
		Input.set_custom_mouse_cursor(_native_frame(texture), Input.CURSOR_ARROW, hotspot)
		_installed_frame = texture
		_owns_pointer = true

func _show_hud_pointer() -> void:
	if _owns_pointer and _installed_frame != null: release_pointer()
	sprite.show()
	if get_viewport() is Window and DisplayServer.get_name() != "headless" and not _owns_pointer:
		_previous_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		_owns_pointer = true

func _native_frame(texture: AtlasTexture) -> Image:
	if not _native_frames.has(texture):
		if not _native_sheets.has(texture.atlas):
			_native_sheets[texture.atlas] = texture.atlas.get_image()
		_native_frames[texture] = _native_sheets[texture.atlas].get_region(Rect2i(texture.region))
	return _native_frames[texture]

func engineer_cursor(engineer, target) -> String:
	if preload("res://scripts/units/civilian_orders.gd").can_repair(engineer,target): return "repair"
	if target.side == engineer.side or (target.side == "neutral" and preload("res://scripts/units/civilian_orders.gd").civilian_garrison(target)): return "repair"
	return "enter"

func sample_pointer(world: Vector2) -> String:
	if battle.formation_gesture.held != 0:
		battle._set_hover(null)
		return "move"
	# Edge scrolling moves the entire world beneath a stationary cursor.
	# Actual clicks still perform their own pixel hit-test at dispatch.
	if battle.edge_panning and not battle.dragging and battle.command_mode.is_empty() and battle.armed_build.is_empty() and battle.cast_slot < 0 and battle.cnc4_pending_power.is_empty() and not Input.is_key_pressed(KEY_CTRL):
		battle._set_hover(null)
		return "pan"
	var stage_pan: bool = battle.stage_3d != null and battle.stage_3d.ready_ok and battle.stage_3d._panning and battle.stage_3d._pan_moved
	if battle.dragging or battle._rmb_panning or stage_pan:
		battle._set_hover(null)
		return resolve(world)
	var hit = battle._pick_at(world, false)
	battle._set_hover(hit)
	# The closest unrestricted hit is also the closest friendly hit when it
	# is selectable and player-owned. Reuse only within this pointer sample.
	var friendly = hit if hit != null and hit.side == "ally" and (not hit is Unit or hit.unit_id != "PDPLANE") else null
	return resolve(world, hit == null, friendly, hit)

func resolve(world: Vector2, empty_pixels := false, friendly_hint = null, sampled_actor = null) -> String:
	if battle.formation_gesture.held != 0:
		return "move"
	if battle._rmb_panning or battle.dragging:
		return "pan" if battle._rmb_panning else "arrow"
	if battle.stage_3d != null and battle.stage_3d.ready_ok and battle.stage_3d._panning and battle.stage_3d._pan_moved:
		return "pan"
	if battle.has_meta("keepsake_area_cursor"): return "iron"
	if battle.command_mode == "mcv_site":
		var msite: Vector2 = battle.build_preview_world_pos(world)
		return "deploy" if battle.mcv_site(msite).ok else "blocked"
	if not battle.armed_build.is_empty():
		var bd := GameData.get_building(battle.armed_build)
		var bfacing: int = battle._build_facing if bd.has("cnc4_model") else -1
		var ready := int(battle.struct_ready.get(battle.armed_build, 0)) > 0
		var bsite: Vector2 = battle.build_preview_world_pos(world)
		return "move" if battle.build_spot_ok(bsite, bd, ready, "ally", null, false, null, false, bfacing).ok else "blocked"
	if not battle.cnc4_pending_power.is_empty():
		var snap := SupportTargetOverlay.preview_snapshot(battle, world)
		if snap.is_empty() or not bool(snap.get("valid", false)):
			return "blocked"
		return str(snap.get("cursor", "attack"))
	if battle.command_mode == "ra3_protocol":
		var psnap := SupportTargetOverlay.preview_snapshot(battle, world)
		if psnap.is_empty() or not bool(psnap.get("valid", false)):
			return "blocked"
		return str(psnap.get("cursor", "nuke"))
	if battle.command_mode == "superweapon" and is_instance_valid(battle._armed_superweapon):
		var source = battle._armed_superweapon
		match source.sw_type():
			"SpyPlane": return "spy_plane"
			"AmerParaDrop","ParaDrop": return "para_drop" if source.sw_ready() and preload("res://scripts/world/american_paradrop.gd").valid_zone(battle,world) else "blocked"
			"LightningStorm": return "power" if source.sw_ready() else "blocked"
			"Chronosphere", "ChronoSphere": return "chrono" if source.sw_ready() else "blocked"
			"IronCurtain", "MultiMissile":
				if not source.sw_ready() or not preload("res://scripts/units/soviet_specials.gd").can_aim_at(source,world): return "blocked"
				return "iron" if source.sw_type()=="IronCurtain" else "nuke"
	if battle.cast_slot >= 0:
		var caster = battle.selected_skill_unit()
		if is_instance_valid(caster):
			var skill = caster.ability_at(battle.cast_slot)
			if skill != null and skill.id in Uprising.TARGETS:
				return "attack" if Uprising.valid(battle,skill,world) else "blocked"
			if skill != null and Cnc4GdiAbilities.handles_id(skill.id):
				var preview := SupportTargetOverlay.unit_preview(caster, skill.id, world, true)
				if not caster.ability_ready(battle.cast_slot) or not preview.valid: return "blocked"
			if skill != null and skill.id=="ap_leizhu_court":
				var court=preload("res://scripts/units/leizhu_cards.gd")
				if not caster.ability_ready(battle.cast_slot) or not court.selectable(caster,world):return "blocked"
				return "attack" if court.placement(caster,world) else "move"
			if skill != null and skill.id == "allied_engineer":
				var site = battle.support_order_target(world)
				if AlliedAbilities.can_order(caster, site, skill.id): return engineer_cursor(caster, site)
				var fog_site: Dictionary = battle.fog_engineer_target(world, [caster])
				return str(fog_site.cursor) if not fog_site.is_empty() else "enter_blocked"
	if battle.cast_slot >= 0 or battle.command_mode == "superweapon":
		return "attack"
	if battle.command_mode == Unit.ReverseAttack.ID:
		return "reverse_attack" if battle.selected_units.any(func(u): return Unit.ReverseAttack.ready(u)) else "blocked"
	if battle.command_mode == Unit.YRTalents.REVERSE:
		return "reverse_cover" if battle.selected_units.size() == 1 else "blocked"
	if battle.command_mode == ReaperSplit.ID:
		return "reaper_split" if battle.selected_units.size() == 1 else "blocked"
	if battle.command_mode in ["repair", "sell"]:
		var action: String = battle.command_mode
		var building = battle._pick_building_at(world, "")
		return action if battle.building_action_reason(action, building).is_empty() else action + "_blocked"
	if battle.command_mode.is_empty() and battle.stage_3d != null and battle.stage_3d.ready_ok and battle.stage_3d.previewing_attack_move():
		return "attack_move"
	if battle.command_mode.is_empty() and Input.is_key_pressed(KEY_CTRL) and not ForceFire.selection(battle).is_empty():
		return "attack" if ForceFire.available(battle, ForceFire.pick(battle, world, sampled_actor, empty_pixels or sampled_actor != null)) else "blocked"
	if battle.command_mode == "attack_move":
		return "attack_move"
	if battle.command_mode == "patrol":
		return "patrol"
	if battle.command_mode == "move":
		return "move"
	var target = null if empty_pixels else battle._pick_enemy_at(world)
	if target != null and not battle.actor_alive(target):
		target = null
	if battle.has_selected_attack_building() and target!=null and battle.command_mode in ["","attack"]:
		return attack_cursor(target)
	if battle.command_mode == "attack":
		return attack_cursor(target) if target != null else ("attack" if ForceFire.available(battle, ForceFire.pick(battle, world, sampled_actor, empty_pixels or sampled_actor != null)) else "blocked")
	if battle.command_mode.is_empty() and battle.peregrine_air_order(target): return attack_cursor(target)
	if battle.command_mode.is_empty() and not Input.is_key_pressed(KEY_CTRL):
		var mine := Cnc4Progression.Mining.pointer(battle, world)
		if not mine.is_empty(): return "harvest" if mine.reason.is_empty() else "blocked"
	var friendly = friendly_hint if friendly_hint != null else (null if empty_pixels else battle._pick_at(world))
	if is_instance_valid(battle.selected_building) and not Input.is_key_pressed(KEY_SHIFT) and not Input.is_key_pressed(KEY_CTRL):
		if battle.can_click_evacuate(friendly):
			return "undeploy"
	var deploy_target = battle.pointer_deploy_candidate()
	if deploy_target != null and deploy_target == friendly and not Input.is_key_pressed(KEY_SHIFT):
		if not deploy_target.deploy_building_id().is_empty(): return "deploy" if battle.construction_deploy_check(deploy_target).ok else "blocked"
		if deploy_target.unit_id == "SCHP" and not deploy_target.logistics.SiegeChopper.can_begin(deploy_target, not deploy_target.is_deployed()): return "blocked"
		if deploy_target.is_deployed():
			return "undeploy"
		return "deploy_infantry" if deploy_target.unit_id == "E1" else "deploy"
	var friendly_building = null if empty_pixels else battle._pick_building_at(world, "ally")
	if not Input.is_key_pressed(KEY_CTRL) and not battle.refinery_return_miners(friendly_building).is_empty():
		return "enter" if friendly_building.is_operational() else "enter_blocked"
	if battle.command_mode == "harvest":
		return "harvest" if battle._cursor_on_ore(world) else "blocked"
	if not Input.is_key_pressed(KEY_CTRL):
		var landing: Dictionary = battle.airfield_order_status(friendly_building)
		if not landing.is_empty(): return "enter" if not landing.available.is_empty() else "enter_blocked"
	var special_target = battle.support_target_from_pick(world, friendly, true, empty_pixels)
	if special_target != null:
		for unit in battle.selected_units:
			var action := AlliedAbilities.default_order(unit, special_target)
			if action == "ivan_bridge": return "attack"
			if action == "allied_engineer": return engineer_cursor(unit, special_target)
			if not action.is_empty(): return "repair" if action in ["allied_repair", "allied_bridge", "tesla_charge"] else "enter"
	if not Input.is_key_pressed(KEY_CTRL):
		var boarding: Dictionary = battle.boarding_order_status(special_target)
		if not boarding.is_empty():
			return "enter" if not boarding.passengers.is_empty() else "enter_blocked"
	if target == null and (special_target == null or battle.selected_units.has(special_target)):
		var fog_site: Dictionary = battle.fog_engineer_target(world)
		if not fog_site.is_empty(): return str(fog_site.cursor)
	if battle.hero_miner_attack_order(target):
		return attack_cursor(target)
	if battle._cursor_on_ore(world):
		return "harvest"
	if target == null and battle.command_mode.is_empty() and not Input.is_key_pressed(KEY_CTRL):
		var supply: Dictionary = battle.supply_pointer(world)
		if not supply.is_empty(): return "enter" if supply.kind == "return" else "harvest"
	var depot = battle.repair_facility_from_pick(world, friendly_building)
	if depot != null and depot.is_repair_depot() and not battle.selected_units.is_empty():
		for unit in battle.selected_units:
			if battle.actor_alive(unit) and unit.can_repair_at(depot): return "repair"
		return "repair_blocked"
	if target != null and not battle.selected_units.is_empty():
		return attack_cursor(target)
	var selectable = friendly if friendly != null else battle.inspected_target_on(target)
	if is_instance_valid(selectable) and selectable.hp > 0.0 and not selectable.is_queued_for_deletion():
		return "select"
	if not battle.selected_units.is_empty() and (battle.right_click_move or (battle.stage_3d != null and battle.stage_3d.ready_ok)):
		return "move"
	return "arrow"

func attack_cursor(target) -> String:
	if not can_attack(target): return "blocked"
	for unit in battle.selected_units:
		if not battle.actor_alive(unit) or unit.embarked_in != null or not unit.attack_domain_valid(target): continue
		if CommandoCombat.building_c4(unit, target): return "c4"
		if CommandoCombat.sabotage(unit, target): return "sabotage"
		if Unit.SovietSpecials.boris_airstrike_target(unit, target): return "boris_airstrike"
	return "attack"

func can_attack(target) -> bool:
	if battle.has_selected_attack_building():
		return battle.selected_building.attack_order_reason(target).is_empty()
	for unit in battle.selected_units:
		if AlliedAbilities.can_order(unit, target, "allied_disguise"): return true
		if not is_instance_valid(unit) or unit.hp <= 0.0 or unit.is_queued_for_deletion() or unit.embarked_in != null:
			continue
		if unit.is_ordinary_harvester() or unit.weapon.is_empty():
			continue
		if unit.attack_domain_valid(target):
			return true
	return false
