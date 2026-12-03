extends RefCounted

const COMMANDS := {
	"Command_GDIVehicleGMinefield":"allied_cnc4_jugg_mines",
	"Command_GDIAircraftODampenROFDebuff":"allied_cnc4_dampen",
	"Command_GDIVechicleAJ_StaticField":"allied_cnc4_stasis_field",
	"Command_GDIVechicleAJ_Electrolysis":"allied_cnc4_electrolysis",
	"Command_ToggleLocomotor":"allied_cnc4_thunder_mode",
	"Command_GDIDefenseInfantrySprint":"allied_cnc4_sprint",
	"Command_GDIDefenseInfantryFireJumpJets":"allied_cnc4_jump",
	"Command_CommandoFireJumpJets":"allied_cnc4_jump",
	"Command_GDIInfantryW_TriggerJumpJets":"allied_cnc4_jump",
	"Command_GDIInfantryWFireJumpJets":"allied_cnc4_jump",
	"Command_GDIManualReload":"allied_cnc4_manual",
	"Command_GDICommandoASatchelCharge":"allied_cnc4_satchel",
	"Command_PlaceSatchelCharge":"allied_cnc4_satchel",
	"Command_ToggleMissileStormSpecialPower":"allied_cnc4_storm",
	"Command_GDIVehicleLDepthCharges":"allied_cnc4_depth_salvo",
	"Command_RefractionArmor":"allied_cnc4_refract_shield",
	"Command_LayMines":"allied_cnc4_lay_mines",
	"Command_GDIInfantryU_LayMines":"allied_cnc4_lay_mines",
	"Command_GDIInfantryU_BuildStructureA":"allied_cnc4_dozer_build",
	"Command_GDIInfantryTDeploy":"allied_cnc4_lancer_deploy",
	"Command_GDIVehicleAGToggleDeploy":"allied_cnc4_rhino_deploy",
	"Command_FireMines":"allied_cnc4_jugg_mines",
	"Command_GDIAircraftOPurgeBuffs":"allied_cnc4_purge_debuff",
	"Command_GDIAircraftQBezerkAbility":"allied_cnc4_overcharge",
	"Command_GDIVehicleAJStaticFieldAbility":"allied_cnc4_stasis_field",
	"Command_ToggleLocomotorMode":"allied_cnc4_thunder_mode",
	"Command_GDIAircraftDMassRepair":"allied_cnc4_mass_repair",
	"Command_GDIAircraftDWeaponDamageBuff":"allied_cnc4_arch_buff",
	"Command_GDIAircraftDWeaponDamageDebuff":"allied_cnc4_arch_debuff",
	"Command_ToggleAntiRocketMode":"allied_cnc4_paladin_pd",
	"Command_GDIAircraftH_ReturnToProducer":"allied_cnc4_firehawk_rtb",
	"Command_GDIAircraftFArmorUp":"allied_cnc4_armor_up",
}
const REQUIRED := {
	"allied_cnc4_jugg_mines":"Upgrade_GDIDefenseStickyBombs",
	"allied_cnc4_overcharge":"Upgrade_GDIAircraftQBerzerkerAbility",
	"allied_cnc4_dampen":"Upgrade_GDIAircraftODampen",
	"allied_cnc4_electrolysis":"Upgrade_GDIVehicleAJElectrolysis",
	"allied_cnc4_mass_repair":"Upgrade_GDIAircraftDMassRepair",
	"allied_cnc4_armor_up":"Upgrade_GDIAircraftFArmorUp",
	"allied_cnc4_satchel":"Upgrade_GDIOffenseC4Charge","allied_cnc4_storm":"Upgrade_GDIMissileStorm","allied_cnc4_depth_salvo":"Upgrade_GDIVehicleLDepthCharges","allied_cnc4_refract_shield":"Upgrade_RefractionArmor"}
const SPECS := {
	"allied_cnc4_dampen":{"name":"武器抑制力场","desc":"指定半径 200 的区域，使敌军射速减半 5 秒。","cooldown":60.0,"duration":5.0,"targeted":true,"range":300.0,"glyph":"attack"},
	"allied_cnc4_electrolysis":{"name":"电解投射器","desc":"对指定区域半径 100 内的敌人造成 100 点爆炸伤害。","cooldown":60.0,"duration":0.0,"targeted":true,"range":300.0,"glyph":"attack"},
	"allied_cnc4_manual":{"name":"手动装填","desc":"停止射击并用 1 秒重新装满弹匣。","cooldown":1.0,"duration":1.0,"targeted":false,"glyph":"deploy"},
	"allied_cnc4_satchel":{"name":"投掷炸药包","desc":"向敌方重型单位或建筑投掷炸药包，附着后 4 秒爆炸。","cooldown":10.0,"duration":0.7,"range":150.0,"targeted":true,"glyph":"attack"},
	"allied_cnc4_storm":{"name":"导弹风暴","desc":"切换标准导弹与范围减速弹，切换间隔 4 秒。","cooldown":4.0,"duration":0.0,"targeted":false,"glyph":"deploy"},
	"allied_cnc4_depth_salvo":{"name":"深水炸弹","desc":"向车体四周分五轮发射十枚炸弹，每枚对半径 50 内的地面敌人造成 300 爆破伤害。","cooldown":60.0,"duration":1.8,"targeted":false,"glyph":"attack"}
}

static func legacy() -> bool:
	return bool(BattleRequest.skirmish_config.get("cnc4_legacy_commands",false))

static func slots(uid: String) -> Array:
	var result := []
	for cmd in Cnc4Progression.Commander.rules().units.get(uid,{}).get("commands",[]):
		if COMMANDS.has(cmd): result.append(COMMANDS[cmd])
	return result

static func available(unit, id: String) -> bool:
	if legacy(): return true
	return not REQUIRED.has(id) or Cnc4Progression.Commander.has_upgrade(unit._battle_world(),unit.side,REQUIRED[id])

static func protect(actor,damage: float,world) -> float:
	if world == null or not world.allied_state.has(Cnc4Progression.STATE_KEY): return damage
	var upgrades: Dictionary = world.allied_state[Cnc4Progression.STATE_KEY].get("commander",{}).get(actor.side,{}).get("upgrades",{})
	if not upgrades.has("Upgrade_GDI_Defense_CrawlerTech2") and not upgrades.has("Upgrade_GDI_Defense_CrawlerTech3"): return damage
	var crawler = Cnc4Progression.find_crawler(world,actor.side)
	if crawler == actor or not is_instance_valid(crawler) or crawler.global_position.distance_squared_to(actor.global_position)>62500.0: return damage
	if crawler is Building and crawler.building_id == "C4GDI_CRAWLER_DEF" and upgrades.has("Upgrade_GDI_Defense_CrawlerTech2"):
		return Cnc4GdiAbilities.absorb_shield(crawler,damage)
	if crawler is Unit and crawler.unit_id == "C4GDI_MCV_DEF" and upgrades.has("Upgrade_GDI_Defense_CrawlerTech3"):
		return Cnc4GdiAbilities.absorb_shield(crawler,damage)
	return damage

static func reflect(u,source,kind: String,damage: float,roll := -1.0) -> bool:
	if kind.to_lower() not in ["gun","bullet","laser","cannon"] or not is_instance_valid(source): return false
	var attacker = source.shooter() if source.has_method("shooter") else source
	if not AlliedAbilities.alive(attacker) or not attacker.has_method("receive_hit") or BattleRequest.friendly(attacker.side,u.side): return false
	if not Cnc4Progression.Commander.has_upgrade(u._battle_world(),u.side,"Upgrade_GDIDefenseDozerBlades"): return false
	if absf(angle_difference(u.hull_angle,u.global_position.angle_to_point(attacker.global_position))) > PI/4.0: return false
	if (randf() if roll < 0.0 else roll) >= 0.5: return false
	attacker.receive_hit(damage,kind,{"cnc4_attack":true},u,"CNC4Reflect")
	Cnc4GdiFx.spawn_taunt_shield_burst(u.global_position,55.0)
	return true

static func gravity(shooter,target) -> void:
	if not Cnc4Progression.Commander.has_upgrade(shooter._battle_world(),shooter.side,"Upgrade_GDIVehicleAKGravityLaser"): return
	for other in shooter._battle_world().units:
		if not AlliedAbilities.alive(other) or other.embarked_in != null or BattleRequest.friendly(shooter.side,other.side): continue
		if other == target:
			other.add_buff("cnc4_lock",3.0*BattleClock.NORMAL_SCALE,1.0,"重力锁定")
			other.add_buff("cnc4_gravity",3.0*BattleClock.NORMAL_SCALE,1.0,"闪避压制")
		elif other.global_position.distance_squared_to(target.global_position) <= 6400.0:
			other.add_buff("electric_slow",6.0*BattleClock.NORMAL_SCALE,0.5,"重力减速")
			other.add_buff("cnc4_gravity_aoe",6.0*BattleClock.NORMAL_SCALE,0.5,"闪避降低")
	Cnc4GdiFx.spawn_gravity_burst(target.global_position,80.0)

static func target_ok(u, target) -> bool:
	if not AlliedAbilities.alive(target) or BattleRequest.friendly(u.side,target.side): return false
	return target is Building or (target is Unit and not target.is_air_target() and (target.armor == "heavy" or target.data.get("cnc4_armor","") == "heavy"))

static func cast(u, id: String, point: Vector2) -> bool:
	var world = u._battle_world()
	if world == null or not available(u,id): return false
	var st := Cnc4GdiAbilities._state(u)
	match id:
		"allied_cnc4_dampen", "allied_cnc4_electrolysis":
			if not point.is_finite() or u.global_position.distance_to(point) > 300.0: return false
			var dampen := id == "allied_cnc4_dampen"
			var radius := 200.0 if dampen else 100.0
			var targets: Array = world.units if dampen else world.units + world.buildings
			for target in targets:
				if not AlliedAbilities.alive(target) or BattleRequest.friendly(u.side,target.side): continue
				if target is Unit and target.embarked_in != null: continue
				if target.global_position.distance_to(point) > radius: continue
				if dampen:
					target.add_buff("cnc4_dampen",5.0 * BattleClock.NORMAL_SCALE,0.5,"武器抑制")
				else:
					target.receive_hit(100.0,"blast",{"cnc4_attack":true},u,"CNC4Electrolysis")
			if dampen:
				Cnc4GdiFx.spawn_emp_burst(point, radius)
			else:
				# EA GDIVehicleAJ.xml ModuleTag_LaserDrawElectrolysis: FXGDILaser x FXEnergyBeam (width=20)
				var emuzzle: Vector2 = u._weapon_muzzle(0) if u.has_method("_weapon_muzzle") else u.global_position
				Cnc4GdiFx.spawn_laser(emuzzle, point, Color(0.45, 0.90, 1.0, 1.0), 18.0, 0.42, "FXGDILaser", "FXEnergyBeam", u, "GVJ_PITCH02", 0)
				Cnc4GdiFx.spawn_emp_burst(point, radius)
		"allied_cnc4_manual":
			if Cnc4GdiAbilities.clip_ammo(u) >= Cnc4GdiAbilities.clip_max(u): return false
			st["manual_remaining"] = 1.0
			Cnc4GdiFx.spawn_ability_cast_burst(u.global_position, Color(0.42, 0.90, 1.0, 0.90), 34.0)
		"allied_cnc4_satchel":
			var target = null
			var best := INF
			for candidate in world.buildings + world.units:
				if not target_ok(u,candidate): continue
				var distance: float = candidate.global_position.distance_to(point)
				if distance <= candidate.radius+12.0 and distance < best:
					target = candidate
					best = distance
			if target == null or u.global_position.distance_to(target.global_position) > 150.0 + target.radius: return false
			var flight: float = u.global_position.distance_to(target.global_position)/200.0
			u.hull_angle = u.global_position.angle_to_point(target.global_position)
			u._cd_timer = maxf(u._cd_timer,5.0)
			Cnc4GdiFx.spawn_arc_ordnance(u.global_position, target.global_position, 0.7 + flight, "satchel", target, 4.0)
			Cnc4Progression._root(world).get_or_add("charges",[]).append({"side":u.side,"owner":u,"target":target,"pos":target.global_position,"left":0.7+flight+4.0,"radius":10.0,"damage":200.0,"satchel":true})
		"allied_cnc4_storm":
			var on := not bool(st.get("storm",false))
			st["storm"] = on
			u.weapon = u.weapon.duplicate()
			u.weapon["cnc4_storm"] = on
			u.weapon["damage"] = 25.0
			u.weapon["aoe"] = 20.0 if on else 10.0
			u.weapon["projectile_speed"] = 400.0 if on else float(GameData.get_unit(u.unit_id).weapon.projectile_speed)
			Cnc4GdiFx.spawn_ability_cast_burst(u.global_position, Color(0.48, 0.88, 1.0, 0.92) if on else Color(1.0, 0.76, 0.36, 0.90), 38.0)
		"allied_cnc4_depth_salvo":
			var charges: Array = Cnc4Progression._root(world).get_or_add("charges",[])
			Cnc4GdiFx.spawn_ability_cast_burst(u.global_position, Color(0.38, 0.84, 1.0, 0.95), 62.0)
			for row in Cnc4Progression.Commander.rules().units[u.unit_id].depth_offsets:
				var offset := Vector2(row.x,row.y).rotated(u.hull_angle)
				var dst: Vector2 = u.global_position+offset
				var total_t: float = row.delay+offset.length()/100.0+0.5
				Cnc4GdiFx.spawn_arc_ordnance(u.global_position, dst, total_t, "depth_charge")
				charges.append({"side":u.side,"owner":u,"pos":dst,"left":total_t,"radius":50.0,"damage":300.0})
		_: return false
	st["cd_"+id] = SPECS[id].cooldown
	return true

static func tick_charges(world, root: Dictionary, delta: float) -> void:
	var jobs: Array = root.get("charges",[])
	for i in range(jobs.size()-1,-1,-1):
		var job: Dictionary = jobs[i]
		job.left = float(job.left)-delta
		if AlliedAbilities.alive(job.get("target")): job.pos = job.target.global_position
		var owner = job.get("owner") if is_instance_valid(job.get("owner")) else null
		var charge_bonus := {"cnc4_attack": true, "economy_origin": 2, "economy_unit": owner.unit_id if owner is Unit else ""}
		if job.has("pulses"):
			while job.pulses > 0 and job.left <= 0.1 + (job.pulses-1)*0.5 + 0.00001:
				job.pulses -= 1
				if AlliedAbilities.alive(job.get("target")):
					var pulse_mult := Cnc4GdiAbilities.combat_chain_mult({"cnc4_category":"BLAST"},job.target)
					job.target.receive_hit(5.0*pulse_mult,"blast",charge_bonus,owner,"CNC4Charge")
		if job.left > 0: continue
		jobs.remove_at(i)
		for target in world.units + world.buildings:
			if not AlliedAbilities.alive(target) or BattleRequest.friendly(job.side,target.side): continue
			if target is Unit and (target.embarked_in != null or target.is_air_target()): continue
			if job.get("satchel",false) and target is Unit and target.armor != "heavy" and target.data.get("cnc4_armor","") != "heavy": continue
			if target.global_position.distance_to(job.pos) <= float(target.radius)+float(job.radius):
				var blast_mult := Cnc4GdiAbilities.combat_chain_mult({"cnc4_category":"BLAST"},target)
				target.receive_hit(job.damage*blast_mult,"blast",charge_bonus,owner,"CNC4Charge")
		Cnc4GdiFx.impact_at("sonic_heavy" if not job.get("satchel",false) else "commando_rocket",job.pos,float(job.radius))

