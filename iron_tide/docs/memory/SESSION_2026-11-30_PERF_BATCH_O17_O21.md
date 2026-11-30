# 2026-11-30 开启 Auto W 主干优化批次（O17–O21，5 合入 / 1 判退）

## 1. 背景与验收口径
- 按用户指示，自本批起全程在**开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`）**口径下推进主干热点优化，与此前关闭 Auto W 的系统对照严格分列、绝不混比。
- 隔离验证基线沿用 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\` 冻结源码与湖岛 6 房满编档（`end.itsave`：345 单位 / 300 建筑 / 5 AI，尤复速度 4 历史隔离档；隔离进程关闭定时自动存档与远征检查点）。
- 每项改动均先在隔离目录通过同输入实战 ABBA 零差异对拍与相关回归验证，再逐行核对生产最新代码（避让并行会话修改）后增量合入生产。

## 2. 逐项改动、验证与结论

| 编号 | 状态 | 生产入口 | 核心改动 | 隔离对拍 / 回归证据 | 原生 1.5× 重采样实测（AW3 → O21） |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **O17** | 已合入 | `scripts/ui/attack_target_outlines.gd::refresh` | 友方阵营预分桶、建筑改遍历 `_buildings_for_side(fside)`、单位前置友方阵营筛选与内联活体 | 湖岛 1.5× 50 帧 ABBA：`friends=272`，**0 差异**，`40.963 → 27.060 ms`（`-33.9%`） | `refresh` 含子 `1.265 → 0.650 ms/f`（`-48.6%`） |
| **O18a** | 已合入 | `scripts/autoload/battle_request.gd::friendly` / `is_house` | `friendly` 单次 `house_teams.get` + 提前短路；`is_house` 消除临时数组 | 19,600 次 ABBA：**0 差异**，`6.998 → 5.205 ms`（`-25.6%`） | `friendly` 调用 `3,446.3 → 2,082.9/f`（`-39.6%`），自耗 `-37.3%` |
| **O18b** | 已合入（生产已有等价守卫） | `scripts/units/unit.gd::_physics_process` | `logistics.tick(delta)` 外层增加普通地面单位快路守卫（核对生产 `unit.gd:1337` 已有带 `s_not_empty` 的等价守卫，未重复覆盖） | 10,275 次 ABBA：跳过 `83.2%`，**0 差异**，`6.765 → 4.859 ms`（`-28.2%`） | `UnitLogistics.tick` 调用 `314.3 → 55.9/f`（`-82.2%`），自耗 `-70.3%`，含子 `-42.1%` |
| **O19** | 已合入 | `scripts/world/fog_of_war.gd::_publish_combat_sight` | 消除 `units + buildings` 拼接与 500 次反射 `get("hovered")`；友方与迷雾黑区免调 `actor_visible_to`；仅可见性变化时写 `.visible`；建筑活体内联 | 40 帧 25,800 实体 ABBA：**0 差异**，`actor_visible_to` 调用 `51,600 → 4,160`（`-91.9%`），耗时 `199.677 → 111.918 ms`（`-44.0%`）；`fog_rules_regression` 与 `fog_building_memory_regression` 全过（`failed=0`） | `_publish_combat_sight` 含子 `2.749 → 1.863 ms/f`（`-32.2%`）；`Battle.actor_visible_to` 调用 `1,111.7 → 705.6/f`（`-36.5%`）、含子 `-37.8%` |
| **O20** | 已合入 | `scripts/buildings/building.gd` (`_extra_power_per_occ`, `installed_power`, `_process_building_repair`)；`scripts/world/battle.gd::_update_power` | 缓存 `_extra_power_per_occ` 免 600 次/帧跨方法调用；非发电建筑维修不触发全图 `_update_power()`；无雷珠时跳过组遍历；5 整数比较替代每帧 `sig` 格式化（初版对拍捕获 `house_ai` 含 `&"ally"` 键差异并修正） | 60 帧 18,000 次建筑遍历 ABBA：**0 差异**，`35.040 → 20.982 ms`（`-40.1%`）；`ai_power_recovery_regression` `120/120` 全过 | `_update_power` 调用 `1.9 → 1.1/f`（`-43.2%`）、含子 `0.918 → 0.245 ms/f`（`-73.3%`）；`installed_power` 调用 `593.5 → 9.1/f`（`-98.5%`）、含子 `-99.7%` |
| **O21** | 已合入 | `scripts/units/unit.gd` (`_simple_loadout`, `_weapon_for_target`, `_loadout_for_live_target`, `_weapon_domain_valid`, `_ordinary_weapon_visibility`)；`scripts/units/allied_abilities.gd::valid_weapon_target`；`scripts/units/naval_contact.gd` | 缓存 `_has_deployed_weapon` / `_simple_loadout` 走 1 行快路；消除 6 处高频临时数组；`valid_weapon_target` 前置幻影检查与空弹头规则短路；内联 `underwater_type` 与 `weapon_allows` 陆地跳过（长跑压测发现 Godot 4 `freed_obj != null` 为 `false` 导致未将已释放目标洗成 `Nil`，已同步修复隔离与生产为 `if not is_instance_valid(target): target = null`） | O21a 21,520 次 ABBA **0 差异**（`109.916 → 66.492 ms`, `-39.5%`）；O21b 14,620 次 ABBA **0 差异**（`334.092 → 262.846 ms`, `-21.3%`） | `_loadout_for_live_target` 自耗 `-49.9%` / 含子 `-34.8%`；`_weapon_for_target` 含子 `-20.8%`；`_weapon_domain_valid` 含子 `-26.7%`；`_refresh_target` 含子 `-16.1%`；`valid_weapon_target` 含子 `-35.0%`；`NavalContact.weapon_allows` 调用 `-96.3%` |
| **O22** | **判退** | 未合入（已还原隔离） | 尝试在 `Battle.actor_visible_to` 顶部做 `Unit`/`Building` 强类型解包并提前读 `global_position`/`special` | 25,800 次 ABBA 虽 0 差异但反慢 `+6.1%`（`88.598 → 94.015 ms`），因提前触发 C++ `get_global_position`；严格判退 | — |

## 3. 开启 Auto W 累计对账（同源隔离 30s 实测）

### 3.1 原生函数采样（Debug 无头 1.5×，`--include-auto-w --native-profile`，0 脚本报错）
- `auto-w-after-native-1.5x`（AW3 后） → `auto-w-after-o21-native-1.5x`（O21 后）：
  - 玩法 GDScript 总自耗：`75.54 → 63.01 ms/f`（**-12.53 ms/f，-16.6%**）
  - 物理回调均耗 `logic_mean`：`56.50 → 48.20 ms/step`（**-8.30 ms/step，-14.7%**）
  - 均帧耗时 `frame_mean`：`124.97 → 104.04 ms`（**-20.93 ms，-16.7%**）
  - 30 秒实际物理步与帧数：`241 → 289`（**+19.9%**），模拟推进 `48.12s → 57.80s`
  - `Unit._physics_process` 含子：`52.796 → 45.066 ms/f`（**-7.73 ms/f，-14.6%**）
  - `Battle.actor_alive` 调用：`7,914.1 → 6,606.6 /f`（**-16.5%**，自耗 `3.425 → 2.428 ms/f`）
  - `AutoW.tick` 含子：`0.673 → 0.593 ms/f`（**-11.9%**）

### 3.2 Release 无头双档阶段摸底（`IronTideRuntime.exe --release-template --include-auto-w --frame-only --host-cpu`）
> 注：采样期间宿主机仍有 3 个外部并行 Godot 进程常驻（`otherCPU 32.3%–35.0%`），仅作无头阶段摸底，不替代干净宿主全画质有头双档正式验收。

| 档位 | FPS | P95 | 超预算慢帧 | 实际物理步 | 模拟推进（尤复速度4隔离档） | `auto_w_disabled` | 宿主 `otherCPU` |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1.5×（主压力档） | **14.61** | **94.19 ms** | 426/439（97.0%，>33.33 ms） | 423 | 84.54 s（2.814× / 30.04s） | `false` | 35.0% |
| 1.0× | **17.19** | **86.04 ms** | 500/516（96.9%，>16.67 ms） | 444 | 59.20 s（1.972× / 30.02s） | `false` | 32.3% |

## 4. 关键技术发现与下一批主干热点
- **Godot 4 `freed` 实例陷阱**：对已 `free()` 对象，`freed_obj != null` 求值为 `false`，不能用来跳过 `if not is_instance_valid(x): x = null` 的清洗逻辑，否则后续 `x is Unit` 会触发 `Left operand of 'is' is a previously freed instance.`。
- **剩余最大主干热点（O21 后，1.5× 开 Auto W）**：
  1. `Unit._physics_process`（含子 `45.07 ms/f`）：含 `Battle.actor_alive`（`2.43 ms/f`, 6,607/f）、`Unit._refresh_target`（含子 `5.57 ms/f`）、`Unit._slide_across_bridge_layers`（含子 `1.59 ms/f`）、`Unit._recompute_bonuses`（含子 `1.25 ms/f`, 315/f）、`progression_expansion.gd::tick`（含子 `3.11 ms/f`, 340/f）与 `AlliedAbilities.tick_actor`（含子 `1.44 ms/f`, 633/f）。
  2. `Building._process`（含子 `10.41 ms/f`, 299.8/f）：含受损/离屏建筑每帧无条件 `queue_redraw()` 审查、炮塔索敌与动画层状态更新。
  3. `FogOfWar.rebuild`（含子 `9.37 ms/f`）：含 `_hold_vacated_scouts`（`1.41 ms/f`）、`SightBatch.rasterize`（`1.05 ms/f`）、`SightBatch.raster_vacated`（`0.50 ms/f`）、`_apply_live_masks`（`0.47 ms/f`）。
  4. `Battle._draw_hp_overlay`（含子 `5.47 ms/f`）与 `shp_detail.gd::draw`（含子 `1.42 ms/f`）。
