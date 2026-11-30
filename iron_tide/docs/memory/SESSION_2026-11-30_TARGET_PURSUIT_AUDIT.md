# 2026-11-30：索敌与追击距离核对

本轮仅核查当前工作树及规则，无生产改动、无实机对照，不更新玩家版本日记。

- `scripts/units/unit.gd::_refresh_target`：普通单位的候选距离门槛为原地坚守/防御/还击时武器射程（防御/还击的攻击移动除外），自由开火/攻击移动通常取视野与实际武器射程的大者；载员、特殊武器、已知反击等另有规则。候选进入搜索半径不等于会移动追击。`_process_combat` 普通攻击移动保留目的地，只在射程内停下交战，射程外不因被自动选中就跟过去；爆破等为特例。手动点名的有效目标保持锁定，没有通用距离上限，也不随距离变成攻击移动。
- `Unit._can_pursue_attacker`：有资格的受击反追从首次反击位置计算，自身和攻击方任一超界就不再追。普通上限 `max(射程 + 2格, GuardRange)`；AI 还取视野与该攻击方首次接触距离的大者，并检查可见性。受击刷新 6 模拟秒窗口；停止追击不等于强制回起点，AI 原有路线可由 `ai_engagement.gd::resume_route` 恢复。
- `scripts/units/ai_engagement.gd::area_guard`：现有任务区域警戒及指定防空哨以驻点限制射程外追击，自身及目标须在 `max(视野, 射程)` 内；不继续追时可返回驻点。该哨点判断在目标已进射程时让出给正常射击，并非通用开火范围限制。无限弹药 AI 飞行单位另有基于当前位置 `max(视野, 射程)` 和可见性的追击门槛。
- 零售导出 `../extracted/rules.ini`，SHA256 前缀 `fd1e95cea0306ea7`（匹配 `data/ra2/meta.json`）：`GuardRange` 例如海豚 4、无畏 10；全局 `GuardAreaTargetingDelay=36` / `NormalTargetingDelay=27` 的原始注释明确区分区域警戒和普通索敌。`GuardModeStray=2` 注释是护卫别的单位时偏离被护卫单位的距离，不是通用追敌阈值。`../refs/ts-ra2` 的 `ArmedTrait.computeGuardScanRange`、`AttackTrait`、`AttackTask` 参考实现确实将区域索敌与自动追击上限分开，参考中的具体参数（包括 50 格）不能当作尤复零售实机结论。Iron Tide 现有机制为部分接入，并非完整逐命令复刻。

既有反击专项覆盖见 `SESSION_2026-11-28_CORE_SPLIT_STEP14_SCAN_PURSUIT.md`；本轮不把既有测试当作原版验证。如需续做，先以尤复零售实机逐项测普通警戒、区域警戒、攻击移动、受击反击、手动点名的选中/追击/脱离/回位，再按命令分支补差异。
