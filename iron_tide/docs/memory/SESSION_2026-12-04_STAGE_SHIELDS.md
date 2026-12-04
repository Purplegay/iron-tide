# v1.00.15.01 · 三维地图护盾显示修复

三维地图恢复单位护盾外罩、单位与建筑保护条及灵能倒计时。修正护航弹仓和两种英雄护盾的显示筛选。

本记录补充 11 月 25 日通用护盾及 12 月 4 日地图分流记录。等距地图继续使用图集。三维舞台按可见单位代理同步共享的 JapanYurikoTech1.glb 中 YurikoShield 网格和 FXYURIKOSHIELD.json 材质，按选择圈半径与可见贴图尺寸缩放，随代理移动和释放。保留百合子专属盾。跨单位共用此效果属于 IronTide 的设计，未做零售版逐帧对照。

三维血条读取 ShieldReadout.summary，满血未选中也显示防护，弹药条向上错位。共享读取路径修正 tungsten、sparkcore 单独存在时的提前返回，护航弹仓改查实际持盾的 DMISL。未修改伤害、技能和存档。

Godot 4.7.2 使用独立 APPDATA 和 IRON_TIDE_REPORT_DIR，执行 --headless --path . --quit-after 1800 res://tests/<名称>.tscn。初次隔离目录名不符的退出码 2 不计。正式记录位于仓库 .validation/CodexIronTideValidation-shield-stage-c3078ce90f444bbab85cb1059a622b07 和同前缀 9264c144b71d4baa9c94cf96d5f5ffac。护盾目录首次护航弹仓失败 6 项，修复后 shield_catalog_regression 285、map_render_split_regression 205、shield_damage_paths_regression 254、mirror_shield_display_regression 169、tank_shield_regression 144、force_shield_target_regression 74 均通过。地图分流测试直接调用舞台同步方法，验证网格、材质、隐藏、复用和死亡，不覆盖 GPU 最终画面。

其他遗漏检查限于战场状态显示。普通地图调用 TransportIndicator.paint 和 _paint_control_group，三维舞台未找到对应载员格或编队编号绘制，本轮未改。待实机核对遮挡、比例、条目间距和专属盾。未打包。

## v1.00.24.04 · 单位和建筑的数值护盾外罩

取代上文只为单位挂三维通用罩的范围。ra3_world_3d_stage.gd 同步普通建筑代理、原生建筑节点和单位，按占地或选择圈缩放，抵消建筑节点缩放。迷雾记忆隐藏外罩，建筑点选排除外罩。unit_shield_visual.gd 只读 C&C4 临时值及被动池，已有可见专属罩优先。等距路径由 battle.gd、unit.gd 和 building.gd 驱动图集。铁幕和力场无敌沿用原表现。未修改伤害、技能、存档或百合子专属效果。

原版依据为 tools/ra3_mirage/import_yuriko.py 读取起义 FXYURIKOSHIELD 的 W3D 网格、容器和材质。跨阵营复用属于项目设计。Godot 4.7.2 在 Windows 隔离桌面运行 res://tests/map_render_split_regression.tscn，RTX 5060 Ti 的独立黑底视口以 640×320 读回，数值 50、25、0、10 时两侧亮像素分别为 7043/8325、7043/8325、0/0、7043/8325。合计 231 项通过。首轮未启用视口持续更新，连对照材质也全黑，舍弃该轮。证据位于 .validation/CodexIronTideValidation-shields-3c14c737e04e4390920738c59ed68a97/gpu.log。未验证完整战局遮挡和不同模型的主观比例，未打包。

无头验证使用 --headless --path . --quit-after 1800 res://tests/<名称>.tscn。各流程分别指定 APPDATA 和 IRON_TIDE_REPORT_DIR，证据在 .validation/CodexIronTideValidation-shields-758b88aebc004f98b0a5053305b10f8e。force_shield_target_regression 74、shield_catalog_regression 285、shield_damage_paths_regression 254、mirror_shield_display_regression 169、tank_shield_regression 144、map_render_split_regression 223，共 1149 项通过。此前共享偏好目录时镜盾测试保存 unit_menu_collapsed=true，随后坦克测试 4 项折叠断言失败。隔离目录后原断言全部通过，未改菜单逻辑。
