# 2026-12-02：SLG 热驻留时钟与物理帧率修复、步兵步频优化、老扩展单位移速归一与读档倍速保留

## 问题排查与根因

用户反馈“步兵还是走得很慢；SLG 来回放大后速度跟不上，点加速减速后坦克恢复正常，但步兵还是非常慢”，要求检测全仓所有速度异常：

1. **SLG 热驻留预热与来回缩放导致 `Engine.time_scale` 掉成 `1.0`（全场半速）及物理帧率串台**：
   - `grand_world_host.gd::_prewarm_hot_sector()`（加载页预热首发战区与空闲帧后台预热）及 `_on_sector_exited()`（退回大世界）均调用 `BattleClock.leave_battle()` 将 `Engine.time_scale` 重置为 `1.0`、`GM.fast_forward = 1.0`。
   - 玩家滚轮放大命中热驻留池走 `grand_sector_runtime.gd::hot_resume()` 时，未调用 `BattleClock.set_speed(...)`、未刷新 HUD 倍速按钮、也未切回战斗音乐；导致连首次进入预热战区都以 `Engine.time_scale = 1.0`（正常尤复速度 4 档的一半）运行，直到玩家手动切换倍速才恢复。
   - 热驻留池满（`MAX_HOT_SECTORS = 12`）淘汰旧战区时，旧 `BattleScreen._exit_tree()` 直接执行 `BattleClock.leave_battle()`、`Ra2Sfx.stop_all()`、`Music.set_context("menu")` 与旧 `BattleFramePacing._exit_tree()`，直接把当前正在运行的新战区打回半速、切回菜单音乐并改回 60 Hz / 8 步。
   - 多热战区共存时，`BattleFramePacing` 未在 `hot_suspend` 时释放引擎设置，且后进入战区录到 `_restore_hz = 15` 而非 `60`；同时 `hot_resume` 仅将拉远退出的相机拉回 `zoom = 0.68`（未同步 `view_zoom = DEFAULT_VIEW_ZOOM = 1.0`），视觉位移速度再打 68 折。
2. **步兵本身按原版公式慢于载具且步行动画步幅偏大**：
   - `YrMovement.base_speed()` 按 `ts-ra2` 零售规则对步兵用 `Speed / 100`、对载具/船/超时空用 `Speed / 65`（1× 速度 4 档下 `GGI` 49.5 px/s、`E1/E2` 66.0 px/s、`GHOST` 66.0 px/s、`TANY/YURIPR` 79.2 px/s，对比 `MTNK` 177.7 px/s）；用户确认按方案 C **保持原版步兵移速公式与 `yr_movement.gd` 数值不变**。
   - 仅修正 `Unit.WALK_STRIDE` 由 `60.0 → 34.0`，消除 1× 速度 4 档下 `E1/E2` 约 6.6 fps、`GGI` 约 4.95 fps 的慢放步行动画观感（分别恢复至约 11.6 fps 与 8.7 fps）。
3. **非 YR 老扩展单位 2× 超速与普通对局读档未保留倍速**：
   - `BattleClock.native_seconds_speed()` 此前仅覆写 `ra3_native`、`production_seconds_native` 与 `YURIKO`，遗漏 `data/units.json` 中 14 个非 `ra2` 老扩展单位（`soviet_*`、`empire_*`、`swarm_*`），导致在 `NORMAL_SCALE = 2.0` 下全员 2 倍超速（如征召兵 190 px/s、帝国武士 236 px/s、工蜂 330 px/s、飞螳 410 px/s）。
   - 普通对局存档未保存 `battle_speed`，读档时 `battle.gd` 一律重置为 `DisplayPreferences.battle_speeds[0]`。

## 实际修改入口

- `scripts/world/battle_frame_pacing.gd`：引入跨实例共享的全局引擎基准保存与活跃引用表（`_active_instances` / `_saved_hz` / `_saved_limit` / `_saved_interpolation`），新增 `suspend()` 与 `resume()`；仅在首个活跃战场启动时捕获原始 60 Hz / 8 步 / `physics_interpolation` 并切换至 15 Hz / 1 步，仅在全部活跃战场挂起或退出时还原（先还原 `get_tree().physics_interpolation` 再还原节点模式，避免 `Camera2D` 警告）；挂起/恢复清空帧长观察窗口避免误升 `tier`。
- `scripts/screens/battle_screen.gd`：`_exit_tree()` 对已处于热驻留挂起状态的战区直接早退，避免热池淘汰或大世界退出时干扰前台战区时钟/音效/音乐；`_on_battle_ended()` 在 `grand_sector_runtime` 模式下改为 `frame_pacing.suspend()` 而非销毁节点。
- `scripts/warzone/grand_sector_runtime.gd`：新增 `is_suspended()` 与 `_saved_battle_speed`；`hot_suspend(battle_screen, from_prewarm)` 记录玩家当前战区倍速并挂起 `frame_pacing`；`hot_resume()` 恢复 `frame_pacing`、`BattleClock.set_speed(...)`、刷新 HUD 倍速按钮、调用 `BattleMusicDirector.begin(world, true)` 恢复战区音乐，并在相机从 `<= 0.52` 拉回时同步 `world.view_zoom = world.DEFAULT_VIEW_ZOOM`（`1.0`）。
- `scripts/warzone/grand_world_host.gd`：`_prewarm_hot_sector()` 传入 `from_prewarm = true`；`_on_sector_exited()` 改为先 `hot_suspend()` 记录倍速并释放物理步率，再 `BattleClock.leave_battle()`；`_touch_hot_sector()` 淘汰旧战区与 `_clear_all_hot_sectors()` 清理全池前均确保挂起保护。
- `scripts/units/unit.gd`：`WALK_STRIDE` 由 `60.0` 调为 `34.0`（保留原版步兵移速公式一字不动）。
- `scripts/rules/battle_clock.gd`：`native_seconds_speed(data)` 补齐 `not bool(data.get("ra2", false))`，使全部 14 个非 YR 老扩展单位按 `NORMAL_SCALE = 2.0` 归一（且经 `Unit.rebase_restored_movement()` 兼容旧档无损重基准）。
- `scripts/save/battle_snapshot.gd`、`scripts/save/battle_saves.gd`、`scripts/world/battle.gd`：向存档 `context` 增量写入可选字段 `battle_speed`（范围 `0.25..3.0` 校验，100% 兼容旧档），读档时若位于玩家启用倍速列表则直接以存档倍速启动 `BattleClock.set_speed()` 并同步 HUD 按钮。

## 验证方法与证据

- 环境：Godot 4.7.2 控制台版（`Godot_v4.7.2-stable_win64_console.exe`）无头隐藏窗口模式，隔离联接项目 `%TEMP%\IronTide-SpeedFix-20261202\` 与独立 `APPDATA` / `override.cfg`（`CodexIronTideValidation/SpeedFix20261202`），未触碰玩家存档。
- **专项 + 官方无头回归全部通过（合计 1,062 / 1,062 项通过，0 失败）**：
  - 专项验证 `verify_speed_fixes.tscn`：**75 / 75**（EXIT=0，STDERR=0B）：覆盖 `WALK_STRIDE == 34.0`、原版步兵 `E1/GGI/TANY` 移速数值保持不变、全部 14 个非 YR 老扩展单位（含空中单位 `soviet_twinblade` / `swarm_winged`）`1×` 精准归一及旧档 `rebase_restored_movement()` 重基准、普通对局 `×1.5` 存档经 `prepare_load + leave_battle` 读档恢复 `GM.fast_forward == 1.5` / `Engine.time_scale == 3.0` / HUD `倍速 ×1.5`、SLG 加载预热后大世界 `time_scale == 1.0` / `60 Hz` / `8 steps` / `interpolation == false`、首次热恢复 `time_scale == 2.0` / `15 Hz` / `1 step` / `zoom == 1.0`、切换 `×1.5` 退回大世界并二次热恢复保留 `×1.5` 与默认视距 `1.0`、填满 12 槽进入第 13 战区触发热池淘汰后前台时钟/物理帧率/战斗音乐零串台、退出 SLG 宿主彻底清理还原。
  - `tests/yr_movement_regression.tscn`：**288 / 288**（EXIT=0，STDERR=0B）
  - `tests/battle_clock_regression.tscn`：**622 / 622**（EXIT=0，STDERR=0B）
  - `tests/battle_speed_settings.tscn`：**22 / 22**（EXIT=0，STDERR=0B）
  - `tests/warzone_grand_world_regression.tscn`：**55 / 55**（EXIT=0，0 失败）
- 附注观察：`tests/savegame_regression.tscn` 前置 `RA2` / `EXTENDED` / 战役三套存读档均 0 报错通过，唯其末尾拉起的独立冷读子进程 `tests/savegame_cold.gd:20` 存在既有 `_ready()` 同步调 `battle_loading.gd:36 add_child` 报错导致不退出（与本次 `battle_speed` 无关）。
- 未验证范围：有头图形窗口实机体验 SLG 来回缩放流畅度与步兵步行动画观感。
