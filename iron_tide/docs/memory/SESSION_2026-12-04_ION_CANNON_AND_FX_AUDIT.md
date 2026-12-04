# 轨道离子炮与全工程特效混合/序列帧排查记录（2026-12-04，v1.00.22.01）

## 1. 现象与根因定位

玩家在雪地 RA2 地图释放 C&C4 GDI **轨道离子炮**（`SpecialPower_GDI_IonCannon`）时出现三个明显视觉异常：
1. **光柱与地面 6 角星芒四周出现厚重黑边/灰影**：
   - `C4GDI_ION_STRIKE`（`FXIONCANNONEXPLOSION`）的 17 个子网格均为 EA `BlendMode=2` 黑底不透明加色贴图（`FXIonCannon.png`、`FXLenzFlare02.png`）。
   - `Cnc4PowerFx3D.IonCannonStrike3DNode` 在 `SubViewport(transparent_bg=true, msaa_3d=MSAA_4X)` 中使用了 `_get_glow_shader()`（`ALBEDO = c.rgb * tint.rgb * (mask * boost); ALPHA = clamp(mask * tint.a * 1.45, 0, 1);`），导致柔光边缘写入近黑 RGB 与高 Alpha（0.5–0.8）。
   - **RA2 2D 路径**（`cnc4_power_fx_3d.gd:586`）与 **RA3 3D 路径**（`ra3_stage_feedback.gd:717`）均未给 `IonCannonStrike3DNode` 挂纯加色合成材质，直接以默认 `BLEND_MODE_MIX` 绘制离屏纹理，将暗边直接涂黑雪地。
2. **地面 8 朵 6 角星芒被竖向切半回绕**：
   - EA `skin.json` 中仅 9 个光柱网格为 `TexCoordMapper_0=1`（竖向滚动），8 个 `FXIONBEAM_SECONDARYGLOW*` 星芒网格为 `TexCoordMapper_0=0`（静止）。旧代码将全部 17 个材质塞入 `beam_mats` 统一刷 `scroll_v = -_age * 2.4`。
3. **底部两朵星芒平直裁切 + 整体相对目标圈下偏 ~46px**：
   - 原 `FRAME_SIZE=(440, 660)`、`CAM_Y_FOCUS=220` 时地面 `(0,0,0)` 投影在视口纵坐标 `0.890`，而绘制锚点写死 `-0.82`，且外圈星芒前缘投影到 `1.093 > 1.0` 超出视口底边被一刀平切。

## 2. 顺带排查并修复的全工程同类特效缺陷

1. **RA3 苏联机密协议 2D 离屏纯加色 3D 模型（同源黑边缺陷）**：
   - `scripts/units/ra3_protocol_fx.gd` 中 6 个纯加色模型（`SUTOXICCORROSIONSATELLITE`、`FXMAGNETICSATELLITE`、`FXMAGNETICSATELLITECURSOR`、`FXTESLASINGULARITYCORE`、`FXPRODUCTIONKICKBACK`、`FXMAGNETICSATELLITEDISTORT`）此前与实体金属模型混在一起以默认 `BLEND_MODE_MIX` 绘制，且 `ra3_protocol_native_fx.gd` 的 `_get_glow_shader` / `_get_core_shader` / `_get_distort_shader` 同样把 `ALBEDO` 乘以 `mask`。
   - 改为独立纯加色合成层 `_vp_add_item`（挂 `Cnc4PowerFx3D.viewport_add_material()`）、纯加色视口关闭 `MSAA`，三套 3D 着色器统一改为线性辐射能量归一化。
2. **混合视口内发光网格（实体+发光共视口，防雪地暗环）**：
   - `shaders/cnc4_mesh_fx.gdshader`（`C4GDI_KODIAK`、`C4GDI_FIREHAWK`、`C4GDI_ARCHANGEL`、`C4GDI_DOZER`、`C4GDI_HAMMERHEAD`、`C4GDI_HURRICANE`、`C4GDI_PALADIN`、`C4GDI_SPANNER`）与 `scripts/units/cnc4_droppod_3d.gd` / `cnc4_power_fx_3d.gd` 的反推喷焰 `_get_exhaust_shader()` 统一改为 `ALBEDO = energy / max(alpha, 0.0001); ALPHA = alpha;`（与 `ra3_gunship_fx.gdshader` 同一数学原理，3D `blend_add` 线性等价、2D 混合视口不发黑）。
   - `Cnc4PowerFx3D.shared_prop_texture()` 对纯发光道具（`levelup_rays`、`healing_sphere`）关闭 `MSAA`。
3. **C&C4 多格序列帧/变体图集 `cols/rows` 误传**：
   - 逐张解码核验 `assets/cnc4/gdi/fx/*.png` 后确认：`FXSmokeBallA`（6×6 误传 1×1）、`FXBullethitAlien`（4×4 误传 1×1）、`FXSmoke4x`（4×4 每行 1 套 4 帧烟雾变体，误传 2×2）、`FXEmbersLight` & `FXEmbersLight_Blue`（8×8 每行 1 套 8 帧火花变体，误传 1×1）、`FXRocks`（2×2 静态 4 块碎石，误传 1×1）、`FX_Debris01`（4×4 静态 16 块碎屑，误传 1×1）。
   - 在 `scripts/render/native_fx.gd` 的 `Cnc4FxLayer.ATLAS_SPECS` 与 `Cnc4FlipSprite` 中统一接入 `seq` / `row` / `single` 三种图集播放模式，RA2 2D 与 RA3 3D 投射路径同步生效。

## 3. 修改入口清单

- `iron_tide/scripts/units/cnc4_power_fx_3d.gd`
- `iron_tide/scripts/world/ra3_stage_feedback.gd`
- `iron_tide/scripts/units/ra3_protocol_fx.gd`
- `iron_tide/scripts/units/ra3_protocol_native_fx.gd`
- `iron_tide/shaders/cnc4_mesh_fx.gdshader`
- `iron_tide/scripts/units/cnc4_droppod_3d.gd`
- `iron_tide/scripts/render/native_fx.gd`
- `iron_tide/tests/fx_additive_atlas_regression.tscn` / `.gd`

## 4. 验证范围与结论

- **隔离无头实测通过（Godot 4.7.2 console，独立隔离 `APPDATA`，隐藏控制台）**：
  - `res://tests/fx_additive_atlas_regression.tscn`：**39/39** 通过，0 报错；
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：`CNC4_GDI_DONE errors=0`，0 报错；
  - `res://tests/cnc4_gdi_material_regression.tscn`：`objects=50 FAIL=0`，0 报错；
  - `res://tests/ra3_protocol_2d_3d_regression.tscn`：**133/133** 通过，0 报错；
  - `res://tests/map_render_split_regression.tscn`：**206/206** 通过，0 报错。
- **未验证范围**：尚未打开有头 GPU 窗口对雪地轨道离子炮、RA3 协议 2D 离屏及多格序列帧做实机画面目检（按规程未擅自弹出窗口，待玩家试玩或同意隔离桌面实机截屏复核）。
