# v1.00.19.00 · RA3 崖顶黑缝与高分辨率地表

自动存档确认 ra3_caldera_of_chaos。在道路索引 59、43 旁复现同类黑线，未还原截图的精确相机。使用 extract_uprising.Big 直接读取 Steam 起义 1.1 的 Terrain.big，本图 44 张底色原图均为 256×256，RGB 与图集逐像素一致。继续沿用八格周期和原始混合权重。

## 实现与取舍

- ra3_cliff_3d.gdshader 保留可见面 96/255 裁剪。只在 IN_SHADOW_PASS 要求覆盖率达到 0.98，避免半透明崖顶压在地形上形成实心阴影。薄边的投影会减少。对照组关闭地形投影仍有 1180 个暗样本，关闭崖壁投影降至 43，单改可见颜色仍有 1162。投影门槛对照从 1185 降到 52。没有关掉整片岩壁投影。
- ra3_world_3d_stage.gd 随窗口缩放同步三维视口，保留原设计分辨率下限，用反向缩放对齐界面。原 3840×2160 窗口仅得到 1600×900 战场，现原生输出 3840×2160。高分辨率的显存和填充开销会增加。
- ra3_ground_layers.gdshaderinc 在单元格相位偏移前取连续梯度。近处叠加各层自身四倍频率的高频亮度与法线，按像素覆盖范围淡出。补充 v1.00.11.00 的原版材质实现，高清细节属于项目增强。未替换源图，不变更高度、碰撞或存档。

## 后台验收

Godot 4.7.2，RTX 5060 Ti，tools/windows_isolated_desktop.py 私有桌面。证据在 .validation/caldera-hd 下。scan2/59.png 与 motion/59_20_1.png 为同机位修前和修后，ab、diag、bias 为原因对照。size 是旧尺寸复测，native 首次尺寸断言未通过，修正后以 native2 和 motion 为准。

- res://tests/ra3_ground_quality.tscn -- --4k，motion 15 项通过。道路 59 近景暗样本 92，点选往返误差 0.025。native2 草地取样相邻像素平均亮度差 2.90 到 3.67。motion 远景缓移帧间亮度差中位数关闭与开启分别为 0.00249、0.00235。每机位 35 帧短采样，开启后帧间隔 P95 为 8.32 至 12.08 毫秒，不代表整局性能或纯 GPU 耗时。
- res://tests/ra3_cliff_quality.tscn，rims 四图 177 项通过。--headless res://tests/map_render_split_regression.tscn，split 206 项通过。未逐图目检全部地图，未打包、未操作玩家对局。
