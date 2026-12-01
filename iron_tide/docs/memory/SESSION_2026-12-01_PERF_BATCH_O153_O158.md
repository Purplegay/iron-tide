# 开启 Auto W 战场主干性能优化第二十八批（`O153–O158`）工程记忆

- **日期**：2026-12-01
- **版本**：`v0.36`（以 `iron_tide/project.godot` 为准，未升版）
- **口径与边界**：尤复速度 4 基准节奏（30 规则刻/秒）、**开启 Auto W**（`--include-auto-w`，实测核验 `runtime.auto_w_disabled=false`）、隔离进程关闭自动存档、保留 15 Hz 物理目标与每渲染帧最多 1 物理步、全画质满编 3v3 规模（`end.itsave`：345 单位 / 300 建筑 / 6 AI / `yr_isleland`）。
- **逐项验收纪律**：每项先通过满编 `end.itsave` 同源 0 差异 + 同进程 ABBA 净赢验证后方合入隔离基线 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`；任何负收益子方案立刻判退还原（本批严格判退还原 3 项 FogOfWar 尝试）。

---

## 一、本批合入的 6 项独立优化（`O153–O158`）

| 编号 | 优化主题 | 改动文件 | 同源 0 差异 | 同进程 ABBA |
|---|---|---|---|---|
| **O153** | `AiUnitDispatch` 全面减负：`Unit` 新增 `_ai_exchange_at` 轻量浮点缓存（`-2.0` 哨兵兼容读档零查表）；`_begin` 改用 `_is_ally`/`_side_slot`/`_ai_exchange_at`/`lim >> 2` 与整型计数；`allow`/`allow_scan` 内联 AI 房判定；`pump` 内联强类型生存判定 | `unit.gd`、`ai_unit_dispatch.gd` | `waiting=245 admitted=128 diffs=0` | `244,282 → 185,641 us` (**−24.01%**) |
| **O154** | `Unit.receive_hit` / `_fire_shot` + `Projectile._ready` / `_explode` + `ProgressionExpansion.impact` 稀疏扩展钩子精确门控 + `_SN_LEIZHU_PROTECTORS`/`_SN_PROJECTILES_ROOT` 常量化（查实 `Unit._fire_shot` 原生 Profiler 自耗主因是 `add_child(p)` 跨 C++ 同步回调 `Projectile._ready → _explode → receive_hit` 被计入父自耗） | `unit.gd`、`projectile.gd`、`progression_expansion.gd` | `units=345 diffs=0` | `210,723 → 24,261 us` (**−88.49%**) |
| **O155** | `Battle._draw_hp_overlay` 推迟屏外 306 单位 `ally_friend_slots` 查表至粗裁之后 + `AttackCooldownIndicator.paint(u/b)` 外层 100% 等价快路门控 + `UnitStatus._fast_empty_world_status` 位掩码与 `_cached_instance_id` | `battle.gd`、`unit_status.gd`（生产保留不画世界 Buff 图标设计，仅同步 `world_icons`） | `ally_u=25 ally_b=34 diffs=0`；`units=345 diffs=0` | ACI: `58,313 → 20,113 us` (**−65.51%**)；US: `65,567 → 64,661 us` (**−1.38%**) |
| **O156** | `ShpDetail` 加载期预解析 `FrameInfo`（`lookup_info` 1 次查表替代 7 次）+ `Unit`/`Building` 直连 `_shp_detail_refs`/`_shp_detail_prev` 纹理缓存并在 `RA2Art.begin_detail_draw` 轮换（同步维护 `META_TEX` 兼容回归断言）+ 常规态内联 `draw_texture_rect_region` | `shp_detail.gd`、`ra2_art.gd`、`unit.gd`、`building.gd` | `samples=336 diffs=0` | `67,964 → 44,851 us` (**−34.01%**，复测 **−31.21%**) |
| **O157** | `Unit._weapon_target_valid` / `_weapon_domain_valid` / `_move_water_safe` / `_slide_across_bridge_layers` 位掩码（`_UF_ASW`/`_UF_STLN`/`_UF_TELE`/`_UF_STLN_OR_DNOA`）、`_has_special_weapon`、强类型生存判断、`_fire_stance_id`、`_has_powered_by` 门控与 `_SF_PROC_TOP` 门控 `FoundationTransit.ANCHOR` | `unit.gd`（生产保留 `"DISK"` 与 `world` 复用参数） | `pairs=345 diffs=0` | `159,819 → 137,526 us` (**−13.95%**) |
| **O158** | `BattleRequest.extensions_enabled()` 布尔影子 `_ext_enabled`（`rules_mode` setter 同步，消除全游戏第一高频函数的字符串比较）+ `HouseAI`/`SkirmishAI`/`SkirmishOperations` 全图 `buildings`/`units` 扫描改用 `_buildings_for_side`/`_units_for_side` 与内联强类型生存判定 + `air_state_id` 枚举 | `battle_request.gd`、`house_ai.gd`、`skirmish_ai.gd`、`skirmish_operations.gd`（生产保留 `chronicle_hero_bonus`、`YAYARD`、`YENGINEER`） | `houses=5 total_lines=56 air_checked=345 diffs=0` | `extensions_enabled`: `110,344 → 104,295 us` (**−5.48%**)；AI 扫描: `5,269,872 → 1,579,896 us` (**−70.02%**) |

---

## 二、本批严格判退还原的 3 项子方案（记入禁区，严禁重做）

1. **`FogOfWar.SightBatch.raster_disc` 拆 `if py < y0 / elif py > y1` + 合并连续同 `[left, right]` 行**：ABBA `38,136 → 52,456 us`（**+37.55%**）——GDScript 分支开销远大于 C++ 单行 `fill_rect`。
2. **`FogOfWar.VacatedScratch.raster_vacated` 用 `if/elif/else` 替换 C++ `clampf` + `range(row + left, ...)`**：ABBA `40,562 → 43,120 us`（**+6.31%**）——C++ `clampf` 远快于 GDScript 分支。
3. **`FogOfWar.SightBatch.rasterize` 8 分桶静态单位合图缓存（按 10 帧真实连续移动实测）**：ABBA `38,717 → 52,826 us`（**+36.44%**）——每 0.2s 多个桶有单位移动，且大图包围盒 `blit_rect_mask` 远慢于原版 `18×18` 小块缓存。

---

## 三、机制实证与关键查实

- **`Unit._fire_shot` Profiler 穿透**：普通 `MTNK` `add_child(p)` 仅 `11 us`，而 `E1`/`GGI`/`SHAD` 等 `Inviso` 弹道 `add_child(p)` 需 `202–466 us`，因 C++ `add_child` 同步执行 `Projectile._ready → _explode → Unit.receive_hit`，Godot Profiler 未跨 C++ 帧从父函数扣除，导致父函数表观自耗偏大。
- **`Unit.special` 满编分布**：345 单位中 88%（304/345）拥有 3 个以上键（普遍 5–14 键，多为 AI/brutal 键），因此按单键精确门控/位掩码收益显著。
- **`ShpDetail.draw_region` 实战未归零线索**：原生采样显示 `shp_detail.gd::draw_region` 仍达 `234.1/step`，同时 `unit_selection_outline.gd::capture` 高达 `164.2/f`，说明实战中选中/攻击轮廓或 `TemporalVisual._active_ids` 频繁触发，且存在直接调用 `draw_region` 的外层入口，值得下批排查。

---

## 四、回归校验、生产同步与 3 场 30s 开启 Auto W 满编压测对账

### 1. 官方无头回归与生产同步
- 隔离工程清理临时探针后 `TMP_REMAINING=0`。
- 官方无头回归（输出 `reg-o158`）：原 16 套官方无头回归 **70,357 / 70,357 全绿**（`allied_abilities_regression` stderr 中 1 条 `equip_hero_cards` 与 O152 基线完全一致，零新增脚本报错）+ 新增 `ai_dispatch_regression` **29 / 29 全绿** + `expansion_dispatch_regression` 退出码 `0`、0 报错（注：`shp_detail_regression` 第 10 行硬性要求有头渲染 `DisplayServer != "headless"`，按规范不擅自开窗；`unit_sparse_dispatch_regression` 为 2026-11-12 旧版 meta 驱动契约，已过时）。
- 全部 **13 个改动文件** 经逐 hunk diff 核对后精准同步至生产仓库 `c:\Users\admin\IronTide\iron_tide`（完整保留所有生产独有逻辑，严禁触碰并行会话目录）；隔离 `APPDATA` 无头加载生产 `res://scenes/battle.tscn --quit-after 2`：**`EXIT=0`、`STDERR_LEN=0`（0 报错）**。

### 2. 三场 30s 开启 Auto W 串行满编压测（全部 `auto_w_disabled=false`、0 报错）

| 压测目录 | 模式 | FPS | Mean / P50 / P95 / P99 (ms) | 超预算慢帧 | 物理步 / 模拟推进 | `otherCPU (meas/all)` |
|---|---|---:|---|---:|---:|---:|
| `auto-w-after-o152-rel-1.5x` | Release 1.5× (O152 基线) | 26.08 | 38.34 / 42.02 / 69.29 / 96.58 | 458/784 (58.4%) | 450 步 / 90.05s | 19.9% / 21.2% |
| `auto-w-after-o158-rel-1.5x` | **Release 1.5× (O158)** | **41.96** | **23.83** / **16.60** / **54.24** / **81.05** | **413/1260 (32.8%)** | **450 步 / 90.11s** | **7.3% / 7.7%** |
| `auto-w-after-o152-rel-1.0x` | Release 1.0× (O152 基线) | 40.81 | 24.50 / 17.31 / 52.80 / 68.12 | 632/1225 (51.6%) | 450 步 / 60.10s | 16.4% / 16.0% |
| `auto-w-after-o158-rel-1.0x` | **Release 1.0× (O158)** | **49.79** | **20.08** / **12.62** / **48.47** / 75.87 | **595/1494 (39.8%)** | **449 步 / 60.08s** | **6.9% / 7.6%** |
| `auto-w-after-o152-native-1.5x` | 原生 1.5× (O152 基线) | 14.17 | 70.55 / 71.37 / 106.94 / 137.76 | 390/426 (91.5%) | 390 步 / 78.00s | 16.7% / 17.3% |
| `auto-w-after-o158-native-1.5x` | 原生 1.5× (O158，单核降频窗) | 12.04 | 83.08 / 81.08 / 122.65 / 177.45 | 355/362 (98.1%) | 355 步 / 70.92s | 6.3% / 6.6% |

> **严谨口径说明**：
> - **Release 无头两档** 创下全程新高（1.5× 首破 40 FPS 达 `41.96 FPS` / P50 `16.60 ms` / P95 `54.24 ms`，1.0× 逼近 50 FPS 达 `49.79 FPS` / P50 `12.62 ms` / P95 `48.47 ms`），其中同时包含 O153–O158 的真实工作量削减与宿主机 `otherCPU` 降至 `6.9%–7.3%` 的安静窗口红利，不直接将整帧涨幅全部归因于单批改动。
> - **原生 1.5×** 恰逢回归后首场的单核降频窗：全部未改参考函数单次自耗普遍慢 `+12.5% ~ +37.9%`（`building.gd::_process` `3.71 → 5.11 us/c` `+37.9%`、`unit.gd::_physics_process` `10.15 → 11.61 us/c` `+14.5%`、`soak.gd::run` `+29.2%`），因而表观 `gp_self` 为 `58.016 ms/f`（`59.160 ms/step`）。但即便在 ~15–20% 单核逆风下，本批目标函数的真实工作量减量与逆势自耗下降仍全部落地验证：

### 3. 真实战场逐项落袋对账（原生 1.5×，`O152 → O158`）
- **O153**：`AiUnitDispatch._begin` 单步自耗 `0.536 → 0.463 ms/step`（**−13.6%**），单帧含子 `0.606 → 0.502 ms/f`（**−17.2%**）。
- **O154**：稀疏受击/开火/弹道钩子全线归零或 −99%——`expansion_2_drone.invulnerable` `1,239 → 0`、`expansion_2_naval.defend` `1,239 → 0`、`expansion_2_naval_fire.firing` `1,201 → 0`、`expansion_2_submarine.firing` `1,201 → 8`、`expansion_2_infiltration.attacking` `1,203 → 22`、`expansion_2_aircraft.firing` `1,201 → 9`、`expansion_2_tractor.projectile_created` `1,273 → 8`、`expansion_2_soviet.finish_projectile` `1,271 → 0`、`expansion_2_armor.finish_projectile` `1,271 → 0`、`leizhu_safety.divert` `1,239 → 0`、`progression_expansion_2.absorb` `1,239 → 0`、`expansion_talents.injured` `1,239 → 0`、`expedition/rules.{impact,defend,absorb}` `1304/1239/1239 → 46/0/0`、`tank_hero.defend` `1,239 → 12`、`electric_cards.crew_damage` `1,304 → 185`、`progression_expansion.impact` `0.012 → 0.010 ms/step`（**−18.3%**）。
- **O155**：`AttackCooldownIndicator.paint` 调用 **`26,597 → 160`（−99.4%）**、单步含子 **`0.221 → 0.024 ms/step`（−89.1%）**；`state` **`0.092 → 0.002 ms/step`（−97.8%）**；`building_state` **`14,796 → 0`（−100%）**。
- **O156**：`RA2Art.begin_detail_draw` 单次自耗逆势降 **`1.65 → 1.50 us/c`（−9.1%）**、单步自耗 `0.164 → 0.155 ms/step`。
- **O157**：`Unit._weapon_target_valid` 单帧含子逆势降 `0.363 → 0.340 ms/f`。
- **O158**：`BattleRequest.extensions_enabled`（`425,082` 次）单次自耗逆势降 **`0.06 → 0.04 us/c`（−33%）**、单步自耗 **`0.066 → 0.052 ms/step`（−21.2%）**；`Battle.actor_alive` 调用暴降 **`371,486 → 231,279`（−37.7%）**、单步自耗逆势降 **`0.305 → 0.248 ms/step`（−18.7%）**；`SkirmishAI._try_train` 单次自耗暴降 **`337.24 → 45.03 us/c`（−86.6%）**、单步自耗 **`0.035 → 0.005 ms/step`（−85.7%）**；`SkirmishOperations.tick` 单次自耗 **`195.22 → 137.54 us/c`（−29.5%）**、单步自耗 **`0.026 → 0.018 ms/step`（−30.8%）**。

---

## 五、未验证范围与后续衔接

- **待验证范围**：有头全画质正式验收（1× 持续 60 FPS / P95 ≤ 16.67 ms、1.5× 持续 30 FPS / P95 ≤ 33.33 ms）及 `shp_detail_regression` 有头截图校验（须先征得用户同意后执行）。
- **下批衔接**：详见交接快照 [SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O158.md](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O158.md)。
