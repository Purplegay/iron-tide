# 会话记录：战区战略科技树与滚动面板滚动条位置记忆（2026-12-01）

## 问题与目标
- 玩家在「战区战略科技树」等弹窗中向下滚动列表并点击「研究」或切换分支时，由于 `scripts/warzone/screen.gd` 的 `_rebuild()` 会销毁并重建 `modal_layer` 内的全部控件，导致 `ScrollContainer` 每次都重置回顶部（`scroll_vertical = 0`）。
- 目标：记住滚动条位置，研究刷新不回顶，各分支/分页独立记忆，关闭重开与退出重进持久保留。

## 实际改动入口
- `scripts/warzone/screen.gd`
  - 引入项目通用 UI 书签工具 `scripts/ui/progression_bookmarks.gd`（读写 `user://progression_bookmarks.cfg`，纯 UI 偏好，绝不修改玩家局外货币或存档）。
  - 在 `_ready()` 从书签恢复上次选中的 `tech_tree_branch`（校验在 `TechTree.BRANCHES` 中）与 `armory_tab`（校验在 `["doctrine", "buildings", "units"]` 中）。
  - 新增 `_bind_scroll_bookmark(sc, key)`、`_bind_h_scroll(sc, key, saved_offset)`、`_restore_h_scroll_deferred()` 与 `_remember_active_scrolls(exiting, flush_save)`：
    - `_rebuild()` 清空旧 UI 前先记录所有活跃滚动容器的当前位置，并清理旧实例 ID 避免 `bound`/`pending` 残留；若书签有变更即落盘 `bookmarks.save()`。
    - 滚动条 `value_changed` 在非 `pending` 恢复期实时更新内存书签并标脏；`_exit_tree()` 与 `NOTIFICATION_WM_CLOSE_REQUEST` 兜底以 `exiting = true` 落盘。
    - 覆盖范围：
      - 战区战略科技树 `WarzoneTechTreeScroll`：`warzone_tech_tree/<branch>`（4 分支独立记忆）+ 分支书签 `warzone_tech_branch`（含 `_open_production_range_tech_tree()` 快捷入口）。
      - 军工改造局 `WarzoneArmoryScroll`：`warzone_armory/<tab>`（`doctrine` / `buildings` / `units` 独立记忆）+ 分页书签 `warzone_armory_tab`。
      - 征兵弹窗 `WarzoneRecruitScroll`：`warzone_recruit/<tab>`（`main` / `special`）。
      - 基地建设弹窗 `WarzoneFacilityScroll`：`warzone_facility`。
      - 情报流抽屉 `WarzoneReportsScroll`：`warzone_reports`。
      - 未耗尽 AP 确认窗 `WarzoneUnspentApScroll`：`warzone_unspent_ap`。
      - 底部指挥坞横向滚动条 `WarzoneDockRosterScroll` / `WarzoneDockUnitsScroll`：会话内保持横向偏移，防止选中/操作时弹回最左端。
- `tests/warzone_scroll_bookmarks_regression.gd` & `tests/warzone_scroll_bookmarks_regression.tscn`
  - 新增专项无头回归测试，覆盖科技树与军工改造局的滚动、购买刷新不回顶、多分支独立记忆、关窗重开、跨实例磁盘持久化恢复、非法值安全回退及零进度污染。
- 文档同步更新：`docs/CHANGELOG.md`（v0.36）、`README.md`（v0.36 摘要）。

## 验证方法与实测结果（无头隔离存档）
- Godot 4.7.2 无头隔离目录（`CodexIronTideValidation`）：
  - `res://tests/warzone_scroll_bookmarks_regression.tscn`：**23/23 通过，0 失败，退出码 0**。
  - `res://tests/progression_bookmarks_regression.tscn`：**16/16 通过，0 失败，退出码 0**。
  - `res://tests/warzone_v4_grand_war_regression.tscn`：**62/62 通过，0 失败，退出码 0**。

## 未验证范围
- 有头实机窗口下的鼠标滚轮滚动流畅度、2 帧恢复时的视觉观感待实机试玩确认。
