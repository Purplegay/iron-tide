# 单机 SLG《铁潮：战区指挥》内外造价统一与战场范围直造建造时间（2026-12-02）

## 背景与现象
1. **SLG 外面与里面造价不一致**：
   - 大世界「范围补兵」与战场顶部「范围直造」（`WorldState.recruit_catalog_for_sector`）应用了 SLG 科技树「流水线兵工总装 -10%」（`recruit_cost_mult`）与全图复制中心 `NACLON` 步兵 75 折，却未吃工业工厂 `NAINDP` 载具 75 折；
   - 战场右侧原版生产栏（`Battle.production_price` 与 `request_structure`）仅识别本战区内已建工业工厂 `NAINDP`，未接入 SLG 科技树的单位/建筑/防御折扣，也未接入全图共享的 `NACLON`/`NAINDP`，导致玩家看到顶部范围直造是 9 折（如盟军大兵 `$180`、灰熊 `$630`、光棱 `$1080`），而右侧建造栏仍是原价（`$200`/`$700`/`$1200`）。
2. **战场内「范围直造」0 秒瞬刷缺少建造时间**：
   - `GrandSectorRuntime.spawn_relay_unit()` 此前直接一次性扣钱并立刻 `world.spawn_unit()`，无原版红警建造耗时与生产队列。

## 实际修改入口
- [scripts/warzone/grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)：
  - `sector_production_coverage()` 补齐全图工业工厂 `NAINDP` 标记 `has_indp_discount`；
  - 新增统一造价事实源 `grand_cost_profile()` 与 `grand_unit_price()`（优先从 `GameData.get_unit()` 取原版基础价，统一叠乘 `recruit_cost_mult`、步兵 `NACLON` 75 折与载具 `NAINDP` 75 折），`recruit_catalog_for_sector()` 改用该函数；
  - 「空降 MCV」与「增援 3 坦」取消军费定价，改由左上角战略能量 `⚡`（`command_energy`）呼叫并接入回合冷却 CD（空降 MCV：`3⚡`、科技树「重载装甲轮毂」可减至 `2⚡`、冷却 `4` 回合；增援 3 坦：`2⚡`、冷却 `3` 回合），新增 `airdrop_mcv_cd` / `reinforce_cd` 持久化字段并在 `end_turn()` 递减。
- [scripts/warzone/grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)：
  - 战区全局科技信息栏补充展示「工业75折」；
  - 将「✈ 空降MCV」与「🛡 增援3坦」统一收入左上角「战略指令 ⚡ X/Y」浮卡（`powers_panel.offset_bottom` 放宽至 `298`），就绪显示能量消耗、冷却中实时显示 `CD X回` 并置灰提示剩余回合。
- [scripts/world/battle.gd](../../scripts/world/battle.gd)：
  - 新增 5 个 `grand_*` 轻量缓存字段（`grand_unit_cost_mult`、`grand_facility_cost_mult`、`grand_defense_cost_mult`、`grand_has_clone_discount`、`grand_has_indp_discount`），仅在 `grand_sector_mode and owner_side == "ally"` 下生效，非 SLG 模式零影响；
  - `production_price()` 在战区模式下对单位（科技树 + 全局/本地 `NACLON`/`NAINDP` 且载具 75 折不重复叠加）、建筑（`facility_cost_mult`）与防御工事（`defense_cost_mult`）统一折算；
  - `request_structure()` 与 `cancel_structure()`（就绪建筑收回）改用 `production_price(bd, "ally")`，杜绝折价建造按原价退钱漏洞。
- [scripts/warzone/grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)：
  - `_apply_shared_tech_to_world()` 同步注入 `grand_cost_profile` 到 `world`；
  - 顶部「范围直造」按钮造价实时调用 `world.production_price()`，确保与大世界及右侧栏分毫不差；
  - 改造 `spawn_relay_unit()` 为**双产线建造队列**（`infantry` 与 `vehicle` 独立排产，单线上限 10），按原生 `GameData.ra2_build_time(ud, 1)` 与 `BattleClock.production_scale(ud)` 推进 `tick_relay_queues(delta)` 并随进度分期扣款、缺钱暂停、完工投放进场；
  - 按钮实时显示建造百分比/剩余秒数/队列数，支持**右键点击 `cancel_relay_unit()` 取消队尾订单并全额退还已扣费用**；
  - `request_exit_to_world()` 与 `hot_suspend()` 自动执行 `_refund_and_clear_relay_queues()`，中途离开战区全额退还尚未完工订单的已扣费用。
- [tests/warzone_grand_world_regression.gd](../../tests/warzone_grand_world_regression.gd)：
  - 扩充第 17.5 节断言，校验 `ind_rec_cost`/`ind_fac_cost` 下大世界、范围直造与 RTS 右侧栏造价 100% 一致，及范围直造不瞬刷、分期扣款、右键取消、完工投放与中途退出全额退费。

## 验证范围与结果（Godot 4.7.2 无头 + 隔离存档）
- `tests/warzone_grand_world_regression.tscn`：**98 / 98 全绿（0 失败）**（含大兵 `180=180`、灰熊 `630=630`、电厂 `704<800`；范围直造排队不瞬刷、分期扣款、右键取消、完工刷出 `1→2` 实扣 `$630`、中途退出全额退费；空降 MCV 扣 `3⚡` 不扣军费且进 `4` 回合 CD 拦截）。
- `tests/warzone_v7_macro_regression.tscn`：**43 / 43 全绿（0 失败）**（含增援 3 坦 `2⚡` / CD 3 回合、空降 MCV `3⚡` / CD 4 回合、同回合拦截、回合结束 CD 精确递减 `4→3` / `3→2` 及左上角按钮 CD 倒计时展示）。
- `tests/warzone_enemy_marks_regression.tscn`：**20 / 20 全绿（0 失败）**。
- 待确认范围：有头实机下左上角 6 按钮「战略指令」浮卡高度排版、战区顶栏范围直造进度动态宽度与右键取消手感待玩家试玩确认。
