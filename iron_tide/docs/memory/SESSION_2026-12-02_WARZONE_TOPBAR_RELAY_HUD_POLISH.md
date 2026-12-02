# 单机 SLG 战区顶栏与范围直造条防重叠及 RA3 质感优化（2026-12-02）

## 问题根因
1. **严重遮挡标准战斗顶栏**：`GrandSectorTopBar` 原先写死 `PRESET_CENTER_TOP`、`offset_top = 8..52` 与 `[-450, 450]`（900 px 固定宽），在标准战斗顶栏 `HUD._topbar` 展开时直接压在顶栏上方，大片空白底板挡住「击杀 / 开局订单 / 百合子 / 暂停 / 倍速」。
2. **空白过宽且易撞战术地图**：`GrandSectorRelayBar` 写死 `[-430, 430]`（860 px 固定宽），收起后仍保留 860 px 空白蓝框，窄屏下逼近或重叠右侧 `战术地图`（`SIDEBAR_WIDTH = 272`）。
3. **风格割裂与图标消失**：两条浮条使用纯色扁平荧光青框，与 `Ra3Skin` 铬合金战斗 HUD 风格不协调；`GrandRelayUnitBtn_*` 与 `GrandRecruitBtn_*` 设置 `expand_icon = true` 导致 Godot 4 将 Cameo 图标宽度压成 0；禁用态仅改 `font_color` 未改 `font_disabled_color` 导致「资金不足」与「前置未解锁」全部灰成一片；`📡` 在小字号下渲染失真且「按M 退回」与按钮文案重复。
4. **缺少点击遮挡登记与提示避让**：两条浮条未注册到 `HUD.covers_world_pixel()`，且未为 `cmd_hint` 留出顶部避让高度。

## 实际改动
- [grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)：
  - 将 `GrandSectorTopBar` 与 `GrandSectorRelayBar` 收纳进 `GrandSectorHudDock`（`VBoxContainer`，`MOUSE_FILTER_IGNORE`），监听 `HUD._topbar.visibility_changed` / `resized` 与视口 `size_changed`，实时计算 `top_y`（标准顶栏展开时严格置于 `_topbar.end.y + 6`，收起时自动上移至 `6`）及横向安全区 `[safe_left, view_width - SIDEBAR_WIDTH - 12]`。
  - 移除固定 900/860 px 宽度，双条均 `SIZE_SHRINK_CENTER` 紧致包裹内容；`GrandSectorRelayBar` 内部改用 `HFlowContainer` 并按安全区上限动态折行，收起时自动收缩成紧凑小条。
  - 统一接入 `Ra3Skin` 铬合金渐变面板（`plate_from` + `inset_from`）、金属按钮（`tile`）与阵营色联动（盟军青/苏联红）；去除失真表情与重复文案；修复 `expand_icon = false` + `icon_max_width = 24` + `TEXTURE_FILTER_NEAREST` 显示原版 RA2 Cameo 图标，并以 `font_color` / `font_disabled_color` / `icon_disabled_color` 清晰区分可直造（亮绿）、资金不足（暖琥珀）与前置未解锁（暗灰蓝）。
- [hud.gd](../../scripts/ui/hud.gd)：新增 `register_overlay_panel()`、`set_extra_top_clearance()`，`covers_world_pixel()` 纳入外部覆盖面板防点击穿透，`cmd_hint` 自动避让顶部浮条高度。
- [grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)：同步修复大世界悬浮条「范围补兵」按钮 `expand_icon = false` + `icon_max_width = 22` 与禁用态双色区分。
- [warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd)：增补战区顶栏/范围直造条防重叠、展开/收起避让标准顶栏与战术地图、紧凑收缩、`covers_world_pixel()` 与 Cameo 图标专项断言。

## 验证范围
- **无头实测通过（Godot 4.7.2 隔离存档）**：运行 `tests/warzone_grand_world_regression.tscn`，新增及全部战区顶栏/范围直造/残敌定位/热驻留断言全通（`PASS=97 / FAIL=1`，唯一失败为仓库内并行改动的全图断路数量断言 `陆地断路 5 < 8`，与本项无关；0 SCRIPT ERROR、0 SHADER ERROR）：
  - 标准顶栏展开时 `GrandSectorTopBar` `topY = 67.0 >= 61.0`（零重叠），收起时自动回顶 `hiddenY = 6.0`；
  - `GrandSectorTopBar` 宽度由固定 `900 px` 紧缩至 `425 px`；`GrandSectorRelayBar` 展开 `1028 px`、收起紧缩至 `315 px`，均严格位于 `战术地图`（`mmX = 1328`）左侧零重叠；
  - `covers_world_pixel()` 命中返回 `true`，`GrandRelayUnitBtn_MTNK` 实测 `icon != null`、`expand_icon == false`、`icon_max_width = 24`。
- **待验证范围**：有头实机多分辨率（1280×720 / 1600×900 / 1920×1080）下 RA3 金属质感、Cameo 图标锐度与窄屏折行观感待试玩目检确认。
