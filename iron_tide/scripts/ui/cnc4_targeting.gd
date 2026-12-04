extends RefCounted

const Native = preload("res://scripts/render/native_assets.gd")
const ATLAS_PATH := "res://assets/cnc4/cursors/mouse.png"
const META_PATH := "res://assets/cnc4/cursors/mouse.json"

const MAP := {
	"arrow": "Normal",
	"select": "Selecting",
	"pan": "Scroll",
	"move": "MoveTo",
	"attack": "DefaultAttackObject",
	"attack_move": "AttackMoveTo",
	"patrol": "Guard",
	"enter": "Enter",
	"capture": "CaptureBuilding",
	"harvest": "GetCrate",
	"repair": "Repair",
	"repair_blocked": "Invalid",
	"sell": "Commandeer",
	"sell_blocked": "Invalid",
	"deploy": "AcceleratedConstruction",
	"deploy_infantry": "AcceleratedConstruction",
	"undeploy": "Commandeer",
	"c4": "ThrowC4",
	"sabotage": "InjectDataWorm",
	"boris_airstrike": "StrongAttackObject",
	"reverse_attack": "ReverseMoveTo",
	"reverse_cover": "ReverseMoveTo",
	"reaper_split": "Leap",
	"blocked": "Invalid",
	"enter_blocked": "Invalid",
	"power": "PlaceBeacon",
	"nuke": "StrongAttackObject",
	"iron": "PlaceBeacon",
	"chrono": "PlaceBeacon",
	"spy_plane": "PlaceBeacon",
	"para_drop": "PlaceBeacon",
}

const POWER_CURSORS := {
	"SpecialPower_GDI_EnhanceConstruction": "AcceleratedConstruction",
	"SpecialPower_GDI_RepairZone": "Repair",
	"SpecialPower_GDI_Restoration": "Repair",
	"SpecialPower_GDI_EMPMineDrop": "ThrowC4",
	"SpecialPower_GDI_SonicArtillery": "StrongAttackObject",
	"SpecialPower_GDI_FirehawkStrike": "StrongAttackObject",
	"SpecialPower_GDI_SeismicDisturbance": "StrongAttackObject",
	"SpecialPower_GDI_IonCannon": "StrongAttackObject",
}

const SKILL_CURSORS := {
	"allied_cnc4_jump": "Leap",
	"allied_cnc4_satchel": "ThrowC4",
	"allied_cnc4_c4_blast": "ThrowC4",
	"allied_cnc4_lay_mines": "ThrowC4",
	"allied_cnc4_jugg_mines": "ThrowC4",
	"allied_cnc4_depth_charge": "ThrowC4",
	"allied_cnc4_depth_salvo": "ThrowC4",
	"allied_cnc4_mass_repair": "Repair",
	"allied_cnc4_dampen": "InjectDataWorm",
	"allied_cnc4_electrolysis": "InjectDataWorm",
	"allied_cnc4_stasis_field": "InjectDataWorm",
	"allied_cnc4_arch_debuff": "InjectDataWorm",
	"allied_cnc4_lancer_deploy": "AcceleratedConstruction",
	"allied_cnc4_rhino_deploy": "AcceleratedConstruction",
	"allied_cnc4_armor_up": "PlaceBeacon",
	"allied_cnc4_paladin_pd": "PlaceBeacon",
	"allied_cnc4_arch_buff": "PlaceBeacon",
	"allied_cnc4_taunt_shield": "PlaceBeacon",
	"allied_cnc4_purge_debuff": "PlaceBeacon",
}

static var frames := {}
static var atlas: Texture2D

static func is_native_unit(u) -> bool:
	if not is_instance_valid(u):
		return false
	return u.unit_id.begins_with("C4") or Native.is_gdi(u.data)

static func is_native_building(b) -> bool:
	if not is_instance_valid(b):
		return false
	return b.building_id.begins_with("C4") or Native.is_gdi(b.data)

static func _is_cnc4_faction(faction: String) -> bool:
	return faction in ["gdi", "nod"] or faction.begins_with("cnc4")

static func owns(w) -> bool:
	if w.command_mode == "ra3_protocol":
		return false
	if not w.cnc4_pending_power.is_empty():
		return true
	if w.command_mode == "superweapon":
		return is_instance_valid(w._armed_superweapon) and is_native_building(w._armed_superweapon)
	if not w.armed_build.is_empty():
		return w.armed_build.begins_with("C4") or Native.is_gdi(GameData.get_building(w.armed_build))
	if w.cast_slot >= 0:
		var caster = w.selected_skill_unit()
		if is_instance_valid(caster):
			return is_native_unit(caster)
	if not w.selected_units.is_empty():
		for u in w.selected_units:
			if is_instance_valid(u):
				return is_native_unit(u)
	if is_instance_valid(w.selected_building):
		return is_native_building(w.selected_building)
	return _is_cnc4_faction(w.roster_faction())

static func pointer(w, state: String, counter_grade: String = "") -> String:
	if not owns(w):
		return ""
	if state == "pan":
		var vp = w.get_viewport()
		var dir: Vector2 = vp.get_mouse_position() - vp.get_visible_rect().get_center()
		var sector := posmod(roundi(dir.angle() * 4.0 / PI) + 4, 8)
		return "Scroll" if sector == 0 else "Scroll" + str(sector)
	if state.ends_with("blocked"):
		return "Invalid"
	if not w.cnc4_pending_power.is_empty():
		return POWER_CURSORS.get(w.cnc4_pending_power, "PlaceBeacon")
	if w.command_mode == "mcv_site" or not w.armed_build.is_empty():
		return "AcceleratedConstruction"
	if w.cast_slot >= 0:
		var caster = w.selected_skill_unit()
		if is_instance_valid(caster):
			var skill = caster.ability_at(w.cast_slot)
			if skill != null:
				return SKILL_CURSORS.get(skill.id, "DefaultAttackObject")
		return "DefaultAttackObject"
	if w.command_mode == "superweapon":
		return "StrongAttackObject"
	if state == "attack_move":
		return "ForceAttackMoveTo" if Input.is_key_pressed(KEY_CTRL) else "AttackMoveTo"
	if state == "attack":
		if Input.is_key_pressed(KEY_CTRL):
			return "ForceAttackObject" if is_instance_valid(w.hover_entity) else "ForceAttackGround"
		if counter_grade == "strong":
			return "StrongAttackObject"
		if counter_grade == "weak":
			return "WeakAttackObject"
		return "DefaultAttackObject"
	return MAP.get(state, "Normal")

static func sample(key: String, seconds: float) -> Dictionary:
	if frames.is_empty():
		atlas = load(ATLAS_PATH)
		var table: Dictionary = AssetIO.load_json(META_PATH, {})
		for id in table:
			var seq := []
			var ticks := 0
			for row in table[id]:
				var tex := AtlasTexture.new()
				tex.atlas = atlas
				tex.region = Rect2(row[0], row[1], row[2], row[3])
				ticks += int(row[6])
				seq.append({"texture": tex, "hotspot": Vector2(row[4], row[5]), "end": ticks, "index": seq.size()})
			frames[id] = seq
	var sequence: Array = frames.get(key, frames.get("Normal", []))
	if sequence.is_empty():
		return {}
	var tick := int(maxf(0.0, seconds) * 60.0) % int(sequence.back().end)
	for item in sequence:
		if tick < item.end:
			return item
	return sequence[0]
