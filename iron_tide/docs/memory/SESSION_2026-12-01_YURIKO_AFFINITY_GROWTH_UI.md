# 百合子好感属性 UI 改造记录（2026-12-01 · v0.36）

## 最终方案：右侧立绘五方向正圆泡泡球（零 ProgressBar）

按用户「放到右边立绘五个方向做泡泡球 UI、减少页面 bar」的反馈，将此前占据左侧滚动区的 5 条 `ProgressBar` 养成卡片彻底移除，重构为环绕右侧百合子立绘五个方向的**正圆半透明泡泡球**（[yuriko_school.gd](../../scripts/screens/yuriko_school.gd)）：

1. **释放左侧「私信与礼物」滚动区**：
   - 移除原左侧 `AffinityGrowthPanel` 及全部 5 根 `ProgressBar` 横条，左侧仅保留「回看赠礼回应」「好感手记 · 两个人的放学路」与「送给百合子」礼物商店，进入页面即可直达送礼与购礼操作，减少列表挤压和横条噪点。
2. **右侧立绘五方向正圆泡泡球（`AffinityBubbleOverlay` + `AffinityBubbleOrb`）**：
   - 保留 `GiftPortrait` 自身区域不变（与 `HubPortrait` 严格对齐），在其外圈五个方向（正上 12 点 `驻场时长`、左上 10 点 `生命上限`、右上 2 点 `攻击力`、左下 8 点 `移动速度`、右下 4 点 `技能冷却`）动态排布 5 颗正圆半透明泡泡球（1280×720 下直径 `105px`，1600×900 / 1920×1080 下直径 `118px`），带玻璃泡高光弧/反光点与轻柔悬浮微漂浮动画。
   - **零 `ProgressBar`**：以贴合泡泡外缘的环形进度弧表达 `0~20` 级成长（0 级无弧、成长中主题青绿、满级暖金闭环），球内居中显示属性图标、紧凑生效值（如 `220秒`、`+3%`、`+6.5%`、`−5%`）、属性名及 `Lv.X/20` / `MAX` / `可升 · X/20`，悬停显示完整基础值、当前加成、满级总值与步长 tooltip。
   - **双入口升级联动**：存在待分配好感升级点时，本次抽中的 1~3 颗泡泡球高亮青绿柔光环并支持鼠标左键**直接点击泡泡球升级**，同时在立绘正下方紧凑浮出 `AffinityChoicesDock`（含带图标升级按钮行）；无待分配点时底部完全留白，仅右上区域左侧保留单行 26px 紧凑总览徽章 `AffinitySummaryBadge`。
   - **修复中途反馈的竖条拉高问题**：使用 `_nowrap_label()` 在 `add_child()` 前即设置 `AUTOWRAP_OFF`，并将 5 颗属性改为固定等宽高 `AffinityBubbleOrb extends Control`，彻底消除 `PanelContainer` 窄初宽折行撑高与遮挡立绘脸部的问题。
3. **回归测试更新**（[yuriko_bonds_regression.gd](../../tests/yuriko_bonds_regression.gd)）：
   - 新增断言验证 `AffinityBubbleOverlay` 渲染、零 `ProgressBar`、正圆等宽高、球内数值与 `ratio`（0.0 / 0.95 / 1.0）、`MAX` 状态及直接点击高亮泡泡球升级并持久化。

## 验证范围与结果

- **引擎与隔离环境**：Godot 4.7.2 无头控制台（`Godot_v4.7.2-stable_win64_console.exe --headless`），隐藏窗口，独立临时目录联接 + 无 BOM `override.cfg`（`use_custom_user_dir=true`）+ 隔离 `APPDATA`，不触碰玩家存档。
- **自动化回归全绿**：
  - `res://tests/yuriko_bonds_regression.tscn`：**539 / 539 通过，0 失败**；
  - `res://tests/yuriko_school_regression.tscn`：**1,477 / 1,477 通过，0 失败**；
  - `res://tests/yuriko_scroll_regression.tscn`（首轮 + 冷启动 `--verify`）：**22/22 + 8/8 通过，0 失败**；
  - **三分辨率布局几何无头巡检**（1280×720、1600×900、1920×1080 × 4 种好感状态：`mid56` / `pending3` / `near98` / `full100`）：**636 / 636 通过，0 失败**——确认全场景 0 个 `ProgressBar`、5 颗正圆泡泡球严格位于右侧立绘外圈五方向、顶部总览高 `26 px`、与立绘脸部/`ExitButton`/左侧面板及彼此之间均零重叠零越界。
- **待验证范围**：有头实机窗口下泡泡球玻璃高光质感、悬浮漂浮节奏、悬停 tooltip 与不同服装立绘（含婚纱方图）的视觉融合度待试玩确认。
