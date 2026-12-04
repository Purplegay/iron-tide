extends RefCounted
## Authored Iron Tide maps; not decoded RA2/YR maps. Coordinates are normalized.
const IDS := ["coast","crossings","strait","river_delta","lake_ring","island_cross","canal_city","twin_bays","ore_frontier","yr_isleland","yr_ice_age","yr_crctbrd","yr_deepfrze","yr_riverram","yr_mojosprt","yr_unrepent","yr_irvineca","yr_monsterm","yr_transylv","yr_highexpr","yr_moonpatr", "yr_hidvally", "yr_dunepatr", "yr_dryheat", "yr_groundze", "yr_fourcorners", "yr_tourofegypt", "yr_bayopigs", "yr_pacific", "yr_seaofiso", "yr_tsunami", "yr_potomac", "yr_amazon", "yr_lostlake", "yr_shrapnel", "yr_arena", "yr_oceansid", "yr_hills", "yr_valley", "yr_dustbowl", "yr_newhghts", "yr_hailmary", "yr_grinder", "yr_sinkswim", "yr_xmp29u2", "yr_xmp21s2", "yr_bldfeud", "yr_xdeadman", "yr_xmp14t2", "yr_xxmas", "yr_hillbtwn", "yr_xmp02t2", "yr_fight", "yr_xmp08t2", "yr_pcofdune", "yr_xbarrel", "yr_xmp31s2", "yr_xmp11t2", "yr_saharami", "yr_xeb3", "yr_2peaks", "yr_xmp06t2", "yr_xbreak", "yr_xmp09t3", "yr_xmp18s3", "yr_xkiller", "yr_xyuriplot", "yr_xmp03t4", "yr_xdisaster", "yr_xcarville", "yr_xeb1", "yr_xeb4", "yr_xmp34u4", "yr_xmp10s4", "yr_doubletrouble", "yr_downtown", "yr_facedown", "yr_frstbite", "yr_xmp19t4", "yr_xmp23t4", "yr_xmp05t4", "yr_xinvasion", "yr_isleofoades", "yr_xmp12s4", "yr_manhatta", "yr_xmp13s4", "yr_xeb5", "yr_xnorest", "yr_nowimps", "yr_offensedefense", "yr_ottersrevenge", "yr_xmp33u4", "yr_xrockets", "yr_xround", "yr_rushhr", "yr_xeb2", "yr_xmp15s4", "yr_xmp16s4", "yr_xmp01t4", "yr_xtanyas", "yr_xtower", "yr_arena33forever", "yr_xmp26s6", "yr_bridgegap", "yr_xmp25t6", "yr_eastvsbest", "yr_xkaliforn", "yr_xmp17t6", "yr_monumentvalley", "yr_sedonapass", "yr_xmp30s6", "yr_xgoldst", "yr_xmp20t6", "yr_xdeath", "yr_xmp32s8", "yr_xmp27t8", "yr_xpowdrkeg", "yr_xroulette", "yr_trailerpark", "yr_topothehill", "yr_austintx", "yr_deathvalleygirl", "yr_turfwar", "yr_mountmoras", "yr_xbermuda", "yr_triplecrossed", "yr_xmp22s8", "yr_nearoref", "yr_xterritor", "yr_xtn02s4", "yr_xtn01t2", "yr_xtn04t2", "ra3_infinity_isle", "ra3_fire_island", "ra3_industrial_strength", "ra3_au_revoir_reservoir", "ra3_grinder_gulch", "ra3_canals_of_carnage", "ra3_snow_plow", "ra3_island_arena", "ra3_hard_lesson", "ra3_soundless_hill", "ra3_pure_oniage", "ra3_kodiak_lake", "ra3_twisted_terrace", "ra3_killington_cove", "ra3_rival_schools", "ra3_spring_fever", "ra3_mirs_landing", "ra3_wrong_steppe", "ra3_repair_bay", "ra3_caldera_of_chaos", "ra3_pyroclasm", "ra3_islandgrad", "ra3_fried_river", "ra3_hostile_hostel", "ra3_reef_madness", "ra3_last_resort", "ra3_battlebase_octopon", "ra3_pool_party", "ra3_ring_of_fire", "ra3_death_aquatic", "ra3_cold_showdown", "ra3_blitzens_back", "ra3_oil_slick", "ra3_florazon_basin", "ra3_battlebase_quartus", "ra3_honor_bound", "ra3_trench_warfare", "ra3_jungle_stalkers", "ra3_isla_nooblar", "ra3_corporate_warfare", "ra3_shoguns_alley", "ra3_bear_zamok", "ra3_assassins_road", "ra3_desolation", "ra3_loch_mess", "ra3_swimming_hazard", "ra3_sub_zero_hour", "ra3_apocalypse_mountain", "ra3_battlebase_hexis", "ra3_holdout_keep"]
const NAMES := ["经典海岸","双桥争夺","隔海登陆","多桥河谷","环湖争夺","群岛登陆","运河城镇","双湾半岛","内陆矿区","尤复 · 陆中群岛","尤复 · 冰河世纪","尤复 · 电路板","尤复 · 深度冻结","尤复 · 狂暴河流","尤复 · 魔力之魂","尤复 · 不屈战区","尤复 · 尔湾战区","尤复 · 巨兽战区","尤复 · 古堡战区","尤复 · 高爆战区","尤复 · 月面战区", "尤复 · 隐秘山谷", "尤复 · 沙丘巡逻", "尤复 · 干热沙地", "尤复 · 零点城区", "尤复 · 四角战区", "尤复 · 埃及之旅", "红警2 · 猪湾", "红警2 · 太平洋高地", "红警2 · 隔绝之海", "红警2 · 海啸", "红警2 · 波托马克河", "红警2 · 亚马孙河谷", "红警2 · 失落之湖", "红警2 · 弹片山", "红警2 · 竞技场", "红警2 · 海滨", "红警2 · 丘陵", "红警2 · 宝石谷", "红警2 · 沙尘盆地", "红警2 · 新高地", "红警2 · 孤注一掷", "红警2 · 绞肉机", "尤复 · 沉浮决战 (Sink or Swim)", "尤复 · 阿拉莫要塞 (The Alamo)", "尤复 · 阿拉斯加漏油 (Alaskan Oil Spill)", "尤复 · 血海深仇 (Blood Feud)", "尤复 · 死人岭 (Deadman's Ridge)", "尤复 · 黄金国 (El Dorado)", "尤复 · 欢乐雪道 (Happy Trails)", "尤复 · 山丘之间 (A Hill Between)", "尤复 · 战争之岛 (Isle of War)", "尤复 · 战火重燃 (Let There Be Fight)", "尤复 · 小大湖 (Little Big Lake)", "尤复 · 沙丘一隅 (Little Piece of Dune)", "尤复 · 火药桶阵 (Loaded Barrel)", "尤复 · 求救信号 (May Day)", "尤复 · 咽喉要道 (Pinch Point)", "尤复 · 撒哈拉海市蜃楼 (Sahara Mirage)", "尤复 · 主权领土 (Sovereign Land)", "尤复 · 双峰对峙 (Twin Peaks)", "尤复 · 城市突袭 (Urban Rush)", "尤复 · 绝地突围 (Breakaway)", "尤复 · 峡谷炮灰 (Canyon Fodder)", "尤复 · 冷战前沿 (Cold War)", "尤复 · 杀手本能 (Killer Instinct)", "尤复 · 尤里的阴谋 (Yuri's Plot)", "尤复 · 美国小镇 (Anytown, Amerika)", "尤复 · 灾难边缘 (Brink of Disaster)", "尤复 · 卡维尔车队 (Carville's Convoy)", "尤复 · 围城之战 (City Under Siege)", "尤复 · 乡村摇摆 (Country Swing)", "尤复 · 华盛顿起义 (DC Uprising)", "尤复 · 深水炸弹 (Depth Charge)", "尤复 · 双重麻烦 (Double Trouble)", "尤复 · 市中心 (Downtown, Cityville)", "尤复 · 正面对决 (Face Down)", "尤复 · 严寒冻伤 (Frostbite)", "尤复 · 金州高速 (Golden State Fwy)", "尤复 · 铁锤与镰刀 (Hammer and Sickle)", "尤复 · 中心地带 (Heartland)", "尤复 · 确认入侵 (Invasion Confirmed)", "尤复 · 奥德斯岛 (Isle of Oades)", "尤复 · 布利岑湖 (Lake Blitzen)", "尤复 · 曼哈顿大乱斗 (Manhattan Mayhem)", "尤复 · 蒙大拿非军事区 (Montana DMZ)", "尤复 · 奥林匹斯山 (Mount Olympus)", "尤复 · 恶徒无眠 (No Rest for the Wicked)", "尤复 · 勇者无畏 (No Wimps)", "尤复 · 攻防对决 (Offense Defense)", "尤复 · 水獭复仇 (Otters Revenge)", "尤复 · 重游巴黎 (Paris Revisited)", "尤复 · 火箭红光 (Rockets Red Glare)", "尤复 · 回旋踢 (Roundhouse Kick)", "尤复 · 交通高峰 (Rush Hour)", "尤复 · 天坑战区 (Sinkhole)", "尤复 · 雪谷 (Snow Valley)", "尤复 · 雪球之机 (Snowball's Chance)", "尤复 · 南太平洋 (South Pacific)", "尤复 · 谭雅训练场 (Tanya's Training Grounds)", "尤复 · 力量之塔 (Tower of Power)", "尤复 · 33号竞技场 (Arena 33 Forever)", "尤复 · 白令海峡 (Bering Strait)", "尤复 · 跨越鸿沟 (Bridging the Gap)", "尤复 · 六级戒备 (DEFCON 6)", "尤复 · 东西争锋 (East vs Best)", "尤复 · 加利福尼亚 (Kalifornia)", "尤复 · 马里布悬崖 (Malibu Cliffs)", "尤复 · 纪念碑谷 (Monument Valley)", "尤复 · 塞多纳山口 (Sedona Pass)", "尤复 · 西伯利亚荒原 (Siberian Wastes)", "尤复 · 黄金大道 (Streets of Gold)", "尤复 · 野生动物园 (Wild Animal Park)", "尤复 · 死亡陷阱 (Death Trap)", "尤复 · 冰天雪地 (Heck Freezes Over)", "尤复 · 超越之路 II (A Path Beyond II)", "尤复 · 火药桶 (Powder Keg)", "尤复 · 俄罗斯轮盘 (Russian Roulette)", "尤复 · 拖车公园 (Trailer Park)", "尤复 · 山顶之战 (Top o' the Hill)", "尤复 · 德州奥斯汀 (Austin, TX)", "尤复 · 死亡谷 (Death Valley Girl)", "尤复 · 地盘争夺 (Turfwar)", "尤复 · 拉什莫尔山 (Mount Rush More)", "尤复 · 百慕大三角 (Bermuda Triangle)", "尤复 · 三重交锋 (Triple Crossed)", "尤复 · 北极圈 (Arctic Circle)", "尤复 · 远近矿区 (Near Ore Far)", "尤复 · 领土法则 (Territorial Imperative)", "尤复 · 官方锦标赛 (Official Tournament 4P)", "尤复 · 官方锦标赛 A (Official Tournament A)", "尤复 · 官方锦标赛 B (Official Tournament B)", "红警3 · 无限岛", "红警3 · 火山岛 (Fire Island)", "红警3 · 工业强权 (Industrial Strength)", "红警3 · 雪地水库 (Au Revoir Reservoir)", "红警3 · 研磨峡谷 (Grinder Gulch)", "红警3 · 杀戮运河 (Canals of Carnage)", "红警3 · 雪犁 (Snow Plow)", "红警3 · 孤岛竞技场 (Island Arena)", "红警3 · 惨痛教训 (Hard Lesson)", "红警3 · 寂静岭 (Soundless Hill)", "红警3 · 鬼王之怒 (Pure Oniage)", "红警3 · 科迪亚克湖 (Kodiak Lake)", "红警3 · 曲折梯田 (Twisted Terrace)", "红警3 · 杀戮海湾 (Killington Cove)", "红警3 · 校园争霸 (Rival Schools)", "红警3 · 春意涌动 (Spring Fever)", "红警3 · 米尔登陆点 (Mir's Landing)", "红警3 · 错步草原 (Wrong Steppe)", "红警3 · 维修海湾 (Repair Bay)", "红警3 · 混沌火山口 (Caldera of Chaos)", "红警3 · 火山碎屑流 (Pyroclasm)", "红警3 · 岛屿格勒 (Islandgrad)", "红警3 · 焦河 (Fried River)", "红警3 · 敌意旅馆 (Hostile Hostel)", "红警3 · 狂礁 (Reef Madness)", "红警3 · 最后防线 (Last Resort)", "红警3 · 八爪战斗基地 (Battlebase Octopon)", "红警3 · 泳池派对 (Pool Party)", "红警3 · 火焰之环 (Ring of Fire)", "红警3 · 死亡水域 (Death Aquatic)", "红警3 · 冰封对决 (Cold Showdown)", "红警3 · 闪电归来 (Blitzen's Back)", "红警3 · 浮油海域 (Oil Slick)", "红警3 · 弗洛拉松盆地 (Florazon Basin)", "红警3 · 四方战斗基地 (Battlebase Quartus)", "红警3 · 荣誉之缚 (Honor Bound)", "红警3 · 海沟战壕 (Trench Warfare)", "红警3 · 丛林潜行者 (Jungle Stalkers)", "红警3 · 新手岛 (Isla Nooblar)", "红警3 · 商业战争 (Corporate Warfare)", "红警3 · 将军大道 (Shogun's Alley)", "红警3 · 战熊城堡 (Bear Zamok)", "红警3 · 刺客之路 (Assassin's Road)", "红警3 · 荒芜之地 (Desolation)", "红警3 · 尼斯湖乱战 (Loch Mess)", "红警3 · 泳险重重 (Swimming Hazard)", "红警3 · 零下时刻 (Sub-Zero Hour)", "红警3 · 天启山脉 (Apocalypse Mountain)", "红警3 · 六方战斗基地 (Battlebase Hexis)", "红警3 · 坚守要塞 (Holdout Keep)"]
const PLAYER_COUNTS := {
	"coast": 2, "crossings": 2, "strait": 2, "river_delta": 2, "lake_ring": 2, "island_cross": 2, "canal_city": 2, "twin_bays": 2,
	"ore_frontier": 2, "yr_isleland": 6, "yr_ice_age": 6, "yr_crctbrd": 4, "yr_deepfrze": 4, "yr_riverram": 2, "yr_mojosprt": 4, "yr_unrepent": 6,
	"yr_irvineca": 8, "yr_monsterm": 8, "yr_transylv": 6, "yr_highexpr": 6, "yr_moonpatr": 4, "yr_hidvally": 2, "yr_dunepatr": 2, "yr_dryheat": 4,
	"yr_groundze": 4, "yr_fourcorners": 4, "yr_tourofegypt": 6, "yr_bayopigs": 6, "yr_pacific": 4, "yr_seaofiso": 4, "yr_tsunami": 4, "yr_potomac": 6,
	"yr_amazon": 4, "yr_lostlake": 4, "yr_shrapnel": 4, "yr_arena": 4, "yr_oceansid": 4, "yr_hills": 4, "yr_valley": 4, "yr_dustbowl": 2,
	"yr_newhghts": 2, "yr_hailmary": 2, "yr_grinder": 2, "yr_sinkswim": 4, "yr_xmp29u2": 2, "yr_xmp21s2": 2, "yr_bldfeud": 2, "yr_xdeadman": 2,
	"yr_xmp14t2": 2, "yr_xxmas": 2, "yr_hillbtwn": 2, "yr_xmp02t2": 2, "yr_fight": 2, "yr_xmp08t2": 2, "yr_pcofdune": 2, "yr_xbarrel": 2,
	"yr_xmp31s2": 2, "yr_xmp11t2": 2, "yr_saharami": 2, "yr_xeb3": 2, "yr_2peaks": 2, "yr_xmp06t2": 2, "yr_xbreak": 3, "yr_xmp09t3": 3,
	"yr_xmp18s3": 3, "yr_xkiller": 3, "yr_xyuriplot": 3, "yr_xmp03t4": 4, "yr_xdisaster": 4, "yr_xcarville": 4, "yr_xeb1": 4, "yr_xeb4": 4,
	"yr_xmp34u4": 4, "yr_xmp10s4": 4, "yr_doubletrouble": 4, "yr_downtown": 4, "yr_facedown": 4, "yr_frstbite": 4, "yr_xmp19t4": 4, "yr_xmp23t4": 4,
	"yr_xmp05t4": 4, "yr_xinvasion": 4, "yr_isleofoades": 4, "yr_xmp12s4": 4, "yr_manhatta": 4, "yr_xmp13s4": 4, "yr_xeb5": 4, "yr_xnorest": 4,
	"yr_nowimps": 4, "yr_offensedefense": 4, "yr_ottersrevenge": 4, "yr_xmp33u4": 4, "yr_xrockets": 4, "yr_xround": 4, "yr_rushhr": 4, "yr_xeb2": 4,
	"yr_xmp15s4": 4, "yr_xmp16s4": 4, "yr_xmp01t4": 4, "yr_xtanyas": 4, "yr_xtower": 4, "yr_arena33forever": 6, "yr_xmp26s6": 6, "yr_bridgegap": 6,
	"yr_xmp25t6": 6, "yr_eastvsbest": 6, "yr_xkaliforn": 6, "yr_xmp17t6": 6, "yr_monumentvalley": 6, "yr_sedonapass": 6, "yr_xmp30s6": 6, "yr_xgoldst": 6,
	"yr_xmp20t6": 6, "yr_xdeath": 8, "yr_xmp32s8": 8, "yr_xmp27t8": 8, "yr_xpowdrkeg": 8, "yr_xroulette": 8, "yr_trailerpark": 8, "yr_topothehill": 3,
	"yr_austintx": 4, "yr_deathvalleygirl": 4, "yr_turfwar": 4, "yr_mountmoras": 5, "yr_xbermuda": 6, "yr_triplecrossed": 6, "yr_xmp22s8": 8, "yr_nearoref": 8,
	"yr_xterritor": 8, "yr_xtn02s4": 4, "yr_xtn01t2": 2, "yr_xtn04t2": 2, "ra3_infinity_isle": 2, "ra3_fire_island": 2, "ra3_industrial_strength": 2, "ra3_au_revoir_reservoir": 2,
	"ra3_grinder_gulch": 2, "ra3_canals_of_carnage": 2, "ra3_snow_plow": 2, "ra3_island_arena": 2, "ra3_hard_lesson": 2, "ra3_soundless_hill": 2, "ra3_pure_oniage": 2, "ra3_kodiak_lake": 2,
	"ra3_twisted_terrace": 2, "ra3_killington_cove": 2, "ra3_rival_schools": 2, "ra3_spring_fever": 2, "ra3_mirs_landing": 2, "ra3_wrong_steppe": 2, "ra3_repair_bay": 3, "ra3_caldera_of_chaos": 3,
	"ra3_pyroclasm": 3, "ra3_islandgrad": 3, "ra3_fried_river": 3, "ra3_hostile_hostel": 4, "ra3_reef_madness": 4, "ra3_last_resort": 4, "ra3_battlebase_octopon": 4, "ra3_pool_party": 4,
	"ra3_ring_of_fire": 4, "ra3_death_aquatic": 4, "ra3_cold_showdown": 4, "ra3_blitzens_back": 4, "ra3_oil_slick": 4, "ra3_florazon_basin": 4, "ra3_battlebase_quartus": 4, "ra3_honor_bound": 4,
	"ra3_trench_warfare": 4, "ra3_jungle_stalkers": 4, "ra3_isla_nooblar": 4, "ra3_corporate_warfare": 4, "ra3_shoguns_alley": 4, "ra3_bear_zamok": 4, "ra3_assassins_road": 4, "ra3_desolation": 4,
	"ra3_loch_mess": 5, "ra3_swimming_hazard": 6, "ra3_sub_zero_hour": 6, "ra3_apocalypse_mountain": 6, "ra3_battlebase_hexis": 6, "ra3_holdout_keep": 6,
}
static var _player_count_cache: Dictionary = {}
const MAPS := {
	"exp_plain":preload("res://scripts/expedition/maps.gd").PLAIN,
	"exp_fortress":preload("res://scripts/expedition/maps.gd").FORTRESS,
	"river_delta": {
		"desc":"三座桥连接两岸，支流分割侧翼；桥头民居和中立油井控制推进路线。",
		"water":[[0.44,0,0.12,1],[0.26,0.42,0.18,0.10],[0.56,0.48,0.18,0.10]],
		"bridges":[[0,0.28,true],[0,0.68,true],[0,0.84,false]],
		"houses":[[0.36,0.28],[0.64,0.28],[0.36,0.68],[0.64,0.68],[0.18,0.47],[0.82,0.53]],
		"oil":[[0.28,0.88],[0.72,0.10],[0.35,0.36],[0.65,0.63],[0.18,0.52]],
		"ore":[[0.11,0.70],[0.30,0.70],[0.18,0.34],[0.82,0.66]],
		"enemy_ore":[[0.89,0.28],[0.70,0.08]],"gems":[[0.34,0.18],[0.66,0.82]]},
	"lake_ring": {
		"desc":"中央大湖与南北水道，陆军可沿外环绕行或争夺跨湖桥；湖岸油井吸引海陆交火。",
		"water":[[0.35,0.34,0.30,0.32],[0.44,0.12,0.12,0.22],[0.44,0.66,0.12,0.22]],
		"bridges":[[0,0.42,true],[0,0.58,false]],
		"houses":[[0.26,0.42],[0.74,0.42],[0.26,0.58],[0.74,0.58],[0.50,0.07],[0.50,0.93]],
		"oil":[[0.28,0.88],[0.72,0.10],[0.24,0.50],[0.76,0.50],[0.60,0.84]],
		"ore":[[0.11,0.70],[0.30,0.70],[0.23,0.29],[0.77,0.71]],
		"enemy_ore":[[0.89,0.28],[0.70,0.08]],"gems":[[0.32,0.12],[0.68,0.88]]},
	"island_cross": {
		"desc":"十字海峡分成四块陆地；双方隔海开局，侧翼岛屿有油井和宝石，需空军或运输登陆。",
		"water":[[0.36,0,0.28,1],[0,0.40,0.36,0.20],[0.64,0.40,0.36,0.20]],
		"bridges":[],
		"houses":[[0.18,0.27],[0.27,0.27],[0.73,0.73],[0.82,0.73]],
		"oil":[[0.28,0.88],[0.72,0.10],[0.20,0.20],[0.80,0.80]],
		"ore":[[0.11,0.70],[0.28,0.66],[0.18,0.12],[0.82,0.88]],
		"enemy_ore":[[0.89,0.28],[0.70,0.08]],"gems":[[0.18,0.32],[0.82,0.68]]},
	"canal_city": {
		"desc":"双运河与四座桥分割城镇；可驻军建筑掩护桥头，中间岛带油井，海军可穿行桥下。",
		"water":[[0.34,0,0.10,1],[0.60,0,0.10,1],[0.44,0.46,0.16,0.08]],
		"bridges":[[0,0.34,true],[1,0.34,true],[0,0.66,true],[1,0.66,false]],
		"houses":[[0.25,0.34],[0.51,0.34],[0.78,0.40],[0.24,0.60],[0.51,0.66],[0.78,0.66],[0.51,0.22],[0.51,0.78]],
		"oil":[[0.25,0.90],[0.75,0.08],[0.51,0.40],[0.51,0.60],[0.84,0.54]],
		"ore":[[0.11,0.70],[0.25,0.65],[0.17,0.28],[0.84,0.74]],
		"enemy_ore":[[0.89,0.28],[0.75,0.07]],"gems":[[0.51,0.13],[0.51,0.87]]},
	"twin_bays": {
		"desc":"南北海湾夹出中央陆桥，右侧外海互通；中央城镇可驻军，陆军正面突破、舰队沿岸迂回。",
		"water":[[0.37,0,0.26,0.40],[0.37,0.60,0.26,0.40],[0.90,0,0.10,1],[0.63,0,0.27,0.08],[0.63,0.92,0.27,0.08]],
		"bridges":[],
		"houses":[[0.40,0.46],[0.50,0.46],[0.60,0.46],[0.40,0.55],[0.50,0.55],[0.60,0.55]],
		"oil":[[0.28,0.88],[0.71,0.15],[0.32,0.48],[0.68,0.52],[0.80,0.80]],
		"ore":[[0.11,0.70],[0.28,0.66],[0.18,0.28],[0.78,0.72]],
		"enemy_ore":[[0.82,0.34],[0.70,0.10]],"gems":[[0.47,0.50],[0.56,0.50]]},
	"ore_frontier": {
		"desc":"内陆多矿区与两座侧翼湖泊；中央宝石矿、民居和五处油井形成多条争夺线，偏重陆战。",
		"water":[[0.12,0.38,0.18,0.15],[0.70,0.47,0.18,0.15]],
		"bridges":[[0,0.45,true],[1,0.55,false]],
		"houses":[[0.38,0.40],[0.50,0.40],[0.62,0.40],[0.38,0.60],[0.50,0.60],[0.62,0.60]],
		"oil":[[0.28,0.88],[0.72,0.10],[0.35,0.50],[0.65,0.50],[0.50,0.72]],
		"ore":[[0.11,0.70],[0.30,0.70],[0.18,0.28],[0.82,0.72],[0.50,0.18],[0.50,0.82]],
		"enemy_ore":[[0.89,0.28],[0.70,0.08]],"gems":[[0.45,0.50],[0.55,0.50]]},
}

static func custom(id:String) -> bool:
	return MAPS.has(id)

static func points(id:String,key:String,size:float) -> Array:
	var result:Array=[]
	for point:Array in MAPS.get(id,{}).get(key,[]):result.append(Vector2(point[0],point[1])*size)
	return result

static func water(id:String,size:float) -> Array:
	var result:Array=[]
	for r:Array in MAPS[id].water:result.append(Rect2(r[0]*size,r[1]*size,r[2]*size,r[3]*size))
	return result

static func bridges(id:String,size:float) -> Array:
	var result:Array=[]
	var lakes:=water(id,size)
	for entry:Array in MAPS[id].bridges:
		var lake:Rect2=lakes[entry[0]]
		result.append({"span":Rect2(lake.position.x-20,entry[1]*size-60,lake.size.x+40,120),"intact":entry[2]})
	return result

static func reserve(world,point:Vector2) -> bool:
	for entry:Dictionary in bridges(world.map_layout(),world.map_size):
		var span:Rect2=entry.span
		if span.grow(100).has_point(point):return true
		for end in [span.position.x-85,span.end.x+85]:
			if point.distance_to(Vector2(end,span.get_center().y+66))<130:return true
	return false

static func start(id:String,size:float,enemy:=false) -> Vector2:
	if MAPS.get(id,{}).has("start"):
		var point:Array=MAPS[id]["enemy_start" if enemy else "start"]
		return Vector2(point[0],point[1])*size
	if id=="ore_frontier":return Vector2(0.78 if enemy else 0.22,0.16 if enemy else 0.80)*size
	var shores:Dictionary={"river_delta":[0.44,0.56],"lake_ring":[0.44,0.56],"island_cross":[0.36,0.64],"canal_city":[0.34,0.70],"twin_bays":[0.37,0.63]}
	return Vector2(float(shores[id][1 if enemy else 0])*size+(300 if enemy else -300),size*(0.16 if enemy else 0.80))

static func player_count(id: String) -> int:
	if PLAYER_COUNTS.has(id):
		return int(PLAYER_COUNTS[id])
	if _player_count_cache.has(id):
		return int(_player_count_cache[id])
	var count := 2
	var path := "res://data/maps/%s.json" % id
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and parsed.get("starts") is Array and not parsed.starts.is_empty():
			count = parsed.starts.size()
	_player_count_cache[id] = count
	return count

static func source_group(id: String) -> String:
	if id.begins_with("ra3_"):
		return "ra3"
	if id.begins_with("yr_"):
		return "yr"
	return "custom"

static func source_label(group: String) -> String:
	match group:
		"custom": return "Iron Tide 自制"
		"yr": return "红警 2 / 尤里的复仇"
		"ra3": return "红警 3"
		_: return "其他"

static func grouped_by_player_count(ids: Array = IDS, names: Array = NAMES) -> Array[Dictionary]:
	var buckets: Dictionary = {}
	var count := mini(ids.size(), names.size())
	for i in count:
		var map_id := str(ids[i])
		var players := player_count(map_id)
		if not buckets.has(players):
			buckets[players] = []
		buckets[players].append({
			"index": i,
			"id": map_id,
			"name": str(names[i]),
			"players": players,
			"source": source_group(map_id),
			"desc": str(MAPS.get(map_id, {}).get("desc", "")),
		})
	var keys := buckets.keys()
	keys.sort()
	var result: Array[Dictionary] = []
	for players in keys:
		result.append({
			"players": int(players),
			"entries": buckets[players],
		})
	return result
