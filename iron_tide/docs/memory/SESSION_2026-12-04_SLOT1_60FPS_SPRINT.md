# 存档 1（RA3 3D 战场）1.0× 冲击 60 FPS 第二阶段热点优化与边界实测记录（2026-12-04）

## 1. 背景与目标
- **承接基线**：`v1.00.25.00`（[第一阶段记录](SESSION_2026-12-04_SLOT1_3D_PERF.md)）已将玩家手动存档 1（`ra3_sub_zero_hour`，156 单位 / 157 建筑 / 5 AI，1600×900 全画质，尤复速度 4 = `BattleClock.set_speed(1.0)`）从 **15.11 FPS** 提至 **35.50 FPS**。
- **本轮诉求**：统一采用 **1.0× 单一压测口径**（不再测 1.5×），继续沿真实热点剖析推进，验证在不降画质、不降 AI、不降单位规模、保留 15 Hz 物理步与每帧最多 1 步的前提下，1.0× 能否稳定 60 FPS（P95 ≤ 16.67 ms）。
- **测试隔离纪律**：所有 3D 压测在 `windows_isolated_desktop.py` 私有未激活桌面执行，不弹窗打扰用户；隔离进程全部关闭普通对局自动存档与远征定时检查点（`IRON_DISABLE_AUTOSAVE=1`）并关闭全部阵营 Auto W（`IRON_DISABLE_AUTO_W=1`），使用冻结副本 `slot1_frozen.itsave`，未触碰玩家真实存档。

## 2. 视口/渲染分层诊断（关键实证）
- **视口探针（`vp_probe/probe.json` & `audit2d_deep.json`，RTX 5060 Ti，1600×900）**：
  - 暂停态全开 3D 视口（主视口 + 水面反射/折射 + 3 海洋位移 + 4 级 CSM 阴影）+ 全 HUD：**1,001 DC，8.22 ms/帧**（Debug）；隐藏 HUD 后 **559 DC，7.86 ms/帧**。
  - 关闭全部 3D `SubViewport` 后仍残留 **469 DC / 1,494 Objects / 3.86 ms/帧**，其中右侧生产面板 `prod_panel` 占 233 DC、小地图面板占 **166 DC**（每单位与矿点各自 `draw_circle` 独立提交）。
  - 结论：整个 3D 渲染在 RTX 5060 Ti 上仅占 ~4–5 ms（Release），真正制约 1.0× 冲刺 60 FPS 的核心瓶颈在 **每帧 GDScript `_process`（3D 舞台同步、建筑轮询、协议全图扫描、迷雾重建）与 15 Hz `Unit._physics_process` 物理步**。

## 3. 本轮 6 组独立候选（D1–D6，共 18 个脚本）
1. **D1 · 2D 小地图合批与覆盖层精简**
   - `scripts/ui/minimap.gd`：静态缓存 16×16 抗锯齿圆点纹理 `_dot_tex`，将矿点与全部单位圆点的 `draw_circle` 改为 `draw_texture_rect` 统一合批；为 `_camera_layer` 增加相机/视图/雷达状态脏检，静止相机不再每帧重绘相机框。`MiniMap._draw` self 实测 **179.9 → 79.8 ms（-55.6%）**。
   - `scripts/world/ra3_stage_2d_fx.gd`：`yr_building_rubble` / `building_sale_visuals` 组查询先做 `tree.has_group()` 门控。
2. **D2 · 战争迷雾 `FogOfWar` 重建与记忆提速（含判退回滚）**
   - `scripts/world/fog_of_war.gd`：
     - `VacatedScratch.raster_vacated` 增加旧圆被新圆完全包含的几何早退与增量 `y0 += CELL` 消除内循环 `clampf`。
     - `_expire_held_sight` 在 `held == other_held` 全字典深度比对前增加空表快路与 O(1) 首键采样快速否决。
     - `_sync_mask` / `_sync_mask_span` / `_advance_visual` 改用持久化 `_mask_rgba: PackedByteArray` 直写 alpha 字节后整帧 `mask_image.set_data(...)`，彻底消除逐像素 `set_pixel`/`get_pixel` 与 `Color` 构造；`_upload_mask` 在不可见的 3D 地图跳过 2D `queue_redraw()`。
     - `_publish_combat_sight` 遇未同步 `_special_flags` 时先同步一次，让普通单位/建筑命中快路跳过 `actor_visible_to_slot`。
     - `_process` 在非无头实机下将常规周期 `rebuild()`（非开火立即失效）错开刚执行过 15 Hz 物理步的同一渲染帧（最多延后 1 帧 ≤ 40 ms），避免迷雾重建与物理步同帧叠加。
     - **已判退回滚**：曾尝试将 `VacatedScratch` 多队光栅化提交 `WorkerThreadPool` 并将 `SightBatch` 并发门槛由 24 降至 2，实测 GDScript 多线程锁竞争与主线程等待导致 `_hold_vacated_scouts_delta` + `VacatedScratch.raster_vacated` 反增 +722 ms，已当即撤回单线程并恢复 `SightBatch >= 24` 门槛。
   - `scripts/world/fog_building_memory.gd` & `scripts/buildings/building.gd`：`Building.fog_pose()` 对无 2D SHP 贴图建筑（`_ra2.is_empty()`）复用只读空数组常量；`Building.fog_model_3d()` 按状态标量指纹缓存字典引用；`fog_building_memory.observe()` 用 `is_same()` 命中零分配，并将 `civilian_orders.gd` 提升为 `const`。
3. **D3 · RA3 三维舞台可见性与静态建筑同步缓存**
   - `scripts/world/ra3_world_3d_stage.gd`：
     - 相机未移动且视口/FOV 未变时跳过 `_refresh_view_rect()`（**640 → 22 calls，10.3 → 0.3 ms**）并跨帧复用 `_static_in_view` 静态建筑视锥缓存；`_sync_entities` 循环顶部直接内联 2D AABB 粗筛，将 `actor_in_view` 从 **295,380 → 147,268 calls（-50.1%，234.1 → 154.4 ms）**。
     - 静态建筑 `actor_ally_visible()` 按 `fog.rebuild_count` 跨帧缓存；`actor_visible_for_3d_subviewport()` 对调检查顺序为先 `actor_in_view` 再 `actor_ally_visible` 并去除反射属性查询。
     - 缓存 `NativeOreDrills` 节点引用；为 `_unit_interp_blend` / `actor_visual_position` / `unit_visual_hull` / `unit_visual_turret` 提供全帧共享插值分数与静止直接早退；`_unit_is_elevated` 接入位掩码；`_update_unit_proxy` 缓存静止单位 `u_pos3`；`_place_world_model` 增加姿态/位置全等早退；`_sync_building_anim_layers` 与 `_sync_ra2_building_ra3_map` 炮塔材质增加状态脏检，跳过无变化时的 9 次 `set_shader_parameter`。
   - `scripts/world/ra3_legacy_fleet.gd`：缓存 `data.key`，复用 `rec.u_pos3`，并对普通非舰船/非导弹静止陆空载具跳过重复 `_place_world_model`（完整保留并发合入的 `SCHD`/`HORV` 动态换模、舰船 `naval.sync`、导弹俯仰与 `_align_departure`）。
   - `scripts/buildings/building.gd`：`_has_civ_site_tick` 排除 `RA3_CIV_*` 民房；空驻军中立民房跳过 `CivilianOrders.tick_building`（**29,140 → 1,350 calls，-95.4%**）；为空闲满血无武器无队列静态建筑提供精确快路（含 `s_sz == 0` 或仅含空 `occupants` 数组）；建筑完工递增 `Cnc4Progression.Points.order_rev`。
   - `scripts/rules/cnc4_command_points.gd`、`scripts/rules/cnc4_player_powers.gd`、`scripts/rules/cnc4_supplies.gd`：指挥点与支援爬行者缓存失效由每渲染帧改为按 `(physics_frame, ucnt, bcnt, order_rev)`（合计 **-61.5 ms**）；`cnc4_supplies` 缓存规则字典、`CRAWLER_MCVS` 哈希表与显示节点引用（保留并发合入的 `EngineerHarvest` 逻辑）。
4. **D4–D6 · 苏军协议活跃索引与单位物理步主循环剪枝**
   - `scripts/rules/ra3_soviet_protocols.gd`、`scripts/units/ra3_soviet_tech.gd`、`scripts/world/ra3_stage_ra3_fx.gd`、`scripts/units/ra3_protocol_native_fx.gd`：维护 `active_status_actors(world)` 活跃协议状态表（由写入点及 `_sync_special_flags` / `_sync_b_special_flags` 自动登记，首次按战局扫描存量），将 `_tick_actor_statuses`、`draw_protocols`、`sync_stage_3d` 三处每帧全图 313 对象遍历（原共 399 ms）在无活跃状态时降为 O(1) 返回。
   - `scripts/units/unit.gd`、`scripts/units/ra3_soviet_audio.gd`、`scripts/units/cnc4_gdi_abilities.gd`、`scripts/world/path_service.gd`：
     - 新增 `_SF_PROTOCOL_FX`、`_SF_T1_CNC4_EARLY` 与 `_has_cnc4_model` / `_is_gdi_unit` / `_is_t1_tech_unit` 缓存，在 `Unit._physics_process` 入口单次计算 `sf`，门控早期 `t1_*` / `cnc4_*` 检查、`T1.tick`（**30,487 → 16,524 calls**）、`Cnc4GdiAbilities.tick`、`ProgressionExpansion.tick`（外置 `BattleRequest._ext_enabled`）及无技能/无 Buff 单位的 `_tick_skills`；无桥地图在 `_move_toward` 直接跳过 `bridge_direction`（**30,534 → 0 calls**）。
     - `ra3_soviet_audio.movement` 对静止且无循环音轨且未移位的单位早退；`Cnc4GdiAbilities.tick` 消除每物理步 `st.keys()` 数组分配；`PathService.line_walkable` 增加终点格不可走早退并拆分无斜坡快速 DDA 循环。

## 4. 1.0× Release 同窗背靠背 A-B-B-A 正式对照（`frozen_v25` vs 本轮最终 `work_src`）
每轮 30 秒真实推进（15 Hz 物理步，每帧最多 1 步，全画质 1600×900，禁自动存档与 Auto W）：

| 组别 | 轮次 | FPS | mean_ms | P50_ms | P95_ms | P99_ms | >33.33ms 慢帧 | >16.67ms 慢帧 | steps | sim(s) | Draw Calls | otherCPU |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 原版基线 A（历史参考） | A1/A2 均值 | 15.11 | 66.21 | 61.86 | 85.23 | 116.27 | 99.3% | 100.0% | 414.5 | 55.4s | ~1500 | 34.3% |
| `v1.00.25.00` (A) | A1 | 36.32 | 27.53 | 23.93 | 42.78 | 63.37 | 22.1% (241/1090) | 84.5% (921/1090) | 431 | 57.55 | 1422 | 30.4% |
| `v1.00.25.00` (A) | A2 | 35.29 | 28.34 | 25.15 | 44.03 | 64.77 | 24.8% (263/1059) | 88.0% (932/1059) | 431 | 57.56 | 1612 | 30.3% |
| **`v1.00.25.00` 均值** | **A 均值** | **35.81** | **27.94** | **24.54** | **43.41** | **64.07** | **23.5%** | **86.2%** | **431.0** | **57.56** | **1517** | **30.4%** |
| 本轮优化 (B) | B1 | 39.48 | 25.33 | 20.59 | 42.62 | 66.24 | 20.3% (240/1185) | 67.2% (796/1185) | 432 | 57.71 | 1153 | 24.3% |
| 本轮优化 (B) | B2 | 38.83 | 25.76 | 21.98 | 41.45 | 62.56 | 19.0% (221/1165) | 71.7% (835/1165) | 432 | 57.81 | 1307 | 27.1% |
| **本轮优化均值** | **B 均值** | **39.16** | **25.55** | **21.29** | **42.04** | **64.40** | **19.6%** | **69.4%** | **432.0** | **57.76** | **1230** | **25.7%** |
| 低背景负载单测 | `candD5-rel` | **42.13** | **23.74** | **19.20** | **40.94** | **64.07** | **14.9%** | **62.9%** | 434 | 57.96 | 1316 | 20.6% |

- **是否达到 1.0× 持续 60 FPS（P95 ≤ 16.67 ms）**：**尚未达标**。
  - 经过两阶段累计优化，存档 1 1.0× 帧率已从 **15.11 FPS → 39.16 FPS（2.59× / +159.1%，低背景负载达 42.13 FPS）**，P50 从 **61.86 ms → 21.29 ms（低负载 19.20 ms）**，已有 **30.6% 的帧（低负载 37.1%）真正落在 ≤ 16.67 ms（60+ FPS）**。
  - **剩余硬边界分析（阶段分拆实测）**：在纯 GDScript 单线程执行下，无物理步帧（NO-STEP）已逼近 16–19 ms 边线，但每 3–4 帧出现 1 次的 15 Hz 物理步帧（HAS-STEP，156 单位完整战斗/寻路/局部避让/`test_move` 碰撞）单物理步仍耗 ~12–15 ms，叠加当帧 `_process` 与 3D/2D 提交后必然超过 30 ms，导致 P95 停留在 ~41–42 ms；此外局内首次出现模型/贴图同步加载仍会触发单帧 ~870–900 ms 尖峰。若需在 1.0× 同等规模与画质下真正达成持续 60 FPS（P95 ≤ 16.67 ms），后续需将 `Unit._physics_process` / `LocalTraffic` / `PathService` / `FogOfWar` 热路径迁移至原生 C++（GDExtension），并配合首帧/异步资产预热消除中局同步加载尖峰。

## 5. 生产仓合入与隔离无头回归结果
- 全部 18 个脚本已通过 `git merge-file` 严格三方合并入生产仓（15 个零冲突自动合并，3 个冲突文件手工合并完整保留并行会话的 `EngineerHarvest`、`SCHD`/`HORV`/舰船/导弹、`pm_body_id` 及 `ShieldVisual` 等全部新功能）；期间回归捕获并即时修复了 `Ra3World3DStage._ensure_frame_cache` 在离树测试节点调用 `get_tree().paused` 的空指针缺陷（补充 `not is_inside_tree()`）。
- **隔离无头回归 9 项全通过（全部 `EC=0`，0 新增错误/回归）**：
  - `scenes/battle.tscn --quit-after 1`：0 错
  - `tests/map_render_split_regression.tscn`：**229/229**，0 错
  - `tests/fog_rules_regression.tscn`：0 错
  - `tests/fog_expiry_equivalence_regression.tscn`：0 错
  - `tests/fog_hold_equivalence_regression.tscn`：0 错
  - `tests/ra3_protocol_2d_3d_regression.tscn`：**133/133**，0 错
  - `tests/cnc4_gdi_skirmish_regression.tscn`：0 错
  - `tests/cnc4_engineer_auto_harvest_regression.tscn`：**45/45**，0 错
  - `tests/ra3_skirmish_ports.tscn`：**15,544/15,544**，0 错
  - 注：`tests/legacy_fleet.tscn` 与 `tests/legacy_naval.tscn` 为需要 `IRON_OUT` 环境变量的有头 GPU 截屏脚本，无头未设 `IRON_OUT` 时按设计 `quit(2)` 且 0 错。
- **未验证范围**：本轮仅完成隔离桌面 3D 帧率压测与无头全套回归，未在主桌面打开游戏窗口进行人工实机观感目检（小地图圆点贴图清晰度与建筑动画层脏检表现待实机试玩复核）。
