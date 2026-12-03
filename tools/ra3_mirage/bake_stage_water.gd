extends SceneTree
func _init() -> void:
	for tex in ["FXWake01","FXEmbersHeavy","FXSplash04"]:
		var image := Image.load_from_file(ProjectSettings.globalize_path("res://../refs/ra3-full-condition/converted/textures/Texture_"+tex+".png"))
		assert(image != null)
		image.generate_mipmaps()
		var result := ResourceSaver.save(ImageTexture.create_from_image(image),"res://assets/ra3/t1_soviet/"+tex+".res",ResourceSaver.FLAG_COMPRESS)
		assert(result == OK)
	print("WATER_MEDIA_OK")
	quit()

