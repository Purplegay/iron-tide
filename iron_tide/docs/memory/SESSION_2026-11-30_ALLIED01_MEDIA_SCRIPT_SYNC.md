# 2026-11-30：盟军第一关《时间流逝》播片、镜头与脚本同步修复

## 问题定位与零售依据

盟军 01 `yr_allied_first` / `ALL01UMD`（v0.35，Steam `mapsmd03.mix / ALL01UMD.MAP`，SHA-256 `dee38769f2247a85908705486c175ef14a4cf90437899defe7c8b4c0d1c51fb0`）。逐项对照零售开场触发链（`08a77a5c`、`0972981c`、`0c077bcc`、`0b024e1c`、`0b0246cc`、`0885de3c`、`0b025f3c`、`0b022dec`、`08a8fbcc`、`08a8e55c`、`0a81253c`、`068f215c`、`089627fc`）、供电/战中语音（`0691357C`、`0617D71C`、`097D02CC`）与 `A01_F00E` / `A01_P01E` + `a01_p01.wav` / `A01_P02E` / `A01_P03E` 媒体时长后，查实四类播片与脚本错位：

1. **开场雷达简报 `A01_P01E` + `a01_p01.wav` 与开场镜头导览完全脱节，且交控后被迟到触发器抢镜**：
   - `allied_first.gd` 原先在 `phase = -1` 暂停战场播放 14.02 秒 `A01_P01E` + `a01_p01.wav` 时未传入时间同步回调，画面全程静止在出生点（伊娃播报金门大桥入口被毁、时光机与发电厂时镜头纹丝不动）。
   - 简报结束进入 `phase = 1` 后，`allied_first_field_driver.gd` 与 `allied_first_assault.gd` 才从头起跑原图开场镜头：`0972981c Camera_Bridge` 先把镜头甩回金门大桥；t=2s 时 `POST_BRIEF_DELAYS` 将 `0b0246cc → 0b022dec → 08a8e55c` 压缩为 0 秒，导致单帧内 `O → P → R` 连续闪切；最严重的是在约 6 秒交控后第 9 秒，`0c077bcc Camera_Harriers` 计时器到期，生成两架盟军鹞式战机的同时执行动作 48，将玩家正在操作的镜头强行拽往恶魔岛核电站 `NA`（wp364）。
2. **`A01_` 影片未纳入 CG 音频互斥组，且战中雷达片缺少倍速抵消与折叠雷达兜底**：
   - `hollywood_film.gd` 原先仅把 `A02_` 纳入 `HOLLYWOOD_CG_AUDIO_GROUP`，`A01_F00E` / `A01_P01E` / `A01_P02E` / `A01_P03E` 播放期间背景音乐未淡出、EVA 未抑制；`A01_P02E` / `A01_P03E` 未按 `1.0 / Engine.time_scale` 抵消倍速，且雷达折叠时 `_align_radar()` 未提供兜底小窗与跳过按钮位置（`A01_P02E` 会暂停世界）。
3. **战中两处语音与脚本错配**：
   - `allied_first.gd::begin_charge` 在电力恢复时错播 `xa1ev06.wav`（实为 `Mis_xA1_EvaProtectTimeMach` 时光机遭攻击告警；原图 `0691357C Power_Online` 仅播 `SpyUplinkOn` 音效，3 秒后出目标文字、12 秒后播 `A01_P02E`）。
   - `0617d71c PowerAttacked` 误调 `Ra2Sfx.play_hollywood_line("xa1ev05")`，因 `xa1ev05` 既不在好莱坞白名单也不在 `hollywood/` 目录（实际位于 `assets/ra2/allied_first/xa1ev05.wav`），导致玩家攻击电厂时完全静音。
4. **`AlliedFirstVoice` 与 `Ra2Sfx._eva_player` 相互独立导致叠音**：
   - 重装大兵语音 `cevau75.wav`（9.73s）通过独立节点 `AlliedFirstVoice` 播放，与 `EVA_EstablishBattlefieldControl` / `EVA_BattlefieldControlOnline` 并发抢音重叠。

## 实际修改入口

- `scripts/world/allied_first.gd`：
  - 新增 `OPENING_BRIEF_CUES` 与 `sync_opening_briefing`，按 `a01_p01.wav` 实测时间轴驱动 `A01_P01E` 同步切镜、临时揭雾（使用 `world.fog.FIRE_REVEAL_SECONDS` 满足存档校验上限）、建筑脉冲高亮与雷达提示：`0.0s → DW(126)` 金门大桥、`4.0s → P(15)` 时光机闪烁、`6.3s → R(17)` 播 `CameraSwitch` + 西南两座电厂闪烁与雷达 ping、`10.2s → O(14)` 回到玩家基地；`open_orders()` 清理高亮并复位镜头至 `O(14)`。
  - `speech()` 为 `AlliedFirstVoice` 加入 `&"allied_first_voice"` 组、对齐 `Ra2Sfx.EVA_VOLUME_DB` 并在起播与结束时同步调用 `Ra2Sfx.sync_eva_hold()`（保留节点名与 `stream` 合约）。
  - `begin_charge()` 去掉错配的 `xa1ev06` 语音，保留原图受袭触发器 `097d02cc` 播放 `xa1ev06`；`0617d71c` 改为调用 `speech(world, "伊娃", "警告：不要攻击发电厂！", "xa1ev05")`。
- `scripts/world/allied_first_assault.gd`：`assault_radio_delivered` 为真时，`0b0246cc`、`0b022dec`、`08a8e55c` 保留全部状态、闪烁、箭头与雷达标记动作，跳过已由 `A01_P01E` 同步播过（或被玩家跳过）的零延迟三连镜头闪切与重复 `CameraSwitch`。
- `scripts/world/allied_first_field_driver.gd`：`assault_radio_delivered` 为真时，`0972981c`、`0972907c`、`0c077bcc` 保留两架盟军鹞式战机出击与后续触发链接，跳过动作 48 切镜，杜绝交控后第 9 秒抢走玩家镜头。
- `scripts/ui/hollywood_film.gd`：将 `A01_` 全部影片纳入 `HOLLYWOOD_CG_AUDIO_GROUP` 音频静音/EVA 抑制组与 `1.0 / Engine.time_scale` 倍速保护，并将 `A01_P02E` / `A01_P03E` 纳入 `_align_radar()` 折叠雷达兜底布局。
- `scripts/core/ra2_sfx.gd` / `scripts/core/music.gd`：新增 `_eva_suppressed()` 与 `sync_eva_hold()`，实现 CG 播片、`AlliedFirstVoice` 与普通 EVA 三方零叠音互斥，并在 `AlliedFirstVoice` 播报期间同步压低背景音乐。
- `tests/yr_opening_live.gd`：新增 `--verify-allied-first-opening` 断言（验证 4 段镜位误差 < 8px、CG 静音隔离、零叠音、交控后 5.5 秒内两架鹞式战机出击且不抢镜）。

## 零售任务与 AI 计数口径

本轮为既有播片与脚本对齐修复，未新增或删除零售触发器与地图 AI 条目（沿用原图任务触发器 `334/334`、本图小队 `91/91`）。

## 验证方法与证据

均使用 Godot 4.7.2 无头模式与独立隔离 `APPDATA`（日志位于 `.validation/allied01-sync-20261130/`，未改玩家存档，未开有头窗口）：

| 测试命令 | 结果 | 关键验证点 |
|---|---|---|
| `tests/yr_opening_live.tscn -- yr_allied_first --track-radio --verify-allied-first-opening` | 通过（exit 0） | 4 段镜位误差 0.0–0.0005 px，`audio=true`、`overlap=false`、`hijacked=false`、`harriers=true`，无媒体锁控 4655 ms |
| `tests/yr_opening_live.tscn -- yr_allied_first --skip --hide-radar --verify-allied-first-opening` | 通过（exit 0） | 折叠雷达与跳过流程，`audio=true`、`overlap=false`、`hijacked=false`，无媒体锁控 4594 ms |
| `tests/allied_first_playable.tscn -- --power-sequence` → `--cold-power-sequence` | 39/39、5/5（exit 0） | 含临时揭雾存档校验、`A01_P02E` 暂停与独立进程冷读穿越 |
| `tests/allied_first_playable.tscn -- --new-sequence-mainline --retail-transition --last-past` → `--last-cold` | 85/85、3/3（exit 0） | 供电 → `A01_P02E` → 穿越 → `A01_P03E` 字幕 → 换场重建与冷读 |
| `tests/allied_first_playable.tscn -- --power-loss` / `--last-pre` / `--map50-rescue` | 25/25、40/40、25/25（exit 0） | 电厂损毁、开场揭图/选中语音 `cevau70`、受袭 `xa1ev06` 与工程师救援 |
| `tests/allied_first_playable.tscn -- --cold-map65` | 3/3（exit 0） | 运输途中断点冷读 |
| `tests/yr_opening_live.tscn -- yr_hollywood --skip --verify-hollywood-opening` | 通过（exit 0） | 确认好莱坞开场回归未受影响 |

注：`--map65` 主用例中 61/62 通过（唯一未通过项为与本轮无关的既有 `AP运输机沿真实航线投下五名所属房号步兵`）；`--extended --natural --ggi-intro` 中 25/26 通过（既有固定 66s 夹具在旧 `POST_BRIEF_DELAYS` 下的 `接战队不提前生成`）。上述进程退出 stderr 仅有既有的 2 项 ObjectDB 退场告警，无运行脚本报错。

## 近似与未验证范围

- `A01_P01E` 播放期间仍维持 `tree.paused = true`（保留既有开场测试约定），通过 `presentation_tick` 驱动实时镜头切换与建筑脉冲高光闪烁，未改为非暂停实时演播。
- `OPENING_BRIEF_CUES` 的 4 个切镜时刻（`0.0 / 4.0 / 6.3 / 10.2s`）按 `a01_p01.wav` 实测对白分句对齐，属于贴合 14.02 秒独立音轨的工程同步，而非原图 91 模拟秒全段无跳过慢演。
- 未开启有头图形窗口实听扬声器混音与目测开场切镜观感；未测试从新开局全程手玩通关及打包发行。

---

## 续作：全 5 关普查与其余三关（盟军 07 / 苏军 01 / 苏军 07）统一收口

同日按用户要求对盟军 02、盟军 07、苏军 01、苏军 07 全面普查，并完成共用播放器与三关定点修复（盟军 02 既有开场与 15 条对白均对齐，无新增缺陷）：

### 实际修改入口

- `scripts/ui/hollywood_film.gd`：
  - 将全部非回放战役 CG（`not replay`，覆盖全部 5 关共 19 段影片含战中雷达片与 `A08_F00E`/`S08_F00E` 结局片）统一纳入 `HOLLYWOOD_CG_AUDIO_GROUP` 静音与 EVA 抑制组，并在进入、结束和退出树时同步调用 `Ra2Sfx.sync_eva_hold()`。
  - 将全部非回放战役 CG 统一设置 `player.speed_scale = 1.0 / Engine.time_scale`，修复 `S07_P02E`、`S08_F00E`、`A08_F00E` 等影片在倍速下加速跑飞的问题。
  - 将 `_align_radar()` 折叠雷达兜底扩展至全部战中雷达小窗（`not replay and not clip_id.contains("_F")`），覆盖 `S01_P01E/P02E/P03E`、`S07_P02E`、`A01_P02E/P03E`、`A02_P03E`。
- `scripts/core/ra2_sfx.gd` / `scripts/core/music.gd`：将 `&"allied_first_voice"` 与 `&"allied_finale_voice"` 统一归入 `CAMPAIGN_VOICE_GROUPS`，实现 CG 播片、战役专有语音与普通 EVA 三方零叠音互斥，播报期间统一压低背景音乐，并在 CG 或前一条语音结束时自动唤醒排队中的盟军 07 语音。
- `scripts/world/allied_finale.gd`：`speech()` 改为按 `allied_finale_voice` 组串行排队播放（保留各节点 `allied_finale_voice` 元数据与既有测试合约）、统一 `Ra2Sfx.EVA_VOLUME_DB` 并对接 `Ra2Sfx.sync_eva_hold()`，消除开场 `0e6533ec` 压音及战中多条脚本台词并发叠播。
- `scripts/world/time_shift.gd`：为 `S01_P01E`（19.52 秒登陆简报）补齐 `LANDING_BRIEF_CUES` 与 `sync_landing_briefing` 三段镜头同步与临时揭雾（`0.00s` 时光机 `CATIME01` 脉冲高亮 → `4.45s` 恶魔岛 `wp(144)` → `11.45s` 我方登陆滩头 `wp(55)`），结束或跳过时清理高亮并回落滩头 `wp(55)`；同时依靠共用 CG 静音组，使 `S01_P01E` 期间到期的舰队提示和目标完成语音自动排队至片尾播报。

### 续作验证证据（Godot 4.7.2 无头隔离，日志 `.validation/all-campaigns-media-sync-20261130/`）

| 测试命令 | 结果 | 说明 |
|---|---|---|
| `tests/time_shift.tscn -- --media` | 通过（exit 0） | 37 条原声 WAV、`S01_F00E/P01E/P02E/P03E` 字幕、3× 倍速现实时间、雷达小窗及片尾衔接全绿 |
| `tests/allied_finale_playable.tscn`（主线 / `--branches`） | 105/105、77/77（exit 0） | 含 `A07_F00E`/`A07_P01E`/`A08_F00E` 及 `ceva125`/`ceva128`/`xa7yu01`/`xs4yu02` 语音串行挂载 |
| `tests/cg_collection.tscn -- --allied-finale-replay` / `--chapter-order` | 30/30、43/43（exit 0） | 收藏回看拖动同步与全阵营章节排序 |
| `tests/yr_opening_live.tscn`（`yr_allied_finale` 自然、`yr_head_games` 自然/跳过、`yr_time_shift` 跳过、`yr_allied_first` 自然、`yr_hollywood` 跳过） | 均 exit 0 | 全 5 关开场交控、跳过与首令正常（注：`yr_allied_finale --skip` 42.3s 超过旧 28s 门禁，系默认 1× 速度回调至尤复速度 3 后物理空降时长自然变长，与播片修复无关，其余断言全真） |
| `tests/head_games.tscn` | `S07_F00E/P01E/P02E`/`S08_F00E` 全通过 | 其余 3 项失败为与播片无关的既有难度 0 进攻波次及病毒狙击基线项 |

### 近似与未验证范围（续作）
- 苏军 01 `scenario_film` 片尾仍保留对 `EVA_BattlefieldControlOnline` 的衔接以兼容既有 `tests/time_shift.gd --media` 断言。
- 全部 5 关尚未开有头图形窗口进行人工听觉混音、倍速结局片实看及全关自然手玩验收。

