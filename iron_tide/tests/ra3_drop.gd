extends Node
const Aim = preload("res://scripts/ui/ra3_targeting.gd")
const Chute = preload("res://scripts/world/ra3_parachute.gd")
var failed := 0

func check(ok: bool,label: String) -> void:
	if not ok:
		failed += 1
		print("FAIL ",label)

func _ready() -> void:
	for map_id in ["coast","ra3_infinity_isle"]:
		BattleRequest.configure_skirmish("iron_tide",{"country":"苏联 (RA3)","enemy_country":"苏俄","opening":"prebuilt","map_layout":map_id,"map_size":3200,"fog_of_war":false})
		var screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		for i in 4: await get_tree().process_frame
		var w = screen.battle
		var base = w._buildings_for_side("ally")[0]
		var frog = w.spawn_unit("R3S_FROG","ally",base.position+Vector2(130,80))
		var rider = w.spawn_unit("R3S_CONS","ally",frog.position)
		rider.set_stowed(frog)
		frog.logistics.passengers.append(rider)
		for id in ["R3S_SICKLE","R3S_NAT","R3S_AKULA","R3S_ENG","R3REAPER","R3FUTURE"]:
			var actor = w.spawn_unit(id,"ally",frog.position+Vector2(0,60))
			w.select_unit(actor,false)
			var slot := UnitSkillLayout.index(actor,0)
			check(slot>=0 and actor.ability_at(slot).id in Aim.TARGETS,id+" routed")
			if slot >= 0:
				w.request_ability(slot)
				check(w.cast_slot==slot,id+" armed")
				if w.cast_slot>=0:
					check(Aim.pointer(w,w.command_cursor.resolve(Vector2(-50,-50)))=="Invalid",id+" outside")
					w.cancel_cast()
			actor.queue_free()
		w.select_unit(frog,false)
		w.request_ability(0)
		var site := Vector2.INF
		for i in 48:
			var p: Vector2 = frog.position+Vector2.RIGHT.rotated(i*TAU/48)*240
			if Aim.valid(w,frog.ability_at(0),p) and rider.logistics.landing_clear(w,p,rider.radius,rider):
				site = p
				break
		check(site.is_finite(),map_id+" landing")
		if site.is_finite():
			w.center_on(site)
			for i in 3: await get_tree().process_frame
			check(Aim.pointer(w,w.command_cursor.resolve(site))=="TargetAbility",map_id+" aim")
			w.confirm_cast(site)
			frog.T1.tick(frog,0.01)
			if rider.special.has("t1_flight"):
				Chute.descend(rider,rider.special.t1_flight.duration+0.62*BattleClock.NORMAL_SCALE)
				for i in 3: await get_tree().process_frame
				var stage = w.stage_3d
				if is_instance_valid(stage) and stage.ready_ok:
					var proxy: Dictionary = stage._unit_proxies.get(rider.get_instance_id(),{})
					check(is_instance_valid(proxy.get("chute")),map_id+" 3D chute")
				elif DisplayServer.get_name()!="headless":
					check(rider.has_meta(&"ra3_chute_view"),map_id+" 2D chute")
				print("DROP ",map_id," stage=",is_instance_valid(stage) and stage.ready_ok," height=",rider.special.get("para_height"))
				if rider.special.has("para_height"): Chute.descend(rider,3*BattleClock.NORMAL_SCALE)
				check(not rider.special.has("para_height") and rider.hp>0,map_id+" landed")
				for i in 3: await get_tree().process_frame
			else: check(false,map_id+" launch")
		screen.queue_free()
		await get_tree().process_frame
	print("RA3_DROP failed=",failed)
	get_tree().quit(failed)
