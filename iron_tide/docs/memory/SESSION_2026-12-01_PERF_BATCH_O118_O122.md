# 战场主干热点性能优化第二十二批（O118–O122，开启 Auto W 口径）

- **日期**：2026-12-01
- **基线版本**：第二十一批 `O112–O115`（尤复速度 4 基准节奏、`30` 规则刻/秒、开启 Auto W `--include-auto-w`、15 Hz 物理上限与每渲染帧最多 1 物理步，不降画质、不降频、不缩规模）
- **双向同步**：全部留存项已同步至隔离源码（`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source\`）与生产仓库（`c:\Users\admin\IronTide\iron_tide\`）；生产独有逻辑（`Building` 的 `YAGRND`/`disk_drain_left`/`_actor_power_low()`、`Battle` 的 `production_exit_stage == "ramp"`/`overpass == null`/三阵营重工 `["GAWEAP", "NAWEAP", "YAWEAP"]`、`HeldSightLeases.expire` 的 `expired_out` 签名）全部完整保留。

---

## 一、本批留存合入项（5 项，满编同进程 ABBA 全 0 差异）

1. **O118：`Building` 热路径（`_process` / `is_operational` / `_animation_draw_needed` / `_layer_visible` / `_anim_frame_for` / `_dmg_index`）**
   - **修改入口**：[building.gd](../../scripts/buildings/building.gd)
   - **核心改动**：
     - 在 `setup()` 与 `_ra2_anim` setter 中一次性预计算布尔/表标志（`_is_yapsyt`、`_has_civ_site_tick`、`_has_powers_unit`、`_has_special_anim_frame`、`_has_super_anim_two_lid`、`_has_charged_weapon`、`_is_two_frame_dmg`、`_anim_layer_base_vis: PackedByteArray`），并在共享动画层字典中预存 `layer._kind_mode` 与状态字典 `st._n` / `st._spf`。
     - `is_operational()` 先检查本地廉价标量（`_dead`/`under_construction`/`_buildup_play`/`_prism_offline`），仅在 `AlliedAbilities._frozen_candidates` 非空时才跨脚本调用 `AlliedAbilities.frozen(self)`（生产同步为 `disk_drain_left` 增设 `not special.is_empty()` 门控）。
     - `_process()` 增加 `_turret_art._recoil_elapsed >= 0.0` 外层门控（跳过全图无后坐力建筑跨对象调用）、`_is_yapsyt` / `_has_civ_site_tick` 替代 4 次建筑 ID 字符串比较、以及满血稳态建筑门控。
     - `_animation_draw_needed()` 对常规活跃/待机建筑直读 `_anim_layer_base_vis[i]` 绕过 `_layer_visible(kind)`；`_anim_frame_for()` 按 `mode == 0` 极速路径直算循环帧，消除每次调用的临时数组与字符串前缀匹配；`_dmg_index()` 用 `_is_two_frame_dmg` 消除临时 4 元素数组。
   - **满编同进程 ABBA（300 栋建筑 / 160 栋动画建筑，12 轮）**：
     - `is_operational`：`4107.0 → 3181.0 us`（**−22.55%**，0 差异）
     - `anim_key`（`_animation_draw_needed` + `_layer_visible` + `_anim_frame_for` + `_dmg_index`）：`17902.0 → 8940.0 us`（**−50.06%**，0 差异）
     - `_process` 门控段：`3265.0 → 3099.0 us`（**−5.08%**，0 差异）

2. **O119：`TankHero.tick_world` 空间查询与收割机炮塔缓存**
   - **修改入口**：[tank_hero.gd](../../scripts/units/tank_hero.gd)、[battle.gd](../../scripts/world/battle.gd)
   - **核心改动**：
     - `Battle._ensure_building_members()` 在重建阵营建筑桶时顺带缓存 `_reaper_turrets`（`R3REAPERTURRET`），供 `TankHero.tick_world` 通过 `_reaper_turrets_list()` 直取，避免每 0.25s 遍历全图 300 栋建筑。
     - `TankHero.tick_world` 将 345 单位的全员二遍扫描改为单遍 `_HERO_WATCH_MASK`（`_SF_BONUS | _SF_WEAPON_MOD` + `special.size()` 外部直写兜底）过滤：仅收集英雄与历史带光环单位，大军战场（`units.size() >= 64` 且具备 `neighborhood`）直接用 `neighborhood.nearby(hero_pos, hero_range, true)` 合并计算光环；小规模与单元测试（`< 64`）保持精确全扫，100% 兼容手工改坐标用例。
   - **满编同进程 ABBA（345 单位 / 300 建筑，12 轮）**：`20580.0 → 10607.0 us`（**−48.46%**，清空后重算 13/13 光环 0 差异）。

3. **O120：`Unit._tick_skills`、`InfantryIdle.tick` 与 `AlliedAbilities.frozen` 外层门控**
   - **修改入口**：[unit.gd](../../scripts/units/unit.gd)、[infantry_idle.gd](../../scripts/units/infantry_idle.gd)
   - **核心改动**：
     - `Unit._tick_skills()` 将 `for ab in skills:` 改为强类型 `for ab: Ability in skills:` 并前置 `if ab.cd_left > 0.0 or ab.active_left > 0.0:`，消除冷却就绪/未激活技能的跨对象 `Ability.tick` 调用；将廉价位掩码 `(flags & _SF_BONUS) == 0` 提前到 `bonuses` 字典查找与 `BattleRequest` 访问之前。
     - `Unit._physics_process()` 将本步已同步的 `sf` 透传给 `idle_pose.tick(self, delta, sf)`；`InfantryIdle.tick()` 合并 `_SF_AIR_LIFT | _SF_INF_IDLE` 为单次位掩码检查并把高频早退条件（`has_move_order`/`_deployed`/`attack_ordered`）前置。
     - `Unit._physics_process()` 两处 `AlliedAbilities.frozen(self)` 调用外提 `not AlliedAbilities._frozen_candidates.is_empty()` 门控。
   - **满编同进程 ABBA（345 活单位 / 171 步兵，12 轮）**：
     - `Unit._tick_skills`：`14488.0 → 11119.0 us`（**−23.25%**，0 差异）
     - `InfantryIdle.tick`：`4025.0 → 2999.0 us`（**−25.49%**，0 差异）
     - `AlliedAbilities.frozen` 外层门控：`1477.0 → 1161.0 us`（**−21.39%**，0 差异）

4. **O121：`HeldSightLeases` 与 `FogOfWar.rebuild` 零临时数组分配**
   - **修改入口**：[held_sight_leases.gd](../../scripts/world/held_sight_leases.gd)、[fog_of_war.gd](../../scripts/world/fog_of_war.gd)
   - **核心改动**：
     - `HeldSightLeases.record()` / `rebuild()` 消除 `deadlines.get_or_add(deadline, [])` 临时空数组分配；`expire()` 在空表时跳过 `source != shadow`，过期循环去 `deadlines.keys()` 拷贝并合并 `source.has(index)` + `source[index]` 为单次 `source.get(index)`。
     - `FogOfWar.rebuild()` 建筑循环消除 `foundations.get_or_add(team, [])` 每重建 ~300 个临时空数组分配。
   - **满编同进程 ABBA（4,588 条视野租约、618 条到期，12 轮）**：`HeldSightLeases(rebuild+expire)` `22139.0 → 21425.0 us`（**−3.23%**，0 差异）。

5. **O122：`Battle._update_depth_order` 位掩码门控与重工缓存**
   - **修改入口**：[battle.gd](../../scripts/world/battle.gd)
   - **核心改动**：
     - 复用 `u._special_flags`（带 `_special_keys_snap.size() == s.size()` 外部直写兜底）以 `Unit._SF_AIR_LIFT` 与 `Unit._SF_TRAFFIC` 门控 `para_height`/`MagnetPull.KEY`/`repair_exit_depot` 字典查询，消除常规陆军每帧 ~1,020 次冗余字典哈希查表；将 `DepthLayers` 常量外提循环，并在 `_ensure_building_members()` 同步缓存重工列表（隔离版 `_gaweap_buildings` / 生产版 `_war_factories` 覆盖 `GAWEAP`/`NAWEAP`/`YAWEAP`）。
   - **满编同进程 ABBA（345 单位，12 轮）**：`10358.0 → 9468.0 us`（**−8.59%**，0 差异）。

---

## 二、严格判退项（未合入，已完整还原）

| 候选 | 变更内容 | 同进程 ABBA 结果 | 裁决 |
| :--- | :--- | :---: | :--- |
| O121a `SightBatch.rasterize` | 将缓存 `tile` 由 3 键字典改为 4 元素 untyped Array 并预存 `Rect2i` | **+31.37%**（`10691 → 14045 us`） | 严格判退并还原（GDScript 字典属性访问快于 untyped Array 下标+强转） |
| O121b `FogOfWar._apply_live_masks` | 复用实例级 `_apply_surface` + `Image.set_data` 替代 `Image.create_from_data` | **+0.47%**（`10174 → 10222 us`） | 严格判退并还原（无净收益） |

---

## 三、回归与加载验证

- **隔离工程 14 套官方无头回归（`reg-o122`）**：共 **6,505 / 6,505 项全绿（0 失败，`EXIT=0`）**
  - 8 套核心回归（`4,304 / 4,304`）：`fog_rules_regression` (582)、`fog_expiry_equivalence_regression` (714)、`fog_hold_equivalence_regression` (300)、`allied_abilities_regression` (240)、`passing_traffic_regression` (872)、`ai_wall_clearance_regression` (104)、`wall_fire_regression` (68)、`wall_regression` (1,424)
  - 6 套本轮专项回归（`2,201 / 2,201`）：`building_animation_regression` (704)、`building_membership_regression` (1,202)、`tank_hero_regression` (79)、`infantry_idle_regression` (171)、`skill_clock_regression` (21)、`skill_clock_edge_regression` (24)
  - 注：`unit_sparse_dispatch_regression` 为隔离旧夹具中期望 `blackout` 归零保留而非 `erase` 的既有历史断言差异，与本批改动无关。
- **生产仓库无头加载校验**：带 Autoload 加载 `res://scenes/battle.tscn` 确证 **`PROD_LOAD_EXIT=0`**、零编译/运行错误。

---

## 四、30s 开启 Auto W 满编重采样与双档压测对账

### 1. 原生 1.5× 函数级对账（`auto-w-after-o122-native-1.5x` vs `auto-w-after-o115-native-1.5x`）
- 运行核验：`exit=0`、`errs=0`、`auto_w_disabled=false`、`frames: 305 → 294`、`steps: 303 → 294`、`sim: 60.52s → 58.81s`。
- **单核波动标尺校准**：本场测量窗 `otherCPU(meas)=16.6%`（O115 为 `22.3%`），但单核主线程频率/调度波动使未改标尺函数 `FogOfWar.rebuild` 单次含子偏慢 **`+8.5%`**（`17,360.7 → 18,844.0 us`），`Unit._sync_special_flags` 单次含子偏慢 `+8.3%`。在此 `+8.5%` 逆风标尺下，本批目标函数的确定性调用量削减与单次/含子实降依然极为突出：

| 函数 | 调用量/帧（O115 → O122） | 每帧含子 ms/f（O115 → O122） | 单次含子 μs（O115 → O122） |
| :--- | :---: | :---: | :---: |
| `FogOfWar.rebuild`（未改标尺） | `0.5 → 0.5`（−0.1%） | `9.278 → 10.063`（+8.5%） | `17,360.7 → 18,844.0`（+8.5%） |
| `BuildingTurretArt.advance_recoil` | `300.4 → 0.0`（**−100.0%**） | `0.056 → 0.000`（**−100.0%**） | `0.19 → 0.00`（**−100.0%**） |
| `Ability.tick` | `154.5 → 0.4`（**−99.8%**） | `0.033 → 0.000`（**−99.3%**） | — |
| `AlliedAbilities.frozen` | `1,058.8 → 240.8`（**−77.3%**） | `0.118 → 0.035`（**−70.6%**） | `0.11 → 0.14` |
| `Building._anim_frame_for` | `157.2 → 157.6`（+0.3%） | `0.407 → 0.174`（**−57.3%**） | `2.59 → 1.10`（**−57.4%**） |
| `TankHero.tick_world` | `1.0 → 1.0`（0.0%） | `0.514 → 0.297`（**−42.2%**） | `514.00 → 297.33`（**−42.2%**） |
| `Building._layer_visible` | `225.9 → 146.1`（**−35.3%**） | `0.299 → 0.259`（**−13.6%**） | `1.32 → 1.77`（余下多为特殊层） |
| `Building._animation_draw_needed` | `93.1 → 93.1`（0.0%） | `0.595 → 0.418`（**−29.8%**） | `6.39 → 4.49`（**−29.8%**） |
| `Building._dmg_index` | `124.5 → 124.1`（−0.3%） | `0.104 → 0.075`（**−27.6%**） | `0.83 → 0.61`（**−27.4%**） |
| `Building.is_operational` | `375.5 → 379.7`（+1.1%） | `0.446 → 0.402`（**−9.8%**） | `1.19 → 1.06`（**−10.9%**，跑赢标尺 ~19.4pp） |
| `Unit._tick_skills` | `315.8 → 314.5`（−0.4%） | `1.772 → 1.752`（**−1.1%**） | `5.61 → 5.57`（−0.7%，跑赢标尺 ~9.2pp） |
| `InfantryIdle.tick` | `175.8 → 177.1`（+0.7%） | `0.567 → 0.602`（+6.1%） | `3.23 → 3.40`（+5.3%，略优于标尺） |
| `Battle._update_depth_order` | `1.0 → 1.0`（0.0%） | `1.036 → 1.119`（+8.0%） | `1,035.6 → 1,118.8`（+8.0%，持平标尺） |
| `Unit._sync_special_flags`（转移校验） | `463.9 → 460.6`（**−0.7%**） | `0.791 → 0.850`（+7.5%） | `1.70 → 1.85`（+8.3%，零成本转移） |

### 2. Release 无头 Frame-Only 双档实测（`auto_w_disabled=false`，0 报错）
> 注：本轮测量窗宿主机 `otherCPU(meas)` 为 `14.5%–15.9%`，低于 O115（`23.3%`），严禁将跨宿主负载档位的绝对 FPS/P95 变化直接等同于本轮净收益；以下单列本轮实测值与实际物理步/模拟推进：

| 档位 | 目录 | 窗口 / 帧数 | FPS | P50 | P95 | P99 | 超预算慢帧 | 实际物理步 | 模拟推进 | 宿主 `otherCPU(meas/all)` |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **1.5×（主压力档）** | `auto-w-after-o122-rel-1.5x` | `30.02s / 696` | **`23.19`** | **`45.20 ms`** | **`77.73 ms`** | **`93.55 ms`** | `470 / 696 (67.5%)`（>33.33ms） | **`450` 步（满步）** | `90.05 s` | `14.5% / 15.3%` |
| **1.0×** | `auto-w-after-o122-rel-1.0x` | `30.03s / 873` | **`29.07`** | **`35.82 ms`** | `67.55 ms` | `92.07 ms` | `601 / 873 (68.8%)`（>16.67ms） | `445` 步 | `59.43 s` | `15.9% / 15.9%` |

- **验收状态**：开启 Auto W 无头 1.5× 首破 `23 FPS` 且物理步跑满 `450/450`、1.0× 达 `29.07 FPS`，但距离最终验收标准（全画质 1.5× 持续 30 FPS / P95 ≤ 33.33 ms；1.0× 持续 60 FPS / P95 ≤ 16.67 ms）仍有明显差距，干净宿主与有头全画质正式双档验收待后续批次继续收口后执行。
