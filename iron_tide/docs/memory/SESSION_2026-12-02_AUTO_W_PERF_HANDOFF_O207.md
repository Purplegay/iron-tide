# 开启 Auto W 战场大头热点优化交接手册（冻结基线：O207-clean · v0.37）

- **交接日期**：2026-12-02
- **当前冻结基线**：**`O207-clean`**（隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产仓库 `c:\Users\admin\IronTide\iron_tide` 已双向同步完成，25 套无头回归全绿，生产无头加载 `battle.tscn` `EC=0 / ERR_COUNT=0`）。
- **核心铁律（用户明确要求）**：
  1. **只扣真大头，大头打下去再扣新的大头**——拒绝耗时占比 `<1%` 的边角微调，所有候选优先对准 Native 1.5× `Top 10 Gameplay Self` 与 `Top 10 单次尖峰（ms/call）`。
  2. **绝不通过降低 AI 思考频率/强度、降低画质或缩减单位规模换帧率**，保留 15 Hz 物理目标、每渲染帧最多 1 物理步、尤复速度 4 基准节奏、`--include-auto-w`（`auto_w_disabled=False`）与隔离进程关闭自动存档。
  3. **严禁跨窗硬比 FPS**：宿主机白天（`otherCPU 22%–37%`）与凌晨安静窗（`otherCPU 7%–8%`）差幅可达 20%+，每轮验收必须**同窗背靠背重测冻结基线 vs 新候选**，并同时核算 7 个未改探针归一化单步算力，发现任何实战成本转移子项必须当场剥离。
  4. **严禁触碰并行会话目录**：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`、`scripts/units/sparkcore_*`；版本号以 `iron_tide/project.godot`（当前 `v0.37`）为准，严禁自行升版本。

---

## 一、当前冻结基线 `O207-clean` 实测快照（白天窗 `otherCPU 22.3%–24.1%`）

| 场次 | FPS | Mean | P50 | P95 | P99 | Max | 慢帧 | 物理步 / 模拟 | `otherCPU` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Native 1.5× | 12.35 | 80.95 ms | 80.00 ms | 118.14 ms | 135.22 ms | 192.5 ms | 96.0% | 356 步 / 71.10s | 23.6% |
| Release 1.5× | 26.38 | 37.91 ms | 42.43 ms | 67.86 ms | 86.95 ms | 109.5 ms | 57.3% | 449 步 / 89.79s | 24.1% |
| Release 1.0× | 36.97 | 27.05 ms | 19.82 ms | 54.59 ms | 70.31 ms | 105.2 ms | 55.0% | 450 步 / 60.07s | 22.3% |

- **Gameplay Self 总耗时（Native 1.5×）**：`20,866.4 ms / 356 步 = 58.61 ms/step`（按同窗 7 探针归一化为 `57.63 ms/step`，较同窗 `O202` `58.25 ms/step` 实降 `−1.07%`）。

---

## 二、O207-clean 最新大头热点榜（第三十八批 `O208–O212` 唯一依据）

### 2.1 Top 15 Gameplay Self 热点（共 20,866.4 ms）
1. `Unit._physics_process`：`1,538.7 ms` self（**7.4%**）/ `13,244.9 ms` incl / `122,412` calls
2. `FogOfWar.rebuild`：`585.4 ms` self（**2.8%**）/ **`2,626.4 ms` incl（12.6%）** / `178` calls / **`14.75 ms/c` Top 1 尖峰**
3. `Building._process`：`564.6 ms` self（**2.7%**）/ `2,514.8 ms` incl / `111,565` calls
4. `Battle._draw_hp_overlay`：`514.8 ms` self（**2.5%**）/ `1,168.4 ms` incl / `371` calls / `3.15 ms/c`
5. `Unit._fire_shot`：`421.4 ms` self（**2.0%**）/ `788.6 ms` incl / `1,004` calls
6. `Unit._slide_across_bridge_layers`：`413.0 ms` self（**2.0%**）/ `525.7 ms` incl / `23,492` calls
7. `Unit._refresh_target`：`410.4 ms` self（**2.0%**）/ **`1,558.4 ms` incl（7.5%）** / `39,500` calls
8. `FogOfWar.SightBatch.rasterize`：`360.0 ms` self（**1.7%**）/ `376.1 ms` incl / `356` calls
9. `Battle.actor_visible_to_slot`：`338.5 ms` self（**1.6%**）/ `401.3 ms` incl / `118,365` calls
10. `Unit._sync_special_flags`：`256.5 ms` self（**1.2%**）/ `265.3 ms` incl / `141,437` calls
11. `MiniMap._draw`：`225.5 ms` self（**1.1%**）/ `353.2 ms` incl / `114` calls / `3.10 ms/c`
12. `Battle._update_depth_order`：`220.6 ms` self（**1.1%**）/ `277.4 ms` incl / `371` calls
13. `FogOfWar._publish_combat_sight`：`211.6 ms` self（**1.0%**）/ `555.4 ms` incl / `211` calls / `2.63 ms/c`
14. `HeldSightLeases.expire`：`204.5 ms` self（**1.0%**）/ `301.6 ms` incl / `711` calls
15. `FogOfWar.VacatedScratch.raster_vacated`：`196.4 ms` self（**0.9%**）/ `203.9 ms` incl / `12,664` calls
    *(紧随其后：16. `UnitSelectionOutline.begin_known` 196.3 ms；17. `FogOfWar._apply_live_masks` 195.7 ms；18. `ShpDetail.draw` 192.1 ms / 465.4 ms incl；19. `UnitSelectionOutline.capture_active` 187.4 ms；20. `Unit._tick_skills` 177.2 ms / 504.7 ms incl)*

### 2.2 Top 10 单次尖峰（`calls ≥ 3`，排除 `_process`/`_physics_process`）
1. `FogOfWar.rebuild`：**`14.75 ms/c`**（`2,626.4 ms` / 178 calls）
2. `SkirmishEconomy.placement`：**`11.00 ms/c`**（`231.1 ms` / 21 calls）
3. `BridgeDamage.restore`：**`9.17 ms/c`**（`100.9 ms` / 11 calls）
4. `Building._die`：**`7.59 ms/c`**（`22.8 ms` / 3 calls）
5. `BuildingCrew.eject`：**`6.73 ms/c`**（`20.2 ms` / 3 calls）
6. `HouseAI._manage_base`：**`6.59 ms/c`**（`935.2 ms` / 142 calls）
7. `Battle._flush_path_refresh`：`6.52 ms/c`（`19.6 ms` / 3 calls）
8. `Battle._refresh_pathing`：`5.84 ms/c`（`81.7 ms` / 14 calls）
9. `HouseAI.run_decisions`：**`5.80 ms/c`**（`1,641.4 ms` / 283 calls）
10. `PathService.rebuild_terrain`：`5.06 ms/c`（`70.8 ms` / 14 calls）

---

## 三、历史与本批新增判退禁区（严禁原样重做）

### 3.1 Godot 4 GDScript VM 铁律（第三十七批双次实证）
- **大函数栈帧膨胀铁律**：严禁往超大高频函数（如 420 行 `Unit._physics_process`、200 行 `Building._process`）塞入多行新局部变量、15+ 项复合快退大 `if`，或把小函数体（如 `_sync_special_flags`）内联进去；已实证会导致 `+6.98% ~ +14.8%` 负收益或把 92% 收益原样转移成父函数 self 开销。正确方向是**算法级/架构级减量**（减少循环次数、改变数据结构、消除重复整表/全图工作、或者将整块热计算迁往并行/分帧/增量更新）。
- **静帧探针 ≠ 动态实战**：凡引入跨步缓存且失效需全量重建（如 `SightBatch.settled_mask`），或将 `Array` 改为值类型 `PackedInt32Array` 导致字典回写 COW 拷贝（如 `HeldSightLeases`），**必须用 30s 动态满编压测核验净收益**。

### 3.2 本批新增 6 条禁区清单
1. `VacatedScratch.raster_vacated()` 用两角平方距替代 `sqrt`（ABBA `+5%` 反慢）。
2. `SightBatch.settled_mask` 全队常驻静止合图（动态实战频繁离场致整图重绘，`+13.9%` 反慢）。
3. `HeldSightLeases` 将 `deadlines` 桶改为 `PackedInt32Array`（`deadlines[d] = bucket` 触发值类型 COW 拷贝 + `range(bsz)` 慢于 `for x in Array`，`+8.3%` 反慢）。
4. `Unit._physics_process()` 顶部内联 `_sync_special_flags()` 或内联 `ProgressionExpansion`/`_tick_skills`（`+6.98% ~ +13.2%` 栈帧膨胀与成本转移）。
5. `Building._process()` 17 项复合静态快退大 `if` + `_animation_draw_needed()` 手算画布变换（`+14.8%` 反慢）。
6. `Unit._fire_shot()` 强类型属性分支 + `UnitStatus._fast_empty_world_status()` 额外分支（实战 `+5.5% / +9.0%` 反慢）。

---

## 四、第三十八批（`O208–O212`）纯大头攻坚建议（直接打前 6 大头）

> 下面 5 项覆盖总计 **`~7,500 ms`（占全部 Gameplay Self 的 36%！）**，且全部走**架构/算法级减量**（绝不做 GDScript 语法抠字眼）：

1. **O208 · `FogOfWar` 迷雾全家桶架构级降本（现总计 `2,626.4 ms` Incl / `14.75 ms/c` Top 1 尖峰！）**
   - 诊断重点：`rebuild` self `585.4 ms` + `_publish_combat_sight` `555.4 ms` + `SightBatch.rasterize` `376.1 ms` + `HeldSightLeases.expire` `301.6 ms` + `VacatedScratch` `203.9 ms` + `_apply_live_masks` `199.9 ms`。
   - 真正的大手术方向（必须避开 `settled_mask` 和 `PackedInt32Array` 禁区）：
     - 排查为什么 `FogOfWar.rebuild` 在 `178` 次调用里，`WorkerThreadPool` 只分担了一部分 `SightBatch.rasterize`，而主线程 `_apply_live_masks` + `_publish_combat_sight` + `_hold_vacated_scouts_delta` + `rebuild` 自身循环仍占 `~2,000 ms`！
     - 核查 `_publish_combat_sight`（`555.4 ms` / 211 calls）为何在无变化/静止建筑与单位上重复全表遍历；核查 `SightBatch` 能否按**网格分块/只重绘移动单位脏区（而非全队合图）**，或让同盟的 2 个 `SightBatch` 全程稳定并行到 `WorkerThreadPool`（去掉 `points.size() >= 24` 阈值或合并空闲线程任务，同时把 `_apply_live_masks` 的字节读取/纹理更新移到只在脏区变化时提交）。
2. **O209 · `Unit._refresh_target`（`1,558.4 ms` Incl / Top 7 Self `410.4 ms`）+ `Battle.actor_visible_to_slot`（`401.3 ms` Incl / `118,365` calls）**
   - 沿「武器选择 → 目标合法性 → 可见性 → 开火」核心链路，按 ts-alert 机制复刻思路继续深挖：排查 39,500 次 `_refresh_target` 中有多少次在重复评估完全未变动的同一批候选目标或同格不可见目标，核查 `UnitNeighborhood` 网格查询与 `actor_visible_to_slot` 能否通过**按联盟/网格预滤可见性**把 118,365 次逐个查询腰斩！
3. **O210 · `HouseAI.run_decisions`（`1,641.4 ms` Incl / `5.80 ms/c`）+ `_manage_base`（`935.2 ms` / `6.59 ms/c`）+ `SkirmishEconomy.placement`（`11.00 ms/c` Top 2 尖峰！）**
   - `SkirmishEconomy.placement` 仍以 `11.00 ms/c` 稳居全服第二大尖峰！拆解其内部候选点评估为何单次 11 ms（重复 `build_spot_ok` / 障碍多边形检测 / 矿区距离重算），并联动拆解 `HouseAI._manage_base`（`935.2 ms`）里剩余的高频全表扫描。
4. **O211 · 渲染绘制双大头：`Battle._draw_hp_overlay`（`1,168.4 ms` Incl / `514.8 ms` Self）+ `UnitSelectionOutline`（`399.1 ms`）+ `ShpDetail.draw`（`465.4 ms`）+ `MiniMap._draw`（`353.2 ms`）**
   - 合计 **`2,386 ms`**！排查为何每渲染帧 `UnitSelectionOutline.begin_known`（34,402 calls）+ `capture_active`（58,785 calls）在非选中/无描边单位上仍被高频调用，是否可在外层仅对真正有选框/悬停/攻击轮廓的单位进入；同时排查 `MiniMap._draw`（`3.10 ms/c`）中建筑静态点位是否可缓存底图纹理免每帧重画 300 栋建筑！
5. **O212 · `Unit._physics_process` 物理与移动大头：`Unit._slide_across_bridge_layers`（`525.7 ms` Incl / `413.0 ms` Self）+ `Unit._sync_special_flags`（`256.5 ms` / `141,437` calls）**
   - 针对 `Unit._sync_special_flags` 的架构级根治（**绝不在 `_physics_process` 里内联！**）：排查是谁在 30 秒内调用了 `141,437` 次 `_sync_special_flags`（每步 ~400 次，几乎每个单位每步必调！），改为**事件驱动脏标记或 `_special_version` 仅在改写 `special` 的极少数写点置脏**，而非每物理步全员扫描 `has_all(_special_keys_snap)`！
   - 针对 `_slide_across_bridge_layers`（`413.0 ms` Self，23,492 calls）：拆解内部 C++ `move_and_slide()` 前后逻辑（特别是无桥/远离桥面的 95% 陆地单位是否仍在做桥层碰撞例外与桥面查询！）。

---

## 五、接力口令（下轮直接复制启动）

> 读取 [O207 交接手册](file:///c:/Users/admin/IronTide/iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O207.md) 与 [第三十七批工程记忆](file:///c:/Users/admin/IronTide/iron_tide/docs/memory/SESSION_2026-12-02_PERF_BATCH_O203_O207.md)，严格遵循「只扣真大头，绝不触碰禁区，发现成本转移立即剥离」原则，基于冻结基线 `O207-clean` 开展开启 Auto W 战场大头热点优化第三十八批（`O208–O212`），优先攻克 `FogOfWar` 架构级降本、`Unit._refresh_target`/`actor_visible_to_slot`、`SkirmishEconomy.placement`/`HouseAI._manage_base`、`UnitSelectionOutline`/`MiniMap._draw` 渲染大头，以及 `Unit._slide_across_bridge_layers`/`_sync_special_flags` 写点脏标化；每项同源 0 差异 ABBA 验收、全量 25 套无头回归、精准同步生产仓并完成同窗 6 场 30s 开启 Auto W 满编压测对账。
