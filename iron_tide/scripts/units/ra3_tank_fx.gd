extends "res://scripts/units/ra3_reaper_particles.gd"
## Tank-specific retail FXLists. Billboard, drawable and targeted streak entries
## use their own render paths so a lightning strip is never a point sprite.
const ROOT_FX="res://assets/ra3/soviet/tank_fx/"
const NativeImpact=preload("res://scripts/units/ra3_gunship_impact.gd")
static var additive_distort:Shader
static var multiply_distort:Shader
static var bank:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(ROOT_FX+"source.json"))
var emitter_materials:Dictionary={}
var visual_pending:=0.0

func _init() -> void:
	share_material_updates=true
	offsets_in_stage_3d=true

# Only this effect's identical emitter/start pairs share uniforms. Color,
# motion, size and lifetime remain per particle; effects never share clocks.
func emit(data:Dictionary,start:float,shared_material:ShaderMaterial=null) -> void:
	var materials:Dictionary=emitter_materials.get_or_add(str(data.attrs.id),{})
	super.emit(data,start,materials.get(start,shared_material))
	var row:Dictionary=rows.back()
	if not row.light:materials[start]=row.sprite.material

static func hit_point(target) -> Vector2:
	return target.art_center() if target.has_method("art_center") else Effects.hit_position(target)

static func impact_id(target,heading:float,tesla:bool) -> String:
	var group:="FactionStructureDamageFX" if target is Building else "VehicleDamageFX"
	if target is Unit:
		if AlliedAbilities.infantry(target):group="InfantryDamageFX"
		elif target.is_air_target():group="AircraftDamageFX"
	var rules:Dictionary=bank.damage[group]["SOVIET_TESLA" if tesla else "SOVIET_CANNON"]
	if rules.has("RearFX") and target is Unit:
		var angle:=absf(angle_difference(target.hull_angle,heading+PI))
		if angle>3.0*PI/4:return rules.RearFX
		if angle>PI/4:return rules.SideFX
	return rules.MajorFX

static func event(battle:Battle,point:Vector2,id:String,heading:float=0.0,anchor_actor=null,anchor_bone:String="",anchor_follow:=false,anchor_local_pos:=Vector3.INF) -> void:
	event_from(battle, point, id, bank, ROOT_FX, heading, anchor_actor, anchor_bone, true, anchor_follow, anchor_local_pos)

static func event_from(battle:Battle,point:Vector2,id:String,use_bank:Dictionary,use_folder:String,heading:float=0.0,actor=null,bone:String="",play_sound:=true,anchor_follow:=false,anchor_local_pos:=Vector3.INF,world_pos_3d:=Vector3.INF) -> void:
	if DisplayServer.get_name()=="headless" or not is_instance_valid(battle) or not battle.position_visible_to("ally",point):return
	if not use_bank.get("effects",{}).has(id):return
	emit_entries_from(battle,point,Particle.child(use_bank.effects[id],"NuggetList").children,use_bank,use_folder,heading,false,actor,bone,play_sound,anchor_follow,anchor_local_pos,world_pos_3d)

static func emit_entries(battle:Battle,point:Vector2,entries:Array,heading:float,single_burst:=false,anchor_actor=null,anchor_bone:String="",anchor_follow:=false,anchor_local_pos:=Vector3.INF) -> void:
	emit_entries_from(battle,point,entries,bank,ROOT_FX,heading,single_burst,anchor_actor,anchor_bone,true,anchor_follow,anchor_local_pos)

static func emit_entries_from(battle:Battle,point:Vector2,entries:Array,use_bank:Dictionary,use_folder:String,heading:float,single_burst:=false,actor=null,bone:String="",play_sound:=true,anchor_follow:=false,anchor_local_pos:=Vector3.INF,world_pos_3d:=Vector3.INF) -> void:
	if DisplayServer.get_name()=="headless" or not is_instance_valid(battle) or not is_instance_valid(battle.effects_root):return
	if not battle.position_visible_to("ally",point):return
	var stage_active := Ra3World3DStage.is_active_for(battle)
	var in_cam: bool = battle.stage_3d.point_in_view(point, false, 0.0, 260.0) if stage_active else Ra3World3DStage.visible_in_ra2_camera(battle, point, 160.0)
	if not in_cam:
		if play_sound and use_folder == ROOT_FX:
			for entry in entries:
				if str(entry.tag) == "Sound":
					Ra2Sfx.play("RA3_TANK_"+str(entry.attrs.Value),point)
		return
	if battle.get_tree().get_node_count_in_group(&"reaper_particles") >= 160: return
	var fx=load("res://scripts/units/ra3_tank_fx.gd").new()
	fx.world=battle;fx.position=point;fx.texture_folder=use_folder;fx.particle_bank=use_bank.particles
	var stage_anchor := Vector3.INF
	if stage_active:
		stage_anchor = _anchor_ra3_map(fx, battle, actor, bone, anchor_follow, anchor_local_pos)
		if not stage_anchor.is_finite() and world_pos_3d.is_finite():
			stage_anchor = world_pos_3d
			fx.anchor_pos_3d = stage_anchor
			fx.has_anchor_3d = true
	battle.effects_root.add_child(fx);fx.add_to_group("reaper_particles")
	var drawable:Array=[]
	var particles_dict:Dictionary = use_bank.particles
	for entry in entries:
		var attrs:Dictionary=entry.attrs
		match str(entry.tag):
			"Sound":
				if play_sound and use_folder == ROOT_FX:
					Ra2Sfx.play("RA3_TANK_"+str(attrs.Value),point)
			"TerrainScorch":
				if battle.in_water_world(point):continue
				var marks=battle.get_node_or_null("__decals")
				if marks==null:
					marks=DecalLayer.new();marks.name="__decals";marks.z_as_relative=false;marks.z_index=DepthLayers.DECAL;battle.add_child(marks)
				marks.add_scorch(point,float(attrs.get("Radius",15.0))*1.5,1.0)
			"ParticleSystem":
				if attrs.get("OnlyIfOnWater","")=="true" and not battle.in_water_world(point):continue
				if attrs.get("OnlyIfOnLand","")=="true" and battle.in_water_world(point):continue
				var pid := str(attrs.get("Particle",""))
				if not particles_dict.has(pid):continue
				var data:Dictionary=particles_dict[pid]
				if pid=="Sov_Apoc_TB_Grind":
					var sparks:=preload("res://scripts/units/ra3_apocalypse_grind.gd").new()
					sparks.setup(battle,point,heading-Iso.eff_angle(),data,preload("res://assets/ra3/soviet/tank_fx/FXWhiteTest3.png"))
					continue
				if not Particle.child(data,"Draw/Lightning").is_empty():
					continue
				var gtype := str(Particle.child(data,"Draw/Gpu").get("attrs",{}).get("GeometryType",""))
				if (gtype=="TWO_QUADS" or gtype=="TWO_CONCENTRIC_QUADS") and not Particle.child(data,"Update/RenderObject").is_empty():
					var muzzle_node := preload("res://scripts/units/ra3_tank_muzzle.gd").new()
					if stage_anchor.is_finite():
						muzzle_node.anchor_pos_3d = stage_anchor
						muzzle_node.has_anchor_3d = true
					muzzle_node.setup(battle,point,heading,data,use_folder,actor,bone)
					continue
				if data.attrs.get("Type","")=="DRAWABLE":
					drawable.append(entry)
					continue
				if str(data.attrs.get("ParticleTexture","")).is_empty() and Particle.child(data,"Draw/LightSource").is_empty():
					continue
				var delay:=maxi(1,roundi(Particle.range_value(Particle.child(data,"BurstDelay"),1)))
				var frames:=1 if single_burst else mini(45, maxi(1, int(data.attrs.get("SystemLifetime",1))))
				var prev_stride: int = int(fx.burst_stride)
				var est_burst := maxi(1, int(Particle.range_value(Particle.child(data,"BurstCount"),1)))
				var est_total := est_burst * maxi(1, ceili(float(frames) / float(delay)))
				if est_total > 96:
					fx.burst_stride = maxi(prev_stride, ceili(float(est_total) / 96.0))
				for start in range(0,frames,delay):
					fx.burst(pid,start+Particle.range_value(Particle.child(data,"InitialDelay")),heading-Iso.eff_angle() if attrs.get("OrientToObject","")=="true" else 0.0)
				fx.burst_stride = prev_stride
	if not drawable.is_empty():
		var visual=NativeImpact.new()
		visual.world=battle;visual.position=point;visual.media_folder=use_folder
		visual.heading=heading
		if stage_active:
			visual.anchor_actor_id = fx.anchor_actor_id
			visual.anchor_bone = fx.anchor_bone
			visual.anchor_follow = fx.anchor_follow
			visual.anchor_pending_sync = fx.anchor_pending_sync
			if stage_anchor.is_finite():
				visual.anchor_pos_3d = stage_anchor
				visual.has_anchor_3d = true
		battle.add_child(visual);visual.add_to_group("ra3_gunship_impacts")
		visual._build(use_bank,drawable)
	if fx.rows.is_empty():
		fx.queue_free()
	else:
		fx._process(0)

static func _anchor_ra3_map(fx, battle: Battle, actor, bone: String, anchor_follow: bool, anchor_local_pos: Vector3) -> Vector3:
	var stage_anchor := Vector3.INF
	if is_instance_valid(actor) and not (actor is Unit and actor.embarked_in != null):
		var aid: int = actor.get_instance_id()
		fx.anchor_actor_id = aid
		fx.anchor_bone = bone
		fx.anchor_follow = anchor_follow
		if anchor_local_pos.is_finite():
			stage_anchor = battle.stage_3d.actor_local_pos_3d(aid, anchor_local_pos)
		else:
			fx.anchor_pending_sync = true
			var pose: Transform3D = battle.stage_3d.actor_muzzle_pose_3d(aid, bone, -1)
			if pose != Transform3D.IDENTITY:
				stage_anchor = pose.origin
		if stage_anchor.is_finite():
			fx.anchor_pos_3d = stage_anchor
			fx.has_anchor_3d = true
	return stage_anchor

static func source_entry(id:String) -> Dictionary:
	return {"tag":"ParticleSystem","attrs":{"Particle":id,"OrientToObject":"true"}}

func burst(id:String,start:float,heading:float=0.0) -> void:
	if not particle_bank.has(id): return
	var first:=rows.size()
	super.burst(id,start,heading)
	var data:Dictionary=particle_bank[id]
	var gpu:Dictionary=Particle.child(data,"Draw/Gpu").get("attrs",{})
	var volume:=Particle.child(data,"Volume/Line")
	var cylinder:=Particle.child(data,"Volume/Cylinder/Offset")
	var sphere:=Particle.child(data,"Volume/Sphere")
	var sph_vel:=Particle.child(data,"Velocity/Spherical/Speed")
	var out_vel:=Particle.child(data,"Velocity/Outward/Speed")
	var out_other:=Particle.child(data,"Velocity/Outward/OtherSpeed")
	var is_streak := str(data.attrs.get("Type","")) == "STREAK"
	for i in range(first,rows.size()):
		var row:Dictionary=rows[i]
		if not row.light and str(gpu.get("Shader","")).to_lower()=="gpuparticledistortion.fx":
			var mat: ShaderMaterial = row.sprite.material
			mat.shader = preload("res://shaders/native_particle_distortion.gdshader")
			mat.set_shader_parameter("columns", float(gpu.get("FramesPerRow", 1)))
			mat.set_shader_parameter("frames", float(gpu.get("TotalFrames", 1)))
		if not row.light and str(gpu.get("Shader","")).to_lower()=="gpuparticledistort.fx":
			row.distorted=true
			if not row.sprite.material.has_meta("tank_distortion_configured"):
				row.sprite.material.set_meta("tank_distortion_configured",true)
				var shader:=preload("res://shaders/ra3_tank_particle_distort.gdshader")
				var blend := str(data.attrs.get("Shader", ""))
				if blend == "MULTIPLY":
					if multiply_distort == null:
						multiply_distort = Shader.new()
						multiply_distort.code = shader.code.replace("render_mode unshaded;", "render_mode unshaded, blend_mul;\n#define INVERSE_SOURCE_COLOR")
					shader = multiply_distort
				elif blend != "ALPHA":
					if additive_distort==null:
						additive_distort=Shader.new()
						additive_distort.code=shader.code.replace("render_mode unshaded;","render_mode unshaded, blend_add;")
					shader=additive_distort
				row.sprite.material.shader=shader
				var dtex := Particle.particle_texture(texture_folder, str(gpu.get("DetailTexture","")))
				if dtex != null:
					row.sprite.material.set_shader_parameter("detail_map", dtex)
				row.sprite.material.set_shader_parameter("displacement",Vector4(float(gpu.get("MiscValue1",0)),float(gpu.get("MiscValue2",0)),float(gpu.get("MiscValue3",0)),float(gpu.get("MiscValue4",0))))
				row.sprite.material.set_shader_parameter("columns",float(gpu.get("FramesPerRow",1)))
				row.sprite.material.set_shader_parameter("frames",float(gpu.get("TotalFrames",1)))
		var anchor:=Vector3.ZERO
		if not volume.is_empty():
			anchor=_vector(Particle.child(volume,"StartPoint")).lerp(_vector(Particle.child(volume,"EndPoint")),randf())
		elif not cylinder.is_empty():anchor=_vector(cylinder)
		elif not sphere.is_empty():
			var sr := float(sphere.get("attrs",{}).get("Radius",0.0))
			if sr > 0.0:
				var u := randf_range(-1.0, 1.0); var th := randf() * TAU; var rr := sqrt(maxf(0.0, 1.0 - u * u))
				anchor = Vector3(rr * cos(th), u, rr * sin(th)) * (sr * (1.0 if sphere.get("attrs",{}).get("IsHollow","") == "true" else pow(randf(), 0.333)))
		row.origin+=anchor.rotated(Vector3.UP,-heading)
		if row.velocity.is_zero_approx():
			if not sph_vel.is_empty():
				var spd := Particle.range_value(sph_vel, 0.0)
				var u2 := randf_range(-0.2, 1.0); var th2 := randf() * TAU; var rr2 := sqrt(maxf(0.0, 1.0 - u2 * u2))
				row.velocity = Vector3(rr2 * cos(th2), u2, rr2 * sin(th2)) * spd
			elif not out_vel.is_empty():
				var spd_o := Particle.range_value(out_vel, 0.0)
				var spd_y := Particle.range_value(out_other, 0.0) if not out_other.is_empty() else 0.0
				var dir_o := Vector2(row.origin.x, row.origin.z)
				if dir_o.length_squared() < 0.001: dir_o = Vector2.from_angle(randf() * TAU)
				else: dir_o = dir_o.normalized()
				row.velocity = Vector3(dir_o.x * spd_o, spd_y, dir_o.y * spd_o)
		row.gravity=float(Particle.child(data,"Physics/Default").get("attrs",{}).get("Gravity",0))
	var trail:Dictionary=Particle.child(data,"Draw/Trail")
	if trail.is_empty() and not is_streak:return
	var trail_life := float(trail.get("attrs",{}).get("TrailLife", 3.0)) if not trail.is_empty() else 2.5
	for i in range(first,rows.size()):
		var row:Dictionary=rows[i]
		if row.light: continue
		var strip:=Line2D.new()
		strip.top_level=true
		strip.texture=row.sprite.texture
		strip.texture_mode=Line2D.LINE_TEXTURE_STRETCH
		var mat:=CanvasItemMaterial.new();mat.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
		strip.material=mat;row.sprite.add_child(strip)
		row.trail=strip;row.trail_life=trail_life
		row.sprite.self_modulate.a=0

func _process(delta:float) -> void:
	if delta>0:
		if world.paused:return
		visual_pending+=delta
		if visual_pending+0.0000001<1.0/30.0:return
		delta=visual_pending
		visual_pending=0.0
	super._process(delta)
	var updated_materials:Dictionary={}
	for row in rows:
		if row.get("distorted",false) and not updated_materials.has(row.sprite.material):
			row.sprite.material.set_shader_parameter("seconds",maxf(0,age-row.start)/30)
			updated_materials[row.sprite.material]=true
		if not row.has("trail"):continue
		var t:=maxf(0.0,age-float(row.start))
		var tail:=maxf(0,t-float(row.trail_life))
		var motion:Vector3=row.velocity*(Particle.integral(t,row.drag)-Particle.integral(tail,row.drag))+row.drift*(t-tail)
		var head:Vector2=row.sprite.position
		var line:Line2D=row.trail
		line.modulate=row.sprite.modulate
		line.global_transform=global_transform
		line.visible=visible and row.sprite.visible
		line.points=PackedVector2Array([head-Vector2(motion.x,motion.z*0.5-motion.y*sqrt(0.75))*1.5,head])
		line.width=maxf(0.1,float(row.size)*1.5)

static func _vector(node:Dictionary) -> Vector3:
	var a:Dictionary=node.get("attrs",{})
	return Vector3(float(a.get("x",0)),float(a.get("z",0)),-float(a.get("y",0)))
