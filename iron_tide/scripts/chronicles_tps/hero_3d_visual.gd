class_name ChroniclesHero3DVisual
extends Node3D
## 英雄列传通用纯正 RA2 英雄外观（严格按原版 hero_armor.gd 同像素系还原铁潮原生 RA2 英雄皮肤，启用 2× 高清细节页）：
##   - 主体：原生 RA2Art 8 方向 2× 高清精灵（全套行走/开火/卧倒/翻滚/欢呼/阵亡流畅动作，脚底精确落地 y=0）
##   - 炉火专属挂件：ember_furnace.svg（背后双排气橙亮散热炉匣）+ ember_pauldron.svg（铜钢铆接护肩与琥珀炉芯链坠）
##   - 炉火专属卧倒护甲：furnace_prone_armor.png（与 E2 同帧尺寸逐像素对齐，金鳞战垒卧倒时严丝合缝叠加）
##   - 守望者（E1）同步预留 sentinel_optic.svg + sentinel_aegis.svg 支持

const FurnaceCards = preload("res://scripts/units/furnace_legend.gd")
const HeroArmor = preload("res://scripts/units/hero_armor.gd")
const HERO_ARMOR_SHADER := preload("res://shaders/tps_billboard_remap.gdshader")
const TEX_FURNACE_PACK := preload("res://assets/cosmetics/heroes/ember_furnace.svg")
const TEX_FURNACE_PAULDRON := preload("res://assets/cosmetics/heroes/ember_pauldron.svg")
const TEX_WATCH_OPTIC := preload("res://assets/cosmetics/heroes/sentinel_optic.svg")
const TEX_WATCH_AEGIS := preload("res://assets/cosmetics/heroes/sentinel_aegis.svg")

var hero_id: String = "E2"
var visual_height: float = 1.76
var body_billboard: TpsRa2Billboard
var prone_armor_mesh: MeshInstance3D
var prone_armor_mat: ShaderMaterial
var pack_sprite: Sprite3D
var pauldron_sprite: Sprite3D
var jewel_light: OmniLight3D
var prone_active: bool = false
var _jewel_clock: float = 0.0
var _pack_base_scale_x: float = 1.0
var _pauldron_base_scale_x: float = 1.0

func setup(p_hero_id: String, p_house_hex: String = "", p_height: float = 1.76) -> void:
	hero_id = p_hero_id
	visual_height = p_height
	var resolved_hex := p_house_hex if not p_house_hex.is_empty() else ChroniclesCatalog.ally_house_hex()

	# 1. 原生 RA2Art 8 方向 2× 高清主体公告板（p_height 为真实人物身高，脚底精确贴地）
	body_billboard = TpsRa2Billboard.new()
	body_billboard.name = "HeroRa2Body"
	add_child(body_billboard)
	var shp_id := str(ChroniclesCatalog.hero(hero_id).get("shp", hero_id))
	body_billboard.setup(shp_id, resolved_hex, visual_height, 0.48)
	body_billboard.play("Guard", 9.0, true, true)
	if body_billboard.mat != null:
		# 保持近中性高还原环境光，与全军公告板统一色彩基线，避免强色偏扭曲玩家自选阵营色
		body_billboard.mat.set_shader_parameter("ambient_tint", Color(0.98, 0.98, 0.98))

	var mpp := body_billboard.meters_per_pixel
	var head_y := body_billboard.visible_head_y

	# 2. 炉火专属金鳞卧倒护甲层（furnace_prone_armor.png）
	if hero_id == "E2":
		prone_armor_mesh = MeshInstance3D.new()
		prone_armor_mesh.name = "FurnaceProneArmor"
		var quad := QuadMesh.new()
		quad.size = Vector2(visual_height, visual_height)
		prone_armor_mesh.mesh = quad
		prone_armor_mesh.position = Vector3(0.0, body_billboard.quad_center_y, 0.0)
		prone_armor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		prone_armor_mat = ShaderMaterial.new()
		prone_armor_mat.shader = HERO_ARMOR_SHADER
		prone_armor_mat.set_shader_parameter("tex", FurnaceCards.ARMOR)
		prone_armor_mat.set_shader_parameter("remap_enabled", 0.0)
		prone_armor_mat.set_shader_parameter("hit_flash", 0.0)
		prone_armor_mat.set_shader_parameter("tint_alpha", 1.0)
		prone_armor_mat.set_shader_parameter("ambient_tint", Vector3(1.0, 0.90, 0.78))
		prone_armor_mat.set_shader_parameter("billboard_y", 1.0)
		prone_armor_mat.set_shader_parameter("quad_offset", Vector2.ZERO)
		prone_armor_mesh.material_override = prone_armor_mat
		prone_armor_mesh.visible = false
		add_child(prone_armor_mesh)

	# 3. 英雄专属挂件（严格按原版 hero_armor.gd 像素比例缩放到真实人物身高）
	if hero_id == "E2" or hero_id == "E1":
		var is_allied := hero_id == "E1"
		var pack_tex: Texture2D = TEX_WATCH_OPTIC if is_allied else TEX_FURNACE_PACK
		var pauldron_tex: Texture2D = TEX_WATCH_AEGIS if is_allied else TEX_FURNACE_PAULDRON

		var pack_h := minf(head_y * 0.44, 13.0 * mpp)
		var pack_w := pack_h * (13.0 / 17.0)
		var ptex_w := maxf(1.0, float(pack_tex.get_width()))
		var ptex_h := maxf(1.0, float(pack_tex.get_height()))
		_pack_base_scale_x = (pack_w / pack_h) / (ptex_w / ptex_h)

		pack_sprite = Sprite3D.new()
		pack_sprite.name = "HeroBackPack"
		pack_sprite.texture = pack_tex
		pack_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		pack_sprite.shaded = false
		pack_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		pack_sprite.pixel_size = pack_h / ptex_h
		pack_sprite.scale = Vector3(_pack_base_scale_x, 1.0, 1.0)
		pack_sprite.render_priority = 2
		pack_sprite.visible = false
		add_child(pack_sprite)

		var paul_h := minf(head_y * 0.30, 9.6 * mpp)
		var paul_w := paul_h * (12.5 / 14.0)
		var atex_w := maxf(1.0, float(pauldron_tex.get_width()))
		var atex_h := maxf(1.0, float(pauldron_tex.get_height()))
		_pauldron_base_scale_x = (paul_w / paul_h) / (atex_w / atex_h)

		pauldron_sprite = Sprite3D.new()
		pauldron_sprite.name = "HeroPauldron"
		pauldron_sprite.texture = pauldron_tex
		pauldron_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		pauldron_sprite.shaded = false
		pauldron_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		pauldron_sprite.pixel_size = paul_h / atex_h
		pauldron_sprite.scale = Vector3(_pauldron_base_scale_x, 1.0, 1.0)
		pauldron_sprite.render_priority = 3
		pauldron_sprite.visible = false
		add_child(pauldron_sprite)

		jewel_light = OmniLight3D.new()
		jewel_light.name = "HeroCoreGlow"
		jewel_light.light_color = Color("#88eeff") if is_allied else Color("#ff9d3b")
		jewel_light.light_energy = 0.32
		jewel_light.omni_range = 2.4
		jewel_light.omni_attenuation = 1.75
		jewel_light.position = Vector3(0.0, head_y * 0.64, 0.0)
		add_child(jewel_light)

func set_house_color(col: Color) -> void:
	if body_billboard != null:
		body_billboard.set_house_color(col)

func get_house_color() -> Color:
	return body_billboard.get_house_color() if body_billboard != null else ChroniclesCatalog.ally_house_color()

func play(anim_name: String, fps: float = 10.0, loop: bool = true, restart: bool = false) -> void:
	if body_billboard != null:
		body_billboard.play(anim_name, fps, loop, restart)

func set_prone_armor_active(active: bool) -> void:
	prone_active = active

func trigger_hit_flash(duration: float = 0.14) -> void:
	if body_billboard != null:
		body_billboard.trigger_hit_flash(duration)

func get_head_height() -> float:
	return body_billboard.visible_head_y if body_billboard != null else visual_height

## 解析当前显示帧对应的真实人物躯干朝向（严格与 RA2 SHP 帧表及原版 hero_armor.gd 一致，避免挂件与身体脱相）
func _resolve_pose_bearing(cur_anim: String, cur_frame: int) -> float:
	if body_billboard == null:
		return 4.0
	if cur_anim in ["Idle1", "Idle2"] and HeroArmor.IDLE_BEARINGS.has(hero_id) and body_billboard.seq_table.has(cur_anim):
		var st: Dictionary = body_billboard.seq_table[cur_anim]
		var step := cur_frame - int(st.get("start", 0))
		var bearings: Array = HeroArmor.IDLE_BEARINGS[hero_id][0 if cur_anim == "Idle1" else 1]
		if step >= 0 and step < bearings.size():
			return float(bearings[step])
	if body_billboard.seq_table.has(cur_anim):
		var st_any = body_billboard.seq_table[cur_anim]
		if st_any is Dictionary and int((st_any as Dictionary).get("facings", 8)) <= 1:
			return 4.0 # Cheer / Paradrop 等单朝向动画固定正面朝向镜头
	return float(body_billboard.last_facing)

func update_visual(dt: float, actor_forward: Vector3, camera_pos: Vector3) -> void:
	_jewel_clock += dt
	if body_billboard != null:
		body_billboard.update_visual(dt, actor_forward, camera_pos)

	var cam_back := Vector3(0.0, 0.0, 1.0)
	var cam_right := Vector3(1.0, 0.0, 0.0)
	var active_cam := get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null
	if active_cam != null:
		var cb := Vector3(active_cam.global_transform.basis.z.x, 0.0, active_cam.global_transform.basis.z.z)
		if cb.length_squared() > 0.0001:
			cam_back = cb.normalized()
			cam_right = Vector3(cam_back.z, 0.0, -cam_back.x)
	else:
		var to_cam := Vector3(camera_pos.x - global_position.x, 0.0, camera_pos.z - global_position.z)
		if to_cam.length_squared() > 0.0001:
			cam_back = to_cam.normalized()
			cam_right = Vector3(cam_back.z, 0.0, -cam_back.x)

	var inv_basis := global_transform.basis.inverse()
	var head_y := body_billboard.visible_head_y if body_billboard != null else visual_height
	var cur_frame := body_billboard.current_frame if body_billboard != null else 0
	var cur_anim := body_billboard.current_anim if body_billboard != null else "Guard"

	# 同步炉火卧倒金鳞护甲（基于原帧完整逻辑尺寸计算，与 2× 细节页同样严格对齐）
	var show_prone_armor := false
	if prone_armor_mesh != null and prone_armor_mat != null and body_billboard != null and prone_active:
		var reg: Rect2 = FurnaceCards.armor_region(cur_frame)
		if reg.has_area():
			var atex: Texture2D = FurnaceCards.ARMOR
			var tw := maxf(1.0, float(atex.get_width()))
			var th := maxf(1.0, float(atex.get_height()))
			prone_armor_mat.set_shader_parameter("region_uv", Vector4(
				reg.position.x / tw,
				reg.position.y / th,
				reg.size.x / tw,
				reg.size.y / th
			))
			var src_full := RA2Art.src_rect(body_billboard.art_data, cur_frame)
			if src_full.has_area() and prone_armor_mesh.mesh is QuadMesh:
				(prone_armor_mesh.mesh as QuadMesh).size = Vector2(src_full.size.x * body_billboard.meters_per_pixel, src_full.size.y * body_billboard.meters_per_pixel)
			prone_armor_mesh.position = inv_basis * (cam_back * 0.015) + Vector3(0.0, body_billboard.quad_center_y, 0.0)
			show_prone_armor = true
	if prone_armor_mesh != null:
		prone_armor_mesh.visible = show_prone_armor

	var is_dead_anim := cur_anim.begins_with("Die")
	var show_attachments := (not show_prone_armor) and (not is_dead_anim)
	var head_px := body_billboard.frame_head_pixel(cur_frame) if body_billboard != null else Vector2.ZERO
	# 严格复刻原版 2D hero_armor.gd 的姿态朝向与左肩坐标系：
	# bearing 0..7 逆时针对应 N, NW, W, SW, S, SE, E, NE；shoulder = (forward.y, -forward.x)
	var bearing := _resolve_pose_bearing(cur_anim, cur_frame)
	var f2 := Vector2.UP.rotated(-bearing * TAU / float(RA2Art.INFANTRY_FACINGS))
	var shoulder2 := Vector2(f2.y, -f2.x)

	if pack_sprite != null:
		pack_sprite.visible = show_attachments
		if show_attachments:
			var pack_outward := -f2
			var pack_off_px := pack_outward * 5.0
			var pack_px := head_px + Vector2(pack_off_px.x, 5.0 + pack_off_px.y * 0.5)
			var pack_bb := body_billboard.pixel_to_billboard_offset(pack_px, cur_frame) if body_billboard != null else Vector2(0.0, head_y * 0.62)
			var pack_in_front := pack_off_px.y >= -0.1
			var depth_off := 0.015 if pack_in_front else -0.015
			var world_off := cam_right * pack_bb.x + cam_back * depth_off + Vector3(0.0, pack_bb.y, 0.0)
			pack_sprite.position = inv_basis * world_off
			pack_sprite.render_priority = 2 if pack_in_front else -1
			pack_sprite.flip_h = pack_outward.x > 0.1
			pack_sprite.scale = Vector3(_pack_base_scale_x * lerpf(0.48, 1.0, absf(pack_outward.y)), 1.0, 1.0)

	if pauldron_sprite != null:
		pauldron_sprite.visible = show_attachments
		if show_attachments:
			var paul_outward := shoulder2
			var paul_off_px := shoulder2 * 5.5 + f2 * 1.3
			# 原版 hero_armor.gd 护肩矩形为 Rect2(-6.25, -6, 12.5, 14)，中心在 mount.y + 1.0（即 head_px.y + 11.0）
			var paul_px := head_px + Vector2(paul_off_px.x, 11.0 + paul_off_px.y * 0.5)
			var paul_bb := body_billboard.pixel_to_billboard_offset(paul_px, cur_frame) if body_billboard != null else Vector2(0.0, head_y * 0.55)
			var paul_in_front := paul_off_px.y >= -0.1
			var depth_off := 0.018 if paul_in_front else -0.018
			var world_off := cam_right * paul_bb.x + cam_back * depth_off + Vector3(0.0, paul_bb.y, 0.0)
			pauldron_sprite.position = inv_basis * world_off
			pauldron_sprite.render_priority = 3 if paul_in_front else -1
			pauldron_sprite.flip_h = paul_outward.x > 0.1
			pauldron_sprite.scale = Vector3(_pauldron_base_scale_x * lerpf(0.48, 1.0, absf(paul_outward.y)), 1.0, 1.0)

	if jewel_light != null:
		var pulse := 0.65 + 0.45 * absf(sin(_jewel_clock * 2.6))
		jewel_light.light_energy = (0.55 if show_prone_armor else 0.32) * pulse
