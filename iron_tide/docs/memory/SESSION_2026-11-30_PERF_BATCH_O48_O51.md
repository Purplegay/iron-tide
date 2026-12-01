# 开启 Auto W 主干优化第七批（O48–O51，5 项合入 / 1 项判退）

- **日期**：2026-11-30
- **验证口径**：严格开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`），隔离湖岛 6 房满编档（345 单位 / 300 建筑 / 5 AI），禁用测试进程自动存档与远征检查点；与历史关闭 Auto W 组严格分列、不混比。
- **隔离源码与生产同步**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产 `c:\Users\admin\IronTide\iron_tide` 已同步全部 5 个通过项文件；判退项 O52 已完整还原隔离且未合入生产。

## 一、本批候选同进程实战 ABBA 对拍（`o48_o52_shadow.tscn`，EXIT=0）

| 编号 | 改动内容与实际文件 | 样本规模 | 差异数 | 旧耗时 (ms) | 新耗时 (ms) | 局部净变化 | 结论 |
|---|---|---:|---:|---:|---:|---:|---|
| **O48** | `ui/shield_readout.gd::summary` 非面板建筑纯标量直算（绕过 `entries`/`protections`/`PackedStringArray`）；非面板单位免调 `protections` 数组；`entries` 对稀疏键加 `has(...)` 前置免分配默认 `{}` | 25,800 次 | **0** | 62.573 | 40.094 | **−35.9%** | 合入 |
| **O49** | `units/unit.gd` `setup()` 缓存 `_hull_weapon_mode` 整数模式并复用 `_has_turret`，`_weapon_uses_hull()` 与 `_weapon_aligned()` 免每帧调 `_mv("turret", false)` 与 `match unit_id` | 34,500 次 | **0** | 31.578 | 4.021 | **−87.3%** | 合入 |
| **O50** | `world/ai_unit_dispatch.gd` `_admit` 内联帧检查免每帧 156 次 `_begin` 空调；`_begin` 内联 `_in_combat`；`allow`/`allow_scan` 免分配默认 `{}` | 25,600 次 | **0** | 10.155 | 4.881 | **−51.9%** | 合入 |
| **O51a** | `ui/attack_target_outlines.gd::refresh` 单位遍历由全图 `world.units` 切为 `world._units_for_side(fside)` | 200 轮 | **0** | 21.161 | 11.338 | **−46.4%** | 合入 |
| **O51b** | `ui/minimap.gd::_refresh_ore_marks` 原地比对 `_ore_cell_states` 免临时数组分配；`_refresh_ore_sources` 以 `get_node_count_in_group("resource_nodes")` 短路免分配整组节点数组 | 100 轮 | **0** | 18.097 | 11.478 | **−36.6%** | 合入 |
| **O52** | *(判退)* `building.gd::_acquire_target` / `unit.gd::_refresh_target` 在 `is_in_group(group)` 之前增加 `(e is Unit or e is Building) and e.side == side` 预过滤 | 3,920 次 | 0 | 112.467 | 125.595 | **+11.7%** | **判退还原** |

## 二、同源 30 秒三场重采样对账（O47 → O51，全 0 报错、`auto_w_disabled=false`）

### 2.1 原生 1.5× 函数级实测（`auto-w-after-o47-native-1.5x` → `auto-w-after-o51-native-1.5x`）
- **运行概况**（注明宿主竞争差异）：
  - O47：0 报错，292 帧，`gp_self=62.74 ms/f`，`logic_mean=46.60 ms/step`，`steps=292`，`sim=58.42s`，宿主机 `otherCPU=22.9%`
  - O51：0 报错，249 帧，`gp_self=74.84 ms/f`，`logic_mean=53.28 ms/step`，`steps=249`，`sim=49.79s`，宿主机 `otherCPU=30.0%`（背景负载升高 +7.1pp，未改动对照 `AutoW.tick` 含子被动拉长 +16.3%，`Unit._physics_process` 含子被动拉长 +15.8%）
- **逆风下仍确证大幅下降的目标调用量与耗时**：
  - `Unit._weapon_uses_hull`：自耗 **`0.259 → 0.058 ms/f`（−77.8%）**，含子 **`0.579 → 0.058 ms/f`（−90.1%）**
  - `Unit._mv`：调用 **`339.7 → 135.5/f`（−60.1%）**，自耗 −46.7%，含子 −53.6%
  - `ShieldReadout.protections`：调用 **`77.2 → 0.0/f`（−100.0%）**
  - `ShieldReadout.entries`：调用 **`77.2 → 20.1/f`（−74.0%）**，含子 `0.491 → 0.181 ms/f`（−63.1%）
  - `ShieldReadout.summary`：含子 **`0.815 → 0.451 ms/f`（−44.7%）**；`Building.draw_hp_bar` 含子逆势下降 −9.5%
  - `AiUnitDispatch._begin`：调用 **`157.7 → 2.0/f`（−98.7%）**；`AiUnitDispatch._in_combat`：调用 **`232.0 → 0.0/f`（−100.0%）**；`_admit` 含子在 +16.3% 逆风下仍持平略降 −0.3%

### 2.2 Release 无头双档摸底（30s，`--frame-only --include-auto-w --host-cpu`，0 报错）
- **1.5× 主压力档**：**`14.47 FPS`**（O47 `13.34 FPS`），P50 `68.39 ms`，P95 **`97.67 ms`**（O47 `106.96 ms`），>33.33ms 慢帧 `414/435`（95.2%），实际物理步 **`414`**，模拟推进 **`82.80s`**，`auto_w_disabled=false`，宿主机 `otherCPU=27.6%`（O47 为 `38.9%`）
- **1.0× 档**：`14.15 FPS`（O47 `15.69 FPS`），P50 `67.84 ms`，P95 `103.34 ms`，>16.67ms 慢帧 `423/425`（99.5%），实际物理步 `409`，模拟推进 `54.55s`，`auto_w_disabled=false`，宿主机 `otherCPU=36.9%`（高于 O47 的 `30.8%`）
- **未验证范围**：宿主机外部常驻 Godot 进程导致 `otherCPU` 仍在 `27.6%–36.9%` 波动，绝对整帧不作跨轮硬比；尚未进行干净宿主全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收。

## 三、O51 后剩余核心自耗热点（下一批 O53+ 攻关方向）
1. `Unit._fire_shot`（仅 `3.0/f` 却自耗 `2.035 ms/f` / 含子 `3.333 ms/f`）：拆解发射期分配与 `Projectile.new()`/`add_child`/特效/音效。
2. `FogOfWar.rebuild` 体系（`rebuild` `1.284`、`SightBatch.rasterize` `1.067`、`_publish_combat_sight` `0.623`、`_apply_live_masks` `0.620`、`_hold_vacated_scouts` `0.602`）。
3. `Battle.actor_alive`（`3,091.9/f`, `1.445 ms/f`）、`AlliedAbilities.tick_actor` 单位侧（`443.9/f`, `1.155 ms/f`）、`Battle._draw_hp_overlay`（`self=1.291`, `inc=5.744`）。
4. `Unit._refresh_target`（`inc=4.895`, `108.2/f`）与 `Unit._physics_process`（`self=4.191`, `343.2/f`）。
