# 2026-12-02 镭射幽浮（DISK）悬停高频抖动修复

## 根因查实
1. **数据漏配**：原版尤复 `rulesmd.ini`（见 `data/ra2/death.json` `DISK` 条目）为 `DISK` 明确配置了 `JumpjetNoWobbles=yes`、`JumpjetHeight=750`、`JumpjetClimb=8`、`JumpjetCrash=15`、`JumpJetAccel=10`、`JumpJetTurnRate=100`、`JumpjetWobbles=.1`、`JumpjetDeviation=15`、`BalloonHover=yes`、`Crashable=yes`、`TiltCrashJumpjet=yes`。但 `tools/yuri_skirmish.mjs` 导出白名单未包含这批字段，致使 `data/yr_yuri.json` 的 `source_units.DISK.extra` 缺少全部 `Jumpjet*` 字段，`unit_flight.gd` 全部回退到默认值（`no_wobbles=false`、`wobble=0.15`、`deviation=40` 约 ±4.69 px、`height=500`、`turn_rate=4`）。
2. **公式 15 倍放大**：`scripts/units/unit_flight.gd` 的 `_wobble_freq = wobble * TICKS * TAU` 将原版按「每秒晃动次数」定义的 `JumpjetWobbles` 误乘逻辑帧率 `TICKS=15`，使默认 `0.15` 变成 `2.25 Hz`（1.5× 倍速下达 `3.375 Hz`），配合 `unit_logistics.gd` 每帧重绘导致飞碟本体与 `DISKRAY` 光锥相对地面阴影剧烈上下震动。

## 实际改动
- `data/yr_yuri.json`：为 `source_units.DISK.extra` 补齐原版 `BalloonHover`、`JumpjetSpeed`、`JumpjetClimb`、`JumpjetCrash`、`JumpJetAccel`、`JumpJetTurnRate`、`JumpjetHeight`、`JumpjetWobbles`、`JumpjetDeviation`、`JumpjetNoWobbles`、`Crashable`、`TiltCrashJumpjet`。
- `tools/yuri_skirmish.mjs`：在导出白名单补齐上述字段与 `OpportunityFire`，防止重跑脚本丢字段。
- `scripts/units/unit_flight.gd`：将 `_wobble_freq = wobble * TICKS * TAU` 修正为 `_wobble_freq = wobble * TAU`。
- `tests/disk_blackout_regression.gd`：增补 `DISK` 悬停配置与 45 帧视觉高度恒定断言、`750` 高度坠毁旋转下落与触地引爆断言，以及 `ZEP`/`JUMPJET`/`SCHP`/`SHAD` 飞行参数回归断言。
- 同步更新仓库根目录 `docs/CHANGELOG.md` 与 `README.md`（保持 `project.godot` 版本 `0.37` 不变）。

## 验证范围与结果
- 引擎：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头模式，隐藏控制台，独立 `%TEMP%` 隔离 `APPDATA` 存档。
- `tests/disk_blackout_regression.tscn`：**42 / 42 全绿（`failed=0`，stderr 为空）**，确认：
  - `DISK` 正确加载 `no_wobbles=true`、`height=750.0`、`_wobble_freq=0.1 * TAU`；
  - 悬停连续推进 45 逻辑步 `_visual_lift()` 波动 `< 0.0001 px` 且稳定在 `750 * 30 / 256`；
  - `DISK` 从 `750` 高度被击毁后正常旋转下落并在 3.0s 内触地引爆伤害地面目标；
  - `ZEP`、`JUMPJET`（专属 2.4s 柔和摆动）、`SCHP`/`SHAD`（`0.01 * TAU`）全部保持正常；
  - 原有 34 项吸电、偷款、多机分散、`DISKRAY` 光锥与存读档断言全部通过。
- **未验证范围**：未打开有头图形窗口实机目检飞碟巡航、急转与吸取建筑的动态画面观感，待试玩确认。
