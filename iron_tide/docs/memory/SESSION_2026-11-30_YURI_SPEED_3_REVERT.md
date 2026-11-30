# 2026-11-30：默认 ×1 从尤复速度 4 档改回速度 3 档

## 原因与机制

接 `SESSION_2026-11-30_YURI_SPEED_4.md`。用户试玩反馈速度 4 档偏快，要求改回速度 3 档。依据 `../refs/ts-ra2/src/game/GameSpeed.ts`，尤复 3 档为 20 规则刻/墙钟秒（4 档为 30 规则刻/墙钟秒）。

## 实际修改入口

- `scripts/rules/battle_clock.gd`：`NORMAL_TICKS_PER_SECOND` 由 `30.0` 改为 `20.0` 并更新顶部注释。存储基准 `RULE_TICKS_PER_SECOND` 维持 `15.0`，默认 `NORMAL_SCALE = 20.0 / 15.0 ≈ 1.3333`，玩家界面 `×1` 对应速度 3 档，可选倍速（`1.0 / 1.25 / 1.5 / 2.0 / 3.0`）继续对该基准相乘。未改动逻辑步目标频率（15 Hz、单渲染帧最多 1 步）、`yr_movement.json` 零售移速规则、生产倍率（4）、导弹积分、伞兵下落（3 lepton/规则刻）、超武伤害或存档结构。
- `tests/yr_movement_regression.gd`：15 个引擎物理步直行位移预期由 30 规则刻（`1650.0 * 7.0 / 65.0`）同步为 20 规则刻（`1100.0 * 7.0 / 65.0`），×2 为两倍。
- `tests/battle_clock_regression.gd`：同步速度 3 档自然墙钟预期（`Engine.time_scale ≈ BattleClock.NORMAL_SCALE`、发电厂 `6.3s`、战车工厂 `15.75s`、动员兵 `0.7875s`、美国大兵约 `1.58s`、`control_delta(0.2) == 0.15`、巡航与射速按 `BattleClock.NORMAL_SCALE` 折算）。
- `tests/missile_reload_timing_regression.gd`：同步雷鸣潜艇巡航注释口径（`220/s at Yuri 3`）。
- 同步 `AGENTS.md`、`docs/memory/PERFORMANCE.md`、仓库根目录 `../docs/CHANGELOG.md`（v0.35）与 `../README.md`（v0.35）；不升版本号、不修改玩家存档、不打包、不提交。

## 节奏对比口径（×1 名义满推进，非零售实机秒表）

- 战场共用时钟进度为 4 档的 2/3（等量规则时间对应墙钟拉长 50%）。
- 灰熊平地 10 格：约 `3.10 → 4.64` 秒；美国大兵 / 动员兵 10 格：约 `8.33 → 12.50` 秒。
- 10 格 V3 / 无畏 / 雷鸣导弹（203 / 178 / 70 规则刻）：约 `6.77 / 5.93 / 2.33 → 10.15 / 8.90 / 3.50` 秒。
- 伞兵满高下落（不含航程）：约 `16.67 → 25.00` 秒；核弹起飞至命中：约 `13.33 → 20.00` 秒；闪电风暴预警（不含预警后首击调度）：约 `8.33 → 12.50` 秒。
- 正常供电单设施生产：动员兵约 `0.53 → 0.79` 秒、美国大兵约 `1.05 → 1.58` 秒、发电厂约 `4.2 → 6.3` 秒、战车工厂约 `10.5 → 15.75` 秒。

## 验证方法与证据

- 环境：Godot 4.7.2 无头模式，隔离临时项目目录与自定义用户目录 `%TEMP%\IronTide-Yuri3-Revert-20261130\`（无 BOM UTF-8 `override.cfg` 指向 `CodexIronTideValidation/Yuri3Revert-*`），未触碰玩家存档与设置。
- 7 套回归全部退出码 0、0 失败、主进程 stderr 0 字节（合计 **1,569 项**）：
  - `yr_movement_regression`：284/284（灰熊 15 引擎物理步直行 `118.4619140625` 世界单位，×2 翻倍）
  - `battle_speed_settings`：22/22
  - `missile_reload_timing_regression`：60/60
  - `american_paradrop_regression`：32/32
  - `superweapon_damage_regression`：287/287
  - `lightning_storm_regression`：265/265（注：末项独立子进程冷读日志中存在与本次时钟无关的既有预加载报错，主进程判定与其余 264 项均通过）
  - `battle_clock_regression`：619/619（含两模式完整目录生产时长、HUD 读秒、倍速切换、暂停恢复、存读档、6 类兵种实测墙钟巡航、3 类单位实测开火间隔与胜负复位）
- 未验证范围：零售原版实机秒表对比、有头图形窗口实玩手感、速度 3 档基准下的全画质 1× / 1.5× 重载性能复测，以及旧 `war_factory_timing_regression` / `logic15_regression` / `ra3_mirage_regression` 等早于时钟倍率化时代的老脚本。
