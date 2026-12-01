extends Node
## 无头专项回归：《红警3：起义时刻》三张官方战役 3D 地图（第一幕摩尔曼斯克雪港 / 第二幕罗马尼亚古堡河谷 / 第三幕海参崴远东冻港）全量加载、地形起伏碰撞、多图层着色器、道路与 3D 物件验收。

var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("[FAIL] " + label)
	else:
		print("[PASS] " + label)

func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		push_error("必须使用隔离存档目录运行测试")
		get_tree().quit(2)
		return
	run.call_deferred()

func run() -> void:
	print("=== 开始验证第一章三幕《红警3：起义时刻》原生 3D 实景地图管线 ===")
	var chapter := ChroniclesCatalog.chapter("furnace_ch1_hearth_echo")

	var specs := [
		{
			"zone_id": "radio_outpost",
			"map_id": "murmansk_outpost",
			"label": "第一幕 · 摩尔曼斯克雪港",
			"tiles_x": 105,
			"tiles_z": 105,
			"min_roads": 100,
			"min_props": 80,
			"min_cols": 40,
			"ray_pts": [Vector3(0, 10, -8), Vector3(-12, 10, 12), Vector3(12, 10, -14), Vector3(-8, 10, -10.5)],
			"expect_water": true,
			"expect_slope_pt": Vector3.INF,
		},
		{
			"zone_id": "frozen_convoy_valley",
			"map_id": "romania_valley",
			"label": "第二幕 · 罗马尼亚古堡河谷",
			"tiles_x": 84,
			"tiles_z": 108,
			"min_roads": 40,
			"min_props": 50,
			"min_cols": 25,
			"ray_pts": [Vector3(0, 12, 40), Vector3(0, 12, 2), Vector3(0, 12, -20), Vector3(24, 15, -36)],
			"expect_water": false,
			"expect_slope_pt": Vector3(24, 0, -36),
		},
		{
			"zone_id": "river_bridgehead",
			"map_id": "blacksite_base",
			"label": "第三幕 · 黑狱盟军主基地老巢",
			"tiles_x": 132,
			"tiles_z": 132,
			"min_roads": 200,
			"min_props": 120,
			"min_cols": 30,
			"ray_pts": [Vector3(0, 10, 45.5), Vector3(-44, 10, 4), Vector3(42, 10, -13), Vector3(0, 10, -47)],
			"expect_water": false,
			"expect_slope_pt": Vector3.INF,
		},
	]

	for sp in specs:
		var z_id := str(sp.zone_id)
		var m_id := str(sp.map_id)
		var lbl := str(sp.label)
		check(ChroniclesUprisingMap.has_map(m_id), "[%s] 起义地图包 %s 存在" % [lbl, m_id])

		var world := Node3D.new()
		world.name = "World_" + z_id
		add_child(world)

		var arena := ChroniclesLevelBuilder.build_zone(world, z_id, chapter, [])
		await get_tree().process_frame
		await get_tree().physics_frame
		await get_tree().physics_frame

		var umap: ChroniclesUprisingMap = arena.get("uprising_map", null)
		check(umap != null and umap.map_id == m_id, "[%s] build_zone 成功加载 %s" % [lbl, m_id])

		if umap != null:
			check(
				umap.tiles_x == int(sp.tiles_x) and umap.tiles_z == int(sp.tiles_z)
				and umap.heights.size() == (int(sp.tiles_x) + 1) * (int(sp.tiles_z) + 1),
				"[%s] 高度图维度完整（%d×%d 格）" % [lbl, umap.tiles_x, umap.tiles_z]
			)
			check(absf(umap.get_height_at(0.0, 0.0)) < 0.05, "[%s] 中心基准高程归零（%.3fm）" % [lbl, umap.get_height_at(0.0, 0.0)])

			var tmi: MeshInstance3D = umap.find_child("UprisingTerrainMesh", true, false)
			var smat := tmi.material_override as ShaderMaterial if tmi != null else null
			check(
				tmi != null and tmi.mesh != null and smat != null
				and smat.get_shader_parameter("albedo_atlas") != null
				and smat.get_shader_parameter("normal_atlas") != null
				and smat.get_shader_parameter("splat_map") != null,
				"[%s] GPU 16 层地表+法线+Splat 着色器完整就绪" % lbl
			)
			check(umap.find_child("UprisingTerrainBody", true, false) != null, "[%s] HeightMapShape3D 地形碰撞体就绪" % lbl)
			if bool(sp.expect_water):
				check(umap.find_child("UprisingWaterPlane", true, false) != null and umap.min_y_m < umap.water_y_m, "[%s] 外围冰海/冻港水面已生成" % lbl)
			else:
				check(umap.min_y_m > umap.water_y_m, "[%s] 全区域位于水面之上（0 水坑，高程 %.2f~%.2fm）" % [lbl, umap.min_y_m, umap.max_y_m])

			check(umap.road_segment_count >= int(sp.min_roads), "[%s] 原版道路/铁轨/街道完整生成（%d 段）" % [lbl, umap.road_segment_count])
			check(umap.prop_count >= int(sp.min_props) and umap.collider_count >= int(sp.min_cols), "[%s] 原版 3D 建筑/物件批量实例化（%d 实例，%d 碰撞掩体）" % [lbl, umap.prop_count, umap.collider_count])

			var dss := world.get_world_3d().direct_space_state
			var ray_ok := true
			for pt in sp.ray_pts:
				var q := PhysicsRayQueryParameters3D.create(pt, pt + Vector3(0, -30, 0), 1)
				var hit := dss.intersect_ray(q)
				if hit.is_empty():
					ray_ok = false
					push_error("  ray miss at %s" % str(pt))
				else:
					var expected_y := umap.get_height_at(pt.x, pt.z)
					if absf(hit.position.y - expected_y) > 0.30:
						ray_ok = false
						push_error("  ray mismatch at %s: hit_y=%.3f expected_y=%.3f collider=%s" % [str(pt), hit.position.y, expected_y, str(hit.get("collider"))])
			check(ray_ok, "[%s] 物理射线精确命中 HeightMapShape3D 真实地形表面（含山坡起伏误差 ≤0.30m）" % lbl)

			var slope_pt: Vector3 = sp.expect_slope_pt
			if slope_pt.is_finite():
				var sh := umap.get_height_at(slope_pt.x, slope_pt.z)
				check(sh >= 1.5 and umap.is_walkable_land(slope_pt.x, slope_pt.z), "[%s] 东北山坡具备真实可攀爬高差（%.2fm）" % [lbl, sh])

			var mm_count := 0
			var tex_mm := 0
			var aniso_mm := 0
			var mip_mm := 0
			var bad_fill_mm := 0
			for child in umap.find_child("UprisingProps", true, false).get_children():
				if child is MultiMeshInstance3D:
					mm_count += 1
					var mat := (child as MultiMeshInstance3D).material_override as StandardMaterial3D
					if mat != null and mat.albedo_texture != null:
						tex_mm += 1
						if mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
							aniso_mm += 1
						var img := mat.albedo_texture.get_image()
						if img != null and img.has_mipmaps():
							mip_mm += 1
					if "_FILL" in child.name.to_upper():
						bad_fill_mm += 1
			check(mm_count >= 5 and tex_mm == mm_count, "[%s] 全部 %d 组原版 3D 物件 MultiMeshInstance3D 绑定漫反射贴图" % [lbl, mm_count])
			check(aniso_mm == mm_count and mip_mm == mm_count and bad_fill_mm == 0, "[%s] 全部 %d 组原版 3D 物件开启各向异性过滤与 Mipmap 且零 _FILL 共面子网" % [lbl, mm_count])
			var t_mesh := umap.find_child("UprisingTerrainMesh", true, false) as MeshInstance3D
			var t_smat := t_mesh.material_override as ShaderMaterial if t_mesh != null else null
			var splat_tex := t_smat.get_shader_parameter("splat_map") as Texture2D if t_smat != null else null
			var alb_tex := t_smat.get_shader_parameter("albedo_atlas") as Texture2D if t_smat != null else null
			check(
				alb_tex != null and alb_tex.get_image() != null and alb_tex.get_image().has_mipmaps()
				and splat_tex != null and splat_tex.get_image() != null and not splat_tex.get_image().has_mipmaps(),
				"[%s] 地表图集已启用 Mipmap 且 splat 索引图保持无 Mipmap 精确采样" % lbl
			)

		world.queue_free()
		await get_tree().process_frame

	print("=== 三幕起义原生 3D 地图专项验收完成：%d / %d 通过，失败 %d ===" % [checks - failed, checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
