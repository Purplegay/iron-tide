# 开启 Auto W 主干优化第十四批（O77–O79，3 项合入 / 0 项判退）

- **日期**：2026-11-30
- **口径**：开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`），隔离满编湖岛 6 房档（343 活单位 / 300 活建筑 / 5 AI），关闭测试进程自动存档与远征定时检查点；严格分列调用量、同进程 ABBA、原生采样自耗/含子、Release 无头摸底与宿主机 `otherCPU`。
- **生产改动入口**：
  - `iron_tide/scripts/units/unit.gd`（O77 + O79，完整保留生产独有 `disk_drain_target`、`production_exit_point`、`shoveling` 与 `BaseEscape` 常量）
  - `iron_tide/scripts/units/local_traffic.gd`（O78，完整保留生产独有 `unit.is_air and other.is_air` 放行规则）

## 1. 关键根因发现

满编档 341 个活单位的 `Unit.special` 实测分布为 `empty=3`、`only_v1=0`、`v1+v2=0`、`other=338`。原因在于 338/341 个单位的 `special` 中长期存在 5–12 个 AI/矿车记账键（`ai_campaign_role`、`brutal_watch_pos`、`ai_assembly_epoch`、`ai_wall_goal`、`ai_access_since`、`ore_bale_wait` 等），导致传统 `not s.is_empty()` 或 `s.size() == 1 and s.has("progression_v1")` 守卫命中率为 0%；而 `_physics_process` / `_recompute_bonuses` / `AlliedAbilities.tick_actor` 每帧扫描的 85+ 稀疏英雄/特效键在全图真实命中极低（`PROC_TOP=0`、`PROC_MID=12`、`PROC_POST=2`、`PROC_TAIL=34`、`ALLIED_TICK=30`、非 v1 `BONUS≈20`）。

## 2. 本批落地优化（3 项合入）

1. **O77：`Unit._special_flags` 位掩码同步引擎（`_physics_process` 四大段 + `AlliedAbilities.tick_actor` 外层门控）**
   - 在 `Unit` 中定义 7 个静态位掩码（`_SF_PROC_TOP` / `_SF_PROC_MID` / `_SF_PROC_POST` / `_SF_PROC_TAIL` / `_SF_BONUS` / `_SF_PROG_V1` / `_SF_ALLIED_TICK`）及完整 `_SPECIAL_KEY_FLAGS` 映射表。
   - 新增 `_sync_special_flags()`：空字典 0 分配直返 `0`；非空仅做 `s.keys() != _special_keys_snap` 增量重算位掩码，100% 兼容外部直接读写 `special`。
   - `_physics_process` 4 大段与 `AlliedAbilities.tick_actor`（叠加 `_is_allied_special_uid`、幻影源/视觉活跃集、超时空视觉活跃集）统一经位掩码 O(1) 门控；仅在可能修改 `special` 的分支或 `s.size() != _special_keys_snap.size()` 时重同步。
2. **O79：`Unit._tick_skills(delta, sf)` 稳态跳过 `_recompute_bonuses()`**
   - 当 `buffs.is_empty()`、未部署、无 `_has_bonus_uid_hook`、攻防速已等于基值、非玩家远征、`(sf & _SF_BONUS) == 0` 且（无 `progression_v1` 或 `v1` 不含 `move_lock`/`speed_bonus`/`afterburn`/`dive_boost`）时直接返回，跳过每帧重复属性重算；`_recompute_bonuses()` 内部同步复用位掩码剪枝。
   - **同进程 ABBA（O77+O79 满编 341 活单位，含每帧维护开销）**：`41,374 → 22,751 µs`（**−45.0%**，`diffs=0`）。
3. **O78：`LocalTraffic` 全链路优化**
   - `const BaseEscape` 去 `preload`、`passing` 空字典短路、`_congestion_blocker_ahead` / `settle_overlapping_vehicle` / `ensure_candidates` / `_can_reuse_candidates` / `apply` 改用 `unit.is_infantry` 与 `lim * lim` 去 `pow()`、`_friendly_pair_policy` 门控 `BaseEscape.active` 仅限 `ally` 地面单位、`_exact_avoidance_contacts` 标量前置与同阵营免 `BattleRequest.friendly`。
   - **同进程 ABBA（306 友方对）**：`91,570 → 66,803 µs`（**−27.0%**，`diffs=0`）。

## 3. 官方回归验证

- `passing_traffic_regression.tscn`：通过（`EXIT=0`，0 报错）。
- `allied_abilities_regression.tscn`：240 / 240 通过（`EXIT=0`）。
- `progression_expansion_regression.tscn`（929/930）与 `progression_expansion_2_regression.tscn`（1,027/1,036）：全部非零失败项为既有测试环境元数据/测试直接写 `chrono_left` 绕过历史 `_frozen_candidates` 登记所致，本批 0 新增回归与 0 脚本报错。
- 回归过程同时捕获并修复了隔离版误添生产 `unit.is_air and other.is_air` 放行导致的 `friendly_infantry_traffic_regression` 差异（隔离版严格还原基线，生产版保留原有规则）。

## 4. 30 秒开启 Auto W 满编重采样对账（O76 → O79）

> **宿主机负载说明**：本批采样期间宿主机外部负载 `otherCPU` 明显回落（Native `29.8% → 17.0%`，Release 1.5× `30.1% → 23.0%`，Release 1.0× `32.9% → 19.4%`）。因此绝对毫秒与绝对 FPS 包含「真实工作量削减 + 宿主机变安静」双重贡献，以下**严格分列确定性调用量、局部自耗/新增维护成本与 Release 摸底数据**，不将 `otherCPU` 变化当作纯代码提速。

### 4.1 原生函数剖析（1.5×，30s，`auto_w_disabled=false`，0 报错）

| 指标 | O76（`otherCPU=29.8%`） | O79（`otherCPU=17.0%`） | 变化 |
|---|---:|---:|---:|
| 有效帧数 / 物理步 / 模拟推进 | 258 / 258 / 51.64s | 316 / 315 / 62.96s | +22.5% / +22.1% |
| 玩法 GDScript 自耗 `gp_self` | 72.76 ms/f | 60.74 ms/f | −16.5%（含宿主负载回落） |
| `logic_mean` | 52.99 ms/step | 40.90 ms/step | −22.8%（含宿主负载回落） |
| 帧均耗 `frame_mean` | 116.30 ms | 95.18 ms | −18.2%（含宿主负载回落） |

**核心目标函数与新增维护开销对照（每帧口径）**：

| 函数 | 调用/帧（O76 → O79） | 自耗 ms/f（O76 → O79） | 含子 ms/f（O76 → O79） |
|---|---:|---:|---:|
| `Unit._physics_process` | 343.9 → 341.6（−0.7%） | 4.204 → 3.016（−28.3%） | 48.803 → 37.110（−24.0%） |
| `Unit._sync_special_flags`（**新增维护**） | 0.0 → 531.9 | 0.000 → +0.682 | 0.000 → +0.697 |
| `Unit._tick_skills` | 315.9 → 315.4（−0.1%） | 0.165 → 0.357（+116.0%） | 2.525 → 1.649（−34.7%） |
| `Unit._recompute_bonuses` | **318.1 → 66.2（−79.2%）** | 0.831 → 0.145（−82.5%） | 1.509 → 0.535（−64.5%） |
| `AlliedAbilities.tick_actor` | **444.0 → 159.0（−64.2%）** | 0.916 → 0.235（−74.4%） | 1.131 → 0.312（−72.4%） |
| `AlliedAbilities.infantry` | **349.7 → 93.6（−73.2%）** | 0.069 → 0.022（−68.0%） | 0.069 → 0.022（−68.0%） |
| `BaseEscape.active` | **113.9 → 2.1（−98.2%）** | 0.021 → 0.002（−89.8%） | 0.036 → 0.004（−89.3%） |
| `LocalTraffic.ensure_candidates` | **73.9 → 46.4（−37.2%）** | 0.062 → 0.036（−41.8%） | 1.327 → 0.987（−25.6%） |
| `LocalTraffic._friendly_pair_policy` | 66.1 → 73.4（+11.1%） | 0.057 → 0.048（−14.6%） | 0.239 → 0.143（−40.1%） |
| `LocalTraffic.apply` | 73.5 → 75.7（+3.0%） | 0.151 → 0.149（−1.3%） | 2.384 → 1.969（−17.4%） |
| `LocalTraffic.tick_congestion` | 46.2 → 47.6（+3.0%） | 0.141 → 0.117（−17.2%） | 0.707 → 0.518（−26.6%） |

- **维护净账**：`_sync_special_flags`（+0.697 ms/f）+ `_tick_skills` 门控自耗（+0.192 ms/f）= **+0.889 ms/f**；直接削减 `_physics_process` 自耗（−1.188 ms/f）+ `_recompute_bonuses` 含子（−0.974 ms/f）+ `AlliedAbilities.tick_actor` 含子（−0.819 ms/f）= **−2.981 ms/f**，明确正向净收益（下批可将 `_sync_special_flags` 的 531.9 次/帧重复同步继续压低并复用至 `actor_visible_to`）。

### 4.2 Release 无头 Frame-Only 摸底（30s，`auto_w_disabled=false`，0 报错）

| 档位 | 版本 | FPS | P50 | P95 | P99 | 超预算慢帧 | 物理步 / 模拟 | `otherCPU` |
|---|---|---:|---:|---:|---:|---|---:|---:|
| **1.5×** | O76 | 15.32 | 65.27 ms | 89.76 ms | 107.75 ms | >33.33ms: 438/460 (95.2%) | 434 / 86.77s | 30.1% |
| **1.5×** | **O79** | **16.65** | **61.03 ms** | **84.28 ms** | 112.22 ms | >33.33ms: 454/501 (90.6%) | **443 / 88.62s** | 23.0% |
| **1.0×** | O76 | 18.46 | 57.17 ms | 82.00 ms | 95.84 ms | >16.67ms: 537/554 (96.9%) | 446 / 59.59s | 32.9% |
| **1.0×** | **O79** | **25.08** | **43.99 ms** | **69.85 ms** | **83.32 ms** | >16.67ms: 624/753 (82.9%) | **449 / 59.86s** | 19.4% |

- **未验证范围**：尚未在干净宿主机执行有头全画质 1× 60 FPS / 1.5× 30 FPS 正式验收；距双档终极目标仍有明确差距，继续沿新热点滚动优化。
