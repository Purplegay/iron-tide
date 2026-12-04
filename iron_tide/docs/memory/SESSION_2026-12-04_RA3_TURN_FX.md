# v1.00.24.01 · RA3 地图转向和模型交接

本记录更新 v1.00.23.00 的近似挂点说明。对象是尤复资产在起义地图上的跨代显示，起义零售版没有这些同名移植模型的实测挂点。前端和停放中心取自本工程烘焙网格，双头用共同中心，保留已有明确坐标。重新烘焙若改变坐标系，需重测这些点。

- ra3_world_3d_stage.gd 和 effects.gd 记录经典模型来源。legacy_attack_3d.gd 在模型插值和姿态更新后的首次绘制定位，后续不追随转向。building.gd 和 allied_abilities.gd 为 YAREFN 和维修 FV 补接已就绪舞台。
- ra3_legacy_fleet.gd 和 ra3_legacy_towers.gd 按可见模型选择前端。维修车仅旋转三维部件。V3 与无畏舰采用母体局部中心，在升起后淡出坐标补偿。驱逐舰按停机位置衔接 ASW。不改攻击、装填、飞行状态或存档。
- 隔离桌面 Godot 4.7.2 运行 res://tests/legacy_turn_combat.tscn，地图 ra3_infinity_isle。使用隔离 APPDATA、LOCALAPPDATA、IRON_OUT、IRON_DISABLE_AUTO_W=1。逐步模式用真实指令和固定步长，八方向与分离场景记录 152 行，含无攻击或无单位定义的跳过项。178 次闪光、50 次光束、144 次投射物起点和当帧挂点的记录偏差均为 0。V3、无畏舰两侧和驱逐舰交接中心误差为 0，装载恢复通过。航母和雷鸣潜艇确认独立模型出现。飞碟吸取建筑链接生效。
- IRON_TURN_LIVE=1 在不限帧和 --max-fps 30 各跑 13 组，以绘制帧读取位置。原来按 450 帧截断会漏掉巨炮首发，现按经过时间等待。测试比较首次显示位置，不将后续持续时间当作新的开火。三轮分别见 .validation/turn-fx-final8、turn-fx-finalgpu、turn-fx-final30。
- --headless res://tests/map_render_split_regression.tscn 206 项通过。没有逐像素比对 RA2 全地图。JEEP 无攻击，XCOMET 无可生成单位，磁电坦克独立波纹未计入普通光束。记录为 0 表示与渲染挂点或测定中心重合，不代表所有视角都与原版像素相同。
