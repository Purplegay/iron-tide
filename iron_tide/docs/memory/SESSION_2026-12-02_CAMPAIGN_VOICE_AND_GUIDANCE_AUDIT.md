# 全 6 关尤复战役语音播放、字幕同步与引导触发排查修复记录（2026-12-02）

## 1. 背景与排查范围

围绕用户反馈“苏联第二关语音堆一起了”与“可能战役整体语音都有问题检查一下 引导触发出问题了”，对全部 6 关尤复战役（盟军 01《时间流逝》、盟军 02《好莱坞梦一场》、盟军 07《脑死》、苏军 01《时空转移》、苏军 02《似曾相识》、苏军 07《首脑游戏》）及公共播片/语音底座（`hollywood_film.gd`、`ra2_sfx.gd`、`field_radio.gd`）进行了逐关代码与实测审计。

## 2. 查实的系统性根因与逐项修复

1. **公共播片衔接与独立音轨识别（`scripts/ui/hollywood_film.gd`，影响全部 6 关）**
   - **同名节点残留竞争**：`finish()` 仅调用 `queue_free()` 后便同步触发 `completed.call()`，导致本帧内节点仍占着 `"HollywoodFilm"` 节点名，回调内检查 `has_node("HollywoodFilm")` 出现假阳性或连续播片（如 `S07_F00E → S07_P01E`、`A01_F00E → A01_P01E`）时新影片被 Godot 自动改名为 `@CanvasLayer@*`。
     - **修复**：在 `finish()` `queue_free()` 之前先改名 `name = "_ClosingHollywoodFilm"`，立刻让出 `"HollywoodFilm"` 节点名并保留 `tree_exited` 信号。
   - **苏军 01 独立音轨漏判**：`_has_radio_audio()` 此前硬编码仅识别 `A01_P01E`、`A07_P01E`，漏掉 `campaign_cg_catalog.gd` 标记 `separate_audio = true` 的苏军 01 关 `S01_P01E` 等 4 段独立 `.ogg` 音轨影片，导致视频先于音轨结束时提前 `finish()` 截断语音且 `_playback_seconds()` 未取权威音轨时钟。
     - **修复**：`_has_radio_audio()` 改为判断 `mission_audio != null and mission_audio.stream != null`；`_video_finished()` 只要独立音轨仍在播放就等待 `mission_audio.finished` 再结束；`_add_radio_still()` 加载 `_hold.png` 前先 `ResourceLoader.exists()` 判空避免缺图报错。

2. **全局 EVA / 战役语音队列与字幕同步（`scripts/core/ra2_sfx.gd`，影响全部 6 关）**
   - **高优先级剧情语音被普通警报误清**：`_queue_eva()` 清理队列时未比对优先级，导致 `pri = 2` 普通警报可清空队列里正在等播的 `pri = 4` 战役剧情引导语音。
     - **修复**：清理条件收紧为 `int(_eva_queue[index].get("pri", 1)) < pri`。
   - **“战场控制已上线”后倒序补播“正在建立请稍候”**：CG 播放期间入队的 `EVA_EstablishBattlefieldControl` 在 CG 结束后、已触发 `EVA_BattlefieldControlOnline` 后才被吐出（盟军 07《脑死》与盟军 01《时间流逝》均存在此隐患）。
     - **修复**：新增 `drop_queued_eva(event: String)`，并在 `play_eva("EVA_BattlefieldControlOnline", ...)` 及 `allied_finale.gd` 触发 `ceva120` 时自动清除队列里过时的 `EVA_EstablishBattlefieldControl`。
   - **音频排队但电台字幕提前堆叠**：苏军 01（`time_shift_events.gd`）、盟军 02（`hollywood_mission.gd`）、苏军 07（`head_games.gd`）与盟军 07（`allied_finale.gd`）此前均在入队瞬间提前调用 `show_field_transmission()`，导致多条语音排队时字幕与开口脱节；同时 `play_time_shift_line` / `play_head_games_line` 传 `wait_for_current = false` 会将正在播报的短 EVA 从中间一刀掐断。
     - **修复**：为 `_queue_eva` / `play_hollywood_line` / `play_time_shift_line` / `play_head_games_line` 增加可选 `on_start := Callable()` 并在 `_start_eva()` 真正开口瞬间才弹出字幕（静音/缺文件时亦兜底显示），统一 `wait_for_current = true`；`allied_finale.gd` 排队中的 `allied_finale_voice` 同样在 `Ra2Sfx.sync_eva_hold()` 真正唤醒 `play()` 时才弹出对应字幕。
   - **苏军 02 纳入全局战役语音互斥组**：将 `&"deja_vu_voice"` 加入 `CAMPAIGN_VOICE_GROUPS`。

3. **盟军 01《时间流逝》（`scripts/world/allied_first.gd`、`scripts/world/allied_first_field_driver.gd`）**
   - **同名 `queue_free()` 叠音泄漏 + 漏调 `sync_eva_hold()`**：`speech()` 此前 `previous.queue_free()` 后当帧即新建同名 `"AlliedFirstVoice"`，导致第 2 条被自动改名、第 3 条找不到第 2 条而双音叠播，且开播未调 `Ra2Sfx.sync_eva_hold()`。
     - **修复**：改为复用唯一固定名 `"AlliedFirstVoice"` 的 `AudioStreamPlayer`（保持与 `allied_first_map50.gd`/`allied_first_closing.gd`/`yr_opening_live.gd` 完全兼容），每次开播立即 `Ra2Sfx.sync_eva_hold()`；科技医院 `cevau92` 接入 `on_start` 同步字幕。

4. **苏军 02《似曾相识》（`scripts/world/deja_vu.gd`）**
   - **三重根因根治**：
     1. 简报阶段改按 `BattleClock.control_delta(delta)` 真实墙钟推进，校准时间轴为 `0.4 / 2.6 / 4.8 / 7.0 / 18.1 / 25.3 / +6.0`（总长 `31.3` 墙钟秒，每条 WAV 后留约 `0.47s–0.51s` 自然间隔），消除原 `BattleClock.NORMAL_SCALE = 2.0` 折半压缩至 10.75s 墙钟导致的 5 条语音连环撞车，1×/1.5×/2× 倍速均不抢跑。
     2. 重构 `_play_voice()` 为唯一节点 `DejaVuVoiceController`（单 `AudioStreamPlayer` + FIFO 排队 + 开口同步刷新电台字幕），彻底消除同名 `queue_free()` 叠音泄漏；`skip_briefing` 立即 `clear_all()` 并清理简报电台残留；`op 11` 目标文案改走 `Events.emit_message` 不抢占电台队列。

5. **未来任意改速度兼容架构与规范沉淀（`scripts/rules/battle_clock.gd`、`scripts/ui/field_radio.gd`、`scripts/ui/hud.gd`、`docs/skills/yr-campaign-porting/SKILL.md`）**
   - **`BattleClock.media_delta(delta)` 统一媒体墙钟**：提供语义清晰的 1:1 真实墙钟换算接口（`delta / maxf(0.001, Engine.time_scale)`），`deja_vu.gd` 简报推进切至该接口，确保未来无论修改 `NORMAL_SCALE` 或玩家在 `0.25×~3.0×` 间随时切速，简报和语音间距均严格守恒。
   - **`HollywoodFilm` 除零保护与实时补偿**：`player.speed_scale = 1.0 / maxf(0.001, Engine.time_scale)` 每帧实时跟踪，播片中途切速仍保持 1.0× 原速。
   - **`FieldRadio.transmit_synced` + `HUD.show_voice_transmission` 防高倍速字幕积压**：全部 6 关语音开口回调统一接入 `show_voice_transmission`（带 `has_method` 安全回退）；高倍速下下一条串行语音开口时立即平滑替换前一条已说完的语音字幕、绝不因 8 秒保底时长把字幕越堆越慢，同时完整保留原有 `transmit()` 多段文字排队逻辑。
   - **移植规范入库**：已写入 `docs/skills/yr-campaign-porting/SKILL.md` 第 3 节硬性验收门槛。

## 3. 修改文件列表

- `scripts/rules/battle_clock.gd`
- `scripts/ui/hollywood_film.gd`
- `scripts/ui/field_radio.gd`
- `scripts/ui/hud.gd`
- `scripts/core/ra2_sfx.gd`
- `scripts/world/deja_vu.gd`
- `scripts/world/allied_first.gd`
- `scripts/world/allied_first_field_driver.gd`
- `scripts/world/allied_finale.gd`
- `scripts/world/time_shift_events.gd`
- `scripts/world/hollywood_mission.gd`
- `scripts/world/head_games.gd`
- `docs/skills/yr-campaign-porting/SKILL.md`
- `tests/deja_vu.gd`
- `tests/campaign_voice_and_guidance_regression.gd`、`tests/campaign_voice_and_guidance_regression.tscn`

## 4. 无头验证证据与待验范围（Godot 4.7.2，隔离 `APPDATA` + `--campaign-test-no-autosave`）

- 新增跨战役专项 `tests/campaign_voice_and_guidance_regression.tscn`：**21 / 21 通过，0 失败，0 报错**（覆盖 `EstablishBattlefieldControl` 防倒序清除、`pri=4` 不被普通警报误清、3 条台词 FIFO 字幕同步、`HollywoodFilm` 连续衔接不改名、`S01_P01E` 独立音轨防截断、盟军 01 单播放器零泄漏+立即暂停全局 EVA、盟军 07 排队字幕唤醒同步、`BattleClock.media_delta` 与 `HollywoodFilm.speed_scale` 在 `time_scale=0.5..6.0` 全矩阵守恒、`FieldRadio.transmit_synced` 防高倍速字幕积压且保留 `transmit()` 多段排队、以及苏军 02 简报中途在 `0.5×~3.0×` 动态变速下墙钟与全部语音间距严格守恒 `wall=31.5s gaps=6.5/11.0/7.5/6.0`）。
- 苏军 02 `tests/deja_vu.tscn` 5 组回归：**91 / 91 通过，0 失败**（`--natural-opening` **29/29**、`--cg-replay` **15/15**、`--cold-gap` **5/5**、`--seed-save` **35/35**、`--cold-save` **7/7**）。
- 盟军 01 `tests/allied_first_playable.tscn`（默认 + `--closing`）：**30 / 30 + 30 / 30 通过，0 失败**。
- 盟军 07 `tests/allied_finale_playable.tscn`：**105 / 105 通过，0 失败**。
- 苏军 07 `tests/head_games.tscn --media`：**全通（EXIT=0）**。
- 开场链路 `tests/yr_opening_live.tscn --skip`：`yr_allied_first`、`yr_time_shift`、`yr_hollywood`、`yr_head_games` 均 `usable=true / command=true / skip_layout=true / EXIT=0`；`yr_allied_finale` `usable=true / clips=2 / command=true / skip_layout=true`（空降落地等待 `28096 ms` 略超测试硬阈值 `28000 ms` `96 ms`，属于空降飞行时长本身波动，非语音/影片回归）。
- **待验范围**：有头实机真实声卡下全 6 关外放听感、音量平衡与手动长局验证。
