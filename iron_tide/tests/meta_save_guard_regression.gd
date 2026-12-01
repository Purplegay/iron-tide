extends Node

const MetaScript = preload("res://scripts/autoload/meta_progress.gd")

func _ready() -> void:
	call_deferred("_run")

func _fail(msg: String) -> void:
	push_error("META_SAVE_GUARD_FAIL: " + msg)
	get_tree().quit(1)

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)

func _run() -> void:
	# 1. Production userdata dir detection (must flag real prod dir and allow isolated dirs)
	if OS.get_name() == "Windows":
		var hd := OS.get_environment("HOMEDRIVE")
		var hp := OS.get_environment("HOMEPATH")
		if not hd.is_empty() and not hp.is_empty():
			var real_dir := (hd + hp).path_join("AppData/Roaming/Godot/app_userdata/Iron Tide RTS")
			_check(MetaScript._is_production_userdata_dir(real_dir), "real Windows prod dir must be detected")
			_check(MetaScript._is_production_userdata_dir(real_dir.to_upper()), "case-insensitive Windows prod dir must be detected")
		_check(not MetaScript._is_production_userdata_dir("C:/Users/admin/IronTide/.validation/run1/Godot/app_userdata/Iron Tide RTS"), ".validation dir must be allowed")
		_check(not MetaScript._is_production_userdata_dir("C:/Users/admin/AppData/Local/Temp/iso1/Godot/app_userdata/Iron Tide RTS"), "Temp dir must be allowed")
		_check(not MetaScript._is_production_userdata_dir("C:/Users/admin/AppData/Roaming/Godot/app_userdata/CodexIronTideValidation-Test"), "override project name dir must be allowed")
	_check(MetaProgress._is_headless_or_test_process(), "headless regression must be recognized as headless/test process")
	_check(not MetaProgress._should_block_real_save_write(), "isolated test process must not be blocked")

	# 2. If IRON_RESTORED_META is given, verify full restored profile loads cleanly
	var restored_path := OS.get_environment("IRON_RESTORED_META")
	if not restored_path.is_empty():
		var src := FileAccess.open(restored_path, FileAccess.READ)
		_check(src != null, "unable to read IRON_RESTORED_META: " + restored_path)
		var txt := src.get_as_text()
		src.close()
		var dst := FileAccess.open(MetaProgress.SAVE_PATH, FileAccess.WRITE)
		_check(dst != null, "unable to seed isolated SAVE_PATH")
		dst.store_string(txt)
		dst.close()
		MetaProgress.load_save()
		_check(MetaProgress.commander_alias == "郝励侑", "restored alias mismatch: " + MetaProgress.commander_alias)
		_check(MetaProgress.current_tier == "t4", "restored tier mismatch: " + MetaProgress.current_tier)
		_check(MetaProgress.unlocked_technologies.size() >= 39, "restored techs mismatch")
		_check(MetaProgress.unlocked_skills.size() >= 90, "restored skills mismatch")
		_check(MetaProgress.campaign_cg.size() >= 19, "restored cg mismatch")
		_check(MetaProgress.settled_matches.size() >= 703, "restored settled_matches mismatch: %d" % MetaProgress.settled_matches.size())
		_check(MetaProgress.yuri_refit_unlocked, "restored yuri_refit_unlocked should be true")
		var er: Dictionary = MetaProgress.academy.get("expedition_research", {})
		_check(int(er.get("factory", 0)) == 10 and int(er.get("intel", 0)) == 10 and int(er.get("supply", 0)) == 10, "restored expedition_research mismatch")
		_check(MetaProgress.hero_story_archive.has("ARND"), "restored ARND hero story missing")
		_check(MetaProgress.contact_transcripts.has("elias") and MetaProgress.contact_transcripts.has("ines"), "restored contacts missing")

	# 3. Rolling .bak creation + corrupted main save fallback
	MetaProgress.reset_save()
	MetaProgress.commander_alias = "GUARD_ALPHA"
	MetaProgress.currency["credits"] = 12345.0
	_check(MetaProgress.save(), "first save must succeed")
	MetaProgress.commander_alias = "GUARD_BETA"
	MetaProgress.currency["credits"] = 67890.0
	_check(MetaProgress.save(), "second save must succeed")
	_check(FileAccess.file_exists(MetaProgress.SAVE_BACKUP_PATH), ".bak must be created on overwrite")
	var bak_dict := MetaProgress._read_save_dict(MetaProgress.SAVE_BACKUP_PATH)
	_check(str(bak_dict.get("commander_alias", "")) == "GUARD_ALPHA", ".bak must preserve previous valid save")

	# Corrupt main save and verify load_save falls back to .bak
	var bad := FileAccess.open(MetaProgress.SAVE_PATH, FileAccess.WRITE)
	bad.store_string("{corrupted_json")
	bad.close()
	MetaProgress.commander_alias = ""
	MetaProgress.currency["credits"] = 0.0
	MetaProgress.load_save()
	_check(MetaProgress.commander_alias == "GUARD_ALPHA", "load_save must recover from .bak when main save is corrupted")
	_check(is_equal_approx(MetaProgress.balance("credits"), 12345.0), "recovered credits mismatch")

	# 4. reset_save() must preserve pre_reset.bak before wiping
	MetaProgress.commander_alias = "BEFORE_RESET"
	MetaProgress.currency["credits"] = 55555.0
	_check(MetaProgress.save(), "save before reset must succeed")
	MetaProgress.reset_save()
	_check(FileAccess.file_exists(MetaProgress.PRE_RESET_BACKUP_PATH), "pre_reset.bak must be created on reset_save")
	var pre_dict := MetaProgress._read_save_dict(MetaProgress.PRE_RESET_BACKUP_PATH)
	_check(str(pre_dict.get("commander_alias", "")) == "BEFORE_RESET", "pre_reset.bak must hold pre-reset state")
	_check(MetaProgress.commander_alias == "", "reset_save must clear in-memory alias")

	print("META_SAVE_GUARD_REGRESSION_PASS")
	get_tree().quit(0)
