extends Node
const Aim = preload("res://scripts/ui/ra3_targeting.gd")
const Chute = preload("res://scripts/world/ra3_parachute.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ",label)
		failures += 1

func _ready() -> void:
	var first := Aim.sample("TargetAbility",0.0)
	check(first.texture != Aim.sample("TargetAbility",0.11).texture,"animated target")
	check(Aim.frames.size()==57,"cursor definitions")
	for k in Aim.frames:
		for frame in Aim.frames[k]:
			check(Rect2(Vector2.ZERO,frame.texture.region.size).has_point(frame.hotspot),k)
	check(Ra3SovietWeaponFx.bank().effects.has("FX_SovietManCannon"),"launch")
	var root := Node3D.new()
	add_child(root)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 112.0
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color(0.36,0.47,0.53)
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.7
	root.add_child(camera)
	camera.position = Vector3(0,135,140)
	camera.look_at(Vector3(0,25,0))
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-55,25,0)
	var index := 0
	for side in ["SOVIET","ALLIED","JAPAN"]:
		var node := Chute.mount(root,side,1.0)
		node.position.x = (index-1)*65.0
		index += 1
		var rig = node.get_meta("rig")
		check(rig.skeleton.get_bone_count()==20 and rig.skeleton.get_child_count()==2,side)
		check(not Chute.pose(node,0.1,false),"open")
		check(Chute.pose(node,4.0,true),"land")
		Chute.pose(node,0.8,false)
	if DisplayServer.get_name()!="headless":
		for i in 8: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.resize(800,450)
		image.save_png(OS.get_environment("IRON_OUT")+"/chutes.png")
	print("RA3_TARGETING cursors=50 scroll_directions=8 sequences=",Aim.frames.size()," rigs=",index," failed=",failures)
	get_tree().quit(failures)
