# 2026-12-04 遭遇战地图按人数分类子菜单

## 实际改动
1. **`iron_tide/scripts/world/skirmish_maps.gd`**
   - 新增全量 182 张地图的轻量人数映射表 `PLAYER_COUNTS`（与各 `data/maps/<id>.json` 的 `starts.size()` 及自制图 2 人容量一致），避免打开大厅时扫描或解析全部地图 JSON。
   - 新增 `player_count(id)`（优先 O(1) 查表，未知新图自动回退读取 `starts.size()` 并缓存）、`source_group(id)`、`source_label(group)` 与 `grouped_by_player_count(ids, names)`（按人数升序归组）。
   - 当前 182 张地图人数分布：2 人 54 张（自制 9 / 尤复与红警2 27 / 红警3 18）、3 人 11 张（尤复 6 / 红警3 5）、4 人 77 张（尤复 56 / 红警3 21）、5 人 2 张（尤复 1 / 红警3 1）、6 人 27 张（尤复 22 / 红警3 5）、8 人 11 张（尤复 11）。
2. **`iron_tide/scripts/ui/map_layout_picker.gd`**
   - 新增 `MapLayoutPicker extends OptionButton`，保留完整 `OptionButton` 类型、线性索引、`select()`、`item_selected` 与原有 tooltip 接口，100% 兼容大厅偏好系统与回归测试。
   - 点击按钮或键盘触发时拦截原生 182 项长列表，在按钮下方弹出按人数分类的一级 `PopupMenu`（`2/3/4/5/6/8 人地图（N 张）`，当前所选地图所在分组带 `● ` 标识）与各人数专属二级子 `PopupMenu`（通过 `add_submenu_node_item` 挂载）。
   - 二级子菜单内按来源（`Iron Tide 自制`、`红警 2 / 尤里的复仇`、`红警 3`）在多来源分组加分隔标题、单来源分组省略冗余分隔；选中地图带单选勾选并保留地图说明 tooltip；按窗口高度 72% 限制子菜单 `max_size.y` 支持滚轮浏览；点击子菜单项同步更新按钮显示、勾选状态并发射 `item_selected`。
3. **`iron_tide/scripts/screens/lobby.gd`**
   - `_layout_opt` 改为通过 `_map_layout_opt()` 实例化 `MapLayoutPicker`，并在 `_refresh_map_preview()` 中调用 `refresh_selection_display()` 保持按钮 tooltip 与菜单选中态同步。
4. **`iron_tide/tests/lobby_map_player_submenu_regression.gd` / `.tscn`**
   - 新增无头回归场景，覆盖 182 张图 `starts.size()` 一致性、6 个分组完整性（无重复无遗漏）、多来源分隔线、点击拦截不弹原生平铺列表、以及跨 2/3/4/5/6/8 人子菜单选图后的 UI 勾选、按钮文本、偏好保存与 `Houses.capacity` 联动。

## 验证范围与结果
- 引擎：`Godot_v4.7.2-stable_win64_console.exe` 无头模式，独立隔离存档目录。
- `res://tests/lobby_map_player_submenu_regression.tscn`：**60/60** 通过（`EXIT_CODE=0`）。
- `res://tests/lobby_preferences_regression.tscn`（含冷启动子进程重启恢复与实战启动）：**289/289** 通过（`EXIT_CODE=0`）。

## 未验证范围
- 尚未在有头 GPU 窗口下人工目检不同缩放分辨率（如 `1600×900`、`2560×1440`）下子菜单弹出位置、侧向展开方向与长列表滚轮手感。
