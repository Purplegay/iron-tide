# 开启 Auto W 战场性能优化交接手册（v0.37 · O187 冻结基线 → 第三十四批 O188–O192）

- **更新日期**：2026-12-02
- **当前版本**：`v0.37`（`iron_tide/project.godot`）
- **冻结基线**：`O187`（隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产仓库 `c:\Users\admin\IronTide\iron_tide` 已双向同步，18 套官方无头回归 + 3 套桥/建筑动画专项回归全绿，生产无头加载 `battle.tscn` 0 报错）。
- **验收目标**：全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI，尤复速度 4 基准节奏、开启 Auto W、隔离进程关闭自动存档、15 Hz 物理目标、每渲染帧最多 1 物理步）下达到 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms）**。

---

## 一、O187 冻结基线参考与宿主机负载说明

> **注意**：`O187` 压测窗恰逢宿主机高竞争（`otherCPU 17.8%–22.0%`，峰值 `38.2%–47.1%`），Native 1.5× 未改参考函数普遍慢 `+6.1%~+31.2%`。下轮正式 A/B 对照须按规范在**同档、同画质、同倍速下重测 O187（A 组）**，勿把 O187 高载读数与新候选跨载硬比。

- **Native 1.5×**（`auto-w-after-o187-native-1.5x`，高载 `otherCPU=20.9%/22.0%，pk=47.1%`）：
  - `12.75 FPS` / Mean `78.40 ms` / P50 `76.28 ms` / P95 `122.38 ms` / P99 `162.47 ms` / `361` 物理步 / `72.10s` 模拟推进 / 0 报错 / `auto_w_disabled=False`。
  - `gp_self = 21,219.3 ms`（`55.403 ms/f`，`58.779 ms/step`），`diag = 518.8 ms`。
- **Release 1.5×**（`auto-w-after-o187-rel-1.5x`，高载 `otherCPU=17.8%/18.6%，pk=39.4%`）：
  - `25.79 FPS` / Mean `38.77 ms` / P50 `41.71 ms` / P95 `73.19 ms` / P99 `94.03 ms` / 慢帧 `58.2%` / `446` 步 / `89.19s` / 0 报错。
- **Release 1.0×**（`auto-w-after-o187-rel-1.0x`，高载 `otherCPU=21.1%/21.1%，pk=38.2%`）：
  - `30.92 FPS` / Mean `32.34 ms` / P50 `29.01 ms` / P95 `65.94 ms` / P99 `88.91 ms` / 慢帧 `64.4%` / `449` 步 / `59.99s` / 0 报错。
- **历史清净窗参考（O182，`otherCPU 8.2%–10.3%`，仅作参考不作当前基线）**：
  - Release 1.5× `41.07 FPS` / P50 `16.99 ms` / P95 `52.51 ms`；Release 1.0× `47.37 FPS` / P50 `14.07 ms` / P95 `48.93 ms`。

---

## 二、O187 最新热点全貌（`361` 步，高载窗采样）

### 2.1 Top 15 Per-Call Spikes（单次调用尖峰，P95/Max 罪魁祸首）

| # | 函数 | Incl/call (ms) | Self/call (ms) | Calls | Total Incl (ms) |
| :-: | :--- | ---: | ---: | ---: | ---: |
| 1 | `ra2_art.gd::_load` | **15.923** | 14.447 | 23 | 366.2 |
| 2 | `skirmish_economy.gd::placement` | **14.027** | 0.888 | 21 | 294.6 |
| 3 | `fog_of_war.gd::rebuild` | **13.895** | 2.711 | 180 | 2,501.1 |
| 4 | `bridge_damage.gd::restore`（O183 已砍 −52%） | **11.538** | 0.397 | 10 | 115.4 |
| 5 | `battle.gd::_refresh_pathing`（O183 已砍 −41%） | **7.522** | 0.482 | 13 | 97.8 |
| 6 | `house_ai.gd::_manage_base` | **7.191** | 0.007 | 144 | 1,035.5 |
| 7 | `fog_of_war.gd::_process` | **7.009** | 0.042 | 383 | 2,684.5 |
| 8 | `path_service.gd::rebuild_terrain`（O183 已砍 −43%） | **6.836** | 0.044 | 13 | 88.9 |
| 9 | `house_ai.gd::run_decisions` | **6.151** | 0.061 | 288 | 1,771.6 |
| 10 | `ra2_sfx.gd::_cached_stream` | **6.122** | 6.121 | 58 | 355.1 |
| 11 | `unit.gd::_die` | **5.146** | 0.027 | 90 | 463.1 |
| 12 | `battle.gd::_process` | **4.396** | 0.155 | 383 | 1,683.5 |
| 13 | `bridge_damage.gd::collapse_units` | **4.354** | 0.140 | 10 | 43.5 |
| 14 | `hud.gd::_refresh_production`（O184 已砍 −21%） | **3.861** | 0.006 | 64 | 247.1 |
| 15 | `hud.gd::_refresh_production_impl` | **3.820** | 0.844 | 64 | 244.5 |

### 2.2 Top 25 Gameplay Self Hotspots（总 `gp_self = 21,219.3 ms = 58.779 ms/step`）

| # | 函数 | Self (ms) | ms/step | 占比 | Calls | us/call |
| :-: | :--- | ---: | ---: | ---: | ---: | ---: |
| 1 | `unit.gd::_physics_process` | 1,367.3 | 3.788 | 6.4% | 124,235 | 11.01 |
| 2 | `unit.gd::_fire_shot`（含同步 `add_child→_ready→_explode`） | 614.3 | 1.702 | 2.9% | 1,204 | 510.18 |
| 3 | `building.gd::_process` | 528.7 | 1.465 | 2.5% | 115,073 | 4.59 |
| 4 | `fog_of_war.gd::rebuild` | 488.1 | 1.352 | 2.3% | 180 | 2,711.49 |
| 5 | `battle.gd::_draw_hp_overlay` | 452.2 | 1.253 | 2.1% | 383 | 1,180.81 |
| 6 | `battle.gd::actor_visible_to_slot` | 435.5 | 1.206 | 2.1% | 190,610 | 2.28 |
| 7 | `fog_of_war.gd::rasterize` | 406.2 | 1.125 | 1.9% | 360 | 1,128.38 |
| 8 | `unit.gd::_slide_across_bridge_layers` | 374.8 | 1.038 | 1.8% | 25,125 | 14.92 |
| 9 | `unit.gd::_refresh_target` | 356.8 | 0.988 | 1.7% | 39,886 | 8.95 |
| 10 | `ra2_sfx.gd::_cached_stream` | 355.0 | 0.983 | 1.7% | 58 | 6,121.14 |
| 11 | `ra2_art.gd::_load` | 332.3 | 0.920 | 1.6% | 23 | 14,447.17 |
| 12 | `unit.gd::_sync_special_flags` | 235.9 | 0.654 | 1.1% | 142,201 | 1.66 |
| 13 | `battle.gd::_update_depth_order` | 235.4 | 0.652 | 1.1% | 383 | 614.50 |
| 14 | `fog_of_war.gd::raster_vacated` | 233.9 | 0.648 | 1.1% | 13,519 | 17.30 |
| 15 | `minimap.gd::_draw` | 207.9 | 0.576 | 1.0% | 115 | 1,807.63 |
| 16 | `fog_of_war.gd::_publish_combat_sight` | 187.2 | 0.519 | 0.9% | 209 | 895.74 |
| 17 | `held_sight_leases.gd::expire` | 184.2 | 0.510 | 0.9% | 691 | 266.62 |
| 18 | `unit_selection_outline.gd::begin_known` | 177.3 | 0.491 | 0.8% | 34,600 | 5.12 |
| 19 | `shp_detail.gd::draw` | 173.0 | 0.479 | 0.8% | 69,345 | 2.49 |
| 20 | `unit.gd::_tick_skills` | 166.8 | 0.462 | 0.8% | 115,485 | 1.44 |
| 21 | `unit_selection_outline.gd::capture_active` | 166.8 | 0.462 | 0.8% | 59,739 | 2.79 |
| 22 | `ai_unit_dispatch.gd::_begin` | 163.9 | 0.454 | 0.8% | 744 | 220.24 |
| 23 | `fog_of_war.gd::_apply_live_masks` | 161.2 | 0.447 | 0.8% | 180 | 895.82 |
| 24 | `unit.gd::_weapon_domain_valid` | 134.5 | 0.373 | 0.6% | 41,440 | 3.25 |
| 25 | `unit.gd::_process_combat` | 127.2 | 0.352 | 0.6% | 89,656 | 1.42 |

### 2.3 Top 15 Gameplay Inclusive Hotspots

1. `unit.gd::_physics_process` — `35.256 ms/st`（self `3.788`）
2. `unit.gd::_process_combat` — `7.668 ms/st`（`_refresh_target` `4.300`，`_advance_firing` `3.287`）
3. `fog_of_war.gd::_process` — `7.436 ms/st`（`rebuild` `6.928`）
4. `unit.gd::_draw` — `6.581 ms/st`（`_draw_pose` `5.593`）
5. `building.gd::_process` — `6.544 ms/st`
6. `house_ai.gd::_process` — `5.489 ms/st`（`run_decisions` `4.908`）
7. `battle.gd::_process` — `4.663 ms/st`
8. `unit.gd::_move_toward` — `4.269 ms/st`
9. `battle.gd::_draw_hp_overlay` — `3.514 ms/st`
10. `unit.gd::_process_harvester` — `3.099 ms/st`

---

## 三、历史判退方案禁区（严禁原样重做）

### 第三十三批新增判退禁区
1. **`FogOfWar.SightBatch` 用 GDScript `PackedByteArray` 逐字节循环替代 `Image.fill_rect`**：`+163.8%`（`1,014.1 → 2,674.7 us`），C++ `Image.fill_rect` 仍快得多。
2. **`FogOfWar._sync_mask_span` 用 `_mask_rgba` 缓冲 + `mask_image.set_data()` 替代逐变更格 `set_pixel`**：`+12.62%`（整图 `202.5 KB` 拷贝重于 ~600 变更格 `set_pixel`；且注意 `set_pixel` 对 alpha 用 `int(a * 255.0)` 截断）。
3. **`BattleNeighborhood` 仅把 `Vector2i` 字典键改为打包整型键 + 额外对手字典缓存（无扁平数组）**：`+1.04%`（`Vector2i` 内联哈希不慢于 `int`；必须走 `64×64` 扁平数组镜像）。

### 既有关键禁区与架构红线
- **第三十二批判退**：`Unit._weapon_for_target` 用 `s.has_all(_special_keys_snap)`（`+27.11%`）；`ExpansionRules.talent_rank` 拆分 `is Unit / is Building`（`+17.64%`）；`ExpansionRules.temporary` 前置 `not sp.is_empty()`（`+6.18%`）；`LocalTraffic.bridge_direction` 提前 `has_any_decks()`（`+53.67%`）。
- **第三十一批判退**：`SightBatch` 8 桶合并遮罩（`+71.89%`）、`raster_vacated` 三元替换 `clampf`（`+16.38%`）、`_apply_live_masks` `set_data` 复用（`+0.28%`）、`ScoutTileObj.new()`（`+7.77%`）、`ShpDetail.draw` `size` 分支（`+4.21%`）。
- **核心回归红线**：
  - `FogOfWar._hold_vacated_scouts(scouts, remaining)` 严禁改签名；`_FoundTrack` 未脏路径严禁 `.clear()` 已移交给 `_foundation_keys` 的数组；
  - `BattleNeighborhood._relocate_traffic_at` 须用 `_traffic_membership.get(actor)` 校验归属，避免仅凭 `actor._nb_traffic_cx/cy` 早退导致多实例漏注册；
  - `local_traffic.gd` 使用 `BattleRequest._team_by_slot` 前须检查 `_team_by_slot_count != house_teams.size()`；
  - `UnitSelectionOutline.begin_known` 须保留 `vp.get_canvas_transform()` 分量比对兼容同帧变焦；
  - 严禁触碰并行会话目录：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`、`scripts/units/sparkcore_*`。

---

## 四、第三十四批（O188–O192）推荐候选清单（直击 P95 同步大尖刺 + 主干大矿）

1. **O188 · 战斗中同步磁盘/解码 I/O 大尖刺清零（`ra2_art.gd::_load` `15.92 ms/c × 23` + `ra2_sfx.gd::_cached_stream` `6.12 ms/c × 58`）**：
   - 两项合计占 `721 ms` 且单次即打穿 16.67 ms 帧预算！查清战斗中首次触发的 23 张图集（爆炸/弹头/建筑残骸/破损层）与 58 条 WAV 音效清单，研究**开战加载期/读档初始化期预热**（或按出场阵营/地图单位表批量预热），在零玩法变化下直接抹掉实战中 6–16 ms 的冷加载卡顿帧。
2. **O189 · `Unit._die`（`5.15 ms/c × 90 = 463 ms`）+ `Projectile._explode`（含子 `~1.0 s`）尖峰解剖**：
   - 先对 `Unit._die` 与 `Projectile._explode` 做逐行子调用采样，查明 `5.15 ms/c` 死前尖刺与瞬发弹爆炸的大头（是否含同步实例化死亡残骸/粒子/图集/寻路/视野释放/全图遍历），针对最贵环节逐个削峰，同时评估瞬发隐形弹（`ra2_inviso`）零节点直结快路。
3. **O190 · `HUD._apply_pending_skins` 剩余 62 次级联收口 + `hud._refresh_production_impl`（`3.82 ms/c`）二轮瘦身**：
   - O184 已消除按钮区级联，仍有 62 次 `hud._apply_pending_skins`（约 `1.4 ms/c`）来源于 `power_label` 等其他控件重复 `add_theme_color_override` 或队列图标重建，加差分守卫并进一步精简 `_refresh_production_impl` 内 844 us 自耗。
4. **O191 · `FogOfWar.rebuild`（`13.90 ms/c × 180`）+ `HeldSightLeases.expire`（`0.51 ms/st`）深层削峰**：
   - `rebuild` 仍是每 2 步一次的周期性 13 ms 尖峰源：
     - 查清 `rebuild` `2.71 ms/c` 自耗内最贵子循环（如建筑列表收集、多阵营合并、掩码行对比）；
     - 评估 `HeldSightLeases` 内部修订号快路（仅变更或外部篡改时跑全表比对，严保 `fog_expiry_equivalence_regression` 714/714）。
5. **O192 · `Unit._process_harvester`（`3.10 ms/st` 含子）+ `HouseAI._manage_base` / `SkirmishEconomy.placement`（`14.03 ms/c`）**：
   - 解剖采矿车寻矿/返矿/卸矿状态机热路径，以及 AI 基地放建筑 `14 ms/c` 尖峰的进一步早退/分帧或缓存复用。

---

## 五、本阶段里程碑总览（第二十七批 O147 → 第三十三批 O187，共 7 批 / 41 项合入）

| 批次 | 编号范围 | 版本 | 核心突破 | 代表实测里程碑（30s 开启 Auto W 满编 3v3） | 归档文档 |
| :---: | :---: | :---: | :--- | :--- | :--- |
| 27 | `O147–O152` | `v0.36` | 整型阵营槽位、状态机整型影子、StringName 常量化、Fog/Building 热路径 | Release 1.0× **首破 40 FPS（40.81）**；Native 1.5× `12.03 → 14.17 FPS` | `SESSION_2026-12-01_PERF_BATCH_O147_O152.md` |
| 28 | `O153–O158` | `v0.36` | AI 调度槽位化、稀疏受击/弹道钩子门控、ShpDetail 预解析、冷却圈快路 | Release 1.5× **首破 40 FPS（41.96）** / 1.0× **49.79 FPS**（极静窗） | `SESSION_2026-12-01_PERF_BATCH_O153_O158.md` |
| 29 | `O159–O164` | `v0.36` | 小地图矿石 O(1) 增量、ShpDetail 直绘、`actor_visible_to_slot`、低电槽位直连 | Native 1.5× 高载逆势提至 `13.55 FPS`，总自耗 **−13.48%/f** | `SESSION_2026-12-01_PERF_BATCH_O159_O164.md` |
| 30 | `O165–O170` | `v0.36` | 深度排序快路、ProgressionExpansion2 掩码、桥层无碰撞快路、血条外层门控 | Native 1.5× `13.94 FPS`（P95 `109.68 ms`）；碰撞例外调用 **−82.9%** | `SESSION_2026-12-01_PERF_BATCH_O165_O170.md` |
| 31 | `O171–O176` | `v0.36` | Fog 建筑视野原位增量、弹道去双重复制、ShpDetail 缓存扩至 256 MB | Native 1.5× `14.24 FPS`（P95 `101.67 ms`）；Release 1.0× P50 `15.40 ms` | `SESSION_2026-12-01_PERF_BATCH_O171_O176.md` |
| 32 | `O177–O182` | `v0.36` | ExpansionRules 内联、LocalTraffic 槽位化、PathService `in_water`、SkirmishEconomy、Ra2Sfx 64 MB | Native 1.5× **首破 15 FPS（15.45）/ P95 首破 100 ms（94.55 ms）/ 总自耗首破 50 ms/st（48.94）**；Release 1.5× `41.07 FPS`（P95 `52.51 ms`）/ 1.0× `47.37 FPS`（**P95 首破 50 ms 至 `48.93 ms`**） | `SESSION_2026-12-02_PERF_BATCH_O177_O182.md` |
| 33 | `O183–O187` | **`v0.37`** | 桥损重建 5 网格缓存 + 桥跨贴图复用、HUD 刷新缓存/去皮肤级联、Building `_ra2` 缓存直绘、Fog 零字典光栅、BattleNeighborhood 64×64 扁平网格 | 目标函数逆风大跌（`bridge_damage.restore −52.3%`、`_stamp_native_aligned/_refresh_water_cost −100%`、`native_bridge_art −76.7%`、`_draw_structure_layer −99.8%`、`hud._update_production_live −39.5%`、`raster_disc −91.2%`）；整帧受宿主机 `otherCPU 18%–22%` 影响待静窗复核 | `SESSION_2026-12-02_PERF_BATCH_O183_O187.md` |

---

## 六、工具、路径与新会话一键接力说明

- **工作路径与同步状态（截至交接时刻完全干净同步）**：
  - 生产仓库：`c:\Users\admin\IronTide\iron_tide`（版本 `0.37`，无临时探针，隔离无头加载 `battle.tscn` `EC=0 / ERR=0`）
  - 隔离测试工区：`c:\Users\admin\IronTide\.validation\opt-20261130-1310`（`source` 与 `test-proj\scripts` 为 Junction，`TMP_REMAINING=0`）
  - 根目录文档：`c:\Users\admin\IronTide\docs\CHANGELOG.md`、`c:\Users\admin\IronTide\README.md`（均已同步 `v0.37` 且完整保留并行会话改动）
- **可执行路径**：
  - Python 3.12：`C:\Users\admin\AppData\Local\Programs\Python\Python312\python.exe`
  - Godot 4.7.2 控制台版：`C:\Users\admin\AppData\Local\Godot\Godot_v4.7.2-stable_win64_console.exe`
- **接手纪律**：
  1. 新会话开始执行第三十四批前，若要做整帧 A/B 对照，须在当前同宿主机负载窗先重测 `O187` 作为 A 组基线（勿拿 O187 高载窗或 O182 旧窗跨载硬比）。
  2. 每项优化坚持「隔离 `slot1` 满编 0 差异 ABBA → 合入 / 负收益即判退还原 → 全量 18 套官方回归 + 相关专项回归 → 清理临时探针 → 精准同步生产仓保留独有特性并验证无头加载 0 报错 → 3 场 30s 开启 Auto W 串行压测对账 → 更新归档、`CHANGELOG.md` 与 `README.md`」。
  3. 跑回归一律使用 `Godot_v4.7.2-stable_win64_console.exe` 并为每套回归设置独立 `IRON_TIDE_REPORT_DIR`。

### 新会话可直接复制的启动口令
> 「读取 `iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O187.md`，从 `v0.37 / O187` 冻结基线继续推进第三十四批（`O188–O192`，每轮 5 项）：优先打掉 `ra2_art._load`（`15.92 ms/c`）与 `ra2_sfx._cached_stream`（`6.12 ms/c`）战斗中冷加载大尖刺，再依次推进 `Unit._die` + `Projectile._explode`、`HUD._apply_pending_skins` 剩余 62 次级联收口、`FogOfWar.rebuild` 削峰与 `Unit._process_harvester` / `SkirmishEconomy.placement`。」
