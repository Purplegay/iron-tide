# 开启 Auto W 战场性能优化交接手册（O182 冻结基线 → 第三十三批 O183–O188）

- **更新日期**：2026-12-02
- **当前版本**：`v0.36`（`iron_tide/project.godot`）
- **冻结基线**：`O182`（隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产仓库 `c:\Users\admin\IronTide\iron_tide` 已双向同步，18 套官方无头回归 100% 全绿，生产无头加载 0 报错）。
- **验收目标**：全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI，尤复速度 4 基准节奏、开启 Auto W、15 Hz 物理目标、每渲染帧最多 1 物理步）下达到 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms）**。

---

## 一、O182 冻结基线实测参考

- **Native 1.5×**（`auto-w-after-o182-native-1.5x`，`otherCPU=8.3%/8.2%，pk=22.9%`）：
  - **`15.45 FPS`** / Mean `64.72 ms` / P50 `64.35 ms` / **P95 `94.55 ms`** / P99 `130.62 ms` / `426` 物理步 / `85.27s` 模拟推进 / 0 报错。
  - `gp_self = 44.932 ms/f`（**`48.940 ms/step`**），`diag = 499.7 ms`。
- **Release 1.5×**（`auto-w-after-o182-rel-1.5x`，`otherCPU=8.2%/9.4%，pk=21.2%`）：
  - **`41.07 FPS`** / Mean `24.35 ms` / P50 `16.99 ms` / **P95 `52.51 ms`** / P99 `72.45 ms` / 慢帧 `34.5%` / `449` 步 / `89.92s` / 0 报错。
- **Release 1.0×**（`auto-w-after-o182-rel-1.0x`，`otherCPU=8.9%/10.3%，pk=24.6%`）：
  - **`47.37 FPS`** / Mean `21.11 ms` / P50 `14.07 ms` / **P95 `48.93 ms`** / P99 `68.08 ms` / 慢帧 `43.3%` / `448` 步 / `59.87s` / 0 报错。

---

## 二、O182 最新 Top 25 游戏自耗热点与 Top 15 含子热点

### 2.1 Top 25 Gameplay Self Hotspots（`426` 步，总 `gp_self = 20,848.6 ms = 48.940 ms/step`）

| # | 函数 | Self (ms) | ms/step | 占比 | Calls | us/call |
| :-: | :--- | ---: | ---: | ---: | ---: | ---: |
| 1 | `unit.gd::_physics_process` | 1,391.4 | 3.266 | 6.7% | 147,204 | 9.45 |
| 2 | `building.gd::_process` | 528.6 | 1.241 | 2.5% | 139,676 | 3.78 |
| 3 | `fog_of_war.gd::rebuild` | 523.9 | 1.230 | 2.5% | 229 | 2,287.95 |
| 4 | `battle.gd::actor_visible_to_slot` | 456.7 | 1.072 | 2.2% | 223,255 | 2.05 |
| 5 | `unit.gd::_fire_shot` | 456.3 | 1.071 | 2.2% | 1,363 | 334.78 |
| 6 | `battle.gd::_draw_hp_overlay` | 417.7 | 0.980 | 2.0% | 464 | 900.18 |
| 7 | `unit.gd::_refresh_target` | 372.2 | 0.874 | 1.8% | 47,189 | 7.89 |
| 8 | `unit.gd::_slide_across_bridge_layers` | 339.7 | 0.797 | 1.6% | 28,404 | 11.96 |
| 9 | `fog_of_war.gd::rasterize` | 272.3 | 0.639 | 1.3% | 458 | 594.59 |
| 10 | `fog_of_war.gd::raster_vacated` | 267.6 | 0.628 | 1.3% | 16,326 | 16.39 |
| 11 | `fog_of_war.gd::raster_disc` | 247.4 | 0.581 | 1.2% | 26,071 | 9.49 |
| 12 | `unit.gd::_sync_special_flags` | 236.7 | 0.556 | 1.1% | 168,536 | 1.40 |
| 13 | `battle.gd::_update_depth_order` | 229.1 | 0.538 | 1.1% | 464 | 493.84 |
| 14 | `minimap.gd::_draw` | 213.2 | 0.501 | 1.0% | 136 | 1,567.89 |
| 15 | `fog_of_war.gd::_apply_live_masks` | 200.6 | 0.471 | 1.0% | 229 | 875.95 |
| 16 | `shp_detail.gd::draw` | 197.1 | 0.463 | 0.9% | 83,820 | 2.35 |
| 17 | `held_sight_leases.gd::expire` | 193.8 | 0.455 | 0.9% | 884 | 219.24 |
| 18 | `unit_selection_outline.gd::begin_known` | 185.7 | 0.436 | 0.9% | 42,067 | 4.41 |
| 19 | `unit_selection_outline.gd::capture_active` | 181.2 | 0.425 | 0.9% | 73,048 | 2.48 |
| 20 | `fog_of_war.gd::_publish_combat_sight` | 175.7 | 0.412 | 0.8% | 261 | 673.08 |
| 21 | `unit.gd::_tick_skills` | 172.4 | 0.405 | 0.8% | 137,507 | 1.25 |
| 22 | `ai_unit_dispatch.gd::_begin` | 156.5 | 0.367 | 0.8% | 890 | 175.88 |
| 23 | `unit.gd::_weapon_domain_valid` | 137.3 | 0.322 | 0.7% | 47,021 | 2.92 |
| 24 | `unit.gd::_process_combat` | 132.7 | 0.311 | 0.6% | 106,173 | 1.25 |
| 25 | `ra2_art.gd::_load` | 131.1 | 0.308 | 0.6% | 27 | 4,854.11 |

### 2.2 Top 10 Gameplay Inclusive Hotspots

1. `unit.gd::_physics_process` — `28.714 ms/st`（self `3.266`）
2. `fog_of_war.gd::_process` — `6.801 ms/st`（`rebuild` `6.336`）
3. `unit.gd::_process_combat` — `6.107 ms/st`（`_refresh_target` `3.725`）
4. `building.gd::_process` — `5.741 ms/st`
5. `unit.gd::_draw` — `5.610 ms/st`（`_draw_pose` `4.791`）
6. `house_ai.gd::_process` — `4.844 ms/st`（`run_decisions` `4.320`，`_manage_base` `2.494`）
7. `battle.gd::_process` — `4.077 ms/st`
8. `unit.gd::_move_toward` — `3.499 ms/st`
9. `building.gd::_draw` — `3.191 ms/st`
10. `battle.gd::_draw_hp_overlay` — `2.921 ms/st`

---

## 三、历史判退方案禁区（严禁原样重做）

### 第三十二批新增判退禁区
1. **`Unit._weapon_for_target` 用 `s.has_all(_special_keys_snap)` 判定 `_SF_WEAPON_MOD`**：`+27.11%`（满编 341/344 单位 `special` 含多键，`has_all` 反而比原逻辑慢）。
2. **`ExpansionRules.talent_rank` 拆分 `is Unit / is Building` 强类型分支**：`+17.64%`（83% 非 ally 单位旧版首行即早退）。
3. **`ExpansionRules.temporary` 前置 `not sp.is_empty()` 检查**：`+6.18%`（99% 单位 `special` 非空）。
4. **`LocalTraffic.bridge_direction` 将 `has_any_decks()` 提到距离早退之前**：`+53.67%`（静止单位原距离早退无需查 `_navigation_world()`）。

### 既有关键禁区与架构红线
- 第三十一批判退：`SightBatch` 8 桶合并遮罩（`+71.89%`）、`raster_vacated` 三元替换 `clampf`（`+16.38%`）、`_apply_live_masks` `set_data` 复用（`+0.28%`）、`ScoutTileObj.new()`（`+7.77%`）、`ShpDetail.draw` `size` 分支（`+4.21%`）。
- 回归红线：`FogOfWar._hold_vacated_scouts(scouts, remaining)` 严禁改签名；`_FoundTrack` 未脏路径严禁 `.clear()` 已移交给 `_foundation_keys` 的数组；`local_traffic.gd` 使用 `BattleRequest._team_by_slot` 前须检查 `_team_by_slot_count != house_teams.size()`；`UnitSelectionOutline.begin_known` 须保留 `vp.get_canvas_transform()` 分量比对兼容同帧变焦。
- 严禁触碰并行会话目录：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`、`scripts/units/sparkcore_*`。

---

## 四、第三十三批（O183–O188）推荐候选清单（主攻 P95 尖峰压制 + 剩余大矿）

> 当前 Release 1.5× 均帧已达 `41.07 FPS / P50 16.99 ms`，1.0× 已达 `47.37 FPS / P50 14.07 ms`，**距离验收目标的核心矛盾已从平均帧率转为 P95 尖峰帧（1.5× P95 `52.51 → ≤33.33 ms`，1.0× P95 `48.93 → ≤16.67 ms`）**！下一批优先解剖并斩断同步尖峰与 Top 10 含子大矿：

1. **O183 · `RA2Art._load` 4.85 ms 同步加载尖峰（Top 25：`27` 次 × `4.85 ms = 131.1 ms`！）+ `Building._draw_ra2_sprite` 静态字段缓存（含子 `3.191 ms/st`）**：
   - 核查 `ra2_art.gd::_load` 为何在 30s 战斗中途反复触发 27 次 `~5 ms` 同步加载（是否受限于旧缓存淘汰上限或未缓存的动画/破损/建造/残骸图集）；同步为 `Building._ra2` 接入与 O180 `Unit._ra2` 同款的静态字段缓存，直降 `Building._draw_ra2_sprite`（`1,061 ms` 含子）与 `Building._draw_ra2_anim`（`536 ms` 含子）。
2. **O184 · `FogOfWar` 尖峰与核心光栅化削峰（含子 `6.801 ms/st`，单次 `rebuild` 含子达 `~12 ms`！）**：
   - `FogOfWar.rebuild()` 单次含子高达 `~12 ms` 是每 2 物理步一次的周期性 P95 尖峰来源！深挖：
     - `SightBatch.raster_disc`（`0.581 ms/st`）+ `VacatedScratch.raster_vacated`（`0.628 ms/st`）探索按量化半径预计算圆盘扫描线半宽查表或整数增量；
     - `HeldSightLeases.expire`（`0.455 ms/st`）核查为何每帧仍需 `source != shadow`（如能在 `FogOfWar` 内部写操作处维护轻量修订号 `_held_rev`，仅当外部篡改或修订号变化时核查？需严格通过 `fog_expiry_equivalence_regression` 714/714！）。
3. **O185 · `Unit._fire_shot` + `Projectile._explode` 瞬发弹零节点快路（自耗 `1.071 ms/st` / `_explode` 含子 `2.381 ms/st`）**：
   - 剖析 `Projectile._explode`（1,349 次含子 `973.8 ms`）内部最贵子调用，同时评估常规 `ra2_inviso` 瞬发弹跳过 `Projectile.new() + add_child(p) + _ready() + queue_free()` 场景树节点震荡的 0 差异直结快路。
4. **O186 · `PathService` 建图/重建尖峰（`_stamp_native_aligned` `2.84 ms/c`、`_build_zones` `1.76 ms/c`、`_refresh_water_cost` `1.34 ms/c`、`line_walkable` `66.5 ms`）**：
   - 建筑摧毁/建造时同步重建寻路网格与连通区是典型的 P95/Max 尖峰来源，核查增量局部刷新与 `line_walkable` 内层优化。
5. **O187 · `Unit._process_harvester`（`2.608 ms/st` 含子）+ `Building._tick_unit_queue`（`1.75 ms/st` 含子）**：
   - 连续多批未碰过的两座中等大矿，剖析其下游调用链寻找高性价比减量。
6. **O188 · 剩余 `45k` `Battle.actor_visible_to` 包装调用清零 + `Battle._draw_hp_overlay`（`2.921 ms/st` 含子）二轮精简**：
   - 重点排查 `unit_status.gd` / `ra3_ground_shadow.gd` / `auto_w_*.gd` / `powered_unit.gd` 剩余 `actor_visible_to` 热点。
