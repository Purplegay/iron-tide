# 开启 Auto W 主干优化第十三批（O71–O74 + O76，5 项合入 / 3 项判退）

## 1. 测试口径与冻结基线
- **口径**：全程开启 Auto W（`--include-auto-w`，实测核验 `auto_w_disabled=false`），与关闭 Auto W 组严格分列；隔离测试关闭普通对局自动存档与远征定时检查点；尤复速度 3 档默认节奏；场景为湖岛 6 房满编档（343 存活单位 / 300 存活建筑 / 5 AI，其中玩家单位 25、AI 单位 316）。
- **本批对照基线**：第十二批（O66–O69）合入后的冻结隔离目录 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`。

---

## 2. 本批逐项改动、同进程 ABBA 与生产合入明细

### 2.1 通过并合入生产（5 项）

| 编号 | 改动位置 | 优化机制 | 同进程实战 ABBA（0 差异） | 生产合入说明 |
| :--- | :--- | :--- | :--- | :--- |
| **O71** | `scripts/world/battle.gd` (`side_power_blackout`、`side_power_low`) | 预建 `BLACKOUT_KEYS` 查表并用非急切求值消除 `"blackout_" + owner_side` 拼接；`side_power_low` 内联停电查表、以 `== "ally"`/`== "enemy"` 替代 `["ally","enemy"]` 数组分配，并用判空链替代 3 次 `.get(..., {})` 空字典分配 | 6 阵营高频查表：`8,514 → 7,431 µs`（**−12.7%**），`diffs=0` | ✅ 完整合入 |
| **O72** | `scripts/units/progression_expansion.gd` (`tick`)、`scripts/units/unit_expansion_idle.gd` (`try_tick_with_state`)、`scripts/units/unit.gd` (`_physics_process`) | `tick(..., live_checked := false)` 由 `Unit._physics_process` 传 `true` 免 343 次/帧重复 `AlliedAbilities.alive`；外层门控 `Second.tick` 跳过 316/341 普通 AI 单位；`const GEN1_IDS` 替 11 元素数组；`not unit.passive.is_empty()` 守卫 `GameData.get_skill`；`unit_expansion_idle` 提 `const Rules` 并消数组 | 341 活单位：`18,173 → 13,520 µs`（**−25.6%**），`diffs=0` | ✅ 完整合入（生产 `progression_expansion.gd` 此前已含主体，补齐 `unit_expansion_idle.gd` 与 `unit.gd` `const ProgressionExpansion`） |
| **O73a** | `scripts/units/progression_expansion_2.gd` (`entries`) | 按 `s_has_extra`（跳过仅含 `side` 的空状态）、精确状态键与 `unit_id` 分派 13 个扩展子模块，避免每 150ms 对每个带 `progression_v2` 的玩家单位无条件扫全套 13 个子模块并新建空数组 | 17 个 `v2` 单位：`12,811 → 5,516 µs`（**−56.9%**），`diffs=0` | ✅ 完整合入 |
| **O74** | `scripts/units/unit.gd` (`setup`、`_refresh_target`) | `setup()` 缓存静态字段 `_can_passive_acquire` 与 `_is_open_topped`；提取 5 个 `preload` 与 `VARIABLE_PLATFORM_IDS` / `NO_SHARE_WEAPON_IDS` 常量；`sp_has` 守卫 9 处稀疏 `special.has`；消除 3 次 `["defend","return"]` 数组；内层单次判定 `e_is_unit`/`e_is_bldg`、内联 `_automatic_target_allowed` 并复用 `distance_sq` 先剪枝 `min_sq`/`fixed_search_sq` 再开 `sqrt` 免跨脚本调 `CommandoCombat.distance_to` | 全图 286 个活作战单位完整扫描：`214,599 → 196,514 µs`（**−8.4%**），`diffs=0` | ✅ 完整合入（同步完整保留生产版独有的 3 处 `DISK` 飞碟吸电逻辑） |
| **O76** | `scripts/world/battle.gd` (`ai_living_count`) | 每帧人口重计循环改强类型 `var u: Unit` / `var bd: Building`、局部字典引用 `living`/`queued` 与 `psize == 0` 短路 | 满编 343 单位 + 300 建筑重计：`6,171 → 4,870 µs`（**−21.1%**），`diffs=0` | ✅ 完整合入 |

### 2.2 严格判退并放弃（3 项）

| 编号 | 候选内容 | 同进程 ABBA 结果 | 原因分析与处置 |
| :--- | :--- | :--- | :--- |
| **O73b** | `ui/unit_status.gd::append_native` 加 `s_special` 守卫 | 341 单位：`18,758 → 19,540 µs`（**+4.2%**） | 多数单位 `special` 含多键导致守卫命中不足，额外判断反慢；❌ 严格判退 |
| **O75** | `battle.gd::_draw_hp_overlay` 世界坐标预裁剪 | 617 实体：`3,270 → 3,111 µs`（−4.9%），**`diffs=20`** | 存在 20 处边界差异且收益仅 `~5 µs/f`；❌ 严格判退 |
| **O75b** | `battle.gd::country_block_reason` 去急切 `.get(..., {})` 与常量表 | 6 阵营 × 20 兵种：`483,904 → 476,291 µs`（−1.6%） | 耗时主要在下游 `ra2_country_block_reason`/`owned_building_ids`，改动收益不足；❌ 严格判退 |

---

## 3. O69 → O76 同源 30 秒三场重采样对账（Auto W ON）

三场均确认 `errs = 0`（无 `SCRIPT ERROR` / `Parse Error`），`auto_w_disabled = false`。

### 3.1 原生函数采样（1.5×，30s）
> 注：本场原生 1.5× 采样 `otherCPU=29.8%` 与 O69 均值持平，但窗口内单核波动及突发开火较重（未改动对照函数 `Building._process` `10.769 → 11.879 ms/f`、`FogOfWar.rebuild` `8.953 → 10.048 ms/f`、`Unit._fire_shot` `2.353 → 3.355 ms/f` 均同比放大约 +10%–12%，致使总 `gp_self` `65.13 → 72.76 ms/f`、`logic_mean` `47.70 → 52.99 ms/step`、`steps` `284 → 258`）。即便在该单场 +11% 背景放大下，全部确定性调用量与目标函数含子仍显著实降：

| 函数 | 调用次数/帧 (O69 → O76) | 自耗 ms/f (O69 → O76) | 含子 ms/f (O69 → O76) | 变化说明 |
| :--- | ---: | ---: | ---: | :--- |
| `Battle.side_power_blackout` | `346.7 → 16.5` (**−95.3%**) | `0.077 → 0.005` (**−93.3%**) | `0.114 → 0.011` | **−90.0%** |
| `Battle.side_power_low` | `329.9 → 329.5` | `0.149 → 0.200` | `0.441 → 0.402` | **−8.9%**（内联停电查表净降） |
| `progression_expansion_2.tick` | `342.5 → 27.2` (**−92.1%**) | `0.083 → 0.044` (**−46.3%**) | `1.043 → 0.736` | **−29.5%** |
| `progression_expansion_2.eligible` | `344.5 → 29.2` (**−91.5%**) | `0.249 → 0.042` (**−83.3%**) | `0.346 → 0.097` | **−71.8%** |
| `progression_expansion_2.entries` | `13.7 → 14.7` | `0.040 → 0.057` | `0.508 → 0.294` | **−42.1%** |
| `progression_expansion.tick` | `343.2 → 343.9` | `0.498 → 0.614` | `3.098 → 2.482` | **−19.9% (−0.616 ms/f)** |
| `AlliedAbilities.alive` | `1,072.0 → 779.6` (**−27.3%**) | `0.453 → 0.347` (**−23.4%**) | `0.453 → 0.347` | **−23.4%** |
| `Unit._automatic_target_allowed` | `91.7 → 42.5` (**−53.7%**) | `0.057 → 0.037` (**−35.7%**) | `0.106 → 0.056` | **−47.6%** |
| `CommandoCombat.distance_to` | `108.7 → 77.1` (**−29.1%**) | `0.081 → 0.072` (**−11.0%**) | `0.095 → 0.088` | **−6.4%** |
| `ui/unit_status.gd::draw_world` / `world_icons` | `36.5 → 35.4` | `0.055→0.060` / `0.070→0.077` | `1.578→1.486` / `1.415→1.308` | **−5.8% / −7.6%** |

### 3.2 Release 无头帧时摸底（Auto W ON，30s，0 报错）

| 档位 | 版本 | FPS | P50 (ms) | P95 (ms) | P99 (ms) | >16.67ms 慢帧 | >33.33ms 慢帧 | 物理步 / 模拟 | 宿主 `otherCPU` |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **1.5×** | O65 | `14.90` | `66.78` | `93.39` | `113.87` | `442/448 (98.7%)` | `429/448 (95.8%)` | `429` / `85.88 s` | `29.2%` |
| **1.5×** | O69 | `14.72` | `67.01` | `93.15` | `116.86` | `437/442 (98.9%)` | `425/442 (96.2%)` | `423` / `84.55 s` | `29.7%` |
| **1.5×** | **O76** | **`15.32`** | **`65.27`** | **`89.76`** | **`107.75`** | `455/460 (98.9%)` | `438/460 (95.2%)` | **`434` / `86.77 s`** | `30.1%` |
| **1.0×** | O63 | `15.09` | `65.69` | `91.70` | `119.23` | `450/453 (99.3%)` | `432/453 (95.4%)` | `429` / `57.29 s` | `31.0%` |
| **1.0×** | O69 | `16.09` | `63.47` | `89.02` | `117.24` | `474/483 (98.1%)` | `440/483 (91.1%)` | `436` / `58.22 s` | `33.5%` |
| **1.0×** | **O76** | **`18.46`** | **`57.17`** | **`82.00`** | **`95.84`** | `537/554 (96.9%)` | `458/554 (82.7%)` | **`446` / `59.59 s`** | `32.9%` |

- **双档全面刷新同背景负载（`otherCPU ≈ 30%–33%`）档位最佳成绩**：
  - **1.5×** 在 `otherCPU` 略增 `+0.4 pp` 条件下 FPS 升至 `15.32`（+4.1%）、P95 首次打穿 90 ms 至 **`89.76 ms`（−3.39 ms）**、P99 降至 `107.75 ms`（−9.11 ms）、物理步增至 `434` 步；
  - **1.0×** 在相近 `otherCPU` 下 FPS 跃升至 **`18.46`（+14.7%）**、P95 降至 **`82.00 ms`（−7.02 ms）**、P99 降至 `95.84 ms`（−21.40 ms）、>33.33ms 慢帧比例直降 −8.4 pp。
- 距全画质 1× 60 FPS / 1.5× 30 FPS 验收目标仍有明显缺口，未触发有头验收。
