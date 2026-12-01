# 电量条迁移至建造单位侧栏（对齐 RA2 / 尤里的复仇）

## 原版依据

- 参考 `refs/ts-ra2/src/gui/screen/game/component/Hud.ts`（`SidebarPower` 与 `SidebarCard` 坐标关系）及《红色警戒2：尤里的复仇》原版右侧边栏布局：竖直电量条（`SidebarPower`）位于建造页签栏下方、紧贴建造单位图标网格左侧并贯穿整个建造区高度，而非位于上方雷达小地图左侧；鼠标悬停电量条时提示当前耗电与供电数值。

## 实际改动

- `scripts/ui/hud.gd`：
  - `_build_production()`：在建造页签分割线（`divider`）下方新增横向容器 `deck_body`（`separation = 5`、`SIZE_EXPAND_FILL`），将竖直电量条 `power_bar`（宽 `12px`，`vertical = true`，`SIZE_EXPAND_FILL`，`mouse_filter = Control.MOUSE_FILTER_PASS`）挂载到建造单位区左侧；右侧 `deck_content` 承载 `_roster_body`（收起态选中单位条）与 `_catalog_body`（展开态建造单位网格、解锁路线与生产情报）。
  - `_build_minimap()`：从 `radar_row` 中移除 `power_bar`，保留 `radar_row` 容器层级（兼容现有 `_minimap_frame` 祖先查找），让 `minimap` 恢复完整宽度并左右对称。
  - `_refresh_top()`：同步为 `power_bar.tooltip_text` 赋值 `"耗电 / 供电：%d / %d\n%s"`，使悬停建造栏左侧电量条时可直接查看详细电量与余量/低电提示。
- `tests/power_bar_sidebar_regression.gd` 与 `tests/power_bar_sidebar_regression.tscn`：新增无头回归测试，覆盖 `MatchRules.RA2`（美国）与 `MatchRules.EXTENDED`（苏俄）两种模式及 `1280×720`、`1600×900`、`1920×1080`、`2560×1440` 四种分辨率下的电量条挂载位置、竖直高度对齐、与建造滚动区及全部建造卡片无重叠、卡片状态文案可读、小地图水平对称、指令甲板收起时与选中条无重叠、悬停 tooltip 及正常/低电状态更新。

## 验证结果与未验证范围

- **已验证**（Godot 4.7.2 无头控制台版，隐藏窗口，隔离 `APPDATA` 目录 `.validation/power-bar-sidebar-20261130/CodexIronTideValidation`）：
  - `res://tests/power_bar_sidebar_regression.tscn`：**246/246 通过，0 失败，stderr 为空**。
  - `res://tests/hud_faction_skin_regression.tscn`：**18/18 通过，0 失败，stderr 为空**。
- **未验证范围**：
  - 未在有头实机窗口中目视检查电量条亮格、低电红框呼吸动效及不同缩放比例下的观感（待玩家实机试玩确认）。
