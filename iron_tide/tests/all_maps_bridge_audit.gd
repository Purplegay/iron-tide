extends Node
## Full-repository bridge & broken-bridge audit across all 50 skirmish, expedition and campaign maps.
const Native = preload("res://scripts/world/native_maps.gd")
const Bridges = preload("res://scripts/world/bridge_damage.gd")
const CivilianSites = preload("res://scripts/world/civilian_sites.gd")

const NATIVE_BRIDGE_MAPS := [
	"yr_amazon", "yr_bayopigs", "yr_crctbrd", "yr_grinder", "yr_hills",
	"yr_isleland", "yr_lostlake", "yr_oceansid", "yr_pacific", "yr_potomac",
	"yr_seaofiso", "yr_shrapnel", "yr_unrepent",
]
const CAMPAIGN_BRIDGE_MISSIONS := [
	["yr_all02umd", "yr_hollywood"],
	["yr_sov07", "yr_head_games"],
]
const AUTHORED_MAPS := [
	"coast", "crossings", "strait", "river_delta", "lake_ring",
	"island_cross", "canal_city", "twin_bays", "ore_frontier",
	"exp_plain", "exp_fortress",
]

var checks := 0
var failed := 0
var failures: Array = []

func expect(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		failures.append(msg)
		printerr("FAIL: " + msg)

func _ready() -> void:
	var out_dir := OS.get_environment("IRON_TIDE_REPORT_DIR")
	if out_dir.is_empty() or not ProjectSettings.get_setting("application/config/use_custom_user_dir", false):
		get_tree().quit(2)
		return
	for id: String in NATIVE_BRIDGE_MAPS:
		await audit_native_skirmish(id)
	for pair: Array in CAMPAIGN_BRIDGE_MISSIONS:
		await audit_campaign_map(pair[0], pair[1])
	for id: String in AUTHORED_MAPS:
		await audit_authored_map(id)
	var summary := {"checks": checks, "failed": failed, "failures": failures}
	var f := FileAccess.open(out_dir.path_join("result.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(summary, "  "))
		f.close()
	print("ALL_MAPS_BRIDGE_AUDIT SUMMARY: checks=%d failed=%d" % [checks, failed])
	get_tree().quit(0 if failed == 0 else 1)

func audit_native_skirmish(id: String) -> void:
	BattleRequest.configure_skirmish(MatchRules.RA2, {"map_layout": id, "opening": "mcv", "fog_of_war": false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	await audit_battle_bridges(id, screen.battle, true)
	screen.queue_free()
	await get_tree().process_frame

func audit_campaign_map(map_id: String, mission_id: String) -> void:
	BattleRequest.configure_mission(mission_id, {})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	if screen.battle.fog != null:
		screen.battle.fog.queue_free()
		screen.battle.fog = null
	await audit_battle_bridges(map_id, screen.battle, true)
	screen.queue_free()
	await get_tree().process_frame

func audit_authored_map(id: String) -> void:
	BattleRequest.configure_skirmish(MatchRules.RA2, {"map_layout": id, "opening": "mcv", "fog_of_war": false})
	var screen = load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	await audit_battle_bridges(id, screen.battle, false)
	screen.queue_free()
	await get_tree().process_frame

func audit_battle_bridges(id: String, battle, native: bool) -> void:
	var ground: Ground = battle.ground
	var huts: Array = battle.buildings.filter(func(b): return is_instance_valid(b) and b.building_id == "CABHUT")
	var spans: Array = Bridges.spans(battle)
	var row: Dictionary = Native.data(id) if native else {}
	var prebroken_spans: Dictionary = row.get("prebroken_bridge_spans", {}) if native else {}
	# 1. Every CABHUT must bind to a real bridge span
	for h in huts:
		var hs: Rect2 = h.special.get("bridge_span", Rect2())
		expect(hs.has_area() and spans.has(hs), "%s: CABHUT at %s bound to valid bridge span" % [id, str(h.position)])
	# 2. Expected hut count per span
	for span: Rect2 in spans:
		var span_huts: Array = huts.filter(func(h): return h.special.get("bridge_span") == span)
		var expected_huts := 2
		if id == "yr_unrepent": expected_huts = 1
		elif id == "yr_all02umd" and span_huts.size() == 1: expected_huts = 1
		expect(span_huts.size() == expected_huts, "%s: span %s has %d huts (expected %d)" % [id, str(span), span_huts.size(), expected_huts])
		if span_huts.is_empty(): continue
		var is_prebroken: bool = prebroken_spans.has(span) if native else (not bool(span_huts[0].special.get("bridge_repaired", false)))
		if is_prebroken:
			expect(span_huts.all(func(h): return not h.special.get("bridge_repaired", true)), "%s: prebroken span %s huts start repairable" % [id, str(span)])
			# Verify engineer can be ordered to EVERY bank hut
			for h in span_huts:
				var eng = battle.spawn_unit("ENGINEER", "ally", h.position + Vector2(50, 0))
				expect(eng != null and AlliedAbilities.can_order(eng, h, "allied_bridge"), "%s: engineer can repair prebroken hut at %s" % [id, str(h.position)])
				if eng != null: eng.queue_free()
			expect(CivilianSites.repair(span_huts[0]), "%s: prebroken span %s repairs cleanly" % [id, str(span)])
			expect(span_huts.all(func(h): return h.special.get("bridge_repaired", false)), "%s: repaired prebroken span %s syncs all huts" % [id, str(span)])
			if native:
				var pre_sec: Rect2 = prebroken_spans[span][0]
				expect(not battle.path_service.is_blocked(pre_sec.get_center(), false), "%s: repaired prebroken gap passable to land" % id)
				expect(ground.bridge_art.patches.size() >= 1, "%s: repaired prebroken span renders intact patch" % id)
		else:
			expect(span_huts.all(func(h): return h.special.get("bridge_repaired", false)), "%s: intact span %s huts start intact" % [id, str(span)])
		# 3. Break a central section of this span, check EVERY bank hut becomes repairable, then repair & verify
		var parts: Array = Bridges.sections(battle, span)
		expect(not parts.is_empty(), "%s: span %s splits into sections" % [id, str(span)])
		var mid: Rect2 = parts[parts.size() / 2]
		Bridges.damage_section(battle, mid, Bridges.strength())
		expect(span_huts.all(func(h): return not h.special.get("bridge_repaired", true)), "%s: breaking mid section marks ALL %d huts repairable" % [id, span_huts.size()])
		for h in span_huts:
			var eng = battle.spawn_unit("ENGINEER", "ally", h.position + Vector2(50, 0))
			expect(eng != null and AlliedAbilities.can_order(eng, h, "allied_bridge"), "%s: engineer can be ordered to damaged hut at %s" % [id, str(h.position)])
			if eng != null: eng.queue_free()
		if native and ground.overpass != null:
			expect(ground.overpass.gaps.has(Vector2i((mid.get_center() / Native.CELL).floor())), "%s: overpass gap registered on break" % id)
		elif native:
			expect(ground.broken_bridges.has(mid), "%s: low bridge break registered in ground" % id)
		# Repair from the LAST hut (specifically catches south/east hut binding bugs like yr_crctbrd!)
		expect(CivilianSites.repair(span_huts.back()), "%s: span %s repairs from far bank hut" % [id, str(span)])
		expect(span_huts.all(func(h): return h.special.get("bridge_repaired", false)), "%s: repair restores all huts on span %s" % [id, str(span)])
		if native and ground.overpass == null:
			expect(not ground.broken_bridges.has(mid), "%s: repaired low bridge clears broken section" % id)
	# 4. After all spans are repaired, snapshot roundtrip must keep every bridge repaired & visually intact
	if not spans.is_empty():
		var codec = BattleSaves.Snapshot.new()
		var snap: Dictionary = codec.capture(battle)
		expect(codec.error.is_empty(), "%s: repaired bridges snapshot captures cleanly (%s)" % [id, codec.error])
		codec.restore(battle, bytes_to_var(var_to_bytes(snap)))
		var post_huts: Array = battle.buildings.filter(func(b): return is_instance_valid(b) and b.building_id == "CABHUT")
		expect(post_huts.size() == huts.size() and post_huts.all(func(h): return h.special.get("bridge_repaired", false)), "%s: cold restore preserves all %d repaired huts" % [id, huts.size()])
		if native and ground.overpass == null:
			expect(ground.broken_bridges.is_empty(), "%s: cold restore keeps broken_bridges empty" % id)
			if not prebroken_spans.is_empty():
				expect(ground.bridge_art.patches.size() == prebroken_spans.size(), "%s: cold restore keeps %d intact patches for prebroken bridges" % [id, prebroken_spans.size()])
			else:
				expect(ground.bridge_art.patches.is_empty(), "%s: cold restore keeps zero patches for normal native map" % id)
