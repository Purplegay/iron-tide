# 战场主干性能优化第三十一批记录（O171–O176 · 开启 Auto W 口径）

- **日期**：2026-12-02
- **版本**：`v0.36`（`iron_tide/project.godot`，保持不变）
- **基准与口径**：尤复速度 4 基准节奏（30 规则刻/秒）、**开启 Auto W**（`--include-auto-w`，核验 `runtime.auto_w_disabled=false`）、隔离测试进程关闭自动存档、保留 15 Hz 物理目标与每渲染帧最多 1 物理步、全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI）。
- **冻结对照基线**：第三十批 `O170`（`auto-w-after-o170-*`）。
- **本批结果**：同源 0 差异合入 **6 项独立优化（O171–O176）**，严格判退还原 **5 项负收益尝试**；并在实机逐函数对账中抓出并根治了 `FogOfWar._FoundTrack` 引用别名误清空 `_foundation_keys` 的隐藏 Bug（修复立省 ~0.80 ms/step）。

---

## 一、合入改动清单与隔离 ABBA 实测

| 编号 | 模块与核心改动 | 改动脚本 | 隔离满编 ABBA 实测（同输入 0 差异） |
| :--- | :--- | :--- | :--- |
| **O171** | **`FogOfWar` 迷雾链削峰**：`INV_CELL` 乘法常量；`SightBatch` 缓存 `tile.rect` 并复用 `_sight_batch_pool` 对象池；复用 `_known_obs_slots`/`_obs_team_by_slot`；`rebuild()` 新增 `_FoundTrack` 原位增量比对建筑视野（注意未脏路径须赋 `ft.points = EMPTY_ARR` 严禁 `.clear()` 已移交给 `_foundation_keys` 的数组）与 `moved_old`/`moved_cur`/`kept_count` 增量变更集；拆出 `_hold_vacated_scouts_delta`（保留 2 参数 `_hold_vacated_scouts` 签名兼容子类 `fog_hold_reference.gd` 覆写），0 scout 离场直接跳过 616 项全表扫描；`_publish_combat_sight` 4 处直连 7 参数 `actor_visible_to_slot(..., ally_cells)` + `_sk_len` + `INV_CELL`。 | `scripts/world/fog_of_war.gd` | 建筑基础视野原位增量比对 **−40.38%**；`_hold_vacated_scouts_delta` **−15.63%**（`diffs=0`） |
| **O172** | **开火弹道链削峰**：剖析查实 `Unit._fire_shot` 原生自耗 `362.5 us/c` 中约 `323 us` 为 C++ `add_child(p)` 同步触发 `Projectile._ready -> _explode`；为 `Projectile.setup` 增加 `own_bonus: bool = false` 消除 `_fire_shot` 与 `Projectile.setup` 双重 `bonuses.duplicate(true)`；`_fire_shot` 顶部增加 `s_has` 稀疏门控、复用 `uid`/`wid`/`is_mirage`/`world.projectiles_root`；`ForceFire.impact_candidates` 改单遍无闭包强类型循环 + `_team_by_slot`；`FogOfWar._on_transient_entered` 跳过 `ra2_inviso and not is_sonic` 瞬发弹无效 `call_deferred(_filter_transient)`。 | `scripts/units/unit.gd`、`scripts/units/projectile.gd`、`scripts/units/force_fire.gd`、`scripts/world/fog_of_war.gd` | `Projectile.setup` 免双重深拷贝 **−42.41%**；`ForceFire.impact_candidates` **−4.05%**（`shots=40, diffs=0`） |
| **O173** | **`Battle.actor_visible_to_slot` 精简 + 可见性与冻结尾矿清零**：`actor_visible_to_slot` 新增 `_INV_FOG_CELL`、合并 `(sf & (_SF_VISIBLE \| _SF_PROG_V1)) != 0` 跳过 `has_active_dc`/`obs_is_ally`、`viewer is Unit` 仅对 `DEST`/空军读 `carrier_owner`；清零 `ai_engagement`/`ai_counterfire`/`ai_wall_clearance`/`hud`/`auto_w`/`fog_of_war`/`building` 剩余 `actor_visible_to` 包装并补齐 7 参数 `pre_cells`；`building._operational_during_low_power` 前置 `data.has("charged_weapon")` 并补齐漏网 `AlliedAbilities._frozen_candidates.is_empty()` 门控（顺手修复生产 `auto_w.gd` O170 时 2 处属性名及 4 处参数位数手误）。 | `battle.gd`、`building.gd`、`unit.gd`、`fog_of_war.gd`、`attack_target_outlines.gd`、`ai_engagement.gd`、`ai_counterfire.gd`、`ai_wall_clearance.gd`、`auto_w.gd`、`hud.gd`、`skirmish_operations.gd`、`retail_skirmish.gd`、`tesla_support.gd` | `actor_visible_to_slot` **−3.22%**（`actors=640, diffs=0`） |
| **O174** | **`Unit._sync_special_flags` 零分配 `Dictionary.has_all()` + 索敌削峰**：查实满编 299/340（88%）单位 `special.size() >= 3`，原 `sz==1/2` 快路几乎全部穿透并每帧分配 `s.keys()`；改为 Godot 4 原生 C++ 零分配 `if sz == _sk_len and s.has_all(_special_keys_snap): return _special_flags` 并移除冗余 `sz==1/2` 分支；`_physics_process` 增空字典外层快路并内联友军 `s.has_all()` 省二次进函数帧；全部 `_special_keys_snap.size()` 换 `_sk_len`；`_refresh_target` 循环外预取 `vis_cells` 透传 `_weapon_domain_valid(..., pre_cells)` 且友军判定改 `_team_by_slot`。 | `scripts/units/unit.gd` | `_sync_special_flags` 较原版 **−17.44%**，移除冗余 `sz==1/2` 再降 **−9.13%**，合计 **−30.8%**（`units=340, diffs=0`） |
| **O175** | **`Building._process` 二轮削峰 + 动画平行压缩数组 + 索敌透传**：查实满编 100/300 栋建筑 `s_special == true` 中有 71 栋仅含无害记账键白跑 15+ 次 `s.has` 与 `AlliedAbilities.tick_actor`；新增 `_sync_b_special_flags()`（基于 `s.has_all(_b_sk_snap)`，生产仓同步包含独有 `_BSF_DISK_DRAIN`）；`_animation_draw_needed` 改为遍历 `_rebuild_anim_packed()` 生成的平行 `PackedInt32Array`/`PackedFloat64Array`/`PackedByteArray`；`_acquire_target`/`_valid_weapon_target` 改 `foes_group_name`、预取 `vis_cells` 透传与 `_team_by_slot`。 | `scripts/buildings/building.gd` | `_sync_b_special_flags` **−19.16%**（`bldgs=300, diffs=0`）；`_animation_draw_needed` **−48.93%**（`anim_b=135, diffs=0`） |
| **O176** | **`ShpDetail` 防抖动缓存扩容 + `UnitSelectionOutline` 强类型静态字段**：实测满编仅 12 张 2× SHP 细节图集页即占 `61.5 MB`，死顶旧 `64 MB` 上限致 30s 内触发 **105 次 `~1.94 ms`（合计 203.9 ms）** 同步磁盘重载抖动与 P95 尖刺，将 `CACHE_BYTES` 扩至 `256 MB`；`UnitSelectionOutline` 将 `begin_known`/`capture_active`/`end`/`clear` 改为读写强类型静态字段 `_active_layers`/`_active_used`/`_active_color`/`_active_width` 消除每层 6 次动态字典/属性查找。 | `scripts/core/shp_detail.gd`、`scripts/ui/unit_selection_outline.gd` | `capture_active` **−12.41%**（`n=127` 单层）；`ShpDetail.page_texture` 实机每步耗时 **−70.0%** |

---

## 二、本批严格判退还原项（记入禁区，严禁原样重做）

1. **`FogOfWar.SightBatch` 8 桶静止单位合并遮罩**：**+71.89%**（`74,506 → 128,065 us`，每桶 15 个分散单位致包围盒膨胀至整图 `200×200`，单单位移动触发整张大图重画）。
2. **`VacatedScratch.raster_vacated` 用 GDScript 三元表达式替代 `clampf`**：**+16.38%**（`27,334 → 31,812 us`，`clampf` 为单条 C++ 指令）。
3. **`FogOfWar._apply_live_masks` 用 `Image.set_data` 复用替代 `Image.create_from_data`**：**+0.28%**（无收益）。
4. **`FogOfWar.SightBatch` 用 `RefCounted` `ScoutTileObj.new()` 替代每单位 `Dictionary`**：**+7.77%**（`73,826 → 79,561 us`，移动单位每帧构造对象更贵）。
5. **`ShpDetail.draw` 增加 `if target.size == source.size:` 分支省矢量除乘**：**+4.21%**（`20,371 → 21,229 us`，分支开销高于向量除乘）。

---

## 三、回归测试与生产仓库同步校验

- **临时探针清零**：`test-proj` 中 `TMP_REMAINING=0`。
- **隔离工程 18 套官方无头回归（`reg-o176`）100% 全绿**，修复 `_FoundTrack` 引用别名后再次复跑迷雾与关联 5 套套件全绿：
  - 原 16 套：**70,357 / 70,357**（`fog_rules` 582/582、`fog_expiry_equivalence` 714/714、`fog_hold_equivalence` 300/300、`allied_abilities` 240/240 仅含既有历史 `equip_hero_cards` 1 条 stderr、`unit_neighborhood` 121/121、`garrison_indicator` 44/44、`yr_movement` **284/284** 直线坦克位移 `177.685546875` 逐位一致、`passing_traffic` 872/872、`attack_outline` 34/34、`friendly_outline` 82/82、`building_membership` 1,202/1,202、`passage_index` 65,732/65,732、`stuck_retry_fairness` 12/12、`skirmish_tactics` 62/62、`ai_base_access` 52/52、`skill_clock_edge` 24/24）；
  - `ai_dispatch_regression`：**29 / 29**；
  - `expansion_dispatch_regression`：退出码 `0`、0 报错。
- **生产仓库同步**：全部 16 个改动脚本（及上批联动纠偏的 `auto_w.gd`，共 17 个文件）经逐行核对精准同步至 `c:\Users\admin\IronTide\iron_tide`，完整保留全部生产独有逻辑（如 `fog_of_war.gd` 的 `_last_rebuild_frame`/`GM.reveal_map`、`building.gd` 的 `disk_drain_left`、`unit.gd` 的 `CMISL` 远征涂装/`tube_slot`/`pitch` 与 `DiskDrain` 静默条件），未触碰任何并行会话目录。隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn --quit-after 1`：`EXIT_CODE=0`，**`ERROR_COUNT=0`**。

---

## 四、30s 开启 Auto W 满编压测实机对账（O170 → O176v2）

### 4.1 整帧与宿主机负载分层表（全 0 脚本报错，`auto_w_disabled=false`）

| 测试场次 | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | 超预算慢帧 | 物理步 / 模拟推进 | 宿主 `otherCPU` (meas/all/pk) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| `o170-native-1.5x`（冻结基线） | 13.94 | 71.76 | 71.37 | 109.68 | 141.44 | 162.9 | 398 (95.0%) | 398 / 79.66s | 13.9% / 16.9% (pk 29.8%) |
| `o176-native-1.5x-clean`（修雾 bug 前） | 13.96 | 71.63 | 70.30 | 106.24 | 148.08 | 226.4 | 399 (95.2%) | 399 / 79.81s | 11.7% / 11.9% (pk 24.6%) |
| **`o176v2-native-1.5x`（最终基线）** | **14.24** | **70.22** | **68.67** | **101.67** | **137.41** | **158.0** | 411 (96.0%) | **409 / 81.81s** | **11.2% / 10.6% (pk 24.7%)** |
| `o170-rel-1.5x`（偏忙窗基线） | 30.90 | 32.36 | 29.48 | 62.23 | 82.13 | 140.2 | 457 (49.3%) | 449 / 89.93s | 15.1% / 16.0% (pk 30.9%) |
| `o176-rel-1.5x`（清净窗参考） | **38.97** | **25.66** | **18.55** | **54.04** | **77.97** | **116.2** | **440 (37.6%)** | 449 / 89.90s | 10.9% / 12.0% (pk 24.4%) |
| **`o176v2-rel-1.5x`（偏忙窗）** | **32.63** | **30.65** | **24.75** | 62.48 | 82.56 | 156.8 | **459 (46.9%)** | 447 / 89.45s | 17.6% / 17.6% (pk 31.9%) |
| `o170-rel-1.0x`（同载基线） | 39.41 | 25.37 | 17.87 | 53.53 | 71.27 | 120.6 | 622 (52.6%) | 449 / 60.01s | 15.1% / 16.4% (pk 30.0%) |
| `o176-rel-1.0x`（清净窗） | 42.73 | 23.40 | 16.85 | **52.79** | 74.05 | 118.7 | 643 (50.2%) | 449 / 60.04s | 11.4% / 13.1% (pk 29.8%) |
| **`o176v2-rel-1.0x`（同载最终）** | **42.84** | **23.34** | **15.40** | **53.12** | 72.17 | **113.7** | **608 (47.3%)** | **449 / 60.00s** | **15.4% / 15.0% (pk 30.2%)** |

> 注：初跑 `auto-w-after-o176-native-1.5x` 恰逢宿主机后台抢核尖峰（`otherCPU=47.5%，pk=93.8%`），所有未改参考函数均偏慢 `+31%~+38%`，已判定作废并补测干净场；`o176v2-native-1.5x` 校准基线未改参考函数波动在 `-3.2% ~ -0.7%` 内，对齐可信。

### 4.2 Native 1.5× 游戏总自耗与逐项实机落袋（`o170` → `o176v2`）

- **总游戏脚本自耗**：`49.127 → 48.345 ms/f`（**−1.59%**），`51.719 → 50.591 ms/step`（**−2.18%，净省 −1.128 ms/step**）。
- **逐项落袋核验**：
  - **O171**：`_hold_vacated_scouts` → `_hold_vacated_scouts_delta` 自耗 `716.50 → 517.90 us/c`（`0.358 → 0.267 ms/step`，**−25.4%**，含子 `1.382 → 1.295 ms/step`）；`_publish_combat_sight` `843.44 → 735.55 us/c`（`0.487 → 0.433 ms/step`，**−11.1%**）；修复 `_FoundTrack` 引用别名 Bug 后 `raster_disc` 由误飙的 `1.111` 回落至 `0.567 ms/step`、`rebuild` 含子由 `7.215` 回落至 `6.420 ms/step`（单行修复净省 `−0.795 ms/step`）。
  - **O172**：`unit.gd::_fire_shot` `362.48 → 343.32 us/c`（含子 `2.032 → 1.874 ms/step`，**−7.8%**）；`projectile.gd::setup` `13.84 → 9.14 us/c`（**−29.5%**）；`force_fire.gd::impact_candidates` `18.30 → 9.56 us/c`（**−48.4%**）；`fog_of_war.gd::_filter_transient` 调用 `26,649 → 23,790`（`0.047 → 0.041 ms/step`，**−12.3%**，扣除新增 `_on_transient_entered` `0.008 ms/step` 净含子仍降 `0.143 → 0.136 ms/step`）。
  - **O173**：`battle.gd::actor_visible_to` 调用 `55,460 → 45,107`（含子 `0.492 → 0.327 ms/step`，**−33.5%**）；`battle.gd::actor_visible_to_slot` `2.18 → 2.12 us/c`（含子 `1.327 → 1.273 ms/step`）；`allied_abilities.gd::frozen` 调用 `110,707 → 88,499`（**−24.4%**）；`building.gd::_operational_during_low_power` `0.23 → 0.12 us/c`（**−45.2%**）。
  - **O174**：`unit.gd::_sync_special_flags` 调用 `170,422 → 161,991`、`1.58 → 1.47 us/c`（`0.675 → 0.582 ms/step`，**−13.7%**，含子 **−16.7%**）；`unit.gd::_physics_process` 含子 **`31.412 → 30.079 ms/step`（净降 −1.333 ms/step / −4.2%！）**；`unit.gd::_refresh_target` `8.27 → 7.69 us/c`（**−5.9%**）。
  - **O175**：`building.gd::_process` 含子 **`6.125 → 5.759 ms/step`（净降 −0.366 ms/step / −6.0%！）**；`allied_abilities.gd::tick_actor` 调用 **`56,316 → 14,431`（直砍 −74.4%！）**、`0.178 → 0.079 ms/step`（**−55.5%**，含子 **−57.3%**）；`building.gd::_animation_draw_needed` `2.18 → 1.88 us/c`（**−13.7%**）；`building.gd::_valid_weapon_target` 含子 **−30.0%**。
  - **O176**：`shp_detail.gd::page_texture` `1,941.69 → 675.13 us/c`（`0.512 → 0.154 ms/step`，**−70.0%**，彻底消除 2ms 级驱逐抖动并跌出 Top 25），带动 `shp_detail.gd::draw` 含子 `1.614 → 1.211 ms/step`（**−25.0%**）与 `building.gd::_draw` 含子 **−9.0%**；`unit_selection_outline.gd::capture_active` `2.85 → 2.57 us/c`（**−9.5%**，含子 **−13.6%**；注：`begin_known` 略增 `+0.057 ms/step`，下轮复核精简）。

---

## 五、未验证与待续范围

- 当前所有 30s 满编压测均为无头模式 + 隔离存档；**有头全画质 1× 60 FPS（P95 ≤ 16.67 ms）与 1.5× 30 FPS（P95 ≤ 33.33 ms）** 仍待后续继续沿实测 Top 25 热点深挖后再执行正式有头验收。
- 下一步交接清单见 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O176.md](SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O176.md)。
