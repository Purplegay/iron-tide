# v1.00.15.03 · RA3 地图的 2D 建筑点选

《商业战争》对局追踪有开雾、读档记录，没有点击坐标。起义时刻零售版没有 RA2 精灵混战组合，本次按 Iron Tide 的显示与交互一致性验收。未在空旷场景复现所有普通建筑同时失效。

修正 v0.38 建筑动画记录中对全姿态点选的结论。scripts/world/ra3_world_3d_stage.gd 原先在主体隐藏时直接查三维网格，导致动画层命中代码无法执行。现在没有模型部件的建筑继续检查可见精灵层。单位实体仍优先，单位边缘容错命中让位于建筑实体。保留视野筛选，未改存档格式和 RA2 地图路径。

在隔离 APPDATA 以 Godot 4.7.2 执行 --headless --path . res://tests/<场景>.tscn。ra3_enemy_sprite_pick_regression 修复前 25 项失败 9 项，修复后 25 项通过。扩展版 29 项通过，覆盖五种敌方建筑、迷雾拒绝、侦察、悬停、左键查看、右键按下及释放、单位重叠和两种建筑的快照恢复。ra3_building_pick_regression 9 项、ra3_stage_building_turret_regression 97 项、map_render_split_regression 205 项通过。日志在 .validation/ra3-enemy-pick-1204 和同名 -restore 目录。未逐座验证全部建筑，未回放玩家原档或做 GPU 实机验收。
