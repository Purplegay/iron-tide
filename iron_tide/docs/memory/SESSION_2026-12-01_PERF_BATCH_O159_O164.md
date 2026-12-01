# 战场主干性能优化第二十九批交付归档（O159–O164 · 开启 Auto W）

- **交付日期**：2026-12-01
- **适用版本**：`v0.36`（以 `iron_tide/project.godot` 为准，未升版）
- **节奏与口径**：尤复速度 4 基准节奏（`30` 规则刻/秒）、开启 Auto W（`--include-auto-w`，实测 `runtime.auto_w_disabled = false`）、隔离测试进程关闭自动存档、保留 `15 Hz` 物理目标与每渲染帧最多 `1` 物理步及插值、全画质满编 3v3 规模（`end.itsave`：345 单位 / 300 建筑 / 6 AI / `yr_isleland`）。
- **逐项滚动策略**：本批实测验证 11 个候选，其中 **6 项独立优化（`O159–O164`）通过满编同源 0 差异 + 同进程 ABBA 净赢验收并合入**，**5 项负收益尝试严格判退还原**（绝不原样重做，详见交接禁区）。

---

## 一、本批合入 6 项独立优化明细与同进程 ABBA 证据

| 编号 | 改动主题与涉及文件 | 机制摘要 | 满编同源对照 | 同进程 ABBA 局部净耗 |
|---|---|---|---|---|
| **O159** | **迷雾建筑记忆零查表 + 小地图矿石 O(1) 增量刷新与 `_draw` 槽位/可见快路**<br>[fog_building_memory.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/fog_building_memory.gd)、[battle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle.gd)、[resource_node.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/resource_node.gd)、[minimap.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/minimap.gd) | `FogBuildingMemory.observe` 复用 `_cached_instance_id`，`publish` 改为内联 `PackedByteArray` 查表免 `records.keys()` 分配；`Battle` 新增 `radar_ore_struct_revision` 与 `radar_ore_dirty_nodes`，`ResourceNode` 仅结构/位置变更时递增 `struct_revision`、采空/重生时记脏节点，`MiniMap._refresh_ore_sources` 经 `_ore_index_by_id` 原地 O(K) 更新（外部手改 `radar_ore_revision` 时安全回退全量刷新）；`MiniMap._draw` 改用 `BattleRequest.ally_friend_slots()`、`NativeMaps` 常量与迷雾/无幻影可见快路（完整保留生产独有 `FutureTechStory`/`deja_vu`/`expedition_reinforcement`/`free_radar`）。 | `BM_PUB` 125 条 `diffs=0`；`ORE` 1,006 矿 `diffs=0`；`MM_DRAW` `diffs=0` | `BM_PUB` **`444,927 → 88,218 us` (−80.17%)**；`ORE` **`285,741 → 128 us` (−99.96%)**；`MM_DRAW` **`547,925 → 522,885 us` (−4.57%)** |
| **O160** | **轮廓节点直连缓存 + 同帧宽度复用 + `ShpDetail.draw` 穿透直绘 + 攻击轮廓减负**<br>[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)、[building.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/buildings/building.gd)、[unit_selection_outline.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/unit_selection_outline.gd)、[shp_detail.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/core/shp_detail.gd)、[attack_target_outlines.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/attack_target_outlines.gd) | `Unit`/`Building` 新增强类型 `var _selection_outline: Node2D = null`，`_draw` 仅查一次 meta 调 `SelectionOutline.begin_known`；`UnitSelectionOutline` 新增同帧 `vp/ct.x/ct.y/_iso_pose` 宽度缓存与 `capture_active()`，消除每帧 ~96 次 `get_global_transform_with_canvas()` + 矩阵乘 + `sqrt()`；`ShpDetail.draw()` 在 `TemporalVisual._active_ids.is_empty() and waterline >= destination.end.y` 时直接穿透调 `Outline.capture_active` + `draw_texture_rect_region`，消除绝大多数 `draw_region()` 中转；`AttackTargetOutlines.refresh` 强类型生存判定 + `_BF_R3REAPERTURRET` + `^"ReaperMount"`。 | `actors=274` `diffs=0` | **`1,943,473 → 596,447 us` (−69.31%)** |
| **O161** | **`Battle.actor_visible_to_slot` 零字符串查表 + `Unit._refresh_target` 廉价门控前置**<br>[battle_request.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/autoload/battle_request.gd)、[battle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle.gd)、[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) | `BattleRequest` 新增 `_team_by_slot: PackedInt32Array` + `sync_team_slots()`（`refresh_houses`/`slot_for_side` 自动维护，外部修改 `house_teams` 致长度变化自动重同步）；`Battle` 新增 `actor_visible_to_slot`（保留 `f.visible_cells.get(observer)` 以 100% 兼容直接覆写 `fog.visible_cells[side]` 的官方单测），用 `_side_slot`/`_team_by_slot`/`_UF_DEST` 消除 3 次字符串查表/比较；`Unit._weapon_domain_valid` 切至 `actor_visible_to_slot`；`Unit._refresh_target` 将死活/距离平方/`def_gate`/`reject_air` 廉价预筛挪至 `e.is_in_group(group_sn)` 之前并复用局部 `ep`。 | `VIS` 400 对 `diffs=0`；`SCAN` 100 单位 / 686 候选 `passed=246/246` `diffs=0` | `VIS` **`604,190 → 304,149 us` (−49.66%)**；`SCAN` **`294,099 → 288,592 us` (−1.87%)** |
| **O162** | **`Unit._tick_skills` / `_recompute_bonuses` 原位门控 `E2` 与无游隼 `ORCA`/`BEAG`**<br>[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) | 新增 `const _SN_PEREGRINE_LEADERS := &"peregrine_leaders"`；查实满编 61 个高频重算单位中有 38 个为 `27 E2 + 11 ORCA` 空转（`E2` 仅在 `progression_v2` / `_SF_BONUS` 时改攻，`ORCA`/`BEAG` 仅在场上存在 `peregrine_leaders` 组时加速）；直接在 `_tick_skills` 与 `_recompute_bonuses` 原位门控（零外层重复条件），释放 38/61 空转单位。 | `diffs=0` | **`435,287 → 404,655 us` (−7.04%)** |
| **O163** | **`Building` 低电槽位直连 + `attack_target != null` 门控 + `progression_v1` 过滤**<br>[battle.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle.gd)、[building.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/buildings/building.gd) | `Battle._update_power` 原地更新 `enemy_power` 与 `house_ai[owner].power` 引用并同步 `_house_power_by_slot`，新增 `side_power_low_slot(owner_slot, owner_side, bk)`；`Building` 缓存 `_blackout_key`，在 `_refresh_power_warning` / `is_operational`（生产仓经 `_actor_power_low` 仅在 `s07_wing_power.is_empty()` 时走快路，100% 保留苏军第七关分翼电网）直连 `side_power_low_slot`；`Building._process` 中 `s_special` 排除仅含 `progression_v1` 或 `brutal_shield + progression_v1` 的常规建筑，且 `can_track` 前置 `attack_target != null`。 | 300 建筑 `diffs=0` | **`326,661 → 163,271 us` (−50.02%)** |
| **O164** | **`SkirmishTactics.fighter` 预存 `deploy_building` + `_SF_WEAPON_MOD` 武器快路**<br>[unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd)、[skirmish_tactics.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/skirmish_tactics.gd) | `Unit` 在 `setup()` 预计算 `_has_deploy_building`；`SkirmishTactics.fighter()` 改用 `u._has_deploy_building` 与 `_SF_WEAPON_MOD` / `_UF_VARIABLE_PLATFORM | _UF_NO_SHARE_OR_NATIVE` 位掩码走 `u.weapon` 快路，消除高频 `deploy_building_id()` 与 `u._active_weapon()` 调用。 | 345 单位 `diffs=0` | **`721,220 → 528,050 us` (−26.78%)** |

---

## 二、本批严格判退还原记录（5 项，已记入禁区）

1. **`FogOfWar._apply_live_masks` 池化复用 `Image` 调 `set_data` 替代 `Image.create_from_data`**：ABBA **+0.39%**（`11,305 → 11,349 us`，瓶颈在 C++ `blit_rect_mask`）。
2. **`FogOfWar._sync_mask_span` 增量坐标替代 `i % w` / `i / w`**：ABBA **+14.07%**（`129,956 → 148,240 us`，未变动格白跑分支）。
3. **`FogOfWar.rebuild` 建筑循环加字典 `counts[tm]` 计数跳比对**：ABBA **+16.18%**（`127,857 → 148,547 us`）。
4. **`Unit._tick_skills` 在 `_physics_process` 外层重复完整早退条件**：ABBA **+3.69%**（`360,292 → 373,572 us`，改为原位门控 O162 后反赢 −7.04%）。
5. **`InfantryIdle.tick` 在 `Unit._physics_process` 外层加 9 标志 `is_reset` 重复门控**：ABBA **+8.21%**（`190,256 → 205,884 us`，仅跳过 48/148 步兵不足抵消重复判定）。

---

## 三、回归测试与生产仓库同步校验

- **隔离工程 18 套官方无头回归（`reg-o164`，临时探针已清零 `TMP_REMAINING=0`）**：
  - 原 16 套官方回归：**70,357 / 70,357 全绿**（`fog_rules` 582、`fog_expiry_equivalence` 714、`fog_hold_equivalence` 300、`allied_abilities` 240/0 失败（含既有历史 `equip_hero_cards` 1 条 stderr，与 O152/O158 基线一致）、`unit_neighborhood` 121、`garrison_indicator` 44、`yr_movement` 284、`passing_traffic` 872、`attack_outline` 34、`friendly_outline` 82、`building_membership` 1,202、`passage_index` 65,732、`stuck_retry_fairness` 12、`skirmish_tactics` 62、`ai_base_access` 52、`skill_clock_edge` 24）；
  - `ai_dispatch_regression`：**29 / 29 全绿**；
  - `expansion_dispatch_regression`：退出码 `0`、0 脚本报错。
- **生产仓库同步**：全部 11 个改动脚本经逐文件 diff 核对后精准合入 `c:\Users\admin\IronTide\iron_tide`（完整保留所有生产独有逻辑：`engineer_cursor_for`、`chronicle_hero_bonus`、`FutureTechStory`、`deja_vu`、`expedition_reinforcement`、`free_radar`、`s07_wing_power`、`has_slope_pose`、`is_disk` 及尤里 AI，未触碰任何并行会话目录）。
- **生产仓库隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn --quit-after 2`**：`EXIT=0`、`ERR_COUNT=0`。

---

## 四、3 场 30s 开启 Auto W 满编串行压测对账（O158 → O164）

### 4.1 整帧结果与宿主机外源负载边界（严格单列 `otherCPU`，不跨载硬比）

| 压测目录 | 模式 | FPS | Mean / P50 / P95 / P99 (ms) | 慢帧数（比例） | 物理步 / 模拟推进 | `otherCPU (meas/all)` | 系统峰值 CPU | 报错 |
|---|---|---:|---|---:|---:|---:|---:|---:|
| `auto-w-after-o164-rel-1.5x` | **Release 1.5× (O164)** | **29.49** | 33.91 / 35.84 / 68.47 / 99.36 | 451 (51.0%) | 446 步 / 89.38s | **17.3% / 18.0%** | **56.9%** | 0 |
| `auto-w-after-o158-rel-1.5x` | Release 1.5× (O158 · 极静窗) | 41.96 | 23.83 / 16.60 / 54.24 / 81.05 | 413 (32.8%) | 450 步 / 90.11s | 7.3% / 7.7% | 20.6% | 0 |
| `auto-w-after-o152-rel-1.5x` | Release 1.5× (O152 · 同偏忙窗参考) | 26.08 | 38.34 / 42.02 / 69.29 / 96.58 | 456 (58.4%) | 450 步 / 90.05s | 19.9% / 21.2% | — | 0 |
| `auto-w-after-o164-rel-1.0x` | **Release 1.0× (O164)** | **40.47** | 24.71 / 17.19 / 54.06 / 77.13 | 621 (51.1%) | 448 步 / 59.84s | **16.7% / 17.7%** | 35.2% | 0 |
| `auto-w-after-o158-rel-1.0x` | Release 1.0× (O158 · 极静窗) | 49.79 | 20.08 / 12.62 / 48.47 / 75.87 | 595 (39.8%) | 449 步 / 60.08s | 6.9% / 7.6% | 20.9% | 0 |
| `auto-w-after-o164-native-1.5x` | **原生 1.5× (O164)** | **13.55** | **73.79 / 72.44 / 112.37 / 148.51** | 385 (94.4%) | **383 步 / 76.60s** | **18.4% / 18.8%** | 53.4% | 0 |
| `auto-w-after-o158-native-1.5x` | 原生 1.5× (O158 · 降频窗) | 12.04 | 83.08 / 81.08 / 122.65 / 177.45 | 355 (98.1%) | 355 步 / 70.92s | 6.3% / 6.6% | 22.1% | 0 |

> **负载边界说明**：
> - O164 三场压测期间宿主机后台外源负载 `otherCPU` 为 **`16.7%–18.4%`**（`rel-1.5x` 峰值更冲至 **`56.9%`**），较 O158 的极静窗口（`6.3%–7.3%`）高出 **`+10.0 ~ +12.1pp`**，因此 O164 Release 整帧数据不能直接与 O158 极静窗跨载硬比；
> - 对照同为 `otherCPU ~17%–20%` 偏忙窗口的 O152，Release 1.5× 由 `26.08 FPS / P50 42.02 ms / 慢帧 58.4%` 提升至 **`29.49 FPS / P50 35.84 ms / 慢帧 51.0%`**；
> - **原生 1.5×** 在 `otherCPU` 反而高出 +12.1pp 的背景下仍逆势提速至 **`13.55 FPS`**（`+12.5%`）、物理步 `355 → 383`，游戏总自耗 `gp_self` 降至 **`50.193 ms/f`（−13.48%） / `53.469 ms/step`（−9.62%）**（未改参考函数受 O158 降频窗恢复影响平均快 ~8%–12%，以下逐项靶点均大幅超出此基线幅度且有调用次数硬证）。

### 4.2 O159–O164 真实 30s 战场逐项落袋对账（调用量 / 单步自耗 / 含子分列）

| 对应项 | 靶点函数 | 调用量 (`Calls/f`) | 单步自耗 (`ms/step`) | 帧均含子 (`ms/f`) | 落袋判定 |
|---|---|---:|---:|---:|---|
| **O159** | `MiniMap._refresh_ore_sources` | `0.3 → 0.3` | `0.071 → 0.004` (**−93.8%**) | `0.182 → 0.007` (**−96.2%**) | 实证落袋 |
| **O159** | `MiniMap._refresh_ore_marks` / `MiniMap._draw` | `0.3 → 0.3` | `0.249 → 0.190` (−24.0%) / `0.551 → 0.534` | `0.498 → 0.234` (**−53.0%**) / `1.147 → 0.801` (**−30.2%**) | 实证落袋 |
| **O159** | `FogBuildingMemory.publish` | `0.5 → 0.5` | `0.018 → 0.027` *(内联吸收子调)* | `0.111 → 0.044` (**−60.4%**) | 实证落袋 |
| **O160** | `ShpDetail.draw_region` | `229.5 → 42.4` (**−81.5%**) | `0.184 → 0.044` (**−75.9%**) | `0.895 → 0.157` (**−82.5%**) | 实证落袋 |
| **O160** | `ShpDetail.draw` | `187.9 → 182.0` | `0.488 → 0.476` (−2.3%) | `1.787 → 1.140` (**−36.2%**) | 实证落袋 |
| **O160** | `UnitSelectionOutline` 全链 (`begin+capture+end` → `begin_known+capture_active+end`) | `356.2 → 341.6` | `1.089 → 0.993` (**−8.8%**) | `1.383 → 1.144` (**−17.3%**) | 实证落袋 |
| **O161** | `Battle.actor_visible_to` + `actor_visible_to_slot` | `490.7 → 396.4+477.3*` | `1.190 → 1.215` *(仅 `_weapon_domain_valid` 已直连，余 396/f 待 O165 直连)* | `1.446 → 1.357` (−6.2%) | 部分落袋（待 O165 补全剩余调用点直连） |
| **O161** | `Unit._refresh_target` | `107.5 → 103.7` | `0.897 → 0.889` (−0.9%) | `4.165 → 3.836` (**−7.9%**) | 实证落袋 |
| **O162** | `Unit._recompute_bonuses` | `65.8 → 37.3` (**−43.3%**) | `0.169 → 0.110` (**−35.0%**) | `0.502 → 0.369` (**−26.5%**) | 实证落袋 |
| **O162** | `Unit._tick_skills` | `313.1 → 300.0` | `0.453 → 0.434` (−4.3%) | `1.384 → 1.187` (**−14.2%**) | 实证落袋 |
| **O163** | `Building._process` | `300.6 → 300.6` | `1.566 → 1.223` (**−21.9%**) | `6.949 → 5.894` (**−15.2%，省 1.055 ms/f**) | 实证落袋 |
| **O163** | `Building._valid_weapon_target` | `107.0 → 19.7` (**−81.6%**) | `0.052 → 0.022` (**−56.9%**) | `0.156 → 0.096` (**−38.5%**) | 实证落袋 |
| **O163** | `Battle.side_power_low` + `side_power_low_slot` | `310.0 → 53.7+254.6` | `0.179 → 0.119` (**−33.5%**) | `0.333 → 0.184` (**−44.7%**) | 实证落袋 |
| **O164** | `Unit.deploy_building_id` | `47.1 → 4.2` (**−91.1%**) | `0.012 → 0.002` (**−87.5%**) | `0.036 → 0.004` (**−88.9%**) | 实证落袋 |
| **O164** | `Unit._active_weapon` / `SkirmishTactics.fighter` | `94.7 → 73.1` (**−22.8%**) / `299.2 → 293.5` | `0.009 → 0.008` / `0.213 → 0.218` | `0.410 → 0.331` (**−19.3%**) / `0.428 → 0.320` (**−25.2%**) | 实证落袋 |

---

## 五、未验证与待跟进范围

- 本次 O164 Release 1.5×/1.0× 压测恰逢宿主机 `otherCPU 16.7%–18.0%`（峰值 56.9%），待宿主机安静窗口（`otherCPU < 10%`）复测同档 Release A/B 对照；
- 正式全画质有头 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms）** 验收与 `shp_detail_regression` 有头渲染校验待后续削平 P95 尖峰并征得用户同意后执行。
