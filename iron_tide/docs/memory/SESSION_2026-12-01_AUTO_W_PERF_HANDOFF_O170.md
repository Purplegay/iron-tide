# 开启 Auto W 战场主干性能优化交接文档（O170 基线 → 第三十一批 O171–O176）

- **日期**：2026-12-01
- **当前冻结基线**：`O170`（隔离基线 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`；生产仓库 18 个改动脚本已全部精准同步）
- **终极验收目标（尤复速度 4，开启 Auto W，全画质满编 3v3，保留 15 Hz 物理与最多 1 步/渲染帧）**：
  - **1×**：持续 **60 FPS（P95 ≤ 16.67 ms）**
  - **1.5×**（主压力档）：持续 **30 FPS（P95 ≤ 33.33 ms）**

---

## 一、O170 最新冻结基线数据（30s 开启 Auto W，0 报错）

| 档位 | FPS | Mean / P50 / P95 / P99 (ms) | 慢帧 | 物理步 / 模拟 | 宿主 `otherCPU` (meas/all/pk) |
| --- | ---: | --- | ---: | --- | --- |
| `O170-native-1.5x` | **13.94** | `71.76 / 71.37 / 109.68 / 141.44` | 95.0% | `398` 步 / `79.66s` | `13.9% / 16.9% / 29.8%` |
| `O170-rel-1.5x` | **30.90** | `32.36 / 29.48 / 62.23 / 82.13` | 49.3% | `449` 步 / `89.93s` | `15.1% / 16.0% / 30.9%` |
| `O170-rel-1.0x` | **39.41** | `25.37 / 17.87 / 53.53 / 71.27` | 52.6% | `449` 步 / `60.01s` | `15.1% / 16.4% / 30.0%` |

- 原生 1.5× 游戏总自耗 `gp_self`：**`49.127 ms/f`** / **`51.719 ms/step`**（较 O164 `53.469 ms/step` 降 **−3.27%**，较 O158 `59.160 ms/step` 累计降 **−12.58%**）。
- 18 套官方无头回归（`reg-o170`）100% 全绿（原 16 套 **70,357/70,357** + `ai_dispatch_regression` **29/29** + `expansion_dispatch_regression` 0 错）。

---

## 二、O170 最新热点榜（Native 1.5× 30s 实测）

### Top 25 游戏自耗（按 `self/step` 排序）
1. `unit.gd::_physics_process`：`3.450 ms/st`（`incl 31.412 ms/st`, `328.7 c/f`, `9.97 us/c`）
2. `building.gd::_process`：`1.158 ms/st`（`incl 6.125 ms/st`, `300.9 c/f`, `3.66 us/c`）
3. `battle.gd::actor_visible_to_slot`：`1.129 ms/st`（`incl 1.327 ms/st`, `491.3 c/f`, `2.18 us/c`）
4. `unit.gd::_fire_shot`：`1.099 ms/st`（`incl 2.032 ms/st`, `2.9 c/f`, **`362.48 us/c`**）
5. `battle.gd::_draw_hp_overlay`：`1.078 ms/st`（`incl 3.111 ms/st`, `1.0 c/f`）
6. `fog_of_war.gd::rebuild`：`1.062 ms/st`（`incl 6.363 ms/st`, `0.5 c/f`, `2123.25 us/c`）
7. `unit.gd::_refresh_target`：`0.907 ms/st`（`incl 3.994 ms/st`, `104.2 c/f`, `8.27 us/c`）
8. `unit.gd::_slide_across_bridge_layers`：`0.872 ms/st`（`incl 1.102 ms/st`, `63.5 c/f`, `13.05 us/c`）
9. `unit.gd::_sync_special_flags`：`0.675 ms/st`（`incl 0.720 ms/st`, `406.7 c/f`, `1.58 us/c`）
10. `fog_of_war.gd::raster_vacated`：`0.596 ms/st`（`incl 0.612 ms/st`, `34.6 c/f`, `16.34 us/c`）
11. `battle.gd::_update_depth_order`：`0.567 ms/st`（`incl 0.691 ms/st`, `1.0 c/f`）
12. `fog_of_war.gd::rasterize`：`0.565 ms/st`（`incl 1.129 ms/st`, `0.9 c/f`, `565.33 us/c`）
13. `fog_of_war.gd::raster_disc`：`0.555 ms/st`（`incl 0.555 ms/st`, `53.9 c/f`, `9.77 us/c`）
14. `minimap.gd::_draw`：`0.539 ms/st`（`incl 0.852 ms/st`, `0.3 c/f`, `1677.43 us/c`）
15. `shp_detail.gd::page_texture`：`0.512 ms/st`（`incl 0.513 ms/st`, `0.3 c/f`, **`1941.69 us/c`**）
16. `fog_of_war.gd::_publish_combat_sight`：`0.487 ms/st`（`incl 1.373 ms/st`, `0.5 c/f`, `843.44 us/c`）
17. `unit_selection_outline.gd::capture_active`：`0.481 ms/st`（`incl 0.509 ms/st`, `160.4 c/f`, `2.85 us/c`）
18. `shp_detail.gd::draw`：`0.466 ms/st`（`incl 1.614 ms/st`, `185.9 c/f`, `2.38 us/c`）
19. `unit.gd::_tick_skills`：`0.424 ms/st`（`incl 1.247 ms/st`, `306.4 c/f`, `1.32 us/c`）
20. `held_sight_leases.gd::expire`：`0.418 ms/st`（`incl 0.627 ms/st`, `1.8 c/f`, `225.06 us/c`）
21. `fog_of_war.gd::_apply_live_masks`：`0.417 ms/st`（`incl 0.424 ms/st`, `0.5 c/f`, `833.68 us/c`）
22. `ai_unit_dispatch.gd::_begin`：`0.404 ms/st`（`incl 0.450 ms/st`, `1.9 c/f`, `196.98 us/c`）
23. `unit_selection_outline.gd::begin_known`：`0.392 ms/st`（`incl 0.580 ms/st`, `93.6 c/f`, `3.98 us/c`）
24. `fog_of_war.gd::_hold_vacated_scouts`：`0.358 ms/st`（`incl 1.382 ms/st`, `0.5 c/f`, `716.50 us/c`）
25. `unit.gd::_draw_ra2_sprite_uncached`：`0.347 ms/st`（`incl 1.989 ms/st`, `38.6 c/f`, `8.53 us/c`）

### Top 12 含子耗时（按 `incl/step`）
1. `unit.gd::_physics_process`：`31.412 ms/st`
2. `fog_of_war.gd::_process`：`6.856 ms/st`（其中 `rebuild` `6.363 ms/st`）
3. `unit.gd::_process_combat`：`6.744 ms/st`
4. `fog_of_war.gd::rebuild`：`6.363 ms/st`
5. `unit.gd::_draw`：`6.244 ms/st`
6. `building.gd::_process`：`6.125 ms/st`
7. `unit.gd::_draw_pose`：`5.366 ms/st`
8. `house_ai.gd::_process`：`5.142 ms/st`（`run_decisions` `4.616 ms/st`）
9. `battle.gd::_process`：`4.117 ms/st`
10. `unit.gd::_refresh_target`：`3.994 ms/st`
11. `unit.gd::_move_toward`：`3.698 ms/st`

---

## 三、第三十一批（O171–O176）候选清单（按 ROI 排序）

1. **O171 — `FogOfWar` 迷雾大矿（总含子 #2 `6.856 ms/st`）**：
   - **`held_sight_leases.gd::expire`（#20 `0.418 ms/st`）+ `FogOfWar._expire_held_sight()`**：前轮已实测满编 6 家 `sight_until` 约 2,800–4,331 格，20 次 `_expire_held_sight()` 耗时 `6,540 us` 中 **两两字典 `held == other` 相等比较占 `5,272 us`（80.6%）**；先比 `size()` 与轻量指纹/脏版本号（须 100% 兼容 `fog_expiry_equivalence_regression` 外部直改 `fog.sight_until.ally[63]`）。
   - **`fog_of_war.gd::raster_disc` / `raster_vacated` / `rasterize`（合计自耗 `1.716 ms/st`）**：排查按半径预计算行宽/偏移表、去循环内重复边界检查与 `Vector2i`/除法计算。
   - **`fog_of_war.gd::_hold_vacated_scouts` & `_publish_combat_sight`（合计含子 `2.755 ms/st`）**：核查空变动跳过与单位强类型字段快路。
2. **O172 — `Unit._fire_shot` 单次 `362.5 us` 深度解剖（#4 自耗 `1.099 ms/st`，含子 `2.032 ms/st`）**：
   - 仅 `2.9 c/f` 就高居全局 #4 自耗！逐行采样拆解 `add_child(p)` 同步触发的 C++ 节点入树/场景树开销、武器/弹头/音效/炮口火光查表，以及是否能预解析常用武器开火结构体或消除重复动态查表/分配。
3. **O173 — `Battle.actor_visible_to_slot`（#3 自耗 `1.129 ms/st`）自身精简 + 剩余 `actor_visible_to`（`132.4 c/f`）与 `AlliedAbilities.frozen`（`264.2 c/f`）尾矿清零**：
   - 追踪剩下 `132.4/f` `actor_visible_to` 与 `264.2/f` `frozen` 的准确调用方并接入槽位/`_frozen_candidates.is_empty()`；同时剖析 `actor_visible_to_slot` 内部每步重复运算（如隐身/探测/坐标系转换/格子索引预计算）。
4. **O174 — `Unit._physics_process`（#1 `3.450 ms/st`）与 `Unit._sync_special_flags`（#9 `0.675 ms/st`, `406.7 c/f`）+ `Unit._refresh_target`（#7 `0.907 ms/st`, `incl 3.994 ms/st`）**：
   - 沿「武器选择 → 目标合法性 → 可见性 → 开火」链路继续压缩 `_refresh_target`（`104.2 c/f`）与 `_process_combat`（`incl 6.744 ms/st`）；检查为何 `_sync_special_flags` 在 O143 变更门控后仍有 `406.7 c/f`（是否有外层无条件调用或 `special` 频繁小改动导致脏标高频失效）。
5. **O175 — `Building._process`（#2 自耗 `1.158 ms/st`, `incl 6.125 ms/st`）二轮深度削峰**：
   - 300 栋建筑每帧必走，按功能块采样其 `6.125 ms/st` 含子去向（动画更新、炮塔索敌、建造/生产进度、受损烟火/修理指示），静态常驻无炮塔满血建筑压出极短直通路径。
6. **O176 — 绘制热路径（`Unit._draw` `6.244 ms/st` / `ShpDetail.draw` + `page_texture` `0.978 ms/st` / `UnitSelectionOutline` `0.873 ms/st` / `MiniMap._draw` `0.539 ms/st`）**：
   - 查明 `shp_detail.gd::page_texture` 单次 `1,941.7 us` 为何每 3 帧触发一次（是否发生缓存抖动或重复整页重绘/上传），以及 `unit_selection_outline` `capture_active`（`160.4 c/f`）与 `begin_known`（`93.6 c/f`）对未选中非悬停常规单位是否可进一步外层门控。

---

## 四、已判退禁区汇总（严禁原样重做）

- **第三十批新增判退**：
  1. `Battle._update_depth_order` 用外部字典 `_d_epoch.get(uid)` / `_d_pos.get(uid)` 缓存静止单位（**+9.75%**，字典哈希贵于浮点投影；实例字段有效）。
  2. `ProgressionExpansion2.tick` 仅用 `s.size() > 1` 粗门控（**+5.56%**，满编单位普遍含 2–3 记账键导致门控失效；精确键位掩码有效）。
- **历次判退禁区（继承自 O146–O164，仍有效）**：
  - `FogOfWar` 把 `PackedByteArray` 改成外部字典或全量拷贝缓存；
  - `Unit._physics_process` 拆分细碎子函数增加 GDScript 调用帧开销；
  - 用降低更新频率/删特效/缩视野换成绩（严禁）；
  - 未经 `diffs=0` 满编校验直接假设优化等价。

---

## 五、关键路径与操作纪律

- **隔离基线源码**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`
- **隔离测试工程**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj`（`scripts` 为 `source\scripts` Junction；回归前务必清零临时探针 `TMP_REMAINING=0`）
- **生产仓库**：`c:\Users\admin\IronTide\iron_tide`（严禁触碰并行会话文件：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`、`scripts/units/sparkcore_*`）
- **满编探针正确读档姿势**：`get_tree().current_scene = null` → `BattleSaves.load_into_scene("slot1")` → `battle.paused = false; get_tree().paused = false` → 推进 25 物理帧后再做 ABBA 测量。
- **3 场压测严格串行**：使用 `performance_soak.py` + `--include-auto-w --host-cpu`（Native 1.5× 加 `--native-profile`，Release 1.5× / 1.0× 加 `--release-template --frame-only`），绝不并发。
