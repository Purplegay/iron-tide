# 会话记录：2026-11-30 新增「英雄列传」第三人称射击（TPS）与原生 3D「后花园」

## 结论摘要

- 按用户从“炉火列传 FPS”→“改为可扩展英雄列传 TPS（首发炉火第一章试玩）”→“10,000 钻石解锁 + 军需券/战略核心双货币养成与赚取 + 通关后入驻后花园观察随机行为并增加每小时产出”→“后花园升级为原生 3D”的连续决策，已完成全套独立功能落地与闭环验证（版本号维持 `v0.35`，未打包）。
- 在隔离存档目录 `.validation/CodexIronTideValidation/attachment_fix_v1` 下运行 `tests/chronicles_tps_regression.tscn` 取得 **136 / 136 项通过、0 失败、退出码 0、stderr 完全为空**（此前已跑 `--headless --import` 退出码 0、stderr 空，48 张新提取原装贴图零报错导入）；已同步更新根目录 `docs/CHANGELOG.md`、`README.md` 与设计总览 [HERO_CHRONICLES_TPS_DESIGN.md](HERO_CHRONICLES_TPS_DESIGN.md)。
- **高难度通关自动解锁低难度 + 第一章三幕三图 5 分钟推进切图战役（2026-11-30 最新升级）**：
  - `catalog.gd` 与 `progress.gd` 实装 `difficulties_up_to()`、`compute_multi_difficulty_rewards()` 与 `pending_first_clear_difficulties()`，通关高难度自动解锁并一次性补发所有未领低难度首通奖励（新档直通绝境合计 `+10,680 券 / +356 核`；已通标准后直通绝境精准补发精锐+绝境 `+8,280 / +276`；复刷低难度 `0` 货币），`hub_screen.gd` 与 `hud.gd` 同步明示；
  - `level_builder.gd` 新增统一三幕构建入口 `build_zone()`：Zone 0 `radio_outpost`（雪夜电台 + 北口撤离光柱）、Zone 1 `frozen_convoy_valley`（36m×96m 暴风雪峡谷公路 + 起义 3D 残骸/兵站/双碉堡 + 可爆破路障 `RoadblockGate` + 渡口光柱）、Zone 2 `river_bridgehead`（破晓天光河岸码头 + 冰港船坞/龙门吊/重工车库 + 己方天启/磁暴救援车队）；
  - `stage.gd`、`ally_soldier.gd`、`enemy_actor.gd`、`fx_pool.gd` 与 `hud.gd` 贯通三幕动态切图、黑屏字幕转场 `ZoneTransitionOverlay`、随行战友沿路跟进、3 处公路伏击（新增原生 8 方向精灵 `SNIPE` 狙击手与 `GHOST` 海豹突击队）、路障 C4 爆破、第三幕 Boss「海豹先遣队长」（`GHOST_BOSS` + 顶部 `BossHealthPanel`）、雷达导航菱形及三幕各 1 件共 3/3 收集；
  - 无头隔离存档实测 `tests/chronicles_tps_regression.tscn` **165 / 165 通过、0 失败、退出码 0、stderr 为空**（同步清理列传大厅、3D 后花园、TPS 战斗字幕/提示、主菜单一键领取及战区布防/自动装配/百合子召唤中全部冗余的「（免费）」/「免费」说明，并新增大厅与后花园全节点零「免费」文本扫描断言；`main_menu_ui_regression.tscn` 58/58 通过）。
- **各难度仅首次通关发放奖励（2026-11-30 后续调整）**：
  - `catalog.gd` 新增 `difficulty_first_clear_reward()`（炉火第一章按 ×1.0/×1.45/×2.0 精确配置标准 `+2400/+80`、精锐 `+3480/+116`、绝境 `+4800/+160`）并收口 `compute_rewards()` 仅在 `won and is_first_clear` 发奖，移除波次配置 `clear_reward`；
  - `progress.gd` 新增 `cleared_difficulties()` / `is_difficulty_cleared()` 按难度独立持久化首通状态（兼容旧存档 `cleared=true` 默认折算为标准难度已首通）；
  - `stage.gd` 移除每波即时发币（保留回血/修电台/补弹/热汤整备），按难度首通状态结算；`hub_screen.gd` 与 `hud.gd` 清晰标示各难度「首通未领 / 已首通✓」、当前难度首通奖励数值及复刷/失败无货币提示；同步补回 `meta_progress.gd` 中后花园产出与通关挂机上限 `+2h` 并入；
  - 无头隔离存档实测 `tests/chronicles_tps_regression.tscn` **145 / 145 通过、0 失败、退出码 0、stderr 为空**。
- **3D 炉火挂件（炉匣 / 护肩 / 卧倒金鳞甲）易飞离问题三重根因彻底根治**：
  1. **坐标空间混用（转身绕圈乱飞）**：`visual_root` / `garden actor` 会旋转 `rotation.y = yaw`，旧版把世界空间 `cam_right`/`cam_back` 偏移直接写入子节点局部 `position`，导致角色一转身挂件就被父节点二次旋转飞到侧面或空中；已在 `hero_3d_visual.gd` 全部改为经 `global_transform.basis.inverse()` 反旋转写回局部坐标；
  2. **相机更新滞后 1 帧（甩镜头挂件甩尾横飞）**：旧版 `player_controller.gd` 与 `garden_canvas.gd` 均为“先更新 `hero_visual`、再更新相机朝向”，已全部调换为**先更新本帧相机矩阵、再用最新相机平面（`active_cam.global_transform.basis.z/x`）同帧同步挂件**；
  3. **动作/卧倒脱节与俯视视差**：在 `sprite_billboard.gd` 新增按原版 `hero_armor.gd` 同算法带帧缓存的 `frame_head_pixel()` 与 `pixel_to_billboard_offset()`，让炉匣与护肩逐帧紧跟人物真实头顶与肩背像素坐标移动，压缩深度分层至 `±0.012m` 配合 `render_priority` 消除俯视视差，并在 `Die1` 阵亡倒地时自动隐藏。
- **「永久加成仅限英雄本人，单位的加成在哪里都一样」跨模式统一落地**：
  - `catalog.gd` 与 `progress.gd` 将列传 4 轨永久养成统一为跨模式通用的自身百分比/时长加成（`hero_self_permanent_bonus(hero_id)`：每级攻击 `+6%`、最大生命 `+8%`、金鳞护盾与破盾冲击波 `+10%`、龙卫截空持续 `+1.5s`）；修正 `main_hero_progression_bonuses(hero_id)` 严格复用主线 `MetaProgress.stat_bonuses()` × `MetaProgress.unit_stat_bonus(hero_id)` × `AcademyRules.training_percent(..., HERO_TRAINING_SCALE=0.25)` 与 `skills.json` 真实档位，彻底消除 TPS 与 RTS 的公式偏差；
  - `battle_request.gd` 在 `freeze_combat_context()` 中仅于 `extensions_enabled()` 下冻结 `chronicle_hero_bonuses` 并暴露 `chronicle_hero_bonus(hero_id)`（经典 RA2 模式与旧档返回全中性 `1.0`/`0.0`）；`academy.gd:promote()` 仅对晋升后的该命名英雄本人乘算 `hp_mult`/`attack_mult`，`furnace_legend.gd` 仅对炉火本人乘算 `shield_mult`/`burst_mult` 并加上 `flak_extra_life`——普通 `E2` 动员兵与其他英雄零串味；
  - `hub_screen.gd` 与 `hero_progression.gd`（新增 `ChroniclesCatalog.has_playable_hero()` 防非列传英雄误显）双端同步展示同一份自身永久加成，无头实测真实主线 RTS 炉火与列传 TPS 总生命/总攻击倍率精确相等（`×1.2825` / `×1.1925`）。
- **彻底告别起义散装方块贴纸 + 整套提取接入 21 套《红警3：起义时刻》原版完整 3D 模型**：
  - 清空 `native_materials.gd` 中全部 `assets/ra3/terrain/*.png` 等起义散装 2D 贴图引用，基础地面与温馨小厨房/墙体改用干净的 Godot 原生程序化 `NoiseTexture2D` 与基础 PBR 材质，绝不再拿起义贴图贴方块；
  - 新建 `tools/ra3_mirage/import_chronicles_buildings.py` 从本机正版 Steam《起义时刻》`.big` 整套提取 **11 座完整 3D 基地建筑/设施/补给箱模型**入库 `assets/ra3/chronicles_props/`（完整 `skin.json` 网格 + 骨骼 rest pose + 原装漫反射/法线 PNG 贴图一体）：`sb_warfactory`（苏联重工战车厂）、`sb_crane`（工业起重机）、`sb_tech`（超级作战实验室）、`sb_conyard`（建设指挥总部）、`sb_airfield`（苏联空军机场）、`sb_navalyard`（苏联军港船坞）、`sb_barracks`（苏联兵营）、`sb_bunker`（苏联战斗碉堡）、`sb_outpost`（野战前哨指挥站）、`np_healcrate`（3D 红十字医疗箱）、`np_crate`（3D 军用补给箱）；
  - 连同 10 套载具/战机/树/石/卡车（并修复 `apoc_wreck`/`reaper_wreck` 此前指向 `wreck.json` 碎片清单导致无 `meshes` 空壳的问题，改为完整 `skin.json` + 战损焦黑炭色材质），共 **21 套整套起义 3D 模型**全面替换 5 大后花园场景（阳光后花园、地下装甲车库、战略司令室、实弹靶场、冰港停机坪）与 TPS 第一章《炉边的回音》中的方块建筑、旧吊机、方块电台、方块瞭望塔与方块医疗箱，全部经 `_has_textured_ra3_mesh()` 真网格真贴图校验通过。
- **修复 3D 后花园所有药丸按钮中文全部丢失的问题（2026-11-30）**：
  - **根因**：`scripts/chronicles_tps/garden_screen.gd` 的 `_make_pill_btn()` 此前设置了 `b.clip_text = true`。在 Godot 4 中，开启 `clip_text` 会让 `Button.get_minimum_size()` 忽略文本宽度，导致所有未设 `SIZE_EXPAND_FILL` 的药丸按钮（顶栏「← 主菜单」「英雄列传」「领收益（免费）」「收起面板」、左上 4 个视角切换按钮「小厨房/篝火/坦克坪/全览（免费）」、右侧抽屉「▸ 规则」）在 `HBoxContainer` 内全部坍缩为 `20px` 宽（仅剩左右 `10+10px` 内边距、内容宽度 `0px`），中文文字被 100% 裁没；同时底部 5 场景 Dock 在 `1280×720` 下因等分导致最长按钮「地下装甲车库 · 钻石 3000 (+12%)」也少了 `1px`。
  - **修复与验证**：移除 `_make_pill_btn()` 中的 `b.clip_text = true`，并在 `tests/chronicles_tps_regression.gd` 补齐 `_find_clipped_buttons()` 全按钮文本实测宽度防裁切断言以及 `TopBar`/`CamBar`/`BotDock` 防溢出断言。Godot 4.7.2 无头隔离实测 `1280×720` 与 `1600×900` 双分辨率下全部 15/15 可见按钮均 `CLIPPED=false`（顶栏/视角/规则按钮恢复至 `55–175px` 真实宽度，底部 5 场景按钮含 `231px` 地下装甲车库完整容纳），顶栏、视角栏、底栏与右侧抽屉零溢出零重叠；`chronicles_tps_regression.tscn` 中后花园布局与全按钮防裁字断言全通过（同仓并行改动导致的 2 项既有 `MetaProgress` 产出断言未触碰）；有头实机窗口按钮观感待试玩确认。
- **3D 后花园全屏沉浸式悬浮玻璃 HUD 重构**：彻底拆除旧版顶部三层套娃框挤压与右侧栏横向裁切溢出，改为 100% 全屏 3D 画布 + 顶部单行悬浮玻璃胶囊 + 左上轻量视角药丸 + 底部居中 5 场景 Dock + 右侧可一键收起/展开的悬浮玻璃抽屉（禁用横向滚动、全文本自动换行），并在 1280×720 与 1600×900 双分辨率下通过像素几何防裁切回归断言。
- **难度平衡、电台加固、每波即时发奖与主线英雄养成带入**：野战电台从 `450` 加固至 `1200` 耐久，敌军对电台伤害降至 `0.42×`（火箭 `0.55×`）且扩大炉火吸仇恨至 26m / 受击必盯主角，支持脱战 4s 自动缓修 `+10/s`、按 `[E]` 免费抢修 `+200` 与受击强警告；每波击退即时发奖入账（1/2/3 波 `+260/+380/+520` 券、`+8/+12/+16` 核 × 难度倍率）并回血修电台补弹补汤；`progress.gd` 新增 `main_hero_progression_bonuses(hero_id)` 将主线单位改造与英雄学院火力/生命训练及金鳞/龙卫技能卡等级完整同步带入列传 TPS 实战并在大厅「专属养成」页展示。
- **原生起义 3D 模型实装与错乱方块贴纸清理**：彻底移除 `native_materials.gd` 中把 `SUAntiAirVehicleTech3.png` / `Soviet_Treads.png` 坦克 UV 贴到建筑/电台/屋顶方块的错乱贴纸；入库 `disguise_tree02.json` / `disguise_rock01.json` / `disguise_truck01.json` 并新建 `ra3_prop_library.gd`（`ChroniclesRa3Props`），在 TPS 雪夜前哨与 5 大后花园场景实装起义原生 3D 网格（天启坦克/残骸、磁暴坦克、收割机甲、未来坦克 X-1、先锋武装战艇机、军用卡车、针叶松、阔叶树、巨岩）。
- **3D 精灵与炉火挂件比例根治**：查实 `E2` 单帧 `76×96` 含大面积透明留白（真实人物仅约 `28px` 高），旧版按整帧高度缩放导致人物仅 ~0.65m 而背包/护肩达 0.78m 盖住整个人；已在 `sprite_billboard.gd` 改为用 `RA2Art.visible_sprite_rect()` 动态测量非透明角色真实身高与脚底落地，按统一 `meters_per_pixel` 将炉火本体归一化至 `1.76m`、背后炉匣等比缩至 `0.71m`、铜钢护肩缩至 `0.53m`，同步对齐全部友军/敌军/防空履带车及炮塔 `HTK_tur` 像素尺度。
- **大厅与后花园 UI 分区优化**：重构 `hub_screen.gd` 将原本纵向长滚动的「战役 / 养成 / 后花园入驻」拆分为 3 个独立页签并在左侧英雄名册选中时自动展开对应树状子菜单，角色简介/双技能详情与 TPS 键位/回血说明改为默认收起的可折叠子菜单；同步将 `garden_screen.gd` 快捷镜头条移入 3D 画布上方释放顶栏空间，右侧规则说明改为可折叠子菜单。
- **最新扩展（48m 超大庄园 + 4 座钻石可购 3D 基地场景）**：
  - 主花园 `garden` 扩建至 `48m×48m`（草坪 `92m×92m`，木篱笆 `±23.5m`，7.6m 宽南门），东南角新增 **重装坦克演武停放坪** `GardenTankApron`（17.2m×14.2m 硬化碎石坪 + 4 座黄线坦克车位 + 挡墩 + 检修灯柱 + 南门重装车道），镜头拉远上限扩展至 `46m`；
  - 新建 `scripts/chronicles_tps/garden_extra_scenes_3d.gd`（`BackyardGardenExtraScenes3D`），新增 4 座可花钻石解锁且永久叠加全园产出的独立 3D 场景：`garage` 地下装甲车库（3,000 钻 / `+12%`）、`command_room` 战略司令室（4,000 钻 / `+15%`）、`shooting_range` 实弹靶场（3,500 钻 / `+12%`）、`harbor_deck` 冰港停机坪（5,000 钻 / `+18%`），购齐 4 场景总倍率 `×1.57`（`+57%`）；
  - `garden_canvas.gd` 实现 `switch_scene(scene_id)` 无缝热切换与按场景切换专属随机行为，`garden_screen.gd` 接入 5 场景切换栏（未购项带钻石图标、预览卡片与钻石购买确认按钮，已购项免费切换）。
- 已修复卧倒架枪因低枪口高度（0.62m）与相机背后射线碰撞导致的沙袋/近地卡枪问题，并严格按原版 `furnace_legend.gd` / `furnace_demo_stage.gd` 还原「金鳞战垒」青蓝护盾罩 + 原版金鳞卧甲 + 破盾金环冲击波，以及「龙卫截空」在炉火左右对称召出带 `HTK_tur` 独立旋转炮塔与 `1-(age/life)^2` 加速衰减青色血条的双防空履带车。
- 机制已最终收口为「10,000 钻石解锁即可免费入驻 3D 后花园享 ×1.0 基础每小时产出；打通列传激活三重凯旋特权：产出 ×1.50（S 级/全收集 ×1.75）+ 全基地离线挂机上限永久 +2h + 3D 庭院点亮红星凯旋纪念碑与庆功彩蛋行为」。

## 实际改动入口

- **主菜单与全局挂机收益接线**：
  - `scripts/screens/hud_main_menu.gd`：新增默认开放的「英雄列传」（`HeroChroniclesMenuButton`）与「后花园」（`BackyardGardenMenuButton`）主菜单入口。
  - `scripts/autoload/meta_progress.gd`：`hourly_rate()` 实时并入 `ChroniclesProgress.garden_hourly_bonus()`，入驻后花园或升级列传养成前自动先调用 `accrue_idle()` 结算旧时段。
- **可扩展「英雄列传」TPS 系统（`scripts/chronicles_tps/`）**：
  - `catalog.gd`：英雄列传注册中心（首发开放炉火 `E2` 与第一章《炉边的回音》，预留守望者 `E1` / 谭雅 `TANY` / 鲍里斯 `BORIS` 占位槽；定义 `unlock_diamonds = 10000`、4 条双货币养成轨 `UPGRADE_TRACKS`、战后军需券与战略核心结算公式及后花园日常行为库）。
  - `progress.gd`：独立持久化存档 `user://chronicles_tps_progress.json`（10,000 钻石扣款解锁、军需券+战略核心双货币升级、后花园入驻/撤出、单人及全园每小时产出计算、带 `user_data_dir` 感知的内存缓存）。
  - `hub_screen.gd` + `scenes/chronicles_tps.tscn`：列传大厅（左侧英雄名册、右侧钻石图标 10,000 购买门禁、双资源图标 4 轨养成、免费出击入口与通关后花园入驻管理）。
  - `level_builder.gd`：第一章《炉边的回音》3D 雪夜前哨电台关卡（动态篝火、3D 飘雪、旋转雷达电台、热汤补给箱、沙袋/原木/旧仓/瞭望塔掩体与 3 件可收集列传物件）。
  - `hero_3d_visual.gd` + `player_controller.gd`：统一使用铁潮原版炉火英雄外观（`E2` 8 方向高清精灵 + `ember_furnace.svg` 双排气橙亮散热炉匣 + `ember_pauldron.svg` 铜钢铆接护肩与琥珀链坠 + `furnace_prone_armor.png` 逐帧金鳞卧倒战甲），搭配防穿墙 `SpringArm3D` 越肩镜头（右键 ADS 精瞄、准星视差校正、`Q/C` 金鳞战垒无冷却卧倒 2.5× 火力与破盾/带盾起身 7.8m 冲击波、`F` 锅盖近战击退、`Space` 翻滚无敌帧、`E` 交互；完整接通列传 4 轨养成加成）。
  - `shaders/tps_billboard_remap.gdshader` + `sprite_billboard.gd` + `enemy_actor.gd` + `ally_soldier.gd` + `flak_support.gd` + `fx_pool.gd`：3D 复古红警多朝向精灵敌军（`E1`/`DOG`/`GGI`/`JUMPJET`）、3 名红军 `E2` 掉队战友、被动「龙卫截空」自动召出双 `HTK` 防空履带车对空齐射并加速衰减解体，以及 3D 弹道/冲击波/火箭弹特效。
  - `native_materials.gd`：复用仓库原生《红警3：起义时刻》无缝 PBR 贴图与法线凹凸（`grass`/`gravel`/`sand`/`soil`/`SUAntiAirVehicleTech3`/`Soviet_Treads`/`FXFactorySteam01` + Triplanar 三平面映射），全面升级 TPS 雪夜关卡与 3D 后花园及小厨房材质质感。
  - `stage.gd` + `hud.gd` + `scenes/chronicles_tps_stage.tscn`：三波递增守卫、三档难度倍率（标准 ×1.0 / 精锐 ×1.45 / 绝境 ×2.0）、四重回血体系（`[H]` 随身热汤壶瞬回 45% + 敌军掉落红十字急救箱 + 篝火暖身 `+8/s` 与脱战缓回 + 红警 5 杀老兵/14 杀三星精英自回血）、右上角旋转式红警圆形战术雷达、实体掩体防穿墙、动态准星字幕与双货币结算。
- **原生 3D「后花园」与半开放小房间厨房系统**：
  - `garden_builder_3d.gd` + `garden_canvas.gd` + `garden_screen.gd` + `scenes/backyard_garden.tscn`：原生 Godot 3D `SubViewport`（4× MSAA）+ `Camera3D` 暖阳黄昏精致立体花园（全面换装起义原生 PBR 地形/装甲与蒸汽材质，含错缝青石步石、露天篝火吊锅、反光睡莲小池塘与拱形木桥、番茄大白菜菜畦、柴火垛木墩、晾衣架、红砖花坛、木凉亭长椅、苏联红信箱、庭院路灯、木拱门篱笆与松桦林）+ **半切面可透视 3D 小房间与完整小厨房**（石基木台阶、木地板、窗台第四只白釉碗、砖砌双灶大铁锅+热气+铜水壶+屋顶冒烟烟囱、砧板番茄油盐罐料理台、多层白碗碗柜与米袋、格子布四碗木餐桌、暖黄吊灯与行军小床）；顶栏提供「查看小厨房 / 篝火庭院 / 全览花园」快捷视角；原版炉火英雄模型在厨房与庭院间自主执行 8 种随机日常行为，带精确测宽防截字的 3D→2D 气泡台词，支持 360° 自由旋转缩放与点击单位近景 3D 单独观察。
- **回归测试**：
  - `tests/chronicles_tps_regression.gd` + `tests/chronicles_tps_regression.tscn`：71 项无头全闭环断言。

## 查实的工程细节

1. Godot 4.7 静态类型推断下，遍历无类型 `Array`（如 `enemies`）或读取 `Dictionary` 字段时，使用 `:=` 会报 `Cannot infer the type`，需显式标注变量类型（`var e := e_raw as ChroniclesEnemyActor`、`var hit: bool = ...`）。
2. 为避免 TPS 下 `WASD` 前进键 `W` 与炉火主动技能冲突，炉火「金鳞战垒」在 TPS 模式统一绑定到 `Q / C`。
3. `MetaProgress.hourly_rate()` 是主菜单、驻防基地与离线结算的唯一每小时产出事实源，在其内直接叠加 `ChroniclesProgress.garden_hourly_bonus()`（未入驻时为 `0`）可同时保持既有体系零破坏与全 UI 实时同步。

## 验证范围与下次续作建议

- **已无头实测**：`chronicles_tps_regression.tscn` **61 / 61 通过、0 失败、退出码 0、stderr 为空**；`warzone_slg_regression.tscn` 复检主菜单及锁定断言全通过（89/90，唯一 1 项为工作区既有战区节点数基线差异，与本次无关）。
- **待有头实机确认**：
  1. 主菜单 6 模式按钮并排排版宽度；
  2. 炉火第一章 TPS 的越肩距离、鼠标灵敏度、雪夜光照下红警 8 方向精灵尺寸比例及三波战斗难度节奏；
  3. 3D 后花园光照色调、360° 拖拽/缩放手感及近景单独观察 3D 炉火与景点的视觉比例。
- **下次续作优先方向**（视玩家试玩反馈而定）：
  1. 根据实机手感微调 TPS 枪械后坐力、相机偏移、三波出怪节奏或 3D 后花园细节；
  2. 扩充炉火后续章节（如《热水票与旧仓》《第四只碗·河岸突围》）或接入下一位列传英雄（守望者 / 谭雅 / 鲍里斯）及更多后花园互动道具与双人互动行为。
