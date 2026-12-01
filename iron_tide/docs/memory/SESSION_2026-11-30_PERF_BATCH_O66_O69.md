# 开启 Auto W 主干优化第十二批（O66–O69，4 项合入 / 1 项判退）

## 1. 测试口径与冻结基线
- **口径**：全程开启 Auto W（`--include-auto-w`，实测核验 `auto_w_disabled=false`），与关闭 Auto W 组严格分列；隔离测试关闭普通对局自动存档与远征定时检查点；尤复速度 3 档默认节奏；场景为湖岛 6 房满编档（343 存活单位 / 300 存活建筑 / 5 AI，迷雾格 `225×225 = 50,625` 格）。
- **本批对照基线**：第十一批（O64–O65）合入后的冻结隔离目录 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`。
- **官方回归护航**：6 套官方迷雾回归（`fog_tiles` 82 + `fog_lease_index` 3,612 + `fog_expiry_equivalence` 714 + `fog_hold_equivalence` 300 + `fog_building_memory` 54 + `fog_rules` 582）共计 **5,344 / 5,344 项断言全绿（0 失败）**。

---

## 2. 本批逐项改动、同进程 ABBA 与生产合入明细

### 2.1 通过并合入生产（4 项）

| 编号 | 改动位置 | 优化机制 | 同进程实战 ABBA（0 差异） | 生产合入说明 |
| :--- | :--- | :--- | :--- | :--- |
| **O66** | `scripts/world/fog_of_war.gd` (`SightBatch.rasterize` / `raster_disc`、`_begin_live_masks`) | 移动侦察单位首次光栅化直接走 `raster_disc` 免建临时 LA8 tile 与 `blit_rect_mask`，连续 2 帧静止才懒建 tile；预提 `inv_cell`/`max_idx`；池化 `_live_mask_pool` 避免每帧 202 KB LA8 堆分配 | 93 静止 + 40 移动单位：`8,016 → 5,765 µs`（**−28.1%**），`diffs=0` | ✅ 合入（生产已含懒建 tile 与 `_live_mask_pool`，本批补齐 `inv_cell`/`max_idx` 预提） |
| **O67** | `scripts/world/fog_of_war.gd` (`_expire_held_sight`)、`scripts/world/held_sight_leases.gd` (`last_expired`) | `identical` 同盟组（`ally == ai2 == ai4`，4,804 格）保留领队 `side` 的 `HeldSightLeases` 索引并仅同步实际过期的 `last_expired` 给同盟成员，消除 4,804 格 GDScript 全表遍历 | 6 阵营 16 步含到期：`10,821 → 7,628 µs`（**−29.5%**），`diffs=0` | ✅ 隔离已同步；生产版此前已合入等价的 `expired_out` 领队索引机制，故生产保留既有签名不重复改动 |
| **O68** | `scripts/world/fog_of_war.gd` (`_hold_vacated_scouts`、`SightBatch.raster_vacated`) | `is_same(old, cur)` 指针短路 523/617 静止侦察项；`_vacated_masks` / `_vacated_mask_pool` 池化复用并按 `_vacated_dirty_rows` 只清零上次写入行；`raster_vacated` 预提 `inv_cell`/`max_idx`；外提 `if leases != null:` 免无租约阵营循环判空与数组分配 | 617 scouts（94 移动）：`20,732 → 18,885 µs`（**−8.9%**），`diffs=0` | ✅ 合入 `_vacated_dirty_rows` 局部清零、`raster_vacated` 预提与 `leases != null` 外提 |
| **O69** | `scripts/buildings/building.gd` (`fog_pose`)、`scripts/world/fog_building_memory.gd` (`observe` / `forget` / `restore`) | 将 `NAMISL`、`YAPOWR`、尤里超武盖及全部炮塔建筑（`NALASR`/`NAFLAK`/`GTGCAN` 等，纳入 `facing`/`recoil_pose`/`spin_pose` 与 `_uses_full_superweapon_pose()`）统一纳入 `Building.fog_pose()` 零分配标量 + `PackedInt32Array` 帧缓存；`observe()` 增加 `_observe_meta` 缓存材质参数（`paint_mode`/`unit_skin`/`hollywood_paint`）、`radar` 与 `footprint`（生产版同步保留并比对 `engineer_cursor`），姿态与元数据均未变时零分配早退 | 19 栋盟军可见敌方建筑：`13,763 → 6,280 µs`（**−54.4%**），`obs_diffs=0`；全图 300 栋建筑 `fog_pose` 校验 `diffs=0` | ✅ 完整合入（生产版 `fog_building_memory.gd` 同步兼容并校验新增的 `engineer_cursor` 与 `footprint` 字段） |

### 2.2 严格判退并放弃（1 项）

| 编号 | 候选内容 | 同进程 ABBA 结果 | 原因分析与处置 |
| :--- | :--- | :--- | :--- |
| **O70** | `unit.gd::_traffic_collision_exceptions` 零分配 `EMPTY_ARR` + `side == "ally"` 前置短路 `FoundationTransit.enabled` | 87 移动单位：`5,530 → 5,557 µs`（**+0.5%**），`diffs=0` | 耗时 95% 集中在 C++ `test_move()` 2D 物理扫掠，GDScript 空数组分配不构成有效瓶颈；❌ 严格判退，未写入隔离与生产 |

---

## 3. O65 → O69 同源 30 秒三场重采样对账（Auto W ON）

三场均确认 `errs = 0`（无 `SCRIPT ERROR` / `Parse Error`），`auto_w_disabled = false`。

### 3.1 原生函数采样（1.5×，30s，宿主机 `otherCPU` 略逆风 `28.7% → 29.8%`）

| 总体指标 | O65 基线 | O69 合并后 | 变化 |
| :--- | ---: | ---: | ---: |
| 玩法 GDScript 自耗 (`gp_self`) | `71.68 ms/f` | `65.13 ms/f` | **−9.1% (−6.55 ms/f)** |
| 物理步均耗 (`logic_mean`) | `53.51 ms/step` | `47.70 ms/step` | **−10.9% (−5.81 ms/step)** |
| 帧均耗 (`frame_mean`) | `115.32 ms` | `105.82 ms` | **−8.2% (−9.50 ms)** |
| 30s 实际物理步 / 模拟推进 | `261` 步 / `52.11 s` | `284` 步 / `56.90 s` | **+8.8%** |
| 宿主机外部负载 (`otherCPU`) | `28.7%` | `29.8%` | `+1.1 pp` |

**目标函数逐项对账（每帧均值，调用转移项如实并列说明）：**

| 函数 | 调用次数/帧 (O65 → O69) | 自耗 ms/f (O65 → O69) | 含子 ms/f (O65 → O69) | 含子变化与归因说明 |
| :--- | ---: | ---: | ---: | :--- |
| `FogOfWar._process` | `1.0 → 1.0` | `0.047 → 0.043` | `10.335 → 9.571` | **−7.4% (−0.764 ms/f)** |
| `FogOfWar.rebuild` | `0.5 → 0.5` | `1.113 → 1.000` (−10.1%) | `9.655 → 8.953` | **−7.3% (−0.702 ms/f)** |
| `FogOfWar._publish_combat_sight` | `0.6 → 0.6` | `0.624 → 0.545` (−12.7%) | `2.089 → 1.784` | **−14.6% (−0.305 ms/f)** |
| `fog_building_memory.observe` | `12.5 → 12.5` | `0.072 → 0.036` (**−50.6%**) | `0.747 → 0.549` | **−26.5%** |
| `Building.fog_pose` | `12.5 → 12.5` | `0.057 → 0.050` | `0.655 → 0.500` | **−23.6%** |
| `Building._build_fog_pose` | `7.1 → 3.2` (**−54.7%**) | `0.002 → 0.001` | `0.424 → 0.240` | **−43.3%**（炮塔/`NAMISL` 命中缓存） |
| `FogOfWar._begin_live_masks` | `0.5 → 0.5` | `0.017 → 0.012` (−28.1%) | `0.026 → 0.021` | **−17.9%**（池化复用免每帧分配） |
| `FogOfWar._apply_live_masks` | `0.5 → 0.5` | `0.614 → 0.463` (−24.7%) | `0.625 → 0.472` | **−24.5%** |
| `SightBatch.rasterize` / `raster_disc` | `1.0→1.0` / `21.5→61.3` | `1.164→0.581` / `0.055→0.594` | `1.208 → 1.188` | **−1.6%**（移动单位由内联 tile+blit 转为 `raster_disc`，主收益为消除每帧 ~94 张 LA8 `Image` 堆分配/GC） |
| `FogOfWar._expire_held_sight` / `HeldSightLeases.expire` | `0.5→0.5` / `1.6→2.0` | `0.569→0.351` / `0.489→0.619` | `1.296 → 1.277` | **−1.4%**（`identical` 组由暴力循环转由领队 `leases.expire` 承担；30s 实战每 0.1s 均有新到期且保留 `source != shadow` 校验） |
| `FogOfWar._hold_vacated_scouts` / `raster_vacated` | `0.5→0.5` / `38.0→41.2` (+8.3%) | `0.490→0.475` / `0.560→0.640` | `1.537 → 1.676` | 本次 30s 窗口模拟多推进 `+4.79s` 且移动单位 `raster_vacated` 调用多 `+8.3%`，单次成本基本持平 |

### 3.2 Release 无头帧时摸底（Auto W ON，30s）

| 档位 | 版本 | 报错 | FPS | P50 (ms) | P95 (ms) | P99 (ms) | >16.67ms 慢帧 | >33.33ms 慢帧 | 物理步 / 模拟 | 宿主 `otherCPU` |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **1.5×** | O63 | 0 | `14.65` | `67.76` | `97.42` | `118.67` | `435/440 (98.9%)` | `420/440 (95.5%)` | `420` / `83.94 s` | `25.3%` |
| **1.5×** | O65 | 0 | `14.90` | `66.78` | `93.39` | `113.87` | `442/448 (98.7%)` | `429/448 (95.8%)` | `429` / `85.88 s` | `29.2%` |
| **1.5×** | **O69** | 0 | `14.72` | `67.01` | **`93.15`** | `116.86` | `437/442 (98.9%)` | `425/442 (96.2%)` | `423` / `84.55 s` | `29.7%` |
| **1.0×** | O63 | 0 | `15.09` | `65.69` | `91.70` | `119.23` | `450/453 (99.3%)` | `432/453 (95.4%)` | `429` / `57.29 s` | `31.0%` |
| **1.0×** | O65 | 0 | `11.58` | `73.81` | `176.93` | `314.93` | `341/349 (97.7%)` | `324/349 (92.8%)` | `321` / `42.85 s` | `57.1%`（异常抢占） |
| **1.0×** | **O69** | 0 | **`16.09`** | **`63.47`** | **`89.02`** | `117.24` | `474/483 (98.1%)` | `440/483 (91.1%)` | **`436` / `58.22 s`** | `33.5%` |

- **1.0× 档**在 `otherCPU` 较 O63 反而高 `+2.5 pp` 的条件下录得 FPS `+6.6%`（`15.09 → 16.09`）、P95 `−2.68 ms`（`91.70 → 89.02 ms`）、实际物理步 `+7` 步；
- **1.5× 档**在相近 `otherCPU` 下 P95 微降至 `93.15 ms`，FPS 基本持平（`14.72` vs `14.90`）。双档距全画质有头验收目标（1× 60 FPS / 1.5× 30 FPS）仍有较大缺口，未做有头验收。

---

## 4. 下一批（第十三批 O71+）实测大头热点清单
按 O69 后原生 1.5× 采样（`gp_self = 65.13 ms/f`）排序，下一轮攻关主干与大块热点：
1. **`Unit._physics_process`（`44.307 ms/f`）**：
   - `Unit._refresh_target`（`4.260 ms/f`，`109.0/f`）
   - `Unit._process_harvester`（`3.7+ ms/f`，`37.0/f`）
   - `progression_expansion.tick`（`3.098 ms/f`，`343.2/f`）
   - `LocalTraffic.apply`（`2.45+ ms/f`）
   - `Unit._recompute_bonuses`（`1.413 ms/f`，`320.4/f`）
   - `AlliedAbilities.tick_actor`（`1.039 ms/f`，`444.0/f`）
2. **`Building._process`（`10.769 ms/f`）**：`Building._tick_unit_queue`（`unit_prereqs_ok` / `country_block_reason` / `unit_production_block_reason` 重复前置查表）。
3. **`Battle._draw_hp_overlay`（`4.790 ms/f`）**、`Unit._draw_ra2_sprite_uncached` + `shp_detail.draw`、`MiniMap._draw`（`1.277 ms/f`）。
