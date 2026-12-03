# v0.38 CNC4 单位技能范围与支援预览

2026-12-03。沿用 scripts/ui/support_target_overlay.gd 的 2D 等距绘制和 3D 地表投影。单位技能从选中单位的悬停槽或瞄准槽取得，指挥官支援仍走原入口。scripts/world/ra3_stage_2d_fx.gd 的旧分支会读取 Ability 不具备的字段，CNC4 由支援层独立绘制。scripts/world/battle.gd 确认 CNC4 单位技能时沿用点击传入的世界坐标，避免 3D 落点被 2D 鼠标位置覆盖。

跃迁、静滞场和四枚布雷按实际射程截断，跃迁还查找可达位置。抑制力场和电解投射器超距标红。炸药包以可见有效目标的碰撞半径判定。自身范围使用悬停预览，多落点按朝向展开，地雷内圈 34 为触发距离，外圈 52 为效果范围。无范围的自身状态不画虚假范围。未改数值、存档、冷却或伤害。效果半径和偏移部分按结算代码同步，规则更改需复核。

Godot 4.7.2 隔离存档运行 --headless --path . res://tests/support_target_ui_regression.tscn 153 项通过，cnc4_research_regression.tscn 80 项通过。3D 舞台在无头模式不初始化，使用 tools/windows_isolated_desktop.py 在未激活桌面运行 support_target_ui_regression.tscn 157 项和 cnc4_3d_stage_fx_regression.tscn 38 项，均零失败。后者检查准星像素与实际跃迁落点。实机抽看跃迁范围和准星，未逐技能人工试玩。证据在工程根 .validation/CodexIronTideValidation_range_gpu4_* 下。未打包。
