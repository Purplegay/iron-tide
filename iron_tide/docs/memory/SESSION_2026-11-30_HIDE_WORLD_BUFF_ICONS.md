# 会话记录：隐藏战场血条旁 Buff 图标（2026-11-30）

## 用户需求与确认范围
- 用户提出隐藏 Buff 显示；经确认，范围限定为**仅隐藏战场单位血条旁的世界 Buff 图标**，保留左下角 HUD「Buff / 状态」栏、被动/天赋详情弹窗状态列表、超时空恢复倒计时以及 Buff 本身的战斗计算效果。

## 查实的机制与修改入口
- 战场血条叠加层由 [battle.gd](../../scripts/world/battle.gd) 调用 `preload("res://scripts/ui/unit_status.gd").draw_world(...)` 绘制（覆盖所有可见单位及 `R3REAPERTURRET` 的 `ReaperMount`）。
- 修改 [unit_status.gd](../../scripts/ui/unit_status.gd) 的 `draw_world()`：
  - 移除 `world_icons()` 查询与血条左侧最多 6 个 12×12 Buff 图标的绘制；
  - 若 `unit.special.get("chrono_left", 0) <= 0` 则直接返回，仅保留超时空恢复倒计时（`chrono_indicator`）的绘制。
- 左下角 HUD `buff_panel`（[hud.gd](../../scripts/ui/hud.gd)）与详情页（[battle_effect_details.gd](../../scripts/ui/battle_effect_details.gd)）均直接读取 `unit.buff_entries()`，未受影响。
- 同步更新仓库根目录 [CHANGELOG.md](../../../docs/CHANGELOG.md) 与 [README.md](../../../README.md) 的 `v0.35` 记录（未改动版本号）。

## 验证方法与范围
- **已验证（Godot 4.7.2 无头 + 隔离 `--user-data-dir`）**：
  1. 单位携带多条 Buff 且无 `chrono_left` 时，`UnitStatus.draw_world()` 提前返回，不调用 `buff_entries()`，不创建 `world_status_fade`，不填充 `world_status_icons`。
  2. 单位同时携带 Buff 与 `chrono_left = 2.5` 时，仅走超时空恢复倒计时绘制路径，依然 0 次调用 `buff_entries()`。
  3. 真实 `Unit` 添加 `attack`/`defense` Buff 后，`buff_entries()` 仍完整返回对应条目。
  4. 真实 `HUD._build_buff_bar()` 与 `_fill_buff_grid()` 仍正常生成并挂载 `attack`/`defense` 状态芯片。
- **未验证范围**：有头实机战场的视觉观感与大混战帧率收益（待实玩确认）。
