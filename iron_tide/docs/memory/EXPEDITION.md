# 肉鸽远征

本页按出发、战场、结算、营地整理；末尾保留 11 月 17 日的设计依据。完整13项规则、UI细节、实现及证据见[远征与HUD完整记忆](sources/memories_v2/extensions/ad_hoc/notes/2026-11-17-irontide-expedition-and-hud.md)。当前设计细节入口：[EXPEDITION](../../../docs/EXPEDITION.md)。

## 一趟远征从出发到结算

v0.31.34 在通用就绪提示音上加入英语「Strategic support ready.」。远征信物、侦察机和力场护盾共用 1.69 秒的合成美式女声，带轻度电台滤波，随 EVA 开关和播报队列播放。相同台词在 1.8 秒内合并。同帧短音仍只响一次，专属超级武器继续使用原台词。Godot 无头验证通过普通信物 461 项、满级信物 458 项、战略支援栏 138 项、敌方超级武器预警 196 项，包含实际加载英语 WAV 及同帧只播一次。实战混音听感待试听。

v0.31.33 起，战略支援栏的信物指令在开场等待或使用后的冷却归零时播放 0.35 秒的全局提示音。同一帧完成的信物、侦察机和力场护盾共用一声。读档恢复已就绪按钮和刷新界面保持安静。己方核弹、铁幕、闪电风暴、超时空转换和美国大兵空降使用对应阵营的 EVA 就绪语音。Godot 隔离无头回归通过普通计时器 460 项、满级计时器 457 项、战略支援栏 136 项。覆盖实际音效触发、分帧及同帧就绪、读档、阵营和 HUD 刷新。混战中的听感待实机试听。

| 阶段 | 现行记录与边界 |
| --- | --- |
| 筹备 | 按国家记住自定义部队数量与英雄选择，也能记住不带英雄。永久研究冻结到本趟。出发时的信物栏受周目限制，营地仅能补带本轮已重逢的赠礼人的信物。[初始军团](SESSION_2026-11-24_CUSTOM_OPENING_ARMY.md) · [英雄选择](SESSION_2026-11-24_OPENING_HERO_CHOICE.md) · [信物与许可](CONTACTS.md) |
| 带入成长 | 新兵种取局外攻防两级中的较低值，除以 4 四舍五入，上限 5，同时作为攻防初值。已有本轮成长优先。例子是局外 12／20 带入 3／3。该轮回归的基地车展开与恢复仍有三项失败。[成长实现](../../scripts/expedition/growth.gd) · [专项记录](SESSION_2026-11-23_EXPEDITION_GROWTH_MIN.md) |
| 军团和增援 | 上一关的等待进度按规则折算减时，军团在下一关重新传送。自产兵与普通军团有不同来源标记。静默电台只复制符合条件的普通增援，复制条目止于本关。[跨关增援](../EXPEDITION_REINFORCEMENTS.md) · [静默电台](SESSION_2026-11-23_SILENT_RADIO.md) · [藏品实施](SESSION_2026-11-23_RELICS_IMPLEMENTATION.md) |
| 战场支线 | 每轮 30 关均安排普通可选支线，可以与联络人救援、赴约友军和侧桥并存。地图需要安全可达的位置。油罐车和黑匣子提高权重；救援联络人、回收军需、交付黑匣子各在胜利时新增 1 个维修包。按人数推进的任务使用对数曲线，8 人封顶；双台取人数较少的一台，护送和摧毁按件结算。[排期与抽样](SESSION_2026-11-23_SIDE_STAGE_BUDGET.md) · [人数曲线](SESSION_2026-11-23_OBJECTIVE_PROGRESS_CURVE.md) · [支线玩法](../EXPEDITION_FIELD_OPERATIONS.md) |
| 战报与胜利 | 各敌方席位的建筑清零时分别播报，最后一家先提示再结算。远征胜利先确定生还、战报和奖励，再清除敌军并发出战斗结束信号。[逐家播报](SESSION_2026-11-24_EXPEDITION_DEFEAT_NOTICE.md) · [结算顺序](SESSION_2026-11-23_EXPEDITION_VICTORY_CLEAR.md) |
| 营地经济 | 普通许可增援每批 35 补给，付费补员 40，战后付费普通增援 30。特装按实际攻防提升的较大值定价。锁定货位保留，刷新只标记新上的未售商品；有可换货位且实际价格为零才提示免费刷新。[价格与扣款](SESSION_2026-11-23_RECRUIT_PRICES.md) · [免费刷新](SESSION_2026-11-23_FREE_REFRESH_DOT.md) · [新货标记](SESSION_2026-11-24_SHOP_REFRESH_NEW.md) |

英雄的具体委托、每关基础运输船和第 9 关矿车恢复见[单位与英雄](UNITS.md)。十三位联络人、七种国家单位和战场指令见[许可与信物](CONTACTS.md)。

## 11 月 17 日基础设计

- 30关六章，每5关章末；26–30真实凶残3，25双节点首领，30三阶段中央要塞。旧25关终局被替代。
- 胜利先常规奖励，再全部额外Buff，再独立战后事件，最后营地。1–14额外一次三选一、15–24两次四选一、25–29三次四选一；共49次额外Buff与29次事件，最终关不发无后续用途奖励。
- 羁绊按同类Buff叠至9层，每层有收益，3／6／9机制节点。取消手动转职／标签分配，按固有兵种；对象文字为“我方作战部队（不含临时单位和任务 NPC）”。
- 攻防带入初值已在 11 月 23 日改为按两者较低等级折算，详见上表；40补给强化攻防各+1，不回写局外。
- 天赋各自继承已购买等级并默认启用，一次购买同兵种全部天赋各+1、最高3级，按最低等级定价80／120／180。取消图纸推广及首次解禁收费。
- 普通、特装和后续招募共享本轮兵种天赋；特装I／II／III保留个体攻防至少1／3／5级优势。第四章起满级后的200补给二选一天赋专精保留。
- 战术装备种类／数量不限，同名最高3级；旧两槽／满槽替换被取消。藏品记录为23件含6件究极构筑，实际目录与数值查当前配置。
- 六章基础胜利补给180／220／260／300／340／380，精英+100、首领+200。满员／满级／限造单位候选过滤，领取失效有明确兜底。
- 商品锁定不限数量，六格均可锁；免费锁解，缺钱仍可锁；刷新、下关和读档保留仍有效商品。

## 交互及验收

v0.31.27 起预备编制不限兵种数量。军团页显示实际预备种类数，出战格、本章跨关人口及单兵种携带数量仍分别校验。Godot 4.7.2 隔离运行 `expedition_roster_ui_regression.tscn`，25 项断言通过，覆盖第 11 关 8 种出战、6 种预备、人口 40/40 的读档与部署，以及出战格和人口超限的拦截。预备部队可在营地互换，只有出战部队进入普通增援计划。

该轮逐项断言保存在仓库根目录 `.validation/unlimited-reserves-1795507455298/result.json`，运行摘要见同目录 `roster.log`。

出战人数上限不再参与多余人员判定，出战已满时新兵进入预备队。详见 [预备队招募与出售](SESSION_2026-11-27_RESERVE_RECRUIT.md)；其中反复购买和重开旧售罄卡的做法已被下述限购取代。

[商店招募营地限购](SESSION_2026-11-27_CAMP_RECRUIT_LIMIT.md)：同一营地每个兵种限购一次，普通、定向、特装共用次数，刷新、读档不重置；取代[仅限制定向招募的旧规则](SESSION_2026-11-27_TARGETED_RECRUIT_LIMIT.md)。

主菜单独立远征入口；同页重建保留滚动位置；资金不足禁用收费操作并提示差额；红点跟随真实奖励／免费机会。售罄不可买锁，未售罄缺钱仍能锁。

v0.31.30 远征永久研究增加可研究红点。主菜单和驻防的「远征养成」、远征页的「远征研究」在任意一条分支可购买下一级时亮点。四条分支各自只标出已满足前置且战略核心付得起的下一节点。研究成功或核心余额变化后，打开的树和入口即时刷新，全部满级后熄灭。Godot 4.7.2 研究专项 92 项、战场与研究弹窗专项 7 项通过。隔离图形验证了 100 核心时四个节点和页签的实际红色像素，以及花完核心后红点消失。证据位于 `%TEMP%/IronTidePoolResearchValidation-Dots-1795511344137/`。

坚守目标随建造场→基地车→建造场转移，真正死亡仍失败；任务状态在小地图显示。原文同时保留HUD折叠偏好、基地拥堵修复和目标转移测试。

v0.35（2026-11-30）修复路线卡「战场情报」绿色敌军预览（`scripts/expedition/research.gd`、`scripts/expedition/campaign.gd`）：`GreenModel` 补全独立炮塔叠加（`art.turret` + `draw_offset`，保留原生 `src` 以命中 2× VXL/SHP 细节页），统一前右 3/4 朝向并按车体+炮塔合并可见包围盒居中适配；单位名称+数量改用单行不折行居中标签（不再将 `犀牛坦克 ×8` 折成两行），波次单位容器改用 `HFlowContainer`，Lv.10 并列两栏加 `SIZE_EXPAND_FILL`；新增 `Campaign.preview_wave_units` 让 `defend` 任务的绿模型预览与黑匣子情报对齐 `defense_wave`；Lv.9 精英路线在受战术强化兵种的绿模型上直接标注金框「精英」角标并展示精英战术摘要，移除误拼的「黑匣子情报」文案。Godot 4.7.2 无头隔离存档通过 `expedition_pool_research` 204/204、`expedition_defense_regression` 35/35、`expedition_income_regression` 55/55（`expedition_field_missions_regression` 黑匣子项通过，另有 1 项与本次无关的既有 `outpost starts offline` 失败）；实机窗口视觉观感待实玩确认。

v0.35（2026-11-30）为路线卡「战场情报」绿色敌军预览（`scripts/expedition/research.gd` `GreenModel`）接入实时循环动画：VXL 载具、舰船与空军（含犀牛、磁能、天启、防空履带车、V3、基洛夫、镭射幽浮、盖特坦克等）按 `VXL_TURN_SEC = 4.8` 秒/圈平稳 360° 全息展示台旋转，独立炮塔与车体严格同步转向；带 `fps > 0` 的多姿态 VXL（如武装直升机 `SCHP` 旋翼）同时按原生帧率转动姿态，静止多姿态炮塔（如 `YTNK_turret`，`fps = 0`）保持 0 姿态不乱跳；SHP 单位（动员兵、防空步兵、磁暴步兵、辐射工兵、恐怖机器人、超时空军团兵等）在前右 3/4 朝向（`SHP_FACING = 5`）按 `SHP_FPS = 8.0` 播放 `Hover`（火箭飞行兵 `JUMPJET`）或 `Walk` 循环动作并回退 `Idle1`/`Guard`；`_preview_bounds` 预先合并全周期可见包围盒并缓存，确保旋转与行走过程零缩放抖动、零边缘裁切；`_process` 仅在控件树可见时推进且仅在真实切帧时调用 `queue_redraw()`。Godot 4.7.2 无头隔离存档通过 `tests/expedition_pool_research.tscn` 241/241（0 失败，新增 VXL 360°/炮塔同步/旋翼姿态、SHP 循环帧、`GreenModel._process` 可见推进与隐藏暂停断言；stderr 仅含工作区其他未提交文件 `ai_wall_builder.gd:164` 的无关解析日志）；有头实机窗口的动态观感待玩家确认。

v0.36（2026-12-01）新增肉鸽远征 **未来科技公司（FutureTech）10 周目碎片暗线剧情《白幕协议》**：数据单源位于 `data/expedition_futuretech_story.json`，核心逻辑位于 `scripts/expedition/futuretech_story.gd`，4 张 `256×256` 写实头像位于 `assets/ui/ft_auditor.png` / `ft_clerk.png` / `ft_observer.png` / `ft_director.png`。10 份残片按周目与关卡门槛渐进开放——1–3 周目极稀疏（上限 `[1, 1, 2]`，第 1 周目第 10 关起才出现首块残片、第 2 周目无新残片仅 2 关偶发闪现、第 3 周目第 8 关起出第 2 块），4–9 周目逐步加密（上限 `[3, 4, 5, 6, 8, 9]`），第 10 周目截获 `ft_10`《白幕协议 · 零号密钥》后集齐 `10/10` 并永久解锁终极真相（串起亮白混编增援 `#f4f8ff`、30 关西格玛重置塔、军需终端与 13 位联络人记忆残影）。已接入战场白频中继器（`field_operations.gd` / `runtime.gd`，不改动原有 `data.objectives`）、雷达冷白扫描框露脸与多角色切脸（`minimap.gd` / `field_radio.gd`）、仅胜利原子归档（`meta_progress.gd` `futuretech_archive` / `run.gd` / `insights.gd` / `gain_journal.gd`）、营地破译卡与真相揭露卡（`screen.gd`，覆盖 `ready` 与 `complete`）以及「支线百科」第 4 分页（`field_guide.gd`，不影响既有 0–2 分页）。Godot 4.7.2 无头隔离存档通过新增 `tests/expedition_futuretech_story_regression.tscn` **112/112**（0 失败、退出码 0、stderr 0 字节）、复测 `expedition_cycle_mail_regression`、`expedition_field_operations_regression`、`expedition_insights_regression` 全通过及 `launch_game.ps1 -PrepareOnly` 6/6+4/4 全绿；有头实机窗口下的雷达冷白露脸、银白信标辨识度与营地/百科阅读观感待试玩确认。

v0.36（2026-12-01）修复肉鸽远征未来科技暗线《白幕协议》在高周目老存档前期不刷白频信号及雷达悬停报错的问题：
- **根因查实**：原 `FutureTechStory.next_available_fragment()` 严格按 `ft_01 → ft_10` 顺序检出下一块，且对所有周目都执行 `stage < min_stage` 门控；导致高周目老档（例如第 7 周目 `0/10`）在第 1–9 关被 `ft_01` 的 `min_stage = 10` 锁死不刷信标，却回落触发 `_pick_ambient_cameo()` 雷达纯对话，让玩家误以为触发了支线却找不到信标或做完普通支线不解锁。另查实 `setup()` 仅尝试 2 个落点易在复杂地形静默吞信标，且 `minimap.gd` `_get_tooltip()` 在未来科技角色播报期间悬停会以 `radio_contact_id` 查 `Contacts.PEOPLE` 报键缺失。
- **实际修改**：[futuretech_story.gd](scripts/expedition/futuretech_story.gd) 改为仅在残片首发周目（`cycle == required_cycle`）遵守 `min_stage`（保留 1–3 周目初见稀疏节奏），高于首发周目补拿历史残片时从第 1 关起按 `01 → 10` 顺次刷出；`setup()` 扩充 5 个方向候选点及放宽 `occupied` 兜底重试；[minimap.gd](scripts/ui/minimap.gd) `_get_tooltip()` 兼容 `FutureTechStory` 角色呼号；[field_guide.gd](scripts/expedition/field_guide.gd) 未截获残片页明确写清按 `01 → 10` 顺序、高周目补拿免 `min_stage`、独立于普通支线、未刷信标时的插播对话仅作铺垫并提示当前待截获前置残片；微调 [expedition_futuretech_story.json](data/expedition_futuretech_story.json) 克拉拉 `min_cycle: 2` 闲聊措辞避免误导本关必有信标。
- **验证证据**：Godot 4.7.2 无头隔离存档（`CodexIronTideValidation/futuretech_fix`）通过扩充后的 `tests/expedition_futuretech_story_regression.tscn` **118/118**（新增第 7 周目 0/10 第 1/6 关补拿 `ft_01`、补齐历史块后第 7 周目首发 `ft_06` 仍遵守 `min_stage = 2`、小地图悬停未来科技呼号无报错及百科前置提示断言）与 `tests/expedition_field_operations_regression.tscn` **1,255/1,255**，均 0 失败、退出码 0、stderr 0 字节；有头实机高周目选路提示、战场信标与百科阅读观感待玩家试玩确认。

v0.36（2026-12-01）优化肉鸽远征白频加密残片（`FutureTechStory`）玩家可见文案，去除「暗线」元叙事称呼并防止 10/10 解锁前提前剧透：
- **实际修改**：
  - [futuretech_story.gd](scripts/expedition/futuretech_story.gd)：小地图标记与战场目标栏移除「暗线 ·」前缀，截获提示由「未来科技加密残片」改为「白频加密残片」，兜底呼号改为「未知白频」。
  - [screen.gd](scripts/expedition/screen.gd)、[insights.gd](scripts/expedition/insights.gd)、[run.gd](scripts/expedition/run.gd)：营地破译卡标题改为「白频加密残片破译」、按钮改为「收进加密档案」；战报回顾改用「白频档案 / 白频终章」并隐去早期「未来科技」剧透；归档报错改称「白频加密残片待归档」。
  - [field_guide.gd](scripts/expedition/field_guide.gd)：部分收集页签由「暗线档案 · X/10」改为「加密频段 · X/10」，并在 `reader()` 补齐 `tabs.set_tab_title()` 修复 Godot `Node.name` 自动剔除 `/` 的显示问题；未解锁真相前左侧小标题与卷宗改称「加密残片」「零号加密卷宗 · [尚未破译]」，收集说明改为「频段说明 / 雷达串频插播」，移除「暗线铺垫」「未来科技人员」「幕后真相」等剧透词。
  - [expedition_futuretech_story.json](data/expedition_futuretech_story.json)：移除 `revelation.subtitle` 中的「暗线」字样并微调 `ft_09` 附注为终端监测语气。
- **验证证据**：扩充 [expedition_futuretech_story_regression.gd](tests/expedition_futuretech_story_regression.gd) 新增全 JSON/战场标点/目标栏/战报/营地卡/百科（0/10、1/10、10/10）零「暗线」与 0/10 零提前剧透断言；Godot 4.7.2 无头隔离存档通过 `expedition_futuretech_story_regression.tscn` **124/124** 与 `expedition_field_operations_regression.tscn` **1,255/1,255**（均 0 失败、退出码 0、stderr 0 字节）；有头实机观感待确认。

UI观感、移动手感、自然游玩经济与构筑平衡仍需用户确认；脚本推进30关不是自然通关。
