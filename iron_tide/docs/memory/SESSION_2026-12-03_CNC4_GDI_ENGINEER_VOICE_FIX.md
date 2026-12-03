# C&C4 GDI 全阵容语音漏项修复与 RA3 苏联建造语音补齐记录

- **日期**：2026-12-03
- **版本**：`v0.38`（`iron_tide/project.godot`）

## 1. 排查与根因

1. **核心漏音（28 个扩展 GDI 单位/建筑 + 15 项指挥官支援技能静音）**：
   - `iron_tide/scripts/autoload/game_data.gd` 的 `_load_yr_pack()` 只从数据包顶层 `"sounds"`（`sounds.entries` / `sounds.specs`）加载音频；此前 `tools/cnc4/merge_gdi_roster_ext.mjs` 将 28 个扩展 GDI 单位/防御建筑（含 GDI 工程师 `C4GDI_ENGINEER`）和 15 项指挥官支援技能的 274 条音频条目、163 条规格误写入 `iron_tide/data/cnc4_gdi.json` 顶层 `"audio"` 字段，导致运行时全部未加载。
2. **C&C4 GDI 全阵容细项遗漏**：
   - **选中语音被条件覆写抢先匹配**：`GDIInfantryJ.xml` 中修理覆写 `VoiceSelectRepairMS` 排在主 `<AudioArrayVoice>` 的 `GDI_InfJEngineer_VoiceSelectMS` 之前，此前工程师 `select` 抓成了 `voiSelRep`。
   - **12 个单位缺少正版专属 `VoiceDie` 真人阵亡配音**：原版 `EnglishAudio.big` 中存在 `GDI_InfJEngineer_VoiceDie`、`GDI_Commando_VoiceDie`、`GDI_InfO/S/T/V/WZone*_VoiceDie`、`GDI_VehABWolf/ACTalon/AFRefractor/YSpartanTank/LMastodon_VoiceDie*`，此前步兵阵亡误配成坦克爆炸声 `WUVehic_explMG`，且 8 个进攻系载具（斗牛犬/利爪/打击者/战狼/冲击波/沙暴/猛犸/棱镜）与 7 个扩展防御建筑完全缺失 `die` 槽位。
   - **8 个单位/防御建筑缺失或误抽武器开火音效**：`C4GDI_ARMADILLO`（`FiringLoopSound="GDI_Armadillo_VehM_MachineGunFireLoop"`）、`C4GDI_CAPTAIN`（`GDIInfantryWProps.xml` 的 `GDI_ZoneCaptain_InfW_IonCannonWeaponImpactExplosionMS`）、`C4GDI_ARCHANGEL`（继承自 `GDIAircraftDHealingWeaponBase` 的 `GDI_Archangel_AirD_HealBeamFireMS`）、`C4GDI_BUNKER`（原缺失，`FiringLoopSound="GDI_Bunker_StrB_MachineGunFireLoop"`）、`C4GDI_HURRICANE`（原误抽为传感器命中音，改为 `GDI_Hurricane_AirC_GatlingGunWeaponFireLoop`）、`C4GDI_ENFORCER`（原误抽为榴弹拉栓音，改为 `GDI_ZoneEnforcer_InfS_MachineGunFireLoopMS`）、`C4GDI_HAMMERHEAD`（改为 `GDI_Hammerhead_AirQ_GatlingGunWeaponFireLoop`）、`C4GDI_WOLF`（改为 `GDI_Wolf_VehAB_MachineGunFireLoop`），以及 `C4GDI_FIREHAWK`（补提 `GDI_Fireahwk_AirH_RocketWeaponFire`）。
   - **12 个弹道/导弹/火炮单位与防御塔缺失命中爆炸音（`impact_sound`）**：`C4GDI_TROOPER`、`C4GDI_SPARTAN`、`C4GDI_DEFENDER`、`C4GDI_RAIDER`、`C4GDI_RHINO`、`C4GDI_JUGGERNAUT`、`C4GDI_SHEPPARD`、`C4GDI_FIREHAWK`、`C4GDI_CONDUCTOR`、`C4GDI_KODIAK`、`C4GDI_FALCON`、`C4GDI_SKYSTRIKE`。
   - **自动采集站无语音**：`iron_tide/data/cnc4_mining.json` 的 `C4GDI_MINING_STATION` 缺少 `voice` 定义。
   - **五处实机播音缺口**：`SpecialPower_GDI_EngineerElite` 己方空投未播 `created` 语音；`Cnc4GdiAbilities._tick_healer_beams()` 修复未播治疗光束音效；乳齿象 4 发扫射后 3 发（`_tick_mastodon_combat`）未播主炮开火音；帕拉丁点防反导激光（`_tick_point_defense`）未播激光音；斯巴达自动炮塔残骸开火未播炮击音。
3. **RA3 苏联建造完成语音漏播**：
   - `data/ra3_soviet_t1.json` 与 `data/ra3_soviet_tech.json` 全 23 个单位的建造语音键名为 `voice.create`，而 `Ra2Sfx.voice_id()` 只查 `"created"` 且 `building.gd` 生产完成时仅对幻影坦克和 `cnc4_model` 播 `"created"`。

## 2. 实际改动

- **`tools/cnc4/merge_gdi_roster_ext.mjs`**：改为将扩展音频直接合入 `gdi.sounds`（保留重叠 key 原路径），并清理 `delete gdi.audio`。
- **`tools/cnc4/patch_gdi_missing_audio.mjs`**（新增）：从正版 C&C4 `StaticStream.big` / `GlobalStream.big` / `EnglishAudio.big` 补提 41 个原版 WAV：
  - `C4GDI_ENGINEER` 正常待机选中 `GUEngin_voiSelecta/b/c` 与专属步兵阵亡 `GUEngin_voiDieShota/b/c`；
  - `C4GDI_COMMANDO`、`C4GDI_DEFENDER`、`C4GDI_ENFORCER`、`C4GDI_LANCER`、`C4GDI_RAIDER`、`C4GDI_CAPTAIN`、`C4GDI_WOLF`、`C4GDI_TALON`、`C4GDI_REFRACTOR`、`C4GDI_SPARTAN`、`C4GDI_MASTODON` 各自原版 `VoiceDie`；
  - `C4GDI_ARMADILLO`、`C4GDI_CAPTAIN`、`C4GDI_ARCHANGEL`、`C4GDI_BUNKER`、`C4GDI_HURRICANE`、`C4GDI_ENFORCER`、`C4GDI_HAMMERHEAD`、`C4GDI_WOLF`、`C4GDI_FIREHAWK` 共 9 组原版武器开火/连射音效；
  - 为 12 个弹道/导弹/火炮单位与防御塔补齐 `impact_sound` 命中爆炸音；
  - 为其余 8 个进攻系载具、7 个扩展防御建筑及 `C4GDI_MINING_STATION` 补齐 `die` / `voice`（合入 `data/cnc4_gdi.json` 与 `data/cnc4_mining.json`，`cnc4_gdi.json` 现含 595 条 `entries`、340 条 `specs`，无游离 `audio` 键）。
- **`iron_tide/scripts/rules/cnc4_player_powers.gd`**：己方「精英工程师空投」落地补播 `created` 语音；斯巴达自动炮塔残骸开火补播 `CNC4_C4GDI_SPARTAN_fire`。
- **`iron_tide/scripts/units/cnc4_gdi_abilities.gd`**：`_tick_healer_beams()` 修复成功、`_tick_point_defense()` 点防反导、`_tick_mastodon_combat()` 乳齿象扫射后 3 发均补播对应武器音效。
- **`iron_tide/scripts/core/ra2_sfx.gd`** & **`iron_tide/scripts/buildings/building.gd`**：`voice_id()` 对 `"created"` 回退 `"create"`；单位生产完成时凡 `Ra2Sfx.has_voice(ud, "created")` 均播单位入场语音（不影响无 `created` 键的 RA2/YR 单位继续播 `EVA_UnitReady`）。
- **`iron_tide/tests/cnc4_gdi_full_roster_regression.gd`**：补全对全 38 个 C&C4 GDI 单位（`select/move/attack/created/die` + 武器 `report` + `impact_sound`）、全 13 座 C&C4 GDI 建筑（`select/deploy/die` + 武器 `report`）、全 15 项指挥官支援技能音频、GDI 工程师待机真声与步兵阵亡真声、飓风与防御碉堡原版机炮音效及 RA3 苏联 `create` 兼容的断言。

## 3. 验证与未验证范围

- **资源导入**：Godot 4.7.2 无头隔离 `--import` `0` 报错，新增 41 个原版 WAV 全部完成导入。
- **无头隔离回归**（独立临时 `APPDATA`）：
  - `res://tests/cnc4_gdi_full_roster_regression.tscn`：**810/810** 全通过（`failed=0`）。
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：`CNC4_GDI_DONE errors=0`。
  - `res://tests/command_voice_regression.tscn`：`FAILS=0`（注：`audio_regression.tscn` 依赖声卡混音电平峰值，不适用于无头 Dummy 音频驱动）。
- **未验证范围**：有头实机战斗混音音量平衡与连续操作听感待玩家进局确认；另注 `C4GDI_JUGGERNAUT` 正版 `VoiceSelectMS` 自身即引用 `GUJugge_voiSelBata/b/c`，已保留原版引用。
