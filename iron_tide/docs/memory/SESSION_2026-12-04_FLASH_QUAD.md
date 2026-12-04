# v1.00.24.05 · RA3 闪光四边形

20261204-140228-71999aef-runtime.log 六次报错都在 ra3_stage_ra3_fx.gd 的 _draw_tank_muzzle。原始帧顶点未知。取代旧的投影前面积检查与整块多边形自动三角化，检查最终两个三角形的有向面积、有限性和绕序，直接提交索引 012、023。保留贴图、UV、颜色、时序和等距绘制。此处属于 IronTide 的 Godot 投影实现，未调整《起义时刻》零售素材或参数。

Godot 4.7.2 使用独立 APPDATA 和 IRON_TIDE_REPORT_DIR，运行 --headless --path . --quit-after 1800 res://tests/<名称>.tscn。证据在仓库根 .validation/CodexIronTideValidation-flash-71999aef/*-final.console。
- ra3_flash_quad_regression 以 2 个屏幕位置、32 朝向、3 缩放、3 阶段、4 旋转角生成 2304 组。2210 组通过并提交，94 组过滤，另测 5 组异常输入，失败 0。有效组中 136 组直接屏幕坐标三角化失败，平移至局部坐标后全部成功。
- tank_muzzle_regression 等距路径 836 项通过。
- map_render_split_regression 223 项中 2 项 capture policy 失败。测试在同一模型切换舞台，native_unit_model.gd 首次查询后缓存舞台，与测试假设不符。未改该逻辑或断言，未确认实际对局影响。
未做 GPU 实机画面验收、原战局回放或打包。
