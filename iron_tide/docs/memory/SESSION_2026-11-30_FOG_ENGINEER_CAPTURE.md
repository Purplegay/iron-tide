# 工程师已探索战争迷雾占领与中途丢视野续行（2026-11-30）

## 查实的原机制
- 原实现中 `Battle._pick_at`、`support_target_from_pick`、`AlliedAbilities._valid_order_pair` 与 `AlliedAbilities.tick_action` 均要求 `actor_visible_to(side, target)` 为真（实时视野）。
- 玩家对已探索迷雾中由 `FogBuildingMemory` 绘制的建筑残影点击时，无法给工程师下达占领/维修指令；且在可见状态下达占领后，若中途视野消失退回已探索迷雾，`tick_action` 会直接调用 `cancel(unit)` 中止指令。
- 战役敌方脚本在 `AlliedAbilities._valid_order_pair` 中原有 5 条定向特例（`yr_time_shift`、`yr_allied_first`、`yr_hollywood`、`yr_allied_finale`），本次保持不动。

## 实际修改入口
1. `scripts/world/fog_building_memory.gd`
   - `observe(building)` 新增记录观测瞬间的只读快照字段：`engineer_cursor`（`""` / `"enter"` / `"repair"`）与 `footprint`（`PackedVector2Array`），复用 `AlliedAbilities.building_capturable(building)` 单一口径。
   - `valid(data)` 将上述两项设为可选并做严格类型与边界校验，兼容旧存档。
   - 新增 `pick_engineer_site(world_p)`，仅对 `shown` 中可由工程师作业的残影按占地多边形和 `pose` 像素（缓存 `Image`）做命中测试，不触碰真实建筑节点，零战争迷雾泄密。
2. `scripts/units/allied_abilities.gd`
   - 抽取 `is_engineer`、`can_use_fog_engineer`、`building_capturable`。
   - 新增 `use_fog_engineer(unit, site)`：若记忆点已实时可见则直接核验并下令真实建筑；若处于已探索迷雾则不绑定真实节点引用，写入 `fog_target_point` / `fog_target_radius` / `fog_target_cursor` / `fog_target_footprint` 后按贴边目标点出发。
   - `use()` 在对非友方建筑下达 `allied_engineer` / `allied_bridge` 时同步记录 `fog_target_*`；`cancel()` 统一清理。
   - `tick_action()` 新增 `_resolve_fog_engineer` 与 `_fog_engineer_matches_intent`：
     - 目标退回已探索迷雾时继续朝记忆点移动，不探测真实节点存活状态；
     - 目标被重盖为未探索黑幕（如裂缝产生器/间谍清图）或抵达近处仍无实时视野时立即取消，禁止盲占领；
     - 重新获得实时视野后匹配现场真实可见建筑并校验意图一致（防止原占领目标已被己方抢先占领为残血建筑时，第二个工程师误冲进去修血消耗）。
3. `scripts/units/unit.gd`
   - 新增 `order_fog_engineer(site, append)` 支持 Shift 排队；`order_interaction` 入队时附带 `fog_site`；`_advance_queue` 支持队列项 `fog_engineer` 及交互目标退回已探索迷雾时无泄密续行。
4. `scripts/world/battle.gd`
   - 新增 `fog_engineer_target(point, actors = selected_units)`。
   - `_issue_order`（置于登车判定之后）与 `confirm_cast`（工程师 W 技能 `allied_engineer`）均接入迷雾残影下令。
5. `scripts/ui/battle_cursor.gd`
   - W 技能瞄准态与常规悬停态接入 `battle.fog_engineer_target`，仅在选中工程师时对迷雾建筑残影显示 `enter` / `repair` 光标，与右键派发顺序一致。
6. `tests/fog_engineer_capture_regression.gd` & `tests/fog_engineer_capture_regression.tscn`
   - 新增 46 项双模式（RA2 / 扩展）无头专项回归测试。

## 验证方法与证据
- 引擎：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头模式，隐藏控制台，独立 `custom_user_dir` 隔离存档。
- 实测结果：
  - `fog_engineer_capture_regression`：46/46 通过，`exit=0`，零脚本错误（覆盖未探索黑幕拒绝、残影仅工程师可交互、右键与 W 技能占领敌方建筑/中立油井、中途丢视野续行、迷雾卖建筑不泄密且到场取消、已抢占残血建筑不误修、重盖黑幕取消、Shift 排队及存读档恢复）。
  - `fog_building_memory_regression`：54/54 通过，`exit=0`，零脚本错误。
  - `fog_rules_regression`：582/582 通过，`exit=0`，零脚本错误。
  - `engineer_bridge_command_regression`：528/528 通过，`exit=0`，零脚本错误。
  - `oil_footprint_regression`：136/136 通过，`exit=0`，零脚本错误。
  - `allied_abilities_regression`：240/240 断言通过（存在与本次无关的存量 `convoy_heroes.gd` `attack_bonus` 脚本错误日志）。
  - `special_mechanics_regression`：工程师与油井相关项全过（6 项 `SOV_DOG` 咬人失败与本次无关）。
- 未验证范围：未在有头图形窗口中人工实玩验收鼠标悬停视觉和手感。
