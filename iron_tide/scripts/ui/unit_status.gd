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
const ReaperHeat=preload("res://scripts/units/ra3_reaper_heat.gd")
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

static func append_native(unit,out:Array,sf:=-1) -> void:
	var s:Dictionary=unit.special
	var check_special := not s.is_empty() and (sf < 0 or (sf & Unit._SF_NATIVE_STATUS) != 0)
	if check_special and s.has("overload_seal"):
		out.append_array(preload("res://scripts/units/expansion_2_overload.gd").entries(unit))
	if unit.hold_position:out.append(row("hold_position","固守","保持当前位置，不主动追击","guard"))
	if unit._deployed:out.append(row("deployed","部署形态","当前处于部署姿态","defense"))
	if check_special:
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
	if unit.data.has("cnc4_model"):
		var cmax := Cnc4GdiAbilities.clip_max(unit)
		if cmax > 0:
			var cammo := Cnc4GdiAbilities.clip_ammo(unit)
			out.append(row("cnc4_clip", "弹匣 %d/%d" % [cammo, cmax], "EA 原版弹匣填装体系（打空自动回填）", "reload", 0, false, cammo, cmax))
		var smax := Cnc4GdiAbilities.shield_max(unit)
		if smax > 0.0:
			var scur := int(round(Cnc4GdiAbilities.shield_current(unit)))
			out.append(row("cnc4_shield", "能量护盾 %d/%d" % [scur, int(smax)], "EA 防御爬行者 3D 能量护盾，脱战自动充能", "shield"))
		if unit.special.has("cnc4_dodge_debuff_t"):
			out.append(row("cnc4_dodge_debuff", "破闪避", "闪避率下降，更易被敌方武器命中", "attack", float(unit.special.get("cnc4_dodge_debuff_t", 0.0)), true))
		var ac := Cnc4GdiAbilities.armor_class(unit)
		if not ac.is_empty():
			var dir_arm := bool(unit.data.get("cnc4_directional_armor", false))
			var ac_name: String = str({"light": "轻甲", "medium_ground": "中甲", "medium_air": "中甲空军", "heavy": "重甲", "crawler": "爬行者甲", "reinforced": "强化装甲"}.get(ac, ac))
			var ac_desc := "EA 原版方向性装甲：正面 100% / 侧面 125% / 背面 150% 受击" if dir_arm else "EA 原版全向装甲（无侧背额外脆弱）"
			out.append(row("cnc4_armor", ac_name + ("·侧背脆弱" if dir_arm else ""), ac_desc, "shield"))
		var ab_st: Dictionary = unit.special.get("cnc4_ab", {})
		if bool(ab_st.get("kiting", false)):
			out.append(row("cnc4_kite", "残弹风筝", "弹匣低于 10%，停火拉开至恢复 50% 后返场", "move"))
		if bool(ab_st.get("damaged_boost", false)):
			out.append(row("cnc4_dmg_spd", "残血撤退 +20%", "EA 爬行者受损逃生机制（MaxSpeedDamaged=120%）", "move"))
		if unit.unit_id == "C4GDI_TROOPER":
			out.append(row("cnc4_medkit", "战地急救包", "脱战 3 秒后每秒回复 12 生命；支持移动射击", "heart"))
		elif unit.unit_id == "C4GDI_TITAN":
			out.append(row("cnc4_titan_laser", "穿透对空激光", "1.0s 蓄力直线穿透减速，可打击地面与空中目标", "attack"))
	if unit._back_in:out.append(row("reverse","倒车","保持朝向倒车移动","reverse"))
	if unit._has_active_skills:
		for ability in unit.skills:
			if not ability.is_active():continue
			var present:=false
			for e in out:
				if e.get("name","")==ability.display_name or e.get("icon","")==ability.id:present=true;break
			if not present:out.append(row("active_"+ability.id,ability.display_name,ability.desc,ability.id,ability.active_left))
	if not ReaperHeat._active_meta_ids.is_empty() and ReaperHeat._active_meta_ids.has(unit.get_instance_id()):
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

static func chrono_indicator(unit,origin:Vector2,projected_bar:Rect2=Rect2()) -> Dictionary:
	var left:=float(unit.special.get("chrono_left",0.0))
	if left<=0 or unit._dead:return {}
	var text:="恢复 %.1fs"%BattleClock.real_seconds(left)
	var width:=ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+8.0
	var bar:Rect2=projected_bar if projected_bar.has_area() else unit.hp_bar_rect()
	# Keep the countdown above the icon row and wholly to the left of health text.
	var rect:=Rect2(origin+Vector2(bar.position.x-5.0-width,bar.position.y-24.0),Vector2(width,16.0))
	return {"text":text,"rect":rect}

const WORLD_REFRESH_MS:=150
const _EXP_IDLE = preload("res://scripts/units/unit_expansion_idle.gd")
const _EXP_RULES = preload("res://scripts/units/expansion_rules.gd")

static func _fast_empty_world_status(unit) -> bool:
	if not unit is Unit: return false
	var u: Unit = unit
	if u._dead or u.hp <= 0.0 or u.embarked_in != null: return true
	if not u.buffs.is_empty() or u.hold_position or u._deployed or u._back_in or u._stun_timer > 0.0:
		return false
	if u._has_active_skills:
		for ab in u.skills:
			if ab.active_left > 0.0: return false
	if u.excluded_from_army_selection and u._is_ally:
		return false
	if u._has_bonus_uid_hook or u._has_special_uid_tick or (u._uid_flags & Unit._UF_R3REAPER) != 0:
		var uid: String = u.unit_id
		if uid == "ORCA" or uid == "BEAG" or STACK_UNITS.has(uid):
			return false
	if not u.passive.is_empty():
		var pid: String = str(u.passive.get("id", ""))
		if pid == "ps_phase" or pid == "ps_spine_scrap" or pid == "ps_watch_succession":
			return false
	if not ReaperHeat._active_meta_ids.is_empty() and ReaperHeat._active_meta_ids.has(u._cached_instance_id):
		return false
	var s: Dictionary = u.special
	if not s.is_empty():
		if u._sk_len != s.size(): return false
		if (u._special_flags & (Unit._SF_BUFF_ENTRY | Unit._SF_PROG_V2 | Unit._SF_NATIVE_STATUS)) != 0: return false
		if (u._special_flags & Unit._SF_FOG_REBUILD) != 0 and s.has("expansion_temporary"): return false
		if (u._special_flags & Unit._SF_PROG_V1) != 0:
			var st: Dictionary = s[_EXP_RULES.KEY]
			var sz := st.size()
			if sz > 8 or int(st.get("arc_count", 0)) != 0:
				return false
			if sz > 0 and not ((sz == 8 and st.has_all(_EXP_IDLE.INERT_KEY_LIST_8)) or (sz == 2 and st.has("arc_count") and st.has("shot_idle")) or (sz == 4 and st.has_all(_EXP_IDLE.INERT_KEY_LIST_4)) or (sz == 6 and st.has_all(_EXP_IDLE.INERT_KEY_LIST_6)) or _EXP_IDLE.INERT_KEYS.has_all(st.keys())):
				return false
	return true

static func world_icons(unit,now:int) -> Array:
	if now<unit.world_status_due:return unit.world_status_icons
	if unit.world_status_phase<0:
		var uid_i: int = unit._cached_instance_id if unit is Unit and unit._cached_instance_id != 0 else unit.get_instance_id()
		unit.world_status_phase=posmod(hash(uid_i),WORLD_REFRESH_MS)
	unit.world_status_due=now+WORLD_REFRESH_MS-posmod(now-int(unit.world_status_phase),WORLD_REFRESH_MS)
	var icons:Array=unit.world_status_icons
	if _fast_empty_world_status(unit):
		if not icons.is_empty(): icons.clear()
		return icons
	var rows:Array=unit.buff_entries()
	icons.clear()
	for i in mini(6,rows.size()):
		var e:Dictionary=rows[i]
		var number:="+%d"%(rows.size()-5) if i==5 and rows.size()>6 else str(e.stacks) if int(e.stacks)>=0 else ""
		icons.append({"texture":Icons.texture(str(e.icon)),"debuff":e.get("debuff",false),"number":number})
	return icons

static func draw_world(unit,canvas:CanvasItem,origin:Vector2,now:int=-1,projected_bar:Rect2=Rect2()) -> void:
	# 战场血条旁不显示 Buff 图标，仅保留超时空恢复倒计时；Buff 详情在左下角 Buff / 状态栏查看。
	var sp: Dictionary = unit.special
	if sp.is_empty() or (unit._sk_len == sp.size() and (unit._special_flags & Unit._SF_ALLIED_TICK) == 0):
		return
	if float(sp.get("chrono_left", 0.0)) <= 0.0: return
	var chrono:=chrono_indicator(unit,origin,projected_bar)
	if chrono.is_empty():return
	var opacity:=world_opacity(unit,canvas,now if now >= 0 else Time.get_ticks_msec())
	var rect:Rect2=chrono.rect
	var position:=rect.position+Vector2(4,12)
	canvas.draw_rect(rect,faded(Color("#101b26"),opacity))
	canvas.draw_string_outline(ThemeDB.fallback_font,position,chrono.text,HORIZONTAL_ALIGNMENT_LEFT,-1,10,2,faded(Color.BLACK,opacity))
	canvas.draw_string(ThemeDB.fallback_font,position,chrono.text,HORIZONTAL_ALIGNMENT_LEFT,-1,10,faded(Color("#ffc778"),opacity))
