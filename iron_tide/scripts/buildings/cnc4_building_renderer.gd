extends Cnc4BuildingModel

const GdiRules = preload("res://scripts/render/cnc4_building_rules.gd")

func _is_crawler() -> bool:
	return actor != null and GdiRules.crawler(actor.building_id)

func _flash_color() -> Color:
	var b_wfx := str(actor.weapon.get("cnc4_fx", "")) if actor.weapon is Dictionary else ""
	var b_blue := b_wfx in ["titan_laser", "striker_laser", "refractor_laser", "guardian_cannon", "sonic_blast", "sonic_heavy"] or actor.building_id in ["C4GDI_FOCUS", "C4GDI_GUARDIAN", "C4GDI_CRAWLER"]
	return Color(0.45, 0.84, 1.0) if b_blue else Color(1.0, 0.78, 0.38)

func _attach_shield_dome() -> void:
	var smesh := shared_shield_mesh()
	if smesh == null:
		return
	shield_mat = ShaderMaterial.new()
	shield_mat.shader = CNC4_SHIELD_SHADER
	shield_mat.set_shader_parameter("env_tex", load_mip_texture("res://assets/cnc4/gdi/fx3d/FXAbaloneEnv3.png"))
	shield_mat.set_shader_parameter("shield_tex", load_mip_texture("res://assets/cnc4/gdi/fx3d/FXShieldBlue.png"))
	shield_mat.set_shader_parameter("tint", Color(0.32, 0.78, 1.0, 1.0))
	shield_mat.set_shader_parameter("ground_clip_y", -0.5)
	shield_mesh_node = MeshInstance3D.new()
	shield_mesh_node.mesh = smesh
	shield_mesh_node.material_override = shield_mat
	shield_mesh_node.scale = Vector3(0.50, 0.44, 0.46)
	shield_mesh_node.position = Vector3(0.0, 12.0, 0.0)
	shield_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.add_child(shield_mesh_node)

func _initial_tier() -> int:
	return GdiRules.initial_tier(actor, _is_crawler())

func _setup_defenses() -> void:
	_attach_shield_dome()

func _idle_clip_name() -> String:
	if _is_crawler():
		if _tech_tier >= 2:
			var prefix := "UT%d_" % mini(3, _tech_tier)
			var primary := prefix + "IDLA"
			var alt := prefix + ("AIDB" if actor.building_id == "C4GDI_CRAWLER_SUP" else "IDLB")
			if clips.has(primary) and clips.has(alt):
				if _clip_name == primary or _clip_name == alt:
					var playing: Dictionary = clips[_clip_name]
					if _clip_time * float(playing.fps) < maxf(1.0, float(playing.frames) - 1.0):
						return _clip_name
					_clip_time = 0.0
				var alternate_weight := 0.20 if actor.building_id == "C4GDI_CRAWLER" else 0.50
				return alt if randf() < alternate_weight else primary
			if clips.has(primary):
				return primary
	return super._idle_clip_name()

func _ea_unpack_duration(dc: String) -> float:
	# EA GlobalDefines.xml & GDIStructureC/D.xml exact UnpackTime values
	if actor != null:
		match actor.building_id:
			"C4GDI_GUARDIAN": return 1.50
			"C4GDI_MISSILE": return 1.00
			"C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF": return 2.00
			"C4GDI_CRAWLER_SUP": return 1.50
	return super._ea_unpack_duration(dc)

func trigger_orbital_drop(crawler_class := "offense") -> float:
	var dc := _deploy_clip_name()
	_drop_class = crawler_class
	_drop_duration = Cnc4DropPod3D.DROP_SECONDS
	_drop_left = _drop_duration
	_buildup_duration = _ea_unpack_duration(dc) if not dc.is_empty() else 1.5
	_buildup_left = _buildup_duration
	_repack_left = 0.0
	_door_left = 0.0
	_door_stage = 0
	_clip_name = ""
	_sync_ground_clip()
	if not dc.is_empty():
		_switch_clip(dc, 0.0)
	_sample(0.0)
	sync_pose()
	if viewport != null:
		Ra3World3DStage.request_actor_capture(actor, viewport)
	return _drop_duration + _buildup_duration

func trigger_repack() -> float:
	# EA XML GDICrawler*Structure -> Vehicle: CRAWLER_TRANSITION_1 plays GSX_Crawler*_UT1 ONCE_BACKWARDS
	var dc := _deploy_clip_name()
	if dc.is_empty():
		return 0.0
	_drop_left = 0.0
	_repack_duration = 1.15 if actor != null and actor.building_id == "C4GDI_CRAWLER_SUP" else 1.45
	_repack_left = _repack_duration
	_buildup_left = 0.0
	_door_left = 0.0
	_door_stage = 0
	_clip_name = ""
	_sync_ground_clip()
	_switch_clip(dc, 0.0)
	_sample(0.0)
	sync_pose()
	if viewport != null:
		Ra3World3DStage.request_actor_capture(actor, viewport)
	return _repack_duration

func _muzzle_pool() -> Array[int]:
	var pool: Array[int] = muzzle_bones
	if actor != null and actor.building_id == "C4GDI_CRAWLER" and _tech_tier >= 3 and not aa_muzzle_bones.is_empty():
		if is_instance_valid(actor.attack_target) and actor.attack_target is Unit and (actor.attack_target as Unit).is_air_target():
			pool = aa_muzzle_bones
	elif actor != null and actor.building_id == "C4GDI_CRAWLER_DEF" and _tech_tier < 3 and muzzle_bones.size() > 2:
		# EA GDICrawlerAStructure.xml: T2 has front turret01 (FXCannon01/02) only; T3 unlocks rear turret02 (FXCannon03/04).
		pool = muzzle_bones.slice(0, 2)
	return pool

func _cnc4_bone_world_entry(pt: Vector3, in_3d_stage: bool) -> Dictionary:
	if in_3d_stage:
		# 3D 舞台按建筑真实朝向将模型局部坐标直接换算为 2D 世界偏移与 3D 高度，避免经由等距正交投影受镜头旋转偏移。
		var scaled := pt * model_scale
		var world_xz := Vector2(scaled.x, scaled.z).rotated(_world_angle) * 1.5
		return {"pos": actor.global_position + world_xz, "lift": maxf(0.0, scaled.y * 1.5)}
	return {"pos": actor.global_position + RA2Art.art_dir(draw_rect.position + project(hull.transform * pt)), "lift": 0.0}

func _cnc4_damage_world_pos() -> Vector2:
	var pts := _cnc4_damage_points(false)
	return pts[0].pos if not pts.is_empty() else actor.global_position

func _cnc4_damage_points(in_3d_stage := false) -> Array[Dictionary]:
	var pts: Array[Dictionary] = []
	if rig != null:
		# 对照 EA XML：优先收集多处受损挂点（FXDamage01/02、离子炮 GSJ_Disc01/03、炮塔 Pitch/Turret）
		for bk in ["FXDAMAGE01", "FXDAMAGE02", "GSJ_DISC01", "GSJ_DISC03", "PITCH", "T3_CANNONBULK", "T2_TURRET", "TURRET01", "TURRET02", "TURRET"]:
			if bone_indices.has(bk):
				var pt := rig.get_bone_global_pose(int(bone_indices[bk])).origin
				pts.append(_cnc4_bone_world_entry(pt, in_3d_stage))
				if pts.size() >= 2:
					break
	if pts.is_empty():
		var r := float(actor.radius)
		var base_lift := maxf(10.0, r * 0.45) if in_3d_stage else 0.0
		pts.append({"pos": actor.global_position + Vector2(-r * 0.24, -r * 0.14).rotated(_world_angle), "lift": base_lift})
		pts.append({"pos": actor.global_position + Vector2(r * 0.26, r * 0.16).rotated(_world_angle), "lift": base_lift * 0.72})
	elif pts.size() == 1 and (_is_crawler() or float(actor.radius) >= 34.0):
		var r2 := float(actor.radius)
		var sec_lift := maxf(8.0, float(pts[0].lift) * 0.75) if in_3d_stage else 0.0
		pts.append({"pos": actor.global_position + Vector2(r2 * 0.30, -r2 * 0.18).rotated(_world_angle), "lift": sec_lift})
	return pts

func _cnc4_exhaust_world_points() -> Array:
	var pts: Array = []
	if rig == null:
		return pts
	for bk in ["FXEXHAUST01", "FXEXHAUST02", "FXEXHAUST03", "FXEXHAUST04"]:
		if bone_indices.has(bk):
			var pt := rig.get_bone_global_pose(int(bone_indices[bk])).origin
			pts.append(actor.global_position + RA2Art.art_dir(draw_rect.position + project(hull.transform * pt)))
	return pts

func _land_effect() -> void:
	GdiRules.land(actor.global_position, _drop_class)

func _buildup_effect(step: float) -> void:
	if actor.building_id == "C4GDI_CRAWLER_DEF" and _buildup_left > _buildup_duration * 0.35:
		var bacc := float(actor.special.get("_cnc4_burrow_acc", 0.35)) + step
		if bacc >= 0.35:
			actor.special["_cnc4_burrow_acc"] = 0.0
			GdiRules.burrow_dust(actor.global_position, actor.radius)
		else:
			actor.special["_cnc4_burrow_acc"] = bacc

func _production_effect(step: float, producing: bool) -> void:
	if producing and _drop_left <= 0.0 and _buildup_left <= 0.0 and _repack_left <= 0.0 and _is_crawler():
		GdiRules.build_effect(actor, step)
	if _drop_left <= 0.0 and _buildup_left <= 0.0 and _repack_left <= 0.0 and not actor.under_construction:
		GdiRules.tick_building_ambient(actor, step, _cnc4_exhaust_world_points())

func _sync_shield() -> void:
	if shield_mesh_node != null and shield_mat != null:
		var sf := GdiRules.shield_fraction(actor)
		var stasis_on := float(actor.special.get("cnc4_stasis_left", 0.0)) > 0.0
		var enh_on := float(actor.special.get("cnc4_enhanced_left", 0.0)) > 0.0
		var temp_sh_on := float(actor.special.get("cnc4_temp_shield", 0.0)) > 0.0
		var ready_sh := _drop_left <= 0.0 and _buildup_left <= 0.0 and _repack_left <= 0.0 and not actor.under_construction
		var show_sh := ready_sh and (sf > 0.01 or stasis_on or enh_on or temp_sh_on)
		shield_mesh_node.visible = show_sh
		if show_sh:
			var st_ab: Dictionary = actor.special.get("cnc4_ab", {})
			var hf := clampf(float(st_ab.get("shield_flash", 0.0)) / 0.35, 0.0, 1.0)
			var sh_tint := Color(0.32, 0.78, 1.0, 1.0)
			var sh_alpha := lerpf(0.38, 0.78, sf)
			if stasis_on:
				sh_tint = Color(0.22, 0.94, 1.0, 1.0)
				sh_alpha = 0.56 + 0.10 * sin(_flow_time * 5.0)
			elif temp_sh_on and sf <= 0.01:
				sh_tint = Color(0.28, 0.86, 1.0, 1.0)
				sh_alpha = 0.48 + 0.08 * sin(_flow_time * 6.0)
			elif enh_on and sf <= 0.01:
				sh_tint = Color(1.0, 0.78, 0.28, 1.0)
				sh_alpha = 0.42 + 0.08 * sin(_flow_time * 6.5)
			shield_mat.set_shader_parameter("tint", sh_tint)
			shield_mat.set_shader_parameter("flow_time", _flow_time)
			shield_mat.set_shader_parameter("shield_alpha", clampf(sh_alpha, 0.0, 0.78))
			shield_mat.set_shader_parameter("hit_flash", hf)

func _upgraded() -> bool:
	return GdiRules.upgraded(actor)

func _apply_kick(kick: float) -> void:
	if actor.building_id == "C4GDI_CRAWLER":
		for ck in ["T3_CANNON01", "T3_CANNON02"]:
			if bone_indices.has(ck):
				var ci: int = bone_indices[ck]
				rig.set_bone_pose_position(ci, rig.get_bone_pose_position(ci) + rests[ci].basis * Vector3(-kick * 5.0, 0.0, 0.0))
	elif actor.building_id == "C4GDI_CRAWLER_DEF":
		var def_barrels := ["CANNON01", "CANNON02"] if _tech_tier < 3 else ["CANNON01", "CANNON02", "CANNON03", "CANNON04"]
		for ck in def_barrels:
			if bone_indices.has(ck):
				var ci: int = bone_indices[ck]
				rig.set_bone_pose_position(ci, rig.get_bone_pose_position(ci) + rests[ci].basis * Vector3(-kick * 5.2, 0.0, 0.0))
