# 2026-11-30：好莱坞开场部队回收厂动画与实景演示修复

## 问题定位与零售依据

盟军 02 `yr_hollywood` / `ALL02UMD`（v0.35），对照 Steam `mapsmd03.mix` 中 `ALL02UMD.MAP`（SHA-256 `168ed42024991b6c2af4de0e5a667e9c2bf15767741efe99dac975721460b303`）与 `artmd.ini` 的 `[YAGRND]` / `[YAGRND_A..DD]` 逐项核对，查实四处叠加导致的开场观感异常：

1. **部队回收厂 `YAGRND` 待机抽搐、中心核心被遮挡与三层重叠阴影**：
   - 零售 `artmd.ini` 中 `[YAGRND_D]`（`ActiveAnim`，`Image=YAGRND_B`）为 `Start=0, LoopStart=0, LoopEnd=1`，受损 `[YAGRND_DD]` 为 `Start=49, LoopStart=49, LoopEnd=50`（RA2 引擎中 `LoopEnd` 为开区间，仅显示静止单帧）。先前导出把 `activeanim` 写成闭区间 `0..1`（受损 `49..50`），像素比对确认 `YAGRND_B` 帧 0 与 `YAGRND_C` 帧 0 完全一致（0 像素差），但帧 1 相对帧 0 有 4,434 像素变化（4 个机械臂已开始伸出），导致回收厂在 `rate=400`（6.67 FPS）下持续鬼畜抖动。
   - 零售 `IdleAnim=YAGRND_A` 具有 `IdleAnimZAdjust=-50`（高于 `ActiveAnim`/`IdleAnimTwo`/`SpecialAnim` 的 `-30`）且无 `Shadow=yes`；先前 `idleanim` 排在图层首位且 `shadow: true`，其 275 个可见像素被后续的 `YAGRND_C` 和 `YAGRND_B` 100% 遮挡。
   - `YAGRND_C`（`idleanimtwo`）与 `YAGRND_B`（`specialanim`）本身已含完整建筑主体与 1,157 像素完整黑影；先前待机同时绘制 `YAGRND` 本体 + `YAGRND_C` + `YAGRND_B` 叠出三层半透明黑影。
2. **开场 `A02_P02E` 回收厂演示期间居民原地罚站且多刷发呆单位**：
   - `hollywood_mission.gd::tick` 在 `s.briefing` 为真时直接 `return`，导致 `A02_P02E` 播放约 17 秒期间 `ResidentQueue` 从未推进，1 号回收厂前 4 名居民走一步后全程站桩不动、无一人进厂、回收厂粉碎动画一次也不播。
   - 零售触发器 `0462733C`（`Civ_ThinMale1`，延迟 2 秒创建 `0BA8A27C` 在 `IA [109, 124]` 执行脚本 `0CF2EA1C` `60,0` 进入回收厂）先前仅生成一名无指令的 `CIV2` 杵在路边。
3. **居民进厂原地隔空蒸发**：
   - `hollywood_queue.gd` 原先让队首在厂外 +30 像素的 `points[0]` 到点后直接 `AlliedAbilities.consume(u)` 原地消失，既没走入回收厂内部，也没有触发回收厂火花/闪光/`+$100`/音效。
4. **`A02_P02E` 续音 `cevau54` 讲尤里复制人时镜头未切换**：
   - 零售 `091B6F3C`（`Briefing_Yuri`）在讲解尤里复制人前把镜头切到 `GV [133, 79]`（旁侧 `[133, 78]` 预置有尤里复制人）；先前 `cevau54` 期间镜头一直停在 1 号回收厂 `CO [105, 128]`。

## 实际修改入口

- `tools/hollywood_animation.mjs`、`assets/ra2/bldanim/YAGRND.json`、`assets/ra2/shp/theaters/index.json`（全部 6 个剧场）：`YAGRND` 的 `activeanim` 修正为单帧 `0..0`（受损 `48..48`，与 `YAGRND_C` 帧 1 像素 0 差异）；`idleanim`（`YAGRND_A`）设为 `shadow: false` 并移至图层数组末尾（顶层绘制）。
- `scripts/buildings/building.gd`：
  - `_layer_visible` 为 `YAGRND` 单独分层：`"special"` 态仅显示 `specialanim`（完整 48 帧粉碎动画与动态阴影），待机态显示 `idleanimtwo`（静态完整建筑 + 单层阴影）与顶层 `idleanim`（中央旋转核心），隐藏冗余 `activeanim`。
  - `_draw_ra2_sprite` 在 `YAGRND` 具备 `_ra2_anim` 时跳过冗余底图及底图阴影，消除多层黑影叠加。
  - `_set_anim_state` 允许 `YAGRND` 在已处 `"special"` 态再次触发 `play_special()` 时重置 `_anim_group_t = 0.0`。
- `scripts/world/hollywood_queue.gd`：
  - `advance()` 在队首满足进厂条件时不再原地消费，而是置 `hollywood_entering_plant` / `hollywood_enter_elapsed` 标记并让后排居民同步前移补位。
  - 新增 `tick_entries(world, dt)` 每帧沿厂门平滑步入 `plant.position`（临时忽略该厂碰撞，保持朝向与行走动画，3 秒防卡死兜底），到达内部后触发 `plant.play_special()`、`YuriSupport.play_building_fx(..., "grinder", ..., 100.0)`、入账敌方 100 并消费该居民。
- `scripts/ui/hollywood_film.gd`：`show_clip` / `_open` 增加可选 `on_followup` 回调，在 `_video_finished` 转入续音时触发。
- `scripts/world/hollywood_mission.gd`：
  - `0462733C` 生成的 `CIV2` 直接作为 1 号回收厂排队首人（初始 `civilian_queue_wait` 取原图 `0462733C.delay = 2.0` 秒），不再多刷站桩居民；`A02_P02E` 播放期间通过 `_tick_briefing_grinder_demo` 推进 1 号回收厂排队、平滑进厂粉碎与队尾补人。
  - `grinder_film()` 与冷读档恢复共用回调：在 `A02_P02E` 播完切入 `cevau54` 时设置 `s.briefing_yuri = true` 并调用 `center_briefing`，按 `091B6F3C` 将镜头与简报视野切至 `GV [133, 79]`（交控或跳过时清理）。
  - 正常战局 `tick()` 每帧推进 `ResidentQueue.tick_entries`，拆厂解救时同步清理 `hollywood_entering_plant` / `hollywood_enter_elapsed`。
- `tests/yr_opening_live.gd`：在 `--verify-hollywood-opening` 自然播放分支补充 `grinder_demo`（`A02_P02E` 期间 1 号回收厂实际进人并进入 `special` 动画）与 `yuri_cam`（`cevau54` 时切至 `[133, 79]`）断言。

## 验证方法与范围

均使用 Godot 4.7.2 无头模式与隔离 `APPDATA`（未改玩家存档，未开有头窗口）：

- `tests/hollywood_campaign.tscn -- --building-animation-audit`：实测 `SITE_ANIM YAGRND` 健康 `idleanimtwo=YAGRND_C[0..0]/2 visible=true, activeanim=YAGRND_B[0..0]/96 visible=false, specialanim=YAGRND_B[0..47]/96 visible=false, idleanim=YAGRND_A[0..10]/11 visible=true`，受损 `YAGRND_C[1..1]`、`YAGRND_B[48..48]`、`YAGRND_B[48..95]`，回收厂播放 `special` 与恢复待机断言通过（注：该模式末尾 2 项既有 `NATBNK` 驻车断言因开场延迟进堡为既有限制，非本轮引入）。
- `tests/hollywood_campaign.tscn -- --walk --skip-report`：32/32 全部通过，退出码 0（四名居民排队、队首平滑进厂、第二人补位进厂、第三人留队，含快照校验）。
- `tests/yr_opening_live.tscn -- yr_hollywood --track-radio --verify-hollywood-opening`：自然播放两段通讯与续音，退出码 0，`convoy=1 followups=true audio=true guards=true grinder_demo=true yuri_cam=true`，交控后首条移动指令接受。
- `tests/yr_opening_live.tscn -- yr_hollywood --skip --verify-hollywood-opening`：跳过流程退出码 0。
- `tests/hollywood_campaign.tscn -- --opening-only --write-briefing --skip-report`（28/28，退出码 0）及同隔离目录三个冷读档 `--cold-briefing 1/2/3`（4/4、4/4、5/5，均退出码 0）。
- `tests/yuri_buildings_and_contacts_regression.tscn`：211/211 通过，退出码 0（验证通用 `YAGRND` 2× 细节页、回收返款与任务 NPC 拦截）。

## 近似与未验证范围

- 1 号回收厂演示期使用 4 人循环排队（首人按 `0462733C` 2 秒后进厂、后续按 5 秒间隔与 `crowd()` 补位），未把原图 7 名预置睡眠平民直接征募替换，避免改动既有预置平民测试假设。
- 仅在无头与离线图集像素合成图核验了 `YAGRND` 叠加与实景演示状态机，未开有头窗口实机目测观感与实听声画混音。
