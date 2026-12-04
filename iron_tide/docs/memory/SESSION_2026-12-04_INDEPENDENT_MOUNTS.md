# v1.00.41.00 独立炮位与后台 GPU 验收（2026-12-04）

本条取代 SESSION_2026-12-04_SECONDARY_DOMAINS.md 中同组炮位只能共用目标、未区分转角和发射骨骼，以及坦克 12 项视觉断言仍待 GPU 验证的结论。并行的法国巨炮模型和固定倍率分别记在 42、43。末轮验证在 v1.00.43.00 上运行。

## 依据与改动

- 对照 refs/ea-modding-support/Tiberian Twilight/Xml/GDI 的 Units 和 Crawlers。GDIAircraftF 的六组挂接按 attachgun01–03、ATTACHFRONTAA、ATTACHLEFTAA、ATTACHBACKAA 分别调度。GDIVehicleL 左右舱、GDIVehicleD 基础和升级舱、GDIVehicleAB 双槽、GDIAircraftP 四个反导点、GDIAircraftD 四个光束扇区分开处理。GDIAircraftH 和 GDIAircraftQ 的固定挂点按原序轮换。进攻爬行者按 GDICrawlerBCommonModules 的父级限制选择目标，支援爬行者移动时上下分开，展开时保留 GDICrawlerCStructure 的 AntiAll。
- 起义零售索引 refs/ra3-expansion/uprising/static-manifest-index.json 确认 SovietAntiInfantryVehicle 和对应 Chaingun。转速、角度、挂点取 EA Uprising/Xml/Soviet/Units/SovietAntiInfantryVehicle.xml，前右左转轴为 03、01、02，发射点为 01、02、03。保留既有先锋炮艇模式与收割者分目标技能。原版数据中仅有引用或没有可玩实体的单位未新增。
- extracted/rules.ini 的 FV、SREF 中 TurretCount 不代表同时独立开火。保留尤复既有形态、乘员和武器选择。修正 RA2 三维机枪碉堡和光棱塔正常及受损清单中遗漏的活动部件。附加模型的枢轴依据本地网格与清单定位。
- 代码主要位于 scripts/units/cnc4_mounts.gd、cnc4_secondary.gd、cnc4_gdi_abilities.gd、cnc4_gdi_fx.gd、unit.gd、projectile.gd、cnc4_unit_model.gd、scripts/render/native_unit_model.gd 和 scripts/buildings/cnc4_building_model.gd。角度和转动目标沿用 special 字典。弹体保留发射时的端口和骨骼。未更改正式存档文件。
- 原版数值与项目适配分开看。自动攻击优先分配未占用目标，合法强制目标允许集火。二维平面按方向判断水平扇区，转速用于动画，未按三维俯仰或精确转完时间逐帧阻止开火。同类炮位仍可共享齐射节拍，休闲扫描、同分目标取舍及全部原版帧时序未由零售录像逐帧证实。

## 验证

Godot 4.7.2，独立用户目录。逻辑入口为 --headless --path <隔离副本> --fixed-fps 60 res://tests/<场景>.tscn。GPU 使用 tools/windows_isolated_desktop.py 启动非控制台 Godot，不传 --headless，RTX 5060 Ti，未激活私有桌面。

- .validation/mounts1204-lastGPU/ 下 secondary_domains 168/168，cnc4_attack_audit 53 组、318 个样本零失败，ra3_tank_weapons_regression 64/64。原先的 9 项实时特效、2 项交叉贴图与 1 项骨骼烟雾通过。
- .validation/mounts1204-last/ 下 secondary_domains 127/127、cnc4_repair_regression 96/96、native_order_chain_regression 231/231。支援爬行者此前上炮记录成 0、0、0、0，修复后原断言 0、1、0、1 通过。两套隔离副本与工作区核对 10 个相关脚本和测试文件哈希一致。
- 分阶段回归记录在 .validation/mounts1204-verify/、mounts1204-final/、mounts1204-more/ 与 mounts1204/。native_era_audit 2384/2384，cnc4_gdi_full_roster_regression 977/977，ra3_soviet_t1 435/435，map_render_split_regression 293/293。GPU 炮艇 70/70、收割者 5/5、盖特 89/89。无头零断言未计通过。
- ra3_stage_building_turret_regression 在 GPU 模式读取隐藏的二维材质报错并超时。保留该原始记录，二维路径用 .validation/mounts1204-billboard/ 无头重跑 117/117。原生三维采用 .validation/mounts1204-finalgpu/ra2_batch2_defenses_live_gpu/ 测试，初次发现 ATESLA、GAPILL 的 anim_parts 缺失，补绑后六座正常和受损建筑的 BATCH2_LIVE_RESULT 为 true。未做人工画面对比、打包或重启现有游戏。
