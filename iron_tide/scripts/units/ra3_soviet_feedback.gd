extends Node2D
## Short-lived presentation only. All gameplay timers remain in the unit and projectile scripts.
const FIRE=preload("res://assets/ra3/uprising_molotov/fx/FXFire01.png")
const FLAME=preload("res://assets/ra3/uprising_molotov/fx/FXFireScroll.png")
const EMBERS=preload("res://assets/ra3/uprising_molotov/fx/FXEmbersLight.png")
var age:=0.0
var duration:=0.7
var kind:=""

static func cue(key:String,at:Vector2,voice:=false) -> bool:
	return Ra2Sfx.play("r3sfx_"+key,at,voice)

static func switch_mode(u,on:bool) -> void:
	var suffix:="_on" if on else "_off"
	match u.unit_id:
		"R3S_CONS": cue("cons"+suffix,u.global_position)
		"R3S_FLAK":
			cue("flak"+suffix,u.global_position)
			if u.side=="ally": cue("flak_voice"+suffix,u.global_position,true)
		"R3S_MINER": cue("miner"+suffix,u.global_position)
		"R3S_DRONE": cue("drone_toggle",u.global_position)

static func show_at(world,at:Vector2,event:String) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.effects_root): return
	if not world.position_visible_to("ally",at): return
	var fx=new()
	fx.kind=event
	fx.duration=1.0 if event=="ray" else (0.36 if event=="mine" else 0.7)
	if event=="fire":
		fx.material=preload("res://scripts/render/native_assets.gd").additive(Color.WHITE,1.25)
	world.effects_root.add_child(fx)
	fx.global_position=at
	fx.add_to_group("t1_skill_fx")

func _process(delta:float) -> void:
	age+=BattleClock.native_delta(delta)
	if age>=duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t:=clampf(age/duration,0,1)
	if kind=="fire":
		Iso.begin(self)
		for r in [24.0,17.0,10.0]:
			draw_circle(Vector2.UP*7.0,r*(1.0-t*0.6),Color(1.0,0.38,0.06,0.22*(1-t)))
		for i in 3:
			var offset:=Vector2((i-1)*14.0,-12.0-t*20.0+i*2.0)
			_sheet(FIRE,6,clampf(t*1.15-i*0.07,0,1),offset,48.0+i*5.0,1.0-t*t)
		_sheet(FLAME,4,t,Vector2.UP*(14.0+10.0*t),53.0,1.0-t)
		_sheet(EMBERS,2,t,Vector2.UP*(12.0+45.0*t),64.0,1.0-t)
	elif kind=="mine":
		return # Retail FX_SOV_FlakTrooper_MagneticMineExplosion renders the blast.
	else:
		var electric:=kind=="ray"
		var radius:float=(262.5 if electric else 150.0)*t
		var color:=Color(0.35,0.85,1.0,1.0-t) if electric else Color(1.0,0.9,0.65,1.0-t)
		if electric:
			var points:=PackedVector2Array()
			for i in 81:
				var a:=TAU*i/80.0
				var offset:=sin(a*23.0+t*53.0)*5.0+sin(a*37.0-t*75.0)*3.0
				points.append(Vector2.from_angle(a)*maxf(0.0,radius+offset))
			draw_polyline(points,Color(0.08,0.45,1.0,0.32*(1-t)),7.0,true)
			draw_polyline(points,Color(0.76,0.98,1.0,1-t),2.0,true)
			draw_arc(Vector2.ZERO,radius*0.95,0,TAU,64,color,1.5,true)
		else:
			for i in 3:
				var phase:=t-i*0.12
				if phase<=0.0: continue
				draw_arc(Vector2.ZERO,phase*150.0,0,TAU,64,color,3.0-i*0.65,true)

func _sheet(tex:Texture2D,grid:int,t:float,center:Vector2,size:float,opacity:float) -> void:
	var cell:=tex.get_size()/grid
	var frame:=mini(grid*grid-1,int(t*grid*grid))
	var src:=Rect2(Vector2(frame%grid,floori(float(frame)/grid))*cell,cell)
	draw_texture_rect_region(tex,Rect2(center-Vector2.ONE*size*0.5,Vector2.ONE*size),src,Color(1.55,1.28,1.12,opacity))

