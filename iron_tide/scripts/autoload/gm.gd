extends Node
## GM 状态与命令中枢。供 admin/ 下的 GM 控制台调用，也可被战斗控制器查询。
## 战斗控制器需要 connect 到本单例的信号（见 scripts/world/battle.gd）。

var enabled: bool = false
var god_mode: bool = false          # 我方无敌
var one_shot_kill: bool = false     # 我方一击必杀
var infinite_funds: bool = false
var infinite_power: bool = false      # 电力无限（产电补足耗电，不触发低电）
const FAST_BUILD_SECONDS := 0.05
var no_build_time: bool = false
var reveal_map: bool = false        # 局内全图透视（临时取消战争迷雾，关闭后恢复原探索状态）
var unlock_production_tech: bool = true # 当前调试阶段：解锁矿场制造科技，不跳过正常生产前置/费用。
var unlock_warzone_slg: bool = true   # 单机 SLG「战区指挥」已永久解锁开放。
var fast_forward: float = 1.0       # 相对正常逻辑帧的对局倍速；通过 BattleClock 应用
var auto_win: bool = false

# 由战斗控制器注册的回调 { name: Callable }
var _hooks: Dictionary = {}

func register_hook(name: String, cb: Callable) -> void:
	_hooks[name] = cb

func unregister_hook(name: String) -> void:
	_hooks.erase(name)

func has_hook(name: String) -> bool:
	return _hooks.has(name) and _hooks[name].is_valid()

func call_hook(name: String, args: Array = []) -> Variant:
	if has_hook(name):
		return _hooks[name].callv(args)
	return null

func set_flag(flag: String, value) -> void:
	if not (flag in self):
		Events.gm_notice.emit("未知 GM 标志：" + flag)
		return
	set(flag, value)
	Events.gm_flags_changed.emit()
	Events.gm_notice.emit("GM." + flag + " = " + str(value))

func toggle_flag(flag: String) -> bool:
	if flag in self and typeof(get(flag)) == TYPE_BOOL:
		set_flag(flag, not get(flag))
		return (get(flag) == true)
	return false

# ------------------------------------------------------------------ 局内战斗命令

## 调试授予本局科技；不改变下局默认状态或矿车调试开关。
func cmd_unlock_structure_queue() -> String:
	if not has_hook("unlock_structure_queue"):
		return "请先进入对局"
	if call_hook("unlock_structure_queue") == true:
		return "本局已解锁科技：建筑预约"
	return "请先进入对局"

## 调试授予本局我方全部生产科技；不改动永久存档。
func cmd_unlock_all_battle_tech() -> String:
	if not has_hook("unlock_all_battle_tech"):
		return "请先进入对局"
	var count := int(call_hook("unlock_all_battle_tech"))
	return "本局已为我方解锁 %d 项生产科技" % count

## 给局内战斗加钱
func cmd_add_funds(amount: float) -> String:
	if not has_hook("add_funds"):
		return "请先进入对局"
	call_hook("add_funds", [amount])
	return "已注入资金 +%d" % int(amount)

## 秒杀全场敌人
func cmd_kill_all_enemies() -> String:
	if not has_hook("kill_all_enemies"):
		return "请先进入对局"
	var n = call_hook("kill_all_enemies", [])
	return "清场：消灭敌方目标 %s 个" % str(n)

## 我方全部超武／支援立即就绪
func cmd_ready_superweapons() -> String:
	if not has_hook("ready_superweapons"):
		return "请先进入对局"
	var count := int(call_hook("ready_superweapons"))
	return "已使 %d 项我方超武／支援立即就绪" % count if count > 0 else "当前没有已建成的我方超武或支援设施"

## 我方全部单位与建筑瞬间回满血
func cmd_heal_allies() -> String:
	if not has_hook("heal_allies"):
		return "请先进入对局"
	var count := int(call_hook("heal_allies"))
	return "已将 %d 个我方单位与建筑回满血量" % count

## 立即结束当前波次倒计时（兼容保留）
func cmd_skip_wave() -> String:
	if not has_hook("skip_wave"):
		return "请先进入对局"
	call_hook("skip_wave", [])
	return "已跳过当前波次倒计时"

## 刷一批单位到指定位置
func cmd_spawn(unit_id: String, count: int, side: String = "enemy") -> String:
	return cmd_unit_tools({"action":"spawn","id":unit_id,"count":count,"side":side})

func has_battle_tools() -> bool:
	return has_hook("unit_tools")

func cmd_unit_tools(request: Dictionary) -> String:
	if not has_battle_tools(): return "请先进入对局或点击进入单位测试场"
	return str(call_hook("unit_tools", [request]))

## 一键获胜
func cmd_force_win() -> String:
	if not has_hook("force_end"):
		return "请先进入对局"
	call_hook("force_end", [true])
	return "已强制结算为胜利"

## 一键失败
func cmd_force_lose() -> String:
	if not has_hook("force_end"):
		return "请先进入对局"
	call_hook("force_end", [false])
	return "已强制结算为失败"

# ------------------------------------------------------------------ 局外 GM

func cmd_grant_currency(cur: String, amount: float) -> String:
	var previous := MetaProgress.balance(cur)
	MetaProgress.currency[cur] = previous + amount
	if not MetaProgress.save():
		MetaProgress.currency[cur] = previous
		return "发放失败，请检查存档。"
	Events.meta_changed.emit()
	return "已发放 %s ×%d，余额 %d" % [MetaProgress.currency_name(cur), int(amount), int(MetaProgress.balance(cur))]

func cmd_grant_academy_item(key: String, label: String, amount: int) -> String:
	var had := MetaProgress.academy.has(key)
	var previous := int(MetaProgress.academy.get(key, 0))
	MetaProgress.academy[key] = previous + amount
	if not MetaProgress.save():
		if had: MetaProgress.academy[key] = previous
		else: MetaProgress.academy.erase(key)
		return "发放失败，请检查存档。"
	Events.meta_changed.emit()
	return "已发放 %s ×%d，现有 %d" % [label, amount, int(MetaProgress.academy[key])]

func cmd_grant_talent_points(amount: int) -> String:
	var previous := MetaProgress.owned_talent_points
	MetaProgress.owned_talent_points = previous + amount
	if not MetaProgress.save():
		MetaProgress.owned_talent_points = previous
		return "发放失败，请检查存档。"
	Events.meta_changed.emit()
	return "已发放天赋点 +%d，未分配 %d / 累计 %d" % [amount, MetaProgress.unassigned_talent_points(), MetaProgress.owned_talent_points]

func cmd_grant_all_tiers() -> String:
	return "已升至最高档位" if MetaProgress.grant_final_tier() else "升档失败，请检查存档。"

func cmd_max_upgrades() -> String:
	for u in MetaProgress.upgrades():
		var uid := str(u.get("id", ""))
		MetaProgress.upgrade_levels[uid] = int(u.get("max_level", 0))
	MetaProgress.save()
	Events.meta_changed.emit()
	return "已将全部后勤升级拉满"

func cmd_unlock_all_technologies() -> String:
	const Tech = preload("res://scripts/rules/production_technology.gd")
	var previous_techs: Array[String] = MetaProgress.unlocked_technologies.duplicate()
	var previous_cosmetics: Dictionary = MetaProgress.owned_cosmetics.duplicate(true)
	var added := 0
	for id: String in Tech.NODES:
		if id in Tech.BUNKER_LEVELS:
			continue
		if not MetaProgress.unlocked_technologies.has(id):
			MetaProgress.unlocked_technologies.append(id)
			added += 1
	MetaProgress.grant_research_cosmetics()
	if not MetaProgress.save():
		MetaProgress.unlocked_technologies = previous_techs
		MetaProgress.owned_cosmetics = previous_cosmetics
		return "永久科技解锁失败，请检查存档。"
	Events.meta_changed.emit()
	return "已解锁全部永久科技（共 %d 项，新增 %d 项）" % [MetaProgress.researched_count(), added]

func cmd_max_expedition_research() -> String:
	const Research = preload("res://scripts/expedition/research.gd")
	var previous: Dictionary = MetaProgress.academy.duplicate(true)
	var levels: Dictionary = MetaProgress.academy.get("expedition_research", {}).duplicate()
	var upgraded := 0
	for branch: String in Research.NODES:
		var cap: int = Research.NODES[branch].size()
		var cur := int(levels.get(branch, 0))
		if cur < cap:
			upgraded += cap - cur
		levels[branch] = cap
	MetaProgress.academy["expedition_research"] = levels
	if not MetaProgress.save():
		MetaProgress.academy = previous
		return "远征研究拉满失败，请检查存档。"
	Events.meta_changed.emit()
	return "已拉满全部 %d 条远征永久研究（补升 %d 级）" % [Research.NODES.size(), upgraded]

func cmd_unlock_yuri_refit() -> String:
	if MetaProgress.is_yuri_refit_unlocked():
		return "单位养成尤里阵营已处于解锁状态"
	return "已解锁驻防基地「单位养成 · 尤里阵营」" if MetaProgress.unlock_yuri_refit("gm") else "解锁未保存，请检查存档。"

func cmd_unlock_all_cg() -> String:
	const Catalog = preload("res://scripts/ui/campaign_cg_catalog.gd")
	var previous: Dictionary = MetaProgress.campaign_cg.duplicate(true)
	var total := 0
	var added := 0
	for group: Dictionary in Catalog.GROUPS:
		for clip in group.get("clips", []):
			var cid := str(clip[0])
			total += 1
			if MetaProgress.campaign_cg.get(cid) != true:
				MetaProgress.campaign_cg[cid] = true
				added += 1
	if not MetaProgress.save():
		MetaProgress.campaign_cg = previous
		return "战役 CG 解锁失败，请检查存档。"
	Events.meta_changed.emit()
	return "已解锁全部 %d 部战役 CG（新增 %d 部）" % [total, added]

func cmd_unlock_all_cosmetics() -> String:
	const Catalog = preload("res://scripts/rules/cosmetic_catalog.gd")
	const Styles = preload("res://scripts/units/unit_cosmetics.gd")
	var previous: Dictionary = MetaProgress.owned_cosmetics.duplicate(true)
	var keys := {}
	for dict in [
		Styles.SKINS, Styles.PAINT, Styles.TOP, Styles.WINGS, Styles.TAILS, Styles.TRACKS,
		Catalog.SKIN_NAMES, Catalog.WEAPON_NAMES, Catalog.VICTORY_SKINS,
		GameData.meta_config.get("cosmetic_win_rewards", {}),
		GameData.meta_config.get("cosmetic_research_rewards", {}),
	]:
		for k in dict:
			var id := str(k)
			if id != "stock" and not id.is_empty():
				keys[id] = true
	var added := 0
	for id: String in keys:
		if MetaProgress.owned_cosmetics.get(id) != true:
			MetaProgress.owned_cosmetics[id] = true
			added += 1
	if not MetaProgress.save():
		MetaProgress.owned_cosmetics = previous
		return "外观解锁失败，请检查存档。"
	Events.meta_changed.emit()
	return "已解锁全部 %d 项涂装与外观（新增 %d 项）" % [keys.size(), added]

func cmd_unlock_all_skills() -> String:
	var n := 0
	for s in GameData.skills:
		if MetaProgress.unlock_skill(str(s.get("id", ""))):
			n += 1
	return "已解锁全部技能（新增 %d 个）" % n

func cmd_reset_skills() -> String:
	MetaProgress.unlocked_skills.clear()
	MetaProgress.save()
	Events.meta_changed.emit()
	return "已清空抽取得到的技能（只保留通用技能）"

func cmd_complete_hero_contracts() -> String:
	var result := preload("res://scripts/admin/gm_hero_contracts.gd").complete(MetaProgress)
	if not result.ok: return str(result.error)
	return "已获得并完成全部 %d 个英雄契约，已解锁 %d 张专属技能（新增 %d 张）。" % [result.contracts, result.rewards, result.added]

func cmd_unlock_all_heroes() -> String:
	var result := preload("res://scripts/admin/gm_heroes.gd").unlock_all(MetaProgress)
	if not result.ok: return str(result.error)
	return "已解锁全部 %d 名英雄（新增 %d 名）。开新局后按各自规则出场；天赋等级与专属卡契约独立。" % [result.total, result.added]

func cmd_set_idle_hours(hours: float) -> String:
	# 直接把 last_tick 往前推，模拟挂机了 N 小时
	MetaProgress.idle["last_tick_unix"] = float(Time.get_unix_time_from_system()) - hours * 3600.0
	MetaProgress.save()
	Events.meta_changed.emit()
	return "已模拟挂机 %.1f 小时（去驻防界面即可领取）" % hours

func cmd_reset_meta() -> String:
	MetaProgress.reset_save()
	return "已重置局外存档"

func cmd_reload_data() -> String:
	GameData.reload()
	return "已热重载 data/ 下的全部配置"

# ------------------------------------------------------------------ 肉鸽远征 & 战区指挥 GM

func cmd_expedition_add_supplies(amount: int) -> String:
	if Expedition.state.is_empty():
		return "当前没有进行中的肉鸽远征"
	var next: Dictionary = Expedition.state.duplicate(true)
	next.supplies = maxi(0, int(next.get("supplies", 0)) + amount)
	next.supply_action = "GM 调拨"
	if not Expedition.commit(next):
		return "远征补给写入失败：" + Expedition.error
	return "当前远征补给 +%d，现有 %d" % [amount, int(Expedition.state.supplies)]

func is_warzone_slg_unlocked() -> bool:
	return true

func cmd_set_warzone_slg_unlocked(_unlocked: bool) -> String:
	set_flag("unlock_warzone_slg", true)
	return "「战区指挥」SLG 模式已永久解锁开放"

func cmd_warzone_add_resources(funds_delta: int, supply_delta: int) -> String:
	if not Warzone.has_active_save():
		return "当前没有进行中的战区指挥存档"
	var next: Dictionary = Warzone.state.duplicate(true)
	next.funds = maxi(0, int(next.get("funds", 0)) + funds_delta)
	next.supply = maxi(0, int(next.get("supply", 0)) + supply_delta)
	if not Warzone.commit(next):
		return "战区资源写入失败：" + Warzone.error
	return "战区资源已增加：资金 +%d（现 %d）、补给 +%d（现 %d）" % [funds_delta, int(Warzone.state.funds), supply_delta, int(Warzone.state.supply)]

func cmd_warzone_reset() -> String:
	Warzone.reset_campaign()
	return "已清空战区指挥存档"
