# v1.00.07.00 · RA3 与 C&C4 单位和建筑复核

2026-12-04。Godot 4.7.2 的 native_era_audit 导出 49 个 RA3 和 51 个 C&C4 对象。49 个 RA3 对象匹配 Steam 起义 1.1 StaticStream 清单及对应 EA XML。百合子使用 JapanYurikoTech1 主体，收割者部署后单列建筑。50 个 GDI 原版对象按 EA XML 和继承链核对，自动采集站为项目扩展。99 个对象基础生命与运行时相符，包含 6 个引用 GlobalDefines 常量的爬行者形态。C&C4 包中 22 处原始生命差异由 GameData 加载指挥官配置时覆盖，未修改这批原始值。

## 本次修复与替代关系

- 起义零售 AttributeModifier_ReturnToBase 数据偏移 8 和 60 分别为 30 与 1.25。主动返回机场成功才加速，离开返航状态或到期清除，自动返航不额外触发。替代旧舞台粒子记录中用返航模拟 USER_6 的做法。返航为 USER_1，USER_6 是已取消的规避动作。米格和黄貂鱼的生命从基础版 SDK 的 240、450 改为起义 200、360，导入器和规则检查同步。未改写存档文件。
- 苏军武器导入读取 VeterancyProjectiles。米格、双刃、无畏、V4、阿库拉、基洛夫及化学部队按武器分支读取弹体特效，英雄级才切换。V4 多弹头母弹保持独立。原库既有条目校验无变动。等距地图对实心弹体用首个网格、原 UV 和贴图按 32 方位投影，投影系数改变时清缓存。关闭透明混合和裁切的贴图按不透明材质读取，修复燃烧瓶消失。透视舞台保留三维网格。
- SovietPowerGlow 补高度偏移、颜色变化和角速度。工厂及精炼厂烟雾补重力、透明度关键帧与初帧，蒸汽校正寿命和旋转。施工、断电、恢复、损伤与生产分支由测试覆盖。
- 收割者本体和部署炮塔的火控预热和热量衰减使用原生秒。测试将真实帧时间换算为物理步时间，保留两秒 120 帧断言。盟军回血测试也按物理步时间输入。天启测试在碰撞调整后重新瞄准，炮口明暗采样各等待完整帧。
- GDI 猛犸第四槽按 GDIVehicleD.xml 使用 FXTauntWeapon01、射程 250、光束 2 秒和嘲讽 2.5 秒。反向纹理、无滚动、自发光 4，跟随目标和发射方，保留扩展主动护盾半径 280。同步修正舞台脚本类型推断。

## 验证和边界

从仓库根运行 python -B tools/audit_native_rosters.py --runtime <native_era_audit 的 roster.json> --report <objects.json>。复用 v1.00.06.01 的三份 XML 内存修正，原件不变。100 个对象、0 解析错误、0 清单问题。另跑 python -B tools/compile_native_combat.py、python -B tools/cnc4/compile_commander.py、python -B tools/cnc4/test_source_xml.py 和 node tools/check-cross-economy.mjs，均通过。

隔离用户目录运行 Godot --headless --path <隔离工程> res://tests/<场景>.tscn。native_era_audit 2352、ra3_soviet_tech 934、ra3_soviet_t1 453、ra3_stage_particles 694、ra3_reaper_cooldown_regression 242、ra3_lifecycle_audit_regression 44、ra3_firing_cycle_audit_regression 432、map_render_split_regression 55、cnc4_gdi_full_roster_regression 926（最终复测包含 3 个弧线节点、2 架火鹰和空袭贴花，见 .validation/parity1204_finish）、cnc4_repair_regression 96 均通过。

使用 tools/windows_isolated_desktop.py 在未激活的隔离桌面运行 RTX 5060 Ti OpenGL。两作三维舞台分别通过 20 和 39 项。苏军武器 47 项含 11 种弹体两方向像素。建筑 72 状态、模型材质 52 个样本、模型分辨率 37 项、武器分辨率 12 项、着色器 19 项通过。C&C4 攻击审计 45 套、270 样本零失败。各专项分批运行，详录在仓库 .validation/parity1204_*。未打包。

下表按 XML 直接声明计数，C&C4 的继承模块另在 JSON 的 modules 中。零项可能来自继承、武器外置或项目扩展。检查清单、命名对应和运行样本无法证明全部 2300 个 GDI 模块都与原引擎逐帧相同。等距投影没有复制原三维光照，建筑使用 Godot 粒子近似。未做每个单位与零售引擎同机位逐像素、全部技能排列或旧档长局验收。

## 化学部队喷流

v1.00.08.01。起义 SovietDesolatorInfantry 的 1 槽使用 FX_Squirt_01，2 槽使用 FX_GunBlast，FX_Squirt_02 在 XML 注释内。修正通用挂点回退及持续喷流取上帧位置。喷射按 Weapon_EP1.xml 中 ActivateStreamNugget 持续 1 秒，切换抛射或来源死亡时停止，移除喷射误用的 BlatHit。保留绿色滴液和云雾，伤害和冷却不变。

两种视图共用 FXCorrupterStream 原贴图和 StreamDraw 参数。半径 1.5、弧高系数 0.0625、UVWorldSize 与 Velocity 均为 100。Godot 以连续三角带和滚动纹理近似原版流体，未复刻零售 Stream.fx 的四边管体和逐像素光照。原贴图颜色不能直接证明原引擎最终混色。

隔离桌面 ra3_soviet_weapon_fx_gpu 修复前 52 项失败 5 项。追加像素、转向和切换测试后发现更新顺序偶发偏差，改为绘制时取骨骼。最终 57 项全过，日志在 .validation/desol_draw1204/gpu。无头 ra3_soviet_tech 在最后一次绘制时序修正前通过 934 项。未改 RA2 DESO。

## 全量清单

| 来源 | 对象 | 名称 | 类型 | 原版对象 | 运行生命 | 绘制声明 | 武器模板 | 技能模板 | 粒子挂点声明 |
|---|---|---|---|---|---:|---:|---:|---:|---:|
| RA3 | R3APOC | 天启坦克（RA3） | 单位 | SovietAntiVehicleVehicleTech3 | 3000 | 7 | 3 | 1 | 10 |
| RA3 | R3FUTURE | 未来坦克 X-1（RA3） | 单位 | AlliedFutureTank | 3000 | 8 | 2 | 1 | 4 |
| RA3 | R3HARBINGER | 先锋武装炮艇（RA3） | 单位 | AlliedGunshipAircraft | 5000 | 3 | 2 | 1 | 12 |
| RA3 | R3MIRAGE | 幻影坦克（RA3） | 单位 | AlliedAntiVehicleVehicleTech3 | 500 | 7 | 2 | 2 | 8 |
| RA3 | R3REAPER | 收割者（RA3） | 单位 | SovietHeavyWalkerVehicle | 600 | 1 | 0 | 1 | 7 |
| RA3 | R3REAPERTURRET | 收割者部署炮塔 | 建筑 | SovietHeavyWalkerDeployedTurret | 900 | 2 | 0 | 0 | 4 |
| RA3 | R3S_AA | 防空炮 | 建筑 | SovietBaseDefenseAir | 2000 | 4 | 1 | 0 | 13 |
| RA3 | R3S_AIR | 机场 | 建筑 | SovietAirfield | 1800 | 10 | 0 | 1 | 39 |
| RA3 | R3S_AKULA | 阿库拉潜艇 | 单位 | SovietAntiNavyShipTech2 | 1250 | 1 | 4 | 1 | 16 |
| RA3 | R3S_BARR | 兵营 | 建筑 | SovietBarracks | 1250 | 5 | 0 | 0 | 13 |
| RA3 | R3S_BEAR | 战熊 | 单位 | SovietScoutInfantry | 150 | 2 | 1 | 1 | 18 |
| RA3 | R3S_BIKE | 迫击炮摩托 | 单位 | SovietMortarcycle | 300 | 2 | 2 | 1 | 9 |
| RA3 | R3S_BUNKER | 工程师地堡 | 建筑 | SovietBunker | 1500 | 2 | 0 | 0 | 3 |
| RA3 | R3S_COIL | 磁暴线圈 | 建筑 | SovietBaseDefenseAdvanced | 2000 | 5 | 1 | 0 | 10 |
| RA3 | R3S_CONS | 动员兵 | 单位 | SovietAntiInfantryInfantry | 100 | 4 | 2 | 1 | 14 |
| RA3 | R3S_CRANE | 粉碎起重机 | 建筑 | SovietCrane | 1500 | 5 | 0 | 1 | 20 |
| RA3 | R3S_DESOL | 化学部队 | 单位 | SovietDesolatorInfantry | 900 | 3 | 2 | 1 | 7 |
| RA3 | R3S_DREAD | 无畏舰 | 单位 | SovietAntiStructureShip | 1500 | 1 | 1 | 1 | 26 |
| RA3 | R3S_DRONE | 恐怖机器人 | 单位 | SovietScoutVehicle | 50 | 5 | 4 | 1 | 11 |
| RA3 | R3S_ENG | 工程师 | 单位 | SovietEngineer | 50 | 3 | 1 | 1 | 20 |
| RA3 | R3S_FACT | 战车工厂 | 建筑 | SovietWarFactory | 3200 | 7 | 0 | 0 | 15 |
| RA3 | R3S_FLAK | 防空步兵 | 单位 | SovietAntiVehicleInfantry | 100 | 2 | 3 | 1 | 11 |
| RA3 | R3S_FROG | 牛蛙 | 单位 | SovietAntiAirShip | 300 | 1 | 1 | 1 | 6 |
| RA3 | R3S_GRIND | 粉碎者 | 单位 | SovietGrinderVehicle | 1200 | 3 | 4 | 1 | 21 |
| RA3 | R3S_HAMMER | 铁锤坦克 | 单位 | SovietAntiVehicleVehicleTech1 | 550 | 18 | 22 | 1 | 5 |
| RA3 | R3S_IRON | 铁幕装置 | 建筑 | SovietSuperWeapon | 5000 | 5 | 0 | 1 | 16 |
| RA3 | R3S_KIROV | 基洛夫空艇 | 单位 | SovietBomberAircraft | 6000 | 2 | 1 | 1 | 9 |
| RA3 | R3S_LAB | 作战实验室 | 建筑 | SovietTechStructure | 2000 | 4 | 0 | 0 | 17 |
| RA3 | R3S_MCV | 基地车 | 单位 | SovietMCV | 5000 | 4 | 0 | 1 | 19 |
| RA3 | R3S_MIG | 米格战机 | 单位 | SovietFighterAircraft | 200 | 2 | 1 | 1 | 8 |
| RA3 | R3S_MINER | 采矿车 | 单位 | SovietMiner | 500 | 4 | 0 | 1 | 8 |
| RA3 | R3S_NAT | 娜塔莎 | 单位 | SovietCommandoTech1 | 300 | 6 | 3 | 2 | 27 |
| RA3 | R3S_NAV | 造船厂 | 建筑 | SovietNavalYard | 3200 | 6 | 0 | 0 | 14 |
| RA3 | R3S_POST | 前哨站 | 建筑 | SovietOutpost | 500 | 2 | 0 | 0 | 8 |
| RA3 | R3S_POWER | 反应堆 | 建筑 | SovietPowerPlant | 1000 | 4 | 0 | 0 | 22 |
| RA3 | R3S_RAY | 黄貂鱼 | 单位 | SovietAntiNavyShipTech1 | 360 | 4 | 2 | 1 | 13 |
| RA3 | R3S_REACTOR | 超级反应堆 | 建筑 | SovietPowerPlantAdvanced | 4000 | 4 | 0 | 0 | 25 |
| RA3 | R3S_REF | 矿石精炼厂 | 建筑 | SovietRefinery | 2500 | 6 | 0 | 0 | 26 |
| RA3 | R3S_SENTRY | 哨戒炮 | 建筑 | SovietBaseDefenseGround | 625 | 5 | 1 | 0 | 16 |
| RA3 | R3S_SICKLE | 镰刀机甲 | 单位 | SovietAntiInfantryVehicle | 450 | 8 | 1 | 1 | 4 |
| RA3 | R3S_SPUT | 勘探车 | 单位 | SovietSurveyor | 500 | 3 | 0 | 1 | 7 |
| RA3 | R3S_TROOP | 磁暴步兵 | 单位 | SovietHeavyAntiVehicleInfantry | 200 | 2 | 2 | 1 | 10 |
| RA3 | R3S_TWIN | 双刃直升机 | 单位 | SovietAntiGroundAircraft | 500 | 3 | 2 | 0 | 5 |
| RA3 | R3S_V4 | V4发射车 | 单位 | SovietAntiStructureVehicle | 400 | 2 | 2 | 1 | 4 |
| RA3 | R3S_VAC | 真空内爆弹 | 建筑 | SovietSuperWeaponAdvanced | 5000 | 5 | 0 | 1 | 23 |
| RA3 | R3S_WALL | 围墙 | 建筑 | SovietWallPiece | 300 | 1 | 0 | 0 | 0 |
| RA3 | R3S_YARD | 建造厂 | 建筑 | SovietConstructionYard | 5000 | 4 | 0 | 1 | 17 |
| RA3 | R3TESLA | 磁暴坦克（RA3） | 单位 | SovietAntiVehicleVehicleTech2 | 750 | 2 | 2 | 1 | 10 |
| RA3 | YURIKO | 百合子 | 单位 | JapanYurikoTech1 | 350 | 2 | 0 | 0 | 5 |
| CNC4 | C4GDI_TROOPER | 区域装甲兵 | 单位 | GDIInfantryR | 225 | 2 | 1 | 1 | 34 |
| CNC4 | C4GDI_HUNTER | 猎手坦克 | 单位 | GDIVehicleV | 900 | 1 | 1 | 0 | 4 |
| CNC4 | C4GDI_TITAN | 泰坦 Mk.II | 单位 | GDIVehicleAE | 900 | 5 | 1 | 0 | 12 |
| CNC4 | C4GDI_ORCA | 奥卡战机 | 单位 | GDIAircraftA | 600 | 6 | 1 | 0 | 23 |
| CNC4 | C4GDI_MCV | 移动爬行者 | 单位 | GDICrawlerBVehicle | 3000 | 2 | 0 | 0 | 4 |
| CNC4 | C4GDI_MCV_DEF | 防御移动爬行者 | 单位 | GDICrawlerAVehicle | 3000 | 3 | 2 | 0 | 40 |
| CNC4 | C4GDI_MCV_SUP | 支援悬浮爬行者 | 单位 | GDICrawlerCVehicle | 2000 | 4 | 2 | 0 | 40 |
| CNC4 | C4GDI_BULLDOG | 斗牛犬突击车 | 单位 | GDIVehicleA | 350 | 4 | 2 | 1 | 5 |
| CNC4 | C4GDI_TALON | 利爪导弹机甲 | 单位 | GDIVehicleAC | 450 | 1 | 4 | 0 | 14 |
| CNC4 | C4GDI_STRIKER | 打击者激光机甲 | 单位 | GDIVehicleAD | 450 | 5 | 2 | 0 | 7 |
| CNC4 | C4GDI_WOLF | 狼式重机枪机甲 | 单位 | GDIVehicleAB | 900 | 6 | 2 | 1 | 3 |
| CNC4 | C4GDI_COMMANDO | GDI 突击队员 | 单位 | GDICommandoA | 750 | 1 | 3 | 3 | 50 |
| CNC4 | C4GDI_SHOCKWAVE | 冲击波声波车 | 单位 | GDIVehicleP | 900 | 4 | 2 | 0 | 14 |
| CNC4 | C4GDI_SANDSTORM | 沙暴悬浮导弹车 | 单位 | GDIVehicleH | 825 | 1 | 2 | 1 | 10 |
| CNC4 | C4GDI_MAMMOTH | 猛犸坦克 Mk.IV | 单位 | GDIVehicleD | 2100 | 4 | 3 | 0 | 6 |
| CNC4 | C4GDI_MASTODON | 乳齿象四足机甲 | 单位 | GDIVehicleL | 1800 | 1 | 2 | 1 | 6 |
| CNC4 | C4GDI_REFRACTOR | 折射棱镜坦克 | 单位 | GDIVehicleAF | 1200 | 6 | 1 | 1 | 4 |
| CNC4 | C4GDI_ENGINEER | GDI 工程师 | 单位 | GDIInfantryJ | 150 | 3 | 2 | 1 | 45 |
| CNC4 | C4GDI_DOZER | 推土机工兵 | 单位 | GDIInfantryU | 200 | 2 | 3 | 4 | 3 |
| CNC4 | C4GDI_SPARTAN | 斯巴达坦克 | 单位 | GDIVehicleY | 600 | 3 | 1 | 0 | 6 |
| CNC4 | C4GDI_LANCER | 区域枪骑兵 | 单位 | GDIInfantryT | 225 | 5 | 2 | 1 | 6 |
| CNC4 | C4GDI_ENFORCER | 区域执法者 | 单位 | GDIInfantryS | 225 | 3 | 2 | 2 | 21 |
| CNC4 | C4GDI_DEFENDER | 区域防卫者 | 单位 | GDIInfantryO | 225 | 1 | 1 | 1 | 32 |
| CNC4 | C4GDI_RAIDER | 区域突袭者 | 单位 | GDIInfantryV | 500 | 3 | 2 | 3 | 33 |
| CNC4 | C4GDI_ARMADILLO | 犰狳装甲运兵车 | 单位 | GDIVehicleM | 1600 | 4 | 1 | 0 | 5 |
| CNC4 | C4GDI_CAPTAIN | 区域队长 | 单位 | GDIInfantryW | 750 | 6 | 1 | 2 | 35 |
| CNC4 | C4GDI_RHINO | 犀牛重型火炮 | 单位 | GDIVehicleAG | 2000 | 3 | 1 | 1 | 16 |
| CNC4 | C4GDI_JUGGERNAUT | 主宰者重炮机甲 | 单位 | GDIVehicleG | 960 | 1 | 2 | 1 | 12 |
| CNC4 | C4GDI_SHEPPARD | 牧羊人轻型坦克 | 单位 | GDIVehicleAH | 660 | 4 | 1 | 0 | 5 |
| CNC4 | C4GDI_HURRICANE | 飓风武装直升机 | 单位 | GDIAircraftC | 600 | 8 | 2 | 2 | 20 |
| CNC4 | C4GDI_SPANNER | 扳手维修机 | 单位 | GDIAircraftO | 120 | 6 | 1 | 3 | 18 |
| CNC4 | C4GDI_PALADIN | 圣骑士拦截机 | 单位 | GDIAircraftP | 650 | 9 | 5 | 1 | 20 |
| CNC4 | C4GDI_HAMMERHEAD | 锤头鲨炮艇 | 单位 | GDIAircraftQ | 1000 | 6 | 2 | 2 | 29 |
| CNC4 | C4GDI_FIREHAWK | 火鹰战机 | 单位 | GDIAircraftH | 500 | 3 | 2 | 1 | 11 |
| CNC4 | C4GDI_CONDUCTOR | 导体电磁车 | 单位 | GDIVehicleAJ | 450 | 4 | 1 | 2 | 19 |
| CNC4 | C4GDI_THUNDERHEAD | 雷暴重型战机 | 单位 | GDIVehicleAK | 1100 | 7 | 4 | 1 | 20 |
| CNC4 | C4GDI_ARCHANGEL | 大天使重型维修舰 | 单位 | GDIAircraftD | 600 | 5 | 4 | 3 | 24 |
| CNC4 | C4GDI_KODIAK | 科迪亚克空中战列舰 | 单位 | GDIAircraftF | 1500 | 13 | 2 | 1 | 59 |
| CNC4 | C4GDI_CRAWLER | GDI 进攻爬行者基地 | 建筑 | GDICrawlerBStructure | 3000 | 2 | 0 | 0 | 21 |
| CNC4 | C4GDI_CRAWLER_DEF | GDI 防御爬行者基地 | 建筑 | GDICrawlerAStructure | 3000 | 3 | 2 | 0 | 4 |
| CNC4 | C4GDI_CRAWLER_SUP | GDI 支援爬行者基地 | 建筑 | GDICrawlerCStructure | 2000 | 3 | 1 | 0 | 7 |
| CNC4 | C4GDI_GUARDIAN | 守护者火炮 | 建筑 | GDIStructureC | 500 | 1 | 2 | 0 | 4 |
| CNC4 | C4GDI_MISSILE | 导弹防御塔 | 建筑 | GDIStructureD | 450 | 2 | 1 | 0 | 4 |
| CNC4 | C4GDI_BUNKER | GDI 防御碉堡 | 建筑 | GDIStructureB | 700 | 3 | 1 | 0 | 7 |
| CNC4 | C4GDI_TUNNEL | 地下通道网络 | 建筑 | GDIStructureE | 600 | 4 | 0 | 0 | 7 |
| CNC4 | C4GDI_FALCON | 猎鹰多管火箭炮 | 建筑 | GDIStructureF | 750 | 2 | 2 | 1 | 7 |
| CNC4 | C4GDI_FOCUS | 聚焦光束塔 | 建筑 | GDIStructureG | 850 | 5 | 1 | 1 | 7 |
| CNC4 | C4GDI_SKYSTRIKE | 天击火炮堡垒 | 建筑 | GDIStructureH | 900 | 1 | 1 | 0 | 5 |
| CNC4 | C4GDI_CRYSTAL_SHIELD | 水晶护盾塔 | 建筑 | GDIStructureI | 500 | 2 | 0 | 1 | 5 |
| CNC4 | C4GDI_ION_CANNON | 离子炮控制中心 | 建筑 | GDIStructureJ | 1125 | 1 | 0 | 1 | 52 |
| CNC4 | C4GDI_MINING_STATION | 自动采集站 | 建筑 | 项目扩展 | 800 | 0 | 0 | 0 | 0 |
