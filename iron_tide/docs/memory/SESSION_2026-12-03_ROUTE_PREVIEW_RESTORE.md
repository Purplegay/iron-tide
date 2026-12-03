# 0.37 三维战场指令路线恢复

三维战场此前按内部寻路点绘制亮绿实线。该显示规则已废止。ra3_stage_feedback.gd 复用 movement_order_preview.gd 的选中指令与绘制，三维舞台只投影指令端点并启用纹理重复。普通移动恢复原色 7 像素线段、7 像素间隔和菱形落点，攻击与排队沿用原有指令配色。没有调整寻路、移动、选中圈或存档。

Godot 4.7.2 隔离桌面运行 ra3_infinity_isle_regression.tscn --west-only --no-save-frame 加 capture-dir，117/117。独立四个模拟单位经三维反馈绘制入口和固定投影，在 1600×900 子视口逐条验证 29 组线段与空隙、4 个菱形顶点。首次直接采样实际 2332×1312 窗口时坐标不符，改用固定子视口后通过。日志位于 .validation/route-restore-isle 和 .validation/route-restore-pixels。未重启玩家对局，未复现截图原存档，未打包。
