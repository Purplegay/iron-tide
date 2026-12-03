# 无限岛矿区和框选

2026-12-03，项目 0.37，基线 81f9897e，共享工作区未提交，未打包。

新对局由 scripts/world/native_maps.gd 加载后调用 isle_ore.gd，覆盖旧版矿格与中心模型重叠的布局。6 个固定矿场原位保留，各 9 格，普通金矿 44 格、宝石 10 格。后方依地形选侧，北边高地向侧面让出小屋空间。烘焙源仍是中心格，运行时重排。native_ore.gd 对新布局只在矿区内补充普通矿，宝石维持不可再生。现有存档坐标不迁移。take_at_drill 按矿场索引提取未认领矿格，按矿种返回可付费份数，保留末帧无收益规则。尚未接入 RA3 实体矿车与运输结算，未实测老存档。

scripts/world/ra3_world_3d_stage.gd 用 MultiMesh 表示实际矿量，首次绘制后同步矿场和矿堆可见性。拖框阈值与原版一致为 14 屏幕像素。2D 按当前身体帧的源图透明度，3D 按可见网格包围盒的投影凸包近似，排除阴影层并过滤文件名含 fx 的着色器。混选过滤普通矿车，保留 Shift 加选。未逐模型验证所有特效。

Godot 4.7.2 隔离目录运行 tests/ra3_infinity_isle_regression.tscn。普通无头 70/70，-- --mine-only 153/153，读档恢复时钟后指定矿车达到 20 份再卸空，两车共入账 1000。私有桌面 GPU -- --compat-only 127/127，覆盖一片高地 9 格点击投影、采空和重新显示、四角度加选、逆向拖框、透明区和卧倒。各组含重合基础断言。证据在 .validation/CodexIronTideValidation/isle_map_final、isle_mines_final（同级）与 .validation/isle_box_final。未做全地图性能或 RA2 vs RA3 实战验收。

## 2026-12-03 原版矿场朝向修正，0.37

本节取代前述按地形选侧的规则。用 bake_ra3_skirmish_map.parse_map_objects 回读 MapsMultiplayer.big 中 map_mp_2_rao1，原图 SHA-256 与地图 JSON 一致。按原钻井顺序，六座陆地 OreNode 的朝向为 45、-135、135、-45、135、-45 度。Neutral/Structures/OreNode.xml 的 SuggestedOffset 为局部正 X 180 SAGE 单位。isle_ore.gd 保留原始坐标和朝向，native_ore.gd 将钻井放回精确坐标，ra3_world_3d_stage.gd 应用各自朝向。新局露天矿全部位于反向半平面，北高地沿小屋与崖边折排。上版存档按完整旧矿格识别再生与共享扣减，不搬移矿堆。

Godot 4.7.2 无限岛回归 70/70，--mine-only 210/210（54 格可达、当前存档往返、两车交付 1000），隔离桌面 --compat-only 193/193（实际位置、朝向、与推荐精炼厂点的距离）。同向合图 .validation/isle_yaw_gpu_final/ore_sites.png。旧版仅用坐标夹具，未载入真实历史存档，未做 RA3 精炼厂实际建造与矿车对接。未打包。

## 2026-12-03 陆地矿场旋转托盘与吊臂，0.37

原版 BaseOreNode.xml 的 QueueDockBehavior 指定 BONE_TABLE，OreNode.xml 的 Draw_GAG 才是机械模型，静态 Platform 为底座。tools/ra3_mirage/export_ra3_skirmish_3d.py 的 export_ore_mechanism 从本机原版流导出 NBORENODE1_GAG_SKN、DROP、FILL、RETURN 和 ORE_GOLD_N1DROP 至 nb_orenode/mechanism.json。按位置、独立骨架和圆盘网格权重定位 1f82d8c3 为托盘骨，复用矿场原贴图。

ra3_world_3d_stage.gd 在实例创建时应用 GAG_DROP 首帧和矿石待机末帧，取代循环矿石脉动。set_ore_docking 接收钻井、阶段、归一化进度与相对弧度，支持 idle、DOCKING_ACTIVE、DOCKING_RETURN（反向 RETURN）、DOCKING_EXTRACT、DOCKING_MOVEBACK。ore_table_transform 供后续载车同步。无 RA3 矿车时保持静止。只接入显示，不由 RA2 采矿触发，不自动结算。托盘转角由停靠调用方提供，未实测载车和实际 RA3 停靠时序。

Godot 4.7.2 隔离桌面 --compat-only 238/238，含六处原位检查、测试驱动的 90/180 度旋转、抓斗、矿石、复位和独立性。图见 .validation/isle_table_final/ore_sites.png、ore_docking.png。无头 --mine-only 210/210，RA2 两车交付 1000。未打包。

## 2026-12-03 推广至全部 50 张 RA3 遭遇战地图，0.38

已将上述原版矿井精确坐标/朝向、背后满编 9 格兼容矿区、3D 发光矿堆（`_ore_piles`）与旋转托盘圆盘/抓斗（`OreTurntableAndCrane` / `mechanism.json`）推广至全部 50 张 RA3 遭遇战地图（621 座矿脉，详见 `SESSION_2026-12-03_RA3_ALL_SKIRMISH_MAPS_PORT.md` 第 4.1 节）。无限岛继续沿用本文件原 `SITES`/`NORTH`/`previous_rear_fields` 路径零回归（无头 `--mine-only` 210/210），其余 49 图由 `data/maps/ore/ra3_*.json` 的 `ra3_ore_sites` 与 `isle_ore.gd:_layout_ra3()` 驱动；全部 50 图通过无头 15,528/15,528 与隔离桌面真机 GPU 50/50 零失败验收及 `ra3_fire_island` 单帧矿区特写目检。

## 2026-12-03 v0.38 矿车右键固定矿井

本节取代此前“仅显示、没有实体停靠或运输结算”的说明。选中矿车右键带原版朝向的 RA3 矿井，悬停和下令共用按朝向旋转的地面范围。指派后驶入托盘，排队、旋转、吊臂装矿、离场、回精炼厂卸货，再回原矿井。未指定时仍沿用散矿逻辑。停靠按项目节奏用 1.5 秒转入、2 秒吊臂动作、1.5 秒复位，未对照原版逐帧时长。3D 代理跟随托盘骨中心。

scripts/world/ore_docking.gd 通过矿井索引关联后方矿格，保留最后一帧无收益、已认领格跳过和宝石计价。仅在停靠完成时扣实际库存，沿用精炼厂交付入账。无可提取份数就解除指定。单位 special.ore_docking 保存索引、进度和排队等待时间，不持久化节点引用。取消、改采散矿或死亡释放停靠。未增加必填存档字段。

Godot 4.7.2 隔离 APPDATA 执行 `--headless --path . --fixed-fps 60 res://tests/ra3_infinity_isle_regression.tscn -- --mine-only`。共 260 项通过、0 失败。无限岛验证光标、右键、两车轮换、矿尽、停靠中恢复、扣量、卸货入账 500 后自动返回。苏联矿车在无限岛和火山岛各装 40 份、入账 1000。日志位于仓库根 .validation/ore_orders.log。未逐图测试其余地图，未打开游戏窗口进行三维动画目检，未打包。

## 2026-12-03 v0.38 固定矿井连续返场

首趟交付无法证明后续可以进站。无限岛苏联预建精炼厂场景，指定矿井后原实现交付一次，第二趟空车在 (2670.071, 3436.873) 附近打转。A* 最后一点 (2667.5, 3437.5) 距托盘 (2670.431, 3466.536) 超过 24 的进站范围，矿车反复越过末点再转向。此时离厂已完成。基线 290 通过、1 失败。

scripts/world/ore_docking.gd 仅在已取得进站优先权、到达末路径点 12 以内、距实际泊位不超过 48 且路径未落在泊位时，将最后一段改为驶向真实泊位。保留转向、碰撞和原 24 进站条件。排队、散矿、矿量、入账与存档格式不变。

tests/ra3_infinity_isle_regression.gd 和 tests/ore_docking_regression.gd 通过隔离 APPDATA 运行 Godot 4.7.2 --headless --path iron_tide --fixed-fps 60 res://tests/ra3_infinity_isle_regression.tscn -- --mine-only，300 项通过、0 失败。无限岛和火山岛各测自动散矿和右键固定矿井各 10 趟，每趟 40 份、入账 1000。测试暂停世界更新，在趟间补矿格以隔离库存耗尽，未注入货物或资金。未验证自然再生能否长期供应、其他地图或截图原局。日志位于 .validation/oreloops_base.log、oreloops_trace.log、oreloops_final.log。未打包。

## 2026-12-03 v0.38 起义苏联矿车独立双端停靠

本节取代前文“苏联开局默认采散矿、指定矿井后通用倒车回厂、卸完强制驶离”的描述。上次修补 A* 末格只解决一处进站卡点，未限制整趟折返。无限岛旧卸货位置到矿井托盘约 72.6，通用车道直线目标约 124，存在越过托盘再折返的风险。火山岛新流程第一轮还复现了侧向进站停在末格，现按车道投影汇入。截图原局未取得逐帧日志。

依据 refs/ea-modding-support/Uprising/Xml 的 BaseObjects/BaseMiner.xml、BaseOreNode.xml 和 Soviet/Structures/SovietRefinery.xml。scripts/world/ra3_ore_route.gd 从两份 skin.json.bin 读取 DockStart、DockAction、DockEnd、QUE01 至 QUE06。矿井骨名按同哈希解析，精炼厂用导出名。scripts/units/unit.gd 在玩家移动之后、通用离场之前分流。自动绑定本厂最近矿井，右键固定矿井优先。车道交叠时不折返补入口，厂内只临时豁免本厂碰撞。scripts/world/ore_docking.gd 保留矿井机械、队列和实际扣矿，scripts/world/ra3_world_3d_stage.gd 让卸货车身跟随厂内 BONE_TABLE。状态保存在既有 special.ore_docking 字典的 leg 字段，读档后续走。非 RA3 图、其他矿车、手动散矿仍走原流程。未替换共享矿格和项目收益，矿尽等待补矿，不采用原版枯竭保底收入。

Godot 4.7.2 隔离 APPDATA，--headless --fixed-fps 60 --path iron_tide res://tests/ra3_infinity_isle_regression.tscn -- --mine-only，664 项通过。tests/ore_docking_regression.gd 对无限岛、火山岛自动和右键各验 20 趟，共 80 趟，每趟 40 份、1000 收入。每组首趟之后逐帧核对反向位移和绕行，76 趟额外反向位移均为 0。两端朝向和位置、卸货读档 7 份一次到账 175、矿尽等待和补 5 份恢复均通过。长测暂停世界更新并在趟间补库存，无直接加钱。ra3_t1_economy.tscn 海岸、yr_isleland、yr_dryheat 56 项通过。日志 .validation/oreloops_route_final.log、oreloops_routecompat_clean.log。

额外 auto_harvest_regression.tscn 66/68。CMIN 速度设零后维持手动移动 20 秒的断言在两种规则下均失败，隔离移除本轮运输入口和矿井行为改动后同样失败，保留断言。对照目录 .validation/ore_ra2_auto_1203 和 .validation/ore_ra2_baseline_1203。并行开发期间为解决编译错误补了 ra3_world_3d_stage.gd 的 yaw、ra3_soviet_protocols.gd 的 scoreable 和 ra3_tank_fx.gd 的 aid 三个显式类型。未进行三维实机目检、全图多车验证、长期自然再生评估或打包。

## 2026-12-03 v0.38 自然供矿、车道衔接与载矿显示

取代上节关于苏联固定矿井扣九格散矿、矿尽等散矿再生、长测趟间补矿的规则。RA3 图的 R3S_MINER 配 R3S_REF 走独立矿井。Ra2 车、非 RA3 地图和手点散矿仍保留原经济。原版 BaseOreNode.xml 为储量 30000、正常 250、枯竭 60。采用原版 120 满车和 24% 保底比例，保留本项目普通矿 25、满车 40 份 1000。每井初始 4800 份，末趟有多少给多少，此后每趟 9.6 份、基础收益 240。固定矿井与后方兼容矿格现在不再互扣。已有对局缺少独立储量时首次取用按满井初始化，不追扣历史散矿，不提前入账。新状态保存于 allied_state.ra3_ore_reserves，沿用地图矿井索引。

scripts/world/ra3_ore_route.gd 对车身半径内的小偏差沿行进方向并入，合并无位移的标记点切换，停靠后明确进入 prepare。scripts/world/ore_docking.gd 保留占位，economy_cycle.gd 区分备矿、装矿、离厂。ra3_ore_reserve.gd 与 native_ore.gd 依照 Uprising GlobalDefines.xml 用原生秒计时，2 秒交货后车即驶离，机械独立进行 3.5 秒返回、2 秒提取、3.5 秒复位。下一车若提前到达就在托盘上等备矿。ra3_world_3d_stage.gd 跳过不变的矿石姿态采样，机械骨骼更新合并。tools/ra3_mirage/assemble_miner_cargo.py 从已提取的 ORE_GOLD_SKN 重新组装矿车 skin 和 animations，已接入 import_soviet_t1.py。ra3_expansion_model.gd 用 SHFILL 正反向和 SHIDL 播放装矿、持有、卸矿，未声称逐帧完全复刻。

Godot 4.7.2，隔离配置 --headless --fixed-fps 30 res://tests/ra3_infinity_isle_regression.tscn -- --mine-only。tests/ore_docking_regression.gd 最终 1404 项通过、0 失败。夹具关闭其他世界更新，按物理时钟推进真实矿井恢复，不给矿格补货，不给车加货，不直接发钱。无限岛 607.27 模拟秒、火山岛 610.93 模拟秒，各自动 55 趟、55000，之后各右键 20 趟、20000。稳定行驶检测包含车道过渡，途中空停为 0，单步最大转角约 1.17 度，排除首趟、托盘正常备矿和装卸。另测独立矿井第 121 趟的保底，剩余 7 份的读档交付 175 和后续 240。详见 .validation/oreloops_supply3.log。

后台使用 tools/windows_isolated_desktop.py 和 tests/ra3_ore_frame_probe.tscn，在 2332×1312 的无限岛实战矿口分别测 1×、1.5× 各 20 秒，关闭自动存档、非远征、Auto W 抑制。修前 P95 11.297/12.028 ms。隔离复核 P95 10.275/11.316 ms，平均 121.5/110.4 FPS，最慢 146.164/44.033 ms。1× 离矿时出现单帧峰值，仅为同帧现象。主机另有游戏和多个 Godot 进程，其他负载均值约 49%，不能据此认定净加速或已消除卡顿。实机四阶段合图确认车斗有矿和卸空，证据在 .validation/CodexIronTideValidation/ore_ore_final/ore_cycle.png、run.log、host-cpu.json。前后并发编辑期间 ra3_stage_ra3_fx.gd 缺两个绘制函数，相关报错样本作废。中间隔离测试使用 .validation/ore_frame_snapshot_1203，保留本次采矿代码，使用本机较早可编译的非采矿特效文件。未修改该特效文件，未覆盖所有地图、历史存档实载和多车拥堵，未打包。

### 主工程追加复核 19:35

主工程私有桌面实测 1× 平均 123.29 FPS、P95 10.437 ms、最大 43.969 ms，1.5× 平均 114.82 FPS、P95 11.139 ms、最大 39.748 ms。两次最大帧均在装矿期间，外部 CPU 平均约 58%，不能断言因果。四阶段图已目检，见 .validation/CodexIronTideValidation/ore_live_final/ore_cycle.png、run.log 和 host-cpu.json。随后主工程无头复跑两次均在加载地图前被并发修改中的 HUD 编译阻断，先缺 Cnc4CpBar，后为 scripts/ui/hud.gd:1723 的 rcol 类型推断错误，见 .validation/oreloops_supply_live.log、oreloops_supply_live2.log（各 23 通过、72 失败）。未修改无关 HUD。1404/1404 属于隔离测试，已比对路线、储量、矿井、停靠、矿车模型和回归脚本哈希一致，三维舞台文件另有标记绘制变更。

### 主工程复核 19:37

HUD 类型修正后，前两次加载阻塞已解除。直接运行主工程，未替换任何脚本。采矿回归再次 1404/1404，.validation/oreloops_supply_live3.log。前述主工程私有桌面探针 1× 平均 123.29 FPS、P95 10.437 ms、最大 43.969 ms，1.5× 平均 114.82 FPS、P95 11.139 ms、最大 39.748 ms。两次最大帧均发生在装矿期间，未定位为某个具体函数。外部 CPU 平均占用约 58%，有其他引擎进程，存在并发干扰。无脚本错误，四阶段图已目检。最终证据 .validation/CodexIronTideValidation/ore_live_final/ore_cycle.png、run.log 和 host-cpu.json。

## 2026-12-03 v0.38 起义精炼厂赠车出生位置

取代 RA3 地图 R3S_REF 赠送 R3S_MINER 走通用厂外寻点的旧规则。SovietRefinery.xml 的 UnitCreatePoint 是局部 (37.5,0,0)，NaturalRallyPoint 75 不是出生点。production_exit.gd 按厂房模型缩放和朝向换算，保留车辆占位检查。ra3_ore_route.gd 从平台接入 ref_out 至 DockEnd，仅在车道移动中临时豁免本厂碰撞。未增加存档字段，不重新安置已出生的车。

修前 .validation/oreloops_birth_before.log 有 6 项失败，新厂和两图开局局部坐标约 (-130.78,0)、(130,0)、(77.06,-115.69)。主工程 Godot 4.7.2 --headless --path iron_tide --fixed-fps 30 res://tests/ra3_infinity_isle_regression.tscn -- --mine-only 实测 1441 通过、0 失败，无脚本错误，见 .validation/oreloops_birth_clean.log。朝向 3、1、2 在 unit_spawned 均为 (37.5,0)，朝向点积 1。新厂占位、逐帧驶出、首趟卸矿、两图 150 趟、RA2 单车读档和开局双车通过。未目检本次出生画面，未打包。
