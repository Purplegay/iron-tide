# 会话记录：2026-12-01 单机 SLG 科技全局覆盖 + 车厂/兵营/船厂建造范围

## 需求目标
- **SLG 科技全局覆盖**：科技类建筑（空指部/雷达 `radar`、作战实验室 `tech_lab`、间谍卫星/复制中心 `spy_clone`）全战区建成 1 座即全图覆盖，不再限制 3~4 跳半径；
- **车厂 / 兵营 / 船厂具备建造范围**：新增第 13 类基地建筑「造船厂」（`shipyard`：`GAYARD`/`NAYARD`）与 6 种盟/苏海军主力战舰，战车工厂、前线兵营、造船厂各自具备独立可升级的局部建造范围（默认 2 跳 → 科技树 3→4 跳，船厂干船坞改造再 +1 跳）。

## 实际改动入口
- `scripts/warzone/world_map.gd`：`MAX_FACILITY_SLOTS` 12 → 13，`FACILITY_ORDER` 新增 `shipyard`，新增 `PRODUCTION_FACILITIES`、`GLOBAL_TECH_FACILITIES`、`NAVAL_UNIT_IDS` 与 `is_global_tech_facility()` / `is_production_facility()` / `is_naval_unit()`；`radar`/`tech_lab`/`spy_clone` 标记 `global_tech = true`；`RECRUIT_CATALOG`、`UNIT_POWER`、`UNIT_UPKEEP` 新增盟军 `DEST`/`AEGIS`/`CARRIER` 与苏军 `SUB`/`HYD`/`DRED`；同步更新 `DEFENSE_CATALOG` 高阶防御文案。
- `scripts/warzone/armory.gd`：`BUILDING_MODS` 新增 `shipyard` 2 选 1 改装（`sy_drydock` 远洋联合干船坞：船厂建造范围 +1 跳 & 舰船造价 -15%；`sy_bombard` 舰炮岸轰火力支援：舰船攻击 +20% & 对敌基地/军营 +25%），`UNIT_PROFILES` 补齐 6 种海军舰船前线/中坚/后排定位与专属改造（共 13 类建筑 26 项改装、34 种单位改造），`compute_armory_effects()` 聚合海军与船厂词条。
- `scripts/warzone/tech_tree.gd`：同步更新「预制钢构模块」「远程生产中继 I」「前沿基地集群」说明（覆盖车厂/兵营/造船厂建造范围）。
- `scripts/warzone/rules.gd`：新增 `global_tech_source_node()` / `has_global_tech()`；更新 `tech_coverage_check()` 对科技建筑直接按全局判定、对车厂/兵营/船厂严格按 `production_range()` 判定；更新 `node_can_recruit_hub()`、`node_recruit_coverage()`、`unit_prod_facility()`、`unit_production_coverage_check()`（海军舰船必须位于造船厂建造范围内，MCV 不替代船厂）、`nearest_recruit_base()` 与 `preview_auto_resolve()`（雷达电子战火控全局生效 + 海军改造战力）。
- `scripts/warzone/manager.gd`：`can_recruit_at_base()` 透传 `global_tech` 并支持 `shipyard`；`_recruit_unit_cost()` 将苏军复制中心 75 折改为 `Rules.has_global_tech(s, "spy_clone")` 并接入海军造价折扣；`prepare_battle_request()` 在参战部队含海军单位或节点建有船厂时自动切入 `river_delta` 水道战场；回合末防御战 `has_prod` 纳入 `shipyard`。
- `scripts/warzone/battle_runtime.gd` & `scripts/warzone/defense_editor_runtime.gd`：接入 `shipyard`（`GAYARD`/`NAYARD`）水域投影与战损回写、海军舰船水域列阵部署（`_find_naval_building_spot` / `_find_naval_spawn_spot`）及 `naval_atk_mult` 实战加成；实景布防编辑器同步全局科技标签。
- `scripts/warzone/map_canvas.gd` & `scripts/warzone/screen.gd`：大地图覆盖网新增「全局科技 + 车厂/兵营/船厂/MCV 局部建造范围」顶部图例条，节点合并显示多厂建造范围（如 `车·兵·船 1/2跳`），不再把雷达/实验室画成 3 跳限制圈；同步更新招募/基地建设/布防/科技树/军工改造局/悬浮快捷栏全部文案与状态标注。
- `tests/warzone_tech_buildings_defense_regression.gd`、`tests/warzone_mcv_wf_rules_regression.gd`、`tests/warzone_slg_regression.gd`、`tests/warzone_v4_grand_war_regression.gd`：同步更新断言并补充全局科技跨 5~8 跳生效、造船厂独立建造范围（2→4→5 跳）、6 种海军舰船校验、船厂水道 RTS 投影与损毁回写验证。

## 验证方法与结果
- 全部采用 Godot 4.7.2 无头模式与 `.validation\CodexIronTideValidation\gtpr_*` 隔离存档目录，**12 套战区专项回归共 581 / 581 项全通过，0 失败，0 报错**：
  - `warzone_slg_regression.tscn`：**169 / 169**
  - `warzone_mcv_wf_rules_regression.tscn`：**67 / 67**
  - `warzone_v4_grand_war_regression.tscn`：**62 / 62**
  - `warzone_tech_buildings_defense_regression.tscn`：**54 / 54**
  - `warzone_tech_march_recruit_regression.tscn`：**52 / 52**
  - `warzone_mine_refinery_regression.tscn`：**44 / 44**
  - `warzone_defense_map_placement_regression.tscn`：**30 / 30**
  - `warzone_scroll_bookmarks_regression.tscn`：**23 / 23**
  - `warzone_enemy_army_only_regression.tscn`：**21 / 21**
  - `warzone_enemy_marks_regression.tscn`：**20 / 20**
  - `warzone_no_ap_alert_regression.tscn`：**20 / 20**
  - `warzone_drag_and_dock_anim_regression.tscn`：**19 / 19**
- 待验证范围：有头实机窗口下的大地图覆盖网顶部图例排版、多厂重叠标签观感，以及携造船厂/舰队进入 `river_delta` 水道 RTS 战场的实战操控手感。

## 追加改动：SLG「战区指挥」永久解锁开放
- `scripts/autoload/gm.gd`：`unlock_warzone_slg` 默认设为 `true`，`is_warzone_slg_unlocked()` 恒返回 `true`，`cmd_set_warzone_slg_unlocked()` 保持兼容且不再重新锁定。
- `scripts/screens/hud_main_menu.gd`：移除主菜单「战区指挥」卡片的锁定角标、封锁遮罩与禁用态，默认直接可点击并启用地图水印与悬停流光。
- `scripts/admin/gm_console.gd` & `scripts/admin/admin.gd`：后台 GM 控制台与系统状态页同步标明「已永久开放」，快捷进入按钮默认启用（保留资源辅助与清档按钮）。
- 验证：`main_menu_ui_regression`（**58/58**）、`gm_console_layout_regression`（**38/38**）、`warzone_slg_regression`（**166/166**）、`warzone_v4_grand_war_regression`（**62/62**）共 **324/324 项全通过，0 失败，0 报错**。

