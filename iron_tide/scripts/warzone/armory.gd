extends RefCounted
## 《铁潮：战区指挥》V4 战局外「军工改造局」与「战区战略指令 / Buff」完整目录：
## 1) 3 套开局战略学说（闪电装甲 / 钢铁洪流 / 重工要塞），随时切换
## 2) 全部 13 类战区建筑专属 2 选 1 改造方案（战略大地图特效 + RTS 实战特效）
## 3) 全部 34 种作战单位（含盟苏陆空海主力 + 8 种特色蓝图）前线/中坚/后排站位与专属改造特技
## 4) 6 大战区战略指令与战场 Buff（含超时空转移、铁幕护盾、空降伞兵、轨道轰炸、战地超频、间谍断电）

const DOCTRINE_ORDER := ["swarm", "blitz", "fortress"]

const DOCTRINES := {
	"swarm": {
		"id": "swarm",
		"name": "钢铁洪流学说",
		"tag": "50~60单位大军团",
		"color": "#f97316",
		"desc": "主打超大规模机械化人海/车海平推：开局主力额外 +6 编队、全军总运力 +18、步兵与主战坦克招募 -18%、批量征兵更爽快！",
		"mods": {
			"start_extra_units": 6,
			"capacity_bonus": 18,
			"basic_recruit_discount": 0.18,
			"start_funds_bonus": 200
		}
	},
	"blitz": {
		"id": "blitz",
		"name": "闪电超时空学说",
		"tag": "跨格穿插 · 切后排",
		"color": "#38bdf8",
		"desc": "主打 40 分钟极速突击：开局多配 1 辆机动 MCV、全军跨格行军 +1 格、开局直接解锁「超时空转移」并附赠 +2 初始战略能量！",
		"mods": {
			"extra_start_mcv": 1,
			"march_range_bonus": 1,
			"unlock_chrono_early": true,
			"start_energy_bonus": 2
		}
	},
	"fortress": {
		"id": "fortress",
		"name": "重工超武学说",
		"tag": "高科压制 · 轨道洗地",
		"color": "#a855f7",
		"desc": "主打后排火力与超武碾压：开局资金 +$700、霜港总指挥部开局自带「空指部/雷达」、全战略指令冷却 -1 回合、远程单位攻击 +15%！",
		"mods": {
			"start_funds_bonus": 700,
			"hq_start_radar": true,
			"power_cd_reduction": 1,
			"rear_attack_mult": 0.15
		}
	}
}

## 全部 13 类基地建筑的 2 选 1 战局外专属改装方案（每建筑 2 条截然不同的策略分支）
const BUILDING_MODS := {
	"refinery": [
		{
			"id": "ref_centrifuge", "facility": "refinery", "branch": "A",
			"currency": "credits", "cost": 160,
			"name": "富矿离心提纯",
			"desc": "采矿车每回合创收 +25%，每座精炼厂额外提供 +1 回合战略能量回复（上限+2）。",
			"effects": {"harvester_mult": 0.25, "energy_regen_bonus": 1}
		},
		{
			"id": "ref_armed_harv", "facility": "refinery", "branch": "B",
			"currency": "cores", "cost": 16,
			"name": "武装矿车护航",
			"desc": "RTS 中我方采矿车最大生命 +60%；矿区遭敌袭时矿场自动协助提供 +25 守备战力。",
			"effects": {"rts_harv_hp_mult": 0.60, "mine_defense_power": 25.0}
		}
	],
	"war_factory": [
		{
			"id": "wf_assembly", "facility": "war_factory", "branch": "A",
			"currency": "credits", "cost": 180,
			"name": "集群流水线总装",
			"desc": "使用批量征兵（×3/×5）时享额外 12% 折扣；基地单回合运力承载 +4。",
			"effects": {"batch_recruit_discount": 0.12, "per_wf_capacity": 4}
		},
		{
			"id": "wf_composite", "facility": "war_factory", "branch": "B",
			"currency": "cores", "cost": 22,
			"name": "出厂复合装甲",
			"desc": "由战车工厂出厂的所有装甲载具最大生命 +15%，且自带 1 级老兵经验起手。",
			"effects": {"vehicle_hp_mult": 0.15, "vehicle_start_rank": 1}
		}
	],
	"barracks": [
		{
			"id": "bar_horde", "facility": "barracks", "branch": "A",
			"currency": "cores", "cost": 18,
			"name": "动员人海编制",
			"desc": "步兵系单位招募造价 -25%，且全军步兵仅占 0.5 编制运力（轻松拉满 60 单位大军！）。",
			"effects": {"infantry_cost_discount": 0.25, "half_infantry_cap": true}
		},
		{
			"id": "bar_commando", "facility": "barracks", "branch": "B",
			"currency": "credits", "cost": 170,
			"name": "特种突击教导队",
			"desc": "所有步兵系单位攻击 +22%，RTS 中对敌方军营与大本营伤害 +30%。",
			"effects": {"infantry_atk_mult": 0.22, "infantry_vs_building_mult": 0.30}
		}
	],
	"shipyard": [
		{
			"id": "sy_drydock", "facility": "shipyard", "branch": "A",
			"currency": "credits", "cost": 190,
			"name": "远洋联合干船坞",
			"desc": "造船厂建造范围额外 +1 跳，所有海军舰船招募造价 -15%。",
			"effects": {"shipyard_range_bonus": 1, "naval_cost_discount": 0.15}
		},
		{
			"id": "sy_bombard", "facility": "shipyard", "branch": "B",
			"currency": "cores", "cost": 22,
			"name": "舰炮岸轰火力支援",
			"desc": "所有海军舰船攻击 +20%，对抗敌方军营、副大本营与总司令部战力额外 +25%。",
			"effects": {"naval_atk_mult": 0.20, "naval_vs_base_mult": 0.25}
		}
	],
	"repair_bay": [
		{
			"id": "rep_nano", "facility": "repair_bay", "branch": "A",
			"currency": "credits", "cost": 160,
			"name": "纳米全自动大修",
			"desc": "维修厂辐射范围 +1 跳，回合末自动修复耐久提升至 60%。",
			"effects": {"repair_range_bonus": 1, "repair_heal_extra": 0.25}
		},
		{
			"id": "rep_salvage", "facility": "repair_bay", "branch": "B",
			"currency": "cores", "cost": 20,
			"name": "战地废铁回收厂",
			"desc": "每场战斗每击毁 1 支敌军编队，战后立刻额外回收 +$65 战区军费！",
			"effects": {"kill_bounty_per_unit": 65}
		}
	],
	"defense": [
		{
			"id": "def_grid", "facility": "defense", "branch": "A",
			"currency": "credits", "cost": 180,
			"name": "联锁四塔防线",
			"desc": "标准防塔阵在 RTS 中部署数量由 2 座增至 4 座，大地图守军战力额外 +15%。",
			"effects": {"defense_tower_extra": 2, "defense_extra_mult": 0.15}
		},
		{
			"id": "def_artillery", "facility": "defense", "branch": "B",
			"currency": "cores", "cost": 24,
			"name": "远程要塞炮击网",
			"desc": "每回合结束时，建有防塔阵的己方节点自动炮击相邻 1 跳敌军（削弱 12% 耐久）。",
			"effects": {"auto_bombard_adjacent": true}
		}
	],
	"radar": [
		{
			"id": "rad_holo", "facility": "radar", "branch": "A",
			"currency": "credits", "cost": 190,
			"name": "低轨全息扫描",
			"desc": "空指部/雷达实时视野 +2 跳，战略指令「空降伞兵」冷却 -1 回合且多降 1 编队。",
			"effects": {"radar_vision_bonus": 2, "airborne_extra_unit": 1}
		},
		{
			"id": "rad_ew", "facility": "radar", "branch": "B",
			"currency": "cores", "cost": 22,
			"name": "电子战火控引导",
			"desc": "建有空指部/雷达时全战区我方所有军团攻击 +12%（全局生效），后排远程单位火力再 +10%。",
			"effects": {"radar_aura_atk": 0.12, "rear_attack_mult": 0.10}
		}
	],
	"tech_lab": [
		{
			"id": "lab_blueprint", "facility": "tech_lab", "branch": "A",
			"currency": "cores", "cost": 26,
			"name": "黑科技蓝图解析",
			"desc": "建有作战实验室后，每 3 回合自动破译解锁 1 张未获得的特色兵种蓝图！",
			"effects": {"auto_blueprint_interval": 3}
		},
		{
			"id": "lab_overload", "facility": "tech_lab", "branch": "B",
			"currency": "credits", "cost": 260,
			"name": "高能过载核心",
			"desc": "高科重装与英雄（光棱/天启/基洛夫/磁能/谭雅/鲍里斯/未来系）攻击 +18%。",
			"effects": {"hightech_atk_mult": 0.18}
		}
	],
	"power_plant": [
		{
			"id": "pow_grid", "facility": "power_plant", "branch": "A",
			"currency": "cores", "cost": 16,
			"name": "超导冗余电网",
			"desc": "每座发电厂为战区提供 +1 最大战略指令能量，RTS 我方防御建筑最大生命 +25%。",
			"effects": {"energy_max_per_power": 1, "rts_defense_hp_mult": 0.25}
		},
		{
			"id": "pow_dividend", "facility": "power_plant", "branch": "B",
			"currency": "credits", "cost": 150,
			"name": "工业电网补贴",
			"desc": "每座发电厂每回合领地税收由 +$40 提升至 +$130，且本节点设施造价 -15%。",
			"effects": {"power_extra_tax": 90, "local_fac_discount": 0.15}
		}
	],
	"ore_purifier": [
		{
			"id": "pur_interest", "facility": "ore_purifier", "branch": "A",
			"currency": "cores", "cost": 28,
			"name": "战时国债红利",
			"desc": "建有精炼器/工业厂时，每回合末按国库现金发放 8% 利息（封顶 +$650/回）。",
			"effects": {"treasury_interest_rate": 0.08}
		},
		{
			"id": "pur_heavy_line", "facility": "ore_purifier", "branch": "B",
			"currency": "credits", "cost": 240,
			"name": "重工量产补贴",
			"desc": "重装单位造价再降 18%，RTS 战场余款回流率额外 +10%。",
			"effects": {"heavy_cost_discount": 0.18, "rts_refund_extra": 0.10}
		}
	],
	"spy_clone": [
		{
			"id": "spy_net", "facility": "spy_clone", "branch": "A",
			"currency": "cores", "cost": 24,
			"name": "全境卫星情报网",
			"desc": "建成即永久揭示敌方全部「重装副大本营」与「前线军营」位置，间谍断电冷却 -1。",
			"effects": {"reveal_enemy_bases": true, "spy_cd_reduction": 1}
		},
		{
			"id": "spy_double_clone", "facility": "spy_clone", "branch": "B",
			"currency": "cores", "cost": 26,
			"name": "双倍克隆培养仓",
			"desc": "每次招募步兵或英雄单位时，有 35% 概率额外获赠 1 编队同类部队！",
			"effects": {"clone_bonus_chance": 0.35}
		}
	],
	"tactical_sw": [
		{
			"id": "tsw_chrono", "facility": "tactical_sw", "branch": "A",
			"currency": "cores", "cost": 30,
			"name": "超时空奇袭矩阵",
			"desc": "「超时空转移」冷却降至 2 回合且无军费消耗，突袭开战后全军首 25 秒火力 +28%！",
			"effects": {"chrono_cd_reduction": 1, "chrono_free": true, "chrono_atk_extra": 0.08}
		},
		{
			"id": "tsw_iron", "facility": "tactical_sw", "branch": "B",
			"currency": "cores", "cost": 30,
			"name": "铁幕堡垒协议",
			"desc": "「铁幕护盾」持续延长至 3 回合，战术超武覆盖区内所有己方军团自动战损 -20%。",
			"effects": {"iron_duration_bonus": 1, "tsw_damage_reduce": 0.20}
		}
	],
	"super_weapon": [
		{
			"id": "sw_orbital", "facility": "super_weapon", "branch": "A",
			"currency": "cores", "cost": 34,
			"name": "天基毁灭充能",
			"desc": "「轨道超武打击」削弱敌军耐久由 35% 升至 52%，并可直接夷平目标敌方前线军营！",
			"effects": {"orbital_dmg_bonus": 0.17, "orbital_raze_camp": true}
		},
		{
			"id": "sw_deterrence", "facility": "super_weapon", "branch": "B",
			"currency": "credits", "cost": 340,
			"name": "全球战略威慑网",
			"desc": "建成终极超武后，全图我方单位无视距离获得 +12% 攻击与 +10% 生命！",
			"effects": {"global_sw_atk": 0.12, "global_sw_hp": 0.10}
		}
	]
}

## 全部 34 种兵种的站位分层（front 前线 / mid 中坚 / rear 后排）与战局外专属改造特技
const UNIT_PROFILES := {
	# === 盟军主线 ===
	"E1": {
		"line": "front", "currency": "credits", "cost": 110,
		"mod_name": "沙袋筑垒连",
		"mod_desc": "军团含 ≥4 队步兵时全队自动获得 +15% 减伤；RTS 步兵生命 +25%、火力 +15%。",
		"effects": {"rts_hp": 0.25, "rts_atk": 0.15, "auto_power": 0.16, "infantry_wall": true}
	},
	"GGI": {
		"line": "front", "currency": "credits", "cost": 130,
		"mod_name": "要塞破甲火箭",
		"mod_desc": "对敌方重装、军营与大本营伤害 +28%；RTS 攻击 +18%。",
		"effects": {"rts_atk": 0.18, "vs_base": 0.28, "auto_power": 0.16}
	},
	"FV": {
		"line": "mid", "currency": "credits", "cost": 140,
		"mod_name": "野战抢修车组",
		"mod_desc": "军团含步兵车时战后自动回血 +12%；RTS 移速 +18%、攻击 +12%。",
		"effects": {"rts_speed": 0.18, "rts_atk": 0.12, "post_battle_heal": 0.12}
	},
	"MTNK": {
		"line": "front", "currency": "credits", "cost": 160,
		"mod_name": "楔形装甲前锋",
		"mod_desc": "作为前线坦克吸收首轮伤害（后排减损 20%）；RTS 最大生命 +22%。",
		"effects": {"rts_hp": 0.22, "front_shield": 0.20, "auto_power": 0.14}
	},
	"JUMPJET": {
		"line": "mid", "currency": "cores", "cost": 16,
		"mod_name": "高空侦察猎鹰",
		"mod_desc": "所在军团大地图实时视野 +1 跳；RTS 移速 +18%、火力 +15%。",
		"effects": {"legion_vision_bonus": 1, "rts_speed": 0.18, "rts_atk": 0.15}
	},
	"MGTK": {
		"line": "rear", "currency": "cores", "cost": 20,
		"mod_name": "全息光学伏击",
		"mod_desc": "山地隘口/野区作战全军火力 +20%；RTS 火力 +22%。",
		"effects": {"wild_terrain_bonus": 0.20, "rts_atk": 0.22, "auto_power": 0.18}
	},
	"SREF": {
		"line": "rear", "currency": "cores", "cost": 26,
		"mod_name": "连锁光棱折射",
		"mod_desc": "后排攻城核心：攻打敌方军营/副基/司令部战力 +28%；RTS 火力 +18%。",
		"effects": {"vs_base": 0.28, "rts_atk": 0.18, "auto_power": 0.18}
	},
	"CLEG": {
		"line": "rear", "currency": "cores", "cost": 24,
		"mod_name": "时空信标锚点",
		"mod_desc": "所在军团发动「超时空转移」免军费；RTS 移速 +20%、火力 +20%。",
		"effects": {"chrono_anchor": true, "rts_speed": 0.20, "rts_atk": 0.20}
	},
	"TANY": {
		"line": "mid", "currency": "cores", "cost": 28,
		"mod_name": "C4 斩首爆破手",
		"mod_desc": "攻破敌方军营/副大本营/司令部额外掠夺 +$320，RTS 对建筑伤害 +45%、生命 +25%！",
		"effects": {"vs_base": 0.45, "base_loot_bonus": 320, "rts_hp": 0.25, "rts_atk": 0.20}
	},
	"DEST": {
		"line": "front", "currency": "credits", "cost": 160,
		"mod_name": "双联 155mm 舰炮",
		"mod_desc": "盟军主力驱逐舰：RTS 火力 +18%、最大生命 +20%，大地图战力 +16%。",
		"effects": {"rts_atk": 0.18, "rts_hp": 0.20, "auto_power": 0.16}
	},
	"AEGIS": {
		"line": "mid", "currency": "credits", "cost": 180,
		"mod_name": "神盾联锁防空阵",
		"mod_desc": "远程舰队防空核心：RTS 火力 +20%、生命 +18%，大地图防空与阵地战力 +18%。",
		"effects": {"rts_atk": 0.20, "rts_hp": 0.18, "auto_power": 0.18}
	},
	"CARRIER": {
		"line": "rear", "currency": "cores", "cost": 28,
		"mod_name": "超视距舰载机联队",
		"mod_desc": "盟军海上决战核心：攻打敌方军营/副大本营/司令部战力 +35%，RTS 火力 +22%、生命 +18%！",
		"effects": {"vs_base": 0.35, "rts_atk": 0.22, "rts_hp": 0.18, "auto_power": 0.22}
	},

	# === 苏俄主线 ===
	"E2": {
		"line": "front", "currency": "credits", "cost": 110,
		"mod_name": "乌拉冲锋人海",
		"mod_desc": "军团含 ≥4 队步兵时全队自动获得 +15% 减伤；RTS 生命 +25%、移速 +15%。",
		"effects": {"rts_hp": 0.25, "rts_speed": 0.15, "auto_power": 0.16, "infantry_wall": true}
	},
	"FLAKT": {
		"line": "front", "currency": "credits", "cost": 130,
		"mod_name": "重型高爆破片",
		"mod_desc": "对敌方防塔、军营与空军伤害 +26%；RTS 攻击 +18%。",
		"effects": {"rts_atk": 0.18, "vs_base": 0.26, "auto_power": 0.16}
	},
	"DRON": {
		"line": "front", "currency": "credits", "cost": 140,
		"mod_name": "钨钢穿甲螯爪",
		"mod_desc": "专门撕裂敌方装甲前排，自动结算额外杀伤 +25%；RTS 移速 +25%、生命 +30%。",
		"effects": {"rts_speed": 0.25, "rts_hp": 0.30, "auto_power": 0.24}
	},
	"HTK": {
		"line": "mid", "currency": "credits", "cost": 140,
		"mod_name": "战地履带补给车",
		"mod_desc": "军团含防空履带车时战后自动回血 +12%；RTS 生命 +20%、火力 +12%。",
		"effects": {"rts_hp": 0.20, "rts_atk": 0.12, "post_battle_heal": 0.12}
	},
	"HTNK": {
		"line": "front", "currency": "credits", "cost": 160,
		"mod_name": "重型反应装甲",
		"mod_desc": "钢铁前锋阵：吸收敌方首轮火力（后排减损 20%）；RTS 最大生命 +24%。",
		"effects": {"rts_hp": 0.24, "front_shield": 0.20, "auto_power": 0.15}
	},
	"V3": {
		"line": "rear", "currency": "cores", "cost": 22,
		"mod_name": "超视距齐射洗地",
		"mod_desc": "后排战略炮兵：开战前自动炮击削弱敌防塔 25% 血量；RTS 攻城火力 +32%！",
		"effects": {"prebattle_tower_chip": 0.25, "vs_base": 0.32, "rts_atk": 0.18}
	},
	"SCHP": {
		"line": "mid", "currency": "credits", "cost": 190,
		"mod_name": "低空火箭巢齐射",
		"mod_desc": "空地压制：大地图战力 +20%，RTS 攻击 +20%、移速 +15%。",
		"effects": {"rts_atk": 0.20, "rts_speed": 0.15, "auto_power": 0.20}
	},
	"TTNK": {
		"line": "mid", "currency": "cores", "cost": 22,
		"mod_name": "过载磁暴破盾",
		"mod_desc": "瓦解敌方防御塔与未来公司护盾：对白军与要塞伤害 +28%；RTS 攻击 +18%。",
		"effects": {"vs_base": 0.28, "rts_atk": 0.18, "auto_power": 0.18}
	},
	"APOC": {
		"line": "front", "currency": "cores", "cost": 28,
		"mod_name": "双管末日核心",
		"mod_desc": "终极前线巨兽：RTS 最大生命 +28%、火力 +16%，所在军团免疫断供惩罚！",
		"effects": {"rts_hp": 0.28, "rts_atk": 0.16, "auto_power": 0.20, "ignore_cut": true}
	},
	"ZEP": {
		"line": "rear", "currency": "cores", "cost": 30,
		"mod_name": "铁幕重载飞艇",
		"mod_desc": "终极攻城空霸：对敌方大本营/军营/防塔伤害 +50%，RTS 生命 +28%！",
		"effects": {"vs_base": 0.50, "rts_hp": 0.28, "auto_power": 0.22}
	},
	"BORIS": {
		"line": "mid", "currency": "cores", "cost": 28,
		"mod_name": "米格激光空袭标定",
		"mod_desc": "攻破敌方军营/副大本营/司令部额外缴获 +$320，RTS 对建筑伤害 +45%、火力 +22%！",
		"effects": {"vs_base": 0.45, "base_loot_bonus": 320, "rts_atk": 0.22, "rts_hp": 0.20}
	},
	"SUB": {
		"line": "front", "currency": "credits", "cost": 160,
		"mod_name": "重型声呐鱼雷舱",
		"mod_desc": "苏军台风潜艇：大地图突袭战力 +18%，RTS 攻击 +20%、生命 +18%。",
		"effects": {"rts_atk": 0.20, "rts_hp": 0.18, "auto_power": 0.18}
	},
	"HYD": {
		"line": "mid", "currency": "credits", "cost": 170,
		"mod_name": "双联爆裂防空艇",
		"mod_desc": "快速炮艇压制：RTS 移速 +18%、火力 +18%，大地图战力 +16%。",
		"effects": {"rts_speed": 0.18, "rts_atk": 0.18, "auto_power": 0.16}
	},
	"DRED": {
		"line": "rear", "currency": "cores", "cost": 28,
		"mod_name": "巡航导弹齐射阵列",
		"mod_desc": "苏军海上战略重炮：攻打敌方军营/副大本营/司令部战力 +38%，开战前削弱敌防塔 20%！",
		"effects": {"prebattle_tower_chip": 0.20, "vs_base": 0.38, "rts_atk": 0.22, "auto_power": 0.22}
	},

	# === 8 种特色蓝图兵种 ===
	"TNKD": {
		"line": "mid", "currency": "credits", "cost": 180,
		"mod_name": "钨芯长管穿甲炮",
		"mod_desc": "德式反装甲杀手：大地图反重装战力 +24%，RTS 攻击 +22%。",
		"effects": {"rts_atk": 0.22, "auto_power": 0.24}
	},
	"SNIPE": {
		"line": "rear", "currency": "credits", "cost": 150,
		"mod_name": "远程点名清除",
		"mod_desc": "专杀敌方军营步兵海：对抗敌军营据点战力 +25%，RTS 火力 +25%。",
		"effects": {"vs_base": 0.25, "rts_atk": 0.25, "auto_power": 0.18}
	},
	"DESO": {
		"line": "mid", "currency": "credits", "cost": 170,
		"mod_name": "广域辐射封锁",
		"mod_desc": "压制敌方前线推进：RTS 最大生命 +22%、攻击 +20%。",
		"effects": {"rts_hp": 0.22, "rts_atk": 0.20, "auto_power": 0.18}
	},
	"DTRUCK": {
		"line": "front", "currency": "cores", "cost": 20,
		"mod_name": "高浓缩热核装药",
		"mod_desc": "开战前直接冲锋爆破削弱敌防塔 30% 血量；RTS 移速 +30%、火力 +30%！",
		"effects": {"prebattle_tower_chip": 0.30, "rts_speed": 0.30, "rts_atk": 0.30}
	},
	"YTNK": {
		"line": "front", "currency": "credits", "cost": 180,
		"mod_name": "双发重炮联装",
		"mod_desc": "强韧前排主力：RTS 最大生命 +22%、攻击 +18%。",
		"effects": {"rts_hp": 0.22, "rts_atk": 0.18, "auto_power": 0.18}
	},
	"TELE": {
		"line": "rear", "currency": "cores", "cost": 24,
		"mod_name": "超距引力拆迁",
		"mod_desc": "后排磁电拆楼王：对敌方军营与大本营战力 +35%，RTS 火力 +20%。",
		"effects": {"vs_base": 0.35, "rts_atk": 0.20, "auto_power": 0.20}
	},
	"R3MIRAGE": {
		"line": "rear", "currency": "cores", "cost": 26,
		"mod_name": "棱镜光学阵列",
		"mod_desc": "顶级后排输出：RTS 攻击 +24%、生命 +15%，自动战力 +22%。",
		"effects": {"rts_atk": 0.24, "rts_hp": 0.15, "auto_power": 0.22}
	},
	"R3FUTURE": {
		"line": "front", "currency": "cores", "cost": 32,
		"mod_name": "未来核心共鸣",
		"mod_desc": "全图最强前线王牌：所在军团全员额外获得 +15% 攻击光环，自身生命 +25%！",
		"effects": {"legion_atk_aura": 0.15, "rts_hp": 0.25, "rts_atk": 0.20, "auto_power": 0.24}
	}
}

## 6 大战区战略指令 / Buff 定义
const STRATEGIC_POWER_ORDER := ["chrono_shift", "iron_curtain", "airborne_drop", "overclock_blitz", "spy_emp", "orbital_strike"]

const STRATEGIC_POWERS := {
	"chrono_shift": {
		"id": "chrono_shift",
		"name": "超时空转移",
		"short": "超时空",
		"color": "#38bdf8",
		"energy": 2,
		"funds": 220,
		"cooldown": 3,
		"req_facility": "tactical_sw",
		"target_mode": "any_explored",
		"needs_actor": true,
		"desc": "将选中军团/MCV 无视距离与断桥直接超时空跃迁至任意已探索节点！若目标有敌军则触发「超时空突袭」切入敌方后排（全军移速+25%、火力+20%）！"
	},
	"iron_curtain": {
		"id": "iron_curtain",
		"name": "铁幕护盾",
		"short": "铁幕",
		"color": "#a855f7",
		"energy": 2,
		"funds": 180,
		"cooldown": 3,
		"req_facility": "tactical_sw",
		"target_mode": "selected_legion",
		"needs_actor": true,
		"desc": "为选中军团施加持续 2 回合的「铁幕护盾」：大地图战损 -35%，RTS 实战前排获得开局无敌护盾与最大生命 +25%！"
	},
	"airborne_drop": {
		"id": "airborne_drop",
		"name": "空降伞兵",
		"short": "空降",
		"color": "#4ade80",
		"energy": 2,
		"funds": 240,
		"cooldown": 2,
		"req_facility": "radar",
		"target_mode": "selected_legion",
		"needs_actor": true,
		"desc": "无视基地距离，直接向选中前线军团空投 3 编队精锐伞兵/重步兵填线，并赋予 2 回合「空降突击」Buff（攻打军营/步兵战力 +20%）！"
	},
	"overclock_blitz": {
		"id": "overclock_blitz",
		"name": "战地超频",
		"short": "超频",
		"color": "#facc15",
		"energy": 1,
		"funds": 120,
		"cooldown": 2,
		"req_facility": "",
		"target_mode": "selected_legion",
		"needs_actor": true,
		"desc": "立即为选中军团回复 +2 AP，并赋予本回合「全军超频」Buff（跨格行军 +1 格、RTS 移速 +20% / 火力 +15%）！"
	},
	"spy_emp": {
		"id": "spy_emp",
		"name": "间谍断电",
		"short": "断电",
		"color": "#2dd4bf",
		"energy": 2,
		"funds": 160,
		"cooldown": 3,
		"req_facility": "spy_clone",
		"target_mode": "enemy_node",
		"needs_actor": false,
		"desc": "渗透任意已探索敌方节点：永久揭露周边 3 跳迷雾、窃取敌军军费 +$450，且本回合进攻时敌方军营停产、全部防塔断电瘫痪 25 秒！"
	},
	"orbital_strike": {
		"id": "orbital_strike",
		"name": "轨道轰炸",
		"short": "超武",
		"color": "#f87171",
		"energy": 3,
		"funds": 320,
		"cooldown": 4,
		"req_facility": "super_weapon",
		"target_mode": "enemy_node",
		"needs_actor": false,
		"desc": "对任意可见敌方据点发动天基超级武器打击：直接削弱全部守军 35% 耐久，瘫痪敌防塔 1 回合（改装后可直接夷平敌前线军营）！"
	}
}

const BUFF_META := {
	"chrono_strike": {"name": "超时空突袭", "short": "时空", "color": "#38bdf8", "desc": "前锋小队切入敌方后排侧翼，移速 +25%、火力 +20%"},
	"iron_curtain":  {"name": "铁幕护盾", "short": "铁幕", "color": "#c084fc", "desc": "大地图战损 -35%，RTS 开局无敌护盾且生命 +25%"},
	"airborne_assault": {"name": "空降突击", "short": "空降", "color": "#4ade80", "desc": "空降精锐士气高昂，攻打军营与大本营战力 +20%"},
	"overclock":     {"name": "战地超频", "short": "超频", "color": "#facc15", "desc": "跨格行军 +1，RTS 移速 +20%、火力 +15%"}
}

static func doctrine_def(doc_id: String) -> Dictionary:
	return DOCTRINES.get(doc_id, DOCTRINES["swarm"])

static func building_mods_for(fac_id: String) -> Array:
	return BUILDING_MODS.get(fac_id, [])

static func get_building_mod(mod_id: String) -> Dictionary:
	for fac_id in BUILDING_MODS:
		for m: Dictionary in BUILDING_MODS[fac_id]:
			if str(m.id) == mod_id:
				return m
	return {}

static func has_building_mod(mod_id: String) -> bool:
	return not get_building_mod(mod_id).is_empty()

static func unit_profile(unit_id: String) -> Dictionary:
	return UNIT_PROFILES.get(unit_id, {})

static func has_unit_mod(unit_id: String) -> bool:
	return UNIT_PROFILES.has(unit_id)

static func all_unit_mod_ids() -> Array[String]:
	var out: Array[String] = []
	for uid in UNIT_PROFILES:
		out.append(str(uid))
	return out

static func unit_line(unit_id: String) -> String:
	var p := unit_profile(unit_id)
	if not p.is_empty():
		return str(p.get("line", "mid"))
	return "front" if unit_id in ["E1", "E2", "GGI", "FLAKT", "MTNK", "HTNK", "APOC", "LTNK", "YTNK", "BRUTE", "INIT"] else ("rear" if unit_id in ["SREF", "V3", "MGTK", "TELE", "ZEP", "SNIPE", "CLEG", "R3MIRAGE"] else "mid")

static func line_label(line: String) -> String:
	match line:
		"front": return "前线"
		"rear": return "后排"
		_: return "中坚"

static func power_def(power_id: String) -> Dictionary:
	return STRATEGIC_POWERS.get(power_id, {})

static func buff_def(buff_id: String) -> Dictionary:
	return BUFF_META.get(buff_id, {"name": buff_id, "short": buff_id, "color": "#fde047", "desc": ""})

## 汇总局外学说 + 全部已装备建筑改造的生效字典
static func compute_armory_effects(doctrine_id: String, equipped_bmods: Dictionary, active_umods: Array) -> Dictionary:
	var doc := doctrine_def(doctrine_id)
	var dm: Dictionary = doc.get("mods", {})
	var eff := {
		"doctrine": str(doc.id),
		"start_extra_units": int(dm.get("start_extra_units", 0)),
		"capacity_bonus": int(dm.get("capacity_bonus", 0)),
		"basic_recruit_discount": float(dm.get("basic_recruit_discount", 0.0)),
		"start_funds_bonus": int(dm.get("start_funds_bonus", 0)),
		"extra_start_mcv": int(dm.get("extra_start_mcv", 0)),
		"march_range_bonus": int(dm.get("march_range_bonus", 0)),
		"unlock_chrono_early": bool(dm.get("unlock_chrono_early", false)),
		"start_energy_bonus": int(dm.get("start_energy_bonus", 0)),
		"hq_start_radar": bool(dm.get("hq_start_radar", false)),
		"power_cd_reduction": int(dm.get("power_cd_reduction", 0)),
		"rear_attack_mult": float(dm.get("rear_attack_mult", 0.0)),
		# 建筑改装效果汇总
		"harvester_mult": 1.0,
		"energy_regen_bonus": 0,
		"rts_harv_hp_mult": 1.0,
		"mine_defense_power": 0.0,
		"batch_recruit_discount": 0.0,
		"per_wf_capacity": 0,
		"vehicle_hp_mult": 1.0,
		"vehicle_start_rank": 0,
		"infantry_cost_discount": 0.0,
		"half_infantry_cap": false,
		"infantry_atk_mult": 1.0,
		"infantry_vs_building_mult": 0.0,
		"shipyard_range_bonus": 0,
		"naval_cost_discount": 0.0,
		"naval_atk_mult": 1.0,
		"naval_vs_base_mult": 0.0,
		"repair_range_bonus": 0,
		"repair_heal_extra": 0.0,
		"kill_bounty_per_unit": 0,
		"defense_tower_extra": 0,
		"defense_extra_mult": 0.0,
		"auto_bombard_adjacent": false,
		"radar_vision_bonus": 0,
		"airborne_extra_unit": 0,
		"radar_aura_atk": 0.0,
		"auto_blueprint_interval": 0,
		"hightech_atk_mult": 1.0,
		"energy_max_per_power": 0,
		"rts_defense_hp_mult": 1.0,
		"power_extra_tax": 0,
		"local_fac_discount": 0.0,
		"treasury_interest_rate": 0.0,
		"heavy_cost_discount": 0.0,
		"rts_refund_extra": 0.0,
		"reveal_enemy_bases": false,
		"spy_cd_reduction": 0,
		"clone_bonus_chance": 0.0,
		"chrono_cd_reduction": 0,
		"chrono_free": false,
		"chrono_atk_extra": 0.0,
		"iron_duration_bonus": 0,
		"tsw_damage_reduce": 0.0,
		"orbital_dmg_bonus": 0.0,
		"orbital_raze_camp": false,
		"global_sw_atk": 0.0,
		"global_sw_hp": 0.0,
		"active_unit_mods": active_umods.duplicate()
	}

	for fac_id in equipped_bmods:
		var mid := str(equipped_bmods[fac_id])
		var mdef := get_building_mod(mid)
		if mdef.is_empty():
			continue
		var me: Dictionary = mdef.get("effects", {})
		for k in me:
			var v = me[k]
			match str(k):
				"harvester_mult", "rts_harv_hp_mult", "vehicle_hp_mult", "infantry_atk_mult", "naval_atk_mult", "hightech_atk_mult", "rts_defense_hp_mult":
					eff[k] = float(eff[k]) + float(v)
				"half_infantry_cap", "auto_bombard_adjacent", "reveal_enemy_bases", "chrono_free", "orbital_raze_camp":
					eff[k] = bool(eff[k]) or bool(v)
				"auto_blueprint_interval":
					eff[k] = int(v) if int(eff[k]) == 0 else mini(int(eff[k]), int(v))
				"energy_regen_bonus", "per_wf_capacity", "vehicle_start_rank", "shipyard_range_bonus", "repair_range_bonus", "kill_bounty_per_unit", \
				"defense_tower_extra", "radar_vision_bonus", "airborne_extra_unit", "energy_max_per_power", "power_extra_tax", \
				"spy_cd_reduction", "chrono_cd_reduction", "iron_duration_bonus":
					eff[k] = int(eff[k]) + int(v)
				_:
					if eff.has(k):
						eff[k] = float(eff[k]) + float(v)
	return eff
