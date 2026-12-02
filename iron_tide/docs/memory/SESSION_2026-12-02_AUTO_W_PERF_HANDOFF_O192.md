# 开启 Auto W 战场性能优化交接手册（v0.37 · O192 冻结基线 → 第三十五批 O193–O197）

- **更新日期**：2026-12-02
- **当前版本**：`v0.37`（`iron_tide/project.godot`）
- **冻结基线**：`O192`（隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产仓库 `c:\Users\admin\IronTide\iron_tide` 已双向同步，18 套官方无头回归 + 3 套桥/建筑动画专项回归全绿，生产无头加载 `battle.tscn` `EC=0 / ERR_COUNT=0`）。
- **验收目标**：全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI，尤复速度 4 基准节奏、开启 Auto W、隔离进程关闭自动存档、15 Hz 物理目标、每渲染帧最多 1 物理步）下达到 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms）**。

---

## 一、O192 冻结基线参考与宿主机负载说明

> **注意**：`O192` 压测窗宿主机存在较高后台竞争（`otherCPU 28.4%–32.7%`，峰值 `41.8%–56.2%`）。下轮正式 A/B 对照须按规范在**同档、同画质、同倍速下重测 O192（A 组）**，勿把不同宿主机负载窗的整帧读数跨载硬比。

- **Native 1.5×**（`auto-w-after-o192-native-1.5x`，`otherCPU=32.7%/29.7%，pk=56.2%`）：
  - `12.27 FPS` / Mean `81.52 ms` / P50 `80.55 ms` / P95 `111.41 ms` / P99 `155.89 ms` / Max `191.2 ms` / `362` 物理步 / `72.31s` 模拟推进 / 0 报错 / `auto_w_disabled=False`。
  - `gp_self = 20,797.4 ms`（`56.515 ms/f`，`57.451 ms/step`），`diag = 553.4 ms`。
- **Release 1.5×**（`auto-w-after-o192-rel-1.5x`，`otherCPU=28.4%/29.1%，pk=41.8%`）：
  - `22.02 FPS` / Mean `45.41 ms` / P50 `50.09 ms` / P95 `72.02 ms` / P99 `85.07 ms` / Max `109.6 ms` / 慢帧 `69.3%` / `450` 步 / `89.88s` / 0 报错。
- **Release 1.0×**（`auto-w-after-o192-rel-1.0x`，`otherCPU=30.3%/31.3%，pk=54.9%`）：
  - `28.45 FPS` / Mean `35.14 ms` / P50 `40.62 ms` / P95 `62.98 ms` / P99 `83.13 ms` / Max `121.6 ms` / 慢帧 `70.3%` / `450` 步 / `60.07s` / 0 报错。

---

## 二、O192 最新热点全貌（`362` 步，`RA2Art._load` 与 `Ra2Sfx._cached_stream` 已彻底移出榜单）

### 2.1 Top 15 Per-Call Spikes（单次调用尖峰，calls ≥ 5）

| # | 函数 | Incl/call (ms) | Self/call (ms) | Calls | Total Incl (ms) |
| :-: | :--- | ---: | ---: | ---: | ---: |
| 1 | `fog_of_war.gd::rebuild` | **14.533** | 2.899 | 173 | 2,514.1 |
| 2 | `bridge_damage.gd::restore` | **12.394** | 0.489 | 12 | 148.7 |
| 3 | `skirmish_economy.gd::placement` | **12.187** | 0.658 | 21 | 255.9 |
| 4 | `hud.gd::BattleHUD.<anonymous lambda>` | **8.286** | 0.001 | 16 | 132.6 |
| 5 | `battle.gd::Battle._refresh_pathing` | **8.160** | 0.558 | 14 | 114.2 |
| 6 | `house_ai.gd::_manage_base` | **7.488** | 0.007 | 144 | 1,078.3 |
| 7 | `path_service.gd::PathService.rebuild_terrain` | **7.354** | 0.050 | 14 | 103.0 |
| 8 | `fog_of_war.gd::_process` | **7.271** | 0.046 | 368 | 2,675.8 |
| 9 | `house_ai.gd::run_decisions` | **6.424** | 0.063 | 289 | 1,856.7 |
| 10 | `hud.gd::BattleHUD._apply_pending_skins`（O190 已由 52 降至 17 次） | **5.158** | 0.049 | 17 | 87.7 |
| 11 | `ai_bridge_repair.gd::reachable` | **4.883** | 0.017 | 14 | 68.4 |
| 12 | `skirmish_operations.gd::tick` | **4.788** | 0.139 | 48 | 229.8 |
| 13 | `skirmish_ai.gd::_try_train` | **4.561** | 0.042 | 37 | 168.8 |
| 14 | `battle.gd::Battle._process` | **4.398** | 0.151 | 368 | 1,618.5 |
| 15 | `hud.gd::BattleHUD._refresh_production` | **3.951** | 0.006 | 65 | 256.8 |

### 2.2 Top 20 Gameplay Self Hotspots（总 `gp_self = 20,797.4 ms = 57.451 ms/step`）

| # | 函数 | Self (ms) | ms/step | 占比 | Calls | us/call |
| :-: | :--- | ---: | ---: | ---: | ---: | ---: |
| 1 | `unit.gd::Unit._physics_process` | 1,456.9 | 4.025 | 7.0% | 124,800 | 11.67 |
| 2 | `building.gd::Building._process` | 551.1 | 1.522 | 2.6% | 110,610 | 4.98 |
| 3 | `fog_of_war.gd::rebuild` | 501.5 | 1.385 | 2.4% | 173 | 2,898.87 |
| 4 | `battle.gd::Battle._draw_hp_overlay` | 478.9 | 1.323 | 2.3% | 368 | 1,301.39 |
| 5 | `unit.gd::Unit._fire_shot` | 462.0 | 1.276 | 2.2% | 1,097 | 421.19 |
| 6 | `battle.gd::Battle.actor_visible_to_slot` | 449.8 | 1.243 | 2.2% | 185,259 | 2.43 |
| 7 | `unit.gd::Unit._slide_across_bridge_layers` | 385.4 | 1.065 | 1.9% | 23,490 | 16.41 |
| 8 | `unit.gd::Unit._refresh_target` | 377.4 | 1.043 | 1.8% | 39,534 | 9.55 |
| 9 | `fog_of_war.gd::SightBatch.rasterize` | 374.2 | 1.034 | 1.8% | 346 | 1,081.65 |
| 10 | `unit.gd::Unit._sync_special_flags` | 249.2 | 0.688 | 1.2% | 143,329 | 1.74 |
| 11 | `battle.gd::Battle._update_depth_order` | 239.0 | 0.660 | 1.1% | 368 | 649.53 |
| 12 | `minimap.gd::MiniMap._draw` | 227.1 | 0.627 | 1.1% | 114 | 1,992.54 |
| 13 | `held_sight_leases.gd::expire` | 217.0 | 0.600 | 1.0% | 733 | 296.09 |
| 14 | `fog_of_war.gd::VacatedScratch.raster_vacated` | 205.1 | 0.567 | 1.0% | 12,342 | 16.62 |
| 15 | `fog_of_war.gd::_publish_combat_sight` | 196.1 | 0.542 | 0.9% | 200 | 980.30 |
| 16 | `unit_selection_outline.gd::begin_known` | 189.1 | 0.522 | 0.9% | 34,766 | 5.44 |
| 17 | `shp_detail.gd::draw` | 178.9 | 0.494 | 0.9% | 68,628 | 2.61 |
| 18 | `unit.gd::Unit._tick_skills` | 176.1 | 0.486 | 0.8% | 115,319 | 1.53 |
| 19 | `unit_selection_outline.gd::capture_active` | 173.5 | 0.479 | 0.8% | 59,627 | 2.91 |
| 20 | `ai_unit_dispatch.gd::_begin` | 169.6 | 0.469 | 0.8% | 730 | 232.36 |

---

## 三、历史判退方案禁区（严禁原样重做）

### 第三十四批新增判退禁区
1. **`FogOfWar.rebuild()` 单位循环内联 `_is_plain_aa_vision` 防空视野公式**：ABBA `+2.88%`（`3.13 → 3.22 us/call`），因开启 Auto W 满编存档仅 `5.3%` 单位命中的同时带 `_PF_SCOUT`/`_SF_BONUS` 拦路，分支成本高于收益。

### 既有关键禁区与架构红线
- **第三十三批判退**：`SightBatch` GDScript 逐字节替代 `Image.fill_rect`（`+163.8%`）；`_sync_mask_span` `_mask_rgba` + `set_data()` 替代 `set_pixel`（`+12.62%`）；`BattleNeighborhood` 仅打包整型字典键无扁平数组（`+1.04%`）。
- **第三十二批判退**：`Unit._weapon_for_target` 用 `s.has_all(_special_keys_snap)`（`+27.11%`）；`ExpansionRules.talent_rank` 拆分 `is Unit / is Building`（`+17.64%`）；`ExpansionRules.temporary` 前置 `not sp.is_empty()`（`+6.18%`）；`LocalTraffic.bridge_direction` 提前 `has_any_decks()`（`+53.67%`）。
- **第三十一批判退**：`SightBatch` 8 桶合并遮罩（`+71.89%`）、`raster_vacated` 三元替换 `clampf`（`+16.38%`）、`_apply_live_masks` `set_data` 复用（`+0.28%`）、`ScoutTileObj.new()`（`+7.77%`）、`ShpDetail.draw` `size` 分支（`+4.21%`）。
- **核心回归红线**：
  - `FogOfWar._hold_vacated_scouts(scouts, remaining)` 严禁改签名；`_FoundTrack` 未脏路径严禁 `.clear()` 已移交给 `_foundation_keys` 的数组；
  - `BattleNeighborhood._relocate_traffic_at` 须用 `_traffic_membership.get(actor)` 校验归属；
  - `local_traffic.gd` 使用 `BattleRequest._team_by_slot` 前须检查 `_team_by_slot_count != house_teams.size()`；
  - `UnitSelectionOutline.begin_known` 须保留 `vp.get_canvas_transform()` 分量比对兼容同帧变焦；
  - 严禁触碰并行会话目录：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`、`scripts/units/sparkcore_*`。

---

## 四、第三十五批（O193–O197）推荐候选清单

1. **O193 · `BattleHUD.<anonymous lambda>`（`8.29 ms/c × 16`）+ 剩余 `17` 次 `_apply_pending_skins` / `110` 次 `_make_cameo` 根因清零**：
   - 查清 `hud.gd` 第 4 大尖峰 `<anonymous lambda>`（16 次 = `132.6 ms`）与剩余 10 次全页重建 cameo 按钮的触发源（`production_queue_changed` 信号合批防同帧重入 + 建筑页签解锁态/工厂切换无需拆毁已有 cameo 按钮）。
2. **O194 · `HouseAI._manage_base`（`7.49 ms/c × 144 = 1,078 ms`）+ `SkirmishOperations.tick`（`4.79 ms/c`）+ `SkirmishAI._try_train`（`4.56 ms/c`）+ `ai_bridge_repair.reachable`（`4.88 ms/c`）**：
   - 查清 AI 单次基地管理 `7.5 ms` 中 `next_structure`/`building_site`/`place_ready_construction` 和 `skirmish_economy.placement` 里 `Tactics.expansion_site_ok`（`can_place_building`）的重复几何检测，同时将 6 个 AI 决策时间错峰分摊避免同帧叠加形成 P95 尖刺。
3. **O195 · `FogOfWar.rebuild`（`14.53 ms/c`，`self 2.90 ms/c`）深层结构优化**：
   - 解剖 `rebuild` 自身 `501.5 ms` 自耗：消除每 2 步新建 645 项 `scouts := {}` 字典的 9.3 万次哈希重插（双缓冲/原位标记 epoch 回收），并优化 300 栋静止建筑的循环开销与 `HeldSightLeases.expire` 重复字典比对（严保 `fog_expiry_equivalence` 714/714）。
4. **O196 · `Unit._physics_process`（`1,456.9 ms` Top 1 Self）+ `Unit._refresh_target`（`377.4 ms`）+ `Battle.actor_visible_to_slot`（`449.8 ms` / 18.5 万次）**：
   - 按 `AGENTS.md` 优先沿「武器选择 → 目标合法性 → 可见性 → 开火」链路深挖：`actor_visible_to_slot` 18.5 万次调用的上游去重（如目标在视野格子快速初筛前避免重复进 `actor_visible_to_slot`）与 `_physics_process` 空闲/守卫态分支减负。
5. **O197 · `Battle._draw_hp_overlay`（`478.9 ms`）+ `Unit._slide_across_bridge_layers`（`385.4 ms`）+ `MiniMap._draw`（`227.1 ms`）**：
   - 解剖 368 帧血条叠加绘制自耗、桥层滑动无碰撞路径以及小地图 `2.0 ms/c` 尖峰。

---

## 五、工具、路径与新会话一键接力说明

- **工作路径与同步状态（截至交接时刻完全干净同步）**：
  - 生产仓库：`c:\Users\admin\IronTide\iron_tide`（版本 `0.37`，无临时探针，隔离无头加载 `battle.tscn` `EC=0 / ERR_COUNT=0`）
  - 隔离测试工区：`c:\Users\admin\IronTide\.validation\opt-20261130-1310`（`source` 与 `test-proj\scripts` 为 Junction，`TMP_REMAINING=0`）
  - 根目录文档：`c:\Users\admin\IronTide\docs\CHANGELOG.md`、`c:\Users\admin\IronTide\README.md`（均已同步 `v0.37` 且完整保留并行会话改动）
- **可执行路径**：
  - Python 3.12：`C:\Users\admin\AppData\Local\Programs\Python\Python312\python.exe`
  - Godot 4.7.2 控制台版：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`

### 新会话可直接复制的启动口令
> 「读取 `iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O192.md`，从 `v0.37 / O192` 冻结基线继续推进第三十五批（`O193–O197`，每轮 5 项）：优先打掉 `BattleHUD` 剩余 `17` 次皮肤级联与 `<anonymous lambda>`（`8.29 ms/c`）、`HouseAI._manage_base`（`7.49 ms/c`）与 `SkirmishOperations.tick`、`FogOfWar.rebuild`（`14.53 ms/c`）每 2 步重建 `scouts` 字典自耗，再推进 `Unit._physics_process` / `actor_visible_to_slot` 与 `Battle._draw_hp_overlay` / `MiniMap._draw`。」
