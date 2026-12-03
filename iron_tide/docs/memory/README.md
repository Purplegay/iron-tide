# Iron Tide 项目记忆

- v0.38（2026-12-03）Windows 打包验收 tools/package_smoke.gd 改用 has_3d_map、_resolve_asset 和 _resolve_struct_folder，读取无限岛地图 ID 和图集行列（7×6，42 层），取代旧接口、地图私有纹理路径和固定 16 层检查。复用 20261203-223756-c33747 的 EXE、PCK 与存档，后台 --headless --fixed-fps 60 复测 1472/1472 通过，含两项 Mipmap、173 张地图和读档模拟。报告在该构建的 recheck-225454/smoke.json。未重新导出、生成 ZIP 或目检。

- [v0.38 RA3 与 CNC4 单位、建筑、死亡特效分派及混编验证](SESSION_2026-12-03_RENDER_SPLIT.md)

- [英雄与皮肤设计](../skills/hero-skin-design/SKILL.md) · [v0.38 高清模型、贴花、法线、反射与霓虹辉光验收](../skills/hero-skin-design/references/ra3-visuals.md)

- [v0.38 RA3 建筑与单位条件特效](SESSION_2026-12-03_RA3_STAGE_PARTICLES.md)
- [v0.38 起义精炼厂赠车出生位置](SESSION_2026-12-03_ISLE_ORE_SELECTION.md)
- [v0.38 RA3 双向模式与矿车装甲](SESSION_2026-12-03_RA3_MODE_VISUALS.md)

- [v0.38 步兵渡水动画](SESSION_2026-12-03_INFANTRY_SHORE.md)

- [v0.38 起义海矿水面显示与去重](SESSION_2026-12-03_RA3_SEA_ORE.md)

- [v0.38 GDI 采矿与 CNC4、RA3 鼠标交互](SESSION_2026-12-03_GDI_RA3_MOUSE.md)

- [v0.38 两代兵营、船厂和红警 3 车厂出场](SESSION_2026-12-03_PRODUCTION_DEPARTURE.md)

- [v0.38 3D 地图单位状态标记](SESSION_2026-12-03_3D_UNIT_MARKERS.md)

- [v0.38 苏军建筑外墙和屋顶黑块](SESSION_2026-12-03_RA3_BUILDING_INTERIOR.md)

- [v0.38 跨游戏飞机待命、双刃接送与米格返航](UNITS.md#v038-跨游戏飞机待命2026-12-03)

- v0.38（2026-12-03）3D 战场选中提示更新。此前记录中的红绿选中圈和悬停圈已取消。仅移除 ra3_world_3d_stage.gd 中单位与建筑两处 feedback.draw_ring 调用，保留拾取、描边、范围和冷却显示。源码复核两处调用均已移除。无限岛无头回归 95 项通过，1 项 ORCA 深海高度断言失败，未目检。

- [v0.38 机场围栏外误选与建筑射线检测](SESSION_2026-12-03_BUILDING_PICK.md)

- [v0.38 CNC4 原版维修光束及全阵容复查](SESSION_2026-12-03_CNC4_REPAIR_NATIVE_FX.md)

- [v0.38 苏军机密协议 EVA](SESSION_2026-12-03_RA3_PROTOCOL_EVA.md)

- [v0.38 起义地图光照、C&C4 与 RA3 四图 GPU 对照](SESSION_2026-12-03_RA3_MAP_LIGHT.md)

- [v0.38 RA3 建筑出售动画](SESSION_2026-12-03_RA3_BUILDING_SALE.md)

- [v0.38 GDI AI 禁墙与派系回切](SESSION_2026-12-03_GDI_AI_CLASS.md)

- [v0.38 起义矿场吸附、开局赠车和自动回款](HANDOFF_2026-12-03_RA3_INFINITY_ISLE_3D.md)

- [v0.38 CNC4 单位技能范围与支援预览](SESSION_2026-12-03_CNC4_UNIT_RANGE.md)

- [v0.38 GDI 遭遇战指挥点](SESSION_2026-12-03_GDI_COMMAND_POINTS.md)

- [v0.38 恐怖机器人寄生颠簸](SESSION_2026-12-03_DRONE_3D_ROLL.md)

- [v0.38 GDI 全员攻击特效与缩放验收](SESSION_2026-12-03_GDI_ATTACK_FX_45.md)

- [v0.38 GDI 指挥官 15 项科技及验收](SESSION_2026-12-03_GDI_RESEARCH_15.md)

- [v0.38 CNC4 指定维修、自动回血与光束](SESSION_2026-12-03_CNC4_REPAIR.md)

- [GDI 指令甲板职业筛选](SESSION_2026-12-03_GDI_DECK_CLASS.md)

- [2026-12-03 · v0.38 C&C4 GDI 模型层、发光与受损](SESSION_2026-12-03_CNC4_GDI_MATERIAL_LAYERS.md)

- [RA3 三维地图移动虚线裁剪](SESSION_2026-12-03_RA3_ROUTE_CLIP.md)

- [七档遭遇战 AI 与原版小队指挥权](SESSION_2026-12-03_YR_SEVEN_DIFFICULTIES.md)

- [起义三维遭遇战冰崖与无损贴图](SESSION_2026-12-03_RA3_CLIFF_LOSSLESS.md)

## 按问题查阅

- [2026-12-03 · v0.38 起重机并行施工和建筑材质](SESSION_2026-12-03_RA3_CRANE_AND_SURFACES.md)

- [2026-12-03 · v0.38 维修机点选、残骸互撞和内爆波场](SESSION_2026-12-03_RA3_DRONE_PICK_AND_WAVES.md)

- [2026-12-03 · v0.38 苏联维修无人机、内爆与残骸接触](SESSION_2026-12-03_RA3_REPAIR_FLEET.md)

- [2026-12-03 · v0.38 双视角支援与苏联建筑状态](SESSION_2026-12-03_RA3_SUPPORT_AND_BUILDING_STATES.md)

- [2026-12-03 · v0.38 苏联与盟军材质及苏联支援表现](SESSION_2026-12-03_RA3_MATERIAL_AND_SUPPORT.md)

- [2026-12-03 · v0.38 苏联磁暴线圈与科技单位](SESSION_2026-12-03_RA3_SOVIET_COIL_AND_TECH.md)

- [2026-12-03 · v0.38 C&C4 GDI 全 46 单位/防御建筑产线、15 项指挥官支援技能与四项核心机制补全](SESSION_2026-12-03_CNC4_GDI_FULL_ROSTER_AND_POWERS.md)

- [2026-12-03 · v0.38 苏联科技线](SESSION_2026-12-03_RA3_SOVIET_TECH.md)

- [2026-12-03 · v0.38 苏联指挥官协议与原版 APT 界面](SESSION_2026-12-03_RA3_SOVIET_PROTOCOLS.md)

- [2026-12-03 · v0.38 CNC4 打 RA2 飘零、实发与击杀时间](SESSION_2026-12-03_CNC4_CROSS_FIRE.md)

- [2026-12-03 · v0.38 GDI 援军头像、任务及 64 章档案](SESSION_2026-12-03_GDI_STORIES.md)

- [2026-12-03 · v0.38 IFV 卸载回归 6 项失败与英雄卡装配空键报错修复](SESSION_2026-12-03_IFV_UNLOAD_REGRESSION_FIX.md)

- [2026-12-03 · v0.38 远征后期 GDI 开局援军](SESSION_2026-12-03_EXPEDITION_GDI_PATROL.md)

- [2026-12-03 · v0.38 苏联 T1 移动与混音](SESSION_2026-12-03_RA3_SOVIET_T1_MIX.md)

- [2026-12-03 · v0.38 苏联 T1 动作音效](SESSION_2026-12-03_RA3_SOVIET_T1_ACTION_AUDIO.md)

- [2026-12-03 · v0.38 远征五张 3D 地图与任务投影](SESSION_2026-12-03_EXPEDITION_3D_MAPS.md)

- [2026-12-03 · v0.38 苏联 T1 跨岸与施工](SESSION_2026-12-03_RA3_SOVIET_T1_SHORE.md)

- [2026-12-03 · v0.38 CNC4 指挥官经验、试用与远征中继站](SESSION_2026-12-03_CNC4_GROWTH_RELAY.md)

- [2026-12-03 · v0.38 苏联 T1 水陆采矿](SESSION_2026-12-03_RA3_SOVIET_T1_ECONOMY.md)

- [2026-12-03 · v0.38 3D 战场目标变色与残影](SESSION_2026-12-03_3D_STAGE_STATUS.md)

- [2026-12-03 · v0.38 苏联 T1 技能音效和画面](SESSION_2026-12-03_RA3_SOVIET_T1_FEEDBACK.md)

- [2026-12-03 · v0.38 苏联 T1 切换技能与读档](SESSION_2026-12-03_RA3_SOVIET_T1_MODES.md)

- [2026-12-03 · v0.38 牛蛙弹射、镰刀跳跃和读档](SESSION_2026-12-03_RA3_SOVIET_T1_038.md)

- [2026-12-03 · 苏联 T1 原版 XML、技能、施工和两栖复核](SESSION_2026-12-03_RA3_SOVIET_T1_XML.md)

- [2026-12-03 · 苏联（RA3）T1 建筑、单位和尤复地图兼容首版](SESSION_2026-12-03_RA3_SOVIET_T1.md)

- [2026-12-03 · GDI 采集站、无人机、地图经济和 AI 分矿](SESSION_2026-12-03_CNC4_MINING.md)

- [2026-12-03 · C&C4 GDI 的 22 个对象、EA 指令、局外授权、局内升级与 GPU 验证](SESSION_2026-12-03_CNC4_XML_PARITY.md)

| 想查什么 | 从这里读 |
| --- | --- |
| 接手存档 1 的 3× 优化，从哪开始？ | [性能交接、复测命令和下一处索敌热点](SESSION_2026-11-27_PERFORMANCE_HANDOFF.md) |
| 单位成长和护送更新的实测热点在哪里？ | [成长资格、护送更新与 3× 验收](SESSION_2026-11-27_UNIT_GROWTH_HOTSPOTS.md) |
| 存档 1 的 3× P95、静止重绘、187 项与额外 40 项失败修到哪里？ | [绘制与计算优化、远征和遭遇战回归](SESSION_2026-11-27_IDLE_RENDER_AND_REGRESSIONS.md) |
| 遭遇战与远征接入了哪些尤复小队、建造和反击规则？ | [全局 AI、远征与验收](SESSION_2026-11-27_RETAIL_HOUSE_AI.md)，[首批规则与 30 项专项](SESSION_2026-11-27_RETAIL_SKIRMISH_AI.md) |
| 整场邻居候选缓存是否已合入、节省哪些工作？ | [已合入与函数级验收](SESSION_2026-11-26_BATTLE_LIFETIME_TRAFFIC_CACHE.md)，查询减少56.7%，总CPU收益未证实。 |
| 邻居候选2逻辑帧缓存实施到哪、怎样恢复验收？ | [隔离候选与待测窗口](SESSION_2026-11-26_TRAFFIC_FRAME_CACHE_PENDING.md)：1999专项通过，性能受并发阻塞，未合入。 |
| 存档1当前P95、每个热点与子函数两种方案、尤里与网页红警对照？ | [11月26日分层测量与方案](SESSION_2026-11-26_SLOT1_P95_HOTSPOT_ANALYSIS.md)，绑定冻结快照，未实施优化。 |
| 载具生产排了几十辆后，为什么点击或长按会卡？ | [50 项队列下的点击耗时与批量生产回归](SESSION_2026-11-25_PRODUCTION_CLICK.md) |
| 美国首关任务驱动接了多少，穿越时驻军和核电站如何处理？ | [驱动名单](ALL01UMD_DRIVER_INVENTORY.md) · [本批防空 AI 与生产触发器](SESSION_2026-11-27_ALLIED01_AIR_DEFENSE.md) · [装甲、AI 与全图核验](SESSION_2026-11-27_ALLIED01_DRIVERS_FIELD.md) · [疏散与换场断点](SESSION_2026-11-27_ALLIED01_TRANSITION.md) |
| 接入下一关红警战役时，原版资料、触发器、语音字幕和验收要查哪些？ | [战役移植清单与事件表模板](../YR_MISSION_PORT_CHECKLIST.md)，含洛杉矶战斗要塞示例和专项记录入口。 |
| 单位移植时怎样验原版图标和生产时间？ | [单位移植交付](UNITS.md) · [洛杉矶尤里生产卡、矿场与补员实例](SESSION_2026-11-25_CAPTURED_YURI_FACTORY.md) |
| 盟军第二关的心控与心灵波、驻军射孔、盖特换枪、矿车排烟和援军怎样验证？ | [好莱坞单位移植与复测](SESSION_2026-11-25_HOLLYWOOD_UNIT_STATES.md) |
| 百合子的雨棚初遇、破碎残章、送礼、校园剧情和试衣间在哪里？ | [《放学后，雨停以前》与远征联络信](SESSION_2026-11-25_YURIKO_SCHOOL.md) |
| 百合子如何召唤、换装，普攻和 QWER 对应哪些起义资源？ | [百合子的战场操作与零售资源核对](SESSION_2026-11-25_YURIKO.md) |
| 战斗音乐如何按阵营抽曲、随局势切段？ | [两首阵营曲、三个时间段及触发条件](PRESENTATION.md#v03136-战斗音乐) |
| AI 如何为作战任务补齐兵种？ | [按任务补兵的预算、生产交付、失效与存档实测](SESSION_2026-11-24_YR_TASK_RECRUIT.md) |
| 尤里原版如何组队猎矿、打工厂和拆防御？ | [遭遇战装甲与步兵小队策略及候选验证](SESSION_2026-11-24_YR_AI_TEAMS.md) |
| 某个英雄怎么出场、做哪条远征委托？某辆矿车、基地车或运输船有什么特殊规则？ | [单位与英雄](UNITS.md)按中文名和单位 ID 汇总十位英雄，以及有专项记录的普通兵种、皮肤和验证缺口。 |
| 好莱坞三位演员如何入册，中立制造所和六棵天赋树怎样验收？ | [好莱坞中立英雄](SESSION_2026-11-25_HOLLYWOOD_HEROES.md) |
| 哪位联络人发哪张国家许可？信物怎么带、和什么兵种搭配？ | [联络人、国家单位许可与信物](CONTACTS.md)对照十三人、七种国家单位、十三件物品及战场指令。 |
| 远征怎么开局、推进任务、获得增援和结算？ | [肉鸽远征](EXPEDITION.md)按筹备、成长、军团、战场、结算和营地整理。 |
| 哪张卡能给谁，Auto W 怎样触发，研究花什么资源？ | [卡池、技能与永久研究](GAMEPLAY.md)汇集装配规则、演示、训练、契约和超武。 |
| 工厂配方、跨阵营开局订单、初始军团分别存在哪里？ | [基地建造、生产与维修](PRODUCTION.md)按玩家操作列出下单、保存、恢复和验证入口。 |
| 战斗侧栏、警戒槽、框选、状态图标和模型怎么显示？ | [战斗界面、模型与表现](PRESENTATION.md)区分已接入的控件、概念稿与待玩家确认的画面。 |
| 夜枭展开后反复重绘省了多少，下一步查哪条绘制路径？ | [夜枭机体、炮塔、旋翼缓存与存档 1 帧时间](SESSION_2026-11-24_SLOT1_NIGHT_LAYERS.md) |
| 继续哪个性能版本，某个候选为什么撤回？ | [性能与优化](PERFORMANCE.md)列出基准来源、测量口径、后续候选和原始对照。 |

## 查原始记录

### 11 月 24 日远征与开局改动

| 版本 | 玩家可见变化 | 记录与验证结果 |
| --- | --- | --- |
| 0.31.23 | 波托马克河第 9 关开局为矿车留出采矿、排队和卸货通道 | [矿车实战](UNITS.md#2026-11-24--v03123-波托马克河远征开局采矿)。重建路线后两辆矿车各交矿两次，另测较晚检查点。 |
| 0.31.24 | 开局订单可按连续兵种组跨行、跨页调整位置 | [开局订单排序](SESSION_2026-11-24_MIXED_OPENING_PLANS.md#v03124-开局订单排序)。47 项订单从末页移到首位后逐项核对，冷启动验证通过。 |
| 0.31.25 | 「沿尺开路」按下锁落点，拖动调车头，松开投放 | [木折尺操作与存档](SESSION_2026-11-23_RULER_TANK_DROP.md)。信物回归 277 项通过，另核对视口输入与空降途中读档。 |
| 0.31.26 | 十位英雄每人有 19 项档案，同行支线贯穿五周目 | [英雄档案与解锁](SESSION_2026-11-24_HERO_FIELD_STORIES.md)。662 项断言通过；完整五周目自然游玩的遇见频率待确认。 |
| 0.31.27 | 预备兵种不限种类，营地显示实际种类数 | [远征军团编制](EXPEDITION.md#交互及验收)。25 项断言通过，包括 8 种出战、6 种预备、人口 40/40 时读档和部署。 |
| 0.31.28 | 「引航灯列」按住锁定中心、拖动调航向、松开投放 | [引航灯列操作与存档](SESSION_2026-11-24_BEACON_FLIGHT.md)。信物回归 281 项、战场视口操作 11 项通过。 |
| 0.31.29 | 持有「桥头调度站」时，范围爆炸也无法扣除桥段耐久 | [护桥修复与第 16 关读档复测](SESSION_2026-11-23_RELICS_IMPLEMENTATION.md)。存档内 12 段受损桥面复测通过，桥梁武器回归 216 项通过。 |
| 0.31.30 | 军需商店每次补货抽取多件普通优惠，养成商品另有三档优惠 | [多货位优惠与结账](SESSION_2026-11-19_SHOP_PRICING.md)。定价、营地市场和首购免费共 541 项断言通过。 |
| 0.31.31 | 买到人口上限时，其他招募保留原货位和折扣，遣散后可继续购买 | [商店货位与读档](SESSION_2026-11-19_SHOP_PRICING.md#v03131-购买后保留货位) |

### 历史来源

- [会话记录分类索引](RECORDS.md)按十个主题收录本次盘点的日期交接，可回查当时的版本、断言、失败和证据路径。跨主题工作按主要问题收录一次。
- [工作区与协作](WORKSPACE.md)和[验证与交接](VALIDATION.md)说明工程、后台运行、包交付和视觉验收边界。[玩家可见文案](PLAYER_FACING_COPY.md)单列文案约定。
- [历史覆盖关系](HISTORY.md)和[11 月 19 日工作快照](CURRENT_THREAD.md)保留首次整理时的上下文。[迁入来源索引](SOURCE_INDEX.md)与[原文校验清单](manifest.json)对应当时迁入的 40 份全局来源，其中 36 份保存全文，4 份保存带行号的项目摘录。

本次主题整理日期为 2026 年 11 月 24 日。日期交接和历史证据沿用原路径，便于已有报告继续引用。专题页标出了规则改版、撤回以及仍待验证的范围；文中测试数字对应所链接记录当时的版本和条件。

## RA3 原版对照

涉及 RA3 时先读[起义时刻原版对照技能](../skills/ra3-uprising-reverse/SKILL.md)。[苏联建造语音与闪框查证](SESSION_2026-12-03_UPRISING_BUILD_FEEDBACK.md)记录零售证据和待验证项。
