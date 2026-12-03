# v0.37 苏联 T1 施工、两栖与技能复核

2026-12-03，基于 81f9897e 工作区。本文更新同日首版对技能、建筑和水面的限制。范围为苏联 (RA3) 遭遇战。沿用 CNC4 的资源导出、骨骼动画、生产指令和运行场景验证方法。

## 来源与复查

从工程根目录依次执行 tools/ra3_mirage 下的 import_soviet_t1.py --models、assemble_soviet_t1.py、compile_t1_support.py。依赖本机 SDK 和已转换的游戏资源。重新导入材质时保留模型贴图 mipmap。运行 python -B tools/ra3_mirage/audit_soviet_t1.py 可复查对象 ID、生产或展开时间、水陆速度、建筑角度和施工片段，并列出 XML 直接引用的技能模板。表中单位速度为 SDK 原始值，工程距离换算乘 1.5。地堡为工程师专用附属建筑，单独取自 SovietBunker.xml。

| 对象 | SDK XML | 秒 | 陆速/水速 | 直接引用的技能模板 |
|---|---|---:|---|---|
| 战熊 | SovietScoutInfantry | 2 | 85/85 | SpecialPower_Roar |
| 动员兵 | SovietAntiInfantryInfantry | 4 | 50 | SpecialPower_MolotovCocktail |
| 防空步兵 | SovietAntiVehicleInfantry | 5 | 50 | SpecialPower_MagneticBomb |
| 工程师 | SovietEngineer | 10 | 40/40 | SpecialPower_ConstructSovietBunker |
| 采矿车 | SovietMiner | 20 | 50/50 | SpecialPower_ToggleArmorUp |
| 勘探车 | SovietSurveyor | 20 | 50/50 | SpecialPower_UnpackReplaceSelf |
| 恐怖机器人 | SovietScoutVehicle | 5 | 150/125 | SpecialPower_ToggleBinaryWeapons |
| 镰刀机甲 | SovietAntiInfantryVehicle | 10 | 100 | SpecialPower_TriggerLeap |
| 牛蛙 | SovietAntiAirShip | 10 | 100/100 | SpecialPower_EjectPassengers |
| 黄貂鱼 | SovietAntiNavyShipTech1 | 10 | 50/100 | SpecialPower_TeslaNova |
| 基地车 | SovietMCV | 60 | 50/50 | SpecialPower_UnpackReplaceSelf |

| 对象 | SDK XML | 秒 | 原始朝向 | 导入的施工片段 |
|---|---|---:|---|---|
| 建造厂 | SovietConstructionYard | 2 | 315.0° | SUMCV_TRANS:SUMCV_TRANS, SBSUPERWEAPONADVANCED_PLATFORM_BLD:SBSUPERWEAPONADVANCED_PLATFORM_BLD |
| 反应堆 | SovietPowerPlant | 10 | 315.0° | BLD, SBPOWERPLANT_SCAFFOLD:SBPOWERPLANT_SCAFFOLD, SBPOWERPLANT_PLATFORM_SKN:BLD |
| 粉碎起重机 | SovietCrane | 20 | 45.0° | BLD, SBCRANE_SCAFFOLD:SBCRANE_SCAFFOLD, SBPOWERPLANT_PLATFORM_SKN:BLD |
| 兵营 | SovietBarracks | 10 | 225.0° | BLD, SBBARRACKS_SCAFFOLD:SBBARRACKS_SCAFFOLD |
| 矿石精炼厂 | SovietRefinery | 20 | 315.0° | BLD, SBREFINERY_ARM_SKN:BLD, SBREFINERY_PLATFORM_BLD:SBREFINERY_PLATFORM_BLD, SBREFINERY_SCAFFOLD:SBREFINERY_SCAFFOLD |
| 战车工厂 | SovietWarFactory | 20 | -45.0° | BLD, SBWARFACTORY_DOOR_SKN:BLD, SBWARFACTORY_SCAFFOLD:SBWARFACTORY_SCAFFOLD, SBWARFACTORY_PLATFORM_SKN:BLD, SBWARFACTORY_GAG_SKN:BLD |
| 造船厂 | SovietNavalYard | 20 | -45.0° | BLD, SBNAVALYARD_SCAFFOLD_BLD:SBNAVALYARD_SCAFFOLD_BLD, SBNAVALYARD_GAG_SKN:BLD |
| 围墙 | SovietWallPiece | 5 | 225.0° | BLD, SBWALLHUB_BLD:SBWALLHUB_BLD |
| 哨戒炮 | SovietBaseDefenseGround | 20 | 225.0° | BLD, SBBASEDEFENSEAIR_PLATFORM:BLD, SSBASEDEFENSEADVANCED_SCAFFOLD:SSBASEDEFENSEADVANCED_SCAFFOLD |
| 防空炮 | SovietBaseDefenseAir | 20 | 225.0° | BLD, SBBASEDEFENSEAIR_PLATFORM:BLD, SSBASEDEFENSEADVANCED_SCAFFOLD:SSBASEDEFENSEADVANCED_SCAFFOLD |
| 前哨站 | SovietOutpost | 5 | 315.0° | SBOUTPOST_PLATFORM_BLD:SBOUTPOST_PLATFORM_BLD, SUSURVEYOR_UNPACK:SUSURVEYOR_UNPACK |

## 实际行为

玩家侧栏先选址，施工进度驱动扣款、主模型和脚手架。AI 和已付款订单保留原队列。矿场取 SovietRefinery.xml 的 PlacementViewAngle 315°，等价于 −45°。在 RA2 地格里增加固定 45° 坐标换算，镜头投影仍由 Iso 管理。按 R 每次转 90°，箭头和泊位同步。卸矿时按队首矿车计时采样 ARM、TABLE 或 TABLE_WATER 和 ORE_GOLD。为避开占地碰撞，停车点放在入口侧地基外沿，未强制开进模型中心。

八种两栖单位沿用地图通行性检查，恐怖机器人和黄貂鱼分陆速与水速。八类水陆建筑在落地时单独标记水面，船厂仍限水面。矿场地基、托盘和海水裁切分别处理，战争迷雾按登记的建筑模型目录校验。地堡 500 资金、10 秒、5 人。牛蛙限 5 名步兵，每隔 0.5 秒释放一人，采用铁潮的降落伞和落地检查。

## 验收与边界

Godot 4.7.2，隔离 APPDATA，--headless --path iron_tide。res://tests/ra3_soviet_t1.tscn 241 项通过，涵盖 yr_isleland、yr_dryheat、coast，含侧栏施工、半程及完工扣款、选址、技能、乘员落地、泊位旋转、迷雾模型和快照恢复。res://tests/cnc4_gdi_skirmish_regression.tscn 756 项为真、错误 0。私有桌面 RTX 5060 Ti 运行 res://tests/ra3_soviet_t1_gpu.tscn，22 个模型非空。refs/ra3-t1-soviet 下留存 t1-final.log、gdi-final.log、xml.md 和 gpu 目录的记录。施工 45% 与卸矿一半使用指定进度采样，水上矿场独立放置。

技能复用了铁潮的伤害和状态实现。牛蛙在目标上方开伞，下降 2 秒为适配值，未还原全程抛物线。燃烧瓶、磁力地雷和静滞效果仍是近似实现。未逐帧比对所有门、变形、水花和施工架高光，未验证每张地图的坡桥、长时间采矿循环、磁盘复开和完整 AI 对战。未打包。
