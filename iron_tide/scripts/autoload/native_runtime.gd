extends Node
## Runtime loader for IronTideNative C++20 GDExtension.
## Works with or without .godot/extension_list.cfg (including isolated soak & exported builds)
## and gracefully falls back to GDScript (api == null) if unavailable on another platform.

const EXT_PATH := "res://scripts/native/irontide_native.gdextension"

static var api: Object = null
static var _loaded := false

static func ensure() -> Object:
	if _loaded:
		return api
	_loaded = true
	if OS.get_environment("IRON_DISABLE_NATIVE_CPP") == "1":
		return null
	if not ClassDB.class_exists(&"IronTideNative"):
		if ResourceLoader.exists(EXT_PATH) or FileAccess.file_exists(EXT_PATH):
			GDExtensionManager.load_extension(EXT_PATH)
	if ClassDB.class_exists(&"IronTideNative"):
		api = ClassDB.instantiate(&"IronTideNative")
	return api

func _init() -> void:
	ensure()

func _exit_tree() -> void:
	if api != null and is_instance_valid(api):
		api.free()
		api = null
		_loaded = false
