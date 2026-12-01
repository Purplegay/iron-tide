extends Node
## Regression for all 7 skirmish high-bridge maps upgraded to layered overpass decks:
## verifies 3-lane decks & entries, all 21 spans across 3 lanes, 3-tank formation crossing,
## ships passing strictly beneath BRIDGE_DECK with BEHIND occlusion, yr_seaofiso under-deck
## land traffic, yr_unrepent shared mid-pier continuous crossing, and bridge collapse/repair.

const Native := preload("res://scripts/world/native_maps.gd")
const BridgeDamage := preload("res://scripts/world/bridge_damage.gd")
const CELL := 55.0

const MAPS := {
	"yr_amazon": {"spans": 4, "ends": 24, "cross": [Vector2(55.5, 52.5), Vector2(55.5, 58.5), Vector2(55.5, 64.5)], "ship": [Vector2(51.5, 58.5), Vector2(59.5, 58.5)]},
	"yr_bayopigs": {"spans": 2, "ends": 12, "cross": [Vector2(113.5, 104.5), Vector2(124.5, 104.5), Vector2(135.5, 104.5)], "ship": [Vector2(124.5, 100.5), Vector2(124.5, 108.5)]},
	"yr_grinder": {"spans": 4, "ends": 24, "cross": [Vector2(52.5, 71.5), Vector2(63.5, 71.5), Vector2(74.5, 71.5)], "ship": [Vector2(63.5, 67.5), Vector2(63.5, 75.5)]},
	"yr_pacific": {"spans": 4, "ends": 24, "cross": [Vector2(57.5, 86.5), Vector2(65.5, 86.5), Vector2(74.5, 86.5)], "ship": [Vector2(65.5, 82.5), Vector2(65.5, 90.5)]},
	"yr_potomac": {"spans": 2, "ends": 12, "cross": [Vector2(40.5, 86.5), Vector2(40.5, 91.5), Vector2(40.5, 97.5)], "ship": [Vector2(36.5, 91.5), Vector2(44.5, 91.5)]},
	"yr_seaofiso": {"spans": 1, "ends": 6, "cross": [Vector2(77.5, 63.5), Vector2(77.5, 74.5), Vector2(77.5, 86.5)], "ship": [Vector2(73.5, 74.5), Vector2(81.5, 74.5)]},
	"yr_unrepent": {"spans": 4, "ends": 18, "cross": [Vector2(43.5, 83.5), Vector2(43.5, 91.5), Vector2(43.5, 111.5)], "ship": [Vector2(39.5, 91.5), Vector2(47.5, 91.5)]},
}

var passed := 0
var failed := 0

func expect(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", label)

func _drive(world, units: Array, goal: Vector2, predicate: Callable, max_ticks := 900) -> bool:
	for _t in max_ticks:
		await get_tree().physics_frame
		if predicate.call(units):
			return true
	return predicate.call(units)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var Scene := load("res://scenes/battle.tscn")
	var total_spans := 0
	for mid in MAPS.keys():
		var cfg := GameData.skirmish_default_config()
		cfg["map_layout"] = mid
		cfg["fog_of_war"] = false
		BattleRequest.configure_skirmish(MatchRules.EXTENDED, cfg)
		var screen = Scene.instantiate()
		add_child(screen)
		await get_tree().process_frame
		var w = screen.battle
		var deck = w.ground.overpass
		var row := Native.data(mid)
		var spec: Dictionary = MAPS[mid]

		expect(deck != null, "%s 启用立体高桥 overpass" % mid)
		expect(w.ground._surface.texture.resource_path.ends_with("%s_bridge_ground.png" % mid), "%s 底层加载 bridge_ground" % mid)
		expect(deck.road.size() == row.bridges.size() * 3, "%s 3车道桥面格数完整 (%d == %d)" % [mid, deck.road.size(), row.bridges.size() * 3])
		expect(deck.ends.size() == int(spec.ends), "%s 桥头入口数准确 (%d == %d)" % [mid, deck.ends.size(), int(spec.ends)])
		expect(row.bridge_decks.size() == int(spec.spans), "%s 桥跨数量匹配 (%d)" % [mid, row.bridge_decks.size()])

		# Step-verify every single bridge span across all 3 lateral lanes (-1, 0, +1)
		var probe = w.spawn_unit("MTNK", "ally", Vector2.ZERO)
		var spans_ok := true
		for bounds: Rect2 in row.bridge_decks:
			total_spans += 1
			var first := Vector2i((bounds.position / CELL).round())
			var axis: Vector2i = deck.axes[first]
			var lat := Vector2i(axis.y, axis.x)
			var count := roundi(bounds.size.dot(Vector2(axis)) / CELL)
			for lane: int in [-1, 0, 1]:
				var bank: Vector2i = first - axis + lat * lane
				probe.special.erase("hollywood_on_deck")
				probe.special.erase("hollywood_deck_fraction")
				probe.position = (Vector2(bank) + Vector2.ONE * 0.5) * CELL
				for step in count + 1:
					var before: Vector2 = probe.position
					probe.position += Vector2(axis) * CELL
					deck.record_move(probe, before)
					if step < count:
						var picked: Vector2 = deck.pick_deck(probe.position + probe.bridge_contact_offset())
						if not probe.special.has("hollywood_on_deck") or picked.distance_to(probe.position) >= 0.5:
							spans_ok = false
				if probe.special.has("hollywood_on_deck"):
					spans_ok = false
		expect(spans_ok, "%s 全部 %d 座高桥 3 车道逐格上桥/反投影/下桥全通" % [mid, row.bridge_decks.size()])
		probe.queue_free()

		# 3-tank formation player-order crossing (up onto deck, then off to opposite bank)
		var cross: Array = spec.cross
		var start_p: Vector2 = cross[0] * CELL
		var mid_p: Vector2 = cross[1] * CELL
		var end_p: Vector2 = cross[2] * CELL
		var dir := (end_p - start_p).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var squad := []
		for off in [-42.0, 0.0, 42.0]:
			squad.append(w.spawn_unit("MTNK", "ally", start_p + perp * off))
		w.selected_units.clear()
		for i in squad.size():
			w.select_unit(squad[i], i > 0)
		w._issue_order(mid_p + deck.deck_rise)
		var on_ok := await _drive(w, squad, mid_p, func(us):
			return us.all(func(u): return w.actor_alive(u) and u.special.has("hollywood_on_deck") and u.z_index > deck.z_index), 900)
		expect(on_ok, "%s 3辆灰熊编队常规点击驶上高桥且压在桥面上方" % mid)

		# Issue move across to opposite bank (for yr_unrepent this crosses both spans + shared mid-pier!)
		w._issue_order(end_p)
		var off_ok := await _drive(w, squad, end_p, func(us):
			return us.all(func(u): return w.actor_alive(u) and not u.special.has("hollywood_on_deck") and u.position.distance_to(end_p) < 220.0), 1800)
		expect(off_ok, "%s 3辆灰熊编队驶抵对岸并退出桥面" % mid)

		# Ship passing under high bridge: strictly below BRIDGE_DECK + BEHIND occlusion, clears after exiting
		var ship_pts: Array = spec.ship
		var ship = w.spawn_unit("DEST", "ally", ship_pts[0] * CELL)
		w.select_unit(ship, false)
		w._issue_order(ship_pts[1] * CELL)
		var saw_under := false
		var saw_z_below := false
		for _t in 900:
			await get_tree().physics_frame
			if ship.occluded_by_bridge:
				saw_under = true
				if ship.z_index < deck.z_index:
					saw_z_below = true
			if ship.position.distance_to(ship_pts[1] * CELL) < 40.0 and not ship.occluded_by_bridge:
				break
		expect(saw_under and saw_z_below and not ship.occluded_by_bridge, "%s 驱逐舰从高桥底穿行(z<BRIDGE_DECK、BEHIND显示且出桥清除)" % mid)

		# Sea of Isolation extra check: land unit passing under high bridge on shoreline land cells
		if mid == "yr_seaofiso":
			var under_tank = w.spawn_unit("MTNK", "ally", Vector2(74.5, 82.5) * CELL)
			w.select_unit(under_tank, false)
			w._issue_order(Vector2(80.5, 82.5) * CELL)
			var land_under := false
			for _t in 900:
				await get_tree().physics_frame
				if under_tank.occluded_by_bridge and not under_tank.special.has("hollywood_on_deck") and under_tank.z_index < deck.z_index:
					land_under = true
				if under_tank.position.distance_to(Vector2(80.5, 82.5) * CELL) < 40.0:
					break
			expect(land_under, "yr_seaofiso 桥下岸边陆地坦克立体穿桥底")

		# Bridge collapse kills deck tank while sparing ship underneath, then repair restores deck
		var mid_anchor: Vector2i = deck.road[Vector2i((mid_p / CELL).floor())]
		var mid_vis: Vector2 = mid_p + deck.deck_rise * deck.fraction(mid_p, mid_anchor)
		var deck_tank = w.spawn_unit("MTNK", "ally", mid_p)
		deck_tank.special.hollywood_on_deck = true
		deck_tank.special.hollywood_deck_fraction = deck.fraction(mid_p, mid_anchor)
		var under_ship = w.spawn_unit("DEST", "ally", mid_p)
		w._update_depth_order()
		expect(deck_tank.z_index > deck.z_index and not deck_tank.occluded_by_bridge and under_ship.z_index > DepthLayers.GROUND and under_ship.z_index < deck.z_index and under_ship.occluded_by_bridge, "%s 同坐标桥面坦克在上、桥下驱逐舰位于水面与桥面之间" % mid)
		var section: Rect2 = BridgeDamage.section_at(w, mid_p)
		BridgeDamage.damage_section(w, section, BridgeDamage.strength())
		w._update_depth_order()
		expect(deck_tank._dead and not under_ship._dead, "%s 桥段坍塌时桥面坦克坠毁而桥下驱逐舰存活" % mid)
		var broken_pick: Vector2 = deck.pick_deck(mid_vis)
		expect(not broken_pick.is_finite() and not under_ship.occluded_by_bridge, "%s 断口不可点选且桥下舰船清除遮挡提示 [pick=%s occ=%s]" % [mid, str(broken_pick), str(under_ship.occluded_by_bridge)])
		for span: Rect2 in BridgeDamage.spans(w):
			if span.encloses(section):
				BridgeDamage.reset_health(w, span)
		BridgeDamage.restore(w)
		var repaired_pick: Vector2 = deck.pick_deck(mid_vis)
		expect(repaired_pick.distance_to(mid_p) < 2.0, "%s 桥段修复后恢复立交桥面点选 [pick=%s]" % [mid, str(repaired_pick)])

		screen.queue_free()
		await get_tree().process_frame

	expect(total_spans == 21, "7张高桥遭遇战图全部 21 座高桥已逐座验证 (actual=%d)" % total_spans)
	print("HIGH_BRIDGE_OVERPASS SUMMARY: passed=%d failed=%d" % [passed, failed])
	get_tree().quit(int(failed > 0))
