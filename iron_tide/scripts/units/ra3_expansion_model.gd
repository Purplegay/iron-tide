extends Ra3UnitModel
## Uprising native skin/animation renderer. Meshes and textures shared across actors.
static var resources: Dictionary = {}
var bone_indices:Dictionary={}
var source: Dictionary
var clips: Dictionary
var rig: Skeleton3D
var native_skin: Skin
var rests: Array[Transform3D] = []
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
var _cnc4_last_pos := Vector2.INF
var _cnc4_last_angle := INF
var _cnc4_moved := false
var _cnc4_move_dist := 0.0
var _cnc4_turn_dir := 0
var _cnc4_flow_time := 0.0
var _cnc4_prev_selected := false
var _cnc4_was_moving := false
var _cnc4_transition_clip := ""
var _cnc4_next_transition := ""
var _cnc4_transition_reverse := false
var _cnc4_idle_variant := ""
var _cnc4_run_variant := ""
var _cnc4_idle_cycles := 0
var _cnc4_blend_pos: Dictionary = {}
var _cnc4_blend_rot: Dictionary = {}
var _cnc4_blend_t := 0.0
var _cnc4_blend_dur := 0.0
var _cnc4_pose_valid := false
var _cnc4_wheel_angle := 0.0
var _cnc4_steer_angle := 0.0
var _cnc4_dmg_tex: Texture2D = null
var _cnc4_orig_diffuse: Array[Texture2D] = []
var _cnc4_dmg_active := false
var _cnc4_detached := false
var _cnc4_dmg_light: OmniLight3D = null
var _cnc4_charge_orb: MeshInstance3D = null
var _cnc4_charge_light: OmniLight3D = null

static func create(unit: Unit) -> Ra3UnitModel:
	if DisplayServer.get_name() == "headless" or (not unit.data.has("soviet_ra3") and not unit.data.has("cnc4_model") and not unit.unit_id in ["R3FUTURE", "R3HARBINGER"]): return null
	var result = load("res://scripts/units/ra3_expansion_model.gd").new()
	result.actor = unit
	unit.add_child(result)
	result._build()
	return result

func _build() -> void:
	bone_indices.clear()
	_is_cnc4 = actor.data.has("cnc4_model")
	folder = "res://assets/ra3/expansion/" + ("future/" if actor.unit_id == "R3FUTURE" else "harbinger/")
	if actor.data.has("soviet_ra3"): folder = "res://assets/ra3/soviet/" + actor.unit_id + "/"
	elif actor.data.has("cnc4_model"): folder = str(actor.data.cnc4_model)
	if not resources.has(folder):
		resources[folder] = {"skin": JSON.parse_string(FileAccess.get_file_as_string(folder + "skin.json")),
			"clips": JSON.parse_string(FileAccess.get_file_as_string(folder + "animations.json")), "meshes": []}
	source = resources[folder].skin
	clips = resources[folder].clips
	frame_size = Vector2(120,120) if actor.unit_id == "R3FUTURE" else Vector2(192,192)
	if actor.data.has("soviet_ra3") and actor.unit_id!="R3APOC": frame_size = Vector2(160,160)
	if actor.data.has("cnc4_model"):
		var fs := float(actor.data.get("cnc4_frame_size", 148.0))
		frame_size = Vector2(fs, fs)
	# Keep the trailing chain shoes inside the Apocalypse capture at side-on angles.
	viewport = SubViewport.new()
	viewport.size = Vector2i(512, 512) if actor.data.has("cnc4_model") else RESOLUTION
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X if actor.data.has("cnc4_model") else Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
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
		var rest := Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)), Ra3BoneAnimation.vector(b.position))
		rests.append(rest)
		rig.add_bone(str(b.name)); rig.set_bone_parent(i,int(b.parent)); rig.set_bone_rest(i,rest)
		var global_rest := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(global_rest); native_skin.add_bind(i,global_rest.affine_inverse())
		if str(b.name).to_upper() in ["B_TURRET", "TURRET_FRONT", "TURRET_FR", "TURRET_BR"] or ((actor.data.has("soviet_ra3") or _is_cnc4) and str(b.name).to_upper() in ["TURRET", "BONE_TURRET", "GH_TURRET", "T2_TURRET", "T2_TURRET02", "T3_CANNONBULK", "B_TURRET_02", "B_TURRET_03", "B_TURRET_04", "B_TURRET_05", "TURRET01", "TURRET02"]): turret_bones.append(i)
		if str(b.name).to_upper().begins_with("TURRET_PITCH_"):pitch_bones.append(i)
		if str(b.name).to_upper() in ["FX_WEAPON_01", "FX_WEAPON_02", "FXGUN_FRONT", "FXGUN_FR", "FXGUN_BR", "FX_WEAPON01", "FX_WEAPON02", "FXWEAPON", "FXWEAPON01", "FXWEAPON02", "FXTURRETTOP01", "FXTURRETTOP02", "FXTURRETBOTTOM01", "FXTURRETBOTTOM02", "FXMG01", "FXMG02", "FXCANNON01", "FXCANNON02", "FXCANNON03", "FXCANNON04"]: muzzle_bones.append(i)
	if actor.unit_id=="R3TESLA": turret_bones.assign([rig.find_bone("Bone_Turret")])
	rig.reset_bone_poses()
	var cache: Array = resources[folder].meshes
	for i in source.meshes.size():
		var part: Dictionary = source.meshes[i]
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
		if actor.data.has("cnc4_model") and part.material.has("Texture_0"):
			material.shader = Cnc4Projectile3D._get_fx_shader()
			material.set_shader_parameter("albedo_tex", Cnc4BuildingModel.load_mip_texture(folder + str(part.material["Texture_0"])))
			material.set_shader_parameter("tint", Color(0.55, 0.85, 1.0, 0.85))
			fx_materials.append(material)
		elif part.material.has("Texture_0"):
			material=preload("res://scripts/units/ra3_gunship_material.gd").create(part.native_material,part.material,folder)
			fx_materials.append(material)
		elif actor.data.has("cnc4_model"):
			Cnc4BuildingModel.setup_cnc4_surface(material, part, folder, actor._col, actor.radius <= 14.0)
			materials.append(material)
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
		if part.material.has("DiffuseTexture") or str(part.name).get_slice(".",1).begins_with("TREADS"):
			instance.layers |= BODY_MASK_LAYER
			include_body_mesh(instance)
		hull.add_child(instance); instance.skin=native_skin; instance.skeleton=instance.get_path_to(rig)
		parts[str(part.name).get_slice(".",1)]=instance
		if "FXMUZZLE" in str(part.name):instance.visible=false
	surface_lighting = preload("res://scripts/units/ra3_lighting.gd").install(world)
	camera=Camera3D.new(); world.add_child(camera); camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=frame_size.y/1.5; camera.position=Vector3(0,58,86.60254); camera.rotation_degrees.x=-30
	sync_pose(true)
	if DisplayServer.get_name()!="headless":ground_shadow = load("res://scripts/units/ra3_ground_shadow.gd").attach(self)
	if actor.data.has("cnc4_model"):
		var dmg_name := str(source.get("damage_texture", ""))
		if not dmg_name.is_empty():
			_cnc4_dmg_tex = Cnc4BuildingModel.load_mip_texture(folder + dmg_name)
		_cnc4_orig_diffuse.clear()
		for m in materials:
			_cnc4_orig_diffuse.append(m.get_shader_parameter("diffuse_map") as Texture2D)
		if actor.unit_id == "C4GDI_ORCA":
			contrail_texture = load("res://assets/cnc4/gdi/fx/FXMissileStreak.png")
		if not actor.weapon.is_empty():
			var flash := OmniLight3D.new()
			flash.omni_range = 135.0
			flash.visible = false
			flash.light_color = Color(0.45, 0.82, 1.0) if actor.unit_id in ["C4GDI_TITAN", "C4GDI_TROOPER"] else Color(1.0, 0.78, 0.36)
			hull.add_child(flash)
			fire_lights.append(flash)
		# Native 3D hull damage firelight (RA3 ra3_damage_state.gd 3D OmniLight3D pattern)
		_cnc4_dmg_light = OmniLight3D.new()
		_cnc4_dmg_light.omni_range = 115.0
		_cnc4_dmg_light.light_color = Color(1.0, 0.48, 0.14)
		_cnc4_dmg_light.light_energy = 0.0
		_cnc4_dmg_light.visible = false
		_cnc4_dmg_light.position = Vector3(0.0, 18.0, 0.0)
		hull.add_child(_cnc4_dmg_light)
		# Titan Mk.II native 3D muzzle charge orb + 3D blue point light inside hull 3D space
		if actor.unit_id == "C4GDI_TITAN":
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
		_sample()
		return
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
	if ground_shadow!=null:
		ground_shadow.shadow_camera.size=camera.size*ground_shadow.CAPTURE_SCALE
	sync_pose()
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE

func cosmetic_skeleton() -> Skeleton3D:
	return rig

func project(point: Vector3) -> Vector2:
	return frame_size*0.5+Vector2(point.x,point.z*0.5-(point.y-8.0)*sqrt(0.75))*1.5

func sync_pose(force := false) -> void:
	if not is_equal_approx(_material_map_angle, Iso.eff_angle()):
		_material_map_angle = Iso.eff_angle()
		for mat in materials:
			if mat.shader == OBJECT_SHADER or mat.shader == Cnc4BuildingModel.CNC4_SHADER:
				mat.set_shader_parameter("world_to_map", Basis(Vector3.UP, -_material_map_angle))
	if force or _last_color != actor._col:
		for mat in materials:
			mat.set_shader_parameter("house_color", actor._col)
		_last_color = actor._col
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	hull.rotation.y=Iso.eff_angle()-actor.hull_angle
	var lift := actor._visual_lift() if actor.is_air else 0.0
	if actor.unit_id == "C4GDI_MCV_SUP":
		if actor.special.has("cnc4_deploying_left"):
			var tot := maxf(0.1, float(actor.special.get("cnc4_deploying_total", 0.95)))
			lift *= clampf(float(actor.special.get("cnc4_deploying_left", 0.0)) / tot, 0.0, 1.0)
		elif _cnc4_transition_clip == "DPLY" and _cnc4_transition_reverse:
			lift *= clampf(clip_time / maxf(0.1, _cnc4_clip_duration("DPLY")), 0.0, 1.0)
	draw_rect=Rect2(-project(Vector3.ZERO)+Vector2(0,actor.radius*0.35-lift-float(actor.special.get("walker_height",0))),frame_size)

func _process(delta: float) -> void:
	if _cnc4_detached: return
	if not is_instance_valid(actor): return
	if not actor.is_visible_in_tree() or actor.embarked_in != null or not actor.get_viewport_rect().grow(220).has_point(actor.get_global_transform_with_canvas().origin):
		update_model_resolution(frame_size.x, false)
		if damage_state!=null:damage_state.suspend()
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	_animation_delta+=delta
	if _animation_delta<1.0/30.0: return
	update_model_resolution(frame_size.x * (2.0 if actor.data.has("cnc4_model") else 1.0), true)
	if not get_tree().paused and (not AlliedAbilities.frozen(actor) or (_is_cnc4 and clips.has("EMPA"))):
		clip_time+=_animation_delta
		_cnc4_flow_time+=_animation_delta
		if _is_cnc4:
			var cur_pos := actor.global_position
			var moved_dist := cur_pos.distance_to(_cnc4_last_pos) if _cnc4_last_pos.is_finite() else 0.0
			_cnc4_move_dist = moved_dist if moved_dist < 120.0 else 0.0
			_cnc4_moved = actor.velocity.length() > 1.0 or moved_dist > 0.35
			if moved_dist > 0.01 and moved_dist < 120.0:
				_cnc4_wheel_angle += moved_dist * 0.14
			var da := 0.0
			if _cnc4_last_angle != INF:
				da = angle_difference(_cnc4_last_angle, actor.hull_angle)
				_cnc4_turn_dir = 1 if da > 0.04 else (-1 if da < -0.04 else 0)
			var target_steer := clampf(-da * 5.5, -0.48, 0.48) if _cnc4_moved else 0.0
			_cnc4_steer_angle = lerpf(_cnc4_steer_angle, target_steer, minf(1.0, _animation_delta * 10.0))
			_cnc4_last_pos = cur_pos
			_cnc4_last_angle = actor.hull_angle
			var fa := float(actor.special.get("cnc4_fire_anim", 0.0))
			if fa > 0.0: actor.special["cnc4_fire_anim"] = maxf(0.0, fa - _animation_delta)
			var rec := float(actor.special.get("cnc4_recoil", 0.0))
			if rec > 0.0: actor.special["cnc4_recoil"] = maxf(0.0, rec - _animation_delta * 3.8)
			# GDIVehicleAE.xml PREATTACK_A: 泰坦主炮瞄准即将开火前 0.65s 炮口 3D 蓄力能量球+3D 蓝光+粒子
			var titan_charging := false
			var pre_left := float(actor.special.get("cnc4_preattack", 0.0))
			if actor.unit_id == "C4GDI_TITAN" and AlliedAbilities.alive(actor.attack_target) and (pre_left > 0.0 or (actor._cd_timer > 0.0 and actor._cd_timer <= 0.75)):
				var rng := float(actor.weapon.get("range", 370.0)) + 40.0
				if actor.global_position.distance_to(actor.attack_target.global_position) <= rng:
					titan_charging = true
					Cnc4GdiFx.tick_titan_chargeup(actor, bone_world("FXWEAPON01"), _animation_delta)
			if _cnc4_charge_orb != null:
				_cnc4_charge_orb.visible = titan_charging
				if _cnc4_charge_light != null:
					_cnc4_charge_light.visible = titan_charging
				if titan_charging:
					var charge_k := clampf(1.0 - pre_left / maxf(0.1, float(actor.special.get("cnc4_preattack_total", 0.65))), 0.0, 1.0) if pre_left > 0.0 else clampf(1.0 - actor._cd_timer / 0.75, 0.0, 1.0)
					var w_idx: int = bone_indices.get("FXWEAPON01", 0)
					var w_pos := rig.get_bone_global_pose(w_idx).origin
					_cnc4_charge_orb.position = w_pos
					var pulse := (0.45 + 1.05 * charge_k) * (1.0 + 0.16 * sin(_cnc4_flow_time * 28.0))
					_cnc4_charge_orb.scale = Vector3.ONE * pulse
					if _cnc4_charge_light != null:
						_cnc4_charge_light.position = w_pos
						_cnc4_charge_light.light_energy = 1.8 + 4.0 * charge_k
			# GDIVehicleV.xml MOVING: 猎手坦克移动车轮扬尘 GDIWheelDustLight
			if actor.unit_id == "C4GDI_HUNTER" and _cnc4_moved:
				Cnc4GdiFx.tick_wheel_dust(actor, _animation_delta)
			# EA REALLYDAMAGED: HP <= 50% 切换原版 *_DMG 焦黑破损贴图 + 3D 受损摇曳火光 + 黑烟/烈焰粒子
			var hp_frac := clampf(actor.hp / maxf(1.0, actor.max_hp), 0.0, 1.0)
			if hp_frac <= 0.50:
				set_cnc4_damaged(true)
				Cnc4GdiFx.tick_damage_fx(actor, actor.global_position, actor.radius, hp_frac, _animation_delta, actor._visual_lift() if actor.is_air else 0.0)
				if _cnc4_dmg_light != null:
					_cnc4_dmg_light.visible = true
					_cnc4_dmg_light.light_energy = (1.8 + 1.4 * (1.0 - hp_frac * 2.0)) * (0.75 + 0.25 * sin(_cnc4_flow_time * 19.0))
			else:
				if hp_frac > 0.56 and _cnc4_dmg_active:
					set_cnc4_damaged(false)
				if _cnc4_dmg_light != null:
					_cnc4_dmg_light.visible = false
		tread_distance+=actor.velocity.length()*_animation_delta*0.004
		_sample(_animation_delta)
		if actor.unit_id=="R3HARBINGER" or actor.unit_id=="C4GDI_ORCA":_update_contrails(_animation_delta)
		if damage_state!=null: damage_state.tick(_animation_delta)
	_animation_delta=0.0
	sync_pose()
	for material in materials:
		material.set_shader_parameter("house_color",actor._col)
		material.set_shader_parameter("tread_offset",fposmod(tread_distance,1.0))
		if material.shader == Cnc4BuildingModel.CNC4_SHADER:
			material.set_shader_parameter("flow_time", _cnc4_flow_time)
	for material in fx_materials:material.set_shader_parameter("age",clip_time)
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	if body_mask!=null:body_mask.render_target_update_mode=SubViewport.UPDATE_ONCE
	actor.queue_redraw()

func set_cnc4_damaged(damaged: bool) -> void:
	if _cnc4_dmg_active == damaged:
		return
	_cnc4_dmg_active = damaged
	for i in materials.size():
		var m: ShaderMaterial = materials[i]
		if m.shader != Cnc4BuildingModel.CNC4_SHADER:
			continue
		if damaged and _cnc4_dmg_tex != null:
			m.set_shader_parameter("diffuse_map", _cnc4_dmg_tex)
		elif not damaged and i < _cnc4_orig_diffuse.size() and _cnc4_orig_diffuse[i] != null:
			m.set_shader_parameter("diffuse_map", _cnc4_orig_diffuse[i])
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func sample_cnc4_death(cname: String, elapsed: float, roll := 0.0, pitch := 0.0, sink := 0.0) -> void:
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
	if to_clip in ["ATKA", "BLDA"]:
		return 0.06
	if to_clip in ["BATA", "BATB"]:
		return 0.28 if actor.unit_id == "C4GDI_TROOPER" else 0.17
	if to_clip in ["DSEL", "DSELB", "ABTA"]:
		return 0.18 if actor.unit_id == "C4GDI_TROOPER" else 0.32
	if to_clip in ["ACLA", "DCLA", "MOVA", "MOVD", "RUNA", "RUNB", "RUNC", "RUND", "TRNL", "TRNR", "TKFA", "LNDA"]:
		return 0.42 if actor.unit_id == "C4GDI_ORCA" else 0.24
	if to_clip in ["AIDA", "AIDB", "AIDD", "BIDA", "IDLA", "AIFA", "AIFB", "AIFC", "BIFA", "BIFB", "EMPA"]:
		return 0.38
	return 0.22

func _cnc4_capture_blend_from(dur: float) -> void:
	_cnc4_blend_pos.clear()
	_cnc4_blend_rot.clear()
	_cnc4_blend_t = 0.0
	_cnc4_blend_dur = dur
	if dur <= 0.0 or rig == null:
		return
	for i in rig.get_bone_count():
		_cnc4_blend_pos[i] = rig.get_bone_pose_position(i)
		_cnc4_blend_rot[i] = rig.get_bone_pose_rotation(i)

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

func _cnc4_pick_clip(step: float) -> String:
	var firing := float(actor.special.get("cnc4_fire_anim", 0.0)) > 0.0
	var hp_frac := clampf(actor.hp / maxf(1.0, actor.max_hp), 0.0, 1.0)
	var really_damaged := hp_frac <= 0.50
	# EA XML AFFECTED_BY_EMP (Titan EMPA)
	if AlliedAbilities.frozen(actor) and clips.has("EMPA"):
		return "EMPA"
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
	# EA XML COMING_OUT_OF_FACTORY: Titan BLDA / Orca TKFA on factory exit
	if actor.special.get("cnc4_coming_out", false):
		actor.special.erase("cnc4_coming_out")
		if actor.unit_id == "C4GDI_TITAN" and clips.has("BLDA"):
			_cnc4_transition_clip = "BLDA"
			_cnc4_transition_reverse = false
		elif actor.unit_id == "C4GDI_ORCA" and clips.has("TKFA"):
			_cnc4_transition_clip = "TKFA"
			_cnc4_transition_reverse = false
	# Deploy stage 1 (MCV -> Building: GUX_Crawler*_DPLY ONCE forward crouch/land)
	if float(actor.special.get("cnc4_deploying_left", 0.0)) > 0.0 and clips.has("DPLY"):
		_cnc4_transition_clip = "DPLY"
		_cnc4_next_transition = ""
		_cnc4_transition_reverse = false
		return "DPLY"
	# Repack stage 2 (Building -> MCV: GUX_Crawler*_DPLY ONCE_BACKWARDS stand-up/liftoff)
	if actor.special.get("cnc4_repack_anim", false):
		actor.special.erase("cnc4_repack_anim")
		if clips.has("DPLY"):
			_cnc4_transition_clip = "DPLY"
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = true
	# Detect selection change -> EA XML TRANS_IdleToSelected (BATA/BATB) & Titan 2-stage DSEL/DSELB -> ABTA / Trooper ABTA
	var sel: bool = actor.selected
	if sel != _cnc4_prev_selected:
		if not _cnc4_moved and not firing:
			if sel and (clips.has("BATA") or clips.has("BATB")) and clip_name in ["BIDA", "BIFA", "BIFB", "ABTA", "DSEL", "DSELB", ""]:
				_cnc4_transition_clip = "BATB" if (clips.has("BATB") and randf() < 0.45) else "BATA"
				_cnc4_next_transition = ""
				_cnc4_transition_reverse = false
				_cnc4_idle_variant = ""
			elif not sel and clip_name in ["AIDA", "AIDB", "AIFA", "AIFB", "AIFC", "BATA", "BATB"]:
				if clips.has("DSEL") and clips.has("ABTA"):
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
		if _cnc4_moved and clips.has("ACLA") and not firing and _cnc4_transition_clip != "TKFA":
			_cnc4_transition_clip = "ACLA"
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = false
		elif not _cnc4_moved and clips.has("DCLA") and not firing:
			_cnc4_transition_clip = "DCLA"
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = false
		_cnc4_was_moving = _cnc4_moved

	# High priority: firing ATKA (ONCE)
	if firing and clips.has("ATKA"):
		_cnc4_transition_clip = ""
		_cnc4_next_transition = ""
		_cnc4_idle_variant = ""
		return "ATKA"

	# Active transition clip (BLDA / TKFA / BATA / BATB / DSEL / DSELB / ABTA / ACLA / DCLA / DPLY)
	if not _cnc4_transition_clip.is_empty():
		var interrupt_by_move := _cnc4_moved and _cnc4_transition_clip in ["BATA", "BATB", "DSEL", "DSELB", "ABTA", "DCLA"]
		var interrupt_by_stop := (not _cnc4_moved) and _cnc4_transition_clip == "ACLA"
		var speed_fac := 0.6 if (_cnc4_transition_clip == "DPLY" and _cnc4_transition_reverse and actor.unit_id == "C4GDI_MCV_SUP") else 1.0
		var dur_t := _cnc4_clip_duration(_cnc4_transition_clip) / speed_fac
		var done := (clip_name == _cnc4_transition_clip and clip_time >= dur_t - 0.03)
		if interrupt_by_move or interrupt_by_stop or not clips.has(_cnc4_transition_clip):
			_cnc4_transition_clip = ""
			_cnc4_next_transition = ""
			_cnc4_transition_reverse = false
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

	# Movement & turning (with EA XML REALLYDAMAGED limp/damaged movement: RUND / MOVD)
	if _cnc4_moved:
		_cnc4_idle_variant = ""
		if _cnc4_turn_dir < 0 and clips.has("TRNL") and actor.unit_id == "C4GDI_ORCA":
			return "TRNL"
		if _cnc4_turn_dir > 0 and clips.has("TRNR") and actor.unit_id == "C4GDI_ORCA":
			return "TRNR"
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
	elif _cnc4_turn_dir < 0 and clips.has("TRNL"):
		_cnc4_idle_variant = ""
		return "TRNL"
	elif _cnc4_turn_dir > 0 and clips.has("TRNR"):
		_cnc4_idle_variant = ""
		return "TRNR"

	# Damaged idle (Orca / Support Crawler AIDD)
	if really_damaged and clips.has("AIDD"):
		return "AIDD"

	# Idle / Selected idle with full EA XML fidget variants (AIDB/AIFA/AIFB/AIFC & BIFA/BIFB)
	var base_idle := "AIDA" if (sel and clips.has("AIDA")) else ("BIDA" if clips.has("BIDA") else ("IDLA" if clips.has("IDLA") else ("AIDA" if clips.has("AIDA") else "")))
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

func _sample(step: float=0.0) -> void:
	if actor.unit_id=="R3HARBINGER":
		_sample_gunship(step)
		return
	var name := "MOVA" if actor.velocity.length()>1.0 else ("AIDA" if actor.selected else "BIDA")
	if actor.special.has("ra3_riot_point"):name="ATKD"
	elif float(actor.special.get("ra3_fire_anim",0.0))>0.0:name="ATKE" if int(actor.special.get("ra3_barrel",0))%2==0 else "ATKF"
	# DEPLOY exists in the include but neither active XML state calls it.
	if actor.unit_id == "R3HARBINGER": name=""
	if actor.unit_id == "R3FUTURE":
		name=_future_clip()
	var reaper_frame:=0.0
	if actor.unit_id=="R3REAPER":
		if reaper_pose==null:reaper_pose=preload("res://scripts/units/ra3_reaper_pose.gd").new()
		reaper_frame=reaper_pose.advance(self,step)
		name=reaper_pose.clip
	elif actor.unit_id=="R3APOC":
		name="MOVA" if actor.velocity.length()>1.0 else "IDLA"
		if actor.special.get("soviet_mode",false): name+="_DOOROPEN"
		var phase:float=actor.special.get("door_phase",1.0 if actor.special.get("soviet_mode",false) else 0.0)
		if phase>0 and phase<1:name="DOOROPEN"
	elif actor.unit_id=="R3TESLA":name=""
	elif actor.data.has("cnc4_model"):
		name = _cnc4_pick_clip(step)

	if name != clip_name:
		if actor.data.has("cnc4_model") and _cnc4_pose_valid and rig != null:
			_cnc4_capture_blend_from(_cnc4_blend_duration(clip_name, name))
		clip_name=name
		clip_time=0.0
	rig.reset_bone_poses()
	if clips.has(name):
		var data: Dictionary=clips[name]
		var total_frames := maxf(1.0, float(data.frames))
		var fps := maxf(1.0, float(data.fps))
		var frame := fposmod(clip_time * fps, total_frames)
		if name=="DOOROPEN":frame=float(actor.special.door_phase)*(total_frames-1.0)
		if reaper_pose!=null:frame=reaper_frame
		if not selection_transition.is_empty():frame=minf(clip_time*fps,total_frames-1.0)
		if _is_cnc4:
			var speed_mul := 1.0
			if name == "DPLY" and actor.special.has("cnc4_deploying_left"):
				var dtot := maxf(0.1, float(actor.special.get("cnc4_deploying_total", 0.75)))
				var dprog := clampf(1.0 - float(actor.special.get("cnc4_deploying_left", 0.0)) / dtot, 0.0, 1.0)
				frame = (total_frames - 1.0) * dprog
				Cnc4GdiFx.tick_unpack_dust(actor, actor.global_position, actor.radius, step, true)
			else:
				if name == "DPLY" and actor.unit_id == "C4GDI_MCV_SUP":
					speed_mul = 0.72 if _cnc4_transition_reverse else 1.0
				elif name in ["RUNA", "RUNB", "RUNC", "RUND", "MOVA", "MOVD"] and _cnc4_move_dist > 0.01 and step > 0.001:
					var ea_dist := 75.0
					match actor.unit_id:
						"C4GDI_TITAN": ea_dist = 76.0 if name == "RUND" else 72.0
						"C4GDI_MCV": ea_dist = 150.0 if name == "MOVD" else 300.0
						"C4GDI_MCV_DEF": ea_dist = 80.0
						_: ea_dist = 0.0
					if ea_dist > 0.0:
						var cycle_sec := total_frames / maxf(1.0, fps)
						var cur_spd := _cnc4_move_dist / step
						speed_mul = clampf((cur_spd * cycle_sec) / (ea_dist * 0.85), 0.55, 1.85)
						frame = fposmod(clip_time * fps * speed_mul, total_frames)
				if name == _cnc4_transition_clip and _cnc4_transition_reverse:
					frame = maxf(0.0, (total_frames - 1.0) - minf(clip_time * fps * speed_mul, total_frames - 1.0))
				elif name in ["ATKA", "BLDA", "TKFA", "LNDA", "BATA", "BATB", "DSEL", "DSELB", "ABTA", "ACLA", "DCLA", "DPLY", "AIDB", "AIFA", "AIFB", "AIFC", "BIFA", "BIFB"]:
					frame = minf(clip_time * fps * speed_mul, total_frames - 1.0)
		if actor.unit_id=="R3FUTURE":
			if selection_transition=="BATB" and future_reverse:frame=total_frames-1.0-frame
			elif selection_transition.is_empty() and requested_clip.begins_with("LASER"):frame=total_frames-1.0
			elif name in ["ATKE","ATKF"]:frame=minf(float(actor.special.get("ra3_attack_age",0.0))*fps,total_frames-1.0)
		_sample_channels(data,frame)
		if name=="AIDB":_sample_landing()
	if actor.data.has("cnc4_model") and rig != null:
		_cnc4_apply_blend(step)
		_cnc4_pose_valid = true

	if reaper_pose!=null:
		reaper_pose.blend(self)
		reaper_pose.aim_grenades(self,step)
	if actor.data.has("cnc4_model") and not turret_bones.is_empty():
		rig.force_update_all_bone_transforms()
	for b in turret_bones:
		if reaper_pose!=null and (reaper_pose.clip_poses.has(b) or not AlliedAbilities.alive(actor.attack_target)):continue
		var yaw: float=actor.hull_angle-actor.turret_angle
		if actor.unit_id=="R3HARBINGER":
			var front:=str(source.bones[b].name).to_upper()=="TURRET_FRONT"
			var natural:=0.0 if front else PI/2.0
			# Simulation owns rotation; render rate cannot change firing readiness.
			gunship_yaw[b]=float(actor.special.get("ra3_aim_front" if front else ("ra3_aim_rear" if str(source.bones[b].name).to_upper()=="TURRET_BR" else "ra3_aim_side"),natural))
			yaw=gunship_yaw[b]
		if _is_cnc4:
			var t_yaw := yaw
			if str(source.bones[b].name).to_upper() == "T2_TURRET02":
				t_yaw += PI # EA XML GDICrawlerCVehicle: TurretArtAngle="180d"
			var parent_idx := rig.get_bone_parent(b)
			var parent_rot := rig.get_bone_global_pose(parent_idx).basis.get_rotation_quaternion() if parent_idx >= 0 else Quaternion.IDENTITY
			var local_up := (parent_rot.inverse() * Vector3.UP).normalized()
			rig.set_bone_pose_rotation(b, (Quaternion(local_up, t_yaw) * rig.get_bone_pose_rotation(b)).normalized())
		else:
			rig.set_bone_pose_rotation(b,Quaternion(Vector3.UP,yaw)*rests[b].basis.get_rotation_quaternion())
	if actor.unit_id in ["R3APOC","R3TESLA"] or (actor.unit_id=="R3REAPER" and actor.special.get("walker_deployed",false)):
		if tank_pose==null:tank_pose=preload("res://scripts/units/ra3_tank_presentation.gd").new()
		tank_pose.present(self,step)
	if _is_cnc4:
		var rec := float(actor.special.get("cnc4_recoil", 0.0))
		if rec > 0.0:
			var recoil_bones := ["BARREL"]
			if actor.unit_id == "C4GDI_TITAN":
				var twin_on := int(actor.veteran_level) >= 2 or Cnc4GdiAbilities.is_active(actor, "allied_cnc4_twin_laser")
				recoil_bones = ["VF_CANN3", "VF_CANN5"] if twin_on else ["VF_CANN3"]
			for bkey in recoil_bones:
				if bone_indices.has(bkey):
					var bi: int = bone_indices[bkey]
					rig.set_bone_pose_position(bi, rig.get_bone_pose_position(bi) + rests[bi].basis * Vector3(-rec * 4.2, 0.0, 0.0))
		if actor.unit_id == "C4GDI_HUNTER":
			# Hunter chassis faces +X, up is +Y, left-right wheel axle is +Z (Vector3.BACK).
			# Negative angle around +Z rolls the top of each tire forward toward +X.
			for wi in range(1, 9):
				var wkey := "TIRE%02d" % wi
				if bone_indices.has(wkey):
					var widx: int = bone_indices[wkey]
					var steer := Quaternion(Vector3.UP, _cnc4_steer_angle) if wi <= 2 else Quaternion.IDENTITY
					var roll := Quaternion(Vector3.BACK, -_cnc4_wheel_angle)
					rig.set_bone_pose_rotation(widx, (rests[widx].basis.get_rotation_quaternion() * steer * roll).normalized())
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
			var fa := float(actor.special.get("cnc4_fire_anim", 0.0))
			var fl := fire_lights[0]
			fl.visible = fa > 0.32
			fl.light_energy = 4.2 * ((fa - 0.32) / 0.20) if fl.visible else 0.0
			if fl.visible:
				var mb_name := _cnc4_muzzle_bone_name()
				var mb_idx: int = bone_indices.get(mb_name, 0)
				fl.position = rig.get_bone_global_pose(mb_idx).origin + Vector3.UP * 8.0
	rig.force_update_all_bone_transforms()
	if actor.unit_id=="R3HARBINGER":_gunship_pose(step)
	elif actor.unit_id=="R3FUTURE":_future_effects()
	if not fire_lights.is_empty(): _sync_surface_muzzle_lights()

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

func _sample_channels(data:Dictionary,frame:float) -> void:
	var use_rest_basis := _is_cnc4 or (is_instance_valid(actor) and actor.unit_id=="R3REAPER")
	var pos_offsets: Dictionary = {}
	for channel: Dictionary in data.channels:
		if channel.type=="Visibility": continue
		var b:=int(channel.bone); var values: Array=channel.frames
		var cursor:=clampf(frame,0.0,values.size()-1.0); var lo:=int(cursor); var hi:=mini(lo+1,values.size()-1)
		if channel.type=="Orientation":
			var q:=Ra3BoneAnimation.quaternion(values[lo]).slerp(Ra3BoneAnimation.quaternion(values[hi]),cursor-lo)
			rig.set_bone_pose_rotation(b,(rests[b].basis.get_rotation_quaternion()*Quaternion(q.x,q.z,-q.y,q.w)).normalized())
		else:
			var amount:=lerpf(float(values[lo]),float(values[hi]),cursor-lo)
			if use_rest_basis:
				var off: Vector3 = pos_offsets.get(b, Vector3.ZERO)
				match str(channel.type):
					"XTranslation": off.x += amount
					"YTranslation": off.z -= amount
					"ZTranslation": off.y += amount
				pos_offsets[b] = off
			else:
				var delta_pos:=Vector3.ZERO
				match str(channel.type):
					"XTranslation":delta_pos.x=amount
					"YTranslation":delta_pos.z=-amount
					"ZTranslation":delta_pos.y=amount
				rig.set_bone_pose_position(b,rig.get_bone_pose_position(b)+delta_pos)
	if use_rest_basis:
		for b_key in pos_offsets.keys():
			var bi := int(b_key)
			rig.set_bone_pose_position(bi, rests[bi].origin + rests[bi].basis * (pos_offsets[b_key] as Vector3))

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

func draw_on() -> void:
	sync_pose()
	_draw_contrails()
	capture_body_outline(Ra3Mirage.CloakVisual.opacity(actor))
	if actor.has_meta("time_fracture"):
		preload("res://scripts/core/yr_signature_fx.gd").ghosts(actor,viewport.get_texture(),draw_rect,Rect2(Vector2.ZERO,viewport.size),actor.get_meta("time_fracture"))
	actor.draw_texture_rect(viewport.get_texture(),draw_rect,false,Color(1,1,1,Ra3Mirage.CloakVisual.opacity(actor)))

func muzzle() -> Vector2:
	sync_pose()
	var barrel:=int(actor.special.get("ra3_barrel",0))%2
	var name: String
	if actor.unit_id=="R3FUTURE":name=("FX_WEAPON_0" if actor.special.has("ra3_riot_point") else "FX_LASER0")+str(barrel+1)
	else:name="FXGUN_FRONT" if actor.special.get("ra3_gun_mode",false) else ("FXGUN_FR" if barrel==0 else "FXGUN_BR")
	if actor.unit_id=="R3APOC": name="FX_HARPOON" if actor.special.get("soviet_mode",false) else "FX_MUZZLEFLASH%02d"%(barrel+1)
	elif actor.unit_id=="R3TESLA": name="FX_WEAPON_%02d"%(barrel+1)
	elif actor.unit_id=="R3REAPER": name=str(actor.special.get("soviet_muzzle","FX_ROCKET01"))
	elif actor.data.has("cnc4_model"):
		name = _cnc4_muzzle_bone_name()
	return bone_world(name)

func _cnc4_muzzle_bone_name() -> String:
	var b := int(actor.special.get("cnc4_barrel", 0)) % 2
	if actor.unit_id == "C4GDI_TITAN":
		var k := ("FXWEAPON01" if b == 0 else "FXWEAPON02") if int(actor.veteran_level) >= 2 else "FXWEAPON01"
		if bone_indices.has(k): return k
	elif actor.unit_id == "C4GDI_ORCA":
		var k := "FXWEAPON01" if b == 0 else "FXWEAPON02"
		if bone_indices.has(k): return k
	elif actor.unit_id == "C4GDI_HUNTER":
		if bone_indices.has("BARREL"): return "BARREL"
	for cand in ["FXWEAPON", "FX_WEAPON01", "FX_WEAPON_01", "B_WEAPONA_FX", "FXWEAPON01", "FX_MUZZLE01", "T3_CANNON01", "FXCANNON01", "FXTURRETTOP01", "T2_TURRET02"]:
		if bone_indices.has(cand): return cand
	return ""

func bone_world(name: String) -> Vector2:
	var bone:int=bone_indices.get(name,-1)
	var point:=rig.get_bone_global_pose(bone).origin if bone>=0 else Vector3.ZERO
	return actor.global_position+RA2Art.art_dir(draw_rect.position+project(hull.transform*point))

func _update_contrails(delta: float) -> void:
	contrail_clock+=delta
	# FireHawkConTrail: TrailLife=15 frames, Size=1, FXCon_R/FXCon_L.
	contrails=contrails.filter(func(p):return contrail_clock-float(p.time)<=15.0/30.0)
	if actor.velocity.length()<1.0 and not _cnc4_moved:return
	sync_pose()
	if not contrails.is_empty() and actor.position.distance_to(contrails[-1].ground)>300.0:contrails.clear()
	if actor.unit_id == "C4GDI_ORCA":
		contrails.append({"time":contrail_clock,"ground":actor.position,"right":bone_world("FXCON01"),"left":bone_world("FXCON02")})
	else:
		contrails.append({"time":contrail_clock,"ground":actor.position,"right":bone_world("FXCON_R"),"left":bone_world("FXCON_L")})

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
