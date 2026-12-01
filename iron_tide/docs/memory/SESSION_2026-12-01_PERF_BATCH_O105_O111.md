# 开启 Auto W 主干优化第二十批（O105–O111，6 项合入 / 3 项子候选判退）

> 日期：2026-12-01  
> 基准与隔离环境：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\`（对比基线 `O104-clean`，统一开启 Auto W `--include-auto-w`，核验 `auto_w_disabled=false`；测试进程关闭普通对局自动存档与远征定时检查点）  
> 测试档：6 房湖岛满编基准档（343 活单位 / 300 活建筑 / 5 AI，尤复速度 4 基准节奏）  
> 生产仓库同步状态：已精准无损同步至 `c:\Users\admin\IronTide\iron_tide\`（完整保留生产版 `allied_abilities.gd` 远征护送心控拦截、`unit.gd` `EXP1_UNITS` / `known_world` / `draw_readout(..., shield.protected)`、`building.gd` `draw_readout(..., shield.protected)`、`battle.gd` `production_exit_stage == "ramp"` 及三厂屋顶升空排序，未触碰 `scripts/warzone/` / `scripts/chronicles_tps/` / `assets/ra2/`，带 Autoload 加载 `scenes/battle.tscn` `EXIT=0`）

---

## 1. 本批合入与判退清单

### 1.1 已合入（6 项，全部同源 0 差异，`Unit._sync_special_flags` 调用净降 −0.5%）

1. **O105：武器选择 → 目标合法性 → 可见性主干全链路优化**
   - 改动文件：`scripts/autoload/game_data.gd`、`scripts/units/unit.gd`、`scripts/units/allied_abilities.gd`、`scripts/world/battle.gd`
   - 机制：
     - `GameData` 为 `projectile_combat_rule` / `projectile_blocks_ground` / `warhead_combat_rule` / `weapon_combat_rule` 增加空串早退与原键大小写命中缓存，免高频 `.to_lower()` 分配，并新增 `warhead_special_flags(id)` 位掩码直判心控/超时空弹头（99%+ 常规弹头单次 `int == 0` 跳过全部字段查表）。
     - `Unit` 新增只读位掩码 `_SF_CONCEAL := 1 << 18`（覆盖 `contact_reporters`、`echo_cloaked`、`disguise`、`progression_v2`、`commando_hero_v2`）及静态缓存 `_is_mirage_id`、`_blocks_land_targeting`、`_allied_weapon_flags`（1=Ra3Mirage, 2=NON_COMBAT, 4=ANTI_INFANTRY, 8=HEAD_GAMES）、`_immune_psionics`/`_immune_radiation`/`_has_warhead_immunity`；`_ordinary_weapon_visibility()` 改用只读位掩码短路，`_weapon_domain_valid()` 改用 `_blocks_land_targeting`、内联 `house_teams`、直读 `_combat_world` 并按 `_has_warhead_immunity`/`is_wall_type` 跳过 95%+ 无免疫单位与非围墙建筑对 `ignores_warhead()` 的调用。
     - `AlliedAbilities.valid_weapon_target()` 改用 `unit._allied_weapon_flags` 跳过 4 次查表、用只读 `_SF_ALLIED_TICK` 守卫 `temporal_by` 并改用 `GameData.warhead_special_flags`。
     - `Battle.actor_visible_to()` 内联 `BattleRequest.house_teams` 友军判定免跨 autoload 调用 `BattleRequest.friendly`、内联 `fog.visible_cells` 数组访问免跨节点调用 `fog.is_visible_at`，并将 `progression_v1.dive_cloak` 推迟至迷雾通过（或 `tracking`/`buoy` 早退前）检查，黑雾外目标免查 `progression_v1`。
   - 满编同进程 ABBA：
     - `Battle.actor_visible_to`（640 活实体 × 6 阵营）：`53,757 → 35,958 µs`（**−33.1%**，`diffs = 0`）
     - `Unit._weapon_domain_valid`（1,786 实战对手对）：`200,165 → 166,119 µs`（**−17.0%**，`diffs = 0`）
     - `AlliedAbilities.valid_weapon_target`（1,786 实战对手对）：`47,306 → 40,112 µs`（**−15.2%**，`diffs = 0`）

2. **O106：`Unit._physics_process` 内联 `motion_pose.capture` + `_tick_skills` `bonuses` 直查**
   - 改动文件：`scripts/units/unit.gd`
   - 机制：将 `Unit._physics_process` 每帧 346 次调用的 `motion_pose.capture(self)` 内联为 4 行属性赋值，并将 `_tick_skills` 稳态检查中的 `bonuses.get("attack_bonus", -1.0)` / `bonuses.get("defense_bonus", -1.0)` 改为下标直读。
   - 满编同进程 ABBA（317 活单位）：`motion_pose` 内联 `8,925 → 7,595 µs`（**−14.9%**，完全等价）。

3. **O107：`Unit._slide_across_bridge_layers` / `_traffic_collision_exceptions` / `_move_water_safe` / `_domain_ok` 优化**
   - 改动文件：`scripts/units/unit.gd`
   - 机制：新增 `_SF_TRAFFIC := 1 << 19`（覆盖 `BaseEscape.KEY`、`hollywood_on_deck`、`repair_exit_depot`）与共享只读空数组 `_EMPTY_EXCEPTIONS`；`_traffic_collision_exceptions` 对常规移动单位前置 `side == "ally" and not is_air and not is_naval` 跳过 `FoundationTransit.enabled`、用只读位掩码守卫 `drone_exit`/`base_escape`/`self_on_deck` 并将无碰 `test_move` 早退提前至数组分配之前（零数组分配）；`_slide_across_bridge_layers` 改用已缓存 `_is_crusher`、内联 overpass 判空、只读 `_SF_PROC_TOP` 守卫 `ANCHOR`；`_move_water_safe` 复用 `step` 并用只读 `_SF_PROC_MID` 守卫 `academy_hero`；`_domain_ok` 直读 `_combat_world`。
   - 满编同进程 ABBA（317 单位物理帧实测）：`_traffic_collision_exceptions` `39,526 → 36,327 µs`（**−8.1%**，`diffs = 0`）；`_domain_ok` `4,226 → 2,941 µs`（**−30.4%**，`diffs = 0`）。

4. **O109：`Building.hp_bar_rect()` 缓存 + `Battle._draw_hp_overlay` 标量投影与 `known_rect` 透传 + `_update_depth_order` 强类型**
   - 改动文件：`scripts/buildings/building.gd`、`scripts/units/unit.gd`、`scripts/world/battle.gd`
   - 机制：`Building.hp_bar_rect()` 按 `_body_damage_frame()` / `_ra2` 引用 / `radius` 缓存 `Rect2`；`Battle._draw_hp_overlay` 展开 2D 仿射标量计算并将裁切算出的 `u_bar`/`b_bar` 经可选参数 `known_rect` 透传给 `Unit.draw_hp_bar`/`Building.draw_hp_bar` 消除第二次 `hp_bar_rect()` 调用；`Battle._update_depth_order` 改强类型 `var u: Unit`、预提 `proj_bias` 并以 `deck != null and is_instance_valid(deck)` 跳过空对象校验。
   - 满编同进程 ABBA：`Building.hp_bar_rect`（300 建筑）`3,836 → 2,540 µs`（**−33.8%**，`diffs = 0`），视口裁切 `c_diffs = 0`。

5. **O110：`FogOfWar._publish_combat_sight` 黑雾内外双短路**
   - 改动文件：`scripts/world/fog_of_war.gd`
   - 机制：黑雾内单位改用只读 `Unit._SF_VISIBLE` 守卫、建筑增加单键 `brutal_shield`/`progression_v1` 守卫；视野内（`in_fog == false` / `cell_vis == true`）在 `Ra3Mirage._source_ids.is_empty()` 且非潜艇且无可见性特殊键（或建筑空/单键 `brutal_shield`）时直接确定 `new_vis = true`，免二次跨节点调 `battle.actor_visible_to`。
   - 满编同进程 ABBA（643 实体，在 O105 已降 −33.1% 之后叠加）：`35,548 → 33,648 µs`（**−5.3%**，`diffs = 0`，`real_diffs = 0`）。

6. **O111：`FogOfWar._unit_vision_radius` 静态标志与只读位掩码短路（零 `_sync_special_flags` 调用）**
   - 改动文件：`scripts/units/unit.gd`、`scripts/world/fog_of_war.gd`
   - 机制：`Unit` 静态缓存 `_has_sensor_cells`（`NavalContact.SENSOR_CELLS.has(unit_id)`）与 `_is_plain_aa_vision`；`_unit_vision_radius` 用只读 `_SF_FOG_REBUILD` / `_SF_WEAPON_MOD` / `_SF_BONUS` 守卫替代多次字典查表，并对 `_simple_loadout` 普通单位直接查 `weapon` / `_ra2_weapon_override` 免调 `_active_weapon()`（不调用 `_sync_special_flags()`，彻底避开旧 O92a 反慢坑点）。
   - 满编同进程 ABBA（320 活单位）：`56,895 → 52,380 µs`（**−7.9%**，`diffs = 0`）。

### 1.2 已判退（3 项，均未合入 / 已完整还原）

- **O106-sk / O106-aa**：`Unit._physics_process` 外层重复判定跳过 `_tick_skills`（满编 52.1% 单位因自带 Q 技能未跳过导致双倍判定反慢 **`+20.8%`**）与 `AlliedAbilities.tick_actor` 门控提前调 `get_instance_id()`（满编无幻影源时反慢 **`+27.6%`**），均严格判退还原。
- **O108**：`UnitSelectionOutline` `begin/capture/end` 帧级宽度缓存与静态字段拆分（对称 4-call ABBA：v1 **`+3.1%`**、v2 极简版 **`+1.3%`**，无净收益），严格判退并完整还原 `unit_selection_outline.gd` / `unit.gd` / `building.gd`。
- **O109-depth-sf**：`Battle._update_depth_order` 额外加 `s_sync` / `_special_keys_snap.size()` 校验反慢 **`+1.8%`**，已剔除，仅保留强类型 + `deck != null` + `proj_bias`。

---

## 2. 回归验证结果

- 隔离工程 `test-proj/`（`IRON_TIDE_REPORT_DIR=...\reg-o111`）**8 套核心官方无头回归全绿（0 失败、全部 `EXIT=0`）**：
  - `fog_rules_regression`：`300/300`（`failed=0`）
  - `fog_expiry_equivalence_regression`：`714/714`（`failed=0`）
  - `fog_hold_equivalence_regression`：`300/300`（`failed=0`）
  - `allied_abilities_regression`：`240/240`（`failed=0`）
  - `passing_traffic_regression`：`872/872`（`failed=0`）
  - `ai_wall_clearance_regression`：`104/104`（`failed=0`）
  - `wall_fire_regression`：`68/68`（`failed=0`）
  - `wall_regression`：`1,424/1,424`（`failed=0`）
- 生产仓库带 Autoload 无头加载 `res://scenes/battle.tscn`：`PROD_LOAD_EXIT=0`（0 解析错误、0 编译错误）。
- 三场 30s `O111` 满编重采样均 **0 脚本错误、0 运行报错、`auto_w_disabled=false`**。

---

## 3. 30 秒开启 Auto W 满编重采样对账（O104-clean → O111）

### 3.1 原生函数采样（`1.5×`，`--native-profile --include-auto-w --host-cpu`）

> 宿主负载注记：本场原生采样期间宿主机外部负载 `otherCPU` 较 `O104-clean` 进一步升高（`33.7% → 36.0%`，峰值 `63.9% → 66.8%`），未改动对照函数被动拉长约 **`+11.2% ～ +16.3%`**（`Unit._sync_special_flags` 调用 −0.5% 而自耗 +11.2%；`Building._process` 调用 −0.2% 而自耗 +16.3%）。在此逆风下，全部确定性调用量大幅实降且目标函数含子普遍逆势净降，无成本转移。

| 函数 | 调用/f（O104c → O111） | 自耗 ms/f（O104c → O111） | 含子 ms/f（O104c → O111） |
| --- | --- | --- | --- |
| `UnitMotionPose.capture` | `346.0 → 0.6` (**−99.8%**) | `0.260 → 0.000` (**−99.8%**) | `0.260 → 0.000` (**−99.8%**) |
| `GameData.unit_blocks_land_targeting` | `56.3 → 0.3` (**−99.6%**) | `0.006 → 0.000` (**−99.0%**) | `0.021 → 0.000` (**−98.7%**) |
| `Unit.ignores_warhead` | `61.6 → 3.0` (**−95.1%**) | `0.015 → 0.001` (**−91.1%**) | `0.040 → 0.001` (**−96.8%**) |
| `Building.ignores_warhead` | `21.2 → 3.7` (**−82.8%**) | `0.002 → 0.001` (**−72.1%**) | `0.002 → 0.001` (**−73.3%**) |
| `FogOfWar.is_visible_at` | `669.4 → 219.9` (**−67.2%**) | `0.352 → 0.113` (**−68.0%**) | `0.450 → 0.143` (**−68.3%**) |
| `BattleRequest.friendly` | `1,114.2 → 608.9` (**−45.4%**) | `0.198 → 0.111` (**−43.7%**) | `0.383 → 0.194` (**−49.3%**) |
| `GameData.warhead_combat_rule` | `272.3 → 224.9` (**−17.4%**) | `0.070 → 0.036` (**−49.1%**) | `0.125 → 0.070` (**−43.8%**) |
| `Unit._ordinary_weapon_visibility` | `59.2 → 60.8` (+2.7%) | `0.062 → 0.059` (**−5.6%**) | `0.120 → 0.093` (**−22.1%**) |
| `AlliedAbilities.valid_weapon_target` | `78.1 → 78.2` (+0.1%) | `0.135 → 0.152` (+12.4%) | `0.370 → 0.323` (**−12.7%**) |
| `Unit._weapon_domain_valid` | `105.5 → 107.1` (+1.6%) | `0.307 → 0.344` (+12.2%) | `1.951 → 1.812` (**−7.1%**) |
| `Battle.actor_visible_to` | `474.6 → 471.8` (−0.6%) | `0.820 → 1.351` *(含内联)* | `1.863 → 1.821` (**−2.3%**) |
| `Building.hp_bar_rect` | `115.7 → 91.7` (**−20.8%**) | `0.018 → 0.016` (**−10.7%**) | `0.033 → 0.030` (**−6.9%**) |
| `Unit.hp_bar_rect` | `72.2 → 57.1` (**−20.9%**) | `0.033 → 0.033` (−0.1%) | `0.033 → 0.033` (−0.1%) |
| `FogOfWar._publish_combat_sight` | `0.6 → 0.6` (−8.8%) | `0.635 → 0.742` (+16.9%) | `1.952 → 1.870` (**−4.2%**) |
| `FogOfWar._unit_vision_radius` | `186.9 → 176.6` (−5.6%) | `0.406 → 0.462` (+13.9%) | `0.928 → 0.910` (**−1.9%**) |
| `Unit._sync_special_flags`（成本转移核验） | `467.1 → 464.5` (**−0.5%**) | `0.802 → 0.892` (+11.2% 宿主逆风) | `0.823 → 0.916` (+11.3% 宿主逆风) |

- 本场在 `+11%～+16%` 宿主逆风下总指标：`gp_self` `65.353 → 73.818 ms/f`、`logic_mean` `46.63 → 51.37 ms/step`、`269` 步（模拟 `53.79s`），受外部抢占干扰不与低载基线硬比绝对耗时。

### 3.2 Release 无头 Frame-Only 双档记录（`O111`，0 报错，`auto_w_disabled=false`）

> 宿主负载注记：本轮 Release 双档压测期宿主机处于更高负载区（`otherCPU 43.7%–44.1%`，高于 `O104-clean` 的 `39.0%–40.0%` 约 `+4.1～+4.7pp`，且 `1.0×` 测量窗 `meas 35.2% → 43.2%` `+8.0pp` 逆风），不与低负载 `20%` 档位跨负载硬比。

- **1.5× 主压力档（预算 ≤33.33 ms）**：**`14.28 FPS`**（`432` 帧）/ 均帧 `70.04 ms` / **P50 `61.16 ms`**（较 O104c `68.51 ms` 逆风降 −10.7%）/ P95 `131.66 ms` / P99 `318.55 ms`（长尾受宿主尖峰扰动）/ 慢帧(>33.33ms) **`370/432`（`85.6%`**，较 O104c `94.2%` 回落 −8.6pp）/ `362` 步（模拟 `72.52s`），`otherCPU = 43.7%`（meas `43.1%`）。
- **1.0× 档（预算 ≤16.67 ms）**：**`18.37 FPS`**（`552` 帧，较 O104c `18.04 FPS` 逆风上升）/ 均帧 `54.44 ms` / **P50 `55.16 ms`** / P95 `97.82 ms` / P99 `130.66 ms` / 慢帧(>16.67ms) **`503/552`（`91.1%`**，较 O104c `94.1%` 回落 −3.0pp）/ `427` 步（模拟 `56.96s`），`otherCPU = 44.1%`（meas `43.2%`）。
- 尚未做干净宿主全画质有头双档（1× 60 FPS / 1.5× 30 FPS）正式验收（进入有头验收前须先征求用户同意）。
