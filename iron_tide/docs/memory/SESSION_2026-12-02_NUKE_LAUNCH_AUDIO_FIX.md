# 核弹发射无音效问题修复（2026-12-02）

## 现象与查实根因

玩家发射核弹（`NAMISL` / `MultiMissile`）时听不到发射音效，排查定位到四处叠加根因：

1. **`Ra2Sfx` 未解析 `sound.ini` 的 `Type=global` 语义**：
   - `scripts/core/ra2_sfx.gd` 中 `_resolved_spec()` 未读取 `spec.type` 的 `"global"` 标记，`_play_sound()` 仅按 `pos.is_finite()` 决定走空间 2D 池（`AudioStreamPlayer2D`）还是全局池（`AudioStreamPlayer`）。
   - 核弹起飞动画 `NUKETO`（`assets/ra2/fx/NUKETO.json` 带 `"sound": "NukeLaunch"`）由 `Ra2Fx.play(battle.effects_root, global_position, "NUKETO")` 触发 `Ra2Sfx.play("NukeLaunch", global_position)`。玩家选点发射核弹时镜头位于目标点（通常距发射井 1500–4000 px），远超 `AudioStreamPlayer2D.max_distance = 10 × 55 = 550 px`，导致 `snuklaun.wav` 被 2D 距离衰减至静音；同理，镜头不在落点附近时 `NUKEBALL`（`NukeIntro`）和 `NUKEPAYLOAD`（`NukeExplosion`）也会被衰减吞掉。
2. **`data/yr_strategic_fx.json` 与 `data/ra2/head_games_audio.json` 缺少全局标记及通用 `NukeSiren` 规格**：
   - 对照本机原版 YR `sound.ini`，`[NukeLaunch]`、`[NukeIntro]`、`[NukeSiren]`、`[NukeExplosion]`、`[IronCurtainBlast]` 均为 `Type=global`。此前 `yr_strategic_fx.json` 中的 `NukeLaunch`、`NukeIntro`、`IronCurtainBlast` 均未标注 `"type": "global"`，且未注册 `NukeSiren`；`head_games_audio.json` 中的 `NukeSiren` 亦缺少 `"type": "global"`。
   - 同时 `GameData._load_ra2_sfx()` 清空重读音效表时未同步重读 `yr_strategic_fx.json` 的 `sounds` 段，若测试或运行期重载 SFX 会丢失 `NukeLaunch` 等战略音效定义。
3. **常规核弹发射未触发核弹警报声 `NukeSiren` 且未对我方/友方发射播报 `EVA_NuclearMissileLaunched`**：
   - 原版 RA2/YR 核弹发射同时触发起飞点火声 `NukeLaunch`（`snuklaun.wav`）、全图核弹警报 `NukeSiren`（`snuksire.wav`，`rules.ini: DigSound=NukeSiren`）以及 `EVA_NuclearMissileLaunched` 语音。
   - 此前 `scripts/buildings/building.gd` 的 `fire_superweapon()` 仅对敌方超武播报 EVA、仅对己方闪电风暴播报 EVA，我方/友方发射核弹时既无 EVA 也无 `NukeSiren`，叠加 `NukeLaunch` 空间衰减后完全静音；此外若发射井因迷雾不可见未生成 `NUKETO`，也不会回退播放 `NukeLaunch`。

## 实际修改入口

- [ra2_sfx.gd](../../scripts/core/ra2_sfx.gd)：`_resolved_spec()` 解析 `spec.type` 中以空白分隔的 `"global"` 令牌（不区分大小写，兼容 `"global"` / `"global shroud"`）；`_play_sound()` 改为 `if pos.is_finite() and not bool(meta.global):`，使所有 `Type=global` 音效在带坐标调用时同样走 `_global_pool` 全图清晰播放，保留普通局部音效原有的 2D 衰减行为。
- [yr_strategic_fx.json](../../data/yr_strategic_fx.json) 与 [head_games_audio.json](../../data/ra2/head_games_audio.json)：按原版 `sound.ini` 为 `NukeLaunch`、`NukeIntro`、`NukeSiren`、`IronCurtainBlast` 补齐 `"type": "global"`，并在 `yr_strategic_fx.json` 补齐 `NukeSiren` → `snuksire.wav` 条目。
- [game_data.gd](../../scripts/autoload/game_data.gd)：`_load_ra2_sfx()` 末尾同步加载 `yr_strategic_fx.json` 的 `sounds` 段，确保重载音效表不丢失战略超武音效。
- [building.gd](../../scripts/buildings/building.gd)：`fire_superweapon()` 在 `typ == "multimissile"` 时，若发射井可见则经 `NUKETO` 触发一次 `NukeLaunch`（否则显式回退播放 `Ra2Sfx.play("NukeLaunch")` 不重复双播），同步播放 `Ra2Sfx.play("NukeSiren")`，并在我方/友方发射核弹时补充 `EVA_NuclearMissileLaunched` 语音、战报提示与友方目标雷达脉冲。
- [nuke_launch_audio_regression.gd](../../tests/nuke_launch_audio_regression.gd) / [nuke_launch_audio_regression.tscn](../../tests/nuke_launch_audio_regression.tscn)：新增无头混音器（`AudioEffectCapture`）专项回归测试，覆盖局部武器远距衰减对照、5 项战略全局音远距 PCM 峰值、RA2/扩展双模式下我方与敌方远距 `NAMISL` 发射（验证 `snuklaun.wav` 与 `snuksire.wav` 均走全局池且各播一次、未落入 2D 衰减池、`EVA_NuclearMissileLaunched` 及混音器峰值 > 0.001）以及远距核爆落地 `NukeIntro` + `NukeExplosion` 混音器峰值验证。

## 验证范围与证据

- 引擎与隔离环境：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头模式，独立用户目录 `CodexIronTideValidation/nuke-sfx`（位于 `%TEMP%\CodexIronTideValidation-nuke-sfx\`），不触碰玩家正式存档。
- 实测结果（全部退出码 `0`，0 失败，0 ERROR）：
  - `tests/nuke_launch_audio_regression.tscn`：**54 / 54**（真实 `AudioEffectCapture` 混音器 PCM 峰值验证通过）
  - `tests/audio_lifecycle_regression.tscn`：**78 / 78**（`stderr=0`）
  - `tests/strategic_fx_regression.tscn`：**134 / 134**（`stderr=0`）
  - `tests/superweapon_alert_regression.tscn`：**196 / 196**（`stderr=0`）
  - `tests/superweapon_visibility_regression.tscn`：**234 / 234**（`stderr=0`）
- 未验证范围：上述验证覆盖真实 Godot 音频混音器 PCM 波形输出，有头声卡实际外放听感与音量平衡待玩家试玩确认。
