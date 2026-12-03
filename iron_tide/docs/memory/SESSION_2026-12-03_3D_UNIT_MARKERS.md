# v0.38  3D 地图单位状态标记

在 scripts/world/ra3_world_3d_stage.gd 中先按原有可见性、死亡、运输和空投条件过滤，再在血条提前跳过之前处理脚下标记。F4 仅标记己方，脱选仍保留。坚守、巡逻、停火和 V 主动进攻按 2D 选中规则显示，排除、巡逻与进攻各自错开。锚点跟随插值位置和选择环靠镜头的一侧，倒车灯跟随车身朝向。scripts/ui/unit_status.gd 支持传入投影血条，2D 保留原默认值。部署和普通 Buff 详情仍在左下角，未改变指令、存档和键位。

Godot 4.7.2 隔离用户目录运行 --headless --fixed-fps 60 --quit-after 15000。tests/automatic_defense_regression.tscn 经 tests/aggressive_hotkey_cases.gd 覆盖两套规则，新增 12 项通过，整套 144/146。tests/ra3_infinity_isle_regression.tscn 新增居中与相机旋转两项通过，整套 97/98。结果在仓库根 .validation/markers3d-6104c6a8。

移除本轮代码和测试的副本 .validation/markers3d-476c5ed0 分别为 132/134、95/96。同样出现两套规则的 CanPassiveAquire=no 索敌失败、ORCA 深水高度失败、ra3_stage_ra3_fx.gd 两处函数缺失及 thresholds 键报错。整套未通过。无头结果仅验证状态和投影，未目检实际图形、遮挡和缩放。
