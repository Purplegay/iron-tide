class_name TpsRa2Billboard
extends Node3D
## 3D 复古红警多朝向精灵公告板：
## 直接复用仓库 RA2Art SHP / VXL 素材，随摄像机方位实时切 8 朝向帧并重映射阵营色。

const SHADER := preload("res://shaders/tps_billboard_remap.gdshader")
const ShpDetail = preload("res://scripts/core/shp_detail.gd")

var art_id: String = "E1"
var art_data: Dictionary = {}
var seq_table: Dictionary = {}
var sprite_mesh: MeshInstance3D
var shadow_mesh: MeshInstance3D
var mat: ShaderMaterial

var current_anim: String = "Guard"
var anim_fps: float = 10.0
var anim_loop: bool = true
var anim_time: float = 0.0
var anim_finished: bool = false
var current_frame: int = 0
var last_facing: int = 0
var hit_flash_timer: float = 0.0
var visual_height: float = 1.72
var meters_per_pixel: float = 0.055
var quad_center_y: float = 0.86
var visible_head_y: float = 1.72
var _head_anchor_cache: Dictionary = {}
var _override_mpp: float = 0.0
var _override_center_y: float = NAN
var house_color: Color = Color("#57a8ff")
var remap_enabled: bool = false
var is_static_shp: bool = false
var allow_full_shp_frames: bool = false
var static_frame: int = 0
var strip_pure_black: bool = false

## p_height 表示「真实非透明角色站姿身高（米）」，自动剥离 SHP/VXL 帧四周透明留白并精确让脚底贴地 y=0
func setup(
	p_art_id: String,
	p_house_hex: String = "#57a8ff",
	p_height: float = 1.72,
	p_shadow_radius: float = 0.55,
	p_override_mpp: float = 0.0,
	p_override_center_y: float = NAN
) -> void:
	art_id = p_art_id
	visual_height = p_height
	_override_mpp = p_override_mpp
	_override_center_y = p_override_center_y
	house_color = Color(p_house_hex)
	remap_enabled = p_house_hex.to_lower() != "#57a8ff"
	art_data = RA2Art.art(art_id)
	seq_table = RA2Art.seq(art_id)
	var kind := str(art_data.get("kind", "shp"))
	is_static_shp = (kind == "shp" and seq_table.is_empty())
	strip_pure_black = (kind == "shp" and not seq_table.is_empty())
	static_frame = 0
	_calibrate_metrics()

	sprite_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(p_height, p_height)
	sprite_mesh.mesh = quad
	sprite_mesh.position = Vector3(0.0, quad_center_y, 0.0)
	sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	mat = ShaderMaterial.new()
	mat.shader = SHADER
	var tex: Texture2D = art_data.get("tex", null)
	if tex != null:
		mat.set_shader_parameter("tex", tex)
	mat.set_shader_parameter("house_color", house_color)
	mat.set_shader_parameter("remap_enabled", 1.0 if remap_enabled else 0.0)
	mat.set_shader_parameter("hit_flash", 0.0)
	mat.set_shader_parameter("tint_alpha", 1.0)
	mat.set_shader_parameter("billboard_y", 1.0)
	mat.set_shader_parameter("strip_pure_black", 1.0 if strip_pure_black else 0.0)
	mat.set_shader_parameter("quad_offset", Vector2.ZERO)
	sprite_mesh.material_override = mat
	add_child(sprite_mesh)

	if p_shadow_radius > 0.0:
		shadow_mesh = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = p_shadow_radius
		disc.bottom_radius = p_shadow_radius
		disc.height = 0.03
		disc.radial_segments = 14
		shadow_mesh.mesh = disc
		shadow_mesh.position = Vector3(0.0, 0.02, 0.0)
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(0.02, 0.04, 0.08, 0.48)
		shadow_mesh.material_override = smat
		shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shadow_mesh)

	_apply_frame(0)

func _calibrate_metrics() -> void:
	var ref_frame := 0
	if not seq_table.is_empty() and seq_table.has("Guard"):
		ref_frame = maxi(0, RA2Art.seq_frame(seq_table, "Guard", 4, 0))
	var src := RA2Art.src_rect(art_data, ref_frame)
	if not src.has_area():
		meters_per_pixel = _override_mpp if _override_mpp > 0.0 else (visual_height / 32.0)
		quad_center_y = _override_center_y if not is_nan(_override_center_y) else (visual_height * 0.5)
		visible_head_y = visual_height
		return
	var vis := RA2Art.visible_sprite_rect(art_data, Rect2(Vector2.ZERO, src.size), src)
	if strip_pure_black and vis.has_area():
		var img: Image = RA2Art.sprite_image(art_data)
		if img != null:
			var x0 := maxi(0, int(src.position.x + vis.position.x))
			var y0 := maxi(0, int(src.position.y + vis.position.y))
			var x1 := mini(img.get_width(), int(src.position.x + vis.end.x))
			var y1 := mini(img.get_height(), int(src.position.y + vis.end.y))
			var body_top := 2147483647
			var body_bottom := -1
			for y in range(y0, y1):
				for x in range(x0, x1):
					var px := img.get_pixel(x, y)
					if px.a > 0.35 and maxf(px.r, maxf(px.g, px.b)) >= 0.01:
						var ly := y - int(src.position.y)
						if ly < body_top:
							body_top = ly
						if ly > body_bottom:
							body_bottom = ly
						break
			if body_bottom >= body_top:
				vis = Rect2(vis.position.x, float(body_top), vis.size.x, float(body_bottom - body_top + 1))
	var vis_h := vis.size.y if vis.size.y >= 6.0 else src.size.y * 0.45
	var vis_bottom := vis.end.y if vis.has_area() else src.size.y * 0.72
	if _override_mpp > 0.0:
		meters_per_pixel = _override_mpp
	else:
		meters_per_pixel = visual_height / maxf(6.0, vis_h)
	if not is_nan(_override_center_y):
		quad_center_y = _override_center_y
	else:
		# 令可见像素底部 vis_bottom 精确落在世界地面 y = 0.0
		quad_center_y = (vis_bottom - src.size.y * 0.5) * meters_per_pixel
	visible_head_y = vis_h * meters_per_pixel

func play(anim_name: String, fps: float = 10.0, loop: bool = true, restart: bool = false) -> void:
	if current_anim == anim_name and not restart:
		anim_fps = fps
		anim_loop = loop
		return
	current_anim = anim_name
	anim_fps = fps
	anim_loop = loop
	anim_time = 0.0
	anim_finished = false

func set_house_color(col: Color) -> void:
	house_color = col
	var hex := "#" + col.to_html(false).to_lower()
	remap_enabled = hex != "#57a8ff"
	if mat != null:
		mat.set_shader_parameter("house_color", house_color)
		mat.set_shader_parameter("remap_enabled", 1.0 if remap_enabled else 0.0)

func get_house_color() -> Color:
	return house_color

func trigger_hit_flash(duration: float = 0.08) -> void:
	hit_flash_timer = maxf(hit_flash_timer, minf(duration, 0.085))

func set_alpha(alpha: float) -> void:
	if mat != null:
		mat.set_shader_parameter("tint_alpha", clampf(alpha, 0.0, 1.0))

func set_tint(tint: Color, alpha: float = 1.0) -> void:
	if mat != null:
		mat.set_shader_parameter("ambient_tint", Vector3(tint.r, tint.g, tint.b))
		mat.set_shader_parameter("tint_alpha", clampf(alpha, 0.0, 1.0))

func set_shadow_altitude(altitude: float) -> void:
	if shadow_mesh != null:
		shadow_mesh.position.y = -altitude + 0.03
		var shrink := clampf(1.0 - altitude * 0.06, 0.45, 1.0)
		shadow_mesh.scale = Vector3(shrink, 1.0, shrink)

func set_static_frame(frame: int) -> void:
	static_frame = clampi(frame, 0, _max_valid_shp_frame())
	if is_static_shp:
		_apply_frame(static_frame)

func set_damage_ratio(hp_ratio: float) -> void:
	if not is_static_shp:
		return
	var dmg := int(art_data.get("dmg", 1))
	var target := 0
	if dmg >= 2 and hp_ratio <= 0.5:
		target = 1
	if target != static_frame:
		set_static_frame(target)

func _max_valid_shp_frame() -> int:
	var regions = art_data.get("frame_regions")
	var total := (regions as Array).size() if regions is Array else 0
	if total <= 0:
		var rects = art_data.get("rects")
		total = (rects as Array).size() if rects is Array else 1
	if is_static_shp and not allow_full_shp_frames:
		var dmg := int(art_data.get("dmg", 0))
		if dmg > 0:
			return clampi(dmg - 1, 0, maxi(0, total - 1))
	return maxi(0, total - 1)

func update_visual(dt: float, actor_forward: Vector3, camera_pos: Vector3) -> void:
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - dt)
		if mat != null:
			mat.set_shader_parameter("hit_flash", pow(clampf(hit_flash_timer / 0.085, 0.0, 1.0), 1.6))
	elif mat != null:
		mat.set_shader_parameter("hit_flash", 0.0)

	var kind := str(art_data.get("kind", "shp"))
	if is_static_shp:
		# 建筑/固定底座 SHP 帧表为 [完好, 受损, 重损, 蓝影...]，并非 8 朝向；严禁按相机朝向切帧导致切到破损/蓝影/越界整张图集！
		if current_frame != static_frame:
			_apply_frame(static_frame)
		return

	var facing := _compute_relative_facing(actor_forward, camera_pos)
	last_facing = facing

	if kind == "vxl":
		var facings := maxi(1, int(art_data.get("facings", 8)))
		var foff := int(art_data.get("facing_offset", 0))
		var vxl_idx := posmod(roundi(float(facing) * float(facings) / 8.0) + foff, facings)
		_apply_frame(vxl_idx)
		return

	if seq_table.is_empty():
		_apply_frame(0)
		return

	var seq_name := current_anim
	if not seq_table.has(seq_name):
		if seq_table.has("Guard"):
			seq_name = "Guard"
		else:
			_apply_frame(0)
			return
	var st: Dictionary = seq_table[seq_name]
	var per := maxi(1, int(st.get("per", 1)))
	anim_time += dt * anim_fps
	var phase := 0
	if anim_loop:
		phase = posmod(floori(anim_time), per)
	else:
		if floori(anim_time) >= per - 1:
			phase = per - 1
			anim_finished = true
		else:
			phase = maxi(0, floori(anim_time))
	var frame := RA2Art.seq_frame(seq_table, seq_name, facing, phase)
	if frame < 0:
		frame = 0
	_apply_frame(frame)

## 获取与 billboard shader 完全同源的水平相机基向量 [cam_right_2d, cam_back_2d]（XZ 平面）
func _camera_axes_xz(camera_pos: Vector3) -> Array:
	var active_cam := get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null
	if active_cam != null:
		var cb := Vector2(active_cam.global_transform.basis.z.x, active_cam.global_transform.basis.z.z)
		if cb.length_squared() > 0.0001:
			var cam_back := cb.normalized()
			return [Vector2(cam_back.y, -cam_back.x), cam_back]
	var to_cam := Vector2(camera_pos.x - global_position.x, camera_pos.z - global_position.z)
	if to_cam.length_squared() > 0.0001:
		var cam_back := to_cam.normalized()
		return [Vector2(cam_back.y, -cam_back.x), cam_back]
	return [Vector2(1.0, 0.0), Vector2(0.0, 1.0)]

## 计算角色在当前 3D 摄像机视平面上的相对 8 方位（0..7），
## 严格匹配 RA2 SHP 原版逆时针 8 朝向：0=N(上), 1=NW(左上), 2=W(左), 3=SW(左下), 4=S(下), 5=SE(右下), 6=E(右), 7=NE(右上)。
func _compute_relative_facing(actor_forward: Vector3, camera_pos: Vector3) -> int:
	var fwd := Vector2(actor_forward.x, actor_forward.z)
	if fwd.length_squared() < 0.0001:
		return 4
	fwd = fwd.normalized()
	var axes := _camera_axes_xz(camera_pos)
	var cam_right: Vector2 = axes[0]
	var cam_back: Vector2 = axes[1]
	# 相机空间：sx>0 向右，sy>0 朝向相机（镜头下方）
	var sx := fwd.dot(cam_right)
	var sy := fwd.dot(cam_back)
	# RA2 步兵 8 朝向逆时针：0=上(0,-1), 1=左上(-,+), 2=左(-1,0), 3=左下(-,+), 4=下(0,+1), 5=右下(+,+), 6=右(+1,0), 7=右上(+,-)
	var ang := atan2(-sx, -sy) # 0=上, +PI/2=左, PI=下, -PI/2=右
	var idx := posmod(roundi(ang / (TAU / 8.0)), 8)
	return idx

func _apply_frame(frame: int) -> void:
	if mat == null or art_data.is_empty():
		current_frame = frame
		return
	var tex: Texture2D = art_data.get("tex", null)
	if tex == null:
		current_frame = frame
		return
	if str(art_data.get("kind", "shp")) == "shp":
		frame = clampi(frame, 0, _max_valid_shp_frame())
	current_frame = frame
	var tw := maxf(1.0, float(tex.get_width()))
	var th := maxf(1.0, float(tex.get_height()))
	var r: Rect2 = RA2Art.src_rect(art_data, frame)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return

	# 优先使用仓库离线烘焙的 2× 高清细节页（palette-edge-2x），显著提升 FPS 近景清晰度
	var use_detail := false
	var detail_val = art_data.get("detail", null)
	if detail_val is Dictionary and not (detail_val as Dictionary).is_empty():
		var detail: Dictionary = detail_val
		var rmap = detail.get("lookup_rect")
		var entry_raw = rmap.get(r) if rmap != null else null
		if entry_raw is Dictionary:
			var entry: Dictionary = entry_raw
			var page_idx := int(entry.get("page", -1))
			if page_idx >= 0 and page_idx < (detail.pages as Array).size():
				var dtex: Texture2D = ShpDetail.page_texture(detail.pages[page_idx])
				if dtex != null:
					var dtw := maxf(1.0, float(dtex.get_width()))
					var dth := maxf(1.0, float(dtex.get_height()))
					var uvr: Rect2 = entry.get("uv_rect", Rect2())
					if uvr.has_area():
						mat.set_shader_parameter("tex", dtex)
						mat.set_shader_parameter("region_uv", Vector4(
							uvr.position.x / dtw,
							uvr.position.y / dth,
							uvr.size.x / dtw,
							uvr.size.y / dth
						))
						if sprite_mesh != null and sprite_mesh.mesh is QuadMesh:
							var cpos: Vector2 = entry.get("crop_pos", Vector2.ZERO)
							var csz: Vector2 = entry.get("crop_size", r.size)
							(sprite_mesh.mesh as QuadMesh).size = Vector2(csz.x * meters_per_pixel, csz.y * meters_per_pixel)
							# 精确保持裁剪后的 2× 块与原帧脚底 y=0、中心 x=0 严丝合缝对齐（通过 shader 沿屏幕 right/up 偏移，不受父节点旋转影响）
							var off_x := (cpos.x + csz.x * 0.5 - r.size.x * 0.5) * meters_per_pixel
							var off_y := (r.size.y * 0.5 - (cpos.y + csz.y * 0.5)) * meters_per_pixel
							sprite_mesh.position = Vector3(0.0, quad_center_y, 0.0)
							mat.set_shader_parameter("quad_offset", Vector2(off_x, off_y))
						use_detail = true

	if not use_detail:
		mat.set_shader_parameter("tex", tex)
		mat.set_shader_parameter("region_uv", Vector4(
			r.position.x / tw,
			r.position.y / th,
			r.size.x / tw,
			r.size.y / th
		))
		if sprite_mesh != null and sprite_mesh.mesh is QuadMesh:
			(sprite_mesh.mesh as QuadMesh).size = Vector2(r.size.x * meters_per_pixel, r.size.y * meters_per_pixel)
			sprite_mesh.position = Vector3(0.0, quad_center_y, 0.0)
			mat.set_shader_parameter("quad_offset", Vector2.ZERO)

## 按原版 hero_armor.gd 同算法计算当前帧真实人物头部像素锚点（原点在帧左上角，按帧缓存）
func frame_head_pixel(frame: int) -> Vector2:
	if _head_anchor_cache.has(frame):
		return _head_anchor_cache[frame]
	var src: Rect2 = RA2Art.src_rect(art_data, frame)
	if not src.has_area():
		return Vector2.ZERO
	var bounds: Rect2 = RA2Art.visible_sprite_rect(art_data, Rect2(Vector2.ZERO, src.size), src)
	var img: Image = RA2Art.sprite_image(art_data)
	var sum_x := 0.0
	var count := 0
	if img != null and bounds.has_area():
		var start := Vector2i(src.position + bounds.position)
		var end_y := mini(img.get_height(), start.y + mini(5, int(bounds.size.y)))
		var end_x := mini(img.get_width(), start.x + int(bounds.size.x))
		for y in range(maxi(0, start.y), end_y):
			for x in range(maxi(0, start.x), end_x):
				var pixel := img.get_pixel(x, y)
				if pixel.a > 0.5 and pixel.v > 0.13:
					sum_x += float(x) + 0.5 - src.position.x
					count += 1
	var anchor := Vector2(
		sum_x / float(count) if count > 0 else bounds.get_center().x,
		bounds.position.y if bounds.has_area() else src.size.y * 0.35
	)
	_head_anchor_cache[frame] = anchor
	return anchor

## 将当前帧内像素坐标（原点左上角）精确转换为 3D 公告板平面内的 (right_m, up_m) 米坐标
func pixel_to_billboard_offset(px: Vector2, frame: int) -> Vector2:
	var src: Rect2 = RA2Art.src_rect(art_data, frame)
	if not src.has_area():
		return Vector2(0.0, visible_head_y * 0.6)
	var right_m := (px.x - src.size.x * 0.5) * meters_per_pixel
	var up_m := quad_center_y + (src.size.y * 0.5 - px.y) * meters_per_pixel
	return Vector2(right_m, up_m)
