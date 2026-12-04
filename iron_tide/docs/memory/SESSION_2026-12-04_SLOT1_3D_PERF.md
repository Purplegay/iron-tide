# 存档 1（`ra3_sub_zero_hour`）RA3 三维战场大热点优化与验收记录

- 日期：2026-12-04
- 版本：`v1.00.25.00`（自 `1.00.24.05` 递增 `B` 位）
- 基准存档：玩家手动存档 1 只读冻结副本 `slot1_frozen.itsave`（SHA256 `FCF7D3ADFFC3B4B6A0D39458D369D58C63C02386A2B2AE77AA4E2B5042D782B9`，4,616,420 字节）
- 场景规模：RA3 3D 地图 `ra3_sub_zero_hour`（`Ra3World3DStage` 激活）、**156 单位**（含 101 个 `cnc4_model` 单位、RA3 苏联 `R3S_*` 与 RA2 盟军单位）、**157 建筑**（58 `cnc4_model` + 41 `RA3_CIV_SV_BUILDING*` 民房 + `R3S_*` + `GA*`）、**5 家 AI（`enemy, ai2, ai3, ai4, ai5`）+ 玩家（`ally`）**。

## 一、压测口径与隔离约束

- 依用户最新要求，本轮中后期及此后全部 3D 性能验收统一采用 **1.0× 尤复速度 4**（`BattleClock.set_speed(1.0)`，`NORMAL_SCALE = 2.0`，15 Hz 物理步，每渲染帧最多 1 物理步），不再测 1.5×。
- 全程在 `windows_isolated_desktop.py` 私有未激活桌面（1600×900 全画质、RTX 5060 Ti、`--preserve-player`）下执行；通过隔离进程开关强制关闭对局自动存档与远征定时检查点（`autosave_suppressed == true`，零影响正常玩家存档）并关闭全部阵营 Auto W（`auto_w_disabled == true`，不混入系统基线）。
- 隔离基础设施改动（已同步落入生产仓与工具）：
  - `iron_tide/scripts/save/battle_autosave.gd`：新增 `_benchmark_suppressed` 进程级压测禁存档开关（仅在 `IRON_DISABLE_AUTOSAVE == "1"` 且 `IRON_OUT` 非空且用户目录含 `CodexIronTideValidation` 时启用）。
  - `iron_tide/scripts/expedition/runtime.gd`：30s 远征定时检查点接入 `benchmark_suppressed()` 门禁。
  - `tools/performance_soak.gd`、`tools/performance_soak.py`：改用 `BattleClock.set_speed(...)`、注入 `IRON_DISABLE_AUTOSAVE=1` 并启动断言确认自动存档与 Auto W 均已关闭，补充输出 `physics_steps`、`slow_over_16_67_ms`、`slow_over_33_33_ms`、`fps`、`engine_time_scale`。

## 二、逐项独立候选优化与验收记录

> 调用量、局部净耗时与整帧 FPS/P95 分开统计；判退项（C5 地形/道具空间分块）已完整回滚，不推进基线。

### 1. 候选 C1（已验收锁定）
- **改动文件**：`scripts/buildings/ra3_map_structure_3d.gd`、`scripts/world/ra3_world_3d_stage.gd`
- **机制**：缓存 `map_meta.json` 磁盘存在性并前置 `building_id` 判断；预计算 `get_height_at` 常量；新增单帧 `"ally"` 可见性缓存 `actor_ally_visible` 与视锥缓存 `actor_in_view`（`VIEW_MARGIN_PX = 420.0`）；离屏 3D 代理懒创建与按需同步（完整保留迷雾记忆）；仅在可见性/变换真正变化时写 3D 节点属性。
- **实测（1.5× 初期窗口）**：Release 8.61 → 12.32 FPS（+43.1%），P95 139.19 → 96.34 ms（-30.8%），P99 774.33 → 235.34 ms（-69.6%），steps 257 → 319；Native 剖析 `gameplay_self` 72.37 → 58.31 ms/f，`Ra3World3DStage._process` 24.77 → 11.85 ms/f（-52.2%），`struct_id_for_building` 0.87 → 0.01 ms/f（-98.9%）。

### 2. 候选 C2（已验收锁定）
- **改动文件**：`scripts/units/ra3_tank_fx.gd`、`ra3_reaper_particles.gd`、`ra3_gunship_impact.gd`、`ra3_crash_fx.gd`
- **机制**：补齐 RA3 3D 地图下离屏粒子/爆炸视锥剔除（`stage_3d.point_in_view(point, false, 0.0, 260.0)`，与 2D 地图视口剔除对称且保留音效）；缓存 `ra3_gunship_impact.gd` 的路径切分与粒子贴图。
- **实测（1.5× 初期窗口）**：Release 12.32 → 14.20 FPS（+15.3%），P95 96.34 → 77.56 ms（-19.5%），load 13.7 s → 8.8 s，steps 319 → 347；Native 剖析 `gameplay_self` 58.31 → 49.36 ms/f，`ra3_tank_fx` 自耗时 3.44 → 0.57 ms/f（-83.4%）。

### 3. 候选 C3（已验收锁定，切入 1.0× 口径）
- **改动文件**：`scripts/world/ra3_world_3d_stage.gd`、`ra3_stage_2d_fx.gd`、`ra3_stage_ra3_fx.gd`、`ra3_stage_feedback.gd`
- **机制**：`_refresh_view_rect` 计算 4 角射线在 `y=-25..35` 平面的保守 2D AABB `_frame_view_aabb_2d` 为 `actor_in_view`/`point_in_view` 提供 O(1) 拒绝；缓存静态建筑 3D 坐标 `_static_pos_3d`；覆盖层绘制全面复用 `actor_in_view`/`actor_ally_visible` 并前置空状态短路。
- **实测（1.0×）**：Release **26.21 FPS**（mean 38.16 ms、P50 36.12 ms、P95 56.84 ms、P99 90.44 ms、steps 428、`otherCPU` 37.7%）；Native 剖析 `gameplay_self` 43.22 ms/f，`Battle.actor_visible_to` 1874 → 686 次/帧（-63.4%）。

### 4. 候选 C4（已验收锁定）
- **改动文件**：`scripts/units/ra3_protocol_native_fx.gd`、`scripts/world/battle.gd`、`scripts/units/cnc4_gdi_abilities.gd`、`scripts/rules/cnc4_player_powers.gd`、`scripts/rules/cnc4_supplies.gd`
- **机制**：`Ra3ProtocolNativeFx.sync_stage_3d` 拆分循环并前置 `r3p_bounty` 短路；3D 地图跳过 `Battle._update_depth_order`；`Cnc4GdiAbilities.tick` 为非 GDI 单位建立仅维护 4 个外源 debuff/buff 键的快路；`Cnc4PlayerPowers.has_ion_cannon` 单帧缓存；`Cnc4Supplies.tick` 去闭包、按脏同步显示。
- **实测（1.0×）**：Release **32.29 FPS**（mean 30.97 ms、P50 29.06 ms、P95 45.40 ms、steps 432、load 7.45 s、`otherCPU` 12.4%）；Native 剖析 `gameplay_self` 43.22 → **29.15 ms/f**（-32.6%），`Cnc4GdiAbilities` 降至 0.40 ms/f（-80%），`Ra3ProtocolNativeFx.sync_stage_3d` 与 `Battle._update_depth_order` 退出热点。

### 5. 候选 C5 地形与道具空间分块（**判退回滚**）
- **实验**：尝试将地形 8×6 分块 + 道具 MultiMesh 6×6 分块以压低空图 2000 万面。
- **结果与判退原因**：RTX 5060 Ti 实际 GPU 渲染耗时仅 0.25 ms，瓶颈不在三角形数而在 CPU 提交 OpenGL Draw Calls；分块反而使 Draw Calls 从 1413 略增至 1417，`draw_begin -> draw_end` P50 从 4.21 → 4.53 ms，Release P95 45.40 → 46.06 ms 无净收益。**立即回滚地形与道具分块**，仅保留 100% 零成本的 `_outline_vp` 空闲自动暂停（无选中/悬停轮廓时切 `UPDATE_DISABLED` 并隐藏合成层）。

### 6. 候选 C6（已验收锁定）
- **改动文件**：`scripts/world/ra3_world_3d_stage.gd`、`ra3_stage_2d_fx.gd`、`ra3_stage_ra3_fx.gd`、`scripts/units/ra3_ground_shadow.gd`、`scripts/render/native_unit_model.gd`
- **机制**：`_sync_entities` 单遍产出本帧可见实体数组 `_frame_vis_buildings` / `_frame_vis_units` 供 `_draw_screen_overlay`、`Ra3Stage2dFx`、`Ra3StageRa3Fx` 复用；单位循环先判 O(1) `actor_in_view` 再判迷雾；`draw_protocols` 去除 `world.units + world.buildings` 数组拼接与 19 万次冗余可见性查询；`Ra3GroundShadow` 在 3D 地图自动停用 `_process`/阴影光源/384×384 捕获视口；`NativeUnitModel` 3D 地图轻量快路径（动态校验 `stage_3d.ready_ok` 与 `render_target_update_mode`，兼容 `map_render_split_regression`）。
- **实测（1.0×）**：Release **32.29 → 36.18 FPS**（mean 30.97 → 27.64 ms、P50 29.06 → 24.59 ms、P95 45.40 → 43.06 ms、超 33.33 ms 慢帧 33.3% → 22.4%，`otherCPU` 14.4%）；Native 剖析证实 `Battle.actor_visible_to_slot` 463,086 → 192,641 次（-58.4%），`actor_in_view` 603,922 → 291,795 次（-51.7%），`Ra3StageFeedback.draw` 2.24 → 0.81 ms/f（-63.8%），`Ra3GroundShadow._process` 64,542 → 0 次（-100%）。

### 7. 候选 C7（已验收锁定）
- **改动文件**：`scripts/world/native_maps.gd`、`scripts/world/path_service.gd`、`scripts/rules/cnc4_player_powers.gd`、`scripts/units/unit.gd`、`scripts/buildings/building.gd`
- **机制**：`NativeMaps.data` 预计算 `has_slope_edges`、`PathService._bounded_grid_path` 与 `line_walkable` 预取地形掩码并内联同格/桥面/平地快判断；`Cnc4PlayerPowers.has_support_crawler` 单帧缓存；`Unit._physics_process` 缓存 `_is_r3s_unit`/`_has_r3s_speeds`、前置 `special.is_empty()` 短路 6 次字典查询并内联 `_sync_special_flags` 快筛；`Building._tick_unit_queue` 合并重复的 `production_work_rate` 调用。
- **实测（调用量/步对照 C6）**：`PathService._slope_step_allowed` -96.1%（269,002 → 9,198），`NativeMaps.slope_edge_passable` -82.8%（283,098 → 42,739），`AlliedAbilities.alive` -72.1%（880,476 → 215,889），`Unit._sync_special_flags` -96.0%（68,314 → 2,376），`Building.production_work_rate` -56.6%（8,261 → 3,157）。

### 8. 候选 C8（已验收锁定）
- **改动文件**：`scripts/world/ra3_world_3d_stage.gd`、`scripts/world/ra3_legacy_fleet.gd`
- **机制**：修复 `_place_world_model` 静态建筑坐标缓存未回写并缓存底盘姿态避免每帧重算 `Basis.from_euler`；`_sync_ra2_building_ra3_map` 与 `_sync_ra2_unit_ra3_map`（含炮塔）按渲染状态签名脏更新，静止单位/建筑不再每帧重复写 9–19 个 `ShaderMaterial` uniform；`_sync_ore_piles` 视锥快拒与按脏更新；`Ra3LegacyFleet.sync` 缓存 `not_ordinary` 并仅在变化时写可见性与炮塔偏航。
- **实测（Native 对照 C6）**：`gameplay_self` 29.05 → **27.95 ms/f**（在 `otherCPU` 25.2% vs 20.7% 逆风下仍降 1.10 ms/f），`_sync_ra2_building_ra3_map` -21.2%、`_sync_ra2_unit_ra3_map` -14.8%、`_sync_ore_piles` -61.7%、`Ra3LegacyFleet.sync` -15.3%、`_update_unit_proxy` -13.9%。

### 9. 候选 C9（已验收锁定）
- **改动文件**：`scripts/core/iso.gd`、`scripts/units/ra3_lighting.gd`、`scripts/rules/cnc4_command_points.gd`、`scripts/rules/cnc4_player_powers.gd`、`scripts/rules/cnc4_supplies.gd`、`scripts/world/legacy_attack_3d.gd`、`scripts/buildings/building.gd`
- **机制**：`Iso.MIRROR`/`USE_YAW` 改为事件通知灯光节点并彻底移除 `ra3_lighting._process`（消除 108,308 次 `_process` 与 479 个灯光每帧脏变换）；`Cnc4CommandPoints.usage` 接入 `order_rev` 版本戳并一次遍历缓存全阵营；`has_ion_cannon`/`has_support_crawler` 一次遍历缓存全阵营；`Cnc4Supplies` 追踪携带者列表并增加掉落 AABB 快拒；`LegacyAttack3D._flash`/`_style` 增加视锥剔除；`Building._process` 对中立 `RA3_CIV_*` 民房跳过 `restore_ra3_units`。
- **实测（Native 对照 C8）**：`ra3_lighting._process` 108,308 → **0 次（-100%）**，`Cnc4PlayerPowers.has_ion_cannon` -47.1%，`has_support_crawler` -17.1%，`Cnc4Supplies.tick` -30.5%，`Cnc4Progression.tick` -26.1%，`LegacyAttack3D._flash` -51.2%。

## 三、最终 1.0× 同窗背靠背对称 A-B-B-A 正式对照

统一条件：Release 模板（`--release-template --frame-only`）、私有未激活桌面 1600×900 全画质、`slot1_frozen.itsave`、`--preserve-player`、尤复速度 4（`1.0×`，15 Hz 物理步，每帧最多 1 步）、自动存档关闭、Auto W 关闭、每场 30 秒。

| 场次 | FPS | mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | max (ms) | >16.67ms 慢帧 | >33.33ms 慢帧 | 物理步 / 模拟推进 | Draw Calls | otherCPU |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **A1（冻结基线）** | 15.13 | 66.10 | 61.91 | 87.37 | 119.22 | 1396.79 | 454/454 (100.0%) | 448/454 (98.7%) | 412 / 54.93 s | 1517 | 32.8% |
| **A2（冻结基线）** | 15.08 | 66.32 | 61.81 | 83.08 | 113.31 | 1445.53 | 453/453 (100.0%) | 453/453 (100.0%) | 417 / 55.68 s | 1505 | 35.8% |
| **B1（本轮合入）** | **36.21** | **27.61** | **24.58** | **43.40** | **59.17** | **946.84** | **935/1087 (86.0%)** | **239/1087 (22.0%)** | **431 / 57.54 s** | 1495 | 31.1% |
| **B2（本轮合入）** | **34.79** | **28.75** | **25.52** | **44.86** | **66.27** | **992.54** | **914/1044 (87.5%)** | **281/1044 (26.9%)** | **431 / 57.58 s** | **1351** | 36.8% |
| **均值对比（A → B）** | **15.11 → 35.50（2.35×, +135.0%）** | **66.21 → 28.18（-57.4%）** | **61.86 → 25.05（-59.5%）** | **85.23 → 44.13（-48.2%）** | **116.27 → 62.72（-46.1%）** | **1421 → 970（-31.8%）** | **100.0% → 86.8%** | **99.3% → 24.4%** | **414.5 → 431（+4.0%）** | **1511 → 1423** | **34.3% vs 34.0%** |

## 四、生产仓三方合入与无头回归验证

全部 25 个优化脚本（另加 2 个隔离禁存档开关脚本）已通过三方合并无冲突合入 `iron_tide/scripts/`，完整保留同期并行会话的护盾、苏军围墙、原版七模型、工程师自动采矿等全部改动。

- `res://scenes/battle.tscn --quit-after 1`：**EC=0, 0 错**
- `tests/map_render_split_regression.tscn`：**223/223 全通过（EC=0, 0 错）**
- `tests/cnc4_engineer_auto_harvest_regression.tscn`：**45/45 全通过（EC=0, 0 错）**
- `tests/ra3_protocol_2d_3d_regression.tscn`：**133/133 全通过（EC=0, 0 错）**
- `tests/ra3_skirmish_ports.tscn`：**EC=0, 0 错**
- `tests/world_health_batch_regression.tscn`：**EC=0, 0 错**
- `tests/fog_rules_regression.tscn`：**EC=0, 0 错**
- `tests/cnc4_gdi_skirmish_regression.tscn`：**EC=0, 0 错**
- `tests/gunship_impact_perf_regression.tscn`：**EC=0, 0 错**
- `tests/ra3_track_perf.tscn`：**EC=0, 0 错**
- `tests/building_animation_regression.tscn`：702/704（与冻结基线完全相同的 2 项 `GAYARD` 既有项，0 新增回归）
- `tests/unit_update_perf_regression.tscn`：与冻结基线一致（既有 `live temporal` / `single-pass grid ai3` 基线项，0 新增回归）

## 五、剩余热点与未验证范围

1. **距 1.0× 60 FPS（P95 ≤ 16.67 ms）仍存差距**：当前 1.0× 均值 35.50 FPS / P50 25.05 ms / P95 44.13 ms（高背景负载 `otherCPU` ~34% 下；低负载窗口单次可达 36.18 FPS）。剩余主要瓶颈已精确定位，供下轮续作优先攻坚：
   - `Unit._physics_process`（12.14 ms/f，单步 ~17 ms）：`_process_combat`（4.07 ms/f）、`_move_toward` / `LocalTraffic.apply`（~2.5 ms/f）、`_slide_across_bridge_layers`（0.53 ms/f）、`PathService.find_path`/`line_walkable`。
   - `Ra3World3DStage._sync_entities`（7.67 ms/f）：`_update_unit_proxy`（2.73 ms/f）、`Ra3LegacyFleet.sync`（1.65 ms/f）、中局首次模型/贴图同步加载尖峰（`mesh_from_vertices`、`_load_tex`、`_tex`、`load_mip_texture`、`_mesh_support_points`）。
   - `Building._process`（3.62 ms/f）：`_tick_unit_queues`（1.65 ms/f）与 `unit_prereqs_ok`。
   - `FogOfWar.rebuild`（2.83 ms/f，单次重建 ~10 ms 推高 P95）：`SightBatch.rasterize`、`_hold_vacated_scouts_delta`、`_expire_held_sight`、`VacatedScratch.raster_vacated`。
   - 渲染 CPU 提交（`draw_begin -> draw_end` ~4.2 ms，1350–1500 Draw Calls，含 `Ra3WaterReflectionVP`/`Ra3WaterRefractionVP` 在非水域镜头及 267 个未用 2D `SubViewport` 创建开销）。
2. **未验证范围**：
   - 有头实机交互试玩目检（选中轮廓显隐、离屏再入屏特效/模型衔接、长期多局平衡）待用户实机体验确认。
   - 存档 1 既有的 2 条运行时脚本错误（`skirmish_operations.gd:326/652` 访问 `Campaign`、`ra3_running_gear.gd:55` `in_water_world`）属基线既有问题，未在本轮修改范围内处理。
