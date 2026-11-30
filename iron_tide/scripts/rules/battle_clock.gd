extends RefCounted
class_name BattleClock
## Saved seconds stay on the 15-tick data basis; Yuri speed 3 advances 20 rule ticks per wall second.
## Rendering FPS is independent; stored progress and prices keep their existing units.
const RULE_TICKS_PER_SECOND := 15.0
const NORMAL_TICKS_PER_SECOND := 20.0
## Classic production uses one 60-tick equivalent; this does not change physics Hz.
const PRODUCTION_TICKS_PER_SECOND := 60.0
const PRODUCTION_SCALE := PRODUCTION_TICKS_PER_SECOND / RULE_TICKS_PER_SECOND
const NORMAL_SCALE := NORMAL_TICKS_PER_SECOND / RULE_TICKS_PER_SECOND
## Placed buildup and special action clocks are independent of production.
const PLACED_BUILDUP_SCALE := 60.0 / RULE_TICKS_PER_SECOND
const KIROV_BOMB_TICKS_PER_SECOND := 30.0

static func production_scale(data: Dictionary) -> float:
	return 1.0 if data.get("production_seconds_native", false) else PRODUCTION_SCALE

static func set_speed(multiplier: float = 1.0) -> void:
	GM.fast_forward = clampf(multiplier, 0.25, 3.0)
	Engine.time_scale = NORMAL_SCALE * GM.fast_forward

static func leave_battle() -> void:
	GM.fast_forward = 1.0
	Engine.time_scale = 1.0

static func real_seconds(rule_seconds: float) -> float:
	return maxf(0.0, rule_seconds) / (NORMAL_SCALE * GM.fast_forward)

static func production_real_seconds(rule_seconds: float, data: Dictionary = {}) -> float:
	return real_seconds(rule_seconds) / production_scale(data)

static func control_delta(scaled_delta: float) -> float:
	return scaled_delta / maxf(0.001, Engine.time_scale)
