extends Node

var _pass := 0
var _fail := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)

func _ready() -> void:
	# 1. Pure C&C4 vs C&C4 battle preserves native C&C4 collision radii
	BattleRequest.skirmish = true
	BattleRequest.skirmish_config = {
		"player_country": "GDI",
		"enemy_country": "GDI",
		"houses": [
			{"country": "GDI", "team": 0},
			{"country": "GDI", "team": 1},
		]
	}
	var hunter := GameData.get_unit("C4GDI_HUNTER")
	var mammoth := GameData.get_unit("C4GDI_MAMMOTH")
	var crawler := GameData.get_building("C4GDI_CRAWLER")
	var guardian := GameData.get_building("C4GDI_GUARDIAN")
	check(not CrossScale.is_cross_era_for(hunter, null), "pure C&C4 match is same-era for hunter")
	check(is_equal_approx(CrossScale.effective_radius(hunter, null), 22.0), "pure C&C4 preserves native hunter radius=22")
	check(is_equal_approx(CrossScale.effective_radius(mammoth, null), 30.0), "pure C&C4 preserves native mammoth radius=30")
	check(is_equal_approx(CrossScale.effective_radius(crawler, null), 68.0), "pure C&C4 preserves native crawler radius=68")
	check(is_equal_approx(CrossScale.effective_radius(guardian, null), 34.0), "pure C&C4 preserves native guardian radius=34")
	check(float(hunter.get("cnc4_scale", 1.0)) <= 0.70, "C&C4 hunter visual scale calibrated to RA2 scale")
	check(float(crawler.get("cnc4_scale", 1.0)) <= 0.75, "C&C4 crawler visual scale fits 4x3 footprint")

	# 2. Pure RA3 vs RA3 battle preserves native RA3 collision radii
	BattleRequest.skirmish_config = {
		"player_country": "RA3Soviet",
		"enemy_country": "RA3Soviet",
		"houses": [
			{"country": "RA3Soviet", "team": 0},
			{"country": "RA3Soviet", "team": 1},
		]
	}
	var r3apoc := GameData.get_unit("R3APOC")
	var r3ray := GameData.get_unit("R3S_RAY")
	var r3post := GameData.get_building("R3S_POST")
	var r3fact := GameData.get_building("R3S_FACT")
	var r3wall := GameData.get_building("R3S_WALL")
	check(not CrossScale.is_cross_era_for(r3apoc, null), "pure RA3 match is same-era for R3APOC")
	check(is_equal_approx(CrossScale.effective_radius(r3apoc, null), 30.0), "pure RA3 preserves native R3APOC radius=30")
	check(is_equal_approx(CrossScale.effective_radius(r3ray, null), 26.0), "pure RA3 preserves native R3S_RAY radius=26")
	check(is_equal_approx(CrossScale.effective_radius(r3post, null), 40.0), "pure RA3 preserves native R3S_POST radius=40")
	check(float(r3fact.get("cnc4_scale", 1.0)) <= 0.70, "RA3 war factory visual scale fits 4x4 footprint")
	check(float(r3wall.get("cnc4_scale", 1.0)) <= 0.68, "RA3 wall visual scale fits 1x1 footprint")

	# 3. Cross-era battle (C&C4 vs RA2, RA3 vs RA2) activates RA2-aligned cross_radius
	BattleRequest.skirmish_config = {
		"player_country": "GDI",
		"enemy_country": "America",
		"houses": [
			{"country": "GDI", "team": 0},
			{"country": "America", "team": 1},
		]
	}
	check(CrossScale.is_cross_era_for(hunter, null), "GDI vs America is cross-era for hunter")
	check(is_equal_approx(CrossScale.effective_radius(hunter, null), 15.0), "cross-era hunter uses RA2-aligned radius=15")
	check(is_equal_approx(CrossScale.effective_radius(mammoth, null), 20.0), "cross-era mammoth uses RA2-aligned radius=20")
	check(is_equal_approx(CrossScale.effective_radius(crawler, null), 40.0), "cross-era crawler uses RA2-aligned radius=40")
	check(is_equal_approx(CrossScale.effective_radius(guardian, null), 22.0), "cross-era guardian uses RA2-aligned radius=22")

	BattleRequest.skirmish_config = {
		"player_country": "RA3Soviet",
		"enemy_country": "Russians",
		"houses": [
			{"country": "RA3Soviet", "team": 0},
			{"country": "Russians", "team": 1},
		]
	}
	check(CrossScale.is_cross_era_for(r3apoc, null), "RA3Soviet vs Russians is cross-era for R3APOC")
	check(is_equal_approx(CrossScale.effective_radius(r3apoc, null), 19.0), "cross-era R3APOC uses RA2-aligned radius=19")
	check(is_equal_approx(CrossScale.effective_radius(r3ray, null), 18.0), "cross-era R3S_RAY uses RA2-aligned radius=18")
	check(is_equal_approx(CrossScale.effective_radius(r3post, null), 22.0), "cross-era R3S_POST uses RA2-aligned radius=22")

	# 4. Real Unit instantiation checks CircleShape2D radius in both modes
	var UnitScript = preload("res://scripts/units/unit.gd")
	BattleRequest.skirmish_config = {"houses": [{"country": "GDI", "team": 0}, {"country": "GDI", "team": 1}]}
	var u_same = UnitScript.new()
	u_same.setup(hunter.duplicate(true), "ally", Vector2.ZERO)
	check(is_equal_approx(u_same.radius, 22.0), "Unit.setup pure C&C4 keeps radius=22")
	u_same.free()

	BattleRequest.skirmish_config = {"houses": [{"country": "GDI", "team": 0}, {"country": "America", "team": 1}]}
	var u_cross = UnitScript.new()
	u_cross.setup(hunter.duplicate(true), "ally", Vector2.ZERO)
	check(is_equal_approx(u_cross.radius, 15.0), "Unit.setup cross-era C&C4 uses radius=15")
	u_cross.free()

	print("CROSS_SCALE_REGRESSION PASS=%d FAIL=%d" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
