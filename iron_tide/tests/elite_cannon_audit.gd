extends "res://tests/base_recovery_regression.gd"

func _ready() -> void:
	output_dir = OS.get_environment("IRON_TIDE_REPORT_DIR")
	if output_dir.is_empty() or not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	var rows := []
	for mode in [MatchRules.RA2, MatchRules.EXTENDED]:
		start(mode)
		for id in GameData.unit_index:
			var row: Dictionary = GameData.unit_index[id]
			var weapons := []
			for key in ["weapon", "elite_weapon", "deployed_weapon", "elite_deployed_weapon", "anti_air_weapon", "elite_anti_air_weapon"]:
				if row.has(key):
					var w: Dictionary = row[key]
					weapons.append([key, w.get("name", ""), w.get("ra2_weapon_id", ""), w.get("ra2_projectile", "")])
			if weapons.is_empty(): continue
			var info := {"mode": mode, "id": id, "name": row.get("name", ""), "catalog": weapons}
			if id in ["MTNK","HTNK","APOC","TNKD","LTNK","ROBO","SCHP","HARV","SMIN","DEST","CDEST","HOWI","R3APOC","R3REAPER","R3MIRAGE","R3FUTURE","R3HARBINGER"]:
				var actor: Unit = battle.spawn_unit(id,"ally",Vector2(1200,1200))
				if actor != null:
					info.trainable = actor.can_gain_veterancy()
					info.art = [actor._ra2_tur.get("facings",0), actor._weapon_art.get("muzzles",[]).size(), actor._weapon_art.get("barrel_muzzles",[]).size()]
					actor._grant_veteran(3,false)
					info.rank = actor.veteran_level
					info.active_weapon = actor._active_weapon().get("ra2_weapon_id","")
					info.deployed_weapon = actor.deployed_weapon().get("ra2_weapon_id","")
			rows.append(info)
		await finish()
	FileAccess.open(output_dir.path_join("catalog.json"),FileAccess.WRITE).store_string(JSON.stringify(rows,"  "))
	get_tree().quit()
