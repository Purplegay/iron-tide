# 单机 SLG《铁潮：战区指挥》顶栏军费悬停明细与大地图/小地图资产定位标注（2026-12-02）

## 实际改动

1. **统一战区经济与己方核心资产查询**（`scripts/warzone/grand_world_state.gd`）：
   - 新增 `sector_ally_assets(st, sid)`：汇总单战区己方 `harvesters`（采矿车）、`refineries`（矿场）、`const_yards`（建造厂）、`barracks`（兵营）、`war_factories`（战车工厂）与 `mcvs`（机动基地车，通过 `maxi(army_mcvs, snap_mcvs) + pending_airdrop_mcvs` 杜绝快照与驻留编队重复计数）。
   - 新增 `sector_assets_compact_text(st, sid)`、`economy_summary(st)` 与 `economy_tooltip_text(st)`：统计全 108 战区采矿车/矿场总数、各战区分布与每回合产出、全局倍率（军衔/科技/Buff/事件）及全图后勤概览（MCV/建造厂/兵营/战车厂）。
   - 细化 `_classify_building_icon()` 将兵营（`GAPILE`/`NAHAND`/`YABRCK`）独立归类为 `"barracks"`（不再并入战车工厂）；首发老家默认 4×3 图标同步包含建造厂、兵营、矿场、采矿车；`refresh_sector_macro_icons()` 同步区分编队与待注入队列中的 MCV 与采矿车且累加待空降 MCV 数量。
2. **顶栏军费悬停提示与中央战区条资产摘要**（`scripts/warzone/grand_world_host.gd`）：
   - 为顶栏 `GrandFundsLabel`（`军费 $X (+$Y/回)`）开启 `mouse_filter = Control.MOUSE_FILTER_STOP`、`CURSOR_HELP` 并挂载 `WorldState.economy_tooltip_text(state)`（同步为 `GrandRankLabel` 补齐 `MOUSE_FILTER_STOP` 修复原 `Label` 默认忽略鼠标导致悬停提示不弹的问题）。
   - 在地图中央悬浮战区条补充本区己方资产紧凑摘要（`🏗 MCV×N · 建造×N · 兵营×N · 车厂×N · 矿场×N · 矿车×N`）。
3. **大地图独立方形小地图格子、右上角 108 格战略雷达与底部 4×3 战区小地图三端标注**（`scripts/warzone/grand_world_canvas.gd`、`scripts/warzone/grand_sector_minimap.gd`）：
   - `grand_world_canvas.gd` 新增 `_draw_sector_asset_badges()`：在每个已探索独立方形小地图格子底缘内侧绘制紧凑 Cameo 资产标牌条（`MCV` 金框脉动、`基` 琥珀、`兵` 青蓝、`厂` 钢蓝、`矿N` 浅绿、`车N` 翠绿），远景缩放自动退化为高对比彩色微块且不压盖铭牌与兵牌；`_icon_cameo_id()` 补齐 `"barracks"` → `GAPILE`/`NAHAND`。
   - 右上角 108 格战略雷达（`_draw_world_radar_minimap()`）按统一 `_radar_inner_rect()` 在每个已探索格子内点亮三类资产微标（左上金菱 `MCV`、右上琥珀/青块 `建造/兵营/车厂`、左下翠绿块 `矿车/矿场`），底部新增微图例，鼠标悬停雷达格时在下方实时浮出战区名与详细资产清单。
   - `grand_sector_minimap.gd` 为 4×3 战区小地图 Cameo 补齐分色边框、中文短标/数量徽标与悬停格子动态 `tooltip_text`。
4. **顺手修复同仓库编译阻塞**（`scripts/warzone/grand_sector_runtime.gd`）：
   - 将 L846/L848 无类型 `world.buildings.size()` 引起的 `:=` 推断报错显式标为 `int` / `bool`。

## 验证范围

- **无头隔离存档回归（Godot 4.7.2）**：
  - `tests/warzone_v7_macro_regression.tscn`（新增 12 项专项断言，含单区矿场/采矿车分档计息上限与超额封顶、点击基地/兵营/车厂覆盖按钮切换按钮白框与大地图/雷达白框范围高亮）：**53 / 53 PASS，0 FAIL**（本次改动脚本 0 SCRIPT ERROR）；
  - `tests/warzone_mid_exit_autosave_regression.tscn`：**15 / 15 PASS，0 FAIL，0 SCRIPT ERROR**；
  - `tests/warzone_enemy_marks_regression.tscn`：**20 / 20 PASS，0 FAIL，0 SCRIPT ERROR**；
  - 注：`tests/warzone_grand_world_regression.gd:835` 因同仓库另一处并行改动存在重名变量 `all_secs` 解析错误未在本次一并修改，待对应改动收口后复跑。
- **待验证范围**：有头实机下顶栏 `GrandFundsLabel` 悬停提示排版、大地图各缩放倍率下方块内 Cameo 资产条及右上角 108 格雷达悬停浮框的实际视觉密度与观感待试玩确认。
