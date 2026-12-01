# 2026-12-01 · 英雄列传 FPS 第四幕独立起义地图 Boss 战、主流顶部大血条、三档难度分级、兵种克制与光棱开炮修复记录

## 1. 玩家反馈与根因排查
本轮响应两轮玩家实机反馈：
1. **首轮反馈**：「fps医疗箱太多了，而且现在血太多，根本不用喝药；单独做个第四幕打boss战，场地还是起义地图来调；boss血条要横着大屏幕显示，常规主流那种最上面有个大血条；兵种克制不明显，对面光棱开不出炮」。
   - **医疗箱泛滥**：此前 `stage.gd` `_on_enemy_died()` 中所有 `GGI / JUMPJET / MTNK / SREF / MGTK / FV` 死亡 100% 必掉医疗箱，普通步兵 35% 掉落，拆建筑也 100% 必掉，且无场上上限与冷却、无超时清理；
   - **血厚且过度免费回血**：此前炉火基础 `max_hp = 160`、`shield_max = 120`、常驻减伤最高 72%，外加脱战 5s 自动 `+4 HP/s` + 精英自回 `+6 HP/s` + 篝火 `+8 HP/s` + 清波 `+40%`，导致 `[H]` 随身热汤形同虚设；
   - **兵种克制不明显与光棱开不出炮**：
     - 卧倒 `prone_ap` 将轻武器对装甲倍率抬到 `0.68 / 0.45` 且叠加 `2.5×` 卧倒倍率，冲锋枪可直接越级点爆光棱与重坦；
     - `SREF` 光棱坦克射程仅 `35m`（几乎与犀牛持平）、第三幕守军警戒仅 `34m`，且 `enemy_actor.gd` 锁定玩家门槛硬编码 `< 26.0m`、炮口高度偏低且射击被 3D 掩体阻挡后仍消耗整段 `2.65s` 冷却且不侧移绕障；光棱折射分支仅做视觉特效无实际溅射伤害。
2. **第二轮实机反馈**：「现在太强了，三档只是多了敌人和多血，按理说二档是标准难度、一档不用喝血药，现在一档 boss 战都打不过」。
   - 首版调整中一档 `standard` 仍沿用 `1.0×` 血量/火力、关闭了脱战自回，且第四幕开局两座光谱塔 + 5600 HP Boss 齐射极易秒杀 115 HP 主角；三档缺乏续航、医疗箱、Boss 连招与 AI 施工速率的真实机制分层。

## 2. 实际修改入口与核心机制
- **强化版红警2 兵种克制与光棱开炮根治**：
  - [combat_rules.gd](../../scripts/chronicles_tps/combat_rules.gd)：注册 `PRISM_TITAN_BOSS: heavy`，新增 `counter_tip_for_armor()`；显著拉开克制对比度——`SA` 轻武器对重甲 `0.15×`（卧倒 `prone_ap` 上限 `0.26×`）、对轻甲 `0.35×`（卧倒 `0.48×`）、对建筑 `0.18~0.45×`；`AP` 穿甲对重甲 `1.40×`、轻甲 `1.15×`、步兵 `0.20×`；`Electric` 磁暴对重甲 `1.45×`、轻甲 `1.25×`、重步 `1.30×`；`FlakWH` 对空 `2.15×`、对重甲 `0.12×`；`CometWH` 光棱对建筑 `2.20×`、对步兵 `1.25×`、对重甲 `0.45×`；`HollowPoint` 反步兵 `1.80×`、对载具/建筑 `0.08×`；保留燃烧瓶 `HE (anti_structure)` `1.60/1.25/1.05/0.95` 精准破城规则。
  - [enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd) & [stage.gd](../../scripts/chronicles_tps/stage.gd)：
    - `SREF` 光棱坦克射程提至 `48m`（`preferred_range: 34m`）、第三幕守军警戒提至 `48m`、入场首炮冷却压至 `0.22~0.48s`、发射点抬高至炮塔顶部折射镜高度，并将敌军锁定玩家距离由硬编码 `26m` 放开至 `max(26m, attack_range)`；
    - 新增 `handle_shot_blocked()`：当敌军射线被 3D 掩体阻挡时，退还大部分冷却（封顶 `0.45s`）并触发横向绕障移位露出炮口；
    - 实装 `_apply_prism_refraction()`：光棱坦克/光棱泰坦命中主目标时对周围 `5.8m` 内最多 3 个其他友方目标造成 `45%` 真实折射伤害；激光/狙击命中率保底 `0.85~0.96`；玩家轻武器打重甲跳弹时周期弹出兵种克制提示。
- **三档难度真正机制分层（一档轻松免喝药 / 二档战术标准 / 三档高危绝境）**：
  - [catalog.gd](../../scripts/chronicles_tps/catalog.gd)、[player_controller.gd](../../scripts/chronicles_tps/player_controller.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)：
    - 炉火基础血盾稳态标定为 `max_hp: 135.0`、`shield_max: 95.0`、`shield_duration: 9.0`、`prone_damage_mult: 1.85`；常驻减伤封顶 `0.38`（战术滑铲仍叠加 `+0.40`，总上限 `0.62`）；老兵/精英自回收敛为 `0.5 / 1.0 HP/s`，篝火回血 `2.0 HP/s`，清波/切幕回血 `15% / 20%`，`[H]` 随身热汤瞬回 `50%`；
    - **一档（`standard`）**：敌军血量 `0.78×`、火力 `0.58×`、保留脱战 4.5s 自动 `+4.0 HP/s` 回血、医疗箱上限 `3`/冷却 `10s`、第四幕仅激活 1 座侧翼充能塔、Boss 蓄力预警 `2.35s`、P2/P3 单发炮击与精简亲卫、AI 建造速率 `0.80×`；
    - **二档（`veteran` · 战术标准）**：敌军血量 `1.15×`、火力 `0.92×`、关闭脱战自回、医疗箱上限 `2`/冷却 `18s`、第四幕 2 座充能塔、Boss 蓄力 `1.85s` + 双发齐射 + 标准亲卫；
    - **三档（`brutal` · 绝境）**：敌军血量 `1.55×`、火力 `1.28×`、关闭脱战自回、医疗箱上限 `1`/冷却 `26s`、第四幕开局额外增派外围巡逻光棱坦克 + Boss 蓄力 `1.40s` + 三连齐射 + P3 额外重坦增援 + AI 建造提速 `+25%`；
    - 医疗箱全部接入 `_try_drop_battle_medkit()` 严格限量、冷却节流、`38s` 超时消散与满血满弹不空踩保护。
- **独立「第四幕 · 海参崴冰港（终极 Boss 决战）」与大厅快捷选幕**：
  - [level_builder.gd](../../scripts/chronicles_tps/level_builder.gd)：第三幕 `river_bridgehead` 新增北广场撤离光柱衔接第四幕；新增 `build_vladivostok_boss()`，基于正版《红警3：起义时刻》3D 战役图 `vladivostok_harbor`（`144m×120m` 海参崴远东冻港）调校中央 `24m` Boss 决战广场、4 座防光棱主炮重钢高掩体、5 座沙袋阵地与南侧苏联登陆营地；
  - [catalog.gd](../../scripts/chronicles_tps/catalog.gd)、[enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)：新增 `PRISM_TITAN_BOSS`（「极昼审裁者 · 超重型光棱泰坦」，基于真 3D `SREF.v3d` 放大至 `8.2m` 巨兽 + 顶部聚能光棱球 + 蓄力激光预警线 + 底部红金光环，`3800` 基础血量、重甲 `heavy`），实装 P1/P2/P3 三阶段机制（66%/33% 亲卫增援、可被重钢掩体格挡的蓄力高能光棱主炮、分级重炮齐射）；第四幕开局自动保底 `750` 补给并配发 1 辆已就位己方先锋犀牛坦克协同破甲；
  - [progress.gd](../../scripts/chronicles_tps/progress.gd) & [hub_screen.gd](../../scripts/chronicles_tps/hub_screen.gd)：新增 `active_start_zone_index` 与大厅章节卡片「出击幕次」快捷选幕条（一幕/二幕/三幕/四幕 Boss 决战），支持完整四幕推进或一键空降第四幕打 Boss。
- **常规主流顶部超宽横向 Boss 大血条**：
  - [hud.gd](../../scripts/chronicles_tps/hud.gd)：将原 `440×10px` 窄条重构为屏幕最上方居中横跨 **62% 屏宽（620~1180px）× 24px 厚重自绘战术大血条**（`BossHealthPanel` / `BossBigBarCanvas`），含 `★BOSS` 徽章、带投影大号 Boss 全称与 `[护甲]` 胶囊、实时阶段徽章、血量与百分比、延迟掉血暖白/金橙缓冲残影条、33%/66% 金色菱形阶段分割刻度、蓄力放大招时的动态红金充能预警横幅，并在 `<1680px` 窄屏自动柔顺下移左上任务卡避免重叠。

## 3. 测试方法、证据与待验证范围
- **已无头隔离存档实测（Godot 4.7.2 控制台版，隐藏窗口，独立 `%TEMP%\CodexIronTideValidation\`）**：
  1. `res://tests/chronicles_tps_regression.tscn`：**255 / 255 项通过，0 失败，0 本模块脚本报错**（新增并全绿覆盖强化兵种克制矩阵、三档难度机制分级、医疗箱动态限量、`SREF` 48m 超远射程与 38m 迅速开炮、第三幕撤离转场进入第四幕 `vladivostok_harbor`、真 3D 光棱泰坦 Boss 与顶部超宽横屏大血条、P2/P3 阶段亲卫增援、4/4 幕凯旋结算与大厅 `StartActSelect_3` 一键空降第四幕 Boss 战）；
  2. `res://tests/uprising_map_regression.tscn`：**40 / 40 通过，0 失败**；
  3. `res://tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过，0 失败**；
  4. `res://tests/chronicles_fps_enemy_seek_regression.tscn`：**10 / 10 通过，0 失败**；
  5. `res://tests/chronicles_fps_power_limit_regression.tscn`：**9 / 9 通过，0 失败**；
  6. `res://tests/chronicles_molotov_regression.tscn`：**13 / 13 通过，0 失败**。
  - 注：工作区并行存在未收敛的 `scripts/world/allied_retail_script.gd`、`scripts/warzone/realtime_sim.gd` 与 `tests/chronicles_fps_defense_attack_regression.gd` 语法编译错误，均与本任务无关且未修改。
- **待有头实机确认范围**：
  - 实机体验一档（不喝药轻松过 Boss）、二档（标准实战需要走位、克制与 `[H]` 喝热汤）与三档（绝境高压）的手感梯度；
  - 实机核对第四幕海参崴冰港 Boss 决战场视野、8.2m 巨型光棱泰坦蓄力红光预警、顶部超宽大血条排版观感以及光棱坦克远距离开炮与折射实战威慑力。
