# 2026-11-30 镭射幽浮（DISK）吸取特效 `DISKRAY` 与尤里 AI / 多机吸建筑防卡死修复

## 1. 原版数据依据
- 来源：本地 Steam 零售《命令与征服：红色警戒2 尤里的复仇》（`C:\Program Files (x86)\Steam\steamapps\common\Command & Conquer Red Alert II`）`ra2md.mix > conqmd.mix`、`rulesmd.ini`、`artmd.ini`、`soundmd.ini`。
- `rulesmd.ini`：
  - `[General]`：`DrainAnimationType=DISKRAY`，`DrainMoneyFrameDelay=30`，`DrainMoneyAmount=30`。
  - `[DISK]`：`Primary=DiskLaser`，`Secondary=DiskDrain`，`ElitePrimary=DiskLaserE`，`VoiceSecondaryWeaponAttack=FloatingDiscSteal`。
  - `[DiskDrain]`：`Damage=1`，`ROF=50`，`Range=1.5`，`Projectile=InvisibleVertical`，`Warhead=AntiB`，`DrainWeapon=yes`，`FireOnce=yes`，`FireWhileMoving=no`。
- `artmd.ini`：
  - `[DISKRAY]`：`LoopCount=-1`，`Rate=200`（换算 `3.333 fps`），`LoopStart=0`，`LoopEnd=4`，`StartSound=FloatingDiscStealLoop`。
- `ra2md.mix > conqmd.mix > DISKRAY.SHP`（hash `0xcfddffed`）：原画布 `56×138`，前 4 帧有效内容（裁剪并集 `46×77`，原画起点 `(4, 61)`，`ANIM.PAL` 金黄色向上涌动光环锥），后 4 帧为空。
- `soundmd.ini`：
  - `[FloatingDiscStealLoop]`：`Sounds=vflolo4a vflolo5a vflolo5b vflolo6a`，`Volume=65`。
- 尤里遭遇战 AI（`data/ra2/retail_skirmish.json`）：5 支原生 `DISK` 编队（2–3 台 `DISK`，执行 `[0, 9]` 攻电厂或 `[46, GAREFN/NAREFN/GTGCAN]` 攻指定建筑，后接 `[49, 0]` 标记成功）。

## 2. 查实的根因
1. **吸取特效错误**：`head_games_weapons.gd` 原实现用 `Effects.spawn_beam(..., Color.VIOLET, "laser", 3.0, 0.8)` 画了一条短暂紫色细激光，未导出也未播放原版 `DISKRAY.SHP` 与 `FloatingDiscStealLoop`，也无持久吸取绑定（`drainTarget` / `drainingMe`）。
2. **飞碟悬停距离错配导致远距离卡住**：`unit_flight.gd` 与 `unit.gd::_weapon_target_valid` 均以主武器 `attack_range`（385 px）判断距离，未切用 `DiskDrain` 射程（82.5 px）与垂直悬停，导致飞碟在距电厂/矿场/防御塔 288–385 px 外刹停发呆。
3. **多机与尤里 AI 同时吸同一建筑导致卡死**：
   - `retail_team_orders.gd` 的 `op in [0, 46]` 仅选单一 `j.target`，强令全队 2–3 台 `DISK` 共攻同一座建筑，且以“目标死亡”为步骤完成条件；因 `DiskDrain` 不扣血，目标永不死亡，队伍卡死在同建筑并干等 180 秒超时判败。
   - `unit.gd::_refresh_target` 缺少一对一吸取占用（`disk_drainer`）与同阵营飞碟目标认领去重，自由进攻波多台 `DISK` 会同时扎堆扑向同一座电厂。
   - `local_traffic.gd::_friendly_pair_policy` 未放行友军空中单位（`collision_layer/mask = 8`）互相飞越，导致悬停吸建筑的飞碟会物理顶住后续经过的友军飞碟。
   - `ai_base_access.gd` 出口防堵列表遗漏尤里 `YAWEAP`、`YABRCK`、`YAREFN`。

## 3. 实际改动入口
- **新增资源与工具**：
  - 导出 `assets/ra2/fx/DISKRAY.png`、`assets/ra2/fx/DISKRAY.json`（4 帧原画 `ANIM.PAL`）。
  - 更新 `tools/head_games_audio.mjs` 并重导 `data/ra2/head_games_audio.json` 与 `assets/ra2/sfx/head_games/vflolo{4a,5a,5b,6a}.wav`。
- **新增核心模块**：`scripts/units/disk_drain.gd`
  - 实现 `disk_drain_target` / `disk_drainer` 一对一持续吸取状态与防重复占用（`can_drain` / `occupied_by_other` / `claimed_by_other`）、战术选址评分与备用目标顺延（`score_target` / `pick_alternate_target`）。
  - 实现持久 `DiskRayFx` 节点（`z_index = DepthLayers.AIR - 1`，位于建筑之上、飞碟之下），按原版 `DISKRAY` 4 帧循环渲染并伴随 `FloatingDiscStealLoop` 循环音，支持迷雾显隐、离场/移动/死亡/被冻即时清理及读档自动重建。
- **行为与 AI 接线**：
  - `scripts/units/head_games_weapons.gd`：`DiskDrain` 改走 `DiskDrain.apply_shot` 与 `DiskDrain.tick`。
  - `scripts/units/unit_flight.gd`：`DISK` 走 `DiskDrain` 时按副武器射程并垂直飞抵建筑正上方（16 px 内）悬停。
  - `scripts/units/unit.gd`：`_effective_native_weapon` 与 `_weapon_target_valid` 接入 `DiskDrain.can_drain` 与副武器射程；`_try_fire_ready` 在非原地驻守时待飞抵建筑中心 28 px 内放出垂直光柱；`_fire_shot` 取消 `DiskDrain` 占位 `KirovAttack` 音效；`_refresh_target` 支持多台 `DISK` 自动分摊不同可吸建筑、AI 遇已被他机占用的建筑自动换目标；`_die` / `order_move` / `order_stop` / `start_target_order` 及时调用 `DiskDrain.stop`。
  - `scripts/world/retail_team_orders.gd`：新增 `choose_for_unit` 与 `engage_disks`，为尤里 AI `DISK` 队伍逐机分配未占用建筑（无同类则自动顺延至其他可吸建筑，全占满则回退主激光攻击其他建筑/单位），建立吸取后立即计入 `[49, 0]` 成功并避免 180 秒死等超时。
  - `scripts/units/ai_engagement.gd`：`busy()` 保护正在吸取建筑的 `DISK` 不被闲置招募拉走。
  - `scripts/units/local_traffic.gd`：`_friendly_pair_policy` 放行友军空中单位互相飞越。
  - `scripts/world/ai_base_access.gd`：补齐 `YAWEAP`、`YABRCK`、`YAREFN` 出口防堵检查。
  - `scripts/save/battle_snapshot.gd`：读档后为正在吸取的 `DISK` 自动重建 `DISKRAY` 特效。
- **回归测试**：扩展 `tests/disk_blackout_regression.gd`（19 → 34 项）。

## 4. 验证范围与结果
- 无头隔离存档回归（Godot 4.7.2）：
  - `tests/disk_blackout_regression.tscn`：**34/34 通过**（0 失败、0 stderr、exit 0），覆盖：原 19 项断电/偷钱/主激光断言、`DISKRAY` 4 帧与循环音加载、持久 `DiskRayFx` 层级、一对一占用与第二台回退主激光、快照序列化零错误与读档重建 `DISKRAY`、下令移动即时解绑、从 320 px 外飞抵电厂正上方悬停吸电、尤里 AI 3 台 `DISK` 编队自动分散吸 3 座不同建筑且标胜不卡 180 秒超时、仅剩 1 座可吸建筑时余机自动改用主激光打车厂、以及非编队自由进攻波 2 台 AI `DISK` 自动分摊吸 2 座不同建筑。
  - `tests/retail_skirmish_regression.tscn`：**30/30 通过**（exit 0）。
  - `tests/yuri_skirmish.tscn`：**全通过**（exit 0）。
  - `tests/ai_campaign_regression.tscn`：**83/83 通过**（exit 0）。
  - `tests/ai_base_access_regression.tscn`：**52/52 通过**（exit 0）。
  - `launch_game.ps1 -PrepareOnly`：**6/6 阶段 + 4/4 核对通过**（exit 0，零脚本/导入错误）。
- **未验范围**：尚未在有头实机窗口中肉眼核对 `DISKRAY` 金黄光环锥在多类建筑上的缩放观感与扬声器混音，以及长局遭遇战多轮尤里 AI 飞碟编队实玩手感，留待玩家实机确认。
