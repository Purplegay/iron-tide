extends Node2D
## RA3 苏联指挥官机密协议的 2D 等距战场视觉呈现层（RA2 地图路径）。
## 状态完全由 Ra3SovietProtocols 驱动（存储在 world.allied_state 与 actor.special），本节点仅负责呈现。
## 全部协议模型均复用 Ra3ProtocolNativeFx 的起义时刻原版 3D 模型（SubViewport MSAA_4X 透明离屏渲染）
## 与原版加性贴地贴花（Target_Soviet_* / EXToxicDecal / FXToxicDecal）及骨骼闪电链（FXLightningMJ01）。

const EVENTS_KEY := "ra3_protocol_events"
const SovietProtocols := preload("res://scripts/rules/ra3_soviet_protocols.gd")
const NativeFx := preload("res://scripts/units/ra3_protocol_native_fx.gd")
const SupportModels := preload("res://scripts/world/ra3_support_models.gd")

var world
var _clock := 0.0
var _had_draw := false
var _glow_item: RID = RID()
var _vp_add_item: RID = RID()
var _vp_pool: Dictionary = {}   # key -> {vp: SubViewport, body: Node3D, model: String, size: int, pos: Vector2, sort_y: float, additive: bool}

const ADDITIVE_MODELS := {
	"SUTOXICCORROSIONSATELLITE": true,
	"FXMAGNETICSATELLITE": true,
	"FXMAGNETICSATELLITECURSOR": true,
	"FXTESLASINGULARITYCORE": true,
	"FXPRODUCTIONKICKBACK": true,
	"FXMAGNETICSATELLITEDISTORT": true,
}

func _ready() -> void:
	add_to_group("ra3_protocol_fx")
	z_index = 4
	_glow_item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_glow_item, get_canvas_item())
	RenderingServer.canvas_item_set_material(_glow_item, preload("res://scripts/render/native_assets.gd").additive(Color.WHITE, 1.15).get_rid())
	_vp_add_item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_vp_add_item, get_canvas_item())
	RenderingServer.canvas_item_set_material(_vp_add_item, Cnc4PowerFx3D.viewport_add_material().get_rid())

func _exit_tree() -> void:
	if _glow_item.is_valid():
		RenderingServer.free_rid(_glow_item)
		_glow_item = RID()
	if _vp_add_item.is_valid():
		RenderingServer.free_rid(_vp_add_item)
		_vp_add_item = RID()
	_clear_vp_pool()

func _clear_vp_pool() -> void:
	for rec: Dictionary in _vp_pool.values():
		var vp: SubViewport = rec.get("vp")
		if is_instance_valid(vp):
			vp.queue_free()
	_vp_pool.clear()

func _process(delta: float) -> void:
	if not is_instance_valid(world):
		queue_free()
		return
	if Ra3World3DStage.is_active_for(world):
		if not _vp_pool.is_empty():
			_clear_vp_pool()
		if _had_draw:
			_had_draw = false
			queue_redraw()
		return
	_clock += delta
	var active := _has_visible_content()
	if active:
		if DisplayServer.get_name() != "headless":
			_sync_2d_3d_views()
		queue_redraw()
	elif _had_draw:
		_clear_vp_pool()
		queue_redraw()
	_had_draw = active

func _has_visible_content() -> bool:
	if world.allied_state.has("ra3_torpedoes"): return true
	if not (world.allied_state.get(EVENTS_KEY, []) as Array).is_empty():
		return true
	for a in world.units:
		if is_instance_valid(a) and not a._dead and (a.special.has("bomb_target") or a.special.has("r3p_bounty") or a.special.has("r3p_irradiated")):
			return true
	for b in world.buildings:
		if is_instance_valid(b) and not b._dead and (b.special.has("r3p_bounty") or b.special.has("r3p_irradiated")):
			return true
	return false

func _ensure_vp(alive: Dictionary, key: String, model_id: String, size_px: int, tint: Color, cam_size := -1.0) -> Dictionary:
	alive[key] = true
	if _vp_pool.has(key):
		var cur: Dictionary = _vp_pool[key]
		if str(cur.get("model", "")) == model_id and is_instance_valid(cur.get("vp")):
			return cur
		var old_vp: SubViewport = cur.get("vp")
		if is_instance_valid(old_vp):
			old_vp.queue_free()
		_vp_pool.erase(key)
	var is_additive: bool = ADDITIVE_MODELS.has(model_id)
	var vp := SubViewport.new()
	vp.size = Vector2i(size_px, size_px)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if is_additive else Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var body := Node3D.new()
	vp.add_child(body)
	if not NativeFx.mount_model(body, model_id, 1.0, null, tint):
		vp.queue_free()
		return {}
	var camera := Camera3D.new()
	vp.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = cam_size if cam_size > 0.0 else (float(size_px) / 1.5)
	camera.position = Vector3(0.0, 140.0, 242.487)
	camera.look_at(Vector3.ZERO)
	var lights := Node3D.new()
	vp.add_child(lights)
	preload("res://scripts/units/ra3_lighting.gd").install(lights)
	var rec := {"vp": vp, "body": body, "model": model_id, "size": size_px, "pos": Vector2.ZERO, "sort_y": 0.0, "scale": 1.0, "additive": is_additive}
	_vp_pool[key] = rec
	return rec

func _sync_2d_3d_views() -> void:
	var alive: Dictionary = {}
	var events: Array = world.allied_state.get(EVENTS_KEY, [])
	for idx in events.size():
		var ev: Dictionary = events[idx]
		if not SovietProtocols.event_visible_to_ally(world, ev):
			continue
		var kind := str(ev.get("kind", ""))
		var uid := str(ev.get("uid", idx))
		var side := str(ev.get("side", "ally"))
		var tint := NativeFx._side_tint(world, side)
		var pt: Vector2 = ev.get("pos", Vector2.ZERO)
		match kind:
			"orbital_strike":
				var age := float(ev.age)
				var delay := float(ev.get("delay", 3.0))
				if age < delay:
					var f := _ensure_vp(alive, "f_" + uid, "GPFLAREGEO", 64, tint, 24.0)
					if not f.is_empty():
						f.body.rotation = Vector3(0.0, Iso.eff_angle(), 0.0)
						f.pos = pt
						f.sort_y = pt.y
						f.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				for bi in (ev.get("falling_bodies", []) as Array).size():
					var fb: Dictionary = ev.falling_bodies[bi]
					if bool(fb.get("hit", false)): continue
					var t0 := float(fb.get("start_age", 0.0))
					var t1 := float(fb.get("impact_age", 1.0))
					if age < t0 or age > t1 + 0.05: continue
					var bkind := str(fb.get("kind", ""))
					if bkind == "meteor": continue
					var mid := "SUSATELITEA"
					var vpx := 160
					if bkind == "sat2":
						mid = "SUSATELITEB"; vpx = 200
					elif bkind == "sat3":
						mid = "SUSATELITEC"; vpx = 280
					elif bkind == "stored_unit":
						var su := str(fb.get("unit_id", ""))
						mid = su if not NativeFx._resolve_model_folder(su).is_empty() else "SUSATELITEA"
						vpx = 144
					var pinfo := NativeFx.orbital_body_pose(fb, age)
					var rec := _ensure_vp(alive, "o_%s_%d" % [uid, bi], mid, vpx, tint)
					if not rec.is_empty():
						var rseed := float(fb.get("rot_seed", float(bi) * 1.7))
						var el := float(pinfo.elapsed)
						var yaw := Iso.eff_angle() - (pinfo.dir as Vector2).angle()
						if bkind == "stored_unit":
							rec.body.rotation = Vector3(el * 3.2 + rseed, yaw + el * 1.8, el * 2.6 + rseed * 0.5)
						else:
							rec.body.rotation = Vector3(el * 2.4 + rseed, yaw, -0.58 + sin(el * 1.9 + rseed) * 0.25)
						rec.pos = (pinfo.pos as Vector2) + Iso.lift_world_offset(float(pinfo.height) * 1.5)
						rec.sort_y = (pinfo.pos as Vector2).y + 2000.0
						rec.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			"desolator_strike":
				var age := float(ev.age)
				var delay := float(ev.get("delay", 5.0))
				if age < delay:
					var f := _ensure_vp(alive, "df_" + uid, "GPFLAREGEO", 64, tint, 24.0)
					if not f.is_empty():
						f.body.rotation = Vector3(0.0, Iso.eff_angle(), 0.0)
						f.pos = pt
						f.sort_y = pt.y
						f.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				var t_rel := age - delay
				if t_rel >= -2.1 and t_rel <= 2.3:
					var offsets: Array = ev.get("offsets", [Vector2.ZERO])
					var dir: Vector2 = ev.get("dir", Vector2(0.866, 0.5))
					for oi in offsets.size():
						var tgt: Vector2 = pt + (offsets[oi] as Vector2)
						var stagger := 0.22 * float(oi) if offsets.size() == 2 else 0.0
						var local_t := t_rel - stagger
						if local_t < -2.0 or local_t > 2.2: continue
						var roll_deg := 50.0 if (oi % 2 == 0) else -50.0
						var bpose := NativeFx.bomber_pose(tgt, local_t, dir, roll_deg)
						var brec := _ensure_vp(alive, "db_%s_%d" % [uid, oi], "SUSUPPORTBOMBER", 208, tint)
						if not brec.is_empty():
							brec.body.rotation = Vector3(float(bpose.roll), Iso.eff_angle() - (bpose.dir as Vector2).angle(), float(bpose.pitch))
							SupportModels.animate(brec.body, maxf(0.0, local_t + 2.0), 1.0)
							brec.pos = (bpose.pos as Vector2) + Iso.lift_world_offset(float(bpose.height) * 1.5)
							brec.sort_y = (bpose.pos as Vector2).y + 2500.0
							brec.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
						if local_t >= -0.45 and local_t <= 0.02:
							var dpose := NativeFx.desolator_bomb_pose(tgt, local_t, dir)
							var drec := _ensure_vp(alive, "dm_%s_%d" % [uid, oi], "SUSUPPORTBOMBERBOMB", 96, tint)
							if not drec.is_empty():
								drec.body.rotation = Vector3(0.0, Iso.eff_angle() - (dpose.dir as Vector2).angle(), float(dpose.pitch))
								drec.pos = (dpose.pos as Vector2) + Iso.lift_world_offset(float(dpose.height) * 1.5)
								drec.sort_y = (dpose.pos as Vector2).y + 2200.0
								drec.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			"toxic_hit":
				var age := float(ev.age)
				var dur := float(ev.get("duration", 0.9))
				if age <= dur:
					var trec := _ensure_vp(alive, "tx_" + uid, "SUTOXICCORROSIONSATELLITE", 240, tint, 260.0)
					if not trec.is_empty():
						trec.body.rotation = Vector3(0.0, Iso.eff_angle(), 0.0)
						NativeFx.sample_model_anim(trec.body, "SUTOXICCORROSIONSATELLITE", age, false)
						trec.pos = pt + Iso.lift_world_offset(90.0)
						trec.sort_y = pt.y + 800.0
						trec.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			"magnetic_satellite":
				var age := float(ev.age)
				var delay := float(ev.get("delay", 2.0))
				var dur := float(ev.get("duration", 8.0))
				if age < delay:
					var f := _ensure_vp(alive, "mf_" + uid, "GPFLAREGEO", 64, tint, 24.0)
					if not f.is_empty():
						f.body.rotation = Vector3(0.0, Iso.eff_angle(), 0.0)
						f.pos = pt
						f.sort_y = pt.y
						f.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				elif age <= delay + dur:
					var rank := int(ev.get("rank", 1))
					var r_sc := 1.0 if rank == 1 else (1.33 if rank == 2 else 1.67)
					var active_t := age - delay
					var crec := _ensure_vp(alive, "mc_" + uid, "FXMAGNETICSATELLITECURSOR", 144, tint, 96.0)
					if not crec.is_empty():
						crec.body.rotation = Vector3(0.0, Iso.eff_angle(), 0.0)
						NativeFx.sample_model_anim(crec.body, "FXMAGNETICSATELLITECURSOR", active_t, true)
						crec.pos = pt
						crec.scale = r_sc
						crec.sort_y = pt.y + 10.0
						crec.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
					for ri in 4:
						var phase := fposmod(active_t * 0.6 + float(ri) * 0.25, 1.0)
						var h_px := (phase * 95.0 + phase * phase * 185.0) * 1.5
						var rrec := _ensure_vp(alive, "mr_%s_%d" % [uid, ri], "FXMAGNETICSATELLITE", 128, tint, 88.0)
						if not rrec.is_empty():
							rrec.body.rotation = Vector3(0.0, active_t * (1.8 if ri % 2 == 0 else -1.5) + float(ri) * 1.4, 0.0)
							rrec.pos = pt + Iso.lift_world_offset(h_px)
							rrec.scale = r_sc * lerpf(1.45, 0.85, phase)
							rrec.sort_y = pt.y + 500.0 + h_px
							rrec.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			"magnetic_singularity":
				if ev.get("vacuum", false): continue
				var age := float(ev.age)
				var delay := float(ev.get("delay", 5.0))
				var dur := float(ev.get("duration", 10.0))
				if age < delay:
					var f := _ensure_vp(alive, "sf_" + uid, "GPFLAREGEO", 64, tint, 24.0)
					if not f.is_empty():
						f.body.rotation = Vector3(0.0, Iso.eff_angle(), 0.0)
						f.pos = pt
						f.sort_y = pt.y
						f.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				elif age <= delay + dur:
					var active_t := age - delay
					var fade := clampf((dur - active_t) * 2.0, 0.0, 1.0) * clampf(active_t * 3.0, 0.0, 1.0)
					var srec := _ensure_vp(alive, "sc_" + uid, "FXTESLASINGULARITYCORE", 160, tint, 92.0)
					if not srec.is_empty():
						srec.body.rotation = Vector3(_clock * 1.3, _clock * 2.1, _clock * 0.9)
						srec.pos = pt + Iso.lift_world_offset(26.0)
						srec.scale = (0.95 + 0.14 * sin(_clock * 9.0)) * maxf(0.2, fade)
						srec.sort_y = pt.y + 400.0
						srec.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	# 现金悬赏：目标头顶原版 3D FXPRODUCTIONKICKBACK 循环标志
	for actor in world.units + world.buildings:
		if not world.actor_alive(actor) or not world.actor_visible_to("ally", actor): continue
		if not actor.special.has("r3p_bounty"): continue
		var aid: int = actor.get_instance_id()
		var krec := _ensure_vp(alive, "kb_%d" % aid, "FXPRODUCTIONKICKBACK", 96, Color(1.0, 0.88, 0.3), 68.0)
		if not krec.is_empty():
			krec.body.rotation = Vector3(0.0, Iso.eff_angle() + _clock * 1.6, 0.0)
			NativeFx.sample_model_anim(krec.body, "FXPRODUCTIONKICKBACK", _clock, true)
			krec.pos = actor.global_position + Iso.lift_world_offset(22.0 if actor is Unit else 38.0)
			krec.sort_y = actor.global_position.y + 300.0
			krec.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for key in _vp_pool.keys():
		if not alive.has(key):
			var old_vp: SubViewport = _vp_pool[key].get("vp")
			if is_instance_valid(old_vp):
				old_vp.queue_free()
			_vp_pool.erase(key)

func _draw() -> void:
	if _glow_item.is_valid():
		RenderingServer.canvas_item_clear(_glow_item)
	if _vp_add_item.is_valid():
		RenderingServer.canvas_item_clear(_vp_add_item)
	if not is_instance_valid(world) or Ra3World3DStage.is_active_for(world): return
	for shot in world.allied_state.get("ra3_torpedoes", []):
		for n in 4:
			var wake: Vector2 = shot.pos - shot.dir * (n * 9.0)
			if not world.position_visible_to("ally", wake): continue
			var tint := Color(0.65, 0.96, 1.0, 0.95 - 0.2 * n)
			Iso.outline(self, Iso.ground_circle(wake, 6.0 - n, 12), tint, 1.8)
	var events: Array = world.allied_state.get(EVENTS_KEY, [])
	for ev in events:
		if not SovietProtocols.event_visible_to_ally(world, ev): continue
		var kind := str(ev.get("kind", ""))
		match kind:
			"bounty_pulse":
				_draw_bounty_pulse(ev)
			"toxic_hit":
				_draw_toxic_hit(ev)
			"radiation_field":
				_draw_radiation_field(ev)
			"desolator_strike":
				_draw_desolator_strike(ev)
			"orbital_strike":
				_draw_orbital_strike(ev)
			"orbital_blast":
				_draw_orbital_blast(ev)
			"magnetic_satellite":
				_draw_magnetic_satellite(ev)
			"magnetic_singularity":
				_draw_magnetic_singularity(ev)
	# 娜塔莎瞄准激光 + 被毒素腐蚀目标原版毒液贴地光环
	for actor in world.units + world.buildings:
		if not world.actor_alive(actor) or not world.actor_visible_to("ally", actor): continue
		var sp: Dictionary = actor.special
		if sp.has("bomb_target") and world.actor_alive(sp.bomb_target) and world.actor_visible_to("ally", sp.bomb_target):
			var aim: Vector2 = sp.bomb_target.global_position
			draw_line(actor.global_position, aim, Color(1, 0.18, 0.1, 0.84), 1.6, true)
			Iso.outline(self, Iso.ground_circle(aim, 10.0 + float(sp.bomb_delay) * 7.0, 32), Color(1, 0.4, 0.15), 2.0)
		if sp.has("r3p_irradiated"):
			var dtex := NativeFx.decal_texture("FXToxicDecal")
			var r := maxf(24.0, float(actor.radius) * 1.45)
			var pulse := 0.65 + 0.30 * sin(_clock * 6.5)
			if dtex != null and _glow_item.is_valid():
				NativeFx.draw_2d_ground_decal(_glow_item, actor.global_position, r, dtex, Color(0.42, 1.0, 0.22, 0.65 * pulse), _clock * 0.4)
	# 按排序绘制所有 2D 等距模式下的原版 3D SubViewport 协议模型（实体模型走常规混合，纯发光特效走纯加色合成）
	if not _vp_pool.is_empty():
		var sorted: Array = _vp_pool.values()
		sorted.sort_custom(func(a, b): return float(a.sort_y) < float(b.sort_y))
		Iso.begin(self)
		if _vp_add_item.is_valid():
			RenderingServer.canvas_item_add_set_transform(_vp_add_item, Transform2D(Iso.eff_angle(), Iso.up(), 0.0, Vector2.ZERO))
		for rec: Dictionary in sorted:
			var vp: SubViewport = rec.get("vp")
			if not is_instance_valid(vp): continue
			var sz := float(rec.size) * float(rec.get("scale", 1.0))
			var p := Iso.dir(rec.pos as Vector2)
			var dst := Rect2(p - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz)
			if bool(rec.get("additive", false)) and _vp_add_item.is_valid():
				RenderingServer.canvas_item_add_texture_rect(_vp_add_item, dst, vp.get_texture().get_rid(), false, Color.WHITE)
			else:
				draw_texture_rect(vp.get_texture(), dst, false)
		if _vp_add_item.is_valid():
			RenderingServer.canvas_item_add_set_transform(_vp_add_item, Transform2D.IDENTITY)
		draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_bounty_pulse(ev: Dictionary) -> void:
	var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
	var dtex := NativeFx.slot_decal("kickbacks")
	if dtex != null and _glow_item.is_valid():
		NativeFx.draw_2d_ground_decal(_glow_item, ev.pos, float(ev.radius) * (0.35 + 0.72 * t), dtex, Color(1.0, 0.92, 0.42, (1.0 - t) * 0.9), t * 0.6)

func _draw_toxic_hit(ev: Dictionary) -> void:
	var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
	var dtex := NativeFx.slot_decal("irradiate")
	if dtex != null and _glow_item.is_valid():
		NativeFx.draw_2d_ground_decal(_glow_item, ev.pos, float(ev.radius) * (0.45 + 0.75 * t), dtex, Color(0.55, 1.0, 0.30, (1.0 - t) * 0.95), t * 0.8)

func _draw_radiation_field(ev: Dictionary) -> void:
	var pos: Vector2 = ev.pos
	var r := float(ev.radius)
	var age := float(ev.age)
	var dur := maxf(0.1, float(ev.duration))
	var fade := clampf(age / 0.55, 0.0, 1.0) * clampf((dur - age) / 2.5, 0.0, 1.0)
	var subtype := str(ev.get("subtype", "bomb"))
	var pulse := 0.85 + 0.15 * sin(_clock * 3.5 + pos.x * 0.02)
	var dtex := NativeFx.decal_texture("FXToxicDecal" if subtype == "trail" else "EXToxicDecal")
	if dtex != null and _glow_item.is_valid():
		var tint := Color(0.32, 1.0, 0.18, (0.72 if subtype == "trail" else 0.84) * fade * pulse)
		NativeFx.draw_2d_ground_decal(_glow_item, pos, r, dtex, tint, pos.x * 0.013)

func _draw_desolator_strike(ev: Dictionary) -> void:
	var pos: Vector2 = ev.pos
	var r := float(ev.radius)
	var age := float(ev.age)
	var delay := maxf(0.1, float(ev.delay))
	if age < delay and _glow_item.is_valid():
		var dtex := NativeFx.slot_decal("desolator")
		var pulse := 0.7 + 0.25 * sin(_clock * TAU)
		if dtex != null:
			NativeFx.draw_2d_ground_decal(_glow_item, pos, r, dtex, Color(0.75, 1.0, 0.45, pulse), 0.0)
	# 轰炸机翼尖原版 FXMissileStreak 航迹（Box01..04 SUBomberConTrail）
	var t_rel := age - delay
	var streak := NativeFx.fx_tex("FXMissileStreak")
	if streak != null and _glow_item.is_valid() and t_rel >= -2.0 and t_rel <= 2.2:
		var dir: Vector2 = ev.get("dir", Vector2(0.866, 0.5))
		var offsets: Array = ev.get("offsets", [Vector2.ZERO])
		for oi in offsets.size():
			var tgt: Vector2 = pos + (offsets[oi] as Vector2)
			var local_t := t_rel - (0.22 * float(oi) if offsets.size() == 2 else 0.0)
			if local_t < -1.95 or local_t > 2.15: continue
			var p_now := NativeFx.bomber_pose(tgt, local_t, dir, 50.0 if oi % 2 == 0 else -50.0)
			var p_prev := NativeFx.bomber_pose(tgt, local_t - 0.35, dir, 0.0)
			var a: Vector2 = (p_now.pos as Vector2) + Iso.lift_world_offset(float(p_now.height) * 1.5)
			var b: Vector2 = (p_prev.pos as Vector2) + Iso.lift_world_offset(float(p_prev.height) * 1.5)
			var perp: Vector2 = (p_now.dir as Vector2).orthogonal()
			for wing in [-24.0, 24.0]:
				var pa: Vector2 = a + perp * wing
				var pb: Vector2 = b + perp * wing
				var span: Vector2 = pb - pa
				if span.length_squared() < 2.0: continue
				var nrm: Vector2 = span.normalized().orthogonal() * 3.0
				RenderingServer.canvas_item_add_polygon(_glow_item, PackedVector2Array([pa - nrm, pa + nrm, pb + nrm, pb - nrm]), PackedColorArray([Color(0.85, 0.92, 0.85, 0.52), Color(0.85, 0.92, 0.85, 0.52), Color(0.85, 0.92, 0.85, 0.0), Color(0.85, 0.92, 0.85, 0.0)]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), streak.get_rid())

func _draw_orbital_strike(ev: Dictionary) -> void:
	var pos: Vector2 = ev.pos
	var r := float(ev.radius)
	var age := float(ev.age)
	var delay := maxf(0.1, float(ev.delay))
	if age < delay and _glow_item.is_valid():
		var dtex := NativeFx.slot_decal("orbital")
		var pulse := 0.72 + 0.25 * sin(_clock * TAU)
		if dtex != null:
			NativeFx.draw_2d_ground_decal(_glow_item, pos, r, dtex, Color(1.0, 0.82, 0.58, pulse), 0.0)
	# 为正在下坠的流星/卫星绘制原版 FXMissileStreak 灼热尾迹
	var streak := NativeFx.fx_tex("FXMissileStreak")
	if streak != null and _glow_item.is_valid():
		for fb: Dictionary in ev.get("falling_bodies", []):
			if bool(fb.get("hit", false)): continue
			var t0 := float(fb.get("start_age", 0.0))
			var t1 := float(fb.get("impact_age", 1.0))
			if age < t0 or age > t1: continue
			var p_now := NativeFx.orbital_body_pose(fb, age)
			var p_prev := NativeFx.orbital_body_pose(fb, maxf(t0, age - 0.16))
			var pa: Vector2 = (p_now.pos as Vector2) + Iso.lift_world_offset(float(p_now.height) * 1.5)
			var pb: Vector2 = (p_prev.pos as Vector2) + Iso.lift_world_offset(float(p_prev.height) * 1.5)
			var span: Vector2 = pb - pa
			if span.length_squared() < 2.0: continue
			var w: float = 12.0 if str(fb.get("kind", "")) == "sat3" else (6.5 if bool(fb.get("major", false)) else 4.0)
			var nrm: Vector2 = span.normalized().orthogonal() * w
			var c_head := Color(1.0, 0.85, 0.45, 0.85)
			var c_tail := Color(1.0, 0.42, 0.12, 0.0)
			RenderingServer.canvas_item_add_polygon(_glow_item, PackedVector2Array([pa - nrm, pa + nrm, pb + nrm, pb - nrm]), PackedColorArray([c_head, c_head, c_tail, c_tail]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), streak.get_rid())

func _draw_orbital_blast(ev: Dictionary) -> void:
	# 主爆炸由原版 FX_OrbitalDebrisLvl1/3 9 层粒子 + SUSatelite*_COL 3D 残骸驱动；此处补原版 FXRing01 地面冲击波环
	var t := clampf(float(ev.age) / maxf(0.1, float(ev.duration)), 0.0, 1.0)
	var ring := NativeFx.fx_tex("FXRing01")
	if ring != null and _glow_item.is_valid():
		var r := float(ev.radius) * (0.22 + 0.92 * t)
		var a := (1.0 - t) * (0.85 if bool(ev.get("major", true)) else 0.55)
		NativeFx.draw_2d_ground_decal(_glow_item, ev.pos, r, ring, Color(1.0, 0.72, 0.35, a), 0.0)

func _draw_magnetic_satellite(ev: Dictionary) -> void:
	var pos: Vector2 = ev.pos
	var age := float(ev.age)
	var delay := float(ev.get("delay", 2.0))
	var r := float(ev.get("pull_radius", 45.0))
	if age < delay and _glow_item.is_valid():
		var dtex := NativeFx.slot_decal("magsat")
		if dtex != null:
			NativeFx.draw_2d_ground_decal(_glow_item, pos, maxf(r, 60.0), dtex, Color(0.65, 0.95, 1.0, 0.72 + 0.22 * sin(_clock * TAU)), 0.0)

func _draw_magnetic_singularity(ev: Dictionary) -> void:
	if ev.get("vacuum", false):
		preload("res://scripts/units/ra3_vacuum_seed.gd").draw_iso(self, ev)
		vacuum_art_layers(get_canvas_item(), _glow_item if _glow_item.is_valid() else get_canvas_item(), ev.pos, ev.radius, ev)
		return
	var pos: Vector2 = ev.pos
	var age := float(ev.age)
	var delay := float(ev.get("delay", 5.0))
	var dur := maxf(0.1, float(ev.get("duration", 10.0)))
	var r := float(ev.get("radius", 300.0))
	if age < delay:
		if _glow_item.is_valid():
			var dtex := NativeFx.slot_decal("singularity")
			if dtex != null:
				NativeFx.draw_2d_ground_decal(_glow_item, pos, r, dtex, Color(0.75, 0.85, 1.0, 0.72 + 0.24 * sin(_clock * TAU)), 0.0)
		return
	if not _glow_item.is_valid(): return
	var active_t := clampf((age - delay) / dur, 0.0, 1.0)
	var fade := clampf((1.0 - active_t) * 6.0, 0.0, 1.0)
	var ring := NativeFx.fx_tex("FXRing01")
	if ring != null:
		NativeFx.draw_2d_ground_decal(_glow_item, pos, r * (0.95 - 0.55 * fposmod(_clock * 0.7, 1.0)), ring, Color(0.55, 0.78, 1.0, 0.55 * fade), 0.0)
	# 原版 SovietTeslaSingularity（FXTESLASINGULARITY_SKN _A/_B/_C 骨骼驱动 FXLightningMJ01 闪电触手链）
	var arm_targets: Array = ev.get("arm_targets", [])
	var arm_count := maxi(6, arm_targets.size())
	var clips := ["A", "B", "C"]
	var core_pos: Vector2 = pos + Iso.lift_world_offset(26.0)
	for ai in arm_count:
		var yaw: float
		var stretch: float
		if ai < arm_targets.size():
			var to_t: Vector2 = (arm_targets[ai] as Vector2) - pos
			yaw = to_t.angle()
			stretch = clampf(to_t.length() / 220.0, 0.35, 1.15)
		else:
			yaw = _clock * 0.45 + float(ai) * TAU / float(arm_count)
			stretch = 0.72
		var bones := NativeFx.sample_singularity_arm_points(clips[ai % 3], active_t, stretch)
		var pts := PackedVector2Array([core_pos])
		if bones.is_empty():
			pts.append(pos + Vector2.from_angle(yaw) * (r * 0.65 * stretch))
		else:
			for bp: Vector3 in bones:
				var planar := Vector2(bp.x, bp.z).rotated(yaw) * 1.5
				pts.append(pos + planar + Iso.lift_world_offset(maxf(4.0, (bp.y + 18.0) * 1.5)))
		NativeFx.draw_lightning_chain(_glow_item, pts, 14.0, Color(0.72, 0.86, 1.0, 0.92 * fade), -_clock * 2.4 + float(ai) * 0.31)

const VACUUM_TARGET = preload("res://assets/ra3/t1_soviet/support/Target_Soviet_VacuumImploder.png")
const VACUUM_RAYS = preload("res://assets/ra3/t1_soviet/support/FXLightRays01.png")
const VACUUM_DUST = preload("res://assets/ra3/t1_soviet/support/FXFire04.png")
const VACUUM_SPARK = preload("res://assets/ra3/t1_soviet/support/FXStreak.png")

const VACUUM_FLASH = preload("res://assets/ra3/t1_soviet/support/FXFireGrid.png")
const VACUUM_LIGHT = preload("res://assets/ra3/t1_soviet/support/FXLenzFlare01.png")
const VACUUM_RING = preload("res://assets/ra3/t1_soviet/support/FXRing01.png")

static func _atlas_item(item: RID, texture: Texture2D, cols: int, phase: float, size: float, alpha: float) -> void:
	var frame := clampi(int(phase * cols * cols), 0, cols * cols - 1)
	var cell := texture.get_size() / float(cols)
	var uv := Rect2(Vector2(frame % cols, floori(float(frame) / float(cols))) * cell, cell)
	RenderingServer.canvas_item_add_texture_rect_region(item, Rect2(-Vector2.ONE * size * 0.5, Vector2.ONE * size), texture.get_rid(), uv, Color(1, 1, 1, alpha))

const MIST = preload("res://assets/ra3/t1_soviet/support/FXWaterFall.png")
const SMOKE = preload("res://assets/ra3/t1_soviet/support/FXFactorySmoke01.png")

static func _water_burst_layers(alpha_item: RID, glow_item: RID, center: Vector2, radius: float, frame: float, fade: float) -> void:
	for i in 5:
		var age := fposmod(frame - i * 21.0, 105.0)
		if frame < i * 21.0: continue
		var r: float = radius * (8.0 + 1.75 * i + age * (50.0 + 2.5 * i) / 30.0) / 200.0
		RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(0.0, Vector2(1.0, 0.62), 0.0, center))
		RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-Vector2.ONE * r, Vector2.ONE * r * 2.0), VACUUM_RING.get_rid(), false, Color(0.62, 0.9, 1.0, 0.6 * (1.0 - age / 105.0) * fade))
	RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D.IDENTITY)
	for i in 44:
		var smoke := i >= 32
		var life := float(20 + i % 12 * 5) if smoke else 100.0
		var born := 10.0 + (i % 5) if smoke else floorf((frame - i * 3.0) / 100.0) * 100.0 + i * 3.0
		var phase := (frame - born) / life
		if born < 0 or born >= 200 or phase < 0 or phase >= 1: continue
		var dir := Vector2.from_angle(i * 2.4)
		var offset := dir * Vector2(1, 0.55) * (0.12 + 0.48 * phase) - Vector2(0, phase * (0.6 if smoke else 0.25))
		var extent := radius * (0.05 + 0.26 * phase if smoke else 0.15 + 0.05 * (i % 4) / 3.0)
		RenderingServer.canvas_item_add_set_transform(alpha_item, Transform2D(dir.angle() + phase, Vector2.ONE, 0.0, center + offset * radius))
		RenderingServer.canvas_item_add_texture_rect(alpha_item, Rect2(-Vector2.ONE * extent, Vector2.ONE * 2.0 * extent), (SMOKE if smoke else MIST).get_rid(), false, Color(0.8, 0.93, 1.0, sin(phase * PI) * 0.46 * fade))
	RenderingServer.canvas_item_add_set_transform(alpha_item, Transform2D.IDENTITY)

static func vacuum_art_layers(alpha_item: RID, glow_item: RID, center: Vector2, radius: float, ev: Dictionary) -> void:
	var t := float(ev.age) - float(ev.get("delay", 3.0))
	if t < 0:
		RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), VACUUM_TARGET.get_rid(), false, Color(1, 1, 1, 0.7 + 0.25 * cos(t * 10.0)))
		return
	var frame := t * 30.0
	var fade := clampf((float(ev.get("duration", 8.0)) - t) * 2.0, 0.0, 1.0)
	if ev.get("over_water", false):
		_water_burst_layers(alpha_item, glow_item, center, radius, frame, fade)
	if frame >= 10.0 and frame < 130.0:
		RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(t * 0.7, Vector2.ONE, 0.0, center))
		var extent := Vector2.ONE * radius * 0.68
		RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-extent, extent * 2.0), VACUUM_RAYS.get_rid(), false, Color(1, 0.85, 0.65, minf(1.0, (130.0 - frame) / 20.0)))
	for i in 48:
		var dust := i < 24
		var life := 30.0 if dust else 10.0 + float(i % 11)
		var age := frame - (20.0 if dust else 30.0)
		var born := floorf(age / life - fposmod(i * 0.618, 1.0)) * life + life * fposmod(i * 0.618, 1.0)
		if born < 0 or born >= (100.0 if dust else 150.0): continue
		var phase := (age - born) / life
		var angle := i * 2.4 + phase * 0.45
		var distance := maxf(0.0, 200.0 - born - (1.0 + i % 5) * life * phase)
		var xf := Transform2D(angle, Vector2.ONE, 0.0, center + Vector2.from_angle(angle) * radius * distance / 200.0)
		if dust:
			RenderingServer.canvas_item_add_set_transform(alpha_item, xf)
			_atlas_item(alpha_item, VACUUM_DUST, 6, phase, (30.0 + i % 11) * radius / 200.0, minf(1.0, 2.0 * (1.0 - phase)))
		else:
			RenderingServer.canvas_item_add_set_transform(glow_item, xf)
			var size := Vector2(0.19, 0.012) * radius
			RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-size * 0.5, size), VACUUM_SPARK.get_rid(), false, Color(1, 0.78, 0.55, sin(phase * PI)))
	var flash := frame - 150.0
	if flash >= 0.0 and flash < 80.0:
		for i in 20:
			var phase := (flash - i) / (30.0 + i % 11 * 3.0)
			if phase < 0.0 or phase >= 1.0: continue
			var angle := i * 2.4
			RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(angle, Vector2.ONE, 0.0, center + Vector2.from_angle(angle) * radius * (10.0 + i * 6.0) / 200.0))
			_atlas_item(glow_item, VACUUM_FLASH, 4, phase, radius * (20.0 + i % 11) / 200.0, 1.0 - phase)
		RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(0.0, Vector2.ONE, 0.0, center))
		var ring := Vector2.ONE * radius * minf(1.0, flash / 30.0)
		RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-ring, ring * 2.0), VACUUM_RING.get_rid(), false, Color(1, 0.78, 0.5, exp(-flash / 15.0)))
	RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D(0.0, Vector2.ONE, 0.0, center))
	var glow := Vector2.ONE * radius * (0.22 + 0.45 * exp(-absf(flash) / 7.0))
	RenderingServer.canvas_item_add_texture_rect(glow_item, Rect2(-glow, glow * 2.0), VACUUM_LIGHT.get_rid(), false, Color(1, 0.84, 0.65, fade))
	RenderingServer.canvas_item_add_set_transform(glow_item, Transform2D.IDENTITY)
	RenderingServer.canvas_item_add_set_transform(alpha_item, Transform2D.IDENTITY)

static func vacuum_art(canvas: CanvasItem, center: Vector2, radius: float, ev: Dictionary) -> void:
	vacuum_art_layers(canvas.get_canvas_item(), canvas.get_canvas_item(), center, radius, ev)
