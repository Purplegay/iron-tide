# 2026-12-04 · 2D 等距大混战（`yr_isleland` 6-AI）1.0× 热点优化与下一步冲 60 FPS 路线

- **目标版本**：`v1.00.32.00`（基线冻结自 `v1.00.31.00` 生产仓）
- **测试场景**：经典 2D 等距大岛图 `yr_isleland` 3v3 6 家冷酷 AI 中后期大混战冻结存档（`isleland_v31_frozen.itsave`，**317 单位 / 331 建筑**，开启迷雾与玩家完整皮肤/特效配置，1600×900 全画质，隔离私有桌面 `windows_isolated_desktop.py`，1.0× 尤复速度 4，`IRON_DISABLE_AUTOSAVE=1`、`IRON_DISABLE_AUTO_W=1`）。
- **验证目录**：`C:\Users\admin\IronTide\.validation\map2d-opt-20261204\`

## 1. 2D 地图基线瓶颈拆解（`v1.00.31.00`）

1. **引擎分阶段（`base2d-phases-1.0x`，Debug 1.0×）**：
   - 无物理步渲染帧（NO-STEP, n=562）：`mean = 17.46 ms`（`proc_ms = 10.61 ms`，`process_callbacks_end -> draw_begin = 3.33 ms`，`draw_begin -> draw_end = 3.26 ms`）。
   - 含物理步帧（HAS-STEP, n=449）：`mean = 44.96 ms`（`logic_ms = 21.54 ms`，`PhysicsServer2D = 4.50 ms`，`proc_ms = 12.33 ms`）。
2. **关键发现**：
   - `Unit._draw` 64,186 次调用中有 **48,557 次（75.6%）** 为离屏早退空跑（源头包括 `_flush_pose_redraws`、`BattleFramePacing._process`、`grizzly_visual_refresh`、`progression_expansion`、`HarvesterIntakeFx` 与 `unit.gd` 11 处直调 `queue_redraw()`）。
   - `Building._process` 高达 3,797.7 ms（5.56 ms/f）：通过无头诊断 `diag_bldg.py` 查实，**所有冷酷 AI 建筑的 `special` 均含 `"brutal_shield"`（部分还含 `&"ai_access_blocked_since"`），导致旧快路 `special.is_empty()` 100% 失效，331 栋建筑几乎全量走慢路！**
   - `Battle._draw_hp_overlay` 1,459 ms（2.14 ms/f）：每帧全量遍历 317 单位 + 331 建筑，且在屏幕粗裁剪之前即计算大量状态标记并重复 `actor_visible_to_slot`。
   - `Battle._update_depth_order` 427 ms：岛图带高架桥使旧 `not has_overpass` 守卫失效，且非物理步渲染帧也在每帧全量重算。
   - 杂项每帧全图扫：`expansion_cards.world_tick`（每帧扫 331 建筑与 4 处空数组复制）、`Battle._update_power`（每帧全图重算 6 家电力）、`attack_target_outlines`（受尤复 4× 游戏时钟影响按 ~40 Hz 而非设计 10 Hz 刷）、`tank_hero.gd:228` 生成返回 `null` 未判空导致每 0.25s 报脚本错误并全图扫描。

## 2. 本轮合入改动清单（12 个脚本，E1–E7）

| 文件 | 改动摘要 |
|---|---|
| `scripts/world/battle.gd` | 缓存按 `_cam_view_rev` 刷新的世界视口保守框 `_ensure_view_world_bounds()`；`_flush_pose_redraws()` 离屏/3D 裁剪；`_draw_hp_overlay()` 缓存视口建筑子集 `_hp_ov_bldgs`、前置屏幕粗裁剪、复用 2D 迷雾显隐；`_update_depth_order()` 补物理步/视角/桥段守卫并放开高架桥静止单位 `_depth_epoch` 快路；`_update_power()` 改物理步+脏标刷新并导出 `_power_low_mask` 位掩码；`_process()` 汇总 `_bldg_global_special` 并维护 `_turning_units` |
| `scripts/world/battle_frame_pacing.gd` | 3D 地图直接跳过 2D 转向重绘循环；2D 地图仅遍历当物理步真实转向的 `battle._turning_units` 且按保守视口框剔除离屏单位 |
| `scripts/units/unit.gd` | `_request_pose_redraw()` 跳过 3D 地图与迷雾不可见单位；11 处高频直调 `queue_redraw()` 统一收口至 `_request_pose_redraw()`；`Unit._draw_pose` 门控空采矿吸口/空状态/空扩展绘制；`draw_hp_bar` 空护盾跳过 `HpBar.draw_shield`；`_physics_process` 登记转向单位；`_slide_across_bridge_layers` 零速/零碰撞掩码早退 |
| `scripts/units/harvester_intake_fx.gd` | `tick`/`extracted` 改走 `actor._request_pose_redraw()` |
| `scripts/units/progression_expansion.gd` | 低血重绘改走 `unit._request_pose_redraw()` |
| `scripts/world/fog_of_war.gd` | 单位 `visible` 由 `false → true` 翻转时触发单次 `u.queue_redraw()`，保证离屏/迷雾跳绘单位入视即绘 |
| `scripts/buildings/building.gd` | 新增 `_BSF_PROC_ANY`、双键缓存 `_b_sk0/_b_sk1`、预计算 `_is_simple_passive_type`/`_is_simple_turret_type`、`_hp_settled` 受损稳定标记与 `_side_bit`，结合 `battle._power_low_mask` 彻底解放冷酷 AI 建筑与空闲炮塔快路；内联 `is_operational()` 与 `_has_ra3_angle`；缓存超武类型与共享组；离屏矿厂跳过卸矿动画扫描；生产队列出口占用按物理帧缓存并门控离屏 `queue_redraw()` |
| `scripts/buildings/support_systems.gd` | `charge_controller`/`sync_charge` 直接使用建筑预缓存 `_sw_is_shared` 与 `StringName` 组名 `_sw_group_sn` |
| `scripts/ui/minimap.gd` | `_refresh_ore_marks` 按 `fog.rebuild_count` 早退跳过无迷雾变化的全图矿格遍历 |
| `scripts/units/expansion_cards.gd` | `world_tick` 对 5 个 `expansion_2_*` 与 `expansion_zones`/`expansion_scraps` 补 `allied_state` 守卫，并用活跃塔索引 `_arc_towers` 消除每帧 331 栋建筑遍历 |
| `scripts/ui/attack_target_outlines.gd` | `tick` 改用 `BattleClock.control_delta(delta)` 恢复设计的 10 Hz 墙钟频率 |
| `scripts/units/tank_hero.gd` | 修复 `spawn_unit` 返回 `null` 时未判空导致每 0.25s 空指针报错及 `scout()` 全图扫描 |

## 3. 实测数据对照（1.0×，禁自动存档与 Auto W）

### 3.1 函数级调用量与局部净耗时（`base2d-native-1.0x` vs `candE7-native-1.0x`，同负载 otherCPU 27.7% vs 26.5%）

| 函数 | 调用次数 (A → B) | 含子耗时 ms/帧 (A → B) | 本层自耗时 ms (A → B) |
|---|---|---|---|
| `gameplay_self` 汇总 | frames 683 → 776 | — | **27.47 → 23.75 ms/f (-13.5%)** |
| `Unit._draw` | **64,186 → 32,000 (-50.1%)** | 2.89 → 2.34 | **78.7 → 42.2 ms** |
| `BattleFramePacing._process` | 683 → 776 | 0.27 → 0.12 | **168.1 → 62.0 ms (-63.1%)** |
| `Battle._draw_hp_overlay` | 683 → 776 | **2.14 → 1.77** | **821.1 → 682.7 ms** |
| `Battle._update_depth_order` | 683 → 776 | **0.63 → 0.37** | **340.6 → 232.1 ms** |
| `Battle._update_power` | **683 → 449 (-34.3%)** | 0.24 → 0.17 | 146.0 → 114.9 ms |
| `Building._process` | 229,287 → 260,654 | **5.56 → 5.00** | 1271.0 → 1460.6 ms（帧数 +13.6%） |
| `Building._actor_power_low` | **92,493 → 7,819 (-91.5%)** | 0.12 → 0.01 | 20.6 → 2.3 ms |
| `Building._superweapon_powered` | **29,061 → 12,855 (-55.8%)** | 0.13 → 0.03 | 7.1 → 3.4 ms |
| `Building._tick_superweapon` | 15,462 → 17,553 | **0.40 → 0.20** | 10.2 → 13.0 ms |
| `Building.unloading_miner` | **14,343 → 9,321 (-35.0%)** | 0.20 → 0.12 | 69.7 → 48.0 ms |
| `expansion_cards.world_tick` | 683 → 776 | **0.32 → 0.01** | **132.1 → 2.3 ms (-98.3%)** |
| `attack_target_outlines.refresh` | **426 → 250 (-41.3%)** | 0.31 → 0.17 | 166.5 → 101.0 ms |
| `tank_hero.scout` | **200 → 1 (-99.5%)** | 0.14 → 0.00 | **91.7 → 0.4 ms（脚本错归零）** |

### 3.2 1.0× Release 同窗 A-B-B-A 正式对照（30s，满物理步 ~450 steps / ~60.3s sim）

| 轮次 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | >33.33ms 慢帧 | Steps / Sim | 宿主机 otherCPU |
|---|---|---|---|---|---|---|---|
| A1 (`frozen_src`) | 42.36 | 23.61 | 17.79 | 45.39 | 383/1272 (30.1%) | 451 / 60.34s | 23.0% |
| B1 (`work_src`) | 42.35 | 23.61 | 17.92 | 46.82 | 382/1272 (30.0%) | 450 / 60.35s | 32.9% (+9.9%) |
| **B2 (`work_src`)** | **41.37** | **24.17** | **18.18** | **47.09** | **379/1242 (30.5%)** | 450 / 60.31s | **30.1%** |
| **A2 (`frozen_src`)** | **39.81** | **25.12** | **19.12** | **47.32** | **413/1195 (34.6%)** | 450 / 60.37s | **29.7%** |
| 低负载单测 `candE7-rel-1.0x` | **45.46** | **22.00** | **16.29** | **43.87** | **335/1364 (24.6%)** | 449 / 60.20s | 26.4% |

## 4. 生产仓回归验证与未验证范围

- **隔离无头回归 11/11 全绿（0 错）**：`battle.tscn --quit-after 1`、`map_render_split_regression`（229/229）、`world_health_batch_regression`（14,561/14,561）、`fog_rules_regression`、`fog_expiry_equivalence_regression`、`fog_hold_equivalence_regression`、`ra3_protocol_2d_3d_regression`（133/133）、`cnc4_gdi_skirmish_regression`、`cnc4_engineer_auto_harvest_regression`（45/45）、`ra3_skirmish_ports`（15,544/15,544）、`gunship_impact_perf_regression`。
- **未验证范围**：主桌面实机有头试玩观感（含 2D 边缘入屏瞬间重绘、高架桥遮挡、矿厂动画与血条显示）；因 `v1.00.31.00` 更新了单位 schema，旧 `v1.00.30.00` 的 3D 存档 1 未能直接载入复测（3D 路径已由无头分流/协议/港口测试覆盖）。

## 5. 下一步冲刺 1.0× 60 FPS（3D 与 2D 共同路线）

1. **纯 GDScript 仍可直接落地的 3 块（预计还能各再涨 +3–6 FPS，并消灭 900 ms 尖峰）**：
   - **中局资产同步加载尖峰治理（3D 主因，~1.37s/30s → ~0）**：把 `HeroVehicle3DModel.mesh_from_vertices`（302 ms）、`native_fx._tex`（249 ms）、`Ra3World3DStage._load_tex`（244 ms）、`native_assets.load_mip_texture`（139 ms）、`Ra3World3DStage._mesh_support_points`（131 ms）、`ra2_sfx._cached_stream`（129 ms）离线预烘为 `.res` / 进局 loading 预热。
   - **3D 舞台单单位去重**：`Ra3World3DStage._sync_entities` 中同一可见移动单位在 `actor_in_view`/`_update_unit_proxy`/`_place_world_model` 重复调 `get_height_at`（401k calls）与 `actor_visible_to_slot`（203k calls），可按本帧一次查表向下传递。
   - **2D 建筑集中驱动**：当前 331 栋建筑即使命中快路，Godot 每帧仍要分发 331 次 GDScript `_process()`（仍占 1.46s self）；将完全静止/离屏被动建筑迁入 `Battle` 统一批量轮询（或关闭逐节点 `_process` 改为统一数组驱动），可把 `Building._process` 从 5.00 ms/f 压到 < 1.5 ms/f。
2. **突破 15 Hz 物理步硬边界（真正稳 1.0× 60 FPS / P95 ≤ 16.67 ms 的关键）**：
   - 无论 2D（317U，物理步 21.5 ms + 碰撞 4.5 ms）还是 3D（156U，物理步 12–15 ms），纯 GDScript 单线程每 4 帧 1 次的 15 Hz 物理步决定了 P95 天花板在 ~35–44 ms。
   - 真正要跨过 P95 ≤ 16.67 ms 门槛，需要按热路径优先级向 **C++ GDExtension** 迁移：
     1. `FogOfWar` 栅格化与租约（`SightBatch.rasterize` + `VacatedScratch.raster_vacated` + `held_sight_leases.expire`，2D/3D 均耗 1.5–2.0s / 30s）；
     2. `LocalTraffic` 局部避让 + `BattleNeighborhood` 空间邻域查询 + `PathService.line_walkable`；
     3. `Unit._physics_process` 移动/目标合法性/武器选择热循环，或把 15 Hz 逻辑中非移动/碰撞的周期扫描（索敌、AI 决策）做跨帧均摊（不降总频率，仅把单步峰值摊平到 4 个渲染帧内）。
