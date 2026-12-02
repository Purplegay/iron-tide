extends RefCounted
## Soviet Mission 02: Operation Deja Vu (SOV02SMD) — retail 86 triggers + 81 map AI.

const ID := "yr_deja_vu"
const MAP := "yr_sov02smd"
const Field = preload("res://data/ra2/sov02_field.json")
const Scenery = preload("res://data/ra2/sov02_scenery.json")
const Driver = preload("res://scripts/world/allied_retail_script.gd")
const Places = preload("res://scripts/world/native_maps.gd")
const Film = preload("res://scripts/ui/hollywood_film.gd")
const AI = preload("res://scripts/world/deja_vu_ai.gd")
const CASH_CRATE = preload("res://assets/maps/yr/field_crate.png")
const CrateVolume = preload("res://scripts/world/crate_volume.gd")
const SOLO_CRATE_MONEY := 1500 # Retail SOV02SMD [CrateRules] SoloCrateMoney=1500.

const HOUSE_BY_INDEX := {
	15: "Player House",
	16: "BadGuy1 House",
	17: "BadGuy2 House",
	18: "BadGuy3 House",
	19: "German1 House",
	20: "German2 House",
	21: "German3 House",
	22: "Temp House",
}

const BUILDING_BY_INDEX := {
	2: "GACNST",
	3: "GAPILE",
	10: "NAINDP",
	25: "NACNST",
	27: "GACSPH",
}

const SITE_NAMES := {
	"AMMOCRAT": "弹药箱堆",
	"CAARMY01": "军用帐篷",
	"CAARMY03": "军用通讯车棚",
	"CAARMY04": "军用补给棚",
	"CAEUR04": "欧式民宅",
	"CAEUR1": "欧式小屋",
	"CAEUR2": "欧式农宅",
	"CAFARM01": "农场仓库",
	"CAFARM02": "农庄谷仓",
	"CAFRMB": "黑森林农舍",
	"CAGEFGL": "德军旗帜",
	"CALAB": "爱因斯坦实验室",
	"CAMISC01": "油桶堆",
	"CAMISC02": "油桶",
	"CAMISC03": "杂物堆",
	"CAMISC05": "路障工事",
	"CAMSC11": "雪地箱堆",
	"CAOUTP": "科技前哨站",
	"CAPARS07": "观测塔",
}

const VOICE_TABLE := {
	"Mis_xS2_ZofiaBriefing01": ["xs2so01", "指挥官，我们回到了德国黑森林。先摧毁德军守卫边境的三座前哨站，打开通往内陆的缺口。"],
	"Mis_xS2_ZofiaBriefing02": ["xs2so02", "先遣装甲与步兵已全部就位，立即发动突击，夺取边境控制权！"],
	"Mis_xS2_ZofiaBriefing03": ["xs2so03", "爱因斯坦的实验室与超时空传送仪就在西南山谷中，务必将它们彻底摧毁！"],
	"Mis_xS2_ZofiaBriefing04": ["xs2so04", "盟军主基地就驻扎在黑森林腹地，一旦突破德军防线，基地车增援就会立刻赶到。"],
	"EVA_BattlefieldControlOnline": ["csof120", "战场控制已联机。"],
	"EVA_ReinforcementsHaveArrived": ["csof038", "增援部队已抵达。"],
	"Unit_Sofia_BattleFortress": ["csofu71", "警告：侦测到盟军战斗要塞！它能搭载步兵并在行进中开火，请集中重火力摧毁。"],
	"Unit_Sofia_MirageTank": ["csofu31", "注意，盟军部署了幻影坦克，它们会伪装成树木伏击我们的装甲部队。"],
	"Mis_xS2_ZofiaChronosphere": ["xs2so06", "警告：爱因斯坦已将超时空传送仪交由盟军指挥部接管，请尽快将其摧毁！"],
	"Unit_Sofia_IndustrialPlant": ["csofu86", "工业工厂已建成，所有战车与载具的制造成本将大幅降低。"],
}

const TEXT_TABLE := {
	"MISSION:Sov2Obj1": "目标 1：摧毁守卫德国边境的三座前哨站。",
	"MISSION:Sov2Obj2": "目标 2：摧毁爱因斯坦实验室与超时空传送仪。",
}

const VOICE_GROUP := &"deja_vu_voice"

class DejaVuVoiceController extends Node:
	var world
	var player: AudioStreamPlayer
	var queue: Array[Dictionary] = []
	var current_key := ""
	var current_is_briefing := false

	func _ready() -> void:
		player = AudioStreamPlayer.new()
		player.name = "Player"
		player.bus = "Master"
		player.volume_db = Ra2Sfx.EVA_VOLUME_DB
		player.add_to_group(VOICE_GROUP)
		player.finished.connect(_on_finished)
		add_child(player)

	func _exit_tree() -> void:
		queue.clear()
		current_key = ""
		if is_instance_valid(player):
			player.stop()
			player.remove_from_group(VOICE_GROUP)
		if is_instance_valid(Ra2Sfx):
			Ra2Sfx.call_deferred("sync_eva_hold")

	func _cg_active() -> bool:
		var tree := get_tree()
		return tree != null and tree.has_group(&"hollywood_cg_audio")

	func enqueue(eva_key: String, stream: AudioStream, subtitle: String, is_briefing: bool) -> void:
		if current_key == eva_key and is_instance_valid(player) and player.playing:
			return
		if not queue.is_empty() and str(queue[queue.size() - 1].get("key", "")) == eva_key:
			return
		queue.append({
			"key": eva_key,
			"stream": stream,
			"subtitle": subtitle,
			"briefing": is_briefing,
		})
		_try_start_next()

	func _try_start_next() -> void:
		if not is_instance_valid(player): return
		if player.playing or _cg_active(): return
		while not queue.is_empty():
			var item: Dictionary = queue.pop_front()
			current_key = str(item.get("key", ""))
			current_is_briefing = bool(item.get("briefing", false))
			var subtitle: String = str(item.get("subtitle", ""))
			if is_instance_valid(world) and not subtitle.is_empty():
				if current_is_briefing:
					world.DejaVu._clear_radio(world)
				world.DejaVu.note(world, subtitle)
			var stream: AudioStream = item.get("stream")
			if stream != null:
				player.stream = stream
				player.volume_db = Ra2Sfx.EVA_VOLUME_DB
				player.play()
				Ra2Sfx.sync_eva_hold()
				return
			current_key = ""
			current_is_briefing = false
		Ra2Sfx.sync_eva_hold()

	func _on_finished() -> void:
		current_key = ""
		current_is_briefing = false
		if is_instance_valid(player):
			player.stream = null
		_try_start_next()

	func _process(_dt: float) -> void:
		if not queue.is_empty() and is_instance_valid(player) and not player.playing and not _cg_active():
			_try_start_next()

	func clear_all() -> void:
		queue.clear()
		current_key = ""
		current_is_briefing = false
		if is_instance_valid(player):
			player.stop()
			player.stream = null
		Ra2Sfx.sync_eva_hold()

static func _voice_controller(world) -> DejaVuVoiceController:
	var ctrl := world.get_node_or_null("DejaVuVoice") as DejaVuVoiceController
	if ctrl != null and is_instance_valid(ctrl) and not ctrl.is_queued_for_deletion():
		return ctrl
	ctrl = DejaVuVoiceController.new()
	ctrl.name = "DejaVuVoice"
	ctrl.world = world
	world.add_child(ctrl)
	return ctrl

static func _clear_radio(world) -> void:
	if world.hud == null or not is_instance_valid(world.hud.field_radio): return
	var radio = world.hud.field_radio
	radio.waiting.clear()
	if radio._playback != null:
		radio._playback.kill()
		radio._playback = null
	radio.hide()

static func position(u: float, v: float) -> Vector2:
	return Vector2(u, v) * Places.CELL

static func note(world, text: String) -> void:
	if world.hud != null:
		if world.hud.has_method("show_voice_transmission"):
			world.hud.show_voice_transmission("索菲亚副官", text, "")
		else:
			world.hud.show_field_transmission("索菲亚副官", text, "")

static func _play_voice(world, eva_key: String) -> float:
	var row: Array = VOICE_TABLE.get(eva_key, [])
	if row.is_empty(): return 0.0
	var stem: String = row[0]
	var subtitle: String = row[1]
	var path := "res://assets/ra2/sfx/sov02/%s.wav" % stem
	var stream: AudioStream = null
	var length := 3.0
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
		if stream != null:
			length = stream.get_length()
	var s: Dictionary = world.allied_state.get("deja_vu", {})
	var is_briefing := not bool(s.get("briefing_done", false))
	_voice_controller(world).enqueue(eva_key, stream, subtitle, is_briefing)
	return length

static func setup(world) -> void:
	_mount_scenery(world)
	if not BattleSaves.pending.is_empty():
		Callable(world.DejaVu, "_recover_after_load").bind(world).call_deferred()
		return
	var d := Driver.new()
	var diff := clampi(int(BattleRequest.skirmish_config.get("difficulty", 1)), 0, 2)
	d.start(MAP, diff)
	world.allied_state.deja_vu = {
		"script": d.snapshot(),
		"elapsed": 0.0,
		"media_stage": 1,
		"briefing_locked": false,
		"briefing_step": 0,
		"briefing_wait": 0.0,
		"briefing_done": false,
		"production_on": {},
		"ai_auto_on": {},
		"hostile": {},
		"crates": [],
		"ai_orders": {},
		"ai_dispatched_rules": {},
		"team_serial": 0,
		"ai_wait": 5.0,
		"obj_stage": 1,
		"refinery_owner": "neutral",
		"flash_targets": [],
		"voice_log": [],
	}
	_populate_field(world)
	world.CampaignEconomy.ensure(world)
	world.center_on(AI.waypoint(world, 98))
	if world.fog != null: world.fog.rebuild()
	resume_media(world)

static func _mount_scenery(world) -> void:
	if world.get_node_or_null("DejaVuScenery") != null: return
	var scenery := Node2D.new()
	scenery.name = "DejaVuScenery"
	world.add_child(scenery)
	var textures := {}
	for row in Scenery.data.props:
		var id: String = row[0]
		if id.begins_with("TIBTRE"): continue
		if not textures.has(id):
			var p := "res://assets/maps/yr/sov02/%s.png" % id
			if not ResourceLoader.exists(p): continue
			textures[id] = load(p)
		var sprite := Sprite2D.new()
		sprite.texture = textures[id]
		sprite.position = position(float(row[1]), float(row[2]))
		sprite.offset.y = -sprite.texture.get_height() * 0.5
		sprite.transform = Transform2D(Iso.eff_angle(), Iso.up() * 1.30, 0, sprite.position)
		sprite.z_index = DepthLayers.entity_z(sprite.position, world.map_size)
		scenery.add_child(sprite)

static func _recover_after_load(world) -> void:
	_mount_scenery(world)
	if not world.allied_state.has("deja_vu"): return
	var s: Dictionary = world.allied_state.deja_vu
	_sanitize_loaded_german_sell_triggers(world, s)
	if bool(s.get("briefing_done", false)):
		_mark_briefing_intel(world)
		AI.release_player_teams(world)
		if world.fog != null:
			_forget_dead_outpost_silhouettes(world)
			world.fog.rebuild()
	if int(s.get("media_stage", 0)) != 0:
		resume_media(world)
	elif bool(s.get("briefing_locked", false)) and not bool(s.get("briefing_done", false)):
		_show_briefing_skip_ui(world)

static func _sanitize_loaded_german_sell_triggers(world, s: Dictionary) -> void:
	var sc = s.get("script")
	if not sc is Dictionary: return
	var enabled: Dictionary = sc.get("enabled", {})
	var fired: Dictionary = sc.get("fired", {})
	var now_t := float(sc.get("time", 0.0))
	for row in [
		["German1 House", "043b06cc", "043a9bbc"],
		["German2 House", "0950d82c", "043a98ac"],
		["German3 House", "09517c1c", "0951711c"],
	]:
		if not _house_no_factories(world, row[0]):
			if fired.has(row[1]) or enabled.has(row[2]) or fired.has(row[2]):
				fired.erase(row[1])
				fired.erase(row[2])
				enabled.erase(row[2])
				enabled[row[1]] = now_t

static func _forget_dead_outpost_silhouettes(world) -> void:
	if world.fog == null or world.fog.building_memory == null: return
	var live_pts := {}
	for b in world.buildings:
		if world.actor_alive(b):
			live_pts[b.global_position] = true
	for row in Field.data.structures:
		var house := str(row[1])
		if house not in ["German1 House", "German2 House", "German3 House"]: continue
		var id := str(row[2])
		var at := position(float(row[4]), float(row[5]))
		var def := GameData.get_building(id)
		if not def.is_empty():
			var dims := str(def.get("foundation", "1x1")).to_lower().split("x")
			if dims.size() == 2:
				at += Vector2(1 - int(dims[1]), int(dims[0]) - 1) * Places.CELL * 0.5
		if not live_pts.has(at) and world.fog.building_memory.records.has(at):
			world.fog.building_memory.forget(at)

static func _populate_field(world) -> void:
	var map_data: Dictionary = Places.data(MAP)
	var site_types: Dictionary = map_data.get("site_types", {})
	for row in Field.data.structures:
		var house := str(row[1])
		var id := str(row[2])
		var tag := str(row[7]).to_lower()
		var keep_offedge := (tag != "none" and not tag.is_empty()) or id == "GAREFN" or house in ["BadGuy3 House", "Temp House", "Einstein House"]
		if not bool(row[8]) and not keep_offedge: continue
		var hp_frac := clampf(float(row[3]) / 256.0, 0.05, 1.0)
		var at := position(float(row[4]), float(row[5]))
		var side := "neutral" if house in ["Civilian House", "Temp House"] else ("ally" if house == "Player House" else "enemy")
		var def := GameData.get_building(id)
		var b = null
		if not def.is_empty():
			var dims := str(def.get("foundation", "1x1")).to_lower().split("x")
			if dims.size() == 2:
				at += Vector2(1 - int(dims[1]), int(dims[0]) - 1) * Places.CELL * 0.5
			b = world._place_building(id, side, at, true)
		elif site_types.has(id):
			var src: Dictionary = site_types[id]
			var dims := str(src.get("foundation", "1x1")).to_lower().split("x")
			if dims.size() == 2:
				at += Vector2(1 - int(dims[1]), int(dims[0]) - 1) * Places.CELL * 0.5
			var cdef := {
				"id": id,
				"name": SITE_NAMES.get(id, "黑森林建筑"),
				"faction": "civilian",
				"hp": float(src.get("strength", 400)),
				"armor": "structure",
				"ra2_armor": str(src.get("armor", "wood")),
				"radius": 36.0,
				"sight": float(src.get("sight", 2)) * Places.CELL,
				"foundation": str(src.get("foundation", "1x1")),
				"cost": 0,
				"power": 0,
				"tags": ["civilian"],
				"base_normal": false,
			}
			if id == "CALAB":
				cdef["capturable"] = false
			if id != "CALAB" and str(src.get("canbeoccupied", "no")).to_lower() == "yes":
				cdef.garrison_slots = int(src.get("maxnumberoccupants", 6))
				cdef.fire_ports = preload("res://scripts/world/civilian_sites.gd").HOUSE_PORTS
				cdef.garrison_weapons = GameData.get_building("NABNKR").garrison_weapons
			var building := Building.new()
			building.setup(cdef, side, at, world, true)
			var parent: Node = world if side == "ally" else world.enemy_root
			parent.add_child(building)
			building.z_index = DepthLayers.entity_z(building.depth_anchor(), world.map_size)
			if cdef.has("garrison_slots"):
				building.special.occupants = []
			world.buildings.append(building)
			world._roster_serial += 1
			world.invalidate_building_membership()
			b = building
		if b == null: continue
		b.hp = maxf(1.0, b.max_hp * hp_frac)
		b._buildup_play = -1.0
		b.special.deja_vu_room = house
		if tag != "none" and not tag.is_empty():
			b.special.deja_vu_tag = tag
		if id == "GAREFN" and house == "Civilian House":
			b.special.deja_vu_refinery = true
			b.data = b.data.duplicate(true)
			b.data["capturable"] = true
		if id == "CAOUTP" and house == "Temp House":
			b.data = b.data.duplicate(true)
			b.data["capturable"] = true
		if id == "GACSPH":
			b.special.deja_vu_chronosphere = true
			if house == "Einstein House":
				b.special.deja_vu_chrono_dormant = true
		if id == "CALAB":
			b.special.deja_vu_lab = true
			b.data = b.data.duplicate(true)
			b.data["capturable"] = false
		b.refresh_house_color()
	# Retail wall & sandbag overlays (100 GAWALL + 142 GASAND)
	for ov in Field.data.wall_overlays:
		var u := float(ov[0]) + 0.5
		var v := float(ov[1]) + 0.5
		var wid := str(ov[2])
		var wdef := GameData.get_building(wid)
		if wdef.is_empty(): continue
		var wb = world._place_building(wid, "neutral", position(u, v), true)
		if wb != null:
			wb._buildup_play = -1.0
			wb.special.native_wall_pitch = Places.CELL
			wb.special.allied_first_overlay = true
			wb.special.deja_vu_wall = true
			wb.special.deja_vu_room = "Civilian House"
			wb.refresh_house_color()
			wb.queue_redraw()
	world._refresh_pathing()
	# Preplaced units & infantry
	for list in [Field.data.units, Field.data.infantry]:
		for row in list:
			if not bool(row[9]): continue
			var house := str(row[1])
			var uid := str(row[2])
			var hp_frac := clampf(float(row[3]) / 256.0, 0.05, 1.0)
			var at := position(float(row[4]), float(row[5]))
			var order_str := str(row[7])
			var tag := str(row[8]).to_lower()
			var side := "neutral" if house in ["Civilian House", "Temp House"] else ("ally" if house == "Player House" else "enemy")
			if GameData.get_unit(uid).is_empty(): continue
			var u = world.spawn_unit(uid, side, at)
			if u == null: continue
			u.hp = maxf(1.0, u.max_hp * hp_frac)
			u.special.deja_vu_room = house
			if tag != "none" and not tag.is_empty():
				u.special.deja_vu_tag = tag
			u.refresh_house_color()
			if side == "neutral":
				u.order_stop()
				u.set_fire_stance("defend")
			elif not u.is_harvester:
				u.order_stop()
				u.hold_position = order_str != "Area Guard"
				if not u.hold_position:
					u.special.campaign_area_guard = u.global_position

static func resume_media(world) -> void:
	if not world.allied_state.has("deja_vu"): return
	var s: Dictionary = world.allied_state.deja_vu
	if world.get_node_or_null("HollywoodFilm") != null: return
	if int(s.get("media_stage", 0)) == 1:
		Film.show_clip(world, "S02_F00E", func():
			if not is_instance_valid(world) or not world.allied_state.has("deja_vu"): return
			world.allied_state.deja_vu.media_stage = 0
			world.DejaVu.start_briefing(world))

static func start_briefing(world) -> void:
	var s: Dictionary = world.allied_state.deja_vu
	if bool(s.get("briefing_done", false)): return
	s["briefing_locked"] = true
	s["briefing_step"] = 0
	s["briefing_wait"] = 0.0
	_show_briefing_skip_ui(world)

class BriefingSkipLayer extends CanvasLayer:
	var world
	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE]:
			if is_instance_valid(world) and world.allied_state.has("deja_vu"):
				if bool(world.allied_state.deja_vu.get("briefing_locked", false)):
					get_viewport().set_input_as_handled()
					world.DejaVu.skip_briefing(world)

static func _show_briefing_skip_ui(world) -> void:
	if world.get_node_or_null("DejaVuBriefingBar") != null: return
	var layer := BriefingSkipLayer.new()
	layer.world = world
	layer.name = "DejaVuBriefingBar"
	layer.layer = 45
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var btn := Button.new()
	btn.name = "SkipBriefingButton"
	btn.text = "跳过开场简报 (Space / Esc)"
	btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	btn.offset_left = 24
	btn.offset_right = 280
	btn.offset_top = -124
	btn.offset_bottom = -72
	btn.add_theme_font_size_override("font_size", 17)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.32, 0.08, 0.08, 0.92)
	style.border_color = Color(0.95, 0.78, 0.35, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	btn.pressed.connect(func():
		if is_instance_valid(world): world.DejaVu.skip_briefing(world))
	root.add_child(btn)
	world.add_child(layer)

static func _hide_briefing_skip_ui(world) -> void:
	var bar: Node = world.get_node_or_null("DejaVuBriefingBar")
	if bar != null: bar.queue_free()

static func skip_briefing(world) -> void:
	if not world.allied_state.has("deja_vu"): return
	var s: Dictionary = world.allied_state.deja_vu
	if bool(s.get("briefing_done", false)): return
	var prev := world.get_node_or_null("DejaVuVoice") as DejaVuVoiceController
	if prev != null: prev.clear_all()
	_clear_radio(world)
	var d := _load_driver(s)
	var overrides := {
		"0d4ed32c": 0.0, "06bce16c": 0.0, "088b897c": 0.0, "088aff3c": 0.0,
		"0883e72c": 0.0, "0883f17c": 0.0, "0883fbac": 0.0, "0883e27c": 0.0, "0884076c": 0.0
	}
	var guard := 0
	while not bool(s.get("briefing_done", false)) and guard < 200:
		guard += 1
		var cmd: Dictionary = d.advance(0.0, Callable(world.DejaVu, "_query").bind(world, s), Callable(world.DejaVu, "_briefing_only_gate"), overrides)
		if cmd.is_empty(): break
		_execute_command(world, s, d, cmd, true)
		d.acknowledge(int(cmd.token))
	s["briefing_locked"] = false
	s["briefing_done"] = true
	s["script"] = d.snapshot()
	_mark_briefing_intel(world)
	AI.release_player_teams(world)
	_hide_briefing_skip_ui(world)
	world.center_on(AI.waypoint(world, 98))
	if world.fog != null: world.fog.rebuild()

static func _mark_briefing_intel(world, center: Vector2 = Vector2.INF, radius: float = 480.0) -> void:
	# Retail YR uses shroud (revealed structures stay live & targetable). Keep briefing-revealed
	# German border outposts and key objectives live so they never degrade into unclickable fog ghosts.
	for b in world.buildings:
		if not world.actor_alive(b) or b.side != "enemy": continue
		var room := str(b.special.get("deja_vu_room", ""))
		var is_border_outpost: bool = room in ["German1 House", "German2 House", "German3 House"]
		var is_primary_target: bool = str(b.building_id) in ["CALAB", "GACSPH"]
		if center == Vector2.INF:
			if is_border_outpost or is_primary_target:
				b.special.reed_watch = true
		elif b.global_position.distance_to(center) <= radius:
			b.special.reed_watch = true

static func _briefing_only_gate(row: Dictionary) -> bool:
	return str(row.get("name", "")).begins_with("_Briefing")

static func is_input_locked(world) -> bool:
	if not world.allied_state.has("deja_vu"): return false
	var s: Dictionary = world.allied_state.deja_vu
	return int(s.get("media_stage", 0)) != 0 or bool(s.get("briefing_locked", false))

static func _load_driver(s: Dictionary) -> Driver:
	var d := Driver.new()
	if not d.restore(s.get("script", {})):
		d.start(MAP, clampi(int(BattleRequest.skirmish_config.get("difficulty", 1)), 0, 2))
	return d

static func set_script_local(world, idx: int, value: bool) -> void:
	if not world.allied_state.has("deja_vu"): return
	var s: Dictionary = world.allied_state.deja_vu
	var d := _load_driver(s)
	d.set_local(idx, value)
	s["script"] = d.snapshot()

static func tick(world, delta: float) -> void:
	if world.ended or not world.allied_state.has("deja_vu"): return
	var s: Dictionary = world.allied_state.deja_vu
	if int(s.get("media_stage", 0)) != 0: return
	s["elapsed"] = float(s.get("elapsed", 0.0)) + delta
	_tick_cash_crates(world, s)
	_tick_refinery_watch(world, s)
	_tick_flash_targets(s, delta)
	var d := _load_driver(s)
	var briefing_active := not bool(s.get("briefing_done", false))
	var overrides := {}
	if briefing_active:
		# Real-wall-second briefing timeline aligned to actual Zofia WAV lengths:
		# xs2so01 6.13s (0.4 -> 6.53), xs2so03 10.61s (7.0 -> 17.61),
		# xs2so04 6.69s (18.1 -> 24.79), xs2so02 5.53s (25.3 -> 30.83),
		# csof120 1.80s (31.3 -> 33.10). Driven by BattleClock.control_delta(delta)
		# so 1x / 1.5x / 2x game speeds never compress or stack speech.
		overrides = {
			"06bce16c": 0.4,
			"088b897c": 2.6,
			"088aff3c": 4.8,
			"0883e72c": 7.0,
			"0883f17c": 18.1,
			"0883fbac": 25.3,
			"0884076c": 6.0,
		}
	var driver_dt := BattleClock.media_delta(delta) if briefing_active else delta
	var guard := 0
	while guard < 64:
		guard += 1
		var step_dt := driver_dt if guard == 1 else 0.0
		var cmd: Dictionary = d.advance(step_dt, Callable(world.DejaVu, "_query").bind(world, s), Callable(), overrides)
		if cmd.is_empty(): break
		_execute_command(world, s, d, cmd, false)
		d.acknowledge(int(cmd.token))
	s["script"] = d.snapshot()
	if bool(s.get("briefing_done", false)):
		AI.tick(world, delta)
	else:
		AI._tick_scripted_units(world, delta)

static func _tick_refinery_watch(world, s: Dictionary) -> void:
	# Detect when player engineer captures the neutral refinery
	for b in world.buildings:
		if world.actor_alive(b) and b.special.get("deja_vu_refinery", false):
			if b.side == "ally" and str(s.get("refinery_owner", "neutral")) != "Player House":
				s["refinery_owner"] = "Player House"
			return

static func on_engineer_capture_refinery(world, eng, ref) -> void:
	if not world.allied_state.has("deja_vu") or ref == null or not world.actor_alive(ref): return
	var s: Dictionary = world.allied_state.deja_vu
	var room := str(eng.special.get("deja_vu_room", "BadGuy1 House"))
	ref.side = "enemy"
	ref.special.deja_vu_room = room
	ref.refresh_house_color()
	s["refinery_owner"] = room
	if world.actor_alive(eng): eng.queue_free()

static func deploy_enemy_mcv(world, unit) -> void:
	if unit == null or not world.actor_alive(unit): return
	var room := str(unit.special.get("deja_vu_room", "BadGuy2 House"))
	var at: Vector2 = unit.position
	unit.queue_free()
	var yard = world._place_building("GACNST", "enemy", at, true)
	if yard != null:
		yard._buildup_play = -1.0
		yard.special.deja_vu_room = room
		yard.refresh_house_color()
		set_script_local(world, 3, true) # Local 3: BG2 ConYard Up

static func _tagged_actors(world, trigger_id: String, d: Driver) -> Array:
	var visited := {trigger_id: true}
	var queue := [trigger_id]
	var tag_set := {}
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		var row: Dictionary = d.rows.get(cur, {})
		for t in row.get("tags", []): tag_set[str(t).to_lower()] = true
		var nxt := str(row.get("linked", ""))
		if not nxt.is_empty() and nxt != "<none>" and d.rows.has(nxt) and not visited.has(nxt):
			visited[nxt] = true
			queue.append(nxt)
		for rid in d.rows:
			if str(d.rows[rid].get("linked", "")) == cur and not visited.has(rid):
				visited[rid] = true
				queue.append(rid)
	var out := []
	if tag_set.is_empty(): return out
	for b in world.buildings:
		if not is_instance_valid(b): continue
		if str(b.special.get("deja_vu_tag", "")).to_lower() in tag_set:
			out.append(b)
	for u in world.units:
		if not is_instance_valid(u): continue
		if str(u.special.get("deja_vu_tag", "")).to_lower() in tag_set:
			out.append(u)
	return out

static func _house_buildings_alive(world, room: String) -> int:
	var n := 0
	for b in world.buildings:
		if not world.actor_alive(b): continue
		if room == "Player House":
			if b.side == "ally": n += 1
		elif b.side == "enemy" and str(b.special.get("deja_vu_room", "")) == room:
			n += 1
	return n

static func _house_combat_alive(world, room: String) -> int:
	var n := _house_buildings_alive(world, room)
	for u in world.units:
		if not world.actor_alive(u): continue
		if room == "Player House":
			if u.side == "ally": n += 1
		elif u.side == "enemy" and str(u.special.get("deja_vu_room", "")) == room:
			n += 1
	return n

static func _house_has_building(world, room: String, bid: String) -> bool:
	for b in world.buildings:
		if not world.actor_alive(b) or b.under_construction or b.building_id != bid: continue
		if room == "Player House":
			if b.side == "ally": return true
		elif b.side == "enemy" and str(b.special.get("deja_vu_room", "")) == room:
			return true
	return false

const FACTORY_BUILDING_IDS := [
	"GACNST", "GAPILE", "GAWEAP", "GAAIRC", "AMRADR", "GAYARD",
	"NACNST", "NAHAND", "NAWEAP", "NAYARD",
	"YACNST", "YABRCK", "YAWEAP", "YAYARD",
]

static func _house_no_factories(world, room: String) -> bool:
	for b in world.buildings:
		if not world.actor_alive(b) or b.under_construction: continue
		var match_room: bool = (b.side == "ally") if room == "Player House" else (b.side == "enemy" and str(b.special.get("deja_vu_room", "")) == room)
		if not match_room: continue
		if b.is_hq or not b.buildable.is_empty() or b.building_id in FACTORY_BUILDING_IDS:
			return false
	return true

static func _house_low_power(world, room: String) -> bool:
	var prod := 0.0
	var drain := 0.0
	for b in world.buildings:
		if not world.actor_alive(b) or b.under_construction: continue
		if b.side != "enemy" or str(b.special.get("deja_vu_room", "")) != room: continue
		var p_int: int = int(b.power)
		if p_int > 0:
			prod += float(p_int) if (b.hp >= b.max_hp and b.max_hp >= 1.0) else ceilf(float(p_int) * clampf(b.hp / maxf(1.0, b.max_hp), 0.0, 1.0))
		elif p_int < 0:
			drain += float(-p_int)
	return drain > prod

static func _query(row: Dictionary, event: Array, world, s: Dictionary) -> bool:
	var code := int(event[0])
	var param := int(event[2]) if event.size() > 2 and str(event[2]).is_valid_int() else 0
	var room := AI.canonical_room(str(row.get("house", "")))
	var d := _load_driver(s)
	match code:
		1: # Entered/Captured by House index (refinery reclaim)
			var want_room: String = HOUSE_BY_INDEX.get(param, "")
			return str(s.get("refinery_owner", "neutral")) == want_room
		4: # Discovered by player
			for a in _tagged_actors(world, str(row.id), d):
				if world.actor_alive(a) and world.actor_visible_to("ally", a):
					return true
			return false
		6: # Attacked by anybody
			for a in _tagged_actors(world, str(row.id), d):
				if world.actor_alive(a) and a.hp < a.max_hp - 0.5:
					return true
			return false
		8: # Any event
			return true
		10: # All buildings destroyed for house index
			var h: String = HOUSE_BY_INDEX.get(param, room)
			return _house_buildings_alive(world, h) == 0
		11: # All buildings and units destroyed for house index
			var h: String = HOUSE_BY_INDEX.get(param, room)
			return _house_combat_alive(world, h) == 0
		17: # No factories left for trigger owner house (YR TriggerEvent::NoFactoriesLeft = 0x11)
			return _house_no_factories(world, room)
		19, 32: # Building exists / Built it
			var bid: String = BUILDING_BY_INDEX.get(param, "")
			if bid.is_empty(): return false
			return _house_has_building(world, room, bid)
		30: # Low power of house index
			var h: String = HOUSE_BY_INDEX.get(param, "")
			return _house_low_power(world, h)
		48: # Attached object destroyed
			var actors := _tagged_actors(world, str(row.id), d)
			if actors.is_empty(): return true
			for a in actors:
				if world.actor_alive(a): return false
			return true
		57: # Building does not exist for trigger owner house
			var bid: String = BUILDING_BY_INDEX.get(param, "")
			if bid.is_empty(): return false
			return not _house_has_building(world, room, bid)
		58: # Power full of house index
			var h: String = HOUSE_BY_INDEX.get(param, "")
			return not _house_low_power(world, h)
	return false

static func _execute_command(world, s: Dictionary, d: Driver, cmd: Dictionary, fast_skip: bool) -> void:
	var op := int(cmd.opcode)
	var fields: Array = cmd.fields
	var trig_id := str(cmd.trigger)
	match op:
		1: # Winner is Player
			if not world.ended:
				s["outcome"] = "victory"
				world.end_battle(true)
		2: # Loser is Player
			if not world.ended:
				s["outcome"] = "defeat"
				world.end_battle(false)
		3: # Production Begins for house index
			var h: String = HOUSE_BY_INDEX.get(int(fields[2]), "")
			if not h.is_empty():
				s.production_on[h] = true
		4: # Create Team
			var wp_override := str(fields[7]) if str(fields[7]) != "A" else ""
			AI.create_team(world, str(fields[2]), wp_override)
		5: # Destroy Team (release from script)
			AI.destroy_team(world, str(fields[2]))
		6: # All to Hunt for house index
			var h: String = HOUSE_BY_INDEX.get(int(fields[2]), "")
			for u in AI.room_units(world, h):
				AI._order_hunt_player(world, u)
		7: # Reinforce Team
			AI.spawn_team(world, str(fields[2]))
		9: # All to Sell (FireSale) for house index
			var h: String = HOUSE_BY_INDEX.get(int(fields[2]), "")
			var sold_any := false
			for b in AI.room_buildings(world, h):
				if world.fog != null and world.fog.building_memory != null:
					world.fog.building_memory.forget(b.global_position)
				b.retire_sold()
				world.buildings.erase(b)
				sold_any = true
			if sold_any:
				world._roster_serial += 1
				world.invalidate_building_membership()
				world._refresh_pathing()
				if world.fog != null: world.fog.rebuild()
		11: # Display Text
			var txt: String = TEXT_TABLE.get(str(fields[2]), str(fields[2]))
			Events.emit_message(txt, Color(1.0, 0.88, 0.48))
			if str(fields[2]) == "MISSION:Sov2Obj2":
				s["obj_stage"] = maxi(int(s.get("obj_stage", 1)), 2)
		14: # Change House of attached objects
			var target_room: String = HOUSE_BY_INDEX.get(int(fields[2]), "")
			if not target_room.is_empty():
				var actors := _tagged_actors(world, trig_id, d)
				for a in actors:
					if not world.actor_alive(a): continue
					a.side = "ally" if target_room == "Player House" else ("neutral" if target_room in ["Civilian House", "Temp House"] else "enemy")
					a.special.deja_vu_room = target_room
					if a is Building and a.building_id == "GACSPH" and target_room != "Einstein House":
						a.special.erase("deja_vu_chrono_dormant")
						SupportSystems.join_charge(a)
					a.refresh_house_color()
		17: # Reveal around waypoint
			var wp_num := AI.letter_to_wp(str(fields[7]))
			if wp_num >= 0 and world.fog != null:
				var pt := AI.waypoint(world, wp_num)
				world.fog._reveal("ally", pt, 420.0, 5.0)
				_mark_briefing_intel(world, pt, 460.0)
				if not fast_skip:
					world.fog.rebuild()
		19: # Play Sound
			pass
		21: # Play Speech
			var eva_key := str(fields[2])
			s.voice_log.append(eva_key)
			if not fast_skip:
				_play_voice(world, eva_key)
		32: # Destroy attached object (e.g. BadGuy3 ConYard)
			for a in _tagged_actors(world, trig_id, d):
				if world.actor_alive(a):
					a.receive_hit(99999.0, "explosion", {}, null, "HE")
		38: # Declare War / Hostile
			var h := AI.canonical_room(str(cmd.house))
			s.hostile[h] = true
		46: # Disable User Input (Briefing Start)
			s["briefing_locked"] = true
			if not fast_skip: _show_briefing_skip_ui(world)
		47: # Enable User Input (Briefing Over)
			s["briefing_locked"] = false
			s["briefing_done"] = true
			_mark_briefing_intel(world)
			AI.release_player_teams(world)
			_hide_briefing_skip_ui(world)
			world.center_on(AI.waypoint(world, 98))
			if world.fog != null: world.fog.rebuild()
		55: # Radar Event ping
			var wp_num := AI.letter_to_wp(str(fields[7]))
			if wp_num >= 0 and world.hud != null and world.hud.minimap != null:
				world.hud.minimap.call_deferred("queue_redraw")
		74: # Auto Create Begins (AI Trigger selection enabled for house index)
			var h: String = HOUSE_BY_INDEX.get(int(fields[2]), "")
			if not h.is_empty():
				s.ai_auto_on[h] = true
		99: # Play Sound at Waypoint
			pass
		108: # Create Crate at Waypoint
			var wp_num := AI.letter_to_wp(str(fields[7]))
			if wp_num >= 0:
				var pt := AI.waypoint(world, wp_num)
				s.crates.append({"x": pt.x, "y": pt.y, "kind": int(fields[2]), "taken": false})
		112: # Center Camera on Waypoint
			if not fast_skip:
				var wp_num := AI.letter_to_wp(str(fields[7]))
				if wp_num >= 0:
					world.center_on(AI.waypoint(world, wp_num))
		113: # Cheer
			note(world, "爱因斯坦实验室与超时空传送仪已被彻底摧毁！苏军万岁！")
		114, 115: # Flash Industrial Plant cameo
			if op == 115:
				note(world, "提示：工业工厂（NAINDP）已启用，战车造价降低 25%。")
		116: # Clear waypoint marker
			pass
		131: # Flash building type
			var bid := str(fields[2])
			s.flash_targets.append({"id": bid, "remain": 6.0})

static func _tick_cash_crates(world, s: Dictionary) -> void:
	for crate in s.get("crates", []):
		if bool(crate.get("taken", false)): continue
		var pt := Vector2(float(crate.x), float(crate.y))
		for u in world.units:
			if not world.actor_alive(u) or u.side != "ally" or u.is_air or u.embarked_in != null: continue
			if u.position.distance_to(pt) <= 52.0:
				crate["taken"] = true
				if int(crate.get("kind", 0)) == 1 and u.veteran_level < 2:
					u._grant_veteran(1, true)
					note(world, "拾取补给箱：单位晋升！")
				else:
					world.add_funds(SOLO_CRATE_MONEY)
					note(world, "拾取资金箱：+$%d" % SOLO_CRATE_MONEY)
				break

static func draw_cash_crates(world) -> void:
	if not world.allied_state.has("deja_vu"): return
	var s: Dictionary = world.allied_state.deja_vu
	var points: Array = []
	for crate in s.get("crates", []):
		if bool(crate.get("taken", false)): continue
		points.append(Vector2(float(crate.x), float(crate.y)))
	CrateVolume.sync_cash_crates(world, "deja_vu", points, "补给箱")
	for crate in s.get("crates", []):
		if bool(crate.get("taken", false)): continue
		var pt := Vector2(float(crate.x), float(crate.y))
		var label := "晋升箱" if int(crate.get("kind", 0)) == 1 else "资金箱"
		CrateVolume.draw_cash_label(world, pt, label)

static func _tick_flash_targets(s: Dictionary, delta: float) -> void:
	var list: Array = s.get("flash_targets", [])
	for i in range(list.size() - 1, -1, -1):
		list[i]["remain"] = float(list[i].get("remain", 0.0)) - delta
		if float(list[i]["remain"]) <= 0.0:
			list.remove_at(i)

static func objective(world) -> Dictionary:
	var s: Dictionary = world.allied_state.get("deja_vu", {})
	if bool(s.get("briefing_locked", false)):
		return {
			"title": "战前简报 · 黑森林边境",
			"progress": "可点击左下角「跳过开场简报」",
			"detail": "正在接收索菲亚副官的战前简报与目标侦察，完成后将交还战场控制权。",
		}
	var germans_left := 0
	for g in ["German1 House", "German2 House", "German3 House"]:
		if _house_combat_alive(world, g) > 0:
			germans_left += 1
	var lab_alive := false
	var chrono_alive := false
	for b in world.buildings:
		if not world.actor_alive(b): continue
		if b.building_id == "CALAB": lab_alive = true
		if b.building_id == "GACSPH": chrono_alive = true
	var obj1_status := "已完成" if germans_left == 0 else ("剩余 %d 座前哨" % germans_left)
	var obj2_parts := []
	if lab_alive: obj2_parts.append("爱因斯坦实验室")
	if chrono_alive: obj2_parts.append("超时空传送仪")
	var obj2_status := "已完成" if obj2_parts.is_empty() else ("待摧毁：" + "、".join(obj2_parts))
	var title := "摧毁德国边境前哨（%s）" % obj1_status if germans_left > 0 else "摧毁实验室与超时空传送仪"
	var progress := obj1_status if germans_left > 0 else obj2_status
	var detail := "1. 摧毁德军边境三座前哨站（%s）\n2. 摧毁爱因斯坦实验室与超时空传送仪（%s）\n可选：派工程师抢占东部中立盟军矿场可获得额外奖励与资金箱。" % [obj1_status, obj2_status]
	return {"title": title, "progress": progress, "detail": detail}

static func marks(world, _radar: bool) -> Array:
	var result := []
	if not world.allied_state.has("deja_vu"): return result
	var germans_alive := false
	for b in world.buildings:
		if not world.actor_alive(b) or b.side != "enemy": continue
		var room := str(b.special.get("deja_vu_room", ""))
		if room in ["German1 House", "German2 House", "German3 House"] and b.building_id == "GAPILE":
			germans_alive = true
			result.append(world.CampaignMarks.entry(b.position, "摧毁德军边境前哨", b))
	for b in world.buildings:
		if not world.actor_alive(b): continue
		if b.building_id == "CALAB":
			result.append(world.CampaignMarks.entry(b.position, "摧毁爱因斯坦实验室", b, Color("ff7059")))
		elif b.building_id == "GACSPH":
			result.append(world.CampaignMarks.entry(b.position, "摧毁超时空传送仪", b, Color("ff7059")))
		elif not germans_alive and b.special.get("deja_vu_refinery", false) and b.side == "neutral":
			result.append(world.CampaignMarks.entry(b.position, "可占领：中立矿场", b, Color("7ee0ff")))
	return result
