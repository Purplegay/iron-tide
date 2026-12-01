# 2026-12-01 · 英雄列传 FPS 第三幕开局军团、盟军建造厂 AI 建造系统与 RA2 磁暴坦克解锁记录

## 1. 问题排查与查实根因
针对用户对英雄列传 FPS 最后一幕（第三幕 `river_bridgehead` · `skirmish_assault`）的三项反馈：
1. **开局感觉 AI 没有军队**：
   - 此前 `catalog.gd` 的 `initial_garrison` 仅在 `128m × 128m` 大图内零散布置了 14 名单位，且南侧桥头堡正前方 25m 内没有任何敌人，主力装甲都在 60~85m 外的基地深处；
   - `enemy_actor.gd` 地面移动仅沿目标直线推进，缺乏障碍物切向绕行逻辑，导致基地内驻军和刚从厂房刷出的单位极易顶在 18 座建筑碰撞体或 170+ 个 3D 场景设施碰撞体上原地卡死，无法抵达前线；
   - `max_field_enemies` 此前为 `22`，且首波反攻需等待 `7.5s` 后从最北侧工厂出兵再长途跋涉。
2. **AI 不会建造**：
   - 此前 `stage.gd` `_step_skirmish_assault()` 中盟军建造厂 `ENEMY_CONYARD` 仅会每 `5.5s` 给残血建筑回血 `+65 HP`，完全没有资金池、建造队列、自动重建被毁设施与前线扩建逻辑。
3. **玩家希望解锁 RA2 磁暴坦克**：
   - 此前建造栏 `[1~8]` 仅支持到 `[7] 犀牛坦克`，南侧营地的 `RescueTeslaTank` 仅为装饰道具；正版 Steam RA2 MIX 中已具备完整的 `ttnk.vxl` + `ttnktur.vxl` + `TTNKICON.png` + `TeslaTankAttack` 音效。

## 2. 实际修改入口与核心机制
- **RA2 真 3D 磁暴坦克（`TTNK` · `[9]`）**：
  - [tools/bake_ra2_vxl_3d.mjs](../../../tools/bake_ra2_vxl_3d.mjs) 新增 `TTNK` 目标并烘焙生成 [iron_tide/assets/ra2/vxl_3d/TTNK.v3d](../../assets/ra2/vxl_3d/TTNK.v3d)（车身 `21,708` 三角形 + 独立旋转双磁暴线圈炮塔 `7,180` 三角形，`2,595.7 KB`，保留原版 VXL 法线高光与阵营红重映射区）；
  - [scripts/chronicles_tps/combat_rules.gd](../../scripts/chronicles_tps/combat_rules.gd) 注册 `"TTNK": "heavy"`；
  - [scripts/chronicles_tps/ally_soldier.gd](../../scripts/chronicles_tps/ally_soldier.gd) 注册 `"TTNK"` 友军载具规格（HP `860`、射程 `32m`、射速 `1.60s`、高压电弧伤害 `168`、`Electric` 弹头、`TeslaTankAttack` 音效、移速 `5.6`、优先索敌装甲与建筑，挂接 `ChroniclesVxl3D` 真 3D 网格与 Layer 8 防穿模壳）；
  - [scripts/chronicles_tps/catalog.gd](../../scripts/chronicles_tps/catalog.gd) 注册 `[9] 磁暴坦克`（`ALLY_TTNK`，造价 `340`，常规上限 `2` 辆，第三幕 `ttnk_cap_override: 3`）；
  - [scripts/chronicles_tps/stage.gd](../../scripts/chronicles_tps/stage.gd) 扩展热键至 `KEY_1..KEY_9` / `KEY_KP_1..KEY_KP_9`，同步 `_effective_build_max()`、重坦召唤前距与阵亡殉爆；
  - [scripts/chronicles_tps/hud.gd](../../scripts/chronicles_tps/hud.gd) 注册 `TTNKICON.png`、添加「磁暴」标识并微调右侧 9 槽建造栏高度（卡片 `35px`、图标 `42×31`、`offset_bottom = 626`）防重叠。
- **开局三梯队盟军军团与敌军地面绕障**：
  - [scripts/chronicles_tps/catalog.gd](../../scripts/chronicles_tps/catalog.gd) 将第三幕 `initial_garrison` 扩充至 **23 支三梯队军团**：11 支开局立即可见并立刻主动压境的桥头先遣军（`z=+24~+31.5`，含 `MTNK/FV/E1/GGI/DOG/JUMPJET`）+ 12 支 `role: "guard"` 的西翼电厂/东翼矿厂/中路光棱大门/核心大本营守军；提升 `max_field_enemies` 至 `32`，缩短 `first_attack_delay` 至 `6.0s`、`attack_interval` 至 `22.0s`；
  - [scripts/chronicles_tps/enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd) 新增 `guard_mode` 警戒守备逻辑与地面碰撞切向绕障转向（卡墙/低位移 `>=0.35s` 自动偏转绕行并在连续卡阻时翻转方向）；
  - [scripts/chronicles_tps/enemy_structure.gd](../../scripts/chronicles_tps/enemy_structure.gd) 将生产建筑初始 `spawn_timer` 调至 `2.5~5.5s`；
  - [scripts/chronicles_tps/stage.gd](../../scripts/chronicles_tps/stage.gd) 建筑被摧毁时唤醒 `32m` 内驻军，Boss 出击时唤醒全图守军。
- **盟军建造厂 AI 经济与自动施工重建系统**：
  - [scripts/chronicles_tps/stage.gd](../../scripts/chronicles_tps/stage.gd) 实装 `_step_skirmish_ai_construction()`、`_pick_skirmish_build_candidate()`、`_spawn_skirmish_build_site()` 与 `_complete_skirmish_build_order()`：
    - 建造厂存活时维护 `skirmish_ai_funds`（初始 `650`，保底 `+14/s` + 每座存活矿厂 `+30/s`）；
    - 按「低电/缺电补电厂 → 重建核心兵营/战车场/空指部 → 重建东翼矿厂 → 前线扩建 4 处预设碉堡/光谱塔/前进兵营 → 重建防线」自动下单施工；
    - 目标点生成 3D 蓝色全息施工地基框 `SkirmishAiBuildSite`，低电时施工速度降为 `0.5×`，完工播放 `PlaceBuilding` 音效、安全推离站位主角并刷新电网；
    - 摧毁 `ENEMY_CONYARD` 瞬间中止进行中的施工并移除全息地基，永久断根；
  - [scripts/chronicles_tps/level_builder.gd](../../scripts/chronicles_tps/level_builder.gd) 为 4 处 AI 前线扩建地基补齐 `b_clears` 静态杂物净空圈；
  - [scripts/chronicles_tps/hud.gd](../../scripts/chronicles_tps/hud.gd) 左上任务卡实时显示建造厂施工进度，右上雷达新增 `BUILD_SITE` 青蓝闪烁施工十字框。

## 3. 测试方法、证据与待验证范围
- **无头隔离存档实测（Godot 4.7.2 控制台版，隐藏窗口，独立 `%TEMP%\CodexIronTideValidation\fps_act3_ai_ttnk_v1`）**：
  1. `--import`：`EXIT=0`，`stderr` 为空；
  2. `res://tests/chronicles_tps_regression.tscn`：**235 / 235 通过，0 失败，0 报错**（含开局三梯队 11 先遣 + 12 守军断言、断电后建造厂自动下单展开 3D 施工地基框并竣工重建电厂恢复满电 `400/350` 与光谱塔上线、按 `[9]` 召唤真 3D `TTNK.v3d` 磁暴坦克并核对独立车身/炮塔/`heavy`/`Electric`、摧毁建造厂立刻中止施工清理地基断言）；
  3. `res://tests/uprising_map_regression.tscn`：**40 / 40 通过，0 失败，stderr 0 字节**；
  4. `res://tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过，0 失败，stderr 0 字节**；
  5. `res://tests/chronicles_fps_defense_attack_regression.tscn`：**13 / 13 通过，0 失败，stderr 0 字节**；
  6. `res://tests/chronicles_fps_enemy_seek_regression.tscn`：**10 / 10 通过，0 失败，stderr 0 字节**；
  7. `res://tests/chronicles_fps_power_limit_regression.tscn`：**9 / 9 通过，0 失败，stderr 0 字节**。
- **待有头实机验证范围**：
  - 重启游戏进入英雄列传第三幕后，目视核对 RA2 磁暴坦克（`[9]`）真 3D 体素炮塔旋转与电弧观感、右侧 9 槽建造栏排版、开局前沿先遣军交火压迫感，以及盟军建造厂 3D 蓝色全息施工框与重建/扩建的实际攻防节奏。
