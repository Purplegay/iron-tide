# 开启 Auto W 战场性能优化交接手册（O176 冻结基线 → 第三十二批 O177–O182）

- **更新日期**：2026-12-02
- **当前版本**：`v0.36`（`iron_tide/project.godot`）
- **冻结基线**：`O176v2`（隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产仓库 `c:\Users\admin\IronTide\iron_tide` 已双向同步完毕，18 套官方无头回归全绿，生产无头加载 0 报错）。
- **验收目标**：全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI，尤复速度 4 基准节奏、开启 Auto W、15 Hz 物理目标、每渲染帧最多 1 物理步）下达到 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms）**。

---

## 一、O176v2 冻结基线实测参考

- **Native 1.5×**（`auto-w-after-o176v2-native-1.5x`，`otherCPU=11.2%/10.6%，pk=24.7%`）：
  - `14.24 FPS` / Mean `70.22 ms` / P50 `68.67 ms` / **P95 `101.67 ms`** / P99 `137.41 ms` / Max `158.0 ms` / `409` 物理步 / `81.81s` 模拟推进 / 0 报错。
  - `gp_self = 48.345 ms/f`（**`50.591 ms/step`**），`diag = 494.5 ms`。
- **Release 1.5×**：
  - 偏忙窗（`auto-w-after-o176v2-rel-1.5x`，`otherCPU=17.6%/17.6%，pk=31.9%`）：`32.63 FPS` / Mean `30.65 ms` / P50 `24.75 ms` / P95 `62.48 ms` / `447` 步 / `89.45s` / 0 报错。
  - 清净窗参考（`auto-w-after-o176-rel-1.5x`，`otherCPU=10.9%/12.0%，pk=24.4%`）：**`38.97 FPS`** / Mean `25.66 ms` / P50 `18.55 ms` / P95 `54.04 ms` / 慢帧 `37.6%` / `449` 步 / `89.90s`。
- **Release 1.0×**（`auto-w-after-o176v2-rel-1.0x`，`otherCPU=15.4%/15.0%，pk=30.2%`）：
  - **`42.84 FPS`** / Mean `23.34 ms` / **P50 `15.40 ms`**（已进入 16.67 ms 预算内） / P95 `53.12 ms` / Max `113.7 ms` / 慢帧 `47.3%` / `449` 步 / `60.00s` / 0 报错。

---

## 二、O176v2 最新 Top 25 游戏自耗热点与 Top 15 含子热点

### 2.1 Top 25 Gameplay Self Hotspots（`409` 步，总 `gp_self = 20,691.8 ms = 50.591 ms/step`）

| # | 函数 | Self (ms) | ms/step | 占比 | Calls | us/call |
| :-: | :--- | ---: | ---: | ---: | ---: | ---: |
| 1 | `unit.gd::_physics_process` | 1,369.9 | 3.349 | 6.6% | 140,863 | 9.73 |
| 2 | `building.gd::_process` | 509.1 | 1.245 | 2.5% | 128,762 | 3.95 |
| 3 | `fog_of_war.gd::rebuild` | 487.4 | 1.192 | 2.4% | 211 | 2,310.00 |
| 4 | `battle.gd::actor_visible_to_slot` | 448.2 | 1.096 | 2.2% | 211,809 | 2.12 |
| 5 | `unit.gd::_fire_shot` | 446.3 | 1.091 | 2.2% | 1,300 | 343.32 |
| 6 | `battle.gd::_draw_hp_overlay` | 412.5 | 1.009 | 2.0% | 428 | 963.90 |
| 7 | `unit.gd::_refresh_target` | 349.4 | 0.854 | 1.7% | 45,466 | 7.69 |
| 8 | `unit.gd::_slide_across_bridge_layers` | 342.6 | 0.838 | 1.7% | 27,595 | 12.42 |
| 9 | `fog_of_war.gd::raster_vacated` | 251.7 | 0.615 | 1.2% | 15,146 | 16.62 |
| 10 | `fog_of_war.gd::rasterize` | 248.5 | 0.607 | 1.2% | 422 | 588.77 |
| 11 | `unit.gd::_sync_special_flags` | 238.1 | 0.582 | 1.2% | 161,991 | 1.47 |
| 12 | `fog_of_war.gd::raster_disc` | 231.8 | 0.567 | 1.1% | 24,249 | 9.56 |
| 13 | `battle.gd::_update_depth_order` | 228.5 | 0.559 | 1.1% | 428 | 533.86 |
| 14 | `held_sight_leases.gd::expire` | 206.6 | 0.505 | 1.0% | 852 | 242.53 |
| 15 | `minimap.gd::_draw` | 201.9 | 0.494 | 1.0% | 124 | 1,628.58 |
| 16 | `shp_detail.gd::draw` | 192.6 | 0.471 | 0.9% | 79,987 | 2.41 |
| 17 | `fog_of_war.gd::_apply_live_masks` | 188.2 | 0.460 | 0.9% | 211 | 891.81 |
| 18 | `unit_selection_outline.gd::begin_known` | 183.8 | 0.449 | 0.9% | 40,372 | 4.55 |
| 19 | `unit_selection_outline.gd::capture_active` | 178.0 | 0.435 | 0.9% | 69,207 | 2.57 |
| 20 | `fog_of_war.gd::_publish_combat_sight` | 177.3 | 0.433 | 0.9% | 241 | 735.55 |
| 21 | `unit.gd::_tick_skills` | 169.9 | 0.415 | 0.8% | 131,000 | 1.30 |
| 22 | `ai_unit_dispatch.gd::_begin` | 163.8 | 0.400 | 0.8% | 837 | 195.69 |
| 23 | `unit.gd::_weapon_domain_valid` | 139.7 | 0.342 | 0.7% | 46,621 | 3.00 |
| 24 | `unit.gd::_draw_ra2_sprite_uncached` | 136.2 | 0.333 | 0.7% | 15,845 | 8.60 |
| 25 | `unit.gd::_process_combat` | 130.1 | 0.318 | 0.6% | 101,378 | 1.28 |

### 2.2 Top 10 Gameplay Inclusive Hotspots

1. `unit.gd::_physics_process` — `30.079 ms/st`（self `3.349`）
2. `fog_of_war.gd::_process` — `6.897 ms/st`（`rebuild` `6.420`）
3. `unit.gd::_process_combat` — `6.608 ms/st`（`_refresh_target` `3.885`）
4. `unit.gd::_draw` — `6.077 ms/st`（`_draw_pose` `5.221`）
5. `building.gd::_process` — `5.759 ms/st`
6. `house_ai.gd::_process` — `5.191 ms/st`（`run_decisions` `4.674`，`_manage_base` `2.764`）
7. `battle.gd::_process` — `4.211 ms/st`
8. `unit.gd::_move_toward` — `3.671 ms/st`
9. `building.gd::_draw` — `3.223 ms/st`
10. `battle.gd::_draw_hp_overlay` — `2.978 ms/st`

---

## 三、历史判退方案禁区（严禁原样重做）

### 第三十一批新增判退禁区
1. **`FogOfWar.SightBatch` 8 桶静止单位合并遮罩**：`+71.89%`（包围盒膨胀至全图导致单单位移动重画整图）。
2. **`VacatedScratch.raster_vacated` 用 GDScript 三元替换内置 `clampf`**：`+16.38%`。
3. **`FogOfWar._apply_live_masks` 用 `Image.set_data` 复用替代 `Image.create_from_data`**：`+0.28%`。
4. **`FogOfWar.SightBatch` 用 `RefCounted` `ScoutTileObj.new()` 替代每单位 `Dictionary`**：`+7.77%`。
5. **`ShpDetail.draw` 增加 `if target.size == source.size:` 分支省矢量除乘**：`+4.21%`。

### 既有判退禁区（O147–O170 摘要）
- `Battle._update_depth_order` 外部字典缓存（`+9.75%`）；`ProgressionExpansion2.tick` 粗放 `s.size() > 1` 门控（`+5.56%`）；`FogOfWar` 跨帧全表重算/强塞多线程/字典替换 `PackedByteArray`；`Unit._physics_process` 拆分出更多小函数增加 GDScript 函数帧开销。

### 关键架构红线
- `FogOfWar._hold_vacated_scouts(scouts, remaining)` **严禁改签名或加默认参数**（`tests/fog_hold_reference.gd` 覆写了精确 2 参数版本）。
- `FogOfWar._FoundTrack` 移交给 `_foundation_keys[team]` 的数组 **严禁调用 `.clear()`**，未脏路径必须 `ft.points = EMPTY_ARR`。
- 严禁触碰并行会话目录：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`、`scripts/units/sparkcore_*`。

---

## 四、第三十二批（O177–O182）推荐候选清单

1. **O177 · `HouseAI.run_decisions` / `_manage_base`（`4.674 ms/st` 含子大矿！）**：
   - 目前排进 Top 10 含子但连续多批未深挖！剖析 `run_decisions` → `_manage_base` / `_manage_production` / `_manage_attack` / `SkirmishAI` 的真实调用链，查清每决策步重复扫描 `battle.units`/`battle.buildings`、重复构表与冗余寻路/建造位检查。
2. **O178 · `Unit._draw` / `_draw_pose` / `_draw_ra2_sprite_uncached` + `UnitSelectionOutline.begin_known`（含子 `6.077 ms/st`）**：
   - 解剖 `_draw_pose`（`5.221 ms/st`）与 `_draw_ra2_sprite_uncached`（`15,845` 次、`0.333 ms/st`）：检查哪些常规单位未命中贴图/绘制缓存；同时审计 `UnitSelectionOutline.begin_known`（O176 略增 `+0.057 ms/st`，可前置常规无轮廓单位 1 次判断早退，跳过每单位 40,372 次进栈与静态字段写入）。
3. **O179 · `HeldSightLeases.expire` + `FogOfWar.rebuild` 深度减负（`6.420 ms/st`）**：
   - `held_sight_leases.gd::expire` 升至 Top 14（`0.505 ms/st`），核查分桶时间轮/最小堆或原地 `PackedInt32Array` 替代高频 `Dictionary` 遍历与删键；同时核查 `FogOfWar.rebuild` 自耗中 `moved_old/moved_cur` 与 `_FoundTrack` 的每帧开销，及 `SightBatch.raster_disc` / `VacatedScratch.raster_vacated` 预计算圆盘行宽查表（`disc_spans[radius_key]`，免除热循环内每次 `sqrt` + `clampf` + `ceili`/`floori`！注意务必用隔离 ABBA 验证且像素逐位 0 差异）。
4. **O180 · `Unit._physics_process` + `_move_toward` / 导航移动链（`30.079 ms/st` / `_move_toward` `3.671 ms/st`）**：
   - 剖析 `_physics_process` 剩余 `3.349 ms/st` 自耗与 `_move_toward`（`3.671 ms/st`）下游热点（`PassageIndex` / 转向 / 碰撞推挤 / 地形坡速），寻找高频重复查询与无状态变化早退。
5. **O181 · `Unit._fire_shot` + `Projectile._ready/_explode` 瞬发弹零节点快路（`1.091 ms/st` 自耗 / `1.874 ms/st` 含子）**：
   - O172 实测揭示 `_fire_shot` 单次 `343 us` 中绝大部分是 `ra2_inviso` 瞬发弹先 `Projectile.new()` → `add_child(p)`（触发全场景树节点入树、信号广播与渲染注册）→ `_ready()` 当场 `_explode()` → `queue_free()`！核查对常规瞬发弹（无拖尾/无飞行阶段）能否设计同源 0 差异的无节点直结快路（需完整保留 `ForceFire`、防空/建筑/桥梁伤害、护甲/弹头、击杀与 `FogOfWar` 信号等价）。
6. **O182 · `Unit._refresh_target` + `Battle.actor_visible_to_slot` + `Battle.actor_visible_to` 剩余 45k 尾矿清零**：
   - 查出仍贡献 `45,107` 次 `Battle.actor_visible_to` 的具体上游调用点并直连槽位+`pre_cells`；同时剖析 `Unit._refresh_target`（`3.885 ms/st` 含子）和 `_weapon_domain_valid` 的下一层空间邻域过滤减量。

---

## 五、常用隔离验证命令速查

- **隔离压测脚本**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\performance_soak.py`
- **隔离探针专用 `APPDATA`**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\probe-appdata`（已放好 `battles/slot1.itsave` 与冻结 `iron_tide_meta.json`）
- **18 套官方无头回归驱动**：`C:\Users\admin\.gemini\antigravity\brain\3ef9aa0b-beb0-4d7a-a28d-4cc67f6d4607\scratch\run_reg_o176.py`（参数 `0/1/2/3` 分批或无参全跑）
- **30s 压测结果分析脚本**：`C:\Users\admin\.gemini\antigravity\brain\3ef9aa0b-beb0-4d7a-a28d-4cc67f6d4607\scratch\analyze_o176.py`
