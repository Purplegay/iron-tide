extends RefCounted
## 独立远征委托。只记赴约关卡，不加入联络人房间、军团或许可表。
const Stories=preload("res://scripts/expedition/gdi_stories.gd")
const XP:=500
const KIND:="gdi_patrol"
const ROSTER:=[
	["岑野","斗牛犬巡路队",6,"C4GDI_BULLDOG",3,"我替车队画路标。最后一块路牌倒了，帮我守到油漆干。","认准路边的绿箭头，我们先走一步。"],
	["伍青","猎手装甲队",6,"C4GDI_HUNTER",2,"我在旧车库修车。给我一点时间，让最后一辆也能开回去。","两台引擎都响了。车库的账，今天还。"],
	["陆桥","泰坦重装队",8,"C4GDI_TITAN",2,"桥梁班还在量桥面。请守住测绘桩，我得确认大家都能过去。","承重核过了，泰坦队来接班。"],
	["白芷","冲击波勘探队",8,"C4GDI_SHOCKWAVE",2,"矿井里还有回声。帮我守着拾音器，我想听清是不是求救声。","井下的人都回来了，勘探队前来报到。"],
	["沙维","沙暴引航队",10,"C4GDI_SANDSTORM",2,"我是气象站值班员。风向标坏了，掩护我把新的一支立起来。","这次顺风，沙暴队已经赶到。"],
	["纪遥","突击队员小组",10,"C4GDI_COMMANDO",1,"我带着撤离名单，电台只剩一格电。守住这里，让我把名字念完。","名单上的人一个没少。轮到我来帮你了。"],
	["韩铎","猛犸重装队",12,"C4GDI_MAMMOTH",1,"我在拖救站值夜班。再守一会儿，最后一根牵引索就接好了。","拖救站交班了，猛犸队准时赴约。"],
	["唐栖","乳齿象远征队",15,"C4GDI_MASTODON",1,"我看守这座老机库。请护住供电箱，等舱门完全打开。","老机库终于见光了。听脚步声，我们到了。"],
]

# 新预约保存具体型号，旧预约没有 warp 则只派原队。
const WAVES:=[
	[6,"进攻","TROOPER","TALON"], [6,"防御","ENFORCER","DEFENDER","LANCER"], [6,"支援","SHEPPARD","ENGINEER"],
	[8,"进攻","STRIKER","WOLF"], [8,"防御","SPARTAN","DOZER"], [8,"支援","HURRICANE","SPANNER"],
	[10,"进攻","ORCA"], [10,"防御","ARMADILLO","RAIDER"], [10,"支援","PALADIN"],
	[10,"支援","CONDUCTOR"], [10,"防御","CAPTAIN"],
	[12,"进攻","REFRACTOR"], [12,"防御","RHINO"], [12,"支援","HAMMERHEAD"],
	[12,"支援","FIREHAWK"], [12,"支援","THUNDERHEAD"],
	[15,"防御","JUGGERNAUT"], [15,"支援","ARCHANGEL"], [15,"支援","KODIAK"],
]

static func warp_team(cycle:int,seed_value:int,slot:int) -> Dictionary:
	var available:=0
	for wave in WAVES:
		if wave[0]<=cycle:available+=1
	var wave:Array=WAVES[(seed_value+slot)%available]
	var ids:=[]
	for suffix in wave.slice(2):ids.append("C4GDI_"+suffix)
	return {"branch":wave[1],"ids":ids}

static func warp_label(team:Dictionary) -> String:
	var names:=PackedStringArray()
	for id in team.ids:names.append(GameData.get_unit(id).name)
	return "%s系超时空援助 · %s"%[team.branch,"、".join(names)]

static func offer(run:Dictionary) -> Dictionary:
	var cycle:=int(run.get("cycle",1))
	if cycle<6:return {}
	var stage:=int(run.stage)
	var seed_value:=absi(hash([run.seed,cycle,"gdi_patrol"]))
	var count:=3 if cycle<8 else 4 if cycle<12 else 5
	var stride:=10 if count==3 else 7 if count==4 else 5
	var first:=2+seed_value%3
	var delta:=stage-first
	if delta<0 or delta%stride!=0 or delta>=count*stride:return {}
	var available:=0
	for row in ROSTER:
		if int(row[2])<=cycle:available+=1
	var slot:=floori(float(delta)/stride)
	var index:=(floori(float(seed_value)/7)+slot)%available
	return {"index":index,"warp":warp_team(cycle,seed_value,slot),"due":stage+2+posmod(hash([seed_value,stage]),3)}

static func due(run:Dictionary) -> Dictionary:
	for row in run.get("history",[]):
		var pledge:Dictionary=row.get(KIND,{})
		if int(pledge.get("due",-1))==int(run.stage):return pledge
	return {}

static func name_of(pledge:Dictionary) -> String:
	var row:Array=ROSTER[int(pledge.index)]
	var title:="%s · %s ×%d"%[row[0],row[1],row[4]]
	if pledge.has("warp"):title+="\n开局 12 秒后 · "+warp_label(pledge.warp)
	return title

static func place(field,run:Dictionary) -> void:
	var pledge:=offer(run)
	if pledge.is_empty():return
	var world=field.world
	var home:Vector2=world.player_start()
	var forward:Vector2=home.direction_to(world.enemy_base_center)
	var sites:Array=field.occupied_points()
	for mark in field.markers():sites.append(mark.position)
	var best:=Vector2.INF
	var gap:=-1.0
	for sign_value in [-1,1]:
		var point:Vector2=field.find_site(home.lerp(world.enemy_base_center,0.38)+forward.orthogonal()*sign_value*1100.0,sites,true)
		if not point.is_finite():continue
		var score:=point.distance_to(home)
		for other:Vector2 in sites:score=minf(score,other.distance_to(point))
		if score>gap:
			gap=score
			best=point
	if not best.is_finite():return
	var npc=world.spawn_unit("CIV1" if GameData.unit_index.has("CIV1") else "ENGINEER","ally",best)
	if npc==null:return
	npc.special.expedition_contact=KIND
	npc.special.expedition_mission_unit=true
	npc.special.expedition_objective_name=ROSTER[pledge.index][0]
	npc.order_stop()
	npc.hold_position=true
	npc.fire_stance="none"
	field.data.objectives.append({"id":KIND,"kind":KIND,"position":best,"pledge":pledge,"chapter":Stories.count(pledge.index),
		"progress":0.0,"done":false,"failed":false,"has_npc":true,"reward":0})

static func greet(field,run:Dictionary) -> void:
	if field.data.get("gdi_radio_done",false):return
	var pledge:=due(run)
	if not pledge.is_empty() and field.data.get("gdi_deployed",0)>0:
		var row:Array=ROSTER[pledge.index]
		var line:String=row[6]
		for record in run.history:
			if record.get(KIND,{})==pledge and int(record.get("gdi_chapter",8))<8:
				line=Stories.BOOK[pledge.index].chapters[record.gdi_chapter][2]
				break
		field.transmission.emit(row[0],line,Stories.speaker(pledge.index))
	for objective in field.data.objectives:
		if objective.kind!=KIND or objective.done or objective.failed:continue
		var row:Array=ROSTER[objective.pledge.index]
		var chapter:=int(objective.get("chapter",8))
		var line:String=Stories.BOOK[objective.pledge.index].chapters[chapter][1] if chapter<8 else row[5]
		field.transmission.emit(row[0],line,Stories.speaker(objective.pledge.index))
		field.data.gdi_radio_done=true
	if not pledge.is_empty():field.data.gdi_radio_done=true

static func deploy(field,run:Dictionary) -> void:
	var pledge:=due(run)
	if pledge.is_empty() or field.data.has("gdi_deployed"):return
	var row:Array=ROSTER[pledge.index]
	field.data.gdi_deployed=0
	if pledge.has("warp"):
		field.data.gdi_team={"branch":pledge.warp.branch,"energy":preload("res://scripts/expedition/gdi_squad.gd").SQUAD_START_ENERGY,"cds":{},"spent":0,"built":0}
		field.data.gdi_warp=pledge.warp.duplicate(true)
		field.data.gdi_warp_left=12.0
	spawn_team(field,row[3],row[4],false)

static func spawn_team(field,id:String,amount:int,warp:bool) -> void:
	var world=field.world
	var origin:Vector2=world.allied_state.expedition_task.origin
	var home:Vector2=world.player_start()
	var radius:=float(GameData.get_unit(id).radius)
	var placed:=0
	for slot in 144:
		var offset:=home.direction_to(world.enemy_base_center).rotated(TAU*(slot%16)/16.0)*(280.0+floori(slot/16.0)*85.0)
		var pos:Vector2=world.path_service.nearest_reachable(home+offset,origin,false,4)
		if not pos.is_finite() or not world.path_service.same_zone(origin,pos):continue
		if not preload("res://scripts/world/economy_cycle.gd").landing_clear(world,pos,radius):continue
		var unit=world.spawn_unit(id,"ally",pos)
		if unit==null:continue
		unit.special.gdi_patrol=true
		unit.special.expedition_mission_unit=true
		unit.refresh_house_color()
		if field.data.get("gdi_team",{}).get("branch","进攻")=="进攻":unit.order_move(world.enemy_base_center,true)
		else:unit.order_guard()
		field.data.gdi_deployed+=1
		if warp:preload("res://scripts/world/chrono_miner_fx.gd").spawn(world,unit.global_position,"WARPIN")
		placed+=1
		if placed>=amount:break

static func advance(field,seconds:float) -> void:
	if field.data.has("gdi_warp"):
		field.data.gdi_warp_left-=seconds
		if field.data.gdi_warp_left<=0.0:
			var team:Dictionary=field.data.gdi_warp
			field.data.erase("gdi_warp")
			field.data.erase("gdi_warp_left")
			for id in team.ids:spawn_team(field,id,1,true)
	if field.data.has("gdi_team"):
		preload("res://scripts/expedition/gdi_squad.gd").advance(field,seconds)
		return
	if field.data.get("gdi_deployed",0)<=0:return
	field.data.gdi_clock=float(field.data.get("gdi_clock",0.0))-seconds
	if field.data.gdi_clock>0:return
	field.data.gdi_clock=3.0
	var world=field.world
	for unit in world.units:
		if not world.actor_alive(unit) or not unit.special.has(KIND) or unit.side!="ally":continue
		if unit.has_move_order or is_instance_valid(unit.attack_target) or unit.embarked_in!=null:continue
		var goal:Vector2=world.enemy_base_center
		var distance:=INF
		for b in world.buildings:
			if not world.actor_alive(b) or not BattleRequest.is_house(b.side) or BattleRequest.friendly("ally",b.side):continue
			var d:float=unit.position.distance_squared_to(b.position)
			if d<distance:
				distance=d
				goal=b.position
		unit.order_move(goal,true)
