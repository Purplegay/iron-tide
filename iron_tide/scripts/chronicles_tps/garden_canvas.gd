class_name BackyardGardenCanvas
extends Control
## 原生 Godot 3D「后花园」立体观赏舞台（含半开放切面小房间厨房与精致庭院）：
##   - 调用 BackyardGardenBuilder3D 构建完整 3D 小房间厨房与花园景观
##   - 驱动已入驻 3D 英雄在室内厨房（灶台/料理台/餐桌）与庭院（菜畦/池塘/花坛/篝火/凉亭）间自主行走并表演随机日常行为
##   - 支持 360° 鼠标拖拽旋转、滚轮缩放、快捷视角（全览/小厨房/篝火庭院）与点击单位 3D 近景单独观察

signal resident_selected(hero_id: String)
signal behavior_updated(hero_id: String, behavior_label: String, line: String)
signal scene_changed(scene_id: String)

var viewport_container: SubViewportContainer
var sub_viewport: SubViewport
var world_root: Node3D
var scene_container: Node3D
var camera: Camera3D
var campfire_light: OmniLight3D
var kitchen_light: OmniLight3D
var scene_refs: Dictionary = {}
var current_scene_id: String = ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID
var current_spots: Dictionary = {}
var current_bounds: Vector2 = Vector2(21.5, 21.5)
var elevated_zones: Array = []
var overlay: Control

var actors: Dictionary = {}
var focused_hero_id: String = ""

# 3D 自由轨道摄像机参数（支持拉远俯瞰 48m 超大庄园与各重装场景）
var orbit_yaw: float = 0.44
var orbit_pitch: float = 0.56
var orbit_dist: float = 30.0
var target_orbit_dist: float = 30.0
var manual_focus_target: Vector3 = Vector3(0.0, 1.2, -1.5)
var cam_focus_pos: Vector3 = Vector3(0.0, 1.2, -1.5)
var _dragging: bool = false
var _drag_moved: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO
var clock: float = 0.0

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_3d_viewport()
	_build_overlay()
	switch_scene(ChroniclesProgress.active_garden_scene())

func _build_3d_viewport() -> void:
	viewport_container = SubViewportContainer.new()
	viewport_container.name = "Garden3DContainer"
	viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(viewport_container)

	sub_viewport = SubViewport.new()
	sub_viewport.name = "Garden3DViewport"
	sub_viewport.own_world_3d = true
	sub_viewport.msaa_3d = Viewport.MSAA_4X
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_container.add_child(sub_viewport)

	world_root = Node3D.new()
	world_root.name = "Garden3DWorld"
	sub_viewport.add_child(world_root)

	scene_container = Node3D.new()
	scene_container.name = "GardenSceneContainer"
	world_root.add_child(scene_container)

	camera = Camera3D.new()
	camera.name = "Garden3DCamera"
	camera.fov = 46.0
	camera.near = 0.25
	camera.far = 240.0
	camera.current = true
	world_root.add_child(camera)

func _build_overlay() -> void:
	overlay = Control.new()
	overlay.name = "Garden2DOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)

## 无缝热切换 5 大 3D 后花园/基地场景
func switch_scene(scene_id: String) -> void:
	var cfg := ChroniclesCatalog.garden_scene(scene_id)
	current_scene_id = str(cfg.get("id", ChroniclesCatalog.DEFAULT_GARDEN_SCENE_ID))
	focused_hero_id = ""
	resident_selected.emit("")

	# 立即卸载旧场景节点，保证同一帧完成新场景切换
	if is_instance_valid(scene_container):
		for c in scene_container.get_children():
			scene_container.remove_child(c)
			c.queue_free()

	scene_refs = BackyardGardenBuilder3D.build_scene(scene_container, current_scene_id)
	campfire_light = scene_refs.get("campfire_light", null)
	kitchen_light = scene_refs.get("kitchen_light", null)
	current_spots = scene_refs.get("spots", BackyardGardenBuilder3D.SPOTS_3D)
	current_bounds = scene_refs.get("bounds", Vector2(21.5, 21.5))
	elevated_zones = scene_refs.get("elevated_zones", [])

	manual_focus_target = cfg.get("camera_focus", Vector3(0.0, 1.2, -1.5))
	cam_focus_pos = manual_focus_target
	target_orbit_dist = float(cfg.get("camera_dist", 28.0))
	orbit_dist = target_orbit_dist
	orbit_yaw = 0.44
	orbit_pitch = 0.56

	# 切换场景后重建/重定位入驻英雄到新场景兴趣点
	sync_residents(true)
	scene_changed.emit(current_scene_id)

## 快捷视角切换："overview" 全览当前场景 / "kitchen" 近看小厨房 / "courtyard" 篝火庭院 / "tank_apron" 坦克演武坪
func focus_preset(preset: String) -> void:
	focused_hero_id = ""
	resident_selected.emit("")
	var cfg := ChroniclesCatalog.garden_scene(current_scene_id)
	match preset:
		"kitchen":
			manual_focus_target = scene_refs.get("kitchen_center", Vector3(-3.6, 1.3, -6.2))
			target_orbit_dist = 9.5
			orbit_yaw = 0.48
			orbit_pitch = 0.50
		"courtyard":
			manual_focus_target = scene_refs.get("courtyard_center", Vector3(0.4, 0.9, 1.2))
			target_orbit_dist = 15.0
			orbit_yaw = 0.35
			orbit_pitch = 0.52
		"tank_apron":
			manual_focus_target = scene_refs.get("tank_apron_center", Vector3(12.2, 0.8, 11.4))
			target_orbit_dist = 19.5
			orbit_yaw = 0.55
			orbit_pitch = 0.52
		_:
			manual_focus_target = cfg.get("camera_focus", Vector3(0.0, 1.2, -1.5))
			target_orbit_dist = float(cfg.get("camera_dist", 28.0))
			orbit_yaw = 0.44
			orbit_pitch = 0.56

func _behaviors_for_hero_in_scene(hid: String, hero: Dictionary, is_cleared: bool) -> Array:
	var scene_cfg := ChroniclesCatalog.garden_scene(current_scene_id)
	var scene_behaviors: Array = scene_cfg.get("behaviors", [])
	var out: Array = []
	if not scene_behaviors.is_empty():
		out = scene_behaviors.duplicate(true)
	else:
		out = (hero.get("garden_behaviors", []) as Array).duplicate(true)
		if out.is_empty():
			out = [{"id": "stroll", "label": "在 3D 花园中悠闲漫步", "anim": "Walk", "spot": "any", "line": "“后花园阳光正好。”"}]
		# 扩建后新增演武坪巡视彩蛋
		if current_scene_id == "garden":
			out.append({
				"id": "inspect_tank_apron",
				"label": "巡视东南重装坦克演武停放坪",
				"anim": "Guard",
				"spot": "tank_apron",
				"line": "“这片坦克坪够气派！以后天启、犀牛拉来都能停得舒舒服服！”",
			})
		# 通关专属彩蛋：追加凯旋纪念碑庆功行为！
		if is_cleared and current_spots.has("trophy"):
			out.append({
				"id": "celebrate_trophy",
				"label": "在红星凯旋纪念碑前举杯庆功",
				"anim": "Cheer",
				"spot": "trophy",
				"line": "“这一仗打得痛快！全基地挂机上限+2小时，军需券和核心翻倍往家搬！”",
			})
	return out

func _initial_pos_for_resident(hid: String, idx: int) -> Vector3:
	if current_scene_id == "garden":
		return Vector3(-3.6 + float(idx % 3) * 1.4, 0.35, -5.8) if hid == "E2" else Vector3(-1.5 + float(idx) * 1.6, 0.0, 2.2)
	var keys := current_spots.keys()
	if not keys.is_empty():
		var base: Vector3 = current_spots[keys[idx % keys.size()]]
		return Vector3(base.x + float(idx % 3 - 1) * 1.1, _floor_height_at(base), base.z)
	return Vector3(float(idx) * 1.5, 0.0, 0.0)

func sync_residents(reposition_existing: bool = false) -> void:
	# 通关任意列传后在 3D 后花园自动点亮红星凯旋纪念碑
	var trophy: Node3D = scene_refs.get("trophy_monument", null)
	if is_instance_valid(trophy):
		trophy.visible = ChroniclesProgress.cleared_cap_hours_bonus() > 0.0

	var ids := ChroniclesProgress.garden_residents()
	for existing_id in actors.keys():
		if not ids.has(existing_id):
			var old_a: Dictionary = actors[existing_id]
			var node: Node = old_a.get("node", null)
			if is_instance_valid(node):
				node.queue_free()
			actors.erase(existing_id)

	for idx in ids.size():
		var hid := str(ids[idx])
		var hero := ChroniclesCatalog.hero(hid)
		var is_cleared := ChroniclesProgress.is_hero_cleared(hid)
		var behaviors := _behaviors_for_hero_in_scene(hid, hero, is_cleared)
		if actors.has(hid):
			var a: Dictionary = actors[hid]
			a.behaviors = behaviors
			a.cleared = is_cleared
			if reposition_existing:
				var np := _initial_pos_for_resident(hid, idx)
				a.pos = np
				var node3d: Node3D = a.node
				if is_instance_valid(node3d):
					node3d.position = np
				_assign_behavior(a, 0)
			continue
		var b0: Dictionary = behaviors[0]
		var start_pos := _initial_pos_for_resident(hid, idx)
		var rig := _create_resident_3d_rig(hid, hero)
		var root_node: Node3D = rig.node
		root_node.position = start_pos
		world_root.add_child(root_node)

		actors[hid] = {
			"id": hid,
			"name": str(hero.get("name", hid)),
			"cleared": is_cleared,
			"node": root_node,
			"hero_visual": rig.hero_visual,
			"ring": rig.ring,
			"pos": start_pos,
			"target": _pick_spot_3d(str(b0.get("spot", "any"))),
			"yaw": 0.0,
			"state": "moving",
			"timer": 4.8,
			"walk_phase": 0.0,
			"behavior_idx": 0,
			"behavior": b0,
			"behaviors": behaviors,
			"greetings": hero.get("garden_greetings", ["“你好，指挥官！”"]),
			"bubble": str(b0.get("line", "")),
			"bubble_timer": 5.0,
		}
	if not focused_hero_id.is_empty() and not actors.has(focused_hero_id):
		focused_hero_id = ""
	_update_camera(1.0)
	if overlay != null:
		overlay.queue_redraw()

func _create_resident_3d_rig(hero_id: String, hero: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "GardenResident3D_" + hero_id

	var ring := MeshInstance3D.new()
	ring.name = "SelectionRing"
	var rm := TorusMesh.new()
	rm.inner_radius = 0.48
	rm.outer_radius = 0.56
	ring.mesh = rm
	ring.position = Vector3(0, 0.04, 0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(1.0, 0.84, 0.28, 0.92)
	ring.material_override = rmat
	ring.visible = false
	root.add_child(ring)

	# 统一使用铁潮原生英雄皮肤外观（1.76m 真实人物身高归一化，实时接入玩家阵营色）
	var hv := ChroniclesHero3DVisual.new()
	hv.name = "HeroOfficialVisual"
	root.add_child(hv)
	hv.setup(hero_id, ChroniclesCatalog.ally_house_hex(), 1.76)
	return {"node": root, "hero_visual": hv, "ring": ring}

func focus_hero(hero_id: String) -> void:
	if hero_id.is_empty() or not actors.has(hero_id):
		focused_hero_id = ""
		var cfg := ChroniclesCatalog.garden_scene(current_scene_id)
		manual_focus_target = cfg.get("camera_focus", Vector3(0.0, 1.2, -1.5))
		target_orbit_dist = float(cfg.get("camera_dist", 28.0))
	else:
		focused_hero_id = hero_id
		target_orbit_dist = 5.4
		var a: Dictionary = actors[focused_hero_id]
		behavior_updated.emit(focused_hero_id, str((a.behavior as Dictionary).get("label", "")), str(a.bubble))
	resident_selected.emit(focused_hero_id)

func greet_focused() -> String:
	if focused_hero_id.is_empty() or not actors.has(focused_hero_id):
		return ""
	var a: Dictionary = actors[focused_hero_id]
	var lines: Array = a.get("greetings", [])
	var line := str(lines[randi() % lines.size()]) if not lines.is_empty() else "“你好！”"
	a.state = "acting"
	a.timer = 4.4
	a.behavior = {"id": "greet", "label": "开心地向指挥官挥手致意", "anim": "Cheer", "spot": "any", "line": line}
	a.bubble = line
	a.bubble_timer = 4.8
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	behavior_updated.emit(focused_hero_id, str((a.behavior as Dictionary).get("label", "")), line)
	return line

func cycle_behavior_focused() -> Dictionary:
	if focused_hero_id.is_empty() or not actors.has(focused_hero_id):
		return {}
	var a: Dictionary = actors[focused_hero_id]
	var behaviors: Array = a.get("behaviors", [])
	if behaviors.is_empty():
		return {}
	var next_idx := (int(a.behavior_idx) + 1) % behaviors.size()
	_assign_behavior(a, next_idx)
	var b: Dictionary = a.behavior
	behavior_updated.emit(focused_hero_id, str(b.get("label", "")), str(a.bubble))
	return b

func rotate_orbit(delta_yaw: float, delta_pitch: float = 0.0) -> void:
	orbit_yaw += delta_yaw
	orbit_pitch = clampf(orbit_pitch + delta_pitch, 0.22, 1.18)

func zoom_orbit(delta_dist: float) -> void:
	var min_d := 3.6 if not focused_hero_id.is_empty() else 7.0
	var max_d := 14.0 if not focused_hero_id.is_empty() else 46.0
	target_orbit_dist = clampf(target_orbit_dist + delta_dist, min_d, max_d)

func get_actor_snapshot(hero_id: String) -> Dictionary:
	if not actors.has(hero_id):
		return {}
	var a: Dictionary = actors[hero_id]
	return {
		"id": hero_id,
		"name": str(a.name),
		"state": str(a.state),
		"behavior_id": str((a.behavior as Dictionary).get("id", "")),
		"behavior_label": str((a.behavior as Dictionary).get("label", "")),
		"bubble": str(a.bubble),
		"pos": a.pos,
	}

func _assign_behavior(a: Dictionary, idx: int) -> void:
	var behaviors: Array = a.get("behaviors", [])
	if behaviors.is_empty():
		return
	var safe_idx := posmod(idx, behaviors.size())
	var b: Dictionary = behaviors[safe_idx]
	a.behavior_idx = safe_idx
	a.behavior = b
	a.target = _pick_spot_3d(str(b.get("spot", "any")))
	a.state = "moving"
	a.timer = randf_range(4.5, 7.6)
	a.bubble = str(b.get("line", ""))
	a.bubble_timer = 5.0

func _pick_spot_3d(spot_key: String) -> Vector3:
	var spots := current_spots if not current_spots.is_empty() else BackyardGardenBuilder3D.SPOTS_3D
	if spots.has(spot_key):
		var base: Vector3 = spots[spot_key]
		if spot_key.begins_with("kitchen_"):
			return base + Vector3(randf_range(-0.35, 0.35), 0.0, randf_range(-0.25, 0.25))
		var ang := randf() * TAU
		var rad := 2.0 if spot_key == "campfire" else (2.4 if spot_key == "tank_apron" else 1.25)
		return Vector3(
			clampf(base.x + cos(ang) * rad, -current_bounds.x, current_bounds.x),
			0.0,
			clampf(base.z + sin(ang) * rad, -current_bounds.y, current_bounds.y)
		)
	return Vector3(randf_range(-current_bounds.x * 0.65, current_bounds.x * 0.65), 0.0, randf_range(-current_bounds.y * 0.55, current_bounds.y * 0.55))

## 依据当前场景的抬升区（如小厨房木地板、池塘木桥）自动平滑抬升脚底高度
func _floor_height_at(p: Vector3) -> float:
	for z_raw in elevated_zones:
		var z: Dictionary = z_raw
		if p.x >= float(z.get("min_x", 0.0)) and p.x <= float(z.get("max_x", 0.0)) and p.z >= float(z.get("min_z", 0.0)) and p.z <= float(z.get("max_z", 0.0)):
			return float(z.get("y", 0.0))
	return 0.0

var _last_house_hex: String = ""

func refresh_house_color() -> void:
	_last_house_hex = HouseColor.player_hex
	var ally_col := ChroniclesCatalog.ally_house_color()
	for hid in actors.keys():
		var a: Dictionary = actors[hid]
		var hv = a.get("hero_visual", null)
		if hv != null and is_instance_valid(hv) and hv.has_method("set_house_color"):
			hv.set_house_color(ally_col)
	if is_instance_valid(world_root):
		ChroniclesRa3Props.refresh_tree_house_color(world_root, ally_col)

func _process(dt: float) -> void:
	if _last_house_hex != HouseColor.player_hex:
		refresh_house_color()
	step_garden(dt)

func step_garden(dt: float) -> void:
	clock += dt
	if is_instance_valid(campfire_light):
		campfire_light.light_energy = 1.18 + sin(clock * 8.5) * 0.15
	if is_instance_valid(kitchen_light):
		kitchen_light.light_energy = 1.10 + sin(clock * 3.8) * 0.08

	for hid in actors.keys():
		var a: Dictionary = actors[hid]
		if float(a.bubble_timer) > 0.0:
			a.bubble_timer = maxf(0.0, float(a.bubble_timer) - dt)

		var pos: Vector3 = a.pos
		var target: Vector3 = a.target
		var moving := str(a.state) == "moving"
		if moving:
			var delta := target - pos
			delta.y = 0.0
			var dist := delta.length()
			if dist <= 0.28:
				var landed := Vector3(target.x, _floor_height_at(target), target.z)
				a.pos = landed
				a.state = "acting"
				a.timer = randf_range(4.4, 7.6)
				a.bubble = str((a.behavior as Dictionary).get("line", ""))
				a.bubble_timer = 5.2
				var skey := str((a.behavior as Dictionary).get("spot", "any"))
				if skey == "kitchen_stove" or skey == "kitchen_counter":
					a.yaw = 0.0 # 面朝北侧灶台/料理台
				elif current_spots.has(skey):
					var to_spot: Vector3 = (current_spots[skey] as Vector3) - landed
					if to_spot.length_squared() > 0.04:
						a.yaw = atan2(-to_spot.x, -to_spot.z)
				if hid == focused_hero_id:
					behavior_updated.emit(hid, str((a.behavior as Dictionary).get("label", "")), str(a.bubble))
			else:
				var dir := delta / dist
				var next_xz := pos + dir * minf(dist, 2.45 * dt)
				next_xz.y = lerpf(pos.y, _floor_height_at(next_xz), minf(1.0, dt * 12.0))
				a.pos = next_xz
				var desired_yaw := atan2(-dir.x, -dir.z)
				a.yaw = lerp_angle(float(a.yaw), desired_yaw, minf(1.0, dt * 8.0))
				a.walk_phase = float(a.walk_phase) + dt * 7.5
		else:
			a.timer = float(a.timer) - dt
			if float(a.timer) <= 0.0:
				var behaviors: Array = a.get("behaviors", [])
				var next_idx := randi() % maxi(1, behaviors.size())
				if behaviors.size() > 1 and next_idx == int(a.behavior_idx):
					next_idx = (next_idx + 1) % behaviors.size()
				_assign_behavior(a, next_idx)
				if hid == focused_hero_id:
					behavior_updated.emit(hid, str((a.behavior as Dictionary).get("label", "")), str(a.bubble))

	# 先更新本帧 3D 轨道相机，再用最新相机矩阵同步全部角色精灵与挂件（杜绝拖拽镜头时挂件滞后甩尾）
	_update_camera(dt)
	var cam_pos := camera.global_position if camera != null else Vector3(0, 10, 16)
	for hid in actors.keys():
		_apply_actor_3d_pose(actors[hid], dt, cam_pos)

	if overlay != null:
		overlay.queue_redraw()

func _apply_actor_3d_pose(a: Dictionary, dt: float, cam_pos: Vector3) -> void:
	var root: Node3D = a.node
	if not is_instance_valid(root):
		return
	root.position = a.pos
	root.rotation.y = float(a.yaw)

	var ring: MeshInstance3D = a.ring
	if is_instance_valid(ring):
		ring.visible = str(a.id) == focused_hero_id

	var hv: ChroniclesHero3DVisual = a.hero_visual
	var is_moving := str(a.state) == "moving"
	if is_instance_valid(hv):
		var anim_name := "Walk" if is_moving else str((a.behavior as Dictionary).get("anim", "Guard"))
		hv.set_prone_armor_active(anim_name == "Prone")
		hv.play(anim_name, 10.0 if is_moving else 8.5, true)
		var fwd := Vector3(-sin(float(a.yaw)), 0.0, -cos(float(a.yaw)))
		hv.update_visual(dt, fwd, cam_pos)

func _update_camera(dt: float) -> void:
	if camera == null:
		return
	var desired_focus := manual_focus_target
	if not focused_hero_id.is_empty() and actors.has(focused_hero_id):
		desired_focus = (actors[focused_hero_id] as Dictionary).pos + Vector3(0.0, 1.15, 0.0)
	cam_focus_pos = cam_focus_pos.lerp(desired_focus, minf(1.0, dt * 6.5))
	orbit_dist = lerpf(orbit_dist, target_orbit_dist, minf(1.0, dt * 6.5))

	var horiz := cos(orbit_pitch) * orbit_dist
	var cam_offset := Vector3(sin(orbit_yaw) * horiz, sin(orbit_pitch) * orbit_dist, cos(orbit_yaw) * horiz)
	camera.position = cam_focus_pos + cam_offset
	camera.look_at(cam_focus_pos, Vector3.UP)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_orbit(-1.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_orbit(1.5)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_last_mouse_pos = mb.position
			else:
				var was_click := _dragging and not _drag_moved and mb.button_index == MOUSE_BUTTON_LEFT
				_dragging = false
				if was_click:
					_pick_resident_at(mb.position)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var rel: Vector2 = mm.position - _last_mouse_pos
		_last_mouse_pos = mm.position
		if rel.length() > 2.0:
			_drag_moved = true
		rotate_orbit(-rel.x * 0.0075, rel.y * 0.0055)

func _pick_resident_at(screen_pos: Vector2) -> void:
	if camera == null:
		return
	var best_id := ""
	var best_d := 56.0
	for hid in actors.keys():
		var wpos: Vector3 = (actors[hid] as Dictionary).pos + Vector3(0.0, 1.0, 0.0)
		if camera.is_position_behind(wpos):
			continue
		var sp := camera.unproject_position(wpos)
		var d := sp.distance_to(screen_pos)
		if d < best_d:
			best_d = d
			best_id = str(hid)
	if not best_id.is_empty():
		focus_hero(best_id)

func _draw_overlay() -> void:
	if camera == null:
		return
	var font := ThemeDB.fallback_font
	if actors.is_empty():
		var txt := "3D 后花园与小厨房静候英雄入驻 · 解锁任意「英雄列传」即可安排入驻，通关更享产出 ×1.50~×1.75 与挂机上限 +2h"
		var fsize := 15
		var tsize := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var pad_x := 22.0
		var pad_y := 10.0
		var box_w := minf(overlay.size.x - 32.0, tsize.x + pad_x * 2.0)
		var box_h := tsize.y + pad_y * 2.0
		var cx := overlay.size.x * 0.5
		var by := overlay.size.y - box_h - 98.0
		var bg_rect := Rect2(Vector2(cx - box_w * 0.5, by), Vector2(box_w, box_h))
		overlay.draw_rect(bg_rect, Color(0.05, 0.07, 0.10, 0.86))
		overlay.draw_rect(bg_rect, Color(0.95, 0.78, 0.34, 0.85), false, 1.5)
		overlay.draw_string(font, Vector2(bg_rect.position.x + pad_x, bg_rect.position.y + pad_y + font.get_ascent(fsize)), txt, HORIZONTAL_ALIGNMENT_CENTER, box_w - pad_x * 2.0, fsize, Color(1.0, 0.95, 0.80))
		return

	for hid in actors.keys():
		var a: Dictionary = actors[hid]
		var head_world: Vector3 = (a.pos as Vector3) + Vector3(0.0, 2.25, 0.0)
		if camera.is_position_behind(head_world):
			continue
		var sp := camera.unproject_position(head_world)
		var is_focused := str(hid) == focused_hero_id

		var name_txt := ("★ " + str(a.name)) if bool(a.get("cleared", false)) else str(a.name)
		var nfsize := 15 if is_focused else 13
		var nsz := font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, nfsize)
		var nrect := Rect2(sp + Vector2(-(nsz.x + 16.0) * 0.5, -10.0), Vector2(nsz.x + 16.0, nsz.y + 6.0))
		overlay.draw_rect(nrect, Color(0.05, 0.07, 0.10, 0.78))
		overlay.draw_string(font, Vector2(nrect.position.x + 8.0, nrect.position.y + 3.0 + font.get_ascent(nfsize)), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, nfsize, Color(1.0, 0.92, 0.56))

		var bubble := str(a.bubble)
		if not bubble.is_empty() and (float(a.bubble_timer) > 0.0 or is_focused):
			var bfsize := 13
			var bsz := font.get_string_size(bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, bfsize)
			var bw := minf(overlay.size.x - 24.0, bsz.x + 24.0)
			var bh := bsz.y + 12.0
			var bx := clampf(sp.x - bw * 0.5, 12.0, maxf(12.0, overlay.size.x - bw - 12.0))
			var brect := Rect2(Vector2(bx, sp.y - bh - 18.0), Vector2(bw, bh))
			overlay.draw_rect(brect, Color(0.06, 0.08, 0.12, 0.90))
			overlay.draw_rect(brect, Color(1.0, 0.82, 0.30, 0.92), false, 1.5)
			overlay.draw_string(font, Vector2(brect.position.x + 12.0, brect.position.y + 6.0 + font.get_ascent(bfsize)), bubble, HORIZONTAL_ALIGNMENT_LEFT, bw - 24.0, bfsize, Color(1.0, 0.96, 0.86))

func _mat(col: Color, rough: float = 0.85, metallic: float = 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	return m

func _add_box(parent: Node3D, p_name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = p_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi
