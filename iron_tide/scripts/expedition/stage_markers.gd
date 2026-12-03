extends RefCounted
## 复用小地图的目标状态和坐标，仅在透视战场投影。
static func markers(tasks) -> Array:
	var result:Array=[]
	var state:Dictionary=tasks.state
	for mark:Dictionary in tasks.minimap_markers():
		if mark.get("optional",false) and mark.status!="active":continue
		var key:=str(mark.key)
		if key.begins_with("point") and key.trim_prefix("point").is_valid_int():
			var i:=int(key.trim_prefix("point"))
			mark.radius=220.0 if state.kind in ["boss","defend"] else 180.0
			match state.kind:
				"capture":mark.meter=float(state.progress)/60.0
				"control":mark.meter=float(state.control_scores[i])/tasks.CONTROL_POINT_CAP
				"defend":mark.meter=float(state.relay_work[i/2])/20.0
				"research":mark.meter=float(state.labs[0 if i==0 else 1])/45.0
				"rescue":mark.meter=tasks.rescue_progress(i)
		elif key=="escort_raid":mark.radius=140.0
		result.append(mark)
	return result

static func draw(stage,canvas:Control,tasks) -> void:
	var font:=ThemeDB.fallback_font
	var bounds:=canvas.get_rect().grow(160.0)
	for mark:Dictionary in markers(tasks):
		var at:Vector2=stage.world_2d_to_screen(mark.position,0.5)
		if not at.is_finite() or not bounds.has_point(at):continue
		var ink:Color=mark.get("color",UiKit.COL_SIDE_MISSION if mark.get("optional",false) else Color("#ffda59"))
		if mark.status=="done":ink=Color("#80ef9a")
		if mark.status=="locked":ink=Color("#b5bbc7")
		if mark.has("countdown"):ink=Color.TOMATO
		stage.feedback.draw_ring(stage,canvas,mark.position,float(mark.get("radius",100.0)),ink)
		var label:=str(mark.title)
		if mark.get("tracked",false):label="追踪 · "+label
		if mark.status=="done":label="已完成 · "+label
		if mark.status=="locked":label="受保护 · "+label
		var meter:=clampf(float(mark.get("meter",0)),0.0,1.0)
		if mark.has("detail"):label+=" · "+str(mark.detail)
		elif mark.has("meter"):label+=" · %d%%"%floori(meter*100)
		var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+16.0
		var origin:=at-Vector2(width/2,56)
		canvas.draw_rect(Rect2(origin,Vector2(width,24)),Color("#081522e6"))
		canvas.draw_string(font,origin+Vector2(8,17),label,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)
		if mark.has("meter"):
			canvas.draw_rect(Rect2(origin+Vector2(0,24),Vector2(width,4)),Color("#192635"))
			canvas.draw_rect(Rect2(origin+Vector2(0,24),Vector2(width*meter,4)),ink)
