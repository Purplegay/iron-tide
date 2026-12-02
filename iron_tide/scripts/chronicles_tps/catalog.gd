class_name ChroniclesCatalog
extends RefCounted
## 可扩展的「英雄列传」第三人称射击（TPS）与「后花园」注册中心。
## 后续新增英雄列传只需在 HEROES 与 CHAPTERS 注册配置，
## 解锁（10000 钻石）、双货币养成（军需券+核心）、战后结算、后花园随机行为与每小时挂机加成均自动接入。

const DEFAULT_HERO_ID := "E2"
const DEFAULT_CHAPTER_ID := "furnace_ch1_hearth_echo"
const DEFAULT_DIFFICULTY_ID := "standard"
const DEFAULT_GARDEN_SCENE_ID := "garden"
const DEFAULT_UNLOCK_DIAMONDS := 10000
const UPGRADE_MAX_LEVEL := 5
const WEAPON_MOD_MAX_LEVEL := 5
const DEFAULT_WEAPON_ID := "ppsh_veteran"
const DEFAULT_ENEMY_HOUSE_HEX := "#57a8ff"

## 统一对接全局玩家阵营色（HouseColor）：
##   - 己方主角、友军步坦、防空车、空降运输机、防御塔、反应炉、己方营地 3D 设施与后花园全部跟随玩家自选阵营色；
##   - 敌方盟军单位、建筑与 Boss 走 HouseColor.enemy_color_for 自动避让，防止与玩家阵营色撞色。
static func ally_house_color() -> Color:
	return HouseColor.player_color()

static func ally_house_hex() -> String:
	return "#" + ally_house_color().to_html(false)

static func enemy_house_color(default_hex: String = DEFAULT_ENEMY_HOUSE_HEX) -> Color:
	var fallback := default_hex if not default_hex.is_empty() else DEFAULT_ENEMY_HOUSE_HEX
	return HouseColor.enemy_color_for(fallback)

static func enemy_house_hex(default_hex: String = DEFAULT_ENEMY_HOUSE_HEX) -> String:
	return "#" + enemy_house_color(default_hex).to_html(false)

## 5 大 3D 后花园/基地场景注册表（后花园免费扩建，其余 4 个独立 3D 场景可花钻石购买并永久提升全园挂机产出）
const GARDEN_SCENES: Array = [
	{
		"id": "garden",
		"name": "阳光后花园",
		"subtitle": "超大庄园 · 温馨小厨房 · 坦克演武坪",
		"price_diamonds": 0,
		"income_bonus_pct": 0.0,
		"desc": "48m×48m 扩建版立体庄园：含半开放暖光小厨房、睡莲池塘木桥、番茄菜畦、篝火广场及宽敞的重装坦克停放演武坪。",
		"camera_focus": Vector3(0.0, 1.2, -1.5),
		"camera_dist": 30.0,
	},
	{
		"id": "garage",
		"name": "地下装甲车库",
		"subtitle": "重装维修坞 · 液压龙门吊 · 4 联装甲车位",
		"price_diamonds": 3000,
		"income_bonus_pct": 0.12,
		"desc": "重钢加固的 3D 地下重装车库，配备 4 座重型坦克整备车位、龙门吊、备件架与检修射灯。购买后全园每小时产出永久 +12%。",
		"camera_focus": Vector3(0.0, 1.8, 0.0),
		"camera_dist": 25.0,
		"behaviors": [
			{"id": "garage_check", "label": "巡检地下车库重装停机位", "anim": "Walk", "spot": "bay_left", "line": "“这四个重装车位够宽敞，以后天启、犀牛开进来都能并排停！”"},
			{"id": "garage_tools", "label": "在维修工作台整理扳手与零件", "anim": "Idle1", "spot": "workbench", "line": "“顺手给履带轴涂点润滑油，顺便把锅盖边缘也敲平了——算了凹窝得留着。”"},
			{"id": "garage_crane", "label": "仰头检查龙门吊与警示灯", "anim": "Guard", "spot": "crane_center", "line": "“地下车库冬暖夏凉，给战友们修车炖汤两不误。”"},
		],
	},
	{
		"id": "command_room",
		"name": "战略司令室",
		"subtitle": "全息 3D 作战沙盘 · 战况巨屏 · 首长指挥厅",
		"price_diamonds": 4000,
		"income_bonus_pct": 0.15,
		"desc": "红警风格 3D 司令指挥大厅，中央悬浮青蓝全息 3D 作战沙盘，四周环绕四联战况屏幕与首长红木作战桌。购买后全园每小时产出永久 +15%。",
		"camera_focus": Vector3(0.0, 1.8, -0.5),
		"camera_dist": 22.0,
		"behaviors": [
			{"id": "cmd_holo", "label": "端着热茶查看全息作战沙盘", "anim": "Guard", "spot": "holo_table", "line": "“沙盘上标了这么多战区，不管去哪打，热汤车队都跟得上。”"},
			{"id": "cmd_desk", "label": "在司令作战桌旁整理后勤配给单", "anim": "Idle2", "spot": "commander_desk", "line": "“每一笔军需券和战略核心都记清楚了，绝不亏待一线弟兄。”"},
			{"id": "cmd_screen", "label": "站在巨幅战况大屏前核对电台频段", "anim": "Idle1", "spot": "big_screen", "line": "“信号满格！哪个前哨敲三下饭盒我一眼就能看见。”"},
		],
	},
	{
		"id": "shooting_range",
		"name": "实弹靶场",
		"subtitle": "沙袋射击位 · 移动钢靶 · 弹药整备营",
		"price_diamonds": 3500,
		"income_bonus_pct": 0.12,
		"desc": "宽阔的 3D 沙土实弹演训靶场，设多排沙袋卧射位、红白同心圆靶、钢铁标靶与观察哨塔。购买后全园每小时产出永久 +12%。",
		"camera_focus": Vector3(0.0, 1.2, -1.0),
		"camera_dist": 27.0,
		"behaviors": [
			{"id": "range_prone", "label": "在沙袋射击位演练卧倒架枪", "anim": "Prone", "spot": "firing_line", "line": "“趴稳、压枪、呼吸放慢——这回三百米外照样弹无虚发。”"},
			{"id": "range_ammo", "label": "在弹药整备箱旁清点弹鼓", "anim": "Idle1", "spot": "ammo_rack", "line": "“弹鼓全压满，随身热汤也灌满了，随时能拉出去干一仗！”"},
			{"id": "range_targets", "label": "巡视前方标靶检查弹孔分布", "anim": "Walk", "spot": "target_lane", "line": "“十环全打穿了，明天得请工兵换几块更厚的钢板靶。”"},
		],
	},
	{
		"id": "harbor_deck",
		"name": "冰港停机坪",
		"subtitle": "重钢起降甲板 · 港口龙门吊 · 海面灯塔",
		"price_diamonds": 5000,
		"income_bonus_pct": 0.18,
		"desc": "临海而建的 3D 重钢军港与大型直升机/战机停机坪，含黄色 H 起降标线、红色港口吊机、集装箱与海面灯塔。购买后全园每小时产出永久 +18%。",
		"camera_focus": Vector3(0.0, 1.5, 0.0),
		"camera_dist": 28.0,
		"behaviors": [
			{"id": "harbor_pad", "label": "站在巨型 H 停机坪吹海风远眺", "anim": "Cheer", "spot": "helipad_center", "line": "“这停机坪够大！以后游隼战机、基洛夫来串门都有地儿停！”"},
			{"id": "harbor_pier", "label": "在灯塔码头边听海浪看货轮", "anim": "Guard", "spot": "pier_edge", "line": "“海风挺凉，好在兜里的炉匣暖烘烘的，一点都不冷。”"},
			{"id": "harbor_cargo", "label": "在红色集装箱旁清点海运补给", "anim": "Idle2", "spot": "cargo_area", "line": "“又卸下来两大箱军需券和战略核心，今晚给全港加餐！”"},
		],
	},
]

## 三档作战难度（机制、续航、补给与 Boss 攻势全面分级；每个难度仅首次通关发放独立首通奖励；通关更高难度自动解锁并领齐未领低难度首通）
const DIFFICULTIES: Array = [
	{
		"id": "standard",
		"name": "标准",
		"desc": "轻松畅玩 · 敌军生命 ×0.78、火力 ×0.58，含脱战自回与充裕医疗箱（不喝药亦可顺畅推进）· 首通发奖（×1.0）",
		"enemy_hp_mult": 0.78,
		"enemy_dmg_mult": 0.58,
		"out_of_combat_regen": 4.0,
		"medkit_cap": 3,
		"medkit_cooldown": 10.0,
		"medkit_drop_mult": 1.35,
		"boss_skill_rate": 0.78,
		"boss_charge_duration": 2.35,
		"boss_hazard_warning": 1.80,
		"boss_danmaku_density": 0.75,
		"boss_salvo_count": 1,
		"boss_prism_towers": 1,
		"boss_reinforce_scale": 0.5,
		"ai_build_rate": 0.80,
		"disable_defense_towers": false,
		"summon_cap_mult": 1.0,
		"reward_mult": 1.0,
	},
	{
		"id": "veteran",
		"name": "精锐",
		"desc": "战术标准 · 敌军生命 ×1.15、火力 ×0.92，取消脱战自回、医疗箱限量（需靠兵种克制与 [H] 喝热汤）· 首通发奖（×1.45）",
		"enemy_hp_mult": 1.15,
		"enemy_dmg_mult": 0.92,
		"out_of_combat_regen": 0.0,
		"medkit_cap": 2,
		"medkit_cooldown": 18.0,
		"medkit_drop_mult": 1.0,
		"boss_skill_rate": 1.0,
		"boss_charge_duration": 1.85,
		"boss_hazard_warning": 1.48,
		"boss_danmaku_density": 1.0,
		"boss_salvo_count": 2,
		"boss_prism_towers": 2,
		"boss_reinforce_scale": 1.0,
		"ai_build_rate": 1.0,
		"disable_defense_towers": false,
		"summon_cap_mult": 1.0,
		"reward_mult": 1.45,
	},
	{
		"id": "brutal",
		"name": "绝境",
		"desc": "高危绝境 · 敌军生命 ×1.55、火力 ×1.28，禁建防御塔、召唤单位上限 -70%，Boss 蓄力加速/三连炮击/强袭亲卫、AI 建造提速 +25%、补给极稀缺 · 首通发奖（×2.0）",
		"enemy_hp_mult": 1.55,
		"enemy_dmg_mult": 1.28,
		"out_of_combat_regen": 0.0,
		"medkit_cap": 1,
		"medkit_cooldown": 26.0,
		"medkit_drop_mult": 0.65,
		"boss_skill_rate": 1.30,
		"boss_charge_duration": 1.40,
		"boss_hazard_warning": 1.18,
		"boss_danmaku_density": 1.25,
		"boss_salvo_count": 3,
		"boss_prism_towers": 2,
		"boss_reinforce_scale": 1.35,
		"ai_build_rate": 1.25,
		"disable_defense_towers": true,
		"summon_cap_mult": 0.30,
		"reward_mult": 2.0,
	},
]

## 英雄列传永久养成轨（消耗军需券 + 战略核心；仅作用于该英雄本人，在列传 TPS 与常规战场中完全一致生效）
const UPGRADE_TRACKS: Array = [
	{
		"id": "firepower",
		"name": "枪械整备",
		"desc": "【仅自身 · 全模式统一】每级攻击 +6%（列传额外弹鼓 +4 发），并提升后花园每小时产出。",
		"costs": [
			{"credits": 400, "cores": 12},
			{"credits": 750, "cores": 22},
			{"credits": 1200, "cores": 36},
			{"credits": 1800, "cores": 54},
			{"credits": 2600, "cores": 78},
		],
	},
	{
		"id": "vitality",
		"name": "炊事体魄",
		"desc": "【仅自身 · 全模式统一】每级最大生命 +8%（列传额外热汤回血 +5%），并提升后花园每小时产出。",
		"costs": [
			{"credits": 380, "cores": 10},
			{"credits": 700, "cores": 20},
			{"credits": 1150, "cores": 34},
			{"credits": 1700, "cores": 50},
			{"credits": 2450, "cores": 72},
		],
	},
	{
		"id": "bastion",
		"name": "金鳞锻造",
		"desc": "【仅自身 · 全模式统一】每级金鳞护盾与破盾冲击波威力 +10%（列传额外护盾冷却 -1.2 秒）。",
		"costs": [
			{"credits": 450, "cores": 14},
			{"credits": 820, "cores": 25},
			{"credits": 1300, "cores": 40},
			{"credits": 1950, "cores": 60},
			{"credits": 2800, "cores": 85},
		],
	},
	{
		"id": "logistics",
		"name": "后勤熟手",
		"desc": "【仅自身 · 全模式统一】每级龙卫截空持续 +1.5 秒（列传额外换弹提速 +8%），并大幅提升后花园产出。",
		"costs": [
			{"credits": 420, "cores": 14},
			{"credits": 780, "cores": 24},
			{"credits": 1250, "cores": 38},
			{"credits": 1900, "cores": 58},
			{"credits": 2700, "cores": 82},
		],
	},
]

## 英雄列传专属「武器养成体系」（均消耗 军需券 + 战略核心，支持锻造多把特色主武器并强化 4 大部件模块）
const WEAPON_MOD_TRACKS: Array = [
	{
		"id": "barrel",
		"name": "重型膛线枪管",
		"desc": "【FPS 武器部件】每级主武器基础伤害 +7%、有效射程 +6m（满级 +35% 伤害 / +30m 射程）。",
		"costs": [
			{"credits": 360, "cores": 10},
			{"credits": 680, "cores": 20},
			{"credits": 1100, "cores": 32},
			{"credits": 1680, "cores": 48},
			{"credits": 2400, "cores": 70},
		],
	},
	{
		"id": "receiver",
		"name": "精密机匣击发",
		"desc": "【FPS 武器部件】每级射速 +5%、站姿与精瞄散布 -8%（满级 +25% 射速 / -40% 散布）。",
		"costs": [
			{"credits": 340, "cores": 10},
			{"credits": 640, "cores": 18},
			{"credits": 1040, "cores": 30},
			{"credits": 1580, "cores": 45},
			{"credits": 2250, "cores": 65},
		],
	},
	{
		"id": "drum",
		"name": "扩容供弹弹鼓",
		"desc": "【FPS 武器部件】每级弹匣容量 +12%（保底 +4 发）且备弹同步扩容、换弹提速 +6%（满级 +60% 弹容 / +30% 换弹）。",
		"costs": [
			{"credits": 320, "cores": 9},
			{"credits": 600, "cores": 17},
			{"credits": 980, "cores": 28},
			{"credits": 1500, "cores": 42},
			{"credits": 2150, "cores": 62},
		],
	},
	{
		"id": "ammo",
		"name": "红星穿甲弹芯",
		"desc": "【FPS 武器部件】每级爆头倍率 +0.10（基础 1.45× → 1.95×）、对载具与敌建筑增伤 +8%（Lv.3+ 激活炽金穿甲弹曳光）。",
		"costs": [
			{"credits": 420, "cores": 12},
			{"credits": 780, "cores": 22},
			{"credits": 1250, "cores": 36},
			{"credits": 1880, "cores": 54},
			{"credits": 2650, "cores": 76},
		],
	},
]

const HERO_WEAPONS: Dictionary = {
	"E2": [
		{
			"id": "ppsh_veteran",
			"name": "老兵冲锋步枪",
			"role": "均衡突击 · 制式标配",
			"desc": "炉火随身携带的经典 71 式圆弹鼓冲锋步枪：机动灵活、换弹干脆，卧倒进入「金鳞战垒」后火力骤增 ×1.85。",
			"default_unlocked": true,
			"unlock_cost": {"credits": 0, "cores": 0},
			"mag_size": 36,
			"reserve_max": 288,
			"fire_interval": 0.105,
			"reload_time": 1.45,
			"damage": 24.0,
			"prone_damage_mult": 1.85,
			"prone_rof_mult": 1.18,
			"spread_stand": 0.022,
			"spread_ads": 0.008,
			"spread_prone": 0.004,
			"range": 95.0,
			"armor_bonus": 0.0,
			"headshot_mult": 1.45,
			"burn_dps": 0.0,
			"burn_duration": 0.0,
			"tracer_hot": false,
			"sfx": "ConscriptAttack",
		},
		{
			"id": "hearth_lmg",
			"name": "炉心重机枪",
			"role": "重火压制 · 64 发超大弹链",
			"desc": "战地兵工厂按炉火习惯加装散热护套的红军班用重机枪：64 发大弹链与极快射速，卧倒架枪散布极低，持续倾泻火网压制群敌。",
			"default_unlocked": false,
			"unlock_cost": {"credits": 1200, "cores": 35},
			"mag_size": 64,
			"reserve_max": 384,
			"fire_interval": 0.092,
			"reload_time": 1.85,
			"damage": 28.0,
			"prone_damage_mult": 2.35,
			"prone_rof_mult": 1.24,
			"spread_stand": 0.026,
			"spread_ads": 0.009,
			"spread_prone": 0.0025,
			"range": 102.0,
			"armor_bonus": 0.10,
			"headshot_mult": 1.45,
			"burn_dps": 0.0,
			"burn_duration": 0.0,
			"tracer_hot": false,
			"sfx": "ConscriptAttack",
		},
		{
			"id": "dragon_thermite",
			"name": "龙息穿甲步枪",
			"role": "反甲攻坚 · 铝热穿甲灼烧",
			"desc": "以苏联重型反器材机匣改装的铝热穿甲步枪：高额单发伤害、自带 +30% 对装甲/建筑穿甲增伤，并附带 3 秒铝热灼烧，专克灰熊光棱与盟军老巢建筑。",
			"default_unlocked": false,
			"unlock_cost": {"credits": 2200, "cores": 68},
			"mag_size": 24,
			"reserve_max": 216,
			"fire_interval": 0.145,
			"reload_time": 1.55,
			"damage": 42.0,
			"prone_damage_mult": 2.30,
			"prone_rof_mult": 1.15,
			"spread_stand": 0.015,
			"spread_ads": 0.0045,
			"spread_prone": 0.0020,
			"range": 115.0,
			"armor_bonus": 0.30,
			"headshot_mult": 1.60,
			"burn_dps": 14.0,
			"burn_duration": 3.0,
			"tracer_hot": true,
			"sfx": "ConscriptAttack",
		},
	],
}

## 已登记的列传英雄（炉火首发试玩，其余英雄预留后续扩充槽位）
const HEROES: Array = [
	{
		"id": "E2",
		"name": "炉火",
		"title": "炊事班老兵 · 动员兵英雄",
		"faction": "soviet",
		"faction_label": "苏联",
		"shp": "E2",
		"house_hex": "#ff5b4a",
		"accent_hex": "#f6c453",
		"playable": true,
		"unlock_diamonds": DEFAULT_UNLOCK_DIAMONDS,
		"garden_base_credits_per_hour": 180.0,
		"garden_base_cores_per_hour": 6.0,
		"summary": "背着凹窝铁锅与冲锋步枪守在雪夜电台旁的红军老兵。擅用「金鳞战垒」卧倒架枪开盾压制，遭空袭时触发「龙卫截空」召唤防空履带车驰援。",
		"quote": "“锅我背着。带路吧，等人到齐就开饭。”",
		"garden_greetings": [
			"“来得正好，刚炖好一锅红菜汤，先暖暖手！”",
			"“锅盖上这块凹窝还是那么顺手，试汤勺一放就稳。”",
			"“后花园比前线安静多了，军需券和核心我都帮你攒着呢。”",
			"“门上敲三下，不论多晚我都在灶边留一盏灯。”",
		],
		"garden_behaviors": [
			{"id": "cook_kitchen", "label": "在小厨房砖灶前熬红菜汤", "anim": "Idle1", "spot": "kitchen_stove", "line": "“小厨房灶火正旺，再炖十分钟红菜汤就能出锅！”"},
			{"id": "chop_veggies", "label": "在厨房料理台切番茄备菜", "anim": "Idle2", "spot": "kitchen_counter", "line": "“菜畦刚摘的番茄，切大块点炖进汤里才够味。”"},
			{"id": "set_table", "label": "在木餐桌摆好第四只白釉碗", "anim": "Guard", "spot": "kitchen_table", "line": "“四只碗摆齐了，窗台那只也擦得锃亮，等大伙回营开饭。”"},
			{"id": "water_veggies", "label": "在菜畦照料番茄和大白菜", "anim": "Idle2", "spot": "veggie_patch", "line": "“自己种的菜最实在，省下的军需券全留给前线！”"},
			{"id": "feed_pond", "label": "站在小木桥上看睡莲池塘", "anim": "Guard", "spot": "pond_bridge", "line": "“池塘水面比镜子还平，听见风吹芦苇可比炮声舒坦。”"},
			{"id": "chop_wood", "label": "在柴火垛旁整理干松柴", "anim": "Idle1", "spot": "woodpile", "line": "“松柴晒透了，晚上小厨房烧水泡茶一点烟都不呛。”"},
			{"id": "tend_pot", "label": "照看庭院篝火大铁锅", "anim": "Idle1", "spot": "campfire", "line": "“屋里屋两口锅都热着，晚归的弟兄随时有热汤喝。”"},
			{"id": "polish_lid", "label": "在凉亭长椅擦拭凹窝锅盖", "anim": "Cheer", "spot": "bench", "line": "“擦亮这块带凹窝的锅盖，下次出击照样替大伙挡在前头！”"},
		],
		"weapon": {
			"name": "老兵冲锋步枪",
			"mag_size": 36,
			"reserve_max": 288,
			"fire_interval": 0.105,
			"reload_time": 1.45,
			"damage": 24.0,
			"prone_damage_mult": 1.85,
			"prone_rof_mult": 1.18,
			"spread_stand": 0.022,
			"spread_ads": 0.008,
			"spread_prone": 0.004,
			"range": 95.0,
			"sfx": "ConscriptAttack",
		},
		"stats": {
			"max_hp": 135.0,
			"move_speed": 6.8,
			"sprint_speed": 11.2,
			"prone_speed": 1.9,
			"roll_speed": 13.5,
			"roll_duration": 0.36,
			"roll_cooldown": 2.2,
			"slide_speed": 15.5,
			"slide_duration": 0.42,
			"slide_cooldown": 3.5,
			"grenade_damage": 210.0,
			"grenade_radius": 6.5,
			"grenade_cooldown": 9.0,
			"overdrive_duration": 6.0,
			"overdrive_cooldown": 18.0,
			"melee_damage": 85.0,
			"melee_range": 3.4,
			"melee_cooldown": 0.85,
			"parry_window": 0.34,
		},
		"skills": {
			"active_name": "金鳞战垒",
			"active_key": "Q / C",
			"active_desc": "无冷却切换卧倒架枪与起身。卧倒后伤害×1.85、后坐力骤降；护盾就绪时同步展开 9 秒金鳞护盾（基础 95 盾值）。受击破盾或带盾起身时，爆发 7.8 米金鳞冲击波清场。",
			"shield_max": 95.0,
			"shield_duration": 9.0,
			"shield_cooldown": 20.0,
			"burst_radius": 7.8,
			"burst_damage": 135.0,
			"passive_name": "龙卫截空",
			"passive_key": "被动",
			"passive_desc": "侦测到敌方空中单位（火箭飞行兵）时自动召唤两辆防空履带车驰援阵地，持续压制空敌直至履带车能量衰减解体。",
			"flak_cooldown": 32.0,
			"flak_duration": 14.0,
		},
		"chapters": [DEFAULT_CHAPTER_ID],
	},
	{
		"id": "E1",
		"name": "守望者",
		"title": "岗亭守门人 · 盟军英雄",
		"faction": "allied",
		"faction_label": "盟军",
		"shp": "E1",
		"house_hex": "#57a8ff",
		"accent_hex": "#7dd3fc",
		"playable": false,
		"unlock_diamonds": DEFAULT_UNLOCK_DIAMONDS,
		"garden_base_credits_per_hour": 180.0,
		"garden_base_cores_per_hour": 6.0,
		"summary": "在撤退岗亭的门板上记下每一个名字的盟军老兵。列传章节规划中。",
		"quote": "“门板上划完了。给我一个位置，这回我替你们站岗。”",
		"chapters": [],
	},
	{
		"id": "TANY",
		"name": "谭雅",
		"title": "破晓双枪 · 盟军突击英雄",
		"faction": "allied",
		"faction_label": "盟军",
		"shp": "TANY",
		"house_hex": "#57a8ff",
		"accent_hex": "#fbbf24",
		"playable": false,
		"unlock_diamonds": DEFAULT_UNLOCK_DIAMONDS,
		"garden_base_credits_per_hour": 200.0,
		"garden_base_cores_per_hour": 7.0,
		"summary": "双枪连射与三点破门爆破专家。列传章节规划中。",
		"quote": "“留三秒钟给你们数清炸药。”",
		"chapters": [],
	},
	{
		"id": "BORIS",
		"name": "鲍里斯",
		"title": "红色坐标 · 苏联突击英雄",
		"faction": "soviet",
		"faction_label": "苏联",
		"shp": "E2",
		"house_hex": "#ff5b4a",
		"accent_hex": "#f97316",
		"playable": false,
		"unlock_diamonds": DEFAULT_UNLOCK_DIAMONDS,
		"garden_base_credits_per_hour": 200.0,
		"garden_base_cores_per_hour": 7.0,
		"summary": "AKM 重突击与激光引导米格走廊轰炸。列传章节规划中。",
		"quote": "“坐标已锁定，米格编队马上就到。”",
		"chapters": [],
	},
]

## 关卡章节表
const CHAPTERS: Dictionary = {
	"furnace_ch1_hearth_echo": {
		"id": "furnace_ch1_hearth_echo",
		"hero_id": "E2",
		"order": 1,
		"title": "第一章 · 炉边的回音",
		"subtitle": "四幕差异化红警战役（雪夜守阵 · 三路突围 · 遭遇战拆老巢 · 海参崴冰港终极 Boss 决战）",
		"briefing": "雪夜掉队后，炉火背着炊事铁锅率小队展开四幕战役：第一幕在摩尔曼斯克前哨建塔招兵死守电台；第二幕杀穿罗马尼亚三路冰封河谷并爆破路障；第三幕直插黑狱盟军主基地老巢偷电抄矿平推建造厂；第四幕突入海参崴冰港决战场，迎战盟军实验重装旗舰 Boss「极昼审裁者 · 超重型光棱泰坦」！",
		"chronicle_excerpt": "“炉火以前给夜班的人留汤。营房的灯一熄，迟归的人便在门上敲三下。这次掉队，电台里的声音一模一样。”",
		"radio_max_hp": 1200.0,
		"allies_count": 3,
		"starting_scrap": 360,
		"first_clear_bonus": {"credits": 2400, "cores": 80},
		"collectibles": [
			{
				"id": "mess_tin",
				"zone_id": "radio_outpost",
				"name": "敲响的铁饭盒",
				"pos": Vector3(-5.2, 0.55, 3.8),
				"note": "饭盒底有三道极深的敲击白痕——那是夜班迟归的暗号，电台那头一听就认出来了。",
			},
			{
				"id": "dented_lid",
				"zone_id": "frozen_convoy_valley",
				"name": "凹窝铁锅盖",
				"pos": Vector3(9.2, 0.55, 4.2),
				"note": "修理签上写着“保留凹窝”，旁边十一个指印担保——颠簸行军时，试汤勺搁在里头从不滑落。",
			},
			{
				"id": "fourth_bowl",
				"zone_id": "river_bridgehead",
				"name": "第四只白釉碗",
				"pos": Vector3(-12.5, 0.55, 42.0),
				"note": "碗足画着一道炭线，扣在窗台上时白釉对着河岸——饭好了就翻碗，烟再大也比挥手清楚。",
			},
		],
		"zones": [
			{
				"id": "radio_outpost",
				"act_label": "第一幕 · 雪夜前哨要塞",
				"mode": "defense",
				"objective_name": "野战电台",
				"extract_label": "率领小队向北突围 → 进入《第二幕 · 冰封补给谷》",
				"intro_subtitle": "炉火：“锅还在灶上滚着！防空兵盯紧天上，按 [1~7] 随时架设哨戒炮/防空炮或呼叫增援！靠近电台按 [E] 敲响三下饭盒开战！”",
				"clear_subtitle": "话务员老林：“总站接通了！盟军兵营已拔除，但接应车队被堵在北边冰封补给谷！全员向北口撤离光柱集结！”",
				"transition_title": "第二幕 · 冰封补给谷（三路开放战区）",
				"transition_text": "话务员背起便携电台，防空兵压满高射弹匣，炉火把铁锅重新扣紧在背上。\n风雪漫过三条岔路——正面公路、西侧高坡战壕与东侧冰河侧翼均已被盟军兵营与装甲分队封锁。",
				"initial_structures": [
					{"kind": "ENEMY_PILLBOX", "pos": Vector3(-16.5, 0.0, -25.0), "activate_wave": 0, "label": "西翼盟军机枪碉堡"},
					{"kind": "ENEMY_PILLBOX", "pos": Vector3(17.5, 0.0, -25.0), "activate_wave": 0, "label": "东翼盟军机枪碉堡"},
					{"kind": "ENEMY_BARRACKS", "pos": Vector3(-28.0, 0.0, -28.0), "activate_wave": 0, "label": "西北盟军前进兵营", "spawn_pool": ["E1", "DOG", "GGI"], "spawn_interval": 16.0},
					{"kind": "ENEMY_BARRACKS", "pos": Vector3(28.0, 0.0, -26.5), "activate_wave": 2, "label": "东北盟军前进兵营", "spawn_pool": ["E1", "SNIPE", "GHOST"], "spawn_interval": 15.0},
				],
				"waves": [
					{
						"id": 1,
						"title": "第 1 波 · 多路雪林侦察与兵营部署",
						"subtitle": "盟军已在西北建立前进兵营与机枪碉堡！[Shift] 冲刺绕侧或按 [1~5] 建哨戒炮、招防空兵稳住阵线！",
						"delay": 1.2,
						"spawns": [
							{"kind": "E1", "count": 4, "lane": "north"},
							{"kind": "DOG", "count": 3, "lane": "west"},
							{"kind": "E1", "count": 3, "lane": "east"},
							{"kind": "SNIPE", "count": 2, "lane": "nw_ridge"},
						],
						"reinforce_batches": [
							{"delay": 7.5, "spawns": [
								{"kind": "E1", "count": 3, "lane": "ne_trench"},
								{"kind": "DOG", "count": 2, "lane": "north"},
							]},
						],
					},
					{
						"id": 2,
						"title": "第 2 波 · 重装推进与空袭试探",
						"subtitle": "重装大兵（GGI）携火箭筒压进，火箭飞行兵升空突袭！快按 [2] 建苏联防空炮或 [5] 增援防空兵！",
						"delay": 2.4,
						"spawns": [
							{"kind": "E1", "count": 3, "lane": "north"},
							{"kind": "GGI", "count": 3, "lane": "north"},
							{"kind": "JUMPJET", "count": 3, "lane": "sky_north"},
							{"kind": "DOG", "count": 2, "lane": "east"},
							{"kind": "SNIPE", "count": 2, "lane": "west"},
						],
						"reinforce_batches": [
							{"delay": 8.0, "spawns": [
								{"kind": "JUMPJET", "count": 2, "lane": "sky_east"},
								{"kind": "GGI", "count": 2, "lane": "ne_trench"},
							]},
						],
					},
					{
						"id": 3,
						"title": "第 3 波 · 步坦先遣与东北兵营增兵",
						"subtitle": "⚠ 盟军灰熊坦克（MTNK）与多功能步兵车（FV）杀入战区！东北第二座兵营已展开，按 [3] 建磁暴线圈或 [G] 丢燃烧瓶焚城破甲！",
						"delay": 2.6,
						"spawns": [
							{"kind": "FV", "count": 2, "lane": "north"},
							{"kind": "MTNK", "count": 1, "lane": "nw_ridge"},
							{"kind": "E1", "count": 4, "lane": "east"},
							{"kind": "GGI", "count": 2, "lane": "west"},
							{"kind": "JUMPJET", "count": 3, "lane": "sky_north"},
						],
						"reinforce_batches": [
							{"delay": 9.0, "spawns": [
								{"kind": "MTNK", "count": 1, "lane": "east"},
								{"kind": "GHOST", "count": 2, "lane": "ne_trench"},
							]},
						],
					},
					{
						"id": 4,
						"title": "第 4 波 · 光棱狙杀与超时空突袭",
						"subtitle": "⚠ 侦测到光棱坦克（SREF）高能光束与超时空军团（CLEG）！按 [X] 激活肾上腺素侧翼包抄，或按 [7] 召唤犀牛坦克顶线！",
						"delay": 2.8,
						"spawns": [
							{"kind": "SREF", "count": 1, "lane": "north"},
							{"kind": "CLEG", "count": 2, "lane": "nw_ridge"},
							{"kind": "GHOST", "count": 2, "lane": "ne_trench"},
							{"kind": "JUMPJET", "count": 4, "lane": "sky_north"},
							{"kind": "GGI", "count": 2, "lane": "west"},
						],
						"reinforce_batches": [
							{"delay": 8.5, "spawns": [
								{"kind": "FV", "count": 2, "lane": "east"},
								{"kind": "JUMPJET", "count": 2, "lane": "sky_east"},
							]},
						],
					},
					{
						"id": 5,
						"title": "第 5 波 · 前哨总攻 · 装甲空军合围",
						"subtitle": "盟军投入灰熊、幻影、光棱与空降编队总攻！彻底歼灭敌军并拔除敌方兵营，打通北口突围通道！",
						"delay": 3.0,
						"spawns": [
							{"kind": "MTNK", "count": 2, "lane": "north"},
							{"kind": "MGTK", "count": 1, "lane": "nw_ridge"},
							{"kind": "SREF", "count": 1, "lane": "ne_trench"},
							{"kind": "FV", "count": 2, "lane": "west"},
							{"kind": "JUMPJET", "count": 4, "lane": "sky_north"},
							{"kind": "GHOST", "count": 2, "lane": "east"},
						],
						"reinforce_batches": [
							{"delay": 9.5, "spawns": [
								{"kind": "GGI", "count": 3, "lane": "north"},
								{"kind": "JUMPJET", "count": 3, "lane": "sky_east"},
								{"kind": "CLEG", "count": 2, "lane": "west"},
							]},
						],
					},
				],
			},
			{
				"id": "frozen_convoy_valley",
				"act_label": "第二幕 · 冰封补给谷（三路突围）",
				"mode": "advance",
				"objective_name": "盟军封锁路障",
				"extract_label": "冲出补给谷渡口 → 进入《第三幕 · 决战盟军老巢（遭遇战）》",
				"intro_subtitle": "炉火：“前面三条路都通北口！中路碉堡火力猛，可以走西侧高地战壕或东侧冰河绕后拆掉盟军兵营和战车场！”",
				"clear_subtitle": "炉火：“轰得好！盟军车场和路障全炸飞了！大伙儿冲过光柱与天启车队会师，一鼓作气端掉盟军主基地老巢！”",
				"transition_title": "第三幕 · 决战盟军黑狱老巢（遭遇战攻坚）",
				"transition_text": "接应天启坦克与磁暴车队已在南侧桥头堡就位，而正北方正是盟军重兵盘踞的黑狱主基地老巢！\n发电厂、光棱光谱塔、矿石精炼厂、双兵营、双战车场、空军指挥部与盟军建造厂一应俱全——\n绕侧偷电断光棱、抄矿爆补给、拉起犀牛坦克钢铁洪流，把盟军老巢连根拔起！",
				"initial_structures": [
					{"kind": "ENEMY_PILLBOX", "pos": Vector3(-5.8, 0.0, 10.0), "activate_wave": 0, "label": "南口公路机枪碉堡"},
					{"kind": "ENEMY_PILLBOX", "pos": Vector3(6.2, 0.0, -14.0), "activate_wave": 0, "label": "中段公路机枪碉堡"},
					{"kind": "ENEMY_BARRACKS", "pos": Vector3(-23.5, 0.0, -6.0), "activate_wave": 0, "label": "西翼战壕盟军兵营", "spawn_pool": ["E1", "GGI", "SNIPE"], "spawn_interval": 17.0},
					{"kind": "ENEMY_WARFACTORY", "pos": Vector3(23.5, 0.0, -28.0), "activate_wave": 0, "label": "北端盟军前进战车场", "spawn_pool": ["FV", "MTNK"], "spawn_interval": 24.0},
				],
				"encounters": [
					{
						"id": "valley_south_ambush",
						"trigger_z": 28.0,
						"title": "南口三路警戒线",
						"subtitle": "盟军碉堡、狙击手与多功能车卡住南口！可从西侧林坡或东侧冰河侧翼包抄！",
						"spawns": [
							{"kind": "E1", "pos": Vector3(-5.5, 0.0, 14.0)},
							{"kind": "E1", "pos": Vector3(5.8, 0.0, 12.5)},
							{"kind": "DOG", "pos": Vector3(-16.0, 0.0, 15.0)},
							{"kind": "DOG", "pos": Vector3(16.5, 0.0, 14.5)},
							{"kind": "SNIPE", "pos": Vector3(-18.5, 0.0, 6.0)},
							{"kind": "FV", "pos": Vector3(14.5, 0.0, 9.0)},
						],
					},
					{
						"id": "valley_west_barracks",
						"trigger_z": 6.0,
						"title": "中段兵营与翻车阵地争夺战",
						"subtitle": "西侧山坡藏有盟军兵营持续增兵，东侧河床有幻影与空军巡逻！摧毁兵营可断绝增援并获丰厚补给！",
						"spawns": [
							{"kind": "E1", "pos": Vector3(-18.0, 0.0, -4.0)},
							{"kind": "GGI", "pos": Vector3(-12.0, 0.0, -8.5)},
							{"kind": "MGTK", "pos": Vector3(18.5, 0.0, -6.0)},
							{"kind": "GGI", "pos": Vector3(4.5, 0.0, -11.0)},
							{"kind": "SNIPE", "pos": Vector3(15.0, 0.0, -13.5)},
							{"kind": "JUMPJET", "pos": Vector3(-10.0, 5.4, -10.0)},
							{"kind": "JUMPJET", "pos": Vector3(10.0, 5.4, -12.0)},
						],
					},
					{
						"id": "valley_east_armor",
						"trigger_z": -10.0,
						"title": "冰河装甲反扑",
						"subtitle": "警报！盟军灰熊坦克与超时空军团从冰河侧翼反扑！按 [3] 架设磁暴线圈或 [6/7] 叫磁暴兵/犀牛坦克迎击！",
						"spawns": [
							{"kind": "MTNK", "pos": Vector3(19.0, 0.0, -19.0)},
							{"kind": "MTNK", "pos": Vector3(-3.5, 0.0, -21.0)},
							{"kind": "CLEG", "pos": Vector3(-17.5, 0.0, -19.5)},
							{"kind": "GHOST", "pos": Vector3(9.5, 0.0, -22.0)},
							{"kind": "JUMPJET", "pos": Vector3(0.0, 5.6, -24.0)},
						],
					},
					{
						"id": "valley_north_checkpoint",
						"trigger_z": -22.0,
						"title": "北端路障检查站与战车场总攻",
						"subtitle": "抵达盟军路障检查站！拔除东侧战车场与光棱守军后，靠近路障门岗按 [E] 安放爆破炸药！",
						"spawns": [
							{"kind": "SREF", "pos": Vector3(0.0, 0.0, -32.5)},
							{"kind": "FV", "pos": Vector3(-11.0, 0.0, -31.0)},
							{"kind": "GGI", "pos": Vector3(-4.0, 0.0, -31.5)},
							{"kind": "GGI", "pos": Vector3(4.0, 0.0, -31.5)},
							{"kind": "SNIPE", "pos": Vector3(-16.5, 0.0, -34.0)},
							{"kind": "GHOST", "pos": Vector3(14.5, 0.0, -32.0)},
							{"kind": "JUMPJET", "pos": Vector3(-6.0, 5.6, -35.0)},
							{"kind": "JUMPJET", "pos": Vector3(6.0, 5.6, -35.0)},
						],
					},
				],
			},
			{
				"id": "river_bridgehead",
				"act_label": "第三幕 · 决战盟军老巢（遭遇战攻坚）",
				"mode": "skirmish_assault",
				"objective_name": "桥头堡信号台",
				"extract_label": "挺进海参崴冰港 → 进入《第四幕 · 极昼审裁者 Boss 决战》",
				"intro_subtitle": "炉火：“正北盟军主基地先遣军已经压过来了！绕西拆电厂断光棱电、切东拆矿厂断敌军建造经济！按 [4~7/9] 拉起犀牛与磁暴坦克纵队，先灭建造厂断根再平推全部核心设施！”",
				"clear_subtitle": "炉火：“盟军主基地老巢已夷为平地！但海参崴冰港截获高能光棱信号——盟军终极旗舰「极昼审裁者」正要升压！全员向北端光柱集结，奔赴第四幕 Boss 总决战！”",
				"transition_title": "第四幕 · 海参崴冰港（终极 Boss 决战）",
				"transition_text": "残余盟军在海参崴远东冻港码头启动了最后一张王牌——\n重甲实验型超巨光棱指挥车「极昼审裁者（光棱泰坦）」已横亘冰港中央广场！\n轻武器难以穿透其重型复合装甲——合理利用港口掩体躲避蓄力光棱主炮，呼叫犀牛坦克与磁暴部队协同破甲，一举终结盟军攻势！",
				"skirmish_ai": {
					"attack_interval": 22.0,
					"first_attack_delay": 6.0,
					"conyard_repair_interval": 5.5,
					"conyard_repair_amount": 65.0,
					"boss_trigger_z": -22.0,
					"boss_trigger_cores_destroyed": 2,
					"boss_spawn_pos": Vector3(0.0, 0.0, -39.0),
					"max_field_enemies": 32,
					"tank_cap_override": 4,
					"ttnk_cap_override": 3,
					"starting_funds": 650.0,
					"base_income_per_sec": 14.0,
					"refinery_income_per_sec": 30.0,
					"build_cooldown": 5.0,
					"max_expansions": 4,
					"expansion_slots": [
						{"kind": "ENEMY_PILLBOX", "pos": Vector3(-14.0, 0.0, 24.0), "label": "前线西路扩建碉堡"},
						{"kind": "ENEMY_PILLBOX", "pos": Vector3(14.0, 0.0, 24.0), "label": "前线东路扩建碉堡"},
						{"kind": "ENEMY_PRISM", "pos": Vector3(0.0, 0.0, 8.0), "label": "中路推进扩建光谱塔"},
						{"kind": "ENEMY_BARRACKS", "pos": Vector3(0.0, 0.0, -16.0), "label": "前线增援扩建兵营", "is_core": false, "spawn_pool": ["E1", "GGI", "GHOST"], "spawn_interval": 18.0},
					],
				},
				"initial_structures": [
					# === 第一层：外围三路机枪碉堡防线（z = +16 ~ +20） ===
					{"kind": "ENEMY_PILLBOX", "pos": Vector3(-26.0, 0.0, 20.0), "activate_wave": 0, "label": "外围西翼机枪碉堡"},
					{"kind": "ENEMY_PILLBOX", "pos": Vector3(0.0, 0.0, 16.0), "activate_wave": 0, "label": "外围中路机枪碉堡"},
					{"kind": "ENEMY_PILLBOX", "pos": Vector3(26.0, 0.0, 20.0), "activate_wave": 0, "label": "外围东翼机枪碉堡"},
					# === 第二层西翼：盟军发电园区（每座 +100 电，拆掉 2 座即令敌军低电，全部光棱塔断电停火！） ===
					{"kind": "ENEMY_POWER", "pos": Vector3(-44.0, 0.0, 4.0), "activate_wave": 0, "label": "西翼南发电厂"},
					{"kind": "ENEMY_POWER", "pos": Vector3(-44.0, 0.0, -9.0), "activate_wave": 0, "label": "西翼中发电厂"},
					{"kind": "ENEMY_POWER", "pos": Vector3(-34.0, 0.0, -20.0), "activate_wave": 0, "label": "西翼北发电厂"},
					# === 第二层东翼：盟军矿区经济心脏（每拆 1 座缴获 +320 补给并拖慢敌军反攻！） ===
					{"kind": "ENEMY_REFINERY", "pos": Vector3(42.0, 0.0, 4.0), "activate_wave": 0, "label": "东翼南矿石精炼厂"},
					{"kind": "ENEMY_REFINERY", "pos": Vector3(42.0, 0.0, -13.0), "activate_wave": 0, "label": "东翼北矿石精炼厂"},
					# === 第二层中轴：双光谱塔火力门户 + 双兵营 + 双战车工厂 ===
					{"kind": "ENEMY_PRISM", "pos": Vector3(-13.0, 0.0, -4.0), "activate_wave": 0, "label": "西门盟军光谱塔"},
					{"kind": "ENEMY_PRISM", "pos": Vector3(13.0, 0.0, -4.0), "activate_wave": 0, "label": "东门盟军光谱塔"},
					{"kind": "ENEMY_BARRACKS", "pos": Vector3(-25.0, 0.0, -5.0), "activate_wave": 0, "is_core": true, "label": "西翼主基地兵营", "spawn_pool": ["E1", "GGI", "SNIPE", "GHOST"], "spawn_interval": 19.0},
					{"kind": "ENEMY_BARRACKS", "pos": Vector3(26.0, 0.0, -5.0), "activate_wave": 0, "is_core": true, "label": "东翼主基地兵营", "spawn_pool": ["E1", "DOG", "CLEG", "GGI"], "spawn_interval": 20.0},
					{"kind": "ENEMY_WARFACTORY", "pos": Vector3(-23.0, 0.0, -23.0), "activate_wave": 0, "is_core": true, "label": "西翼主基地战车场", "spawn_pool": ["FV", "MTNK", "MGTK"], "spawn_interval": 26.0},
					{"kind": "ENEMY_WARFACTORY", "pos": Vector3(24.0, 0.0, -23.0), "activate_wave": 0, "is_core": true, "label": "东翼主基地战车场", "spawn_pool": ["MTNK", "SREF", "FV"], "spawn_interval": 28.0},
					# === 第三层核心老巢大本营（z = -34 ~ -48）：建造厂主脑 + 空军指挥部 + 核心防御 ===
					{"kind": "ENEMY_CONYARD", "pos": Vector3(0.0, 0.0, -47.0), "activate_wave": 0, "is_core": true, "label": "盟军主基地建造厂"},
					{"kind": "ENEMY_AIRFIELD", "pos": Vector3(-24.0, 0.0, -44.0), "activate_wave": 0, "is_core": true, "label": "盟军空军指挥部", "spawn_pool": ["JUMPJET"], "spawn_interval": 24.0},
					{"kind": "ENEMY_PRISM", "pos": Vector3(20.0, 0.0, -41.0), "activate_wave": 0, "label": "核心广场光谱塔"},
					{"kind": "ENEMY_PILLBOX", "pos": Vector3(-9.5, 0.0, -34.0), "activate_wave": 0, "label": "主基地亲卫碉堡"},
				],
				"initial_garrison": [
					# === 第一梯队：桥头堡正北立即可见的盟军前沿压制先遣军（开局立刻主动推进交火！） ===
					{"kind": "MTNK", "pos": Vector3(-5.5, 0.0, 26.5), "role": "vanguard"},
					{"kind": "FV", "pos": Vector3(6.5, 0.0, 27.0), "role": "vanguard"},
					{"kind": "E1", "pos": Vector3(-11.0, 0.0, 29.5), "role": "vanguard"},
					{"kind": "E1", "pos": Vector3(0.0, 0.0, 30.0), "role": "vanguard"},
					{"kind": "E1", "pos": Vector3(11.0, 0.0, 29.5), "role": "vanguard"},
					{"kind": "GGI", "pos": Vector3(-3.2, 0.0, 24.5), "role": "vanguard"},
					{"kind": "GGI", "pos": Vector3(3.5, 0.0, 24.5), "role": "vanguard"},
					{"kind": "DOG", "pos": Vector3(-7.5, 0.0, 31.5), "role": "vanguard"},
					{"kind": "DOG", "pos": Vector3(7.5, 0.0, 31.5), "role": "vanguard"},
					{"kind": "JUMPJET", "pos": Vector3(-9.0, 5.4, 24.0), "role": "vanguard"},
					{"kind": "JUMPJET", "pos": Vector3(9.0, 5.4, 24.0), "role": "vanguard"},
					# === 第二梯队：外围防线、西翼发电园与东翼矿区守军（原地警戒镇守，靠近或受击立即迎战） ===
					{"kind": "E1", "pos": Vector3(-22.0, 0.0, 21.0), "role": "guard", "aggro_range": 28.0},
					{"kind": "E1", "pos": Vector3(22.0, 0.0, 21.0), "role": "guard", "aggro_range": 28.0},
					{"kind": "E1", "pos": Vector3(-37.0, 0.0, 5.0), "role": "guard", "aggro_range": 28.0},
					{"kind": "GGI", "pos": Vector3(-37.0, 0.0, -10.0), "role": "guard", "aggro_range": 30.0},
					{"kind": "SNIPE", "pos": Vector3(-35.0, 0.0, 11.0), "role": "guard", "aggro_range": 34.0},
					{"kind": "FV", "pos": Vector3(-31.0, 0.0, -2.0), "role": "guard", "aggro_range": 30.0},
					{"kind": "MTNK", "pos": Vector3(34.0, 0.0, 6.0), "role": "guard", "aggro_range": 30.0},
					{"kind": "MGTK", "pos": Vector3(33.0, 0.0, -12.0), "role": "guard", "aggro_range": 30.0},
					# === 第三梯队：中路光棱大门重装阵线与核心大本营亲卫 ===
					{"kind": "MTNK", "pos": Vector3(-8.0, 0.0, -12.0), "role": "guard", "aggro_range": 36.0},
					{"kind": "SREF", "pos": Vector3(8.0, 0.0, -14.0), "role": "guard", "aggro_range": 48.0},
					{"kind": "GHOST", "pos": Vector3(-7.0, 0.0, -39.0), "role": "guard", "aggro_range": 32.0},
					{"kind": "CLEG", "pos": Vector3(8.0, 0.0, -39.0), "role": "guard", "aggro_range": 32.0},
				],
				"waves": [],
			},
			{
				"id": "vladivostok_boss",
				"act_label": "第四幕 · 海参崴冰港（终极 Boss 决战）",
				"mode": "boss_arena",
				"objective_name": "冰港突击营地",
				"intro_subtitle": "⚠【终极 Boss 战】先拆外围光棱充能塔破除「极昼审裁者」能量护盾！破盾后 Boss 将全面开启 3D 弹幕与定点危机决战——靠走位、[Space]跳波、[Ctrl]滑铲、[Alt/V]翻滚躲避！",
				"clear_subtitle": "炉火：“「极昼审裁者」彻底哑火爆炸了！海参崴冰港重归宁静——天启坦克开路鸣笛，弟兄们，收锅上车，回家喝红菜汤！”",
				"boss_arena": {
					"boss_kind": "PRISM_TITAN_BOSS",
					"boss_spawn_pos": Vector3(0.0, 0.0, -20.0),
					"starting_scrap_min": 850,
					"tank_cap_override": 4,
					"ttnk_cap_override": 3,
					"shield_damage_mult": 0.28,
					"shield_break_heal_ratio": 0.24,
					"tower_hp_mult": 1.45,
					"p2_duel_hp_ratio": 0.0,
					"p3_overdrive_hp_ratio": 0.50,
					"phase2_hp": 16500.0,
					"duel_player_dmg_mult": 1.45,
					"p3_unlock_scrap_bonus": 450,
					"purge_interval": 18.0,
					"summon_interval": 24.0,
					"pilot_id": "elena_voss",
					"brutal_extra_spawns": [
						{"kind": "SREF", "pos": Vector3(16.0, 0.0, -14.0)},
					],
					"phase2_spawns": [],
					"phase3_spawns": [
						{"kind": "GHOST", "pos": Vector3(-11.0, 0.0, -12.0)},
						{"kind": "JUMPJET", "pos": Vector3(0.0, 5.8, -26.0)},
						{"kind": "GHOST", "pos": Vector3(11.0, 0.0, -12.0)},
						{"kind": "GGI", "pos": Vector3(-15.0, 0.0, -18.0)},
					],
				},
				"initial_structures": [
					{"kind": "ENEMY_PRISM", "pos": Vector3(-24.0, 0.0, -14.0), "activate_wave": 0, "label": "西港光棱充能塔"},
					{"kind": "ENEMY_PRISM", "pos": Vector3(24.0, 0.0, -14.0), "activate_wave": 0, "label": "东港光棱充能塔"},
				],
				"initial_garrison": [
					{"kind": "E1", "pos": Vector3(-10.0, 0.0, -8.0), "role": "vanguard"},
					{"kind": "E1", "pos": Vector3(10.0, 0.0, -8.0), "role": "vanguard"},
				],
				"waves": [],
			},
		],
		"waves": [
			{
				"id": 1,
				"title": "第 1 波 · 雪林侦察队",
				"subtitle": "盟军侦察大兵与军犬从北侧与西侧雪林摸近，注意用 [F] 锅盖或 [Q/C] 金鳞战垒清场！",
				"delay": 1.2,
				"spawns": [
					{"kind": "E1", "count": 4, "lane": "north"},
					{"kind": "DOG", "count": 3, "lane": "west"},
					{"kind": "E1", "count": 3, "lane": "east"},
				],
			},
			{
				"id": 2,
				"title": "第 2 波 · 沙袋阵与重火突击",
				"subtitle": "美国大兵开始架起沙袋阵，重装大兵（GGI）携火箭筒压进！灵活翻滚躲避火箭，按 [Q/C] 开盾破盾清场！",
				"delay": 2.4,
				"spawns": [
					{"kind": "E1", "count": 3, "lane": "north"},
					{"kind": "GGI", "count": 2, "lane": "north"},
					{"kind": "JUMPJET", "count": 2, "lane": "sky_north"},
					{"kind": "DOG", "count": 2, "lane": "east"},
					{"kind": "E1", "count": 3, "lane": "west"},
					{"kind": "GGI", "count": 1, "lane": "west"},
				],
			},
			{
				"id": 3,
				"title": "第 3 波 · 火箭兵空降强攻",
				"subtitle": "警报！盟军火箭飞行兵升空突袭！炉火被动「龙卫截空」将自动召唤防空履带车压制空敌！",
				"delay": 2.8,
				"spawns": [
					{"kind": "JUMPJET", "count": 4, "lane": "sky_north"},
					{"kind": "E1", "count": 4, "lane": "north"},
					{"kind": "GGI", "count": 2, "lane": "east"},
					{"kind": "DOG", "count": 2, "lane": "west"},
					{"kind": "JUMPJET", "count": 2, "lane": "sky_east"},
				],
			},
		],
	},
}

## 敌军原型表（严格对接仓库现有 RA2Art SHP / VXL 资产与精准原版音效 + 专属弹道特效）
const ENEMY_ARCHETYPES: Dictionary = {
	"E1": {
		"id": "E1",
		"name": "美国大兵",
		"shp": "E1",
		"house_hex": "#57a8ff",
		"hp": 140.0,
		"speed": 3.4,
		"scale": 1.68,
		"radius": 0.55,
		"height": 1.85,
		"attack_range": 22.0,
		"preferred_range": 13.5,
		"fire_interval": 1.05,
		"damage": 9.0,
		"can_deploy": true,
		"deploy_fire_interval": 0.56,
		"deploy_damage": 10.5,
		"airborne": false,
		"melee": false,
		"rocket": false,
		"attack_style": "bullet",
		"scrap_reward": 24,
		"score": 100,
		"sfx_fire": "GIAttack",
		"sfx_deploy": "GIDeploy",
		"sfx_fire_deployed": "GIAttackDeployed",
		"sfx_die": "GIDie",
	},
	"DOG": {
		"id": "DOG",
		"name": "盟军军犬",
		"shp": "DOG",
		"house_hex": "#57a8ff",
		"hp": 65.0,
		"speed": 7.0,
		"scale": 0.92,
		"radius": 0.48,
		"height": 1.15,
		"attack_range": 2.35,
		"preferred_range": 1.2,
		"fire_interval": 0.88,
		"damage": 18.5,
		"can_deploy": false,
		"airborne": false,
		"melee": true,
		"rocket": false,
		"attack_style": "melee",
		"scrap_reward": 18,
		"score": 90,
		"sfx_fire": "DogAttack",
		"sfx_die": "DogDie",
	},
	"GGI": {
		"id": "GGI",
		"name": "重装大兵",
		"shp": "GGI",
		"house_hex": "#57a8ff",
		"hp": 260.0,
		"speed": 2.65,
		"scale": 1.80,
		"radius": 0.62,
		"height": 1.95,
		"attack_range": 26.0,
		"preferred_range": 16.0,
		"fire_interval": 2.35,
		"damage": 22.0,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": true,
		"attack_style": "rocket",
		"scrap_reward": 42,
		"score": 180,
		"sfx_fire": "PatriotAttack",
		"sfx_die": "GIDie",
	},
	"JUMPJET": {
		"id": "JUMPJET",
		"name": "火箭飞行兵",
		"shp": "JUMPJET",
		"house_hex": "#57a8ff",
		"hp": 175.0,
		"speed": 5.4,
		"scale": 1.72,
		"radius": 0.62,
		"height": 1.9,
		"hover_altitude": 5.4,
		"attack_range": 28.0,
		"preferred_range": 15.5,
		"fire_interval": 0.95,
		"damage": 9.5,
		"can_deploy": false,
		"airborne": true,
		"melee": false,
		"rocket": false,
		"attack_style": "laser_air",
		"scrap_reward": 45,
		"score": 210,
		"sfx_fire": "RocketeerAttack",
		"sfx_die": "RocketeerDie",
	},
	"SNIPE": {
		"id": "SNIPE",
		"name": "盟军狙击手",
		"shp": "SNIPE",
		"house_hex": "#57a8ff",
		"hp": 145.0,
		"speed": 3.0,
		"scale": 1.72,
		"radius": 0.55,
		"height": 1.88,
		"attack_range": 36.0,
		"preferred_range": 24.0,
		"fire_interval": 2.45,
		"damage": 28.0,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": false,
		"attack_style": "sniper",
		"scrap_reward": 40,
		"score": 200,
		"sfx_fire": "SniperAttack",
		"sfx_die": "SniperDie",
	},
	"GHOST": {
		"id": "GHOST",
		"name": "海豹突击队",
		"shp": "GHOST",
		"house_hex": "#3b82f6",
		"hp": 280.0,
		"speed": 4.6,
		"scale": 1.78,
		"radius": 0.6,
		"height": 1.92,
		"attack_range": 24.0,
		"preferred_range": 12.0,
		"fire_interval": 0.64,
		"damage": 12.0,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": false,
		"attack_style": "seal_smg",
		"scrap_reward": 55,
		"score": 260,
		"sfx_fire": "SealAttack",
		"sfx_die": "SealDie",
	},
	"CLEG": {
		"id": "CLEG",
		"name": "超时空军团兵",
		"shp": "CLEG",
		"house_hex": "#60a5fa",
		"hp": 240.0,
		"speed": 3.9,
		"scale": 1.80,
		"radius": 0.60,
		"height": 1.95,
		"attack_range": 23.0,
		"preferred_range": 13.5,
		"fire_interval": 1.75,
		"damage": 18.5,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": false,
		"attack_style": "chrono",
		"scrap_reward": 60,
		"score": 280,
		"sfx_fire": "ChronoLegionAttack",
		"sfx_die": "ChronoLegionDie",
	},
	"FV": {
		"id": "FV",
		"name": "多功能步兵车",
		"shp": "FV",
		"turret_art": "FV_tur",
		"house_hex": "#57a8ff",
		"hp": 420.0,
		"speed": 5.2,
		"scale": 2.25,
		"radius": 1.15,
		"height": 2.15,
		"attack_range": 28.0,
		"preferred_range": 16.5,
		"fire_interval": 1.85,
		"damage": 20.0,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": true,
		"is_vehicle": true,
		"attack_style": "rocket",
		"scrap_reward": 75,
		"score": 340,
		"sfx_fire": "IFVAttackGround",
		"sfx_die": "Explosion09",
	},
	"MTNK": {
		"id": "MTNK",
		"name": "灰熊坦克",
		"shp": "MTNK",
		"turret_art": "MTNK_tur",
		"house_hex": "#57a8ff",
		"hp": 720.0,
		"speed": 3.5,
		"scale": 2.55,
		"radius": 1.35,
		"height": 2.35,
		"attack_range": 32.0,
		"preferred_range": 18.5,
		"fire_interval": 2.35,
		"damage": 32.0,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": false,
		"is_vehicle": true,
		"attack_style": "cannon",
		"scrap_reward": 110,
		"score": 480,
		"sfx_fire": "GrizzlyTankAttack",
		"sfx_die": "Explosion13",
	},
	"MGTK": {
		"id": "MGTK",
		"name": "幻影坦克",
		"shp": "MGTK",
		"turret_art": "MGTK_tur",
		"house_hex": "#57a8ff",
		"hp": 550.0,
		"speed": 3.8,
		"scale": 2.45,
		"radius": 1.25,
		"height": 2.25,
		"attack_range": 34.0,
		"preferred_range": 21.0,
		"fire_interval": 2.10,
		"damage": 30.0,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": false,
		"is_vehicle": true,
		"attack_style": "mirage",
		"scrap_reward": 115,
		"score": 520,
		"sfx_fire": "MirageTankAttack",
		"sfx_die": "Explosion13",
	},
	"SREF": {
		"id": "SREF",
		"name": "光棱坦克",
		"shp": "SREF",
		"turret_art": "SREF_tur",
		"house_hex": "#57a8ff",
		"hp": 540.0,
		"speed": 3.2,
		"scale": 2.45,
		"radius": 1.25,
		"height": 2.45,
		"attack_range": 48.0,
		"preferred_range": 34.0,
		"fire_interval": 2.30,
		"damage": 34.0,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": false,
		"is_vehicle": true,
		"attack_style": "prism",
		"scrap_reward": 135,
		"score": 580,
		"sfx_fire": "PrismTankAttack",
		"sfx_die": "Explosion13",
	},
	"GHOST_BOSS": {
		"id": "GHOST_BOSS",
		"name": "海豹先遣队长",
		"shp": "GHOST",
		"house_hex": "#fbbf24",
		"hp": 3600.0,
		"speed": 4.4,
		"scale": 2.25,
		"radius": 0.85,
		"height": 2.35,
		"attack_range": 30.0,
		"preferred_range": 14.0,
		"fire_interval": 0.48,
		"damage": 15.0,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": false,
		"is_boss": true,
		"attack_style": "seal_smg",
		"scrap_reward": 360,
		"score": 1800,
		"sfx_fire": "SealAttack",
		"sfx_die": "Explosion13",
	},
	"PRISM_TITAN_BOSS": {
		"id": "PRISM_TITAN_BOSS",
		"name": "极昼审裁者 · 超重型光棱泰坦",
		"shp": "SREF",
		"vxl_art": "SREF",
		"armor": "heavy",
		"warhead": "CometWH",
		"house_hex": "#fbbf24",
		"hp": 18500.0,
		"speed": 3.15,
		"scale": 4.8,
		"radius": 3.0,
		"height": 4.6,
		"attack_range": 56.0,
		"preferred_range": 24.0,
		"fire_interval": 2.45,
		"damage": 22.0,
		"danmaku_damage": 16.0,
		"hazard_damage": 34.0,
		"shockwave_damage": 24.0,
		"sweep_damage": 24.0,
		"charge_beam_damage": 44.0,
		"purge_ally_damage": 480.0,
		"purge_tower_damage": 440.0,
		"can_deploy": false,
		"airborne": false,
		"melee": false,
		"rocket": false,
		"is_boss": true,
		"is_vehicle": true,
		"attack_style": "prism_danmaku",
		"scrap_reward": 900,
		"score": 4500,
		"sfx_fire": "PrismTankAttack",
		"sfx_die": "Explosion13",
	},
}

## 敌方建筑原型表（完整盟军遭遇战主基地建筑体系：建造厂/电厂/矿厂/兵营/战车场/空指部/机枪碉堡/光谱塔！）
const ENEMY_STRUCTURES: Dictionary = {
	"ENEMY_BARRACKS": {
		"id": "ENEMY_BARRACKS",
		"name": "盟军前进兵营",
		"art": "GAPILE",
		"house_hex": "#57a8ff",
		"hp": 950.0,
		"scale": 5.4,
		"radius": 2.8,
		"height": 4.2,
		"is_spawner": true,
		"is_core": false,
		"power_delta": -20,
		"spawn_interval": 16.0,
		"spawn_pool": ["E1", "DOG", "GGI"],
		"max_spawned_alive": 5,
		"can_attack": false,
		"scrap_reward": 180,
		"score": 500,
	},
	"ENEMY_WARFACTORY": {
		"id": "ENEMY_WARFACTORY",
		"name": "盟军前进战车场",
		"art": "GAWEAP",
		"house_hex": "#57a8ff",
		"hp": 1400.0,
		"scale": 6.6,
		"radius": 3.5,
		"height": 4.8,
		"is_spawner": true,
		"is_core": false,
		"power_delta": -25,
		"spawn_interval": 23.0,
		"spawn_pool": ["FV", "MTNK"],
		"max_spawned_alive": 3,
		"can_attack": false,
		"scrap_reward": 260,
		"score": 750,
	},
	"ENEMY_PILLBOX": {
		"id": "ENEMY_PILLBOX",
		"name": "盟军机枪碉堡",
		"art": "GAPILL",
		"house_hex": "#57a8ff",
		"hp": 550.0,
		"scale": 3.4,
		"radius": 1.8,
		"height": 2.4,
		"is_spawner": false,
		"power_delta": 0,
		"requires_power": false,
		"can_attack": true,
		"attack_range": 25.0,
		"fire_interval": 0.48,
		"damage": 8.0,
		"attack_style": "mg_turret",
		"warhead": "SA",
		"sfx_fire": "PillboxAttack",
		"scrap_reward": 120,
		"score": 320,
	},
	"ENEMY_CONYARD": {
		"id": "ENEMY_CONYARD",
		"name": "盟军主基地建造厂",
		"art": "GACNST",
		"house_hex": "#57a8ff",
		"armor": "concrete",
		"hp": 3200.0,
		"scale": 9.0,
		"radius": 4.8,
		"height": 5.8,
		"is_spawner": false,
		"is_core": true,
		"power_delta": 40,
		"can_attack": false,
		"scrap_reward": 450,
		"score": 1600,
	},
	"ENEMY_POWER": {
		"id": "ENEMY_POWER",
		"name": "盟军发电厂",
		"art": "GAPOWR",
		"house_hex": "#57a8ff",
		"armor": "wood",
		"hp": 720.0,
		"scale": 5.2,
		"radius": 2.7,
		"height": 4.0,
		"is_spawner": false,
		"is_core": false,
		"power_delta": 120,
		"can_attack": false,
		"scrap_reward": 160,
		"score": 380,
	},
	"ENEMY_PRISM": {
		"id": "ENEMY_PRISM",
		"name": "盟军光谱塔",
		"art": "GAPRISM",
		"house_hex": "#57a8ff",
		"armor": "steel",
		"hp": 920.0,
		"scale": 4.2,
		"radius": 2.1,
		"height": 5.6,
		"is_spawner": false,
		"is_core": false,
		"power_delta": -70,
		"requires_power": true,
		"can_attack": true,
		"attack_range": 42.0,
		"fire_interval": 2.45,
		"damage": 32.0,
		"attack_style": "prism_tower",
		"warhead": "CometWH",
		"sfx_fire": "PrismTowerAttack",
		"scrap_reward": 210,
		"score": 520,
	},
	"ENEMY_REFINERY": {
		"id": "ENEMY_REFINERY",
		"name": "盟军矿石精炼厂",
		"art": "GAREFN",
		"house_hex": "#57a8ff",
		"armor": "wood",
		"hp": 1250.0,
		"scale": 7.6,
		"radius": 4.0,
		"height": 4.6,
		"is_spawner": false,
		"is_core": false,
		"power_delta": -20,
		"can_attack": false,
		"scrap_reward": 320,
		"score": 650,
	},
	"ENEMY_AIRFIELD": {
		"id": "ENEMY_AIRFIELD",
		"name": "盟军空军指挥部",
		"art": "GAAIRC",
		"house_hex": "#57a8ff",
		"armor": "steel",
		"hp": 1550.0,
		"scale": 8.0,
		"radius": 4.2,
		"height": 4.8,
		"is_spawner": true,
		"is_core": true,
		"power_delta": -30,
		"spawn_interval": 24.0,
		"spawn_pool": ["JUMPJET"],
		"max_spawned_alive": 4,
		"can_attack": false,
		"scrap_reward": 300,
		"score": 820,
	},
}

## 玩家战地建造与增援目录（数字键 [1~3] 防御塔 / [8] 磁能反应炉 / [4~7] 增援，消耗局内战地补给，不扣局外货币）
const PLAYER_BUILDABLES: Array = [
	{
		"key": 1,
		"id": "SENTRY",
		"category": "tower",
		"name": "哨戒炮",
		"short": "[1]哨戒炮",
		"cost": 120,
		"max_active": 4,
		"power_delta": -25,
		"art": "NALASR",
		"turret_art": "NALASR_turret",
		"armor": "steel",
		"warhead": "SA",
		"hp": 420.0,
		"range": 27.0,
		"fire_interval": 0.34,
		"damage": 20.0,
		"anti_air": false,
		"anti_ground": true,
		"attack_style": "mg_turret",
		"sfx_fire": "SentryGunAttack",
		"desc": "自动机枪防御塔（轻武器 · 耗电 25），高速曳光克制地面步兵与军犬，对重坦衰减",
	},
	{
		"key": 2,
		"id": "FLAK_TOWER",
		"category": "tower",
		"name": "防空炮",
		"short": "[2]防空炮",
		"cost": 150,
		"max_active": 3,
		"power_delta": -50,
		"art": "NAFLAK",
		"turret_art": "NAFLAK_turret",
		"armor": "steel",
		"warhead": "FlakWH",
		"hp": 460.0,
		"range": 42.0,
		"fire_interval": 0.52,
		"damage": 32.0,
		"air_damage_mult": 1.85,
		"anti_air": true,
		"anti_ground": false,
		"attack_style": "flak",
		"sfx_fire": "FlakCannonAttack",
		"desc": "纯对空高射防空炮塔（防空破片 · 耗电 50），仅锁定空中目标，黑烟空爆强克火箭飞行兵，不可攻击地面目标",
	},
	{
		"key": 3,
		"id": "TESLA_COIL",
		"category": "tower",
		"name": "磁暴线圈",
		"short": "[3]磁暴塔",
		"cost": 260,
		"max_active": 2,
		"power_delta": -75,
		"art": "TESLA",
		"turret_art": "",
		"armor": "steel",
		"warhead": "Electric",
		"hp": 580.0,
		"range": 29.0,
		"fire_interval": 1.35,
		"damage": 130.0,
		"anti_air": false,
		"anti_ground": true,
		"attack_style": "tesla",
		"sfx_fire": "TeslaCoilAttack",
		"desc": "高压锯齿闪电塔（高压磁暴 · 耗电 75），专克灰熊/光棱重甲载具与重装步兵",
	},
	{
		"key": 8,
		"id": "POWER_PLANT",
		"category": "power",
		"name": "磁能反应炉",
		"short": "[8]电厂",
		"cost": 140,
		"max_active": 3,
		"power_delta": 150,
		"art": "NAPOWR",
		"turret_art": "",
		"armor": "steel",
		"warhead": "SA",
		"hp": 650.0,
		"range": 0.0,
		"fire_interval": 99.0,
		"damage": 0.0,
		"anti_air": false,
		"anti_ground": false,
		"attack_style": "none",
		"sfx_fire": "",
		"desc": "苏联磁能反应炉（供电 +150），扩充本关电网容量以部署更多防御塔",
	},
	{
		"key": 4,
		"id": "ALLY_E2",
		"category": "unit",
		"unit_kind": "E2",
		"name": "动员兵",
		"short": "[4]动员兵",
		"cost": 80,
		"max_active": 8,
		"desc": "增援红军动员兵，协同推进与正面火力掩护",
	},
	{
		"key": 5,
		"id": "ALLY_FLAKT",
		"category": "unit",
		"unit_kind": "FLAKT",
		"name": "防空步兵",
		"short": "[5]防空兵",
		"cost": 110,
		"max_active": 6,
		"desc": "防空专精步兵，高射黑烟空爆压制火箭飞行兵",
	},
	{
		"key": 6,
		"id": "ALLY_SHK",
		"category": "unit",
		"unit_kind": "SHK",
		"name": "磁暴步兵",
		"short": "[6]磁暴兵",
		"cost": 160,
		"max_active": 4,
		"desc": "重甲电弧步兵，发射高压蓝白闪电撕裂敌方装甲",
	},
	{
		"key": 7,
		"id": "ALLY_HTNK",
		"category": "unit",
		"unit_kind": "HTNK",
		"name": "犀牛坦克",
		"short": "[7]犀牛坦克",
		"cost": 280,
		"max_active": 2,
		"desc": "苏联主力重坦，厚甲扛线与120mm炽热穿甲重炮",
	},
	{
		"key": 9,
		"id": "ALLY_TTNK",
		"category": "unit",
		"unit_kind": "TTNK",
		"name": "磁暴坦克",
		"short": "[9]磁暴坦克",
		"cost": 340,
		"max_active": 2,
		"desc": "RA2 原版苏联磁暴坦克，机动突击并瞬发高压磁暴电弧撕裂重甲",
	},
]

static func structure_spec(kind: String) -> Dictionary:
	return ENEMY_STRUCTURES.get(kind, ENEMY_STRUCTURES["ENEMY_BARRACKS"])

static func buildable_by_key(key_num: int) -> Dictionary:
	for b in PLAYER_BUILDABLES:
		if int(b.get("key", 0)) == key_num:
			return b
	return {}

static func buildable_by_id(bid: String) -> Dictionary:
	for b in PLAYER_BUILDABLES:
		if str(b.get("id", "")) == bid:
			return b
	return {}

## 判断某战地建造项在指定难度下是否被禁用（最高难度「绝境」禁止建造防御塔）
static func is_buildable_disabled_in_difficulty(b: Dictionary, diff_data: Dictionary) -> bool:
	if b.is_empty():
		return false
	return str(b.get("category", "")) == "tower" and bool(diff_data.get("disable_defense_towers", false))

## 计算战地建造/召唤项在当前难度与幕次下的实际场上上限（单一事实源）
## - 最高难度禁建防御塔返回 0；
## - 最高难度召唤单位上限按 summon_cap_mult（0.30，即削减 70%）四舍五入缩放并保底 1 个编额。
static func effective_buildable_max(b: Dictionary, diff_data: Dictionary = {}, zone_data: Dictionary = {}) -> int:
	if b.is_empty():
		return 0
	if is_buildable_disabled_in_difficulty(b, diff_data):
		return 0
	var base_max := int(b.get("max_active", 3))
	var zmode := str(zone_data.get("mode", ""))
	if zmode == "skirmish_assault" or zmode == "boss_arena":
		var mode_cfg: Dictionary = zone_data.get("boss_arena", {}) if zmode == "boss_arena" else zone_data.get("skirmish_ai", {})
		var bid := str(b.get("id", ""))
		if bid == "ALLY_HTNK":
			base_max = maxi(base_max, int(mode_cfg.get("tank_cap_override", 4)))
		elif bid == "ALLY_TTNK":
			base_max = maxi(base_max, int(mode_cfg.get("ttnk_cap_override", 3)))
	if str(b.get("category", "")) == "unit":
		var cap_mult := float(diff_data.get("summon_cap_mult", 1.0))
		if cap_mult <= 0.0:
			return 0
		if cap_mult < 0.999:
			return maxi(1, roundi(float(base_max) * cap_mult))
	return base_max

static func hero(hero_id: String) -> Dictionary:
	for entry in HEROES:
		if str(entry.get("id", "")) == hero_id:
			return entry
	return HEROES[0]

static func has_playable_hero(hero_id: String) -> bool:
	for entry in HEROES:
		if str(entry.get("id", "")) == hero_id:
			return bool(entry.get("playable", false))
	return false

static func chapter(chapter_id: String) -> Dictionary:
	if CHAPTERS.has(chapter_id):
		return CHAPTERS[chapter_id]
	return CHAPTERS[DEFAULT_CHAPTER_ID]

static func hero_chapters(hero_id: String) -> Array:
	var h := hero(hero_id)
	var out: Array = []
	for cid in h.get("chapters", []):
		if CHAPTERS.has(cid):
			out.append(CHAPTERS[cid])
	return out

static func unlock_diamonds(hero_id: String) -> int:
	return int(hero(hero_id).get("unlock_diamonds", DEFAULT_UNLOCK_DIAMONDS))

static func upgrade_track(track_id: String) -> Dictionary:
	for t in UPGRADE_TRACKS:
		if str(t.get("id", "")) == track_id:
			return t
	return {}

static func upgrade_cost(track_id: String, current_level: int) -> Dictionary:
	var t := upgrade_track(track_id)
	var costs: Array = t.get("costs", [])
	if current_level < 0 or current_level >= costs.size():
		return {}
	return costs[current_level]

static func hero_weapons(hero_id: String) -> Array:
	if HERO_WEAPONS.has(hero_id):
		return HERO_WEAPONS[hero_id]
	return HERO_WEAPONS.get(DEFAULT_HERO_ID, [])

static func weapon_spec(hero_id: String, weapon_id: String) -> Dictionary:
	var list := hero_weapons(hero_id)
	for w_raw in list:
		var w: Dictionary = w_raw
		if str(w.get("id", "")) == weapon_id:
			return w
	return list[0] if not list.is_empty() else {}

static func weapon_mod_track(mod_id: String) -> Dictionary:
	for m_raw in WEAPON_MOD_TRACKS:
		var m: Dictionary = m_raw
		if str(m.get("id", "")) == mod_id:
			return m
	return {}

static func weapon_mod_cost(mod_id: String, current_level: int) -> Dictionary:
	var m := weapon_mod_track(mod_id)
	var costs: Array = m.get("costs", [])
	if current_level < 0 or current_level >= costs.size():
		return {}
	return costs[current_level]

static func archetype(kind: String) -> Dictionary:
	return ENEMY_ARCHETYPES.get(kind, ENEMY_ARCHETYPES["E1"])

static func compute_rank(won: bool, radio_ratio: float, collectibles_found: int, total_collectibles: int, elapsed_sec: float) -> String:
	if not won:
		return "D"
	var pts := 0
	if radio_ratio >= 0.75:
		pts += 2
	elif radio_ratio >= 0.4:
		pts += 1
	if collectibles_found >= total_collectibles and total_collectibles > 0:
		pts += 2
	elif collectibles_found >= 1:
		pts += 1
	if elapsed_sec <= 390.0:
		pts += 2
	elif elapsed_sec <= 540.0:
		pts += 1
	if pts >= 5:
		return "S"
	if pts >= 3:
		return "A"
	if pts >= 2:
		return "B"
	return "C"

static func difficulty(diff_id: String) -> Dictionary:
	for d in DIFFICULTIES:
		if str(d.get("id", "")) == diff_id:
			return d
	return DIFFICULTIES[0]

static func difficulty_index(diff_id: String) -> int:
	for i in DIFFICULTIES.size():
		if str(DIFFICULTIES[i].get("id", "")) == diff_id:
			return i
	return 0

## 返回当前难度及所有更低难度的 ID 列表（按从低到高排序），用于「通关高难度自动解锁并领取低难度首通」
static func difficulties_up_to(diff_id: String) -> Array:
	var idx := difficulty_index(diff_id)
	var out: Array = []
	for i in range(0, idx + 1):
		out.append(str(DIFFICULTIES[i].get("id", "")))
	return out

static func garden_scene(scene_id: String) -> Dictionary:
	for s in GARDEN_SCENES:
		if str(s.get("id", "")) == scene_id:
			return s
	return GARDEN_SCENES[0]

## 单个章节在指定难度下的首次通关奖励（单一事实源，大厅预览与战后结算共用）
static func difficulty_first_clear_reward(chapter_id: String, difficulty_id: String = DEFAULT_DIFFICULTY_ID) -> Dictionary:
	var ch := chapter(chapter_id)
	var diff := difficulty(difficulty_id)
	var diff_id := str(diff.get("id", DEFAULT_DIFFICULTY_ID))
	var diff_mult := float(diff.get("reward_mult", 1.0))
	var overrides = ch.get("first_clear_rewards_by_difficulty", {})
	if overrides is Dictionary and (overrides as Dictionary).has(diff_id):
		var ov: Dictionary = (overrides as Dictionary)[diff_id]
		return {
			"credits": int(ov.get("credits", 0)),
			"cores": int(ov.get("cores", 0)),
			"difficulty_mult": diff_mult,
		}
	var base: Dictionary = ch.get("first_clear_bonus", {"credits": 2400, "cores": 80})
	return {
		"credits": roundi(float(base.get("credits", 2400)) * diff_mult),
		"cores": roundi(float(base.get("cores", 80)) * diff_mult),
		"difficulty_mult": diff_mult,
	}

## 多难度连带首通结算：通关高难度时，自动解锁并一并发放所有尚未领取的同级与低难度首通奖励；重复通关或失败发 0。
static func compute_multi_difficulty_rewards(chapter_id: String, won: bool, difficulty_id: String, already_cleared_diffs: Array) -> Dictionary:
	var diff := difficulty(difficulty_id)
	var target_id := str(diff.get("id", DEFAULT_DIFFICULTY_ID))
	var diff_mult := float(diff.get("reward_mult", 1.0))
	var claimed_ids: Array = []
	var bonus_lower_ids: Array = []
	var claimed_names: Array = []
	var bonus_lower_names: Array = []
	var per_difficulty: Array = []
	var total_credits := 0
	var total_cores := 0
	if won:
		for did_raw in difficulties_up_to(target_id):
			var did := str(did_raw)
			if already_cleared_diffs.has(did):
				continue
			var d_info := difficulty(did)
			var d_name := str(d_info.get("name", did))
			var fc := difficulty_first_clear_reward(chapter_id, did)
			var cr := int(fc.get("credits", 0))
			var co := int(fc.get("cores", 0))
			total_credits += cr
			total_cores += co
			claimed_ids.append(did)
			claimed_names.append(d_name)
			if did != target_id:
				bonus_lower_ids.append(did)
				bonus_lower_names.append(d_name)
			per_difficulty.append({"id": did, "name": d_name, "credits": cr, "cores": co})
	return {
		"credits": total_credits,
		"cores": total_cores,
		"difficulty_mult": diff_mult,
		"first_clear": won and not claimed_ids.is_empty(),
		"first_credits": total_credits,
		"first_cores": total_cores,
		"claimed_difficulties": claimed_ids,
		"bonus_lower_difficulties": bonus_lower_ids,
		"claimed_difficulty_names": claimed_names,
		"bonus_lower_names": bonus_lower_names,
		"per_difficulty": per_difficulty,
	}

## 战后结算收益：每个难度仅首次通关发放一次独立首通军需券与战略核心，重复通关及失败不发放货币奖励。
static func compute_rewards(chapter_id: String, won: bool, _rank: String, _kills: int, _collectibles_found: int, _waves_cleared: int, is_first_clear: bool, difficulty_id: String = DEFAULT_DIFFICULTY_ID) -> Dictionary:
	var fc := difficulty_first_clear_reward(chapter_id, difficulty_id)
	var diff_mult := float(fc.get("difficulty_mult", 1.0))
	var credits := 0
	var cores := 0
	var first_credits := 0
	var first_cores := 0
	if won and is_first_clear:
		first_credits = int(fc.get("credits", 0))
		first_cores = int(fc.get("cores", 0))
		credits = first_credits
		cores = first_cores
	return {
		"credits": credits,
		"cores": cores,
		"difficulty_mult": diff_mult,
		"first_clear": won and is_first_clear,
		"first_credits": first_credits,
		"first_cores": first_cores,
	}
