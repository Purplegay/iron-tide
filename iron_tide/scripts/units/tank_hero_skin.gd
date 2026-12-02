extends RefCounted
## Separate hull/turret bakes in their own original VXL model coordinates.
## Default vehicle-portrait mode draws the full hard-surface PBR tank skin;
## switching to the unlocked driver NPC portrait restores the classic pixel-art hero skin.
const HULL := [preload("res://assets/cosmetics/skins/mtnk_hero_hull.png"),preload("res://assets/cosmetics/skins/htnk_hero_hull.png")]
const TURRET := [preload("res://assets/cosmetics/skins/mtnk_hero_turret.png"),preload("res://assets/cosmetics/skins/htnk_hero_turret.png")]
const HULL_LIGHT := [preload("res://assets/cosmetics/skins/mtnk_hero_hull_glow.png"),preload("res://assets/cosmetics/skins/htnk_hero_hull_glow.png")]
const TURRET_LIGHT := [preload("res://assets/cosmetics/skins/mtnk_hero_turret_glow.png"),preload("res://assets/cosmetics/skins/htnk_hero_turret_glow.png")]
const PIXEL_HULL := [preload("res://assets/cosmetics/skins/mtnk_hero_pixel_hull.png"),preload("res://assets/cosmetics/skins/htnk_hero_pixel_hull.png")]
const PIXEL_TURRET := [preload("res://assets/cosmetics/skins/mtnk_hero_pixel_turret.png"),preload("res://assets/cosmetics/skins/htnk_hero_pixel_turret.png")]
const PIXEL_HULL_LIGHT := [preload("res://assets/cosmetics/skins/mtnk_hero_pixel_hull_glow.png"),preload("res://assets/cosmetics/skins/htnk_hero_pixel_hull_glow.png")]
const PIXEL_TURRET_LIGHT := [preload("res://assets/cosmetics/skins/mtnk_hero_pixel_turret_glow.png"),preload("res://assets/cosmetics/skins/htnk_hero_pixel_turret_glow.png")]
static var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/cosmetics/skins/tank_hero_armor.json"))
const COLORS := [Color("#8df3ff"),Color("#ff764d")]
const Outline := preload("res://scripts/ui/unit_selection_outline.gd")

static func enabled(actor) -> bool:
	return actor.unit_id in ["MTNK","HTNK"] and actor.special.get("hero_skin",false) and actor._dying<=0 and not actor.special.has("hero_wreck")

static func is_pixel_variant(actor) -> bool:
	return enabled(actor) and bool(actor.special.get("hero_skin_pixel",false))

static func uses_full_pbr(actor) -> bool:
	return enabled(actor) and not is_pixel_variant(actor)

static func uses_3d(actor) -> bool:
	if not uses_full_pbr(actor):
		return false
	var key := "mtnk" if actor.unit_id == "MTNK" else "htnk"
	return HeroVehicle3DModel.available(key)

static func configure(actor, color: Color) -> void:
	if actor == null or actor.unit_id not in ["MTNK", "HTNK"]:
		return
	if uses_3d(actor):
		var key := "mtnk" if actor.unit_id == "MTNK" else "htnk"
		var m := HeroVehicle3DModel.attach(actor, key)
		if m != null:
			m.set_house_color(color)
			actor.material = null
			actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			m.tick_model(0.0)
	else:
		HeroVehicle3DModel.detach(actor)

static func tick(actor, dt: float) -> void:
	if actor == null:
		return
	var m := HeroVehicle3DModel.current(actor)
	if m == null and uses_3d(actor):
		var col: Color = actor._col if "_col" in actor else HouseColor.color_for_side(str(actor.side), "#57a8ff")
		configure(actor, col)
		m = HeroVehicle3DModel.current(actor)
	if m != null:
		m.tick_model(dt)

static func draw_3d(actor, alpha: float) -> bool:
	if not uses_3d(actor):
		return false
	var m := HeroVehicle3DModel.current(actor)
	if m == null:
		var col: Color = actor._col if "_col" in actor else HouseColor.color_for_side(str(actor.side), "#57a8ff")
		configure(actor, col)
		m = HeroVehicle3DModel.current(actor)
	if m == null:
		return false
	m.draw_on(actor, alpha, float(actor._visual_lift()))
	return true

static func draw_layer(actor,base:Vector2,frame:int,turret:bool,alpha:float) -> void:
	if not enabled(actor):return
	var index:=0 if actor.unit_id=="MTNK" else 1
	var pixel:=is_pixel_variant(actor)
	var anchor:Array=data.units[actor.unit_id].anchor
	var rect:=Rect2(base+Vector2(anchor[0]-48,anchor[1]-42)*actor.RA2_SPRITE_SCALE,Vector2(96,64)*actor.RA2_SPRITE_SCALE)
	var tile:=Rect2(Vector2(frame%8,frame>>3)*Vector2(384,256),Vector2(384,256))
	var tex: Texture2D = (PIXEL_TURRET[index] if turret else PIXEL_HULL[index]) if pixel else (TURRET[index] if turret else HULL[index])
	actor.draw_texture_rect_region(tex,rect,tile,Color(0.98,1,1,alpha))
	if not pixel:
		Outline.capture(actor,tex,rect,tile,alpha)
	var clock:=float(Time.get_ticks_msec())/1000.0
	var active:bool=actor.velocity.length_squared()>1 or is_instance_valid(actor.attack_target) or actor.selected
	var idle_glow:=0.20 if pixel else 0.22
	var intensity:float=(0.48+0.30*sin(clock*3.0+float(index))) if active else idle_glow
	var tint:Color=COLORS[index]
	tint.a=alpha*intensity
	var glow_tex: Texture2D = (PIXEL_TURRET_LIGHT[index] if turret else PIXEL_HULL_LIGHT[index]) if pixel else (TURRET_LIGHT[index] if turret else HULL_LIGHT[index])
	actor.draw_texture_rect_region(glow_tex,rect,tile,tint)
