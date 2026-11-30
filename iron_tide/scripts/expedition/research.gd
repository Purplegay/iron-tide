extends RefCounted

const BRANCHES := {"army":"军团调度", "supply":"前线后勤", "intel":"战场情报", "factory":"野战生产", "bargain":"折扣采购"}
const SUPPLY_BONUSES := {1:50, 2:10, 4:50, 6:10, 7:300, 8:30, 9:30}
const NODES := {
	"bargain":["一键锁定打折商品","一键购买打折商品"],
	"army":["第一批等待时间缩短10%","增援移速提高1%","第二批等待时间缩短10%","增援生命提高1%","第三批等待时间缩短10%","增援移速再提高1%","第一批等待缩短12%（原为10%）","增援生命再提高1%","第二批等待缩短12%（原为10%）","第三批等待缩短12%（原为10%）"],
	"supply":["出征时额外获得%d补给"%SUPPLY_BONUSES[1],"每场胜利额外获得%d补给"%SUPPLY_BONUSES[2],"商店增加一个货位","出征时再多获得%d补给"%SUPPLY_BONUSES[4],"每个营地多一次免费刷新","每场胜利再多获得%d补给"%SUPPLY_BONUSES[6],"本轮首胜额外获得%d补给"%SUPPLY_BONUSES[7],"出征时再多获得%d补给"%SUPPLY_BONUSES[8],"进入本轮第一个营地时获得%d补给"%SUPPLY_BONUSES[9],"本轮第一个营地再多一次免费刷新"],
	"intel":["预览任务敌军","视野提高1%，并在路线和战场上标出百合子的初遇雨棚","显示首批敌军数量","显示首批抵达时间","预览第二批敌军","视野再提高1%","显示第二批数量","显示第二批抵达时间","标记精英战术","两批敌军并列比较"],
	"factory":["载具生产时间缩短1%","步兵生产费用降低1%","首辆载具生产时间缩短20%","载具生产再快1%","首单步兵生产时间缩短20%","步兵生产时间缩短1%","首架飞机生产时间缩短15%","舰船生产时间缩短1%","飞机生产时间缩短1%","首艘舰船生产时间缩短15%"]}
const COST := [100,200,300,400,500,600,700,800,900,1000]
const Upgrade = preload("res://scripts/ui/progression_upgrade.gd")

static func rank(run:Dictionary, branch:String) -> int:
	return clampi(int(run.get("research",{}).get(branch,0)),0,10)

static func current_level(branch: String) -> int:
	return int(MetaProgress.academy.get("expedition_research", {}).get(branch, 0))

static func can_buy(branch: String, index: int) -> bool:
	return NODES.has(branch) and index >= 0 and index < NODES[branch].size() and index == current_level(branch) and MetaProgress.balance("cores") >= COST[index]

static func mark_entry(button: Button) -> void:
	for branch: String in BRANCHES:
		if can_buy(branch, current_level(branch)):
			Upgrade.mark(button, true)
			return
	Upgrade.mark(button, false)

static func watch_changes(control: Control, refresh: Callable) -> void:
	refresh.call()
	# Godot compares bound static methods by target and method, ignoring their arguments.
	var on_change := func(): refresh.call()
	Events.meta_changed.connect(on_change)
	control.tree_exiting.connect(Events.meta_changed.disconnect.bind(on_change), CONNECT_ONE_SHOT)

static func watch_entry(button: Button) -> void:
	watch_changes(button, mark_entry.bind(button))

static func buy(branch:String, expected:int) -> bool:
	if not can_buy(branch, expected): return false
	var meta = MetaProgress
	var old := MetaProgress.academy.duplicate(true)
	var levels:Dictionary = meta.academy.get("expedition_research",{}).duplicate()
	var cores := MetaProgress.balance("cores")
	levels[branch] = expected+1
	meta.academy.expedition_research = levels
	meta.currency.cores = cores-COST[expected]
	if not meta.save():
		meta.currency.cores=cores
		meta.academy=old
		return false
	Events.meta_changed.emit()
	return true

static func open(screen) -> void:
	var window := AcceptDialog.new()
	window.title="远征司令部 · 永久研究"
	screen.add_child(window)
	var box := VBoxContainer.new()
	window.add_child(box)
	window.ok_button_text = "关闭"
	watch_changes(box, populate.bind(box))
	window.confirmed.connect(window.queue_free)
	window.close_requested.connect(window.queue_free)
	window.popup_centered_ratio(0.92)

static func populate(box:VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var cores:=floori(MetaProgress.balance("cores"))
	var wallet:=HBoxContainer.new()
	box.add_child(wallet)
	var badge:=TextureRect.new()
	badge.texture=preload("res://scripts/ui/resource_cost_icon.gd").texture("cores")
	wallet.add_child(badge)
	wallet.add_child(UiKit.make_label("可用战略核心 %d　·　点击研究，下次出征生效"%cores))
	var arms:=HBoxContainer.new()
	box.add_child(arms)
	for branch:String in BRANCHES:
		var col:=VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		arms.add_child(col)
		col.add_child(UiKit.make_label("┬　"+BRANCHES[branch],18,UiKit.COL_GOLD))
		var current:=current_level(branch)
		for index in NODES[branch].size():
			var text:String=NODES[branch][index]+"\n"+("已研究" if index<current else "%d 战略核心"%COST[index])
			var b:=UiKit.make_button(text)
			col.add_child(b)
			b.pressed.connect(buy.bind(branch,index))
			if index>=current:b.icon=badge.texture
			b.disabled=not can_buy(branch,index)
			Upgrade.mark(b, not b.disabled)
			if index>current:b.tooltip_text="请先研究上方节点"
			elif index==current and b.disabled:
				b.text+="（还差%d核心）"%(COST[index]-cores)
			if index < current:
				b.add_theme_color_override("font_disabled_color", Color.WHITE)

static func opening_supplies(run:Dictionary) -> int:
	var level:=rank(run,"supply")
	return SUPPLY_BONUSES[1]*int(level>=1)+SUPPLY_BONUSES[4]*int(level>=4)+SUPPLY_BONUSES[8]*int(level>=8)

static func supply_reward(run:Dictionary) -> int:
	var level:=rank(run,"supply")
	return SUPPLY_BONUSES[2]*int(level>=2)+SUPPLY_BONUSES[6]*int(level>=6)+SUPPLY_BONUSES[7]*int(level>=7 and run.history.is_empty())

static func first_camp_supplies(run:Dictionary) -> int:
	return SUPPLY_BONUSES[9] if rank(run,"supply")>=9 else 0

static func production(battle,side:String,uid:String) -> float:
	if side!="ally" or battle==null:return 1.0
	var level:=rank(BattleRequest.combat_context.get("expedition",{}),"factory")
	if level==0:return 1.0
	var kind:=GameData.unit_production_category(GameData.get_unit(uid))
	var reduction:=0.0
	match kind:
		"vehicle": reduction=.01+(.01 if level>=4 else 0.0)
		"infantry": reduction=.01 if level>=6 else 0.0
		"air": reduction=.01 if level>=9 else 0.0
		"naval": reduction=.01 if level>=8 else 0.0
	if not battle.allied_state.get("research_built",{}).has(kind) and level>=int({"vehicle":3,"infantry":5,"air":7,"naval":10}.get(kind,11)):
		reduction+=.15 if kind in ["air","naval"] else .20
	return 1.0/(1.0-reduction)

static func accelerate(rows:Array,run:Dictionary) -> void:
	var level:=rank(run,"army")
	if level==0:return
	var times:Array=[]
	for row:Dictionary in rows:
		if str(row.get("hero",""))!="":continue
		var due:=float(row.due)
		if not times.has(due):times.append(due)
	times.sort()
	for row:Dictionary in rows:
		if str(row.get("hero",""))!="":continue
		var index:=times.find(float(row.due))
		if index<3 and level>=[1,3,5][index]:row.due*=.88 if level>=[7,9,10][index] else .90

class GreenModel extends Control:
	const TINT := Color(0.35, 1.0, 0.48)
	const PAD := 4.0
	const MAX_SCALE := 1.5
	const SHP_FACING := 5
	static var _bounds_cache: Dictionary = {}
	var id: String
	var elite_marked := false

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func _vxl_frame(art: Dictionary) -> int:
		var facings := maxi(1, int(art.get("facings", 8)))
		return posmod(int(facings * 6 / 8) + int(art.get("facing_offset", 0)), facings)

	static func _unit_frame(unit_id: String, art: Dictionary) -> int:
		if str(art.get("kind", "")) == "vxl":
			return _vxl_frame(art)
		var guard := RA2Art.seq_frame(RA2Art.seq(unit_id), "Guard", SHP_FACING, 0)
		return guard if guard >= 0 else 0

	static func preview_parts(unit_id: String) -> Dictionary:
		var art := RA2Art.art(unit_id)
		if art.is_empty():
			return {}
		var frame := _unit_frame(unit_id, art)
		var src := RA2Art.src_rect(art, frame)
		var tur_id := str(art.get("turret", ""))
		var tur := RA2Art.art(tur_id) if tur_id != "" else {}
		var tur_frame := _vxl_frame(tur) if not tur.is_empty() else -1
		var tur_src := RA2Art.src_rect(tur, tur_frame) if not tur.is_empty() else Rect2()
		var tur_offset := Vector2.ZERO
		if not tur.is_empty():
			var raw_offset: Array = tur.get("draw_offset", [0, 0])
			if raw_offset.size() >= 2:
				tur_offset = Vector2(float(raw_offset[0]), float(raw_offset[1]))
		var vis: Rect2 = _bounds_cache.get(unit_id, Rect2())
		if not vis.has_area():
			vis = RA2Art.visible_sprite_rect(art, Rect2(Vector2.ZERO, src.size), src)
			if not vis.has_area():
				vis = Rect2(Vector2.ZERO, src.size)
			if not tur.is_empty() and tur_src.has_area():
				var tur_vis := RA2Art.visible_sprite_rect(tur, Rect2(tur_offset, tur_src.size), tur_src)
				if tur_vis.has_area():
					vis = vis.merge(tur_vis)
			_bounds_cache[unit_id] = vis
		return {
			"art": art,
			"frame": frame,
			"src": src,
			"tur": tur,
			"tur_frame": tur_frame,
			"tur_src": tur_src,
			"tur_offset": tur_offset,
			"vis": vis,
		}

	func _draw() -> void:
		var parts := preview_parts(id)
		if parts.is_empty():
			return
		RA2Art.begin_detail_draw(self)
		var vis: Rect2 = parts.vis
		var inner := Rect2(Vector2(PAD, PAD), (size - Vector2(PAD * 2.0, PAD * 2.0)).max(Vector2.ONE))
		var scale := minf(MAX_SCALE, minf(inner.size.x / maxf(1.0, vis.size.x), inner.size.y / maxf(1.0, vis.size.y)))
		var origin := inner.position + (inner.size - vis.size * scale) * 0.5 - vis.position * scale
		var body_src: Rect2 = parts.src
		RA2Art.draw_sprite(self, parts.art, Rect2(origin, body_src.size * scale), body_src, TINT)
		var tur: Dictionary = parts.tur
		if not tur.is_empty():
			var tur_src: Rect2 = parts.tur_src
			var tur_offset: Vector2 = parts.tur_offset
			RA2Art.draw_sprite(self, tur, Rect2(origin + tur_offset * scale, tur_src.size * scale), tur_src, TINT)
		if elite_marked:
			var font := get_theme_default_font()
			if font != null:
				var badge := "精英"
				var fs := 10
				var tw := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0
				var badge_box := Rect2(size.x - tw - 2.0, 2.0, tw, float(fs) + 4.0)
				draw_rect(badge_box, Color(0.18, 0.13, 0.03, 0.92))
				draw_rect(badge_box, UiKit.COL_GOLD, false, 1.0)
				draw_string(font, badge_box.position + Vector2(3.0, float(fs) + 1.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.COL_GOLD)

static func intel_panel(screen,box,run:Dictionary,route:Dictionary) -> void:
	var level:=rank(run,"intel")
	if level==0:return
	const Campaign=preload("res://scripts/expedition/campaign.gd")
	const EliteTactics=preload("res://scripts/expedition/elite_tactics.gd")
	var escort:bool=str(route.get("task",""))=="escort"
	var elite:bool=bool(route.get("elite",false))
	var tactic_id:String=str(route.get("elite_tactic",""))
	var tactic_spec:Dictionary=EliteTactics.ITEMS.get(tactic_id,{}) if elite else {}
	var elite_group:String=str(tactic_spec.get("group","")) if level>=9 and elite else ""
	var shell:=UiKit.make_panel(Color("#0c181d"),Color("#2c5f4e"),6,1,10)
	shell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_child(shell)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",8)
	shell.add_child(content)
	var layout:Container=HBoxContainer.new() if level==10 else VBoxContainer.new()
	layout.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",10 if level==10 else 8)
	content.add_child(layout)
	var counts:Dictionary={}
	for wave in (2 if level>=5 else 1):
		counts.clear()
		for id in Campaign.preview_wave_units(run.stage,route,wave):
			counts[id]=int(counts.get(id,0))+1
		var section:=VBoxContainer.new()
		section.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		section.add_theme_constant_override("separation",6)
		layout.add_child(section)
		var caption:="主要任务敌军" if level<3 else ("首批敌援" if wave==0 else "第二批敌援")
		if level>=(4 if wave==0 else 8):caption+=" · 约%d秒"%(([70,95] if escort else [45,90])[wave])
		section.add_child(screen.label(caption,14,Color("#8ce8b0")))
		var row:=HFlowContainer.new()
		row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("h_separation",8)
		row.add_theme_constant_override("v_separation",8)
		section.add_child(row)
		var show_count:bool=level>=(3 if wave==0 else 7)
		for id:String in counts:
			var unit_data:Dictionary=GameData.get_unit(id)
			var unit_name:String=str(unit_data.get("name",id))
			var marked:bool=not elite_group.is_empty() and GameData.unit_production_category(unit_data)==elite_group
			var card:=UiKit.make_panel(Color("#0a1416"),UiKit.COL_GOLD if marked else Color("#2d6e4e"),4,1,5)
			card.tooltip_text=unit_name+(" ×%d"%counts[id] if show_count else "")+("\n受精英战术「%s」强化"%str(tactic_spec.get("name","")) if marked else "")
			row.add_child(card)
			var cell:=VBoxContainer.new()
			cell.add_theme_constant_override("separation",3)
			card.add_child(cell)
			var model:=GreenModel.new()
			model.id=id
			model.elite_marked=marked
			model.custom_minimum_size=Vector2(76,48)
			model.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			cell.add_child(model)
			var name_label:=UiKit.make_label(unit_name+(" ×%d"%counts[id] if show_count else ""),13,UiKit.COL_GOLD if marked else Color.WHITE)
			name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(name_label)
	if level>=9 and elite and not tactic_spec.is_empty():
		content.add_child(screen.label("精英标记 · %s：%s"%[str(tactic_spec.name),str(tactic_spec.desc)],13,UiKit.COL_GOLD))
