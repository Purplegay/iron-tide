extends RefCounted
const Mounts = preload("res://scripts/units/cnc4_mounts.gd")

# EA WeaponSlotHardpoint / WeaponSlotTurret。主炮不消耗副炮弹匣。
# GDICrawlerCVehicle has two slots. GDICrawlerCStructure retains AntiAll.
static func support(unit,st: Dictionary,delta: float) -> void:
	if unit.weapon.is_empty() or not Cnc4Progression.crawler_weapon_unlocked(unit): return
	var active = unit.attack_target
	var ground = active if AlliedAbilities.alive(active) and not (active is Unit and active.is_air_target()) else null
	Mounts.track(unit,Mounts.BOTTOM,ground,delta)
	var air: Dictionary = st.get_or_add("support_air",{})
	if float(air.get("secondary_left",0.0)) > delta:
		air.secondary_left -= delta
		Mounts.advance(unit,Mounts.TOP,delta)
		return
	var gun: Dictionary = unit.weapon.duplicate()
	gun.ra2_ag = false
	gun.ra2_aa = true
	gun.barrels = 1
	gun.clip = int(gun.cnc4_clip.size)
	gun.reload = float(gun.cnc4_clip.clip_reload_time)
	tick_slot(unit,air,gun,delta)

static func tick(unit, st: Dictionary, delta: float) -> void:
	if unit is Unit and unit.unit_id == "C4GDI_KODIAK":
		var used := []
		var world = unit._battle_world()
		if world != null:
			for slot in Mounts.MAIN:
				var t = Mounts.choose(unit,world,unit.weapon,slot,used,unit.attack_target) if AlliedAbilities.alive(unit.attack_target) and not Cnc4GdiAbilities.weapons_locked(unit) else null
				Mounts.track(unit,slot,t,delta)
				if t != null: used.append(t)
	if unit.data.has("cnc4_machine_gun"):
		if not unit.weapon.get("crawler_aux",false): return
		tick_slot(unit,st.get_or_add("mg_slot",{}),unit.data.cnc4_machine_gun,delta)
	tick_slot(unit,st,unit.data.cnc4_secondary_weapon,delta)

static func tick_slot(unit, st: Dictionary, gun: Dictionary, delta: float) -> void:
	var mobile := unit is Unit
	var uid: String = unit.unit_id if mobile else unit.building_id
	var world = unit._battle_world() if mobile else unit.battle
	if world == null or world.projectiles_root == null: return
	if st.get("rocket_rtb",false):
		var home = Cnc4Progression.find_crawler(world,unit.side)
		if is_instance_valid(home) and unit.global_position.distance_to(home.global_position)>145.0:
			if not unit.has_move_order: unit.order_move(home.global_position)
			return
		delta *= Cnc4Progression.reload_speed_mult(unit)
	var left := float(st.get("secondary_left",0.0)) - delta
	st.secondary_left = maxf(0.0,left)
	if left > 0.0 and uid != "C4GDI_MCV_SUP" and not Mounts.AUX.has(uid) and not unit.data.has("cnc4_machine_gun"): return
	if left <= 0.0: st.erase("rocket_rtb")
	if mobile:
		if unit._stun_timer > 0.0 or unit.embarked_in != null or AlliedAbilities.frozen(unit): return
		if Cnc4GdiAbilities.weapons_locked(unit) or (unit.fire_stance == "none" and not unit.attack_ordered): return
	var used := []
	var slots: Array = [Mounts.TOP] if uid == "C4GDI_MCV_SUP" else Mounts.AUX.get(uid,[])
	if unit.data.has("cnc4_machine_gun"):
		slots = [Mounts.MG if gun.name == "GDICrawlerBMGWeapon" else Mounts.ROCKET]
	if left > 0.0:
		for slot in slots: Mounts.advance(unit,slot,delta)
		return
	var index := int(st.get("secondary_index",0))
	var barrels := int(gun.barrels)
	if uid == "C4GDI_MAMMOTH" and unit.special.get("cnc4_crate_upgrade",false): barrels += 1
	var targets := []
	for i in barrels:
		var slot: Array = slots[i] if i < slots.size() else []
		var target = Mounts.choose(unit,world,gun,slot,used,unit.attack_target)
		Mounts.track(unit,slot,target,delta)
		targets.append(target)
		if target != null: used.append(target)
	if used.is_empty():
		st.secondary_left = 0.1
		return
	var bonus: Dictionary = unit.bonuses.duplicate(true)
	bonus.economy_origin = CombatMath.Economy.game_of(unit)
	bonus.economy_unit = uid
	bonus.cnc4_attack = true
	bonus.cnc4_multiplier = Cnc4Progression.unit_damage_mult(unit)
	bonus.cnc4_equipment = unit.special.get("cnc4_crate_upgrade",false)
	for i in barrels:
		var target = targets[i]
		if target == null: continue
		world.reveal_attack(unit,target)
		var damage := CombatMath.with_offense(float(gun.damage),bonus) * Cnc4GdiAbilities.combat_chain_mult(gun,target) * float(bonus.cnc4_multiplier)
		var muzzle: Vector2 = unit._weapon_muzzle(i) if mobile else unit._weapon_muzzle()
		var shot := gun.duplicate()
		if uid == "C4GDI_MCV_SUP": shot.launch_port = index % 2
		var bone := ""
		if i < slots.size(): bone = Mounts.port(slots[i],index)
		elif uid == "C4GDI_HAMMERHEAD": bone = "GAQ_RCKTPD%02d" % (1+index%4)
		elif uid == "C4GDI_FIREHAWK": bone = "GM_LWING" if index%2 == 0 else "GM_RWING"
		if not bone.is_empty():
			shot.muzzle_bone = bone
			muzzle = Mounts.muzzle(unit,bone,muzzle)
		Cnc4GdiFx.fire_paired_weapon(unit,target,muzzle,shot)
		var p := Projectile.new()
		p.setup(muzzle,target,shot,damage,bonus.duplicate(),unit.side,unit,true)
		world.projectiles_root.add_child(p)
	Ra2Sfx.play_weapon(gun,unit.global_position)
	index += 1
	var reload_now := int(gun.clip)>0 and index >= int(gun.clip)
	st.secondary_index = 0 if reload_now else index
	if reload_now and uid == "C4GDI_FIREHAWK": st.rocket_rtb = true
	var interval := float(gun.reload if reload_now else gun.cooldown)
	if reload_now and uid != "C4GDI_FIREHAWK": interval /= Cnc4Progression.reload_speed_mult(unit)
	st.secondary_left = interval + clampf(left,-minf(delta,interval),0.0)
