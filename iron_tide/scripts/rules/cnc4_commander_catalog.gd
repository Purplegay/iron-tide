extends RefCounted
## C&C4 GDI 指挥官授权的图标路径、中文名称与说明目录（全部图标均来自正版 C&C4 原版图集）。

const Commander = preload("res://scripts/rules/cnc4_commander.gd")

const CLASS_ORDER := ["HEAVY", "DEFENSE", "SUPPORT"]
const CLASS_NAMES := {
	"HEAVY": "进攻",
	"DEFENSE": "防御",
	"SUPPORT": "支援",
}
const CLASS_FULL_NAMES := {
	"HEAVY": "进攻系 · Offense",
	"DEFENSE": "防御系 · Defense",
	"SUPPORT": "支援系 · Support",
}
const CLASS_ICONS := {
	"ALL": "res://assets/cnc4/gdi/gdi_emblem.png",
	"HEAVY": "res://assets/cnc4/gdi/C4GDI_CRAWLER/button.png",
	"DEFENSE": "res://assets/cnc4/gdi/C4GDI_CRAWLER_DEF/button.png",
	"SUPPORT": "res://assets/cnc4/gdi/C4GDI_CRAWLER_SUP/button.png",
}
const CLASS_COLORS := {
	"HEAVY": Color(0.95, 0.48, 0.34),
	"DEFENSE": Color(0.36, 0.72, 0.98),
	"SUPPORT": Color(0.32, 0.88, 0.78),
}

const META := {
	# ---- GDI 作战单位（进攻 / 防御 / 支援） ----
	"GDIInfantryJ": {
		"name": "GDI 工程师",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Infantry_J.png",
		"desc": "具备攀崖、反隐、排雷、维修友军与夺取敌方残骸能力。",
	},
	"GDIVehicleAD": {
		"name": "打击者激光机甲",
		"icon": "res://assets/cnc4/gdi/C4GDI_STRIKER/button.png",
		"desc": "高机动反装甲激光步行机甲，可攀崖，蓝泰伯核心可折射多目标。",
	},
	"GDIVehicleA": {
		"name": "斗牛犬突击车",
		"icon": "res://assets/cnc4/gdi/C4GDI_BULLDOG/button.png",
		"desc": "高速侦察反步兵突击车，具备反隐与近距离霰弹范围压制。",
	},
	"GDIVehicleAC": {
		"name": "利爪导弹机甲",
		"icon": "res://assets/cnc4/gdi/C4GDI_TALON/button.png",
		"desc": "全地形轻型防空/反轻甲导弹机甲，可攀崖，兼容导弹风暴升级。",
	},
	"GDIVehicleV": {
		"name": "猎手坦克",
		"icon": "res://assets/cnc4/gdi/C4GDI_HUNTER/button.png",
		"desc": "GDI 进攻系主力反重甲坦克，实战老兵成长速率更快。",
	},
	"GDIVehicleAE": {
		"name": "泰坦 Mk.II",
		"icon": "res://assets/cnc4/gdi/C4GDI_TITAN/button.png",
		"desc": "经典重型双足激光机甲，激光命中可减速并削弱目标闪避。",
	},
	"GDIVehicleAB": {
		"name": "狼式重机枪机甲",
		"icon": "res://assets/cnc4/gdi/C4GDI_WOLF/button.png",
		"desc": "T1 速射重机枪步战机甲，对轻甲与步兵具备持续火力压制。",
	},
	"GDICommandoA": {
		"name": "GDI 突击队员",
		"icon": "res://assets/cnc4/gdi/C4GDI_COMMANDO/button.png",
		"desc": "精锐英雄级步兵，可攀崖、喷气跳跃并劫持载具（同场限 1 名）。",
	},
	"GDIVehicleP": {
		"name": "冲击波声波车",
		"icon": "res://assets/cnc4/gdi/C4GDI_SHOCKWAVE/button.png",
		"desc": "中程声波炮台载具，可攀崖并可加装共鸣增幅器提升闪避与反隐。",
	},
	"GDIVehicleH": {
		"name": "沙暴悬浮导弹车",
		"icon": "res://assets/cnc4/gdi/C4GDI_SANDSTORM/button.png",
		"desc": "T2 悬浮多联装火箭载具，研发导弹风暴后可发射广域齐射。",
	},
	"GDIVehicleL": {
		"name": "乳齿象四足机甲",
		"icon": "res://assets/cnc4/gdi/C4GDI_MASTODON/button.png",
		"desc": "T3 巨型双管重炮四足战车，可研发深水炸弹散布舱与备用系统。",
	},
	"GDIVehicleD": {
		"name": "猛犸坦克 Mk.IV",
		"icon": "res://assets/cnc4/gdi/C4GDI_MAMMOTH/button.png",
		"desc": "T3 重装主力坦克，配备嘲讽激光强迫敌军集火自身。",
	},
	"GDIVehicleAF": {
		"name": "折射棱镜坦克",
		"icon": "res://assets/cnc4/gdi/C4GDI_REFRACTOR/button.png",
		"desc": "T3 镜面反射重坦，非开火时自动偏折来袭火力，可研发折射装甲。",
	},
	"GDIInfantryU": {
		"name": "推土机工兵",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Infantry_U.png",
		"desc": "防御系前线工程载具，可维修友军、布设 EMP 地雷与建造前哨。",
	},
	"GDIVehicleY": {
		"name": "斯巴达坦克",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Vehicle_Y.png",
		"desc": "防御系支援坦克，被摧毁后会在原地遗留一座自动炮塔。",
	},
	"GDIInfantryR": {
		"name": "区域装甲兵",
		"icon": "res://assets/cnc4/gdi/C4GDI_TROOPER/button.png",
		"desc": "重甲步兵，装备电磁轨道炮与冲刺模块，可升级突击喷气背包。",
	},
	"GDIInfantryT": {
		"name": "区域枪骑兵",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Infantry_T.png",
		"desc": "可原地展开高能激光炮平台的反重甲精英步兵。",
	},
	"GDIInfantryS": {
		"name": "区域执法者",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Infantry_S.png",
		"desc": "装备突击步枪与枪挂榴弹的全能型前线装甲步兵。",
	},
	"GDIInfantryO": {
		"name": "区域防卫者",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Infantry_O.png",
		"desc": "专精防空与反轻甲导弹拦截的防御系装甲步兵。",
	},
	"GDIInfantryV": {
		"name": "区域突袭者",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Infantry_V.png",
		"desc": "装备声波手雷与防空导弹的 T2 重型区域步兵。",
	},
	"GDIVehicleM": {
		"name": "犰狳装甲运兵车",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Vehicle_M.png",
		"desc": "重型驻兵运载车，步兵可在车内对外射击并触发医疗恢复。",
	},
	"GDIInfantryW": {
		"name": "区域队长",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Infantry_W.png",
		"desc": "T3 精锐步兵指挥官，自带喷气背包，离子炮就绪时附带 EMP 攻击。",
	},
	"GDIVehicleAG": {
		"name": "犀牛重型火炮",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Vehicle_AG_tech1.png",
		"desc": "T3 展开式震荡重炮，展开后可轰击大范围地面目标。",
	},
	"GDIVehicleG": {
		"name": "主宰者重炮机甲",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Vehicle_G_tech1.png",
		"desc": "T3 超远程三联装自行火炮机甲，可升级投射粘性震荡雷。",
	},
	"GDIAircraftA": {
		"name": "奥卡战机",
		"icon": "res://assets/cnc4/gdi/C4GDI_ORCA/button.png",
		"desc": "GDI 经典垂直起降攻击机，采用 5 发逐发独立装填火箭弹匣。",
	},
	"GDIVehicleAH": {
		"name": "牧羊人轻型坦克",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Vehicle_AH.png",
		"desc": "支援系护卫战车，可被动提升附近友军闪避率。",
	},
	"GDIAircraftC": {
		"name": "飓风战机",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Aircraft_C.png",
		"desc": "反步兵机炮战机，可发射侦察信标反隐并削弱敌方护甲。",
	},
	"GDIAircraftO": {
		"name": "扳手维修机",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Aircraft_O.png",
		"desc": "支援系空中维修与反隐平台，可释放系统重置与武器抑制。",
	},
	"GDIAircraftP": {
		"name": "圣骑士防空机",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Aircraft_P.png",
		"desc": "可切换反导弹拦截模式的制空激光炮艇。",
	},
	"GDIAircraftQ": {
		"name": "锤头鲨炮艇",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Aircraft_Q.png",
		"desc": "重型双联机炮武装直升机，被动提升附近友军射速。",
	},
	"GDIAircraftH": {
		"name": "火鹰战机",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Aircraft_H.png",
		"desc": "T2 高速空优/轰炸喷气机，配备超音速推进器高速突袭。",
	},
	"GDIVehicleAJ": {
		"name": "传导者电击车",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Vehicle_AJ.png",
		"desc": "可攀崖的支援系 EMP 载具，兼具友军维修与静电力场。",
	},
	"GDIVehicleAK": {
		"name": "雷首悬浮炮艇",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Vehicle_AK.png",
		"desc": "T3 水陆空双形态切换的激光压制战车，可研发重力场减速定身。",
	},
	"GDIAircraftD": {
		"name": "大天使指挥舰",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Aircraft_D.png",
		"desc": "T3 战略空中支援旗舰，可超载友军武器、削弱敌火并大范围维修。",
	},
	"GDIAircraftF": {
		"name": "科迪亚克战列舰",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Aircraft_F.png",
		"desc": "T3 终极浮空重炮战列舰，可启用防御机动模式强化护甲与光环。",
	},

	# ---- GDI 防御建筑 ----
	"GDIStructureB": {
		"name": "步兵碉堡",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Structure_B_tech1.png",
		"desc": "可进驻步兵的野战混凝土掩体，支持强化结构升级。",
	},
	"GDIStructureC": {
		"name": "守护者炮台",
		"icon": "res://assets/cnc4/gdi/C4GDI_GUARDIAN/button.png",
		"desc": "防御系核心反装甲炮塔，震荡炮弹命中可减速并削弱敌方闪避。",
	},
	"GDIStructureD": {
		"name": "导弹防御塔",
		"icon": "res://assets/cnc4/gdi/C4GDI_MISSILE/button.png",
		"desc": "对空对地全向防空导弹塔，支持爱国者联动齐射系统。",
	},
	"GDIStructureE": {
		"name": "地下隧道网络",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Structure_E_tech1.png",
		"desc": "允许轻中型部队在己方隧道节点之间瞬间机动转移。",
	},
	"GDIStructureG": {
		"name": "聚焦光束塔",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Structure_G_tech1.png",
		"desc": "T2 持续照射增伤的高能激光防御塔，锁定越久伤害越高。",
	},
	"GDIStructureF": {
		"name": "猎鹰多管火箭塔",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Structure_F_tech1.png",
		"desc": "T2 远程火箭齐射防御阵列，具备爱国者联动与声波火箭升级。",
	},
	"GDIStructureH": {
		"name": "天击重型火炮",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Structure_H.png",
		"desc": "T3 超远程阵地重炮，拥有极大打击半径与近距盲区。",
	},
	"GDIStructureI": {
		"name": "水晶护盾发生器",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Structure_I_tech1.png",
		"desc": "T3 区域防护立场与停滞力场发生器，掩护核心防御阵地。",
	},
	"GDIStructureJ": {
		"name": "离子炮控制中心",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/Btn_GDI_Structure_J.png",
		"desc": "T3 超级武器，充能完成后召唤轨道离子光束毁灭目标区域。",
	},

	# ---- 科技等级与全局/单位升级 ----
	"Upgrade_Tech_Up_Rank0": {
		"name": "一级科技 (T1)",
		"icon": "res://assets/cnc4/gdi/ui/tech_t1.png",
		"desc": "基础战场授权：启用全部已领取的 T1 部队与基础强化研发。",
	},
	"Upgrade_Tech_Up_Rank1": {
		"name": "二级科技 (T2)",
		"icon": "res://assets/cnc4/gdi/ui/tech_t2.png",
		"desc": "局内消耗升级点晋升 T2，解锁二阶单位、升级并加装爬行者 T2 武器。",
	},
	"Upgrade_Tech_Up_Rank2": {
		"name": "三级科技 (T3)",
		"icon": "res://assets/cnc4/gdi/ui/tech_t3.png",
		"desc": "局内消耗升级点晋升 T3，解锁终极重装单位与爬行者完全体火力。",
	},
	"Upgrade_GDI_Offense_CrawlerTech2": {
		"name": "复合装甲 (进攻爬行者)",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_CompositeArmor.png",
		"desc": "提升进攻爬行者生命值与机动速度。",
	},
	"Upgrade_GDI_Defense_CrawlerTech2": {
		"name": "部署防护矩阵",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_ShieldOnDeploy.png",
		"desc": "防御爬行者展开后在周围生成大范围防御护盾。",
	},
	"Upgrade_GDI_Support_CrawlerTech2": {
		"name": "高级推进器",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_AdvancedThrusters.png",
		"desc": "强化支援爬行者推进系统，显著提升飞行移动速度。",
	},
	"Upgrade_GDI_Offense_CrawlerTech3": {
		"name": "高级复合装甲",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_AdvCompositeArmor.png",
		"desc": "进一步大幅提升进攻爬行者生命值与移动速度。",
	},
	"Upgrade_GDI_Defense_CrawlerTech3": {
		"name": "机动防护矩阵",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_ShieldAlways.png",
		"desc": "防御爬行者在移动行进状态下亦可维持大范围防御护盾。",
	},
	"Upgrade_GDI_Support_CrawlerTech3": {
		"name": "充能电容器",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_ChargeCapacitors.png",
		"desc": "支援爬行者在场时，支援能量恢复速度翻倍。",
	},
	"Upgrade_GDI_Offense_Range": {
		"name": "射程强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_RangeBoost.png",
		"desc": "提升所有 T1 单位的武器射程与视野范围。",
	},
	"Upgrade_GDI_Defense_Range": {
		"name": "射程强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_RangeBoost.png",
		"desc": "提升所有 T1 单位的武器射程与视野范围。",
	},
	"Upgrade_GDI_Support_Range": {
		"name": "射程强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_RangeBoost.png",
		"desc": "提升所有 T1 单位的武器射程与视野范围。",
	},
	"Upgrade_GDI_Offense_Speed": {
		"name": "机动强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_SpeedBoost.png",
		"desc": "提升多类作战单位的战场移动速度。",
	},
	"Upgrade_GDI_Defense_Speed": {
		"name": "机动强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_SpeedBoost.png",
		"desc": "提升多类作战单位的战场移动速度。",
	},
	"Upgrade_GDI_Support_Speed": {
		"name": "机动强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_SpeedBoost.png",
		"desc": "提升多类作战单位的战场移动速度。",
	},
	"Upgrade_GDI_Offense_Reload": {
		"name": "速射强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_RefireBoost.png",
		"desc": "缩短机枪与激光类单位的装填及充能间隔。",
	},
	"Upgrade_GDI_Defense_Reload": {
		"name": "速射强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_RefireBoost.png",
		"desc": "缩短机枪与激光类单位的装填及充能间隔。",
	},
	"Upgrade_GDI_Support_Reload": {
		"name": "速射强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_RefireBoost.png",
		"desc": "缩短机枪与激光类单位的装填及充能间隔。",
	},
	"Upgrade_GDI_Offense_Accuracy": {
		"name": "精准强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_AccuracyBoost.png",
		"desc": "T1 火炮与火箭命中率 +50%，消除移动射击与打移动目标的 MISS 惩罚。",
	},
	"Upgrade_GDI_Defense_Accuracy": {
		"name": "精准强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_AccuracyBoost.png",
		"desc": "T1 火炮与火箭命中率 +50%，消除移动射击与打移动目标的 MISS 惩罚。",
	},
	"Upgrade_GDI_Support_Accuracy": {
		"name": "精准强化",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_AccuracyBoost.png",
		"desc": "T1 火炮与火箭命中率 +50%，消除移动射击与打移动目标的 MISS 惩罚。",
	},
	"Upgrade_GDIMissileStorm": {
		"name": "导弹风暴",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_MissleStorm.png",
		"desc": "赋予沙暴范围导弹齐射技能，并为利爪与突击队员导弹附加范围溅射。",
	},
	"Upgrade_BackupSystems": {
		"name": "备用重启系统",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_BackUpSystems.png",
		"desc": "猛犸、乳齿象与犀牛残骸脱战 5 秒后自动修复，完成后以 45% 生命重启。",
	},
	"Upgrade_GDIOffenseC4Charge": {
		"name": "C4 爆破包",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_C4.png",
		"desc": "GDI 突击队员可投掷高爆 C4 炸药，对建筑与重型载具造成巨额伤害。",
	},
	"Upgrade_GDIOffenseSelfResonator": {
		"name": "共鸣增幅器",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_SelfResonator.png",
		"desc": "提升冲击波声波车的闪避率，并赋予近距离侦测隐形单位的能力。",
	},
	"Upgrade_RefractionArmor": {
		"name": "镜面折射装甲",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_MirrorPlating.png",
		"desc": "赋予折射棱镜坦克折射技能，并为折射与猛犸坦克提供被动反弹伤害几率。",
	},
	"Upgrade_GDIVehicleLDepthCharges": {
		"name": "深水炸弹散布舱",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_DepthCharges.png",
		"desc": "允许乳齿象四足机甲从两侧齐射高爆深水炸弹清扫周围敌军。",
	},
	"Upgrade_AssaultJump": {
		"name": "突击喷气背包",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_AssaultJetpacks.png",
		"desc": "提升区域装甲兵等步兵移速，解锁攀崖与喷气跳跃突进技能。",
	},
	"Upgrade_GDIDefenseEnhancedRepair": {
		"name": "强化维修模块",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_EnhancedRepairs.png",
		"desc": "提高工兵维修效率，并扩大防御爬行者的维修光环半径与治疗量。",
	},
	"Upgrade_GDIDefenseInfantryMedkit": {
		"name": "战地医疗训练",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_MedicalTraining.png",
		"desc": "提升全部步兵生命值，并在进驻载具或建筑时持续恢复生命。",
	},
	"Upgrade_GDIDefenseDozerBlades": {
		"name": "反射推土铲",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_ReflectiveDozer.png",
		"desc": "为犰狳与犀牛加装反射护铲，有 50% 概率反射来自正面的机枪、激光和炮击。",
	},
	"Upgrade_GDIDefenseAdvancedShields": {
		"name": "增强护盾发生器",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_EnhancedShields.png",
		"desc": "防御爬行者护盾容量增加 1000，水晶护盾塔与隧道增加 750。",
	},
	"Upgrade_GDIDefenseStickyBombs": {
		"name": "粘性震荡雷",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_StickyBombs.png",
		"desc": "允许主宰者向目标区域布设成排高威力的可见震荡地雷。",
	},
	"Upgrade_GDIAircraftQBerzerkerAbility": {
		"name": "狂暴引擎",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_Berserk.png",
		"desc": "锤头鲨激活后大幅提高射速但降低精度、移速与闪避。",
	},
	"Upgrade_GDIAircraftODampen": {
		"name": "武器抑制力场",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_WeaponDampeners.png",
		"desc": "扳手维修机激活后可降低附近敌方单位的攻击射速。",
	},
	"Upgrade_GDIVehicleAJElectrolysis": {
		"name": "电解投射器",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_ElectrolysisProjector.png",
		"desc": "传导者可以电击指定区域，对半径 100 内的敌军造成一次 100 点爆炸伤害。",
	},
	"Upgrade_GDIVehicleAKGravityLaser": {
		"name": "重力锁定力场",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_GravityField.png",
		"desc": "雷首主武器定身目标并大幅削减其闪避，同时减速周边敌军。",
	},
	"Upgrade_GDIAircraftDMassRepair": {
		"name": "增幅重构力场",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_AugmentedReconstruction.png",
		"desc": "允许大天使悬停锁定位置，持续维修周边所有友方单位。",
	},
	"Upgrade_GDIAircraftFArmorUp": {
		"name": "防御机动姿态",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_UP_DefensiveManuevers.png",
		"desc": "科迪亚克停火并大幅提升自身护甲、移速与周边友军护甲光环。",
	},

	# ---- 支援系指挥官技能（PlayerPower） ----
	"SpecialPower_GDI_ScoutDrone": {
		"name": "侦察无人机",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_ReconDrone.png",
		"desc": "派遣无人机盘旋侦察指定区域，揭开迷雾并提升附近友军射程与视野。",
	},
	"SpecialPower_GDI_RapidFire": {
		"name": "超载齐射",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_Overkill.png",
		"desc": "短时间内大幅提升目标区域内所有友方单位的攻击射速。",
	},
	"SpecialPower_GDI_RepairZone": {
		"name": "战地维修区",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_FieldRepairs.png",
		"desc": "在指定半径内持续维修所有友方单位与防御建筑。",
	},
	"SpecialPower_GDI_Restoration": {
		"name": "状态重置",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_StatusReboot.png",
		"desc": "驱散区域内敌方增益与友方减益，并小幅修复友军生命值。",
	},
	"SpecialPower_GDI_EnhanceConstruction": {
		"name": "加速建造",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_AcceleratedConstruction.png",
		"desc": "短时间内大幅加快指定爬行者的部队与建筑生产速度。",
	},
	"SpecialPower_GDI_EngineerElite": {
		"name": "精英技术支援",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_TechSupport.png",
		"desc": "向指定战场坐标空投一名老兵级精英 GDI 工程师。",
	},
	"SpecialPower_GDI_SupplyDrop": {
		"name": "泰伯利亚空投",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_SupplyDrop.png",
		"desc": "在指定位置空投泰伯利亚升级核心补给箱。",
	},
	"SpecialPower_GDI_EMPMineDrop": {
		"name": "EMP 雷区空投",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_EMPMineDrop.png",
		"desc": "在目标区域空投一片电磁脉冲地雷阵，瘫痪闯入的敌方载具。",
	},
	"SpecialPower_GDI_PersonalShields": {
		"name": "单兵点防御护盾",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_PointDefenceShields.png",
		"desc": "为目标区域内所有友方单位套上临时吸收伤害的防护护盾。",
	},
	"SpecialPower_GDI_MirrorCoat": {
		"name": "镜面偏折涂层",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_MirrorCoat.png",
		"desc": "短时间内赋予目标区域友军高额火力偏折反弹加成。",
	},
	"SpecialPower_GDI_MassPromotion": {
		"name": "战火淬炼",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_BattleHardening.png",
		"desc": "立即提升目标范围内全部友方作战单位的实战星级。",
	},
	"SpecialPower_GDI_SonicArtillery": {
		"name": "声波炮击支援",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_SonicArtillery.png",
		"desc": "呼叫轨道声波炮群轰击目标区域，附带范围伤害与 EMP 瘫痪。",
	},
	"SpecialPower_GDI_SeismicDisturbance": {
		"name": "地震扰动",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_SeismicDisturbance.png",
		"desc": "引发大范围强震伤害并减速敌方地面单位，迫使钻地与隐形目标现形。",
	},
	"SpecialPower_GDI_Resonance": {
		"name": "位移偏折力场",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_DisplacementField.png",
		"desc": "短时间内大幅提升区域内所有友方单位的闪避概率。",
	},
	"SpecialPower_GDI_FirehawkStrike": {
		"name": "火鹰编队空袭",
		"icon": "res://assets/cnc4/gdi/ui/entitlements/GDI_SP_FireHawkAirstrike.png",
		"desc": "召唤精锐火鹰轰炸编队飞越目标区域，倾泻全部弹药打击沿途敌军。",
	},
}

static var _tex_cache: Dictionary = {}

static func icon_path(row: Dictionary) -> String:
	var uid := str(row.get("unit", ""))
	if not uid.is_empty():
		var unit_btn := "res://assets/cnc4/gdi/%s/button.png" % uid
		if ResourceLoader.exists(unit_btn):
			return unit_btn
	var asset := str(row.get("asset", ""))
	var entry: Dictionary = META.get(asset, {})
	var path := str(entry.get("icon", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		return path
	return CLASS_ICONS.get(str(row.get("class", "")), CLASS_ICONS["ALL"])

static func icon_texture(row: Dictionary) -> Texture2D:
	return load_icon(icon_path(row))

static func load_icon(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	_tex_cache[path] = tex
	return tex

static func class_icon(cls: String) -> Texture2D:
	return load_icon(str(CLASS_ICONS.get(cls, CLASS_ICONS["ALL"])))

static func display_name(row: Dictionary) -> String:
	var uid := str(row.get("unit", ""))
	if not uid.is_empty():
		var def: Dictionary = GameData.unit_index.get(uid, GameData.building_index.get(uid, {}))
		var nm := str(def.get("name", ""))
		if not nm.is_empty():
			return nm
	var asset := str(row.get("asset", ""))
	var entry: Dictionary = META.get(asset, {})
	if entry.has("name"):
		return str(entry.name)
	return asset

static func description(row: Dictionary) -> String:
	var asset := str(row.get("asset", ""))
	var entry: Dictionary = META.get(asset, {})
	if entry.has("desc"):
		return str(entry.desc)
	return ""

const UPGRADE_SLOT_ORDER := [
	"Upgrade_Tech_Up_Rank0", "Upgrade_Tech_Up_Rank1", "Upgrade_Tech_Up_Rank2",
	# T1 基础强化（对齐 EA BuildAllGDIUpgrades.xml: Accuracy -> Range -> Reload -> Speed）
	"Upgrade_GDI_Offense_Accuracy", "Upgrade_GDI_Defense_Accuracy", "Upgrade_GDI_Support_Accuracy",
	"Upgrade_GDI_Offense_Range", "Upgrade_GDI_Defense_Range", "Upgrade_GDI_Support_Range",
	"Upgrade_GDI_Offense_Reload", "Upgrade_GDI_Defense_Reload", "Upgrade_GDI_Support_Reload",
	"Upgrade_GDI_Offense_Speed", "Upgrade_GDI_Defense_Speed", "Upgrade_GDI_Support_Speed",
	# T2 科技升级（对齐 EA BuildAllGDIUpgrades.xml）
	"Upgrade_GDI_Offense_CrawlerTech2", "Upgrade_GDIOffenseSelfResonator", "Upgrade_GDIMissileStorm", "Upgrade_GDIOffenseC4Charge",
	"Upgrade_GDI_Defense_CrawlerTech2", "Upgrade_GDIDefenseInfantryMedkit", "Upgrade_GDIDefenseEnhancedRepair", "Upgrade_AssaultJump",
	"Upgrade_GDI_Support_CrawlerTech2", "Upgrade_GDIAircraftODampen", "Upgrade_GDIAircraftQBerzerkerAbility", "Upgrade_GDIVehicleAJElectrolysis",
	# T3 科技升级（对齐 EA BuildAllGDIUpgrades.xml + BackupSystems）
	"Upgrade_GDI_Offense_CrawlerTech3", "Upgrade_BackupSystems", "Upgrade_RefractionArmor", "Upgrade_GDIVehicleLDepthCharges",
	"Upgrade_GDI_Defense_CrawlerTech3", "Upgrade_GDIDefenseStickyBombs", "Upgrade_GDIDefenseDozerBlades", "Upgrade_GDIDefenseAdvancedShields",
	"Upgrade_GDI_Support_CrawlerTech3", "Upgrade_GDIVehicleAKGravityLaser", "Upgrade_GDIAircraftFArmorUp", "Upgrade_GDIAircraftDMassRepair",
]

static func upgrade_tier(asset: String) -> int:
	if asset == "Upgrade_Tech_Up_Rank2":
		return 3
	if asset == "Upgrade_Tech_Up_Rank1":
		return 2
	var spec: Dictionary = Commander.rules().upgrades.get(asset, {})
	var reqs: Array = spec.get("requires", [])
	if reqs.has("Upgrade_Tech_Up_Rank2"):
		return 3
	if reqs.has("Upgrade_Tech_Up_Rank1"):
		return 2
	return 1

static func slot_rank(row: Dictionary) -> int:
	var cat := category(row)
	match cat:
		"unit":
			var idx := (GameData.CATALOG_ORDER.get("unit", []) as Array).find(str(row.get("unit", "")))
			return idx if idx >= 0 else 10000
		"structure":
			var idx := (GameData.CATALOG_ORDER.get("defense", []) as Array).find(str(row.get("unit", "")))
			return idx if idx >= 0 else 10000
		"upgrade":
			var idx := UPGRADE_SLOT_ORDER.find(str(row.get("asset", "")))
			return idx if idx >= 0 else 10000
		"power":
			var asset := str(row.get("asset", ""))
			for i in Cnc4PlayerPowers.POWERS.size():
				if str(Cnc4PlayerPowers.POWERS[i].get("id", "")) == asset:
					return i
			return 10000
	return 10000

static func compare_entitlements(a: Dictionary, b: Dictionary) -> bool:
	var a_active := bool(a.get("active", false))
	var b_active := bool(b.get("active", false))
	if a_active != b_active:
		return a_active
	var a_lv := int(a.get("level", int(a.get("row", {}).get("level", 99))))
	var b_lv := int(b.get("level", int(b.get("row", {}).get("level", 99))))
	if a_lv != b_lv:
		return a_lv < b_lv
	var a_play := bool(a.get("playable", false))
	var b_play := bool(b.get("playable", false))
	if a_play != b_play:
		return a_play
	var cat_rank := {"unit": 0, "structure": 1, "upgrade": 2, "power": 3}
	var a_row: Dictionary = a.get("row", {})
	var b_row: Dictionary = b.get("row", {})
	var ca := int(cat_rank.get(str(a.get("cat", category(a_row))), 9))
	var cb := int(cat_rank.get(str(b.get("cat", category(b_row))), 9))
	if ca != cb:
		return ca < cb
	var cls_rank := {"HEAVY": 0, "DEFENSE": 1, "SUPPORT": 2}
	var ra := int(cls_rank.get(str(a_row.get("class", "")), 9))
	var rb := int(cls_rank.get(str(b_row.get("class", "")), 9))
	if ra != rb:
		return ra < rb
	var sa := slot_rank(a_row)
	var sb := slot_rank(b_row)
	if sa != sb:
		return sa < sb
	return str(a.get("eid", "")) < str(b.get("eid", ""))

static func category(row: Dictionary) -> String:
	var kind := str(row.get("kind", ""))
	if kind == "Upgrade":
		return "upgrade"
	if kind == "PlayerPower":
		return "power"
	if str(row.get("asset", "")).begins_with("GDIStructure"):
		return "structure"
	return "unit"

static func category_label(cat: String) -> String:
	return {
		"unit": "作战单位",
		"structure": "防御建筑",
		"upgrade": "科技与升级",
		"power": "支援技能",
	}.get(cat, "授权")

static func is_playable(row: Dictionary) -> bool:
	var kind := str(row.get("kind", ""))
	if kind == "GameObject":
		return not str(row.get("unit", "")).is_empty()
	if kind == "Upgrade":
		return str(row.get("asset", "")) == "Upgrade_Tech_Up_Rank0" or Commander.installed_upgrade(str(row.get("asset", "")))
	if kind == "PlayerPower":
		return not Cnc4PlayerPowers.spec_of(str(row.get("asset", ""))).is_empty()
	return false

static func stats(faction := "GDI") -> Dictionary:
	var data := Commander.rules()
	var lv := Commander.level(faction)
	var total := 0
	var active := 0
	var playable_total := 0
	var playable_active := 0
	for eid: String in data.entitlements:
		var row: Dictionary = data.entitlements[eid]
		if str(row.get("faction", "")) != faction:
			continue
		total += 1
		var unlocked := Commander.owned(eid)
		var playable := is_playable(row)
		if playable:
			playable_total += 1
		if unlocked:
			active += 1
			if playable:
				playable_active += 1
	return {
		"level": lv,
		"total": total,
		"active": active,
		"locked": total - active,
		"playable_total": playable_total,
		"playable_active": playable_active,
	}

static func xp_progress(faction := "GDI") -> Dictionary:
	var levels: Array = Commander.rules().levels
	var xp := int(MetaProgress.cnc4_commander.get(faction, {}).get("xp", 0))
	var lv := Commander.level(faction)
	var floor_xp := 0
	var next_xp := 0
	var max_lv := 20
	if not levels.is_empty():
		max_lv = int(levels[levels.size() - 1].level)
	for row in levels:
		var rl := int(row.level)
		var rx := int(row.xp)
		if rl == lv:
			floor_xp = rx
		elif rl == lv + 1:
			next_xp = rx
	var is_max := lv >= max_lv or next_xp <= floor_xp
	var ratio := 1.0 if is_max else clampf(float(xp - floor_xp) / float(maxi(1, next_xp - floor_xp)), 0.0, 1.0)
	return {
		"level": lv,
		"max_level": max_lv,
		"xp": xp,
		"floor_xp": floor_xp,
		"next_xp": next_xp,
		"ratio": ratio,
		"is_max": is_max,
	}
