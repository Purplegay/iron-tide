# 远征营地预备兵种横向多列排版

## 改动原因与机制

原 `scripts/expedition/roster_box.gd` 继承 `HBoxContainer`，左侧「本关出战」为 `GridContainer`（最多 3 列），右侧「预备兵种」直接把预备卡片与「拖回预备栏」按单列塞进 `VBoxContainer`。自 v0.31.27 放开预备兵种种类上限后，预备兵种一多，右栏就会被拉得很长并连带把整个编队区撑高，迫使玩家不断向下滚动。

## 实际修改

- `iron_tide/scripts/expedition/roster_box.gd`
  - 根容器由 `HBoxContainer` 改为 `VBoxContainer`（`size_flags_horizontal = SIZE_EXPAND_FILL`），「本关出战」在上、「预备兵种」在下，两块区域均使用整行全宽面板。
  - 新增 `make_grid(parent, card_width, max_columns)`，两个区域统一改为响应式 `GridContainer`：
    - 「本关出战」：`card_width = 280.0`，宽屏最多 4 列（1600×900 下 8 个槽位排成整齐 2 行）。
    - 「预备兵种」：`card_width = 220.0`，宽屏最多 6 列（1600×900 下 6 种预备 + 拖回预备栏仅占 2 行），不再单列竖排。
    - 视口宽度 `<= 1024` 时上限收敛至 2 列，宽屏下限 2 列，兼容现有多分辨率布局约束；首帧 `grid.size.x == 0` 时用视口宽估算初始列数，避免首帧跳变。
  - `tile()` 中按钮增加 `size_flags_vertical = SIZE_EXPAND_FILL` 使同行卡片等高，兵种头像 `UnitIcon` 改为 `PRESET_CENTER_LEFT` 垂直居中。
  - 拖放互换、点击互换、「拖回预备栏」以及出战卡右侧 `− / +` 数量调节逻辑保持不变。
- `iron_tide/tests/expedition_roster_ui_regression.gd`
  - 更新预备区相对位置断言为出战区下方；在 `check_unlimited_reserves()` 中新增 6 种预备兵种横向多列分布验证、1600×900 4 列/6 列断言，以及 `800×600 / 1024×768 / 1280×720 / 1600×900 / 2560×1440` 五档分辨率下无水平滚动、响应式列数与卡片边界检查。

## 验证范围与结果

- **已验证（Godot 4.7.2 隔离项目 + `CodexIronTideValidation` 隔离存档无头模式）**：
  - `res://tests/expedition_roster_ui_regression.tscn`：**192/192 通过（0 失败）**（含拖放互换、点击互换、撤下、读档持久化、8 出战 + 6 预备部署、预备横向多列排布及 5 档分辨率越界检查）。
  - `tests/run-navigation-building.ps1 -Suite expedition_layout_regression`：总计 48,152 项中，与编队区、全分辨率边界、无水平滚动条、响应式列数相关的 **48,040 项全部通过**；仅 112 项既有历史断言（装备总数硬编码 24、羁绊总数硬编码 10）与本改动无关。
- **待验证**：有头实机窗口下的视觉间距、字体观感与鼠标实际拖拽手感待玩家实机确认。
