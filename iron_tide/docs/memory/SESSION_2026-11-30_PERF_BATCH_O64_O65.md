# 开启 Auto W 主干优化第十一批（O64–O65，3 项合入 / 2 项判退）

## 1. 测试口径与冻结基线
- **口径**：全程开启 Auto W（`--include-auto-w`，实测核验 `auto_w_disabled=false`），与关闭 Auto W 组严格分列；隔离测试关闭普通对局自动存档与远征定时检查点；尤复速度 3 档默认节奏；场景为湖岛 6 房满编档（343 存活单位 / 300 存活建筑 / 5 AI）。
- **本批对照基线**：第十批（O61–O63）合入后的冻结隔离目录 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`。
- **同进程 ABBA 对拍脚本**：在联接目录 `test-proj/` 上加载满编档执行实战状态对拍（`o64_o67_shadow.tscn`，完成后已清理），确认 **0 报错** 与 **0 行为差异** 后，再将通过项合入生产并执行 30s 三场重采样（1.5× 原生 + 1.5× Release + 1.0× Release）。

---

## 2. 本批逐项改动与同进程 ABBA 对拍结果

### 2.1 通过并合入生产（3 项）

| 编号 | 改动位置 | 优化机制 | 同进程实战 ABBA（0 差异） | 结论 |
| :--- | :--- | :--- | :--- | :--- |
| **O64a** | `scripts/buildings/building.gd` (`_has_special_layer_rules`、`_ra2_anim` setter、`_animation_draw_needed`、`_layer_visible`、`setup`) | 在 `_ra2_anim` 赋值时预解析各动画层种类（`_anim_layer_kinds`）与静态哈希（`_anim_layer_hashes`），并在 `setup` 缓存 `_has_special_layer_rules`，避免每帧 `_animation_draw_needed` / `_layer_visible` 对 160 栋动画建筑反复查字典键与字符串分支 | 160 栋动画建筑：`47,555 → 35,159 µs`（**−26.1%**），`diffs=0` | ✅ 合入 |
| **O64b** | `scripts/buildings/building.gd` (`_process`、`unloading_miner`) | `_process` 增加 `s_special`（跳过占 195/300 的单键 `brutal_shield` 建筑对 15 个稀疏 `special` 键的 `s.has(...)` 查询，生产版含 `disk_drain_left` 与 `construction_free_unit`）；`unloading_miner` 强类型遍历并内联活体判定替代 `battle.actor_alive` | 300 建筑 / 18 矿场：`21,168 → 16,514 µs`（**−22.0%**），`diffs=0` | ✅ 合入 |
| **O65** | `scripts/buildings/building.gd` (`_exit_position_clear`)、`scripts/buildings/production_exit.gd` (`point`、`water_berth`) | `_exit_position_clear` 预建 `EXIT_RING_DIRS` 常量并调用 `nearby(..., true)` 只扫单位免扫建筑；`ProductionExit.point`/`water_berth` 循环外预提 `ortho`/`battle`/`ps`/`bpos` 并使用常量 `WATER_BERTH_ANGLES` 消除逐次三角函数与数组分配 | 180 出口点 / 6 船厂：`30,339 → 26,434 µs`（**−12.9%**），`diffs=0` | ✅ 合入 |

### 2.2 严格判退并彻底还原隔离（2 项）

| 编号 | 候选内容 | 同进程 ABBA 结果 | 原因分析与处置 |
| :--- | :--- | :--- | :--- |
| **O66** | `repair_dock.gd::candidates` 单键前置与数组剪枝 | **+36.0%**（反慢） | 外层附加判断成本高于直接走短列表遍历；❌ 判退并完整还原隔离 |
| **O67** | `battle.gd::_update_depth_order` 增加 `if u.z_index != new_z:` | **+1.0%**（反慢） | C++ `CanvasItem.set_z_index` 内部已短路，GDScript 外层多一次属性读取反而增加 VM 绑定开销；❌ 判退并完整还原隔离 |

---

## 3. O63 → O65 同源 30 秒三场重采样对账（Auto W ON）

三场均确认 `errs = 0`（无 `SCRIPT ERROR` / `Parse Error`），`auto_w_disabled = false`。

### 3.1 原生函数采样（1.5×，30s，宿主机 `otherCPU` 几乎完全持平：`28.3% → 28.7%`）

| 总体指标 | O63 基线 | O65 合并后 | 变化 |
| :--- | ---: | ---: | ---: |
| 玩法 GDScript 自耗 (`gp_self`) | `78.62 ms/f` | `71.68 ms/f` | **−8.8% (−6.94 ms/f)** |
| 物理步均耗 (`logic_mean`) | `56.42 ms/step` | `53.51 ms/step` | **−5.2% (−2.91 ms/step)** |
| 帧均耗 (`frame_mean`) | `124.83 ms` | `115.32 ms` | **−7.6% (−9.51 ms)** |
| 30s 实际物理步 / 模拟推进 | `241` 步 / `48.24 s` | `261` 步 / `52.11 s` | **+8.3%** |
| 宿主机外部负载 (`otherCPU`) | `28.3%` | `28.7%` | `+0.4 pp` |

**目标函数逐项对账（每帧均值）：**

| 函数 | 调用次数/帧 (O63 → O65) | 自耗 ms/f (O63 → O65) | 含子 ms/f (O63 → O65) | 含子变化 |
| :--- | ---: | ---: | ---: | ---: |
| `Building._process` | `300.4 → 300.4` | `1.718 → 1.304` (**−24.1%**) | `13.913 → 11.870` | **−14.7% (−2.043 ms/f)** |
| `Building._layer_visible` | `223.5 → 221.0` | `0.283 → 0.142` (**−49.8%**) | `0.478 → 0.294` | **−38.6%** |
| `Building._animation_draw_needed` | `93.0 → 92.9` | `0.202 → 0.207` | `0.739 → 0.602` | **−18.5%** |
| `Building.unloading_miner` | `18.0 → 18.0` | `0.218 → 0.228` | `0.295 → 0.272` | **−7.9%** |
| `Building._tick_unit_queues` | `7.7 → 7.6` | `0.016 → 0.014` | `3.957 → 3.467` | **−12.4%** |
| `Building._tick_unit_queue` | `7.7 → 7.6` | `0.046 → 0.041` | `3.465 → 3.060` | **−11.7%** |
| `Building._exit_position_clear` | `47.7 → 46.5` | `0.081 → 0.055` (**−32.1%**) | `0.332 → 0.282` | **−15.1%** |
| `ProductionExit.point` | `3.5 → 3.4` | `0.009 → 0.008` | `1.157 → 0.975` | **−15.7%** |
| `ProductionExit.water_berth` | `1.1 → 1.1` | `0.072 → 0.026` (**−63.9%**) | `0.623 → 0.510` | **−18.1%** |

### 3.2 Release 无头帧时摸底（Auto W ON，30s）

| 档位 | 版本 | 报错 | FPS | P50 (ms) | P95 (ms) | P99 (ms) | >16.67ms 慢帧 | >33.33ms 慢帧 | 物理步 / 模拟 | 宿主 `otherCPU` |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **1.5×** | O63 | 0 | `14.65` | `67.76` | `97.42` | `118.67` | `435/440 (98.9%)` | `420/440 (95.5%)` | `420` / `83.94 s` | `25.3%` |
| **1.5×** | **O65** | 0 | **`14.90`** | **`66.78`** | **`93.39`** | **`113.87`** | `442/448 (98.7%)` | `429/448 (95.8%)` | **`429` / `85.88 s`** | `29.2%` (`+3.9 pp`) |
| **1.0×** | O63 | 0 | `15.09` | `65.69` | `91.70` | `119.23` | `450/453 (99.3%)` | `432/453 (95.4%)` | `429` / `57.29 s` | `31.0%` |
| **1.0×** | **O65** | 0 | `11.58` | `73.81` | `176.93` | `314.93` | `341/349 (97.7%)` | `324/349 (92.8%)` | `321` / `42.85 s` | **`57.1%`**（重度抢占，不作跨负载硬比） |

- **1.5× 主压力档**在宿主机外部 CPU 反而增高 `+3.9 pp` 的逆风下仍录得全面正收益（FPS `+1.7%`、P95 `−4.03 ms`、实际物理步 `+9` 步）；
- **1.0× 档**采样窗口恰好撞上外部进程抢占飙升至 `57.1%`，不与低负载样本硬比。双档距最终全画质有头验收目标（1× 60 FPS / 1.5× 30 FPS）仍有显著距离，未做有头验收。

---

## 4. 下一批（第十二批 O66+）实测大头热点清单
按 O65 后原生 1.5× 采样排序，后续重点攻关结构性高耗链路：
1. **`FogOfWar` 体系**（`_process` `10.335 ms/f` / `rebuild` `9.655 ms/f`）：`_publish_combat_sight`（`2.089`）、`_hold_vacated_scouts`（`1.537`）、`_expire_held_sight` & `held_sight_leases.expire`（`1.296` / `0.649`）、`SightBatch.rasterize` & `raster_vacated`（`1.208` / `0.560`）、`_unit_vision_radius`（`0.855`）、`fog_building_memory.observe`（`0.747`）、`_apply_live_masks`（`0.625`）。
2. **`Unit._physics_process` 体系**（`48.992 ms/f`）：`_refresh_target`（`4.980`）、`_process_harvester`（`3.728`）、`progression_expansion.tick`（`3.284`）、`LocalTraffic.apply`（`2.452`）、`_slide_across_bridge_layers`（`1.774`）、`_traffic_collision_exceptions`（`0.879`）。
3. **`Building._tick_unit_queue` 体系**（`3.060 ms/f`）：`unit_prereqs_ok`（`0.584`）、`country_block_reason`（`0.208`）、`unit_production_block_reason`（`0.163`）等重复前置/阵营查表。
4. **`Battle._draw_hp_overlay`（`5.420 ms/f`）**、`AiUnitDispatch.pump`（`2.444 ms/f`）、`MiniMap._draw`（`1.372 ms/f`）。
