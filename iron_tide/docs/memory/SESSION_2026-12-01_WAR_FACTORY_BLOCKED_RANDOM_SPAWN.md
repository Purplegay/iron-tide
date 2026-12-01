# 战车工厂堵门周围随机生成兜底记录（2026-12-01）

## 1. 问题现象与查实机制
- 玩家在战车工厂（如苏军 `NAWEAP`）正门斜坡前方紧贴放置建造场/兵营等建筑（或大量单位堵死正门）时：
  1. `ProductionExit._static_exit_points()` 仅沿正门 `direction` 搜索前方 `160 px` 半圆偏移，当正门前方全部被建筑/地形/单位占满时返回 `Vector2.INF`，导致生产队列永久进入 `exit_blocked` 卡死，即使车厂侧面或背面有大片空地也无法出车。
  2. 即使正门 `160 px` 边缘碰巧露出空地，`ProductionExit.has_door_rollout()` 仍会将载具强行放回 `door_origin()` 并沿斜坡直驶，撞向紧贴大门的建筑或被外部堵门单位通过 `door_busy()` 卡死。
  3. 同步排查发现 O90b 的 `_prod_exit_cache` 仅以 `(epoch, pos)` 为键，在外部直接修改 `path_service.cost` / `water_rects` 而未递增 `epoch` 时可能命中过期空缓存。

## 2. 实际修改入口
- [scripts/buildings/production_exit.gd](../../scripts/buildings/production_exit.gd)：
  - 拆分门洞占线状态 `_door_status()` 为 `DOOR_FREE`、`DOOR_ROLLING`（本厂车辆正在滑出斜坡，保留短暂排队等待）、`DOOR_BLOCKED`（非本厂出厂的外部单位堵死门洞，判定堵门转随机兜底）；保留 `door_busy()` 原签名兼容既有调用与测试。
  - 在 `_static_exit_points()` 中对三座车厂地面单位增加正门门道静态畅通校验（检查 `ramp_exit` 越界与 `passages.terrain` 纯地形，并通过 `_segment_hits_other_shape()` 检查 `door_origin -> ramp_exit -> candidate` 不与除本车厂外的任何 `passages.shapes` 碰撞）。
  - 新增 24 方向 × 6 圈（`FALLBACK_EXTRAS = [26, 58, 94, 134, 178, 224]`）的懒缓存周围空地环 `_static_fallback_rings()` 与 `_pick_random_fallback()`，在最近可用圈层（不足 4 个候选时并入下一圈）中过滤无单位占用且可通行的合法位置并随机抽取返回。
  - 新增 `ProductionExit.resolve(building, uid)` 返回 `{"point", "rollout", "wait_door"}`，并让 `point()` 复用之；仅正门畅通且从正门出厂时 `rollout = true`，走堵门随机兜底时 `rollout = false`；扩展 `assembly(building, unit, preferred_dir)` 支持外向默认驶离方向。
  - 在 `_exit_cache()` 中增加 `water_count` 校验，并为 `_static_exit_points()` / `_static_fallback_rings()` 的空缓存补齐轻量证人点校验，保持 O90b 常规零开销同时免疫不改 `epoch` 的直接格网覆写。
- [scripts/buildings/building.gd](../../scripts/buildings/building.gd)：
  - `_tick_unit_queue()` 改用 `_resolve_spawn_exit(uid)`，依据 `exit_info.wait_door` 与 `exit_info.rollout` 决定是否暂缓放行下一辆、是否维持大门开启计时，并将 `use_rollout` 透传给 `battle.spawn_unit()`。
- [scripts/world/battle.gd](../../scripts/world/battle.gd)：
  - `spawn_unit()` 增加向后兼容可选参数 `allow_rollout := true`；当车厂走堵门随机兜底（`allow_rollout == false`）时跳过 `ProductionExit.start_rollout()` 与门洞分层 `z_index`，朝向设为背离车厂中心的外向方向，无玩家集结点时沿外向调用 `ProductionExit.assembly()` 腾出生成位。
- [tests/production_origin_regression.gd](../../tests/production_origin_regression.gd)：
  - 新增覆盖 `GAWEAP`、`NAWEAP`、`YAWEAP` 在经典与扩展双模式下的建筑紧贴堵正门、24 次采样多点随机分布、3 辆连续随机生产无重叠、跳过门洞 rollout、背离车厂朝向、拆除堵门建筑后立即恢复正门驶出，以及外部单位堵死门洞触发随机生成等 114 项断言。

## 3. 验证方法与实测结果
- 引擎与环境：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头模式，隐藏窗口，隔离 `project.godot` + `CodexIronTideValidation` 独立存档目录，`--fixed-fps 60`。
- 回归套件结果（合计 **615 / 615 PASS，0 失败，stderr 为空**）：
  - `tests/production_origin_regression.tscn`：**466 / 466 PASS**
  - `tests/building_exit_regression.tscn`：**70 / 70 PASS**
  - `tests/skirmish_traffic_regression.tscn`：**12 / 12 PASS**
  - `tests/ai_base_access_regression.tscn`：**52 / 52 PASS**
  - `tests/legacy_exit_witness_regression.tscn`：**15 / 15 PASS**

## 4. 近似与未验证范围
- 仅针对三座战车工厂（`GAWEAP`、`NAWEAP`、`YAWEAP`）地面载具启用堵门周围随机生成兜底；空军仍走屋顶舱口，船厂仍走水域泊位，机场仍受本地停机位约束。
- 本次验证均为无头模式自动化回归，有头实机窗口下紧贴建造厂堵门时连续出车的视觉观感与寻路流畅度待玩家试玩确认。
