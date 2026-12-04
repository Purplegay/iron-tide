# v1.00.09.01 · RA3 与 CNC4 递归核对

## 来源与修复

按现有遭遇战名册核对 68 个单位和 32 个建筑。RA3 以起义零售资源和 Uprising XML 交叉核对，CNC4 使用 GDI 原始声明和继承链。采矿站 C4GDI_MINING_STATION 属于项目扩展。原始文件保留不动。没有新增存档字段。

- 选中工程师正常下令时，非战斗单位名单提前拦截攻击。移除错误分类，保留占领，恢复手枪事件及陆地和小艇两个挂点。普通命中回归实测可造成伤害。小艇验证了骨骼存在，未覆盖全部水陆过渡。
- 化学部队沿用 1.00.08.01 的 FX_Squirt_01 喷流和 FX_GunBlast 抛射分工。抛射移除额外染色和扁平替身，按源网格和材质绘制。连续喷流仍以动态三角带近似。核对动员兵投掷、镰刀三处挂点、防空步兵、哨戒炮和双刃。镰刀按序轮换，未模拟三座独立炮塔同时选敌。
- 导入器旧名 MIRVSubProjectile 无法定位起义对象。现读取 SovietAntiStructureVehicleMIRVMiniRocketProjectile 和精英变体，子体使用 SovietV4Trail 与 FX_V4BitsExplosion，替代旧舰载尾迹和大爆炸。分别保留 GroundHitFX 与命中特效，迫击炮按等级解析。OnlyIfOnLand 在水面跳过。重提取后核对旧记录字段保留。
- CNC4 的 JUGGERNAUT 三个位置按 0、1、2 轮换，移动支援爬行者对空 0、1，对地 2、3。MASTODON 副武器使用 AA_L 与 AA_R 实际挂点并由弹体保留，避免退回主炮。防御爬行者移动时没有普通武器，展开后另测。

## 自动化与证据

从工程根使用隔离 Godot 4.7.2 项目副本和独立存档。先运行 res://tests/native_era_audit.tscn 输出 roster.json，然后执行以下命令。报告保留每个对象的来源、边、未解析项、贴图位置、特效引用与文档行号。

```powershell
python -B -X utf8 tools/audit_native_dependencies.py --runtime .validation/recursive1204/native_era_audit/roster.json --report .validation/recursive1204/dependencies.json
```

- 本轮快照找到 99 个原始根，3,738 个不同节点，按对象累计 18,458 条边。5,009 条贴图引用和 1,994 条特效引用通过解析检查。119 份文档命中 287 条候选，包含历史条目与关键词误命中，计数会随文档改变。
- 无头运行 Godot --headless --path <副本> res://tests/native_order_chain_regression.tscn，使用正式选中、攻击命令与分帧推进。60 个作战单位、13 座建筑、两次自主索敌、三种模式切换及移动防御反例共 208 项通过。相同入口运行 ra3_soviet_tech 946、ra3_soviet_t1 453、cnc4_gdi_full_roster_regression 926 项通过。前序快照 native_era_audit 2352、ra3_firing_cycle_audit_regression 432、cnc4_repair_regression 96 项通过。
- 经 tools/windows_isolated_desktop.py 的 run 启动 GPU 场景，IRON_NATIVE_REPORT 指向报告绝对路径。native_texture_load_regression 读取 3053 个资源，含共享目录和立方贴图，错误为零。ra3_soviet_weapon_fx_gpu 80、ra3_3d_stage_fx_regression 20 项通过，cnc4_attack_audit 检查 45 种武器、270 个样本，无失败。日志在 .validation/rec_close10，增补挂点和贴图回读在 gpu2。隔离桌面未激活。

## 特殊处理与未决项

旧 GDI 全阵容记录称地下通道仅占位，当前 cnc4_defense_systems.gd 已实现阵营共享通道。GDI 破损遮罩使用损血比例估算权重。RA3 娜塔莎标记后计时模拟支援，铁锤部分跨阵营对象按同类映射。图遍历不替代逐模块行为、全部升级和技能组合、AI 长局或零售同机位逐像素比对。贴图回读证明资源可用，不证明每个材质槽都在全部状态正确显示。

有 86 条去重后多候选边。原始索引另有 MY_Boat_01b.xml 重复声明、GarrisonableStructureBehaviors.xml 无有效对象和 Templates/Structure.xml 标签不匹配。保留解析诊断，外部声音名另计。以下非音频引用未找到同名定义，不能直接推断为运行错误。

- GDIAircraftO · TriggeredBy → Upgrade_GDIAircraftOPurge
- GDIVehicleL_DamageChunks · PerParticleAttachedSystem → FXDIRT
- GDIVehicleMed_DeathChunks · PerParticleAttachedSystem → FXDIRT
- GDIVehicleN_DeathChunks · PerParticleAttachedSystem → FXDIRT
- SovietAntiVehicleVehicleTech1 · Upgrade → Leech_Cryo_Weapon
- SovietPowerPlant · TriggeredBy → Upgrade_PowerPlantTurbine
- SovietPowerPlantAdvanced · TriggeredBy → Upgrade_PowerPlantTurbine

## 当前名册

| 对象 | 名称 | 原始对象 | 节点数 | 引用数 |
|---|---|---|---:|---:|
| R3APOC | 天启坦克（RA3） | SovietAntiVehicleVehicleTech3 | 99 | 125 |
| R3FUTURE | 未来坦克 X-1（RA3） | AlliedFutureTank | 79 | 97 |
| R3HARBINGER | 先锋武装炮艇（RA3） | AlliedGunshipAircraft | 89 | 119 |
| R3MIRAGE | 幻影坦克（RA3） | AlliedAntiVehicleVehicleTech3 | 76 | 96 |
| R3REAPER | 收割者（RA3） | SovietHeavyWalkerVehicle | 55 | 69 |
| R3REAPERTURRET | 收割者部署炮塔 | SovietHeavyWalkerDeployedTurret | 34 | 37 |
| R3S_AA | 防空炮 | SovietBaseDefenseAir | 52 | 57 |
| R3S_AIR | 机场 | SovietAirfield | 240 | 320 |
| R3S_AKULA | 阿库拉潜艇 | SovietAntiNavyShipTech2 | 80 | 101 |
| R3S_BARR | 兵营 | SovietBarracks | 441 | 729 |
| R3S_BEAR | 战熊 | SovietScoutInfantry | 69 | 86 |
| R3S_BIKE | 迫击炮摩托 | SovietMortarcycle | 98 | 127 |
| R3S_BUNKER | 工程师地堡 | SovietBunker | 37 | 40 |
| R3S_COIL | 磁暴线圈 | SovietBaseDefenseAdvanced | 47 | 53 |
| R3S_CONS | 动员兵 | SovietAntiInfantryInfantry | 87 | 111 |
| R3S_CRANE | 粉碎起重机 | SovietCrane | 1498 | 2668 |
| R3S_DESOL | 化学部队 | SovietDesolatorInfantry | 91 | 108 |
| R3S_DREAD | 无畏舰 | SovietAntiStructureShip | 97 | 121 |
| R3S_DRONE | 恐怖机器人 | SovietScoutVehicle | 71 | 85 |
| R3S_ENG | 工程师 | SovietEngineer | 89 | 108 |
| R3S_FACT | 战车工厂 | SovietWarFactory | 745 | 1175 |
| R3S_FLAK | 防空步兵 | SovietAntiVehicleInfantry | 87 | 107 |
| R3S_FROG | 牛蛙 | SovietAntiAirShip | 71 | 92 |
| R3S_GRIND | 粉碎者 | SovietGrinderVehicle | 66 | 88 |
| R3S_HAMMER | 铁锤坦克 | SovietAntiVehicleVehicleTech1 | 367 | 509 |
| R3S_IRON | 铁幕装置 | SovietSuperWeapon | 46 | 51 |
| R3S_KIROV | 基洛夫空艇 | SovietBomberAircraft | 81 | 103 |
| R3S_LAB | 作战实验室 | SovietTechStructure | 45 | 48 |
| R3S_MCV | 基地车 | SovietMCV | 80 | 102 |
| R3S_MIG | 米格战机 | SovietFighterAircraft | 74 | 86 |
| R3S_MINER | 采矿车 | SovietMiner | 57 | 68 |
| R3S_NAT | 娜塔莎 | SovietCommandoTech1 | 94 | 116 |
| R3S_NAV | 造船厂 | SovietNavalYard | 375 | 577 |
| R3S_POST | 前哨站 | SovietOutpost | 45 | 49 |
| R3S_POWER | 反应堆 | SovietPowerPlant | 48 | 52 |
| R3S_RAY | 黄貂鱼 | SovietAntiNavyShipTech1 | 73 | 95 |
| R3S_REACTOR | 超级反应堆 | SovietPowerPlantAdvanced | 55 | 59 |
| R3S_REF | 矿石精炼厂 | SovietRefinery | 100 | 130 |
| R3S_SENTRY | 哨戒炮 | SovietBaseDefenseGround | 50 | 53 |
| R3S_SICKLE | 镰刀机甲 | SovietAntiInfantryVehicle | 64 | 81 |
| R3S_SPUT | 勘探车 | SovietSurveyor | 58 | 71 |
| R3S_TROOP | 磁暴步兵 | SovietHeavyAntiVehicleInfantry | 78 | 96 |
| R3S_TWIN | 双刃直升机 | SovietAntiGroundAircraft | 85 | 107 |
| R3S_V4 | V4发射车 | SovietAntiStructureVehicle | 104 | 139 |
| R3S_VAC | 真空内爆弹 | SovietSuperWeaponAdvanced | 52 | 58 |
| R3S_WALL | 围墙 | SovietWallPiece | 40 | 45 |
| R3S_YARD | 建造厂 | SovietConstructionYard | 1509 | 2718 |
| R3TESLA | 磁暴坦克（RA3） | SovietAntiVehicleVehicleTech2 | 68 | 87 |
| YURIKO | 百合子 | JapanYurikoTech1 | 99 | 139 |
| C4GDI_TROOPER | 区域装甲兵 | GDIInfantryR | 84 | 108 |
| C4GDI_HUNTER | 猎手坦克 | GDIVehicleV | 80 | 98 |
| C4GDI_TITAN | 泰坦 Mk.II | GDIVehicleAE | 125 | 157 |
| C4GDI_ORCA | 奥卡战机 | GDIAircraftA | 98 | 115 |
| C4GDI_MCV | 移动爬行者 | GDICrawlerBVehicle | 80 | 114 |
| C4GDI_MCV_DEF | 防御移动爬行者 | GDICrawlerAVehicle | 108 | 150 |
| C4GDI_MCV_SUP | 支援悬浮爬行者 | GDICrawlerCVehicle | 104 | 144 |
| C4GDI_BULLDOG | 斗牛犬突击车 | GDIVehicleA | 84 | 104 |
| C4GDI_TALON | 利爪导弹机甲 | GDIVehicleAC | 115 | 150 |
| C4GDI_STRIKER | 打击者激光机甲 | GDIVehicleAD | 99 | 133 |
| C4GDI_WOLF | 狼式重机枪机甲 | GDIVehicleAB | 73 | 92 |
| C4GDI_COMMANDO | GDI 突击队员 | GDICommandoA | 114 | 147 |
| C4GDI_SHOCKWAVE | 冲击波声波车 | GDIVehicleP | 116 | 145 |
| C4GDI_SANDSTORM | 沙暴悬浮导弹车 | GDIVehicleH | 113 | 152 |
| C4GDI_MAMMOTH | 猛犸坦克 Mk.IV | GDIVehicleD | 136 | 181 |
| C4GDI_MASTODON | 乳齿象四足机甲 | GDIVehicleL | 190 | 277 |
| C4GDI_REFRACTOR | 折射棱镜坦克 | GDIVehicleAF | 93 | 114 |
| C4GDI_ENGINEER | GDI 工程师 | GDIInfantryJ | 91 | 117 |
| C4GDI_DOZER | 推土机工兵 | GDIInfantryU | 92 | 116 |
| C4GDI_SPARTAN | 斯巴达坦克 | GDIVehicleY | 110 | 147 |
| C4GDI_LANCER | 区域枪骑兵 | GDIInfantryT | 79 | 105 |
| C4GDI_ENFORCER | 区域执法者 | GDIInfantryS | 93 | 118 |
| C4GDI_DEFENDER | 区域防卫者 | GDIInfantryO | 83 | 110 |
| C4GDI_RAIDER | 区域突袭者 | GDIInfantryV | 86 | 108 |
| C4GDI_ARMADILLO | 犰狳装甲运兵车 | GDIVehicleM | 73 | 89 |
| C4GDI_CAPTAIN | 区域队长 | GDIInfantryW | 66 | 80 |
| C4GDI_RHINO | 犀牛重型火炮 | GDIVehicleAG | 142 | 189 |
| C4GDI_JUGGERNAUT | 主宰者重炮机甲 | GDIVehicleG | 125 | 190 |
| C4GDI_SHEPPARD | 牧羊人轻型坦克 | GDIVehicleAH | 78 | 94 |
| C4GDI_HURRICANE | 飓风武装直升机 | GDIAircraftC | 100 | 119 |
| C4GDI_SPANNER | 扳手维修机 | GDIAircraftO | 91 | 113 |
| C4GDI_PALADIN | 圣骑士拦截机 | GDIAircraftP | 103 | 124 |
| C4GDI_HAMMERHEAD | 锤头鲨炮艇 | GDIAircraftQ | 110 | 133 |
| C4GDI_FIREHAWK | 火鹰战机 | GDIAircraftH | 90 | 103 |
| C4GDI_CONDUCTOR | 导体电磁车 | GDIVehicleAJ | 141 | 165 |
| C4GDI_THUNDERHEAD | 雷暴重型战机 | GDIVehicleAK | 138 | 168 |
| C4GDI_ARCHANGEL | 大天使重型维修舰 | GDIAircraftD | 101 | 129 |
| C4GDI_KODIAK | 科迪亚克空中战列舰 | GDIAircraftF | 119 | 144 |
| C4GDI_CRAWLER | GDI 进攻爬行者基地 | GDICrawlerBStructure | 66 | 80 |
| C4GDI_CRAWLER_DEF | GDI 防御爬行者基地 | GDICrawlerAStructure | 106 | 132 |
| C4GDI_CRAWLER_SUP | GDI 支援爬行者基地 | GDICrawlerCStructure | 80 | 96 |
| C4GDI_GUARDIAN | 守护者火炮 | GDIStructureC | 71 | 84 |
| C4GDI_MISSILE | 导弹防御塔 | GDIStructureD | 79 | 87 |
| C4GDI_BUNKER | GDI 防御碉堡 | GDIStructureB | 61 | 65 |
| C4GDI_TUNNEL | 地下通道网络 | GDIStructureE | 60 | 75 |
| C4GDI_FALCON | 猎鹰多管火箭炮 | GDIStructureF | 91 | 119 |
| C4GDI_FOCUS | 聚焦光束塔 | GDIStructureG | 84 | 95 |
| C4GDI_SKYSTRIKE | 天击火炮堡垒 | GDIStructureH | 60 | 66 |
| C4GDI_CRYSTAL_SHIELD | 水晶护盾塔 | GDIStructureI | 57 | 72 |
| C4GDI_ION_CANNON | 离子炮控制中心 | GDIStructureJ | 75 | 87 |
| C4GDI_MINING_STATION | 自动采集站 | 项目扩展 | 0 | 0 |
