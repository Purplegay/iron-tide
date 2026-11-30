# 红警 3 / 起义时刻：首次接敌与正式战斗音乐

2026-11-30，按用户问题调查“为什么有些视频看起来第二次交火才响战斗 BGM”。仅审计资料，未改游戏、音频或存档。此前占优、胜利与 Red Alert 详见 `docs/UPRISING_MUSIC_AUDIT.md`。

## 原始证据

- 仓库根 `refs/ra3-sdk/installed/SAGEXML/PathMusic/`（本体 Mod SDK）与 `refs/ea-modding-support/Uprising/Xml/PathMusic/`（起义官方 Modding Support）不是引擎 C++ 源码。对两份 `StandardPathMusicGameDynamicState.xml` 做 `git diff --no-index --ignore-space-at-eol`，起义多 47 行，均属 Red Alert 状态及转移；常规交战阈值不变。
- 起义 XML 33–66、136–152、255–333、430–449、568–584、710–715：开局 `BaseBuilding` 发 `Base`。轻度交战 `SkirmishSmall` 要本地玩家发起、针对本地玩家这两个方向各满足 `Count=1` / `Time=20s`，不限制在画面内；从开局可进入 `ThreatLevel1`，发 `Threat1`。另有开局直达 `GeneralCombat` 的转移，不先写死交战轮数。
- `GeneralCombat` 发 `Combat`，配置要求两个方向各 `Count=3` / `Time=20s`、`ON_SCREEN`，交战条件检查间隔 `0.5s`；若已在 `ThreatLevel1` 或 `ThreatLevel1_1`，对应状态还须已进入至少 20 秒。战后回落 `ThreatLevel1_1`（少了强烈前奏）；常规战斗回落要求该状态已进入至少 20 秒且最近 60 秒两个方向均无符合条件的交战。
- 因此第一次短交火可能只进轻度威胁，第二次达到门槛才听见正式战斗段；同一场持续交战也可能升级，不存在固定“第二波才放”的标准规则。不要把 20 秒滚动统计窗口混同于从威胁状态升级的最低驻留门槛。
- `PathMusicEvents.xml` 发事件，`BasePathMusicEvent.xml` 分别引用 `AUDIO:Pathfinder\RA3Music\pc\RA3Music.h`、`AUDIO:Pathfinder\RA3EPMus\PC\RA3EPMus.h`；本轮在 refs 未定位到对应起义工程/头文件。未从实机确认交战计数如何去重、屏幕判定、转移同时成立时的优先级、事件对应实际曲目和起播节拍；未看指定视频。战役或挑战地图可能使用独立脚本状态，不一概套用标准状态。
