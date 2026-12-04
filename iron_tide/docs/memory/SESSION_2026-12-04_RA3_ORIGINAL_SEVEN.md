# v1.00.24.02 · 普通载具原版三维模型

替代此前 v1.00.23.00 将首批七种普通单位直接读取英雄模型的规则，以及 v1.00.24.01 用英雄 FV、HARV 几何标定挂点的做法。起义地图负责舞台显示，模型依据为本机 Steam 尤里的复仇原版资源，没有将这些跨游戏组合当成起义零售内容。

- node ra2pipe/bake_stage_fleet.mjs "<尤复安装目录>" --originals 仅重烘七种，追加 --audit 只读验证。GTNK、HTNK、FV、HARV、TNKD、TTNK、FALC 共 15 份不同网格，含 FVtur 和 FVtur1 至 FVtur3。普通清单 83 项，original_tips.json 记录烘焙坐标下的前端中心。挂点是几何估计。
- ra3_legacy_fleet.gd 只加载 legacy_fleet 下的普通网格。英雄和投影皮肤按原路分流，仅共用网格解码与材质工具。HARV 卸矿按 UnloadingClass 切 HORV，返回行驶状态恢复 HARV。步兵车直接消费游戏的 _ra2_tur.key。legacy_attack_3d.gd 在电弧投影前同步首帧起点。
- Godot 4.7.2 隔离桌面、独立 APPDATA、LOCALAPPDATA、IRON_OUT、IRON_DISABLE_AUTO_W=1。ra3_infinity_isle 上运行 res://tests/legacy_turn_combat.tscn，七种单位含步兵车四态共十组八方向。使用正常登车和下车，E1、ENGINEER、SHK 分别切换 1、2、3 号，下车恢复默认。ORCA 每个方向独立出击。原版网格来源和 80 组动作通过。IRON_TURN_LIVE=1 不限帧和 --max-fps 30 各测 22 组，记录见 .validation/turn-fx-original2、turn-fx-originalLive2、turn-fx-original30。
- legacy_fleet.tscn 100 实例通过，stage_status_regression.tscn 27 项、--headless map_render_split_regression.tscn 206 项通过。没有逐像素对比所有 RA2 地图，亦未逐一遍历映射到同一炮塔的每名乘员。未打包。
