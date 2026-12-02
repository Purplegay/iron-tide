# 英雄列传第三人称射击（TPS）模式设计与交接记录

状态：2026-11-30 已完成可扩展的「英雄列传」TPS 模式与 **5 场景原生 3D「后花园」** 完整闭环落地，上线 **苏联英雄「炉火」（`E2`）第一章《炉边的回音》试玩版**（10,000 钻石购买解锁 + 军需券/战略核心双货币养成与战后收益 + 解锁即免费入驻 48m 超大 3D「后花园」且打通享三重凯旋特权 + 4 座钻石可购扩展 3D 场景叠加最高 +57% 全园产出）。已在隔离存档目录 `.validation/CodexIronTideValidation/chronicles_tps_5scenes_v3` 通过 **102 / 102 项无头全闭环回归验证（退出码 0，stderr 为空）**。有头实机窗口下的越肩镜头手感、5 大 3D 场景光影、多朝向红警精灵大小比例与三波节奏平衡待玩家试玩确认。

## 新增经济闭环与「后花园」机制明细

- **10,000 钻石解锁**：`ChroniclesProgress.unlock_hero(hero_id)` 校验并通过 `MetaProgress.spend("diamonds", 10000)` 扣款永久解锁对应英雄列传；大厅按钮以 `ResourceCostIcon.texture("diamonds")` 展示钻石图标、名称与数量，未解锁前出击与养成按钮均禁用。
- **双货币养成与战后收益**：
  - 4 条养成轨（`firepower` 枪械整备 / `vitality` 炊事体魄 / `bastion` 金鳞锻造 / `logistics` 后勤熟手，最高 5 级）以 `ResourceCostIcon.texture("credits", "cores")` 双图标展示，消耗军需券 + 战略核心升级，实时作用于 TPS 角色战斗数值（伤害/弹鼓/生命/热汤回血/金鳞护盾/破盾伤害/护盾冷却/龙卫截空时长/换弹速度）并同步抬高后花园每小时产出。
  - 战后结算（`ChroniclesCatalog.compute_multi_difficulty_rewards` + `ChroniclesCatalog.difficulty_first_clear_reward`）采用 **每个难度仅首次通关发奖，且通关高难度自动解锁并一并补发所有未领低难度首通奖励** 机制（炉火第一章标准 `+2,400 军需券 / +80 战略核心`、精锐 `+3,480 / +116`、绝境 `+4,800 / +160`；新档直通绝境一次性解锁三档并领取 `+10,680 / +356`），每波击退仅做战地整备补给不发货币，重复通关与战败均不发货币（旧存档 `cleared=true` 自动兼容折算为标准难度已首通）。
  - 第一章《炉边的回音》已由单图守波升级为 **三幕三张独立 3D 地图（约 5 分钟）的移动推进与切图剧情战役**：① `radio_outpost` 雪夜前哨电台（守 3 波 + 跑至北口撤离光柱黑屏转场切图）→ ② `frozen_convoy_valley` 冰封补给谷（36m×96m 纵深公路 + 3 名战友随行跟进 + 3 处伏击含 `SNIPE`/`GHOST` + 爆破北端路障二次切图）→ ③ `river_bridgehead` 冻河渡口桥头堡（破晓天光 + 起义 3D 冰港/龙门吊/车库 + 己方天启/磁暴车队 + 压轴 Boss「海豹先遣队长」`GHOST_BOSS` 与 Boss 血条）。
- **新增原生 3D 功能「后花园」**（`scenes/backyard_garden.tscn`、`scripts/chronicles_tps/garden_canvas.gd`、`scripts/chronicles_tps/garden_screen.gd`）：
  - 主菜单新增「后花园」入口，列传大厅与胜利结算浮窗亦提供直达按钮；通关对应英雄列传即可免费安排该英雄入驻或暂离。
  - 通过原生 Godot 3D `SubViewport`（4× MSAA）+ `Camera3D` 搭建含暖阳黄昏天空、3D 立体草坪、石板小径、砖砌篝火吊锅与上升蒸汽粒子、红砖花坛与立体野花、木凉亭长椅、红色信箱、日光野餐垫、原木篱笆松林与 3D 萤火微粒的立体后花园；炉火以 3D 立体身躯（含背负铁锅与金色凹窝锅盖，后续其他英雄可定制 3D 或自动回退 3D 八方向公告板）在 3D 园内自主执行散步、熬热汤、照料花坛、草坪卧倒小憩、敲饭盒、擦锅盖等随机行为与 3D→2D 投影气泡台词；支持鼠标拖拽 360° 自由旋转与滚轮缩放，点击任意 3D 单位平滑推近至近景特写轨道单独跟随观察，支持免费打招呼与切换行为。
  - `MetaProgress.hourly_rate()` 实时并入 `ChroniclesProgress.garden_hourly_bonus()`（炉火基础 `+180 军需券/h、+6 战略核心/h`，每级养成额外 `+15 券/h、+0.5 核/h`，后勤熟手每级再加 `+20 券/h、+1 核/h`），离线/在线挂机统一增产，变更入驻/升级前自动先 `MetaProgress.accrue_idle()` 结算旧时段。

## 可扩展架构规划

- **定位**：作为《铁潮》独立于 RTS 核心与存档的第三人称列传动作模式；所有英雄、章节、武器与技能配置均集中在 `scripts/chronicles_tps/catalog.gd` 注册，后续扩展其他英雄列传（如已在大厅预留槽位的 **守望者 `E1` / 谭雅 `TANY` / 鲍里斯 `BORIS`**）时，只需补齐角色外观、专属技能回调与章节波次配置即可无缝接入大厅、存档与结算。
- **独立进度持久化**：`scripts/chronicles_tps/progress.gd` 读写 `user://chronicles_tps_progress.json`（兼容隔离测试目录，零侵入 RTS 存档），记录每章通关状态、最高评级（`S`/`A`/`B`/`C`/`D`）、最高得分、最高击杀、最快用时、已收集列传物件与鼠标灵敏度偏好。

## 炉火第一章《炉边的回音》实际落地内容

1. **主菜单与英雄列传大厅**
   - [scripts/screens/hud_main_menu.gd](../../scripts/screens/hud_main_menu.gd)：主菜单模式行新增默认开放的 **「英雄列传」** 入口按钮（`HeroChroniclesMenuButton`），跳转 `res://scenes/chronicles_tps.tscn`。
   - [scenes/chronicles_tps.tscn](../../scenes/chronicles_tps.tscn) + [scripts/chronicles_tps/hub_screen.gd](../../scripts/chronicles_tps/hub_screen.gd)：左侧列传英雄名册（炉火试玩开放，守望者/谭雅/鲍里斯占位规划中），右侧展示炉火档案、背景语录、主武器与双技能卡片、操作键位速览、章节最佳战绩及出击按钮。
2. **3D 夜间雪林前哨关卡**
   - [scripts/chronicles_tps/level_builder.gd](../../scripts/chronicles_tps/level_builder.gd)：程序化雪地噪点地表、深蓝冬夜天空与夜雾、冷月阴影与温暖篝火动态点光、3D 飘雪粒子、中心野战电台（带旋转雷达盘与耐久值）、炊事篝火大锅、热汤补给箱、内圈环形沙袋、北侧原木掩体、西侧废弃旧仓、东侧苏联瞭望塔、四周松林边界，以及 3 件散落发光列传物件（《敲响的铁饭盒》《凹窝铁锅盖》《第四只白釉碗》）。
3. **炉火第三人称越肩角色与专属战斗机制**
   - [scripts/chronicles_tps/player_controller.gd](../../scripts/chronicles_tps/player_controller.gd)：
     - 程序化 3D 炉火英雄身躯（苏联冬大衣、红星毛皮帽、**背负凹窝炊事铁锅与金色锅盖**、带圆弹鼓冲锋步枪、脚下英雄光环）与 `SpringArm3D` 防穿墙右肩越肩摄像机（支持右键 ADS 精瞄拉近、越肩准星视差校正、后坐力震屏与卧倒压低镜头）。
     - **主动技「金鳞战垒」（`[Q / C]`，避开 `WASD` 前进冲突）**：无姿态冷却切换卧倒架枪与起身；卧倒后射速与伤害提升至 **2.5×**、弹道骤收；护盾就绪时同步展开 10 秒 / 120 盾值金鳞半球护盾（列传实战冷却 20s）；护盾被敌火击破或带盾主动起身时，向周围 7.8m 爆发金鳞震荡冲击波清场并击退敌军；护盾自然到期保持卧倒。
     - **凹窝锅盖近战（`[F]`）**：挥舞背上锅盖前扫高伤击退，专克贴脸军犬。
     - **战术翻滚（`[Space]`）**：带短暂无敌帧与冷却，可闪避重装大兵火箭弹。
     - **场景交互（`[E]`）**：靠近电台敲三下饭盒启动守卫、拾取列传物件读温暖批注、靠近热汤补给箱回血并补满弹药。
4. **3D 复古红警多朝向精灵敌军、友军新兵与被动「龙卫截空」**
   - [shaders/tps_billboard_remap.gdshader](../../shaders/tps_billboard_remap.gdshader) + [scripts/chronicles_tps/sprite_billboard.gd](../../scripts/chronicles_tps/sprite_billboard.gd)：直接复用仓库原生 `RA2Art` SHP/VXL 贴图与 `.seq.json` 动作帧，按 3D 摄像机相对方位实时计算 0..7 八方向朝向帧，并在 3D 着色器中完成 RA2 阵营蓝到战火红/盟军蓝的无损重映射与受击闪白。
   - [scripts/chronicles_tps/enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd)：实装 `E1` 美国大兵（会周期性卧倒架沙袋连射）、`DOG` 盟军军犬（高速扑咬）、`GGI` 重装大兵（发射可翻滚规避的实体火箭弹）与 `JUMPJET` 火箭飞行兵（高空盘旋扫射）。
   - [scripts/chronicles_tps/ally_soldier.gd](../../scripts/chronicles_tps/ally_soldier.gd)：3 名红军涂装 `E2` 掉队新兵守在电台掩体协同开火。
   - [scripts/chronicles_tps/flak_support.gd](../../scripts/chronicles_tps/flak_support.gd)：第 3 波侦测到 `JUMPJET` 空敌后自动触发炉火被动 **「龙卫截空」**，伴随金色光柱召唤 2 辆原生 `HTK` 防空履带车对空倾泻黑烟高射炮爆裂弹幕，并按原技能设定加速衰减血量、到期消散。
5. **关卡总控、战斗 HUD 与结算**
   - [scenes/chronicles_tps_stage.tscn](../../scenes/chronicles_tps_stage.tscn) + [scripts/chronicles_tps/stage.gd](../../scripts/chronicles_tps/stage.gd) + [scripts/chronicles_tps/fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd) + [scripts/chronicles_tps/hud.gd](../../scripts/chronicles_tps/hud.gd)：完整三波递增节奏、动态准星与 Hitmarker、电台/战友字幕、Esc 暂停（含鼠标灵敏度调节）及 S/A/B/C/D 评级结算浮窗。

## 验证范围与待实机确认

- **已无头实测**：
  - [tests/chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn)（[tests/chronicles_tps_regression.gd](../../tests/chronicles_tps_regression.gd)）在隔离目录通过 **38 / 38** 项全闭环断言，退出码 0，stderr 为空（覆盖英雄目录扩展槽、6 种 RA2 精灵资产、360° 八方向公告板、主菜单与列传大厅切换、3D 角色与炉火铁锅/锅盖、3 件列传收集物、敲三下饭盒开战、实体掩体防穿墙、无遮挡射击与换弹、金鳞战垒开盾/吸收/主动起身 7.8m 破盾清场、锅盖近战、翻滚无敌帧、热汤回血、三波推进与第 3 波 `JUMPJET` 自动触发「龙卫截空」双 `HTK` 驰援、胜利结算写盘及电台归零失败分支）。
- **待有头实机确认**：
  1. 1600×900 及高分屏下的越肩镜头距离、右键精瞄 FOV 切换、鼠标灵敏度与射击手感；
  2. 雪夜前哨光照、篝火暖光、飘雪粒子及红警 8 方向像素敌军在 3D 空间中的比例与可读性；
  3. 三波敌军密度、伤害数值与热汤补给冷却的实战难易度平衡。

- **2026-12-01 第一章《炉边的回音》开放战场与现代 FPS / 建塔增援全面升级**：
  - **多兵种与装甲/血量重构**：新增 `CLEG`、`FV`、`MTNK`、`MGTK`、`SREF` 共 12 种敌军（抬高血量梯度，`E1` 140 / `GGI` 260 / `JUMPJET` 175 / `MTNK` 680 / `GHOST_BOSS` 1,650），开局 3 人小队配置专业防空步兵 `FLAKT`（优先打空 ×1.85，普通动员兵对空衰减）。
  - **全兵种真实飞行弹道与精准特效**：重构 `fx_pool.gd` 为 `spawn_weapon_fx()` 统一分发（枪口焰 + 真实高速飞行曳光弹丸 + 防空黑烟空爆 + 磁暴锯齿闪电 + 光棱双层激光 + 幻影热能 + 狙击穿透 + 超时空波纹 + 坦克穿甲炮弹 + 烟迹火箭 + 抛物线手雷），修正全部原版音效。
  - **现代 FPS 机动与战术技能**：`player_controller.gd` 实装 `[Shift]` 冲刺耐力 + FOV 78° 拉宽、`[Ctrl]` 40% 减伤滑铲、`[G]` 6.5m 破甲高爆手雷（对敌建筑 ×1.6）、`[X]` 6s 肾上腺素超载（瞬填弹鼓 +40% 射速/+20% 移速/+45% 换弹）。
  - **战地建造与敌方建筑**：新增 `player_defense.gd` 与 `enemy_structure.gd`，`[1~7]` 键消耗局内战地补给部署哨戒炮/防空炮/磁暴线圈及动员兵/防空兵/磁暴兵/犀牛坦克；敌方部署可摧毁的盟军前进兵营 `GAPILE`、战车场 `GAWEAP`（周期刷兵）与机枪碉堡 `GAPILL`。
  - **多路线开放地图与丰富波次**：第一幕扩建为 `92m×92m` 多路高地要塞 5 波含延时子批次；第二幕改建为 `76m×100m` 三路开放河谷（中路公路 + 西坡战壕 + 东侧冰河 + 3 条横向穿插道）4 处遭遇；第三幕扩充至 3 波装甲空军总攻。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `.validation/CodexIronTideValidation/fps_ch1_upgrade_v1` 通过 `chronicles_tps_regression.tscn` **179 / 179 项通过、0 失败、stderr 0 字节**；有头实机手感与多波平衡待试玩确认。

- **2026-12-01 FPS/TPS 战斗 HUD 减负重构与 3D 地面流动指引系统**：
  - **设计稿**：[chronicles_fps_hud_v1.svg](../design/chronicles_fps_hud_v1.svg)、[chronicles_fps_hud_v2.svg](../design/chronicles_fps_hud_v2.svg)。
  - **右侧红警风建造侧边栏**：[hud.gd](../../scripts/chronicles_tps/hud.gd) 将 `BuildQuickBar` 移至右侧雷达正下方（与右下弹药垂直对齐，含 RA2 竖直电量柱 `Ra2PowerBar`、补给+电力双读数、「防御与电力 `[1~3 / 8]`」与「增援部队 `[4~7]`」分组卡片、五态配色与部署瞬闪金框），释放底部中央视野供炮台放置横幅独享。
  - **6 态动态瞄准头**：[player_controller.gd](../../scripts/chronicles_tps/player_controller.gd) 补齐 `reload_duration` / `reload_overdrive`，[hud.gd](../../scripts/chronicles_tps/hud.gd) `_draw_crosshair()` 实装换弹环形进度弧（十字淡出 + 扫满弧 + 内旋双弧 + 倒计时 + 超载金弧 + 完成收束闪白）与残弹 ≤25% 低弹红弧 `[R]` 提示。
  - **主角双侧身旁弧形状态条**：根据有头实机截图反馈头顶横条遮挡远处敌方兵营/碉堡血条，改为在 `PlayerWorldHud` 将主角血盾条挂于**身体左侧外缘竖向弧形槽**（`pos - right*1.12 + (0, 1.08, 0)`，含分段主血弧、受击白尾、开盾外圈青蓝弧与残血 `<30%` 弹出 `[H]` 热汤提示），**右侧身体外缘对称挂载竖向弧形耐力条**（`pos + right*1.04 + (0, 1.08, 0)`，耗耐显形、回满 1.2s 自动淡出）；左下角改为 5 枚矢量图标技能方块 + 3 条紧凑机动/被动胶囊，左上任务卡瘦身至 3 行。
  - **3D 地面流动指引光带**：[stage.gd](../../scripts/chronicles_tps/stage.gd) 预建 `GroundNavTrail`（1 枚脚底光环尖角 + 8 枚贴地双V波浪光箭，零每帧分配），按阶段自动变色指引电台/路障/撤离光柱/清怪后残余敌方兵营/危急热汤箱，距目标 `<4.5m` 自动渐隐，并在 `hud.gd` 联动 2D 目标菱标与视野外边缘方向标。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `.validation/CodexIronTideValidation/fps_hud_v2_final` 实测通过 `chronicles_tps_regression.tscn` **210/210**、`chronicles_fps_tower_placement_regression.tscn` **13/13**、`chronicles_fps_power_limit_regression.tscn` **9/9**（均 0 失败、stderr 0 字节）；有头实机双弧间距、换弹手感与地面箭带亮度待试玩确认。
- **2026-12-01 全三幕全面接入《红警3：起义时刻》原生 3D 战役实景地图**：
  - 新建通用提取管线 `tools/ra3_mirage/import_uprising_map.py`（支持矩形切片）、GPU 16 层地表混合着色器 `shaders/uprising_terrain.gdshader` 与运行时加载器 `scripts/chronicles_tps/uprising_map_loader.gd`（`ChroniclesUprisingMap`），将三张正版起义战役地图分别导入并替换第一章全部三幕程序化方块地面与道路：
    - ① 第一幕 `murmansk_outpost`（《摩尔曼斯克》`camp_ep01_s02_murmansk_white`，140m×140m 苏联极地前哨，16 层地表/法线 + 130 段铁轨公路 + 23 种原版 3D 哨塔/营房/铁丝网/探照灯共 160 实例 + 外围北冰洋冰海）；
    - ② 第二幕 `romania_valley`（《罗马尼亚》`camp_ep01_s01_romania_stewart`，112m×144m 东欧古堡山地河谷，16 层地表/法线 + 53 段石板泥路 + 26 种原版 3D 古堡石墙/崖壁/林木共 92 实例 + 东北真实可攀爬缓坡与外围 ±7.5m 山峰）；
    - ③ 第三幕 `vladivostok_harbor`（《海参崴》`camp_ep01_j03_vladivostok_smith`，144m×120m 远东冻港桥头堡，16 层海参崴地表/法线 + 156 段苏联港口街道 + 26 种原版 3D 港口建筑/路灯/箱体共 57 实例 + 外围冻海港湾）。
  - `level_builder.gd` 与 `stage.gd` 全面接入 `ground_height_at(x, z)` 全员起伏地形贴地支持。详见 [SESSION_2026-12-01_UPRISING_3D_MAP_FPS.md](SESSION_2026-12-01_UPRISING_3D_MAP_FPS.md)。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过三幕专项 `tests/uprising_map_regression.tscn` **34 / 34 全通过、0 失败、stderr 为空**，复测全流程 `tests/chronicles_tps_regression.tscn` **210 / 210 全通过、0 失败**；有头实机三幕光影、山坡手感与建筑尺度待玩家试玩确认。

- **2026-12-01 FPS/TPS 战地炮台 3D 选点放置系统**：
  - **核心改动**：新建 `scripts/chronicles_tps/tower_placement_preview.gd`（真 3D 全息半透明炮台虚影 + 底座环 + 实际射程圆环 + 朝向箭头，合法青绿/非法猩红脉冲，支持 `TpsRa2Billboard.set_tint()` 兜底）；在 `scripts/chronicles_tps/stage.gd` 将 `[1~3]` 防御塔热键升级为选点放置模式（`begin_tower_placement()` / `sample_tower_placement_point()` / `evaluate_tower_placement()` / `confirm_tower_placement()` / `cancel_tower_placement()`），支持平地与 1.7m/1.8m 高地平台吸附、物理圆柱体障碍物净空与 4 点边缘防悬空检测、滚轮旋转朝向、左键确认放置、右键/`Esc` 优先取消放置（不触发暂停、不扣补给）；在 `scripts/chronicles_tps/player_defense.gd` 保留真实落点 `pos.y` 与初始朝向；在 `scripts/chronicles_tps/player_controller.gd` 加入放置期武器输入抑制与松键防走火；在 `scripts/chronicles_tps/hud.gd` 新增 `TowerPlacementBanner` 横幅、选中槽位高亮与建造定位准星。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `.validation/CodexIronTideValidation/fps_tower_placement_v2` 通过新增专项 `tests/chronicles_fps_tower_placement_regression.tscn` **13 / 13 项通过、0 失败、stderr 0 字节**；有头实机 3D 全息虚影明暗、射程圈观感与选点手感待试玩确认。

- **2026-12-01 修复「英雄列传」FPS/TPS `[1]` 哨戒炮错显为盟军爱国者飞弹（`NASAM`）与 `setup()` 签名/高度遗漏**：
  - **排查结论**：此前 `scripts/chronicles_tps/catalog.gd` 将 `SENTRY` 的 `art`/`turret_art` 误写为盟军爱国者飞弹 `NASAM`/`NASAM_turret`（被染成苏联红色后呈红环白圆顶导弹箱），且 `TESLA_COIL` 误写为盟军光棱塔 `ATESLA`；随后 3D 化升级期间 `catalog.gd` 遗留 `turret_art: ""`（缺失 `NALASR_turret` 双管机枪炮塔），且 `player_defense.gd` 的 `setup()` 遗漏第 3 参数 `initial_dir` 并写死 `y = 0.0`。
  - **实际改动**：在 `scripts/chronicles_tps/catalog.gd` 补齐 `SENTRY` 为 `art: "NALASR"`、`turret_art: "NALASR_turret"`；在 `scripts/chronicles_tps/player_defense.gd` 恢复 `setup(p_spec, pos, initial_dir)` 签名、保留高地 `pos.y` 并在初始化时将 `turret_root.rotation.y` 对齐 `initial_dir`；核验落地 `player_defense.gd` 与预览 `tower_placement_preview.gd` 均统一加载红警 3 苏联哨戒机枪塔 `sb_sentry`（`SBBASEDEFENSEGROUND_SKN`）。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 `tests/chronicles_tps_regression.tscn`（**196 / 196 通过，0 失败**）与 `tests/chronicles_fps_tower_placement_regression.tscn`（**13 / 13 通过，0 失败**）；有头实机画面待玩家重启后确认。

- **2026-12-01 修复「英雄列传」FPS/TPS 3D 体素载具透视没外壳与穿模问题**：
  - **排查结论**：① `shaders/tps_vxl_3d.gdshader` 原第 27 行对 `ALPHA` 赋值导致 Godot 4 将全部 VXL 3D 载具强制排入透明队列，失去不透明深度遮挡，出现车身内壁盖掉外壳、主角半透明脚环/护盾穿透坦克钢甲的透视穿壳；② `ally_soldier.gd`（犀牛坦克）、`flak_support.gd`（防空履带车）与 `player_defense.gd`（防御塔）无实体碰撞体，且 `player_controller.gd` 的主角和 `SpringArm3D` 仅检 Layer 1，导致主角与镜头直接钻进坦克外壳内部被近裁面/背面剔除剖空。
  - **实际改动**：`shaders/tps_vxl_3d.gdshader` 移除 `ALPHA =` 改用 `cull_disabled, depth_draw_opaque` + 阵亡 4×4 Bayer 抖动 `discard`；`vxl_3d_mesh.gd`（`VxlSolidShell`）与 `player_defense.gd`（`TowerSolidShell`）挂载专用 `Layer 8` 碰撞壳，`enemy_actor.gd` 阵亡时禁用外壳碰撞；`player_controller.gd` 将主角与 `SpringArm3D` 均接入 `collision_mask = 1 | 8`、`margin = 0.36`、`camera.near = 0.08`；`ally_soldier.gd` 重型载具跟随保持 `>= 3.6m` 避让主角，`stage.gd` 召唤犀牛坦克前距增至 `5.2m`。
  - **验证范围**：Godot 4.7.2 无头隔离存档在 `tests/chronicles_tps_regression.tscn` 中通过新增 **3 / 3 项防穿壳专项断言**（零着色器/脚本报错；全套 197/200 中另 3 项及 `chronicles_fps_tower_placement_regression` 中 1 项系仓库内并行改动 `ra3_prop_library.gd` / `tower_placement_preview.gd` 所致，未越权覆盖）；有头实机绕车与贴近视角待试玩确认。

- **2026-12-01 FPS/TPS 每关默认磁能反应炉与防御塔电量限制**：
  - **核心机制**：`catalog.gd` 为防御塔加入红警原版电力值（`SENTRY -25`、`FLAK_TOWER -50`、`TESLA_COIL -75`）并新增 `[8] POWER_PLANT`（`NAPOWR` 苏联磁能反应炉，造价 `140`、供电 `+150`、场上上限 `3` 座）；`level_builder.gd` 为三幕分别配置 `default_power_pos`（一幕 `(-6.2,0,7.2)`、二幕 `(-7.8,0,38.5)`、三幕 `(6.8,0,-9.2)`），`stage.gd` 在 `_load_zone` 中自动部署本幕默认电厂并独立存放于 `player_power_plants`（不占用 `player_defenses` 防御塔数组）；`get_power_status()` 与 `_sync_defense_power_state()` 负责建造三端电量拦截与运行期断电停火/复电恢复；`hud.gd` 在右侧 `BuildQuickBar` 最左侧接入仓库原版 `PowerBarControl`（`Ra2PowerBar`，宽 `14px` 竖直贯穿建造栏全高，红耗电/黄余量/绿充沛、白刻度线与低电闪烁）并同步更新 `lbl_power` 精确读数、缺电态与雷达电厂标记；`tower_placement_preview.gd` 支持电厂紧凑光环预览。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增 `tests/chronicles_fps_power_limit_regression.tscn` **9 / 9 通过（0 失败）** 与复测 `tests/chronicles_fps_tower_placement_regression.tscn` **13 / 13 通过（0 失败）**；有头实机 8 槽侧栏排版与断电效果待试玩确认。

- **2026-12-01 修复第二幕列传物件《凹窝铁锅盖》埋入补给卡车及全三幕列传物件可视性升级**：
  - **排查结论**：`catalog.gd` 中第二幕 `dented_lid` 坐标 `(13.8, 0.55, -2.5)` 与 `level_builder.gd` 中 `ValleyMidTruck`（中心 `(11.4, 0.0, -1.8)`、实寸 `7.26m×2.90m×2.75m`、旋转 `145°`）及其碰撞体 `ValleyMidTruckCol`（X `[8.8, 14.0]`、Z `[-3.2, -0.4]`）直接重叠，导致 `0.45m` 小黄块完全藏于白色厢式卡车内；且三幕全部 4 辆补给卡车碰撞体此前未传 `yaw_deg`、未匹配 `7.26m` 车长，第一幕 `_spawn_zone_collectibles` 漏传 `uprising_map`，原物件仅靠贴地 `0.45m` 方块与 `3px` 雷达小点极难辨认。
  - **实际改动**：`catalog.gd` 将 `dented_lid` 移至开阔路灯旁 `(9.2, 0.55, 4.2)`；`level_builder.gd` 为 `_add_collider_box` 增加 `yaw_deg` 并按 `7.0×2.8×2.7` 对齐 4 辆卡车碰撞体，新增 `_append_collectible_clears()` 自动写入 `4.2m` 起义物件排除圈，补齐第一幕贴地参数，并将 `_build_collectible_marker` 升级为贴地暖金环 `GroundRing` + 7m 纤细暖金指引光柱 `BeaconBeam` + 齐胸悬浮旋转菱晶 `Core`；`stage.gd` / `hud.gd` 补齐悬浮动态、3D→2D 暖金遗物菱标（`≤48m` 或战前/撤离态常显，撤离态支持视野外边缘指针）与雷达脉冲金色菱星；`tests/chronicles_tps_regression.gd` 新增全障碍盒防遮埋几何断言与光柱节点断言。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `tests/uprising_map_regression.tscn` **40 / 40（0 失败，stderr 0 字节）** 与 `tests/chronicles_tps_regression.tscn` 全部 **12 / 12 项列传物件防遮埋/结构/拾取断言**（全套 223/224，余 1 项为既有 `sb_bunker` Alpha Scissor 差异，未越权触碰）；有头实机暖金光柱、菱标与卡车绕行观感待试玩确认。

- **2026-12-01 FPS/TPS 玩家寻敌指引系统（地面流动箭带 + 视野外敌军方向标 + `[Tab / T]` 一键战术扫描）**：
  - **核心改动**：[stage.gd](../../scripts/chronicles_tps/stage.gd) 扩展 `_resolve_nav_guidance()`、`_find_priority_enemy_target()`、`_collect_enemy_markers()`、`_update_enemy_sight_timer()` 与 `trigger_enemy_scan()`（绑定 `[Tab / T]`，`6.0s` 持续 / `5.0s` 冷却），实现残敌收尾（`≤4` 名）、Boss 优先、最近敌军 `≥28m`、脱敌 `≥2.6s` 与残余敌营自动地面流动箭带锁定（贴脸 `<5.2m` 自动收起，不干扰残血热汤箱/开战电台/撤离光柱既有高优先级）；[hud.gd](../../scripts/chronicles_tps/hud.gd) 新增 `_compute_enemy_hud_layout()` 统一驱动视野外敌军方向标（常驻最多 4 个 / 扫描态最多 6 个，区分 Boss/空军/载具/敌营/敌堡/步兵且与主导航边缘指针去重）、扫描态视野内全图青红四角透视框、雷达声呐扩散波纹与敌军脉冲高亮环，并在雷达左侧新增 `EnemySeekCard`（对齐右侧建造栏左缘）实时显示 `[Tab]` 状态与最近敌方目标 8 方位箭头/距离；同步更新暂停菜单与 [hub_screen.gd](../../scripts/chronicles_tps/hub_screen.gd) 键位说明。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增专项 [tests/chronicles_fps_enemy_seek_regression.tscn](../../tests/chronicles_fps_enemy_seek_regression.tscn) **10 / 10（0 失败，stderr 0 字节）**，复测 [tests/chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn) **226 / 226**、[tests/chronicles_fps_tower_placement_regression.tscn](../../tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13** 与 [tests/chronicles_fps_power_limit_regression.tscn](../../tests/chronicles_fps_power_limit_regression.tscn) **9 / 9**（全部 0 失败、stderr 0 字节）；有头实机窗口下视野外敌军方向标密度、扫描透视框亮度与右上寻敌态势卡观感待试玩确认。

- **2026-12-01 拆出「英雄列传」FPS/TPS 全部 5 座 RA3 3D 防御建筑独立炮塔/俯仰炮管/真实炮口并修复防御塔与敌方投射物攻击链路**：
  - **实查结论**：核对 RA3 SDK XML（`SovietBaseDefenseGround`/`Air`/`Advanced.xml`、`AlliedBaseDefense`/`Advanced.xml`）与 `assets/ra3/chronicles_animated/*/skin.json` 确认 5 座防御建筑全部为 0 混合三角刚体绑定（`mixed_tris = 0, multi_weight_verts = 0`）；此前 `ra2_structures_3d.gd` 未将单壳 `NEWSKIN` 按骨骼拆分出独立底座/炮塔/炮管子件，其中 `sb_flak` 未识别原版 `<Turret TurretNameKey="Bone_Contact_Point_02" TurretPitch="Bone_Contact_Point_01"/>` 而被迫写死 `rotates_whole = true` 整楼打转且无法抬头，`pitch` 绕 `Vector3.FORWARD` 反向，`_recoil` 后坐未生效，`player_defense.gd` 与 `enemy_structure.gd` 未取真实炮口发射，且 `fx_pool.gd` 敌方火箭/炮弹漏检 `is_friendly` 导致首帧撞自身 `enemy_hit_pts` 自爆并穿过 Layer 8 防御塔。
  - **实际改动**：`ra2_structures_3d.gd` 新增 `TURRET_SPLITS` 与 `_commit_submesh()`，按原版骨骼层级将 5 座防御建筑拆分为静止底座（`rig_holder`）+ 独立 360° `TurretPivot` + 独立抬头 `PitchPivot`（绕 `+Z` 正向抬头）+ `GunRecoilHolder`（沿 `-X` 后坐回弹）+ 原版真实炮口 `MuzzlePoint_*`（支持双/三炮口交替，取消 `FLAK_TOWER` 整楼旋转），同步更新 `tools/ra3_mirage/import_chronicles_animated.py` 导出 `<Turret>` 元数据；`player_defense.gd` 与 `enemy_structure.gd` 统一改用 `struct_3d.get_muzzle_world_pos()` 与高低俯仰追踪、建筑外缘射程判定（`enemy_structure.gd` 将 `col_body` 提升为成员变量）；`stage.gd` 补齐防御塔攻击克制飘字、向 `fx_pool.step_fx()` 透传 `friendly_hit_pts`，并新增 `_resolve_enemy_shot_los()` 接入 `_on_enemy_hitscan` / `_on_structure_fired`（Layer 1 实体掩体与卧倒沙袋挡弹，区分主角站立 `y+1.32m` 与卧倒/滑铲 `y+0.52m`，放行对 `radio` 命中 `RadioBase`，挡弹时截断视觉弹道并溅起火花且 0 掉血）；`fx_pool.gd` 修正敌我投射物碰撞分流、Layer `1 | 8` 射线检测与起伏地面高度；同步修复 `hud.gd` 雷达绘制循环内 `sz` 变量作用域编译错误。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过更新后的 [tests/chronicles_fps_defense_attack_regression.tscn](../../tests/chronicles_fps_defense_attack_regression.tscn) **13 / 13**（含掩体挡弹、卧倒沙袋挡弹、开阔受击与电台不误挡 4 项新增断言）、复测 `chronicles_tps_regression.tscn` **231 / 231**、`chronicles_fps_tower_placement_regression.tscn` **13 / 13** 与 `chronicles_fps_power_limit_regression.tscn` **9 / 9**（均 0 失败、0 报错）；有头实机 5 座防御建筑炮塔转向、防空炮双管抬头仰射、后坐与掩体挡弹火花观感待重启试玩确认。

- **2026-12-01 第三幕重构为《红警3：起义时刻》黑狱盟军主基地遭遇战攻坚（`skirmish_assault`）**：
  - 拆自正版起义战役地图 `camp_ep01_y02_blacksite_davis`（`blacksite_base` `176m×176m`、239 段道路、63 种原版 3D 军事设施共 302 实例）并新增提取 5 座盟军真 3D 老巢建筑（建造厂 `ab_conyard`、发电厂 `ab_power`、光谱塔 `ab_prism`、矿石精炼厂 `ab_refinery`、空军指挥部 `ab_airfield`）；第三幕由原 3 波守电台彻底改版为 **18 座三层纵深盟军老巢攻坚战**（6 核心建筑 + 3 电厂 + 2 矿厂 + 3 光谱塔 + 4 机枪碉堡 + 14 初始驻防），支持绕西拆电厂令敌军电网瘫痪与光谱塔断电熄火、拆矿厂爆 `+320` 补给与拖慢反攻、建造厂自动抢修、AI 周期步坦空混编反攻、犀牛坦克编队上限升至 4 辆随行推进及突入核心区触发海豹队长 Boss 决战。详见 [SESSION_2026-12-01_FPS_ACT3_SKIRMISH_BASE.md](SESSION_2026-12-01_FPS_ACT3_SKIRMISH_BASE.md)。

- **2026-12-01 FPS/TPS 友军增援全面升级为运输机 + 降落伞 4 秒空降援助**：
  - **核心改动**：[bake_ra2_vxl_3d.mjs](../../../tools/bake_ra2_vxl_3d.mjs) 从正版 Steam RA2 MIX 烘焙原版空降运输机 [PDPLANE.v3d](../../assets/ra2/vxl_3d/PDPLANE.v3d)（26,452 三角形，3,452 阵营重映射顶点，机头严格朝 `-Z`、保留原版 VXL 法线高光融合）；新建 [paradrop_plane.gd](../../scripts/chronicles_tps/paradrop_plane.gd)（`ChroniclesParadropPlane`）驱动苏军涂装运输机在落点上空横向飞掠并平滑淡出离场；[ally_soldier.gd](../../scripts/chronicles_tps/ally_soldier.gd) 与 [stage.gd](../../scripts/chronicles_tps/stage.gd) 改造 `[4~7 / 9]` 全部友军增援为 `26.0m` 高空开伞精准 **4.0 秒** 着陆（保留原补给费用与部署上限，空降期即计入上限、不吸地面仇恨、载具暂关 `Layer 8` 防穿模壳、落地收伞恢复碰撞壳并播着陆环与音效，切幕自动收伞清理运输机）；[sprite_billboard.gd](../../scripts/chronicles_tps/sprite_billboard.gd) 新增 `allow_full_shp_frames` 修复多帧动画 SHP（`PARACH` 40 帧，2× 细节页 `PARACH_0.png`）被默认 `dmg=1` 锁死第 0 帧的缺陷；[hud.gd](../../scripts/chronicles_tps/hud.gd) 与 [hub_screen.gd](../../scripts/chronicles_tps/hub_screen.gd) 同步更新头顶空降倒计时、雷达空降脉冲圈与「伞兵援助」侧栏文案。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 `--import` 0 报错、[tests/chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn) **239 / 239**（含新增 4 项 `PDPLANE.v3d`、开伞悬空、2.0s 中空展开帧与 4.0s 精确贴地收伞断言）及 `tower_placement` 13/13、`power_limit` 9/9、`defense_attack` 13/13、`enemy_seek` 10/10 均 0 失败、stderr 0 字节；有头实机抬头观感、运输机飞掠速度与 4 秒落伞节奏待试玩确认。

- **2026-12-01 FPS/TPS 建筑追加真 3D 建造展开动画**：
  - **核心改动**：[tps_ra3_structure.gdshader](../../shaders/tps_ra3_structure.gdshader) 与 [ra2_structures_3d.gd](../../scripts/chronicles_tps/ra2_structures_3d.gd) 在保持 `cull_back, depth_draw_opaque` 与刚体炮塔拆件前提下新增世界高度自底向上实体焊接裁切（`build_progress`/`build_base_y`/`build_height`/`build_glow_color`）、4 角工业钢构施工脚手架（`BuildScaffoldRig`）、攀升扫描焊环（`BuildScanRing`）、破土顶出、炮管收纳抬头自检与磁暴球后段点亮，完工自动退收并同帧 `remove_child` 清树；[player_defense.gd](../../scripts/chronicles_tps/player_defense.gd) 为玩家新建 `[1~3 / 8]` 防御塔/电厂接入 `1.25s` 暖金焊接建造动画与 `PlaceBuilding` 音效（开局默认电厂直成，建造期暂不开火、落锁即刻接敌并触发竣工环）；[enemy_structure.gd](../../scripts/chronicles_tps/enemy_structure.gd) 与 [stage.gd](../../scripts/chronicles_tps/stage.gd) 为第三幕盟军建造厂竣工落成建筑接入 `1.15s` 超时空蓝展开动画，并在头顶血条显示「建造 XX% / 建造中」。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 [tests/chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn) **241 / 241**（含 2 项起播/竣工断言）及 `tower_placement` 13/13、`power_limit` 9/9、`defense_attack` 13/13、`enemy_seek` 10/10（均 0 失败、stderr 0 字节）；有头实机脚手架比例、焊光亮度与展开节奏待试玩确认。

- **2026-12-02 FPS/TPS 主角血量条改回主角头顶显示**：
  - **核心改动**：按用户要求将主角血盾条从身体左侧竖向弧形槽改回主角头顶正上方横向血盾卡片。`scripts/chronicles_tps/player_controller.gd` 的 `get_head_hud_pos()` 改为 `global_position + Vector3(0.0, 1.15 if is_prone else 2.08, 0.0)`（站立位于 1.76m 身高正上方、卧倒自适应压低），右侧身体外缘竖向弧形耐力条 `get_stamina_hud_pos()` 保持不变；`scripts/chronicles_tps/hud.gd` 的 `_draw_player_world_hud()` 改为紧凑横向血盾卡片（宽 `148px`，底部小指向三角贴合头顶，顶部精简老兵/篝火微标与 `HP/MAX (+盾)` 读数、5 等分分段主血条与白色受击缓降尾、开启金鳞护盾时上方动态展开青蓝护盾副条与余时、残血 `<30%` 外侧弹出 `[H]` 热汤急救提示，并在靠近准星 `<92px` 时平滑向左上让位降透明）。
  - **验证范围**：同步更新 `tests/chronicles_tps_regression.gd` 站立/卧倒头顶锚点断言，Godot 4.7.2 无头隔离存档实测通过 `chronicles_tps_regression.tscn` **275 / 275（0 失败、0 SCRIPT ERROR）**；有头实机头顶血条观感、开盾展开与残血提示位置待试玩确认。

- **2026-12-02 FPS/TPS 鼠标中键旋转建造盘（按住拖动 + 切出保持 + 局部战术慢动作）**：
  - **核心改动**：按用户确认方案，在 `scripts/chronicles_tps/stage.gd` 新增旋转建造盘状态机（`open_build_wheel()` / `close_build_wheel()` / `apply_build_wheel_drag()` / `step_build_wheel_rotation()` / `confirm_build_wheel_selection()`）：按住鼠标中键（`MOUSE_BUTTON_MIDDLE`）立即弹出 9 扇区全息旋转建造盘，屏蔽武器开火/精瞄与 3D 相机转动，并将局部 `tactical_time_scale` 与 `player_controller.gd` 的 `sim_time_scale` 平滑降至 `0.25×`（不改 `Engine.time_scale`，主角位移与重力严格按物理时间缩放无失真）；支持**按住中键拖动选定扇区松开即刻建造/进入 3D 选点放置**（拖回圆心死区松开取消），也支持**轻点中键（≤0.30s 且拖动 <28px）切出保持**后自由滑动鼠标或滚动滚轮旋转选定、左键确认、右键/`Esc`/中键关闭，且 3D 选点中按中键可无缝切回换选、暂停/切幕/阵亡/Boss 二阶段 1v1 封锁时自动安全关闭；`scripts/chronicles_tps/hud.gd` 新增 `RadialBuildWheel` 绘制层（旋入弹性展开、双层反向旋转全息棘轮外环、9 扇区原版 RA2 Cameo 图标与「没钱/缺电/已满」警示条、内圈旋转对齐指针翼片、虚拟拖拽激光光标、圆心详情屏与顶部慢动作胶囊），同步更新暂停菜单、右侧建造栏标题与 `scripts/chronicles_tps/hub_screen.gd` 操作说明。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增专项 `tests/chronicles_fps_build_wheel_regression.tscn` **20 / 20**、既有 `tests/chronicles_fps_tower_placement_regression.tscn` **13 / 13** 与 `tests/chronicles_tps_regression.tscn` **275 / 275**（共 **308 / 308 全绿、0 失败、0 SCRIPT ERROR**）；有头实机转盘观感、旋转阻尼与按住中键拖动甩盘手感待试玩确认。

- **2026-12-02 FPS/TPS 主角头顶血条去除卡片底板遮罩**：
  - **实查与改动**：`scripts/chronicles_tps/hud.gd` 的 `_draw_player_world_hud()` 先前在血条外包裹了半透明深蓝黑矩形底板（`card_rect`）、外阴影、青色卡片边框与底边指向三角，视觉上多出一整块遮罩。现已全部移除，改为紧贴血条的 1.5px 细描边纯血盾条（宽 `136px`、高 `8.5px`，保留暗底槽、受击白色缓降尾、顶部高光与 5 等分刻线），精确血量读数与老兵/篝火微标以无底板带阴影浮动文字置于条上方，护盾副条紧贴主血条正上方展开，准星避让与残血 `[H]` 热汤急救提示保持不变。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `chronicles_fps_enemy_seek_regression.tscn` **13 / 13** 与 `chronicles_tps_regression.tscn` **275 / 275**（均 0 失败、0 SCRIPT ERROR）；有头实机亮/暗背景可读性与观感待试玩确认。

- **2026-12-02 FPS/TPS 主角治疗专属音效、随身 3D 治疗特效与绿色飘字**：
  - **实查与改动**：此前 FPS 模式随身热汤 `[H]`、热汤补给箱 `[E]`、战场急救箱与老兵晋升回血均借用 `IronCurtainDeflect` 铁幕盾响，且主角身上无 3D 治疗特效与绿色回血数字。现已在 `scripts/chronicles_tps/player_controller.gd` 的 `visual_root` 下挂载随身 3D 特效 `HealBodyFx`（脚底扩散翡翠环 + 全身升腾扫描环 + 无顶底盖通透翡翠光柱 + 胸口柔绿 `OmniLight3D` + 14 枚程序化纹理 3D 绿十字/微粒螺旋上升，支持站立/卧倒高度自适应与播完自动隐藏），统一由 `trigger_heal_fx()` 播放仓库已注册的正版 RA2 治疗箱音效 `HealCrate`（`assets/ra2/sfx/gcraheal.wav`，`0.18s` 节流）；`stage.gd` 清理旧 `IronCurtainDeflect` 误用、为篝火暖身与脱战持续回血接入 `pulse_regen_heal_fx()` 柔和飘升绿/暖金微粒，并在 `_on_player_healed()` 经 `hud.gd` 新增的 `heal` 飘字分支弹出亮绿 `+%d` 数字。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测扩充版 `tests/chronicles_tps_regression.tscn` 全部 FPS/TPS 战斗/治疗/后花园用例 **257 / 257 通过（0 FAIL）**（含新增热汤 `[H]` 音效/光环/绿十字/补光/飘字、自动收起与急救箱/篝火回血断言）；末尾第 2196 行加载主线 RTS `battle_screen.gd` 时受同仓并行编辑 `scripts/rules/hollywood_heroes.gd` 编译错误打断并触发 180s 超时，待主线并行修改收口后可复跑完整 277 项，有头实机观感与实听待试玩确认。

- **2026-12-02 FPS/TPS 寻敌改为全被动触发，并新增 `Tab` 与鼠标中键双入口调起旋转建造盘**：
  - **实查与改动**：按用户要求取消主动寻敌按键并让 `Tab` 与鼠标中键共同调起建造盘。`scripts/chronicles_tps/stage.gd` 移除 `KEY_TAB` / `KEY_T` 主动扫描入口、`trigger_enemy_scan()`、`enemy_scan_timer`/`enemy_scan_cooldown` 与 `tab_scan_hint_active` 提示逻辑，改为全被动机制：默认隐匿不标敌，攻击我方的敌军/敌方防御建筑立即标出 `8s`（`mark_enemy_attack_revealed`），战斗阶段连续 `≥6.0s`（`PASSIVE_SEEK_DELAY`）未在前方 `36m` 无遮挡视野看到敌方目标时自动激活 `passive_enemy_seek_active`（释放声呐脉冲环、雷达标出全图敌军/敌营、HUD 追踪框与视野外方向标、3D 地面流动箭带锁定最高优先级目标），玩家直视到无遮挡敌军后自动解除；同时为旋转建造盘新增 `build_wheel_hold_source`（`"tab"` / `"middle"`），令 `Tab` 键与鼠标中键完全对等（均支持按住拖动松手即建、拖回圆心取消、轻点切出保持、跨键互通关闭、Boss 1v1 结界封锁拦截与非无头按住松开兜底检测），并在 `_set_paused(false)` 释放 GUI 焦点防 `Tab` 被 `ui_focus_next` 吞掉；`scripts/chronicles_tps/hud.gd` 移除屏幕上方按 Tab 提示条、将 `EnemySeekCard` 改版为「被动寻敌」状态卡并按 `hold_source` 动态刷新建造盘中心与底部提示，同时抽离 `_build_wheel_sector_palette()` 重构旋转建造盘扇区配色——可建造的苏联伞兵/装甲单位改用深战术蓝底 + 冰青边框 + 琥珀金外沿弧（选中态亮蓝底 + 暖金框，圆心角色标与指针同步去红），彻底消除与「没钱 / 绝境禁建」暗红底色混淆的问题；同步更新 `fps_loading.gd` 与 `hub_screen.gd` 按键说明。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过更新后的 `tests/chronicles_fps_enemy_seek_regression.tscn` **11 / 11**、`tests/chronicles_fps_build_wheel_regression.tscn` **27 / 27**（含可建造苏联单位冷色底与没钱/禁建暗红底色分离断言）、`tests/chronicles_fps_tower_placement_regression.tscn` **13 / 13** 与 `tests/chronicles_fps_loading_and_weapon_regression.tscn` **49 / 49**（共 **100 / 100 全绿，0 失败，`scripts/chronicles_tps/` 0 报错**；stderr 仅含工作区其他未提交文件的无关报错）；有头实机 `Tab`/中键甩盘手感、取消暂停后 `Tab` 焦点表现、扇区色彩观感与被动寻敌节奏待试玩确认。

- **完整会话交接记录**：见 [SESSION_2026-11-30_HERO_CHRONICLES_TPS_AND_3D_GARDEN.md](SESSION_2026-11-30_HERO_CHRONICLES_TPS_AND_3D_GARDEN.md)。
