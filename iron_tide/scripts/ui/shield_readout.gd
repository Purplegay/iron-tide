extends RefCounted
## Read-only projection of the shields consumed by Unit.receive_hit. No combat state is created here.
const V2=[["module_shield","模块封装"],["prism_shield","余光护镜"],["bulkhead_shield","发射隔舱"],["pressure_shield","深潜耐压"],["water_relay_shield","余波接力"]]

static func add(rows:Array,title:String,value,maximum:float=-1) -> void:
	var hp:float=float(value.get("hp",0)) if value is Dictionary else float(value)
	if hp<=0:return
	if value is Dictionary:maximum=float(value.get("maximum",maximum))
	rows.append({"name":title,"hp":hp,"maximum":maxf(hp,maximum) if maximum>=0 else -1.0})

static func entries(unit) -> Array:
	var rows:Array=[]
	if unit._dead or unit.hp<=0 or unit.special.has("hero_wreck"):return rows
	var s:Dictionary=unit.special
	if unit is Building:
		if BattleRequest.is_ai_house(unit.side):add(rows,"建筑护盾",s.get("brutal_shield",0),unit.max_hp*0.5)
		return rows
	if s.has("convoy_rescue_shield") and unit.buff_value("convoy_rescue")>0:
		add(rows,"车队救援护盾",s.convoy_rescue_shield,unit.max_hp*0.15)
	if s.has("furnace_prone"):
		add(rows,"熔炉壁垒",s.furnace_prone,Unit.TankHero.Shield.maximum(unit))
	elif s.has(Unit.TankHero.Shield.KEY):
		add(rows,"重装护盾",s[Unit.TankHero.Shield.KEY],Unit.TankHero.Shield.maximum(unit))
	if s.has("progression_v1"):
		var first:Dictionary=s.progression_v1
		if first.has("mirror_shield"):add(rows,"折光护盾",first.mirror_shield)
		if first.has("scrap"):
			var scrap:=0.0
			for layer in first.scrap:scrap+=maxf(0,float(layer))
			add(rows,"废铁装甲",scrap)
	if preload("res://scripts/units/expansion_rules.gd").active(unit):
		if s.has("progression_v2"):
			var second:Dictionary=s.progression_v2
			for spec in V2:
				if not second.has(spec[0]):continue
				if spec[0] in ["bulkhead_shield","pressure_shield","water_relay_shield"] and second.get("side",unit.side)!=unit.side:continue
				add(rows,spec[1],second[spec[0]])
		if unit.unit_id == "DMISL":
			add(rows,"护航弹仓",preload("res://scripts/units/expansion_2_dread.gd").shield(unit))
	if s.has("expedition_shield") and preload("res://scripts/expedition/rules.gd").eligible(unit):add(rows,"远征护盾",s.expedition_shield)
	if BattleRequest.extensions_enabled():
		if s.has("boris_radio_shield"):
			var radio:Dictionary=s.boris_radio_shield
			if radio.get("side",unit.side)==unit.side:add(rows,"电台掩护",radio)
		if s.has("commando_hero_v2") and s.get("academy_hero","") in ["TANY","BORIS"]:
			var commando:Dictionary=s.commando_hero_v2
			if commando.has("shield"):add(rows,"极限脱身",commando.shield)
			if s.get("academy_hero")=="TANY" and commando.has("swim_shield"):add(rows,"泅渡护盾",commando.swim_shield)
	if s.has("peregrine"):
		var plane:Dictionary=s.peregrine
		if preload("res://scripts/units/peregrine_cards.gd").active(unit) and unit.passive.get("id")=="ps_peregrine_rearm" and plane.get("side",unit.side)==unit.side:
			add(rows,"补弹残盾",plane.get("rearm_shield",0))
		add(rows,"停机护罩",plane.get("maintenance_shield",{}))
	if s.has("leizhu"):
		var tesla:Dictionary=s.leizhu
		if preload("res://scripts/units/leizhu.gd").active(unit):add(rows,"线圈护套",tesla.get("shield",{}))
		if preload("res://scripts/units/leizhu_command.gd").rank(unit)>=1:add(rows,"电磁夺盾",tesla.get("stolen",{}))
		if preload("res://scripts/units/leizhu_defense.gd").rank(unit)>=2:add(rows,"电能回收",tesla.get("recycled",{}))
		add(rows,"停堆应急盾",tesla.get("emergency_shield",0))
	if s.has("tungsten"):
		add(rows,"偏折护盾",float(s.tungsten.get("shield_hp",0)))
	if s.has("sparkcore"):
		add(rows,"防爆推盾",float(s.sparkcore.get("shield_hp",0)))
	return rows

# These protections block or deflect hits without spending a pool of shield HP.
static func protections(unit) -> Array[String]:
	var result: Array[String] = []
	if unit._dead or unit.hp <= 0 or unit.special.has("hero_wreck"):return result
	var s: Dictionary = unit.special
	if float(s.get("iron_left",0)) > 0:result.append("铁幕防护")
	if unit is Building:
		if float(s.get("force_shield_left",0)) > 0:result.append("力场护盾")
	else:
		if s.has("rescue_shield"):result.append("救援保护")
	return result

static func amount(unit) -> float:
	var total:=0.0
	for row in entries(unit):total+=float(row.hp)
	return total

const EMPTY := {"amount":0.0,"fraction":0.0,"protected":false,"psi_left":0.0,"visible":false,"text":"","details":""}

static func summary(unit, panel := true) -> Dictionary:
	if unit._dead or unit.hp<=0 or unit.special.has("hero_wreck"):return EMPTY
	if not panel:
		var s: Dictionary = unit.special
		if unit is Building:
			var is_protected := (s.has("iron_left") and float(s.iron_left) > 0.0) or (s.has("force_shield_left") and float(s.force_shield_left) > 0.0)
			var b_hp := 0.0
			if s.has("brutal_shield") and BattleRequest.is_ai_house(unit.side):
				var val = s.brutal_shield
				b_hp = float(val.get("hp", 0.0)) if val is Dictionary else float(val)
			if b_hp <= 0.0 and not is_protected:
				return EMPTY
			var b_max := maxf(b_hp, unit.max_hp * 0.5) if b_hp > 0.0 else 0.0
			var b_frac := clampf(b_hp / maxf(1.0, b_max), 0.0, 1.0)
			return {"amount": b_hp, "fraction": b_frac, "protected": is_protected, "psi_left": 0.0}
		if s.is_empty():
			return EMPTY
		if unit is Unit and (unit as Unit)._special_keys_snap.size() == s.size() and ((unit as Unit)._special_flags & Unit._SF_SHIELD) == 0:
			return EMPTY
		if not s.has("convoy_rescue_shield") and not s.has("furnace_prone") and not s.has(Unit.TankHero.Shield.KEY) \
				and not s.has("progression_v2") and not s.has("expedition_shield") and not s.has("boris_radio_shield") \
				and not s.has("commando_hero_v2") and not s.has("peregrine") and not s.has("leizhu") and not s.has("tungsten") and not s.has("sparkcore") \
				and not s.has("iron_left") and not s.has("rescue_shield") and not s.has("psi_shield"):
			var v1 = s.get("progression_v1")
			if v1 == null or (not v1.has("mirror_shield") and not v1.has("scrap")):
				return EMPTY
		var u_rows := entries(unit)
		var u_cur := 0.0
		var u_max := 0.0
		var u_known := true
		for row in u_rows:
			u_cur += float(row.hp)
			if float(row.maximum) < 0.0: u_known = false
			else: u_max += float(row.maximum)
		var u_prot := (s.has("iron_left") and float(s.iron_left) > 0.0) or s.has("rescue_shield")
		var u_psi := maxf(0.0, float(s.psi_shield)) if s.has("psi_shield") and unit.unit_id == "YURIKO" and unit.embarked_in == null else 0.0
		if u_cur <= 0.0 and not u_prot and u_psi <= 0.0: return EMPTY
		var u_scale := u_max if u_known else maxf(u_max, unit.max_hp)
		return {"amount": u_cur, "fraction": clampf(u_cur / maxf(1.0, u_scale), 0.0, 1.0), "protected": u_prot, "psi_left": u_psi}
	var rows:=entries(unit);var current:=0.0;var maximum:=0.0;var known:=true
	var details:=PackedStringArray()
	for row in rows:
		current+=float(row.hp)
		if float(row.maximum)<0:known=false
		else:maximum+=float(row.maximum)
		if panel:
			var value := HpBar.shield_number(row.hp)
			if float(row.maximum)>=0:value+=" / "+HpBar.shield_number(row.maximum)
			details.append(str(row.name)+"："+value)
	var protection := protections(unit)
	var psi_left := maxf(0.0, float(unit.special.get("psi_shield", 0.0))) if unit is Unit and unit.unit_id == "YURIKO" and unit.embarked_in == null else 0.0
	var scale:float=maximum if known else maxf(maximum,unit.max_hp)
	var fraction := clampf(current/maxf(1.0,scale),0.0,1.0)
	if not panel:
		if current<=0 and protection.is_empty() and psi_left<=0:return EMPTY
		return {"amount":current,"fraction":fraction,"protected":not protection.is_empty(),"psi_left":psi_left}
	var stationary:bool=unit is Unit and (unit.special.has(Unit.Furnace.STANCE) or Unit.TankHero.active(unit))
	if stationary and Unit.TankHero.Shield.amount(unit)<=0:maximum+=Unit.TankHero.Shield.maximum(unit)
	for label in protection:details.append(label+"：不消耗护盾耐久")
	var text:=HpBar.shield_number(current) if current>0 or stationary else ""
	if not text.is_empty() and known:text+=" / "+HpBar.shield_number(maximum)
	if not protection.is_empty():text+=(" · " if not text.is_empty() else "")+"防护中"
	# Older shields without a stored maximum use the HP scale rather than
	# inventing a cap or pretending the shield is always full.
	return {"amount":current,"fraction":fraction,"protected":not protection.is_empty(),"psi_left":psi_left,"visible":not text.is_empty(),"text":text,"details":"\n".join(details)}
