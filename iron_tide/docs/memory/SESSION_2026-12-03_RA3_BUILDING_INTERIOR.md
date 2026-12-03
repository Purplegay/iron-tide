# v0.38 苏军建筑外墙和屋顶黑块

用户指出超级反应堆侧壁、附属小屋顶、兵营墙面和屋顶被黑色块覆盖。原地面阴影及地图调色均保留。本记录取代此前将这几处遮挡归因于高光、环境光或地面投影的判断。

在相同透视相机下关闭法线、受损填充层未还原红星和屋顶标志。改用背面剔除后恢复，符合 EA Uprising Shaders/Objects.fxh 的 CullMode。scripts/buildings/cnc4_building_model.gd 给 Buildings 系列启用 cull_building_interior，shaders/ra3_object_surface.gdshader 在片元阶段丢弃该类背面。光照 architecture 与剔除独立，其他材质维持双面。

Godot 4.7.2 Compatibility、RTX 5060 Ti，tools/windows_isolated_desktop.py 隔离运行。tests/ra3_building_surface_gpu.tscn 使用真实 1600×900 窗口，切换同一材质背面开关。三图各 18 种完工建筑检查材质绑定并留同机位前后图，兵营和超级反应堆额外断言暗部恢复及标志区域红色差值。仓库根 .validation/ground38/verifiedSnow、surfaceDesert、surfaceIsle 均为 18 项无失败。verifiedStates 的 ra3_building_states_gpu 为 72 项通过，覆盖施工、完工、损伤、倒塌。currentLight 的 dual_map_light_gpu 沙漠图 7 组通过。仅按此范围验收，未逐角度实战或打包。

旧 ra3_roof_gpu 在保留当前调色时 metrics=false，roofFinal 中暗点和噪声降低，但亮点 60→140、青色指标 227.6→251.6。只在更强压光和降房色的临时方案 roofB 通过，该方案已撤回，遵循 SESSION_2026-12-03_RA3_MAP_LIGHT.md 的最终调色。未修改旧测试。排查用的早期 ground38 记录包含试验性投影调整及并行编辑期间的编译错误，不作为交付证据。
