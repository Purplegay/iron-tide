extends RefCounted
## YR Explodes/DeathWeapon gates; bounded, non-recursive area damage dispatch.
const Rules = preload("res://scripts/core/yr_death_rules.gd")
const Fx = preload("res://scripts/core/yr_death_fx.gd")
const KEY := "yr_death_blasts"

static func destroyed(actor) -> void:
	var id: String = actor.building_id if actor is Building else actor.unit_id
	var row := Rules.type_data(id)
	if row.is_empty() or actor.special.get("yr_death_resolved", false): return
	actor.special.yr_death_resolved = true
	var world = actor.battle if actor is Building else actor._battle_world()
	if world == null: return
	var explodes := Rules.flag(row, "explodes")
	var fv_terror := actor is Unit and id == "FV" and bool(actor.special.get("fv_terror_bomb", false))
	if actor is Unit:
		var abilities: Array = Rules.names(row, "veteranabilities") if actor.veteran_level > 0 else []
		if actor.veteran_level > 1: abilities.append_array(Rules.names(row, "eliteabilities"))
		explodes = explodes or abilities.has("EXPLODES")
	explodes = explodes or bool(actor.special.get("yr_causes_death_weapon", false)) or fv_terror
	if explodes:
		var weapon_id := ""
		var weapon: Dictionary = {}
		var amount := 0.0
		if fv_terror:
			weapon_id = "CRTERRORBOMB"
			var cap_w := GameData.ra2_weapon("YR_CAP_CRTerrorBomb")
			amount = float(cap_w.get("damage", 250.0))
			weapon = {"damage": amount, "warhead": "TerrorBombWH", "report": str(cap_w.get("report", "")), "anim": ""}
		else:
			weapon_id = str(row.get("deathweapon", row.get("primary", ""))).to_upper()
			var fallback := weapon_id.is_empty()
			if fallback: weapon_id = str(Rules.data().combat.get("deathweapon", "DefaultDeathWeapon")).to_upper()
			weapon = Rules.data().weapons.get(weapon_id, {})
			amount = float(row.get("strength", 0)) * 0.5 if fallback else float(weapon.get("damage", 0)) * float(row.get("deathweapondamagemodifier", 1))
		if not weapon.is_empty():
			if actor is Unit and AlliedAbilities.infantry(actor):
				actor.special.yr_self_vaporized = true
			var look:=Effects.Looks.current(actor) if id in ["TERROR","DTRUCK"] else ""
			# Retail YR DeathWeapon detonation never plays weapon muzzle Anim (Projectile.ts:289):
			# skips TerrorBomb/CRTerrorBomb/OilExplosion/BarrelExplosion RING1 and Apoc 120MMX APMUZZLE.
			queue_blast(world, actor.global_position, actor.side, amount, str(weapon.get("warhead", "")), str(weapon.get("report", "")), true, look, "")
	if id in ["DTRUCK", "NANRCT"] and explodes:
		var weapon: Dictionary = Rules.data().weapons["DEMOBOMB" if id == "DTRUCK" else "NUKEPAYLOAD"]
		preload("res://scripts/units/soviet_specials.gd").add_radiation(world, actor.position, Ra2Damage.cells(weapon.warhead), 100.0 if id == "DTRUCK" else 500.0, actor.side)
	if actor is Unit:
		preload("res://scripts/units/vehicle_crew.gd").eject(actor)
	preload("res://scripts/core/yr_vehicle_debris.gd").spawn(actor)

static func queue_blast(world, point: Vector2, side: String, damage: float, warhead: String, sound := "", show_impact := true, look := "", weapon_anim := "") -> void:
	if damage <= 0.0 or not Ra2Damage.has(warhead): return
	if not world.allied_state.has(KEY): world.allied_state[KEY] = []
	var blast := {"point": point, "side": side, "damage": damage, "warhead": warhead, "sound": sound, "show_impact": show_impact}
	if not weapon_anim.is_empty(): blast["weapon_anim"] = weapon_anim
	if not look.is_empty(): blast["look"] = look
	world.allied_state[KEY].append(blast)
	# Lethal damage can enqueue another death; no recursive chain and no lost tail.
	if not world.has_meta(KEY): drain(world)

static func drain(world) -> void:
	if world.has_meta(KEY): return
	world.set_meta(KEY, true)
	var queue: Array = world.allied_state.get(KEY, [])
	var budget := 64
	while not queue.is_empty() and budget > 0:
		var blast: Dictionary = queue.pop_front()
		budget -= 1
		apply_blast(world, blast)
	world.remove_meta(KEY)

static func apply_blast(world, blast: Dictionary) -> void:
	var point: Vector2 = blast.point
	var warhead := str(blast.warhead)
	var blast_dmg: float = float(blast.damage)
	preload("res://scripts/world/bridge_damage.gd").blast(world,point,blast_dmg,warhead)
	# A dead origin cannot safely be a retaliation target or gain veterancy.
	# House ownership stays in the record; friendly fire follows the warhead.
	var spread_cells := Ra2Damage.cells(warhead)
	if spread_cells > 0.0:
		var spread_px := spread_cells * Ra2Damage.PX_PER_CELL
		var blast_side: String = blast.side
		var block_friendly := GameData.warhead_blocks_friendly_damage(warhead)
		var blast_slot := BattleRequest.slot_for_side(blast_side) if block_friendly else -1
		var team_arr := BattleRequest._team_by_slot
		var use_slot_team := block_friendly and blast_slot >= 0 and blast_slot < team_arr.size() and BattleRequest._team_by_slot_count == BattleRequest.house_teams.size() and not BattleRequest.house_teams.is_empty()
		var blast_team := team_arr[blast_slot] if use_slot_team else -999
		var nb = world.neighborhood if world is Battle else null
		if nb != null and nb.membership.size() > 0:
			var nearby: Array = nb.nearby(point, spread_px + float(nb.max_footprint) + 1.0)
			var u_list: Array = []
			var b_list: Array = []
			for target in nearby:
				if not is_instance_valid(target) or target.is_queued_for_deletion(): continue
				if target is Unit:
					var u: Unit = target
					if u._dead or u.hp <= 0.0 or u.embarked_in != null or u.is_air_target(): continue
					if block_friendly:
						if use_slot_team and u._side_slot >= 0 and u._side_slot < team_arr.size():
							if team_arr[u._side_slot] == blast_team: continue
						elif BattleRequest.friendly(u.side, blast_side): continue
					var d := u.global_position.distance_to(point)
					if d > spread_px: continue
					u_list.append([u, d])
				elif target is Building:
					var b: Building = target
					if b._dead or b.hp <= 0.0: continue
					if block_friendly:
						if use_slot_team and b._side_slot >= 0 and b._side_slot < team_arr.size():
							if team_arr[b._side_slot] == blast_team: continue
						elif BattleRequest.friendly(b.side, blast_side): continue
					var d := b.global_position.distance_to(point)
					d = maxf(0.0, d - b.footprint_clearance(b.global_position.direction_to(point)))
					if d > spread_px: continue
					b_list.append([b, d])
			if u_list.size() > 1:
				u_list.sort_custom(func(a, b): return (b[0] as Node).is_greater_than(a[0] as Node))
			if b_list.size() > 1:
				b_list.sort_custom(func(a, b): return (b[0] as Node).is_greater_than(a[0] as Node))
			for pair in u_list:
				var u_hit: Unit = pair[0]
				if not is_instance_valid(u_hit) or u_hit.is_queued_for_deletion() or u_hit._dead or u_hit.hp <= 0.0: continue
				var amount := Ra2Damage.target_damage(blast_dmg, warhead, u_hit, pair[1])
				if amount > 0.0: u_hit.receive_hit(amount, "explosive", {}, null, warhead)
			for pair in b_list:
				var b_hit: Building = pair[0]
				if not is_instance_valid(b_hit) or b_hit.is_queued_for_deletion() or b_hit._dead or b_hit.hp <= 0.0: continue
				_damage_building(b_hit, point, blast_dmg, warhead, spread_px, pair[1])
		else:
			for target in world.units.duplicate() + world.buildings.duplicate():
				if not is_instance_valid(target) or target.is_queued_for_deletion() or target._dead or target.hp <= 0.0: continue
				if target is Unit and (is_instance_valid(target.embarked_in) or target.is_air_target()): continue
				if block_friendly and BattleRequest.friendly(target.side, blast_side): continue
				var distance: float = target.global_position.distance_to(point)
				if target is Building:
					distance = maxf(0.0, distance - target.footprint_clearance(target.global_position.direction_to(point)))
				if distance > spread_px: continue
				if target is Building:
					_damage_building(target, point, blast_dmg, warhead, spread_px, distance)
				else:
					var amount := Ra2Damage.target_damage(blast_dmg, warhead, target, distance)
					if amount > 0.0: target.receive_hit(amount, "explosive", {}, null, warhead)
	if blast.get("show_impact", true) and world.position_visible_to("ally", point):
		var animation := Ra2Damage.pick_impact_anim(warhead, float(blast.damage))
		var custom_look := str(blast.get("look", ""))
		if custom_look == "love_peace":
			Effects.Looks.impact(world.effects_root, point, "love_peace")
			if not str(blast.sound).is_empty():
				Ra2Sfx.play(str(blast.sound), point)
			elif not animation.is_empty():
				var anim_sound := str(Rules.data().animations.get(animation.to_upper(), {}).get("sound", ""))
				if not anim_sound.is_empty(): Ra2Sfx.play(anim_sound, point)
		else:
			if blast.has("weapon_anim"):
				var wfx = Ra2Fx.play(world.effects_root, point, blast.weapon_anim)
				if wfx != null and str(blast.weapon_anim).to_upper() == "RING1":
					wfx.z_index = DepthLayers.FX - 1
			if not animation.is_empty() and Fx.play(world, point, animation) == null:
				# Weapon effects such as CRIVEXP carry their Report in the combat FX atlas.
				Ra2Fx.play(world.effects_root, point, animation, 1.0, Ra2Damage.is_bright(warhead))
			if (Ra2Damage.is_bright(warhead) or warhead.to_lower() == "oilexplosionwh") and blast_dmg >= 50.0:
				Effects.spawn_flash(point, 16.0 + minf(blast_dmg, 400.0) * 0.05)
			if not str(blast.sound).is_empty(): Ra2Sfx.play(str(blast.sound), point)

static func _damage_building(b_hit: Building, point: Vector2, blast_dmg: float, warhead: String, spread_px: float, edge_dist: float) -> void:
	# Retail RA2/YR Warhead.detonate damages each building foundation tile inside CellSpread.
	var wh_norm := warhead.trim_prefix("YR_SOV_").trim_prefix("YR_CAP_").to_lower()
	if wh_norm in ["terrorbombwh", "oilexplosionwh"] and str(b_hit.data.get("foundation", "")).contains("x"):
		var bounds: Rect2 = b_hit.footprint_rect()
		var tiles: Vector2 = (b_hit.foundation_half() * 2.0 / float(Building.BUILD_GRID)).round()
		var cols := clampi(int(tiles.x), 1, 6)
		var rows := clampi(int(tiles.y), 1, 6)
		if cols * rows > 1:
			var tile_hits := 0
			for cy in rows:
				for cx in cols:
					if b_hit._dead or b_hit.hp <= 0.0: return
					var cell_pt: Vector2 = b_hit.global_position + bounds.position + bounds.size * (Vector2(float(cx) + 0.5, float(cy) + 0.5) / Vector2(float(cols), float(rows)))
					var d_cell := cell_pt.distance_to(point)
					if d_cell > spread_px: continue
					tile_hits += 1
					var cell_dmg := Ra2Damage.target_damage(blast_dmg, warhead, b_hit, d_cell)
					if cell_dmg > 0.0: b_hit.receive_hit(cell_dmg, "explosive", {}, null, warhead)
			if tile_hits > 0: return
	var amount := Ra2Damage.target_damage(blast_dmg, warhead, b_hit, edge_dist)
	if amount > 0.0: b_hit.receive_hit(amount, "explosive", {}, null, warhead)

static func tick(world) -> void:
	if world.paused or world.ended or world.get_tree().paused: return
	drain(world)
