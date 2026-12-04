# Ctrl+右键攻击移动卡顿根因排查与寻路性能优化（2026-12-04）

## 问题现象与根因归因

玩家反映 `Ctrl+右键` 攻击移动（`attack_move`）时特别卡。对照真实调用链逐层排查（隔离无头模式，禁用自动存档与 Auto W）：

1. **下令瞬间冻结（224~989 ms / 60 单位，达普通右键集火的 12~27 倍）**：
   - 调用链：`Battle._handle_right_click` / `Ra3World3DStage._unhandled_input` (`ctrl_pressed=true`) → `Battle._issue_order(p, queued, true)` → `Battle._command_move(..., true)` → `Battle._assign_move_slots` → `Battle._issue_move_slots` → `Battle.path_for_unit` → `PathService.find_path` → `PathService._bounded_grid_path`。
   - **外层原因**：普通右键集火（`force_attack`）全队共用同一目标格 `gc`，`_routes_by_goal` 命中率 85%~97%；而 `Ctrl+右键` 为编队分配 `N` 个互不相同的槽位格，`_routes_by_goal` 按单格索引几乎全失手（`yr_hills` 0/56、`yr_bayopigs` 2/60、`ra3_infinity_isle` 4/60）。
   - **内层原因**：`battle.gd:3812`（及 `3713`）将 `army_route` 限制为 `units.size() >= 96 and BattleRequest.is_ai_house(u.side)`，导致玩家单位永远被排除在 C++ 原生 `AStarGrid2D`（`_window_route` / `_native_maps`）之外，60 个单位被迫在同一帧同步跑 56~58 次纯 GDScript `_bounded_grid_path`（展开高达 98,132 格）。
   - **高架桥放大器**：`hollywood_overpass.gd:156` 的 `layered_route` 不仅漏传 `army_route=true`，还对全部桥头出口无剪枝遍历调用 `find_path`，50 辆坦克在桥面上单次 `Ctrl+右键` 触发 300 次纯 GDScript 寻路（424.61 ms）。

2. **攻击移动接敌拥堵期持续卡顿尖峰（物理步 P95 472.74 ms）**：
   - 攻击移动接敌后，前排单位进入射程停火站定，后排单位继续推挤；同帧下令导致数十辆后排单位在 0.9s 后同步触发 `_tick_path_stuck` → `_recover_stalled_path`。
   - 原 `PathService.find_path` 的整图 `_native_maps` 拒绝任何非空 `temporary_blockers`，导致拥堵绕行全部退回纯 GDScript `_bounded_grid_path`（120 tick 内 232 次、展开 250,408 格、`unit._tick_path_stuck` 达 6,311 ms）。
   - 绕行失败时 `_recover_stalled_path` 对未变地形的同版本路径重复调用 `_repath_now()`；地形 `epoch` 变化时玩家单位在 `_steer_dir` 缺乏独立逐帧配额，导致整队同帧爆发重算。

## 实际修改入口

- `scripts/world/path_service.gd`：
  - 新增 `_native_maps_epoch` 同步守卫（`add_blocker` 原地增量更新并同步推进；外部直接改格 + `epoch += 1` 或重建时自动清空重建）。
  - 整图 `_native_maps` 分支支持 `temporary_solids` 临时置阻并在 `get_point_path` 后立即还原，保持与 `_window_route` 一致的零污染语义与峭壁缝回退守卫。
  - `_join_route` 补传 `check_slopes`，避免斜坡图复用走廊切过峭壁缝。
  - 新增 `join_formation_corridor()`：在同批编队指令内按运动域复用已验证的平滑走廊，首尾改动段实时做 `line_walkable(..., check_slopes)` 校验，不通过自动回退完整寻路。
  - 新增 `take_ally_route_refresh(max_per_tick := 6)`，为玩家单位提供独立于 AI 配额的逐帧地形变更重算限流。
- `scripts/world/battle.gd`：
  - `path_for_unit` 与 `_issue_move_slots` 兜底寻路对玩家与 AI 统一启用 `army_route = true`（保留原峭壁缝检测与纯 GDScript 回退）。
  - `_issue_move_slots` 接入同批同域 `join_formation_corridor` 共享走廊（排除部署阻挡、高架桥层、`FoundationTransit` 与战役中立阻挡，确保每单位仍到达精确分配槽位），并将循环不变的 `overpass.pick_deck(p)` 移出循环。
- `scripts/world/hollywood_overpass.gd`：
  - `layered_route` 传入 `army_route = true` 与 `cliff_climber`，并对 `(departure, arrival)` 组合按精确欧氏下界排序与分支定界剪枝（`lb >= cost` 早停），数学保证最短路径完全等价。
- `scripts/world/battle_frame_pacing.gd` & `scripts/units/unit.gd`：
  - 新增 `allow_ally_stuck_retry(max_per_tick := 4)`，平摊大编队拥堵重寻路爆发。
  - `_recover_stalled_path` 在当前路径仍为同 `epoch` 且终点一致且未偏离时跳过冗余静态 `_repath_now()`（保留临时阻挡绕行与侧闪 `_dodge_t`）。
  - `_steer_dir` 中玩家单位地形失效重算接入 `take_ally_route_refresh()`。

## 实测对比（隔离无头，禁用自动存档与 Auto W）

### 1. 60 单位单次 `Ctrl+右键` 下令耗时（冷缓存）

| 地图 | 修改前基线 | 仅启用原生 `AStarGrid2D` | 启用原生寻路 + 编队共享走廊 | 总提速 |
|---|---|---|---|---|
| `yr_bayopigs` (256×256) | **988.62 ms** (`paths=60, reuse=2, bounded=58`) | 245.00 ms (`map=58, bounded=0`) | **48.21 ms** (`paths=11, reuse=49`) | **20.5×** |
| `yr_hills` (139×139) | **224.21 ms** (`paths=56, reuse=0, bounded=56`) | 55.66 ms (`win=23, map=33`) | **52.69 ms** (`paths=47, reuse=9`) | **4.3×** |
| `ra3_infinity_isle` (134×134) | **522.35 ms** (`paths=60, reuse=4, bounded=56`) | 73.04 ms (`win=56`) | **14.45 ms** (`paths=5, reuse=55`) | **36.1×** |

### 2. 50 坦克高架桥/接敌拥堵 `Ctrl+右键`（`yr_bayopigs` 120 物理步）

| 指标 | 修改前基线 | 全部优化后 | 改善 |
|---|---|---|---|
| 单次 `Ctrl+右键` 下令 | **424.61 ms** (`paths=300`) | **52.71 ms** (`paths=150`) | **8.1×** |
| 物理步平均耗时（`TIME_PHYSICS_PROCESS`） | **161.40 ms** | **50.92 ms** | **3.2×** |
| 物理步 P95 耗时 | **472.74 ms** | **101.32 ms** | **4.7×** |
| `unit._tick_path_stuck` 累计估算耗时 | **6,311.52 ms** | **383.88 ms** | **16.4×** |
| `path_service.find_path` 累计估算耗时 | **2,344.04 ms** | **399.24 ms** | **5.9×** |

## 验证范围与未覆盖说明

- **隔离无头回归全通过**：
  - 新增 `tests/attack_move_path_perf_regression.tscn`：**15/15**（覆盖 `_native_maps` 临时阻挡绕行与实心格还原、`_native_maps_epoch` 直接改格失效、玩家独立配额、`yr_bayopigs` 与 `ra3_infinity_isle` 48 单位 `Ctrl+右键` 共享走廊全段斜坡 `line_walkable` 校验）。
  - `tests/high_bridge_overpass_regression.tscn`：**93/93**（全 7 张高架桥图上下桥、编队过桥与桥下通行）。
  - `tests/navigation_building_regression.tscn`：**42/42**。
  - `tests/movement_order_regression.tscn`：**54/54**（含 `Ctrl+右键` 攻击移动线路与状态校验）。
  - `tests/force_fire_ground_bridge_regression.tscn`：**55/55**。
  - `tests/move_slots_regression.tscn`：**0 错**。
  - `tests/yr_route_presentation_regression.tscn`：**0 错**。
  - `tests/map_render_split_regression.tscn`：**229/229**。
  - `Godot --headless --path . --import`：退出码 0，零报错。
- **未验证范围**：未做有头 GPU 实机长局多倍速帧率对照（1×/1.5× 整帧 FPS/P95 待实机试玩确认）；`tests/tank_passage_regression.tscn` 中与本次改动相关的路径刷新与坦克过门检查全部通过，末尾步兵 `request_yield` 2 项为与本次改动无关的既有失败。
