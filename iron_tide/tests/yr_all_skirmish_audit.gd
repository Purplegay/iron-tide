extends Node
## Comprehensive headless audit for all 89 newly ported YR skirmish maps:
## terrain/preview/starts/ore/pathing + all 30 high-bridge maps (incl. 6 mixed high+low & 6 prebroken high) + 15 low-bridge maps (incl. 2 prebroken low).
const Native = preload("res://scripts/world/native_maps.gd")
const Bridges = preload("res://scripts/world/bridge_damage.gd")
const CivilianSites = preload("res://scripts/world/civilian_sites.gd")

var checks := 0
var failed := 0
var failures: Array = []

func expect(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		failures.append(msg)
		printerr("FAIL: " + msg)

func _new_yr_ids() -> Array:
	var idx := Native.IDS.find("yr_sinkswim")
	var end_idx := Native.IDS.find("ra3_infinity_isle")
	if idx < 0 or end_idx <= idx:
		return []
	return Native.IDS.slice(idx, end_idx)

func _ready() -> void:
	var out_dir := OS.get_environment("IRON_TIDE_REPORT_DIR")
	if out_dir.is_empty():
		get_tree().quit(2)
		return
	var ids := _new_yr_ids()
	expect(ids.size() == 89, "expected 89 new YR skirmish maps, got %d" % ids.size())

	var bridge_maps := 0
	var high_maps := 0
	var mixed_maps := 0
	var prebroken_high_maps := 0
	var prebroken_low_maps := 0
	var total_spans := 0
	var total_huts := 0

	for id: String in ids:
		var row := Native.data(id)
		expect(row.cells.size() == int(row.local_size[2]) * int(row.local_size[3]) * 2, "%s: cell count matches LocalSize" % id)
		expect(str(row.sha256).length() == 64, "%s: valid sha256" % id)
		expect(row.starts.size() >= 2, "%s: has >= 2 starts (%d)" % [id, row.starts.size()])
		var prev_tex = load("res://assets/maps/yr/%s_preview.png" % id)
		expect(prev_tex != null, "%s: preview texture loads" % id)

		BattleRequest.configure_skirmish(MatchRules.RA2, {
			"map_layout": id,
			"opening": "mcv",
			"enemy_base": "soviet",
			"country": "美国",
			"starting_funds": 12000,
			"fog_of_war": false
		})
		var screen = load("res://scenes/battle.tscn").instantiate()
		add_child(screen)
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		var battle = screen.battle
		var ground: Ground = battle.ground

		expect(battle.map_layout() == id and battle.map_size == Native.size_for(id), "%s: battle uses native map and size" % id)
		expect(ground.native_id == id and ground._surface.texture != null, "%s: ground texture loaded" % id)
		var mcvs: Array = battle.units.filter(func(u): return u.unit_id in ["AMCV", "SMCV"])
		expect(mcvs.size() == 2 and mcvs.all(func(u): return (Native.flags(id, u.position) & 1) != 0), "%s: both MCVs spawn on land" % id)
		var ores: Array = get_tree().get_nodes_in_group("resource_nodes")
		expect(ores.size() == row.resources.size(), "%s: all %d resources spawned (got %d)" % [id, row.resources.size(), ores.size()])

		var has_high: bool = not row.high_bridge_decks.is_empty()
		var has_low: bool = not row.low_bridge_decks.is_empty()
		if has_high or has_low:
			bridge_maps += 1
		if has_high:
			high_maps += 1
			expect(id in Native.OVERPASS_IDS, "%s: high-bridge map registered in OVERPASS_IDS" % id)
			expect(ground.overpass != null, "%s: overpass active" % id)
			expect(not ground.overpass.road.is_empty(), "%s: overpass 3-lane road populated" % id)
			expect(not ground.overpass.ends.is_empty(), "%s: overpass bridge heads (deck_entries) populated" % id)
			if has_low:
				mixed_maps += 1
				expect(ground.bridge_art.patches.size() == row.low_bridge_decks.size(), "%s: mixed map renders %d low-bridge patches (got %d)" % [id, row.low_bridge_decks.size(), ground.bridge_art.patches.size()])
		else:
			expect(ground.overpass == null, "%s: non-high-bridge map has no overpass" % id)

		var huts: Array = battle.buildings.filter(func(b): return is_instance_valid(b) and b.building_id == "CABHUT")
		var spans: Array = Bridges.spans(battle)
		total_spans += spans.size()
		total_huts += huts.size()

		# Every CABHUT on maps with actual bridge overlays must bind to a valid span.
		# (yr_xmp03t4, yr_xmp13s4, yr_nearoref have 0 overlay bridges in retail; their CABHUTs sit on blank riverbanks.)
		if not spans.is_empty():
			for h in huts:
				var hs: Rect2 = h.special.get("bridge_span", Rect2())
				expect(hs.has_area() and spans.has(hs), "%s: CABHUT at %s bound to valid bridge span" % [id, str(h.position)])

		var prebroken_spans: Dictionary = row.prebroken_bridge_spans
		var map_has_pre_high := false
		var map_has_pre_low := false

		for span: Rect2 in spans:
			var is_high_span: bool = row.high_bridge_decks.has(span)
			var span_huts: Array = huts.filter(func(h): return h.special.get("bridge_span") == span)
			var is_prebroken: bool = prebroken_spans.has(span)
			if is_prebroken:
				if is_high_span: map_has_pre_high = true
				else: map_has_pre_low = true
				var pre_sec: Rect2 = prebroken_spans[span][0]
				for cand: Rect2 in prebroken_spans[span]:
					var cc := Vector2i((cand.get_center() / Native.CELL).floor())
					if (int(row.bridge_base.get(cc, 0)) & 2) != 0:
						pre_sec = cand
						break
				if is_high_span:
					var gap_cell := Vector2i((pre_sec.get_center() / Native.CELL).floor())
					expect(ground.overpass.gaps.has(gap_cell), "%s: prebroken high bridge gap %s registered in overpass.gaps" % [id, str(gap_cell)])
				else:
					expect(battle.path_service.is_blocked(pre_sec.get_center(), false), "%s: prebroken low bridge gap blocks land" % id)
				if not span_huts.is_empty():
					expect(span_huts.all(func(h): return not h.special.get("bridge_repaired", true)), "%s: prebroken span huts start repairable" % id)
					var eng = battle.spawn_unit("ENGINEER", "ally", span_huts[0].position + Vector2(50, 0))
					expect(eng != null and AlliedAbilities.can_order(eng, span_huts[0], "allied_bridge"), "%s: engineer can repair prebroken bridge" % id)
					if eng != null: eng.queue_free()
					expect(CivilianSites.repair(span_huts[0]), "%s: prebroken span repairs cleanly" % id)
					expect(span_huts.all(func(h): return h.special.get("bridge_repaired", false)), "%s: repaired prebroken span syncs all huts" % id)
					if is_high_span:
						var gap_cell2 := Vector2i((pre_sec.get_center() / Native.CELL).floor())
						expect(not ground.overpass.gaps.has(gap_cell2), "%s: repaired prebroken high bridge clears overpass.gaps" % id)
					else:
						expect(not battle.path_service.is_blocked(pre_sec.get_center(), false), "%s: repaired prebroken low bridge passable" % id)
			else:
				if not span_huts.is_empty():
					expect(span_huts.all(func(h): return h.special.get("bridge_repaired", false)), "%s: intact span huts start intact" % id)

			# Test break + repair cycle for every span that has huts
			if not span_huts.is_empty():
				var parts: Array = Bridges.sections(battle, span)
				expect(not parts.is_empty(), "%s: span splits into sections" % id)
				var mid: Rect2 = parts[parts.size() / 2]
				Bridges.damage_section(battle, mid, Bridges.strength())
				expect(span_huts.all(func(h): return not h.special.get("bridge_repaired", true)), "%s: breaking mid section marks all %d huts repairable" % [id, span_huts.size()])
				if is_high_span:
					expect(ground.overpass.gaps.has(Vector2i((mid.get_center() / Native.CELL).floor())), "%s: broken high bridge registers overpass gap" % id)
				else:
					expect(ground.broken_bridges.has(mid), "%s: broken low bridge registers ground.broken_bridges" % id)
				expect(CivilianSites.repair(span_huts.back()), "%s: span repairs from far bank hut" % id)
				expect(span_huts.all(func(h): return h.special.get("bridge_repaired", false)), "%s: repair restores all huts" % id)
				if is_high_span:
					expect(not ground.overpass.gaps.has(Vector2i((mid.get_center() / Native.CELL).floor())), "%s: repaired high bridge clears overpass gap" % id)
				else:
					expect(not ground.broken_bridges.has(mid), "%s: repaired low bridge clears broken_bridges" % id)

			# High bridge deck pick & bank path check
			if is_high_span and (not is_prebroken or not span_huts.is_empty()):
				var parts2: Array = Bridges.sections(battle, span)
				var cpos: Vector2 = parts2[parts2.size() / 2].get_center()
				var picked: Vector2 = ground.overpass.pick_deck(cpos)
				expect(picked.is_finite(), "%s: high bridge center %s is pickable" % [id, str(cpos)])
				var bpaths: Array = ground.overpass.bank_paths(cpos, true)
				expect(not bpaths.is_empty(), "%s: high bridge %s has valid bank_paths to Ovrps bridge heads" % [id, str(span)])

		if map_has_pre_high: prebroken_high_maps += 1
		if map_has_pre_low: prebroken_low_maps += 1

		# Snapshot roundtrip on all bridge maps (especially mixed and prebroken)
		if not spans.is_empty():
			var codec = BattleSaves.Snapshot.new()
			var snap: Dictionary = codec.capture(battle)
			expect(codec.error.is_empty(), "%s: snapshot captures cleanly (%s)" % [id, codec.error])
			codec.restore(battle, bytes_to_var(var_to_bytes(snap)))
			var post_huts: Array = battle.buildings.filter(func(b): return is_instance_valid(b) and b.building_id == "CABHUT")
			expect(post_huts.size() == huts.size(), "%s: cold restore preserves all %d CABHUTs" % [id, huts.size()])

		screen.queue_free()
		await get_tree().process_frame

	var summary := {
		"maps": ids.size(),
		"bridge_maps": bridge_maps,
		"high_maps": high_maps,
		"mixed_maps": mixed_maps,
		"prebroken_high_maps": prebroken_high_maps,
		"prebroken_low_maps": prebroken_low_maps,
		"total_spans": total_spans,
		"total_huts": total_huts,
		"checks": checks,
		"failed": failed,
		"failures": failures,
	}
	var f := FileAccess.open(out_dir.path_join("yr_all_skirmish_audit.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(summary, "  "))
		f.close()
	print("YR_ALL_SKIRMISH_AUDIT SUMMARY: maps=%d bridge_maps=%d high=%d mixed=%d pre_high=%d pre_low=%d spans=%d huts=%d checks=%d failed=%d" % [
		ids.size(), bridge_maps, high_maps, mixed_maps, prebroken_high_maps, prebroken_low_maps, total_spans, total_huts, checks, failed
	])
	get_tree().quit(0 if failed == 0 else 1)
