# 会话交接：单机 SLG《铁潮：战区指挥》基地覆盖范围内开放远程建建筑/防御与初始地固定建造空间（2026-12-02）

## 1. 背景与机制需求
- 此前 V9 中「基地覆盖（`基地本区(覆N格)` / `基地距X格(覆N格)`）」仅用于开放大世界与场内的「范围造兵」，进入非老家覆盖战区时由于本地没有实体建造厂，既无法解锁右侧建筑/防御页签，也没有可落地的初始建造区域。
- 本轮按玩家确认的口径完整打通：
  1. **基地覆盖即可远程建造建筑/防御**：只要战区处于后方己方建造厂（`GACNST`/`NACNST`/`YACNST`）的覆盖跳数范围内（`in_base == true`，包含前线交战区与已解放战区），进入战区无需本地部署 MCV 即可使用右侧原版建筑/防御栏施工，建成建筑退回大世界后 100% 持久写回战区快照。
  2. **初始地固定建造空间**：以战区固定初始登陆锚点 `_spawn_anchor` 为中心提供 `7.5` 格延伸（含 `3×3` 格核心落脚垫，总计约 `18×18` 格中等前沿落脚区，小于实体建造厂的 `12` 格），自动揭开该区迷雾并绘制翠绿全息边界外框与标牌；放下一座建筑后可按红警邻接规则继续向外扩张，部署本地 MCV 后自动隐藏提示框；**不随手动「设出生点」偏移**，防止直接偷塔。
  3. **前置共享与各图独立电力**：共享覆盖到的后方建造厂、兵营、战车厂、矿场前置（可直接建造电厂、碉堡/哨戒炮、爱国者/防空炮、战车厂等）与全图全局科技建筑；**严禁共享发电厂与电力**，每个战区严格独立计算本图发电与耗电（直接拍爱国者等耗电建筑会立刻触发本图低电力，需在本图拍电厂供电，同时兵营/矿场/光棱塔/磁暴线圈等显式依赖 `POWER` 前置的建筑需先在本图建电厂），为后续跨图供电类 Buff 留出干净边界。
  4. **超范围严格拦截**：超出后方基地覆盖格数的远方战区不开放远程建造、不提供初始建造空间，仍需空降/展开 MCV 推进基地覆盖圈。

## 2. 实际改动文件
- [grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)：
  - 新增 `REFINERY_IDS := ["GAREFN", "NAREFN", "YAREFN"]`；
  - `sector_production_coverage()` 新增 `can_remote_build`、`base_building_ids`、`bar_building_ids`、`wf_building_ids`、`in_refinery`/`ref_hops`/`ref_source`/`refinery_building_ids`（不包含电厂）。
- [battle.gd](../../scripts/world/battle.gd)：
  - 新增 `grand_remote_build_anchor: Vector2` 与 `grand_remote_build_reach_cells: float`（仅在 `grand_sector_mode == true` 时生效，普通遭遇战/战役/远征零影响）。
- [build_range_preview.gd](../../scripts/world/build_range_preview.gd)：
  - 新增 `GRAND_REMOTE_PAD_HALF_CELLS := 1.5`，在 `placement_zones()` 中为 `grand_sector_mode` 下已启用 `grand_remote_build_reach_cells > 0` 的盟军追加固定初始地建造区域，与地形/水域/矿点/单位碰撞校验及建造预览网格完全复用同一套底层逻辑。
- [fog_of_war.gd](../../scripts/world/fog_of_war.gd)：
  - 在 `rebuild()` 中为启用初始建造空间的 SLG 战区自动揭示该初始建造空间周边视野（`reach + 2.0` 格），确保已解放空战区进图亦能看清可建空地。
- [grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)：
  - 新增 `REMOTE_BUILD_REACH_CELLS := 7.5`、`has_local_ally_yard()`、`has_remote_build_zone()`；
  - 调整 `setup()` 调用顺序使 `_apply_shared_tech_to_world()` 在 `_spawn_anchor` 与快照建筑落地之后执行，并在 `hot_resume()` 覆盖变化时同步触发 `fog.rebuild()`；
  - `_apply_shared_tech_to_world()` 在 `can_remote_build == true` 时将覆盖到的建造厂/兵营/车厂/矿场前置注入 `world.grand_shared_tech_ids`（严禁电厂），并在 `base_hops > 0` 且无本地建造厂时将 `world.grand_remote_build_anchor` 锚定到 `_find_land_pos(_spawn_anchor)`；
  - `SpawnBeacon._draw()` 在 `has_remote_build_zone()` 为真时绘制翠绿透明外框、四角强化角标与「基地覆盖 · 初始建造区（电力本图独立）」标牌；顶栏范围直造条标签同步标注「基地N跳(可建)」。
- [grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)：
  - 悬浮条「基地本区/基地距N格」覆盖按钮 Tooltip 同步补充远程建建筑/防御、初始地建造空间与各图电力独立说明。
- [warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd)：
  - 新增第 22 组 4 项端到端回归断言，覆盖：1 跳覆盖区 `can_remote_build` 与共享前置（不含 `GAPOWR`）、初始地固定建造空间（迷雾揭示且不随自定义出生点偏移）、直接远程建造爱国者导弹触发本图独立缺电→补建本图电厂恢复电力并解锁兵营→超区放建筑拦截→退图无损写回快照 `["NASAM", "GAPOWR"]`，以及超范围战区 `s_11_8` 严禁远程建造与零建造空间。

## 3. 验证结果与待确认范围
- Godot 4.7.2 无头模式 + 独立隔离存档（`CodexIronTideValidation_*`）实测：
  - [warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn)：**107 / 107 PASS（0 失败，0 SCRIPT ERROR）**；
  - [warzone_v7_macro_regression.tscn](../../tests/warzone_v7_macro_regression.tscn)：**58 / 58 PASS（0 失败，0 SCRIPT ERROR）**；
  - [warzone_enemy_marks_regression.tscn](../../tests/warzone_enemy_marks_regression.tscn)：**20 / 20 PASS（0 失败，0 SCRIPT ERROR）**（合计 **185 / 185** 全绿）。
- 待有头实机试玩确认范围：战区初始地「基地覆盖 · 初始建造区」翠绿角标框与建造选址绿格叠加观感，以及前线交战区利用初始建造空间抢拍防塔/电厂的节奏与手感。
