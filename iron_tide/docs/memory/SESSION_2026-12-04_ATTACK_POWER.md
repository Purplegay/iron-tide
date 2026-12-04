# v1.00.03.01 攻击红边与建筑断电

无限岛上 MTNK 攻击 HTNK 时，目标标记与 next_pass 均正确，旧版屏幕仍没有红边。ra3_billboard_outline_3d.gdshader 改为与本体共用投影和 UV，在片元阶段用 fwidth(UV) 换算像素宽度。此前仅检查材质绑定不足以证明实际出图。原生 3D 轮廓及普通地图的攻击逻辑未改。颜色和宽度沿用 Iron Tide 规则，未认定为起义原版参数。

building.gd 使用实际离线警告驱动 RA2 底座、炮塔及动画层压暗与动画暂停。ra3_world_3d_stage.gd 同步精灵亮度。cnc4_building_model.gd、ra3_building_ambient.gd 及两套模型材质控制停转、压暗与运转灯效，保留损伤效果。恢复供电后继续播放。仅耗电但依规则仍可运行的建筑不套用离线表现。未改供电、索敌和伤害规则。

Godot 4.7.2，隔离 APPDATA，windows_isolated_desktop.py 运行 tests/attack_power_stage.tscn 及 -- --classic。无限岛目标区域攻击与停火红像素 460 / 104，yr_crctbrd 检查实际轮廓节点。NASAM 与 R3S_SENTRY 在两图检查离线和复电的警告状态、亮度、材质与模型时钟。两次均 0 失败。无头 attack_outline_regression 38、friendly_outline_regression 86、light_visual_performance_regression 82、ra3_stage_building_turret_regression 97 项通过。证据位于 .validation/outline-power-1203/ 下的 classic.log 与 final/gpu.log。未逐建筑、逐地图验收。并行协议特效修改期间曾出现 draw_protocols 缺失，双图最终专项使用保留先前协议脚本的隔离副本，已同步本次涉及的绘制文件。未打包。
