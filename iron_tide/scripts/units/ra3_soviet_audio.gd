extends RefCounted
## Presentation state stays off the save schema. A newly restored actor starts
## at its current terrain and animation phase, never at the start of a crossing.
const WATER = {"R3S_MCV":"mcv_water","R3S_MINER":"ship_water","R3S_SPUT":"ship_water",
	"R3S_RAY":"ray_water","R3S_FROG":"frog_water","R3S_ENG":"eng_water","R3S_BEAR":"bear_water","R3S_GRIND":"ship_water"}
const LAND = {"R3S_FROG":"tracks","R3S_SPUT":"tracks","R3S_MCV":"mcv_land","R3S_DRONE":"drone_land","R3S_GRIND":"tracks"}
const SPLASH = {"R3S_BEAR":"bear_splash","R3S_ENG":"bear_splash","R3S_DRONE":"drone_splash","R3S_NAT":"drone_splash","R3S_MCV":"mcv_splash",
	"R3S_MINER":"splash","R3S_SPUT":"splash","R3S_FROG":"splash","R3S_RAY":"splash","R3S_GRIND":"splash"}
const TREADS = ["R3S_MCV","R3S_MINER","R3S_SPUT","R3S_RAY","R3S_FROG","R3S_GRIND"]
var terrain := -1
var loop_key := ""
var players: Array[AudioStreamPlayer2D] = []
var retry := 0.0
var returning := -1.0
var deploying := false

static func audible(actor, world) -> bool:
	return is_instance_valid(world) and not world.ended and not actor._dead and (actor.side=="ally" or world.actor_visible_to("ally",actor))

static func cue(actor, world, key:String) -> void:
	if not key.is_empty() and audible(actor,world):
		Ra2Sfx.play("r3sfx_"+key,actor.global_position)

func stop(fade:=false) -> void:
	for player in players:
		if is_instance_valid(player):
			if fade and player.is_inside_tree() and player.playing:
				var fade_in:=player.get_meta(&"t1_fade_in") as Tween
				if fade_in!=null and fade_in.is_valid(): fade_in.kill()
				player.remove_from_group(player.name)
				player.name="Fading_"+str(player.get_instance_id())
				var tween:=player.create_tween()
				tween.tween_property(player,"volume_linear",0.0,0.08)
				tween.tween_callback(player.queue_free)
			else:
				player.stop()
				player.queue_free()
	players.clear()
	loop_key=""
	retry=0.0

func sync_loop(actor, key:String, dt:float) -> void:
	if key!=loop_key:
		stop(true)
		loop_key=key
	if key.is_empty() or not players.is_empty(): return
	retry-=dt
	if retry>0: return
	retry=0.5
	var id:="r3sfx_"+key
	var sounds: Array=[id]
	sounds.append_array(GameData.ra2_sound_spec(id).get("layers",[]))
	for sound in sounds:
		var node_name: String="Loop_"+str(sound)
		var limit:=maxi(1,int(GameData.ra2_sound_spec(sound).get("limit",3)))
		Ra2Sfx.start_attached_loop(actor,node_name,node_name,sound,limit)
		var player:=actor.get_node_or_null(NodePath(node_name)) as AudioStreamPlayer2D
		if player!=null and not player.is_queued_for_deletion():
			var level:=player.volume_linear
			player.volume_linear=0.0
			var fade_in:=player.create_tween()
			player.set_meta(&"t1_fade_in",fade_in)
			fade_in.tween_property(player,"volume_linear",level,0.08)
			players.append(player)

var _last_move_pos := Vector2.INF

func movement(u,world,dt:float) -> void:
	if u._dead or u.hp<=0 or u.embarked_in!=null or (not u.special.is_empty() and u.special.has("para_height")):
		terrain=-1
		_last_move_pos=Vector2.INF
		stop()
		return
	if not is_instance_valid(world) or world.paused or world.ended or u.get_tree().paused:
		stop()
		return
	var moving_vel:bool=u.velocity.length_squared()>1.0
	var pos:Vector2=u.global_position
	if not moving_vel and terrain>=0 and loop_key.is_empty() and pos==_last_move_pos:
		return
	_last_move_pos=pos
	var wet:bool=world.in_water_world(pos)
	var key:String=u.unit_id
	if terrain>=0 and terrain!=int(wet):
		if wet: cue(u,world,SPLASH.get(key,""))
		elif key in TREADS: cue(u,world,"scrape")
	terrain=int(wet)
	var moving:bool=moving_vel and audible(u,world)
	sync_loop(u,(WATER if wet else LAND).get(key,"") if moving else "",dt)

func unpack(b) -> void:
	if b.building_id not in ["R3S_YARD","R3S_POST"] or deploying: return
	deploying=true
	var wet:bool=b.battle.in_water_world(b.global_position)
	if b.building_id=="R3S_POST":
		cue(b,b.battle,"post_water" if wet else "post_land")
	else:
		cue(b,b.battle,"yard_water" if wet else "yard_land")

func building(b,dt:float) -> void:
	if not deploying and returning<0 and loop_key.is_empty() and not b.under_construction and b._cnc4_unpack_left<=0:
		return
	if b._dead or not is_instance_valid(b.battle) or b.battle.ended or b.battle.paused or b.get_tree().paused:
		stop()
		return
	var working:bool=b.under_construction or b._cnc4_unpack_left>0
	var construction:bool=working and b.building_id not in ["R3S_YARD","R3S_POST","R3S_WALL"]
	sync_loop(b,"build" if construction and audible(b,b.battle) else "",dt)
	if deploying:
		if b.building_id=="R3S_YARD" and b._cnc4_unpack_total>0:
			var frame:float=70.0*(1.0-b._cnc4_unpack_left/b._cnc4_unpack_total)
			var next:float=frame+70.0*dt/b._cnc4_unpack_total
			var stem:="yard_water" if b.battle.in_water_world(b.global_position) else "yard_land"
			if frame<1 and next>=1: cue(b,b.battle,stem+"1")
			if frame<47 and next>=47: cue(b,b.battle,stem+"2")
		if b._cnc4_unpack_left<=dt: deploying=false
	if returning>=0:
		var end:=returning+dt
		if returning<25.0/30 and end>=25.0/30: cue(b,b.battle,"drop")
		if returning<40.0/30 and end>=40.0/30: cue(b,b.battle,"back")
		returning=end if end<3.0 else -1.0

func unload(b,remaining:float,total:float,delta:float) -> void:
	if total<=0: return
	var frame:=snappedf(60.0*(1.0-remaining/total),0.00001)
	var next:=snappedf(60.0*(1.0-(remaining-delta)/total),0.00001)
	if frame<5 and next>=5: cue(b,b.battle,"grab")
	if frame<16 and next>=16: cue(b,b.battle,"lift")
	if remaining>0 and remaining-delta<=0.000001: returning=0.0
