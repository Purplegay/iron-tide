extends Control
## 主界面底部「前线检阅」随机单位动态巡逻带：
## 1. 随机抽取经典作战单位，按 MetaProgress.Cosmetics 合法可拥有目录随机穿戴整套皮肤、3D 挂件饰品与武器特效；
## 2. SubViewport 使用标准红警2 Iso 投影矩阵，单位与特效 1:1 直立零变形，并实时同步顶栏阵营色；
## 3. 左键点击任意巡逻单位，直接复用游戏战场原版武器发射链（真实 Projectile / Beam / Ra3Mirage / Ra3Expansion / Ra3Soviet / WeaponLook / Ra2Fx / Ra2Sfx）。

const Cosmetics = preload("res://scripts/rules/cosmetic_catalog.gd")
const Styles = preload("res://scripts/units/unit_cosmetics.gd")
const CommandoFx = preload("res://scripts/units/commando_shot_fx.gd")
const CommandoSkin = preload("res://scripts/units/commando_skin.gd")
const Ra3Mirage = preload("res://scripts/units/ra3_mirage.gd")
const Ra3MirageAudio = preload("res://scripts/units/ra3_mirage_audio.gd")
const Ra3WeaponFx = preload("res://scripts/units/ra3_weapon_fx.gd")
const Ra3Expansion = preload("res://scripts/units/ra3_expansion.gd")
const Ra3Soviet = preload("res://scripts/units/ra3_soviet.gd")

const PARADE_COUNT := 8
const HERO_SKIN_UNITS := ["TANY", "BORIS"]
const EXCLUDED_IDS := {
	"HORNET": true,
	"DMISL": true,
	"V3ROCKET": true,
	"ASW": true,
	"PDPLANE": true,
	"PARACH": true,
	"POLARB": true,
	"YURIKO": true,
	"CMIN": true,
	"HARV": true,
	"SMIN": true,
	"AMCV": true,
	"SMCV": true,
	"YMCV": true,
	"ENGI": true,
	"SENGI": true,
	"YENGINEER": true,
	"SPY": true,
}

class ParadeTarget extends Node2D:
	var side := "enemy"
	var hp := 99999.0
	var max_hp := 99999.0
	var _dead := false
	var radius := 10.0
	var armor := "medium"
	var ra2_armor := "medium"
	var is_air := false
	var is_naval := false
	func is_air_target() -> bool:
		return is_air
	func art_center() -> Vector2:
		return global_position
	func receive_hit(_d = 0.0, _t = "", _b = {}, _s = null, _w = "") -> void:
		pass

class ParadeUnit extends Unit:
	var trial: Dictionary = {}
	func cosmetic_preview_travel(delta: float) -> Vector2:
		return velocity * delta
	func cosmetic_outfit() -> Dictionary:
		if special.has("academy_hero"):
			return {}
		return trial.duplicate()
	func _visual_lift() -> float:
		return night_skin.hover_lift(self, true) if night_skin != null else 0.0

var _viewport: SubViewport = null
var _stage_view: TextureRect = null
var _unit_layer: Node2D = null
var _fx_host: Node2D = null
var _iso_proj: Transform2D = Transform2D.IDENTITY
var _iso_inv: Transform2D = Transform2D.IDENTITY
var _actors: Array[Dictionary] = []
var _house_color: Color = Color(HouseColor.BASE_HEX)
var _hover_index: int = -1
var _shuffle_btn: Button = null
var _rng := RandomNumberGenerator.new()
var _ra3_refresh_clock: float = 0.0
var _last_clicked_fx: String = ""
var _owns_fx_groups: bool = false

func _ready() -> void:
	name = "MenuUnitParade"
	custom_minimum_size = Vector2(0, 94)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_rng.randomize()
	_house_color = HouseColor.player_color()
	_build_stage()
	_build_overlay_controls()
	_pick_random_roster()
	resized.connect(_sync_stage_size)
	_sync_stage_size.call_deferred()
	mouse_exited.connect(func():
		_hover_index = -1
		queue_redraw())

func _exit_tree() -> void:
	if _owns_fx_groups and is_instance_valid(_fx_host):
		if _fx_host.is_in_group("effects_root"):
			_fx_host.remove_from_group("effects_root")
		if _fx_host.is_in_group("projectiles_root"):
			_fx_host.remove_from_group("projectiles_root")
	_owns_fx_groups = false

func _build_stage() -> void:
	_stage_view = TextureRect.new()
	_stage_view.name = "ParadeViewportTexture"
	_stage_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage_view.stretch_mode = TextureRect.STRETCH_SCALE
	_stage_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage_view)

	_viewport = SubViewport.new()
	_viewport.name = "ParadeSubViewport"
	_viewport.size = Vector2i(1440, 94)
	_viewport.world_2d = World2D.new()
	_viewport.transparent_bg = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_stage_view.add_child(_viewport)
	_sync_iso_projection()
	_stage_view.texture = _viewport.get_texture()

	_unit_layer = Node2D.new()
	_unit_layer.name = "ParadeUnitLayer"
	_viewport.add_child(_unit_layer)

	# 标准战场等距特效与弹丸宿主：直接承接 Projectile / Effects / Ra2Fx / Ra3WeaponFx / WeaponLook
	_fx_host = Node2D.new()
	_fx_host.name = "ParadeWeaponFxHost"
	_fx_host.z_index = 20
	_viewport.add_child(_fx_host)

	if get_tree().get_first_node_in_group("effects_root") == null:
		_fx_host.add_to_group("effects_root")
		_fx_host.add_to_group("projectiles_root")
		_owns_fx_groups = true

func _sync_iso_projection() -> void:
	_iso_proj = Transform2D(Iso.dir(Vector2.RIGHT), Iso.dir(Vector2.DOWN), Vector2.ZERO)
	_iso_inv = _iso_proj.affine_inverse()
	if is_instance_valid(_viewport) and _viewport.is_inside_tree():
		_viewport.canvas_transform = _iso_proj

func _screen_to_world(scr_pos: Vector2) -> Vector2:
	return _iso_inv * scr_pos

func _screen_right_angle() -> float:
	return _iso_inv.x.normalized().angle()

func _build_overlay_controls() -> void:
	var tag := UiKit.make_label("前线检阅 · 随机涂装/饰品 · 点击单位实机试射", 10, Color(0.45, 0.60, 0.74, 0.85))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tag.offset_left = 14
	tag.offset_top = 5
	add_child(tag)

	_shuffle_btn = Button.new()
	_shuffle_btn.name = "ParadeShuffleButton"
	_shuffle_btn.text = "换一批"
	_shuffle_btn.tooltip_text = "随机更换底部巡逻单位及其皮肤与饰品"
	_shuffle_btn.add_theme_font_size_override("font_size", 11)
	_shuffle_btn.add_theme_stylebox_override("normal", UiKit.panel_style(Color(0.075, 0.110, 0.165, 0.88), Color(0.180, 0.280, 0.400, 0.85), 3, 1, 6))
	_shuffle_btn.add_theme_stylebox_override("hover", UiKit.panel_style(Color(0.115, 0.170, 0.250, 0.96), Color(0.380, 0.660, 0.940, 0.95), 3, 1, 6))
	_shuffle_btn.add_theme_stylebox_override("pressed", UiKit.panel_style(Color(0.090, 0.200, 0.320, 0.96), Color(0.550, 0.820, 1.0, 0.95), 3, 1, 6))
	_shuffle_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_shuffle_btn.add_theme_color_override("font_color", Color(0.68, 0.82, 0.95))
	_shuffle_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	_shuffle_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_shuffle_btn.offset_left = -64
	_shuffle_btn.offset_right = -10
	_shuffle_btn.offset_top = 5
	_shuffle_btn.offset_bottom = 26
	_shuffle_btn.z_index = 10
	_shuffle_btn.pressed.connect(shuffle_units)
	add_child(_shuffle_btn)

func _sync_stage_size() -> void:
	if not is_instance_valid(_viewport):
		return
	var w := maxi(320, int(round(size.x if size.x > 10.0 else 1440.0)))
	var h := maxi(64, int(round(size.y if size.y > 10.0 else 94.0)))
	if _viewport.size != Vector2i(w, h):
		_viewport.size = Vector2i(w, h)
	_sync_iso_projection()
	_layout_actors()

func shuffle_units() -> void:
	_clear_fx()
	_pick_random_roster()
	_layout_actors()
	queue_redraw()

func get_unit_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for actor in _actors:
		out.append(str(actor.id))
	return out

func get_styled_count() -> int:
	var n := 0
	for actor in _actors:
		if not (actor.outfit as Dictionary).is_empty() or bool(actor.hero_skin):
			n += 1
	return n

func get_last_clicked_fx() -> String:
	return _last_clicked_fx

func _clear_fx() -> void:
	if is_instance_valid(_fx_host):
		for child in _fx_host.get_children():
			child.queue_free()

func _has_playable_weapon(uid: String, def: Dictionary) -> bool:
	if Styles.is_ra3(def):
		return true
	if uid in ["TERROR", "DTRUCK"]:
		return true
	var w: Dictionary = def.get("weapon", {})
	if not w.is_empty() and (float(w.get("damage", 0.0)) > 0.0 or not str(w.get("ra2_weapon_id", "")).is_empty()):
		return true
	return not def.get("anti_air_weapon", {}).is_empty()

func _collect_candidate_pools() -> Dictionary:
	var ra3_pool: Array[String] = []
	var featured_ra2: Array[String] = []
	var general_pool: Array[String] = []
	for uid_var in GameData.unit_index.keys():
		var uid := str(uid_var)
		if uid.is_empty() or EXCLUDED_IDS.get(uid, false):
			continue
		var def: Dictionary = GameData.unit_index.get(uid, {})
		if def.is_empty() or not _has_playable_weapon(uid, def):
			continue
		var is_ra3: bool = Styles.is_ra3(def)
		if not is_ra3:
			var art := RA2Art.art(uid)
			if art.is_empty():
				continue
			var kind := str(art.get("kind", ""))
			if kind != "vxl" and kind != "shp":
				continue
			if not RA2Art.src_rect(art, 0).has_area():
				continue
		if is_ra3:
			ra3_pool.append(uid)
		elif Cosmetics.EXCLUSIVE_SKINS.has(uid) or Cosmetics.WEAPON_FX.has(uid) or uid in HERO_SKIN_UNITS:
			featured_ra2.append(uid)
		else:
			general_pool.append(uid)
	return {"ra3": ra3_pool, "featured": featured_ra2, "general": general_pool}

func _random_available_outfit(uid: String, def: Dictionary) -> Dictionary:
	var outfit := {}
	if Styles.is_ra3(def):
		if Cosmetics.available(uid, "paint", "ice") and _rng.randf() < 0.50:
			outfit["paint"] = "ice"
		var top_choices: Array[String] = []
		for k in Styles.TOP.keys():
			if k != "stock" and Cosmetics.available(uid, "top", str(k)):
				top_choices.append(str(k))
		if not top_choices.is_empty() and _rng.randf() < 0.80:
			outfit["top"] = top_choices[_rng.randi_range(0, top_choices.size() - 1)]
		var wing_choices: Array[String] = []
		for k in Styles.WINGS.keys():
			if k != "stock" and Cosmetics.available(uid, "wing", str(k)):
				wing_choices.append(str(k))
		if not wing_choices.is_empty() and _rng.randf() < 0.72:
			outfit["wing"] = wing_choices[_rng.randi_range(0, wing_choices.size() - 1)]
		var tail_choices: Array[String] = []
		for k in Styles.TAILS.keys():
			if k != "stock" and Cosmetics.available(uid, "tail", str(k)):
				tail_choices.append(str(k))
		if not tail_choices.is_empty() and _rng.randf() < 0.85:
			outfit["tail"] = tail_choices[_rng.randi_range(0, tail_choices.size() - 1)]
		if Cosmetics.WEAPON_FX.has(uid):
			outfit["weapon_fx"] = str(Cosmetics.WEAPON_FX[uid])
		if outfit.is_empty():
			if not top_choices.is_empty():
				outfit["top"] = top_choices[0]
			elif not wing_choices.is_empty():
				outfit["wing"] = wing_choices[0]
			else:
				outfit["paint"] = "ice"
		return outfit

	if Cosmetics.EXCLUSIVE_SKINS.has(uid):
		var ex_skin := str(Cosmetics.EXCLUSIVE_SKINS[uid])
		if _rng.randf() < 0.82:
			outfit["skin"] = ex_skin
		elif Cosmetics.available(uid, "skin", "winter"):
			outfit["skin"] = "winter"
	elif Cosmetics.available(uid, "skin", "winter") and _rng.randf() < 0.55:
		outfit["skin"] = "winter"

	if Cosmetics.WEAPON_FX.has(uid):
		outfit["weapon_fx"] = str(Cosmetics.WEAPON_FX[uid])

	var saved: Dictionary = MetaProgress.cosmetic_style(uid)
	for slot in saved.keys():
		var val := str(saved[slot])
		if val != "stock" and not outfit.has(slot) and Cosmetics.available(uid, str(slot), val):
			outfit[str(slot)] = val
	return outfit

func _outfit_summary(uid: String, outfit: Dictionary, hero_skin: bool) -> String:
	var tags: Array[String] = []
	if hero_skin:
		tags.append("赛博战衣" if uid == "TANY" else "海滨汽水")
	for slot in ["skin", "paint", "top", "wing", "tail", "weapon_fx"]:
		var val := str(outfit.get(slot, "stock"))
		if val.is_empty() or val == "stock":
			continue
		var nm := Cosmetics.display_name(val)
		if not nm.is_empty() and nm not in tags:
			tags.append(nm)
	if tags.is_empty():
		return "原版"
	if tags.size() > 2:
		return "%s · %s" % [tags[0], tags[1]]
	return " · ".join(tags)

func _pick_random_roster() -> void:
	var pools := _collect_candidate_pools()
	var ra3_pool: Array = pools.ra3
	var featured: Array = pools.featured
	var general: Array = pools.general
	_shuffle_array(ra3_pool)
	_shuffle_array(featured)
	_shuffle_array(general)

	var picked: Array[String] = []
	var used := {}
	var take := func(src: Array, count: int):
		var added := 0
		for uid_var in src:
			if added >= count:
				break
			var uid := str(uid_var)
			if used.has(uid):
				continue
			used[uid] = true
			picked.append(uid)
			added += 1

	take.call(ra3_pool, 2)
	take.call(featured, 4)
	take.call(general, 2)
	if picked.size() < PARADE_COUNT:
		take.call(featured, PARADE_COUNT - picked.size())
	if picked.size() < PARADE_COUNT:
		take.call(general, PARADE_COUNT - picked.size())
	if picked.size() < PARADE_COUNT:
		take.call(ra3_pool, PARADE_COUNT - picked.size())
	_shuffle_array(picked)

	_rebuild_actors(picked)

func _shuffle_array(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _rebuild_actors(ids: Array[String]) -> void:
	for actor in _actors:
		var u: Node = actor.get("unit", null)
		if is_instance_valid(u):
			u.queue_free()
	_actors.clear()
	_hover_index = -1

	var march_angle := _screen_right_angle()
	for uid in ids:
		var def: Dictionary = GameData.get_unit(uid)
		if def.is_empty():
			continue
		var outfit := _random_available_outfit(uid, def)
		var hero_skin := uid in HERO_SKIN_UNITS and _rng.randf() < 0.85
		var u := ParadeUnit.new()
		u.name = "ParadeUnit_" + uid
		u.trial = outfit
		u.set_meta("stack_preview", true)
		if hero_skin:
			u.special["hero_skin"] = true
		u.setup(def.duplicate(true), "ally", Vector2.ZERO)
		u.collision_layer = 0
		u.collision_mask = 0
		_unit_layer.add_child(u)
		u.set_physics_process(false)
		u.process_mode = Node.PROCESS_MODE_DISABLED
		for grp in ["combatants", "allies", "enemy_targets", "ground_units", "air_units"]:
			if u.is_in_group(grp):
				u.remove_from_group(grp)
		u.hull_angle = march_angle
		u.turret_angle = march_angle
		u.aim_dir = Vector2.from_angle(march_angle)
		u.refresh_house_color()
		if u._ra3_model != null:
			Styles.install(u._ra3_model, u.cosmetic_outfit(), "")
			u._ra3_model.sync_pose()
			u._ra3_model.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

		var is_air := bool(def.get("flying", false)) or str(def.get("domain", "")) == "air" or uid in ["JUMPJET", "SCHP", "ZEP", "DISK", "ORCA", "BEAG", "APACHE", "R3HARBINGER"]
		var is_ra3 := u._ra3_model != null
		var base_scale := _unit_scale(uid, u, is_ra3)
		u.scale = Vector2.ONE * base_scale

		var actor := {
			"id": uid,
			"name": str(def.get("name", uid)),
			"outfit": outfit,
			"hero_skin": hero_skin,
			"outfit_label": _outfit_summary(uid, outfit, hero_skin),
			"unit": u,
			"is_air": is_air,
			"is_ra3": is_ra3,
			"x": 0.0,
			"y": 42.0 if is_air else (66.0 if is_ra3 else 68.0),
			"speed": _rng.randf_range(34.0, 46.0) if is_air else (_rng.randf_range(20.0, 30.0) if u.radius >= 14.0 else _rng.randf_range(14.0, 20.0)),
			"age": _rng.randf_range(0.0, 8.0),
			"turret_phase": _rng.randf_range(0.0, TAU),
			"bob_phase": _rng.randf_range(0.0, TAU),
			"recoil": 0.0,
			"fire_hold": 0.0,
		}
		_actors.append(actor)

func _unit_scale(uid: String, u: Unit, is_ra3: bool) -> float:
	if is_ra3:
		return 0.58 if uid == "R3HARBINGER" else 0.72
	if u.night_skin != null:
		return 0.72
	if uid in ["APOC", "ZEP", "DRED", "CARRIER", "DISK"]:
		return 0.72
	if u.radius <= 11.0:
		return 1.02
	return 0.86

func _layout_actors() -> void:
	if _actors.is_empty():
		return
	var w := maxf(size.x, 960.0)
	var span := (w + 80.0) / float(_actors.size())
	for i in range(_actors.size()):
		var actor: Dictionary = _actors[i]
		actor.x = 56.0 + float(i) * span + _rng.randf_range(-14.0, 14.0)
		var u: Unit = actor.unit
		if is_instance_valid(u):
			u.position = _screen_to_world(Vector2(float(actor.x), float(actor.y)))

func _hit_test_actor(mp: Vector2) -> int:
	var hit := -1
	var best_dist := 44.0
	for i in range(_actors.size()):
		var actor: Dictionary = _actors[i]
		var c := Vector2(float(actor.x), float(actor.y) - 10.0)
		var d := mp.distance_to(c)
		if d < best_dist:
			best_dist = d
			hit = i
	return hit

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hit := _hit_test_actor((event as InputEventMouseMotion).position)
		if hit != _hover_index:
			_hover_index = hit
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var hit := _hit_test_actor(mb.position)
			if hit >= 0:
				trigger_attack(hit)
				accept_event()

func _spawn_dummy_target(world_pos: Vector2, air_target: bool = false) -> ParadeTarget:
	var t := ParadeTarget.new()
	t.position = world_pos
	t.is_air = air_target
	_fx_host.add_child(t)
	var t_ref: WeakRef = weakref(t)
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(func():
		var node: Node = t_ref.get_ref()
		if node != null and is_instance_valid(node):
			node.queue_free())
	return t

func trigger_attack(index: int) -> String:
	if index < 0 or index >= _actors.size():
		return ""
	var actor: Dictionary = _actors[index]
	var u: ParadeUnit = actor.unit
	if not is_instance_valid(u) or not is_instance_valid(_fx_host):
		return ""

	var scr_x: float = float(actor.x)
	var scr_y: float = float(actor.y)
	var shoot_left := scr_x > size.x - 130.0 and size.x > 260.0
	var dx := -130.0 if shoot_left else minf(155.0, maxf(105.0, size.x - scr_x - 32.0))
	var target_scr := Vector2(clampf(scr_x + dx, 24.0, maxf(260.0, size.x) - 24.0), scr_y)
	var target_world := _screen_to_world(target_scr)

	var aim_vec := (target_world - u.global_position).normalized()
	var aim_angle := aim_vec.angle() if not aim_vec.is_zero_approx() else _screen_right_angle()
	u.turret_angle = aim_angle
	u.aim_dir = Vector2.from_angle(aim_angle)
	u._fire_anim_time = 0.0
	actor.recoil = 1.0
	actor.fire_hold = 0.45

	if u._ra3_model != null:
		u._ra3_model.sync_pose()
		u._ra3_model.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	var fx_kind := _fire_real_battle_weapon(u, target_world)
	_last_clicked_fx = fx_kind
	return fx_kind

func _fire_real_battle_weapon(u: ParadeUnit, target_world: Vector2) -> String:
	var weapon: Dictionary = u._active_weapon()
	if weapon.is_empty():
		weapon = u.data.get("anti_air_weapon", {})
	var target := _spawn_dummy_target(target_world, false)
	var uid := u.unit_id

	# 1. RA3 幻影坦克：原版棱镜光束特效与音效
	if Ra3Mirage.handles(u):
		Ra3WeaponFx.spawn(u, target, u._weapon_muzzle())
		Ra3MirageAudio.ensure(u).fire()
		return "ra3_mirage"

	# 2. RA3 未来坦克 / 先锋炮艇：原版音效 + 无 Battle 依赖的标准 Projectile 投射物与爆炸
	if Ra3Expansion.handles(u):
		u.special["ra3_fire_anim"] = 0.5
		u.special["ra3_barrel"] = int(u.special.get("ra3_barrel", 0)) + 1
		var muzzle := u._weapon_muzzle()
		var synth_w := {
			"damage": 85.0 if uid == Ra3Expansion.FUTURE else 60.0,
			"projectile_speed": 900.0 if uid == Ra3Expansion.FUTURE else 1100.0,
			"attack_type": "cannon",
			"ra2_warhead": "AP" if uid == Ra3Expansion.FUTURE else "HE",
			"ra2_projectile": "Cannon",
		}
		if uid == Ra3Expansion.FUTURE:
			Ra2Sfx.play("RA3_EXP_ALL_FutureTank_Weapon1FireMS", muzzle)
			Effects.spawn_flash(muzzle, 16.0, Color("#7ef0ff"))
		else:
			Ra2Sfx.play("RA3_EXP_ALL_HarbingerGunship_Weapon1FireMS", muzzle)
			Effects.spawn_flash(muzzle, 14.0, Color("#ffd166"))
		var shot := Projectile.new()
		shot.setup(muzzle, target, synth_w, float(synth_w.damage), {}, "ally", u)
		if uid == Ra3Expansion.FUTURE:
			shot.front_color = Color("#b8fbff")
			shot.tail_color = Color("#48c6ff")
		_fx_host.add_child(shot)
		return "ra3_expansion:" + uid

	# 3. RA3 苏联单位（R3TESLA 原版磁暴电弧 / R3APOC 原版双炮与蓝电回旋 / R3REAPER 榴弹）
	if u.data.has("soviet_ra3"):
		u.special["ra3_barrel"] = int(u.special.get("ra3_barrel", 0)) + 1
		var muzzle := u._weapon_muzzle()
		if uid == "R3TESLA":
			Ra2Sfx.play("RA3_SOV_FIRE_R3TESLA", muzzle)
			Ra3Soviet.TankPose.Beam.spawn(u, target, false)
			return "ra3_soviet:R3TESLA"
		Ra2Sfx.play("RA3_SOV_FIRE_" + ("grenade" if uid == "R3REAPER" else "R3APOC"), muzzle)
		var look := Effects.Looks.current(u, true)
		if uid == "R3APOC" and look == Effects.Looks.BlueArc.ID:
			u.special["barrel_age"] = [0.0, 1.0]
			Effects.Looks.BlueArc.spawn(_fx_host, muzzle, true, u.turret_angle)
			Effects.Looks.BlueArc.spawn(_fx_host, target_world, false, 0.0, 0.09)
			return "blue_arc"
		var synth_soviet := {
			"damage": float(weapon.get("damage", 55.0)),
			"projectile_speed": 450.0 if uid == "R3REAPER" else 1050.0,
			"attack_type": "cannon",
			"ra2_warhead": "HE" if uid == "R3REAPER" else "AP",
			"ra2_projectile": "Ballistic" if uid == "R3REAPER" else "Cannon",
		}
		var shot := Projectile.new()
		shot.setup(muzzle, target, synth_soviet, float(synth_soviet.damage), {}, "ally", u)
		_fx_host.add_child(shot)
		return "ra3_soviet:" + uid

	# 4. 恐怖分子 / 自爆卡车：原版爆炸或 LOVE & PEACE 爱心爆破
	if uid in ["TERROR", "DTRUCK"]:
		var look := Effects.Looks.current(u, true)
		Ra2Sfx.play_weapon(weapon, u.global_position)
		if not look.is_empty() and Effects.Looks.impact(_fx_host, target_world, look):
			return look
		u._spawn_impact_anim(target_world, maxf(120.0, float(weapon.get("damage", 150.0))), true)
		return "ra2_suicide:" + uid

	if weapon.is_empty():
		return ""

	var burst := clampi(int(weapon.get("burst", 1)), 1, 2)
	var kind := _fire_ra2_barrel(u, target, weapon, 0, burst)
	if burst >= 2:
		var u_ref: WeakRef = weakref(u)
		var t_ref: WeakRef = weakref(target)
		var w_copy := weapon.duplicate(true)
		var tw := create_tween()
		tw.tween_interval(clampf(float(weapon.get("burst_delay", 0.12)), 0.08, 0.20))
		tw.tween_callback(func():
			var un: ParadeUnit = u_ref.get_ref()
			var tg: ParadeTarget = t_ref.get_ref()
			if un != null and is_instance_valid(un) and tg != null and is_instance_valid(tg) and is_instance_valid(_fx_host):
				_fire_ra2_barrel(un, tg, w_copy, 1, burst))
	return kind

func _fire_ra2_barrel(u: ParadeUnit, target: ParadeTarget, weapon: Dictionary, barrel_index: int, burst: int) -> String:
	var muzzle := u._weapon_muzzle(barrel_index)
	var wid := str(weapon.get("ra2_weapon_id", ""))
	var dmg := maxf(25.0, float(weapon.get("damage", 35.0)))
	var pspd := float(weapon.get("projectile_speed", 0.0))
	u._burst_left = maxi(0, burst - barrel_index)

	# 专属皮肤炮口联动（北境天文台七星连线 / 皮卡丘双耳电弧 / 日冕玻璃棱镜 / 岸防导弹尾焰等）
	if u.yr_finish != null:
		u.yr_finish.fire(barrel_index, weapon, Iso.dir(muzzle - u.global_position))

	# 英雄皮肤专属武器特效（赛博谭雅镭射 / 汽水鲍里斯气泡枪）
	var commando_look := CommandoFx.primary_style(u, weapon) if u.special.get("hero_skin", false) else ""
	if not commando_look.is_empty():
		CommandoFx.spawn(_fx_host, commando_look, CommandoSkin.shot_origin(u, muzzle), target.global_position)
		Effects.Looks.impact(_fx_host, target.global_position, commando_look)
		Ra2Sfx.play_weapon(weapon, muzzle)
		return commando_look

	# 原版炮口 SHP 火光与原版武器音效
	u._spawn_muzzle_fx(muzzle, wid)
	Ra2Sfx.play_weapon(weapon, muzzle)

	# 27 把数据驱动光束/激光/电弧/辐射/超时空/光棱武器（完全同源）
	var beam := GameData.ra2_beam_spec(wid)
	var beam_drawn := false
	var look_used := ""
	if u.unit_id == "DISK" and str(weapon.get("name", "")) in ["DiskLaser", "DiskLaserE"]:
		Effects.spawn_beam(muzzle, target.global_position, Color("ff454c"), "laser", 2.5, 0.24, "", _fx_host, false, false, true, u.global_position, target.global_position)
		beam_drawn = true
		look_used = "disk_laser"
	elif not beam.is_empty():
		var bcol: Color = beam.get("color", Color.WHITE)
		if beam.get("house", false) == true:
			bcol = HouseColor.color_for_side(u.side, "")
		look_used = Effects.Looks.current(u, true)
		Effects.spawn_beam(
			muzzle,
			target.global_position,
			bcol,
			str(beam.get("kind", "laser")),
			float(beam.get("thickness", 2.5)),
			float(beam.get("duration", 0.14)),
			look_used,
			_fx_host,
			false,
			u.yr_finish != null and u.unit_id == "TTNK"
		)
		# 光棱坦克蓝红交替折射副光束
		if look_used in ["prism_blue", "prism_red"]:
			for offset_scr in [Vector2(36, -15), Vector2(32, 15)]:
				var branch_end := target.global_position + (_iso_inv.basis_xform(offset_scr))
				Effects.spawn_beam(target.global_position, branch_end, bcol, "laser", 2.0, 0.28, look_used, _fx_host, true)
		beam_drawn = true

	if pspd > 0.0:
		# 真实战场投射物（完整复用 Projectile：真实 SHP 弹体、抛物线、导弹尾烟、静默声呐、再入流星、像素 BLAST、熔芯双响与原版爆炸）
		var p := Projectile.new()
		p.setup(muzzle, target, weapon, dmg, {}, "ally", u)
		_fx_host.add_child(p)
		var p_look := str(p.splinters.get("weapon_look", ""))
		return p_look if not p_look.is_empty() else ("projectile:" + wid)

	# 瞬发武器（电弧 / 步兵枪火 / 超时空 / 光束）：直接走原版命中动画与武器皮肤特效
	var at := str(weapon.get("attack_type", "bullet"))
	if at == "tesla" and not beam_drawn:
		Effects.spawn_beam(muzzle, target.global_position, Color(0.6, 0.9, 1.0), "tesla", 2.2, 0.12, Effects.Looks.current(u, true), _fx_host)
		beam_drawn = true
	if look_used == "time_fracture":
		Effects.Looks.Signature.spawn(_fx_host, target.global_position, "chrono_sample")
	else:
		u._spawn_impact_anim(target.global_position, dmg, true)
	return look_used if not look_used.is_empty() else ("instant:" + wid)

func _process(delta: float) -> void:
	var current_col := HouseColor.player_color()
	if not current_col.is_equal_approx(_house_color):
		_house_color = current_col
		for actor in _actors:
			var u: Unit = actor.unit
			if is_instance_valid(u):
				u.refresh_house_color()
				if u._ra3_model != null:
					u._ra3_model.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	var w := size.x
	if w <= 10.0:
		return

	_ra3_refresh_clock += delta
	var tick_ra3 := _ra3_refresh_clock >= (1.0 / 15.0)
	if tick_ra3:
		_ra3_refresh_clock = 0.0

	var march_angle := _screen_right_angle()
	for i in range(_actors.size()):
		var actor: Dictionary = _actors[i]
		var u: ParadeUnit = actor.unit
		if not is_instance_valid(u):
			continue
		var slowing := (i == _hover_index) or float(actor.fire_hold) > 0.0
		var spd: float = float(actor.speed) * (0.22 if slowing else 1.0)
		actor.x = float(actor.x) + spd * delta
		if float(actor.x) > w + 56.0:
			actor.x = -56.0
		actor.age = float(actor.age) + delta
		actor.recoil = maxf(0.0, float(actor.recoil) - delta * 4.5)
		actor.fire_hold = maxf(0.0, float(actor.fire_hold) - delta)

		var bob := sin(float(actor.age) * 2.5 + float(actor.bob_phase)) * (2.6 if bool(actor.is_air) else 0.0)
		var recoil_shift := -float(actor.recoil) * 4.5
		u.position = _screen_to_world(Vector2(float(actor.x) + recoil_shift, float(actor.y) + bob))
		u.hull_angle = march_angle
		if float(actor.fire_hold) <= 0.0:
			u.turret_angle = march_angle + sin(float(actor.age) * 0.9 + float(actor.turret_phase)) * 0.22
			u.aim_dir = Vector2.from_angle(u.turret_angle)
		u._anim = float(actor.age)
		u._walk_phase = fposmod(float(actor.age) * 1.45, 1.0)
		u.velocity = Vector2.from_angle(march_angle) * spd
		if u._fire_anim_time >= 0.0:
			u._fire_anim_time += delta
			if u._fire_anim_time > 0.28:
				u._fire_anim_time = -1.0
		if u._muzzle > 0.0:
			u._muzzle = maxf(0.0, u._muzzle - delta)
		if u.tank_finish != null:
			u.tank_finish.tick(u, delta, true)
		if u.casemate_thruster != null:
			u.casemate_thruster.advance_lights(true, delta)
			u.casemate_thruster.tick(u, delta)
		if u.yr_finish != null:
			u.yr_finish.tick(u, delta, fmod(float(actor.age), 2.0) * 0.5)
		if u._ra3_model != null and tick_ra3:
			u._ra3_model.sync_pose()
			u._ra3_model.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		u.queue_redraw()

	if _hover_index >= 0:
		queue_redraw()

func _draw() -> void:
	var s := size
	if s.x <= 4.0 or s.y <= 4.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.047, 0.071, 0.110, 0.80)
	sb.border_color = Color(0.137, 0.216, 0.314, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	draw_style_box(sb, Rect2(Vector2.ZERO, s))

	var ground_y := s.y - 16.0
	draw_line(Vector2(14.0, ground_y), Vector2(s.x - 14.0, ground_y), Color(0.22, 0.36, 0.52, 0.38), 1.0)
	var tick_x := 36.0
	while tick_x < s.x - 24.0:
		draw_line(Vector2(tick_x, ground_y), Vector2(tick_x, ground_y + 4.0), Color(0.28, 0.45, 0.64, 0.35), 1.0)
		tick_x += 64.0

	if _hover_index >= 0 and _hover_index < _actors.size():
		var actor: Dictionary = _actors[_hover_index]
		var title := "%s · %s（点击试射）" % [str(actor.name), str(actor.outfit_label)]
		var font := ThemeDB.fallback_font
		var fsz := 11
		var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var pw := tw + 16.0
		var ph := 20.0
		var cx := clampf(float(actor.x), pw * 0.5 + 8.0, s.x - pw * 0.5 - 76.0)
		var rect := Rect2(cx - pw * 0.5, 4.0, pw, ph)
		var tip_sb := StyleBoxFlat.new()
		tip_sb.bg_color = Color(0.08, 0.13, 0.20, 0.95)
		tip_sb.border_color = Color(0.45, 0.76, 1.0, 0.88)
		tip_sb.set_border_width_all(1)
		tip_sb.set_corner_radius_all(3)
		draw_style_box(tip_sb, rect)
		draw_string(font, Vector2(rect.position.x + 8.0, rect.position.y + 14.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.93, 0.97, 1.0))
