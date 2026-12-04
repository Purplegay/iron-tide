extends RefCounted

# 只替换同类槽位，海军和精英战术附加队保持原样。
static func mix(ids:Array[String],cycle:int,stage:int,wave:int,ground_only:=false,opening:=false) -> void:
	if cycle<6:return
	var ground:=["TROOPER","BULLDOG"]
	if cycle>=8:ground.append_array(["HUNTER","WOLF","TITAN"])
	if cycle>=10:ground.append_array(["DEFENDER","SPARTAN","SHEPPARD","LANCER"])
	if cycle>=12 and stage>=11:ground.append_array(["MAMMOTH","RHINO","ARMADILLO"])
	if cycle>=15 and stage>=16:ground.append_array(["JUGGERNAUT","MASTODON","REFRACTOR"])
	var air:=["HURRICANE","PALADIN","ORCA"]
	if cycle>=12:air.append_array(["HAMMERHEAD","THUNDERHEAD"])
	if cycle>=15 and stage>=16:air.append("KODIAK")
	var slots:=[[],[]]
	var budget:=0
	for i in ids.size():
		var data:=GameData.get_unit(ids[i])
		var category:=GameData.unit_production_category(data)
		if category=="naval":continue
		budget+=int(data.get("cost",0))
		slots[int(category=="air")].append(i)
	var key:=stage*7+wave*11+cycle
	var count:=ids.size() if opening else mini(1+int((cycle-6)/3),maxi(1,int(ids.size()/2)))
	var spare:=int(budget*0.15)
	for j in count:
		var flying:bool=not ground_only and cycle>=10 and not slots[1].is_empty() and (j==1 or (key+j)%3==0)
		var choices:Array=slots[int(flying)]
		if choices.is_empty():continue
		var index:int=choices.pop_at(posmod(key+j,choices.size()))
		var pool:Array=air if flying else ground
		var original:=int(GameData.get_unit(ids[index]).get("cost",0))
		for k in pool.size():
			var id:String="C4GDI_"+pool[posmod(key+j*3-k,pool.size())]
			var data:=GameData.get_unit(id)
			if data.is_empty() or (GameData.unit_production_category(data)=="air")!=flying:continue
			var extra:=int(data.cost)-original
			if not opening and extra>spare:continue
			ids[index]=id
			spare-=extra
			break
