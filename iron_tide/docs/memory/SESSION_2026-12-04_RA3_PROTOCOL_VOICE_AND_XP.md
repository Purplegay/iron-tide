# v1.00.20.01 RA3 机密协议升级语音与经验节奏修复 · 2026-12-04

本记录取代 `SESSION_2026-12-03_RA3_SOVIET_PROTOCOLS.md` 中“击杀经验采用工程换算 max(25,造价) × 12%”及 RA3 1.0 威胁阈值 `12500/37500/300`，并取代 `SESSION_2026-12-03_RA3_PROTOCOL_EVA.md` 中“解锁初始可用不播就绪、未接被动协议升级语音”的旧口径。

## 1. 起义时刻 1.1 零售版核查结论

以本机 Steam 正版《红色警戒 3：起义时刻》（`RA3 Uprising 1.1`，`StaticStream.big` / `GlobalStream.big` / `EnglishAudio.big`）为第一对照来源，辅以 `refs/ra3-sdk/unpacked/XMLFiles/` 解释字段：

1. **点击确认解锁/升级协议的语音链（零售二进制已证实）**：
   - **3 项被动升级协议**（`PlayerSpellBook.xml` `PlayerPowerManager.OnAvailableEvaEvent` -> `GlobalStream.big` `EvaEvent` -> `Multisound`）：
     - `PlayerTech_Soviet_CrushPuppies`（碾压强化）：`EvaEvent:CrushTreadsUpgradeAuthorized` -> `Multisound:Seva_GrinderTreadsUpgradeAuthorizedWithSFX` -> `AudioEvent:Seva_GrinderTreadsUpgradeAuth`（EVA，2287ms）+ `AudioEvent:SOV_GrinderTreads`（`SPGrind_treaStara..e` 5 条 UI 音效）。
     - `PlayerTech_Soviet_TerrorDroneEggs`（恐怖机器人奇袭）：`EvaEvent:TerrorDroneSurpriseUpgradeComplete` -> `Multisound:Seva_TerrorDroneSurpUpradeCompleteMS` -> `AudioEvent:Seva_TerrorDroneSurpUpgAuth`（EVA，2868ms）。
     - `PlayerTech_ProductionBonus_Soviet`（大规模生产）：`EvaEvent:MassProductionUpgradeAuthorized` -> `Multisound:Seva_MassProdUpgradeAuthMS` -> `AudioEvent:Seva_MassProdUpgradeAuth`（EVA，2200ms）+ `AudioEvent:SOV_Mass_Production`（`SSP_massProductionA` UI 音效，3006ms）。
   - **12 项主动技能协议**（`PlayerSpellBook.xml` `EvaAnnounceSpecialPowerReadyClientUpdate`，`JustMonitorPercentReady="true"` 且 `CheckPlayerPowerVisibility="true"`）：
     - 确认解锁/升级后，只要玩家拥有可用苏联建造厂且该槽位剩余冷却 `<= 0.001`，即从未可见转为可见且 100% 就绪，触发对应等级的 Ready EVA 语音；
     - 同一次确认同时解锁同一槽位多阶节点时，按 `Eva.xml` `<OtherEvaEventToBlock>` 仅播报最高阶；
     - 若从冷却中的低阶升阶（按比例继承冷却 `> 0.001`），则不提前报就绪，待冷却归零时由 `tick()` 播报。
   - **协议经验满升阶获点提示音（零售二进制已证实）**：
     - `UIMouseTacticalPlayerTechStoreButton` 与 `UIConfigList` 引用 `AudioEventOverridable:U_PowerPointReceived` -> `AudioFile:SPAvailableB`（2000ms）。
     - `EvaEvent:SecurityPointGranted` 在 `GlobalStream.big` / `StaticStream.big` 中无遭遇战引用者（仅战役脚本调用），故遭遇战升阶不强播该 EVA，仅播原版 `U_PowerPointReceived`。

2. **协议经验积累与威胁值机制（零售二进制已证实）**：
   - `PlayerTechRank_Rank1..9`：`ExperiencePointsToNextRank = 360`（24 格圆环每格 `15` 点）；`PlayerTemplate:Soviet`：`TechRankPointsPerSecond = 1`、`InitialTechPoints = 1`。
   - `StaticStream.big` `RedAlertTemplate:BaseRedAlert` 二进制字段：
     - `OrangeAreaThreatThreshold = 20000`（RA3 1.0 SDK 为 `12500`）
     - `RedAreaThreatThreshold = 49000`（RA3 1.0 SDK 为 `37500`）
     - `MaxAllowedThreat = 50000`
     - `KillThreatMultiplier = 0.75`、`DeathThreatMultiplier = 3.0`
     - `Yellow/Orange/RedAreaThreatDecayPerSecond = 50 / 150 / 50`（RA3 1.0 SDK 红区为 `300`）
     - `Yellow/Orange/RedAlertTechPointMultiplier = 1.0 / 1.5 / 2.0`
   - 协议经验不通过击杀直接加点；击杀与战损仅推进威胁条，从而把时间经验增速从黄区 `1.0×`（15s/格、6 分钟/点）提升到橙区 `1.5×`（10s/格、4 分钟/点）或红区 `2.0×`（7.5s/格、3 分钟/点）。
   - 项目旧实现此前在 `ra3_soviet_protocols.gd` `on_actor_died()` 中遗留了 `val * 0.12 * threat_xp_multiplier` 击杀直加经验，导致击杀 2~3 台主战坦克即立刻升阶满级。

## 2. 实际改动文件

- 资源提取存档（仓库外 `../refs/ra3-protocol-upgrade-audio/`）与导入产物：
  - `iron_tide/assets/ra3/ui/protocol/{Seva_GrinderTreadsUpgradeAuth,Seva_TerrorDroneSurpUpgAuth,Seva_MassProdUpgradeAuth}.wav`（SHA-256 与提取解码文件一致，已完成 `--import`）。
  - `iron_tide/assets/ra3/t1_soviet/protocol_ui_audio/{AudioFile_SPAvailableB,AudioFile_SPGrind_treaStar[a-e],AudioFile_SSP_massProductionA}.wav` 及 `iron_tide/data/ra3_t1_protocol_ui_audio.json`（新增 `r3sfx_protocol_point_awarded`、`r3sfx_protocol_grinder_treads`、`r3sfx_protocol_mass_production`）。
- 规则与 UI：
  - `iron_tide/data/ra3_soviet_protocols.json`：更新 `threat` 为起义时刻 1.1 零售版 `20000 / 49000 / 50000` 及衰减 `50 / 150 / 50`。
  - `iron_tide/scripts/rules/ra3_soviet_protocols.gd`：补全 3 项被动 `unlock_voice`/`unlock_sfx`；拆分 `has_operational_yard()`；新增 `unlock_batch()` 与 `_announce_unlocked()`（支持被动授权语音+音效、主动解锁/升级即报就绪、同线批量仅报最高阶、冷却继承不误报及暂停期间正常发声）；`add_xp()` 升阶播 `r3sfx_protocol_point_awarded`；移除 `on_actor_died()` 中击杀直加协议经验的遗留代码并同步默认威胁参数。
  - `iron_tide/scripts/ui/ra3_protocol_bar.gd`：`commit()` 改调 `Rules.unlock_batch(battle, "ally", pending)`。
- 回归测试与版本文档：
  - `iron_tide/tests/ra3_soviet_protocols.gd`：扩展至 178 项（覆盖起义 1.1 威胁区、黄区 15s 亮 1/24 格、击杀/阵亡只增威胁不直加 XP、被动 3 项 + 主动确认解锁语音、暂停确认语音、批量同线仅播最高阶、冷却中升阶不误报、升阶提示音及敌方隔离）。
  - `iron_tide/project.godot`（`1.00.20.01`）、`docs/CHANGELOG.md`、`README.md`。

## 3. 验证范围与未验证项

- **隔离无头验证**（Godot 4.7.2 控制台版，独立 `APPDATA` 于 `.validation/protocol-voice-xp-1204`）：
  - `--headless --path . --import`：10 条新增 WAV 全部完成导入并生成 `.wav.import`。
  - `res://tests/ra3_soviet_protocols.tscn`（`--fixed-fps 60`）：**178/178 通过，EXIT=0**。
  - `res://tests/ra3_soviet_protocols.tscn`（变帧）：**178/178 通过，EXIT=0**。
  - `res://tests/ra3_protocol_2d_3d_regression.tscn`（`--fixed-fps 60`）：**133/133 通过，EXIT=0**。
  - `res://tests/support_target_ui_regression.tscn`（`--fixed-fps 60`）：**162/162 通过，EXIT=0**。
  - 注：日志中存在工作区并发未跟踪脚本 `scripts/world/ra3_formation_preview.gd:325` 的既有解析报错，与本次协议改动无关，未予修改。
- **待人工验证**：有头实机试听各协议升级语音/音效混音音量平衡，以及完整遭遇战实战中协议攒点节奏手感；未重新打包。
