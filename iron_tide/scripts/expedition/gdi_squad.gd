extends RefCounted

const Powers=preload("res://scripts/rules/cnc4_player_powers.gd")
const PLAN:=["GUARDIAN","MISSILE","GUARDIAN","MISSILE","FOCUS","CRYSTAL_SHIELD","SKYSTRIKE"]
const SQUAD_MAX_ENERGY:=100.0
const SQUAD_START_ENERGY:=20.0
const SQUAD_BASE_REGEN:=0.8
const SQUAD_SUPPORT_REGEN:=1.3
const SQUAD_SKILL_COOLDOWN:=30.0

static func advance(field,seconds:float) -> void:
	var team:Dictionary=field.data.gdi_team
	if team.get("finished",false):return
	team.clock=float(team.get("clock",0.0))-seconds
	if team.clock>0:return
	var elapsed:=float(team.get("interval",0.0))-float(team.clock)
	team.interval=2.0
	team.clock=2.0
	var world=field.world
	var crew:=[]
	var allies:=[]
	for u in world.units:
		if not world.actor_alive(u) or u.side!="ally" or u.embarked_in!=null:continue
		if u.special.has("gdi_patrol"):crew.append(u)
		elif not u.special.has("expedition_mission_unit") and not u.special.has("expedition_contact"):allies.append(u)
	if crew.is_empty():
		if not field.data.has("gdi_warp"):team.finished=true
		return
	var regen:=SQUAD_SUPPORT_REGEN if team.branch=="支援" else SQUAD_BASE_REGEN
	team.energy=minf(SQUAD_MAX_ENERGY,float(team.energy)+elapsed*regen)
	for key in team.cds:team.cds[key]=maxf(0.0,float(team.cds[key])-elapsed)
	var home:Vector2=world.player_start()
	var front:Vector2=home.direction_to(world.enemy_base_center)
	var anchor:=home+front*480.0
	var task:Dictionary=world.allied_state.expedition_task
	if task.kind in ["capture","control","research"] and not task.points.is_empty():
		anchor=task.points[1 if task.kind=="capture" else 0]-front*220.0
	var lead:Vector2=crew[0].position
	var cycle:=int(BattleRequest.combat_context.expedition.get("cycle",1))
	var goal:=anchor
	var injured=null
	var health:=0.98
	var center:=Vector2.ZERO
	for u in allies:
		center+=u.position
		var fraction:=float(u.hp)/maxf(1.0,u.max_hp)
		if fraction<health and u.position.distance_to(lead)<1300:
			health=fraction
			injured=u
	if not allies.is_empty():center/=allies.size()
	else:center=lead
	var enemy=null
	var best:=INF
	var focus:=lead if team.branch=="进攻" else (center if team.branch=="支援" else anchor)
	for u in world.units:
		if not world.actor_alive(u) or not BattleRequest.is_house(u.side) or BattleRequest.friendly("ally",u.side) or u.embarked_in!=null:continue
		var dist:float=focus.distance_to(u.position)
		if dist>1000:continue
		var score:=dist-minf(350.0,float(u.max_hp)*0.12)
		if score<best:
			best=score
			enemy=u
	match team.branch:
		"进攻":
			goal=world.enemy_base_center
			var nearest:=INF
			for b in world.buildings:
				if not world.actor_alive(b) or not BattleRequest.is_house(b.side) or BattleRequest.friendly("ally",b.side):continue
				var score:float=lead.distance_to(b.position)
				if b.special.has("expedition_objective"):score-=2500
				if score<nearest:
					nearest=score
					goal=b.position
			if enemy!=null:
				goal=enemy.position
				if cycle>=12 and not team.get("strike",false):
					if cast(world,team,"FirehawkStrike",goal):team.strike=true
				elif not cast(world,team,"RapidFire",lead):cast(world,team,"PersonalShields",lead)
		"防御":
			build(world,team,anchor,front,cycle)
			var mined:bool=enemy!=null and cast(world,team,"EMPMineDrop",enemy.position)
			if not mined:
				var repaired:bool=injured!=null and injured.position.distance_to(anchor)<650 and cast(world,team,"RepairZone",injured.position)
				if not repaired and team.has("site"):cast(world,team,"EnhanceConstruction",team.site)
		"支援":
			goal=(injured.position if injured!=null else center)-front*120.0
			if injured!=null:
				if health>=0.5 or not cast(world,team,"Restoration",injured.position):cast(world,team,"RepairZone",injured.position)
			elif enemy!=null:cast(world,team,"MirrorCoat",center)
	for u in crew:
		if is_instance_valid(u.attack_target) and team.branch=="进攻":continue
		if u.position.distance_to(goal)<180.0 or (u.has_move_order and u.move_target.distance_to(goal)<120.0):continue
		u.order_move(goal,team.branch=="进攻")

static func cast(world,team:Dictionary,key:String,point:Vector2) -> bool:
	var id:="SpecialPower_GDI_"+key
	var spec:=Powers.spec_of(id)
	if spec.is_empty() or team.energy<spec.cost or team.cds.get(key,0.0)>0:return false
	if not Powers.apply_power_effect(world,"ally",id,point):return false
	team.energy-=spec.cost
	team.cds[key]=SQUAD_SKILL_COOLDOWN
	return true

static func build(world,team:Dictionary,anchor:Vector2,front:Vector2,cycle:int) -> void:
	if team.has("plan") and team.built>=team.plan.size():return
	for b in world.buildings:
		if world.actor_alive(b) and b.special.has("gdi_patrol") and b.under_construction:return
	if not team.has("plan"):
		var queue:=PLAN.duplicate()
		if cycle<10:queue=["GUARDIAN","MISSILE","FALCON","MISSILE","GUARDIAN","MISSILE","FALCON","MISSILE"]
		elif cycle<12:queue=["GUARDIAN","MISSILE","FALCON","GUARDIAN","MISSILE","FOCUS","SKYSTRIKE"]
		for u in world.units:
			if world.actor_alive(u) and GameData.unit_production_category(u.data)=="air" and BattleRequest.is_house(u.side) and not BattleRequest.friendly("ally",u.side) and u.position.distance_to(anchor)<1300:
				queue.push_front(queue.pop_at(1))
				break
		team.plan=queue
	var plan:Array=team.plan
	if team.built>=plan.size():return
	var id:String="C4GDI_"+plan[team.built]
	var data:=GameData.get_building(id)
	var cost:=-int(data.power)
	var capacity:=int(GameData.get_building("C4GDI_CRAWLER_DEF").power)
	if cost<=0 or team.spent+cost>capacity:return
	for i in 48:
		var slot:=int(team.get("cursor",0))%144
		team.cursor=slot+1
		var pos:=anchor+front.rotated(TAU*(slot%24)/24.0)*(180.0+80.0*floori(slot/24.0))
		if not world.build_spot_ok(pos,data,true,"ally",null,true,"").ok:continue
		var tower=world._place_building(id,"ally",pos,false,true,true)
		if tower==null:return
		tower.special.gdi_patrol=true
		tower.build_cost=0.0
		tower.power=0
		tower.powered=false
		team.site=pos
		team.spent+=cost
		team.built+=1
		return
