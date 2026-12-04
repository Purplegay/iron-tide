extends Node2D
## Derived presentation only. HP, repair charges and saved state belong to Building.
const ROOT := "res://assets/ra2/ui/repair_animation/"
static var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "source.json"))
static var textures: Array[Texture2D] = []
const FRAME_SECONDS := 0.16
static var uprising_frames: Array[Texture2D] = []
var retail := false
var building
var elapsed := 0.0

func bind(actor) -> void:
	building = actor
	name = "RepairIndicator"
	z_as_relative = false
	z_index = DepthLayers.WORLD_HUD + 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	retail = actor.building_id.begins_with("R3") or preload("res://scripts/render/native_assets.gd").is_ra3(actor.data)
	if retail:
		if uprising_frames.is_empty():
			var sheet: Texture2D = load("res://assets/ra3/targeting/repair.png")
			for i in 10:
				var tex := AtlasTexture.new()
				tex.atlas = sheet
				tex.region = Rect2(i*sheet.get_width()/10.0,0,sheet.get_width()/10.0,sheet.get_height())
				uprising_frames.append(tex)
		return
	if textures.is_empty():
		for row in metadata.frames: textures.append(load(ROOT + row.file))

func active() -> bool:
	return is_instance_valid(building) and building.repairing and building.side == "ally" and AlliedAbilities.alive(building) \
		and building.hp < building.max_hp and not building.under_construction \
		and building._buildup_play < 0.0 and (AlliedAbilities._frozen_candidates.is_empty() or not AlliedAbilities.frozen(building))

func advance(delta: float) -> void:
	visible = active()
	if not visible:
		elapsed = 0.0
		return
	var world = building.battle
	if not building.repair_waiting_funds and world != null and not world.paused and not world.ended and not get_tree().paused:
		elapsed = fposmod(elapsed + maxf(0.0, delta), 1.0 if retail else FRAME_SECONDS * textures.size())
	queue_redraw()

func frame_index() -> int:
	if retail: return int(elapsed*10.0)%10
	return int(elapsed / FRAME_SECONDS) % textures.size()

func screen_origin() -> Vector2:
	# Project the exact same upright point used by Building.draw_hp_bar.
	var overlay: Node2D = building.battle.hp_overlay
	var upright := Transform2D(Iso.eff_angle(), Iso.up(), 0.0, Vector2.ZERO)
	var hp_anchor := Iso.dir(building.global_position) + Vector2(0, -building.radius * 2.9)
	var point := overlay.get_global_transform_with_canvas() * (upright * hp_anchor)
	return (point + Vector2(-20.0, -40.0)).round()

func _draw() -> void:
	if not active(): return
	var frame := frame_index()
	var at := screen_origin()
	draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
	if retail:
		draw_texture(uprising_frames[frame],at+Vector2(20,20)-uprising_frames[frame].get_size()*0.5)
	else:
		var offset: Array = metadata.frames[frame].offset
		draw_texture(textures[frame], at + Vector2(float(offset[0]) - 12.0, float(offset[1]) - 7.0))
	if building.repair_waiting_funds:
		draw_string(ThemeDB.fallback_font, at + Vector2(43, 22), "等待资金", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.82, 0.3))
	draw_set_transform_matrix(Transform2D.IDENTITY)
