extends RefCounted

const Native = preload("res://scripts/render/native_assets.gd")
const T1 = preload("res://scripts/units/ra3_soviet_t1.gd")
const Leap = preload("res://scripts/units/ra3_reaper_leap.gd")
const MAP := {
	"patrol":"Waypoint", "arrow":"Normal", "select":"Selecting", "pan":"Scroll", "move":"MoveTo",
	"attack":"AttackObject", "attack_move":"AttackMoveTo", "enter":"Enter",
	"harvest":"MineOre", "repair":"ToggleRepair", "repair_blocked":"CantToggleRepair",
	"sell":"SellSoviet", "sell_blocked":"CantSellSoviet", "c4":"ExplosiveCharge",
	"capture":"CaptureBuilding", "boris_airstrike":"CallAirstrike", "sabotage":"Infiltrate_Energy",
	"blocked":"Invalid", "enter_blocked":"Invalid", "reverse_attack":"ReverseMoveTo"
}
const TARGETS := ["allied_ra3_riot","t1_R3S_FROG","t1_R3S_SICKLE","t1_R3S_NAT","t1_R3S_AKULA","t1_R3S_ENG","allied_soviet_r3reaper"]
static var frames := {}
static var atlas: Texture2D

static func owns(w) -> bool:
	if w.command_mode == "ra3_protocol": return true
	if w.command_mode == "superweapon":
		return is_instance_valid(w._armed_superweapon) and w._armed_superweapon.building_id.begins_with("R3")
	if not w.cnc4_pending_power.is_empty(): return false
	if not w.armed_build.is_empty(): return w.armed_build.begins_with("R3")
	if w.cast_slot >= 0:
		var caster = w.selected_skill_unit()
		if is_instance_valid(caster): return is_native(caster)
	if not w.selected_units.is_empty():
		var u = w.selected_units[0]
		if is_instance_valid(u): return is_native(u)
	if is_instance_valid(w.selected_building):
		return w.selected_building.building_id.begins_with("R3") or Native.is_ra3(w.selected_building.data)
	return w.roster_faction().begins_with("ra3")

static func is_native(u) -> bool:
	return u.unit_id.begins_with("R3") or u.unit_id == "YURIKO" or Native.is_ra3(u.data)

static func pointer(w, state: String) -> String:
	if not owns(w): return ""
	if state == "pan":
		var vp = w.get_viewport()
		var dir: Vector2 = vp.get_mouse_position()-vp.get_visible_rect().get_center()
		var sector := posmod(roundi(dir.angle()*4.0/PI)+4,8)
		return "Scroll" if sector==0 else "Scroll"+str(sector)
	if state.ends_with("blocked"): return MAP.get(state,"Invalid")
	if w.cast_slot >= 0 or w.command_mode in ["ra3_protocol","superweapon"]: return "TargetAbility"
	if state == "attack" and Input.is_key_pressed(KEY_CTRL):
		return "ForceAttackObject" if is_instance_valid(w.hover_entity) else "ForceAttackGround"
	if state == "enter" and is_instance_valid(w.hover_entity):
		if w.hover_entity is Building and not w.selected_units.is_empty():
			var lead = w.selected_units[0]
			if is_instance_valid(lead):
				if lead.unit_id == "R3S_ENG" and w.hover_entity.side != lead.side: return "CaptureBuilding"
				if lead.is_harvester or lead.is_air: return "Dock"
	if state == "attack" and not w.selected_units.is_empty():
		var lead = w.selected_units[0]
		if is_instance_valid(lead) and lead.unit_id == "R3S_NAT" and w.hover_entity is Building: return "CallAirstrike"
	return MAP.get(state,"TargetAbility")

static func sample(key: String, seconds: float) -> Dictionary:
	if frames.is_empty():
		atlas = load("res://assets/ra3/targeting/mouse.png")
		var table: Dictionary = AssetIO.load_json("res://assets/ra3/targeting/mouse.json",{})
		for id in table:
			var seq := []
			var ticks := 0
			for row in table[id]:
				var tex := AtlasTexture.new()
				tex.atlas = atlas
				tex.region = Rect2(row[0],row[1],row[2],row[3])
				ticks += int(row[6])
				seq.append({"texture":tex,"hotspot":Vector2(row[4],row[5]),"end":ticks,"index":seq.size()})
			frames[id] = seq
	var sequence: Array = frames[key]
	var tick := int(seconds*60.0) % int(sequence.back().end)
	for item in sequence:
		if tick < item.end: return item
	return sequence[0]

static func valid(w, ab, point: Vector2) -> bool:
	if not point.is_finite(): return false
	for u in w.selected_units:
		if not w.actor_alive(u) or u.side != "ally": continue
		var slot := UnitSkillLayout.find(u,ab.id)
		if slot < 0 or not u.ability_ready(slot): continue
		if ab.id == Ra3Expansion.BEAM:
			return Rect2(Vector2.ZERO,Vector2.ONE*w.map_size).has_point(point)
		if ab.id == "allied_soviet_r3reaper":
			if not Rect2(Vector2.ZERO,Vector2.ONE*w.map_size).has_point(point): continue
			var site := Leap.landing_position(u,point,u.position)
			if site.is_finite() and site.distance_to(u.position)>=30.0: return true
		elif T1.valid_point(w,u,u.ability_at(slot),point): return true
	return false

static var _decal: Texture2D
static func decal() -> Texture2D:
	if _decal == null: _decal = load("res://assets/ra3/targeting/Target_Allied_Paradrop.png")
	return _decal
