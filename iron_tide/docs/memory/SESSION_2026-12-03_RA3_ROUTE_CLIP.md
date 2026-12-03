# v0.38 · RA3 三维地图移动虚线裁剪

2026-12-03。沿用上一轮选中圈与移动起点插值。替换原先将每个端点直接转屏幕坐标再整条连线的做法。镜头背后的点会得到 (-9999, -9999)，连到这个占位坐标会让虚线向左上角延伸。

scripts/world/ra3_stage_feedback.gd 对每个原始路段单独按相机近面裁剪，直接投影到视口并限制线段范围，避免交点浮点误差触发第二次背面判断。仅保留真实可见目标的菱形。scripts/world/movement_order_preview.gd 提取共用单段绘制，二维入口仍按原逻辑标记目标。命令、编队、寻路和存档不变。

Godot 4.7.2 以隔离项目和存档运行 --headless --path <隔离项目> res://tests/ra3_infinity_isle_regression.tscn，89 项通过。新增 3 个相机角度共 12 项，覆盖出屏、从背后返回、近面外整段和两端在屏外。首轮返回段有两项失败，去掉交点二次背面判断后原断言通过。res://tests/movement_order_regression.tscn 54 项通过，包含编队与 Shift 队列。日志位于 .validation/route-clip-8cd239fa。未在截图原雪地图进行有窗口目检。
