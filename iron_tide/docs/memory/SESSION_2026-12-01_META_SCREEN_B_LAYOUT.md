# 2026-12-01 · 驻防基地 UI 方案 B 去 Bar 化重构交接记录

## 背景与痛点

旧版驻防基地（`scripts/screens/meta_screen.gd`）存在两类明显的「Bar 泛滥」问题：
1. **顶部多层横栏叠罗汉**：外框自带「标题 + 三货币 + 返回」与「9 项大按钮流式页签 + 分割线」两层；进入「后勤 / 档位」顶部再压 125px 高挂机收菜通栏；进入「单位养成」顶部再叠 4 层（说明+筛选、尤里锁态紫条、自动装配按钮行、自动装配长文说明），总计 4～6 层横栏挤占大量首屏高度；
2. **内容区 `ProgressBar` 过多且留白失衡**：后勤页含 1 条挂机 `cap_bar` + 9 条升级蓝色 `ProgressBar`，左侧档位区只展示 1～2 张卡片致下半截大面积留白，右侧 9 项升级却单列长滚。

用户经交互选型原型（提供 A/B/C/D 四套方案对照）拍板采用 **方案 B（顶栏单行合一）**，并在首次实机预览中补充指出两项排版缺陷：① 6 枚全局加成徽章误用 `HFlowContainer` 导致被 `SIZE_EXPAND_FILL` 标题挤成竖向 6 行；② 卡片内 5 格分段刻度固定 67px 宽缩在左下角，满级观感突兀。两项均已同轮彻底修毕并入回归断言。

## 实际改动入口

1. **[scripts/screens/meta_screen.gd](../../scripts/screens/meta_screen.gd)**
   - **纯矢量无 Bar 组件**：新增内部类 `IdleRingGauge`（96×96 抗锯齿圆形弧形蓄能表盘，≥90% 转暖金，中心直显百分比与「蓄能度」）与 `LevelStepDots`（3px 纤细 5 段微刻度，随卡片全宽自适应均匀铺展，满级暖金）。
   - **唯一单行合一顶栏（`TopUnifiedBar`，高 ≤52px）**：将「`← 主菜单`」「9 项紧凑页签（保持既有顺序与图标唯一性，选中态浅青底 + 底部 2px 亮青线）」「右侧合并三货币胶囊（`WalletCapsule`，保留 `CostIcon` 图标与金额，悬停显示完整货币名与精确余额）」合并为同一水平行，彻底取消原版双层顶栏与外框分割线。
   - **后勤 / 档位页去通栏与去进度条**：
     - 左侧 342px 竖向中控柱整合「挂机补给仓储卡（`IdleRingGauge` + 待领军需券/战略核心 + 含 `HH:MM:SS` 的速率/蓄能时长 + 翡翠绿 **`一键领取补给（免费）`** 按钮，移除冗余「刷新」按钮，保留隐藏 `cap_bar` 镜像兼容旧测试）」与下方「基地档位晋升区（当前暖金卡 + 下一档晋升卡，填平左下留白）」。
     - 右侧顶行以 `HBoxContainer`（`GlobalBonusBadges`）强制单行横排 6 枚全局加成徽章（攻/减/血/速/建/收）；下方升级区升级为自适应 3 列（窄屏自动降 2/1 列）等高卡片网格（`LogisticsUpgradeGrid`），每卡展示名称、`Lv.X/Y`、简明说明、全宽 3px 5 段微刻度、当前累积增幅与带资源图标及货币名的付费按钮，全页零可见 `ProgressBar`。
   - **单位养成页清空顶部 4 层横 Bar**：取消顶部横跨整屏的说明条、筛选条、尤里紫条与自动配技双行，统一收拢进左侧 336px 单位列表顶部的紧凑 `UnitToolsPanel`（保留 `unit_filter_opt`、`exclusive_filter`、`YuriRefitLockHint`、`AutoEquipSelected`、`AutoEquipAll` 与按需显示的 `auto_skill_result`）；右侧 `unit_detail` 紧贴单行顶栏展开，属性改造轨道（`_build_track_row`）同步以 `LevelStepDots` 替代粗大 `ProgressBar`。
2. **[scripts/ui/technology_tree.gd](../../scripts/ui/technology_tree.gd)**
   - 第 947 行 `var can_buy := not card.button.disabled` 显式标注为 `var can_buy: bool = not bool(card.button.disabled)`，修复 Godot 4.7.2 严格模式解析报错导致的 `MetaScreen` 加载失败。
3. **[tests/meta_screen_layout_regression.gd](../../tests/meta_screen_layout_regression.gd)** & **[.tscn](../../tests/meta_screen_layout_regression.tscn)**
   - 新增 63 项方案 B 专项回归测试：覆盖 1280×720 / 1600×900 / 1920×1080 单行顶栏高度与防折行防越界、三货币钱包图标、后勤与单位页零可见 `ProgressBar`、6 枚全局加成徽章严格单行横排、满级分段微刻度铺展宽度 ≥75% 卡片宽、弧形蓄能表盘与免费一键领取、3 列 9 项后勤升级与全 8 页签切换。

## 验证方法与范围

- **引擎与环境**：Godot 4.7.2 无头控制台（`Godot_v4.7.2-stable_win64_console.exe --headless`），隐藏窗口，独立 `%TEMP%` 隔离 `APPDATA` 存档，未触碰玩家存档。
- **实测结果**：
  - `tests/meta_screen_layout_regression.tscn`：**63 / 63 通过（0 失败）**；
  - `tests/skill_pool_ui_regression.tscn`：**71 / 71 通过（0 失败）**；
  - `tests/daily_free_draw_dot_regression.tscn`：**23 / 23 通过（0 失败）**；
  - `tests/progression_bookmarks_regression.tscn`：**16 / 16 通过（0 失败）**；
  - `tests/idle_duration_ui.tscn`：**`passed=true`**；
  - `tests/pool_demo_entry.tscn`：**`BASE_WALLET_ICONS_OK 3` / `HERO_TRAINING_PRICE_ICONS_OK 2` / `POOL_DEMOS_OK 40` / `POOL_TALENT_DEMOS_OK 16`**。
- **待验证范围**：有头实机窗口下 1280×720 / 1600×900 / 1920×1080 的整体配色层次、6 枚横向加成胶囊与满级 5 段金色微刻度的最终观感待用户实机确认；科技树 `_update_responsive_layout` 既有的 `Can't change orientation of HBoxContainer` 告警属既有科技树代码，不在本次驻防基地外框改动范围内。
