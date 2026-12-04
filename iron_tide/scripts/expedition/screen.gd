extends Control
const Catalog=preload("res://scripts/expedition/catalog.gd")
const SchoolField=preload("res://scripts/expedition/yuriko_field.gd")
const FutureTechStory=preload("res://scripts/expedition/futuretech_story.gd")
const Campaign=preload("res://scripts/expedition/campaign.gd")
const Army=preload("res://scripts/expedition/army.gd")
const Market=preload("res://scripts/expedition/market.gd")
const Glyph=preload("res://scripts/ui/progression_icon.gd")
const Growth=preload("res://scripts/expedition/growth.gd")
const Relics=preload("res://scripts/expedition/relics.gd")
const Income=preload("res://scripts/expedition/income.gd")
const Attention=preload("res://scripts/expedition/attention.gd")
const Dot=preload("res://scripts/ui/attention_dot.gd")
const Style=preload("res://scripts/expedition/ui_style.gd")
var body:VBoxContainer
var scroll:ScrollContainer
const OPENING_PREFS := "user://expedition_opening.cfg"
var opening_prefs := ConfigFile.new()
var country_value:="美国"
var hero_value:=""
var keepsake_values:Array=[]
const Keepsakes=preload("res://scripts/expedition/commander_keepsakes.gd")
const GiftNotice=preload("res://scripts/expedition/keepsake_notice.gd")
var opening:Dictionary={}
var notice:Label
var budget:Label
var budget_bar:ProgressBar
var tab:=0
var selection_report_open:=false
var show_new:=false
var selected_unit:=""
var pending_action:Callable
var built_page:=""
var error_overlay:Label
var error_tween:Tween
const Insights=preload("res://scripts/expedition/insights.gd")
var equipment_open:=false
var shop_rules_open:=false
var army_filter:=0
var arrivals_open:=false

class CarriedKeepsakeRow extends PanelContainer:
	func _make_custom_tooltip(for_text: String) -> Object:
		var panel := UiKit.make_panel(Color("#0d1a26"), Style.GOLD, 6, 1, 12)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 6)
		panel.add_child(lines)
		lines.add_child(UiKit.make_label(for_text.get_slice("\n", 0), 16, Style.GOLD))
		var details := UiKit.make_label(for_text.substr(for_text.find("\n") + 1), 14, Style.TEXT)
		details.custom_minimum_size.x = minf(420, get_viewport_rect().size.x - 48)
		details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(details)
		return panel

func show_error(message:String) -> void:
	if is_instance_valid(notice):
		notice.text=message
		notice.visible=not message.is_empty()
	if not is_instance_valid(error_overlay):
		var layer:=CanvasLayer.new();layer.layer=100;add_child(layer)
		error_overlay=Label.new();error_overlay.name="CenterError"
		error_overlay.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		error_overlay.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		error_overlay.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		error_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
		error_overlay.add_theme_font_size_override("font_size",34)
		error_overlay.add_theme_color_override("font_color",Color("#ff6655"))
		error_overlay.add_theme_color_override("font_outline_color",Color("#0a1218"))
		error_overlay.add_theme_constant_override("outline_size",8)
		layer.add_child(error_overlay)
		error_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if error_tween!=null:error_tween.kill()
	error_overlay.text=message;error_overlay.modulate.a=1.0;error_overlay.show()
	error_tween=create_tween()
	error_tween.tween_interval(2.5)
	error_tween.tween_property(error_overlay,"modulate:a",0.0,0.4)
	error_tween.tween_callback(error_overlay.hide)

func _ready() -> void:
	MetaProgress.hero_portrait_changed.connect(build, CONNECT_DEFERRED)
	opening_prefs.load(OPENING_PREFS)
	country_value = str(opening_prefs.get_value("opening", "country", Expedition.state.get("country", "美国")))
	if country_value not in ["美国", "苏俄"]:
		country_value = "美国"
	restore_opening_hero()
	Expedition.flush_income()
	Music.set_context("camp")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	build()

func label(text:String,size:=16,color:=Style.TEXT) -> Label:
	var node:=UiKit.make_label(text,size,color)
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return node

func inline_label(text:String,size:=15,color:=Style.TEXT) -> Label:
	var node:=UiKit.make_label(text,size,color)
	node.autowrap_mode=TextServer.AUTOWRAP_OFF
	node.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	return node

func button(parent:Node,text:String,action:Callable,variant:="normal",font_size:=14,min_height:=34) -> Button:
	var node:=Style.make_button(text,variant,font_size,min_height)
	node.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	node.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	node.pressed.connect(action)
	parent.add_child(node)
	return node

func row(parent:Node,sep:=10) -> HBoxContainer:
	var box:=HBoxContainer.new();box.add_theme_constant_override("separation",sep);parent.add_child(box);return box

func flow(parent:Node,h_sep:=8,v_sep:=8) -> HFlowContainer:
	var box:=HFlowContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("h_separation",h_sep)
	box.add_theme_constant_override("v_separation",v_sep)
	parent.add_child(box)
	return box

func cost_button(parent:Node,text:String,action:Callable,cost:int,available:=true,variant:="normal") -> Button:
	var node:=button(parent,text,action,variant)
	if cost>0:node.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("supplies")
	node.disabled=not available
	if available and int(Expedition.state.supplies)<cost:
		node.disabled=true
		node.tooltip_text="补给不足 · 还差 %d 补给"%(cost-int(Expedition.state.supplies))
		node.add_theme_stylebox_override("disabled",Style.box_style(Style.WARN_BG,Style.WARN_BORDER,5,12,6))
		node.add_theme_color_override("font_disabled_color",Color("#ff9b92"))
	return node

func grid(parent:Node,columns:=3,card_width:=340) -> GridContainer:
	var box:=GridContainer.new();box.columns=columns
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.set_meta("max_columns",columns);box.set_meta("card_width",card_width)
	box.add_theme_constant_override("h_separation",12);box.add_theme_constant_override("v_separation",12)
	parent.add_child(box);resize_grids();return box

func _resize_grids_in(node:Node,available:float) -> void:
	for child in node.get_children():
		if child is GridContainer and child.has_meta("card_width"):
			var width:int=child.get_meta("card_width",340)
			var max_cols:int=int(child.get_meta("max_columns",3))
			var cap:int=mini(2,max_cols) if available<=1024.0 else max_cols
			child.columns=clampi(int((available+12.0)/(float(width)+12.0)),1,maxi(1,cap))
		_resize_grids_in(child,available)

func resize_grids() -> void:
	if not is_instance_valid(body) or not is_instance_valid(scroll):return
	var available:=maxf(0.0,scroll.size.x-scroll.get_v_scroll_bar().get_combined_minimum_size().x)
	_resize_grids_in(body,available)

func panel(parent:Node,bg:=Style.BG_CARD,border:=Style.BORDER,top_accent:=0,left_accent:=0,pad_x:=12,pad_y:=10) -> VBoxContainer:
	var shell:=Style.make_surface(bg,border,7,pad_x,pad_y,top_accent,left_accent)
	parent.add_child(shell)
	var box:=VBoxContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;box.add_theme_constant_override("separation",8);shell.add_child(box)
	return box

func icon(parent:Node,id:String,kind:="unit",glyph_size:=42) -> void:
	if kind=="hero":
		var frame:=PanelContainer.new()
		frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		frame.add_theme_stylebox_override("panel",Style.box_style(Style.BG_SUB,Style.GOLD_DIM,5,3,3))
		parent.add_child(frame)
		var portrait:=TextureRect.new();portrait.texture=preload("res://scripts/ui/hero_portraits.gd").texture(id)
		portrait.custom_minimum_size=Vector2(68,74);portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(portrait);return
	if kind=="unit" and GameData.unit_index.has(id):
		var frame:=PanelContainer.new()
		frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		frame.add_theme_stylebox_override("panel",Style.box_style(Style.BG_SUB,Style.BORDER_HI,5,3,3))
		parent.add_child(frame)
		var portrait:=UnitIcon.new();portrait.animate=false;portrait.show_status=false
		portrait.setup(GameData.get_unit(id),Style.CYAN)
		portrait.custom_minimum_size=Vector2(74,54);portrait.size_flags_vertical=Control.SIZE_SHRINK_CENTER;frame.add_child(portrait)
	else:
		var image:=TextureRect.new();image.custom_minimum_size=Vector2(glyph_size,glyph_size);image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var path:String=Glyph.PATHS.get(id,Glyph.PATHS.tactics)
		var bitmap:=Image.new();bitmap.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#f2c66d" stroke-width="1.6" stroke-linejoin="round"/></svg>'%path)
		image.texture=ImageTexture.create_from_image(bitmap);parent.add_child(image)

func create_layout() -> void:
	var background:=ColorRect.new();background.color=Style.BG_DEEP;background.set_anchors_preset(Control.PRESET_FULL_RECT);background.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(background)
	var accent_line:=ColorRect.new();accent_line.color=Style.GOLD;accent_line.anchor_right=1.0;accent_line.offset_bottom=3.0;accent_line.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(accent_line)
	var margin:=MarginContainer.new();margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left",20)
	margin.add_theme_constant_override("margin_right",20)
	margin.add_theme_constant_override("margin_top",18)
	margin.add_theme_constant_override("margin_bottom",18)
	add_child(margin)
	scroll=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;margin.add_child(scroll)
	scroll.resized.connect(resize_grids)
	body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",12);scroll.add_child(body)

func page_key() -> String:
	if Expedition.state.is_empty() or show_new:return "opening"
	var run:Dictionary=Expedition.state
	return "%s:%d:%s:%s:%d"%[run.id,run.stage,run.phase,run.get("reward_round","") if run.phase=="reward" else "",tab if run.phase=="ready" else 0]

func build() -> void:
	if not is_instance_valid(body):create_layout()
	else:
		for child in body.get_children():body.remove_child(child);child.queue_free()
	for child in get_children():
		if child is ConfirmationDialog or child.has_meta("expedition_confirm_dialog"):
			remove_child(child);child.queue_free()
	var key:=page_key()
	if key!=built_page:
		scroll.scroll_vertical=0
		selection_report_open=false
	built_page=key

	# 顶栏命令面板（body 第 0 个子节点，确保不含 AttentionDot）
	var top_shell:=Style.make_surface(Style.BG_TOP,Style.BORDER,7,14,10)
	body.add_child(top_shell)
	var header:=HFlowContainer.new()
	header.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("h_separation",12)
	header.add_theme_constant_override("v_separation",8)
	top_shell.add_child(header)

	var brand:=row(header,10)
	brand.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var emblem:=PanelContainer.new()
	emblem.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	emblem.add_theme_stylebox_override("panel",Style.box_style(Color("#192e40"),Style.GOLD,6,6,6))
	brand.add_child(emblem)
	icon(emblem,"tactics","glyph",26)
	var title_col:=VBoxContainer.new()
	title_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation",2)
	brand.add_child(title_col)
	title_col.add_child(label("铁潮远征",24,Style.GOLD))
	title_col.add_child(label("%d 关 · 六大战区 · 后期多轮 Buff · 最终章凶残 3"%Campaign.TOTAL,13,Style.TEXT_SUB))

	var nav_actions:=row(header,8)
	nav_actions.size_flags_horizontal=Control.SIZE_SHRINK_END
	nav_actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var at_settlement: bool = not show_new and Expedition.state.get("phase", "") in ["complete", "failed"]
	if at_settlement:
		button(nav_actions,"筹备新远征",new_run,"gold",13,32)
	const Research = preload("res://scripts/expedition/research.gd")
	Research.watch_entry(button(nav_actions,"远征研究",Research.open.bind(self),"normal",13,32))
	button(nav_actions,"支线百科",preload("res://scripts/expedition/field_guide.gd").open.bind(self),"normal",13,32)
	button(nav_actions,"返回主菜单",leave,"ghost",13,32)

	notice=label(Expedition.error,14,Style.WARN)
	notice.visible=not Expedition.error.is_empty()
	body.add_child(notice)

	if Expedition.state.is_empty() or show_new:
		build_start()
		resize_grids()
		return

	var run:Dictionary=Expedition.state
	var heading:="第 %d 周目 · 第 %d 章 · %s · %d / %d 关"%[int(run.get("cycle",1)),Campaign.chapter(run.stage)+1,Campaign.CHAPTERS[Campaign.chapter(run.stage)],run.stage,Campaign.TOTAL]
	if run.phase=="event":heading="第 %d 关胜利 · 战后事件"%(int(run.stage)-1)

	# 战区指挥态势栏
	var status_box:=panel(body,Color("#101f2c"),Style.BORDER,0,4,14,10)
	var status_shell:PanelContainer=status_box.get_parent()
	var s_style:StyleBoxFlat=status_shell.get_theme_stylebox("panel").duplicate()
	s_style.border_color=Style.GOLD
	s_style.border_width_left=4
	s_style.border_width_top=1
	s_style.border_width_right=1
	s_style.border_width_bottom=1
	status_shell.add_theme_stylebox_override("panel",s_style)

	var summary:=flow(status_box,14,8)
	var prog_col:=VBoxContainer.new()
	prog_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	prog_col.custom_minimum_size.x=260
	prog_col.add_theme_constant_override("separation",5)
	summary.add_child(prog_col)
	prog_col.add_child(label(heading,18,Style.GOLD))
	prog_col.add_child(Style.make_progress(Campaign.TOTAL,clampi(int(run.stage),0,Campaign.TOTAL),Style.GOLD,7))

	var res_flow:=row(summary,10)
	res_flow.size_flags_horizontal=Control.SIZE_SHRINK_END
	res_flow.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var sup_pill:=Style.make_surface(Color("#192835"),Style.GOLD_DIM,5,10,5)
	sup_pill.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	res_flow.add_child(sup_pill)
	var sup_row:=row(sup_pill,6)
	icon(sup_row,"supply_crate","glyph",20)
	sup_row.add_child(inline_label("补给 %d"%run.supplies,16,Style.GOLD))

	var kit_pill:=Style.make_surface(Style.OK_BG,Style.OK_DIM,5,10,5)
	kit_pill.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	res_flow.add_child(kit_pill)
	var kit_row:=row(kit_pill,6)
	icon(kit_row,"heal","glyph",20)
	kit_row.add_child(inline_label("维修包 %d"%run.kits,16,Style.OK))

	if run.phase=="ready":
		var todo:PackedStringArray=[]
		if Growth.free_available(run):todo.append("免费强化可用")
		if not Attention.free_refills(run).is_empty():todo.append("免费补员可用")
		if free_refresh_available():todo.append("免费刷新可用")
		if not Catalog.Heroes.wounded(run).is_empty():todo.append("英雄待救治")
		if not todo.is_empty():
			status_box.add_child(Style.make_badge("营地待办："+" · ".join(todo),Style.GOLD_BG,Style.GOLD,Style.GOLD,13))
		show_unread_gifts()
		show_unread_futuretech()
	elif run.phase not in ["reward","event"]:
		if run.phase=="complete":
			show_unread_futuretech()
		build_run_summary(run)

	if run.phase in ["ready","reward","event"]:build_tabs()
	if run.phase=="ready":
		var personnel_sale:=Expedition.excess_sale(run)
		if int(personnel_sale.count)>0:
			var sale_btn:=button(body,"一键售出多余人员 · %d 个 · 获得 %d 补给"%[personnel_sale.count,personnel_sale.supplies],sell_excess_personnel,"gold_soft",13,32)
			sale_btn.tooltip_text="仅售出超过同兵种持有上限的非英雄单位；优先普通、低军衔单位。未出战不等于多余。"
		var last_sale:Dictionary=run.get("last_personnel_sale",{})
		if not last_sale.is_empty():body.add_child(label("最近一键售出：%d 个多余人员 → +%d 补给"%[last_sale.count,last_sale.supplies],13,Style.CYAN))

	match str(run.phase):
		"reward","event":
			if selection_report_open:build_run_summary(run)
			elif run.phase=="reward":build_rewards()
			else:build_event()
		"ready":
			match tab:
				0:build_routes()
				1:build_shop()
				2:build_army()
				3:build_history()
				4:build_run_summary(run)
		"battle":
			var battle_box:=panel(body,Style.BG_CARD,Style.GOLD,3,0,16,14)
			battle_box.add_child(label("战斗进行中 · "+str(run.route.title),20,Style.GOLD))
			battle_box.add_child(label("每 30 秒自动保存，也可在战斗中保存并返回。",14,Style.TEXT_SUB))
			button(battle_box,"继续当前战斗",resume,"gold",15,38)
		"complete":
			var win_box:=panel(body,Style.OK_BG,Style.OK,3,0,16,14)
			win_box.add_child(label("%d 关远征完成"%Campaign.TOTAL,24,Style.OK))
			build_history()
		"failed":
			var fail_box:=panel(body,Style.WARN_BG,Style.WARN,3,0,16,14)
			fail_box.add_child(label("本次远征结束。局外养成保留。",20,Style.WARN))
			build_history()
	if not at_settlement:
		button(body,"筹备新远征",new_run,"ghost",13,32)
	resize_grids()

func build_run_summary(run:Dictionary) -> void:
	if run.phase in ["ready","reward","event"]:build_gain_summary(false)
	if run.phase=="reward":
		var losses:=Insights.reward_losses(run)
		if not losses.is_empty():body.add_child(label(losses,15,Style.CYAN))
	var reports:Array=run.get("battle_reports",[])
	if run.phase!="battle" and not reports.is_empty():
		build_last_report(reports.back())

	var ks_box:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,14,12)
	var carried:=Keepsakes.carried(run)
	ks_box.add_child(label("本轮已携带 %d 件信物" % carried.size(),16,Style.GOLD))
	for slot in carried.size():
		var id: String = carried[slot]
		var item:Dictionary=Keepsakes.ITEMS[id]
		var names:=PackedStringArray()
		for uid:String in item.partners:names.append(Army.training_name(uid))
		var carried_row := CarriedKeepsakeRow.new()
		carried_row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		carried_row.add_theme_stylebox_override("panel",Style.box_style(Color("#152534"),Style.GOLD_DIM,6,10,8))
		ks_box.add_child(carried_row)
		carried_row.mouse_filter = Control.MOUSE_FILTER_PASS
		carried_row.tooltip_text = "%s · %s\n%s\n从第 11 关起，你有机会招募这位搭档。" % [item.name, item.order, Keepsakes.guide_for_run(id,run)]
		var line := HFlowContainer.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_theme_constant_override("h_separation", 10)
		line.add_theme_constant_override("v_separation", 4)
		carried_row.add_child(line)
		line.add_child(Keepsakes.icon_view(id))
		var title := inline_label(item.name if Keepsakes.rank(id)<=1 else "%s · %d档" % [item.name,Keepsakes.rank(id)], 15, Style.GOLD)
		title.add_theme_color_override("font_outline_color", Color("#50300b"))
		line.add_child(title)
		carried_row.mouse_entered.connect(func(): title.add_theme_constant_override("outline_size", 3))
		carried_row.mouse_exited.connect(func(): title.add_theme_constant_override("outline_size", 0))
		line.add_child(Style.make_badge("搭档：" + "、".join(names), Style.CYAN_BG, Style.CYAN_DIM, Style.CYAN, 12))
		var delay := Keepsakes.opening_cooldown(slot,run)
		line.add_child(Style.make_badge("开场可用" if delay == 0 else "开场冷却 %d 秒" % delay, Style.OK_BG if delay == 0 else Style.BG_SUB, Style.OK_DIM if delay == 0 else Style.BORDER, Style.OK if delay == 0 else Style.TEXT_DIM, 12))
	if run.phase=="ready":
		ks_box.add_child(label("出发时没带的信物，要在本轮救到曾获救的联络人，或等对方赴约支援后，才能补带。",13,Style.TEXT_DIM))
		var equip_flow:=flow(ks_box,8,8)
		for owner_id:String in Keepsakes.ITEMS:
			if Keepsakes.can_equip(run,owner_id):
				var item:Dictionary=Keepsakes.ITEMS[owner_id]
				var equip_button:=button(equip_flow,"携带"+item.name,equip_keepsake.bind(owner_id),"gold_soft",13,34)
				equip_button.icon=Keepsakes.icon(owner_id)
				equip_button.add_theme_constant_override("icon_max_width",28)
				equip_button.tooltip_text=Keepsakes.guide_for_run(owner_id,run)
				Dot.mark(equip_button,true,"本轮可补带")

	var meta_box:=panel(body,Color("#112332"),Style.CYAN_DIM,0,0,14,10)
	meta_box.add_child(label(Income.summary(run,MetaProgress),14,Style.GOLD))
	if Income.has_pending(run,MetaProgress):button(meta_box,"重试发放局外奖励",retry_income,"gold_soft",13,32)
	var sale:Dictionary=run.get("last_auto_sale",{})
	if not sale.is_empty():meta_box.add_child(label("最近自动出售：%d 名多余步兵 → +%d 补给（第 %d 关营地）"%[sale.count,sale.supplies,sale.stage],13,Style.CYAN))
	meta_box.add_child(label("本轮继承出征时的养成；临时天赋、特装与装备不写回局外。战场资金每关重置，补给跨关保留。",13,Style.TEXT_DIM))

func retry_income() -> void:
	if Expedition.flush_income():Expedition.error=""
	build()

func free_refresh_available() -> bool:
	return Expedition.state.get("phase", "") == "ready" and Expedition.refresh_price() == 0 and Expedition.refresh_slots() > 0

func build_tabs() -> void:
	var run:Dictionary=Expedition.state
	var reminder:=Attention.summary(run) if run.phase=="ready" else ""
	if not reminder.is_empty():Dot.mark(button(body,reminder+" · 前往军团",change_tab.bind(2),"gold_soft",13,32),true,reminder)
	var tab_shell:=Style.make_surface(Style.BG_SUB,Style.BORDER,6,8,6)
	body.add_child(tab_shell)
	var tabs:=flow(tab_shell,8,6)
	for index in 5:
		var is_active:bool=(tab==index) if run.phase=="ready" else (index==4 and selection_report_open)
		var entry:=button(tabs,["战区路线","军需商店","军团与天赋","藏品与记录","战报与收获"][index],change_tab.bind(index),"tab_active" if is_active else "tab_idle",14,34)
		entry.disabled=tab==index if run.phase=="ready" else index!=4 or selection_report_open
		if index == 1:
			Dot.mark(entry, free_refresh_available(), "免费刷新可用")
		elif index == 4:
			var can_equip := Keepsakes.ITEMS.keys().any(func(id:String): return Keepsakes.can_equip(run,id))
			Dot.mark(entry,can_equip,"有可补带的信物")
		else:
			Dot.mark(entry,index==2 and not reminder.is_empty(),reminder)
	if run.phase in ["reward","event"]:
		var pending:=button(tabs,"战后奖励 · 待领取" if run.phase=="reward" else "战后事件 · 待选择",change_tab.bind(5),"gold_soft" if selection_report_open else "tab_active",14,34)
		pending.disabled=not selection_report_open
		Dot.mark(pending,true,Attention.summary(run))

func change_tab(index:int) -> void:
	if Expedition.state.get("phase","") in ["reward","event"]:
		selection_report_open=index==4
		scroll.scroll_vertical=0
	else:tab=index
	build()

func new_run() -> void:
	keepsake_values.clear()
	for id:String in Keepsakes.carried(Expedition.state):
		if Keepsakes.owned(id) and keepsake_values.size()<Keepsakes.slot_limit(Expedition.departure_cycle()):
			keepsake_values.append(id)
	show_new=true;build()

func build_start() -> void:
	if opening.is_empty():
		opening = custom_opening()
		if opening.is_empty():
			opening = Campaign.STARTERS[country_value][0].units.duplicate()

	# 一、作战阵营、英雄与快速编成预设卡片
	var top_cfg:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,14,12)
	var cfg_flow:=flow(top_cfg,18,10)

	# 阵营分段胶囊
	var fac_col:=VBoxContainer.new()
	fac_col.add_theme_constant_override("separation",6)
	cfg_flow.add_child(fac_col)
	fac_col.add_child(inline_label("作战阵营",13,Style.TEXT_SUB))
	var fac_row:=row(fac_col,6)
	for ci in 2:
		var cname:String=["美国","苏俄"][ci]
		var sel:bool=(country_value==cname)
		var cbtn:=button(fac_row,("★ " if sel else "")+cname,country_changed.bind(ci),"cyan" if (sel and ci==0) else ("danger" if (sel and ci==1) else "ghost"),14,34)
		cbtn.custom_minimum_size.x=88

	# 英雄选择区
	var hero_col:=VBoxContainer.new()
	hero_col.add_theme_constant_override("separation",6)
	cfg_flow.add_child(hero_col)
	hero_col.add_child(inline_label("指挥英雄（不占部署点）",13,Style.TEXT_SUB))
	var hero_row:=row(hero_col,8)
	var hero:=OptionButton.new();hero.add_item("不携带英雄");hero.set_item_metadata(0,"")
	hero.add_theme_constant_override("icon_max_width",28)
	for id:String in Expedition.heroes(country_value):
		hero.add_icon_item(preload("res://scripts/ui/hero_portraits.gd").texture(id),str(MetaProgress.Academy.HEROES[id]));hero.set_item_metadata(hero.item_count-1,id)
		hero.get_popup().set_item_icon_max_width(hero.item_count-1,28)
		if id==hero_value:hero.select(hero.item_count-1)
	Style.style_option_button(hero,14)
	hero.custom_minimum_size.x=176
	hero.item_selected.connect(func(index:int):
		hero_value = str(hero.get_item_metadata(index))
		save_opening_choice())
	hero_row.add_child(hero)

	# 快速编成预设区
	var pre_col:=VBoxContainer.new()
	pre_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pre_col.add_theme_constant_override("separation",6)
	cfg_flow.add_child(pre_col)
	pre_col.add_child(inline_label("快速编成预设",13,Style.TEXT_SUB))
	var presets:=flow(pre_col,8,6)
	for index in Campaign.STARTERS[country_value].size():
		var preset_units:Dictionary=Campaign.STARTERS[country_value][index].units
		var is_match:bool=(opening==preset_units)
		button(presets,str(Campaign.STARTERS[country_value][index].name),select_preset.bind(index),"cyan" if is_match else "normal",13,32)
	var saved := custom_opening()
	var recall := button(presets, "自定义", func(): opening = saved.duplicate(); build(), "cyan" if (not saved.is_empty() and opening==saved) else "normal", 13, 32)
	recall.disabled = saved.is_empty()
	recall.tooltip_text = "先调整部队数量，再保存自定义编成" if saved.is_empty() else "使用已保存的%s编成" % country_value
	button(presets, "保存为自定义", save_custom_opening, "ghost", 13, 32)

	# 二、出发信物配置卡片
	var cycle:=Expedition.departure_cycle()
	var ks_panel:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,14,12)
	var ks_head:=flow(ks_panel,10,4)
	ks_head.add_child(inline_label("出发信物配置",16,Style.GOLD))
	ks_head.add_child(Style.make_badge(Keepsakes.slot_hint(cycle,keepsake_values.size()),Style.GOLD_BG,Style.GOLD_DIM,Style.GOLD,12))
	var gifts:=grid(ks_panel,4,240)
	var owned_ks:=0
	for id:String in Keepsakes.ITEMS:
		if not Keepsakes.owned(id):continue
		owned_ks+=1
		var selected:bool=id in keepsake_values
		var full_locked:bool=not selected and keepsake_values.size()>=Keepsakes.slot_limit(cycle)
		var chip:=Style.make_surface(Color("#1b2e3d") if selected else Style.BG_DARK_CARD,Style.GOLD if selected else Style.BORDER_SOFT,6,8,6)
		if full_locked:chip.modulate.a=0.58
		gifts.add_child(chip)
		var choice:=CheckBox.new()
		choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		choice.icon=Keepsakes.icon(id)
		choice.add_theme_constant_override("icon_max_width",28)
		choice.add_theme_font_size_override("font_size",13)
		choice.add_theme_color_override("font_color",Style.GOLD_BRIGHT if selected else Style.TEXT)
		choice.add_theme_color_override("font_pressed_color",Style.GOLD_BRIGHT)
		choice.add_theme_color_override("font_hover_color",Color.WHITE)
		choice.add_theme_color_override("font_disabled_color",Style.TEXT_DIM)
		choice.text=Keepsakes.ITEMS[id].name if Keepsakes.rank(id)<=1 else "%s · %d档" % [Keepsakes.ITEMS[id].name,Keepsakes.rank(id)]
		var partners:=PackedStringArray()
		for uid:String in Keepsakes.ITEMS[id].partners:partners.append(Army.training_name(uid))
		choice.tooltip_text=Keepsakes.guide_for_run(id,{})+"\n第 11 关起可招募："+"、".join(partners)
		choice.button_pressed=selected
		choice.disabled=full_locked
		choice.toggled.connect(toggle_keepsake.bind(id))
		chip.add_child(choice)
	if owned_ks==0:
		ks_panel.add_child(label("尚未获得指挥官信物；在远征中结识并救援战区联络人后即可解锁。",13,Style.TEXT_DIM))

	# 三、初始军团兵种卡片网格（去除 .0 小数、胶囊羁绊、精致 − / + 步进器）
	var army_head:=flow(body,12,4)
	army_head.add_child(inline_label("初始军团 · 4000 部署点",20,Style.GOLD))
	army_head.add_child(label("选择 1～4 种兵种；基地设施和矿车另行提供，每关另配一艘气垫运输船。",13,Style.TEXT_SUB))

	var units:=grid(body,3,330)
	for id:String in Campaign.opening_units(country_value):
		var cnt:int=int(opening.get(id,0))
		var unit_cost:int=int(round(float(GameData.get_unit(id).cost)))
		var active:bool=cnt>0
		var box:=panel(units,Style.BG_CARD if active else Style.BG_DARK_CARD,Style.CYAN if active else Style.BORDER,0,4 if active else 0,12,10)
		var top_line:=row(box,10)
		icon(top_line,id)
		var title_col:=VBoxContainer.new()
		title_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		title_col.add_theme_constant_override("separation",4)
		top_line.add_child(title_col)
		title_col.add_child(label("%s · %d 点"%[Army.training_name(id),unit_cost],16,Color.WHITE if active else Style.TEXT_SUB))
		var sub_badges:=flow(title_col,6,4)
		sub_badges.add_child(Style.make_badge("单价 %d"%unit_cost,Style.GOLD_BG,Style.GOLD_DIM,Style.GOLD,11))
		if active:
			sub_badges.add_child(Style.make_badge("小计 %d"%(unit_cost*cnt),Style.OK_BG,Style.OK_DIM,Style.OK,11))

		# 羁绊胶囊
		var tags_flow:=flow(box,5,4)
		for tkey:String in Army.tags(id,Expedition.state):
			tags_flow.add_child(Style.make_badge(str(Army.TRAITS[tkey].name),Style.CYAN_BG,Style.CYAN_DIM,Style.CYAN,11))
		box.add_child(label("战地支援对全军生效",11,Style.TEXT_DIM))

		# 定制战术步进器底条（彻底替代原生 SpinBox）
		var step_bar:=Style.make_surface(Style.BG_SUB,Style.BORDER_SOFT,5,10,6)
		box.add_child(step_bar)
		var step_row:=row(step_bar,6)
		var qty_lbl:=inline_label("编入数量",12,Style.TEXT_DIM)
		qty_lbl.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		step_row.add_child(qty_lbl)
		var minus_btn:=button(step_row,"−",func(): opening_step(id,-1),"stepper",15,28)
		minus_btn.custom_minimum_size=Vector2(34,28)
		minus_btn.disabled=cnt<=0
		var num_box:=Style.make_surface(Color("#132535"),Style.CYAN if active else Style.BORDER,4,10,3)
		num_box.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		num_box.custom_minimum_size=Vector2(44,28)
		step_row.add_child(num_box)
		var num_lbl:=UiKit.make_label(str(cnt),15,Color.WHITE if active else Style.TEXT_DIM)
		num_lbl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		num_lbl.autowrap_mode=TextServer.AUTOWRAP_OFF
		num_box.add_child(num_lbl)
		var plus_btn:=button(step_row,"+",func(): opening_step(id,1),"cyan" if cnt<6 else "stepper",15,28)
		plus_btn.custom_minimum_size=Vector2(34,28)
		plus_btn.disabled=cnt>=6

	# 四、底部出征决策面板（4000 部署点进度条 + 高亮出征主按钮）
	var foot:=panel(body,Color("#0d1a26"),Style.GOLD_DIM,2,0,16,12)
	budget=label("",16,Style.GOLD);foot.add_child(budget)
	budget_bar=Style.make_progress(4000.0,0.0,Style.GOLD,10)
	foot.add_child(budget_bar)
	refresh_budget()
	foot.add_child(label("选择 1～4 种兵种；基地设施和矿车另行提供，每关另配一艘气垫运输船。英雄不占部署点。出征后先选一件起始战术装备。",13,Style.TEXT_SUB))
	var cta_row:=flow(foot,10,8)
	var start_btn:=button(cta_row,"开始 %d 关远征"%Campaign.TOTAL,request_start,"gold",16,42)
	start_btn.custom_minimum_size.x=196
	if not Expedition.state.is_empty():
		button(cta_row,"返回当前远征",cancel_new,"ghost",14,42)

func opening_step(id:String,delta:int) -> void:
	var next_val:=clampi(int(opening.get(id,0))+delta,0,6)
	opening[id]=next_val
	build()

func show_unread_gifts() -> void:
	for owner_id:String in Keepsakes.ITEMS:
		var history := Keepsakes.receipts(owner_id)
		for i in history.size():
			var receipt: Dictionary = history[i]
			if receipt.get("camp_read",false):continue
			var frame:=GiftNotice.gift_panel()
			body.add_child(frame)
			var card:=VBoxContainer.new()
			card.add_theme_constant_override("separation",8)
			frame.add_child(card)
			card.add_child(GiftNotice.heading(owner_id,i+1))
			card.add_child(label(Keepsakes.story(owner_id,i+1),15))
			card.add_child(label(Keepsakes.guide_for_run(owner_id,Expedition.state),14,Style.CYAN))
			button(card,"收好信物" if i == 0 else "读过这次再会",acknowledge_gift.bind(receipt,frame),"gold_soft",14,34)

func acknowledge_gift(receipt:Dictionary,card:Control) -> void:
	receipt["camp_read"]=true
	if MetaProgress.save():
		card.hide()
	else:
		receipt.erase("camp_read")
		show_error("没能保存这段赠礼记录，请重试。")

func show_unread_futuretech() -> void:
	for frag: Dictionary in FutureTechStory.unread_fragments():
		var frame := UiKit.make_panel(FutureTechStory.PANEL_BG, FutureTechStory.PANEL_BORDER, 6, 2, 16)
		frame.name = "FutureTechFragmentCard_" + str(frag.id)
		body.add_child(frame)
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 8)
		frame.add_child(card)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 16)
		card.add_child(head)
		var p_tex := FutureTechStory.npc_portrait(str(frag.npc))
		if p_tex != null:
			var p_frame := UiKit.make_panel(Color("#09131e"), FutureTechStory.CYAN, 4, 1, 3)
			p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			head.add_child(p_frame)
			var portrait := TextureRect.new()
			portrait.texture = p_tex
			portrait.custom_minimum_size = Vector2(84, 84)
			portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			p_frame.add_child(portrait)
		var meta_col := VBoxContainer.new()
		meta_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_col.add_theme_constant_override("separation", 4)
		head.add_child(meta_col)
		var npc := FutureTechStory.npc_def(str(frag.npc))
		meta_col.add_child(label("白频加密残片破译 [%02d/%d]" % [int(frag.index), FutureTechStory.TOTAL_FRAGMENTS], 15, FutureTechStory.CYAN))
		meta_col.add_child(label("《%s》 · %s" % [str(frag.title), str(frag.code)], 22, FutureTechStory.WHITE))
		meta_col.add_child(label("截获对象：%s（%s）" % [str(npc.get("name", "")), FutureTechStory.display_title(str(frag.npc))], 14, FutureTechStory.ACCENT))
		card.add_child(UiKit.divider())
		card.add_child(label("【战场异常通话】\n%s" % str(frag.get("collect_dialogue", "")), 15, FutureTechStory.ACCENT))
		card.add_child(UiKit.divider())
		card.add_child(label(str(frag.get("dossier_header", "")), 15, FutureTechStory.CYAN))
		card.add_child(label(str(frag.get("dossier_body", "")), 15, Color("#eaf2fa")))
		if not str(frag.get("footnote", "")).is_empty():
			card.add_child(label(str(frag.get("footnote", "")), 14, Style.GOLD))
		button(card, "收进加密档案", acknowledge_futuretech_fragment.bind(str(frag.id), frame), "cyan", 14, 34)
	if FutureTechStory.has_unread_truth():
		var rev := FutureTechStory.revelation()
		var frame := UiKit.make_panel(FutureTechStory.TRUTH_BG, FutureTechStory.TRUTH_BORDER, 6, 2, 18)
		frame.name = "FutureTechTruthCard"
		body.add_child(frame)
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 10)
		frame.add_child(card)
		card.add_child(label("◈ 10 / 10 白幕残片全部校验通过 · 终极真相已解封 ◈", 16, FutureTechStory.CYAN))
		card.add_child(label(str(rev.get("title", "")), 28, FutureTechStory.WHITE))
		card.add_child(label(str(rev.get("summary", "")), 16, Color("#e8f2fc")))
		card.add_child(UiKit.divider())
		for scene_row: Dictionary in rev.get("scenes", []):
			var s_row := HBoxContainer.new()
			s_row.add_theme_constant_override("separation", 14)
			card.add_child(s_row)
			var s_tex := FutureTechStory.npc_portrait(str(scene_row.get("npc", "")))
			if s_tex != null:
				var pf := UiKit.make_panel(Color("#09131e"), FutureTechStory.PANEL_BORDER, 3, 1, 3)
				pf.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				s_row.add_child(pf)
				var pr := TextureRect.new()
				pr.texture = s_tex
				pr.custom_minimum_size = Vector2(72, 72)
				pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				pf.add_child(pr)
			var s_col := VBoxContainer.new()
			s_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s_col.add_theme_constant_override("separation", 4)
			s_row.add_child(s_col)
			s_col.add_child(label(str(scene_row.get("heading", "")), 16, FutureTechStory.CYAN))
			s_col.add_child(label(str(scene_row.get("dialogue", "")), 15, FutureTechStory.WHITE))
		card.add_child(UiKit.divider())
		card.add_child(label(str(rev.get("truth_dossier", "")), 15, Color("#dce9f5")))
		button(card, "铭记真相 · 归档终极卷宗", acknowledge_futuretech_truth.bind(frame), "gold", 15, 38)

func acknowledge_futuretech_fragment(frag_id: String, card: Control) -> void:
	if FutureTechStory.mark_fragment_read(frag_id):
		card.hide()
	else:
		show_error("没能保存加密残片阅读记录，请重试。")

func acknowledge_futuretech_truth(card: Control) -> void:
	if FutureTechStory.mark_truth_read():
		card.hide()
	else:
		show_error("没能保存真相归档状态，请重试。")

func toggle_keepsake(enabled:bool,id:String) -> void:
	if enabled and id not in keepsake_values and keepsake_values.size()<Keepsakes.slot_limit(Expedition.departure_cycle()):keepsake_values.append(id)
	elif not enabled:keepsake_values.erase(id)
	build()

func equip_keepsake(owner_id:String) -> void:
	confirm("本轮携带「%s」，直到这次远征结束。"%Keepsakes.ITEMS[owner_id].name,result_equip.bind(owner_id),"确认携带")

func result_equip(owner_id:String) -> void:
	result(Expedition.equip_keepsake(owner_id))

func opening_changed(value:float,id:String) -> void:
	opening[id]=int(value);refresh_budget()

func refresh_budget() -> void:
	var spent:=0
	for id:String in opening:spent+=int(round(float(GameData.get_unit(id).cost)))*int(opening[id])
	var problem:=Campaign.opening_error(country_value,opening)
	budget.text="已使用 %d / 4000 部署点    %s"%[spent,problem]
	budget.add_theme_color_override("font_color",Style.WARN if not problem.is_empty() else Style.GOLD)
	if is_instance_valid(budget_bar):
		budget_bar.value=clampf(float(spent),0.0,4000.0)
		var fill_sb:StyleBoxFlat=budget_bar.get_theme_stylebox("fill").duplicate()
		fill_sb.bg_color=Style.WARN if spent>4000 or not problem.is_empty() else Style.GOLD
		budget_bar.add_theme_stylebox_override("fill",fill_sb)

func custom_opening() -> Dictionary:
	var saved: Variant = opening_prefs.get_value("custom_army", country_value, {})
	if saved is Dictionary and Campaign.opening_error(country_value, saved).is_empty():
		return saved.duplicate()
	return {}

func save_custom_opening() -> void:
	var problem := Campaign.opening_error(country_value, opening)
	if not problem.is_empty():
		show_error(problem)
		return
	var previous: Variant = opening_prefs.get_value("custom_army", country_value, {})
	opening_prefs.set_value("custom_army", country_value, opening.duplicate())
	if opening_prefs.save(OPENING_PREFS) != OK:
		opening_prefs.set_value("custom_army", country_value, previous)
		show_error("自定义编成保存失败，请重试。")
		return
	build()
	budget.text += "　已保存%s自定义编成" % country_value

func select_preset(index:int) -> void:
	opening=Campaign.STARTERS[country_value][index].units.duplicate();build()

func country_changed(index:int) -> void:
	country_value = ["美国", "苏俄"][index]
	restore_opening_hero()
	save_opening_choice()
	opening = {}
	build()

func restore_opening_hero() -> void:
	var previous := ""
	if Expedition.state.get("country", "") == country_value:
		previous = str(Expedition.state.get("hero", ""))
	var remembered := str(opening_prefs.get_value("hero", country_value, previous))
	hero_value = remembered if remembered in Expedition.heroes(country_value) else ""

func save_opening_choice() -> void:
	opening_prefs.set_value("opening", "country", country_value)
	opening_prefs.set_value("hero", country_value, hero_value)
	if opening_prefs.save(OPENING_PREFS) != OK:
		push_warning("远征筹备选择保存失败")

func cancel_new() -> void:
	show_new=false;build()

func confirm(text:String,action:Callable,ok_text:="确认",danger:=false) -> void:
	var dialog:=Style.ConfirmOverlay.new()
	dialog.setup("确认远征选择",text,ok_text,"取消",danger,true)
	dialog.confirmed.connect(action)
	add_child(dialog)
	dialog.popup_centered(Vector2i(500,220))

func request_start() -> void:
	var problem:=Campaign.opening_error(country_value,opening)
	if not problem.is_empty():show_error(problem);return
	if Expedition.state.is_empty() and not FileAccess.file_exists(Expedition.FILE):start()
	else:confirm("开始后替换当前远征进度，局外养成保持。",start,"确认出征")

func start() -> void:
	if Expedition.start(country_value,hero_value,0,opening,keepsake_values):show_new=false;tab=0;build()
	else:notice.text=Expedition.error

func add_unit_source(box:VBoxContainer,run:Dictionary,id:String) -> void:
	if not GameData.unit_index.has(id):return
	var faction:=str(GameData.get_unit(id).get("faction",""))
	var names:Dictionary={"allied":"盟军","soviet":"苏军","yuri":"尤里"}
	if not names.has(faction) or faction==GameData.ra2_country_side(run.country):return
	var details:=PackedStringArray(["兵种来源：%s"%names[faction]])
	if id in run.get("training_permits",[]):
		var catalog_mod = preload("res://scripts/expedition/contact_catalog.gd")
		for person:Dictionary in catalog_mod.PEOPLE.values():
			if id in catalog_mod.permits_of(person):
				details.append("%s提供了训练许可。"%person.name)
				break
	if int(run.stage)>=11:
		for owner_id:String in Keepsakes.carried(run):
			var gift:Dictionary=Keepsakes.ITEMS.get(owner_id,{})
			if id in gift.get("partners",[]):
				details.append("携带「%s」，从第 11 关起可招募该兵种。"%gift.name)
	if id in run.get("licenses",[]):
		details.append("本轮已有生产许可，商店可刷出该兵种的强化。")
	else:
		details.append("招募后获得本轮生产许可。")
	box.add_child(label("\n".join(details),13,Style.CYAN))

func tag_text(id:String) -> String:
	var tags:=PackedStringArray()
	for key:String in Army.tags(id,Expedition.state):tags.append(Army.TRAITS[key].name)
	return "适用羁绊："+" · ".join(tags)+"；战地支援对全军生效"

func grade_frame(box:VBoxContainer,item:Dictionary,top_mode:=false) -> String:
	var grade:=Market.item_grade(Expedition.state,item)
	var shell:PanelContainer=box.get_parent()
	var style:StyleBoxFlat=shell.get_theme_stylebox("panel").duplicate()
	style.border_color=Color(Relics.COLORS[grade])
	if top_mode:
		style.border_width_top=4
		style.border_width_left=1
	else:
		style.border_width_left=4
	shell.add_theme_stylebox_override("panel",style)
	return grade

func card(parent:Node,item:Dictionary,action:Callable,caption:String,attention:bool=false,reward_mode:=false) -> VBoxContainer:
	var box:=panel(parent,Style.BG_CARD,Style.BORDER,4 if reward_mode else 0,0 if reward_mode else 4,12,10)
	box.custom_minimum_size.x=230
	var line:=row(box,10)
	var glyph:String={"firepower":"attack","armor":"guard","health":"heart","engines":"speed","infantry_fire":"infantry","infantry_health":"escort","vehicle_fire":"heavy","vehicle_health":"vehicle","crossfire":"focus","field_medic":"heal","emergency_position":"defense","mobile_magazine":"speed","breach_tools":"explosive","execution_plan":"sight","hunter_protocol":"exclusive","last_stand":"guard","veterans":"rank","repair":"build","medics":"heal","production":"queue","deployment":"coin","supplies":"coin","salvage":"reload","logistics":"tactics"}.get(str(item.id),"exclusive" if item.kind in ["native","specialization"] else "tactics")
	if item.kind=="relic":glyph=Relics.ITEMS[item.id].icon
	if item.kind=="trait_buff":glyph=str(Army.TRAITS[item.id].icon)
	icon(line,str(item.id) if GameData.unit_index.has(str(item.id)) else glyph,"hero" if item.kind=="hero" else "unit" if GameData.unit_index.has(str(item.id)) else "glyph")

	var grade:=grade_frame(box,item,reward_mode)
	var title:=Catalog.name_of(item)
	if not title.begins_with(grade+" · "):title=grade+" · "+title
	line.add_child(label(title,16,Color(Relics.COLORS[grade])))
	if item.kind=="relic" and Relics.ITEMS[item.id].has("max_level"):
		var cap:=int(Relics.ITEMS[item.id].max_level)
		var lv:=Relics.level(Expedition.state,item.id)
		box.add_child(Style.make_badge("当前 %d → %d / %d 层"%[lv,mini(cap,lv+1),cap],Style.BG_SUB,Relics.tint(item.id),Relics.tint(item.id),12))
	add_unit_source(box,Expedition.state,str(item.id))

	var desc_box:=panel(box,Style.BG_SUB,Style.BORDER_SOFT,0,0,10,8)
	if item.kind == "trait_buff":
		var count := int(Expedition.state.get("trait_buffs", {}).get(item.id, 0))
		var target := mini(9, count + int(item.get("levels", 1)))
		var lines := PackedStringArray()
		if count < target:
			lines.append("获得后 %d 层：%s" % [target, Army.Progress.summary(item.id, target)])
		else:
			lines.append("已满 9 层")
		var spec: Dictionary = Army.TRAITS[item.id]
		if count < 3: lines.append("3 层解锁：" + str(Army.Progress.OPENINGS[item.id]))
		if count < 6: lines.append("6 层解锁：" + str(spec.desc[3]))
		if count < 9: lines.append("9 层解锁：" + str(spec.desc[4]))
		desc_box.add_child(label("\n".join(lines), 13, Style.TEXT))
	else:
		desc_box.add_child(label(Catalog.description(item),13,Style.TEXT))
		var benefit:=Insights.audience(Expedition.state,item)
		if not benefit.is_empty():desc_box.add_child(label(benefit,13,Style.CYAN))
	if item.kind=="buff":
		var current_buff_level:=int(Expedition.state.get("buffs",{}).get(item.id,0))
		var gained_buff_levels:=maxi(1,int(item.get("levels",1)))
		box.add_child(Style.make_badge("当前等级 %d / 3 → 获得后 %d / 3"%[current_buff_level,mini(3,current_buff_level+gained_buff_levels)],Style.CYAN_BG,Style.CYAN_DIM,Style.CYAN,12))
	if GameData.unit_index.has(str(item.id)):box.add_child(label(tag_text(item.id),12,Style.CYAN))
	if item.kind=="native":box.add_child(label(preload("res://scripts/rules/skill_training.gd").talent_description(item.id),12,Style.TEXT_DIM))
	var cta_variant:="gold" if (reward_mode and grade=="传说") else ("cyan" if reward_mode else "cyan")
	var btn:=button(box,caption,action,cta_variant,14,36)
	btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Dot.mark(btn,attention,"奖励待领取")
	return box

func build_last_report(report:Dictionary) -> void:
	var rbox:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,14,10)
	var line:=row(rbox,10)
	line.add_child(label("第 %d 关战报 · %s"%[report.stage,Campaign.map_name(report.map)],17,Style.GOLD))
	var toggle:=Style.make_button("展开明细","ghost",13,30)
	line.add_child(toggle)
	rbox.add_child(label(Insights.headline(report),14,Style.CYAN))
	GiftNotice.add_report_rows(rbox,Expedition.state.id,report.stage)
	var details:=label(Insights.review_text(report),13,Style.TEXT)
	rbox.add_child(details)
	details.hide()
	toggle.pressed.connect(func():
		details.visible=not details.visible
		toggle.text="收起明细" if details.visible else "展开明细")

func build_rewards() -> void:
	var bonus_index:=Campaign.bonus_index(str(Expedition.state.get("reward_round","initial")))
	var rounds:=Campaign.bonus_rounds(int(Expedition.state.stage))
	var head_box:=panel(body,Color("#10202e"),Style.GOLD_DIM,0,4,14,12)
	var title_text:="额外 Buff · 第 %d / %d 轮 · %d 选一"%[bonus_index,rounds,Expedition.state.offers.size()] if bonus_index>0 else "选择一项本轮奖励 · %d 选一"%Expedition.state.offers.size()
	head_box.add_child(label(title_text,21,Style.GOLD))
	# 多轮步进指示器
	var steps_flow:=flow(head_box,8,6)
	var main_done:bool=bonus_index>0
	steps_flow.add_child(Style.make_badge(("✓ " if main_done else "▶ ")+"主奖励",Style.OK_BG if main_done else Style.GOLD_BG,Style.OK_DIM if main_done else Style.GOLD,Style.OK if main_done else Style.GOLD,12))
	if str(Expedition.state.get("reward_round",""))!="initial":
		for r in rounds:
			var r_idx:=r+1
			var done_r:bool=bonus_index>r_idx
			var cur_r:bool=bonus_index==r_idx
			steps_flow.add_child(Style.make_badge(("✓ " if done_r else ("▶ " if cur_r else ""))+"额外 Buff %d"%r_idx,Style.OK_BG if done_r else (Style.GOLD_BG if cur_r else Style.BG_SUB),Style.OK_DIM if done_r else (Style.GOLD if cur_r else Style.BORDER),Style.OK if done_r else (Style.GOLD if cur_r else Style.TEXT_DIM),12))
		steps_flow.add_child(Style.make_badge("战后事件",Style.BG_SUB,Style.BORDER,Style.TEXT_DIM,12))
	if Expedition.state.get("reward_round","")=="main":
		head_box.add_child(label("领取后还有 %d 次额外 Buff 选择。第 15 关胜利起每轮四选一；寻珍罗盘再增加一个选项。"%rounds,13,Style.TEXT_SUB))
	var choices:=grid(body,mini(4,maxi(3,Expedition.state.offers.size())),270)
	for index in Expedition.state.offers.size():
		card(choices,Market.reward_item(Expedition.state,Expedition.state.offers[index]),request_item.bind("reward",index,Expedition.reward_token()),"选取奖励",true,true)
	build_equipment()

func build_equipment() -> void:
	var run:Dictionary=Expedition.state
	var eq_shell:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,12,10)
	var head:=flow(eq_shell,10,6)
	button(head,("收起" if equipment_open else "展开")+"战术装备 · %d 种"%run.buffs.size(),func():equipment_open=not equipment_open;build(),"ghost",13,30)
	if not equipment_open:
		var preview_count:=0
		for id:String in run.buffs:
			if preview_count>=5:break
			head.add_child(Style.make_badge("%s Lv.%d"%[str(Catalog.BUFFS[id].name),int(run.buffs[id])],Style.BG_SUB,Style.BORDER_HI,Style.TEXT,12))
			preview_count+=1
		return
	eq_shell.add_child(label("战术装备 · 已拥有 %d 种 · 全部自动生效"%run.buffs.size(),17,Style.GOLD))
	eq_shell.add_child(label("装备数量不限，获得新装备直接装上；同名装备升级，最高 3 级。下方每级数值按等级叠加，本轮持续生效，不写回局外。",13,Style.TEXT_DIM))
	var eq_grid:=grid(eq_shell,3,300)
	for id:String in run.buffs:
		var box:=panel(eq_grid,Style.BG_SUB,Style.BORDER_SOFT,0,0,10,8)
		box.add_child(label(str(Catalog.BUFFS[id].name)+" · Lv.%d / 3"%int(run.buffs[id]),15,Style.GOLD))
		box.add_child(label(Catalog.description({"kind":"buff","id":id}),13,Style.TEXT))
		if id=="veterans":box.add_child(label("用于更快提升战场军衔；不增加攻防强化等级或自带天赋等级。",12,Style.TEXT_DIM))
		if run.phase=="ready":
			button(box,"出售 "+str(Catalog.BUFFS[id].name)+(" · 返还 70%" if run.get("rebuild_coupon",false) else " · 返还 30% / 免费每级24"),sell_equipment.bind(id),"ghost",12,30)
	if run.buffs.is_empty():eq_shell.add_child(label("暂无战术装备；从商店购买或战后奖励选择后即可自动生效。",13,Style.TEXT_SUB))

func request_item(kind:String,index:int,token:String="") -> void:
	if kind=="reward" and (Expedition.state.get("phase","")!="reward" or token!=Expedition.reward_token()):return
	if kind=="shop":
		var problem:=Expedition.purchase_problem(Expedition.state,index)
		if not problem.is_empty():show_error(problem);return
	var item:Dictionary=Market.reward_item(Expedition.state,Expedition.state.offers[index]) if kind=="reward" else Expedition.state.shop[index]
	var action:=apply_item.bind(kind,index,token)
	if item.get("enable_disabled",false):confirm("你在养成中关闭了这个自带天赋。确认仅在本轮启用？局外开关不变。",action,"确认启用")
	else:action.call()

func apply_item(kind:String,index:int,token:String="") -> void:
	var ok:bool=Expedition.choose(index,"",token) if kind=="reward" else Expedition.buy(index)
	result(ok)

func build_routes() -> void:
	var run:Dictionary=Expedition.state
	var head_flow:=flow(body,10,6)
	head_flow.add_child(inline_label(Campaign.title(run.stage)+" · "+Campaign.task_name(Campaign.task(run.stage),run.stage),20,Style.CYAN))
	var issue:=Army.roster_error(run)
	if not issue.is_empty():body.add_child(Style.make_badge(issue+"；请到「军团与天赋」整编。",Style.WARN_BG,Style.WARN_BORDER,Style.WARN,14))
	if not SchoolField.Book.met() and not SchoolField.shelter_intel(run):
		body.add_child(label("百合子线索 · 留意各战区的雨棚。战场情报达到 2 级后会直接标出位置。",14,SchoolField.PINK))
	if SchoolField.Book.recruited_before() and not run.get("yuriko_recruited",false):
		body.add_child(label(SchoolField.Book.RETURN_HINT,14,SchoolField.PINK))
	var choices:=grid(body,2,420)
	for index in run.routes.size():
		var route:Dictionary=run.routes[index]
		var is_elite:bool=bool(route.get("elite",false))
		var box:=panel(choices,Style.BG_CARD,Style.GOLD if is_elite else Style.BORDER_HI,4 if is_elite else 2,0,14,12)
		var card_head:=flow(box,8,4)
		card_head.add_child(label(route.title+(" · 精英" if is_elite else ""),19,Style.GOLD if is_elite else Color.WHITE))
		card_head.add_child(Style.make_badge("★ 精英战区" if is_elite else "常规战区",Style.GOLD_BG if is_elite else Style.BG_SUB,Style.GOLD if is_elite else Style.BORDER_HI,Style.GOLD if is_elite else Style.TEXT_SUB,11))

		var map_frame:=Style.make_surface(Color("#09161b"),Style.BORDER,5,4,4)
		box.add_child(map_frame)
		var preview=preload("res://scripts/ui/map_preview.gd").new();preview.custom_minimum_size=Vector2(280,142);map_frame.add_child(preview);preview.show_map(route.map,route.size)

		# 作战核心参数 KPI 盒
		var kpi_box:=panel(box,Style.BG_SUB,Style.BORDER_SOFT,0,0,10,8)
		var enemy_label:="、".join(Campaign.enemy_roster(str(route.enemy),int(route.get("enemy_count",1))))
		var income:=Income.quote(int(run.stage))
		kpi_box.add_child(label("敌军 %d 家（%s） · 我方 %d 家 · 多线额外 +%d 补给"%[route.get("enemy_count",1),enemy_label,1+route.get("support_contacts",[]).size(),route.get("front_bonus",0)],14,Style.GOLD))
		kpi_box.add_child(label("难度 %s · 开局资金 %d · 基础胜利补给 +%d（装备/藏品另计）"%[GameData.DIFFICULTY_NAMES[Campaign.difficulty(run.stage)],Campaign.funds(run.stage) + Campaign.EXTRA_FUNDS,Campaign.victory_supplies(run.stage,is_elite)],13,Style.TEXT))
		kpi_box.add_child(label("额外胜利收益：军需券 +%d · 战略核心 +%d"%[income.credits,income.cores],13,Style.GOLD))
		var patrol=preload("res://scripts/expedition/gdi_patrol.gd")
		var pledge:Dictionary=patrol.due(run)
		if not pledge.is_empty():
			kpi_box.add_child(label("开局支援 · "+patrol.name_of(pledge)+" · 绿色友军自主行动",13,Style.OK))
		for contact:Dictionary in route.get("support_contacts",[]):
			var same_game:bool=preload("res://scripts/expedition/rules.gd").contact_grants_build_rights(str(run.get("country","")),str(contact.get("country","")))
			var tag:="" if same_game else " · 跨作增援"
			kpi_box.add_child(label("友军参战：%s（%s） · 独立基地与生产%s"%[str(contact.name),str(contact.get("country","")),tag],13,Style.OK))

		# 主线任务与词条盒
		var mission_box:=panel(box,Color("#0f1e2b"),Style.BORDER_SOFT,0,0,10,8)
		mission_box.add_child(label("主线任务 · "+Campaign.task_name(route.task,run.stage),15,Color.WHITE))
		mission_box.add_child(label(str(route.condition.desc),13,Style.TEXT_SUB))
		mission_box.add_child(label(Campaign.map_description(route.map),12,Style.TEXT_DIM))
		if route.task in ["radar","supply","assault","annihilate","rescue"]:
			mission_box.add_child(label("可选：6 分钟内完成，额外 %d 补给。"%Campaign.OPTIONAL_SUPPLIES,13,Style.GOLD))
		var story:String=Campaign.task_description(route.task,run.stage)
		if route.task=="rescue":story="救出两组人员：医护组和失联侦察组；累计占领救援点即可完成，救援者将加入战场。"
		elif route.task=="research":story="分别接管两座研究所，每处单支部队需要 45 秒，多支更快，进度保留；每座为胜利补给 +40。"
		mission_box.add_child(label(story,13,Style.CYAN))
		if route.task=="boss":mission_box.add_child(label(boss_preview(run.stage),13,Style.WARN))
		var tactic:=preload("res://scripts/expedition/elite_tactics.gd").preview(str(route.get("elite_tactic","")))
		if not tactic.is_empty():mission_box.add_child(label(tactic,13,Style.WARN))
		if int(run.get("intel_stage",0))==int(run.stage):mission_box.add_child(label(Campaign.wave_intel(run.stage,route,int(run.get("cycle",1))),13,Style.CYAN))

		# 完整保留：绿色可动全息敌援预览（Research.GreenModel）
		preload("res://scripts/expedition/research.gd").intel_panel(self,box,run,route)

		# 支线、百合子与未来科技暗线线索区
		if route.get("bridge_support",false):
			preview.mark_broken_bridge=true
			box.add_child(label("工兵回援 · 蓝圈为可修复的侧桥。开局获赠工程师，进入维修小屋即可通行。",13,Style.CYAN))
		if not SchoolField.Book.met() and SchoolField.shelter_intel(run):
			var ybox:=panel(box,Color("#2b1826"),SchoolField.PINK,0,3,10,6)
			ybox.add_child(label(SchoolField.SHELTER+" · 派地面部队前往粉色标记，听到饭盒声后获胜。",14,SchoolField.PINK))
		if SchoolField.find_stage(run) and (SchoolField.Book.met() or run.get("yuriko_recruited",false)):
			var names:String=SchoolField.FINDS[SchoolField.find_kind(run)]
			var ybox2:=panel(box,Color("#2b1826"),SchoolField.PINK,0,3,10,6)
			ybox2.add_child(label("百合子支线 · "+names+"。派地面部队前往粉色标记，获胜后带回。",13,SchoolField.PINK))
		if FutureTechStory.stage_has_fragment(run):
			var ftbox:=panel(box,Style.CYAN_BG,FutureTechStory.CYAN,0,3,10,6)
			ftbox.add_child(label(FutureTechStory.route_clue(run),13,FutureTechStory.CYAN))

		var missions=preload("res://scripts/expedition/field_missions.gd")
		var cycle:=int(run.get("cycle",1))
		var field_kind:String=missions.candidate(run.seed,run.stage,route,cycle)
		var arrival:=preload("res://scripts/expedition/field_operations.gd").available_arrival(run.stage,run.get("field_contacts",[]))
		var bridge:bool=route.get("bridge_support",false)
		var slots:Array=missions.Assign.slots(arrival)
		var previews:PackedStringArray=[]
		if bridge:previews.append("抢修侧桥")
		if 0 in slots:previews.append("救援联络人（维修包 ×1，第 %d 关增援）"%arrival)
		if 1 in slots:
			var supply_run:bool=field_kind.is_empty() and int(run.stage)%2==0
			var job:String=missions.NAMES.get(field_kind,missions.BASIC_NAMES.cache if supply_run else missions.BASIC_NAMES.intel)
			if supply_run or field_kind in ["box","fieldshop"]:job+="（维修包 ×1）"
			elif field_kind=="fuel":job+="（可拆车换维修包）"
			previews.append(job)
		if not previews.is_empty():
			var side_flow:=flow(box,6,4)
			for p_item in previews:
				side_flow.add_child(Style.make_badge(p_item,Color("#12283a"),Color("#3b78a1"),UiKit.COL_SIDE_MISSION,12))
			box.add_child(label("可选支线（视可达地形部署）",11,Style.TEXT_DIM))
		var leads := []
		for slot: int in slots:
			var kind: String = "contact" if slot == 0 else field_kind
			if kind.is_empty():kind = "cache" if int(run.stage)%2==0 else "intel"
			leads.append({"kind":kind})
		preload("res://scripts/expedition/hero_field_stories.gd").assign(run, leads)
		for lead: Dictionary in leads:
			if lead.has("hero_chronicle"):
				box.add_child(label("同行委托 · "+preload("res://scripts/expedition/hero_field_stories.gd").chapter_hint(lead.hero_chronicle),13,Style.GOLD))
			if lead.has("hero_lead"):
				box.add_child(label("英雄线索 · %s\n%s 完成这条支线并获胜后入队。" % [preload("res://scripts/expedition/hero_field_stories.gd").name_of(lead.hero_lead), preload("res://scripts/expedition/hero_field_stories.gd").BOOK[lead.hero_lead].clue], 13, SchoolField.PINK if lead.hero_lead=="YURIKO" else Style.GOLD))

		var deploy_btn:=button(box,"部署到此战区",launch.bind(index),"gold" if is_elite else "cyan",15,40)
		deploy_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		deploy_btn.disabled=not issue.is_empty()
	build_arrivals()
	build_traits()

func build_arrivals() -> void:
	var plan:Array=preload("res://scripts/expedition/reinforcement_plan.gd").build(Expedition.state)
	var times:="暂无军团" if plan.is_empty() else "首批 %s · 到齐 %s"%[Insights.time_text(plan[0].due),Insights.time_text(plan[-1].due)]
	var abox:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,12,8)
	button(abox,("收起" if arrivals_open else "展开")+"增援 · "+times,func():arrivals_open=not arrivals_open;build(),"ghost",13,30)
	if not arrivals_open:return
	abox.add_child(label("出战增援时间表",18,Style.GOLD))
	abox.add_child(label("每关重新计时。自产单位可补同兵种的普通军团空位，下关随军团传送；没补进军团的单位不带回营地，也不能出售。",12,Style.TEXT_DIM))
	for id:String in Catalog.Heroes.owned(Expedition.state):
		var line:=row(abox,10);icon(line,id,"hero");line.add_child(label(MetaProgress.Academy.hero_label(id)+(" · 待救治" if id in Catalog.Heroes.wounded(Expedition.state) else " · 本关自动排队"),15,Style.GOLD))
	abox.add_child(label(Insights.arrival_text(Expedition.state),13,Style.TEXT))

func boss_preview(stage:int) -> String:
	return {5:"先破坏两座供能节点，再进攻指挥部。",10:"供能节点与机动防空配合；拆节点后突击指挥部。",15:"拆一个节点后，每 30 秒出现 12 秒攻击窗口；两个全拆永久解除护盾。",20:"指挥车每 30 秒在敌营附近转移；每拆一座节点，间隔增加 20 秒。可先做支线，击毁指挥车即过关。",25:"拆除双供能节点，突破钢铁壁垒；胜利后进入凶残 3 最终章。",30:"三阶段：拆除双节点 → 同时守住两点破盾，两点都增派守军可加快进度 → 摧毁指挥部。"}.get(stage,"")

func build_shop() -> void:
	var run:Dictionary=Expedition.state
	# 保留标题与紧凑刷新按钮为 body 直接相邻子节点，兼容布局回归断言
	body.add_child(label("军需商店 · 等级 %d"%(Campaign.chapter(run.stage)+1),22,Style.GOLD))
	var count:=Expedition.refresh_slots()
	var refresh_text:="全部已锁定" if count==0 else "刷新 · %s · 更换 %d 格"%["免费" if Expedition.refresh_price()==0 else "%d 补给"%Expedition.refresh_price(),count]
	var refresh_button := cost_button(body,refresh_text,refresh_shop,Expedition.refresh_price(),count>0,"gold" if free_refresh_available() else "normal")
	Dot.mark(refresh_button, free_refresh_available(), "免费刷新可用")

	# 紧凑后勤操作台面板（把折扣批处理、后勤服务、英雄救治和折叠规则收拢在一栏）
	var svc_box:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,12,10)
	var bar:=flow(svc_box,8,8)
	if Expedition.bargain_level()>=1:
		var locks:=Expedition.lockable_discounts().size()
		var lock_button:=button(bar,"一键锁定打折商品 · %d 件"%locks,func():result(Expedition.lock_discounts()),"normal",13,34)
		lock_button.disabled=locks==0
		if Expedition.bargain_level()>=2:
			var quote:=Expedition.plan_discount_purchases(run.duplicate(true))
			var purchase_text:="一键购买打折商品 · 0 件" if quote.count==0 else ("一键购买打折商品 · %d 件 · %d 补给"%[quote.count,quote.cost] if quote.cost>0 else "一键购买打折商品 · %d 件 · 首购免单"%quote.count)
			var purchase:=button(bar,purchase_text,request_discount_purchase.bind(quote),"cyan",13,34)
			purchase.disabled=quote.count==0
			if quote.cost>0:purchase.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("supplies")
			purchase.tooltip_text="按货架顺序购买，跳过补给不足或当前无法购买的商品。"
	cost_button(bar,"整备全军 · %d"%Expedition.repair_price(),repair,Expedition.repair_price())
	cost_button(bar,"维修包 · 40",service.bind("kit","","a"),40)
	var has_manual:bool=bool(run.get("relics",{}).get(Growth.RELIC,false))
	var manual_btn:=cost_button(bar,("已持有 · " if has_manual else "购买藏品 · ")+Growth.RELIC_NAME+("" if has_manual else " · 40"),service.bind("relic","","a"),Growth.RELIC_PRICE,not has_manual,"gold_soft" if not has_manual else "normal")
	manual_btn.tooltip_text=Growth.RELIC_NAME+"：每关免费强化一个兵种一次；攻防各 +1 级，最高 5 级，独立于战术装备。"
	for id:String in Catalog.Heroes.wounded(run):
		var rescue_btn:=cost_button(bar,"救治 "+str(MetaProgress.Academy.HEROES[id])+" · 60",rescue.bind(id),60,true,"danger")
		Dot.mark(rescue_btn,true,"英雄待救治")
	button(bar,"收起商店规则" if shop_rules_open else "? 商店规则",func():shop_rules_open=not shop_rules_open;build(),"ghost",13,34)
	if shop_rules_open:
		svc_box.add_child(label(Growth.RELIC_NAME+"：每关免费强化一个兵种一次；攻防各 +1 级，最高 5 级，独立于战术装备。",13,Style.GOLD))
		svc_box.add_child(label("每店首次刷新免费，之后 "+("5／10／15 封顶（暗线地图）" if Relics.owned(run,"bargain_map") else "10／20／30 封顶")+"。同一营地每个兵种只能招募一次，普通、定向和特装共用次数，刷新不重置。出战名额已满时，新兵留在预备队。锁定不限数量，可全部锁定并跨店保留；全部锁定时暂停刷新，保留免费次数与补给。黄色定向商品跟随标记羁绊。未锁定的末格优先提供未持有藏品，专属藏品按已有兵种筛选。同一件商品每店只出现一次；可升级装备显示购买前后等级，满级不可购买。",13,Style.TEXT_DIM))

	var choices:=grid(body,3,330)
	for index in run.shop.size():
		var item:Dictionary=run.shop[index]
		var problem:=Expedition.purchase_problem(run,index)
		var level_text:=""
		if item.kind=="buff":
			var current:=int(run.buffs.get(item.id,0))
			level_text="Lv.%d → Lv.%d / 3"%[current,mini(3,current+int(item.get("levels",1)))]
		var price:=Market.shelf_price(run,item)
		var price_text:="首购免费（原售 %d 补给）"%price if Expedition.free_shelf_purchase(run) else "%d 补给"%price
		var caption:="本营地已招募" if Market.recruit_bought(run,item) else ("已售罄" if item.sold else "购买 · "+price_text)
		var display:=item
		if Market.is_recruit(item) and not item.sold:
			var new_recruits:=Market.recruit_count(run,item)
			if new_recruits>0:
				caption="招募 %d 个 · %s"%[new_recruits,price_text]
				display=item.duplicate();display.recruit_count=new_recruits
			else:caption="该兵种已满员"
		var box:=card(choices,display,request_item.bind("shop",index),caption)
		var purchase:Button=box.get_child(box.get_child_count()-1)
		if not item.sold and not Expedition.free_shelf_purchase(run) and price>0:
			purchase.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("supplies")
		if item.get("discounted",false) and problem.is_empty():
			Style.style_button(purchase,"gold",14,36)
		if Market.is_recruit(item):
			box.add_child(label("已持有 %d / %d · 含出战与预备"%[Army.quantity(run,item.id),Army.limit(item.id)],13,Style.TEXT_SUB))
		purchase.name="PurchaseButton";purchase.disabled=not problem.is_empty()
		if not level_text.is_empty():box.add_child(label(level_text,13,Style.GOLD))
		if not problem.is_empty():
			box.add_child(label(problem,13,Style.WARN if not item.sold else Style.TEXT_DIM))
		if item.get("targeted",false):
			box.add_child(Style.make_badge("★ 定向羁绊",Style.GOLD_BG,Style.GOLD_DIM,Style.GOLD,11))
		var locked:bool=item.get("locked",false)
		var lock_button:=button(box,"解除锁定" if locked else "锁定商品",lock_shop.bind(index),"gold_soft" if locked else "ghost",13,30)
		lock_button.name="LockButton"
		lock_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		lock_button.disabled=not Expedition.can_lock_shop(index)
		if locked:
			lock_button.icon=Glyph.texture("lock")
			lock_button.add_theme_constant_override("icon_max_width",18)
		# 让购买与锁定按钮始终位于卡片最底部，保持 box.get_node("PurchaseButton"/"LockButton") 直接子节点契约
		box.move_child(purchase,box.get_child_count()-2)
		box.move_child(lock_button,box.get_child_count()-1)
		preload("res://scripts/expedition/shop_card.gd").apply(box,index,bool(item.sold),problem)
		if not Market.is_recruit(item) or price>0:
			preload("res://scripts/expedition/shop_card.gd").add_discount(box,item,price if price<int(item.price) else -1)
		if item.get("fresh_stock", false) and not item.sold:
			preload("res://scripts/expedition/shop_card.gd").add_new_badge(box)
	build_equipment()
	build_traits()

func build_event() -> void:
	var run:Dictionary=Expedition.state
	var available:Array=[]
	for index in run.event.choices.size():
		if run.event.choices[index].item.kind!="equipment_slot":available.append(index)
	var head_box:=panel(body,Color("#10202e"),Style.CYAN_DIM,0,4,14,12)
	head_box.add_child(label("战后事件 · "+str(run.event.name),22,Style.CYAN))
	head_box.add_child(label("本关奖励已领取。以下 %d 项只能选择一项，完成后进入第 %d 关营地；退出重进会保留当前事件。"%[available.size(),run.stage],14,Style.TEXT_SUB))
	var choices:=grid(body,2,380)
	for index:int in available:
		var choice:Dictionary=run.event.choices[index]
		var box:=panel(choices,Style.BG_CARD,Style.BORDER,0,4,14,12)
		var heading:=row(box,10)
		var item:Dictionary=choice.item
		match item.kind:
			"supplies": icon(heading,"supply_crate","glyph")
			"repair_kit": icon(heading,"heal","glyph")
			"refresh_token": icon(heading,"reload","glyph")
			_: icon(heading,str(item.id))
		var grade:=grade_frame(box,item)
		heading.add_child(label(grade+" · "+str(choice.label),17,Color(Relics.COLORS[grade])))
		var cost:int=choice.cost
		var kits:int=choice.get("kit_cost",0)
		var cost_badge_text:="免费" if cost==0 and kits==0 else ("消耗 %d 维修包"%kits if kits>0 else "消耗 %d 补给"%cost)
		box.add_child(Style.make_badge(cost_badge_text,Style.OK_BG if cost==0 and kits==0 else (Style.WARN_BG if kits>0 else Style.GOLD_BG),Style.OK_DIM if cost==0 and kits==0 else (Style.WARN_BORDER if kits>0 else Style.GOLD_DIM),Style.OK if cost==0 and kits==0 else (Style.WARN if kits>0 else Style.GOLD),12))
		add_unit_source(box,run,str(item.id))
		var desc_panel:=panel(box,Style.BG_SUB,Style.BORDER_SOFT,0,0,10,8)
		desc_panel.add_child(label(Catalog.description(choice.item),14,Style.TEXT))
		if choice.item.kind=="native":desc_panel.add_child(label(preload("res://scripts/rules/skill_training.gd").talent_description(choice.item.id),12,Style.TEXT_DIM))
		if kits>0:
			box.add_child(label("维修包：持有 %d 个 · 需要 %d 个%s"%[run.kits,kits," · 数量不足" if run.kits<kits else ""],13,Style.WARN if run.kits<kits else Style.TEXT_SUB))
		var caption:="选择" if cost==0 and kits==0 else "选择 · %d 补给"%cost if kits==0 else "选择 · %d 维修包"%kits
		var choice_button:=cost_button(box,caption,event_choice.bind(index,Expedition.event_token()),cost,run.kits>=kits and not (choice.item.kind=="reinforce" and Expedition.refill_count(run,choice.item.id)<=0),"gold" if kits>0 else ("cyan" if cost>0 else "normal"))
		choice_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if kits>0:choice_button.icon=preload("res://scripts/ui/resource_cost_icon.gd").texture("kits","supplies" if cost>0 else "")
		Dot.mark(choice_button,not choice_button.disabled,"战后事件待选择")

func build_traits() -> void:
	var run:Dictionary=Expedition.state
	var thead:=flow(body,10,4)
	thead.add_child(inline_label("羁绊进度 · 悬停查看详情",17,Style.GOLD))
	thead.add_child(label("3／6／9 层解锁构筑效果；标记最多两项，仅影响奖励方向。",13,Style.TEXT_DIM))
	var choices:=grid(body,3,300)
	for key:String in Army.TRAITS:
		var tile:=preload("res://scripts/expedition/trait_card.gd").new()
		choices.add_child(tile);tile.setup(key,run);tile.tracking_requested.connect(track.bind(key))

func build_army() -> void:
	var run:Dictionary=Expedition.state
	var roster_issue:=Army.roster_error(run)
	if not roster_issue.is_empty():body.add_child(Style.make_badge(roster_issue,Style.WARN_BG,Style.WARN_BORDER,Style.WARN,15))
	var plan:=Army.deployment(run)
	var capacity:=Campaign.population(run.stage)
	var stat_box:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,14,10)
	stat_box.add_child(label("出战编制 %d / %d · 出战人数 %d / %d · 预备 %d 个"%[run.active_roster.size(),Campaign.slots(run),capacity-int(plan.remaining),capacity,plan.reserve.size()],17,Style.GOLD))
	stat_box.add_child(Style.make_progress(float(maxi(1,capacity)),float(capacity-int(plan.remaining)),Style.CYAN,8))
	stat_box.add_child(label("出战与预备兵种可互换：把一方拖到另一方，或依次点击两者。拖到「拖回预备栏」可单独撤下。",13,Style.CYAN))

	var board:=preload("res://scripts/expedition/roster_box.gd").new()
	board.name="FormationBox"
	board.changed.connect(result,CONNECT_DEFERRED)
	body.add_child(board)

	var tips_box:=panel(body,Style.BG_SUB,Style.BORDER_SOFT,0,0,12,8)
	tips_box.add_child(label("点卡片右侧的 − 或 +，每次调整 1 个出战单位。减到 0 会腾出编制格。出战人数受本章上限限制。出战与预备合计，步兵每种最多持有 8 人，其他兵种最多 4 个；限造兵种按其限额。",13,Style.TEXT_SUB))
	tips_box.add_child(label("攻防分别按局外等级 ÷ 4 四舍五入带入，最高 5 级。每次强化攻防各 +1，相当于局外各 +4 级；不回写局外。",12,Style.TEXT_DIM))
	if run.get("relics",{}).get(Growth.RELIC,false):
		tips_box.add_child(Style.make_badge(Growth.RELIC_NAME+(" · 本关免费强化 1 次可用" if Growth.free_available(run) else " · 本关免费次数已使用，下关恢复"),Style.GOLD_BG if Growth.free_available(run) else Style.BG_PANEL,Style.GOLD if Growth.free_available(run) else Style.BORDER,Style.GOLD if Growth.free_available(run) else Style.TEXT_DIM,12))

	# 战术胶囊筛选器（替代原生 OptionButton）
	var filter_row:=flow(body,8,6)
	var filter_titles:=["全部军团","已出战","可强化","需补员"]
	for fi in filter_titles.size():
		button(filter_row,filter_titles[fi],func():army_filter=fi;build(),"cyan" if army_filter==fi else "ghost",13,32)

	var choices:=grid(body,3,340)
	var free_upgrades:=Attention.free_units(run)
	var free_refills:=Attention.free_refills(run)
	for id:String in Army.available(run):
		if army_filter==1 and id not in run.active_roster:continue
		if army_filter==2 and not Growth.can_upgrade(run,id):continue
		if army_filter==3 and Expedition.refill_count(run,id)<=0:continue
		var talent:=Market.talent_item(run,id)
		var is_spec:bool=not talent.is_empty() and talent.kind=="specialization"
		var box:=panel(choices,Style.BG_CARD,Style.GOLD if is_spec else Style.BORDER,0,0,12,10)
		var line:=row(box,10)
		icon(line,id)
		var unit_name:=label(Army.training_name(id)+" ×"+str(Army.quantity(run,id)),17,Color.WHITE)
		unit_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		unit_name.autowrap_mode=TextServer.AUTOWRAP_OFF
		line.add_child(unit_name)
		var badge:=button(line,"￥",request_dismiss.bind(id),"gold_soft",13,28)
		badge.custom_minimum_size=Vector2(28,28)
		badge.tooltip_text="遣散 1 个%s，获得 %d 补给"%[Army.training_name(id),Catalog.dismissal_value(id)]
		badge.accessibility_name=badge.tooltip_text

		for special:Dictionary in run.special_squads:
			if special.id==id and int(special.count)>0:
				box.add_child(Style.make_badge("特装 %s ×%d · 全部天赋与同兵种共享"%[["","I","II","III"][special.tier],special.count],Style.GOLD_BG,Style.GOLD_DIM,Style.GOLD,12));break

		box.add_child(label(tag_text(id),12,Style.CYAN))
		add_unit_source(box,run,id)

		# 攻防双进度条盒
		var atk_lv:=Growth.level(run,id,"atk")
		var def_lv:=Growth.level(run,id,"def")
		var growth_box:=panel(box,Style.BG_SUB,Style.BORDER_SOFT,0,0,10,8)
		growth_box.add_child(label("攻击 %d / 5 级 · 防御 %d / 5 级"%[atk_lv,def_lv],14,Style.GOLD))
		var atk_row:=row(growth_box,8)
		atk_row.add_child(inline_label("攻",12,Style.GOLD))
		atk_row.add_child(Style.make_progress(5.0,float(atk_lv),Style.GOLD,7))
		var def_row:=row(growth_box,8)
		def_row.add_child(inline_label("防",12,Style.CYAN))
		def_row.add_child(Style.make_progress(5.0,float(def_lv),Style.CYAN,7))
		growth_box.add_child(label("局外攻击 %d / 20 · 防御 %d / 20，开局攻防各 %d 级"%[Growth.source_level(run,id,"atk"),Growth.source_level(run,id,"def"),Growth.starting_level(run,id)],12,Style.TEXT_DIM))
		growth_box.add_child(label(Army.Talents.summary(run,id),12,Style.CYAN))

		var can_upgrade:=Growth.can_upgrade(run,id)
		var is_free_up:bool=can_upgrade and Growth.free_available(run)
		var upgrade:=cost_button(box,("攻防强化 +1 · "+("本关免费" if Growth.free_available(run) else str(Growth.PRICE)+" 补给")) if can_upgrade else Growth.upgrade_problem(run,id),upgrade_unit.bind(id,Growth.price(run)),Growth.price(run),can_upgrade,"gold" if is_free_up else "cyan")
		upgrade.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Dot.mark(upgrade,id in free_upgrades,"本关免费强化待使用")

		var refill:=Expedition.refill_count(run,id)
		var refill_button:=cost_button(box,"补员 +%d · "%refill+("免费" if run.repair_coupon else "40 补给") if refill>0 else "补员 · 人数已满",service.bind("refill",id,"a"),0 if run.repair_coupon else 40,id in run.licenses and refill>0,"gold" if (run.repair_coupon and refill>0) else "normal")
		refill_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Dot.mark(refill_button,id in free_refills,"本关免费补员待使用")

		if not talent.is_empty():
			var tbox:=panel(box,Color("#0e1c28"),Style.GOLD_DIM if is_spec else Style.BORDER_SOFT,0,0,10,8)
			if is_spec:
				tbox.add_child(label("天赋专精 · 本兵种二选一",14,Style.GOLD))
				tbox.add_child(label("当前天赋已满 3 级，下面是额外能力。覆盖本轮全部"+Army.training_name(id)+"及后续招募；本轮不能更换，其他兵种可独立选择。",12,Style.TEXT_DIM))
				for branch:String in ["a","b"]:
					var bcard:=panel(tbox,Color("#152838"),Style.BORDER_HI,0,0,8,6)
					bcard.add_child(label(Market.specialization_description(id,branch),12,Style.TEXT))
					var sbtn:=cost_button(bcard,"选择"+("阵地" if branch=="a" else "机动")+"专精 · 200 补给",request_native.bind(id,branch),int(talent.price),true,"gold_soft")
					sbtn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			else:
				tbox.add_child(label(Market.description(talent),12,Style.TEXT_SUB))
				var nbtn:=cost_button(tbox,Catalog.name_of(talent)+" · "+str(talent.price)+" 补给",request_native.bind(id,"a"),int(talent.price),true,"cyan")
				nbtn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if run.specializations.has(id):
			var chosen_box:=panel(box,Style.GOLD_BG,Style.GOLD_DIM,0,0,10,8)
			chosen_box.add_child(label("已选天赋专精 · 本轮全体同兵种生效",14,Style.GOLD))
			chosen_box.add_child(label(Market.specialization_description(id,str(run.specializations[id])),12,Style.TEXT))
	build_traits()

func request_native(id:String,branch:String) -> void:
	var item:=Market.talent_item(Expedition.state,id)
	if item.get("enable_disabled",false):confirm("这个自带天赋在养成里已关闭。仅为本轮启用并保留已拥有的等级？",service.bind("native",id,branch),"确认启用")
	else:service("native",id,branch)

func request_dismiss(id:String) -> void:
	confirm("遣散 1 个"+Army.training_name(id)+"，获得 %d 补给；优先移除普通单位，同类优先低军衔；不会遣散英雄。"%Catalog.dismissal_value(id),dismiss.bind(id),"确认遣散",true)

func build_contact_archive() -> void:
	preload("res://scripts/expedition/field_guide.gd").add_archive(body)

func build_gain_summary(full:bool) -> void:
	var entries:Array=Expedition.state.get("gain_journal",[])
	if entries.is_empty():return
	var parent:Container=body
	if full:
		var fold:=FoldableContainer.new()
		fold.title="本轮收获记录 · 共 %d 条"%entries.size()
		fold.folded=false
		Style.style_foldable(fold,15)
		body.add_child(fold)
		parent=VBoxContainer.new()
		parent.add_theme_constant_override("separation",6)
		fold.add_child(parent)
	else:
		var recent_box:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,12,8)
		recent_box.add_child(label("最近收获",16,Style.GOLD))
		parent=recent_box
	var last_stage:=-1
	for index in range(entries.size()-1,-1,-1):
		var entry:Dictionary=entries[index]
		if not full and index<entries.size()-3:break
		if full and last_stage!=int(entry.stage):
			last_stage=entry.stage
			parent.add_child(label("第 %d 关"%last_stage,16,Style.GOLD))
		var prefix:="" if full else "第 %d 关 · "%entry.stage
		if entry.kind=="dialogue":
			var parts:=str(entry.text).split("\n",true,1)
			var story:=FoldableContainer.new()
			story.title=prefix+"新对话 · "+parts[0]
			story.folded=true
			Style.style_foldable(story,14)
			parent.add_child(story)
			if parts.size()>1:story.add_child(label(parts[1],14,Style.TEXT))
			continue
		var line:=row(parent,8)
		var specs:Dictionary=Relics.ITEMS if entry.kind=="relics" else Army.TRAITS if entry.kind=="trait_buffs" else Catalog.BUFFS
		var item:Dictionary=specs[entry.id]
		if entry.kind=="relics":icon(line,item.icon,"glyph",22)
		var category:String={"relics":"藏品","buffs":"战术装备","trait_buffs":"羁绊"}[entry.kind]
		var change:="新获得" if int(entry.before)==0 else "升层"
		var levels:="第 %d 层"%entry.after if int(entry.before)==0 else "%d → %d 层"%[entry.before,entry.after]
		if entry.kind=="relics" and not item.has("max_level"):levels=""
		line.add_child(label(prefix+change+category+" · "+item.name+(" · "+levels if levels!="" else ""),14,Style.TEXT))

func build_history() -> void:
	build_gain_summary(true)
	build_contact_archive()
	var contacts:Array=Expedition.state.get("field_contacts",[])
	if not contacts.is_empty():
		var cbox:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,14,10)
		cbox.add_child(label("战区联络人 · 约定支援",18,Style.GOLD))
		for contact:Dictionary in contacts:
			var same_game:bool=preload("res://scripts/expedition/rules.gd").contact_grants_build_rights(str(Expedition.state.get("country","")),str(contact.get("country","")))
			var right_text:="同游戏：增援权 + 建造权" if same_game else "不同游戏：仅增援权"
			cbox.add_child(label("%s（%s）\n%s\n约定第 %d 关独立友军参战 · %s · %s"%[contact.name,str(contact.get("country","")),contact.bio,contact.stage,right_text,"待赴约" if int(contact.stage)>=int(Expedition.state.stage) else "已赴约"],13,Style.CYAN))
	var econ_box:=panel(body,Color("#112332"),Style.CYAN_DIM,0,0,14,10)
	econ_box.add_child(label(Insights.economy_text(Expedition.state),14,Style.GOLD))
	for report:Dictionary in Expedition.state.get("battle_reports",[]):
		var box:=panel(body,Style.BG_CARD,Style.BORDER,0,0,14,10)
		box.add_child(label("第 %d 关 · %s"%[report.stage,Campaign.map_name(report.map)],17,Style.GOLD))
		GiftNotice.add_report_rows(box,Expedition.state.id,report.stage)
		box.add_child(label(Insights.review_text(report),13,Style.TEXT))
	if not Expedition.state.history.is_empty():
		var hbox:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,14,10)
		hbox.add_child(label("关卡历史记录",17,Style.GOLD))
		for item:Dictionary in Expedition.state.history:
			hbox.add_child(label("第 %d 关 · %s · 补给 +%d"%[item.stage,Campaign.map_name(item.map),item.supplies]+Income.history_text(Expedition.state,item,MetaProgress),14,Style.TEXT))
	if not Expedition.state.buffs.is_empty():
		var bbox:=panel(body,Style.BG_PANEL,Style.BORDER,0,0,14,10)
		bbox.add_child(label("本轮装备",18,Style.GOLD))
		for id:String in Expedition.state.buffs:
			bbox.add_child(label(str(Catalog.BUFFS[id].name)+" Lv."+str(Expedition.state.buffs[id])+" · "+str(Catalog.BUFFS[id].desc),13,Style.TEXT))
	build_relics()

func build_relics() -> void:
	body.add_child(label("本轮圣遗物 · 持续藏品",20,Style.GOLD))
	body.add_child(label("持有即生效，独立于战术装备；标有层数的藏品可重复获得至满层，本轮结束后清空。单位专属效果也适用于同兵种的特装与英雄。商店、战后奖励及章节首领奖励可获取。",13,Style.TEXT_DIM))
	var choices:=grid(body,3,320)
	var count:=0
	for id:String in Expedition.state.get("relics",{}):
		if not Relics.owned(Expedition.state,id) or not Relics.ITEMS.has(id):continue
		count+=1
		var spec:Dictionary=Relics.ITEMS[id]
		var tint:Color=Relics.tint(id)
		var box:=panel(choices,Style.BG_CARD,tint,0,4,12,10)
		var line:=row(box,10);icon(line,str(spec.icon),"glyph",36)
		var suffix:=" · %d/%d 层"%[Relics.level(Expedition.state,id),spec.max_level] if spec.has("max_level") else ""
		line.add_child(label(Relics.grade(id)+" · "+str(spec.name)+suffix,16,tint))
		box.add_child(label(Relics.description(id),13,Style.TEXT))
		if id==Growth.RELIC:box.add_child(label("本关免费强化可用" if Growth.free_available(Expedition.state) else "本关免费强化已用，下关恢复",13,Style.CYAN))
	if count==0:body.add_child(label("尚未获得持续藏品。军需商店固定出售 40 补给的战地教范。",14,Style.TEXT_SUB))

func result(ok:bool) -> void:
	if ok:build()
	else:show_error(Expedition.error if not Expedition.error.is_empty() else "当前条件不满足")
func sell_excess_personnel() -> void:result(Expedition.sell_excess_personnel())

func dismiss(id:String) -> void:result(Expedition.dismiss(id,1))
func service(kind:String,id:String,branch:String) -> void:result(Expedition.service(kind,id,branch))
func upgrade_unit(id:String,expected_price:int) -> void:result(Expedition.service("training",id,"a",expected_price))
func event_choice(index:int,token:String="") -> void:result(Expedition.resolve_event(index,token))
func request_discount_purchase(quote:Dictionary) -> void:
	var purchase:=func():result(Expedition.buy_discounts(quote))
	if quote.confirm_talent:confirm("折扣商品中含有你在养成中关闭的天赋。确认购买并在本轮启用？",purchase,"确认购买")
	else:purchase.call()

func lock_shop(index:int) -> void:result(Expedition.lock_shop(index))
func track(key:String) -> void:result(Expedition.track_trait(key))
func refresh_shop() -> void:result(Expedition.refresh_shop())
func repair() -> void:result(Expedition.repair())
func rescue(id:String) -> void:result(Expedition.rescue_hero(id))
func launch(index:int) -> void:
	if Expedition.launch(index):enter_battle()
	else:notice.text=Expedition.error
func resume() -> void:
	if Expedition.prepare_battle():enter_battle()
	else:notice.text=Expedition.error
func enter_battle() -> void:
	get_tree().paused=false;load("res://scripts/ui/battle_loading.gd").open(get_tree())
func leave() -> void:get_tree().change_scene_to_file("res://scenes/main.tscn")

func sell_equipment(id:String) -> void:result(Expedition.sell_equipment(id))
