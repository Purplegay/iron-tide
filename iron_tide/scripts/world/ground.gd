extends Node2D
class_name Ground
## Terrain appearance uses the same world coordinates as placement and navigation.

const TERRAIN := preload("res://shaders/coastal_ground.gdshader")
const Backdrop3D := preload("res://scripts/world/ra3_skirmish_backdrop_3d.gd")
var native_id := ""
var broken_bridges: Array = []
var bridge_art = preload("res://scripts/world/native_bridge_art.gd").new()
var map_size := 2400.0
var grid_step := 80.0
var show_grid := false
var grid_alpha := 0.045
var _surface := Polygon2D.new()
var backdrop_3d
var overpass

func _ready() -> void:
	var surface_material := ShaderMaterial.new()
	surface_material.shader = TERRAIN
	for channel in ["grass", "soil", "gravel", "grass_normal", "soil_normal", "gravel_normal"]:
		surface_material.set_shader_parameter(channel, load("res://assets/ra3/terrain/%s.png" % channel))
	_surface.material = surface_material
	if not native_id.is_empty():
		_surface.material=null
		_surface.texture=load(AssetIO.resolve_texture_path("res://assets/maps/yr/%s_terrain.png"%native_id))
		if native_id=="yr_sov01":modulate=Color(0.704,0.704,0.704)
		if native_id=="yr_all02umd":
			# The map bake uses palette RGB without lighting. Apply the flat map's
			# daylight here so terrain and replacement bridge tiles share the tint.
			var light:Dictionary=GameData.raw_docs["hollywood_combat.json"].daylight
			var intensity:float=light.ambient+light.ground
			modulate=Color(light.red*intensity,light.green*intensity,light.blue*intensity)
		var maps := preload("res://scripts/world/native_maps.gd")
		if not maps.data(native_id).bridges.is_empty():
			bridge_art.prepare(native_id)
		if native_id in maps.OVERPASS_IDS:
			_surface.texture = load("res://assets/maps/yr/%s_bridge_ground.png" % native_id)
			overpass = preload("res://scripts/world/hollywood_overpass.gd").new() if native_id == "yr_all02umd" else preload("res://scripts/world/hills_overpass.gd").new()
			overpass.setup(bridge_art)
			add_child(overpass)
			if not maps.data(native_id).low_bridge_cells.is_empty():
				bridge_art.rebuild(native_id, broken_bridges, true)
	if get_parent() is Battle:
		get_parent()._overpass = overpass
	_surface.show_behind_parent = true
	# When the full perspective 3D world stage (Ra3World3DStage) handles this map,
	# skip legacy orthographic Backdrop3D to avoid duplicate meshes and multi-viewport GL shadows.
	var use_persp_stage := not native_id.is_empty() and Ra3World3DStage.has_3d_map(native_id) and DisplayServer.get_name() != "headless"
	if not use_persp_stage and not native_id.is_empty() and Backdrop3D.has_3d_map(native_id) and DisplayServer.get_name() != "headless":
		var b3d = Backdrop3D.new()
		b3d.name = "Ra3SkirmishBackdrop3D"
		b3d.show_behind_parent = true
		add_child(b3d)
		if b3d.setup(native_id, map_size):
			backdrop_3d = b3d
			_surface.visible = false
		else:
			b3d.queue_free()
	add_child(_surface)
	setup(map_size)

func setup(size: float) -> void:
	map_size = size
	_surface.polygon = PackedVector2Array([Vector2.ZERO, Vector2(size, 0), Vector2(size, size), Vector2(0, size)])
	if _surface.texture!=null:
		var extent:Vector2=_surface.texture.get_size()
		_surface.uv=PackedVector2Array([Vector2.ZERO,Vector2(extent.x,0),extent,Vector2(0,extent.y)])
	if backdrop_3d != null:
		backdrop_3d.map_center_2d = Vector2(size * 0.5, size * 0.5)
		backdrop_3d.sync_camera()
	queue_redraw()

func set_broken_bridges(broken: Array) -> void:
	broken_bridges = broken.duplicate()
	if overpass != null:
		overpass.refresh(broken_bridges)
		var maps := preload("res://scripts/world/native_maps.gd")
		if maps.has(native_id) and not maps.data(native_id).low_bridge_cells.is_empty():
			bridge_art.rebuild(native_id, broken_bridges, true)
	else:
		bridge_art.rebuild(native_id, broken_bridges)
	queue_redraw()

func _draw() -> void:
	for patch: Dictionary in bridge_art.patches:
		draw_texture_rect(patch.texture, patch.rect, false)
	if show_grid:
		var k := 0.0
		while k <= map_size:
			draw_line(Vector2(k, 0), Vector2(k, map_size), Color(0.62, 0.82, 1.0, grid_alpha), 1.0)
			draw_line(Vector2(0, k), Vector2(map_size, k), Color(0.62, 0.82, 1.0, grid_alpha), 1.0)
			k += grid_step
	draw_rect(Rect2(0, 0, map_size, map_size), Color(0.35, 0.62, 0.92, 0.42), false, 4.0)
