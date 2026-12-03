# 3D 战场建筑与单位悬停/选中光环过大及偏心全面修复（2026-12-03）

## 问题现象与排查结果

玩家先反馈 3D 战场（`Ra3World3DStage`）中战斗碉堡（`NABNKR`）悬停红圈过大，随后要求全面检查其他选中范围偏大的单位与建筑。经逐项扫描全表单位、建筑及 3D 技能/状态光环，查实 4 处放大根因：

1. **建筑固定大下限与 RA2 公告牌偏心**（`scripts/world/ra3_world_3d_stage.gd` `_draw_screen_overlay()`）：原公式 `maxf(b.radius * 1.2, 6.0 * world_px_per_3d)` 在 `world_px_per_3d = 11.0` 时强行把所有小中型建筑拉到半径 `66.0`（直径 `132`），且 RA2 公告牌原点位于底盘南侧前沿，导致光环大片偏出建筑下方。
2. **高耸 RA2 建筑塔身拉伸、围墙整格占比与 `YAPSYT` 异常半径**：`pad_ground_poly` 按 2D 精灵轮廓反算底盘时，会把高塔竖向高度折算进地面半径与形心偏移，导致 `GAGAP`（1×1，原 `poly_r = 57.0` 达可视半宽 `2.36×`）、`TESLA`（`36.0`，`1.77×`）、`ATESLA`（`34.0`，`1.44×`）、`GAROBO`（2×2，`67.0`，`1.47×`）及 `NATECH` / `YAGRND` 偏大；围墙/沙袋（`GASAND`/`GAWALL`/`NAWALL`/`GAFWLL`/`R3S_WALL`）因 `WallArt.footprint()` 取满格 `28.3`（沙袋 `1.71×`）；`YAPSYT`（1×1）因 `radius=35.0` 偏大至 `40.3`（`1.43×`）。
3. **3D 战场步兵与小型单位固定大下限**（`scripts/world/ra3_world_3d_stage.gd`）：原公式 `maxf(u.radius * 1.2, 1.6 * world_px_per_3d)` 强行施加 `17.6` 最小半径（与中型坦克 `18.0` 几乎相同），导致所有步兵/警犬/工程师（`r=7.0~9.0`，含 RA2/YR/RA3/C&C4）圈径比人物宽 **1.8×～3.0×**（警犬 `DOG` 达 `2.97×`、`E1`/`TERROR` 达 `2.51×`）。
4. **3D 支援技能受影响高亮环与协议状态环**（`scripts/ui/support_target_overlay.gd`、`scripts/world/ra3_stage_ra3_fx.gd`）：原用 `float(a.radius) + 7.0` 与 `maxf(14.0/15.0, radius + 4/5)`，同样把步兵撑大至 `14~15` 半径且未对 RA2 建筑按占地与形心居中。

2D 战场（`unit.gd` `r * 1.3 / 1.35`、`building.gd` `_sel_corners` 四角角标）与 2D/3D 鼠标像素点选（`pick_actor_at_screen` `pad = 5~6 px`）均已核对，无同类放大问题。

## 实际改动

- `iron_tide/scripts/world/ra3_world_3d_stage.gd`：
  - 新增并完善 `building_selection_ring(b)`：按真实 `foundation` 外接半径 `fhalf_r = (b.foundation_half() * Building.FP_ART_SCALE).length()` 约束 `poly_r` 上限为 `fhalf_r * 1.15`（围墙收敛至 `fhalf_r = 20.4`），杜绝高塔/围墙/`YAPSYT` 膨胀；RA2 公告牌形心偏移夹紧至 `fhalf_r * 0.65` 并随 `cam_yaw` 同步旋转；原生 3D（`_struct_nodes`）与 C&C4/RA3 3D 建筑保持 `b.global_position` 居中。
  - 新增 `unit_selection_ring_radius(u)`：将最小下限从 `1.6 * world_px_per_3d`（`17.6`）收紧为 `0.75 * world_px_per_3d`（`8.25`），`r=7.0` 步兵/警犬降至 **`8.4`**（直径减半、面积缩小约 77%），`C4GDI_ENGINEER` 降至 `10.8`，坦克/重甲/舰船/空军按 `u.radius * 1.2` 贴合。
  - 新增共享入口 `actor_selection_ring(actor)`，供 3D 战场与技能/状态叠加层统一复用。
- `iron_tide/scripts/ui/support_target_overlay.gd`、`iron_tide/scripts/world/ra3_stage_ra3_fx.gd`：受影响单位/建筑高亮环及 `r3p_bounty` / `r3p_irradiated` 状态环改用 `stage.actor_selection_ring(actor)` 加 `2~3 px` 细边。
- `iron_tide/tests/ra3_stage_building_turret_regression.gd`：补全 1×1/2×2/4×4 建筑（含 `NABNKR` 旋转、`GAGAP`/`TESLA`/`ATESLA`/`YAPSYT`/`GASAND`/`GAWALL` 高塔与围墙）及步兵/工程兵/坦克（`E1`/`DOG`/`C4GDI_ENGINEER`/`MTNK`）光环尺寸与圆心回归断言。

## 验证方法与结果

- 全表无头扫描（遍历全部 `GameData.buildings` 与 `GameData.units`）：`SWEEP_DONE b_oversized=0 u_oversized=0`（0 超标建筑、0 超标单位）。
- Godot 4.7.2 无头隔离回归 `res://tests/ra3_stage_building_turret_regression.tscn`：**82/82** 通过（`failed=0`）。
- Godot 4.7.2 无头隔离回归 `res://tests/ra3_infinity_isle_regression.tscn`：**96/96** 通过（`failed=0`）。

## 未验证范围

- 有头实机 3D 战场下步兵编队、高塔/围墙/碉堡及支援技能瞄准高亮在多缩放与 360° 旋转视角下的实际观感待试玩确认。
