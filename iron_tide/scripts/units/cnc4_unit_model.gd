extends "res://scripts/render/native_unit_model.gd"

var _cnc4_charge_orb: MeshInstance3D = null
var _cnc4_charge_light: OmniLight3D = null
var _cnc4_shield_mesh: MeshInstance3D = null
var _cnc4_shield_mat: ShaderMaterial = null
var _cnc4_ability_light: OmniLight3D = null
var _is_charge_unit := false
var _is_thruster_unit := false
var _is_heavy_hover := false
var _dust_mode := 0
var _is_footstep_walker := false
var _is_mcv_def := false
var _charge_bone := "FXWEAPON01"
var _charge_bone_idx := 0
var _mirror_boosted := false

const THRUSTER_UNITS := ["C4GDI_ORCA", "C4GDI_ARCHANGEL", "C4GDI_FIREHAWK", "C4GDI_HAMMERHEAD", "C4GDI_HURRICANE", "C4GDI_KODIAK", "C4GDI_PALADIN", "C4GDI_SPANNER", "C4GDI_THUNDERHEAD", "C4GDI_MCV_SUP", "C4GDI_CONDUCTOR"]
const HEAVY_HOVER := ["C4GDI_ARCHANGEL", "C4GDI_KODIAK", "C4GDI_MCV_SUP", "C4GDI_CONDUCTOR"]
const EXHAUST_BONES := ["FXEXHAUST01", "FXEXHAUST02", "FXEXHAUST03", "FXEXHAUST04", "FX_EXHAUST01", "FX_EXHAUST02", "FX_EXHAUST03", "FX_EXHAUST04", "FXENGINE01", "FXENGINE02", "FXENGINE03", "FXENGINE04", "FXTHRUSTERS_L", "FXTHRUSTERS_R", "FX_BURNER_BF", "FX_BURNER_BR", "FX_BURNER_LF", "FX_BURNER_LR"]

# 舞台机身已包含飞行高度、插值位移、转向和倾斜，只更新骨骼局部坐标。
func sync_stage_exhaust(body: Node3D, clock: float, pixels_per_unit: float) -> void:
	if actor.unit_id not in THRUSTER_UNITS:
		return
	if not body.has_meta("cnc4_exhaust"):
		var jets: Array = []
		var heavy := actor.unit_id in HEAVY_HOVER
		var tex := Cnc4GdiFx._tex("FXFlamesBlue_6x6" if heavy else "FXFlamesOrange_6x6")
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.billboard_keep_scale = true
		material.albedo_texture = tex
		material.albedo_color = Color(0.45, 0.86, 1.0, 0.78) if heavy else Color(1.0, 0.76, 0.38, 0.75)
		for key in EXHAUST_BONES:
			if not bone_indices.has(key) or tex == null:
				continue
			var flame := Sprite3D.new()
			flame.texture = tex
			flame.hframes = 6
			flame.vframes = 6
			flame.material_override = material
			flame.pixel_size = (20.0 if heavy else 13.0) * Cnc4GdiFx.FX_SCALE * 6.0 / (tex.get_width() * pixels_per_unit * body.scale.x)
			body.add_child(flame)
			jets.append([bone_indices[key], flame])
			if jets.size() == 4:
				break
		body.set_meta("cnc4_exhaust", jets)
	for jet in body.get_meta("cnc4_exhaust"):
		var flame: Sprite3D = jet[1]
		flame.position = rig.get_bone_global_pose(jet[0]).origin
		flame.frame = (int(clock * 180.0) + int(jet[0])) % 36

func _cnc4_exhaust_world_points() -> Array:
	if Ra3World3DStage.stage_active_for_actor(actor):
		return []
	var pts: Array = []
	for bk in EXHAUST_BONES:
		if bone_indices.has(bk):
			pts.append(bone_world(bk))
			if pts.size() >= 4:
				break
	return pts

func _cnc4_damage_world_pos() -> Vector2:
	for bk in ["FXDAMAGE01", "FXDAMAGE02", "GA_ENGINE_L", "VF_CANN2", "GM_PITCH", "B_CAB", "BONE_ENGINE_L", "GM_LENGINE", "GH_HULL", "GAC_HULL", "GAB_HULL", "GAP_LASER_03", "GVJ_CHASSIS", "GAK_TIRE04"]:
		if bone_indices.has(bk):
			return bone_world(bk)
	return actor.global_position

func _attach_cnc4_unit_shield() -> void:
	var smesh := Cnc4BuildingModel.shared_shield_mesh()
	if smesh == null:
		return
	_cnc4_shield_mat = ShaderMaterial.new()
	_cnc4_shield_mat.shader = Cnc4BuildingModel.CNC4_SHIELD_SHADER
	_cnc4_shield_mat.set_shader_parameter("env_tex", Cnc4BuildingModel.load_mip_texture("res://assets/cnc4/gdi/fx3d/FXAbaloneEnv3.png"))
	_cnc4_shield_mat.set_shader_parameter("shield_tex", Cnc4BuildingModel.load_mip_texture("res://assets/cnc4/gdi/fx3d/FXShieldBlue.png"))
	_cnc4_shield_mat.set_shader_parameter("ground_clip_y", -0.5)
	_cnc4_shield_mesh = MeshInstance3D.new()
	_cnc4_shield_mesh.mesh = smesh
	_cnc4_shield_mesh.material_override = _cnc4_shield_mat
	_cnc4_shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match actor.unit_id:
		"C4GDI_REFRACTOR":
			_cnc4_shield_mat.set_shader_parameter("tint", Color(0.08, 0.78, 1.0, 1.0))
			_cnc4_shield_mesh.scale = Vector3(0.39, 0.36, 0.34)
			_cnc4_shield_mesh.position = Vector3(-2.0, 10.0, 0.0)
		"C4GDI_MAMMOTH":
			_cnc4_shield_mat.set_shader_parameter("tint", Color(1.0, 0.36, 0.08, 1.0))
			_cnc4_shield_mesh.scale = Vector3(0.41, 0.34, 0.35)
			_cnc4_shield_mesh.position = Vector3(6.0, 8.0, 0.0)
		"C4GDI_MCV_DEF":
			_cnc4_shield_mat.set_shader_parameter("tint", Color(0.24, 0.72, 1.0, 1.0))
			_cnc4_shield_mesh.scale = Vector3(0.43, 0.46, 0.43)
			_cnc4_shield_mesh.position = Vector3(0.0, 14.0, 0.0)
		_:
			var is_inf_s := str(actor.data.get("role", "")) == "infantry"
			var is_big_s := float(actor.radius) >= 24.0
			var sc_s := 0.18 if is_inf_s else (0.46 if is_big_s else 0.32)
			_cnc4_shield_mat.set_shader_parameter("tint", Color(0.24, 0.78, 1.0, 1.0))
			_cnc4_shield_mesh.scale = Vector3(sc_s, sc_s * 0.92, sc_s)
			_cnc4_shield_mesh.position = Vector3(0.0, 7.0 if is_inf_s else 12.0, 0.0)
	_cnc4_shield_mesh.visible = false
	hull.add_child(_cnc4_shield_mesh)

func _update_cnc4_ability_3d_fx(delta: float) -> void:
	if not is_instance_valid(actor):
		return
	var s: Dictionary = actor.special
	var s_empty := s.is_empty()
	var has_ab := not s_empty and s.has("cnc4_ab")
	var stasis_on := not s_empty and float(s.get("cnc4_stasis_left", 0.0)) > 0.0
	var mirror_on := not s_empty and float(s.get("cnc4_mirror_left", 0.0)) > 0.0
	var temp_sh_on := not s_empty and float(s.get("cnc4_temp_shield", 0.0)) > 0.0
	var rapid_on := not s_empty and float(s.get("cnc4_rapid_left", 0.0)) > 0.0
	var rage_on := not actor.buffs.is_empty() and float(actor.buff_value("cnc4_rage")) > 0.0
	if not has_ab and not stasis_on and not mirror_on and not temp_sh_on and not rapid_on and not rage_on and not _is_mcv_def:
		if _cnc4_shield_mesh != null and _cnc4_shield_mesh.visible:
			_cnc4_shield_mesh.visible = false
		if _cnc4_mirror_mat != null and _mirror_boosted:
			_mirror_boosted = false
			_cnc4_mirror_mat.set_shader_parameter("env_mult", 1.0)
			_cnc4_mirror_mat.set_shader_parameter("bloom_intensity", 1.55)
		if _cnc4_ability_light != null and _cnc4_ability_light.visible:
			_cnc4_ability_light.visible = false
		return
	var st_ab: Dictionary = s.get("cnc4_ab", {}) if has_ab else {}
	var refract_on := has_ab and Cnc4GdiAbilities.is_active(actor, "allied_cnc4_refract_shield")
	var taunt_on := has_ab and Cnc4GdiAbilities.is_active(actor, "allied_cnc4_taunt_shield")
	var over_on := (has_ab and Cnc4GdiAbilities.is_active(actor, "allied_cnc4_overcharge")) or rage_on
	var twin_on := has_ab and Cnc4GdiAbilities.is_active(actor, "allied_cnc4_twin_laser")
	var sprint_on := has_ab and Cnc4GdiAbilities.is_active(actor, "allied_cnc4_sprint")
	var reload_on := has_ab and Cnc4GdiAbilities.is_active(actor, "allied_cnc4_reload")
	var armor_on := has_ab and (bool(st_ab.get("armor_mode", false)) or Cnc4GdiAbilities.is_active(actor, "allied_cnc4_armor_up"))
	var repair_on := has_ab and st_ab.has("repair_elapsed")
	var flash_sec := float(st_ab.get("shield_flash", 0.0)) if has_ab else 0.0
	var hf := clampf(flash_sec / 0.35, 0.0, 0.75)

	if _cnc4_shield_mesh != null and _cnc4_shield_mat != null:
		var show_sh := false
		var sh_alpha := 0.0
		var flow_mul := 1.0
		var sh_tint := Color(0.24, 0.78, 1.0, 1.0)
		if stasis_on:
			show_sh = true
			sh_alpha = 0.62 + 0.08 * sin(_cnc4_flow_time * 6.0)
			flow_mul = 0.55
			sh_tint = Color(0.22, 0.94, 1.0, 1.0)
		elif actor.unit_id == "C4GDI_REFRACTOR" and refract_on:
			show_sh = true
			var rem := maxf(0.0, float(st_ab.get("act_allied_cnc4_refract_shield", 0.0)))
			var fade := clampf(rem / 0.65, 0.0, 1.0)
			sh_alpha = (0.60 + 0.08 * sin(_cnc4_flow_time * 8.5)) * fade
			flow_mul = 1.45
			sh_tint = Color(0.08, 0.78, 1.0, 1.0)
		elif actor.unit_id == "C4GDI_MAMMOTH" and taunt_on:
			show_sh = true
			var rem_m := maxf(0.0, float(st_ab.get("act_allied_cnc4_taunt_shield", 0.0)))
			var fade_m := clampf(rem_m / 0.65, 0.0, 1.0)
			sh_alpha = (0.58 + 0.08 * sin(_cnc4_flow_time * 7.5)) * fade_m
			flow_mul = 1.30
			sh_tint = Color(1.0, 0.36, 0.08, 1.0)
		elif mirror_on:
			show_sh = true
			sh_alpha = 0.52 + 0.08 * sin(_cnc4_flow_time * 9.0)
			flow_mul = 1.50
			sh_tint = Color(0.55, 0.96, 1.0, 1.0)
		elif armor_on:
			show_sh = true
			sh_alpha = 0.54 + 0.07 * sin(_cnc4_flow_time * 7.0)
			flow_mul = 1.20
			sh_tint = Color(1.0, 0.76, 0.28, 1.0)
		elif actor.unit_id == "C4GDI_MCV_DEF" or temp_sh_on:
			var sf := Cnc4GdiAbilities.shield_frac(actor)
			if sf > 0.01:
				show_sh = true
				sh_alpha = lerpf(0.36, 0.66, sf)
				sh_tint = Color(0.24, 0.76, 1.0, 1.0)
		_cnc4_shield_mesh.visible = show_sh
		if show_sh:
			_cnc4_shield_mat.set_shader_parameter("tint", sh_tint)
			_cnc4_shield_mat.set_shader_parameter("flow_time", _cnc4_flow_time * flow_mul)
			_cnc4_shield_mat.set_shader_parameter("shield_alpha", clampf(sh_alpha, 0.0, 0.72))
			_cnc4_shield_mat.set_shader_parameter("hit_flash", hf)

	if _cnc4_mirror_mat != null:
		var want_boost := refract_on or mirror_on
		if want_boost != _mirror_boosted:
			_mirror_boosted = want_boost
			_cnc4_mirror_mat.set_shader_parameter("env_mult", 1.38 if want_boost else 1.0)
			_cnc4_mirror_mat.set_shader_parameter("bloom_intensity", 2.05 if want_boost else 1.55)

	if _cnc4_ability_light != null:
		var pulse := 0.85 + 0.18 * sin(_cnc4_flow_time * 10.0)
		if stasis_on:
			_cnc4_ability_light.visible = true
			_cnc4_ability_light.light_color = Color(0.22, 0.94, 1.0)
			_cnc4_ability_light.position = Vector3(8.0, 24.0, 0.0)
			_cnc4_ability_light.light_energy = 1.25 * pulse
		elif refract_on or mirror_on:
			_cnc4_ability_light.visible = true
			_cnc4_ability_light.light_color = Color(0.14, 0.84, 1.0)
			_cnc4_ability_light.position = Vector3(26.0, 28.0, 0.0)
			_cnc4_ability_light.light_energy = (1.15 + hf * 0.55) * pulse
		elif taunt_on or armor_on:
			_cnc4_ability_light.visible = true
			_cnc4_ability_light.light_color = Color(1.0, 0.76, 0.28) if armor_on else Color(1.0, 0.36, 0.12)
			_cnc4_ability_light.position = Vector3(14.0, 28.0, 0.0)
			_cnc4_ability_light.light_energy = (1.05 + hf * 0.45) * pulse
		elif repair_on:
			_cnc4_ability_light.visible = true
			_cnc4_ability_light.light_color = Color(0.32, 0.98, 0.65)
			_cnc4_ability_light.position = Vector3(8.0, 24.0, 0.0)
			_cnc4_ability_light.light_energy = 1.15 * pulse
		elif rapid_on:
			_cnc4_ability_light.visible = true
			_cnc4_ability_light.light_color = Color(1.0, 0.56, 0.22)
			_cnc4_ability_light.position = Vector3(10.0, 22.0, 0.0)
			_cnc4_ability_light.light_energy = 1.10 * pulse
		elif over_on:
			_cnc4_ability_light.visible = true
			_cnc4_ability_light.light_color = Color(0.58, 0.36, 1.0)
			_cnc4_ability_light.position = Vector3(10.0, 22.0, 0.0)
			_cnc4_ability_light.light_energy = 1.15 * pulse
		elif twin_on:
			_cnc4_ability_light.visible = true
			_cnc4_ability_light.light_color = Color(0.24, 0.76, 1.0)
			_cnc4_ability_light.position = Vector3(14.0, 32.0, 0.0)
			_cnc4_ability_light.light_energy = 1.25 * pulse
		elif sprint_on or reload_on or temp_sh_on:
			_cnc4_ability_light.visible = true
			_cnc4_ability_light.light_color = Color(0.32, 0.86, 1.0)
			_cnc4_ability_light.position = Vector3(4.0, 18.0, 0.0)
			_cnc4_ability_light.light_energy = 0.95 * pulse
		else:
			_cnc4_ability_light.visible = false

	if refract_on or taunt_on or over_on or twin_on or sprint_on or reload_on or stasis_on or mirror_on or temp_sh_on or rapid_on or armor_on or repair_on:
		Cnc4GdiFx.tick_ability_aura_fx(actor, delta)

func _pick_native_clip(step: float) -> String:
	var override_clip := _interrupted_clip()
	if not override_clip.is_empty(): return override_clip
	# EA XML GDIDefenseInfantryJumpJetBehavior: JMP1 (takeoff) -> JMP2 (glide) -> JMP3 (land)
	if actor.special.has("cnc4_jump"):
		var j: Dictionary = actor.special["cnc4_jump"]
		var jt := clampf(float(j.get("age", 0.0)) / maxf(0.25, float(j.get("dur", 1.0))), 0.0, 1.0)
		if jt < 0.22 and clips.has("JMP1"):
			return "JMP1"
		elif jt >= 0.80 and clips.has("JMP3"):
			return "JMP3"
		elif clips.has("JMP2"):
			return "JMP2"
	# EA XML COMING_OUT_OF_FACTORY: Titan/Mastodon BLDA / Orca TKFA on factory exit
	if actor.special.get("cnc4_coming_out", false):
		actor.special.erase("cnc4_coming_out")
		if actor.unit_id in ["C4GDI_TITAN", "C4GDI_MASTODON"] and clips.has("BLDA"):
			_cnc4_transition_clip = "BLDA"
			_cnc4_transition_reverse = false
		elif actor.unit_id == "C4GDI_ORCA" and clips.has("TKFA"):
			_cnc4_transition_clip = "TKFA"
			_cnc4_transition_reverse = false
	# Deploy stage 1 (MCV -> Building: GUX_Crawler*_DPLY / DPLY_T2 ONCE forward crouch/land)
	var dply_clip := "DPLY_T2" if (_cnc4_tech_tier >= 2 and clips.has("DPLY_T2")) else "DPLY"
	if float(actor.special.get("cnc4_deploying_left", 0.0)) > 0.0 and clips.has(dply_clip):
		_cnc4_transition_clip = dply_clip
		_cnc4_next_transition = ""
		_cnc4_transition_reverse = false
		return dply_clip
	# Repack stage 2 (Building -> MCV: GUX_Crawler*_DPLY / DPLY_T2 ONCE_BACKWARDS stand-up/liftoff)
	if actor.special.get("cnc4_repack_anim", false):
		actor.special.erase("cnc4_repack_anim")
		if clips.has(dply_clip):
			_cnc4_transition_clip = dply_clip
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = true
	# New shot pulse -> play full ATKA/B/C/ATKA2->ATKA3/ATKD/ATKG when stationary (never interrupt walk/flight cycle during move-and-fire).
	var atk_clip := "ATKA" if clips.has("ATKA") else ("ATKA1" if clips.has("ATKA1") else ("ATKD" if clips.has("ATKD") else ""))
	var atk_next := ""
	if actor.unit_id == "C4GDI_REFRACTOR" and clips.has("ATKA2"):
		atk_clip = "ATKA2"
		atk_next = "ATKA3" if clips.has("ATKA3") else ""
	elif actor.unit_id == "C4GDI_COMMANDO":
		var tgt_air := is_instance_valid(actor.attack_target) and (actor.attack_target is Unit) and (actor.attack_target as Unit).is_air_target()
		if tgt_air and clips.has("ATKD"):
			atk_clip = "ATKD"
		else:
			var cpool: Array[String] = []
			for ck in ["ATKA", "ATKB", "ATKC"]:
				if clips.has(ck): cpool.append(ck)
			if not cpool.is_empty():
				atk_clip = cpool[randi() % cpool.size()]
			elif clips.has("ATKG"):
				atk_clip = "ATKG"
	elif actor.unit_id in ["C4GDI_TITAN", "C4GDI_STRIKER"]:
		var apool: Array[String] = []
		for ck in ["ATKA", "ATKB", "ATKC"]:
			if clips.has(ck): apool.append(ck)
		if not apool.is_empty():
			atk_clip = apool[randi() % apool.size()]
	var fseq := int(actor.special.get("cnc4_fire_seq", 0))
	if fseq != _cnc4_fire_seq:
		_cnc4_fire_seq = fseq
		if actor.unit_id == "C4GDI_KODIAK":
			_mount_time = 0.0
			_mount_air = is_instance_valid(actor.attack_target) and actor.attack_target is Unit and (actor.attack_target as Unit).is_air_target()
		if not _cnc4_moved and not atk_clip.is_empty() and not (_cnc4_transition_clip in ["DPLY", "DPLY_T2", "BLDA", "TKFA"]):
			_cnc4_transition_clip = atk_clip
			_cnc4_next_transition = atk_next
			_cnc4_transition_reverse = false
			_cnc4_idle_variant = ""
			_cnc4_force_restart = true
	var playing_atka := _cnc4_transition_clip in ["ATKA", "ATKB", "ATKC", "ATKA1", "ATKA2", "ATKA3", "ATKD", "ATKE", "ATKG"]
	# EA GDIVehicleAF.xml PREATTACK_A: Refractor unfolds its 4 prism mirrors (ATKA1) while charging before discharge.
	if actor.unit_id == "C4GDI_REFRACTOR" and not _cnc4_moved and float(actor.special.get("cnc4_preattack", 0.0)) > 0.0 and clips.has("ATKA1") and not playing_atka and _cnc4_transition_clip.is_empty():
		return "ATKA1"
	var transition := _advance_transition(playing_atka)
	if not transition.is_empty(): return transition
	var really_damaged := actor.hp / maxf(1.0, actor.max_hp) <= 0.50
	# Movement & turning (with EA XML REALLYDAMAGED limp/damaged movement: RUND / MOVD, plus Crawler MCV T2/T3 turret-raised clips)
	if _cnc4_moved:
		_cnc4_idle_variant = ""
		if _cnc4_turn_dir != 0 and actor.unit_id in ["C4GDI_MASTODON", "C4GDI_ORCA"]:
			# Godot represents the SAGE high-speed turn condition with movement at cruise speed.
			if actor.velocity.length() >= actor.move_speed * 0.75:
				var high_turn := ("TRNLW" if _cnc4_turn_dir < 0 else "TRNRW") if actor.unit_id == "C4GDI_MASTODON" else ("TRN180L" if _cnc4_turn_dir < 0 else "TRN180R")
				if clips.has(high_turn):
					return high_turn
		if _cnc4_turn_dir < 0 and clips.has("TRNL") and actor.unit_id == "C4GDI_ORCA":
			return "TRNL"
		if _cnc4_turn_dir > 0 and clips.has("TRNR") and actor.unit_id == "C4GDI_ORCA":
			return "TRNR"
		if actor.unit_id == "C4GDI_MCV" and _cnc4_tech_tier >= 2:
			if really_damaged and clips.has("MOVD_T3"): return "MOVD_T3"
			if clips.has("MOVA_T3"): return "MOVA_T3"
		elif actor.unit_id == "C4GDI_MCV_DEF" and _cnc4_tech_tier >= 2:
			if clips.has("MOVA_T2"): return "MOVA_T2"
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
	elif _cnc4_turn_dir < 0:
		if actor.unit_id == "C4GDI_MCV_DEF" and _cnc4_tech_tier >= 2 and clips.has("TRNL_T2"):
			_cnc4_idle_variant = ""
			return "TRNL_T2"
		if clips.has("TRNL"):
			_cnc4_idle_variant = ""
			return "TRNL"
	elif _cnc4_turn_dir > 0:
		if actor.unit_id == "C4GDI_MCV_DEF" and _cnc4_tech_tier >= 2 and clips.has("TRNR_T2"):
			_cnc4_idle_variant = ""
			return "TRNR_T2"
		if clips.has("TRNR"):
			_cnc4_idle_variant = ""
			return "TRNR"

	# Damaged idle (Orca / Support Crawler AIDD)
	if really_damaged and clips.has("AIDD"):
		return "AIDD"

	# Crawler MCV T2/T3 raised-turret idle (EA GDICrawlerBVehicle IDLA_T3 / GDICrawlerAVehicle IDLA_T2)
	if actor.unit_id == "C4GDI_MCV" and _cnc4_tech_tier >= 2 and clips.has("IDLA_T3"):
		return "IDLA_T3"
	if actor.unit_id == "C4GDI_MCV_DEF" and _cnc4_tech_tier >= 2 and clips.has("IDLA_T2"):
		return "IDLA_T2"

	return _idle_clip()

func _setup_faction_visuals() -> void:
	var uid := actor.unit_id
	_is_charge_unit = uid in ["C4GDI_TITAN", "C4GDI_REFRACTOR", "C4GDI_LANCER", "C4GDI_PALADIN", "C4GDI_THUNDERHEAD", "C4GDI_STRIKER"]
	_is_thruster_unit = uid in THRUSTER_UNITS
	_is_heavy_hover = uid in HEAVY_HOVER
	_is_mcv_def = uid == "C4GDI_MCV_DEF"
	_is_footstep_walker = uid in ["C4GDI_MASTODON", "C4GDI_JUGGERNAUT"]
	if uid in ["C4GDI_MAMMOTH", "C4GDI_MCV_DEF", "C4GDI_RHINO"]:
		_dust_mode = 2
	elif uid in ["C4GDI_HUNTER", "C4GDI_BULLDOG", "C4GDI_SHOCKWAVE", "C4GDI_ARMADILLO", "C4GDI_REFRACTOR", "C4GDI_SHEPPARD", "C4GDI_SPARTAN", "C4GDI_STRIKER"]:
		_dust_mode = 1
	elif uid in ["C4GDI_TROOPER", "C4GDI_CAPTAIN", "C4GDI_DEFENDER", "C4GDI_ENFORCER", "C4GDI_RAIDER"]:
		_dust_mode = 3
	else:
		_dust_mode = 0
	_charge_bone = "FXWEAPON01"
	if not bone_indices.has(_charge_bone):
		for cb in ["FX_WEAPON_01", "FXWEAPON", "FX_WEAPON01", "INVISBONE01"]:
			if bone_indices.has(cb):
				_charge_bone = cb
				break
	_charge_bone_idx = int(bone_indices.get(_charge_bone, 0))
	# EA PREATTACK native 3D muzzle charge orb + 3D blue point light inside hull 3D space
	if _is_charge_unit:
		_cnc4_charge_orb = MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 5.5
		sph.height = 11.0
		_cnc4_charge_orb.mesh = sph
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.albedo_color = Color(0.35, 0.78, 1.0, 0.92)
		_cnc4_charge_orb.material_override = cmat
		_cnc4_charge_orb.visible = false
		hull.add_child(_cnc4_charge_orb)
		_cnc4_charge_light = OmniLight3D.new()
		_cnc4_charge_light.omni_range = 110.0
		_cnc4_charge_light.light_color = Color(0.28, 0.68, 1.0)
		_cnc4_charge_light.visible = false
		hull.add_child(_cnc4_charge_light)
	# Native 3D ability dynamic point light (illuminates real PBR hull during active Q skills)
	_cnc4_ability_light = OmniLight3D.new()
	_cnc4_ability_light.omni_range = 145.0
	_cnc4_ability_light.light_color = Color(0.32, 0.90, 1.0)
	_cnc4_ability_light.light_energy = 0.0
	_cnc4_ability_light.visible = false
	_cnc4_ability_light.position = Vector3(12.0, 26.0, 0.0)
	hull.add_child(_cnc4_ability_light)
	# Native 3D Fresnel holographic energy shield dome (shared mesh; supports passive, Personal Shields, Crystal Shield, Stasis & Mirror Coat on all C&C4 units)
	_attach_cnc4_unit_shield()
	sync_cnc4_tech_tier(Cnc4Progression.unit_visual_tier(actor))

func _tick_faction_animation(step_dt: float) -> void:
	var want_tier := Cnc4Progression.unit_visual_tier(actor)
	if want_tier != _cnc4_tech_tier:
		sync_cnc4_tech_tier(want_tier)
	var s := actor.special
	var s_empty := s.is_empty()
	if not s_empty:
		var rec := float(s.get("cnc4_recoil", 0.0))
		if rec > 0.0: s["cnc4_recoil"] = maxf(0.0, rec - step_dt * 3.8)
	# EA PREATTACK_A: 泰坦/折射棱镜/枪骑兵/圣骑士/雷头/打击者开火前炮口 3D 蓄力能量球+3D 蓝光+粒子
	if _is_charge_unit:
		var titan_charging := false
		var pre_left := 0.0 if s_empty else float(s.get("cnc4_preattack", 0.0))
		if (pre_left > 0.0 or (actor._cd_timer > 0.0 and actor._cd_timer <= 0.75)) and AlliedAbilities.alive(actor.attack_target):
			var rng := float(actor.weapon.get("range", 370.0)) + 40.0
			if actor.global_position.distance_squared_to(actor.attack_target.global_position) <= rng * rng:
				titan_charging = true
				Cnc4GdiFx.tick_titan_chargeup(actor, bone_world(_charge_bone), _animation_delta)
				if actor.unit_id == "C4GDI_TITAN" and Cnc4Progression.titan_dual_laser_unlocked(actor) and bone_indices.has("FXWEAPON02"):
					Cnc4GdiFx.tick_titan_chargeup(actor, bone_world("FXWEAPON02"), _animation_delta)
		if _cnc4_charge_orb != null:
			if _cnc4_charge_orb.visible != titan_charging:
				_cnc4_charge_orb.visible = titan_charging
			if _cnc4_charge_light != null and _cnc4_charge_light.visible != titan_charging:
				_cnc4_charge_light.visible = titan_charging
			if titan_charging:
				var charge_k := clampf(1.0 - pre_left / maxf(0.1, float(s.get("cnc4_preattack_total", 0.65))), 0.0, 1.0) if pre_left > 0.0 else clampf(1.0 - actor._cd_timer / 0.75, 0.0, 1.0)
				var w_pos := rig.get_bone_global_pose(_charge_bone_idx).origin
				_cnc4_charge_orb.position = w_pos
				var pulse := (0.45 + 1.05 * charge_k) * (1.0 + 0.16 * sin(_cnc4_flow_time * 28.0))
				_cnc4_charge_orb.scale = Vector3.ONE * pulse
				if _cnc4_charge_light != null:
					_cnc4_charge_light.position = w_pos
					_cnc4_charge_light.light_energy = 1.8 + 4.0 * charge_k
	# EA MOVING: 全部 16 个轮式/履带/冲刺步兵移动扬尘 + 重型步行机甲脚步震尘
	if _cnc4_moved:
		if _dust_mode == 2:
			Cnc4GdiFx.tick_wheel_dust(actor, _animation_delta, true)
		elif _dust_mode == 1:
			Cnc4GdiFx.tick_wheel_dust(actor, _animation_delta, false)
		elif _dust_mode == 3 and not s_empty and s.has("cnc4_ab") and Cnc4GdiAbilities.is_active(actor, "allied_cnc4_sprint"):
			Cnc4GdiFx.tick_wheel_dust(actor, _animation_delta, false)
		if _is_footstep_walker:
			Cnc4GdiFx.tick_walker_footsteps(actor, _animation_delta)
	# EA GDIAircraft* / GDICrawlerC / GDIVehicleAK / GDIVehicleAJ: 喷口尾焰与悬停下洗尘
	if _is_thruster_unit:
		Cnc4GdiFx.tick_hover_and_thruster_fx(actor, _animation_delta, _cnc4_exhaust_world_points(), _is_heavy_hover, _cnc4_moved)
	_update_cnc4_ability_3d_fx(_animation_delta)

func death_variant(unit: Unit):
	var model = self
	if unit.unit_id in ["C4GDI_MASTODON", "C4GDI_ARCHANGEL"]:
		# The retail death model has its own hierarchy and mesh bindings.
		var death_model = preload("res://scripts/render/native_unit_model.gd").new_for_data(unit.data)
		death_model.actor = unit
		death_model._build("death_")
		unit.add_child(death_model)
		death_model.hull.rotation.y = model.hull.rotation.y
		model.queue_free()
		model = death_model
	return model

func _sample_mounts(step: float) -> void:
	if actor.unit_id == "C4GDI_KODIAK" and _mount_time < 2.0:
		_mount_time += step
		var keys := ["ATTACHFRONTAA_ATKA", "ATTACHLEFTAA_ATKA", "ATTACHBACKAA_ATKA"] if _mount_air else ["ATTACHGUN01_ATKA", "ATTACHGUN02_ATKB", "ATTACHGUN03_ATKC"]
		for key in keys:
			var recoil: Dictionary = clips[key]
			if _mount_time * float(recoil.fps) < float(recoil.frames):
				_sample_channels(recoil, _mount_time * float(recoil.fps))

func _sample_chassis(_step: float) -> void:
	if _is_cnc4:
		var rec := float(actor.special.get("cnc4_recoil", 0.0))
		if rec > 0.0:
			var recoil_bones := ["BARREL"]
			match actor.unit_id:
				"C4GDI_TITAN":
					var twin_on := Cnc4Progression.titan_dual_laser_unlocked(actor)
					recoil_bones = ["VF_CANN3", "VF_CANN5"] if twin_on else ["VF_CANN3"]
				"C4GDI_BULLDOG": recoil_bones = ["GA_GUN"]
				"C4GDI_STRIKER": recoil_bones = ["GAD_GUN"]
				"C4GDI_SHOCKWAVE": recoil_bones = ["GP_BARREL"]
				"C4GDI_MAMMOTH": recoil_bones = ["RECOILA01", "RECOILA02"]
				"C4GDI_MASTODON": recoil_bones = ["T1_CANNON01", "T1_CANNON02"]
				"C4GDI_MCV": recoil_bones = ["T3_CANNON01", "T3_CANNON02"]
				"C4GDI_WOLF": recoil_bones = ["FXMUZZLE01", "FXMUZZLE02"]
				"C4GDI_TALON": recoil_bones = ["GAC_PITCH"]
			for bkey in recoil_bones:
				if bone_indices.has(bkey):
					var bi: int = bone_indices[bkey]
					rig.set_bone_pose_position(bi, rig.get_bone_pose_position(bi) + rests[bi].basis * Vector3(-rec * 4.2, 0.0, 0.0))
		if actor.unit_id in ["C4GDI_HUNTER", "C4GDI_BULLDOG"]:
			# Hunter/Bulldog chassis faces +X, up is +Y, left-right wheel axle is +Z (Vector3.BACK).
			# Negative angle around +Z rolls the top of each tire forward toward +X.
			var max_w := 9 if actor.unit_id == "C4GDI_HUNTER" else 5
			for wi in range(1, max_w):
				var wkey := "TIRE%02d" % wi
				if bone_indices.has(wkey):
					var widx: int = bone_indices[wkey]
					var steer := Quaternion(Vector3.UP, _cnc4_steer_angle) if wi <= 2 else Quaternion.IDENTITY
					var roll := Quaternion(Vector3.BACK, -_cnc4_wheel_angle)
					if _rest_quats.size() != rests.size():
						_ensure_rest_quats()
					rig.set_bone_pose_rotation(widx, (_rest_quats[widx] * steer * roll).normalized())
		elif actor.unit_id == "C4GDI_SHOCKWAVE":
			rig.force_update_all_bone_transforms()
			for wkey in ["GP_TYRE_01", "GP_TYRE_02", "GP_TYRE_03", "GP_TYRE_04"]:
				if bone_indices.has(wkey):
					var widx: int = bone_indices[wkey]
					var pidx := rig.get_bone_parent(widx)
					var prot := rig.get_bone_global_pose(pidx).basis.get_rotation_quaternion() if pidx >= 0 else Quaternion.IDENTITY
					var local_axle := (prot.inverse() * Vector3.BACK).normalized()
					rig.set_bone_pose_rotation(widx, (Quaternion(local_axle, -_cnc4_wheel_angle * 0.85) * rig.get_bone_pose_rotation(widx)).normalized())
		elif actor.unit_id == "C4GDI_MCV_DEF":
			# Defense Crawler tires sit under rotated tread parents; map chassis +Z axle into each tire's parent space.
			rig.force_update_all_bone_transforms()
			for side_p in ["TIREL", "TIRER"]:
				for wi in range(1, 5):
					var wkey := "%s%02d" % [side_p, wi]
					if bone_indices.has(wkey):
						var widx: int = bone_indices[wkey]
						var pidx := rig.get_bone_parent(widx)
						var prot := rig.get_bone_global_pose(pidx).basis.get_rotation_quaternion() if pidx >= 0 else Quaternion.IDENTITY
						var local_axle := (prot.inverse() * Vector3.BACK).normalized()
						rig.set_bone_pose_rotation(widx, (Quaternion(local_axle, -_cnc4_wheel_angle * 0.72) * rig.get_bone_pose_rotation(widx)).normalized())
		if not fire_lights.is_empty():
			var mf := float(actor.special.get("cnc4_muzzle_flash", 0.0))
			var fl := fire_lights[0]
			fl.visible = mf > 0.01
			fl.light_energy = 4.2 * clampf(mf / 0.22, 0.0, 1.0) if fl.visible else 0.0
			if fl.visible:
				var last_b := int(actor.special.get("cnc4_last_barrel", actor.special.get("cnc4_barrel", 0)))
				fl.position = _cnc4_muzzle_local_pos(last_b) + Vector3.UP * 8.0
func sync_cnc4_tech_tier(tier: int) -> void:
	var prev_tier := _cnc4_tech_tier
	_cnc4_tech_tier = clampi(tier, 1, 3)
	for entry in _cnc4_mesh_entries:
		var node: MeshInstance3D = entry.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var m_tier: int = int(entry.get("tier", 1))
		var m_name: String = str(entry.get("name", ""))
		if actor.unit_id in ["C4GDI_ARMADILLO", "C4GDI_RHINO"] and m_name.get_slice(".", 1) in ["UPG_SHIELD_FX", "GUL_VEHICLEM_UPG", "GUL_VEHICLEAG_UPG"]:
			node.visible = Cnc4Progression.Commander.has_upgrade(actor._battle_world(), actor.side, "Upgrade_GDIDefenseDozerBlades")
		elif actor.unit_id == "C4GDI_REFRACTOR" and m_name.ends_with(".REFRACTION_ARMOR"):
			node.visible = Cnc4Progression.Commander.has_upgrade(actor._battle_world(),actor.side,"Upgrade_RefractionArmor")
		elif actor.unit_id == "C4GDI_REFRACTOR" and m_name.ends_with(".GUL_VEHICLEAF_UPG"):
			node.visible = bool(actor.special.get("cnc4_crate_upgrade",false))
		elif "BEFOREUPGRADE" in m_name:
			node.visible = _cnc4_tech_tier < 2
		elif "FXMUZZLE" in m_name:
			node.visible = false
		else:
			node.visible = m_tier <= _cnc4_tech_tier
	# EA GDICrawlerBVehicle: play one-shot T1->T2 turret-rising transition when upgraded live on the battlefield.
	if actor.unit_id == "C4GDI_MCV" and _cnc4_pose_valid and prev_tier < 2 and _cnc4_tech_tier >= 2 and _cnc4_transition_clip.is_empty():
		var rise_clip := "MOVA_T2" if _cnc4_moved else "IDLA_T2"
		if clips.has(rise_clip):
			_cnc4_transition_clip = rise_clip
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = false
			_cnc4_force_restart = true
	if viewport != null:
		Ra3World3DStage.request_actor_capture(actor, viewport)

func _cnc4_muzzle_local_pos(barrel_idx := -1) -> Vector3:
	var raw_b := Cnc4GdiFx.launch_index(actor, actor.attack_target) if barrel_idx < 0 else barrel_idx
	if actor.unit_id == "C4GDI_MCV_DEF" and bone_indices.has("TURRET"):
		var b2 := raw_b % 2
		# GUX_CrawlerA_SKN has no FXCannon* child bones; project twin barrels from the TURRET bone.
		var tur_xf := rig.get_bone_global_pose(int(bone_indices["TURRET"]))
		return tur_xf * Vector3(14.0, 9.0, -5.0 if b2 == 0 else 5.0)
	var bname := _cnc4_muzzle_bone_name(raw_b)
	var bone: int = bone_indices.get(bname, -1)
	return rig.get_bone_global_pose(bone).origin if bone >= 0 else Vector3.ZERO

func _cnc4_muzzle_bone_name(barrel_override := -1) -> String:
	var raw_b := Cnc4GdiFx.launch_index(actor, actor.attack_target) if barrel_override < 0 else barrel_override
	var b := raw_b % 2
	match actor.unit_id:
		"C4GDI_KODIAK":
			return "ATTACHGUN01_FXMUZZLE%02d" % (1+int(actor.special.get("cnc4_port",0))%3)
		"C4GDI_TITAN":
			var k := ("FXWEAPON01" if b == 0 else "FXWEAPON02") if Cnc4Progression.titan_dual_laser_unlocked(actor) else "FXWEAPON01"
			if bone_indices.has(k): return k
		"C4GDI_COMMANDO":
			# EA GDICommandoA.xml: Primary Slot 2 launcher (GDICommandoALauncher) is permanently on FXWEAPON01;
			# paired ground cannon (GDICommandoCannonWeapon, Slot 1) fires separately from FXWEAPON02.
			if bone_indices.has("FXWEAPON01"): return "FXWEAPON01"
		"C4GDI_ORCA", "C4GDI_MAMMOTH":
			var k := "FXWEAPON01" if b == 0 else "FXWEAPON02"
			if bone_indices.has(k): return k
		"C4GDI_MCV":
			var tgt_air := _cnc4_tech_tier >= 3 and is_instance_valid(actor.attack_target) and (actor.attack_target is Unit) and (actor.attack_target as Unit).is_air_target()
			if tgt_air:
				var k_aa := "FXAA01" if b == 0 else "FXAA02"
				if bone_indices.has(k_aa): return k_aa
			var k := "T3_CANNON01" if b == 0 else "T3_CANNON02"
			if bone_indices.has(k): return k
		"C4GDI_MCV_SUP", "C4GDI_JUGGERNAUT":
			var ports: Array = Cnc4GdiFx.BONES[actor.unit_id]
			var k: String = ports[raw_b % ports.size()]
			if bone_indices.has(k): return k
		"C4GDI_TALON", "C4GDI_SANDSTORM":
			var k := "ROCKETLAUNCH01" if b == 0 else "ROCKETLAUNCH02"
			if bone_indices.has(k): return k
		"C4GDI_WOLF":
			var k := "FXMUZZLE01" if b == 0 else "FXMUZZLE02"
			if bone_indices.has(k): return k
		"C4GDI_MASTODON":
			var k := "T1_CANNON01" if b == 0 else "T1_CANNON02"
			if bone_indices.has(k): return k
		"C4GDI_BULLDOG":
			if bone_indices.has("FXBONE01"): return "FXBONE01"
		"C4GDI_STRIKER", "C4GDI_REFRACTOR":
			if bone_indices.has("FXWEAPON01"): return "FXWEAPON01"
		"C4GDI_SHOCKWAVE":
			if bone_indices.has("FXWEAPON"): return "FXWEAPON"
		"C4GDI_HUNTER":
			if bone_indices.has("BARREL"): return "BARREL"
	var mapped: Array = Cnc4GdiFx.BONES.get(actor.unit_id, [])
	if not mapped.is_empty():
		var mk: String = str(mapped[posmod(raw_b, mapped.size())])
		if bone_indices.has(mk): return mk
	for cand in ["FXWEAPON", "FX_WEAPON01", "FX_WEAPON_01", "B_WEAPONA_FX", "FXWEAPON01", "FXBONE01", "ROCKETLAUNCH01", "FXMUZZLE01", "T1_CANNON01", "FX_MUZZLE01", "T3_CANNON01", "FXCANNON01", "FXTURRETTOP01", "T2_TURRET02"]:
		if bone_indices.has(cand): return cand
	return ""

func _movement_speed(name: String) -> float:
	var target_spd := 1.0
	if name in ["DPLY", "DPLY_T2"] and actor.unit_id == "C4GDI_MCV_SUP" and _cnc4_transition_reverse:
		target_spd = 0.72
	elif name in ["TRNLW", "TRNRW"]:
		target_spd = 1.8
	elif name in ["RUNA", "RUNB", "RUNC", "RUND", "MOVA", "MOVA_T2", "MOVA_T3", "MOVD", "MOVD_T2", "MOVD_T3"] and clips.has(name):
		var ea_dist := 0.0
		match actor.unit_id:
			"C4GDI_TITAN": ea_dist = 76.0 if name == "RUND" else 72.0
			"C4GDI_TALON": ea_dist = 60.0
			"C4GDI_STRIKER": ea_dist = 62.0
			"C4GDI_MASTODON": ea_dist = 96.0
			"C4GDI_MCV": ea_dist = 150.0 if name in ["MOVD", "MOVD_T2", "MOVD_T3"] else 300.0
			"C4GDI_MCV_DEF": ea_dist = 80.0
		if ea_dist > 0.0:
			var cdata: Dictionary = clips[name]
			var cycle_sec := maxf(0.1, float(cdata.get("frames", 30)) / maxf(1.0, float(cdata.get("fps", 30.0))))
			# Use smooth native-second speed (never 15Hz single-frame displacement) and integrate clip_time monotonically.
			var cur_spd := actor.velocity.length() * maxf(1.0, Engine.time_scale / maxf(0.001, GM.fast_forward))
			if cur_spd > 1.0:
				target_spd = clampf((cur_spd * cycle_sec) / (ea_dist * 0.85), 0.70, 1.55)
	return target_spd

func _hide_faction_visuals() -> void:
	if _cnc4_charge_orb != null:
		_cnc4_charge_orb.visible = false
	if _cnc4_charge_light != null:
		_cnc4_charge_light.visible = false
	if _cnc4_shield_mesh != null:
		_cnc4_shield_mesh.visible = false
	if _cnc4_ability_light != null:
		_cnc4_ability_light.visible = false

func _configure_model() -> void:
	folder = str(actor.data.cnc4_model)
	_use_rest_basis = true
	_has_trails = actor.unit_id in ["C4GDI_ORCA", "C4GDI_FIREHAWK", "C4GDI_HAMMERHEAD", "C4GDI_HURRICANE", "C4GDI_PALADIN"]
	_bank_on_turn = actor.unit_id == "C4GDI_ORCA"
	_extra_turrets = actor.unit_id == "C4GDI_KODIAK"
	_hold_tier_pose = actor.unit_id == "C4GDI_MCV"
	if actor.unit_id == "C4GDI_TROOPER":
		_attack_blend = 0.28
		_idle_blend = 0.18
	if _bank_on_turn: _turn_blend = 0.42

func _prepare_pack(cache_key: String, file_prefix: String) -> void:
	if actor.unit_id == "C4GDI_KODIAK" and file_prefix.is_empty():
		preload("res://scripts/units/cnc4_visual_layers.gd").kodiak(folder, resources[cache_key].skin, resources[cache_key].clips)
	if actor.unit_id == "C4GDI_ARCHANGEL" and file_prefix == "death_":
		resources[cache_key].skin = AssetIO.load_json(folder + "dying.json")

func _adjust_turrets() -> void:
	for key in ["B_TURRET06","B_TURRET07","GAP_LASER_02_TURRET","GAP_LASER_03_TURRET","GAP_LASER_04_TURRET","GAP_LASER_05_TURRET"]:
		if bone_indices.has(key) and not turret_bones.has(int(bone_indices[key])): turret_bones.append(int(bone_indices[key]))
	if actor.unit_id in ["C4GDI_MCV_DEF", "C4GDI_FIREHAWK"]:
		# EA GDICrawlerAVehicle.xml: POTENTIAL_WEAPON only while mobile; GDIAircraftH.xml: WeaponSlotHardpoint only (GM_Turret is fixed).
		turret_bones.clear()
	elif _is_cnc4 and bone_indices.has("T3_CANNONBULK") and bone_indices.has("T2_TURRET"):
		# EA GDICrawlerBVehicle: T2_Turret is the static base ring; only T3_CANNONBULK / turret02 rotate.
		turret_bones.erase(int(bone_indices["T2_TURRET"]))

func _setup_lights() -> void:
	if _has_trails:
		contrail_texture = load("res://assets/cnc4/gdi/fx/FXMissileStreak.png")
	if not actor.weapon.is_empty() or actor.unit_id in ["C4GDI_MCV", "C4GDI_MCV_SUP"]:
		var flash := OmniLight3D.new()
		flash.omni_range = 135.0
		flash.visible = false
		var wfx := str(actor.weapon.get("cnc4_fx", ""))
		var is_blue_flash := wfx in ["titan_laser", "striker_laser", "refractor_laser", "sonic_blast", "sonic_heavy", "trooper_cannon", "heavy_cannon", "commando_cannon", "rail_rifle", "repair_beam"] or actor.unit_id in ["C4GDI_TITAN", "C4GDI_TROOPER", "C4GDI_STRIKER", "C4GDI_SHOCKWAVE", "C4GDI_MASTODON", "C4GDI_REFRACTOR", "C4GDI_LANCER", "C4GDI_RAIDER", "C4GDI_CAPTAIN", "C4GDI_PALADIN", "C4GDI_CONDUCTOR", "C4GDI_THUNDERHEAD"]
		flash.light_color = Color(0.45, 0.82, 1.0) if is_blue_flash else Color(1.0, 0.78, 0.36)
		hull.add_child(flash)
		fire_lights.append(flash)

func _adjust_lift(lift: float) -> float:
	if actor.unit_id == "C4GDI_MCV_SUP":
		if actor.special.has("cnc4_deploying_left"):
			var tot := maxf(0.1, float(actor.special.get("cnc4_deploying_total", 0.95)))
			lift *= clampf(float(actor.special.get("cnc4_deploying_left", 0.0)) / tot, 0.0, 1.0)
		elif _cnc4_transition_clip == "DPLY" and _cnc4_transition_reverse:
			lift *= clampf(clip_time / maxf(0.1, _cnc4_clip_duration("DPLY")), 0.0, 1.0)
	return lift
