# v0.38 兵种克制极简低占空 UI 与全阵营实时反馈记录（2026-12-03）

## 背景与痛点
1. 原 `CombatMath.describe_weapon()` 直接遍历 RA2 11 类底层护甲（含 `special_1` / `special_2` / `flak` / `plate` / `wood`），只取最大/最小各 1 项，经常输出 `克制 无甲(×1.00) · 弱于 特殊甲二(×0.00)` 等难以直观理解的文案，且遗漏 `anti_air_weapon` / `secondary_weapon` / `deployed_weapon` 的对空或部署能力。
2. 原战场悬停克制提示仅对 C&C4 单位单选生效，RA2 / 尤复 / RA3 单位与多选编队无实时提示，且悬停需等待 `0.45s`。
3. 玩家在战场看到敌军时，右侧生产栏缺少一眼定位与反制提示；同时要求界面**不新增大面板、不增加侧边栏高度、不遮挡战场视野**。

## 实际改动入口
- `scripts/core/combat.gd`（`CombatMath`）：
  - 新增 5 大面向玩家的战术目标归类（`步兵` / `轻甲` / `重甲` / `建筑` / `空中`），自动过滤 `special_1` / `special_2` 内部占位甲；新增 `tactical_armor_id()` / `tactical_armor_label()` / `tactical_armor_color()`。
  - 新增 `entity_weapons()` 统一聚合 `weapon` / `anti_air_weapon` / `secondary_weapon` / `deployed_weapon` / `elite_weapon`，排除非战斗/后勤角色（`economy` / `harvester` / `mcv` / `engineer`）。
  - 新增统一跨作克制计算与分级：`counter_ratio()`、`counter_grade()`（兼容 RA2 弹头 `Verses`、防空专精、C&C4 克制链与旧表）、`evaluate_attackers()`（全阵营单选精确倍率 + 混编多选极简人数汇总）、`entity_counters_target()`、`unit_role_badge()`（Cameo 4 类定位色点）、`entity_tactical_summary()`、`format_tactical_bbcode()`，并重写 `describe_weapon()` 为 5 大目标精简文案；所有静态剖析均按键缓存。
- `scripts/ui/battle_cursor.gd`：
  - 新增零延迟光标角标 `_CursorCounterBadge`（贴在光标右上角，仅在强克制绿 `▲` / 刮痧红 `▼` / 不可打灰 `✕` 时显示，普通态隐藏不扰屏，兼容软件与原生硬件光标）。
  - 悬停铭牌由单行升级为全原生 `Label` 的极简两行布局：首行保留纯名称 `_name_label` + 右侧敌方 5 大护甲短词 `_armor_label`；次行 `_counter_row` 仅在选中攻击单位指敌时显示（单选 `▲ 克制 125%` / `▼ 刮痧 25%` / `✕ 不可防空`，多选混编 8 字汇总 `▲2 ＝1 ▼2` / `▲1 ✕4`）；`NAME_DELAY` 缩短至 `0.14s`；伪装敌军同步隐藏铭牌与角标防泄密。
- `scripts/ui/production_tooltip.gd`：
  - 新增 `role_badge_color`（Cameo 右下角 3.2px 定位微点：反步蓝 / 反甲橙 / 防空青 / 攻城紫，采矿车/基地车无点）与 `counter_highlight`（选中/悬停敌军时可反制且已解锁卡片亮起 2px 绿框与右上小绿三角 `▲`）。
- `scripts/ui/production_inspector.gd`：
  - 在 `header_wrap` 紧贴 `status` 下方新增独立置顶单行彩色 `tactical_bar`（`自身 ... 克 ... 弱 ... 可防空/不可防空`），折叠时同步隐藏；`description` 正文保持 `简介　` 开头并去除冗余旧 `克制：` 行，面板总高度零增加。
- `scripts/ui/hud.gd`：
  - `_make_cameo()` 接入 `role_badge_color`；`_process()` 10Hz 节拍与 `_update_production_live()` 接入 `_refresh_counter_highlights()`，支持战场悬停敌军实时亮绿框 + 移鼠至右侧生产栏期间 **3 秒记忆窗口**（严格走防伪装检查，敌军未变化时 O(1) 跳过）；`_unit_hover_details()` 护甲词同步改用 5 大战术归类。
- `tests/counter_feedback_regression.gd` + `tests/counter_feedback_regression.tscn`、`tests/cross_armor_regression.gd`：
  - 新增 95 项无头专项回归，覆盖 5 大目标归类、防底层术语、RA2/C&C4 单选与混编多选聚合、零延迟角标、伪装防泄密、Cameo 定位微点、悬停敌军 3 秒记忆反制绿框及 `ProductionInspector` 置顶彩色条与折叠联动；同步更新 `cross_armor_regression.gd` 适配新 `cursor.counter_hint_text()`。

## 验证结果与待验证范围
- **已验证（Godot 4.7.2 无头隔离存档）**：
  - `counter_feedback_regression`：**95/95 通过，0 失败，0 脚本/引擎错误**。
  - `cross_armor_regression`：**79/79 通过，0 失败，0 脚本/引擎错误**。
  - `production_sidebar_regression`：**265/265 通过，0 失败，0 脚本/引擎错误**。
- **待验证范围**：
  - 有头实机高分辨率与 3D 透视战场（`Ra3World3DStage`）下的光标角标相对位置、Cameo 色点辨识度与连续实战微操观感待有头试玩确认。

## v1.00.03.00 视觉放大迭代（2026-12-04）
- **反馈来源**：用户反馈鼠标指到敌军时显示的红绿克制角标不够大。
- **实际改动**：
  - `scripts/ui/battle_cursor.gd`：`_CursorCounterBadge` 画布由 `16×16` 放大至 `34×34`（`BADGE_SIZE`），内部绿上三角 `▲` / 红下三角 `▼` 扩大至宽 `21px × 高 19px`、灰叉 `✕` 同步加粗放大，并叠加深色半透明护底圆盘与对应克制色高亮外环，增强复杂战场背景下的辨识度；`BADGE_OFFSET` 调整为 `Vector2(18, -32)`，避开 `55×43` 攻击准星中心且与下方铭牌（`NAME_OFFSET = Vector2(20, 26)`）完全分离。
  - 悬停铭牌 `_counter_labels` 字号由 `12px` 放大至 `15px` 并增加 `2px` 深色描边（`_name_label` `13→14px`、`_armor_label` `12→13px`）。
  - `tests/counter_feedback_regression.gd`：新增角标尺寸 `>=32px`、角标与铭牌矩形零重叠、铭牌克制字号 `>=15px` 3 项防回归校验。
- **验证结果**：Godot 4.7.2 无头隔离存档 `counter_feedback_regression` **98/98**、`cross_armor_regression` **79/79** 均 `failed=0`、0 脚本/引擎错误；有头实机高分屏与 3D 战场下的最终视觉尺寸待试玩确认。
