extends Node
const Audio=preload("res://scripts/units/ra3_soviet_audio.gd")
var capture:=AudioEffectCapture.new()
var checks:=0
var failed:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func measure(label:String, audible:bool, duration:=0.36) -> float:
	await get_tree().create_timer(0.18,true,false,true).timeout
	capture.clear_buffer()
	await get_tree().create_timer(duration,true,false,true).timeout
	var frames:=capture.get_buffer(capture.get_frames_available())
	var peak:=0.0
	var energy:=0.0
	var gap:=0
	var longest:=0
	for sample in frames:
		var amp:=maxf(absf(sample.x),absf(sample.y))
		peak=maxf(peak,amp)
		energy+=sample.length_squared()
		gap=gap+1 if amp<0.00001 else 0
		longest=maxi(gap,longest)
	print("MIX ",label," frames=",frames.size()," peak=",peak," rms=",sqrt(energy/maxi(1,2*frames.size()))," gap=",longest)
	check(not frames.is_empty() and capture.get_discarded_frames()==0,label+" 采样")
	check(peak<1.0 and (peak>0.001 if audible else peak<0.0001),label+" 电平")
	if audible: check(longest<0.08*AudioServer.get_mix_rate(),label+" 无长静音")
	return peak

func _ready() -> void:
	seed(20261203)
	Music.stop()
	Ra2Sfx.stop_all()
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"),true)
	capture.buffer_length=2.0
	AudioServer.add_bus_effect(0,capture)
	var camera:=Camera2D.new()
	add_child(camera)
	camera.position=Vector2(1500,1500)
	camera.make_current()
	await get_tree().physics_frame
	# Let the dummy backend fill at least two mix blocks before timing playback.
	var warm:=AudioStreamPlayer.new()
	add_child(warm)
	warm.stream=Ra2Sfx._stream(GameData.ra2_sound_files("r3sfx_tracks")[0])
	warm.volume_db=-45
	warm.play()
	for i in 40:
		await get_tree().create_timer(0.05,true,false,true).timeout
		if capture.get_frames_available()>=8192: break
	check(capture.get_frames_available()>=8192,"混音设备就绪")
	warm.stop()
	warm.queue_free()
	await get_tree().create_timer(0.25,true,false,true).timeout
	capture.clear_buffer()
	var motors: Array=[]
	var actors: Array=[]
	for i in 4:
		var actor:=Node2D.new()
		add_child(actor)
		actor.position=camera.position
		actors.append(actor)
		motors.append(Audio.new())
	var motor=motors[0]
	var vehicle=actors[0]
	motor.sync_loop(vehicle,"tracks",0.1)
	if motor.players.is_empty():
		print("FAIL missing tracks")
		get_tree().quit(1)
		return
	var player= motor.players[0]
	await measure("tracks",true)
	check(is_equal_approx(player.volume_linear,0.35) and absf(player.max_distance-1050.0)<0.01,"XML音量距离")
	player.seek(maxf(0,player.stream.get_length()-0.36))
	await measure("seam",true,0.55)
	for i in range(1,4): motors[i].sync_loop(actors[i],"tracks",0.1)
	check(motors[2].players.size()==1 and motors[3].players.is_empty(),"同类三车上限")
	await measure("convoy",true)
	for i in range(1,4): motors[i].stop()
	motor.sync_loop(vehicle,"frog_water",0.1)
	check(motor.players.size()==2,"入水双层")
	await measure("water",true)
	check(not is_instance_valid(player),"旧循环已释放")
	vehicle.position.x+=3500
	await measure("distance",false)
	vehicle.position=camera.position
	motor.sync_loop(vehicle,"tracks",0.1)
	await measure("land",true)
	motor.sync_loop(vehicle,"",0.1)
	await measure("stop",false)
	motor.sync_loop(vehicle,"build",0.1)
	motors[1].sync_loop(actors[1],"build",0.1)
	check(motor.players.size()==1 and motors[1].players.is_empty(),"施工声单组上限")
	await measure("construction",true)
	motor.stop()
	motors[1].stop()
	await measure("complete",false)
	var output:=OS.get_environment("IRON_T1_AUDIO_PREVIEW")
	if not output.is_empty():
		await preview(vehicle,motor,output)
	print("T1_MIX checks=",checks," failed=",failed)
	get_tree().quit(1 if failed else 0)

# Optional audition from the actual master bus using the same sound IDs and
# delivery frame thresholds. This fixture does not record microphone input.
func preview(vehicle, motor, output:String) -> void:
	var rec:=AudioEffectRecord.new()
	rec.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0,rec)
	rec.set_recording_active(true)
	motor.sync_loop(vehicle,"tracks",0.1)
	await get_tree().create_timer(1.8,true,false,true).timeout
	Ra2Sfx.play("r3sfx_splash",vehicle.position)
	motor.sync_loop(vehicle,"frog_water",0.1)
	await get_tree().create_timer(2.1,true,false,true).timeout
	Ra2Sfx.play("r3sfx_scrape",vehicle.position)
	motor.sync_loop(vehicle,"tracks",0.1)
	await get_tree().create_timer(1.6,true,false,true).timeout
	motor.sync_loop(vehicle,"",0.1)
	await get_tree().create_timer(0.5,true,false,true).timeout
	motor.sync_loop(vehicle,"build",0.1)
	await get_tree().create_timer(2.2,true,false,true).timeout
	motor.sync_loop(vehicle,"",0.1)
	await get_tree().create_timer(0.5,true,false,true).timeout
	for cue in [["table",0],["grab",5],["lift",11],["drop",69],["back",15]]:
		if cue[1]>0: await get_tree().create_timer(float(cue[1])/30.0,true,false,true).timeout
		Ra2Sfx.play("r3sfx_"+str(cue[0]),vehicle.position)
	await get_tree().create_timer(2.0,true,false,true).timeout
	rec.set_recording_active(false)
	var wav:=rec.get_recording()
	check(wav!=null and wav.get_length()>13.0 and wav.save_to_wav(output)==OK,"试听录音")
	print("PREVIEW ",wav.get_length())
