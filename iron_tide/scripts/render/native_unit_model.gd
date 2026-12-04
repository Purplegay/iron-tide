extends Ra3UnitModel
## Shared skeletal renderer. Subclasses select animation and mode visuals. Meshes and textures shared across actors.
const NATIVE_TURRET_BONES := ["TURRET", "BONE_TURRET", "GH_TURRET", "GAD_TURRET", "GAB_BODY", "B_TURRET01", "T2_TURRET", "T2_TURRET02", "T3_CANNONBULK", "B_TURRET_02", "B_TURRET_03", "B_TURRET_04", "B_TURRET_05", "TURRET01", "TURRET02", "TURRET_01", "GM_TURRET", "T_TURRET", "GAQ_TURRET", "TURRET_L", "TURRET_R", "GAP_BIRDYBACK"]
static var resources: Dictionary = {}
var bone_indices:Dictionary={}
var source: Dictionary
var clips: Dictionary
var rig: Skeleton3D
var native_skin: Skin
var rests: Array[Transform3D] = []
var _rest_quats: Array[Quaternion] = []
var _cnc4_mats: Array[ShaderMaterial] = []
var _cnc4_dmg_mats: Array[ShaderMaterial] = []
var _last_tread_dist := -1.0
var _last_dmg_amt := -1.0
var _active_st3d: Ra3World3DStage = null
var _last_pose_clip := ""
var _last_pose_frame := -1.0
var _last_pose_turret_yaw := INF
var _last_pose_wheel := INF
var _last_pose_steer := INF
var materials: Array[ShaderMaterial] = []
var parts: Dictionary = {}
var fx_materials: Array[ShaderMaterial] = []
var pitch_bones: Array[int] = []
var gunship_yaw: Dictionary = {}
var gunship_pitch: Dictionary = {}
var contrails: Array[Dictionary] = []
var contrail_clock:=0.0
var contrail_texture: Texture2D
var fire_lights: Array[OmniLight3D] = []
var _surface_flash_active := false
var _material_map_angle := INF
var frame_size := Vector2(120, 120)
var folder := ""
var clip_time := 0.0
var clip_name := ""
var turret_bones: Array[int] = []
var muzzle_bones: Array[int] = []
var tread_distance := 0.0
var requested_clip := "BIDA"
var selection_transition := ""
var future_reverse:=false
var landing_legs:Node3D
var tank_pose
var reaper_pose
var future_charge: Array[Node3D]=[]
var damage_state
var _is_cnc4 := false
var _use_rest_basis := false
var _bank_on_turn := false
var _extra_turrets := false
var _hold_tier_pose := false
var _has_trails := false
var _attack_blend := 0.17
var _idle_blend := 0.32
var _turn_blend := 0.24
var _is_ra3_source := false
var _cnc4_mesh_entries: Array[Dictionary] = []
var _ra3_visibility_parts := {}
var _cnc4_tech_tier := 1
var _cnc4_last_pos := Vector2.INF
var _cnc4_last_angle := INF
var _cnc4_last_hull_angle := INF
var _cnc4_moved := false
var _cnc4_move_dist := 0.0
var _cnc4_stop_hold := 0.0
var _cnc4_ang_vel := 0.0
var _cnc4_ang_dt := 0.0
var _cnc4_turn_dir := 0
var _cnc4_turn_hold := 0.0
var _cnc4_clip_speed := 1.0
var _cnc4_fire_seq := 0
var _mount_time := 100.0
var _mount_air := false
var _cnc4_force_restart := false
var _cnc4_flow_time := 0.0
var _cnc4_prev_selected := false
var _cnc4_was_moving := false
var _cnc4_transition_clip := ""
var _cnc4_next_transition := ""
var _cnc4_transition_reverse := false
var _cnc4_idle_variant := ""
var _cnc4_run_variant := ""
var _cnc4_idle_cycles := 0
var _cnc4_anim_pos: Array[Vector3] = []
var _cnc4_anim_rot: Array[Quaternion] = []
var _cnc4_blend_pos: Dictionary = {}
var _cnc4_blend_rot: Dictionary = {}
var _cnc4_blend_t := 0.0
var _cnc4_blend_dur := 0.0
var _cnc4_pose_valid := false
var _cnc4_wheel_angle := 0.0
var _cnc4_steer_angle := 0.0
var _cnc4_air_pitch := 0.0
var _cnc4_air_roll := 0.0
var _cnc4_dmg_tex: Texture2D = null
var _cnc4_orig_diffuse: Array[Texture2D] = []
var _cnc4_dmg_active := false
var _cnc4_detached := false
var _cnc4_dmg_light: OmniLight3D = null
var _cnc4_mirror_mat: ShaderMaterial = null
var _cached_world = null
static func new_for_data(data: Dictionary):
	if preload("res://scripts/render/native_assets.gd").is_gdi(data):
		return load("res://scripts/units/cnc4_unit_model.gd").new()
	return load("res://scripts/units/ra3_expansion_model.gd").new()

static func create(unit: Unit) -> Ra3UnitModel:
	if DisplayServer.get_name() == "headless" or (not unit.data.has("soviet_ra3") and not unit.data.has("cnc4_model") and not (unit.unit_id.begins_with("R3") and load("res://scripts/units/ra3_expansion_model.gd").supports_legacy(unit.unit_id))): return null
	var result = new_for_data(unit.data)
	result.actor = unit
	unit.add_child(result)
	result._build()
	return result

func _build(file_prefix := "") -> void:
	bone_indices.clear()
	_rest_quats.clear()
	_cnc4_mats.clear()
	_cnc4_dmg_mats.clear()
	_is_cnc4 = actor.data.has("cnc4_model")
	_is_ra3_source = actor.data.has("ra3_source")
	_configure_model()
	var cache_key := folder + file_prefix
	if not resources.has(cache_key):
		resources[cache_key] = preload("res://scripts/render/native_assets.gd").mesh_pack(cache_key)
		_prepare_pack(cache_key, file_prefix)
	source = resources[cache_key].skin
	clips = resources[cache_key].clips
	if actor.data.has("cnc4_model"):
		var fs := float(actor.data.get("cnc4_frame_size", 148.0))
		frame_size = Vector2(fs, fs)
	# Keep the trailing chain shoes inside the Apocalypse capture at side-on angles.
	viewport = SubViewport.new()
	viewport.size = Vector2i(512, 512) if actor.data.has("cnc4_model") else RESOLUTION
	viewport.transparent_bg = true
	# The model and its shadow camera share this isolated world from creation.
	viewport.world_3d = World3D.new()
	viewport.msaa_3d = Viewport.MSAA_4X if actor.data.has("cnc4_model") else Viewport.MSAA_2X
	Ra3World3DStage.request_actor_capture(actor, viewport)
	add_child(viewport)
	var world := Node3D.new(); viewport.add_child(world)
	hull = Node3D.new(); world.add_child(hull)
	if actor.data.has("cnc4_scale"): hull.scale = Vector3.ONE * float(actor.data.cnc4_scale)
	rig = Skeleton3D.new(); hull.add_child(rig)
	native_skin = Skin.new()
	var globals: Array[Transform3D] = []
	for i in source.bones.size():
		var b: Dictionary = source.bones[i]
		if not bone_indices.has(str(b.name).to_upper()):bone_indices[str(b.name).to_upper()]=i
		var rest_q := Ra3BoneAnimation.quaternion(b.rotation)
		var rest := Transform3D(Basis(rest_q), Ra3BoneAnimation.vector(b.position))
		rests.append(rest)
		_rest_quats.append(rest_q)
		rig.add_bone(str(b.name)); rig.set_bone_parent(i,int(b.parent)); rig.set_bone_rest(i,rest)
		var global_rest := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(global_rest); native_skin.add_bind(i,global_rest.affine_inverse())
		if str(b.name).to_upper() in ["B_TURRET", "TURRET_FRONT", "TURRET_FR", "TURRET_BR"] or ((actor.data.has("soviet_ra3") or _is_cnc4) and str(b.name).to_upper() in NATIVE_TURRET_BONES): turret_bones.append(i)
		if _extra_turrets and "_B_TURRET" in str(b.name).to_upper():
			turret_bones.append(i)
		if str(b.name).to_upper().begins_with("TURRET_PITCH_"):pitch_bones.append(i)
		if str(b.name).to_upper() in ["FX_WEAPON_01", "FX_WEAPON_02", "FX_WEAPON", "FXMUZZLE", "B_WEAPONA_FX", "BOAT_B_WEAPONA_FX", "B_FX01", "B_FX02", "B_FX03", "FXBONE_01", "FXBONE_02", "TURRETFX_01", "TURRETFX_02", "FX_SQUIRT_01", "FX_GUNBLAST", "FXGUN_FRONT", "FXGUN_FR", "FXGUN_BR", "FX_WEAPON01", "FX_WEAPON02", "FXWEAPON", "FXWEAPON01", "FXWEAPON02", "FXWEAPON03", "FXBONE01", "ROCKETLAUNCH01", "ROCKETLAUNCH02", "FXMUZZLE01", "FXMUZZLE02", "T1_CANNON01", "T1_CANNON02", "T3_CANNON01", "T3_CANNON02", "FXAA01", "FXAA02", "FXTURRETTOP01", "FXTURRETTOP02", "FXTURRETBOTTOM01", "FXTURRETBOTTOM02", "FXMG01", "FXMG02", "FXCANNON01", "FXCANNON02", "FXCANNON03", "FXCANNON04", "BARREL", "MUZZLEFX", "GAQ_WEAPONFX", "GAG_MIRROR17"]: muzzle_bones.append(i)
	if actor.unit_id == "R3S_SICKLE":
		for key in ["B_TURRET01","B_TURRET02","B_TURRET03"]:
			if bone_indices.has(key) and not turret_bones.has(int(bone_indices[key])): turret_bones.append(int(bone_indices[key]))
	_adjust_turrets()
	if _is_cnc4 and turret_bones.size() > 1:
		var filtered_turrets: Array[int] = []
		for tb in turret_bones:
			var p := rig.get_bone_parent(tb)
			var nested := false
			while p >= 0:
				if p in turret_bones:
					nested = true
					break
				p = rig.get_bone_parent(p)
			if not nested or (rig.get_bone_name(tb).to_upper() == "TURRET02" and actor.data.has("cnc4_machine_gun")):
				filtered_turrets.append(tb)
		turret_bones = filtered_turrets
	rig.reset_bone_poses()
	var cache: Array = resources[cache_key].meshes
	for i in source.meshes.size():
		var part: Dictionary = source.meshes[i]
		# Some Uprising riders use lowercase infantry.fx with an opaque Texture_0.
		if folder.begins_with("res://assets/ra3/") and part.material.has("Texture_0") and str(part.native_material.shader).to_lower()=="infantry.fx":
			part = part.duplicate()
			part.material = {"DiffuseTexture":part.material.Texture_0}
		if cache.size() <= i:
			var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
			var vertices := PackedVector3Array(); var normals := PackedVector3Array(); var uv := PackedVector2Array()
			for j in range(0,part.vertices.size(),3):
				vertices.append(Vector3(part.vertices[j],part.vertices[j+1],part.vertices[j+2]))
				normals.append(Vector3(part.normals[j],part.normals[j+1],part.normals[j+2]).normalized())
			for j in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[j],part.uv[j+1]))
			var indices := PackedInt32Array()
			for j in range(0,part.indices.size(),3): indices.append_array([part.indices[j],part.indices[j+2],part.indices[j+1]])
			arrays[Mesh.ARRAY_VERTEX]=vertices; arrays[Mesh.ARRAY_NORMAL]=normals; arrays[Mesh.ARRAY_TEX_UV]=uv
			arrays[Mesh.ARRAY_TEX_UV2]=preload("res://scripts/units/unit_cosmetics.gd").weapon_mask(part,source.bones)
			arrays[Mesh.ARRAY_INDEX]=indices; arrays[Mesh.ARRAY_BONES]=PackedInt32Array(part.bones); arrays[Mesh.ARRAY_WEIGHTS]=PackedFloat32Array(part.weights)
			preload("res://scripts/units/ra3_gunship_material.gd").attributes(arrays,part)
			var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			var surface := SurfaceTool.new(); surface.create_from(mesh,0); surface.generate_tangents()
			cache.append(surface.commit())
		var material := ShaderMaterial.new(); material.shader=load("res://shaders/ra3_vehicle.gdshader")
		if folder.begins_with("res://assets/cnc4/gdi/") and part.material.has("Texture_0"):
			preload("res://scripts/render/cnc4_surface.gd").setup_mesh_fx(material, part, folder)
			fx_materials.append(material)
		elif part.material.has("Texture_0"):
			material=preload("res://scripts/units/ra3_gunship_material.gd").create(part.native_material,part.material,folder)
			fx_materials.append(material)
		elif folder.begins_with("res://assets/ra3/") and part.material.has("DiffuseTexture"):
			preload("res://scripts/render/ra3_surface.gd").setup_ra3_surface(material,part,folder,actor._col)
			materials.append(material)
		elif actor.data.has("cnc4_model"):
			preload("res://scripts/render/cnc4_surface.gd").setup_cnc4_surface(material, part, folder, actor._col, actor.radius <= 14.0)
			if actor.data.has("ra3_source") and part.native_material.shader == "Infantry.fx":
				# RA3 infantry alpha also contains the house mask. The GDI cutout discards body pixels.
				material.set_shader_parameter("alpha_test", false)
			materials.append(material)
			if material.shader == preload("res://scripts/render/cnc4_surface.gd").CNC4_SHADER:
				_cnc4_mats.append(material)
				if material.get_shader_parameter("has_damage_map") == true:
					_cnc4_dmg_mats.append(material)
		else:
			var sh_name := str(part.native_material.shader).to_lower()
			if sh_name in ["objectssoviet.fx", "objectsallied.fx", "objectsalliedtread.fx"]:
				setup_object_surface(material, part.native_material.constants.get("AlphaTestEnable", false))
				material.set_shader_parameter("house_color", actor._col)
			for pair in [["DiffuseTexture","diffuse_map"],["NormalMap","normal_map"],["SpecMap","surface_map"]]:
				if part.material.has(pair[0]): material.set_shader_parameter(pair[1],load(folder+str(part.material[pair[0]])))
			material.set_shader_parameter("house_color",actor._col)
			material.set_shader_parameter("is_tread","TREAD" in str(part.name))
			materials.append(material)
		var instance := MeshInstance3D.new(); instance.mesh=cache[i]; instance.material_override=material
		# Several weapon meshes (including the gunship's CYLINDER01) use FX materials.
		# Tesla tread variants also use those materials but are physical geometry.
		if material.shader == preload("res://shaders/cnc4_mesh_fx.gdshader"):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.material.has("DiffuseTexture") or str(part.name).get_slice(".",1).begins_with("TREADS"):
			instance.layers |= BODY_MASK_LAYER
			include_body_mesh(instance)
		hull.add_child(instance); instance.skin=native_skin; instance.skeleton=instance.get_path_to(rig)
		parts[str(part.name).get_slice(".",1)]=instance
		if actor.data.has("ra3_source") and part.has("rigid_pivot"):
			var pivot := int(part.rigid_pivot)
			if not _ra3_visibility_parts.has(pivot): _ra3_visibility_parts[pivot] = []
			_ra3_visibility_parts[pivot].append(instance)
		if actor.data.has("cnc4_model"):
			var upper_name := str(part.name).to_upper()
			_cnc4_mesh_entries.append({"node": instance, "tier": int(part.get("tech_tier", 1)), "name": upper_name})
			if "REFRACTION_ARMOR" in upper_name and material.shader == preload("res://scripts/render/cnc4_surface.gd").CNC4_SHADER:
				_cnc4_mirror_mat = material
		if "FXMUZZLE" in str(part.name):instance.visible=false
	surface_lighting = preload("res://scripts/units/ra3_lighting.gd").install(world)
	if _is_cnc4 and surface_lighting != null and not surface_lighting.lights.is_empty():
		var sun: DirectionalLight3D = surface_lighting.lights[0]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 220.0
		sun.shadow_bias = 0.012
		sun.shadow_normal_bias = 1.15
		sun.shadow_blur = 0.65
		sun.shadow_enabled = true
	camera=Camera3D.new(); world.add_child(camera); camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=frame_size.y/1.5; camera.rotation_degrees.x=-30
	if _is_cnc4:
		camera.near=10.0; camera.far=480.0; camera.position=Vector3(0,88,138.56406)
	else:
		camera.position=Vector3(0,58,86.60254)
	sync_pose(true)
	if DisplayServer.get_name()!="headless":ground_shadow = load("res://scripts/units/ra3_ground_shadow.gd").attach(self)
	if actor.data.has("cnc4_model"):
		var dmg_name := str(source.get("damage_texture", ""))
		if not dmg_name.is_empty():
			_cnc4_dmg_tex = preload("res://scripts/render/native_assets.gd").load_mip_texture(folder + dmg_name)
		_cnc4_orig_diffuse.clear()
		for m in materials:
			_cnc4_orig_diffuse.append(m.get_shader_parameter("diffuse_map") as Texture2D)
		_setup_lights()
		# Native 3D hull damage firelight (RA3 ra3_damage_state.gd 3D OmniLight3D pattern)
		_cnc4_dmg_light = OmniLight3D.new()
		_cnc4_dmg_light.omni_range = 115.0
		_cnc4_dmg_light.light_color = Color(1.0, 0.48, 0.14)
		_cnc4_dmg_light.light_energy = 0.0
		_cnc4_dmg_light.visible = false
		_cnc4_dmg_light.position = Vector3(0.0, 18.0, 0.0)
		hull.add_child(_cnc4_dmg_light)
		_setup_faction_visuals()
		_sample()
		_sync_mode_visuals()
		return
	_setup_legacy_model()

func _setup_legacy_model() -> void:
	pass

func cosmetic_skeleton() -> Skeleton3D:
	return rig

func project(point: Vector3) -> Vector2:
	return frame_size*0.5+Vector2(point.x,point.z*0.5-(point.y-8.0)*sqrt(0.75))*1.5

func sync_pose(force := false, st3d: Ra3World3DStage = null) -> void:
	var iso_a := Iso.eff_angle()
	if not is_equal_approx(_material_map_angle, iso_a):
		_material_map_angle = iso_a
		for mat in materials:
			if mat.shader == OBJECT_SHADER or mat.shader == preload("res://scripts/render/cnc4_surface.gd").CNC4_SHADER:
				mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -_material_map_angle))
	if force or _last_color != actor._col:
		for mat in materials:
			mat.set_shader_parameter("house_color", actor._col)
		_last_color = actor._col
		if st3d == null and viewport != null:
			Ra3World3DStage.request_actor_capture(actor, viewport)
	var cam_yaw: float = st3d.cam_yaw if st3d != null else Ra3World3DStage.camera_yaw_for_actor(actor)
	var want_y := iso_a + cam_yaw - actor.hull_angle
	if not is_equal_approx(hull.rotation.y, want_y):
		hull.rotation.y = want_y
		if st3d == null and viewport != null:
			Ra3World3DStage.request_actor_capture(actor, viewport)
	if _bank_on_turn and not _cnc4_detached:
		# EA GDIAircraftALocomotor: ForwardVelocityPitchFactor="-0.2", LateralVelocityRollFactor="0.1"
		# Chassis faces +X, up +Y, right +Z -> negative Z rotation pitches nose down; X rotation banks wings.
		hull.rotation.z = _cnc4_air_pitch
		hull.rotation.x = _cnc4_air_roll
	if st3d == null:
		var lift := actor._visual_lift() if actor.is_air or actor.special.has("t1_jump") or actor.special.has("t1_fall_rate") else 0.0
		lift = _adjust_lift(lift)
		draw_rect=Rect2(-project(Vector3.ZERO)+Vector2(0,actor.radius*0.35-lift-float(actor.special.get("walker_height",0))),frame_size)

func _update_cnc4_resolution(on_screen: bool) -> void:
	var pixels := 256
	if on_screen:
		var density := preload("res://scripts/units/ra3_fx_resolution.gd").pixel_density(actor)
		pixels = clampi(ceili(frame_size.x * density * 2.5 / 128.0) * 128, 512, 1024)
	var target_size := Vector2i(pixels, pixels)
	if viewport.size != target_size:
		viewport.size = target_size
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_image_frame = -1
		_render_requested = true
		if body_mask != null:
			body_mask.size = target_size
			body_mask.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(delta: float) -> void:
	if _cnc4_detached: return
	if not is_instance_valid(actor): return
	if not is_instance_valid(_cached_world):
		_cached_world = actor._battle_world()
	var st3d: Ra3World3DStage = null
	if is_instance_valid(_cached_world):
		st3d = _cached_world.stage_3d if _cached_world is Battle else (_cached_world.stage_3d if "stage_3d" in _cached_world else null)
	if st3d != null and is_instance_valid(st3d) and st3d.ready_ok:
		_tick_native_ra3_map(delta, st3d)
	else:
		_active_st3d = null
		_tick_native_ra2_map(delta)

func _tick_native_ra2_map(delta: float) -> void:
	var visible_here := Ra3World3DStage.actor_visible_for_3d_subviewport(actor) and actor.embarked_in == null and actor.get_viewport_rect().grow(220).has_point(actor.get_global_transform_with_canvas().origin)
	if not visible_here:
		if _is_cnc4: _update_cnc4_resolution(false)
		else: update_model_resolution(frame_size.x, false)
		if damage_state != null: damage_state.suspend()
		_disable_map_capture()
		return
	if _native_frame_due(delta):
		if _is_cnc4: _update_cnc4_resolution(true)
		else: update_model_resolution(frame_size.x, true)
		_advance_native_pose(false)
	elif not _sync_turn_between_frames():
		return
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if body_mask != null: body_mask.render_target_update_mode = SubViewport.UPDATE_ONCE
	actor.queue_redraw()

func _tick_native_ra3_map(delta: float, st3d: Ra3World3DStage = null) -> void:
	_active_st3d = st3d
	if (viewport != null and viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED) or (body_mask != null and body_mask.render_target_update_mode != SubViewport.UPDATE_DISABLED):
		_disable_map_capture()
	if actor.embarked_in != null:
		if damage_state != null: damage_state.suspend()
		return
	var stage_vis: bool
	if st3d != null:
		var aid: int = actor._cached_instance_id
		if st3d._frame_cache_id == Engine.get_process_frames() and st3d._frame_in_view.has(aid):
			stage_vis = bool(st3d._frame_in_view[aid]) and (bool(st3d._frame_ally_vis[aid]) if st3d._frame_ally_vis.has(aid) else st3d.actor_ally_visible(actor))
		else:
			stage_vis = st3d.actor_in_view(actor) and st3d.actor_ally_visible(actor)
	else:
		stage_vis = Ra3World3DStage.actor_visible_for_3d_subviewport(actor)
	if not stage_vis:
		if damage_state != null: damage_state.suspend()
		return
	if _native_frame_due(delta):
		_advance_native_pose(_is_cnc4 and _stage_owns_damage())
	else:
		_sync_turn_between_frames()

func _native_frame_due(delta: float) -> bool:
	_animation_delta += BattleClock.native_visual_delta(delta)
	return _animation_delta >= 1.0 / 30.0

func _sync_turn_between_frames() -> bool:
	if not _is_cnc4 or is_equal_approx(_cnc4_last_hull_angle, actor.hull_angle): return false
	_cnc4_last_hull_angle = actor.hull_angle
	sync_pose(false, _active_st3d)
	return true

func _advance_native_pose(stage_damage: bool) -> void:
	if not get_tree().paused and (not AlliedAbilities.frozen(actor) or (_is_cnc4 and clips.has("EMPA"))):
		if not _is_cnc4:
			clip_time+=_animation_delta
		_cnc4_flow_time+=_animation_delta
		if _is_cnc4:
			var step_dt := _animation_delta
			var cur_pos := actor.global_position
			var moved_dist := cur_pos.distance_to(_cnc4_last_pos) if _cnc4_last_pos.is_finite() else 0.0
			_cnc4_move_dist = moved_dist if moved_dist < 120.0 else 0.0
			var vel_scale := maxf(1.0, Engine.time_scale / maxf(0.001, GM.fast_forward))
			var vlen := actor.velocity.length() * vel_scale
			# Hysteresis around velocity prevents 15Hz physics / 30Hz render jitter from flapping MOVA<->IDLE.
			if vlen > 2.5:
				_cnc4_moved = true
				_cnc4_stop_hold = 0.0
			elif vlen < 0.8:
				if int(actor.special.get("cnc4_fire_seq", 0)) != _cnc4_fire_seq:
					_cnc4_moved = false
					_cnc4_stop_hold = 0.0
				else:
					_cnc4_stop_hold += step_dt
					if _cnc4_stop_hold >= 0.14:
						_cnc4_moved = false
			if _cnc4_moved:
				_cnc4_wheel_angle += vlen * step_dt * 0.14
			# Measure true angular velocity across actual 15Hz physics updates (never raw single-frame da).
			_cnc4_ang_dt += step_dt
			if _cnc4_last_angle != INF:
				var da := angle_difference(_cnc4_last_angle, actor.hull_angle)
				if absf(da) > 0.0005:
					var inst_w := clampf(da / maxf(0.03, _cnc4_ang_dt), -6.0, 6.0)
					_cnc4_ang_vel = lerpf(_cnc4_ang_vel, inst_w, minf(1.0, _cnc4_ang_dt * 12.0))
					_cnc4_ang_dt = 0.0
					_cnc4_last_angle = actor.hull_angle
				elif _cnc4_ang_dt >= 0.10:
					_cnc4_ang_vel = lerpf(_cnc4_ang_vel, 0.0, minf(1.0, step_dt * 14.0))
					if absf(_cnc4_ang_vel) < 0.05:
						_cnc4_ang_vel = 0.0
			else:
				_cnc4_last_angle = actor.hull_angle
			if _cnc4_turn_hold > 0.0:
				_cnc4_turn_hold = maxf(0.0, _cnc4_turn_hold - step_dt)
			var enter_w := 1.65 if _bank_on_turn else 1.35
			if absf(_cnc4_ang_vel) >= enter_w:
				var want_dir := 1 if _cnc4_ang_vel > 0.0 else -1
				if want_dir != _cnc4_turn_dir:
					_cnc4_turn_dir = want_dir
					_cnc4_turn_hold = 0.22
			elif absf(_cnc4_ang_vel) <= 0.55 and _cnc4_turn_hold <= 0.0:
				_cnc4_turn_dir = 0
			var target_steer := clampf(-_cnc4_ang_vel * 0.22, -0.42, 0.42) if _cnc4_moved else 0.0
			_cnc4_steer_angle = lerpf(_cnc4_steer_angle, target_steer, minf(1.0, step_dt * 10.0))
			if _bank_on_turn:
				var spd_norm := clampf(vlen / 130.0, 0.0, 1.0)
				var tgt_pitch := -0.18 * spd_norm # ~10 deg nose-down at full cruise
				var tgt_roll := clampf(_cnc4_ang_vel * 0.12 * (0.4 + 0.6 * spd_norm), -0.26, 0.26)
				_cnc4_air_pitch = lerpf(_cnc4_air_pitch, tgt_pitch, minf(1.0, step_dt * 6.5))
				_cnc4_air_roll = lerpf(_cnc4_air_roll, tgt_roll, minf(1.0, step_dt * 7.5))
			_cnc4_last_pos = cur_pos
			_cnc4_last_hull_angle = actor.hull_angle
			var fa := float(actor.special.get("cnc4_fire_anim", 0.0))
			if fa > 0.0: actor.special["cnc4_fire_anim"] = maxf(0.0, fa - step_dt)
			var mf := float(actor.special.get("cnc4_muzzle_flash", 0.0))
			if mf > 0.0: actor.special["cnc4_muzzle_flash"] = maxf(0.0, mf - step_dt)
			_tick_faction_animation(step_dt)
			# EA REALLYDAMAGED: HP <= 50% 切换原版 *_DMG 焦黑破损贴图 + 3D 受损摇曳火光 + 黑烟/烈焰粒子（仅限非步兵单位）
			var hp_frac := clampf(actor.hp / maxf(1.0, actor.max_hp), 0.0, 1.0)
			if hp_frac <= 0.50 and not AlliedAbilities.infantry(actor):
				set_cnc4_damaged(true)
				if not stage_damage:
					var dmg_pos: Vector2 = _cnc4_damage_world_pos()
					preload("res://scripts/render/native_fx.gd").tick_damage_fx(actor, dmg_pos, actor.radius, hp_frac, _animation_delta, actor._visual_lift() if actor.is_air else 0.0)
				if _cnc4_dmg_light != null:
					_cnc4_dmg_light.visible = true
					_cnc4_dmg_light.light_energy = (1.8 + 1.4 * (1.0 - hp_frac * 2.0)) * (0.75 + 0.25 * sin(_cnc4_flow_time * 19.0))
			else:
				if (hp_frac > 0.56 or AlliedAbilities.infantry(actor)) and _cnc4_dmg_active:
					set_cnc4_damaged(false)
				if _cnc4_dmg_light != null:
					_cnc4_dmg_light.visible = false
		if _is_cnc4 and not _is_ra3_source:
			var tread_scale := maxf(1.0, Engine.time_scale / maxf(0.001, GM.fast_forward))
			tread_distance+=actor.velocity.length()*_animation_delta*tread_scale*0.004
		_sample(_animation_delta)
		_sync_mode_visuals()
		if _has_trails: _update_contrails(_animation_delta)
		if damage_state!=null: damage_state.tick(_animation_delta)
	_animation_delta=0.0
	sync_pose(false, _active_st3d)
	if not _cnc4_mats.is_empty():
		var td := fposmod(tread_distance, 1.0)
		var tread_changed := td != _last_tread_dist
		if tread_changed:
			_last_tread_dist = td
		for material in _cnc4_mats:
			if tread_changed:
				material.set_shader_parameter("tread_offset", td)
			material.set_shader_parameter("flow_time", _cnc4_flow_time)
		if not _cnc4_dmg_mats.is_empty():
			var dam := clampf(1.0 - actor.hp / maxf(actor.max_hp, 1.0), 0.0, 1.0)
			if dam != _last_dmg_amt:
				_last_dmg_amt = dam
				for material in _cnc4_dmg_mats:
					material.set_shader_parameter("damage_amount", dam)
	for material in fx_materials:
		material.set_shader_parameter("age", _cnc4_flow_time if _is_cnc4 else clip_time)

func set_cnc4_damaged(damaged: bool) -> void:
	if _cnc4_dmg_active == damaged:
		return
	_cnc4_dmg_active = damaged
	for i in materials.size():
		var m: ShaderMaterial = materials[i]
		if m.shader != preload("res://scripts/render/cnc4_surface.gd").CNC4_SHADER:
			continue
		m.set_shader_parameter("damage_amount", 1.0 if damaged else 0.0)
		if m.get_shader_parameter("mirror_plating") == true:
			continue
		if damaged and _cnc4_dmg_tex != null:
			m.set_shader_parameter("diffuse_map", _cnc4_dmg_tex)
		elif not damaged and i < _cnc4_orig_diffuse.size() and _cnc4_orig_diffuse[i] != null:
			m.set_shader_parameter("diffuse_map", _cnc4_orig_diffuse[i])
	if viewport != null:
		Ra3World3DStage.request_actor_capture(actor, viewport)

func sample_cnc4_death(cname: String, elapsed: float, roll := 0.0, pitch := 0.0, sink := 0.0, render_viewport := true) -> void:
	if rig == null or hull == null:
		return
	rig.reset_bone_poses()
	if not cname.is_empty() and clips.has(cname):
		var data: Dictionary = clips[cname]
		var total_f := maxf(1.0, float(data.frames))
		var fps := maxf(1.0, float(data.fps))
		var frame := minf(elapsed * fps, total_f - 1.0)
		_sample_channels(data, frame)
	rig.force_update_all_bone_transforms()
	hull.rotation.x = pitch
	hull.rotation.z = roll
	hull.position.y = -sink
	for fl in fire_lights:
		fl.visible = false
	if _cnc4_dmg_light != null:
		_cnc4_dmg_light.visible = false
	_hide_faction_visuals()
	if render_viewport and viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func sync_death_yaw(heading: float, cam_yaw := 0.0) -> void:
	if hull == null:
		return
	_sync_death_texture(Iso.eff_angle() + cam_yaw - heading)

func _sync_death_texture(want_y: float) -> void:
	if not is_equal_approx(hull.rotation.y, want_y):
		hull.rotation.y = want_y
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _cnc4_clip_duration(cname: String) -> float:
	if not clips.has(cname):
		return 0.0
	var cd: Dictionary = clips[cname]
	return maxf(0.1, float(cd.get("frames", 1)) / maxf(1.0, float(cd.get("fps", 30.0))))

func _cnc4_blend_duration(from_clip: String, to_clip: String) -> float:
	if from_clip.is_empty() or to_clip.is_empty():
		return 0.0
	if to_clip in ["ATKA", "ATKA1", "ATKA2", "ATKA3", "ATKD", "ATKE", "ATKG", "BLDA", "WATKA", "WPNTA", "PNTA", "BOAT_ATKB", "MATKA", "MATKB", "SATKA", "ATKB1"]:
		return 0.06
	if to_clip in ["BATA", "BATB", "BOAT_BATA"]:
		return _attack_blend
	if to_clip in ["DSEL", "DSELB", "ABTA", "BOAT_ABTA"]:
		return _idle_blend
	if to_clip in ["SWMA", "SWMC", "WTRA", "WTRANS", "WTR", "WTR2", "TRANS", "TRANS1", "TRANS2", "PONTOON_TRANS"]:
		return 0.14
	if to_clip in ["ACLA", "DCLA", "MOVA", "MOVD", "RUNA", "RUNB", "RUNC", "RUND", "TRNL", "TRNR", "TKFA", "LNDA", "SWMB", "WMOV", "BOAT_MOVA", "PONTOON_IDLA"]:
		return _turn_blend
	if to_clip in ["AIDA", "AIDB", "AIDD", "BIDA", "IDLA", "AIFA", "AIFB", "AIFC", "BIFA", "BIFB", "EMPA", "WAIDA", "WIDL", "WIDLA", "BOAT_AIDA", "BOAT_BIDA"]:
		return 0.38
	return 0.22

func _cnc4_capture_blend_from(dur: float) -> void:
	_cnc4_blend_pos.clear()
	_cnc4_blend_rot.clear()
	_cnc4_blend_t = 0.0
	_cnc4_blend_dur = dur
	if dur <= 0.0 or rig == null:
		return
	var use_cached := _cnc4_anim_pos.size() == rig.get_bone_count() and _cnc4_anim_rot.size() == rig.get_bone_count()
	# Always capture animation-only pose (pre turret/recoil/wheel overlay) so clip transitions never double-rotate turrets.
	for i in rig.get_bone_count():
		_cnc4_blend_pos[i] = _cnc4_anim_pos[i] if use_cached else rig.get_bone_pose_position(i)
		_cnc4_blend_rot[i] = _cnc4_anim_rot[i] if use_cached else rig.get_bone_pose_rotation(i)

func _cnc4_apply_blend(step: float) -> void:
	if _cnc4_blend_dur <= 0.0 or _cnc4_blend_pos.is_empty() or rig == null:
		return
	_cnc4_blend_t += step
	var alpha := clampf(_cnc4_blend_t / _cnc4_blend_dur, 0.0, 1.0)
	if alpha >= 1.0:
		_cnc4_blend_dur = 0.0
		_cnc4_blend_pos.clear()
		_cnc4_blend_rot.clear()
		return
	# Smoothstep ease for SAGE AnimationBlendTime
	var w := alpha * alpha * (3.0 - 2.0 * alpha)
	for i in rig.get_bone_count():
		if _cnc4_blend_pos.has(i):
			var p0: Vector3 = _cnc4_blend_pos[i]
			var p1: Vector3 = rig.get_bone_pose_position(i)
			rig.set_bone_pose_position(i, p0.lerp(p1, w))
		if _cnc4_blend_rot.has(i):
			var r0: Quaternion = _cnc4_blend_rot[i]
			var r1: Quaternion = rig.get_bone_pose_rotation(i)
			rig.set_bone_pose_rotation(i, r0.slerp(r1, w).normalized())

func _interrupted_clip() -> String:
	# EA XML AFFECTED_BY_EMP (Titan EMPA)
	if AlliedAbilities.frozen(actor) and clips.has("EMPA"):
		return "EMPA"
	if clips.has("FLYA") and (actor.special.has("psi_flight") or actor.special.has("psi_burst_push")):
		return "FLYA"
	if actor._stun_timer > 0.0 and clips.has("LNDA"):
		return "LNDA"
	if clip_name == "LNDA" and clips.has("GTPA"):
		_cnc4_transition_clip = "GTPA"
		_cnc4_transition_reverse = false
		_cnc4_next_transition = ""
	return ""

func _advance_transition(playing_atka: bool) -> String:
	# Detect selection change -> EA XML TRANS_IdleToSelected (BATA/BATB) & Titan 2-stage DSEL/DSELB -> ABTA / Trooper ABTA
	var sel: bool = actor.selected
	if sel != _cnc4_prev_selected:
		if not _cnc4_moved and not playing_atka:
			if sel and (clips.has("BATA") or clips.has("BATB")) and clip_name in ["BIDA", "BIFA", "BIFB", "ABTA", "DSEL", "DSELB", "BOAT_BIDA", "BOAT_ABTA", ""]:
				_cnc4_transition_clip = "BATB" if (clips.has("BATB") and randf() < 0.45 and not clip_name.begins_with("BOAT_")) else "BATA"
				_cnc4_next_transition = ""
				_cnc4_transition_reverse = false
				_cnc4_idle_variant = ""
			elif not sel and clip_name in ["AIDA", "AIDB", "AIFA", "AIFB", "AIFC", "BATA", "BATB", "BOAT_AIDA", "BOAT_BATA"]:
				if clips.has("DSEL") and clips.has("ABTA") and not clip_name.begins_with("BOAT_"):
					_cnc4_transition_clip = "DSELB" if (clips.has("DSELB") and randf() < 0.45) else "DSEL"
					_cnc4_next_transition = "ABTA"
					_cnc4_transition_reverse = false
					_cnc4_idle_variant = ""
				elif clips.has("ABTA"):
					_cnc4_transition_clip = "ABTA"
					_cnc4_next_transition = ""
					_cnc4_transition_reverse = false
					_cnc4_idle_variant = ""
		_cnc4_prev_selected = sel
	# Detect Orca acceleration / deceleration transitions (EA XML GDIAircraftA: ACLA / DCLA)
	if _cnc4_moved != _cnc4_was_moving:
		if _cnc4_moved and clips.has("ACLA") and not playing_atka and _cnc4_transition_clip != "TKFA":
			_cnc4_transition_clip = "ACLA"
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = false
		elif not _cnc4_moved and clips.has("DCLA") and not playing_atka:
			_cnc4_transition_clip = "DCLA"
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = false
		_cnc4_was_moving = _cnc4_moved

	# Active transition clip (ATKA/B/C / ATKA1-3 / ATKD / BLDA / TKFA / BATA / BATB / DSEL / DSELB / ABTA / ACLA / DCLA / DPLY / DPLY_T2 / Crawler MCV T1->T2 turret rise)
	if not _cnc4_transition_clip.is_empty():
		var interrupt_by_move := _cnc4_moved and _cnc4_transition_clip in ["ATKA", "ATKB", "ATKC", "ATKA1", "ATKA2", "ATKA3", "ATKD", "ATKE", "ATKG", "BLDA", "TKFA", "BATA", "BATB", "DSEL", "DSELB", "ABTA", "DCLA"]
		var interrupt_by_stop := (not _cnc4_moved) and _cnc4_transition_clip == "ACLA"
		var alias_match := (
			clip_name == _cnc4_transition_clip
			or (_cnc4_transition_clip.begins_with("ATK") and clip_name in ["WATKA", "WPNTA", "PNTA", "BOAT_ATKB", "MATKA", "MATKB", "SATKA", "ATKB1", "WIDLA"])
			or (_cnc4_transition_clip == "BATA" and clip_name == "BOAT_BATA")
			or (_cnc4_transition_clip == "ABTA" and clip_name == "BOAT_ABTA")
		)
		var active_clip := clip_name if (alias_match and clips.has(clip_name)) else _cnc4_transition_clip
		var dur_t := _cnc4_clip_duration(active_clip)
		var done := (not _cnc4_force_restart and alias_match and (clip_name == "WIDLA" or clip_time >= dur_t - 0.03))
		if interrupt_by_move or interrupt_by_stop or not clips.has(_cnc4_transition_clip):
			_cnc4_transition_clip = ""
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = false
			_cnc4_force_restart = false
		elif done:
			if not _cnc4_next_transition.is_empty() and clips.has(_cnc4_next_transition):
				_cnc4_transition_clip = _cnc4_next_transition
				_cnc4_next_transition = ""
				_cnc4_transition_reverse = false
				return _cnc4_transition_clip
			_cnc4_transition_clip = ""
			_cnc4_transition_reverse = false
		else:
			return _cnc4_transition_clip

	return ""

func _idle_clip() -> String:
	var sel: bool = actor.selected
	# Idle / Selected / Combat-ready idle with full EA XML fidget variants (EA ATTACKING -> AIDA raises weapon before first shot)
	var combat_ready := sel or AlliedAbilities.alive(actor.attack_target)
	var base_idle := "AIDA" if (combat_ready and clips.has("AIDA")) else ("BIDA" if clips.has("BIDA") else ("IDLA" if clips.has("IDLA") else ("AIDA" if clips.has("AIDA") else "")))
	var fidgets: Array[String] = []
	if base_idle == "AIDA":
		for fk in ["AIDB", "AIFA", "AIFB", "AIFC"]:
			if clips.has(fk): fidgets.append(fk)
	elif base_idle == "BIDA":
		for fk in ["BIFA", "BIFB"]:
			if clips.has(fk): fidgets.append(fk)
	if not _cnc4_idle_variant.is_empty():
		if clip_name == _cnc4_idle_variant and clip_time >= _cnc4_clip_duration(_cnc4_idle_variant) - 0.03:
			_cnc4_idle_variant = ""
			_cnc4_idle_cycles = 0
		else:
			return _cnc4_idle_variant
	elif not fidgets.is_empty() and clip_name == base_idle:
		var dur := _cnc4_clip_duration(base_idle)
		if dur > 0.1 and int(clip_time / dur) > _cnc4_idle_cycles:
			_cnc4_idle_cycles = int(clip_time / dur)
			if _cnc4_idle_cycles >= 2 and randf() < 0.45:
				_cnc4_idle_variant = fidgets[randi() % fidgets.size()]
				return _cnc4_idle_variant
	return base_idle

func _setup_faction_visuals() -> void:
	pass

func _sync_mode_visuals() -> void:
	pass

func _tick_faction_animation(_step_dt: float) -> void:
	pass

func _native_frame(_name: String, frame: float, _fps: float, _total_frames: float) -> float:
	return frame

func _pick_native_clip(_step: float) -> String:
	return _idle_clip()

func _sample(step: float=0.0) -> void:
	_sample_pose(step)

func _sample_pose(step: float=0.0) -> void:
	var name := _pick_native_clip(step)

	var restarted := _is_cnc4 and _cnc4_force_restart
	_cnc4_force_restart = false
	if name != clip_name or restarted:
		if actor.data.has("cnc4_model") and _cnc4_pose_valid and rig != null:
			_cnc4_capture_blend_from(_cnc4_blend_duration(clip_name, name))
		clip_name=name
		clip_time=0.0
		_cnc4_clip_speed = 1.0
	if _is_cnc4 and step > 0.0:
		var target_spd := _movement_speed(name)
		_cnc4_clip_speed = lerpf(_cnc4_clip_speed, target_spd, minf(1.0, step * 8.0))
		clip_time += step * _cnc4_clip_speed
	var has_clip := clips.has(name)
	var data: Dictionary
	var frame := 0.0
	if has_clip:
		data = clips[name]
		var total_frames := maxf(1.0, float(data.frames))
		var max_f := maxf(0.0, total_frames - 1.0)
		var fps := maxf(1.0, float(data.fps))
		frame = fposmod(clip_time * fps, maxf(1.0, max_f)) if (_is_cnc4 and total_frames > 1.0) else fposmod(clip_time * fps, total_frames)
		if _is_cnc4:
			if name in ["DPLY", "DPLY_T2"] and actor.special.has("cnc4_deploying_left"):
				var dtot := maxf(0.1, float(actor.special.get("cnc4_deploying_total", 0.75)))
				var dprog := clampf(1.0 - float(actor.special.get("cnc4_deploying_left", 0.0)) / dtot, 0.0, 1.0)
				frame = max_f * dprog
				preload("res://scripts/render/native_fx.gd").tick_unpack_dust(actor, actor.global_position, actor.radius, step, true)
			elif name == _cnc4_transition_clip and _cnc4_transition_reverse:
				frame = maxf(0.0, max_f - minf(clip_time * fps, max_f))
			elif name in ["ATKA", "ATKB", "ATKC", "ATKA1", "ATKA2", "ATKA3", "ATKD", "ATKE", "ATKG", "WATKA", "WPNTA", "PNTA", "BOAT_ATKB", "BOAT_BATA", "BOAT_ABTA", "MATKA", "MATKB", "SATKA", "ATKB1", "BLDA", "TKFA", "LNDA", "BATA", "BATB", "DSEL", "DSELB", "ABTA", "ACLA", "DCLA", "DPLY", "DPLY_T2", "AIDB", "AIFA", "AIFB", "AIFC", "BIFA", "BIFB"] or (_hold_tier_pose and name == _cnc4_transition_clip and name in ["IDLA_T2", "MOVA_T2", "MOVD_T2"]):
				frame = minf(clip_time * fps, max_f)
		frame = _native_frame(name, frame, fps, total_frames)
	# Pure C&C4 static-frame fast path: skip full skeleton reset/sampling when pose inputs are bit-identical.
	var cur_tur_yaw := actor.hull_angle - actor.turret_angle
	if _is_cnc4 and not _is_ra3_source and _cnc4_pose_valid and not restarted and _cnc4_blend_dur <= 0.0 \
			and not actor.special.has("mount_yaws") and reaper_pose == null and _ra3_visibility_parts.is_empty() \
			and name == _last_pose_clip and frame == _last_pose_frame \
			and cur_tur_yaw == _last_pose_turret_yaw and _cnc4_wheel_angle == _last_pose_wheel \
			and _cnc4_steer_angle == _last_pose_steer and _mount_time >= 2.0 \
			and (actor.special.is_empty() or (float(actor.special.get("cnc4_recoil", 0.0)) <= 0.0 and float(actor.special.get("cnc4_muzzle_flash", 0.0)) <= 0.0)) \
			and not _surface_flash_active:
		if not fire_lights.is_empty():
			var any_fl := false
			for fl in fire_lights:
				if fl.visible:
					any_fl = true
					break
			if not any_fl:
				return
		else:
			return
	_last_pose_clip = name
	_last_pose_frame = frame
	_last_pose_turret_yaw = cur_tur_yaw
	_last_pose_wheel = _cnc4_wheel_angle
	_last_pose_steer = _cnc4_steer_angle
	rig.reset_bone_poses()
	if has_clip:
		_sample_channels(data, frame)
	_sample_mounts(step)
	if _is_cnc4 and rig != null:
		_cnc4_apply_blend(step)
		# Snapshot animation-only bone poses BEFORE turret/recoil/wheel overlays (matches ra3_reaper_pose.gd clip_poses pattern).
		var bc := rig.get_bone_count()
		if _cnc4_anim_pos.size() != bc:
			_cnc4_anim_pos.resize(bc)
			_cnc4_anim_rot.resize(bc)
		for i in bc:
			_cnc4_anim_pos[i] = rig.get_bone_pose_position(i)
			_cnc4_anim_rot[i] = rig.get_bone_pose_rotation(i)
		_cnc4_pose_valid = true

	if reaper_pose!=null:
		reaper_pose.blend(self)
		reaper_pose.aim_grenades(self,step)
	if _is_cnc4 and not turret_bones.is_empty():
		rig.force_update_all_bone_transforms()
	for b in turret_bones:
		if reaper_pose!=null and (reaper_pose.clip_poses.has(b) or not AlliedAbilities.alive(actor.attack_target)):continue
		var yaw: float = cur_tur_yaw
		if actor.unit_id == "R3S_SICKLE":
			var joint := rig.get_bone_name(b).to_upper()
			yaw = deg_to_rad(float(actor.special.get("mount_yaws",{}).get(joint,0.0)))
		if _is_cnc4:
			var t_yaw := yaw
			var key := str(source.bones[b].name).to_upper()
			if actor.special.get("mount_yaws",{}).has(key):
				t_yaw = deg_to_rad(float(actor.special.mount_yaws[key]))
			if str(source.bones[b].name).to_upper() == "T2_TURRET02":
				t_yaw += PI # EA XML GDICrawlerCVehicle: TurretArtAngle="180d"
			var parent_idx := rig.get_bone_parent(b)
			var parent_rot := rig.get_bone_global_pose(parent_idx).basis.get_rotation_quaternion() if parent_idx >= 0 else Quaternion.IDENTITY
			var local_up := (parent_rot.inverse() * Vector3.UP).normalized()
			rig.set_bone_pose_rotation(b, (Quaternion(local_up, t_yaw) * rig.get_bone_pose_rotation(b)).normalized())
		else:
			if _rest_quats.size() != rests.size():
				_ensure_rest_quats()
			rig.set_bone_pose_rotation(b,Quaternion(Vector3.UP,yaw)*_rest_quats[b])
	_sample_chassis(step)

	rig.force_update_all_bone_transforms()
	if not fire_lights.is_empty(): _sync_surface_muzzle_lights()

func _ensure_rest_quats() -> void:
	var n := rests.size()
	if _rest_quats.size() == n:
		return
	_rest_quats.resize(n)
	for i in n:
		_rest_quats[i] = rests[i].basis.get_rotation_quaternion()

static func _compile_clip_channels(data: Dictionary) -> Array:
	var compiled: Array = []
	for channel: Dictionary in data.channels:
		var ctype: String = channel.type
		var b := int(channel.bone)
		var values: Array = channel.frames
		var vlen := values.size()
		if vlen <= 0:
			continue
		if ctype == "Orientation":
			var quats: Array[Quaternion] = []
			quats.resize(vlen)
			for i in vlen:
				var v = values[i]
				var q := Quaternion(float(v[0]), float(v[2]), -float(v[1]), float(v[3])).normalized()
				quats[i] = q
			compiled.append([0, b, quats, vlen])
		elif ctype == "XTranslation":
			var pf := PackedFloat32Array()
			pf.resize(vlen)
			for i in vlen: pf[i] = float(values[i])
			compiled.append([1, b, pf, vlen])
		elif ctype == "YTranslation":
			var pf := PackedFloat32Array()
			pf.resize(vlen)
			for i in vlen: pf[i] = -float(values[i])
			compiled.append([2, b, pf, vlen])
		elif ctype == "ZTranslation":
			var pf := PackedFloat32Array()
			pf.resize(vlen)
			for i in vlen: pf[i] = float(values[i])
			compiled.append([3, b, pf, vlen])
		elif ctype == "Visibility":
			var vis := PackedByteArray()
			vis.resize(vlen)
			for i in vlen: vis[i] = 1 if bool(values[i]) else 0
			compiled.append([4, b, vis, vlen])
	data["_compiled"] = compiled
	return compiled

func _sample_channels(data:Dictionary,frame:float) -> void:
	if _rest_quats.size() != rests.size():
		_ensure_rest_quats()
	var use_rest_basis := _use_rest_basis
	var pos_offsets: Dictionary
	var has_pos_offsets := false
	if not _ra3_visibility_parts.is_empty():
		for group in _ra3_visibility_parts.values():
			for mesh in group: mesh.visible = true
	var compiled: Array = data.get("_compiled", [])
	if compiled.is_empty() and not (data.channels as Array).is_empty():
		compiled = _compile_clip_channels(data)
	var rquats := _rest_quats
	var is_ra3_src := _is_ra3_source
	var vis_parts := _ra3_visibility_parts
	for ch: Array in compiled:
		var kind: int = ch[0]
		var b: int = ch[1]
		var vlen: int = ch[3]
		if kind == 4:
			if is_ra3_src:
				var shown: bool = (ch[2] as PackedByteArray)[clampi(int(frame), 0, vlen - 1)] != 0
				rig.set_bone_pose_scale(b, Vector3.ONE if shown else Vector3.ONE * 0.00001)
				if vis_parts.has(b):
					for mesh in vis_parts[b]: mesh.visible = shown
			continue
		var lo: int
		var hi: int
		var frac: float
		if vlen == 1:
			lo = 0; hi = 0; frac = 0.0
		else:
			var cursor := clampf(frame, 0.0, float(vlen - 1))
			lo = int(cursor)
			hi = mini(lo + 1, vlen - 1)
			frac = cursor - float(lo)
		if kind == 0:
			var quats: Array[Quaternion] = ch[2]
			var q: Quaternion
			if lo == hi or frac <= 0.0001:
				q = quats[lo]
			else:
				var q0: Quaternion = quats[lo]
				var q1: Quaternion = quats[hi]
				q = q0 if q0.is_equal_approx(q1) else q0.slerp(q1, frac)
			rig.set_bone_pose_rotation(b, (rquats[b] * q).normalized())
		else:
			var pf: PackedFloat32Array = ch[2]
			var amount: float = pf[lo] if (lo == hi or frac <= 0.0001) else lerpf(pf[lo], pf[hi], frac)
			if use_rest_basis:
				if not has_pos_offsets:
					pos_offsets = {}
					has_pos_offsets = true
				var off: Vector3 = pos_offsets.get(b, Vector3.ZERO)
				if kind == 1: off.x += amount
				elif kind == 2: off.z += amount
				else: off.y += amount
				pos_offsets[b] = off
			else:
				var cur_p := rig.get_bone_pose_position(b)
				if kind == 1: cur_p.x += amount
				elif kind == 2: cur_p.z += amount
				else: cur_p.y += amount
				rig.set_bone_pose_position(b, cur_p)
	if has_pos_offsets:
		for b_key in pos_offsets.keys():
			var bi := int(b_key)
			rig.set_bone_pose_position(bi, rests[bi].origin + rests[bi].basis * (pos_offsets[b_key] as Vector3))

func _sync_surface_muzzle_lights() -> void:
	var positions := PackedVector4Array()
	var colors := PackedVector3Array()
	for light in fire_lights:
		if not light.visible or light.light_energy <= 0.0: continue
		var p := light.position
		positions.append(Vector4(p.x, p.y, p.z, light.omni_range))
		var color := light.light_color
		colors.append(Vector3(color.r, color.g, color.b) * light.light_energy)
	var count := positions.size()
	if count == 0 and not _surface_flash_active: return
	_surface_flash_active = count > 0
	positions.resize(2)
	colors.resize(2)
	for material in materials:
		if material.shader != OBJECT_SHADER: continue
		material.set_shader_parameter("muzzle_light_count", count)
		if count > 0:
			material.set_shader_parameter("muzzle_positions_ranges", positions)
			material.set_shader_parameter("muzzle_colors", colors)

func draw_on() -> void:
	sync_pose()
	_draw_contrails()
	capture_body_outline(Ra3Mirage.CloakVisual.opacity(actor))
	if actor.has_meta("time_fracture"):
		preload("res://scripts/core/yr_signature_fx.gd").ghosts(actor,viewport.get_texture(),draw_rect,Rect2(Vector2.ZERO,viewport.size),actor.get_meta("time_fracture"))
	actor.draw_texture_rect(viewport.get_texture(),draw_rect,false,Color(1,1,1,Ra3Mirage.CloakVisual.opacity(actor)))

func muzzle() -> Vector2:
	sync_pose()
	return local_world(_cnc4_muzzle_local_pos())

func _sample_mounts(_step: float) -> void:
	pass

func _sample_chassis(_step: float) -> void:
	pass

func _cnc4_muzzle_local_pos(barrel_idx := -1) -> Vector3:
	var raw_b := int(actor.special.get("cnc4_barrel", 0)) if barrel_idx < 0 else barrel_idx
	var bname := _cnc4_muzzle_bone_name(raw_b)
	var bone: int = bone_indices.get(bname, -1)
	return rig.get_bone_global_pose(bone).origin if bone >= 0 else Vector3.ZERO

func _cnc4_muzzle_bone_name(barrel_override := -1) -> String:
	for cand in ["FXWEAPON", "FX_WEAPON01", "FX_WEAPON_01", "FX_WEAPON", "FXMUZZLE", "B_WEAPONA_FX", "B_FX01", "FXBONE_01", "TURRETFX_01", "FX_SQUIRT_01", "FXWEAPON01", "FXBONE01", "ROCKETLAUNCH01", "FXMUZZLE01", "T1_CANNON01", "FX_MUZZLE01", "T3_CANNON01", "FXCANNON01", "FXTURRETTOP01", "T2_TURRET02"]:
		if bone_indices.has(cand): return cand
	return ""

func local_world(point: Vector3) -> Vector2:
	if Ra3World3DStage.stage_active_for_actor(actor):
		return _local_world_ra3_map(point)
	return _local_world_ra2_map(point)

func _local_world_ra3_map(point: Vector3) -> Vector2:
	var p := point * hull.scale
	return actor.global_position + Vector2(p.x, p.z).rotated(actor.hull_angle) * 1.5

func _local_world_ra2_map(point: Vector3) -> Vector2:
	return actor.global_position + RA2Art.art_dir(draw_rect.position + project(hull.transform * point))

func bone_world(name: String) -> Vector2:
	var bone: int = bone_indices.get(name.to_upper(), -1)
	var point := rig.get_bone_global_pose(bone).origin if bone >= 0 else Vector3.ZERO
	return local_world(point)

func _update_contrails(delta: float) -> void:
	contrail_clock+=delta
	# FireHawkConTrail: TrailLife=15 frames, Size=1, FXCon_R/FXCon_L.
	contrails=contrails.filter(func(p):return contrail_clock-float(p.time)<=15.0/30.0)
	if actor.velocity.length()<1.0 and not _cnc4_moved:return
	sync_pose()
	if not contrails.is_empty() and actor.position.distance_to(contrails[-1].ground)>300.0:contrails.clear()
	if bone_indices.has("FXCON01") and bone_indices.has("FXCON02"):
		contrails.append({"time":contrail_clock,"ground":actor.position,"right":bone_world("FXCON01"),"left":bone_world("FXCON02")})
	elif bone_indices.has("FXCON_R") and bone_indices.has("FXCON_L"):
		contrails.append({"time":contrail_clock,"ground":actor.position,"right":bone_world("FXCON_R"),"left":bone_world("FXCON_L")})
	elif bone_indices.has("GM_RWING") and bone_indices.has("GM_LWING"):
		contrails.append({"time":contrail_clock,"ground":actor.position,"right":bone_world("GM_RWING"),"left":bone_world("GM_LWING")})
	elif bone_indices.has("FXEXHAUST01") and bone_indices.has("FXEXHAUST02"):
		contrails.append({"time":contrail_clock,"ground":actor.position,"right":bone_world("FXEXHAUST01"),"left":bone_world("FXEXHAUST02")})
	elif bone_indices.has("FX_EXHAUST03") and bone_indices.has("FX_EXHAUST04"):
		contrails.append({"time":contrail_clock,"ground":actor.position,"right":bone_world("FX_EXHAUST03"),"left":bone_world("FX_EXHAUST04")})
	elif bone_indices.has("FXENGINE01") and bone_indices.has("FXENGINE02"):
		contrails.append({"time":contrail_clock,"ground":actor.position,"right":bone_world("FXENGINE01"),"left":bone_world("FXENGINE02")})
	else:
		var side_w := Vector2.from_angle(actor.hull_angle).orthogonal() * maxf(10.0, float(actor.radius) * 0.72)
		var air_up := RA2Art.art_dir(Vector2(0.0, -float(actor._visual_lift()))) if actor.is_air else Vector2.ZERO
		contrails.append({"time":contrail_clock,"ground":actor.position,"right":actor.global_position + side_w + air_up,"left":actor.global_position - side_w + air_up})

func _draw_contrails() -> void:
	if contrail_texture==null:return
	for i in range(1,contrails.size()):
		for side in ["right","left"]:
			var a:=Iso.dir(contrails[i-1][side]-actor.global_position)
			var b:=Iso.dir(contrails[i][side]-actor.global_position)
			var normal:=a.direction_to(b).orthogonal()*1.5
			var alpha:=clampf(1.0-(contrail_clock-float(contrails[i].time))/0.5,0,1)
			actor.draw_polygon(PackedVector2Array([a-normal,b-normal,b+normal,a+normal]),PackedColorArray([Color(0.282353,0.282353,0.282353,alpha)]),PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]),contrail_texture)

func center() -> Vector2:
	sync_pose()
	return actor.global_position+RA2Art.art_dir(draw_rect.position+project(Vector3(0,8,0)))

func hits(world_point: Vector2) -> bool:
	var local:=Iso.dir(world_point-actor.global_position)
	if not draw_rect.has_point(local): return false
	if _image_frame!=Engine.get_process_frames():
		_image=viewport.get_texture().get_image();_image_frame=Engine.get_process_frames()
	if _image==null or _image.is_empty():return false
	var pixel:=Vector2i((local-draw_rect.position)/frame_size*Vector2(_image.get_size()))
	return _image.get_pixelv(pixel).a>0.15

func _movement_speed(_name: String) -> float:
	return 1.0

func _cnc4_damage_world_pos() -> Vector2:
	return actor.global_position

func _hide_faction_visuals() -> void:
	pass

func _configure_model() -> void:
	pass

func _prepare_pack(_cache_key: String, _file_prefix: String) -> void:
	pass

func _adjust_turrets() -> void:
	pass

func _adjust_lift(lift: float) -> float:
	return lift

func _stage_owns_damage() -> bool:
	return false

func _setup_lights() -> void:
	if actor.weapon.is_empty(): return
	var flash := OmniLight3D.new()
	flash.omni_range = 135.0
	flash.visible = false
	flash.light_color = Color(1.0, 0.78, 0.36)
	hull.add_child(flash)
	fire_lights.append(flash)
