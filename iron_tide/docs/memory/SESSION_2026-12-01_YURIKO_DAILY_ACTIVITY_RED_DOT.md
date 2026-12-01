# 2026-12-01 百合子手记「日常活动」可解锁日记红点修复记录

## 问题与根因

- 玩家持有「日常日记」（`MetaProgress.yuriko_school.daily_diaries >= 1`）且存在尚未用日记解锁的日常活动（`data/yuriko_school.json` 中带 `diary_cost` 的 8 篇活动）时，「日常活动」标签页、列表内可解锁活动按钮以及外部「百合子手记」入口均未显示红点。
- 根因：
  1. `Book.available(ep)` 对带 `diary_cost` 的日常活动仅在 `diary_unlocked` 已包含 `ep.id` 时返回 `true`。
  2. `scripts/units/yuriko_unread.gd` 中 `section(1)` 仅检查 `episode(ep)`（即已解锁且未读），未把“已相遇且持有足够日常日记可立即解锁”的活动纳入红点判定。
  3. `scripts/screens/yuriko_school.gd` 中 `hub()` 在渲染带 `diary_cost` 且未解锁的 `buy` 按钮分支时未挂载 `Unread.Dot.mark(...)`。

## 实际改动

1. **`scripts/units/yuriko_school.gd`**
   - 新增 `can_unlock_diary(ep: Dictionary) -> bool`：统一判定 `ep.has("diary_cost") and not available(ep) and met() and diary_balance() >= int(ep.diary_cost)`，并让 `unlock_diary(ep)` 复用该判定。
2. **`scripts/units/yuriko_unread.gd`**
   - 新增 `unlockable_diary(ep)`、`has_unlockable_diary()` 与 `section_reason(tab)`。
   - 更新 `section(1)`：当存在未读日常活动或存在可用日常日记解锁的日常活动时返回 `true`。
   - 更新 `mark_entry(entry)`：主菜单 / 驻防基地 / CG 收藏的「百合子手记」入口自动聚合可解锁日常活动红点，并区分提示文案（仅可解锁日常活动时显示「有可用日常日记解锁的日常活动」）。
3. **`scripts/screens/yuriko_school.gd`**
   - 顶栏导航按钮改为使用 `Unread.section_reason(i)` 作为红点提示文案，确保「日常活动」标签在持有可用日常日记时亮红点（含选中态）。
   - `日常活动` 列表中带 `diary_cost` 且未解锁的「解锁 · 日常日记 ×N」按钮复用 `Book.can_unlock_diary(ep)` 并挂载 `Unread.Dot.mark(buy, can_buy, "可用日常日记解锁")`。
4. **`tests/yuriko_school_regression.gd`**
   - 新增 `check_daily_activity_red_dot(view)`，覆盖：未相遇持有日记抑制红点、0 日记全清无红点、持有 1 日记时主菜单/驻防基地/CG 收藏入口 + 顶栏「日常活动」标签（未选中与已选中）+ 可解锁活动行全亮红点、消耗日记解锁后未读项保红点且剩余锁定项清红点、读完后红点归零、全部解锁后多余日记不产生幽灵红点。

## 验证范围与结果

- **已实测（Godot 4.7.2 无头隔离存档）**：
  - `tests/yuriko_school_regression.tscn`：**1,477 / 1,477 通过，0 失败**（含新增日常活动红点全生命周期断言；stderr 中其余报错来自工作区既有未提交的 `scripts/warzone/realtime_sim.gd`，本次改动涉及脚本零报错）。
  - `tests/yuriko_bonds_regression.tscn`：**537 / 537 通过，0 失败**。
- **待验证范围**：
  - 有头实机窗口下「日常活动」标签选中态及列表解锁按钮右上角红点的视觉观感待试玩确认。
