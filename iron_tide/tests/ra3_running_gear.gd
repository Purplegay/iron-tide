extends Node
const Expansion = preload("res://scripts/units/ra3_expansion_model.gd")
const WHEELS := {"R3S_FROG":4,"R3S_SPUT":6,"R3S_MINER":6,"R3S_BIKE":3}
const WALK := {"R3S_SICKLE":"WLKA","R3S_RAY":"WLKA","R3S_DRONE":"RUNA","R3REAPER":"WLKA"}
const TRACKS := ["R3S_FROG","R3S_HAMMER","R3S_MCV","R3S_V4","R3S_GRIND","R3APOC","R3TESLA","R3FUTURE","R3MIRAGE"]
var failed := 0
var checks := 0
var w

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ",label)

func tick(m, count := 1) -> void:
	for i in count: m._process(0.1)

func wheel_pose(m) -> Array:
	var result := []
	for b in m.running_gear.wheels: result.append(m.rig.get_bone_pose_rotation(b))
	return result

func bones(m) -> Array:
	var result := []
	for i in m.rig.get_bone_count(): result.append(m.rig.get_bone_pose(i))
	return result

func exercise(id: String) -> void:
	var start := Vector2(1670,1450)
	var u = w.spawn_unit(id,"ally",start)
	u.visible = true
	u.hull_angle = 0.0
	var m = Ra3UnitModel.new() if id == "R3MIRAGE" else Expansion.new()
	m.actor = u
	u.add_child(m)
	m._build()
	m.set_process(false)
	tick(m, 3)
	var before := failed
	var first := wheel_pose(m) if id in WHEELS else []
	u.velocity = Vector2.RIGHT * 60
	u.global_position += Vector2.RIGHT * 6
	tick(m)
	if id in WALK:
		var pose := bones(m)
		tick(m, 4)
		check(m.clip_name == WALK[id] and pose != bones(m),id+" 行走骨骼 "+m.clip_name)
	if id in TRACKS:
		var mat: ShaderMaterial
		if id == "R3MIRAGE": mat = m._tread_material
		elif id == "R3TESLA": mat = m.parts.TREADSMOVE.material_override
		else: mat = m.parts.NEWSKIN_TREADS.material_override
		var phase: Vector2 = mat.get_shader_parameter("track_phase")
		check(not phase.is_zero_approx() and is_equal_approx(phase.x,phase.y),id+" 直行材质 "+str(phase))
		if id == "R3S_FROG": check(absf(phase.x - 0.7661)<0.005,"牛蛙行驶六像素接地段滚动比例 "+str(phase))
		if id == "R3TESLA": check(m.parts.TREADSMOVE.visible,id+" 行驶网格")
		else: check(mat.get_shader_parameter("is_tread"),id+" 履带材质")
	if id in WHEELS:
		var second := wheel_pose(m)
		check(second.size() == WHEELS[id],id+" 轮数")
		for j in second.size(): check(first[j].angle_to(second[j]) > 0.1,id+" 转动轮 "+str(j))
	u.velocity = Vector2.ZERO
	var stopped := wheel_pose(m) if id in WHEELS else []
	var hold: Vector2 = m.running_gear.phase if id in TRACKS else Vector2.ZERO
	tick(m, 8)
	if id in WALK: check(m.clip_name != WALK[id],id+" 停步 "+m.clip_name)
	if id in TRACKS: check(m.running_gear.phase == hold,id+" 停车")
	if id in WHEELS: check(stopped == wheel_pose(m),id+" 轮子停转")
	u.velocity = Vector2.LEFT * 60
	u.global_position -= Vector2.RIGHT * 6
	tick(m)
	if id in TRACKS: check(m.running_gear.phase.is_zero_approx() or m.running_gear.phase.is_equal_approx(Vector2.ONE),id+" 倒车复位")
	if id in WHEELS:
		var back := wheel_pose(m)
		for j in back.size(): check(first[j].angle_to(back[j]) < 0.002,id+" 倒车轮 "+str(j))
	u.velocity = Vector2.ZERO
	u.hull_angle = 0.12
	tick(m)
	if id in TRACKS:
		var turn: Vector2 = m.running_gear.phase
		check(not is_equal_approx(turn.x,turn.y) and is_equal_approx(turn.x+turn.y,1.0),id+" 差速转向")
		if id == "R3TESLA": check(m.parts.TREADSTURNRIGHT.visible,id+" 右转网格")
	var hold_turn: Vector2 = m.running_gear.phase if id in TRACKS else Vector2.ZERO
	if u.is_amphibious:
		u.global_position = Vector2(2070,1450)
		u.velocity = Vector2.RIGHT * 60
		tick(m, 20)
		var water := wheel_pose(m) if id in WHEELS else []
		u.global_position.x += 6
		tick(m)
		check(w.in_water_world(u.global_position),id+" 入水")
		if id in WHEELS: check(water == wheel_pose(m),id+" 水中车轮静止")
		if id in TRACKS: check(m.running_gear.wet and m.running_gear.phase == hold_turn,id+" 水中履带静止")
		if id in WALK: check(m.clip_name != WALK[id],id+" 水中切换 "+m.clip_name)
		u.global_position = start
		tick(m, 20)
		u.global_position.x += 6
		tick(m)
		if id in TRACKS: check(m.running_gear.phase != hold_turn,id+" 上岸恢复")
		if id in WHEELS: check(water != wheel_pose(m),id+" 上岸轮动")
		if id in WALK: check(m.clip_name == WALK[id],id+" 上岸行走")
	print("GEAR ",id," ",u.data.name," failed=",failed-before)
	u.free()

func drive(id: String) -> void:
	var start := Vector2(1460,1450)
	var u = w.spawn_unit(id,"ally",start)
	u.process_mode = Node.PROCESS_MODE_ALWAYS
	u.visible = true
	var m = Ra3UnitModel.new() if id == "R3MIRAGE" else Expansion.new()
	m.actor = u
	u.add_child(m)
	m._build()
	m.set_process(false)
	tick(m)
	var initial := wheel_pose(m) if id in WHEELS else []
	var track_moved := false
	var wheel_moved := false
	var walked := false
	var travelled := 0.0
	u.order_move(start + Vector2(210,0))
	for frame in 120:
		await get_tree().physics_frame
		m._process(1.0 / Engine.physics_ticks_per_second)
		travelled = u.global_position.distance_to(start)
		if travelled < 2.0: continue
		if id in TRACKS:
			var mat: ShaderMaterial
			if id == "R3MIRAGE": mat = m._tread_material
			elif id == "R3TESLA": mat = m.parts.TREADSMOVE.material_override
			else: mat = m.parts.NEWSKIN_TREADS.material_override
			var phase = mat.get_shader_parameter("track_phase")
			track_moved = track_moved or (phase != null and not phase.is_zero_approx())
		if id in WHEELS: wheel_moved = wheel_moved or wheel_pose(m) != initial
		if id in WALK: walked = walked or m.clip_name == WALK[id]
		if travelled > 65.0: break
	check(travelled > 40.0,id+" 实际寻路 "+str(travelled))
	if id in TRACKS: check(track_moved,id+" 实际行驶履带")
	if id in WHEELS: check(wheel_moved,id+" 实际行驶车轮")
	if id in WALK: check(walked,id+" 实际行走")
	print("DRIVE ",id," px=",snappedf(travelled,0.1)," track=",track_moved," wheel=",wheel_moved," walk=",walked)
	u.free()

func _ready() -> void:
	seed(20261203)
	BattleRequest.configure_skirmish("ra2",{"country":"苏联 (RA3)","enemy_country":"苏俄","map_layout":"coast","opening":"prebuilt","map_size":3200,"fog_of_war":false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	w = screen.battle
	w.camera.position = Vector2(1800,1450)
	w.camera.reset_smoothing()
	w.camera.force_update_scroll()
	var roster := TRACKS + ["R3S_SPUT","R3S_MINER","R3S_BIKE"] + WALK.keys()
	for id in roster: exercise(id)
	for id in roster: await drive(id)
	screen.free()
	print("GEAR checks=",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)
