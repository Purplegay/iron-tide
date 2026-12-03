# 2026-12-03 3D 透视战场（Ra3World3DStage）全武器攻击特效修复交接

## 问题现象与根因

在 RA3 3D 透视遭遇战地图（如 `ra3_infinity_isle` 等 5 张起义 3D 地图，`Ra3World3DStage` 开启、`battle.visible = false`）中，除此前仅给猎手坦克（`C4GDI_HUNTER`）局部对齐的炮口焰外，其余全部单位的攻击特效均出现退化为默认特效或丢失的问题：

1. **所有弹体全部退化为默认米黄色圆球**：`ra3_world_3d_stage.gd:_sync_projectiles()` 将 `battle.projectiles_root` 下所有 `Projectile` 统一渲染成无纹理 `SphereMesh`（`radius=0.42` + `front_color`），导致 C&C4 磁轨炮弹（猛犸/猎手/区域装甲兵/突击队员/守护者/爬行者）、C&C4 导弹（奥卡/利爪/沙暴/突击队员/导弹塔/支援母舰）、C&C4 声波弹（冲击波/乳齿象）、C&C4 机枪曳光弹（斗牛犬/狼式）、RA2/YR SHP 弹体（`DRAGON`/`120MM`/`V3`/`SUBT`/`ZBOMB` 等）以及 RA3 扩展单位弹体全部回退为默认黄球。
2. **所有 C&C4 双纹理激光退化为默认纯白/平色细线**：`ra3_stage_feedback.gd` 将 `Cnc4GdiFx.Cnc4LaserNode`（泰坦 Mk.II、打击者、折射棱镜、导弹塔标定红激光、轨道空降光束、建造光束）降级为 `canvas.draw_line` 并读取 `tint`（主束 `tint` 为 `Color.WHITE`），丢失 EA 原版 `cnc4_laser.gdshader`（`FXGDILaser × FXEnergyBeam` / `FXGDILaser_Secondary × FXRailDistort02` / `FXObeliskLaser × FXLaserOverlay`）双纹理卷动光束。
3. **3D 炮口锚点与朝向仅覆盖 `C4GDI_HUNTER`**：此前仅 `C4GDI_HUNTER` 绑定 `hunter_bore()`（`BARREL`），猛犸、泰坦、冲击波、乳齿象、沙暴、狼式、斗牛犬、利爪、打击者、折射棱镜、突击队员、区域装甲兵、奥卡、三系爬行者与防御塔均未对齐真实 3D 炮口骨骼与 3D 投影射击方向；同时 `Cnc4FlipSprite` 加色贴图在旧版未走材质分层时会在 3D 叠加层绘出黑底方块。
4. **多种攻击与技能反馈特效在 3D 舞台被静默跳过**：`Ra2Fx` 亮光加色材质、`RifleBatch` 亮光层、`Cnc4HealRing`、`Cnc4MissPopupNode`、`Effects.FloatText`、`Effects.IronDeflectRing`、`Effects.ElectricBolt` 多股锯齿电弧、`Projectile.is_sonic`、`ProjectileTail` 残留尾迹、以及 `Cnc4DropPod3D`/`Cnc4Wreck3D`/`Cnc4UnitDeathNode`/`Cnc4BuildingDeathNode` 均未在 3D 叠加层完整还原。

## 实际修改入口

- [ra3_stage_projectiles.gd](../../scripts/world/ra3_stage_projectiles.gd)（新建）：`Ra3World3DStage` 专用真 3D 弹体渲染器。直挂原版 3D W3D 弹体网格（`cannon_bolt` / `cannon_bolt_vet`、`rocket_medium` / `rocket_medium_vet`、`sonic_projectile`）、交叉双面 3D 机枪曳光条（`FXTracerGDI` / `FXTracerGDIAPAmmoHeroic`）与 RA3 能量球（`FXAlliedProtonColliderHitCoreDiffuse`），均走带低亮度裁切 `discard` 的 `Cnc4Projectile3D._get_fx_shader()` + 3D `OmniLight3D`，按发射者真实 3D 炮口骨骼至目标 3D 高度对齐飞行向量；跳过不可见/自定义弹体并将 RA2/YR SHP 弹体交由 `ra3_stage_feedback.gd` 绘制，彻底消除默认黄球。
- [ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：挂载 `projectile_layer` 并在 `_exit_tree()` 清理；新增通用 `actor_muzzle_pose_3d(id, bone_name, barrel_idx)` 覆盖全部 C&C4 单位与建筑（保留 `hunter_bore()` 兼容封装）；`_sync_projectiles()` 切换为 `projectile_layer.sync(self)` 并停用旧 `_proj_proxies` 球体池。
- [ra3_stage_feedback.gd](../../scripts/world/ra3_stage_feedback.gd)：
  - 为每道 `Cnc4LaserNode` 增加带自动每帧回收的 `_transient_layers`（零 RID 泄漏），直接复用 `fx._mat`（`cnc4_laser.gdshader`）以真 3D 炮口起点→目标终点绘制双纹理卷动激光；
  - `Cnc4FlipSprite` 泛化至全部 C&C4 单位与建筑的 3D 炮口骨骼锚点并按 `world_dir` 实时 3D 投影旋转，保持 `fx.material != null` 走 `_glow_layer` 零黑底；
  - `Ra2Fx` 与 `RifleBatch` 保留 `additive_material()` 亮光加色层；
  - 补齐 RA2/YR 可见 SHP 弹体（32 向 3D 视角朝向）与 `ProjectileVisual` 尾迹、`ProjectileTail`、`Projectile.is_sonic`、`Effects.ElectricBolt` 多股锯齿电弧、`Cnc4HealRing`、`Cnc4MissPopupNode`、`Effects.FloatText`、`Effects.IronDeflectRing` 及 3D 空降舱/残骸/死亡动画投影。
- [cnc4_gdi_fx.gd](../../scripts/units/cnc4_gdi_fx.gd)：统一向 `_emit_fire()` 传递任意单位/建筑 `actor_id`、`anchor_bone`、`anchor_barrel` 与 `world_dir`，同时锚定全部 17 单位 + 5 建筑（23 把武器）的炮口焰与激光起点，新增 `Cnc4LaserNode.draw_projected()` 与 `sky_lift` 轨道空降光束支持。
- [projectile.gd](../../scripts/units/projectile.gd)：在 `setup()` 中记录 `cnc4_barrel` 与 `cnc4_muzzle_bone` 供 3D 舞台精准匹配双炮管/联动副武器，并在 `Ra3World3DStage` 激活时跳过冗余的隐藏 2D `Cnc4Projectile3D` `SubViewport` 创建。
- [cnc4_3d_stage_fx_regression.gd](../../tests/cnc4_3d_stage_fx_regression.gd) & [cnc4_3d_stage_fx_regression.tscn](../../tests/cnc4_3d_stage_fx_regression.tscn)：新建 3D 透视战场全武器族回归与单帧 GPU 采样场景。

## 验证方法与证据

1. **全武器链路静态对账**：核对 `data/cnc4_gdi.json` 全部 17 单位 + 5 建筑共 **23 把武器**，emit / 3D 舞台 / 2D 舞台 100% 命中（`TOTAL WEAPONS: 23 ISSUES: 0`）；核对 `assets/cnc4/gdi/fx/` 全部 35 张 PNG 通道，确认所有不透明黑底贴图均以 `additive=true` 经 `_glow_layer` + `cnc4_fx_additive.gdshader` 渲染。
2. **无头资源导入与既有回归**（Godot 4.7.2，隔离 `APPDATA`）：
   - `--headless --import`：`IMPORT_EXIT=0`，0 报错；
   - `res://tests/cnc4_gdi_skirmish_regression.tscn`：`CNC4_GDI_DONE errors=0`（`REGR_EXIT=0`）。
3. **未激活私有隔离桌面真机 GPU 回归与单帧目检**（RTX 5060 Ti，`tools/windows_isolated_desktop.py`，`1280×720`）：
   - 运行 `res://tests/cnc4_3d_stage_fx_regression.tscn` 同步检验猛犸 Mk.IV、猎手、泰坦 Mk.II、冲击波、沙暴、狼式及敌方盟军 IFV 同屏齐射；
   - 结果：`CNC4_3D_FX_REGRESSION checks=12 failed=0`，`returncode=0`，`godot.log` **0 ERROR / 0 WARNING**；
   - 实测计数：`kinds={ "cnc4_cannon": 2, "cnc4_sonic": 1, "cnc4_rocket": 1, "cnc4_mg": 1 }`、`legacy_spheres=0`、`laser_visuals=2`、`proj_visuals=1`、`glow_layers=6`、`transient_layers=2`；
   - 目检单帧截图确认：猛犸/猎手真 3D 磁轨炮弹与冰蓝炮口焰精准出膛、泰坦双层电钴蓝/紫罗兰卷动激光直贯敌军、冲击波真 3D 新月声波弹清晰无黑框、敌方 IFV `DRAGON` 导弹带真实 SHP 与尾迹，全场 0 默认黄球、0 黑底方块。

## 第二轮：RA3 全系列单位（扩展单位 + 苏联 T1 + 百合子）攻击与技能特效专项排查与修复

### 查实问题
1. **RA3 扩展单位特效在 3D 舞台全部不可见**：`Ra3World3DStage` 激活后将 `battle` 隐藏（`battle.visible = false`），导致挂载于 `world.effects_root`、`world` 根节点组（`ra3_future_beams`/`ra3_gunship_impacts`/`ra3_gunship_tracers`/`ra3_gunship_bullet_hits`/`ra3_crash_fx`/`reaper_particles`）、`Projectile` 子节点（`ReaperRound`/`NativeFlightFx`/`NativeFx`）与 `Unit` 子节点（`Ra3MirageFx`/`Ra3MirageDamageVisual`）的 RA3 专属特效全部未投影到 3D 叠加层。
2. **2D 视口裁切与 `is_visible_in_tree()` 在 3D 舞台误杀粒子与力场**：`ra3_tank_fx.gd`、`ra3_reaper_particles.gd` 与 `yuriko_power_fx.gd` 使用 `battle.get_viewport_rect()` 裁切导致在 3D 舞台下被静默跳过；`ra3_mirage_fx.gd` 与 `ra3_mirage_damage_visual.gd` 判断 `is_visible_in_tree()` 导致幻影坦克 3D 隐形力场与受损烟火在 3D 舞台永不渲染。
3. **RA3 动员兵燃烧瓶贴图黑底方块（2D/3D 共通）**：实测 `assets/ra3/uprising_molotov/fx/FXFireScroll.png` 与 `FXEmbersLight.png` 为 100% 不透明黑底（`px0=(0,0,0,255)`），此前 `ra3_soviet_feedback.gd` 未挂载加色材质导致燃烧瓶火焰呈现黑框；且燃烧瓶与防空步兵磁力地雷飞行弹体在 3D 舞台落入默认单色小圆球。
4. **RA3 3D 炮口骨骼未接入 `actor_muzzle_pose_3d()`**：此前仅查询 `rec.native`（C&C4），未兼容 `rec.vehicle`（RA3 `Ra3UnitModel` 与 `Ra3ExpansionModel`），且未包含天启 `FX_MUZZLEFLASH01/02`/`FX_HARPOON`、磁暴 `FX_WEAPON_01/02`、未来坦克 `FX_LASER01/02`/`FX_WEAPON_01/02`、先锋炮艇 `FXGUN_FRONT`/`FXGUN_FR`/`FXGUN_BR`、收割者 `FX_ROCKET01..08` 与幻影 `animation.muzzle()`。

### 新增修改入口
- [ra3_stage_ra3_fx.gd](../../scripts/world/ra3_stage_ra3_fx.gd)（新建）：3D 舞台统一投影渲染全部 RA3 单位攻击/技能/受损特效——覆盖幻影棱镜光束/闪焰/3D 隐形罩与受损烟火、磁暴正弦闪电、天启主炮焰/爆炸/磁力鱼叉/研磨火星、收割者 3D 火箭榴弹与烟火/落地焦痕、未来坦克 3D 中子弹/中子场/双束暴乱光束与辉光、先锋武装炮艇 3D 质子炮弹/爆炸/机炮曳光/命中火花/坠机火球、苏联 T1 零黑底燃烧瓶烈焰/磁力地雷/黄貂鱼特斯拉水脉冲/战熊咆哮，以及百合子念力颗粒/3D 冲击波球壳/魅惑连线。
- [ra3_stage_feedback.gd](../../scripts/world/ra3_stage_feedback.gd)：接入 `Ra3StageFx.draw()` 与 `Ra3StageFx.draw_effect_node()`，新增计数 `ra3_fx_visuals`。
- [ra3_stage_projectiles.gd](../../scripts/world/ra3_stage_projectiles.gd)：放行已自带 3D `SubViewport` 的 RA3 扩展弹体（`riot`/`gun`/`crash`/`NativeFlightFx`/`NativeFx`）避免重复球体，并为动员兵燃烧瓶（`ra3_molotov`）与防空步兵磁力地雷（`ra3_magmine`）投掷弹体提供专属 3D 发光交叉核心与点光源。
- [ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：`actor_muzzle_pose_3d()` 兼容 `rec.vehicle`、`Ra3ExpansionModel` 全 RA3 炮口骨骼名与 `Ra3UnitModel.animation.muzzle()`。
- [ra3_soviet_feedback.gd](../../scripts/units/ra3_soviet_feedback.gd)：为燃烧瓶 `kind == "fire"` 挂载 `Cnc4GdiFx._add_material(Color.WHITE, 1.25)` 根治 2D/3D 黑底方块。
- [ra3_tank_fx.gd](../../scripts/units/ra3_tank_fx.gd)、[ra3_reaper_particles.gd](../../scripts/units/ra3_reaper_particles.gd)、[yuriko_power_fx.gd](../../scripts/units/yuriko_power_fx.gd)：在 `Ra3World3DStage.is_active_for(world)` 激活时解除 2D `get_viewport_rect()` 裁切。
- [ra3_mirage_fx.gd](../../scripts/units/ra3_mirage_fx.gd)、[ra3_mirage_damage_visual.gd](../../scripts/units/ra3_mirage_damage_visual.gd)：改用 `Ra3World3DStage.actor_visible_for_3d_subviewport()` 恢复 3D 舞台隐形力场与受损烟火更新。
- [ra3_3d_stage_fx_regression.gd](../../tests/ra3_3d_stage_fx_regression.gd) & [ra3_3d_stage_fx_regression.tscn](../../tests/ra3_3d_stage_fx_regression.tscn)：新建 RA3 全家族 3D 舞台攻击特效真机 GPU 回归与单帧目检场景。

### 第二轮验证证据
- 无头 `--import`：`IMPORT_EXIT=0`；既有无头回归 `res://tests/ra3_soviet_t1.tscn` **`checks=383 failed=0`**、`res://tests/cnc4_gdi_skirmish_regression.tscn` **`CNC4_GDI_DONE errors=0`**。
- 未激活私有隔离桌面真机 GPU 回归（RTX 5060 Ti，`tools/windows_isolated_desktop.py`）：运行 `res://tests/ra3_3d_stage_fx_regression.tscn` 同步检验 `R3MIRAGE`、`R3TESLA`、`R3APOC`（主炮 + 磁力鱼叉）、`R3REAPER`、`R3FUTURE`（中子弹 + 双束暴乱光束）、`R3HARBINGER`（质子炮 + 机炮曳光）、`R3S_CONS`（燃烧瓶飞行弹 + 烈焰）、`R3S_RAY`（特斯拉脉冲）与 `YURIKO`（念力颗粒）：
  - 结果：**`RA3_3D_FX_REGRESSION checks=18 failed=0`**，`returncode=0`，`legacy_spheres=0`，`kinds={ "ra3_molotov": 1 }`，`ra3_fx_visuals=192`，`glow_layers=6`，`transient_layers=100`；
  - 目检单帧截图确认：幻影七彩棱镜与二级折射、收割者红头 3D 火箭弹与发射烟焰、磁暴三股螺旋闪电、天启主炮与青绿磁力鱼叉光束、未来坦克中子球与双臂冰蓝暴乱光束、先驱者质子球壳、动员兵燃烧瓶零黑框烈焰及黄貂鱼蓝色锯齿脉冲全部清晰自然，全场 0 默认黄球、0 黑底方块。

## 未验证范围

- 3D 舞台上旋转相机至任意非默认偏航角下的连续混战视觉观感、其他 4 张起义 3D 地图（火山岛/工业强权/雪地水库/研磨峡谷）的实战混战表现、百合子终极念力爆裂 3D 球壳实拍以及完整有头长局帧率待实机试玩确认。
