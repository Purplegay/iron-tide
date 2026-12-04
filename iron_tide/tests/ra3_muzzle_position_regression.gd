extends Node

const ExpansionModel = preload("res://scripts/units/ra3_expansion_model.gd")
const GunshipImpact = preload("res://scripts/units/ra3_gunship_impact.gd")
const TankFx = preload("res://scripts/units/ra3_tank_fx.gd")
const TankMuzzle = preload("res://scripts/units/ra3_tank_muzzle.gd")

var checks := 0
var failed := 0

func _check(ok: bool, label: String, detail = null) -> void:
	checks += 1
	if not ok:
		failed += 1
		if detail != null:
			print("FAIL ", label, " -> ", detail)
		else:
			print("FAIL ", label)

func _ready() -> void:
	call_deferred("_run")

func _skin_bone_map(folder: String) -> Dictionary:
	var skin: Dictionary = AssetIO.load_json(folder + "skin.json", {})
	var out := {}
	for b: Dictionary in skin.get("bones", []):
		out[str(b.name).to_upper()] = b
	return out

func _make_unit(id: String, alt := false, w_override := {}) -> Unit:
	var u := Unit.new()
	u.unit_id = id
	u.data = GameData.get_unit(id).duplicate(true)
	u.weapon = w_override if not w_override.is_empty() else u.data.get("weapon", {}).duplicate(true)
	if alt:
		u.special["t1_mode"] = true
	return u

func _make_building(id: String) -> Building:
	var b := Building.new()
	b.building_id = id
	b.data = GameData.get_building(id).duplicate(true)
	b.weapon = b.data.get("weapon", {}).duplicate(true)
	return b

func _run() -> void:
	# 1. Verify every RA3 Soviet T1/Tech unit & defense muzzle bone against real skin.json(.bin)
	var cases := [
		["R3S_CONS", false, {}, "FXMUZZLE"],
		["R3S_CONS", true, {"t1_alt": "R3S_CONS"}, "RIGHTHAND"],
		["R3S_FLAK", false, {}, "B_WEAPONA_FX"],
		["R3S_FLAK", true, {"t1_alt": "R3S_FLAK"}, "B_WEAPONA_FX"],
		["R3S_ENG", false, {}, "B_WEAPONA_FX"],
		["R3S_DRONE", false, {}, "ARM01"],
		["R3S_DRONE", true, {}, "ARM03"],
		["R3S_SICKLE", false, {}, "B_FX01"],
		["R3S_FROG", false, {}, "FX_WEAPON_01"],
		["R3S_RAY", false, {}, "FX_WEAPON_01"],
		["R3S_TROOP", false, {}, "FXBONE_01"],
		["R3S_NAT", false, {}, "B_WEAPONA_FX"],
		["R3S_HAMMER", false, {}, "FX_WEAPON_01"],
		["R3S_HAMMER", true, {}, "FX_BEAM"],
		["R3S_V4", false, {}, "FX_WEAPON_01"],
		["R3S_AKULA", false, {}, "TURRETFX_01"],
		["R3S_DREAD", false, {}, "FX_WEAPON_01"],
		["R3S_TWIN", false, {"name": "twin_gun", "attack_type": "bullet"}, "FX_WEAPON_01"],
		["R3S_TWIN", false, {"name": "twin_rockets", "attack_type": "explosive"}, "FX_WEAPON_ROCKETS_01"],
		["R3S_MIG", false, {}, "FX_WEAPON_01"],
		["R3S_KIROV", false, {}, "FX_WEAPON"],
		["R3S_DESOL", false, {}, "FX_SQUIRT_01"],
		["R3S_DESOL", true, {}, "FX_GUNBLAST"],
		["R3S_GRIND", false, {}, "FX_WEAPON_01"],
		["R3S_BIKE", false, {}, "FX_WEAPON_01"],
		["R3S_BIKE", true, {}, "FX_WEAPON_02"],
	]
	for row: Array in cases:
		var uid: String = row[0]
		var alt: bool = row[1]
		var wov: Dictionary = row[2]
		var expect: String = row[3]
		var u := _make_unit(uid, alt, wov)
		var before_cursor := int(u.special.get("r3s_barrel", 0))
		var peek := Ra3SovietWeaponFx.muzzle_bone_for(u, u.weapon, -1).to_upper()
		var after_cursor := int(u.special.get("r3s_barrel", 0))
		_check(peek == expect, "%s(alt=%s) muzzle_bone_for" % [uid, str(alt)], [peek, expect])
		_check(before_cursor == after_cursor, "%s(alt=%s) muzzle_bone_for side-effect free" % [uid, str(alt)])
		var mdl := ExpansionModel.new()
		mdl.actor = u
		var stage_b := mdl.stage_muzzle_bone(-1)
		_check(stage_b == expect, "%s(alt=%s) stage_muzzle_bone" % [uid, str(alt)], [stage_b, expect])
		var prof := Ra3SovietWeaponFx.profile_for(u, u.weapon, 0)
		_check(str(prof.get("muzzle_bone", "")).to_upper() == expect, "%s(alt=%s) profile_for bone" % [uid, str(alt)], prof.get("muzzle_bone", ""))
		var folder := str(u.data.get("cnc4_model", "res://assets/ra3/t1_soviet/" + uid + "/"))
		var bones := _skin_bone_map(folder)
		_check(bones.has(expect), "%s bone %s exists in skin" % [uid, expect])
		mdl.free()
		u.free()

	# 2. Verify RA3 Soviet defenses (R3S_SENTRY, R3S_AA, R3S_COIL)
	for brow in [["R3S_SENTRY", "FXMUZZLEFLASH_01"], ["R3S_AA", "FX_WEAPON_01"], ["R3S_COIL", "BONE_CONTACT_POINT_04"]]:
		var bid: String = brow[0]
		var expect_b: String = brow[1]
		var b := _make_building(bid)
		var peek_b := Ra3SovietWeaponFx.muzzle_bone_for(b, b.weapon, 0).to_upper()
		var prof_b := Ra3SovietWeaponFx.profile_for(b, b.weapon, 0)
		_check(peek_b == expect_b, "%s muzzle_bone_for" % bid, [peek_b, expect_b])
		_check(str(prof_b.get("muzzle_bone", "")).to_upper() == expect_b, "%s profile_for bone" % bid, prof_b.get("muzzle_bone", ""))
		var bmap := _skin_bone_map(str(b.data.get("cnc4_model", "res://assets/ra3/t1_soviet/" + bid + "/")))
		_check(bmap.has(expect_b), "%s bone %s exists in skin" % [bid, expect_b])
		if bid == "R3S_COIL":
			var pos_top: Array = bmap[expect_b].position
			_check(float(pos_top[1]) > 50.0, "R3S_COIL muzzle bone at top orb (y > 50)", pos_top)
		b.free()

	# 3. Verify R3S_CONS FXMUZZLE in ATKA matches AK47 tip and FX_MuzzleSoviet metadata
	var cons_skin: Dictionary = AssetIO.load_json("res://assets/ra3/t1_soviet/R3S_CONS/skin.json", {})
	var cons_anims: Dictionary = AssetIO.load_json("res://assets/ra3/t1_soviet/R3S_CONS/animations.json", {})
	var fxm_idx := -1
	for i in cons_skin.bones.size():
		if str(cons_skin.bones[i].name).to_upper() == "FXMUZZLE":
			fxm_idx = i
			break
	_check(fxm_idx >= 0, "R3S_CONS skin has FXMUZZLE bone")
	if fxm_idx >= 0:
		var rest_p: Array = cons_skin.bones[fxm_idx].position
		var dx := 0.0; var dy := 0.0; var dz := 0.0
		var atka: Dictionary = cons_anims.get("ATKA", {})
		for ch: Dictionary in atka.get("channels", []):
			if int(ch.bone) != fxm_idx: continue
			match str(ch.type):
				"XTranslation": dx = float(ch.frames[0])
				"YTranslation": dy = float(ch.frames[0])
				"ZTranslation": dz = float(ch.frames[0])
		var atka_pos := Vector3(float(rest_p[0]) + dx, float(rest_p[1]) + dz, float(rest_p[2]) - dy)
		_check(atka_pos.x > 14.0 and atka_pos.y > 8.0 and absf(atka_pos.z) < 3.0, "R3S_CONS ATKA FXMUZZLE sits at aimed AK47 barrel tip", atka_pos)

	var bank := Ra3SovietWeaponFx.bank()
	var muzz_nuggets: Array = GunshipImpact.child(bank.effects.FX_MuzzleSoviet, "NuggetList").get("children", [])
	var orient_drawables := 0
	for n: Dictionary in muzz_nuggets:
		if str(n.tag) == "ParticleSystem" and str(n.attrs.get("OrientToObject", "")) == "true":
			var ps: Dictionary = bank.particles.get(str(n.attrs.get("Particle", "")), {})
			if str(ps.get("attrs", {}).get("Type", "")) == "DRAWABLE":
				orient_drawables += 1
	_check(orient_drawables == 2, "FX_MuzzleSoviet has 2 OrientToObject DRAWABLE flashes", orient_drawables)
	var shell_grav := float(GunshipImpact.child(bank.particles.BulletShells, "Physics/Default").get("attrs", {}).get("Gravity", 0.0))
	_check(shell_grav < 0.0, "BulletShells SAGE gravity is negative (downward)", shell_grav)

	# 4. Verify NativeImpact & TankMuzzle & TankFx anchor/heading fields and pitch-aware extent
	var ni := GunshipImpact.new()
	_check("heading" in ni and "anchor_pos_3d" in ni and "has_anchor_3d" in ni and "anchor_pending_sync" in ni and "anchor_actor_id" in ni and "anchor_bone" in ni,
		"NativeImpact exposes heading & 3D stage anchor fields")
	var box := AABB(Vector3(-1, -5, -5), Vector3(16, 10, 10))
	var ext30 := GunshipImpact.projected_extent(Transform3D.IDENTITY, box, -PI / 6.0)
	var ext45 := GunshipImpact.projected_extent(Transform3D.IDENTITY, box, -PI / 4.0)
	_check(ext30 > 10.0 and ext45 > 10.0, "NativeImpact projected_extent works across camera pitches", [ext30, ext45])
	ni.free()
	var tm := TankMuzzle.new()
	_check("anchor_pending_sync" in tm, "TankMuzzle exposes anchor_pending_sync")
	tm.free()
	var tfx := TankFx.new()
	_check("anchor_pending_sync" in tfx, "TankFx exposes anchor_pending_sync")
	tfx.free()

	# 5. Verify Cnc4BuildingModel local_world split (RA2 2D vs RA3 3D)
	var bm := Cnc4BuildingModel.new()
	var b_actor := _make_building("R3S_COIL")
	b_actor.global_position = Vector2(500.0, 500.0)
	bm.actor = b_actor
	bm.hull = Node3D.new()
	bm.hull.scale = Vector3.ONE
	bm.draw_rect = Rect2(-128.0, -128.0, 256.0, 256.0)
	bm._world_angle = 0.0
	var p_low := Vector3(10.0, 0.0, 0.0)
	var p_high := Vector3(10.0, 60.0, 0.0)
	var ra3_low := bm._local_world_ra3_map(p_low)
	var ra3_high := bm._local_world_ra3_map(p_high)
	var ra2_low := bm._local_world_ra2_map(p_low)
	var ra2_high := bm._local_world_ra2_map(p_high)
	_check(ra3_low.distance_to(Vector2(515.0, 500.0)) < 0.01, "Building RA3 3D local_world projects XZ horizontally", ra3_low)
	_check(ra3_low.distance_to(ra3_high) < 0.001, "Building RA3 3D local_world does not bake 3D Y height into 2D XZ", [ra3_low, ra3_high])
	_check(ra2_low.distance_to(ra2_high) > 50.0, "Building RA2 2D local_world retains isometric height projection", ra2_low.distance_to(ra2_high))
	bm.hull.free()
	bm.free()
	b_actor.free()

	# 6. Verify garrisoned & open-topped R3S_CONS bypasses hidden _ra3_model
	var cons_u := _make_unit("R3S_CONS")
	cons_u.global_position = Vector2(1000.0, 1000.0)
	var carrier := _make_unit("BFRT")
	carrier.global_position = Vector2(1200.0, 1100.0)
	carrier.hull_angle = 0.0
	carrier.hp = 600.0
	carrier._is_open_topped = true
	carrier.logistics.passengers.append(cons_u)
	cons_u.embarked_in = carrier
	var stub_mdl := ExpansionModel.new()
	stub_mdl.actor = cons_u
	cons_u._ra3_model = stub_mdl
	var ot_muzzle := cons_u._weapon_muzzle()
	var ot_expected := OpenTopped.muzzle(cons_u)
	_check(ot_muzzle.distance_to(ot_expected) < 0.01, "Open-topped embarked R3S_CONS uses carrier port, not hidden model", [ot_muzzle, ot_expected])
	cons_u._ra3_model = null
	stub_mdl.free()
	cons_u.free()
	carrier.free()

	# 7. Verify all C4GDI_ BONES entries exist in their loaded skin.json(.bin)
	for cid in Cnc4GdiFx.BONES.keys():
		var cfolder := "res://assets/cnc4/gdi/" + str(cid) + "/"
		var cbones := _skin_bone_map(cfolder)
		for bname in Cnc4GdiFx.BONES[cid]:
			_check(cbones.has(str(bname).to_upper()), "C4GDI %s bone %s exists in skin" % [str(cid), str(bname)])

	print("RA3_MUZZLE_REGRESSION checks=%d failed=%d" % [checks, failed])
	get_tree().quit(0 if failed == 0 else 1)
