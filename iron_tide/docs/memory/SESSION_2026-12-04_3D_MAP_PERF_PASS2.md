# SESSION_2026-12-04_3D_MAP_PERF_PASS2 — RA3 三维大混战第二轮 1.0× 热点优化记录

- **交付版本**：`v1.00.34.00`（在 `v1.00.32.00` 冻结基线上研发与对照，合入 `v1.00.33.01` 生产仓并递增 `B` 位）
- **压测样本**：`C:\Users\admin\IronTide\.validation\map3d-opt2-20261204\ra3_subzero_v32_frozen.itsave`（5.64 MB，`ra3_sub_zero_hour`，199 单位 / 254 建筑，6 家冷酷 AI：2×C&C4 GDI、2×RA3 苏联、RA2 美国、RA2 苏俄，1600×900 全画质，隔离私有桌面，仅测 1.0× 尤复速度 4，`IRON_DISABLE_AUTOSAVE=1`、`IRON_DISABLE_AUTO_W=1`）
- **严格约束**：不降画质、不降 15 Hz 物理步频率、不缩减单位与 AI 规模；逐批独立验证，判退即撤。

## 1. 逐批改动与机制依据（F1–F5，共 16 个脚本）

1. **F1 · 3D 建区投影与地形高度缓存**：
   - `scripts/world/build_range_preview.gd`：维护 `edges_rev` / `expansion_edges_rev`；F5 补充空建区防冗余递增与 `update()` 同物理步/未变动早退。
   - `scripts/world/ra3_world_3d_stage.gd`：`_refresh_view_rect()` 维护 `_cam_view_rev`。
   - `scripts/world/ra3_build_preview.gd`：按 `_cam_view_rev`、`edges_rev`、`vp_rect` 缓存投影折线 `PackedVector2Array`。
   - `scripts/units/ra3_running_gear.gd`：修复 `u._battle_world()` 返回 `null` 时的空指针报错。
2. **F2 · 3D 建筑静态迷雾缓存修复与特效/覆盖层合流**：
   - `scripts/world/ra3_world_3d_stage.gd`：修复冷酷 AI 建筑因 `special` 含 `"brutal_shield"` 导致 `b.special.is_empty()` 恒假、`_static_bld_vis` 0% 命中的缺陷，改为检查 `(b_sf & Building._BSF_FOG_VIS) == 0`；单位层对 `battle.fog != null and not u_vis.visible` 直接返回 `false`。
   - `scripts/buildings/cnc4_building_model.gd`：直接走 `st3d.actor_in_view` / `st3d.actor_ally_visible`（动态实时读取 `b_w.stage_3d` 以兼容 `map_render_split_regression` 动态切换）。
   - `scripts/world/ra3_stage_feedback.gd`：`draw_fx` 对 `Cnc4FxLayer` 优先匹配 `Cnc4FlipSprite`，将 4 次重复 3D 高度/屏幕投影合并为 1 次。
   - `scripts/world/legacy_attack_3d.gd`：`_effects` 跳过 `Cnc4FxLayer` 递归，并前置 `if fx is Unit or fx is Building: continue` 避免遍历 `Battle` 根节点下 450+ 实体做 11 次类反射。
3. **F3 · C&C4 治疗光束/阵营查询裁剪与 3D 护盾零分配**：
   - `scripts/units/cnc4_gdi_abilities.gd`：`_tick_healer_beams` 仅遍历友方阵营，前置满血与坐标/距离平方快筛；`tick_clip` 开头无 `"cnc4_clip"` 早退。
   - `scripts/rules/cnc4_player_powers.gd` / `scripts/rules/cnc4_command_points.gd` / `scripts/rules/cnc4_supplies.gd`：`has_support_crawler`、`usage`、`tick` 仅遍历对应 GDI 阵营。
   - `scripts/world/ra3_world_3d_stage.gd`：`_sync_building_shield` 直接读取 `brutal_shield` 跳过字典分配，并对已显示的静态护盾壳直接早退。
4. **F4 · 3D 骨骼采样快路、技能 FX 早退、RA3/C&C4 建筑快路与 AI 报错修复**：
   - `scripts/render/native_unit_model.gd`：预存 `_rest_quats`（含 `_ensure_rest_quats()` 懒同步守卫，兼容手动填充 `rests` 的单元测试）、单帧/整数帧跳过 `slerp`、纯 C&C4 静止未变姿态跳过骨骼重建与 `force_update_all_bone_transforms()`、缓存 `_cnc4_mats`/`_cnc4_dmg_mats` 消除重复 `house_color`/履带/损伤查询与设置、`sync_pose` 透传 `_active_st3d` 跳过 2D `draw_rect` 与 `camera_yaw_for_actor`（保持 `_advance_native_pose(stage_damage: bool)` 原 1 参签名兼容 `NativeProbe`）。
   - **判退回滚项记录**：F4 初版曾在 `_sample_channels` 加入 `_bake_channels` 懒预烘焙整段动画所有帧，实测导致中局首次切动画时单帧卡顿暴涨（`P95 54.73 → 69.22 ms`、`P99 87.08 → 162.57 ms`、`FPS 28.09 → 25.41`），当即判退撤回；改为无尖峰的 `_rest_quats` + 单帧/整数帧快路后 `P95/P99` 立刻回落至 `57.95 / 85.28 ms` 且 Debug 原生剖析总耗时净降 `-2.40 ms/f`。
   - `scripts/units/cnc4_unit_model.gd`：预缓存单位 ID 分类标记，`_update_cnc4_ability_3d_fx` 在无激活技能与非防御爬行者时直接早退，省去每帧 7 次 `Cnc4GdiAbilities.is_active`。
   - `scripts/buildings/building.gd`：预缓存 `_cnc4_has_clip`/`_cnc4_has_shield`/`_cnc4_is_crystal_shield`/`_cnc4_is_mining_station`，为 C&C4 建筑补位掩码门控并放开已建成普通 RA3 苏军建筑走 `_is_simple_passive_type`/`_is_simple_turret_type` 快路。
   - `scripts/world/ra3_world_3d_stage.gd`：`_sync_native_geometry` 缓存 `is_light`；`_draw_screen_overlay` 复用 `b._cnc4_has_clip`/`b._cnc4_has_shield` 与 `urec.has_cnc4_bar`。
   - `scripts/world/skirmish_operations.gd`：为 `ai.Campaign` 访问补 `"Campaign" in ai` 守卫，消除 `ra3_skirmish_ai.gd` 的既有脚本报错。
5. **F5 · 进局预热与 3D 建筑 HUD 锚点缓存**：
   - `scripts/render/native_fx.gd` & `scripts/world/ra3_world_3d_stage.gd`：新增 `NativeFx.prewarm_all()`（全进程仅执行一次，headless 跳过）在 3D 进局期预热 `assets/cnc4/gdi/fx/` 全部 103 张共享 FX PNG，并预热本图已有 3D 结构 pack。
   - `scripts/world/ra3_world_3d_stage.gd`：`_building_hud_anchor` 按 `_cam_view_rev` + `body_frame` + `tu_tidx` 缓存静止已建成建筑的屏幕顶部锚点。

## 2. 函数级调用量与局部耗时对照（1.0× Debug 原生剖析，`base3d-native-1.0x` → `candF5b-native-1.0x`）

- 总脚本自耗时 `gameplay_self`：**40.22 → 35.18 ms/f（-5.04 ms/f，-12.5%）**，`SCRIPT_ERRORS = 0`。

| 函数 | 调用次数（基线 → 优化后） | 含子耗时/帧或累计耗时变化 |
|---|---:|---:|
| `Ra3BuildPreview._surf` | 279,048 → 616 (**-99.8%**) | 1.20 → 0.00 ms/f |
| `Ra3BuildPreview.draw_ground_overlay` | 453 → 517 | 1.47 → 0.10 ms/f (**-93.2%**) |
| `Ra3World3DStage.world_3d_to_screen` | 389,774 → 62,919 (**-83.9%**) | 0.41 → 0.07 ms/f |
| `Ra3World3DStage.get_height_at` | 439,822 → 121,170 (**-72.4%**) | 0.37 → 0.13 ms/f |
| `Ra3World3DStage._draw_screen_overlay` | 453 → 517 | 4.48 → 2.35 ms/f (**-47.5%**) |
| `Ra3World3DStage._building_hud_anchor` | 11,748 → 11,374 (F4b→F5b) | inc 136.3 → 30.3 ms (**-77.8%**) |
| `Ra3World3DStage._sync_entities` | 453 → 517 | 5.73 → 4.95 ms/f |
| `Ra3World3DStage._sync_building_shield` | 11,778 → 13,442 | 0.47 → 0.11 ms/f (**-76.6%**) |
| `Ra3StageFeedback.draw_fx` | 906 → 1,034 | 1.80 → 1.06 ms/f (**-41.1%**) |
| `LegacyAttack3D._effects` | 1,359 → 1,034 | 0.46 → 0.33 ms/f |
| `Battle.actor_visible_to_slot` | 186,586 → 116,142 (**-37.8%**) | 0.73 → 0.46 ms/f |
| `Cnc4BuildingModel._tick_building_ra3_map` | 28,536 → 32,567 | 0.59 → 0.39 ms/f |
| `NativeUnitModel._tick_native_ra3_map` | 42,327 → 48,249 | 2.49 → 2.26 ms/f（`_sample_channels` self 293 → 199 ms） |
| `Cnc4GdiAbilities.can_repair` | 191,137 → 3,138 (**-98.4%**) | 0.78 → 0.01 ms/f |
| `Cnc4GdiAbilities._tick_healer_beams` | 1,668 → 1,712 | 1.03 → 0.18 ms/f (**-82.5%**) |
| `Cnc4GdiAbilities.tick_clip` | 43,086 → 15,969 (**-62.9%**) | 0.31 → 0.20 ms/f |
| `Cnc4PlayerPowers.has_support_crawler` | 1,359 → 1,551 | self 120.1 → 21.8 ms (**-81.8%**) |
| `Cnc4CommandPoints.usage` | 2,155 → 2,219 | self 130.8 → 23.6 ms (**-82.0%**) |
| `cnc4_supplies.tick` | 453 → 517 | self 135.1 → 38.5 ms (**-71.5%**) |
| `NativeFx._tex` (F4b→F5b) | 2,564 → 2,381 | self 265.9 → 2.0 ms (**-99.2%**) |

## 3. 1.0× Release 同窗背靠背 A-B-B-A 正式对照（30s，隔离私有桌面）

| 轮次 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | >33.33ms 慢帧 | 物理步 / 模拟 | Draw Calls | otherCPU |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A1 (`v1.00.32.00`) | 26.87 | 37.21 | 35.72 | 57.19 | 91.23 | 595.23 | 450/807 (55.8%) | 438 / 58.70s | 1570 | 22.9% |
| A2 (`v1.00.32.00`) | 26.12 | 38.28 | 37.55 | 58.48 | 90.65 | 595.82 | 459/784 (58.5%) | 438 / 58.79s | 1545 | 23.1% |
| **A 均值** | **26.50** | **37.75** | **36.64** | **57.84** | **90.94** | **595.53** | **57.1%** | **438.0 / 58.75s** | **1558** | **23.0%** |
| B1 (F1–F5) | 30.34 | 32.96 | 32.27 | 51.22 | 62.67 | 577.05 | 432/911 (47.4%) | 439 / 58.83s | 1597 | 19.4% |
| B2 (F1–F5) | 30.62 | 32.66 | 30.18 | 52.89 | 73.72 | 623.00 | 384/920 (41.7%) | 440 / 59.02s | 1544 | 23.2% |
| **B 均值** | **30.48** | **32.81** | **31.23** | **52.06** | **68.20** | **600.03** | **44.6%** | **439.5 / 58.93s** | **1571** | **21.3%** |
| **净变化** | **+3.98 (+15.0%)** | **-4.94 (-13.1%)** | **-5.41 (-14.8%)** | **-5.78 (-10.0%)** | **-22.75 (-25.0%)** | +4.50 | **-12.5 pp** | **+1.5 步 / +0.18s** | +13 | -1.7 pp |

## 4. 隔离无头回归与未验证范围

- **14 项隔离无头回归全绿（0 错）**：`scenes/battle.tscn --quit-after 1`、`map_render_split_regression`（229/229）、`world_health_batch_regression`（14,561/14,561）、`ra3_protocol_2d_3d_regression`（133/133）、`cnc4_gdi_skirmish_regression`（0 错）、`cnc4_engineer_auto_harvest_regression`（45/45）、`ra3_skirmish_ports`（15,544/15,544）、`legacy_attack_3d_regression`（269/269）、`fog_rules_regression`、`fog_building_memory_regression`、`combat_building_fog_regression`、`fog_expiry_equivalence_regression`、`fog_hold_equivalence_regression`、`gunship_impact_perf_regression`。
- **尚未验证 / 后续重点**：
  - 未在主桌面弹窗做人工肉眼有头试玩观感核对（所有有头压测在隔离私有桌面执行）。
  - 6 家全阵营 199U / 254B 大混战 1.0× 当前已稳 30.5 FPS（距 1.0× 60 FPS / P95 ≤ 16.67 ms 仍有差距）；剩余头号热点为 `Unit._physics_process`（17.75 ms/f，含 `_process_combat` / `_slide_across_bridge_layers` / `PathService.line_walkable`）、`Building._process`（4.56 ms/f）、`Ra3World3DStage._sync_entities`（4.95 ms/f）、`FogOfWar.rebuild`（3.96 ms/f），以及中局新造未见兵种/死亡模型引发的 `RA2Art._load`（379 ms）/ `AssetIO.load_json`（293 ms）/ `NativeAssets.load_mip_texture`（229 ms）同步加载尖峰（造成 ~600 ms `max` 单帧）。
