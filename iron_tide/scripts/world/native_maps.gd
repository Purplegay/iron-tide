extends RefCounted
## Retail map cells, not a procedural layout with a retail name.
const IDS := ["yr_isleland","yr_ice_age","yr_crctbrd","yr_deepfrze","yr_riverram","yr_mojosprt","yr_unrepent","yr_irvineca","yr_monsterm","yr_transylv","yr_highexpr","yr_moonpatr", "yr_hidvally", "yr_dunepatr", "yr_dryheat", "yr_groundze", "yr_fourcorners", "yr_tourofegypt", "yr_bayopigs", "yr_pacific", "yr_seaofiso", "yr_tsunami", "yr_potomac", "yr_amazon", "yr_lostlake", "yr_shrapnel", "yr_arena", "yr_oceansid", "yr_hills", "yr_valley", "yr_dustbowl", "yr_newhghts", "yr_hailmary", "yr_grinder", "ra3_infinity_isle"]
const OVERPASS_IDS := ["yr_all02umd", "yr_hills", "yr_amazon", "yr_bayopigs", "yr_grinder", "yr_pacific", "yr_potomac", "yr_seaofiso", "yr_unrepent"]
const NAMES := ["尤复 · Islands on the Land","尤复 · Ice Age","尤复 · Circuit Board","尤复 · 深度冻结","尤复 · 狂暴河流","尤复 · 魔力之魂","尤复 · 不屈战区","尤复 · 尔湾战区","尤复 · 巨兽战区","尤复 · 古堡战区","尤复 · 高爆战区","尤复 · 月面战区", "尤复 · 隐秘山谷", "尤复 · 沙丘巡逻", "尤复 · 干热沙地", "尤复 · 零点城区", "尤复 · 四角战区", "尤复 · 埃及之旅", "红警2 · 猪湾", "红警2 · 太平洋高地", "红警2 · 隔绝之海", "红警2 · 海啸", "红警2 · 波托马克河", "红警2 · 亚马孙河谷", "红警2 · 失落之湖", "红警2 · 弹片山", "红警2 · 竞技场", "红警2 · 海滨", "红警2 · 丘陵", "红警2 · 宝石谷", "红警2 · 沙尘盆地", "红警2 · 新高地", "红警2 · 孤注一掷", "红警2 · 绞肉机", "红警3 · 无限岛"]
const CELL := 55.0
const RAMP_CORNERS := [
	[0,0,0,0],[0,1,1,0],[0,0,1,1],[1,0,0,1],[1,1,0,0],
	[0,0,1,0],[0,0,0,1],[1,0,0,0],[0,1,0,0],[0,1,1,1],
	[1,0,1,1],[1,1,0,1],[1,1,1,0],
	[0,1,2,1],[1,0,1,2],[2,1,0,1],[1,2,1,0],
	[0,1,0,1],[1,0,1,0],[0,1,0,1],[1,0,1,0],
]
static var _cache:Dictionary={}

static func has(id:String) -> bool:return id in ["yr_all02umd","yr_sov07","yr_sov01","yr_sov02smd","yr_all07smd","yr_all01umd"] or id in IDS

static func data(id:String) -> Dictionary:
	if not has(id):return {}
	if not _cache.has(id):
		var row:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json"%id))
		if id == "yr_sov07": preload("res://scripts/world/head_games_sites.gd").native_catalog(row)
		var mask:=PackedByteArray();mask.resize(int(row.side)*int(row.side))
		var movement_land := PackedByteArray(); movement_land.resize(mask.size())
		var ramp_mask := PackedByteArray(); ramp_mask.resize(mask.size())
		var elevation_mask := PackedByteArray(); elevation_mask.resize(mask.size()); elevation_mask.fill(255)
		row.ore_ground = {}
		for tile:Array in row.cells:
			var kind:=int(tile[2])
			var index := int(tile[1])*int(row.side)+int(tile[0])
			movement_land[index] = kind
			elevation_mask[index] = int(tile[3])
			ramp_mask[index] = int(tile[6]) if tile.size() > 6 else 0
			if kind in [11, 12, 13, 14]: row.ore_ground[Vector2i(tile[0],tile[1])] = true
			# FinalAlert Defines.h: 0x0c is dirt road, NOT rock; 0x0f is impassable.
			# FinalAlert Loading.cpp also classifies the 0x0a shore type as water.
			mask[int(tile[1])*int(row.side)+int(tile[0])]=2 if kind in [9,10] else (4 if kind in [15,0,7] else 1)
		var settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/ore/%s.json" % id))
		var variants := {}
		for i in row.resources.size():
			var resource: Array = row.resources[i]
			variants[Vector2i(resource[0], resource[1])] = int(settings.variants[i]) - 1
		settings.variants = variants
		settings.theater = "ubn" if row.theater=="NEWURBAN" else str(row.theater).left(3).to_lower()
		settings.growth_seconds = float(settings.growth_frames) / BattleClock.RULE_TICKS_PER_SECOND
		settings.drill_seconds = INF if settings.drills.is_empty() else ceilf(1.0 / float(settings.drills[0][3])) / BattleClock.RULE_TICKS_PER_SECOND
		row.drill_cells = {}
		for drill: Array in settings.drills:
			var cell := Vector2i(drill[0], drill[1])
			row.ore_ground.erase(cell)
			row.drill_cells[cell] = true
		row.ore_rules = settings
		row.low_bridge_cells = {}
		row.bridge_base = {}
		var bridge_cells := {}
		var bridge_tile_by_cell := {}
		for tile:Array in row.bridges:
			var bcell := Vector2i(tile[0],tile[1])
			bridge_cells[bcell] = true
			bridge_tile_by_cell[bcell] = tile
			row.ore_ground.erase(bcell)
			var index:=int(tile[1])*int(row.side)+int(tile[0])
			row.bridge_base[bcell] = int(mask[index])
			if str(tile[2]).begins_with("LOBRDG"):
				row.low_bridge_cells[bcell] = true
				mask[index] = 1 # A low deck carries land traffic and closes the water lane.
			else:
				mask[index] = 1 | (mask[index] & 2)
		row.bridge_decks = []
		row.bridge_sections = {}
		row.bridge_section_by_cell = {}
		row.prebroken_bridge_cells = {}
		row.prebroken_bridge_sections = []
		row.prebroken_bridge_spans = {}
		for tile: Array in row.bridges:
			if str(tile[2]) in ["LOBRDG27", "LOBRDG28"]:
				row.prebroken_bridge_cells[Vector2i(tile[0], tile[1])] = true
		# Connected retail deck cells, cached with the map; never scan tiles per unit tick.
		while not bridge_cells.is_empty():
			var first: Vector2i = bridge_cells.keys()[0]
			var pending := [first]
			bridge_cells.erase(first)
			var comp_cells: Array[Vector2i] = []
			var has_sprite := false
			var bounds := Rect2(Vector2(first)*CELL,Vector2.ONE*CELL)
			while not pending.is_empty():
				var point: Vector2i = pending.pop_back()
				comp_cells.append(point)
				var ptile: Array = bridge_tile_by_cell[point]
				if not str(ptile[2]).begins_with("LOBRDG") or int(ptile[3]) == 1:
					has_sprite = true
				bounds = bounds.merge(Rect2(Vector2(point)*CELL,Vector2.ONE*CELL))
				for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var neighbor: Vector2i = point+offset
					if bridge_cells.erase(neighbor): pending.append(neighbor)
			if not has_sprite:
				# Retail maps occasionally leave orphan OverlayData 0/2 low-bridge footprints
				# on solid shore (e.g. yr_crctbrd y=128) with no visible center deck tile.
				# Exclude them so they never steal CABHUT repair bindings from real bridges.
				for orphan: Vector2i in comp_cells:
					var oidx := orphan.y * int(row.side) + orphan.x
					mask[oidx] = int(row.bridge_base[orphan])
					row.bridge_base.erase(orphan)
					row.low_bridge_cells.erase(orphan)
				continue
			row.bridge_decks.append(bounds)
			var overlay := str(bridge_tile_by_cell[first][2])
			var geometry = preload("res://scripts/world/bridge_sections.gd")
			var sections: Array = geometry.split(bounds,geometry.native_horizontal(overlay,bounds))
			row.bridge_sections[bounds] = sections
			var span_prebroken: Array = []
			for cell: Vector2i in comp_cells:
				var center := (Vector2(cell)+Vector2.ONE*0.5)*CELL
				for section: Rect2 in sections:
					if section.has_point(center):
						row.bridge_section_by_cell[cell] = section
						if row.prebroken_bridge_cells.has(cell):
							if not row.prebroken_bridge_sections.has(section):
								row.prebroken_bridge_sections.append(section)
							if not span_prebroken.has(section):
								span_prebroken.append(section)
						break
			if not span_prebroken.is_empty():
				row.prebroken_bridge_spans[bounds] = span_prebroken
		if id in OVERPASS_IDS:
			# High bridges span three raw lateral lanes. Keep original section keys for saves.
			row.deck_horizontal = {}
			row.deck_anchors = {}
			row.deck_entries = {}
			var terrain := {}
			for tile: Array in row.cells:
				terrain[Vector2i(tile[0],tile[1])] = tile
			for tile: Array in row.bridges:
				var anchor := Vector2i(tile[0],tile[1])
				if str(tile[2]).ends_with("2"): row.deck_horizontal[anchor] = true
				for lane in range(3):
					var lateral := Vector2i.DOWN if str(tile[2]).ends_with("2") else Vector2i.RIGHT
					var cell := anchor + lateral * (lane - (2 if id == "yr_all02umd" else 1))
					if not terrain.has(cell): continue
					row.deck_anchors[cell] = anchor
					if cell != anchor:
						var index := cell.y * int(row.side) + cell.x
						row.bridge_base[cell] = int(mask[index])
						row.bridge_section_by_cell[cell] = row.bridge_section_by_cell[anchor]
						mask[index] = 1 | (mask[index] & 2)
						row.ore_ground.erase(cell)
			for cell: Vector2i in row.deck_anchors:
				var anchor: Vector2i = row.deck_anchors[cell]
				
				var axis := Vector2i.RIGHT if row.deck_horizontal.has(anchor) else Vector2i.DOWN
				for direction in [axis,-axis]:
					var bank: Vector2i = cell + direction
					if row.deck_anchors.has(bank) or not terrain.has(bank): continue
					var tile: Array = terrain[bank]
					if int(tile[2]) == 11 and ((id == "yr_all02umd" and int(tile[3]) == 4 and int(tile[4]) in [277,279]) or (id != "yr_all02umd" and int(tile[4]) in [278,279,281,282,283,821,822,823,824,826])):
						row.deck_entries[bank] = true
		var bridge_cell_mask := PackedByteArray(); bridge_cell_mask.resize(mask.size())
		for bcell: Vector2i in row.bridge_base:
			bridge_cell_mask[bcell.y * int(row.side) + bcell.x] = 1
		if row.has("deck_entries"):
			for ecell: Vector2i in row.deck_entries:
				bridge_cell_mask[ecell.y * int(row.side) + ecell.x] = 1
		row.mask=mask
		row.movement_land = movement_land
		row.ramp_mask = ramp_mask
		row.elevation_mask = elevation_mask
		row.bridge_cell_mask = bridge_cell_mask
		_cache[id]=row
	return _cache[id]

static func slope_edge_passable(row: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	if a == b or row.is_empty(): return true
	var side := int(row.side)
	if a.x < 0 or a.y < 0 or a.x >= side or a.y >= side or b.x < 0 or b.y < 0 or b.x >= side or b.y >= side:
		return true
	var ia := a.y * side + a.x
	var ib := b.y * side + b.x
	var bmask: PackedByteArray = row.bridge_cell_mask
	if bmask[ia] != 0 or bmask[ib] != 0: return true
	var emask: PackedByteArray = row.elevation_mask
	var za := int(emask[ia])
	var zb := int(emask[ib])
	if za == 255 or zb == 255: return true
	var rmask: PackedByteArray = row.ramp_mask
	var ra := int(rmask[ia])
	var rb := int(rmask[ib])
	if za == zb and ra == 0 and rb == 0: return true
	if ra >= RAMP_CORNERS.size() or rb >= RAMP_CORNERS.size(): return absi(za - zb) <= 1
	var ca: Array = RAMP_CORNERS[ra]
	var cb: Array = RAMP_CORNERS[rb]
	var du := b.x - a.x
	var dv := b.y - a.y
	if du == 0 and dv == 1:
		return (za + int(ca[1]) == zb + int(cb[0])) and (za + int(ca[2]) == zb + int(cb[3]))
	if du == 0 and dv == -1:
		return (za + int(ca[0]) == zb + int(cb[1])) and (za + int(ca[3]) == zb + int(cb[2]))
	if du == 1 and dv == 0:
		return (za + int(ca[0]) == zb + int(cb[3])) and (za + int(ca[1]) == zb + int(cb[2]))
	if du == -1 and dv == 0:
		return (za + int(ca[3]) == zb + int(cb[0])) and (za + int(ca[2]) == zb + int(cb[1]))
	if du == 1 and dv == 1: return za + int(ca[1]) == zb + int(cb[3])
	if du == 1 and dv == -1: return za + int(ca[0]) == zb + int(cb[2])
	if du == -1 and dv == 1: return za + int(ca[2]) == zb + int(cb[0])
	if du == -1 and dv == -1: return za + int(ca[3]) == zb + int(cb[1])
	return absi(za - zb) <= 1

static func slope_gradient(layout: String, world_pos: Vector2) -> Vector2:
	if not has(layout): return Vector2.ZERO
	var row: Dictionary = data(layout)
	var side := int(row.side)
	var cx := floori(world_pos.x / CELL)
	var cy := floori(world_pos.y / CELL)
	if cx < 0 or cy < 0 or cx >= side or cy >= side: return Vector2.ZERO
	var idx := cy * side + cx
	if (row.bridge_cell_mask as PackedByteArray)[idx] != 0: return Vector2.ZERO
	var ramp := int((row.ramp_mask as PackedByteArray)[idx])
	if ramp <= 0 or ramp >= RAMP_CORNERS.size(): return Vector2.ZERO
	var c: Array = RAMP_CORNERS[ramp]
	# Corner order [NE, SE, SW, NW]: +u points east (NE/SE), +v points south (SE/SW).
	var du := float(int(c[0]) + int(c[1]) - int(c[2]) - int(c[3])) * 0.5
	var dv := float(int(c[1]) + int(c[2]) - int(c[0]) - int(c[3])) * 0.5
	return Vector2(du, dv)

static func cliff_blocks_los(layout: String, from_pos: Vector2, to_pos: Vector2) -> bool:
	if not has(layout): return false
	var row: Dictionary = data(layout)
	var side := int(row.side)
	var ca := Vector2i(floori(from_pos.x / CELL), floori(from_pos.y / CELL))
	var cb := Vector2i(floori(to_pos.x / CELL), floori(to_pos.y / CELL))
	if ca == cb or ca.x < 0 or ca.y < 0 or ca.x >= side or ca.y >= side or cb.x < 0 or cb.y < 0 or cb.x >= side or cb.y >= side:
		return false
	var emask: PackedByteArray = row.elevation_mask
	var za := int(emask[ca.y * side + ca.x])
	var zb := int(emask[cb.y * side + cb.x])
	if za == 255 or zb == 255: return false
	var ceiling := maxi(za, zb) + 2
	var dist := from_pos.distance_to(to_pos)
	var steps := int(dist / (CELL * 0.5))
	if steps < 2: return false
	var bmask: PackedByteArray = row.bridge_cell_mask
	for i in range(1, steps):
		var p := from_pos.lerp(to_pos, float(i) / float(steps))
		var cx := floori(p.x / CELL)
		var cy := floori(p.y / CELL)
		if (cx == ca.x and cy == ca.y) or (cx == cb.x and cy == cb.y): continue
		if cx < 0 or cy < 0 or cx >= side or cy >= side: continue
		var idx := cy * side + cx
		if bmask[idx] != 0: continue
		var zm := int(emask[idx])
		if zm != 255 and zm >= ceiling:
			return true
	return false

static func size_for(id:String) -> float:return float(data(id).side)*CELL

static func flags(id:String,point:Vector2) -> int:
	var row:=data(id)
	var x:=floori(point.x/CELL);var y:=floori(point.y/CELL)
	if x<0 or y<0 or x>=int(row.side) or y>=int(row.side):return 0
	return row.mask[y*int(row.side)+x]

# Older saves could place ships inside low bridges. Only relocate those hulls,
# after the restored buildings, occupants and water grid are all available.
static func recover_low_bridge_ships(world) -> void:
	if not has(world.map_layout()): return
	var deck_cells: Dictionary = data(world.map_layout()).low_bridge_cells
	if deck_cells.is_empty(): return
	for ship in world.units:
		if not world.actor_alive(ship) or not ship.is_naval or ship.is_amphibious or ship.embarked_in != null: continue
		var start_cell := Vector2i((ship.position / CELL).floor())
		if not deck_cells.has(start_cell) or world.path_service.in_naval_water(ship.position): continue
		var water := _free_water_near_deck(world, ship, start_cell)
		if water.is_finite():
			ship.position = water
			ship.reset_physics_interpolation()
			if not ship.has_move_order: ship.move_target = water

static func _free_water_near_deck(world, ship, start_cell: Vector2i) -> Vector2:
	for ring in range(1, 9):
		var best := Vector2.INF
		var best_distance := INF
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring: continue
				var point := (Vector2(start_cell + Vector2i(x,y)) + Vector2(0.5,0.5)) * CELL
				var distance: float = ship.position.distance_squared_to(point)
				if distance >= best_distance or not world.path_service.in_naval_water(point) or world.path_service.is_blocked(point, true): continue
				var occupied := false
				for other in world.units:
					if other == ship or not world.actor_alive(other) or other.embarked_in != null or other.is_air_target(): continue
					if point.distance_to(other.position) < ship.radius + other.radius:
						occupied = true
						break
				if not occupied:
					best = point
					best_distance = distance
		if best.is_finite(): return best
	return Vector2.INF

static func start(id:String,enemy:=false) -> Vector2:
	var points:Array=data(id).starts
	var first:=Vector2(points[0][1],points[0][2])*CELL
	if not enemy:return _spawn_clear(id,first)
	var farthest:=first
	for entry:Array in points:
		var point:=Vector2(entry[1],entry[2])*CELL
		if point.distance_squared_to(first)>farthest.distance_squared_to(first):farthest=point
	return _spawn_clear(id,farthest)

static func _spawn_clear(id:String,anchor:Vector2) -> Vector2:
	# Retail waypoints mark a starting area, not a guaranteed building footprint.
	for ring in range(12):
		for step in maxi(1,ring*8):
			var point:=anchor+Vector2.RIGHT.rotated(TAU*step/maxi(1,ring*8))*ring*CELL
			if clear_rect(id,Rect2(point-Vector2.ONE*100,Vector2.ONE*200)):return point
	return anchor

static func water(id:String) -> Array:
	# Merge adjacent equal row runs; the runtime shader does not create one node per cell.
	var row:=data(id);var result:Array=[];var previous:Dictionary={}
	for y in int(row.side):
		var current:Dictionary={};var x:=0
		while x<int(row.side):
			if (int(row.mask[y*int(row.side)+x])&2)==0:x+=1;continue
			var begin:=x
			while x<int(row.side) and (int(row.mask[y*int(row.side)+x])&2)!=0:x+=1
			var key:=Vector2i(begin,x)
			if previous.has(key):
				var index:int=previous[key];var rect:Rect2=result[index];rect.size.y+=CELL;result[index]=rect;current[key]=index
			else:
				current[key]=result.size();result.append(Rect2(begin*CELL,y*CELL,(x-begin)*CELL,CELL))
		previous=current
	return result

static func clear_rect(id:String,rect:Rect2,naval:=false) -> bool:
	var lo:Vector2i=Vector2i((rect.position/CELL).floor())
	var hi:Vector2i=Vector2i(((rect.end-Vector2.ONE*0.01)/CELL).floor())
	var row := data(id)
	var side := int(row.side)
	var required := 2 if naval else 1
	if lo.x < 0 or lo.y < 0 or hi.x >= side or hi.y >= side:
		return false
	var mask: PackedByteArray = row.mask
	var drills: Dictionary = row.drill_cells
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			if row.bridge_base.has(Vector2i(x,y)) or drills.has(Vector2i(x,y)) or (mask[y*side+x] & required) == 0:
				return false
	return true

static func populate(world) -> void:
	if not BattleSaves.pending.is_empty():return
	var row:=data(world.map_layout())
	var ore = load("res://scripts/world/native_ore.gd")
	ore.install_drills(world)
	for resource:Array in row.resources:
		ore.spawn(world, Vector2i(resource[0],resource[1]),str(resource[2]),int(resource[3]))
	world.allied_state.native_ore_version = 1
	# Preserve native neutral sites for which we have verified building art.
	for site:Array in row.structures:
		if world.map_layout()=="yr_all07smd" and GameData.building_index.has(str(site[0])) and not str(site[0]) in ["CAOILD","CAMACH","CATECH01"]: continue
		if world.map_layout()=="yr_sov02smd": continue # All 139 SOV02SMD retail structures are placed by DejaVu.setup with exact house/hp/tag.
		var id:String=site[0]
		if world.map_layout()=="yr_all01umd" and (not GameData.get_building(id).is_empty() or id.begins_with("CAPOWR0")):continue
		if world.map_layout()=="yr_sov01" and site[3]==0:continue
		if world.map_layout()=="yr_all02umd" and id=="CAOILD" and Vector2(site[1],site[2])==Vector2(60.5,48.5): continue # Enemy-owned well is placed by Hollywood.setup.
		var campaign_art:bool=false
		if world.map_layout()=="yr_all02umd":
			campaign_art=ResourceLoader.exists("res://assets/ra2/hollywood/city/"+id+".png")
		var ra3_site_art: bool = not RA2Art.ra3_map_site(id).is_empty()
		if not campaign_art and not ra3_site_art and not RA2Art.has_art(id) and RA2Art.allied_finale_site(id).is_empty():continue
		var point:=Vector2(site[1],site[2])*CELL
		var source:Dictionary=row.site_types[id]
		var dimensions:PackedStringArray=str(source.foundation).to_lower().split("x")
		if dimensions.size()==2 and not ra3_site_art:
			point+=Vector2(-(float(dimensions[1])-1),(float(dimensions[0])-1))*CELL*.5
		if world.map_layout() not in ["yr_all02umd","yr_sov07","yr_sov01","yr_all07smd","yr_all01umd"] and world.buildings.any(func(b):return b.position.distance_to(point)<b.radius+50):continue
		if id in ["CAOILD","CAHSE01","CABHUT"]:
			load("res://scripts/world/civilian_sites.gd").create(world,id,point)
		else:
			var definition:Dictionary={"id":id,"name":"中立建筑 · "+id,"faction":"civilian","hp":float(source.strength),"armor":"structure","ra2_armor":str(source.armor),"radius":38.0,"sight":float(source.sight)*CELL,"foundation":str(source.foundation),"cost":0,"power":0,"tags":["civilian"],"base_normal":false}
			if world.map_layout()=="yr_sov01":definition.name=preload("res://data/time_shift_assets.json").data.defs.get(id,{}).get("name","旧金山建筑")
			if world.map_layout()=="yr_sov07": definition.name=preload("res://scripts/world/head_games_sites.gd").NAMES.get(id,definition.name)
			# ALL02UMD disables occupation for these four original mission sites.
			var closed:bool = world.map_layout()=="yr_all02umd" and id in ["CALA05","CARUS08","CARUS10","CARUS11"]
			if str(source.canbeoccupied).to_lower()=="yes" and not closed:
				definition.garrison_slots=int(source.maxnumberoccupants)
				definition.garrison_weapons=GameData.get_building("NABNKR").garrison_weapons
				if id == "RA3_TIKIHUT":
					definition.fire_ports = preload("res://scripts/world/civilian_sites.gd").HOUSE_PORTS
			if str(source.get("capturable", "no")).to_lower() == "yes":
				definition.capturable = true
				definition.unsellable = true
			if id == "RA3_TIKIHUT":
				definition.name = "提基草屋"
			elif id == "RA3_OBSPOST":
				definition.name = "科技观察站"
			if not RA2Art.allied_finale_site(id).is_empty():
				definition.name={"CATECH01":"通讯站","CAMISC06":"营火","CAMISC03":"杂物堆","CAARMY01":"军用帐篷","CAARMY02":"军用帐篷","CARUFGL":"苏军旗帜","CAFRMB":"农舍","CAMACH":"科技维修厂"}.get(id,"中立建筑")
			if id in ["CAMISC01","CAMISC02"]:
				definition.name = "油桶堆" if id=="CAMISC01" else "油桶"
			if campaign_art: definition.hollywood_art=true
			var building:=Building.new()
			building.setup(definition,"neutral",point,world,true)
			world.Hollywood.configure_facility(building)
			world.add_child(building);world.buildings.append(building)
			building._buildup_play=-1
			if id == "RA3_TIKIHUT":
				building.special.occupants = []
		if world.map_layout() in ["yr_sov07","yr_sov01"] and site.size()>3:
			var placed = world.buildings.back()
			placed.hp = placed.max_hp * float(site[3]) / 256.0
	bind_bridge_huts(world)

# Retail huts are separate structures; associate each with its adjacent deck.
# Also called after snapshot restore, since older saves lack this association.
static func bind_bridge_huts(world) -> void:
	var decks: Array = data(world.map_layout()).bridge_decks
	for hut in world.buildings:
		if not world.actor_alive(hut) or hut.building_id != "CABHUT": continue
		var closest := Rect2()
		var distance := CELL * 4.0
		for span: Rect2 in decks:
			var reach: float = hut.position.distance_to(hut.position.clamp(span.position,span.end))
			if reach < distance:
				distance = reach
				closest = span
		if closest.has_area():
			hut.special.bridge_span = closest
			if not hut.special.has("bridge_repaired"): hut.special.bridge_repaired = true

static func find_base_site(world,anchor:Vector2,bid:String,miner_id:String="") -> Vector2:
	var poly := Building.placement_poly(GameData.get_building(bid))
	var footprint := Placement.aabb(poly)
	var apron := Rect2()
	if not miner_id.is_empty():
		apron = Building.refinery_apron(poly, float(GameData.get_unit(miner_id).radius))
	for ring in range(18):
		for step in maxi(1,ring*8):
			var point:Vector2=world.snap_build_pos(anchor+Vector2.RIGHT.rotated(TAU*step/maxi(1,ring*8))*ring*55)
			if apron.has_area():
				var work_area := Rect2(point + apron.position, apron.size)
				if not clear_rect(world.map_layout(), work_area):continue
				if world.buildings.any(func(b): return world.actor_alive(b) and work_area.intersects(Placement.aabb(b.footprint_poly(), b.position), true)):continue
			if clear_rect(world.map_layout(),Rect2(footprint.position+point,footprint.size)) and world._skirmish_spot_ok(point,90):return point
	return Vector2.INF
