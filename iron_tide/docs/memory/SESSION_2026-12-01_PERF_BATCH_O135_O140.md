# 开启 Auto W 主干性能优化第二十五批（O135–O140）实测记录

- **日期**：2026-12-01
- **基线版本**：`O134` 冻结源码与实测基线（`auto-w-after-o134-native-1.5x`、`auto-w-after-o134-rel-1.5x`、`auto-w-after-o134-rel-1.0x`）
- **验证口径**：尤复速度 4 基准节奏（`30` 规则刻/秒），开启 Auto W（`--include-auto-w`，核验 `runtime.auto_w_disabled=false`），隔离进程关闭普通自动存档与远征定时检查点，保留 15 Hz 物理目标、每渲染帧最多 1 物理步、全画质与满编 3v3（345 单位 / 300 建筑 / 1,006 矿格）规模不变。
- **本批结论**：**6 项同源 0 差异优化全部通过满编同进程 ABBA 验证并双向精准同步至隔离源码与生产仓库（0 项判退）**；同时在 O137 中彻底修复了 `battle_neighborhood.gd:96` 既往在 `garrison_indicator_regression` 中的 `String == int` 类型比较警告。

---

## 一、本批 6 项独立优化与满编同进程 ABBA 实测

| 编号 | 目标文件（隔离 & 生产双向同步） | 核心改动（同源 0 差异） | 满编同进程 ABBA 实测 |
| :--- | :--- | :--- | :--- |
| **O135** | `scripts/core/yr_vehicle_debris.gd` | 预解析 `_meta_cache` 与 `_gravity_accel`；空 `states` 早退免子步积分与每帧 `queue_redraw()`；`advance()` 改原地索引 `while i < n` 零 `states.duplicate()` 拷贝（保序且兼容链式爆炸末尾追加）；`_draw()` 外提 `draw_set_transform`。 | 40 块空中残骸 × 12 子步：**`633.0 → 500.0 us`（−21.01%，`diffs=0`）**；空残骸帧收益 ~100%。 |
| **O136** | `scripts/units/unit.gd` | `_process_harvester()` 消除每帧 4 处 `harvest_state in [...]` 临时数组分配（改 `is_mining` / `is_returning` 布尔），复用局部变量 `s = special` 与 `is_hero_harv`；`_pick_reachable_ore()` 增 `const _INV_ORE_CELL := 1.0 / 55.0`，第一遍零分配直找最优矿点，仅首矿不可达时走第二遍慢路排序。 | 37 辆矿车 × 1,006 真实矿格：**`510.8 → 425.9 ms`（−16.62%，`TILE_DIFFS=0 PICK_DIFFS=0`）**。 |
| **O137** | `scripts/world/battle_neighborhood.gd` | 修复 L96 `relocate_team` `String == int` 类型比较警告（`typeof(old_tk) == typeof(tk) and old_tk == tk`）；顶层 `const _COUNTERS` + `_COUNTERS.owner != 0` 门控 10 处计数调用；全部空间查询改标量 `floori((point.x ± reach) * INV_CELL)` 零 `Vector2`/`Vector2i` 分配；`traffic_region()` 原地写 `stamp` 消除 5 键临时字典 `merge`；`target_contacts()` 去 `pow(..., 2.0)`；`_relocate_traffic_at()` 改 `* INV_TRAFFIC_CELL`；`traffic_contact_buckets()` 全标量化零循环内 `Vector2` 分配。 | 345 活单位 / 645 成员 5 接口联合：**`5,667.0 → 4,538.4 us`（−19.92%，`diffs=0`）**。 |
| **O138** | `scripts/rules/yr_movement.gd`<br>`scripts/units/unit.gd` | `YrMovement` 新增按 `move_type` 懒构建的 16 元 `Array[float]` 静态表 `_type_tables` 与合并函数 `factor_at(unit, world, row)`（合并 `land_at` + `terrain_factor`，无字符串中转、无 `Vector2` 分配、跳过空桥/空矿哈希查表，仅必要时构造 `Vector2i`）；`Unit.terrain_move_factor()` 直调 `factor_at` 并优先读 `_combat_world`；`Unit._tick_path_stuck()` 接入 `_COUNTERS.owner != 0` 门控、空表门控 `rolling_crush` 与内联 `_current_move_waypoint`。 | 345 活单位全量：`terrain_move_factor` **`7,111.0 → 6,338.4 us`（−10.87%）**；`_tick_path_stuck` **`1,382.8 → 742.5 us`（−46.30%）**，`TERRAIN_DIFFS=0`。 |
| **O139** | `scripts/world/battle.gd`<br>`scripts/world/skirmish_tactics.gd`<br>`scripts/world/ai_base_access.gd` | `Battle.owned_building_ids()` 接入 `_COUNTERS.owner != 0` 门控、内联 `b._dead`、直读强类型 `b.building_id` 免 `b.get("building_id")` 反射；`SkirmishTactics` 顶层常量化 `_SKIRMISH_RULES`/`_EMERGENCY_AA_PRODUCT`/`_AIR_DEF_BUILDING`、`air_defense_order()` 切敌对阵营桶并前置 `is_air_target()`、`committed()` 内联活体并免链式空字典、`additional_factory()` 去全图 `units.any(lambda)`（隔离切 `_harvesters_for_side`，生产保留尤里阵营与 `SMIN` 切己方桶）；`AiBaseAccess.sellable()` 懒缓存静态 `_unsellable_cache` 免每次分配 2 个空字典与调 `GameData._ra2_flag`，循环内联活体。 | 6 阵营 / 300 建筑：`owned_building_ids` **`5,281.9 → 2,379.6 us`（−54.95%）**；`sellable` **`18,854.1 → 15,386.8 us`（−18.39%）**；`tactics` **`8,305.4 → 8,055.1 us`（−3.01%）**，`diffs=0`。 |
| **O140** | `scripts/core/ra2_sfx.gd` | 查实满编 6s 即缓存 159 个 QOA WAV（仅 1.32 MB），30s 极易突破原 `CACHE_ENTRIES=256` 引发 LRU 驱逐并重走 `load()` 同步磁盘 I/O（冷加载 7.06 ms/个），且每次命中反复 `_cache.erase` + 重插、每次 `_play_sound` 重复 4 次 `GameData` `to_lower()` 查表与构造临时 `files` 数组。现将 `CACHE_ENTRIES` 扩至 `1024`（仍严守 `CACHE_BYTES = 16 MB` 硬帽），未逼近水位时命中直返免删插；新增 `_spec_cache` 将 4 次 `GameData` 查表合并为 1 次；新增 `_pool_unit_voice` / `_global_pool_unit_voice` 平行布尔数组，状态未变跳过 C++ `set_meta` 并使 `unit_voice_active()` 跳过非语音槽；`_take_player_index()` 去循环取模；判空先 `id.is_empty()` 免 `strip_edges()` 分配。 | 60 真实音效 / 138 缓存 WAV 播放+语音检测热路径：**`13,449.7 → 5,250.5 us`（−60.96%，`diffs=0`）**。 |

> 生产仓库差异保留清单：`skirmish_tactics.gd` 完整保留城墙排除 `base_count` 与尤里阵营/`SMIN`；`ai_base_access.gd` 保留 `YAWEAP`/`YABRCK`/`YAREFN`；`ra2_sfx.gd` 保留 `campaign_voice_active`。

---

## 二、官方无头回归与生产仓库加载验证

- **17 套有效官方无头回归（隔离工程，输出目录 `reg-o140`）全部 `EXIT=0`、`failed=0`，累计 `70,851 / 70,851` 项全绿，新增 `script_errs=0`**：
  - 核心与技能（4 套）：`fog_rules_regression` (`582/582`, errs=0)、`fog_expiry_equivalence_regression` (`714/714`, errs=0)、`fog_hold_equivalence_regression` (`300/300`, errs=0)、`allied_abilities_regression` (`240/240`, errs=1 既有 `Unit.equip_hero_cards`)
  - 本批专项（13 套）：`unit_neighborhood_regression` (`121/121`, errs=0)、`garrison_indicator_regression` (`44/44`, **errs=0，O137 已彻底清零既有 `battle_neighborhood.gd:96` 类型警告**)、`yr_movement_regression` (`284/284`, errs=0)、`stuck_retry_fairness_regression` (`12/12`, errs=0)、`building_membership_regression` (`1,202/1,202`, errs=0)、`skirmish_tactics_regression` (`62/62`, errs=0)、`ai_base_access_regression` (`52/52`, errs=0)、`audio_lifecycle_regression` (`78/78`, errs=0)、`passing_traffic_regression` (`872/872`, errs=0)、`passage_index_regression` (`65,732/65,732`, errs=0)、`native_ore_regression` (`48/48`, errs=0)、`ai_wall_clearance_regression` (`104/104`, errs=0)、`support_buildings_regression` (`404/404`, errs=0)
  - 另顺测 `audio_regression`（`1,971/2,005` 通过，34 项失败经源码核实全部为旧夹具期望尤里语音包仅 9 单位/旧 `"yr_"` 前缀/旧建筑重复入队规则，全部真实混音器 PCM 解码、衰减、复用与销毁回放测试 100% 通过）。
- **生产仓库隔离加载**：独立 `APPDATA` 加载 `iron_tide/scenes/battle.tscn` 运行 30 帧 → **`PROD_LOAD_ISO_EXIT=0 ERR_COUNT=0`**。

---

## 三、30s 开启 Auto W 满编压测三场绝对串行对账

> **重要负载说明**：本轮三场压测期间宿主机出现显著外部背景负载（原生 1.5× `otherCPU(meas/all) = 26.9%/32.2%`，较 O134 基线 `15.5%/15.5%` 升高 `+11.4pp`；Release 1.5×/1.0× `otherCPU(meas/all) = 49.3%/50.5%` 与 `42.3%/43.3%`，较 O134 基线 `16.7%–16.9%` 高出 `+25.4～+32.6pp`）。5 个完全未改动基准函数（`Unit._physics_process`、`Building._process`、`Battle._draw_hp_overlay`、`Battle.actor_visible_to`、`FogOfWar.rebuild`）在原生采样中整体被 CPU 降频/抢核拉长了 **`+15.8%`**（`scale = 1.1579`）。严格遵守不跨负载档位硬比绝对 FPS 的原则，以下分别列示原始实测与按未改 Top5 归一化口径。

### 3.1 原生 1.5× 函数级对账（`auto-w-after-o134-native-1.5x` → `auto-w-after-o140-native-1.5x`）

- **门禁核验**：`exit=0`，`errs=0`，`auto_w_disabled=false`；O140 实测 `324` 帧 / `320` 物理步（模拟 `64.00s`，`otherCPU=26.9%/32.2%`），每帧物理步占比 `0.988`（略高于 O134 的 `0.964`）。
- **目标函数族总自耗**（在 `+15.8%` 降频逆风下仍大幅实降）：
  - 原始总自耗：**`3.4480 → 2.4288 ms/f`（直降 `−1.0192 ms/f` / `−29.6%`）**
  - 等 CPU 归一化自耗（`÷ 1.1579`）：**`3.4480 → 2.0976 ms/f`（净降 `−1.3504 ms/f` / `−39.2%`）**
- **关键目标函数实测变化（含子 `inclusive_ms/f` 与自耗 `self_ms/f` 分列）**：
  - `ra2_sfx.gd::_cached_stream` 自耗：**`1.1892 → 0.1782 ms/f`（原生直降 `−1.0110 ms/f` / `−85.0%`；彻底从全游戏 Top 3 热点蒸发！）**
  - `ra2_sfx.gd::_play_sound` 含子：**`1.4417 → 0.4858 ms/f`（原生直降 `−66.3%`，等 CPU 归一化 `−70.9%`）**
  - `ra2_sfx.gd::unit_voice_active` 含子：**`0.0270 → 0.0041 ms/f`（直降 `−84.8%`）**
  - `yr_vehicle_debris.gd::_draw` 含子：**`0.4697 → 0.0789 ms/f`（原生直降 `−83.2%`，调用 `1.0 → 0.7/f`）**；`advance` 调用 `11.5 → 8.2/f`（自耗 `0.0432 → 0.0370 ms/f`）
  - `battle.gd::Battle.owned_building_ids` 含子：**`0.1543 → 0.1078 ms/f`（原生直降 `−30.1%`，等 CPU 归一化 `−39.7%`）**
  - `unit.gd::Unit._tick_path_stuck` 含子：**`0.3682 → 0.3609 ms/f`（逆风仍原生降，等 CPU 归一化 `−15.4%`）**
  - `ai_base_access.gd::sellable` 含子：**`0.1708 → 0.1670 ms/f`（调用多 +10% 仍原生降，等 CPU 归一化 `−15.5%`）**
  - `skirmish_tactics.gd::committed` 含子：**`0.0977 → 0.0869 ms/f`（原生直降 `−11.1%`，等 CPU 归一化 `−23.1%`）**
  - `unit.gd::Unit._pick_reachable_ore` 自耗：**`0.2085 → 0.1858 ms/f`（原生直降 `−10.9%`，等 CPU 归一化 `−23.0%`）**；`_process_harvester` 含子等 CPU 归一化 `−0.1046 ms/f`
  - **成本转移校验**：`Unit._sync_special_flags` 调用随每帧物理步占比微升而自耗按标尺等比，无任何跨模块成本转移。

### 3.2 Release 无头 Frame-Only 双档实测（高背景负载窗记录，严禁跨载硬比）

| 档位 | 运行目录 | FPS | 帧数 | P50 | P95 | P99 | 超预算慢帧 | 实际物理步 / 模拟推进 | `otherCPU (meas/all)` | `auto_w_disabled` / 错误 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: |
| **1.5×** | `auto-w-after-o140-rel-1.5x` | `15.06` | `452` | `64.68 ms` | `108.52 ms` | `153.99 ms` | `417 (92.3%)` | `414` 步 / `82.75s` | **`49.3% / 50.5%`**（高载） | `false` / `0` |
| **1.0×** | `auto-w-after-o140-rel-1.0x` | `20.38` | `613` | `51.83 ms` | `84.64 ms` | `111.14 ms` | `525 (85.6%)` | `437` 步 / `58.32s` | **`42.3% / 43.3%`**（高载） | `false` / `0` |

*(注：因窗口内宿主机外部抢占达 42%–50%，上述 Release 绝对帧率仅作高负载档归档，干净低载同档 A/B 与全画质有头 1× 60 FPS / 1.5× 30 FPS 验收待后续收口后统一执行。)*

---

## 四、O140 采样新发现的高价值金矿（下一批 O141 优先推进）

1. **`battle_call_counters.gd::enter` & `iterations` 全工程未门控（头号无损白捡大矿！）**：在正常游玩与 `--native-profile`（`owner == 0`）下，全工程仍在每帧无条件执行 `enter()` **2,611 次/帧** + `iterations()` **740 次/帧**（共 **~3,350 次/帧** GDScript 静态调用），白白烧掉 **`1.234 + 0.195 ≈ 1.43 ms/f`**！将其在 `unit.gd`、`building.gd`、`battle.gd`、`fog_of_war.gd`、`projectile.gd`、`ra2_fx.gd`、`local_traffic.gd` 等高频脚本全部升级为 `const _COUNTERS` + `_COUNTERS.owner != 0` 门控，可 100% 保留采样功能同时零风险净省 **~1.2–1.4 ms/f**！
2. **中腰部高含子热点继续拆解**：`Unit._slide_across_bridge_layers` (`0.759 ms/f`, 65/f)、`AiUnitDispatch._begin` (`0.599 ms/f`)、`UnitSelectionOutline.capture` (`0.590 ms/f`, 157/f)、`Unit._traffic_collision_exceptions` (`0.480 ms/f`, 66/f)、`FogOfWar._publish_combat_sight` (`0.706 ms/f`)、`HeldSightLeases.expire` (`0.682 ms/f`)、`Battle._update_depth_order` (`0.780 ms/f`)。
