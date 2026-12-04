extends Node

const ModelFactory = preload("res://scripts/render/native_unit_model.gd")
const NativeFx = preload("res://scripts/render/native_fx.gd")

var errors := 0

func verify(ok: bool, label: String) -> void:
	print("RA3_INF_DEATH ", ok, " ", label)
	if not ok:
		errors += 1

func _load_clips(folder: String) -> Dictionary:
	return AssetIO.load_json(folder + "animations.json", {})

func _ready() -> void:
	await get_tree().process_frame

	# 1. 全量核验 7 种 RA3 步兵 + 6 种 C&C4 步兵原版死亡动画映射
	var cases := [
		["R3S_BEAR", "res://assets/ra3/t1_soviet/R3S_BEAR/", {}, ["DIEA", "DIEB"], "战熊普通死亡"],
		["R3S_BEAR", "res://assets/ra3/t1_soviet/R3S_BEAR/", {"in_water": true}, ["WDIA"], "战熊水中死亡"],
		["R3S_BEAR", "res://assets/ra3/t1_soviet/R3S_BEAR/", {"was_moving": true}, ["RUNDA"], "战熊奔跑死亡"],
		["R3S_BEAR", "res://assets/ra3/t1_soviet/R3S_BEAR/", {"crush": true}, ["CDTA", "CDTB"], "战熊碾压死亡"],
		["R3S_BEAR", "res://assets/ra3/t1_soviet/R3S_BEAR/", {"death_kind": 4}, ["DTFA"], "战熊火焰死亡"],
		["R3S_BEAR", "res://assets/ra3/t1_soviet/R3S_BEAR/", {"death_kind": 2}, ["DTPA"], "战熊激光/爆炸死亡"],

		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {}, ["DTBA", "DTBB"], "征召兵步枪普通死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"was_moving": true}, ["RNDA", "RNDB"], "征召兵步枪奔跑死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"suppressed": true}, ["SDIA"], "征召兵压制死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"bitten": true}, ["BITD"], "征召兵被咬死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"death_kind": 4}, ["DTFA", "DTFB"], "征召兵火焰死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"crush": true}, ["CDTA", "CDTB"], "征召兵碾压死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"t1_mode": true}, ["MDTBA", "MDTBB"], "征召兵燃烧瓶模式死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"t1_mode": true, "was_moving": true}, ["MRNDA"], "征召兵燃烧瓶奔跑死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"t1_mode": true, "bitten": true}, ["MBITD"], "征召兵燃烧瓶被咬死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"t1_mode": true, "death_kind": 4}, ["MDTFA", "MDTFB"], "征召兵燃烧瓶火焰死亡"],
		["R3S_CONS", "res://assets/ra3/t1_soviet/R3S_CONS/", {"t1_mode": true, "crush": true}, ["MCDTA", "MCDTB"], "征召兵燃烧瓶碾压死亡"],

		["R3S_FLAK", "res://assets/ra3/t1_soviet/R3S_FLAK/", {}, ["DTBA", "DTBB"], "防空步兵普通死亡"],
		["R3S_FLAK", "res://assets/ra3/t1_soviet/R3S_FLAK/", {"suppressed": true}, ["SDIA"], "防空步兵压制死亡"],
		["R3S_FLAK", "res://assets/ra3/t1_soviet/R3S_FLAK/", {"death_kind": 4}, ["DTFA", "DTFB"], "防空步兵火焰死亡"],
		["R3S_FLAK", "res://assets/ra3/t1_soviet/R3S_FLAK/", {"t1_mode": true}, ["MDTBA", "MDTBB"], "防空步兵磁雷模式死亡"],
		["R3S_FLAK", "res://assets/ra3/t1_soviet/R3S_FLAK/", {"t1_mode": true, "suppressed": true}, ["MSDIA"], "防空步兵磁雷压制死亡"],
		["R3S_FLAK", "res://assets/ra3/t1_soviet/R3S_FLAK/", {"t1_mode": true, "was_moving": true}, ["MRNDA"], "防空步兵磁雷奔跑死亡"],
		["R3S_FLAK", "res://assets/ra3/t1_soviet/R3S_FLAK/", {"t1_mode": true, "crush": true}, ["MCDTA", "MCDTB"], "防空步兵磁雷碾压死亡"],

		["R3S_ENG", "res://assets/ra3/t1_soviet/R3S_ENG/", {}, ["DTBA"], "战斗工程师普通死亡"],
		["R3S_ENG", "res://assets/ra3/t1_soviet/R3S_ENG/", {"in_water": true}, ["BOAT_DIEA"], "战斗工程师水中死亡"],
		["R3S_ENG", "res://assets/ra3/t1_soviet/R3S_ENG/", {"suppressed": true}, ["SDIA"], "战斗工程师压制死亡"],
		["R3S_ENG", "res://assets/ra3/t1_soviet/R3S_ENG/", {"was_moving": true}, ["RNDA"], "战斗工程师奔跑死亡"],
		["R3S_ENG", "res://assets/ra3/t1_soviet/R3S_ENG/", {"death_kind": 4}, ["DTFA"], "战斗工程师火焰死亡"],
		["R3S_ENG", "res://assets/ra3/t1_soviet/R3S_ENG/", {"crush": true}, ["CDTA", "CDTB"], "战斗工程师碾压死亡"],

		["R3S_TROOP", "res://assets/ra3/t1_soviet/R3S_TROOP/", {}, ["DIEE", "DIEF"], "磁暴步兵普通死亡"],
		["R3S_TROOP", "res://assets/ra3/t1_soviet/R3S_TROOP/", {"crush": true}, ["CDTA", "CDTB"], "磁暴步兵碾压死亡"],

		["R3S_NAT", "res://assets/ra3/t1_soviet/R3S_NAT/", {}, ["DTBA"], "娜塔莎普通死亡"],
		["R3S_NAT", "res://assets/ra3/t1_soviet/R3S_NAT/", {"in_water": true}, ["WDIEA"], "娜塔莎水中死亡"],
		["R3S_NAT", "res://assets/ra3/t1_soviet/R3S_NAT/", {"suppressed": true}, ["SDIA"], "娜塔莎压制死亡"],
		["R3S_NAT", "res://assets/ra3/t1_soviet/R3S_NAT/", {"was_moving": true}, ["RNDA"], "娜塔莎奔跑死亡"],
		["R3S_NAT", "res://assets/ra3/t1_soviet/R3S_NAT/", {"death_kind": 4}, ["DTFA"], "娜塔莎火焰死亡"],
		["R3S_NAT", "res://assets/ra3/t1_soviet/R3S_NAT/", {"crush": true}, ["CDTA", "CDTB"], "娜塔莎碾压死亡"],

		["R3S_DESOL", "res://assets/ra3/t1_soviet/R3S_DESOL/", {}, ["DTBA"], "化学部队喷洒模式死亡"],
		["R3S_DESOL", "res://assets/ra3/t1_soviet/R3S_DESOL/", {"was_moving": true}, ["RNDA"], "化学部队喷洒奔跑死亡"],
		["R3S_DESOL", "res://assets/ra3/t1_soviet/R3S_DESOL/", {"crush": true}, ["CDTA", "CDTB"], "化学部队喷洒碾压死亡"],
		["R3S_DESOL", "res://assets/ra3/t1_soviet/R3S_DESOL/", {"t1_mode": true}, ["SDIEA"], "化学部队溅射模式死亡"],
		["R3S_DESOL", "res://assets/ra3/t1_soviet/R3S_DESOL/", {"t1_mode": true, "was_moving": true}, ["SRNDA"], "化学部队溅射奔跑死亡"],
		["R3S_DESOL", "res://assets/ra3/t1_soviet/R3S_DESOL/", {"t1_mode": true, "crush": true}, ["SCDTA", "SCDTB"], "化学部队溅射碾压死亡"],

		["C4GDI_TROOPER", "res://assets/cnc4/gdi/C4GDI_TROOPER/", {}, ["DIEA", "DIEB", "DIEC"], "C&C4 装甲兵死亡"],
		["C4GDI_ENGINEER", "res://assets/cnc4/gdi/C4GDI_ENGINEER/", {}, ["DIEA", "DIEB", "DIEC"], "C&C4 工程师死亡"],
	]
	var clip_cache := {}
	for row in cases:
		var uid: String = row[0]
		var folder: String = row[1]
		var ctx: Dictionary = row[2]
		var expected: Array = row[3]
		var label: String = row[4]
		if not clip_cache.has(folder):
			clip_cache[folder] = _load_clips(folder)
		var clips: Dictionary = clip_cache[folder]
		var picked := NativeFx.pick_infantry_death_clip(uid, clips, ctx)
		verify(picked in expected and clips.has(picked), "%s -> %s (期望 %s)" % [label, picked, str(expected)])

	# 2. 实局挂载 3D 骨骼模型，模拟死亡、释放 actor、逐帧推进至下沉销毁
	NativeFx._allow_headless_layer = true
	BattleRequest.configure_skirmish("iron_tide", {
		"country": "Soviet (RA3)",
		"enemy_country": "Soviet (RA3)",
		"map_layout": "coast",
		"map_size": 2400,
		"starting_funds": 15000,
		"opening": "prebuilt",
		"fog_of_war": false,
	})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	var w = screen.battle

	var spawn_specs := [
		["R3S_BEAR", {}, 1, false],
		["R3S_CONS", {}, 1, false],
		["R3S_CONS", {"t1_mode": true}, 4, false],
		["R3S_FLAK", {"t1_mode": true}, 5, false],
		["R3S_ENG", {}, 1, false],
		["R3S_TROOP", {}, 1, false],
		["R3S_NAT", {}, 1, false],
		["R3S_DESOL", {"t1_mode": true}, 1, false],
		["C4GDI_ENGINEER", {}, 1, false],
	]
	var origin := Vector2(1200, 1200)
	var spawned_units: Array = []
	for i in spawn_specs.size():
		var spec: Array = spawn_specs[i]
		var uid: String = spec[0]
		var sp_extra: Dictionary = spec[1]
		var dk: int = int(spec[2])
		var crush: bool = bool(spec[3])
		var u = w.spawn_unit(uid, "ally", origin + Vector2(i * 48.0, 0.0))
		verify(u != null and u.is_infantry, "%s 成功生成且 is_infantry=true" % uid)
		for k in sp_extra.keys():
			u.special[k] = sp_extra[k]
		u.special["death_kind"] = dk
		u._crush_death = crush
		# 显式构建 3D 骨骼模型（绕过 headless 跳过，真实加载 skin/animations/Visibility 通道）
		var m = ModelFactory.new_for_data(u.data)
		m.actor = u
		u.add_child(m)
		m._build()
		u._ra3_model = m
		spawned_units.append(u)

	var fx_host := Effects._host()
	var ra2_fx_before := 0
	for c in fx_host.get_children():
		if c is Ra2Fx:
			ra2_fx_before += 1

	for u in spawned_units:
		u._die()

	# 等待一帧让 queue_free() 真正释放所有 Unit 实例（验证 _sample_channels 零 freed-object 报错）
	await get_tree().process_frame
	await get_tree().process_frame

	var layer := NativeFx._layer()
	var death_nodes: Array = []
	var wreck_count := 0
	var blast_count := 0
	for c in layer.get_children():
		if c is NativeFx.Cnc4UnitDeathNode:
			death_nodes.append(c)
		elif c is Cnc4Wreck3D:
			wreck_count += 1
		elif c is NativeFx.Cnc4FlipSprite and c._tex != null and "ArtilleryBlast" in str(c._tex.resource_path):
			blast_count += 1

	var ra2_fx_after := 0
	for c in fx_host.get_children():
		if c is Ra2Fx:
			ra2_fx_after += 1

	verify(death_nodes.size() == spawn_specs.size(), "全部 %d 名步兵生成独立 3D 死亡节点（实际 %d）" % [spawn_specs.size(), death_nodes.size()])
	verify(wreck_count == 0, "步兵死亡零误刷 Cnc4Wreck3D 金属残骸（实际 %d）" % wreck_count)
	verify(blast_count == 0, "步兵死亡零误刷载具大爆炸（实际 %d）" % blast_count)
	verify(ra2_fx_after == ra2_fx_before, "3D 步兵火焰/电击死亡不叠播 RA2 2D 死亡精灵（新增 %d）" % (ra2_fx_after - ra2_fx_before))

	var initial_poses := {}
	var pose_moved := {}
	var sank := {}
	var clip_names := {}
	for dn in death_nodes:
		verify(dn._is_inf, "%s 死亡节点 _is_inf=true" % dn._uid)
		verify(not dn._die_clip.is_empty() and dn._model.clips.has(dn._die_clip), "%s 选中有效死亡剪辑 %s" % [dn._uid, dn._die_clip])
		var tint: Color = dn.render_tint()
		verify(tint.r > 0.95 and tint.g > 0.95 and tint.b > 0.95, "%s 步兵死亡着色明亮无焦黑 %s" % [dn._uid, str(tint)])
		var rig: Skeleton3D = dn._model.rig
		var id: int = dn.get_instance_id()
		var snap: Array[Transform3D] = []
		for bi in rig.get_bone_count():
			snap.append(rig.get_bone_global_pose(bi))
		initial_poses[id] = snap
		pose_moved[id] = false
		sank[id] = false
		clip_names[id] = "%s/%s" % [dn._uid, dn._die_clip]

	# 模拟推进足量时间，验证骨骼动画推进、下沉、自动销毁且中途零载具残骸
	for step in 400:
		var any_alive := false
		for dn in death_nodes:
			if not is_instance_valid(dn) or dn.is_queued_for_deletion():
				continue
			any_alive = true
			dn._process(0.1)
			if not is_instance_valid(dn) or dn.is_queued_for_deletion():
				continue
			var id: int = dn.get_instance_id()
			var rig: Skeleton3D = dn._model.rig
			if not pose_moved[id]:
				var snap: Array[Transform3D] = initial_poses[id]
				for bi in rig.get_bone_count():
					var cur := rig.get_bone_global_pose(bi)
					if cur.origin.distance_to(snap[bi].origin) > 0.05 or cur.basis.x.distance_to(snap[bi].basis.x) > 0.02:
						pose_moved[id] = true
						break
			if dn._die_clip in ["WDIA", "WDIEA", "WLNDA"]:
				# 水中死亡动画自带骨骼沉水位移，不需要叠加 hull.position.y
				var snap_w: Array[Transform3D] = initial_poses[id]
				for bi in rig.get_bone_count():
					if rig.get_bone_global_pose(bi).origin.y < snap_w[bi].origin.y - 3.0:
						sank[id] = true
						break
			elif dn._model.hull.position.y < -0.5:
				sank[id] = true
		if not any_alive:
			break

	var wreck_after := 0
	for c in layer.get_children():
		if c is Cnc4Wreck3D:
			wreck_after += 1
	verify(wreck_after == 0, "整段死亡播放至销毁期间零刷出金属残骸（实际 %d）" % wreck_after)

	await get_tree().process_frame
	var remaining := 0
	for dn in death_nodes:
		if is_instance_valid(dn) and not dn.is_queued_for_deletion():
			remaining += 1
	verify(remaining == 0, "全部步兵死亡节点按期自动清理（剩余 %d）" % remaining)
	for id in pose_moved.keys():
		verify(pose_moved[id], "死亡节点 %s 骨骼姿态实际随动画推进" % clip_names[id])
		verify(sank[id], "死亡节点 %s 倒地/沉水下沉生效" % clip_names[id])

	NativeFx._allow_headless_layer = false
	screen.queue_free()
	print("RA3_INF_DEATH_ERRORS ", errors)
	get_tree().quit(0 if errors == 0 else 1)
