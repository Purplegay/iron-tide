extends Node
## 无头回归测试：专项验证《铁潮：战区指挥》底部全员动态模型（VXL/SHP/建筑）与按住提示拖动行军体验。

const WorldMap = preload("res://scripts/warzone/world_map.gd")
const UnitModelViewScript = preload("res://scripts/warzone/unit_model_view.gd")

var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("[FAIL] " + label)
	else:
		print("[PASS] " + label)

func _collect_model_views(root: Node, out: Array) -> void:
	if root is Control and root.get_script() == UnitModelViewScript:
		out.append(root)
	for c in root.get_children():
		_collect_model_views(c, out)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func run() -> void:
	print("=== 开始验证《铁潮：战区指挥》底部全员动态模型与拖动行军体验 ===")
	GM.cmd_set_warzone_slg_unlocked(true)
	Warzone.reset_campaign()
	check(Warzone.start_new("allied", 20261130), "初始化新战区存档成功")

	var ui = load("res://scenes/warzone.tscn").instantiate()
	add_child(ui)
	ui.set_deferred("size", Vector2(1600.0, 900.0))
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. 验证底部指挥坞全员默认开启实时动态（涵盖未选中部队卡、MCV 卡、VXL 载具与 SHP 步兵）
	var mvs: Array = []
	_collect_model_views(ui.dock_panel, mvs)
	check(mvs.size() >= 10, "底部指挥坞成功挂载全部部队/MCV 与军团成员模型（共 %d 个）" % mvs.size())
	var all_anim := true
	var vxl_changed := 0
	var shp_changed := 0
	var sig_before: Dictionary = {}
	for mv in mvs:
		if not mv.spin_enabled:
			all_anim = false
		sig_before[mv.get_instance_id()] = mv._current_anim_signature()
	check(all_anim, "底部指挥坞全员模型卡（含未选中军团/MCV 卡）均已默认开启动态动画")

	for mv in mvs:
		mv._process(0.35)
		var after_sig: String = mv._current_anim_signature()
		var before_sig: String = str(sig_before.get(mv.get_instance_id(), ""))
		var art := RA2Art.art(mv.entity_id)
		if after_sig != before_sig:
			if str(art.get("kind", "")) == "vxl":
				vxl_changed += 1
			elif not mv.is_building:
				shp_changed += 1
	check(vxl_changed >= 5, "底部 VXL 载具/MCV 在 0.35s 内流畅切帧旋转（已变化 %d 张）" % vxl_changed)
	check(shp_changed >= 2, "底部 SHP 步兵（大兵/重装大兵等）在 0.35s 内真实播放行进/待机动态帧（已变化 %d 张）" % shp_changed)

	# 2. 验证 MCV 展开后底部设施建筑卡同样开启原生工作动画
	check(Warzone.deploy_mcv("mcv_1"), "展开 MCV-1 为前线基地")
	ui.selected_actor_kind = "mcv"
	ui.selected_actor_id = "mcv_1"
	ui._rebuild()
	await get_tree().process_frame
	var bld_mvs: Array = []
	_collect_model_views(ui.dock_panel, bld_mvs)
	var bld_cnt := 0
	var bld_all_anim := true
	var bld_animated_frames := 0
	for mv in bld_mvs:
		if mv.is_building:
			bld_cnt += 1
			if not mv.spin_enabled:
				bld_all_anim = false
			var b0: String = mv._current_anim_signature()
			mv._process(0.45)
			if mv._current_anim_signature() != b0:
				bld_animated_frames += 1
	check(bld_cnt >= 4 and bld_all_anim, "MCV 展开基地后底部设施建筑卡全员开启动态（共 %d 座建筑卡）" % bld_cnt)
	check(bld_animated_frames >= 1, "带原版 activeanim 的建筑卡在底部指挥坞自动播放工作帧动画（已变化 %d 座）" % bld_animated_frames)

	# 切回第一装甲集群准备测试拖动行军
	var mc = ui.map_canvas
	var leg1 := Warzone.get_legion("legion_1")
	var from_node := str(leg1.node)
	var target_node := ""
	for nb: String in WorldMap.neighbors(from_node):
		var chk := Warzone.can_move_legion("legion_1", nb)
		if chk.ok and not bool(chk.get("is_combat", false)):
			target_node = nb
			break
	if target_node.is_empty():
		for nb: String in WorldMap.neighbors(from_node):
			if Warzone.can_move_legion("legion_1", nb).ok:
				target_node = nb
				break
	check(not target_node.is_empty(), "找到第一装甲集群的合法相邻行军目标：%s → %s" % [from_node, target_node])

	ui.selected_actor_kind = "legion"
	ui.selected_actor_id = "legion_1"
	ui.selected_node = from_node
	ui._rebuild()
	await get_tree().process_frame

	var p_from: Vector2 = mc.node_screen_pos(from_node)
	var p_to: Vector2 = mc.node_screen_pos(target_node)

	# 3. 悬停测试：鼠标移到可行动部队节点上自动切换拖拽抓手光标
	var ev_hover := InputEventMouseMotion.new()
	ev_hover.position = p_from
	mc._gui_input(ev_hover)
	check(mc.mouse_default_cursor_shape == Control.CURSOR_DRAG, "鼠标悬停在可行动部队上时切换为拖拽抓手光标提示")

	# 4. 按下瞬间（0px 未拖出）：立刻进入按住抓起态并驱动按压波纹与提示绘制
	var ev_down := InputEventMouseButton.new()
	ev_down.button_index = MOUSE_BUTTON_LEFT
	ev_down.pressed = true
	ev_down.position = p_from
	mc._gui_input(ev_down)
	mc._process(0.16)
	check(mc._dragging and not mc._drag_started and mc._drag_from_node == from_node and mc._drag_press_time > 0.0, "左键按在部队上瞬间进入按住抓取态并启动抓取波纹提示")
	var ghost_vis: Dictionary = mc._drag_actor_visual_info()
	var ghost_tex: Texture2D = UnitModelViewScript.build_sprite3d_texture(str(ghost_vis.unit_id), false, ghost_vis.color, 0.375, true)
	check(ghost_tex != null and not str(ghost_vis.name).is_empty(), "拖动幽灵预览成功加载领衔红警单位高清纹理（%s）" % str(ghost_vis.unit_id))

	# 5. 轻轻拖出 8px（>4px 阈值）：立刻激活正式拖动并切为移动光标
	var ev_move_small := InputEventMouseMotion.new()
	ev_move_small.position = p_from + Vector2(8.0, 0.0)
	mc._gui_input(ev_move_small)
	check(mc._drag_started and mc.mouse_default_cursor_shape == Control.CURSOR_MOVE, "轻拉超过 4px 立刻进入拖动行军态并切换移动光标")

	# 6. 拖至合法目标附近（故意偏离 52px 测试 82px 宽松磁吸与 3D 弧线+落点光环）
	var near_target := p_to + Vector2(36.0, -32.0)
	var ev_move_snap := InputEventMouseMotion.new()
	ev_move_snap.position = near_target
	mc._gui_input(ev_move_snap)
	await get_tree().process_frame
	check(mc._snap_drag_target(near_target) == target_node, "拖至合法相邻点 52px 内精准磁吸锁定目标节点")
	check(mc.stage_3d._drag_root.get_child_count() >= 17, "3D 沙盘同步生成高亮度加粗抛物线弧与落点 3D 发光目标环")

	# 7. 松手执行行军，验证位置推进、AP 扣减及行军尾迹播放与自动消散
	var ap_before := int(Warzone.get_legion("legion_1").get("ap", 0))
	var ev_up := InputEventMouseButton.new()
	ev_up.button_index = MOUSE_BUTTON_LEFT
	ev_up.pressed = false
	ev_up.position = near_target
	mc._gui_input(ev_up)
	await get_tree().process_frame
	var leg1_after := Warzone.get_legion("legion_1")
	check(not mc._dragging and not mc._drag_started, "松手后拖动状态干净复位")
	if Warzone.is_realtime_mode():
		var has_rt_march := false
		for rm: Dictionary in Warzone.state.get("rt_marches", []):
			if str(rm.get("actor_id", "")) == "legion_1" and target_node in rm.get("path", []):
				has_rt_march = true
				break
		check(has_rt_march, "实时模式下松手后立刻启动沿公路前往 %s 的实时行军队列" % target_node)
	else:
		check(int(leg1_after.get("ap", 0)) == ap_before - 1 and (str(leg1_after.node) == target_node or str(Warzone.state.get("phase", "")) == "engagements"), "松手后精准执行行军/开战并消耗 1 点 AP")
	check(mc._move_trails.size() >= 1, "拖动行军成功后立即播放起点→终点发光行军尾迹与落点涟漪")
	mc._process(0.70)
	check(mc._move_trails.is_empty(), "行军尾迹动画播放结束后自动清理释放")

	ui.queue_free()
	await get_tree().process_frame
	print("=== 战区底部全员动态与拖动行军验证汇总：%d / %d 通过，%d 失败 ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
