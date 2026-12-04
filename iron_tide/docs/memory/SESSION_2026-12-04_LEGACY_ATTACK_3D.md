# v1.00.22.00 · 二维攻击特效在三维战场的表现

> 后续 [v1.00.23.01 完整复验](SESSION_2026-12-04_ATTACK_REGRESSION.md) 已通过 83/83。下文 13 套失败为初测记录。

本轮于 2026-12-04 在 IronTide 开发工程实施。并行工作随后更新了版本号，保留其版本和改动。测试使用工作目录中的代码，按每个场景实际运行结果记录。跨批次有并行更新，不能当作同一冻结版本的全仓验收。

## 现象与改动

多功能步兵车和部署后的重装大兵都使用 DRAGON。旧实现把已经叠加等距美术高度的尾迹再按地面投影，同时单独抬高弹头，仅按平面朝向选图。此前“出现 SHP 和尾迹即通过”的结论只说明绘制过，无法证明二者重合。三维舞台现使用独立表现层，此结论替代该旧判断。

- scripts/world/legacy_attack_3d.gd 和 ra3_stage_projectiles.gd 统一传统弹体的显示归属。普通导弹、炮弹、投弹、鱼雷用几何体，特殊图像使用有深度的 Sprite3D。每个弹体只归一层。尾迹沿舞台三维轨迹采样，镜头旋转时更新带宽朝向，分离时继承原路径。大型弹优先原生载具，缺资源时使用回退模型。发射井按阶段显示。
- scripts/world/ra3_stage_feedback.gd、ra3_stage_2d_fx.gd、ra3_stage_ra3_fx.gd 和 ra3_world_3d_stage.gd 负责原生、传统特效和投影边界。光束及特效优先使用挂点或保存的世界坐标，磁电波、幽浮吸取、电弧等保留专用投影。三维渲染接管枪火、爆炸、火花、命中闪光和部分皮肤特效。
- scripts/core/effects.gd、ra2_fx.gd、rifle_fx_batch.gd，scripts/units/projectile.gd、projectile_visual.gd、commando_shot_fx.gd、unit.gd 和 scripts/buildings/building.gd 传递临时表现数据。未修改伤害、射程、命中判定、存档格式和二维绘制公式。
- tests/legacy_attack_3d_regression.tscn 及同名脚本为新增专项。tests/ra3_projected_fx.gd 按实例查当前弹体，tests/ra3_stage_2d_fx_regression.gd 固定样本并分别检查模型、二维回退和移动挂点。tests/weapon_look_regression.gd 通过 RA2Art.sprite_image 获取按需加载的图像。

## 验证

使用 Godot 4.7.2，命令为 Godot_v4.7.2-stable_win64.exe --headless --path <隔离工程> --fixed-fps 60 --log-file <日志> res://tests/<场景>.tscn。GPU 复测用 tools/windows_isolated_desktop.py 的 run 入口，在不激活的独立桌面上运行，去掉 --headless。测试存档、报告独立于玩家目录。性能统计与业务断言目录分开，避免统计器把测试结果当作计时报告。

新增专项覆盖 49 条基础配置的渲染分流、轨迹、镜头、淡出节点、投弹、空中命中与模型归属。GPU 96 项通过。两次切换弹体可见性时，多功能步兵车变化 652 像素，重装大兵变化 686 像素。像素检查只证明指定取样处确实画出弹体。混合特效场景 29 项、建筑旋转与挂点 117 项、CNC4 39 项、RA3 20 项通过。CNC4 投射测试三个飞行采样点可见，三次清理后残留为零。

## 验收范围

单位无命名挂点时，使用模型边界、角色高度或默认高度近似。部分专用电弧、波纹和皮肤仍使用投影绘制。没有逐单位做全镜头主观观感验收，也未对所有效果做零售版本逐帧比对。回归范围为本次攻击表现及关联战斗、地图和界面场景。未打包，未提交。

## 未通过项

共 83 套，70 套通过，13 套未通过。日志和逐项判定保存在仓库根 .validation/stagefx-dec04/report.md。以下是实际失败点，未取得改动前的同快照对照，不能把全部失败归因为本次修改或既有问题。

| 用例 | 失败点 |
|---|---|
| apoc_fire_fx_regression | 原生粒子数量、参数、子步推进与参考不符 |
| chronicles_fps_loading_and_weapon_regression | 高度图 JSON 解析报错 |
| chronicles_fps_ra3_building_fx_regression | 高度图 JSON 解析报错 |
| combat_load_regression | 压力场景生成单位为空，未跑完全部规模 |
| combat_stance_regression | 指令面板位置和点击范围 |
| missile_flight_equivalence_regression | V3 和无畏舰飞行积分与参考不一致 |
| ra3_lethal_beam_regression | 致死光束的时长、残留和散射端点 |
| ra3_mirage_aim_regression | 转向及首发时序 |
| ra3_tesla_hero_regression | 业务断言通过，阴影创建时渲染场景为空 |
| stage_status_regression | 载具贴图和抬升状态断言 |
| superweapon_alert_regression | 真空内爆弹计时和预警 |
| unit_muzzle_regression | 二维模型朝向、发射点、点击像素 |
| yr_vehicle_death_regression | 残片友伤与卧倒减伤 |
