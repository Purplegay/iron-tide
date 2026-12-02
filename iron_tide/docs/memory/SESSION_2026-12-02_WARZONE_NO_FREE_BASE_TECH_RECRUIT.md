# 会话交接：单机 SLG《铁潮：战区指挥》根治扫图/分流原地多基地 + 补回全局科技共享与覆盖范围大世界/场内快速造兵（2026-12-02）

## 1. 问题根因与用户诉求
1. **扫图与分流新战区凭空多出基地**：
   - V6~V9 无缝大世界重构后，`grand_world_host.gd:enter_sector()` 仅校验 `explored == true`，允许玩家直接进入纯卫星扫图、无己方部队/建筑/MCV 的敌占区；
   - `grand_sector_runtime.gd:setup()` 在 `has_snapshot == false`（首次进入战区）分支未区分开局总指挥部（霜港 `s_0_4`）与其他新战区，直接保留了 `battle.gd` 标准遭遇战默认生成的己方建造厂、电厂、兵营、矿场与采矿车；同时在 `has_snapshot == true` 分支对建筑为 `0` 的战区还会自动免费补刷 1 辆 MCV。结果无论扫图进图还是分流派兵进新战区，都会原地凭空多出一整套基地并在退回时永久写入快照。
2. **旧版“全局科技共享 + 基地/兵营/车厂覆盖范围 + 范围内快速补兵/进图造兵”漏迁至 V9**：
   - `tech_tree.gd` 已定义的 `mcv_range_bonus`（`1→2→3` 跳）、`tech_hops_bonus`（`2→3→4` 跳）与 `recruit_cost_mult` 未在 `grand_world_state.gd` 消费；
   - 后方建好的空指部/雷达、作战实验室、复制中心等全局科技建筑未共享进其他战区的 RTS 建造前置；
   - 大世界与场内均缺少按覆盖范围在指定前线战区直接快速出兵的入口。

## 2. 实际改动文件与机制
- [grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)：
  - 正式接入 `mcv_range()`（基础 1 跳 + `tech_mods().mcv_range_bonus`）与 `factory_range()`（基础 2 跳 + `tech_mods().tech_hops_bonus`）；
  - 新增 `sector_ally_building_ids()` 与 `global_tech_buildings()`，汇总全 108 格所有己方完好战区已建成的全局科技建筑（`GAAIRC`/`NARADR`/`GATECH`/`NATECH`/`YATECH`/`GASPYSAT`/`NAPSIS`/`NACLON`/`GAOREP`/`NAINDP`）；
  - 新增 `can_enter_sector()`：严格拦截纯卫星扫图、无己方编队/建筑/待空降 MCV/待注入增援的敌占区直接进图；
  - 新增 `_nearest_producer_hops()`、`sector_production_coverage()`、`covered_sectors_map()`：沿己方已解放/归属控制走廊做 4 邻接 BFS 判定任意已探索活跃战区是否处于己方建造厂/兵营/战车工厂覆盖范围内；
  - 新增 `recruit_catalog_for_sector()` 与 `recruit_unit_to_sector()`：在大世界覆盖范围内直接按全局科技解锁目录（同步接入科技树 `recruit_cost_mult` / `unit_cost_mult` 与苏军复制中心 75 折）向指定战区快速补兵或组建新编队，并写入到达队列；同步为 `quick_reinforce_army()` 补齐基地/车厂覆盖范围校验与到达队列登记。
- [battle.gd](../../scripts/world/battle.gd)：
  - 新增 `grand_shared_tech_ids: Array[String]`（仅在 `grand_sector_mode == true` 且 `owner_side == "ally"` 时生效，零影响普通遭遇战/战役/远征），分别接入 `owned_building_ids()` 与 `production_prereqs_ok()`，使后方建成的空指部/雷达/作战实验室等全局科技前置实时在全图任一战区 RTS 生效。
- [grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)：
  - **彻底根治白送基地**：`setup()` 在 `has_snapshot == false` 分支中，仅对霜港总指挥部（`sector_id == WorldGrid.home_sector_id()`）保留遭遇战默认初始基地与矿车；所有非老家新战区首次进图一律先执行 `_clear_side_entities("ally")` 清空默认白送建造厂/电厂/兵营/矿场/采矿车，严格只落地 `army_units`（无编队时回落 `pending_injected_units`）与付费空降的 `pending_airdrop_mcvs`，并自动将相机居中到我军登陆点；删除 `has_snapshot == true` 时建筑为 0 自动白送免费 MCV 的兜底逻辑；优化 `_primary_origin("ally")` 在无建筑时按存活单位→记录出生点 `_spawn_anchor` 锚定；
  - **场内全局科技共享 + 范围直造增援条**：在 `prepare_battle_request()`、`setup()` 与 `hot_resume()` 中实时同步 `_coverage`、`_recruit_catalog` 与 `world.grand_shared_tech_ids`；在 `GrandSectorTopBar` 下方新增可折叠紧凑横条 `GrandSectorRelayBar`（「📡 范围直造」），当战区处于后方基地/兵营/战车工厂覆盖范围内时，玩家进图无需本地建筑也可消耗实时战场军费 `world.funds` 直接花钱出兵进场（`spawn_relay_unit()`），退回大世界 100% 写入快照与编队。
- [grand_world_host.gd](../../scripts/warzone/grand_world_host.gd) & [grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd)：
  - `enter_sector()`、`_prewarm_hot_sector()`、`_enqueue_hot_prewarm()`、`_on_scout_clicked()` 与悬浮快捷条「进入原地图」按钮统一接入 `WorldState.can_enter_sector()`；
  - 悬浮快捷条 `sector_action_host` 抬头展示当前覆盖范围与全局科技标签，第二行新增带红警 Cameo 小图标与明码军费的「🏭 范围补兵」横排 `GrandRecruitBar`（超范围时提供一键「🔬 科技树升级范围」直达科技树弹窗），`GrandQuickReinforceBtn` 同步受覆盖范围门控；
  - `grand_world_canvas.gd` 新增 `covered_sector_ids`，为处于生产覆盖圈内的已探索战区绘制淡青内缘光框。
- [warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd)：
  - 新增第 17 组共 7 项端到端专项断言，完整覆盖纯扫图禁入、全局科技汇总、1 跳覆盖区大世界快速补兵出光棱坦克、超范围拦截与科技树「远程生产中继 I (`ind_tech_reach`)」跳数 +1、首次进入非老家战区零白送基地、场内共享高科前置解锁 `SREF`、以及场内 `GrandSectorRelayBar` 范围直造灰熊坦克并无损写回快照。

## 3. 验证结果与待确认范围
- Godot 4.7.2 无头模式 + 独立隔离存档实测（均 0 失败、0 脚本/着色器报错、退出码 0）：
  - [warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn)：**76 / 76 PASS**；
  - [warzone_v7_macro_regression.tscn](../../tests/warzone_v7_macro_regression.tscn)：**34 / 34 PASS**；
  - [main_menu_ui_regression.tscn](../../tests/main_menu_ui_regression.tscn)：**70 / 70 PASS**（合计 **180 / 180** 全绿）。
- 待有头实机试玩确认范围：大世界悬浮条第二行「🏭 范围补兵」Cameo 按钮排布、沙盘淡青生产覆盖圈观感，以及进入前线战区后顶栏下方 `GrandSectorRelayBar` 按钮宽度与折行适配。
