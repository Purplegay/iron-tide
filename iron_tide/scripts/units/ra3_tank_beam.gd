extends Node2D
## Endpoints follow the actual muzzle and target. Destroyed targets retain
## their last hit point for lightning already emitted by the two coils.
const FX=preload("res://scripts/units/ra3_tank_fx.gd")
const P=preload("res://scripts/units/ra3_gunship_impact.gd")
const LIGHTNING_MATERIAL=preload("res://shaders/ra3_tesla_streak.tres")
var battle:Battle
var source:WeakRef
var target:WeakRef
var muzzle_name:String
var spectrum:=false
var harpoon:=false
var coil_link:=false
var age:=0.0
var end_point:Vector2
var layers:Array[Dictionary]=[]
var tip_times:Dictionary={}
var custom_bank:Dictionary={}
var custom_folder:String=""
var custom_fx_id:String=""
var custom_lasers:Array=[]
var custom_duration:float=-1.0
var width_scale:float=1.0
var follow_target:=true
var leech_mode:=false
static var _leech_glow_tex:Texture2D = null

static func leech_glow_texture() -> Texture2D:
	if _leech_glow_tex == null:
		_leech_glow_tex = load("res://assets/ra3/soviet/tank_fx/FXLenzFlare01.png")
	return _leech_glow_tex

static func spawn(unit,victim,tractor:bool,link:bool=false):
	if DisplayServer.get_name()=="headless":return null
	var world=unit._battle_world()
	if not world.position_visible_to("ally",unit.position):return null
	var node=load("res://scripts/units/ra3_tank_beam.gd").new()
	node.battle=world;node.source=weakref(unit);node.target=weakref(victim);node.harpoon=tractor;node.coil_link=link
	node.spectrum=not tractor and not link and Effects.Looks.current(unit)=="spectrum"
	node.position=unit._weapon_muzzle();node.end_point=node.endpoint(victim)
	node.muzzle_name="FX_HARPOON" if tractor else "FX_WEAPON_%02d"%(int(unit.special.ra3_barrel)+1)
	world.effects_root.add_child(node);node.add_to_group("reaper_particles")
	node.build()
	node._process(0)
	return node

static func spawn_custom(world:Battle, actor, victim_or_point, muzzle_pos:Vector2, bone:String, bank_data:Dictionary, folder:String, laser_specs:Array, fx_id:String="", duration_sec:float=-1.0, w_scale:float=1.0):
	if DisplayServer.get_name()=="headless" or not is_instance_valid(world) or not is_instance_valid(world.effects_root):return null
	var end_p:Vector2
	if victim_or_point is Vector2:
		end_p = victim_or_point
	elif is_instance_valid(victim_or_point):
		end_p = FX.hit_point(victim_or_point)
	else:
		return null
	if not world.position_visible_to("ally", muzzle_pos) and not world.position_visible_to("ally", end_p):return null
	var node=load("res://scripts/units/ra3_tank_beam.gd").new()
	node.battle=world
	node.source=weakref(actor) if is_instance_valid(actor) else null
	node.target=weakref(victim_or_point) if (not (victim_or_point is Vector2) and is_instance_valid(victim_or_point)) else null
	node.harpoon=not laser_specs.is_empty()
	node.position=muzzle_pos
	node.end_point=end_p
	node.muzzle_name=bone
	node.custom_bank=bank_data
	node.custom_folder=folder
	node.custom_fx_id=fx_id
	node.custom_lasers=laser_specs
	node.custom_duration=duration_sec
	node.width_scale=w_scale
	node.follow_target=not (victim_or_point is Vector2)
	world.effects_root.add_child(node);node.add_to_group("reaper_particles")
	node.build()
	node._process(0)
	return node

func build() -> void:
	var use_bank:Dictionary = custom_bank if not custom_bank.is_empty() else FX.bank
	var use_folder:String = custom_folder if not custom_folder.is_empty() else FX.ROOT_FX
	if harpoon:
		var specs:Array = custom_lasers if not custom_lasers.is_empty() else use_bank.lasers
		for spec in specs:
			var a:Dictionary=spec.attrs
			var maps:Array = spec.get("maps", [])
			if maps.is_empty(): continue
			var m0_path := use_folder + str(maps[0])
			var m1_path := use_folder + str(maps[1] if maps.size() > 1 else maps[0])
			var tex0:Texture2D = load(m0_path)
			var tex1:Texture2D = load(m1_path)
			if tex0 == null: continue
			var line:=Line2D.new();add_child(line);line.width=float(a.get("LaserWidth", 6.0))*1.5*width_scale
			line.texture=tex0
			var shader:=ShaderMaterial.new();shader.shader=preload("res://shaders/ra3_harpoon.gdshader")
			shader.set_shader_parameter("beam_map",tex0)
			shader.set_shader_parameter("cloud_map",tex1 if tex1 != null else tex0)
			var em_arr:Array = spec.get("emissive", [2.0, 2.0, 2.0])
			var em_v := Vector3(float(em_arr[0]), float(em_arr[1] if em_arr.size() > 1 else em_arr[0]), float(em_arr[2] if em_arr.size() > 2 else em_arr[0]))
			shader.set_shader_parameter("emissive",em_v)
			shader.set_shader_parameter("tile",Vector2(float(a.get("Texture1_VTile", 1.0)),float(a.get("Texture2_VTile", 1.0))))
			shader.set_shader_parameter("scroll",Vector2(float(a.get("Texture1_VScrollRate", 0.0)),float(a.get("Texture2_VScrollRate", 0.0))))
			line.texture_mode=Line2D.LINE_TEXTURE_STRETCH;line.material=shader
			layers.append({"line":line})
	else:
		var fx_key:String = custom_fx_id if not custom_fx_id.is_empty() else str(use_bank.tesla)
		if not use_bank.effects.has(fx_key): return
		for entry in P.child(use_bank.effects[fx_key],"NuggetList").children:
			if entry.tag != "ParticleSystem": continue
			var pid := str(entry.attrs.get("Particle", ""))
			if not use_bank.particles.has(pid): continue
			var data:Dictionary=use_bank.particles[pid]
			var lnode := P.child(data,"Draw/Lightning")
			if lnode.is_empty(): continue
			var line:=Line2D.new();add_child(line)
			line.texture=Effects.Looks.SPECTRUM if spectrum else P.particle_texture(use_folder, str(data.attrs.ParticleTexture))
			line.texture_mode=Line2D.LINE_TEXTURE_STRETCH
			if not spectrum:line.material=LIGHTNING_MATERIAL
			line.width=P.range_value(P.child(data,"Size"),1)*1.5*width_scale
			var waves:Array=[]
			for set_ in lnode.children:
				if set_.tag=="RandomSet":
					var begin:=Vector3(P.range_value(P.child(set_,"StartAmplitude")),P.range_value(P.child(set_,"StartFrequency")),P.range_value(P.child(set_,"StartPhase")))
					var change:=Vector3(P.range_value(P.child(set_,"EndAmplitudeChange")),P.range_value(P.child(set_,"EndFrequencyChange")),P.range_value(P.child(set_,"EndPhaseChange")))
					waves.append({"begin":begin,"change":change})
			var start:=P.range_value(P.child(data,"InitialDelay"))/30.0
			var life:=P.range_value(P.child(data,"Lifetime"))/30.0
			layers.append({"line":line,"data":data,"waves":waves,"start":start,"duration":life+(float(data.attrs.get("SystemLifetime",1))-1)/30.0,"scale":P.range_value(P.child(P.child(data,"Colors"),"ColorScale"),1)})

func _process(dt:float) -> void:
	if not is_instance_valid(battle) or battle.paused:return
	var unit=source.get_ref() if source != null else null
	var victim=target.get_ref() if target != null else null
	var is_custom_laser := harpoon and not custom_lasers.is_empty()
	if harpoon and not is_custom_laser and (not AlliedAbilities.alive(unit) or not AlliedAbilities.alive(victim) or unit.special.get("harpoon_target")!=victim or not unit.special.get("soviet_mode",false)):
		queue_free();return
	if leech_mode and (not AlliedAbilities.alive(unit) or not AlliedAbilities.alive(victim) or not unit.special.get("t1_mode",false)):
		queue_free();return
	if is_custom_laser and custom_duration > 0.0 and age >= custom_duration:
		queue_free();return
	if AlliedAbilities.alive(unit):
		if unit is Unit and unit._ra3_model!=null and not muzzle_name.is_empty():
			var bw:Vector2 = unit._ra3_model.bone_world(muzzle_name)
			if bw.is_finite() and not bw.is_zero_approx(): position = bw
			else: position = unit._weapon_muzzle()
		elif unit is Building:
			if unit._cnc4_model != null and not muzzle_name.is_empty() and unit._cnc4_model.has_method("bone_world"):
				var bbw: Vector2 = unit._cnc4_model.bone_world(muzzle_name)
				if bbw.is_finite(): position = bbw
				else: position = unit._weapon_muzzle()
			else:
				position = unit._weapon_muzzle()
	if follow_target and AlliedAbilities.alive(victim):end_point=endpoint(victim)
	visible=battle.position_visible_to("ally",position) or battle.position_visible_to("ally",end_point)
	if harpoon and not is_custom_laser and AlliedAbilities.alive(unit) and AlliedAbilities.alive(victim):
		visible=visible and unit._weapon_aligned(victim)
	age+=BattleClock.native_visual_delta(dt)
	rotation=Iso.eff_angle();scale=Iso.up()
	var end:=Iso.dir(end_point-position)
	var alive_layer:=false
	for row in layers:
		var line:Line2D=row.line
		if harpoon:
			line.points=PackedVector2Array([Vector2.ZERO,end])
			line.material.set_shader_parameter("age",age)
			if is_custom_laser and custom_duration > 0.0:
				var fade := clampf((custom_duration - age) / minf(0.15, custom_duration * 0.4), 0.0, 1.0)
				line.modulate.a = fade
			alive_layer=true
			continue
		var t:float=age-row.start
		line.visible=t>=0 and t<row.duration
		alive_layer=alive_layer or t<row.duration
		if not line.visible:continue
		var color:=P.color_at(row.data,t/row.duration*100.0)
		line.default_color=(Color.WHITE if spectrum else color)*float(row.scale);line.default_color.a=1
		var waves:Array[Vector3]=[]
		var segments:=32
		for params in row.waves:
			var wave:Vector3=params.begin+params.change*t*30.0
			waves.append(wave)
			segments=maxi(segments,ceili(absf(wave.y)*4.0))
		var normal:=end.normalized().orthogonal()*minf(1,end.length()/300.0)
		var points:=PackedVector2Array()
		points.resize(segments+1)
		for i in segments+1:
			var u:=float(i)/segments
			var offset:=0.0
			for wave in waves:
				offset+=wave.x*sin(wave.y*u*TAU+wave.z)
			points[i]=end*u+normal*offset*sin(PI*u)
		line.points=points
	if not alive_layer:queue_free()
	if harpoon and not is_custom_laser and visible and battle.effects_root.get_child_count()<128:
		var bursts:Array=[]
		for id in FX.bank.tips:
			if age<float(tip_times.get(id,0.0)):continue
			var data:Dictionary=FX.bank.particles[id]
			tip_times[id]=age+maxf(1.0,P.range_value(P.child(data,"BurstDelay"),1))/30.0
			bursts.append(FX.source_entry(id))
		if not bursts.is_empty():FX.emit_entries(battle,end_point,bursts,end.angle())
	if leech_mode:
		queue_redraw()

func _draw() -> void:
	if not leech_mode or not visible:
		return
	var glow := leech_glow_texture()
	if glow == null:
		return
	var end := Iso.dir(end_point - position)
	var fade := clampf((custom_duration - age) / minf(0.18, maxf(0.05, custom_duration * 0.3)), 0.0, 1.0) if custom_duration > 0.0 else 1.0
	var pulse := 1.0 + 0.22 * sin(age * 18.0)
	var r_end := 22.0 * pulse
	draw_texture_rect(glow, Rect2(end - Vector2.ONE * r_end, Vector2.ONE * (r_end * 2.0)), false, Color(0.32, 1.0, 0.44, 0.90 * fade))
	var r_start := 15.0 * (1.0 + 0.16 * cos(age * 20.0))
	draw_texture_rect(glow, Rect2(-Vector2.ONE * r_start, Vector2.ONE * (r_start * 2.0)), false, Color(0.45, 1.0, 0.55, 0.85 * fade))
	for i in 3:
		var u := 1.0 - fposmod(age * 1.65 + float(i) / 3.0, 1.0)
		var pt := end * u
		var orb := 7.5 * (0.65 + 0.5 * sin(u * PI))
		draw_texture_rect(glow, Rect2(pt - Vector2.ONE * orb, Vector2.ONE * (orb * 2.0)), false, Color(0.65, 1.0, 0.72, 0.85 * fade))

func endpoint(victim) -> Vector2:
	return preload("res://scripts/units/tesla_support.gd").tip(victim) if coil_link else FX.hit_point(victim)
