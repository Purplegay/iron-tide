# 3D 透视战场 2D 建筑动画层、防空炮炮塔、2D 全量特效与阵营房色恢复（v0.38）

日期：2026-12-03 · 版本：`0.38`（`iron_tide/project.godot`）

## 问题与根因

玩家在 RA3 3D 透视雪地战场（`Ra3World3DStage`）游玩经典 2D RA2/YR 阵营时，反馈「2D 特效都丢了，防空炮也没了」，截图中同时暴露四项叠加缺陷：

1. **防空炮（`NAFLAK`）等独立炮塔建筑无炮塔**：`Ra3World3DStage._update_building_proxy()` 此前只绘制主体底盘 `b._ra2`，未渲染 `BuildingTurretArt`（`NAFLAK` / `NASAM` / `NALASR` / `GTGCAN` / `YAGGUN` / `YAREFN` / `CAOUTP`），导致防空炮只剩十字底座加中心黑洞。
2. **全部 65 座 2D RA2/YR 建筑动画层（`_ra2_anim`）与墙体连接缺失**：`_update_building_proxy()` 未渲染 `_ra2_anim`，导致磁暴线圈（`TESLA`）缺少通电/充能电弧（`NATSLA_A`/`NATSLA_B`）、苏联雷达（`NARADR`）缺少旋转天线（`NARADR_A`）、维修厂（`NADEPT`）缺少维修吊臂（`NADEPT_B`/`NADEPT_C`）、磁能反应炉（`NAPOWR`）缺少电球光效、核弹发射井（`NAMISL`）等全姿态超武建筑仍显示底座未切动画，以及墙体（`_ra2_is_wall`）固定显示 0 帧不自动连接。
3. **2D 死亡、受损火焰、维修扳手、超武与技能特效大量漏投射**：`Ra3World3DStage` 隐藏旧 2D `battle.visible = false` 后，`ra3_stage_feedback.gd` 仅投射了 `Ra2Fx`、`RifleBatch` 与基础光束，完全未投射 `YrDeathFx`（建筑/载具/步兵死亡 SHP 与飞散火球）、`YrVehicleDebris`（飞散残骸）、`Building._damage_fire`（建筑受损燃烧火焰）、`Building._repair_indicator`（维修扳手与等待资金）、`BuildingSaleFx`（变卖逆建造）、`BuildingRubble`（废墟）、`StormPresentation`（闪电风暴乌云）、`YrMagneticWave`（磁电光束）、`YuriSuperFx`（心灵支配/基因突变/心灵探测）、`DiskDrain.DiskRayFx`（飞碟吸能光锥）、`ShieldBreakWave`、`ShockPulse`、`EliteCannonFx`、`CommandoShotFx`、`WeaponLook`、`BlueArcFx`、`YrSignatureFx`、`QuietSonar` 以及 2D 低血单位冒烟与 `tesla_emp` 电弧；同时 `Effects.Sparks` / `Effects.Impact` 被简化成单圆，`Effects.Beam` 缺少 `"rail"` / `"rad"` 样式。
4. **`gl_compatibility` 渲染器下 2D 公告牌阵营房色重映射失效**：`shaders/ra3_unit_billboard_3d.gdshader` 对 `source_color` 采样结果再次执行 `linear_to_srgb_approx()`，而在 `gl_compatibility`（`OUTPUT_IS_SRGB == true`）下纹理本身已是 sRGB，二次伽马拉伸令烘焙盟军蓝 `#57a8ff` 的余弦相似度跌至 `0.981 < 0.992`，导致敌方红军 2D 建筑与单位全部维持未重映射的盟军蓝。

## 实际修改

- [scripts/world/ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)：
  - 在 `_update_building_proxy()` 补齐 `_sync_building_anim_layers()` 与 `_hide_building_anim_layers()`，为全部 65 座含 `_ra2_anim` 的 2D 建筑按需复用公告牌子层，完整复用 `_layer_visible()`、损毁状态切换、雪地剧场 `_structure_anim_art()`、`_anim_frame_for()`、像素偏移 `base_px + _offset`、`detail_tex` 与房色重映射，并接入 `_sync_status()`（铁幕/超时空/EMP 染色）与 `_sprite_hits_screen_point()`（全姿态超武建筑点选）。
  - 补齐 `NAMISL` / `YAPOWR` / `YAGRND` / `_uses_full_superweapon_pose()` 隐藏底座仅显动画逻辑，以及 `_ra2_is_wall` 墙体 `WallArt.mask_at_world()` / `WallArt.frame()` 自动连接。
  - 验证并保持 `BuildingTurretArt` 独立炮塔图层（`NAFLAK` 等 7 座炮塔建筑）正常渲染与朝向同步。
- 新增 [scripts/world/ra3_stage_2d_fx.gd](../../scripts/world/ra3_stage_2d_fx.gd) 并接入 [scripts/world/ra3_stage_feedback.gd](../../scripts/world/ra3_stage_feedback.gd)：
  - 统一在 3D 舞台 2D 叠加层投射 `YrDeathFx`、`YrVehicleDebris`（含在迷雾单点裁剪前优先分发多点特效）、`Building._damage_fire`（按 3D 相机基向量像素级锚定至建筑公告牌破损点）、`Building._repair_indicator`、`BuildingSaleFx`、`BuildingRubble`、`StormPresentation`、`YrMagneticWave`、`YuriSuperFx`、`DiskDrain.DiskRayFx`、`ShieldBreakWave`、`ShockPulse`、`EliteCannonFx`、`CommandoShotFx`、`WeaponLook`、`BlueArcFx`、`YrSignatureFx`、`QuietSonar`、2D 低血单位冒烟与 `tesla_emp` 电弧，以及直接挂在 `Battle` 根下的 `Ra2Fx`/`RifleBatch`。
  - 补齐 `Effects.Sparks`（放射火花线）、`Effects.Impact`（扩散外环+内核）与 `Effects.Beam`（`"rail"` / `"rad"`）真实样式。
- [shaders/ra3_unit_billboard_3d.gdshader](../../shaders/ra3_unit_billboard_3d.gdshader)：按 `OUTPUT_IS_SRGB` 区分 sRGB 与线性输入，修复 `gl_compatibility` 下 2D 公告牌房色重映射全部失效的问题。
- 新增回归用例 [tests/ra3_stage_2d_fx_regression.gd](../../tests/ra3_stage_2d_fx_regression.gd) 与 [tests/ra3_stage_2d_fx_regression.tscn](../../tests/ra3_stage_2d_fx_regression.tscn)。

## 补充：2D→3D 全面桥接审计与修复

在修复 2D 建筑动画、防空炮炮塔与基础 2D 特效后，继续对 `Ra3World3DStage` 全部 2D→3D 桥接路径做逐项审计，查实并修复以下 12 类问题：

1. **2D 单位真实高度（`_unit_extra_y`）**：原 `_update_unit_proxy` / `actor_in_view` 硬编码 `7.0 if u.is_air else 0.0`，忽略 `_visual_lift()` 与潜艇下潜深度；现统一按 `u._visual_lift() / world_px_per_3d`（叠加潜艇/海豚下潜偏移，机场停机位落地、起降平滑爬升、伞兵/磁电抬升/V3 巡航导弹均按真实高度呈现），并补齐 `_unit_is_elevated()` 对导弹单位与磁电抬升的覆盖。
2. **2D 单位亮度校准、水下蓝染、离线变暗与隐形/下潜半透明**：原 `_update_unit_proxy` 未传 `tint_color`，且 `ra3_unit_billboard_3d.gdshader` 缺少半透明通道；现同步写入 `u._ra2_grade` / 炮塔 `RA2Art.sprite_grade`、水下蓝染、`powered_unit.offline` 变暗（`0.45`）并在着色器中引入基于 4×4 Bayer 矩阵的 `alpha_scale` 屏门半透明（保持 `depth_draw_opaque` 无排序穿模）。
3. **2D 单位伪装（幻影坦克变树 / 间谍伪装）**：`_update_unit_proxy` 接入 `AlliedAbilities.disguise_visual(u)`，伪装生效时切换伪装贴图/帧、隐藏炮塔并对树木关闭房色重映射。
4. **2D 巡航导弹仰俯图集（`V3MSL` / `DMISL` / `CMISL`）**：接入 `SovietWeapons.DreadFlight.pitch_art()` 与 `sprite_frame()`，恢复垂直升空与俯冲姿态；并取消 `maxf(2.0, ...)` 对小精灵的长宽比拉伸失真（改为 `maxf(0.5, ...)`）。
5. **2D 建筑血条顶置自适应（`_building_hud_anchor`）**：替换原硬编码 `extra_y = 6.2`，按主体+炮塔+动画层联合可见屏幕矩形顶边定位，消除磁暴线圈/雷达/核弹井等高建筑血条拦腰压住建筑主体的问题。
6. **2D 建筑/单位补充 HUD 状态**：补齐矿车橙色矿石载量条（`is_harvester`）、驻军格点（`NABNKR` / 民房 `occupants`）、在建进度条（`under_construction`）、低电离线闪烁闪电图标（`_power_warning_visible`）及选中生产建筑集结点虚线与旗标（`battle.rally_points`）。
7. **2D 超武导弹、空投伞、章鱼缠绕、空中投影与战术连线/范围环**：在 `ra3_stage_2d_fx.gd` 中补齐苏联核弹升空与俯冲导弹（`soviet_nukes` / `SILO_MISSILES`）、心灵控制 32 段彩色电弧连线（`MindLink`）、心灵探测仪脉冲圈与敌军路线预警线（`psychic_sensors`）、鲍里斯激光指示线（`airstrike_mark`）、疯狂伊文炸弹图标与倒计时（`ivan_bomb` / `BOMBCURS`）及 C4 倒计时、伞兵降落伞（`CHUTE`）、巨型乌贼触手缠绕（`SQUID_GRIP`）、2D 空中单位地面投影阴影，以及 `AttackRangePreview` 射程环/盲区环与技能施放/AOE 范围环。

## 验证范围与结果

- **无头资源导入**：Godot 4.7.2 隔离 `--headless --path . --import` → `IMPORT_EXIT=0`，零脚本/着色器报错。
- **无头回归**：`tests/ra3_stage_2d_fx_regression.tscn` → **11/11 通过（`failed=0`）**。
- **私有隔离桌面真机 GPU 验证（RTX 5060 Ti，`windows_isolated_desktop.py`，不弹窗不打扰）**：
  - `tests/ra3_stage_2d_fx_regression.tscn` → **27/27 全通过（`failed=0`，0 警告 0 报错）**，覆盖 `NAFLAK` 炮塔显形与旋转、`NARADR` 旋转雷达、`NADEPT` 维修吊臂、`TESLA` 通电动画+受损火焰+维修扳手+电弧+血条顶置（`y=279.6 < 旧 372.2`）、`NAMISL` 全姿态隐藏底座、`NAWALL` 墙体连接、`MGTK` 幻影坦克伪装成树、伞兵真实高度与降落伞、`CMIN` 亮度同步与矿石条、离线坦克变暗（`r=0.55`）、核弹俯冲导弹、心灵控制连线、疯狂伊文炸弹倒计时、集结点、攻击射程环、`Ra2Fx`/`YrDeathFx`/`BuildingSaleFx`/`ShockPulse`/`ShieldBreakWave` 投射及敌军红色房色重映射（`red_px=2773 > blue_px=789`）。
  - 关键截图目检确认核弹导弹、防空炮塔+伊文炸弹倒计时、磁暴线圈血条顶置+射程环+电弧/火焰/冲击波、雷达/维修厂动画及红蓝阵营房色均清晰准确。
- **未验证范围**：尚未在有头真实窗口手工旋转多角度逐一试玩全部 65 座 `bldanim` 建筑的低电/战损切换、潜艇下潜/巨型乌贼海战缠绕及全套尤里超武实战流程；未打包。
