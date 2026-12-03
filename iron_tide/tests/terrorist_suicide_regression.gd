extends "res://tests/allied_abilities_regression.gd"
## Regression suite for Cuban Terrorist (TERROR) detonation:
## - No opaque slow RING1 overlay on TerrorBomb / CRTerrorBomb; authentic MININUKE + bright flash.
## - Retail ExplosionBarrel audio registered and actually played on detonation.
## - Self-vaporization on suicide / death blast (no Die1 lying-corpse animation).
## - Negative case: Temporal erasure never detonates TerrorBomb.
## - love_peace weapon cosmetic cleanly replaces MININUKE while keeping explosion audio & damage.
## - Retail multi-tile building blast + close approach reach (no premature 1.5-cell whiff).
## - IFV (FV) + TERROR (CRTerrorBomb) detonates once on attack or destruction without double-blast.
## - Sparkcore hero (燃芯) uses authentic audio & MININUKE/TWLT050 visuals and never suicides.

const Sparkcore = preload("res://scripts/units/sparkcore_hero.gd")
const DeathFx = preload("res://scripts/core/yr_death_fx.gd")

func reset_field() -> void:
	for node in battle.units + battle.buildings:
		if is_instance_valid(node): node.free()
	battle.units.clear(); battle.buildings.clear()
	for fx in battle.effects_root.get_children(): fx.free()
	var idle = battle.get_node_or_null("__IdleDeathEffects")
	if idle != null:
		for fx in idle.get_children(): fx.free()
	battle.allied_state.clear()
	battle.paused = false; battle.ended = false

func exercise_mode(mode: String) -> void:
	setup_logistics_scene(mode, "古巴")
	for group in ["obstacles", "resource_nodes"]:
		for node in get_tree().get_nodes_in_group(group): node.free()
	if battle.fog != null: battle.fog.free(); battle.fog = null
	battle.water_rects = []; battle.path_service.set_water([])
	reset_field()

	# 1. Sound registration & wav resolution
	check(GameData.has_ra2_sound("ExplosionBarrel"), mode + " ExplosionBarrel registered in GameData")
	var barrel_files: Array = GameData.ra2_sound_files("ExplosionBarrel")
	check(barrel_files.size() == 3 and barrel_files.has("gexpbara.wav"), mode + " ExplosionBarrel resolves 3 retail wavs", barrel_files)
	check(GameData.has_ra2_sound("Explosion11") and GameData.has_ra2_sound("Explosion14"), mode + " missing death explosion specs registered")
	check(GameData.has_ra2_sound("InfantryZap") and GameData.has_ra2_sound("InfantryPsyCrush") and GameData.has_ra2_sound("InfantryMelt"), mode + " missing infantry death specs registered")

	# 2. Normal Cuban TERROR active detonation: MININUKE only (no RING1), ExplosionBarrel plays, vaporizes without Die1
	var p0 := Vector2(1500, 1200)
	MetaProgress.set_cosmetic("TERROR", "weapon_fx", "stock")
	var victim = actor("MTNK", "enemy", p0 + Vector2(24, 0))
	victim.hp = 10000.0; victim.max_hp = 10000.0
	var terror = actor("TERROR", "ally", p0)
	var sfx_before: int = Ra2Sfx.a_plays
	var fx_before: int = battle.effects_root.get_child_count()
	terror.attack_target = victim
	terror.attack_ordered = true
	terror._fire_shot(victim)
	var new_fx: Array = battle.effects_root.get_children().slice(fx_before)
	var rings: Array = new_fx.filter(func(n): return n is Ra2Fx and str(n.anim.get("image", n.anim.get("id", ""))).to_upper() == "RING1")
	var nukes: Array = new_fx.filter(func(n): return n.get_script() == DeathFx and str(n.art.get("sound", "")) == "ExplosionBarrel")
	check(rings.is_empty(), mode + " TERROR detonation never spawns slow opaque RING1 overlay", rings.size())
	check(nukes.size() == 1, mode + " TERROR detonation plays retail MININUKE death animation", nukes.size())
	check(Ra2Sfx.a_plays > sfx_before, mode + " TERROR detonation plays real explosion audio (not silent)", [sfx_before, Ra2Sfx.a_plays])
	check(terror._dead and terror._dying == 0.0 and terror.is_queued_for_deletion(), mode + " TERROR vaporizes immediately with no Die1 corpse", [terror._dead, terror._dying, terror.is_queued_for_deletion()])
	check(victim.hp < 10000.0, mode + " TERROR damages nearby enemy unit", victim.hp)

	# 3. Killed TERROR (enemy fire) also detonates MININUKE without RING1 and vaporizes
	reset_field()
	var p1 := Vector2(1500, 1200)
	var shooter = actor("E1", "enemy", p1 + Vector2(30, 0))
	var t_killed = actor("TERROR", "ally", p1)
	var fx1: int = battle.effects_root.get_child_count()
	t_killed.receive_hit(500.0, "bullet", {}, shooter, "SA")
	var spawned1: Array = battle.effects_root.get_children().slice(fx1)
	var rings1: Array = spawned1.filter(func(n): return n is Ra2Fx and str(n.anim.get("image", n.anim.get("id", ""))).to_upper() == "RING1")
	var nukes1: Array = spawned1.filter(func(n): return n.get_script() == DeathFx and str(n.art.get("sound", "")) == "ExplosionBarrel")
	check(t_killed._dead and t_killed._dying == 0.0 and t_killed.is_queued_for_deletion(), mode + " killed TERROR vaporizes on death blast")
	check(rings1.is_empty() and nukes1.size() == 1, mode + " killed TERROR plays MININUKE without RING1", [rings1.size(), nukes1.size()])
	check(shooter._dead or shooter.hp <= 0.0, mode + " killed TERROR blasts adjacent enemy shooter")

	# 4. Negative case: Temporal erasure never triggers TerrorBomb
	reset_field()
	var p2 := Vector2(1500, 1200)
	var bystander = actor("MTNK", "enemy", p2 + Vector2(20, 0))
	var bhp: float = bystander.hp
	var t_chrono = actor("TERROR", "ally", p2)
	var fx2: int = battle.effects_root.get_child_count()
	t_chrono._die(null, true)
	var spawned2: Array = battle.effects_root.get_children().slice(fx2)
	check(is_equal_approx(bystander.hp, bhp) and spawned2.is_empty(), mode + " temporal erasure suppresses TERROR explosion completely", [bystander.hp, bhp, spawned2.size()])

	# 5. love_peace cosmetic cleanly replaces MININUKE while keeping sound and exact stock damage
	reset_field()
	var p3 := Vector2(1500, 1200)
	var target3 = actor("MTNK", "enemy", p3 + Vector2(18, 0))
	target3.hp = 10000.0; target3.max_hp = 10000.0
	MetaProgress.set_cosmetic("TERROR", "weapon_fx", "stock")
	var t_stock = actor("TERROR", "ally", p3)
	t_stock._fire_shot(target3)
	var stock_dmg: float = 10000.0 - float(target3.hp)
	target3.hp = 10000.0
	MetaProgress.owned_cosmetics["love_peace"] = true
	MetaProgress.set_cosmetic("TERROR", "weapon_fx", "love_peace")
	var fx3: int = battle.effects_root.get_child_count()
	var sfx3: int = Ra2Sfx.a_plays
	var t_love = actor("TERROR", "ally", p3)
	t_love._fire_shot(target3)
	var love_dmg: float = 10000.0 - float(target3.hp)
	var spawned3: Array = battle.effects_root.get_children().slice(fx3)
	var love_nodes: Array = spawned3.filter(func(n): return n.get_script() == Effects.Looks and n.style == "love_peace")
	var stock_nukes3: Array = spawned3.filter(func(n): return n.get_script() == DeathFx and str(n.art.get("sound", "")) == "ExplosionBarrel")
	check(is_equal_approx(love_dmg, stock_dmg), mode + " love_peace preserves exact stock damage", [love_dmg, stock_dmg])
	check(love_nodes.size() == 1 and stock_nukes3.is_empty(), mode + " love_peace replaces MININUKE cleanly without overlapping", [love_nodes.size(), stock_nukes3.size()])
	check(Ra2Sfx.a_plays > sfx3, mode + " love_peace still plays ExplosionBarrel sound")
	MetaProgress.set_cosmetic("TERROR", "weapon_fx", "stock")

	# 6. Building approach + multi-tile retail blast damage (close contact wrecks steel plant & wood barracks)
	reset_field()
	var b_pos := Vector2(1600, 1200)
	var plant = battle._place_building("NAPOWR", "enemy", b_pos, true)
	var start_hp: float = plant.hp
	var t_rush = actor("TERROR", "ally", b_pos + Vector2(220, 0))
	battle._refresh_pathing()
	t_rush.attack_target = plant
	t_rush.attack_ordered = true
	t_rush.fire_stance = "free"
	# Verify it does NOT detonate prematurely at 1.4 cells from edge
	var edge_x: float = plant.footprint_clearance(Vector2.RIGHT)
	t_rush.position = b_pos + Vector2(edge_x + 76.0, 0)
	check(not t_rush._weapon_target_valid(plant), mode + " TERROR closes past 1.4-cell edge before detonating")
	# Simulate closing in until detonation
	var detonated := false
	for _step in 180:
		if not is_instance_valid(t_rush) or t_rush._dead:
			detonated = true
			break
		t_rush._physics_process(1.0 / 30.0)
		if t_rush._dead:
			detonated = true
			break
	check(detonated, mode + " TERROR approaches building smoothly without stalling and detonates")
	var b_dmg: float = start_hp - maxf(0.0, float(plant.hp))
	check(b_dmg >= 450.0, mode + " TERROR multi-tile blast deals retail-grade damage to steel plant (not 210 scratch)", [b_dmg, start_hp, plant.hp])

	# 7. Allied IFV (FV) loaded with TERROR (CRTerrorBomb): detonates once on attack, no infinite spam, no double blast
	reset_field()
	var p7 := Vector2(1500, 1200)
	var dummy = actor("MTNK", "enemy", p7 + Vector2(20, 0))
	dummy.hp = 10000.0; dummy.max_hp = 10000.0
	var fv = actor("FV", "ally", p7)
	var rider = actor("TERROR", "ally", p7 + Vector2(5, 0))
	fv.logistics.passengers.append(rider)
	rider.set_stowed(fv)
	AlliedAbilities.refresh_ifv_art(fv)
	fv._refresh_weapon_derived()
	var fx7: int = battle.effects_root.get_child_count()
	fv.attack_target = dummy
	fv._fire_shot(dummy)
	var spawned7: Array = battle.effects_root.get_children().slice(fx7)
	var rings7: Array = spawned7.filter(func(n): return n is Ra2Fx and str(n.anim.get("image", n.anim.get("id", ""))).to_upper() == "RING1")
	var nukes7: Array = spawned7.filter(func(n): return n.get_script() == DeathFx and str(n.art.get("sound", "")) == "ExplosionBarrel")
	var expected_fv: float = floorf(Ra2Damage.target_damage(250.0, "TerrorBombWH", dummy, p7.distance_to(dummy.position)))
	var actual_fv: float = 10000.0 - float(dummy.hp)
	check(fv._dead and rider._dead, mode + " Terrorist IFV self-destructs with passenger on attack")
	check(rings7.is_empty() and nukes7.size() == 1, mode + " Terrorist IFV plays single MININUKE without RING1", [rings7.size(), nukes7.size()])
	check(absf(actual_fv - expected_fv) <= 2.0, mode + " Terrorist IFV deals single 250-base CRTerrorBomb blast (no double explosion)", [actual_fv, expected_fv])

	# 8. Destroyed Terrorist IFV also triggers single CRTerrorBomb death blast
	reset_field()
	var p8 := Vector2(1500, 1200)
	var dummy8 = actor("MTNK", "enemy", p8 + Vector2(20, 0))
	dummy8.hp = 10000.0; dummy8.max_hp = 10000.0
	var fv8 = actor("FV", "ally", p8)
	var rider8 = actor("TERROR", "ally", p8 + Vector2(5, 0))
	fv8.logistics.passengers.append(rider8)
	rider8.set_stowed(fv8)
	AlliedAbilities.refresh_ifv_art(fv8)
	fv8._refresh_weapon_derived()
	fv8.receive_hit(5000.0, "cannon", {}, dummy8, "AP")
	var actual_fv8: float = 10000.0 - float(dummy8.hp)
	check(fv8._dead and rider8._dead and absf(actual_fv8 - expected_fv) <= 2.0, mode + " destroyed Terrorist IFV triggers single CRTerrorBomb death blast", [actual_fv8, expected_fv])

	# 9. Oil derrick (CAOILD) death: no slow opaque RING1 overlay, plays retail explosion animations & multi-tile OilExplosionWH blast
	reset_field()
	var oil_pos := Vector2(1600, 1200)
	var oil = battle._place_building("CAOILD", "enemy", oil_pos, true)
	var near_plant = battle._place_building("NAPOWR", "enemy", oil_pos + Vector2(125, 0), true)
	var near_hp_before: float = near_plant.hp
	var fx_oil: int = battle.effects_root.get_child_count()
	oil._die()
	var oil_fx: Array = battle.effects_root.get_children().slice(fx_oil)
	var oil_rings: Array = oil_fx.filter(func(n): return n is Ra2Fx and str(n.anim.get("image", n.anim.get("id", ""))).to_upper() == "RING1")
	var oil_blasts: Array = oil_fx.filter(func(n): return n.get_script() == DeathFx)
	check(oil_rings.is_empty() and not oil_blasts.is_empty(), mode + " oil derrick death plays retail explosions without slow RING1", [oil_rings.size(), oil_blasts.size()])
	check(near_plant._dead or near_plant.hp <= 0.0, mode + " oil derrick multi-tile OilExplosionWH wrecks adjacent power plant", [near_hp_before, near_plant.hp])

	# 10. Sparkcore hero (extended mode): never suicides, real audio plays on basic & breach blast
	if mode == MatchRules.EXTENDED:
		reset_field()
		var p9 := Vector2(1500, 1200)
		var foe9 = actor("MTNK", "enemy", p9 + Vector2(60, 0))
		foe9.hp = 10000.0; foe9.max_hp = 10000.0
		var hero = actor("TERROR", "ally", p9)
		Sparkcore.promote(MetaProgress, battle, hero)
		check(Sparkcore.active(hero), mode + " Sparkcore hero promoted")
		hero._fire_shot(foe9)
		check(not hero._dead, mode + " Sparkcore hero never suicides on basic attack")
		var sfx9: int = Ra2Sfx.a_plays
		var fx9: int = battle.effects_root.get_child_count()
		Sparkcore._explode_bomb(hero, {"kind": "breach", "point": foe9.position, "radius": 120.0, "damage": 200.0, "building_mult": 1.2})
		var spawned9: Array = battle.effects_root.get_children().slice(fx9)
		var nukes9: Array = spawned9.filter(func(n): return n.get_script() == DeathFx and str(n.art.get("sound", "")) == "ExplosionBarrel")
		check(Ra2Sfx.a_plays > sfx9 and nukes9.size() == 1, mode + " Sparkcore breach blast plays real MININUKE and ExplosionBarrel audio", [sfx9, Ra2Sfx.a_plays, nukes9.size()])

	screen.free(); Ra2Sfx.stop_all(); Music.stop()
	get_tree().paused = false
	await get_tree().process_frame
