# 三维范围圈和贴花 · v1.00.20.05

20261204-123339-f78db9ff-runtime.log 中 333 次三角剖分失败，支援场域 293、CNC4 贴花 36、RA3 贴花 4。没有现场顶点，交叉轮廓是可复现样本，无法推定原局地图或具体触发点。

scripts/world/ground_projection.gd 按地面拓扑构造索引，排除非有限或近零面积三角形。scripts/ui/support_target_overlay.gd 用贴地圆心连接 64 段圆周。scripts/units/cnc4_power_fx_3d.gd 和 scripts/units/ra3_protocol_native_fx.gd 用共享的 5×5 顶点及 UV 一次提交 4×4 格，保留原镜头后裁剪与图层。仅调整 IronTide 的 Godot 画布提交，未改起义时刻素材、游戏规则或存档。未对原版 GPU 画面作等价性判断。

Godot 4.7.2 独立 APPDATA 下执行 --headless --path . --script res://tests/ground_projection_regression.gd，18 项通过。模拟平地、斜坡、悬崖和水岸，覆盖交叉、退化与裁剪。另在隔离工程提取三处绘制函数，使用 Camera3D 和 Control.draw 回调，替代材质依赖，四种高度样本调用成功。

--headless --path . res://tests/<场景名>.tscn 最终各次结果为 ra3_protocol_2d_3d_regression 133/133、support_target_ui_regression 163/163、ra3_stage_2d_fx_regression 11/11、map_render_split_regression 206/206。期间其他脚本和支援测试有并行更新，早期存在编译错误及离子炮断言失败，未在本次修改它们。尚未回放原对局或验收 GPU 上重叠处的透明度和纹理。退出时 ObjectDB 警告不在本次范围。
