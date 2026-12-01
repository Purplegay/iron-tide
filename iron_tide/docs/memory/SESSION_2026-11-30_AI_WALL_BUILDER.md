# 会话记录：遭遇战 AI 围墙建造逻辑（原版 ProtectWithWall 三阵营实装）

- 日期：2026-11-30
- 版本基线：`v0.35`（`iron_tide/project.godot`）

## 一、现状核查（含尤里 AI 核查）

1. **原版《尤里的复仇》规则与数据依据**（`data/ra2/death.json` / `YrDeathRules`）：
   - 原版 `rulesmd.ini` 为三阵营共 12 座遭遇战核心建筑（加战役 `YACOMD`）标记了 `ProtectWithWall=yes`：
     - 盟军：`GACNST`（建造场）、`GATECH`（作战实验室）、`GACSPH`（超时空传送仪）、`GAWEAT`（天气控制机）
     - 苏联：`NACNST`（建造厂）、`NATECH`（作战实验室）、`NAIRON`（铁幕装置）、`NAMISL`（核弹发射井）
     - 尤里：`YACNST`（尤里建造场）、`YATECH`（尤里作战实验室）、`YAGNTC`（基因突变器）、`YAPPET`（心灵控制器）
   - 原版零售 `rulesmd.ini` 默认关闭了 `AIBuildsWalls=no`；本仓库战役脚本 `campaign_house_economy.gd` 维持该设定不改原版手绘战役关。
2. **改动前本仓库遭遇战 AI 与尤里 AI 现状**：
   - 简单～凶残2（难度 `0..5`）的三阵营遭遇战 AI 完全没有围墙建造逻辑；仅难度 6（凶残3）在 `brutal_three.gd` 中开局免费瞬间围建造厂，并在部署步兵两翼补 1 块掩体。
   - **尤里 AI 围墙缺口与 bug**：尤里已具备完整围墙定义 `GAFWLL`（造价 100、前置 `YABRCK`、`data/yr_yuri.json`），但 `battle.gd` 的 `YURI_EQUIVALENT`/`SOVIET_EQUIVALENT` 未登记 `GAWALL` 映射，且 `brutal_three.gd::wall_id()` 仅判 `soviet -> NAWALL` 否则 `GAWALL`，导致凶残3 尤里开局刷出盟军围墙而非 `GAFWLL`。
   - **连带发现的配额隐患**：`retail_skirmish.gd`（`ground_defense`、`airfield`）、`skirmish_tactics.gd`（`air_defense_order`）及 `house_ai.gd` 的精炼厂配额均直接拿 `owned.size()`（含围墙）乘比例，AI 一旦建墙就会反向撑爆炮塔/防空/矿场配额。

## 二、实际改动

1. **新增 [scripts/world/ai_wall_builder.gd](../../scripts/world/ai_wall_builder.gd)**：
   - 三阵营围墙映射：`allied -> GAWALL`、`soviet -> NAWALL`、`yuri -> GAFWLL`（虫群与简单难度 `difficulty == 0` 禁用）。
   - 直接读取 `YrDeathRules` 的原版 `protectwithwall=yes` 标记，按「超级武器 → 作战实验室 → 建造厂」优先级选址。
   - 前置与预算门槛：要求普通及以上难度（`difficulty >= 1`）、非低电、已建成精炼厂与战车工厂及本阵营兵营、防御队列空闲且防空/炮塔配额已满足；资金须高于 `max(Economy.reserve, Power.reserve) + max(200, 2*wall_cost)`，且 `HouseAI` 下单围墙不占用 `defense_reserve`，绝不挤压造兵或主线建筑预算。
   - 选址与自动连墙：根据建筑真实占地 AABB 计算紧邻 40px 网格外圈；对超 5 格长边按 `<= 5` 格步长自动插分段锚点，优先朝向敌方且可与已有同型围墙在 2–5 格畅通直线内即时连墙的锚点；交付锚点后调用 `bridge_perimeter()` 复用 `WallArt.plan` 自动连齐直线围墙并逐段真实扣费。
   - 通道保护与近敌暂缓：`site_check()` 严格避开 `BaseAccess.lanes` 兵营/战车厂/精炼厂 200px 出入口通道与非 HQ 生产建筑 65px 保护区（避免误用 `Routes.placement_ok` 拦住合法合龙围墙）；160px 内有己方可见敌方作战单位时暂缓拍墙，威胁清除且围墙受损缺口后自动补修；无临时阻塞且已围满时按 `[nav_epoch, wall_cells.size(), side_count, targets.size()]` 轻量缓存避免空扫。
2. **接入单 AI、多房 AI、凶残3 与配额修正**：
   - [scripts/world/skirmish_ai.gd](../../scripts/world/skirmish_ai.gd)：交付就绪围墙扩至全部难度，区分 `ai_wall_intent`（`"perimeter"` 与凶残3 `"cover"`），无可放点时全额退款清队列，防御空闲时接入 `WallBuilder.request_wall()`，落地后触发 `WallBuilder.bridge_perimeter()`。
   - [scripts/world/house_ai.gd](../../scripts/world/house_ai.gd)：`prepare_air_defense()` 在防空/炮塔/凶残3掩体之后接入 `WallBuilder.house_wall_order()`（`defense_reserve` 返回 `0.0`），`place_ready_construction()` 为围墙任务提供安全重选/退款兜底（绝不回退到基地随机空地拍孤墙）与落地自动连墙；精炼厂配额改用 `Retail.structure_count(owned)`。
   - [scripts/world/brutal_three.gd](../../scripts/world/brutal_three.gd)：修复 `wall_id()` 使尤里凶残3正确使用 `GAFWLL`，并为 `request_cover()` 写入 `ai_wall_intent = "cover"`。
   - [scripts/world/battle.gd](../../scripts/world/battle.gd)：`YURI_EQUIVALENT` 与 `SOVIET_EQUIVALENT` 补齐 `"GAWALL":"GAFWLL"` / `"GAWALL":"NAWALL"`。
   - [scripts/world/retail_skirmish.gd](../../scripts/world/retail_skirmish.gd) 与 [scripts/world/skirmish_tactics.gd](../../scripts/world/skirmish_tactics.gd)：新增 `Retail.structure_count(owned)` 排除围墙，防止建墙撑爆防空、地面炮塔与机场配额。
3. **新增回归测试**：
   - [tests/ai_wall_builder_regression.gd](../../tests/ai_wall_builder_regression.gd)、[tests/ai_wall_builder_regression.tscn](../../tests/ai_wall_builder_regression.tscn)，并登记至 [tests/run-navigation-building.ps1](../../tests/run-navigation-building.ps1)。

## 三、验证范围与结果

- **已验证（Godot 4.7.2 无头隔离存档，零失败零报错）**：
  - `ai_wall_builder_regression`：**41/41**（盟/苏/尤三阵营单 AI 付费队列+锚点自动连墙+精确逐段扣费、排除围墙配额计数、简单难度禁用、缺厂禁用、防空/炮塔优先于围墙、尤里心灵控制器优先于建造厂围墙与战损缺口补修、苏联近身敌军暂缓与零侵入工厂/矿场通道、多房 `HouseAI` 尤里+苏联独立建墙及中途 `BattleSaves.Snapshot` 存读档续航、凶残3 尤里正确开局刷 `GAFWLL` 零 `GAWALL`）
  - `brutal_three_regression`：**104/104**
  - `ai_wall_clearance_regression`：**104/104**
  - `ai_base_access_regression`：**52/52**
  - `wall_regression`：**1,424/1,424**
  - `retail_skirmish_regression`：**30/30**
  - 合计 **1,755/1,755** 项断言全通过。
- **待实机验证范围**：
  - 有头实机长局遭遇战（盟/苏/尤各难度、多房混战与复杂地形图）下 AI 围墙建造节奏、美观度与攻防对抗手感待玩家试玩确认。
