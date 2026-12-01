extends Control
## 《铁潮：战区指挥》高清红警单位/建筑模型渲染器与静态纹理缓存（全面支持玩家已装备单位/建筑皮肤）。
## 支持：VXL 载具+独立炮塔拼接、SHP 步兵/建筑、2×双倍细节页、精确房色重映射、全套皮肤材质（unit_skin 2..9）与动态微旋转展示。

const BASE_RGB := Vector3(0.3411764706, 0.6588235294, 1.0)
const BASE_LEN_SQ := 0.3411764706 * 0.3411764706 + 0.6588235294 * 0.6588235294 + 1.0
const COS_TOL := 0.992
const MIN_LEN := 0.10
const VXL_TURN_SEC := 4.8
const SHP_FPS := 8.0
const SHP_FACING := 5

static var _tex_cache: Dictionary = {}
static var _bounds_cache: Dictionary = {}
static var _anim_bounds_cache: Dictionary = {}

var entity_id: String = ""
var is_building: bool = false
var house_color: Color = Color("#57a8ff")
var spin_enabled: bool = false
var apply_player_skin: bool = true
var equipped_skin_code_val: int = 0
var _elapsed: float = 0.0
var _hovering: bool = false
var _last_drawn_sig: String = ""

static func equipped_skin_id(p_id: String) -> String:
	if p_id.is_empty():
		return "stock"
	var style: Dictionary = MetaProgress.cosmetic_style(p_id)
	return str(style.get("skin", "stock"))

static func equipped_skin_code(p_id: String, p_apply_skin: bool = true) -> int:
	if not p_apply_skin or p_id.is_empty():
		return 0
	var sid := equipped_skin_id(p_id)
	if sid == "stock" or sid.is_empty():
		return 0
	return int(MetaProgress.Cosmetics.SKIN_MATERIALS.get(sid, 0))

static func equipped_skin_name(p_id: String) -> String:
	var sid := equipped_skin_id(p_id)
	if sid == "stock" or sid.is_empty():
		return ""
	return str(MetaProgress.Cosmetics.display_name(sid))

func setup(p_id: String, p_is_building: bool = false, p_color: Color = Color("#57a8ff"), p_spin: bool = true, p_apply_skin: bool = true) -> void:
	entity_id = p_id
	is_building = p_is_building
	house_color = p_color
	spin_enabled = p_spin
	apply_player_skin = p_apply_skin
	equipped_skin_code_val = equipped_skin_code(entity_id, apply_player_skin)
	# 为不同卡片赋予错峰初始相位，避免一排单位完全同步机械摆动
	_elapsed = float(posmod(hash(entity_id) + int(get_instance_id()), 48)) * 0.13
	_last_drawn_sig = ""
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if equipped_skin_code_val > 0 or not house_color.is_equal_approx(Color(HouseColor.BASE_HEX)):
		material = HouseColor.material_for(house_color, HouseColor.PaintMode.NONE, equipped_skin_code_val)
	else:
		material = null
	queue_redraw()

func set_hovering(h: bool) -> void:
	_hovering = h

static func _shp_clip(seq: Dictionary) -> String:
	for clip in ["Hover", "Walk", "Idle1", "Guard"]:
		if seq.has(clip) and int(seq[clip].get("per", 0)) > 0:
			return clip
	return ""

static func _vxl_frame_for(art: Dictionary, elapsed: float, animated: bool) -> int:
	var facings := maxi(1, int(art.get("facings", 8)))
	var base_f := int(round(float(facings) * 0.375)) % facings
	var fi := base_f
	if animated and facings > 1:
		var turns := elapsed / VXL_TURN_SEC
		fi = posmod(base_f + int(floor(turns * float(facings))), facings)
	var poses := maxi(1, int(art.get("poses", 1)))
	var fps := float(art.get("fps", 0.0))
	var pose := 0
	if animated and poses > 1 and fps > 0.0:
		pose = posmod(int(floor(elapsed * fps)), poses)
	return pose * facings + fi

static func _building_active_layers(bid: String) -> Array:
	var layers := RA2Art.building_anims(bid)
	var out: Array = []
	for lay in layers:
		if not (lay is Dictionary):
			continue
		var kind := str(lay.get("kind", ""))
		if kind.begins_with("activeanim") or kind.begins_with("idleanim"):
			var img_id := str(lay.get("image", ""))
			if not img_id.is_empty() and not RA2Art.art(img_id).is_empty():
				out.append(lay)
	return out

static func _layer_frame(lay: Dictionary, elapsed: float) -> int:
	var total := maxi(1, int(lay.get("frames", 1)))
	var loop_s := clampi(int(lay.get("loopStart", 0)), 0, total - 1)
	var loop_e := int(lay.get("loopEnd", total - 1))
	if loop_e < loop_s or loop_e >= total:
		loop_e = total - 1
	var span := maxi(1, loop_e - loop_s + 1)
	var rate := maxf(1.0, float(lay.get("rate", 8.0)))
	return loop_s + posmod(int(floor(elapsed * rate)), span)

func _current_anim_signature() -> String:
	var art := RA2Art.art(entity_id)
	if art.is_empty():
		return ""
	if is_building:
		var sig := "b:0"
		if spin_enabled:
			for lay: Dictionary in _building_active_layers(entity_id):
				sig += "|%s:%d" % [str(lay.get("image", "")), _layer_frame(lay, _elapsed)]
		return sig
	if str(art.get("kind", "")) == "vxl":
		var f := _vxl_frame_for(art, _elapsed, spin_enabled)
		var tur_id := str(art.get("turret", ""))
		var tf := -1
		if not tur_id.is_empty():
			var tur := RA2Art.art(tur_id)
			if not tur.is_empty():
				tf = _vxl_frame_for(tur, _elapsed, spin_enabled)
		return "v:%d:%d" % [f, tf]
	var seq := RA2Art.seq(entity_id)
	var clip := _shp_clip(seq)
	if not clip.is_empty():
		var per := maxi(1, int(seq[clip].get("per", 1)))
		var phase := posmod(int(floor(_elapsed * SHP_FPS)), per) if (spin_enabled and per > 1) else 0
		var f := RA2Art.seq_frame(seq, clip, SHP_FACING, phase)
		return "s:%d" % (f if f >= 0 else 0)
	return "s:0"

func is_animating() -> bool:
	return spin_enabled and not entity_id.is_empty()

func _process(delta: float) -> void:
	if entity_id.is_empty() or not spin_enabled or not is_visible_in_tree():
		return
	var mult := 2.2 if _hovering else 1.0
	_elapsed += maxf(0.0, delta) * mult
	var sig := _current_anim_signature()
	if sig != _last_drawn_sig:
		queue_redraw()

func _draw() -> void:
	if entity_id.is_empty():
		return
	var art := RA2Art.art(entity_id)
	if art.is_empty():
		return
	RA2Art.begin_detail_draw(self)

	var frame := 0
	var tur: Dictionary = {}
	var tur_frame := 0
	var tur_offset := Vector2.ZERO
	var bld_overlays: Array = []

	if is_building:
		frame = 0
		if spin_enabled:
			for lay: Dictionary in _building_active_layers(entity_id):
				var lart := RA2Art.art(str(lay.get("image", "")))
				if not lart.is_empty():
					bld_overlays.append({"art": lart, "frame": _layer_frame(lay, _elapsed)})
	elif str(art.get("kind", "")) == "vxl":
		frame = _vxl_frame_for(art, _elapsed, spin_enabled)
		var tur_id := str(art.get("turret", ""))
		if not tur_id.is_empty():
			tur = RA2Art.art(tur_id)
			if not tur.is_empty():
				tur_frame = _vxl_frame_for(tur, _elapsed, spin_enabled)
				var raw_off: Array = tur.get("draw_offset", [0, 0])
				if raw_off.size() >= 2:
					tur_offset = Vector2(float(raw_off[0]), float(raw_off[1]))
	else:
		var seq := RA2Art.seq(entity_id)
		var clip := _shp_clip(seq)
		if not clip.is_empty():
			var per := maxi(1, int(seq[clip].get("per", 1)))
			var phase := posmod(int(floor(_elapsed * SHP_FPS)), per) if (spin_enabled and per > 1) else 0
			var f := RA2Art.seq_frame(seq, clip, SHP_FACING, phase)
			if f < 0:
				f = RA2Art.seq_frame(seq, "Guard", 3, 0)
			frame = f if f >= 0 else 0
		else:
			var f2 := RA2Art.seq_frame(seq, "Guard", 3, 0)
			frame = f2 if f2 >= 0 else 0

	_last_drawn_sig = _current_anim_signature()

	var body_src := RA2Art.src_rect(art, frame)
	if not body_src.has_area():
		return
	var tur_src := RA2Art.src_rect(tur, tur_frame) if not tur.is_empty() else Rect2()
	var vis := _cached_anim_bounds(entity_id, is_building, art, frame, tur, tur_frame, tur_offset, body_src)
	var pad := 2.0
	var inner := Rect2(Vector2(pad, pad), (size - Vector2(pad * 2.0, pad * 2.0)).max(Vector2.ONE))
	var sc := minf(2.4, minf(inner.size.x / maxf(1.0, vis.size.x), inner.size.y / maxf(1.0, vis.size.y)))
	var origin := inner.position + (inner.size - vis.size * sc) * 0.5 - vis.position * sc

	RA2Art.draw_sprite(self, art, Rect2(origin, body_src.size * sc), body_src, Color.WHITE)
	if not tur.is_empty() and tur_src.has_area():
		RA2Art.draw_sprite(self, tur, Rect2(origin + tur_offset * sc, tur_src.size * sc), tur_src, Color.WHITE)
	for ov: Dictionary in bld_overlays:
		var oart: Dictionary = ov.art
		var osrc := RA2Art.src_rect(oart, int(ov.frame))
		if osrc.has_area():
			RA2Art.draw_sprite(self, oart, Rect2(origin, osrc.size * sc), osrc, Color.WHITE)

static func _merge_frame_bounds(vis: Rect2, art: Dictionary, frame: int, offset: Vector2) -> Rect2:
	var fsrc := RA2Art.src_rect(art, frame)
	if not fsrc.has_area():
		return vis
	var fvis := RA2Art.visible_sprite_rect(art, Rect2(offset, fsrc.size), fsrc)
	if not fvis.has_area():
		return vis
	return fvis if not vis.has_area() else vis.merge(fvis)

static func _cached_anim_bounds(eid: String, building: bool, art: Dictionary, frame: int, tur: Dictionary, tur_frame: int, tur_offset: Vector2, fallback: Rect2) -> Rect2:
	if building:
		return _cached_bounds(eid, true, art, frame, tur, tur_frame, tur_offset, fallback)
	var key := "anim:%s" % eid
	if _anim_bounds_cache.has(key):
		return _anim_bounds_cache[key]
	var vis := Rect2()
	if str(art.get("kind", "")) == "vxl":
		var facings := maxi(1, int(art.get("facings", 8)))
		var poses := maxi(1, int(art.get("poses", 1))) if float(art.get("fps", 0.0)) > 0.0 else 1
		var step := maxi(1, facings / 8)
		for p in poses:
			var fi := 0
			while fi < facings:
				vis = _merge_frame_bounds(vis, art, p * facings + fi, Vector2.ZERO)
				fi += step
		if not tur.is_empty():
			var tf := maxi(1, int(tur.get("facings", 8)))
			var tstep := maxi(1, tf / 8)
			var tfi := 0
			while tfi < tf:
				vis = _merge_frame_bounds(vis, tur, tfi, tur_offset)
				tfi += tstep
	else:
		var seq := RA2Art.seq(eid)
		var clip := _shp_clip(seq)
		if not clip.is_empty():
			var per := maxi(1, int(seq[clip].get("per", 1)))
			for ph in per:
				var f := RA2Art.seq_frame(seq, clip, SHP_FACING, ph)
				if f >= 0:
					vis = _merge_frame_bounds(vis, art, f, Vector2.ZERO)
		if not vis.has_area():
			vis = _merge_frame_bounds(vis, art, frame, Vector2.ZERO)
	if not vis.has_area():
		vis = Rect2(Vector2.ZERO, fallback.size)
	_anim_bounds_cache[key] = vis
	return vis

static func _cached_bounds(eid: String, building: bool, art: Dictionary, frame: int, tur: Dictionary, tur_frame: int, tur_offset: Vector2, fallback: Rect2) -> Rect2:
	var key := "%s:%d:%d" % [eid, 1 if building else 0, frame]
	if _bounds_cache.has(key):
		return _bounds_cache[key]
	var vis := RA2Art.visible_sprite_rect(art, Rect2(Vector2.ZERO, fallback.size), fallback)
	if not tur.is_empty():
		var tsrc := RA2Art.src_rect(tur, tur_frame)
		if tsrc.has_area():
			var tvis := RA2Art.visible_sprite_rect(tur, Rect2(tur_offset, tsrc.size), tsrc)
			if tvis.has_area():
				vis = tvis if not vis.has_area() else vis.merge(tvis)
	if not vis.has_area():
		vis = Rect2(Vector2.ZERO, fallback.size)
	_bounds_cache[key] = vis
	return vis

## 为 3D 沙盘 Sprite3D 与自动战斗演播构建并缓存高清合成纹理（合并主体 + 独立炮塔 + 阵营色重映射 + 玩家已装备皮肤）
static func build_sprite3d_texture(p_id: String, p_is_building: bool, p_color: Color, facing_ratio: float = 0.375, p_apply_skin: bool = false) -> Texture2D:
	var skin_code := equipped_skin_code(p_id, p_apply_skin)
	var key := "%s|%d|%s|%.2f|s%d" % [p_id, 1 if p_is_building else 0, p_color.to_html(false), facing_ratio, skin_code]
	if _tex_cache.has(key):
		return _tex_cache[key]

	var art := RA2Art.art(p_id)
	if art.is_empty():
		return null

	var frame := 0
	var tur: Dictionary = {}
	var tur_frame := 0
	var tur_offset := Vector2.ZERO

	if p_is_building:
		frame = 0
	elif str(art.get("kind", "")) == "vxl":
		var facings := maxi(1, int(art.get("facings", 8)))
		frame = posmod(int(round(float(facings) * facing_ratio)), facings)
		var tur_id := str(art.get("turret", ""))
		if not tur_id.is_empty():
			tur = RA2Art.art(tur_id)
			if not tur.is_empty():
				var tf := maxi(1, int(tur.get("facings", facings)))
				tur_frame = posmod(int(round(float(tf) * facing_ratio)), tf)
				var raw_off: Array = tur.get("draw_offset", [0, 0])
				if raw_off.size() >= 2:
					tur_offset = Vector2(float(raw_off[0]), float(raw_off[1]))
	else:
		var seq := RA2Art.seq(p_id)
		var f := RA2Art.seq_frame(seq, "Guard", 3, 0)
		frame = f if f >= 0 else 0

	var body_img := _extract_frame_image(art, frame)
	if body_img == null:
		return null

	var out_img: Image = body_img
	var scale_mult := float(art.get("detail_scale", 1.0)) if art.has("detail_tex") else 1.0
	if not tur.is_empty():
		var tur_img := _extract_frame_image(tur, tur_frame)
		if tur_img != null:
			var t_scale := float(tur.get("detail_scale", 1.0)) if tur.has("detail_tex") else 1.0
			if not is_equal_approx(t_scale, scale_mult):
				var target_sz := Vector2i(
					maxi(1, int(round(float(tur_img.get_width()) * scale_mult / maxf(0.1, t_scale)))),
					maxi(1, int(round(float(tur_img.get_height()) * scale_mult / maxf(0.1, t_scale))))
				)
				tur_img.resize(target_sz.x, target_sz.y, Image.INTERPOLATE_NEAREST)
			var off_px := Vector2i(int(round(tur_offset.x * scale_mult)), int(round(tur_offset.y * scale_mult)))
			var min_x := mini(0, off_px.x)
			var min_y := mini(0, off_px.y)
			var max_x := maxi(body_img.get_width(), off_px.x + tur_img.get_width())
			var max_y := maxi(body_img.get_height(), off_px.y + tur_img.get_height())
			var merged := Image.create(maxi(1, max_x - min_x), maxi(1, max_y - min_y), false, Image.FORMAT_RGBA8)
			merged.fill(Color(0, 0, 0, 0))
			merged.blend_rect(body_img, Rect2i(Vector2i.ZERO, body_img.get_size()), Vector2i(-min_x, -min_y))
			merged.blend_rect(tur_img, Rect2i(Vector2i.ZERO, tur_img.get_size()), Vector2i(off_px.x - min_x, off_px.y - min_y))
			out_img = merged

	# 紧凑裁切透明边缘，避免 Sprite3D 浮空或占位过大
	var used: Rect2i = out_img.get_used_rect()
	if used.has_area():
		out_img = out_img.get_region(used)

	# 若目标阵营色非基准蓝或装备了皮肤，按 house_remap.gdshader 同源公式像素重烘
	if skin_code >= 2 or not p_color.is_equal_approx(Color(HouseColor.BASE_HEX)):
		_remap_house_color_and_skin_in_place(out_img, p_color, skin_code)

	var tex := ImageTexture.create_from_image(out_img)
	_tex_cache[key] = tex
	return tex

static func _extract_frame_image(art: Dictionary, frame: int) -> Image:
	var src := RA2Art.src_rect(art, frame)
	if not src.has_area():
		return null
	var use_detail := art.has("detail_tex") and art.detail_tex is Texture2D
	var tex: Texture2D = art.detail_tex if use_detail else art.get("tex")
	if tex == null:
		return null
	var full: Image = tex.get_image()
	if full == null:
		return null
	if full.is_compressed():
		full.decompress()
	if full.get_format() != Image.FORMAT_RGBA8:
		full.convert(Image.FORMAT_RGBA8)
	var mult := float(art.get("detail_scale", 2.0)) if use_detail else 1.0
	var rect := Rect2i(
		int(round(src.position.x * mult)),
		int(round(src.position.y * mult)),
		maxi(1, int(round(src.size.x * mult))),
		maxi(1, int(round(src.size.y * mult)))
	)
	rect = rect.intersection(Rect2i(Vector2i.ZERO, full.get_size()))
	if not rect.has_area():
		return null
	return full.get_region(rect)

static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func _remap_house_color_and_skin_in_place(img: Image, target: Color, skin_code: int) -> void:
	var data := img.get_data()
	var w := img.get_width()
	var h := img.get_height()
	var bn := BASE_RGB.normalized()
	var do_house := not target.is_equal_approx(Color(HouseColor.BASE_HEX))
	var tr := target.r
	var tg := target.g
	var tb := target.b
	var idx := 0
	for py in h:
		for px in w:
			var a := data[idx + 3]
			if a > 12:
				var r := float(data[idx]) / 255.0
				var g := float(data[idx + 1]) / 255.0
				var b := float(data[idx + 2]) / 255.0
				var len_sq := r * r + g * g + b * b
				var is_house := false
				if len_sq >= MIN_LEN * MIN_LEN:
					var inv_len := 1.0 / sqrt(len_sq)
					var sim := (r * bn.x + g * bn.y + b * bn.z) * inv_len
					if sim >= COS_TOL:
						is_house = true
						if do_house:
							var lv := clampf((r * BASE_RGB.x + g * BASE_RGB.y + b * BASE_RGB.z) / BASE_LEN_SQ, 0.0, 1.35)
							r = tr * lv
							g = tg * lv
							b = tb * lv
				if skin_code >= 2 and not is_house and len_sq > 0.12 * 0.12:
					var rgb := _apply_skin_pixel(Vector3(r, g, b), skin_code, float(px) - float(w) * 0.5, float(py) - float(h) * 0.5)
					r = rgb.x
					g = rgb.y
					b = rgb.z
				data[idx] = clampi(int(round(r * 255.0)), 0, 255)
				data[idx + 1] = clampi(int(round(g * 255.0)), 0, 255)
				data[idx + 2] = clampi(int(round(b * 255.0)), 0, 255)
			idx += 4
	img.set_data(w, h, false, Image.FORMAT_RGBA8, data)

static func _apply_skin_pixel(rgb: Vector3, skin_code: int, lx: float, ly: float) -> Vector3:
	var light := rgb.x * 0.299 + rgb.y * 0.587 + rgb.z * 0.114
	if skin_code == 4:
		var glaze := Vector3(0.045, 0.105, 0.24).lerp(Vector3(0.14, 0.36, 0.63), _smoothstep(0.08, 0.33, light))
		glaze = glaze.lerp(Vector3(0.91, 0.95, 0.95), _smoothstep(0.22, 0.39, light))
		return rgb.lerp(glaze, 0.88)
	elif skin_code == 5:
		var steel := Vector3(0.055, 0.065, 0.08).lerp(Vector3(0.30, 0.25, 0.24), _smoothstep(0.10, 0.55, light))
		var copper := Vector3(0.64, 0.21, 0.055).lerp(Vector3(1.0, 0.70, 0.32), _smoothstep(0.40, 0.64, light))
		return rgb.lerp(steel.lerp(copper, _smoothstep(0.28, 0.44, light)), 0.92)
	elif skin_code >= 6 and skin_code <= 9:
		var shade: Vector3
		var mid_c: Vector3
		var edge_c: Vector3
		if skin_code == 6:
			shade = Vector3(0.055, 0.07, 0.10); mid_c = Vector3(0.23, 0.25, 0.29); edge_c = Vector3(0.91, 0.71, 0.37)
		elif skin_code == 7:
			shade = Vector3(0.06, 0.10, 0.13); mid_c = Vector3(0.23, 0.37, 0.40); edge_c = Vector3(0.82, 0.85, 0.76)
		elif skin_code == 8:
			var relief := clampf(light * 1.45, 0.0, 1.0)
			var graphite := Vector3(0.11, 0.13, 0.14) * (0.42 + light * 2.6)
			var enamel := Vector3(0.46, 0.29, 0.06).lerp(Vector3(1.0, 0.91, 0.27), relief)
			return graphite.lerp(enamel, _smoothstep(0.09, 0.30, light)) + Vector3(0.18, 0.21, 0.25) * _smoothstep(0.50, 0.90, light)
		else:
			shade = Vector3(0.085, 0.14, 0.22); mid_c = Vector3(0.49, 0.59, 0.66); edge_c = Vector3(0.94, 0.96, 0.92)
		var finish := shade.lerp(mid_c, _smoothstep(0.04, 0.34, light))
		return rgb.lerp(finish.lerp(edge_c, _smoothstep(0.32, 0.70, light)), 0.91)
	elif skin_code == 3:
		var mid_v := _smoothstep(0.06, 0.45, light)
		var steel := Vector3(0.12, 0.22, 0.29).lerp(Vector3(0.52, 0.68, 0.72), mid_v)
		steel = steel.lerp(Vector3(0.88, 0.94, 0.93), _smoothstep(0.40, 0.85, light))
		var stripe := fposmod((lx + ly * 0.7) / 24.0, 1.0)
		var reflector := _smoothstep(0.78, 0.83, stripe) * (1.0 - _smoothstep(0.93, 0.98, stripe))
		var amber := Vector3(0.52, 0.28, 0.065).lerp(Vector3(1.0, 0.82, 0.38), mid_v)
		return rgb.lerp(steel.lerp(amber, reflector), 0.86)
	else:
		# unit_skin == 2: 雪地迷彩（winter）
		var stripe := sin(lx * 0.38 + ly * 0.22 + 1.6 * sin(ly * 0.47))
		var pattern := Vector3(0.91, 0.94, 0.92) if stripe >= -0.15 else Vector3(0.47, 0.60, 0.66)
		return rgb.lerp(pattern * (0.30 + light), 0.74)
