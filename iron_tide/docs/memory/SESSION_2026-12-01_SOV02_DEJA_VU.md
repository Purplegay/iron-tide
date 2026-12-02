# 苏军 02《似曾相识》（SOV02SMD）整关移植交接

## 1. 原图依据与提取入口

- **零售来源**：本机 Steam 零售目录 `mapsmd03.mix`（SHA-256 `6c36a0af05e2e9f86967308c77cf90fae9976d920e320aad8b9e4aa2e99e86a3`）成员 `sov02smd.map`（hash `0x9e7d3c58`，SHA-256 `139a7f17a17cefc20d12c21e9221d94ff6e1e8894ac09ab716fc9f6975d5a665`）。
- **剧场与地形**：`SNOW` 雪地剧场，全图 `105×105`，可玩区 `LocalSize = 5,5,95,94`，裁剪后 `189×189` 逻辑格（17,860 格、3,811 坡格、1,105 矿格、0 桥梁、0 Smudge、`HomeCell = 98`、`FreeRadar = yes`、`IgnoreGlobalAITriggers = yes`）。
- **可复跑提取入口**：
  - 地形/矿区/斜坡：`node ../ra2pipe/native_map_source.mjs "<Steam目录>" ".validation/sov02-20261201/source" --sov02` → `python ../ra2pipe/native_maps.py` → `python tools/bake_native_slopes.py` → `python tools/check_native_terrain.py`
  - 场景/覆层/2× 雪地建筑图集/86 触发器/81 AI：`node tools/export_sov02_retail.mjs "<Steam目录>"`
  - 分房金库与 `BaseNodes`：`node tools/export_campaign_base_nodes.mjs "<Steam目录>"`
  - 语音与片头 CG：`node tools/sov02_media.mjs "<Steam目录>" "<ffmpeg.exe>"`（使用 `imageio-ffmpeg` FFmpeg 9.0.2 已实转 `S02_F00E.bik`（SHA-256 `99aa2971ec57544bb478ae274f458ad874ad7639bee3826dd15fdf6a11ae33bf`）→ `assets/ra2/sov02/S02_F00E.ogv` 55.21s 800×600 Theora + 44.1kHz Vorbis、`assets/ui/cg_gallery/S02_F00E.webp` 收藏封面，以及 10 条解码 PCM16 WAV 至 `assets/ra2/sfx/sov02/*.wav`）。

## 2. 双表覆盖汇总（任务触发器 & 地图 AI）

- **任务触发器（`data/ra2/sov02_script.json` + `scripts/world/deja_vu.gd`）**：
  - 原图总数：**86** ｜ 本轮新增：**86** ｜ 累计正式接入：**86/86** ｜ 关键链无头实测覆盖（片头 CG `S02_F00E` 播跳与自然结束、开场导览与 4 段索菲亚简报、三路装甲+步兵先遣入场、德军三前哨与坦克杀手/售楼链、战斗要塞与幻影警报、三难度基地车增援与资金箱 5/3/1 拾取、困难专属 `0437980c`、中立矿厂三方争夺与 `Kill_Me` 摧毁 `BadGuy3` 建造场、`BadGuy2` `AMCV` 展开与生产启停、超时空传送仪转交 `BadGuy2`、双目标胜利链与全灭失败 `_Lose`）｜ 未接/不适用：**0**。
  - 全部 17 类原图 Event 码（`1, 4, 6, 8, 10, 11, 13, 17, 19, 30, 32, 36, 37, 47, 48, 57, 58`）与 31 类 Action 码均在 `allied_retail_script.gd` + `deja_vu.gd` 正式适配。
- **地图 AI（`data/ra2/sov02_ai.json` + `scripts/world/deja_vu_ai.gd`）**：
  - 原图总数：**81**（全部 `AITriggerTypesEnable=yes`：`BadGuy1` 23 + `<all>` 归属 `BadGuy1` 36 = 59、`BadGuy2` 16、`Germany1` 2、`Germany2` 2、`Germany3` 2；`IgnoreGlobalAITriggers=yes` 不继承全局遭遇战 AI）｜ 本轮新增：**81** ｜ 累计正式接入：**81/81** ｜ 本轮逐 ID 实测：**81/81**（均通过分房下单排队与脚本挂载验收；含困难难度 `BadGuy1/2` 超时空伊文 `CIVAN` 与德军坦克杀手 `TNKD`）｜ 未接/不适用：**0**。
  - 脚本增援/在场编队（36 支 `TeamTypes` 独立于本图 AI 条件表）由 `deja_vu_ai.gd` `spawn_team`/`create_team` 单独调度；7 个敌房独立金库与 4 房 95 个 `BaseNodes` 纳入 `campaign_house_economy.gd`。

## 3. 玩家可见行为、实机修复与修改入口

- **菜单与 CG 收藏入口**：
  - 战役指挥室 → 苏军战役 → **第 02 关《似曾相识》（德国 · 黑森林）**（`data/waves.json` `yr_deja_vu`，位列苏军 01《时空转移》与苏军 07《首脑游戏》之间）。
  - CG 收藏（`scripts/ui/campaign_cg_catalog.gd`）自动按关卡号升序登记 `01 → 02 → 07`，进入关卡即解锁 `S02_F00E` 并支持 55.2s 进度条回看与 11 句精准时间轴中文字幕（`scripts/ui/hollywood_subtitles.gd`）。
- **用户真机试玩反馈根治记录**：
  1. **卡在开头死锁**：根因是 `DejaVuMediaDone.new(world)` 临时 `RefCounted` 被 GC 回收导致片头回调丢失，叠加原图 `Event 47` 10s/50s/65s 干等；已改用强持有闭包并压缩开场导览为 21.5s 无空窗节奏，左下醒目红金「跳过开场简报 (Space / Esc)」支持键鼠随时交控且避开「收起单位菜单」按钮。
  2. **片头无翻译字幕**：原声听写并经 FFmpeg `silencedetect` 校准罗曼诺夫 55.21s 全部 11 句中文台词写入 `scripts/ui/hollywood_subtitles.gd` `"S02_F00E"`。
  3. **不能攻击建筑 / 碉堡和兵营看起来像贴图**：查实三重叠加根因并全部根治：
     - 开场 `Action 17` 10 秒临时揭示到期后，三座德军前哨（3×`GAPILE` + 6×`GAPILL`）与核心目标（`CALAB`/`GACSPH`）退化成不可点选的战争迷雾残影（`fog.building_memory.Silhouette`）；改为通过引擎原生 `b.special.reed_watch = true` 保持被简报揭示的前哨与主目标实时可见、可悬停红准星并右键集火。
     - 玩家先遣部队（54 单位）在简报结束后仍残留 `deja_vu_team` 脚本抢控与 `op 11,5` 固守 `hold_position = true`；已在 `deja_vu_ai.gd` 新增 `release_player_teams()`（释放前补刷未执行的 `op 39` Local 变量），并禁止对玩家单位置 `hold_position = true`。
     - 242 格 `GAWALL`/`GASAND` 覆层漏设 `allied_first_overlay = true` 与 `native_wall_pitch = Places.CELL`，导致沙袋挡住动员兵射界却无法右键拆墙、画面断裂成孤立柱子；已补齐两项属性并刷新寻路，沙袋与围墙全部完整衔接且可右键拆除。
  4. **苏军侧栏与超时空仪静默**：在 `battle.gd` `roster_faction()` 补加 `DejaVu.ID` 恢复红色苏军 HUD、苏军建造列表、苏军原版 BGM 与索菲亚 EVA 语音（展开 `NACNST` 后建筑/防御侧栏 0 盟军/尤里项）；在 `building.gd` + `deja_vu.gd` 对未移交前的 `Einstein House` `GACSPH` 置 `deja_vu_chrono_dormant`，待触发器 `07B46E6C` 转交 `BadGuy2` 后再激活倒计时广播；在 `deja_vu_ai.gd` `create_team()` 补齐亡国房守卫，防止困难模式已全灭德军房凭空刷兵卡基地车。
  5. **全仓引擎钩子与零售原图覆写二次审计补齐（7 项）**：
     - `battle.gd` `_check_end()` 增加 `DejaVu.ID` 早退双保险，防止无建造厂时误判失败。
     - `building.gd` 补齐 `yr_deja_vu` 敌方分房工厂前置校验（只检查本房 `AI.room_ids()`，放行德军 `TNKD`，防止各敌房串科技）与 `[ChronoSphereSpecial] RechargeTime=10`（600s 充能）。
     - `fog_building_memory.gd:70` 补 `HouseColor.deja_vu()` 修复迷雾残影雷达房色；`yuri_support.gd:175` 补 `yr_deja_vu` 分房映射。
     - `battle_snapshot.gd:320` + `battle_screen.gd:49` 补齐冷读恢复中立矿厂 `GAREFN` / `CAOUTP` `capturable=true`、各房房色刷新与播片恢复钩子，同时将 `deja_vu.gd` `Action 17` 临时揭示时长收紧为安全 `5.0s` 避免简报期存档触顶 `MAX_HELD_SIGHT_SECONDS`。
     - `allied_abilities.gd` 补齐零售 `[General] SpyMoneyStealPercent=.05`（5% 间谍窃款）、敌方工程师占领矿厂归属同步、以及 `[General] DefaultMirageDisguises=TREE26,TREE27,TREE28,TREE25` 幻影坦克黑森林雪地松树伪装。
  6. **深水区三轮复查修复（4 项）**：
     - **农舍驻军崩溃与目标错位修复**：`deja_vu_ai.gd` 原调用不存在的 `barn.garrison_slots`/`garrison`/`enter_garrison()` 且硬编码 `"CAFRMB"`（实际航点 79 处是 6 槽谷仓 `CAFARM01`）；已改为按 `CivilianOrders.can_enter()` 查找航点附近任意可驻军建筑并调用 `CivilianOrders.enter()`，并在 `civilian_orders.gd:80,92` 补齐 `"deja_vu_room"` 驻军房名同步与撤离还原，在 `deja_vu.gd` 为 `CAFRMB`/`CAFARM01` 初始化 `occupants` 与 `fire_ports`、显式排除 `CALAB` 不可驻军。
     - **80+ 座 `site_types` 建筑深度与归属补齐**：`deja_vu.gd` 放置 `CALAB`/`CAFARM01`/`CAMISC01/02`/`CAGEFGL`/`CAEUR*` 等建筑时补设 `enemy_root` 父节点、`DepthLayers.entity_z(...)` 深度排序及 `invalidate_building_membership()`。
     - **8 类零售 AI 脚本 opcode 补齐**：`deja_vu_ai.gd` 实装 `op 8`（载具卸兵）、`op 14/34`（扩展 `ENGINEER/GGI/GHOST → FV/BFRT` 载员）、`op 21`（区域警戒）、`op 46/47`（定向突袭/移往玩家建筑）、`op 53/54`（集结）、`op 56/58`（回防己方关键建筑），覆盖 41 条 AI 规则与零售脚本小队。
     - **旧存档自动幂等迁移**：`battle_snapshot.gd` + `deja_vu.gd:_recover_after_load()` 读档自动补齐老存档中围墙/沙袋闭合与可拆标记、德军前哨与主目标 `reed_watch`、移交前超时空仪静默及释放残留玩家单位脚本抢控/固守。
  7. **语音堆在一起根治（2026-12-02 真机反馈）**：
     - **查实三重叠加根因**：
       1. `BattleClock.NORMAL_SCALE = 2.0`（1× 默认速度下 `Engine.time_scale = 2.0`，1.5× 下为 `3.0`），而 `deja_vu.gd` 简报 `overrides` 按 21.5 规则秒硬压（1× 真实墙钟仅 **10.75 秒**），把总长 **30.76 秒** 的 5 条索菲亚/联机语音全部提前撞车触发（且 `xs2so03` 长 10.61s 在原 `7.5→14.0` 仅留 6.5 规则秒）。
       2. `_play_voice` 使用 `prev.queue_free()` 后立即 `p.name = "DejaVuVoice"; world.add_child(p)`，旧节点当帧尚未移除导致 Godot 将新播放器自动改名为 `@AudioStreamPlayer@*`，下一条语音到来时 `get_node_or_null("DejaVuVoice")` 返回 `null`，旧播放器不被停止从而多条索菲亚语音同时叠加发声。
       3. `deja_vu` 语音未接入 `Ra2Sfx.CAMPAIGN_VOICE_GROUPS` 互斥，播放任务语音时未暂停普通 EVA 与 CG 音频通道；同时简报 `op 11` 目标文案塞入 `FieldRadio` 8 秒字幕队列，与语音台词相互积压错拍。
     - **实际修改入口**：
       - `scripts/core/ra2_sfx.gd`：将 `&"deja_vu_voice"` 加入 `CAMPAIGN_VOICE_GROUPS`，使索菲亚任务语音与全局 EVA 自动互斥排队并受片头 CG 音频暂停保护。
       - `scripts/world/deja_vu.gd`：新增唯一单通道 FIFO 队列节点 `DejaVuVoiceController`（固定复用唯一 `AudioStreamPlayer`，物理上绝不产生第二个叠音节点；同键防重、播完顺延、在开口瞬间同步刷新电台字幕；`skip_briefing` 立即 `clear_all()` 停音清队并清理简报电台残留）；简报阶段 `Driver` 改按 `BattleClock.control_delta(delta)` 真实墙钟推进，`overrides` 校准为 `0.4 / 2.6 / 4.8 / 7.0 / 18.1 / 25.3 / +6.0`（共 **31.3 墙钟秒**，每句之间自然停顿约 `0.47s–0.51s`，1× / 1.5× / 2× 倍速均不抢跑）；`op 11` 目标提示改走 `Events.emit_message` 不抢占电台字幕队列。
       - `tests/deja_vu.gd`：`--natural-opening` 扩充至 **29/29**（实测 1× 墙钟间隔 `01→03: 6.5s/6.13s`、`03→04: 11.0s/10.61s`、`04→02: 7.5s/6.69s`、`02→csof120: 6.0s/5.53s`，同帧并发 3 条战斗语音仅 1 个播放器且严格 FIFO 排队与 `Ra2Sfx.campaign_voice_active()` 互斥，1.5× 倍速仍稳定 31.5s 墙钟不抢跑，以及 `skip_briefing` 立即停音清队）；同步复跑 `--cg-replay` **15/15**、`--cold-gap` **5/5**、`--seed-save` **35/35**、`--cold-save` **7/7** 共 **91/91 全通，0 失败**（真实声卡外放实听待确认）。
  8. **右上角及三座德军前哨碉堡/兵营异常根治（2026-12-02 真机反馈）**：
     - **查实根因**：
       1. `deja_vu.gd` 将原版 `Event 17`（`TriggerEvent::NoFactoriesLeft = 0x11`，无剩余工厂）误实现为 `_house_low_power(world, room)`（原版 `LowPower` 为 `Event 30`）。由于 `German1`/`German2`/`German3` 三座前哨均只有 1 座 `GAPILE`（耗电 `-10`）+ 2 座 `GAPILL`、无发电厂，开局 `t = 0.0` 即判定“低电”，瞬间误触发 `043b06cc`/`0950d82c`/`09517c1c`（`Germany1/2/3 Sell KIA_01`），激活 45 模拟秒倒计时 `043a9bbc`/`043a98ac`/`0951711c`（`Sell KIA_02`）——自然看完 31.3s 简报后仅 **6.85 墙钟秒**（或跳过简报后 22.5s），三座前哨全部自动触发 `Action 9` 毁灭并在未实时刷新视野或旧档场景下留下不可攻击残影。
       2. `Action 9`（`FireSale`）原用 `b.hp = 0.0; b.receive_hit(9999)` 强炸且未主动清理 `fog.building_memory`；`CALAB`（爱因斯坦实验室）走 `_place_building` 分支时未覆写 `capturable = false`，导致混编开局苏军工程师（`SENGINEER`）选中时右键显示占领而非攻击。
       3. 另注：开局三路先遣队按原图每路含 `2× SENGINEER`，若框选时混入工程师并右键可占领的敌方兵营 `GAPILE`，引擎按红警 2 规范优先派工程师占领（`enter` 光标，防止坦克误炸欲占领建筑）；仅选战斗单位（`HTNK`/`V3`/`E2`/`HTK`）或按 `A`/`Ctrl` 强攻即可直接集火兵营，机枪碉堡 `GAPILL` 任何组合均可直接右键攻击。
     - **实际修改入口**：
       - `scripts/world/deja_vu.gd`：新增 `_house_no_factories(world, room)` 并将 `Event 17` 修正为无工厂判定；`Action 9` 改用标准 `b.retire_sold()` 并同步 `world.fog.building_memory.forget(b.global_position)` 与路径/迷雾刷新；`Action 17` 揭示时即时刷新迷雾；`CALAB` 显式置 `capturable = false`；`_recover_after_load()` 新增 `_sanitize_loaded_german_sell_triggers()` 与 `_forget_dead_outpost_silhouettes()`，对已误触发倒计时但兵营尚存的旧存档自动复位并清理遗留死前哨残影。
       - `scripts/save/battle_snapshot.gd`：读档同步为 `yr_deja_vu` 的 `CALAB` 强制补设 `capturable = false`。
       - `tests/deja_vu.gd`：`--attack-buildings` 扩充至 **23/23**，覆盖推进 60s（超过原 45s 雷区）后 3 德军前哨 9/9 存活且 `Sell KIA_01/02` 零误触、全部 9 栋兵营/碉堡真实贴图帧拾取与红色攻击准星、`CALAB` 混编工程师禁占仍显攻击准星、右上角 `German1` 全部 3 栋（2 座 `GAPILL` + 1 座 `GAPILE`）实车集火摧毁、摧毁 `German2` 兵营后 Event 17 正例触发 45s 干净出售且零迷雾残影（`German3` 不受影响），以及旧存档误触倒计时读档自动修复；全套 10 组无头 **190/190 全通**、`tests/yr_campaigns_house_colors.tscn` 与 Godot `--import` 均 0 报错（有头实机手操全关待确认）。
- **核心改动文件**：
  - 地图与媒体：`data/maps/yr_sov02smd.json`、`data/maps/ore/yr_sov02smd.json`、`assets/maps/yr/yr_sov02smd_{terrain,preview}.png`、`assets/maps/yr/sov02/*`（16 类雪地树 + 19 种含 2× 细节页雪地建筑/旗帜图集）、`assets/ra2/sov02/S02_F00E.ogv`、`assets/ui/cg_gallery/S02_F00E.webp`、`assets/ra2/sfx/sov02/*.wav`（10 条 PCM16 WAV）、`data/ra2/sov02_{field,scenery,script,ai,media}.json`、`data/maps/campaign_base_nodes.json`。
  - 运行时：`scripts/world/deja_vu.gd`、`scripts/world/deja_vu_ai.gd`、`scripts/world/allied_retail_script.gd`、`scripts/world/battle.gd`、`scripts/buildings/building.gd`、`scripts/world/native_maps.gd`、`scripts/world/campaign_house_economy.gd`、`scripts/world/american_paradrop.gd`、`scripts/core/ra2_art.gd`、`scripts/core/house_color.gd`、`scripts/autoload/game_data.gd`、`scripts/save/battle_saves.gd`、`scripts/ui/{hud,minimap,campaign_objective_marks,campaign_cg_catalog,hollywood_film,hollywood_subtitles}.gd`、`scripts/units/{unit_logistics,soviet_advanced}.gd`。

## 4. 验证方法与证据（Godot 4.7.2 隔离 `APPDATA` + `--campaign-test-no-autosave`）

- 静态地形检查：`check_native_terrain.py` 扫描 `yr_sov02smd` 1,326 格（400 采样点/格）→ `review []`、`regression []`。
- 全仓斜坡审计：`tests/all_map_slope_audit.tscn` → `maps=51 native=40 failures=0`（`yr_sov02smd slopes=3811 ok=true`）。
- 苏军 02 专项无头回归 `tests/deja_vu.tscn` 全套 10 组全部 0 失败、exit 0：
  - `--base-audit`（`_check_end` 防误判、`roster_faction == "soviet"`、`Russians` 国家锁定、展开 `NACNST` 并补齐 `NAHAND`/`NAREFN`/`NAWEAP`/`NARADR`/`NADEPT`/`NATECH`/`NAINDP` 全套科技树后建筑/防御/步兵/载具/空军/海军全 6 页签 0 盟军/0 尤里项且完整包含苏俄全线单位含 `SOV_DOG`/`TTNK`/`APOC`/`SMCV`/`ZEP` 与 8 项建筑+7 项单位禁建/禁训屏蔽、超时空仪 600s 10 分钟充能、幻影雪地松树 `TREE25..28` 伪装、31 类引用单位完整注册、全部建筑非零 `z_index`、`op 1,79` 敌军大兵真实入驻爱因斯坦谷仓 `CAFARM01` 并同步 `BadGuy2` 房名、工业工厂 `NAINDP` 犀牛坦克 `900→675` 75 折、46 油桶拾取并打爆实测 AoE 炸死邻近敌军、新增 8 类脚本 opcode 零报错执行、写档 `slot3` 冷读后仍零盟军项且中立矿厂保留 `capturable=true`）：**46/46 通过，exit 0**。
  - `--attack-buildings`（`S02_F00E` 11 处时间轴字幕、苏军侧栏、0 脚本抢控/0 固守、超时空仪未移交静默、超过 10 秒迷雾刷新后 3 座德军前哨全部 9 座建筑仍实时可见、渲染帧下 `GAPILE`/`GAPILL`/`GASAND`/`GAWALL` 拾取命中、4 辆犀牛坦克真实右键集火摧毁德军机枪碉堡 `hp=0/400` 与兵营 `hp=0/500`）：**17/17 通过，exit 0**。
  - `--cg-replay`（片头播跳、自然结束无死锁、中文字幕、解锁与 `01→02→07` 排序、封面 WebP、55.2s 回看与间隙写档 `slot2`）：**15/15 通过，exit 0**。
  - `--cold-gap`（独立进程冷读片头→导览间隙 `slot2` 不重播片头并恢复跳过按钮与 54 先遣单位）：**5/5 通过，exit 0**。
  - `--natural-opening`（紧凑 21.5s 导览自然交控 + 索菲亚语音队列 + 首条移动命令）：**10/10 通过，exit 0**。
  - `--seed-save`（完整主线 + 10 房房色 + 242 格围墙/沙袋 + 禁训/科技 + 基地车/资金箱 + 矿厂与 `BadGuy3` 建造场 + `BadGuy2` 展开 + 超时空转交变色 + 写档 + 双目标正反例胜利）：**35/35 通过，exit 0**。
  - `--cold-save`（独立进程冷读中段存档 `slot1` 重建景物、保留状态并推进胜利）：**7/7 通过，exit 0**。
  - `--defeat`（全灭触发 `_Lose` `07d4d4ac` 正式失败结算）：**5/5 通过，exit 0**。
  - `--ai-matrix`（困难难度 81/81 本图 AI 规则逐 ID 下单排队 + 德军车厂实产 `TNKD` 继承房色与脚本）：**7/7 通过（81/81 规则 0 失败），exit 0**。
  - `--difficulties`（简单/普通/困难三难度资金箱 5/3/1、困难专属 `0437980c` 与亡国房不刷兵）：**18/18 通过，exit 0**。
- 跨战役防回归：`tests/yr_campaigns_house_colors.tscn` → **29/29 通过，exit 0**。
- 有头 1280×720 实机窗口截屏与逐张目视验收（`--visual-capture`，**15/15 通过，exit 0**，样本位于 `.validation/sov02-20261201/shots/`）：
  - `01_campaign_command.png`（战役指挥室苏军 02 选中与黑森林地图预览）、`02_intro_cg.png`（全屏罗曼诺夫片头 + 底部白色中文字幕「罗曼诺夫：那么，同志。」+ 右下跳过按钮）、`03_briefing_tour.png`（左下跳过开场简报按钮无重叠 + 红色苏军侧栏 + 无提前超武倒计时）、`04_opening_handoff.png`（54 先遣队交控零红边）、`05_german_outpost.png`（242 格雪地沙袋完整闭合连接 + 德军浅蓝前哨 + 德国国旗）、`08_attack_outpost.png`（真实渲染帧下鼠标命中德军兵营 `GAPILE`，4 辆犀牛坦克集火打掉血量并显示红描边/残血条/黑烟）、`06_einstein_base.png`（爱因斯坦基地 100 格盟军围墙完整闭合 + 原版绿色 `CALAB`/`GACSPH`/`GAPOWR`/`GAPILL`）、`07_neutral_refinery.png`（东部残血冒火中立矿厂）、`09_soviet_base_deployed.png`（展开苏联建造厂 `NACNST` 后右侧纯苏军红金建造栏，零盟军建筑）。

## 5. 近似与未验证范围

- **开场节奏压缩**：自然开场对零售 `_Briefing` 等待定时器做了紧凑覆盖（21.5s 覆盖全部 6 镜、4 段真实索菲亚语音与跳过按钮），避免在无旁白期间干等 67 秒。
- **待验范围**：真实声卡外放语音/CG 音量平衡、玩家全程手动三难度自然通关节奏、以及打包发行构建尚未执行。

## 6. 复盘沉淀进入 `yr-campaign-porting` 技能

本次苏军 02 关移植暴露并根治的 10 类典型缺失已全部沉淀写入项目技能文档（`docs/skills/yr-campaign-porting/SKILL.md` 及 `references/full-checklist.md`、`references/headless-evidence.md`、`references/workflow.md`）：全仓 7 类共享战役引擎钩子对照表（含 `roster_faction`/`_check_end`/分房工厂前置/`fog_building_memory`/`civilian_orders`/`yuri_support`/`battle_snapshot`/`allied_abilities`）、零售 `.map` 非几何覆写段开工必导、简报揭示建筑防迷雾残影 `reed_watch` 与 `fog._reveal <= 5s` 上限、玩家先遣释控与禁设 `hold_position`、覆层围墙双属性、自定义 `site_types` 建筑深度与禁驻军、全图脚本 opcode 与航点真实对象实测、片头 CG 防 GC 回调死锁与 `silencedetect` 字幕同批交付、以及真实鼠标拾取实打摧毁 + 展开基地全 6 页签零异族无头审计范式。

---

## 2026-12-02 续修：CG 收藏界面 `S02_F00E` 封面截图帧漏登记

- **问题根因**：`assets/ui/cg_gallery/S02_F00E.webp` 已由 `tools/sov02_media.mjs` 提取并完成 Godot 导入，但 `scripts/screens/cg_collection.gd` 的 `POSTERS` 常量表漏加了 `"S02_F00E"`；`_card()` 在 `POSTERS.get(id)` 为空时会回退渲染 `SNOW`（`screen_type = 0`），导致已收藏卡片仍显示雪花屏。
- **实际改动**：
  - `scripts/screens/cg_collection.gd`：在 `POSTERS` 中补齐 `"S02_F00E": preload("res://assets/ui/cg_gallery/S02_F00E.webp")`，并核对 `campaign_cg_catalog.gd` 全部 20 段战役影片与 `POSTERS` 一一对应。
  - `tests/deja_vu.gd`：在 `run_cg_replay()` 中补充 `Gallery.POSTERS.get("S02_F00E")` 登记校验及 `res://scenes/cg_collection.tscn` 实例化卡片 `FilmPreview` 贴图与 `screen_type == 1` 断言。
- **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `tests/deja_vu.tscn -- --cg-replay` **17 / 17（0 失败）**、`tests/cg_collection.tscn` seed **27 / 27** 与 `--chapter-order` **46 / 46**，`--cold` 中全部 20 段影片独立缩略图断言均通过（`--cold` 另存在 1 项与本次无关的 `S01_F00E` 播放结束返回收藏既有失败）；有头实机观感待打开 CG 收藏界面目检确认。
