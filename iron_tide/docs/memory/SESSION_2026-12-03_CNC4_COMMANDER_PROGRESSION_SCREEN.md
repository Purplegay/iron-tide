# C&C4 GDI 指挥官养成独立界面外置、全量原版图标与随等级自动激活（2026-12-03）

## 1. 背景与目标
- 原先 C&C4 GDI 指挥官授权直接以无图标纯文字 `MenuButton`（`scripts/ui/cnc4_commander_menu.gd`）挂在遭遇战大厅 `lobby.gd` 中，且未中文化尚未实装的单位/建筑/升级/技能资产名（直接显示 `GDIInfantryJ`、`GDIStructureB`、`GDIAircraftO` 等），并且需要手动逐项点击「免费领取」。
- 本次按玩家需求将其重构为**外置独立养成界面**（主菜单「基地与养成」直接进入，大厅提供跳转入口），为全部 106 项 GDI 授权与局内研发菜单补齐正版 C&C4 官方原版图标及中文目录，并将「免费领取」改为**随指挥官等级自动激活**。

## 2. 实际改动与查实机制
- **官方原版图标与 CSF 目录提取（`../tools/cnc4/extract_commander_icons.mjs`）**：
  - 逐项核对 EA 官方 XML（`GDI/Units/*.xml` / `GDI/Structures/*.xml` 的 `ButtonImage`、`GlobalData/upgrade.xml` 的 `GDIIconImage`、`PlayerProgression/EntitlementPlayerPowers.xml` 的 `ButtonImage`）与 `English.big` 内 `gamestrings.csf`（解析 7,427 条官方词条）。
  - 从 `StaticStream.big` / `GlobalStream.big` 的 `PackedTextureImage` 提取 71 枚新增官方 PNG 至 `iron_tide/assets/cnc4/gdi/ui/entitlements/`，与既有 16 项已实装单位/建筑 `button.png` 及 `tech_t1..3.png` 合计去重 90 枚，实现 106/106 GDI 授权 **0 缺失图标**；参考提取清单归档至 `../refs/cnc4-gdi/commander_entitlement_catalog.json`（不污染游戏仓源码目录，且不破坏 `compile_commander.py` 对 `data/cnc4_commander.json` 的纯 XML 校验）。
- **随等级自动激活规则与中文目录（`scripts/rules/cnc4_commander.gd`、`scripts/rules/cnc4_commander_catalog.gd`）**：
  - `Commander.owned(eid)` 改为直接按 `level(row.faction) >= int(row.level)` 判定，达到等级阈值立即自动激活全部对应单位、防御建筑、科技升级与支援技能授权，彻底免去手动逐项领取，且旧档/新档经验恢复 100% 一致；同步更新 `production_reason()` / `upgrade_reason()` 的未解锁提示文案为「需要 GDI 指挥官达到 Lv.X 自动激活」。
  - `cnc4_commander_catalog.gd` 建立全部 103 个唯一 GDI 资产（覆盖 106 项授权）的中文名称、中文说明、原版图标路径缓存、类别判定（`unit`/`structure`/`upgrade`/`power`）、已实装判定（`is_playable`）、已激活统计（`stats`）与经验进度（`xp_progress`）。
- **独立指挥官养成界面（`scenes/cnc4_commander.tscn`、`scripts/screens/cnc4_commander_screen.gd`）**：
  - 顶栏含返回按钮（支持返回主菜单或返回遭遇战大厅）、GDI 徽标、指挥官等级/经验条胶囊、总已激活进度与「升级自动激活 · 已实装 M/N」徽章（已彻底移除旧手动领取按钮）。
  - 中部提供 20 级可点击等级轨道（高亮已自动激活等级与未解锁等级）、4 枚带官方爬行者/GDI 图标的职业页签（全部/进攻/防御/支援，显示各系 `已激活/总数`）、分类筛选及「仅看已实装」/「仅看已激活」开关。
  - 卡片网格按视口宽度自适应 2/3/4 列，每张卡片展示 60×60 官方原版图标 + `Lv.X` 角标、中文名称、职业/已实装标签、局内升级点消耗、中文说明及「✓ 已自动激活」/「Lv.X 自动激活（差 Y XP）」状态条。
- **主菜单外置入口、大厅跳转与局内研发图标化**：
  - `scripts/screens/hud_main_menu.gd`：在右栏「基地与养成 · PROGRESSION」网格下方新增通栏入口 `Cnc4CommanderMenuButton`（「指挥官养成」，内嵌 GDI 徽标图标与随 `Events.meta_changed` 实时刷新的 `Lv.X · 已激活 M/106` 徽章）。
  - `scripts/screens/lobby.gd`：移除旧 `MenuButton`，替换为带 GDI 徽标图标的 `Cnc4CommanderLobbyButton` 按钮（显示 `GDI 指挥官养成 · Lv.X（M/106）`），点击进入独立养成界面并记录返回大厅标记。
  - `scripts/ui/cnc4_commander_menu.gd`：战场内爬行者面板「单位研发」下拉菜单同步接入 `Catalog.icon_texture()` 与 `Catalog.display_name()`，使用 `add_icon_item` + 24px 图标上限，彻底消除原始内部资产 ID。

## 3. 验证范围与结果
- **资源无头导入**：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` 退出码 0，0 ERROR / 0 WARNING，71/71 新增图标生成完整 `.import`。
- **隔离 `APPDATA` 无头回归**（`%TEMP%\CodexIronTideValidation\...`，隐藏窗口）：
  - `res://tests/cnc4_commander_screen_regression.tscn`：**30 / 30 全绿，0 失败，0 STDERR**（校验 106 项图标与中文名/说明、去重 90 枚图标、0 XP 下 Lv.1 自动激活而 Lv.2 未激活、主菜单外置入口与已激活徽章、大厅移除旧 `MenuButton`、1280×720 与 1600×900 排版无溢出、全界面零手动「领取」按钮、升至 Lv.2 自动激活实时刷新、筛选及局内菜单图标）。
  - `res://tests/main_menu_ui_regression.tscn`：**70 / 70 全绿，0 失败，0 STDERR**（已将「指挥官养成」纳入 22 项入口矩阵，验证 1600×900 零溢出、零裁剪、零重叠）。
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：**756 / 756 全绿（`FAIL=0, CNC4_GDI_DONE errors=0, STDERR: NONE`）**（含升级到 Lv.2 自动激活及隔离存档重载恢复断言）。
- **未验证/待试玩范围**：
  - 有头窗口实机视觉观感（1280×720 / 1600×900 / 1920×1080 字体清晰度、卡片滚轮流畅度与主菜单双栏视觉平衡）待玩家试玩确认。
