extends RefCounted
## 肉鸽远征 · 未来科技（FutureTech）10周目暗线碎片剧情与真相揭露系统。

const DATA_PATH := "res://data/expedition_futuretech_story.json"
const TOTAL_FRAGMENTS := 10
const OPENING_DELAY := 12.0
const CAMEO_DELAY := 18.0
const WHITE := Color("#edf6ff")
const CYAN := Color("#88e5ff")
const ACCENT := Color("#c6ecff")
const PANEL_BG := Color("#101d2b")
const PANEL_BORDER := Color("#9ad8ff")
const TRUTH_BG := Color("#0d1826")
const TRUTH_BORDER := Color("#e8f6ff")

static var _book_cache: Dictionary = {}
static var _portrait_cache: Dictionary = {}

static func book() -> Dictionary:
	if _book_cache.is_empty():
		var raw := FileAccess.get_file_as_string(DATA_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			_book_cache = parsed
	return _book_cache

static func npcs() -> Dictionary:
	return book().get("npcs", {})

static func npc_def(id: String) -> Dictionary:
	return npcs().get(id, {})

static func is_npc(id: String) -> bool:
	return not id.is_empty() and npcs().has(id)

static func npc_id_for_callsign(label: String) -> String:
	var trimmed := label.strip_edges()
	if trimmed.is_empty():
		return ""
	for id: String in npcs():
		var def: Dictionary = npcs()[id]
		var callsign := str(def.get("callsign", ""))
		var full_name := str(def.get("name", ""))
		if trimmed == callsign or trimmed == full_name:
			return id
		if not callsign.is_empty() and (trimmed == callsign.get_slice(" · ", 1) or trimmed == callsign.get_slice(" · ", 0)):
			return id
		if not full_name.is_empty() and trimmed == full_name.get_slice(" · ", 0):
			return id
	return ""

static func npc_portrait(id: String) -> Texture2D:
	if not is_npc(id):
		return null
	if _portrait_cache.has(id) and is_instance_valid(_portrait_cache[id]):
		return _portrait_cache[id]
	var path := str(npc_def(id).get("portrait", ""))
	if path.is_empty():
		return null
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = ResourceLoader.load(path) as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_portrait_cache[id] = tex
	return tex

static func fragments() -> Array:
	return book().get("fragments", [])

static func fragment_by_id(id: String) -> Dictionary:
	for row: Dictionary in fragments():
		if str(row.get("id", "")) == id:
			return row
	return {}

static func revelation() -> Dictionary:
	return book().get("revelation", {})

static func archive_map(run: Dictionary = {}) -> Dictionary:
	var merged: Dictionary = {}
	if is_instance_valid(MetaProgress) and MetaProgress.futuretech_archive is Dictionary:
		merged = MetaProgress.futuretech_archive.duplicate(true)
	var pending: Variant = run.get("futuretech_pending", {})
	if pending is Dictionary:
		for key: String in pending:
			if not merged.has(key):
				merged[key] = pending[key]
	return merged

static func is_collected(frag_id: String, run: Dictionary = {}) -> bool:
	return archive_map(run).has(frag_id)

static func collected_ids(run: Dictionary = {}) -> Array[String]:
	var owned := archive_map(run)
	var result: Array[String] = []
	for row: Dictionary in fragments():
		var id := str(row.get("id", ""))
		if owned.has(id):
			result.append(id)
	return result

static func collected_count(run: Dictionary = {}) -> int:
	return collected_ids(run).size()

static func truth_unlocked(run: Dictionary = {}) -> bool:
	return collected_count(run) >= TOTAL_FRAGMENTS

static func max_collectible_for_cycle(cycle: int) -> int:
	var n := 0
	for row: Dictionary in fragments():
		if int(row.get("cycle", 1)) <= maxi(1, cycle):
			n += 1
	return n

static func next_available_fragment(run: Dictionary, respect_stage := true) -> Dictionary:
	var cycle := maxi(1, int(run.get("cycle", 1)))
	var stage := int(run.get("stage", 0))
	var owned := archive_map(run)
	for row: Dictionary in fragments():
		var id := str(row.get("id", ""))
		if owned.has(id):
			continue
		var required_cycle := int(row.get("cycle", 1))
		if required_cycle > cycle:
			return {}
		# 仅在残片首发周目遵守 min_stage 门槛（保持 1–3 周目初见稀疏感）；
		# 若已处于更高周目（如高周目老档补拿前几周目的历史残片），从第 1 关起即可按顺序逐关截获。
		if respect_stage and cycle == required_cycle and stage > 0 and stage < int(row.get("min_stage", 1)):
			return {}
		return row
	return {}

static func stage_has_fragment(run: Dictionary) -> bool:
	if int(run.get("stage", 0)) < 1:
		return false
	return not next_available_fragment(run, true).is_empty()

static func route_clue(run: Dictionary) -> String:
	var frag := next_available_fragment(run)
	if frag.is_empty():
		return ""
	return str(frag.get("route_hint", ""))

static func display_title(npc_id: String, run: Dictionary = {}) -> String:
	var def := npc_def(npc_id)
	if def.is_empty():
		return ""
	return str(def.get("true_title" if truth_unlocked(run) else "cover_title", ""))

static func display_bio(npc_id: String, run: Dictionary = {}) -> String:
	var def := npc_def(npc_id)
	if def.is_empty():
		return ""
	return str(def.get("bio_true" if truth_unlocked(run) else "bio_cover", ""))

static func _pick_ambient_cameo(run: Dictionary) -> Dictionary:
	var stage := int(run.get("stage", 0))
	var cycle := maxi(1, int(run.get("cycle", 1)))
	if stage <= 0:
		return {}
	# 1-3 周目非常稀疏，仅在极少特定关卡闪现露脸插播怪话；4-6 周目章末偶发；7 周目起频发异常
	if cycle == 1:
		if stage != 20:
			return {}
	elif cycle == 2:
		if stage not in [15, 25]:
			return {}
	elif cycle == 3:
		if stage not in [12, 25]:
			return {}
	elif cycle <= 6:
		if stage % 5 != 0:
			return {}
	else:
		if stage % 5 != 0 and stage not in [3, 8, 13, 18, 23, 28]:
			return {}
	# 第 10 周目第 30 关已揭露真相时，由范·霍文发表终局挑衅
	if stage == 30 and cycle >= 10:
		var director := npc_def("ft_director")
		var quips: Array = director.get("ambush_quips", [])
		if not quips.is_empty():
			return {"npc": "ft_director", "line": str(quips[0].get("line", "")), "sent": false, "timer": 10.0}
	var pool: Array[Dictionary] = []
	for npc_id: String in ["ft_auditor", "ft_clerk", "ft_observer", "ft_director"]:
		if npc_id == "ft_director" and cycle < 10:
			continue
		var def := npc_def(npc_id)
		for row: Dictionary in def.get("ambush_quips", []):
			if int(row.get("min_cycle", 1)) <= cycle:
				pool.append({"npc": npc_id, "line": str(row.get("line", ""))})
	if pool.is_empty():
		return {}
	var idx := posmod(hash([str(run.get("id", "")), stage, cycle, "ft_cameo"]), pool.size())
	var picked := pool[idx]
	return {"npc": picked.npc, "line": picked.line, "sent": false, "timer": CAMEO_DELAY}

static func setup(field, run: Dictionary, restored := false) -> void:
	var data: Dictionary = field.data
	if restored:
		return
	var frag := next_available_fragment(run)
	if not frag.is_empty():
		var home: Vector2 = field.world.player_start()
		var enemy: Vector2 = field.world.enemy_base_center
		var occupied: Array = field.occupied_points()
		for key: String in ["shelter_at", "archive_at"]:
			if data.has(key):
				occupied.append(data[key])
		for item: Dictionary in data.get("school_finds", {}).values():
			if item.has("position"):
				occupied.append(item.position)
		var side_sign := -1.0 if int(frag.get("index", 1)) % 2 == 1 else 1.0
		var ortho := home.direction_to(enemy).orthogonal()
		var candidates: Array[Vector2] = [
			home.lerp(enemy, 0.50) + ortho * (760.0 * side_sign),
			home.lerp(enemy, 0.50) - ortho * (760.0 * side_sign),
			home.lerp(enemy, 0.38),
			home.lerp(enemy, 0.62),
			home.lerp(enemy, 0.25),
		]
		var site: Vector2 = Vector2.INF
		for cand: Vector2 in candidates:
			site = field.find_site(cand, occupied)
			if site.is_finite():
				break
		if not site.is_finite():
			for cand: Vector2 in [candidates[0], candidates[2], home]:
				site = field.find_site(cand, [])
				if site.is_finite():
					break
		if site.is_finite():
			data.futuretech = {
				"fragment_id": str(frag.id),
				"position": site,
				"collected": false,
				"opening_sent": false,
				"opening_timer": OPENING_DELAY,
			}
			return
	var cameo := _pick_ambient_cameo(run)
	if not cameo.is_empty():
		data.futuretech_cameo = cameo

static func _emit_npc_line(field, npc_id: String, text: String) -> void:
	if text.is_empty():
		return
	var def := npc_def(npc_id)
	var speaker := str(def.get("callsign", def.get("name", "未知频段")))
	field.transmission.emit(speaker, text, npc_id)

static func tick(field, seconds: float) -> void:
	var data: Dictionary = field.data
	if data.has("futuretech"):
		var ft: Dictionary = data.futuretech
		var frag := fragment_by_id(str(ft.get("fragment_id", "")))
		if not frag.is_empty():
			if not ft.get("opening_sent", false):
				ft.opening_timer = maxf(0.0, float(ft.get("opening_timer", 0.0)) - seconds)
				if ft.opening_timer <= 0.0:
					ft.opening_sent = true
					_emit_npc_line(field, str(frag.npc), str(frag.get("opening_intercept", "")))
			if not ft.get("collected", false):
				var pos: Vector2 = ft.position
				if field.missions.visitor(pos) != null:
					ft.collected = true
					Ra2Sfx.play("Bonus")
					_emit_npc_line(field, str(frag.npc), str(frag.get("collect_dialogue", "")))
					Events.emit_message(
						"已截获白频加密残片 [%02d/%d]《%s》· 赢下本场即可带回破译。" % [int(frag.index), TOTAL_FRAGMENTS, str(frag.title)],
						CYAN
					)
	if data.has("futuretech_cameo"):
		var cameo: Dictionary = data.futuretech_cameo
		if not cameo.get("sent", false):
			cameo.timer = maxf(0.0, float(cameo.get("timer", 0.0)) - seconds)
			if cameo.timer <= 0.0:
				cameo.sent = true
				_emit_npc_line(field, str(cameo.get("npc", "")), str(cameo.get("line", "")))

static func marker(data: Dictionary) -> Dictionary:
	if not data.has("futuretech"):
		return {}
	var ft: Dictionary = data.futuretech
	var frag := fragment_by_id(str(ft.get("fragment_id", "")))
	var label := str(frag.get("signal_label", "白频信号"))
	return {
		"key": "futuretech_signal",
		"position": ft.position,
		"title": label,
		"optional": true,
		"preferred": true,
		"color": CYAN,
		"status": "done" if ft.get("collected", false) else "active",
	}

static func summary_line(data: Dictionary, compact := false) -> String:
	if not data.has("futuretech"):
		return ""
	var ft: Dictionary = data.futuretech
	var frag := fragment_by_id(str(ft.get("fragment_id", "")))
	var label := str(frag.get("signal_label", "白频信号"))
	if ft.get("collected", false):
		return ("%s：已截获，获胜后带回破译" % label) if compact else ("✓ %s · 已截获，赢下本场即可带回营地破译。" % label)
	return ("%s：派地面部队靠近银白信标" % label) if compact else ("○ %s · 派己方地面部队靠近银白色异常中继器截获加密残片。" % label)

static func draw(field) -> void:
	var data: Dictionary = field.data
	if not data.has("futuretech"):
		return
	var ft: Dictionary = data.futuretech
	if ft.get("collected", false):
		return
	var frag := fragment_by_id(str(ft.get("fragment_id", "")))
	var label := str(frag.get("signal_label", "白频信号"))
	var pos_world: Vector2 = ft.position
	var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.0055)
	field.draw_arc(pos_world, 52.0 + pulse * 10.0, 0.0, TAU, 36, Color(CYAN, 0.45 + 0.25 * pulse), 2.5)
	var canvas: Transform2D = field.get_global_transform_with_canvas()
	var p: Vector2 = canvas * pos_world
	field.draw_set_transform_matrix(canvas.affine_inverse())
	var diamond := PackedVector2Array([
		p + Vector2(0.0, -14.0),
		p + Vector2(12.0, 0.0),
		p + Vector2(0.0, 14.0),
		p + Vector2(-12.0, 0.0),
	])
	field.draw_colored_polygon(diamond, Color("#13283d", 0.92))
	field.draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), WHITE, 2.5, true)
	field.draw_circle(p, 4.0 + pulse * 1.5, CYAN)
	field.draw_arc(p, 22.0, 0.0, TAU, 32, Color(WHITE, 0.72), 2.0)
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	field.draw_rect(Rect2(p + Vector2(-w * 0.5 - 7.0, -40.0), Vector2(w + 14.0, 22.0)), Color("#0d1b2aec"))
	field.draw_rect(Rect2(p + Vector2(-w * 0.5 - 7.0, -40.0), Vector2(w + 14.0, 22.0)), Color(CYAN, 0.8), false, 1.0)
	field.draw_string(font, p + Vector2(-w * 0.5, -24.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WHITE)
	field.draw_set_transform_matrix(Transform2D.IDENTITY)

static func settle(run: Dictionary, field_data: Dictionary, report: Dictionary) -> void:
	if not field_data.has("futuretech"):
		return
	var ft: Dictionary = field_data.futuretech
	if not ft.get("collected", false):
		return
	var frag_id := str(ft.get("fragment_id", ""))
	var frag := fragment_by_id(frag_id)
	if frag.is_empty():
		return
	var cycle := maxi(1, int(run.get("cycle", 1)))
	if int(frag.get("cycle", 1)) > cycle:
		return
	if is_collected(frag_id, run):
		return
	var pending: Dictionary = run.get_or_add("futuretech_pending", {})
	pending[frag_id] = {
		"cycle": cycle,
		"stage": int(run.get("stage", 1)),
		"date": Time.get_date_string_from_system(),
		"camp_read": false,
	}
	report.futuretech_fragment = frag_id
	if truth_unlocked(run):
		report.futuretech_truth = true

static func deliver(run: Dictionary) -> bool:
	var pending: Variant = run.get("futuretech_pending", {})
	if not pending is Dictionary or pending.is_empty():
		return true
	var merged: Dictionary = MetaProgress.futuretech_archive.duplicate(true)
	var changed := false
	for frag_id: String in pending:
		if fragment_by_id(frag_id).is_empty():
			continue
		if merged.has(frag_id):
			continue
		merged[frag_id] = pending[frag_id].duplicate(true)
		changed = true
	var count := 0
	for row: Dictionary in fragments():
		if merged.has(str(row.get("id", ""))):
			count += 1
	if count >= TOTAL_FRAGMENTS and not merged.get("_truth_unlocked", false):
		merged["_truth_unlocked"] = true
		merged["_truth_read"] = false
		changed = true
	if not changed:
		return true
	var previous := MetaProgress.futuretech_archive
	MetaProgress.futuretech_archive = merged
	if MetaProgress.save():
		return true
	MetaProgress.futuretech_archive = previous
	return false

static func unread_fragments() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var owned: Dictionary = MetaProgress.futuretech_archive
	for row: Dictionary in fragments():
		var id := str(row.get("id", ""))
		var receipt: Variant = owned.get(id)
		if receipt is Dictionary and not receipt.get("camp_read", false):
			result.append(row)
	return result

static func has_unread_truth() -> bool:
	return truth_unlocked() and not bool(MetaProgress.futuretech_archive.get("_truth_read", false))

static func mark_fragment_read(frag_id: String) -> bool:
	var receipt: Variant = MetaProgress.futuretech_archive.get(frag_id)
	if not receipt is Dictionary:
		return false
	var previous := bool(receipt.get("camp_read", false))
	receipt["camp_read"] = true
	if MetaProgress.save():
		return true
	receipt["camp_read"] = previous
	return false

static func mark_truth_read() -> bool:
	if not truth_unlocked():
		return false
	var previous := bool(MetaProgress.futuretech_archive.get("_truth_read", false))
	MetaProgress.futuretech_archive["_truth_unlocked"] = true
	MetaProgress.futuretech_archive["_truth_read"] = true
	if MetaProgress.save():
		return true
	MetaProgress.futuretech_archive["_truth_read"] = previous
	return false

static func journal_pages() -> Dictionary:
	var pages: Dictionary = {}
	var owned: Dictionary = MetaProgress.futuretech_archive
	for row: Dictionary in fragments():
		var id := str(row.get("id", ""))
		if not owned.has(id):
			continue
		var speaker := str(npc_def(str(row.get("npc", ""))).get("callsign", "未知白频"))
		var header := "%s · 加密残片 [%02d/%d]《%s》" % [speaker, int(row.index), TOTAL_FRAGMENTS, str(row.title)]
		pages[["futuretech", "fragment", id]] = header + "\n" + str(row.get("dossier_body", ""))
	if truth_unlocked():
		var rev := revelation()
		pages[["futuretech", "truth", "white_curtain"]] = str(rev.get("title", "终极真相")) + "\n" + str(rev.get("summary", ""))
	return pages
