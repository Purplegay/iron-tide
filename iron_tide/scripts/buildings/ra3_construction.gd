extends RefCounted
## SovietCraneCommandSet, MAIN_STRUCTURE and OTHER_STRUCTURE each hold one live site.
const CRANE := "R3S_CRANE"
const YARD := "R3S_YARD"
const SOURCE := "soviet_builder"
const PAUSE := "soviet_build_paused"
const PRODUCTS := ["R3S_WALL","R3S_POWER","R3S_BARR","R3S_REF","R3S_FACT","R3S_NAV","R3S_AIR","R3S_REACTOR","R3S_LAB","R3S_SENTRY","R3S_AA","R3S_COIL","R3S_IRON","R3S_VAC"]

static func handles(id:String)->bool:
	return id==CRANE or id in PRODUCTS

static func builders(w,side:String="ally")->Array:
	var list: Array=[]
	for b in w._buildings_for_side(side):
		if w.actor_alive(b) and b.side==side and b.building_id in [YARD,CRANE] and not b.under_construction:
			list.append(b)
	return list

static func sites(w,category:String,side:String="ally")->Array:
	var list:Array=[]
	for b in w._buildings_for_side(side):
		if w.actor_alive(b) and b.side==side and b.under_construction and b.special.has(SOURCE) and w.structure_category(b.building_id)==category:
			list.append(b)
	return list

static func preferred(w,category:String):
	var key:="soviet_lane_"+category
	if not w.has_meta(key):return null
	var b=w.get_meta(key)
	if w.actor_alive(b) and b.side=="ally" and not b.under_construction:return b
	w.remove_meta(key)
	return null

static func choose(w,category:String,b)->void:
	var key:="soviet_lane_"+category
	if b==null:w.remove_meta(key)
	else:w.set_meta(key,b)
	if handles(w.armed_build):w.armed_build=""

static func online(b)->bool:
	return b.is_operational() and (b.building_id!=CRANE or not b._actor_power_low())

static func available(w,id:String):
	var category:String=w.structure_category(id)
	var selected=preferred(w,category)
	var occupied:=sites(w,category)
	for b in builders(w):
		if selected!=null and b!=selected:continue
		if b.building_id==CRANE and id not in PRODUCTS:continue
		if not online(b):continue
		var busy:=false
		for site in occupied:
			if site.special[SOURCE]==b:
				busy=true
				break
		if not busy:return b
	return null

static func reason(w,id:String)->String:
	var selected=preferred(w,w.structure_category(id))
	if selected!=null and selected.building_id==CRANE and id==CRANE:return "粉碎起重机只能由建造厂建造"
	if selected!=null and not online(selected):return "所选建造设施尚未恢复运行"
	if available(w,id)!=null:return ""
	return "当前建造线忙碌或停机，切换建造线或等待完工"

static func find_site(w,id:String):
	var category:String=w.structure_category(id)
	var selected=preferred(w,category)
	for site in sites(w,category):
		if site.building_id==id and (selected==null or site.special[SOURCE]==selected):return site
	return null

static func cancel(site, manual := false)->void:
	if not is_instance_valid(site) or not site.under_construction or not site.special.erase(SOURCE):return
	var w=site.battle
	var paid:float=site.special.get("soviet_paid",0.0)
	if paid>0.0:w.credit_side(site.side,paid)
	if manual:
		Ra2Sfx.play("MonumentCrumble", site.global_position)
	# Only transfer the model. Cancellation keeps its own refund and never ejects a crew.
	if (manual or site.build_elapsed > 0.0) and site._cnc4_model != null and site.is_inside_tree():
		preload("res://scripts/buildings/ra3_sale_fx.gd").play(site, manual)
	site._dead=true
	site.hide()
	site.queue_free()
	w.invalidate_building_membership()
	w.invalidate_ai_population()
	w.selected_walls.erase(site)
	w.rally_points.erase(site.get_instance_id())
	if w.hover_entity==site:w.hover_entity=null
	if w.selected_building==site:
		w.selected_building=null
		w._emit_selection()
	w._refresh_pathing()
	w.record_route_change(Placement.aabb(w.footprint_of(site),site.global_position))

static func running(site)->bool:
	var b=site.special[SOURCE]
	if not site.battle.actor_alive(b) or b.side!=site.side:
		cancel(site)
		return false
	return not site.special.get(PAUSE,false) and online(b)

static func progress(w,category:String)->Array:
	var selected=preferred(w,category)
	var jobs:Array=[]
	for site in sites(w,category):
		if selected!=null and site.special[SOURCE]!=selected:continue
		var b=site.special[SOURCE]
		jobs.append({"id":site.building_id,"time":site.build_total,"elapsed":site.build_elapsed,"cost":site.build_cost,"paid":site.special.get("soviet_paid",0.0),"paused":site.special.get(PAUSE,false),"offline":not w.actor_alive(b) or not online(b),"site":site})
	return jobs
