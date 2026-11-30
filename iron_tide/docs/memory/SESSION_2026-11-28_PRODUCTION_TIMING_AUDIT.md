# 0.33 生产工期盘点：战车工厂与盟军首关

本轮只核价、计时和跑回归，没有修改游戏规则、玩家存档、版本号或玩家版本日记。范围为当前红警2规则遭遇战三方基础目录、扩展模式额外条目及尤复盟军首关 `yr_allied_first`；不是原版 RA2 1.006 或 RA3 全目录。

## 事实源与计时口径

- 尤复零售 `expandmd01.mix / rulesmd.ini` SHA-256 `3d341ef8a13a4b5ab24af2eef48ac94931ac2bb87d950fe3330a07e2d25672ef`；盟军首关 `mapsmd03.mix / ALL01UMD` SHA-256 `dee38769f2247a85908705486c175ef14a4cf90437899defe7c8b4c0d1c51fb0`。两份提取位于 `.validation/allied-ends-20261126/source/`，哈希本轮重算一致。RA3 SDK 直接比对 `AlliedWarFactory.xml` 20 秒、`AlliedBarracks.xml` 10 秒、`AlliedAntiInfantryInfantry.xml` 5 秒、`AlliedEngineer.xml` 10 秒；苏军战车工厂沿用此 20 秒参考是项目映射，不是苏军 XML 的 `BuildTime`。
- `GameData.ra2_build_time` 把 `BuildSpeed=.7` 换成每 1000 造价 42 规则秒，再乘单位工时倍率等。`BattleClock.production_scale`：未映射默认 ÷2，映射用 `max(规则工时/4, RA3参考秒)`；NAWEAP、NAREFN 继承对应盟军映射，YAWEAP/YAREFN 没有。独立 RA3 扩展单位直接用数据秒数。`Building.production_work_rate`、`Battle.structure_work_rate` 在此基础上应用电力等修正。受资金供给、额外工厂、多人/成长、先前排队、出口等影响的时间不能拿纯队列基准代替。
- CSV 的当前列以 1×、资金足、单设施为基准，可选显示最低电力速率 0.5 的推算，以及 3× 理论时间；建筑完成指进入待摆放，不含选址和落地动画。零售列为同一线性工时用 15 刻基准换算到 30/60 刻每秒的参考值，不是零售实机计时，不含引擎离散步进与特殊项目。围墙的零售时间留空。三座建造场为部署形态，不是独立建造卡，原始工时仅用于识别数据。基础目录 70 个单位 + 51 项建筑/防御，另 3 个建造场形态及 6 个扩展单位，共 130 行。比较的零售同名条目无缺失；盟军警犬 `DOG` 对应零售 `ADOG`，苏联 `SOV_DOG` 对应零售 `DOG`。扩展模式共同项目的无加成基准与红警2规则相同。

## 发现与优先级

1. 同价 2000、同工时 84，盟军 GAWEAP、苏军 NAWEAP 有电各 21 秒，尤里 YAWEAP 有电 42 秒。最低电力速率下分别是 42、42、84 秒。若反馈的是建筑而非出车，要先分开这两类。矿场亦有同类分档；盟苏精炼场各 21 秒，YAREFN 展开形态的建筑项 42.2625 秒，SMIN 走车厂路线 29.4 秒。
2. 车厂出车不随车厂建筑归类而统一：灰熊 11.025 秒、多功能步兵战斗车 10 秒、犀牛 24.57 秒、狂风 14.7 秒；不应把犀牛慢归因于车厂建筑的 21 秒。盟军矿车 20 秒、苏军矿车 29.4 秒。灰熊用映射，犀牛未映射；是否采用统一节奏属平衡决策。
3. `ALL01UMD` 原图 Americans 科技 3，开局预置 GAPILE、GAWEAP、任务雷达 GASPYSAT、五名 E1 和一名 ENGINEER，无 GACNST；飞行兵需兵营和雷达，由兵营出，不占停机位。项目开局读取的雷达能满足其前置，不能造入侵者是因为没有可供生产的空指部。建造车厂仍缺建造场；开局使用现成车厂。
4. `ALL01UMD [General]` 明确 `MinLowPowerProductionSpeed=1.0`、`MaxLowPowerProductionSpeed=1.0`；当前通用 `Battle.power_build_factor` 仍用 0.5–0.8，测试开局电力 0/736、生产折半。优先建议做本关专属的生产速率覆盖，不能直接清除缺电状态：雷达、防御和任务供电判定仍要独立核对。原图还把 MTNK、HTNK、LTNK 的 `BuildTimeMultiplier` 各覆盖为 1.0；当前项目仍用全局规则，修正地图倍率和修正电力要各自验。若走任务兜底工程师空降，不算入兵营生产。原图及当前移植的工程师援军入口见 `ALLIED01_MAP50` 和 `allied_first_field_driver.gd`。

## 验证与复跑

- Godot 4.7.2 隐藏无头、独立 user://，未启用 GM 秒造。冻结正式 `battle.tscn`，跳过设施展开等待，在真实兵营/车厂逐单 `enqueue`，以 0.025 秒手动推进真实生产队列，并记 HUD、扣费与完成。普通自动保存与远征 checkpoint 没有运行（冻结场景、非远征）；不是性能采样。
- 首关开局低电与模拟足电各跑 4 单，8/8 接单并完成：美国大兵 10/5 秒（200）、工程师 20/10 秒（500）、火箭飞行兵 25.2/12.6 秒（600）、灰熊 22.05/11.025 秒（700）。模拟足电是对照，不是走占电厂流程。既有 `tests/war_factory_timing_regression.tscn` 重跑 48/48，两种模式的盟苏车厂和精炼场均验证正常供电时 HUD 21 秒、20.9 秒未完成、21 秒就绪与总扣 2000。两个进程退出码 0、stderr 均空。
- 数据、脚本、日志和 CSV 在 `.validation/production-audit-20261128/`（本地）。复跑时在外部临时项目挂载工程的脚本/资源/导入缓存，用独立 `config/custom_user_dir_name`，复制 `production_audit.gd/.tscn` 到临时项目根，设置 `IRON_TIDE_REPORT_DIR` 后以 `--headless --path <临时项目> res://production_audit.tscn` 生成 `catalog.json`。然后 `node .validation/production-audit-20261128/production_csv.mjs <catalog.json> <rulesmd.ini> <all01umd.map.map> <输出.csv>`。其余目录项是运行时数据核算，不代表逐项出厂；未进行零售实机、首关整关自然游玩、低帧率墙钟、占电厂前后实跑或放置后施工动画计时。
