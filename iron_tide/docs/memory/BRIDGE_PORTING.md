# 桥梁移植交接

1. 对照原图和可玩边界，逐座清点高桥、低桥、断桥及维修小屋。逐端记录桥面宽度、引道、地面高差、坡向和边界裁剪。分别核查桥上与桥下路线、遮挡，以及每段损坏和修复后的通行。
2. 好莱坞第二关曾出现坦克贴桥边突然掉到街面的故障。旧排序逻辑按车心所在格清除桥面状态。移植高桥时，让单位在实际移动后更新所在层，车身、阴影和选中标记共用桥面高度。车辆沿引道上下桥，完整桥面限制侧向越界，街道上的单位可从桥下横穿。
3. 用实际战场车辆走过引道，连续向桥边横移，再从桥头驶离。另从街道横穿桥下，核对高度和遮挡。逐桥记下实车走过的端点、测试的单位和编队规模，同时记录地形数据核查范围。

## 第二关的依据与覆盖

尤里本地逆向重建的 `src/object/foot.cpp` 记录了单位查询并保存 `onBridge`。好莱坞的桥侧阻挡和三格引道渐升属于移植近似。好莱坞街道沿用平面网格。玩家点击可见桥面时，移动命令按坡高反投影得到桥面坐标，经原图桥头接通街道路径与桥面路段。抵达需同时满足位置和层级。下桥时保留街道目标，避免转弯擦过入口再次上桥。参考 `ts-ra2/src/game/action/OrderUnitsAction.ts` 的 Bridge/Ground 目标模式和尤里逆向资料的单位 onBridge 状态。桥头选路是本项目实现。

2026-11-25 核对了好莱坞六座高桥、十一处可玩桥头。车辆层级用例在 u=150 的桥用灰熊坦克实测，第二关场景共通过 56 项检查。大编队自动选桥头和冷读档仍待实测。

2026-11-25 后续 `tests/hollywood_campaign.tscn -- --bridge-orders` 在实际战役用 `_issue_order` 指挥 SREF，Godot 4.7.2 无头运行 10 项通过。南段 u=56 桥实车从街道上桥、停在所点位置、下桥返回街道，以及从正下方绕入口抵达上层。原 `--bridge-tech` 56 项通过。测试从右键命令处理函数输入世界坐标，覆盖单车物理移动，未逐像素复现玩家截图或验证密集编队。日志 `%TEMP%/holly-order-final.log` 与 `%TEMP%/holly-order-tech.log`。

- [六座桥的原图坐标、宽度、引道与维修设施](SESSION_2026-11-25_HOLLYWOOD_ALL_BRIDGES.md)
- [车辆移动修复和测试记录](SESSION_2026-11-25_HOLLYWOOD_BRIDGE_MOVEMENT.md)
- [车身、阴影与选中圈接地记录](SESSION_2026-11-25_HOLLYWOOD_BRIDGE_CONTACT.md)

## 桥下单位提示

好莱坞高架桥下的地面单位使用零售 rulesmd.ini 指定的 BEHIND 动画。素材来自 BEHIND.SHP 和 ANIM.PAL，保存于 assets/maps/yr/behind.png。提示绘制在桥面之上，跟随单位位置，沿用战场的观察方可见性检查。Godot 窗口从战役指挥室进入第二关，使用灰熊坦克穿过桥下并在桥面中央核看四枚箭头。命令参数为 --bridge-tech --bridge-picture，日志位于 %TEMP%/holly-behind-test.log，截图位于 %TEMP%/hollywood-bridge-field.png。目视覆盖己方车辆，敌方隐身与迷雾组合沿用已有判定。

## 跨地图桥下提示

桥下四箭头读取单位每次深度排序时更新的遮挡状态。立交桥提供街道与桥面的位置关系，跨水桥使用舰船所在水格与完整桥面的交集。桥旁排序缓冲区、低桥封闭水格与断桥缺口均排除。显示时继续检查玩家视野和单位可见性。

Godot 4.7.2，隔离用户目录，tests/bridge_indicator_regression.tscn 在原版和扩展规则下分别进入 yr_unrepent、river_delta 和 yr_crctbrd，验证驱逐舰、桥面坦克、离桥和断桥状态，共 24 项通过。好莱坞 --bridge-tech 回归 59 项通过。此次跨地图测试验证运行状态，窗口画面依据前次好莱坞验证。

## 全仓 9 张高桥地图立体立交收口（2026-11-30）

将全仓剩余 7 张高桥遭遇战地图（`yr_amazon` 4 桥、`yr_bayopigs` 2 桥、`yr_grinder` 4 桥、`yr_pacific` 4 桥、`yr_potomac` 2 桥、`yr_seaofiso` 1 桥、`yr_unrepent` 4 桥，共 21 座高桥、42 处桥头，连同既有 `yr_all02umd` 与 `yr_hills` 合计 9 张高桥图）全部统一接入 `NativeMaps.OVERPASS_IDS` 与 `hills_overpass.gd` 立体分层系统：
- **3 车道展开与平直跨水高桥几何**：7 张跨水高桥两端原图悬崖已高出水面 +4 格（`deck_rise = Vector2.ZERO`），底层加载重烘后的 `*_bridge_ground.png`，独立桥面绘制在 `DepthLayers.BRIDGE_DECK (-3701)` 上（直绘 192×192 SHP，与两端桥头及 `yr_unrepent` 中间共用桥墩严丝合缝，彻底消除非立交爬坡拱起；`yr_hills` 与 `yr_all02umd` 保留既有 `RISE` 立体爬坡）；每座高桥均展开原版对称 3 车道（`lane in [-1, 0, +1]`），3 辆坦克可并排通行。
- **桥下舰船与陆地立体遮挡修复**：修复 `battle.gd` 中桥下舰船二次套用已压低 `u.z_index` 导致沉到 `GROUND (-4000)` 以下（`-4053`）及旧 1 格宽 `near_deck` 覆写 3 车道外侧舰船 `BEHIND` 四箭头的问题；现在桥下舰船稳居 `GROUND (-4000) < ship_z < BRIDGE_DECK (-3701)`、全 3 车道宽透出原版 `BEHIND` 提示并在断口/离桥时清除；`yr_seaofiso` 桥下岸边陆地支持陆军立体穿桥底；`yr_unrepent` 中间单格共用桥墩支持两段高桥连续直穿不误触发 `hollywood_street_goal` 拦截；`bridge_damage.gd` 对全部 `overpass` 地图统一结算断桥时桥面 3 车道单位坠毁且保护桥下舰船与陆军存活。
- **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 `tests/high_bridge_overpass_regression.tscn`（**93/93 PASS**，覆盖全部 7 图 21 座高桥 3 车道逐格上桥/反投影/下桥、3 车灰熊编队常规点击过桥、桥下驱逐舰穿行、岸边陆军穿桥底、双段中墩直穿、断桥杀桥面保桥下及修复恢复）、`tests/bridge_indicator_regression.tscn`（**24/24 PASS**）、`tests/hills_bridge_layers.tscn`（exit 0）、`tests/hollywood_campaign.tscn --bridge-orders`（exit 0）、`tests/five_mission_parity_regression.tscn`（主用例 62/62 + `--bridges-deep` 11/11）及 `tests/all_map_slope_audit.tscn`（50 图 / 39 原图 0 失败）；经授权有头实机 4 图抽拍（`.validation/high-bridge-overpass-20261130/grid_4overpasses_final.png`）肉眼确认 `yr_bayopigs`、`yr_amazon`、`yr_unrepent`、`yr_seaofiso` 直桥严丝合缝、3 车并排在桥上、驱逐舰半截探出桥洞压在桥下并透出全宽 `BEHIND` 四箭头。

## 原图天生断桥初始化与修复补全（2026-12-01，`yr_shrapnel` 弹片山）

全仓 39 张零售地图逐格扫描确认，仅 **`yr_shrapnel`（红警2 · 弹片山，SNOW 剧场）** 在零售原图中自带 2 座开局预断低桥（通往东南彩矿岛）：
- **竖向断桥**：`x=104..106, y=90..100`（`y=94` `LOBRDG09`、`y=95` `LOBRDG27` 断口水面、`y=96` `LOBRDG08`，两端 `CABHUT` `(103.5, 91.5)` / `(107.5, 99.5)`）；
- **横向断桥**：`x=88..98, y=102..104`（`x=92` `LOBRDG18`、`x=93` `LOBRDG28` 断口水面、`x=94` `LOBRDG17`，两端 `CABHUT` `(90.5, 101.5)` / `(96.5, 105.5)`）。

此前存在 4 处叠加问题导致玩家看到断桥却无法修复或修完仍呈断桥：
1. `bridge_sections.gd` 的 `native_horizontal()` 漏掉横向断口 `LOBRDG28`，导致横向断桥若首格落到 `LOBRDG28` 会错按竖向切分；
2. `native_maps.gd` / `bridge_damage.gd` / `battle.gd` 未识别原图预断格 `LOBRDG27`/`LOBRDG28`，开局把断口水面标成陆地可通行、两端维修小屋标成 `bridge_repaired = true`，致使工程师无法进入修桥且陆军可踏水过断口；
3. `native_bridge_art.gd` 的 `overlay_key()` 未将原图断口/残边图块（`LOBRDG08/09/17/18/20/22/24/26/27/28`）归一到完好低桥面板（`LOBRDG01`/`LOBRDG10`/完好桥头），且 `rebuild()` 在 `broken` 为空时直接早退，导致底图 `yr_shrapnel_terrain.png` 上的原图断口在修好后仍被裸露显示；
4. 既有旧存档（如进行中的远征存档）缺少预断桥初始化状态，读档后两座桥仍处于无法修复的伪完好态。

- **实际修改入口**：
  - `scripts/world/bridge_sections.gd`：`native_horizontal()` 补齐 `number == 28`。
  - `scripts/world/native_maps.gd`：新增 `prebroken_bridge_cells`、`prebroken_bridge_sections`、`prebroken_bridge_spans` 解析与缓存；同时在连通分量分组时剔除全仓零售图中西木地图编辑器遗留在纯陆地上的 **23 处 0 精灵低桥废旧占位格**（`yr_crctbrd` 18 处、`yr_lostlake` 4 处、`yr_shrapnel` 1 处，均只有 `OverlayData=0/2` 无 `:1` 桥面精灵），彻底修复 **`yr_crctbrd`（尤复 · 电路板）南侧大桥（`x=52..54, y=121..126`）南端维修小屋 `(55.5, 127.5)` 被陆地废旧格 `(55..60, 128)` 抢占绑定导致炸桥后无法从南岸修桥**的缺陷。
  - `scripts/world/bridge_damage.gd` & `scripts/world/battle.gd`：新增 `ensure_initial_breaks()`（由 `INITIAL_BREAKS_KEY = "native_prebroken_initialized"` 防重），新开局及未迁移旧档读档时自动将天生断口节段置 `health = 0.0`、阻断陆军/放行舰船、将两端 `CABHUT` 置为可修态（`bridge_repaired = false`）；已修复并新存的存档读档时保持完好。
  - `scripts/world/native_bridge_art.gd`：新增 `intact_name()` 与 `_span_matches_baked()`，开局保持原图断口时零额外 patch，修复任一座或全部两座断桥后自动基于 `*_bridge_ground.png` + `*_bridge_atlas.png` 合成完整木桥面板覆盖底图断口；修好后再于其他节段炸断时，原天生断口绘制完整木板而新断口准确呈现断口边缘。
  - `tests/bridge_art_regression.gd`、`tests/native_maps_regression.gd` 与新增 `tests/all_maps_bridge_audit.tscn`（`all_maps_bridge_audit.gd`）：覆盖 `yr_shrapnel` 双规则天生断桥全链路，以及全仓全部 15 张带桥零售图 + 11 张自制/远征图逐桥检验小屋绑定、炸桥、两岸工程师下单修理、远端小屋修复与冷读档持久。

**验证范围与结果（Godot 4.7.2 无头隔离存档）**：
- `tests/all_maps_bridge_audit.tscn`：**1,048 / 1,048 PASS（0 失败，exit 0）**，覆盖全仓全部 15 张带桥零售图（13 遭遇战 + 2 战役）与 11 张自制/远征图每一座桥与每一座维修小屋；
- `tests/bridge_art_regression.tscn`：**218 / 218 PASS（0 失败，exit 0）**，并已目视核对生成的 `shrapnel_repaired_0.png`、`shrapnel_repaired_1.png` 两座补全木桥严丝合缝；
- `tests/bridge_sections_regression.tscn`：**344 / 344 PASS（0 失败，exit 0）**；
- `tests/high_bridge_overpass_regression.tscn`：**93 / 93 PASS（0 失败，exit 0）**；
- `tests/bridge_indicator_regression.tscn`：**24 / 24 PASS（0 失败，exit 0）**；
- `tests/hills_bridge_layers.tscn`：**exit 0**；
- `tests/all_map_slope_audit.tscn`：**50 图 / 39 原图 0 失败（exit 0）**；
- `tests/native_maps_regression.tscn`：`yr_shrapnel` 及全部 16 张带桥地图 0 失败（全仓 34 图中仅 3 张无桥地图 `yr_tsunami`/`yr_dustbowl`/`yr_newhghts` 存在既有斜坡出生点旧项）。
- **待验证范围**：有头实机窗口中在《弹片山》远征旧档与《电路板》南桥中派工程师走入维修小屋修桥与部队过桥的实机画面观感待试玩确认。

## 尤复全量遭遇战新增 45 张带桥图接入（2026-12-03）

随尤复剩余 89 张官方遭遇战地图全量移植，新增 45 张含桥图（30 张新高桥纳入 `OVERPASS_IDS`、5 张高桥+低桥混合图、6 张天生预断高桥图、2 张天生预断低桥图、208 座有效桥跨、380 座 `CABHUT`）：
- 补齐 6 大剧场全量 `Ovrps01..16` 与 `Ovrpsb01..16` 高桥桥头识别（含 `SNOW` 木质高桥 `781..796`）；
- 打通高桥+低桥混合图立体分层渲染（`Ground` 加载 `*_bridge_ground.png`、`overpass` 仅绘高桥、`bridge_art` 的 `draw_low_only` 仅绘低桥）与按桥型分流的断桥坠毁结算；
- 新增天生预断高桥（残边帧 `local 8 -> local 7`）自动配对补全与修复归位，同时放宽 `bind_bridge_huts()` 半径至 `CELL * 5.2` 以覆盖原图 5.0 格斜向高桥头小屋；
- 无头隔离专项 `tests/yr_all_skirmish_audit.tscn` **3,136 / 3,136 PASS**，`high_bridge_overpass_regression` **93/93 PASS**，`hills_bridge_layers` / `hollywood_campaign --bridge-orders` 均通过。详见 [尤复全量遭遇战地图移植交接](SESSION_2026-12-03_YR_ALL_SKIRMISH_MAPS.md)。
