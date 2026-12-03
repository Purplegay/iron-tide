extends RefCounted
class_name BattleClock
## Saved seconds stay on the 15-tick data basis; Yuri speed 4 advances 30 rule ticks per wall second.
## Rendering FPS is independent; stored progress and prices keep their existing units.
const RULE_TICKS_PER_SECOND := 15.0
const NORMAL_TICKS_PER_SECOND := 30.0
## Classic production uses one 60-tick equivalent relative to wall time (Conscript 1.05s, War Factory 21s); this does not change physics Hz.
const PRODUCTION_TICKS_PER_SECOND := 60.0
const NORMAL_SCALE := NORMAL_TICKS_PER_SECOND / RULE_TICKS_PER_SECOND
const PRODUCTION_SCALE := PRODUCTION_TICKS_PER_SECOND / NORMAL_TICKS_PER_SECOND
## Placed buildup and special action clocks are independent of production.
const PLACED_BUILDUP_SCALE := 60.0 / NORMAL_TICKS_PER_SECOND
const KIROV_BOMB_TICKS_PER_SECOND := 30.0

static func native_seconds_speed(data: Dictionary) -> bool:
	return not bool(data.get("ra2", false)) or bool(data.get("ra3_native", false)) or bool(data.get("production_seconds_native", false)) or str(data.get("id", "")) == "YURIKO"

## Native-seconds combat, ability, turn, and 3D animation clock (RA3, Yuriko, C&C4).
## At 1x battle speed (Engine.time_scale = NORMAL_SCALE), simulation and visual deltas
## divide by NORMAL_SCALE to keep native 1x wall pacing while scaling with GM.fast_forward.
static func native_seconds_clock(data: Dictionary) -> bool:
	return bool(data.get("ra3_native", false)) or bool(data.get("production_seconds_native", false)) or str(data.get("id", "")) == "YURIKO" or data.has("cnc4_model")

static func native_delta(scaled_delta: float) -> float:
	return scaled_delta / NORMAL_SCALE

## Visual/3D _process(delta) helper: divides by NORMAL_SCALE inside battle while remaining
## 1.0x in menus/showcases (where Engine.time_scale == 1.0 and GM.fast_forward == 1.0).
static func native_visual_delta(scaled_delta: float) -> float:
	var base_scale := Engine.time_scale / maxf(0.001, GM.fast_forward)
	return scaled_delta / maxf(1.0, base_scale)

static func native_real_seconds(native_seconds: float) -> float:
	return maxf(0.0, native_seconds) / maxf(0.001, GM.fast_forward)

static func authored_speed(data: Dictionary, speed: float) -> float:
	return speed / NORMAL_SCALE if native_seconds_speed(data) else speed

static func production_scale(data: Dictionary) -> float:
	return (1.0 / NORMAL_SCALE) if data.get("production_seconds_native", false) else PRODUCTION_SCALE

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

## Campaign briefings, speech spacing, and cinematic cues must advance in wall-clock
## seconds via `media_delta(delta)` so any future `NORMAL_SCALE` or player speed change
## (0.25x..3.0x or live speed switching) never compresses or stacks audio/guidance.
static func media_delta(scaled_delta: float) -> float:
	return control_delta(scaled_delta)
