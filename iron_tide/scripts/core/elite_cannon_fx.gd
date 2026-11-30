extends Node2D
## Brief local overlay; the stock SHP and projectile are still emitted normally.
const WEAPONS := {
	"MTNK": ["105mmE"], "HTNK": ["120mmE", "YR_SOV_120mmE"], "APOC": ["120mmxE", "YR_SOV_120mmxE"],
	"TNKD": ["SABOTE"], "LTNK": ["YR_HOL_ATGUNE"], "SCHP": ["YR_SOV_160mmE"],
	"DEST": ["155mmE"], "CDEST": ["155mmE"],
}
const LIFE := 0.20
const EMBERS := [Vector2(21, -5), Vector2(28, 2), Vector2(16, 6), Vector2(11, -8)]

var axis := Vector2.RIGHT
var barrel_index := -1
var age := 0.0

static func accepts(unit_id: String, rank: int, weapon_id: String) -> bool:
	return rank >= 2 and WEAPONS.has(unit_id) and weapon_id in WEAPONS[unit_id]

static func heroic_mount(actor, at: Vector2, direction: Vector2, barrel: int) -> void:
	if actor.veteran_level < 3 or actor._ra3_model == null: return
	var world: Battle = actor._battle_world()
	if world != null and world.effects_root != null and (actor.side == "ally" or world.actor_visible_to("ally", actor)):
		spawn(world.effects_root, at, direction, barrel)

static func spawn(host: Node2D, at: Vector2, direction: Vector2, barrel: int) -> void:
	var fx := new()
	fx.position = host.to_local(at)
	fx.axis = direction.normalized()
	fx.barrel_index = barrel
	fx.material = Ra2Fx.additive_material()
	fx.z_as_relative = false
	fx.z_index = DepthLayers.FX + 2
	host.add_child(fx)

func _process(delta: float) -> void:
	age += delta
	if age >= LIFE:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	Iso.begin(self)
	var flash := 1.0 - clampf(age / 0.095, 0.0, 1.0)
	if flash > 0.0:
		var side := axis.orthogonal()
		var tip := axis * (17.0 + 12.0 * (1.0 - flash))
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, axis * 4.0 - side * 5.0, tip, axis * 4.0 + side * 5.0]), Color(1.0, 0.43, 0.12, flash * 0.72))
		draw_line(Vector2.ZERO, tip * 0.67, Color(1.0, 0.91, 0.64, flash), 2.8, true)
		draw_circle(Vector2.ZERO, 3.2, Color(1.0, 0.72, 0.31, flash * 0.85), true, -1.0, true)
	var progress := age / LIFE
	var normal := axis.orthogonal()
	for ember: Vector2 in EMBERS:
		var p := (axis * ember.x + normal * ember.y) * (0.32 + progress)
		draw_line(p - axis * (3.0 * (1.0 - progress)), p, Color(1.0, 0.59, 0.23, (1.0 - progress) * 0.8), 1.25, true)
