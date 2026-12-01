# Iron Tide / Godot 开发工程

**当前版本 v0.36**：修复 **SLG 战区热驻留来回放大掉半速与物理帧率串台、非 YR 老扩展单位 2× 超速与读档未保留倍速，并优化步兵步行动画步频（保留原版步兵移速不变）**（`battle_frame_pacing.gd` 改用跨实例活跃引用与 `suspend()`/`resume()` 安全收放 15 Hz / 1 步物理节奏；`grand_sector_runtime.gd`/`grand_world_host.gd`/`battle_screen.gd` 在热恢复时恢复 `BattleClock.set_speed()`、HUD 倍速显示、战斗音乐与默认 `1.0` 视距，且淘汰后台热战区不再干扰前台时钟与音画；`unit.gd` 调整 `WALK_STRIDE 60 → 34` 改善步兵慢放步频而保留 `yr_movement.gd` 原版移速公式；`battle_clock.gd` 归一全部 14 个非 `ra2` 老扩展单位消除 2× 超速；存读档增量保存并恢复 `battle_speed` 兼容旧档；Godot 4.7.2 无头隔离存档实测通过专项 **75/75**、`yr_movement_regression` **288/288**、`battle_clock_regression` **622/622**、`battle_speed_settings` **22/22** 与 `warzone_grand_world_regression` **55/55** 共 **1,062/1,062** 全绿 0 失败，有头实机观感待确认）。全面排查并修复 **全部 6 关尤复战役（盟军 01/02/07、苏军 01/02/07）的语音叠播、字幕错位与引导播片衔接问题**（苏军 02 `deja_vu.gd` 重构为单通道 FIFO 队列 `DejaVuVoiceController` 并按 `BattleClock.control_delta` 真实墙钟校准 31.3s 简报时间轴、纳入 `Ra2Sfx.CAMPAIGN_VOICE_GROUPS`；盟军 01 `allied_first.gd` 改为复用唯一 `AlliedFirstVoice` 播放器并补齐 `sync_eva_hold()` 消除同帧改名叠音；`hollywood_film.gd` 在 `finish()` 立即让出 `"HollywoodFilm"` 节点名防连续播片改名，并扩展 `_has_radio_audio()` 覆盖苏军 01 `S01_P01E` 等独立音轨防截断；`ra2_sfx.gd` 防止普通警报误清高优先级剧情语音、触发“战场控制已上线”自动清掉过时“正在建立”防倒序，并为盟军 02/07、苏军 01/07 全部接入开口同步字幕回调 `on_start`；Godot 4.7.2 无头隔离存档实测通过新增跨战役专项 `campaign_voice_and_guidance_regression` **15/15**、`deja_vu` 5 组 **91/91**、`allied_first_playable` **30/30 + 30/30**、`allied_finale_playable` **105/105**、`head_games --media` 全通与全 6 关 `yr_opening_live` 开场验证均 0 报错，有头声卡实听待确认）。将单机 SLG《铁潮：战区指挥》升级为 **V9 · 108 战区斜视角全息科技沙盘 + 进入 SLG 专属加载界面（消除小地块二次加载）+ 回归方案 A 科技感多格走格子**（由 `6×4 = 24` 格扩容至 **`12×9 = 108` 块可走格子战区**，覆盖霜原/月面/绿野/重镇/荒漠五大剧场地带、108 个不重复中文地名、零冗余共用 33 套原版红警 1v1 与多人图含 46 块多人战区；新增进入 SLG 专属全息加载界面 `GrandLoadingOverlay` 一次性分帧预热 `battle.tscn`、33 套原版预览图、19 项共享特效、全量 `NativeMaps.data()` 与前线地形贴图，开局/读档直接静默预实例化首发「霜港总指挥部 (`s_0_4`)」与核心战区入热驻留池，同时将热驻留上限由 `3 → 12` 并新增空闲帧后台静默预热新探索区，彻底消除小地块二次加载；保留 2.5D 斜视角全息台底座与 360° 雷达背景 Shader，回归方案 A 科技经纬微网格、多步 BFS 可达格发光科技框与步数标牌、悬停/拖拽沿最短多格路径发光科技道床+流动能量光粒+跳点菱环、多格流光行军弧与四角光学取景角标，并在画布右上角新增 108 格全图战略雷达小地图一键跳镜（默认柔和半透融入、多层外扩渐隐光晕与 14 段垂直渐变底板、悬停丝滑渐显，右侧 4×3 小地图同步四边内羽化暗角），同时接入 `warzone_sector_transition.gdshader` 进出小地图双段全息径向光学渐变过渡彻底消除硬切唐突感，并一并修复派遣生效时机（派走/分流当场从本地快照与热驻留战场实时撤离绝不再留本地能动）、原子分流选目标再拆分与同区一键合编、来回放大缩小滚轮防穿透与 `view_zoom` 同步、多战区热驻留切换 `BattleRequest` 势力表防串台、HUD 暂停退出安全返回大世界、冷读重载漏刷待注入增援及战区沦陷/悬空选队重置；同步升级右侧 **2×2 战略超武矩阵**（新增 `2⚡` 跨全图 **超时空跃迁** 与 `3⚡` 阵营终极超武 **盟军闪电风暴 / 苏军战术核弹**——直削敌防至 35% 并粉碎下回合敌袭集结预警，配双旋涡量子雷弧、积雨云锯齿落雷、核弹俯冲蘑菇云 3 层冲击波电影演出）、大世界 **「⚔ 闪电突袭快攻」**（实时预演胜率与双方战力，8 发双向曳光炮弹+爆炸火球直出战果与解放脉冲波）及四邻已解放战区 **「🔗 补给链连携」**（每邻 +10% 最高 +40% 产矿加成）；Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression` **66/66**（首次进霜港直接命中热驻留仅 **`81.9 ms`**、二次重进 **`17.4 ms`**）、`warzone_v7_macro_regression` **34/34** 与 `main_menu_ui_regression` **70/70** 共 **170/170** 均 0 失败 0 报错，有头实机观感、超武电影特效与连续进出操作手感待试玩确认）。新增并全链路实装 **第六对盟苏双阵营新英雄——盟军坦克杀手「钨锋」（`TNKD`）与苏联防爆工兵「燃芯」（`TERROR`，绝不自杀）**（钨锋以 25,832/27,896 面 FutureTech 硬表面 PBR 烘焙 2×32 朝向 256×256 2× SSAA 图集，集成 AI 拉丝白钛面板三平面贴图/梯度法线凹凸、Clearcoat 陶瓷金属高光、Studio IBL 镜面反射、局部冰青等离子辉光反照、双半径 Bloom + 实时金属扫光 12 阵营色重映射，并实装开放双轨实时跳跃电弧、炮口三重加速光环与精校星芒、车顶冰青全息雷达光幕与双姿态白钛装甲液压驻锄旋转磁力光晕；燃芯保留原版流畅 `TERROR` SHP 双腿动画与 2× 细节页，分层挂载 6 件 256px AI 写实锐化金属高光透明 PNG 贴纸——正/背暗铁胸甲双肩甲高压肩管红大衣、三联焦铜热核背囊、战损弧形防爆推盾、红星橙镜焊盔与定向爆破筒，叠加电热丝发光与升腾火星粒子、熔橙护目镜辉光、炽热炮口火花、防爆盾热能屏障光弧与脚下暖橙蓄能环，彻底移除自杀并实装 2.6 格安全投雷、致命「活体自爆脱壳」后跃保血与 W「定向冲爆」后翻无伤；接入双路径军校解锁、统一 `300×240` 带中文名牌电影级英雄头像及钨锋车长驾驶员 NPC 头像切换（`tnkd.png`/`tnkd-driver.png`/`terror.png`）、德国/古巴本国直出与盟/苏同盟国方案 B 遭遇战增援、双 5 级天赋、2 份契约 + 4 张终极卡含 Auto W 与独立装备槽、全套可播放玩家界面演示及肉鸽远征招募支线/3 章个人故事；Godot 4.7.2 无头 `--import` 0 报错，私密隔离桌面真实 GPU 实测 `pair6_heroes_regression.tscn` **69/69 全绿、0 失败、0 SCRIPT ERROR**，人工手操长局平衡待试玩确认）。完成战场主干热点性能优化第三十批（`O165–O170`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化并严格判退还原 2 项负收益尝试：O165 `PathService.has_any_decks()` + `Unit` 实例整型字段 `_depth_epoch`/`_depth_z` 静止地面快路与零冗余写 `z_index` **−7.03%**；O166 `ProgressionExpansion2.tick` 单遍 `_V2_KEY_BITS` 键掩码门控 6 子模块 **−44.82%** + `UnitExpansionIdle` 静态门控与 `sz==6/0` 快路；O167 `Unit._slide_across_bridge_layers` `test_move` 零碰撞快路跳过 `_traffic_collision_exceptions` 与 `move_and_slide()` **−5.52%**；O168 7 处高频可见性直连 `Battle.actor_visible_to_slot` 并循环外预取 `pre_cells` **−25.55%**；O169 `RA2Art.facing_index` 去 `sqrt`/缓存轴 **−13.34%** + 8 处 `AlliedAbilities.frozen` 门控 **−40.97%** + `Unit.is_air_target` 用 `_sk_len`；O170 `Battle._draw_hp_overlay` 单位血条/状态外层门控跳过 77.2% `draw_world` 与 54.1% `draw_hp_bar` + `UnitStatus._fast_empty_world_status` 补齐 `sz==4/6/0`；隔离工程 18 套官方无头回归 100% 全绿——原 16 套 **70,357/70,357** + `ai_dispatch_regression` **29/29** + `expansion_dispatch_regression` 0 错，18 个改动脚本精准同步生产仓库且零解析错误；3 场 30s 开启 Auto W 串行满编压测全部 0 报错——**原生 1.5×** 提速至 **`13.94 FPS`**（O164 `13.55`，P95 `112.37 → 109.68 ms`、物理步 `383 → 398`、游戏总自耗 **`50.193 → 49.127 ms/f`（−2.12%） / `53.469 → 51.719 ms/step`（−3.27%）**），实证 `ProgressionExpansion2.tick` 含子 **−39.4%**、`MetaProgress.talent_options` **−99.9%**、`Unit._traffic_collision_exceptions` 调用 **−82.9%**（`_slide_across_bridge_layers` 含子净降 **−13.8%**）、`Battle.actor_visible_to` 包装调用 **−66.6%**、`AlliedAbilities.frozen` 调用 **−49.7%** / 含子 **−65.3%**、`Unit.is_air_target` 自耗 **−32.3%**、`Battle._update_depth_order` 自耗 **−8.5%**、`Battle._draw_hp_overlay` 自耗 **−9.2%**；**Release 无头** 在偏忙宿主机窗 `otherCPU 15.1%–16.4%` 录得 **1.5× `30.90 FPS`** / P50 `29.48 ms` / P95 `62.23 ms` / `449` 步、**1.0× `39.41 FPS`** / P95 `53.53 ms` / `449` 步，安静窗复核与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续削峰后执行）。完成战场主干热点性能优化第二十九批（`O159–O164`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化并严格判退还原 5 项负收益尝试：O159 `FogBuildingMemory.publish` 内联 `PackedByteArray` 查表 **−80.17%** + `MiniMap` 矿石 `radar_ore_struct_revision`/`dirty_nodes` 原地 O(1) 增量刷新 **−99.96%** + `_draw` 槽位/无幻影快路 **−4.57%**；O160 `Unit`/`Building` `_selection_outline` 直连 + 同帧宽度复用 + `ShpDetail.draw` 穿透直绘消除 `draw_region()` 中转 **−69.31%**；O161 `BattleRequest._team_by_slot` + `Battle.actor_visible_to_slot` 零字符串查表 **−49.66%** + `Unit._refresh_target` 廉价预筛前置 **−1.87%**；O162 `Unit._tick_skills`/`_recompute_bonuses` 原位门控 `E2` 与无游隼 `ORCA`/`BEAG` **−7.04%**；O163 `Battle.side_power_low_slot` 槽位低电直连（保留苏军第七关分翼电网）+ `Building._process` `progression_v1` 过滤与 `attack_target != null` 前置 **−50.02%**；O164 `Unit._has_deploy_building` + `SkirmishTactics.fighter` `_SF_WEAPON_MOD` 位掩码快路 **−26.78%**；隔离工程 18 套官方无头回归全绿——原 16 套 **70,357/70,357** + `ai_dispatch_regression` **29/29** + `expansion_dispatch_regression` 0 错，11 个改动脚本精准同步生产仓库且无头加载 `battle.tscn` `EXIT=0` 零报错；3 场 30s 开启 Auto W 串行满编压测全部 0 报错——**原生 1.5×** 在宿主机 `otherCPU 18.4%` 高载下仍逆势提速至 **`13.55 FPS`**（O158 `12.04`）、物理步 `355 → 383`、游戏总自耗 **`58.016 → 50.193 ms/f`（−13.48%） / `59.160 → 53.469 ms/step`（−9.62%）**，实证 `Building._process` 自耗 **−21.9%**（含子省 `1.055 ms/f`）、`Building._valid_weapon_target` 调用 **−81.6%**、`ShpDetail.draw_region` 调用 **−81.5%**、`MiniMap._refresh_ore_sources` 单步 **−93.8%**、`FogBuildingMemory.publish` 含子 **−60.4%**、`Unit._recompute_bonuses` 调用 **−43.3%**、`Unit.deploy_building_id` 调用 **−91.1%**；两场 Release 无头压测恰逢宿主机偏忙窗 `otherCPU 16.7%–18.0%`（峰值 `56.9%`），录得 1.5× `29.49 FPS` / P95 `68.47 ms` / `446` 步、1.0× `40.47 FPS` / P95 `54.06 ms` / `448` 步（不与 O158 极静窗跨载硬比，安静窗复核与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续削峰后执行）。修复 **Auto W 在尤复速度 4（`BattleClock.NORMAL_SCALE = 2.0`）下轮询变慢及“即将开火类”W 技能高频漏检** 问题并同步完成 **Auto W 外层与内层全链路性能优化**（`auto_w.gd` / `unit.gd` 改按玩家倍速限频避免 `1×` 被误当 2× 砍半、15 Hz 下恢复每 2 步响应，新增 `firing_window()` 覆盖完整轮询周期消除错峰漏判；同时经典模式外层直跳过、常量化 `StringName`、单速时钟缓存、防脏 O(1) W 槽位缓存前置冷却/持续中早退、`firing_soon` 标量快路前置、`contact_cells` 改按敌对分边桶仅装敌对地面活体与整型格子键及短路 `has_ground_enemies()`；360+ 单位 / 300 建筑 1.5× 15 Hz 6 轮 ABBA 实测 0 行为差异，纯轮询耗时较 2 步未优化降 **−66.9%（`473.8 → 156.9 us/step`）** 且较旧 4 步慢速反降 **−45.0%（`285.4 → 156.9 us/step`）**，`contact_cells` 装桶 **`606 → 176`（−71.0%）** / 单次重建 **−56.5%**；Godot 4.7.2 无头干净隔离存档实测 `auto_w_regression` **450/450**、`auto_w_benchmark_isolation` 双态 **4/4 + 6/6** 全绿 0 失败，有头实战手感待确认）。完成战场主干热点性能优化第二十八批（`O153–O158`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化并严格判退还原 3 项负收益 FogOfWar 尝试：O153 `Unit._ai_exchange_at` 缓存与 `AiUnitDispatch` 强类型/槽位减负 **−24.01%**；O154 `Unit.receive_hit`/`_fire_shot` + `Projectile._ready`/`_explode` + `ProgressionExpansion.impact` 稀疏扩展钩子精确门控 **−88.49%**；O155 `Battle._draw_hp_overlay` 粗裁后置阵营查表 + `AttackCooldownIndicator.paint` 100% 等价快路门控 **−65.51%** + `UnitStatus.world_icons` 位掩码优化；O156 `ShpDetail` 加载期 `FrameInfo` 预解析 + `Unit`/`Building` 直连纹理缓存与常规态内联绘制 **−34.01%**；O157 `Unit._weapon_target_valid`/`_weapon_domain_valid`/`_move_water_safe`/`_slide_across_bridge_layers` 位掩码与强类型化 **−13.95%**；O158 `BattleRequest.extensions_enabled()` 布尔影子 **−5.48%** + `HouseAI`/`SkirmishAI`/`SkirmishOperations` 分边桶扫描与内联生存判定 **−70.02%**；隔离工程原 16 套官方无头回归 **70,357/70,357 全绿** + `ai_dispatch_regression` **29/29** + `expansion_dispatch_regression` 0 错，13 个改动脚本精准同步生产仓库且无头加载 `battle.tscn` `EXIT=0` 零报错；3 场 30s 开启 Auto W 串行满编压测全部 0 报错——**Release 无头 1.5× 首破 40 FPS 至 `41.96 FPS`** / P50 `16.60 ms` / P95 `54.24 ms` / 满速 `450` 步、**Release 无头 1.0× 逼近 50 FPS 至 `49.79 FPS`** / P50 `12.62 ms` / P95 `48.47 ms` / `449` 步（注：本轮两场 Release 恰处宿主机 `otherCPU 6.9%–7.3%` 极静窗口，整帧涨幅叠加宿主机低载红利）；原生 1.5× 虽遇单核降频窗（未改参考函数慢 `+12.5%～+37.9%`），仍确证真实工作量落袋：`AttackCooldownIndicator.paint` 调用 **−99.4%**、`building_state` **−100%**、15+ 稀疏受击/开火/弹道钩子 **−98%～−100%**、`Battle.actor_alive` 调用 **−37.7%**、`extensions_enabled` 单次 **−33%**、`SkirmishAI._try_train` 单次 **−86.6%**、`AiUnitDispatch._begin` 单步自耗 **−13.6%**；有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续削峰后执行）。在 100% 保留原有 4 大标志性设计思路前提下，以高精硬表面 GGX PBR 全机身重建 **坦克杀手专属皮肤「猎隼外骨骼」（`TNKD` / `casemate_frame`）**（新增自包含 17,164 面 2× SSAA 烘焙管线 `ra2pipe/tnkd_pbr.mjs`，以暗夜钛灰/枪钢固定战斗室、6 对负重轮履带、前掠「猎隼翼」12 色金属烤漆阵营装甲板取代低清原版糊底与浮空贴片；保留并精工重制固定炮室长身管 4 路红蓝交错心跳光管与 3 道钢金锁环、一体化斜置侧裙 4 根三抱箍红蓝镜像呼吸灯管、低轮廓遮光眉檐青蓝镀膜双目测距仪及整流罩分段金环车尾旋转涡轮+三股蓝白螺旋喷焰，同步修复 `tnkd_rotor.png` 834 个蓝光像素防红方误染并在 `unit.gd` 隐藏原版糊底保留碰撞框选包络；Godot 4.7.2 无头 `--import` 0 报错，私有隔离桌面真实 GPU 实测 `tnkd_exoframe_regression.tscn` **49/49 全绿、0 失败、0 报错**，战场动态试玩观感待确认）。将单机 SLG《铁潮：战区指挥》升级为 **V8 / V8.5 · 豪华 2.5D 斜视角全息科技沙盘 + 电影战略特效 + 极简副官操作 + 战地无线电事件与军衔 + 热驻留原地图零重载建造 + 大小地图部队分流**（新增全屏 360° 旋转雷达经纬星尘 GLSL 背景 `warzone_holo_backdrop.gdshader`，`grand_world_canvas.gd` / `grand_world_host.gd` / `grand_sector_runtime.gd` / `grand_sector_minimap.gd` / `grand_world_state.gd` 全面淘汰平面表格，以 2:1 等距菱形全息科技沙盘台铺展 24 块原版 1v1 与多人实景图，带立体发光厚度边、选中微浮、一步可达邻区呼吸高亮与 `4×3` 斜透视大格子；直读正版红警 Cameo 小图标取代「2群」文字块，圆形编队章配数量丸与行动光珠并复刻方案 A 三层抛物线立体流光弧，新增离子天基激光轰炸+屏幕微震、低轨卫星青蓝同心扫描波与结束回合全境金色 `+$` 矿产飘字；彻底取消遮屏烟雾改为 `0.15s` 无烟雾光学直推放平切入原地图，实装 3 战区热驻留池 `hot_suspend`/`hot_resume` 做到二次进图零重载零重造、实测仅 **`10.5 ms`** 且支持增量热注入空降 MCV/分流增援/跨区敌袭；左下角常驻「🎖 副官一键指挥建议 + ⏭ 下支编队 (`Tab`)」极简胶囊与 `Tab`/`E`/`F` 热键，右侧 24% 科技战情仪顶置交互式 `4×3` 单位小地图，支持大小地图双端点击与按兵种/一键对半「✂ 部队分流」双路出击；新增每 2 回合自动触发的 2 选 1 沉浸式战地无线电事件（`GrandFieldEventModal`）与 6 级指挥官军衔勋章体系（少校→铁潮元帅，提供全局矿产与能量上限加成），完整保留回合制、黑幕预警、科技树与军工改造局；7 套 `1920×1080` SVG 设计稿归档于 `docs/design/warzone_v8_plan_a~g_*.svg`；Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression` **49/49**、`warzone_v7_macro_regression` **31/31** 与 `main_menu_ui_regression` **70/70** 均 0 失败 0 报错，有头实机全息沙盘、电影特效与热驻留手感待试玩确认）。为 Windows 便携包打包工具链（`package_game.ps1` / `tools/package_windows.py` / `tools/package_progress.py` / `tools/package_smoke.gd`）全面接入 **5 步预检进度 + 8 阶段实时三行进度面板（总进度/ETA、阶段进度、细粒度子进度）+ 窗口标题同步与原子 `progress.json`**：覆盖源码扫描/边复制边算哈希/冻结复核、流式解析 Godot `--import`（精准区分 `reimport` 准备与资产导入双阶段防回跳）与 `--export-release`（`savepack` 逐条目速率）、冒烟脚本 `PACKAGE_SMOKE_PROGRESS` 实时回报（310 单位/215 建筑夹具生成与逐张原生地图及读档校验）、冻结后漂移检查，以及 2 MB 分块流式 ZIP 压缩（显式保留 `compresslevel=4`）与流式 CRC32+SHA-256 完整性校验；自动化测试 `tools/test_package_progress.py` **11/11 零警告全通**（含真实 21,998 行 `import.log` 与 17,950 行 `export.log` 全量单调回放）、`package_game.ps1 -CheckOnly` 预检通过、Godot 4.7.2 无头实机验证 `package_smoke.gd` 夹具生成实时上报 19 条进度事件且 0 报错（完整 9 分钟发包交互终端观感待下次正式发包确认）。抽离共享硬表面 GGX PBR 核心 `ra2pipe/pbr_mesh_core.mjs` 并沉淀《硬表面 PBR 模型迁移经验手册》，完成全部其余带概念图的旧积木机械英雄／皮肤高精 PBR 重建——**雷铸 · 铜冕雷炉**（26,656 面、斜坡五角星/36 片履带/双层 56 肋绕铜冕/6 白瓷柱/琥珀炉笼/后置横置铜鼓，1.09 MB，隔离 GPU `leizhu_art_regression` **181/181**）、**武装直升机 · 黑曜夜枭**（7,052 面 5 展开姿态 + 1,062 面独立重炮，金框玻璃座舱/百叶双引擎/8 导弹巢/4 折叠炮架支腿，隔离 GPU `night_hunter_skin_regression` **4,755/4,755**）、**英雄游隼 · 极昼巡航**（3,802 面 + 遮罩 1.14 MB，象牙白/深蓝隐身机身、金框青光等离子进气道、双面极白斜垂尾与翼徽，隔离 GPU `peregrine_art_regression` **211/211 美术项全绿 0 报错**），核查确认车队双英雄引片/老秤原版已为 512px 精修高模保持不降质；同步完成尤里阵营首位英雄 **「灵枢 · 紫穹行宫」**（基于 `MIND` 精神控制车）概念设计与 AI 概念图预览（仅概念归档未接入玩法，三英雄有头实机观感待试玩确认）。完成战场主干热点性能优化第二十七批（`O147–O152`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化并严格判退还原 4 项负收益子方案：O147 `BattleRequest` 整数阵营/队伍槽位与 `foes_group_name` 预缓存 + `Unit`/`Building` `_is_ally`/`_is_neutral`/`_side_slot` 自动维护，使 `actor_visible_to` **−12.17%**、`_draw_hp_overlay` 槽位查表 **−38.09%**、`FogOfWar` 槽位数组 **−40.96%**；O148 `passive`/`fire_stance`/`harvest_state`/`air_state` 整型影子化与 `uid`/`bid` 位掩码 **−23.09% ~ −64.13%**；O149 热路径 `StringName`/`NodePath` 引擎 API 常量化 **−10.89%** + `setup()` 静态 `data` 字段预解析 **−71.53% ~ −84.36%**；O150 `_sync_special_flags` size 0/1/2 零分配快路 **−2.37%** + `_rock_update` 外层门控 **−63.34%** + `_weapon_uses_hull` 内联与稳态 `aim_dir` 缓存 **−11.66%**；O151 `FogOfWar.rebuild` 视野内联与 `is_same` 稳态快路 **−18.54%**；O152 `Building._process` 静态常驻动画快路与 `_animation_draw_needed` 满血/简单层内联 **−21.01%** + 5 个 AI 脚本热循环内联生存判定替代 `Battle.actor_alive` **−85.17%**；16 套官方无头回归 **70,357/70,357 全绿**、生产仓库 11 文件精准同步且无头加载 `battle.tscn` `EXIT=0` 零报错；3 场 30s 开启 Auto W 串行满编压测全部 0 报错且同低载 O134 → O152 实测 **Release 无头 1.0× 首次突破 40 FPS 至 `40.81 FPS`** / P50 `17.31 ms` / P95 `52.80 ms` / 450 步、**Release 无头 1.5×**（`otherCPU 19.9%`）`26.08 FPS` / P95 `69.29 ms` / 满速 **450 步**、**原生 1.5×** `12.03 → 14.17 FPS` / P95 `124.49 → 106.94 ms` / 全脚本总自耗 `105.448 → 82.000 ms/f`（−22.2%），真实战场 `_building_vision_radius` 调用 **−100%**、`_rock_update` **−99.7%**、`_weapon_uses_hull` **−92.2%**、`_tick_anim_state` **−71.3%**、`FogOfWar.rebuild` 含子 **−19.8%**、`Battle.actor_alive` 调用 **−22.3%** 跌出 Top 20；有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续收口后执行）。对照《红色警戒2：尤里的复仇》原版零售 VXL/SHP/INI 与 `ts-ra2`，全面修复 **V3 火箭车、无畏级战舰、雷鸣潜艇与核弹发射井** 四大导弹系统的出架贴合与 3D 俯仰表现（为 `V3ROCKET`/`DMISL`/`CMISL` 离线烘焙 15 档真 3D 俯仰角 `-60°~+90°` × 32 朝向 + 原版 VPL 高光 + 2× 细节页图集与精确 3D 发射架/发射井投影表，告别水平贴图 2D 硬旋转与悬空脱架；补齐零售 `V3TAKOFF.SHP` 离架起飞大烟/火焰、V3 `V3WO` 零跳动锚点与离架平滑视觉转向、无畏单槽空架 `DRED_L`/`DRED_R` 消除甲板重影、雷鸣双井 90° 垂直升井裁剪与 `V3TRAIL` 全程尾焰尾烟，以及核弹 `NKMSLUP` 对齐 `NAMISL_G` 待发弹位并按井口前沿 `y=106` 裁剪下半截 50px 配合井口 `NUKETO`/`NUKEPUFF` 真出井升空；Godot 4.7.2 无头隔离存档实测通过 `v3_rail_regression` **54/54**、新增 `missile_launch_visual_regression` **66/66**、`missile_reload_timing_regression` **60/60**、`progression_expansion_2_dread_regression` **122/122** 与 `progression_expansion_2_armor_regression` **335/335** 共 **637/637 全绿、0 失败、0 报错**，有头实机动态观感待试玩确认）。将单机 SLG《铁潮：战区指挥》升级为 **V7 · 24 战区回合制无缝缩放缩略图大世界**（转为无压力回合制战略并接入第一版/V4 遗产——顶栏直达「40 节点永久战略科技树」与「军工改造局（3 学说 / 13 建筑 2 选 1 / 34 单位改造）」及卫星扫图 `1⚡`/轨道轰炸 `2⚡`；在 24 张原版 1v1 与多人实景缩略图+连线上以 **`4×3` 纯矢量战术军标大格子**直接显示双方基地/矿场/防塔/坦克/步兵/金色 MCV 方位及敌军边境集结动态；实装 3 级常驻后台多线程预加载——23 张预览图异步解码、8 战区前线高清底图池、分帧 `NativeMaps` 与 19 项常驻共享战斗媒体池，无头实测常驻缓存命中后二次进图直降至 `265.9 ms`，保留左右迷雾拉开无损切入与暂停态滚轮拉远 1 格丝滑退回；新增 **场外付费空降 MCV（`$1,200`，支持科技折扣）** 真实落地扩张、**已探索敌区多态 AI 行为（构筑/扩建/纵深增援/边境集结）+ 黑幕敌军提前 1 回合方向性赤红雷达预警 + 下回合跨区杀入我方战区实机迎击**；Godot 4.7.2 无头隔离存档实测通过端到端真实战场回归 `warzone_grand_world_regression` **38/38** 与宏观冷读专项 `warzone_v7_macro_regression` **31/31** 均 0 失败 0 报错，有头实机观感与预加载手感待试玩确认）。按选定 **驻防基地科技树方案 A + 战区战略科技树方案 B + 远征养成方案 C** 完成三大科技树 UI 重构，并全链路接入 **点击波纹呼吸动效与军工阻尼滑动条**（`technology_tree.gd` 重构为顶部外观里程碑带 + 左侧「后勤指挥网络」枢纽与三干线流动脉络 + 8 组矢量节点卡 + 右侧指挥检视舱含 3 列均匀生效等级矩阵与超武 0–20 级军工细轨滑条/`－＋` 微调，修复 `Lv.20` 按钮挤压截断与 `HBoxContainer` 方向切换报错；`screen.gd` / `tech_tree_board_widgets.gd` 将 40 节点战区战略科技树升级为左侧 4 分支矢量进度导轨+全局已激活加成卡 + 右侧 T1–T5 双轨高密度卡片矩阵与层间垂直发光前置导管；`research.gd` / `research_route_widgets.gd` 将远征养成与远征司令部弹窗重构为横向 4 条并行 10 级征程推进轨道含发光流动能源管 `RouteEnergyRail`、零可见 `ProgressBar` 纯矢量推进条、底部左舱「折扣采购」双徽章消除第 5 列空白及右舱悬停详述与 6 枚下次出征累计战备芯片；新增 `tech_tree_fx.gd` 提供点击精确坐标双层波纹、选中/可研究呼吸光晕及指数阻尼平滑滚轮滑动条；Godot 4.7.2 无头隔离存档实测通过 `expedition_pool_research` **241/241**、`expedition_pool_battle` **7/7**、`meta_screen_layout_regression` **63/63**、`warzone_scroll_bookmarks_regression` **23/23** 与 `opening_orders_regression` **0 失败**，有头实机动效与滚轮手感待试玩确认）。将百合子「私信与礼物」页好感属性去 Bar 化并重构为环绕右侧立绘五方向的 **正圆半透明泡泡球 UI**（yuriko_school.gd 移除左侧原 5 条 ProgressBar 养成面板以释放送礼商店空间，改在右侧立绘正上/左上/右上/左下/右下五方向动态排布带玻璃高光、轻柔悬浮动画与贴边环形进度弧的正圆泡泡球，支持悬停看明细与点击高亮泡泡球或底部浮坞直接升级，无待分配时立绘脚下完全留白；Godot 4.7.2 无头隔离存档实测通过 yuriko_bonds_regression **539/539**、yuriko_school_regression **1,477/1,477**、yuriko_scroll_regression **22/22 + 8/8** 及 1280×720 / 1600×900 / 1920×1080 三分辨率布局巡检 **636/636 全通过、0 失败**，有头实机泡泡球观感待试玩确认）。按选定 **方案 B（侧边栏选人 + 全高 4 子界面切换）** 完成驻防基地「英雄养成」界面重构及 **全界面去 Bar 化治理**（`hero_progression.gd` / `hero_equipment.gd` / `furnace_contract_panel.gd` / `expansion_contract_panel.gd` 采用左侧 248px 固定英雄侧边栏含搜索与状态过滤 + 右侧抬头融合 4 枚子界面胶囊 `档案与训练 / 专属天赋 / 技能与装配 / 英雄契约`，彻底消灭内嵌滚条与半行截断，双天赋 `Lv.0–N` 阶梯药丸直连演练台，W/被动与双契约奖励卡左右并排，1600×900 与 1920×1080 下四页全员零主滚屏；`paint_screen.gd` 升级为三栏宽屏涂装工作台、`settings_screen.gd` 升级为双列零滚设置卡、`expedition/research.gd` 紧凑分层去 `ProgressBar`；`ui_theme.gd` / `ui_kit.gd` 全站统一 6px 极细战术青滚动条并默认禁横滚；Godot 4.7.2 无头隔离存档实测通过 `hero_progression_layout_b_regression` **46/46**、`meta_screen_layout_regression` **63/63**、`paint_bookmarks_regression` **12/12**、`hero_talent_cost_regression` **245/245** 共 **366/366 全绿、0 失败**，有头实机观感待试玩确认）。完成「英雄列传」FPS/TPS 3D 模式 **GPU 渲染与 CPU 热点系统性性能优化**（严控活跃 `OmniLight3D` 上限——第三幕从 **32 → 4（常驻）/ 6（团战峰值）**、第四幕 **11 → 3 / 5**，彻底消除 OpenGL Compatibility 超 8 光源触发的整屏大地形 Multi-Pass 重绘；高精 VXL 载具挂接 12 面低模阴影代理 `VxlShadowProxy`、地形/水面/路面/镂空小杂物关自投阴影且主方向光由 4 级级联切为 2 级 72m 级联，阴影投射面数第三幕 **579,110 → 176,777（-69.5%）**、第四幕 **220,603 → 41,565（-81.2%）**；`uprising_terrain.gdshader` 实装 2×2 `splat_map` 同质块像素级等价快路径与相邻角复用，平坦地块 4K 图集采样量直降 50%~75%；`hud.gd` 缓存 `bar_ammo_reload` 样式消除每帧 `StyleBoxFlat.new()`、补齐 9 张建造卡与标签脏检测、复用当帧 3D→2D 投影布局并 30Hz 节流重绘辅助面板，无头实测 `hud_state` CPU 第三幕 **3.757 → 0.808 ms（-78.5%）**、第四幕 **2.314 → 0.325 ms（-86.0%）**，总 `step_simulation` 第三幕 **7.552 → 5.749 ms**、第四幕 **3.977 → 1.150 ms（-71.1%）**；Godot 4.7.2 无头隔离存档实测全套 7 项 FPS 回归 **354/354 全绿、0 失败**，有头实机真实 GPU 帧率与光影细节待试玩确认）。将单机 SLG《铁潮：战区指挥》彻底重构为 **V6 · 24 战区无缝缩放实时大世界**（彻底替换旧连线圆点与 AP/回合棋盘：以 24 张原版红警 1v1 与 2v2/3方/4方多人实景地图无缝拼合为 `6×4` 超大大陆，零 AP 实时行军跨界撕开未侦察纯黑幕、后台静默预加载、滚轮放大/双击触发左右两片 FBM 战争迷雾向两侧拉开无缝进入真实 1v1/多人红警战场现场建造与指挥；战区内大世界自动冻结，滚轮拉远到顶/按 `M` 返回时 100% 无损保存全部建筑坐标血量与部队快照、二次重进 1:1 原位还原，并按固定压缩时间 `10~18s` 结算大世界产矿与行军、解放弹出「3 选 1 战地空投强化」；Godot 4.7.2 无头隔离存档实测通过新增端到端回归 `warzone_grand_world_regression` **27/27** 与 `main_menu_ui_regression` **70/70** 全通过、0 失败、0 报错，有头实机拼接观感与左右迷雾拉开手感待试玩确认）。按选定 **方案 B（顶栏单行合一）** 完成驻防基地 UI 去 Bar 化重构（`meta_screen.gd` 将原双层顶栏与分割线合并为单条紧凑顶栏 `TopUnifiedBar` 含返回、9 项底边高光页签与合并三货币胶囊；后勤/档位页取消 125px 顶部收菜通栏与 10 条 `ProgressBar`，改为左侧竖向中控柱整合纯矢量圆形蓄能表盘 `IdleRingGauge`、免费「一键领取补给（免费）」与基地档位晋升卡，右侧单行横排 6 枚全局加成微胶囊 + 自适应 3 列等高 9 项后勤卡片与全宽 3px 5 段微刻度 `LevelStepDots`；单位养成页把原顶部 4 层横栏收拢进左侧工具舱、属性改造同步去进度条，并顺手修复 `technology_tree.gd:947` 类型推断报错；Godot 4.7.2 无头隔离存档实测通过新增专项 `meta_screen_layout_regression` **63/63**、`skill_pool_ui_regression` **71/71**、`daily_free_draw_dot_regression` **23/23**、`progression_bookmarks_regression` **16/16**、`idle_duration_ui` 及 `pool_demo_entry` 全通 0 失败，有头实机多分辨率观感待试玩确认）。为「英雄列传」FPS/TPS 模式实装 **1920×1080 独立纯矢量战术简报加载 SVG（内嵌本幕真实上场单位 3D/2× 实时旋转展台与手动/自动单位切换，全时机接入大厅出击、局内重开与幕间切图转场）** 并为「炉火」新增 **双货币（军需券 + 战略核心）武器养成体系**（按定稿设计稿拆出运行时底图 `assets/ui/chronicles_fps_loading.svg` 与 `ChroniclesFpsLoading` 动态覆盖层，中央光学瞄具视窗通过隔离透明 3D `SubViewport` 实时展示本幕真实上场单位——覆盖 2× 炉火英雄、真 3D 犀牛/磁暴/灰熊/幻影/光棱/空降运输机/第四幕巨型光棱泰坦 Boss 极昼审裁者、真 3D 哨戒炮/防空炮/磁暴线圈/盟军建造厂/光谱塔及 2× 步兵，支持每 2.4s 自动轮换与点击 `◀`/`▶` 或键盘 `←`/`→` 随时切换，同步呈现四幕战区推进路线图、当前装备武器档案、敌情侦察与红橙→暖金斜切分段进度条；大厅新增独立「武器养成」页签，支持消耗军需券 + 战略核心锻造并免费切换「老兵冲锋步枪 / 炉心重机枪 / 龙息穿甲步枪」3 把特色主武器及强化 4 大通用部件 `重型膛线枪管 / 精密机匣击发 / 扩容供弹弹鼓 / 红星穿甲弹芯` 各 5 级，实时作用于 FPS 战斗伤害、射速、弹容、换弹、射程、爆头、反甲/拆建筑、铝热灼烧与战斗 HUD 显示；Godot 4.7.2 无头 `--import` 0 报错，隔离存档通过专项 `chronicles_fps_loading_and_weapon_regression` **49/49** 与 `chronicles_fps_tower_placement_regression` **13/13** 均 0 失败 stderr 0 字节，复跑 `chronicles_tps_regression` 本改动零脚本报错，有头实机 3D 展台观感与武器手感待试玩确认）。重构「英雄列传」FPS/TPS 模式的 **独立第四幕起义地图 Boss 战、常规主流顶部超宽 Boss 大血条、三档难度真实机制分级、强化兵种克制与光棱开炮修复**（基于正版《红警3：起义时刻》实景图 `vladivostok_harbor` 打造第四幕《海参崴冰港 · 终极 Boss 决战》，实装真 3D 巨型重甲终极 Boss「极昼审裁者 · 超重型光棱泰坦」三阶段机制、可被重钢掩体格挡的蓄力光棱主炮预警与开局先锋犀牛协同，并在列传大厅新增一至四幕快捷起始幕次选择；将 Boss 血条升级为屏幕最上方居中横跨 62% 屏宽×24px 的超宽自绘战术大血条，含延迟掉血缓冲、33%/66% 金色阶段刻度、蓄力红金预警横幅与窄屏防重叠；按实机反馈将三档难度真正机制分层——一档标准轻松畅玩（敌血 0.78×/敌伤 0.58×、脱战 4.5s 自动回血、医疗箱上限 3/10s、单发齐射，不喝药亦可推进）、二档精锐作为战术标准（敌血 1.15×/敌伤 0.92×、取消脱战自回、医疗箱上限 2/18s、双发齐射，需靠克制与 `[H]` 喝热汤）、三档绝境高压（敌血 1.55×/敌伤 1.28×、医疗箱上限 1/26s、Boss 蓄力加速/三连齐射/额外巡逻光棱、AI 建造提速 +25%），同步收敛医疗箱掉落与超时消散；强化红警2 弹头×护甲克制对比度，并将光棱坦克 `SREF` 射程提至 48m、放开远程索敌距离、抬高炮塔棱镜发射点、新增掩体挡枪退冷却绕障与 5.8m 真实折射溅射伤害；Godot 4.7.2 无头隔离存档实测通过 `chronicles_tps_regression` **255/255**、`uprising_map_regression` **40/40**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_fps_enemy_seek_regression` **10/10**、`chronicles_fps_power_limit_regression` **9/9** 与 `chronicles_molotov_regression` **13/13** 均 0 失败，有头实机三档手感与 Boss 战观感待试玩确认）。整关移植《红色警戒2：尤里的复仇》苏联第 02 关 **《似曾相识》（`SOV02SMD`）** 并开放「战役指挥室 → 苏军战役」出击（从 Steam `mapsmd03.mix` 完整烘焙 `SNOW` 黑森林地形含 3,811 坡格重投影 0 告警、242 格完整连接且可右键拆除的 `GAWALL`/`GASAND` 覆层工事、495 棵雪地树与 19 种含 2× 细节页雪地建筑；实转 `S02_F00E.bik` 为 55.21s 全屏片头 `S02_F00E.ogv` 与收藏封面 `S02_F00E.webp`，接入 CG 收藏 `01→02→07` 自动排序与 11 句原声校准时间轴中文字幕；新建 `deja_vu.gd`/`deja_vu_ai.gd` 完整接入 86/86 零售任务触发器、81/81 本图 AI（含困难难度超时空伊文 `CIVAN` 与德军坦克杀手 `TNKD`）、10 房原版阵营色、红色苏军侧栏、7 敌房分房经济与 95 个 `BaseNodes` 重建、10 条解码零售索菲亚/EVA 语音及紧凑 21.5s 开场导览/跳过交控，同步根治片头 GC 死锁、德军前哨迷雾残影不可攻击与先遣队脚本抢控/固守；Godot 4.7.2 隔离存档实测通过 `deja_vu.tscn` 全套 10 组无头——基地与深水区规则审计 **34/34**（展开 `NACNST` 零盟军项、超时空仪 10 分钟、幻影雪地松树伪装、农舍 `CAFARM01` 入驻/油桶 AoE/全建筑深度/工业工厂 75 折/新增 8 类脚本 opcode/冷读矿厂可占领）、建筑攻击与字幕 **17/17**、CG 回看 **15/15**、间隙冷读 **5/5**、自然开场 **10/10**、主线与写档 **35/35**、中段冷读 **7/7**、全灭失败 **5/5**、AI 矩阵 **81/81**、三难度 **18/18**，及 `all_map_slope_audit` **51/51**、跨关房色 **29/29**、有头 1280×720 截屏目测 **15/15（9 张实机图）** 均 0 失败，声卡实听与全程手动自然通关待确认）。按原认可设计案重建恐怖机器人皮肤 **「缝隙猎蛛」（`rift_hunter`）** 的高精硬表面 3D 模型与 GGX PBR 离线烘焙管线（新建 `ra2pipe/rift_hunter_pbr.mjs` 并接入 `night_hunter_models.mjs`，以 14,786 三角面重塑宽厚低伏 5 段叠片黑曜脊甲/4 段侧甲、凹槽弧形红光目镜、3 条嵌入式脊背红灯、前腹 14 齿旋转圆锯与 4 条解析两段 IK 重型机械足+双路铬钢液压杆+零穿模双层曲面深红镰刀护膝+棱面银钢刀足，经平滑法线/三点光/环境反射/PCF 软阴影/12 向 SSAO/2× SSAA 离线烘焙为 32 向×11 姿态 `rift_hunter_mesh32.png` 并严格隔离 12 阵营色与呼吸光晕通道；Godot 4.7.2 无头 `--import` 0 报错，隔离存档通过 `night_hunter_skin_regression` 无头 **4,490/4,490** 及私有隔离桌面真实 GPU **4,755/4,755** 全绿 0 报错，有头实机步态与观感待试玩确认）。全面重构驻防基地「技能抽卡」UI（新建 `skill_pool_view.gd` 并升级 `skill_pool_entry.gd`，解决 95+ 张常规技能卡与 10 个英雄契约在旧单列瀑布流与下拉框中过于拥挤的问题：顶部固定招募指挥条收纳可折叠「规则与概率」抽屉、标明免费/实际支付资源图标与混合支付明细并提供可点击跳转的抽卡结果卡片流；横向分类导航将常规技能库与英雄契约物理分离并挂接红点；常规技能采用左栏多维筛选/搜索+自适应 1～4 列带图标等宽卡片网格且支持一键折叠/展开「W 主动技能」与「被动技能」分区压缩池子、右栏紧凑聚焦卡面（演示按钮并入卡头、隐藏重复适用行、2×2 成长网格+扩展卡变化子句提炼、升级/兑换贴底并合紧顶栏高度使 1280×720～2048×1152 下右栏无垂直滚动条）/`Lv.0～Lv.3` 分段预览与全级成长对比并自动对随等级变化的差异数值/词条及四档斜杠数值绘制高亮下划线；英雄契约改用左栏 10 契约紧凑进度总览+右栏单契约聚焦详情并补齐消耗按钮资源图标；Godot 4.7.2 无头隔离存档沙箱实测通过新增专项 `skill_pool_ui_regression` **75/75**、`daily_free_draw_dot_regression` **23/23**、`progression_new_regression` **68/68**，有头专项测试与实机观感待确认）。将单机 SLG《铁潮：战区指挥》升级为 **V5 实时活沙盘（RTwP）+ 现场建造 + 严格纯黑幕（Shroud）**（告别回合打卡，新增顶栏 `暂停(Space) / 1× / 2× / 4×` 变速与每秒跳钱飘字、沿真实公路平滑行军、右侧红警风格「现场快建栏」建筑/防塔/造兵瞄准直拍大地图实时施工、大地图直接实时炮火交锋与随时一键「⚔ 亲自接管 RTS」、敌军倒计时反扑波次、攻克据点「3 选 1 战地空投强化」、3 步新手轻引导与自动补兵；实装 3D 连续纯黑幕遮罩 Shader 与纯黑幕小地图雷达，敌人未侦察前彻底隐没于黑幕不泄密，随部队行军/雷达/侦察机实时撕开黑幕；Godot 4.7.2 无头隔离存档实测全套 13 套战区专项回归共 **607/607 全通过、0 失败、0 Shader 报错**，有头实机观感与长局节奏待试玩确认）。完整接入「英雄列传」FPS/TPS 模式 **全部 12 座 RA3 3D 建筑的原版骨骼动画、3D 物理坍塌毁坏与 5 座防御建筑原版攻击/蓄能特效**（升级 `import_chronicles_animated.py` 从正版起义流补齐 12 座建筑 `animations.json`、盟军 8 建筑独立展开建造 `build_anim.json`、动态子件 `extras.json`、12 座建筑 9–25 块原版 `*_COL` 物理坍塌 `collapse.json` 及 16 张原版攻击/破损贴图；在 `ra2_structures_3d.gd` 与 `tps_ra3_structure.gdshader`/`tps_ra3_beam_fx.gdshader` 接入 GPU 骨骼蒙皮待机/建造/攻击/产兵开门/吊臂/卸料臂动画、`DamagedTexture` 焦裂破洞退化及磁暴 `SSBaseDefenseAdvanced_Charge`/光谱塔 `ATTACKGLOW` 蓄能光壳并无损兼容哨戒炮操炮手与 Filmic 光照基线；新建 `ra3_structure_collapse.gd` 实现敌我全部 12 座建筑摧毁原地炸裂抛飞弹跳沉降坍塌，并在 `enemy_structure.gd`/`player_defense.gd`/`fx_pool.gd`/`stage.gd` 接通全建筑多点受损烟火、电厂/矿厂蒸汽与 5 座防御建筑原版炮口星焰/抛壳/`FXTracer`/`FXLightning`/`FXAlliedPrismBeam` 流动光束特效；Godot 4.7.2 无头隔离存档实测通过新增专项 `chronicles_fps_ra3_building_fx_regression` **14/14**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_molotov_regression` **13/13**、`chronicles_fps_enemy_seek_regression` **10/10** 及 `chronicles_fps_defense_attack_regression` 本次融合相关全部 23 项均 0 报错，有头实机观感待试玩确认）。完成战场主干热点性能优化第二十六批（`O141–O146`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质规模；同源 0 差异合入 6 项大热点、0 判退：O141 全仓 28 脚本 `battle_call_counters.gd` `owner != 0` 零开销门控 **−54.80%**；O142 `FogOfWar` `VacatedScratch` 原地缓冲消除 `_hold_vacated_scouts` 50KB `PackedByteArray` CoW 深拷贝 **−3.75%**；O143 `Unit._physics_process` 变更门控 `_sync_special_flags` + 晋升/治疗指示器 `_active_ids` 免每帧 2 次 `has_meta` + 6 项 finish FX setter 维护 `_has_finish_fx` + 8 稀有单位预判 `_has_special_uid_tick` + 缓存 `_cached_instance_id` **−56.52%**；O144 `Battle.actor_visible_to` & `FogOfWar._publish_combat_sight` 新增 `AlliedAbilities._dive_cloak_ids` 解放 95%+ 成长单位误查双层隐身 + 强类型 `u: Unit` **−77.75%**；O145 `UnitSelectionOutline.capture` `last_dest` 稳态早退 **−35.02%** + `Unit._traffic_collision_exceptions` 标量距离平方与内联敌我判定 **−28.49%**；O146 `Battle._update_depth_order` 单次 `SF_DEPTH` 门控/拆分非空军快路 **−11.59%** + `Battle._draw_hp_overlay` 外提 `HealingIndicator._active_ids` 门控 **−90.18%**；16 套官方无头回归共 **70,357/70,357** 全绿，生产仓库已双向同步且本批同步文件 0 报错，整场景加载待并行会话 `warzone/` 收尾后复验；30s 开启 Auto W 原生 1.5× 重采样（0 报错，虽宿主机 `otherCPU` 升至 `34.9%` 使未改 Top6 偏慢 +1.13%）仍逆势录得整帧提速 **`10.80 → 11.30 FPS`** / P95 **`137.88 → 131.24 ms`** / P99 **`183.63 → 155.93 ms`** / 物理步 `320 → 338`、全脚本总自耗直降 **`115.934 → 104.855 ms/f`（−9.56%，单帧省 `11.08 ms/f`）**、`Unit._physics_process` 含子 **−4.12%（−1.564 ms/f）**、`Unit._sync_special_flags` 调用 **−11.7%**、`Battle.actor_visible_to` 调用 **−9.6%** / 含子 **−13.0%**、`FogOfWar._publish_combat_sight` 含子 **−10.4%**、`Battle._update_depth_order` 自耗 **−7.6%**、`Unit._traffic_collision_exceptions` 含子 **−6.91%** 且零成本转移；Release 无头恰逢重度抢核窗 1.5× `otherCPU 58.9%` 录得 `12.40 FPS` / 1.0× `otherCPU 40.4%` 录得 `19.93 FPS` 均 0 报错，不与 O134 低载窗跨载硬比，干净低载同档 A/B 与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续收口后执行）。重构百合子「私信与礼物」页好感属性区为独立 **「好感属性养成」卡片面板**（`yuriko_school.gd` 将原单行文字摘要升级为含总养成/待分配徽章、5 张等高养成槽的独立卡片，逐项展示矢量图标、属性名与每级成长步长、当前加成数值、醒目 `Lv.X / 20` / 暖金 `MAX · Lv.20/20` 等级徽章、`0–20` 级圆角进度条与悬停明细，有待选升级时同步高亮对应属性槽「本次可选」并与底部带图标升级按钮联动；Godot 4.7.2 无头隔离实测通过扩充 14 项面板断言的 `yuriko_bonds_regression` **537/537**、`yuriko_school_regression` **1,477/1,477**、`yuriko_scroll_regression` **22/22 + 8/8** 及 1280×720 / 1920×1080 双分辨率布局巡检 0 失败，有头实机观感待试玩确认）。修复「百合子手记」持有「日常日记」可解锁日常活动时 **「日常活动」缺少红点提示** 的问题（新增 `Book.can_unlock_diary()` 并在 `yuriko_unread.gd` / `screens/yuriko_school.gd` 将可用日常日记解锁的活动接入顶栏「日常活动」标签、列表「解锁 · 日常日记 ×N」按钮及主菜单/驻防基地/CG 收藏「百合子手记」入口红点，花掉日记解锁后剩余锁定项即时清红点、新解锁项转未读红点直至读完清零，全部解锁后多余日记与未相遇状态均不误亮红点；Godot 4.7.2 无头隔离存档实测通过扩充全链路断言的 `yuriko_school_regression` **1,477/1,477** 与 `yuriko_bonds_regression` **537/537** 均 0 失败、本改动脚本零报错，有头实机观感待试玩确认）。修复「英雄列传」FPS/TPS 模式 **苏联哨戒炮（`SENTRY` / `sb_sentry`）缺少操炮手** 的问题（修复 `import_chronicles_animated.py` 此前因仅读 `DiffuseTexture` 跳过 `Infantry.fx` `Texture_0` 子网格导致丢失 `SOVIET_ANTI_INFANTRY` 操炮手的问题并剔除多余 `MOLOTOV`，在 `ra2_structures_3d.gd` 与 `tps_ra3_structure.gdshader` 接入蒙皮操炮手、`Infantry.fx` Alpha 通道全局阵营色染色、原版 `SBBASEDEFENSEGROUND_AIDA` 端坐警戒 / `SBBASEDEFENSEGROUND_ATKA` 开火压枪骨骼动画、随炮塔 360° 同轴转向及放置全息预览首帧端坐无 T-pose；Godot 4.7.2 无头 `--import` 0 报错，隔离存档通过 `chronicles_fps_tower_placement_regression` **13/13** 及 `chronicles_fps_defense_attack_regression` 本次新增 2 项操炮手与全息预览断言全通过、本次改动零脚本/着色器报错，有头实机观感待试玩确认）。系统性收敛「英雄列传」FPS/TPS 战斗三幕与 3D「后花园」五大场景的 **全链路过强光照与过曝发白问题**（全 8 场景 `WorldEnvironment` 统一启用 `TONE_MAPPER_FILMIC`（`exposure 0.90 / white 2.6`），将三幕环境光压至 `0.42~0.46`、主光压至 `0.58~0.72`、补光压至 `0.20~0.22`，同步收敛后花园五场景全局光；全部静态与瞬态 `OmniLight3D` 补齐 `omni_attenuation 1.65~1.85` 并大幅降能——路灯/探照灯 `0.65~0.76`、篝火 `1.28`、敌营信标 `0.62~1.05`、枪口 `1.05`、爆炸爆闪 `0.85~3.6`、燃烧池 `1.65`；收敛地表 `SPECULAR 0.22` 及起义建筑/RA3 载具/VXL 战车超倍反照率与全身自发光；Godot 4.7.2 无头隔离实测全 8 场景光照巡检 **81/81** 及 `chronicles_tps_regression` **246/246**、`uprising_map_regression` **40/40**、`chronicles_molotov_regression` **13/13** 均 0 失败 stderr 0 字节，有头实机亮度观感待试玩确认）。将主菜单右栏「指挥部简报 · BRIEFING」扩充至 **100 条（含 10 条实用操作/玩法提示与 90 条远征联络人、英雄名册、后花园、经典兵种及卡斯蒂尔走廊 NPC 趣闻）并移除条数显示**（新建 `menu_briefings.gd` 维护 100 条零剧透不重复文案池，`hud_main_menu.gd` 移除 `BriefingCounterLabel` 页码计数并改用进入主菜单洗牌轮播队列，保留 7 秒淡入淡出、悬停暂停、左键/「换一条 ›」切下条与右键回退；Godot 4.7.2 无头隔离存档实测通过扩充 100 条唯一性、零计数标签与最长条目 1600×900 零溢出零重叠断言的 `main_menu_ui_regression` **70/70 全通过、0 失败**，本改动脚本零报错，有头实机阅读观感待试玩确认）。保持尤复速度 4 档（30 规则刻/秒）战斗节奏不变，修复 **产线与建筑展开双倍重乘（精准对齐 60 刻等效：动员兵 `1.05s`、大兵 `2.10s`、灰熊 `7.35s`、电厂 `8.40s`、战车工厂 `21.00s`）**、**气垫单位陆地半速 Bug（对照 `ts-ra2` `HoverLocomotor` 排除 `hover` 陆地 `×0.5` 减速，三方气垫船陆地 `0.90 → 1.80 格/s`、遥控坦克 `1.50 → 3.00 格/s`）** 及 **RA3 扩展单位（幻影/天启/未来/磁暴/收割者/先锋炮艇/百合子）工时与移速被 4 速翻倍** 问题（含旧档幂等迁移；Godot 4.7.2 无头隔离存档 13 套相关回归共 **1,866/1,866 全绿、0 失败、stderr 0 字节**，有头实机手感待试玩确认）。完成战场主干热点性能优化第二十五批（`O135–O140`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质规模；同源 0 差异合入 6 项、0 判退：O135 `YrVehicleDebris` 预解析元数据/空态早退免重绘/原地积分零 `duplicate()` **−21.01%**；O136 `Unit._process_harvester` 去每帧临时数组与 `_pick_reachable_ore` 第一遍零分配选矿 **−16.62%**；O137 `BattleNeighborhood` 顶层 `_COUNTERS` 门控 + 全查询标量 `floori` + 原地写 `stamp` + 修复 L96 `relocate_team` 类型警告 **−19.92%**；O138 `YrMovement.factor_at` 16 元静态表合并查表与 `Unit._tick_path_stuck` 门控/内联 **−10.87% / −46.30%**；O139 `Battle.owned_building_ids` **−54.95%** + `AiBaseAccess.sellable` 静态缓存 **−18.39%** + `SkirmishTactics` 常量与敌对桶 **−3.01%**；O140 `Ra2Sfx` 扩容 `CACHE_ENTRIES=1024`（严守 16 MB 上限）/命中免删插/`_spec_cache` 合并 4 次 `GameData` 查表/`_pool_unit_voice` 平行布尔数组免 `set_meta` **−60.96%**；17 套有效官方无头回归共 **70,851/70,851** 全绿、隔离 `APPDATA` 生产场景无头加载 `EXIT=0` 零错误；30s 开启 Auto W 原生 1.5× 重采样（0 报错，虽宿主机 `otherCPU 26.9%` 使未改基准函数被动拉长 +15.8%）仍确证目标函数族总自耗逆风实降 **`3.4480 → 2.4288 ms/f`（−29.6%；等 CPU 归一化 −39.2%）**、`Ra2Sfx._cached_stream` 自耗 **`1.1892 → 0.1782 ms/f`（−85.0%，从全游戏 Top 3 热点蒸发）**、`YrVehicleDebris._draw` 含子 **−83.2%**、`Battle.owned_building_ids` 含子 **−30.1%** 且零成本转移；Release 无头恰逢高背景负载窗 `otherCPU 42.3%–49.3%`（不与 O134 低载窗跨载硬比）录得 1.5× `15.06 FPS` / P95 `108.52 ms` / `414` 步、1.0× `20.38 FPS` / P95 `84.64 ms` / `437` 步，干净低载同档 A/B 与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续收口后执行）。完成战场主干热点性能优化第二十四批（`O129–O134`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质规模；同源 0 差异合入 6 项、1 项子分支 `O133-cull_loop` +13.01% 严格判退还原：O129 `BuildRangePreview` 阵营建筑桶与标准建筑静态规则缓存 **−74.48%**；O130 `SupportSystems` `Battle._intel_buildings` 情报建筑缓存与零分配共享充能 **−99.87%**；O131 `OpenTopped` 全热路径与 `Unit._is_omni_crusher` 外层门控跳过 ~98% 载具 `crush_contact` **−39.26%**；O132 `CivilianOrders` 规则缓存/`tick_building` 零闭包零分配与敌对空间网格 `nearby_opponents` 寻敌 **−82.33%**；O133 `Battle._draw_hp_overlay` 常量化与 `Unit`/`Building.draw_hp_bar` 无护盾满血早退 **−18.13%** / `world_icons` **−12.64%** 并顺手修复 `_tick_skills` `bonuses.get` 安全查表；O134 `VehiclePassages.clear` 零分配单格/原地代号遍历与 `PathService` 常量化/`floori` **−38.76%**；16 套官方无头回归共 **72,706/72,706** 全绿、隔离 `APPDATA` 生产场景无头加载 `EXIT=0` 零错误；30s 开启 Auto W 原生 1.5× 重采样（0 报错，`otherCPU 15.5%`）确证玩法自耗 `gp_self` 降至 **`56.101 ms/f`**（较同档 O122 两批直砍 **−12.80 ms/f / −18.6%**）、`usable_source`/`satellite`/`gap_radius`/`visible_enemy` 调用均 **−100.0%**、`crush_contact` 调用 **−98.1%**、`VehiclePassages.clear` 自耗 **−82.9%**、`actor_alive` 调用再降 **−15.1%** 且 `_sync_special_flags` 零成本转移；Release 无头 `otherCPU 16.7%–16.9%`（与 O122 同档略逆风 +1.0～+2.2pp，不与 O128 高载窗跨载硬比）全面刷新全程历史新高：**1.5× 首破 26 FPS 至 `26.21 FPS`** / P50 **`40.74 ms`** / P95 首破 70 ms 至 **`67.70 ms`** / `448` 步，**1.0× 首破 36 FPS 至 `36.38 FPS`** / P50 **`21.48 ms`** / P95 首破 60 ms 至 **`55.95 ms`** / `449` 步，干净宿主与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续收口后执行）。完成战场主干热点性能优化第二十三批（`O123–O128`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质规模；同源 0 差异合入 6 项、0 判退：O123 `BattleFramePacing._process` 转向扫描强类型 + 内联早退跳过 ~92% 未转向单位 **−14.45%**；O124 `AttackTargetOutlines.refresh` 原地代号 `_gen` 消除每 0.1s 273 键字典重建与 `_sync_marks` 双遍查表 + 建筑无目标前置 **−35.31%**；O125 `Battle._update_power` 缓存有电建筑 `_power_buildings` + 满血短路 + 单次 `grids.get` **−22.35%**；O126 `Unit._visual_lift` 位掩码门控 **−58.22%** + `UnitFlight.visual_lift` 预计算与同物理步缓存 **−43.28%**；O127 `VoxelRenderer.draw` 炮塔阴影懒缓存 + 去临时数组 + 非隐身直返 `alpha=1.0` **−35.33%**；O128 `Building._draw_ra2_anim` 预存偏移与非雪地 `est._art_cache` 懒缓存 **−20.66%**；16 套官方无头回归共 **6,719/6,719** 全绿、隔离 `APPDATA` 生产场景无头加载 `EXIT=0` 零错误；30s 开启 Auto W 原生 1.5× 重采样（0 报错，虽宿主机 `otherCPU` 较 O122 升高 +9.7pp 至 `26.3%`）仍确证玩法总自耗 `gp_self` **`68.903 → 66.474 ms/f`（−3.5%）**、`AttackTargetOutlines._sync_marks` 调用 **−100.0%**、`Building._structure_anim_art` 调用 **−80.9%**、`UnitMotionPose.turning` 调用 **−72.1%**、`Battle._update_power` 含子 **−30.0%**、`AttackTargetOutlines.refresh` 含子 **−29.1%**、`BattleFramePacing._process` 含子 **−26.6%**、`UnitFlight.visual_lift` 含子 **−13.7%**、`Unit._visual_lift` 含子 **−12.1%** 且 `_sync_special_flags` 单次 **−5.9%** 零成本转移；Release 无头在高背景负载窗 `otherCPU 31.9%–34.2%`（不与低负载档跨载硬比）实测 1.5× `19.00 FPS`/P50 `55.44 ms`/P95 `86.56 ms`/`436` 步、1.0× `24.64 FPS`/P50 `44.57 ms`/P95 `69.94 ms`/满步 **`450` 步**，干净低负载同档 A/B 与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续收口后执行）。为三座战车工厂（`GAWEAP` / `NAWEAP` / `YAWEAP`）新增 **堵门自动检测与周围空地随机生成兜底**（`ProductionExit.resolve()` 在正门畅通时完整保留门洞开门、门框前景遮罩与斜坡驶出及本厂车辆短暂排队等待；当正门通道被建造厂/兵营/围墙/地形堵死，或门洞被外部单位堵住、前方出口位全满时，自动在车厂四周 24 方向 × 6 圈合法可通行空地最近可用圈层随机生成地面载具，跳过正门 rollout 防撞墙，朝向背离车厂并沿外向默认驶离或驶向集结点，堵门解除后自动恢复正门驶出，全周封死仍保留「出口受阻」等待不重复扣费；同步补齐静态出口缓存 `water_count` 与空缓存轻量证人校验；Godot 4.7.2 无头隔离存档实测通过扩充 114 项三厂堵门与恢复断言的 `production_origin_regression` **466/466** 及 `building_exit_regression` **70/70**、`skirmish_traffic_regression` **12/12**、`ai_base_access_regression` **52/52**、`legacy_exit_witness_regression` **15/15** 共 **615/615 项全绿、0 失败、stderr 为空**，有头实机堵门连续出车观感待试玩确认）。为「英雄列传」RA2 FPS/TPS 模式与 3D「后花园」**全链路接入全局玩家阵营色（`HouseColor`）并修复三大 3D/精灵着色器缺陷**（`catalog.gd` 新增 `ally_house_color()`/`enemy_house_color()`，将主角、友军步兵与真 3D 犀牛/磁暴坦克、空降降落伞 `PARACH` 伞面条纹与落点信标、防御塔与反应炉、龙卫防空车、空降运输机、光棱/光谱激光外晕、战场己方 RA3 设施、头顶血条、战术雷达及后花园 5 大场景全部接入玩家自选阵营色，敌方单位/建筑/AI 施工地基自动走 `HouseColor.enemy_color_for()` 避让防撞色，并在列传大厅与后花园顶栏挂载全局 `HouseColor.menu_picker()` 支持热切换；同步修复 `tps_vxl_3d.gdshader` 将纯红房色阶压黑至 ~17% 的亮度公式、`tps_billboard_remap.gdshader` 升级为与主战场同源的 sRGB 归一化方向 16 级精准重映射消除暗部蓝残留，以及 `ra3_prop_library.gd` 启用 14 种 RA3 3D 建筑/载具 `SpecMap` B 通道阵营色遮罩；Godot 4.7.2 无头隔离存档实测通过 `--import` 0 报错、`chronicles_tps_regression` **246/246** 及全部 6 套 FPS/起义专项回归共 **107/107** 均 0 失败 stderr 0 字节，有头实机 12 色板涂装观感待试玩确认）。修复「英雄列传」FPS/TPS 模式 **苏联防空炮（`FLAK_TOWER` / `NAFLAK`）误设 `anti_ground = true` 导致攻击地面单位与建筑** 的问题，严格对齐原版 `FlakProj` 纯对空规则并保持水平以上仰角，同时将双用防空兵/防空车拆分为对空（`SMKPUFF` 浓黑空爆）与对地（`120MM` 弧线弹 + `HTRKPUFF` 灰黑爆烟）；全面对齐 **全部 FPS 武器与投射物特效至《红警2：尤里的复仇》原版**（修复 `spawn_ra2_fx_billboard` 非叠加 `blend_mix` 混合与原图宽高比，彻底去除步枪/机枪塔/火箭兵 20mm/海豹 MP5/狙击手 AWP/防空炮/幻影坦克的科幻粗激光条与方块弹：实弹全系改用原版 8 方向 `MGUN-*` + `PIFFPIFF`/`PIFF`、磁暴改用 3 股 8 段 15 Hz 动态重塑 `EBolt` + `TSTIMPCT`、光棱坦克补齐白芯+房色外晕与 4 道 `CometFragment` 折射分支、幻影坦克改为无激光线 `VTMUZZLE` + 赤红 `IRONFX`/`INITFIRE`、超时空军团改为 `RadBeam` 脉动波环串 + `CHRONOTG`、坦克炮与导弹分别改用原版 `120MM` 抛物线弹与 32 向 `DRAGON` + `216,216,255` 淡蓝白拉丝尾迹；Godot 4.7.2 无头隔离存档实测通过 `chronicles_fps_defense_attack_regression` **22/22**、`chronicles_tps_regression` **246/246**、`chronicles_fps_power_limit_regression` **9/9**、`chronicles_fps_tower_placement_regression` **13/13** 与 `chronicles_molotov_regression` **13/13** 均 0 失败 stderr 0 字节，有头实机观感待试玩确认）。为「英雄列传」FPS/TPS 建筑部署追加 **真 3D 建造展开动画**（玩家新建 `[1~3]` 防御塔与 `[8]` 磁能反应炉播放 `1.25s` 苏联暖金工业焊接动画与 `PlaceBuilding` 原版音效，第三幕盟军建造厂 AI 竣工落成建筑播放 `1.15s` 超时空冰蓝展开动画，开局默认电厂与初始基地跳过动画；在 `tps_ra3_structure.gdshader` 与 `ra2_structures_3d.gd` 实装世界高度自底向上实体焊接裁切、前沿发光扫描带、4 角工业施工脚手架 `BuildScaffoldRig`、攀升焊环 `BuildScanRing`、破土机械顶出、炮管抬头自检与磁暴核心球后段充能点亮，完工自动退收清树并在头顶血条实时显示「建造 XX%」；Godot 4.7.2 无头隔离存档实测通过 `chronicles_tps_regression` **241/241**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_fps_power_limit_regression` **9/9**、`chronicles_fps_defense_attack_regression` **13/13** 与 `chronicles_fps_enemy_seek_regression` **10/10** 均 0 失败 stderr 0 字节，有头实机焊光与展开观感待试玩确认）。完成战场主干热点性能优化第二十二批（`O118–O122`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质规模；同源 0 差异合入 5 项：O118 `Building` 静态标志与共享动画层 `_kind_mode`/`_n`/`_spf` 预计算、`is_operational` 廉价标量与 `_frozen_candidates` 门控 **−22.55%**、`anim_key` `_animation_draw_needed`/`_layer_visible`/`_anim_frame_for`/`_dmg_index` 极速路径 **−50.06%**、`_process` `_recoil_elapsed` 外层门控与满血稳态 **−5.08%**；O119 `TankHero.tick_world` 位掩码单遍过滤 + 大军 `neighborhood.nearby` 空间查询 + `Battle._reaper_turrets_list()` **−48.46%**；O120 `Unit._tick_skills` 强类型 `Ability` 跳过零冷却/非激活 `ab.tick` **−23.25%** + `InfantryIdle.tick` 透传 `sf` 合并位掩码 **−25.49%** + `AlliedAbilities.frozen` 外层门控 **−21.39%**；O121 `HeldSightLeases` 去 `get_or_add` 临时数组与单次 `source.get` **−3.23%** + `FogOfWar.rebuild` `foundations` 去临时数组；O122 `Battle._update_depth_order` 位掩码门控消除 ~1,020/f 字典查表 + 重工缓存 **−8.59%**；严格判退还原 `SightBatch.rasterize` untyped Array 与 `_apply_live_masks` `Image.set_data`；14 套官方无头回归共 **6,505/6,505** 全绿、生产场景无头加载 `EXIT=0`；30s 开启 Auto W 原生 1.5× 重采样（0 报错，虽单核波动致未改标尺 `FogOfWar.rebuild` 单次偏慢 +8.5%）仍确证 `BuildingTurretArt.advance_recoil` 调用 **−100.0%**、`Ability.tick` 调用 **−99.8%**、`AlliedAbilities.frozen` 调用 **−77.3%**、`Building._anim_frame_for` 单次 **−57.4%**、`TankHero.tick_world` 含子 **−42.2%**、`Building._layer_visible` 调用 **−35.3%**、`Building._animation_draw_needed` 含子 **−29.8%**、`Building._dmg_index` 含子 **−27.6%**、`Building.is_operational` 单次 **−10.9%** 且 `_sync_special_flags` 调用 **−0.7%** 零成本转移；Release 无头 `otherCPU 14.5%–15.9%` 实测 1.5× 首破 23 FPS 至 **`23.19 FPS`** / P50 `45.20 ms` / P95 `77.73 ms` / P99 `93.55 ms` / 满步 **`450` 步**、1.0× 达 **`29.07 FPS`** / P50 `35.82 ms` / P95 `67.55 ms` / `445` 步，干净宿主与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续优化后执行）。将「英雄列传」FPS/TPS 友军增援（`[4~7 / 9]` 动员兵/防空步兵/磁暴步兵/犀牛坦克/磁暴坦克）全面升级为 **运输机 + 降落伞 4 秒空降援助**（保留原补给费用与上限，通过 `tools/bake_ra2_vxl_3d.mjs` 从正版 Steam RA2 MIX 烘焙原版空降运输机 `PDPLANE.v3d` 真 3D 体素网格，新建 `paradrop_plane.gd` 驱动运输机在视野上方轰鸣掠过并播 `PDPlaneMoveLoop` 音效；`ally_soldier.gd` 与 `stage.gd` 实装 `26m` 高空开伞精准 `4.0s` 飘落着陆、地面脉冲落点光环、载具空降期禁 `Layer 8` 碰撞壳与着陆收伞复原，接入原版 `PARACH` 2× 高清细节页并在 `sprite_billboard.gd` 补齐 `allow_full_shp_frames` 完整播放 40 帧开伞/荡伞循环，同步更新头顶空降倒计时、雷达空降脉冲圈与右侧「伞兵援助」侧栏；Godot 4.7.2 无头隔离存档实测通过 `--import` 0 报错、`chronicles_tps_regression` **239/239**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_fps_power_limit_regression` **9/9**、`chronicles_fps_defense_attack_regression` **13/13** 与 `chronicles_fps_enemy_seek_regression` **10/10** 均 0 失败 stderr 0 字节，有头实机抬头观感与 4 秒落伞节奏待试玩确认）。增强「英雄列传」FPS/TPS 第三幕《决战盟军老巢》开局三梯队盟军军团与 **盟军建造厂 AI 自动建造/重建系统**，并解锁 **RA2 原版真 3D 磁暴坦克（`TTNK` · 快捷键 `[9]`）**（将第三幕初始驻防扩充为 23 支三梯队成建制军团——含 11 支开局即在桥头正北主动压境的步坦空先遣军与 12 支带 `guard_mode` 镇守电厂/矿厂/核心区的纵深守军，`enemy_actor.gd` 新增地面碰撞切向绕障防卡墙，敌军上限升至 32 并加快首波出兵与反攻周期；`stage.gd` 为盟军建造厂实装矿厂驱动的经济资金池与自动建造/重建队列——按断电补电厂→重建核心工厂→补矿厂→前线扩建 4 处工事→重建防线自动施工，目标点生成 3D 蓝色全息施工地基框并同步左上任务卡与雷达闪烁标记，低电施工降速 50%，摧毁建造厂立刻中止施工并永久断根；通过 `tools/bake_ra2_vxl_3d.mjs` 从正版 Steam RA2 MIX 烘焙 `TTNK.v3d` 真 3D 体素车身+独立旋转双磁暴线圈炮塔，接入 `[9]` 键召唤、原版 `TTNKICON.png`、`heavy/Electric` 克制与 `TeslaTankAttack` 音效，第三幕上限升至 3 辆并微调右侧 9 槽建造栏防重叠；Godot 4.7.2 无头隔离存档实测通过 `chronicles_tps_regression` **235/235**、`uprising_map_regression` **40/40**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_fps_defense_attack_regression` **13/13**、`chronicles_fps_enemy_seek_regression` **10/10** 与 `chronicles_fps_power_limit_regression` **9/9** 均 0 失败 0 报错，有头实机 3D 磁暴坦克与 AI 建造厂攻防节奏待试玩确认）。将主菜单右栏「指挥部简报 · BRIEFING」升级为自动定时轮播与手动切换（`hud_main_menu.gd` 新增 8 条对照游戏真实玩法与快捷键的简报条目，每 `7.0s` 柔和淡出/淡入自动轮换，鼠标悬停面板或按钮时暂停计时，标题栏右侧增加 `1 / 8` 页码与「换一条 ›」微按钮，并支持左键切下一条/右键切上一条；Godot 4.7.2 无头隔离存档实测通过扩充 6 项简报断言的 `main_menu_ui_regression` **64/64 通过、0 失败、stderr 为空**，有头实机过渡观感待试玩确认）。修复「英雄列传」FPS/TPS 模式受击特效过白刺眼的问题（将 3D 建筑 `tps_ra3_structure.gdshader`、VXL 载具 `tps_vxl_3d.gdshader`、2× 步兵 `tps_billboard_remap.gdshader` 与 `ra3_prop_library.gd` 原本 `100%` 覆写纯白并叠加 `1.6×~2.2×` 白光 `EMISSION` 的受击闪白，统一改为保留贴图细节的克制暖橙红微闪，并将闪烁时长由 `0.14s` 收短至 `0.085s` 配合 `pow(1.6)` 衰减，杜绝连射把目标糊成纯白块；Godot 4.7.2 无头隔离回归 `chronicles_tps_regression` **231/231 通过、0 失败、stderr 0 字节**，有头实机观感待试玩确认）。优化肉鸽「铁潮远征」白频加密残片（`FutureTechStory`）全链路玩家可见文案，移除破第四面墙的「暗线」标签并在 10/10 解封前隐去「未来科技 / 白幕 / 终极真相」提前剧透，统一改用「白频信号」「白频加密残片」「加密频段 · X/10」「零号加密卷宗」「收进加密档案」等游戏内无线电终端口径，同时在 `field_guide.gd` `reader()` 补齐 `set_tab_title()` 修复 Godot `Node.name` 过滤斜杠导致页签显示缺失 `/` 的问题（Godot 4.7.2 无头隔离存档实测通过扩充零「暗线」/零剧透防回归断言的 `expedition_futuretech_story_regression` **124/124** 与 `expedition_field_operations_regression` **1,255/1,255**，均 0 失败 stderr 0 字节；有头实机阅读观感待试玩确认）。将「英雄列传」FPS/TPS 第三幕彻底重构为 **红警遭遇战式「平推盟军黑狱主基地老巢」（`mode: "skirmish_assault"`）**（拆自正版《红警3：起义时刻》官方战役图 `camp_ep01_y02_blacksite_davis` 导出 `176m×176m` 全平坦军事基地实景 `blacksite_base` 含 239 段道路与 302 处原版 3D 设施，并新增提取 5 座高清真 3D 盟军核心建筑——建造厂 `ab_conyard`、发电厂 `ab_power`、光谱塔/光棱塔 `ab_prism`、矿石精炼厂 `ab_refinery`、空军指挥部 `ab_airfield`；部署三层纵深 18 座可摧毁盟军老巢建筑群与 14 初始驻防，实装绕西拆电厂令敌军电网瘫痪且光谱塔断电停火/工厂降速 45%、拆东翼矿厂爆 `+320` 补给与延缓反攻、建造厂自动抢修受损建筑、残余工厂周期步坦空混编反攻、犀牛坦克场上上限升至 4 辆随行推进及突入核心区触发海豹队长 Boss 亲卫决战，摧毁全部 6 座核心建筑并击溃 Boss 凯旋；雷达扩展至 68m 视野并分色分形标示建造厂/电厂/矿厂/光谱塔/工厂；Godot 4.7.2 无头隔离存档实测通过 `uprising_map_regression` **40/40**、`chronicles_tps_regression` **231/231**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_fps_power_limit_regression` **9/9** 与 `chronicles_molotov_regression` **13/13** 均 0 失败 stderr 0 字节，有头实机大基地节奏与观感待试玩确认）。拆出「英雄列传」FPS/TPS 全部 5 座《红警3：起义时刻》3D 防御建筑（哨戒炮 `sb_sentry`、防空炮 `sb_flak`、盟军机枪碉堡 `ab_pillbox`、光棱塔 `ab_prism`、磁暴线圈 `sb_tesla`）的独立炮塔/俯仰炮管与原版真实炮口节点，彻底修复此前单壳未拆件、防空炮未识别 `Bone_Contact_Point_02`/`01` 被迫整楼旋转且不抬头、炮管仰角反向与后坐失效问题，并接入真实炮口交替开火、防御塔攻击克制飘字、建筑外缘射程判定、敌方火箭/坦克炮弹防首帧自爆，以及敌方防御建筑与敌军直算弹道 3D 物理掩体/卧倒沙袋视线遮挡（被实心墙体/碉堡或卧倒沙袋挡下时弹道截断于碰撞点溅火花且 0 掉血，对野战电台放行 `RadioBase` 碰撞体不误挡；Godot 4.7.2 无头隔离存档实测通过专项 `chronicles_fps_defense_attack_regression` **13/13** 及复测 `chronicles_tps_regression` **231/231**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_fps_power_limit_regression` **9/9** 均 0 失败 0 报错，有头实机观感待试玩确认）。完成战场主干热点性能优化第二十一批（`O112–O115`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质规模；同源 0 差异合入 4 项：O112 `ShpDetail` 预存 `page_file`/单次 `get_meta(..., false)` 哨兵查表 **−10.48%** + `RA2Art` `begin_detail_draw` `StringName` 化 **−2.45%** / `sprite_grade` 缓存与去堆分配 **−14.00%** + `Unit._draw_ra2_sprite_uncached` 静态常量表去临时 Array 与短路优化；O113 `VehicleTracks.sample` 静止早退 **−50.91%** + `_refresh_batches` 内联迷雾与直引用 **−34.18%**；O114 `Unit.deploy_building_id` 缓存 + `SkirmishTactics.fighter` 强类型与普通单位免调 `_active_weapon` **−22.41%** + `AiUnitDispatch._begin` 强类型与内联 `house_teams` **−17.25%**；O115 `LocalTraffic` `_query_watch: Array[Unit]` 强类型化与避让几何剪枝 `_can_reuse_candidates` **−17.71%** / `_rebuild_candidates` **−11.57%** / `_exact_avoidance_contacts` **−4.52%**；严格判退还原 `_congestion_blocker_ahead`、O116 `MiniMap` 与 O117 `_refresh_target` 拆标量；10 套官方无头回归共 **4,395/4,395** 全绿、生产场景无头加载 `EXIT=0`；30s 开启 Auto W 原生 1.5× 重采样（0 报错，`otherCPU 22.1%`，未改标尺 `FogOfWar.rebuild` 单次 −12.8%）确证 `NavalContact.dive_fraction` 调用 **−99.9%**、`RA2Art.sprite_grade` 单次 **−75.9%**、`Unit.deploy_building_id` 单次 **−55.8%**、`VehicleTracks.sample` 单次 **−54.6%**、`VehicleTracks._refresh_batches` 单次 **−30.8%**、`BattleRequest.is_ai_house` 调用 **−25.0%**、`Unit._draw_ra2_sprite_uncached` 单次 **−19.9%**（含子 **−26.1%**）、`ShpDetail.draw` 单次 **−17.0%**（含子 **−18.2%**）且 `_sync_special_flags` 调用 **−0.1%** 零成本转移；Release 无头 `otherCPU 23.0%–23.4%` 实测 1.5× `19.03 FPS`/P50 `55.70 ms`/P95 `78.34 ms`/`446` 步、1.0× `26.38 FPS`/P50 `41.92 ms`/P95 `67.31 ms`/`448` 步，干净宿主与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续优化后执行）。为局外养成存档（`user://iron_tide_meta.json`）补齐 **滚动 `.bak` 备份自动恢复与无头测试防误清真实存档双层护栏**（`meta_progress.gd` 在每次 `save()` 覆写前原子校验更新 `iron_tide_meta.json.bak`、坏档/缺档时 `load_save()` 自动回退 `.bak`、`reset_save()` 前自动留底 `iron_tide_meta.json.pre_reset.bak`，并硬拦截无头或 `tests/` 进程在未隔离正式目录 `Iron Tide RTS` 下执行 `save()` / `reset_save()`；Godot 4.7.2 无头隔离存档实测通过新增专项 `meta_save_guard_regression` 0 失败 0 报错，有头实机主菜单与养成页核对恢复档待试玩确认）。为「英雄列传」FPS/TPS 模式追加 **玩家寻敌指引系统（3D 地面流动箭带 + 视野外敌军方向标 + `[Tab / T]` 一键战术扫描）**（`stage.gd` 扩展 `GroundNavTrail` 与 `_resolve_nav_guidance()`，在残敌收尾 `≤4` 名、Boss 远离/脱视、最近敌军 `≥28m` 或大波次脱敌 `≥2.6s` 时自动激活地面流动光箭带锁定 Boss/最近残敌/残余敌营并在 `<5.2m` 贴脸自动收起；`hud.gd` 新增屏幕安全边距视野外敌军方向标（区分 Boss/空军/载具/敌营/步兵并与主导航自动去重）及右上雷达左侧 `EnemySeekCard` 实时呈现 `[Tab]` 扫描态与最近敌军 8 方位箭头/距离；按 `[Tab / T]` 触发 `6s` 战术寻敌扫描，释放 3D 声呐光环与雷达扩散波纹、为视野内全图敌军/敌营叠加青红四角透视框并播报 8 方位与距离，同步更新暂停菜单与列传大厅键位说明；Godot 4.7.2 无头隔离存档实测通过新增专项 `chronicles_fps_enemy_seek_regression` **10/10** 及复测 `chronicles_tps_regression` **226/226**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_fps_power_limit_regression` **9/9** 均 0 失败 stderr 0 字节，有头实机寻敌卡片与透视框观感待试玩确认）。修复「英雄列传」3D 后花园与 TPS/FPS 视角下炉火（`E2`）及步兵 2× 公告板贴图与专属挂件（双排气炉匣 / 铜钢护肩 / 卧倒金鳞甲）错位未跟上的问题（在 `tps_billboard_remap.gdshader` 与 `sprite_billboard.gd` 补齐 2× 细节页水平/垂直裁剪偏移 `quad_offset` 沿相机屏幕方向平移、修正 `_compute_relative_facing()` 顺逆时针写反为 RA2 原版逆时针 `0=N, 2=W, 4=S, 6=E` 并与相机水平 `basis.z` 同源；在 `hero_3d_visual.gd` 修正护肩左肩向量 `Vector2(f2.y, -f2.x)` 符号反置并对齐原版垂直中心，新增 `_resolve_pose_bearing()` 将挂件朝向锁定至当前帧离散朝向、`HeroArmor.IDLE_BEARINGS` 及 `Cheer`/`Paradrop` 单朝向正面；Godot 4.7.2 无头隔离存档实测通过更新后的 `chronicles_tps_regression` **226/226 全通过、0 失败、stderr 为空**，有头实机观感待试玩确认）。根治全项目移植《红警3：起义时刻》3D 模型（含 3D「后花园」五大场景、「英雄列传」FPS/TPS 建筑/防御塔及三幕起义 3D 实景地图）的贴图闪烁、Z-fighting 与雪夜/背光面发黑问题（过滤 14 座 RA3 建筑与地图物件中与 `NEWSKIN` 100% 共面重叠的 `*_FILL` 建造填充子网格及叠加 `ALERTLIGHT`/`fxlenzflare` 面片并同步修补三套 Python 提取脚本；将全仓 100% 合法 CW 绕序的 RA3 3D 材质与 `tps_ra3_structure.gdshader` 由 `cull_disabled` 切换为 `CULL_BACK` 消除背靠背双面共面闪烁，新增同向重复三角面去重与 `SurfaceTool.generate_tangents()`；批量为 278 张 RA3 3D 贴图开启 `mipmaps/generate=true` 并统一启用各向异性过滤，严格保持 `terrain_splat.png` 无 Mipmap；针对 RA3 非 PBR 漫反射在线性空间均值仅 `0.05–0.09` 叠加高 `METALLIC` 与冷蓝夜雪环境光导致哨戒炮红砖/装甲整体发黑的问题，在 `tps_ra3_structure.gdshader`、`ra3_prop_library.gd` 与 `uprising_map_loader.gd` 统一提亮反照率、降低金属度并补齐复刻 RA3 `occluded_luminance_scale` 的暗部贴图保底反射，在 `level_builder.gd`、`garden_builder_3d.gd` 与 `garden_extra_scenes_3d.gd` 调暖夜雪环境光并补齐对向无阴影补光 `DirectionalLight3D`；抬高后花园/TPS 相机 `near` 至 `0.25`/`0.15` 提升深度精度，调优方向光阴影偏移，消除后花园车位标线/甲板护边/H 标线与起义道路交叉共面重叠；Godot 4.7.2 无头 `--import` 0 错误，隔离存档通过 `chronicles_tps_regression` **226/226**、`uprising_map_regression` **40/40**、`chronicles_fps_tower_placement_regression` **13/13** 与 `chronicles_molotov_regression` **13/13** 均 0 失败 stderr 0 字节，有头实机观感待试玩确认）。修复「英雄列传」FPS/TPS 第二幕《冰封补给谷》列传物件《凹窝铁锅盖》埋进中段补给卡车内部及列传物件难以发现的问题（`catalog.gd` 将 `dented_lid` 移至中段东侧开阔路灯旁 `(9.2, 0.55, 4.2)`，`level_builder.gd` 对齐三幕全部 4 辆补给卡车旋转碰撞体与实寸、为三幕列传物件自动加入起义地图 `4.2m` 净空排除圈并补齐第一幕贴地参数，同时将列传物件升级为贴地暖金环 + 7m 暖金指引光柱 + 齐胸悬浮旋转菱晶，`stage.gd`/`hud.gd` 补齐 3D→2D 暖金遗物菱标、撤离态视野外边缘指针与雷达脉冲金星，并在 `chronicles_tps_regression.gd` 新增全障碍盒防遮埋几何断言；Godot 4.7.2 无头隔离存档实测通过 `uprising_map_regression` **40/40** 0 失败 stderr 0 字节及 `chronicles_tps_regression` 全部 **12/12 项列传物件断言**，有头实机光柱与遗物标观感待试玩确认）。完成全仓 50 张地图（39 张零售图 + 11 张自制/远征图）断桥与维修小屋普查，修复《红警2 · 弹片山》（`yr_shrapnel`，全仓唯一含原生天生断桥的零售图）两座天生断桥（`LOBRDG27`/`LOBRDG28` 与 `LOBRDG08/09/17/18`）开局不可修、修复后底图仍留断口的问题，以及《尤复 · 电路板》（`yr_crctbrd`）南侧大桥南端维修小屋被陆地 0 精灵废旧占位格抢占绑定导致炸桥后无法从南岸修理的问题（`bridge_sections.gd` 补齐 `LOBRDG28` 横向判定，`native_maps.gd` 剔除 3 图共 23 处纯陆地 0 精灵废旧低桥残留格并解析原图预断口，`bridge_damage.gd` / `battle.gd` 初始化预断口阻陆通船并自动迁移旧档，`native_bridge_art.gd` 归一断口图块并在与底图态不同时合成完整木桥覆盖断口；Godot 4.7.2 无头隔离存档通过新增全仓体检 `all_maps_bridge_audit` **1,048/1,048**、`bridge_art_regression` **218/218**、`bridge_sections_regression` **344/344**、`high_bridge_overpass_regression` **93/93**、`bridge_indicator_regression` **24/24**、`hills_bridge_layers` exit 0、`all_map_slope_audit` 50 图 0 失败及 `native_maps_regression` 全部带桥图 0 失败，且已目视核对两座补全木桥合成图严丝合缝，有头实机远征旧档与电路板南桥修桥观感待试玩确认）。修复「英雄列传」FPS/TPS 灰熊坦克（`MTNK`）3D 体素模型误用天启坦克（`mtnk.vxl`）的问题（`rules.ini [MTNK] Image=GTNK`，`tools/bake_ra2_vxl_3d.mjs` 修正为烘焙原版 `gtnk`/`gtnktur`/`gtnkbarl` 并为全部 6 辆 `.v3d` 写入 `source` 溯源字段，核对 `HTNK`/`MGTK(rtnk)`/`SREF`/`FV`/`HTK` 其余 5 辆均正确，新增 `MTNK.v3d` 防回归断言；Godot 4.7.2 无头隔离存档实测通过 `chronicles_tps_regression` **213/213**、0 失败、退出码 0，有头实机观感待试玩确认）。完成战场主干热点性能优化第二十批（`O105–O111`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质规模；同源 0 差异合入 6 项：O105 武器选择→目标合法性→可见性全链路——`GameData` 规则原键缓存 + `warhead_special_flags`、`Unit` `_SF_CONCEAL`/静态标志缓存、`AlliedAbilities.valid_weapon_target` 位掩码快路、`Battle.actor_visible_to` 内联房队/迷雾格与 `dive_cloak` 后置，满编 ABBA `actor_visible_to` **−33.1%**、`_weapon_domain_valid` **−17.0%**、`valid_weapon_target` **−15.2%**；O106 内联 `motion_pose.capture` **−14.9%**；O107 `_traffic_collision_exceptions` 零数组分配快路 **−8.1%**、`_domain_ok` **−30.4%**；O109 `Building.hp_bar_rect` 缓存 **−33.8%** + `_draw_hp_overlay` 标量投影与 `known_rect` 透传；O110 `_publish_combat_sight` 黑雾内外双短路叠加再降 **−5.3%**；O111 `_unit_vision_radius` 静态标志与只读位掩码 **−7.9%**；严格判退并还原 O106-sk/O106-aa/O108/O109-depth-sf；8 套官方无头回归共 **4,022/4,022** 全绿、生产场景无头加载 `EXIT=0`；30s 开启 Auto W 满编原生 1.5× 重采样在宿主机 `otherCPU 36.0%` 逆风下确证 `UnitMotionPose.capture` 调用 **−99.8%**、`unit_blocks_land_targeting` **−99.6%**、`Unit.ignores_warhead` **−95.1%**、`FogOfWar.is_visible_at` **−67.2%**（含子 **−68.3%**）、`BattleRequest.friendly` **−45.4%**（含子 **−49.3%**）、`Building.hp_bar_rect` **−20.8%** 且 `_sync_special_flags` 调用净降 **−0.5%**；Release 无头高负载区 `otherCPU 43.7%–44.1%` 实测 1.5× `14.28 FPS`/P50 `61.16 ms`/慢帧率 `85.6%`/`362` 步、1.0× `18.37 FPS`/P50 `55.16 ms`/慢帧率 `91.1%`/`427` 步，干净宿主与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续优化后执行）。修复肉鸽「铁潮远征」未来科技暗线《白幕协议》在高周目老存档前期不刷白频中继器与小地图悬停报错的问题（`futuretech_story.gd` 改为仅在残片首发周目遵守 `min_stage`、高周目补拿历史残片从第 1 关起即可按 `01 → 10` 顺次刷出并补强多方位选点兜底，`minimap.gd` 兼容未来科技角色通讯悬停呼号，`field_guide.gd` 明示顺序截获、前置残片、独立于普通支线与纯氛围插播说明；Godot 4.7.2 无头隔离存档通过 `expedition_futuretech_story_regression` **118/118** 与 `expedition_field_operations_regression` **1,255/1,255** 均 0 失败 stderr 0 字节，有头实机观感待试玩确认）。修复「铁潮远征」顶栏按钮（「远征研究」「支线百科」「返回主菜单」及结算态「筹备新远征」）与态势栏资源胶囊（「补给」「维修包」）因嵌套 `HFlowContainer` + `SIZE_SHRINK_END` 被挤成竖排的问题（在 `screen.gd` 改为 `HBoxContainer` 水平横排居中右对齐，Godot 4.7.2 无头隔离实测三态多分辨率均单行横排，`expedition_layout_regression` 新增 272 项顶栏横排及全 7 档分辨率防溢出断言 0 失败，有头实机观感待确认）。将「英雄列传」FPS/TPS 模式的 `[G]` 手雷全面替换为 **《红警3：起义时刻》苏联迫击炮摩托原版燃烧瓶**（通过 `tools/ra3_mirage/import_uprising_molotov.py` 从正版起义 1.1 提取全套原生资产：3D 酒瓶网格 `SUMOLOTOV` 含瓶口 `FXBone01` 与墨绿玻璃高光材质、`FXFire01`/`FXFire02`/`FXFireScroll`/`FXEmbersLight` 4 张原版火焰序列帧、82×82 原版按钮图标 `SUA_Conscript_Molotov.png` 与 11+5 条原版投掷/爆燃 WAV；新建 `tps_fx_sprite_alpha.gdshader` 保留内焰炽金+外圈黑油烟，掷出后 3D 酒瓶带瓶口烈焰与火光空中翻滚拉尾、贴合起伏地表/掩体/敌军一撞即碎即燃，完整复刻迫击炮摩托大号燃爆 `FX_Soviet_MolCocktailBIGHit` 四层原版火焰与 `PitchShift` 原版音效，并在落点留存 3.5 秒地面烈焰残火池持续灼烧敌方步兵与建筑，左下角 `[G]` 技能栏同步替换为「燃烧瓶」原版图标；Godot 4.7.2 无头隔离存档通过新增专项 `chronicles_molotov_regression` **13/13** 与 `uprising_map_regression` **34/34** 均 0 失败 stderr 0 字节，有头实机观感与音效听感待试玩确认）。按三层视觉减负方案重构「英雄列传」FPS/TPS 战斗 HUD 并实装 **3D 地面流动指引光带**（设计稿归档于 `iron_tide/docs/design/chronicles_fps_hud_v1.svg`、`v2.svg`：将 `BuildQuickBar` 移至右侧红警侧边栏垂直对齐雷达与精简弹药并集成 RA2 竖直电量柱、补给/电力双读数、全部 8 项原版红警 2 Cameo 单位/建筑缩略图标（含角标快捷键与状态明暗反馈）、五态建造卡片与部署金闪；`hud.gd` 升级 6 态动态瞄准头，换弹时十字淡出并切为青白/超载亮金环形扫满进度弧 + 装填完毕收束闪白，残弹 ≤25% 弹出红底弧与 `[R]` 脉冲；主角血量/金鳞护盾挂于身体左侧外缘竖向弧形槽（残血 `<30%` 弹出 `[H]` 热汤急救）、冲刺耐力条对称挂于身体右侧外缘（满耐 1.2s 自动淡出），彻底不挡头顶远处敌军/建筑血条；左下角砍掉 7 行文字改用 5 枚矢量图标技能方块 + 3 条紧凑胶囊；`stage.gd` 新增 8 枚固定贴地双V波浪光箭 + 脚底光环尖角按阶段自动变色指引电台/路障/撤离光柱/残余敌营/危急热汤箱并联动视野外边缘方向标；同步将 `Space` 改为标准 FPS 跳跃（`9.2 m/s` 含土狼时间/预输入缓冲可越沙袋与 1.7m 高地，无敌帧翻滚顺延至 `Alt / V`）；Godot 4.7.2 无头隔离存档实测通过 `chronicles_tps_regression` **212/212**、`chronicles_fps_tower_placement_regression` **13/13** 与 `chronicles_fps_power_limit_regression` **9/9** 均 0 失败 stderr 0 字节，有头实机双弧间距、换弹准星、跳跃手感与地面指引亮度待试玩确认）。为「英雄列传」FPS/TPS 每一幕实装 **默认苏联磁能反应炉与防御塔电量限制系统**（三幕开局各自带 1 座默认 `NAPOWR` 磁能反应炉供电 `+150`，哨戒炮 `-25` / 防空炮 `-50` / 磁暴线圈 `-75` 严格受电网余量限制，超电在预览/校验/建造三端拦截并提示按 `[8]` 选点扩建新电厂，电厂可受敌火摧毁且掉电时全塔断电停火、磁暴光球熄灭、补建即复电；右侧建造栏左侧直接接入 RA2 原版同款竖直分段电量柱 `PowerBarControl`（红耗电/黄余量/绿充沛、4px 刻度槽、白色耗电标线、低电红闪与悬停明细），同步配备精确电力读数、缺电警示卡与雷达金绿电厂标点；Godot 4.7.2 无头隔离存档通过新增专项 `chronicles_fps_power_limit_regression` **9/9** 与复测 `chronicles_fps_tower_placement_regression` **13/13** 均 0 失败零报错，有头实机 RA2 竖直电量柱与 8 槽排版观感待试玩确认）。全面重构「英雄列传」FPS/TPS 3D 模型、头顶血条、立体复合爆炸与原版红警 2 护甲×弹头克制体系（载具通过 `tools/bake_ra2_vxl_3d.mjs` 将正版 Steam RA2 6 辆 `.vxl` 载具 `MTNK`/`HTNK`/`MGTK`/`SREF`/`FV`/`HTK` 重烘为带独立旋转炮塔的真 3D 体素网格 `.v3d`；实查正版 RA2 MIX 确认步兵与建筑仅含 2D `.shp` 无 `.vxl` 后，炉火主角与全部敌我步兵使用纯正 RA2 2× 高清 8 方向全动作动态贴纸精灵，7 座建筑与防御塔 `sb_sentry`/`sb_flak`/`sb_tesla`/`sb_power`/`ab_pillbox`/`ab_barracks`/`ab_warfactory` 全面升级为正版起义时刻干净无杂件的真 3D 高清模型与旋转炮塔骨骼——其中 `ab_pillbox` 精确过滤仅留基座+旋转炮塔+单一双联机枪、剔除其余 21 个多余叠武器升级件；在 `hud.gd` 新增像素级 3D→2D 高清头顶血条层 `OverheadBarsLayer` 与克制伤害飘字；重构 `fx_pool.gd` 接入原版 RA2 烈焰序列帧、瞬态 `OmniLight3D` 爆闪、重力火星、焦黑弹坑、建筑三段连锁殉爆与径向柔化噪点体积烟雾着色器 `tps_smoke_billboard.gdshader`；新建 `ChroniclesCombatRules` 打通全敌我护甲×弹头克制与索敌；Godot 4.7.2 无头隔离存档通过 `--import` 0 错误、`chronicles_fps_tower_placement_regression` **13/13** 0 失败 stderr 0 字节、`chronicles_tps_regression` 本次改动相关全部断言全通过（全套 209/210，余 1 项为并行会话新增跳跃测试差异），有头实机观感与实战手感待试玩确认）。修复「英雄列传」FPS/TPS 3D 体素载具与防御塔透视直接没外壳及内部穿模的问题（`tps_vxl_3d.gdshader` 移除 `ALPHA =` 彻底移出透明排序队列、改用 `cull_disabled` + `depth_draw_opaque` 与阵亡 4×4 Bayer 抖动 `discard`，`vxl_3d_mesh.gd` 与 `player_defense.gd` 挂接专用 `Layer 8` 防穿模实体壳并接入主角与越肩 `SpringArm3D` `collision_mask = 1 | 8` / `margin = 0.36` / `camera.near = 0.08`，同步拉大犀牛坦克召唤前距至 `5.2m` 与重型载具跟随 `>= 3.6m` 避让间距；Godot 4.7.2 无头隔离回归通过本次新增 3/3 项防穿壳专项断言且零着色器/脚本报错，有头实机近距绕车观感待试玩确认）。为「英雄列传」FPS/TPS 模式打通 **《红警3：起义时刻》原生 3D 地图提取与运行时加载管线**并将第一章《炉边的回音》全部三幕替换为三张不同官方战役 3D 实景地图（新建通用提取工具 `tools/ra3_mirage/import_uprising_map.py` 直解正版起义 `.map` 高度图/多图层地表混合/道路样条/静态 3D 建筑物件与 `Terrain.big`/`map.bin`/`StaticStream.big` 资产，0 缺件导出三张官方战役实景包：第一幕 `murmansk_outpost` 摩尔曼斯克雪港 140m×140m 含 130 段铁轨公路与 23 种原版 3D 苏联哨塔/营房/铁丝网共 160 实例、第二幕 `romania_valley` 罗马尼亚古堡山地河谷 112m×144m 含 53 段石板泥路与 26 种原版 3D 古堡石墙/崖壁/林木共 92 实例及东北真实可攀爬山坡、第三幕 `vladivostok_harbor` 海参崴远东冻港 144m×120m 含 156 段苏联港口街道与 26 种原版 3D 港口建筑/路灯共 57 实例及外围冻海港湾；新建 GPU 1-DrawCall 16 层地形着色器 `uprising_terrain.gdshader` 与 `ChroniclesUprisingMap` 加载器，采用极速 `HeightMapShape3D` 碰撞与 `MultiMeshInstance3D` 批量实例化，全三幕替换程序化方块雪地/道路并在 `level_builder.gd` 与 `stage.gd` 全面补齐 `ground_height_at` 起伏地形贴地支持；Godot 4.7.2 无头隔离存档通过三幕专项 `uprising_map_regression` **34/34 全通过、0 失败、stderr 为空**，复测全流程 `chronicles_tps_regression` **210/210 全通过、0 失败**，有头实机三幕光影、山坡攀爬与建筑尺度待试玩确认）。完成战场主干热点性能优化第十九批（`O99–O104-clean`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标与全画质规模；同源 0 差异合入 7 项：`Unit`/`AiWallClearance` `_SF_TARGET` 位掩码与早退 **−34.5%**、`ProgressionExpansion.tick` 外层门控与内联 8/4/2 键惰性检查调用 **−51.1%**、`is_air_target`/`decorate_tick`/`InfantryIdle.tick` 位掩码与去 `sqrt` 缓存、`CombatMediaWarmup.scan` 序列号门控 **−99.7%**、`Building.unloading_miner` 阵营矿车桶 **−56.2%**、`Unit.buff_entries`/`UnitStatus` 门控 **−19.5%**、`Battle.ai_living_count` 脏标记增量缓存 **−97.5%**；严格判退并还原 `O102a`/`O102b`；8 套官方无头回归全绿、生产场景无头加载 `EXIT=0`；30s 开启 Auto W 满编原生 1.5× 重采样在宿主机 `otherCPU +5.4pp` 逆风下仍录得玩法自耗 `gp_self` **`76.715 → 65.353 ms/f`（−14.8%）**、`logic_mean` **`50.81 → 46.63 ms/step`（−8.2%）**、物理步 `263 → 296` 步且 `_sync_special_flags` 调用净降 **−3.5%**；Release 无头高负载区 `otherCPU 39%–40%` 实测 1.5× `14.26 FPS`/P95 `108.64 ms`/`400` 步、1.0× `18.04 FPS`/P95 `85.06 ms`/`443` 步，干净宿主与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续优化后执行）。修复「英雄列传」3D 战斗碉堡（`sb_bunker`）沙袋上方铁丝网变成不透明黑底方块及同类 RA3 3D 建筑/载具镂空贴图缺失 Alpha 裁切的问题（在 `ra3_prop_library.gd` 新增 `ALPHA_SCISSOR_TEXTURES` 白名单，为 `SBBunker.png` 铁丝网及 `ABBarracks.png`/`ABBuilding_Metal.png`/`SBTechStructure.png`/`Soviet_Treads.png`/`AUTreads.png`/`RUTeslaTank.png`/`SUAntiNavyShipTech1.png`/`SUAntiAirVehicleTech1.png` 开启 `TRANSPARENCY_ALPHA_SCISSOR` 阈值 `0.45`，同时保留步兵阵营色 Alpha 贴图为 `TRANSPARENCY_DISABLED` 不误裁躯体；Godot 4.7.2 无头隔离存档通过更新后的 `chronicles_tps_regression` **196/196 通过、0 失败**，有头实机观感待试玩确认）。修复「英雄列传」FPS/TPS 战地建造 `[1]` 哨戒炮外观错配为红警 2 盟军爱国者飞弹（`NASAM`）的问题（`catalog.gd` 补齐 `SENTRY` 为 `NALASR` + `NALASR_turret`、`TESLA_COIL` 为 `TESLA`，落地实体 `player_defense.gd` 与选点预览 `tower_placement_preview.gd` 统一使用真 3D 苏联哨戒机枪塔 `sb_sentry`，并补齐 `ChroniclesPlayerDefense.setup()` 的初始朝向 `initial_dir` 与真实高地 Y 坐标；Godot 4.7.2 无头隔离回归通过 `chronicles_tps_regression` **196/196** 与 `chronicles_fps_tower_placement_regression` **13/13**，0 失败，有头实机观感待重启试玩确认）。为「英雄列传」FPS/TPS 战地建造炮台实装 **3D 选点放置预览与合法性校验系统**（按 `[1]` 哨戒炮 / `[2]` 防空炮 / `[3]` 磁暴线圈改为进入 3D 全息放置预览模式而非原地盲生，展示真 3D 炮台半透明虚影、底座定位环、实际射程预览圈与朝向箭头，左键确认放置、滚轮旋转朝向、右键或 `Esc` 优先取消放置不弹暂停且不扣补给；准星射线自动投影至平地或 1.7m/1.8m 高地平台表面并保留炮台真实高度与初始朝向，完整校验沙袋/墙体/残骸物理净空、电台/补给设施/敌方建筑距离、炮台防叠放、坡度与高地边缘防悬空，放置期抑制武器输入并带松键防走火保护，HUD 同步显示可放/阻挡原因横幅与建造定位准星；Godot 4.7.2 无头隔离存档通过新增专项 `chronicles_fps_tower_placement_regression` **13/13 通过、0 失败、stderr 0 字节**，有头实机放置手感与虚影观感待试玩确认）。修复「英雄列传」FPS/TPS 模式建筑贴图多帧拉宽错位、步兵脚下纯黑锯齿块与 3D 血条反向视角变黑的问题（在 `sprite_billboard.gd` 锁定无 `.seq.json` 建筑 SHP `GAPILE`/`GAWEAP`/`GAPILL`/`NASAM`/`NAFLAK`/`ATESLA` 为单帧并接入半血受损帧切换与越界钳制，彻底消除 360° 转视角切到破损/纯蓝阴影或越界拉宽 6 倍显示整张多帧图集的问题；在 `tps_billboard_remap.gdshader` 为步兵 SHP 开启 `strip_pure_black` 剔除烘焙纯黑地面投影并修正真实脚底贴地；修复全员 3D 血条改用同原点 `render_priority` 消除反向视角黑底遮盖填充；Godot 4.7.2 无头隔离存档通过更新后的 `chronicles_tps_regression` **182/182 通过、0 失败**，有头实机观感待试玩确认）。全面优化重构「肉鸽（铁潮远征）」全套 UI 与全部弹窗（先产出 7 张高保真 SVG 预览归档于 `iron_tide/docs/design/expedition_ui/`，新建 `ExpeditionUi` 统一深海钢蓝 + 战地金 + 冰青色视觉库与自定义暗幕战术弹窗 `ConfirmOverlay`/`ModalOverlay`，彻底移除全部 Godot 原生灰色 `ConfirmationDialog`/`AcceptDialog` 与英文 `OK/Cancel`；重构远征筹备页分段阵营、信物筹码、去 `.0` 小数整数费用、定制 `−/数量/+` 步进条与 4000 部署点进度条，升级营地态势栏/分段 5 页签/结构化路线卡并完整保留与升级绿色可动全息敌援预览 `GreenModel`，军需商店收拢后勤操作台与折叠 `? 商店规则` 首屏直见货架，军团编成接入攻防双进度条与美化拖放槽，战后奖励/事件/藏品记录/永久研究 5 分支科技轨道/支线百科与战场远征 HUD 全面统一；Godot 4.7.2 无头隔离存档实测通过 `expedition_pool_research` **241/241**、`expedition_roster_ui_regression` **192/192**、`expedition_compact_hud_regression` **31/31**，且 `expedition_layout_regression` `800×600`～`3840×2160` 全 7 档分辨率 UI 布局/弹窗/商店/羁绊/滚动断言 0 失败，有头实机观感待试玩确认）。修复所有控制、心灵控制与占领行为（尤里 `YURI`/尤里改 `YURIPR`/精神控制车 `MIND`/心灵控制塔 `YAPSYT`/心灵控制器超武 `YAPPET`/百合子魅惑 `YURIKO`/工程师占领/民房驻军/奴隶解放/运输车乘员与部署收割机 `R3REAPERTURRET`）转属后阵营色不对的问题（`Battle.house_faction()` 统一按当前所属阵营而非目标原始 `faction` 解析房色，彻底修复 1v1 遭遇战/远征/战区/单位测试场/普通战役中敌方心控异阵营单位变错色与回中立误走敌方避让色的问题；全控制入口写入纯视觉 `control_paint` 并在解控时复原，同步修复《时空转移》《时光倒流》《智力游戏》《首脑游戏》多子阵营/分翼紫阶错色与远征亮白增援涂装错位，补齐全部 RA3 3D 模型、部署收割机挂载体与存读档统一刷色；Godot 4.7.2 无头隔离存档通过新增 `mind_control_color_regression` **54/54** 及复测 `yr_campaigns_house_colors` **29/29**、`yr_mind_control_link` **18/18**、`mind_control_audio_regression` **34/34**、`allied_abilities_regression` **240/240** 共 **375/375 项全通过**，有头实机观感待试玩确认）。为驻防基地「单位养成」新增**尤里阵营（全 16 个可建造单位 + 盖特机炮 `YAGGUN`）**并接入**肉鸽「铁潮远征」遭遇尤里解锁门禁**（默认未解锁且全路径拦截尤里升级/技能/天赋与 `YAGGUN` 防御卡，养成页顶部显示带锁提示条引导前往铁潮远征；在远征中进战对阵尤里势力或营救玛尔塔/卡洛/伊莱亚斯等尤里联络员即立即永久解锁、弹出局内提示并写入战报，普通非尤里关卡不误解锁，老存档已营救尤里联络员自动迁移解锁；解锁后单位养成筛选栏实时开放「尤里阵营」，支持全 17 项尤里模型预览、定制火力/装甲升级、W/被动装配与一键自动装配并在新开扩展对局中实机生效，同步补齐尤里工程师 `YENGINEER` 固有 Q 技能显示与后台 GM 快捷解锁按钮；Godot 4.7.2 无头隔离存档通过新增 `yuri_refit_unlock_regression` **91/91** 及复测 `expedition_yuri_opponent_regression` **79/79**、`refit_skin_regression` **148/148**、`progression_bookmarks_regression` **16/16** 均 0 失败，有头实机界面排版待试玩确认）。将单机 SLG 模式 **「战区指挥」永久解锁开放**（移除默认锁定门禁与后台 GM 开关限制，主菜单「战区指挥」卡片直接可用并默认启用地图水印与悬停流光，点击即入战区大地图；后台 GM 控制台与系统状态页同步标明已永久开放并保留快捷进入与资源调试工具；Godot 4.7.2 无头隔离回归通过 `main_menu_ui_regression` **58/58**、`gm_console_layout_regression` **38/38**、`warzone_slg_regression` **166/166** 与 `warzone_v4_grand_war_regression` **62/62** 共 **324/324 项全通过、0 失败、0 报错**，有头实机观感待试玩确认）。将「战区指挥」单机 SLG 调整为 **科技建筑全局覆盖 + 战车工厂 / 兵营 / 造船厂具备各自建造范围**（空指部/雷达、作战实验室、间谍卫星/复制中心全战区任意己方完好节点建成 1 座即全局覆盖，解锁全图高阶兵种、特殊蓝图、高阶防塔、雷达电子战引导与苏军复制中心 75 折；新增第 13 类建筑「造船厂」`GAYARD`/`NAYARD` 及盟军驱逐舰/宙斯盾/航母、苏军潜艇/海蝎/无畏级共 6 种海军舰船，军工改造局同步扩充至 13 类建筑 26 项改装与 34 种单位专属改造；车厂、兵营、船厂各自具备默认 2 跳建造范围并可经科技树升至 3→4 跳、船厂干船坞改造再 +1 跳至 5 跳，海军舰船须处于船厂建造范围内且携船厂/舰队进 RTS 自动切入 `river_delta` 水道图真实下水作战并回写损毁，大地图覆盖网新增「全局科技 + 三厂/MCV 局部建造范围」图例条与合并标注；Godot 4.7.2 无头隔离存档通过全部 **12 套战区专项回归共 581/581 项全通过、0 失败、0 报错**，有头实机水道交战与覆盖网排版待试玩确认）。全面重构升级「英雄列传」TPS/FPS 第一章《炉边的回音》战斗体验与开放战场（告别脆皮一本道与单一弹道：大幅抬升敌军血量梯度并新增 `CLEG` 超时空军团与带独立炮塔的 `FV`/`MTNK`/`MGTK`/`SREF` 四款 VXL 装甲载具；开局核心小队直接配置专业防空步兵 `FLAKT`，重构 `fx_pool.gd` 为全战场敌我步枪/机枪/空中弹幕真实高速飞行曳光弹丸及防空黑烟空爆、磁暴锯齿闪电、光棱双层激光、幻影热能、狙击穿透、坦克重炮弹与破片手雷等专属特效并补正原版音效；为主角新增 `[Shift]` 冲刺耐力与 FOV 拉宽、`[Ctrl]` 减伤滑铲、`[G]` 破甲高爆手雷、`[X]` 战地肾上腺素超载，并实装局内战地补给 `[1~7]` 一键建造哨戒炮/苏联防空炮/磁暴线圈及增援动员兵/防空兵/磁暴兵/犀牛坦克；第一幕扩建为 `92m×92m` 多路高地要塞 5 波含子批次攻势并进驻可摧毁的盟军前进兵营 `GAPILE` 与机枪碉堡 `GAPILL`，第二幕彻底改建为 `76m×100m` 三路开放河谷 4 处遭遇战含西翼兵营与北端战车场 `GAWEAP`，第三幕扩充至 3 波装甲空军与 1,650 HP 海豹队长决战；Godot 4.7.2 无头隔离回归 `chronicles_tps_regression` **179/179 通过、0 失败、stderr 0 字节**，有头实机冲刺/弹道与多波节奏待试玩确认）。全面排查并清理全项目界面文案中多余的「免费」标注（移除「战区指挥」开局战略学说、军工改造局 3 页签、战略指令纯能量消耗及科技/改装说明全部冗余「免费」，将百合子已解锁衣装由「免费」统一为「已解锁」并移除日记「· 免费阅读」、涂装「免费解锁」、远征战后事件「选择 · 免费」及 0 件打折按钮「· 免费」；保留原本有价功能的限次免单额度与原版设定文案；Godot 4.7.2 无头隔离回归通过 `warzone_v4_grand_war_regression` **62/62** 含全界面零「免费」扫描、`yuriko_school_regression` **1,441/1,441**、`paint_bookmarks_regression` **12/12**、`night_skin_purchase_regression` **86/86** 与 `expedition_special_training` 0 失败，有头实机排版待试玩确认）。为「战区指挥」战略科技树、军工改造局等滚动面板补齐**滚动条位置与分页记忆持久化**（接入 `progression_bookmarks.gd` 与 `user://progression_bookmarks.cfg`，科技树 4 分支、军工改造局 3 分页及征兵/建造/情报流/未耗尽 AP 弹窗均独立记忆滚动位置，研究科技或解锁改造刷新 UI 不再弹回顶部，切页、关窗重开及重启游戏均自动恢复原位置与上次分页，底部指挥坞军团/单位横向条同步保持会话滚动位置；Godot 4.7.2 无头隔离回归通过新增 `warzone_scroll_bookmarks_regression` **23/23**、复测 `progression_bookmarks_regression` **16/16** 与 `warzone_v4_grand_war_regression` **62/62**，0 失败，有头实机滚动手感待试玩确认）。将「战区指挥」单机 SLG 升级为 **V4 40 分钟史诗大兵团版本**（单局精炼至 36 回合上限、起手 `$2,100`、单军团编制扩至 `24~30`、总运力基数升至 `32`，新增基地 **×1/×3/×5 批量征兵** 与战前 **相邻/同点友军联合参战**，后期轻松拉出 **50~60 单位**同场进入 RTS 并按 `warzone_legion_id` 分军团精确回写；敌方升级 4 级基地分层——枢纽/兵站/机场/雷达站拥有真实 **敌方前线军营** 含防塔/电厂与波次增援，重装要塞拥有 **敌方副大本营** 含副建造厂/兵营/战车工厂/防塔/双电厂，总司令部为超级大本营，双方全军实战严格按 **前线 / 中坚 / 后排** 三层立体排阵；新增左侧 **6 大战略指令与 Buff**——**超时空转移** 无视距离跃迁并触发前锋切敌后排、**铁幕护盾** 开局 15 秒无敌护盾+生命+25%、**空降伞兵** 直投填线、**战地超频** +2 AP/加速加攻、**间谍断电** 瘫痪敌防塔 25 秒且军营停产、**轨道轰炸** 削血并可夷平军营；新增战局外 **「军工改造局」** 持久化于 `MetaProgress`，涵盖 **3 套开局战略学说**、**全部 12 类建筑 2 选 1 改装（24 方案）** 与 **全部 28 种兵种专属改造特技**；Godot 4.7.2 无头隔离回归通过新增 `warzone_v4_grand_war_regression` **57/57** 及既有 10 套战区回归合计 **11 套 537/537 项全通过、0 失败**，有头实机 50~60 单位大军团手感与 40 分钟长局节奏待试玩确认）。将百合子默认外观改为**动漫脸（3D 独立手记头型 + 全界面 2D 动漫立绘）**，并将**原版头型**改为全程零 UI 提示的隐藏暗线解锁（未解锁前试衣间不显示「头部外观」切页、「原版头型」卡片及任何原版头像 icon 或解锁提示，GM 与高好感均不可绕过；需穿「实验服 · I」在真实胜利对局中重演三项起义时刻暗线条件并读完第一章《门从这边开》静默解锁；解锁后主菜单/驻防基地/CG 收藏「百合子手记」入口、试衣间、「头部外观」切页与「原版头型」卡片逐级亮起红点提示，查看后清除且支持自由切换，婚纱仍固定搭配动漫脸；Godot 4.7.2 无头隔离回归通过 `yuriko_school_regression` **1,441/1,441**、`yuriko_bonds_regression` **522/522**、`main_menu_ui_regression` **58/58** 及 `cg_collection` **27/27 + 73/73**，均 0 失败，有头实机头像裁切与红点观感待试玩确认）。为「肉鸽远征」新增 **未来科技公司（FutureTech）10 周目碎片暗线剧情《白幕协议》**（4 位原创 `256×256` 写实露脸 NPC 范德梅尔／克拉拉／科斯特博士／范·霍文，在战场雷达冷银白扫频框中露脸插播反常台词并支持多角色同段切脸；10 份加密残片严格遵循 **1–3 周目极稀疏、第 10 周目才能收齐** 的递增节奏——前 3 周目上限仅 `1/1/2` 且第 2 周目仅留稀疏闪现，第 4–9 周目裂痕扩大至 `9/10`，第 10 周目截获《白幕协议 · 零号密钥》后彻底揭露亮白色三阵营混编增援 `#f4f8ff`、30 关西格玛时序重置塔与 13 位联络人记忆残影的完整真相；全链路打通战场银白中继器截获、检查点续传、仅胜利落盘 `MetaProgress.futuretech_archive`、营地破译卡与 10/10 终极真相四方证词卡，以及「支线百科」第 4 分页永久归档；Godot 4.7.2 无头隔离存档通过新增专项 `expedition_futuretech_story_regression` **112/112 通过、退出码 0、stderr 0 字节**，复测周目信件/战场支线/战报回归与 `launch_game.ps1 -PrepareOnly` 6/6+4/4 全绿，有头实机雷达露脸与营地/百科排版观感待试玩确认）。优化「战区指挥」SLG 生产与建造范围规则——**MCV 范围内即可建厂/布防/建矿场/造兵、MCV 也可直接造军队与组建新军团、战车工厂与兵营覆盖范围内任意己方安全节点均可直接招募对应兵种，且全链路支持点击科技树升级生产范围**（MCV 默认 1 跳、车厂/兵营默认 2 跳，科技树「远程生产中继 I」「前沿基地集群」可分别升至 MCV 2→3 跳与车厂/兵营 3→4 跳；底部 MCV 指挥坞新增「招募军队」与「科技树升级范围」按钮，节点悬浮快捷栏、招募/建造/布防浮窗均可一键直达军工科技树；Godot 4.7.2 无头隔离回归通过 `warzone_mcv_wf_rules_regression` **61/61**、`warzone_tech_march_recruit_regression` **52/52**、`warzone_defense_map_placement_regression` **30/30**、`warzone_no_ap_alert_regression` **20/20**、`warzone_drag_and_dock_anim_regression` **19/19**，0 失败，有头实机排版观感待试玩确认）。将战场竖直电量条由战术地图左侧移至指令甲板建造单位区左侧（宽 `12px`、贯穿建造页签下方全高，对齐《红色警戒2：尤里的复仇》原版侧栏布局，并支持悬停查看耗电/供电与余量/低电提示，战术地图同步恢复对称全宽；Godot 4.7.2 无头隔离回归通过新增 `power_bar_sidebar_regression` **246/246** 与 `hud_faction_skin_regression` **18/18**，0 失败，stderr 为空，有头实机观感待试玩确认）。修复盖特坦克（`YTNK`）炮塔不会转动及炮管旋转姿态失效的问题（`RA2Art._load()` 为 VXL 素材默认写入 `"count": 0`，导致 `hollywood_turret_pose.gd` `frame()` 将总帧数误算为 `1` 并恒返回第 `0` 帧；现改为按 `facings * poses` 计算，同步恢复盖特坦克 32 朝向×2 姿态炮塔/阴影/炮口、狂风坦克 `LTNK` 炮口及坦克碉堡 `NATBNK` 驻车炮塔朝向；Godot 4.7.2 无头隔离回归通过新增 `ytnk_turret_rotation_regression` **89/89** 0 失败 stderr 为空、`hollywood_unit_states` `YTNK`/`LTNK` 炮口断言转绿及 `yuri_skirmish` 全通过，有头实机观感待试玩确认）。清理「英雄列传」大厅、3D 后花园、TPS 战斗与主菜单一键领取/布防/自动装配/百合子召唤按钮中全部冗余的「（免费）」与「免费」操作说明（保留每日免费单抽及肉鸽免费刷新/补员/强化等原本有价的机制说明；Godot 4.7.2 无头隔离回归 `chronicles_tps_regression` **165/165 通过**含全树零「免费」扫描、`main_menu_ui_regression` **58/58 通过**，0 失败，stderr 为空）。将战场默认 1 倍速由《红色警戒2：尤里的复仇》速度 3 档（20 规则刻/秒）调回速度 4 档（30 规则刻/秒，`BattleClock.NORMAL_TICKS_PER_SECOND = 30.0`），可选倍速仍在此基础上相乘，存储基准、15 Hz 物理上限、零售移速档案、生产倍率与存档结构不变（10 格直行美国大兵/动员兵约 8.33 秒、灰熊约 3.10 秒，单厂发电厂约 4.2 秒、战车工厂约 10.5 秒；Godot 4.7.2 无头隔离回归 7 套共 1,569/1,569 项全通过、主进程退出码 0、stderr 0 字节，有头实机手感与速度 4 基准下的全画质性能待复测）。升级「英雄列传」射击模式（TPS/FPS）为 **高难度通关自动解锁并补发未领低难度首通奖励**，并将炉火第一章《炉边的回音》扩充为 **约 5 分钟三幕三张独立 3D 地图的移动推进切图剧情战役**（新档直通最高难度「绝境」同步解锁标准/精锐并一次性领取三档合计 `+10,680 军需券 / +356 战略核心`，已通标准后直通绝境精准补发精锐+绝境 `+8,280 / +276` 且绝不重复发奖，大厅预览条与结算浮窗实时明示；第一章由单图守波升级为三幕动态切图——① 雪夜前哨电台守卫三波后跑至北口撤离光柱触发黑屏剧情转场切图 → ② 冰封补给谷 `36m×96m` 纵深暴风雪峡谷公路，3 名战友随炉火跟进推进、依次触发 3 处伏击迎战原生红警 `SNIPE` 狙击手与 `GHOST` 海豹突击队并爆破北端路障二次切图 → ③ 冻河渡口桥头堡黎明决战，汇合己方起义 3D 天启/磁暴救援车队迎战压轴 **Boss「海豹先遣队长」（带顶部 Boss 血条）** 并集齐三幕共 3 件列传物件；Godot 4.7.2 无头隔离回归 `chronicles_tps_regression` **163/163 通过，0 失败，退出码 0，stderr 为空**，有头 5 分钟游玩节奏与光影观感待试玩确认）。为「战区指挥」SLG 矿区节点新增**MCV 附近直接建造矿场额外加矿**玩法（己方占领、补给连通且位于总指挥部或已展开 MCV 基地附近默认 1 跳内的富矿区 `mine` 或荒野矿脉 `wild_mine` 均可直接建造最多 2 座矿区矿场，科技树可扩展范围至 2~3 跳、无需 MCV 必须踩在矿区正上方，超距或附近仅有未展开 MCV 时精确拦截提示；造价 `$320` 且受科技树建筑折扣，富矿每座 `+$180/回`、荒野矿脉 `+$220/回` 额外加矿，断供停产、失守清零，与基地采矿车收益叠加且同享精炼器/工业厂 `+30%` 加成、MCV 打包离开仍保留原地运转；3D 沙盘同步立起盟/苏精炼厂模型与金色矿脉光环、2D 标牌显示 `矿场x/2(+$Y)` 与 `可建矿场` 引导，顶栏与回合结算日志明细呈现；防守战与实景布防编辑器 1:1 真实投影对应数量矿场且绝不白送免费矿车，战后按存活精准回写损毁；Godot 4.7.2 无头隔离存档通过新增 `warzone_mine_refinery_regression` 44/44、复测 `warzone_defense_map_placement_regression` 30/30 及 `launch_game.ps1 -PrepareOnly` 6/6+4/4 全绿零报错，有头实机 3D 观感与长局经济节奏待试玩确认）。为「战区指挥」SLG 补齐「未耗尽 AP」常驻呼吸提醒与点击结束回合防误点确认（`Warzone.ready_actor_breakdown()` 扩展返回剩余总 AP 与未耗尽 AP 单位明细；本回合只要仍有军团或机动 MCV 未耗尽 AP，右下角即常驻翡翠绿呼吸外发光提示条 `尚有 N 支未耗尽 AP（余 X 点）· 点此/Tab` 并联动「下一可动」按钮柔和呼吸，点击直接定位切换；尚有未耗尽 AP 时点击「结束回合」不再静默跳过，改为弹出 `UnspentApConfirmModal` 逐项列出剩余单位与「定位操作」按钮，支持一键切回操作或确认「仍要结束回合」，全军 AP 耗尽时仍直接无弹窗推进；Godot 4.7.2 无头隔离回归通过 `warzone_no_ap_alert_regression` 20/20 项 0 失败 0 报错及 `launch_game.ps1 -PrepareOnly` 6/6+4/4 全通过，有头实机观感待试玩确认）。将「英雄列传」射击模式（TPS/FPS）货币结算调整为 **每个难度仅发放首次通关奖励**（取消每波即时发币、同难度重复通关刷取与失败保底货币，保留波次击退回血/修电台/补弹/热汤战地整备；在 `catalog.gd` 与 `progress.gd` 按标准/精锐/绝境三档难度独立记录首通并兼容旧存档，炉火第一章首通奖励分别为标准 `+2,400 军需券 / +80 战略核心`、精锐 `+3,480 / +116`、绝境 `+4,800 / +160`，大厅难度按钮与结算浮窗清晰标示各难度首通领取状态；同步补回 `meta_progress.gd` 中后花园产出与挂机上限联动；Godot 4.7.2 无头隔离回归 `chronicles_tps_regression` **145/145 通过** 与 `main_menu_ui_regression` **58/58 通过**，0 失败，stderr 为空，有头窗口排版观感待试玩确认）。修复 3D「后花园」按钮中文全部丢失的问题（移除 `garden_screen.gd` `_make_pill_btn()` 中的 `b.clip_text = true`，解决 Godot 4 下开启 `clip_text` 导致顶栏、视角栏与规则按钮最小宽度忽略文本而坍缩为 `20px` 空框的问题，并在 `chronicles_tps_regression.gd` 补齐全按钮文本宽度防裁切断言；Godot 4.7.2 无头隔离实测 `1280×720` 与 `1600×900` 下全部 15/15 按钮中文完整容纳且各悬浮栏零溢出，有头实机观感待试玩确认）。为「战区指挥」单机 SLG 的 RTS 战场全员敌方单位与敌方目标建筑接入**战役同款红色菱形标记**（在 `battle.gd` 为战区模式启用位于迷雾之上的 `CampaignObjectiveCanvas` 每帧跟随重绘，并在 `campaign_objective_marks.gd` 新增 `warzone_enemies()` 为场上每个存活敌方单位标示 `Color.TOMATO` 红菱形「消灭XXX」、为存活敌方建筑标示「摧毁XXX」且总司令部注明「（总司令部）」，自动遵循 `<= 3` 常显文字/多敌悬停显示防遮挡与击杀即时消退；小地图同步呈现全部红菱形并移除 `battle_runtime.gd` 旧单点红标消除重影，保留绿色撤离区与蓝色我方指挥所，非战区普通遭遇战保持隔离；Godot 4.7.2 无头隔离存档通过新增 `warzone_enemy_marks_regression` 20/20、复测 `warzone_enemy_army_only_regression` 21/21 与 `launch_game.ps1 -PrepareOnly` 6/6+4/4 全绿零报错，有头实机多敌红标观感待试玩确认）。补齐并深化「战区指挥」SLG 后期特殊特色蓝图寻宝、科技解锁距离范围可视化、遭遇战全 12 座陆地建筑带入 RTS 及提前防御站位/突发防守关卡闭环（`MAX_FACILITY_SLOTS` 扩至 12，补齐盟军间谍卫星 `GASPYSAT`/超时空传送仪 `GACSPH` 与苏军复制中心 `NACLON`/铁幕装置 `NAIRON` 并全量投影进 RTS 与战损回写，苏军防御补齐 `NAPSIS` 心灵探测器实现盟/苏 6+6 完整对齐；大地图顶栏新增「科技覆盖网」一键高亮兵营/重工/雷达/作战实验室/超武辐射跳数圈与超距拦截；已探索遗迹/未来金库标牌加注 `📜蓝图`，招募页特殊蓝图切页新增已探索蓝图点一键飞镜寻宝线索栏；无主力驻守的预布防节点遭突袭触发「突发阵地坚守战」并在战前简报醒目列出全部就绪防御工事，进战按 5 扇区或实景坐标原位落地并自动配野战电厂、战后精确回写损毁；Godot 4.7.2 无头隔离存档通过新增 `warzone_tech_buildings_defense_regression` 41/41 项 0 失败 0 报错及 `launch_game.ps1 -PrepareOnly` 6/6+4/4 全通过，有头实机科技覆盖网与全建筑排布观感待试玩确认）。为「战区指挥」单机 SLG 实装 **40 节点永久战略科技树**、**基地出厂行军招募**与**跨格单纯安全行军**（4 大分支 × 10 = 40 项真实生效科技持久化于 `MetaProgress.warzone_techs`，严格遵循 20 项数值型消耗军需券 `credits`、20 项性质型消耗战略点 `cores`，顶栏一键打开 4 分支树状面板；招募不再凭空空降前线军团，必须由己方基地生产出厂并在基地集结为「基地增援纵队」沿路行军、抵达同点后 0 AP 一键「汇合整编」并入主力；军团与 MCV 沿安全通路单纯行军默认单次 1 AP 可跨 **2 格**，进攻敌军仍须抵近相邻 1 格，科技树可将单纯行军扩展至主力 3~4 格、基地增援最高 5 格，3D 沙盘与拖拽同步支持多段高亮路径与磁吸；同步修复战区 RTS 单位攻击/移速加成写入 `_base_atk`/`_base_speed` 防被每帧刷新覆写；Godot 4.7.2 无头隔离存档通过新增 `warzone_tech_march_recruit_regression` 52/52、复测 `warzone_enemy_army_only_regression` 21/21 及 `launch_game.ps1 -PrepareOnly` 6/6+4/4 全通过零报错，有头实机科技树排版与多格行军观感待试玩确认）。为「战区指挥」SLG 新增「直接进入真实 RTS 地图自由放置防御工事」实景布防模式（己方节点环形快捷栏新增 `进图布防 (x/10)` 直达按钮，防御弹窗顶部同步提供「进入地图自由放置」入口；进图直接加载该节点真实 `rts_map` 地图与已有基地建筑参照、自动免费迁移旧 5 扇区快捷防塔，并标注红色敌军集结禁建区与动态主攻方向箭头；支持真实红警建筑幽灵、绿/红占地格与真实武器射程预览圈、左键连续放置、4 段围墙阵 `R` 键 4 方向旋转拦路与 `X` 拆除模式——本次进图新建拆除 100% 全额退款、历史防御回收 70%，实战防守按玩家手摆坐标 `0.00 px` 精准原位落地并自动配野战电厂、战损按 `uid` 精确回写且 3D 沙盘同步呈现；同步修复 `manager.gd` 3 处类型推断解析错误；Godot 4.7.2 无头隔离存档通过新增 `warzone_defense_map_placement_regression` 30/30 项 0 失败 0 报错及 `launch_game.ps1 -PrepareOnly` 6/6+4/4 全绿，有头实机布防观感与排版待试玩确认）。优化「战区指挥」SLG 拖动单位行军反馈并启用底部指挥坞全员实时动态模型（悬停与左键按住瞬间立即显示抓取扩散波纹、四向拖动箭头与双行按住拖动提示卡；拖动阈值降至 `4 px`、磁吸扩至 `82 px`，拖行中绘制立体二次贝塞尔流光弧线、流动光珠、跟随光标/吸附落点的真实红警单位幽灵模型与 3D 落点发光环，松手后播放行军流光尾迹；底部左侧全部部队/MCV 卡、中间全员单位卡及设施建筑卡一律默认动态——VXL 载具/MCV `4.8 秒/圈` 流畅 360° 旋转并支持悬停加速、SHP 步兵 `8 FPS` 原版行走/悬停循环且稳包围盒防抖、建筑卡叠加原版 `activeanim` 工作帧动画；Godot 4.7.2 无头隔离存档通过专项 `warzone_drag_and_dock_anim_regression` 19/19 项 0 失败 0 报错，有头实机观感待试玩确认）。为「战区指挥」SLG 补齐「点击单位或节点即刻高亮可行走道路」的 3D/2D/清单联动指引（在 `map_3d_stage.gd` 新增独立 `_road_highlight_root` 发光道床/双轨铁路与沿路流动 3D 光粒，点击或按下拖拽零重建即时响应；在 `map_canvas.gd` 统一 `_compute_road_preview()` 覆盖可动军团、机动 MCV、0 AP 部队及任意已探己方/敌方/空节点，以 2D 发光流动方向箭头、路段中点标牌、视野外边缘方向胶囊清晰区分「可通行 / 铁路通行 / 可探索 / 可夺野 / 可进攻 / 强渡夺桥」及「断桥 / MCV禁入」阻断路且严格不泄露黑雾地名与隐藏敌军，并在 `screen.gd` 节点快捷栏顶部同步列出可行道路清单；Godot 4.7.2 无头隔离回归专项 18/18 项全通过、退出码 0、stderr 为空，且 `launch_game.ps1 -PrepareOnly` 6/6+4/4 全绿，有头实机发光流动观感待试玩确认）。优化并修复「战区指挥」SLG 没行动点（AP）时的右下角闪烁提醒（修正 `Warzone.ready_actor_count()` 排除已展开的 MCV 前线基地，彻底解决展开基地后右下角永不闪烁的问题；新增 `ready_actor_breakdown()` 并在右下角「结束回合」按钮正上方挂载独立可点击外发光闪烁提醒卡，按全军无行动 / 军团已无行动仅剩机动 MCV / 当前部队无 AP 尚有其他可动单位三档自动触发对应强度的脉冲闪烁，重复操作无 AP 单位时立即切入 3.2 秒急促高亮快闪，点击提醒条可直接结束回合或切下一可动部队，切至有 AP 部队或新回合自动熄灭；Godot 4.7.2 无头隔离存档通过专项 `warzone_no_ap_alert_regression` 14/14 项 0 失败 0 报错，有头实机闪烁观感待试玩确认）。修复「战区指挥」SLG 敌方只有军队时进入 RTS 战场仍默认刷出敌方兵营、建造厂、战车厂、精炼厂与防塔的问题（新增 `Rules.enemy_battle_mode()` 与 `WarzoneBattleRuntime._setup_enemy_projection()`：普通敌方据点驻军、野区、未来公司军团及敌方来袭防守战/撤离战均按 `army_only` 清空全部敌方建筑、敌方资金归零并停用 `SkirmishAI` 建厂爆兵；敌方重装要塞仅部署 2 座前沿防塔与 1 座电厂、绝不生成兵营与生产建筑；仅敌方总司令部 `east_hq` 保留完整基地；同步修正无指挥部不误判速胜、轻量野战迎敌及战前简报/HUD/小地图提示；Godot 4.7.2 无头隔离存档通过新增 `warzone_enemy_army_only_regression` 21/21 项 0 失败 0 报错，有头实机交火手感待试玩确认）。修复「战区指挥」自动战斗演播面板飞向屏幕左上角仅露出右下角的问题（`AutoBattleOverlay` 在 `add_child` 后才调用 `set_anchors_preset(PRESET_FULL_RECT)` 未清零 offsets 导致根节点坍缩为 `0×0`；已改为进树前后均使用 `set_anchors_and_offsets_preset(PRESET_FULL_RECT)` 并改用 `CenterContainer` 精准居中 `780×476` 主面板及画布裁剪，Godot 4.7.2 无头隔离实测 17/17 通过、`1600×900` 下主面板居中误差 `0.00 px`，有头窗口动画观感待试玩确认）。为「每日免费单抽」补齐三层红点提醒与跨日自动刷新（新增 `Upgrade.daily_free_draw()` 只读判定，在主菜单「技能抽卡」入口、驻防基地顶部「技能抽卡」页签及抽卡页「每日免费单抽」按钮同步显示红点与悬停说明，`pool_tab` 与技能升级/传说碎片解锁提示自动合并；抽完当日免费单抽后三处红点即时同步熄灭，跨零点在主菜单或驻防基地任意页签自动重新点亮；Godot 4.7.2 无头隔离回归通过新增 `daily_free_draw_dot_regression` 23/23 项 0 失败 0 报错，有头实机红点视觉观感待试玩确认）。按「双栏战略台 + 去 Icon 化极简 SVG + 悬停流光动效」整体重构主菜单 UI（新建 `scripts/ui/menu_svg.gd` 与 `hud_main_menu.gd` 三段式宽屏布局，彻底告别技能卡彩色方框小图标堆砌与撞图标问题，将前景图标从 25+ 精简至品牌盾星/军需券·战略核心·钻石三货币/读档/设置极简细线 SVG，左栏 6 大作战模式改用战术番号 + 左侧主题色条 + 右下角 10% 线性水印 SVG + 读档通栏，右栏 8 项养成与 3 项档案改用纯文字卡片网格 + 微状态点，待领挂机收益与阵营色快选收拢至顶栏、设置/后台/退出收拢至底栏，并为全部可用卡片与按钮接入 GL Compatibility 兼容的悬停流光 Shader——移入斜向金属扫光 + 圆角边框绕框能量微光 + 水印/色条平滑提亮；鼠标悬停「百合子手记」弹出懒加载的起义时刻 3D 百合子小模型浮窗（自动同步当前衣装与头型、带灵能光环底座与动态旋转、移出自动停渲），主界面底部新增「前线检阅」随机单位动态巡逻带（每次随机混编 8 个真实单位并按可拥有涂装目录随机穿戴整套皮肤、3D 顶/翼/尾饰品与武器特效，实时跟随阵营色缓缓巡逻，支持悬停查看名称与外观、左键点击直接释放对应带皮肤的真实武器攻击特效与一键「换一批」），驻防基地卡片挂机提示改为按累计阈值分层亮起（少量收益不亮零打扰、≥35% 上限或 ≥2h 亮绿色「可领取」、≥90% 亮暖金「收益已满」），点击该徽标或顶栏「一键领取（免费）」胶囊即可直接在主界面免费领取挂机收益并实时刷新钱包数字；Godot 4.7.2 无头隔离回归通过专项 `main_menu_ui_regression` 58/58 项 0 失败 0 报错及各主菜单入口集成检查，有头实机流光、3D 浮窗、饰品巡逻与攻击特效观感待试玩确认）。为遭遇战 AI 补齐按《尤里的复仇》原版 `ProtectWithWall` 规则运行的三阵营围墙建造逻辑（盟军 `GAWALL` / 苏联 `NAWALL` / 尤里 `GAFWLL`，普通及以上难度自精炼厂、战车厂与兵营齐备且防空/炮塔配额满足后，经真实防御队列与预算余量按「超武 → 作战实验室 → 建造厂」优先级修建并支持分段锚点安全自动连墙、逐段扣费、避让工厂/矿场出入口通道、近敌暂缓与战损缺口补修，同步覆盖单 AI 与多房 `HouseAI` 及存读档；修复凶残3 尤里错刷盟军 `GAWALL` 与围墙计入 `owned.size()` 撑爆防御/防空/矿场配额的问题；Godot 4.7.2 无头隔离回归通过新增 `ai_wall_builder_regression` 41/41 及 `brutal_three` 104/104、`ai_wall_clearance` 104/104、`ai_base_access` 52/52、`wall` 1424/1424、`retail_skirmish` 30/30 共 1,755/1,755 项 0 失败 0 报错，有头长局攻防手感待试玩确认）。新增可扩展的独立第三人称越肩射击（TPS）模式「英雄列传」与配套新功能 **「后花园」**，首发 **苏联英雄「炉火」（`E2`）第一章《炉边的回音》试玩版**（主菜单直达「英雄列传」与「后花园」，每名英雄列传需 **10,000 钻石** 购买解锁并预留守望者／谭雅／鲍里斯等后续槽位；列传内 4 轨养成消耗 **军需券 + 战略核心** 且真实强化实战与花园产出，通关与参战结算亦赚取 **军需券与战略核心**；3D 雪夜前哨关卡 × 360° 八方向原生红警像素敌军 `E1`/`DOG`/`GGI`/`JUMPJET` 与 3 名 `E2` 战友，实装铁潮原版炉火英雄外观（`E2` 8 方向精灵 + 双排气炉匣 + 铜钢护肩 + 卧倒金鳞战甲）越肩射击、`Q/C` 金鳞战垒破盾冲击波、被动龙卫截空双 `HTK` 防空、锅盖近战与 3 件列传收集，全面接入 **21 套整套原版《红警3：起义时刻》3D 建筑/载具/设施/补给箱与环境模型（网格与原装绑定贴图一体，彻底停止拆用起义散装贴纸去贴方块）**，并补齐四重回血（`[H]` 随身热汤 / 掉落起义 3D 红十字医疗箱 / 篝火暖身与脱战缓回 / 5 杀老兵与 14 杀三星精英自回血）、右上角红警圆形战术雷达及标准/精锐/绝境（×1.0/×1.45/×2.0 收益）三档难度；购买解锁列传即可立即免费安排英雄入驻原生 3D「后花园」（已扩建至 **48m×48m 超大庄园** 并预留宽阔的东南 **重装坦克演武停放坪**，含 `SubViewport + Camera3D` 半切面 3D 温馨小房间与完整小厨房、错缝青石步石/睡莲小池塘木桥/菜畦/篝火/花坛/凉亭/柴火垛/晾衣架与原版炉火英雄模型，并新增 **4 座可用钻石购买且永久叠加全园产出（最高 +57%）的独立 3D 场景**：**地下装甲车库** 3,000 钻 `+12%`、**战略司令室** 4,000 钻 `+15%`、**实弹靶场** 3,500 钻 `+12%`、**冰港停机坪** 5,000 钻 `+18%`，支持无缝热切换与专属随机行为、360° 自由旋转缩放与点击单位近景 3D 单独跟随观察）并实时将每小时 **军需券 + 战略核心** 加成并入 `MetaProgress.hourly_rate()`；打通列传更享专属三重凯旋特权（后花园每小时产出升至 **×1.50**、S 级或全收集升至 **×1.75**，全基地离线挂机存储上限永久 **`+2 小时`**，并在 3D 庭院永久点亮 **红星凯旋纪念碑** 与庆功彩蛋行为）；Godot 4.7.2 无头隔离回归 `chronicles_tps_regression` **136/136 通过**、0 失败、退出码 0、stderr 全空（已根治 3D 炉火炉匣/护肩/卧倒金鳞甲挂件随转身与甩镜头易飞离的问题——通过 `inv_basis` 坐标空间修正、逐帧真实头部像素锚点贴合、先更新相机再更新挂件消除 1 帧滞后及阵亡自动隐藏，TPS 与后花园 360° 实测零飞离；列传 4 轨永久养成已统一为「仅对该英雄本人永久生效，且单位加成在列传 TPS 与常规 RTS 战场完全一致」，严格遵循 `HERO_TRAINING_SCALE=0.25` 与 `skills.json` 档位、绝不加成普通兵或其他英雄、经典 RA2 模式自动屏蔽，并在列传大厅与英雄养成学院双端同步显示；3D 后花园为 100% 全屏 3D 沉浸舞台 + 半透明悬浮玻璃胶囊 HUD + 底部居中 5 场景 Dock + 右侧可一键收起防裁切抽屉，1280×720 与 1600×900 均零溢字零裁切；野战电台已加固至 1200 耐久并支持按 `E` 免费抢修，每波击退即时发奖补给；列传大厅三独立页签 + 左侧树状展开子菜单，TPS 与 5 大后花园场景已整套换入 21 套带原装贴图的原版起义 3D 建筑/载具/道具模型并彻底剥离起义方块贴纸，全员真实身高比例归一化），有头实机观感与挂件贴合待试玩确认）。修复盟军／苏军／尤里三座战车工厂（`GAWEAP`／`NAWEAP`／`YAWEAP`）生产单位不从正门出来的问题（在 `ProductionExit.PORTS` 补齐苏军 `NAWEAP` 与尤里 `YAWEAP` 正门门洞、斜坡及屋顶舱口标定并扩展三厂屋顶升空深度排序，彻底告别两厂走 legacy 径向兜底从侧壁/底角刷车；为三座车厂接入真正的正门门洞直线驶出机制与 `DoorOverlay` 前景门框层，地面载具从黑门洞内侧生成并夹在门底斜坡 `_1` 与拱门顶棚 `_2` 之间沿斜坡笔直开出再赴集结点，前车尚在门洞时暂缓放行下一辆且大门保持开启；Godot 4.7.2 无头隔离回归通过 `production_origin_regression` 352/352、`building_exit_regression` 70/70、`skirmish_traffic_regression` 12/12、`ai_base_access_regression` 52/52 与 `legacy_exit_witness_regression` 15/15 共 501/501 项 0 失败，有头窗口开门遮挡与连出观感待试玩确认）。肉鸽远征新增「尤里」敌方对手（全 30 关路线按美/苏/尤三阵营均衡轮换且同关双路线不重复，第 15 关「异能危机」与第 30 关「终极战区」主对手为尤里，多线 2–3 敌战区依次组合独立三阵营基地并在营地路线卡完整展示；补齐尤里「雷达突袭」`NAPSIS`、第 20 关 `LTNK` 机动指挥车、26–30 关尤里后期守卫及「借敌之手」「失真的呼救」尤里支线敌军；禁止 `YURI`/`YURIPR`/`MIND` 心控远征任务 NPC/车队/防线指挥所，胜利结算自动解放被临时心控的己方军团与英雄、精确追踪被控阵亡及心灵控制器永久控心英雄标伤，并将尤里 AI 超武门槛与盟苏统一对齐至 `difficulty >= 2`；Godot 4.7.2 无头隔离回归通过专项 `expedition_yuri_opponent_regression` 79/79 及 `expedition_mixed_wave` 32/32、`expedition_defense` 44/44、`expedition_pool_research` 241/241、`yuri_buildings_and_contacts` 211/211、`yuri_skirmish` 与 `launch_game.ps1 -PrepareOnly`，有头长局对战手感待试玩确认）。将肉鸽远征敌人增援改造为盟军／苏军／尤里三阵营混合编制并按域分流三路入场且统一采用《红警3：起义时刻》未来科技风格的**亮白色（`#f4f8ff`）涂装**（1–30 关常规增援、坚守波次、护送侵袭、精英战术附加兵与战前情报预览全部混编盟/苏/尤三阵营，告别纯苏联增援；地面步兵与载具统一由 `PDPLANE` 运输机伞降空投，扩展载具着陆净空、落地自动进攻、中途存读档续降并禁止伞降中的幻影坦克伪装成树；免机场飞行单位 `JUMPJET`/`SCHP`/`ZEP`/`DISK` 从敌侧地图边缘编队飞入；海图海军单位 `DEST`/`HYD`/`CARRIER`/`DRED`/`BSUB` 通过超时空传送直接切入主通航水域，内陆无水域时自动回退为同阵营地面伞降；增援运输机、降落伞、陆/空/海增援、护送侵袭兵、派生舰载机/导弹及小地图圆点均呈未来科技亮白色以区别于常规敌军，被心控即切玩家色、释放复白且存读档保留；Godot 4.7.2 无头隔离回归通过新增 `expedition_mixed_wave_regression` 36/36 及 `expedition_defense_regression` 44/44、`expedition_elite_persistence_regression` 22/22、`expedition_pool_research` 241/241、`american_paradrop_regression` 32/32、`expedition_convoy_cases` 56/56 共 431/431 项 0 失败，有头实机亮白色涂装与三路入场观感待试玩确认）。为肉鸽远征路线卡「战场情报」的绿色敌军模型预览接入实时动画（VXL 载具/舰船/空军以 4.8 秒/圈做 360° 全息展示台旋转并同步炮塔与多姿态旋翼，SHP 步兵、恐怖机器人与火箭飞行兵以 8 FPS 在前右 3/4 朝向循环播放原版行走／悬停动画，按全周期合并包围盒防缩放抖动并仅在可见且切帧时重绘；Godot 4.7.2 无头隔离回归通过 `expedition_pool_research` 241/241 0 失败，有头实机动态观感待试玩确认）。修复单位护盾受击反馈未覆盖全部护盾来源的问题（`Unit.receive_hit` 统一汇总全部 20 种单位有限耐久护盾的实际吸收总量，涵盖远征/重装/炉火/折光/废铁/模块/余光/隔舱/耐压/护航/余波/电台/游隼/突击队/雷铸与车队救援护盾；完全吸收时己方飘青色 `护盾 -X`、视野内敌方飘青色 `护盾受击`，不再误飘红字 `0` 或触发血条白闪与残影，破盾溢出时统一合并上报护盾与生命扣除并闪血条；Godot 4.7.2 无头隔离回归通过 `shield_catalog_regression` 285/285、`shield_damage_paths_regression` 254/254、`tank_shield_regression` 144/144、`mirror_shield_display_regression` 169/169、`water_relay_regression` 78/78 共 930/930 项 0 失败，有头实机观感待试玩确认）。按「方案 A（《铁潮：MCV 移动战区》）」重构单机 SLG 模式「战区指挥」（仍默认锁定、经后台 GM 控制台按需开启）：拆除旧版右侧 600px 滚动表单与强制锁屏战报页，改为「顶部净收支/事件胶囊/重置视角 HUD + 90% 全屏原生 3D 立体战区沙盘（立体大陆、3D 雪顶山脉、反光河谷、3D 钢架大桥、发光双轨铁路、六边形台座与真实红警建筑/坦克/MCV 高清模型，支持滚轮缩放、中键平移、3D 抛物线拖拽行军、悬停敌点胜率条与避让式节点快捷栏）+ 底部带高清动态单位/建筑模型的横向指挥坞」与 2-AP 实时行动节奏；正式迁入机动基地车（MCV，开局 1 辆、上限 2 辆），展开即建独立多源补给核心并解锁「精炼厂 / 战车厂 / 维修厂（回合末自动免费回血 35%）/ 防御阵地」4 槽前线基地（打包返还 70% 资金），且大地图设施真实投影进 RTS 战场并回写损毁；废除重复扣费补给币，改为单货币军费 + 编制运力上限 + RTS 战前拨款滑块，战后支持空编制槽带出新兵、超编 60% 折现与结余资金 80% 回流；严格执行「没带 MCV 开局无基地车与建筑」与「自己基地自建采矿车（`$220`）方可采矿、RTS 精炼厂不白送矿车」；同步扩容至 **9 倍面积超大世界（228×132 立体大陆 / 160 战略节点 / 9 大战区 / 296 路网 / 60 回合上限，含 72 处可打野爆宝箱的中立野区与未来金库，支持扩编至 6 军团与 4 辆 MCV，配右上角可点击拖拽飞镜的 9× 战略小地图雷达）**，引入随机从野区出没骚扰的 **亮白色「未来公司」三阵营高科技军团**（大地图/自动战斗/RTS 均呈 `#f4f8ff` 亮白涂装，击溃立得高额悬赏），重做 **五维清晰收益体系**（连通领地税 + 铁路贸易红利 + 基地自建采矿车及精炼厂/矿区高额加成 + 野区宝箱与白军悬赏 − 维护费且维修厂光环减半），并打通 **全场景单位/建筑皮肤预览**（底部指挥坞、招募/建造卡、3D 大地图模型与自动战斗演播均实时同步玩家已装备皮肤）；接入**三层战争迷雾**（未探索立体 3D 云海 / 已探索暗雾 / 实时视野）、左键空白处拖拽与 WASD 自由平移及全图俯瞰/聚焦前线镜头，全部 3D 模型升级 `BILLBOARD_ENABLED` 消除俯视压扁，同节点多部队自动按宽距 3D 槽位绕点停泊（带地面归属连线）并对 2D 标牌执行自动碰撞挤开与节点名避让（带细引线与独立点击区），战前指挥简报与全部战区弹窗补齐取消/返回按钮及 `Esc` 快捷键（取消主动进攻/撤离精确返还 1 AP），接入自动战斗实景动画（3D 沙盘炮火联动 + 中央双军红警高清单位 3 轮对射/爆炸/阵亡演播，支持 `Space/Esc` 快进确认）与可移动单位全方位提示（3D 脚底呼吸光环与头顶跳动菱形浮标、选中常驻可达点 `可移动/可进攻` 高亮、视野外边缘可点击飞镜指引与 `Tab` 轮切聚焦），按钮文案清理「免费」统一标注 `(-1 AP)`（Godot 4.7.2 无头隔离回归 `warzone_slg_regression` 121/121 通过、stderr 空，`launch_game.ps1 -PrepareOnly` 6/6+4/4 全通过；有头窗口 9 倍大地图观感、未来公司骚扰、皮肤预览、自动战斗动画与长局平衡待实机确认）。将全仓剩余 7 张高桥遭遇战地图（`yr_amazon`/`yr_bayopigs`/`yr_grinder`/`yr_pacific`/`yr_potomac`/`yr_seaofiso`/`yr_unrepent`，共 21 座高桥，连同好莱坞与丘陵合计全部 9 张高桥图）统一接入 3 车道立体高桥分层系统（底层加载 `*_bridge_ground.png`、高桥独立绘制在 `BRIDGE_DECK` 层并展开对称 3 车道告别 1 格独木桥堵车，跨水高桥平直严丝合缝贴合两岸桥头与 `yr_unrepent` 共用中墩，支持 `yr_seaofiso` 桥下陆军穿行与断桥仅毁桥面保桥下；修复桥下舰船深度错位沉底及 3 车道外侧舰船 `BEHIND` 四箭头被覆写问题，舰船真正压在高桥洞底穿行并透出原版四箭头；无头隔离回归通过 `high_bridge_overpass_regression` 93/93、`bridge_indicator_regression` 24/24、`hills_bridge_layers`、`hollywood --bridge-orders`、`five_mission_parity_regression` 62/62+11/11 与 50 图斜坡审计 0 失败，有头实机 4 图肉眼目测通过，长局实战混战手感待试玩确认）。修复肉鸽远征上关未使用的 RED ALERT 总攻充能会带入下一关的问题（新关开局统一清零、忽略旧档残留充能，胜利与撤离结算不再写入跨关充能，同关检查点读档仍保留本关状态，并同步更新「警戒授权」与总攻按钮说明；Godot 4.7.2 无头隔离回归通过 `expedition_alert_balance` 19/19 与 `expedition_relics_regression` 876/876，零失败零报错，连续两关有头试玩体验待确认）。修复全部 5 关《尤里的复仇》战役（盟军 01/02/07、苏军 01/07）的空降降落伞、心灵信标建造动画及多处阵营色（房色）错误（无损重映射 `PARACH.png` 与 `NAPSYBMK.png` 索引 `16..31` 房色阶为基准盟军蓝 `#57a8ff` 并补齐/重烘 2× 双倍细节页，使各阵营降落伞与建造动画随房色正确着色；修复空降 `PDPLANE` 与伞兵、盟一敌方夺厂工程师与 191 段覆盖围墙、盟二好莱坞全图中立建筑/围墙/平民/未获救三英雄误变红、苏一 `Arabs` 房与 4 处漏刷及盟一/盟七原图房名别名；跨五关统一补齐建筑被毁逃生兵员、基地车展开、中立民房驻军进出与还原、航母 `HORNET` 与无畏 `DMISL` 房号/翼号继承，并将全链路规范沉淀至 `yr-campaign-porting` 迁移技能；Godot 4.7.2 无头隔离回归通过专项 `--house-colors` 27/27、`yr_campaigns_house_colors` 29/29 及盟一/盟二/盟七/苏一既有套件全通过，有头窗口观感待试玩确认）。修复镭射幽浮（`DISK`）吸取电厂／矿场／防御建筑的攻击特效与多机／尤里 AI 卡死问题（导出并接入原版《尤里的复仇》4 帧金黄色向上涌动光环锥 `DISKRAY.SHP` 与 `FloatingDiscStealLoop` 吸取循环音替换旧紫色细激光，支持持续连接与存读档自动重建；修复幽浮按主武器 385 px 误刹停的问题，改为飞抵目标建筑正上方悬停吸取；建立建筑一对一吸取占用与同阵营幽浮目标分摊机制，修复尤里 AI 2–3 台幽浮编队同时挤在同一座建筑且因不扣血干等 180 秒超时的问题，使其自动分散吸取不同建筑并在无剩余可吸建筑时切换主激光输出，同步放行友军空中单位互相飞越防卡阻；无头隔离回归 `disk_blackout_regression` 34/34、`retail_skirmish_regression` 30/30、`yuri_skirmish`、`ai_campaign_regression` 83/83、`ai_base_access_regression` 52/52 及 `launch_game.ps1 -PrepareOnly` 全通过，有头窗口视效与混音待试玩确认）。修复苏军第七关《首脑游戏》AI 疯狂补防御、推进赶不上重建的问题（战役基地节点重建脱离玩家 4× 侧栏生产加速、回归原版 1× 规则节奏并接入简单 0.5× / 普通 0.67× / 困难 1.25× 难度减速，遵循 `AIBuildsWalls=no` 停建西翼 20 段围墙，补齐原图 `0bed4abc` 展开门槛、每房科技前置校验、真实击毁单点冷却与 5 格近身压制不刷工地，为《首脑游戏》三翼敌方接入独立电网使炸毁东翼核电站可真实切断无充能磁暴线圈电力并减速重建，并静默敌方建成刷屏提示；Godot 4.7.2 无头隔离回归通过 `five_mission_parity_regression` 62/62、跨进程冷读 1/1 + 8/8 及 `head_games` 4 组专项，实机推进手感待试玩确认）。重绘并区分主菜单「战役」与「遭遇战」按钮图标（移除原先共用青色旗帜 `banner` 的设计，「战役」改为天青蓝绶带五角星勋章 `campaign`、「遭遇战」改为绯红交叉双剑 `skirmish`，与同排指南针及战区锁/地图四色分明；已完成 Godot 4.7.2 无头 1:1/4× 渲染核验与 `campaign_menu_routes` 图标断言及路由回归，有头实机主菜单观感待试玩确认）。详见 [版本日记](docs/CHANGELOG.md#v036--2026-11-30)；[v0.35 完整记录](docs/CHANGELOG.md#v035--2026-11-30)与[v0.34 完整记录](docs/CHANGELOG.md#v034--2026-11-30)仍可查阅。

**v0.35** 移除主菜单与「战区指挥」锁屏中暴露给玩家的“后台 GM 可开启 / 前往后台 GM”提示文案（后台 GM 开关保留供内部调试），重构「后台」首页（默认直达「GM 控制台」）与 `GMConsole` 为「局内战斗 / 单位测试 / 局外与模式」三分页卡片网格布局（后台宽屏自动双栏、战场浮窗单栏并按场景自动切页），清理古老的「跳过倒计时」「热重载 data/」「cards.json 抽卡占位」与失效 `×4/×8` 倍速按钮（修正为真实 `×0.5/×1/×1.5/×2/×3` 并为重置存档类操作增加二次点击确认），补齐局内全图透视（关迷雾且不污染原探索）、超武瞬间就绪、全员满血、本局全生产科技、删除选中单位，以及局外战略点/技能券/皮肤券/技能碎片/天赋点、一键永久科技/远征研究/战役 CG/涂装外观与远征/战区资源辅助（无头隔离回归通过 `gm_console_layout_regression` 38/38、`warzone_slg_regression` 73/73、`gm_hero_contracts_regression` 53/53、`progression_editor_regression` 0 失败、`yuriko_bonds_regression` 零报错及 `launch_game.ps1 -PrepareOnly` 6/6+4/4，有头实机排版观感待确认）。修复战场按 `D` 键（倒退攻击）后无法控制单位的问题（选中基地车、矿车、已部署单位、空军、舰船等不支持倒退攻击的单位按 `D` 不再强行锁入选点模式，并提示当前部署热键默认 `J`；左键选点失败或切换选区自动退出模式、不再劫持框选与点选；多选部队按 `D` 光标不再误显禁止图标 `blocked`，底栏「倒退」按钮同步置灰；无头隔离回归 `reverse_attack_regression` 153/153 与 `command_transition_regression` 136/136 全通过，有头实机操作手感待试玩确认）。修复建筑摧毁后遗留废墟（`LeaveRubble`）出现彩虹花屏噪点及部分建筑废墟缺失的问题（按《尤里的复仇》原版机制，仅将全项目 58 张建筑/电厂图集的第 4 帧废墟改用对应剧场 `iso*.pal` 重烘，逐像素保留主体帧与阴影帧不变，同步重烘全部 55 份 2× `assets/ra2/detail/` 双倍细节页并补齐科技油井 `ubn/des/lun` 剧场废墟；同步修复 `building_rubble.gd` 中 `NEWURBAN → ubn` 剧场映射、`art_id`/`allied_finale_site` 解析及 6 帧无废墟建筑误留完好贴图的问题；全仓库 465 张图集复检 0 残留，无头隔离实机读入存档 3 专项 12/12、油井回归 136/136 及死亡回归全部 8/8 废墟断言通过，有头窗口读档观感待试玩确认）。修复全部 5 关《尤里的复仇》战役（盟军 01/02/07、苏军 01/07）的播片、镜头导览与战中语音/脚本不同步问题（盟军 01 `A01_P01E` 接入金门大桥 → 时光机闪烁 → 西南电厂闪烁/雷达提示 → 回基地四段实时切镜同步，消除同帧镜头闪切与交控后第 9 秒鹞式战机抢镜，移除供电完成误播的 `xa1ev06` 并修复攻打电厂 `xa1ev05` 静音；将全 5 关共 19 段战役 CG 统一纳入静音/EVA 抑制组、倍速抵消与战中折叠雷达兜底，解决 `S07_P02E`/`S08_F00E`/`A08_F00E` 倍速跑飞与背景音乐打架；盟军 01/07 专有语音统一接入 `Ra2Sfx` 同帧防叠音与串行队列，苏军 01 `S01_P01E` 补齐时光机 → 恶魔岛 → 登陆滩头三段切镜同步；无头隔离回归通过全 5 关 `yr_opening_live`、`allied_first_playable` 主线 85/85 与供电 39/39、`time_shift --media`、`allied_finale_playable` 105/105 与 `--branches` 77/77、`head_games` 播片及 `cg_collection` 30/30 + 43/43，有头实机观感与混音待试玩确认）。修复盟军 02《好莱坞梦一场》开场部队回收厂（`YAGRND`）动画与实景演示异常（修正 `YAGRND` 全部 6 剧场 `activeanim` 为单帧静姿彻底消除待机抽搐、将中央旋转核心 `YAGRND_A` 移至顶层并消除三层重叠黑影；`A02_P02E` 播放期间改为真实推进 1 号回收厂排队、居民平滑走入厂内触发 48 帧粉碎动画与火花/`+$100`/音效，不再在厂门外罚站或原地蒸发；播完切入 `cevau54` 介绍尤里复制人时按原图 `091B6F3C` 切镜至 `[133, 79]` 尤里复制人位置；无头隔离回归通过 `yr_opening_live` 自然/跳过、`hollywood_campaign --walk` 32/32、`--opening-only` 与三断点冷读档及 `yuri_buildings_and_contacts_regression` 211/211，有头实机观感与混音待试玩确认）。支持工程师对已探索战争迷雾中的建筑残影直接下达占领／维修指令，且行进中途目标退回已探索迷雾不再取消（悬停、右键、工程师技能 W 与 Shift 排队均支持按上次侦察记忆出发，抵达重新照亮后再核验现场建筑并执行占领／修桥；建筑在迷雾中已被卖毁、已易主己方或被裂缝产生器／间谍重盖黑幕时自动取消，不泄密也不盲占领或误修；无头隔离回归 `fog_engineer_capture_regression` 46/46、`fog_building_memory_regression` 54/54、`fog_rules_regression` 582/582、`engineer_bridge_command_regression` 528/528、`oil_footprint_regression` 136/136 全通过零报错，实机光标手感待试玩确认）。修复战役资金箱（好莱坞/首脑游戏/脑死）与肉鸽远征支线黑匣子缺少碰撞体积感的问题：新增统一实体体积模块 `CrateVolume`，为地面箱子补齐 `StaticBody2D` 物理碰撞核（防非拾取单位穿模且不阻挡寻路）、世界等距随镜头缩放、贴地阴影、接地菱形底座与 `DepthLayers.entity_z` 前后遮挡，拾取统一改为箱体接触半径（22px）+ 单位半径一碰即拾并提前《首脑游戏》/《脑死》至每物理步即时响应，同步补齐原版 `Bonus` 音效、接触波纹脉冲并收束黑匣子地面误导大圈（无头隔离专项 `crate_volume_regression` 17/17、`allied_finale_playable` 105/105 与远征黑匣子全部回归通过，有头实机遮挡与音效手感待试玩确认）。单机 SLG 模式「战区指挥」默认锁定并配备醒目锁定标记，改为通过主菜单「后台 → GM 控制台」顶部的「模式开关（GM）」按需开启或重新锁回（主菜单入口默认显示暖琥珀锁图标、封锁斜纹与右上角骑边「已锁定」挂锁角标并禁用，直接进入战区场景时顶栏同步显示「已锁定」标记、大地图画布覆盖封锁遮罩与居中挂锁水印并受门禁拦截；解锁后自动清除标记并支持从主菜单或后台快捷按钮进入，取消勾选即重新锁回，重启游戏默认恢复锁定；无头隔离回归 `warzone_slg_regression` 73/73 与 `launch_game.ps1 -PrepareOnly` 全通过，有头窗口界面观感待实机确认）。完成已移植 5 关《尤里的复仇》战役（苏军 01/07、盟军 01/02/07）与零售原图的三批对齐补全：对齐五关初始资金与难度资金差、`YAPOWR` 150/300 局部电力隔离、科技与国家权限（ALL07 美国巨炮/禁双英雄/`FreeRadar=no`、SOV07 辐射工兵与禁造规则/城堡 5000 血混凝土护甲/`CAPARS04/06` 1000 血/`YAGRND` 无逃兵/4 架预置 `ORCA`）、SOV01/ALL01 原图局部 INI 数值、ALL07 4 只北极熊 `POLARB`（SHP + 2× 细节页 + 冷读兼容）、ALL07 三段影片逐句中文字幕、SOV01/SOV07/ALL07 原图 `[Smudge]` 地表焦痕、ALL01/ALL02/ALL07 分房独立敌方资金、ALL02/SOV07/ALL07 原图 `NodeCount` 基地自动重建与 `AISlaveMinerNumber=2`，以及普通斜坡高差/坡向通行边规则、载具爬坡视觉俯仰与 2 级高差峭壁直射通视阻断，同步补全 ALL02 `[CIVA]`/`TotalAITeamCap=40`、ALL07 分房 TL11/`[54,0]→[11,11]` 驻防、盟军三关敌方锁定 `YuriCountry`（修复 ALL07 尤里兵营 `YENGINEER` 误拦）、SOV01 播片冷读，并以数学抗奇异重采样核彻底消除 3 张战役图全部 23 组/104 格高差崖壁竖向拉伸纹理，同时将全仓其余 31 张含坡零售遭遇战/远征地图（六大剧场 32,012 坡格 + 道路路缘，42 张 PNG，带桥 11 图逐像素保桥同步升级桥底）一并升级为原版四角高度立体斜坡重投影（全仓 39 零售图 / 54 张 PNG `check_native_terrain.py` 全部 0 告警/0 回归；无头隔离专项 53/53 + 跨进程冷读 + `--bridges-deep` ALL02 全 6 高桥 3 车大编队与 SOV07 低桥双向/水路 11/11、ALL07 全部 4 组冷读含超武与 AI 队列全通、`country_regression` 1597/1597 及重烘后 50 图斜坡审计 0 失败；有头窗口已同机位逐组目测确认 23 组修前/修后拉伸消除、6 剧场实机斜坡/高桥抽检及 7 组新增实机特写，五关人手长局自然通关留待实玩确认）。完成面向重压遭遇战（6 房湖岛约 330 单位/260 建筑）的 7 项战斗底座减量优化（S1–S7，覆盖 `FogOfWar` 迷雾重建 −28.2%、进阶技能每帧派发 −30.8%、`UnitLogistics` 外层短路 −82.6%、`LocalTraffic` 步兵免拥堵查表 −61.9%、炮塔索敌合法性前置 −68.9%、`build_spot_ok` 邻域查表与机场静态锚点缓存；14 组相关无头隔离回归全通过；`v0.35` 速度 3 无头同源背靠背 ABBA 中 1.5× 主压力档两对同向改善——FPS `9.86 → 10.23`、均帧 `101.44 → 97.78 ms`、P95 `142.95 → 140.05 ms`、物理步 `148.5 → 154.5`，1× 档因同机背景负载波动未证跨对稳定提速；双档仍未达全画质 60/30 FPS 目标，未做有头实机验收）。战场世界血条对齐《红色警戒3》绿/黄/红三段血色（`>2/3` 绿、`≤2/3` 黄、`≤1/3` 红，敌方保留白色细描边），战场头顶护盾仅保留青蓝盾条/空心框且不再显示“护盾”“防护中”汉字与头顶护盾数字，百合子灵能倒计时改为紫色纯秒数（如 `5s`），底部选中面板护盾行同步去掉“护盾”汉字前缀仅留青色数字与悬停明细（无头隔离回归 6 组 15,175/15,175 项全通过，实机窗口视觉观感待确认）。战场默认 1 倍速由《红色警戒2：尤里的复仇》速度 4 档（30 规则刻/秒）调回速度 3 档（20 规则刻/秒），可选倍速仍在此基础上相乘，存储基准、15 Hz 物理上限、单位规则、生产倍率与存档结构不变（无头隔离回归 7 套 1,569/1,569 项通过，实机手感与新节奏下全画质性能待复测）。修复肉鸽远征路线卡「战场情报」绿色敌军预览（补全犀牛/天启/磁能/防空履带车独立炮塔并统一前右 3/4 朝向与可见包围盒裁切，单位名与数量单行居中不折行并改用流式网格与 10 级等宽并列，修正坚守战线预览按 `defense_wave` 对齐实战波次，9 级在受精英战术强化单位上加金框「精英」标记且不再误拼黑匣子文案；无头隔离回归 `expedition_pool_research` 204/204、`defense` 35/35、`income` 55/55 通过，实机画面观感待确认）。重调肉鸽远征全部 36 件藏品的稀有度分层与品级抽取权重（全部显式配置 `rarity` 并修复详情页品级前缀缺失，普通 4 / 优质 6 / 稀有 10 / 史诗 7 / 传说 8 / 典藏 1，抽取权重按品级梯度设为 1.00 / 0.85 / 0.65 / 0.40 / 0.15；6 件究极构筑升为传说且保留原商店/首领保底，扩编委任状/联合作战名册/岔路寻珍罗盘升至史诗，桥头调度站/警戒授权/战地接驳令调至史诗，组合与核心专属升至稀有，商店价格与战斗效果不变；无头隔离回归 4 组 1279/1279 项全通过，长局掉率体感待实玩确认）。优化远征营地「预备兵种」编队排版为上下全宽横向多列网格（1600×900 下出战 4 列、预备最多 6 列，窄屏自动折列，避免预备多时一直拉到最下面；无头隔离回归 `expedition_roster_ui_regression` 192/192 通过，实机观感待确认）。隐藏战场单位血条左侧的 Buff 图标（仅保留超时空恢复倒计时，左下角「Buff / 状态」栏与 Buff 实际效果均保留；无头隔离验证 4/4 通过，实机画面观感待试玩确认）。同时，完成全部 111 个尤复单位与 66 座建筑对原版《尤里的复仇》`rulesmd.ini`/`artmd.ini` 的全量一致性收口与遭遇战尤里 AI 实战压测补强（恢复 10 单位自带回血、修补尤里老兵升级与精英武器/雷鸣潜艇 `APSplash2` 与四联发/狂风双发、修正船坞与尤里建筑低电停机及工程师占领/核子反应炉需高科前置/奴隶矿场间谍渗透与 `Parasiteable=no` 免疫恐怖机器人寄生/尤里反伪装与同型免疫、补齐夜鹰对空/谭雅与尤里碾压/磁电 3 格盲区与落水落楼直接摔毁/尤里改建筑心控免疫与震爆不伤友军/生物反应炉进出立即刷新电力/超时空过滤 `Warpable=no`/雷鸣潜艇上浮平滑与海豚 8 格反潜/精英航母大黄蜂 `HornetBombE` 与经验回传/6 尤里单位原生 `OpportunityFire=yes`/尤里拆墙弹头/8 名步兵 IFV 模式及盟苏 53 单位 `55 px/格` 视野，补齐心灵控制塔 6.67 秒抓取冷却、神经突击车 3 格毒气半径、镭射幽浮瘫痪敌方防御塔、心灵控制器按 `DominatorWH` 护甲衰减结算、尤里船坞 `ProductionExit` 及底层 `data/ra2/` 旧表清零；补强遭遇战尤里 AI 的奴隶矿场限额、无武装运输艇上限（普通图 1 艘/海峡岛屿 2 艘）、二厂扩建、低电进反应炉补电、`YENGINEER` 占油井与修桥、心控/磁电均衡选兵、雷鸣潜艇岸轰与基因突变器/心灵控制器集群避友军选点；并修复建筑选中 HUD 即时刷新、底栏军衔即时同步与两栖运输艇满载多圈卸载等 6 组既有基线回归问题；Godot 4.7.2 无头隔离回归 14 组 + 3 场 20 分钟长局尤里压测全绿通过——专项 156/156、长局压测 18/18 及 `logistics`/`carrier_sortie`/`yuri_buildings_and_contacts`/`veterancy`/`soviet_defense`/`country`/`yr_baseline`/`yuri_skirmish`/`allied_abilities`/`chaos_gas`/`elite_weapon`/`spy_infiltration`/`field_commission` 零失败零报错，已归档收官，实机手感、视效与音频混音待试玩确认）。同时，肉鸽远征新增 3 位尤里阵营“好人”联络人（玛尔塔、卡洛、伊莱亚斯，按 16 人全套规格补齐复古风格肖像、病毒狙击手/狂兽人/盖特坦克/磁电坦克跨阵营许可、永久信物与战场指令、口述、再会、周目信与百科，远征常规敌我仍仅盟军/苏俄，新联络人赴约可建友军尤里基地且不产尤里复制人/尤里改），修复战场小地图通讯画面裁切 1:1 头像头顶与下巴的问题（改为居中 100% 完整保留头像并辅以暗化扫描线氛围侧翼，已离屏实机渲染截图核验 3 位新联络人及图集/单图对照），并补全尤里全部 16 座建筑的逻辑、超武与建筑特效、侧栏瞄准预览及 138 页双倍细节页（无头回归 211+1255+1002 项及遭遇战/周目信全通过，长局平衡与实机混音待试玩确认）。

**v0.34** 新增单机 SLG 模式「战区指挥」（虚构大地图《卡斯蒂尔走廊》，12 节点南北双路线、资金与补给双资源、2 支军团、12 回合目标、确认/估计情报、断桥与补给切断、自动结算预估及现有 RTS 攻坚/守桥解围/撤离真实战损回写；无头 56 项全闭环已通过，画面与长局手感待实机确认）。修复好莱坞开场 CG 和伊娃续音重叠、跳过后残留语音，以及交控时集中刷敌；困难专属驻军仍保留；并完成 11 项好莱坞开场与战斗底座减量优化（交控单帧无头由约 200 毫秒压至 98–115 毫秒，困难后窗无头帧率 1× 升至 30–36 FPS、1.5× 升至 28–33 FPS，全画质实机帧率与声画仍待后续验收）。修复《时空转移》读档后恶魔岛的心灵控制器和核子反应炉误用盟军蓝色的问题。战役区域哨兵和遭遇战指定防空哨会追击警戒区内的敌人，敌人越界后放弃追击并返回驻点；玩家原地固守和手动点名不变。主菜单前的启动画面改用《红色警戒 3：起义时刻》原版红色五星图标。修复《时空转移》尤里新兵在海岸追击卡住的问题，旧档读入后会重新选敌。修复苏军第一关《时空转移》矿车出生在不可通行地块的问题；重新读档即可恢复采矿和卸货。支持原版动作的步兵现在会受击卧倒、匍匐和卧射；卧倒不加射速，所受伤害由弹头决定。补齐尤里步兵缺失的老兵与精英装填加成。主菜单与战场设置可分别调整背景音乐和单位声音，背景音乐低档更轻。战场军衔图标移到普攻冷却圈右侧；没有冷却圈时仍留在血条右侧。战场配乐按交火规模切换，小交火先转入紧张配乐，镜头内打成正面战斗再切到阵营战斗曲。鲍里斯的空袭指示线随房色变化，目标建筑按尤复原版规则叠加红色高亮。新增战场加载界面，每次从完整单位图册随机展示一个单位。默认 1 倍速采用《红色警戒2：尤里的复仇》速度 4，单位按尤复基础移速行动，伞兵与超级武器沿用同一规则时钟；尤里的神经突击车开火时会喷出原版红粉色气团，病毒狙击手击杀步兵会留下持续伤害的原版绿色毒雾。单独选中载有步兵的苏联防空履带车后，左键点车身即可让乘员下车。「启动游戏.bat」保留六阶段总进度和累计等待时间，并显示当前子步骤、扫描或导入的文件名，以及最后四项启动检查。舰艇和两栖运输艇被友军持续堵住时可以临时脱困。大规模战斗的性能目标为全画质 1 倍速 60 FPS、1.5 倍速 30 FPS。

**v0.31.50** 百合子礼物每日各自报价，95% 概率加价，5% 概率降价。单价在 350 至 750 战略核心之间，长期均价 500。

**v0.31.49** 百合子剧情的大图与对白头像同步切换。指挥官用玩家名字出场，默认取系统登录名，可在设置中改名。

**v0.31.48** 远征残章集《潮线以外》新增十一篇各有两个选择的故事。普通地面小队带回残章后，可从手记里的「远征残章」阅读，首次读完提升一级好感。

**v0.31.47** 百合子的两套校服分别在第五章和第八章读完后开放。基地可用战略核心购买礼物，各件每天单独定价，均价 500。

**v0.31.46** 百合子手记的对白框加入说话人头像。小满、陈姨和指挥官有各自的面孔，其他配角按路人甲乙丙丁显示，并保留原来的身份称呼。

**v0.31.45** 驻防基地新增百合子的隐藏栏目。远征取得的破碎残章可读三篇私信；玻璃瓶可乐、高中制服和旧电车票可以亲手送给她，礼物会写进后面的对白。

**v0.31.44** 百合子手记主线读完后自动切到日常活动。

**v0.31.43** 百合子手记使用正面日系大头立绘，衣装随获救、复学和日常场景切换。

**v0.31.42** 百合子试衣间支持顺着鼠标拖动方向旋转，与左右转按钮一致。

**v0.31.41** 百合子的战场台词逐句播放。连续下令时，她说完当前一句后再回应最新指令。

**v0.31.40** 主菜单新增百合子的独立视觉小说《放学后，雨停以前》。读完八章复学故事，参加九项日常，在灵能练习中分配永久技能点，也可以在试衣间转动起义原版的 3D 模型。

**v0.31.39** 百合子的 Q 爆发和 W 心控使用《起义时刻》的粒子、准星与音效。受控步兵身上出现灵能旋圈，头部与百合子相连。战场已接入原版英语语音。

**v0.31.38** 苏军抽到《Red Rock for Mother Russia》时，占优接《Soviet Combat 1 - Triumphal》。直接获胜也使用这首凯旋曲。

**v0.31.37** 玩家发动超级武器时，盟军播放《American Cowboys》，苏军播放《The Red Menace》。敌方发动时播放玩家阵营的《Up Yours》。插曲播完回到当前战况音乐。

**v0.31.36** 每局从己方阵营的两首战斗曲中随机抽一首。首次交火播开头，遭受重创切中段，持续摧毁敌方关键建筑切高潮。读档保留选曲与战况。

**v0.31.20** 格蕾塔、韩瑞珍、优素福各续写三章口述。现在十三位联络人每人都有一件带图标的永久信物和十九项可回看的档案。

**v0.31.19** 远征两种开局均可通过救援获得全部七种国家专属单位的本轮生产许可。新增德国、韩国、利比亚联络人，苏俄维拉和古巴伊内丝也会签发本国许可。

**v0.31.18** 十位远征联络人均有专属信物和图标。伊迪丝的望远镜用于开视野，萨米的搪瓷量杯用于战地救护。

**v0.31.17** 远征新增两位联络人。救出英国观察哨教官伊迪丝或伊拉克防护队教官萨米并赢下本关，可在本轮远征训练狙击手或辐射工兵。两人各有独立头像和五章口述故事。

**v0.31.16** 八位远征指挥官各有一件永久信物、一篇重逢故事和一篇合击战记。首通后再遇曾救过的指挥官即可获赠，每轮可带一件。

**v0.31.15** 指挥官档案将四类救援、赴约通信和五章故事一起计入解锁进度，每位指挥官共九项。

**v0.31.14** 据点圈内显示占领进度条。特装按实际攻防提升定价，已解锁全部天赋或无法从该档特装获益的兵种回到普通招募。RED ALERT 总攻持续 30 秒。

**v0.31.13** 指挥官口述档案开放八位联络人的完整任务通信和四十章故事。人物条目可回看救援前情报、支援约定、获救答话和赴约来电，并标记远征中已收录的内容。

**v0.31.12** 远征第 20 关的机动指挥车在敌营附近转移。你可以先做支线，再突袭指挥车结束战斗。

**v0.31.11** 远征来电立即显示整段台词。每段至少保留 8 秒，长台词按字数延长，再切换到下一段。

**v0.31.10** 战斗中展开左上角远征面板后，可以向下滚动查看完整支线说明和追踪按钮。标题固定在顶部，面板为下方的战略支援和总攻按钮留出空间。

**v0.31.9** 「黑匣子接力」在地面放置带闪框的《尤里的复仇》补给箱。碰到箱子的己方地面单位成为携带者，头顶显示箱子，由它运回交付点。

**v0.31.8** 远征第 16 关起有机会获得「扩编委任状」，第 21 关起有机会获得「联合作战名册」。每件为本轮增加 1 个出战格，两件可叠加。

**v0.31.7** 远征编队中，出战和预备兵种可以双向拖放互换，也可依次点击两个兵种完成替换。

**v0.31.6** Auto W 的「全开／全关」用银色底标出当前状态。各兵种设置不一致时，两键都显示深色底。

**v0.31.5** 生产列表底部的详情栏可以单独关闭。主菜单或战斗设置中的「显示生产详情栏」可随时重新打开，选择会自动保存。

**v0.31.4** 远征战斗面板移除了「支线百科」按钮。百科仍可从主菜单和远征营地打开。

**v0.31.3** 八位远征联络人现已全部换上新肖像。战术地图来电、救援点、友军总部标记和支线百科都能认出同一位指挥官。

**v0.31.2** 远征来电时，说话人的头像铺满左下角战术地图，青色边框缓慢闪烁。末句播完后恢复地图。娜佳换上了戴耳机、手持听筒的新肖像。

**v0.31.1** 远征友军总部显示基地名与指挥官姓名。小地图标出待救联络人和友军基地，通话时亮起说话人的头像。八位指挥官的肖像可在支线百科查看。

**v0.31** 远征的八位救援联络人各有五章口述故事，亲自带领 AI 友军赴约时分段播出。每轮最多解锁四章，营地记录可跨轮重读。

**v0.30.48.5** 扩展模式 AI 闪电风暴补齐与核弹相同的难度伤害倍率：简单至凶残3依次为1、1.2、1.6、2、2.6、3.4、4倍，敌方与友方AI均按各自本局等级生效。玩家科技倍率、范围、持续时间及充能保持；已发射风暴继续使用原冻结伤害。超武伤害、冷读档和风暴生命周期共580项断言通过，后台无窗口；未打包，实战强度待试玩。

**v0.30.48.4** 优化存档3的扩展天赋空状态、拥堵候选筛选与资金栏刷新；两组隔离图形对照平均帧耗时下降约12%，P95下降约7%–8%。本机启动入口改用匹配的Release运行时，编辑器继续导入资源；同代码运行时对照详见修复说明。仍未达到稳定30FPS。[修复说明](docs/fixes/v0.30.48.4/README.md)。

**v0.30.48.3** 修复三极电庭重复检测导致建筑占地坐标漂移、天启无法攻击的问题；载入时重建占地，存档2内15辆天启实际开火并造成建筑伤害，725项检查通过。实际表现待试玩确认。[修复说明](docs/fixes/v0.30.48.3/README.md)。

**v0.30.36** 保留 15Hz 逻辑，将每帧最多补步放宽至 4 步；建筑通道查询增加坐标索引，保留路径与碰撞规则。六家 3 倍速对照平均帧耗时下降，长卡顿及 30 FPS 目标仍未解决。[更新说明](docs/CHANGELOG.md)。

**v0.30.35** Unrepentant 两处长桥补齐原版桥面与断口，快速存档载入后同步显示，1702 项游戏内检查通过，实际表现待试玩确认。英雄雷铸 W「三极电庭」四档每秒伤害系数翻倍至主炮攻击力的 40%／50%／60%／70%，技能说明与演示同步。[更新说明](docs/CHANGELOG.md)。

**v0.30.31** 机场为已停靠飞机自动免费维修：每 0.96 秒恢复 8 点生命，补弹和满弹待机时都有效，缺电或机场失效时暂停，维修进度随对局保存。547 项后台检查通过，实际表现待试玩确认。[更新说明](docs/CHANGELOG.md)。

**v0.30.30** 修复游隼下降期间落点被占用时绕过耐久直接死亡的问题：在原定四格范围内重新寻找落点，无空位则暂停下降并正常承伤，落地后才开始返修计时。523 项后台检查通过，实际战局表现待试玩确认。[验证说明](docs/PROGRESSION_EXPANSION_2_HERO_BATCH11.md)。

**v0.30.29** 游隼仅限盟军玩家获得，苏联及所有 AI（包括盟友 AI）不再获赠；生产完成、延迟补发和直接英雄创建统一校验。盟军每局一次、普通产品保留和读档去重保持，525 项后台检查通过。[验证说明](docs/PROGRESSION_EXPANSION_2_HERO_BATCH7.md)。

**v0.30.28** 黑曜夜枭直升机皮肤提高黑钢机身与炮管亮度，增强原有受光面冷色高光，旋翼和轴毂同步提亮。三姿态 GPU 材质对比的金属采样区域亮度约增加62%，透明轮廓不变；4755项既有皮肤GPU检查通过，实际明暗与金属观感待试玩确认。[说明与证据](docs/MODEL_SKINS_0_30_3.md)。

**v0.30.27** 游隼「迫降返修」触发时立即获得十倍耐久，下降期间正常承伤，落地保留损伤且不再次回满；落地后才开始 180 秒返修计时。说明与演示同步，506 项后台检查通过，实际表现待试玩确认。[验证说明](docs/PROGRESSION_EXPANSION_2_HERO_BATCH11.md)。

**v0.30.26** 修复英雄雷铸「三极电庭 W」确认时未传递鼠标落点，合法位置现可生成三根电极；非法位置提示落点条件且不进入冷却。电荷调度四档通过真实普通攻击验证，放电以英雄自身为中心。426 项后台检查通过，实际操作待试玩确认。[验证说明](docs/PROGRESSION_EXPANSION_2_HERO_BATCH13.md)。

**v0.30.25** 游隼「隼群追猎 W」支持点选射程外可见敌地面单位或建筑，自动飞近后发射；修正手动确认目标入口，射程内立即施放，途中取消不扣弹药或冷却，存读档继续原指令。371 项后台检查通过，操作表现待试玩确认。[验证说明](docs/PROGRESSION_EXPANSION_2_HERO_BATCH8.md)。

**v0.30.24** 天赋／技能调参的描述区新增下划线参数快捷入口，点击定位到对应起始等级输入框并选中数值；固定机制和英雄养成定位到各自字段，保留未应用草稿。439 项后台检查通过，零截图，实际交互待试玩确认。[使用说明](docs/PROGRESSION_EDITOR.md)。

**v0.30.18** 技能卡池底部主动／被动列表支持逐卡悬停效果说明与白色描边，点击切到对应培养详情；可升级条目补红点，顶部红点悬停说明可升级数量与卡名。255项后台检查通过，零截图，表现待试玩确认。

**v0.30.17** 已有适用技能但W／被动槽为空时增加装配红点：槽位、快速装配、一键配置、单位／英雄列表及对应页签同步提示。英雄独立检查，安装后清除，已有技能的槽位不因备选卡持续提醒；318项后台检查通过，零截图，表现待试玩确认。

**v0.30.16** 补齐可解锁天赋的红点：解锁按钮、单位列表和“单位改造”页签同步提示，已有点数／格子的免费解锁也支持；全部8名英雄的火力／生命训练加入按钮、英雄列表与页签提示。资源变化或购买后立即刷新，125项后台检查通过，零截图，表现待试玩确认。

**v0.30.15** 护航水幕新增“余波接力”：共同储存实际减免伤害，到期给原队伍中生命比例最低的存活同方舰船护盾。上限为施法舰最大生命15／20／25／30%，护盾6秒，GM可调；重叠只计最强水幕，存档、实战提示与演示同步。

**v0.30.14** GM新增天赋／技能数值编辑器：搜索、分级数值、应用、本机保存与恢复原值；可调现有配置型技能／天赋，护航水幕范围、数量、时长也已参数化。入口为Ctrl+G顶部或主菜单后台“天赋技能调参”。[使用与边界](docs/PROGRESSION_EDITOR.md)。

**v0.30.13** 明确悬停校枪支持对准目标原地持续攻击时累计2秒，开火不重置；演示改为边射击边校准。既有战斗规则已支持，补齐四档校准期间开火／伤害／读档回归；532项后台检查通过，零截图。

**v0.30.12** 燃烧挂载Lv.3改为累计每2次普通导弹有效直击触发，Lv.0～2保持3次。说明明确返航／补弹不清零，实战计数与演示同步；706项后台战斗／存档／GPU演示检查通过，零截图。

**v0.30.11** 深水耐压Lv.0～Lv.3护盾持续时间从5秒改为15秒，说明与演示同步；停火4秒、触发间隔20秒及护盾比例保持。336项后台战斗／存档／演示检查通过，零截图。

**v0.30.10** 修复雷铸、黑曜夜枭和缝隙猎蛛共享光晕着色器的headless编译报错。无窗口和GPU回归均通过，修复前后96组GPU像素哈希完全一致，四次采样保持，零截图。[原因与验证](docs/MODEL_SKINS_0_30_3.md#v03010-共享光晕编译修复)。

**v0.30.9** 已拥有、未满级且核心足够的天赋／技能升级增加红点：英雄天赋、单位天赋、普通和英雄技能卡按钮，以及英雄选择和对应页签同步提示。升级或资源变化自动刷新，查看不消除；88项后台检查通过，零截图，表现待试玩确认。

**v0.30.8** 游隼两条天赋统一为Lv.0～Lv.5平铺，逐级显示“已生效／待解锁”，保留当前基础补弹速度摘要。252项后台界面检查通过，零截图，实际排版待试玩确认。

**v0.30.7** GM控制台增加“一键解锁所有英雄”，按现有注册表补齐8名英雄的生产门槛并保存；更高进度保留，天赋、契约和技能卡独立。66项后台检查通过，零截图。[入口与验证](docs/PROGRESSION_EXPANSION_2_ACCEPTANCE_AUDIT.md#v0307-gm一键解锁所有英雄)。

**v0.30.6** 游隼／雷铸增加永久门槛：累计主动生产飞机5架／磁暴坦克5辆，达标从下一局生效；解锁后仍按每局首架飞机／第三辆磁暴坦克额外赠送。平铺进度、训练和天赋购买门槛同步，读档保留开局资格。[当前规则与验证](docs/PROGRESSION_EXPANSION_2_ACCEPTANCE_AUDIT.md#v0306-游隼与雷铸五次生产解锁)。

**v0.30.5** 英雄养成改为平铺选择，解锁／出场条件置顶；专属卡契约三项任务默认展开，显示完成标记与数值进度，演示入口移到任务和奖励之后。四英雄实际出场及界面共430项后台检查通过，零截图，布局待试玩确认。[解锁与验证说明](docs/PROGRESSION_EXPANSION_2_ACCEPTANCE_AUDIT.md#v0305-英雄解锁与任务平铺)。

**v0.30.4** 游隼补齐金属纹理、翼面铆钉、检修盖、涡轮喷口和座舱反光，32向提高到4倍分辨率并离线烘焙结构阴影；运行时增加局部蓝色光晕。尺寸接近原生入侵者，684项后台检查通过，仅一张私有桌面预览，表现待试玩确认。[本批细节与验证](docs/PEREGRINE_MODEL_BAKE.md#v0304-游隼细节追加)。

**v0.30.3** 黑曜夜枭、缝隙猎蛛和英雄雷铸改为统一模型烘焙32向：直升机5阶段展开、机器人固定四腿与8帧步行／两种扑击姿态，雷铸补机械铜炉细节；三款加入材质磨损、自遮挡、局部光晕和状态灯，供电时增加铜冠电弧。6399项后台检查通过；外观与步态待试玩确认。[制作、尺寸与性能证据](docs/MODEL_SKINS_0_30_3.md)。

**v0.30.2** 游隼接入「极地游隼」模型烘焙外观：统一机身生成32向，白金翼甲、双涡轮、阵营色和运行时呼吸灯，平均宽度与普通入侵者一致；战斗、养成预览、契约卡及天赋演示同步。1988项后台检查通过，0截图，表现待用户试玩确认。武装直升机／恐怖机器人本轮仅核对可行性。[制作方式与验证](docs/PEREGRINE_MODEL_BAKE.md)。

**v0.30.1** 修正游隼英雄技能徽章撑大列表的问题：技能演示下拉列表和英雄装配下拉框统一以28像素显示图标，保留原始64像素徽章资源。97项后台界面检查通过，0截图，实际排版待用户确认。沿用[此前联动演示与存档验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH42.md)；游隼完整32向机身仍未接入。

**v0.29.81** 游隼维护演示补齐受伤重算无伤时间、起飞消盾与重复下降不刷新；迫降并排展示自动／提前维修／被毁／179秒介入／同时完成五种结果。434项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH39.md)。表现待试玩确认，总目标继续。

**v0.29.80** 游隼补齐普通末弹／W打空、部分补弹不刷新分束、诱饵弹道排除，以及第二次正常眩晕和真实补满恢复抗扰的演示。820项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH38.md)。表现待试玩确认，总目标继续。

**v0.29.79** 游隼补齐固定视野／对空不耗首末弹资格／扫描不反潜，以及迫降停止编队、修复恢复、余速20%／合计35%／叠其它增益45%的演示。634项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH37.md)。表现待试玩确认，总目标继续。

**v0.29.78** 鲍里斯生存演示补齐米格不继承限伤、满血／未投弹／被击落不取补给、中断呼叫不返护盾资格，以及最后电令的超距／不可见／空中来源排除。573项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH36.md)。表现待试玩确认，总目标继续。

**v0.29.77** 鲍里斯演示补齐压制时移动／既发炮弹、本人不耗集火次数／标记到期／迷雾，以及副楼失效后改派或携弹撤退。493项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH35.md)。表现待试玩确认，总目标继续。

**v0.29.76** 谭雅生存线补齐车辆碰撞／炮击、闪光冷却与血线恢复、最后一搏后续死亡对照；生命和自身护盾同侧显示。547项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH34.md)。表现待试玩确认，总目标继续。

**v0.29.75** 谭雅破拆震波展示邻楼不受伤；行进双枪真正按70%速度绘制射击位移，并区分停步安装C4。491项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH33.md)。表现待试玩确认，总目标继续。

**v0.29.74** 谭雅近距识破补齐离圈、遮挡和潜艇排除；双枪分击增加单目标不追加及第三／第六轮对照。458项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH32.md)。表现待试玩确认，总目标继续。

**v0.29.73** 连锁拆除演示展示完整两轮60秒间隔、2→1→0次数、工程师拆除不退款和次数耗尽后的拒绝转移。485项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH31.md)。表现待试玩确认，总目标继续。

**v0.29.72** 谭雅受伤演示补齐单次阈值、累计小伤和致命伤对照；反猎杀演示同步显示低级受伤盾，区分犬扑、狙击、低血和坦克炮。526项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH30.md)。表现待试玩确认，总目标继续。

**v0.29.71** 修正雷铸演示底部裁切，供电数值、回收盾等五个节点的文字可完整显示。311项后台GPU检查通过，0截图。[本批验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH29.md)；[收尾核对台账](docs/PROGRESSION_EXPANSION_2_ACCEPTANCE_AUDIT.md)列出已确认的剩余分支，表现待试玩确认。

**v0.29.70** 补齐鲍里斯空地接力、独立引导和双目标空袭演示：资格到期／落空／不重复授予，整队离场后才补充，以及无副建筑时仅主编队。385项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH28.md)。表现待试玩确认，全量核对继续。

**v0.29.69** 鲍里斯抗扰通讯演示分开表现新增计时控制、已有控制和持续时空冻结，消除“超时空射线两秒后自动解除”的错误暗示。169项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH27.md)。表现待试玩确认，全量核对继续。

**v0.29.68** 游隼备用挂架与检修签章演示改用真实补弹时间；新增无有效命中不回血、部分补弹不回血的对照。513项后台实战／GPU检查通过，0截图。[本批变化与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH26.md)。表现待试玩确认，全量核对继续。

**v0.29.67** 修正游隼迫降返修错误接纳处决、擦除和碾压致命伤；补齐自动恢复先于工程师完成的竞态验证。927项后台检查通过，0截图。[本批修复与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH25.md)。全量核对继续。

**v0.29.66** 修复所属方出局后链式C4、燃烧区、追身破片、牵引坑、校射区和过载封条仍残留的问题；保留普通阵亡与其他所属方出局的正确行为。1837项后台检查通过，0截图。[本批修复与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH47.md)。全量核对继续。

**v0.29.65** 修正谭雅潜泳演示遗漏低级天赋：受伤掉20生命后，自身护盾为15＋10，两份盾分别到期；补齐主动开火和上岸对照。四英雄出场／契约与真实受伤共1427项后台检查通过，0截图。[本批核对与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH24.md)。全量审计继续，视觉待试玩确认。

**v0.29.64** 观察哨线拆分自然到期、提前移动取消和移动施放拒绝；深水耐压补齐停火蓄盾、移动／开火边界、耗盾溢出及独立间隔。19904项后台检查通过，0截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH46.md)。全量核对和游隼完整32向机身继续，视觉待试玩确认。

**v0.29.63** 战线换气补齐停火／在途弹／部署与冻结拒绝；锚钉导弹补齐即时发射、不占普通装填、收起后在途命中及非法目标不扣冷却。18940项后台检查通过，0截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH45.md)。剩余要求和游隼完整32向机身继续，视觉待试玩确认。

**v0.29.62** 弹着校射补齐普通炮与震地锚共同受益、12%＋20%只取20%后回到12%、离区及起飞失去自身收益演示。15855项后台检查通过，0截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH44.md)。剩余要求和游隼完整32向机身继续，视觉待试玩确认。

**v0.29.61** 发射隔舱明确只保护发射车；护航弹仓按原生双弹间隔、暂停／抬升展示两个独立补弹架与导弹盾，仍可被击落。15306项后台检查通过，0截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH43.md)。剩余要求和游隼完整32向机身继续，视觉待试玩确认。

**v0.29.60** 转移阵位补齐本人击杀／未击杀／召唤物与技能伤害排除，交替推进补齐实际移动／转向／受控／召唤物分支及真实新装填时间。14054项后台检查通过，0截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH42.md)。剩余要求和游隼完整32向机身继续，视觉待试玩确认。

**v0.29.59** 余光护镜补齐三人原生折射触发、自然到期、承伤破盾与溢出、冷却内不补盾，以及W与跨轮人数排除演示。12207项后台检查通过，0截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH41.md)。剩余要求和游隼完整32向机身继续，视觉待试玩确认。

**v0.29.58** 反甲校距补齐前两发计数／后续增伤、四秒到期及转火／起身／目标死亡／对空边界演示。11927项后台检查通过，0截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH40.md)。剩余要求和游隼完整32向机身继续，视觉待试玩确认。

**v0.29.57** 追身破片补齐移动跟随、落地取消、死亡空中位置延迟引爆与火箭排除演示；不再循环显示旧弹道。11006项后台检查通过，0截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH39.md)。剩余要求和游隼完整32向机身继续，视觉待试玩确认。

**v0.29.31** 黑曜夜枭／缝隙猎蛛结束免费体验，每款 **6000 钻石或 1 张皮肤券**。未购买可试穿，正式装配需所有权；购买、券抵扣、重复购买拒绝、保存失败回滚和读档已验证，2032 项通过、0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH20.md)。外观资源未改，新英雄外观及全量核对继续。

**v0.29.30** 雷铸「分流保护／紧急停堆」开放，四英雄八条 Lv.0～5 功能链已接通：友军最终伤害100分为其自身80、雷铸4；一次致命伤保留1生命并获得40%盾，停堆3秒，期间仍可被击毁。购买、状态、存档／远征及两级演示接通，2847 项检查通过（GPU 58），0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH19.md)。新英雄外观、全量核对及正常皮肤定价继续，表现和平衡待试玩确认。

**v0.29.29** 谭雅护盾演示明确“先扣生命、存活后自身加盾、到期消失”，四英雄实战详情按本局等级逐级显示；修正建筑详情读取单位字段。1104 项检查通过（GPU 34），0 截图；旧综合专项七项失败改前对照相同，未计通过。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH18.md)。雷铸分流／停堆等剩余内容继续，表现待试玩确认。

**v0.29.28** 雷铸「绝缘缓行」开放：持续时空冻结时可半速移动，不能开火／施法，仍会被擦除，走出维持范围才恢复。移动指令、阵型资格、实战详情、存档／远征与演示接通，1936 项检查通过（GPU 61），0 截图；另有六项旧阵型失败，经改前逻辑对照相同，未计作通过。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH17.md)。分流与停堆继续，视觉和平衡待试玩确认。

**v0.29.27** 雷铸「过载保险」开放 Lv.1～2：成功寄生两秒后反制、敌方普通电击结算后回收实际损失的 20% 为独立护盾。购买、存档／远征及演示接通，2405 项检查通过（GPU 47），0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH16.md)。冻结缓行、分流与停堆继续，未开放等级不能购买，视觉和平衡待试玩确认。

**v0.29.26** 雷铸「移动变电站」完整开放 Lv.0～5：停火后贯地电击最近两个额外目标，基地缺电时在建造场范围内实际供电 +100。购买、供电建筑、保存／远征和逐级演示接通，2041 项检查通过（GPU 120），0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH15.md)。防御高阶与新英雄外观继续，视觉和平衡待试玩确认。

**v0.29.25** 雷铸「移动变电站」开放 Lv.1～3：实际削盾转自身护盾、三格敌地面载具反隐、连续三击锁住移动但保留开火。购买、状态、读档和逐级演示接通，2215 项通过（含 GPU 69），0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH14.md)。贯地放电、真实基地供电和防御高阶继续，未实现等级仍锁住购买，观感和平衡待试玩确认。

**v0.29.24** 雷铸契约双卡开放：三极电庭按电极存活数改变范围并持续减速电伤；电荷调度第三次主电击后在自身周围放电。铜环之誓任务、四档升级、独立装备、读档和演示已接通，2236 项检查通过（含 GPU 111），0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH13.md)。英雄卡已接通 8/8，雷铸高阶天赋、新英雄外观与正常皮肤定价继续；表现和平衡待试玩确认。

**v0.29.23** 雷铸基础批开放：每局第三辆主动生产的 RA2 磁暴坦克额外赠送英雄，保留普通产品；接通独立训练／装备、Lv.0 高压标定与线圈护套、状态、存档、远征及演示。1928 项检查通过（含 GPU 25），0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH12.md)。雷铸契约双卡、Lv.1～5（含真实基地供电）、两名新英雄外观及正常皮肤定价继续；英雄完整链仍为 6/8，表现和平衡待试玩确认。

**v0.29.22** 游隼「滞空保障」开放 Lv.4 机场旁 J 维护、Lv.5 迫降返修：落地十倍耐久，工程师连续维修 5 秒或等待 180 秒救起，恢复正常满生命并空弹起飞。购买、状态、存档、远征与两条完整演示接通；谭雅基础受击演示明确护盾归属与先后时序。1609 项检查通过（含 GPU 133），0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH11.md)。英雄功能链已接通 6/8；新英雄外观、雷铸与正常皮肤定价继续，表现和平衡待试玩确认。

**v0.29.21** 游隼「滞空保障」开放 Lv.1～3：每周期诱饵反导、有效命中后补满回血、一次抗扰及两秒移动禁攻；购买、状态、存档、远征和演示已接通。1862 项检查通过，0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH10.md)。机场维护、180 秒迫降返修及外观继续；英雄完整链仍为 5/8，雷铸与正常皮肤定价尚未完成。表现和平衡待试玩确认。

**v0.29.20** 游隼「王牌航线」Lv.1～5 开放：五发弹仓、自卫对空机炮、低空反隐、全图领航加速和末弹分束；包含逐级购买、存档、远征恢复与六级演示，1796 项检查通过、0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH9.md)。普通池已完成 24/24 卡、16/16 天赋；英雄契约卡 6/8、完整功能链 5/8。游隼防御链／外观、雷铸及正式皮肤定价继续，表现和平衡待试玩确认。

**v0.29.19** 游隼契约双卡开放：隼群追猎的四枚必中导弹、空中整备的补满叠盾与机场停机联动，接入三项契约任务、独立装备升级、存档、Auto W 和四档演示；1705 项检查通过，0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH8.md)。同步普通第十三／十四批，累计普通 22/24 卡、16/16 天赋，英雄契约卡 6/8、完整功能链 4/8。游隼高阶／迫降／外观、雷铸及正式皮肤定价继续，表现和平衡待试玩确认。

**v0.29.18** 游隼基础形态已开放：首架正常生产飞机额外赠送、持久悬停、4 发弹仓与空中自补，包含落点揭示／空弹加速两项 Lv.0、独立训练装备、远征第五关招募、状态与演示；12959 项专项／关联检查通过，0 截图。[本批实现与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH7.md)。谭雅／鲍里斯四条完整养成已接通；普通正式交付 20/24 卡、14/16 天赋，英雄契约卡 4/8、完整功能链 4/8。游隼双卡／高阶／外观、雷铸及正式皮肤定价继续，表现和平衡待试玩确认。

**v0.29.14** 谭雅「破袭专家／极限脱身」两条 Lv.0～5 功能养成开放：识破、分击、震波、行进双枪与限次连锁；反猎杀、潜泳护盾、抗碾压、闪光与一次濒死脱身。升级、状态、读档及逐级演示已接入，2618 项专项／关联检查通过、0 截图。[谭雅完整天赋与验证](docs/PROGRESSION_EXPANSION_2_HERO_BATCH3.md)。普通池新增[护航水幕／重炮压舱](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH7.md)，累计 13/24 卡、11/16 天赋。其余三英雄和正式皮肤定价继续；表现与平衡待试玩确认。

**v0.29.13** 谭雅契约「破晓之前」及究极传说双卡接入：三点破门按每枚投出时攻击力成长，破门节拍提供击杀后的短暂加速／远程减伤。含四档升级、任务奖励、快捷装配、存档与全部对应演示，2904 项专项／关联检查通过、0 截图。[谭雅双卡与验收边界](docs/PROGRESSION_EXPANSION_2_HERO_BATCH2.md)。普通内容已分批实现 11/24 卡、11/16 天赋，见[步兵天赋](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH5.md)与[V3／天启](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH6.md)。完整四英雄养成继续，表现和平衡待试玩确认。

**v0.29.12** 谭雅、鲍里斯接入英雄基础批：累计主动生产 5 次后，下局首名出厂成为满军衔英雄，具备独立训练、装配、好感与各两项 Lv.0 天赋；包含状态、读档和四个天赋演示。13176 项专项／关联检查通过，旧养成综合套件仍有 18 项隔离对照同样失败，未计为通过。Lv.1～5、专属契约卡、游隼和雷铸继续分批实现；皮肤外观迭代按用户要求停止。[英雄基础批与验收边界](docs/PROGRESSION_EXPANSION_2_HERO_BATCH1.md)

**v0.29.11** 夜枭／猎蛛按认可概念精修为 192 张独立方向动作帧，补座舱、装甲与关节细节；保留原版大小／140%、阵营色、呼吸灯、步态和展开。288 像素格无损图集，2237 项皮肤关联检查通过；64 单位绘制调用不变、专项 P95 无明显变化，纹理内存增加约 33 MiB，观感待试玩确认。[皮肤记录](docs/NIGHT_HUNTER_DETAIL_0297.md) · 同版本接入棱镜十字、伪装间隙、反甲校距、余光护镜，以及锚钉即时发射／模块护盾修订，玩法会话 2739 项检查通过：[玩法第二批](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH2.md)。

**v0.29.10** 夜枭金色饰边、猎蛛红色装甲接入玩家阵营色，随涂装页选色即时刷新，保留金属明暗、呼吸灯和气流。1429 项皮肤／改装检查通过，配色观感待试玩确认。[变化与验证](docs/NIGHT_HUNTER_DETAIL_0297.md)

**v0.29.9** 修正夜枭图集 10 格切入相邻机身边缘的问题，清除选中描边时出现的孤立碎片。主体像素保持一致，1185 项后台渲染检查通过，实际观感待确认。[变化与验证](docs/NIGHT_HUNTER_DETAIL_0297.md)

**v0.29.8** 猎蛛按用户最新反馈改为原版 140% 大小；排除透明残留对尺寸和脚底锚点的影响，三个姿态的可见脚尖落地。步幅改为 40 像素／循环、最高 3 循环／秒。1165 项后台实际渲染检查通过，步态与落地观感待试玩确认。[变化与验证](docs/NIGHT_HUNTER_DETAIL_0297.md)

**v0.29.7** 猎蛛皮肤调整为原版 300% 大小，步态按真实移动距离推进并校正姿态锚点；两款皮肤保留原稿细节，改为 224 像素格无损图集。夜枭新增运行时火焰气流，合并机体提交与旋翼几何以降低绘制开销。983 项检查通过，专项性能改善；实际观感待试玩确认。[变化、性能对比与边界](docs/NIGHT_HUNTER_DETAIL_0297.md)

**v0.29.6** 第二批养成扩展的玩法第一批：锚钉导弹、模块封装、观察哨线、战线换气四张普通池卡；阵地轮值、稳座支架两项兵种天赋。接入获取、装配、升级、状态、保存与演示，2233 项后台检查通过；实际表现和平衡待试玩确认。[本批内容与验证](docs/PROGRESSION_EXPANSION_2_GAMEPLAY_BATCH1.md) · [六批实施目标](docs/PROGRESSION_EXPANSION_2_ROLLOUT.md)

**v0.29.5** 黑曜夜枭、缝隙猎蛛免费皮肤接入直接绘制的 32 向图集，取消方向／动作帧融合和模型投射；每格 128×128，直升机原版大小、猎蛛约 1.15 倍。保留实时呼吸灯、独立旋翼、展开／收拢及步态图。898 项相关检查通过，实际外观和动画待试玩确认。[实现与验证](docs/PROGRESSION_EXPANSION_2_BATCH1.md)

**v0.29.4** 修复 AI 已锁定远处目标却停滞、无法重新派遣的问题；机动地面单位和无弹药返航需求的空军可受击后有限追击，结束后恢复原路线，基洛夫等空军自动接敌。保留玩家命令、警戒与禁火限制，沿用现有调度和寻路预算。[验证记录](docs/fixes/v0.29.4/README.md)

**v0.29.3** 敌方电脑阵营首次被淘汰时，播放玩家所属阵营的 EVA 淘汰语音；同批多家合并一次播报，文字提示分别保留，读档不重播。164 项触发、资源与生命周期检查通过，实际听感待确认。[验证记录](docs/fixes/v0.29.3/README.md)

**v0.29.2** 修复高负载下 AI 车辆拥堵后长时间拿不到脱困重试的问题：重试请求保留排队位置，取得 AI 调度名额后才消耗本帧重试预算；保留限额、碰撞和原有移动命令。针对存档 3 岸边车队复测。[原因与验证](docs/fixes/v0.29.2/README.md)

**v0.29.1** 修复出售战车工厂后，依赖它的在建建筑仍继续扣费：生产每次推进前复查前置，缺失时保留进度并停工，重建后继续，取消返还已付费用；侧栏卡片、进度圈和状态栏同步显示停工原因。工厂自身单位队列出售时清空并退款，其它仍有效的生产继续。

**v0.29.0** 铁潮远征改为五章 25 场目标战：自选 4000 点初始军团、真实地图预览、每关六格商店、十类三档羁绊、训练强化、养成自带天赋的本轮解禁与特装个体。新增六张尤复真实地形地图，原图事件由远征目标替代。新版远征需新开一轮；普通对局和局外养成独立。[规则、验证和体验边界](docs/EXPEDITION.md)

**v0.28.3** 遭遇战默认开局资金从 8000 提高到原版基准 10000；大厅增加 10000、20000、30000、50000 档，原 4000/8000/12000 仍可选。已有大厅选择继续记住，可手动换到新档位；仅影响新开对局，采矿和 AI 难度倍率保持原规则。

**v0.28.2** 向上边缘滚屏增加资源栏下沿 28 像素触发带，跟随实际 HUD 高度；左右和下边界沿用原规则。炉火 W 卧倒攻击由各档 1.5 倍提高为 0～3 级的 2/2.25/2.5/3 倍，技能说明同步显示。实际滚屏手感与平衡体验待试玩确认。

**v0.28.1**「铁潮远征」过关部队三选一有 25% 概率出现本阵营尚未加入的英雄，无需局外解锁；本轮可同时携带两名不同英雄，跨关保留、单独救治，兼容旧版单英雄远征存档。[玩法与验证](docs/EXPEDITION.md)

**v0.28.0** 新增「铁潮远征」：大厅进入 18 关肉鸽，带入个人局外养成，获取部队许可与 24 种战役 Buff，使用关间商店和独立存档；最后三场分别为平原、群岛、要塞全兵种大战，终关凶残 2。远征、Buff 栏和普通存档后台回归通过，实际画面和数值体验待试玩确认。[玩法与验证](docs/EXPEDITION.md)

开发中：仅玩家与同盟 AI 单位之间新增互相穿行，覆盖车辆、舰船和空军；AI 自己内部、不同 AI 之间及玩家自己内部保留原有碰撞和避让规则，原有友方步兵穿行规则不变。敌军、建筑、地形及断桥仍保留阻挡，编队目标间距保持。

开发中：电脑被击败时，情报栏上方独立显示 10 秒提示，包含敌我关系、电脑编号、国家和阵营色，并写入战报；多家同时出局分别显示，读档不重播旧淘汰提示。原有短局、歼灭战和同盟胜负规则不变。

开发中：科技树新增「超级武器伤害强化」20 级，每级提升 20 个百分点，满级总伤害为基础的 500%（5 倍）。每级花费依次为 40、80……800 战略核心；可关闭或选择已研究等级，仅新扩展对局生效。强化己方核弹爆炸、核弹辐射和闪电风暴，不改变范围、持续时间和充能时间；已发射效果保存发射时倍率，普通武器不受加成。AI 核弹与闪电风暴按各自难度使用同一伤害科技：简单/普通/困难/凶残/凶残1/凶残2/凶残3 对应 Lv.0/1/3/5/8/12/15，总伤害 100%/120%/160%/200%/260%/340%/400%；敌方及友方 AI 均适用，独立于玩家研究和开关，强化核弹爆炸、辐射及每道闪电伤害。各家等级随新扩展对局保存；读档后新发射的超武使用本局保存的等级，已发射效果保持原冻结伤害，RA2 模式保持原伤害。

开发中：科技树「空地并行生产」（40 战略核心）允许己方战车工厂的空军、载具独立排队并同时生产；仍遵守阵营、国家、科技前置和造价限制，不开放盟苏通用生产。已购买的旧科技记录沿用，无需重复购买。

**v0.27.18** 每局默认开启调用统计日志，每 30 秒记录调用次数、抽样耗时排名、整段帧耗时 P95/P99 与部队规模；后台写入，退出补写尾段。[使用与验证](docs/fixes/v0.27.18/README.md)

**v0.27.17.11** 优化单位空闲运输检查、同次交战武器解析和增益扫描；大部队离开视野按同盟合并保留区域，保留原有回雾时间。3870 项回归通过，双地图整局慢帧收益不稳定，仍未达到 20～30 ms 目标。[验证记录](docs/fixes/v0.27.17.11/README.md)

**v0.27.17.9** 修复密集建筑旁维修入口、排队站位与离场卡住；入口按车体实际碰撞检查，局部绕障，长时间无法进站时释放占位；减少等待队列寻路与隐藏建筑动画检查。大型存档整体慢帧仍有残留。[验证记录](docs/fixes/v0.27.17.9/README.md)

**v0.27.17.8** 凶残 3、3 倍速、3v3 双地图压力模拟；减少维修占位扫描、乘员武器重复计算和小地图矿点聚合。未降低战斗更新频率，大规模慢帧仍需继续处理。[验证记录](docs/fixes/v0.27.17.8/README.md)

**v0.27.17.7** 补齐基洛夫及其他 AI 空军受击后的附近友军求援：按攻击者类型选援军，限人数、合并警报，并防止集结命令覆盖支援。[规则与后台验证](docs/fixes/v0.27.17.7/README.md)

**v0.27.17.5** 修复桥面闲置车队堵路：识别原版桥面、双向分道、沿桥让路，避免临时拥堵触发全图绕行。[验证记录](docs/fixes/v0.27.17.5/README.md)

**v0.27.17.3** 修复建筑施工时每帧覆盖血量造成的假无敌，施工与完工保留已受伤害，施工中可正常摧毁。[验证记录](docs/fixes/v0.27.17.3/README.md)

**v0.27.17.2** 遭遇战一家出局后，其残兵与残余防御统一炸毁，禁止复活和延迟增援；保留短局／歼灭战与同盟胜负规则。[验证记录](docs/fixes/v0.27.17.2/README.md)

**v0.27.17.1** AI 建筑避让出厂通道，分批疏散堵门部队；持续堵死的固定出口允许验证后出售围墙或重复建筑。[验证记录](docs/fixes/v0.27.17.1/README.md)

**v0.27.17.0** AI 达到 32 单位组织出击，留 6 名战斗守军，后续兵力对半增援／留守；调整采购权重、就地反击与工程师生产。[验证记录](docs/fixes/v0.27.17.0/README.md)

**v0.27.16.9** 镜头速度可实时调节并记忆；多家 AI 战略决策错峰、建造候选复用、SHP 动作几何预计算。[验证记录](docs/fixes/v0.27.16.9/README.md)

**v0.27.16.7** 优化电脑选址碰撞筛选和同次采购价格查询，覆盖单电脑与多方遭遇战。[验证与试玩包](docs/fixes/v0.27.16.7/README.md)

**v0.27.16.6** 大型战局按同盟并行计算视野，减少待命电脑索敌和多工厂重复决策。[同档复测](docs/fixes/v0.27.16.6/README.md)

**v0.27.16.4** 减少多方混战里 AI 选址、找矿、卸货和开火揭雾的重复计算，增加同档 30 毫秒慢帧验收。[测试结果](docs/fixes/v0.27.16.4/README.md)

**v0.27.16.3** 修复窗口模式越界滚屏，减少大型战局的重复视野与动画计算。[同档验证](docs/fixes/v0.27.16.3/README.md)

**v0.27.16.2** 大规模移动与交战按邻近区域筛选，电脑排队索敌并复用短程绕障路线。[同档实时回放](docs/fixes/v0.27.16.2/README.md)

**v0.27.16.1** 优化大型多方战局的设施查询、战斗要塞索敌、屏外单位绘制与同盟视野重建。[327 单位回放及 CPU 排名](docs/fixes/v0.27.16.1/README.md)

**v0.27.16** 技能卡池新增「英雄」分类，可用碎片兑换炉火契约；技能卡演示收录契约联动与两张英雄技能。[更新记录](docs/fixes/v0.27.16/README.md)

**v0.27.15.3** 修复遭遇战原图反复刷新后出生点编号消失的问题。修复随 v0.27.16 试玩包提供。[选点验证](docs/fixes/v0.27.15.3/README.md)

**v0.27.15.2** 电脑盟友的闪电风暴在情报栏上方显示倒计时。发动时弹出蓝色提示，播报 EVA，并在小地图标记目标。[更新与验证](docs/fixes/v0.27.15.2/README.md)

**v0.27.15.1** 修复武装采矿车在畅通的精炼厂入口等待友军让路，导致整队停止卸货的问题。[快速档回放](docs/fixes/v0.27.15.1/README.md)

**v0.27.15** AI 按船厂出口的连通水域控制造船。小河优先留钱给陆军，开阔海域继续扩舰。[更新与验证](docs/fixes/v0.27.15/README.md)

**v0.27.14.1** Shift＋空格显示可见目标的血条，只有玩家自己的单位和建筑显示血量数字。有盾时盾条持续显示。[验证记录](docs/fixes/v0.27.14.1/README.md)

**v0.27.14** 电脑战斗要塞可招募五名美国大兵，调整盟苏十种单位的生产权重。[权重与验证](docs/fixes/v0.27.14/README.md)

**v0.27.13** 电脑满 64 个现役单位主动进攻，满编后减至 32 个或以下按难度加速补兵。[更新与存档验证](docs/fixes/v0.27.13/README.md)

**v0.27.12.2** 尤复原图低木桥挡船，陆军仍可过桥，高桥下可通航。[更新与验证](docs/fixes/v0.27.12.2/README.md)

**v0.27.12.1** 修复原版地图桥沿寻路错位，挤到浅水的地面部队可返回并继续行军。[过桥验证](docs/fixes/v0.27.12.1/README.md)

**v0.27.12** AI 调度拥堵时，交火和后方部队按 3∶1 分配名额，空余名额可互用。[更新与验证](docs/fixes/v0.27.12/README.md)

**v0.27.11.4** 玩家部队在高负载下保持常规追击频率，重算路线和脱困可直接执行。[验证记录](docs/fixes/v0.27.11.4/README.md)

**v0.27.11.3** 大部队向同一地点行军时可复用通路，覆盖战斗存档时只更新对应槽位。[槽位 3 回放与计时](docs/fixes/v0.27.11.3/README.md)

**v0.27.11.2** 遭遇战每家 AI 的单位制造上限降为 64，现役单位和排队订单共用名额。[更新记录](docs/fixes/v0.27.11.2/README.md)

**v0.27.11.1** 修复矿车绕路时反复换矿和远车占卸货位的问题；被挤入浅岸的矿车可驶回陆地。[存档回放](docs/fixes/v0.27.11.1/README.md)

**v0.27.11** 遭遇战所有电脑共用每帧 128 个单位的调度与寻路名额。持续慢帧时依次减至 64、32、16，恢复流畅后逐档回升。[更新与回放](docs/fixes/v0.27.11/README.md)

**v0.27.10** 遭遇战每家电脑共用 256 个单位名额，含所有生产队列；旧档超额时暂停出厂。[更新记录](docs/fixes/v0.27.10/README.md)

**v0.27.9.5** 修复防空炮打伞兵时爆炸和 BLAST 落在地面的问题。[更新记录](docs/fixes/v0.27.9.5/README.md)

**v0.27.9.4** 战场显示 Ctrl＋数字编队号，选中或悬停己方编队成员即可查看。[更新记录](docs/fixes/v0.27.9.4/README.md)

**v0.27.9.3** 修复矿场靠近地图边缘时，卸空的矿车卡在出口、后车满载却无法进站的问题。[更新记录](docs/fixes/v0.27.9.3/README.md)

**v0.27.9.2** 战场技能栏的被动图标与主动技能图案等大，悬停可看说明。[更新记录](docs/fixes/v0.27.9.2/README.md)

**v0.27.9.1** 大部队拥堵时分帧重算路线，多家电脑错开集结调度，并减少交战时的重复射程、武器和碾压判定。[槽位 2 对照](docs/fixes/v0.27.9.1/README.md)

**v0.27.9** 多家遭遇战的电脑盟友和敌人现在会独立扩矿、占油井、重建基地、组织海空运输和释放超武。部队集结后留守并分帧出击。[更新与验证](docs/fixes/v0.27.9/README.md)

**v0.27.8.2** 遭遇战电脑发现敌方基洛夫时，按可见飞艇数量增建防空并优先训练机动防空部队。[更新记录](docs/fixes/v0.27.8.2/README.md)

**v0.27.8.1** 英雄养成页可单独更换英雄皮肤。读档后按保存的英雄外观重建材质和特效，普通兵种继续使用单位改造中的涂装。[更新记录](docs/fixes/v0.27.8.1/README.md)

**v0.27.8** 点击单位或建筑查看生命值，Shift＋空格切换当前画面全部可见目标的血量。查看自己的目标时显示整数盾量，其他阵营只显示盾条比例。[更新记录](docs/fixes/v0.27.8/README.md)

**v0.27.7.3** 修复重载时 1 倍战斗慢动作。[1 倍与 3 倍同档对照](docs/fixes/v0.27.7.3/README.md)

**v0.27.7.2** AI 入侵者和黑鹰打空弹药或失去目标后会返回本方机场。多家遭遇战的地面行军和基地回防指令不再打断返航、停靠和补弹。[更新记录](docs/fixes/v0.27.7.2/README.md)

**v0.27.7.1** 后期战斗持续慢帧时，部队分批更新追击路线，常规视野扫描逐档降频。画面恢复后自动提频。[同档对照](docs/fixes/v0.27.7.1/README.md)

**v0.27.7** 可见的带盾建筑和单位在血条上方显示剩余盾量。凶残3建筑每次吸收伤害时显示实际抵消的数值，穿盾命中同时列出生命损失。[更新记录](docs/fixes/v0.27.7/README.md)

**v0.27.6.2** 多家遭遇战的盟军会造爱国者飞弹，苏联会造防空炮。发现敌机时会提早设防，普通及以上难度可补至两座。[更新记录](docs/fixes/v0.27.6.2/README.md)

**v0.27.6.1** 大战读档后，物理更新积压时优先刷新画面；F8 快照同步记录每帧物理步数。[现场快照与实时回放](docs/fixes/v0.27.6.1/README.md)

**v0.27.6** 盟苏电脑完成作战实验室后，会根据本方资金、供电和现有订单扩建兵营与战车厂，并用多座工厂同时出兵。[更新记录](docs/fixes/v0.27.6/README.md)

**v0.27.5** 战斗中按 F8 保存性能快照，记录当前进程内存、部队、特效和最近 300 帧耗时。[使用说明](docs/fixes/v0.27.5/README.md)

**v0.27.4.1** 降低多家电脑在中后期同时派兵追击、建筑变化刷新寻路网格造成的停顿。[现场采样与同局对照](docs/fixes/v0.27.4.1/README.md)

**v0.27.4** 盟苏矿车自动采矿时可以驶向黑雾中的可达矿点。尤复地图优先采附近矿区，附近找不到矿时再搜索全图。[更新记录](docs/fixes/v0.27.4/README.md)

**v0.27.3.6** 盟苏电脑会接着建空指部或雷达、作战实验室，并从本国工厂生产已解锁的高级兵种。[更新记录](docs/fixes/v0.27.3.6/README.md)

**v0.27.3.5** 炉火「金鳞战垒」可以随时切换卧倒和起身，W 旁单列护盾冷却。[更新记录](docs/fixes/v0.27.3.5/README.md)

**v0.27.3.4** 入侵者战机被击落时，机组随战机损失。[更新记录](docs/fixes/v0.27.3.4/README.md)

**v0.27.3.3** 灰熊、犀牛英雄出场和复活会在小地图闪烁标出各敌方基地。Windows 战斗光标随系统指针移动，采矿寻路按需展开。[更新记录](docs/fixes/v0.27.3.3/README.md)

**v0.27.3.2** 修复战斗界面每隔 0.4 秒重复套用皮肤造成的顿挫。[槽位 2 实测](docs/fixes/v0.27.3.2/README.md)

**v0.27.3.1** 修复维修车辆逐帧寻路和通行网格变化时车队同时重算路线造成的卡顿。[槽位 1 实测](docs/fixes/v0.27.3.1/README.md)

**v0.27.3** 结盟胜利收益与越级补正。大厅显示结盟倍率，结算按实发金额展示。[更新记录](docs/fixes/v0.27.3/README.md)

**v0.27.2.1** 敌方战略武器栏和位置警报只显示核弹、闪电风暴、超时空传送和铁幕。空降、侦察机和力场护盾按普通侦察视野显示。[更新记录](docs/fixes/v0.27.2.1/README.md)

**v0.27.2** 按尤复地图格换算建造距离；同一结盟组可以在盟友建造场附近放置自己的建筑。[更新记录](docs/fixes/v0.27.2/README.md)

**v0.27.1** 每家电脑可独立选择难度。点参战表的出生点按钮，再点地图编号即可换位。困难通关任务与胜利皮肤按敌对电脑中的最低难度结算。[更新记录](docs/fixes/v0.27.1/README.md)

**v0.27.0.4** AI 夜鹰会飞到远处海豹附近的可降落地面，双方前往同一个接人点。[更新记录](docs/fixes/v0.27.0.4/README.md)

**v0.27.0.3** 修复海豹部队登夜鹰时逐帧重复寻路。运输机停在不可步行的地点时，乘员保留当前路线，AI 可以到可达处接人。[更新记录](docs/fixes/v0.27.0.3/README.md)

**v0.27.0.2** 降低 RA2 天启「北境天文台」移动和「熔芯双响」齐射时的绘制开销。在第二个存档的 29 辆天启上验证。[更新记录](docs/fixes/v0.27.0.2/README.md)

**v0.27.0.1** 灰熊和犀牛英雄出场或复活时，会同时照亮所有敌对参战方的基地，包括收起的基地车；同组盟友共享侦察视野。[更新记录](docs/fixes/v0.27.0.1/README.md)

**v0.27** 遭遇战大厅直接展开参战表，可按地图席位添加电脑、选择国家和结盟组，进行混战或与 AI 结盟。[更新记录](docs/fixes/v0.27/README.md)

**v0.26.9**「炉火契约」可直接预览双技能联动，或分别查看金鳞战垒和龙卫截空。预览无需拥有契约。[更新记录](docs/fixes/v0.26.9/README.md)

**v0.26.8** 苏联英雄炉火新增究极传说契约，完成三个任务可获得可分别装配的金鳞战垒和龙卫截空。卧倒有八方向专属鳞甲贴图。[更新记录](docs/fixes/v0.26.8/README.md)

**v0.26.7.1** 单位遇到停在路上的友军会重新规划绕行。途中建筑暂时封住通道时保留原目的地，通道打开后继续前进。[更新记录](docs/fixes/v0.26.7.1/README.md)

**v0.26.7** 驻防基地后勤新增「矿车交矿增收」。每级增加 0.5% 交矿资金，20 级共增加 10%。[更新记录](docs/fixes/v0.26.7/README.md)

**v0.26.6.7** 敌方战略设施建成时会有 EVA 语音和雷达标记，只要设施还在，位置就持续可见。[更新记录](docs/fixes/v0.26.6.7/README.md)

**v0.26.6.6** 步兵现在会按实际身体宽度穿过建筑门口。门内待命的友军会检查两侧空位，在足够通过时侧身让路。[更新记录](docs/fixes/v0.26.6.6/README.md)

**v0.26.6.5** AI 军舰受到近岸火力攻击时会优先还击。盟军驱逐舰可驶到射程内，等主炮装填完成后炮击岸上的攻击者。[更新记录](docs/fixes/v0.26.6.5/README.md)

**v0.26.6.4** 修正尤复地图金矿、宝石、矿钻和油井废墟的色板，补上油井的原版爆炸冲击环。1 倍速下，每座己方油井平均每分钟产出 180 资金。[更新记录](docs/fixes/v0.26.6.4/README.md)

**v0.26.6.3** 光棱坦克普通攻击会先寻找射程内的开火位置，可以在被友军堵住的桥段前停车攻击岸上建筑。[更新记录](docs/fixes/v0.26.6.3/README.md)

**v0.26.6.2** 减少大部队的自动 W 装配查询、重复鼠标拾取和索敌计算，验证使用三份来自 Ryzen 7 3700X 的实战存档。[更新记录](docs/fixes/v0.26.6.2/README.md)

**v0.26.6.1** 航母的大黄蜂可以从目标正上方投弹。目标提前消失时，飞机返回各自的甲板机位，航母移动中也能回收。[更新记录](docs/fixes/v0.26.6.1/README.md)

**v0.26.6** 凶残3 增加 50 级后勤、37 级兵种改造、建筑护盾与分兵回防。[更新记录](docs/fixes/v0.26.6/README.md)

**v0.26.5.1** 坦克按实际车宽判断建筑夹道，偏侧接近时可对准入口穿行，停在门内的友军按所需距离让路。[更新记录](docs/fixes/v0.26.5.1/README.md)

**v0.26.5** 新对局的后勤、档位、兵种改造和英雄训练属性加成降至原来的 1/4。遭遇战顶栏显示 AI 难度。[更新记录](docs/fixes/v0.26.5/README.md)

**v0.26.4** 北辰、铁脊的重装生存 5 级新增主炮对空，对空伤害 50%，取代额外的部署步兵碾压能力。[更新记录](docs/fixes/v0.26.4/README.md)

**v0.26.3** 围墙现在能挡住低射界步枪，破墙武器可拆墙打开缺口。[更新记录](docs/fixes/v0.26.3/README.md)

**v0.26.2.1** 六张尤复原图恢复原始矿格密度、矿钻和按包采收，修复扩展模式反复换矿和空矿自行回填。[更新记录](docs/fixes/v0.26.2.1/README.md)
**v0.26.1.1** 苏联战车工厂的标准工期从 42 秒修正为 21 秒，与盟军工厂一致。[更新记录](docs/fixes/v0.26.1.1/README.md)

**v0.26.1** 战场按住右键拖动可平移镜头，单击右键下令或取消瞄准。[更新记录](docs/fixes/v0.26.1/README.md)

**v0.26.0.2** 移除海豹部队的错误部署指令，旧存档中已部署的海豹读档后恢复移动。[更新记录](docs/fixes/v0.26.0.2/README.md)

**v0.26.0.1**：凶残 2 改为压缩最终命中伤害，养成、抽卡技能与被动共同计入；200% 起压、350% 渐近上限。894 项无窗口检查通过，新规则用于新对局。见 [更新记录](docs/fixes/v0.26.0.1/README.md)。

完成重绘、特效、攻击表现和挂件共用链路的轻量性能检查，减少正常供电建筑无效重绘、特效材质分配和弹道／挂件重复计算。见 [v0.26 检查范围](docs/fixes/v0.26/README.md)。

继续导入三张尤复原图：深度冻结、狂暴河流、魔力之魂，原图总数增至六张；均有原版预览、原始地形与矿区。见 [v0.25.82](docs/fixes/v0.25.82/README.md)。

凶残 2 的旧版养成对数盾记录见 [v0.25.81](docs/fixes/v0.25.81/README.md)；新对局已改用 v0.26.0.1 的最终伤害结算，技能和被动增伤不能绕过压缩。旧战斗存档不追改。

新增三张尤复原版导入地图及大厅预览：陆中群岛、冰河世纪、电路板；真实使用原图地形、矿区与出生区，含当前适配限制。见 [v0.25.80](docs/fixes/v0.25.80/README.md)。

凶残 2：AI 后勤 10 级、兵种改造 8 级。基础难度见 [v0.25.79](docs/fixes/v0.25.79/README.md)，对数盾已在 v0.25.81 接入。

挂件新增 XYZ 彩色旋转环、三轴角度与快捷键，三视图和存档同步。见 [v0.25.78](docs/fixes/v0.25.78/README.md)。

舰船与飞机各新增一主动、一被动普通卡，支持抽取、四级培养与模型演示。见 [v0.25.77](docs/fixes/v0.25.77/README.md)。

灰熊重绘减负与涂装参数去重，1512 项定向断言通过；整帧对照尚无稳定改善，持续行军卡顿未完全解决。见 [v0.25.76.1](docs/fixes/v0.25.76.1/README.md)。

技能培养下拉列表显示「已获得／未获得」，已获得卡牌同时显示实际培养等级 Lv.0～3；获得或升级后自动刷新并保留当前选择。见 [v0.25.76](docs/fixes/v0.25.76/README.md)。

RA3 顶部、悬浮与尾部挂件新增整体缩放和 XYZ 分轴拉伸；Shift 拖中心缩放、拖轴拉伸，三视图与战场共用保存尺寸，仍按一次调整收取 100 军需券。见 [v0.25.75](docs/fixes/v0.25.75/README.md)。

移除抽取技能被旧默认配置免费注入固有 Q 的问题；灰熊烟幕弹等须获得并装配到 W 才能使用。兼容普通单位、英雄和旧战斗存档，保留真正的原生 Q／E。见 [v0.25.74.2](docs/fixes/v0.25.74.2/README.md)。

修复英雄坦克受损残盾会恢复：受损后锁住盾量与增长，直到破碎或自然到期清零；战斗说明、天赋演示和旧存档兼容同步。见 [v0.25.74.1](docs/fixes/v0.25.74.1/README.md)。

英雄可单独装配 W 主动与被动，普通兵种装配互不影响；英雄页显示继承本体的火力、装甲改造及等级，继续与英雄训练叠加。见 [v0.25.74](docs/fixes/v0.25.74/README.md)。

遭遇战新增多桥河谷、环湖争夺、群岛登陆、运河城镇、双湾半岛、内陆矿区六种布局，含多桥、水道、驻军民居、中立油井与争夺矿区；在“战场布局”选择。使用现有 RA2 美术，属于独立编排地图，非原版地图导入。见 [v0.25.73](docs/fixes/v0.25.73/README.md)。

单位改造新增「转入涂装」，直接打开当前兵种的涂装工房；装配后返回原兵种、原滚动位置并刷新模型。见 [v0.25.72](docs/fixes/v0.25.72/README.md)。

超时空许可卡分别装在超时空突击队／超时空伊文，由普通海豹击杀／疯狂伊文引爆累计，不要求先生产超时空单位；成长表显示真实任务次数。见 [v0.25.71](docs/fixes/v0.25.71/README.md)。

建筑预约 3 级、单位预约 5 级各合并成一张升级卡，显示当前等级、当前／下一等级容量及研究费用；可在卡内选择新对局的生效等级或关闭。原有购买、价格和研究奖励进度保留。见 [v0.25.70](docs/fixes/v0.25.70/README.md)。


连锁放电改为 8 秒内持续分叉，仅前三次普通电击获得主伤增幅；第四次起按未强化主伤计算分支，持续时间移至说明末尾，演示同步。见 [v0.25.69](docs/fixes/v0.25.69/README.md)。

打开战场被动／天赋详情时暂停对局，关闭或 Esc 后恢复原暂停状态；原本手动暂停的对局继续保持暂停，详情滚动与关闭仍可操作。见 [v0.25.68.2](docs/fixes/v0.25.68.2/README.md)。


英雄血条下方增加青色“护盾 当前值／上限”，展开与收起菜单都保留，受击与恢复实时更新；零护盾显示上限，普通单位和复苏残骸隐藏。见 [v0.25.68.1](docs/fixes/v0.25.68.1/README.md)。


单兵种专属抽取卡的演示施放者改用对应单位模型，按适用单位自动同步，保留残影透明度及播放控制。见 [v0.25.68](docs/fixes/v0.25.68/README.md)。

英雄护盾改为可反复恢复：连续静止、不普攻、未受击满 3 秒，先增加最大生命 15% 的护盾，再每秒增加 5%，上限 50%；受击、移动和普攻重置等待，技能本身不打断，残盾不再锁死。见 [v0.25.67.2](docs/fixes/v0.25.67.2/README.md)。


掩护倒车支持任意方向点地，车体按原转速先转向，再沿路线倒车；保留 3 格限距、独立炮塔攻击与实际倒车后触发的回血，说明和演示同步。见 [v0.25.67](docs/fixes/v0.25.67/README.md)。

叠层天赋增加脚底分段光环与层数，青／绿／金／紫区分第 1～4 层；实战、天赋演示与相位稳流卡牌演示共用显示。见 [v0.25.66](docs/fixes/v0.25.66/README.md)。

聚焦射击改为 6 秒内武器装填缩短 20／25／30／35%，空尖弹保留单发增伤；同步防御建筑、碉堡驻军、冷却圈及射击频率对照演示。见 [v0.25.65](docs/fixes/v0.25.65/README.md)。

超时空许可任务无需先建实验室即可累计；保留间谍窃取科技的独立解锁途径，生产前置与提示按两条路线分别判断。见 [v0.25.64](docs/fixes/v0.25.64/README.md)。

英雄天赋列表「已生效」改为绿色、「待解锁」改为灰色，等级与说明保持原色。见 [v0.25.63.1](docs/fixes/v0.25.63.1/README.md)。

涂装工房记住分类、每类上次选中的单位、专属外观筛选与各单位滚动位置，退出再进自动恢复。见 [v0.25.63](docs/fixes/v0.25.63/README.md)。

英雄坦克静止护盾归入「重装生存」0 级，战术中枢保留反潜侦察；破盾增加双层扩散冲击波，演示同步调整。见 [v0.25.62](docs/fixes/v0.25.62/README.md)。

单位改造的技能成长卡片新增快速装配按钮，可直接装入 W／被动槽，显示当前装配并保持滚动位置。见 [v0.25.61](docs/fixes/v0.25.61/README.md)。

英雄护盾完全吸收时不再闪生命条或飘 0，改为明确吸收数值；详情展示当前盾量与最近一次护盾受击来源、吸收和扣血。此次未复现普通武器绕盾扣血。见 [v0.25.60.3](docs/fixes/v0.25.60.3/README.md)。

英雄天赋切换等级后从头播放，切换天赋同样重播；保留所选慢放速度。见 [v0.25.60.2](docs/fixes/v0.25.60.2/README.md)。

演示进度条点击／拖动后保持暂停，松手不自动播放；点击“继续”才恢复。见 [v0.25.60.1](docs/fixes/v0.25.60.1/README.md)。

技能品质统一黄／紫／蓝／白，只有单兵种卡标为专属；连锁放电新增主伤害成长并从强化后的主伤害派生分支。见 [v0.25.60](docs/fixes/v0.25.60/README.md)。

英雄坦克复苏残骸头顶增加剩余秒数和进度条；复活天赋演示 1× 下走完整 15 秒，暂停／拖动同步倒计时。见 [v0.25.59](docs/fixes/v0.25.59/README.md)。

右侧指令甲板增加收起／展开箭头，隐藏时生产继续，释放战场操作区域，展开保留页签。见 [v0.25.58](docs/fixes/v0.25.58/README.md)。

战场技能栏可查看本局被动、专属／英雄天赋和临时效果；设置中可修改技能与战斗指令快捷键，冲突检测、自动保存、恢复默认。见 [v0.25.57](docs/fixes/v0.25.57/README.md)。

技能卡演示随当前可抽卡池动态同步，补齐两张超时空许可的条件／进度／解锁演示，五张普通卡也可播放；等级门槛读取卡牌配置。见 [v0.25.56.1](docs/fixes/v0.25.56.1/README.md)。

五张普通技能按步兵／载具／飞机／防御建筑限制装配，仍可抽取；当前卡池统一场景图标，防御建筑支持聚焦射击与复合装甲板。见 [v0.25.56](docs/fixes/v0.25.56/README.md)及[技能卡开发规范](docs/SKILL_CARD_DESIGN.md)。

Auto W 增加局内全开／全关，保留单独兵种开关，后续生产单位与读档均继承。见 [v0.25.55](docs/fixes/v0.25.55/README.md)。

单位改造可直接切换已拥有皮肤／RA3 涂装，立即保存并更新模型预览，保持当前兵种和滚动位置。见 [v0.25.54](docs/fixes/v0.25.54/README.md)。

演示切换等级保留当前播放时刻、暂停状态及速度；新等级时长不足时停在末尾。见 [v0.25.53.1](docs/fixes/v0.25.53.1/README.md)。

新增 Auto W 战术科技：9 张 W 按条件自动施放，按兵种记忆开关；分区射击按已确认血量门槛选择侧炮副目标，搜索浮标保持手动。见 [v0.25.53](docs/fixes/v0.25.53/README.md)。

技能／天赋演示增加四档播放速度与可拖动进度条，暂停时可定位动作，切换等级同步重置。见 [v0.25.52](docs/fixes/v0.25.52/README.md)。

18 个兵种原生天赋的数值预览改为动作演示：真实单位模型、未强化对照、0～3 级切换、暂停与重播。见 [v0.25.51.1](docs/fixes/v0.25.51.1/README.md)。

新增两张史诗被动：海豹击杀解锁超时空突击队、伊文引爆解锁超时空伊文；每局重新累计，读档保留。心灵突击队暂隐藏。见 [v0.25.51](docs/fixes/v0.25.51/README.md)。

震荡脉冲修正重复投影导致的斜圈，改为 1.8 秒分层电磁波、电弧与火花渐隐；碉堡射程按确认方案调整为 0～3 级四档，最高仍为 8.5 格。见 [v0.25.50.1](docs/fixes/v0.25.50.1/README.md)。

碉堡射程迁入「单位改造 → 战斗碉堡 → 专属天赋」，保留三档射程、旧购买继承及旧对局规则。见 [v0.25.50](docs/fixes/v0.25.50/README.md)。

技能图标加入顺时针圆形冷却进度，保留倒计时；单位 Q/W/E 与磁暴线圈 W 共用显示。见 [v0.25.49](docs/fixes/v0.25.49/README.md)。

天赋改为直接解锁，优先使用已有点数和空格；满格不再买点，商店移除天赋点兑换。见 [v0.25.48.1](docs/fixes/v0.25.48.1/README.md)。

震荡脉冲仅供尤复磁爆步兵、磁暴坦克和磁暴线圈装配；磁暴线圈新增 W 释放、冷却与存读档支持。见 [v0.25.48](docs/fixes/v0.25.48/README.md)。

英雄养成与单位改造记住上次选中对象和滚动位置；单位筛选一并恢复，购买刷新保持位置。见 [v0.25.47.2](docs/fixes/v0.25.47.2/README.md)。

天赋点可在单位改造中直接购买，沿用原价，购买后停留当前兵种并刷新点数。见 [v0.25.47.1](docs/fixes/v0.25.47.1/README.md)。

后勤网络、仓储扩容、快速部署开放至 20 级，离线结算上限配套修正。见 [v0.25.47](docs/fixes/v0.25.47/README.md)。

技能卡演示入口按实际演示列表动态显示数量，移除写死的“四组／八张”。见 [v0.25.46.2](docs/fixes/v0.25.46.2/README.md)。

犀牛「余烬重钢」的沙土环绕改为共享网格，降低多车移动绘制开销；真实存档复测与限制见 [v0.25.46.1](docs/fixes/v0.25.46.1/README.md)。

技能强化迁入专属天赋，按旧等级折算；增加 MCV 车形态和警犬正面防御，取消运输养成。收割者分区射击改为 W 抽取卡，协同瞄准保留。见 [v0.25.46](docs/fixes/v0.25.46/README.md)。

灰熊／犀牛英雄 0 级追加静止蓄盾：3 秒获得 15%，此后每秒 +5% 至 50%，实际加盾刷新 120 秒；破盾对周围 2 格敌人造成 110% 主炮伤害。见 [v0.25.45](docs/fixes/v0.25.45/README.md)。

震荡脉冲改为自身攻击力的 40／60／80／100%，半径与普通美国大兵卧倒射程一致（5 格）；旧战斗保留冷却并更新倍率。见 [v0.25.44](docs/fixes/v0.25.44/README.md)。

四位英雄的专属天赋改为逐级消耗 40／120／240／400／600 战略核心，三级分支使用前三档；已有等级不补扣。见 [v0.25.43](docs/fixes/v0.25.43/README.md)。

技能卡按兵种机制重做：震荡脉冲供三个电磁兵种共用，乘员协同限定战斗要塞且不叠层，空仓返航限定入侵者／黑鹰。保留已抽卡与等级，含旧战斗迁移。见 [v0.25.42](docs/fixes/v0.25.42/README.md)。

复活演示标题、血条与倒计时改为共用战斗参数；运行中的旧游戏需完全退出再启动。见 [v0.25.41.1](docs/fixes/v0.25.41.1/README.md)。

灰熊／犀牛英雄复活改为每局一次：150% 上限残骸从半血恢复，复活后生命上限与攻击下降、移速与视野提高，并重新侦察敌方基地。见 [v0.25.41](docs/fixes/v0.25.41/README.md)。

灰熊／犀牛原版与英雄皮肤炮口校准：补齐犀牛 32 方位挂点，修复单炮受击摇晃错位，统一英雄外装原点。见 [v0.25.40.1](docs/fixes/v0.25.40.1/README.md)。

移除辐射工兵「衰变采样」，返还已分配天赋点和对应等级核心；技能强化改为每级 +0.6% 部署辐射伤害、20 级最高 +12%，旧战斗不再叠加采样。见 [v0.25.40](docs/fixes/v0.25.40/README.md)。

专属天赋升级费用递增为 40／120／240 战略核心；辐射扩散去掉原第 3 级，原第 4 级并为新满级，已有等级保留且不补扣。见 [v0.25.39](docs/fixes/v0.25.39/README.md)。

灰熊英雄「北辰」与犀牛英雄「铁脊」各生产 20 辆解锁，车厂每局自动赠送；附复活／反潜／光环／生存天赋和独立机甲皮肤。见 [v0.25.38](docs/fixes/v0.25.38/README.md)。

新增四张技能卡：连锁放电为磁爆步兵专属，震荡脉冲、接地护甲、余电疾行通用；鲍里斯养成改为缩短米格抵达等待，满级最多 50%。见 [v0.25.37](docs/fixes/v0.25.37/README.md)。

磁爆步兵新增「停火蓄电」专属天赋，四档蓄电、下次电击增伤、开火清层，支持等级说明、演示与读档。见 [v0.25.36](docs/fixes/v0.25.36/README.md)。

超级武器与战略支援成功释放后暴露来源建筑 10 秒，小地图同时提示来源和目标，存档保留剩余时间。见 [v0.25.35](docs/fixes/v0.25.35/README.md)。

机制强化的冷却／耗时改为每级缩短 2.5%，20 级最多缩短 50%；新对局生效，旧局计时保留。见 [v0.25.34](docs/fixes/v0.25.34/README.md)。

v0.25.34：辐射工兵新增「辐射扩散」，部署逐层扩大范围，最多三层，起身清空；最高级每 1.5 秒一层，满层额外半径 4 格。见[规则与验证](docs/fixes/v0.25.34/README.md)。

技能强化改为指定兵种原生机制，不再联动通用 Q 卡牌、W 和装配被动。武装直升机部署射程最多 +2 格；取消项隐藏且保留已购等级。见 [v0.25.33 完整名单与兼容规则](docs/fixes/v0.25.33/README.md)。

单位改造专属筛选已包含专属卡和专属天赋，两类单位统一前置。见 [v0.25.31.1](docs/fixes/v0.25.31.1/README.md)。

英雄训练支持长按进度条连续升级，逐渐加速至每秒一级。见 [v0.25.31](docs/fixes/v0.25.31/README.md)。

本次养成更新：普通单位改造开放 20 级，英雄数值训练改用军需券并提高后期费用；没有第二个天赋不能购买第二格。见 [v0.25.30](docs/fixes/v0.25.30/README.md)。

凶残续单修复：有预算时补足两单缓冲，生产线空闲时快速续单，减少廉价兵种兵营空转。见 [v0.25.29.1 说明](docs/fixes/v0.25.29.1/README.md)。

凶残1追加：各 AI 兵种的定制火力、定制装甲、技能强化均为 3 级，与已有 5 级后勤叠加。见 [v0.25.29 说明](docs/fixes/v0.25.29/README.md)。

新增难度「凶残1」：在凶残规则上叠加所有战斗相关后勤 5 级。见 [v0.25.28 说明](docs/fixes/v0.25.28/README.md)。

本次性能修复：战场血条与冷却圈批量绘制、小地图分频更新、战斗素材预热，减少选中、移动与交火卡顿。见 [v0.25.27.2](docs/fixes/v0.25.27.2/README.md)。

本次更新：时间书签保留期限延长至 8／9／10／11 秒，低等级短暂攻击后中断也能等到冷却结束并重连。见 [v0.25.27.1 修复说明](docs/fixes/v0.25.27.1/README.md)。

本次新增：超过 16 个选中单位按兵种合并头像和数量框，左键筛选、右键移出该兵种。见 [v0.25.26](docs/fixes/v0.25.26/README.md)。


此前修复：步兵穿过部署队友之间的安全间隙时直接通行，避免网格误判造成绕远。详见 [v0.25.25.1](docs/fixes/v0.25.25.1/README.md)。

上一版新增对手九国选择与国家特色隔离，见 [v0.25.25](docs/fixes/v0.25.25/README.md)。
当前版本 **v0.25.35**。幻影坦克折光测距仪的镜筒护板跟随阵营色，未解锁试穿与已解锁装配共用配色，暂停预览时换色也即时刷新。详见[修复记录](docs/fixes/v0.25.24.13/README.md)。持续行军时提前排除不参与避让的远处邻居，步兵三层阴影复用静态网格；详见[实测记录](docs/fixes/v0.25.24.12/README.md)。重装大兵岸防皮肤的测距背架在部署、开火时跟随逐帧身体挂点，收紧携行尺寸并降低镜头高度。RA3 天启磁力鱼叉贴身研磨的火花改为批量绘制。优化框选与移动指令响应。重叠框选复用头像、指令面板和仍选中单位的轮廓，同类已部署步兵收到移动命令时只提示一次。优化中后期海战存档的反潜探测、建筑受击时的迷雾边界计算，以及大部队移动时的寻路。坦克杀手「猎隼外骨骼」进入射程开炮时收掉尾焰，停车装填期间两侧灯管继续慢呼吸，炮管灯继续错拍跳动。优化重装大兵部署后成队齐射。已对准目标的士兵跳过重复瞄准，导弹尾迹按迷雾分段合并绘制。优化整队美国大兵选中时的战场血条旁武器冷却圈，复用已就绪图案和装填底圈，保留每个士兵自己的装填进度。优化大编队框选残血单位后的持续卡顿。血量告警只重绘面板底色和边框，大编队静止时错开单位重绘。日冕玻璃恢复三段金环和六片金箔，环面与镜叶使用 AI 拉丝金属材质。守望者与炉火待机转身时，肩甲和背包跟随各自人物动作的朝向。重装大兵的背包跟随原版肩背动作，部署镜架固定在阵地后沿。光棱坦克「日冕玻璃」的炮塔换上 AI 微型太阳，日核、日珥与柔光随蓄光和开火变化。岸防导弹手的镜筒侧板改为海军蓝陶甲、象牙白护角与三道斜向散热口。限制音效缓存并复用同型号单位的武器挂点数据。重装大兵新增折叠双目测距镜，光棱坦克新增随蓄光和射击显色的车体太阳血脉。猎隼停车交火时，涡轮在瞄准、开火和装填期间持续运转并喷出短粗蓝焰。猎隼涡轮全喷时形成短粗蓝焰，焰腹靠近喷口。猎隼灯管选中时启动，取消选中后用 3 秒逐渐减频，最终停在当时的颜色和亮度。猎隼外骨骼炮上的四根主灯管错拍心跳，侧板四灯缓慢呼吸，两处都有红蓝柔光外晕。坦克杀手「猎隼外骨骼」的涡轮起步高速旋转，蓝白火先绕一圈，再向车后喷出大尾焰。猎隼坦克杀手的主炮采用 AI 钛合金炮套与四路交错红蓝插管。猎隼两侧护板各装两根霓虹管，每根由三道带螺钉的金属抱箍连接侧板。坦克杀手「猎隼外骨骼」的涡轮叶轮、隔热环和车顶双目测距仪已换上 AI 高清材质。坦克杀手「猎隼外骨骼」新增加厚霓虹护甲和尾置涡轮，行驶时喷出蓝焰。坦克杀手可在涂装工房试穿「猎隼外骨骼」：双侧护轨甲与固定测距桥跟随原车 32 个方向。未来坦克原地掉头时双束尾焰持续点火，弯曲后逐渐回正。未来坦克转弯时，双束相位尾焰会拖出弧线，回到直线后逐渐拉直。未来坦克「相位余辉匣」换上 AI 蓝白离子尾流，尾焰不再被战场二次染成阵营色。岸防导弹手的测距架随步伐和转身轻摆，部署后镜头扫动、撑脚固定。尤复天启「北境天文台」驻停交火和装填时保持完整星环。AI 集结分开停车，战车工厂门口留出通道。皮卡丘磁暴坦克用同一套体素装甲烘出 32 个朝向，面甲和耳根随炮塔旋转。尤复天启「北境天文台」行车展开光环，停车渐收，开火仍会在上空点亮北斗。未来坦克「相位余辉匣」加长双束蓝焰，行驶时亮纹从喷口流向尾端。收割者的测风冠在可见敌方建筑的近侧地基进入射程时也会自动亮起。收割者三向测风冠会按榴弹炮射界整片亮起橙金光。幻影坦克的折光测距仪会为操控者亮灯，提示射程内出现可见敌人。重装大兵「岸防导弹手」配备八向折叠测距架、稳定臂和部署扇扫。尤复磁暴坦克「琥珀线圈」替换为「皮卡丘 · 雷霆机甲」，已购装配自动沿用。尤复天启「北境天文台」的北斗星图悬在车顶上空，涂装工房支持大图预览。天启「炉渣收集链」换用锈蚀锻钢贴图，链锤下沿带有拖磨钢痕。未来坦克「相位余辉匣」使用 AI 喷流贴图，双焰贴住喷口并随停车依次渐熄。幻影坦克「折光测距仪」换用低矮银灰镜组与青蓝镀膜镜片，镜壳适配冰蓝涂装。收割者「三向测风冠」使用 AI 绘制的军绿装甲贴图、观测镜轴承和后掠传感鳍。短局胜利无需拆除剩余防御工事。交火时完整显示迷雾边缘的大型建筑。夜班矿务采矿车的货量灯固定在车顶，始终从左向右显示。幻影坦克和收割者已装配的专属顶部装饰可在读档后恢复。收割者的三向测风冠贴合机体顶甲，随主体起伏。RA3 天启的炉渣收集链现在随车拖地，转弯甩尾，刹停后逐节停稳。尤复光棱坦克、重装大兵、磁暴坦克和天启各新增一款专属皮肤，可在涂装工房试穿。RA3 未来坦克、天启、幻影和收割者各新增一款专属装饰，可在涂装工房试装。幻影坦克「假象转移」的破隐首发增伤限入隐后 10 秒内触发。未开放专属天赋的兵种无法购买天赋格。灰熊「掩护倒车」开始后持续回血 3／4／5／6 秒，停车后继续回血。扩展模式新增灰熊「掩护倒车」、超时空军团兵「时间书签」、犀牛「破墙榴弹」与辐射工兵「衰变采样」四项尤复单位天赋。顶部装饰「冰晶棱柱」新增沿晶体棱线向外衰减的冰蓝光晕。单位改造可直接播放当前兵种专属技能卡的逐级演示。英雄养成页支持逐级播放随行护卫与战场生存演示。未来坦克 X-1 的中子球波及旁敌时会保持有效主目标与「相位稳流」层数。单位改造支持按专属卡筛选兵种，查看专属图标、逐级成长表并原地升级。待命单位遭到射程外攻击时可有限追击。单位改造的 W 和被动列表用金色星徽标出专属卡。装饰位置编辑器新增正视、侧视、俯视三面同步对齐预览。技能培养可切换查看每张抽取主动与被动卡的 0～3 级完整说明。涂装工房的空挂件槽会灰置「调位置」。RA3 幻影坦克「假象转移」按卡等级使用 30／28／26／25 秒基础冷却。RA3 天启「炮座齐校」按卡等级使用 24／23／22.5／22 秒基础冷却。驱逐舰「搜索浮标」按卡等级使用 32／30／28／25 秒基础冷却。「接敌通报」首次标记后按卡等级冷却 30／28／25／22 秒。相位稳流在 3 级静止集火 9 秒后，主炮对主目标增伤 57%。通用技能卡合计保留 5 张，培养列表分开显示通用卡和 8 张阵营专属卡。英雄好感度每级发奖，英雄养成可分页预览 1～200 级奖励。守望者与炉火新增可独立培养的「战场生存」，逐级抵抗特定致命攻击、碾压和超时空擦除。英雄火力与生命分别训练，满级额外 +300% 火力、+500% 生命。守望者与炉火出厂带同型步兵护卫，英雄自身射程增加一格。英雄养成优先打开最近解锁或出厂的英雄，未解锁英雄排在后面。灰熊「钴蓝白瓷」停车后晶化逐渐褪去。RA3 装饰可绑定活动部位并调整俯仰，每次保存有变化的槽位收取 100 军需券。涂装工房可在独立三维界面拖动挂件位置，保存后用于战斗。犀牛「斜甲迎击」首次起步后维持 2 秒正面防护，并按卡等级加速。接敌通报可标记任意敌方单位，随目标移动共享视野。补齐围墙与战略支援无窗口回归。天启「炮座齐校」随卡等级延长窗口并提高强化发数。修复无窗口回归卡住，复验战机返航补弹和 C4 进出建筑。双脊箭纹停车时在本车留存的最远轮印上插箭。修复占领敌厂后的生产、兵营偷科技解锁与六种武器开火音效。四组阵营的八张技能卡已接入抽取、培养、装配和战斗。降低大编队选中时的头像与射程圈开销。守望者与炉火的专属装甲随步兵八向转身，原版枪口火光增加淡色余辉。修正范围友伤、雷达渗透、唯一建筑与战略支援充能。「夜班矿务」提亮矿车与精炼厂的钢板、反光条和作业灯。技能卡池每日可免费单抽一次。驻防档位逐级永久升级，收益与加成自动使用最高已解锁档。RA3 工房可按兵种微调顶部、悬浮及尾部挂件的位置。工房和英雄养成显示各款皮肤与特效的简介。蓝电回旋的热浪可折射建筑表面，蓝焰仍贴在地面。停车箭改用实物长弓箭照片贴图。双脊箭纹的停车插箭换成木杆、钢镞与绑线羽尾，落地后箭头入土、箭杆轻颤。RA3 天启「蓝电回旋」命中后形成升起的热扭曲，贴地蓝焰环逐渐熄灭。RA3 整机涂装只保留冰蓝，双脊箭纹车辆停车时在车辙末端留下一支插地箭。尤复通用迷彩只保留雪地，单位专属皮肤照常装配。天启「蓝电回旋」地面扭曲延长 1.5 秒并扩大，命中建筑时沿迎弹侧地基边缘展开。鲍里斯标定命中即派米格，可改派尚未投弹的飞机。武装直升机按原动画速率展开和收炮。基洛夫从吊舱垂直投弹，坠毁保留军衔弹头并区分陆地和水面音效。冰晶棱柱新增青白辉光、晶尖星芒和浮动的钻石光粒。工房挂件点选即试穿，轮胎印预览可关闭，恢复原版会清除样条。天赋升阶和英雄训练直接消耗战略核心。RA3 轮胎印按底盘适配，收割者等步行机甲不再显示轮胎印。可从主菜单或驻防基地进入每日任务，查看三项钻石任务和今日到账进度。英雄养成独立成页，可从主菜单直接进入。GM 可发放钻石，通用卡池保留五张普通品质卡。RA3 涂装工房合并为整机涂装，一次选择同步车身和武器。守望者和炉火加入专属装甲挂件，可在单位改造中试穿。全部技能卡统一为 0～3 级，驻防技能卡池新增四组阵营卡的逐级演示。V3 和无畏导弹离架或在架上被拦截后开始补弹，无畏两架独立。巨型乌贼可抓住探测到的潜艇、拳击海豚，声波驱离后浮出水面 10 秒。驻防加入钻石日常、品质技能卡池与两名步兵英雄，详见[养成与专属设计](docs/PROGRESSION_DESIGNS.md)。减少持续移动和推屏时的重复寻路、迷雾与小地图绘制开销，加快建筑落地后的通行区域更新。优化大地图移动中的视野刷新、潜水单位可见性、编队寻路及镜头边界计算。工房可试穿未解锁皮肤并预览移动中的车辙，光棱坦克「蓝红交替」新增折射光束与命中碎晶。灰熊「钴蓝白瓷」随移动晶化，犀牛「余烬重钢」移动时带沙土环，受炮击时闪出金属护壁。熔芯双响升起一朵小蘑菇云，时间断层显示擦除倒计时和完成钟印，再入流星落地后向四周散出流星并组成随机星座。尤复新增三款武器外观：天启「熔芯双响」、超时空军团兵「时间断层」、V3 与无畏共享的「再入流星」。台风潜艇「静默声呐」命中后会从水中浮现克苏鲁幻影。RA3 天启坦克「蓝电回旋」在命中收尾时会扭转着弹点的地纹，再收束复位。涂装工房新增灰熊坦克「钴蓝白瓷」和犀牛坦克「余烬重钢」，各需 1200 军需券。驻防基地新增技能卡池，所有通用 W 主动与被动都需抽取解锁；单位改造只列出盟苏可生产的兵种。台风潜艇「静默声呐」新增发射光环、双色螺旋尾流和命中后收束的深海透镜。累计研究 3 项科技可解锁 RA3 通用尾部挂件「琥珀尾标」，5 项可解锁地面载具轮胎印「双脊箭纹」。每个地图布局和大小组合记住上次所选国家，并分别保存各国在这张地图上的阵营色。RA3 涂装工房的徽贴和顶部配件合并为一个「顶部装饰」槽。RA3 外观按累计遭遇战胜场获取，40 胜获天使翼，50 胜获恶魔翼。RA3 天启「蓝电回旋」主炮采用宽幅分叉蓝焰，并在喷焰收束后留下一缕蓝灰尾烟。苏联海蝎也可装配共享的「像素 BLAST」。工房按外观名称共享购买和胜利解锁资格，同名外观在所有适用单位与建筑上通用。涂装工房支持用军需券永久购买共享外观，困难和凶残遭遇战胜利可解锁尤复迷彩。地面部队按最近的建筑地基边缘判断射程，从当前一侧接近；自爆卡车靠近车身或地基即可引爆。台风潜艇「静默声呐」新增命中水花、飞溅水滴与上浮余泡。苏联矿场受损后保持阵营色。「LOVE & PEACE」自爆特效新增大爱心收尾。RA3 天启的「蓝电回旋」使用蓝白粒子炮焰与回旋电弧冲击波。AI 自爆卡车在己方建筑的防守范围内，或爆炸会波及己方建筑地基时，禁止主动引爆。工程师占领科技钻油井后，所属方可按普通建筑的邻接距离在附近放置建筑；选中己方油井可查看覆盖范围。涂装工房可按「仅看有专属外观」筛选单位与建筑。模型预览悬停时继续旋转，左键点击暂停。光棱等弹头没有指定死亡动画时，致命一击现在会正常移除单位的战斗资格并结算击杀。科技树新增五级「单位预约」，每座生产建筑最多可排 81 个单位订单。苏联武装直升机、盟军夜鹰完全落地后，恐怖机器人可以钻入，RA3 天启的磁力鱼叉可以钩住并拖动。盟苏建造场的视野半径从 8 格提高至 12 格，玩家和 AI 在两种模式下使用同一规则。涂装工房新增矿车与精炼厂的「夜班矿务」、台风潜艇「静默声呐」和建造统计。被寄生车辆进厂并首次成功维修时，在车身上播放恐怖机器人的尤复销毁动画及音效。核弹发射井按当前井盖、塔身和弹体的可见位置响应攻击，侧面地基纳入寻路和碰撞。RA3 天启坦克主炮可装配「蓝电回旋」。左上角独立显示敌方战略武器的倒计时、暂停或就绪状态。成功释放时显示武器名、播放警报并在小地图标出目标。苏联防空履带车与防空炮可分别装配像素 BLAST 命中特效。恐怖分子和自爆卡车可在工房装配「LOVE & PEACE · 爱心爆破」。已占领的钻油井可用扳手维修。钻油井右侧抽油机的底座现在计入碰撞和寻路。工程师可以右键底座或可见摆臂下达占领命令。尤复磁暴坦克的电弧随炮塔转向，从放电组件发出。磁暴步兵的电弧从手持武器的放电端发出。未占领的科技钻油井显示为灰色。防御建筑支持手动指定目标，驻军战斗碉堡可对地强攻。美国空指部可呼叫 8 名美国大兵伞降。工房预览暂停时也会立即显示更换的挂件。修正预览模型左右拖动的转向。修正尤复武装直升机和基洛夫转向时预览裁边。修正核弹发射井展开时地基和阴影重叠。工房和单位改造中可点击暂停模型，按住左键左右拖动查看朝向，静置 5 秒后归位续转。涂装工房可按单位或建筑切换武器特效并试放。尤复幻影坦克停车后可随机伪装为四种树木。盟苏舰艇可右键己方船厂进坞维修。单位改造提供动态模型与天赋演示，菜单选择阵营色，涂装工房可为尤复单位换整套皮肤、为 RA3 单位装配独立涂装和挂件。版本号与每次更新内容见[更新日志](docs/CHANGELOG.md)。按版本查阅具体修复请看[修复版本 README 索引](docs/fixes/README.md)。

武器涂装默认全军衔共用同款特效，升到三星后仍使用已装配的外观。只有特效说明单独列出三星版本时才切换。伤害、射速和精英武器按各单位的军衔规则结算。

RA3 差距补齐：幻影英雄二次散射、附加模型特效与伪装变体；炮艇独立炮位、曲线炮弹、坠毁伤害与冲击。原版来源、验证及仍属引擎适配的部分见 [补齐记录](docs/RA3_COMPLETION.md)。

遭遇战 AI：大兵／重装大兵自动部署与起身续行，普通／困难按矿区扩建矿场和补足矿车；断矿救急补助有整局上限。策略与适配边界见 [AI说明](docs/SKIRMISH_AI.md)。

尤复死亡与逃生：补建筑摧毁／出售出兵、完整步兵死亡动作、原版爆炸和建筑碎片、民居废墟；现已接车辆体素碎块、Crewed驾驶员逃生、死亡武器与碎片溅射，支持暂停和中途存档。来源、回归与适配边界见 [死亡与逃生对照](docs/YR_DEATH_AND_SURVIVORS_AUDIT.md)。

设置内可选择全屏／窗口及 720p、900p、1080p、1440p、2160p 窗口尺寸，选择自动保存到本地。默认 1440p 窗口，超出屏幕时按比例缩小；旧版保存的全屏标记不再自动恢复，保留已选分辨率。仍可手动选择全屏或按 F11 切换，新选择会记忆。界面维持原操作比例，不更改 Windows 显示设置。

RA3 起义：新增未来坦克 X-1、先锋武装炮艇，以及盟军基地高级／最高许可；作战实验室兼作防卫局。操作、来源和移植边界见 [RA3 移植说明](docs/RA3_PORTING.md)。

单位测试：主菜单 **后台 → GM 控制台 → 进入单位测试场**，或战斗按 **Ctrl+G**。支持中文搜单位、敌我生成、军衔／血量、重置冷却／弹药及静止靶标；对照与边界见 [Upheaval 与 GM 说明](docs/RA3_UPHEAVAL_GM_AUDIT.md)。

阵型移动：选中单位，在目标地面同时按住鼠标左右键。左右拖动旋转，向上拖展开队列，向下拖收窄；绿色半透明单位模型预览各自的站位和朝向。松开双键执行，Esc 取消。

强制攻击：选中作战单位或防御建筑，按住 **Ctrl＋左键** 指定友军、敌军或地面；**S** 停止，右键移动可改令。保留原武器射程、弹药和冷却限制；Ctrl＋右键或 X 可下达攻击移动。按住 Shift 可混排移动点和攻击目标，已阵亡的目标自动跳过，最后一个攻击目标阵亡后停下。

主动进攻：选中单位后按 **V**，直接切到自由开火并解除原地警戒；保留移动、手动攻击指令和卧倒／部署状态。重复按保持主动进攻，**S** 停止后恢复自动防卫。在「战斗快捷键」中可修改绑定；旧配置已占用 V 时会为新指令选择未占用键。

本地开发入口：`iron_tide/project.godot`。双击 `iron_tide/启动游戏.bat` 运行。
从主菜单进入战役选择，顶部可选择 **RA2 机制对照（开发中）** 或 **Iron Tide 扩展**。
旧 Chatbox 沙盒保留，后续开发以本目录为准。

## 源码与运行资源一起交付

本仓库同时管理源码和当前运行所需的资源。首次克隆后无需另行合并资源包；
Godot 引擎和玩家存档不包含在仓库内。
安装 Godot 4.7.2 后，双击启动脚本会先自动导入资源、刷新脚本类注册，再启动游戏。
准备失败会显示错误与日志位置，不继续打开游戏；首次导入需要稍等。日志在 `%LOCALAPPDATA%/IronTide/startup-logs/`。
启动脚本默认使用 Windows 用户目录下的 Godot，可通过 `IRON_TIDE_GODOT` 指定本机引擎路径。 资源仍由编辑器导入；本机存在匹配且与 project.godot 同目录的 `iron_tide/IronTideRuntime.exe` 时优先用它运行游戏。可用 `IRON_TIDE_RUNTIME` 选择同目录运行时；显式指定 `IRON_TIDE_GODOT` 时保留原覆盖行为。

已纳入 Git：`iron_tide/assets/` 中的运行贴图、语音、音效和两首阵营战斗音乐，
`iron_tide/data/ra2/`、`ra2_allied.json`、`yr_allied.json`、`yr_robot.json`，以及工具所用调色板。
Godot 的 `.import` 文件是资源导入设置，一并保留；`.godot/` 导入缓存由本机生成。
未使用的三段音乐样本、原始 MIX、参考仓库、RA3 SDK 和提取中间文件继续排除；重建素材需另行准备输入。
资源按原始字节保存，使用普通 Git，无需 Git LFS 或额外压缩包。

v0.2：己方单位默认原地还击；G 警戒主动攻击射程内敌人，S 停止恢复默认，警戒按钮使用尤复图标。数值规则更新后请开新局；旧战斗存档可能被既有规则兼容检查拒绝，局外养成保留。

近期功能：F5 快速保存，F9 打开存档；矿车固有技能 Q 开关空闲自动采矿。
详情见 [存档说明](docs/BATTLE_SAVES.md)、[矿车经济](docs/CHRONO_MINER_ECONOMY.md)、
[DLC 规划](docs/DLC_ROADMAP.md)。DLC 单位目前仍为规划。

## 已确认的方向

保留 Godot；独立实现 RA2 对应机制并逐项核对，不整库翻译参考源码。
RA2 模式关闭局外养成、自定义技能和扩展结算；原波次战役、虫群、抽卡与养成继续属于扩展模式。
RA2 遭遇战可选择盟军国家或苏俄，可与盟军或苏联 AI 交战。苏联可建造基地、经济设施与防御工事，训练基础陆军和磁暴步兵。步兵可进驻战斗碉堡，磁暴步兵可为线圈充能。差异与后续顺序见 [机制对照](docs/RA2_PARITY.md)。
本轮通过项、修前证据与验收边界见 [验证记录](docs/VERIFICATION.md)。
当前优先处理 [画面与操作手感：60 项整改清单](docs/VISUAL_AND_CONTROLS_BACKLOG.md)。

## 科技树（局外养成）

主菜单点击“科技树”，或进入“驻防（老家）”切换“科技树”页签。
苏联碉堡射程可在科技树逐级研究，三档分别需 1200、2400、4800 军需券，满级对地射程 8.5 格。
建筑预约分三级：I / II / III 分别需 1200 / 2400 / 4800 军需券，逐级研究；矿场矿车制造为独立分支，需 1200 军需券。研究永久保存，重复点击不再扣费。
价格配置在 `iron_tide/data/meta.json` 的 `technologies`。解锁保存于局外存档，只在扩展模式新对局启用；
RA2 不加载永久养成，读取旧对局沿用当时的科技状态。当前矿场制造的调试开关仍可临时绕过，界面会注明，不能视为永久拥有。
建筑预约未解锁时建筑/防御各一项，完成并放置或取消后继续；逐级解锁后每类容量为 9 / 18 / 27 项，已就绪项目也占容量。局内 GM 授予仍仅作用于当前对局。

## 矿车与矿场

新建矿场展开完成后，免费赠送 1 辆超时空矿车并自动采矿，不需要研究科技。出口受阻时等待，读档不会重复赠送；开局预置矿场保持原有矿车配置。

选中已建成的己方矿场，在左侧面板点击“制造矿车”。每座矿场同时制造一辆，
沿用该模式现有价格与生产时间，随进度扣费；缺钱暂停，取消返还已付费用。
出口堵住时保留成品，腾出空间后出车并自动采矿。战车工厂也可生产矿车；矿场入口作为独立科技，当前调试默认解锁。
这是用户指定、两个模式共用的定制规则，不作为原版 RA2 一致性结论。

矿车行驶时车头朝前，抵达矿场固定卸矿口外侧后转向、短距离倒车入库。
手动移动或重新指定矿点会解除旧的倒车状态与路径；矿场不可用时保留货物等待。
修改脚本后须关闭旧游戏，再通过原启动入口重开。用户已确认矿车正常前进、仅在矿场门口倒车；
矿场制造按钮的实际体验仍待确认。

## 海空运输与生产经济

选中地面部队，右键己方运输艇或运输直升机即可登载；选中运输工具按 **D** 卸载。
运输艇可跨越岸线，卸载点受阻或位于深水时乘员留在船内。运输艇有 12 个容量，
普通步兵占 1、坦克占 3；直升机有 5 个容量，不能装坦克。运输工具被摧毁时乘员一并损失。

入侵者、黑鹰打完一轮自动返场补弹，也可按 **D** 返场。每座机场提供 4 个停机位，
已造飞机和排队订单共同占用容量；机场缺电暂停补弹，机场被摧毁会寻找己方其它空位。
航母使用 3 架真实舰载机出击、投弹、回舰和补充损失，不再以舰体直接造成代替伤害。

盟军遭遇战 AI 通过矿车卸矿获得资金，经实际工厂付费生产，缺钱暂停，缺少前置建筑不能生产。
敌我电力与资金分开计算；AI 可以补矿车、补电厂并按科技顺序扩建。扩展虫群仍使用原孵化规则。
海空动作与机制是本工程的独立适配；旋翼、飞行路径及停机布局尚不代表原版逐帧一致。
自动验证与实际体验分别记录，本批表现状态为 `pending_user_visual_confirmation`。

## 目录

- `iron_tide/`：游戏工程、运行数据、现有本地资源、回归测试。
- `iron_tide/scripts/rules/match_rules.gd`：独立的模式规则边界。
- `ra2pipe/`：已有 INI/CSF 导出与美术工具；`paths.mjs` 统一路径。
- `tools/`：数据校验、资源完整性检查、缺失贴图恢复工具。
- `docs/history/`：接管前文档，仅作历史线索，旧完成状态不能替代现行回归。
- `refs/`、`extracted/`：本地参考材料和游戏数据，不参与源码发布。

## 本地验证（PowerShell）

盟军新能力的操作、资源要求和适配边界见 [ALLIED_ABILITIES.md](docs/ALLIED_ABILITIES.md)。
本批需要更新资源包中的 `data/ra2/allied_capabilities.json`、IFV 替换炮塔、TREE01 与 SNIPE 序列。

要求 Godot 4.7.2、Node.js 22、Windows PowerShell/PowerShell 7、robocopy。
从本目录执行：

```powershell
& .\iron_tide\tests\run-navigation-building.ps1 -Suite rules_mode_regression -FreshImport
& .\iron_tide\tests\run-navigation-building.ps1 -Render
& .\tools\validate-data.ps1
node .\tools\check-assets.mjs
```

场景回归自动复制工程、使用独立用户目录，不写玩家原存档。`-FreshImport` 不复制 `.godot`，
用来证明源码资源能够重新导入。输出默认位于系统临时目录，命令返回具体报告路径。
`-Godot` 可指定引擎路径，`-RunRoot` 可指定新的外部报告目录。

## 数据与资源

导表路径相对脚本文件定位，不依赖当前终端目录或 Chatbox 沙盒。可覆盖：

- `IRON_TIDE_PROJECT`：输出 Godot 工程目录。
- `RA2_INPUT_DIR`：本地 INI 目录（默认 `extracted/`）。
- `RA2_CSF`：本地文字资源文件。
- `RA2_MIX_DIR`：自行提供的本地 MIX 目录，只有提取资源时需要。

`build.mjs` 输出原始规则；`faction.mjs` 仍包含历史扩展适配（如三倍建筑血量、简化移动单位换算）。
RA2 模式通过独立规则层覆盖已核对的字段。不要把适配器输出当成已完整还原的原版机制。
数据校验入口只在隔离副本生成，确认产物后再按实际需求更新游戏数据。

地面载具现使用 32 方向体素图集（灰熊、FV、光棱、幻影、坦克杀手、机器人、超时空矿车、基地车）。
若重新运行旧的 8 方向基础导出，须再运行 `node ra2pipe/vehicle_surfaces.mjs <本机尤复目录> <新的外部输出目录> all`，
该入口同时重建 FV 三种乘员炮塔，不再叠跑旧点投影导出器。核对候选的车体/炮塔/阴影、细节图与 `unitweapon` 炮口元数据后一起更新，
不要只替换 PNG。`vehicle_motion_regression`、`unit_muzzle_regression`、`miner_heading_regression` 使用 `-Render` 验证方向与点击几何。

原工程有 59 张 PNG 原文件缺失。本次从已有本地 Godot 缓存恢复并核对像素往返一致，
并重新生成美术索引，接回 33 个生产图标（生成前后玩法数据逐字段一致）；
不声称恢复了原 PNG 压缩字节。当前恢复后的原文件与元数据已纳入 Git，克隆后可在本机重新导入。

后续从原有本地 MIX 素材恢复了 4 张工厂门、20 张建筑动画及其所需的 6 张主体；
元数据与已有 JSON 一致，已完成当前启动目录的资源导入。当前目录的建筑动画引用缺图为 0，
又恢复 15 个单位、3 个建筑主体，以及 8 张阴影、1 张炮塔和 3 份步兵动作帧表。
巨炮与爱国者也已接入底座、独立炮塔/炮管、32 方向取帧、建造预览与炮塔像素点击。
这两类防御塔现在按速度转向、对准后开火；弹体和巨炮火光从模型炮口出现。
巨炮另已接入炮管回缩、停留与复位；灰熊/光棱/多功能步兵车改为转向限速后再判断发射，
连发复查目标与距离。自动回归通过，用户尚未体验确认。
后续校正灰熊/FV/光棱/幻影/坦克杀手的车体与炮塔朝向，发射使用本地模型炮口，
独立炮塔和炮管可以按可见像素点选；幻影、坦克杀手须先转动车体再开火。
坦克杀手主体/阴影图集已从本地源模型重建，修正图像高度与帧描述不符的问题。
战车工厂、矿场、维修厂已补入遗漏的 BibShape 底座，工厂生产结构不再把受损/阴影帧当开门帧。
范围伤害已修正阵营组方向；双方实际开火、伤害、建筑放置/出厂等六组共 820 项回归通过，
实际表现等待用户选择题反馈。详见 `docs/VERIFICATION.md` 的“生产建筑缺部件与敌方攻击不扣血”。
随后补回 12 个海空军、船坞与超武原始图标，生产栏、队列及选中头像共用；
676 项图标/输入与布局断言通过，用户已确认图标清楚且对应正确。
当前 RA2 目录的 47 个条目均有主体素材；仍有 15 个历史/扩展主体和 17 个图标使用占位。
这不代表原版动作、转速、后坐力或武器机制已经全部对齐。
驱逐舰的两个目录条目仍使用程序化阴影。不能视为全量美术恢复。详见资源盘点与验证记录。

## 来源边界

参考版本、许可证事实及历史资源来源见 [来源记录](docs/SOURCES.md)。
本次源码交付不新增整体开源许可证；独立资源包与原始参考材料的来源、使用范围分别记录。
