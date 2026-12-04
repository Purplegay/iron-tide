extends Node
## Verifies RA3 / C&C4 LMB+RMB formation chord across both RA2 2D and RA3 3D stage paths,
## including C&C4 scale preservation, 3D hologram preview lifecycle, and 3-era cursor sync.

const MeshView = preload("res://scripts/world/formation_mesh_view.gd")
const Ra3Cursor = preload("res://scripts/ui/ra3_targeting.gd")
const Cnc4Cursor = preload("res://scripts/ui/cnc4_targeting.gd")

class Stage3DProbe extends Ra3World3DStage:
	func init_probe(p_battle) -> void:
		battle = p_battle
		ready_ok = true
		world_px_per_3d = 11.0
		map_center_2d = Vector2(float(battle.map_size) * 0.5, float(battle.map_size) * 0.5)
		water_y_3d = -1.0
		vw = 4
		vh = 4
		heights = PackedFloat32Array()
		heights.resize(16)
		heights.fill(0.0)
		_root_3d = Node3D.new()
		add_child(_root_3d)
		_camera_3d = Camera3D.new()
		_root_3d.add_child(_camera_3d)
		_camera_3d.look_at_from_position(Vector3(0.0, 44.0, 34.0), Vector3.ZERO, Vector3.UP)
		set_process(false)

	func screen_to_world_2d(screen_pos: Vector2) -> Vector2:
		return Vector2(1200.0 + (screen_pos.x - 600.0) * 1.2, 1200.0 + (screen_pos.y - 400.0) * 1.2)

	func _point_over_hud(sp: Vector2) -> bool:
		return sp.x >= 1322.0

class Mock3DModel extends Node:
	const BODY_MASK_LAYER := 4
	var actor = null
	var hull: Node3D
	var camera: Camera3D
	var draw_rect := Rect2(-74, -74, 148, 148)
	var turret_bones: Array[int] = [1]

	func setup_mock(p_actor, scale_val: float) -> void:
		actor = p_actor
		hull = Node3D.new()
		hull.scale = Vector3.ONE * scale_val
		add_child(hull)
		var sk := Skeleton3D.new()
		hull.add_child(sk)
		sk.add_bone("ROOT")
		sk.set_bone_rest(0, Transform3D.IDENTITY)
		sk.add_bone("GAB_BODY")
		sk.set_bone_parent(1, 0)
		sk.set_bone_rest(1, Transform3D.IDENTITY)
		sk.set_bone_pose(1, Transform3D(Basis(Vector3.UP, 1.25), Vector3.ZERO))
		var mi := MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		mi.layers = 1 | BODY_MASK_LAYER
		var skin := Skin.new()
		skin.add_bind(0, Transform3D.IDENTITY)
		skin.add_bind(1, Transform3D.IDENTITY)
		mi.skin = skin
		hull.add_child(mi)
		mi.skeleton = mi.get_path_to(sk)
		camera = Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 98.0
		camera.near = 10.0
		camera.far = 480.0
		camera.position = Vector3(0, 88, 138.56406)
		add_child(camera)

var checks := 0
var failed := 0

func _check(ok: bool, label: String, detail = null) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", label, " ", detail)

func _ready() -> void:
	call_deferred("_run")

func _mb(pos: Vector2, btn: MouseButton, pressed: bool, mask: int) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_index = btn
	ev.pressed = pressed
	ev.button_mask = mask
	return ev

func _mm(pos: Vector2, rel: Vector2, mask: int) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = rel
	ev.button_mask = mask
	return ev

func _run() -> void:
	var output_dir := OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		push_error("Use the isolated validation runner.")
		get_tree().quit(2)
		return
	await get_tree().process_frame
	var stage_vp := SubViewport.new()
	stage_vp.size = Vector2i(1600, 900)
	stage_vp.world_2d = World2D.new()
	stage_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage_vp)

	BattleRequest.configure_skirmish(MatchRules.EXTENDED, {"map_size": 3200, "fog_of_war": false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	stage_vp.add_child(screen)
	var battle = screen.battle
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	battle.process_mode = Node.PROCESS_MODE_ALWAYS
	battle.set_process(false)
	battle.set_physics_process(false)
	battle.camera.position = Vector2(1600, 1600)
	battle.camera.reset_smoothing()
	battle.camera.force_update_scroll()
	get_window().focus_entered.emit()

	# 1. Spawn mixed RA3 Soviet + C&C4 GDI + RA2 units
	var center := Vector2(1600, 1600)
	battle.clear_selection()
	var ra3_u = battle.spawn_unit("R3S_HAMMER", "ally", center + Vector2(-120, -40))
	var cnc4_u = battle.spawn_unit("C4GDI_TITAN", "ally", center + Vector2(-120, 40))
	var ra2_u = battle.spawn_unit("MTNK", "ally", center + Vector2(-120, 120))
	for u in [ra3_u, cnc4_u, ra2_u]:
		u.process_mode = Node.PROCESS_MODE_ALWAYS
		u.set_physics_process(false)
		battle.select_unit(u, true)

	# 2. Verify MeshView preserves cnc4_scale, camera near/far, and resets native turret_bones
	var mock := Mock3DModel.new()
	add_child(mock)
	mock.setup_mock(cnc4_u, 0.74)
	var mv := MeshView.new()
	add_child(mv)
	mv.build(mock)
	_check(mv.hull.scale.is_equal_approx(Vector3.ONE * 0.74), "MeshView preserves cnc4_scale", mv.hull.scale)
	var mv_cam: Camera3D = null
	var mv_sk: Skeleton3D = null
	for c in mv.get_children():
		if c is Camera3D: mv_cam = c
	for c in mv.hull.get_children():
		if c is Skeleton3D: mv_sk = c
	_check(mv_cam != null and is_equal_approx(mv_cam.near, 10.0) and is_equal_approx(mv_cam.far, 480.0), "MeshView copies camera near/far")
	_check(mv_sk != null and mv_sk.get_bone_pose(1).basis.is_equal_approx(Basis.IDENTITY), "MeshView resets native turret_bones pose")
	mv.queue_free()

	# 3. Verify 2D RA2 path with cnc4_pending_power guard + 14px natural slop + 3-era cursor sync
	var g = battle.formation_gesture
	battle.cnc4_pending_power = "SpecialPower_GDI_IonCannon"
	battle.dragging = true
	battle.drag_start_screen = Vector2(680, 420)
	_check(not g.handle(battle, _mb(Vector2(680, 420), MOUSE_BUTTON_RIGHT, true, MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)), "cnc4_pending_power blocks formation chord")
	battle.cnc4_pending_power = ""
	battle.dragging = true
	battle.drag_start_screen = Vector2(680, 420)
	# 10px slight hand movement before second key press (within 14px SELECTION_CLICK_SLOP)
	_check(g.handle(battle, _mb(Vector2(690, 420), MOUSE_BUTTON_RIGHT, true, MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)), "2D left-first chord accepts 10px natural slop")
	_check(g.held == (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT) and g.assigned.size() == 3, "2D chord assigns all 3 cross-era units")
	# Cursor check during held formation for RA3 & C&C4
	battle.select_unit(ra3_u, false)
	_check(battle.command_cursor.resolve(center) == "move", "BattleCursor resolves move during formation chord")
	_check(Ra3Cursor.pointer(battle, "move") == "MoveTo", "RA3 cursor maps formation move to MoveTo")
	battle.select_unit(cnc4_u, false)
	_check(Cnc4Cursor.pointer(battle, "move") == "MoveTo", "C&C4 cursor maps formation move to MoveTo")
	# Restore selection and cancel cleanly
	battle.clear_selection()
	for u in [ra3_u, cnc4_u, ra2_u]: battle.select_unit(u, true)
	battle.cancel_pointer_gestures()
	_check(g.held == 0 and g.assigned.is_empty(), "cancel_pointer_gestures resets formation state")

	# 4. Verify RA3 3D stage path (both left-first and right-first chords, 3D hologram lifecycle, Esc cancel, sidebar release)
	var probe := Stage3DProbe.new()
	add_child(probe)
	probe.init_probe(battle)
	battle.stage_3d = probe
	# Attach mock 3D model to cnc4_u so formation_preview spawns a real model3d hologram
	cnc4_u.set("_ra3_model", null) # ensure safe baseline first
	var mock_ra3 := Ra3UnitModel.new()
	mock_ra3.actor = cnc4_u
	mock_ra3.hull = mock.hull.duplicate()
	add_child(mock_ra3)
	mock_ra3.set_process(false)
	mock_ra3.add_child(mock_ra3.hull)
	cnc4_u._ra3_model = mock_ra3

	for first_btn in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		for u in [ra3_u, cnc4_u, ra2_u]: u.order_stop()
		var p0 := Vector2(640, 400)
		var p1 := Vector2(650, 400) # 10px slop
		if first_btn == MOUSE_BUTTON_LEFT:
			probe._box_selecting = true
			probe._box_start_screen = p0
			probe._box_curr_screen = p0
			var ok_take: bool = g.handle_3d(battle, probe, _mb(p1, MOUSE_BUTTON_RIGHT, true, MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT))
			_check(ok_take, "3D stage left-first chord takes ownership")
		else:
			probe._panning = true
			probe._box_start_screen = p0
			var ok_take: bool = g.handle_3d(battle, probe, _mb(p1, MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT))
			_check(ok_take, "3D stage right-first chord takes ownership")
		_check(not probe._box_selecting and not probe._panning, "3D chord clears box_selecting and panning")
		_check(g.held == (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT) and g.assigned.size() == 3, "3D chord populates 3 slots")
		_check(g.preview_root == null, "3D stage does not spawn 2D SubViewport preview_root")

		# Drag horizontally +90px (rotates +90 deg) and vertically -60px (widens to 3 cols)
		var p_drag := p1 + Vector2(90, -60)
		_check(g.handle_3d(battle, probe, _mm(p_drag, Vector2(90, -60), MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)), "3D chord handles drag motion")
		var expected_heading: float = g.heading
		var expected_slots: Dictionary = g.assigned.duplicate()
		_check(g.columns == 3 and absf(angle_difference(g.initial_heading, expected_heading) - PI * 0.5) < 0.001, "3D drag rotates heading and widens columns")

		# Sync 3D formation hologram preview
		probe.formation_preview.sync(probe, battle)
		_check(probe.formation_preview._entries.size() == 3, "3D formation preview spawns 3 entries", probe.formation_preview._entries.size())
		var c4_rec: Dictionary = probe.formation_preview._entries.get(cnc4_u.get_instance_id(), {})
		_check(c4_rec.get("kind", "") == "model3d", "C&C4 unit uses real 3D hologram in 3D stage", c4_rec.get("kind", ""))
		_check(c4_rec.get("hull_scale", Vector3.ZERO).is_equal_approx(Vector3.ONE * 0.74), "3D hologram preserves cnc4_scale")

		# Release first button keeps preview; release second button even over sidebar commits orders
		var second_btn := MOUSE_BUTTON_RIGHT if first_btn == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_LEFT
		var first_mask := 1 << (int(first_btn) - 1)
		var second_mask := 1 << (int(second_btn) - 1)
		_check(g.handle_3d(battle, probe, _mb(Vector2(1420, 400), first_btn, false, second_mask)), "3D first release handled")
		_check(g.held == second_mask and not ra3_u.has_move_order, "3D first release preserves preview")
		_check(g.handle_3d(battle, probe, _mb(Vector2(1420, 400), second_btn, false, 0)), "3D second release over sidebar handled")
		_check(g.held == 0, "3D second release ends chord")
		for u in [ra3_u, cnc4_u, ra2_u]:
			_check(u.has_move_order and u.move_target.distance_to(expected_slots[u]) < 2.0 and is_equal_approx(float(u.special.get("formation_heading", INF)), expected_heading), "3D chord commits move slot and heading for " + u.unit_id)
		probe.formation_preview.sync(probe, battle)
		_check(probe.formation_preview._entries.is_empty() and probe.formation_preview._host_3d == null, "3D formation preview cleans up all nodes after release")

	# 5. Verify Escape cancels in 3D stage without issuing move orders
	for u in [ra3_u, cnc4_u, ra2_u]: u.order_stop()
	probe._box_selecting = true
	probe._box_start_screen = Vector2(640, 400)
	g.handle_3d(battle, probe, _mb(Vector2(640, 400), MOUSE_BUTTON_RIGHT, true, MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT))
	probe.formation_preview.sync(probe, battle)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	_check(g.handle_3d(battle, probe, esc), "3D chord consumes Escape")
	probe.formation_preview.sync(probe, battle)
	_check(g.held == 0 and probe.formation_preview._entries.is_empty() and not ra3_u.has_move_order, "Escape cancels 3D formation without order and clears holograms")

	cnc4_u._ra3_model = null
	mock_ra3.queue_free()
	mock.queue_free()
	battle.stage_3d = null
	probe.queue_free()
	screen.queue_free()

	print("FORMATION_3D_CNC4 checks=%d failed=%d" % [checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
