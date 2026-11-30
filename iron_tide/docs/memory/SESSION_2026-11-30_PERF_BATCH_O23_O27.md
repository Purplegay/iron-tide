# 2026-11-30 开启 Auto W 主干优化第二批（O23–O27，5 合入 / 3 判退）

## 1. 背景与验证口径
- 延续开启 Auto W（`--include-auto-w`，`auto_w_disabled=false`）主干热点优化，基线为 `O21` 冻结隔离源与湖岛 6 房满编档（345 单位 / 300 建筑 / 5 AI）。
- 每项改动先在隔离目录以同进程 ABBA 零差异对拍验证，确认局部净耗时下降且 0 差异后才逐行核对生产最新代码增量合入；无显著净收益或反慢项严格判退还原。

## 2. 逐项改动、隔离对拍与原生调用量对账

| 编号 | 状态 | 生产入口 | 核心改动 | 隔离同输入 ABBA 对拍 | 原生 1.5× 重采样（O21 → O27） |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **O23** | 已合入 | `scripts/world/battle.gd::_draw_hp_overlay` | 内联 `Unit`/`Building` 活体、零分配 4-float 屏幕粗裁（去每帧 645 次 `Rect2.grow`）、`embarked_in != null` 提前跳过、预构 `ally_friends` 免友军调 `actor_visible_to`、`only_v1` 跳过离屏特技字典查 | 45 帧 × 5 机位 × 3 缩放（29,025 实体遍历 / 756 屏内绘制）对照生产最新粗裁版：**0 差异**，`54.080 → 45.010 ms`（`-16.8%`） | `actor_alive` 调用 `-4.5%`、`actor_visible_to` 调用 `-28.8%`（注：内联后原属 `actor_alive` 的自耗并入 `_draw_hp_overlay` 本层） |
| **O24a** | **判退** | 未合入（已还原隔离） | 尝试在 `Unit._recompute_bonuses` 顶部加无 buff + `only_v1` 提前返回快路 | 30 帧 10,350 次 ABBA：0 差异但反慢 **`+22.2%`**（`85.616 → 104.606 ms`），因 AI 单位 `special` 含多键导致 `only_v1` 命中率低；严格判退 | — |
| **O24b** | 已合入 | `scripts/core/shp_detail.gd` | `manifest()` 预解包 `crop_pos`/`crop_size`/`uv_rect`；`StringName` meta 常量化；`draw()` 命中已缓存纹理免分配 `{}` 与重复 `has_meta`；`draw_region()` 前置 `is_same(Outline._active_actor, canvas)` | 4,000 次（100 采样）ABBA：**0 差异**，`26.599 → 21.655 ms`（`-18.6%`） | `UnitSelectionOutline.capture` 调用 `165.0 → 157.4/f`（`-4.6%`，其余 157 次为实际挂有友方/攻击描边的实体） |
| **O25a** | **判退** | 未合入（已还原隔离） | 尝试在 `Unit._refresh_target` 外层以 `wall_cells.is_empty()` 短路 `ai_wall_clearance.update_ai` | 30 帧 10,350 次 ABBA：0 差异，耗时 `82.408 → 82.393 ms`（`-0.0%`），因湖岛档 AI 实际建造了围墙导致 `wall_cells` 非空；严格判退 | — |
| **O25b** | 已合入 | `scripts/units/infantry_idle.gd::tick` | 重排忙碌判断先查低成本标量、局部 `special` 内联 `chrono_left`/`temporal_by` 门免 99.9% 跨脚本 `AlliedAbilities.frozen`、空态跳过无副作用 `reset(unit)` | 30 帧 10,350 次 ABBA：**0 差异**，`38.230 → 32.283 ms`（`-15.6%`） | 同步降本（受宿主负载抬升掩盖绝对 ms） |
| **O26-old** | **判退** | 未合入（已还原隔离） | 尝试在 `Building._valid_weapon_target` 增加 `ordinary_vis` 透传与 `wall_cells` 短路 | 262,410 对候选对照生产最新 S6 版：0 差异但仅 `-0.6%`（噪声范围，因绝大部分候选已被距离/领域门淘汰）；严格判退 | — |
| **O26** | 已合入 | `scripts/ui/minimap.gd::_draw` | 预构 `ally_friends`、内联建筑/单位活体、对敌方迷雾黑区免调 `actor_visible_to`、外提 `is_hollywood_mission` 与颜色常量 | 40 帧 13,000 个小地图图元 ABBA：**0 差异**，`161.687 → 84.183 ms`（`-47.9%`） | 即使宿主机慢 ~35%，`_draw` 含子仍逆势降 `1.795 → 1.561 ms/f`（`-13.0%`）；贡献 `actor_visible_to` 调用 `-28.8%` |
| **O27** | 已合入 | `scripts/world/air_relief.gd` (`eligible`, `tick`) | `eligible` 将 `RADIUS` 距离平方筛前移至最前并去临时数组；`tick` 先判 `u.side != house` 再内联活体并去 `roster.filter` 闭包 | 9,960 对 ABBA：**0 差异**，`130.059 → 83.406 ms`（`-35.9%`） | 即使宿主机慢 ~35%，`tick` 自耗逆势狂降 `0.324 → 0.089 ms/f`（`-72.4%`）、含子 `-33.6%`，`eligible` 调用 `-16.0%` / 含子 `-47.7%` |

## 3. 原生重采样与 Release 无头摸底（含宿主负载说明）
- **0 脚本报错**，`auto_w_disabled=false`。
- **关键调用量减量（不受宿主争用影响）**：
  - `Battle.actor_visible_to`：`705.6 → 502.3 /f`（再降 **-28.8%**；累计自 AW3 的 `1,111.7/f` 已降 **-54.8%**）。
  - `Battle.actor_alive`：`6,606.6 → 6,310.1 /f`（再降 **-4.5%**；累计自 AW3 的 `7,914.1/f` 已降 **-20.3%**）。
  - `AirRelief.tick` / `eligible` 与 `MiniMap._draw` 在宿主高争用下仍均呈逆势净下降。
- **宿主争用警示（不跨轮硬比绝对 ms / FPS）**：
  - 本次重采样期间宿主机外部并行 Godot 进程 CPU 争用由 O21 轮的 `32.3%–35.0%` 激增至 **`45.9%–51.6%`**，导致一字未改的 `AutoW.tick`（调用量严格持平 `38.0/f`）自耗也被动拉长 `+40.5%`。
  - 如实记录本轮受争用样本（仅作记录，不作为降速结论也不作正式验收）：
    - Release 无头 1.5×：`12.19 FPS` / P95 `140.62 ms` / 342 步 / 模拟 `68.31 s`（`otherCPU = 51.6%`）
    - Release 无头 1.0×：`14.29 FPS` / P95 `101.51 ms` / 405 步 / 模拟 `54.07 s`（`otherCPU = 45.9%`）
  - 正式整帧 FPS / P95 对照与全画质有头双档验收须待宿主机外部引擎进程退出、无高争用干扰后再执行同档 A/B。

## 4. 下一步重点
1. 清理 `unit_expansion_idle.gd::try_tick_with_state`（160/f，去 `state.keys()` 数组分配）与 `LocalTraffic.tick_congestion`（313/f，含子 `1.04 ms/f`）。
2. 深入解剖 `Battle.actor_alive`（6,310/f，占全玩法自耗约 3.8%）的剩余上游调用点（如 `skirmish_tactics` / `ai_unit_dispatch` / `Unit._refresh_target`），以及 `FogOfWar._hold_vacated_scouts` / `SightBatch.rasterize` 与 `Building._process` 内部动画/重绘大头。
