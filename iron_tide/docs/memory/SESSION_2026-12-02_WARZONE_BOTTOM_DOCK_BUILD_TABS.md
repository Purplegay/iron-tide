# 会话交接：单机 SLG《铁潮：战区指挥》移除悬浮条「范围补兵」横排并迁入最底栏分页签建造（2026-12-02）

## 1. 用户诉求
- 移除大世界选中战区悬浮操作条（`GrandSectorActionBar`）中横向排开的「🏭 范围补兵」第二行按钮栏（过宽遮挡周边沙盘格子）。
- 改为保留「进入原地图在战区内部建造」的同时，在大世界最底下一栏全宽指挥坞（`GrandBottomDock`）中区通过分页签方式进行范围建造。

## 2. 实际改动文件与机制
- [grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)：
  - **移除悬浮操作条第二行 `GrandRecruitBar`**：删除 `sector_action_host` 中的「🏭 范围补兵」按钮横排与超范围提示行，使 `GrandSectorActionBar` 回归紧凑两行（战区态势/覆盖标签行 + 核心操作按钮行），大幅收窄且不遮挡沙盘。
  - **底部指挥坞中区分页签建造**：新增状态字段 `_bottom_dock_tab`（`"army"` | `"infantry"` | `"vehicle"`）、`set_bottom_dock_tab()` 与 `_short_recruit_lock_label()`；在 `GrandBottomDock` -> `GrandSplitPanel` 顶行新增三枚清晰页签按钮 `GrandDockTabs`：
    - `📋 驻军分流`（`GrandDockTab_army`，默认）：保留原有 4×3 迷你小图旁选中编队兵种 Cameo 卡片与 `+/-` 分流，点击 4×3 小地图格子预选分流时自动切回该页签；
    - `🪖 步兵建造`（`GrandDockTab_infantry`）：按步兵类别展示红警 Cameo 建造卡片（`132×68`，含 Cameo 图、中文名、明码军费 `$N`、单键 `建造 $N` / 琥珀色 `军费不足` / 暗灰前置短原因及完整 tooltip）；
    - `🛡 载具建造`（`GrandDockTab_vehicle`）：按载具类别展示装甲载具 Cameo 建造卡片，点击建造扣费出兵后停留在当前建造页签便于连点；
    - 当选中已探索己方/争夺战区但超出生产覆盖范围时，在底栏建造页签内优雅展示超范围说明、`🔬 科技树升级范围`（`GrandUpgradeRangeBtn`）及可进图时的 `🔍 进图建造`（`GrandEnterBuildBtn`）直达战区内建造。
  - **保留战场内部建造通路**：进入战区后原有右侧建造栏与顶栏下方可折叠「范围直造」条完整保留，形成「大世界底栏分页签快造 + 进战区内部实战建造」双入口。
- [warzone_v7_macro_regression.gd](../../tests/warzone_v7_macro_regression.gd) & [warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd)：
  - 新增并更新专项断言，校验悬浮条无 `GrandRecruitBar`/`GrandRecruitBtn_*`/`GrandUpgradeRangeBtn`、底栏具备三枚分页签、切换步兵/载具精准过滤兵种卡片、点击底栏载具卡真实扣费加兵且保持当前页签、点击 4×3 小地图自动切回驻军分流页签，以及超范围战区在底栏建造页签展示升级范围入口。

## 3. 验证结果与待确认范围
- 同时修复 [cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd) 中 6 处 GDScript 严格类型推断与 `auto_w.gd` 函数名错误（`jumping`/`ready`/`delta`/`dist` 显式类型标注，`disabled_for_testing()` → `benchmark_suppressed()`、`enabled_for()` → `enabled()`）。
- Godot 4.7.2 无头模式 + 独立隔离存档实测全绿（均 0 失败、0 SCRIPT ERROR）：
  - [warzone_v7_macro_regression.tscn](../../tests/warzone_v7_macro_regression.tscn)：**58 / 58 PASS**；
  - [warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn)：**107 / 107 PASS**（合计 **165 / 165 全绿**）。
- 待有头实机试玩确认范围：不同分辨率（1280×720 / 1600×900 / 1920×1080）下底部指挥坞三页签按钮间距、建造卡片高度与文字排布观感，以及悬浮条收窄后在 108 格沙盘上的避让表现。
