extends RefCounted

# EA GDI/Units CommandPoints resolved through GlobalData/GlobalDefines.xml.
# Crawlers and structures have no unit CP charge.
const COST := {
	"C4GDI_TROOPER": 3,
	"C4GDI_HUNTER": 6,
	"C4GDI_TITAN": 6,
	"C4GDI_ORCA": 6,
	"C4GDI_BULLDOG": 3,
	"C4GDI_TALON": 3,
	"C4GDI_STRIKER": 3,
	"C4GDI_WOLF": 6,
	"C4GDI_COMMANDO": 6,
	"C4GDI_SHOCKWAVE": 6,
	"C4GDI_SANDSTORM": 6,
	"C4GDI_MAMMOTH": 10,
	"C4GDI_MASTODON": 12,
	"C4GDI_REFRACTOR": 10,
	"C4GDI_ENGINEER": 3,
	"C4GDI_DOZER": 3,
	"C4GDI_SPARTAN": 6,
	"C4GDI_LANCER": 3,
	"C4GDI_ENFORCER": 3,
	"C4GDI_DEFENDER": 3,
	"C4GDI_RAIDER": 6,
	"C4GDI_ARMADILLO": 8,
	"C4GDI_CAPTAIN": 10,
	"C4GDI_RHINO": 12,
	"C4GDI_JUGGERNAUT": 6,
	"C4GDI_SHEPPARD": 6,
	"C4GDI_HURRICANE": 6,
	"C4GDI_SPANNER": 3,
	"C4GDI_PALADIN": 6,
	"C4GDI_HAMMERHEAD": 8,
	"C4GDI_FIREHAWK": 6,
	"C4GDI_CONDUCTOR": 6,
	"C4GDI_THUNDERHEAD": 10,
	"C4GDI_ARCHANGEL": 10,
	"C4GDI_KODIAK": 12,
}

# BaseGameplayMode.xml TeamSizeSetting, divided by starting team size.
const LIMITS := [90, 80, 70, 60, 50]

static func limit(side: String) -> int:
	var teams := BattleRequest.house_teams
	if not teams.has(side): return LIMITS[0]
	var size := teams.values().count(teams[side])
	return LIMITS[clampi(size - 1, 0, LIMITS.size() - 1)]

static func active(world, side: String) -> bool:
	return world is Battle and world.skirmish and not world.gm_unit_lab and world.roster_faction(side) == "gdi"

static var order_rev: int = 0
static var _cp_bid: int = 0
static var _cp_pf: int = -1
static var _cp_rf: int = -1
static var _cp_ucnt: int = -1
static var _cp_bcnt: int = -1
static var _cp_orev: int = -1
static var _cp_by_side: Dictionary = {}

# Derive from authoritative actors and orders so cancellation, capture, death and
# snapshot restore do not need a second persisted counter.
static func usage(world, side: String) -> Vector2i:
	if world == null:
		return Vector2i.ZERO
	var bid: int = world.get_instance_id()
	var pf := Engine.get_physics_frames()
	var ucnt: int = world.units.size()
	var bcnt: int = world.buildings.size()
	if _cp_bid != bid or _cp_pf != pf or _cp_ucnt != ucnt or _cp_bcnt != bcnt or _cp_orev != order_rev:
		_cp_bid = bid
		_cp_pf = pf
		_cp_ucnt = ucnt
		_cp_bcnt = bcnt
		_cp_orev = order_rev
		_cp_by_side.clear()
		if world is Battle:
			for s_k in world._countries:
				if world.roster_faction(str(s_k)) != "gdi": continue
				var sn: String = str(s_k)
				var used_cp := 0
				var queued_cp := 0
				for u in world._units_for_side(sn):
					if is_instance_valid(u) and not u._dead and u.hp > 0 and not u.is_queued_for_deletion():
						used_cp += int(COST.get(u.unit_id, 0))
				for b in world._buildings_for_side(sn):
					if not is_instance_valid(b) or b._dead or b.hp <= 0 or b.is_queued_for_deletion() or b.production.is_empty(): continue
					for uid in b.production:
						queued_cp += int(COST.get(uid, 0))
				if used_cp > 0 or queued_cp > 0:
					_cp_by_side[sn] = Vector2i(used_cp, queued_cp)
		else:
			for u in world.units:
				if is_instance_valid(u) and not u._dead and u.hp > 0 and not u.is_queued_for_deletion():
					var c := int(COST.get(u.unit_id, 0))
					if c > 0:
						var cur: Vector2i = _cp_by_side.get(u.side, Vector2i.ZERO)
						cur.x += c
						_cp_by_side[u.side] = cur
			for b in world.buildings:
				if not is_instance_valid(b) or b._dead or b.hp <= 0 or b.is_queued_for_deletion() or b.production.is_empty(): continue
				var qsum := 0
				for uid in b.production:
					qsum += int(COST.get(uid, 0))
				if qsum > 0:
					var cur_b: Vector2i = _cp_by_side.get(b.side, Vector2i.ZERO)
					cur_b.y += qsum
					_cp_by_side[b.side] = cur_b
	return _cp_by_side.get(side, Vector2i.ZERO)

static func reason(world, side: String, uid: String) -> String:
	var cost := int(COST.get(uid, 0))
	if cost == 0 or not active(world, side): return ""
	var used := usage(world, side)
	var remaining := limit(side) - used.x - used.y
	if cost <= remaining: return ""
	return "指挥点不足，需 %d，剩余 %d（含在训预占）" % [cost, maxi(0, remaining)]
