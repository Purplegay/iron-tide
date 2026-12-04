# v1.00.24.00 · 科技树新增 GDI 空闲工程师基地内自动采泰伯利亚矿与寻路优化

2026-12-04。在驻防基地局外科技树新增永久科技「GDI 工程师自动采泰矿」（`gdi_engineer_auto_tiberium`），支持己方基地范围内的空闲 GDI 工程师每 1 秒检测空余并自动寻路拾取、运回绿/蓝泰伯利亚水晶，同时严格做好周期门控与寻路优化。

## 实际改动

1. **科技树节点与界面配置**
   - `scripts/rules/production_technology.gd`：新增 `GDI_ENGINEER_AUTO_TIBERIUM := "gdi_engineer_auto_tiberium"` 节点定义（无前置，仅扩展模式新对局生效）。
   - `data/meta.json`：在 `technologies` 中注册 `gdi_engineer_auto_tiberium` 定价（`40` 战略核心），沿用现有 `MetaProgress` 持久化、免费开关与对局快照隔离机制（RA2 经典模式自动排除）。
   - `scripts/ui/technology_tree.gd` 与 `scripts/ui/progression_icon.gd`：将节点接入 `BRANCH 02 · 防御维修与配方自动化`（绿晶主色 `#4ade80`），新增泰伯利亚绿/蓝晶簇 + 工程师扳手纯矢量图标并同步图符映射。

2. **基地内空闲工程师自动采晶与寻路优化**
   - 新增 `scripts/rules/cnc4_engineer_harvest.gd`：
     - **O(1) 门禁与 1 秒轮询**：未开扩展模式、未解锁/关闭科技、非 GDI 阵营、暂停/结束、或未满 `1.0s` 原生战斗时间时直接 O(1) 返回（仅累加单浮点 `auto_eng_acc`）。
     - **预建工程师索引**：`scripts/world/battle.gd` 在既有的 `_ensure_unit_members()` 与 `spawn_unit()` 增量路径维护 `_gdi_engineer_members` 与 `_gdi_engineers_for_side()`，零工程师时 O(1) 返回、有大军时仅遍历己方 GDI 工程师。
     - **零寻路先筛**：先确认场上存在绿/蓝泰伯利亚水晶或持晶单位，再筛选真正空闲的工程师（排除移动、攻击、巡逻、坚守 `hold_position`、队列指令、建筑/残骸交互、刚出厂驶出、晕眩/冻结及正在发射维修光束 `healed_recently` 的工程师），均存在时才构建己方基地 `Rect2` 覆盖盒（严格限定 `b.side == "ally"` 的己方 `provides_range` 建筑与己方移动爬行者 `mobile_construction_yards`，与 `BuildRangePreview` 选中基地口径一致，不含盟友、不含 `base_normal=false` 的自动采集站）。
     - **双向基地范围约束**：工程师自身位置与目标水晶位置均须落在己方基地范围内，且水晶须已探索（`position_explored_by`），防止拉走基地外前线维修工程师或让基地内工程师深入野外/敌区送死。
     - **单次预求路直传 + 防重复认领 + 不可达退避**：对选定水晶（蓝晶距离权重 `0.8` 略优先）调用一次 `world.path_for_unit(u, cpos)` 校验终点落在拾取容差内后，直接把路径传给 `u.order_move(cpos, false, null, path, false)` 消除二次 A*；维护认领列表避免多名空闲工程师抢同一颗水晶；目标中途被他人拾取时于下一次 1 秒检测自动停止并清标；不可达水晶按地形 `path_epoch()` 与 `5.0s` 退避缓存跳过，单次 1 秒轮询上限 `4` 次寻路派发防帧尖峰。
   - `scripts/rules/cnc4_supplies.gd`：
     - 接入 `EngineerHarvest.tick(world, ground, seconds)`（不受 0.2s 拾取节流提前返回阻断）。
     - 自动采晶工程师拾取水晶瞬间通过 `EngineerHarvest.on_crystal_picked_up()` 立即规划一次返航路径至 `ground.homes["ally"]`，到达返还区交付获点后自动清标并平滑停稳等待下一轮 1 秒检测。
   - `scripts/units/unit.gd` 与 `scripts/units/cnc4_gdi_abilities.gd`：
     - 任何手动移动、停止、攻击、交互与迷雾工程指令均立即清除 `cnc4_auto_harvest` 标记，确保绝不覆盖玩家手动微操。
     - `_tick_healer_beams` 维护 `healed_recently` 标记，避免将正在基地内维修受损友军/建筑的工程师中途拉走。

## 验证方法与实测结果

在隔离存档（`CodexIronTideValidation`）与无头 Godot 4.7.2 下完成以下回归：

- `tests/cnc4_engineer_auto_harvest_regression.tscn`：**45/45 通过（0 失败）**，覆盖：
  - 科技树 40 核心定价/不足提示/购买/防双扣/存读档持久化/免费开关/1280×720 与 1600×900 真实页面按钮可达性；
  - RA2 经典模式与未解锁门禁（0 次 `path_for_unit`）；
  - 0 工程师、0 水晶、基地外水晶、基地外前线工程师全部触发短路且 `path_for_unit == 0`；
  - 0.9s 不触发（0 次寻路），满 1.0s 触发且精确 `1` 次 `path_for_unit`（验证无二次寻路）；
  - 双工程师单水晶防重复认领、双水晶分别认领、目标被抢自动止步；
  - 拾取 → 即时返航（精确 `1` 次寻路）→ 交付获升级点与状态复原完整闭环；
  - `hold_position`、正在维修 `healed_recently`、玩家手动 `order_move` 优先级保护；
  - 水域阻断不可达水晶仅探路 1 次，随后 4 秒退避期 `0` 次寻路，地形 `epoch` 变化后立即失效并恢复寻路；
  - 局内存读档保留科技状态。
- `tests/technology_groups_regression.tscn`（同步将卡片总数断言改为 `TreeView.TECH_ORDER.size()` 并校验 `gdi_engineer_auto_tiberium`）：**69/69 通过（0 失败）**。
- `tests/cnc4_mining_regression.tscn`：**0 错误通过**。
- `tests/cnc4_gdi_skirmish_regression.tscn`：**0 错误通过**。

## 未验证范围

- 仅完成无头隔离回归与寻路计数验证，未在有头 GPU 界面人工目检科技树新增卡片图标排版与实机整局体感。
