# 2026-11-30 · 战役资金箱与远征支线黑匣子实体碰撞体积与接触拾取修复

## 1. 根因查实

玩家反馈「碰到箱子没有碰撞体积感觉」，排查覆盖全仓库两类可拾取木箱（均使用 `assets/maps/yr/field_crate.png`）：

1. **战役资金箱**（[hollywood_mission.gd](../../scripts/world/hollywood_mission.gd)、[head_games.gd](../../scripts/world/head_games.gd)、[allied_finale.gd](../../scripts/world/allied_finale.gd)）：
   - 仅在 `hp_overlay`（`DepthLayers.WORLD_HUD = 3850`）绘制平面贴图，恒浮在所有单位与建筑上方，无贴地阴影与前后遮挡，也没有实体碰撞体。
   - 拾取仅按单位中心点是否落入同一 `55×55` 格（未计入单位自身半径 `u.radius` 与箱子半宽），载具/步兵车身贴上箱子外缘甚至跨格压边时无反应。
   - `head_games.gd` 与 `allied_finale.gd` 的资金箱拾取分别位于 `0.5s` 和 `0.12s` 轮询门之后，高速接触有延迟；且三处均缺少原版箱子拾取音效。
2. **远征支线黑匣子**（[field_crate.gd](../../scripts/expedition/field_crate.gd)、[field_missions.gd](../../scripts/expedition/field_missions.gd)、[field_operations.gd](../../scripts/expedition/field_operations.gd)）：
   - 挂在 `FieldOperations`（`z_index = DepthLayers.ORDER_PREVIEW = 4091`）下且未脱离相对层级，同时在屏幕空间以固定 `32×39` 像素绘制（不随地图缩放），拉远镜头时贴图覆盖远超 `BOX_HALF_WIDTH = 14.0` 世界像素，视觉与判定严重错位。
   - 地面原画了 `150px` 实线大圈误导接触边界，缺少地面实体碰撞核、贴地阴影、深度遮挡与拾取音效/脉冲反馈。

## 2. 实际修改入口

- 新增 [scripts/world/crate_volume.gd](../../scripts/world/crate_volume.gd)：
  - 统一实体体积口径：`WORLD_SCALE = 1.25`（等距直立空间随镜头缩放）、物理碰撞核 `SOLID_RADIUS = 13.0`（`StaticBody2D`，障碍层 `collision_layer = 4`，不写入 `path_service` 阻挡寻路，防止不可拾取单位/敌军/放下冷却单位穿模同时不影响己方寻路直达）、接触拾取半径 `PICKUP_RADIUS = 22.0`（`distance <= 22.0 + u.radius`，步兵 ~29px / 坦克 ~37–40px 外缘一碰即拾）。
  - 统一世界空间地面实体绘制 `draw_ground_crate()`：补齐 `Iso.shadow` 贴地柔和阴影、接地等距底座菱形框、悬停/脉冲高亮及 `DepthLayers.entity_z` 真实前后遮挡。
  - 提供 `sync_cash_crates()` 自动按现有存档字段同步增删资金箱 `StaticBody2D`（零存档格式变动）、`draw_cash_label()` 绘制顶层可读文字标签，以及 `play_pickup_pulse()` 0.28s 接触拾取光环与火花视觉反馈（非 `Ra2Fx`，不干扰既有 `MONEY` 特效计数）。
- [scripts/world/hollywood_mission.gd](../../scripts/world/hollywood_mission.gd)、[scripts/world/head_games.gd](../../scripts/world/head_games.gd)、[scripts/world/allied_finale.gd](../../scripts/world/allied_finale.gd)：
  - 全部切换为 `CrateVolume.touches_or_same_cell()` 边缘接触判定 + `CrateVolume.sync_cash_crates()` 实体碰撞节点同步 + `Ra2Sfx.play("Bonus", p)` 音效 + 拾取脉冲（保留原版金色 `$` `MONEY` 特效与 `hollywood_crate_underfoot` 脚下生成保护）。
  - `head_games.gd` 与 `allied_finale.gd` 拾取检测均提到节流门之前（空表 O(1) 返回），实现每物理步即时响应。
- [scripts/expedition/field_crate.gd](../../scripts/expedition/field_crate.gd)、[scripts/expedition/field_missions.gd](../../scripts/expedition/field_missions.gd)、[scripts/expedition/field_operations.gd](../../scripts/expedition/field_operations.gd)：
  - `field_crate.gd` 升级为 `extends StaticBody2D`，`z_as_relative = false`；地面态启用 `collision_layer = 4` 碰撞核并在视野内按 `DepthLayers.entity_z` 真实遮挡（迷雾外维持 `ORDER_PREVIEW` 保持任务引导可见），携带态关闭碰撞核并悬于携带者上方。
  - `BOX_HALF_WIDTH` 由 `14.0` 同步为 `CrateVolume.PICKUP_RADIUS`（`22.0`），拾取时播放 `Ra2Sfx.play("Bonus", ...)` 与青色拾取波纹，放下时重新启用地面碰撞核并播放落地波纹。
  - `field_operations.gd` 将黑匣子地面 `150px` 误导大圈收束为 `58px` 低透明度定位引导环，真实接触边界由箱体接地底座直接标示。
- 新增回归测试 [tests/crate_volume_regression.gd](../../tests/crate_volume_regression.gd) 与 [tests/crate_volume_regression.tscn](../../tests/crate_volume_regression.tscn)。

## 3. 验证方法与结果

- **环境**：Godot 4.7.2-stable 官方无头控制台进程（`--headless`）+ 独立 `%TEMP%` 隔离 `APPDATA` 目录，未触碰玩家存档与设置。
- **专项回归 `tests/crate_volume_regression.tscn`**：**17 / 17 通过（0 失败，exit 0，0 脚本报错）**，覆盖：
  - 战役资金箱（`hollywood`）生成 `StaticBody2D`（`collision_layer = 4`）与 `DepthLayers.entity_z` 真实深度；
  - 不可拾取敌军步兵直线冲向资金箱与地面黑匣子时被实体碰撞核挡住（最小中心距 `>= SOLID_RADIUS + radius - 2.5`），不穿模；
  - 坦克位于箱子相邻格（圆心跨出 `55×55` 箱格）但车身外缘触碰箱体时，在 `hollywood`、`head_games`（跳过 `0.5s` 轮询门）与 `allied_finale`（跳过 `0.12s` 轮询门）均单物理步即时拾取并清理碰撞节点；
  - 远征黑匣子：95px 远处不误拾、外缘接触即拾取、携带态关闭碰撞核切 `WORLD_HUD`、放下后恢复 `collision_layer = 4`。
- **既有回归复核**：
  - `tests/allied_finale_playable.tscn`：**105 / 105 全通过（exit 0）**。
  - `tests/expedition_field_missions_regression.tscn`：154 / 155 通过，**全部黑匣子用例 100% 通过**（唯一 1 项 `outpost starts offline` 为 `fuel` 支线 `CAOUTP` 既有基线问题，与箱子无关）。
  - `tests/hollywood_campaign.tscn -- --cash-crates`：3 号与 4 号回收厂实走拾取均在距箱心 `28.6px`（恰好 `22 + 7 = 29px`）即时拾取并播放一次金色 `$`；1 号与 2 号厂 `E1` 在距箱 40~50px 处受场内既有减速/阻挡（尤复速度 3 与步兵伏地）未走到位，未触及箱子碰撞核。
- **未验证范围**：尚未在有头图形窗口中进行人工实机目视缩放观感、前后遮挡与音效混音手感验收。
