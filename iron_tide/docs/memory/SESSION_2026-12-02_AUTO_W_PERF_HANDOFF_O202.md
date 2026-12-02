# 开启 Auto W 战场性能优化交接手册（v0.37 · O202 冻结基线 → 第三十七批 O203–O207）

- **更新日期**：2026-12-02
- **当前版本**：`v0.37`（`iron_tide/project.godot`，严禁自行升版本）
- **冻结基线**：`O202`（隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产仓库 `c:\Users\admin\IronTide\iron_tide` 已精准同步 13 个脚本，25 套无头回归——18 套官方标准 + 3 套桥/建筑动画专项 + `cadence_saved` + `ai_strategy_cadence_saved` + `selection_outline_regression` + `world_health_batch_regression`——100% 全绿，生产无头加载 `battle.tscn` `PROD_LOAD EC=0 ERR_COUNT=0`，`TMP_REMAINING=0`）。
- **验收目标**：全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI，尤复速度 4 基准节奏、开启 Auto W、`auto_w_disabled=False`、隔离进程关闭自动存档、15 Hz 物理目标、每渲染帧最多 1 物理步）下达到 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms）**。

---

## 一、O202 冻结基线参考（同窗 A/B 实测，全部 0 报错、`auto_w_disabled=False`）

> **验收规范提醒**：下轮正式 A/B 对照须在**同档、同画质、同倍速下重测 `O202`（A 组）**，本节数字仅作交接参考，不与新候选跨宿主机负载窗硬比。

- **Native 1.5×**（`auto-w-after-o202-native-1.5x`，`otherCPU=25.7%/25.3%，pk=44.4%`）：
  - `14.32 FPS` / Mean `69.84 ms` / P50 `69.96 ms` / P95 `96.35 ms` / P99 `113.64 ms` / Max `150.5 ms` / 慢帧 `410/430 (95.3%)` / `409` 物理步 / `81.81s` 模拟推进 / 0 报错。
  - `gp_self = 20,866.2 ms`（`51.018 ms/step`），`diag_self = 542.5 ms`。
- **Release 1.5×**（`auto-w-after-o202-rel-1.5x`，`otherCPU=16.2%/17.2%，pk=29.2%`）：
  - `32.34 FPS` / Mean `30.92 ms` / P50 `24.93 ms` / P95 `57.64 ms` / P99 `71.08 ms` / Max `104.8 ms` / 慢帧 `451/972 (46.4%)` / `450` 步 / `90.03s` / 0 报错。
- **Release 1.0×**（`auto-w-after-o202-rel-1.0x`，`otherCPU=18.2%/19.9%，pk=31.7%`）：
  - `38.62 FPS` / Mean `25.89 ms` / P50 `19.13 ms` / P95 `53.20 ms` / P99 `65.63 ms` / Max `103.2 ms` / 慢帧 `619/1159 (53.4%)` / `450` 步 / `60.10s` / 0 报错。

---

## 二、O202 最新热点全貌（`409` 步，`BattleHUD` 4 项与 `_draw_hp_overlay` 踢出 Top 15 尖峰，`AiUnitDispatch._begin` 踢出 Top 20 Self）

### 2.1 Top 15 Per-Call Spikes（单次调用尖峰，calls ≥ 5）

| # | 函数 | Incl/call (ms) | Self/call (ms) | Calls | Total Incl (ms) |
| :-: | :--- | ---: | ---: | ---: | ---: |
| 1 | `fog_of_war.gd::rebuild` | **12.699** | 2.436 | 215 | 2,730.2 |
| 2 | `bridge_damage.gd::restore` | **11.127** | 0.417 | 14 | 155.8 |
| 3 | `skirmish_economy.gd::placement` | **9.387** | 0.589 | 21 | 197.1 |
| 4 | `battle.gd::Battle._flush_path_refresh` | **7.969** | 0.003 | 5 | 39.8 |
| 5 | `battle.gd::Battle._refresh_pathing` | **7.418** | 0.492 | 19 | 140.9 |
| 6 | `path_service.gd::PathService.rebuild_terrain` | **6.710** | 0.041 | 19 | 127.5 |
| 7 | `fog_of_war.gd::_process` | **6.687** | 0.041 | 430 | 2,875.3 |
| 8 | `building.gd::Building._die` | **6.427** | 0.011 | 5 | 32.1 |
| 9 | `building_crew.gd::eject` | **5.587** | 0.032 | 5 | 27.9 |
| 10 | `house_ai.gd::_manage_base` | **5.561** | 0.004 | 163 | 906.4 |
| 11 | `ai_bridge_repair.gd::_compute_reachable` | **5.154** | 0.018 | 8 | 41.2 |
| 12 | `house_ai.gd::run_decisions` | **4.788** | 0.058 | 326 | 1,561.0 |
| 13 | `battle.gd::Battle._process` | **3.815** | 0.054 | 430 | 1,640.3 |
| 14 | `flow_field.gd::FlowField._expand_to` | **3.360** | 2.403 | 40 | 134.4 |
| 15 | `academy.gd::built` | **3.321** | 0.012 | 9 | 29.9 |

### 2.2 Top 20 Gameplay Self Hotspots（总 `gp_self = 20,866.2 ms`，`409` 步）

| # | 函数 | Self (ms) | ms/step | 占比 | Calls | us/call |
| :-: | :--- | ---: | ---: | ---: | ---: | ---: |
| 1 | `unit.gd::Unit._physics_process` | 1,575.7 | 3.853 | 7.6% | 140,483 | 11.22 |
| 2 | `building.gd::Building._process` | 580.9 | 1.420 | 2.8% | 129,238 | 4.49 |
| 3 | `fog_of_war.gd::rebuild` | 523.8 | 1.281 | 2.5% | 215 | 2,436.46 |
| 4 | `battle.gd::Battle._draw_hp_overlay` | 509.0 | 1.244 | 2.4% | 430 | 1,183.64 |
| 5 | `fog_of_war.gd::SightBatch.rasterize` | 460.0 | 1.125 | 2.2% | 430 | 1,069.69 |
| 6 | `unit.gd::Unit._fire_shot` | 443.8 | 1.085 | 2.1% | 1,296 | 342.46 |
| 7 | `unit.gd::Unit._refresh_target` | 419.9 | 1.027 | 2.0% | 45,317 | 9.27 |
| 8 | `unit.gd::Unit._slide_across_bridge_layers` | 394.6 | 0.965 | 1.9% | 27,374 | 14.42 |
| 9 | `battle.gd::Battle.actor_visible_to_slot` | 330.0 | 0.807 | 1.6% | 136,640 | 2.42 |
| 10 | `fog_of_war.gd::VacatedScratch.raster_vacated` | 266.8 | 0.652 | 1.3% | 15,334 | 17.40 |
| 11 | `unit.gd::Unit._sync_special_flags` | 259.9 | 0.635 | 1.2% | 160,969 | 1.61 |
| 12 | `held_sight_leases.gd::expire` | 224.9 | 0.550 | 1.1% | 851 | 264.33 |
| 13 | `minimap.gd::MiniMap._draw` | 212.7 | 0.520 | 1.0% | 124 | 1,714.98 |
| 14 | `battle.gd::Battle._update_depth_order` | 212.4 | 0.519 | 1.0% | 430 | 493.84 |
| 15 | `fog_of_war.gd::_publish_combat_sight` | 204.4 | 0.500 | 1.0% | 239 | 855.28 |
| 16 | `fog_of_war.gd::_apply_live_masks` | 193.0 | 0.472 | 0.9% | 215 | 897.80 |
| 17 | `unit_selection_outline.gd::begin_known` | 192.6 | 0.471 | 0.9% | 39,733 | 4.85 |
| 18 | `shp_detail.gd::draw` | 186.0 | 0.455 | 0.9% | 79,192 | 2.35 |
| 19 | `unit.gd::Unit._tick_skills` | 184.5 | 0.451 | 0.9% | 131,236 | 1.41 |
| 20 | `unit_selection_outline.gd::capture_active` | 183.6 | 0.449 | 0.9% | 69,008 | 2.66 |

---

## 三、历史判退方案禁区与红线（严禁原样重做）

### 第三十六批新增判退禁区
1. **`Unit._sync_special_flags` / `_physics_process` 入口内联 1-key / 2-key（`_sk0`/`_sk1`）快路**：ABBA **`+13.45% ~ +22.03%`** 负收益。满编 3v3 中 **301/342（88%）** 单位 `special.size() >= 3`，前置 1/2-key 分支对绝大多数单位是纯未命中负担。
2. **`Battle._draw_hp_overlay` 在屏幕裁剪前前置 `need_any`（满血/护盾判断）**：ABBA **`+18.69%`** 负收益。满编 250 栋敌方建筑均带 `brutal_shield`，先判护盾反而拖慢屏幕外建筑筛选；仅可在 `if on_screen:` 内跳满血无护盾建筑。
3. **`Battle._draw_hp_overlay` 在 45° 等距屏幕投影前加轴对齐世界坐标 AABB 反投影双层裁剪**：ABBA 单位 **`+5.34%`**、建筑 **`+9.00%`** 负收益。45° 菱形视口反投影成轴对齐 AABB 面积翻倍覆盖半图，不如单层 2×2 标量投影快。

### 第三十三～三十五批关键判退与架构红线
- **第三十五批判退**：`SkirmishEconomy.placement()` 候选生成前置 `zones_allow`（`+54.18%`）；`AiUnitDispatch.allow()` 满员拒绝分支额外写 `_dispatch_scan_frame` + 二次查 `WAITING`（`+3.91%`）；`HouseAI._process()` 在 `_decision_wall >= LARGE_DECISION_INTERVAL` 后跨帧延后（违反 `cadence_saved` 契约）。
- **第三十四批判退**：`FogOfWar.rebuild()` 单位循环内联 `_is_plain_aa_vision`（`+2.88%`）。
- **第三十三批判退**：`SightBatch` GDScript 逐字节替代 `Image.fill_rect`（`+163.8%`）；`_sync_mask_span` `_mask_rgba` + `set_data()` 替代 `set_pixel`（`+12.62%`）；`BattleNeighborhood` 仅打包整型字典键无扁平数组（`+1.04%`）。
- **关键不变量与红线**：
  - `ShpDetail._shp_detail_refs` 必须维持引用写回以配合 `ra2_art.gd` 256MB LRU 双帧交换；
  - `BattleHUD._prod_tip_keys` 必须包含完整 `guide_ctx_sig`（`owned_sig`、`rules_mode`、`struct_ready`、`structure_jobs` 及施工中建筑）；
  - `UnitSelectionOutline` 帧内缩放缓存键必须包含 `w_cam.zoom == _frame_w_zoom`；
  - 严禁触碰并行会话目录（`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`、`scripts/units/sparkcore_*`）。

---

## 四、后续执行铁律与第三十七批（O203–O207）大头攻坚清单

> **用户明确要求（后续每轮铁律）**：**只扣真大头，大头打下去后再重采样切下一批新大头，不再分散精力去抠 `<1%` 的零碎小函数。**
> - 每轮所有候选必须从当前 Top 5 Self / 占比 `≥ 2%` 主干大头，或直接拖垮 P95 的头号尖峰（如 `FogOfWar` 整条链路 `12.7 ms/c`）中选出；
> - 允许跨子模块做结构性重构（如脏标事件驱动、静态休眠/分桶批处理、消除逐节点空转），目标让该大头实打实掉出 Top 5 / 显著拉低整帧 P95 后，再重采样打下一块新大头。

### 当前 Top 大头总账（O202 实测，409 步，`gp_self = 20,866.2 ms`）
1. **第一大头 · `Unit` 每物理步主循环群（合计 `2,834 ms` / `13.6%` `gp_self`）**：`Unit._physics_process`（`1,575.7 ms`, 7.6%）+ `Unit._fire_shot`（`443.8 ms`, 2.1%）+ `Unit._slide_across_bridge_layers`（`394.6 ms`, 1.9%）+ `Unit._sync_special_flags`（`259.9 ms`, 1.2%）+ `Unit._tick_skills`（`184.5 ms`, 0.9%）。
2. **第二大头 · `FogOfWar` 迷雾整条链路（合计 `1,873 ms` / `9.0%` `gp_self`，且是单次 `12.7 ms` 拖死 P95 的头号尖峰）**：`rebuild`（`523.8 ms`）+ `SightBatch.rasterize`（`460.0 ms`）+ `VacatedScratch.raster_vacated`（`266.8 ms`）+ `HeldSightLeases.expire`（`224.9 ms`）+ `_publish_combat_sight`（`204.4 ms`）+ `_apply_live_masks`（`193.0 ms`）。
3. **第三大头 · `Building._process` 300 建筑逐帧空转（`580.9 ms` / `2.8%` `gp_self`，129,238 calls）**：满血、无武器、非施工、无特效的静态建筑每帧全路径轮询。
4. **第四大头 · `Battle._draw_hp_overlay` 血条叠加渲染（`509.0 ms` / `2.4%` `gp_self`）** 与 **第五大头 · `Unit._refresh_target` + `Battle.actor_visible_to_slot` 索敌可见性（合计 `749.9 ms` / `3.6%`）**。
5. **P95 偶发尖峰大头**：`BridgeDamage.restore`（`11.13 ms/c` Top 2 Spike）+ `Battle._refresh_pathing` / `PathService.rebuild_terrain`（`7.42 / 6.71 ms/c` Top 5–6 Spike）。

### 第三十七批（O203–O207）优先攻坚排期（先砸碎前 3 块最大头）
1. **O203 · `FogOfWar` 头号尖峰深挖拆骨（目标压低 `12.7 ms/c` 尖峰与 `951 ms` 光栅/到期耗时）**：重构 `SightBatch.rasterize` + `VacatedScratch.raster_vacated` + `HeldSightLeases.expire`，严保 `fog_expiry_equivalence` 714/714 与 `fog_hold_equivalence` 300/300。
2. **O204 · `Unit._sync_special_flags`（16 万次）事件/脏标化 + `Unit._tick_skills`（13 万次）无技能剪枝 + `Unit._physics_process` 静止/常规态大瘦身**：先压平 `Unit` 每物理步最厚的一层壳。
3. **O205 · `Building._process`（`580.9 ms` / 12.9 万次）静态建筑轻量休眠/活跃集分离**：300 栋建筑中满血、无炮塔、非施工、无特效的静态建筑不再每帧跑全套分支（保持动画、停电、受损冒烟与建造 0 差异）。
4. **O206 · `Unit._slide_across_bridge_layers`（`394.6 ms`）缓存 `_overpass` 去 2.7 万次 RTTI + `Unit._fire_shot`（`443.8 ms`）热路径大瘦身**。
5. **O207 · `Battle._draw_hp_overlay`（`509.0 ms`）结构性减负 + `BridgeDamage.restore` / `PathService.rebuild_terrain` 11 ms P95 尖峰削平**。

---

## 五、新会话一键接力口令

> 「读取 `iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O202.md`，从 `v0.37 / O202` 冻结基线严格按『只扣真大头，打下去再切下一块大头，不碰 `<1%` 零碎小头』推进第三十七批（`O203–O207`）：集中火力先拆 `FogOfWar` 12.7 ms 头号尖峰（`SightBatch.rasterize` + `VacatedScratch` + `HeldSightLeases.expire`）、`Unit._physics_process` / `_sync_special_flags` / `_tick_skills` / `_fire_shot` / `_slide_across_bridge_layers`、`Building._process` 300 建筑逐帧空转，以及 `Battle._draw_hp_overlay` 与 `BridgeDamage.restore` 11 ms 尖峰。」
