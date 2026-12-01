# 主菜单战役与遭遇战图标改版记录（2026-11-30）

- **现状定位**：`scripts/screens/hud_main_menu.gd` 中「战 役」与「遭遇战」两个入口按钮此前共用同一个 `MenuIcon.texture("banner")`（青色旗帜），视觉上完全重复。
- **实际改动**：
  - `scripts/ui/progression_icon.gd`：新增 `campaign`（绶带五角星军事勋章，显式配色 `#6ec6ff` 天青蓝）与 `skirmish`（交叉双剑，显式配色 `#ff7866` 绯红）两枚原生矢量图标；保留原有 `banner` 路径不删，避免兼容断裂。
  - `scripts/screens/hud_main_menu.gd`：「战 役」切换为 `"campaign"`，「遭遇战」切换为 `"skirmish"`，与同排「肉鸽远征」（暖橙 `compass`）及「战区指挥」（暖黄 `lock` / 翠绿 `expedition_map`）形成蓝/红/橙/黄绿四色区分。
  - `tests/campaign_menu_routes.gd`：补充 3 项主菜单图标绑定与像素互异断言。
  - 仓库根目录 `docs/CHANGELOG.md`（`v0.35`）与 `README.md` 同步登记本次改动与验证范围。
- **验证范围**：
  - 使用 Godot 4.7.2 控制台版（`Godot_v4.7.2-stable_win64_console.exe`）无头渲染 1:1 实寸与 4× 放大前后对比图核验像素清晰度与同排配色。
  - 在隔离存档目录下无头运行 `tests/campaign_menu_routes.tscn`：新增 3 项图标断言全通过，主菜单跳转战役与遭遇战路由断言通过，stderr 为空（同用例中 1 项既有基线「换关恢复原版配置」与本次图标改动无关）。
  - 待验证范围：有头实机窗口下主菜单整体排版与实际观感待试玩确认。
