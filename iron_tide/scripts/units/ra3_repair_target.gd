extends Unit
## Only created by a manual pick. Never joins simulation, population or targeting groups.
var crane
var slot:Dictionary

func bind(b,d:Dictionary)->void:
	crane=b
	slot=d
	side=b.side
	unit_id="R3S_REPAIR_HELPER"
	display_name="维修无人机"
	data={"id":unit_id,"tags":["aircraft"],"ra3_native":true}
	is_air=true
	set_meta("repair_helper",true)
	radius=6.0
	max_hp=200.0
	ra2_armor="none"
	process_mode=Node.PROCESS_MODE_DISABLED
	b.add_child(self)
	refresh()

func _enter_tree()->void:pass
func _ready()->void:pass
func _exit_tree()->void:pass
func _draw()->void:pass

func refresh()->void:
	if slot.hp<=0 or side!=crane.side or crane.is_dead() or not crane.special.get("repair_fleet",[]).any(func(d):return is_same(d,slot)):
		hp=0
		_dead=true
		queue_free()
		return
	hp=slot.hp
	global_position=slot.pos
	logistics.air_lift=18.0 if slot.delay<=0 else 39.0

func _visual_lift()->float:
	return logistics.air_lift

func art_center()->Vector2:
	return global_position+Iso.lift_world_offset(logistics.air_lift)

func receive_hit(damage:float,attack_type:String="bullet",attacker_bonus:Dictionary={},source=null,warhead_id:String="",blast_center:=Vector2.INF,blast_damage:=-1.0)->void:
	if _dead or damage<=0 or not is_instance_valid(crane) or crane.is_dead() or crane.side!=side:return
	slot.hp=maxf(0,slot.hp-damage)
	if slot.hp<=0:preload("res://scripts/buildings/ra3_soviet_commands.gd").destroy(slot)
	refresh()
