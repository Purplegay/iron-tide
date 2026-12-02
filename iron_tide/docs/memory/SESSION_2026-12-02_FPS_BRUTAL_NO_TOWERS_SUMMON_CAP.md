# 2026-12-02 · 英雄列传 FPS 最高难度（绝境）禁止建造防御塔与召唤单位上限削减 70% 记录

## 1. 需求目标与规则设计
响应玩家需求：「fps最高难度不能建造防御塔并且削减召唤单位上限70%」。

在「英雄列传」FPS/TPS 三档难度体系（一档 `standard` 标准 / 二档 `veteran` 精锐 / 三档 `brutal` 绝境）中，仅针对最高难度 **`brutal`（绝境）** 落地以下两项硬核限制（标准与精锐两档零改动）：
1. **禁止建造全部三类防御塔（`category == "tower"`）**：
   - 覆盖 `[1]` 哨戒炮（`SENTRY`）、`[2]` 防空炮（`FLAK_TOWER`）、`[3]` 磁暴线圈（`TESLA_COIL`）；
   - 有效上限归 `0`，所有入口（数字快捷键 `[1~3]`、`begin_tower_placement` / `begin_tower_placement_by_key`、`evaluate_tower_placement`、`try_build` / `try_build_by_key`、Tab/中键旋转建造盘 `confirm_build_wheel_selection`）统一拒绝，不扣战地补给、不进入 3D 选点预览、不生成防御塔，并触发字幕提醒与建造槽红闪反馈；
   - `[8]` 磁能反应炉（`category == "power"`）保持原有类别定义不误伤。
2. **削减全部 5 类召唤单位上限 70%（`summon_cap_mult = 0.30`）**：
   - 采用单一事实源 `ChroniclesCatalog.effective_buildable_max(b, diff_data, zone_data)`，对 `category == "unit"` 的全部增援单位按 `maxi(1, roundi(float(base_max) * 0.30))` 缩放（同时覆盖三/四幕的 `tank_cap_override = 4` 与 `ttnk_cap_override = 3`）：
     - `[4]` 动员兵（`ALLY_E2`）：`8 → 2`
     - `[5]` 防空步兵（`ALLY_FLAKT`）：`6 → 2`
     - `[6]` 磁暴步兵（`ALLY_SHK`）：`4 → 1`
     - `[7]` 犀牛坦克（`ALLY_HTNK`）：`2`（三/四幕 `4`）`→ 1`
     - `[9]` 磁暴坦克（`ALLY_TTNK`）：`2`（三/四幕 `3`）`→ 1`
   - 常规幕次总召唤上限 `22 → 7`（**-68.2%**），三/四幕总召唤上限 `25 → 7`（**-72.0%**），均值 **-70.1%**，且各兵种保底保留 `1` 个编额以维系红警兵种克制协同。

## 2. 实际修改入口
- [catalog.gd](../../scripts/chronicles_tps/catalog.gd)：
  - `DIFFICULTIES` 三档新增配置字段 `disable_defense_towers`（`false / false / true`）与 `summon_cap_mult`（`1.0 / 1.0 / 0.30`），同步更新 `brutal` 难度说明文案（在大厅难度选择栏自动展示）；
  - 新增静态单一事实源 `is_buildable_disabled_in_difficulty(b, diff_data)` 与 `effective_buildable_max(b, diff_data, zone_data)`。
- [stage.gd](../../scripts/chronicles_tps/stage.gd)：
  - 新增 `is_defense_towers_disabled()`、`is_buildable_disabled(b)`、`buildable_disable_reason(b)`，将 `_effective_build_max(b)` 统一委托给 `ChroniclesCatalog.effective_buildable_max()`；
  - 在 `begin_tower_placement()`、`evaluate_tower_placement()`、`try_build()` 全链路接入防御塔禁用拦截，并将原 `begin_tower_placement` / `evaluate_tower_placement` 直接读取 `b.max_active` 的写法统一改为 `_effective_build_max(b)`；
  - 在 `_update_hud_state()` 的 `build_bar` 数据项中透出 `disabled` 与 `disabled_reason`，并在绝境模式下修正准备/波次/Boss 一阶段任务提示文案避免误导玩家建塔。
- [hud.gd](../../scripts/chronicles_tps/hud.gd)：
  - 右侧建造侧边栏与 `_draw_build_pips()` 新增独立 `disabled` 态：不将 `max == 0` 强行钳位为 `1`，Cameo 图标暗红化并叠加红底白字「禁建」角标（不再误显「没钱」「缺电」「满编 0/1」），卡片文字显示「🚫 绝境禁建」与「禁建」，误按时瞬闪亮红提示，格点条改为暗红封锁条；
  - 旋转建造盘 `_draw_build_wheel()` 同步接入 `disabled` 态：禁用扇区采用暗红封锁配色 + Cameo「禁建」底条 + 子行「🚫 绝境禁建」，选中时圆心显示「防御炮塔 · 绝境禁建」「🚫 最高难度禁止建造」「绝境仅可用伞兵援助」且指针转为警示红。
- [fps_loading.gd](../../scripts/chronicles_tps/fps_loading.gd)：
  - 加载页右侧军械参数标题在 `brutal` 难度下提示「绝境禁建防御塔 · 召唤上限 -70%」。
- [chronicles_fps_brutal_limits_regression.gd](../../tests/chronicles_fps_brutal_limits_regression.gd) & [chronicles_fps_brutal_limits_regression.tscn](../../tests/chronicles_fps_brutal_limits_regression.tscn) & [chronicles_tps_regression.gd](../../tests/chronicles_tps_regression.gd)：
  - 新增独立专项回归测试场景并在全闭环回归末尾追加第 11 节断言。

## 3. 测试方法、实测证据与待验证范围
- **已无头隔离存档实测（Godot 4.7.2 控制台版，`%TEMP%\CodexIronTideValidation_*` 隔离存档）**：
  1. `res://tests/chronicles_fps_brutal_limits_regression.tscn`：**8 / 8 通过，0 失败，`EXIT=0`**（覆盖目录单一事实源、一/三/四幕上限削减计算、第一幕全路径快捷键/预览/校验/直建/轮盘禁建防御塔且不扣补给、5 类召唤单位 2/2/1/1/1 实机招满拦截、HUD 建造栏「禁建」角标与文案及上限同步、第四幕 Boss 战同样禁建与坦克覆盖上限削减至 1/1、以及 `veteran` 对照组不受影响）；
  2. `res://tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过，0 失败，`EXIT=0`**；
  3. `res://tests/chronicles_fps_build_wheel_regression.tscn`：**27 / 27 通过，0 失败，`EXIT=0`**；
  4. `res://tests/chronicles_fps_loading_and_weapon_regression.tscn`：**49 / 49 通过，0 失败，`EXIT=0`**。
  - 注：同仓并行任务导致的无关基线问题未改动：`chronicles_tps_regression.gd` 第 557 行存在并行工作流遗留的 `ChroniclesFxPool.fx_counts` 报错导致该长脚本中途中断；`chronicles_fps_power_limit_regression.tscn` 8/9（第 7 项复电开火时序受并行建造施工动画改动影响），均与本次改动无关。
- **待有头实机验证范围**：
  - 有头实机选择「绝境」难度进入第一~四幕，目检大厅难度文案、加载页提示、右侧建造侧栏与 Tab/中键旋转建造盘中防御塔「禁建」视觉观感，以及削减 70% 召唤上限后的绝境实战平衡与节奏。
