extends "res://scripts/render/native_unit_model.gd"

var _shore_domain := -1
var _shore_clip := ""
var _shore_frame := 0.0
var _shore_reverse := false
var _actor_uid := ""
var _reaper_frame := 0.0
var _frog_pitch := deg_to_rad(15.0)
var _mode_light: OmniLight3D
var _ra3_mode_fx: Array[Dictionary] = []
static var _ra3_mode_quad_mesh: QuadMesh = null
static var _ra3_mode_tex_cache: Dictionary = {}

static func _ra3_mode_texture(path: String) -> Texture2D:
	if _ra3_mode_tex_cache.has(path):
		return _ra3_mode_tex_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	# Retail additive maps have black RGB backgrounds. The transparent unit
	# viewport also composites alpha, so key the dark border once per map.
	if tex != null and DisplayServer.get_name() != "headless":
		var img := tex.get_image()
		if img != null and (not img.is_compressed() or img.decompress() == OK):
			img.convert(Image.FORMAT_RGBA8)
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					c.a *= smoothstep(0.035, 0.22, maxf(c.r, maxf(c.g, c.b)))
					img.set_pixel(x, y, c)
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_ra3_mode_tex_cache[path] = tex
	return tex

func _add_ra3_mode_glow(bone_key: String, tex_path: String, color: Color, base_size: float, phase_offset := 0.0, fallback_pos := Vector3(0.0, 14.0, 0.0)) -> void:
	if _ra3_mode_quad_mesh == null:
		_ra3_mode_quad_mesh = QuadMesh.new()
		_ra3_mode_quad_mesh.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_color = color
	var t := _ra3_mode_texture(tex_path)
	if t != null:
		mat.albedo_texture = t
	var mi := MeshInstance3D.new()
	mi.mesh = _ra3_mode_quad_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	hull.add_child(mi)
	var bidx: int = int(bone_indices.get(bone_key.to_upper(), -1))
	_ra3_mode_fx.append({
		"node": mi,
		"bone": bidx,
		"size": base_size,
		"phase": phase_offset,
		"fallback": fallback_pos,
	})

# SovietDreadnoughtBurn_Fire and Soviet_KirovVentHydro use different emission volumes.
func _add_mode_plume(bone: String, vent: bool, seed_value: float) -> void:
	var pivot := int(bone_indices.get(bone, -1))
	if pivot < 0: return
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in (40 if vent else 18):
		for uv in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			vertices.append(Vector3(uv.x - 0.5, 0.5 - uv.y, 0.0))
			uvs.append(uv)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-65,-24,-24),Vector3(90,80,48))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ra3_mode_plume.gdshader")
	mat.set_shader_parameter("sprite", preload("res://assets/ra3/soviet/tank_fx/FXLenzFlare01.png") if vent else preload("res://assets/ra3/soviet/tank_fx/FXFireScroll3.png"))
	mat.set_shader_parameter("distortion", preload("res://assets/ra3/soviet/tank_fx/FXDisotrtionFractal01.png"))
	mat.set_shader_parameter("vent", vent)
	mat.set_shader_parameter("seed", seed_value)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	hull.add_child(node)
	_ra3_mode_fx.append({"node":node, "bone":pivot, "plume":mat, "start":0.0})

func _attach_ra3_mode_3d_fx() -> void:
	_ra3_mode_fx.clear()
	const LEECH_TEX := "res://assets/ra3/soviet/tank_fx/FXJapanLaserMuzzle.png"
	const TESLA_TEX := "res://assets/ra3/soviet/tank_fx/FXLightningHitMJ01.png"
	const FLARE_TEX := "res://assets/ra3/soviet/tank_fx/FXLenzFlare01.png"
	match actor.unit_id:
		"R3S_HAMMER":
			# SovietAntiVehicleVehicleTech1.xml ModuleTag_Beam_FX (WEAPONSTATE_ONE -> Sov_Leech_Glow on FX_BEAM)
			_add_ra3_mode_glow("FX_BEAM", FLARE_TEX, Color(0.22, 1.0, 0.36, 0.86), 19.0, 0.0, Vector3(14.0, 14.0, -7.0))
			_add_ra3_mode_glow("FX_BEAM", LEECH_TEX, Color(0.32, 1.0, 0.44, 0.96), 13.0, 1.2, Vector3(14.0, 14.0, -7.0))
			_add_ra3_mode_glow("FX_BEAM", FLARE_TEX, Color(0.82, 1.0, 0.86, 1.0), 8.0, 2.4, Vector3(14.0, 14.0, -7.0))
		"R3S_DRONE":
			# SovietScoutVehicle USER_4 -> Soviet_Electro_Small, attached to Arm03.
			_add_ra3_mode_glow("ARM03", TESLA_TEX, Color(0.83, 0.77, 1.0, 0.96), 12.5, 0.0, Vector3.ZERO)
		"R3S_TROOP":
			_add_ra3_mode_glow("FXBONE_01", TESLA_TEX, Color(0.40, 0.85, 1.0, 0.94), 10.5, 0.0, Vector3(6.0, 12.0, -3.0))
			_add_ra3_mode_glow("FXBONE_02", TESLA_TEX, Color(0.40, 0.85, 1.0, 0.94), 10.5, 1.5, Vector3(6.0, 12.0, 3.0))
		"R3S_GRIND":
			_add_ra3_mode_glow("FXBONE01", LEECH_TEX, Color(0.32, 0.84, 1.0, 0.96), 15.0, 0.0, Vector3(-16.0, 12.0, -6.0))
			_add_ra3_mode_glow("FXBONE02", LEECH_TEX, Color(0.32, 0.84, 1.0, 0.96), 15.0, 1.3, Vector3(-16.0, 12.0, 6.0))
		"R3S_KIROV":
			_add_mode_plume("FX_FIRE_02", true, 7.0)
		"R3S_DREAD":
			_add_mode_plume("FX_SECONDARY_01", false, 11.0)
			_add_mode_plume("FX_SECONDARY_02", false, 31.0)
		"R3S_MINER":
			_add_ra3_mode_glow("", FLARE_TEX, Color(1.0, 0.50, 0.16, 0.82), 20.0, 0.0, Vector3(0.0, 18.0, 0.0))

func _update_ra3_mode_3d_fx() -> void:
	if not is_instance_valid(actor) or _ra3_mode_fx.is_empty():
		return
	var active := false
	var light_col := Color(0.28, 1.0, 0.42)
	var light_energy := 2.4
	var light_range := 105.0
	var freq := 14.0
	match actor.unit_id:
		"R3S_HAMMER":
			active = bool(actor.special.get("t1_mode", false))
			light_col = Color(0.24, 1.0, 0.40)
			light_energy = 2.0 if actor._muzzle > 0.0 else 1.45
			light_range = 85.0
			freq = 16.0
		"R3S_DRONE":
			active = bool(actor.special.get("t1_mode", false))
			freq = 30.0
		"R3S_TROOP":
			active = bool(actor.special.get("t1_mode", false))
			light_col = Color(0.35, 0.84, 1.0)
			light_energy = 2.2
			light_range = 85.0
			freq = 22.0
		"R3S_GRIND":
			active = actor.special.has("nitrous")
			light_col = Color(0.30, 0.82, 1.0)
			light_energy = 2.5
			light_range = 95.0
			freq = 24.0
		"R3S_KIROV":
			active = bool(actor.special.get("t1_mode", false))
			light_col = Color(1.0, 0.46, 0.14)
			light_energy = 2.8
			light_range = 130.0
			freq = 20.0
		"R3S_DREAD":
			active = bool(actor.special.get("t1_mode", false))
			light_col = Color(1.0, 0.38, 0.12)
			light_energy = 2.4
			light_range = 120.0
			freq = 18.0
		"R3S_MINER":
			active = bool(actor.special.get("t1_mode", false))
			light_col = Color(1.0, 0.48, 0.16)
			light_energy = 1.6
			light_range = 85.0
			freq = 7.0
	if active and rig != null:
		rig.force_update_all_bone_transforms()
	var light_anchor := Vector3.ZERO
	var has_anchor := false
	for entry in _ra3_mode_fx:
		var mi: MeshInstance3D = entry.node
		if not is_instance_valid(mi):
			continue
		if active and not mi.visible and entry.has("plume"):
			entry.start = _cnc4_flow_time
		mi.visible = active
		if not active:
			continue
		var bidx: int = int(entry.bone)
		var pos: Vector3 = rig.get_bone_global_pose(bidx).origin if (rig != null and bidx >= 0) else (entry.fallback as Vector3)
		mi.position = pos
		if not has_anchor:
			light_anchor = pos
			has_anchor = true
		if entry.has("plume"):
			entry.plume.set_shader_parameter("clock_frames", (_cnc4_flow_time - entry.start) * 30.0)
			continue
		var pulse := 1.0 + 0.18 * sin(_cnc4_flow_time * freq + float(entry.phase))
		mi.scale = Vector3.ONE * float(entry.size) * pulse
	if _mode_light != null and actor.unit_id in ["R3S_HAMMER", "R3S_TROOP", "R3S_GRIND", "R3S_KIROV", "R3S_DREAD", "R3S_MINER"]:
		_mode_light.visible = active
		if active:
			var lpulse := 0.85 + 0.18 * sin(_cnc4_flow_time * freq)
			_mode_light.light_color = light_col
			_mode_light.omni_range = light_range
			_mode_light.light_energy = light_energy * lpulse
			_mode_light.position = light_anchor + Vector3(0.0, 4.0, 0.0)

# These are presentation-only transitions. Spawning or loading on water starts
# in the correct resting pose without replaying a crossing.
const SHORE_CLIPS := {
	"R3S_BEAR": ["SWMC", "SWMA"],
	"R3S_NAT": ["SWMC", "SWMA"],
	"R3S_DRONE": ["SWMA", "SWMA"],
	"R3S_MINER": ["WTRA", "WTRA"],
	"R3S_SPUT": ["PONTOON_TRANS", "PONTOON_TRANS"],
	"R3S_GRIND": ["WTRANS","WTRANS"],
	"R3S_FROG": ["TRANS", "TRANS"],
	"R3S_MCV": ["WTR2", "WTR"],
	"R3S_RAY": ["TRANS2", "TRANS1"],
}

func _shore_pose(base: String, step: float) -> String:
	var world = actor._battle_world()
	if not is_instance_valid(world): return base
	var domain := int(world.in_water_world(actor.global_position))
	if _shore_domain != domain:
		if _shore_domain >= 0:
			var key: String = SHORE_CLIPS[actor.unit_id][domain]
			if clips.has(key):
				var end := maxf(0.0, float(clips[key].frames)-1.0)
				_shore_reverse = domain == 1 if actor.unit_id == "R3S_FROG" else (domain == 0 and actor.unit_id not in ["R3S_RAY", "R3S_BEAR", "R3S_NAT"])
				if _shore_clip != key:
					_shore_frame = end if _shore_reverse else 0.0
				_shore_clip = key
		_shore_domain = domain
	if actor.unit_id in ["R3S_BEAR", "R3S_NAT", "R3S_DRONE"] and (base.begins_with("ATK") or base in ["WATKA", "WRORA", "RORA", "PNTA", "WPNTA", "WCWRA", "CWRA"]):
		_shore_clip = ""
	if not _shore_clip.is_empty():
		var clip: Dictionary = clips[_shore_clip]
		var last := maxf(0.0, float(clip.frames)-1.0)
		var target := 0.0 if _shore_reverse else last
		_shore_frame = move_toward(_shore_frame, target, step*float(clip.fps))
		if not is_equal_approx(_shore_frame, target): return _shore_clip
		_shore_clip = ""
	if domain == 1:
		if actor.unit_id == "R3S_FROG": return "TRANS"
		if actor.unit_id == "R3S_MCV": return "WIDL"
		if actor.unit_id == "R3S_SPUT": return "PONTOON_IDLA" if _cnc4_moved else "PONTOON_TRANS"
	return base

# Visual progress only. A newly built or restored model starts at its saved endpoint.
var _mode_frame := -1.0
var _stasis_left := 0.0

func show_stasis_cycle(seconds: float) -> void:
	_stasis_left = seconds

func _advance_mode(clip: Dictionary, step: float) -> bool:
	var target := float(clip.frames) - 1.0 if actor.special.get("t1_mode", false) else 0.0
	if _mode_frame < 0.0:
		_mode_frame = target
	else:
		_mode_frame = move_toward(_mode_frame, target, step * float(clip.fps))
	return _mode_frame != target

func restore_mode_pose() -> void:
	_mode_frame = -1.0
	if rig != null:
		_sample()

func _sample_miner_cargo() -> void:
	if not parts.has("CARGO"): return
	var order: Dictionary = actor.special.get("ore_docking", {})
	var leg: String = order.get("leg", "")
	var filling := leg == "load"
	parts.CARGO.visible = filling or actor.cargo > 0
	if not parts.CARGO.visible: return
	var clip: Dictionary
	var frame: float
	if filling or leg == "unload":
		clip = clips.ORE_SHFILL
		var fraction := clampf(BattleClock.native_delta(order.time) / preload("res://scripts/world/ra3_ore_reserve.gd").DELIVERY, 0.0, 1.0) if filling else clampf(actor._unload_timer / actor.unload_time, 0.0, 1.0)
		frame = fraction * (clip.frames - 1)
	else:
		clip = clips.ORE_SHIDL
		frame = fposmod(_cnc4_flow_time * clip.fps, clip.frames - 1.0)
	_sample_channels(clip, frame)

func _sample(step: float=0.0) -> void:
	if actor.unit_id=="R3HARBINGER":
		_sample_gunship(step)
		return
	_sample_pose(step)
	if actor.unit_id=="R3FUTURE":
		_future_effects()
		_sync_surface_muzzle_lights()
	if not is_instance_valid(actor):return
	match actor.unit_id:
		"R3S_ENG":
			var afloat := clip_name.begins_with("BOAT_")
			for part in parts:
				parts[part].visible = str(part).begins_with("BOAT_") == afloat
		"R3S_MINER":
			_sample_miner_cargo()
			if parts.has("ARMOR") and clips.has("ARMOR"):
				_advance_mode(clips.ARMOR, step)
				parts.ARMOR.visible = _mode_frame > 0.0
				if parts.ARMOR.visible:
					_sample_channels(clips.ARMOR, _mode_frame)
		"R3S_HAMMER":
			var acquired=actor.special.get("stolen_model","")
			for mesh in parts:
				if str(mesh).begins_with("UPGRADE_"): parts[mesh].visible=mesh==acquired or (acquired=="UPGRADE_V4ROCKET_A" and mesh=="UPGRADE_V4ROCKET_MISSILE")
		"R3S_V4":
			var alternate:bool=actor.special.get("t1_mode",false)
			if parts.has("V4_MISSLE"):parts.V4_MISSLE.visible=alternate
			if parts.has("MISSILE"):parts.MISSILE.visible=not alternate
		"R3S_TWIN":
			if parts.has("BOX02"):parts.BOX02.visible=false
		"R3S_BIKE":
			if parts.has("PLANE05"):parts.PLANE05.visible=false
			if parts.has("MOLOTOV"):parts.MOLOTOV.visible=not actor.special.get("t1_mode",false)

func _native_frame(name: String, frame: float, fps: float, total_frames: float) -> float:
	if name=="DOOROPEN":frame=float(actor.special.door_phase)*(total_frames-1.0)
	if reaper_pose!=null:frame=_reaper_frame
	if not selection_transition.is_empty():frame=minf(clip_time*fps,total_frames-1.0)
	if actor.unit_id=="R3FUTURE":
		if selection_transition=="BATB" and future_reverse:frame=total_frames-1.0-frame
		elif selection_transition.is_empty() and requested_clip.begins_with("LASER"):frame=total_frames-1.0
		elif name in ["ATKE","ATKF"]:frame=minf(float(actor.special.get("ra3_attack_age",0.0))*fps,total_frames-1.0)
	if actor.unit_id == "R3S_DRONE" and name == "ATKB":
		frame = fposmod(clip_time * fps, total_frames)
	elif actor.unit_id == "R3S_DESOL" and name == "STRANS":
		frame = _mode_frame
	elif not _shore_clip.is_empty() and name == _shore_clip:
		frame = _shore_frame
	elif actor.unit_id == "R3S_FROG" and name == "TRANS":
		frame = 0.0
	elif actor.unit_id == "R3S_SPUT" and name == "PONTOON_TRANS":
		frame = total_frames - 1.0
	return frame

func sample_cnc4_death(cname: String, elapsed: float, roll := 0.0, pitch := 0.0, sink := 0.0, render_viewport := true) -> void:
	super.sample_cnc4_death(cname, elapsed, roll, pitch, sink, render_viewport)
	if _actor_uid == "R3S_ENG":
		var afloat := cname.begins_with("BOAT_")
		for part in parts:
			parts[part].visible = str(part).begins_with("BOAT_") == afloat

func _pick_native_clip(step: float) -> String:
	if not _is_cnc4: return _legacy_clip(step)
	var name := _base_pose()
	if actor.data.has("ra3_source"):
		var pose:String=actor.T1.pose(actor,name,_cnc4_moved)
		if actor.unit_id == "R3S_DRONE":
			if _cnc4_moved or not actor.special.get("t1_mode", false):
				_stasis_left = 0.0
			elif _stasis_left > 0.0:
				pose = "ATKB"
				_stasis_left = maxf(0.0, _stasis_left - step)
		if clips.has(pose): name=pose
		if actor.unit_id == "R3S_DESOL" and clips.has("STRANS") and _advance_mode(clips.STRANS, step):
			name = "STRANS"
		if SHORE_CLIPS.has(actor.unit_id): name = _shore_pose(name, step)
	return name

func _base_pose() -> String:
	var interrupted := _interrupted_clip()
	if not interrupted.is_empty(): return interrupted
	var seq := int(actor.special.get("cnc4_fire_seq", 0))
	if seq != _cnc4_fire_seq:
		_cnc4_fire_seq = seq
		if not _cnc4_moved and (clips.has("ATKA") or clips.has("ATKA1") or clips.has("ATKD")):
			_cnc4_transition_clip = "ATKA" if clips.has("ATKA") else ("ATKA1" if clips.has("ATKA1") else "ATKD")
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = false
			_cnc4_idle_variant = ""
			_cnc4_force_restart = true
	var transition := _advance_transition(_cnc4_transition_clip.begins_with("ATK"))
	if not transition.is_empty(): return transition
	var really_damaged := actor.hp / maxf(1.0, actor.max_hp) <= 0.50
	if _cnc4_moved:
		_cnc4_idle_variant = ""
		if really_damaged:
			if clips.has("RUND"): return "RUND"
			if clips.has("MOVD"): return "MOVD"
		if clips.has("MOVA"):
			return "MOVA"
		if clips.has("RUNA"):
			if clips.has("RUNB") or clips.has("RUNC"):
				var rpool: Array[String] = ["RUNA"]
				if clips.has("RUNB"): rpool.append("RUNB")
				if clips.has("RUNC"): rpool.append("RUNC")
				if _cnc4_run_variant.is_empty() or not (clip_name in rpool):
					_cnc4_run_variant = rpool[randi() % rpool.size()]
				return _cnc4_run_variant
			return "RUNA"
		if clips.has("WLKA"):
			return "WLKA"
	elif _cnc4_turn_dir != 0:
		var turn := "TRNL" if _cnc4_turn_dir < 0 else "TRNR"
		if clips.has(turn):
			_cnc4_idle_variant = ""
			return turn
	if really_damaged and clips.has("AIDD"): return "AIDD"
	return _idle_clip()

func _setup_faction_visuals() -> void:
	if not _is_ra3_source: return
	if actor.unit_id in ["R3S_HAMMER", "R3S_TROOP", "R3S_GRIND", "R3S_KIROV", "R3S_DREAD", "R3S_MINER"]:
		_mode_light = OmniLight3D.new()
		_mode_light.visible = false
		hull.add_child(_mode_light)
	_attach_ra3_mode_3d_fx()

func _sync_mode_visuals() -> void:
	if _is_ra3_source: _update_ra3_mode_3d_fx()

func _hide_faction_visuals() -> void:
	if _mode_light != null: _mode_light.visible = false
	for fx_entry in _ra3_mode_fx:
		var m: MeshInstance3D = fx_entry.node
		if is_instance_valid(m):
			m.visible = false

func _setup_legacy_model() -> void:
	if actor.data.has("soviet_ra3"):
		_sample()
		return
	if actor.unit_id=="R3HARBINGER":contrail_texture=load("res://assets/ra3/expansion/fx/FXMissileStreak.png")
	if actor.unit_id=="R3HARBINGER":
		for i in 2:
			var flash:=OmniLight3D.new();flash.omni_range=150.0;flash.visible=false
			flash.light_color=Color(0.901961,0.686275,0.458824);hull.add_child(flash);fire_lights.append(flash)
	else:
		# FX_Allied_FutureTank_Fire / AlliedFutureTankFireLight, 3 native frames.
		var flash:=OmniLight3D.new();flash.omni_range=150.0;flash.visible=false
		flash.light_color=Color(0.392157,0.392157,1.0);hull.add_child(flash);fire_lights.append(flash)
	_sample()
	# Damage particles reuse gunship helpers that reference Battle/Unit. Resolve
	# them after actor scripts load, rather than creating a preload dependency cycle.
	damage_state=load("res://scripts/units/ra3_damage_state.gd").new()
	actor.add_child(damage_state);damage_state.setup(self)
	if actor.unit_id=="R3FUTURE":
		for i in 2:
			var charge=preload("res://scripts/units/ra3_future_draw.gd").new()
			hull.add_child(charge);charge.build("exfuturetankcharge");charge.visible=false;future_charge.append(charge)

# Keep the exhaust in the capture without changing the tank's scale on the map.
func frame_phase_exhaust(equipped:bool) -> void:
	var size_px:=168.0 if equipped else 120.0
	if frame_size.x==size_px:return
	frame_size=Vector2.ONE*size_px
	camera.size=size_px/1.5
	if body_mask!=null and body_mask.get_child_count()>0 and body_mask.get_child(0) is Camera3D:
		(body_mask.get_child(0) as Camera3D).size=camera.size
		Ra3World3DStage.request_actor_capture(actor, body_mask)
	if ground_shadow!=null:
		ground_shadow.shadow_camera.size=camera.size*ground_shadow.CAPTURE_SCALE
	sync_pose()
	Ra3World3DStage.request_actor_capture(actor, viewport)

func _legacy_clip(step: float) -> String:
	var name := "MOVA" if actor.velocity.length()>1.0 else ("AIDA" if actor.selected else "BIDA")
	if actor.special.has("ra3_riot_point"):name="ATKD"
	elif float(actor.special.get("ra3_fire_anim",0.0))>0.0:name="ATKE" if int(actor.special.get("ra3_barrel",0))%2==0 else "ATKF"
	# DEPLOY exists in the include but neither active XML state calls it.
	if actor.unit_id == "R3HARBINGER": name=""
	if actor.unit_id == "R3FUTURE":
		name=_future_clip()
	if actor.unit_id=="R3REAPER":
		if reaper_pose==null:reaper_pose=preload("res://scripts/units/ra3_reaper_pose.gd").new()
		_reaper_frame=reaper_pose.advance(self,step)
		name=reaper_pose.clip
	elif actor.unit_id=="R3APOC":
		name="MOVA" if actor.velocity.length()>1.0 else "IDLA"
		if actor.special.get("soviet_mode",false): name+="_DOOROPEN"
		var phase:float=actor.special.get("door_phase",1.0 if actor.special.get("soviet_mode",false) else 0.0)
		if phase>0 and phase<1:name="DOOROPEN"
	elif actor.unit_id=="R3TESLA":name=""
	return name

func _sample_mounts(_step: float) -> void:
	if clip_name=="AIDB" and clips.has(clip_name): _sample_landing()

func _sample_gunship(step:float) -> void:
	# Gunship has no animation clip. Only turret and pitch bones change.
	if not clip_name.is_empty():clip_name="";clip_time=0.0
	for b in pitch_bones:rig.reset_bone_pose(b)
	for b in turret_bones:
		var name:=str(source.bones[b].name).to_upper()
		var front:=name=="TURRET_FRONT"
		var yaw:=float(actor.special.get("ra3_aim_front" if front else ("ra3_aim_rear" if name=="TURRET_BR" else "ra3_aim_side"),0.0 if front else PI/2.0))
		gunship_yaw[b]=yaw
		rig.set_bone_pose_rotation(b,Quaternion(Vector3.UP,yaw)*rests[b].basis.get_rotation_quaternion())
	rig.force_update_all_bone_transforms()
	_gunship_pose(step)
	if not fire_lights.is_empty():_sync_surface_muzzle_lights()

func _sample_landing() -> void:
	if not actor.special.has("walker_landing_age"):
		if is_instance_valid(landing_legs):
			landing_legs.queue_free()
			landing_legs=null
		return
	var age:float=actor.special.walker_landing_age
	if age<20.0/30.0:
		# The replacement building blends from the last airborne skeleton into AIDB.
		var ground:Array[Transform3D]=[]
		for i in rig.get_bone_count():ground.append(rig.get_bone_pose(i))
		rig.reset_bone_poses()
		_sample_channels(clips.JMPB,actor.special.get("walker_touch_frame",0.0))
		for i in ground.size():rig.set_bone_pose(i,rig.get_bone_pose(i).interpolate_with(ground[i],age*30/20))
	if landing_legs==null:
		landing_legs=preload("res://scripts/units/ra3_reaper_legs.gd").new()
		hull.add_child(landing_legs)
		landing_legs.setup(self)
	landing_legs.sample(age)

func _future_clip() -> String:
	var desired:=preload("res://scripts/units/ra3_future_state.gd").desired(actor)
	if desired!=requested_clip:
		var previous:=requested_clip
		if selection_transition=="BATB" and future_reverse and not desired.begins_with("LASER"):
			requested_clip=desired
			if clip_time<1.0:return "BATB"
			selection_transition=""
			return desired
		if desired.begins_with("LASER") and previous.begins_with("LASER"):
			# A movement-condition change must not restart or skip the active unpack.
			requested_clip=desired
			if selection_transition=="BATB" and clip_time<1.0:return "BATB"
			selection_transition=""
			return "BATB" if desired=="LASER_MOVING" else "ATKD"
		var old_transition:=selection_transition
		var old_time:=clip_time
		requested_clip=desired;selection_transition="";future_reverse=false
		if desired.begins_with("LASER") and not previous.begins_with("LASER"):
			selection_transition="BATB"
		elif previous.begins_with("LASER") and not desired.begins_with("LASER"):
			selection_transition="BATB";future_reverse=true
			Ra2Sfx.play("RA3_EXP_ALL_FutureTank_ArmPrimaryWeapon",actor.position)
		elif desired=="AIDA" and previous=="BIDA":selection_transition="BATA"
		elif desired=="BIDA" and previous in ["AIDA","MOVA"]:selection_transition="ABTA"
		if not selection_transition.is_empty():
			clip_name=selection_transition;clip_time=0.0
			if old_transition=="BATB":clip_time=maxf(0.0,1.0-minf(old_time,1.0))
		if desired.begins_with("LASER") and not previous.begins_with("LASER"):
			Ra2Sfx.play("RA3_EXP_ALL_FutureTank_ArmSecondaryWeaponMS",actor.position)
	if not selection_transition.is_empty():
		var transition: Dictionary=clips[selection_transition]
		if clip_time<(float(transition.frames)-1.0)/float(transition.fps):return selection_transition
		selection_transition=""
	return ("BATB" if desired=="LASER_MOVING" else "ATKD") if desired.begins_with("LASER") else desired

func _future_effects() -> void:
	var pre:=float(actor.special.get("ra3_pre_left",0.0))>0.0
	var firing_age:=float(actor.special.get("ra3_attack_age",100.0))
	if not fire_lights.is_empty():
		var light:=fire_lights[0]
		light.visible=firing_age<0.1 and not actor.special.has("ra3_riot_point")
		light.light_energy=4.0*(1.0-clampf((firing_age/0.1-0.1)/0.9,0,1))
		light.position=rig.get_bone_global_pose(12 if int(actor.special.get("ra3_barrel",0))%2==0 else 7).origin+Vector3.UP*10.0
	for i in future_charge.size():
		var charge=future_charge[i]
		charge.visible=(pre or firing_age<5.0) and not requested_clip.begins_with("LASER") and not actor.special.has("ra3_riot_point")
		if not charge.visible:continue
		var bone:=7 if i==1 else 12 # Named FX_Laser02 / FX_Laser01, verified in imported rig.
		charge.transform=rig.get_bone_global_pose(bone)
		var barrel:=int(actor.special.get("ra3_barrel",0))%2
		var backwards:=barrel==i
		var seconds:=float(actor.special.get("ra3_pre_elapsed",0.0)) if pre else firing_age
		charge.sample(seconds,0.0 if pre else (1.0 if backwards else 4.0),backwards and not pre)

func _gunship_pose(step: float) -> void:
	var gun:=bool(actor.special.get("ra3_gun_mode",false))
	var firing:=float(actor.special.get("ra3_fire_anim",0.0))
	var mounts: Dictionary=actor.special.get("ra3_mounts",{})
	var flashes: Array[float]=[float(mounts.get("front",{}).get("flash",firing)),float(mounts.get("side",{}).get("flash",firing)),float(mounts.get("rear",{}).get("flash",firing))]
	parts.SKINGUNS.visible=not gun
	parts.CYLINDER01.visible=not gun
	parts.SKINMACHINEGUN.visible=gun
	parts.FXMUZZLEFRONT.visible=gun and flashes[0]>0.44
	parts.FXMUZZLE_FR.visible=not gun and flashes[1]>0.4
	parts.FXMUZZLE_BR.visible=not gun and flashes[2]>0.4
	for i in 2:
		parts[["FXMUZZLE_FR","FXMUZZLE_BR"][i]].material_override.set_shader_parameter("opacity",clampf((flashes[i+1]-0.4)/0.1,0.0,1.0))
	var target=actor.attack_target
	if AlliedAbilities.alive(target):
		for b in pitch_bones:
			var parent:=rig.get_bone_parent(b)
			var global_parent:=rig.get_bone_global_pose(parent).basis
			var yaw: float=gunship_yaw.get(parent,0.0)
			var forward:=Vector3(cos(yaw),0,-sin(yaw))
			var axis:=global_parent.inverse()*(Vector3.UP.cross(forward))
			var front:=str(source.bones[parent].name).to_upper()=="TURRET_FRONT"
			# Official front gun pitches at 20deg/s, down to -30deg;
			# side guns pitch at 180deg/s, down to -45deg.
			gunship_pitch[b]=float(actor.special.get("ra3_aim_front_pitch" if front else ("ra3_aim_rear_pitch" if str(source.bones[parent].name).to_upper()=="TURRET_BR" else "ra3_aim_side_pitch"),0.0))
			rig.set_bone_pose_rotation(b,Quaternion(axis.normalized(),float(gunship_pitch[b]))*rests[b].basis.get_rotation_quaternion())
	rig.force_update_all_bone_transforms()
	for i in fire_lights.size():
		# AlliedGunshipFireLight is a 3-frame LightSource, not a large billboard.
		fire_lights[i].visible=not gun and flashes[i+1]>0.4
		fire_lights[i].light_energy=4.0*clampf((flashes[i+1]-0.4)/0.1,0,1)
		fire_lights[i].position=rig.get_bone_global_pose(16 if i==0 else 25).origin+Vector3.UP*10.0

func muzzle() -> Vector2:
	sync_pose()
	if Ra3SovietWeaponFx.handles_unit(actor):
		var sb := stage_muzzle_bone(-1)
		if not sb.is_empty() and bone_indices.has(sb):
			return bone_world(sb)
	var barrel:=int(actor.special.get("ra3_barrel",0))%2
	var name: String
	if actor.unit_id=="R3FUTURE":name=("FX_WEAPON_0" if actor.special.has("ra3_riot_point") else "FX_LASER0")+str(barrel+1)
	else:name="FXGUN_FRONT" if actor.special.get("ra3_gun_mode",false) else ("FXGUN_FR" if barrel==0 else "FXGUN_BR")
	if actor.unit_id=="R3APOC": name="FX_HARPOON" if actor.special.get("soviet_mode",false) else "FX_MUZZLEFLASH%02d"%(barrel+1)
	elif actor.unit_id=="R3TESLA": name="FX_WEAPON_%02d"%(barrel+1)
	elif actor.unit_id=="R3REAPER": name=str(actor.special.get("soviet_muzzle","FX_ROCKET01"))
	elif actor.data.has("cnc4_model"):
		var b := int(actor.special.get("cnc4_barrel", 0))
		return local_world(_cnc4_muzzle_local_pos(b))
	return bone_world(name)

func _sample_chassis(step: float) -> void:
	if actor.unit_id == "R3S_FROG":
		var pitch_b: int = int(bone_indices.get("BONE_TURRET_PITCH", -1))
		if pitch_b >= 0:
			var want_pitch := deg_to_rad(15.0)
			if AlliedAbilities.alive(actor.attack_target):
				var horiz := maxf(24.0, actor.global_position.distance_to(actor.attack_target.global_position))
				var tgt_lift := float(actor.attack_target._visual_lift()) if (actor.attack_target is Unit and actor.attack_target.has_method("_visual_lift")) else 60.0
				want_pitch = clampf(atan2(maxf(20.0, tgt_lift), horiz), deg_to_rad(15.0), deg_to_rad(72.0))
			if step > 0.0:
				_frog_pitch = move_toward(_frog_pitch, want_pitch, deg_to_rad(360.0) * step)
			else:
				_frog_pitch = want_pitch
			rig.set_bone_pose_rotation(pitch_b, (Quaternion(Vector3.BACK, _frog_pitch) * rig.get_bone_pose_rotation(pitch_b)).normalized())
	if actor.unit_id in ["R3APOC","R3TESLA"] or (actor.unit_id=="R3REAPER" and actor.special.get("walker_deployed",false)):
		if tank_pose==null:tank_pose=preload("res://scripts/units/ra3_tank_presentation.gd").new()
		tank_pose.present(self,step)
	if running_gear != null: running_gear.advance(self)

static func supports_legacy(id: String) -> bool:
	return id in ["R3FUTURE", "R3HARBINGER"]

func _configure_model() -> void:
	_actor_uid = actor.unit_id
	if RunningGear.TRACKS.has(actor.unit_id) or RunningGear.WHEELS.has(actor.unit_id):
		running_gear = RunningGear.new()
	folder = "res://assets/ra3/expansion/" + ("future/" if actor.unit_id == "R3FUTURE" else "harbinger/")
	if actor.data.has("soviet_ra3"): folder = "res://assets/ra3/soviet/" + actor.unit_id + "/"
	elif actor.data.has("cnc4_model"): folder = str(actor.data.cnc4_model)
	frame_size = Vector2(120,120) if actor.unit_id == "R3FUTURE" else Vector2(192,192)
	if actor.data.has("soviet_ra3") and actor.unit_id!="R3APOC": frame_size = Vector2(160,160)
	_use_rest_basis = _is_cnc4 or actor.unit_id == "R3REAPER"
	_has_trails = actor.unit_id == "R3HARBINGER"

func _adjust_turrets() -> void:
	if actor.unit_id=="R3TESLA": turret_bones.assign([rig.find_bone("Bone_Turret")])

func _stage_owns_damage() -> bool:
	return actor.unit_id in ["R3S_HAMMER","R3S_MCV"] or preload("res://scripts/world/ra3_stage_particles.gd").owns_damage(actor.unit_id,actor.hp,actor.max_hp)

func stage_muzzle_bone(barrel_idx: int) -> String:
	var b_idx := posmod(maxi(0, barrel_idx if barrel_idx >= 0 else int(actor.special.get("ra3_barrel", 0))), 2)
	if actor.unit_id == "R3S_ENG":
		return "BOAT_B_WEAPONA_FX" if clip_name.begins_with("BOAT_") else "B_WEAPONA_FX"
	if Ra3SovietWeaponFx.handles_unit(actor):
		var rb := Ra3SovietWeaponFx.muzzle_bone_for(actor, actor.weapon, barrel_idx).to_upper()
		if not rb.is_empty():
			return rb
	match actor.unit_id:
		"R3APOC":
			return "FX_HARPOON" if actor.special.get("soviet_mode", false) else "FX_MUZZLEFLASH%02d" % (b_idx + 1)
		"R3TESLA":
			return "FX_WEAPON_%02d" % (b_idx + 1)
		"R3FUTURE":
			return ("FX_WEAPON_0" if actor.special.has("ra3_riot_point") else "FX_LASER0") + str(b_idx + 1)
		"R3HARBINGER":
			return "FXGUN_FRONT" if actor.special.get("ra3_gun_mode", false) else ("FXGUN_FR" if b_idx == 0 else "FXGUN_BR")
		"R3REAPER":
			return str(actor.special.get("soviet_muzzle", "FX_ROCKET01")).to_upper()
	return _cnc4_muzzle_bone_name(barrel_idx).to_upper()
