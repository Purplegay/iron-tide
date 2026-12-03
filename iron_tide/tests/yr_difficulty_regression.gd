extends "res://tests/base_recovery_regression.gd"
const Retail = preload("res://scripts/world/retail_skirmish.gd")
const Planner = preload("res://scripts/world/retail_team_planner.gd")

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	await paid_team()
	for multi in [false,true]:
		for rank in 7:
			await run_house(rank,multi)
	FileAccess.open(output_dir.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failed":failed},"  "))
	print("YR DIFFICULTY checks=",checks.size()," failed=",failed)
	get_tree().quit(0 if failed==0 else 1)

func run_house(rank:int,multi:bool) -> void:
	var country:String=["古巴","美国","尤里"][rank%3]
	var config:={"country":"GDI (C&C4)","enemy_country":country,"difficulty":rank,"opening":"prebuilt","starting_funds":50000,"fog_of_war":false,"map_layout":"yr_crctbrd" if multi else "exp_plain"}
	if multi:
		config.difficulty=6-rank
		config.houses=[{"country":"美国","team":1},{"country":country,"team":2,"difficulty":rank},{"country":"美国","team":1,"difficulty":1}]
	BattleRequest.configure_skirmish(MatchRules.EXTENDED,config)
	screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	battle=screen.battle
	var ai=battle.house_controllers.enemy if multi else battle.skirmish_ai
	var tag:="%s %s %s "%[country,rank,multi]
	check(ai.difficulty==rank and ai.uses_yr_strategy(),tag+"seat rank")
	check(battle.uses_yr_economy("enemy")==(rank<3),tag+"economy route")
	var before:float=ai.funds
	if rank<3:
		check(is_equal_approx(before,battle.funds),tag+"equal opening funds",[before,battle.funds])
		check(is_equal_approx(battle.EconomyCycle.income_factor(battle,"enemy"),1.0+0.5*rank),tag+"virtual ore purifiers")
		battle.credit_income("enemy",100,true)
		check(is_equal_approx(ai.funds-before,100),tag+"ordinary income")
		before=ai.funds
	ai.Economy.subsidy(ai,10.0)
	check((ai.funds>before)==(rank>=3),tag+"subsidy")
	ai._rng.seed=713
	var type_id:String=["E2","E1","INIT"][rank%3]
	for i in 34: battle.spawn_unit(type_id,"enemy",ai.rally+Vector2(i%6,i/6.0)*10.0)
	check(battle.ai_living_count("enemy")>=32,tag+"actual army threshold")
	var state:Dictionary=ai.ai_state
	battle.update_ai_strength("enemy",64)
	check(not state.has("campaign_due") and not state.has("full_sortie_due"),tag+"no strength forced attack")
	state.campaign_started=true
	state.campaign_due=true
	state.full_sortie_due=true
	state.attack_dispatch={"units":[]}
	var old=battle._units_for_side("enemy").back()
	old.special.ai_campaign_role="attack"
	var snap=BattleSaves.Snapshot.new()
	snap.restore(battle,snap.capture(battle))
	ai=battle.house_controllers.enemy if multi else battle.skirmish_ai
	state=ai.ai_state
	ai._train_t=0.0
	ai._attack_t=0.0
	for i in 5:
		if multi: state.think=0.0
		ai.run_decisions(2.0)
	check(not state.has("attack_dispatch") and not state.has("campaign_started") and not state.has("campaign_due") and ai.a_attacks==0,tag+"no custom dispatch after restore")
	check(battle._units_for_side("enemy").all(func(u):return not u.special.has("ai_campaign_role")),tag+"no stale roles")
	var plan:Dictionary=state.get(Planner.STATE,{})
	check(plan.get("serial",0)>0,tag+"natural AIMD selection",plan.get("left"))
	if plan.has("left"):
		var delay:float=[3500,2500,2000][mini(rank,2)]/15.0
		check(plan.left<=delay and plan.left>=delay-10.0,tag+"retail delay",plan.left)
		for job in plan.jobs.values():
			check(Retail.RULES.data.triggers[job.trigger].difficulty[mini(rank,2)],tag+"eligible trigger",job.trigger)
	await finish()

func paid_team() -> void:
	BattleRequest.configure_skirmish(MatchRules.EXTENDED,{"enemy_country":"古巴","difficulty":0,"opening":"prebuilt","starting_funds":50000,"fog_of_war":false,"map_layout":"exp_plain"})
	screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	battle=screen.battle
	var ai=battle.skirmish_ai
	for id in ["NAPOWR","NAREFN","NAHAND","NAWEAP"]:
		if Retail.site(ai,id,ai.base_center)!=null: continue
		var point:Vector2=ai.Operations.build_spot(ai,id)
		if point.is_finite(): battle._place_building(id,"enemy",point,true)._buildup_play=-1
	battle._update_power()
	var factory=Retail.site(ai,"NAWEAP",ai.base_center)
	check(factory!=null,"Cuba has an operational factory")
	if factory==null:
		await finish()
		return
	Retail.tick(ai,0.1)
	var plan:Dictionary=ai.ai_state[Planner.STATE]
	Planner.activate(ai,plan,"0ECCB40C-G")
	Retail.tick(ai,1.0)
	check(factory.production.count("DRON")==1,"AIMD Easy requests a missing member once",factory.production.duplicate())
	var balance:float=ai.funds
	for i in 4: factory._process(GameData.ra2_build_time(GameData.get_unit("DRON")))
	check(is_equal_approx(balance-ai.funds,battle.production_price(GameData.get_unit("DRON"),"enemy")),"Cuba pays the production cost",balance-ai.funds)
	Retail.tick(ai,2.0)
	var job:Dictionary=plan.jobs.yr_1
	check(job.active and job.members.size()==1 and job.members[0].special.get(Retail.MEMBER)=="yr_1","produced member starts its own AIMD script")
	if job.active:
		var member=job.members[0]
		var step:int=job.step
		var snap=BattleSaves.Snapshot.new()
		snap.restore(battle,snap.capture(battle))
		ai=battle.skirmish_ai
		job=ai.ai_state[Planner.STATE].jobs.yr_1
		member=job.members[0]
		check(job.step==step and member.special.get(Retail.MEMBER)=="yr_1" and not member.special.has("ai_campaign_role"),"save preserves exclusive team ownership and script cursor")
		ai._recruit_idle()
		check(not ai._army.has(member),"generic rally cannot steal scripted unit")
	await finish()
