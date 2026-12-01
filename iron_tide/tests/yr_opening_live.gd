extends Node

func _ready() -> void:
	call_deferred("run")

func click(root: Node, label: String) -> bool:
	for item in root.find_children("*","Button",true,false):
		if item.text==label and not item.disabled:
			item.pressed.emit()
			return true
	return false

func run() -> void:
	var tree := get_tree()
	var args := OS.get_cmdline_user_args()
	var id: String = args[0] if not args.is_empty() else "yr_allied_first"
	var skip := "--skip" in args
	var track_radio := "--track-radio" in args
	var natural_full := "--natural-full" in args
	var hide_radar := "--hide-radar" in args
	var force_stall := "--stall-ended-signal" in args
	var measure := "--opening-metrics" in args
	var difficulty := 2 if "--hard" in args else (0 if "--easy" in args else 1)
	var verify_hollywood := "--verify-hollywood-opening" in args
	var verify_allied_first := "--verify-allied-first-opening" in args
	var title := ""
	for item in GameData.missions:
		if item.id==id: title=item.name; break
	tree.current_scene=null
	var menu = load("res://scenes/campaign_command.tscn").instantiate()
	tree.root.add_child(menu)
	if title.is_empty() or not click(menu,"盟军战役" if id in ["yr_allied_first","yr_allied_finale","yr_hollywood"] else "苏军战役") or not click(menu,title) or menu.mission.id!=id or not click(menu,"原版配置"):
		printerr("OPEN menu failed: ",id," ",title)
		tree.quit(1)
		return
	if "--hard" in args or "--easy" in args or verify_hollywood: menu.set_difficulty(difficulty)
	if not click(menu,"出击"):
		tree.quit(1)
		return
	await tree.scene_changed
	var world = tree.current_scene.battle
	var autosaves_disabled := 0
	for child in tree.current_scene.get_children():
		var script: Script = child.get_script()
		if script!=null and script.resource_path=="res://scripts/save/battle_autosave.gd":
			child.set_process(false)
			autosaves_disabled += int(not child.is_processing())
	if measure:
		var auto_w_off := preload("res://scripts/units/auto_w.gd").benchmark_suppressed()
		var expedition_active := preload("res://scripts/expedition/rules.gd").active()
		print("OPEN isolation difficulty=", difficulty, " autosave_off=", autosaves_disabled, " expedition=", expedition_active, " auto_w_off=", auto_w_off)
		if autosaves_disabled!=1 or expedition_active or not auto_w_off:
			tree.quit(1)
			return
		BattleClock.set_speed(1.5 if "--1.5x" in args else 1.0)
		measure_opening(world, tree)
	if hide_radar: world.hud.minimap.hide()
	var start := Time.get_ticks_msec()
	var last_film: Node
	var last := ""
	var checked := 0
	var was_usable := false
	var audio_end := 0
	var command_sent := false
	var layout_ok := true
	var empty_since := -1
	var longest_empty := 0
	var budget_ms := 160000 if natural_full else 65000
	var followups := {}
	var audio_ok := true
	var guard_ok := not verify_hollywood
	var guard_done_seen := false
	var opening_convoys := 0
	var initial_guards := {}
	var grinder_demo_seen := false
	var yuri_cam_seen := false
	var a01_stages := {}
	var a01_cam_hijacked := false
	var a01_voice_overlap := false
	var a01_harriers_seen := false
	var a01_usable_cam := Vector2.ZERO
	while true:
		var film = world.get_node_or_null("HollywoodFilm")
		var usable: bool = world.world_input_enabled()
		var locked := not usable
		var clip: String = film.clip_id if is_instance_valid(film) and not film.is_queued_for_deletion() else "-"
		var status := "%s usable=%s tree_pause=%s" % [clip,usable,tree.paused]
		var ms := Time.get_ticks_msec()-start
		if locked and clip=="-":
			if empty_since<0: empty_since=ms
			longest_empty=maxi(longest_empty,ms-empty_since)
		else:
			if empty_since>=0: longest_empty=maxi(longest_empty,ms-empty_since)
			empty_since=-1
		if status!=last:
			print("OPEN ",id," ",ms," ",status," media=",film._playback_seconds() if clip!="-" else -1.0)
			last=status
		if verify_hollywood:
			var state: Dictionary = world.allied_state.hollywood
			if clip!="-":
				audio_ok = audio_ok and not usable and Music._target_mix_gain()==0.0
				if clip=="A02_P02E":
					var plant0 = world.buildings.filter(func(b):return world.actor_alive(b) and b.special.get("hollywood_plant")=="0")
					if not plant0.is_empty():
						if int(state.get("lost",0))>0 and plant0[0]._anim_state=="special":
							grinder_demo_seen = true
				if film.hollywood_followup!=null and film.hollywood_followup.playing and not followups.has(clip):
					followups[clip]=film.hollywood_followup.stream.resource_path.get_file()
					audio_ok = audio_ok and not film.player.is_playing() and (not Ra2Sfx._eva_player.playing or Ra2Sfx._eva_player.stream_paused)
					audio_ok = audio_ok and film.subtitle.text.contains("伊娃") and film.player.get_child_count()>0
					if clip=="A02_P02E":
						var yuri_spot: Vector2 = world.Hollywood.cell(133, 79)
						yuri_cam_seen = bool(state.get("briefing_yuri", false)) and world.Hollywood.briefing_point(state).is_equal_approx(yuri_spot)
					print("OPEN followup ",clip," ",followups[clip]," subtitle=",film.subtitle.text," yuri_cam=",yuri_cam_seen)
			if not guard_done_seen and state.get("patrols_started",false):
				guard_done_seen = true
				for unit in world.units:
					if not is_instance_valid(unit) or not unit.special.has("hollywood_guard_trigger"):continue
					var key: String = unit.special.hollywood_guard_trigger
					initial_guards[key]=int(initial_guards.get(key,0))+1
					var recruited: bool = key in ["0D0983FC","06C3CCCC","0B8E13AC"]
					audio_ok = audio_ok and recruited==unit.special.has("hollywood_retail_spawn")
				var bunker_orders: int = world.units.filter(func(u):return is_instance_valid(u) and u.special.get("hollywood_guard_trigger")=="0B0F83EC" and u.special.has("hollywood_guard_site")).size()
				var reactor_orders: int = world.units.filter(func(u):return is_instance_valid(u) and u.special.get("hollywood_guard_trigger")=="04EF835C" and u.special.has("hollywood_guard_site")).size()
				guard_ok = int(initial_guards.get("06C3CCCC",0))==3 and int(initial_guards.get("0B8E13AC",0))==28 and int(initial_guards.get("0D0983FC",0))==23
				guard_ok = guard_ok and int(initial_guards.get("093C2ADC",0))==(8 if difficulty==2 else 0) and int(initial_guards.get("092C9D5C",0))==(20 if difficulty>=1 else 0)
				guard_ok = guard_ok and int(initial_guards.get("0B0F83EC",0))==9 and int(initial_guards.get("04EF835C",0))==32 and bunker_orders==9 and reactor_orders==32
				print("OPEN guards ",initial_guards," bunker_orders=",bunker_orders," reactor_orders=",reactor_orders," ok=",guard_ok)
		if verify_allied_first:
			var a01: Dictionary = world.allied_state.get("allied_first", {})
			if clip != "-":
				audio_ok = audio_ok and not usable and Music._target_mix_gain() == 0.0
				if clip == "A01_P01E":
					var st := int(a01.get("opening_brief_stage", 0))
					if st > 0 and not a01_stages.has(st):
						var cue_wp: int = world.AlliedFirst.OPENING_BRIEF_CUES[st - 1].wp
						var expected_cam: Vector2 = world.AlliedFirst.wp(cue_wp)
						var cam_dist: float = (world.camera.position + world.camera_focus_offset()).distance_to(expected_cam)
						a01_stages[st] = cam_dist < 8.0
						print("OPEN a01_stage ", st, " wp=", cue_wp, " cam_dist=", cam_dist, " subtitle=", film.subtitle.text)
			else:
				var a01_voice = world.get_node_or_null("AlliedFirstVoice")
				if a01_voice != null and a01_voice.playing and not a01_voice.stream_paused and Ra2Sfx._eva_player.playing and not Ra2Sfx._eva_player.stream_paused:
					a01_voice_overlap = true
				if was_usable:
					if world.camera.position.distance_to(a01_usable_cam) > 32.0:
						a01_cam_hijacked = true
					if world.units.any(func(u): return world.actor_alive(u) and u.special.get("allied_first_team", "") in ["0780F21C", "0780BC8C"]):
						a01_harriers_seen = true
		if clip!="-" and film!=last_film:
			last_film=film
			checked+=1
			print("OPEN clip assets: ",clip," skip_visible=",film.skip.is_visible_in_tree()," box=",film.skip.get_global_rect()," audio=",film.mission_audio.stream.get_length() if film.mission_audio!=null else 0.0)
			layout_ok = layout_ok and film.skip.is_visible_in_tree() and film.skip.get_parent()==film and film.opening_radio_deadline_ms>0
			if clip.contains("_F") and not natural_full or skip:
				film.skip.pressed.emit()
			elif force_stall:
				film.player.stop()
				if film.mission_audio!=null: film.mission_audio.stop()
				film.opening_radio_deadline_ms=Time.get_ticks_msec()+700
		if not locked and clip=="-" and not was_usable:
			var actors: Array = world.units.filter(func(u): return world.actor_alive(u) and u.side=="ally" and not u.is_air and u.embarked_in==null)
			if not actors.is_empty():
				was_usable=true
				audio_end=ms+(5500 if verify_allied_first else 3500)
				a01_usable_cam=world.camera.position
				var u = actors[0]
				for actor in actors:
					if actor.unit_id == "AMCV":
						u = actor
						break
				world.select_unit(u,false)
				world._issue_order(u.position+Vector2(30,12))
				command_sent=u.has_move_order
				print("OPEN first move ",ms," unit=",u.unit_id," accepted=",command_sent," title=",world.hud.wave_label.text)
		if was_usable and (not track_radio or ms>=audio_end) and (not verify_hollywood or guard_done_seen): break
		if ms>budget_ms or world.ended: break
		if measure: await tree.process_frame
		else: await tree.create_timer(0.25,true,false,true).timeout
	if verify_hollywood:
		opening_convoys = world.units.filter(func(u):return world.actor_alive(u) and u.side=="ally" and u.unit_id=="AMCV").size()
		var followup_ok: bool = followups.is_empty() if skip else (followups.get("A02_P01E")=="xa2ev01.wav" and followups.get("A02_P02E")=="cevau54.wav")
		var demo_ok: bool = skip or (grinder_demo_seen and yuri_cam_seen)
		print("OPEN hollywood assertions convoy=",opening_convoys," followups=",followup_ok," audio=",audio_ok," guards=",guard_ok," grinder_demo=",grinder_demo_seen," yuri_cam=",yuri_cam_seen)
		layout_ok = layout_ok and opening_convoys==1 and followup_ok and audio_ok and guard_ok and demo_ok
	if verify_allied_first:
		var stages_ok: bool = skip or (a01_stages.get(1, false) and a01_stages.get(2, false) and a01_stages.get(3, false) and a01_stages.get(4, false))
		var post_ok: bool = not a01_cam_hijacked and not a01_voice_overlap and (not track_radio or a01_harriers_seen)
		print("OPEN allied_first assertions stages=", a01_stages, " stages_ok=", stages_ok, " audio=", audio_ok, " overlap=", a01_voice_overlap, " hijacked=", a01_cam_hijacked, " harriers=", a01_harriers_seen)
		layout_ok = layout_ok and stages_ok and audio_ok and post_ok
	var expected_clips := 1 if id=="yr_time_shift" else (3 if id=="yr_hollywood" else 2)
	# Brain Dead still waits for physical flight and landing even when the film is skipped.
	var gap_limit := 28000 if id=="yr_allied_finale" else (16000 if id=="yr_hollywood" else (9000 if id in ["yr_allied_first","yr_head_games"] else 5000))
	print("OPEN result ",id," usable=",was_usable," clips=",checked," command=",command_sent," skip_layout=",layout_ok," longest_no_media_ms=",longest_empty," limit_ms=",gap_limit)
	tree.quit(0 if was_usable and checked==expected_clips and command_sent and layout_ok and longest_empty<=gap_limit else 1)

func measure_opening(world, tree: SceneTree) -> void:
	var frames := PackedFloat64Array()
	var then := Time.get_ticks_usec()
	var start := then
	var last_count: int = world.units.size()
	var was_locked := true
	var unlocked := 0
	var last_audio := ""
	var step_at_control := 0
	var rule_at_control := 0.0
	var budget := 33.33 if "--1.5x" in OS.get_cmdline_user_args() else 16.67
	while is_instance_valid(world):
		await tree.process_frame
		var now := Time.get_ticks_usec()
		var ms := (now-then)/1000.0
		then = now
		var count: int = world.units.size()
		var locked: bool = not world.world_input_enabled()
		var film = world.get_node_or_null("HollywoodFilm")
		var eva := Ra2Sfx._eva_player
		var audio: String = eva.stream.resource_path.get_file() if eva.playing and eva.stream != null else "-"
		if audio!=last_audio:
			print("OPEN voice ", (now-start)/1000.0," ",audio," clip=", film.clip_id if film!=null else "-")
			last_audio=audio
		if count!=last_count or (was_locked and not locked):
			print("OPEN frame ", (now-start)/1000.0, " ms=", ms, " units=", count, " delta=", count-last_count, " locked=", locked)
			last_count=count
		if was_locked and not locked:
			unlocked=now
			step_at_control=Engine.get_physics_frames()
			rule_at_control=world.fog.sight_clock if world.fog!=null else 0.0
		was_locked=locked
		if unlocked>0:
			frames.append(ms)
			if now-unlocked>=3000000:
				frames.sort()
				var slow := 0
				for sample in frames: slow += int(sample>budget)
				print("OPEN post-control frames=", frames.size(), " fps=", 1000000.0*(frames.size()-1)/(now-unlocked), " p95_ms=", frames[ceili(frames.size()*0.95)-1], " max_ms=", frames[-1], " budget_ms=",budget," slow=",slow," slow_fraction=",float(slow)/frames.size()," physics_steps=",Engine.get_physics_frames()-step_at_control," fog_rule_seconds=",float(world.fog.sight_clock)-rule_at_control if world.fog!=null else -1.0)
				return
