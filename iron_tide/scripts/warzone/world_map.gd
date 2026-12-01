extends RefCounted
## 《铁潮：战区指挥》V3 9倍超大世界疆域版：
## 160 战略节点 · 9 大战区（面积×9：228×132 立体大陆）· 48 处中立野区与战利品宝箱 · 随机未来公司（亮白色军队）骚扰 · 全新五维收益体系。

const MAX_TURNS := 36
const WORLD_AREA_SCALE := 9
const FACTION_ALLIED := "美国"
const FACTION_SOVIET := "苏俄"
const FACTION_FUTURETECH := "futuretech"
const FUTURETECH_HEX := "#f4f8ff"

const WORLD_TITLE := "卡斯蒂尔大世界 · 40分钟史诗大兵团（160 节点 · 敌方大本营与军营）"
const WORLD_SUBTITLE := "40 分钟快节奏大军团会战（后期 50~60 单位同场交锋）：突破敌方前线军营与副大本营纵深防线，运用超时空转移与军工改造攻克铁幕总司令部"

const MAX_LEGION_UNITS := 24
const MAX_PLAYER_LEGIONS := 8
const NEW_LEGION_COST := 580
const UNIT_AP_MAX := 2
const MCV_AP_MAX := 2
const MCV_COST := 450
const MCV_MAX := 6
const MCV_PACK_REFUND_RATE := 0.70

## 40 分钟大兵团快节奏五维收益常数（保持「自己基地造了采矿车才可采矿」+ 矿区矿场额外加矿）
const HARVESTER_COST := 200
const HARVESTER_INCOME := 320              # 单辆采矿车基础收益（提速成型）
const HARVESTER_REFINERY_BONUS := 140      # 基地建有精炼厂时每辆额外加成
const HARVESTER_RICH_MINE_BONUS := 160     # 矿区/野矿节点额外部署红利（单辆满配最高 +$620/回）
const MAX_HARVESTERS_PER_BASE := 3
const MINE_REFINERY_COST := 280            # 矿区/荒野矿脉直接建造矿场造价
const MINE_REFINERY_INCOME := 240          # 普通富矿区每座矿场每回合额外加矿
const WILD_MINE_REFINERY_EXTRA := 60       # 荒野矿脉每座矿场额外高品位矿脉加成（总计 +$300/回）
const MINE_REFINERY_MAX := 2               # 每个矿区节点最多可建造 2 座矿区矿场
const RAIL_TRADE_BONUS := 70               # 每座连通补给的铁路枢纽/兵站贸易红利
const FUTURETECH_BOUNTY_BASE := 520        # 击溃未来公司骚扰军团基础悬赏
const FUTURETECH_MAX_ACTIVE_RAIDS := 6     # 全图同时活跃的未来公司机动骚扰队上限

const RTS_FUNDS_REFUND_RATE := 0.80
const RTS_OVERFLOW_UNIT_REFUND_RATE := 0.65
const RTS_MAX_MINING_BONUS_RETURN := 3200
const MAX_FACILITY_SLOTS := 13
const MAX_DEFENSES_PER_ZONE := 2
const REPAIR_BAY_HEAL_RATIO := 0.35

## 5 个战术防御站位扇区（提前布防后，在突发防守战中按真实朝向投影到 RTS 对应方位！）
const DEFENSE_ZONE_ORDER := ["front", "north", "south", "center", "rear"]
const DEFENSE_ZONES := {
	"front":  {"id": "front",  "name": "前沿正面", "short": "前线", "desc": "直面敌军主攻方向，优先部署光棱塔、磁暴线圈、巨炮或机枪碉堡。"},
	"north":  {"id": "north",  "name": "北翼侧防", "short": "北翼", "desc": "封锁北侧迂回通道，适合部署防空炮/爱国者与交叉火力碉堡。"},
	"south":  {"id": "south",  "name": "南翼侧防", "short": "南翼", "desc": "封锁南侧包抄路线，与正面阵地构成交叉火力网。"},
	"center": {"id": "center", "name": "核心阵地", "short": "核心", "desc": "贴身拱卫基地建筑与矿场，阻挡突防装甲与空降奇袭。"},
	"rear":   {"id": "rear",   "name": "后方纵深", "short": "后防", "desc": "布置后排防空阵地或远射重炮，保护电厂、实验室与超武。"}
}

## 按已占领且补给连通节点类型产生的稳定领地税收（断供节点税收为 0，40 分钟大兵团节奏提速）
const TERRITORY_TAX_BY_KIND := {
	"hq": 460,
	"rail_hub": 240,
	"fortress": 240,
	"airfield": 210,
	"depot": 180,
	"radar": 160,
	"wild_vault": 190,
	"wild_ruin": 160,
	"wild_camp": 135,
	"wild_mine": 120,
	"mine": 110,
	"pass": 115,
	"bridge": 110
}

const NODE_KINDS := {
	"hq": {"label": "总指挥部", "desc": "核心主基地与战略补给源。夺下敌方东岸总司令部并在补给连通下守住 1 回合即获胜。"},
	"mine": {"label": "富矿区", "desc": "蕴藏丰富矿脉。在总指挥部或已展开 MCV 附近（默认 1 跳内，科技可升级）且补给连通时，可直接建矿场（最多 2 座，每座 +$180/回额外加矿），展开 MCV 自建采矿车还可叠加 +$120/辆矿脉红利。"},
	"depot": {"label": "物资兵站", "desc": "大型后勤编组节点，提高全军编制运力上限并提供铁路后勤贸易红利。"},
	"bridge": {"label": "跨河大桥", "desc": "跨河交通咽喉。桥梁被炸毁后会阻断通行与补给线，需派军团或 MCV 抢修。"},
	"rail_hub": {"label": "铁路枢纽", "desc": "核心铁路动脉。保持铁路连通时可招募重装单位并产出高额领地税收与贸易红利。"},
	"airfield": {"label": "前线机场", "desc": "控制后大幅拓展周边视野，并为所有参战军团提供 +10% 空中支援火力。"},
	"radar": {"label": "雷达观察站", "desc": "战略侦察枢纽。夺占后自动驱散周围 2 跳战争迷雾并实时监控敌军与未来公司动向。"},
	"pass": {"label": "山地隘口", "desc": "崇山间的咽喉要道，攻守兼备，可作为战略迂回支点。"},
	"fortress": {"label": "重装要塞", "desc": "铁幕集团修筑的坚固筑垒防线，自带守军工事加成。"},
	"wild_camp": {"label": "荒野营地", "desc": "中立野区前哨。清剿守卫立刻爆出一次性军费战利品宝箱，占领后并入领地税收。"},
	"wild_mine": {"label": "荒野矿脉", "desc": "未开发的野外富矿！清剿即得矿石赏金；在已展开 MCV 附近（默认 1 跳内）且补给连通时可直接建矿场（最多 2 座，每座 +$220/回额外加矿），展开 MCV 造采矿车还可叠加红利。"},
	"wild_ruin": {"label": "科技遗迹", "desc": "旧时代军工废墟，常有亮白色未来公司勘探队出没。夺取可获丰厚科技基金与补给。"},
	"wild_vault": {"label": "未来金库", "desc": "未来公司秘密设立的野区物资金库，由亮白色精锐守卫，攻破立获巨额军费赏金！"}
}

## 遭遇战全套基地建筑目录（含船厂；科技建筑全局覆盖全战区，车厂/兵营/船厂具备可升级的局部建造范围！）
const FACILITY_ORDER := ["refinery", "war_factory", "repair_bay", "defense", "barracks", "shipyard", "radar", "tech_lab", "power_plant", "ore_purifier", "spy_clone", "tactical_sw", "super_weapon"]
const PRODUCTION_FACILITIES := ["war_factory", "barracks", "shipyard"]
const GLOBAL_TECH_FACILITIES := ["radar", "tech_lab", "spy_clone"]
const CORE_FACILITY_ORDER := ["refinery", "war_factory", "repair_bay", "defense"]

const FACILITIES := {
	"refinery": {
		"id": "refinery", "name": "矿石精炼场", "short": "矿厂", "cost": 360, "range_hops": 0, "category": "经济",
		"income_bonus": 100, "allied_bid": "GAREFN", "soviet_bid": "NAREFN",
		"desc": "解锁本基地造采矿车并使每辆额外创收 +$100/回；RTS 自动部署精炼场。"
	},
	"war_factory": {
		"id": "war_factory", "name": "战车工厂", "short": "重工", "cost": 420, "range_hops": 2, "category": "生产",
		"discount": 0.90, "allied_bid": "GAWEAP", "soviet_bid": "NAWEAP",
		"desc": "建造范围 2 跳（科技树可升级 · 不随 MCV 移动）：覆盖范围内任意己方安全节点皆可建造/招募装甲载具与重装（9折）、造采矿车/新 MCV/新军团；MCV 打包迁走后车厂留在原地继续生效；RTS 同步部署。"
	},
	"repair_bay": {
		"id": "repair_bay", "name": "维修工厂", "short": "维修", "cost": 300, "range_hops": 1, "category": "后勤",
		"heal_ratio": 0.35, "allied_bid": "GADEPT", "soviet_bid": "NADEPT",
		"desc": "辐射 1 跳：回合末自动修护 35% 耐久并使军团维护费减半；RTS 自动部署维修厂。"
	},
	"defense": {
		"id": "defense", "name": "标准防塔阵", "short": "防塔", "cost": 340, "range_hops": 0, "category": "防御",
		"defense_bonus": 0.25, "allied_bid": "ATESLA", "soviet_bid": "TESLA", "tower_count": 2,
		"desc": "快捷前沿双防塔阵地（守备战力 +25%），进入 RTS 在基地前沿部署 2 座光棱塔/磁暴线圈。"
	},
	"barracks": {
		"id": "barracks", "name": "前线兵营", "short": "兵营", "cost": 220, "range_hops": 2, "category": "生产",
		"allied_bid": "GAPILE", "soviet_bid": "NAHAND",
		"desc": "建造范围 2 跳（科技树可升级 · 不随 MCV 移动）：覆盖范围内任意己方安全节点皆可建造/招募步兵与特种步兵；MCV 打包迁走后兵营留在原地继续生效；RTS 战场同步部署真实兵营。"
	},
	"shipyard": {
		"id": "shipyard", "name": "造船厂", "short": "船厂", "cost": 360, "range_hops": 2, "category": "生产",
		"allied_bid": "GAYARD", "soviet_bid": "NAYARD",
		"desc": "建造范围 2 跳（科技树与干船坞改造可升级 · 不随 MCV 移动）：覆盖范围内任意己方安全节点皆可建造/招募海军舰船（驱逐舰/潜艇/防空舰/航母/无畏）；MCV 打包迁走后船厂留在原地继续生效；RTS 战场自动启用水道部署船厂与舰队。"
	},
	"radar": {
		"id": "radar", "name": "空指部 / 雷达", "short": "雷达", "cost": 380, "range_hops": 0, "global_tech": true, "category": "科技",
		"allied_bid": "GAAIRC", "soviet_bid": "NARADR",
		"desc": "【全局科技覆盖】全战区建成 1 座即全局解锁中阶特种兵种（飞行兵/幻影/V3/武直/宙斯盾/海蝎）与高阶防塔；所在点驱散 2 跳黑雾；RTS 真实部署。"
	},
	"tech_lab": {
		"id": "tech_lab", "name": "作战实验室", "short": "高科", "cost": 560, "range_hops": 0, "global_tech": true, "category": "科技",
		"allied_bid": "GATECH", "soviet_bid": "NATECH",
		"desc": "【全局科技覆盖】全战区建成 1 座即全局解锁光棱/天启/基洛夫/航母/无畏/英雄与全部已发现特殊蓝图及巨炮防线；RTS 真实部署。"
	},
	"power_plant": {
		"id": "power_plant", "name": "核电 / 发电厂", "short": "电厂", "cost": 240, "range_hops": 0, "category": "经济",
		"allied_bid": "GAPOWR", "soviet_bid": "NANRCT",
		"desc": "充沛电力保障：RTS 开局自带高额电力冗余（防低电停塔），大地图领地税 +$40/回。"
	},
	"ore_purifier": {
		"id": "ore_purifier", "name": "精炼器 / 工业厂", "short": "工业", "cost": 520, "range_hops": 2, "category": "经济",
		"allied_bid": "GAOREP", "soviet_bid": "NAINDP",
		"desc": "遭遇战顶级经济建筑：本基地采矿收入再 +30% 且辐射 2 跳招募再享折扣；RTS 真实部署。"
	},
	"spy_clone": {
		"id": "spy_clone", "name": "间谍卫星 / 复制中心", "short": "特勤", "cost": 460, "range_hops": 0, "global_tech": true, "category": "科技",
		"allied_bid": "GASPYSAT", "soviet_bid": "NACLON",
		"desc": "【全局科技覆盖】所在点照亮 4 跳超远视野，苏军全战区步兵招募享 75 折；RTS 真实部署间谍卫星/复制中心！"
	},
	"tactical_sw": {
		"id": "tactical_sw", "name": "超时空 / 铁幕装置", "short": "战术超武", "cost": 760, "range_hops": 4, "category": "超武",
		"allied_bid": "GACSPH", "soviet_bid": "NAIRON",
		"desc": "辐射 4 跳战术超武（覆盖区内己方战力 +12%）；RTS 战场直接带入真实超时空传送仪/铁幕装置！"
	},
	"super_weapon": {
		"id": "super_weapon", "name": "终极超级武器", "short": "超武", "cost": 980, "range_hops": 4, "category": "超武",
		"allied_bid": "GAWEAT", "soviet_bid": "NAMISL",
		"desc": "辐射 4 跳战略威慑（覆盖区内全军战力 +18%）；RTS 防守战直接带入真实天气控制机/核弹发射井！"
	}
}

## 遭遇战完整可提前站位部署的防御工事目录（须由 MCV 基地车进驻展开或位于总指挥部方可修筑，应对突发防守关卡！）
const DEFENSE_CATALOG := {
	FACTION_ALLIED: [
		{"id": "GAPILL", "name": "机枪碉堡", "cost": 150, "power": 18.0, "req_tech": "", "req_hops": 0, "role": "反步兵", "desc": "物美价廉的前沿碉堡，克制步兵与轻甲突袭。"},
		{"id": "NASAM",  "name": "爱国者飞弹", "cost": 220, "power": 22.0, "req_tech": "", "req_hops": 0, "role": "防空", "desc": "防空导弹阵地，拦截飞行兵与未来公司空袭。"},
		{"id": "GAWALL", "name": "盟军围墙阵", "cost": 110, "power": 14.0, "req_tech": "", "req_hops": 0, "role": "掩体", "desc": "在对应扇区提前筑起 4 段混凝土围墙阻滞装甲冲锋。"},
		{"id": "ATESLA", "name": "光棱塔", "cost": 320, "power": 40.0, "req_tech": "radar", "req_hops": 0, "role": "重防", "desc": "需全局建有空指部/雷达：高能激光远程狙杀重装坦克。"},
		{"id": "GAGAP",  "name": "裂缝产生器", "cost": 260, "power": 24.0, "req_tech": "radar", "req_hops": 0, "role": "隐蔽", "desc": "需全局建有空指部/雷达：迷雾遮蔽阵地，大幅削弱敌军远程火力。"},
		{"id": "GTGCAN", "name": "法国巨炮", "cost": 460, "power": 56.0, "req_tech": "tech_lab", "req_hops": 0, "role": "超重防", "desc": "需全局建有作战实验室：超远射程重炮，一炮粉碎进攻集群！"}
	],
	FACTION_SOVIET: [
		{"id": "NALASR", "name": "哨戒炮", "cost": 150, "power": 18.0, "req_tech": "", "req_hops": 0, "role": "反步兵", "desc": "高射速自动哨戒机炮，清剿步兵与轻甲先头部队。"},
		{"id": "NAFLAK", "name": "防空炮", "cost": 220, "power": 22.0, "req_tech": "", "req_hops": 0, "role": "防空", "desc": "高射爆裂防空炮，有效压制空中突击群。"},
		{"id": "NABNKR", "name": "战斗碉堡", "cost": 190, "power": 24.0, "req_tech": "", "req_hops": 0, "role": "固守", "desc": "钢筋混凝土碉堡，RTS 自动进驻动员兵固守阵地。"},
		{"id": "NAWALL", "name": "苏联围墙阵", "cost": 110, "power": 14.0, "req_tech": "", "req_hops": 0, "role": "掩体", "desc": "在对应扇区提前筑起 4 段苏联围墙卡住装甲通道。"},
		{"id": "TESLA",  "name": "磁暴线圈", "cost": 320, "power": 42.0, "req_tech": "radar", "req_hops": 0, "role": "重防", "desc": "需全局建有雷达：高压闪电链秒杀来犯重型坦克！"},
		{"id": "NAPSIS", "name": "心灵探测器", "cost": 300, "power": 36.0, "req_tech": "tech_lab", "req_hops": 0, "role": "预警", "desc": "需全局建有作战实验室：洞察敌军攻击意图并在 RTS 实战实时预警！"}
	]
}

## 40 个精编核心战略节点（位于 9 倍大世界中央主轴走廊，100% 保留原有拓扑与名城 ID）
const CORE_NODES := [
	{"id": "west_hq", "name": "霜港总指挥部", "kind": "hq", "region": "霜港西岸", "pos": Vector2(0.05, 0.48), "initial_owner": "ally", "rail": true, "bridge": false, "funds": 300, "capacity": 6, "rts_map": "exp_plain", "desc": "北陆联军西岸总指挥部，默认配备精炼厂与战车厂，是主补给源与工业中心。"},
	{"id": "west_mine", "name": "灰岩矿区", "kind": "mine", "region": "霜港西岸", "pos": Vector2(0.09, 0.25), "initial_owner": "ally", "rail": false, "bridge": false, "funds": 80, "capacity": 1, "rts_map": "ore_frontier", "desc": "西岸露天富矿，展开 MCV 并制造采矿车可享矿脉高额红利。"},
	{"id": "north_depot", "name": "白桦物资站", "kind": "depot", "region": "霜港西岸", "pos": Vector2(0.15, 0.36), "initial_owner": "ally", "rail": true, "bridge": false, "funds": 120, "capacity": 3, "rts_map": "exp_plain", "desc": "北线铁路编组站，直接衔接铁河大桥，开局停驻第一工程基地车（MCV）。"},
	{"id": "iron_bridge", "name": "铁河大桥", "kind": "bridge", "region": "霜港西岸", "pos": Vector2(0.24, 0.34), "initial_owner": "ally", "rail": true, "bridge": true, "funds": 75, "capacity": 1, "repair_funds": 240, "rts_map": "river_delta", "desc": "横跨卡斯蒂尔西河的铁路公路两用桥，向东直指红松铁路枢纽。"},
	{"id": "south_ford", "name": "黑水渡口", "kind": "bridge", "region": "霜港西岸", "pos": Vector2(0.14, 0.68), "initial_owner": "ally", "rail": false, "bridge": true, "funds": 75, "capacity": 1, "repair_funds": 200, "rts_map": "crossings", "desc": "南线河谷渡桥，开辟通往赤铜矿谷与南方矿带的第二条战略走廊。"},

	{"id": "rail_hub", "name": "红松铁路枢纽", "kind": "rail_hub", "region": "中游走廊", "pos": Vector2(0.34, 0.37), "initial_owner": "enemy", "rail": true, "bridge": false, "funds": 160, "capacity": 4, "rts_map": "exp_plain", "desc": "中游核心铁路编组枢纽，向北、向东、向南辐射三条主干线。"},
	{"id": "north_airfield", "name": "鹰巢前线机场", "kind": "airfield", "region": "中游走廊", "pos": Vector2(0.32, 0.21), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 140, "capacity": 2, "rts_map": "canal_city", "desc": "中北高地机场，敌方破袭突击群常由此南下袭击铁河大桥。"},
	{"id": "fir_outpost", "name": "冷杉哨站", "kind": "radar", "region": "中游走廊", "pos": Vector2(0.20, 0.17), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 110, "capacity": 1, "rts_map": "exp_plain", "desc": "西河上游警戒雷达哨，夺下即可驱散大片北境冰原黑雾。"},
	{"id": "south_mine", "name": "赤铜矿谷", "kind": "mine", "region": "中游走廊", "pos": Vector2(0.25, 0.72), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 80, "capacity": 1, "rts_map": "ore_frontier", "desc": "富矿山谷，掌控并设 MCV 矿厂采矿车后可成前期财源支柱。"},
	{"id": "stone_pass", "name": "石门隘口", "kind": "pass", "region": "中游走廊", "pos": Vector2(0.32, 0.56), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 80, "capacity": 1, "rts_map": "exp_plain", "desc": "扼守红松枢纽与赤铜矿谷之间的山地咽喉。"},
	{"id": "river_islet", "name": "河心沙洲", "kind": "bridge", "region": "中游走廊", "pos": Vector2(0.45, 0.45), "initial_owner": "enemy", "rail": true, "bridge": true, "funds": 75, "capacity": 1, "repair_funds": 260, "rts_map": "river_delta", "desc": "横跨卡斯蒂尔中游主河道的中央铁路大桥，通向东岸腹地的必经咽喉。"},
	{"id": "south_depot", "name": "松岭兵站", "kind": "depot", "region": "中游走廊", "pos": Vector2(0.39, 0.69), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 120, "capacity": 3, "rts_map": "ore_frontier", "desc": "敌方中南线后勤中转站，连接焦土矿带与中游防线。"},
	{"id": "mid_radar", "name": "雾谷监听站", "kind": "radar", "region": "中游走廊", "pos": Vector2(0.45, 0.28), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 110, "capacity": 1, "rts_map": "exp_plain", "desc": "中游制高点雷达站，可照亮整个卡斯蒂尔中游与北境工业带入口。"},

	{"id": "frost_mine", "name": "冰原富矿", "kind": "mine", "region": "北翼工业带", "pos": Vector2(0.28, 0.08), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 80, "capacity": 1, "rts_map": "ore_frontier", "desc": "北境深处的富矿带，冰原敌军在此囤积大量矿石资源。"},
	{"id": "wolf_radar", "name": "雪狼雷达站", "kind": "radar", "region": "北翼工业带", "pos": Vector2(0.41, 0.11), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 110, "capacity": 1, "rts_map": "exp_plain", "desc": "铁幕北境预警雷达，控制后可穿透北翼工业带战争迷雾。"},
	{"id": "north_bridge", "name": "北境铁桥", "kind": "bridge", "region": "北翼工业带", "pos": Vector2(0.51, 0.16), "initial_owner": "enemy", "rail": true, "bridge": true, "funds": 75, "capacity": 1, "repair_funds": 260, "rts_map": "river_delta", "desc": "北线铁路跨河大桥，是绕过中游防线直插东岸后背的奇兵通道。"},
	{"id": "frost_hub", "name": "霜铁编组站", "kind": "rail_hub", "region": "北翼工业带", "pos": Vector2(0.61, 0.13), "initial_owner": "enemy", "rail": true, "bridge": false, "funds": 160, "capacity": 4, "rts_map": "exp_plain", "desc": "北翼工业铁路总编组站，联通白熊兵工厂与东岸核心防线。"},
	{"id": "bear_factory", "name": "白熊重工城", "kind": "fortress", "region": "北翼工业带", "pos": Vector2(0.58, 0.27), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 150, "capacity": 3, "rts_map": "exp_fortress", "desc": "铁幕集团北岸装甲制造基地，驻有重装坦克警备群。"},
	{"id": "ice_airfield", "name": "冰湖空军基地", "kind": "airfield", "region": "北翼工业带", "pos": Vector2(0.71, 0.09), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 140, "capacity": 2, "rts_map": "canal_city", "desc": "建在冻湖沿岸的战略空军基地，覆盖整个东岸北翼制空权。"},
	{"id": "aurora_depot", "name": "极光补给站", "kind": "depot", "region": "北翼工业带", "pos": Vector2(0.74, 0.22), "initial_owner": "enemy", "rail": true, "bridge": false, "funds": 120, "capacity": 3, "rts_map": "exp_plain", "desc": "供应东岸北翼防线的大型物资枢纽。"},
	{"id": "glacier_pass", "name": "寒脊隘口", "kind": "pass", "region": "北翼工业带", "pos": Vector2(0.67, 0.34), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 80, "capacity": 1, "rts_map": "exp_plain", "desc": "连接白熊重工城与中路东岸防线的山谷通道。"},
	{"id": "tundra_fort", "name": "冻土北堡垒", "kind": "fortress", "region": "北翼工业带", "pos": Vector2(0.84, 0.19), "initial_owner": "enemy", "rail": true, "bridge": false, "funds": 150, "capacity": 2, "rts_map": "exp_fortress", "desc": "拱卫铁幕总司令部北翼的钢铁堡垒。"},

	{"id": "canyon_mine", "name": "裂谷金矿", "kind": "mine", "region": "南翼矿带", "pos": Vector2(0.22, 0.87), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 80, "capacity": 1, "rts_map": "ore_frontier", "desc": "西南峡谷深处的高品位富矿，战略经济价值极高。"},
	{"id": "obsidian_quarry", "name": "黑曜采矿场", "kind": "mine", "region": "南翼矿带", "pos": Vector2(0.36, 0.88), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 80, "capacity": 1, "rts_map": "ore_frontier", "desc": "南翼连片矿带核心，夺下后可支撑多支重装军团维护。"},
	{"id": "swamp_bridge", "name": "毒沼渡桥", "kind": "bridge", "region": "南翼矿带", "pos": Vector2(0.49, 0.74), "initial_owner": "enemy", "rail": false, "bridge": true, "funds": 75, "capacity": 1, "repair_funds": 220, "rts_map": "crossings", "desc": "跨越卡斯蒂尔下游沼泽河谷的唯一公路大桥。"},
	{"id": "south_tunnel", "name": "南岭隧道", "kind": "pass", "region": "南翼矿带", "pos": Vector2(0.51, 0.89), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 80, "capacity": 1, "rts_map": "exp_plain", "desc": "穿山公路隧道，可从极南侧包抄东岸南翼。"},
	{"id": "scorch_depot", "name": "焦土兵站", "kind": "depot", "region": "南翼矿带", "pos": Vector2(0.59, 0.67), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 120, "capacity": 3, "rts_map": "ore_frontier", "desc": "东岸南路前哨补给基地。"},
	{"id": "wind_plateau", "name": "风蚀高地", "kind": "radar", "region": "南翼矿带", "pos": Vector2(0.62, 0.84), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 110, "capacity": 1, "rts_map": "exp_plain", "desc": "俯瞰整个东岸南翼的高地监听站。"},
	{"id": "redsand_airfield", "name": "红砂机场", "kind": "airfield", "region": "南翼矿带", "pos": Vector2(0.73, 0.89), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 140, "capacity": 2, "rts_map": "canal_city", "desc": "南翼沙漠前线机场，驻扎敌方快速突击中队。"},
	{"id": "steel_town", "name": "炼钢重镇", "kind": "rail_hub", "region": "南翼矿带", "pos": Vector2(0.72, 0.72), "initial_owner": "enemy", "rail": true, "bridge": false, "funds": 160, "capacity": 4, "rts_map": "exp_plain", "desc": "东岸南部重工业铁路枢纽，通往铁幕南翼堡垒与核心城。"},
	{"id": "south_bastion", "name": "南翼铁壁垒", "kind": "fortress", "region": "南翼矿带", "pos": Vector2(0.84, 0.76), "initial_owner": "enemy", "rail": true, "bridge": false, "funds": 150, "capacity": 2, "rts_map": "exp_fortress", "desc": "阻挡南路大军北上合围司令部的钢铁要塞。"},

	{"id": "mid_bastion", "name": "断钢前哨", "kind": "fortress", "region": "铁幕核心腹地", "pos": Vector2(0.56, 0.48), "initial_owner": "enemy", "rail": true, "bridge": false, "funds": 150, "capacity": 2, "rts_map": "exp_fortress", "desc": "河心沙洲东桥头堡，阻击中路装甲集群的第一道钢墙。"},
	{"id": "twin_mines", "name": "双子深矿", "kind": "mine", "region": "铁幕核心腹地", "pos": Vector2(0.66, 0.56), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 80, "capacity": 1, "rts_map": "ore_frontier", "desc": "铁幕集团最核心的腹地矿区，双脉共生。"},
	{"id": "east_bastion", "name": "黑铁要塞", "kind": "fortress", "region": "铁幕核心腹地", "pos": Vector2(0.74, 0.45), "initial_owner": "enemy", "rail": true, "bridge": false, "funds": 150, "capacity": 3, "rts_map": "exp_fortress", "desc": "铁幕集团东岸主防线，扼守通往核心城的铁路正门。"},
	{"id": "east_radar", "name": "苍穹雷达网", "kind": "radar", "region": "铁幕核心腹地", "pos": Vector2(0.79, 0.33), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 110, "capacity": 2, "rts_map": "exp_plain", "desc": "东岸核心防空雷达枢纽，攻占即可彻底揭开总司令部周边迷雾。"},
	{"id": "redstar_depot", "name": "红星装甲库", "kind": "depot", "region": "铁幕核心腹地", "pos": Vector2(0.82, 0.60), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 120, "capacity": 3, "rts_map": "ore_frontier", "desc": "囤积海量装甲预备车的东岸内勤总库。"},
	{"id": "citadel_bridge", "name": "铁幕护城桥", "kind": "bridge", "region": "铁幕核心腹地", "pos": Vector2(0.84, 0.46), "initial_owner": "enemy", "rail": true, "bridge": true, "funds": 75, "capacity": 1, "repair_funds": 280, "rts_map": "river_delta", "desc": "横跨东岸人工护城运河的最后一道重装铁路大桥。"},
	{"id": "guard_airfield", "name": "禁卫航空港", "kind": "airfield", "region": "铁幕核心腹地", "pos": Vector2(0.92, 0.28), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 140, "capacity": 2, "rts_map": "canal_city", "desc": "铁幕司令部贴身护卫机场，随时升空支援核心城防。"},
	{"id": "blood_citadel", "name": "血铁内城", "kind": "fortress", "region": "铁幕核心腹地", "pos": Vector2(0.92, 0.63), "initial_owner": "enemy", "rail": false, "bridge": false, "funds": 150, "capacity": 2, "rts_map": "exp_fortress", "desc": "司令部南侧内城要塞，由铁幕精锐重装旅死守。"},
	{"id": "east_hq", "name": "铁幕战区司令部", "kind": "hq", "region": "铁幕核心腹地", "pos": Vector2(0.95, 0.46), "initial_owner": "enemy", "rail": true, "bridge": false, "funds": 300, "capacity": 6, "rts_map": "exp_fortress", "desc": "铁幕集团全境总指挥中枢。夺下并在补给连通状态下守住 1 回合即可赢得战区全面胜利！"}
]

const CORE_EDGES := [
	{"a": "west_hq", "b": "west_mine", "rail": false},
	{"a": "west_hq", "b": "north_depot", "rail": true},
	{"a": "west_hq", "b": "south_ford", "rail": false},
	{"a": "west_mine", "b": "north_depot", "rail": false},
	{"a": "west_mine", "b": "fir_outpost", "rail": false},
	{"a": "north_depot", "b": "iron_bridge", "rail": true},
	{"a": "iron_bridge", "b": "rail_hub", "rail": true},
	{"a": "iron_bridge", "b": "north_airfield", "rail": false},
	{"a": "south_ford", "b": "south_mine", "rail": false},
	{"a": "south_ford", "b": "canyon_mine", "rail": false},
	{"a": "fir_outpost", "b": "frost_mine", "rail": false},
	{"a": "fir_outpost", "b": "north_airfield", "rail": false},
	{"a": "north_airfield", "b": "rail_hub", "rail": false},
	{"a": "north_airfield", "b": "wolf_radar", "rail": false},
	{"a": "north_airfield", "b": "mid_radar", "rail": false},
	{"a": "rail_hub", "b": "mid_radar", "rail": false},
	{"a": "rail_hub", "b": "river_islet", "rail": true},
	{"a": "rail_hub", "b": "stone_pass", "rail": false},
	{"a": "south_mine", "b": "stone_pass", "rail": false},
	{"a": "south_mine", "b": "south_depot", "rail": false},
	{"a": "south_mine", "b": "canyon_mine", "rail": false},
	{"a": "south_mine", "b": "obsidian_quarry", "rail": false},
	{"a": "stone_pass", "b": "south_depot", "rail": false},
	{"a": "stone_pass", "b": "river_islet", "rail": false},
	{"a": "south_depot", "b": "swamp_bridge", "rail": false},
	{"a": "south_depot", "b": "obsidian_quarry", "rail": false},
	{"a": "river_islet", "b": "mid_bastion", "rail": true},
	{"a": "mid_radar", "b": "north_bridge", "rail": false},
	{"a": "mid_radar", "b": "bear_factory", "rail": false},
	{"a": "frost_mine", "b": "wolf_radar", "rail": false},
	{"a": "wolf_radar", "b": "north_bridge", "rail": true},
	{"a": "north_bridge", "b": "frost_hub", "rail": true},
	{"a": "north_bridge", "b": "bear_factory", "rail": false},
	{"a": "frost_hub", "b": "bear_factory", "rail": false},
	{"a": "frost_hub", "b": "ice_airfield", "rail": false},
	{"a": "frost_hub", "b": "aurora_depot", "rail": true},
	{"a": "bear_factory", "b": "glacier_pass", "rail": false},
	{"a": "bear_factory", "b": "mid_bastion", "rail": false},
	{"a": "ice_airfield", "b": "aurora_depot", "rail": false},
	{"a": "ice_airfield", "b": "tundra_fort", "rail": false},
	{"a": "aurora_depot", "b": "glacier_pass", "rail": false},
	{"a": "aurora_depot", "b": "tundra_fort", "rail": true},
	{"a": "aurora_depot", "b": "east_radar", "rail": false},
	{"a": "glacier_pass", "b": "east_bastion", "rail": false},
	{"a": "glacier_pass", "b": "east_radar", "rail": false},
	{"a": "tundra_fort", "b": "east_radar", "rail": false},
	{"a": "tundra_fort", "b": "guard_airfield", "rail": true},
	{"a": "canyon_mine", "b": "obsidian_quarry", "rail": false},
	{"a": "obsidian_quarry", "b": "south_tunnel", "rail": false},
	{"a": "obsidian_quarry", "b": "swamp_bridge", "rail": false},
	{"a": "swamp_bridge", "b": "scorch_depot", "rail": false},
	{"a": "swamp_bridge", "b": "south_tunnel", "rail": false},
	{"a": "south_tunnel", "b": "wind_plateau", "rail": false},
	{"a": "scorch_depot", "b": "mid_bastion", "rail": false},
	{"a": "scorch_depot", "b": "twin_mines", "rail": false},
	{"a": "scorch_depot", "b": "steel_town", "rail": false},
	{"a": "scorch_depot", "b": "wind_plateau", "rail": false},
	{"a": "wind_plateau", "b": "redsand_airfield", "rail": false},
	{"a": "wind_plateau", "b": "steel_town", "rail": false},
	{"a": "redsand_airfield", "b": "steel_town", "rail": false},
	{"a": "redsand_airfield", "b": "south_bastion", "rail": false},
	{"a": "steel_town", "b": "twin_mines", "rail": false},
	{"a": "steel_town", "b": "redstar_depot", "rail": false},
	{"a": "steel_town", "b": "south_bastion", "rail": true},
	{"a": "south_bastion", "b": "redstar_depot", "rail": false},
	{"a": "south_bastion", "b": "blood_citadel", "rail": true},
	{"a": "mid_bastion", "b": "twin_mines", "rail": false},
	{"a": "mid_bastion", "b": "east_bastion", "rail": true},
	{"a": "twin_mines", "b": "east_bastion", "rail": false},
	{"a": "twin_mines", "b": "redstar_depot", "rail": false},
	{"a": "east_bastion", "b": "east_radar", "rail": false},
	{"a": "east_bastion", "b": "redstar_depot", "rail": false},
	{"a": "east_bastion", "b": "citadel_bridge", "rail": true},
	{"a": "east_radar", "b": "guard_airfield", "rail": false},
	{"a": "east_radar", "b": "citadel_bridge", "rail": false},
	{"a": "redstar_depot", "b": "citadel_bridge", "rail": false},
	{"a": "redstar_depot", "b": "blood_citadel", "rail": false},
	{"a": "citadel_bridge", "b": "east_hq", "rail": true},
	{"a": "guard_airfield", "b": "east_hq", "rail": false},
	{"a": "blood_citadel", "b": "east_hq", "rail": false}
]

const TERRAIN_LANDMASS := [
	Vector2(0.015, 0.025), Vector2(0.985, 0.025), Vector2(0.985, 0.975), Vector2(0.015, 0.975)
]

## 6 条纵横 9 倍大陆的立体大河
const TERRAIN_RIVERS := [
	{"width": 1.35, "points": [Vector2(0.14, 0.02), Vector2(0.13, 0.25), Vector2(0.15, 0.50), Vector2(0.12, 0.78), Vector2(0.10, 0.98)]},
	{"width": 1.55, "points": [Vector2(0.34, 0.02), Vector2(0.33, 0.24), Vector2(0.32, 0.43), Vector2(0.28, 0.62), Vector2(0.24, 0.82), Vector2(0.22, 0.98)]},
	{"width": 1.85, "points": [Vector2(0.52, 0.02), Vector2(0.50, 0.26), Vector2(0.47, 0.48), Vector2(0.49, 0.68), Vector2(0.46, 0.98)]},
	{"width": 1.40, "points": [Vector2(0.76, 0.02), Vector2(0.75, 0.28), Vector2(0.74, 0.50), Vector2(0.76, 0.72), Vector2(0.78, 0.98)]},
	{"width": 1.15, "points": [Vector2(0.89, 0.03), Vector2(0.90, 0.32), Vector2(0.88, 0.62), Vector2(0.91, 0.97)]},
	{"width": 1.05, "points": [Vector2(0.02, 0.19), Vector2(0.28, 0.17), Vector2(0.52, 0.20), Vector2(0.75, 0.16), Vector2(0.98, 0.18)]}
]

## 24 组横跨 9 大战区的雄伟雪顶山脉
const TERRAIN_MOUNTAINS := [
	[Vector2(0.04, 0.06), Vector2(0.10, 0.05), Vector2(0.11, 0.11), Vector2(0.04, 0.11)],
	[Vector2(0.22, 0.05), Vector2(0.29, 0.04), Vector2(0.29, 0.10), Vector2(0.22, 0.10)],
	[Vector2(0.40, 0.04), Vector2(0.47, 0.04), Vector2(0.47, 0.10), Vector2(0.40, 0.10)],
	[Vector2(0.58, 0.04), Vector2(0.66, 0.04), Vector2(0.66, 0.10), Vector2(0.58, 0.10)],
	[Vector2(0.80, 0.05), Vector2(0.86, 0.05), Vector2(0.86, 0.11), Vector2(0.80, 0.11)],
	[Vector2(0.92, 0.06), Vector2(0.97, 0.06), Vector2(0.97, 0.13), Vector2(0.92, 0.13)],
	[Vector2(0.04, 0.26), Vector2(0.09, 0.25), Vector2(0.09, 0.33), Vector2(0.04, 0.33)],
	[Vector2(0.03, 0.68), Vector2(0.09, 0.67), Vector2(0.09, 0.75), Vector2(0.03, 0.75)],
	[Vector2(0.05, 0.87), Vector2(0.13, 0.86), Vector2(0.13, 0.94), Vector2(0.05, 0.94)],
	[Vector2(0.25, 0.26), Vector2(0.31, 0.25), Vector2(0.31, 0.31), Vector2(0.25, 0.31)],
	[Vector2(0.36, 0.47), Vector2(0.42, 0.46), Vector2(0.42, 0.52), Vector2(0.36, 0.52)],
	[Vector2(0.41, 0.32), Vector2(0.46, 0.31), Vector2(0.46, 0.37), Vector2(0.41, 0.37)],
	[Vector2(0.56, 0.38), Vector2(0.63, 0.37), Vector2(0.63, 0.43), Vector2(0.56, 0.43)],
	[Vector2(0.59, 0.59), Vector2(0.66, 0.58), Vector2(0.66, 0.64), Vector2(0.59, 0.64)],
	[Vector2(0.68, 0.49), Vector2(0.73, 0.48), Vector2(0.73, 0.54), Vector2(0.68, 0.54)],
	[Vector2(0.29, 0.85), Vector2(0.37, 0.84), Vector2(0.37, 0.91), Vector2(0.29, 0.91)],
	[Vector2(0.48, 0.86), Vector2(0.56, 0.85), Vector2(0.56, 0.92), Vector2(0.48, 0.92)],
	[Vector2(0.66, 0.85), Vector2(0.73, 0.84), Vector2(0.73, 0.91), Vector2(0.66, 0.91)],
	[Vector2(0.81, 0.86), Vector2(0.88, 0.85), Vector2(0.88, 0.92), Vector2(0.81, 0.92)],
	[Vector2(0.92, 0.26), Vector2(0.97, 0.26), Vector2(0.97, 0.34), Vector2(0.92, 0.34)],
	[Vector2(0.92, 0.54), Vector2(0.97, 0.54), Vector2(0.97, 0.62), Vector2(0.92, 0.62)],
	[Vector2(0.91, 0.77), Vector2(0.97, 0.77), Vector2(0.97, 0.85), Vector2(0.91, 0.85)],
	[Vector2(0.16, 0.14), Vector2(0.21, 0.13), Vector2(0.21, 0.19), Vector2(0.16, 0.19)],
	[Vector2(0.78, 0.15), Vector2(0.84, 0.14), Vector2(0.84, 0.20), Vector2(0.78, 0.20)]
]

const REGION_LABELS := [
	{"text": "极西荒野野区", "pos": Vector2(0.08, 0.50)},
	{"text": "北极冰原野区", "pos": Vector2(0.32, 0.08)},
	{"text": "未来科技遗迹带", "pos": Vector2(0.70, 0.08)},
	{"text": "霜港西岸", "pos": Vector2(0.22, 0.49)},
	{"text": "卡斯蒂尔中游走廊", "pos": Vector2(0.45, 0.48)},
	{"text": "铁幕东岸核心腹地", "pos": Vector2(0.76, 0.47)},
	{"text": "西南峡谷野矿区", "pos": Vector2(0.22, 0.91)},
	{"text": "南荒焦土野区", "pos": Vector2(0.56, 0.91)},
	{"text": "极东暗域边疆", "pos": Vector2(0.92, 0.50)}
]

## 完整遭遇战主线兵种目录（车厂/兵营/船厂具备建造范围，雷达/作战实验室科技全局覆盖！）
const RECRUIT_CATALOG := {
	FACTION_ALLIED: [
		{"id": "E1",      "funds": 110, "upkeep": 8,  "power": 12.0, "heavy": false, "req_tech": "barracks",    "req_hops": 2, "role": "步兵"},
		{"id": "GGI",     "funds": 160, "upkeep": 12, "power": 18.0, "heavy": false, "req_tech": "barracks",    "req_hops": 2, "role": "反甲"},
		{"id": "FV",      "funds": 220, "upkeep": 16, "power": 24.0, "heavy": false, "req_tech": "war_factory", "req_hops": 2, "role": "支援"},
		{"id": "MTNK",    "funds": 280, "upkeep": 24, "power": 32.0, "heavy": false, "req_tech": "war_factory", "req_hops": 2, "role": "主战"},
		{"id": "DEST",    "funds": 280, "upkeep": 22, "power": 34.0, "heavy": false, "req_tech": "shipyard",    "req_hops": 2, "role": "驱逐舰"},
		{"id": "JUMPJET", "funds": 260, "upkeep": 20, "power": 28.0, "heavy": false, "req_tech": "radar",       "req_hops": 0, "role": "空军"},
		{"id": "MGTK",    "funds": 370, "upkeep": 30, "power": 42.0, "heavy": true,  "req_tech": "radar",       "req_hops": 0, "role": "伏击"},
		{"id": "AEGIS",   "funds": 360, "upkeep": 28, "power": 40.0, "heavy": true,  "req_tech": "radar",       "req_hops": 0, "role": "防空舰"},
		{"id": "SREF",    "funds": 420, "upkeep": 36, "power": 46.0, "heavy": true,  "req_tech": "tech_lab",    "req_hops": 0, "role": "重装"},
		{"id": "CLEG",    "funds": 460, "upkeep": 36, "power": 48.0, "heavy": true,  "req_tech": "tech_lab",    "req_hops": 0, "role": "时空"},
		{"id": "CARRIER", "funds": 540, "upkeep": 42, "power": 60.0, "heavy": true,  "req_tech": "tech_lab",    "req_hops": 0, "role": "航母"},
		{"id": "TANY",    "funds": 520, "upkeep": 40, "power": 54.0, "heavy": true,  "req_tech": "tech_lab",    "req_hops": 0, "role": "英雄"}
	],
	FACTION_SOVIET: [
		{"id": "E2",      "funds": 100, "upkeep": 8,  "power": 11.0, "heavy": false, "req_tech": "barracks",    "req_hops": 2, "role": "步兵"},
		{"id": "FLAKT",   "funds": 150, "upkeep": 12, "power": 16.0, "heavy": false, "req_tech": "barracks",    "req_hops": 2, "role": "防空"},
		{"id": "DRON",    "funds": 180, "upkeep": 14, "power": 20.0, "heavy": false, "req_tech": "war_factory", "req_hops": 2, "role": "奇袭"},
		{"id": "HTK",     "funds": 200, "upkeep": 16, "power": 23.0, "heavy": false, "req_tech": "war_factory", "req_hops": 2, "role": "支援"},
		{"id": "HTNK",    "funds": 290, "upkeep": 24, "power": 34.0, "heavy": false, "req_tech": "war_factory", "req_hops": 2, "role": "主战"},
		{"id": "SUB",     "funds": 270, "upkeep": 22, "power": 34.0, "heavy": false, "req_tech": "shipyard",    "req_hops": 2, "role": "潜艇"},
		{"id": "V3",      "funds": 340, "upkeep": 28, "power": 38.0, "heavy": true,  "req_tech": "radar",       "req_hops": 0, "role": "远程"},
		{"id": "SCHP",    "funds": 380, "upkeep": 30, "power": 42.0, "heavy": true,  "req_tech": "radar",       "req_hops": 0, "role": "空地"},
		{"id": "HYD",     "funds": 310, "upkeep": 24, "power": 36.0, "heavy": false, "req_tech": "radar",       "req_hops": 0, "role": "防空舰"},
		{"id": "TTNK",    "funds": 390, "upkeep": 32, "power": 44.0, "heavy": true,  "req_tech": "tech_lab",    "req_hops": 0, "role": "磁能"},
		{"id": "APOC",    "funds": 460, "upkeep": 36, "power": 52.0, "heavy": true,  "req_tech": "tech_lab",    "req_hops": 0, "role": "重装"},
		{"id": "ZEP",     "funds": 560, "upkeep": 44, "power": 58.0, "heavy": true,  "req_tech": "tech_lab",    "req_hops": 0, "role": "空霸"},
		{"id": "DRED",    "funds": 540, "upkeep": 42, "power": 60.0, "heavy": true,  "req_tech": "tech_lab",    "req_hops": 0, "role": "无畏舰"},
		{"id": "BORIS",   "funds": 520, "upkeep": 40, "power": 54.0, "heavy": true,  "req_tech": "tech_lab",    "req_hops": 0, "role": "英雄"}
	]
}

## 后期特殊特色兵种蓝图（通过探索并攻克大世界野区科技遗迹 / 未来金库解锁，在对应生产建造范围内 + 全局科技解锁后可招募！）
const SPECIAL_RECRUIT_CATALOG := [
	{"id": "TNKD",     "funds": 340, "upkeep": 26, "power": 42.0, "heavy": true, "req_tech": "war_factory", "req_hops": 2, "role": "德国特色", "origin": "科技遗迹蓝图"},
	{"id": "SNIPE",    "funds": 240, "upkeep": 18, "power": 30.0, "heavy": false, "req_tech": "barracks",   "req_hops": 2, "role": "英国特色", "origin": "科技遗迹蓝图"},
	{"id": "DESO",     "funds": 280, "upkeep": 22, "power": 36.0, "heavy": false, "req_tech": "radar",      "req_hops": 0, "role": "伊拉克特色", "origin": "科技遗迹蓝图"},
	{"id": "DTRUCK",   "funds": 360, "upkeep": 20, "power": 44.0, "heavy": true, "req_tech": "war_factory", "req_hops": 2, "role": "利比亚特色", "origin": "野区军工蓝图"},
	{"id": "YTNK",     "funds": 350, "upkeep": 28, "power": 40.0, "heavy": true, "req_tech": "war_factory", "req_hops": 2, "role": "尤里特色", "origin": "未来金库蓝图"},
	{"id": "TELE",     "funds": 450, "upkeep": 36, "power": 50.0, "heavy": true, "req_tech": "tech_lab",    "req_hops": 0, "role": "尤里秘藏", "origin": "未来金库蓝图"},
	{"id": "R3MIRAGE", "funds": 520, "upkeep": 40, "power": 58.0, "heavy": true, "req_tech": "tech_lab",    "req_hops": 0, "role": "未来起义", "origin": "未来金库蓝图"},
	{"id": "R3FUTURE", "funds": 620, "upkeep": 48, "power": 68.0, "heavy": true, "req_tech": "tech_lab",    "req_hops": 0, "role": "未来王牌", "origin": "未来金库蓝图"}
]

const NAVAL_UNIT_IDS := ["DEST", "AEGIS", "CARRIER", "DLPH", "SUB", "HYD", "SQD", "DRED", "LCRF", "SAPC"]

const UNIT_POWER := {
	"E1": 12.0, "GGI": 18.0, "FV": 24.0, "MTNK": 32.0, "SREF": 46.0, "MGTK": 42.0, "CLEG": 48.0, "TANY": 54.0,
	"DEST": 34.0, "AEGIS": 40.0, "CARRIER": 60.0, "DLPH": 28.0,
	"E2": 11.0, "FLAKT": 16.0, "HTK": 23.0, "HTNK": 34.0, "APOC": 52.0, "SHK": 22.0, "BORIS": 54.0,
	"SUB": 34.0, "HYD": 36.0, "DRED": 60.0, "SQD": 34.0,
	"JUMPJET": 28.0, "GHOST": 38.0, "DRON": 20.0, "TTNK": 44.0, "V3": 38.0, "SCHP": 42.0, "ZEP": 58.0,
	"INIT": 15.0, "LTNK": 30.0, "TELE": 50.0, "YTNK": 40.0, "BRUTE": 22.0,
	"TNKD": 42.0, "SNIPE": 30.0, "DESO": 36.0, "DTRUCK": 44.0, "R3MIRAGE": 58.0, "R3FUTURE": 68.0
}

const UNIT_UPKEEP := {
	"E1": 5, "E2": 5, "GGI": 8, "FLAKT": 8, "FV": 11, "HTK": 11, "DRON": 10, "JUMPJET": 14,
	"MTNK": 16, "HTNK": 16, "SREF": 24, "APOC": 24, "MGTK": 20, "SHK": 10, "V3": 19, "SCHP": 20,
	"DEST": 16, "AEGIS": 20, "CARRIER": 30, "DLPH": 14,
	"SUB": 16, "HYD": 18, "DRED": 30, "SQD": 18,
	"TTNK": 22, "CLEG": 24, "TANY": 28, "BORIS": 28, "ZEP": 30,
	"TNKD": 18, "SNIPE": 12, "DESO": 15, "DTRUCK": 14, "YTNK": 19, "TELE": 24, "R3MIRAGE": 26, "R3FUTURE": 32
}

## 未来公司（FutureTech · 亮白色军队）三阵营混编高科技兵种池
const FUTURETECH_ELITE_POOL := ["SREF", "MGTK", "APOC", "TELE", "LTNK", "JUMPJET", "FV", "HTK", "TTNK", "INIT"]

static var _built := false
static var _all_nodes_cache: Array = []
static var _all_edges_cache: Array = []
static var _node_cache: Dictionary = {}
static var _adj_cache: Dictionary = {}
static var _edge_lookup: Dictionary = {}

static func _ensure_world_built() -> void:
	if _built:
		return
	_built = true
	_all_nodes_cache = []
	_all_edges_cache = []
	_node_cache = {}
	_adj_cache = {}
	_edge_lookup = {}

	# 1) 放入 40 个精编核心节点，并映射到 9 倍大世界中央战略主轴带（x∈[0.16, 0.84], y∈[0.21, 0.79]）
	for raw: Dictionary in CORE_NODES:
		var row := raw.duplicate(true)
		var p: Vector2 = row.pos
		row.pos = Vector2(0.16 + p.x * 0.68, 0.21 + p.y * 0.58)
		row.wild = false
		row.loot_funds = 0
		_register_node(row)

	for edge: Dictionary in CORE_EDGES:
		_register_edge(str(edge.a), str(edge.b), bool(edge.get("rail", false)))

	# 2) 在 9 倍大世界四周程序化铺设 120 个高密度扩展与野区节点（总计 160 节点，含 48 个专属野区！）
	var rng := RandomNumberGenerator.new()
	rng.seed = 202611309
	var zones := [
		{"prefix": "nw", "region": "北极冰原野区", "x0": 0.04, "x1": 0.44, "y0": 0.04, "y1": 0.18, "cols": 8, "rows": 2, "wild_ratio": 0.62, "names": ["寒鸦野营", "冰裂缝矿", "霜狼废墟", "雪脊哨卡", "冻湖金库", "冰崖营地", "极光野矿", "白风遗迹", "霜齿堡", "寒潭哨", "北荒据点", "冰河渡", "孤松营", "风雪矿坑", "冰川金库", "冻原废墟"]},
		{"prefix": "ne", "region": "未来科技遗迹带", "x0": 0.50, "x1": 0.95, "y0": 0.04, "y1": 0.18, "cols": 9, "rows": 2, "wild_ratio": 0.58, "names": ["白塔试验场", "棱镜遗迹", "未来零号库", "磁能野矿", "极北发射坪", "白翼营地", "量子废墟", "冰冠监听站", "未来二号库", "北境铁哨", "雪原矿谷", "冷核遗迹", "高塔前哨", "霜刃堡", "白雾野营", "北极星站", "银翼金库", "极光前沿"]},
		{"prefix": "west", "region": "极西荒野野区", "x0": 0.03, "x1": 0.14, "y0": 0.22, "y1": 0.78, "cols": 2, "rows": 8, "wild_ratio": 0.75, "names": ["西荒匪营", "霜林野矿", "旧炮台遗迹", "雾谷金库", "荒原哨所", "灰岩野营", "苔原富矿", "废铁兵工厂", "黑松野营", "断桥遗迹", "荒河矿脉", "白狼金库", "西岭隘口", "老矿井", "荒野集散点", "孤峰营地"]},
		{"prefix": "east", "region": "极东暗域边疆", "x0": 0.86, "x1": 0.96, "y0": 0.22, "y1": 0.78, "cols": 2, "rows": 8, "wild_ratio": 0.45, "names": ["东境暗哨", "黑钢矿脉", "铁幕外堡", "暗域金库", "东海航空哨", "重炮阵地", "裂谷遗迹", "猩红兵站", "东岸野营", "幽影雷达", "熔炉矿场", "未来暗库", "铁骨要塞", "断壁哨所", "深渊矿井", "末日炮台"]},
		{"prefix": "sw", "region": "西南峡谷野矿区", "x0": 0.04, "x1": 0.45, "y0": 0.81, "y1": 0.95, "cols": 8, "rows": 2, "wild_ratio": 0.62, "names": ["赤岩野营", "金砂野矿", "古战车遗迹", "峡谷金库", "沙暴哨所", "碎石营地", "红铜富矿", "荒岭废墟", "断崖前哨", "枯河渡口", "赤土野矿", "黑沙营地", "岩洞金库", "烈风高地", "南荒隘口", "旧矿场"]},
		{"prefix": "se", "region": "南荒焦土野区", "x0": 0.50, "x1": 0.95, "y0": 0.81, "y1": 0.95, "cols": 9, "rows": 2, "wild_ratio": 0.55, "names": ["焦土野营", "黑曜野矿", "熔岩遗迹", "南域金库", "灰烬哨卡", "铁渣营地", "硫磺矿脉", "旧核电站", "未来南库", "沙海雷达", "焦岩堡垒", "荒漠机场", "红沙野营", "裂地富矿", "炽风废墟", "黑铁边哨", "白翼南库", "南极星哨"]},
		{"prefix": "mid_n", "region": "北境缓冲带", "x0": 0.22, "x1": 0.78, "y0": 0.185, "y1": 0.215, "cols": 6, "rows": 1, "wild_ratio": 0.50, "names": ["霜桥野营", "松林遗迹", "北坡野矿", "白桦废墟", "冰河野营", "寒谷金库"]},
		{"prefix": "mid_s", "region": "南境缓冲带", "x0": 0.22, "x1": 0.78, "y0": 0.785, "y1": 0.815, "cols": 6, "rows": 1, "wild_ratio": 0.50, "names": ["黑水野营", "赤谷遗迹", "南坡野矿", "枯木废墟", "毒沼野营", "灰岩金库"]},
		{"prefix": "deep_w", "region": "西岸腹地荒野", "x0": 0.145, "x1": 0.175, "y0": 0.28, "y1": 0.72, "cols": 1, "rows": 4, "wild_ratio": 0.75, "names": ["霜港西野营", "西林野矿", "旧信号塔", "南岸野营"]},
		{"prefix": "deep_e", "region": "东岸外环防线", "x0": 0.825, "x1": 0.855, "y0": 0.28, "y1": 0.72, "cols": 1, "rows": 4, "wild_ratio": 0.25, "names": ["北盾哨所", "东环兵站", "铁壁前哨", "南盾堡垒"]}
	]

	var wild_kinds := ["wild_camp", "wild_mine", "wild_ruin", "wild_vault"]
	var normal_kinds := ["pass", "depot", "mine", "radar", "fortress", "airfield"]
	var rts_maps := ["exp_plain", "ore_frontier", "river_delta", "crossings", "canal_city", "exp_fortress"]
	var added_ids: Array[String] = []

	for z: Dictionary in zones:
		var cols := int(z.cols)
		var rows := int(z.rows)
		var names: Array = z.names
		var k_idx := 0
		for r in rows:
			for c in cols:
				var nid := "%s_%d_%d" % [str(z.prefix), r, c]
				var tx := 0.5 if cols == 1 else float(c) / float(cols - 1)
				var ty := 0.5 if rows == 1 else float(r) / float(rows - 1)
				var jx := rng.randf_range(-0.012, 0.012)
				var jy := rng.randf_range(-0.012, 0.012)
				var pos := Vector2(
					clampf(lerpf(float(z.x0), float(z.x1), tx) + jx, 0.025, 0.975),
					clampf(lerpf(float(z.y0), float(z.y1), ty) + jy, 0.035, 0.965)
				)
				var is_wild := rng.randf() < float(z.wild_ratio)
				var kind := ""
				var loot := 0
				if is_wild:
					kind = wild_kinds[(k_idx + r * 3 + c) % wild_kinds.size()]
					match kind:
						"wild_vault": loot = 720
						"wild_ruin": loot = 540
						"wild_mine": loot = 440
						_: loot = 360
				else:
					kind = normal_kinds[(k_idx + c * 2 + r) % normal_kinds.size()]
				var nm := str(names[k_idx % names.size()])
				if k_idx >= names.size():
					nm += str(k_idx + 1)
				k_idx += 1
				var row := {
					"id": nid,
					"name": nm,
					"kind": kind,
					"region": str(z.region),
					"pos": pos,
					"initial_owner": "neutral" if is_wild else "enemy",
					"rail": (not is_wild and kind in ["depot", "fortress"] and c % 3 == 0),
					"bridge": false,
					"funds": int(TERRITORY_TAX_BY_KIND.get(kind, 90)),
					"capacity": 2 if kind in ["depot", "fortress"] else 1,
					"rts_map": rts_maps[(k_idx + r + c) % rts_maps.size()],
					"wild": is_wild,
					"loot_funds": loot,
					"desc": str(NODE_KINDS.get(kind, {}).get("desc", "广袤战区前哨节点。"))
				}
				_register_node(row)
				added_ids.append(nid)

	# 3) 自动将每个扩展节点连向空间最近的 2~3 个节点，形成自然密集且 100% 连通的 9 倍大世界路网
	for nid: String in added_ids:
		var a_pos: Vector2 = _node_cache[nid].pos
		var cands: Array = []
		for other: Dictionary in _all_nodes_cache:
			var oid := str(other.id)
			if oid == nid:
				continue
			var d := a_pos.distance_to(Vector2(other.pos))
			cands.append({"id": oid, "d": d})
		cands.sort_custom(func(x, y): return float(x.d) < float(y.d))
		var target_links := 3 if cands.size() >= 3 and float(cands[2].d) < 0.14 else 2
		for i in mini(target_links, cands.size()):
			var oid := str(cands[i].id)
			if not is_adjacent(nid, oid):
				var is_rail := bool(_node_cache[nid].get("rail", false)) and bool(_node_cache[oid].get("rail", false))
				_register_edge(nid, oid, is_rail)

	# 4) 确保极西荒野野区紧邻霜港西岸（west_hq / west_mine / south_ford），让玩家开局就能去打野！
	for core_anchor: String in ["west_hq", "west_mine", "south_ford", "fir_outpost", "canyon_mine"]:
		var ap: Vector2 = _node_cache[core_anchor].pos
		var best_wild := ""
		var best_d := 99.0
		for row: Dictionary in _all_nodes_cache:
			if bool(row.get("wild", false)):
				var d := ap.distance_to(Vector2(row.pos))
				if d < best_d:
					best_d = d
					best_wild = str(row.id)
		if not best_wild.is_empty() and not is_adjacent(core_anchor, best_wild):
			_register_edge(core_anchor, best_wild, false)

static func _register_node(row: Dictionary) -> void:
	var id := str(row.id)
	_all_nodes_cache.append(row)
	_node_cache[id] = row
	_adj_cache[id] = []

static func _register_edge(a: String, b: String, rail: bool) -> void:
	if a == b or not _node_cache.has(a) or not _node_cache.has(b):
		return
	var k := _edge_key(a, b)
	if _edge_lookup.has(k):
		return
	var edge := {"a": a, "b": b, "rail": rail}
	_all_edges_cache.append(edge)
	_edge_lookup[k] = edge
	(_adj_cache[a] as Array).append(b)
	(_adj_cache[b] as Array).append(a)

static func _edge_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

static func all_nodes() -> Array:
	_ensure_world_built()
	return _all_nodes_cache

static func all_edges() -> Array:
	_ensure_world_built()
	return _all_edges_cache

static func node_map() -> Dictionary:
	_ensure_world_built()
	return _node_cache

static func node(id: String) -> Dictionary:
	_ensure_world_built()
	return _node_cache.get(id, {})

static func node_name(id: String) -> String:
	return str(node(id).get("name", id))

static func is_wild_node(id: String) -> bool:
	return bool(node(id).get("wild", false))

static func wild_loot_funds(id: String) -> int:
	return int(node(id).get("loot_funds", 0))

static func is_mine_node(id: String) -> bool:
	return str(node(id).get("kind", "")) in ["mine", "wild_mine"]

static func mine_refinery_income(id: String) -> int:
	var k := str(node(id).get("kind", ""))
	if k == "wild_mine":
		return MINE_REFINERY_INCOME + WILD_MINE_REFINERY_EXTRA
	if k == "mine":
		return MINE_REFINERY_INCOME
	return 0

static func node_tax(id: String) -> int:
	var k := str(node(id).get("kind", ""))
	return int(TERRITORY_TAX_BY_KIND.get(k, 80))

## 返回敌方据点的固定基地层级："hq"（总司令部大本营） / "forward_base"（副大本营重工要塞） / "camp"（前线军营） / "outpost"（野战无基地）
static func enemy_site_tier(node_id: String) -> String:
	var k := str(node(node_id).get("kind", ""))
	if k == "hq":
		return "hq"
	if k == "fortress":
		return "forward_base"
	if k in ["rail_hub", "depot", "airfield", "radar"]:
		return "camp"
	return "outpost"

static func enemy_site_tier_label(mode: String) -> String:
	match mode:
		"hq": return "敌方总司令部大本营"
		"forward_base": return "敌方副大本营（车厂+军营+后排）"
		"camp": return "敌方前线军营（兵营+防塔+增援）"
		"fortress": return "敌方重装要塞"
		_: return "敌方野战军团"

static func facility(fac_id: String) -> Dictionary:
	return FACILITIES.get(fac_id, {})

static func facility_name(fac_id: String) -> String:
	return str(facility(fac_id).get("name", fac_id))

static func is_global_tech_facility(fac_id: String) -> bool:
	return fac_id in GLOBAL_TECH_FACILITIES or bool(facility(fac_id).get("global_tech", false))

static func is_production_facility(fac_id: String) -> bool:
	return fac_id in PRODUCTION_FACILITIES

static func is_naval_unit(unit_id: String) -> bool:
	return unit_id in NAVAL_UNIT_IDS

static func facility_rts_bid(country: String, fac_id: String) -> String:
	var f := facility(fac_id)
	if f.is_empty():
		return ""
	return str(f.soviet_bid) if country == FACTION_SOVIET else str(f.allied_bid)

static func mcv_unit_id(country: String) -> String:
	return "SMCV" if country == FACTION_SOVIET else "AMCV"

static func harvester_unit_id(country: String) -> String:
	return "HARV" if country == FACTION_SOVIET else "CMIN"

static func hq_building_id(country: String) -> String:
	return "NACNST" if country == FACTION_SOVIET else "GACNST"

static func neighbors(id: String) -> Array[String]:
	_ensure_world_built()
	var result: Array[String] = []
	for nb in _adj_cache.get(id, []):
		result.append(str(nb))
	return result

static func edge_between(a: String, b: String) -> Dictionary:
	_ensure_world_built()
	return _edge_lookup.get(_edge_key(a, b), {})

static func is_adjacent(a: String, b: String) -> bool:
	_ensure_world_built()
	return _edge_lookup.has(_edge_key(a, b))

static func recruit_list(country: String) -> Array:
	return RECRUIT_CATALOG.get(country, RECRUIT_CATALOG[FACTION_ALLIED])

static func special_recruit_list() -> Array:
	return SPECIAL_RECRUIT_CATALOG

static func defense_list(country: String) -> Array:
	return DEFENSE_CATALOG.get(country, DEFENSE_CATALOG[FACTION_ALLIED])

static func defense_spec(country: String, def_bid: String) -> Dictionary:
	for row: Dictionary in defense_list(country):
		if str(row.id) == def_bid:
			return row
	return {}

static func defense_name(country: String, def_bid: String) -> String:
	var sp := defense_spec(country, def_bid)
	if not sp.is_empty():
		return str(sp.get("name", def_bid))
	var bd: Dictionary = GameData.get_building(def_bid)
	return str(bd.get("display_name", def_bid)) if not bd.is_empty() else def_bid

static func recruit_spec(country: String, unit_id: String) -> Dictionary:
	for row: Dictionary in recruit_list(country):
		if str(row.id) == unit_id:
			return row
	for row: Dictionary in SPECIAL_RECRUIT_CATALOG:
		if str(row.id) == unit_id:
			return row
	return {}

## 计算任意两节点间的最短图跳数（用于科技建筑距离范围控制）
static func hop_distance(from_id: String, to_id: String, max_limit: int = 8) -> int:
	if from_id == to_id:
		return 0
	_ensure_world_built()
	if not _node_cache.has(from_id) or not _node_cache.has(to_id):
		return 999
	var visited: Dictionary = {from_id: 0}
	var q: Array[String] = [from_id]
	while not q.is_empty():
		var cur: String = q.pop_front()
		var d: int = int(visited[cur])
		if d >= max_limit:
			continue
		for nb in _adj_cache.get(cur, []):
			var nid := str(nb)
			if nid == to_id:
				return d + 1
			if not visited.has(nid):
				visited[nid] = d + 1
				q.append(nid)
	return 999

static func unit_name(unit_id: String) -> String:
	var data := GameData.get_unit(unit_id)
	if not data.is_empty():
		return str(data.get("name", unit_id))
	return unit_id

static func unit_cost(unit_id: String) -> int:
	for country_key in RECRUIT_CATALOG:
		for row: Dictionary in RECRUIT_CATALOG[country_key]:
			if str(row.id) == unit_id:
				return int(row.funds)
	for row: Dictionary in SPECIAL_RECRUIT_CATALOG:
		if str(row.id) == unit_id:
			return int(row.funds)
	var data := GameData.get_unit(unit_id)
	if not data.is_empty():
		return maxi(100, int(round(float(data.get("cost", 200)) * 0.35)))
	return 180

static func unit_upkeep(unit_id: String) -> int:
	if UNIT_UPKEEP.has(unit_id):
		return int(UNIT_UPKEEP[unit_id])
	return maxi(8, int(round(float(unit_cost(unit_id)) * 0.07)))

static func unit_power(row: Dictionary) -> float:
	var uid := str(row.get("id", ""))
	var base := float(UNIT_POWER.get(uid, 24.0))
	if not UNIT_POWER.has(uid):
		var data := GameData.get_unit(uid)
		if not data.is_empty():
			base = clampf(float(data.get("cost", 500)) / 28.0, 10.0, 58.0)
	var hp := clampf(float(row.get("hp", 1.0)), 0.05, 1.0)
	var rank := clampi(int(row.get("rank", 0)), 0, 2)
	return base * (0.45 + 0.55 * hp) * (1.0 + 0.22 * rank)

static func initial_player_legions(country: String) -> Array:
	var is_soviet := country == FACTION_SOVIET
	var tank := "HTNK" if is_soviet else "MTNK"
	var ifv := "HTK" if is_soviet else "FV"
	var inf := "E2" if is_soviet else "E1"
	var heavy_inf := "FLAKT" if is_soviet else "GGI"
	var rear_fire := "V3" if is_soviet else "MGTK"
	return [
		{
			"id": "legion_1",
			"name": "第一装甲集团军",
			"short": "一装",
			"role": "中路突击主力",
			"node": "iron_bridge",
			"last_safe_node": "north_depot",
			"ap": UNIT_AP_MAX,
			"max_ap": UNIT_AP_MAX,
			"fortified": false,
			"buffs": {},
			"units": [
				_make_unit("p1_1", tank, 1.0, 1, 1.0),
				_make_unit("p1_2", tank, 1.0, 0, 0.0),
				_make_unit("p1_3", tank, 1.0, 0, 0.0),
				_make_unit("p1_4", tank, 0.94, 0, 0.0),
				_make_unit("p1_5", ifv, 1.0, 0, 0.0),
				_make_unit("p1_6", ifv, 1.0, 0, 0.0),
				_make_unit("p1_7", rear_fire, 1.0, 0, 0.0),
				_make_unit("p1_8", heavy_inf, 1.0, 0, 0.0),
				_make_unit("p1_9", heavy_inf, 1.0, 0, 0.0),
				_make_unit("p1_10", inf, 1.0, 0, 0.0),
				_make_unit("p1_11", inf, 1.0, 0, 0.0),
				_make_unit("p1_12", inf, 1.0, 0, 0.0)
			]
		},
		{
			"id": "legion_2",
			"name": "第二合成机动师",
			"short": "二机",
			"role": "野区清剿与协同合击",
			"node": "west_hq",
			"last_safe_node": "west_hq",
			"ap": UNIT_AP_MAX,
			"max_ap": UNIT_AP_MAX,
			"fortified": false,
			"buffs": {},
			"units": [
				_make_unit("p2_1", tank, 1.0, 0, 0.0),
				_make_unit("p2_2", tank, 1.0, 0, 0.0),
				_make_unit("p2_3", ifv, 1.0, 0, 0.0),
				_make_unit("p2_4", ifv, 1.0, 0, 0.0),
				_make_unit("p2_5", rear_fire, 1.0, 0, 0.0),
				_make_unit("p2_6", heavy_inf, 1.0, 0, 0.0),
				_make_unit("p2_7", heavy_inf, 1.0, 0, 0.0),
				_make_unit("p2_8", inf, 1.0, 0, 0.0),
				_make_unit("p2_9", inf, 1.0, 0, 0.0),
				_make_unit("p2_10", inf, 1.0, 0, 0.0)
			]
		}
	]

static func initial_player_mcvs() -> Array:
	return [
		{
			"id": "mcv_1",
			"name": "MCV-01 前线基地车",
			"short": "MCV-1",
			"node": "north_depot",
			"deployed": false,
			"ap": MCV_AP_MAX,
			"max_ap": MCV_AP_MAX,
			"alive": true
		}
	]

## 生成亮白色「未来公司（FutureTech）」随机骚扰特遣队（40 分钟大兵团规模：6~12 编队）
static func make_futuretech_raid_force(raid_uid: int, spawn_node: String, target_node: String, turn: int, rng: RandomNumberGenerator) -> Dictionary:
	var unit_cnt := clampi(6 + int(turn / 4), 6, 12)
	var specs: Array = []
	var tier_pool: Array = ["FV", "HTK", "LTNK", "JUMPJET", "INIT", "MGTK"]
	if turn >= 3:
		tier_pool.append_array(["SREF", "TELE", "TTNK"])
	if turn >= 8:
		tier_pool.append("APOC")
	for i in unit_cnt:
		var uid := str(tier_pool[rng.randi_range(0, tier_pool.size() - 1)])
		var rnk := 1 if (i < 2 and turn >= 5) else 0
		specs.append([uid, 1.0, rnk])
	var bounty := FUTURETECH_BOUNTY_BASE + mini(380, turn * 20)
	var force := _make_force(
		"ft_raid_%d" % raid_uid,
		"未来公司特遣队 #%d" % raid_uid,
		"未来公司骚扰",
		spawn_node,
		target_node,
		specs,
		FACTION_FUTURETECH,
		bounty
	)
	force["mobile_raid"] = true
	return force

## 58 支初始敌对与野区部队（前线军营 8~11 编队 / 副大本营重装要塞 14~18 编队 / 总司令部近卫 24 编队，含前线/中坚/后排混编！）
static func initial_enemy_forces(enemy_country: String) -> Array:
	_ensure_world_built()
	var sov := enemy_country == FACTION_SOVIET
	var tk := "HTNK" if sov else "MTNK"
	var ifv := "HTK" if sov else "FV"
	var inf := "E2" if sov else "E1"
	var hinf := "FLAKT" if sov else "GGI"
	var htk := "APOC" if sov else "SREF"
	var rear := "V3" if sov else "MGTK"
	var air := "SCHP" if sov else "JUMPJET"

	var forces: Array = [
		_make_force("e_hub_guard", "红松枢纽军营旅", "守枢纽", "rail_hub", "rail_hub", [
			[tk, 1.0, 0], [tk, 0.95, 0], [tk, 0.9, 0], [ifv, 1.0, 0], [ifv, 1.0, 0],
			[rear, 1.0, 0], [hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_raider", "鹰巢破袭突击群", "切补给", "north_airfield", "iron_bridge", [
			[tk, 1.0, 0], [tk, 1.0, 0], [ifv, 1.0, 1], [ifv, 1.0, 0], [air, 1.0, 0],
			[hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_fir_patrol", "冷杉监听哨营", "前沿警戒", "fir_outpost", "fir_outpost", [
			[tk, 1.0, 0], [ifv, 1.0, 0], [ifv, 1.0, 0], [hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_south_guard", "赤铜矿谷警备团", "守矿区", "south_mine", "south_mine", [
			[tk, 0.9, 0], [tk, 1.0, 0], [ifv, 1.0, 0], [ifv, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_pass_watch", "石门山地连", "守隘口", "stone_pass", "stone_pass", [
			[tk, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0], [hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_islet_guard", "沙洲铁路桥守备旅", "守要道", "river_islet", "river_islet", [
			[tk, 1.0, 0], [tk, 1.0, 0], [tk, 0.9, 0], [ifv, 1.0, 0], [ifv, 1.0, 0],
			[rear, 1.0, 0], [hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_frost_mine_g", "冰原矿场装甲团", "守矿区", "frost_mine", "frost_mine", [
			[tk, 1.0, 0], [tk, 1.0, 0], [ifv, 1.0, 0], [ifv, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_north_br_g", "北境铁桥工兵旅", "守要道", "north_bridge", "north_bridge", [
			[tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [ifv, 1.0, 0], [ifv, 1.0, 0],
			[rear, 1.0, 0], [hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_bear_fac_g", "白熊重工副基装甲师", "北翼主力", "bear_factory", "bear_factory", [
			[htk, 1.0, 1], [htk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0], [rear, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_ice_air_g", "冰湖航空军营团", "北翼巡逻", "ice_airfield", "ice_airfield", [
			[tk, 1.0, 0], [tk, 1.0, 0], [ifv, 1.0, 1], [ifv, 1.0, 0], [air, 1.0, 0], [air, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_tundra_fort_g", "冻土北堡垒副基师", "核心防线", "tundra_fort", "tundra_fort", [
			[htk, 1.0, 1], [htk, 1.0, 0], [htk, 1.0, 0], [tk, 1.0, 1], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0], [rear, 1.0, 0], [air, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_canyon_g", "裂谷矿脉巡逻团", "守矿区", "canyon_mine", "canyon_mine", [
			[tk, 1.0, 0], [tk, 1.0, 0], [ifv, 1.0, 0], [ifv, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_swamp_br_g", "毒沼渡桥阻击旅", "守要道", "swamp_bridge", "swamp_bridge", [
			[tk, 1.0, 0], [tk, 1.0, 0], [ifv, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_scorch_g", "焦土军营突击团", "南翼破袭", "scorch_depot", "scorch_depot", [
			[tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [ifv, 1.0, 1], [ifv, 1.0, 0],
			[rear, 1.0, 0], [hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_steel_town_g", "炼钢重镇重装军营", "南翼主力", "steel_town", "steel_town", [
			[htk, 1.0, 0], [htk, 1.0, 0], [tk, 1.0, 1], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0], [rear, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_south_bast_g", "南翼铁壁垒副基师", "核心防线", "south_bastion", "south_bastion", [
			[htk, 1.0, 1], [htk, 1.0, 0], [htk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0], [rear, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_mid_bast_g", "断钢前哨副基钢盾师", "中路钢墙", "mid_bastion", "mid_bastion", [
			[htk, 1.0, 0], [htk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0], [rear, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_twin_mine_g", "双子深矿卫戍团", "守矿区", "twin_mines", "twin_mines", [
			[tk, 1.0, 1], [tk, 1.0, 0], [tk, 1.0, 0], [ifv, 1.0, 0], [ifv, 1.0, 0],
			[rear, 1.0, 0], [hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_reserve", "黑铁副大本营装甲军", "调预备队", "east_bastion", "east_bastion", [
			[htk, 1.0, 1], [htk, 1.0, 1], [htk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0], [rear, 1.0, 0], [air, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_citadel_br_g", "护城桥重装禁卫军", "核心防线", "citadel_bridge", "citadel_bridge", [
			[htk, 1.0, 1], [htk, 1.0, 0], [htk, 1.0, 0], [tk, 1.0, 1], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0], [rear, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_blood_cit_g", "血铁内城副基亲卫军", "调预备队", "blood_citadel", "blood_citadel", [
			[htk, 1.0, 1], [htk, 1.0, 1], [htk, 1.0, 0], [tk, 1.0, 1], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [ifv, 1.0, 0], [rear, 1.0, 0], [rear, 1.0, 0], [air, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]),
		_make_force("e_hq_guard", "铁幕总司令部近卫集团军", "守司令部", "east_hq", "east_hq", [
			[htk, 1.0, 2], [htk, 1.0, 2], [htk, 1.0, 1], [htk, 1.0, 1], [htk, 1.0, 0],
			[tk, 1.0, 1], [tk, 1.0, 1], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [ifv, 1.0, 0], [ifv, 1.0, 0],
			[rear, 1.0, 1], [rear, 1.0, 0], [rear, 1.0, 0], [air, 1.0, 1], [air, 1.0, 0],
			[hinf, 1.0, 0], [hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		])
	]

	# 为野区营地/金库部署 18 支亮白色「未来公司」守卫 + 为外围战略点部署 18 支铁幕边疆守军
	var wild_nodes: Array = []
	var outer_enemy_nodes: Array = []
	for row: Dictionary in _all_nodes_cache:
		var nid := str(row.id)
		if bool(row.get("wild", false)):
			wild_nodes.append(row)
		elif str(row.get("initial_owner", "")) == "enemy" and not _is_core_node_id(nid):
			outer_enemy_nodes.append(row)

	var ft_count := 0
	for i in wild_nodes.size():
		if ft_count >= 18:
			break
		if i % 2 != 0 and str(wild_nodes[i].kind) != "wild_vault":
			continue
		var wn: Dictionary = wild_nodes[i]
		var wid := str(wn.id)
		var is_vault := str(wn.kind) == "wild_vault"
		var ft_specs: Array = [
			["SREF", 1.0, 1], ["SREF", 1.0, 0], ["MGTK", 1.0, 0], ["LTNK", 1.0, 0], ["LTNK", 1.0, 0],
			["JUMPJET", 1.0, 0], ["FV", 1.0, 0], ["INIT", 1.0, 0], ["INIT", 1.0, 0]
		] if is_vault else [
			["LTNK", 1.0, 0], ["LTNK", 1.0, 0], ["FV", 1.0, 0], ["JUMPJET", 1.0, 0], ["INIT", 1.0, 0], ["INIT", 1.0, 0], ["INIT", 1.0, 0]
		]
		forces.append(_make_force(
			"ft_wild_%d" % (ft_count + 1),
			"未来公司%s卫队" % ("金库" if is_vault else "野区"),
			"未来公司守卫",
			wid,
			wid,
			ft_specs,
			FACTION_FUTURETECH,
			640 if is_vault else 420
		))
		ft_count += 1

	var oe_count := 0
	for i in outer_enemy_nodes.size():
		if oe_count >= 18:
			break
		if i % 3 != 0:
			continue
		var onode: Dictionary = outer_enemy_nodes[i]
		var oid := str(onode.id)
		var is_fort := str(onode.kind) == "fortress"
		var specs: Array = [
			[htk, 1.0, 0], [htk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0], [tk, 1.0, 0],
			[ifv, 1.0, 0], [rear, 1.0, 0], [hinf, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		] if is_fort else [
			[tk, 0.95, 0], [tk, 1.0, 0], [ifv, 1.0, 0], [ifv, 1.0, 0], [hinf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0], [inf, 1.0, 0]
		]
		forces.append(_make_force("e_outer_%d" % (oe_count + 1), "%s边防军团" % str(onode.name), "边疆守备", oid, oid, specs))
		oe_count += 1

	return forces

static func _is_core_node_id(nid: String) -> bool:
	for row: Dictionary in CORE_NODES:
		if str(row.id) == nid:
			return true
	return false

static func _make_force(fid: String, fname: String, role: String, nid: String, intent: String, specs: Array, faction: String = "enemy", bounty: int = 0) -> Dictionary:
	var units: Array = []
	for i in specs.size():
		var sp: Array = specs[i]
		var rnk := int(sp[2])
		units.append(_make_unit("%s_%d" % [fid, i + 1], str(sp[0]), float(sp[1]), rnk, float(rnk) * 1.1))
	return {
		"id": fid,
		"name": fname,
		"role": role,
		"faction": faction,
		"bounty_funds": bounty,
		"node": nid,
		"intent_node": intent,
		"last_seen_node": nid,
		"last_seen_turn": 0,
		"units": units
	}

static func _make_unit(uid: String, id: String, hp: float, rank: int, xp: float) -> Dictionary:
	return {"uid": uid, "id": id, "hp": hp, "rank": rank, "xp": xp}
