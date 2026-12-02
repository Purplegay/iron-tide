# 2026-12-02 交接记录：补齐单机 SLG 中途退出自动保存（含战区内直接关窗/回主菜单、30 秒定时静默保存与 `.bak` 兜底恢复）

## 问题现象

用户在单机 SLG《铁潮：战区指挥》战区小世界游玩后中途直接关闭游戏窗口退出，重新打开游戏后发现小世界内建造的建筑、部队、击杀与资金进度没有自动保存。

## 根因查证

1. **小世界内退出/关窗先销毁战区再存旧状态**：[grand_world_host.gd](../../scripts/warzone/grand_world_host.gd) 原 `_exit_tree()` 先调用 `_clear_all_hot_sectors()` 直接移除并销毁了所有活跃战区实例，未先调用 `_active_battle_node.grand_sector_runtime.capture_snapshot()` 写回 `state` 就直接保存了进战区前的旧 `state`，导致未按 `M` 回大世界直接退出的战区进度全部丢失。
2. **缺少窗口关闭事件监听与战区内定时保存**：`GrandWorldHost` 未监听 `NOTIFICATION_WM_CLOSE_REQUEST`；且 [battle_screen.gd](../../scripts/screens/battle_screen.gd#L95) 在 `grand_sector_runtime` 下关闭了 `BattleAutosave`，导致战区内长时间作战无定时保底存档。
3. **主档覆盖与备份恢复缺少兜底**：[grand_world_state.gd](../../scripts/warzone/grand_world_state.gd) 的 `save_state()` 在 Windows 上直接 `rename_absolute` 覆盖已存在主档时未做删除重试与失败回滚，`load_state()` 亦未在主档缺失/损坏时从 `.bak` 备份兜底恢复；Esc 顶栏按钮在 SLG 战区中仍误标「返回大厅」。

## 实际修改入口

- [scripts/warzone/grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)：
  - 新增 `sync_sector_live_snapshot(st, sector_id, snapshot)`：无损同步战区内建筑/单位（保留英雄与老兵等级）/敌方态势/资金与大格子图标并写盘，且不递增 `battle_count`、不提前触发解放空投结算；
  - 加固 `save_state()` 原子替换（`.tmp` 写入 → `.bak` 备份 → `rename_absolute` 失败时删旧重试并支持 `.bak` 回滚）与 `load_state()` 主档缺失/损坏自动从 `.bak` 兜底恢复。
- [scripts/warzone/grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)：
  - 新增幂等统一落盘入口 `flush_autosave_on_exit()`：若当前处于小世界（`_in_sector`），先调用 `capture_snapshot()` 并通过 `WorldState.apply_sector_exit_snapshot()` 完整落盘（记录 `last_sector_id`/`last_army_id`），再标记 `_exit_flushed` 防止 `NOTIFICATION_WM_CLOSE_REQUEST` 与 `_exit_tree()` 重复计数或冗余写盘；
  - 接入 `_notification(NOTIFICATION_WM_CLOSE_REQUEST)`、`_exit_tree()`（置于 `_clear_all_hot_sectors()` 之前）及顶栏/结算「返回主菜单」按钮；
  - 在 `_process()` 中新增战区内真实墙钟 30 秒周期静默自动保存 `_autosave_active_sector_live()`（受 `WorldState.disable_autosave` 与 `--campaign-test-no-autosave` 严格门控，零影响性能压测与无头回归）；
  - `_ready()` 自动续档时恢复 `last_sector_id` / `last_army_id`，开局自动聚焦上次战区。
- [scripts/ui/hud.gd](../../scripts/ui/hud.gd)：SLG 战区 Esc 顶栏离开按钮文案由「返回大厅」改为「保存并返回大世界」。
- [tests/warzone_mid_exit_autosave_regression.gd](../../tests/warzone_mid_exit_autosave_regression.gd) / [tests/warzone_mid_exit_autosave_regression.tscn](../../tests/warzone_mid_exit_autosave_regression.tscn)：新增 15 项端到端无头回归测试。

## 验证方法与范围

- **引擎与隔离环境**：`Godot_v4.7.2-stable_win64_console.exe` 无头隐藏窗口模式，独立 `%TEMP%` 隔离 `APPDATA`，未触碰玩家正式存档。
- **实测结果**：
  - `tests/warzone_mid_exit_autosave_regression.tscn`：**15 / 15 PASS，0 FAIL，0 STDERR，EXIT=0**（覆盖开局即落盘、战区内新建 `GAWEAP` 与 `SREF`、定时静默自动保存同步资金 `4321` 且 `battle_count` 不误增、不按 `M` 直接发送 `NOTIFICATION_WM_CLOSE_REQUEST` + `queue_free()` 触发 `_exit_tree()` 幂等防重递增 `battle_count 0 -> 1`、全新实例化重启续档自动聚焦上次战区并 100% 还原 `GAWEAP=1` / `SREF=2` / 资金 `5678`，以及删除主档后从 `.bak` 兜底恢复）；
  - `tests/warzone_sector_hotkey_deploy_regression.tscn`：**34 / 34 PASS，EXIT=0**；
  - `--headless --import`：**EXIT=0，0 报错**。
- **待有头实机确认范围**：有头桌面窗口在战区内直接点右上角 `×` / `Alt+F4` 关闭游戏后再重开进入 SLG 续档的实机流程待试玩确认。
