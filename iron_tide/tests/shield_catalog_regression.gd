extends "res://tests/base_recovery_regression.gd"
const View=preload("res://scripts/ui/shield_readout.gd")
const SPECS=[
	["MTNK","","hero_stationary_shield"],["E2","","furnace_prone"],["MGTK","progression_v1","mirror_shield"],
	["MTNK","progression_v2","module_shield"],["SREF","progression_v2","prism_shield"],
	["V3","progression_v2","bulkhead_shield"],["SUB","progression_v2","pressure_shield"],
	["DMISL","progression_v2","escort_shield"],["DEST","progression_v2","water_relay_shield"],
	["MTNK","","expedition_shield"],["MTNK","","boris_radio_shield"],
	["TANY","commando_hero_v2","shield"],["TANY","commando_hero_v2","swim_shield"],
	["ORCA","peregrine","rearm_shield"],["ORCA","peregrine","maintenance_shield"],
	["TTNK","leizhu","shield"],["TTNK","leizhu","stolen"],
	["TTNK","leizhu","recycled"],["TTNK","leizhu","emergency_shield"]]

func _ready() -> void:
	output_dir=OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):get_tree().quit(2);return
	await get_tree().process_frame
	for spec in SPECS:await shield_case(spec)
	await stacking()
	await other_shields()
	await enemy_and_convoy_feedback()
	await yuriko_countdown()
	await capacitor_marker()
	FileAccess.open(output_dir.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failed":failed},"  "))
	get_tree().quit(0 if failed==0 else 1)

func _float_texts() -> Array:
	return battle.effects_root.get_children().filter(func(n):return n is Effects.FloatText and not n.is_queued_for_deletion())

func _clear_float_texts() -> void:
	for fx in _float_texts():
		fx.free()

func seed_shield(unit,spec:Array) -> void:
	var key:String=spec[2]
	var state:Dictionary=unit.special if spec[1]=="" else unit.special.get_or_add(spec[1],{"side":unit.side})
	state[key]=20.0 if key in ["expedition_shield","rearm_shield","emergency_shield"] else {"hp":20.0,"maximum":20.0,"left":10.0,"side":unit.side}
	if key=="hero_stationary_shield":unit.special.academy_hero="MTNK"
	if key=="furnace_prone":state[key].rank=0
	if key=="expedition_shield":BattleRequest.combat_context.expedition={"country":"美国","buffs":{}}
	if spec[1] in ["commando_hero_v2","peregrine","leizhu"]:
		unit.special.academy_hero=unit.unit_id
		unit.special.hero_command_rank=2;unit.special.hero_survival_rank=2
		state.side=unit.side
	if spec[1]=="peregrine":
		unit.passive={"id":"ps_peregrine_rearm"};state.cycle=0
	if spec[1]=="leizhu":state.quiet=0.0;state.marks={}

func shield_case(spec:Array) -> void:
	start(MatchRules.EXTENDED)
	var unit=battle.spawn_unit(spec[0],"ally",Vector2(1000,1000));unit.max_hp=10000;unit.hp=10000
	unit.special.audit_owner=true;seed_shield(unit,spec)
	var saved:Dictionary=unit.special.duplicate(true);var label:String=spec[1]+"/"+spec[2]
	check(is_equal_approx(View.amount(unit),20),label+" visible amount matches real shield")
	var world_shield := View.summary(unit,false)
	check(world_shield.amount==20 and world_shield.fraction>0.0,label+" unselected world bar includes this shield")
	View.summary(unit);check(unit.special==saved,label+" presentation does not mutate combat state")
	battle.select_unit(unit,false);battle._emit_selection();screen.hud._refresh_selection();screen.hud._refresh_selection_live(false)
	if unit.unit_id=="DMISL":check(battle.selected_units.is_empty(),"missile remains unselectable; world readout still exposes escort shield")
	else:check(screen.hud.sel_shield_label.visible and screen.hud.sel_shield_label.text.begins_with("20") and not screen.hud.sel_shield_label.text.contains("护盾"),label+" real HUD displays shield without Chinese prefix")
	_clear_float_texts();unit._hp_flash=0.0
	unit.receive_hit(5,"bullet")
	var remains:=View.amount(unit)
	var absorbed:=20.0-remains
	var labels:=_float_texts()
	var expected_block:=Unit.TankHero.Shield.hit_caption(absorbed,0.0,"ally")
	check(unit.hp==10000 and remains>0 and remains<20,label+" real receiver debits shield before health")
	check(unit._hp_flash==0.0,label+" fully absorbed hit does not flash health bar")
	check(labels.size()==1 and labels[0].text==expected_block and labels[0].color==Unit.TankHero.Shield.COLOR,label+" fully absorbed hit shows cyan shield caption instead of red zero",labels.map(func(n):return n.text))
	var hit_shield := View.summary(unit,false)
	check(is_equal_approx(hit_shield.amount,remains) and hit_shield.fraction<world_shield.fraction,label+" blue world bar shrinks as shield absorbs damage")
	screen.hud._refresh_selection_live(false)
	if unit.unit_id!="DMISL":check(screen.hud.sel_shield_label.text.begins_with(HpBar.shield_number(remains)) and not screen.hud.sel_shield_label.text.contains("护盾"),label+" HUD follows actual debit without Chinese prefix")
	var codec=BattleSaves.Snapshot.new();var path:=output_dir.path_join(str(SPECS.find(spec))+".bin")
	var file=FileAccess.open(path,FileAccess.WRITE);file.store_var(codec.capture(battle),false);file.close()
	file=FileAccess.open(path,FileAccess.READ);var snap=file.get_var(false);file.close();codec.restore(battle,snap)
	unit=battle.units.filter(func(u):return u.special.get("audit_owner",false))[0]
	check(codec.error.is_empty() and is_equal_approx(View.amount(unit),remains),label+" binary save restores remaining shield")
	_clear_float_texts();unit._hp_flash=0.0
	unit.receive_hit(100,"bullet")
	var overflow_labels:=_float_texts()
	var expected_overflow:=Unit.TankHero.Shield.hit_caption(remains,10000.0-unit.hp,"ally")
	check(View.amount(unit)==0 and unit.hp<10000 and not unit._dead,label+" break passes overflow to health")
	check(unit._hp_flash==1.0 and overflow_labels.size()==1 and overflow_labels[0].text==expected_overflow,label+" overflow hit flashes health bar and reports shield plus health loss",overflow_labels.map(func(n):return n.text))
	check(View.summary(unit,false).fraction==0.0,label+" depleted shield no longer fills the world bar")
	await finish()

func other_shields() -> void:
	start(MatchRules.EXTENDED)
	var unit=battle.spawn_unit("HTNK","ally",Vector2(1000,1000))
	unit.special.progression_v1={"scrap":[10.0,15.0]}
	var hp:float=unit.hp
	check(View.amount(unit)==25,"scrap armor contributes remaining absorption across layers")
	_clear_float_texts();unit._hp_flash=0.0
	unit.receive_hit(5,"bullet")
	var scrap_labels:=_float_texts()
	check(unit.hp==hp and View.amount(unit)<25 and View.amount(unit)>0,"scrap armor readout follows actual absorption")
	check(unit._hp_flash==0.0 and scrap_labels.size()==1 and scrap_labels[0].text==Unit.TankHero.Shield.hit_caption(25.0-View.amount(unit),0.0,"ally") and scrap_labels[0].color==Unit.TankHero.Shield.COLOR,"scrap armor fully absorbed hit reports shield caption without health flash",scrap_labels.map(func(n):return n.text))
	var building=battle.buildings.filter(func(b):return b.side=="enemy")[0]
	building.special.brutal_shield=20.0;hp=building.hp
	battle.select_building(building);battle._emit_selection()
	check(screen.hud.sel_shield_label.visible and View.amount(building)==20,"building HUD includes actual shield")
	building.receive_hit(5,"bullet");screen.hud._refresh_selection_live(false)
	check(building.hp==hp and View.amount(building)<20,"building shield absorbs through real damage entry")
	building.special.brutal_shield=0.0;screen.hud._refresh_selection_live(false)
	check(not screen.hud.sel_shield_label.visible,"exhausted building shield disappears from HUD")
	building.special.force_shield_left=5.0
	screen.hud._refresh_selection_live(false)
	check(View.summary(building,false).protected and View.amount(building)==0 and screen.hud.sel_shield_label.text=="防护中","force shield shows protection without invented durability")
	building.special.erase("force_shield_left")
	unit.special.rescue_shield=true
	var protection := View.summary(unit)
	check(protection.protected and protection.text.ends_with("防护中") and protection.details.contains("救援保护"),"non-HP rescue protection stays distinct from finite scrap armor")
	unit.special.erase("rescue_shield")
	unit.special.iron_left=4.0
	check(View.summary(unit,false).protected and View.amount(unit)>0,"non-HP protection can coexist with finite shields")
	unit.special.erase("iron_left")
	check(not View.summary(unit,false).protected,"protection marker clears when its source expires")
	await finish()

func yuriko_countdown() -> void:
	start(MatchRules.EXTENDED)
	var unit = battle.spawn_unit("YURIKO", "ally", Vector2(1000,1000))
	var psi = preload("res://scripts/units/yuriko.gd")
	var saved_hp: float = unit.hp
	unit.special.psi_shield = 4.2
	battle.allied_state.yuriko_field = unit
	var world_view := View.summary(unit, false)
	check(world_view.psi_left == 4.2 and world_view.amount == 0.0 and not world_view.protected,"Yuriko countdown is separate from blue durability and generic protection")
	battle.select_unit(unit,false);battle._emit_selection();screen.hud._refresh_selection();screen.hud._refresh_selection_live(false)
	var panel: Label = screen.hud.sel_shield_label
	var timer := panel.get_parent().get_node_or_null("PsiShieldCountdown") as Label
	check(timer != null and timer.visible and timer.text == "5s" and not panel.visible,"real selected HUD shows the dedicated numeric countdown instead of shield HP")
	unit.receive_hit(20.0,"bullet")
	check(unit.hp == saved_hp and View.summary(unit,false).psi_left == 4.2,"absorbing a hit does not spend countdown time")
	psi.tick(unit,1.3);screen.hud._refresh_selection_live(false)
	check(timer != null and timer.visible and timer.text == "3s","actual Yuriko timer updates the HUD")
	unit.special.progression_v1={"scrap":[10.0]}
	screen.hud._refresh_selection_live(false)
	check(timer != null and timer.visible and panel.visible and panel.text == "10","actual shield HP coexists with the countdown without Chinese prefix")
	psi.tick(unit,3.0);screen.hud._refresh_selection_live(false)
	check(timer != null and not timer.visible and View.summary(unit,false).psi_left == 0.0 and panel.visible,"countdown vanishes on expiry without hiding other shields")
	for side_name in ["ally", "enemy", "neutral"]:
		check(HpBar.world_fill(side_name, 1.0) == HpBar.TIER_HI and HpBar.world_fill(side_name, 0.5) == HpBar.TIER_MID and HpBar.world_fill(side_name, 0.2) == HpBar.TIER_LOW, side_name + " world health bar uses RA3 green/yellow/red tiers")
	check(HpBar.readout("ally", 100.0, 120.0, 50.0) == "100/120" and HpBar.psi_countdown(4.2) == "5s", "world HP readout omits shield text and psi countdown omits Chinese")
	await finish()

func capacitor_marker() -> void:
	start(MatchRules.EXTENDED)
	var unit=battle.spawn_unit("TTNK","ally",Vector2(1000,1000))
	BattleRequest.combat_context.unit_talents.TTNK={"ground_capacitor":3}
	var rules=preload("res://scripts/units/expansion_rules.gd")
	var talents=preload("res://scripts/units/expansion_talents.gd")
	rules.state(unit).shot_idle=3.0;talents.tick(unit,2.1)
	unit.position+=Vector2(60,0);talents.tick(unit,.1)
	var state:Dictionary=rules.state(unit)
	check(state.has("capacitor") and state.capacitor.point==Vector2(1000,1000),"Tesla ground capacitor is anchored to the departed position")
	var token=unit.get_meta(preload("res://scripts/units/ground_capacitor_token.gd").META).get_ref()
	check(token!=null and token.global_position==state.capacitor.point and token.get_parent()==battle.effects_root,"capacitor has an independent world token at the drop point")
	check(View.amount(unit)==0,"ground capacitor marker is not a shield")
	unit.position+=Vector2(100,0);talents.tick(unit,.1)
	check(state.capacitor.point==Vector2(1000,1000),"moving again retains the capacitor world position")
	check(token.global_position==Vector2(1000,1000) and get_tree().get_nodes_in_group("ground_capacitor_token").size()==1,"movement reuses one anchored token")
	talents.tick(unit,8)
	check(not state.has("capacitor"),"ground capacitor marker expires without leaving permanent state")
	check(token.is_queued_for_deletion(),"expired capacitor removes its token")
	await finish()
	start(MatchRules.EXTENDED)
	unit=battle.spawn_unit("TTNK","ally",Vector2(1000,1000))
	unit.special.progression_v1={"capacitor":{"point":Vector2(940,1000),"left":3.5,"damage":0.2}}
	preload("res://scripts/units/ground_capacitor_token.gd").sync(unit)
	var codec=BattleSaves.Snapshot.new();codec.restore(battle,codec.capture(battle))
	unit=battle.units.filter(func(u):return u.unit_id=="TTNK")[0]
	token=unit.get_meta(preload("res://scripts/units/ground_capacitor_token.gd").META).get_ref()
	check(codec.error.is_empty() and battle.paused and token.global_position==Vector2(940,1000) and token.seconds==4,"paused snapshot immediately rebuilds token without advancing gameplay")
	check(get_tree().get_nodes_in_group("ground_capacitor_token").size()==1,"snapshot removes obsolete token before restoring one")
	var victim=battle.spawn_unit("MTNK","enemy",Vector2(940,1000))
	var hp:float=victim.hp
	talents.tick(unit,.1)
	check(victim.hp<hp and token.is_queued_for_deletion(),"trigger consumes capacitor and removes token with real damage")
	await finish()

func stacking() -> void:
	start(MatchRules.EXTENDED)
	var unit=battle.spawn_unit("MTNK","ally",Vector2(1000,1000));unit.max_hp=10000;unit.hp=10000
	seed_shield(unit,["MTNK","","boris_radio_shield"]);seed_shield(unit,["MTNK","progression_v2","module_shield"])
	check(View.amount(unit)==40 and View.entries(unit).size()==2,"stacked shield totals and source breakdown")
	_clear_float_texts();unit._hp_flash=0.0
	unit.receive_hit(25,"bullet")
	var stacked_absorbed:=40.0-View.amount(unit)
	var stacked_labels:=_float_texts()
	check(unit.hp==10000 and View.amount(unit)<40 and View.amount(unit)>0,"multiple shields absorb without double charging HP")
	check(unit._hp_flash==0.0 and stacked_labels.size()==1 and stacked_labels[0].text==Unit.TankHero.Shield.hit_caption(stacked_absorbed,0.0,"ally") and stacked_labels[0].color==Unit.TankHero.Shield.COLOR,"stacked shields report combined absorption once without health flash",stacked_labels.map(func(n):return n.text))
	var ordinary=battle.spawn_unit("TTNK","ally",Vector2(1300,1000))
	check(View.amount(ordinary)==0 and not View.summary(ordinary).visible,"ordinary Tesla tank has no invented hero shield")
	await finish()

func enemy_and_convoy_feedback() -> void:
	start(MatchRules.EXTENDED)
	var scout=battle.spawn_unit("MTNK","ally",Vector2(1000,1000));scout.max_hp=10000;scout.hp=10000
	var enemy=battle.spawn_unit("MTNK","enemy",Vector2(1060,1000));enemy.max_hp=10000;enemy.hp=10000
	seed_shield(enemy,["MTNK","progression_v2","module_shield"])
	if battle.fog != null: battle.fog.rebuild()
	check(battle.actor_visible_to("ally",enemy),"enemy test unit is visible to ally for shield feedback check")
	_clear_float_texts();enemy._hp_flash=0.0
	enemy.receive_hit(5,"bullet")
	var enemy_block:=_float_texts()
	check(enemy.hp==10000 and enemy._hp_flash==0.0 and enemy_block.size()==1 and enemy_block[0].text=="护盾受击" and enemy_block[0].color==Unit.TankHero.Shield.COLOR,"enemy unit shield absorption reports 护盾受击 without flashing health",enemy_block.map(func(n):return n.text))
	_clear_float_texts();enemy._hp_flash=0.0
	enemy.receive_hit(100,"bullet")
	var enemy_overflow:=_float_texts()
	var enemy_hp_loss: float = 10000.0 - float(enemy.hp)
	check(enemy_hp_loss>0 and enemy._hp_flash==1.0 and enemy_overflow.size()==1 and enemy_overflow[0].text=="护盾受击 · 生命 -"+HpBar.shield_number(enemy_hp_loss),"enemy unit shield overflow reports 护盾受击 plus health loss and flashes health",enemy_overflow.map(func(n):return n.text))
	scout.special.convoy_rescue_shield=20.0
	scout.add_buff("convoy_rescue",6.0,1.0,"紧急拖救")
	_clear_float_texts();scout._hp_flash=0.0
	scout.receive_hit(5,"bullet")
	var rescue_rem:float=float(scout.special.convoy_rescue_shield)
	var rescue_labels:=_float_texts()
	check(scout.hp==10000 and rescue_rem<20.0 and rescue_rem>0.0 and scout._hp_flash==0.0 and rescue_labels.size()==1 and rescue_labels[0].text==Unit.TankHero.Shield.hit_caption(20.0-rescue_rem,0.0,"ally") and rescue_labels[0].color==Unit.TankHero.Shield.COLOR,"convoy rescue shield fully absorbed hit reports shield caption without health flash",rescue_labels.map(func(n):return n.text))
	_clear_float_texts();scout._hp_flash=0.0
	scout.receive_hit(100,"bullet")
	var rescue_overflow:=_float_texts()
	check(float(scout.special.convoy_rescue_shield)<=0.0 and scout.hp<10000 and scout._hp_flash==1.0 and rescue_overflow.size()==1 and rescue_overflow[0].text==Unit.TankHero.Shield.hit_caption(rescue_rem,10000.0-scout.hp,"ally"),"convoy rescue shield overflow reports shield plus health loss and flashes health",rescue_overflow.map(func(n):return n.text))
	await finish()

