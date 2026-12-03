extends SceneTree
## Bake linear RG normal slopes, B cavity/wear, A roughness into a mipmapped texture.
const SIZE := 512
const OUTPUT := "res://assets/ra3/hero_vehicles/tex/"
const PROFILES := {"htnk": [3, 2], "mtnk": [4, 2], "ttnk": [3, 3], "tnkd": [4, 3], "orca": [2, 4], "harv": [2, 2], "fv": [3, 4], "sentinel": [5, 4], "ember": [6, 3], "boris": [5, 3], "sparkcore": [4, 5], "tanya": [6, 4]}

func _initialize() -> void:
	for key in OS.get_cmdline_user_args():
		if not PROFILES.has(key) or _bake(key) != OK:
			quit(1)
			return
	quit()

func _bake(key: String) -> Error:
	var grid: Array = PROFILES[key]
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RF)
	var packed := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	for y in SIZE:
		var grain := rng.randf_range(-0.045, 0.045)
		for x in SIZE:
			var p := Vector2(x, y) / SIZE * Vector2(grid[0], grid[1])
			p.x += 0.5 * float(int(p.y) % 2) if int(grid[1]) % 2 == 0 else 0.0
			var q := (p - p.floor() - Vector2(0.5, 0.5)).abs()
			var edge := minf(0.5 - q.x, 0.5 - q.y)
			var bolt := (q - Vector2(0.42, 0.40)).length()
			var plate := smoothstep(0.006, 0.041, edge)
			var stud := 1.0 - smoothstep(0.016, 0.034, bolt)
			var groove := 1.0 - smoothstep(0.003, 0.012, absf(bolt - 0.036))
			var lip := 1.0 - smoothstep(0.002, 0.014, absf(edge - 0.04))
			var wear := lip * rng.randf_range(0.3, 1.0) + stud
			var noise := rng.randf_range(-0.012, 0.012)
			height.set_pixel(x, y, Color(0.55 * plate + stud * 0.36 - groove * 0.18 + noise + grain * 0.16, 0, 0))
			packed.set_pixel(x, y, Color(0, 0, 0.12 + 0.38 * plate + wear * 0.32 - groove * 0.26, 0.54 + grain + noise - wear * 0.3))
	for y in SIZE:
		for x in SIZE:
			var dx := height.get_pixel((x + 1) % SIZE, y).r - height.get_pixel(posmod(x - 1, SIZE), y).r
			var dy := height.get_pixel(x, (y + 1) % SIZE).r - height.get_pixel(x, posmod(y - 1, SIZE)).r
			var n := Vector3(-dx * 2.4, -dy * 2.4, 1.0).normalized()
			var data := packed.get_pixel(x, y)
			packed.set_pixel(x, y, Color(0.5 + 0.5 * n.x, 0.5 + 0.5 * n.y, data.b, data.a))
	packed.generate_mipmaps()
	print("HERO_SURFACE ", key)
	return ResourceSaver.save(ImageTexture.create_from_image(packed), OUTPUT + key + "_surface.res", ResourceSaver.FLAG_COMPRESS)

