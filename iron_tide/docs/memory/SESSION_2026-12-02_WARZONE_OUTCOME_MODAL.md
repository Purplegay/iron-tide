# 会话记录：单机 SLG《铁潮：战区指挥》战区全胜/全灭居中结算弹窗（2026-12-02）

## 现象与原因查实

- 玩家反馈：在《铁潮：战区指挥》战区地图（如「宝石富矿谷」）把敌军全部消灭后，顶栏已经出现绿色文字 `★ 宝石富矿谷 已解放！（按 M / 点按钮退回领空投奖励）`，但屏幕中央没有弹出任何胜利提示弹窗。
- 根因定位：
  1. [scripts/world/battle.gd](../../scripts/world/battle.gd) 的 `_check_end()` 在 `grand_sector_mode == true` 时直接跳过标准遭遇战的 `end_battle()` 结算（因大世界战区允许玩家清敌后继续留在地图采矿、建造与整编）。
  2. [scripts/warzone/grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd) 的 `_process()` 虽然已实时检测到 `_count_hostile_total() == 0`（清光敌军）与 `_count_side_buildings("ally") == 0 and _count_side_units("ally") == 0`（我军全灭），但此前仅修改了顶栏 `_status_label` 文本并发送了一次 `Events.emit_message()`，缺少居中结算弹窗与播音反馈。

## 实际修改入口

1. [scripts/warzone/grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)
   - 新增 `_overlay_layer`、`_outcome_overlay`、`_was_liberated_on_entry` 状态字段，在 `install_hud()` 记录遮罩层，在 `setup()` / `hot_resume()` 记录入场时该战区是否已解放。
   - 在 `_process()` 中补齐：
     - 清光全部敌军且我方有存活建筑或单位时（避免同归于尽误判胜利）：按入场状态区分「🏆 敌军总司令部已攻克！」「★ 战区解放胜利！」与「★ 战区防卫胜利！」，播放 `Ra2Sfx.play_victory_eva(_country)`，并调用 `_show_outcome_modal(true)` 弹出居中 RA3 铬合金风格结算弹窗。
     - 我方全灭时：播放 `Ra2Sfx.play_player_eva(world, "EVA_PlayerDefeated", 0)`，并调用 `_show_outcome_modal(false)` 弹出「☠ 本战区我军已全灭」居中弹窗。
   - 新增 `_show_outcome_modal(win: bool)` 与 `_dismiss_outcome_modal()`：
     - 展示战区名与模式、实时击毁数/我方战损/幸存建筑与部队/当前军费、返回大世界后的奖励预告（光复奖金 `$600`/`$950` 与 3 选 1 战地空投强化或全面大捷结算）。
     - 提供两个明确按钮：`GrandSectorOutcomeReturnBtn`（一键返回大世界领空投奖励/结算，等价按 `M`）与 `GrandSectorOutcomeStayBtn`（「继续留守建设」/「查看战场」，关闭弹窗后可留在地图继续采矿、建厂或整编）。
     - 弹出时取消战场鼠标拖拽手势、通过 `world.hud.register_overlay_panel()` 防止点击穿透、阻止滚轮穿透踢出，并在 `request_exit_to_world()`、`hot_suspend()`、`hot_resume()` 时彻底清理弹窗防止热驻留残留透屏。
2. [tests/warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd)
   - 在 4 人多人战区「丘陵立交」清光敌军步骤后，新增等待渲染帧检查 `GrandSectorOutcomeOverlay` / `GrandSectorOutcomeModal` / `GrandSectorOutcomeReturnBtn` / `GrandSectorOutcomeStayBtn` 自动弹出，并通过点击 `GrandSectorOutcomeReturnBtn` 验证安全退回大世界、弹窗与红标层清理隐藏及后续 `GrandBoonModal` 3 选 1 空投正常衔接。

## 验证方法与范围

- **无头回归实测**：Godot 4.7.2 无头模式 + 独立隔离 `APPDATA`（`C:\Users\admin\IronTide\tmp_test_appdata\warzone_outcome_modal_check3`），隐藏控制台运行 `res://tests/warzone_grand_world_regression.tscn`：
  - 结果：**98 / 98 全部 PASS，0 FAIL，0 SCRIPT ERROR**。
  - 覆盖：清敌自动弹出胜利居中弹窗、点击返回大世界按钮安全热挂起并清理弹窗、不残留透屏、返回大世界后正常弹出 3 选 1 战地空投奖励。
- **未验证/待确认范围**：
  - 有头实机窗口下弹窗视觉居中比例、文字换行与胜利/失利 EVA 语音实听效果待试玩确认；
  - 攻克敌军总司令部、防卫击退敌袭与我军全灭 3 条细分文案分支已走同源逻辑并核对代码路径，待实战中进一步目检确认。
