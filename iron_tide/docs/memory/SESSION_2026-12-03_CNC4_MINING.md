# v0.37 · 2026-12-03 · C&C4 GDI 采矿适配

适用于 IronTide 81f9897e 工作区及本次本地改动。此记录取代旧版“GDI 纯靠爬行者补给”的经济说明。EA 原版资源来自 ResourceStructure.xml 与 GDIScoutDrone.xml，采矿行为和资金规则由 IronTide 定义。原来的 22 个 XML 对象统计不包含独立采集站或表现用无人机。

## 玩家规则

- 三系展开的爬行者均可生产自动采集站。造价 1000，原生工时 10 秒，需在可采矿藏 300 范围内，己方站间距至少 300。保留地形、占用和水域检查。站点不提供普通建筑扩建范围，爬行者收起后仍采矿。
- 一站一机，单程 2 秒。装载时按资源点现存库存提取，允许同一矿种在目标周围 130 内的矿格补足一趟，均受站点 300 范围约束。红警原生矿格最后一层不计价。每趟金矿上限 200，宝石上限 300。回站才入账，满载时每原生分钟 3000 或 4500。矿车先取空目标则空返，矿藏再生后重试。无人机是站点附属模型，无独立生命或人口。
- 移动补给每 2 秒 30，展开 T1/T2/T3 为 60/80/100。没有矿点的地图保留展开 120/155/195。曾出现矿点的地图耗尽后不切换补贴。难度加成沿用现有资金结算。水晶仍只走补给系统。
- 单敌方和多阵营控制器按已探索矿点从近到远选址，支付建造费，放置前复查，成功后等待 28 原生秒再考虑下一处。无可用点时退回已付款。闲置部队可支援受威胁的远矿或运送水晶，科技检查沿用原版升级点门槛。
- 站内航程、货物和矿图标记使用现有 special 与 allied_state 存档。旧战局没有这些键时按当前地图初始化，不重写其他阵营或局外档案。

## 复查

- 原版资源提取入口为 `node tools/cnc4/extract_gdi_prototype.mjs --mining-only`。站体使用 TB_PRSTRUCTURE，复用 CPTR 和 IDLA，图标取自 Portrait_ResourceStructure。无人机使用 GDIAIRCRAFTZ，飞行轨迹和货物标识由游戏驱动，材质沿用 CNC4 GDI shader。
- Godot 4.7.2 后台使用隔离的 APPDATA。运行 `--headless --path iron_tide --quit-after 1000 res://tests/cnc4_mining_regression.tscn` 和 `res://tests/cnc4_gdi_skirmish_regression.tscn`。日志位于 `refs/cnc4-gdi/xml-parity-20261203/`。
- 独立桌面运行 `res://tests/cnc4_gdi_visual_capture.tscn` 的 mining 和 mining_ra3 两个模式。RTX 5060 Ti 画面见该目录下的 gpu/mining.png 和 gpu/mining_ra3.png。实看站体、图标、载货机和地图位置。未逐帧比对动画，未验收所有地图和长局经济平衡。
- 采矿专项 45/45，原有 GDI 回归 757/757。海岸测试覆盖实际建造、单敌方两站、护矿、矿区耗尽与补采、货物读档、三档收入和水晶派遣。yr_crctbrd 验证三方局二次扩张、原生末层及防御系入口，ra3_infinity_isle 验证支援系入口和 AI 回款。测试显式推进生产与航程，水晶拾取和交付环节移动测试单位至目标点，未进行全程自主寻路验收。
