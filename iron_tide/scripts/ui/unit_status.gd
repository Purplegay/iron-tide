extends RefCounted
const EMPTY_STATE:Dictionary={}
const STACK_UNITS := {"SHK": true, "DESO": true, "R3REAPER": true}
const DEBUFF_TIMERS := {"chrono_left": true, "blackout": true, "c4_left": true, "squid_suppression": true}
const STATUS_REFERENCES = [["temporal_by","超时空抹除","正在被超时空单位抹除","hourglass"],["controller","心灵控制","受敌方心灵控制","focus"],["parasite","寄生","被恐怖机器人寄生","attack"],["squid","乌贼缠绕","正在被乌贼缠绕","naval"]]
const STACK_ICONS = {"蓄电":"spark","扩散":"rad_growth","主热":"attack","副热":"split","稳流":"ps_phase"}
const HIT_LABELS = {"Echo":"炮击重演","Flux":"稳流命中","Tag":"目标标记","Ping":"航标通报","Burst":"强化命中"}
const BUFF_ICONS = {"cooldown":"reload","regen":"heal","dodge":"smoke","stun":"electric","tesla_emp":"electric","defense":"guard","crit":"focus","accuracy":"focus"}
## Read-only adapter shared by world markers, HUD cells and tooltips.
const Icons=preload("res://scripts/ui/progression_icon.gd")
const Stacks=preload("res://scripts/ui/talent_stack_indicator.gd")
const TIMERS={
	"chrono_left":["超时空恢复","暂时无法行动","hourglass"],
	"iron_left":["铁幕","铁幕防护生效","guard"],
	"blackout":["断电","电子设备暂时离线","electric"],
	"c4_left":["C4 炸药","倒计时结束后爆破","explosive"],
	"slope_left":["斜面突进","正面防护与起步加速","ap_slope"],
	"buoy_left":["搜索浮标","搜索范围内潜艇","ap_buoy"],
	"contact_left":["航标通报","共享被标记目标视野","ps_contact"],
	"echo_left":["镜像诱饵","临时诱饵仍在场","ap_decoy"],
	"echo_cloaked":["折光隐身","隐身期间按原规则解除","ap_decoy"],
	"twin_left":["双炮窗口","双炮强化窗口生效","ap_twin"],
	"squid_suppression":["乌贼压制","被压制期间不能正常攻击","naval"],
}

static func row(id:String,name:String,text:String,icon:String,left:=0.0,debuff:=false,stacks:=-1,limit:=0) -> Dictionary:
	return {"id":id,"kind":id,"name":name,"text":text,"icon":icon,"left":left,"dur":maxf(left,1),"timed":left>0,"stacks":stacks,"limit":limit,"col":Color.TOMATO if debuff else Color.CYAN,"col2":Color.TRANSPARENT,"debuff":debuff}

static func append_native(unit,out:Array) -> void:
	var s:Dictionary=unit.special
	if s.has("overload_seal"):
		out.append_array(preload("res://scripts/units/expansion_2_overload.gd").entries(unit))
	if unit.hold_position:out.append(row("hold_position","固守","保持当前位置，不主动追击","guard"))
	if unit._deployed:out.append(row("deployed","部署形态","当前处于部署姿态","defense"))
	if s.get("echo_cloaked",false):out.append(row("echo_cloak","折光隐身","隐身期间按原技能规则解除","smoke",float(s.get("echo_bonus_left",0))))
	for key in TIMERS:
		if not s.has(key) or not s[key] is float and not s[key] is int:continue
		if float(s[key])<=0:continue
		var spec:Array=TIMERS[key]
		out.append(row(key,spec[0],spec[1],spec[2],float(s[key]),DEBUFF_TIMERS.has(key)))
	for spec in STATUS_REFERENCES:
		if s.has(spec[0]) and AlliedAbilities.alive(s[spec[0]]):out.append(row(spec[0],spec[1],spec[2],spec[3],0,true))
	if s.has("ivan_bomb"):out.append(row("ivan_bomb","伊万炸弹","炸弹到期爆炸，可由工程师拆除","explosive",float(s.ivan_bomb.left),true))
	if s.has("hero_wreck"):out.append(row("hero_wreck","等待复活","英雄残骸，战斗天赋暂停","heart",float(s.hero_wreck.get("left",0))))
	if s.has("furnace_prone"):
		var detail:="卧倒火力与护盾生效"
		if unit.side=="ally":detail+="；当前护盾 %.0f"%s.furnace_prone.hp
		out.append(row("furnace_prone","金鳞战垒",detail,"ap_furnace_bastion",float(s.furnace_prone.left)))
	if s.has("hero_stationary_shield"):
		var shield:Dictionary=s["hero_stationary_shield"]
		if float(shield.get("hp",0))>0:out.append(row("hero_stationary_shield","重装护盾","当前护盾 %.0f"%shield.hp if unit.side=="ally" else "护盾生效","guard",float(shield.get("left",0))))
	if s.has("furnace_flak_life"):out.append(row("furnace_flak_life","龙卫截空","临时防空护卫，生命随时间衰减","ps_furnace_flak",maxf(0,float(s.furnace_flak_life.life)-float(s.furnace_flak_life.age))))
	if s.has("domain_card"):
		var domain:Dictionary=s["domain_card"]
		if domain.has("active"):
			var card:=GameData.get_skill(domain.active)
			out.append(row("domain_active",str(card.name),str(card.desc),str(card.id),float(domain.left)))
		if float(domain.get("charge",0))>0:
			var card:=GameData.get_skill(unit.passive.get("id",""))
			out.append(row("domain_charge",str(card.get("name","蓄能")),"蓄能 %.1f / 2 秒"%domain.charge,str(card.get("id","reload"))))
	if STACK_UNITS.has(unit.unit_id) or (not unit.passive.is_empty() and unit.passive.get("id") == "ps_phase"):
		for layer in Stacks.rows(unit):
			var icon:String=STACK_ICONS.get(layer.label,"rank")
			out.append(row("stack_"+layer.label,layer.label,"当前目标的叠层；随真实战斗状态更新",icon,0,false,layer.count,layer.limit))
	if unit._stun_timer>0 and not unit.has_buff("stun") and not unit.has_buff("tesla_emp"):out.append(row("stun","眩晕","暂时无法行动","electric",unit._stun_timer,true))
	if unit._back_in:out.append(row("reverse","倒车","保持朝向倒车移动","reverse"))
	for ability in unit.skills:
		if not ability.is_active():continue
		var present:=false
		for e in out:
			if e.get("name","")==ability.display_name or e.get("icon","")==ability.id:present=true;break
		if not present:out.append(row("active_"+ability.id,ability.display_name,ability.desc,ability.id,ability.active_left))
	for key in unit.get_meta_list():
		if not str(key).begins_with("faction_hit_") and key != &"reaper_heat_fx" and key != &"reaper_split_fx":continue
		var effect=unit.get_meta(key)
		if not is_instance_valid(effect) or effect.is_queued_for_deletion():continue
		var label:String=HIT_LABELS.get(effect.card_label,"分射命中" if key==&"reaper_split_fx" else "热量命中")
		out.append(row(str(key),label,"刚受到对应技能命中","attack",maxf(0,effect.LIFETIME-effect.age),true,effect.stacks))

static func normalize(entries:Array,owned:=false) -> Array:
	if entries.is_empty(): return []
	var out:Array=[]
	var used:Dictionary={}
	for raw in entries:
		var e:Dictionary=raw if owned else raw.duplicate()
		var id:String=str(e.get("id",e.get("kind","status")))
		var occurrence:int=int(used.get(id,0));used[id]=occurrence+1
		e.id=id if occurrence==0 else id+"_"+str(occurrence)
		e.icon=e.get("icon",BUFF_ICONS.get(e.get("kind",""),e.get("kind","spark")))
		e.stacks=int(e.get("stacks",-1));e.limit=int(e.get("limit",0))
		e.timed=e.get("timed",float(e.get("left",0))>0)
		out.append(e)
	return out

static func tooltip(e:Dictionary) -> String:
	var text:=str(e.get("name","状态"))
	var detail:=str(e.get("text",""))
	if detail!=text and not detail.is_empty():text+="\n"+detail
	if int(e.get("stacks",-1))>=0:
		text+="\n层数：%d"%int(e.stacks)
		if int(e.get("limit",0))>0:text+=" / %d"%int(e.limit)
	if e.get("timed",false):text+="\n剩余：%.1f 秒"%BattleClock.real_seconds(maxf(0,float(e.get("left",0))))
	else:text+="\n持续至触发条件结束"
	return text

static func world_opacity(unit,canvas:CanvasItem,now:int) -> float:
	if not canvas.has_meta("world_status_fade"):canvas.set_meta("world_status_fade",preload("res://scripts/ui/world_status_fade.gd").new())
	return canvas.get_meta("world_status_fade").opacity(unit,unit.selected,now)

static func faded(color:Color,opacity:float) -> Color:
	return Color(color,color.a*opacity)

static func chrono_indicator(unit,origin:Vector2) -> Dictionary:
	var left:=float(unit.special.get("chrono_left",0.0))
	if left<=0 or unit._dead:return {}
	var text:="恢复 %.1fs"%BattleClock.real_seconds(left)
	var width:=ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+8.0
	var bar:Rect2=unit.hp_bar_rect()
	# Keep the countdown above the icon row and wholly to the left of health text.
	var rect:=Rect2(origin+Vector2(bar.position.x-5.0-width,bar.position.y-24.0),Vector2(width,16.0))
	return {"text":text,"rect":rect}

const WORLD_REFRESH_MS:=150

static func world_icons(unit,now:int) -> Array:
	if now<unit.world_status_due:return unit.world_status_icons
	if unit.world_status_phase<0:unit.world_status_phase=posmod(hash(unit.get_instance_id()),WORLD_REFRESH_MS)
	unit.world_status_due=now+WORLD_REFRESH_MS-posmod(now-int(unit.world_status_phase),WORLD_REFRESH_MS)
	var rows:Array=unit.buff_entries()
	var icons:Array=unit.world_status_icons
	icons.clear()
	for i in mini(6,rows.size()):
		var e:Dictionary=rows[i]
		var number:="+%d"%(rows.size()-5) if i==5 and rows.size()>6 else str(e.stacks) if int(e.stacks)>=0 else ""
		icons.append({"texture":Icons.texture(str(e.icon)),"debuff":e.get("debuff",false),"number":number})
	return icons

static func draw_world(unit,canvas:CanvasItem,origin:Vector2) -> void:
	# 战场血条旁不显示 Buff 图标，仅保留超时空恢复倒计时；Buff 详情在左下角 Buff / 状态栏查看。
	if float(unit.special.get("chrono_left",0))<=0:return
	var chrono:=chrono_indicator(unit,origin)
	if chrono.is_empty():return
	var opacity:=world_opacity(unit,canvas,Time.get_ticks_msec())
	var rect:Rect2=chrono.rect
	var position:=rect.position+Vector2(4,12)
	canvas.draw_rect(rect,faded(Color("#101b26"),opacity))
	canvas.draw_string_outline(ThemeDB.fallback_font,position,chrono.text,HORIZONTAL_ALIGNMENT_LEFT,-1,10,2,faded(Color.BLACK,opacity))
	canvas.draw_string(ThemeDB.fallback_font,position,chrono.text,HORIZONTAL_ALIGNMENT_LEFT,-1,10,faded(Color("#ffc778"),opacity))
