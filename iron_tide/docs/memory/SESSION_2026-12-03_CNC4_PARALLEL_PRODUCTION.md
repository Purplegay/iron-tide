# C&C4 爬行者「步兵 / 载具 / 空军」多轨并行建造

- 日期：2026-12-03
- 版本：`v0.38`（以 `iron_tide/project.godot` 为准）

## 背景与需求

RA2 / 尤复 / RA3 的步兵、载具、空军分别归属兵营、战车工厂、机场三座建筑，天然支持同时建造；而 C&C4 GDI 每方仅有一座爬行者基地（`C4GDI_CRAWLER` / `C4GDI_CRAWLER_DEF` / `C4GDI_CRAWLER_SUP`），承担全部单位产线。此前 `Parallel` 并行队列仅对已研究局外科技 `joint_ra2_production` 的 `GAWEAP` / `NAWEAP` 生效，且仅区分 `vehicle` / `air` 两条轨道，导致 C&C4 在侧栏「步兵」「载具」「空军」三个页签间下单时仍被串行阻塞。

## 实际改动

1. **三轨并行队列核心**（`scripts/buildings/parallel_production.gd`）
   - 新增 `is_cnc4_crawler(b)`，在 `enabled(b)` 中为全部 C&C4 爬行者（`GameData.CNC4_CRAWLER_BUILDINGS`）默认开启多轨并行，无需依赖 RA2 局外科技 `joint_ra2_production`；保持 RA2 战车工厂的既有科技开关语义不变。
   - `lane(uid)` 改用 `GameData.unit_production_category(ud)`（`support` 归入 `vehicle`），与 HUD `_cat_match()` 完全一致，统一支持 `infantry` / `vehicle` / `air` / `naval` 独立轨道。
   - 新增 `heads(b) -> Array[String]` 收集全部活跃轨道队首；扩展 `category_head(b, category)` 支持 `infantry` / `vehicle` / `air` / `naval` 四类页签独立取首。

2. **建筑推进、状态与进度绘制**（`scripts/buildings/building.gd`）
   - `_tick_unit_queues(delta)` 改用 `Parallel.heads(self)`，解除原 2 轨 `break` 限制，单帧内同时推进步兵、载具、空军三条轨道；地面步兵与载具同时完工时继续由 `ProductionExit` 门洞 `DOOR_ROLLING` 依序滚出，空军直接升空互不阻塞。
   - `is_cnc4_producing()` 改为检查所有活跃轨道队首，任意一条未暂停即保持生产活跃态。
   - 建筑底部生产进度条在多轨同时建造时改为叠排显示（步兵绿 / 载具青 / 空军天蓝），单轨保持原样式。

3. **在途资金、收起退款与 UI 提示**
   - `scripts/world/skirmish_tactics.gd`：`committed()` 对启用并行生产的建筑按轨道扣减已付金额。
   - `scripts/world/construction_repack.gd`：收起 C&C4 爬行者变回 MCV 时全额退还所有在造轨道的 `total_production_paid()` 并清理队列，避免多轨在造资金损失（不影响传统建造场保留 `struct_queue` 的既有规则）。
   - `scripts/ui/production_factories.gd`：C&C4 爬行者工厂栏标题提示「并行生产 · 步兵／载具／空军可同时建造」。

## 测试方法与验证范围

- 引擎：`C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`，无头模式、隐藏窗口、独立隔离 `%TEMP%\CodexIronTideValidation_*` 存档。
- 已实测通过：
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：`CNC4_EXIT=0`，`errors=0`，0 stderr。新增 7.15 节覆盖支援爬行者经真实 HUD 切「步兵」「载具」「空军」三页签同时下单、单帧三轨同步推进与精确扣费、页签独立队列显示、单独暂停与取消退款、三轨完工门洞依次滚出不卡死、单轨满 9 项不阻塞另两轨，以及三轨生产中收起爬行者全额退款。
  - `res://tests/joint_production_regression.tscn`：`JOINT_EXIT=0`，主进程与 `--cold` 冷读档进程均 `failed=0`，0 stderr（验证 RA2 双轨与旧存档兼容无回归）。
  - `res://tests/sold_production_regression.tscn`：`SOLD_EXIT=0`，`110/110`，`failed=0`，0 stderr。
- 未验证 / 待实机确认：
  - 有头实机界面下三轨同时建造时的建筑脚下叠排进度条观感、多页签切换手感与爬行者舱门连续出兵节奏待试玩确认。
