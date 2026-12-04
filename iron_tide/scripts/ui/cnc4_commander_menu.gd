extends MenuButton
const Commander = preload("res://scripts/rules/cnc4_commander.gd")
const Catalog = preload("res://scripts/rules/cnc4_commander_catalog.gd")
var battle = null

func _ready() -> void:
	text = "GDI 指挥官授权" if battle == null else "单位研发"
	icon = Catalog.class_icon("ALL") if battle == null else Catalog.load_icon("res://assets/cnc4/gdi/ui/tech_t2.png")
	expand_icon = true
	add_theme_constant_override("icon_max_width", 20)
	get_popup().about_to_popup.connect(_populate)
	get_popup().id_pressed.connect(_choose)

func _populate() -> void:
	var menu := get_popup()
	menu.clear()
	var level := Commander.level("GDI")
	var account: Dictionary = MetaProgress.cnc4_commander.get("GDI", {})
	menu.add_separator("GDI 指挥官 Lv.%d · %d XP" % [level, int(account.get("xp", 0))])
	var data := Commander.rules()
	var kind := "" if battle == null else Commander.class_key(battle)
	var entries: Array[Dictionary] = []
	for eid: String in data.entitlements:
		var row: Dictionary = data.entitlements[eid]
		if row.faction != "GDI": continue
		if battle != null:
			if row["class"] != kind or row.kind != "Upgrade" or row.asset in ["Upgrade_Tech_Up_Rank0", "Upgrade_Tech_Up_Rank1", "Upgrade_Tech_Up_Rank2"]: continue
			if not Commander.installed_upgrade(row.asset): continue
			entries.append({
				"eid": eid,
				"row": row,
				"tier": Catalog.upgrade_tier(str(row.asset)),
				"level": int(row.level),
				"slot": Catalog.slot_rank(row),
			})
		else:
			entries.append({
				"eid": eid,
				"row": row,
				"cat": Catalog.category(row),
				"playable": Catalog.is_playable(row),
				"active": Commander.owned(eid),
				"level": int(row.level),
			})

	if battle != null:
		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a.tier) != int(b.tier):
				return int(a.tier) < int(b.tier)
			if int(a.level) != int(b.level):
				return int(a.level) < int(b.level)
			if int(a.slot) != int(b.slot):
				return int(a.slot) < int(b.slot)
			return str(a.eid) < str(b.eid))
		var tier_titles := {1: "T1 基础研发", 2: "T2 科技研发", 3: "T3 终极研发"}
		var last_tier := 0
		for item in entries:
			var t := int(item.tier)
			if t != last_tier:
				menu.add_separator(str(tier_titles.get(t, "T%d 科技研发" % t)))
				last_tier = t
			var eid := str(item.eid)
			var row: Dictionary = item.row
			var name_text := Catalog.display_name(row)
			var item_icon := Catalog.icon_texture(row)
			var reason := Commander.upgrade_reason(battle, "ally", row.asset)
			var cost := int(data.upgrades.get(row.asset, {}).get("points", 0))
			var label := "%s · %d 升级点%s" % [name_text, cost, "" if reason.is_empty() else " · " + reason]
			if item_icon != null:
				menu.add_icon_item(item_icon, label)
			else:
				menu.add_item(label)
			var idx := menu.item_count - 1
			menu.set_item_icon_max_width(idx, 24)
			menu.set_item_disabled(idx, not reason.is_empty())
			menu.set_item_metadata(idx, eid)
	else:
		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return Catalog.compare_entitlements(a, b))
		for item in entries:
			var eid := str(item.eid)
			var row: Dictionary = item.row
			var name_text := Catalog.display_name(row)
			var item_icon := Catalog.icon_texture(row)
			var active := bool(item.active)
			var cls: String = Catalog.CLASS_NAMES.get(row["class"], row["class"])
			var label := "Lv.%d %s · %s · %s" % [int(row.level), cls, name_text, "已自动激活" if active else "未解锁（需 Lv.%d）" % int(row.level)]
			if item_icon != null:
				menu.add_icon_item(item_icon, label)
			else:
				menu.add_item(label)
			var idx := menu.item_count - 1
			menu.set_item_icon_max_width(idx, 24)
			menu.set_item_disabled(idx, true)
			menu.set_item_metadata(idx, eid)

func _choose(id: int) -> void:
	if battle == null: return
	var index := get_popup().get_item_index(id)
	if index < 0: return
	var eid := str(get_popup().get_item_metadata(index))
	Commander.research(battle, "ally", str(Commander.rules().entitlements[eid].asset))
