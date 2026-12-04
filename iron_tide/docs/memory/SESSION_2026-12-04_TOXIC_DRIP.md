# v1.00.12.01 · 修复起义时刻辐射工兵的紫白飞溅

补充 v1.00.10.01 的喷流结论。喷流主体正确混色不能证明附属粒子正确。R3S_DESOL 的 SovietToxicStreamDrip 使用 FXAlienBlood，旧版 ra3_tank_fx.gd 将所有非 ALPHA 扭曲粒子设为加法，导致紫白飞溅。起义零售 Shaders.big 含 gpuparticledistort.fxo，混合公式依据配套源码 Uprising/Shaders/GpuParticleDistort.fx、CommonParticle.fxh 和项目导入模板。ra3_tank_particle_distort.gdshader 的 MULTIPLY 变体对采样与颜色相乘后的 RGB 做 2.2 次幂，再以反源色乘背景。复用原扭曲采样，保持云雾加法和法线扭曲独立。

Godot 4.7.2 隔离桌面运行 res://tests/ra3_soviet_weapon_fx_gpu.tscn，修复前 96 项中失败 5 项，修复后 96 项通过。256×256 中灰背景上的单张液滴增亮像素 16068 → 0，蓝通道变暗像素 0 → 11136。覆盖 SovietToxicStreamDrip、SovietToxicFireDrip、SovietToxicHitCloud、SovietToxicHitCloudVet，另查云雾和扭曲材质。无头 res://tests/map_render_split_regression.tscn 55 项通过。日志位于 .validation/toxic1204_baseline、toxic1204_release、toxic1204_split。未与零售版同机位逐帧比对，软深度与迷雾仍属近似。截图下方蓝白线未归因，未修改。
