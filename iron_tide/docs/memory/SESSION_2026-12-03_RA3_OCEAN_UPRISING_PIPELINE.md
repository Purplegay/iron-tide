# 《红警3：起义时刻》原版海水完整渲染管线接入与 50 图 WebP 零高光条纹修复

- **日期**：2026-12-03
- **版本**：`v0.38`（以 `iron_tide/project.godot` 为准）
- **逆向来源**：`refs/ea-modding-support/Uprising/Shaders/`（`InGame.scrape`、`Ocean.fx`、`OceanDisplacement.fx`、`OceanDisplacement.scrapeh`、`WaterReflection.scrapeh`、`UnderwaterDeferred.fx`、`UnderwaterDeferred.scrapeh`、`CommonUnderwater.fxh`、`RotateEnvironmentMap.fx`）+ 零售 `StaticStream.big`（`W3DMesh:FXOCEANRA3`、`Texture:Octave3_NRM`、`Texture:FXDepthLut`、`Texture:FXCaustics`、`Texture:FXOceanCubeMap`、`Texture:OceanFoam`）+ `MapsMultiplayer.big` + `Terrain.big` + `ra3ep1_1.1.game`

## 1. 查实根因（逆向全链路对账）

1. **原版起义水体 7 步管线原先仅接入 ~25%**：
   - `export_ra3_skirmish_3d.py` 将 `Texture:Octave3_NRM`（`1024×1024 DXT5 RGBA`）以 `.convert("RGB")` 导出，丢弃了存放在 Alpha 通道（`A∈[21..255]`）的静水波浪高度场；且未导出 `Texture:FXDepthLut`（`128×128 DXT5 RGBA`，V 轴水深吸收 + Alpha 焦散衰减曲线）、`Texture:FXCaustics`（`256×256 DXT5 RGBA`）与 `Texture:FXOceanCubeMap`（`128×128×6` HDR `A16B16G16R16F`，`+Z` 太阳面峰值 `1.0117`）。
   - `ra3_ocean_uprising_3d.gdshader` 直接将微弱的 `Octave3_NRM` RGB（实测 `R∈[98..156], G∈[105..150]`）当作主波法线，缺失 `OceanDisplacement` 的 21-tap Gerstner 波浪高度场与法线差分，导致深海几乎平躺呈暗蓝噪点“霉斑”。
   - `reflection_scene` 未按 `WaterReflection.scrapeh` 清纯黑底（`0,0,0,1`），把 `TropicalSkyDome3D` 与水下 `Prop_*`（珊瑚/沉船/礁石）全部画进镜像反射，又用 `mix` 与未经 `UnderwaterDeferred` 染色的干白海床 `refraction_scene` 硬混，产生浅海白青雾带与水下杂影。
   - `_apply_map_color_grade()` 直接拼接 `base_dir + grade.texture` 未经 `_resolve_asset()` 回退 `_shared/ea_fx/map_lookup_strip.png`，导致部分图地图查色表（如无限岛 `LUSaturateColors_Vol` 0.272）失效。
2. **全仓 50 张 RA3 地图海底/泥土水平条纹根因**：
   - 此前资产瘦身将 `terrain_albedo_atlas.png` 压成有损 `terrain_albedo_atlas.webp` 时未开启 `exact=True`。起义地表 TGA 的 Alpha 通道保存逐像素 `specularIntensity`（泥土/海底/哑光礁石为 `0/255`），WebP 编码器把 `A=0` 像素视为全透明而将 RGB 抹平为水平彩色条纹（无限岛 `Dirt_Yucatan01/02`、`Sand_Cannes07`、`Reef_Havana02` 均受损）；同时 `ra3_skirmish_terrain_3d.gdshader` 在海底陡坡误触发陆崖 `cliff_uv` 侧向重投影。

## 2. 实际改动与入口

- **共享水体核心资产无损导出**（[export_ra3_skirmish_3d.py](../../../tools/ra3_mirage/export_ra3_skirmish_3d.py) + `assets/ra3/skirmish_3d/_shared/ea_fx/`）：
  - `octave3_nrm.png` 改为完整 RGBA 导出保留波浪高度 Alpha；
  - 新增 `fx_depth_lut.png`（`Texture:FXDepthLut` 128×128 RGBA）、`fx_caustics.png`（`Texture:FXCaustics` 256×256 RGBA）及 `fx_ocean_cubemap_strip.png`（`Texture:FXOceanCubeMap` 6 面 HDR `A16B16G16R16F` 按最大范围 `2.0` 的 RGBM 线性条带无损编码）。
- **起义水体完整多 Pass 管线接入**（[ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)）：
  - **水下延迟染色与三通道色散焦散**（新建 [ra3_underwater_deferred_3d.gdshader](../../shaders/ra3_underwater_deferred_3d.gdshader)）：挂在 `refraction_camera` 专属图层 `UNDERWATER_DEFERRED_LAYER`（折射视口关闭 MSAA 避免 GL Compatibility 块斑），按原版 `(1 + depth_sage) / 200` 查 `FXDepthLut` 染色，并沿日光 66° 错角投影三通道色散 `FXCaustics`（规避半分辨率深度求导水平量化带）。
  - **纯黑底镜像反射与水下物件隔离**：`TropicalSkyDome3D` 移至 `SKY_DOME_LAYER`、水下静态物件（`pos.y < water_y_3d - 0.15`）按实例分流至 `UNDERWATER_PROP_LAYER` 且禁投阴影；反射相机绑定纯黑背景独立 `Environment` 并排除天空球与水下物件。
  - **实时 `OceanDisplacement` 512×512 乒乓位移场**（新建 [ra3_ocean_disp_static.gdshader](../../shaders/ra3_ocean_disp_static.gdshader)、[ra3_ocean_disp_blur.gdshader](../../shaders/ra3_ocean_disp_blur.gdshader)）：按世界 texel 量化跟随镜头（平移零闪烁），采样 `Octave3_NRM.a` ±75° 错角 + 涌浪能量经 21-tap `BlurU` / `BlurV` 可分离卷积，末通道对波高 `z` 做 16-bit（B/A）打包彻底消除 8-bit 差分台阶。
  - **主海面重写**（[ra3_ocean_uprising_3d.gdshader](../../shaders/ra3_ocean_uprising_3d.gdshader)）：按 `Ocean.fx` `VS_HIGH` + `PS_ULTRAHIGH` 与 `W3DMesh:FXOCEANRA3` 实测常量（`FoamHeight=-2.8, FoamBlend=2.0, Foam1Scalar=2.82, Foam2Scalar=1.0, FoamSpeed=1.0, Octave3Speed=0.55, DivergenceSpeed=0.25`）计算顶点位移、中心差分主波 + 55° 错角细纹法线、防渗边折射、黑底反射 `* 0.5` 加法、光源空间旋转 `FXOceanCubeMap`（适配 GL Compatibility 色域）与波峰蕾丝泡沫。
  - **地图调色表回退修复**：`_apply_map_color_grade()` 改走 `_resolve_asset()` 恢复 `_shared/ea_fx/map_lookup_strip.png`。
- **全仓 50 图零高光地形图集修复**：
  - 从正版 `Terrain.big` 以 WebP `quality=92, exact=True` 无损重建全部 **50 张 RA3 遭遇战地图**的 `terrain_albedo_atlas.webp`（`1,756` 槽位 `missing_tga=0`，无限岛坏槽 `0`）；
  - [ra3_skirmish_terrain_3d.gdshader](../../shaders/ra3_skirmish_terrain_3d.gdshader) 在水下海床（`v_world_pos.y < water_level - 0.15`）关闭陆崖 `cliff_uv` 侧向重投影。

## 3. 验证结果与未验证范围

- **资产无头导入**：Godot 4.7.2 隔离 `--import` 退出码 `0`，全部新增水体纹理/着色器及重建的 50 张 `terrain_albedo_atlas.webp` 零报错。
- **私有隔离桌面真机 GPU 回归与目检（RTX 5060 Ti，未激活桌面）**：
  - `ra3_infinity_isle_regression --west-only --water-timing`（`.validation/ra3-ocean-gpu-v2/godot.log`）：地图查色表 `WEST_GRADE` 3 块测试色偏差 `< 0.003` 全通过；水面网格 `15,052` 顶点 `missing_corners=0, uv_error=0.000034`；折射与反射通道光学像素信号全通过；水体 GPU 实测主视口 `0.979 ms`、折射+水下延迟 `0.620 ms`、镜像反射 `0.484 ms`，整帧中位数 `4.728 ms` / P95 `6.165 ms`（`0` 引擎报错、`0` 着色器报错；该回归末段 2 条 `CNC4 live shot renders projectile` 为既有无关断言）。
  - 诊断通道与终版画面目检（`.validation/ra3-ocean-diag-v4/final_coast.png`、`final_deepsea.png`、`pass_refraction.png`、`pass_reflection.png`、`pass_disp.png`）：确认浅海翡翠清澈透底 + 三通道色散焦散、深海立体波浪与波峰蕾丝泡沫、纯黑底无杂影倒影及水下珊瑚礁/海床零横向条纹。
- **未验证范围**：尚未接入舰船航行尾迹与爆炸冲击波动态注入 `OceanDisplacement` 的 `RenderWaveParticles` 粒子通道；旧正交回退 `ra3_tropical_ocean.gdshader`、离线 2D 底图烘焙 `bake_ra3_skirmish_map.py` 与 TPS `uprising_map_loader.gd` 水面未同步改写；未逐张目检其余 49 张 RA3 地图的高低视角实机水面与原版零售同机位对照。
