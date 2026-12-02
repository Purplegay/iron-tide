extends RefCounted
## 《铁潮：战区指挥》V9 肉鸽化卡牌与大地图英雄招募系统
## 包含：
## 1) 地图事件招募英雄（取代战区自动白送英雄，盟军/苏军各 6 位英雄分布于 108 格大陆）
## 2) 10 种肉鸽风味「🃏 地图事件牌」（风险/收益 2~3 选 1 抉择）
## 3) 16 张「✨ 战术 Buff 牌」（普通/稀有/史诗/传说，大世界战略与 RTS 战区双端实时生效）

const WorldGrid = preload("res://scripts/warzone/grand_world_map.gd")

const RARITY_COLORS := {
	"普通": "#cbd5e1",
	"稀有": "#38bdf8",
	"史诗": "#c084fc",
	"传说": "#facc15"
}

const RARITY_WEIGHTS := {
	"普通": 1.0,
	"稀有": 0.72,
	"史诗": 0.42,
	"传说": 0.20
}

const HERO_RECRUIT_ALLIED: Array[Dictionary] = [
	{
		"hero_id": "MTNK", "name": "北辰 · 星铠", "role": "重装突击车长", "cost": 700,
		"story": "盟军王牌灰熊车长「北辰」的先遣车组正在本区休整，装甲与行军光环能极大提升主力集群推进效率。",
		"alt_label": "婉拒入队 · 交换前线补给（+$450 军费并抽 1 张 Buff 牌）"
	},
	{
		"hero_id": "E1", "name": "守望者", "role": "铁壁步兵指挥官", "cost": 500,
		"story": "传奇盟军大兵「守望者」在战壕阵地坚守待命，具备极强生存韧性与步兵阵地指挥光环。",
		"alt_label": "留守当地 · 转为移交战备金（+$400 军费并抽 1 张 Buff 牌）"
	},
	{
		"hero_id": "FV", "name": "引片 · 雨幕放映师", "role": "高机动支援车长", "cost": 650,
		"story": "多功能步兵车王牌「引片」截获了敌军频段，入队后可兼任防空、速修与机动支援核心。",
		"alt_label": "移交维修件 · 获 $450 军费并抽 1 张 Buff 牌"
	},
	{
		"hero_id": "TANY", "name": "谭雅", "role": "特种斩首突击手", "cost": 900,
		"story": "盟军传奇特工「谭雅」潜伏在本区外围，擅长瞬秒步兵与 C4 爆破敌方核心建筑。",
		"alt_label": "保持隐蔽 · 获取侦察密报（+2⚡ 能量并抽 1 张 Buff 牌）"
	},
	{
		"hero_id": "ORCA", "name": "游隼 · 极昼巡航", "role": "王牌制空战机", "cost": 950,
		"story": "极昼中队王牌入侵者战机「游隼」迫降在临时野战跑道，整备完毕即可随时加入你的突击编队。",
		"alt_label": "提供空情支援 · 获 +2⚡ 能量并抽 1 张 Buff 牌"
	},
	{
		"hero_id": "TNKD", "name": "钨锋", "role": "重甲反坦猎手", "cost": 1000,
		"story": "FutureTech 试验型坦克杀手「钨锋」已完成磁轨校准，对重型装甲集群具有毁灭性穿透力。",
		"alt_label": "仅接收测试数据 · 获 $550 军费并抽 1 张 Buff 牌"
	}
]

const HERO_RECRUIT_SOVIET: Array[Dictionary] = [
	{
		"hero_id": "HTNK", "name": "铁脊 · 熔炉", "role": "重坦钢铁尖兵", "cost": 750,
		"story": "苏军近卫犀牛王牌「铁脊」正驻防在本区前沿，重甲与炮火光环可强行撕开正面铁壁防线。",
		"alt_label": "婉拒入队 · 交换前线补给（+$450 军费并抽 1 张 Buff 牌）"
	},
	{
		"hero_id": "E2", "name": "炉火", "role": "近卫步兵英雄", "cost": 500,
		"story": "传奇动员兵「炉火」率领老兵班坚守据点，入队后可显著强化正面步兵推进火力。",
		"alt_label": "留守当地 · 转为移交战备金（+$400 军费并抽 1 张 Buff 牌）"
	},
	{
		"hero_id": "HARV", "name": "老秤 · 第九地磅", "role": "武装矿车传奇", "cost": 650,
		"story": "传奇武装采矿车「老秤」连同满载热锭巨爪现身矿带，兼具战地采矿续航与前线压制火力。",
		"alt_label": "卸载金矿储备 · 获 $550 军费并抽 1 张 Buff 牌"
	},
	{
		"hero_id": "BORIS", "name": "鲍里斯", "role": "王牌火控英雄", "cost": 900,
		"story": "苏军传奇英雄「鲍里斯」在本区等待集结令，配备重型突击步枪与米格空袭激光指示器。",
		"alt_label": "移交空袭坐标 · 获 +2⚡ 能量并抽 1 张 Buff 牌"
	},
	{
		"hero_id": "TTNK", "name": "雷铸 · 铜冕雷炉", "role": "磁暴装甲核心", "cost": 950,
		"story": "磁暴装甲英雄「雷铸」正在本区高压变电站充能，链式雷霆足以瘫痪大片敌军防线。",
		"alt_label": "并网输电 · 获 +2⚡ 能量并抽 1 张 Buff 牌"
	},
	{
		"hero_id": "TERROR", "name": "燃芯", "role": "定向防爆工兵", "cost": 850,
		"story": "苏军防爆工兵英雄「燃芯」携定向爆破筒与热能推盾抵达战区，擅长安全投雷爆破与高机动反杀。",
		"alt_label": "移交爆破弹药 · 获 $500 军费并抽 1 张 Buff 牌"
	}
]

const BUFF_CARDS: Array[Dictionary] = [
	{
		"id": "buff_ap_ammo", "name": "穿甲钨芯弹药", "rarity": "普通", "scope": "rts", "max_stack": 3, "icon": "⚡",
		"desc": "战区 RTS 内我方全部单位攻击力 +12%（可叠加 3 层）。"
	},
	{
		"id": "buff_reactive_armor", "name": "复合反应装甲", "rarity": "普通", "scope": "rts", "max_stack": 3, "icon": "🛡",
		"desc": "战区 RTS 内我方全部单位最大生命 +15%（可叠加 3 层）。"
	},
	{
		"id": "buff_turbo_engine", "name": "涡轮增压引擎", "rarity": "普通", "scope": "rts", "max_stack": 2, "icon": "🏎",
		"desc": "战区 RTS 内我方全部单位移动速度 +12%（可叠加 2 层）。"
	},
	{
		"id": "buff_ore_overclock", "name": "富矿精炼超频", "rarity": "普通", "scope": "world", "max_stack": 3, "icon": "💎",
		"desc": "大世界全境已解放战区每回合矿产收益 +20%（可叠加 3 层）。"
	},
	{
		"id": "buff_rapid_loader", "name": "装填超频模块", "rarity": "稀有", "scope": "rts", "max_stack": 2, "icon": "🔥",
		"desc": "战区 RTS 内我方全部单位开火射速 +15%（可叠加 2 层）。"
	},
	{
		"id": "buff_optics_calib", "name": "光学火控校准", "rarity": "稀有", "scope": "rts", "max_stack": 2, "icon": "🎯",
		"desc": "战区 RTS 内我方全部单位攻击射程 +10%（可叠加 2 层）。"
	},
	{
		"id": "buff_split_doctrine", "name": "双线穿插指令", "rarity": "稀有", "scope": "world", "max_stack": 2, "icon": "✂",
		"desc": "大世界每回合部队分流次数上限 +1 次（可叠加 2 层）。"
	},
	{
		"id": "buff_orbital_capacitor", "name": "轨道充能矩阵", "rarity": "稀有", "scope": "world", "max_stack": 2, "icon": "🛰",
		"desc": "战略能量上限 +1，且每回合结束额外恢复 +1⚡ 战略能量。"
	},
	{
		"id": "buff_forward_budget", "name": "前沿战备拨款", "rarity": "稀有", "scope": "rts", "max_stack": 2, "icon": "💰",
		"desc": "每次进入敌占战区开战时，额外空投 +$650 战地军费入账（每战区生效一次）。"
	},
	{
		"id": "buff_nano_repair", "name": "野战纳米维修", "rarity": "史诗", "scope": "rts", "max_stack": 1, "icon": "🔧",
		"desc": "进入任意战区 RTS 时，我方单位全员回满生命并获得 20% 最大生命开场护盾。"
	},
	{
		"id": "buff_veteran_cadre", "name": "铁血老兵编制", "rarity": "史诗", "scope": "rts", "max_stack": 1, "icon": "🎖",
		"desc": "大世界范围补兵与战区内范围直造出的作战单位直接以 1 星老兵入场！"
	},
	{
		"id": "buff_rail_logistics", "name": "战略铁路网", "rarity": "史诗", "scope": "world", "max_stack": 2, "icon": "🚂",
		"desc": "大世界全部我方编队每回合最大行动力 +1 格（立即补充 1 格）。"
	},
	{
		"id": "buff_relay_network", "name": "远程生产中继", "rarity": "史诗", "scope": "world", "max_stack": 2, "icon": "📡",
		"desc": "大世界基地、兵营与战车工厂的生产覆盖范围全部 +1 跳！"
	},
	{
		"id": "buff_blitz_master", "name": "闪电突袭专家", "rarity": "史诗", "scope": "world", "max_stack": 1, "icon": "⚔",
		"desc": "大世界「闪电突袭快攻」我方等效战力 +25%，且大捷额外获 +$300 赏金。"
	},
	{
		"id": "buff_pre_barrage", "name": "焦土先手轰击", "rarity": "传说", "scope": "rts", "max_stack": 1, "icon": "💥",
		"desc": "首次杀入任何敌占战区 RTS 时，全场敌方建筑与守军自动先承受 20% 先手炮击削血！"
	},
	{
		"id": "buff_hero_aura", "name": "英雄指挥光环", "rarity": "传说", "scope": "rts", "max_stack": 1, "icon": "👑",
		"desc": "每通过地图事件招募 1 名英雄，战区 RTS 我方全军额外获得 +8% 攻击与 +8% 生命！"
	}
]

const MAP_EVENT_CARDS: Array[Dictionary] = [
	{
		"id": "evt_secret_armory",
		"title": "🃏 战地事件：秘密军火库",
		"rarity": "稀有",
		"story": "先遣侦察兵在废弃地下机库发现了一批未启封的战前军工补给箱，里面封存着高级战术改装模组和完好装甲车。",
		"choices": [
			{"label": "✨ 启封战术模组（立刻 3 选 1 抽取战术 Buff 牌）", "cost_funds": 0, "effect": "draft_buff", "color": "#c084fc"},
			{"label": "🛡 接收封存装甲（花 $450 立刻编入 3 辆主力坦克）", "cost_funds": 450, "effect": "tanks_3", "color": "#38bdf8"},
			{"label": "💰 变卖多余物资（直接入账 +$600 军费）", "cost_funds": 0, "effect": "funds_600", "color": "#fde047"}
		]
	},
	{
		"id": "evt_hero_radio",
		"title": "🃏 战地事件：前线英雄加密电台",
		"rarity": "史诗",
		"story": "本区旧信号塔截获了一段友军传奇王牌发出的求援与集结坐标！我们可以立刻破译定位，或利用信号塔给卫星充能。",
		"choices": [
			{"label": "⭐ 追踪英雄信号（揭示最近 1 处英雄招募点并 +1⚡ 能量）", "cost_funds": 0, "effect": "reveal_hero", "color": "#fde047"},
			{"label": "✨ 破译战术手册（立刻 3 选 1 抽取战术 Buff 牌）", "cost_funds": 0, "effect": "draft_buff", "color": "#c084fc"}
		]
	},
	{
		"id": "evt_chrono_caravan",
		"title": "🃏 战地事件：超时空黑市商队",
		"rarity": "史诗",
		"story": "一支游走在战区边缘的神秘商队愿意用军工机密与我们交易——高风险高回报，或者只收一笔过路税。",
		"choices": [
			{"label": "🎲 高价豪赌（花 $500 抽取 1 张高级 Buff 牌 + 2 辆重坦）", "cost_funds": 500, "effect": "high_buff_and_tanks", "color": "#c084fc"},
			{"label": "💰 稳健征收补给税（立即入账 +$700 军费）", "cost_funds": 0, "effect": "funds_700", "color": "#4ade80"}
		]
	},
	{
		"id": "evt_intel_cell",
		"title": "🃏 战地事件：敌后情报暗桩",
		"rarity": "稀有",
		"story": "潜伏在本区的情报组送来了一份完整的战区布防图与敌军炮兵弹药库坐标。",
		"choices": [
			{"label": "📡 全方位扫图（免费揭开周围 3 块未知黑幕战区）", "cost_funds": 0, "effect": "reveal_3", "color": "#38bdf8"},
			{"label": "💥 破坏敌军弹药库（相邻敌占战区守军全员削弱至 60%）", "cost_funds": 0, "effect": "weaken_neighbors", "color": "#f87171"}
		]
	},
	{
		"id": "evt_drill_camp",
		"title": "🃏 战地事件：王牌教官野战特训",
		"rarity": "稀有",
		"story": "退居二线的王牌战地教官驻扎在此，愿为途经的主力编队开展紧急实弹演练或传授战术卡片。",
		"choices": [
			{"label": "🎖 全队老兵晋升（当前编队全员晋升 1 级老兵）", "cost_funds": 0, "effect": "vet_army", "color": "#fde047"},
			{"label": "✨ 领取战术教范（立刻 3 选 1 抽取战术 Buff 牌）", "cost_funds": 0, "effect": "draft_buff", "color": "#c084fc"}
		]
	},
	{
		"id": "evt_abandoned_mcv",
		"title": "🃏 战地事件：遗弃机动基地车",
		"rarity": "史诗",
		"story": "我们在公路旁的伪装网下发现了一辆损毁轻微的机动基地车残骸，花点零件钱就能当场修复启用！",
		"choices": [
			{"label": "✈ 紧急修复启用（花 $600 向本战区空降 1 辆可用 MCV）", "cost_funds": 600, "effect": "fix_mcv", "color": "#fde047"},
			{"label": "💰 拆解回收稀有合金（立即入账 +$800 军费）", "cost_funds": 0, "effect": "funds_800", "color": "#4ade80"}
		]
	},
	{
		"id": "evt_rich_vein",
		"title": "🃏 战地事件：高纯度宝石矿脉",
		"rarity": "普通",
		"story": "工程勘探车在本区地下探测到高纯度宝石矿脉，适合抢采变现或铺设长期采矿管线。",
		"choices": [
			{"label": "💎 长期精炼管网（全境每回合矿产永久 +12%）", "cost_funds": 0, "effect": "income_12", "color": "#4ade80"},
			{"label": "💰 紧急抢采变现（国库当场入账 +$850）", "cost_funds": 0, "effect": "funds_850", "color": "#fde047"}
		]
	},
	{
		"id": "evt_field_hospital",
		"title": "🃏 战地事件：野战抢修与医疗站",
		"rarity": "稀有",
		"story": "一座完好的前线联合抢修站仍在运作，能够修复重损装甲、甚至将阵亡负伤的英雄重新救回归队！",
		"choices": [
			{"label": "🩺 全面整备（恢复全队满血，若有负伤英雄则花 $350 救回 1 名归队）", "cost_funds": 0, "effect": "heal_or_rescue_hero", "color": "#4ade80"},
			{"label": "✨ 搜集医疗纳米模组（立刻 3 选 1 抽取战术 Buff 牌）", "cost_funds": 0, "effect": "draft_buff", "color": "#c084fc"}
		]
	},
	{
		"id": "evt_fuel_depot",
		"title": "🃏 战地事件：高速燃料补给站",
		"rarity": "普通",
		"story": "本区油库储存着高辛烷值军用燃油，可立刻为全部编队加注实施大范围强行军。",
		"choices": [
			{"label": "⚡ 全军强行军（我方全部编队本回合行动力 +2 格）", "cost_funds": 0, "effect": "moves_plus_2", "color": "#38bdf8"},
			{"label": "✨ 顺手抽 1 张战术 Buff 牌（3 选 1）", "cost_funds": 0, "effect": "draft_buff", "color": "#c084fc"}
		]
	},
	{
		"id": "evt_nuclear_crate",
		"title": "🃏 战地事件：加密高能货柜",
		"rarity": "传说",
		"story": "敌军撤退时遗落的最高机密军列货柜，里面同时装着轨道充能核心与顶级实验重坦。",
		"choices": [
			{"label": "⚡ 超频卫星核心（战略能量上限 +1 并立刻回满）", "cost_funds": 0, "effect": "energy_max_full", "color": "#22d3ee"},
			{"label": "🛡 接管顶级实验重坦（编队立刻获 2 辆光棱/天启坦克）", "cost_funds": 0, "effect": "heavy_2", "color": "#a78bfa"}
		]
	}
]

static func hero_pool(country: String) -> Array[Dictionary]:
	return HERO_RECRUIT_SOVIET if country == WorldGrid.FACTION_SOVIET else HERO_RECRUIT_ALLIED

static func hero_def(hero_id: String) -> Dictionary:
	for row: Dictionary in HERO_RECRUIT_ALLIED:
		if str(row.hero_id) == hero_id:
			return row
	for row: Dictionary in HERO_RECRUIT_SOVIET:
		if str(row.hero_id) == hero_id:
			return row
	return {}

static func buff_def(buff_id: String) -> Dictionary:
	for row: Dictionary in BUFF_CARDS:
		if str(row.id) == buff_id:
			return row
	return {}

static func event_def(evt_id: String) -> Dictionary:
	for row: Dictionary in MAP_EVENT_CARDS:
		if str(row.id) == evt_id:
			return row
	return {}

static func rarity_color(rarity: String) -> Color:
	return Color(str(RARITY_COLORS.get(rarity, "#cbd5e1")))

## 在 108 格大世界确定性铺设「⭐ 英雄招募事件」、「🃏 地图事件牌」与「✨ 战术 Buff 牌」节点
static func generate_initial_map_cards(country: String) -> Dictionary:
	var out: Dictionary = {}
	var hpool := hero_pool(country)
	# 6 位阵营英雄的确定性大世界分布（近→中→远覆盖全图，首发霜港 s_0_4 东邻 s_1_4 首回合即可遇到第 1 位英雄！）
	var hero_sids: Array[String] = ["s_1_4", "s_2_2", "s_3_6", "s_5_3", "s_7_5", "s_9_2"]
	for i in mini(hpool.size(), hero_sids.size()):
		var sid := hero_sids[i]
		var h: Dictionary = hpool[i]
		out[sid] = {
			"kind": "hero_recruit",
			"hero_id": str(h.hero_id),
			"title": "⭐ 招募 %s" % str(h.name),
			"claimed": false
		}

	# 14 处「✨ 战术 Buff 牌」节点（北邻 s_0_3 开局 1 步即达，立即体验肉鸽 3 选 1 Buff 牌！）
	var buff_sids: Array[String] = [
		"s_0_3", "s_2_5", "s_3_1", "s_4_4", "s_4_7", "s_5_1", "s_6_5",
		"s_6_8", "s_7_2", "s_8_4", "s_8_7", "s_9_5", "s_10_1", "s_10_6"
	]
	for bsid: String in buff_sids:
		if out.has(bsid):
			continue
		out[bsid] = {
			"kind": "buff_card",
			"title": "✨ 战术 Buff 牌",
			"claimed": false
		}

	# 14 处「🃏 地图事件牌」节点（南邻 s_0_5 开局 1 步即达，体验风险/收益事件抉择！）
	var evt_sids: Array[String] = [
		"s_0_5", "s_1_2", "s_2_6", "s_3_3", "s_4_0", "s_5_5", "s_5_8",
		"s_6_2", "s_7_0", "s_7_7", "s_8_2", "s_9_7", "s_10_3", "s_11_6"
	]
	for idx in evt_sids.size():
		var esid := evt_sids[idx]
		if out.has(esid):
			continue
		var ed: Dictionary = MAP_EVENT_CARDS[idx % MAP_EVENT_CARDS.size()]
		out[esid] = {
			"kind": "event_card",
			"event_id": str(ed.id),
			"title": "🃏 地图事件",
			"claimed": false
		}

	return out

## 汇总全部已持有「✨ 战术 Buff 牌」对大世界战略与 RTS 战区的综合加成
static func compute_buff_mods(buff_stacks: Dictionary, recruited_hero_count: int = 0) -> Dictionary:
	var ap := int(buff_stacks.get("buff_ap_ammo", 0))
	var ar := int(buff_stacks.get("buff_reactive_armor", 0))
	var tb := int(buff_stacks.get("buff_turbo_engine", 0))
	var rl := int(buff_stacks.get("buff_rapid_loader", 0))
	var op := int(buff_stacks.get("buff_optics_calib", 0))
	var ore := int(buff_stacks.get("buff_ore_overclock", 0))
	var sp := int(buff_stacks.get("buff_split_doctrine", 0))
	var oc := int(buff_stacks.get("buff_orbital_capacitor", 0))
	var fb := int(buff_stacks.get("buff_forward_budget", 0))
	var nr := int(buff_stacks.get("buff_nano_repair", 0))
	var vc := int(buff_stacks.get("buff_veteran_cadre", 0))
	var rail := int(buff_stacks.get("buff_rail_logistics", 0))
	var rnet := int(buff_stacks.get("buff_relay_network", 0))
	var blitz := int(buff_stacks.get("buff_blitz_master", 0))
	var preb := int(buff_stacks.get("buff_pre_barrage", 0))
	var haura := int(buff_stacks.get("buff_hero_aura", 0))
	var hero_bonus := float(recruited_hero_count) * 0.08 * float(haura)

	return {
		"atk_mult": 1.0 + float(ap) * 0.12 + hero_bonus,
		"hp_mult": 1.0 + float(ar) * 0.15 + hero_bonus,
		"speed_mult": 1.0 + float(tb) * 0.12,
		"fire_rate_mult": 1.0 + float(rl) * 0.15,
		"range_mult": 1.0 + float(op) * 0.10,
		"entry_heal_full": nr > 0,
		"entry_shield_ratio": 0.20 if nr > 0 else 0.0,
		"recruit_vet_rank": 1 if vc > 0 else 0,
		"pre_strike_ratio": 0.80 if preb > 0 else 1.0,
		"entry_funds_bonus": fb * 650,
		"extra_moves": rail,
		"extra_range_hops": rnet,
		"extra_splits": sp,
		"income_bonus": float(ore) * 0.20,
		"extra_energy_regen": oc,
		"extra_energy_max": oc,
		"blitz_power_mult": 1.25 if blitz > 0 else 1.0,
		"blitz_bounty_bonus": 300 if blitz > 0 else 0
	}

## 抽取 3 张尚未满层的「✨ 战术 Buff 牌」（按稀有度加权且不重复）
static func roll_buff_draft(buff_stacks: Dictionary, count: int = 3, min_rarity: String = "") -> Array[Dictionary]:
	var eligible: Array[Dictionary] = []
	var allowed_rarities: Array[String] = ["普通", "稀有", "史诗", "传说"]
	if min_rarity == "稀有":
		allowed_rarities = ["稀有", "史诗", "传说"]
	elif min_rarity == "史诗":
		allowed_rarities = ["史诗", "传说"]
	for row: Dictionary in BUFF_CARDS:
		var bid := str(row.id)
		var cur := int(buff_stacks.get(bid, 0))
		if cur >= int(row.get("max_stack", 1)):
			continue
		if not (str(row.get("rarity", "普通")) in allowed_rarities):
			continue
		eligible.append(row)
	if eligible.size() < count:
		for row: Dictionary in BUFF_CARDS:
			var bid := str(row.id)
			if int(buff_stacks.get(bid, 0)) < int(row.get("max_stack", 1)) and not eligible.has(row):
				eligible.append(row)
	var picked: Array[Dictionary] = []
	var pool := eligible.duplicate()
	while picked.size() < count and not pool.is_empty():
		var total_w := 0.0
		for r: Dictionary in pool:
			total_w += float(RARITY_WEIGHTS.get(str(r.get("rarity", "普通")), 1.0))
		var roll := randf() * maxf(0.01, total_w)
		var acc := 0.0
		var chosen_idx := 0
		for idx in pool.size():
			acc += float(RARITY_WEIGHTS.get(str(pool[idx].get("rarity", "普通")), 1.0))
			if roll <= acc:
				chosen_idx = idx
				break
		var item: Dictionary = pool[chosen_idx].duplicate(true)
		item["current_stack"] = int(buff_stacks.get(str(item.id), 0))
		picked.append(item)
		pool.remove_at(chosen_idx)
	return picked
