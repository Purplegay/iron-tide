# 版本与更新内容

## v1.00.51.00 · 2026-12-04

- C++20 原生 GDExtension 第二轮热点深度优化（独立炮位空间寻敌 + 建筑/炮塔稳态休眠 + 骨骼通道预编译 + 3D 舞台帧戳同步），并顺手修复单位装卸悬空引用缺陷：
  - **C++20 建筑空间网格与统一空间寻敌内核**（`scripts/native/src/irontide_native.cpp`、`scripts/native/bin/libirontide_native.windows.x86_64.dll`、`scripts/world/battle.gd`、`scripts/units/unit.gd`）：新增 `BuildingSpatialGrid`、`spatial_sync_buildings` 与 `spatial_query_enemies`（单次原生查询完成敌对阵营/队伍过滤、精确距离裁剪、防御跳过建筑、AI 跳过墙壁与迷雾字节预筛，并按原序排序保持 tie-breaking 一致），`Unit._refresh_target` 全面迁入（`BattleNeighborhood.target_contacts_opponents` 调用 `11,061 → 0`，`-100%`）；
  - **独立炮位选敌消除 O(N²) 全图扫描**（`scripts/units/cnc4_mounts.gd`）：将 `choose()` 接入 C++20 `spatial_query_enemies` 候选空间裁剪，保留精确射程/射界/合法性/同分顺序与纯 GDScript 回退路径；原生剖析实测 `cnc4_mounts.gd::choose` 含子耗时 `2,009.6 → 127–151 ms`（`-92.5%`）、`AlliedAbilities.alive` `134 万 → 7.1 万次`（`-94.6%`）、`BattleRequest.friendly` `133 万 → 5.7 万次`（`-95.7%`）；
  - **建筑稳态休眠与闲置防御塔定时休眠**（`scripts/buildings/building.gd`、`scripts/world/battle.gd`）：放宽带静态 `special` 键被动建筑的 `set_process(false)` 休眠准入，新增闲置简单防御塔在 `_think` 冷却窗口定时休眠并在 `wake_process(accum_dt)` 精确扣减 `_think`/`_cd`，配合 `Battle._poll_sleeping_buildings()` 纯相机变化早退；`Building._process` 调用 `209,633 → 95,791~126,279`（`-40%~54%`）；
  - **骨骼动画通道预编译**（`scripts/render/native_unit_model.gd`）：首次使用时将 JSON 动画通道预编译为共享轴重排归一化 `Array[Quaternion]` + `PackedFloat32Array` + 整型 `kind` 枚举，`_sample_channels` 含子耗时 `184.2 → 87.7 ms`（`-52.4%`）；
  - **3D 舞台实体同步零分配帧戳**（`scripts/world/ra3_world_3d_stage.gd`）：`_sync_entities` 以 `_sync_stamp` 帧戳替代每帧 3 个 `alive_*` 字典与 3 个 `.keys()` 数组分配，并精简屏幕外建筑/单位查表，self 耗时 `0.67 → 0.59 ms/f`；
  - **悬空引用修复**（`scripts/units/unit.gd`）：`_weapon_for_target` 与 `_loadout_for_live_target` 入口增加 `embarked_in` 有效性校验并自动清零已释放引用，消除 Debug `Left operand of 'is' is a previously freed instance.` 报错与 Release 模板 `0xC0000005` 隐患。
- 实测性能与验证：
  - `ra3_sub_zero_hour` 冻结 3D 大局（152 单位 / 210 建筑 / 6 AI 三作混战，1600×900 全画质，隔离私有桌面禁用自动存档与 Auto W）1.0× Release 同窗 2A vs 2B 对照（基线为 `v1.00.45.00` 冻结版 + 同款 `embarked_in` 2 行修复）：均值 **45.08 → 48.44 FPS（+7.5%，单轮最高 49.42 FPS）**，Mean **22.19 → 20.66 ms（-6.9%）**，P50 **17.69 → 16.87 ms（B2 达 16.35 ms，中位数跌破 16.67 ms 60 FPS 线）**，P95 **36.21 → 33.39 ms（-7.8%）**，>33.33 ms 慢帧占比 **9.9% → 5.1%（腰斩 -49%）**，物理步与模拟推进等价（`439.0 vs 439.5` 步 / `58.92s vs 58.95s`）；
  - 生产仓 16 项隔离无头回归全绿（`secondary_domains`、`cnc4_gdi_skirmish_regression`、`tactical_target_regression`、`ra3_targeting`、`ra3_stage_building_turret_regression`、`map_render_split_regression`、`legacy_attack_3d_regression`、`world_health_batch_regression`、`movement_order_regression`、`combat_building_fog_regression` 及 6 项迷雾回归），并对照基线核实零新增回归。未验证范围：RA2 2D 大局长跑与完整实战肉眼观感待实玩确认；`assets/ra3/` 贴图离线 mipmaps 预生成与 `FogOfWar` 字典深比较优化留作下一轮冲刺 1.0× 稳 60 FPS 候选。

## v1.00.50.00 · 2026-12-04

- RA3 三维战场苏军战车工厂（`NAWEAP`）新增造飞机专用双翼外翻装甲顶门与内部机库井：
  - 更新 `ra2pipe/import_tripo_soviet_pair.py`：挖通 `NAWEAP` 屋顶形成带钢肋与地板警戒线的真实暗钢机库井，将屋顶重制为左右双翼铰链外翻式装甲顶门（`roof_door_l` / `roof_door_r`，正反面均带纵横暗钢加强筋与动态阵营色铰链饰条），屋顶龙门天车默认停靠洋葱顶后方避免遮挡飞行器升空；
  - 扩展 `scripts/buildings/ra2_building_3d_stage.gd`：新增 `roof_door_hinge` 动画驱动并接入 `building.gd` 的 `_exit_air` / 队列空军标签判定——造陆军坦克时前部斜门对开 + 顶门紧闭，造基洛夫/武装直升机时前门保持紧闭 + 双翼顶门自动向两侧外翻 `102°` 露出机库升空口。
- 验证：隐藏隔离桌面真实 GPU 验收 `tests/ra2_soviet_pair_tripo_gpu.tscn` 退出码 `0`（`SOVIET_PAIR_CHECK ok=true doors=true (w_gate=15.2 w_crane=44.0 h_door=5.8) build=true sell=true dmg=(true,true)`，零 ERROR），红方开前门与蓝方掀顶门同屏对比目检通过；实战造基洛夫出舱节奏留待实玩体验。

## v1.00.49.01 · 2026-12-04

- 修复 RA3 三维战场 RA2 3D 建筑售出拆解动画（`Ra2Building3DStage.spawn_sell_anim`）残留与中途出售跳变问题：
  - 出售拆解时同步清空并隐藏 `tesla_rig`（`TeslaArcLines` 网格、`TeslaOrbSparks` / `TeslaCoilSparks` 粒子）、隐藏 `decals` 贴纸并停止 `fire_nodes` 火焰粒子发射，避免出售磁暴线圈或带贴纸/着火建筑时特效悬空残留；
  - 建造中途出售（`_buildup_play >= 0` 或 `under_construction`）改为从当前建造进度 `start_bp` 平滑反向扫描缩回，不再跳回满高后再拆解。
- 验证：无头 `tests/map_render_split_regression.tscn` **293/293** 通过（RA2 二维地图零变动）；隐藏隔离桌面真实 GPU 验收 `tests/ra2_tesla_tripo_gpu.tscn`（`TESLA_TRIPO_CHECK ok=true ... sell=true sell_clean=true no2d=true`）与 `tests/ra2_namisl_tripo_gpu.tscn`（`NAMISL_TRIPO_CHECK ok=true ... sold=true no2d=true`）均退出码 `0` 且零 ERROR；建造中途点售的实玩观感留待实战确认。

## v1.00.49.00 · 2026-12-04

- RA3 三维战场苏军核弹发射井（`NAMISL`）升级为单一统一 Tripo 多视图高精 PBR 双态动画模型（融合 `苏联风格大门3d模型.glb` 与 `火箭3d模型.glb`，22,954 面 + 单张 `2048×1024` 拼接贴图组 + 单材质），并打通发射后空井闭门与 3D 建造/售出动画闭环：
  - 新增 `ra2pipe/import_tripo_namisl.py`：将闭合态装甲大门与开启态核弹火箭统一拼接至单套 `2048×1024` `albedo_team.png`/`normal.png`/`orm.png`（左半闭门底座、右半核弹火箭），精确提取红镰刀锤子、门顶红杠与火箭红腰带/弹头为 Alpha `team_mask` 动态阵营色并严格保护黄黑核辐射警告标志零串色；拆分为 4 个实心部件——固定八角发射坪与中央圆形金属发射井口/防爆导流格栅（`body.bin`）、左/右对开重装甲门含厚钢封边与内部红色工字钢发射塔肋梁（`silo_door_l.bin`/`silo_door_r.bin`）、带底部 4 组火箭引擎喷管的独立核弹（`silo_missile.bin`），同步导出焦黑战损版 `namisl_damaged/`；
  - 升级 `shaders/ra2_building_3d.gdshader`（新增可选 `world_clip_min_y` 地底裁切，使升起中的核弹严格在发射井口平面以下裁切绝不穿底）与 `scripts/buildings/ra2_building_3d_stage.gd`：新增 `compute_silo_state`、`silo_door`（沿底座导轨外移并外展 18°，稳踩底座零悬空）与 `silo_missile` 完整四态驱动——蓄能闭合（苏联大门）→ 准备开启（先开门后从井底垂直升弹）→ 就绪待发（大门敞开、核弹高耸）→ **发射后（核弹立即隐藏“少子弹”露出空发射井口，停留展示后双门平滑合拢回闭合态）**；
  - 完善 RA3 三维舞台售出动画闭环：`scripts/buildings/building_sale_fx.gd` 在 RA3 3D 舞台下对已 3D 化 RA2 建筑统一转交 `Ra2Building3DStage.spawn_sell_anim` 并返回 `null`（彻底消除玩家/AI 出售时的 2D 纸片广告牌重影），同时扩展 `spawn_sell_anim` 同步驱动 `extra_mats` 与核弹井售出快速藏弹闭门，配合 0.82s 暖金自顶向下扫描与纵向沉降拆解。
- 验证：无头 `--headless --import --quit` 零报错、`tests/map_render_split_regression.tscn` **293/293** 通过（RA2 二维等距地图零改动）；私有未激活隐藏桌面真实 GPU 验收 `tests/ra2_namisl_tripo_gpu.tscn` 退出码 `0`（`NAMISL_TRIPO_CHECK ok=true build=true closed=true opening=true ready=true fired_empty=true dmg=true sold=true no2d=true`，零 ERROR），5 关键帧合图目检确认建造展开、红蓝动态阵营、双门滑展与内部钢架、核弹井口升起无穿底、发射后空井少弹并闭门、≤50% 战损着火及 3D 售出拆解全部达标；完整长局核弹发射与连续充能手感待实玩确认。

## v1.00.48.00 · 2026-12-04

- RA3 三维战场苏军兵营（`NAHAND`）与苏军战车工厂（`NAWEAP`）升级接入 Tripo 多视图高精 PBR 模型（均含完好/战损两套与 `1024×1024` 贴图组），并同步补齐全 RA2 3D 建筑通用建造升起与售出逆向拆解动画：
  - 新增 `ra2pipe/import_tripo_soviet_pair.py`：
    - `NAHAND`（`苏联士兵雕像3d模型.glb`，18,832 面）：旋转对齐正东南 SE，红漆底座饰带转为动态阵营色同时保留铜金色锤镰徽；拆离对开地堡大门（`door_l`/`door_r`）并内建暗色地堡通道，战损版含焦黑与雕像微倾；
    - `NAWEAP`（`苏联车厂.glb`，20,138 面）：旋转对齐正东南 SE，红漆扶壁与大门饰色转为动态阵营色；针对平顶缺件补建 5 道横梁钢桁架、装甲散热顶盖、双纵向天车轨道与造车联动滑动屋顶龙门天车（`roof_crane`）；拆离斜置锤镰对开装甲大门（`gate_l`/`gate_r`，开门时向内收进侧墙）并内建暗钢车间通道，战损版含焦黑与天车扭斜；
  - 扩展 `scripts/buildings/ra2_building_3d_stage.gd` 与 `shaders/ra2_building_3d.gdshader`：全 RA2 3D 建筑建造期增加机械升起与扫描发光边，出售时由 `BuildingSaleFx.play()` 触发 `spawn_sell_anim`（并补齐 `sync_sale_proxy` 兼容），零 2D 纸片闪回、原地播放 0.82 秒自顶向下暖金扫描拆解缩回动画。
- 验证：无头 `--import --quit` 零报错、`tests/map_render_split_regression.tscn` **293/293** 通过（RA2 二维等距地图零变动）；隐藏隔离桌面真实 GPU 验收 `tests/ra2_soviet_pair_tripo_gpu.tscn` 退出码 `0`（`SOVIET_PAIR_CHECK ok=true doors=true (w_gate=15.2 w_crane=34.0 h_door=5.8) build=true sell=true dmg=(true,true)`，零 ERROR）；完整对局造兵出车体验待实玩确认。

## v1.00.47.00 · 2026-12-04

- RA3 三维战场苏军磁暴线圈（`TESLA`）升级接入 Tripo 多视图高精 PBR 模型（完好与 20° 倾倒焦黑战损两套，19,282 面 + `1024×1024` 贴图组），并重构三环多层级 3D 磁暴特效：
  - 新增 `ra2pipe/import_tripo_tesla.py`：解析 `磁暴线圈.glb`，采用下部装甲翼板 UV 空间门控（`Y < 0.415`）将 4 片红色斜翼精准提取为 Alpha `team_mask`（25.7%）实时动态阵营色，保持铜绕组线圈、三层镀铬感应环、导管与顶部镀铬放电球零串色；在顶颈法兰（`Y = 0.792`）拆离顶部放电球（`orb_sphere.bin`，蓄能变速微旋反光），并导出 20° 倾倒焦黑战损版 `tesla_damaged/` 及精确 `muzzle_local` / `tesla_arc_spec`（三层环心、半径与主轴）；
  - 升级 `scripts/buildings/ra2_building_3d_stage.gd`：新增数据驱动 `tesla_arc_spec` 与 `idle_energy` 支持——通电待机时三层镀铬环与放电球间闪烁细锐高压静电丝，蓄能（`coil_windup`）、磁暴步兵充能（支持多兵递增强度）及开火瞬间爆发三环级联电弧、主高压爬升电弧、带微分支的球体电晕鞭、`TeslaOrbSparks` / `TeslaCoilSparks` 双粒子电火花与双层等离子光晕；断电自动全灭，战损切为 `TESLA_DAMAGED` 时全部 3D 电弧、火花与 `ElectricBolt` 攻击闪电无缝跟随 20° 倾倒塔身与放电球心。
- 验证：无头 `--import --quit` 零报错、`tests/map_render_split_regression.tscn` **293/293** 通过（RA2 二维等距地图零变动）；隐藏隔离桌面真实 GPU 验收 `tests/ra2_tesla_tripo_gpu.tscn`（`TESLA_TRIPO_CHECK ok=true pbr=true anim=true rings=true arcs=true orb_sparks=true coil_sparks=true offline_off=true dmg=true fires=2 dmg_arcs=true`）、`tests/ra2_se_tesla_colors_gpu.tscn`（`SE_TESLA_CHECK ok=true`）与 `tests/ra2_batch2_defenses_live_gpu.tscn`（`BATCH2_LIVE_RESULT true`）全部退出码 `0` 且零 ERROR，4 色阵营装甲、三环电弧、攻击闪电与倾倒战损目检通过；实际长局多兵充能混战手感待实玩确认。

## v1.00.46.00 · 2026-12-04

- RA3 三维战场盟军船坞（`GAYARD`）升级接入 Tripo 多视图高精 PBR 模型（完好与残血战损两套，19,633 面 + `1024×1024` 贴图组），并补齐起重机钢缆与联动升降动画：
  - 新增 `ra2pipe/import_tripo_gayard.py`：解析 `机械起重机3d模型.glb`，将蓝色圆顶环与机房饰条提取为 Alpha `team_mask` 动态阵营色贴图；精确拆分为固定四墩船坞底座（`body`）、旋转吊臂+臂尖滑轮（`crane_boom`，校准朝正东南 SE）、补全的细钢索（`crane_cable`）与三瓣黄色抓斗（`crane_claw`），四墩沉水锚定海面，同步导出吊臂折垂焦黑战损版 `gayard_damaged/`；
  - 扩展 `scripts/buildings/ra2_building_3d_stage.gd`：新增 `crane_cable_stretch`（钢索实时随下放深度弹性伸缩且两端锁死滑轮与抓斗）与 `crane_hoist`（待机微幅起伏轻摆 + 造船时吊臂外摆并下放抓斗至海面作业）动画驱动。
- 验证：无头 `--import --quit` 零报错、`tests/map_render_split_regression.tscn` **293/293** 通过（RA2 二维等距地图零变动）；隐藏隔离桌面 `ra3_infinity_isle` 真实 3D 海面 GPU 验收 `tests/ra2_gayard_tripo_gpu.tscn` 退出码 `0`（`GAYARD_TRIPO_CHECK ok=true nested=true yaw_d=0.80 cable_sy=1.01->1.68 claw_drop=20.14 dmg=true water=true`，零 ERROR）；实际长局造船出船体验待实玩确认。

## v1.00.45.00 · 2026-12-04

- **新增零依赖 C++20 原生 GDExtension 加速内核（`IronTideNative`）**：
  - 新增 `iron_tide/scripts/native/`（`src/irontide_native.cpp`、`include/gdextension_interface.h`、`irontide_native.gdextension`、`build.ps1` 及静态链接 Windows x64 产物 `bin/libirontide_native.windows.x86_64.dll`，0 第三方 DLL 依赖）与自动加载单例 `scripts/autoload/native_runtime.gd`（支持 `IRON_DISABLE_NATIVE_CPP=1` 开关与无 DLL 环境自动回退纯 GDScript）；
  - **C1 战争迷雾与寻路原生化**：将视野圆盘栅格化（`fog_raster_discs`）、64 位字宽位或（`fog_or_mask`）、双精度腾空视野差集（`fog_raster_vacated`）、RGBA 脏同步（`fog_sync_rgba`）及网格射线可通行性（`path_line_walkable_flat`）迁入 C++20；`FogOfWar.rebuild` 单次耗时降 36.0%，`SightBatch.rasterize` / `VacatedScratch.raster_vacated` / `_apply_live_masks` 全部归零；
  - **C2 空间哈希避让与拥堵前探原生化**：新增 128×128 双向链表空间网格（`spatial_sync_units` / O(1) `spatial_update_unit` / `spatial_query_avoidance` / `spatial_query_congestion`）并接入 `battle.gd`、`unit.gd` 与 `local_traffic.gd`；`LocalTraffic.apply` 含子耗时减半（`-50.0%`），`_exact_avoidance_contacts` 归零，`ensure_candidates` / `_rebuild_candidates` 削减 95% 以上；
- **G1 纯 GDScript 与 3D 舞台深度优化**：
  - `legacy_attack_3d.gd`：改用 `child_entered_tree` / `child_exiting_tree` 增量维护活跃特效表，消除每帧遍历 400+ 单位/建筑节点（`_effects` 自耗时 `211.0 → 6.8 ms`，`-96.8%`）；
  - `ra3_world_3d_stage.gd` + `building.gd` + `native_unit_model.gd` + `cnc4_building_model.gd`：设定 3D 舞台 `process_priority = -10`、在 `Building` 上缓存 `_stage_struct_id`（`_native_struct_id_for` 181,899 → 230 次，`-99.7%`）、内联静态建筑可见性掩码查询（`actor_ally_visible` 降 `-80.2%`，`actor_in_view` 降 `-67.5%`）、并在 `_prewarm_map_structures()` 同步预热结构材质贴图；
  - `cnc4_player_powers.gd`：`has_ion_cannon` 改按物理步与建筑数缓存且仅扫 GDI 阵营（`126.4 → 10.5 ms`，`-91.7%`）；
  - `parallel_production.gd` + `building.gd`：缓存 `Parallel.lane(uid)`（`89.5 → 4.2 ms`，`-95.3%`）、优化 `production_work_rate` 同物理步电力/建筑数复用（`209.2 → 100.2 ms`，`-52.1%`）与 O(1) 英雄表查询；
  - `native_fx.gd` (`Cnc4UnitDeathNode`)：死亡动画播完且沉降定格后停止重复全骨骼蒙皮，3D 舞台离屏或迷雾外尸体暂停采样（`sample_cnc4_death` 1,428 → 31 次，`-98.5%`）；
  - `native_assets.gd` + `ra3_world_3d_stage.gd`：新增 `.ctex` 20 字节头部 `0x00800000`（`FORMAT_BIT_HAS_MIPMAPS`）检测 `ctex_has_mipmaps()`，绕过 Godot 4.7 `CompressedTexture2D.has_mipmaps()` 恒返 `false` 的限制，避免已带 mipmap 贴图的重复 GPU 读回与重压；
  - `tools/package_windows.py`：兼容打包 `scripts/native/`（忽略 C++ 源码/构建脚本的 PCK 完整性校验、将 `*.gdextension` 加入导出过滤并保障原生 DLL 随导出包产出）。
- **验证**：
  - 3D 地图 `ra3_sub_zero_hour`（154 单位 / 207 建筑 / 6 AI，全画质 1600×900，1.0×，关闭自动存档与 Auto W）Release 隔离私有桌面同窗 A-B-B-A 4 轮对照：基线 `v1.00.34.00` 均值 **40.73 FPS**（Mean 24.56 / P50 21.06 / P95 38.60 / P99 50.19 / Max 510.02 ms，>33.33 ms 慢帧 15.3%）→ 优化后均值 **46.54 FPS（+14.3%）**（Mean 21.49 / P50 17.98 / P95 33.28 / P99 44.33 / Max 433.12 ms，>33.33 ms 慢帧降至 **5.0%**，物理步 438.0 → 440.0，模拟推进 58.82s → 59.03s）；
  - 原生函数级剖析（11,579 函数）：每帧脚本自耗时 `19.35 → 16.04 ms/f`（`-17.1%`）；
  - 生产仓 16 项隔离无头回归全通过（含 `battle.tscn`、`map_render_split_regression`、`world_health_batch_regression`、6 项迷雾等价回归、`movement_order_regression`、`ra3_protocol_2d_3d_regression`、`cnc4_gdi_skirmish_regression`、`cnc4_engineer_auto_harvest_regression`、`ra3_skirmish_ports`、`legacy_attack_3d_regression`、`gunship_impact_perf_regression`）；待验证：长局多人实机观感、有头打包成品导出实测及 RA3 扩展单位未开 mipmap 贴图的离线重导入。

## v1.00.44.03 · 2026-12-04

- 修复 Tripo PBR 贴图建筑（`has_pbr_maps` 分支）拉丝不锈钢金属高光带与法线贴图手性问题：
  - 修正 `shaders/ra2_building_3d.gdshader` 中屏幕空间 `cotangent_frame` 在 `dFdy` 方向与 UV 翻转下的切线手性反号；
  - 将暗淡立方体环境反射替换为受地图实时 `stage_sun`/`stage_ambient` 驱动的深暗环境球 + 窄双柔光条灯 HDR 金属反射，在炮台钢侧耳、耳轴滚筒与炮管上还原亮银到深枪灰的丝滑金属过渡，同时阵营色装甲改为高饱和缎面烤漆 + 锐利高光带，消除发白发粉。
- 验证：隐藏隔离桌面真实 GPU 验收 `tests/ra2_gtgcan_tripo_gpu.tscn` 退出码 `0`（`GTGCAN_TRIPO_CHECK ok=true`，零 ERROR），原生分辨率实机特写与 2×2 合图目检通过；其余 34 座建筑零改动。

## v1.00.44.02 · 2026-12-04

- 仅递增版本号，游戏逻辑和配置数值不变。

## v1.00.44.01 · 2026-12-04

- 修复 Tripo PBR 贴图建筑（`has_pbr_maps` 分支，法国巨炮 `GTGCAN`）金属质感偏哑的问题：
  - 根因：Tripo 导出的 `metallic.png`（均值 `0.23`）偏保守、`roughness.png`（均值 `0.68`）偏高，叠加原着色器压低镜面和环境反射导致金属缺乏高光对比；
  - 调整 `iron_tide/shaders/ra2_building_3d.gdshader` 中 `has_pbr_maps` 分支：展开金属度/粗糙度曲线（保留混凝土底座哑光，拉出炮塔钢结构与炮管的高对比锻钢金属度，给阵营色烤漆装甲补齐清漆锐利高光与俯视角高对比立方体环境反射条纹），且不泛白发粉、不影响其余 34 座非贴图 PBR 建筑。
- 验证：隐藏隔离桌面真实 GPU 验收 `tests/ra2_gtgcan_tripo_gpu.tscn` 退出码 `0`（`GTGCAN_TRIPO_CHECK ok=true`，零 ERROR），4 色动态阵营装甲与炮管金属高光目检通过；实战长局观感待实玩进一步确认。

## v1.00.44.00 · 2026-12-04

- CNC4 七类跨作输出设 2.75 下限，保留更高值。RA2 打 CNC4 为 0.54，RA3 按类别为 0.31 至 0.68。
- 新旧各 108 组实发命中。CNC4 在 4800 场固定集火模拟中胜 4798 场。狼式击杀时间、猎手预算胜率共 8 项超出原平衡范围。

## v1.00.43.00 · 2026-12-04

- 调整涉及 CNC4 的五类目标共 18 个固定倍率。猎手与铁锤对射加快，沙暴打双刃需要多一轮装填。
- 90 组实发通过，30 组同作和 21 组 RA2、RA3 互打逐帧一致。尚未验证真人对局。

## v1.00.42.00 · 2026-12-04

- RA3 三维战场法国巨炮（`GTGCAN`）升级接入 Tripo 多视图高清 PBR 模型（完好与残血战损两套，总计 20,352 面 + `1024×1024` 贴图组）：
  - 新增 `ra2pipe/import_tripo_gtgcan.py`：精确平面切割拆分为固定十字底座（`body`）、360° 追踪旋转炮塔（`turret_gcannon`）与嵌套式独立后坐炮管（`barrel_gcannon`，内嵌暗钢伸缩炮筒套防穿帮）；提取原蓝漆装甲为 Alpha `team_mask` 与去饱和明度底图（`albedo_team.png` + `normal.png` + `orm.png`），支持实时动态切换全部阵营色；
  - 扩展 `shaders/ra2_building_3d.gdshader`（`has_pbr_maps` 分支与切线空间法线映射，默认关闭不影响其余 34 座既有建筑）与 `scripts/buildings/ra2_building_3d_stage.gd`（支持部件父子嵌套 `parent`、独立 `barrel_recoil` 直线后坐与嵌套部件炮口追踪）。
- 验证：无头 `--import --quit` 零报错、`tests/map_render_split_regression.tscn` **293/293** 通过（RA2 二维等距地图零变动）；隔离隐藏桌面真实 GPU 实机验收 `tests/ra2_gtgcan_tripo_gpu.tscn` 退出码 `0`（`GTGCAN_TRIPO_CHECK ok=true turret=true barrel=true nested=true recoil_dx=12.50 muzzle_shift=1.29 dmg=true`，4 色动态阵营切换、4 朝向旋转、开炮炮管直线后坐与炮口火光、≤50% 残血切换战损均目检通过）；实战长局完整射弹手感待实玩进一步体验。

## v1.00.41.00 · 2026-12-04

- 依据 EA 炮位资料拆分科迪亚克、乳齿象、猛犸、镰刀等的角度与目标，固定发射点随弹体保存。支援爬行者移动时上下炮分别对空、对地，进攻爬行者副炮使用父炮塔坐标。修正正常及受损机枪碉堡和光棱塔的部件绑定。

## v1.00.40.00 · 2026-12-04

- 调整 RA3 与 CNC4 双向步兵和轻车倍率，保留 RA2 各方向原值。新增主战打轻车的 9 组实发，支持指定预算模拟次数和首发样本偏移。
- 同一三炮塔代码下，每档 2000 次模拟，涉及 CNC4 的步兵和轻车达标由 5/12 提升至 6/12。低预算轻车仍偏科。

## v1.00.39.00 · 2026-12-04

- 步兵、轻型载具、主战坦克、重型载具、空军、建筑、海军分别使用固定跨作倍率。取消血量、造价和秒伤自动换算，保留护甲克制，不叠加单独对阵倍率。
- 81 组实发通过，同作 27 组逐帧一致。四轮调整后同预算集火达标从 8/39 提升至 17/39。尚未验证移动混战或 GPU 画面。

## v1.00.38.00 · 2026-12-04

修复雷暴默认和切回地面后仍能对空的问题，远征开放雷暴、圣骑士切换。猛犸、乳齿象、火鹰、锤头鲨、科迪亚克及进攻爬行者按武器分别选择目标和装填。防御爬行者 T3 主炮仍只对地。修复恐怖机器人静滞状态未立即刷新。详见[验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_SECONDARY_DOMAINS.md)。

## v1.00.37.01 · 2026-12-04

- 修复 RA3 三维战场中攻击路线终点（红色菱形）与空中/立体目标严重错位的问题：
  - 根因：`MovementOrderPreview.routes()` 返回的攻击目标点使用二维等距 `target.art_center()`（将空中单位抬升高度按 `1 / Iso.K` 换算为大幅地面偏移），而 `Ra3StageFeedback.draw()` 将该等距偏移点直接当作三维地面坐标调用 `world_2d_to_3d(..., true, 0.12)`，导致攻击奥卡战机等空中单位或高大建筑时红色攻击菱形偏飞到目标上方远处的地面上，旋转镜头时还会横向漂移，并误触发 `NativeUnitModel.sync_pose()` 的 2D 视口重绘。
  - 修复（`scripts/world/movement_order_preview.gd`、`scripts/world/ra3_world_3d_stage.gd`、`scripts/world/ra3_stage_feedback.gd`）：为 `MovementOrderPreview.routes()` 补充平行 `actors` 实体引用与 `use_art_center` 开关（二维等距路径继续保留 `art_center()`，并将 Shift 排队攻击目标统一对齐到视觉中心）；在 `Ra3World3DStage` 新增 `actor_order_point_3d()`（优先取 3D 实体的可见主体网格包围盒几何中心或 RA2 广告牌可见精灵 3D 中心，回退使用真实 `_unit_extra_y()` 飞行高度），`Ra3StageFeedback` 改按实体 3D 挂点投影攻击起终点与空中单位移动起点，并保留强制攻击地面点（`ForceFirePoint`）与地面移动路线的贴地投影。
- **验证范围**：Godot 4.7.2 隔离无头回归 `movement_order_regression` **54/54**（0 错）、`map_render_split_regression` **293/293**（0 错）；`ra3_infinity_isle_regression` 新增 6 项 3D 空中奥卡/实装 3D 网格中心/旋转相机/强攻地面点/空中移动起点断言全部通过（零 stderr；该用例中既有 4 项插值断言为既有问题未触动）。有头 GPU 实机雪地图与旋转镜头观感待试玩复核。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_3D_ATTACK_ROUTE_POINT_FIX.md)

## v1.00.37.00 · 2026-12-04

跨游戏伤害改用定位、造价和实测武器周期统一换算，移除阵营与指定单位对手倍率。9 组同作镜像逐次命中不变，主战坦克双向击杀时间差距不超过 8%。固定集火 8/27 组达到目标，旧经济回归 3 项及对照中已有的 8 项失败仍保留。

## v1.00.36.03 · 2026-12-04

- 修复 RA3 苏军征召兵（`R3S_CONS`）开火位置错位，并完成全阵营开火定位逻辑排查与全链路修复（对照《红色警戒 3：起义时刻》官方 XML 与真实蒙皮骨骼，分别核对 RA2 二维等距与 RA3 三维舞台双路径）：
  - **修复 `DRAWABLE` 枪口焰 3D 锚点、朝向与相机俯仰同步**（`scripts/units/ra3_gunship_impact.gd`、`scripts/units/ra3_tank_fx.gd`、`scripts/world/ra3_stage_ra3_fx.gd`）：为 `NativeImpact` 补齐 `heading`、`OrientToObject` 方向旋转、3D 舞台相机偏航/俯仰同步及 `anchor_actor_id`/`anchor_bone`/`anchor_pending_sync`/`anchor_pos_3d`，解决 `FX_MuzzleSoviet`（征召兵、矿车）、`FX_MuzzleSovietSickle`（镰刀）、`FX_MuzzleSovietAir`（双刃）、`FX_MuzzleSovietSentryGun`（哨戒炮）、`FX_SovietPistolFire`（工程师）、`FX_SovietSniperFire`/`FX_SovietPilotSnipeFire`（娜塔莎）、`FX_SovietMigMissilesFire`（米格）在 3D 地图掉到地面且固定朝 `+X` 的问题。
  - **修复 3D 粒子重力反号与首帧发射位姿同步**（`scripts/world/ra3_stage_ra3_fx.gd`、`scripts/units/ra3_crash_fx.gd`、`scripts/units/ra3_tank_muzzle.gd`、`scripts/units/ra3_tank_fx.gd`）：修正 `_draw_crash_particles` 3D 重力符号（`p.y += 0.5 * grav * t * t`），解决退壳 `BulletShells` 倒飞上天；`_anchor_ra3_map` 与 `Ra3TankMuzzle` 放开空骨骼名默认挂点解析并延迟至首帧 3D 渲染同步后锁定发射点。
  - **统一 RA3 苏联全部单位/防塔挂点真源并补齐首枪姿态与 3D 水平朝向**（`scripts/units/ra3_soviet_weapon_fx.gd`、`scripts/units/ra3_expansion_model.gd`、`scripts/render/native_unit_model.gd`、`scripts/units/ra3_soviet_modes.gd`）：新增无副作用 `Ra3SovietWeaponFx.muzzle_bone_for()` 接入 `Ra3ExpansionModel.muzzle()` 与 `stage_muzzle_bone()`；修正磁暴线圈（`BONE_CONTACT_POINT_04` 顶部放电球）、哨戒炮（`FXMUZZLEFLASH_01`）、防空炮（同步 `_cnc4_model.last_muzzle_bone_name()`）、恐怖机器人（`ARM01`/`ARM03` 含静滞射线）与幻影棱镜默认骨骼名（`FX_WEAPON`）；为 `R3S_*` 补齐 `cnc4_fire_seq` 攻击动画触发（含停步首枪即时采样与 3D 地图水平 `heading` 计算）。
  - **补齐建筑双地图投影分流、驻军/敞篷开火优先级与收割者 3D 发射锚点**（`scripts/buildings/cnc4_building_model.gd`、`scripts/buildings/building.gd`、`scripts/units/unit.gd`、`scripts/units/ra3_tank_beam.gd`、`scripts/units/ra3_reaper_particles.gd`、`scripts/units/ra3_reaper_flight.gd`）：`Cnc4BuildingModel` 拆分 `_local_world_ra3_map` 与 `_local_world_ra2_map`；`Unit._weapon_muzzle()` 与 `Ra3SovietWeaponFx.on_fire()` 优先使用驻军射击孔与敞篷载具射口；`Ra3TankBeam` 建筑分支改读 `bone_world()` 不再逐帧推进炮管游标；收割者发射特效接入 3D 炮口锚点。
- **验证范围**：Godot 4.7.2 无头 `--import` 零报错；隔离无头回归 `ra3_muzzle_position_regression` **180/180**、`map_render_split_regression` **293/293**、`legacy_attack_3d_regression` **269/269**、`ra3_soviet_tech` **970/970** 与 `tank_muzzle_regression` 全通过（0 失败）。有头实机画面观感待试玩复核。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_MUZZLE_POSITIONS_FIX.md)

## v1.00.36.02 · 2026-12-04

猛犸、乳齿象和犀牛阵亡后，二维等距地图和三维地图都保留对应的受损模型与原朝向。接管、摧毁或超时后清除模型，读档时按残骸记录重建。斯巴达独立炮塔规则不变。无头双地图回归 293/293，GDI 全阵容回归 977/977。实际画面待验。

## v1.00.36.00 · 2026-12-04

- 完成 RA3 三维战场中 24 座《红色警戒 2》原版 3D 打印 `.3mf` 高精建筑模型（48 套完好 + 焦黑战损版）的无损减面着色接入，并全面优化金属与镜面球/玻璃反光着色器：
  - **24 座原版 3MF 建筑智能减面与专属 PBR 分色**（`ra2pipe/import_3mf_packs.py`）：从用户提供的红警 2 盟军/苏军 `.3mf` 合集中提取 15 座盟军建筑（`GACNST`、`GAPOWR`、`GAPILE`、`GAREFN`、`GAWEAP`、`GAAIRC`、`GADEPT`、`GATECH`、`GAGAP`、`GASPYSAT`、`GAOREP`、`GACSPH`、`GAWEAT`、`ATESLA`、`GAPILL`）与 9 座苏军建筑（`NACNST`、`NAPOWR`、`NAREFN`、`NARADR`、`NADEPT`、`NATECH`、`NANRCT`、`NAIRON`、`NAPSIS`），通过自适应体素聚类减面将原 10 万–38 万面模型保棱角压至 7.7k–14.4k 面；按建筑专属语义色区填充风化混凝土、冷灰拉丝钢、工业红砖、鎏金洋葱头、荧光绿核芯、镜面电球、反光蓝玻璃与实时 8 色动态阵营色（`flag = 0.33`），同步生成焦黑余烬战损版；其余 11 座继续保留带可动旋转炮塔/3D 磁暴电弧/动员兵雕像/干船坞水池的高精可动版本，全部 35 座统一校准朝东南 SE。
  - **金属与镜面球/玻璃反光着色器重做**（`shaders/ra2_building_3d.gdshader`）：移除过度拉白反照率的 `sqrt(base)` 放大与金属环境光重复叠加；为金属与 `is_lens` 镜面球/玻璃引入真实三段式地平线反射对比（冷蓝天空 / 深暗地平带 / 暖色地面反射）与锐利针点高光，彻底解决天气控制仪大球、磁暴球、光棱塔顶与盟军白钢在强光下发白过曝的问题。
- **验证范围**：48 套 3MF 建筑零报错导入；隔离桌面真实 GPU 实机验收 `ra2_se_tesla_colors_gpu`（`SE_TESLA_CHECK ok=true`）与 `ra2_all35_live_gpu`（`ALL35_RESULT true`）双场景零报错全绿，4 张全景实机图逐座目检确认 `GACNST`/`GAWEAT` 归位、东南朝向、6 色阵营色、反光层次与 3D 磁暴电弧/光棱激光命中精准；无头分流回归 `map_render_split_regression` 退出码 `0`（RA2 二维等距地图零变动）。待续作范围：用户下载包中另含 4 座尤里建筑 `.3mf`，可按同一管线随时接入。[移植与验收记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA2_BUILDINGS_3D_PORT.md)

## v1.00.36.01 · 2026-12-04

修复真空内爆弹在落点上方缺少弹体、尾焰和烟迹的问题。保留发射井动画、3 秒预警和吸附伤害时点。RA2 等距和 RA3 三维地图分别投影。无头回归通过，实际画面待验。

## v1.00.35.00 · 2026-12-04

CNC4 跨作平衡调整，补齐铁锤等 4 项甲型映射，按目标定位调整 9 个单位。猎手正面击毁铁锤从 36.1 秒缩短到 18.1 秒，5000 预算纯猎手仍处劣势。同作基础伤害不变。7 个场景通过，全名册保留 7 项既有支援失败。

## v1.00.34.01 · 2026-12-04

恢复铁锤吸取、化学部队喷射、粉碎者碾压和恐怖机器人寄生拆解的原版声音，修正牛蛙晋升及读档后的对空音效。从《起义时刻》1.1 导入 24 段样本，区分顺序循环、随机循环、淡出与延迟拆解。

## v1.00.34.00 · 2026-12-04

- 完成 RA3 三维战场（`ra3_sub_zero_hour`，6 家冷酷 AI：2×C&C4 GDI + 2×RA3 苏联 + RA2 美国 + RA2 苏俄，199 单位 / 254 建筑，全画质 1600×900，1.0× 尤复速度 4）新一轮 5 批独立热点优化（16 个脚本，严格保留画质、15 Hz 物理步、单位规模与 AI 强度）：
  - **3D 建区投影缓存与地形高度查询减量**（`scripts/world/build_range_preview.gd`、`scripts/world/ra3_world_3d_stage.gd`、`scripts/world/ra3_build_preview.gd`）：为 `BuildRangePreview` 新增 `edges_rev`/`expansion_edges_rev` 与物理步去重，在 `Ra3World3DStage._refresh_view_rect` 维护 `_cam_view_rev`，`Ra3BuildPreview` 按镜头与建区版本号缓存投影折线（`_surf` 调用 **279,048 → 616 次，-99.8%**，`draw_ground_overlay` **1.47 → 0.10 ms/f，-93.2%**，`get_height_at` **439,822 → 121,170 次，-72.4%**）。
  - **修复 3D 冷酷 AI 建筑静态迷雾缓存失效与 HUD/特效合流**（`scripts/world/ra3_world_3d_stage.gd`、`scripts/buildings/cnc4_building_model.gd`、`scripts/world/ra3_stage_feedback.gd`、`scripts/world/legacy_attack_3d.gd`）：排查发现冷酷 AI 建筑因 `special` 含 `"brutal_shield"` 导致 `actor_ally_visible` 中 `b.special.is_empty()` 恒假而 0% 命中 `_static_bld_vis` 缓存，改为位掩码 `(b_sf & Building._BSF_FOG_VIS) == 0` 判定，单位层对已隐藏敌方单位 O(1) 早退（`Battle.actor_visible_to_slot` **186,586 → 116,142 次，-37.8%**）；`Ra3StageFeedback.draw_fx` 将 `Cnc4FlipSprite` 4 次重复 3D 高度/投影合并为 1 次（**1.80 → 1.06 ms/f，-41.1%**）；`LegacyAttack3D._effects` 跳过 `Cnc4FxLayer` 递归并首行跳过 `Unit`/`Building` 反射（**0.46 → 0.33 ms/f**）；`_building_hud_anchor` 按 `_cam_view_rev` 与建筑帧号缓存顶部投影锚点（**136.3 → 30.3 ms，-77.8%**，`world_3d_to_screen` **389,774 → 62,919 次，-83.9%**，`_draw_screen_overlay` **4.48 → 2.35 ms/f，-47.5%**）。
  - **C&C4 治疗光束/阵营查询按阵营裁剪与 3D 护盾零分配**（`scripts/units/cnc4_gdi_abilities.gd`、`scripts/rules/cnc4_player_powers.gd`、`scripts/rules/cnc4_command_points.gd`、`scripts/rules/cnc4_supplies.gd`、`scripts/world/ra3_world_3d_stage.gd`）：`_tick_healer_beams` 仅扫友方阵营并前置满血与距离平方筛选（`can_repair` **191,137 → 3,138 次，-98.4%**，`_tick_healer_beams` **1.03 → 0.18 ms/f**）；`has_support_crawler`（**120.1 → 21.8 ms**）、`Cnc4CommandPoints.usage`（**130.8 → 23.6 ms**）与 `cnc4_supplies.tick`（**135.1 → 38.5 ms**）仅遍历关联阵营；`_sync_building_shield` 直读 `brutal_shield` 避免逐帧字典分配并静态护盾壳早退（**0.47 → 0.11 ms/f，-76.6%**）。
  - **3D 骨骼模型静止单帧快路、技能 FX 早退与 RA3/C&C4 建筑快路**（`scripts/render/native_unit_model.gd`、`scripts/units/cnc4_unit_model.gd`、`scripts/buildings/building.gd`）：`NativeUnitModel` 预存 `_rest_quats`（含懒同步守卫）、去重 `house_color`/履带/损伤材质提交、单帧/整数帧跳过 `slerp`，对纯 C&C4 静止未变姿态走等价跳过快路（经验证剔除曾引发中局 P99 尖峰的 `_bake_channels` 预烘焙）；`Cnc4UnitModel` 缓存单位分类标记并在 `_update_cnc4_ability_3d_fx` 零技能时直接早退；`Building` 为 C&C4 弹匣/护盾/采矿站/水晶盾加精确门控并放开已建成普通 RA3 苏军建筑快路（`Cnc4GdiAbilities.tick_clip` **43,086 → 15,969 次，-62.9%**）；同步修复 `ra3_running_gear.gd` 空 `_battle_world()` 与 `skirmish_operations.gd` 对 `ra3_skirmish_ai.gd` 访问 `Campaign` 导致的 2 处既有脚本报错，30s 剖析实现全零报错。
  - **进局预热消除 C&C4 FX 中局同步加载尖峰**（`scripts/render/native_fx.gd`、`scripts/world/ra3_world_3d_stage.gd`）：在 3D 战场进局加载期一次性预热 `assets/cnc4/gdi/fx/` 共享特效纹理与本图已有 3D 结构包，中局 `NativeFx._tex` 同步磁盘耗时由 **265.9 → 2.0 ms（-99.2%）**。
- **1.0× Release 同窗 A-B-B-A 正式对照（30s，隔离私有桌面，禁自动存档与 Auto W）**：隔离 Debug 原生剖析总 `gameplay_self` 由 **40.22 → 35.18 ms/f（-5.04 ms/f）**；1.0× Release 镜像四轮对照由 **26.50 FPS（A1 26.87 / A2 26.12）提升至 30.48 FPS（B1 30.34 / B2 30.62，+15.0%）**，平均帧耗时 **37.75 → 32.81 ms（-4.94 ms）**，P50 **36.64 → 31.23 ms（-5.41 ms）**，P95 **57.84 → 52.06 ms（-5.78 ms）**，P99 **90.94 → 68.20 ms（-22.75 ms，-25.0%）**，>33.33 ms 卡顿帧占比 **57.1% → 44.6%（-12.5 pp）**，真实物理步与模拟推进保持满速反超（438.0 步 / 58.75s → 439.5 步 / 58.93s）。14 项隔离无头回归全绿（`battle_boot`、`map_render_split` 229/229、`world_health_batch` 14,561/14,561、`ra3_protocol_2d_3d` 133/133、`cnc4_gdi_skirmish` 0 错、`cnc4_engineer_auto_harvest` 45/45、`ra3_skirmish_ports` 15,544/15,544、`legacy_attack_3d` 269/269、`fog_rules`/`fog_building_memory`/`combat_building_fog`/`fog_expiry`/`fog_hold`、`gunship_impact_perf` 均 0 错）；有头主桌面实机画面观感与后续 1.0× 冲刺 60 FPS 仍待试玩与下轮续作。[3D 第二轮优化实测与归因记录](../iron_tide/docs/memory/SESSION_2026-12-04_3D_MAP_PERF_PASS2.md)

## v1.00.33.01 · 2026-12-04

按《起义时刻》1.1 事件拆分镰刀机甲两层开火声和动员兵延迟层（300–350 毫秒）。哨戒炮五段顺序循环，停火或换弹时从两段尾音中选一段。战斗退出时取消待播声音。无头专项通过，实机听感待验。

## v1.00.33.00 · 2026-12-04

- 在 RA3 三维战场（`Ra3World3DStage`）中完成《红色警戒 2》**盟军与苏军全部 35 座核心可建造建筑（70 套完好态 + 真实几何残血战损态）**的全实时 3D PBR 化移植，严格保持双地图渲染分流（RA2 二维等距地图完全保留原版像素 SHP，零变动）：
  - **全量覆盖 35 座盟苏核心建筑并二次精雕后两批 23 座**（`ra2pipe/ra2_buildings_pbr.mjs`、`ra2_defenses_pbr.mjs`、`ra2_economy_pbr.mjs`、`ra2_tech_super_pbr.mjs`、`ra2_buildings_hd_kit.mjs`、`export_ra2_buildings_3d.mjs`）：
    - **开局基建 6 座**：盟/苏建造厂（`GACNST`/`NACNST`）、盟军发电厂（`GAPOWR`）、苏军磁暴反应炉（`NAPOWR`）、盟/苏兵营（`GAPILE`/`NAHAND`）；
    - **核心防御 6 座**：光棱塔（`ATESLA`）、磁暴线圈（`TESLA`，战损 24° 倾斜）、机枪碉堡（`GAPILL`）、爱国者导弹（`NASAM`）、哨戒炮（`NALASR`）、防空炮（`NAFLAK`）；
    - **经济、军工与海军 8 座**：盟/苏矿石精炼厂（`GAREFN`/`NAREFN`，含中空烟囱、环形走道、法兰阀门总管与凹槽卸矿格栅）、盟/苏战车工厂（`GAWEAP` 真实凹槽旋转风扇 / `NAWEAP` 锯齿采光天窗+克里姆林钟楼）、空军指挥部（`GAAIRC` 四联停机坪标线与塔台走道）、苏军雷达（`NARADR` 真实凹面抛物线大锅+放射背肋）、盟/苏干船坞（`GAYARD`/`NAYARD` 下凹港池+钢桁架龙门吊+浮箱护栏）；
    - **高科、维修、巨炮与超武 15 座**：盟/苏维修厂（`GADEPT`/`NADEPT` 下凹维修地坑格栅+桁架焊臂）、盟/苏作战实验室（`GATECH` 玻璃幕墙骨架+屋顶小雷达 / `NATECH` 克里姆林列柱窗廊+金肋洋葱头）、裂缝产生器（`GAGAP`）、间谍卫星（`GASPYSAT` 巨型凹面星链锅）、复制中心（`NACLON` 六肋铁笼生物培养罐）、心灵探测器（`NAPSIS`）、苏军核子反应炉（`NANRCT` 3 座真正中空双曲线冷却塔+放射绿核芯）、矿石精炼器（`GAOREP`）、法国巨炮（`GTGCAN`）、超时空传送仪（`GACSPH` 经纬钢肋穹顶+双蓄能线圈塔）、天气控制仪（`GAWEAT` 五层绝缘碟+防雷笼大球）、铁幕装置（`NAIRON` 三根钢桁架巨臂+红缝黑球）、核弹发射井（`NAMISL` 半开式双开防爆井盖+4 液压顶缸+两级核弹）。
  - **统一东南 SE 朝向与 3×2 占地联动**（`scripts/buildings/building.gd`、`scripts/buildings/production_exit.gd`）：全部 35 座 RA2 3D 建筑默认朝向对齐原生 RA3 东南 SE；仅在 `ra3_*` 地图对 `GAPILE`/`NAPOWR` 同步旋转 3×2 逻辑多边形并校准出兵口，做到选框、碰撞、出兵口与 3D 底盘四位一体。
  - **通透明暗着色、动态阵营色、军事贴纸与实时 3D 战斗/战损特效**（`shaders/ra2_building_3d.gdshader`、`scripts/buildings/ra2_building_3d_stage.gd`、`scripts/world/ra3_world_3d_stage.gd`、`scripts/world/ra3_stage_feedback.gd`、`scripts/world/ra3_stage_2d_fx.gd`）：对齐原生 RA3 建筑背光天光补光并收敛高反差贴图消除发黑与花斑；支持 8 色/自定义实时阵营色与 6 张高清军事贴纸（鹰徽、苏军红星、高压警示、黄黑警戒条、盟/苏编号铭牌，全 35 座已补齐）；接入 10 类实时部件动画、炮塔 360° 追踪后坐与开火火光、光棱/防御 3D 炮口锚点、**磁暴线圈 3D 高频锯齿蓄力/攻击电弧 + 电火花粒子 + 3D 放电球攻击闪电锚点**，以及血量 ≤ 50% 自动切换真实几何战损模型与 3D 着火黑烟粒子。
  - **外部纯 RA2 模型免改代码接管管线**（`assets/ra3/ra2_buildings_glb/registry.json`、`ra2pipe/import_stl_to_ra2_building.mjs`）：支持运行时自动优先接管免费 CC-BY `.glb` 模型，并新增支持 3D 打印 `.stl`/`.3mf`（如 MakerWorld/Thingiverse 模型）自动归一化、按高度/法线/3MF分组智能填色（含动态阵营色）并保留贴纸与特效的一键导入脚本。
- **验证范围**：70/70 套模型零报错导出；Godot 无头 `--import` 零报错；无头双路径分流回归 `map_render_split_regression` 全通过；私有隔离桌面真实 GPU 实机验收全绿（`ra2_se_tesla_colors_gpu`、`ra2_batch2_defenses_live_gpu`、`ra2_all35_live_gpu` 全 35 座及二次精雕重制版目检通过）。待续作范围：尤里阵营建筑（`YA*`）暂保持 2D 广告牌；`NAYARD` 修正水池遮挡后的实机画面与完整长局混战观感待试玩进一步确认。[移植与验收记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA2_BUILDINGS_3D_PORT.md)

## v1.00.32.00 · 2026-12-04

- 完成大规模 2D 等距地图（`yr_isleland` 6 家冷酷 AI / 317 单位 / 331 建筑，全画质 1600×900，1.0× 尤复速度 4）热点剖析与 7 项独立性能优化（12 个脚本，2D 与 3D 通用热路径同步受益，严格保留画质、15 Hz 物理步、单位规模与 AI 强度）：
  - **2D 离屏单位重绘精准裁剪与转向列表收口**（`scripts/world/battle.gd`、`scripts/units/unit.gd`、`scripts/units/harvester_intake_fx.gd`、`scripts/units/progression_expansion.gd`、`scripts/world/battle_frame_pacing.gd`、`scripts/world/fog_of_war.gd`）：缓存按相机版本号刷新的世界视口保守框，将 `Unit._request_pose_redraw()`、11 处高频直调 `queue_redraw()`、`HarvesterIntakeFx` 与 `progression_expansion` 低血重绘统一收口并剔除离屏/迷雾不可见单位重绘，迷雾由暗转明时补触发单次重绘（`Unit._draw` 调用 **64,186 → 32,000 次，-50.1%**，self **78.7 → 42.2 ms**）；`Unit._draw_pose` 跳过空护盾/非采矿吸口/空状态绘制；`BattleFramePacing._process` 改用当物理步真实转向的 `_turning_units` 列表并在 3D 地图直接跳过 2D 转向重绘循环（self **168.1 → 62.0 ms，-63.1%**）。
  - **解放冷酷 AI 建筑快路与生产/超武/矿厂减负**（`scripts/buildings/building.gd`、`scripts/buildings/support_systems.gd`）：排查发现此前冷酷 AI 建筑因 `special` 含 `"brutal_shield"` / `&"ai_access_blocked_since"` 导致 `special.is_empty()` 恒假而全部落出快路，新增 `_BSF_PROC_ANY` 特殊键位掩码、双键缓存（`_b_sk0/_b_sk1`）、预计算 `_is_simple_passive_type`/`_is_simple_turret_type`、`_hp_settled` 受损稳定标记与 `Battle._power_low_mask` 全局低电位掩码；内联 `Building.is_operational()`（`_actor_power_low` **92,493 → 7,819 次，-91.5%**）；缓存超武类型与共享组（`_superweapon_powered` **29,061 → 12,855 次，-55.8%**，`_tick_superweapon` **0.40 → 0.20 ms/f**）；离屏矿厂跳过卸矿动画扫描（`unloading_miner` **14,343 → 9,321 次**）；生产队列出口拥堵按物理帧缓存并避免离屏工厂无谓 `queue_redraw()`。
  - **2D 血条层视口建筑缓存、深度排序物理步守卫与主循环杂项治理**（`scripts/world/battle.gd`、`scripts/ui/minimap.gd`、`scripts/units/expansion_cards.gd`、`scripts/ui/attack_target_outlines.gd`、`scripts/units/tank_hero.gd`）：`Battle._draw_hp_overlay` 缓存当前视口建筑列表（331 栋缩至视口内子集）、前置屏幕粗裁剪并复用 2D 迷雾显隐结果（self **821.1 → 682.7 ms**，inc **2.14 → 1.77 ms/f**）；`Battle._update_depth_order` 加物理步/视角/桥段变化守卫并放开高架桥下静止单位 `_depth_epoch` 快路（**0.63 → 0.37 ms/f**）；`Battle._update_power` 改为物理步/脏标刷新（**683 → 449 次**）；`MiniMap._refresh_ore_marks` 按 `fog.rebuild_count` 早退；`expansion_cards.world_tick` 补 `allied_state` 守卫与活跃防御塔索引（**132.1 → 2.3 ms，-98.3%**）；`attack_target_outlines` 改用墙钟 `control_delta` 恢复 10 Hz 刷新（**426 → 250 次**）；修复 `tank_hero.gd` 英雄生成返回 `null` 时反复触发空指针报错并全图扫描的缺陷（`scout` **200 → 1 次**，脚本报错归零）。
- **1.0× Release 实测与回归验证（禁自动存档与 Auto W）**：隔离 Debug 原生剖析总 `gameplay_self` 由 **27.47 → 23.75 ms/f（-3.72 ms/f）**；1.0× Release 同窗 A-B-B-A 正式对照中，同负载对组 B2 vs A2（otherCPU 30.1% vs 29.7%）由 **39.81 → 41.37 FPS**（`slow30` **34.6% → 30.5%**），四轮全均值在 B 组后台负载更高（31.5% vs 26.4%）下仍由 **41.09 → 41.86 FPS**，低噪声实测达 **45.46 FPS（mean 22.00 ms，P50 16.29 ms 突破 60 FPS 中位线，P95 43.87 ms，slow30 24.6%）**；物理步与模拟推进保持满速（449–451 步 / 60.2–60.4 s）。生产仓 11 项隔离无头回归全绿（`battle_boot`、`map_render_split` 229/229、`world_health_batch` 14,561/14,561、`fog_rules`/`fog_expiry`/`fog_hold`、`ra3_protocol_2d_3d` 133/133、`cnc4_gdi_skirmish`、`cnc4_engineer_harvest` 45/45、`ra3_skirmish_ports` 15,544/15,544、`gunship_impact_perf` 均 0 错）；有头主桌面实机 2D 观感与 3D 存档新版本实测待试玩确认。[2D 热点优化实测与后续冲 60 FPS 路线](../iron_tide/docs/memory/SESSION_2026-12-04_2D_MAP_PERF.md)

## v1.00.31.03 · 2026-12-04

- 修复三维地图上云雀轰炸等技能把整片作用范围画成巨大爆闪的问题。四架飞机分别在对应航线上显示爆点，伤害与视野仍按原圆心结算。
- 三维命中爆闪最大半径为 70，保留小爆闪、其他类型闪光和二维地图原有尺寸。三套无头测试合计通过 1,654 项，未做 GPU 目检。

## v1.00.31.02 · 2026-12-04

雷鸣潜艇待机时显示下潜，开火或受伤时从水下逐渐上浮，脱战后重新下潜。修正艇身偏移、水下着色与透明度，三维艇身共用同一深度计算。交战、侦测和存档规则不变。

无窗口回归通过反潜 124/124、海军 112/112、三维攻击 257/257。未做 GPU 目检。

游戏版本以 `iron_tide/project.godot` 的 `application/config/version` 为准，自 `1.00.00.00` 起采用四段式两位小版本号 `1.A.B.C`（`A`=新功能、`B`=功能补充、`C`=修 bug，均固定两位零填充；每次修复或版本更新自动递增对应位）。更新日志与 README 同步当前版本。此版本与存档格式版本、Godot 引擎版本分别管理。

## v1.00.31.00 · 2026-12-04

- 修复并大幅优化 `Ctrl+右键` 攻击移动（及大编队移动/接敌拥堵）严重卡顿问题：
  - **玩家编队接入原生 C++ `AStarGrid2D` 寻路与整图临时阻挡支持**（`scripts/world/battle.gd`、`scripts/world/path_service.gd`）：解除此前仅 AI 且单位数 ≥ 96 才启用原生 `AStarGrid2D` 的限制，补齐 `_native_maps_epoch` 实时失效守卫与 `_join_route` 坡面峭壁缝校验；整图 `_native_maps` 支持临时阻挡置阻与即时还原，消除拥堵绕行退回纯 GDScript `_bounded_grid_path` 的卡顿。
  - **编队同批同域共享走廊复用**（`scripts/world/path_service.gd`、`scripts/world/battle.gd`）：新增 `PathService.join_formation_corridor()`，在 `_issue_move_slots` 同次命令内按运动域复用已验证的平滑走廊，改动首尾两段逐段通过实时斜坡 `line_walkable` 校验，消除 60 单位因编队槽位分散导致缓存失手并重复跑 56~58 次全图寻路的冻结。
  - **高架桥下界剪枝与攻击移动拥堵重算防雪崩**（`scripts/world/hollywood_overpass.gd`、`scripts/world/battle_frame_pacing.gd`、`scripts/units/unit.gd`）：高架桥 `layered_route` 启用原生寻路并按精确欧氏下界剪枝（最短路径数学等价）；为玩家新增独立逐帧地形刷新配额（`take_ally_route_refresh`）与拥堵重寻路限流（`allow_ally_stuck_retry`），并在当前同版本有效路径未偏离时跳过冗余静态 `_repath_now()`。
- **隔离无头实测（禁用自动存档与 Auto W）**：60 单位跨图单次 `Ctrl+右键` 在 `yr_bayopigs`（256×256）由 **988.62 ms → 48.21 ms（20.5×）**、`yr_hills` 由 **224.21 ms → 52.69 ms（4.3×）**、`ra3_infinity_isle` 由 **522.35 ms → 14.45 ms（36.1×）**；50 坦克高架桥接敌拥堵场景下令 **424.61 ms → 52.71 ms（8.1×）**，物理步 P95 **472.74 ms → 101.32 ms（4.7×）**，`unit._tick_path_stuck` 累计耗时 **6,311.52 ms → 383.88 ms（16.4×）**。隔离无头回归全通过：`attack_move_path_perf_regression` **15/15**、`high_bridge_overpass_regression` **93/93**、`navigation_building_regression` **42/42**、`movement_order_regression` **54/54**、`force_fire_ground_bridge_regression` **55/55**、`move_slots_regression` 0 错、`yr_route_presentation_regression` 0 错、`map_render_split_regression` **229/229**、`--import` 零报错；有头实机多倍速帧率体感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_CTRL_RMB_ATTACK_MOVE_PERF.md)

## v1.00.30.00 · 2026-12-04

- 继续围绕存档 1（`ra3_sub_zero_hour`，156 单位 / 157 建筑 / 5 AI，RA3 三维舞台，全画质 1600×900，1.0× 尤复速度 4）推进第二阶段 6 组热点优化（18 个脚本，严格保留画质、15 Hz 物理步、单位规模与 AI 强度）：
  - **2D 小地图合批与覆盖层精简**（`scripts/ui/minimap.gd`、`scripts/world/ra3_stage_2d_fx.gd`）：小地图矿点与全部单位圆点改用共享 16×16 抗锯齿圆点纹理 `draw_texture_rect` 统一合批，静止相机跳过 `_camera_layer` 每帧重绘，`MiniMap._draw` self 耗时降低 55.6%（179.9 → 79.8 ms）；2D 覆盖层组查询补 `has_group` 门控。
  - **战争迷雾重建与建筑记忆提速**（`scripts/world/fog_of_war.gd`、`scripts/world/fog_building_memory.gd`、`scripts/buildings/building.gd`）：`VacatedScratch.raster_vacated` 增加旧圆被新圆全包早退与增量循环；`_expire_held_sight` 补 O(1) 首键采样快速否决；`_sync_mask_span`/`_advance_visual` 改用持久化 RGBA 字节缓冲整帧 `set_data` 消除逐像素 `set_pixel`/`get_pixel` 并在 3D 地图跳过 2D `queue_redraw()`；实机周期 `rebuild()` 自动错开刚执行过物理步的同帧以避开尖峰叠加；`Building.fog_pose`/`fog_model_3d` 缓存引用减少千次分配（已实测并撤回导致多线程锁竞争的 `VacatedScratch` 工作线程化方案）。
  - **三维舞台可见性/静态缓存与建筑轮询瘦身**（`scripts/world/ra3_world_3d_stage.gd`、`scripts/world/ra3_legacy_fleet.gd`、`scripts/buildings/building.gd`、`scripts/rules/cnc4_command_points.gd`、`scripts/rules/cnc4_player_powers.gd`、`scripts/rules/cnc4_supplies.gd`）：相机未变时跨帧复用视锥与静态建筑可见性，内联 2D AABB 粗筛使 `actor_in_view` 调用减半（295k → 147k）；按 `fog.rebuild_count` 缓存静态建筑可见性；全帧共享插值分数与静止早退；动画层与炮塔广告牌按状态脏检跳过无变化 Shader 参数提交；普通静态陆空载具跳过重复 `_place_world_model`；空闲满血静态建筑与空驻军民房走快路（`CivilianOrders.tick_building` 29,140 → 1,350 次）；指挥点与爬行者缓存脱离每渲染帧失效改为按物理步与实体变动失效。
  - **苏军协议活跃索引与单位物理步主循环剪枝**（`scripts/rules/ra3_soviet_protocols.gd`、`scripts/units/ra3_soviet_tech.gd`、`scripts/world/ra3_stage_ra3_fx.gd`、`scripts/units/ra3_protocol_native_fx.gd`、`scripts/units/unit.gd`、`scripts/units/ra3_soviet_audio.gd`、`scripts/units/cnc4_gdi_abilities.gd`、`scripts/world/path_service.gd`）：建立协议状态活跃索引替代三处每帧全图 313 对象遍历；`Unit._physics_process` 新增 `_SF_T1_CNC4_EARLY`/`_SF_PROTOCOL_FX` 位掩码与阵营分类布尔缓存，门控 `T1.tick`、`Cnc4GdiAbilities.tick`、`ProgressionExpansion.tick` 与无技能/无 Buff 单位 `_tick_skills`，无桥地图跳过 `bridge_direction`（30,534 → 0 次）；`PathService.line_walkable` 拆分无斜坡快速 DDA 循环。
- **1.0× Release 同窗 A-B-B-A 正式对照（30s，禁自动存档与 Auto W）**：相对 `v1.00.25.00`（35.81 FPS / P50 24.54 ms / P95 43.41 ms / >16.67ms 慢帧 86.2% / 1517 DC）进一步提升至 **39.16 FPS（+9.4%，相对最初原版 15.11 FPS 达 2.59×）**、P50 **21.29 ms（-13.2%）**、P95 **42.04 ms**、>16.67ms 慢帧 **69.4%（-16.8 pp）**、Draw Calls **1230（-18.9%）**，低背景负载单测达 **42.13 FPS / P50 19.20 ms**；因纯 GDScript 单线程下每 4 帧 1 次的 15 Hz 物理步帧仍耗 ~30+ ms，当前尚未达到 1.0× 持续 60 FPS（P95 ≤ 16.67 ms）。隔离无头回归 9 项全绿（`map_render_split` 229/229、`fog_rules`/`fog_expiry`/`fog_hold` 0 错、`ra3_protocol_2d_3d` 133/133、`cnc4_gdi_skirmish` 0 错、`cnc4_engineer_auto_harvest` 45/45、`ra3_skirmish_ports` 15544/15544）；有头主桌面实机小地图与动画层观感待试玩复核。[第二阶段实测与边界记录](../iron_tide/docs/memory/SESSION_2026-12-04_SLOT1_60FPS_SPRINT.md)

## v1.00.29.00 · 2026-12-04

- 补齐并修复《命令与征服 4：泰伯利亚黄昏》（C&C4）全部 13 座 GDI 建筑的连续战损渐变、多点受损烟火与双地图 3D 倒塌动画：
  - **连续战损退化（`DAMAGED` / `REALLYDAMAGED`）**：在 `shaders/cnc4_object_gdi.gdshader` 与 `scripts/buildings/cnc4_building_model.gd` 为全部 C&C4 建筑实时传入损血比例 `damage_amount`；8 座带 `*_DMG.png` 的防御塔在 `92% → 48% HP` 平滑过渡到原版破损贴图（告别 50% 硬切），带 `GUObject_Holes.png` 的 4 座建筑继续随损血显现 UV2 弹孔，既无整图又无弹孔的泰伯利亚采矿站叠加焦痕灼伤与高光哑光化；同时在 `scripts/buildings/cnc4_building_renderer.gd` 与 `scripts/render/native_fx.gd` 对照 EA XML 接入 `FXDamage01/02`、`GSJ_Disc01/03`、`Pitch`/炮塔多挂点受损烟火（`≤60%` 轻烟、`≤50%` 多点浓烟+电花+受损点光、`≤28%` 全点烈焰+黑烟），并在 RA3 三维地图下直接按建筑真实朝向与高度换算挂点坐标消除镜头旋转偏位。
  - **双地图真 3D 摧毁倒塌与残骸燃烧拖尾**：`Cnc4BuildingModel.prepare_collapse()` / `sample_collapse()` 启用 `ground_clip_y = -0.5` 整齐裁地、隐藏残留护盾罩与所有动态光源并随坍塌逐步焦黑暗化与熄灭发光带；`Cnc4BuildingDeathNode` 对标 EA XML 提前在倒塌初期抛射 3D 物理残骸（防御/进攻爬行者按原版双组抛射 `crawler_b_col` + `debris_large_col`，大型防御建筑补双组残骸），`NativeDebris` 补齐滞空碎块燃烧烟火拖尾与视角同步；`Ra3World3DStage._sync_death_proxies()` 正式接管 `Cnc4BuildingDeathNode` 进主场景 3D 舞台代理（同步动态裁地高度、战争迷雾显隐与禁用离屏 `SubViewport`），消除此前 3D 地图建筑被毁瞬间跳变为 2D 错位贴片的问题。
- 隔离无头回归全通过：`cnc4_building_damage_collapse_regression` **384/384**、`map_render_split_regression` **229/229**、`cnc4_gdi_material_regression` **50/50（0 错）**、`cnc4_sale_regression` **420/420**、`cnc4_gdi_skirmish_regression` **0 错**；有头 GPU 实机画面观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_CNC4_BUILDING_DAMAGE_COLLAPSE.md)

## v1.00.28.02 · 2026-12-04

- 修复远征全息敌援预览只显示名字和数量的问题。保留经典单位的精灵动画与精英标记，GDI 单位复用实时展示控件，缺少模型时依次尝试头像和图标。无头检查命中 58 种敌援，其中 21 种 GDI。未验收 GPU 取景及旋转观感。

## v1.00.28.01 · 2026-12-04

修正 C&C4 指挥官卡片与授权总览的排序回调，保留原有排序规则。发行版无头回归通过 35/35，GDI 遭遇战零错误。原启动报错在修复前的隔离环境中未复现，常规启动仍待实机确认。

## v1.00.28.00 · 2026-12-04

- 修复 RA3 恐怖机器人游泳异常，并对照《红色警戒 3：起义时刻》官方 XML 与零售骨骼全量审计、修复所有两栖单位陆地↔海军 state：
  - **恐怖机器人（`R3S_DRONE`）**：将水中移动从误绑的跳水入水过渡 `SWMA` 修正为原版游泳循环 `SWMB`，补入 `SHORE_CLIPS` 上下岸跳跃过渡（下水正播、上岸反播），补齐水中沉底死亡 `WDTA`，静滞射线模式开火不再误闪 `WATKA`。
  - **勘探车（`R3S_SPUT`）**：从起义时刻零售资产合并补齐原版两栖浮筒模型与动画（`SUSURVEYOR_PONTOONS` / `PONTOON_TRANS` / `PONTOON_IDLA`），接入下水展开、水上静止定格、水上航行、上岸收回全态。
  - **黄貂鱼（`R3S_RAY`）、工程师（`R3S_ENG`）、娜塔莎（`R3S_NAT`）、战熊（`R3S_BEAR`）、粉碎者（`R3S_GRIND`）与百合子（`YURIKO`）**：修复黄貂鱼水上开火弹出陆地腿（保持 `WIDLA`）及两栖舰艇上陆斜坡不贴地；补齐工程师水中死亡 `BOAT_DIEA`（含 RA2/RA3 双路径小艇部件显隐同步）、水中晕眩 `BOAT_CWRA`、水中浮空 `BOAT_WFLYA` 与水中选中过渡；补齐娜塔莎水中空袭点标 `WPNTA` / 晕眩 `WCWRA` / 下水溅水音，战熊水陆晕眩 `WCWRA`/`CWRA`，粉碎者水中减速 `[90, 75]` 与过岸音效，以及百合子水上死亡状态。
  - **通用骨骼状态机修复**：修复 `native_unit_model.gd` 中开火/选中过渡被别名重映射为水上动作（如 `ATKA`→`WATKA`/`BOAT_ATKB`）后无法判定完成、导致站立水上开火无限复读的缺陷，并补全水上攻击/过渡的 ONCE 钳位与混合时长。
- 隔离无头验证通过：零报错完成 `--import`；`ra3_t1_shore` **141/141**（覆盖全部 10 个 RA3 两栖单位过岸/返岸、速度、3D 状态机、死亡及百合子水上死亡）、`ra3_infantry_death_regression` **0 错**、`ra3_t1_audio` **224/224**、`map_render_split_regression` **223/223**、`ra3_soviet_tech` **965/965**；有头 GPU 实机画面待试玩确认。[审计与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_AMPHIBIOUS_STATES_AUDIT.md)

## v1.00.27.00 · 2026-12-04

- 优化《命令与征服 4：泰伯利亚黄昏》（C&C4）GDI 全链路排序，消除此前未登记排序表退化为英文 ID 字母序与字典乱序的问题：
  - **战场建造栏与全阵营目录**（`scripts/autoload/game_data.gd` 的 `CATALOG_ORDER`）：对照 EA《泰伯利亚黄昏》官方 XML（`BuildAllGDIStructures.xml`、`BuildAllGDIUnitsUniversal.xml`、`BuildAllGDIUnits.xml`），补齐 GDI 全部 1 建筑（`C4GDI_MINING_STATION`）、9 座防御建筑（T1 碉堡→守护者→导弹塔 / T2 地下通道→猎鹰→聚焦光束 / T3 天击→水晶护盾→离子炮）与 35 个作战单位（通用工程师 + 进攻/防御/支援三系 T1→T2→T3 槽位与解锁等级升序），同步生效于侧边栏建造页签、远征目录、开局指令与 GM 名册。
  - **局内「单位研发」下拉菜单与指挥官养成界面**（`scripts/rules/cnc4_commander_catalog.gd`、`scripts/ui/cnc4_commander_menu.gd`、`scripts/screens/cnc4_commander_screen.gd`）：新增统一 `upgrade_tier`、`slot_rank` 与 `compare_entitlements` 排序规则（对齐 EA `BuildAllGDIUpgrades.xml` 与 `Cnc4PlayerPowers.POWERS`）；局内研发菜单按「T1 基础研发 / T2 科技研发 / T3 终极研发」分组并在同层内按解锁等级与槽位升序排列；指挥官养成界面同级卡片与总览菜单共享官方槽位顺序，并顺手修复筛选重建时 `queue_free()` 残留同名卡片节点问题。
- 隔离无头回归全通过：`production_catalog_regression` **1331/1331**（覆盖 RA2/扩展双模式及 C&C4 三系全页签实机卡片顺序与反序输入稳定性）、`cnc4_commander_screen_regression` **34/34**、`cnc4_gdi_skirmish_regression` 0 错；有头实机侧边栏与研发菜单观感待试玩确认。[核对与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_CNC4_SORTING.md)

## v1.00.26.01 · 2026-12-04

普通对局结算面板按实际尺寸居中。奖励过长时只滚动明细，底部四个按钮保持可见。 未改动结算奖励和存档。隔离无头回归 179 项通过，未做窗口目测。

## v1.00.26.00 · 2026-12-04

GDI 火鹰普通投弹时，机腹出现短促暖色闪光，航弹沿下落路径留下短灰烟，方便在雪地辨认出手时机。伤害、射速、弹药和支援空袭保持原样。[攻击表现回归](../iron_tide/docs/memory/SESSION_2026-12-04_FIREHAWK_RELEASE.md)

## v1.00.25.03 · 2026-12-04

RA2 基洛夫在 RA3 三维地图投弹时，战争迷雾按固定落点判断可见性，避免空中高度偏移导致炸弹消失或在视野外显示。增大三维弹体并加上识别色环，伤害和投弹节奏保持不变。无头检查覆盖 73 条弹体配置、12 个 RA3 苏军模型及 15 类 CNC4 弹体，实机画面待验。

## v1.00.25.02 · 2026-12-04

修复三维地图上武装直升机部署、收起及武装采矿车卸矿时模型异常放大、朝向错误的问题。 100 个单位的模型变换回归、地图分流 223 项和成组部署 68 项无头检查通过。未做 GPU 画面验收。

## v1.00.25.01 · 2026-12-04

修复阿库拉潜艇普通和精英鱼雷可攻击岸上目标、爆炸波及空军的问题，恢复对已探测潜艇的攻击。两栖单位上岸后不再被鱼雷伤害。隔离无头攻击命令 231 项、苏军科技 965 项通过，未做有头试玩。

## v1.00.25.00 · 2026-12-04

- RA3 三维战场与大规模混战（存档 1 `ra3_sub_zero_hour`，156 单位 / 157 建筑 / 5 AI）热点性能优化，零降画质、零降模拟频率：
  - **三维舞台视锥缓存与单遍复用**：`Ra3World3DStage` 增加保守 2D 视锥 AABB 快拒、`actor_in_view`/`actor_ally_visible` 单帧缓存、单遍产出可见实体表供 HUD/2D/RA3 覆盖特效复用；离屏 3D 代理懒创建并保留迷雾记忆；模型姿态与 RA2 建筑/单位广告牌（含炮塔）按脏更新消除静止实体每帧重复写 Shader uniform；空闲轮廓遮罩 3D `SubViewport` 自动暂停；离屏粒子/爆炸/闪光（`ra3_tank_fx`、`ra3_reaper_particles`、`ra3_gunship_impact`、`ra3_crash_fx`、`legacy_attack_3d`）补齐 3D 视锥剔除。
  - **消除 3D 地图冗余 2D 视口与灯光回调**：`Ra3GroundShadow` 在 3D 地图自动停用 `_process`/阴影光源/捕获视口（消除 6.4 万次/30s 回调）；`Iso.MIRROR`/`USE_YAW` 改为事件驱动同步并移除 `ra3_lighting._process`（消除 10.8 万次/30s 回调与 479 盏灯光每帧脏变换）；`NativeUnitModel` 切入 3D 轻量快路；3D 地图跳过 `Battle._update_depth_order`。
  - **逻辑、寻路与 C&C4/RA3 规则热路径瘦身**：`NativeMaps` 预判 `has_slope_edges` 并在 `PathService` 内联平地快判断（`_slope_step_allowed` -96.1%、`slope_edge_passable` -82.8%）；`Cnc4PlayerPowers.has_ion_cannon`/`has_support_crawler` 与 `Cnc4CommandPoints.usage` 改为单帧一次遍历全阵营缓存（`AlliedAbilities.alive` -72.1%）；`Unit._physics_process` 入口空字典短路并内联 `_sync_special_flags`（-96.0%）；`Cnc4GdiAbilities.tick` 非 GDI 单位快路；`Cnc4Supplies` 追踪携带者并增加掉落 AABB 快拒；`Building._tick_unit_queue` 去重 `production_work_rate`、中立民房跳过 `restore_ra3_units`；`draw_protocols` 与 `Ra3ProtocolNativeFx.sync_stage_3d` 消除 19 万次冗余可见性查询。
  - **基准测试隔离完善**：`battle_autosave.gd` 与 `expedition/runtime.gd` 接入隔离基准测试禁自动存档开关（不影响正常玩家存档），`tools/performance_soak` 改用 `BattleClock.set_speed` 并校验自动存档与 Auto W 关闭状态。
- **1.0× 同窗背靠背 A-B-B-A 实测（Release 1600×900 全画质，均值 `otherCPU` 34.3% vs 34.0%）**：帧率 **15.11 → 35.50 FPS（2.35×，+135.0%）**，mean **66.21 → 28.18 ms（-57.4%）**，P50 **61.86 → 25.05 ms（-59.5%）**，P95 **85.23 → 44.13 ms（-48.2%）**，>33.33 ms 卡顿帧 **99.3% → 24.4%**，物理步 **414.5 → 431 步**；无头编译 0 错，`map_render_split_regression` 223/223、`cnc4_engineer_auto_harvest_regression` 45/45、`ra3_protocol_2d_3d_regression` 133/133 及 `fog_rules`/`ra3_skirmish_ports`/`world_health_batch`/`cnc4_gdi_skirmish`/`gunship_impact_perf`/`ra3_track_perf` 全通过（0 新增回归）。距 1.0× 60 FPS 仍余 `Unit._physics_process`、`FogOfWar.rebuild` 与 Draw Calls 热点待下轮续作，有头实机观感待试玩确认。[详细剖析与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_SLOT1_3D_PERF.md)

## v1.00.24.05 · 2026-12-04

- RA3 三维地图的坦克开火闪光按最终屏幕顶点校验并直接绘制两个三角形，保留贴图、颜色和动画参数。

## v1.00.24.04 · 2026-12-04

- 补齐三维战场的建筑数值护盾和单位临时护盾显示，等距地图使用已有护盾图集。专属护盾显示时隐藏通用罩，不改变伤害和存档。
- 私有桌面 GPU 分流测试 231 项通过，覆盖球罩获得、受击后保留、破盾和重新获得。完整战局的遮挡与比例待试玩。

## v1.00.24.03 · 2026-12-04

- 修复 RA3 苏军围墙同向排列。玩家与 AI 共用邻格朝向和转角墙柱，拆除后更新连接。最高难度开局遇阻可收紧围墙，并保留兵营、战车工厂与矿场出口。
- 无头围墙回归 75/75，地图渲染分流 221/221。实机接缝、坡地和车辆通行待验。

## v1.00.24.02 · 2026-12-04

灰熊、犀牛、多功能步兵车、武装采矿车、坦克杀手、磁暴坦克和鹞式战机改用原版 VXL 与 HVA 烘焙模型。步兵车根据乘员切换四套炮塔。英雄外观与 RA2 地图保持原有路径。同步校准原版模型挂点和电弧首帧。[验证范围](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_ORIGINAL_SEVEN.md)

## v1.00.24.01 · 2026-12-04

转向首发改用当帧可见部件的位置。修正尤里奴隶矿场、维修车的光束起点和 V3、无畏舰、驱逐舰分离时的位置跳动。RA2 地图沿用等距绘制。八方向实战、实时不限帧与 30 帧复测通过，地图分流 206 项通过。[验证范围](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_TURN_FX.md)

## v1.00.24.00 · 2026-12-04

- 驻防基地科技树新增永久科技「GDI 工程师自动采泰矿」（`gdi_engineer_auto_tiberium`，40 战略核心，仅扩展模式新对局生效，支持免费开关）：
  - **基地内空闲工程师自动采晶闭环**：新增 [cnc4_engineer_harvest.gd](../iron_tide/scripts/rules/cnc4_engineer_harvest.gd) 并接入 [cnc4_supplies.gd](../iron_tide/scripts/rules/cnc4_supplies.gd)，己方基地建造范围（己方爬行者/移动基地及己方提供范围建筑，不含盟友）内的空闲 GDI 工程师每隔 `1.0s` 检查空余，自动寻路拾取基地内已探索的绿/蓝泰伯利亚水晶，拾取后立即返航运回己方出生返还区交付升级点；不干扰基地外前线工程师、正在维修友军/建筑的工程师、坚守姿态及玩家手动指令（手动下令立即解除自动采晶）。
  - **周期与寻路优化**：在 [battle.gd](../iron_tide/scripts/world/battle.gd) 预建 `_gdi_engineer_members` 索引避免遍历全军；未满 1 秒、零工程师、零水晶或无基地内空余目标时全部 O(1)/纯数学短路不触发寻路；对选定目标仅调用一次 `path_for_unit` 校验可达后直传路径给 `order_move` 消除二次 A*，并加入防重复认领、目标被抢自动止步、不可达水晶按地形 `epoch` + 5 秒退避缓存及单次轮询 4 次寻路派发上限。
- 隔离无头回归全通过：新增 `cnc4_engineer_auto_harvest_regression` **45/45**、`technology_groups_regression` **69/69**、`cnc4_mining_regression` 0 错、`cnc4_gdi_skirmish_regression` 0 错；有头 GPU 实机科技树卡片视觉排版与长局体感待试玩确认。[实现与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_GDI_ENGINEER_AUTO_TIBERIUM.md)

## v1.00.23.01 · 2026-12-04

- 战役地图兼容压缩高度图。模型和阴影相机从创建时共享独立三维世界，避免切换世界时报错。
- 指令按钮和姿态按钮恢复至少 48 像素宽，普通指令改成五列，展开的技能栏保留在右侧。
- 校正历史粒子参考、时钟与朝向插值、载具状态、压力测试造兵、建筑展开及步兵压制的回归条件。[逐项记录](../iron_tide/docs/memory/SESSION_2026-12-04_ATTACK_REGRESSION.md)

## v1.00.23.00 · 2026-12-04

RA3 舞台接入盟军、苏联、尤里的舰船和可用体素引用，空降运输机、伞面与七组建筑炮塔采用三维表现。二维帧图单位保留原外观，RA2 地图继续使用原绘制路径。 [验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_NAVAL_REFERENCES.md)

## v1.00.22.01 · 2026-12-04

- 修复 C&C4 轨道离子炮 3D 特效黑边、星芒截断与视口裁切，并同步排查修复全工程同类离屏加色与序列帧缺陷：
  - **轨道离子炮（`IonCannonStrike3DNode`，RA2 2D 与 RA3 3D 双路径）**：此前 `IonCannonStrike3DNode` 的 17 个纯加色子网格渲染至 `SubViewport(transparent_bg=true, MSAA_4X)` 后，在 2D `_draw()` 与 [ra3_stage_feedback.gd](../iron_tide/scripts/world/ra3_stage_feedback.gd) 均以默认 `BLEND_MODE_MIX` 叠加且 `_get_glow_shader()` 对 `ALBEDO` 乘以 `mask` 同时写入高 `ALPHA`，导致光柱与星芒在雪地等亮地表四周出现明显黑边；同时 `beam_mats` 误把 8 个静止星芒网格（`FXIONBEAM_SECONDARYGLOW*`，EA `TexCoordMapper_0=0`）也做 V 向 UV 滚动造成星芒拦腰截断，且原 `440×660` 视口与 `-0.82` 锚点相对 `0.890` 地面投影下偏并平切底边星芒。现新增 `Cnc4PowerFx3D.viewport_add_material()`（纯 `blend_add` 视口合成，支持 `fade_alpha()`）统一接入 RA2/RA3 双路径，纯加色视口关闭 `MSAA`、仅对 9 个光柱网格滚动 UV，并将视口扩大至 `560×760`（随半径缩放）按精确正交地面锚点 `GROUND_ANCHOR_Y` 对齐消除四边裁切。
  - **RA3 苏联机密协议 2D 离屏纯加色特效**：在 [ra3_protocol_fx.gd](../iron_tide/scripts/units/ra3_protocol_fx.gd) 中将 6 个纯加色 3D 协议模型（毒素腐蚀光柱、磁力卫星环/光标/扭曲、磁力奇点核心、现金悬赏标志）从默认混合切至独立加色合成层 `_vp_add_item` 并关闭 `MSAA`，同步将 [ra3_protocol_native_fx.gd](../iron_tide/scripts/units/ra3_protocol_native_fx.gd) 的 `_get_glow_shader` / `_get_core_shader` / `_get_distort_shader` 改为线性辐射能量归一化。
  - **混合视口发光子网格与空降舱尾焰防黑边**：将 [cnc4_mesh_fx.gdshader](../iron_tide/shaders/cnc4_mesh_fx.gdshader)（科迪亚克/火鹰/大天使等 8 种含 `Texture_0` 发光网格单位）与 [cnc4_droppod_3d.gd](../iron_tide/scripts/units/cnc4_droppod_3d.gd) / [cnc4_power_fx_3d.gd](../iron_tide/scripts/units/cnc4_power_fx_3d.gd) 的空降舱喷焰着色器改为线性辐射能量归一化（`ALBEDO = energy / max(alpha, 0.0001)`），消除亮地表透明视口边缘暗环；纯发光共享道具（`levelup_rays` / `healing_sphere`）关闭 `MSAA`。
  - **C&C4 多格序列帧/变体图集网格纠偏**：核对全部 `assets/cnc4/gdi/fx/*.png` 后，在 [native_fx.gd](../iron_tide/scripts/render/native_fx.gd) 的 `Cnc4FxLayer.spawn_sprite()` 与 `Cnc4FlipSprite` 新增权威图集规格表 `ATLAS_SPECS`，修正 `FXSmokeBallA`（6×6 误传 1×1）、`FXBullethitAlien`（4×4 误传 1×1）、`FXSmoke4x`（4×4 按行播放误传 2×2）、`FXEmbersLight` / `FXEmbersLight_Blue`（8×8 按行播放误传 1×1）及 `FXRocks`（2×2 单格随机误传 1×1）、`FX_Debris01`（4×4 单格随机误传 1×1），避免整张网格图集直接贴屏。
- 隔离无头验证通过：新增 `fx_additive_atlas_regression` **39/39**、`cnc4_gdi_skirmish_regression` 0 错、`cnc4_gdi_material_regression` **50 对象 FAIL=0**、`ra3_protocol_2d_3d_regression` **133/133**、`map_render_split_regression` **206/206** 全零报错通过；有头 GPU 实机雪地画面观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_ION_CANNON_AND_FX_AUDIT.md)

## v1.00.22.00 · 2026-12-04

- 三维地图接管传统导弹、炮弹、投弹、鱼雷、尾迹、部分光束和闪光。大型弹优先使用原生模型，二维模式保持原绘制入口。
- [三维攻击专项](../iron_tide/docs/memory/SESSION_2026-12-04_LEGACY_ATTACK_3D.md) 无头 94 项、GPU 96 项通过。关联回归共 83 套，70 套通过，13 套未通过。未进行全单位主观视觉验收。

## v1.00.21.01 · 2026-12-04

- 修复 C&C4 GDI 离子炮控制中心无限制直造、充能过短及 GDI 指挥官支援技能缺少派系限制与点数过快的问题（对照 EA《泰伯利亚黄昏》官方 XML）：
  - **补齐 GDI 防御建筑与离子炮建造门禁及数量上限**：在 [battle.gd](../iron_tide/scripts/world/battle.gd)（`cnc4_structure_block_reason()`、`request_structure()`、`structure_production_block_reason()`、`limit_reason()`）与 [hud.gd](../iron_tide/scripts/ui/hud.gd)（`_compute_build_state()`）补齐 GDI 建筑的 `tech_level` 科技等级与指挥官等级授权校验；[cnc4_gdi.json](../iron_tide/data/cnc4_gdi.json) 为离子炮控制中心（`C4GDI_ION_CANNON`）补 `"buildlimit": 1`（T3、指挥官 Lv.20、每方限 1 座），并将地下通道网络（`C4GDI_TUNNEL`）对齐 EA `GDIStructureE.xml` 为 T2 且限造 2 座。
  - **修正离子炮充能与被毁重置**：[cnc4_player_powers.gd](../iron_tide/scripts/rules/cnc4_player_powers.gd) 将离子炮充能对齐 EA `GDIStructureJ.xml`（`100 × 2.0s = 200 秒`），取消初建半价 45 秒；[building.gd](../iron_tide/scripts/buildings/building.gd) 在最后一座离子炮控制中心被毁时重置充能并取消瞄准。
  - **收敛 15 项 GDI 支援技能至支援系专属并对齐 EA 点数时间**：仅支援爬行者存活时可见、可施放与积攒支援点数，进攻/防御系隐藏 15 项支援按钮且不涨点（保留人口条与防御系离子炮入口）；点数上限改为 `50`（5 档 × 10 点）、开局 `0` 点、基础 **60 秒/档**（升级「充能电容器」缩至 **30 秒/档**）、爬行者阵亡或切离支援系清零点数；15 项技能按 EA `SpecialPowerTemplates_PlayerPowers.xml` 对齐 Rank 1~3（T1，10/20/30 点）与 Rank 4~5（T2，40/50 点）及 2 秒公共冷却，并将远征 NPC 助战小队（[gdi_squad.gd](../iron_tide/scripts/expedition/gdi_squad.gd)）与遭遇战常数解耦。
- 隔离无头回归全通过：`cnc4_gdi_full_roster_regression` **976/976**、`support_target_ui_regression` **163/163**、`cnc4_research_regression` **80/80**、`cnc4_growth_regression` **84/84**、`expedition_gdi_squad_regression` **39/39**、`repair_feedback_regression` **13/13**、`cnc4_gdi_skirmish_regression` 0 错全通过；有头实机三系切换 UI 排版与长局节奏体感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_CNC4_ION_CANNON_AND_SUPPORT_POWERS_FIX.md)

## v1.00.21.00 · 2026-12-04

RA3 三维舞台复用 7 套现有模型，另接入 33 套 VXL/HVA 烘焙资源。遭遇战实际生成 37 种，另 3 种只验证网格读取。RA2 地图保持原绘制，未改单位属性、经济与存档。 [验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_LEGACY_FLEET.md)

## v1.00.20.05 · 2026-12-04

- 修复三维支援范围圈和两类地面贴花的三角剖分报错。保留原有采样高度、轮廓、纹理与发光图层。无头专项通过，实际对局的 GPU 画面待确认。

## v1.00.20.04 · 2026-12-04

- 修复 RA3 三维战场中攻击范围圈与 2D 建筑/2D 表现对不上的问题：
  - **修复 3D 地图下 2D 建筑 `art_center()` 退回建筑底角的问题**：此前 [ra3_world_3d_stage.gd](../iron_tide/scripts/world/ra3_world_3d_stage.gd) 隐藏 2D `battle` 节点后，`Building._draw()` 从不执行，导致 [building.gd](../iron_tide/scripts/buildings/building.gd) 的 `_art_source` 为空、`_art_frame == -1`，`art_center()` 在 3D 地图上回退为 `global_position`（对 `GAAIRC` 等 RA2 2D 建筑即停机坪最南角，比 2D 视觉中心偏南约 `128 px`），使红色攻击虚线与目标菱形远超青色射程环落到建筑底端。现补齐未绘制时的成品/建造/围墙图集与 `depth_anchor()` 回退计算，与 2D 视觉中心保持一致。
  - **将 3D 舞台中 2D RA2 建筑广告牌锚定到逻辑占地形心 `depth_anchor()`**：此前 RA2 2D 建筑（如 `GAAIRC` 逻辑占地北界 `-133.8 px`、南界 `+18.2 px`、形心 `-57.8 px`）在 3D 舞台中锚定在南角 `global_position`，在 3D 俯视角（`52.5°–72°`）下导致逻辑占地北半部悬空伸入建筑北侧草地，单位从北侧极限射程开火时青色射程环无法接触建筑贴图底盘。现于 [ra3_world_3d_stage.gd](../iron_tide/scripts/world/ra3_world_3d_stage.gd) 将 2D 非围墙建筑根锚定到 `b.depth_anchor()` 并按 `Building.art_to_ground` 精确逆变换减去 `art_shift`，同步在 [ra3_stage_2d_fx.gd](../iron_tide/scripts/world/ra3_stage_2d_fx.gd) 修正受损火焰与维修图标对齐，并在 [ra3_build_preview.gd](../iron_tide/scripts/world/ra3_build_preview.gd) 同步对齐 2D 建筑放置虚影。
  - **对齐 3D 攻击范围环的移动插值与虚线样式**：[attack_range_preview.gd](../iron_tide/scripts/world/attack_range_preview.gd) 输出 `actor` 引用，[ra3_stage_2d_fx.gd](../iron_tide/scripts/world/ra3_stage_2d_fx.gd) 优先使用 `stage.actor_visual_position(actor)` 使移动单位射程环与 3D 车身/指令线同步无滞后；[ra3_stage_feedback.gd](../iron_tide/scripts/world/ra3_stage_feedback.gd) 新增 `draw_dashed_ring()`，使 3D 地图的部署预览与最小射程盲区环改为虚线并遵循非激活态灰显，与 2D `AttackRangePreview` 保持一致。
- 隔离无头验证通过：`ra3_stage_building_turret_regression` **103/103**（含新增 6 项 `GAAIRC` 隐藏 `art_center()`、占地形心锚定与 3D 范围环插值/虚线断言）、`map_render_split_regression` **206/206**、`dock_depth_regression` **15/15**、`ra3_stage_2d_fx_regression` **11/11** 全通过（`ra3_infinity_isle_regression` 98/99，保持既有 `ORCA` 深海高度基线，零新增回归）；有头 GPU 实机 3D 战场观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_3D_ATTACK_RANGE_2D_ALIGN.md)

## v1.00.20.03 · 2026-12-04

- 三维战场靠边时按实际地形高度拉近，角落自动增加俯角，展开 GDI 支援面板时增加向左移动余量。离开边缘恢复原视角。[后台验证与限制](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_EDGE_CAMERA.md)

## v1.00.20.02 · 2026-12-04

- 修复 RA3 与 C&C4 鼠标左右键同按阵型移动无响应及反馈不足的问题：
  - **接通 RA3 3D 舞台双键阵型手势与真实 3D 全息预览**：此前 [battle.gd](../iron_tide/scripts/world/battle.gd) 在三维舞台就绪时直接跳过 `formation_gesture.handle()`，而 [ra3_world_3d_stage.gd](../iron_tide/scripts/world/ra3_world_3d_stage.gd) 未接入双键手势与预览渲染，导致玩家在全部 50+ 张 RA3 3D 地图中使用 RA3 或 C&C4 阵营并按左右键完全无反应。本次在 [formation_gesture.gd](../iron_tide/scripts/world/formation_gesture.gd) 新增 `handle_3d()` 与 `ra3_world_3d_stage.gd` 对接（左先右后、右先左后均支持，右键拖屏增加 6px 起始死区防微抖，拖拽期间锁定滚屏），并新增 [ra3_formation_preview.gd](../iron_tide/scripts/world/ra3_formation_preview.gd) 在三维场景中直接渲染贴地/贴坡的 RA3/C&C4/英雄 3D 绿色全息模型与 RA2 精灵全息虚影，同时在地形投影绘制槽位绿圈、引导虚线、前方朝向箭头与「阵型 · N列」浮标。
  - **修复 2D 地图 C&C4/RA3 阵型模型缩放与触达手感**：在 [formation_mesh_view.gd](../iron_tide/scripts/world/formation_mesh_view.gd) 复制 `model.hull.scale`（修复全部带 `cnc4_scale` 的 C&C4 GDI 与部分 RA3 单位 2D 绿影放大失真/裁切问题）与正交相机 `near`/`far`，炮塔归中同步覆盖 `model.turret_bones`；[formation_gesture.gd](../iron_tide/scripts/world/formation_gesture.gd) 补齐 `cnc4_pending_power` 瞄准拦截与空投单位过滤、将双键切入自然微移容错放宽至 `14px`、支持拖拽旋转滑过侧边栏松手正常提交，并在 2D `move_order_overlay` 补绘地面槽位圈与朝向箭头。
  - **三代战场光标联动**：在 [battle_cursor.gd](../iron_tide/scripts/ui/battle_cursor.gd) 接入双键阵型态光标（RA2 `move` / RA3 `MoveTo` / C&C4 `MoveTo`）并隐藏悬停名牌，同时支持 3D 舞台右键拖屏切换原版 8 方向滚动光标。
- 隔离无头验证通过：新增 `formation_3d_cnc4_regression` **46/46**、`map_render_split_regression` **206/206**、`cnc4_cursor_regression` **1,232/1,232**、`cursor_regression` **122/122** 全零报错通过（`formation_gesture_regression` 保持既有无头基线 64/66，零新增回归）；有头 GPU 实机 3D 全息阵型观感与手感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_CNC4_FORMATION_CHORD.md)

## v1.00.20.01 · 2026-12-04

- 修复 RA3 苏联指挥官机密协议点击确认解锁/升级缺少语音，以及协议经验积累过快的问题（对照《红色警戒 3：起义时刻》1.1 零售版 `GlobalStream.big`、`StaticStream.big`、`EnglishAudio.big` 与 SDK `PlayerSpellBook.xml` / `Eva.xml` / `UI/Mouse/Settings.xml`）：
  - **补齐全部 15 项协议解锁/升级语音与获点提示音**：
    - 从正版《起义时刻》1.1 提取并校验 3 条被动升级原版 EVA 语音（`Seva_GrinderTreadsUpgradeAuth.wav` 碾压强化、`Seva_TerrorDroneSurpUpgAuth.wav` 恐怖机器人奇袭、`Seva_MassProdUpgradeAuth.wav` 大规模生产，放于 `assets/ra3/ui/protocol/`）与 3 组界面配套音效（获点提示音 `U_PowerPointReceived` / `SPAvailableB`、碾压升级 `SOV_GrinderTreads` 5 条、量产升级 `SOV_Mass_Production`，合入 [ra3_t1_protocol_ui_audio.json](../iron_tide/data/ra3_t1_protocol_ui_audio.json)）。
    - 在 [ra3_soviet_protocols.gd](../iron_tide/scripts/rules/ra3_soviet_protocols.gd) 与 [ra3_protocol_bar.gd](../iron_tide/scripts/ui/ra3_protocol_bar.gd) 接入 `unlock_batch()` / `_announce_unlocked()`：点击确认解锁被动协议立播对应授权 EVA 与配套 UI 音效；解锁或升级主动协议且建造厂可用、冷却为 0 时（含暂停期间点确认）立播对应等级就绪 EVA；单次批量确认同线多阶协议时按原版 `<OtherEvaEventToBlock>` 仅播最高阶就绪语音；低阶冷却中升阶继承冷却时不提前误报；经验满获得新协议点时播 `r3sfx_protocol_point_awarded`；敌方 AI 升阶/解锁不触发我方播报。
  - **修复协议经验涨得太快并对齐起义时刻 1.1 威胁阈值**：
    - 移除 [ra3_soviet_protocols.gd](../iron_tide/scripts/rules/ra3_soviet_protocols.gd) `on_actor_died()` 中早先遗留的工程换算击杀直加经验（原 `max(25, 造价) × 12% × 威胁倍率`，击杀两三台坦克即满 360 经验跳级）；恢复 RA3 原版机制：协议经验（每级 `360`、24 格每格 `15`）仅按 `TechRankPointsPerSecond = 1.0/s × 警戒区倍率` 推进（黄区 `1.0×` = 15s/格、6 分钟/点；橙区 `1.5×` = 10s/格、4 分钟/点；红区 `2.0×` = 7.5s/格、3 分钟/点），击杀敌军（`+0.75× 造价`）与己方战损（`+3.0× 造价`）仅推进威胁条。
    - [ra3_soviet_protocols.json](../iron_tide/data/ra3_soviet_protocols.json) 威胁区间与衰减对齐起义时刻 1.1 零售版 `RedAlertTemplate:BaseRedAlert`（橙区阈值 `20000`、红区阈值 `49000`、上限 `50000`、衰减 `50 / 150 / 50 /s`，与仓内 [red_alert.gd](../iron_tide/scripts/expedition/red_alert.gd) 一致）。
- 隔离无头验证通过：Godot 4.7.2 `--headless --import` 完成全部 10 条新增 WAV 导入，扩展 [ra3_soviet_protocols.gd](../iron_tide/tests/ra3_soviet_protocols.gd) 后定帧 `--fixed-fps 60` 与变帧均 **178/178** 通过，`ra3_protocol_2d_3d_regression` **133/133**、`support_target_ui_regression` **162/162** 全通过（注：工作区并发修改中的 `ra3_formation_preview.gd:325` 存在与本任务无关的临时编译报错，未予改动）；有头实机听感与长局协议节奏体感待试玩确认。[逆向核对与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_PROTOCOL_VOICE_AND_XP.md)

## v1.00.20.00 · 2026-12-04

- 优化 RA3 建造栏全页签卡片排序：此前 [game_data.gd](../iron_tide/scripts/autoload/game_data.gd) 的 `catalog_sorted()` 仅登记了 RA2/YR 阵营顺序，导致所有 RA3 建筑、防御与单位回退为英文 ID 字母排序（如建筑页机场排首、反应堆与矿厂垫底，载具页天启/收割者排首、采矿车滞后，空军页基洛夫排首，海军页阿库拉/无畏舰排在黄貂鱼前面）。本次对照正版《红色警戒 3：起义时刻》（RA3 Uprising 1.1）`StaticStream.big` 中 `LogicCommandSet` 二进制槽位顺序，将 `CATALOG_ORDER` 提升为模块常量并补齐全部 RA3 苏联与 RA3 盟军扩展顺序：
  - **建筑页（9 项，`SovietConstructionYardCommandSet` `MAIN_STRUCTURE`）**：`反应堆 → 兵营 → 矿石精炼厂 → 战车工厂 → 造船厂 → 机场 → 超级反应堆 → 作战实验室 → 粉碎起重机`。
  - **防御页（6 项，`SovietConstructionYardCommandSet` `OTHER_STRUCTURE`）**：`围墙 → 哨戒炮 → 防空炮 → 磁暴线圈 → 铁幕装置 → 真空内爆弹`。
  - **步兵页（8 项，`SovietBarracksCommandSet`）**：`战熊 → 动员兵 → 防空步兵 → 工程师 → 迫击炮摩托 → 磁暴步兵 → 化学部队 → 娜塔莎`。
  - **载具页（12 项，`SovietWarFactoryCommandSet`）**：`采矿车 → 勘探车 → 恐怖机器人 → 镰刀机甲 → 牛蛙 → 收割者 → 铁锤坦克 → 粉碎者 → 磁暴坦克 → V4发射车 → 天启坦克 → 基地车`（其中战役复用单位磁暴坦克置于 T2 梯队末、V4 之前，与原版 `S08_SovietWarFactoryCommandSet` 位置一致）。
  - **空军页（3 项，`SovietAirfieldCommandSet`）**：`双刃直升机 → 米格战机 → 基洛夫空艇`。
  - **海军页（7 项，`SovietNavalYardCommandSet`）**：`采矿车 → 勘探车 → 黄貂鱼 → 牛蛙 → 阿库拉潜艇 → 无畏舰 → 基地车`。
  - **RA2 扩展模式跨作 RA3 单位**：保持全部置于 RA2 原生单位之后；盟军载具尾序按原版 `AlliedWarFactoryCommandSet` 理顺为 `幻影坦克 → 未来坦克 X-1`（空军保持 `先锋武装炮艇`），苏军载具尾序理顺为 `收割者 → 磁暴坦克 → 天启坦克`。
  - 侧栏建筑/防御/单位网格、生产配方、开局指令、远征目录及 GM 单位列表共用 `GameData.catalog_sorted()` / `faction_unit_catalog()`，全部自动同步生效。
- 隔离无头验证通过：扩展 [production_catalog_regression.gd](../iron_tide/tests/production_catalog_regression.gd) 至 **1281/1281**（新增 `苏联 (RA3)` 双模式全 6 页签真实 HUD 卡片顺序与输入逆序无关性断言、RA2 盟军扩展 `R3MIRAGE → R3FUTURE` 与 RA2 苏军扩展 `R3REAPER → R3TESLA → R3APOC` 断言），`yr_baseline_regression` **578/578** 与 `ra3_soviet_tech` **965/965** 全通过（注：工作区并发修改中的 `ra3_formation_preview.gd:325` 存在与本改动无关的临时编译告警，未予改动）；有头实机侧栏排版观感待试玩确认。[逆向与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_BUILD_QUEUE_SORT.md)

## v1.00.19.01 · 2026-12-04

- 三维地图上的红警 2 车辆维修与卸矿遮挡。停靠时让车身和轮廓显示在平台上方，工作中的维修臂覆盖炮塔。离开后恢复常规深度。无头深度与维修测试通过，GPU 画面待确认。

## v1.00.19.00 · 2026-12-04

- 修正崖顶透明边缘的实心投影。三维战场按窗口像素渲染，保留界面布局，并用原版材质补充近景纹理与法线细节。

## v1.00.18.00 · 2026-12-04

- 补齐 RA3 苏军超级武器真空内爆弹（`R3S_VAC` / `VacuumBomb`）的遭遇战 AI 主动发射决策：对照《红色警戒 3：起义时刻》官方 XML（`LogicCommand.xml` `Command_VacuumBomb`：`Heuristic="PLAYER_AOE_ATTACK"` / `MaxTargetSpeed="0.0"`、`Weapon.xml` `VacuumBombIncrementalWeapon`：`RadiusDamageAffects="ALLIES ENEMIES NEUTRALS"` 及 `VacuumBombEffect.xml`），在 [skirmish_support.gd](../iron_tide/scripts/world/skirmish_support.gd) 的 `consider()` 中新增 `"VacuumBomb"` 分支与 `choose_vacuum_target()` 选点评估，由 [skirmish_operations.gd](../iron_tide/scripts/world/skirmish_operations.gd) 常规超武巡检统一触发，覆盖单 AI 与多阵营 RA3 遭遇战（以及他阵营占领 `R3S_VAC` 后的使用），并自动服从 [ra3_skirmish_ai.gd](../iron_tide/scripts/world/ra3_skirmish_ai.gd) 的 `allows_superweapons()` 难度门控（简单禁用，普通/困难/凶残启用）。
- 选点与防误伤机制与实装 `_tick_vacuum` 严格对齐：遵循公平视野与已探索校验（`SovietSpecials.can_aim_at`，不穿雾盲发）；建筑按 `pulse_radius = 450`（8 秒 32 次脉冲累计 `1440→480` 衰减伤害）及核心建筑加权计分，陆海空单位按 `radius = 300` 吸入半径与静止目标优先计分，跳过铁幕/力场/潜航/中立平民目标；严格按双圈半径扣除友军单位与建筑自伤（命中己方主基地或发射井自身重罚 `-2000` 防自爆），并检测正在进行的 `vacuum` 协议事件以防多阵营同队 AI 重复叠放同一落点；发射经正式 `fire_superweapon()` 自动联动既有发射警报、双雷达提示、迷雾显形与原版 EVA 语音。
- 隔离无头验证通过：扩展 [ra3_cnc4_ai_difficulty_regression.gd](../iron_tide/tests/ra3_cnc4_ai_difficulty_regression.gd) 至 **67/67**（新增 15 项真空内爆弹不盲发、低价值不浪费、防自爆、全铁幕跳过、正式发射与 EVA/双雷达警报联动、简单难度禁发及多阵营防叠放断言），`ra3_soviet_tech` **965/965** 与 `yr_difficulty_regression` **169/169** 全通过；有头实战中后期 AI 发射时机与选点观感待试玩确认。[逆向与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_VACUUM_BOMB_AI_LAUNCH.md)

## v1.00.17.00 · 2026-12-04

- 对照《红色警戒 3：起义时刻》（RA3 Uprising 1.1）零售版 BIG/Manifest 与官方 XML（`PlayerSpellBook.xml` / `SpecialPowerTemplates.xml` / `FXListSoviet.xml` / `RadiusDecalTemplates.xml`），对苏联全部 15 项指挥官机密协议完成 `SpecialPowerTemplate → OCL → GameObject → W3D Model/Animation/_COL → FXList → FXParticleSystemTemplate → Decal → AudioEvent` 逆向递归核对与原版资产替换：
  - **原版资产直提与编译**（[import_soviet_protocol_fx.py](../tools/ra3_mirage/import_soviet_protocol_fx.py)）：从正版 Steam 起义时刻提取 200 项资产，归档 11 套新增原版 3D 模型与动画（轨道卫星 `SUSATELITEA/B/C`、信号弹 `GPFLAREGEO`、现金回扣 `FXPRODUCTIONKICKBACK`、毒素打击光束 `SUTOXICCORROSIONSATELLITE`、磁力卫星 `FXMAGNETICSATELLITECURSOR`/`FXMAGNETICSATELLITE`/`FXMAGNETICSATELLITEDISTORT`、磁力奇点 `FXTESLASINGULARITY_SKN` 7 骨 400 帧 `_A/_B/_C` 动画 + `FXTESLASINGULARITYCORE`）并复用仓内原版 `SUSUPPORTBOMBER`/`SUSUPPORTBOMBERBOMB`；直提 3 套原版轨道卫星 `_COL` 3D 物理碎块残骸（9 / 14 / 17 块 + 焦黑贴图）、8 张原版贴地贴花（6 张 `Target_Soviet_*` + `EXToxicDecal`/`FXToxicDecal`）、8 个原版 `FXList` / 76 个粒子系统 / 20 张粒子贴图，以及 16 组 79 条原版补充音频（[ra3_protocol_fx_audio.json](../iron_tide/data/ra3_protocol_fx_audio.json)，完整保留既有 `ra3_t1_protocol_audio.json`）。
  - **运行时与 2D/3D 双路原版渲染**：新增 [ra3_protocol_native_fx.gd](../iron_tide/scripts/units/ra3_protocol_native_fx.gd) 承载原版 3D 模型、黑底加性去底发光/核心滚动雷电/扭曲着色器、奇点 6 骨 `FXLightningMJ01` 闪电链、`ParabolicCurve` 轰炸机与轨道俯冲运动学及 2D/3D 加性贴地贴花；[ra3_wreck.gd](../iron_tide/scripts/units/ra3_wreck.gd) 新增 `spawn_custom_collapse()` 驱动 `SUSATELITEA/B/C_COL` 落地解体残骸；[ra3_soviet_protocols.gd](../iron_tide/scripts/rules/ra3_soviet_protocols.gd) 补齐轨道垃圾投放 Lv1–3 原版卫星数量 + 4/8/12 枚前奏流星 + 消费 `orbit_store` 真实载具 3D 模型下坠与对空碾压、毒素腐蚀 `SUToxicCorrosionSatellite` 光束与死亡瞬间 5000 辐射爆发（`Weapon_IrradiatedTargetDieOneShot`）、磁力奇点 `arm_targets` 抓取与全协议原版粒子/音效。
  - **彻底移除 2D/3D 手绘几何占位**：[ra3_protocol_fx.gd](../iron_tide/scripts/units/ra3_protocol_fx.gd)（RA2 等距地图按需 `SubViewport MSAA_4X` 渲染同源 3D 模型与加性贴花）、[ra3_stage_projectiles.gd](../iron_tide/scripts/world/ra3_stage_projectiles.gd)（RA3 3D 舞台直挂真 3D 协议模型）、[ra3_stage_ra3_fx.gd](../iron_tide/scripts/world/ra3_stage_ra3_fx.gd)（3D 贴地加性贴花、骨骼闪电链与 `FXMissileStreak` 航迹，保留核爆/真空内爆弹/鱼雷尾迹）及 [support_target_overlay.gd](../iron_tide/scripts/ui/support_target_overlay.gd) / [battle.gd](../iron_tide/scripts/world/battle.gd)（双路瞄准 `Target_Soviet_*` 呼吸贴花）同步完成切换。
- 隔离无头验证通过：Godot 4.7.2 `--headless --import` 0 错（63 张新增 PNG 全开 `mipmaps/generate=true`），`ra3_protocol_2d_3d_regression` **133/133**、`ra3_soviet_protocols` **160/160**、`map_render_split_regression` **206/206**、`support_target_ui_regression` **162/162**、`ra3_stage_2d_fx_regression` **11/11**、`ra3_reactor_blast_regression` **37/37** 全零报错通过；有头 GPU 实机画面观感与新音频混音听感待确认。[逆向核对与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_SOVIET_PROTOCOLS_NATIVE_FX.md)

## v1.00.16.00 · 2026-12-04

- 将 RA3（`苏联 (RA3)`）与 C&C4（`GDI (C&C4)`）遭遇战 AI 与 RA2/YR AI 彻底拆离，对照 EA 官方原版 `Uprising/Xml/SkirmishAI` 与 `Tiberian Twilight/Xml/SkirmishAI` 源码分别实现独立控制器与全套难度分级：
  - **独立 RA3 遭遇战 AI**（[data/ra3/skirmish_ai.json](../iron_tide/data/ra3/skirmish_ai.json)、[ra3_skirmish_ai.gd](../iron_tide/scripts/world/ra3_skirmish_ai.gd)）：还原原版指挥官人格（欧列格 `1SovietBalanced` / 夏娜 `3SovietAirMarshall` / 莫斯克文 `2SovietShockSpecialist`）、开局脚本、预算与受威胁暂停攀科、科技时间门控（简单难度超级反应堆 `600s` / 实验室 `900s` / 铁幕 `1200s` / 真空弹 `1800s`，普通及以上 `180s/360s`）、资源倍率（简单/普通/困难 `1.0×`，凶残 `2.0×`）、简单不自动修建筑且不开分矿、单位上限与随机 vs 克制选兵、3~4 台小股 vs 增长波次与骚扰、以及按难度门控的机密协议自动解锁/施放。
  - **独立 C&C4 遭遇战 AI**（[data/cnc4/skirmish_ai.json](../iron_tide/data/cnc4/skirmish_ai.json)、[cnc4_skirmish_ai.gd](../iron_tide/scripts/world/cnc4_skirmish_ai.gd)）：还原原版 `AICheatStateDefinition`（简单资源 `90%`，普通 `100%`，困难 T1 `120%` 且造兵时间 `85%`，凶残 `150%` 且造兵时间 `60%`）、`BuildDelayRange`（简单造兵延迟 `2~4s`、普通 `0~0.5s`）、开局延迟（简单 `25s` / 普通 `7s`）、T2/T3 科技时间门控（简单 `360s/720s`、普通 `180s/360s`、困难无门控）、简单禁止 T3 防御塔与离子炮、简单/普通固定本职爬行者而困难及以上才允许动态切职业反制、以及按难度分级的单位 Q/E 自动技能（简单禁用、普通 `2~8s` 延迟、困难高频）、晶体抢夺与指挥官支援技能门控。
  - **三作架构解耦**：[battle.gd](../iron_tide/scripts/world/battle.gd) 按阵营路由控制器与经济/生产倍率，清理 [skirmish_ai.gd](../iron_tide/scripts/world/skirmish_ai.gd) 与 [house_ai.gd](../iron_tide/scripts/world/house_ai.gd) 残留的 RA3/C&C4 补丁分支，[skirmish_operations.gd](../iron_tide/scripts/world/skirmish_operations.gd) 接入建筑维修与超武门控，[brutal_three.gd](../iron_tide/scripts/world/brutal_three.gd) 补齐 `R3S_*` / `C4GDI_*` 凶残 3 重坦与围墙适配，[battle_snapshot.gd](../iron_tide/scripts/save/battle_snapshot.gd) 支持独立控制器单 AI 存读档恢复。
- 隔离无头验证通过：新增 `ra3_cnc4_ai_difficulty_regression` **52/52**，`cnc4_gdi_skirmish_regression` `errors=0`，`gdi_ai_class_regression` **26/26**，`cnc4_mining_regression` `errors=0`，`yr_difficulty_regression` **169/169**，`expedition_ra3_soviet_contacts_regression` **212/212** 全部通过；有头实机多局不同难度实战节奏与平衡体感待试玩确认。[逆向与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_CNC4_SEPARATE_AI_DIFFICULTY.md)

## v1.00.15.09 · 2026-12-04

- 修复 RA3 苏联与 C&C4 GDI 胜利结算卡片不显示阵营胜利图的问题：此前 [battle_screen.gd](../iron_tide/scripts/screens/battle_screen.gd) 仅按 `res://assets/ra3/ui/victory/%s.png` 直接拼接 `battle.roster_faction("ally")`（`ra3_soviet` / `gdi` 均未命中文件而被 `poster.hide()` 隐藏）。本次新增可复现提取脚本 [extract_victory_posters.mjs](../tools/extract_victory_posters.mjs)，直接从正版《命令与征服 4：泰伯利亚黄昏》与《红色警戒 3：起义时刻》`Data/Apt.big` 的 `data\aptui\tacticalendgamedialog` 按原版 `AptGeometry` 精确 UV 裁剪提取 [gdi.png](../iron_tide/assets/cnc4/ui/victory/gdi.png)（`540×465` GDI 金鹰胜利勋章）、[nod.png](../iron_tide/assets/cnc4/ui/victory/nod.png)（`577×420` Nod 金蝎胜利勋章）并补齐 [japan.png](../iron_tide/assets/ra3/ui/victory/japan.png)（`354×512` 旭日胜利海报）。
- 在 [battle_screen.gd](../iron_tide/scripts/screens/battle_screen.gd) 新增 `victory_poster_path()` 与 `victory_poster_size()`：将 `ra3_soviet` / `soviet` 接至 `assets/ra3/ui/victory/soviet.png`、`ra3_allied` / `allied` 接至 `allied.png`、`ra3_japan` / `japan` 接至 `japan.png`、`gdi` / `cnc4_gdi` 接至 `assets/cnc4/ui/victory/gdi.png`、`nod` / `cnc4_nod` 接至 `assets/cnc4/ui/victory/nod.png`，并针对 C&C4 横宽勋章按视口等比放宽显示框（`1600×900` 下 `353×304`），同时保持 RA3 竖版海报原有 `210×304` 排版。
- 隔离无头验证通过：Godot 4.7.2 `--headless --import` 生成全部新增 `.import` 文件；新增 `victory_poster_regression` **80/80**（覆盖全部映射表资源与 `Americans` / `Russians` / `RA3Soviet` / `GDI` 真实 `BattleScreen` 胜利结算卡片与继续跳转流程）通过；注：工作区并发修改中的 `ra3_protocol_fx.gd` / `ra3_protocol_native_fx.gd` 存在与本任务无关的既有编译报错，未予改动；有头 GPU 实机胜利弹窗排版观感待确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_VICTORY_POSTER_FIX.md)

## v1.00.15.08 · 2026-12-04

- 修复 C&C4 飞机与机枪武器子弹音效过吵、机群齐射叠音炸耳的问题：对照 EA 官方 `Tiberian Twilight` `Sounds/SoundEffects.xml`（`WEAPON_FIRE=50`、`Limit=3`、`Control="LOOP IMMEDIATE_DECAY_ON_KILL"`）及单位 XML `FiringLoopSound` / `FiringLoopSoundContinuesDuringReload="false"`，新增 [cnc4_fire_loop_audio.gd](../iron_tide/scripts/core/cnc4_fire_loop_audio.gd) 并在 [unit.gd](../iron_tide/scripts/units/unit.gd)、[building.gd](../iron_tide/scripts/buildings/building.gd) 与 [cnc4_gdi_abilities.gd](../iron_tide/scripts/units/cnc4_gdi_abilities.gd) 接入单单位持续循环音播放器，使飓风武装直升机（`C4GDI_HURRICANE`）、锤头鲨炮艇（`C4GDI_HAMMERHEAD`）及同源机枪（`C4GDI_WOLF` / `C4GDI_ENFORCER` / `C4GDI_ARMADILLO` / `C4GDI_BUNKER`）连射仅维持单轨无缝循环、全场同音效并发不超过 `Limit=3`，并在停火、进入换弹、失去目标或阵亡时 0.08s 平滑淡出停止。
- 在 [ra2_sfx.gd](../iron_tide/scripts/core/ra2_sfx.gd) 扩展可选的 `limit` 并发上限与 `min_gap_ms` 同帧齐射节流，并在 `stop_all()` 同步清理 `cnc4_fire_loop_audio` 组节点；在 [cnc4_gdi.json](../iron_tide/data/cnc4_gdi.json) 校准 21 条 C&C4 飞机（飓风、锤头鲨、圣骑士、奥卡、支援悬浮爬行者、火鹰、科迪亚克、雷暴、扳手、大天使）、同源机枪与重爆音效的音量与并发限制，使单轨有效响度由 `-7.2 ~ -11.4 dBFS` 回归至与 RA2 一致的 `-15.8 ~ -23.6 dBFS` 区间。
- 隔离无头验证通过：Godot 4.7.2 `--import` 0 错，`cnc4_gdi_full_roster_regression` **954/954**（含新增循环音单轨、5 机齐射 `Limit=3` 封顶、失目标淡出、奥卡同帧节流及 `stop_all()` 清理断言）与 `audio_lifecycle_regression` **78/78** 全部通过；有头实机多机编队混音听感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_CNC4_AIRCRAFT_AUDIO_FIX.md)

## v1.00.15.07 · 2026-12-04

- 修复 C&C4 GDI 牧羊人轻型坦克（`C4GDI_SHEPPARD` / `GDIVehicleAH`）及多款同源单位与防御建筑炮台不转动的问题：对照 EA 官方 `Tiberian Twilight` XML `<Turret TurretNameKey="...">` 全量核查全部 38 个 GDI 单位与 12 座建筑，在 [native_unit_model.gd](../iron_tide/scripts/render/native_unit_model.gd) 的 `NATIVE_TURRET_BONES` 白名单补齐 `TURRET_01`（牧羊人）、`GM_TURRET`（犰狳装甲运兵车）、`T_TURRET`（区域枪骑兵）、`GAQ_TURRET`（锤头鲨炮艇）、`TURRET_L` / `TURRET_R`（飓风武装直升机）与 `GAP_BIRDYBACK`（圣骑士拦截机），并同步在 [cnc4_unit_model.gd](../iron_tide/scripts/units/cnc4_unit_model.gd) 的 `_adjust_turrets()` 对无炮塔硬点战机 `C4GDI_FIREHAWK`（`GDIAircraftH.xml`）清空 `turret_bones` 避免误转 `GM_Turret`；同时 `_cnc4_muzzle_bone_name()` 统一回落 `Cnc4GdiFx.BONES`，修复牧羊人（`BARREL`）等单位 3D 炮口火光点光源错位在车体中心的问题。
- 在 [cnc4_building_model.gd](../iron_tide/scripts/buildings/cnc4_building_model.gd) 抽离共享常量 `TURRET_BONE_NAMES` 并补齐 `GG_HULL`（聚焦光束塔 `C4GDI_FOCUS` / `GDIStructureG.xml`），同步覆盖实时 3D 建筑与战争迷雾快照两处骨骼识别，并补齐无下划线 `FXWEAPON*` 双炮口骨骼匹配（`FXWeapon01`/`FXWeapon02`）。RA2 等距地图 `SubViewport` 与 RA3 三维舞台共用 `model.rig`，双渲染路径同步生效。
- 隔离无头验证：`cnc4_gdi_full_roster_regression` **954/954**（新增 6 款单位与聚焦光束塔 EA 炮塔骨骼断言、牧羊人实机静止瞄准与 `Skeleton3D` 实转 90° `BARREL` 炮口坐标跟随验证、火鹰防误转与炮口解析验证）与 `map_render_split_regression` **205/205** 全通过；有头 GPU 实机观感待确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_CNC4_TURRET_BONES_FIX.md)

## v1.00.15.06 · 2026-12-04

- 修复 RA3 苏联超级反应堆（`R3S_REACTOR` / `SovietPowerPlantAdvanced`）被摧毁后未触发核爆的问题：对照《红色警戒 3：起义时刻》1.1 零售版 `StaticStream.big`、`SovietPowerPlantAdvanced.xml`、`Weapon.xml` 与 `FXListSoviet.xml`，新增 [ra3_reactor_blast.gd](../iron_tide/scripts/buildings/ra3_reactor_blast.gd) 并在 [building.gd](../iron_tide/scripts/buildings/building.gd) 与 [battle.gd](../iron_tide/scripts/world/battle.gd) 接入 `SovietPowerPlantAdvancedDeathWeapon` 完整规则：完工建筑被摧毁 0.5 秒后引爆，半径 250 EA 单位（工程 1.5× 换算 375 px），中心伤害 1500、边缘线性衰减至 300，套用 RA3 `EXPLOSIVE` 护甲倍率与跨作经济校准，波及范围内敌我与中立陆军、水面舰船、建筑及空中单位（不含潜航潜艇与车内/驻军乘员，遵循铁幕/力场护盾免疫），支持相邻反应堆 0.5 秒连锁殉爆，且不留持续辐射区；遵循原版 `DieMuxData`（施工中/落地展开中、取消建造、出售、阵营淘汰或超时空抹除及普通反应堆 `R3S_POWER` 均不核爆）。
- 从起义时刻 1.1 原版提取并编译 `FX_SovPPXP`（`Sov_PP_Flash` + `Sov_PP_Smoke`）与 `SOV_SuperReactor_Die` / `SOV_SuperReactor_DieFireballExplosion`（`r3sfx_reactor_die` / `r3sfx_reactor_blast`）；在 [ra3_tank_fx.gd](../iron_tide/scripts/units/ra3_tank_fx.gd) 与 [ra3_reaper_particles.gd](../iron_tide/scripts/units/ra3_reaper_particles.gd) 补齐 `Update/Default` 型 `TWO_CONCENTRIC_QUADS` 粒子分流与 `Cylinder` 发射体积（`IsHollow` / `Length` / `RadiusRate`）支持，并在 [ra3_protocol_fx.gd](../iron_tide/scripts/units/ra3_protocol_fx.gd)（RA2 2D 等距）与 [ra3_stage_ra3_fx.gd](../iron_tide/scripts/world/ra3_stage_ra3_fx.gd)（RA3 3D 舞台）分别补齐核爆冲击波双地图渲染，同步更新 `R3S_REACTOR` 说明文案。
- 隔离无头验证通过：新增 `ra3_reactor_blast_regression` **37/37**（覆盖原版资源音频、0.5 秒延时、衰减伤害、敌我/对空/潜航/铁幕规则、连锁殉爆、未完工/展开中/出售/抹除/普通反应堆豁免及 2D/3D 双地图渲染）、`map_render_split_regression` **205/205** 及 `node tools/check-cross-economy.mjs`（225 映射 / 6 排除 / 0 错）全通过；有头 GPU 核爆粒子与音效听感待实机确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_SUPER_REACTOR_NUKE.md)

## v1.00.15.05 · 2026-12-04

- 修复 RA3 苏联米格战机（`R3S_MIG`）直接停在未建好机场（`R3S_AIR`）上的问题：在 [building.gd](../iron_tide/scripts/buildings/building.gd) 新增统一的未建成/展开中判定 `is_building_unfinished()` 与 RA3 落地施工判定 `_is_ra3_unpacking()`，使正在施工或落地脚手架展开中的 `R3S_AIR` 不再被误判为 `is_operational()`，禁止提前排产米格。
- 在 [unit_logistics.gd](../iron_tide/scripts/units/unit_logistics.gd)、[airport_dock.gd](../iron_tide/scripts/buildings/airport_dock.gd)、[battle.gd](../iron_tide/scripts/world/battle.gd)、[ra3_soviet_commands.gd](../iron_tide/scripts/buildings/ra3_soviet_commands.gd) 与 [hud.gd](../iron_tide/scripts/ui/hud.gd) 全链路补齐停机位容量、泊位分配、选家返航、返航降落、右键指令提示与机场召回门禁，覆盖 `under_construction`、RA3 落地展开（`_cnc4_unpack_left` / `_buildup_left`）及 RA2 空指部展开动画（`_buildup_play >= 0`）。
- 同步 [cnc4_building_model.gd](../iron_tide/scripts/buildings/cnc4_building_model.gd)、[ra3_soviet_layers.gd](../iron_tide/scripts/buildings/ra3_soviet_layers.gd)、[ra3_building_ambient.gd](../iron_tide/scripts/buildings/ra3_building_ambient.gd) 与 [ra3_sale_fx.gd](../iron_tide/scripts/buildings/ra3_sale_fx.gd)，使 RA3 苏联建筑落地展开期间的 3D 脚手架与 `BLD` 动画进度严格由 `_cnc4_unpack_left / _cnc4_unpack_total` 驱动，消除视觉脚手架（16.67s）与逻辑展开计时（30s）脱节。
- 隔离无头验证：`cross_air_idle` **128/128**（新增施工中/展开中苏联机场及 RA2 展开中空指部全套拒停断言）、`world_scan_regression` **720/720**、`ra3_t1_audio` **224/224** 通过；有头 GPU 画面观感待实机确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_MIG_UNFINISHED_AIRFIELD.md)

## v1.00.15.04 · 2026-12-04

- 修复 C&C4 GDI 建筑出售时直接瞬间消失、没有收回动画的问题：新增 [cnc4_sale_fx.gd](../iron_tide/scripts/buildings/cnc4_sale_fx.gd) 并接入 [building_sale_fx.gd](../iron_tide/scripts/buildings/building_sale_fx.gd)，建筑逻辑退场与返还资金后由独立视觉节点接管原 3D 骨骼模型并倒放各自原版部署剪辑（`BLDA` / `UT1`~`UT3` / `CPTR`），同步启用 `ground_clip_y = -0.5` 地下裁切、扬尘粒子与护盾/灯光隐藏；为地堡、隧道、天袭火炮自动切换 `BUILD.` 施工层网格以驱动真实收地骨骼，为泰伯利亚采矿站（`CPTR`）补齐根骨平滑入地沉降，并支持半途展开期间顺滑接续倒放。
- 严格区分双地图渲染路径（RA2 等距地图驱动离屏 `SubViewport` 与渐隐地面阴影，RA3 三维舞台挂载场景 3D 代理并停用 `SubViewport`）且遵守战争迷雾显隐与暂停冻结；同步在 [cnc4_building_model.gd](../iron_tide/scripts/buildings/cnc4_building_model.gd) 为 `sync_pose()` 补齐离体空引用防护。
- 隔离无头验证通过：新增 `cnc4_sale_regression` **420/420**（覆盖全部 13 座 C&C4 建筑 × 双地图路径、半途出售与迷雾隐藏）、`map_render_split_regression` **205/205** 及 `cnc4_gdi_skirmish_regression` `errors=0` 全部零报错通过；有头 GPU 实机观感待确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_CNC4_BUILDING_SALE_ANIM.md)

## v1.00.15.03 · 2026-12-04

修复 RA3 地图上仅由动画层绘制的 2D 建筑点不到，以及单位透明边缘抢走建筑点击的问题。保留单位实体优先和战争迷雾限制。 《商业战争》后台模拟右键下令及读档点选通过，玩家原局待实机复核。

## v1.00.15.02 · 2026-12-04

RA3 地图按地形选点并投影战术支援范围、方向和航迹。黑匣子显示地面箱体与携带图标，修正不可达落点并为送回命令增加有限绕行。远征常规空投使用白伞，原生特殊技能伞保持不变。同步修正据点范围、车队按钮和维修站启用时机。两张 RA3 地图后台回归通过，实机画面待确认。

## v1.00.15.01 · 2026-12-04

三维地图恢复单位护盾外罩、单位与建筑保护条及灵能倒计时。修正护航弹仓和两种英雄护盾的显示筛选。不改变抵伤和存档。六套无头回归通过，实机画面待确认。

## v1.00.15.00 · 2026-12-04

### 远征 GDI 三系小队与高周目敌军

第 6 周目起，NPC 按预约派出一次性小队。进攻系突击，防御系用独立电量施工，支援系跟队救援。守军和敌援分周目混编 GDI 单位。 无基地、无职业选择，阵亡不补，防御建筑不重建。三项隔离无头回归通过，实机观感和难度待试玩。

## v1.00.14.02 · 2026-12-04

- 修复 C&C4 GDI 单位搬运绿色/蓝色泰伯利亚矿晶回出生返还区时，在 RA2 等距地图上每 0.20 秒瞬移跳跃及进入返还区滞留的问题：[cnc4_supply_display.gd](../iron_tide/scripts/world/cnc4_supply_display.gd) 在 RA2 地图有单位携带矿晶时开启按帧重绘（空载自动停用 `_process` 保持零开销，RA3 3D 舞台路径保持关闭），补齐斜坡/高地 `ground_lift_px` 与单位 `_visual_lift()` 高度对齐及视角切换监听，并校验活体携带状态防止死亡/交付后残留；[cnc4_supplies.gd](../iron_tide/scripts/rules/cnc4_supplies.gd) 在场上有携带者时对进入返还区的单位当步即时结算升级点并立即刷新显示（无携带者时维持原 0.20 秒扫描节流），死亡清除水晶时同步刷新显示；[ra3_world_3d_stage.gd](../iron_tide/scripts/world/ra3_world_3d_stage.gd) 将 `sync_stage` 移至 `_sync_entities` 之后消除 3D 舞台一帧位置滞后。
- 隔离无头验证通过：Godot 4.7.2 `--import` 0 错，`map_render_split_regression` **188/188**、`cnc4_growth_regression` **84/84**、`cnc4_mining_regression` `errors=0`、`cnc4_gdi_skirmish_regression` `errors=0` 全部通过；有头 GPU 实机画面待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_CNC4_CRYSTAL_SMOOTH_FOLLOW.md)

## v1.00.14.01 · 2026-12-04

- 修复 CNC4 飞机尾焰脱离机身的问题。三维地图使用机身骨骼挂点，保留等距地图原逻辑和下洗尘土。地图分流无头回归 181 项通过，实机画面待确认。

## v1.00.14.00 · 2026-12-04

- 遭遇战大厅「地图（含原版地图）」下拉框升级为按支持人数分类的两级子菜单（[map_layout_picker.gd](../iron_tide/scripts/ui/map_layout_picker.gd)），一级菜单按 `2 / 3 / 4 / 5 / 6 / 8 人地图` 升序分档并标注各档数量与当前所在分组，二级子菜单列出对应人数地图并按来源（Iron Tide 自制 / 红警 2 与尤里的复仇 / 红警 3）加分隔标题与滚轮高度限制，同时保留 `OptionButton` 完整接口与偏好/选位联动。
- 在 [skirmish_maps.gd](../iron_tide/scripts/world/skirmish_maps.gd) 补齐全部 182 张地图的轻量人数索引 `PLAYER_COUNTS` 与分组查询接口 `player_count` / `grouped_by_player_count`，打开大厅零磁盘扫描开销，并保留未知新图的回退读取。
- 隔离无头验证通过：新增 `lobby_map_player_submenu_regression` **60/60**（含 182 张图 `starts.size()` 逐图校验）与既有 `lobby_preferences_regression` **289/289**（含全图持久化、冷启动恢复与开战校验）全部通过；有头高分屏菜单弹出定位与滚动手感待实机目检。[验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_LOBBY_MAP_PLAYER_SUBMENU.md)

## v1.00.13.00 · 2026-12-04

敌方真空内爆弹建成和发动时分别播放《起义时刻》原版 EVA，沿用建筑持续显形、倒计时及发射地点和落点雷达提示。隔离无头回归 502 项通过。[验证范围](../iron_tide/docs/memory/SESSION_2026-12-04_VACUUM_EVA.md)

## v1.00.12.01 · 2026-12-04

苏军化学部队的喷射液滴和毒液命中粒子恢复反源色乘法混合，保留绿色云雾与画面扭曲。伤害和攻击频率不变。[液滴像素回归](../iron_tide/docs/memory/SESSION_2026-12-04_TOXIC_DRIP.md)

## v1.00.12.00 · 2026-12-04

- 提取并接入《命令与征服 4：泰伯利亚黄昏》（C&C4）正版全套战场鼠标光标：新增 [import_cursors.py](../tools/cnc4/import_cursors.py) 从正版 `GlobalStream.big` 与 `Data/Data/Cursors/*.ani` 提取全部 60 项定义（67 组序列、31 个 `.ani`、245 唯一 `32×32` 帧），生成无损图集 [mouse.png](../iron_tide/assets/cnc4/cursors/mouse.png) 与播放表 [mouse.json](../iron_tide/assets/cnc4/cursors/mouse.json)，并规避 EA 废弃的 `SCCTargetAbility`（`DUMMY`）占位图。
- 新增 [cnc4_targeting.gd](../iron_tide/scripts/ui/cnc4_targeting.gd) 并接入 [battle_cursor.gd](../iron_tide/scripts/ui/battle_cursor.gd) 与 [battle.gd](../iron_tide/scripts/world/battle.gd)，实现 **RA2 尤复 / RA3 起义 / C&C4 泰伯利亚黄昏** 三代原版光标按选中单位、施法者、指挥官支援与玩家阵营自动切换（覆盖 2D 原生鼠标与 3D 舞台 HUD 光标双路径，C&C4 攻击敌军按克制等级切换强/普通/弱克制原版准星）。
- 无头隔离验证通过：Godot 4.7.2 `--import` 0 错，`cnc4_cursor_regression` **1,232/1,232**、`ra3_targeting` 0 错、`cursor_regression` **122/122**、`boarding_cursor_regression` **195/195**、`counter_feedback_regression` **98/98**、`cnc4_mining_regression` `errors=0` 全部通过；有头高分屏逐项观感与打包待确认。[验收记录](../iron_tide/docs/memory/SESSION_2026-12-04_CNC4_CURSORS.md)

## v1.00.11.00 · 2026-12-04

- 起义遭遇战恢复 159 个植被部件和 91 个崖壁部件的材质数据，地表和预览统一使用地图记录的纹理周期与原版光照参数。[资源与回归](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_TREE_SWAY.md)

## v1.00.10.01 · 2026-12-04

修正 RA3 喷流、扭曲、支援机和地形着色器。CNC4 扳手按地点净化，每个单位最多一项，补齐施放及目标特效。核实 43 组引用与 7 条原始缺失声明。[证据和验证范围](../iron_tide/docs/memory/SESSION_2026-12-04_NATIVE_RESOLUTION.md)。

## v1.00.10.00 · 2026-12-04

- 起义地图地表、崖壁和预览按原版地图坐标采样宏纹理。水下效果按绝对高度查表，修正低水位地图的深度偏差，用坡面法线计算焦散。
- [逐项核查剩余 48 个调用点](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_RECEIVERS.md)，复核 50 张地图的天气及环境资源。

## v1.00.09.01 · 2026-12-04

- RA3 修复工程师不能正常攻击、动员兵和防空步兵使用通用位置、镰刀与哨戒炮挂点、双刃武器交替及陆地限定粒子在水面出现。化学部队抛射沿用原材质与模型，V4 子体改用起义独立爆炸和尾迹。
- CNC4 修正主宰者重炮机甲三管轮换、支援爬行者空地分组和乳齿象副武器挂点。加入依赖审计、普通下令回归和 GPU 贴图回读。覆盖范围及近似见[验收记录](../iron_tide/docs/memory/SESSION_2026-12-04_NATIVE_RECURSIVE.md)。

## v1.00.09.00 · 2026-12-04

- 起义 50 图接入全局水面开关、浅水参数和 WorldInfo 天气数据。干图跳过水面通道，浅水采用线性近似。
- 按原版光向、高度、云尺寸和偏移速度投影。31 图泛光固定宽 256、64、16，按画幅计算高度。
- 全图 GPU 23,957 项、无窗口 15,544 项通过。静态间接调用含条件目标，零售同镜头逐帧一致性待验。[证据与缺口](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_INDIRECT.md)

## v1.00.08.01 · 2026-12-04

RA3 化学部队修正喷射和抛射的枪口绑定。等距与透视视图共用原版液流贴图、半径、弧度、纹理速度和一秒寿命，移除喷射命中的抛射爆炸。保留毒雾与滴液，伤害和冷却不变。

## v1.00.08.00 · 2026-12-04

- 逆向直提《命令与征服 4：泰伯利亚黄昏》（C&C4）正版 GDI 15 项指挥官援助与轨道离子炮超武原版特效与 3D 模型资源，全面替换原有通用拼凑特效：新建 [extract_gdi_powers_fx.mjs](../tools/cnc4/extract_gdi_powers_fx.mjs)，从正版 BIG 直提 2 套 3D 骨骼动画模型（小型空降舱 `GDI_DROPPOD_SML_SKN`、原版 17 子网格 225 帧轨道离子炮 `FXIONCANNONEXPLOSION`）、4 套静态 3D 模型（侦察无人机 `GDIAIRCRAFTZ`、EMP 电磁地雷 `GDIMINE`、升级/治疗光柱 `FXLEVELUPRAYS`、治疗球 `FXHEALINGSPHERE`）、16 张 `512×512` 原版贴地瞄准/裂地贴花（15 项援助与离子炮 `TargetingDecal*` + 地震大地裂缝 `FXTiberium_Blast_Cracks`）及 33 张原版粒子/Buff 全息图腾/闪电/核爆贴图，全部 63 张新增 PNG 开启 Mipmap。
- 新建 [cnc4_power_fx_3d.gd](../iron_tide/scripts/units/cnc4_power_fx_3d.gd) 并接入 [cnc4_gdi_fx.gd](../iron_tide/scripts/units/cnc4_gdi_fx.gd)、[cnc4_player_powers.gd](../iron_tide/scripts/rules/cnc4_player_powers.gd)、[ra3_stage_feedback.gd](../iron_tide/scripts/world/ra3_stage_feedback.gd) 与 [support_target_overlay.gd](../iron_tide/scripts/ui/support_target_overlay.gd)，在 RA2 等距 2D 地图与 RA3 3D 舞台双路实现：小型 3D 空降舱砸地（精英工兵/EMP 雷/补给箱）、3D 侦察无人机盘旋、3 架原版 3D 火鹰编队俯冲投弹、3D EMP 电磁地雷抛洒与地面实体、17 束真 3D 轨道离子炮收敛与 `FXIonCannonBlast_6x6` 核爆、地震波巨型大地裂缝与破土晶刺、声波火炮 10 层声波与 5×5 电磁闪电、各 Buff 专属原版全息图腾及全套贴地瞄准贴花。
- 无头隔离验证通过：Godot 4.7.2 二次 `--import` 0 报错（63 张新增贴图全开 Mipmap）；`cnc4_gdi_full_roster_regression` **926/926**、`support_target_ui_regression` **162/162**、`cnc4_gdi_skirmish_regression` `errors=0`、`map_render_split_regression` **55/55** 零报错通过；有头 GPU 窗口实机观感待确认。[完整交接与资产清单](../iron_tide/docs/memory/SESSION_2026-12-04_CNC4_GDI_POWERS_NATIVE_FX.md)

## v1.00.07.00 · 2026-12-04

- 补齐苏军英雄级弹体、尾迹与命中特效，等距地图改用原网格投影。修正米格主动返航、米格和黄貂鱼基础生命、收割者双形态预热、苏军建筑粒子与猛犸嘲讽激光。
- 起义时刻与 GDI 共 100 个运行时对象完成清单核对。新增 11 条军衔弹体声明、13 个粒子模板、3 组命中特效和英雄米格弹体模型。保留混战经济与项目自定义采集站。详见[逐对象核验和验证边界](../iron_tide/docs/memory/SESSION_2026-12-04_NATIVE_ROSTER_FX.md)。

## v1.00.06.01 · 2026-12-04

- C&C4 审计和指挥官编译共用 XML 读取修复。仅匹配指定来源路径与内容摘要，保留 EA 原件。报告分列已修复项与解析错误，未识别错误会返回失败。
- 修复前后 50 个对象的审计内容一致，指挥官配置复编一致，跨代清单 100 个对象无异常。没有改动游戏数值。

## v1.00.06.00 · 2026-12-04

50 张图读取各自时段主光、辅助光和环境贴图，31 张按配置启用泛光，17 张接入 113 条岸浪路径。三张图补回 132 处焦痕，温泉图接入 59 处蒸汽、薄雾和水波。Battlebase Octopon 补入 12 座可驻军民居。保留混战兼容矿堆和战争迷雾。[详细记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_SCENE.md)

## v1.00.05.01 · 2026-12-04

- 拆离 RA2 等距 2D 地图与 RA3 3D 地图的苏联机密协议调用逻辑：新增 [ra3_protocol_map_bridge.gd](../iron_tide/scripts/rules/ra3_protocol_map_bridge.gd)，分别维护 `ra2_*`（2D 平面拾取、2D 边界、`effects_root/Ra3ProtocolFx`、2D 水面着色器）与 `ra3_*`（3D 屏幕射线+实体拾取、3D 边界、3D 舞台直驱协议渲染、3D 海洋着色器）；[ra3_world_3d_stage.gd](../iron_tide/scripts/world/ra3_world_3d_stage.gd) 独立接管 3D 地图协议施放与动画时钟，[battle.gd](../iron_tide/scripts/world/battle.gd) 与 [ra3_protocol_fx.gd](../iron_tide/scripts/units/ra3_protocol_fx.gd) 在 3D 舞台激活时彻底停用 2D 协议绘制。
- 修复 3D 地图有战争迷雾时苏联机密协议特效（及真空内爆弹/激光标/多点 RA3 武器特效）全部消失的根因：[ra3_stage_feedback.gd](../iron_tide/scripts/world/ra3_stage_feedback.gd) 不再拿 `(0,0)` 单点迷雾拦截 `Ra3ProtocolFx` 及多点 RA3 特效，改为由 [ra3_stage_ra3_fx.gd](../iron_tide/scripts/world/ra3_stage_ra3_fx.gd) 的 `draw_protocols()` 直接按 3D 舞台管线渲染，并补齐 3D 贴地填充盘（`draw_disc`）、辐射毒区气泡、轨道爆炸火球与火星射线、磁力光柱、奇点漩涡与鱼雷尾迹。
- 修复 2D/3D 双端协议伤害、视野与原版名单漏洞：[unit.gd](../iron_tide/scripts/units/unit.gd) 放行协议对建筑驻军的辐射伤害，[building.gd](../iron_tide/scripts/buildings/building.gd) 为协议伤害保留小数并补齐建筑受击迷雾显形，[fog_of_war.gd](../iron_tide/scripts/world/fog_of_war.gd) 新增 `reveal_protocol_area()` 按 RA3 原版 `INERT_SHROUD_REVEALER`/`VisionInfo` 揭开施放方目标区迷雾，[ra3_soviet_protocols.gd](../iron_tide/scripts/rules/ra3_soviet_protocols.gd) 补全恐怖机器人奇袭全量苏军载具名单与磁力卫星吸取磁暴步兵（`R3S_TROOP`）白名单。
- 隔离验证通过：Godot 4.7.2 无头 `--import` 退出码 `0`；无头回归 `ra3_protocol_2d_3d_regression` **54/54**（2D `yr_dryheat` + `ra3_infinity_isle` 双图全开迷雾）、`ra3_soviet_protocols` **160/160**、`ra3_stage_2d_fx_regression` **11/11**、`support_target_ui_regression` **162/162**；私有隔离桌面真机 GPU（RTX 5060 Ti）运行 `ra3_protocol_2d_3d_regression` **58/58**（含 `(0,0)` 迷雾下 3D 舞台全协议真实伤害、3D 屏幕拾取、特效绘制计数与关键截图目检，0 ERROR / 0 WARNING）；未做全 50 张 3D 地图逐图人工试玩与打包。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_PROTOCOLS.md)

## v1.00.05.00 · 2026-12-04

- 红警 2、起义时刻与 C&C4 分开选择语音和限频。混编只选一名代表，出厂与操作提示分轨，警戒、交战、受击、特殊模式和爬行者重伤按可用原声响应。修正友方毒素腐蚀误报遇袭。
- 复核天启主炮、鱼叉和跨代拖速，修复苏军基础属性、机器人分目标攻击和科技单位装填。分离主动搜索与开雾范围。保留原有跨代经济换算，修复尤复基洛夫落弹重复加速。
- 增加原版数据生成工具、隔离无头全表回归及旧快照修正。[检查范围、依据与限制](../iron_tide/docs/memory/SESSION_2026-12-04_NATIVE_VOICE_NUMERIC.md)

## v1.00.04.02 · 2026-12-04

- 修复 RA3 牛蛙（`R3S_FROG`）违规对地攻击与开火/命中无定位问题：对照《红色警戒 3：起义时刻》原版 `SovietAntiAirShip.xml` 与 `Weapon.xml`，移除借用 RA2 防空履带车的对地主炮（`FlakTrackGun` / `FlakTProj`）及随机散射（`flak_scatter`），还原唯一纯防空双管高射炮 `SovietAntiAirShipFlakCannon`（`ra2_aa=true`、`ra2_ag=false`、伤害 15、射速 0.20s、射程 450、溅射 22.5、可移动射击、炮塔转速 720°/s、视野 487.5），三星老兵同步保持纯防空。
- 统一补齐纯防空禁对地与空中溅射层隔离：[unit.gd](../iron_tide/scripts/units/unit.gd) 对全单位拦截 `ra2_ag == false` 对地目标，[projectile.gd](../iron_tide/scripts/units/projectile.gd) 为纯防空弹体写入 `ra2_aa` 与 `flak_airburst` 防止溅射误伤正下方地面单位，[combat.gd](../iron_tide/scripts/core/combat.gd) 与 [skirmish_micro.gd](../iron_tide/scripts/world/skirmish_micro.gd) 同步将纯防空对地克制判为 `blocked` / 地面桶归零。
- 修复牛蛙 3D/2D 开火与命中表现定位：[ra3_soviet_weapon_fx.gd](../iron_tide/scripts/units/ra3_soviet_weapon_fx.gd) 接入 `FX_Weapon_01`/`FX_Weapon_02` 左右双管交替骨骼锚定，[ra3_expansion_model.gd](../iron_tide/scripts/units/ra3_expansion_model.gd) 驱动 `Bone_Turret_Pitch` 15°–72° 仰角瞄准，[ra3_tank_fx.gd](../iron_tide/scripts/units/ra3_tank_fx.gd) 修复 3D 舞台对空命中 `FX_FlakHit` 爆点高度与 XZ 坐标锚定。
- 无头隔离验证通过：`node tools/check-cross-economy.mjs`（225 映射、0 错误）、`ra3_soviet_t1` **453/453**（含新增牛蛙禁对地、双管交替、精准命中 RA2 基洛夫及不误伤下方 RA2 坦克断言）、`ra3_soviet_tech` **840/840**、`cross_economy_regression` **1,052/1,052**；3D/2D 战场有头实机视觉观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-04_BULLFROG_AA_FIX.md)

## v1.00.04.01 · 2026-12-04

- 完成「Windows 打包版（`IronTide.exe` + `IronTide.pck`） vs 直接启动游戏（`启动游戏.bat`）」全仓 7 维一致性审计并消除剩余 2 类根源不一致：① 统一 [ra3_world_3d_stage.gd](../iron_tide/scripts/world/ra3_world_3d_stage.gd)（`_load_heightmap`、`_load_scorch_alpha_tex`、`_load_atlas_as_array`、`_load_lossless_tex`、`_load_tex` 共 5 处）与 [ra3_skirmish_backdrop_3d.gd](../iron_tide/scripts/world/ra3_skirmish_backdrop_3d.gd)（`setup` 高度图）为 **`ResourceLoader.exists()` 优先、磁盘 `Image.load_from_file()` 兜底**，彻底消除源码直读绕开 `.ctex` 导致「本地启动正常、打包后才暴露问题」的温差；② 将全仓 105 个非透明数据通道贴图（C&C4/RA3 `_SPM`/`_NRM`/`_Metal`、`fx_depth_lut.png`、`peregrine_polar_32_mask.png`、`octave3_nrm.png` 及 RA3 步兵阵营色 Alpha 漫反射贴图）的 `.import` 关闭 `process/fix_alpha_border=false`，并为 `octave3_nrm.png` 开启 `mipmaps/generate=true`；③ 核验全仓 `6,263` 张图片均为 `compress/mode=0` 无损、全部运行期资源（`assets/data/scenes/scripts/shaders`）零扩展名遗漏打入 PCK。无头隔离验证 **70/70**（14 类关键贴图 `.ctex` base 层 100% 字节级一致 + 50/50 地图 `terrain_splat_extra` + mipmaps）零报错通过；重打 `v1.00.04.01` 发布包与真机实玩观感待确认。[审计与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_PACKAGED_MAP_SEAM_FIX.md)

## v1.00.04.00 · 2026-12-04

- 分开处理 RA2 等距地图与 RA3 三维地图的英雄姿态、单位受损、建筑转向、科技变化、开火、开门、空降与收起事件。三维舞台接管后关闭活体模型的等距离屏刷新。
- 采矿无人机分开挂载和更新，三维补给直接使用模型。拆出矿井姿态、炮口挂点、命中修正、三维残骸与弹体投影、小地图视野、鼠标和后处理入口。
- 恢复三维苏联协议的直接绘制，使用舞台时钟。保留空降舱、残骸、倒塌和部分特效所需的离屏纹理。
- 仅无头验证。分流专项 54/54，另八组通过。苏联协议 159/160，毒素腐蚀就绪语音断言失败。未测 GPU 画面与帧率。

## v1.00.03.01 · 2026-12-04

- 修复 RA3 透视地图上 RA2 精灵目标的红色攻击描边。RA2 与 RA3 需电建筑离线时压暗本体、停止运转动画并关闭运转灯光，复电恢复。保留原有无电提示、电力规则和攻击判定。两类地图已通过隔离 GPU 专项，[范围与限制](../iron_tide/docs/memory/SESSION_2026-12-04_ATTACK_POWER.md)。

## v1.00.03.00 · 2026-12-04

- 放大战场鼠标指向敌军时的红绿克制光标角标与悬停铭牌克制提示：[battle_cursor.gd](../iron_tide/scripts/ui/battle_cursor.gd) 的 `_CursorCounterBadge` 尺寸由 `16×16` 扩大至 `34×34`（三角箭头宽 `21px`、高 `19px`，并新增高对比度深色圆形护底盘与亮绿/亮红/银灰外环，偏移调整至 `Vector2(18, -32)` 避免压住攻击准星或与铭牌重叠）；悬停铭牌第二行红绿克制字号由 `12px` 放大至 `15px` 并加 2px 深色描边（标题/护甲同步提至 `14px/13px`）。
- Godot 4.7.2 无头隔离回归 `counter_feedback_regression` **98/98**（含角标尺寸、铭牌不重叠与字号防回归校验）与 `cross_armor_regression` **79/79** 均零报错通过；有头高分屏与 3D 战场实际视觉大小待试玩确认。[记录](../iron_tide/docs/memory/SESSION_2026-12-03_UNIT_COUNTER_UI.md)

## v1.00.02.00 · 2026-12-04

- RA3 单位使用起义鼠标和独立维修图标，七个选点技能按各自目标显示提示。牛蛙投人使用原版落点贴图、弹射特效和三维伞具，二维与三维地图均已通过隔离 GPU 投人检查。RA2 空降保持独立。既有 1,633 项回归通过，全部命令的逐帧零售对照待验。[记录](../iron_tide/docs/memory/SESSION_2026-12-04_RA3_TARGETING.md)

## v1.00.01.01 · 2026-12-04

- 修复 RA3 天启反复切换鱼叉后主炮射程累加、跨代牵引受目标惯性干扰的问题。校正天启、磁暴坦克、收割者及其固定炮塔视野，旧档恢复时纠正已知异常值。
- 普通主炮和鱼叉射程分别为 225、450 像素。鱼叉按建筑中心判断射程，研磨仍按外沿接触。未强化时，1× 下灰熊、犀牛和两代天启每秒均拉动 60 像素。
- Godot 4.7.2 隔离无头五套回归 228 项通过。未做有头试玩或打包验证。

## v1.00.01.00 · 2026-12-04

- RA2 地图与 RA3 地图分别处理原生单位、幻影坦克、英雄、建筑、出售、死亡、弹体与开火命中特效。CNC4 弹药及护盾条分别计算局部和屏幕位置。
- RA3 舞台按 RA2、RA3、CNC4 来源分别调用单位和建筑代理。共享姿态采样与模型资源，接管后停止常规模型离屏刷新。
- 新增 map_render_split_regression 的 24 项无头断言。未验证 GPU 画面及帧率。

## v1.00.00.01 · 2026-12-03

- 修复 Windows 打包版（PCK）下 3D 世界/遭遇战地图地形拼接裂缝与过渡断层缺陷：① 修复 [ra3_world_3d_stage.gd](../iron_tide/scripts/world/ra3_world_3d_stage.gd) 与 [ra3_skirmish_backdrop_3d.gd](../iron_tide/scripts/world/ra3_skirmish_backdrop_3d.gd) 仅用 `FileAccess.file_exists()` 检测 `terrain_splat_extra.png` 导致打包 PCK 中全部 50 张 RA3 3D 地图丢失第 3 层地形混合过渡的问题，改用 `ResourceLoader.exists() or FileAccess.file_exists()`；② 将全部 50 张 `assets/ra3/skirmish_3d/` 与 `assets/ra3/uprising_maps/` 共 362 个 `terrain_*.import` / `water_depth*.import` 的 `process/fix_alpha_border` 设为 `false`，消除 Godot 将哑光高光 Alpha（`0–5/255 < 20`）误判为透明并跨格覆写 RGB 导致的图集瓦片边缘串色与拼接缝（单图 `ra3_infinity_isle` 偏差由 `190,247` 像素、最大误差 `164/255` 归零为 100% 字节级一致）；③ 补齐 `Ra3World3DStage._load_tex(..., force_mipmaps=true)` 在打包版 `ResourceLoader` 回退路径下的崖壁 `fix_alpha_edges()` 与 mipmaps 补生成，并在 `tools/package_smoke.gd` 新增打包回归断言。Godot 4.7.2 无头隔离 `--import` 0 报错、打包地形零偏差专项验证 **60/60**（含 50/50 地图 `terrain_splat_extra`）通过；重新打包后的真机有头画面待重打 v1.00.00.01 发布包确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_PACKAGED_MAP_SEAM_FIX.md)

## v1.00.00.00 · 2026-12-03

- 正式切换至 `1.0` 里程碑基线并启用四段式两位小版本号规则 `1.A.B.C`（`A` 新功能、`B` 功能补充、`C` 修 bug，起始版本 `1.00.00.00`），同步写入项目记忆（`iron_tide/AGENTS.md`）并更新 `iron_tide/project.godot`、`README.md` 与 `docs/CHANGELOG.md`；不改变任何存档格式或玩法逻辑。

## v0.38 · 2026-12-03

- 修复 RA3 苏联 3D 建筑在 2D 地图默认方位错误且开局预建被锁死在 `0°` 水平朝向的问题：① 统一 `Ra3SovietLayers.angle()`、`Building`、`Battle.set_build_mode()` 与 `Ra3BuildPreview` 的默认朝向为 `Cnc4BuildingModel.DEFAULT_FACING`（东南 SE，世界角 `+90°`、3D 偏航 `-45°` / `315°`），使建造厂斜坡、兵营双门、反应堆正门、精炼厂倒矿台等默认斜 45° 朝向屏幕右下方并保持非正方形占地旋转一致（保留 JSON 原始 `ra3_angle` 数据不破坏审计）；② 修复 `Cnc4BuildingModel` 内部 `SubViewport` 与 `world` 节点受 `BattleFramePacing` 全局物理插值重置影响、入树前设置 `hull.rotation.y` 后渲染服务端锁死在 `0°` 的引擎同步缺陷（关闭子视口物理插值，并在 `_ready()` 与 `NOTIFICATION_RESET_PHYSICS_INTERPOLATION` 后延迟 `sync_pose(true)` 强制刷新变换与 `UPDATE_ONCE`）。Godot 4.7.2 无头隔离 `--import` 0 报错、`ra3_soviet_t1` **435/435**、`ra3_3d_build_preview_regression` **8/8**、`cnc4_gdi_skirmish_regression` `errors=0`、`audit_soviet_t1.py` 通过，并在私有隔离桌面 RTX 5060 Ti 真机 GPU 单帧终验（0 ERROR / 0 WARNING）目检确认开局 4 座建筑全部对齐 45° 等距格朝向右下；其余科技线/防御建筑逐座摆放与 3D 地图多角度观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_DEFAULT_FACING_FIX.md)

- 肉鸽远征新增 **3 位全新红警 3 苏联联络人 NPC** 并升级跨作权限规则（**同游戏允许获得建造权，不同游戏仅获得增援权**）：① 在 `scripts/expedition/rules.gd` 建立 `ra2` / `ra3` / `cnc4` 作品归属判定，同游戏联络人（如红警 2 各阵营）赢下救援关后仍授予建造权与增援权，不同游戏联络人（如红警 3 苏联、C&C4 GDI）仅授予约定关卡增援权、在商店/奖励/许可/工厂生产全链路禁止跨作建造，并放行非玩家友军 AI 生产自身阵营的 `R3S_*` 兵种；② 新增现代军工画风 `256×256` 独立头像的 3 位全新 RA3 苏联联络人——「德米特里 · 铁锤试车长」（铁锤坦克+镰刀机甲，信物指令「吸能重锤」）、「斯维特兰娜 · 双刃调度长」（双刃直升机+牛蛙，信物指令「双刃齐射」）、「费奥多尔 · 磁暴工段长」（磁暴步兵+战熊，信物指令「磁暴过载」），全员配齐 8 章口述故事、4 篇再会、5 封周目来信与 19 格 `keepsakes.svg` 图标，可在约定关卡于 2D/3D 地图部署真实 RA3 苏联友军 AI 基地参战；③ 远征玩家出征入口保持仅限红警 2，核查确认此前已接入的 39 张全出生点陆路互通 RA3 3D 遭遇战地图均完整就绪。Godot 4.7.2 无头 `--import` 0 报错，隔离无头回归 `expedition_ra3_soviet_contacts_regression` **212/212**、`expedition_field_operations_regression` **1,480/1,480**、`expedition_keepsake_regression` **1,156/1,156** 均零报错通过；有头游戏内头像/UI 观感与 RA3 苏联友军长局表现待试玩确认。[交接记录](../iron_tide/docs/memory/SESSION_2026-12-03_EXPEDITION_RA3_SOVIET_NPC.md)

- 对照 EA《命令与征服4：泰伯利亚黄昏》官方 XML 全量审计并补齐 GDI 全部 38 单位、13 座建筑、15 项指挥官支援技能与轨道离子炮的上/里层特效漏接：① 从正版 Steam 直提 `FXObeliskLaserHeroic`、`FXGravityLaser`、`FXSightLaser`、`FXAlienAABeam02`、`FXGDIShellTrail`、`FXGradientCookie` 6 张原版 FX 贴图并补开既有 `FXCloudCR01`/`FXGDIHealingBeam` Mipmap（全目录 `mipmaps/generate=true` 归零漏项）；② 修复 `C4GDI_RAIDER` 激光+抛射体双轨冲突（统一为纯瞬发激光并纳入数据驱动激光 MISS），补齐乳齿象扫射（`GDIVehicleLSweepWeapon`）、猎鹰 8 管弹幕（`GDIStructureFRocketBarrage`）与圣骑士主武器（`GDIAircraftPAntiRocketLaser1`）`attack_profile` 别名及 `muzzle_world_at` 逐管炮口焰，加固建筑无目标时 `_weapon_muzzle()` 空指针保护；③ 补齐雷头重力激光、打击者/聚焦塔强克制光束与聚焦塔双光束/EMP 爆发、区域上尉 5 束天降迷你离子炮、猎鹰标定光束、传导者静滞/电解锚定光束、圣骑士反导/猛犸嘲讽/大天使增减益 3D 骨骼与高度锚定；④ 修复离子炮 3D 舞台光柱平躺及近景镜头下高空光柱被近平面整根裁剪消失的问题，补齐 8 束聚焦收敛+垂直天降光柱、轨道空投光柱、火鹰俯冲掠影与炸药包/深水炸弹/主宰粘性雷 `Cnc4ArcOrdnanceNode` 3D 透视抛射演出，清理 `Cnc4PlayerPowers.draw_overlay()` 死代码；⑤ 补齐全部 C&C4 单位/建筑共享 3D 护盾罩（临时护盾/停滞/镜面/重甲/强化建造）、蓝/橙分色 3D 炮口灯光、6 单位蓄力球（含泰坦双联）、5 空军航迹云（含火鹰 `GM_RWING/LWING`、飓风 `FX_EXHAUST03/04`、锤头 `FXENGINE01/02`、圣骑士 `FXCON01/02`）、16 地面扬尘、2 机甲脚步、11 空军/悬浮喷口焰与下洗尘、防御爬行者钻地碎石、离子炮本体充能粒子、受损骨骼定位，以及全 38 单位+12 建筑死亡爆炸与 3D 残骸分档。Godot 4.7.2 无头隔离 `--import` 0 报错、`check-cross-economy` 225/225 0 错、`cnc4_gdi_full_roster_regression` **867/867**、`cnc4_gdi_skirmish_regression` `errors=0`、`cnc4_repair_regression` **96/96**、`cross_economy_regression` **1,052/1,052** 均零报错通过；有头真机 GPU 3D 战场视觉观感待实拍或试玩确认。[审计与补全记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_FX_FULL_PARITY.md)

- 前哨站在生命值高于 28% 且不超过 50% 时恢复通用烟雾，重伤时改用专用烟火。建筑图层、施工和出售统一水陆判定，进入迷雾时清理条件粒子。新增双建筑相互独立和边界回归。
- RA3 透视战场核对 18 栋建筑和 29 个单位的 603 条粒子声明，补齐施工与出售、航迹与过岸、分级损伤、尾气与下洗、冻结与眩晕等状态表现。8 组后台回归通过，水波和部分动作条件采用近似表现。

- 完整移植《红色警戒2：尤里的复仇》剩余全部 **89 张**官方独立遭遇战地图并同步全部接入肉鸽远征随机地图池（补齐最后 1 张 `.yro`《沉浮决战》及 `multimd.mix` 其余 88 张独立遭遇战图，含《冰天雪地》《北极圈》《百慕大三角》《重游巴黎》《六级戒备》《马里布悬崖》《白令海峡》《西伯利亚荒原》《野生动物园》《官方锦标赛 A/B/4P》等；尤复遭遇战总数增至 **123 张**，远征随机池扩充至 **178 张**）：全部新图完成原版 21 型斜坡重投影（80,477 坡格，134 张地形/桥底 PNG 经 `check_native_terrain.py` 0 review / 0 regression）；30 张新高桥图全部接入 3 车道立体立交（`OVERPASS_IDS` 扩至 39 张），补齐 6 大剧场全量 `Ovrps`/`Ovrpsb` 桥头（含雪地木桥 `781..796`）、高桥+低桥混合图双层独立渲染与分型坠毁、6 张天生预断高桥自动配对修复、2 张天生预断低桥修复及 5.2 格斜向桥头维修小屋绑定；同步实测校准远征 `Campaign.NAVAL`（精确标记 53 张可建船厂新图）并修复中立间谍卫星/裂缝产生器在 `SupportSystems.apply_intelligence()` 中的迷雾字典越界报错。Godot 4.7.2 无头隔离验证通过：`all_map_slope_audit` **190/190**、`yr_all_skirmish_audit` **3,136/3,136**、`yr_expedition_pool_audit` **625/625（89/89 自然抽到且 0 报错）**、`high_bridge_overpass_regression` **93/93**、`bridge_indicator_regression` **24/24**、`five_mission_parity_regression --bridges-deep` **11/11**、`hills_bridge_layers` 与 `hollywood_campaign --bridge-orders` 均 0 失败；3 张原图 0 overlay 纯空水面建桥图（`yr_xmp03t4`/`yr_xmp13s4`/`yr_nearoref`）的凭空造低桥机制与有头实机画面待后续扩展与试玩确认。[移植与验收记录](../iron_tide/docs/memory/SESSION_2026-12-03_YR_ALL_SKIRMISH_MAPS.md)

- RA3 透视战场校正铁锤坦克和基地车的受损烟火，补充战熊水中眩晕与电击火花、工程师行船水花、恐怖机器人寄生火花和黄貂鱼双侧蓄电。六单位专项及苏军无头回归通过，画面待验。

- RA3 苏联建筑选址加入起义侧栏点击音、选中框与高亮动画，平面和透视地基采用原版格线并同步闪动。提交放置失败、开工、竣工分别播放对应原音。地基节奏为项目适配，未实机视听。[验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_UPRISING_BUILD_FEEDBACK.md)

- 补齐 RA3 铁锤坦克（`R3S_HAMMER`）换 Q 吸取光束常亮光效并完成全系 RA3 特效巡检修复：① 依《红色警戒3：起义时刻》原版 `ModuleTag_Beam_FX` 在铁锤 `FX_BEAM` 骨骼挂三层翠绿脉冲光核（`Sov_Leech_Glow`）与实时 3D 翠绿点光源，吸取光束调为无缝持续并补齐目标端 `Sov_Leech_Glow02` 光晕与 3 颗无硬边柔光回流能量珠，切回普通模式立即清理，22 种偷取副武器（`tick_mount`）全部接入 `Ra3SovietWeaponFx` 消除默认小黄球；② 补齐 `R3S_TROOP`（双臂电弧光球 + Q 短路放电电弧）、`R3S_GRIND`（氮气尾焰）、`R3S_KIROV`（过载喷火）、`R3S_DREAD`（过载红焰）、`R3S_MINER`（反应装甲顶灯）5 种单位的 3D 模式光效与动态点光源；③ 修复 3D 舞台（`Ra3World3DStage`）漏同步动态子节点导致 `R3TESLA` 磁暴坦克 Q 3D 闪电扩散环与 `R3FUTURE`/`R3HARBINGER` 3D 光源隐形、漏遍历 `ra3_wrecks` 组导致 6 种单位残骸隐形、漏绘未来坦克/先锋炮艇重伤烟火 `damage_state` 与收割者热能标记 `ReaperHeat`、拖尾火花 `row.trail` 错画圆点等问题；④ 修复真空内爆弹 6 张纯黑底贴图在 2D/3D 战场产生黑框的问题（统一路由至加色层），并补全 3D 舞台磁力卫星螺旋环、磁力奇点漩涡与触手、陨石尾迹、轰炸机阴影、赏金 `$` 标记与辐射毒泡。Godot 4.7.2 无头隔离 `--import` 0 报错、`ra3_stage_2d_fx_regression` **11/11**、`ra3_soviet_t1` **431/431**、`ra3_soviet_protocols` **160/160**，私有隔离桌面真机 GPU 回归 `ra3_fx_audit_gpu` **14/14**（真空内爆弹 `dark=0`）均零报错通过并完成 2×2 合图目检；铁锤其余 21 种偷取副武器逐一实射与长局试玩观感待确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_FX_AUDIT.md)

- RA3 透视战场补齐阿库拉潜艇气泡、迫击炮摩托燃烧瓶火焰、化学部队毒雾、米格双尾迹及黄貂鱼双电光。挂点与状态切换无头验证通过，画面待验。

- 彻底禁止 AI 触发、生产或晋升任何英雄单位：修复 `Academy.reinforcement_unlocked`、`hero_reinforcements`、`leizhu_reinforcements`、`convoy_heroes` 对非玩家阵营放行导致 AI 生产武装采矿车/磁能坦克或多功能步兵车上车时触发「老秤」「雷铸」「引片」等英雄的问题；在全部独立英雄（含补入 `YURIKO`）、中立英雄制造所及全部 15 位学院英雄的触发、增援与晋升入口统一拦断所有电脑房（含敌方与友军 AI），并对旧存档残留的 AI 待增援记录在读档后直接退役不刷兵；玩家自身英雄生产与触发机制保持不变。Godot 4.7.2 无头隔离回归 `ai_hero_production` **109/109**、`peregrine_faction_regression` **91/91**、`hollywood_heroes` **144/144**、`tank_hero_regression` 均全部通过；有头长局实机多 AI 对战待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_AI_NO_HERO_TRIGGERS.md)

- RA3 苏军透视战场补上反应堆和超级反应堆的辉光与排烟、矿石精炼厂的烟光和战车工厂的待机及生产排烟。18 种建筑的无头挂点检查通过，画面待验。

- 修复 RA3 海矿沉入海底。50 图 213 个海矿位置中，205 个使用水面静态模型，8 个沿用可采矿场。隔离 GPU 2542 项、双图无头 533 项通过，未人工试玩。

- C&C4 工程师（GDI 工程师 `C4GDI_ENGINEER` 与推土机工兵 `C4GDI_DOZER`）支持清理友军载具上的恐怖机器人（含 RA2/YR `DRON` 与 RA3 `R3S_DRONE` 及转宿主残留撕裂 `hunt_tears`）：满血寄生目标也可显示维修光标、右键超距靠近清理并在清理完毕后自动结束指令；自动维修扫描时优先清理射程内被寄生的友军单位，清除时复用原生恐怖机器人销毁特效与死亡语音；非工程师治疗单位（扳手维修机、大天使重型维修舰）保持仅修复生命值。Godot 4.7.2 无头隔离回归 `cnc4_repair_regression` **96/96** 与 `cnc4_gdi_full_roster_regression` **844/844** 均零报错通过；有头实机特效与语音观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_ENGINEER_PARASITE_CLEANSE.md)

- 修正红警 2 磁暴线圈充放电位置。2D 充电计入地形高度，受损塔使用倾斜后的球心。透视战场按塔身与磁暴步兵的屏幕位置绘制三股电弧。充电人数、伤害和射程不变。新增 21 项无头检查通过，未复验原截图视角。

- 修复并优化 C&C4 GDI 人口数（指挥点 CP）战场 HUD 显示：排查确认此前支援栏换装原版全息底框时意外覆写了 `_points` 读数，导致界面缺失总人口入口；现新增双段进度条控件 `Cnc4CpBar`（实心段=在场已占、斜纹段=在训预占，按 10 点分格，≥80% 转琥珀金、满额转红橙警示），并同步在三处常驻位置清晰展示：① 右上角战术地图下方资源栏（紧邻资金与电力）新增 `人口(指挥点) 已用 / 上限 (+在训)`、右侧余量/已满提示与分段进度条；② 左上角 GDI 全息支援面板恢复并升级 `_points` 读数与分段条，收起技能网格时仍常驻可见；③ 右侧生产卡片左上角新增单位人口角标（如 `3点`/`6点`/`10点`/`12点`），当剩余人口不足以生产该单位时自动高亮红橙警告（仅在 GDI 遭遇战生效，不影响 RA2/YR/RA3 阵营）。Godot 4.7.2 无头 `--import` 0 报错、`cnc4_command_points_regression` **22/22**、`cnc4_gdi_skirmish_regression` `errors=0`，私有隔离桌面真机 GPU 单帧目检（1600×900，0 ERROR / 0 WARNING）确认三处排版清晰无遮挡；多阵营长局有头试玩手感待确认。[记录与验证](../iron_tide/docs/memory/SESSION_2026-12-03_GDI_COMMAND_POINTS.md)

- 补齐 RA3 3D 透视战场（`Ra3World3DStage`）下 2D 建筑的三项建造过渡表现：① 2D 建造厂/奴隶矿场收起变回基地车时接入 `ConstructionTransition.repack_visual()` 倒放收起序列并保留阵营色、隐藏炮塔；② 2D 基地车展开建筑动画叠加 `ConstructionTransition.deployment_shift()` 平滑位移过渡；③ 2D 建筑出售倒放动画（`BuildingSaleFx`）接入 3D 舞台原生 `BILLBOARD_SHADER` 公告牌（保留被售建筑阵营色重映射、3D 深度缓冲与迷雾可见性，不再在 2D 覆盖层显示为默认蓝色）。Godot 4.7.2 无头隔离回归 `ra3_stage_building_turret_regression` **97/97** 零报错通过；有头 3D 战场连续展开/收起与出售观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_3D_2D_BUILD_TRANSITIONS.md)

- 红警 2 三阵营兵营、船厂及红警 3 苏军兵营、车厂、船厂增加出场移动。同一出口前一单位尚未离开时，下一单位等待。保留原造价和生产工时。[测试及限制](../iron_tide/docs/memory/SESSION_2026-12-03_PRODUCTION_DEPARTURE.md)

- 3D 地图单位状态标记。F4 排除标记在取消选中后保留，V 主动进攻箭头可与巡逻圆点并排显示。补齐坚守、停火、倒车灯和超时空恢复倒计时。新增 14 项无头检查通过，实机观感待确认。

- 全面替换 RA3 苏联阵营全部 23 个战斗单位与防御建筑（`R3S_*`，10 个 T1 + 13 个科技线）的武器特效为《红色警戒3：起义时刻》原版资产：从正版 Steam 起义时刻与官方 XML 批量提取并编译 75 个原版 `FXList`、138 个粒子系统、83 张贴图、7 个 Drawable 3D 爆炸/闪光网格、10 个原版 3D 弹体模型（`SUMOLOTOV`/`SUAntiVehicleInfantry_Mine`/`SUAntiStructureVehicle_Missle`/`SUMirvRocket_Missle`/`SP_Torpedo`/`FX_Bomb`/`FX_RPG`/`SUKirovBomb`/`FXDesolatorBlatProjectile`/`EXSovMortar`）、3 组原版 `LaserDraw`（铁锤三层翠绿吸取光束、恐怖机器人静滞电弧光束、娜塔莎激光标定）与化学部队 `FXCorrupterStream` 毒液喷流，彻底消除 T1 误套 RA2 武器（镰刀 120mm/黄貂鱼防空炮/动员兵/防空步兵/牛蛙/哨戒炮/防空炮）、科技线 3D 舞台退化为默认小圆球、燃烧瓶/地雷借用 C&C4 球体及磁暴线圈硬编码 RA2 `yr_bolt` 折线等问题，并同步修复 3D 舞台 `TankBeam` 原版闪电材质与 `ApocGrind` 原版火星贴图（不改变任何战斗数值）。Godot 4.7.2 无头隔离 `--import` 0 报错、`ra3_soviet_t1` **388/388**、`ra3_soviet_tech` **829/829**，私有隔离桌面真机 GPU 回归 `ra3_soviet_weapon_fx_gpu` **24/24** 与 `ra3_3d_stage_fx_regression` **18/18** 均 0 报错通过并完成单帧目检；铁锤偷取 22 种副武器逐一实射对照与 2D 经典地图长局有头试玩待进一步确认。[提取与验收记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_WEAPON_FX.md)

- RA3 苏联建成战车工厂后，可在兵营的步兵栏生产迫击炮摩托。AI 同样从兵营排队。保留载具属性、基础造价 600 和基础生产时间 10 秒。

- 修复 RA3 苏联最高机密协议 HUD 左侧缺失经验进度环与右侧威胁值条不变色的问题：从正版 `Apt.big` `TacticalHUDExperiencePanel` 提取原版 24 格红黄发光经验圆环（`exp_ring.png`，顺时针从 12 点钟方向随经验增长逐格点亮，满级全亮）与 14 格黄→橙→红原版渐变威胁值条（`threat_bar.png`），并按 `RA3 SDK RedAlerts.xml` 接入真实威胁值与协议经验倍率规则（击杀敌军 `+0.75×造价`、己方阵亡 `+3.0×造价`，黄/橙/红阈值 `12500/37500/50000` 与衰减 `50/150/300 /s`，跨过 `2x`/`3x` 刻线分别变橙/变红并触发 `1.5×`/`2.0×` 协议经验加速，支持存读档与悬停提示）。Godot 4.7.2 无头隔离回归 `ra3_soviet_protocols` **160/160** 零报错通过、`support_target_ui_regression` **162/162** 通过，有头实机观感与长局手感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_PROTOCOLS.md)

- 补齐 RA3 苏军工地暂停、继续和手动取消的苏军 EVA 语音。手动取消时在工地播放一次坍塌声，起重机被毁导致的自动撤回不播这两种取消提示。后台回归 39 项通过，未人工试听。

- 修复 3D 战场下 RA3 天启坦克开启磁力鱼叉时发光球（`Sov_Apoc_TB_Glow`）脱离车体飘在旁边的问题：修复 `Ra3ExpansionModel.bone_world()` 在 3D 舞台中混入镜头偏航与 2D 伪高度水平位移的缺陷，并将磁力鱼叉发射口（`FX_HARPOON`）、炮口闪光（`FX_MUZZLEFLASH01/02`）及排烟/受损烟火接入 3D 骨骼与三维粒子位移投影，发射方向同步改为炮塔朝向。无头专项校验与 `apoc_fire_fx_regression` 零报错通过，有头 3D 战场多视角旋转观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_APOC_HARPOON_3D_ANCHOR_FIX.md)

- 修复 RA3 苏联 7 种步兵（战熊、征召兵、防空步兵、战斗工程师、磁暴步兵、娜塔莎、化学部队）及 C&C4 扩展步兵死亡动画错误：按原版 RA3 XML 接入 `DTBA/DTBB/MDTBA/DTFA/DTPA/DTKA/SDIA/RNDA/WDIA/WDIEA/DIEE/DIEF/SDIEA/CDTA/BITD` 等全状态死亡动作，解除仅认 `DIEA~D` 与硬编码两类 C&C4 步兵导致的原地倾斜爆炸、误刷坦克残骸、焦黑变色及 `R3S_CONS`/`R3S_FLAK` 武器 `Visibility` 通道释放后报错卡死问题；阻断 3D 步兵死亡时叠播 RA2 2D 死亡精灵，并在 3D 舞台原生同步死亡骨骼模型、贴地/贴水与倒地后平滑下沉。无头隔离回归 `ra3_infantry_death_regression` 104/104、`ra3_soviet_t1` 388/388、`ra3_soviet_tech` 829/829 均零报错通过，有头实机观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_INFANTRY_DEATH_FIX.md)

- 限制 C&C4 GDI 自动采集站（`C4GDI_MINING_STATION`）只能在己方建造范围内建造（同时保留 300 范围内有矿、开雾需视野与己方站间距 ≥ 300 校验，且自身仍不扩展建造范围）；选中自动采集站时 2D/3D 战场同步显示青色建造范围边界与 300 采矿范围圈，AI 选址同步按己方建造范围筛选。无头隔离回归 `cnc4_mining_regression` `errors=0`、`ra3_3d_build_preview_regression` 8/8、`cnc4_gdi_skirmish_regression` `errors=0`、`check-cross-economy` 225/225 0 错，有头实机预览观感待试玩确认。[更新记录](../iron_tide/docs/memory/SESSION_2026-12-03_MINING_STATION_OWN_RANGE.md)

- 苏联（RA3）建筑／防御建造线切换由底部下拉框改为顶部页签，置于右侧指令甲板「建筑／防御／步兵／载具／空军」分类页签正下方（图标网格上方），支持一键切换「自动」及各建造厂／粉碎起重机并实时显示占用与施工进度，切到单位页或收起甲板时自动隐藏。无头隔离回归 `ra3_crane_lanes` 33/33 通过，有头实机观感待试玩确认。[更新记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_CRANE_AND_SURFACES.md)

- 修复 RA3 双刃、米格、基洛夫以及 C&C4 奥卡和支援悬浮爬行者在空地待命时自动落地。保留双刃接送、米格机场起降和先锋炮艇盘旋。

- 调整 C&C4 与 RA3 高光处理，保留自然亮点、金属反光和阵营颜色。四图 28 组模型检查与 78 项光照、特效回归通过。

- 3D 战场不再绘制单位和建筑的红绿选中圈与悬停圈，其他提示保持不变。

- 3D 建筑按模型三角面响应鼠标，修复机场围栏外空地误选。寻路占地不变。后台替代网格回归 9 项通过，原局画面待复核。

- 补齐 C&C4 GDI 与 RA3 的 3D 战场光照。压低载具与飞机的过亮反光，保留 RA3 基地现有亮度和两作不同的材质表现。

**v0.38 · 粉碎起重机并行施工和建筑材质（2026-12-03）**　苏联建造厂与粉碎起重机各有建筑、防御两条独立施工线，调整建筑阴影、高光与阵营染色。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_CRANE_AND_SURFACES.md)

- 修复起义 3D 遭遇战高光过曝。建筑和载具接入地图环境光与云影，无调色表的地图取消额外日光提亮。四图后台实测，沙漠基地样区近白占比从 9.40% 降至 0.11%。

**v0.38 · 2D 地图深度性能优化与红警2矿柱误挂 3D 视口修复（2026-12-03）**　针对 2D 经典地图相对 3D 地图卡顿的问题完成实测剖析与三项独立滚动优化：① 修复 `Ra3MapStructure3D.attach_ore_node()` 漏检 `map_meta.json` 导致全量含矿柱 2D 红警2/尤复地图（如 `yr_isleland` 12 座矿柱）被误替换为 12 个无视口剔除的 `448×448 MSAA_4X` `UPDATE_ALWAYS` 3D 矿脉并每帧空转骨骼采样（原 Top 3 热点 `1,870.6 ms`）的缺陷，恢复原版 2D 矿柱贴图并为 `Ra3MapStructure3D._process()` 补齐树可见性与视口剔除；② 瘦身 `Battle._draw_hp_overlay()`（原 Top 4 热点 `1,753.2 ms`），加入世界空间保守视口 AABB 快筛、内联零调用空投判断并对满血无状态实体提前短路跳过 `hp_bar_rect()` 与视野查询；③ 瘦身 `Building._process()`（原 Top 2 热点 `3,729.1 ms`），缓存 `_is_cnc4_model`/`_is_r3s_crane`/`_is_r3s_building`、补 `special` 非空守卫与满电快退，并结合 `Battle._cam_view_rev` 实现离屏建筑动画 O(1) 剔除（实测 2D 矿点单层合批 C4 未降 Draw Calls 且 P95 退化已判退未合入）。在 `yr_isleland`（6 AI、270–292 单位、214 建筑、1600×900 Release 私有隔离桌面，关自动存档/Auto W）双档 30s 实测：1.0× 从 **61.4 → 86.9 FPS（+41.5%）**、P95 **29.08 → 23.88 ms**、Draw Calls **645 → 578**；1.5× 从 **63.3 → 92.0 FPS（+45.3%）**、P95 **28.43 → 23.22 ms**（≤ 33.33 ms）、Draw Calls **668 → 595**。Godot 4.7.2 无头 `--import` 0 报错，`world_health_batch_regression` **14,561/14,561**、`ra3_skirmish_ports` **15,528/15,528**、`native_ore_regression` **48/48** 均 0 失败；1.0× P95 尚未压入 16.67 ms 线（剩余主因 `FogOfWar.rebuild` 与 `HouseAI` 周期尖峰），有头实机多镜头平移手感与 2D 矿柱外观待试玩确认。[排查与实测记录](../iron_tide/docs/memory/SESSION_2026-12-03_2D_MAP_PERF_OPTIMIZATION.md)

- 起义苏联矿车使用独立矿井储量，满车基础收入 1000，枯竭后每趟 240。修复衔接车道时停车纠偏，补齐装矿、载矿和卸空显示。无限岛、火山岛各连续自动采矿超过 10 分钟，均交付 55 趟，未人工补矿。

- 红警 3 矿井可右键采集，矿车排队上托盘，装矿后回厂交付再返回。支持停靠中读档，散矿共用库存。无限岛和火山岛无头验证通过，三维动画待目检。

- 《起义》地图新增矿口吸附提示，苏联精炼厂自动转向矿口。开局预建矿场优先对齐可用矿口，玩家初始矿车由两辆调整为一辆。无限岛和火山岛自动采矿回款通过，红警 2 地图保留原规则。

- 修复大批单位和建筑贴片耗尽 OpenGL 实例参数缓冲区的问题。640 个贴片分 10 批启停特效后全部恢复，3D 状态回归 27/27。[修复记录](fixes/v0.38/README.md)

**v0.38 · 苏联最高机密协议（2026-12-03）**　暂停时可确认解锁，关闭面板后仍保持暂停。按钮使用界面音效，待确认的金框和有可用点数的入口会闪烁。两轮无头专项各通过 127 项，实际听感和画面待试玩。

**v0.38 · C&C4 GDI 全盘剩余机制与交互缺口补齐（2026-12-03）**　在完成全阵容语音与武器音效补齐后，对照 EA 官方 XML 一次性补齐 C&C4 GDI 剩余全部机制与交互缺口：修复区域队长跳崖喷射（`Command_GDIInfantryWFireJumpJets`）与推土机埋雷（`Command_GDIInfantryU_LayMines`）原生命令映射拼写，将 7 辆新增扩展地面载具（斯巴达/犰狳/犀牛/主宰/牧羊人/导体/推土机）注册入 `VehicleTracks` 地面履带/轮胎印；实装推土机前线免费筑堡、圣骑士反导开关、火鹰手动返航补弹、大天使 3 线增伤/独立 `cnc4_atk_debuff` 削弱光束切换，以及 GDI 工程师自动排雷与占领中立/敌方建筑不自毁；新增 `Cnc4DefenseSystems` 实装地下通道网络（`C4GDI_TUNNEL`）阵营共享双口跨图瞬移与摧毁/出售安全弹出、水晶护盾塔（`C4GDI_CRYSTAL_SHIELD`）半径 260 友军折射护盾光环与 6 秒无敌「停滞力场」、聚焦光束塔（`C4GDI_FOCUS`）EMP 瘫痪光束切换、猎鹰（`C4GDI_FALCON`）8 枚火箭弹幕齐射，并将防御建筑单体「强化装甲」与 HUD 操作按钮扩展至全部 6 座防御建筑（守护者/导弹塔/碉堡/地下通道/猎鹰/聚焦塔）。Godot 4.7.2 无头隔离 `--import` 0 报错、`check-cross-economy` 225/225 0 错、`cnc4_gdi_full_roster_regression` **844/844** 全绿通过；有头实机 UI 排版与长局手感待试玩确认。[详细清单与验收记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_GDI_FULL_GAPS_FIX.md)

**v0.38 · 维修机点选与水面波场（2026-12-03）**　支持对空单位手动攻击维修机，同一建筑的残骸分块互撞，内爆驱动二维水面折射和三维海面网格起伏。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_DRONE_PICK_AND_WAVES.md)

**v0.38 · 补齐全部战略支援释放瞄准 UI、3D 贴地预览、防穿透与正版 C&C4 GDI 支援面板原版全息大框（2026-12-03）**　修复玩家点击 C&C4 GDI 支援面板及在 3D 透视战场释放各类支援时缺少瞄准 UI 甚至直接穿透误释放的问题，并将支援面板底框与按钮换装为正版 C&C4 原版 GDI 全息 UI：① 修复 `Ra3World3DStage._point_over_hud()` 此前误调不存在的 `blocks_world_click()` 且 `hud.covers_world_pixel()` 漏掉 `_cnc4_powers_bar`/`_sw_sidebar`/`_protocol_bar` 导致点击左上角支援按钮直接穿透释放的缺陷；② 新增 `SupportTargetOverlay`，在 2D 高层级 `hp_overlay` 与 3D 舞台 `_overlay_2d` 统一渲染全部 15 项 C&C4 GDI 指挥官支援 + 轨道离子炮的贴地范围圈、呼吸脉冲环、子落点/布雷/空袭航线/雷达扫描预览、范围内受影响友/敌单位高亮环、十字准星、正立悬浮信息牌，以及已释放支援的活跃场域倒计时、打击预警收缩环、EMP 地雷、可接管残骸与斯巴达自动炮塔，并同步补齐 3D 舞台下 RA3 机密协议与 RA2/RA3 超级武器（含 2D 侦察机/伞兵）的贴地瞄准预览；③ 接通 HUD 顶部 `cmd_hint` 瞄准横幅、`BattleCursor` 专属支援光标（越界 `blocked`）与二次点击取消；④ 从正版 C&C4 `Apt.big` 提取 `TacticalHUDCommandModeBar` / `TacticalHUDMainCommandBar` / `StandardCommandButton` 原版 GDI 冰蓝全息刻度网格大框、切角槽位框、金黄扫描线瞄准框、蓝色闪电图标、冰蓝扫描线「收起」按钮与全息能量条至 `assets/cnc4/gdi/ui/powers_hud/`，并给 `Cnc4PowersBar` 标记 `ra3_skip` 解除 RA3 灰黑面板覆写、冷却数字改居中叠加不挤偏图标。Godot 4.7.2 隔离 `--import` 0 报错，无头回归 `ra3_soviet_protocols` **121/121** 及私有隔离桌面真机 GPU 回归 `support_target_ui_regression` **166/166** 全绿（0 ERROR/0 WARNING）并完成单帧目检；各阵营超武与 2D 战场多角度手操观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_SUPPORT_TARGET_UI_FIX.md)

**v0.38 · 恐怖机器人寄生颠簸（2026-12-03）**　3D 战场中，C&C4 和 RA3 载具受到恐怖机器人寄生伤害时会侧摇并回正，地面位置不变。隔离 GPU 回归 34/34 通过，抽测猎人和天启。

**v0.38 · 修复 3D 战场建筑毁坏弹坑米黄方形底色与磁暴线圈受损蓝影复验（2026-12-03）**　修复 `Ra3World3DStage._load_uprising_decals()` 将全不透明白底（65,536 像素 `alpha=255`）的 EA 正片叠底焦痕贴图 `soviet_heavy_scorch.png` 直接按 `TRANSPARENCY_ALPHA` + 暖色光照渲染、导致雪地图建筑炸毁后满地出现米黄色不透明正方形贴片的问题：新增 `_load_scorch_alpha_tex()` 执行精确白底去底（Color-to-Alpha）与 4px 边缘淡出，将两套弹坑材质调至中性色调（`Color(0.95, 0.95, 0.95, 0.92)`）并兼容 `.webp` 路径解析，且 `_sync_craters()` 避开 `ex_scorch01.webp` 中带绿草边缘的 3 格（`4/5/10`）防止雪地/城市地图色差；同步补测验证 `TESLA` 磁暴线圈在 45%/20% 血量下已由前序 `b._body_damage_frame()` 修正为正常破损帧 1/2（不再跳至帧 3 纯蓝阴影）。Godot 4.7.2 无头隔离回归 `ra3_stage_building_turret_regression` **72/72** 零报错通过；有头实机雪地弹坑融合观感待重启试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_3D_BUILDING_TURRET_FIX.md)

**v0.38 · 苏联维修无人机与内爆（2026-12-03）**　起重机独立派出三架维修机。水面内爆增加波纹、水雾和烟尘，建筑残骸按地面接触反弹或入水下沉。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_REPAIR_FLEET.md)

**v0.38 · 恢复 3D 透视战场 2D 建筑动画层、防空炮炮塔、全量 2D 特效并完成 2D→3D 全链路桥接修复（2026-12-03）**　修复玩家在 RA3 3D 透视地图游玩 2D RA2/YR 阵营时「2D 特效丢失、防空炮不见及建筑动画缺失」问题，并全面审计修复 2D→3D 桥接缺口：① 在 `Ra3World3DStage` 为全部 65 座含 `_ra2_anim` 的 2D 建筑补齐多图层公告牌动画渲染（恢复磁暴线圈 `TESLA` 电弧、雷达 `NARADR` 天线、维修厂 `NADEPT` 吊臂、电厂电球与核弹井 `NAMISL` 等全姿态超武隐藏底座及点选，补齐 `_ra2_is_wall` 墙体连接，并验证 `NAFLAK` 防空炮等 7 座独立炮塔建筑正常显示与旋转）；② 修复 2D 单位真实高度（`_visual_lift()` / 潜艇下潜 / 机场起降 / 伞兵 / 磁电抬升）、幻影坦克变树与间谍伪装、V3/无畏/台风巡航导弹仰俯图集、`sprite_grade` 亮度校准、离线变暗与 Bayer 屏门半透明（`alpha_scale`）、小精灵长宽比保护，以及 2D 建筑血条按可见顶边自适应（不再压住磁暴线圈等高建筑）、矿车矿石条、驻军格点、在建进度条、低电闪电警报与生产集结点虚线/旗标；③ 新增 `ra3_stage_2d_fx.gd` 并接入 `ra3_stage_feedback.gd`，补齐 3D 舞台缺失的 2D 死亡爆炸与飞散火球（`YrDeathFx`）、飞散载具残骸（`YrVehicleDebris`）、建筑受损燃烧火焰（`DamageFire`）、维修扳手、变卖逆建造、建筑废墟、苏联核弹升空/俯冲导弹（`SILO_MISSILES`）、闪电风暴乌云、心灵控制 32 段彩色连线、心灵探测预警线、鲍里斯激光、疯狂伊文炸弹/C4 倒计时、伞兵降落伞、巨型乌贼缠绕、空中单位地面投影阴影、攻击射程环/盲区环/技能范围环、磁电/尤里超武/飞碟光锥、破盾/EMP 冲击波、老兵与工坊武器特效及 2D 低血冒烟/EMP 电弧，同步还原 `Effects.Sparks` / `Effects.Impact` / `Effects.Beam`（`rail`/`rad`）样式；④ 修复 `ra3_unit_billboard_3d.gdshader` 在 `gl_compatibility`（`OUTPUT_IS_SRGB`）下二次伽马拉伸导致敌方 2D 建筑/单位房色重映射失效、全员变蓝的问题。Godot 4.7.2 无头 `--import` 0 报错，无头回归 `ra3_stage_2d_fx_regression` **11/11** 与私有隔离桌面真机 GPU 回归 **27/27**（0 警告 0 报错）全绿并通过单帧目检；全 65 座建筑低电/战损切换与海战潜艇/乌贼实机多角度手操待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_3D_STAGE_2D_FX_AND_BLDANIM_FIX.md)

- 战场单位和建筑实际回血时显示绿色「+」，补齐 3D 战场、GDI 维修区域和直接自疗的提示。连续回血刷新，最后一次回血后 1.15 秒内淡出，建筑维修扳手保留。无头维修专项 13/13、GDI 全阵容 810/810 通过，实际画面待确认。

**v0.38 · C&C4 全员 EA XML 数值对齐、狼式双炮管修复与三作全局跨作节奏重构（2026-12-03）**　根治 C&C4 狼式机甲打警犬仅跳 `1` 伤害（实扣 `1.41`、击杀 `19.4s`）及全仓跨作数值失衡问题：升级 `tools/cnc4/audit_port.py` 与 `compile_commander.py` 合并加载 `GlobalData/Weapon.xml` 等全局模板并覆盖全部 50 个 C&C4 对象，补回 `C4GDI_WOLF` 的 `FiringDuration=0.06s` 与并列双炮管齐射（同步接入 `C4GDI_DEFENDER` 双槽、`C4GDI_KODIAK` 三槽及全扩展名册 EA XML 武器数值，消除 C&C4 内部原型与扩展名册 3×–10× 战力倒挂）；在 `cross_economy.gd` / `data/cross_economy.json` 引入 3×3 全局跨作节奏矩阵 `pace`（同作恒 `1.0` 零污染），移除此前仅覆盖 6–17 辆 RA2 载具的 82 行残缺 `matchups` 补丁，并修正 `scout` RA3 参考血量（`30 -> 150`）、`C4GDI_WOLF`/`C4GDI_TITAN`（→`tank`）、`C4GDI_TALON`（→`light`）、`C4GDI_RHINO`（→`heavy`）、`R3S_DESOL`（→`support`）及 `miner` 等虚拟占位锚点；同步修复 `building.gd` C&C4 建筑与 `unit.gd` 副武器双重护甲乘算，以及 `cnc4_native_commands.gd` `CNC4Charge` 跨作来源与脉冲 BLAST 倍率缺失。`check-cross-economy` 225/225 零错、`compile_commander.py` 50 对象 0 差异，Godot 4.7.2 无头隔离回归 `cnc4_cross_fire` **143/143**（狼式打狗 `7.74`/齐射、`0.92s` 击杀；打大兵 `1.38s`；猎手打矿车 `24.13s` 对齐犀牛 `23.95s`）、`cross_economy_regression` **1052/1052**、`cross_armor_regression` **79/79**、`ra3_damage_adapter_regression` **23/23**、`yr_damage_regression` **1980/1980**、`cnc4_gdi_skirmish_regression` `errors=0`、`cnc4_gdi_full_roster_regression` **777/777** 全通过；有头三作长局混战手感待试玩确认。[审计与验收记录](../iron_tide/docs/memory/SESSION_2026-12-03_CROSS_PACE_AND_CNC4_EA_PARITY.md)

**v0.38 · 修复 3D 战场建筑与单位悬停/选中光环过大及向下偏心（2026-12-03）**　全面收紧 `Ra3World3DStage` 及 3D 技能/状态叠加层的地面选中与高亮光环：① 建筑改由 `building_selection_ring()` 按占地外接半径自适应（取消原 `6.0 * world_px_per_3d = 66.0` 固定大下限），同时将高塔（`GAGAP` `57→23.5`、`TESLA` `36→23.5`、`ATESLA` `34→23.5`、`GAROBO` `67→46.8`）、围墙/沙袋（`28.3→20.4`）与 `YAPSYT`（`40.3→23.5`）约束在真实底座内，RA2 SHP 公告牌建筑按夹紧后的底盘形心并随 `cam_yaw` 旋转居中；② 单位新增 `unit_selection_ring_radius()` 将下限从 `1.6 * world_px_per_3d`（`17.6`）收紧为 `0.75 * world_px_per_3d`（`8.25`），修复全部步兵/警犬/工程师此前套用坦克级大圈的问题（`E1`/`DOG` 降至 `8.4`，`C4GDI_ENGINEER` 降至 `10.8`）；③ `support_target_overlay.gd` 与 `ra3_stage_ra3_fx.gd` 受影响/赏金/辐射环统一复用 `actor_selection_ring()`。Godot 4.7.2 全表无头扫描 `b_oversized=0 u_oversized=0`，隔离回归 `ra3_stage_building_turret_regression` **82/82**、`ra3_infinity_isle_regression` **96/96** 全通过；有头实机多建筑/步兵编队与镜头旋转观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_3D_BUILDING_RING_FIX.md)

**v0.38 · C&C4 爬行者支持步兵 / 载具 / 空军三轨同时建造（2026-12-03）**　扩展 `Parallel` 并行生产逻辑至全部 C&C4 爬行者基地（`C4GDI_CRAWLER` / `C4GDI_CRAWLER_DEF` / `C4GDI_CRAWLER_SUP`），无需局外科技即可在「步兵」「载具」「空军」三个侧栏页签间同时排产、独立计容（每轨 9 项）、独立暂停与取消退款（防御系同时保留独立的「防御」建筑队列）；同步更新 `Building._tick_unit_queues()` 解除双轨限制、扩展 `is_cnc4_producing()` 与建筑脚下多轨叠排进度条、补齐爬行者收起变回 MCV 时的多轨已付资金全额退还，并在 `skirmish_tactics.gd` 按轨道扣减在途资金。Godot 4.7.2 无头隔离回归 `cnc4_gdi_skirmish_regression` `errors=0`（新增三轨并行下单/推进/暂停/取消/门洞出厂/满轨隔离与收起退款回归）、`joint_production_regression` 主进程与冷读档均 `failed=0`、`sold_production_regression` **110/110** 全绿零报错；有头实机三轨叠排进度条与多页签切换手感待试玩确认。[实现与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_PARALLEL_PRODUCTION.md)

**v0.38 · RA3 双视角支援、建筑状态与原版技能图（2026-12-03）**　接入 18 座苏联建筑和 6 套平台的分块残骸、支援机动画与内爆图集，补机场召回、起重机维修、苏联技能音效和两阵营的模式图标。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SUPPORT_AND_BUILDING_STATES.md)

**v0.38 · 修复 3D 战场哨戒炮等独立旋转炮塔建筑炮塔消失与受损错帧（2026-12-03）**　修复 `Ra3World3DStage` 建筑代理未渲染 `BuildingTurretArt` 炮塔图层、导致哨戒炮（`NALASR`）、防空炮（`NAFLAK`）、爱国者（`NASAM`）、法国巨炮（`GTGCAN`）、盖特机炮（`YAGGUN`）、科技前哨站（`CAOUTP`）与尤里矿场（`YAREFN`）在 RA3 3D 地图上仅剩底座不见炮塔的问题；同时修复受损建筑主体帧直接取 `art.dmg` 导致 `dmg=3` 建筑低于半血时越界跳到阴影帧的缺陷（改为复用 `Building._body_damage_frame()` 并同步建造动画 `_buildup_art` 期间自动隐藏炮塔），补齐 3D 相机旋转朝向同步、巨炮后坐力、盖特旋转、选框描边与点击炮塔选中。Godot 4.7.2 无头隔离回归 `ra3_stage_building_turret_regression` **58/58** 零报错通过；有头实机 3D 视角旋转与开火视觉贴合度待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_3D_BUILDING_TURRET_FIX.md)

**v0.38 · 古巴恐怖分子（TERROR）及油井/油桶自爆表现、音效与机制对齐原版（2026-12-03）**　修复古巴自爆兵与油井/油桶死亡爆炸的多项视觉、音效与机制偏差：① 按原版 `DeathWeapon` 规则统一去除死亡爆炸中错误压盖在爆炸主体上方长达 4.2 秒的巨大蓝紫慢速圆环 `RING1`（覆盖 `TERROR`、自爆 `FV`、油井 `CAOILD` 与油桶 `AMMOCRAT`/`CAMISC01`/`CAMISC02`，并移除天启死亡误播的炮口闪光 `APMUZZLE`），补齐 `TerrorBombWH` 与 `OilExplosionWH` 瞬时爆燃闪光，并让 `love_peace` 爱心爆破皮肤干净替换原版蘑菇云而不叠糊；② 按零售 `soundmd.ini` 补登仓库已有但长期漏注册的 `ExplosionBarrel`（`gexpbara/b/c.wav`）、`Explosion11`、`Explosion14` 等 6 组死亡音效至 `sound_specs.json` / `sfx_index.json` 与 `MININUKE.json`，彻底解决古巴自爆、油井/油桶及古巴英雄「燃芯」大自爆静音问题；③ 修复恐怖分子自爆/殉爆后仍在原地演 1.15 秒 `Die1` 中枪倒地尸体动画的问题，改为瞬间汽化消失；④ 收紧贴脸引爆逼近距离并按原版 `Warhead.detonate` 补齐 `TerrorBombWH` 与 `OilExplosionWH` 对多格建筑的逐格占地溅射伤害；⑤ 补齐盟军多功能步兵车（`FV`）载入恐怖分子（`CRTerrorBomb`）的自爆车机制，攻击与被击毁均单次引爆 250 伤并汽化乘员（修复此前无限连发小核弹不自爆的问题）。Godot 4.7.2 无头隔离回归 `terrorist_suicide_regression` **53/53**、`oil_footprint_regression` **135/135** 全绿零报错；有头实机画面节奏与扬声器混音听感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_CUBAN_TERRORIST_SUICIDE_FIX.md)

**v0.38 · 修复 3D 战场空军/两栖/滞空单位飞入深海「直接潜水」问题（2026-12-03）**　修复 `Ra3World3DStage` 在计算 3D 单位与水上模型高度时仅对 `is_naval` 启用水面基准 `water_y_3d`、导致 C&C4/RA3/RA2 空军飞离岸崖进入深海（海床 `-14 ~ -21`）后直接以海床为基准叠加飞行高度而潜入水下、以及两栖/滞空单位与水上 3D 建筑下沉贴海床的问题；统一新增 `_actor_uses_water_surface()` 覆盖海军、空军、两栖、气垫、滞空（跳跃/空降/磁力抬升）与水上建筑，两栖单位入水自动关闭海床贴坡保持水平浮于水面、上岸继续贴合陆地斜坡，并同步将 `cnc4_mining_drone.gd`、`cnc4_supply_display.gd` 与 `ra3_stage_projectiles.gd` 钳位至水面之上。Godot 4.7.2 无头隔离回归 `ra3_infinity_isle_regression` **96/96**（新增深海空军/两栖/跳跃 6 项断言，0 脚本报错）与 `cnc4_mining_regression` `errors=0` 通过；有头实机多机跨海观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_3D_AIR_WATER_DIVE_FIX.md)

**v0.38 · 战场血条定位（2026-12-03）**　C&C4 飞机起降时，血条随当前机身投影移动。支援爬行者展开后按建筑主体定位，弹药和护盾条共用血条锚点。无头位置回归 19 项通过，实机画面待确认。

**v0.38 · GDI 指挥官科技补齐（2026-12-03）**　接入进攻 3 项、防御 5 项、支援 7 项科技，已实装授权从 91 项增至 106 项。等级决定局外激活，局内仍需对应职业、科技前置与升级点。

**v0.38 · 修复 C&C4 绿色经验箱无法拾取并接通 3 级老兵晋升体系（2026-12-03）**　修复全部 C&C4 GDI 单位因缺少 `veteran` 配置导致 `Unit.can_gain_veterancy()` 恒为 `false`、从而完全无法拾取战场掉落的绿色经验箱（`VeterancyCrate`）且无法获得老兵晋升的问题；按 EA 官方 `ExperienceLevels.xml` 与 `AttributeModifier.xml` 为非爬行者 C&C4 单位打通 3 级老兵体系（1 级老兵承伤 90%、2 级精英承伤 80%、3 级英雄承伤 70% 且伤害 +10%，同步接入 3 级军衔徽章与满级吃箱回血 20%）；放宽 `cnc4_supplies.gd` 允许混战非 GDI 单位拾取绿色经验箱、允许携带水晶单位顺手拾取箱子、按单位体积适配拾取半径并补齐拾取中文飘字；按 `UpgradeCrate.xml` 在 `cnc4_supply_display.gd` 中仅对 GDI 进攻职业显示蓝色装备箱。Godot 4.7.2 无头隔离回归 `cnc4_gdi_skirmish_regression` `errors=0` 且 `cnc4_growth_regression` 新增 28 项经验箱/装备箱/老兵晋升断言全通过（0 引擎报错；原第 27 行随机试用前置断言待独立排查）；有头实机飘字观感与 3 级星标手感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_VETERANCY_CRATE_PICKUP_FIX.md)

- GDI 指令甲板只显示当前爬行者职业的单位和建筑，保留共用工程师、本系未解锁项和地图允许的采矿站。[验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_GDI_DECK_CLASS.md)

- C&C4 GDI 补齐双层灯光、原版镜面噪声、履带、受损遮罩、三座建筑施工、科迪亚克六挂点及大天使死亡模型。材质检查覆盖 50 个配置、134 个主网格和 10 个附加网格实例。[验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_GDI_MATERIAL_LAYERS.md)

**v0.38 · 修复 C&C4 GDI 全阵容（含工程师）漏语音与武器开火/命中音效及 RA3 苏联建造语音（2026-12-03）**　修复 `tools/cnc4/merge_gdi_roster_ext.mjs` 此前将 28 个扩展 GDI 单位/防御建筑（含 GDI 工程师）及 15 项指挥官支援技能的 163 条音频规格误写入 `data/cnc4_gdi.json` 顶层 `"audio"` 字段而非 `GameData` 读取的 `"sounds"` 字段导致整批静音的问题；从正版 C&C4 BIG 补提 41 个原版 WAV，补齐 GDI 工程师正常待机选中语音（`GUEngin_voiSelecta/b/c`）、工程师/突击队员/5 种区域步兵/战狼/利爪/棱镜/斯巴达/乳齿象各自专属原版阵亡语音（`VoiceDie`）、防御碉堡/飓风/区域执法者/锤头鲨/战狼/火鹰/犰狳/区域队长/大天使共 9 组缺失或误抽的原版武器开火与连射音效、12 个弹道/导弹/火炮单位与防御塔的命中爆炸音（`impact_sound`）、其余 8 个进攻系载具与 7 个防御建筑阵亡爆炸音及自动采集站（`C4GDI_MINING_STATION`）语音；同步补齐「精英工程师空投」落地语音、维修光束音效、乳齿象 4 发扫射后 3 发主炮音、帕拉丁点防反导激光音与斯巴达自动炮塔残骸开火音，并在 `Ra2Sfx` / `Building` 打通 RA3 苏联全 23 个单位 `voice.create` 建造完成语音兼容。Godot 4.7.2 无头隔离 `--import` `0` 报错，`cnc4_gdi_full_roster_regression` **810/810**（覆盖全 38 个 GDI 单位、13 座建筑语音与武器开火/命中音效及 15 项支援技能）、`cnc4_gdi_skirmish_regression` `errors=0`、`command_voice_regression` `0` 失败；有头实机混音听感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_GDI_ENGINEER_VOICE_FIX.md)

**v0.38 · RA3 苏联与盟军材质及苏联支援表现（2026-12-03）**　更新 47 个对象的主材质，恢复磁暴线圈充能电弧、机场灯和反应堆自发光，补入三维支援机、V4 分弹模型和真空内爆贴图。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_MATERIAL_AND_SUPPORT.md)

- RA3 三维地图逐段裁剪移动虚线，保留画面内的路线，屏幕边缘不再生成假目标。无限岛及移动命令无头回归共 143 项通过，原雪地图尚未目检。

**v0.38 · C&C4 开场未降落前基地提前显形与可多造爬行者基地修复（2026-12-03）**　修复 GDI（C&C4）开局与换系轨道空降中（`0.65s` 降落仓尚未触地前），3D 地图（`Ra3World3DStage`）直接显示完整 3D 爬行者基地、2D 地图仍绘制选框/血条/弹药护盾条及提前刷出开局护航单位/防御塔、MCV 形态空降无降落隐藏期，以及 `choose_cnc4_crawler_class()` 缺少非换系单爬行者重入守卫的问题；同时从 `data/cnc4_gdi.json` 产线与 `GameData` 生产目录/队列门控全链路移除 `C4GDI_MCV` / `C4GDI_MCV_DEF` / `C4GDI_MCV_SUP` 与 `C4GDI_CRAWLER*` 的重复制造入口（保留既有 MCV 按 `J` 收起/展开、局内换系与 15 秒损毁重构），杜绝每方多造爬行者基地。Godot 4.7.2 无头隔离 `--import` `0` 报错，`check-cross-economy` 225 项 `0` 错，`cnc4_gdi_skirmish_regression` `errors=0`（含单爬行者禁产/防重入双基地/空降期禁产与触地释放护航回归）、`cnc4_gdi_full_roster_regression` **186/186**、`cnc4_mining_regression` `errors=0`、`ra3_3d_build_preview_regression` **7/7**、`cross_economy_regression` **1049/1049** 均通过；2D/3D 有头实机空降观感衔接待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_SINGLE_CRAWLER_AND_DROP_HIDE_FIX.md)

**v0.38 · 苏联磁暴线圈与科技单位（2026-12-03）**　修复磁暴线圈待机白壳，补充机场舱门、真空内爆弹动画和原版音效。铁锤可替换副武器，V4 在飞行中分弹，双刃两组攻击独立计时。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_COIL_AND_TECH.md)

- 盟军、苏军、尤里的普通遭遇战由尤复小队脚本组织进攻。前三档按简单、中等、冷酷选队，后四档沿用冷酷并保留增强。取消 32 人强攻和补兵重新派遣。前三档取消额外开局资金、定时补贴和低人口补兵加速，虚拟精炼器按 0、2、4 座结算。[详情](../iron_tide/docs/memory/SESSION_2026-12-03_YR_SEVEN_DIFFICULTIES.md)

起义三维遭遇战恢复无损贴图，冰崖颜色、法线和高光恢复 1024 像素，修正透明边缘。[验收记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_CLIFF_LOSSLESS.md)

**v0.38 · C&C4 GDI 三系全 46 单位/防御建筑、15 项指挥官支援技能与核心机制补全（2026-12-03）**　从正版 C&C4 零售流完整补齐此前缺失的全部 28 个独特 GDI 单位与防御建筑（含通用 GDI 工程师、防御系推土机/斯巴达/枪骑兵/武装士兵/防御者/突袭者/穿山甲/队长/犀牛/巨兽与堡垒/地下通道/猎鹰/聚焦激光/天击/水晶护盾/轨道离子炮，以及支援系谢泼德/飓风/扳手/帕拉丁/锤头鲨/火鹰/音速指挥车/雷头/大天使/科迪亚克，达成 46/46 GDI 授权单位与建筑全可生产/建造），提取真 3D 骨骼模型、动画、PBR/破损贴图（150 张新增 3D 贴图开启 Mipmap）与原版语音/武器音效，并完成跨作经济登记；新增全部 15 项 GDI 指挥官支援技能（`SpecialPower_GDI_*`）与轨道离子炮超武（`Cnc4PlayerPowers` + `Cnc4PowersBar` 能量池/冷却/原版 `GDI_SP_*.png` 图标/2D 与 3D 选点释放/AI 自动施放/存读档持久化）；补齐乳齿象移动 4 发扫射与独立防空/反地导弹舱、猛犸嘲讽激光强拉仇恨、重型载具后备系统残骸工程师接管复活与斯巴达自动炮塔残骸、以及带 `cnc4_cliff_climb` 单位的原生悬崖接缝攀崖机制（隔离普通单位寻路缓存）。Godot 4.7.2 无头隔离 `--import` `0` 报错，`check-cross-economy` 225 项 `0` 错，无头隔离回归 `cnc4_gdi_full_roster_regression` **186/186**、`cnc4_gdi_skirmish_regression` **757/757**、`cnc4_commander_screen_regression` **30/30**（已实装 89 项）、`cross_economy_regression` **1049/1049** 全绿零报错，并完成私有隔离桌面 1600×900 真实 GPU 关键帧目检；不含剩余 18/39 项局内单位研发升级，地下通道跨口瞬移乘员交互与长局多系混战手感待后续完善与试玩确认。[来源与验收记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_GDI_FULL_ROSTER_AND_POWERS.md)

**v0.38 · RA3 苏联科技线（2026-12-03）**　新增 12 个单位、6 座建筑。苏联战车工厂可生产已有的收割者、磁暴坦克和天启。米格使用独立机位，铁幕和真空内爆弹可在侧栏施放。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_TECH.md)

**v0.38 · 红警 3 3D 战场完整接入《起义时刻》原版海水渲染管线并修复全 50 图零高光地形条纹（2026-12-03）**　对照正版《起义时刻》1.1 渲染脚本与零售流（`InGame.scrape`、`Ocean.fx`、`OceanDisplacement.fx`、`UnderwaterDeferred.fx`、`CommonUnderwater.fxh`、`WaterReflection.scrapeh`、`RotateEnvironmentMap.fx`、`W3DMesh:FXOCEANRA3`），补齐 `Ra3World3DStage` 此前缺失的核心水体链路：在 `_shared/ea_fx/` 无损补导完整 RGBA `octave3_nrm.png`（恢复 Alpha 静水波浪高度场）、`fx_depth_lut.png`（128×128 RGBA 水深吸收与焦散衰减表）、`fx_caustics.png`（256×256 RGBA）及 HDR `fx_ocean_cubemap_strip.png`（6 面 `A16B16G16R16F` RGBM 无损编码）；在折射通道新增 `ra3_underwater_deferred_3d.gdshader` 实现逐像素 `FXDepthLut` 水下染色与 66° 日光投影三通道色散焦散；反射相机改用纯黑独立环境并屏蔽天空穹顶与水下静态物件（珊瑚/沉船/礁石），消除浅海发白雾带与水下杂影串镜；新增 `ra3_ocean_disp_static.gdshader` + `ra3_ocean_disp_blur.gdshader` 实时 512×512 乒乓 21-tap 可分离波浪位移场（16-bit 波高打包消除 8-bit 台阶），并按 `Ocean.fx` `VS_HIGH`/`PS_ULTRAHIGH` 与 `FXOceanRA3` 实测常量重写 `ra3_ocean_uprising_3d.gdshader`；同步修复 `_apply_map_color_grade()` 共享查色表回退、禁用海底陆崖 `cliff_uv` 重投影，并以 WebP `exact=True` 从正版 `Terrain.big` 重建全部 50 张 RA3 地图 `terrain_albedo_atlas.webp`（1,756 槽 0 缺失），彻底根除哑光地表（Alpha=0）被压缩成水平彩色条纹的问题。Godot 4.7.2 无头隔离 `--import` 0 水体报错，私有隔离桌面 RTX 5060 Ti 真机 GPU 回归（折射/反射/查色表/水网全通过，水体反射 0.48 ms、折射+水下延迟 0.62 ms、整帧 P95 6.17 ms）与海岸/深海双机位实拍目检确认画质显著对齐原版；舰船尾迹动态波浪粒子、其余 49 图逐图目检与原版同机位对照待后续验证。[逆向对账与验收记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_OCEAN_UPRISING_PIPELINE.md)

**v0.38 · 全部 50 张红警 3 地图补齐兼容露天矿堆与矿井旋转圆盘（2026-12-03）**　将原先仅对《红警3 · 无限岛》硬编码生效的矿井精准原版朝向、背面 9 格兼容金矿/宝石堆（`MultiMeshInstance3D` 真 3D 发光矿堆 + 统一存量扣矿）与 `OreTurntableAndCrane` 旋转托盘圆盘及双爪抓斗全面推广至全部 **50 张 RA3 官方多人遭遇战地图（621 座矿脉）**：为 49 张非无限岛地图的 `data/maps/ore/ra3_*.json` 写入精确零售坐标与朝向 `ra3_ore_sites`（同步更新 `bake_ra3_skirmish_map.py`），并补齐 `ra3_fire_island/structures/nb_orenode/mechanism.json` 与 `_shared` 回退；泛化 `isle_ore.gd`、`native_maps.gd`、`native_ore.gd` 增加地形感知智能候补选格（优先矿井背面 `PATCH`、遇悬崖/海岸/建筑/出生点时自动沿侧翼平地补足满编 9 格并避开正前方精炼厂泊位通道）；解除 `ra3_world_3d_stage.gd` 首帧后包围盒刷新（`_refresh_ore_visibility`，彻底消除新图矿井右侧黑色空坑）与 `_sync_ore_piles` 的单图限制，并补充浅滩/海面高度下限保护适配《海沟战壕》与《工业强权》。Godot 4.7.2 无头隔离回归 `ra3_infinity_isle_regression --mine-only` **210/210** 零回归、`ra3_skirmish_ports` 全部 50 图无头 **15,528/15,528** 与私有隔离桌面 RTX 5060 Ti 真实 GPU 3D 验收 **50/50 全部 0 失败**（逐矿验证 9 格兼容矿、真 3D 矿堆高程、`OreTurntableAndCrane` 骨骼圆盘与 `set_ore_docking` 枢轴旋转），并完成 `ra3_fire_island` 单帧矿区近景特写目检确认旋转圆盘、抓斗与 3D 兼容金矿堆均清晰可见；50 图全量有头实战双阵营多车混采与精炼厂贴靠停靠长局表现待试玩确认。[交接记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_ALL_SKIRMISH_MAPS_PORT.md)

**v0.38 · 苏联指挥官协议（2026-12-03）**　遭遇战选择苏联 (RA3)，点击战场左下角的原版苏联经验表打开 3×5 协议树，预选后确认，主动技能显示在左侧。开局 1 点，每局最多解锁 10 项，支持主动施放、AI 和读档。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_PROTOCOLS.md)

**v0.38 · C&C4 与 RA3 战场模型尺寸校准及资产体积全面瘦身（2026-12-03）**　同步完成「战场模型/碰撞体积」与「磁盘资产体积」双维度优化：新增 `CrossScale`（`scripts/rules/cross_scale.gd`）并校准 42 个 C&C4 / RA3 单位与建筑的 3D 视觉比例及 `frame_size`（消除爬行者、守护者塔及 RA3 T1 战车厂/矿场/兵营/围墙/炮台溢格穿插，C&C4 猛犸/乳齿象与爬行者保留约 +10%~15% 压迫感），同时按体系自动分流碰撞半径——纯 C&C4 / 纯 RA3 同体系对局完整保留原碰撞，跨作混战自动启用对齐 RA2 的 `cross_radius`；新增 `AssetIO`（`scripts/core/asset_io.gd`）统一承载 `ITGZ` 压缩 JSON 容器（`*.json.bin`）与 `.webp` / `_shared/textures/` 透明回退，完成 P1 跨目录去重与离线索引清理（`-215.76 MB`）、P2 1,482 个模型/动画/高度图 JSON 压缩（`322.85 MB → 34.28 MB`）及 1,418 个 48kHz 音效降采样为 22.05kHz 单声道 WAV（`218.41 MB → 98.34 MB`）、P3 472 张大型 RA3 地形与漫反射图转 WebP（`700.58 MB → 106.40 MB`，保留全部法线/Splat/AO/遮罩原图），使 `assets/cnc4` 从 `146.01 MB → 49.73 MB`（`-65.9%`）、`assets/ra3` 从 `1,538.43 MB → 715.58 MB`（`-53.5%`）、`assets/maps/yr/ra3_*` 从 `334.29 MB → 41.28 MB`（`-87.7%`），全仓 `assets/` 净省 **`1,209.34 MB`**。Godot 4.7.2 无头隔离 `--import` `0` 报错（全仓孤儿 `.import` 为 `0`），`check-cross-economy` 0 错，`cross_scale_regression` **24/24**、`ra3_infinity_isle_regression` **77/77**、`ra3_soviet_t1` **388/388** 与 `cnc4_gdi_skirmish_regression` `errors=0` 全通过；三作混战有头同屏观感、WebP 近景目检及打包成品体积待实机确认。[实测账单与交接记录](../iron_tide/docs/memory/SESSION_2026-12-03_CROSS_SCALE_AND_ASSET_SIZE_OPT.md)

v0.38 · **远征 · GDI 援军档案**　八位联络人有了独立通讯头像和专属任务。完成委托并赢下本关收录一章，在「支线百科 → GDI 援军」可查看人物档案、任务说明和求援、赴约对话。每人八章，共 64 章，跨周目保留。

**v0.38 · 修复 IFV 英雄晋升装配空键脚本报错与扩展模式卸载回归 6 项失败（2026-12-03）**　修复 `Unit.equip_hero_cards()` 在 `bonuses` 缺键时直接访问 `bonuses.attack_bonus` / `bonuses.defense_bonus` 触发 `SCRIPT ERROR` 中断技能重装的问题（改用 `.get(..., 1.0)` 对齐 `_apply_passive()`）；同步核实扩展模式下首辆载客 `FV` 晋升英雄「银片」升至 3 星精英后卸载已正确恢复精英导弹 `HoverMissileE`，更新 `allied_abilities_regression.gd` 按实际星级比对空车导弹并在第二辆普通 `FV` 补验 0 星卸载恢复 `HoverMissile`。Godot 4.7.2 无头隔离 `--import` `0` 报错，`allied_abilities_regression` **240/240**、`logistics_regression` **206/206** 全绿零报错。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_IFV_UNLOAD_REGRESSION_FIX.md)

**v0.38 · 肉鸽远征接入 39 张红警 3 真 3D 地图（2026-12-03）**　在原有 5 张 2 人 RA3 地图基础上，将本轮新移植的 **34 张全出生点陆路互通 RA3 地图**（12 张 2 人、4 张 3 人、13 张 4 人、1 张 5 人、4 张 6 人）正式接入肉鸽远征（`scripts/expedition/campaign.gd`），合计 **39 张 3D 地图**覆盖全部 7 种地貌标签并首次进入多敌阵营与友军基地支援路线（37 张经实测支持盟军船厂与驱逐舰部署，2 张内陆战区 `ra3_grinder_gulch`、`ra3_desolation` 自动保留舰队进预备队）；排除 11 张跨海/孤岛/纯海图避免远征前期纯陆军任务卡关；同步优化 `field_operations.gd:find_site()` 扩圈回退，确保大湖与密集城区地图也能稳定生成「GDI 加密中继站」等战场支线。Godot 4.7.2 无头隔离回归 `expedition_3d_maps_regression` 覆盖全部 39 张图 **1824/1824** 全通过（含 2048 种子全图自然抽取、多阵营/援军席位校验、船厂/舰艇实机部署、中继站、3D 镜头定位与进度存读档），`expedition_field_operations_regression` **1255/1255**、`expedition_income_regression` **66/66** 零失败；3D 实机界面观感与多章完整游玩体验待试玩确认。[远征 3D 地图交接记录](../iron_tide/docs/memory/SESSION_2026-12-03_EXPEDITION_3D_MAPS.md)

**v0.38 · 兵种克制极简低占空提示与全阵营实时反馈（2026-12-03）**　在不新增面板、不拉高侧边栏与不遮挡战场视野的前提下打通全阵营（RA2 / 尤复 / RA3 / C&C4）兵种克制认知链路：`CombatMath` 将 11 类底层护甲收口为「步兵 / 轻甲 / 重甲 / 建筑 / 空中」5 大直觉目标并剔除 `special_1` / `special_2` 噪点，聚合主武器、防空副武器（`anti_air_weapon`）与部署武器；战场光标新增零延迟右上角微标（强克绿 `▲` / 刮痧红 `▼` / 不可打灰 `✕`），悬停铭牌缩短至 `0.14s` 并升级为极简两行（敌军护甲短词 + 单选精确倍率或混编人数汇总 `▲2 ▼3` / `▲1 ✕4`，伪装敌军同步隐藏防泄密）；右侧生产 Cameo 仅加右下角极简定位色点，悬停敌军时自动以 2px 绿框高亮可反制兵种并保留 3 秒移鼠点击记忆；`ProductionInspector` 置顶单行彩色攻防摘要条且保持原高度不变。Godot 4.7.2 无头隔离回归 `counter_feedback_regression` **95/95**、`cross_armor_regression` **79/79**、`production_sidebar_regression` **265/265** 均零报错通过，有头实机微操观感与 3D 战场角标手感待试玩确认。[实现与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_UNIT_COUNTER_UI.md)

v0.38 · **远征后期周目 · GDI 开局援军**　从第 6 周目起，八名 GDI 进攻系联络人分批登场。地面部队守住联络点 20 秒并赢下本关，获得 500 指挥官经验，绿色 AI 小队将在 2～4 关后开局赴约。无需建造，不发生产许可，不占编制或基地席位。

**v0.38 · 《红警3：起义时刻》全量 50 张官方多人遭遇战地图移植（2026-12-03）**　在原有 5 张起义遭遇战地图基础上，批量补齐移植正版 `MapsMultiplayer.big` 全部剩余 45 张官方多人遭遇战地图（`map_mp_*`，不含战役、教学及指挥官挑战单人变体），现全游戏已收录全部 **50 张 RA3 遭遇战地图**（18 张 2 人图、5 张 3 人图、21 张 4 人图、1 张 5 人图、5 张 6 人图，完整适配 2–6 人多人选位）；新增 `assets/ra3/skirmish_3d/_shared/` 共享 3D 资产池与运行时回退（去重复用 `ea_fx`、`ea_decals`、3D 建筑、W3D 道具与贴图，将全 50 张地图总占用压缩至 `950.7 MB`、新增单图均仅约 `10 MB`）；升级 `resolve_terrain_tga()` 接入 EA 官方 `Terrain.xml` 查表实现 50 图 0 缺失 TGA，补齐 `StandingWaterAreas` 多边形水域精确裁切（适配 5 张 14–26 点局部湖泊/运河图），新增 **退伍军人学院（`RA3_VETERANCY`）**（占领 1/2/3 座新造单位自动晋升老兵/精英/英雄）与 **科技机场（`RA3_AIRPORT`）**（占领后每秒自动维修己方空军 2% 最大生命）两座科技设施及真 3D PBR 模型；修复 3D 透视战场高山地形射线拾取上限硬编码 `10.0`、水面反投影高度不一致与紧邻提基草屋被误过滤三处缺陷。Godot 4.7.2 隔离 `--import` `0 ERROR`，45/45 静态地形拉伸检查 `check=0`，全图斜坡审计 `101 maps / 90 native / 0 failures`，全量 50 张图无头回归与私有隔离桌面真机 GPU 3D 验收 **50/50 全部 0 失败**（含战争迷雾 120/120），原版实机同机位观感、全部 50 张图多视角人工目检与 6 人满编长局平衡待试玩确认。[全量清单与交接记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_ALL_SKIRMISH_MAPS_PORT.md)

**v0.38 · 苏联 T1 移动与混音（2026-12-03）**　牛蛙和勘探车接入 9 段原版履带录音，按 XML 调整动作与技能音量，验证水陆切换、停车和施工停声。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_T1_MIX.md)

**v0.38 · C&C4 导弹滞留地面与敌方自动采集站空降我方基地修复（2026-12-03）**　修复齐射目标中途阵亡释放后，在途 C&C4 导弹/加农弹在 `projectile.gd:_explode()` 执行 `target is ForceFirePoint` / `target is Unit` 时因已释放实例抛错中断、未调用 `queue_free()` 而永久滞留地面（尤其停在掉落绿箱子旁）的问题，并加固 `cnc4_commander.gd` / `cnc4_supplies.gd` 的同类 `is_instance_valid` 守卫；同时为 `C4GDI_MINING_STATION` 补齐战争迷雾视野校验，并将防敌方空降我方老家的限制收敛到 AI 扩矿选址（`expansion_site()` 避开未战败对手主基地 `720` 范围、无驻守敌方半场及敌方存活建筑 `520 + 半径`），取消对玩家/手动部署的「附近有敌方部队/敌方建筑」近距禁建拦截（保留常规占地重叠与战争迷雾校验）。Godot 4.7.2 无头隔离回归 `cnc4_gdi_skirmish_regression`、`cnc4_mining_regression`（含敌方部队/建筑旁允许部署、无限岛 6 轮扩矿不入玩家基地、战争迷雾禁盲放断言）均 `errors=0` 且 `ra3_3d_build_preview_regression` `7/7` 零报错，有头长局实战观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_PROJ_STUCK_AND_MINING_BASE_FIX.md)

**v0.38 · 苏联 T1 动作音效（2026-12-03）**　新增 28 个原版主事件、8 个叠加声层，覆盖水陆移动、施工展开、矿场托盘和机械臂。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_T1_ACTION_AUDIO.md)

**混战造价校准**　跨作普通伤害按兵种、基础血量和造价换算，保留同作原规则。新增单位纳入目录检查和预算对照。同价犀牛与猎手已通过首轮对射校准，异价组合仍有预算档位偏差。[实测与限制](../iron_tide/docs/memory/SESSION_2026-12-03_CROSS_ECONOMY.md)

v0.38 · **远征支持五张红警 3 地图**　无限岛、火山岛、工业强权、雪地水库和研磨峡谷加入新路线。五图均为双人地图，安排在单敌、无友军基地的路线。前四张允许部署海军，研磨峡谷保留舰队。3D 战场接入主支线目标圈、进度、追踪和镜头定位。

**v0.38 · RA3 3D 地图选择圆圈与移动单位满帧率插值同步（2026-12-03）**　修复起义 3D 透视地图（`Ra3World3DStage`）中绿色选择圆圈、移动单位、血条与移动指令虚线因直接读取 15 Hz 逻辑坐标导致“圆圈帧数跟不上”的问题：为 `Ra3World3DStage` 全渲染链路接入 `Unit.motion_pose` 物理帧间插值（`actor_visual_position` / `unit_visual_hull` / `unit_visual_turret`，暂停与非运行态自动冻结），同步平滑 `MovementOrderPreview` 路线起点，提前 `Unit._physics_process` 位姿快照消除部署早退残影，并预计算 `draw_ring` 64 段单位圆与相机背后分段跳过以降低多选绘制开销。Godot 4.7.2 无头隔离验证 `ra3_infinity_isle_regression` **77/77**（含新增 7 项插值与圆环专项断言）、`unit_presentation_regression` **0 失败**；高刷新率有头实机飞行观感待试玩确认。[排查与验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_3D_RING_INTERP_FIX.md)

**v0.38 · 苏联 T1 跨岸与施工（2026-12-03）**　修复 GPU 实例溢出，补齐技能条件、建筑展开、工厂门和矿场托盘回位。八种两栖单位通过入水和返岸验证。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_T1_SHORE.md)

v0.38 · **C&C4 指挥官快速养成**　GDI 遭遇战完赛基础 1500 经验，胜利另加 500，增加表现、难度和前三局奖励，结算逐项显示。可试用一名本局科技可达的未解锁兵种。肉鸽远征增加「GDI 加密中继站」，累计控制 20 秒并获胜后获得 500 指挥官经验。远征新路线只选已有地形定义的地图。

**v0.38 · 苏联 T1 水陆采矿（2026-12-03）**　两栖矿车可上岸采矿、返回水上矿场卸矿，按原版 XML 用时 2 秒。海岸、海岛和干热地图均连续完成两趟。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_T1_ECONOMY.md)

**三作混战克制**　保留各作同作战斗规则。C&C4 区分红警主战坦克、超重型单位和基地车，单选悬停显示护甲倍率。RA3 对 GDI 使用对应目标模板。[验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_CROSS_ARMOR.md)

- **3D 战场目标变色与残影**　统一 3D 战场补齐超时空冻结与消隐、时空裂隙双残影、鲍里斯空袭标红、C4 脉冲红闪、百合子念力蓝边和爆破瞬间增亮。状态按目标独立显示，解除时恢复原色，爆破不延迟死亡判定。[测试范围与既有失败](../iron_tide/docs/memory/SESSION_2026-12-03_3D_STAGE_STATUS.md)

**v0.38 · 苏联 T1 技能音效与画面（2026-12-03）**　接入 20 个原版音频事件，增加燃烧瓶火焰、磁力地雷闪光、战熊声波与黄貂鱼电弧。[来源和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_T1_FEEDBACK.md)

**v0.38 · 3D 透视战场全武器攻击特效修复（C&C4 + RA3 + RA2/YR）（2026-12-03）**　排查并根治 RA3 3D 透视战场（无限岛等 5 张起义 3D 地图，`Ra3World3DStage`）中 C&C4、RA3 与 RA2/YR 攻击特效退化为默认米黄圆球、激光变白细线、加色火焰出黑底方块及 RA3 专属特效被 2D 裁切隐形的问题：新建 `ra3_stage_projectiles.gd` 在 3D 场景直挂 C&C4 原版 3D 弹体（磁轨炮弹 `FXGDICANNON`、3D 导弹 `GDIROCKETMEDIUM`+3D 点光、新月声波弹 `FXSONICPROJECTILE`、交叉 3D 机枪曳光条 `FXTracerGDI`）、RA3 能量球与苏联 T1 燃烧瓶/磁力地雷发光 3D 弹体并彻底停用默认球体代理；泛化 `actor_muzzle_pose_3d()` 兼容全部 C&C4 17 单位/5 建筑（23 把武器）及 RA3 扩展单位/幻影坦克真实 3D 炮口骨骼；在 `ra3_stage_feedback.gd` 恢复 `Cnc4LaserNode` 原版双纹理卷动激光着色器（自动回收防 RID 泄漏）、加色零黑底火光与 RA2/YR SHP 弹体/尾迹/锯齿电弧/技能光环/飘字/3D 死亡演出；新建 `ra3_stage_ra3_fx.gd` 全量补齐幻影棱镜与 3D 隐形罩/受损烟火、磁暴螺旋闪电、天启主炮/爆炸/磁力鱼叉/研磨火星、收割者 3D 火箭榴弹与烟火/焦痕、未来坦克 3D 中子炮与双束暴乱光束、先锋武装炮艇 3D 质子炮/爆炸/机炮曳光/坠机火球、苏联 T1 燃烧瓶烈焰（同步修复 2D/3D `FXFireScroll.png` 黑底）/磁力地雷/黄貂鱼水脉冲/战熊咆哮及百合子念力特效，并解除 3D 舞台下的 2D 视口裁切与 `is_visible_in_tree()` 误停更。Godot 4.7.2 无头 `--import` 0 报错、`cnc4_gdi_skirmish_regression` `errors=0`、`ra3_soviet_t1` **383/383 全绿**，未激活私有隔离桌面真机 GPU 回归 `cnc4_3d_stage_fx_regression` **12/12** 与 `ra3_3d_stage_fx_regression` **18/18** 全绿且完成全武器族同屏单帧目检（0 黄球、0 黑框），3D 多角度连续混战与其余 4 张起义地图实机手感待试玩确认。[交接记录](../iron_tide/docs/memory/SESSION_2026-12-03_3D_STAGE_ATTACK_FX.md)

**v0.38 · 3D 透视战场真 3D 建造与展开预览补全及起义式按住左键拖动旋转（2026-12-03）**　修复 3D 透视战场（《红警3 · 无限岛》等 `Ra3World3DStage` 地图）建造建筑（如 C&C4 GDI 自动采集站、防御塔、经典 RA2/YR 建筑）与基地车/爬行者展开（`mcv_site`）缺少建筑预览的问题，并将 2D/3D 战场可旋转建筑的朝向控制由原 `R` 键改为《红警3：起义时刻》同款「按住鼠标左键锁定落点并拖动鼠标调整朝向、松开左键落成、按住期间右键/Esc 取消」交互；新建 `ra3_build_preview.gd`，在 3D 场景直接渲染半透明绿/红真 3D 模型幽灵（C&C4 / RA3 苏联 T1 建筑复用骨骼静态展开态，拖动旋转时显示贴地旋转指引环、锚点至指针方向线与放大朝向箭头）与经典 2D 建筑阵营色公告板幽灵，并在 2D 叠加层按 3D 地形/水面高度贴地投影真实 `foundation` 格网、四角标、自动采集站 `300` 采矿范围圈、爬行者维修光环、青/绿建造领地边界及中文选址原因说明，同步修正 `BuildRangePreview` 与放置光标在锁定旋转与 3D 地图上的坐标对账。Godot 4.7.2 无头 `--import` 0 报错、`cnc4_mining_regression` 0 失败、新增 `ra3_3d_build_preview_regression` 无头 `7/7` 与未激活隔离桌面真机 GPU **`25/25`** 全绿（`0 ERROR / 0 WARNING`，含 `KEY_R` 停用、按住左键锚定旋转、右键取消不误建与松开左键按旋转朝向落成断言）并完成四象限实拍目检；其余 4 张起义 3D 地图及连墙/水上船坞拖拽手感待有头试玩确认。[验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_3D_STAGE_BUILD_PREVIEW_FIX.md)

**v0.38 · 苏联 T1 切换技能（2026-12-03）**　动员兵和防空步兵切换装备需 1 秒。燃烧瓶可影响一名驻军，磁力地雷随目标移动，静滞中的载具仍能还击。[XML 对照和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_T1_MODES.md)

**v0.38 · 3D 透视战场 2D 单位脚底锚点、悬停/点选对齐与全员描边恢复（2026-12-03）**　修正 3D 透视战场（`Ra3World3DStage`）中 2D 公告板步兵（如重装大兵 `GGI`、大兵 `E1`、狙击手等）因硬编码 `anchor_y = 0.34` 与透明留白放大前推导致精灵浮空、血条压在脚下、地面选中圈与判定点明显偏下的问题；按 `RA2Art` 内容脚底锚点精确对齐单位/炮塔/建筑贴地位置与头顶血条，并将 `battle._pick_at` / `_pick_enemy_at` / `_pick_building_at` 与左键单击统一接入 3D 屏幕空间像素/3D 凸包拾取；同时恢复 3D 战场缺失的轮廓描边（2D 公告板采用硬件深度去缝 `next_pass`、3D 模型采用共享 `World3D` 专属图层透明剪影 + 屏幕空间 8 邻域外部边缘提取，严格对齐己方金黄 / 友盟纯白 / 集火鲜红 / 选中亮绿规则且零车身内部污染）。无头无限岛回归 `70/70`、私有隔离桌面真机 GPU `--compat-only` **`258/258`** 与 `--west-only` **`48/48`** 全绿且 `ERROR_COUNT=0` 并完成实拍目检，有头多角度混战手感待试玩确认。[交接记录](../iron_tide/docs/memory/SESSION_2026-12-03_3D_STAGE_BILLBOARD_PICK_FIX.md)

**v0.38 · 苏联 T1（2026-12-03）**　牛蛙乘员从载具沿弧线飞至落点上方再开伞，飞行中读档可继续。修正镰刀跳跃和乘员的模型高度。[验证记录](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_T1_038.md)

## v0.37 · 2026-12-02

**v0.37 · 苏联 T1 技能与施工（2026-12-03）**　接入 11 个主技能、现场施工、水陆速度、矿场托盘与机械臂，校正 RA2 地图朝向。[XML 对照和验收](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_T1_XML.md)

**v0.37 · 无限岛崖顶草地融合（2026-12-03）**　陆崖和海崖顶部沿用周围地表纹理与云影，保留小石块和岩壁细节。

- 2026-12-03 修复起义五图三维迷雾接口错误，统一地表、水面、道路和景物的视野遮罩。建筑在视野外保留最后所见外观，光束和枪火按视野显示。沿用大厅开关与原有侦察时长。

- 2026-12-03　新增苏联 (RA3) 遭遇战阵营、基地车展收、海陆生产和 AI 初期建设。专项 203 项通过，22 个模型通过 GPU 出图检查。原版技能与施工表现仍有差距。[交接](../iron_tide/docs/memory/SESSION_2026-12-03_RA3_SOVIET_T1.md)

- 2026-12-03　起义遭遇战扩至五图，新增 82 座驻军民居和 11 座分类恢复科技设施。修复骨骼建筑在高地的显示、路径与选中圈贴地、三维攻击表现。五图回归 241 项、无限岛专项 117 项通过。海底矿场仍仅作景观。

- 优化 **尤里精神控制车（脑车 `MIND`）自动索敌与电脑 AI 控制逻辑：控满 3 个自动停手防自爆、优先心控高价值健康载具**（[allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd)、[head_games_weapons.gd](iron_tide/scripts/units/head_games_weapons.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[tactical_targeting.gd](iron_tide/scripts/core/tactical_targeting.gd)、[skirmish_operations.gd](iron_tide/scripts/world/skirmish_operations.gd)、[mastermind_ai_regression.gd](iron_tide/tests/mastermind_ai_regression.gd)）：
  - **控满 3 个自动停手，保留玩家手动过载**：在 `AlliedAbilities` 新增 `MASTERMIND_SAFE_LINKS = 3` 与实时有效心控计数 `active_mind_links_count()`；玩家与电脑脑车控满 3 个后，自动索敌、攻击移动和自动反击均自动停手，不再把第 4、5 个目标控到把自己过载烧死；当受控单位阵亡或解控导致链接降到 3 个以下时立刻自动恢复补控；玩家仍可手动右键点选第 4+ 个敌方目标主动过载，控完后自动恢复停手不续控第 5 个；电脑 AI 脑车在 `valid_weapon_target()` 及全部 AI 调度入口统一控满即停，杜绝电脑脑车自爆。
  - **高价值健康目标优先索敌**：修复通用击杀评分（残血/低血优先）导致脑车放着满血重坦去控贴脸残血大兵的反效果；在 `TacticalTargeting` 为脑车实装专用心控价值评分 `mastermind_target_value()`（综合造价、非步兵载具加权、血量健康度与坦度、武装状态与星级，且保持射程内永远优先于射程外与剪枝上界不变量），并同步接入电脑遭遇战调度 `SkirmishOperations.preferred()`。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` 0 报错；新增 `mastermind_ai_regression.tscn` **23/23 全绿**，既有 `yr_mind_control_link.tscn` **18/18** 与 `mind_control_color_regression.tscn` **54/54** 全绿（合计 **95/95，0 失败 0 报错**）；有头实机多脑车混战手感与遭遇战实战表现待试玩确认，详见 [SESSION_2026-12-03_MASTERMIND_AI_FIX.md](iron_tide/docs/memory/SESSION_2026-12-03_MASTERMIND_AI_FIX.md)。

- 新增 **C&C4 GDI 独立「指挥官养成」外置界面并补齐全部 106 项授权官方原版图标与随等级自动激活机制**（[extract_commander_icons.mjs](tools/cnc4/extract_commander_icons.mjs)、[cnc4_commander_catalog.gd](iron_tide/scripts/rules/cnc4_commander_catalog.gd)、[cnc4_commander.gd](iron_tide/scripts/rules/cnc4_commander.gd)、[cnc4_commander_screen.gd](iron_tide/scripts/screens/cnc4_commander_screen.gd)、[cnc4_commander.tscn](iron_tide/scenes/cnc4_commander.tscn)、[hud_main_menu.gd](iron_tide/scripts/screens/hud_main_menu.gd)、[lobby.gd](iron_tide/scripts/screens/lobby.gd)、[cnc4_commander_menu.gd](iron_tide/scripts/ui/cnc4_commander_menu.gd)、[cnc4_commander_screen_regression.gd](iron_tide/tests/cnc4_commander_screen_regression.gd)、[main_menu_ui_regression.gd](iron_tide/tests/main_menu_ui_regression.gd)）：
  - **独立外置养成入口与界面**：将原本藏在遭遇战大厅内的纯文字 `MenuButton` 下拉授权列表升级为独立全屏养成界面 `res://scenes/cnc4_commander.tscn`，直接外置挂载在主菜单右栏「基地与养成 · PROGRESSION」的「指挥官养成」通栏入口（带 GDI 徽标与实时 `Lv.X · 已激活 M/106` 徽章），遭遇战大厅同步替换为带 GDI 徽标图标的「GDI 指挥官养成」跳转按钮（支持返回大厅）。
  - **全量官方原版图标、中文化目录与随等级自动激活**：从正版 C&C4 BIG 档案与官方 XML/CSF 提取补齐 71 枚新增授权原版 PNG 图标（连同已提取的 16 单位/防御塔 `button.png` 与 `tech_t1..3.png` 合计去重 90 枚、覆盖全部 106 项 GDI 单位/防御建筑/科技升级/支援技能，0 缺失），全面替换此前 `GDIInfantryJ`/`GDIStructureB`/`Upgrade_*` 等内部 ID 为完整中文名称与说明；将原本「免费领取」改造为**随指挥官等级自动激活**（`Commander.owned()` 直接按 `level(faction) >= row.level` 生效，升级即自动解锁对应全部授权，无需逐项点击领取）；界面支持 20 级自动激活轨道、三系爬行者带图标职业页签（显示各系已激活进度）、类型筛选及「仅看已实装」/「仅看已激活」过滤；战场内爬行者「单位研发」弹出菜单同步升级为带官方图标与中文名称的研发列表。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 报错（71/71 新增 PNG 完整生成 `.import`）；隔离 `APPDATA` 无头回归 `cnc4_commander_screen_regression.tscn` **30/30 全绿**、`main_menu_ui_regression.tscn` **70/70 全绿**（覆盖 22 入口零重叠零裁剪）、`cnc4_gdi_skirmish_regression.tscn` **756/756 全绿（`FAIL=0, STDERR=NONE`）**；有头实机多分辨率排版观感与滚轮浏览手感待试玩确认，详见 [SESSION_2026-12-03_CNC4_COMMANDER_PROGRESSION_SCREEN.md](iron_tide/docs/memory/SESSION_2026-12-03_CNC4_COMMANDER_PROGRESSION_SCREEN.md)。

- 2026-12-03，GDI 新增自动采集站，兼容普通矿区、红警矿格和 RA3 矿点。采集站使用 CNC4 原版资源建筑与侦察无人机，单敌方和多阵营 AI 支持建站、扩张、护矿和运送水晶。[规则和回归](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_MINING.md)

- 2026-12-03，C&C4 GDI。新增指挥官等级和离线授权、对局独立研发与水晶补给。单位指令默认从 EA 指令集生成，遭遇战可选旧 Q/E。修正泰坦拾箱、折射装甲、弹匣、贯穿和附着伤害，补充死亡骨架、补给模型与粒子曲线。先前“全量审计补齐”的表述由[分项核验记录](../iron_tide/docs/memory/SESSION_2026-12-03_CNC4_XML_PARITY.md)取代。

- 2026-12-03　无限岛西岛的移动光标和右键命令共用三维地形拾取。恢复贴边滚屏，统一中键和 Alt 拖动的俯仰上下限，按水域、地形高差及当前视口约束镜头。

- 2026-12-03，起义地图加载。三个入口按原图 ID 精确选图，解决 12 张多人地图误选其他版本的问题。西岛接入零售 32³ 查色表与四点水域，取消叠加的通用二维滤镜，保留动态曝光。后台 GPU 91 项、无头地图 48 项通过。

- 2026-12-03，无限岛西岛。按零售地图修正地表纹理周期、混合层偏移、日照与道路高光。水面采样同一战场的折射和镜像视图。C&C4 单位和展开基地共享原模型骨架，按地形三角面与底部接触点落地；中键单击回正，拖动保留环绕角度。原版同机位画面对照仍待补充。

- 修复 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）爬行者基地 T1 封闭平顶幽灵开火、T2/T3 升炮台动画与炮口/底座错位，并完成全 22 个 GDI 对象 EA 官方 XML 遗漏项全量审计补齐**（[extract_gdi_prototype.mjs](tools/cnc4/extract_gdi_prototype.mjs)、[cnc4_progression.gd](iron_tide/scripts/rules/cnc4_progression.gd)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[cnc4_wreck_3d.gd](iron_tide/scripts/units/cnc4_wreck_3d.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)、[cnc4_gdi_visual_capture.gd](iron_tide/tests/cnc4_gdi_visual_capture.gd)）：
  - **三系爬行者基地与 MCV 炮台科技门控、底座防误转与炮口/弹匣还原**：对照 EA `GDICrawlerA/B/C*` XML，全部三系爬行者 T1 均无武器（`WEAPON_UPGRADED_01` 须升至 T2 才打开顶盖升出 `TECH2` 主炮台解锁自卫火力，移动防御爬行者 `C4GDI_MCV_DEF` 为 `POTENTIAL_WEAPON` 行进态不开火、仅靠 600 点 3D 能量护盾防卫）；在 `Cnc4Progression` 新增 `crawler_weapon_unlocked()` 并于 T1 清空爬行者武器（+ `Cnc4GdiAbilities.prepare_fire()` 兜底）、T2 深拷贝解锁武器与炮口火光、T3 为进攻爬行者解锁防空（`FXAA01..06` / `FXAA01..02`）并将防御爬行者基地弹匣扩容至 EA 原版 4 发（前/后双炮塔楼 `FXCANNON01..04`），同时修复局外 `MetaProgress.hp_bonus` 下升级 T2/T3 血量增量被吞的 BUG；剔除进攻爬行者静止底座环 `T2_Turret` 防炮塔错位、补齐 `T3_CANNON01/02` 双主炮口与后坐力、修复 MCV 展开 3D 幽灵预览与 `DPLY_T2` 同步当前科技等级。
  - **全 22 个 GDI 对象补提漏缺动画、骨骼与行为对齐**：从正版 BIG 包补提 `C4GDI_MCV`（`IDLA/MOVA/MOVD_T2/T3` 升炮台过渡与常驻移动/待机）、`C4GDI_MCV_DEF`（`IDLA/MOVA/TRNL/TRNR_T2`）、`C4GDI_TITAN`（`ATKB/ATKC`）、`C4GDI_STRIKER`（`EMPA`）与 `C4GDI_COMMANDO`（`ATKA/ATKB/ATKC`），解码冲击波声波车全部 4 轮骨骼 `GP_TYRE_01..04` 并改为四轮全滚；修复 `C4GDI_REFRACTOR`（折射棱镜）按 EA `WeaponSlotHardpoint` 关闭穿模独立转塔并接入 `ATKA1`（蓄力开镜）→ `ATKA2`（开火）→ `ATKA3`（收镜）三段动画；补齐 `C4GDI_MASTODON` 出厂 `BLDA`、`C4GDI_MCV`/`C4GDI_WOLF`/`C4GDI_TALON` 后坐力、`C4GDI_MCV_SUP` 4 炮口轮射、`C4GDI_COMMANDO` 步兵死亡分级（加入 `DIED` 且不再按重型爬行者炸出坦克残骸）及轻/中/重型 3D 残骸分级（`debris_small_col`/`debris_medium_col`/`debris_large_col`）。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` **0 报错（`IMPORT_EXIT=0, IMPORT_ERRS=0`）**；隔离 `APPDATA` 无头回归 `cnc4_gdi_skirmish_regression.tscn` **718 / 718 全绿（`REG_EXIT=0, FALSE=0, errors=0`）**；未激活私有隔离桌面真机 GPU 实拍 2×2 合图 `crawler_turrets_sheet.png`（`returncode=0, LOG_ERRS_OR_WARNS=0`），目检确认 T1 进攻爬行者平顶封闭绝不开火、T2/T3 升出双联重炮与防空塔楼精准实弹开火、T3 移动爬行者升炮台齐射与折射棱镜 `ATKA1` 展开四片镜板无穿模；有头完整实战升阶动画节奏与声卡实听待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 完成 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）全员 17 单位 + 5 建筑武器特效与出炮口 EA 源码逐项审计与修复**（[extract_gdi_3d_fx.mjs](tools/cnc4/extract_gdi_3d_fx.mjs)、[cnc4_projectile_3d.gd](iron_tide/scripts/units/cnc4_projectile_3d.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)、[cnc4_gdi_visual_capture.gd](iron_tide/tests/cnc4_gdi_visual_capture.gd)）：
  - **声波炮真 3D 弹体与原版声波特效还原**：从正版 `StaticStream.big` 直提 EA `W3DMesh:FXSONICPROJECTILE`（3D 电钴蓝新月声波冲击波）及原版 `FXFlamesBlue_6x6`/`FXRing01`/`FXSonicShockwave`/`FXSonicShock` 贴图并开启 Mipmap，在 `Cnc4Projectile3D` 新增 `"sonic"` 通道与 `sonic_blast`（冲击波声波车 `C4GDI_SHOCKWAVE`）/ `sonic_heavy`（按 EA `GDIVehicleL.xml` 修正乳齿象四足机甲 `C4GDI_MASTODON` 主炮由橙火 `artillery_cannon` 回归巨型声波炮），彻底替换此前用硬白圆环 `FXLenzFlare03` 手绘导致草地上像绿核小导弹的 2D 纸片；同步将 `mg_gun`（斗牛犬/狼式）升级为原版横向 `FXTracerGDI`/`FXTracerGDIAPAmmoHeroic` 曳光弹，并把折射棱镜光晕由硬圈 `FXLenzFlare03` 换回柔和 `FXLenzFlare01`。
  - **全员出炮口、尾焰配对、3D 炮口灯与战斗待机姿态修复**：修复进攻爬行者基地 `T3_CANNON` 前缀误收炮塔基座骨 `T3_CANNONBULK` 致每 3 炮 1 炮从炮塔后座射出的问题（收窄为 `T3_CANNON0`）；剔除支援爬行者基地混入的地底废弃骨 `FXTURRETBOTTOM`；对导弹防御塔 `exhaust_bones` 按骨骼名排序与 `FX_WEAPON01..08` 严格 1:1 配对消除发射管与尾焰管错位；为防御移动爬行者新增基于 `TURRET` 局部前向偏移的双管兜底坐标；记录 `cnc4_last_barrel`/`_last_muzzle_bone` 修复双管单位与建筑 3D 炮口点光源亮在未开火炮管上的问题；`_cnc4_pick_clip()` 按 EA `ATTACKING -> AIDA` 在自动接敌时提前抬枪，消除未选中单位首枪从低枪 `BIDA` 射偏。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` **0 报错（`IMPORT_EXIT=0`）**；隔离 `APPDATA` 无头回归 `cnc4_gdi_skirmish_regression.tscn` **716 项通过、0 引擎/脚本报错**，本次新增全部声波贴图与 3D `sonic_projectile` 断言全绿（同脚本内 2 条与本轮无关的进攻爬行者 T2/T3 `MetaProgress` 血量存量断言未触碰）；未激活私有隔离桌面真机 GPU 实拍 `sonic_and_muzzles_closeup.png`（`RC=0, LOG_ERRS_OR_WARNS=0`），目检确认冲击波与乳齿象 3D 新月电钴蓝声波弹体、冲击环与出炮口均零黑边精准共线；完整有头混战多角度观感与声卡实听待试玩确认，详见 [SESSION_2026-12-03_CNC4_WEAPON_FX_MUZZLE_AUDIT.md](iron_tide/docs/memory/SESSION_2026-12-03_CNC4_WEAPON_FX_MUZZLE_AUDIT.md)。

- 修复 **《命令与征服4：泰伯利亚黄昏》GDI 突击队员（`C4GDI_COMMANDO` / EA `GDICommandoA`）漏接导弹发射器、与加农步枪交替串管轮射及炮口焰按坦克重炮尺寸偏大糊身的问题**（[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[cnc4_projectile_3d.gd](iron_tide/scripts/units/cnc4_projectile_3d.gd)、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)、[cnc4_gdi_visual_capture.gd](iron_tide/tests/cnc4_gdi_visual_capture.gd)）：
  - **EA 源码逐项对账修复**：对照 EA `GDICommandoA.xml`、`GDICommandoAProps.xml` 与 `GDICommando_GunMuzzleFlash.xml`（起始尺寸 `20`，仅为坦克中型炮 `40` 的一半），还原突击队员原版左右手双武器架构——主武器 `GDICommandoALauncher` 固定挂于 4 管导弹发射器骨 `FXWEAPON01`（不再与 `FXWEAPON02` 轮射），对地/对空发射步兵比例 3D `GDIRocketMedium` 导弹（`commando_rocket`，缩放 `0.66`，配步兵橙黄火箭发射焰、`FXSmoke4x` 尾烟与独立导弹音效 `CNC4_C4GDI_COMMANDO_rocket_fire`）；联动对地副武器 `cnc4_paired_weapon`（`GDICommandoCannonWeapon`，仅对地 `ra2_aa=false`）在攻击地面单位、建筑或强制攻击地板时由长管加农步枪骨 `FXWEAPON02` 同步发射步兵尺寸 3D `FXGDICANNON` 蓝色加农弹（`commando_cannon`，炮口焰缩放由重炮 `1.15` 收敛为步兵 `0.62`）并播放原版加农开火音，攻击空中单位时严格仅由 `FXWEAPON01` 发射导弹且攻击动画按对地 `ATKG` / 对空 `ATKD` 分流；同时按 EA `xai:joinAction="remove"` 移除突击队员移动命中惩罚（仍保留目标闪避判定）。区域装甲兵（`C4GDI_TROOPER` / `GDIInfantryR`）保持原版单把加农步枪不变。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` **0 报错（`IMPORT_EXIT=0, IMPORT_ERRS=0`）**；隔离 `APPDATA` 无头回归 `cnc4_gdi_skirmish_regression.tscn` 新增 5 项突击队员双武器断言（主/副武器配置、双开火音效、对地同步发射 `["commando_rocket", "commando_cannon"]`、对空仅发 `["commando_rocket"]`）全部通过且引擎 `STDERR` 0 报错（同脚本内 3 条支援/防御爬行者存量基线断言未在本次改动范围内）；未激活私有隔离桌面真机 GPU 实拍 `commando_dual_weapons_closeup.png`（`RC=0, LOG_ERR_WARN=0`），目检确认区域装甲兵单射 3D 蓝色加农弹、突击队员 4 管筒 `FXWEAPON01` 喷橙黄火箭焰射 3D 导弹同时 `FXWEAPON02` 齐射步兵尺寸 3D 蓝色加农弹，零黑边、零串管、零糊身；有头实战连续混战与声卡实听待试玩确认，详见 [SESSION_2026-12-03_CNC4_COMMANDO_DUAL_WEAPONS.md](iron_tide/docs/memory/SESSION_2026-12-03_CNC4_COMMANDO_DUAL_WEAPONS.md)。

- 修复 **战争迷雾（黑幕）中已探索但失去视野的 C&C4 3D 建筑（三系爬行者基地、守护者火炮塔、导弹防御塔等）与 RA3 3D 地图建筑退化为纯色红色等距方块的问题**（[building.gd](iron_tide/scripts/buildings/building.gd)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[ra3_map_structure_3d.gd](iron_tide/scripts/buildings/ra3_map_structure_3d.gd)、[fog_building_memory.gd](iron_tide/scripts/world/fog_building_memory.gd)、[fog_building_memory_regression.gd](iron_tide/tests/fog_building_memory_regression.gd)）：
  - **根因**：`FogBuildingMemory` 仅通过 `building.fog_pose()` 捕获 2D RA2 SHP 图集绘制指令；而 C&C4 建筑（`_cnc4_model`）与 RA3 3D 地图建筑（`_ra3_map_model`）使用实时 3D `SubViewport` 渲染且 `_ra2` 为空，导致 `fog_pose()` 返回空数组，进入战争迷雾后 `Silhouette._draw()` 落入 `Iso.box(...)` 兜底路径绘制为纯色等距方块。
  - **修复**：在 `Building` 新增纯标量/字符串可序列化快照接口 `fog_model_3d()`（记录 3D 模型路径、朝向、炮塔最后观测角、T1~T3 科技等级、建造进度、受损状态与地形高差，零 GPU 回读且离屏侦察同样生效）；在 `Cnc4BuildingModel` 与 `Ra3MapStructure3D` 新增静态单帧 `SubViewport`（`UPDATE_ONCE`，384×384 MSAA 4X，复用既有 Mesh 与 Mipmap 贴图缓存）快照渲染接口 `build_fog_snapshot()` / `sync_fog_snapshot_view()`；`FogBuildingMemory` 的 `Silhouette` 在显示 3D 建筑残影时按需渲染 2 帧预热后自动 `set_process(false)` 零常驻消耗、跳过 2D RA2 调色板替换着色器、支持视角旋转同步，并在 `valid()` 补齐 `model_3d` 白名单与路径穿越校验确保读档无缝还原。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` **0 报错**；扩充版 `fog_building_memory_regression.tscn`（新增 C&C4 爬行者观测、受损刷新、迷雾残影与存读档/非法路径拦截断言）与 `fog_engineer_capture_regression.tscn` **全部 0 失败**；未激活私有隔离桌面 RTX 5060 Ti 真机 GPU 实拍黑幕中进攻爬行者、防御爬行者、守护者火炮塔与 RA2 电厂同屏对比（`EXIT=0`、0 脚本/Shader 报错、预热后 `ghost_processing=false`），目检确认 3D 建筑模型、红队阵营色、接地阴影与深度遮挡完全还原；RA3 3D 地图建筑与有头长局视角旋转观感待试玩确认，详见 [SESSION_2026-12-03_FOG_3D_BUILDING_MEMORY.md](iron_tide/docs/memory/SESSION_2026-12-03_FOG_3D_BUILDING_MEMORY.md)。

- 补齐 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）折射棱镜坦克（`C4GDI_REFRACTOR`）及全员主动 Q 技能真 3D 护盾/点光与原生贴图持续特效，并实装棱镜折射护盾受击自动反弹激光**（[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_shield_3d.gdshader](iron_tide/shaders/cnc4_shield_3d.gdshader)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)、[cnc4_gdi_visual_capture.gd](iron_tide/tests/cnc4_gdi_visual_capture.gd)）：
  - **根因**：`C4GDI_REFRACTOR` 的 Q 技能「棱镜折射护盾」（持续 7s）及猛犸坦克「激光嘲讽护盾」（8s）、超载聚焦、双联过载激光、战术冲刺、紧急装填等持续型 Q 技能此前仅在施放瞬间播放 `0.68s` 单薄 2D 线条圆环，无敌军在 260px 内时甚至不生成任何光束；3D 单位渲染层（`ra3_expansion_model.gd`）未接入 3D 护盾罩、3D 动态点光源与持续流光粒子，且 `unit.gd:receive_hit()` 未在护盾持续期间触发受击折射反伤。
  - **修复与增强**：
    - 抽离 `Cnc4BuildingModel.shared_shield_mesh()` 复用 EA 原版 `FXSHIELDLARGEB` 3D 护盾穹顶，升级 `cnc4_shield_3d.gdshader` 保持中心通透并按各自 `tint` 呈现高饱和 Fresnel 边缘与能量网格（杜绝 8-bit `SubViewport` 泛白过曝）；在 `Ra3ExpansionModel` 为 `C4GDI_REFRACTOR`（冰青棱镜 3D 护盾 + `REFRACTION_ARMOR` 前盾镜面反光强化）、`C4GDI_MAMMOTH`（炽橙激光嘲讽 3D 护盾）与 `C4GDI_MCV_DEF`（防御爬行者机动形态 600 能量蓝盾）接入精确包裹的真 3D 护盾穹顶，并为全员持续型 Q 技能点亮主题色 3D 动态 `OmniLight3D`；
    - 在 `Cnc4GdiFx` 新增原生贴图爆发与周期流光（`spawn_refract_shield_burst`/`spawn_refract_shield_hit`/`spawn_taunt_shield_burst`/`spawn_ability_cast_burst`/`tick_ability_aura_fx`），施放瞬间叠加 `FXPropaneBlast_6x6_02` + `FXLenzFlare03/04` + `FXEmbersLight_Blue` 电弧火花与双层脉冲环，持续期周期迸发折射星芒与能量火花；
    - 新增 `Cnc4GdiAbilities.on_unit_damaged()` 并接入 `Unit.receive_hit()`：折射棱镜坦克开启 Q 护盾期间受击即触发 3D 护盾受击波纹、护盾面爆闪火花，并带 `0.45s` 内置冷却自动向 320px 内攻击者折射反弹一道真实 `FXGDILaser` 棱镜激光（45% 伤害、防互反递归）；猛犸 Q 护盾受击同步触发 3D 护盾波纹闪光。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` **0 报错（`IMPORT_EXIT=0`）**；隔离 `APPDATA` 无头回归 `cnc4_gdi_skirmish_regression.tscn` 首轮 **689 / 689 全绿（`FAIL=0, ENGINE_ERRS=0`）**（新增折射护盾开启闪光、共享 3D 护盾网格、持续期受击自动反弹棱镜激光及猛犸护盾闪光 4 项断言；二轮复跑 693/696 通过，仅余 3 项受同仓并行修改 `data/cnc4_gdi.json` 爬行者武器条目影响，`ENGINE_ERRS=0`）；RTX 5060 Ti 未激活私有隔离桌面真机 GPU 实拍 `refract_q_shield_closeup.png`（`godot.log` **0 ERROR / 0 WARNING**，`shield_ref=true shield_mam=true`），亲眼目检确认折射棱镜冰青 3D 护盾、前盾反光、受击反弹深电钴蓝激光与猛犸炽橙 3D 嘲讽护盾均通透无白糊/零黑框/零裁边；完整有头实战动态节奏待玩家试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 修复 **3D `SubViewport` 动态超采样分辨率变化（缩放/离屏回屏）导致 C&C4 / RA3 单位与爬行者建筑高亮描边整体放大、向右下严重错位并沿右/底边界直线裁切的问题，并补齐高地/斜坡地形描边对齐**（[unit_selection_outline.gd](iron_tide/scripts/ui/unit_selection_outline.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[ra3_unit_model.gd](iron_tide/scripts/units/ra3_unit_model.gd)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[selection_outline_regression.gd](iron_tide/tests/selection_outline_regression.gd)）：
  - **根因**：`UnitSelectionOutline.capture_active()` 为 2D 图集换帧写的快路在 `is_same(layer.texture, texture)` 为真且仅 `source` 变化时直接复用旧 `layer.inv_tex_size`；而 `ViewportTexture` 在 `SubViewport.size` 随镜头缩放/离屏回屏动态变化（如 `1024 → 640 / 512 / 256`）时保持同一对象引用，导致 `source_region` 被误算为旧尺寸之比（如 `640/1024 = 0.625` 或 `512/1024 = 0.5`）并永久锁死缓存，将左上角子区拉满整个 `draw_rect`，表现为描边放大 1.6×–2×、向右下偏移且在右侧与底边被硬直裁断；同时 `begin_known()` 此前忽略建筑/单位 `_ground_lift_px()` 与斜坡 `has_slope_pose()` 变换。
  - **修复**：在 `UnitSelectionOutline` 中为 `ViewportTexture` 实时校验 `texture.get_size()` 并追踪 `last_tex_size`，绕过静态图集旧 `inv_tex_size` 快路，且对全幅 `ViewportTexture`（`source.position == Vector2.ZERO`）固定写入 `source_region = Vector4(0, 0, 1, 1)` 并同步更新 `texel_size`；`begin_known()` 接入 `_ground_lift_px()` 与单位 `has_slope_pose()` 对齐高地/斜坡描边；同步修正 `ra3_expansion_model.gd`、`ra3_unit_model.gd`、`cnc4_building_model.gd` 在 `SubViewport`/`body_mask` 尺寸变化与离屏挂起时的刷新与相机同步。
  - **验证范围**：Godot 4.7.2 无头隔离存档运行扩充版 `selection_outline_regression.tscn`（新增 `1024 → 640 → 512 → 256 → 1024` 动态缩放与高地抬升断言，**72/72 全绿、0 失败**）与 `friendly_outline_regression.tscn`（含 `attack_outline_regression`，**82/82 全绿、0 失败**）；未激活私有隔离桌面真机 GPU 复现 C&C4 进攻爬行者 + 7 个进攻系单位由 `1.8×` 缩至 `0.9×`（`1024 → 640/512`），`godot.log` **0 ERROR**、全部单位 `source_region=(0,0,1,1)` 且实机目检黄色描边 100% 紧贴模型零偏移零裁边；高地/斜坡与多轮连续缩放的完整有头试玩观感待玩家确认，详见 [SESSION_2026-12-03_3D_OUTLINE_RESIZE_FIX.md](iron_tide/docs/memory/SESSION_2026-12-03_3D_OUTLINE_RESIZE_FIX.md)。

- 修复 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）爬行者基地升至 T2/T3 后顶部高耸吊臂/外挂结构被 `SubViewport` 正交画框水平裁边及近平面贴边截断问题**（[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)）：
  - **根因**：原 `cnc4_frame_size` 仅按 T1 基础形态估算且建筑正交相机聚焦偏低（`Y≈8.88`）、距原点偏近（`110.7` 单位），接入 T2/T3 升级塔楼/高吊臂（`TECH2`/`TECH3`）与单位 `_UPG`/`JMP2` 姿态后，进攻/防御/支援爬行者与防御塔及部分单位模型超出正交视口上/侧边界（最高超 `+37.6` 单位，选中描边也随之沿水平切口截断）并触发相机近平面穿透风险（`minD=-22.6`）。
  - **修复与全量校准**：将 `Cnc4BuildingModel` 建筑正交相机统一抬高聚焦至 `CAM_FOCUS_Y=24.0` 并沿视线后退至 `CAM_DIST=240.0`（`near=20, far=650`, 阴影距离同步调整至 `420.0`），`project()` 与 `draw_rect_for()` 同步对齐，并让 `battle.gd` 展开预览共用精确锚点零跳位；`Ra3ExpansionModel` 仅对 C&C4 单位沿视线后退相机至 `160.0`（`near=10`, 阴影 `220.0`，不改 RA3 单位）；按 16 朝向全动画剪辑精确重算并扩充全部超框/贴边建筑与单位的 `cnc4_frame_size`（进攻/防御/支援爬行者 `368/400/360`、守护者/导弹塔 `208/176`、进攻/防御 MCV `336/272` 及奥卡/泰坦/区域装甲兵/利爪/打击者/突击队员/冲击波/乳齿象等，全部 22 项留足描边安全余量）。
  - **验证范围**：全量 5 建筑 + 17 单位 16 朝向全剪辑投影审计 **22/22 全绿**；RTX 5060 Ti 未激活私有隔离桌面真机 GPU 实拍 T3 三系爬行者/守护者/MCV 同屏单帧验证（`returncode=0`、`godot.log` 0 ERROR / 0 WARNING），逐像素核验 5 个 T3 `SubViewport` 四边 Alpha 严格 `0.000`（留边 `76–263 px`），目检确认顶部吊臂、能量护盾、自阴影与黄色高亮描边 100% 完整无裁切；隔离 `APPDATA` 无头回归 `cnc4_gdi_skirmish_regression` **`691/691, FAIL=0, ERR=0`**；有头实机多朝向展开/升级动画观感待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 修复 **C&C4 GDI 3D 导弹弹道出现黑色/暗灰蓝描边，以及利爪导弹机甲（`C4GDI_TALON`）开火时机身不转向、背对目标倒射的问题**（[cnc4_projectile_3d.gd](iron_tide/scripts/units/cnc4_projectile_3d.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[unit.gd](iron_tide/scripts/units/unit.gd)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)、[cnc4_gdi_visual_capture.gd](iron_tide/tests/cnc4_gdi_visual_capture.gd)）：
  - **消除 3D 导弹弹道暗黑描边**：`GDIRocketMedium` 金属弹体此前与 3 交叉平面发光尾焰 `FXGDIROCKETMEDIUM_FLAME`（`FXGDICannonFlash.png` 外围含 7,234 像素暗灰半透明晕壳）共绘于普通 2D Alpha 混合 `SubViewport`，且 `_get_fx_shader()` 将边缘压暗为 `ALBEDO * mask` 同时把 `ALPHA` 放大到 `mask * 1.45`，致使普通 Alpha 合成在草地上压出粗黑描边。现将导弹金属弹体（主 `SubViewport` + 2D `blend_premul_alpha` 消除 MSAA 抗锯齿暗边）与 3D 发光推进尾焰（独立无光照 `_fx_viewport` + 2D `blend_add` 纯加色叠加，并补齐老兵紫蓝尾焰色）物理分层，数学上彻底根除暗边；同步为挂在普通 Alpha 混合单位 `SubViewport` 中的发光部件（如 `FXSTROBE`）新增 `_get_alpha_fx_shader()` 避免暗晕遮黑，并在 `Cnc4Projectile3D` 补齐 `_ready()` 首帧同步与航向变化即时重采样。
  - **修复利爪导弹机甲（`C4GDI_TALON`）与无炮塔 C&C4 单位静止背射不转向**：核对 EA 原版 `GDIVehicleAC.xml`，利爪使用 `WeaponSlotHardpoint`（`AcceptableAimDelta="22.5d"`，仅俯仰骨 `GAC_Pitch`，无 360° 水平旋转炮塔），此前 `data/cnc4_gdi.json` 误标 `"turret": true` 导致既不转机身又无炮塔骨可转；现更正为 `"turret": false` 启用机身转向瞄准，并修正 `unit.gd:_weapon_aligned()` 仅在单位真实移动中（`velocity.length_squared() > 16.0`）放宽无炮塔 `can_fire_while_moving` 射击角至 360°，静止或攻击停步时严格遵守 `±22.5°` 先转正机头再发射。
  - **验证范围**：Godot 4.7.2 隔离存档无头全量回归 `cnc4_gdi_skirmish_regression.tscn` **682 / 682 全绿（`FAIL=0, ENGINE_ERRS=0`）**（新增利爪无炮塔配置、180° 背对拒射与转向 `±22.5°` 实测断言）；未激活私有隔离桌面 RTX 5060 Ti 真机 GPU 实拍 `talon_missile_closeup.png`（`godot.log` 0 ERROR / 0 WARNING，`err1=6.0deg err2=6.0deg`），目检确认普通/老兵 3D 导弹均彻底零描边且利爪机甲已先将机头转向目标再齐射；有头实战混战动态观感待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 新增 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）指令甲板「建筑」页签常驻科技升级（T1→T2→T3）与免费换系入口**（[cnc4_progression.gd](iron_tide/scripts/rules/cnc4_progression.gd)、[cnc4_crawler_panel.gd](iron_tide/scripts/ui/cnc4_crawler_panel.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **无需先选中爬行者即可在「建筑」页签直接升级科技**：在 `Cnc4Progression` 新增 `find_crawler()` 与各阶解锁兵种摘要，为 `Cnc4CrawlerPanel` 新增适配右侧栏宽度的 `setup_for_deck()` 模式；当玩家为 C&C4 GDI 阵营或拥有 GDI 爬行者时，指令甲板「建筑」页签直接挂载科技升级按钮（明码标示原版图标、`资金 $1500 · 12s` / `资金 $2500 · 18s`，支持左键研发/继续、右键暂停、二次右键取消全额退费）、进度条、对应阶段解锁单位清单及明码「免费」的自由切换职业按钮，替代原本纯 GDI「建筑」页签的「暂无可建造项目」空状态；同步将 T2/T3 单位锁定提示更新为「需在「建筑」页签或爬行者面板升级至 T2/T3 科技」，并保持非 GDI 阵营「建筑」页签零污染。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` **0 报错（`IMPORT_EXIT=0, IMPORT_ERR=0`）**，扩充版 `cnc4_gdi_skirmish_regression.tscn` **691 / 691 全绿（`TEST_EXIT=0, FAIL=0, ERR=0`）**，覆盖未选中爬行者时建筑页签自动挂载、明码 `资金 $1500` 与 `免费` 标识、点击直接启动研发与右键暂停/取消、点击直接发起自由切换职业与取消复原、T2/T3 按钮状态联动、切至防御页签不重复挂载与盟军建筑栏零污染；有头实机侧栏排版观感待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 修复 **《红警3 · 无限岛（`ra3_infinity_isle`）》真 3D 透视舞台下全部基于 `SubViewport` 的 3D 建筑与单位（C&C4 GDI 爬行者/防御塔、全部 17 个 C&C4 单位、RA3 扩展单位、幻影坦克与 3D 英雄载具/步兵）完全隐形（只剩选中绿圈与血条）的问题**（[ra3_world_3d_stage.gd](iron_tide/scripts/world/ra3_world_3d_stage.gd)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[ra3_unit_model.gd](iron_tide/scripts/units/ra3_unit_model.gd)、[ra3_hero_infantry_model.gd](iron_tide/scripts/units/ra3_hero_infantry_model.gd)、[hero_vehicle_3d_model.gd](iron_tide/scripts/units/hero_vehicle_3d_model.gd)）：
  - **根因**：`Ra3World3DStage.setup()` 启用真 3D 透视世界时将旧 2D `battle.visible` 设为 `false`，导致挂在其下的 5 个 3D `SubViewport` 模型脚本因 `actor.is_visible_in_tree()` 恒返回 `false` 而重建空白 256px 纹理并锁死 `SubViewport.UPDATE_DISABLED`，被 3D 公告板采样为全透明丢弃。
  - **修复与增强**：在 `Ra3World3DStage` 新增统一 3D 视锥可见性门控 `actor_visible_for_3d_subviewport()`、`actor_in_view()` 与 `camera_yaw_for_actor()`，同步修正 5 个模型脚本在真 3D 舞台下继续按 3D 相机视野高清渲染，并令 C&C4/RA3 3D 模型随 `cam_yaw` 实时 360° 立体跟转；同步修复 `_update_unit_proxy()` 中 C&C4/RA3 单位 Quad 尺寸按 `frame_size / world_px_per_3d` 精确 1:1 映射并补齐 7 辆 3D 英雄载具（`HeroVehicle3DModel`）桥接；同时在 [unit.gd](iron_tide/scripts/units/unit.gd)（移除仅限 `C4GDI_ORCA` 的硬编码限制，放开全部弹夹/护盾 C&C4 单位含斗牛犬/利爪/狼式/沙暴/猛犸/乳齿象/三系 MCV）、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)（抽离通用 `draw_ammo_bar_on()` 并按大型单位半径抬高高度）与 [ra3_world_3d_stage.gd](iron_tide/scripts/world/ra3_world_3d_stage.gd)（`_draw_screen_overlay()` 在血条上方补绘 C&C4 弹夹条、装弹进度条、防御爬行者护盾条及传统空军弹药格）补齐 2D 与无限岛 3D 舞台双端弹夹/护盾 UI。
  - **验证范围**：未激活私有隔离桌面真实 GPU 实拍 `ra3_infinity_isle` 同屏部署 T3 GDI 进攻爬行者 + 全部 10 个进攻系新单位 + RA3 未来坦克/幻影坦克（`EXIT=0, LOG_ERR=0, ISLE_CNC4_STAGE_ACTIVE=true CRAWLER_VIS=true`），目检确认全部 3D 模型清晰现身且比例协调；无头隔离存档双套回归 `cnc4_gdi_skirmish_regression`（**674/674, `ERR=0`**）与 `ra3_infinity_isle_regression`（**`passed=48 failed=0, ERR=0`**）均 0 失败 0 报错；有头自由旋转 360° 实机观感与 3D 英雄实测待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 补全 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）进攻系（Offense）剩余全部 10 个 T1~T3 专属单位（完整 14 项进攻爬行者产线）并收紧爬行者面板 900p 排版**（[extract_gdi_prototype.mjs](tools/cnc4/extract_gdi_prototype.mjs)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[vehicle_tracks.gd](iron_tide/scripts/world/vehicle_tracks.gd)、[house_ai.gd](iron_tide/scripts/world/house_ai.gd)、[cnc4_crawler_selector.gd](iron_tide/scripts/ui/cnc4_crawler_selector.gd)、[cnc4_crawler_panel.gd](iron_tide/scripts/ui/cnc4_crawler_panel.gd)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **EA 原版 10 大进攻系 3D 模型、受损贴图、升级子网格与真声语音直提**：从正版 Steam BIG 包补提 **T1** 斗牛犬突击车（`C4GDI_BULLDOG` / `GDIVehicleA`）、利爪导弹机甲（`C4GDI_TALON` / `GDIVehicleAC`）、打击者激光机甲（`C4GDI_STRIKER` / `GDIVehicleAD`）、狼式重机枪机甲（`C4GDI_WOLF` / `GDIVehicleAB`）、**T2** GDI 突击队员（`C4GDI_COMMANDO` / `GDICommandoA`）、冲击波声波车（`C4GDI_SHOCKWAVE` / `GDIVehicleP`）、沙暴悬浮导弹车（`C4GDI_SANDSTORM` / `GDIVehicleH`）与 **T3** 猛犸坦克 Mk.IV（`C4GDI_MAMMOTH` / `GDIVehicleD`）、乳齿象四足机甲（`C4GDI_MASTODON` / `GDIVehicleL`）、折射棱镜坦克（`C4GDI_REFRACTOR` / `GDIVehicleAF`）；全员开启 48 张新增 3D 贴图 Mipmap、补齐 9 份受损焦黑贴图（`*_DMG`/`*_D`）、T2 升级部件子网格、按钮/肖像图标与全阵营共 **280 条** 原版真声 WAV 语音。
  - **全员 3D 骨骼操控、新武器特效与原生 Q/E 技能体系**：接入独立炮塔转向、交替炮口骨、炮管后坐、轮式前轮转向/滚动（斗牛犬/冲击波）与扬尘/车辙、机甲步频同步及折射棱镜 0.9s 3D 聚能蓄力球；新增 `mg_gun` 高速曳光弹、`striker_laser` 脉冲激光、`sonic_blast` 声波环爆与 `refractor_laser` 220px 内最多 2 目标 55% 链式折射光束；为全员 10 个单位接入 Q/E 主动技能与长弹鼓紧凑弹药条——含突击队员 Q「C4 震荡炸药」+ 脱战自愈、猛犸 Q「激光嘲讽护盾」（+45% 减伤 + 280px 强制转火）、乳齿象 Q「深水震荡炸弹」（180px 爆破 + 40% 减速）、折射棱镜 Q「棱镜折射护盾」（+40% 减伤 + 反射光束）及利爪/打击者/突击队员/冲击波/沙暴 E「喷气跃迁」；接入进攻爬行者 T1/T2/T3 科技门控提示与电脑 GDI AI 按科技阶梯自动混合配兵，并压缩 `Cnc4CrawlerPanel` 纵向间距消除 900p 底边贴边。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` **0 报错**（48/48 新增 3D 贴图开启 Mipmap）；扩充版 `cnc4_gdi_skirmish_regression.tscn` **674 / 674 全绿（`FAIL=0`, `ERR_LINES=0`, `errors=0`）**；完成未激活私有隔离桌面真实 GPU 同屏渲染 10 个新单位 3D 合图目检（`EXIT=0, LOG_ERR=0`，零黑块/零错位/零缺失）；有头实机完整混战平衡、声卡实听与 900p 面板微调观感待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 升级 **《红警3 · 无限岛（`ra3_infinity_isle`）》为原生真 3D 透视世界舞台（方案 B · Ultra High 最高画质）并 1:1 复刻《红警3：起义时刻》引擎核心渲染与自由视角操控（100% 兼容 2 代阵营对战）**（[ra3_world_3d_stage.gd](iron_tide/scripts/world/ra3_world_3d_stage.gd)、[ra3_ocean_uprising_3d.gdshader](iron_tide/shaders/ra3_ocean_uprising_3d.gdshader)、[ra3_foliage_wind_3d.gdshader](iron_tide/shaders/ra3_foliage_wind_3d.gdshader)、[ra3_unit_billboard_3d.gdshader](iron_tide/shaders/ra3_unit_billboard_3d.gdshader)、[ra3_skirmish_terrain_3d.gdshader](iron_tide/shaders/ra3_skirmish_terrain_3d.gdshader)、[minimap.gd](iron_tide/scripts/ui/minimap.gd)、[battle_screen.gd](iron_tide/scripts/screens/battle_screen.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[ground.gd](iron_tide/scripts/world/ground.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[native_ore_drill.gd](iron_tide/scripts/world/native_ore_drill.gd)、[export_ra3_skirmish_3d.py](tools/ra3_mirage/export_ra3_skirmish_3d.py)、[ra3_infinity_isle_regression.gd](iron_tide/tests/ra3_infinity_isle_regression.gd)）：
  - **1:1 逆向 EA《起义时刻》透视相机、360° 自由视角与小地图 3D 梯形视锥框**：按 EA `CameraSettings.xml` 建立全屏原生透视 `Camera3D`（`FOV=45°`、平滑阻尼与缩放俯仰联动）及真实 3D 热带渐变天空穹顶，支持**中键拖动 / `Alt+拖动` / `[` `]` / `,` `.` 360° 自由旋转与俯仰调节**、滚轮缩放、右键拖动/方向键平移与 `Home`/双击中键复位；`MiniMap._view_outline()` 接入 `camera_frustum_polygon_2d()` 实时绘制远宽近窄、随 360° 旋转与俯仰角同步变形的原版 3D 透视梯形视锥框，并与 3D 高度场射线拾取双向联动。
  - **1:1 复刻 EA `BlendTileData v27` 方向性地形混合 + `Terrain.fx` 哑光立体大地 + 真 3D 宽阔微拱道路 + Ultra High 深邃宝石蓝 `Ocean.fx` 海水**：完整解析正版全部 **18,804 条 18 字节方向性混合记录**（水平/垂直/左右短长对角/Y-flip 反转，经全图 259,600 格数学自证真值表）驱动单格精确 3 层过渡并叠加 7m 悬崖三平面投影防拉丝，彻底告别模糊贴纸感；保留正版 256×256 地表 TGA 的 Alpha 逐像素高光遮罩导出 7×6 42 槽 RGBA `Texture2DArray`（40/40 起义地表与法线）并补齐 `590×440` 网格正交 `ARRAY_TANGENT`，按 `wc=4`、对称 `MacroTexture`、`HDRColorRange` 晴日补偿、`FILMIC`、`38°` 立体仰角与 46° 雕塑光比呈现 100% 哑光立体大地；新建 [ra3_road_3d.gdshader](iron_tide/shaders/ra3_road_3d.gdshader)，从正版 `Road:YucatanDirtRoad01` 二进制读出真实 **`6.5m`（65 SAGE）宽阔路面**，以横向 5 点微拱贴地网格 + 真实坡面法线 + `generate_tangents()` 真正激活 `YU_DirtRoad01_NRM` 立体车辙凹凸并按拓扑做端头羽化/拐角与三岔口无缝衔接；对齐 84 座 `YU_CLIFFWALL` 顶缘消除惨黄悬崖折线；`140×104` 细分 `Ocean.fx` 3D 波浪海面呈现 Ultra High **深邃宝石蓝大洋**、高反差 3 层 55° 错角立体波浪、深蓝菲涅耳倒影、碎钻波光与蕾丝白浪；839 丛海风草簇、1,828 个 3D 物件、8 张 `ea_decals/` 原版贴纸与 13 座原生 3D 地图建筑/金矿脉统一立于单 `World3D`。
  - **100% 兼容 2 代阵营对战（全正对镜头饱满建筑视角不扁，无缝衔接未来 3 代）**：[ra3_unit_billboard_3d.gdshader](iron_tide/shaders/ra3_unit_billboard_3d.gdshader) 采用全正对镜头（Full Camera-Facing）+ 高度自适应防切底偏置（`forward_clear`），使 2 代盟军/苏军/尤里 2D 像素基地、双层炮塔坦克与步兵在 3D 透视世界里 100% 保持原版立体建筑视角比例（彻底告别俯视角压扁与底座切地），内置 1:1 `house_remap` 阵营色重映射与随 360° 相机偏航角实时切换的 32/8 向朝向帧，底层 RTS 逻辑、寻路、AI、技能、紧凑中心双采矿与存读档 100% 不变。
  - **验证范围**：Godot 4.7.2 无头隔离 `--import` **0 报错**；RTX 5060 Ti 私有隔离桌面真 GPU 实拍 `ra3_infinity_isle_regression.tscn`（`v18`）完成默认 38° 高地、135° 旋转低仰角（含小地图梯形实时旋转）与西岛 2D/3D 混编基地三视角实机目检（确认丝滑 1:1 EA 方向性海岸/草地过渡、6.5m 宽阔 3D 立体车辙道路与无缝三岔口、无惨黄锯齿的 7m 3D 悬崖、深邃宝石蓝大海、饱满不扁零切底的 2 代基地与单枚 3D 曲面贴合 `EXScorch01 + _NRM` 焦痕）；无头全量回归 `ra3_infinity_isle_regression` **`passed=48 failed=0`**、`all_map_slope_audit` **`maps=52 native=41 failures=0`**；有头连续旋转手感、海风动态观感与长局实机帧率待试玩确认，详见 [SESSION_2026-12-02_RA3_INFINITY_ISLE_PORT.md](iron_tide/docs/memory/SESSION_2026-12-02_RA3_INFINITY_ISLE_PORT.md)。

- 新增 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）局内自由切换三系爬行者职业（进攻/防御/支援）、15 秒损毁轨道重构与 T1→T2→T3 真实变形科技升级体系**（[cnc4_progression.gd](iron_tide/scripts/rules/cnc4_progression.gd)、[cnc4_crawler_panel.gd](iron_tide/scripts/ui/cnc4_crawler_panel.gd)、[cnc4_crawler_selector.gd](iron_tide/scripts/ui/cnc4_crawler_selector.gd)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[battle_screen.gd](iron_tide/scripts/screens/battle_screen.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[battle_snapshot.gd](iron_tide/scripts/save/battle_snapshot.gd)、[house_ai.gd](iron_tide/scripts/world/house_ai.gd)、[extract_gdi_prototype.mjs](tools/cnc4/extract_gdi_prototype.mjs)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **EA 原版 T2/T3 爬行者与单位升级 3D 资产直提**：扩充 `extract_gdi_prototype.mjs` 从正版 BIG 包补提三系爬行者基地与 MCV 的独立 `TECH2`/`TECH3` 塔楼子网格、泰坦 Mk.II `GUVEHICLEAE_UPG` 第二门激光副炮与 `BEFOREUPGRADE` 盖板、守护者/导弹塔 `_UPG` 强化装甲套、全套 T2/T3 骨骼变形/待机/开门动画（`UT1-UT2`/`UT2-UT3`/`UT2`/`UT3`/`UT2_IDLA`/`UT3_IDLA`/`T2_BLDA`/`T3_BLDA`/`UT2_DOPN`/`UT3_DOPN`/`DPLY_T2`）、原版 `Button_UpgradeGDITechTier1/2/3` 图标与 `CNC4_TECH_UPGRADE` 升级音效。
  - **局内自由换系与损毁重构空降**：选中己方爬行者基地或移动爬行者 MCV 均挂载 `Cnc4CrawlerPanel`，提供明码标注「免费」的「自由切换职业（进攻/防御/支援）」入口，点击后弹出可按 `Esc` 取消的三系选择面板；确认换系后自动回收旧爬行者（全额退还生产队列已付资金）、原地轨道空降目标系新爬行者，100% 保留已有部队、防御工事与全局科技等级并继承朝向与残血比例（防白嫖回满，冷却 20s）；爬行者被敌方摧毁但仍有存活友军时启动 15 秒轨道重构倒计时并重选空降，不再直接判负。
  - **T1→T2→T3 全局科技升级与真实 3D 升塔变形**：对齐 EA `Upgrade_Tech_Up_Rank1/2`（Player-Wide 全局继承，存读档持久化，收起或换系不丢失）——升级按钮明码显示原版图标、资金与时长（T2：`资金 $1500 · 12s`、T3：`资金 $2500 · 18s`，支持右键暂停/二次右键取消全额退费）；升阶瞬间在场爬行者播放 `UT1-UT2`/`UT2-UT3` 升塔变形并解锁 `TECH2`/`TECH3` 装甲塔楼，同步生效被动补给提升（`+120 → +155 → +195/2s`）、最大生命与维修光环强化、防御爬行者护盾扩容（`600 → 1000 → 1400`）、进攻/防御爬行者 T3 解锁防空、泰坦 T2 解锁双联激光副炮与强化减速、守护者/导弹塔 T2 强化甲与全 GDI 单位伤害（`+12%/+25%`）、装填（`+15%/+30%`）、T3 生命 `+15%` 与主动技能冷却 `-20%`；同步接入电脑 GDI AI 自动升阶。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` **0 报错**，扩充版 `cnc4_gdi_skirmish_regression.tscn` **585 / 585 全绿（`FAIL=0`, `ERR_LINES=0`, `errors=0`）**；有头实机 T2/T3 升塔变形动画、泰坦副炮显隐、面板交互与局内自由换系观感待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 优化 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）3D 模型质感精细度、冷钢光照着色、全员自阴影、3D 动态点光源与通透能量护盾**（[cnc4_object_gdi.gdshader](iron_tide/shaders/cnc4_object_gdi.gdshader)、[cnc4_shield_3d.gdshader](iron_tide/shaders/cnc4_shield_3d.gdshader)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_droppod_3d.gd](iron_tide/scripts/units/cnc4_droppod_3d.gd)、[cnc4_gdi_material_showcase.gd](iron_tide/tests/cnc4_gdi_material_showcase.gd)）：
  - **校准 EA 官方着色管线并恢复冷轧钢金属质感（消除发黄发泥）**：对照 EA `CNC4_Object_GDI.fx`、`Objects.fxh` 与 `DeferredLighting.fx` 实证 C&C4 `_SPM.g` 在 99%+ 装甲表面为 `0` 且原版线性 `FactionTint` 叠在暖日光下造成蓝通道双重削减；现于 `cnc4_object_gdi.gdshader` 引入漫反射/法线/SPM `-0.65` 负 LOD 偏移与 `BumpScale = 1.85` 防止等距斜视 Mipmap 糊平铆钉与装甲接缝，对齐三向全功率光照并补齐半球冷蓝天光/暖地反弹环境光、校正线性暖钢色调（`1.0, 0.985, 0.915`），以 `SpecMap.r` 同时驱动双瓣 Blinn-Phong 金属高光、光照空间 HDR 金属立方体（`EVDefault.dds`）与 `GDI_ENV_cube.dds` 冷天光菲涅尔反射，并修复座舱玻璃 `.xyx` 染黄回归完整冰蓝天光反射。
  - **接通全部 3D 动态点光源、全员高精度自阴影、动态超采样与通透 3D 护盾**：在 `cnc4_object_gdi.gdshader` 的 `void light()` 补齐 `!LIGHT_IS_DIRECTIONAL` 分支，使炮口闪光、受损火光、爬行者建造工坊蓝光、泰坦蓄能蓝光与空降舱三引擎烈焰真实照亮 3D 金属法线；为 C&C4 全部单位（`125`）与空降舱（`420`）开启高质量正交自阴影并收紧建筑阴影范围至 `175`（消除锯齿斑点）；将建筑与单位在屏 `SubViewport` 动态超采样分别升级至 `640..1024` 与 `512..1024`（根除单位被父类悄悄降至 `384×384`）；重构 `cnc4_shield_3d.gdshader` 压低中心填充至极清透（~4%），彻底消除防御爬行者被护盾糊成惨白发光块的过曝现象。
  - **验证范围**：RTX 5060 Ti 私有隔离桌面真机 GPU 实拍 4×2 同光照对比场景 `cnc4_gdi_material_showcase.tscn`（`gdi_material_showcase.png`，`returncode=0`、0 Shader/渲染报错），目检确认 6 大 C&C4 GDI 主力模型质感、立体反差、冷钢高光、动态点光源与通透护盾与同台 RA3 未来坦克/天启坦克画质对齐；全量遭遇战无头回归因同仓并行会话正在编辑 `battle.gd`/`Cnc4Progression` 暂未重跑，待并行修改落盘后联合复验，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 修复 **「英雄列传」FPS/TPS 敌方建造厂正在施工中的建筑无法被攻击的问题（全面改为真实可受击施工实体，支持半途打爆中断施工）**（[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)）：
  - **施工工地接入真实受击实体与动态涨血**：将第三/四幕盟军建造厂施工工地由原先纯装饰 `Node3D` 改造为直接挂入 `enemy_structures` 的真实 `ChroniclesEnemyStructure` 施工态（含碰撞体、护甲与生命值），动工起手 `20%` 血量并随施工进度线性累加剩余血量（保留期间受击损失，残血竣工即带战损，绝不瞬回满血）；玩家枪弹、燃烧瓶、近战、友军步坦与防御塔均可直接锁定集火，同步在 `ra2_structures_3d.gd` 为施工本体 `_ext_build_mats` 接通受击闪白与焦裂烟火反馈。
  - **打爆中断施工 + 运营隔离 + 真实血条**：半途打爆施工工地立即触发爆炸、原版 `*_COL` 物理坍塌、补给缴获与中断播报，立刻清空施工订单并进入建造冷却；施工中的敌方建筑不提前发电、产兵、开火、计入核心或触发远程抢修，头顶血条改为真实生命值并标注「工地施工 XX%」（移除原先假进度血条）。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 3 套 FPS 回归共 **324 / 324 全绿（0 失败、0 `SCRIPT ERROR`）**——扩充版 `chronicles_tps_regression` **293/293**（含玩家实弹命中施工电厂掉血、打爆中断施工与再次重建竣工断言）、`chronicles_fps_ra3_building_fx_regression` **18/18**、`chronicles_fps_tower_placement_regression` **13/13**；有头实机施工中集火观感待试玩确认，详见 [SESSION_2026-12-03_FPS_BUILD_SITE_ATTACKABLE.md](iron_tide/docs/memory/SESSION_2026-12-03_FPS_BUILD_SITE_ATTACKABLE.md)。

- 修复 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）爬行者车辆/步兵出厂行为异常（基地外瞬移刷车、车头错向、无集结点堵门乱绕与泰坦/奥卡出厂滑冰）**（[production_exit.gd](iron_tide/scripts/buildings/production_exit.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **接入 `ProductionExit` 大门驶出、门洞排队与自动疏散管线**：为三系爬行者（`C4GDI_CRAWLER` / `C4GDI_CRAWLER_DEF` / `C4GDI_CRAWLER_SUP`）接入 `ProductionExit.supported()`、`has_door_rollout()`、`door_origin()` 与 `direction()`（对齐 `cnc4_exit_dir()` 局部 `+X` 机库大门，且不误触发 RA2 SHP `has_door_overlay`）；地面车辆与步兵改为从爬行者机库大门内部顺滑开出并按门洞顺序排队防叠模，初始 `hull_angle` 与 `_hull_prev` 严格对齐大门朝向（消除首帧 0° 横向/背门出厂），无手动集结点时自动驶往大门前方疏散位不再堵门，奥卡空军改为直接从支援爬行者机库上方朝正面起飞；`battle.gd` 按门朝向等距前后分级 `z_index`（东南/西南门前 `+1`，东北/西北背门 `-1` 防穿屋顶），`ProductionExit._exit_cache` 感知 `cnc4_facing` 且 `Building.set_cnc4_facing()` 同步刷新 `path_service` 障碍多边形。
  - **修复机库大门重置与泰坦/奥卡出厂滑冰**：修复 `Cnc4BuildingModel.trigger_door_open()` 在提前开门阶段（`_door_stage == 1`）被单位完工重置回第 0 帧重播的缺陷，新增 `hold_door_open()` 令大门在车辆驶出期间保持全开（`UT1_DOPN`）再平滑合拢；`ra3_expansion_model.gd` 将 `BLDA`/`TKFA` 纳入移动打断集合，彻底消除泰坦 Mk.II 出厂移动时锁死 3.53s 半蹲 `BLDA` 滑冰的问题。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` 0 报错，扩充版 `cnc4_gdi_skirmish_regression.tscn` **548 / 548 全绿（`FAIL=0`, `ERR_LINES=0`, `errors=0`）**；有头实机 4 朝向出车观感与开门节奏待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 完成 **打包游戏与本地启动游戏差异全量排查与修复（3D 地图贴图 Mipmap 一致性、启动器版本校验失效、源码冻结规则统一、PCK 资源完备性自动拦截与冒烟扩容）**（[ra3_skirmish_backdrop_3d.gd](iron_tide/scripts/world/ra3_skirmish_backdrop_3d.gd)、[ra3_map_structure_3d.gd](iron_tide/scripts/buildings/ra3_map_structure_3d.gd)、[uprising_map_loader.gd](iron_tide/scripts/chronicles_tps/uprising_map_loader.gd)、[launch_game.ps1](iron_tide/launch_game.ps1)、[package_windows.py](tools/package_windows.py)、[package_smoke.gd](tools/package_smoke.gd)、[test_package_progress.py](tools/test_package_progress.py)）：
  - **统一 RA3 3D 地图与 3D 矿井/油井贴图加载路径，消除打包版丢失 Mipmap 差异**：`ra3_skirmish_backdrop_3d.gd` 与 `ra3_map_structure_3d.gd` 原在本地散文件启动时通过 `ProjectSettings.globalize_path()` 走 `Image.load_from_file()` + `generate_mipmaps()`，而打包 PCK 后回退至 `load(path)` 读到 `mipmaps/generate=false` 的 83 张 `.ctex` 导致水体/道路/矿井/油井远景失去 Mipmap；现统一改为优先 `ResourceLoader.load(path)`（本地启动与打包 PCK 走完全同一路径），当需要 Mipmap 且目标纹理缺少 Mipmap 时复制 `Image` 自动补生成完整 Mipmap（同步补齐 `uprising_map_loader.gd` 并修正 Godot 4 无头 `has_mipmaps()` 兼容）。
  - **修复 `launch_game.ps1` 版本一致性校验失效与打包工具防线**：`launch_game.ps1` 原用 PowerShell 管道直接捕获 GUI 子系统 `--version` 导致双空字符串误判通过，现复用 `Read-GodotVersion` 强制校验非空且版本一致，并统一 `_console.exe` 正则与 UTF-8 控制台编码；`tools/package_windows.py` 统一 5 个源码/资源目录的 `.gitignore` 冻结扫描并过滤未暂存删除文件，在 Stage 3 新增 Godot PCK 目录表解析与全量运行时资源完备性/孤立 `.import` 自动拦截（`verify_pck_completeness()`），删除孤立的 `assets/ra3/heroes/sparkcore/SUAntiInfantryInfantry.png.import`；`tools/package_smoke.gd` 扩容校验全部 17 个英雄 `.bin`、7 份 `vehicle.json`、`.dds`/`.glb`/`.ogv` 与 3D 地图贴图 Mipmap。
  - **验证范围**：实测 `launch_game.ps1 -PrepareOnly`（6/6 零报错）、`package_game.ps1 -CheckOnly`（5/5 通过）、`tools/test_package_progress.py` **12/12 全绿**（实证拦截历史破包缺失 `.v3d`/`.bin`）及 Godot 4.7.2 无头隔离存档一致性测试全通过（`raw_mip=false → forced_mip=true / 10 级 Mipmap`、矿井/油井 9 级 Mipmap、8/8 `.v3d` + 17/17 `.bin` + `package_smoke.gd` 解析 `OK`）；新一轮完整出包及成品 `IronTide.exe` 有头目检待下次执行 `打包游戏.bat` 验证，详见 [SESSION_2026-12-03_PACKAGE_LAUNCH_PARITY_AUDIT.md](iron_tide/docs/memory/SESSION_2026-12-03_PACKAGE_LAUNCH_PARITY_AUDIT.md)。

- 统一 **「英雄列传」FPS/TPS 全链路阵营色（己方/敌方 3D 单位、建筑、场景道具、后花园、战术雷达、头顶血条、加载页与建造特效）并补齐战中暂停界面阵营色实时切换**（[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd)、[fps_loading.gd](iron_tide/scripts/chronicles_tps/fps_loading.gd)、[tps_billboard_remap.gdshader](iron_tide/shaders/tps_billboard_remap.gdshader)、[hero_3d_visual.gd](iron_tide/scripts/chronicles_tps/hero_3d_visual.gd)、[sprite_billboard.gd](iron_tide/scripts/chronicles_tps/sprite_billboard.gd)、[ra3_prop_library.gd](iron_tide/scripts/chronicles_tps/ra3_prop_library.gd)、[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[garden_builder_3d.gd](iron_tide/scripts/chronicles_tps/garden_builder_3d.gd)、[garden_extra_scenes_3d.gd](iron_tide/scripts/chronicles_tps/garden_extra_scenes_3d.gd)、[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)）：
  - **统一敌方军团基准色与公告板色彩基线**：将 `catalog.gd` 敌方盟军全兵种（含海豹突击队、超时空军团兵、海豹先遣队长与极昼审裁者 Boss）基准色统一为 `#57a8ff`，移除加载页 `PRISM_TITAN` 硬编码 `#ff6842` 与 Boss 二阶段硬编码紫色覆盖，根除玩家选盟军蓝/冰原青/虫群紫等色时敌方同阵营五花八门或撞色的问题；同步将 `tps_billboard_remap.gdshader` 默认 `ambient_tint` 校准为近中性 `vec3(0.98, 0.98, 0.98)` 并以 `Color` 传参匹配 `source_color`，消除主角与友军/敌军步兵之间的偏暗偏蓝色差。
  - **统一场景设施、后花园、施工特效与雷达/血条**：`ra3_prop_library.gd` 支持按 `ally`/`enemy` 区分递归刷新 `ShaderMaterial` 与 `StandardMaterial3D`（`house_std_mats`），修正电台雷达横杆、第二幕北端盟军路障两侧碉堡/闸门、后花园凯旋战旗/地下车库条纹/司令室座椅/靶场警戒旗的硬编码红或错色；己方建塔扫光/施工特效与敌方竣工环同步跟随各自阵营色；`hud.gd` 战术雷达敌方单位/Boss、己方防空车/电台/玩家箭头及头顶血条全部改用动态己方/敌方阵营色并在暂停菜单挂载 `HouseColorPicker` 支持战中实时热切换（`stage.gd` 补齐施工工地、敌我场景物件与 HUD 重绘）。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 5 套 FPS 回归共 **399 / 399 全绿（0 失败、0 报错）**——扩充版 `chronicles_tps_regression` **292/292**、`chronicles_fps_loading_and_weapon_regression` **49/49**、`chronicles_fps_build_wheel_regression` **27/27**、`chronicles_fps_ra3_building_fx_regression` **18/18**、`chronicles_fps_tower_placement_regression` **13/13**；有头真实 GPU 各色板同屏观感待实机试玩确认，详见 [SESSION_2026-12-03_FPS_HOUSE_COLOR_UNIFICATION.md](iron_tide/docs/memory/SESSION_2026-12-03_FPS_HOUSE_COLOR_UNIFICATION.md)。

- 修复 **Windows 发布版打包漏打 FPS 3D 载具 `.v3d` 与主战场英雄 3D 载具 `.bin` 导致打包版敌我载具退化为 2D 纸片的问题**（[package_windows.py](tools/package_windows.py)、[package_smoke.gd](tools/package_smoke.gd)）：
  - **根因**：`tools/package_windows.py` 生成的 `export_presets.cfg` 仅配置 `include_filter="*.json,*.csv,*.txt"`，Godot `all_resources` 导出时自动丢弃自定义二进制扩展名 `.v3d`（`assets/ra2/vxl_3d/*.v3d` 共 8 个）与 `.bin`（`assets/ra3/hero_vehicles/*/*.bin` 共 17 个），导致打包版运行时 `ChroniclesVxl3D.has_vxl_3d()` 全部返回 `false`，FPS 敌方载具（`FV`/`MTNK`/`MGTK`/`SREF`/`PRISM_TITAN_BOSS`）与己方载具（`HTNK`/`TTNK`/`HTK`/`PDPLANE`）全线静默回退 2D 贴纸或缺失模型。
  - **修复与防回归**：在 `tools/package_windows.py` 将 `include_filter` 补全为 `"*.json,*.csv,*.txt,*.v3d,*.bin"`；在 `tools/package_smoke.gd` 的 `verify_battle_assets()` 补齐全部 8 个 `.v3d`（含 `V3D1` 头校验）与 7 辆英雄载具 `.bin` 的打包存在性断言。
  - **验证范围**：Godot 4.7.2 无头隔离实测源码下 8/8 `.v3d` 与全部 FPS 敌我载具（`FV`/`MTNK`/`MGTK`/`SREF`/`PRISM_TITAN_BOSS`/`HTNK`/`TTNK`/`HTK`/`PDPLANE`）100% 挂接真 3D 网格（`bb=false`），`package_smoke.gd` 语法解析 `OK`；待下次重新执行 Windows 打包并在成品 `IronTide.exe` 中目检确认，详见 [SESSION_2026-12-03_PACKAGE_V3D_BIN_EXPORT_FIX.md](iron_tide/docs/memory/SESSION_2026-12-03_PACKAGE_V3D_BIN_EXPORT_FIX.md)。

- 完成 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）特效统一缩放校准、3D 特效动态超采样与基地/防御塔 4 朝向格子对齐摆放**（[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[cnc4_projectile_3d.gd](iron_tide/scripts/units/cnc4_projectile_3d.gd)、[cnc4_wreck_3d.gd](iron_tide/scripts/units/cnc4_wreck_3d.gd)、[cnc4_droppod_3d.gd](iron_tide/scripts/units/cnc4_droppod_3d.gd)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[construction_repack.gd](iron_tide/scripts/world/construction_repack.gd)、[construction_transition.gd](iron_tide/scripts/world/construction_transition.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[battle_snapshot.gd](iron_tide/scripts/save/battle_snapshot.gd)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[generate_gdi_pack.mjs](tools/cnc4/generate_gdi_pack.mjs)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **C&C4 特效统一缩放体系与 3D 动态超采样**：在 `Cnc4GdiFx` 建立统一收敛缩放系数（`FX_SCALE = 0.68`、`LASER_WIDTH_SCALE = 0.68`、`PROJECTILE_FX_SCALE = 0.72`），整体收紧此前偏大糊脸的 2D 炮口焰、爆炸、烟火、激光宽度（并补齐激光收尾渐细）与弹体尾迹；`Cnc4Projectile3D` 收敛三档 3D 加农弹（`0.42 / 0.58 / 0.74`）并修正 `GDIRocketMedium` 过度放大 `1.65` 与 `X: -25.5..+5.4` 偏心导致尾部被正交框截断的问题（居中 `ROCKET_CENTER_OFFSET = Vector3(10, 0, 0)` + `ROCKET_SCALE = 0.82`）；`Cnc4Wreck3D`（`0.78`）与 `Cnc4DropPod3D`（`0.76` 且相机对齐全仓 `/ 1.5` 投影比例）同步收敛尺寸，三大 3D 特效全部接入 `Ra3FxResolution.update()` 随镜头放大动态升采样防发糊；防御爬行者 3D 水晶护盾由偏矮露顶的 `(0.38, 0.34, 0.38)` 校准为 `(0.50, 0.44, 0.46)` 并扩宽画框边距至 `296` 完整罩住车顶。
  - **C&C4 基地与防御塔 4 朝向格子对齐摆放（100% 兼容旧建筑与存档）**：建立 4 向正交格朝向体系（`0` 东北 `4x3`、`1` 东南 `3x4` 默认、`2` 西南 `4x3`、`3` 西北 `3x4`），根除原写死 `-45°` 机身与等距格网斜偏 45° 的问题；`Building.foundation_cells_for_data()` / `placement_poly()` 仅对 `cnc4_model` 在奇数朝向互换 `4x3 ↔ 3x4`（RA2/YR/RA3 传统建筑零影响），同步联动碰撞多边形、选中框、`build_spot_ok()` 与 EA `BaseCrawlerStructure.xml` 局部 `+X` 正面机库优先出兵口；MCV 选址（`mcv_site`）与 C&C4 防御塔放置预览支持按 `R` / `Shift+R` 顺逆时针 90° 旋转，实时切换 4 向缓存 3D 幽灵、旋转格网、正面青色出兵方向箭头与预览字幕；MCV 原地展开无缝继承车头最近 4 向、基地收起回写 MCV 朝向，且朝向存入 `special["cnc4_facing"]` 并由 `battle_snapshot.gd` 读档自动恢复。
  - **验证范围**：Godot 4.7.2 无头 `--import` `IMPORT_EXIT=0` 零报错；隔离存档无头实测扩充版 `cnc4_gdi_skirmish_regression.tscn` **525 / 525 全绿（`FAIL=0`, `ENGINE_ERRS=0`, `EXIT=0`）**；RTX 5060 Ti 私有隔离桌面真机 GPU 实拍 `visual-check-scale-facing/` `godot.log` **0 ERROR / 0 WARNING**，亲眼目检 `gdi_combat_fx_anim.png`、`gdi_mcv_deploy_preview.png` 与 `gdi_base_build_anim.png` 确认收紧后的激光/3D 弹体/空降舱比例、完整包裹车顶的防御护盾穹顶与 4 朝向网格对齐预览/摆放全部实机生效；有头交互按 `R` 旋转手感与长局观感待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 完成 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）骨骼动画防抽搐重构与 EA 原版 1:1 核心战斗机制补齐（方向性护甲、5×5 精确克制链、爆破溅射、奥卡风筝与泰坦防空穿透）**（[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[unit_status.gd](iron_tide/scripts/ui/unit_status.gd)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **彻底根治 C&C4 骨骼动画抽搐与炮塔甩头（对齐 RA3 原生管线）**：消除 15Hz 物理 vs 30Hz 渲染下的 `fposmod(clip_time * fps * speed_mul)` 瞬时乘法跳帧改为单调速度积分推进；用跨物理步低通滤波角速度 + 迟滞计时替换单帧角度差分，消除转向时每 33ms 反复切 `TRNL/TRNR` 与前轮哆嗦；在叠加炮塔/后坐力/车轮前缓存纯动画骨骼姿态用于混合起点并过滤父子嵌套 `turret_bones`，同时移除建筑 `trigger_fire()` 强制瞬移 `_turret_angle`（修复守护者开火 79.2° 与爬行者 20.5° 甩头至 0.0°）；改由 `cnc4_fire_seq` 脉冲 + 独立炮口闪光驱动完整站立 `ATKA`（移动射击不再打断 `RUNA/MOVA`），循环帧号改为 `total_frames - 1.0` 消除末帧顿挫。
  - **EA 原版 1:1 方向性护甲与 `GlobalData/Armor.xml` 精确 5×5 `CombatChain`**：为猎手/泰坦（`MediumGroundArmor`）、奥卡（`MediumAirArmor`）与三系 MCV（`AssaultArmor`）接入正面 `100%` / 侧面 `125%` / 背面 `150%` 方向性受击倍率及 `背击 ×1.5` 提示（步兵/展开基地/防御塔保持全向 100%）；严格按 `Armor.xml` 修正护甲分类与 5×5 克制倍率（`GUN` 克轻甲、`CANNON` 克中甲地面、`ROCKET` 克中甲空军、`LASER` 克重甲含 `HeavyStructureArmor`、`BLAST` 克强化/建筑，强克 1.35× 切紫蓝强化特效、受阻 0.75×/0.50×），并在 `unit_status.gd` 展示精确护甲与侧背脆弱/风筝状态。
  - **防御爬行者 `BLAST` 100px 溅射、MCV 移速 70/60/80、奥卡残弹风筝与泰坦防空穿透**：补齐防御爬行者基地/MCV `splash = 100`、导弹塔 `splash = 22` / `pre_attack_delay = 0.1s` 与三系 MCV 顶层精确移速 `70 / 60 / 80`；落实 AI 奥卡 `UseKitingBehavior`（残弹 `≤ 10%` 停火拉开，回填 `≥ 50%` 返场接战）；泰坦双联/精锐激光对齐 EA `3.0s / 40%` 减速与 `-50%` 破闪避并支持对空直线穿透。
  - **EA `Locomotor.xml` 转向手感、三系 300px 维修光环、残血逃生提速、5s 跃迁与奥卡 3D 动态压坡**：按 `TurnTimeSeconds` 对齐猎手 `257` / 泰坦 `180` / 奥卡 `225` / 进攻与防御 MCV `72` / 支援 MCV `90` 转向速率；按 `BaseCrawlerStructure.xml` 为三系爬行者基地统一 `300px` 友军维修光环，为进攻/防御 MCV 接入 `MaxSpeedDamaged = 120%`（HP ≤ 50% 自动 `+20%` 残血撤退加速）；区域装甲兵 E「喷气跃迁」CD 对齐 EA `5.0s`；为奥卡加入前飞俯冲前倾与转弯压坡滚转 3D 姿态；为守护者/导弹塔接入升级态 `ReinforcedArmor` 与导弹塔 `AIDU` 待机动画。
  - **全画幅真 3D 轨道空降舱下落演出（零 2D 假平移、零裸体爬行者飘空）**：重构 [cnc4_droppod_3d.gd](iron_tide/scripts/units/cnc4_droppod_3d.gd) 为 `512×1024`（逻辑 `360×720`、`MSAA_4X`）高空全景真 3D `SubViewport` 与严格 `-30°` 等距对齐相机，彻底移除旧版 2D `drop_lift` 假平移与下落期裸体爬行者飘空穿帮（下落 `0.65s` 期间爬行者藏于舱内，仅绘紧缩着陆投影，触地瞬间现身并无缝展开 `UT1`）；完整呈现 EA `GDI_CRAWLER_DP_MOVC` 三段真 3D 演出（高空俯冲砸地 → 40+ 金属花瓣四散爆开 → 顶盖三引擎重燃旋转冲天飞回轨道），并在 `FXExhaust01/02/03` 三喷口挂接白炽核+橘红等离子渐隐 3D 尾焰锥与实时 3D 反推点光源。
  - **验证范围**：隔离存档无头实测扩充版 `cnc4_gdi_skirmish_regression.tscn` 全绿（`errors=0, ENGINE_ERRS=0`）；RTX 5060 Ti 私有隔离桌面真机 GPU 实拍 `gdi_base_build_anim.png` 确认 `godot.log` **0 ERROR / 0 WARNING**，目检高空 3D 空降舱俯冲、等离子尾焰与顶盖旋转升空全部生效；有头实机动画观感、转向微操、绕后背击手感与空降节奏待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 调整 **RA2 与 RA3 节奏中和（靠齐 RA3 节奏）并补齐 RA3、百合子与 C&C4 全量原生 1× 墙钟时钟归一**（[battle_clock.gd](iron_tide/scripts/rules/battle_clock.gd)、[yr_movement.gd](iron_tide/scripts/rules/yr_movement.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd)、[ra3_soviet.gd](iron_tide/scripts/units/ra3_soviet.gd)、[yuriko.gd](iron_tide/scripts/units/yuriko.gd)、[ra3_mirage.gd](iron_tide/scripts/units/ra3_mirage.gd)、[ra3_expansion.gd](iron_tide/scripts/units/ra3_expansion.gd)、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[yuriko_bar.gd](iron_tide/scripts/ui/yuriko_bar.gd) 及全部 RA3/C&C4 3D 模型与特效脚本）：
  - **补齐 RA3、百合子与 C&C4 非移速时钟 1× 墙钟归一（根除 2× 超速与 4× 速转弯）**：在 `BattleClock` 新增 `native_seconds_clock()`、`native_delta()`、`native_visual_delta()`（菜单/展台保持 1.0× 不慢放）与 `native_real_seconds()`，保留 `1× = 30 刻/秒` 底座与 60 刻等效产线不变，将 RA3（幻影/未来坦克/先锋炮艇/磁暴/天启/收割者及部署炮塔）、百合子与 C&C4（GDI 全部单位与爬行者/防御塔）的武器冷却/连射/弹匣装填、主动技能 CD 与持续时间、天启 1.5s 移动碾压与鱼叉拉拽研磨、短路 EMP、收割者跳跃、百合子 180s 驻场、C&C4 轨道空降/展开/收起/能量护盾/被动收入与维修光环、投射物飞行、全部 3D 骨骼动画与特效计时统一归一至标准 1× 墙钟（同步移除 `FAST_TANK_TURN_IDS` 对 4 辆 RA3 坦克的额外 2× 转向叠加，恢复原版 `180/90/60°/s` 转向，并在 HUD 技能栏与百合子专属栏正确显示真实冷却秒数）。
  - **温和下调 RA2 地面载具与舰船移速（`×0.78`）靠齐 RA3 节奏**：在 `YrMovement` 对采用 `/65` 除数的 RA2 载具（`drive`）、舰船（`ship`）及非步兵超时空载具（`CMIN` 等）统一乘以 `VEHICLE_NAVAL_PACE_SCALE = 0.78`（经典与扩展模式统一生效：灰熊 `177.7 → 138.6 px/s`、犀牛 `152.3 → 118.8 px/s`、天启 `101.5 → 79.2 px/s`、驱逐舰 `152.3 → 118.8 px/s`），保留 RA2 步兵（大兵 `66.0`、谭雅 `79.2`）、气垫（`99.0`）、空军、导弹移速及 2.0s 主炮射速与产线不变，旧存档通过 `rebase_restored_movement()` 自动幂等重基准。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` 0 报错，通过 9 套无头回归共 **1,241 / 1,241 项全绿（0 失败）**——`yr_movement_regression` **302/302**、`battle_clock_regression` **624/624**（含新增 `R3MIRAGE` 与 `C4GDI_HUNTER` 真实物理墙钟 1× 开火间隔实测）、`ra3_sdk_timing_regression` **116/116**、`ra3_mirage_regression` **47/47**、`ra3_expansion_regression` **45/45**、`ra3_gunship_flight_regression` **15/15**、`ra3_apocalypse_crush_regression` **33/33**（精确 90 步 / 1.5 墙钟秒）、`battle_speed_settings` **22/22** 与综合专项验证 **37/37**（`cnc4_gdi_skirmish_regression` 末尾 618 行暂受同仓并行开发段落 `b_bld` 阻塞未跑至结尾，C&C4 核心计时已由综合专项与 `battle_clock_regression` 独立验证）；有头实机 RA2/RA3/C&C4 混战手感与 3D 动画节奏待试玩确认，详见 [SESSION_2026-12-03_RA2_RA3_PACE_HARMONIZE.md](iron_tide/docs/memory/SESSION_2026-12-03_RA2_RA3_PACE_HARMONIZE.md)。

- 完成 **战场大头热点专项性能优化第三十八批（`O208–O212-clean`，尤复速度 4 基准节奏、开启 Auto W 口径、零降低 AI 频率/强度与画质）**（[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[unit_selection_outline.gd](iron_tide/scripts/ui/unit_selection_outline.gd)、[minimap.gd](iron_tide/scripts/ui/minimap.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[build_range_preview.gd](iron_tide/scripts/world/build_range_preview.gd)、[skirmish_economy.gd](iron_tide/scripts/world/skirmish_economy.gd)、[skirmish_tactics.gd](iron_tide/scripts/world/skirmish_tactics.gd)、[house_ai.gd](iron_tide/scripts/world/house_ai.gd)、[local_traffic.gd](iron_tide/scripts/units/local_traffic.gd)、[battle_neighborhood.gd](iron_tide/scripts/world/battle_neighborhood.gd)、[path_service.gd](iron_tide/scripts/world/path_service.gd)）：
  - **严格聚焦真大头 + 实证剥离 3 项负收益/成本转移子项**：合入 5 项经满编同源 0 差异 ABBA 与 30s 动态实战双验证的硬收益优化——`O208` 修复 `FogOfWar._apply_live_masks()` 误清 `_broadcast_masks` 导致每 0.2s 重建 10 座超武掩码的缺陷，扩面视野快路（`_SF_PROG_V2` + 内联常规防空单位视野）、同盟全等 `visible_cells` `duplicate()` 复用及 `Building._BSF_FOG_VIS` 位掩码；`O209` `UnitSelectionOutline` 相机缓存/换帧快路/`end()` 命中快退 + `MiniMap` 矿点标量与建筑位过滤；`O210` `Unit._weapon_domain_valid()` 与 `Battle.actor_visible_to_slot()` 建筑迷雾位快路；`O211` 修复 `BuildRangePreview.provides_range`/`adjacency_distance` 因深拷贝 `Building.data` 导致的 99.6% 缓存穿透，`SkirmishEconomy.placement()` 与 `HouseAI.building_site()` 前置 `zones` 标量包盒快筛（满编 5-AI ABBA 分别降 **−77.78%** / **−82.78%**）并清除 `HouseAI` 闭包分配；`O212` `BattleNeighborhood` 新增 `128×128` 64px 精细避障平铺网格 `_tgrid` 与零字典 `traffic_region_lt`/`unit_region_unchanged_lt` + `LocalTraffic` 空近邻快退、`_SF_TRAFFIC` 覆盖 `CONGESTION`、`_congestion_blocker_ahead` 走 64px 细网格与 `bridge_direction` 桥格秒退。同步按实测当场剥离了 ABBA/30s 实战判退的 3 项子方案（`_refresh_target` 前置迷雾查表、`can_settle` 替换 C++ `intersect_shape`、`ShpDetail.draw` 单文件缓存）。
  - **验证范围与同窗对账结果**：清理全部临时探针（`TMP_REMAINING=0`），通过全部 **26 套无头回归（18 套官方标准 + 3 套桥/建筑动画专项 + `cadence_saved` + `ai_strategy_cadence_saved` + `fog_building_memory` + `selection_outline` + `world_health_batch`，全部 `EC=0 / failed=0`）**；13 个纯净脚本 3-way 精准同步生产仓（0 冲突残留，`Building._BSF_FOG_VIS := 1 << 13` 避让生产独有位），无头加载 `battle.tscn` 实测 `EC=0 / ERR_COUNT=0`。同窗 6 场 30s 开启 Auto W 满编压测（全 0 报错、`auto_w_disabled=False`、关闭自动存档）：Release 1.5× 主压力档在背景负载一致（`otherCPU 22.9% → 22.3%`）下帧率由 **`28.78 → 31.02 FPS`（+2.24 FPS，首次稳破 30 FPS）**、P50 **`38.90 → 28.72 ms`（−10.18 ms / −26.2%）**、P95 **`60.90 → 58.04 ms`（−2.86 ms）**、慢帧率 `53.1% → 49.0%`（`450` 步 / `90.12s`）；Release 1.0× 在逆风 `otherCPU 26.8% → 30.4%` 下录得 **`33.34 → 33.96 FPS`**（P50 `24.03 → 22.62 ms`、P95 `57.55 → 56.76 ms`，`450` 步 / `60.09s`）；Native 1.5× 录得 **`11.89 → 12.30 FPS`**（P95 `120.63 → 114.81 ms`，`352` 步 / `70.30s`），经 4 未改探针归一化 4 大宏观入口全线净降（`Unit._physics_process −2.6%`、`Unit._draw −4.6%`、`Building._draw −1.3%`、`Building._process −0.5%`），实证 `FogOfWar.rebuild −6.1%`（`_unit_vision_radius` 调用 **−48.4%** / 耗时 **−22.5%**）、`UnitSelectionOutline.end −32.0%`、`MiniMap._refresh_ore_marks −22.2%`、`Battle.actor_visible_to_slot −7.2%`、`HouseAI.run_decisions −6.7%`（`_manage_base −8.0%`、`expansion_site_ok −10.1%`）、`LocalTraffic.apply −10.0%`（`_exact_avoidance_contacts −15.3%`、`_congestion_blocker_ahead −19.1%`、`traffic_contact_buckets −24.7%`、`_traffic_collision_exceptions −19.5%`）；有头真实 GPU 与终极 `1× 60 FPS (P95 ≤ 16.67 ms)` / `1.5× P95 ≤ 33.33 ms` 验收尚未达标，详见 [SESSION_2026-12-02_PERF_BATCH_O208_O212.md](iron_tide/docs/memory/SESSION_2026-12-02_PERF_BATCH_O208_O212.md) 与 [O212 交接手册](iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O212.md)。

- 完成 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）全面 EA 源码对账补齐：原版 3D 轨道空降舱与防御爬行者 3D 能量护盾、全员统一弹匣填装体系、战斗克制链（`CombatChain`）、移动射击与三系 MCV 自卫武装**（[cnc4_droppod_3d.gd](iron_tide/scripts/units/cnc4_droppod_3d.gd)、[cnc4_shield_3d.gdshader](iron_tide/shaders/cnc4_shield_3d.gdshader)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[unit_status.gd](iron_tide/scripts/ui/unit_status.gd)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[extract_gdi_prototype.mjs](tools/cnc4/extract_gdi_prototype.mjs)、[extract_gdi_3d_fx.mjs](tools/cnc4/extract_gdi_3d_fx.mjs)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **EA 原版 3D 轨道空降舱与防御爬行者 3D 能量护盾**：从 `StaticStream.big` 直提 9,856 三角面原版空降舱 `GDI_CRAWLER_DP_SKN` + 107 帧 `GDI_CRAWLER_DP_MOVC` 骨骼降落花瓣爆开动画 + 3 张 PBR 贴图，新建 `Cnc4DropPod3D` 接入开局空降；直提 960 三角面原版防御爬行者护盾 `FXSHIELDLARGEB` 与 `FXAbaloneEnv3.png` × `FXShieldBlue.png` 双层反向滚动贴图（全开 Mipmap），新建 `cnc4_shield_3d.gdshader` 共享深度缓冲渲染，并为防御爬行者（基地 + MCV）接入 600 点可吸收伤害、脱战 4 秒自动回充且收放继承的 EA 能量护盾与头顶蓝护盾条。
  - **全员统一 C&C4 弹匣填装体系与战斗克制链（`CombatChain`）**：`Cnc4GdiAbilities` 抽象通用 `cnc4_clip`（支持 `one_at_a_time` 逐发装填与 `auto` 整匣装填、头顶弹匣格与琥珀装填条）全面接入单位与建筑——奥卡严格对齐 EA `ClipSize=5, ONE_AT_A_TIME, ClipReloadTime=10.0s`（2.0s/发）并补齐 `ammo_load` 单发装弹音、移除多余 `2.8s` 冷却；导弹防御塔对齐 `ClipSize=2 / 4.8s` 装填；三系爬行者（含基地与 MCV）分别对齐 `2发/2.5s`（进攻）、`2发/3.5s` 仅对地爆破炮（防御）、`4发/4.0s` 防空/对地导弹（支援）；新增 `combat_chain()`（`STRONG` ×1.25 且自动切换 EA 强化紫蓝 3D 弹体与激光、`WEAK` ×0.80、`EQUAL` ×1.0）。
  - **移动射击、三系 MCV 自卫武装、泰坦 1.0s 对空激光与音频纠错**：`unit.gd` 对 `can_fire_while_moving` 单位（区域装甲兵、猎手、奥卡、三系 MCV）放行行进间开火并联动移动 `-50%` 命中与 `OVERSHOOT` 过射；泰坦 Mk.II 对齐 EA `PreAttackDelay = 1.0s` 与 `BaseLaserWeapon` 对空激光（`ra2_aa = true`）；三系爬行者血量对齐 EA `3000 / 3000(+600盾) / 2000` 并补齐三辆移动爬行者 MCV 自卫武器与炮口骨骼；修复 `C4GDI_CRAWLER` / `C4GDI_MCV` `deploy` 错绑 Nod `NBLarge_dieExplo` 爆炸音改为原版 `GUmcv_upak*` 展开机械音，同步在 `unit_status.gd` 展示全套 C&C4 弹匣、护盾、破闪避与固有被动状态。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 报错（全部新增贴图开启 Mipmap）；隔离存档无头实测扩充版 `cnc4_gdi_skirmish_regression.tscn` **477 / 477 全绿（`FAIL=0`, `EXIT=0`）**；RTX 5060 Ti 私有隔离桌面真机 GPU 截屏实测 `godot.log` **0 ERROR / 0 WARNING**（`droppod3d=1 shield_vis=true`），亲眼目检 `gdi_base_build_anim.png` 确认 3D `FXSHIELDLARGEB` 双层滚动水晶护盾罩、全员弹匣与护盾条、3D 轨道空降舱与防御塔拔地建造全部实机生效；有头完整实战手感待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 补齐 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）基地轨道空降、双阶段展开/收起变形、防御塔拔地建造与造兵工坊全流程建造动画**（[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[construction_repack.gd](iron_tide/scripts/world/construction_repack.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **开局三系爬行者轨道空降与原版 `UT1` 展开**：`choose_cnc4_crawler_class()` 移除原先糊住基地本体的 150px 原地爆炸贴图，改为高空轨道导引光束 + 爬行者 `0.55s` 垂直俯冲降落（带底部反推橙焰 3D 点光与缩小→放大落地阴影）→ 触地脚底外扩尘土冲击波 → 完整对齐 EA `GlobalDefines.xml` 的 `2.00s`（进攻/防御）/ `1.50s`（支援）`UT1` 展墙升塔变形与持续钻地尘土（`GDICrawlerB_DrillDust`/`UnpackDust`），并在脚下绘制青蓝展开进度条；开局防御系附赠守护者火炮同步触发 `1.50s` `BLDA` 拔地建造与基地构建光束。
  - **防御塔放置与施工动画彻底对齐 EA `StructureUnpackUpdate`**：修复 `building.gd` 拍地施工（`under_construction = true`）时错误叠加 `1.5s` `_buildup_left` 导致的双重跳帧穿帮，改由 `build_elapsed / build_total` 丝滑驱动 `BLDA` 升起；侧栏就绪拍下守护者（`1.50s`）与导弹塔（`1.00s`）时由防御爬行者射出 GDI 构建光束并联动 `play_production_animation()` 开门，防御塔在地下裁切（`ground_clip_y = -0.5`）下旋转拔地升起并伴随 `Con_Small` 施工扬尘，且展开期间禁止从地下提前偷跑开火；同步为爬行者分级配置 `ground_clip_y`（展开/收起 `-0.5` 裁切地下护墙、常态 `-13.0` 完整保留四根接地脚掌同时藏起地下未解锁 T2/T3 部件）。
  - **基地造兵/造防御塔实时工坊动效与 MCV 展开同步**：新增 `Building.is_cnc4_producing()` 统一覆盖单位生产与防御塔建造队列，期间点亮机库 3D 呼吸蓝白工坊光 `build_light`、阵营能量流加速 `2.2×`、周期迸发原版蓝白焊花与闪光；机库预开门由固定 72% 改为按实际剩余时间 `≤ 1.60s` 精准开启 `T1_BLDA` → `UT1_DOPN` 等出厂；MCV 阶段 1 展开 `DPLY` 按 `1.0 - dleft / dtotal` 严格映射帧进度（支援舰恢复完整 `1.00s` 垂降不再 2× 闪没）并叠加四脚钻地扬尘。
  - **验证范围**：Godot 4.7.2 无头 `--import` `IMPORT_EXIT=0` 零报错；隔离存档无头实测扩充版 `cnc4_gdi_skirmish_regression.tscn` **435 / 435 全绿（`FAIL=0`, `ENGINE_ERRS=0`, `EXIT=0`）**；RTX 5060 Ti 私有隔离桌面真机 GPU 截屏实测 `godot.log` **0 ERROR / 0 WARNING**，亲眼目检新增 `gdi_base_build_anim.png` 确认轨道空降垂直降落、防御爬行者 `UT1` 展墙中段、两座防御塔 `BLDA` 破土半截与构建光束、支援爬行者造兵蓝光与开门全部实机生效；有头实机完整对局手感待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 完成 **战场大头热点专项性能优化第三十七批（`O203–O207`，尤复速度 4 基准节奏、开启 Auto W 口径、零降低 AI 频率/强度与画质）**（[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[progression_expansion.gd](iron_tide/scripts/units/progression_expansion.gd)、[unit_expansion_idle.gd](iron_tide/scripts/units/unit_expansion_idle.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[ground.gd](iron_tide/scripts/world/ground.gd)、[unit_status.gd](iron_tide/scripts/ui/unit_status.gd)、[vehicle_passages.gd](iron_tide/scripts/world/vehicle_passages.gd)、[path_service.gd](iron_tide/scripts/world/path_service.gd)、[bridge_damage.gd](iron_tide/scripts/world/bridge_damage.gd)）：
  - **严格聚焦真大头 + 实战剥离全部 6 项负收益/成本转移子项**：合入 5 项经同源 0 差异 ABBA 与 30s 动态满编实战双验证的硬收益优化——`O203` `FogOfWar` 10 座静止超武敌方广播视野合并为每盟常驻 `_broadcast_masks`（1 次 `blit_rect_mask` 替代每 0.2s 重复 `_broadcast_site_sight`）；`O204` `ProgressionExpansion.tick` 缓存 `_v1_inert_ref`/`_v2_ineligible_passive`（98.8% 命中跳过 `try_tick_with_state` 与 8 键 `has_all`）+ `Unit._tick_skills` 单技能无循环与惰性直退；`O205` `Building._process` 单键 `_b_sk0` 快路 + 生产/建造/前置跳过非远征与非战役分支 + 堵塞出口与卸矿车同物理帧缓存；`O206` `Unit._weapon_for_target` `_SF_WEAPON_MOD` 位掩码快路（消灭 54 万次字典查表）+ `_visual_lift` 整型校验 + `Battle._overpass` 缓存；`O207` `Battle._draw_hp_overlay` 建筑 `_BSF_OVERLAY` 位过滤 + `Unit._SF_PROG_V2` 分流 + `VehiclePassages.add_shape_with_bounds` 标量零字典通道重建 + `PathService._stamp_blocker` 复用 `Building._fp_aabb_local`/`is_wall_type` + `BridgeDamage.restore` 缓存直读 `world.ground`。同时按实测严格判退并剥离了单帧快但 30s 动态实战反亏或发生栈帧成本转移的 6 项子方案（`SightBatch.settled_mask`、`HeldSightLeases` 改 `PackedInt32Array`、`VacatedScratch`、`Unit._physics_process` 内联 `_sync_special_flags`、17 项大 `if` 快退等）。
  - **验证范围与同窗对账结果**：清理全部临时探针（`TMP_REMAINING=0`），通过全部 **25 套无头回归（18 套官方标准 + 3 套桥/建筑动画专项 + `cadence_saved` + `ai_strategy_cadence_saved` + `selection_outline` + `world_health_batch`，全部 `EC=0 / failed=0`）**，11 个修改脚本精准同步至生产仓后无头加载 `battle.tscn` 实测 `EC=0 / ERR_COUNT=0`。同窗 6 场 30s 开启 Auto W 满编压测（全 0 报错、`auto_w_disabled=False`、关闭自动存档）：Native 1.5× 经 7 个未改探针归一化单步 Gameplay Self 由 `58.25 → 57.63 ms/step`（**−1.07%**），实证 `_broadcast_site_sight` **`1,770 → 0`（−100%）**、`_apply_building_sight` **−80.9%**、`ProgressionExpansion.tick` **−12.7%**（`try_tick_with_state` **−79.9%**）、`Building._process` self **−9.0%** / `production_work_rate` **−19.6%**、`_weapon_for_target` **−8.3% / self −14.6%**、`_visual_lift` **−14.9% / self −44.5%**、`_draw_hp_overlay` **−20.7% / self −10.0%**、`PathService.rebuild_terrain` **−18.5%**（单次 `5.06 ms/c`）、`BridgeDamage.restore` **−25.9%**（单次 `9.17 ms/c`）；整帧同窗对照（白天窗 `otherCPU 22%–24%`）录得 Release 1.0× **`36.13 → 36.97 FPS`**（P50 `20.74 → 19.82 ms`、P95 `56.24 → 54.59 ms`、Max `114.5 → 105.2 ms`、慢帧 `56.9% → 55.0%`，`450` 步 / `60.07s`）、Release 1.5× `26.71 → 26.38 FPS`（Max `115.0 → 109.5 ms`，`449` 步 / `89.79s`，`otherCPU 23.2% → 24.1%`）、Native 1.5× `12.99 → 12.35 FPS`（P99 `140.00 → 135.22 ms`，`356` 步 / `71.10s`，`otherCPU 21.8% → 23.6%`）；有头真实 GPU 验收与终极 `1× 60 / 1.5× 30 FPS` 目标尚未达标，详见 [SESSION_2026-12-02_PERF_BATCH_O203_O207.md](iron_tide/docs/memory/SESSION_2026-12-02_PERF_BATCH_O203_O207.md) 与 [O207 交接手册](iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O207.md)。

- 修复 **正常退出游戏时触发 `RendererViewport` / `TextServerAdvanced` 字体与大量 GL 纹理 / `ObjectDB` 泄漏报错导致启动器报错弹窗问题**（[unit_skin_picker.gd](iron_tide/scripts/ui/unit_skin_picker.gd)、[hero_progression.gd](iron_tide/scripts/ui/hero_progression.gd)、[refit_skin_regression.gd](iron_tide/tests/refit_skin_regression.gd)）：
  - **根治 `UnitSkinPicker` 脱离树 `OptionButton` 泄漏**：原成员声明处直接实例化 `picker := OptionButton.new()` 与 `status := Label.new()`，在「驻防 → 单位养成」查看任意无多款皮肤的单位时因 `if not visible: return` 提前返回导致 `OptionButton`（及其内部 `PopupMenu` 所持有的 `RendererViewport`、`Canvas`、10 余个控件以及 `ThemeDB` 主题图标与字体图集纹理引用）永久孤儿泄漏；改为仅在确认 `visible == true` 时再实例化并挂入场景树，并补齐空指针守卫。
  - **根治 `HeroProgression` 覆盖初始化 `HBoxContainer` 泄漏**：移除 `_escort_pills` 与 `_survival_pills` 成员声明处的冗余 `HBoxContainer.new()`（原先在 `_build_page_talents()` 中直接覆写为子栏容器，导致每次打开驻防界面固定泄漏 2 个 `HBoxContainer`）。
  - **验证范围**：Godot 4.7.2 无头 `--import` `EC=0` 零报错；无头隔离存档实测 `--verbose` 专项复现（`meta.tscn` 切至单位养成连续查看 2 个无多皮肤单位后退出）由 `2 Viewport / 2 Canvas / 26 CanvasItem / 136 ObjectDB` 降至 **0 泄漏 / 0 报错**，并通过扩充版 `refit_skin_regression` **150 / 150**、`hero_progression_layout_b_regression` **55 / 55**、`night_skin_purchase_regression` **86 / 86** 与 `night_hunter_skin_regression` **4,489 / 4,489**（合计 **4,780 / 4,780 全绿，0 泄漏，0 报错**）；有头 GLES3 完整游玩退出日志待下次实机启动退出确认，详见 [SESSION_2026-12-02_UI_EXIT_LEAK_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_UI_EXIT_LEAK_FIX.md)。

- 完善 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）全量 EA 源码对账修复：MCV 3D 展开预览与 `4x3`/`2x2` 原版占地、C&C4 MISS/闪避/过射机制、泰坦蓄力前摇与奥卡逐发弹匣、全员 134 条 EA 真声语音重提**（[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[extract_gdi_prototype.mjs](tools/cnc4/extract_gdi_prototype.mjs)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **MCV 3D 展开预览与原版真实占地面积**：依据 EA `GDICrawlerA/B/CStructure.xml`（`PlacementShape MajorRadius=80, MinorRadius=60`）与 `GDIStructureC/D.xml`，为三系爬行者基地补齐 `"foundation": "4x3"`（原始 `160×120`，彻底根治原先缺 `foundation` 退化为小方块导致的建筑互相插穿）、为守护者火炮与导弹防御塔补齐 `"foundation": "2x2"`；在 `Cnc4BuildingModel` 新增离屏单帧缓存的 3D 展开模型预览纹理 `preview_texture()`，接通 `battle.gd` 的 `mcv_site`（按 `E` / 悬停「展开基地」按钮 / 按 `J` 当前不可展开时自动切选址）与防御塔建造预览——实时展示绿/红半透明 3D 展开模型、内部 `4x3`/`2x2` 格子线、爬行者建造范围圈与防御/支援爬行者维修光环圈，取消误显「（简易预览）」。
  - **EA 原版 C&C4 MISS / 闪避 / 移动精度惩罚 / 过射与偏飞机制**：依据 `Weapon.xml` 实现 `Cnc4GdiAbilities.roll_hit()` 与 `dodge_chance()`（零影响 RA2/YR/RA3 单位）——加农炮（区域装甲兵/猎手/守护者/爬行者）移动射击命中 `-50%` 且 MISS 时炮弹真实 `OVERSHOOT` 越过目标砸在后方空地、0 伤害并弹银白战术 `MISS` 飘字；导弹（奥卡/导弹塔/支援爬行者）攻击移动目标命中 `-50%` 且 MISS 时甩尾偏飞 `50px` 砸地爆炸；区域装甲兵 Q「战术冲刺」改按原版提供 `+50%` 真闪避率（连泰坦激光也会对高闪避目标触发 `FX_GDILaser_Medium_Miss` 偏射烧地）；泰坦激光（`-25%` / 双联 `-50%`）与守护者火炮（`-50%`）命中后施加破闪避减益。
  - **4 单位 EA 原版战斗手感与 134 条真声语音彻底纠错**：对齐猎手 `900 HP / 110 速`、奥卡 `600 HP / 130 速`、步兵 `80 速`、泰坦 `900 HP / 90 速`；泰坦接入 `0.65s` `PreAttackDelay` 蓄力前摇联动炮口 3D 能量球剧烈聚能；奥卡接入 EA `ONE_AT_A_TIME` 5 发独立逐发装填、头顶 `DRAW_AMMO_BAR` 5 格天蓝弹药条、原版装弹音与 AI 弹空自动风筝回撤（`UseKitingBehavior`）并补提 `RVRS` 倒飞动画；修复 `extract_gdi_prototype.mjs` 因 `queue.pop()` 后进先出丢光 `Multisound` 人声子事件并串入机械音/Nod 步兵杂音的缺陷（改为 BFS 优先 `voi` 真声），重提全部 12 对象 134 条原版 WAV——恢复区域装甲兵/猎手/泰坦/奥卡/三系爬行者全员真人选中语音，清除守护者/导弹塔混入的 `NUEnlig`/`NUDevou` 杂音，修正支援爬行者开火为原版导弹发射音、补齐支援母舰/防御爬行者专属移动启动音及泰坦/奥卡/防御塔死亡音。
  - **验证范围**：Godot 4.7.2 无头 `--import` **0 报错（`IMPORT_ERRS=0, EXIT=0`）**，隔离存档无头实测扩充版 `cnc4_gdi_skirmish_regression.tscn` **428 / 428 全绿（`FAIL=0`, `ENGINE_ERRS=0`, `EXIT=0`）**；RTX 5060 Ti 私有隔离桌面真机 GPU 截屏实测 `godot.log` **0 ERROR / 0 WARNING**，亲眼目检新增 `gdi_mcv_deploy_preview.png` 与 `gdi_combat_fx_anim.png` 确认 `4x3` 占地网格、3D 展开模型半透明幽灵、建造/维修光环圈、奥卡 5 格蓝弹药条与 `MISS` 飘字实机生效；真机声卡实听与长局平衡待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 升级 **全员 7 辆英雄载具（雷铸 `TTNK`、钨锋 `TNKD`、北辰 `MTNK`、铁脊 `HTNK`、老秤 `HARV`、引片 `FV`、游隼 `ORCA`）全面采用 RA3 同款真 3D 实时 `SubViewport` 模型与共享深度缓冲真 3D 特效（实现全员 12 位英雄 100% 真 3D 渲染大一统）**（[export_hero_vehicles_3d.mjs](ra2pipe/export_hero_vehicles_3d.mjs)、[hero_vehicle_3d.gdshader](iron_tide/shaders/hero_vehicle_3d.gdshader)、[hero_fx_3d.gdshader](iron_tide/shaders/hero_fx_3d.gdshader)、[hero_vehicle_3d_model.gd](iron_tide/scripts/units/hero_vehicle_3d_model.gd)、[leizhu_art.gd](iron_tide/scripts/units/leizhu_art.gd)、[tungsten_art.gd](iron_tide/scripts/units/tungsten_art.gd)、[convoy_art.gd](iron_tide/scripts/units/convoy_art.gd)、[peregrine_art.gd](iron_tide/scripts/units/peregrine_art.gd)、[tank_hero_skin.gd](iron_tide/scripts/units/tank_hero_skin.gd)、[house_color.gd](iron_tide/scripts/core/house_color.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[unit_showcase.gd](iron_tide/scripts/ui/unit_showcase.gd)、[pair6_heroes_regression.gd](iron_tide/tests/pair6_heroes_regression.gd)）：
  - **确立 3D 模型与 3D 特效直走 RA3 真 3D 管线（不再离线拍扁 2D 图集与 2D 纸片特效）**：新建 `export_hero_vehicles_3d.mjs` 将全部 7 辆英雄载具原生高精度 3D 网格（`10,436 ~ 81,866` 面，含北辰/铁脊/老秤/引片独立炮塔与钨锋架设态、老秤满矿/压铸态、引片展开/三武器塔态）导出至 `iron_tide/assets/ra3/hero_vehicles/`，由通用 `HeroVehicle3DModel` 在独立 `SubViewport`（256–640px 动态超采样 + `MSAA_4X` + 主方向光正交实时自阴影）下实时渲染，实现 360° 丝滑转向、独立炮塔瞄准与开火 3D 后坐平移；既有 2D 图集仅保留用于无头测试回退、投影分身及北辰/铁脊切换驾驶员 NPC 头像时的经典像素风皮肤。
  - **写实军工冷轧实钢 GPU PBR 着色器 + 共享 Z-Buffer 真 3D 特效与实时动态 3D 光源**：`hero_vehicle_3d.gdshader` 在 GPU 实时执行模型空间三平面 AI 装甲纹理采样与 3 点梯度法线凹凸、哑光军用漆面与露底裸钢棱边双相分离（根除塑料反光与泛白雾边）、金属本色染色户外地平线实时 IBL 反射及最多 3 盏实时动态 3D 特效点光源照亮车体金属反光面；`hero_fx_3d.gdshader` 与车体共享同一深度缓冲实现像素级真 3D 遮挡——为雷铸接入 3D 锯齿紫蓝高压皇冠电弧与电极紫晕、为钨锋接入双轨槽 3D 冰青电弧/垂直炮管 3 道旋转 3D 能量加速环/全息弧幕/架设态双驻锄贴地 3D 磁力双环、为北辰接入尾部双星核 3D 尾焰锥与炮口星能环、为铁脊接入双烟囱 3D 上升熔炉火星与炉芯热晕、为老秤接入巨爪 3D 体积熔岩核/流束锥与抛物线火星、为引片接入 V 字蝶翼 3D 全息弧幕与前照灯光锥、为游隼接入双矢量尾喷 3D 冰蓝加力焰与翼尖航行呼吸灯并移除旧 2D 方片尾焰。
  - **验证范围**：Godot 4.7.2 无头 `--import` `EXIT=0` 零报错；并同步修复北辰（`MTNK`）/铁脊（`HTNK`）真 3D 形态因 `leizhu_art.configure` 跨界 `detach` 与 `queue_free` 未先 `remove_child` 导致的不旋转问题（`HeroVehicle3DModel.current()` meta 持久化引用 + `house_color.gd` 独立分支 + `unit_showcase._animate()` / `unit._physics_process()` 转向后零帧延迟 `sync_pose()`）；未激活私有隔离桌面真实 GPU（RTX 5060 Ti，`activated=False`）实测通过扩充版 `all_heroes_hd_visual_regression.tscn` **112 / 112 全绿（0 失败、0 报错）**（含北辰/铁脊展台自动旋转、手动拖拽、切头像恢复及战场车身/炮塔独立旋转 16 项新增断言）与 `pair6_heroes_regression.tscn` `EXIT=0`，完成全部 7 辆真 3D 载具展台图与全 12 英雄纯草地同屏实机图逐张目检；有头实机窗口下 360° 转向、炮塔瞄准后坐与动态 3D 光源反射观感待试玩确认，详见 [SESSION_2026-12-02_ALL_10_LEGACY_HEROES_RA3_HD_PBR_UPGRADE.md](iron_tide/docs/memory/SESSION_2026-12-02_ALL_10_LEGACY_HEROES_RA3_HD_PBR_UPGRADE.md)。

- 新增 **「英雄列传」FPS/TPS 炉火 `[F]` 凹窝锅盖弹反机制（全面支持子弹、导弹、炮弹、3D 弹幕及任何激光反射反伤）**（[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)、[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)）：
  - **凹窝锅盖弹反窗口与 3D 弧光反馈**：按下 `[F]` 挥舞锅盖在保留近战横扫击退军犬的同时，开启 `0.34s` 弹反窗口并在主角身前点亮随挥舞横扫的 3D 凹窝暖金圆盾与外缘能量光环（`ParryLidArcFx`）；弹反成功立即爆发金色 `IRONFX` 偏折特效与金属偏折音效、弹出 `⚡ 锅盖弹反!` / `⚡%d 弹反!` 高亮金字飘字、瞬间刷新锅盖冷却至 `≤0.15s`（支持连续打铁连反），并奖励 `4.0s` 反击增伤专注、耐力 `+20`、护盾值 `+12`（或护盾冷却 `-2.0s`）及 1v1 模式回弹 `+10`。
  - **任何激光全覆盖反射反伤 + 投射物实体翻转反打**：覆盖全部敌军激光与光束（光棱坦克主光束与折射分支、火箭飞行兵空中激光、超时空光束、幻影热光、敌方光棱塔激光）、全部 Boss 激光与能量技能（极昼扫射光棱、二阶段四向十字起义光刃、蓄力锁定重型光棱炮、天基轨道激光轰炸、EMP/质子震荡冲击环）以及步兵枪弹/近战——弹反期间主角 0 伤，并沿原路射出炽金色反射激光/光束反创原发射者（光棱类重激光反射命中后还会对周边敌军触发金色友方折射溅射）；同时在 `ChroniclesFxPool.parry_projectiles_in_radius()` 实时扫描面前 `4.2m` 内来袭的敌方导弹、坦克炮弹与 Boss 3D 弹幕球，直接翻转归属为友方（`friendly = true`）并加速反飞轰炸敌方目标。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过独立专项回归 `test_lid_parry` **14 / 14 全绿（0 失败，0 stderr 报错）**，逐一验证未按 F 正常受伤对照组、按 F 开启 3D 弧光窗口、光棱坦克/飞行兵空中激光/超时空/幻影/光棱塔/折射分支/Boss 四大激光与冲击波全部 0 伤反射反伤，以及 3 枚飞行导弹+炮弹+3D 弹幕实体翻转反飞轰伤 Boss（`257.0` 伤害）；同步将核心断言合入 `chronicles_tps_regression.gd`（该全闭环测试末尾仍受同仓并行 `fx_counts` 未收敛错误阻塞）；有头实机弹反手感、3D 弧光与金色反射激光观感待试玩确认，详见 [SESSION_2026-12-02_CHRONICLES_TPS_LID_PARRY.md](iron_tide/docs/memory/SESSION_2026-12-02_CHRONICLES_TPS_LID_PARRY.md)。

- 新增 **守望者（`E1`）与炉火（`E2`）保留原版像素风英雄皮肤，并随肉鸽远征同行剧情获赠及自由切换**（[hero_armor.gd](iron_tide/scripts/units/hero_armor.gd)、[sparkcore_art.gd](iron_tide/scripts/units/sparkcore_art.gd)、[academy.gd](iron_tide/scripts/rules/academy.gd)、[hero_field_stories.gd](iron_tide/scripts/expedition/hero_field_stories.gd)、[insights.gd](iron_tide/scripts/expedition/insights.gd)、[field_guide.gd](iron_tide/scripts/expedition/field_guide.gd)、[hero_progression.gd](iron_tide/scripts/ui/hero_progression.gd)、[unit_showcase.gd](iron_tide/scripts/ui/unit_showcase.gd)）：
  - **原版像素风装甲完整保留**：`hero_armor.gd` 恢复原生 RA2 `GI.SHP`/`CONS.SHP` 像素步兵叠加 `sentinel_optic.svg` + `sentinel_aegis.svg`（守望者双片光学背鳍、银蓝肩甲与青白晶坠星光）和 `ember_furnace.svg` + `ember_pauldron.svg`（炉火双排气橙亮炉匣、铜钢护肩与琥珀炉芯链坠）的经典像素风外观，并保留炉火按 W「金鳞战垒」卧倒像素甲 `furnace_prone_armor.png`；`sparkcore_art.gd` 在 `hero_skin_pixel == true` 时对 `E1`/`E2` 自动退回 2D 像素管线渲染。
  - **肉鸽远征剧情获赠与双端一键切换**：随守望者或炉火在肉鸽远征中完成任意一章「同行委托」并获胜归档后自动获赠其经典像素风皮肤（已有存档已完成任意章的自动解锁），远征战报同步播报获赠提示；获赠后可在「英雄养成」或「支线百科 → 英雄故事」一键在「高清 3D 皮肤 ↔ 经典像素风皮肤」间切换，持久化保存并同步生效于遭遇战、远征、战区指挥及存读档，军校 `960×432` 展台同步优化像素态构图居中放大。
  - **验证范围**：Godot 4.7.2 无头 `--import` `EXIT=0` 零报错；未激活私有隔离桌面真实 GPU 实测通过 `all_heroes_hd_visual_regression.tscn` **96 / 96 全绿（0 失败、0 报错）**并完成守望者/炉火经典像素展台及纯草地 3D vs 像素（含炉火 W 卧倒金鳞甲）实机对比目检；无头隔离存档通过 `hero_progression_layout_b_regression.tscn` **55 / 55 全绿（0 报错）**与远征同行首章赠送/战报/支线百科切换持久化专项验证 **30 / 30 全绿**；有头实机远征游玩切换观感待试玩确认，详见 [SESSION_2026-12-02_ALL_10_LEGACY_HEROES_RA3_HD_PBR_UPGRADE.md](iron_tide/docs/memory/SESSION_2026-12-02_ALL_10_LEGACY_HEROES_RA3_HD_PBR_UPGRADE.md)。

- 新增 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）全武器 EA 原版 3D 弹体复刻与全员原生 Q/E 主动与被动技能系统**（[cnc4_gdi_abilities.gd](iron_tide/scripts/units/cnc4_gdi_abilities.gd)、[cnc4_projectile_3d.gd](iron_tide/scripts/units/cnc4_projectile_3d.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[unit_skill_layout.gd](iron_tide/scripts/units/unit_skill_layout.gd)、[allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **严格对照 EA 官方 XML 补齐步兵、猎手、奥卡、泰坦、守护者与三系爬行者原版武器**：直提 `W3DMesh:FXGDICANNON` / `FXGDICANNON_VETERAN`（6 三角面三平面正交发光磁轨弹体 + `FXGDICannon.png` / `FXGDICannon_Veteran.png` / `FXLenzFlare02.png` 全开 Mipmap），在 `Cnc4Projectile3D` 新增亮度透传加色着色器与 2D 加色混合，令区域装甲兵、猎手坦克、守护者火炮与防御爬行者全员发射零黑边通透 3D 蓝/紫发光磁轨弹与 3D 蓝紫 `OmniLight3D` 动态照明，搭配 EA `GDICannon_Med_GunMuzzleFlash` 双交叉电钴蓝立体炮口焰；奥卡修复并升级为 EA 原版 5 发弹匣 3D `GDIROCKETMEDIUM` 导弹齐射（`burst: 5`）、支援爬行者改为 EA 原版双联 3D 导弹（`GDICrawlerSupportRockets`）、防御爬行者补齐双联高爆范围炮（`aoe: 85, burst: 2`）；泰坦主炮接入 EA `LineDamageNugget` 直线穿透路径敌军与 `2.0s 25%` 致残减速，守护者火炮命中触发 EA `AttributeModifier_GDIStructureCSlowdown`（`5.0s 50%` 震荡减速 + 蓝白震荡环）。
  - **完整接入 EA 原版原生 Q/E 固有技能与被动**：新建 `Cnc4GdiAbilities` 并接通 `UnitSkillLayout`、`AlliedAbilities` 与底部技能栏——**区域装甲兵**补提 `GDIINFANTRYR_JMP1/JMP2/JMP3` 三段原版喷气跳跃骨骼动画，实装 Q 槽「战术冲刺」（`10s` +50% 移速与 +50% 减伤，CD `24s`）、E 槽选点「喷气跃迁」（`300px` 高抛弧线越障 + 喷口火焰 + 三段骨骼动画，CD `18s`）与被动「战地急救包」（脱战 `3s` 后 `+12 HP/s` 自愈）；**猎手坦克**实装 Q 槽「超载穿甲」（`8s` +30% 攻速伤害并切换紫蓝 3D `FXGDICANNON_VETERAN` 弹体，CD `22s`）；**泰坦 Mk.II** 实装 Q 槽「双联过载激光」（`8s` 解锁 `FXWEAPON02` 双联穿透激光齐射与 +20% 伤害并驱动双炮管后坐，CD `25s`）；**奥卡战机**实装 Q 槽「紧急装填」（立即重置 5 发导弹弹匣冷却并获 `5s` 高速游走，CD `18s`）；AI 敌军按战况自动施放（玩家己方保留手动 Q/E 指挥权，并遵守压测 `benchmark_suppressed()` 零自动施放门控）。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 报错（新增 3 张贴图全部开启 Mipmap），隔离存档无头实测通过扩充版 `cnc4_gdi_skirmish_regression.tscn` **398 / 398 全绿（`errors=0`, `ENGINE_ERRS=0`, `EXIT=0`）**；RTX 5060 Ti 私有隔离桌面真机 GPU 截屏实测 `godot.log` **0 ERROR / 0 WARNING**，完成 `gdi_combat_fx_anim.png` 亲眼目检确认零黑边 3D 电钴蓝/紫蓝 `FXGDICANNON` 磁轨弹、3D 导弹、泰坦双联激光与步兵喷气跃迁实机效果，真机长局平衡与声卡实听待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 调整 **「英雄列传」FPS/TPS 最高难度（绝境 `brutal`）禁止建造防御塔并削减召唤单位上限 70%**（[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[fps_loading.gd](iron_tide/scripts/chronicles_tps/fps_loading.gd)、[chronicles_fps_brutal_limits_regression.gd](iron_tide/tests/chronicles_fps_brutal_limits_regression.gd)、[chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)）：
  - **绝境禁建三类防御塔（全入口拦截 + 明确 UI 禁建态）**：在 `ChroniclesCatalog.DIFFICULTIES` 新增配置字段 `disable_defense_towers`（仅 `brutal` 为 `true`）与单一事实源 `is_buildable_disabled_in_difficulty()`；最高难度下 `[1]` 哨戒炮、`[2]` 防空炮、`[3]` 磁暴线圈有效上限归 `0`，数字快捷键、`begin_tower_placement`、`evaluate_tower_placement`、`try_build` 与 Tab/中键旋转建造盘全路径拦截且不扣补给，右侧建造侧边栏与旋转建造盘均独立呈现暗红「禁建」角标、封锁条与「🚫 绝境禁建」详情（不误显「没钱/缺电/满编」），同步更新大厅难度说明、加载页提示与战场任务指引。
  - **绝境召唤单位上限削减 70%（`summon_cap_mult = 0.30`）**：新增 `ChroniclesCatalog.effective_buildable_max()` 统一计算所有幕次（含第三/四幕重坦覆盖上限）的增援上限——`ALLY_E2`（`8 → 2`）、`ALLY_FLAKT`（`6 → 2`）、`ALLY_SHK`（`4 → 1`）、`ALLY_HTNK`（`2/4 → 1`）、`ALLY_TTNK`（`2/3 → 1`），常规幕次总上限 `22 → 7`（`-68.2%`）、三/四幕总上限 `25 → 7`（`-72.0%`），每兵种保底保留 `1` 个编额；一档「标准」与二档「精锐」完全不受影响。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增专项回归 `chronicles_fps_brutal_limits_regression.tscn` **8 / 8**、`chronicles_fps_tower_placement_regression.tscn` **13 / 13**、`chronicles_fps_build_wheel_regression.tscn` **27 / 27** 与 `chronicles_fps_loading_and_weapon_regression.tscn` **49 / 49**（共 **97 / 97 全绿，0 失败，0 报错**）；全闭环 `chronicles_tps_regression.tscn` 亦同步追加第 11 节断言（当前受同仓并行工作流在 557 行的 `fx_counts` 未收敛错误阻塞未跑到末尾）；有头实机绝境 HUD 禁建观感与实战平衡待试玩确认，详见 [SESSION_2026-12-02_FPS_BRUTAL_NO_TOWERS_SUMMON_CAP.md](iron_tide/docs/memory/SESSION_2026-12-02_FPS_BRUTAL_NO_TOWERS_SUMMON_CAP.md)。

- 新增 **「英雄列传」FPS/TPS 战地肾上腺素（过载 `[X]`）全屏边缘速度线疾速特效与炽红过载子弹视觉反馈**（[tps_overdrive_speed_fx.gdshader](iron_tide/shaders/tps_overdrive_speed_fx.gdshader)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)）：
  - **屏幕四周速度感特效与准星/视野联动**：新建全屏极坐标三层径向速度线着色器 `tps_overdrive_speed_fx.gdshader` 并挂入 `ChroniclesTpsHud`（`OverdriveSpeedFx`，常态隐藏零开销，中心 `0.44~0.56` 视区绝对清透不挡准星与主角）；按 `[X]` 触发过载时替换原先误用的绿色回血闪屏，改为瞬间径向冲击波 + 随移速与开火动态加速的绯红/亮红橙速度线 + 收尾 `1.2s` 呼吸闪烁预警，同时叠加更宽加速视野（站立 `79°` / 冲刺滑铲 `83.5°` / 卧倒 `63.5°` / 精瞄 `50.5°`）、炽红疾速准星刻度与脚底赤红脉冲光环，过载结束平滑淡出复原。
  - **过载射击切换炽红子弹体系**：在 `ChroniclesFxPool` 新增 `"overdrive_bullet"` 武器特效并在 `stage.gd` 过载态自动切换——射击发出赤红染色 8 方向 `MGUN` 枪口焰、炽红枪口补光（`Color(1.0, 0.16, 0.12)`）、加长高速炽红曳光实弹（`speed=116`、`bolt_len=1.85`）、瞬闪细赤红弹道尾迹（`0.075s`）与赤红 `PIFFPIFF` 命中火花，非过载态保持原版常规子弹零改动。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `chronicles_fps_enemy_seek_regression.tscn` **11 / 11** 与 `chronicles_fps_loading_and_weapon_regression.tscn` **49 / 49**（均 `EXIT=0`、0 报错），并实测通过 `chronicles_tps_regression.tscn` 新增全部 4 项过载速度线/炽红子弹/结束复原断言与 280+ 项前段用例（该回归末尾第 2647 行暂受同仓并行 brutal 测试改动影响）；有头实机雪地/夜战下速度线观感与炽红连射视觉饱和度待试玩确认，详见 [SESSION_2026-12-02_FPS_OVERDRIVE_SPEED_RED_BULLETS.md](iron_tide/docs/memory/SESSION_2026-12-02_FPS_OVERDRIVE_SPEED_RED_BULLETS.md)。

- 新增 **单机 SLG《铁潮：战区指挥》基地覆盖范围内开放场内远程建建筑/防御与初始地固定建造空间（各图电力独立计算）**（[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[build_range_preview.gd](iron_tide/scripts/world/build_range_preview.gd)、[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **基地覆盖解锁远程建建筑/防御（各图电力严格独立）**：在 `WorldState.sector_production_coverage()` 新增 `can_remote_build` 及覆盖到的建造厂/兵营/车厂/矿场 ID 列表；进入处于后方建造厂覆盖格数内的战区（含前线交战区与已解放战区）后，无需本地部署 MCV 即可使用右侧原版建筑/防御栏直接起建电厂、碉堡/哨戒炮、爱国者/防空炮、战车厂等，退图 100% 写回战区快照；严禁共享电厂与跨图电力，每个战区独立计算发电与耗电（直接拍爱国者会触发本图缺电，需拍本图电厂供电及解锁依赖 `POWER` 的兵营/矿场/光棱塔等），超出基地覆盖格数的远方战区仍严格拦截需空降 MCV 推进覆盖圈。
  - **初始地固定建造空间与视野揭示**：为处于基地远程覆盖且尚无本地建造厂的战区在固定初始登陆锚点 `_spawn_anchor` 挂载 `7.5` 格前沿落脚建造空间（不随自定义「设出生点」漂移防偷塔），复用 `BuildRangePreview.placement_zones()` 全部地形/矿点/单位碰撞校验与建造绿格预览，接入 `FogOfWar.rebuild()` 自动揭示初始建造区周边迷雾，并在地面绘制翠绿角标框与「基地覆盖 · 初始建造区（电力本图独立）」标牌（部署本地 MCV 后自动隐藏）；同步更新顶栏「基地N跳(可建)」标签与大世界覆盖按钮 Tooltip 说明。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充版 `warzone_grand_world_regression.tscn` **107 / 107**、`warzone_v7_macro_regression.tscn` **58 / 58** 与 `warzone_enemy_marks_regression.tscn` **20 / 20**（合计 **185 / 185 全绿，0 失败，0 SCRIPT ERROR**）；有头实机初始建造区角标框观感与前线拍防塔节奏待试玩确认，详见 [SESSION_2026-12-02_WARZONE_REMOTE_BUILD_ZONE.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_REMOTE_BUILD_ZONE.md)。

- 优化 **单机 SLG《铁潮：战区指挥》移除悬浮战区条「范围补兵」长横排，改为最底栏指挥坞分页签建造并保留战区内建造**（[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[warzone_v7_macro_regression.gd](iron_tide/tests/warzone_v7_macro_regression.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **悬浮战区条回归精简两行**：彻底移除大世界悬浮操作条 `GrandSectorActionBar` 中的第二行「🏭 范围补兵」按钮横排与超范围提示行，大幅收窄悬浮条宽度、避免遮挡周围沙盘格子。
  - **底部指挥坞中区升级为三页签（「驻军分流 / 步兵建造 / 载具建造」）**：在不增加底栏 `116 px` 高度的前提下，在底部指挥坞 `GrandBottomDock` 中区 `GrandSplitPanel` 顶行新增 `📋 驻军分流`、`🪖 步兵建造`、`🛡 载具建造` 三个分页签——保留原有 4×3 小图与编队兵种分流（点击小地图预选分流自动切回「驻军分流」），切至步兵或载具页签以红警 Cameo 卡片横排展示对应兵种、明码军费与三态按钮（可建亮绿 / 军费不足琥珀 / 缺前置或超范围暗灰短因），建造后保持当前页签便于连续造兵；超覆盖范围战区在底栏建造页签提供「🔬 科技树升级范围」与「🔍 进图建造」快捷入口，同时完整保留进入战区后右侧建造栏与顶栏「范围直造」实战建造。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充版 `warzone_v7_macro_regression.tscn` **58 / 58** 与 `warzone_grand_world_regression.tscn` **107 / 107**（合计 **165 / 165 全绿，0 失败，0 SCRIPT ERROR**，同步修复 `cnc4_gdi_abilities.gd` 中 `jumping`/`ready`/`delta`/`dist` 类型推断与 `auto_w.gd` 函数名编译错误）；有头多分辨率实机底栏页签与卡片观感待试玩确认，详见 [SESSION_2026-12-02_WARZONE_BOTTOM_DOCK_BUILD_TABS.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_BOTTOM_DOCK_BUILD_TABS.md)。

- 调整 **「英雄列传」FPS/TPS 寻敌取消主动按键改为全被动触发，并支持 `Tab` 键与鼠标中键双入口调起旋转建造盘**（[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[fps_loading.gd](iron_tide/scripts/chronicles_tps/fps_loading.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)、[chronicles_fps_enemy_seek_regression.gd](iron_tide/tests/chronicles_fps_enemy_seek_regression.gd)、[chronicles_fps_build_wheel_regression.gd](iron_tide/tests/chronicles_fps_build_wheel_regression.gd)）：
  - **寻敌彻底去主动、改被动**：移除 `[Tab / T]` 主动寻敌按键、`trigger_enemy_scan()`、扫描冷却与屏幕上方按 `[Tab]` 找敌提示条；默认保持隐匿不直接标敌，攻击我方的敌军/敌方建筑依然立即直接标出（`8s`），战斗中若连续 `≥6.0s` 在前方 `36m` 无遮挡视野内未看到敌方目标则自动被动激活寻敌追踪（释放雷达声呐脉冲环、雷达全图标敌、屏幕红点追踪框、视野外方向标与 3D 地面流动箭带锁定最高优先级 Boss/敌军/残余敌营），玩家重新直视到无遮挡敌军后自动解除恢复隐匿；右上 `EnemySeekCard` 同步改版为「被动寻敌」状态卡（实时展示 `自动追踪 / 交火暴露 / 待机侦测 / 周边肃清` 与被动侦测进度条）。
  - **`Tab` 与鼠标中键双入口调起旋转建造盘，并消除苏联单位扇区红底误导**：`open_build_wheel()` 与 `_handle_build_wheel_hold_release()` 新增 `build_wheel_hold_source`（`"tab"` / `"middle"`），实现 `Tab` 键与鼠标中键完全对等——均支持按住拖动选定扇区松开即建/进入 3D 选点、拖回圆心松开取消、轻点（`≤0.30s` 且拖动 `<28px`）切出保持模式、再按 `Tab` 或中键跨入口互通关闭与 Boss 二阶段 1v1 结界封锁拦截；取消暂停时自动释放 GUI 焦点防止 `Tab` 被界面焦点吞噬；同时在 `hud.gd` 抽离 `_build_wheel_sector_palette()` 重构旋转建造盘色彩语义——**可建造的苏联伞兵/装甲单位彻底弃用暗紫红/深红底与红框，改为清爽的深战术蓝底 + 冰青边框 + 琥珀金外沿识别弧（选中态为亮蓝底 + 暖金高亮框、指针与圆心标签同步改为亮天青/暖金）**，令红色严格专属于「没钱 / 绝境禁建」不可建造态（缺电=橙、已满=灰），并同步更新旋转建造盘按键提示、右侧建造栏标题、暂停说明、加载页与列传大厅操作指南。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过更新后的 `chronicles_fps_enemy_seek_regression.tscn` **11 / 11**、`chronicles_fps_build_wheel_regression.tscn` **27 / 27**（含苏联单位扇区冷色底/框与没钱/禁建暗红底色严格分离断言）、`chronicles_fps_tower_placement_regression.tscn` **13 / 13** 与 `chronicles_fps_loading_and_weapon_regression.tscn` **49 / 49**（共 **100 / 100 全绿，0 失败，`chronicles_tps` 0 报错**；stderr 仅含工作区其他未提交脚本无关报错）；有头实机 `Tab`/中键甩盘手感、转盘扇区观感与被动寻敌节奏待试玩确认，详见 [HERO_CHRONICLES_TPS_DESIGN.md](iron_tide/docs/memory/HERO_CHRONICLES_TPS_DESIGN.md)。

- 完成 **多 AI 与主干热点专项性能优化第三十六批（`O198–O202`，尤复速度 4 基准节奏、开启 Auto W 口径、零降低 AI 思考频率/强度与画质）**（[ai_unit_dispatch.gd](iron_tide/scripts/world/ai_unit_dispatch.gd)、[skirmish_operations.gd](iron_tide/scripts/world/skirmish_operations.gd)、[skirmish_micro.gd](iron_tide/scripts/world/skirmish_micro.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[production_factories.gd](iron_tide/scripts/ui/production_factories.gd)、[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[battle_request.gd](iron_tide/scripts/autoload/battle_request.gd)、[unit_selection_outline.gd](iron_tide/scripts/ui/unit_selection_outline.gd)、[shp_detail.gd](iron_tide/scripts/core/shp_detail.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[minimap.gd](iron_tide/scripts/ui/minimap.gd)）：
  - **五项同源 0 差异优化与 3 项严格判退**：
    - **O198**：`AiUnitDispatch._begin` 改以 `_combat_watch` + `_dispatch_wait_seq` 在 `O(16+|combat|)` 完成拥塞配额选取并由 `pump()` 同帧去重砍半调用（ABBA 随机 **−17.15%** / 队尾稳态 **−76.39%**）；`SkirmishOperations.targets` 对常规目标内联 `vis_cells` 快筛（**−36.11%**），`SkirmishMicro.tick` 改扫己方单位；`Unit._refresh_target` 外层前置 `is_wall_type` 拦截（**−58.65%**）。
    - **O199**：`BattleHUD` 将 `production_queue_changed` 匿名回调改为命名合批刷新，建筑/防御页签名去无谓整页重建，`_update_production_live` 新增完整 `guide_ctx_sig` 差分 Tooltip 缓存与惰性 `UnlockGuidance`（10 次施工切换 **−53.68%**，`_skin_pending` 入队 **`450 → 110` −75.56%**，`SNAP_HASH` 逐字节一致），`ProductionFactories.candidates` 改扫盟军建筑。
    - **O200**：`FogOfWar.rebuild` 大局原位 epoch 复用 `_scouts`（静止节点 0 哈希重插，仅真实死亡帧清理消失侦察兵）、`_apply_live_masks` 复用 `_surface_img` 并对未独立修改的同盟 `visible_cells` 免字节比对直拷（40 次含 60 移动单位+死亡实测 **−18.39%**，单次直省 `2.42 ms`，6 阵营 digest 0 差异）。
    - **O201**：`Unit._physics_process` 角度未变跳过 `_limit_turn`、静止满血无动画跳过 `decorate_tick`、`_process_combat` 过滤玩家单位 `AiCounterfire` 并直读 `_sk_len`；`_weapon_domain_valid` 常规目标前置迷雾格子快路（**−14.20%**，完整保留强攻保护）；`BattleRequest.ally_friend_slots` 结果缓存。（*判退 `1/2-key` `_sk0`/`_sk1` 快路 `+13.45%~+22.03%`。*）
    - **O202**：`UnitSelectionOutline.begin_known` 改用 `_is_missile_unit`、`outline._last_iso_gen` 与同帧同缩放视口缓存（**−34.36%**）；`ShpDetail.draw` 新增 1:1 比例快路；`Battle._update_depth_order` 前置静止地面单位 epoch 快退（**−5.07%**）；`Battle._draw_hp_overlay` 屏幕内跳过满血无护盾普通建筑；`MiniMap._draw` 展开投影标量运算；`Unit._slide_across_bridge_layers` 复用物理步入参 `dt`。（*判退 `_draw_hp_overlay` 裁剪前前置 `need_any` `+18.69%` 与 45° 世界 AABB 双层裁剪 `+5.34%/+9.00%`。*）
  - **全量回归与同窗 6 场 30s 开启 Auto W 满编压测对账**：全部 **25 套无头回归 100% 全绿**（18 套官方标准 + 3 套桥/建筑动画专项 + `cadence_saved` 64/64 + `ai_strategy_cadence_saved` 63/63 + `selection_outline_regression` 54/54 + `world_health_batch_regression`，均 `EC=0 / failed=0`），13 个同步生产脚本无头加载 `battle.tscn` `EC=0 / ERR_COUNT=0`。6 场同窗 A/B 压测全 0 报错、`auto_w_disabled=False`：
    - **调用量与局部净耗时（Native 1.5× `O197` 410 步 vs `O202` 409 步，即便 `O202` 逆风 `+8.6%` `otherCPU`）**：`AiUnitDispatch._begin` 调用 `831 → 431`（Self **−74.6%/st**，踢出 Top 20 Self）、`AiWallClearance.allowed` 调用 **`50,537 → 2,249`（−95.5%）**、`BattleHUD.<anonymous lambda>` **−96.4%/st** / `_make_cameo` **`110 → 0`** / `_apply_pending_skins` 调用 `18 → 8`（**−85.8%/st**）且 4 项 HUD 函数与 `_draw_hp_overlay` 全部踢出 Top 15 尖峰、`Unit._limit_turn` 调用 **−61.9%**、`Unit.decorate_tick` 调用 **−63.2%**、`Battle.actor_visible_to_slot` 调用 **`195,154 → 136,640`（−30.0%）**、`SkirmishOperations.targets` **−24.2%/st**、`Battle._update_depth_order` Self **−11.6%/st**、`ShpDetail.draw` **−10.1%/st**。
    - **整帧与模拟推进（同窗 A/B，单列物理步与宿主机 `otherCPU`）**：Release 1.5× 由 `28.39 → 32.34 FPS`（P50 `40.72 → 24.93 ms`、P95 `62.07 → 57.64 ms`、慢帧 `53.3% → 46.4%`，均推进 `450` 步 / `90.0s`，`otherCPU` `18.2% → 16.2%`）；Release 1.0× 由 `34.89 → 38.62 FPS`（P50 `22.15 → 19.13 ms`、P95 `56.71 → 53.20 ms`、慢帧 `57.7% → 53.4%`，`448 → 450` 步 / `59.83s → 60.10s`，`otherCPU` `22.2% → 18.2%`）；Native 1.5× 在逆风 `+8.6%` `otherCPU`（`17.1% → 25.7%`）下仍录得 `14.03 → 14.32 FPS`（P95 `96.66 → 96.35 ms`，`410 → 409` 步 / `82.04s → 81.81s`）。
  - **待验证范围**：有头真实 GPU 渲染专项（`shp_detail_regression`/`cameo_regression`）与 `1× 60 FPS (P95 ≤ 16.67 ms)` / `1.5× 30 FPS (P95 ≤ 33.33 ms)` 终极帧率验收尚未达标，详见 [SESSION_2026-12-02_PERF_BATCH_O198_O202.md](iron_tide/docs/memory/SESSION_2026-12-02_PERF_BATCH_O198_O202.md) 与 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O202.md](iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O202.md)。

- 改造 **单机 SLG《铁潮：战区指挥》战区建造出生点为固定设定点（支持手动点击设定与地面全息信标，不再跟随前线移动部队）**（[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **彻底取消建造出生点跟随部队漂移**：新增 `relay_spawn_origin()` 统一接管战区内「范围直造」完工投放、场外空降 MCV 与大世界热/冷注入增援部队落点——默认固定在本战区初始登陆锚点 `_spawn_anchor`（而非取移动中前线单位坐标），无论部队前压多远，新造单位均稳稳在固定出生点集结投放。
  - **支持战场内手动设定出生点、安全校验与地面全息信标**：在「范围直造」条新增紧凑按钮 **`设出生点` / `已设出生点`**（`GrandRelaySpawnBtn`，左键进入选点模式后左键点击已探明安全陆地即可设定，右键/`Esc` 取消；右键点击按钮一键拉镜定位当前出生点）；严格校验可通行陆地边界、已探索区域（禁止设在战争黑幕内）及距存活敌方建筑/单位 `≥ 240 px`（禁止贴敌脸偷刷）；战场地面同步挂载 `GrandRelaySpawnBeacon` 等距全息双环+信标柱+水平标牌（选点时实时跟随鼠标显示绿/红合法预览圈），并经 `relay_spawn_pos`/`spawn_anchor` 持久写入战区快照，同时修复 `_rebuild_relay_bar()` 重建时未先 `remove_child` 导致的按钮重名问题。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充版 `warzone_grand_world_regression.tscn` **103 / 103 全通过（0 失败，0 SCRIPT ERROR）**，实测部队远移 `520 px` 后出生点漂移 `0.0 px`、贴敌设点拦截、新造灰熊落于设定点旁 `58 px`（远离前线部队 `636 px`）且退出后精确持久化；有头实机信标观感与选点手感待试玩确认，详见 [SESSION_2026-12-02_WARZONE_RELAY_SPAWN_POINT.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_RELAY_SPAWN_POINT.md)。

- 修复 **单机 SLG《铁潮：战区指挥》多战区热驻留场景下三星精英攻击特效（`VTMUZZLE`/`VTEXPLOD`、弹着爆炸、炮口闪光、弹坑与防御建筑炮弹）消失问题**（[effects.gd](iron_tide/scripts/core/effects.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[hot_sector_elite_fx_regression.gd](iron_tide/tests/hot_sector_elite_fx_regression.gd)）：
  - **查实热驻留节点组宿主错位根因**：战区指挥通过 `grand_world_host.gd` 热驻留多个 `BattleScreen`，挂起战区调用 `hot_suspend()` 设置 `visible = false` 与 `PROCESS_MODE_DISABLED` 后，其 `effects_root` / `projectiles_root` 仍排在全局场景树组首位；导致非首战区开火时，走 `world.projectiles_root` 的单位弹体（如 `120MM` 炮弹）仍可见，但走 `Effects._host()` 的 `VTMUZZLE` 炮口火光、`VTEXPLOD` 三星弹着爆炸、英雄皮肤 `Effects.Flash`、弹坑及 `building.gd` 走 `get_first_node_in_group("projectiles_root")` 的防御建筑炮弹全部错误挂入隐藏禁用的第 1 战区而消失。
  - **活跃战区宿主解析 + 实体直连自身战场双层修复**：在 `Effects` 新增 `_is_active_host()`（沿祖先链校验无 `PROCESS_MODE_DISABLED`，暂停态仍有效）与 `active_group_node(tree, group)`（单战场零开销直退，多战区优先选择活跃且可见的战区宿主），并将 `Effects._host()` 切至该实现；同步在 `Unit`、`Projectile` 与 `Building` 新增 `_effects_host()` 直连所属 `Battle.effects_root`（回退 `Effects._host()`），并将单位弹体回退与防御建筑弹体宿主改为优先所属 `Battle.projectiles_root` + `Effects.active_group_node()`。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增双战区热驻留回归 `hot_sector_elite_fx_regression.tscn` **22 / 22 全绿（0 失败、0 报错）**（覆盖双战区挂起/切回、暂停态鲁棒性、北辰三星 `105mmE` `EliteCannonFx`/`VTMUZZLE`/`Effects.Flash`/`VTEXPLOD` 全落活跃战区且零泄漏挂起战区、时差车炮口与 `GTGCAN` 巨炮弹道/特效）及原有 `elite_cannon_fx_regression.tscn` **804 / 804 全绿（0 失败、0 报错）**；有头实机多战区往返切换观感待试玩确认，详见 [SESSION_2026-12-02_HOT_SECTOR_ELITE_FX_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_HOT_SECTOR_ELITE_FX_FIX.md)。

- 修复 **C&C4 GDI 单位开火多出一条错向斜穿车身激光、战争迷雾下泰坦激光及全部原生特效不显示与支援爬行者重复激光问题**（[projectile.gd](iron_tide/scripts/units/projectile.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **修复开启战争迷雾时泰坦激光及全部 C&C4 原生特效被整层隐藏**：查实 `Cnc4NativeFxLayer` 挂在 `battle.effects_root` 下坐标为 `(0, 0)` 且未加入 `per_piece_fog_visibility` 组，开启战争迷雾时 `FogOfWar._filter_transient()` 因地图左上角 `(0, 0)` 处于黑幕将整层 `visible` 置为 `false`，导致泰坦激光、支援爬行者激光、导弹塔红激光、炮口火光、6×6 爆炸、维修光环与死亡动画全部隐身；现将 `Cnc4FxLayer` 纳入 `per_piece_fog_visibility` 组，并在生成与每帧按各子节点真实世界坐标/激光两端精确过滤迷雾（既保证视野内与强制开火激光稳定显示，又阻止黑幕深处敌方特效泄密）。
  - **修复弹体首帧朝向未初始化与弹尾倒穿车身**：查实 `Projectile.setup()` 仅在存在 `ra2_projectile` 时才初始化 `_heading`，导致无 `ra2_projectile` 的 C&C4 弹道武器在刚发射、首次 15 Hz 物理步前的 1~4 个渲染帧内始终按默认 `Vector2.RIGHT` 在炮口往屏幕左下 `-26.5°` 画出一条斜穿车身的 `FXGDICannon` 蓝光；现改为 `setup()` 无条件以发射点指向目标初始化 `_heading` 并记录 `cnc4_origin`，`Cnc4GdiFx.draw_projectile()` 按已飞离炮口距离钳位弹尾防止首帧倒穿炮塔/车体，同时将猎手坦克炮口骨骼对齐至炮管尖端 `BARREL`。
  - **修复支援爬行者重复激光与序列帧网格重影**：`building.gd` 补齐 `cnc4_fx` 激光武器守卫，阻止 `C4GDI_CRAWLER_SUP` 在播放原版 `titan_laser` 后再额外生成一条程序化 `Effects.spawn_beam`；同步修正 `FXFireScroll`/`FXFireScroll2`（`4×4`）与 `FXSmokeBallB`（`6×6`）序列帧行列与导弹火焰单格 UV 采样。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` **0 报错**，扩充版 `cnc4_gdi_skirmish_regression.tscn` **356 / 356 全绿（0 失败、0 报错）**，含新增开启 `fog_of_war: true` 战争迷雾下 `Cnc4NativeFxLayer` 与泰坦激光可见、黑幕深处激光隐藏、猎手单发弹体数/首帧朝向 `dot=1.000`/发射原点记录及支援爬行者零多余程序化 `Beam` 断言；有头实机动态开火观感待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 新增 **单机 SLG《铁潮：战区指挥》全军行动完毕时「结束回合」按钮与副官提示条同步脉冲闪烁提醒**（[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[warzone_v7_macro_regression.gd](iron_tide/tests/warzone_v7_macro_regression.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **双态呼吸脉冲与急闪引导**：在 `grand_world_host.gd` 新增 `_sync_end_turn_pulse_state()` 与 `_apply_end_turn_pulse_visual()`，当战局处于 `active`、无待处理弹窗（空投/电报/地图卡牌/科技树/军工局/卡组）且全军无剩余行动步数时，右下角 `GrandEndTurnBtn` 与正上方 `GrandAdvisorBar` / `GrandAdvisorBtn` 同步开启脉冲闪烁（底色、边框、外发光阴影与高光文字随帧呼吸并保留悬停提亮）；无预警时呈明快翡翠绿脉冲（从高光峰值起跳），存在下回合敌袭预警时切为琥珀金提醒脉冲；全军无行动点时点击「下一可动 (Tab)」额外触发 `1.4s` 高频急闪引导视线；仍有可动编队或点击结束回合恢复行动力后自动停止闪烁恢复常态（零逐帧开销），并同步补齐 `pending_map_card` 对结束回合按钮的禁用判断。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充版 `warzone_v7_macro_regression.tscn` **51 / 51 全绿（0 失败、0 SCRIPT ERROR）**，覆盖常态静默、全军行动完毕翡翠绿脉动、无行动点点 Tab 触发急闪、带敌袭预警切琥珀金脉冲及进入下回合自动复原；全量 `warzone_grand_world_regression.tscn` 亦同步补齐断言（此前在并行负载下触发 180s 超时保护未完跑），有头实机闪烁节奏与观感待试玩确认。

- 新增 **「英雄列传」FPS/TPS 主角治疗专属音效与随身 3D 治疗特效及绿色治疗飘字**（[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)）：
  - **正版 RA2 治疗音效替换**：将随身热汤 `[H]`、热汤补给箱 `[E]`、战场急救箱与各类有效回血原先借用的 `IronCurtainDeflect` 铁幕盾响统一替换为仓库已注册的原版 RA2 治疗箱音效 `HealCrate`（`gcraheal.wav`，带 `0.18s` 叠音节流防爆音），老兵升星与满血拾箱补弹改为清脆 `Bonus` 音效。
  - **随身 3D 治疗复合特效与飘字**：在主角 `visual_root` 下新增随身同步（贴合奔跑/跳跃/卧倒高度）的 `HealBodyFx` 组件，触发治疗时播放脚底向外扩散翡翠光环、自脚底扫升至头顶的全身治疗光环、极薄通透翡翠光柱、胸口柔绿补光与 14 枚螺旋上升 3D 治疗绿十字（`+`）/微粒（热汤带翡翠暖金层次，急救箱呈亮绿白十字，播完自动隐藏）；篝火暖身与标准难度脱战持续回血期间柔和飘升绿/暖金小十字微粒；HUD `spawn_damage_floater()` 新增 `heal` 分支在头顶弹出亮绿 `+%d` 治疗数字。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测扩充版 `chronicles_tps_regression.tscn` 前段全部 FPS/TPS 战斗与后花园用例 **257 / 257 通过（0 FAIL）**（含新增热汤 `[H]` 播 `HealCrate` 音效/点亮 3D 光环绿十字补光/绿飘字、播完自动收起、急救箱触发特效音效与篝火暖身回血断言）；用例尾段第 2196 行切入主线 RTS `battle_screen.gd` 时受同仓并行修改 `hollywood_heroes.gd` 编译报错打断并在 180s 超时退出，有头实机 3D 特效亮度、卧倒贴合度与声卡实听待试玩确认，详见 [HERO_CHRONICLES_TPS_DESIGN.md](iron_tide/docs/memory/HERO_CHRONICLES_TPS_DESIGN.md)。

- 简化 **「英雄列传」FPS/TPS 主角头顶血条，去除多余卡片底板遮罩、外框与指向三角**（[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)）：
  - **纯血盾条去遮罩**：移除 `_draw_player_world_hud()` 中包裹主角头顶血条的半透明深色矩形卡片底板、外阴影、卡片边框及底边指向三角，改为与敌友头顶血条一致的紧凑纯血条（1.5px 紧贴描边 + 暗底槽 + 白色受击缓降尾 + 5 等分刻线），老兵/篝火微标与精确血量读数直接以带阴影浮动文字置于血条上方，金鳞护盾副条紧贴主血条正上方展开，完整保留准星近距避让与残血 `<30%` 外侧 `[H]` 热汤急救提示。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `chronicles_fps_enemy_seek_regression.tscn` **13 / 13** 与 `chronicles_tps_regression.tscn` **275 / 275**（均 0 失败、0 SCRIPT ERROR）；有头实机亮/暗背景可读性与观感待试玩确认。

- 统一 **单机 SLG《铁潮：战区指挥》内外造价折扣、战区「范围直造」红警建造时间队列，并将「空降 MCV」与「增援 3 坦」改为左上角战略能量呼叫与回合冷却**（[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)、[warzone_v7_macro_regression.gd](iron_tide/tests/warzone_v7_macro_regression.gd)）：
  - **内外造价单一事实源**：新增 `WorldState.grand_cost_profile()` 与 `grand_unit_price()` 并补齐全图工业工厂 `NAINDP` 载具 75 折共享标记，经 `GrandSectorRuntime` 轻量缓存同步至 `Battle.production_price()`、`request_structure()` 与 `cancel_structure()`（普通遭遇战/战役零影响）；大世界「范围补兵」、战区顶栏「范围直造」与战场右侧原版建造栏对单位（科技树 `-10%`、复制中心步兵 75 折、工业工厂载具 75 折且不重复叠乘）及建筑/防御（`-12%`/`-15%`）完全同价、取消退费精确一致。
  - **范围直造接入真实建造时间与双产线队列**：改造 `GrandSectorRuntime.spawn_relay_unit()` 取消 0 秒瞬刷，改为步兵/载具双独立产线（单线上限 10），按原版 `GameData.ra2_build_time()` 与 `BattleClock.production_scale()` 随进度分期扣款、缺钱暂停、完工投放进场；按钮实时显示建造百分比/剩余秒数/队列数，支持**右键取消队尾订单并全额退还已扣费用**，中途退出或热驻留切回大世界自动全额退还尚未完工订单的已扣费用。
  - **空降 MCV 与增援 3 坦改为消耗左上角战略能量 `⚡` 并带回合 CD**：取消军费低价特供，统一归入左上角「战略指令 `⚡`」浮卡——「✈ 空降MCV」改为消耗 **`3⚡`**（科技树「重载装甲轮毂」可减至 `2⚡`）并带 **4 回合 CD**，「🛡 增援3坦」改为消耗 **`2⚡`** 并带 **3 回合 CD**；冷却状态持久化并在结束回合时递减，冷却中自动置灰并实时显示 `CD X回`。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression.tscn` **98 / 98**、`warzone_v7_macro_regression.tscn` **43 / 43** 与 `warzone_enemy_marks_regression.tscn` **20 / 20**（合计 **161 / 161 全绿，0 失败**）；有头实机左上角 6 按钮浮卡排版、范围直造进度宽度与右键取消手感待试玩确认，详见 [SESSION_2026-12-02_SLG_COST_UNIFY_RELAY_BUILD_TIME.md](iron_tide/docs/memory/SESSION_2026-12-02_SLG_COST_UNIFY_RELAY_BUILD_TIME.md)。

- 修复 **单机 SLG《铁潮：战区指挥》战区清光全部敌军后仅改顶栏文字、缺少居中胜利/失利结算弹窗提示问题**（[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **自动弹出 RA3 铬合金风格居中结算弹窗与语音提示**：战区 RTS 内清光全部敌军（含来袭敌军突击群，且排除双方同归于尽误判）时，自动按场景区分「🏆 敌军总司令部已攻克！」「★ 战区解放胜利！」或「★ 战区防卫胜利！」，播报胜利 EVA 语音并弹出居中结算弹窗 `GrandSectorOutcomeModal`；我军全灭时同步播报失利语音并弹出「☠ 本战区我军已全灭」弹窗。
  - **战果摘要、奖励预告与双按钮选择**：弹窗实时展示击毁敌方目标数、我方战损、幸存建筑与部队、当前军费以及返回大世界后的光复奖金（`$600`/`$950`）与「3 选 1 战地空投强化」/大捷结算预告；提供「返回大世界领空投奖励 (M)」主按钮与「继续留守建设」次按钮，点击留守可关闭弹窗继续采矿建厂，点击返回或按 `M` 立即清理弹窗并无缝回大世界领奖；同时注册 `HUD.register_overlay_panel()` 防点击穿透并在热驻留挂起/恢复时彻底释放防残留。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充版 `warzone_grand_world_regression.tscn` **98 / 98 全通过（0 失败，0 SCRIPT ERROR）**，覆盖清敌自动弹胜利弹窗、点击返回大世界按钮安全热挂起清理弹窗与衔接 3 选 1 战地空投奖励；有头实机窗口弹窗观感与语音实听待试玩确认，详见 [SESSION_2026-12-02_WARZONE_OUTCOME_MODAL.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_OUTCOME_MODAL.md)。

- 升级 **单机 SLG《铁潮：战区指挥》108 战区强离散非规整沙盘布局、多样化 3D 迷雾云团与全图连接路（未探索灰色提示 + 断桥/断路拓扑与阻挡）**（[grand_world_map.gd](iron_tide/scripts/warzone/grand_world_map.gd)、[grand_world_3d_stage.gd](iron_tide/scripts/warzone/grand_world_3d_stage.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **打破规整行列的强离散 3D 大陆布局与差异化迷雾云团**：大陆格距由 `16.5×14.5` 扩至 **`22.5×20.0`**（`270×180` 宏大沙盘），结合奇偶行错峰、宏观蛇形波、`±0.42` 格强确定性散落及 18 轮物理松弛（全对互斥 + 平面保序防公路打结 + 河岸轻退让），彻底消除横平竖直队列感（全图任意两点最小距 `14.54` 远大于方块宽 `7.80`，平均偏离规整格心 `0.44` 格），并改用全图 108 点精确 Voronoi 拾取；108 处未探索 3D 迷雾云团收紧尺寸并随机化 `3~5` 朵不规则云泡、朝向（35 档）、缩放与三档深浅材质，告别千篇一律的 5 瓣花阵列。
  - **全图可见的弯曲连接路网（未探索呈灰色）与 38 处断桥/断路**：在 `grand_world_map.gd` 统一 6 条立体大河真相源与 195 条连接公路拓扑，确定性生成 **38 处断路（22 处跨河断桥 + 16 处内陆塌方断路）** 并确保全部 108 战区单一连通且每点至少 2 条通路；画布不再跳过双端未探索公路，改以贴合方块/迷雾云团边缘的 3D 投影微弯公路全图绘出——**未探索完好路显示清晰灰色连接路**（跨河段带桥栏），半探索前沿路自蓝青渐隐入灰，双端已探索保持翠绿补给/赤红前线/暗红敌后公路；**断桥/断路**两侧绘制截断残路与锯齿断口、中段明显留空（未探索呈低调灰色断口 `×`，已探临近高亮红橙断口并标 `✕ 断桥`/`✕ 断路`，陆地断路缺口同步生成 3D 塌方山岩），右上角 108 格战略雷达同步绘出淡灰连通网并留空断路。
  - **断路真实阻挡行军与交互反馈**：`WorldGrid.neighbors()` 自动排除断路，行军 BFS、寻路、补给覆盖与 AI 行动统一遵守断路绕行；直接点击/拖拽穿越断路时拦截提示「`断桥/断路`已中断，请沿完好公路绕行」，悬浮 Unit 卡片四方位手柄在断路方向自动禁用并绘出灰红 `✕` 标。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充版 `warzone_grand_world_regression.tscn` **98 / 98** 与 `warzone_v7_macro_regression.tscn` **41 / 41**（合计 **139 / 139 全通过，0 失败，0 报错**）；有头实机下强离散视觉留白、灰色未探索连接路对比度与断桥/断路观感待试玩确认，详见 [SESSION_2026-12-02_WARZONE_SCATTER_AND_BROKEN_ROADS.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_SCATTER_AND_BROKEN_ROADS.md)。

- 增强 **单机 SLG《铁潮：战区指挥》顶栏军费悬停采矿车/矿场明细与大地图/小地图格子己方资产定位标注（MCV / 建造厂 / 兵营 / 战车厂 / 矿场 / 采矿车）**（[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[grand_sector_minimap.gd](iron_tide/scripts/warzone/grand_sector_minimap.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[warzone_v7_macro_regression.gd](iron_tide/tests/warzone_v7_macro_regression.gd)）：
  - **顶栏军费悬停总览与单区矿场/采矿车分档收益上限**：为顶栏 `军费 $X (+$Y/回)` 标签开启鼠标悬停响应（同步补齐军衔标签悬停响应），正式接入按战区等级分档的单区计息上限（普通战区 `2矿/3车`、总指挥部 `2矿/4车`、富矿带/多人大战区 `3矿/5车`、重装要塞 `3矿/6车`、铁幕总司令部 `4矿/8车`，科技树「双坞卸矿平台」再 `+1` 计息采矿车；超出部分仍可在战区内采矿但不重复计入大世界回合产矿），鼠标移上去即可查看全战区采矿车/矿场总数与有效计息数、全局倍率、各战区 `矿场 X/上限 · 矿车 Y/上限` 与 `+$当前 / 上限 $满产/回`（达标自动标注 `[已满产]` / `[超额封顶]`），并附全图 MCV/建造厂/兵营/战车厂后勤概览；中央战区条与雷达悬停明细同步展示 `矿场 X/上限 · 矿车 Y/上限`。
  - **大地图 108 格方形小地图格子、右上角战略雷达、底部 4×3 战区小地图定位与点击白框显示覆盖范围**：`WorldState.sector_ally_assets()` 统一精确汇总各战区己方 MCV（活体+待空降不重算）、建造厂、兵营、战车工厂、矿场与采矿车；大地图每个已探索独立方形小地图格子底缘内侧直接绘出原版 Cameo 微缩标牌（`MCV`/`基`/`兵`/`厂`/`矿N`/`车N`，远景自动退化为高对比色块防遮挡）；右上角 108 格战略雷达每格同步点亮左上金菱（`MCV`）、右上琥珀/青块（`建造/兵营/车厂`）与左下翠绿块（`矿车/矿场`），配底部微图例与鼠标悬停格实时明细浮框；底部 4×3 战区小地图独立区分兵营 Cameo（盟军 `GAPILE`/苏军 `NAHAND`）并支持悬停查看该格资产详情；中央战区条将易误解的 `0/3跳` 改为可点击的「`基地本区(覆3格)` / `兵营本区(覆4格)` / `车厂本区(覆4格)`」按钮，点击后按钮亮起 2px 纯白外框并在大地图、连通公路与右上角 108 格雷达上同步点亮全部覆盖战区的纯白框与 `源 / 距N格` 徽标（再点或按 `Esc` 关闭）。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充版 `warzone_v7_macro_regression.tscn` **53 / 53**、`warzone_mid_exit_autosave_regression.tscn` **15 / 15** 与 `warzone_enemy_marks_regression.tscn` **20 / 20**（合计 **88 / 88 全通过，0 失败**，本次改动文件 0 SCRIPT ERROR；`warzone_grand_world_regression.gd:835` 因同仓库并行改动的重名变量 `all_secs` 暂未复跑）；有头实机下悬停提示框、各缩放倍率方块标牌密度、雷达悬停明细与白框覆盖范围观感待试玩确认，详见 [SESSION_2026-12-02_WARZONE_FUNDS_HOVER_AND_MAP_ASSETS.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_FUNDS_HOVER_AND_MAP_ASSETS.md)。

- 优化 **单机 SLG《铁潮：战区指挥》战区顶部悬浮栏（`GrandSectorTopBar`）与「范围直造」增援条（`GrandSectorRelayBar`）防重叠布局、RA3 铬合金视觉风格与 Cameo 图标显示**（[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **动态避让标准顶栏与战术地图**：新增 `GrandSectorHudDock` 实时监听 `HUD._topbar` 展开/收起与视口尺寸变化，顶栏展开时自动下移至其正下方（零遮挡「击杀 / 开局订单 / 百合子 / 暂停 / 倍速」）、顶栏收起时自动贴顶；横向严格限定于左侧情报按钮与右侧 `战术地图`（`SIDEBAR_WIDTH = 272 px`）之间的安全战场区居中排布，并接入 `HUD.covers_world_pixel()` 防点击穿透与 `cmd_hint` 顶部避让。
  - **去除固定巨幅空白框 + 窄屏自动折行**：取消原先写死的 900 px / 860 px 固定宽，两条面板严格按内容紧致收缩（顶栏 `900 → 425 px`，范围直造条收起 `1028 → 315 px`）；范围直造条内部改用 `HFlowContainer` 宽屏单行、窄屏自动安全折行不碰小地图。
  - **统一 RA3 铬合金风格 + 修复 Cameo 图标消失与三态文字配色**：替换突兀的扁平荧光青框为 `Ra3Skin` 金属渐变面板与按钮（随玩家阵营自动切换盟军青/苏联红），精简重复文案并去除失真表情符号；修复 `expand_icon = true` 将单位 Cameo 图标压成 0 宽的缺陷（改用 `expand_icon = false` + `icon_max_width = 24` + `TEXTURE_FILTER_NEAREST`，并同步修复大世界「范围补兵」条），补齐 `font_disabled_color` / `icon_disabled_color` 清晰区分可直造（亮绿）、资金不足（暖琥珀）与前置未解锁（暗灰蓝）。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression.tscn` 全部战区顶栏/范围直造/残敌/热驻留与新增防重叠几何断言（`topY=67.0>=61.0`、`hiddenY=6.0`、`topW=425`、`relayW=1028→315`、`mmX=1328`、Cameo 图标与点击遮挡均通过，0 SCRIPT/SHADER ERROR；全量 98 项中 97 通过，1 项并行编辑的全图陆地断路数量断言待其自身收口）；有头多分辨率实机质感与窄屏折行观感待试玩确认，详见 [SESSION_2026-12-02_WARZONE_TOPBAR_RELAY_HUD_POLISH.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_TOPBAR_RELAY_HUD_POLISH.md)。

- 新增 **首张《红色警戒3》官方遭遇战真 3D 地图移植：《红警3 · 无限岛（Infinity Isle / `ra3_infinity_isle`）》**（[export_ra3_skirmish_3d.py](tools/ra3_mirage/export_ra3_skirmish_3d.py)、[bake_ra3_skirmish_map.py](tools/ra3_mirage/bake_ra3_skirmish_map.py)、[ra3_skirmish_backdrop_3d.gd](iron_tide/scripts/world/ra3_skirmish_backdrop_3d.gd)、[ra3_skirmish_terrain_3d.gdshader](iron_tide/shaders/ra3_skirmish_terrain_3d.gdshader)、[ra3_tropical_ocean.gdshader](iron_tide/shaders/ra3_tropical_ocean.gdshader)、[ground.gd](iron_tide/scripts/world/ground.gd)、[ra3_infinity_isle.json](iron_tide/data/maps/ra3_infinity_isle.json)、[ra2_art.gd](iron_tide/scripts/core/ra2_art.gd)、[native_maps.gd](iron_tide/scripts/world/native_maps.gd)、[skirmish_maps.gd](iron_tide/scripts/world/skirmish_maps.gd)、[lobby.gd](iron_tide/scripts/screens/lobby.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[battle_snapshot.gd](iron_tide/scripts/save/battle_snapshot.gd)、[ra3_infinity_isle_regression.gd](iron_tide/tests/ra3_infinity_isle_regression.gd)）：
  - **主战场真 3D 实时地图渲染与 1:1 未压缩起义时刻高低差管线**：建立通用 RA3 遭遇战真 3D 地图导出与运行时渲染管线，从正版《红警3：起义时刻》`MapsMultiplayer.big`（`map_mp_2_rao1.map`）、`Terrain.big`、`StaticStream.big`/`GlobalStream.big` 与 `WBData.big` 直提 **100% 原始 1:1 未压缩 Q8.8 高低差**（海床 `-16.5` / 水面 `-1.0` / 双岛 `0.0` / 中央高地完整 `+7.0` 单位悬崖落差，全分辨率 `590×440` 网格经 16-bit 无损 `terrain_height.png` 毫秒级加载，零压扁、零降采样）与全部 **18,804 条 `BlendTileData v27` 手绘混合边**，离线沿主太阳方向在真实高度场上光线步进烘焙 `terrain_shadow_ao.png`（高地山体长阴影 + 陡崖沟壑 AO + 峭壁岩面雕刻），通过 `Ra3SkirmishBackdrop3D` 独立 `SubViewport` + 正交 `Camera3D`（`pitch = asin(Iso.K)`、`size = (vp_h / zoom.x) / 11.0`）与 `Battle` 2D 等距相机 1:1 像素级同步，并通过 `Iso.begin_lifted` / `ground_lift_px_at` 将高地上的建筑、3D 矿脉、爬坡单位、血条与点击拾取逐像素贴合真实 `+7.0` 悬崖山顶（主岛 `0 px` → 山顶 `+66.7 px`，对其他 51 张 RA2/YR 地图零影响）；实时渲染 **原生 `512×512` 36 层独立 `Texture2DArray` 无损地表漫反射/法线** + `TSNoiseUrb`/`TSCloudMed` 宏观云影、**EA `Ocean.fx`/`FXOceanRA3` 实时 3D 热带果冻海洋**（`LUTDepthTint` / `Octave3_NRM` / `OceanFoam` 蕾丝浪花 / 晴空白云反射 / 浅滩透底见水下珊瑚沉船）、33 段带圆滑路口接头的正面绕序 3D 沙土路，以及 **51 种原版 3D 模型共 1,828 个 GPU 实例化实体**（恢复全部 839 丛 `CC_GRASS*` 3D 热带草簇、全量接入 `_SPM` 高光贴图，所有 3D 悬崖巨岩 100% 物理无缝贴合 7 米高峭壁）；玩家双方阵营模型完整保留原貌以兼容 2 代及后续 2 代 vs 3 代对战。
  - **全套地图中立建筑与 6 座金矿脉节点真 3D 实时渲染 + 中心重叠双系统采矿**：新建 [ra3_map_structure_3d.gd](iron_tide/scripts/buildings/ra3_map_structure_3d.gd)（`MSAA_4X` `SubViewport` + `tps_ra3_structure.gdshader` 金属高光/法线/自发光/占领实时阵营色/受损破洞 + W3D 骨骼动画 + 地下基座裁切），在有头真 3D 模式下全面替换地图内所有 2D 纸片与 RA2 像素建筑——**4 座提基草屋（`RA3_TIKIHUT`，真 3D 茅草高脚屋，6 人驻军开火）**、**1 座中央科技观察站（`RA3_OBSPOST`，真 3D 钢铁雷达塔带旋转雷达锅骨骼动画与占领实时阵营色，提供 `16×CELL` 超大视野）**、**2 座科技钻油井（本图 `CAOILD` 改用正版 RA3 真 3D `NBOilDerrick` 抽油机+混凝土基座与驴头上下摆动动画）** 以及 **6 座陆地金矿脉节点（本图 `NativeOreDrill` 改用正版 RA3 真 3D `NBOreNode` 矿井+混凝土地基+发光金矿簇）**；同时将 54 格满级金矿/高地宝石矿紧凑重叠生成在 6 座 3D 矿脉中心（有头 3D 下隐藏满地 RA2 2D 散矿贴图），100% 兼容 2 代矿车采集与未来 3 代中心矿场两套采矿系统，并同步接入大厅、中文说明与存读档恢复（无头模式安全回退 2D 精灵与底图）。
  - **验证范围**：`tools/check_native_terrain.py` 扫描 578 格报 `review []` / `regression []`；Godot 4.7.2 无头 `--import` 0 报错；全图斜坡审计 `tests/all_map_slope_audit.tscn` 通过 **`maps=52, native=41, failures=0`**；无头专项回归 `tests/ra3_infinity_isle_regression.tscn` 通过 **`44 / 44（0 失败）`**；在未激活私有隔离桌面以 RTX 5060 Ti 真 GPU 实测终版 `v12` 通过 **`50 / 50（0 失败、0 ERROR / 0 WARNING）`**，并完成中央高地与西岛基地两张 1600×900 实机截屏目检确认 1:1 未压缩 `+7.0` 悬崖峭壁、山体投射大阴影、全 3D 地图建筑/矿脉高低落差、512px 地表、839 丛草簇与果冻波光海效果到位；有头交互拖屏帧率与 1v1 长局平衡待试玩确认，详见 [SESSION_2026-12-02_RA3_INFINITY_ISLE_PORT.md](iron_tide/docs/memory/SESSION_2026-12-02_RA3_INFINITY_ISLE_PORT.md)。

- 接入 **「英雄列传」FPS/TPS 建筑建造中《红警3：起义时刻》原版 3D 建筑工地效果（施工围栏 + 钢管脚手架 + 500 帧起架/拆架动画 + 扬尘/电焊弧光/警示灯与 AI 施工工地）**（[import_chronicles_animated.py](tools/ra3_mirage/import_chronicles_animated.py)、[tps_ra3_scaffold.gdshader](iron_tide/shaders/tps_ra3_scaffold.gdshader)、[tps_ra3_structure.gdshader](iron_tide/shaders/tps_ra3_structure.gdshader)、[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[chronicles_fps_ra3_building_fx_regression.gd](iron_tide/tests/chronicles_fps_ra3_building_fx_regression.gd)）：
  - **原版起义 3D 施工脚手架与双面镂空围栏**：从正版《红警3：起义时刻》直提 `SSBaseDefenseAdvanced_Scaffold`（小）、`SBPowerPlant_Scaffold`（中）、`SBPowerPlantAdvanced_Scaffold`（大）三套共享 3D 脚手架模型与完整 500 帧骨骼搭设/拆架动画及 `SB_ConstructionFence`/`SB_ScaffholdingSet` 全套 PBR 贴图（全量启用 Mipmap）；新增双面镂空工地着色器 `tps_ra3_scaffold.gdshader`（`alpha_scissor=0.45` 保留铁丝网/钢架镂空、阵营色涂装、电焊脉动反光与地基下零穿模裁切），全 12 座建筑建造中按规格自动包裹对应工地围栏与脚手架，尾段自动降地拆架退场。
  - **全苏联建筑蒙皮拔地而起与原版施工粒子特效**：为拆件炮塔式苏联防御塔（哨戒炮/防空炮）建造期补齐完整蒙皮态，4 座苏联建筑全部真实播放原版 `*_BLD` 骨骼建造动画并裁切地基下未升出部分（玩家建造时长调整至 `2.65s` 完整呈现起架→组装→拆架）；同步导出并接入原版 `FXDustAnim` 3×3 施工扬尘（`Con_Tiny`/`Con_Med`）、`FXLenzflareHDR01` 电焊强弧光（`Con_Flash`）、`FXLenzFlare01` 工地警示灯光（`Con_Lights`）与飞溅电焊火星。
  - **第三/四幕盟军 AI 建造厂施工点全面升级为真 3D 建筑工地**：`SkirmishAiBuildSite` 淘汰旧版简陋蓝板/光柱，改以混凝土地基挂接实时手动进度驱动的 `ChroniclesRa2Structures3D`（同步推进 500 帧起义脚手架与盟军 `*_BLD_SKN` 展开成型 + 持续喷发施工扬尘/电焊火花 + 头顶「工地施工 XX%」进度牌），完工后无缝落成不重复起架。
  - **验证范围**：Godot 4.7.2 无头隔离存档 `--import` 0 报错（10 张新增工地/特效 PNG 全开 Mipmap），实测通过扩充版 `chronicles_fps_ra3_building_fx_regression.tscn` **18 / 18**、`chronicles_fps_tower_placement_regression.tscn` **13 / 13** 与 `chronicles_tps_regression.tscn` **275 / 275** 共 **306 / 306 全绿（0 失败）**；有头实机脚手架比例、围栏铁丝网镂空锐度与施工粒子亮度层次待试玩确认，详见 [SESSION_2026-12-02_FPS_RA3_CONSTRUCTION_SITE_SCAFFOLD.md](iron_tide/docs/memory/SESSION_2026-12-02_FPS_RA3_CONSTRUCTION_SITE_SCAFFOLD.md)。

- 调整 **「英雄列传」FPS/TPS 敌人隐匿标敌、攻击我方直接标出、久未见敌提示按 `[Tab]` 与 `[Tab]` 扫描红点追踪机制**（[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[chronicles_fps_enemy_seek_regression.gd](iron_tide/tests/chronicles_fps_enemy_seek_regression.gd)）：
  - **默认不直接标出未暴露敌人**：移除未扫描前的全图雷达红点、常驻视野外红箭头、自动地面锁敌箭带以及右上寻敌态势卡方位泄露，并给敌方头顶血条接入标记/受伤/准星无遮挡直视门控，避免未交火满血敌人隔墙透视出卖位置。
  - **攻击我方的敌人立即直接标出**：全量接入敌方步兵/载具/空军（`fired_hitscan`/`fired_rocket`/`fired_shell`）、敌方防御建筑（`fired_weapon`）及 Boss 全套 9 类攻击信号；一旦向我方（主角、友军、防御塔、电厂、野战电台）开火，立即进入 `8.0s` 交火暴露态（持续攻击自动刷新），直接标出雷达红点+红脉动环、屏幕内交火红点、视野外红色方向标、头顶血条及态势卡方位，停止攻击超时后自动恢复隐匿。
  - **长时间没看到敌人提示按 `[Tab]` 找敌人**：在战斗阶段且场上仍有存活敌军/活跃敌营时，以镜头前向视野锥结合世界掩体双点射线遮挡（`LOS`）判定是否看到敌人；连续 `≥ 6.0s` 未看到敌人且未处于扫描态时，不直接标出敌人，而在屏幕中上方弹出呼吸高亮的 `[Tab]` 寻敌提示胶囊、触发防刷屏字幕提醒并脉冲高亮右上寻敌卡；玩家看到无遮挡敌人或按下 `[Tab]` 后提示立即消除。
  - **`[Tab / T]` 扫描后全图出红点并实时追踪**：按下 `[Tab]` 释放声呐脉冲（持续 `8.0s`、冷却 `5.0s`），立刻清除未见敌提示，全图雷达浮现敌人/敌营鲜明红点与青色脉冲环、屏幕内目标绘出中心醒目追踪红点与四角扫描框、视野外目标绘出方向标，并启动 3D 地面流动箭带与 2D 悬浮菱标实时追踪最高优先级目标（Boss 优先，贴近 `<5.2m` 自动收起地面箭带防遮挡），扫描到期后未攻击我方的敌人重新隐匿。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过更新后的 `chronicles_fps_enemy_seek_regression.tscn` **13 / 13（0 失败）**（覆盖默认隐匿、攻击我方步兵/火箭/建筑直接标出、8s 停止攻击复隐、6s 未见敌弹 `[Tab]` 提示、掩体遮挡保提示与无遮挡消提示、`[Tab]` 扫描全图红点+地面追踪、Boss 优先级、敌营扫描追踪与切幕重置）与 `chronicles_tps_regression.tscn` **275 / 275（0 失败）**；有头实机红点亮度、提示条避让 Boss 血条与实战节奏待试玩确认，详见 [SESSION_2026-12-02_FPS_STEALTH_SCAN_TRACKING.md](iron_tide/docs/memory/SESSION_2026-12-02_FPS_STEALTH_SCAN_TRACKING.md)。

- 新增 **「英雄列传」FPS/TPS 鼠标中键旋转建造盘（支持按住中键拖动甩盘松开即建、轻点中键切出保持、滚轮旋转与局部 0.25× 战术慢动作）**（[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)、[chronicles_fps_build_wheel_regression.gd](iron_tide/tests/chronicles_fps_build_wheel_regression.gd)）：
  - **按住鼠标中键拖动 + 轻点中键切出保持双态交互**：在英雄列传 FPS 战斗中按下鼠标中键（滚轮按下）立即展开 9 扇区全息旋转建造盘（涵盖 `[1~3 / 8]` 防御与电力及 `[4~7 / 9]` 伞兵援助，复用原版 RA2 Cameo 图标并高亮费用/电力/上限与「没钱/缺电/已满」警示），期间屏蔽射击/精瞄与 3D 镜头转动并平滑启用局部 `0.25×` 战术慢动作（`tactical_time_scale` / `player.sim_time_scale`，绝不修改全局 `Engine.time_scale`）；支持**按住中键拖动指向目标扇区松开即刻部署**（防御塔/电厂无缝切入 3D 选点放置，伞兵直接空投，拖回圆心死区松开取消），也支持**轻点中键（≤0.30s 无拖动）切出保持**后用鼠标移动或滚轮顺/逆时针旋转选定、左键确认、右键/`Esc`/再按中键关闭，且 3D 选点放置途中可直接按中键换选、第四幕 Boss 二阶段 1v1 结界封锁时自动拦截并收起。
  - **全息旋转动效与操作说明同步**：`hud.gd` 新增 `RadialBuildWheel` 覆盖层，包含旋入弹性展开动画、双层反向旋转全息棘轮外环、随指针平滑旋转对齐的圆心指向翼片与虚拟拖拽激光准星、中央全息战术详情屏及底部操作指南条，并同步更新右侧建造栏标题、暂停菜单与列传大厅操作说明。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增专项 `chronicles_fps_build_wheel_regression.tscn` **20 / 20**、既有 `chronicles_fps_tower_placement_regression.tscn` **13 / 13** 与 `chronicles_tps_regression.tscn` **275 / 275**（合计 **308 / 308 全绿、0 失败、0 SCRIPT ERROR**）；有头实机转盘视觉比例、旋转阻尼与按住中键拖动甩盘手感待试玩确认，详见 [HERO_CHRONICLES_TPS_DESIGN.md](iron_tide/docs/memory/HERO_CHRONICLES_TPS_DESIGN.md)。

- 优化 **战斗侧栏生产面板为三列纯图标布局、悬停查看造价与秒数、收窄侧栏宽度 104 px 并修复标题截断**（[hud.gd](iron_tide/scripts/ui/hud.gd)、[production_inspector.gd](iron_tide/scripts/ui/production_inspector.gd)、[production_tooltip.gd](iron_tide/scripts/ui/production_tooltip.gd)、[production_factories.gd](iron_tide/scripts/ui/production_factories.gd)、[auto_w.gd](iron_tide/scripts/units/auto_w.gd)）：
  - **生产卡片纯图标化与三列高密度网格**：移除卡片右侧名称/造价/秒数文字栏，改以 `64×54` 起的纯图标网格按 **3 列**（原 2 列 `140×70`）排布并保留原版 `CameoWipe` 顺时针建造进度擦除、状态徽标与 `xN` 队列角标，同高度下可视生产项翻倍；用 `_prod_status_text` / `production_card_status()` 取代旧隐藏文字节点。
  - **悬停查看造价、秒数与实时状态**：悬停生产图标时，详情栏展开态在顶部通栏直接展示图标、名称与实时 `造价 · 秒数 · 状态`（不另弹浮窗遮挡战场），详情栏收起或关闭时自动通过紧凑浮层（`300 px`）展示 `名称 · 造价 · 秒数`、`[状态]` 与简介，建造中/就绪建筑同步保留造价与预计秒数。
  - **侧栏收窄与文字排版修复**：`SIDEBAR_WIDTH` 由 `376.0` 收窄至 **`272.0`**（面板外宽 `368 → 264 px`，战场视野直接多出 `104 px`，设置抽屉保持独立 `376 px`）；页签列数随可见页签数动态铺满、队列条超 4 项自动横滚、提示文本补齐自动换行；将「一键维修/自动抢修」由均分拉伸改为右对齐紧凑 `72×26` 按钮，根治收起态「指令甲板 · 当前选择」文字被挤截问题（实测需宽 `125 px` / 实得 `166 px`）。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `production_sidebar_regression` **265 / 265**、`power_bar_sidebar_regression` **246 / 246**、`production_clock_regression` **56 / 56**、`production_hold_regression` **72 / 72**、`production_reason_regression` **70 / 70**、`dual_build_regression` **72 / 72**、`sold_production_regression` **110 / 110**、`display_settings_regression` **81 / 81**、`battle_clock_regression` **622 / 622** 与 `ra3_presentation_regression` **38 / 38** 共 **1,632 / 1,632（0 失败）**，并完成标题宽度无截断探针核验；有头实机多分辨率排版观感与悬停手感待试玩确认，详见 [SESSION_2026-12-02_ICON_ONLY_PRODUCTION_SIDEBAR.md](iron_tide/docs/memory/SESSION_2026-12-02_ICON_ONLY_PRODUCTION_SIDEBAR.md)。

- 调整 **「英雄列传」FPS/TPS 主角血量条位置至主角头顶正上方**（[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)）：
  - **头顶自适应锚点与紧凑横向血盾条**：`player_controller.gd` 将 `get_head_hud_pos()` 从身体左侧外缘改回主角头顶正上方（站立 `y+2.08m`、卧倒自适应压低至 `y+1.15m`，右侧身旁竖向弧形耐力条不变）；`hud.gd` 的 `_draw_player_world_hud()` 改为紧凑横向血盾卡片（带底边指向三角、5 等分主血条与受击缓降白尾、老兵/篝火微标与精确血盾读数、开启金鳞护盾时上方动态展开青蓝护盾副条与余时、残血 `<30%` 外侧弹出 `[H]` 热汤提示，以及距准星 `<92px` 时平滑左上让位防挡瞄准）。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `chronicles_tps_regression.tscn` **275 / 275（0 失败、0 SCRIPT ERROR）**（含新增站立/卧倒头顶锚点断言）；有头实机头顶血条比例、开盾展开与残血提示观感待试玩确认，详见 [HERO_CHRONICLES_TPS_DESIGN.md](iron_tide/docs/memory/HERO_CHRONICLES_TPS_DESIGN.md)。

- 修复 **镭射幽浮（`DISK`）悬停与飞行时持续高频上下抖动问题**（[yr_yuri.json](iron_tide/data/yr_yuri.json)、[unit_flight.gd](iron_tide/scripts/units/unit_flight.gd)、[yuri_skirmish.mjs](iron_tide/tools/yuri_skirmish.mjs)、[disk_blackout_regression.gd](iron_tide/tests/disk_blackout_regression.gd)）：
  - **补齐 `DISK` 缺失的尤复原版 `Jumpjet*` 与 `BalloonHover` 字段**：`data/yr_yuri.json` 的 `source_units.DISK.extra` 此前遗漏了原版 `rulesmd.ini` 飞行参数（导致 `no_wobbles` 回退 `false`、`deviation` 回退 `40`、`height` 回退 `500`、`turn_rate` 回退 `4`）；现按原版补齐 `BalloonHover=yes`、`JumpjetNoWobbles=yes`、`JumpjetHeight=750`、`JumpjetClimb=8`、`JumpjetCrash=15`、`JumpJetAccel=10`、`JumpJetTurnRate=100`、`JumpjetWobbles=.1`、`JumpjetDeviation=15`、`Crashable=yes`、`TiltCrashJumpjet=yes`，并同步更新导出脚本 `tools/yuri_skirmish.mjs` 防止后续重跑丢失。
  - **修正 `UnitFlight` 悬停摆动频率 15 倍放大 Bug**：`unit_flight.gd` 原 `_wobble_freq = wobble * TICKS * TAU` 将原版按「每秒摆动次数」定义的 `JumpjetWobbles` 误乘逻辑帧率 `15`（把默认 `0.15 Hz` 放大成 `2.25 Hz` 高频抽搐）；现修正为 `wobble * TAU`，消除所有未设 `JumpjetNoWobbles` 的 jumpjet 飞行器高频震动隐患，同时保留火箭飞行兵专属 2.4s 柔和悬停摆动。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充版 `disk_blackout_regression.tscn` **42 / 42（0 失败、0 报错）**，覆盖原版吸电/偷钱/防扎堆/`DISKRAY` 光锥与存读档、飞碟 `no_wobbles=true` 与 `750` 巡航高度严格恒定无抖动、`750` 高度坠毁触地引爆，以及 `ZEP`/`JUMPJET`/`SCHP`/`SHAD` 飞行参数回归；有头实机飞行与吸取观感待试玩确认，详见 [SESSION_2026-12-02_DISK_HOVER_WOBBLE_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_DISK_HOVER_WOBBLE_FIX.md)。

- 修复 **炉火（`E2`）升级 RA3 真 3D 英雄模型后按 W「金鳞战垒」缺少卧倒/爬行动作与卧倒金鳞背甲问题，并顺带修复全部 5 位 3D 步兵英雄 W3D 骨骼平移贴地**（[import_ra3_heroes.py](tools/ra3_mirage/import_ra3_heroes.py)、[hero_gear_builder.py](tools/ra3_mirage/hero_gear_builder.py)、[ra3_hero_infantry_model.gd](iron_tide/scripts/units/ra3_hero_infantry_model.gd)、[sparkcore_art.gd](iron_tide/scripts/units/sparkcore_art.gd)、[all_heroes_hd_visual_regression.gd](iron_tide/tests/all_heroes_hd_visual_regression.gd)）：
  - **补齐原版 RA3 动员兵全套 6 条卧倒骨骼动画与 3D 金鳞战垒背甲**：为炉火提取原生 `SDVA`（扑倒过渡）、`SIDA`（贴地架枪待机）、`SMVA`（低姿匍匐爬行）、`SATA`（卧姿开火）、`SGTA`（起身过渡）、`SDIA`（卧倒阵亡），等比扩宽视口余量防卧倒枪口裁边；新增 512×512 锻金龙鳞 PBR 贴图与贴背弧面 3D 金鳞战垒背甲（`condition="ember_prone"`，站立隐藏、按 W 卧倒自动展开贴背）。
  - **接入卧倒状态机、护盾穹顶与 W3D 局部平移修正**：修复 `Ra3HeroInfantryModel._sample_clip()` 漏乘 `rests[b].basis` 导致卧倒/蹲射/阵亡悬空的问题；接入按 W 卧倒/起身过渡（开火或移动即时打断）、适配 0 级 5% 移速的低速匍匐阈值、带盾淡青/鎏金双环护盾罩、压低卧姿火星起点与 `muzzle()`/`center()` 弹道高度。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 报错；未激活私密隔离桌面真实 GPU 通过 `all_heroes_hd_visual_regression.tscn` **65 / 65 全绿（0 失败、0 报错）** 并完成展台卧倒正/背特写与纯草地站立/带盾卧倒/无盾匍匐对比截屏目检；无头隔离存档复跑 `furnace_contract_regression.tscn` 确认炉火 W 卧倒/火力/移速/护盾/防空车/存读档断言通过（仅存 10 项既有新英雄契约池/旧 HUD 节点历史用例差异）；有头实机连续按 W 切换与实战开火手感待试玩确认，详见 [SESSION_2026-12-02_ALL_10_LEGACY_HEROES_RA3_HD_PBR_UPGRADE.md](iron_tide/docs/memory/SESSION_2026-12-02_ALL_10_LEGACY_HEROES_RA3_HD_PBR_UPGRADE.md)。

- 修复 **强制攻击（`Ctrl+左键` / `A+左键`）不能打空地和桥问题**（[force_fire.gd](iron_tide/scripts/units/force_fire.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[open_topped.gd](iron_tide/scripts/units/open_topped.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[bridge_damage.gd](iron_tide/scripts/world/bridge_damage.gd)、[force_fire_ground_bridge_regression.gd](iron_tide/tests/force_fire_ground_bridge_regression.gd)）：
  - **修复多方结盟遭遇战空地/桥梁被误判为同队友军**：在 2v2/3v3/4v4 遭遇战中当席位 1（`"enemy"`）与玩家同队时，原 `ForceFirePoint.side = "enemy"` 会触发 `unit._weapon_domain_valid()` 与 `ForceFire.weapon_reason()` 的友军拦截，致使光标变红叉且全图空地与桥梁均无法强制攻击；现已将 `ForceFirePoint` 明确排除在友军/同队判定之外，并为 `attack_domain_valid` / `_weapon_domain_valid` / `OpenTopped.cargo_can_attack` 补齐 `force_order` 透传（同时保留常规自动索敌对同队 AI 友军的保护）。
  - **修复立体高桥点击反投影、三车道外侧受击漏算与跨水桥海战判定**：`ForceFire.pick()` 接入 `overpass.pick_deck()` 使《好莱坞》《丘陵》点击可见抬升桥面精准落回逻辑桥段；`BridgeDamage.blast()` 保持原始存档节段键不变，按全 9 张三车道高桥展开受击判定盒消除小溅射炮弹命中外侧车道 0 伤害问题；跨水高桥与低桥按 `in_naval_water` / 原图水底 `bridge_base` 标记 `is_naval = true`，恢复潜艇与海豚对跨水桥梁的强制攻击（纯陆地仍拦截）。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 报错，隔离存档实测通过新增 `force_fire_ground_bridge_regression.tscn` **55 / 55**、`force_fire_regression.tscn` **201 / 201**（含冷读档）、`bridge_damage_regression.tscn`、`bridge_weapons_regression.tscn` **216 / 216**、`high_bridge_overpass_regression.tscn` **93 / 93** 与 `full_frame_regression.tscn` **74 / 74**（全部 0 失败、`EXIT=0`）；有头实机手操观感待试玩确认，详见 [SESSION_2026-12-02_FORCE_FIRE_GROUND_BRIDGE_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_FORCE_FIRE_GROUND_BRIDGE_FIX.md)。

- 完成 **多 AI 卡顿专项性能优化第三十五批（`O193–O197`，开启 Auto W 口径，零降频/零削弱 AI 强度）**（[battle.gd](iron_tide/scripts/world/battle.gd)、[build_range_preview.gd](iron_tide/scripts/world/build_range_preview.gd)、[skirmish_tactics.gd](iron_tide/scripts/world/skirmish_tactics.gd)、[skirmish_operations.gd](iron_tide/scripts/world/skirmish_operations.gd)、[house_ai.gd](iron_tide/scripts/world/house_ai.gd)、[skirmish_ai.gd](iron_tide/scripts/world/skirmish_ai.gd)、[ai_unit_dispatch.gd](iron_tide/scripts/world/ai_unit_dispatch.gd)、[ai_base_access.gd](iron_tide/scripts/world/ai_base_access.gd)、[ai_base_routes.gd](iron_tide/scripts/world/ai_base_routes.gd)、[ai_bridge_repair.gd](iron_tide/scripts/world/ai_bridge_repair.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[ai_wall_clearance.gd](iron_tide/scripts/units/ai_wall_clearance.gd)、[ai_counterfire.gd](iron_tide/scripts/units/ai_counterfire.gd)、[tactical_targeting.gd](iron_tide/scripts/core/tactical_targeting.gd)）：
  - **5 项同源 0 差异实机 ABBA 验证合入（并严格判退还原 2 项负收益方案）**：
    - **O193（AI 建筑选址与基地扩张探测削峰）**：`Battle` 新增 `cached_placement_poly`/`cached_placement_aabb`/`cached_placement_zones` 及障碍/钻井决策期缓存；`build_spot_ok()` 支持 `zones_checked` 透传、建筑/障碍 AABB 排斥与单位邻域过滤；`BuildRangePreview.zones_allow()` 展开切比雪夫 AABB 比较为 4 次浮点判定；`Tactics.expansion_site_ok()` 前置边界与 `zones_allow`；`HouseAI.building_site()` 预计算 72 向 `_ring_offsets`（1,440 探针 ABBA **−81.50%**，`276.1 → 51.1 µs/c`，0 差异）。
    - **O194（AI 态势感知、克制评分、目标评分与增量人口计数）**：`Battle` 新增 `ai_scan_opponents` 供 `Operations.targets()` 与 `Tactics.visible_opponents`/`visible_kirovs`/`air_defense_order`/`attack_position` 同决策 O(1) 复用（ABBA **−59.20%**）；`counter_score()` 按 `(airborne, prone, armor, ra2_armor)` 缓存基础 DPS（ABBA **−57.69%**）；`TacticalTargeting.score_at_distance()` 直读 `Unit`/`Building` 属性去动态反射 `Object.get()`（ABBA **−11.02%**）；`Unit._pop_counted` 不变式 + `Battle.on_unit_dead_population()` 消除单位死亡全图重建人口统计（ABBA **−99.14%**），`Battle._process` 无失效对象免 `filter` 分配。
    - **O195（`AiUnitDispatch` 多 AI 派兵与门控核心瘦身）**：`Unit` 新增 `_dispatch_admit_owner`/`_dispatch_admit_gen`，`AiUnitDispatch` 新增强类型 `allow_ai_unit()`/`allow_scan_ai_unit()` 内联整型帧门控，外层 `Unit.ai_path_allowed()`/`_refresh_target()` 提前过滤玩家单位，`_apply()` `"advance"` 仅扫己方 `_units_for_side` 并常量化 `preload`（满编拥塞 10,240 次门控 ABBA **−32.52%**，0 差异，`ai_dispatch_regression` **29/29**）。
    - **O196（AI 基地通道、围墙清理与修桥可达探测削峰）**：`AiBaseRoutes.obstruction()` 改仅扫己方单位/建筑、前置 `ai_blocked_route` 与距离平方剪枝并单遍统计 `type_counts` 赋能 `BaseAccess.sellable()` O(1) 判定（ABBA **−64.10%**）；`Unit._automatic_target_allowed()` 前置 `is_wall_type`（ABBA **−50.94%**）且 `_refresh_target()` 外层剪枝无围墙/非移动/空海矿车跳过 `AiWallClearance.update_ai()`；`AiBridgeRepair.reachable()` 按 `nav.epoch` 缓存静态地形可达性（12 桥屋 ABBA **−65.25%**，`ai_base_access_regression` **52/52**）。
    - **O197（多 AI 动态相位错峰与生产/反击削峰）**：`HouseAI._process()` 与 `_manage_base()` 解除硬编码 `% 5`/`% 3` 与仅 `tier >= 2` 限制，按实际 AI 数量 `ai_total` 均匀铺开 0.5s 轮询与 6s 重型操作相位（7-AI 并发峰值实测 `2 → 1`，零降低单个 AI 频率，并将 `BaseAccess.tick` 纳入决策缓存期）；`saving_for_armour()`/`additional_factory()` 仅扫己方数组（ABBA **−24.62%**）；`Unit._refresh_target()` 将 `is_ai` 前置于 `AiCounterfire.update()`。
  - **验证范围与 3 场 30s 开启 Auto W 串行满编压测对账**：临时探针 `TMP_REMAINING=0`；全量 **23 套无头回归 100% 全绿**（18 套官方标准回归 + 3 套桥/建筑动画专项 + `cadence_saved` + `ai_strategy_cadence_saved`，全部 `EC=0 / failed=0`）；14 个精准同步生产脚本无头加载 `battle.tscn` `PROD_LOAD EC=0 ERR_COUNT=0`。3 场 30s 开启 Auto W 满编压测全部 0 报错（`auto_w_disabled=False`）：Native 1.5× 实战确证 `house_ai.building_site` 每步含子 **−61.6%**、`Battle.build_spot_ok` **−40.2%**、`attack_position` **−56.6%**、`counter_score` **−36.0%**、`actor_visible_to_slot` 按步调用 **−8.9%**、`AiUnitDispatch._admit` **−98.6%**（调用 `49,482 → 2,992`）、`_entry` **−90.7%**（`45,230 → 2,757`）、`allow_scan` 按步调用 **−17.3%**、`AiBaseAccess.sellable` **−61.4%**（调用 `25,312 → 3,450`）、`AiBaseRoutes.obstruction` **−42.9%**、`AiWallClearance.update_ai` 按步调用 **−51.7%**、`allowed` **−64.1%**、`AiBridgeRepair.reachable` **−64.8%**（与 `skirmish_ai._try_train` 双双跌出 Top 15 单次尖峰）；本次压测窗宿主机背景负载偏高（`otherCPU 31.3%–36.7%`，峰值 `56.9%`），录得 Release 无头 1.5× `21.40 FPS`（P50 `49.79 ms`、P95 `77.34 ms`、`444` 步）、1.0× `27.99 FPS`（P50 `39.58 ms`、P95 `65.75 ms`、慢帧率由 `70.3%` 降至 `69.2%`、`449` 步）、Native 1.5× `9.89 FPS`（`297` 步），安静窗整帧 A/B 复核与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续削峰后执行，详见 [SESSION_2026-12-02_PERF_BATCH_O193_O197.md](iron_tide/docs/memory/SESSION_2026-12-02_PERF_BATCH_O193_O197.md) 与 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O197.md](iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O197.md)。

- 修复 **超时空军团兵（`CLEG`）与超时空多功能步兵车（`FV`+`CLEG`）抹除建筑、载具与步兵后缺少消失特效及音效问题**（[WARPAWAY.png](iron_tide/assets/ra2/fx/WARPAWAY.png)、[WARPAWAY.json](iron_tide/assets/ra2/fx/WARPAWAY.json)、[sound_specs.json](iron_tide/data/ra2/sound_specs.json)、[sfx_index.json](iron_tide/data/ra2/sfx_index.json)、[chrono_miner_fx.gd](iron_tide/scripts/world/chrono_miner_fx.gd)、[allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd)、[combat_media_warmup.gd](iron_tide/scripts/world/combat_media_warmup.gd)、[temporal_warpaway_fx_regression.gd](iron_tide/tests/temporal_warpaway_fx_regression.gd)）：
  - **补齐原版 `WARPAWAY` 动画与 `ChronoLegionKill` 音效**：从正版零售《红色警戒2：尤里的复仇》`ra2.mix > conquer.mix` 提取原版 `[General] WarpAway=WARPAWAY`（`warpaway.shp`，`124×90`、23 帧、`ANIM.PAL`、按尤复速度 4 实机节奏 `10 fps` ≈ `2.30s` 对齐 `ichrkill.wav` `2.22s`），并在 `sound_specs.json` 与 `sfx_index.json` 补齐 `[WARPAWAY] Report=ChronoLegionKill`（`ichrkill.wav`）登记；同步接入 `CombatMediaWarmup` 对 `Temporal=yes` 武器预热贴图与音效，避免首次抹除冷加载卡顿。
  - **接入抹除完成触发、体型适配与迷雾/暂停守卫**：在 `ChronoMinerFx` 新增 `spawn_warp_away()`（`DepthLayers.FX + 1`、`alpha=0.85`、暂停停帧、结算后可继续播完最后一击、严格受玩家视野迷雾门控且迷雾外不播音效）；在 `AlliedAbilities.channel()` 确认目标真正因超时空抹除死亡（`target._dead`）后触发，自动按建筑地基占地（`1.0×~1.6×`）与载具半径（`1.0×~1.35×`）适配尺寸、保留空中单位高度偏移、与 `time_fracture` 武器皮肤钟印共存，且绝不污染常规爆炸 `yr_death_effects`/弹坑，卖建筑或脚本清理不误触。
  - **验证范围**：Godot 4.7.2 无头 `--import` 生成 `WARPAWAY.png.import`，隔离存档无头实测通过新增专项 `temporal_warpaway_fx_regression.tscn` **62 / 62**（`ra2`/`iron_tide` 双模式覆盖战车/重坦/小型与大型建筑/步兵/超时空 IFV/中断不误播/迷雾隐藏消音/暂停与终局播放/`time_fracture` 共存/卖建筑不误触）、`building_destruction_fx_regression.tscn` **27 / 27** 与 `chrono_bookmark_regression.tscn` **114 / 114**（均 0 失败、0 报错）；有头实机战场上电弧亮度观感与声卡实听待试玩确认，详见 [SESSION_2026-12-02_TEMPORAL_WARPAWAY_FX.md](iron_tide/docs/memory/SESSION_2026-12-02_TEMPORAL_WARPAWAY_FX.md)。

- 新增 **《命令与征服4：泰伯利亚黄昏》GDI（C&C4）遭遇战试玩阵营首版原型（含开局三系爬行者选择与轨道空降、EA 原版动画状态机过渡混合、全套骨骼动画/履带车辙、原版 `Laser.fx` 激光与原生飞行弹道特效、124 条原版语音音效）**（[cnc4_gdi.json](iron_tide/data/cnc4_gdi.json)、[cnc4_object_gdi.gdshader](iron_tide/shaders/cnc4_object_gdi.gdshader)、[cnc4_laser.gdshader](iron_tide/shaders/cnc4_laser.gdshader)、[cnc4_fx_additive.gdshader](iron_tide/shaders/cnc4_fx_additive.gdshader)、[cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd)、[cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd)、[cnc4_crawler_selector.gd](iron_tide/scripts/ui/cnc4_crawler_selector.gd)、[ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[vehicle_tracks.gd](iron_tide/scripts/world/vehicle_tracks.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[construction_repack.gd](iron_tide/scripts/world/construction_repack.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[battle_screen.gd](iron_tide/scripts/screens/battle_screen.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[game_data.gd](iron_tide/scripts/autoload/game_data.gd)、[lobby_preferences.gd](iron_tide/scripts/ui/lobby_preferences.gd)、[battle_request.gd](iron_tide/scripts/autoload/battle_request.gd)、[skirmish_houses.gd](iron_tide/scripts/rules/skirmish_houses.gd)、[house_ai.gd](iron_tide/scripts/world/house_ai.gd)、[skirmish_ai.gd](iron_tide/scripts/world/skirmish_ai.gd)、[factions.json](iron_tide/data/factions.json)、[production_clock.gd](iron_tide/scripts/ui/production_clock.gd)、[cnc4_gdi_skirmish_regression.gd](iron_tide/tests/cnc4_gdi_skirmish_regression.gd)）：
  - **C&C4 开局三系爬行者职业选择、轨道空降、战地维修光环与三系产线隔离**：在遭遇战大厅新增我方/电脑可选国家 **「GDI (C&C4)」**（标志金色 `#f0b429`）；有头真人开局在顶层弹出全息风 [cnc4_crawler_selector.gd](iron_tide/scripts/ui/cnc4_crawler_selector.gd) 职业选择面板（支持鼠标点击与快捷键 `[1]`/`[2]`/`[3]`，待选期间自动暂停并免误判败北），对照 EA 官方 `Xml/GDI/Crawlers/` 1:1 复刻三职业体系并直提全部展开/移动双形态 3D 模型、18 张新贴图（全量开启 Mipmap）、图标与专属语音，选中后触发轨道光柱与落地冲击波空降部署：
    - **进攻爬行者（Offense · `GDICrawlerB`：`C4GDI_CRAWLER` ↔ `C4GDI_MCV`）**：3000 HP、+250 供电、每 2s +120 补给，**独享泰坦 Mk.II 激光机甲产线**，附赠 2 名区域装甲兵；
    - **防御爬行者（Defense · `GDICrawlerA`：`C4GDI_CRAWLER_DEF` ↔ `C4GDI_MCV_DEF`）**：3600 HP 重甲堡垒、防空/反甲自卫重炮、**250px 范围战地维修光环（+20 HP/s）**、**独享守护者火炮与导弹防御塔建造权限**，附赠 1 座守护者火炮 + 1 名区域装甲兵；
    - **支援爬行者（Support · `GDICrawlerC`：`C4GDI_CRAWLER_SUP` ↔ `C4GDI_MCV_SUP`）**：2600 HP、双联激光自卫、**320px 强力范围战地维修光环（+34 HP/s）**、**独享奥卡突击战机产线**，按 `J` 收起化身 **空中悬浮飞行母舰（`is_air: true`）** 跨海越障且飞行中仍保持 260px 维修光环并可任意陆地直接降落展开；
    - 区域装甲兵与猎手坦克作为三系基础通用单位由三座爬行者共享生产（`C4GDI_ANY_CRAWLER`），电脑 GDI AI 按席位自动轮选进攻/防御/支援三系且零污染现有盟/苏/尤里建造栏。
  - **修复激光武器隐形、重构原生 C&C4 飞行弹道与对照 EA 官方 XML 完善动画状态机过渡/骨骼混合**：
    - 定位并根治 `Cnc4LaserNode._draw()` 调用 `draw_polygon` 漏传第 4 参数 `_tex1` 导致 Godot 4 丢弃顶点 UV（`UV=(0,0)` 使 `Laser.fx` `end_fade` 恒 0 隐形）以及 `Cnc4FxLayer` 缺少 `Iso.begin(self)` 直立投影补偿的根因；随后对照 EA 官方 `Shaders/Laser.fx` 原始 HLSL、`GDICannonProjectiles.xml`、`GDIAircraftAProps.xml`、`GDIStructureDProps.xml` 与 `GDIMissileMedium_TrailThin.xml` 从 `StaticStream.big` 增提 **11 张原版子弹/拖尾/副激光贴图**（共 **31 / 31 张原版 FX 贴图**，含 `FXGDICannon`/`FXGDICannon_Veteran`/`FXGDICannonFlash_5x5`/`FXMissileStreak`/`FXRailDistort02`/`FXGDILaser_Veteran_Secondary`/`FXTracerGDI*`）：严格 1:1 复刻 `Laser.fx` 纯 `texture1 * texture2` 乘法（主层 `FXGDILaser × FXEnergyBeam` + 副层 `FXGDILaser_Secondary × FXRailDistort02`）还原深电钴蓝外晕与锐利白核，并彻底淘汰 [projectile.gd](iron_tide/scripts/units/projectile.gd) / [cnc4_gdi_fx.gd](iron_tide/scripts/units/cnc4_gdi_fx.gd) 中全部手写 `draw_line` 程序化弹丸——区域装甲兵/猎手/守护者/爬行者全员改用原版电钴蓝 `FXGDICannon`（精英切 `FXGDICannon_Veteran`）贴图弹丸，奥卡与导弹塔改用原版 `FXMissileStreak` GDI 冰蓝导弹拖尾 + 飞行中周期飘散 `FXSmoke4x` 尾烟。
    - 逐份核对 EA 官方 `Xml/GDI/` 12 份单位/建筑 XML 源码，为 [ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd) 与 [cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd) 补齐 **SAGE `AnimationBlendTime` 跨状态骨骼姿态平滑混合器** 与完整 `TransitionState` 衔接：选中/取消选中步兵与泰坦改播原版 **`BATA` / `ABTA`** 过渡动画（彻底消除鼠标点击瞬间硬跳姿势），补齐 `AIFA`/`BIFA` 待机动作轮播、奥卡战机 **`ACLA` 加速前倾 / `DCLA` 减速抬头** 与 `ATKA` 单次播放钳制；修复猎手坦克（`TIRE01..08`）与防御移动爬行者（`TIREL/TIRER01..04`）误绕 `+X` 车头轴侧翻滚转的缺陷，改为按真实地面位移绕局部左右车轴 `+Z`（`Vector3.BACK` / `parent_rot.inverse() * Vector3.BACK`）顺向前滚并接入猎手前轮转向偏航；补齐三系爬行者完整 **EA 双阶段展开/收起变形**（展开先播车辆 `DPLY` 趴下/悬浮母舰着陆再无缝接建筑 `UT1` 展墙升塔，收起先倒放 `UT1` 折叠再无缝接车辆 `DPLY` 倒放撑起/起飞）及 **三段机库大门周期**（生产进度 ≥ 72% 提前播 `BLDA` 开门 → 单位出厂保持 `UT1_DOPN` 全开 → 倒放 `BLDA` 关门回 `IDLA`）。
  - **严查 EA 原版 12 份 XML 骨骼与建造动画、修复 W3D 骨骼局部平移空间并全面落地 RA3 同款原生 3D 特效架构（3D 物理残骸碎片 + 3D 飞行导弹 + 3D 蓄力/受损火光 + 建造地下裁切）**：
    - **W3D 骨骼局部平移空间与炮塔/后坐修复**：按 W3D `HTreeClass` 与 `ra3_hero_infantry_model.gd` 铁律修复 [cnc4_building_model.gd](iron_tide/scripts/buildings/cnc4_building_model.gd) 与 [ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd) 漏乘 `rests[b].basis` 的底层缺陷（根治三系爬行者 32 根旋转 Rest 骨骼平移错位 30~125 单位及部件掉入地下）；补齐支援悬浮母舰底炮塔 `T2_TURRET02`（含 EA `TurretArtAngle="180d"` 修正）、`T3_CANNONBULK` 与防御爬行者 `CANNON01..04` 沿局部退膛轴后坐。
    - **建造/展开地下裁切与 EA 机库大门/全套 20 段遗漏动画补齐**：在 [cnc4_object_gdi.gdshader](iron_tide/shaders/cnc4_object_gdi.gdshader) 新增 `ground_clip_y` 建造/展开期地下平面裁切，杜绝守护者（`Z=-79`）、导弹塔（`Z=-57`）与三系爬行者围墙（`Z=-40.6`）升起时地底穿模，建造/展开时长精确对齐 EA `UnpackTime`（守护者 `1.5s`、导弹塔 `1.0s`、爬行者 `DPLY+UT1` `2.0s`/`1.5s`）并支持慢建进度映射；按 EA 门骨曲线取消阶段 3 倒放 `BLDA`（消除门叶反向抽搐与炮塔跳位），改为 `T1_BLDA` 开门 → `UT1_DOPN` 保持全开 → `0.45s` 平滑混合回 `IDLA`；补提并接入全部 20 段遗漏原版动画（泰坦出厂 `BLDA` / 重伤跛脚 `RUND` / 两段取消选中 `DSEL`/`DSELB`→`ABTA` / `RUNB`/`RUNC` / `AIDB`/`AIFB`/`AIFC`/`BIFB` / `BATB` / `EMPA`、进攻爬行者重伤 `MOVD`、奥卡 `ATKA`/`AIDD`/`MOVD`/`TKFA`/`LNDA`、步兵 `AIFB`/`BIFB`）及猎手原版受损贴图 **`GUVehicleV_D.png`**，并按 EA XML `Distance` 同步移动动画步速杜绝滑步。
    - **对标 RA3 原生 3D 特效架构（`Cnc4Wreck3D` + `Cnc4Projectile3D` + 3D `hull` 内置光照/蓄力球）**：新增 [extract_gdi_3d_fx.mjs](tools/cnc4/extract_gdi_3d_fx.mjs) 从 `StaticStream.big` 直提并按主骨骼拆分 4 套原生 3D 物理残骸（`GUX_CRAWLERB_COL` 11 块、`GDIDEBRISLARGE_COL` 16 块、`GDIDEBRISMEDIUM_COL` 10 块、`GDIDEBRISSMALL_COL` 8 块）与 2 套原生 3D 导弹（`GDIROCKETMEDIUM` / `_VETERAN`）；新建 [cnc4_wreck_3d.gd](iron_tide/scripts/units/cnc4_wreck_3d.gd)（独立 3D `SubViewport` 真 3D 抛物线炸飞/三轴翻滚/弹跳/焦黑沉地）与 [cnc4_projectile_3d.gd](iron_tide/scripts/units/cnc4_projectile_3d.gd)（奥卡与导弹塔原生 3D 导弹弹体 + 3D `OmniLight3D`）；在 3D `hull` 内部挂载摇曳橙红 3D 受损火光 `OmniLight3D` 与泰坦炮口 3D 蓄力发光能量球 + 3D 蓝光，配合 8 段 `DIEA/DIEB/DIEC` 骨骼死亡、7 份 `*_DMG`/`_D` 破损贴图与空军螺旋坠毁/建筑殉爆形成完整 3D 表现。
  - **原版着色器、全量 Mipmap 超采样与 124 条原版语音音效**：全部 12 对象及 3D 残骸/导弹共 62 张 3D 贴图启用 `mipmaps/generate=true`、`512~1024` 2× 动态超采样、`MSAA_4X` 与真实 3D 自阴影；严格按 `CNC4_Object_GDI.fx` + `Objects.fxh` 渲染 3 层模型贴图 + `GDI_ENV_cube.dds` + `GDI_Scroll.png`；贯通 124 条原版语音/武器/变形/开门音效与 31 张原版 FX 贴图。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 报错；隔离存档无头实测通过扩充版 `cnc4_gdi_skirmish_regression.tscn` **382 / 382（`errors=0`, `EXIT=0`）**（覆盖全部 12 对象模型/全套 20 段新增与 8 段死亡动画剪辑/7 份原版破损贴图/6 套原生 3D 残骸与导弹模型/124 条 WAV/19 项核心原版 FX 贴图、三系产线与防御塔权限隔离、维修光环、悬浮母舰收放、战争迷雾激光与盟军防御栏零污染）；在 RTX 5060 Ti 私有隔离桌面完成开局三系选择面板、原版 3D 导弹/激光实拍（`gdi_combat_fx_anim.png`）、W3D 平移修复后车轮/开门/双阶段展开验收（`gdi_wheels_door_deploy.png`）及建造地下裁切+受损 `*_DMG`/`GUVehicleV_D`+3D 火光+泰坦 `DIEA`+3D 物理残骸碎片（`WRECKS_3D=1`）实机目检（`gdi_damage_death_fx.png`，`godot.log` **0 ERROR / 0 WARNING**），长局实战平衡、其余 T1/T2/T3 单位扩充及声卡实听音量平衡待试玩确认，详见 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](iron_tide/docs/memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。

- 完成 **战场主干热点性能优化第三十四批（`O188–O192`，开启 Auto W 口径）**（[combat_media_warmup.gd](iron_tide/scripts/world/combat_media_warmup.gd)、[yr_death_combat.gd](iron_tide/scripts/core/yr_death_combat.gd)、[yr_death_fx.gd](iron_tide/scripts/core/yr_death_fx.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[bridge_damage.gd](iron_tide/scripts/world/bridge_damage.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[battle_neighborhood.gd](iron_tide/scripts/world/battle_neighborhood.gd)、[skirmish_economy.gd](iron_tide/scripts/world/skirmish_economy.gd)、[economy_cycle.gd](iron_tide/scripts/world/economy_cycle.gd)）：
  - **5 项同源 0 差异实机 ABBA 验证合入（并严格判退还原 1 项负收益方案）**：
    - **O188（战斗中冷加载大尖刺清零）**：`CombatMediaWarmup` 加载期补齐建筑全部动画层/受损层、载具炮塔影子（`<turret>_shd`）、`SCHP` 部署变体、`ZBOMB`/`SUBT` 弹体、受损火焰/传送 FX、`Ra2Sfx.voice_id` 覆盖表死亡/部署语音、基洛夫坠毁/着地音、生产队列单位及玩家阵营高频战斗 EVA 预热；满编 18s 战斗首次冷加载 `RA2Art._load` `9 → 0`（**−100%**）、`RA2Art.fx` `4 → 0`（**−100%**）、`Ra2Sfx` `28 → 3`（**−89.3%**），两者彻底移出 Top 15 Spikes 与 Top 20 Self。
    - **O189（死亡爆炸/死亡特效/弹道碎片削峰）**：`yr_death_combat.apply_blast` 改用 `BattleNeighborhood.nearby()` 替代全图 `units.duplicate() + buildings.duplicate()` 645 节点拷贝扫描并严格保序（ABBA **−94.36%**，`2,286.5 → 129.0 us/c`，0 差异、0 顺序差异）；`yr_death_fx.play` 静态缓存纹理与帧序；`Projectile` 门控 `_spawn_splinters` 并将碎片选敌迁至 `nearby_opponents`；`BridgeDamage.blast` 补齐迁移快退与桥跨 AABB 排斥。
    - **O190（`BattleHUD` 去建筑就绪全量重建与皮肤级联收口）**：`_prod_signature()` 移除 `struct_ready`/`sjob.id` 改由 `_update_production_live()` 原地差分同步 `btn.modulate` 与提示文案（ABBA **−82.83%**，`13,634.7 → 2,341.4 us/c`，0 差异，皮肤级联 `1,080 → 6` **−99.44%**）；`_refresh_top()` 为 `power_label` 颜色及顶部文案补齐差分守卫（顶部刷新皮肤入队 `0`）；`_watch_skin` 首行前置 `is Control` 快退。
    - **O191（战争迷雾视野边界缓存与开火覆盖友方网格）**：`Building.combat_sight_rect()` 缓存静态地基投影与状态签名（ABBA **−62.63%**，0 差异）；`FogOfWar._building_sight_indices()` 缓存视角投影矩阵；`BattleNeighborhood` 新增 `nearby_allies()` 直扫单盟 `64×64` 扁平网格，`FogOfWar._scout_covers_firing()` 接入友方网格与距离平方前置排斥（ABBA **−47.23%**，0 差异）。同期 `rebuild()` 内联 `_is_plain_aa_vision` 因 ABBA `+2.88%`（仅 5.3% 命中）严格判退还原。
    - **O192（AI 矿厂选址三角不等式剪枝与矿车卸矿通道优化）**：`SkirmishEconomy.known_ore()` 去匿名闭包改直查 `explored_cells`（ABBA **−37.05%**）；`placement()` 引入建筑级矿距/敌距三角不等式剪枝与拥挤度距离平方前置（ABBA **−15.16%**，单次省 `2.14 ms`）；`EconomyCycle._static_sites_clear()` 预计算 8 方向表 + AABB/平方距排斥（ABBA **−37.59%**），`unload_seconds()`/`normalize_unload()` 缓存早退。
  - **验证范围与 3 场 30s 开启 Auto W 串行满编压测对账**：临时探针 `TMP_REMAINING=0`；18 套官方标准无头回归 100% 全绿（原 16 套 **70,357 / 70,357** + `ai_dispatch` **29 / 29** + `expansion_dispatch` `EC=0`），3 套专项回归全绿（`bridge_art` **168 / 168**、`bridge_damage` **76 / 76**、`building_animation` **704 / 704**）；11 个生产同步脚本无头加载 `battle.tscn` `PROD_LOAD EC=0 ERR_COUNT=0`。同宿主机负载窗（`otherCPU` A 组 `31%–35%` vs B 组 `28%–33%`，全部 0 报错、`auto_w_disabled=False`）实测对照：Native 1.5× **`9.59 → 12.27 FPS`（+27.9%，P95 `150.09 → 111.41 ms`、`gp_self/st` `72.782 → 57.451 ms/st` −21.1%、`362` 步 / `72.31s`）**，实战确证 `RA2Art._load` `in/st −90.8%`、`Ra2Sfx._cached_stream` `−88.9%`、`_stream_eva` `−99.6%`、`yr_death_combat.apply_blast` `−89.7%`、`yr_vehicle_debris.advance` `−87.2%`、`yr_death_fx.play` `−76.1%`、`Projectile._spawn_splinters` `−95.0%`、`HUD._apply_pending_skins` 调用 `52 → 17`（`in/st −44.7%`）、`Building.combat_sight_rect` `−51.0%`、`FogOfWar._scout_covers_firing` `−60.2%`、`SkirmishEconomy.known_ore` `−42.4%`、`_nearest_distance` 调用按步 `−54.2%`、`EconomyCycle.normalize_unload` `−46.1%`；Release 无头 1.5× `21.15 → 22.02 FPS`（P95 `77.77 → 72.02 ms`、Max `126.8 → 109.6 ms`、`450` 步）、Release 无头 1.0× `26.31 → 28.45 FPS`（P95 `65.62 → 62.98 ms`、Max **`181.3 → 121.6 ms` −32.9%**、`450` 步）；安静窗整帧复核与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续削峰后执行，详见 [SESSION_2026-12-02_PERF_BATCH_O188_O192.md](iron_tide/docs/memory/SESSION_2026-12-02_PERF_BATCH_O188_O192.md) 与 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O192.md](iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O192.md)。

- 升级 **铁幕判定范围与全模式（RTS / 战区指挥 SLG / 3D 英雄列传 TPS）铁幕受击偏折特效**（[soviet_specials.gd](iron_tide/scripts/units/soviet_specials.gd)、[ra2_fx.gd](iron_tide/scripts/core/ra2_fx.gd)、[effects.gd](iron_tide/scripts/core/effects.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[strategic_fx_regression.gd](iron_tide/tests/strategic_fx_regression.gd)、[superweapon_sidebar_regression.gd](iron_tide/tests/superweapon_sidebar_regression.gd)、[warzone_v4_grand_war_regression.gd](iron_tide/tests/warzone_v4_grand_war_regression.gd)）：
  - **扩大铁幕判定范围并计入载具碰撞半径**：`SovietSpecials.IRON_RADIUS` 由 `1.4 × CELL`（`77 px`）扩大至 **`3.0 × CELL`（`165 px`）**，判定单位时同步减去 `target.radius` 消除擦边漏罩；同步放大施放爆发 `IRONBLST`（`1.6×` 叠加发光）并在 `battle.gd` 超武预览圈补齐内环脉冲与中心准星。
  - **升级 RTS 铁幕受击偏折特效**：`Ra2Fx` 新增 `follow_actor` 跟随移动目标，`Effects` 新增叠加发光双层赤红偏折波纹 `IronDeflectRing`（含 6 道辐射电弧棘刺）；`SovietSpecials.deflect_hit()` 改为按目标体型自适应缩放 `IRONFX`（`1.35× ~ 2.85×`）+ 叠加发光赤红配色 + 跟随车体移动 + 同步爆闪/波纹/火星，并在持续集火期间每 `180 ms` 补放偏折脉冲与火星。
  - **战区指挥 SLG 与 3D TPS 统一接入**：`battle_runtime.gd` 将战区「铁幕护盾」由 `convoy_invulnerable` 切换为真实 `iron_left = 15.0` 铁幕护盾（带黑红脉冲、开局 `IRONBLST` 降临及完整 `IRONFX`/`IronCurtainDeflect` 受击反馈）；`chronicles_tps` 新增 3D `spawn_iron_deflect_fx()` 与 `boss_shield_dome` 受击高亮震荡，全武器命中护盾/无敌 Boss 及玩家护盾吸伤统一触发 3D 偏折波纹与序列帧。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `strategic_fx_regression.tscn` **140 / 140**、`superweapon_sidebar_regression.tscn` **138 / 138** 与 `chronicles_tps_regression.tscn` **275 / 275**（均 0 失败，exit=0）；`warzone_v4_grand_war_regression.tscn` 前 27 项战略与 RTS 实战断言（含开局 34 个前排铁幕单位与受击无伤触发 `IRONFX`）全通（末尾旧 V4 UI 节点用例属既有 V9 迁移差异）；有头实机偏折亮度与观感待试玩确认，详见 [SESSION_2026-12-02_IRON_CURTAIN_RADIUS_AND_DEFLECT_FX.md](iron_tide/docs/memory/SESSION_2026-12-02_IRON_CURTAIN_RADIUS_AND_DEFLECT_FX.md)。

- 修复 **潜艇浮出水面后地面单位、防御建筑与驻军无法攻击问题**（[naval_contact.gd](iron_tide/scripts/units/naval_contact.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[civilian_orders.gd](iron_tide/scripts/units/civilian_orders.gd)、[head_games_weapons.gd](iron_tide/scripts/units/head_games_weapons.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[asw_regression.gd](iron_tide/tests/asw_regression.gd)、[tank_hero_regression.gd](iron_tide/tests/tank_hero_regression.gd)、[full_frame_regression.gd](iron_tide/tests/full_frame_regression.gd)）：
  - **按潜航态而非水下类型判定攻击合法性**：对齐原版《红色警戒2：尤里的复仇》`NavalTargeting` 规则，`NavalContact.weapon_allows()` 对 `NavalTargeting=0`（普通地面坦克/步兵/炮兵、普通水面舰船与空军）在潜艇/海豚/乌贼**浮出水面（具有 `dive_remaining`）**时放行攻击、重新下潜后恢复拦截；`NavalTargeting=6`（`NavalNone`，如军犬/恐怖机器人/神盾/混沌无人机）无论潜艇是否浮出均维持禁止；驱逐舰（`DEST`/`CDEST`）与反潜机（`ASW`）原有反潜分派不变，坦克英雄对潜航潜艇的射程内反潜能力保持不变。同步将防御建筑 `Building._valid_weapon_target()`、驻军建筑 `CivilianOrders` 及心灵控制塔 `HeadGamesWeapons` 由按 `_is_underwater_type` 拦截改为按潜航态（`submerged`）拦截，并补齐雷鸣潜艇（`BSUB`）发射鱼雷与受击时的浮出水面调用。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `asw_regression.tscn` **110 / 110**（含新增 `ra2`/`iron_tide` 双模式潜航拦截、浮出后地面坦克/大兵/防御塔/驻军锁定及实射命中保浮、`NavalNone` 军犬仍拒绝、重新下潜恢复不可攻击及雷鸣潜艇受击浮出用例）、`tank_hero_regression.tscn` **79 / 79**、`full_frame_regression.tscn` **74 / 74**、`soviet_naval_regression.tscn` **112 / 112**、`sonic_regression.tscn` **486 / 486** 与 `yuri_skirmish.tscn`（全部 `EXIT=0`、0 失败）；有头实机手操观感待试玩确认，详见 [SESSION_2026-12-02_SURFACED_SUBMARINE_GROUND_ATTACK_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_SURFACED_SUBMARINE_GROUND_ATTACK_FIX.md)。

- 修复 **核弹发射井（`NAMISL`）发射核弹没有音效问题**（[ra2_sfx.gd](iron_tide/scripts/core/ra2_sfx.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[game_data.gd](iron_tide/scripts/autoload/game_data.gd)、[yr_strategic_fx.json](iron_tide/data/yr_strategic_fx.json)、[head_games_audio.json](iron_tide/data/ra2/head_games_audio.json)、[nuke_launch_audio_regression.gd](iron_tide/tests/nuke_launch_audio_regression.gd)）：
  - **支持原版 `Type=global` 全图音效无距离衰减**：`Ra2Sfx._resolved_spec()` 与 `_play_sound()` 正式解析 `sound.ini` 规格中的 `"global"` 标记，使所有全局战略音效（`NukeLaunch`、`NukeSiren`、`NukeIntro`、`NukeExplosion`、`IronCurtainBlast`、`WeatherIntro`/`WeatherStrike`、`ChronosphereMove` 等）在带世界坐标调用时不再落入 `AudioStreamPlayer2D`（`550 px` 上限）被远距静音，同时保持普通局部武器 2D 衰减不变；在 `yr_strategic_fx.json`、`head_games_audio.json` 补齐原版 `"type": "global"` 与 `NukeSiren`（`snuksire.wav`）规格，并在 `GameData._load_ra2_sfx()` 同步加载战略音效防止重载丢失。
  - **补齐核弹发射警报、点火回退与我方/友方 EVA 播报**：`building.gd:fire_superweapon()` 发射核弹时确保全图播放一次 `NukeLaunch`（发射井可见经 `NUKETO` 触发、不可见回退直播不双播）与 `NukeSiren` 警报声，并为我方/友方发射核弹补齐 `EVA_NuclearMissileLaunched` 语音、战报提示与目标雷达脉冲。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增混音器 PCM 专项 `nuke_launch_audio_regression.tscn` **54 / 54**（验证远距发射 `snuklaun.wav`、`snuksire.wav`、`EVA_NuclearMissileLaunched` 及远距落地 `snukintr.wav`/`snukexpl.wav` 真实混音器波形输出）、`audio_lifecycle_regression.tscn` **78 / 78**、`strategic_fx_regression.tscn` **134 / 134**、`superweapon_alert_regression.tscn` **196 / 196** 与 `superweapon_visibility_regression.tscn` **234 / 234**（合计 **696 / 696 全绿，0 失败，0 报错**）；有头声卡实听音量平衡待试玩确认，详见 [SESSION_2026-12-02_NUKE_LAUNCH_AUDIO_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_NUKE_LAUNCH_AUDIO_FIX.md)。

- 修复 **车队双雄英雄「老秤」（武装采矿车 `HARV`）与「引片」（多功能步兵车 `FV`）出场/晋升时未获得满级三星精英军衔（仍为 `Lv.1 · 新兵`）问题**（[convoy_heroes.gd](iron_tide/scripts/units/convoy_heroes.gd)、[convoy_hero_regression.gd](iron_tide/tests/convoy_hero_regression.gd)）：
  - **补齐 `Convoy.promote()` 初始满级精英授衔**：全军其余 13 位英雄（`academy.gd`、`hollywood_heroes.gd`、`peregrine.gd`、`leizhu.gd`、`tungsten_hero.gd`、`sparkcore_hero.gd`）在晋升时均调用 `_grant_veteran(cap, false)` 授予 RA2 满级 `veteran_level = 2`（`Lv.3 · 精英` / 三星徽章及精英武器/属性），唯独 `convoy_heroes.gd:promote()` 漏调该接口导致「老秤」和「引片」在遭遇战、肉鸽远征及战区指挥中出场均为 `Lv.1 · 新兵`；现已在生命/攻击训练倍率结算前补齐 `u._grant_veteran(int(GameData.ra2_veteran_rules().get("cap", 2)), false)`（同时保留 `FV` 受伤后上车晋升时的血量比例），使老秤出场即为三星精英并启用精英主炮 `20mmRapidE`、引片晋升即为三星精英并按乘员自动切换精英武器。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `hero_miner_attack.tscn` **7 / 7（0 失败，退出码 0）**，并在 `convoy_hero_regression.tscn` 新增两条三星精英与精英武器断言全部通过（主体 **177 / 177 全通**；末尾 15 项失败来自共用基类 `commando_hero_regression.gd:expedition_case` 面向突击兵 `TANY`/`BORIS` 的既有差异，与本次修改无关）；有头实机三星徽章显示与弹道观感待试玩确认，详见 [SESSION_2026-12-02_CONVOY_HERO_ELITE_RANK_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_CONVOY_HERO_ELITE_RANK_FIX.md)。

- 升级 **单机 SLG《铁潮：战区指挥》肉鸽化玩法：取消战区自动白送英雄，改为大世界地图事件招募英雄，并新增 10 种地图事件牌与 16 张大世界/RTS 双端实时生效的战术 Buff 牌**（[academy.gd](iron_tide/scripts/rules/academy.gd)、[hero_reinforcements.gd](iron_tide/scripts/rules/hero_reinforcements.gd)、[pair6_reinforcements.gd](iron_tide/scripts/rules/pair6_reinforcements.gd)、[grand_cards.gd](iron_tide/scripts/warzone/grand_cards.gd)、[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **彻底取消 SLG 自动送英雄并改为大世界地图事件招募**：`Academy.eligible()`、`hero_reinforcements.gd` 与 `pair6_reinforcements.gd` 统一排除 `world.grand_sector_mode`（零影响普通遭遇战/肉鸽/战役），杜绝在 SLG 战区内建厂/造兵时自动白刷或晋升英雄；在 108 格大世界确定性铺设 6 处本阵营传奇英雄招募事件（盟军北辰/守望者/引片/谭雅/游隼/钨锋；苏军铁脊/炉火/老秤/鲍里斯/雷铸/燃芯），招募后带 `hero` 标记编入编队，进入任意战区由 `grand_sector_runtime.gd` 经 `Academy.promote(..., force_grand_hero=true)` 显式激活完整英雄皮肤/技能/光环，退图无损保留随队转战全图（阵亡记入负伤名单可通过医疗事件救回）。
  - **新增 10 种地图事件牌与 16 张肉鸽战术 Buff 牌及卡组 UI**：全图另铺设 14 处「🃏 地图事件牌」（秘密军火库、英雄电台、黑市商队、敌后暗桩、野战特训、遗弃 MCV 等 2~3 选 1 抉择）与 14 处「✨ 战术 Buff 牌」（普通/稀有/史诗/传说 4 档共 16 张，覆盖 RTS 攻/血/速/射速/射程/纳米开场回满与 20% 护盾/老兵补兵/先手炮击削敌/英雄光环及大世界行动力/生产范围/分流上限/矿产/能量/闪电突袭加成），解放空投池同步接入 3 选 1 抽 Buff 牌；大地图已探索区与黑幕边缘标出卡牌角标，顶栏新增「🃏 卡组(Buff×N · ⭐M)」按钮与总览弹窗，新增英雄招募（带电影级头像）、3 选 1 Buff 牌与地图事件牌三套肉鸽风弹窗。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression.tscn` **92 / 92**（含新增第 20 组全链路实测：军校造满 50 次建战车厂自动刷出英雄=0、大世界事件招募北辰、翻事件牌与 3 选 1 Buff 牌、顶栏卡组总览，以及带招募英雄与 Buff 牌进图显式晋升+护盾/攻防实时生效+退图 100% 无损保留）、`warzone_v7_macro_regression.tscn` **34 / 34** 与 `warzone_enemy_marks_regression.tscn` **20 / 20**（均 0 失败、0 报错，退出码 0）；有头实机卡牌弹窗排版与长局平衡手感待试玩确认，详见 [SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md)。

- 修复 **单机 SLG《铁潮：战区指挥》中途退出（含在小世界战区内直接关闭游戏窗口 / 返回主菜单）未自动保存战区进度问题，并补齐战区内 30 秒定时静默自动保存与 `.bak` 备份兜底恢复**（[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[warzone_mid_exit_autosave_regression.gd](iron_tide/tests/warzone_mid_exit_autosave_regression.gd)）：
  - **中途退出先采战区快照再落盘**：`GrandWorldHost` 新增幂等落盘入口 `flush_autosave_on_exit()` 并接入 `NOTIFICATION_WM_CLOSE_REQUEST`、`_exit_tree()`（置于销毁热驻留池 `_clear_all_hot_sectors()` 之前）及顶栏/结算「返回主菜单」按钮；玩家在小世界战区内不按 `M` 直接关窗或退出时，自动先无损采集当前战区建筑、单位、血量、老兵/英雄、资金与敌情快照写入存档，并记住 `last_sector_id`/`last_army_id` 供下次重启直接续档聚焦；Esc 顶栏按钮同步改标「保存并返回大世界」。
  - **战区内 30 秒定时静默自动保存与 `.bak` 兜底**：`GrandWorldState` 新增 `sync_sector_live_snapshot()` 供战区内每 30 秒真实墙钟静默落盘（不递增 `battle_count`、不提前发空投，受 `disable_autosave` 与 `--campaign-test-no-autosave` 门控零影响性能压测）；强化 `save_state()` 原子覆盖回滚与 `load_state()` 主档缺失/损坏时自动从 `.bak` 兜底恢复。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增 `warzone_mid_exit_autosave_regression.tscn` **15 / 15（0 失败、0 报错、EXIT=0）**（覆盖战区内定时静默保存、直接关窗 `WM_CLOSE_REQUEST` + `_exit_tree()` 幂等落盘、重启续档 100% 还原新增 `GAWEAP`/2 辆 `SREF`/资金 `5678` 及 `.bak` 恢复）、`warzone_sector_hotkey_deploy_regression.tscn` **34 / 34（EXIT=0）** 与 `--headless --import`（`EXIT=0`）；有头窗口直接点 `×`/`Alt+F4` 关闭再重启续档体验待实机确认，详见 [SESSION_2026-12-02_SLG_MID_EXIT_AUTOSAVE_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_SLG_MID_EXIT_AUTOSAVE_FIX.md)。

- 修复 **单机 SLG《铁潮：战区指挥》热驻留战区恢复时清空 `BattleRequest.combat_context` 导致灰熊坦克（`MTNK`）天赋「掩护倒车」（E 槽倒退回血）等全军天赋、科技与技能卡等级丢失，以及中文输入法（IME）下大小世界 `Q`/`E`/`M` 等快捷键失灵问题**（[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[battle_hotkeys.gd](iron_tide/scripts/ui/battle_hotkeys.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[warzone_sector_hotkey_deploy_regression.gd](iron_tide/tests/warzone_sector_hotkey_deploy_regression.gd)）：
  - **热驻留战区完整保存并恢复 `BattleRequest.combat_context`**：`GrandSectorRuntime` 新增 `_saved_combat_context`，在战区初始化时捕获 `BattleRequest.freeze_combat_context()` 冻结的全量单位天赋（`unit_talents`）、已解锁科技（`technologies`）、技能卡等级倍率（`card_ranks` / `card_strength_overrides`）、英雄配置与列传加成；`hot_resume()` 移除原误清空的 `BattleRequest.combat_context = {}`，改为精准恢复本战区专属冻结上下文并同步刷新生产栏与选中技能栏，彻底修复进入热驻留小世界后灰熊坦克 E 槽「掩护倒车」（倒退回血）与恐怖机器人 Q 槽「自动跳宿」等全军天赋瞬间消失的问题。
  - **中文输入法（IME）物理键码安全回退**：`BattleHotkeys` 新增 `event_keycode()`（仅在 `event.keycode == KEY_NONE` 时回退 `event.physical_keycode`，不影响英文键位与自定义改键），并同步接入 `BattleHUD._input()`、`GrandWorldHost._input()` 与 `GrandSectorRuntime._input()`，解决开启中文输入法时按 `Q`/`W`/`E`/`M` 等快捷键无响应的问题。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `warzone_sector_hotkey_deploy_regression.tscn` **34 / 34（0 失败、0 SCRIPT ERROR）**（含多热驻留战区切换后灰熊坦克 E 槽「掩护倒车」实测触发倒退回血 `150.0 -> 156.2`、`DRON` Q 槽自动跳宿、`GGI` Q 固守/E 部署、`E1` 卧倒及模拟 IME `keycode=0` 键码全通）、`warzone_grand_world_regression.tscn` **84 / 84（EXIT=0）**、`native_talent_regression.tscn`（`EXIT=0`）与 `--headless --import`（0 报错）；`skill_hotkey_regression.tscn` 全部快捷键断言通过（另有 2 项无关既有抽卡池 UI 节点用例失败）；有头实机中文输入法手操体验待试玩确认，详见 [SESSION_2026-12-02_SLG_COMBAT_CONTEXT_TALENT_QE_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_SLG_COMBAT_CONTEXT_TALENT_QE_FIX.md)。

- 修复 **单机 SLG《铁潮：战区指挥》V9 战区 RTS 战场与小地图缺少战役同款红色目标标记点（导致找不到角落残余敌人）问题，并新增顶栏「🎯 残敌×N」一键定位按钮**（[battle.gd](iron_tide/scripts/world/battle.gd)、[campaign_objective_marks.gd](iron_tide/scripts/ui/campaign_objective_marks.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **补齐 V9 战区迷雾之上全敌红色菱形目标标记**：`battle.gd` 挂载 `CampaignObjectiveCanvas`（`layer=1`，位于世界与战争迷雾之上）的条件补齐 `GrandSectorRuntime.is_active()`，`campaign_objective_marks.gd` 补齐 `world.grand_sector_mode` 放行并按与 `GrandSectorRuntime._is_hostile_side()` 一致的敌对势力判定覆盖 1v1 与 2v2/3方/4方多人战区全部存活敌对建筑与单位；战场主画面与右侧小地图同步在迷雾之上显示战役同款 `Color.TOMATO` 红色菱形（残敌 ≤3 时常驻显示目标名称，击杀/摧毁即时移除、清零解放归零，热驻留挂起自动隐藏不透屏，普通遭遇战零影响）。
  - **顶栏新增「🎯 残敌×N」一键定位按钮**：`grand_sector_runtime.gd` 在 `GrandSectorTopBar` 新增 `GrandSectorLocateEnemyBtn`（仅存在存活残敌时显示，解放清零自动隐藏），点击轮询将镜头聚焦到残余敌方建筑/单位并在小地图触发雷达红环闪烁。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression.tscn` **84 / 84**（含 4 人多人战区 18 个红标覆盖 2 个敌对势力、小地图同步、一键定位、清敌归零隐藏与挂起不透屏断言）、`warzone_enemy_marks_regression.tscn` **20 / 20**（含普通遭遇战隔离验证）与 `warzone_v7_macro_regression.tscn` **34 / 34**（均 0 失败、0 报错，退出码 0）；有头实机战场与小地图红标及顶栏排版观感待试玩确认，详见 [SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md)。

- 升级 **单机 SLG《铁潮：战区指挥》选中分队悬浮 Unit 图标弹浮、外框四方位闪烁拉线提示与可自由拉长/拉短的实时战术拉线交互**（[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **选中分队弹性浮起 Unit 图标与外框四方位闪烁手柄**：任意入口选中作战编队后，在战区正上方以 `ease_out_back` 弹性上浮动画 + 全息底座投影光柱浮起大尺寸正版红警主力 Unit Cameo 卡片（含数量金标、简称、行动力光珠与双层闪烁外框，未选中分队维持紧凑小兵牌零重影）；外框北/南/西/东四方位同步周期闪烁并向外律动提示拉线方向箭头与边槽锚点（按邻接战区类型区分翠绿行军/红橙进攻/电青探索/暖金分流），支持直接按住悬浮卡片或任意启用方位箭头起手拉线。
  - **可自由拉长与拉短的实时战术拉线**：重构拖拽与分流瞄准拉线逻辑，线条从悬浮卡片面向光标的发光端口连续伸缩至实时光标（沿线按长度实时增减测距刻度光点并带方向箭头与旋转准星）；拖拽跨格时逐格延长路径并标出 `1/2/3` 步数节点，往回拖动自动逐格回退缩短路径，缩回悬浮卡片外框内平滑取消且松手不消耗行动力，拖超剩余行动力时超出末端自动切换为红橙闪烁警示虚线提示往回拉短。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression.tscn` **80 / 80**（含新增第 19 组断言验证悬浮 Unit 图标卡片、四方位闪烁手柄、连续拉长 1 格 `642px` → 2 格 `1183px` → 拉短回 1 格 `642px` → 缩回起点无损取消不扣 AP 及拉线松手成功出击）、`warzone_v7_macro_regression.tscn` **34 / 34** 与 `main_menu_ui_regression.tscn` **70 / 70**（合计 **184 / 184 全绿、0 失败、0 脚本/着色器报错，退出码 0**）；有头实机上浮弹动曲线、四方位闪烁节奏与拉线手感待试玩确认，详见 [SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md)。

- 修复 **机场战机（入侵者战机 `ORCA` / 黑鹰战机 `BEAG`）、舰载机（`HORNET` / `ASW`）与镭射幽浮（`DISK`）闲置时异常降落在野外马路/空地，以及战役中敌方 AI 机场战机执行完脚本后不自动返航回空指部问题**（[unit_flight.gd](iron_tide/scripts/units/unit_flight.gd)、[unit_logistics.gd](iron_tide/scripts/units/unit_logistics.gd)、[deja_vu_ai.gd](iron_tide/scripts/world/deja_vu_ai.gd)、[flight_motion_regression.gd](iron_tide/tests/flight_motion_regression.gd)、[peregrine_command_regression.gd](iron_tide/tests/peregrine_command_regression.gd)）：
  - **收紧野外自动着陆资格**：`unit_flight.gd` 在解析 `rules.ini` 的 `Landable=yes` 时，严格区分“可降落在停机坪/母舰甲板”与“允许在野外平地自主着陆”——排除 `AirportBound=yes`（`ORCA`/`BEAG`）与 `Spawned=yes` 舰载机（`HORNET`/`ASW`），并将 `DISK`（原版 `BalloonHover=yes`）设为 `balloon = true`（不修改 JSON 以保持全部旧存档 `content_hash()` 100% 兼容）；机场降落与甲板回收继续走 `tick_return()`，夜鹰直升机（`SHAD`）平地装卸与武装直升机（`SCHP`）部署落地不受影响。
  - **补全战役 AI 机场战机自动返航与无机场拉升兜底**：`unit_logistics.gd` 新增 `_campaign_ai_airfield_plane()`，使战役中敌方 AI 机场战机在结束移动且无有效攻击目标时自动 `request_return()` 飞回己方空指部停机坪（途中 `has_move_order` 不被打断）；`tick_return()` 在无可用机场时统一调用 `altitude(1.0, delta)` 拉升/保持巡航高度，杜绝低空或旧存档落地机滞留地面。`deja_vu_ai.gd` 为 `create_team` 刷出的 `AirportBound` 战机优先关联本房空指部，并在 `_order_hunt_player`/`_order_target_player_building` 中为有明确目标的机场战机补齐 `attack_ordered = true`。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测只读复现并验证玩家存档 `slot3.itsave`（苏军第 2 关《似曾相识》）——读档后原本趴在马路 `(6975.7, 7863.7)` 的两架敌方 `ORCA` 立即认领敌方空指部 `slot 0/1` 垂直升空并飞回停机坪精准停靠（`dist_to_pad = 0.0`）；14 项飞行器野外着陆与战役返航全矩阵无头实测 **14 / 14 全绿**（覆盖 `ORCA`/`BEAG`/`HORNET`/`ASW`/`DISK` 野外悬空、`SHAD` 正常落地、机场正常起降、失机场拉升与战役 AI 自动返航）；隔离工程无头通过 `logistics_regression` **206 / 206**、`airport_loss_regression` **28 / 28**、`airfield_order_regression` **50 / 50**、`aircraft_ammo_regression` **94 / 94**、`deja_vu --ai-matrix` **7 / 7**（81/81 规则全通），以及 `peregrine_command_regression` 中 `aircraft_movement` 全部断言通过（注：`peregrine_command_regression` 另存在 1 项与本次无关的既有远征用例失败；含 `RenderingServer.frame_post_draw` 的有头渲染测试 `flight_motion_regression`/`airport_docking_regression` 及实机画面观感待有头验收确认），详见 [SESSION_2026-12-02_AIRCRAFT_OPEN_GROUND_LANDING_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_AIRCRAFT_OPEN_GROUND_LANDING_FIX.md)。

- 完成 **全员 12 位英雄 RA3 级高清硬表面 PBR 与 256px AI 写实装备全面升级，并解锁军校全员 `960×432` 高清展示台**（[pbr_mesh_core.mjs](ra2pipe/pbr_mesh_core.mjs)、[convoy_pbr.mjs](ra2pipe/convoy_pbr.mjs)、[hero_tank_pbr.mjs](ra2pipe/hero_tank_pbr.mjs)、[tungsten_model.mjs](ra2pipe/tungsten_model.mjs)、[leizhu_model.mjs](ra2pipe/leizhu_model.mjs)、[peregrine_model.mjs](ra2pipe/peregrine_model.mjs)、[unit_showcase.gd](iron_tide/scripts/ui/unit_showcase.gd)、[tungsten_art.gd](iron_tide/scripts/units/tungsten_art.gd)、[tank_hero_skin.gd](iron_tide/scripts/units/tank_hero_skin.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[hero_armor.gd](iron_tide/scripts/units/hero_armor.gd)、[commando_skin.gd](iron_tide/scripts/units/commando_skin.gd)、[all_heroes_hd_visual_regression.gd](iron_tide/tests/all_heroes_hd_visual_regression.gd)）：
  - **共享写实军工实钢 PBR 核与军校高清展台**：升级 `pbr_mesh_core.mjs` 全面接入专属 AI 装甲纹理（重工苏式焊缝 `heavy_industrial_armor_tex.png` / 航电复合面板 `tactical_composite_armor_tex.png`）三平面 Albedo + 3 点高度梯度法线凹凸 + **写实军工冷轧实钢双相光照**（移除塑料感白色清漆与边缘白雾，改为哑光军用漆面与战损倒角露底裸钢高光分离、金属本色染色的高对比度户外天空/地平线/暗土 IBL、深沉阴影面与接地厚重 AO、增强缝隙 SSAO，同步收敛 `hero_pair6_pbr.gdshader` 扫光，并全量重烘北辰/铁脊/钨锋/雷铸/引片/老秤 6 辆英雄载具高清图集彻底消除塑料玩具感）+ 局部发光反照 `bounceLights` + ACES 色调映射 + SSAA 前直出无红边 `#57a8ff` 阵营蓝；`unit_showcase.gd` 将全部 12 位英雄的军校 `hero_gallery` 展示台 `SubViewport` 由 `430×172` 统一升级至 **`960×432`** 线性高清视口。
  - **全员 5 位步兵英雄统一升级 RA3 原版真 3D 骨骼 + 1024px 全身换衣 PBR + 真实实时自阴影与锐利立体明暗 + 手掌硬绑定武器（告别外挂积木、发平泛白与双枪脱节）**：重构 `ra3_hero_infantry.gdshader`（下调暗部 `occluded_light = 0.22` + 冷暖半球阴影 + 垂直高度 AO + 物理金属度门控锐利高光 + 背光零泛白 + ACES 色调映射）与 `ra3_hero_infantry_model.gd`（主光开启正交实时自阴影、支持精工多边形 `gear.json` 与 `local_bone_space` 手掌骨骼硬绑定），新建 `hero_gear_builder.py` / `hero_body_painter.py`（含骨骼三角形精确 UV 掩码防串色），并在 `sparkcore_art.gd` 全面上线 5 位 3D 步兵英雄——**谭雅 · 霓虹断线（`TANY`）**（`AUCommandoTech1_SKN` 剥离 140 个脱节根骨旧枪、左右手掌硬绑定青蓝/品红双色霓虹赛博双枪、1024px 哑光黑机能短夹克/紧身长裤/护膝/战靴、绯红短发、右眼冰青目镜与腰后三联 `00:30` C4）、**守望者 · 极夜哨兵（`E1`）**（`AUAntiInfantryInfantry_SKN` 彻底剥离散弹枪、实心长方大铁门 `SHIELD` 与遮脸警察面罩露出 3D 战伤硬汉脸对齐 `e1.png` 头像，骨骼掩码 1024px 重绘炭黑×钛白×香槟金外骨骼重甲与金边护膝，加装锋利斜切外骨骼肩甲飞翼、胸口发光冰青六边形反应堆、流线三格能量脊柱背甲、左眉单目镜、双肩全息棱镜翼盾、左臂半透明六边形蜂窝全息能量盾与右手掌硬绑定 MK-IV 双轨电磁脉冲重机枪，彻底告别维和换皮）、**燃芯（`TERROR`）**（彻底无披风且废弃易撞皮磁暴铁桶，改用健壮人形骨架 `JUAntiInfantryInfantry_SKN` 剥离 182 顶帝国武器，骨骼掩码 1024px 全身重绘为无披风重装机甲龙鳞甲片+焦铜护臂+熔橙缝光+红星熔橙护目镜防爆焊盔，硬绑定燃芯专属三联焦铜压力背囊、左臂弧形防爆推盾与右手定向爆破筒）、**炉火 · 炉前赤卫（`E2`）**（`SUAntiInfantryInfantry_SKN` 保留 327 顶精工 3D 锻铁胡桃木 `AK47`，1024px 毛绒坦克帽/大胡子/古铜铆钉胸肩甲，下半身重绘为 **复古炉火蒸汽朋克风焦褐铆钉皮围裙大衣 + 浮雕火芯铸铜齿轮 + 十字皮绳缝线 + 炽热炭火发光底边**，配双肩铸铁格栅熔炉喷口与火星）、**鲍里斯 · 赤浪假日（`BORIS`）**（`JUAntiInfantryInfantry_SKN` 新增专属 `skin_sss` 暖红次表面散射皮肤着色与双瓣海滩微汗柔光、彻底剔除皮肤钢板铆钉杂纹与左肩黑角，按实测 UV 精绘健康阳光古铜胸腹/背阔/双臂肌肉明暗、左胸战伤与银色兵牌狗牌项链，配红黑灰白金星沙滩短裤/战术凉鞋、赤红金星贝雷帽、紧凑野战电台、左腕米格全息屏与手掌硬绑定哑光黑红点突击步枪）。
  - **第六对新英雄钨锋升级**：将 **钨锋（`TNKD`，25,832/27,896 面）** 单帧由 `256×256` 升烘至 RA3 同级 **`384×384`（2× SSAA = `768×768`，`3072×3072` 图集，4.52 MB，像素密度 +125%）** 并动态对齐 3D 光环投影。
  - **车队双雄（原骨架精雕对标 RA3 `384×384` 2× SSAA）**：对照 `hero-convoy-duo.png` 精雕 **老秤 · 第九地磅（`HARV`，27,354 面，288 帧，24.27 MB）**（并在 `convoy_art.gd` 补齐 32 朝向精确 3D 等距投影的红星巨爪钳口动态熔岩流、热锭光柱与抛物线飞溅火星特效）与 **引片 · 雨幕放映师（`FV`，保留原 6 轮专属骨架精雕升级至 `20,896` 面，192 帧，5.56 MB）**——引片复刻长斜坡象牙白前鼻/三段潜望窗/双钢牵引环/四联格栅暖黄大灯、高耸后尾门区分前后、延伸包裹前鼻的全包蓝护翼与中后梯形轮眉加装炭黑胶条配合 `convoy_surface.gdshader` 彻底根除 1px 红边、后置古铜齿轮云台配巡航/展开双态 V 字尖翘蝶翼镜翼（深蓝/冰青/暖金分层天际折射）及 3 套精雕炮塔。
  - **雷铸 & 游隼（升级 RA3 级 `384×384` / `576×384` 2× SSAA 高清重烘 + 游隼原骨架电影级精修）**：**雷铸 · 铜冕雷炉（`TTNK`，26,656 面）** 升至 **`384×384`（`3072×1536` 图集，2.53 MB）** 接入重工焊缝凹凸与双反照光，并在 `leizhu_art.gd` 补齐头顶常驻紫蓝特斯拉皇冠电弧与 6 电极紫晕（供电态升级 5 道强电弧、断电熄灭）；**游隼 · 极昼巡航（`ORCA`）** 保留原极昼战机骨架精修重塑至 **`10,436` 面、`6×` `576×384`（2× SSAA = `1152×768`，`4608×1536` 图集，正文+遮罩 2.47 MB）**，拉长尖锐箭形机鼻与水滴金框气泡座舱、新增 LERX 阶梯侧颊、双发短舱内收紧贴机身配 14 片锯齿涡扇尾喷、高挑金顶双垂尾去浮空贴片并校正纯正亮香槟金（同步 `6.0` 光晕步长）。
  - **北辰 & 铁脊（全机身 384×256 硬表面 PBR 重建 + 保留原版经典像素风皮肤作为驾驶员 NPC 头像专属版本）**：新建 `hero_tank_pbr.mjs` 在原版精确投影与炮口坐标下重建 **北辰 · 星铠（`MTNK`，14,852 面）** 与 **铁脊 · 熔炉（`HTNK`，14,494 面）** 独立车身+独立旋转炮塔+动态光纹 8 张 `3072×1024` 2× SSAA 图集，默认（载具头像态）由 `unit.gd`/`tank_hero_skin.gd` 隐藏糊边原版 VXL 底图独绘高清 PBR 与外框轮廓；同时完整保留原先 8 张经典像素风装甲与流光贴图（`*_hero_pixel_*.png`）作为 **解锁并切换驾驶员 NPC 头像后的专属经典像素风外观**（`HeroPortraits.showing_driver` 为真时在军校 960×432 展示台实时切换，实战部署经 `academy.gd` 写入 `hero_skin_pixel` 并随存读档保留，恢复原版 RA2 像素风 VXL 底图与经典装甲流光叠加）。
  - **4 位老步兵英雄（淘汰手写 SVG，升级 16 张 256px AI 写实金属 PBR 分层贴纸 + 动态特效）**：经泛洪去背（含封闭环白洞清透）与 `house_remap` 蓝区零误染净化，为 **守望者（`E1`）**、**炉火（`E2`）**、**谭雅（`TANY`，对齐 `tanya-neon-breaker-v1.png`）**、**鲍里斯（`BORIS`，对齐 `boris-red-surf-v1.png`）** 全面升级 256px 透明 PBR 装备贴纸（胸肩甲/头盔/贝雷帽/背包/臂盾/步枪/C4/目镜）并保留原版流畅 SHP 双腿动画。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 报错；未激活私密隔离桌面真实 GPU（RTX 5060 Ti）通过新增 `all_heroes_hd_visual_regression.tscn` **57 / 57（0 失败、0 报错，含北辰/铁脊高清 PBR 与驾驶员头像经典像素风军校展示台及 `Academy.promote` 纯草地四车同屏对照）**、`pair6_heroes_regression.tscn` **69 / 69（0 失败、0 报错）**、`leizhu_art_regression.tscn` **181 / 181（0 失败、0 报错）**、`peregrine_art_regression.tscn` **211 / 212（211 项美术/朝向/遮罩/呼吸灯全绿，唯一 1 项为既有敌方不可晋升游隼规则差异）**，无头隔离存档通过 `tank_hero_regression.tscn` **79 / 79（0 失败、0 报错）**、`hero_progression_layout_b_regression.tscn`（退出码 0）与 `convoy_hero_regression.tscn` 全部美术/288+192 帧图集/试穿/演示断言（另存在 15 项远征兵营多副本既有失败），并完成全 12 英雄军校 960×432 展台、北辰/铁脊双版本皮肤及草地双阵营同屏实机 GPU 截屏逐张目检；有头完整动态对局观感待试玩确认，详见 [SESSION_2026-12-02_ALL_10_LEGACY_HEROES_RA3_HD_PBR_UPGRADE.md](iron_tide/docs/memory/SESSION_2026-12-02_ALL_10_LEGACY_HEROES_RA3_HD_PBR_UPGRADE.md)。

- 修复 **CG 收藏界面苏军第 02 关《似曾相识》出击简报（`S02_F00E`）已解锁仍显示雪花屏、缺失封面截图帧问题**（[cg_collection.gd](iron_tide/scripts/screens/cg_collection.gd)、[deja_vu.gd](iron_tide/tests/deja_vu.gd)）：
  - **补齐 `POSTERS` 封面映射**：`assets/ui/cg_gallery/S02_F00E.webp` 已随关卡资源导入但漏登记在 `cg_collection.gd` 的 `POSTERS` 常量表中，导致已收藏卡片仍回退到 `SNOW` 雪花屏；现已补齐 `"S02_F00E": preload("res://assets/ui/cg_gallery/S02_F00E.webp")` 并核对目录内全部 20 段战役影片均已一一登记，同时在 `tests/deja_vu.gd` 补加收藏界面的真实封面渲染断言。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `tests/deja_vu.tscn -- --cg-replay` **17 / 17 全通（0 失败）**、`tests/cg_collection.tscn` seed **27 / 27** 与 `--chapter-order` **46 / 46**，且 `--cold` 中全部 20 段影片独立缩略图校验全绿（注：`--cold` 另存在 1 项与本次无关的 `S01_F00E` 播放结束返回收藏既有失败）；有头实机页面观感待试玩确认，详见 [SESSION_2026-12-01_SOV02_DEJA_VU.md](iron_tide/docs/memory/SESSION_2026-12-01_SOV02_DEJA_VU.md)。

- 修复 **盟军新英雄「钨锋」（`TNKD`）稳态光圈遮挡与 32 朝向投影错位问题**（[tungsten_art.gd](iron_tide/scripts/units/tungsten_art.gd)）：
  - **光圈前后分层遮挡与 3D 等距透视**：将双驻锄磁力光圈改为贴地 2:1 等距椭圆并移至车体精灵前绘制（BACK PASS），背身/斜侧视角下被车体与炮塔遮挡的远侧驻锄光圈实现像素级自然遮挡、近侧光圈贴地不再压盖脚垫与驻锄腿；炮口三重加速光环与精校外环改为垂直炮管 YZ 平面的真 3D 倾斜环，按相机深度分界角精确拆分为后半弧（BACK PASS 被炮管遮挡）与前半弧（FRONT PASS 环绕炮管），炮口外晕升级双层柔光消除硬圈边缘；车顶冰青全息瞄准扇弧改按光学镜口 3D 水平投影并在背向镜头时置于光学转塔之后。
  - **修正 32 朝向映射与开放双轨电弧锁定**：对齐 `tungsten_art.gd` `frame_for()` 与离线烘焙角 `ang = -PI/2 - (f/32)*TAU`，彻底解决展示台与战场各朝向精灵/炮口偏移及全息扇弧反向出车尾、电弧飞出炮口的问题，双轨电弧严格锁定在开放轨道槽内随视角透视缩放。
  - **验证范围**：Godot 4.7.2 无头 `--import` 零报错；私密隔离桌面真实 GPU 实测 `pair6_heroes_regression.tscn` **69 / 69 全绿（0 失败）**，并完成战场草地近景对比与 8 朝向（含西北背身视角）实机 GPU 高倍近景逐格目检确认；实战高速转向与斜坡动态观感待有头试玩确认，详见 [SESSION_2026-12-02_TUNGSTEN_HALO_OCCLUSION_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_TUNGSTEN_HALO_OCCLUSION_FIX.md)。

- 升级 **单机 SLG《铁潮：战区指挥》真 3D 透视「不规则大陆 + 偏大独立不相连 1:1 方形原版地图预览块（节点圆盘变方块）+ 边到边不规则交错战略公路网」与满屏无右侧大块指挥界面**（[grand_world_3d_stage.gd](iron_tide/scripts/warzone/grand_world_3d_stage.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **不规则战略大陆 + 独立不相连「偏大」方形原版地图预览块**：`GrandWorld3DStage` 保留 `Camera3D`（`fov=42°` / `pitch=50°`）真 3D 透视深海、9 块错落旋转不规则高原台地、6 条斜切发光浅蓝立体大河、避让地块的 3D 多峰雪顶山脉与未探索 3D 立体黑雾云团；彻底将每个已探索战区节点脚下的圆形底座替换为独立、彼此不相连的「偏大」`1:1` 方形 3D 战术沙盘块（`7.80×7.80` 归属微光厚底座 `TileBase` + 顶面 `7.26×7.26` 各向异性过滤原版红警高清方形实景预览板 `TilePlane` + 3D 亮金选中方框 `_select_frame`），在 `16.5×14.5` 节点格距与 `±0.15` 格不规则错落坐标下，全图 108 块方形块最小相邻中心距实测 `10.52 > 7.80`，100% 互不相连、零贴边零重叠，中间大片露出不规则地形与发光大河。
  - **边到边不规则交错公路 + 零遮挡 2D 叠加与满屏骨架**：`grand_world_canvas.gd` 新增 `_sector_square_pts()` 精确投影每块独立 3D 方形块顶面四角与 `_road_edge_screen_pair()` 将翠绿补给线、赤红带箭头进攻路及黑幕探测虚线精准起止于独立方形块外边框（绝不横穿划破原版地图预览图）；生产覆盖圈淡青微框、可达格与超时空跃迁 L 形四角光学取景标均贴合独立方形块外缘，战区铭牌挂在方块底边外侧、红蓝兵牌分置方块顶边外侧左右错开防重叠；配套 `docs/design/warzone_v9_detached_square_nodes_preview.svg` 设计预览稿；保留 100% 满屏画布 + 全宽顶栏 + 左上角「战略指令」浮卡 + 右上角 108 格战略雷达 + 地图中央悬浮战区条 + 底部全宽 116px 指挥坞。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression.tscn` **77 / 77**（含全图 108 块偏大 1:1 独立方形预览块 `7.80×7.80`、最小相邻距 `10.52` 数学互不相连校验、原版方形预览贴图挂载、未探索黑雾显隐及 108/108 不规则错落公路节点断言）、`warzone_v7_macro_regression.tscn` **34 / 34** 与 `main_menu_ui_regression.tscn` **70 / 70**（合计 **181 / 181 全绿，0 失败、0 脚本/着色器报错，退出码 0**）；真 3D 独立方形预览块斜视锐度、边到边不规则公路与满屏悬浮排版待有头实机试玩确认，详见 [SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md)。

- 完成战场主干热点性能优化第三十三批（`O183–O187`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标、每渲染帧最多 1 物理步与全画质满编 3v3 规模；同源 0 差异合入 5 项独立优化并严格判退还原 3 项负收益方案；版本号按要求升至 `v0.37`）（[path_service.gd](iron_tide/scripts/world/path_service.gd)、[native_bridge_art.gd](iron_tide/scripts/world/native_bridge_art.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[unlock_guidance.gd](iron_tide/scripts/ui/unlock_guidance.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[battle_neighborhood.gd](iron_tide/scripts/world/battle_neighborhood.gd)）：
  - **O183 · 桥损/修复重建 P95/Max 尖峰削峰**：`PathService` 缓存未叠断桥标记的原图 5 张不可变基础网格 `_native_clean_base`，桥损/修复期仅复本补丁断桥格并在 `rebuild_terrain()` 透传 `update_domains` 跳过 16,384 格全图重算，`_stamp_rect()` 改标量边界去 `Vector2` 分配（ABBA `blockers=312, diffs=0`：`7,535.2 → 4,374.7 us`，**−41.94%**）；`NativeBridgeArt` 预分组各桥跨格位并按断格签名缓存复用未变桥跨贴图（ABBA `decks=6, diffs=0`：`3,777.5 → 946.4 us/call`，**−74.95%**）。
  - **O184 · `BattleHUD._refresh_production` 尖峰与 `_apply_pending_skins` 级联消除**：单次刷新期缓存已拥建筑/建造状态/分类并透传给 `UnlockGuidance`（静态缓存 `_static_token_suppliers`），`_update_production_live()` 外提 `structure_jobs` 与单次 `production_seconds`，并为标签/提示/颜色覆写加差分守卫消除按钮区 `theme_changed → _apply_pending_skins` 级联（ABBA `btns=11, diffs=0`：`3,211.7 → 1,813.5 us/call`，**−43.5%**）。
  - **O185 · `Building._ra2` 静态字段与伤害帧几何缓存 + 动画直绘**：`_ra2` setter 预缓存 12 项静态元数据（`building_id` setter 同步失效），缓存伤害帧锚点与选中菱形 `_ra2_cached_base`/`_ra2_cached_sel_poly`，`_draw_ra2_sprite()`/`_draw_ra2_anim()` 直取 `frame_regions` 直调 `RA2Art.draw_sprite()` 跳过 `_draw_structure_layer()` 包装（ABBA `buildings=300, diffs=0`：`9,781.5 → 7,697.7 us/pass`，**−21.30%**）。
  - **O186 · `FogOfWar.SightBatch` 零字典移动光栅与中心行快路**：拆分独立 `prev_radii` 消除移动单位 ~2.6 万次空壳字典分配，内联 `y == cy` 免 `sqrt` 中心快行与增量光栅（ABBA `pts=322, diffs=0`：`1,416.6 → 1,266.1 us`，**−10.62%**；`raster_disc` 单独 **−12.35%**）。
  - **O187 · `BattleNeighborhood` 64×64 扁平数组空间网格镜像**：为全部 `256 px` 空间桶与单元格修订表引入 `64×64` 扁平数组镜像 + 越界字典回退 + 对手阵营网格缓存，`traffic_region()`/`unit_region_unchanged()` 改纯 `PackedInt32Array` 线性扫描（ABBA `units=345, diffs=0`：`nearby_opponents+target_contacts_opponents` **−17.59%**，`traffic_region+unit_region_unchanged` **−38.36%**）。
  - **验证与实测范围**：严格判退还原 3 项负收益微改（`PackedByteArray` 替代 `Image.fill_rect` `+163.8%`、`_mask_rgba + set_data` `+12.62%`、纯整型键无扁平数组 `+1.04%`）；隔离工程 **18 套官方标准无头回归 100% 全绿**（原 16 套 **70,357/70,357** + `ai_dispatch` **29/29** + `expansion_dispatch` 0 错），另通过 `bridge_art_regression` **168/168**、`bridge_damage_regression` **76/76**、`building_animation_regression` **704/704**；7 个同步生产脚本隔离无头加载 `battle.tscn` `EXIT_CODE=0` 零报错；3 场 30s 开启 Auto W 串行满编压测均 0 报错、`auto_w_disabled=false`——恰逢宿主机高竞争窗（`otherCPU 17.8%–22.0%`，峰值 `47.1%`，Native 1.5× 全部未改参考函数慢 `+6.1%~+31.2%`），故不与 O182 清净窗跨载硬比整帧 FPS（录得 Native 1.5× `12.75 FPS` / `361` 步、Release 1.5× `25.79 FPS` / `446` 步、Release 1.0× `30.92 FPS` / `449` 步），但在 `+20%` 逆风下实战仍铁证大幅减量：`path_service._stamp_native_aligned` / `_refresh_water_cost` 调用均 **−100.0%**、`bridge_damage.restore` 含子 **−52.3%**、`native_bridge_art.rebuild` 含子 **−76.7%**、`hud._update_production_live` 含子 **−39.5%**、`_owned_building_ids` 含子 **−99.7%**、`building._draw_structure_layer` 调用 **`76,121 → 180`（−99.8%）**、`ra2_art.src_rect` 调用 **`90,088 → 11,928`（−62.3%）**、`fog_of_war.raster_disc` 调用 **`26,071 → 8,007`（−91.2%）**、`battle_neighborhood.unit_region_unchanged` 含子逆风净降 **−13.3%**；安静窗 Release 复核与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续推进，详见 [SESSION_2026-12-02_PERF_BATCH_O183_O187.md](iron_tide/docs/memory/SESSION_2026-12-02_PERF_BATCH_O183_O187.md) 与 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O187.md](iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O187.md)。

- 修复 **技能抽卡顶栏抽卡按钮被迫竖排问题，并完成全仓 UI 操作按钮组与 `HFlowContainer` 多分辨率布局巡检与同类缺陷清零**（[skill_pool_view.gd](iron_tide/scripts/ui/skill_pool_view.gd)、[yuriko_school.gd](iron_tide/scripts/screens/yuriko_school.gd)、[hero_contract_reward.gd](iron_tide/scripts/ui/hero_contract_reward.gd)、[meta_screen.gd](iron_tide/scripts/screens/meta_screen.gd)、[skill_pool_ui_regression.gd](iron_tide/tests/skill_pool_ui_regression.gd)、[ui_flow_layout_regression.gd](iron_tide/tests/ui_flow_layout_regression.gd)）：
  - **技能抽卡顶栏三按钮改为单行横排**：将 `DrawControls` 由放在 `HBoxContainer` 内会被压成最宽单按钮宽度（导致在 1280×720 / 1600×900 / 2048×1152 下均强制折成 3 行右对齐竖排）的 `HFlowContainer` 改为 `HBoxContainer` 并统一 36px 按钮高度，「每日免费单抽 · 免费」「抽 1 次」「抽 10 次」在纯钻石、技能券与混合支付下均严格横向单行排布且释放顶栏高度。
  - **全仓同类布局巡检与一并修复**：无头多分辨率扫描 `meta` 全 8 页签、`expedition` 开局与 5 营地页签、`yuriko_school` 全页签及 `paint`/`lobby`/`campaign`/`settings`/`cg`/`warzone`/`chronicles_tps` 全部 `HFlowContainer` 与操作按钮组，同步修复 4 处同类问题——① 百合子「私信与礼物」好感升级底坞 `AffinityChoices` 改为单行 `HBoxContainer`、收紧按钮内边距并放宽浮坞最小宽，根治此前折成两行且第 3 枚按钮顶出屏幕底边（720p 下 `y=770`、900p 下 `y=950`）的越界 Bug；② 百合子礼物商店「赠送 ×1 / 购买 ×1」收紧字号与内边距（保留全部原报价文案与图标），在 1280×720 下不再折成两行；③ 英雄契约奖励卡拆分为独立标题行与操作按钮行，避免双卡并排时「技能演示」留在标题末尾而「快速装配 / 升级」折行；④ 驻防基地商店页两个胜利券碎片兑换按钮放入 `ShopExchangeRow` 横向并排。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增 `tests/ui_flow_layout_regression.tscn` **425 / 425**（1280×720 / 1600×900 / 1920×1080 三分辨率 × 全仓无塌缩竖排零越界）、更新后的 `tests/skill_pool_ui_regression.tscn` **84 / 84**、`tests/meta_screen_layout_regression.tscn` **63 / 63**、`tests/hero_progression_layout_b_regression.tscn` **55 / 55**、`tests/daily_free_draw_dot_regression.tscn` **23 / 23** 及 `tests/yuriko_bonds_regression.tscn` **539 / 539**（合计 **1,189 / 1,189 全绿、0 失败**）；有头实机窗口观感与 `yuriko_school_regression` 全流程待后续复核，详见 [SESSION_2026-12-02_UI_HORIZONTAL_BUTTON_LAYOUT_AUDIT.md](iron_tide/docs/memory/SESSION_2026-12-02_UI_HORIZONTAL_BUTTON_LAYOUT_AUDIT.md)。

- 修复 **单机 SLG《铁潮：战区指挥》扫图/分流进新战区凭空多基地问题，并补回全战区全局科技共享、基地/兵营/车厂覆盖范围与大世界及场内范围直造出兵**（[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[warzone_grand_world_regression.gd](iron_tide/tests/warzone_grand_world_regression.gd)）：
  - **根治扫图/分流原地白送基地**：新增 `WorldState.can_enter_sector()` 严格拦截纯卫星扫图、无己方部队/建筑/待空降 MCV 的敌占区直接进图；`GrandSectorRuntime.setup()` 改为仅开局霜港总指挥部（`s_0_4`）保留遭遇战默认初始基地，其余所有新战区首次进图清空默认己方建筑与采矿车、只落地大世界部队与付费空降 MCV，并移除带快照且建筑为 0 时免费白送 MCV 的兜底逻辑。
  - **全战区全局科技共享（大世界 + RTS 场内双向生效）**：汇总全 108 格己方完好战区建成的空指部/雷达、作战实验室、间谍卫星/复制中心等核心科技建筑，通过 `Battle.grand_shared_tech_ids`（仅在 `grand_sector_mode` 生效）同步注入所有战区 RTS 前置判定，后方建好高科后前线不必重复建造即可解锁光棱坦克/光棱塔/天启等高阶单位。
  - **基地/兵营/车厂覆盖范围 + 科技树扩距 + 大世界与场内范围直造出兵**：正式接入 `tech_tree.gd` 的 `mcv_range_bonus`（建造厂默认 1 跳 → 2/3 跳）、`tech_hops_bonus`（兵营/战车厂默认 2 跳 → 3/4 跳）与 `recruit_cost_mult`；沿己方控制走廊 BFS 判定覆盖范围并在大世界沙盘绘制淡青覆盖内框；悬浮操作条新增带红警 Cameo 与明码军费的「🏭 范围补兵」横排（超范围直达科技树升级范围），同时在战区 RTS 顶栏下方新增可折叠「📡 范围直造」增援条（`GrandSectorRelayBar`），覆盖范围内进图无本地建筑也可消耗战场军费现场出兵并无损写回大世界快照。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression.tscn` **76 / 76**（含 7 项新增扫图禁入/零白送基地/全局科技/大世界补兵/科技树扩距/场内范围直造断言）、`warzone_v7_macro_regression.tscn` **34 / 34** 与 `main_menu_ui_regression.tscn` **70 / 70**（合计 **180 / 180 全绿，0 失败、0 报错**）；大世界悬浮补兵条与战区场内直造条有头实机排版观感待试玩确认，详见 [SESSION_2026-12-02_WARZONE_NO_FREE_BASE_TECH_RECRUIT.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_NO_FREE_BASE_TECH_RECRUIT.md)。

- 深度重构 **「英雄列传」FPS/TPS 第四幕《海参崴冰港》终极 Boss 战为真·双血条二阶段史诗决战（一阶段全军围攻与清兵/产兵循环 → 第一管血打空触发电影黑边过场对话与血条重置 100% + 右侧造兵 UI 能量封锁 → 二阶段 1v1 荣耀单挑与 5 套融合《红警3：起义时刻》原版攻击素材的新一轮招式，彻底取消必中攻击并根治 AI 队友打 Boss）**（[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[boss_pilots.gd](iron_tide/scripts/chronicles_tps/boss_pilots.gd)、[progress.gd](iron_tide/scripts/chronicles_tps/progress.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd)、[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[field_guide.gd](iron_tide/scripts/expedition/field_guide.gd)、[chronicles_elena_voss.png](iron_tide/assets/ui/chronicles_elena_voss.png)、[chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)）：
  - **第一阶段（血条 1/2 · 基础 `18,500` HP，标准 `14,430`）：全程全军围攻 + 「极昼歼灭清扫」一波清空增援**：完整保留先拆外围光棱充能塔破 `72%` 护盾 → 全军步坦围攻 Boss 流程，一阶段全程开放右侧 `[1~9]` 造兵建塔且绝不中途静默友军；Boss 周期释放 **「极昼歼灭清扫」（`purge_wave`，破盾首轮 `8s`/常规 `18s`/增援 ≥4 支 `1.45×` 加速且不空放）** 一波直接清空场上所有花钱呼叫的增援小兵与满血重型坦克（核心小队压至 20%、防塔吃 85% 伤、主角可跳波/翻滚 0 伤躲避），并释放 **「极昼空降征召」（`summon_squad`）** 刷盟军小兵提供 `+35` 额外击杀补给；同步根治 AI 队友后期不打 Boss 与犀牛坦克吞弹（`ally_soldier.gd` / `player_defense.gd` 计入 Boss 巨型体型半径并实现 16m 内稳态架炮/主动前压至 36m，`fx_pool.gd` / `stage.gd` 为友军炮弹与燃烧瓶补齐 Boss 真实体积半径碰撞）。
  - **真·双血条二阶段过场演出 + 右侧造兵 UI 能量封锁 + 血条重置 100%（血条 2/2 · 基础 `16,500` HP，标准 `12,870`，两管合计 `35,000` 基础 HP）**：打空第一管血瞬间 Boss 不死，进入无敌过场清退全部残余杂兵与外围增援/防塔（核心 3 人小队退守结界外缘杜绝场内傻站），在**右侧建造菜单顶层自动展开 `BuildLockOverlay` 红蓝警示斜纹能量封锁遮罩并压暗全 9 张建造卡**（拦截 `[1~9]` 全部建塔与招兵热键）；屏幕上下展开电影黑边并由带 AI 电影级写实头像的 **「折光师」艾琳娜·沃斯上尉** 与炉火展开 4 句二阶段觉醒过场对话（支持 `[Space/Enter]` 推进/跳过，实时永久写入「支线百科 → 列传宿敌」），同步释放起义未来坦克 3D 中子聚能塔柱、**顶部超宽大血条带双血条生命管菱珠指示从 0% 动态充能重置回 100%（紫金觉醒血条）**，赋予主角满血满弹与 `1.45×` 1v1 破甲共振及完美闪避回弹/增伤；二阶段半血（50%）触发中子炉终极过载，打空第二管血才是最终击溃凯旋结算并解封绝密卷宗。
  - **二阶段全新 5 套融合《红警3：起义时刻》原版攻击素材的新一轮招式（彻底告别必中）**：一阶段沿用起义 `shell`/`shell_vet` 扇形质子弹、`neutron` 中子双螺旋弹幕、质子撞击炮 `shockwave` 跳波、定点红圈与锁点主炮；进入二阶段后彻底切换为 5 套全新起义融合招式——① **环刃中子分裂弹幕**（`future:fxfutureprojectile(_vet)` 母弹半空 360° 裂变为 6~8 发 `future:fxfutureprojectile02(_vet)` 星芒子弾）、② **双联剪刀 / 半血四向十字旋转离子切割激光阵**（`FXAlliedFutureLaser.png` + `FXAlliedFutureElec.png` 流动激光，可掩体截断或翻滚穿束）、③ **高压电弧风暴环连续快慢跳波**（`tank_fx:exlightningring` 3D 紫青电弧环 + `hit03v` 波纹）、④ **质子撞击炮连锁裂变轰炸走廊**（沿奔跑路径连排 4~5 座紫红红圈，引爆升起 `hit03v + hit05v` 3D 立体质子裂变光柱）、⑤ **中子聚能花瓣万花筒**（`future:exfuturetankcharge` 3D 聚能塔柱 + 正弦摆动双层立体花瓣弹幕）。
  - **没钱建造原版 EVA 语音播报与右侧 Cameo 图标「没钱」提示**：在 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 统一接入 `_notify_insufficient_funds()`，覆盖建塔选点、确认放置与招兵/直造全部入口——补给不足时立即播放红警 2 原版苏军 EVA「资金不足」（`EVA_InsufficientFunds`）、弹出含差额的建造说明字幕并触发槽位红闪（缺电同步播 `EVA_LowPower`）；在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 为右侧每个 Cameo 图标底部新增高对比 **「没钱」** 红底徽标（误按红闪 **「没钱!」**，有钱缺电标橙底 **「缺电」**），补足后自动消隐。
  - **验证范围**：Godot 4.7.2 隔离存档无头实测通过 `chronicles_tps_regression` **275 / 275（0 失败、0 SCRIPT ERROR**，覆盖双血条 14,430+12,870、一阶段 30% 不静默、第一管血打空过场对话与右侧造兵 UI 封锁遮罩显形、血条重置 100%、二阶段 5 套起义融合新招实装、一波清空 4 支满血步坦、28m 拉扯 AI 集火 Boss 扣血及没钱 EVA 语音与 Cameo 图标「没钱」徽标**）**、`expedition_futuretech_story_regression` **124 / 124**、`chronicles_fps_defense_attack_regression` **24 / 24**、`chronicles_molotov_regression` **13 / 13**、`chronicles_fps_tower_placement_regression` **13 / 13**、`chronicles_fps_enemy_seek_regression` **10 / 10**、`chronicles_fps_power_limit_regression` **9 / 9**（合计 **468 / 468 全绿、0 失败**）；有头 GPU 实机完整 5 分钟双血条体验、过场与右侧封锁/没钱 UI 排版及实听 EVA 语音观感待试玩确认，详见 [SESSION_2026-12-02_FPS_ACT4_BOSS_DANMAKU_AI.md](iron_tide/docs/memory/SESSION_2026-12-02_FPS_ACT4_BOSS_DANMAKU_AI.md)。

## v0.36 · 2026-12-01

- 修复 **单机 SLG《铁潮：战区指挥》进入小地图快捷键（`E` 等）失效及热驻留战区内美国大兵（`E1`）卧倒无反应问题**（[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[battle_screen.gd](iron_tide/scripts/screens/battle_screen.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[warzone_sector_hotkey_deploy_regression.gd](iron_tide/tests/warzone_sector_hotkey_deploy_regression.gd)）：
  - **根治热驻留挂起泄漏 `PROCESS_MODE_ALWAYS` 抢劫输入**：`GrandSectorRuntime.hot_suspend()` 改为递归记录并彻底停用 `BattleScreen` 子树中所有非 `INHERIT` 节点（含 `BattleHUD`、`BattleCursor`、`GrandSectorTopBar` 等）的 `process_mode`、精准隐藏原可见 `CanvasLayer` 并归还自定义鼠标光标，彻底消除后台挂起战区 `BattleHUD._input()` 在大世界偷吃 `E`（进战区）/`Tab`/`Esc` 或借 `Space` 锁暂停、以及多战区热驻留并存时抢先吞掉前台战区 `E`（美国大兵卧倒据守）/`D`/`Space`/`Tab`/`Q`/`W`/`F2–F9` 等快捷键的故障；`hot_resume()` 同步复位引擎与战场暂停态、同步窗口焦点、清理残留 GUI 焦点、按原记录精准恢复节点 `process_mode` 与可见层并刷新 HUD。
  - **多战区事件纵深隔离与大世界焦点抗干扰**：`BattleHUD` 新增 `_is_inactive()` 在 `_input`、`_unhandled_input`、`_process` 及全部全局 `Events` 回调入口做挂起/离树拦截，并补齐 `_layout_unit_menu_toggle()` 空视口保护消除退场报错；`BattleScreen._on_wave_started`/`_on_battle_ended` 与 `Battle._on_unit_died` 过滤挂起或跨战场对象；`GrandWorldHost` 将大世界快捷键迁至 `_input`（避开文本输入）并在进出战区统一释放焦点。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增专项回归 `warzone_sector_hotkey_deploy_regression.tscn` **23 / 23 全通（0 失败、0 报错）**，覆盖挂起子树零活跃节点、大世界持焦按 `E` 进图与按 `Space` 不锁暂停、多热驻留战区切换后单选/群选美国大兵按 `E`/`J`/点技能按钮卧倒起身及 `D`/`Space`/`Tab`/`M` 全部生效；有头实机连续进出与鼠标光标体验待试玩确认，详见 [SESSION_2026-12-02_SLG_HOTKEY_GI_DEPLOY_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_SLG_HOTKEY_GI_DEPLOY_FIX.md)。

- 完成战场主干热点性能优化第三十二批（`O177–O182`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标、每渲染帧最多 1 物理步与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化并严格判退还原 4 项负收益微改）：
  - **扩展规则与成长惰性快路、本地交通避让槽位化与桥面门控（O177–O178）**（[expansion_rules.gd](iron_tide/scripts/units/expansion_rules.gd)、[unit_expansion_idle.gd](iron_tide/scripts/units/unit_expansion_idle.gd)、[progression_expansion.gd](iron_tide/scripts/units/progression_expansion.gd)、[local_traffic.gd](iron_tide/scripts/units/local_traffic.gd)）：`ExpansionRules.active()` 直读 `BattleRequest._ext_enabled` 并内联强类型生存与 `expansion_temporary` 判定（ABBA **−41.90%**），`UnitExpansionIdle.try_tick_with_state()` 前置 `sz == 2` 专用快路（ABBA **−14.40%**），`ProgressionExpansion.tick()` 直读布尔影子并缓存 `_passive_exp_cache`；`LocalTraffic` 将 `_friendly_pair_policy()`（ABBA **−29.28%**）、`can_settle()`（ABBA **−15.87%**）与 `_exact_avoidance_contacts()`/`apply()`（ABBA **−9.56%**）全面迁至 `_is_ally` / `_team_by_slot`（带 `_team_by_slot_count` 自动同步保护）、内联 `passing` 字典判定并在无桥图按 `has_any_decks()` 跳过桥面查询。
  - **地形水域查询内联、选中轮廓帧级缓存与精灵静态字段预缓存（O179–O180）**（[path_service.gd](iron_tide/scripts/world/path_service.gd)、[yr_movement.gd](iron_tide/scripts/rules/yr_movement.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[unit_selection_outline.gd](iron_tide/scripts/ui/unit_selection_outline.gd)）：`PathService.native_map_id` setter 维护 `_has_native_map`/`_is_yr_sov01` 与 `_ensure_native_query_row()` 强类型缓存，`in_water()`/`in_naval_water()` 直接内联查表消除 11 万次 `native_flags()` 子函数帧（ABBA **−79.75%**），`YRMovement.factor_at()` 跳过同值矿石 `Vector2i` 字典查表（ABBA **−8.25%**）；`UnitSelectionOutline.begin_known()` 新增渲染帧 `_iso_pose` 缓存与静止无摇摆单位免 `body_draw_transform()` 快路（保留 `get_canvas_transform()` 分量比对兼容同帧变焦，ABBA **−13.77%**），`Unit._ra2` setter 预缓存纹理/帧矩形/朝向/细节等级等 9 项静态字段直供 `_draw_ra2_sprite_uncached()`。
  - **AI 选址 P95 削峰、参战位掩码、音效防驱逐池化与外层短路（O181–O182）**（[skirmish_economy.gd](iron_tide/scripts/world/skirmish_economy.gd)、[skirmish_tactics.gd](iron_tide/scripts/world/skirmish_tactics.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[ra2_sfx.gd](iron_tide/scripts/core/ra2_sfx.gd)、[attack_target_outlines.gd](iron_tide/scripts/ui/attack_target_outlines.gd)、[held_sight_leases.gd](iron_tide/scripts/world/held_sight_leases.gd)）：`SkirmishEconomy.placement()` 前置并透传 `proven_limit`、静态预计算 64 偏移 `_placement_offsets` 并改用 `PackedVector2Array` + `Array[Vector3]` 原生 `sort()` 消除 3,200 次字典与闭包排序（ABBA **−28.66%**，单次 5 AI 省 `53.7 ms`），`Unit` 新增 `_SF_AI_NON_FIGHTER` 位掩码覆盖 `SkirmishTactics.fighter()` 全部 7 键（ABBA **−19.45%**），`expansion_site_ok()` 改用分边建筑桶；`Ra2Sfx.CACHE_BYTES` 由 `16 → 64 MB` 并新增 `_pool_end_msec`/`_global_pool_end_msec` 跳过满载槽位 `.playing` 锁查（ABBA `_stream` **−48.75%**、`_take_player_index` **−41.40%**）；`AttackTargetOutlines.refresh()` 按唯一键数门控 `_sweep_stale()`、`HeldSightLeases.expire()` 前置尺寸比对。
  - **验证范围与 30s 开启 Auto W 实测对账**：隔离工程 18 套官方无头回归 100% 全绿（原 16 套 **70,357 / 70,357**，含 `yr_movement` **284/284** 逐位一致、`passing_traffic` **872/872**、`friendly_outline` **82/82**，加 `ai_dispatch` **29/29** 与 `expansion_dispatch` 0 错）；13 个改动脚本精准同步生产仓库且隔离无头加载 `res://scenes/battle.tscn` `EXIT_CODE=0`、`ERR_COUNT=0`；3 场 30s 开启 Auto W 串行满编压测全部 0 报错——**原生 1.5×**（`otherCPU 8.3%/8.2%`，较 O176v2 清净 2–3%，未改参考函数偏快 1.8%–3.9%）**首破 15 FPS 至 `15.45 FPS`**（O176v2 `14.24`）、**P95 首破 100 ms 至 `94.55 ms`**（O176v2 `101.67`）、物理步 `409 → 426` / `85.27s`，游戏总自耗降至 **`44.932 ms/f`（−7.06%） / `48.940 ms/step`（−3.26%，首破 50 ms/step）**，实证落袋：`PathService.native_flags` 调用 **−88.1%** / 含子 **−92.2%**（`in_water` 含子 **−41.5%**）、`ExpansionRules.active` 含子 **−56.8%**、`LocalTraffic.passing` 调用 **−74.8%**（`_friendly_pair_policy` 含子 **−30.7%**、`can_settle` **−15.3%**）、`UnitSelectionOutline.begin_known` 含子 **−23.0%**、`Unit._draw_ra2_sprite_uncached` 含子 **−12.7%**（`sprite_grade` 调用 **−95.4%**）、`SkirmishEconomy.placement` 自耗 **−73.5%** / 含子 **−21.9%**、`Ra2Sfx._take_player_index` **−80.4%** / `_cached_stream` 调用 **−97.4%**、`AttackTargetOutlines._sweep_stale` 调用 **−94.3%**、`HeldSightLeases.expire` 含子 **−10.1%**，带动 `Unit._physics_process` 含子 **−4.5%**、`_process_combat` **−7.6%**、`Unit._draw` **−7.7%**、`HouseAI.run_decisions` **−7.6%**；**Release 无头**（清净窗 `otherCPU 8.2%–10.3%`）录得 **1.5× `41.07 FPS`** / P50 `16.99 ms` / **P95 `52.51 ms`** / 慢帧 **`34.5%`**（历史最佳）/ `449` 步、**1.0× `47.37 FPS`** / P50 `14.07 ms` / **P95 首破 50 ms 至 `48.93 ms`** / 慢帧 `43.3%` / `448` 步；有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续继续攻克 `RA2Art._load` 建图尖刺与 `FogOfWar`/`Projectile` 热点后执行，详见 [SESSION_2026-12-02_PERF_BATCH_O177_O182.md](iron_tide/docs/memory/SESSION_2026-12-02_PERF_BATCH_O177_O182.md) 与 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O182.md](iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O182.md)。

- 修复 **苏联第 02 关《似曾相识》三座德军边境前哨（含右上角 `German1` 碉堡与兵营）因 `Event 17` 误判低电导致 45 秒提前自毁/残影与 `CALAB` 误可占领问题**（[deja_vu.gd](iron_tide/scripts/world/deja_vu.gd)、[battle_snapshot.gd](iron_tide/scripts/save/battle_snapshot.gd)、[deja_vu.gd](iron_tide/tests/deja_vu.gd)）：
  - **修正 `Event 17`（`NoFactoriesLeft`）与 `Action 9`（`FireSale`）**：按原版 `TriggerEvent::NoFactoriesLeft = 0x11` 新增 `_house_no_factories()`，彻底消除三座无电厂德军前哨在开局 0s 即误触 `Germany1/2/3 Sell KIA_01` 并在 45 模拟秒（自然看完 31.3s 简报后仅 6.85 墙钟秒）全部自毁的缺陷；`Action 9` 改用标准 `retire_sold()` 并主动清除 `fog.building_memory` 杜绝出售残影，`Action 17` 揭示时即时重建迷雾，同时在 `_recover_after_load()` 为旧存档自动复位已误激活的德军出售倒计时并清理遗留死前哨迷雾残影；将 `CALAB` 爱因斯坦实验室显式设为不可占领（`capturable = false`），避免混编工程师选中时误弹占领光标。
  - **验证范围**：Godot 4.7.2 隔离存档无头实测通过 `tests/deja_vu.tscn` 全套 10 组 **190 / 190 全通、0 失败**（含扩充后的 `--attack-buildings` **23/23** 覆盖推进 60s 零误触、全部 9 栋前哨兵营/碉堡真实贴图拾取与红准星、右上角 `German1` 2 碉堡 + 1 兵营实车集火摧毁、`German2` 失兵营后 45s 干净出售零残影且 `German3` 不受影响、`CALAB` 禁占与旧档自毁倒计时自动修复，以及 `--natural-opening` **29/29**、`--base-audit` **46/46**、`--seed-save` **35/35** 等）、`yr_campaigns_house_colors.tscn` 与 `--import` 均 0 报错；有头实机手操全关待试玩确认，详见 [SESSION_2026-12-01_SOV02_DEJA_VU.md](iron_tide/docs/memory/SESSION_2026-12-01_SOV02_DEJA_VU.md)。

- 完成战场主干热点性能优化第三十一批（`O171–O176`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标、每渲染帧最多 1 物理步与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化，严格判退还原 5 项负收益尝试，并在实机逐函数对账中根治 1 处 `_FoundTrack` 引用别名误清空缓存 Bug）：
  - **迷雾重建增量追踪与开火弹道链削峰（O171–O172）**（[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[force_fire.gd](iron_tide/scripts/units/force_fire.gd)）：`FogOfWar` 引入 `INV_CELL`、`SightBatch` 对象池与 `tile.rect` 缓存、槽位数组复用、建筑视野 `_FoundTrack` 原位增量比对（ABBA **−40.38%**，并修复未脏路径引用别名误清空 `_foundation_keys` 问题）与 `_hold_vacated_scouts_delta` 变更集快路（保留 2 参数原签名兼容覆写，ABBA **−15.63%**），`_publish_combat_sight` 4 处直连 7 参数 `actor_visible_to_slot`；`Projectile.setup` 新增 `own_bonus` 消除与 `Unit._fire_shot` 的双重 `bonuses.duplicate(true)`（ABBA **−42.41%**），`ForceFire.impact_candidates` 改无闭包单遍强类型循环（ABBA **−4.05%**），`FogOfWar._on_transient_entered` 跳过瞬发隐形弹无效延迟过滤。
  - **可见性槽位与冻结尾矿清零、单位 `special` 零分配 `Dictionary.has_all()` 与索敌透传（O173–O174）**（[battle.gd](iron_tide/scripts/world/battle.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[auto_w.gd](iron_tide/scripts/units/auto_w.gd)、[ai_engagement.gd](iron_tide/scripts/units/ai_engagement.gd)、[ai_counterfire.gd](iron_tide/scripts/units/ai_counterfire.gd)、[ai_wall_clearance.gd](iron_tide/scripts/units/ai_wall_clearance.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[attack_target_outlines.gd](iron_tide/scripts/ui/attack_target_outlines.gd)、[skirmish_operations.gd](iron_tide/scripts/world/skirmish_operations.gd)、[retail_skirmish.gd](iron_tide/scripts/world/retail_skirmish.gd)、[tesla_support.gd](iron_tide/scripts/units/tesla_support.gd)）：精简 `Battle.actor_visible_to_slot`（ABBA **−3.22%**）并清零多处 `actor_visible_to` 包装与漏网 `AlliedAbilities.frozen` 门控；针对满编 88% 单位 `special.size() >= 3` 的实测特征，将 `Unit._sync_special_flags` 升级为 Godot 4 原生 C++ 零分配 `s.has_all(_special_keys_snap)` 快路并移除冗余 `sz==1/2` 分支（ABBA 合计 **−30.8%**），`_physics_process` 增空字典快路并内联友军 `has_all()`，`_refresh_target` 预取 `vis_cells` 透传 `_weapon_domain_valid`。
  - **建筑二轮削峰、动画平行压缩数组、`ShpDetail` 防抖动缓存扩容与轮廓强类型静态字段（O175–O176）**（[building.gd](iron_tide/scripts/buildings/building.gd)、[shp_detail.gd](iron_tide/scripts/core/shp_detail.gd)、[unit_selection_outline.gd](iron_tide/scripts/ui/unit_selection_outline.gd)）：`Building._process` 新增基于 `s.has_all()` 的 `_sync_b_special_flags()` 屏蔽 71 栋无害记账键建筑白跑 `AlliedAbilities.tick_actor`（ABBA **−19.16%**），`_animation_draw_needed` 改为遍历平行压缩数组（ABBA **−48.93%**），索敌透传 `vis_cells`；实测满编 12 张 2× SHP 细节页即占 61.5 MB 死顶旧 64 MB 缓存触发 105 次 ~2 ms 同步重载尖刺，将 `ShpDetail.CACHE_BYTES` 扩至 `256 MB`；`UnitSelectionOutline` 改用强类型静态字段消除热路径动态属性查找（ABBA **−12.41%**）。
  - **验证范围与 30s 开启 Auto W 实测对账**：隔离工程 18 套官方无头回归 100% 全绿（原 16 套 **70,357 / 70,357**，含 `yr_movement_regression` **284/284** 逐位一致与全部 3 套迷雾回归 **1,596/1,596**，加 `ai_dispatch_regression` **29 / 29** 与 `expansion_dispatch_regression` 0 错）；全部 17 个生产同步脚本隔离无头加载 `res://scenes/battle.tscn` `EXIT_CODE=0`、`ERROR_COUNT=0`；30s 开启 Auto W 串行满编压测全部 0 报错——**原生 1.5×**（`o176v2`，`otherCPU 11.2%/10.6%`）提速至 **`14.24 FPS`**（O170 `13.94`，P50 `71.37 → 68.67 ms`、**P95 `109.68 → 101.67 ms`（−8.01 ms）**、物理步 `398 → 409` / `81.81s`），游戏总自耗降至 **`48.345 ms/f`（−1.59%） / `50.591 ms/step`（−2.18%，净省 −1.128 ms/step）**，实证落袋：`ShpDetail.page_texture` 每步 **−70.0%**（单次 `1,941.7 → 675.1 us`，带动 `ShpDetail.draw` 含子 **−25.0%** 与 `Building._draw` 含子 **−9.0%**）、`AlliedAbilities.tick_actor` 调用 **−74.4%** / 含子 **−57.3%**（`Building._process` 含子 **−6.0%**）、`Unit._physics_process` 含子 **−4.2%（−1.333 ms/step）**、`Unit._sync_special_flags` 自耗 **−13.7%** / 含子 **−16.7%**、`FogOfWar._hold_vacated_scouts_delta` 自耗 **−25.4%**、`_publish_combat_sight` 自耗 **−11.1%**、`Unit._fire_shot` 含子 **−7.8%**、`Projectile.setup` **−29.5%**、`ForceFire.impact_candidates` **−48.4%**、`Battle.actor_visible_to` 含子 **−33.5%**、`AlliedAbilities.frozen` **−24.4%**、`Building._animation_draw_needed` **−13.7%**、`UnitSelectionOutline.capture_active` 自耗 **−9.5%**；**Release 无头** 录得 **1.0×（同载 `otherCPU 15.4%` vs `15.1%`）`39.41 → 42.84 FPS`（+8.7%）**、**P50 `17.87 → 15.40 ms`**（突破 60 FPS 预算线）、慢帧 `52.6% → 47.3%`、`449` 步 / `60.00s`；**1.5×** 在偏忙窗（`otherCPU 17.6%`）达 **`32.63 FPS`**（较 O170 `30.90` 提升，P50 `29.48 → 24.75 ms`、`447` 步 / `89.45s`），在清净窗（`otherCPU 10.9%`）达 **`38.97 FPS`** / P50 `18.55 ms` / P95 `54.04 ms` / 慢帧 `37.6%` / `449` 步；有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续继续深挖 `HouseAI`/`Unit._draw`/迷雾/瞬发弹等热点后执行，详见 [SESSION_2026-12-02_PERF_BATCH_O171_O176.md](iron_tide/docs/memory/SESSION_2026-12-02_PERF_BATCH_O171_O176.md) 与 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O176.md](iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O176.md)。

- 修复 **SLG 战区热驻留来回放大掉半速与物理帧率串台、非 YR 老扩展单位 2× 超速、普通对局读档未保留倍速，并优化步兵步行动画步频（保留原版步兵移速数值不变）**（[battle_frame_pacing.gd](iron_tide/scripts/world/battle_frame_pacing.gd)、[battle_screen.gd](iron_tide/scripts/screens/battle_screen.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[battle_clock.gd](iron_tide/scripts/rules/battle_clock.gd)、[battle_snapshot.gd](iron_tide/scripts/save/battle_snapshot.gd)、[battle_saves.gd](iron_tide/scripts/save/battle_saves.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)）：
  - **根治 SLG 热驻留时钟与物理帧率异常**：`BattleFramePacing` 升级为跨实例共享全局引擎基准与活跃引用计数，补齐 `suspend()` / `resume()` 使退回大世界与预热后立刻还原 `60 Hz / 8 steps / physics_interpolation=false`，热恢复进入战区时再切回 `15 Hz / 1 step`；`grand_sector_runtime.gd` 在 `hot_suspend()` 中保存当前战区倍速并挂起帧率器，在 `hot_resume()` 中恢复 `BattleClock.set_speed(...)`、刷新 HUD 倍速按钮、恢复战区战斗音乐并同步相机 `view_zoom = DEFAULT_VIEW_ZOOM (1.0)`，彻底消除预热首发战区或来回放大后掉成 `Engine.time_scale = 1.0`（全场半速）的问题；`BattleScreen._exit_tree()` 对已挂起热战区早退，彻底杜绝热池满 12 槽淘汰旧战区时把前台新战区打回半速/切回菜单音乐/改回 60 Hz 的串台 Bug。
  - **保留原版步兵移速并修正步行动画步频**：严格保留 `yr_movement.gd` 原版尤复步兵移速公式与数值，将 `Unit.WALK_STRIDE` 由 `60.0` 调整为 `34.0`，改善尤复速度 4 档（1×）下大兵/动员兵与重装大兵步行动画慢动作观感。
  - **修复老扩展单位 2× 超速与读档倍速丢失**：`BattleClock.native_seconds_speed()` 补齐非 `ra2` 单位覆盖，使 `data/units.json` 全部 14 个老扩展/老阵营单位（`soviet_*` / `empire_*` / `swarm_*`）按 `NORMAL_SCALE = 2.0` 归一并兼容旧档 `rebase_restored_movement()` 自动重基准；普通对局存档 `context` 增量记录可选字段 `battle_speed`（向后兼容旧档），读档自动恢复存档时的战场倍速与 HUD 显示。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过专项回归 **75 / 75**（覆盖 SLG 预热/首次与二次热恢复保留倍速与 1.0 视距/13 战区热池淘汰零串台、14 个老扩展单位 1× 归一与旧档重基准、1.5× 存读档恢复及原版步兵移速不变，0 失败 0B stderr）、`yr_movement_regression` **288 / 288**、`battle_clock_regression` **622 / 622**、`battle_speed_settings` **22 / 22** 与 `warzone_grand_world_regression` **55 / 55**（合计 **1,062 / 1,062** 全绿）；有头实机 SLG 来回缩放与步兵步行动画观感待试玩确认，详见 [SESSION_2026-12-02_SLG_CLOCK_INFANTRY_PACE_FIX.md](iron_tide/docs/memory/SESSION_2026-12-02_SLG_CLOCK_INFANTRY_PACE_FIX.md)。

- 全面排查并修复 **全部 6 关尤复战役（盟军 01/02/07、苏军 01/02/07）的语音叠播、字幕错位与引导播片衔接问题**（[deja_vu.gd](iron_tide/scripts/world/deja_vu.gd)、[allied_first.gd](iron_tide/scripts/world/allied_first.gd)、[allied_first_field_driver.gd](iron_tide/scripts/world/allied_first_field_driver.gd)、[allied_finale.gd](iron_tide/scripts/world/allied_finale.gd)、[time_shift_events.gd](iron_tide/scripts/world/time_shift_events.gd)、[hollywood_mission.gd](iron_tide/scripts/world/hollywood_mission.gd)、[head_games.gd](iron_tide/scripts/world/head_games.gd)、[ra2_sfx.gd](iron_tide/scripts/core/ra2_sfx.gd)、[hollywood_film.gd](iron_tide/scripts/ui/hollywood_film.gd)、[deja_vu.gd](iron_tide/tests/deja_vu.gd)、[campaign_voice_and_guidance_regression.gd](iron_tide/tests/campaign_voice_and_guidance_regression.gd)）：
  - **苏军 02《似曾相识》单通道 FIFO 队列 + 墙钟校准**：重构 `_play_voice()` 为唯一节点 `DejaVuVoiceController`（复用单个 `AudioStreamPlayer` + FIFO 排队，消除原 `queue_free()` 同帧重名自动改名导致的并发叠音），将 `&"deja_vu_voice"` 纳入 `Ra2Sfx.CAMPAIGN_VOICE_GROUPS` 与普通 EVA/过场 CG 自动互斥；简报阶段改按 `BattleClock.control_delta(delta)` 真实墙钟推进并按实际 WAV 时长校准为 `0.4 / 2.6 / 4.8 / 7.0 / 18.1 / 25.3 / +6.0`（总计 31.3 墙钟秒、每句自然停顿约 `0.5s`），根治原 `BattleClock.NORMAL_SCALE = 2.0` 折半压缩成 10.75s 导致 5 条语音连环撞车与倍速抢跑，`op 11` 目标文案改走消息栏且跳过简报即时停音清队。
  - **公共播片衔接与独立音轨权威时钟**：`HollywoodFilm.finish()` 在 `queue_free()` 前先改名 `_ClosingHollywoodFilm` 立即让出 `"HollywoodFilm"` 节点名，消除连续播片（如 `S07_F00E → S07_P01E`、`A01_F00E → A01_P01E`）同名竞争；`_has_radio_audio()` 扩展覆盖全部独立音轨影片（补齐苏军 01 `S01_P01E` 等），视频先结束时不提前截断独立音轨且缺 `_hold.png` 时零报错。
  - **全局 EVA 防误删、防倒序与全战役开口同步字幕**：修复 `Ra2Sfx._queue_eva()` 清理队列时不再误删更高优先级（`pri=4`）战役剧情语音；新增 `drop_queued_eva()`，触发 `EVA_BattlefieldControlOnline` 时自动清除队列中过时的 `EVA_EstablishBattlefieldControl`，根治盟军 07《脑死》与盟军 01 倒序补播；盟军 01 `AlliedFirstVoice` 改为复用唯一固定播放器并立即调用 `Ra2Sfx.sync_eva_hold()` 消除同帧叠音泄漏；盟军 02/07、苏军 01/07 全部接入开口瞬间回调 `on_start` 同步弹出电台字幕，且苏军 01/07 剧情语音统一 `wait_for_current = true` 不再腰斩在播语音。
  - **速度无关底座（兼容未来任意基准速度与动态变速）**（[battle_clock.gd](iron_tide/scripts/rules/battle_clock.gd)、[field_radio.gd](iron_tide/scripts/ui/field_radio.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[SKILL.md](iron_tide/docs/skills/yr-campaign-porting/SKILL.md)）：新增 `BattleClock.media_delta(delta)` 统一提供 1:1 真实墙钟换算；`HollywoodFilm` 补齐 `maxf(0.001, Engine.time_scale)` 除零保护与每帧实时补偿；`FieldRadio` 新增 `transmit_synced()` 与 `HUD.show_voice_transmission()` 供全 6 关开口回调使用，高倍速下新语音开口立即平滑替换已说完的旧语音字幕绝不积压（同时完整保留 `transmit()` 多段文字排队），并已将多倍速语音/引导规范写入战役移植技能门槛。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增跨战役专项 `campaign_voice_and_guidance_regression` **21 / 21**（含 `time_scale=0.5..6.0` 全矩阵与简报中途 `0.5×~3.0×` 动态变速验证）、`tests/deja_vu.tscn` 5 组 **91 / 91**（`--natural-opening` **29/29**、`--cg-replay` **15/15**、`--cold-gap` **5/5**、`--seed-save` **35/35**、`--cold-save` **7/7**）、`allied_first_playable` 默认 **30 / 30** + `--closing` **30 / 30**、`allied_finale_playable` **105 / 105**、`head_games --media` 全通，及 `yr_opening_live --skip` 全 6 关开场均 `usable=true / command=true / skip_layout=true`（0 失败 0 脚本报错）；有头真实声卡实听观感待试玩确认，详见 [SESSION_2026-12-02_CAMPAIGN_VOICE_AND_GUIDANCE_AUDIT.md](iron_tide/docs/memory/SESSION_2026-12-02_CAMPAIGN_VOICE_AND_GUIDANCE_AUDIT.md)。

- 将单机 SLG《铁潮：战区指挥》升级为 **V9 · 108 战区斜视角全息科技沙盘 + 进入 SLG 专属加载界面（消除小地块二次加载）+ 回归方案 A 科技感多格走格子**（[grand_world_map.gd](iron_tide/scripts/warzone/grand_world_map.gd)、[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_sector_minimap.gd](iron_tide/scripts/warzone/grand_sector_minimap.gd)）：
  - **108 块可走格子超大大陆（`12×9`）**：从旧 `6×4 = 24` 格大幅扩容至 `12×9 = 108` 块战区，划分极北霜原/高科月面、中北绿野河谷、中央决战走廊、东岸工业重镇与南域荒漠海湾五大剧场地带，108 块战区拥有不重复中文地名，零冗余复用 33 套原版红警 1v1 与多人地图（含 46 块多人战区，100% 通过 `SkirmishHouses.valid()`），升级至 `SAVE_VERSION = 4` / `90` 回合上限并匹配 6 级指挥官军衔阈值。
  - **进入 SLG 专属全息加载界面 + 消除小地块二次加载**：新增 `GrandLoadingOverlay`（`CanvasLayer layer=90`）在进入 SLG 时按 4 阶段分帧一次性预热 `battle.tscn` 模板、全部 33 套原版预览图与 19 项共享特效、全量 `NativeMaps.data()` 地形格网及前线贴图，并在开局部署/读档时直接将首发「霜港总指挥部 (`s_0_4`)」与已探索核心战区静默无闪屏预实例化入热驻留池；同步将热驻留池上限由 `3 → 12` 并新增空闲帧后台静默预热新探索小地块队列，彻底消除进入小地块的二次加载。
  - **保留 2.5D 斜视角全息台 + 回归方案 A 科技感多格走格子与 108 格全图雷达**：完整保留斜视角 2:1 等距科技沙盘台底座与全屏 360° 雷达背景 Shader，新增台面科技经纬微网格、多步 BFS 可达战区发光科技框与步数标牌（`⚡ N格` / `? 探N格` / `⚔ N格`）、悬停/拖拽沿最短多格路径绘制宽幅发光科技道床+定向高速流动能量光粒+跳点菱环、方案 A 多格流光行军弧与选中战区四角精密光学取景角标；画布右上角新增可点击/拖拽一键跳镜的 **108 格全图战略雷达小地图**。
  - **进出小地图全息光学渐变 + 雷达小地图柔和渐隐融入**（[warzone_sector_transition.gdshader](iron_tide/shaders/warzone_sector_transition.gdshader)）：新增顶层 `GrandTransitionLayer`（`layer=85`）双段墙钟驱动径向光学渐晕与镜头推进/回拉过渡（进图 `0.21s` 推近合拢→无痕唤起热驻留→`0.25s` 落焦显影；退图 `0.18s` 拉远合拢→无痕挂起→`0.24s` 沙盘回拉显影），彻底消除进出小地图的硬切闪屏；右上角 108 格战略雷达小地图改为默认半透融入（`alpha 0.50`）+ 悬停丝滑渐显（`0.98`）、4 层外扩柔光晕、14 段垂直渐变底板与四角科技 L 角标，右侧 `4×3` 交互式小地图同步补齐四边内羽化暗角渐变。
  - **根治派遣生效时机、分流碎片/超限、来回放大缩小穿透及打小地图 4 类核心 Bug**（[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)）：
    - **派遣立刻生效（派走绝不再留本地能动）**：新增 `pending_departed_units`、`queue_sector_departures()` 与 `GrandSectorRuntime.apply_pending_departures()`，部队派遣或分流离开时当场同步从出发地无损快照与热驻留真实战场中真实撤离（并清掉遭遇战默认白送非矿车兵力、消除默认 4×3 幽灵图标），实测全军派离后本地战斗单位瞬间 `8 → 0`（仅留矿车），彻底杜绝本地残留与刷兵复制。
    - **原子分流、每回合分流次数上限与同区合编**：分流面板严格绑定单支选中编队兵种上限（多队支持切换与「🔗 合编」）；新增**每回合分流次数上限**（基础每轮 `2` 次，晋升准将 ≥18 区 `+1` 至 3 次、铁潮元帅 ≥64 区再 `+1` 至 4 次，结束回合自动重置回满），防止无限拆单兵扫黑幕，超限时精准拦截零碎片且右侧面板实时显示 `本轮余 X/Y 次` 并在用尽后自动置灰按钮；点击分流先进入暖金瞄准态不提前切碎，右键/Esc 取消零碎片，点击目标格一步原子按兵种均匀拆分+跨格派遣（预检可达范围防拆完走不出）+本地扣除。
    - **来回放大缩小防穿透与相机同步**：修复 `battle.gd` `zoom_camera()` 漏同步 `view_zoom` 的问题；过渡期锁死画布输入 `input_locked`，进小地图设 `450ms` 入场防穿透冷却、退回大世界设 `650ms` 退场冷却，小地图快速滚到 `0.48` 边缘先挡停 `180ms` 再下滚才退回，根治猛滚误踢与反复横跳。
    - **打小地图核心修复**：每个热驻留 `GrandSectorRuntime` 持久化 `_saved_skirmish_config`，`hot_resume()` 第一时间恢复专属 `BattleRequest` 势力表，根治 1v1 与 2v2/4 人热驻留来回切换的敌我阵营串台；修复 `hud.gd` `_leave()` 在 SLG 小地图点暂停退出误跳遭遇战大厅 `lobby.tscn` 的问题，改为安全无损返回大世界；补齐已解放热驻留战区彻底停 AI 与我军全灭败北提示。
  - **深度暗雷复查与炫酷战略玩法再升级（2×2 战略超武矩阵 + 大世界闪电突袭快攻 + 邻接补给链连携 + 电影级特效）**（[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)）：
    - **暗雷 Bug 全量清零**：修复热驻留淘汰后带快照冷读重载漏刷 `pending_injected_units` 增援的暗雷；修复战区全灭沦陷时未重置 `liberated` / `superweapon_hp_ratio` 的状态残留；修复战区全灭或突袭战损后 `selected_army_id` 悬空导致后续指令失效的问题；拓宽战区顶栏 `GrandSectorTopBar` 至 `[-410, 410]` 防长提示裁切退出按钮；确保大世界闪电突袭胜利解放后自动淘汰该区旧敌军热驻留缓存。
    - **右侧 2×2 战略超武矩阵与电影特效**：在原「📡 卫星扫图 (`1⚡`)」「☄ 轨道轰炸 (`2⚡`)」基础上，新增 **「🌀 超时空跃迁 (`2⚡`)」**（全图已探索坐标任意跨 108 格瞬移编队、不耗移动格且出发地同步撤离，带瞄准量子连线与双层电青蓝超时空旋涡+高频雷弧特效）与阵营专属终极超武 **盟军「⚡ 闪电风暴 (`3⚡`)」 / 苏军「☢ 战术核弹 (`3⚡`)」**（直削敌区守军至 `35%` 残血并直接粉碎该区正在集结的下回合敌袭预警，带暗紫积雨云 6 道锯齿高压落雷 / 核弹俯冲白金核闪光+蘑菇云柱+3 层赤橙热浪冲击波电影演出）。
    - **大世界「⚔ 闪电突袭快攻」与「🔗 邻接补给链连携」**：右侧新增闪电突袭快攻按钮（实时预演胜率与双方战力），大地图直接发射 8 发双向抛物线曳光炮弹+连续爆炸火球结算战果，大捷立刻解放发赏金、弹 3 选 1 奖励并触发斜菱形翠绿→暖金全息解放脉冲波，激战削敌 `35%` 并实时回写战损；每解放 1 座四邻己方战区自动形成 **🔗 补给链连携**（单区产矿 `+10%`，最高 `+40%`），鼓励玩家连片推进构筑钢铁补给走廊。
  - **彻底移除右侧大块侧栏 + 回归最初「真 3D 透视接斜不规则区块大沙盘」视觉与布局**（[grand_world_3d_stage.gd](iron_tide/scripts/warzone/grand_world_3d_stage.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[grand_sector_minimap.gd](iron_tide/scripts/warzone/grand_sector_minimap.gd)）：
    - **真 3D 透视接斜不规则战略大沙盘（告别发糊缩略方砖与粗橙蓝菱形大框！）**：新建轻量级原生 3D 舞台 `GrandWorld3DStage`（`Camera3D` `fov=42°` / `pitch=50°` 真实近大远小纵深透视），内置深海蓝广袤海面、多剧场宏大高原大陆、9 块错落旋转的不规则高原台地、6 条斜切交错的发光浅蓝立体大河水系、3D 多峰雪顶山脉、108 处 3D 立体深灰黑战争迷雾云团与已探索战区 3D 发光圆台/微缩基地/旋转选中金环；为 108 战区赋予确定性有机错落坐标 `sector_xz()` 与 Voronoi 不规则区块最近邻拾取，彻底消灭横平竖直棋盘感、发糊方砖贴图和粗大橙/蓝菱形大框，改以清爽翠绿安全斜公路、赤红带定向箭头进攻路（公路中点标 `可进攻`/`跨N格行军` 小标签）、呼吸靶环及自动错开零重叠的横排红蓝战术兵牌呈现。
    - **零右侧大块 · 最初满屏悬浮 + 底部窄幅指挥坞 UI**：彻底删除旧 372px 右侧大块 `GrandSidePanel`，改为 **顶部全宽极简单行 HUD** + **左上角紧凑半透「战略指令 ⚡」浮卡（`GrandPowersPanel`，竖排卫星扫图/轨道轰炸/超时空跃迁/阵营超武/空降 MCV）** + **右上角 108 格战略雷达** + **地图中央动态避让并贴合选中战区的细长「悬浮操作快捷条」（`GrandSectorActionBar`，集成进图/闪电突袭/对半分流/选兵分流/合编/增援）** + **底部全宽低矮指挥坞（`GrandBottomDock`，高 116px，左区机动编队卡与 `下一可动(Tab)`、中区 136×90 迷你交互小图与选中编队红警 Cameo 兵种卡片横排带点 `+/-` 选分流、右区方正「结束回合 · 推进战局」大按钮及正上方紧凑副官条）**。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression` **76 / 76**（0 失败 0 报错，完整覆盖真 3D 透视接斜沙盘挂载、满屏无右侧大块新布局、每回合分流次数上限、全量超武/快攻/连携与防白嫖/全局科技中继）、`warzone_v7_macro_regression` **34 / 34** 与 `main_menu_ui_regression` **70 / 70**（合计 **180 / 180** 全绿）；有头实机真 3D 接斜沙盘与不规则区块观感、悬浮快捷条避让定位与底部兵种卡片排版待试玩确认，详见 [SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md](iron_tide/docs/memory/SESSION_2026-12-02_WARZONE_V9_108_SECTORS_LOADING_TECH_GRID.md)。

- 新增并全链路实装 **第六对盟苏双阵营新英雄——盟军坦克杀手「钨锋」（`TNKD`）与苏联防爆工兵「燃芯」（`TERROR`，绝不自杀）**（[tungsten_model.mjs](ra2pipe/tungsten_model.mjs)、[hero_pair6_pbr.gdshader](iron_tide/shaders/hero_pair6_pbr.gdshader)、[tungsten_art.gd](iron_tide/scripts/units/tungsten_art.gd)、[sparkcore_art.gd](iron_tide/scripts/units/sparkcore_art.gd)、[tungsten_hero.gd](iron_tide/scripts/units/tungsten_hero.gd)、[sparkcore_hero.gd](iron_tide/scripts/units/sparkcore_hero.gd)、[pair6_reinforcements.gd](iron_tide/scripts/rules/pair6_reinforcements.gd)、[progression_expansion_3_heroes.json](iron_tide/data/progression_expansion_3_heroes.json)、[pair6_card_demo.gd](iron_tide/scripts/ui/pair6_card_demo.gd)、[academy.gd](iron_tide/scripts/rules/academy.gd)、[hero_loadouts.gd](iron_tide/scripts/rules/hero_loadouts.gd)、[hero_progression.gd](iron_tide/scripts/ui/hero_progression.gd)、[hero_field_stories.gd](iron_tide/scripts/expedition/hero_field_stories.gd)、[expedition_hero_chronicles.json](iron_tide/data/expedition_hero_chronicles.json)）：
  - **高精 PBR 金属高光、AI 贴纸与动态发光特效**：盟军「钨锋」以 **25,832 / 27,896 面** FutureTech 硬表面 PBR 离线烘焙 2×32 朝向 **256×256（2048×2048 2× SSAA）** 图集，集成 AI 拉丝白钛装甲面板纹理三平面映射与梯度法线凹凸、Clearcoat 陶瓷金属高光、Procedural Studio IBL 天空/地平线镜面反射、局部冰青等离子辉光反照、双半径冰青 Bloom 发光 + 实时金属扫光与 12 阵营色重映射，并还原前后分体斜切侧裙、6 对 5 螺栓负重轮、3 道香槟金加速环、开放分体双轨电磁炮实时跳跃电弧与炮口三重加速发光环/精校十字星芒、车尾金百叶与 7 根冰青聚变冷排、车顶实时冰青全息瞄准雷达扇形光幕及双姿态白钛装甲液压驻锄旋转磁力光晕；苏联「燃芯」保留原版流畅 `TERROR` SHP 双腿动画与 2× 细节页，分层挂载 **6 件 256px AI 写实锐化金属高光透明 PNG 贴纸**（正/背面暗铁战损胸甲+双大肩甲+绕肩焦铜高压管+苏联红耐火大衣、三联焦铜热核炸药背囊、战损弧形防爆推盾、红星橙镜防爆焊盔、铜箍定向爆破筒），并实装热核罐螺旋热丝发光与升腾火星粒子、熔橙护目镜双层辉光、爆破筒炽热炮口光晕与火花、钢盾观察窗橙光与双层焦橙-白金热能防护弧及脚下暖橙蓄能环。
  - **机制、双路径解锁、方案 B 出场与完整配套**：彻底移除英雄燃芯自杀逻辑，改为 2.6 格安全定时炸药包、致命/低血「活体自爆脱壳」原地甩背囊大自爆后跃保 ≥30%/40% 血 + 2.5s 隐匿与 W「定向冲爆」举盾贴脸核爆后翻无伤；钨锋实装「冷锋伏击」「稳态驻锄」双 5 级天赋、W「贯穿钨箭」与被动「冷膛校表」；军校解锁采用双路径任一达成（`5 TNKD` 或 `20 盟军地面战斗载具`；`5 TERROR` 或 `30 苏联战斗步兵`）；遭遇战采用德国 `GAWEAP`/古巴 `NAHAND` 直出与盟军 `GAWEAP+GAAIRC+3 车`/苏联 `NAHAND+NARADR+5 兵` 方案 B 增援；同步补全独立英雄装备槽、2 份英雄契约 + 4 张终极卡（含 Auto W 接入）、军校与契约全套可播放动画演示及肉鸽远征招募支线（《最后一格刻度》《还剩三秒的闹钟》）、羁绊对话与各 3 章独立个人故事。
  - **统一英雄头像与驾驶员 NPC 头像体系**（[hero_portraits.gd](iron_tide/scripts/ui/hero_portraits.gd)、[manifest.json](iron_tide/assets/ui/heroes/manifest.json)、`assets/ui/heroes/tnkd.png`、`tnkd-driver.png`、`terror.png`）：按现有英雄 1:1 规格（`300×240` 5:4 圆角相框 + 半透明渐暗名牌条 + 居中黑描边粗白中文名）重制「钨锋」「燃芯」电影级写实主头像并清理旧正方形临时头像，同时新增「钨锋」FutureTech 德军王牌车长人车同框驾驶员 NPC 头像 `tnkd-driver.png` 并接入 `DRIVER_IDS`（完成任意一章同行委托获胜后解锁，支持在军校一键切换载具/驾驶员头像）。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 解析/导入报错；私密隔离桌面真实 GPU 端到端回归 `pair6_heroes_regression.tscn` **69 / 69 全绿、0 失败、0 SCRIPT ERROR**，覆盖双路径解锁、统一 `300×240` 主头像与钨锋驾驶员 NPC 头像解锁切换、4 国方案 B 增援、双英雄战斗与燃芯绝不自杀/脱壳保命、双 Auto W、真实玩家界面打开全部演示并切换等级、肉鸽远征入队流程及 2332×1312 真实草地战场多色/多姿态近景截屏目检；完整人工手操长局节奏与多人遭遇战数值平衡待实机试玩确认，详见 [SESSION_2026-12-01_PAIR6_TUNGSTEN_SPARKCORE.md](iron_tide/docs/memory/SESSION_2026-12-01_PAIR6_TUNGSTEN_SPARKCORE.md)。

- 完成战场主干热点性能优化第三十批（`O165–O170`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标、每渲染帧最多 1 物理步与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化，严格判退还原 2 项负收益尝试）：
  - **深度排序静止地面快路与无桥面早退（O165）**（[path_service.gd](iron_tide/scripts/world/path_service.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)）：`PathService` 新增 `has_any_decks()` 避免无桥面地图舰船每帧白跑 `near_deck`；`Unit` 增加实例整型字段 `_depth_epoch` / `_depth_z` 并在 `NOTIFICATION_LOCAL_TRANSFORM_CHANGED` 顺手标脏，使 `Battle._update_depth_order` 对静止普通地面单位直接跳过投影与 C++ `z_index` 读写（ABBA **−7.03%**；外部字典缓存方案 `+9.75%` 已判退）。
  - **扩展系统键掩码精确门控与零查表快路（O166）**（[progression_expansion_2.gd](iron_tide/scripts/units/progression_expansion_2.gd)、[unit_expansion_idle.gd](iron_tide/scripts/units/unit_expansion_idle.gd)）：`ProgressionExpansion2.tick` 先单遍扫描生成 `_V2_KEY_BITS` 位掩码门控 6 大子模块（ABBA **−44.82%**；粗放 `s.size() > 1` 门控 `+5.56%` 已判退）；`UnitExpansionIdle.try_tick_with_state` 用直判 `MGTK`/`TTNK` 替代 `MetaProgress.talent_options(uid)` 查表并补齐 `sz==6/0` 快路。
  - **物理滑动零碰撞快路（O167）**（[unit.gd](iron_tide/scripts/units/unit.gd)）：查实满编 85% 移动单位整步零碰撞且 `move_and_slide()` 耗时为 `test_move()` 的 4.8 倍；在 `_slide_across_bridge_layers` 内以 `test_move(..., safe_margin, true)` 检测零碰撞且无上帧碰撞残余时直接更新 `position`，跳过 `_traffic_collision_exceptions` 与 `move_and_slide()`，并在真碰撞路径改用 `_team_by_slot` 与 `has_any_decks()`（ABBA `diffs=0, max_err=0.000000` **−5.52%**，去重整合版净赢更大）。
  - **可见性槽位直连与 `pre_cells` 预取、朝向去 `sqrt` 与冻结门控及血条叠层外层门控（O168–O170）**（[battle.gd](iron_tide/scripts/world/battle.gd)、[skirmish_tactics.gd](iron_tide/scripts/world/skirmish_tactics.gd)、[skirmish_operations.gd](iron_tide/scripts/world/skirmish_operations.gd)、[minimap.gd](iron_tide/scripts/ui/minimap.gd)、[attack_target_outlines.gd](iron_tide/scripts/ui/attack_target_outlines.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[auto_w.gd](iron_tide/scripts/units/auto_w.gd)、[ra2_art.gd](iron_tide/scripts/core/ra2_art.gd)、[unit_status.gd](iron_tide/scripts/ui/unit_status.gd) 等 18 脚本）：7 处高频调用改直连 `actor_visible_to_slot` 并在循环外预取 `pre_cells`（ABBA **−25.55%**）；`RA2Art.facing_index` 利用尺度不变性移除 `sqrt`/除法并缓存轴数组（ABBA **−13.34%**），8 处高频 `AlliedAbilities.frozen` 加 `_frozen_candidates.is_empty()` 门控（ABBA **−40.97%**），`Unit.is_air_target` 改用 `_sk_len`；`Battle._draw_hp_overlay` 外层门控跳过 77.2% `UnitStatus.draw_world` 与 54.1% `Unit.draw_hp_bar` 并补齐 `_fast_empty_world_status` `sz==4/6/0`。
  - **验证范围与 30s 开启 Auto W 实测对账**：隔离工程 18 套官方无头回归 100% 全绿（原 16 套 **70,357 / 70,357**，含 `yr_movement_regression` **284/284** 逐位一致与 `passing_traffic_regression` **872/872**，加 `ai_dispatch_regression` **29 / 29** 与 `expansion_dispatch_regression` 0 错）；全部 18 个改动脚本已精准同步生产仓库且零解析错误（生产仓当前仅存并行开发中的 `sparkcore_art.gd:170` 临时编译错误未触碰）；3 场 30s 开启 Auto W 串行满编压测全部 0 报错——**原生 1.5×** 由 `13.55 → 13.94 FPS`（P95 **`112.37 → 109.68 ms`**、P99 **`148.51 → 141.44 ms`**、物理步 `383 → 398`、模拟推进 `76.60s → 79.66s`、`otherCPU 13.9%/16.9%`），游戏总自耗降至 **`49.127 ms/f`（−2.12%） / `51.719 ms/step`（−3.27%）**，逐项实证落袋：`ProgressionExpansion2.tick` 含子 **−39.4%**（`ProgressionExpansion.tick` 含子 **−18.8%**、`MetaProgress.talent_options` **−99.9%**）、`Unit._traffic_collision_exceptions` 调用 **−82.9%** / 含子 **−64.0%**（`_slide_across_bridge_layers` 含子净降 **−13.8%**）、`Battle.actor_visible_to` 包装调用 **−66.6%**（`actor_visible_to_slot` 含子 **−8.2%**）、`AlliedAbilities.frozen` 调用 **−49.7%** / 含子 **−65.3%**、`Unit.is_air_target` 自耗 **−32.3%**、`RA2Art.facing_index` 含子 **−10.2%**、`Battle._update_depth_order` 自耗 **−8.5%**、`Battle._draw_hp_overlay` 自耗 **−9.2%** / 含子 **−6.6%**（`UnitStatus.draw_world` 调用 **−32.7%**、`Unit.draw_hp_bar` 调用 **−24.9%**）；**Release 无头** 在同档宿主机偏忙窗（`otherCPU 15.1%–16.4%`）录得 **1.5× `30.90 FPS`**（较 O164 `29.49` 回升，P50 `35.84 → 29.48 ms`、P95 `68.47 → 62.23 ms`、P99 `99.36 → 82.13 ms`、`449` 步 / `89.93s`）、**1.0× `39.41 FPS`**（P95 `54.06 → 53.53 ms`、P99 `77.13 → 71.27 ms`、`449` 步 / `60.01s`；不与 O158 极静窗跨载硬比）；安静窗口 Release 复测与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续削峰后执行，详见 [SESSION_2026-12-01_PERF_BATCH_O165_O170.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O165_O170.md) 与 [SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O170.md](iron_tide/docs/memory/SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O170.md)。

- 完成战场主干热点性能优化第二十九批（`O159–O164`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标、每渲染帧最多 1 物理步与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化，严格判退还原 5 项负收益尝试）：
  - **迷雾建筑记忆零查表与小地图矿石 O(1) 增量刷新（O159）**（[fog_building_memory.gd](iron_tide/scripts/world/fog_building_memory.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[resource_node.gd](iron_tide/scripts/world/resource_node.gd)、[minimap.gd](iron_tide/scripts/ui/minimap.gd)）：`FogBuildingMemory.publish` 改用内联 `PackedByteArray` 查表免 `records.keys()` 分配（ABBA **−80.17%**）；新增 `radar_ore_struct_revision` / `radar_ore_dirty_nodes` 与 `_ore_index_by_id` 原地增量更新采空/重生矿石，避免单格矿变动触发全图 1,006 矿石重建（ABBA **−99.96%**），并升级 `MiniMap._draw` 为整数友方槽位与无幻影迷雾快路（ABBA **−4.57%**）。
  - **轮廓直连缓存、同帧宽度复用与 `ShpDetail.draw` 穿透直绘（O160）**（[unit.gd](iron_tide/scripts/units/unit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[unit_selection_outline.gd](iron_tide/scripts/ui/unit_selection_outline.gd)、[shp_detail.gd](iron_tide/scripts/core/shp_detail.gd)、[attack_target_outlines.gd](iron_tide/scripts/ui/attack_target_outlines.gd)）：`Unit`/`Building` 直连强类型 `_selection_outline` 并调 `begin_known`，`UnitSelectionOutline` 复用同帧视口宽度与 `capture_active()`，`ShpDetail.draw()` 在无时空视觉与水位下方直接穿透直绘消除 `draw_region()` 中转（ABBA **−69.31%**）。
  - **`Battle.actor_visible_to_slot` 零字符串查表、`_refresh_target` 预筛与技能重算原位门控（O161–O162）**（[battle_request.gd](iron_tide/scripts/autoload/battle_request.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)）：`BattleRequest` 维护 `_team_by_slot` 整型队伍表，`Battle.actor_visible_to_slot` 消除热路径字符串查表/比较（ABBA **−49.66%**），`Unit._refresh_target` 前置死活/距离平方/`def_gate`/`reject_air` 预筛（ABBA **−1.87%**）；`Unit._tick_skills` / `_recompute_bonuses` 原位门控无 `progression_v2` 的 `E2` 与无游隼在场的 `ORCA`/`BEAG`（ABBA **−7.04%**）。
  - **建筑低电槽位直连、空目标短路与战术参战判定快路（O163–O164）**（[battle.gd](iron_tide/scripts/world/battle.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[skirmish_tactics.gd](iron_tide/scripts/world/skirmish_tactics.gd)）：`Battle._update_power` 原地更新电网引用并新增 `side_power_low_slot`，`Building` 缓存 `_blackout_key` 并在常规图直连槽位判低电（完整保留苏军第七关分翼电网）、过滤仅含 `progression_v1` 的 `s_special` 且前置 `attack_target != null`（ABBA **−50.02%**）；`Unit` 预存 `_has_deploy_building` 配合 `SkirmishTactics.fighter` 的 `_SF_WEAPON_MOD` 位掩码快路跳过重复 `deploy_building_id()` 与 `_active_weapon()`（ABBA **−26.78%**）。
  - **验证范围与 30s 开启 Auto W 实测对账**：隔离工程 18 套官方无头回归全绿（原 16 套 **70,357 / 70,357** + `ai_dispatch_regression` **29 / 29** + `expansion_dispatch_regression` 0 错，零新增脚本报错）；11 个改动脚本经逐文件 diff 精准同步至生产仓库且隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` `EXIT=0`、0 报错；3 场 30s 开启 Auto W 串行满编压测全部 0 报错——**原生 1.5×** 在宿主机 `otherCPU` 升至 `18.4%`（高于 O158 +12.1pp）背景下仍逆势提升至 **`13.55 FPS`**（O158 `12.04`，`+12.5%`）、物理步 `355 → 383`、游戏总自耗 **`58.016 → 50.193 ms/f`（−13.48%） / `59.160 → 53.469 ms/step`（−9.62%）**，逐项实证落袋：`Building._process` 自耗 **−21.9%** / 含子 **−15.2%（省 1.055 ms/f）**、`Building._valid_weapon_target` 调用 **−81.6%**、`ShpDetail.draw_region` 调用 **−81.5%** / 含子 **−82.5%**、`MiniMap._refresh_ore_sources` 单步 **−93.8%** / `MiniMap._draw` 含子 **−30.2%**、`FogBuildingMemory.publish` 含子 **−60.4%**、`Unit._recompute_bonuses` 调用 **−43.3%**、`Unit.deploy_building_id` 调用 **−91.1%**、`SkirmishTactics.fighter` 含子 **−25.2%**；两场 Release 无头压测恰逢宿主机偏忙窗口（`otherCPU 17.3%/18.0%` 峰值 `56.9%` 与 `16.7%/17.7%`，较 O158 极静窗高 +10pp），录得 1.5× `29.49 FPS` / P95 `68.47 ms` / `446` 步、1.0× `40.47 FPS` / P95 `54.06 ms` / `448` 步（不与 O158 极静窗跨载硬比，对照同偏忙 O152 1.5× `26.08 FPS` 稳步提升）；安静窗口 Release 复核与有头全画质 1× 60 / 1.5× 30 FPS 正式验收待后续持续削峰后执行，详见 [SESSION_2026-12-01_PERF_BATCH_O159_O164.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O159_O164.md) 与 [SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O164.md](iron_tide/docs/memory/SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O164.md)。

- 修复 **Auto W 在尤复速度 4（`BattleClock.NORMAL_SCALE = 2.0`）下轮询变慢及“即将开火类”W 技能高频漏检** 问题，并同步完成 **Auto W 外层与内层全链路性能优化**（[auto_w.gd](iron_tide/scripts/units/auto_w.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[auto_w_regression.gd](iron_tide/tests/auto_w_regression.gd)、[auto_w_maneuvers_cases.gd](iron_tide/tests/auto_w_maneuvers_cases.gd)）：
  - **修正限频基准与 `firing_soon` 窗口**：`AutoW.tick()` 改为按玩家倍速 `think_divisor() = maxf(1.0, Engine.time_scale / BattleClock.NORMAL_SCALE)` 限频并新增单速静态时钟缓存，消除 `1×` 正常速度被误当 2× 限流导致 4 物理步（`0.533` 规则秒）才检查一次的延迟，`1×` / `1.5×` 在 15 Hz 逻辑下恢复为每 2 物理步（`7.5 Hz` 墙钟）响应；新增 `firing_window()` 覆盖完整轮询周期并同步接入单位、天启 `R3APOC` 及防御建筑/驻军 `ap_focus_fire`，消除集火、双炮、电弧链、额外齐射、防空扇幕、曳光标记、哨位、镜像、双星、压舱、观察线、牵引弹头等开火前错峰漏判。
  - **外层与内层零回归性能优化**：外层 `unit.gd` 经典模式直门控跳过 `_AUTO_W.tick()`，常量化 `StringName` 元数据键，对无技能非装载单位免进 `evaluate()`；内层为 `Unit` 增加防脏 W 槽位 O(1) 缓存并前置 `ability.active_left > 0.0 or ability.cd_left > 0.0` / `tesla_pulse.left > 0.0` 一刀跳过冷却中与持续中单位的整套科技/偏好/冻结/供电/`ability_ready` 检查，`firing_soon()` 标量快路前置且仅对消费 `can_fire` 的扩展/战术卡调用；`contact_cells()` 改用 `world._units_for_side()` / `world._buildings_for_side()` 仅装敌对地面活体目标与整型格子键，新增零分配短路 `has_ground_enemies()` 供脉冲/电弧链使用，并消除 `Unit.ability_ready()` 临时数组分配。
  - **验证范围与 ABBA 实测**：115 友军 + 12 防御塔（总 360+ 单位 / 300 建筑，1.5× 15 Hz）6 轮对称 ABBA 满编对照确证行为 0 差异（120 步真实施放均 `29` 次，`ap_focus_fire` 由旧 4 步漏检 `2` 次恢复至 `4` 次），在响应提速 2 倍的同时，纯 Auto W 轮询耗时由 `473.8 us/step`（2 步未优化）直降至 **`156.9 us/step`（−66.9%，较旧 4 步慢速 `285.4 us/step` 仍反降 −45.0%）**，`contact_cells` 装桶对象 **`606 → 176`（−71.0%）**、单次重建 **`253.7 → 110.4 us`（−56.5%，较旧版 −51.0%）**；Godot 4.7.2 无头干净隔离存档实测通过 `auto_w_regression` **450 / 450**、`auto_w_benchmark_isolation` 开启态 **4 / 4** 与关闭态 **6 / 6**（0 失败，本改动零报错）；有头实战手感与并发会话收尾后全仓 30s 压测对账待后续确认，详见 [SESSION_2026-12-01_AUTO_W_TIMING_FIX.md](iron_tide/docs/memory/SESSION_2026-12-01_AUTO_W_TIMING_FIX.md)。

- 完成战场主干热点性能优化第二十八批（`O153–O158`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标、每渲染帧最多 1 物理步与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化，严格判退还原 3 项负收益 FogOfWar 尝试）：
  - **`AiUnitDispatch` 全面减负与稀疏受击/开火/弹道钩子精确门控（O153–O154）**（[unit.gd](iron_tide/scripts/units/unit.gd)、[ai_unit_dispatch.gd](iron_tide/scripts/world/ai_unit_dispatch.gd)、[projectile.gd](iron_tide/scripts/units/projectile.gd)、[progression_expansion.gd](iron_tide/scripts/units/progression_expansion.gd)）：为 `Unit` 新增 `_ai_exchange_at` 轻量浮点缓存（`-2.0` 哨兵兼容读档零查表），`AiUnitDispatch` 全面接入 `_is_ally`/`_side_slot`/`lim >> 2` 与内联强类型生存判定（ABBA **−24.01%**）；查实 `Unit._fire_shot` 表观自耗来自 `add_child(p)` 同步触发 `Projectile._ready → _explode → receive_hit`，以精确标志与 `_SN_LEIZHU_PROTECTORS`/`_SN_PROJECTILES_ROOT` 门控 15+ 个稀疏扩展受击/开火/弹道钩子并合并 `ProgressionExpansion.impact` 重复开关检查（ABBA **−88.49%**）。
  - **血条叠层外层门控、`ShpDetail` 预解析直连缓存与武器目标/桥层位掩码（O155–O157）**（[battle.gd](iron_tide/scripts/world/battle.gd)、[unit_status.gd](iron_tide/scripts/ui/unit_status.gd)、[shp_detail.gd](iron_tide/scripts/core/shp_detail.gd)、[ra2_art.gd](iron_tide/scripts/core/ra2_art.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)）：`Battle._draw_hp_overlay` 将屏外单位阵营查表推迟至粗裁之后并为 `AttackCooldownIndicator.paint` 补齐 100% 等价快路门控（ABBA **−65.51%**），`UnitStatus.world_icons` 接入位掩码与 `_cached_instance_id`（保留生产版战场血条旁不显示 Buff 图标设计）；`ShpDetail` 加载期预解析 `FrameInfo`（1 次查表替代 7 次）并给 `Unit`/`Building` 直连 `_shp_detail_refs`/`_shp_detail_prev` 纹理缓存与常规态内联绘制（ABBA **−34.01%**）；`Unit._weapon_target_valid`/`_weapon_domain_valid`/`_move_water_safe`/`_slide_across_bridge_layers` 全面位掩码与强类型化（ABBA **−13.95%**）。
  - **`BattleRequest.extensions_enabled` 布尔影子与 AI 分边桶扫描（O158）**（[battle_request.gd](iron_tide/scripts/autoload/battle_request.gd)、[house_ai.gd](iron_tide/scripts/world/house_ai.gd)、[skirmish_ai.gd](iron_tide/scripts/world/skirmish_ai.gd)、[skirmish_operations.gd](iron_tide/scripts/world/skirmish_operations.gd)）：为全游戏最高频调用函数 `extensions_enabled()` 维护 `rules_mode` 布尔影子 `_ext_enabled` 消除字符串比较（ABBA **−5.48%**）；将 `HouseAI`、`SkirmishAI`、`SkirmishOperations` 中全图 `buildings`/`units` 扫描统一改用 `_buildings_for_side`/`_units_for_side` 与内联强类型生存判定及 `_air_state_id`（ABBA **−70.02%**）。
  - **验证范围与 30s 开启 Auto W 实测对账**：隔离工程原 16 套官方无头回归 **70,357 / 70,357 全绿** + `ai_dispatch_regression` **29 / 29 全绿** + `expansion_dispatch_regression` 退出码 `0`（零新增脚本报错）；全部 13 个改动脚本精准同步至生产仓库且隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` 退出码 `0`、0 报错；3 场 30s 开启 Auto W 串行满编压测均 0 报错——**Release 无头 1.5× 首破 40 FPS 至 `41.96 FPS`**（Mean `23.83 ms` / P50 `16.60 ms` / P95 `54.24 ms` / 慢帧 `32.8%` / 满速 `450` 步 / `90.11s`）、**Release 无头 1.0× 逼近 50 FPS 至 `49.79 FPS`**（Mean `20.08 ms` / P50 `12.62 ms` / P95 `48.47 ms` / 慢帧 `39.8%` / `449` 步 / `60.08s`，注：本轮两场 Release 恰处宿主机 `otherCPU 6.9%–7.3%` 极静窗口，整帧涨幅叠加了宿主机后台负载红利）；**原生 1.5×** 虽遇回归后单核降频窗（未改参考函数普遍慢 `+12.5%～+37.9%`，表观 `12.04 FPS` / `gp_self 58.016 ms/f`），仍确证全部目标项真实工作量大幅落袋：`AttackCooldownIndicator.paint` 调用 **−99.4%（`26,597 → 160`，含子 −89.1%）**、`building_state` **−100%**、15+ 稀疏受击/开火/弹道钩子 **−98%～−100%**、`Battle.actor_alive` 调用 **−37.7%（`371,486 → 231,279`，单步自耗 −18.7%）**、`BattleRequest.extensions_enabled` 单次 **−33%（单步自耗 −21.2%）**、`SkirmishAI._try_train` 单次 **−86.6%**、`SkirmishOperations.tick` 单次 **−29.5%**、`AiUnitDispatch._begin` 单步自耗 **−13.6%**、`RA2Art.begin_detail_draw` 单次 **−9.1%**；有头全画质 1× 60 FPS / 1.5× 30 FPS 正式验收与 `shp_detail_regression` 有头渲染校验待后续收口并征得同意后执行，详见 [SESSION_2026-12-01_PERF_BATCH_O153_O158.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O153_O158.md) 与 [SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O158.md](iron_tide/docs/memory/SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O158.md)。

- 完整保留原有 4 大标志性设计思路，以高精硬表面 GGX PBR 全机身重建 **坦克杀手专属皮肤「猎隼外骨骼」（`TNKD` / `casemate_frame`）**（[tnkd_pbr.mjs](ra2pipe/tnkd_pbr.mjs)、[tnkd_neon_hd.png](iron_tide/assets/cosmetics/skins/tnkd_neon_hd.png)、[tnkd_glow.png](iron_tide/assets/cosmetics/skins/tnkd_glow.png)、[tnkd_casemate.png](iron_tide/assets/cosmetics/skins/tnkd_casemate.png)、[tnkd_rotor.png](iron_tide/assets/cosmetics/skins/tnkd_rotor.png)、[unit.gd](iron_tide/scripts/units/unit.gd)）：
  - **告别低清像素糊底与浮空贴片**：新建零外部依赖的 17,164 面 2× SSAA 硬表面建模与 GGX PBR 烘焙管线，重塑低矮前倾的暗夜钛灰/枪钢固定战斗室、6 对负重轮与金属齿纹履带、斜切重装甲挡泥板、双联前照灯、深槽引擎百叶与前掠折面「猎隼翼」金属烤漆阵营色装甲板（精确适配 12 色重映射）；`unit.gd` 在装配该皮肤时保留原版碰撞/框选包络并隐藏低清原版底图，彻底消除糊边外露。
  - **原版 4 大核心创意全面精工化**：固定重型长身管炮严格锁死原版炮口坐标，新增多面体装甲防盾、双液压制退缸、3 道钛钢+香槟金锁环与紧贴炮管交错缠绕的 4 路红蓝心跳石英光管；一体化斜置暗黑钛钢侧裙每侧嵌入 2 根三抱箍（钢带+黄铜六角螺钉）红蓝镜像呼吸灯管；车顶重构为低轮廓带遮光眉檐的青蓝镀膜双目光学测距仪；车尾以装甲整流罩、分段香槟金隔热环与静态内凹 8 叶涡轮精准衔接实时高速旋转叶轮与三股蓝白螺旋喷焰，并修正 `tnkd_rotor.png` 834 个蓝光像素防止红色阵营下叶轮内蓝光被误染偏红。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 报错；私密隔离桌面真实 GPU（RTX 5060 Ti）运行新增专项回归 [tnkd_exoframe_regression.tscn](iron_tide/tests/tnkd_exoframe_regression.tscn)（完整覆盖 32 向外形与原生炮口、固定炮室、炮管 4 路独立错拍心跳、侧裙平滑呼吸与左右红蓝镜像、红方车尾涡轮旋转与 0 红杂点蓝白螺旋喷焰及红/蓝/绿阵营色重映射）实测 **49 / 49 全绿、0 失败、0 报错**；战场动态驾驶与交火实机观感待试玩确认，详见 [SESSION_2026-12-01_TNKD_EXOFRAME_PBR_REMODEL.md](iron_tide/docs/memory/SESSION_2026-12-01_TNKD_EXOFRAME_PBR_REMODEL.md)。

- 将单机 SLG《铁潮：战区指挥》升级为 **V8 / V8.5 · 豪华 2.5D 斜视角全息科技沙盘 + 电影战略特效 + 极简副官操作 + 战地无线电事件与军衔 + 热驻留原地图零重载建造 + 大小地图部队分流**（[warzone_holo_backdrop.gdshader](iron_tide/shaders/warzone_holo_backdrop.gdshader)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[grand_sector_minimap.gd](iron_tide/scripts/warzone/grand_sector_minimap.gd)、[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)）：
  - **豪华低轨全息舰桥雷达沙盘 + 正版红警 Cameo 小图标 + 电影战略特效**：彻底告别平面表格感，全屏挂接 360° 旋转雷达扇面与经纬星尘 GLSL 背景 Shader，24 张原版红警 1v1 与 2v2/3方/4方实景图以红警经典 2:1 等距菱形全息台面呈现（深空底座、扫描椭圆环、立体发光厚度边、选中微浮 8px、一步可达相邻战区呼吸高亮与 `4×3` 斜透视大格子）；全面启用 `GameData.ra2_cameo_path()` 正版红警兵种/建筑小图标取代「2群/一装群」文字块，编队改为圆形纯图标章（右上数量丸 + 底部行动光珠）；新增 **离子天基激光轰炸（三层光柱 + 双冲击环 + 镜头微震）、低轨卫星青蓝同心扫描波、结束回合全境金色 `+$` 矿产飘字** 与 **方案 A 三层抛物线立体流光行军**（主队青蓝 / 分流暖金）。
  - **取消遮屏烟雾 + 3 战区热驻留池（零重载、零重新建造）**：彻底移除遮屏烟雾，改用 `0.15s` 光学镜头俯冲直推放平切入原地图；退回大世界时通过 `hot_suspend()` 冻结隐藏最近 3 个活跃真实战区实例不销毁，再次进入直接 `hot_resume()` 原封不动瞬时恢复（建筑、施工进度与黑幕零重载零重造，无头实测二次重进仅 **`10.5 ms`**），并支持向热驻留战区增量热注入新空降 MCV、分流增援与跨区敌军突袭纵队。
  - **极简副官一键指挥 + 大小地图双端「✂ 部队分流」**：左下角常驻「🎖 副官一键指挥建议 + ⏭ 下支编队 (`Tab`)」极简胶囊，实时检测敌袭/待命主力/结束回合状态一键定位执行，配套 `Tab`（切可动队）/ `E`（直入当前战区）/ `F`（聚焦）热键并修复 UI 重建节点同帧重影隐患；右侧 24% 经典红警战情仪顶置交互式 `4×3` 战区单位小地图（全量显示双方 Cameo 小图标），支持直接点击小地图己方单位格子触发分流，提供按兵种 `- / +` 精细拆分、`✂ 一键对半分流` 与拆出暖金流光分队双路夹击。
  - **沉浸式战地无线电随机事件 + 指挥官军衔勋章体系**：每 2 回合自动触发 1 次不重复的 **2 选 1 加密战地无线电事件弹窗（`GrandFieldEventModal`）**（盟军 EVA 战略中枢 / 谭雅侦察组、苏军索菲亚情报部 / 鲍里斯突击营，覆盖时空走私船、破译敌军密电、矿脉突涌与王牌教官四套双分支抉择，所有按钮明码标注消耗资源或免费）；顶栏常驻 6 级 **指挥官军衔勋章**（少校 → 中校 → 上校 → 准将 → 少将 → 铁潮元帅），随解放战区数自动晋升并永久提供全局矿产收益与战略能量上限加成。
  - **设计稿与验证范围**：产出 7 套 `1920×1080` 纯矢量 SVG 方案（`iron_tide/docs/design/warzone_v8_plan_a~g_*.svg`）并经 Edge 无头目检；Godot 4.7.2 无头隔离存档实测通过 `warzone_grand_world_regression` **49 / 49**（0 失败、0 脚本/着色器报错）、`warzone_v7_macro_regression` **31 / 31** 与 `main_menu_ui_regression` **70 / 70**；有头实机全息背景 Shader、斜视角沙盘观感、电影特效与热驻留连续进出体感待试玩确认，详见 [SESSION_2026-12-01_WARZONE_V8_HOLO_SANDBOX_SPLIT_HOT_RESIDENT.md](iron_tide/docs/memory/SESSION_2026-12-01_WARZONE_V8_HOLO_SANDBOX_SPLIT_HOT_RESIDENT.md)。

- 为 Windows 便携包打包工具链（[package_game.ps1](iron_tide/package_game.ps1)、[package_windows.py](tools/package_windows.py)、[package_progress.py](tools/package_progress.py)、[package_smoke.gd](tools/package_smoke.gd)、[packaging/README.md](iron_tide/tools/packaging/README.md)）全面接入 **总进度、8 阶段进度与全流程细粒度子进度**，消除长耗时黑屏干等体验：
  - **预检 + 8 阶段三行实时进度面板与窗口标题联动**：PowerShell 入口新增 5 步环境预检进度（`[预检 1/5]`–`[预检 5/5]`）与 UTF-8 输出保障；Python 打包核心新增独立 `PackageProgress` 渲染引擎（兼容 Windows ANSI 虚拟终端、按 East Asian 宽字符精确截断防折行、实时更新控制台窗口标题并落盘原子 `progress.json`，非 TTY 重定向自动降级为节流单行日志），按实测耗时权重覆盖 **快照冻结 → Godot 导入 → 导出发布包 → 主菜单冒烟 → 测试存档 → 战场与读档冒烟 → 工作区漂移与清单 → 流式 ZIP 压缩与校验** 全部 8 个大阶段，实时呈现总百分比、总耗时、预计剩余时间（ETA）及完成后的逐阶段耗时汇总表。
  - **全环节细粒度子进度与流式 I/O**：源码快照改为边复制边计算 SHA-256 并按文件数/字节数/速率展示扫描、复制、一致性复核与配置子进度；实时流式读取 Godot `--import` 与 `--export-release` 输出（原样落盘 `.log`），由 `GodotImportProgressParser` 识别 6 个导入子阶段（含精准区分 `reimport` 准备阶段与真实资产导入阶段避免百分比回跳）、由 `GodotExportProgressParser` 追踪 `savepack` 逐条目保存速率；`package_smoke.gd` 接入结构化 `PACKAGE_SMOKE_PROGRESS` 上报，实时显示测试夹具生成（310 单位/215 建筑）与逐张原生地图遍历及大人口读档进度；归档阶段改为 2 MB 分块流式压缩写入（显式透传 `compresslevel=4`）与流式 CRC32 + SHA-256 同步校验，对近 1 GB 的 `IronTide.pck` 实时展示字节百分比、速率（`MB/s`）与压缩率。
  - **验证范围**：新增自动化测试 [test_package_progress.py](tools/test_package_progress.py) **11 / 11 全绿、零警告**（含本机真实 21,998 行 `import.log` 与 17,950 行 `export.log` 全量单调回放、宽字符截断、超时终止与流式压缩/校验端到端）；实测 `package_game.ps1 -CheckOnly` 预检 5/5 通过；隔离存档下 Godot 4.7.2 无头实机验证 `package_smoke.gd` 生成 `fixture.itsave`（5.7 MB）实时上报 **19 条子进度事件、退出码 0、0 报错**；完整约 9 分钟全量打包交互终端观感待下次正式发包确认，详见 [SESSION_2026-12-01_PACKAGING_PROGRESS.md](iron_tide/docs/memory/SESSION_2026-12-01_PACKAGING_PROGRESS.md)。

- 抽离共享硬表面 GGX PBR 建模与离线烘焙核心 [pbr_mesh_core.mjs](ra2pipe/pbr_mesh_core.mjs) 并沉淀 [硬表面 PBR 模型迁移经验手册](iron_tide/docs/memory/HARD_SURFACE_PBR_MODEL_PORTING_GUIDE.md)，一口气将全部其余带概念图的旧积木机械英雄／皮肤升级至高精 PBR，并完成全新尤里英雄 **「灵枢 · 紫穹行宫」** 概念设计与 AI 概念图预览（所有单位数值、碰撞、尺寸与售价保持不变）：
  - **英雄雷铸 · 铜冕雷炉（`leizhu_copper_model32`）**（[leizhu_model.mjs](ra2pipe/leizhu_model.mjs)、[leizhu_copper_model32.png](iron_tide/assets/cosmetics/heroes/leizhu_copper_model32.png)）：按 [thunder-copper-v1.png](docs/concepts/progression-expansion-2/thunder-copper-v1.png) 以 26,656 面重塑斜坡红甲五角星、双钢拖钩、36 片重型履带板与 6 对负重轮、分层红裙/白条/阶梯黄铜散热片、双层 56 肋绕铜冕环、6 根白瓷绝缘柱+青蓝放电尖、护笼琥珀炉芯与后置横置 9 圈绕铜大电感鼓（1.09 MB < 1.5 MB）；隔离私有桌面真实 GPU 实测通过 [leizhu_art_regression.tscn](iron_tide/tests/leizhu_art_regression.tscn) **181 / 181（0 失败）**。
  - **武装直升机 · 黑曜夜枭（`night_owl_mesh32` + `night_owl_mesh_gun`）**（[night_owl_pbr.mjs](ra2pipe/night_owl_pbr.mjs)、[night_hunter_models.mjs](ra2pipe/night_hunter_models.mjs)）：按 [siege-helicopter-obsidian-v1.png](docs/concepts/progression-expansion-2/siege-helicopter-obsidian-v1.png) 以 7,052 面（5 展开姿态×32 向）+ 1,062 面独立重炮重塑隐身黑曜机身、圆筒光学机鼻转塔、鎏金框玻璃座舱、百叶金边双涡轴引擎舱、翼下 8 导弹巢、4 条折叠液压炮架支腿与严格注册的圆顶旋翼毂；隔离私有桌面真实 GPU 实测通过 [night_hunter_skin_regression.tscn](iron_tide/tests/night_hunter_skin_regression.tscn) **4,755 / 4,755（0 失败、日志 0 报错）**。
  - **英雄游隼 · 极昼巡航（`peregrine_polar_32`）**（[peregrine_model.mjs](ra2pipe/peregrine_model.mjs)）：按 [falcon-polar-v1.png](docs/concepts/progression-expansion-2/falcon-polar-v1.png) 以 3,802 面重塑极地象牙白+隐身深蓝切面机身、金框气泡座舱、带鎏金护框与 3 道青光等离子栅栏的背置方形进气道、双面极白斜垂尾与翼徽、青光尾喷及翼下四联导弹（含遮罩合计 1.14 MB < 1.5 MB）；隔离私有桌面真实 GPU 运行 [peregrine_art_regression.tscn](iron_tide/tests/peregrine_art_regression.tscn) 全部 **211 / 211 美术、朝向、宽度、蓝绿遮罩染色与呼吸灯断言通过（日志 0 报错）**（唯一 1 项失败为既有敌方不可晋升游隼规则 `peregrine.gd:19`）。
  - **核查其余英雄与新英雄概念归档**：确认车队双英雄引片（`FV`）＆老秤（`HARV`）原版即为 512px 精修高模保持不降质；新设计尤里阵营首位英雄 **「灵枢 · 紫穹行宫」**（基于 `MIND` 精神控制车）并归档概念图 [lingshu-psychic-chariot-v1.png](docs/concepts/progression-expansion-2/lingshu-psychic-chariot-v1.png)（仅概念预览，尚未接入玩法）。有头实机动态观感待用户试玩确认，详见 [SESSION_2026-12-01_HEROES_PBR_UPGRADE_AND_LINGSHU.md](iron_tide/docs/memory/SESSION_2026-12-01_HEROES_PBR_UPGRADE_AND_LINGSHU.md)。

- 完成战场主干热点性能优化第二十七批（`O147–O152`，尤复速度 4 基准节奏、开启 Auto W 口径，保留 15 Hz 物理目标、每渲染帧最多 1 物理步与全画质满编 3v3 规模；同源 0 差异合入 6 项独立优化，严格判退还原 4 项负收益子方案）：
  - **整数阵营/队伍槽位、状态机整型影子化与 `StringName`/`NodePath` 常量化（O147–O149）**（[battle_request.gd](iron_tide/scripts/autoload/battle_request.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[unit_logistics.gd](iron_tide/scripts/units/unit_logistics.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)）：保留原版 `String` 存档与外部接口不变，新增 `BattleRequest` 阵营槽位 `_side_slots`/`ally_friend_slots()`/`foes_group_name()` 及 `Unit`/`Building` 的 `_is_ally`/`_is_neutral`/`_side_slot` 自动维护，将 `actor_visible_to`（ABBA **−12.17%**）、`_draw_hp_overlay`（**−38.09%**）、`FogOfWar` 槽位寻址（**−40.96%**）压成整数下标；将 `passive` / `fire_stance` / `harvest_state` / `air_state` 与高频 `unit_id`/`building_id` 影子化为位掩码与整型枚举（ABBA **−23.09% ~ −64.13%**）；热路径 meta/group/node 引擎 API 常量化为 `&"..."` / `^"..."`（**−10.89%**），并在 `setup()` 预解析高频静态 `data` 字段（**−71.53% ~ −84.36%**）。
  - **`Unit._physics_process`、`FogOfWar.rebuild`、`Building._process` 与 `Battle.actor_alive` 深度减负（O150–O152）**（[unit.gd](iron_tide/scripts/units/unit.gd)、[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[skirmish_economy.gd](iron_tide/scripts/world/skirmish_economy.gd)、[skirmish_tactics.gd](iron_tide/scripts/world/skirmish_tactics.gd)、[retail_skirmish.gd](iron_tide/scripts/world/retail_skirmish.gd)、[ai_base_access.gd](iron_tide/scripts/world/ai_base_access.gd)、[ai_wall_clearance.gd](iron_tide/scripts/units/ai_wall_clearance.gd)）：为 `_sync_special_flags` 补齐 `size 0/1/2` 零分配快路（**−2.37%**），外层 `if _rock_t > 0.0` 门控 `_rock_update`（**−63.34%**），内联 `_weapon_uses_hull` 并缓存稳态 `aim_dir` / 复用 `spd_sq`（**−11.66%**）；`FogOfWar.rebuild` 内联建筑视野与单位稳态视野快路并用 `is_same` 消除 1,929 次/次字典查表（**−18.54%**）；`Building._process` 静态常驻动画建筑跳过 `_tick_anim_state`、`_animation_draw_needed` 满血跳过 `_dmg_index` 并内联简单层帧计算（**−21.01%**）；5 个 AI 脚本热循环改用阵营列表与强类型生存判定替代 `Battle.actor_alive`（**−85.17%**）。
  - **验证范围与 30s 开启 Auto W 实测对账**：隔离工程 16 套官方无头回归 **70,357 / 70,357 全绿（0 失败，零新增脚本报错）**；11 个同步脚本精准落入生产仓库且隔离 `APPDATA` 无头加载 `res://scenes/battle.tscn` 退出码 `0`、0 报错；3 场 30s 开启 Auto W 串行满编压测全部 0 报错（宿主机恢复低载 `otherCPU 16.4%–19.9%`，不与高载 O146 跨载硬比，同低载 O134 → O152 对照）：**Release 无头 1.0× 首次突破 40 FPS 至 `40.81 FPS`**（O134 `36.38`，+12.2%）、Mean `24.50 ms`、**P50 `17.31 ms`（−19.4%）**、P95 `52.80 ms`、满速 450 物理步；**Release 无头 1.5×**（`otherCPU 19.9%`，较 O134 多 +3.3pp）录得 `26.08 FPS`、P95 `69.29 ms`、满速 **450 物理步 / 90.05s**；**原生 1.5×** FPS `12.03 → 14.17`（+17.8%）、P95 `124.49 → 106.94 ms`（−14.1%）、物理步 `348 → 390`、全脚本总自耗 `105.448 → 82.000 ms/f`（−22.2%），真实战场逐项落袋确认 `_building_vision_radius` 调用 **−100%**、`_rock_update` 调用 **−99.7%**、`_weapon_uses_hull` 调用 **−92.2%**、`_tick_anim_state` 调用 **−71.3%**、`_unit_vision_radius` 调用 **−61.1%**、`FogOfWar.rebuild` 含子 **−19.8%（−1.631 ms/phys）**、`Building._process` 单次等 CPU **−9.3%**、`Battle.actor_alive` 调用 **−22.3%** 且跌出 Top 20；有头全画质 1× 60 FPS / 1.5× 30 FPS 正式验收待后续持续收口后执行，详见 [SESSION_2026-12-01_PERF_BATCH_O147_O152.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O147_O152.md) 与 [SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O152.md](iron_tide/docs/memory/SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O152.md)。

- 对照《红色警戒2：尤里的复仇》原版零售资源（`rulesmd.ini`/`artmd.ini`/VXL/SHP）与 `ts-ra2`，全面修复 **V3 火箭车、无畏级战舰、雷鸣潜艇与核弹发射井** 四大导弹系统的出架脱位、2D 纸片扭曲与起飞特效穿帮（[missile_pitch_art.mjs](ra2pipe/missile_pitch_art.mjs)、[dread_missile.gd](iron_tide/scripts/units/dread_missile.gd)、[soviet_advanced.gd](iron_tide/scripts/units/soviet_advanced.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[soviet_specials.gd](iron_tide/scripts/units/soviet_specials.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)）：
  - **真 3D 多俯仰角 VXL + 原版 VPL 高光 + 2× 细节页**：为 `V3ROCKET`、`DMISL` 与 `CMISL`（源 `BSUBMISL.VXL`）离线烘焙 15 档真 3D 俯仰角（`-60°` 俯冲至 `+90°` 垂直）× 32 朝向双倍高清体素图集（`*_pitch`），以原版体素尾喷口原点 `(0,0,0)` 直接对齐母体发射架/发射井的 32 朝向 3D 投影坐标（`missile_launch_sockets.json`），彻底告别水平贴图 2D 硬旋转与 `art.get("img")` 退化悬空；`V3WO` 补齐 `[34.0, 48.0]` 固定锚点实现切车零跳动，并在 V3 离架初期 `0.35s` 平滑过渡视觉朝向。
  - **补齐原版 `V3TAKOFF` 起飞烟焰与无畏单槽空架**：提取零售 `V3TAKOFF.SHP`（20 帧半透明起飞白烟火焰）在 V3、无畏、雷鸣离架/出井瞬间播放；由 `DRED.VXL - DREDWO.VXL` 烘焙带 2× 细节页与阴影的单侧空架 `DRED_L` / `DRED_R`，实现无畏四态槽位切换（`DRED → DRED_L / DRED_R → DREDWO`），消除首发射出后甲板仍显示两枚导弹的重影穿帮。
  - **雷鸣潜艇 90° 垂直出井与核弹井口前沿遮挡**：雷鸣 `CMISL` 改为前后双发射井交替 90° 垂直升出（准备期按甲板井口裁剪弹尾）、离井播 `V3TAKOFF`、沿抛物线切线真 3D 压头俯冲并全程喷射 `V3TRAIL` 尾焰/尾烟（保留原有准备与命中计时）；核弹 `NKMSLUP` 精确对齐 `NAMISL_G` 待发弹位（`x=117.5, y=3`）并按井口前沿（`y=106`）裁剪下半截 50px，配合对齐井口的 `NUKETO` 烈焰与 `NUKEPUFF` 尾烟实现真实出井升空。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 5 套导弹回归共 **637 / 637 全绿（0 失败、0 报错）**——`v3_rail_regression` **54/54**、新增 `missile_launch_visual_regression` **66/66**、`missile_reload_timing_regression` **60/60**、`progression_expansion_2_dread_regression` **122/122**、`progression_expansion_2_armor_regression` **335/335**，并经 3D 拼合图目检；有头实机动态观感待试玩确认，详见 [SESSION_2026-12-01_MISSILE_3D_PITCH_LAUNCH_ALIGNMENT.md](iron_tide/docs/memory/SESSION_2026-12-01_MISSILE_3D_PITCH_LAUNCH_ALIGNMENT.md)。

- 将单机 SLG《铁潮：战区指挥》升级为 **V7 · 24 战区回合制无缝缩放缩略图大世界**，融合实景缩略图 `4×3` 大格子图标、多线程预加载去卡顿、场外空降 MCV、敌军 AI 黑幕进攻预警与第一版/V4 科技/军工遗产（[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)、[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)）：
  - **清爽回合制战略 + 接入第一版/V4 成长遗产**：取消大地图实时倒计时压力，改为每回合从容调兵、空降、侦察、滚轮放大进图现场建造与指挥，点「▶ 结束回合」统一结算全境矿产、恢复行动力与战略能量并推进敌方 AI；顶栏与开局窗直达 **40 节点永久战略科技树** 与 **军工改造局（3 套战略学说 / 13 类建筑 2 选 1 / 34 种单位改造）**，并接入 **卫星扫黑幕（`1⚡`）** 与 **轨道轰炸（`2⚡`，战场敌方血量直削至 55%）**。
  - **缩略图连线 + `4×3` 纯矢量战术军标大格子**：在 24 张原版红警 1v1 与 2v2/3方/4方高清缩略图（23 张后台多线程异步加载不卡大世界首帧）与相邻连线上，对每张已探索缩略图按 `4×3` 粗粒度大格子绘制双履带坦克、三点步兵阵、基地堡垒、矿石菱晶、防塔菱盾与金色脉冲 `MCV` 军标；退图后按真实战场坐标自动刷新，敌军集结突袭时重装图标还会动态推向朝向目标的边境大格子。
  - **3 级常驻后台多线程预加载去卡顿 + 无损丝滑进出战区**：后台多线程异步预加载 `battle.tscn`、8 战区前线贴图常驻池（`_terrain.png`/`_bridge_ground.png`/`_bridge_atlas.png`，含邻接黑幕前沿）与 19 项常驻共享爆炸/开火/死亡战斗媒体池，每帧至多预解析 1 张 `NativeMaps.data()`，无头实测常驻缓存命中后二次切图耗时由 `1,417.1 ms` 直降至 **`265.9 ms`**；左右两扇 FBM 迷雾向两侧拉开切入真实战区，暂停态下滚轮拉远到 `<= 0.48` 再下滚 1 格立刻 100% 无损保存建筑与部队退回大世界、绝不卡死。
  - **场外付费空降 MCV（`$1,200`，支持科技树折扣）与多态敌军 AI 黑幕进攻预警**：可花军费向己方占领/争夺底盘空降 `AMCV`/`SMCV`（带运输机金圈动画，放大进图真实落地即可展开）；已探索敌区顶部直显敌军 AI 多态行为（构筑工事/扩建重工/纵深增援前线/下回合突袭目标/轨道重创），黑幕中准备进攻的敌军提前 1 回合在边界发出赤红雷达预警环与顶部可点击聚焦横幅（不泄密黑幕内部），下回合正式杀入我方战区供玩家放大进图迎击。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过端到端真实战区回归 `warzone_grand_world_regression` **38 / 38** 与宏观冷读专项 `warzone_v7_macro_regression` **31 / 31**（均 0 失败、0 脚本/着色器报错）；有头实机多分辨率 `4×3` 军标观感、多线程预加载体感与长局节奏待试玩确认，详见 [SESSION_2026-12-01_WARZONE_V7_TURN_GRAND_WORLD.md](iron_tide/docs/memory/SESSION_2026-12-01_WARZONE_V7_TURN_GRAND_WORLD.md)。

- 按选定 **驻防基地科技树方案 A + 战区战略科技树方案 B + 远征养成方案 C** 完成全项目三大科技树 UI 重构，并全链路实装 **点击波纹呼吸动效与军工阻尼滑动条**（[technology_tree.gd](iron_tide/scripts/ui/technology_tree.gd)、[tech_tree_fx.gd](iron_tide/scripts/ui/tech_tree_fx.gd)、[tech_tree_board_widgets.gd](iron_tide/scripts/warzone/tech_tree_board_widgets.gd)、[screen.gd](iron_tide/scripts/warzone/screen.gd)、[research.gd](iron_tide/scripts/expedition/research.gd)、[research_route_widgets.gd](iron_tide/scripts/expedition/research_route_widgets.gd)）：
  - **驻防基地科技树（方案 A · 军工战术蓝图树状图）**：重构为顶部「外观奖励里程碑 + 总级数进度带」、左侧「后勤指挥网络」矢量核心枢纽与新对局生效概览卡、三大分支干线（生产与产能扩编 / 防御维修与配方自动化 / 战术自动化与超武打击）发光脉络连线与 8 组纯矢量图标科技节点卡，以及右侧固定指挥检视舱（含完整机制与 AI 超武说明、逐级阶梯路线、整齐 3 列均匀分布的生效等级快捷矩阵、超级武器 0–20 级军工细轨 `HSlider` + `－/＋` 精细调节及「预设开局出兵…」快捷入口）；修复原 `HBoxContainer.vertical` 方向切换报错、`HFlowContainer` 未先 `remove_child` 导致 `Lv.20` 按钮挤压截断及悬停丢选中态问题，完整保留全部 `cards` 字典、`OptionButton`、`CheckButton` 与 `OpeningOrders` 接口。
  - **战区战略科技树（方案 B · 高密度指挥官卡片看板）**：重构为自适应宽屏双栏看板——左侧固定 4 大分支矢量图标进度导轨与「全局已激活战区加成」实时汇总卡，右侧展示分支横幅、定制左右双轨表头与 T1–T5 双轨高密度卡片矩阵（左信息 + 右内置双货币研究按钮），层间嵌入垂直发光前置能量导管 `TierConnectorStrip`；完整保留 `WarzoneTechTreePopup`、`TechBranchTab_*`、`WarzoneTechTreeScroll` 滚动书签与 `TechNodeCard_*`/`TechBuyBtn_*` 命名。
  - **远征养成 / 远征司令部永久研究（方案 C · 远征全息征程路线图）**：彻底告别旧版 4 长 1 短不对称纵列大留白与缺汇总痛点；重构为顶部全息征程总览横幅（纯矢量总推进条 `VectorGaugeBar`，全页零可见 `ProgressBar`）+ 4 条横向并行 10 级征程推进轨道（左侧专属矢量分支铭牌与本线实时生效摘要，右侧 `RouteEnergyRail` 发光流动能源管串联 5×2 整齐节点并突出关键质变里程碑）+ 底部左右双舱全息浮坞（左舱收纳「折扣采购」Lv.1–2 便携双徽章消除第 5 列留白，右舱实时呈现悬停/前沿节点详述与 6 枚「下次出征累计已生效」战备芯片），同时生效于驻防基地「远征养成」页与远征大厅「远征研究」浮窗，完整保留精确 42 按钮、红点 `UpgradeDot`、货币图标与文案契约。
  - **波纹呼吸动效与丝滑阻尼滑动条（`tech_tree_fx.gd`）**：新增 `PulseRippleOverlay`（点击精确坐标双层能量波纹、研究成功翠绿跃迁波纹、选中/可研究态轻柔呼吸光晕、悬浮四角微光括号，无头自动静音）与 `SmoothScrollDriver`（隐藏原生粗灰箭头，定制随分支着色的军工细轨胶囊滑块 + 鼠标滚轮指数阻尼平滑惯性滚动，并在拖拽/脚本改写 `scroll_vertical` 时即时让位兼容书签恢复），同步接入蓝图三干线、战区前置导管与远征征程能源管的流动光点。
  - **设计稿与验证范围**：九版 `1920×1080` 纯矢量 SVG 设计稿存放于 `iron_tide/docs/design/tech_tree_*.svg` 与 `expedition_research_*.svg` 且全部经 Edge 无头两轮渲染目检；Godot 4.7.2 无头隔离存档实测通过 `expedition_pool_research` **241/241（0 失败）**、`expedition_pool_battle` **7/7（0 失败）**、`meta_screen_layout_regression` **63/63（0 失败）**、`warzone_scroll_bookmarks_regression` **23/23（0 失败）**、`opening_orders_regression` **0 失败** 以及 `technology.tscn` / `expedition_research.tscn` 零报错；有头实机多分辨率排版、波纹呼吸观感与阻尼滚轮手感待试玩确认，详见 [SESSION_2026-12-01_TECH_TREE_UI_SVG_DESIGNS.md](iron_tide/docs/memory/SESSION_2026-12-01_TECH_TREE_UI_SVG_DESIGNS.md)。

- 将百合子「私信与礼物」页好感属性去 Bar 化，重构为环绕右侧立绘五个方向的 **正圆透明泡泡球 UI**（[yuriko_school.gd](iron_tide/scripts/screens/yuriko_school.gd)、[yuriko_bonds_regression.gd](iron_tide/tests/yuriko_bonds_regression.gd)）：
  - **清空左侧 5 条 ProgressBar 列表**：移除左侧滚动区原 AffinityGrowthPanel 与全部横条进度条，释放左侧空间让「好感手记」与「送给百合子」商店直达可见。
  - **右侧立绘五方向正圆泡泡球（AffinityBubbleOverlay / AffinityBubbleOrb）**：在 GiftPortrait 外圈正上（驻场时长）、左上（生命上限）、右上（攻击力）、左下（移动速度）、右下（技能冷却）五方向动态排布 5 颗带玻璃泡高光与轻柔悬浮动画的正圆泡泡球，以贴边环形进度弧替代进度条（成长中青绿、满级暖金闭环），球内紧凑呈现图标、生效值与等级，悬停查看完整明细；存在待分配好感点时，本次可选泡泡高亮青绿柔光并支持**直接点击泡泡球升级**（同时在立绘正下方浮出紧凑按钮浮坞），无待选时立绘下方完全留白、仅右上保留单行 26px 总览徽章。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 yuriko_bonds_regression **539/539**、yuriko_school_regression **1,477/1,477**、yuriko_scroll_regression **22/22 + 8/8** 及 1280×720 / 1600×900 / 1920×1080 三分辨率 × 4 状态布局巡检 **636/636（0 失败，零 ProgressBar、零重叠、零挡脸）**；有头实机泡泡球高光与漂浮观感待试玩确认，详见 [SESSION_2026-12-01_YURIKO_AFFINITY_GROWTH_UI.md](iron_tide/docs/memory/SESSION_2026-12-01_YURIKO_AFFINITY_GROWTH_UI.md)。
- 按选定 **方案 B（侧边栏选人 + 全高 4 子界面切换）** 完成驻防基地「英雄养成」界面重构，并同步落地 **全界面去 Bar 化（全局极细滚动条 + 涂装工房三栏化 + 设置页双列零滚 + 远征养成紧凑去进度条）**（[hero_progression.gd](iron_tide/scripts/ui/hero_progression.gd)、[hero_equipment.gd](iron_tide/scripts/ui/hero_equipment.gd)、[furnace_contract_panel.gd](iron_tide/scripts/ui/furnace_contract_panel.gd)、[expansion_contract_panel.gd](iron_tide/scripts/ui/expansion_contract_panel.gd)、[paint_screen.gd](iron_tide/scripts/screens/paint_screen.gd)、[settings_screen.gd](iron_tide/scripts/screens/settings_screen.gd)、[research.gd](iron_tide/scripts/expedition/research.gd)、[ui_theme.gd](iron_tide/scripts/autoload/ui_theme.gd)、[ui_kit.gd](iron_tide/scripts/ui/ui_kit.gd)）：
  - **英雄养成固定侧边栏 + 全高 4 子界面切换（0 内嵌滚动条、0 截断）**：左侧 `248px` 固定英雄侧边栏整合已解锁计数、实时搜索框（`HeroSearchInput`）与 `全部 / 可升级 / 未解锁` 状态过滤，单列紧凑头像卡片随时切人；右侧将英雄抬头与 4 枚子界面胶囊（`档案与训练` / `专属天赋` / `技能与装配` / `英雄契约`，自动挂载升级红点）合并在同一行，彻底取消内嵌卡片滚动条与半行截断——`档案与训练` 左模型皮肤右长按训练/纯矢量好感条、`专属天赋` 左右完整平铺双天赋 `Lv.0–N` 阶梯药丸并直连下方全宽演练台、`技能与装配` 与 `英雄契约` 将双槽位与两张究极/专属奖励卡（如金鳞战垒 + 龙卫截空）改为宽屏左右并排双卡，1600×900 与 1920×1080 下全部 4 页零主滚动条一屏完整显示，`< 960px` 极窄视口自动回退单列。
  - **涂装工房三栏宽屏工作台 + 设置页双列零滚 + 远征养成紧凑化**：`paint_screen.gd` 打破 `580px` 居中窄竖条，在宽屏（`≥ 1080px`）展开「左兵种搜索侧栏 + 中大号模型舞台 + 右外观槽位区」三栏布局（窄屏自动回退保留书签滚动）；`settings_screen.gd` 改为 `1080px` 宽「左：操控与节奏 / 右：画面与声音」双列零滚卡片，1280×720 一屏直达返回按钮；`expedition/research.gd` 替换 `ProgressBar` 为 4px 纤细矢量刻度并按已研/下一可研/未解锁分层压缩高度，42 个节点全览不再长滚。
  - **全局极细 6px 军工滚动条与默认禁横滚**：在 `ui_theme.gd` 统一配置全局 `VScrollBar`/`HScrollBar` 为 `6px` 战术青半透明圆角滑块、隐藏粗灰底槽与上下/左右箭头图标，并将 `UiKit.make_scroll(allow_horizontal := false)` 默认关闭无意义横向滚动条。
  - **验证范围**：扩充 [hero_progression_layout_b_regression.tscn](iron_tide/tests/hero_progression_layout_b_regression.tscn)；Godot 4.7.2 无头隔离存档实测通过 `hero_progression_layout_b_regression` **46 / 46**、`meta_screen_layout_regression` **63 / 63**、`paint_bookmarks_regression` **12 / 12**、`hero_talent_cost_regression` **245 / 245** 共 **366 / 366 全通过（0 失败）**（另注：`hero_loadout_regression` 受工作区并发编辑中的 `battle.gd`/`fog_of_war.gd` 临时解析报错阻塞战斗启动，此前未并发前已实测 115/115 通过）；有头实机窗口多分辨率排版与交互手感待试玩确认，设计稿与交接见 [SESSION_2026-12-01_HERO_AND_DEBAR_UI_SVG_DESIGNS.md](iron_tide/docs/memory/SESSION_2026-12-01_HERO_AND_DEBAR_UI_SVG_DESIGNS.md)。

- 针对「英雄列传」FPS/TPS 3D 模式（尤其是第三幕黑狱主基地与第四幕海参崴冰港 Boss 战）实施 **GPU 渲染与 CPU 每帧热点系统性优化（不损画质观感、不减单位规模）**：
  - **严控活跃 `OmniLight3D` 数量，根治 OpenGL Compatibility 单 Pass 8 光源红线击穿导致的整屏 Multi-Pass 重绘**（[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[uprising_map_loader.gd](iron_tide/scripts/chronicles_tps/uprising_map_loader.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：仅敌方主基地建造厂保留 1 盏信标点光（其余 17 座建筑依托自身 3D 自发光窗与光棱球）、灯柱/补给箱/遗物/医疗箱改为强化自发光球体/光柱并默认关闭 `max_worklights` 冗余探照点光、`muzzle_light` 非开火时隐藏释放槽位、`fx_pool.spawn_flash_light` 上限 2 盏循环复用并限制火池同时最多 1 盏点光；实测第三幕活跃 `OmniLight3D` 从 **32 → 4（常驻）/ 6（12 枚大爆炸+开火峰值）**，第四幕从 **11 → 3（常驻）/ 5（峰值）**，全程低于 8 光源红线。
  - **阴影 Pass 三角面削减 70%~81% 与主方向光 2 级级联优化**（[vxl_3d_mesh.gd](iron_tide/scripts/chronicles_tps/vxl_3d_mesh.gd)、[uprising_map_loader.gd](iron_tide/scripts/chronicles_tps/uprising_map_loader.gd)、[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)）：为单车 16k~35k 面的高精 VXL 载具关闭本体阴影投射并挂接贴合尺寸的 12 三角面低模代理 `VxlShadowProxy`（`SHADOW_CASTING_SETTING_SHADOWS_ONLY`），保留完整随车身旋转的立体车影同时削减 99.95% 载具阴影面数；关闭地形/水面/路面/镂空小杂物的自投阴影；主方向光由默认 4 级级联切为 2 级级联（`SHADOW_PARALLEL_2_SPLITS`、`72m` 有效范围、`0.24` 近景分割）；实测阴影投射三角面第三幕由 **579,110 → 176,777（-69.5%）**、第四幕由 **220,603 → 41,565（-81.2%）**。
  - **起义 16 层地表着色器像素级等价快路径**（[uprising_terrain.gdshader](iron_tide/shaders/uprising_terrain.gdshader)）：在 `fragment()` 先预采样 2×2 四角 `splat_map`，当四角材质槽完全一致（绝大多数平坦道路/基地/雪地像素）时仅执行 1 次 `albedo_atlas` + 1 次 `normal_atlas` 采样，边界过渡带相邻同槽角复用采样结果，画质 100% 像素级等价且大幅削减 4K 大图集片元采样压力。
  - **HUD 脏检测与布局缓存消除每帧 CPU 热点**（[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[vxl_3d_mesh.gd](iron_tide/scripts/chronicles_tps/vxl_3d_mesh.gd)）：缓存 `bar_ammo_reload` 样式态杜绝每帧 `StyleBoxFlat.new()`、为右侧 9 张建造卡与文本标签补齐状态键脏检测跳过无效 `add_theme_color_override` / `queue_redraw()`、复用当帧 `_cached_enemy_hud_layout` 消除重复 3D→2D 投影并对雷达/寻敌卡/技能栏启用 30Hz 节流重绘；无头实测 `hud_state` 第三幕 **3.757 ms → 0.808 ms（-78.5%）**、第四幕 **2.314 ms → 0.325 ms（-86.0%）**，总 `step_simulation` 第三幕 **7.552 ms → 5.749 ms（-23.9%）**、第四幕 **3.977 ms → 1.150 ms（-71.1%）**。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过全套 7 项 FPS/起义专项回归共 **354 / 354 全通过（0 失败）**（`chronicles_tps_regression` **255/255**、`uprising_map_regression` **40/40**、`chronicles_fps_ra3_building_fx_regression` **14/14**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_molotov_regression` **13/13**、`chronicles_fps_enemy_seek_regression` **10/10**、`chronicles_fps_power_limit_regression` **9/9**）；有头实机真实 GPU 帧率观感与光照阴影细节待试玩确认，详见 [SESSION_2026-12-01_FPS_PERF_OPTIMIZATION.md](iron_tide/docs/memory/SESSION_2026-12-01_FPS_PERF_OPTIMIZATION.md)。

- 将单机 SLG《铁潮：战区指挥》彻底重构为 **V6 · 24 战区无缝缩放实时大世界**（直接替换主菜单「战区指挥」旧连线圆点与 AP/回合制棋盘）：
  - **24 块原版 1v1 与多人地图无缝拼接大陆 + 纯黑幕 + 零 AP 实时行军**（[grand_world_map.gd](iron_tide/scripts/warzone/grand_world_map.gd)、[grand_world_state.gd](iron_tide/scripts/warzone/grand_world_state.gd)、[grand_world_canvas.gd](iron_tide/scripts/warzone/grand_world_canvas.gd)）：精选 24 张原版《红警2：尤里的复仇》高清零售地图（含 1v1、2v2、3方混战与 4方大混战，覆盖北雪原/中绿野运河/南沙漠海湾/东都市司令部）无缝拼合为 `6×4` 超级大世界；彻底移除回合制、AP 行动点与连线圆点胶囊，支持 `暂停(Space) / 1× / 2× / 4×` 实时流逝与每秒全局资金跳动；开局仅首发霜港总指挥部可见，其余 23 块全为纯黑幕（Shroud），左键拖/右键派作战编队零 AP 跨战区平滑行军跨界即可撕开黑幕，或呼叫卫星侦察扫描远程探图。
  - **后台预加载 + 滚轮放大左右迷雾拉开无损切入真实战场 + 固定压缩时间结算**（[grand_world_host.gd](iron_tide/scripts/warzone/grand_world_host.gd)、[fog_curtain_transition.gd](iron_tide/scripts/warzone/fog_curtain_transition.gd)、[grand_sector_runtime.gd](iron_tide/scripts/warzone/grand_sector_runtime.gd)、[battle_screen.gd](iron_tide/scripts/screens/battle_screen.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[warzone.tscn](iron_tide/scenes/warzone.tscn)）：鼠标悬停或滚轮放大时后台静默预加载目标战区与 `battle.tscn`；继续滚轮放大跨过阈值（或双击战区/点「放大进入」）触发左右两扇 FBM 战争迷雾合拢并向两侧丝滑拉开（真墙钟驱动 + `PROCESS_MODE_ALWAYS`，彻底免疫暂停/倍速卡死），无缝进入真实 1v1/多人红警战场（开启原版 `fog_of_war=true` 黑幕）自由现场建造基地/矿场/防塔与指挥战斗；战区内大世界时间自动冻结且宏观层位于独立 `CanvasLayer` 隔离相机，滚轮拉远至最远视距后再下滚 1 格（或按 `M` / 点顶部居中「退回大世界」按钮）后 **100% 无损保存全部建筑坐标/血量与部队快照**（二次重进 1:1 原位还原），并按 **固定压缩时间（10~18 秒，依建造与战损动态微调）** 结算大世界产矿与行军，解放战区自动弹出「3 选 1 战地空投强化」；同步在宏观缩略图之间绘制发光战略连线（己方青蓝补给线、前线橙红进攻线、黑幕边界淡青探索虚线，纯黑幕内隐藏）。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增端到端回归 [warzone_grand_world_regression.tscn](iron_tide/tests/warzone_grand_world_regression.tscn) **27 / 27 全通过（0 失败、0 Shader 报错）** 及 [main_menu_ui_regression.tscn](iron_tide/tests/main_menu_ui_regression.tscn) **70 / 70 全通过**；有头实机窗口下 24 图拼接观感、左右迷雾拉开演出与滚轮拉远退回手感待试玩确认，详见 [SESSION_2026-12-01_WARZONE_V6_SEAMLESS_GRAND_WORLD.md](iron_tide/docs/memory/SESSION_2026-12-01_WARZONE_V6_SEAMLESS_GRAND_WORLD.md)。

- 按选定 **方案 B（顶栏单行合一）** 完成驻防基地 UI 去 Bar 化重构，大幅减少多层顶部横栏与传统进度条噪点（[meta_screen.gd](iron_tide/scripts/screens/meta_screen.gd)、[technology_tree.gd](iron_tide/scripts/ui/technology_tree.gd)）：
  - **单行合一顶栏（`TopUnifiedBar`）**：将原双层顶栏（标题/余额 + 9 项大页签 + 分割线）合并为单条紧凑顶栏（`← 主菜单` + 9 个带底边高光指示的轻量页签 + 右侧合并三货币胶囊），保留全宽工作区且在 1280×720 / 1600×900 / 1920×1080 下单行不折行、不越界，为技能抽卡、科技树与单位养成释放更多垂直空间。
  - **后勤 / 档位页去通栏与零 `ProgressBar`**：取消原 125px 顶部挂机收菜通栏与冗余「刷新」按钮，改为左侧竖向「挂机补给仓储 + 基地档位」中控柱（纯矢量圆形弧形蓄能表盘 `IdleRingGauge` + 待领军需券/战略核心 + 明确标注「免费」的「一键领取补给（免费）」按钮 + 当前/下一档位晋升卡，填平左下大块留白）；右侧以单行横排 `HBoxContainer` 呈现 6 枚全局加成微胶囊（攻/减/血/速/建/收），下方 9 项后勤升级升级为自适应 3 列（窄屏自动降 2/1 列）等高卡片网格，采用随卡片全宽均匀铺展的 3px 5 段微刻度（`LevelStepDots`，满级暖金）与带货币图标及名称的付费按钮，全页零可见 `ProgressBar`。
  - **单位养成页清空顶部 4 层横栏**：将原顶部说明栏、筛选栏、尤里锁态紫条与自动配技双行统一收拢进左侧单位列表顶部紧凑工具舱，右侧改造详情紧贴单行顶栏展开，属性改造轨道同步改用 5 段微刻度替代进度条；顺手修复 `technology_tree.gd:947` 显式类型推断解析错误。
  - **验证范围**：新增 [meta_screen_layout_regression.tscn](iron_tide/tests/meta_screen_layout_regression.tscn)，Godot 4.7.2 无头隔离存档实测通过 `meta_screen_layout_regression` **63 / 63**、`skill_pool_ui_regression` **71 / 71**、`daily_free_draw_dot_regression` **23 / 23**、`progression_bookmarks_regression` **16 / 16**、`idle_duration_ui` 通过与 `pool_demo_entry` 钱包/演示全通（0 失败）；有头实机多分辨率观感待试玩确认，详见 [SESSION_2026-12-01_META_SCREEN_B_LAYOUT.md](iron_tide/docs/memory/SESSION_2026-12-01_META_SCREEN_B_LAYOUT.md)。

- 为「英雄列传」FPS/TPS 模式实装 **1920×1080 独立纯矢量战术简报加载 SVG（全时机接入）** 并为「炉火」新增 **双货币武器养成体系（军需券 + 战略核心）**：
  - **FPS 战术简报加载界面与本幕上场单位 3D 实时展示/切换**（[chronicles_fps_loading_v1.svg](iron_tide/docs/design/chronicles_fps_loading_v1.svg)、[chronicles_fps_loading.svg](iron_tide/assets/ui/chronicles_fps_loading.svg)、[chronicles_fps_loading.tscn](iron_tide/scenes/chronicles_fps_loading.tscn)、[fps_loading.gd](iron_tide/scripts/chronicles_tps/fps_loading.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：按定稿的独立 FPS 战术简报插画风（极地雪夜极光、冷月、野战电台、光学瞄具分划环与顶部方位罗盘）拆出运行时纯净底图 SVG，在中央光学瞄具视窗嵌入独立透明 3D `SubViewport` 全息展台，实时展示 **本幕真实上场单位模型**（覆盖 4 大真实管线：`ChroniclesHero3DVisual` 2× 炉火英雄含炉匣/护肩、`ChroniclesVxl3D` 真 3D 犀牛/磁暴/灰熊/幻影/光棱/防空车/空降运输机/第四幕巨型光棱泰坦 Boss 极昼审裁者、`ChroniclesRa2Structures3D` 真 3D 哨戒炮含操炮手/防空炮/磁暴线圈/盟军建造厂/光谱塔、`TpsRa2Billboard` 2× 动态步兵，同步接入全局玩家阵营色与自动避让敌方色），支持 360° 缓慢旋转、每 2.4s 自动轮换以及点击 **`◀` / `▶`** 或键盘 `← / → / A / D` 随时手动切换浏览本幕上场单位；同步动态渲染四幕战区推进路线图（「已完成 ✓ / 正在部署 / 待推进」）、当前装备武器与强化档案、本幕敌情侦察芯片与斜切红橙→暖金分段进度条，完整接入大厅「出击」（异步 `ResourceLoader.load_threaded_request`、防重入 `ERR_BUSY`、失败重试/返回）、局内「重新挑战」及幕间切图转场。
  - **炉火双货币武器养成体系**（[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[progress.gd](iron_tide/scripts/chronicles_tps/progress.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)）：在大厅新增独立「武器养成」页签（含左侧英雄展开子菜单与可改造提示），所有武器锻造与部件强化均消耗 **军需券 + 战略核心** 并展示双资源图标与精确数量、已解锁武器明确标注「装备（免费）」切换；提供 3 把特色主武器——制式「老兵冲锋步枪」、64 发大弹链压制「炉心重机枪」（`1,200 军需券 + 35 战略核心`）与高伤反甲附带铝热灼烧的「龙息穿甲步枪」（`2,200 军需券 + 68 战略核心`），以及 4 大全武器通用改造部件（`重型膛线枪管` 伤害/射程、`精密机匣击发` 射速/散布、`扩容供弹弹鼓` 弹容/换弹、`红星穿甲弹芯` 爆头/反甲拆建筑与 Lv.3+ 炽金曳光，各 Lv.0–5）；持久化写入 `user://chronicles_tps_progress.json`，真实生效于 TPS 战斗伤害、射速、弹容、换弹、射程、爆头倍率、载具/建筑穿甲增伤、铝热持续灼烧、战斗 HUD 右下武器名 `+N` 徽标及 FPS 加载界面战备档案（默认未强化态 100% 保持原版数值零回归）。
  - **验证范围**：Godot 4.7.2 无头 `--import` 0 报错，隔离存档通过扩充本幕上场单位展示与切换断言的专项 [chronicles_fps_loading_and_weapon_regression.tscn](iron_tide/tests/chronicles_fps_loading_and_weapon_regression.tscn) **49 / 49 全通过（0 失败，stderr 0 字节）** 与 [chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13 全通过（0 失败，stderr 0 字节）**；同步复跑 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) 确认本改动零脚本/着色器报错。设计稿经无头 Edge 1920×1080 渲染目检，有头实机 3D 上场单位展台取景、切换观感与新武器手感待试玩确认；详见 [SESSION_2026-12-01_FPS_LOADING_SVG_DESIGN.md](iron_tide/docs/memory/SESSION_2026-12-01_FPS_LOADING_SVG_DESIGN.md)。

- 全面重构「英雄列传」FPS/TPS 模式的 **第四幕独立起义地图 Boss 战、主流顶部超宽 Boss 大血条、三档难度真实机制分级、强化兵种克制与光棱开炮修复**：
  - **独立第四幕《海参崴冰港 · 终极 Boss 决战》与大厅快捷选幕**（[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[progress.gd](iron_tide/scripts/chronicles_tps/progress.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)）：基于正版《红警3：起义时刻》3D 实景战役地图 `vladivostok_harbor`（`144m×120m`）调校独立第四幕 Boss 决战广场（24m 开阔主战场 + 4 座防光棱重钢高掩体 + 5 座沙袋阵地 + 侧翼光棱充能塔），实装基于真 3D `SREF.v3d` 放大的巨型重甲终极 Boss「极昼审裁者 · 超重型光棱泰坦」（P1/P2/P3 三阶段亲卫增援、可被重钢掩体格挡的蓄力光棱主炮预警线、分级重炮齐射）；第三幕拆完老巢后开启撤离光柱无缝衔接入第四幕，第四幕开局自动配发 1 辆己方先锋犀牛坦克与保底 750 补给，并在列传大厅章节卡新增一至四幕快捷起始幕次选择。
  - **常规主流顶部超宽横向 Boss 大血条**（[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)）：将原窄条升级为屏幕最上方居中横跨 62% 屏宽（`620~1180px`）× `24px` 厚重自绘战术大血条，具备延迟掉血暖白/金橙缓冲残影、33%/66% 金色菱形阶段分割刻度、实时阶段与护甲胶囊、Boss 聚能大招红金预警充能横幅及窄屏自动下移左上任务卡防重叠。
  - **三档难度真正机制分层与医疗箱/血量重平衡**（[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：炉火基础血盾标定为 `135 HP / 95 盾`、`[H]` 随身热汤瞬回 `50%`，常驻减伤封顶 `38%`（滑铲仍享 `+40%`），医疗箱全部接入场上上限、掉落冷却、38s 超时消散与满血满弹不空踩保护；**一档（标准）**定位于轻松畅玩（敌血 `0.78×`/敌伤 `0.58×`、脱战 4.5s 自动 `+4 HP/s`、医疗箱上限 3/10s、第四幕仅 1 座充能塔与单发齐射，不喝药亦可推进）；**二档（精锐）**作为战术标准档（敌血 `1.15×`/敌伤 `0.92×`、取消脱战自回、医疗箱上限 2/18s、双发齐射，需靠克制、掩体与 `[H]` 喝热汤）；**三档（绝境）**全面高压（敌血 `1.55×`/敌伤 `1.28×`、医疗箱上限 1/26s、Boss 蓄力加速/三连齐射/开局额外巡逻光棱与 P3 增援、AI 建造提速 `+25%`）。
  - **强化兵种克制矩阵与修复光棱开不出炮**（[combat_rules.gd](iron_tide/scripts/chronicles_tps/combat_rules.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：显著拉开红警2 弹头×护甲差距（轻武器打重甲压至 `15%`/卧倒 `26%` 并弹反甲战术提示，穿甲/磁暴打重甲提至 `140%/145%`，防空对空 `215%`，光棱拆建 `220%`/打重甲 `45%`）；将光棱坦克 `SREF` 射程提至 `48m`、放开远程索敌距离门槛、抬高炮塔棱镜发射点、新增被 3D 掩体遮挡时退冷却并侧移绕障机制（`handle_shot_blocked()`），并实装光棱命中后周围 `5.8m` 内最多 3 目标的 `45%` 真实折射分支伤害。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `chronicles_tps_regression` **255 / 255（0 失败，本模块 0 脚本报错）**、`uprising_map_regression` **40 / 40**、`chronicles_fps_tower_placement_regression` **13 / 13**、`chronicles_fps_enemy_seek_regression` **10 / 10**、`chronicles_fps_power_limit_regression` **9 / 9**、`chronicles_molotov_regression` **13 / 13**；一/二/三档实机战斗手感、第四幕 Boss 战节奏与顶部超宽大血条观感待试玩确认，详见 [SESSION_2026-12-01_FPS_ACT4_BOSS_AND_DIFFICULTY.md](iron_tide/docs/memory/SESSION_2026-12-01_FPS_ACT4_BOSS_AND_DIFFICULTY.md)。

- 整关移植《红色警戒2：尤里的复仇》苏联第 02 关 **《似曾相识》（Operation: Deja Vu · `SOV02SMD`）**，现已在「战役指挥室 → 苏军战役」开放出击（位列《时空转移》与《首脑游戏》之间），并完成片头 CG 转码、精准中文字幕、建筑攻击链路与有头实机画面验收：
  - **原版雪地黑森林战场、2× 细节景物与片头 CG / 中文字幕**（[native_map_source.mjs](ra2pipe/native_map_source.mjs)、[export_sov02_retail.mjs](iron_tide/tools/export_sov02_retail.mjs)、[sov02_media.mjs](iron_tide/tools/sov02_media.mjs)、[campaign_cg_catalog.gd](iron_tide/scripts/ui/campaign_cg_catalog.gd)、[hollywood_subtitles.gd](iron_tide/scripts/ui/hollywood_subtitles.gd)）：从 Steam 零售 `mapsmd03.mix` 完整烘焙 `SNOW` 雪地地形（17,860 格、1,105 矿格、3,811 坡格四角高度重投影，静态检测 0 review / 0 regression），装配 495 棵雪地树木、139 座原图建筑（含 19 种雪地 2× 细节页建筑、`CALAB` 爱因斯坦实验室、`CAOUTP` 科技前哨站、`CAGEFGL_A` 德军旗帜动画、东部 64/256 血量可争夺中立矿厂与 `BadGuy3` 幕后电站群）、242 格完整连接且可右键拆毁的 `GAWALL`/`GASAND` 覆层防御工事、32 辆载具与 41 名步兵（含雪地北极熊 `POLARB`）；已将零售 `S02_F00E.bik` 转码为 `55.21s` 全屏片头 `S02_F00E.ogv` 与收藏封面 `S02_F00E.webp`，接入 CG 收藏苏军目录自动升序（`01→02→07`）与 11 句原声校准时间轴中文字幕，同时修复片头回调被 GC 回收导致的开局死锁并压缩开场导览为 21.5s 无空窗节奏（左下醒目「跳过开场简报 (Space / Esc)」不遮挡单位菜单）。
  - **86 条零售任务触发器、81 条本图 AI、苏军红侧栏与实机建筑攻击修复**（[deja_vu.gd](iron_tide/scripts/world/deja_vu.gd)、[deja_vu_ai.gd](iron_tide/scripts/world/deja_vu_ai.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[house_color.gd](iron_tide/scripts/core/house_color.gd)、[campaign_house_economy.gd](iron_tide/scripts/world/campaign_house_economy.gd)）：完整接入 86/86 零售触发器与 10 条解码零售索菲亚/EVA 语音、81/81 本图 AI 规则（含困难难度超时空伊文 `CIVAN` 与德军坦克杀手 `TNKD`）、10 房原版阵营色、红色苏军 HUD 与建造列表、7 敌房独立金库/95 个 `BaseNodes` 重建及三难度资金箱（5/3/1）；根治实机「碉堡/兵营看起来像贴图且无法攻击」问题——通过 `reed_watch` 保持简报揭示的德军前哨与实验室/超时空仪实时可见不退化为迷雾残影、交控时彻底解除玩家 54 先遣单位的 `deja_vu_team` 脚本抢控与 `hold_position` 固守、补齐 242 格围墙沙袋的 `allied_first_overlay` 与 `native_wall_pitch`（闭合连接且可右键拆除）、并让爱因斯坦超时空仪在移交 `BadGuy2` 前保持静默不提前广播倒计时。
  - **验证范围与待验项**：Godot 4.7.2 隔离 `APPDATA`（`--campaign-test-no-autosave`）通过 [deja_vu.tscn](iron_tide/tests/deja_vu.tscn) 全套 10 组无头回归——基地与深水区规则审计 **34/34**（展开 `NACNST` 零盟军/尤里建造项、超时空仪 600s 充能、幻影雪地松树伪装、31 类引用单位完整注册、全部建筑有效深度 `z_index`、敌军大兵通过 `op 1,79` 真实入驻爱因斯坦谷仓 `CAFARM01` 并同步 `BadGuy2` 房名、工业工厂 `NAINDP` 75 折 `900→675`、46 油桶打爆 AoE 炸伤、8 类新增 AI 脚本 opcode 零报错执行、冷读保留矿厂 `capturable=true` 与零盟军项）、建筑攻击与字幕专项 **17/17**、片头与 CG 收藏回看 **15/15**、片头→导览间隙冷读 **5/5**、自然开场交控 **10/10**、主线与写档 **35/35**、独立进程中段冷读 **7/7**、全灭失败 **5/5**、本图 AI 81/81 矩阵 **7/7（81/81 规则全通过）**、三难度回归 **18/18**，以及全仓斜坡审计 `all_map_slope_audit` **51/51**、跨战役房色防回归 `yr_campaigns_house_colors` **29/29**；有头 1280×720 实机窗口截屏 **15/15（0 失败）** 并完成全部 9 张截图逐张目视验收（含片头实时中文字幕、展开 `NACNST` 纯苏军红色建造栏、完整闭合雪地沙袋/围墙与 4 辆犀牛坦克真实右键集火摧毁德军前哨建筑）；同步补齐敌方分房工厂前置防串科技、迷雾残影雷达房色、5% 间谍窃款、`yuri_support` 分房映射、`_check_end()` 防误判双保险与旧存档幂等兼容迁移。声卡外放音量平衡与玩家全程手动三难度自然通关待试玩确认，详见 [SESSION_2026-12-01_SOV02_DEJA_VU.md](iron_tide/docs/memory/SESSION_2026-12-01_SOV02_DEJA_VU.md)。

- 按原认可设计案 [terror-drone-rift-hunter-large-v1.png](docs/concepts/progression-expansion-2/terror-drone-rift-hunter-large-v1.png) 重建恐怖机器人皮肤 **「缝隙猎蛛」（`rift_hunter`）** 的高精硬表面 3D 模型与 GGX PBR 离线烘焙管线，替换原 40 行极简积木外观（数值、碰撞、1.4× 比例、技能与售价保持不变）：
  - **14,786 三角面硬表面重建与解析两段 IK 骨骼**（[rift_hunter_pbr.mjs](ra2pipe/rift_hunter_pbr.mjs)、[night_hunter_models.mjs](ra2pipe/night_hunter_models.mjs)）：重塑宽厚低伏的 5 段阶梯叠片黑曜石脊甲与 4 段侧甲（带倒角磨白边与铆钉）、凹槽包覆的弧形发光红目镜（替代原圆管）、3 条嵌入式脊背红光状态灯、前腹外露的 14 齿旋转圆锯盘，以及 4 条采用解析两段 IK 驱动的粗壮机械足（髋鼓、双路铬钢液压活塞、圆形银钢膝鼓、零穿模双层曲面深红镰刀护膝、圆形踝节与宽厚棱面银钢刀足）；完整烘焙 32 向 × 11 姿态（站姿 + 8 帧连续对角步行 + 收腿/伸腿扑击）。
  - **GGX PBR 离线着色与着色器通道精准对齐**（[rift_hunter_mesh32.png](iron_tide/assets/cosmetics/night_hunters/rift_hunter_mesh32.png)、[rift_hunter_mesh32.json](iron_tide/assets/cosmetics/night_hunters/rift_hunter_mesh32.json)）：引入平滑顶点法线与锐利外边框倒角分离、三点棚拍光 + 环境反射、640×640 3×3 PCF 软自阴影、12 采样缝隙 SSAO 与 2× SSAA，并将烘焙填充倍率提至 `1.42` 显著提高 192px 图格清晰度；严格隔离深红护膝阵营色通道、中性黑曜/银钢通道与目镜/脊灯自发光通道，完整兼容 `night_hunter.gdshader` 12 阵营色实时换色、呼吸光晕与断电熄灯。
  - **验证范围**：Godot 4.7.2 无头 `--import` 刷新 Mipmap 零报错；隔离存档无头实测通过 [night_hunter_skin_regression.tscn](iron_tide/tests/night_hunter_skin_regression.tscn) **4,490 / 4,490**，未激活隔离私有桌面真实 GPU（RTX 5060 Ti / OpenGL Compatibility）实测通过 **4,755 / 4,755（0 失败，日志零脚本/着色器错误）**，覆盖全部 352 帧边距/锚点/四足支撑、红蓝阵营色换色、呼吸灯/断电熄灯与 1.4× 实机渲染对比；有头实机动态步态与战场观感待用户确认，详见 [SESSION_2026-12-01_RIFT_HUNTER_PBR_REMODEL.md](iron_tide/docs/memory/SESSION_2026-12-01_RIFT_HUNTER_PBR_REMODEL.md)。

- 全面重构驻防基地「技能抽卡」UI，解决常规技能卡（95+ 张）与英雄契约（10 个）过多导致旧单列瀑布流与下拉框难以浏览培养的问题：
  - **固定顶部招募指挥条与交互式抽卡结果**（[skill_pool_view.gd](iron_tide/scripts/ui/skill_pool_view.gd)、[meta_screen.gd](iron_tide/scripts/screens/meta_screen.gd)）：将原顶部多段常驻概率与图例文案收纳进可折叠「规则与概率」抽屉，左侧展示总收集进度、兑换碎片/技能券余额与「技能卡演示」入口，右侧固定排布每日免费单抽（明确标注「免费」）、单抽与十连抽按钮（按实际消耗显示技能券/钻石图标、名称与混合支付明细）；并将一级分类导航合并至顶栏底部且全面收紧顶栏内边距与按钮高度，将上方富余垂直空间释放给双栏工作台；抽卡后在顶栏下方展开交互式结果卡片流，点击任意抽出的常规卡或英雄契约芯片即可直接定位到详情面板并可一键收起。
  - **分类导航 + 常规技能左右双栏工作台**（[skill_pool_view.gd](iron_tide/scripts/ui/skill_pool_view.gd)、[skill_pool_entry.gd](iron_tide/scripts/ui/skill_pool_entry.gd)）：新增横向分段导航（`全部常规` / `通用` / `多单位` / `专属` / `已退池` / `★ 英雄契约`，挂接可升级/传说可解锁红点）；左栏提供实时关键词搜索（匹配卡名、兵种与效果）、槽位（全部/W主动/被动）、品质（传说/史诗/稀有/普通）、状态（可培养与可解锁/已拥有/未拥有/新内容）与排序多维筛选，卡片升级为带图标、稀有度色条、持有等级与权威悬停提示的自适应 1～4 列等宽砖块，且左下技能池的「W 主动技能」与「被动技能」分区标题均支持一键点击折叠/展开以压缩列表空间（折叠状态跨刷新保留，主动切换单一槽位或跳转定位卡牌时自动展开对应分区）；右栏提供紧凑聚焦详情与贴底固定的升级/兑换操作卡（将「▶ 查看演示」并入卡头右侧消除整行空白、正文已含「适用：」时隐藏顶部重复行、「全等级成长对比」对常规简短条目采用 2×2 双列网格且扩展卡自动提取变化短子句，使常规分辨率下右栏一屏完整展示、自动隐藏右侧垂直滚动条），并在「效果预览与成长（Lv.0 ～ Lv.3）」正文与「全等级成长对比」明细中通过词元级多等级 LCS 差异对比与四档斜杠数值（如 `10／13／16／20`）档位识别，自动为随等级产生变化的数值与词条绘制高亮下划线（静态固定数值与 `Lv.X` 前缀不误标）。
  - **英雄契约左右双栏工作台**（[skill_pool_view.gd](iron_tide/scripts/ui/skill_pool_view.gd)、[furnace_contract_panel.gd](iron_tide/scripts/ui/furnace_contract_panel.gd)、[expansion_contract_panel.gd](iron_tide/scripts/ui/expansion_contract_panel.gd)、[hero_contract_reward.gd](iron_tide/scripts/ui/hero_contract_reward.gd)）：切入「英雄契约」后左栏以紧凑列表总览全部 10 个契约的开启/完成/任务进度与红点，右栏仅展开当前选中的单个契约任务、奖励卡与演示，消除 10 个超长面板竖直堆叠，并补齐开启契约（兑换碎片）与奖励卡升级（战略核心）按钮的资源图标。
  - **验证范围**：新增 [skill_pool_ui_regression.tscn](iron_tide/tests/skill_pool_ui_regression.tscn) 并同步适配相关卡池回归测试；Godot 4.7.2 无头隔离存档沙箱（隔离工作区并发编辑中的 `technology_tree.gd` 临时解析报错）实测通过扩充左下分区折叠、全卡池差异下划线及 1280×720 / 1600×900 / 2048×1152 三分辨率右栏零垂直滚动条断言的 `skill_pool_ui_regression` **75 / 75**、`daily_free_draw_dot_regression` **23 / 23**、`progression_new_regression` **68 / 68**，并确认既有 `furnace_contract_regression` 技能卡池/三分辨率布局及 `academy_regression` 卡池预览均无回归；有头专项测试（`progression_upgrade_regression`、`skill_pool_hover_regression`）与有头实机折叠手感及排版观感待试玩确认，详见 [SESSION_2026-12-01_SKILL_POOL_UI_REDESIGN.md](iron_tide/docs/memory/SESSION_2026-12-01_SKILL_POOL_UI_REDESIGN.md)。

- 将单机 SLG《铁潮：战区指挥》重构升级为 **V5 实时活沙盘（RTwP）+ 现场建造 + 严格纯黑幕（Shroud）** 玩法，解决回合制打卡枯燥与上手门槛高的问题：
  - **实时时间流逝、现场拍建筑与大地图实时交火**（[realtime_sim.gd](iron_tide/scripts/warzone/realtime_sim.gd)、[manager.gd](iron_tide/scripts/warzone/manager.gd)、[screen.gd](iron_tide/scripts/warzone/screen.gd)、[map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd)）：新增顶栏 `⏸ 暂停(Space)` / `1×` / `2×` / `4×` 变速控制、实时秒表、每秒连续资金流入（含金色 `+$XX` 飘字）与下波敌袭倒计时预警；拖动或右键下达跨多格沿真实公路平滑行军，遇敌直接在大地图爆发实时炮火交锋（含 3D 炮弹/防塔光束特效），可随时点击交火条上的「⚔ 亲自接管 RTS 战场」无缝切入真实红警 RTS 微操；右侧新增可折叠红警风格「现场快建栏」（建筑/防塔/造兵三页签，支持瞄准绿圈往大地图直接拍下并实时读条竣工、一键「📡侦察黑幕(1⚡)」与「🔁自动补兵」）；攻克重要据点自动暂停并弹出「3 选 1 战地空投强化」，顶部附带极简 3 步新手轻引导条。
  - **严格纯黑幕战争迷雾（Shroud）**（[map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd)、[rules.gd](iron_tide/scripts/warzone/rules.gd)、[map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd)）：移除旧半透明蓝球云团，在 3D 沙盘上方实装 `160×96` 动态纹理驱动的连续纯黑幕遮罩 Shader（未侦察区域 `alpha = 0.992` 纯黑不透底、已探暗雾 `alpha = 0.44`、实时视野全透明），同步纯黑幕化右上雷达小地图与敌军情报过滤——未侦察前所有敌军、敌方基地与敌军行军彻底隐没于黑幕，随我军沿路开进、建雷达或呼叫侦察机实时撕开黑幕。
  - **验证范围**：新增 [warzone_realtime_shroud_regression.tscn](iron_tide/tests/warzone_realtime_shroud_regression.tscn)（**28 / 28**）；Godot 4.7.2 无头隔离存档实测全套 **13 套战区专项回归共 607 / 607 项全通过（0 失败、0 Shader 报错）**；有头实机窗口下 3D 纯黑幕边缘观感、右侧快建侧栏排版与实时敌袭节奏手感待试玩确认，详见 [SESSION_2026-12-01_WARZONE_V5_REALTIME_SHROUD.md](iron_tide/docs/memory/SESSION_2026-12-01_WARZONE_V5_REALTIME_SHROUD.md)。

- 完整接入「英雄列传」FPS/TPS 模式 **全部 12 座《红警3：起义时刻》3D 建筑的原版骨骼动画、3D 物理坍塌毁坏、战损破洞烟火与 5 座防御建筑原版攻击/蓄能特效**：
  - **原版建筑资产全量补全**（[import_chronicles_animated.py](tools/ra3_mirage/import_chronicles_animated.py)、`iron_tide/assets/ra3/chronicles_animated/*`）：从正版起义流文件补齐全部 12 座建筑（苏联 4 建筑 + 盟军 8 建筑）的 `animations.json`（含待机/警戒/开火/蓄能/建造与 Visibility 通道）、盟军 8 建筑独立展开建造模型 `build_anim.json`（`*_BLD_SKN`/`AUMCV_TRANS`）、动态子件 `extras.json`（兵营/战车场/机场出兵门、战车场龙门吊 `GAG`、矿厂卸料臂 `ARM`、磁暴线圈电弧充能壳 `SSBaseDefenseAdvanced_Charge`）、12 座建筑原版 `collapse.json`（9–25 块 `*_COL` 碎块 + 官方 `DynamicsDraw` 物理参数）及 16 张原版 RA3 建筑攻击/破损贴图（全量开启 Mipmap，保留哨戒炮 `SOVIET_ANTI_INFANTRY` 操炮手无损兼容）。
  - **真 GPU 骨骼蒙皮动画与战损材质接入**（[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[tps_ra3_structure.gdshader](iron_tide/shaders/tps_ra3_structure.gdshader)、[tps_ra3_beam_fx.gdshader](iron_tide/shaders/tps_ra3_beam_fx.gdshader)）：接通电厂 `SBPowerPlant_IDLA`、建造厂 `ABConYard_IDLA`、矿厂 `ABRefinery_IDLA` + 卸料臂、机场 `ABAirfield` 雷达、战车场 `GAG` 吊臂、兵营/战车场/机场产兵开门 `*_DOOR`、哨戒炮 `AIDA`/`ATKA` 与苏联 `*_BLD`/盟军 `*_BLD_SKN` 建造动画；全 12 座建筑接入原版 `DamagedTexture`（`SBBuilding_Holes` / `ABBuilding_Holes`）随掉血呈现焦裂破洞与暗红余烬，并新增双层滚动加法光效着色器 `tps_ra3_beam_fx.gdshader` 驱动磁暴充能电弧壳与光谱塔 `ATTACKGLOW`。
  - **12 座建筑原版 `*_COL` 3D 物理坍塌与全建筑受损烟火**（[ra3_structure_collapse.gd](iron_tide/scripts/chronicles_tps/ra3_structure_collapse.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：敌我全部 12 座建筑被摧毁时不再原地蒸发，而是在原位无缝生成 9–25 块原版 `*_COL` 碎块按官方物理参数炸裂抛飞、落地弹跳滚落、拖曳黑烟火星并最终沉降淡出；敌方建筑与玩家防御塔/磁能反应炉在血量 `<60%` / `<30%` 时均在多处结构点喷出黑烟、火星与 RA3 火焰，通电电厂与矿厂同步冒出运行蒸汽。
  - **5 座防御建筑预攻击蓄能与原版 RA3 攻击特效**（[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：磁暴线圈与盟军光谱塔锁敌冷却尾段自动点亮原版 `SSBaseDefenseAdvanced_Charge` 缠绕电弧壳 / `ATTACKGLOW` + `PATK` 与塔顶收缩聚焦环；实战开火叠加原版 RA3 专属特效——哨戒炮/碉堡 `FXMuzzleSoviet01`/`FXMuzzleAllies01` + `FXTracer` + 黄铜抛壳、防空炮 `FXMuzzleSovietTank` + `FXSmoke01`、磁暴线圈 `FXLightning` 双层流动电弧光带 + `FXLightningTeslaHit`/`FXLightningHitMJ01`、光谱塔 `FXAlliedPrismBeam` 双层流动宽光棱主束 + `FXPrismMuzzle02`。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增专项 [chronicles_fps_ra3_building_fx_regression.tscn](iron_tide/tests/chronicles_fps_ra3_building_fx_regression.tscn) **14 / 14 全通过（0 失败，stderr 为空）**，并复测通过 `chronicles_fps_tower_placement_regression` **13 / 13**、`chronicles_molotov_regression` **13 / 13**、`chronicles_fps_enemy_seek_regression` **10 / 10**，以及 `chronicles_fps_defense_attack_regression` 与操炮手融合相关全部 **23 项通过（stderr 为空）**；有头实机动画、坍塌碎片与蓄能攻击光效观感待试玩确认，详见 [SESSION_2026-12-01_FPS_RA3_BUILDING_ANIM_COLLAPSE_FX.md](iron_tide/docs/memory/SESSION_2026-12-01_FPS_RA3_BUILDING_ANIM_COLLAPSE_FX.md)。

- 完成战场主干热点性能优化第二十六批（`O141–O146`，尤复速度 4 基准节奏、开启 Auto W `--include-auto-w` 口径，保留 15 Hz 物理目标与全画质规模）：
  - **6 项大热点同源 0 差异优化全部同步合入（0 项判退）**：
    - **O141（全工程性能计数器零开销门控）**（[battle_call_counters.gd](iron_tide/scripts/world/battle_call_counters.gd) 及全仓 28 个调用脚本）：统一顶层 `const _COUNTERS` 并以 `owner != 0` 门控全部 `enter(...)` / `iterations(...)` 调用（零 leftover），正常游玩与 `--frame-only` Release 下彻底跳过 ~3,338 次/帧无效跨脚本调用，开启采样冒烟保留 69 采样点 `8,162` 次调用完整不丢（ABBA **−54.80%**）。
    - **O142（`FogOfWar` 零 CoW `VacatedScratch`）**（[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)）：新增 `VacatedScratch` 与 `_empty_bytes`，在 `_hold_vacated_scouts()` 原地复用缓冲与 `Array[int]` 消除每次移动单位 50KB `PackedByteArray`/`PackedInt32Array` CoW 深拷贝，并在写回 `visible_cells`/`explored_cells` 前降引用计数至 1 实现原地写入（622 侦察单位 ABBA **−3.75%**，0 差异）。
    - **O143（`Unit._physics_process` 大热点减负）**（[unit.gd](iron_tide/scripts/units/unit.gd)、[allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd)、[auto_w.gd](iron_tide/scripts/units/auto_w.gd)、[veterancy_indicator.gd](iron_tide/scripts/ui/veterancy_indicator.gd)、[healing_indicator.gd](iron_tide/scripts/ui/healing_indicator.gd)）：`AlliedAbilities.tick_actor` 与 `AutoW.tick` 返回变更标记仅在实际变动时调 `_sync_special_flags()`；晋升/治疗指示器维护静态 `_active_ids` 替代每帧 2 次 `has_meta`；6 项 finish FX 属性自动维护 `_has_finish_fx`、`setup()` 预计算 8 个稀有单位 `_has_special_uid_tick`、`_ready()` 缓存 `_cached_instance_id` 并复用 `phys_frame`/`self_id`（341 单位 ABBA **−56.52%**，0 差异）。
    - **O144（`Battle.actor_visible_to` & `FogOfWar._publish_combat_sight` 成长单位可见性解放）**（[battle.gd](iron_tide/scripts/world/battle.gd)、[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd)、[expansion_talents.gd](iron_tide/scripts/units/expansion_talents.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)）：新增 `AlliedAbilities._dive_cloak_ids` 精确追踪黑鹰 `dive_cloak` 活跃单位，消除满编几乎全员因持有 `progression_v1` 误触发双层隐身查表的问题，复用强类型 `u: Unit` 并在 `_publish_combat_sight` 动态选择 `vis_mask` 解放 95%+ 视野内成长敌军免回落 `actor_visible_to`（345×6 核对 + 合成隐身/显形 0 差异，1,035 敌对对 ABBA **−77.75%**）。
    - **O145（`UnitSelectionOutline.capture` 稳态早退与 `Unit._traffic_collision_exceptions` 标量内联）**（[unit_selection_outline.gd](iron_tide/scripts/ui/unit_selection_outline.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)）：`Layer` 新增 `last_dest` 在 `destination.grow(w)` 前做全参数稳态早退（ABBA **−35.02%**，0 差异）；`_traffic_collision_exceptions` 外提 `ox`/`oy`/`base_reach`/`teams`/`my_team`/`self_ground`，改标量距离平方并内联敌我判定跳过非友军跨脚本调用（345 单位 538 例外 ABBA **−28.49%**，0 差异；保留 `known_world = null` 第三参数）。
    - **O146（`Battle._update_depth_order` & `Battle._draw_hp_overlay` 减负）**（[battle.gd](iron_tide/scripts/world/battle.gd)）：`_update_depth_order` 条件清零 `occluded_by_bridge`、合并 `SF_DEPTH` 单次门控并拆分非空军快路跳过 95%+ 地面单位 4 重 `deck` 检查（345 单位 ABBA **−11.59%**，0 差异；保留生产出厂斜坡与三阵营重工逻辑）；`_draw_hp_overlay` 外提 `HealingIndicator._active_ids` 替换每单位 `u.has_meta`（ABBA **−90.18%**，0 差异）。
  - **实测结果与待验证范围**：
    - 16 套官方无头回归共 **70,357 / 70,357 项全绿（0 失败，零新增脚本错误）**（含 `fog_rules` 582、`fog_expiry_equivalence` 714、`fog_hold_equivalence` 300、`allied_abilities` 240、`passing_traffic` 872、`attack_outline` 34、`friendly_outline` 82、`building_membership` 1,202、`passage_index` 65,732、`yr_movement` 284 等）；生产仓库已双向同步（因并行会话正编辑 `scripts/warzone/` 与 `allied_retail_script.gd`，生产主工程整场景加载待并行会话收尾后复验，日志确认本批同步文件 0 报错）。
    - 30s 开启 Auto W 满编原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；虽宿主机 `otherCPU(meas)` 从 `26.9%` 进一步升至 `34.9%` 使 6 个未改基准函数被动偏慢 `+1.13%`）仍逆势录得整帧提速 **`10.80 → 11.30 FPS`**、P95 **`137.88 → 131.24 ms`**、P99 **`183.63 → 155.93 ms`**、实际物理步 `320 → 338`（模拟 `64.00s → 67.67s`），全脚本总自耗直降 **`115.934 → 104.855 ms/f`（−9.56%，单帧省 `11.08 ms/f`）**，玩法自耗 **`61.662 → 59.452 ms/f`（−3.58%，等 CPU −4.66%）**：`Unit._physics_process` 含子 **−4.12%（−1.564 ms/f）**、`Unit._sync_special_flags` 调用 **−11.7%**、`Battle.actor_visible_to` 调用 **−9.6%** / 含子 **−13.0%**、`FogOfWar._publish_combat_sight` 含子 **−10.4%**、`Unit._ordinary_weapon_visibility` 含子 **−45.0%**、`Battle._update_depth_order` 自耗 **−7.6%**、`Unit._traffic_collision_exceptions` 含子 **−6.91%**（`friendly_unit_pair` 含子 **−50.3%**）、`FogOfWar._hold_vacated_scouts` 含子 **−3.26%**、`UnitSelectionOutline.capture` 单次 **−5.8%**、`Battle._draw_hp_overlay` 自耗 **−2.9%**，零成本转移。
    - Release 无头 Frame-Only 双档恰逢重度抢核窗（1.5× `otherCPU 58.9%/59.9%` 录得 `12.40 FPS` / P95 `167.53 ms` / `350` 步 / 模拟 `69.97s`；1.0× `otherCPU 40.4%` 录得 `19.93 FPS` / P95 `86.99 ms` / `431` 步 / 模拟 `57.57s`，均 0 报错，严禁与 O134 低载窗跨载硬比）。干净低载同档 A/B 与全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收待后续持续收口后执行；详细记录见 [SESSION_2026-12-01_PERF_BATCH_O141_O146.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O141_O146.md)。

- 重构百合子「私信与礼物」页的好感属性区域为独立 **「好感属性养成」卡片面板**，解决原纯文本像功能描述且看不到各项等级的问题：
  - **独立养成卡片与逐项等级进度条**（[yuriko_school.gd](iron_tide/scripts/screens/yuriko_school.gd)）：将原单行文字摘要升级为带独立底色与边框的 `AffinityGrowthPanel`，顶部新增总养成进度/待分配等级徽章（`待分配 +X 级 · Y / 100`、`已养成 Y / 100 级`、`全部满级 · 100 / 100`）；5 项属性（驻场时长、生命上限、攻击力、移动速度、技能冷却）各占一张等高养成槽，依次呈现矢量图标、属性名与每级步长、当前累计加成值（驻场同步标出好感增量如 `214 秒（+34 秒）`）、等级徽章（`Lv.X / 20` 或满级暖金 `MAX · Lv.20/20`）、`0–20` 级圆角进度条及完整悬停详情；当存在待选升级时，对应抽中属性槽自动青绿高亮并标出「本次可选」，与面板底部带图标的升级按钮联动。
  - **验证范围**：在 [yuriko_bonds_regression.gd](iron_tide/tests/yuriko_bonds_regression.gd) 新增 0 级、临近满级与全部满级 14 项面板断言；Godot 4.7.2 无头隔离存档实测通过 [yuriko_bonds_regression.tscn](iron_tide/tests/yuriko_bonds_regression.tscn) **537 / 537**、[yuriko_school_regression.tscn](iron_tide/tests/yuriko_school_regression.tscn) **1,477 / 1,477**、[yuriko_scroll_regression.tscn](iron_tide/tests/yuriko_scroll_regression.tscn) **22/22 + 8/8** 及 1280×720 / 1920×1080 双分辨率几何巡检 **0 失败**（5 张卡片等高 `55 px`、零溢出零重叠，本改动脚本零报错）；有头实机配色层次与悬停观感待试玩确认，详见 [SESSION_2026-12-01_YURIKO_AFFINITY_GROWTH_UI.md](iron_tide/docs/memory/SESSION_2026-12-01_YURIKO_AFFINITY_GROWTH_UI.md)。

- 修复「百合子手记」持有「日常日记」可解锁日常活动时 **「日常活动」缺少红点提示** 的问题：
  - **全链路补齐可解锁日常活动红点**（[yuriko_school.gd](iron_tide/scripts/units/yuriko_school.gd)、[yuriko_unread.gd](iron_tide/scripts/units/yuriko_unread.gd)、[yuriko_school.gd](iron_tide/scripts/screens/yuriko_school.gd)）：新增 `Book.can_unlock_diary()` 统一判定“已与百合子相遇、活动尚未解锁且持有足够日常日记”，将 `Unread.section(1)` 与 `Unread.mark_entry()` 接入可解锁日记活动检查，并在「日常活动」列表的可解锁按钮上挂载 `AttentionDot`（提示「可用日常日记解锁」），同步联动主菜单、驻防基地与 CG 收藏的「百合子手记」入口红点及顶栏「日常活动」标签红点；消耗日记解锁后剩余锁定项立即清红点、新解锁项转为未读红点直至读完清零，且全部日记活动解锁后多余日记不产生幽灵红点、未相遇状态不误亮红点。
  - **验证范围**：在 [yuriko_school_regression.gd](iron_tide/tests/yuriko_school_regression.gd) 新增 `check_daily_activity_red_dot()` 覆盖外部三入口、标签栏、列表按钮、解锁消耗与多余日记防幽灵红点全链路；Godot 4.7.2 无头隔离存档实测通过 [yuriko_school_regression.tscn](iron_tide/tests/yuriko_school_regression.tscn) **1,477 / 1,477** 与 [yuriko_bonds_regression.tscn](iron_tide/tests/yuriko_bonds_regression.tscn) **537 / 537**（均 0 失败，本次改动相关脚本零报错）；有头实机窗口下红点视觉观感待试玩确认，详见 [SESSION_2026-12-01_YURIKO_DAILY_ACTIVITY_RED_DOT.md](iron_tide/docs/memory/SESSION_2026-12-01_YURIKO_DAILY_ACTIVITY_RED_DOT.md)。

- 修复「英雄列传」FPS/TPS 模式 **苏联哨戒炮（`SENTRY` / `sb_sentry`）缺少操炮手** 的问题，完整补回原版《红警3：起义时刻》蒙皮动员兵操炮手与坐姿/开火骨骼动画：
  - **原版操炮手资产补全与剔除杂件**（[import_chronicles_animated.py](tools/ra3_mirage/import_chronicles_animated.py)、[sb_sentry/skin.json](iron_tide/assets/ra3/chronicles_animated/sb_sentry/skin.json)、[SUAntiInfantryInfantry.png](iron_tide/assets/ra3/chronicles_animated/sb_sentry/SUAntiInfantryInfantry.png)）：修复此前导出器仅读 `DiffuseTexture` 导致 `Infantry.fx` 子网格 `SOVIET_ANTI_INFANTRY`（贴图键名 `Texture_0`）被误判无贴图跳过的问题，同时过滤多余的悬空 `MOLOTOV` 子网格，保留 `NEWSKIN` 炮塔、`SOVIET_ANTI_INFANTRY` 操炮手与战损/坍塌数据。
  - **蒙皮操炮手、坐姿警戒/开火压枪动画与 Alpha 阵营色接入**（[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[tps_ra3_structure.gdshader](iron_tide/shaders/tps_ra3_structure.gdshader)）：新增蒙皮网格提交 `_commit_skinned_submesh()` 与 `extra_cull_margin` 防旋转误剔除，按原版 W3D 骨骼局部变换驱动 `SBBASEDEFENSEGROUND_AIDA`（警戒端坐扫视）与 `SBBASEDEFENSEGROUND_ATKA`（开火压枪后坐）动画并随 `turret` 骨骼 360° 同步旋转；放置全息预览与首帧即端坐握枪零 T-pose；着色器新增 `use_alpha_house_mask` 读取 `Infantry.fx` 漫反射 Alpha 通道实现全局阵营色实时换色并同步参与建造焊接扫描与受击微闪。
  - **验证范围**：Godot 4.7.2 无头 `--import`（0 报错）、Python 蒙皮几何/绕序/UV 自检通过，隔离存档通过扩充 2 项操炮手实机与全息预览断言的 [chronicles_fps_defense_attack_regression.tscn](iron_tide/tests/chronicles_fps_defense_attack_regression.tscn)（本次改动相关断言全部通过，含新增 2 项操炮手断言；融合复测 23/24，唯一无关失败项及 `stderr` 来自并行会话编辑中的 `scripts/warzone/realtime_sim.gd`，本次改动零报错）与 [chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13 通过**；有头实机哨戒炮操炮手观感与压枪动画待试玩确认，详见 [SESSION_2026-12-01_FPS_SENTRY_OPERATOR.md](iron_tide/docs/memory/SESSION_2026-12-01_FPS_SENTRY_OPERATOR.md)。

- 系统性收敛「英雄列传」FPS/TPS 战斗三幕与 3D「后花园」五大场景的 **全链路过强光照与过曝发白问题**：
  - **统一启用 Filmic 色调映射并压低全局照度**（[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[garden_builder_3d.gd](iron_tide/scripts/chronicles_tps/garden_builder_3d.gd)、[garden_extra_scenes_3d.gd](iron_tide/scripts/chronicles_tps/garden_extra_scenes_3d.gd)）：全 8 套 FPS/后花园 `WorldEnvironment` 由默认线性硬截断切换为 `TONE_MAPPER_FILMIC`（`exposure = 0.90`, `white = 2.6`），将三幕战斗环境光由 `0.92~0.96` 压至 `0.42~0.46`、主方向光由 `1.18~1.25` 压至 `0.58~0.72`、对向补光由 `0.48` 压至 `0.20~0.22`，同步收敛后花园与车库/指挥室/靶场/海港全局照度（环境光 `0.38~0.44`、主光 `0.58~0.76`、补光 `0.18`）及三幕地形/道路色乘。
  - **全面下调静态与战斗瞬态点光源能量并增强自然衰减**（[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[uprising_map_loader.gd](iron_tide/scripts/chronicles_tps/uprising_map_loader.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[garden_canvas.gd](iron_tide/scripts/chronicles_tps/garden_canvas.gd)、[hero_3d_visual.gd](iron_tide/scripts/chronicles_tps/hero_3d_visual.gd)、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)）：为全部 `OmniLight3D` 补齐 `omni_attenuation = 1.65~1.85` 防大面积白斑叠加，路灯/原版探照灯降至 `0.65~0.76`、篝火降至 `1.28 ± 0.16`、敌方建筑信标降至 `0.62~1.05`、枪口火光降至 `1.05`、爆炸与技能瞬态爆闪由 `4.8~14.0` 降至 `0.85~3.6`、燃烧池火光由 `5.2` 降至 `1.65`。
  - **收敛地形、建筑与载具材质的超倍反照率、镜面反光与全身自发光**（[uprising_terrain.gdshader](iron_tide/shaders/uprising_terrain.gdshader)、[tps_ra3_structure.gdshader](iron_tide/shaders/tps_ra3_structure.gdshader)、[tps_vxl_3d.gdshader](iron_tide/shaders/tps_vxl_3d.gdshader)、[tps_billboard_remap.gdshader](iron_tide/shaders/tps_billboard_remap.gdshader)、[uprising_map_loader.gd](iron_tide/scripts/chronicles_tps/uprising_map_loader.gd)、[ra3_prop_library.gd](iron_tide/scripts/chronicles_tps/ra3_prop_library.gd)、[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)）：地表显式降低 `SPECULAR = 0.22`、`roughness_base = 0.92` 消除雪地刺眼反光；收敛起义地图静态建筑（`albedo ×1.52 → ×1.06`, `emission 0.24 → 0.06`）、RA3 载具/道具（`×1.62 → ×1.12`, `emission 0.24 → 0.06`）、RA3 建筑着色器（`pow(0.84)*1.15`, `SPECULAR 0.38`, 基底自发光 `0.28 → 0.08`）与 VXL 载具着色器（`SPECULAR 0.38`, 基底自发光 `0.22/0.08 → 0.07/0.03`），微调步兵公告板 `ambient_tint` 融入柔和场景光。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过全 8 场景光照结构巡检 **81 / 81** 及 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **246 / 246**、[uprising_map_regression.tscn](iron_tide/tests/uprising_map_regression.tscn) **40 / 40**、[chronicles_molotov_regression.tscn](iron_tide/tests/chronicles_molotov_regression.tscn) **13 / 13**（均 0 失败、stderr 0 字节）；有头实机窗口下三幕与后花园整体亮度舒适度及暗部层次待重启试玩确认，详见 [SESSION_2026-12-01_FPS_LIGHTING_REBALANCE.md](iron_tide/docs/memory/SESSION_2026-12-01_FPS_LIGHTING_REBALANCE.md)。

- 扩充主菜单右栏「指挥部简报 · BRIEFING」至 **100 条（含实用玩法提示与大量游戏内 NPC 趣闻）并移除条数显示**：
  - **100 条文案池与随机洗牌轮播**（[menu_briefings.gd](iron_tide/scripts/ui/menu_briefings.gd)、[hud_main_menu.gd](iron_tide/scripts/screens/hud_main_menu.gd)）：新建 `MenuBriefings.TIPS` 收录 100 条不重复简报——包含 10 条核心玩法/快捷键简报、32 条覆盖全部 16 位远征联络人（林岚、沃尔科夫、苏砚、玛拉、娜佳、乔远、维拉、伊内丝、伊迪丝、萨米、格蕾塔、韩瑞珍、优素福、玛尔塔、卡洛、伊莱亚斯）的战地趣闻、22 条英雄名册/英雄列传/后花园趣闻、24 条经典兵种与战地后勤日常，以及 12 条卡斯蒂尔走廊与指挥部杂闻（全程严守防剧透原则）；主菜单进入时自动洗牌排布 100 条不重复轮播队列，移除标题栏右侧原 `BriefingCounterLabel`（`1 / N` 条数计数），保留 7 秒自动淡入淡出轮播、悬停暂停、点击「换一条 ›」/左键切下一条与右键回退上一条。
  - **验证范围**：在 [main_menu_ui_regression.gd](iron_tide/tests/main_menu_ui_regression.gd) 更新并扩充 100 条数量/唯一性、无条数标签、最长条目 1600×900 布局零溢出零重叠（实测尺寸 `541×79`）与左/右键切换及悬停暂停断言；Godot 4.7.2 无头隔离存档实测通过 [main_menu_ui_regression.tscn](iron_tide/tests/main_menu_ui_regression.tscn) **70 / 70 全通过、0 失败**（本改动相关脚本零报错）；有头实机主菜单观感与阅读节奏待试玩确认，详见 [SESSION_2026-12-01_MAIN_MENU_BRIEFING_100.md](iron_tide/docs/memory/SESSION_2026-12-01_MAIN_MENU_BRIEFING_100.md)。

- 保持尤复速度 4 档（30 规则刻/秒）战斗节奏不变，修复 **产线与建筑展开双倍重乘（对齐动员兵 1.05s 锚点）**、**气垫单位陆地半速 Bug** 与 **RA3 扩展单位工时/移速被 4 速翻倍** 问题：
  - **产线与建筑展开去重乘**（[battle_clock.gd](iron_tide/scripts/rules/battle_clock.gd)、[gm_console.gd](iron_tide/scripts/admin/gm_console.gd)）：将 `PRODUCTION_SCALE` 与 `PLACED_BUILDUP_SCALE` 改为 `60.0 / NORMAL_TICKS_PER_SECOND`（4 速下为 `2.0`，与 `Engine.time_scale = 2.0` 相乘后精准锁定 60 刻等效而非 120 刻），全三方经典产线恢复锚点：**动员兵 `1.05s`、美国大兵 `2.10s`、灰熊 `7.35s`、发电厂 `8.40s`、战车工厂 `21.00s`、矿场造矿车 `14.70s`**（仍随玩家倍速按钮成比例缩放）；同步将 GM 后台倍速卡标题更新为「基于尤复速度 4」。
  - **修复气垫单位陆地半速 Bug**（[unit.gd](iron_tide/scripts/units/unit.gd)）：对照 `ts-ra2` `HoverLocomotor.ts` 在 `terrain_move_factor()` 中排除 `yr_movement.locomotor == "hover"`，三方气垫运输船（`LCRF/SAPC/YHVR`）与遥控坦克（`ROBO`）不再在陆地平地/矿地被误乘 `0.5`（4 速下气垫船陆地 `0.90 → 1.80 格/s`、遥控坦克陆地 `1.50 → 3.00 格/s`，陆海同速；`YrMovement` 零售表值保留不变）；普通尤复步兵/坦克/舰船/飞机与两栖步兵移速规则保持不变。
  - **RA3 扩展单位工时与移速按 `NORMAL_SCALE` 归一**（[battle_clock.gd](iron_tide/scripts/rules/battle_clock.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[unit_flight.gd](iron_tide/scripts/units/unit_flight.gd)、[ra3_mirage.gd](iron_tide/scripts/units/ra3_mirage.gd)）：`production_seconds_native` 单位的 `production_scale()` 改为 `1.0 / NORMAL_SCALE`，并新增 `BattleClock.authored_speed()` 归一 `R3MIRAGE` / `R3FUTURE` / `R3HARBINGER` / `R3TESLA` / `R3APOC` / `R3REAPER` / `YURIKO` 的移速及旧档幂等迁移，消除 4 速下 2× 误加速（RA3 幻影回归 `15.0s` 工时与 `120 px/s` 墙钟移速、先锋炮艇回归 `180 px/s` 巡航 / `144 px/s` 盘旋 / `435 px` 半径）。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 13 套相关回归共 **1,866 / 1,866 项全绿（0 失败，stderr 0 字节）**——含 `battle_clock_regression` **622/622**、`yr_movement_regression` **288/288**、`battle_speed_settings` **22/22**、`economy_detail_regression` **234/234**、`navigation_building_regression` **42/42**、`production_clock_regression` **56/56**、`ra3_mirage_regression` **47/47**、`ra3_sdk_timing_regression` **116/116**、`ra3_expansion_regression` **45/45**、`ra3_gunship_flight_regression` **15/15**、`missile_reload_timing_regression` **60/60**、`american_paradrop_regression` **32/32**、`superweapon_damage_regression` **287/287**；有头实机试玩手感待确认，详见 [SESSION_2026-12-01_PROD105_HOVER_RA3_NORMALIZE.md](iron_tide/docs/memory/SESSION_2026-12-01_PROD105_HOVER_RA3_NORMALIZE.md)。

- 完成战场主干热点性能优化第二十五批（`O135–O140`，尤复速度 4 基准节奏、开启 Auto W `--include-auto-w` 口径，保留 15 Hz 物理目标与全画质规模）：
  - **6 项同源 0 差异优化全部同步合入（0 项判退）**：
    - **O135（载具残骸积分与绘制快路）**（[yr_vehicle_debris.gd](iron_tide/scripts/core/yr_vehicle_debris.gd)）：预解析 `_meta_cache` 与 `_gravity_accel`，空 `states` 早退免子步积分与每帧 `queue_redraw()`，`advance()` 改为原地索引零 `states.duplicate()` 拷贝，`_draw()` 外提 `draw_set_transform`（40 残骸×12 子步 ABBA **−21.01%**，0 差异；空态收益 ~100%）。
    - **O136（矿车状态机与原生选矿零分配快路）**（[unit.gd](iron_tide/scripts/units/unit.gd)）：`_process_harvester()` 消除每帧 4 处 `harvest_state in [...]` 临时数组分配并复用局部变量；`_pick_reachable_ore()` 第一遍零分配直选最优矿格，仅首矿不可达时回退慢路排序（37 矿车×1,006 矿格 ABBA **−16.62%**，0 差异）。
    - **O137（空间邻域高频查询标量化与类型警告修复）**（[battle_neighborhood.gd](iron_tide/scripts/world/battle_neighborhood.gd)）：修复 `relocate_team()` `String == int` 类型比较警告；顶层常量化 `_COUNTERS` 并以 `owner != 0` 门控；全部空间查询改标量 `floori(... * INV_CELL)` 零 `Vector2`/`Vector2i` 分配，`traffic_region()` 原地写 `stamp` 去 5 键字典 `merge`，`target_contacts()` 去 `pow()`，`traffic_contact_buckets()` 全标量化（345 单位 5 接口 ABBA **−19.92%**，0 差异）。
    - **O138（地形移速查表合并与寻路卡死检测优化）**（[yr_movement.gd](iron_tide/scripts/rules/yr_movement.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)）：`YrMovement` 新增按 `move_type` 懒缓存的 16 元 `Array[float]` 静态表与合并函数 `factor_at()` 跳过空桥/空矿查表；`Unit._tick_path_stuck()` 接入 `_COUNTERS.owner != 0` 门控与内联路点（345 单位 ABBA `terrain` **−10.87%**、`stuck` **−46.30%**，0 差异）。
    - **O139（建筑归属、基地可售检查与 AI 战术扫描优化）**（[battle.gd](iron_tide/scripts/world/battle.gd)、[skirmish_tactics.gd](iron_tide/scripts/world/skirmish_tactics.gd)、[ai_base_access.gd](iron_tide/scripts/world/ai_base_access.gd)）：`Battle.owned_building_ids()` 接入 `_COUNTERS` 门控、内联 `b._dead` 与强类型 `b.building_id`（ABBA **−54.95%**）；`AiBaseAccess.sellable()` 懒缓存静态 `_unsellable_cache` 免空字典分配并内联活体（ABBA **−18.39%**）；`SkirmishTactics` 顶层常量化、`air_defense_order()` 切敌对阵营桶、`additional_factory()` 去全图闭包（ABBA **−3.01%**，0 差异；保留城墙排除与尤里/`SMIN`）。
    - **O140（RA2 音频流缓存与播放热路径重构）**（[ra2_sfx.gd](iron_tide/scripts/core/ra2_sfx.gd)）：将 `CACHE_ENTRIES` 扩至 `1024`（仍严守 `CACHE_BYTES = 16 MB` 内存上限）消除 3v3 满编 256 槽抖动重读磁盘 WAV，未逼近水位时命中直返免 `erase`+重插；新增 `_spec_cache` 将每次播放 4 次 `GameData` 查表合并为 1 次；新增 `_pool_unit_voice` 平行布尔数组跳过不变态 `set_meta` 并加速 `unit_voice_active()`；`_take_player_index()` 去循环取模（60 真实音效热路径 ABBA **−60.96%**，0 差异；保留 `campaign_voice_active`）。
  - **实测结果与待验证范围**：
    - 17 套有效官方无头回归共 **70,851 / 70,851 项全绿（0 失败，新增 0 脚本错误）**（含 `garrison_indicator_regression` 44/44 彻底清零既有 L96 类型警告、`yr_movement_regression` 284/284、`building_membership_regression` 1,202/1,202、`passage_index_regression` 65,732/65,732 等），隔离 `APPDATA` 生产仓库带 Autoload 加载 `battle.tscn` `EXIT=0`（0 错误）。
    - 30s 开启 Auto W 满编原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；虽宿主机 `otherCPU(meas)` 升至 `26.9%` 使 5 个未改动基准函数被动拉长 `+15.8%`）仍确证目标函数族总自耗逆风直降 **`3.4480 → 2.4288 ms/f`（−29.6%；等 CPU 归一化 −39.2%）**：`Ra2Sfx._cached_stream` 自耗 **`1.1892 → 0.1782 ms/f`（−85.0%，从全游戏 Top 3 热点蒸发）**、`_play_sound` 含子 **−66.3%**、`unit_voice_active` 含子 **−84.8%**、`YrVehicleDebris._draw` 含子 **−83.2%**、`Battle.owned_building_ids` 含子 **−30.1%**、`SkirmishTactics.committed` 含子 **−11.1%**、`Unit._pick_reachable_ore` 自耗 **−10.9%**，零成本转移。
    - Release 无头 Frame-Only 双档恰逢宿主机高背景负载窗（`otherCPU(meas) 42.3%–49.3%`，严禁与 O134 低载窗跨载硬比）录得 1.5× `15.06 FPS` / P50 `64.68 ms` / P95 `108.52 ms` / `414` 步（模拟 `82.75s`）、1.0× `20.38 FPS` / P50 `51.83 ms` / P95 `84.64 ms` / `437` 步（模拟 `58.32s`），均 0 报错。干净低负载同档 A/B 与全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收待后续持续收口后执行；详细记录见 [SESSION_2026-12-01_PERF_BATCH_O135_O140.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O135_O140.md)。

- 完成战场主干热点性能优化第二十四批（`O129–O134`，尤复速度 4 基准节奏、开启 Auto W `--include-auto-w` 口径，保留 15 Hz 物理目标与全画质规模）：
  - **6 项同源 0 差异优化同步合入（1 项子分支严格判退还原）**：
    - **O129（建筑范围预览与 AI 选址热路径）**（[build_range_preview.gd](iron_tide/scripts/world/build_range_preview.gd)）：按标准建筑数据对象静态缓存 `provides_range`/`adjacency_distance`/`EligibileForAllyBuilding`，`usable_source()` 前置阵营过滤，`placement_zones()`/`adjacency_sources()` 改走 `_buildings_for_side()` 阵营建筑桶并复用 `b.is_hq`（300 建筑×6 阵营 ABBA **−74.48%**，0 差异）。
    - **O130（情报建筑缓存与共享超武充能）**（[support_systems.gd](iron_tide/scripts/buildings/support_systems.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)）：静态缓存间谍卫星/裂缝产生器规则与常量 `SHARED_CHARGE_TYPES`（保留 `PsychicReveal`），`Battle._ensure_building_members()` 同步维护 `_intel_buildings`，`apply_intelligence()` 直扫情报建筑免每迷雾重建两遍全扫 300 建筑，裂缝遮罩改用零开方标量循环（300 建筑 ABBA **−99.87%**，0 差异）。
    - **O131（敞篷载具与全碾压预计算门控）**（[open_topped.gd](iron_tide/scripts/units/open_topped.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)）：`Unit.setup()` 预计算 `_is_omni_crusher`/`_is_omni_crush_resistant`，移动外层门控跳过 ~98% 载具 `crush_contact` 调用；`OpenTopped` 全热路径内联活体、复用 `Unit` 静态标志、去 `["E1","GGI"]` 临时数组与函数内 `preload()`，`tick()` 接入位掩码与空冻结集门控并保护 `_special_keys_snap`（345 单位 ABBA **−39.26%**，0 差异）。
    - **O132（驻军建筑与驻军开火热路径）**（[civilian_orders.gd](iron_tide/scripts/units/civilian_orders.gd)）：顶层常量化与 `combat` 规则缓存，`tick_building()` 原地检查无变化零闭包零分配，`visible_enemy()` 内联活体并前置阵营判断，`tick()` 切敌对空间网格 `nearby_opponents` 并用 `distance_squared` 剪枝（ABBA **−82.33%**，0 差异；保留 `bunkerable`/`_sync_garrison_room`/`bio_reactor`）。
    - **O133（世界血条覆盖层与状态绘制快路）**（[battle.gd](iron_tide/scripts/world/battle.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[unit_status.gd](iron_tide/scripts/ui/unit_status.gd)）：`Battle._draw_hp_overlay()` 顶层常量化、缓存友方阵营集、外提 `now_ms`；`Unit`/`Building.draw_hp_bar()` 常量化护盾读数并在无护盾满血态提前早退（ABBA **−18.13%**，0 差异；保留 `draw_readout(..., shield.protected)` 与生产 `draw_world` 仅显超时空倒计时）；顺手将 `Unit._tick_skills` `bonuses["attack_bonus"]` 改为 `bonuses.get(..., -1.0)` 安全查表。
    - **O134（车辆通道与寻路高频查询）**（[vehicle_passages.gd](iron_tide/scripts/world/vehicle_passages.gd)、[path_service.gd](iron_tide/scripts/world/path_service.gd)）：`VehiclePassages.clear()` 零 `Rect2`/零空数组分配、单格直扫与多格 `_visit_marks` 原地代号去重、多边形边标量 AABB 拒绝，`_collect_gate_range()` 按轴特化；`PathService` 常量化 `preload` 与 `line_walkable()` 改用 `inv_cell` + `floori`（450 实机探测线段 ABBA **−38.76%**，0 差异；保留斜坡崖壁步进）。
  - **严格判退项（未合入）**：`O133-cull_loop`（`_draw_hp_overlay` 用 `if radius <= 32.0` 分支替代 `maxf(...) * zoom` 实测 **+13.01%**，已完整还原）。
  - **实测结果与待验证范围**：
    - 16 套官方无头回归共 **72,706 / 72,706 项全绿（0 失败）**（8 套核心回归 4,304 + `support_buildings` 404 + `bunker_alliance` 176 + `bunker_talent` 116 + `building_membership` 1,202 + `passage_index` 65,732 + `garrison_indicator` 44 + `building_animation` 704 + `skill_clock_edge` 24），隔离 `APPDATA` 生产仓库带 Autoload 加载 `battle.tscn` `EXIT=0`（0 错误）。
    - 30s 开启 Auto W 满编原生 1.5× 重采样（0 报错，`auto_w_disabled=false`，`otherCPU(meas)=15.5%`）确证玩法自耗 `gp_self` 降至 **`56.101 ms/f`**（较同档 O122 两批累计直砍 **−12.80 ms/f / −18.6%**）：`BuildRangePreview.usable_source` 调用 **−100.0%**（`placement_zones` 单次 **−76.5%**）、`SupportSystems.satellite`/`gap_radius` 调用 **−100.0%**（`apply_intelligence` 单次 **−99.5%**）、`OpenTopped.crush_contact` 调用 **−98.1%**（含子 **−95.3%**）、`CivilianOrders.visible_enemy` 调用 **−100.0%**（`tick` 单次 **−61.4%**）、`VehiclePassages.clear` 自耗 **−82.9%**（`route` 单次 **−33.0%**）、`Battle._draw_hp_overlay` 含子 **−17.4%**、`Battle.actor_alive` 调用再降 **−15.1%**，`Unit._sync_special_flags` 单次 **−15.1%**（零成本转移）。
    - Release 无头 Frame-Only 双档实测（0 报错，`otherCPU(meas) 16.7%–16.9%`，与 O122 低载窗 `14.5%–15.9%` 同档略逆风 +1.0～+2.2pp，不与 O128 高载窗跨载硬比）全面刷新开启 Auto W 全程历史新高：**1.5× 首破 26 FPS 至 `26.21 FPS`** / P50 **`40.74 ms`** / P95 首破 70 ms 至 **`67.70 ms`** / P99 `95.10 ms` / 慢帧(>33.33ms) **`58.2%`** / **`448` 步**（模拟 `89.63s`）；**1.0× 首破 36 FPS 至 `36.38 FPS`** / P50 **`21.48 ms`** / P95 首破 60 ms 至 **`55.95 ms`** / P99 **`74.85 ms`** / 慢帧(>16.67ms) **`57.4%`** / **`449` 步**（模拟 `60.06s`）。干净宿主环境与全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收待后续持续收口后执行；详细记录见 [SESSION_2026-12-01_PERF_BATCH_O129_O134.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O129_O134.md)。

- 完成战场主干热点性能优化第二十三批（`O123–O128`，尤复速度 4 基准节奏、开启 Auto W `--include-auto-w` 口径，保留 15 Hz 物理目标与全画质规模）：
  - **6 项同源 0 差异优化同步合入（0 项判退）**：
    - **O123（战场帧步进转向扫描）**（[battle_frame_pacing.gd](iron_tide/scripts/world/battle_frame_pacing.gd)）：`_process()` 转向扫描改用强类型 `Unit` 并内联 `(mp.previous_hull != unit.hull_angle or mp.previous_turret != unit.turret_angle)`，直接跳过 ~92% 未转向单位对 `UnitMotionPose.turning(unit)` 的跨对象调用（343 单位 ABBA **−14.45%**，0 差异）。
    - **O124（攻击目标描边刷新）**（[attack_target_outlines.gd](iron_tide/scripts/ui/attack_target_outlines.gd)）：`refresh()` 改用原地递增代号 `_gen` + `_sweep_stale()` 消除每 0.1s 重建 273 键大字典与 `_sync_marks` 双遍查表，并将建筑 `attack_target == null` 提前至 `is_operational()` 之前（273 友军 ABBA **−35.31%**，0 差异）。
    - **O125（电网更新热路径）**（[battle.gd](iron_tide/scripts/world/battle.gd)）：`_ensure_building_members()` 同步缓存有电建筑 `_power_buildings`（217/300 跳过 83 栋零电建筑）；`_update_power()` 满血建筑短路免除法/`ceilf`、`ally` 提前跳过并合并单次 `grids.get`（300 建筑 ABBA **−22.35%**，0 差异；保留战役分翼 `track_s07_wings`/`wing_grids`）。
    - **O126（单位与空军视觉高度计算）**（[unit.gd](iron_tide/scripts/units/unit.gd)、[unit_flight.gd](iron_tide/scripts/units/unit_flight.gd)）：`Unit._visual_lift()` 以 `_is_missile_unit` 与 `_SF_VISUAL_LIFT` 位掩码门控跳过常规单位 4 次字典查表（340 单位 ABBA **−58.22%**，0 差异）；`UnitFlight.visual_lift()` 在 `setup()` 预计算 `_is_jumpjet`/`_wobble_freq`/`_height_px` 并加入同物理步标量缓存（53 空军 ABBA **−43.28%**，0 差异）。
    - **O127（体素载具渲染热路径）**（[voxel_renderer.gd](iron_tide/scripts/units/voxel_renderer.gd)）：`Atlas` 懒缓存炮塔阴影 `shadow_art` 免字符串拼接查表；`draw()` 前置非空判断、消除 `["TTNK", "SREF"]` 临时数组、零桥偏免 `Iso.dir`、非隐身载具直返 `alpha = 1.0` 免跨脚本调 `CloakVisual.opacity`（131 VXL 载具 ABBA **−35.33%**，0 差异；保留 `unit.has_slope_pose()`）。
    - **O128（建筑动画层绘制热路径）**（[building.gd](iron_tide/scripts/buildings/building.gd)）：`setup()` 预存动画层偏移 `layer._offset`；`_draw_ra2_anim()` 复用预计算层种类/基础可见性表并为非雪地状态建立 `est._art_cache` 懒缓存贴图字典（160 动画建筑 ABBA **−20.66%**，0 差异；保留 `skip_kind`/`canvas`/`target_canvas`）。
  - **实测结果与待验证范围**：
    - 16 套官方无头回归共 **6,719 / 6,719 项全绿（0 失败，0 脚本错误）**（8 套核心回归 4,304 + `attack_outline` 34 + `friendly_outline` 82 + `ai_power_recovery` 120 + `building_animation` 704 + `building_membership` 1,202 + `tank_hero` 79 + `infantry_idle` 170 + `skill_clock_edge` 24），隔离 `APPDATA` 生产仓库带 Autoload 加载 `battle.tscn` `EXIT=0`（0 错误）。
    - 30s 开启 Auto W 满编原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；虽宿主机 `otherCPU(meas)` 较 O122 升高 `+9.7pp` 至 `26.3%`，未改标尺 `FogOfWar.rebuild` 单次 −3.0%）仍确证玩法总自耗 `gp_self` **`68.903 → 66.474 ms/f`（−3.5%）**、帧均耗 `102.07 → 100.06 ms`、P95 `145.79 → 141.75 ms`、实际物理步 `294 → 300` 步：`AttackTargetOutlines._sync_marks` 调用 **−100.0%**、`Building._structure_anim_art` 调用 **−80.9%**（含子 **−78.0%**）、`UnitMotionPose.turning` 调用 **−72.1%**（含子 **−88.4%**）、`Battle._update_power` 含子 **−30.0%**（单次 **−31.4%**）、`AttackTargetOutlines.refresh` 含子 **−29.1%**、`BattleFramePacing._process` 含子 **−26.6%**、`UnitFlight.visual_lift` 含子 **−13.7%**、`Unit._visual_lift` 含子 **−12.1%**、`CloakVisual.opacity` 含子 **−9.6%**、`Building._draw_ra2_anim` 含子 **−6.2%**，`Unit._sync_special_flags` 单次 **−5.9%**（零成本转移）。
    - Release 无头 Frame-Only 双档实测（0 报错；因窗口内宿主机外部背景负载高达 `otherCPU(meas) 31.9%–34.2%`，较 O122 高出 `+16.0～+19.7pp`，严禁跨负载硬比绝对 FPS）：1.5× `19.00 FPS` / P50 `55.44 ms` / P95 `86.56 ms` / P99 `133.00 ms` / 慢帧(>33.33ms) `78.1%` / `436` 步（模拟 `87.07s`）；1.0× `24.64 FPS` / P50 `44.57 ms` / P95 `69.94 ms` / P99 `89.89 ms` / 慢帧(>16.67ms) `80.7%` / 物理步跑满 **`450` 步**（模拟 `60.07s`）。干净低负载同档 A/B 与全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收待后续持续收口后执行；详细记录见 [SESSION_2026-12-01_PERF_BATCH_O123_O128.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O123_O128.md)。

- 为三座战车工厂（`GAWEAP` 盟军 / `NAWEAP` 苏军 / `YAWEAP` 尤里）新增 **堵门自动检测与周围空地随机生成兜底**，解决此前正门被建造厂、兵营、围墙或外部单位堵死时卡死生产队列或强行从门洞驶出撞墙的问题：
  - **门道静态/动态堵门识别与随机兜底**（[production_exit.gd](iron_tide/scripts/buildings/production_exit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)）：新增 `ProductionExit.resolve()`，在三座战车工厂正门畅通且门洞无外部占堵时，完整保留正门开门、前景门框遮罩与斜坡驶出（rollout）体验（本厂刚出厂车辆滑出斜坡期间仍短暂排队等待不乱刷）；一旦正门斜坡与出口通道被邻近建筑/地形阻挡，或门洞被非本厂出厂单位堵住、正门前方全部出口位被占满，自动切换至围绕车厂四周 24 方向 × 6 圈（`26..224 px`）的合法可通行空地集合，从最近可用圈层随机抽取未占用位置直接刷出，跳过正门 rollout，使车头自然背离车厂中心并沿外向默认驶离（若玩家设了集结点则仍驶向集结点）；拆除堵门建筑或移走堵门单位后立即自动恢复正门驶出；若车厂四周 360° 完全封死无合法空地，仍按既有规则保持「出口受阻」等待、不重复扣款。同时为静态出口与兜底环空缓存补充 `water_count` 与轻量证人校验，防止无 `epoch` 变化的导航/水域覆写导致脏缓存。
  - **验证范围**：在 [production_origin_regression.gd](iron_tide/tests/production_origin_regression.gd) 新增覆盖 `GAWEAP`/`NAWEAP`/`YAWEAP` 三座车厂在经典与扩展双模式下的建造场堵正门、多点随机分布、防重叠、跳过门洞驶出、背离车厂朝向、拆除后恢复正门驶出及外部单位堵门洞专项断言；Godot 4.7.2 无头隔离存档实测通过 [production_origin_regression.tscn](iron_tide/tests/production_origin_regression.tscn) **466 / 466**、[building_exit_regression.tscn](iron_tide/tests/building_exit_regression.tscn) **70 / 70**、[skirmish_traffic_regression.tscn](iron_tide/tests/skirmish_traffic_regression.tscn) **12 / 12**、[ai_base_access_regression.tscn](iron_tide/tests/ai_base_access_regression.tscn) **52 / 52** 与 [legacy_exit_witness_regression.tscn](iron_tide/tests/legacy_exit_witness_regression.tscn) **15 / 15**（合计 **615 / 615 通过，0 失败，stderr 为空**）；有头实机窗口下紧贴堵门建造与多车连续随机出厂观感待试玩确认。

- 为「英雄列传」RA2 FPS/TPS 模式与 3D「后花园」**全链路接入全局玩家阵营色（`HouseColor`）并修复三大 3D/精灵阵营色渲染缺陷**：
  - **统一对接全局阵营色与敌方防撞色避让**（[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd)、[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[flak_support.gd](iron_tide/scripts/chronicles_tps/flak_support.gd)、[paradrop_plane.gd](iron_tide/scripts/chronicles_tps/paradrop_plane.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)）：新增 `ChroniclesCatalog.ally_house_color()`/`enemy_house_color()`，将 FPS 主角、友军步兵与真 3D 犀牛/磁暴坦克、空降降落伞 `PARACH` 伞面条纹与地面信标光环、防御塔与反应炉、龙卫防空车、空降运输机、光棱/光谱激光外晕、己方营地设施、头顶血条与战术雷达全面接入玩家在主菜单/涂装页选择的全局阵营色（`HouseColor.player_color()`）；敌方盟军单位、建筑与 AI 全息施工地基走 `HouseColor.enemy_color_for()` 自动避让防撞色（如玩家选盟军蓝 `#57a8ff` 时敌方自动切换高对比色）；并在 [hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)、[garden_screen.gd](iron_tide/scripts/chronicles_tps/garden_screen.gd) 顶栏挂载全局 `HouseColor.menu_picker()` 支持实时热切换，[garden_canvas.gd](iron_tide/scripts/chronicles_tps/garden_canvas.gd) 驻留英雄与 5 大场景全部 3D 载具/建筑同步换色。
  - **修复 VXL 载具、2× 步兵与 RA3 营地道具三大着色器阵营色缺陷**（[tps_vxl_3d.gdshader](iron_tide/shaders/tps_vxl_3d.gdshader)、[vxl_3d_mesh.gd](iron_tide/scripts/chronicles_tps/vxl_3d_mesh.gd)、[tps_billboard_remap.gdshader](iron_tide/shaders/tps_billboard_remap.gdshader)、[sprite_billboard.gd](iron_tide/scripts/chronicles_tps/sprite_billboard.gd)、[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[ra3_prop_library.gd](iron_tide/scripts/chronicles_tps/ra3_prop_library.gd)、[hero_3d_visual.gd](iron_tide/scripts/chronicles_tps/hero_3d_visual.gd)）：修复 `.v3d` 纯红房色阶体素此前按 `dot(rgb, vec3(0.24,0.46,0.30))*1.48` 算亮度被压黑至 `~17%` 且传 `Vector3` 跳过 `source_color` 转换的问题（改为按最大通道提取原版 16 级明暗阶 + 传 `Color` + 暗部保底反射）；将 2× 步兵公告板升级为与主战场 `house_remap.gdshader` 同源的 sRGB 归一化方向精准匹配（消除线性空间暗部残留盟军蓝并移除会染偏阵营色的强 `ambient_tint`）；将战场与后花园中全部 14 种带 `SpecMap` 的 RA3 3D 建筑/载具道具（重工/龙门吊/船坞/兵营/碉堡/天启/磁暴/收割机甲/未来坦克/先锋战艇等）由 `StandardMaterial3D` 升级为 `tps_ra3_structure.gdshader`，正式启用 `SpecMap` B 通道原版阵营色遮罩。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `--import`（0 报错）、扩充 5 项全链路阵营色与热切换防撞色断言的 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **246 / 246**，以及 [chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13**、[chronicles_fps_defense_attack_regression.tscn](iron_tide/tests/chronicles_fps_defense_attack_regression.tscn) **22 / 22**、[chronicles_fps_enemy_seek_regression.tscn](iron_tide/tests/chronicles_fps_enemy_seek_regression.tscn) **10 / 10**、[chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn) **9 / 9**、[chronicles_molotov_regression.tscn](iron_tide/tests/chronicles_molotov_regression.tscn) **13 / 13**、[uprising_map_regression.tscn](iron_tide/tests/uprising_map_regression.tscn) **40 / 40**（均 0 失败、stderr 0 字节）；有头实机窗口下 12 色板涂装观感与明暗对比待试玩确认。

- 修复「英雄列传」FPS/TPS 模式下 **苏联防空炮（`FLAK_TOWER` / `NAFLAK`）能攻击地面单位与建筑** 的问题，并将 **全部 FPS 武器与投射物特效逐把对齐《红警2：尤里的复仇》原版**：
  - **防空炮严格仅对空与双用防空分流**（[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：核对原版 `FlakProj`（`AA=yes, AG=no`），修正 `FLAK_TOWER` 误设的 `anti_ground = true` 为 `false` 并在 `player_defense.gd` 增加兜底禁打地与水平以上仰角约束（待机保持 `0.24 rad` 抬头警戒），彻底禁止防空炮攻击地面步兵、载具与敌方建筑；同时将原版双用防空单位（防空步兵 `FLAKT`、龙卫防空履带车 `HTK`）拆分为对空（`flak` + `FlakTrackAttackAir`）与对地（`flak_ground` + `FlakTrackAttackGround`）两套独立表现。
  - **全系 FPS 武器特效对齐原版 RA2/YR**（[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：修复 `spawn_ra2_fx_billboard` 非叠加模式误用 `blend_add` 导致黑烟与实体弹贴图发虚/隐身的问题（改走 `blend_mix` 并按原图 `cell` 宽高比自适应），逐把重写并对齐全部武器特效——**防空对空 `flak`** 改用 `GUNFIRE` + 原版 `SMKPUFF` 浓黑高射空爆烟（无科幻激光条），**防空对地 `flak_ground`** 改用 `GUNFIRE` + `120MM` 弧线弹 + `HTRKPUFF` 灰黑爆烟；**磁暴 `tesla`** 升级为原版 3 股 × 8 段 15 Hz 动态重塑 `EBolt`（2 股电蓝 `80,80,252` + 1 股纯白 `252,252,252`）+ `TSTIMPCT` 电击命中；**光棱坦克 `prism`**（白芯 + 盟军房色外晕 + `RING1`/`EXPLOSML`/`XGRYSML1` + 4 道 `CometFragment` 折射分支）与 **盟军光谱塔 `prism_tower`**（粗壮双层聚能光束）分流还原；**幻影坦克 `mirage`** 去除违和激光线，还原 `VTMUZZLE` 炮口焰 + 赤红高温 `IRONFX` 与 `INITFIRE` 热爆；**超时空军团兵 `chrono`** 升级为原版超时空蓝 `RadBeam` 脉动波环串 + `CHRONOTG`；**全部实弹武器**（炉火/动员兵步枪、美国大兵、哨戒炮、机枪碉堡、火箭飞行兵 20mm 机炮、海豹 MP5、狙击手 AWP）彻底去除红/蓝/紫粗激光长条，改用原版 8 方向 `MGUN-N..NW` / `GUNFIRE` 枪口焰 + 极细高速黄白实弹掠影 + `PIFFPIFF`/`PIFF` 命中尘星；**坦克炮弹** 改用原版 `GUNFIRE` + `120MM` SHP 抛物线弹 + `S_CLSN22/16` 穿甲爆；**导弹/火箭** 改用原版 32 方向 `DRAGON` SHP 导弹（按相机视角实时选帧）+ `LineTrailColor(216,216,255)` 淡蓝白拉丝尾迹 + `EXPLOMED`/`XGRYMED1` 高爆；保留起义燃烧瓶 `[G]` 原版四层燃爆特效。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充防空炮禁打地正反例与 8 组全武器原版特效断言的 [chronicles_fps_defense_attack_regression.tscn](iron_tide/tests/chronicles_fps_defense_attack_regression.tscn) **22 / 22**，以及 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **246 / 246**、[chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn) **9 / 9**、[chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13**、[chronicles_molotov_regression.tscn](iron_tide/tests/chronicles_molotov_regression.tscn) **13 / 13**（均 0 失败、stderr 0 字节）；有头实机窗口下各原版 SHP 特效尺寸比例与实战观感待试玩确认。

- 为「英雄列传」FPS/TPS 模式的建筑部署（玩家新建 `[1]` 哨戒炮 / `[2]` 防空炮 / `[3]` 磁暴线圈 / `[8]` 磁能反应炉，以及第三幕盟军建造厂 AI 竣工落成建筑）追加 **真 3D 建造展开动画**：
  - **着色器自底向上实体焊接成型与破土施工脚手架**（[tps_ra3_structure.gdshader](iron_tide/shaders/tps_ra3_structure.gdshader)、[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)）：在保留 `cull_back, depth_draw_opaque` 零透视穿壳渲染队列及全部刚体拆件（底座/炮塔/俯仰炮管）的前提下，新增世界空间高度扫描裁切 `build_progress` 与前沿炽光焊接带 `build_glow_color`（苏联建筑暖金工业焊光 `#ffad3d`、盟军竣工建筑超时空冰蓝焊光 `#57d6ff`）；同步搭配 4 角红警工业钢构施工脚手架（`BuildScaffoldRig`）、随焊接前沿同步攀升的发光扫描焊环（`BuildScanRing`）、破土机械顶出（`-0.52m → 0`）、炮管由收纳俯角抬头自检归位以及磁暴/光棱核心球后段充能点亮；后段脚手架自动向外退收沉降并同帧脱树清理。
  - **建造时序、音效与头顶进度接入**（[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：玩家新部署防御塔/电厂播放 `1.25s` 建造动画与原版 `PlaceBuilding` 音效（开局默认磁能反应炉与初始敌方基地建筑跳过动画直接成态），建造期间防御塔暂不开火、竣工落锁瞬间爆出暖金冲击环并立即接敌开火；第三幕盟军建造厂竣工落成建筑播放 `1.15s` 超时空蓝展开动画；头顶血条在建造期实时展示「建造 XX%」与「建造中」状态标签。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过扩充 2 项建筑建造动画起播与 1.25s 竣工落锁断言的 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **241 / 241**，以及 [chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13**、[chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn) **9 / 9**、[chronicles_fps_defense_attack_regression.tscn](iron_tide/tests/chronicles_fps_defense_attack_regression.tscn) **13 / 13**、[chronicles_fps_enemy_seek_regression.tscn](iron_tide/tests/chronicles_fps_enemy_seek_regression.tscn) **10 / 10**（均 0 失败、stderr 0 字节）；有头实机窗口下脚手架尺寸比例、扫描焊光亮度与 1.25s 展开节奏待重启试玩确认。

- 完成战场主干热点性能优化第二十二批（`O118–O122`，尤复速度 4 基准节奏、开启 Auto W `--include-auto-w` 口径，保留 15 Hz 物理目标与全画质规模）：
  - **5 项同源 0 差异优化同步合入**：
    - **O118（建筑帧回调、运转判定与动画层热路径）**（[building.gd](iron_tide/scripts/buildings/building.gd)）：在 `setup()` 与 `_ra2_anim` setter 预计算建筑静态标志、`_anim_layer_base_vis` 与共享动画层 `_kind_mode`/`_n`/`_spf`；`is_operational()` 先判廉价标量并仅在 `AlliedAbilities._frozen_candidates` 非空时跨脚本调用 `frozen(self)`（满编 300 建筑 ABBA **−22.55%**，0 差异）；`_animation_draw_needed`/`_layer_visible`/`_anim_frame_for`/`_dmg_index` 极速路径去临时数组与前缀匹配（160 动画建筑 ABBA **−50.06%**，0 差异）；`_process()` 增设 `_turret_art._recoil_elapsed >= 0.0` 外层门控、静态布尔替代 4 次建筑 ID 字符串比对与满血稳态门控（ABBA **−5.08%**，0 差异；生产保留 `YAGRND`/`disk_drain_left`/`_actor_power_low()`）。
    - **O119（坦克英雄光环空间查询与收割机炮塔缓存）**（[tank_hero.gd](iron_tide/scripts/units/tank_hero.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)）：`Battle._ensure_building_members()` 同步缓存 `_reaper_turrets` 供 `_reaper_turrets_list()` 直取免扫 300 栋建筑；`TankHero.tick_world()` 改用 `_HERO_WATCH_MASK` 单遍过滤 + 大军 `neighborhood.nearby` 空间查询，小规模测试保留精确全扫（345 单位 / 300 建筑 ABBA **−48.46%**，0 差异）。
    - **O120（技能冷却、步兵待机动画与冻结外层门控）**（[unit.gd](iron_tide/scripts/units/unit.gd)、[infantry_idle.gd](iron_tide/scripts/units/infantry_idle.gd)）：`Unit._tick_skills()` 强类型 `Ability` 并跳过零冷却/非激活 `ab.tick`、位掩码 `(flags & _SF_BONUS) == 0` 提前短路（345 单位 ABBA **−23.25%**，0 差异）；`InfantryIdle.tick()` 透传 `sf` 合并单次位掩码检查并前置高频早退条件（171 步兵 ABBA **−25.49%**，0 差异）；`Unit._physics_process()` 外提 `AlliedAbilities._frozen_candidates` 门控（ABBA **−21.39%**，0 差异）。
    - **O121（迷雾视野租约与建筑地基列表零临时数组分配）**（[held_sight_leases.gd](iron_tide/scripts/world/held_sight_leases.gd)、[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)）：`HeldSightLeases.record()`/`rebuild()` 消除 `get_or_add(deadline, [])` 分配，`expire()` 空表跳过深度比较、去 `deadlines.keys()` 拷贝并合并单次 `source.get(index)`（4,588 租约 ABBA **−3.23%**，0 差异；生产保留 `expired_out` 签名）；`FogOfWar.rebuild()` 消除 `foundations.get_or_add(team, [])` 每重建 ~300 个临时数组。
    - **O122（战场深度排序位掩码门控与重工缓存）**（[battle.gd](iron_tide/scripts/world/battle.gd)）：`Battle._update_depth_order()` 复用 `Unit._SF_AIR_LIFT`/`_SF_TRAFFIC` 门控消除常规陆军 ~1,020 次/帧字典查表、常量外提并缓存重工列表（345 单位 ABBA **−8.59%**，0 差异；生产保留 `production_exit_stage == "ramp"`/`overpass == null`/三阵营重工）。
  - **严格判退项（未合入）**：O121a `SightBatch.rasterize` 字典改 4 元 untyped Array（`+31.37%`）与 O121b `FogOfWar._apply_live_masks` 复用 `Image.set_data`（`+0.47%`）。
  - **实测结果与待验证范围**：
    - 14 套官方无头回归共 **6,505 / 6,505 项全绿（0 失败）**（8 套核心回归 4,304 + `building_animation` 704 + `building_membership` 1,202 + `tank_hero` 79 + `infantry_idle` 171 + `skill_clock` 21 + `skill_clock_edge` 24），生产仓库带 Autoload 加载 `battle.tscn` `EXIT=0`。
    - 30s 开启 Auto W 满编原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；虽单核波动使未改标尺 `FogOfWar.rebuild` 单次偏慢 `+8.5%`，目标函数仍大幅实降）：`BuildingTurretArt.advance_recoil` 调用 **−100.0%**（含子 **−100.0%**）、`Ability.tick` 调用 **−99.8%**（含子 **−99.3%**）、`AlliedAbilities.frozen` 调用 **−77.3%**（含子 **−70.6%**）、`Building._anim_frame_for` 单次 **−57.4%**（含子 **−57.3%**）、`TankHero.tick_world` 含子 **−42.2%**、`Building._layer_visible` 调用 **−35.3%**（含子 **−13.6%**）、`Building._animation_draw_needed` 含子 **−29.8%**、`Building._dmg_index` 含子 **−27.6%**、`Building.is_operational` 单次 **−10.9%**（跑赢标尺 ~19.4pp）、`Unit._tick_skills` 含子 **−1.1%**（跑赢标尺 ~9.2pp），`Unit._sync_special_flags` 调用 **−0.7%**（零成本转移）。
    - Release 无头 Frame-Only 双档实测（0 报错，`otherCPU(meas) 14.5%–15.9%` 低于 O115 `23.3%`，不跨负载硬比）：1.5× 首破 23 FPS 至 **`23.19 FPS`** / P50 **`45.20 ms`** / P95 **`77.73 ms`** / P99 **`93.55 ms`** / 慢帧(>33.33ms) `67.5%` / 物理步跑满 **`450` 步**（模拟 `90.05s`）；1.0× 达 **`29.07 FPS`** / P50 **`35.82 ms`** / P95 **`67.55 ms`** / P99 **`92.07 ms`** / 慢帧(>16.67ms) `68.8%` / `445` 步（模拟 `59.43s`）。干净宿主环境与全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收待后续持续收口后执行；详细记录见 [SESSION_2026-12-01_PERF_BATCH_O118_O122.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O118_O122.md)。

- 将「英雄列传」FPS/TPS 模式友军增援（`[4]` 动员兵 / `[5]` 防空步兵 / `[6]` 磁暴步兵 / `[7]` 犀牛坦克 / `[9]` 磁暴坦克）全面升级为 **运输机 + 降落伞 4 秒空降援助**：
  - **原版 RA2 真 3D 空降运输机（`PDPLANE.v3d`）与飞掠表现**（[bake_ra2_vxl_3d.mjs](tools/bake_ra2_vxl_3d.mjs)、[PDPLANE.v3d](iron_tide/assets/ra2/vxl_3d/PDPLANE.v3d)、[paradrop_plane.gd](iron_tide/scripts/chronicles_tps/paradrop_plane.gd)）：从本机正版 Steam RA2 MIX 直接烘焙 `pdplane.vxl/.hva` 为真 3D 体素网格 `PDPLANE.v3d`（26,452 三角形，3,452 阵营重映射顶点，机头严格朝 `-Z`、翼展对称、保留原版 VXL 法线高光融合）；呼叫友军时在落点上空 `29.2m` 生成苏军涂装运输机横向掠过视野并播 `PDPlaneMoveLoop` 引擎轰鸣声，离场末尾平滑淡出自动销毁。
  - **原版 2× 降落伞 4.0 秒空降着陆机制与全帧 SHP 修复**（[ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd)、[sprite_billboard.gd](iron_tide/scripts/chronicles_tps/sprite_billboard.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)）：保留原有战地补给费用与场上部署上限（空降中即计入活跃上限防超额连按），取消原地凭空闪现，改为从 `26.0m` 高空开伞飘落精准 **4.0 秒** 着陆；挂接原版 `PARACH` 2× 高清细节页（`PARACH_0.png`，保留原画白伞明暗，伞绳底端按像素级偏移 `-5*mpp` 严丝合缝贴合头顶/车顶），并新增 `TpsRa2Billboard.allow_full_shp_frames` 修复无 `.seq.json` 多帧动画 SHP 被默认 `dmg=1` 锁死第 0 帧的问题，完整播放 `0..19` 开伞展开与 `20..39` 荡伞循环；同步配置步兵原版 `Paradrop` 姿态、地面脉冲落点光环、重型载具空降期禁 `Layer 8` 碰撞壳防半空卡人挡弹、落地自动收伞/恢复碰撞壳/触发着陆光环与音效，并在头顶血条标明「空降倒计时」、雷达绘制空降脉冲圈、右侧建造栏及暂停/大厅提示更新为「伞兵援助」。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `--import`（0 报错）、扩充 4 项伞兵援助全链路断言的 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **239 / 239** 及 [chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13**、[chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn) **9 / 9**、[chronicles_fps_defense_attack_regression.tscn](iron_tide/tests/chronicles_fps_defense_attack_regression.tscn) **13 / 13**、[chronicles_fps_enemy_seek_regression.tscn](iron_tide/tests/chronicles_fps_enemy_seek_regression.tscn) **10 / 10**（均 0 失败、stderr 0 字节）；有头实机窗口下抬头观感、运输机飞掠速度、4 秒落伞节奏与音效混音待重启试玩确认。

- 增强「英雄列传」FPS/TPS 第三幕《决战盟军老巢》开局敌军军团与 **盟军建造厂 AI 自动建造/重建系统**，并解锁 **RA2 原版真 3D 磁暴坦克（`TTNK`，快捷键 `[9]`）**：
  - **开局三梯队盟军军团与地面绕障脱困**（[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：查实此前第三幕仅在 128m 大图深处零散摆放 14 名初始驻防（正北 25m 内空无一敌），且 `ChroniclesEnemyActor` 直线冲刺无绕障导致敌军常顶墙卡死在 18 座基地建筑与 170+ 处地形障碍后方。现将开局驻防扩充为 **23 支三梯队成建制军团**（含 11 支开局即在桥头正前方 `z=+24~+31.5` 主动压境的步坦空先遣军 `MTNK/FV/E1/GGI/DOG/JUMPJET`，以及 12 支带 `guard_mode` 警戒守备机制、镇守电厂/矿厂/光棱门/核心广场并在受击、近距或附近建筑被毁/Boss 出击时驰援的纵深守军）；新增地面碰撞切向绕障转向逻辑防止敌军卡墙，并将场上敌军上限提升至 `32`、缩短工厂首轮出兵与反攻周期（`6s` / `22s`）。
  - **盟军建造厂 AI 经济与自动建造/重建系统**（[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)）：只要盟军主基地建造厂（`ENEMY_CONYARD`）存活，AI 即具备实时资金池（初始 `650`，建造厂保底 `+14/s` + 每座存活东翼矿厂 `+30/s`）与智能建造队列——按 **断电优先补电厂 → 重建丢失兵营/战车场/空指部 → 补矿厂 → 前线扩建 4 处预设碉堡/光谱塔/前进兵营 → 重建防线** 顺序自动施工；施工期在目标地基生成 3D 蓝色全息施工框与旋转光环，并在左上任务卡和雷达同步标注施工进度与闪烁十字点，低电时施工效率减半，竣工播放 `PlaceBuilding` 音效并同步电网；一旦摧毁建造厂，进行中的施工立即取消并永久断绝重建与扩建。
  - **解锁 RA2 原版真 3D 磁暴坦克（`TTNK` · `[9]`）**（[bake_ra2_vxl_3d.mjs](tools/bake_ra2_vxl_3d.mjs)、[TTNK.v3d](iron_tide/assets/ra2/vxl_3d/TTNK.v3d)、[combat_rules.gd](iron_tide/scripts/chronicles_tps/combat_rules.gd)、[ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd)、[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)）：从本机正版 Steam RA2 MIX 直接烘焙 `ttnk.vxl` + `ttnktur.vxl` 为真 3D 立体体素网格 `TTNK.v3d`（车身 21,708 三角形 + 独立旋转双磁暴线圈炮塔 7,180 三角形，保留原版 VXL 法线高光与阵营红重映射区），接入 `heavy` 护甲、`Electric` 高压电弧（`168` 伤害、`TeslaTankAttack` 原版音效）、原版 `TTNKICON.png` 图标与数字键 `[9]` 召唤（常规上限 2 辆，第三幕遭遇战老巢攻坚上限提升至 **3 辆**），并微调右侧 9 槽建造栏高度确保无重叠。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `--import`（0 报错）、扩充三梯队驻军/建造厂重建与断根/磁暴坦克断言后的 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **235 / 235**、[uprising_map_regression.tscn](iron_tide/tests/uprising_map_regression.tscn) **40 / 40**、[chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13**、[chronicles_fps_defense_attack_regression.tscn](iron_tide/tests/chronicles_fps_defense_attack_regression.tscn) **13 / 13**、[chronicles_fps_enemy_seek_regression.tscn](iron_tide/tests/chronicles_fps_enemy_seek_regression.tscn) **10 / 10** 与 [chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn) **9 / 9**（均 0 失败、0 报错）；有头实机窗口下 RA2 磁暴坦克 3D 体素炮塔与电弧观感、第三幕开局先遣军压境节奏及 AI 建造厂全息施工地基体验待重启试玩确认。

- 将主菜单右栏「指挥部简报 · BRIEFING」升级为 **自动定时轮播 + 手动切换**，解决此前写死两行静态说明一直不换的问题：
  - **实际改动**（[hud_main_menu.gd](iron_tide/scripts/screens/hud_main_menu.gd)）：补充 `BRIEFING_TIPS` 8 条对照现有真实玩法与快捷键的指挥部简报（首条保留原单位测试场与设置说明，其余覆盖底部「前线检阅」试射/换一批、每日免费单抽与挂机收益、战斗常用快捷键、战区指挥断桥补给、肉鸽远征英雄支线与支线百科、科技树/Auto W 以及涂装与 CG 收藏）；在 `_process()` 中接入每 `7.0s` 淡出/淡入自动轮播，鼠标悬停面板或按钮时自动暂停计时方便阅读，标题行右侧新增页码指示（`1 / 8`）与「换一条 ›」微按钮，并支持左键点简报卡片切下一条、右键切上一条。
  - **验证范围**：在 [main_menu_ui_regression.gd](iron_tide/tests/main_menu_ui_regression.gd) 新增简报挂载、1600×900 零越界与 21 入口/巡逻带零重叠、初始第 1 条、悬停暂停、移出自动轮播与点击「换一条 ›」手动切换 6 项断言；Godot 4.7.2 无头隔离存档实测通过 [main_menu_ui_regression.tscn](iron_tide/tests/main_menu_ui_regression.tscn) **64 / 64（0 失败，stderr 为空）**；有头实机窗口下淡入淡出节奏与字号观感待试玩确认。

- 优化肉鸽「铁潮远征」白频加密残片（`FutureTechStory`）全流程面向玩家文案，彻底移除破第四面墙的「暗线」标签并避免在 10/10 解封前过早剧透，同时顺带修复「支线百科」页签标题斜杠丢失的问题：
  - **去「暗线」与防提前剧透文案改造**：
    - 战场与战报（[futuretech_story.gd](iron_tide/scripts/expedition/futuretech_story.gd)、[insights.gd](iron_tide/scripts/expedition/insights.gd)、[run.gd](iron_tide/scripts/expedition/run.gd)）：移除小地图标点、战场目标栏与战报回顾中的「暗线 ·」「暗线档案」「暗线终章」及未解封前的「未来科技」剧透称呼，统一改用游戏内无线电监听口径（「白频信号」「白频加密残片」「白频档案」「白频终章」）。
    - 营地破译卡与终极卷宗（[screen.gd](iron_tide/scripts/expedition/screen.gd)、[expedition_futuretech_story.json](iron_tide/data/expedition_futuretech_story.json)）：破译卡顶标由「未来科技暗线 · 加密残片破译」改为「白频加密残片破译」，按钮由「收进暗线档案」改为「收进加密档案」；终极真相副标题移除「暗线」字样并调整第 9 份残片附注为终端监测语气。
    - 支线百科第 4 分页（[field_guide.gd](iron_tide/scripts/expedition/field_guide.gd)）：部分收集态页签由「暗线档案 · X/10」改为「加密频段 · X/10」（并在 `reader()` 显式调用 `set_tab_title()`，修复 Godot `Node.name` 自动吞掉 `/` 导致页签显示为 `110` 的缺陷）；10/10 解锁前隐藏「白幕」「未来科技」「终极真相」等泄底词，改称「加密残片」「零号加密卷宗 · [尚未破译]」与「频段说明 / 雷达串频插播」。
  - **验证范围**：在 [expedition_futuretech_story_regression.gd](iron_tide/tests/expedition_futuretech_story_regression.gd) 新增全链路零「暗线」及 0/10 零提前剧透断言与 `加密频段 · 1/10` 页签标题断言；Godot 4.7.2 无头隔离存档实测通过 [expedition_futuretech_story_regression.tscn](iron_tide/tests/expedition_futuretech_story_regression.tscn) **124 / 124（0 失败，EXIT=0，stderr 0 字节）** 与 [expedition_field_operations_regression.tscn](iron_tide/tests/expedition_field_operations_regression.tscn) **1,255 / 1,255（0 失败，EXIT=0，stderr 0 字节）**（另顺测 `expedition_insights_regression` 在 180 秒超限退出前仅报既有英雄立绘路径差异，本次改动的 `Insights.review_text` 已在 `expedition_futuretech_story_regression` 中直接断言通过）；有头实机营地破译卡、战场标点与支线百科页签阅读观感待试玩确认。

- 修复「英雄列传」FPS/TPS 模式下建筑、载具与步兵受击特效过白刺眼的问题：
  - **排查根因**：此前 [tps_ra3_structure.gdshader](iron_tide/shaders/tps_ra3_structure.gdshader)、[tps_vxl_3d.gdshader](iron_tide/shaders/tps_vxl_3d.gdshader)、[tps_billboard_remap.gdshader](iron_tide/shaders/tps_billboard_remap.gdshader) 与 [ra3_prop_library.gd](iron_tide/scripts/chronicles_tps/ra3_prop_library.gd) 在 `hit_flash = 1.0` 时将 `ALBEDO` 100% 覆写为纯白并叠加最高 `1.6× ~ 2.2×` 的纯白 `EMISSION`，且持续 `0.14s` 长于步枪射速 `0.105s`，导致连射期间目标持续糊成无细节白块。
  - **实际改动**：将全部 4 处受击反馈改为低饱和度暖橙红微闪（`ALBEDO` 混入上限 `0.26 ~ 0.32`，`EMISSION` 降至 `0.24 ~ 0.36` 且保留原漫反射贴图细节），同步在 [ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[vxl_3d_mesh.gd](iron_tide/scripts/chronicles_tps/vxl_3d_mesh.gd) 与 [sprite_billboard.gd](iron_tide/scripts/chronicles_tps/sprite_billboard.gd) 将受击闪烁收短至 `0.085s` 并采用 `pow(..., 1.6)` 快速衰减，连射时既保留打击反馈又不再过曝发白。

- 将「英雄列传」FPS/TPS 第三幕彻底重构为 **红警遭遇战式「平推盟军黑狱主基地老巢」（`mode: "skirmish_assault"`）**，告别此前与第一幕雷同的 3 波守电台：
  - **拆分正版《红警3：起义时刻》官方战役地图与新增 5 座盟军真 3D 老巢建筑**（[import_uprising_map.py](tools/ra3_mirage/import_uprising_map.py)、[import_chronicles_animated.py](tools/ra3_mirage/import_chronicles_animated.py)、[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[combat_rules.gd](iron_tide/scripts/chronicles_tps/combat_rules.gd)）：从正版起义战役图 `camp_ep01_y02_blacksite_davis` 导出 `176m×176m` 全平坦军事基地实景 `blacksite_base`（`132×132` 格、239 段原版道路、63 种原版 3D 设施共 302 实例、0 水坑、68 张新贴图开启 Mipmap）；新提取并接入 **盟军主基地建造厂（`ab_conyard`）、盟军发电厂（`ab_power`）、盟军光谱塔/光棱塔（`ab_prism`，带旋转炮塔骨骼与顶端棱镜脉冲球）、盟军矿石精炼厂（`ab_refinery`）与盟军空军指挥部（`ab_airfield`）** 5 座高清真 3D 建筑及原版护甲。
  - **18 座三层纵深盟军老巢与完整遭遇战基地 AI 机制**（[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)）：南侧保留己方苏联桥头堡营地（天启/磁暴车队、信号台、默认电厂，友军默认跟随推进且犀牛坦克场上上限升至 **4 辆**），正北部署三层纵深 18 座盟军基地群（外围 3 机枪碉堡 + 西翼 3 发电厂 + 东翼 2 矿石精炼厂 + 中路 2 光谱塔/2 兵营/2 战车场 + 北端核心建造厂/空军指挥部/核心光谱塔/亲卫碉堡）与 14 名初始驻防；支持经典红警策略——**绕西拆 1 座电厂立刻令敌军低电瘫痪（`280/370`），3 座盟军光谱塔断电停火熄灯且全部工厂降速 45%**；**东翼拆矿厂爆 `+320` 补给并拖慢敌方反攻**；建造厂存活时每 `5.5s` 自动抢修受损建筑；残余工厂周期组建步坦空混编纵队反攻桥头堡；突入核心区或摧毁核心建筑触发 Boss「海豹先遣队长」率光棱/幻影亲卫出击，**彻底夷平 6 座核心老巢建筑并击溃 Boss 即凯旋**；雷达升级 68m 大视野并按建造厂/电厂/矿厂/光谱塔/工厂分色分形标注，左上任务卡与地面流动光带同步指引。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 `--import`（0 报错）、[uprising_map_regression.tscn](iron_tide/tests/uprising_map_regression.tscn) **40 / 40**、[chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **231 / 231**、[chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13**、[chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn) **9 / 9** 与 [chronicles_molotov_regression.tscn](iron_tide/tests/chronicles_molotov_regression.tscn) **13 / 13**（均 0 失败、stderr 0 字节）；有头实机大基地视野、18 座盟军老巢尺度与带 4 辆犀牛坦克推平老巢的实战节奏待试玩确认。

- 拆出「英雄列传」FPS/TPS 全部 5 座《红警3：起义时刻》3D 防御建筑的独立炮塔/俯仰炮管/原版炮口并修复防御塔与敌方投射物攻击链路：
  - **独立炮塔/炮管/炮口刚体拆件**（[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[import_chronicles_animated.py](tools/ra3_mirage/import_chronicles_animated.py)）：实查 RA3 原版 SDK XML `<Turret>` 与骨骼权重确认 5 座防御建筑全部为 0 混合三角面刚体绑定（`mixed_tris = 0`）；此前 `sb_sentry`（哨戒炮）、`sb_flak`（防空炮）、`ab_prism`（光棱塔）均为单壳 `NEWSKIN` 未拆件，`sb_flak` 更因未识别原版骨骼 `Bone_Contact_Point_02`（转盘）/ `BONE_CONTACT_POINT_01`（双联炮管）而被迫整楼打转且无法抬头，同时 `pitch` 绕 `Vector3.FORWARD` 反向、`_recoil` 后坐未生效。现已在 `_load_pack()` 按骨骼树严格拆分出静止底座（`rig_holder`）+ 独立 360° 水平 `TurretPivot` + 独立抬头仰射 `PitchPivot`（绕 `+Z` 正确抬头）+ `GunRecoilHolder`（沿 `-X` 真实炮管后坐回弹）+ 原版真实炮口节点（`sb_sentry` `FXMUZZLEFLASH_01..03`、`sb_flak` `FX_WEAPON_01/02` 双口交替、`ab_pillbox` 双联机枪口、`ab_prism` 塔顶 `FX_WeaponA`、`sb_tesla` 顶端 `BONE_CONTACT_POINT_04`），并取消 `FLAK_TOWER` 的整楼旋转。
  - **炮口开火、建筑边缘射程、伤害飘字、敌方火箭防自爆与 3D 掩体视线遮挡**（[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)）：玩家与敌方防御建筑统一改从 `struct_3d.get_muzzle_world_pos()` 开火并实时按目标高低差俯仰追踪；防御塔打敌方建筑按建筑外缘距离（扣除 `hit_radius`）判定；补齐 `_on_tower_fired_enemy` / `_on_tower_fired_structure` 的克制伤害飘字反馈；修复 `fx_pool.gd` 敌方火箭弹/坦克炮弹漏判 `is_friendly` 导致首帧在发射者自身 `enemy_hit_pts` 原地自爆且穿防塔（Layer 8）的问题，改按敌我分流检测并接入 Layer `1 | 8` 与真实起伏地面高度；在 `stage.gd` 新增 `_resolve_enemy_shot_los()` 并在 `_on_enemy_hitscan` / `_on_structure_fired` 接入 Layer 1 实体掩体遮挡射线检测（`enemy_structure.gd` 提升 `col_body` 为成员变量便于排除发射建筑自身碰撞盒，区分主角站立 `y+1.32m` 与卧倒/滑铲 `y+0.52m` 受击高度，对 `target_kind == "radio"` 放行命中 `RadioBase` 不让电台无敌，被墙体/实心碉堡/卧倒沙袋挡下时视觉弹道截断于碰撞点溅起火花且 0 掉血）；顺手修复 `hud.gd` 雷达绘制循环内 `sz` 局部作用域越界报错。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过更新后的专项 [chronicles_fps_defense_attack_regression.tscn](iron_tide/tests/chronicles_fps_defense_attack_regression.tscn) **13 / 13**（含 5 座防御建筑刚体拆件/抬头/后坐、玩家防御塔自动攻击与仰射、敌方火箭防自爆、以及开阔地受击/实心碉堡挡弹/沙袋卧倒挡弹与起身交火/电台不误挡 4 项视线遮挡断言），并复测 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **231 / 231**、[chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13** 与 [chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn) **9 / 9**（均 0 失败、0 报错）；有头实机窗口下 5 座防御建筑炮塔转向、防空炮双管抬头仰射、后坐与掩体溅火花观感待重启试玩确认。

- 完成战场主干热点性能优化第二十一批（`O112–O115`，尤复速度 4 基准节奏、开启 Auto W `--include-auto-w` 口径，保留 15 Hz 物理目标与全画质规模）：
  - **4 项同源 0 差异优化同步合入**：
    - **O112（2× 细节页绘制、RA2 贴图辅助与单位精灵热路径）**（[shp_detail.gd](iron_tide/scripts/core/shp_detail.gd)、[ra2_art.gd](iron_tide/scripts/core/ra2_art.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)）：`ShpDetail` 预存 `entry.page_file`、支持 `known_detail` 透传并用单次 `get_meta(..., false)` 哨兵替代 `has_meta`+`get_meta`（满编 479 样本 ABBA **−10.48%**，0 差异）；`RA2Art.begin_detail_draw` `StringName` 常量化与双空字典跳过交换（ABBA **−2.45%**），`sprite_grade` 字典级 `_grade` 缓存 + `span_anchor`/`visible_sprite_rect` 去 `get(..., [])`/`get_or_add(..., {})` 临时堆分配（645 贴图 ABBA **−14.00%**，0 差异）；`Unit._draw_ra2_sprite_uncached` 常量化 9 组集合去临时 Array 分配、`sp_has`/`_is_underwater_type`/`CloakVisual._active_ids` 短路并透传 `known_missile_pitch`（保留 `has_slope_pose()`）。
    - **O113（履带采样与合批裁剪）**（[vehicle_tracks.gd](iron_tide/scripts/world/vehicle_tracks.gd)）：`VehicleTracks.sample` 接入 `TRACKED_SET`、`StringName` 键常量、`_battle_layers` 缓存与静止无余量履带车早退（23 履带车 ABBA **−50.91%**，0 差异）；`_refresh_batches` 外提 `is_instance_valid(world)`、直引用 `MultiMesh` 并内联 `fog.visible_cells`（800 履带印 ABBA **−34.18%**，0 差异）。
    - **O114（AI 战力筛选与调度队列）**（[unit.gd](iron_tide/scripts/units/unit.gd)、[skirmish_tactics.gd](iron_tide/scripts/world/skirmish_tactics.gd)、[ai_unit_dispatch.gd](iron_tide/scripts/world/ai_unit_dispatch.gd)）：`Unit.deploy_building_id()` 静态 `_source_deploy_bid_cache` 缓存 + `SkirmishTactics.fighter()` 强类型化、`progression_v1` 跳过与普通单武器免调 `_active_weapon()`（345 单位 ABBA **−22.41%**，0 差异）；`AiUnitDispatch._begin()` 空队列早退、强类型 `Unit`、内联 `BattleRequest.house_teams`（ABBA **−17.25%**，0 差异）+ `pump()`/`defer_job()` 消除 `admitted.keys()` 数组拷贝与临时 `{}` 字典分配。
    - **O115（`LocalTraffic` 候选缓存与避让几何）**（[local_traffic.gd](iron_tide/scripts/units/local_traffic.gd)）：`_query_watch: Array[Unit]` 强类型化、标量距离与非车道几何剪枝（200 载具 ABBA：`_can_reuse_candidates` **−17.71%**、`_rebuild_candidates` **−11.57%**、`_exact_avoidance_contacts` **−4.52%**，全 0 差异）。
  - **严格判退项（未合入）**：`LocalTraffic._congestion_blocker_ahead`（`+17.45%`）、O116 `MiniMap._draw`（`+4.79%`）与 O117 `Unit._refresh_target` 循环体拆标量（`+2.57%`）。
  - **实测结果与待验证范围**：
    - 10 套官方无头回归共 **4,395 / 4,395 项全绿（0 失败）**（8 套核心回归 4,304 + `ai_dispatch_regression` 29 + `skirmish_tactics_regression` 62，另核实 `vehicle_tracks_regression` 与原版无头 31/31 逐条一致且 0 脚本报错），生产仓库带 Autoload 加载 `battle.tscn` `EXIT=0`。
    - 30s 开启 Auto W 满编原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；窗口 `otherCPU(meas)=22.1%`，未改标尺 `FogOfWar.rebuild` 单次 −12.8%）：`NavalContact.dive_fraction` 调用 **−99.9%**（含子 **−99.8%**）、`RA2Art.sprite_grade` 单次 **−75.9%**（含子 **−77.6%**）、`Unit.deploy_building_id` 单次 **−55.8%**（含子 **−52.3%**）、`VehicleTracks.sample` 单次 **−54.6%**（含子 **−57.1%**）、`VehicleTracks._refresh_batches` 单次 **−30.8%**、`BattleRequest.is_ai_house` 调用 **−25.0%**（含子 **−25.5%**）、`Unit._draw_ra2_sprite_uncached` 单次 **−19.9%**（含子 **−26.1%**）、`ShpDetail.draw` 单次 **−17.0%**（含子 **−18.2%**）、`SkirmishTactics.fighter` 单次 **−16.4%**、`AiUnitDispatch._begin` 单次 **−16.3%**、`LocalTraffic._can_reuse_candidates` 单次 **−15.7%**，`Unit._sync_special_flags` 调用 **−0.1%**（零成本转移）。
    - Release 无头 Frame-Only 双档实测（0 报错，`otherCPU(meas) 23.0%–23.4%`，因负载低于 O111 `43.1%` 不跨档硬比）：1.5× `19.03 FPS` / P50 **`55.70 ms`** / P95 **`78.34 ms`** / 慢帧(>33.33ms) `79.7%` / `446` 步（模拟 `89.31s`）；1.0× `26.38 FPS` / P50 **`41.92 ms`** / P95 **`67.31 ms`** / 慢帧(>16.67ms) `77.5%` / `448` 步（模拟 `59.89s`）。干净宿主环境与全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收待后续持续收口后执行；详细记录见 [SESSION_2026-12-01_PERF_BATCH_O112_O115.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O112_O115.md)。

- 为局外养成存档（`user://iron_tide_meta.json`）补齐 **滚动备份自动恢复 + 无头测试防误清真实存档双层护栏**：
  - **`.bak` 滚动备份、坏档自动回退与重置前留底**（[meta_progress.gd](iron_tide/scripts/autoload/meta_progress.gd)）：`save()` 在覆盖主存档前自动校验并原子更新滚动备份 `user://iron_tide_meta.json.bak`；`load_save()` 若遇到主存档缺失或 JSON 损坏，自动回退读取 `.bak` 恢复养成进度且不以坏档覆写备份；玩家在游戏内主动触发 `reset_save()` 前自动将原档留底至 `user://iron_tide_meta.json.pre_reset.bak`。
  - **无头/测试进程防误写正式存档硬拦截**（[meta_progress.gd](iron_tide/scripts/autoload/meta_progress.gd)）：新增 `_is_production_userdata_dir()` 与 `_should_block_real_save_write()`，若检测到无头模式或命令行指向 `tests/` 且 `OS.get_user_data_dir()` 仍落在真实正式玩家目录（`Iron Tide RTS` 未隔离）时，`save()` 与 `reset_save()` 直接报错拦截并返回，彻底杜绝未隔离测试覆盖真实局外养成存档（隔离 `APPDATA` / `.validation` / `Temp` / `override.cfg` 均正常放行）。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增专项 [meta_save_guard_regression.tscn](iron_tide/tests/meta_save_guard_regression.tscn)（`GUARD_EXIT=0`，覆盖正式目录识别、隔离目录放行、完整恢复档加载、`.bak` 滚动生成、坏档自动回退恢复与 `pre_reset.bak` 留底）；有头实机打开主菜单检查老家/科技/技能/英雄/百合子/CG 恢复画面待玩家重启游戏确认。

- 为「英雄列传」FPS/TPS 模式追加 **玩家寻敌指引系统（3D 地面流动箭带 + 视野外敌军方向标 + `[Tab / T]` 一键战术扫描）**，彻底解决起义 3D 大地图残敌藏匿与敌营难找的问题：
  - **智能 3D 地面寻敌指引与优先级裁决**（[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：扩展 `GroundNavTrail` 与 `_resolve_nav_guidance()`，在保持残血热汤箱、开战电台、撤离光柱原有最高优先级的前提下，新增全场景寻敌链路——优先锁定存活 Boss（`enemy_boss`），其次最近存活敌军（`enemy`），清敌后自动锁最近活跃敌方刷兵建筑（`spawner`）；残敌收尾（`≤ 4` 名）、Boss 远离/不在视野内、最近敌军 `≥ 28m` 或大波次连续 `2.6s` 视野前 `26m` 无敌军时自动激活猩红/金红地面流动光箭带，正面贴脸（`< 5.2m`）自动收起不挡近战视线。
  - **视野外敌军方向标与右上「战术寻敌」态势卡**（[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)）：新增 `_collect_enemy_markers()` 与 `_compute_enemy_hud_layout()`，在屏幕安全边距内侧自动绘制视野外敌军方向三角尖角与距离微标（区分 Boss `★` / 空军 `空` / 载具 `甲` / 敌营 `营` / 敌堡 `堡` / 步兵，常规最多 4 个、扫描态最多 6 个，与主导航边缘指针自动去重）；在右上角雷达左侧新增 `EnemySeekCard`（对齐右侧建造栏左缘），实时显示 `[Tab] 寻敌` 就绪/扫描/充能进度条、敌军与敌营计数以及最近敌方目标的 8 方位箭头、距离与名称。
  - **`[Tab / T]` 一键战术寻敌扫描**（[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)）：按下 `Tab` 或 `T`（持续 `6.0s`、冷却 `5.0s`）立刻释放主角脚底 3D 声呐扩散光环与雷达扩散扫描波纹、强制锁定最近敌军/敌营地面流动指引、为视野内全图敌军/敌营叠加隔墙可见的青红四角透视锁定框，并播报目标名、距离与 8 方位；同步更新暂停菜单与列传大厅操作键位说明，切幕自动重置扫描状态。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增专项 [chronicles_fps_enemy_seek_regression.tscn](iron_tide/tests/chronicles_fps_enemy_seek_regression.tscn) **10 / 10 通过（0 失败，stderr 为空）**，并复测 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **226 / 226**、[chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13** 与 [chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn) **9 / 9**（全部 0 失败、stderr 0 字节）；有头实机窗口下视野外方向标密度、透视扫描框亮度与右上寻敌态势卡排版观感待试玩确认。

- 修复「英雄列传」3D 后花园与 TPS/FPS 视角下炉火（`E2`）及步兵 2× 公告板贴图与专属挂件（双排气炉匣 / 铜钢护肩 / 卧倒金鳞甲）错位、未完全跟上的问题：
  - **查实的四处根因与修复**：
    1. **2× 高清细节页缺失水平裁剪偏移 `off_x`**：此前 [sprite_billboard.gd](iron_tide/scripts/chronicles_tps/sprite_billboard.gd) 应用 2× 裁剪页（`crop_pos` / `crop_size`）时仅补偿垂直偏移 `off_y`、水平中心强行置零，导致持枪/行走/卧倒等非对称帧的身体相对未裁剪原帧坐标偏移 `2~10 px`（实测朝左持枪帧 `quad_offset.x = -0.237 m`），与原帧坐标系的炉匣/护肩/卧甲明显脱节；现已在 [tps_billboard_remap.gdshader](iron_tide/shaders/tps_billboard_remap.gdshader) 新增 `uniform vec2 quad_offset` 沿屏幕相机 `right`/`up` 精确偏移（不受父节点旋转影响），并在 `sprite_billboard.gd` 同步写入 `off_x`/`off_y`。
    2. **8 朝向映射顺逆时针反向**：[sprite_billboard.gd](iron_tide/scripts/chronicles_tps/sprite_billboard.gd) `_compute_relative_facing()` 此前误用顺时针 `atan2(sx, -sy)`，而实测 RA2 原版步兵 SHP（[E2_0.png](iron_tide/assets/ra2/detail/E2_0.png) 与 [hero_armor.gd](iron_tide/scripts/units/hero_armor.gd)）均为逆时针（`0=N, 1=NW, 2=W, 3=SW, 4=S, 5=SE, 6=E, 7=NE`），导致角色向右移动时身体播成朝左、炉匣却画在左侧枪口前；现已修正为 `atan2(-sx, -sy)`，相机轴改为优先取活跃 3D 相机水平 `basis.z` 与着色器完全同源，并补齐 VXL 公告板 `facing_offset`。
    3. **护肩左肩向量符号写反**：[hero_3d_visual.gd](iron_tide/scripts/chronicles_tps/hero_3d_visual.gd) 此前误将 `shoulder2` 写成 `Vector2(-sy, sx)`（与原版 2D `hero_armor.gd` 的 `Vector2(forward.y, -forward.x)` 相反），导致护肩位置与前后遮挡关系颠倒；现已修正为 `Vector2(f2.y, -f2.x)` 并对齐原版护肩垂直中心（`head_px.y + 11.0`）。
    4. **挂件姿态朝向未锁定当前播放帧**：此前 `hero_3d_visual.gd` 用连续 `actor_forward` 驱动挂件，导致 45° 切帧边界与 `Idle1`/`Idle2`/`Cheer`/`Paradrop` 单朝向动画期间挂件脱离身体；现已新增 `_resolve_pose_bearing()` 复用 `HeroArmor.IDLE_BEARINGS`、单朝向固定正面 `4.0` 及 8 方向离散 `last_facing`，并在首帧定位前隐藏挂件防脚底闪现。
  - **验证范围**：在 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd) 新增逆时针 8 朝向逐项校验、2× `quad_offset` 水平/垂直实测断言以及炉火四正朝向 + 单朝向 `Cheer` 挂件与 2D 原版 `hero_armor.gd` 逐像素同向/同遮挡断言；Godot 4.7.2 无头隔离存档实测通过 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **226 / 226 全通过（0 失败，stderr 为空）**；有头实机 3D 后花园与 TPS 战场下炉火行走/转身/挥手/卧倒实机贴合观感待试玩确认。

- 根治全项目移植《红警3：起义时刻》3D 模型（含 3D「后花园」五大场景、「英雄列传」FPS/TPS 建筑与防御塔及三幕起义 3D 实景地图）的贴图闪烁与 Z-fighting 问题：
  - **查实的五大根因与逐项修复**：
    1. **剔除 100% 共面重叠的 `*_FILL` 建造填充子网格**：RA3 原版建筑导出时混入了与 `NEWSKIN` 顶点完全重合、同向贴合但贴图不同（`SBBuilding_Metal.png` / `ABBuilding_Metal.png` / `cbbuilding_wood.png`）的 `NEWSKIN_FILL` / `NEWSKIN_FILL01` 建造/截面填充壳（涵盖后花园 5 座苏联建筑 `sb_barracks`/`sb_warfactory`/`sb_conyard`/`sb_tech`/`sb_navalyard`、列传 4 座动画建筑 `ab_barracks`/`ab_warfactory`/`sb_sentry`/`sb_power` 与 5 座起义地图建筑及叠加态 `ALERTLIGHT` / 不透明 `fxlenzflare` 面片）；已在 [ra3_prop_library.gd](iron_tide/scripts/chronicles_tps/ra3_prop_library.gd)、[ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd)、[uprising_map_loader.gd](iron_tide/scripts/chronicles_tps/uprising_map_loader.gd) 运行时过滤并同步补齐 [import_chronicles_buildings.py](tools/ra3_mirage/import_chronicles_buildings.py)、[import_chronicles_animated.py](tools/ra3_mirage/import_chronicles_animated.py) 与 [import_uprising_map.py](tools/ra3_mirage/import_uprising_map.py) 导出端过滤。
    2. **恢复硬件背面剔除（`CULL_BACK`）+ 同向重复三角面去重 + 法线切线生成**：全仓校验全部 RA3 3D 网格 100% 符合 Godot CW 正面绕序，而原版建筑/碉堡/起重机/磁暴线圈/灌木/铁丝网本身采用背靠背双面共面建模（单网最多达 3,628 对反向共面三角）；将 [ra3_prop_library.gd](iron_tide/scripts/chronicles_tps/ra3_prop_library.gd) 实体材质与 [tps_ra3_structure.gdshader](iron_tide/shaders/tps_ra3_structure.gdshader) 从 `cull_disabled` 切换为 `CULL_BACK`（[uprising_map_loader.gd](iron_tide/scripts/chronicles_tps/uprising_map_loader.gd) 仅对无背靠背建模的单面透空树叶/护栏保留 `CULL_DISABLED`），新增按绕序循环键剔除同向重复共面三角（如 `sb_tech` 610 面、`sb_airfield` 96 面、`ab_pillbox` 44 面、`R3TESLA.TURRET` 14 面），并为带法线贴图的 `ArrayMesh` 补全 `SurfaceTool.generate_tangents()`。
    3. **批量开启 260 张 RA3 3D 贴图 Mipmap 与各向异性过滤**：此前 `chronicles_props`、`chronicles_animated`、`uprising_maps`、`uprising_molotov` 及 `AP_MirageDisguises01.png` 等 3D 贴图 `.import` 均为 `mipmaps/generate=false`，导致镜头移动时远近表面高频摩尔纹抖动；现已为全部 260 张 3D 贴图开启 `mipmaps/generate=true`（严格保留三幕 `terrain_splat.png` 为 `false` 防索引插值破坏）并经无头 `--import` 重建，所有 3D RA3 材质与燃烧瓶（[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)）统一开启 `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`。
    4. **提升 24-bit 深度缓冲精度、调优阴影偏移并消除后花园与道路共面交叠**：[garden_canvas.gd](iron_tide/scripts/chronicles_tps/garden_canvas.gd) 相机 `near` 升至 `0.25`（深度精度约 ×5）、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd) 升至 `0.15`；[garden_builder_3d.gd](iron_tide/scripts/chronicles_tps/garden_builder_3d.gd)、[garden_extra_scenes_3d.gd](iron_tide/scripts/chronicles_tps/garden_extra_scenes_3d.gd) 与 [level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd) 统一配置 `shadow_bias = 0.08` / `shadow_normal_bias = 1.6`，并消除后花园坦克坪/车库标线四角、冰港甲板黄边与 H 停机坪横竖标线以及起义地图同贴图交叉路段的共面重叠（同步修正道路俯视 CW 绕序与 `CULL_BACK`）。
    5. **校准 RA3 非 PBR 暗反照率、降低高金属度发黑并补齐对向补光**：实测 RA3 漫反射贴图在线性空间均值仅 `0.05–0.09`（且雪夜环境光偏冷蓝、红通道仅 `0.08`），叠加高 `METALLIC`（`0.36–0.48`）在暗夜天空下吸收漫反射并反射黑天，导致哨戒炮 `sb_sentry` 红砖/装甲与后花园建筑整体发黑；现已在 [tps_ra3_structure.gdshader](iron_tide/shaders/tps_ra3_structure.gdshader)（幂次提亮反照率、`house_color × 2.35`、`METALLIC` 降至 `0.18`、`col × 0.28` 暗部保底反射）、[ra3_prop_library.gd](iron_tide/scripts/chronicles_tps/ra3_prop_library.gd)（反照率 `×1.62`、`metallic = 0.14`、贴图自发光 `0.24` 保底）与 [uprising_map_loader.gd](iron_tide/scripts/chronicles_tps/uprising_map_loader.gd)（反照率 `×1.52`、贴图自发光 `0.24`）统一提亮校准，在 [level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[garden_builder_3d.gd](iron_tide/scripts/chronicles_tps/garden_builder_3d.gd) 与 [garden_extra_scenes_3d.gd](iron_tide/scripts/chronicles_tps/garden_extra_scenes_3d.gd) 调暖夜雪环境光并补齐逆向无阴影补光 `DirectionalLight3D`，同步为新增 5 座 `chronicles_animated` 建筑的 18 张贴图开启 Mipmap（全 12 座 57/57 张贴图 100% 启用）。
  - **验证范围**：Godot 4.7.2 无头 `--import` 退出码 0、stderr 0 字节（278 张贴图零报错重导）；隔离存档实测通过更新后的 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **226 / 226**（含后花园/列传零 `_FILL`、`CULL_BACK`、各向异性 Mipmap 与近裁剪面防回归断言）、[uprising_map_regression.tscn](iron_tide/tests/uprising_map_regression.tscn) **40 / 40**、[chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13** 与 [chronicles_molotov_regression.tscn](iron_tide/tests/chronicles_molotov_regression.tscn) **13 / 13**（全部 0 失败、退出码 0、stderr 0 字节）；有头实机窗口下哨戒炮红砖/装甲亮度、后花园 5 场景与列传三幕贴图稳定度待试玩确认。

- 修复「英雄列传」FPS/TPS 第二幕《冰封补给谷》列传物件《凹窝铁锅盖》被埋进中段补给卡车内部及三幕列传物件难以发现的问题：
  - **根因与位置修复**：此前 [catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd) 将第二幕《凹窝铁锅盖》（`dented_lid`）摆放在 `(13.8, 0.55, -2.5)`，恰好落在 [level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd) 中段补给卡车 `ValleyMidTruck`（中心 `(11.4, 0.0, -1.8)`、实寸 `7.26m×2.90m×2.75m`、偏航 `145°`）的车身与碰撞体内部；同时四辆补给卡车碰撞体此前未同步车体旋转角与实长，导致玩家贴车才能误触拾取。现已将《凹窝铁锅盖》移至中段公路东侧开阔路灯旁 `(9.2, 0.55, 4.2)`（距卡车中心 `6.39m`、完全脱离车体与障碍），为 `_add_collider_box()` 补齐 `yaw_deg` 旋转并按 `7.0×2.8×2.7` 对齐三幕全部 4 辆补给卡车碰撞体；在三幕统一接入 `_append_collectible_clears()` 自动排除列传物件周围 `4.2m` 原版起义物件，并补齐第一幕 `_spawn_zone_collectibles()` 的起伏地形贴地参数。
  - **3D 暖金光柱与 HUD/雷达指引升级**：在 [level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd) 与 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 将列传物件由原 `0.45m` 贴地小方块升级为 **贴地暖金光环 + 7m 纤细暖金指引光柱 + 齐胸悬浮旋转菱晶与轨道环**（与青绿撤离光柱清晰区分）；在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 新增列传物件 3D→2D 暖金遗物菱标 `★ 物件名 距离m`（近中距 `≤48m` 或战前/撤离收尾阶段全程显示，撤离阶段若仍有未拾遗物在视野外同步给出暖金边缘方向指针），并将小地图雷达标点升级为脉冲金色菱星与外环。
  - **验证范围**：在 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd) 新增三幕列传物件全障碍盒防遮埋几何检查与光柱结构断言；Godot 4.7.2 无头隔离存档实测通过 `uprising_map_regression.tscn` **40 / 40（0 失败，stderr 0 字节）**，以及 `chronicles_tps_regression.tscn` 全部 **12 / 12 项列传物件防遮埋/结构/拾取断言通过**（全套 223/224，余 1 项为仓库既有 `sb_bunker` Alpha Scissor 回归差异，与本次改动无关）；有头实机暖金光柱亮度、世界菱标与卡车绕行观感待试玩确认。

- 完成全仓 50 张地图（39 张零售地图 + 11 张自制/远征地图）断桥与维修小屋普查，修复《红警2 · 弹片山》（`yr_shrapnel`）天生断桥不可修/修完不补全，以及《尤复 · 电路板》（`yr_crctbrd`）南侧大桥南端维修小屋绑错到纯陆地废旧占位格的问题：
  - **原图查实与根因**：全仓 39 张零售图逐格核对确认：① 仅 `yr_shrapnel` 东南角两座通往彩矿岛的低桥（竖向 `x=104..106, y=90..100` 含 `y=95` `LOBRDG27` 与 `LOBRDG08/09`；横向 `x=88..98, y=102..104` 含 `x=93` `LOBRDG28` 与 `LOBRDG17/18`）在原版地图中开局即为断桥，此前 [bridge_sections.gd](iron_tide/scripts/world/bridge_sections.gd) 漏判 `LOBRDG28` 横向方向、[native_maps.gd](iron_tide/scripts/world/native_maps.gd) 与 [bridge_damage.gd](iron_tide/scripts/world/bridge_damage.gd) 未将其初始化为断口且锁死维修小屋 `bridge_repaired = true`、[native_bridge_art.gd](iron_tide/scripts/world/native_bridge_art.gd) 在修好后仍裸露带断口底图；② `yr_crctbrd`（18 处）、`yr_lostlake`（4 处）与 `yr_shrapnel`（1 处）存在 23 处西木原图遗留在纯陆地上的 0 精灵废旧低桥占位格（仅 `OverlayData=0/2` 无 `:1` 精灵），其中 `yr_crctbrd` 南岸 `x=55..60, y=128` 抢走了南侧大桥（`x=52..54, y=121..126`）南端维修小屋 `(55.5, 127.5)` 的绑定，导致该桥炸断后无法从南岸小屋修理。
  - **完整修复与旧档迁移**：在 [native_maps.gd](iron_tide/scripts/world/native_maps.gd) 剔除纯陆地 0 精灵废旧低桥残留格（使 `yr_crctbrd` 12 桥 24 小屋、`yr_lostlake` 4 桥 8 小屋、`yr_shrapnel` 8 桥 16 小屋 100% 精准绑定），并解析缓存 `prebroken_bridge_cells` / `prebroken_bridge_sections` / `prebroken_bridge_spans`；在 [bridge_damage.gd](iron_tide/scripts/world/bridge_damage.gd) 与 [battle.gd](iron_tide/scripts/world/battle.gd) 新增带防重标记 `native_prebroken_initialized` 的 `ensure_initial_breaks()`，使新开局与未迁移旧存档均正确开放天生断桥修理、已修桥读档保持完好；在 [native_bridge_art.gd](iron_tide/scripts/world/native_bridge_art.gd) 新增 `intact_name()` 与 `_span_matches_baked()`，修复后自动合成完整木桥覆盖底图断口并在二次异位炸桥时正确保留原断口完好面板。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增全仓体检 [all_maps_bridge_audit.tscn](iron_tide/tests/all_maps_bridge_audit.tscn) **1,048 / 1,048**（覆盖全部 15 张带桥零售图与 11 张自制/远征图的每座桥与每座维修小屋绑点、开局断桥、炸桥、两岸工程师下单修理、远端小屋修桥与冷读档）、[bridge_art_regression.tscn](iron_tide/tests/bridge_art_regression.tscn) **218 / 218**（并已目视核对 `shrapnel_repaired_0.png` / `shrapnel_repaired_1.png` 补全木桥严丝合缝）、[bridge_sections_regression.tscn](iron_tide/tests/bridge_sections_regression.tscn) **344 / 344**、[high_bridge_overpass_regression.tscn](iron_tide/tests/high_bridge_overpass_regression.tscn) **93 / 93**、[bridge_indicator_regression.tscn](iron_tide/tests/bridge_indicator_regression.tscn) **24 / 24**、[hills_bridge_layers.tscn](iron_tide/tests/hills_bridge_layers.tscn)（exit 0）、[all_map_slope_audit.tscn](iron_tide/tests/all_map_slope_audit.tscn)（50 图 / 39 原图 0 失败）及 [native_maps_regression.tscn](iron_tide/tests/native_maps_regression.tscn) 中全部带桥地图 0 失败；有头实机窗口中《弹片山》远征旧档与《电路板》南桥修桥观感待试玩确认。

- 修复「英雄列传」FPS/TPS 模式灰熊坦克（`MTNK`）3D 体素模型错用成天启坦克（`mtnk.vxl`）的问题：
  - **根因与修复**：《红警 2》`rules.ini` 中 `[MTNK]`（灰熊坦克）的 `Image=GTNK`，而 `art.ini` 中的 `[MTNK]` 实为天启坦克（双管主炮 + 双防空导弹架）；此前 [bake_ra2_vxl_3d.mjs](tools/bake_ra2_vxl_3d.mjs) 误将 `MTNK` 映射至 `mtnk`/`mtnktur`/`mtnkbarl`。现已改为精确读取原版 `gtnk`/`gtnktur`/`gtnkbarl` 重新烘焙 [MTNK.v3d](iron_tide/assets/ra2/vxl_3d/MTNK.v3d)（车身 16,544 三角形 / 单管炮塔 4,252 三角形 / 1,868.6 KB，保留原版 VXL 法线高光与阵营重映射区），并为全 6 辆 `.v3d` 头信息写入 `source` 溯源字段（同步核对 `HTNK→htnk`、`MGTK→rtnk`、`SREF→sref`、`FV→fv`、`HTK→htk` 其余 5 辆映射均正确）；在 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd) 新增 `MTNK.v3d` 溯源 `gtnk` 防回归断言。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **213 / 213 全通过（0 失败，退出码 0）**；有头实机战场上灰熊坦克单炮管外观与炮塔旋转观感待试玩确认。

- 完成战场主干热点性能优化第二十批（`O105–O111`，尤复速度 4 基准节奏、开启 Auto W `--include-auto-w` 口径，保留 15 Hz 物理目标与全画质规模）：
  - **6 项同源 0 差异优化同步合入**：
    - **O105（武器选择 → 目标合法性 → 可见性全链路）**（[game_data.gd](iron_tide/scripts/autoload/game_data.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)）：`GameData` 战斗规则增加空串早退与原键大小写缓存及 `warhead_special_flags` 位掩码；`Unit` 新增 `_SF_CONCEAL` 只读位掩码与 `_is_mirage_id` / `_blocks_land_targeting` / `_allied_weapon_flags` / `_has_warhead_immunity` 静态缓存；`AlliedAbilities.valid_weapon_target` 接入位掩码与零查表快路；`Battle.actor_visible_to` 内联房队/迷雾格访问并将 `dive_cloak` 推迟至迷雾通过后校验（满编同进程 ABBA：`actor_visible_to` **−33.1%**、`_weapon_domain_valid` **−17.0%**、`valid_weapon_target` **−15.2%**，全 0 差异）。
    - **O106 / O107（单位物理帧与移动滑移）**（[unit.gd](iron_tide/scripts/units/unit.gd)）：`_physics_process` 内联 `motion_pose.capture`（ABBA **−14.9%**）与 `_tick_skills` `bonuses` 下标直读；新增 `_SF_TRAFFIC` 与只读 `_EMPTY_EXCEPTIONS` 零数组分配快路、`_slide_across_bridge_layers` 改用 `_is_crusher`/内联 overpass/只读 `ANCHOR`、`_move_water_safe` 复用 `step`、`_domain_ok` 直读 `_combat_world`（317 单位物理帧 ABBA：`_traffic_collision_exceptions` **−8.1%**、`_domain_ok` **−30.4%**，0 差异）。
    - **O109（血条覆盖层与深度排序）**（[building.gd](iron_tide/scripts/buildings/building.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)）：`Building.hp_bar_rect` 按受损帧/材质/半径缓存（300 建筑 ABBA **−33.8%**，0 差异）；`Battle._draw_hp_overlay` 标量仿射裁切（`c_diffs=0`）并透传 `known_rect` 消除二次 `hp_bar_rect()` 调用；`Battle._update_depth_order` 改强类型 `Unit`、预提 `proj_bias` 与 `deck != null` 短路。
    - **O110 / O111（迷雾战斗可见发布与单位视野半径）**（[fog_of_war.gd](iron_tide/scripts/world/fog_of_war.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)）：`_publish_combat_sight` 黑雾内外双短路（643 实体在 O105 之后叠加再降 **−5.3%**，0 差异）；`_unit_vision_radius` 接入 `_has_sensor_cells`/`_is_plain_aa_vision` 与只读位掩码守卫（320 活单位 ABBA **−7.9%**，0 差异，零 `_sync_special_flags` 调用）。
  - **严格判退项（未合入）**：`O106-sk`（`_tick_skills` 外层重复门控 `+20.8%`）、`O106-aa`（`tick_actor` 提前 `get_instance_id()` `+27.6%`）、`O108`（`UnitSelectionOutline` 帧级缓存 v1 `+3.1%` / v2 `+1.3%`）及 `O109-depth-sf`（`+1.8%`）。
  - **实测结果与待验证范围**：
    - 8 套官方无头回归共 **4,022 / 4,022 项通过**（`fog_rules` 300、`fog_expiry_equivalence` 714、`fog_hold_equivalence` 300、`allied_abilities` 240、`passing_traffic` 872、`ai_wall_clearance` 104、`wall_fire` 68、`wall` 1,424，均 0 失败 `EXIT=0`），生产仓库带 Autoload 加载 `battle.tscn` `EXIT=0`。
    - 30s 开启 Auto W 满编原生 1.5× 重采样（0 报错，`auto_w_disabled=false`；宿主机 `otherCPU` 升至 `36.0%`，未改标尺函数被动拉长 `+11.2%～+16.3%`）：`UnitMotionPose.capture` 调用 **−99.8%**、`unit_blocks_land_targeting` **−99.6%**、`Unit.ignores_warhead` **−95.1%**、`Building.ignores_warhead` **−82.8%**、`FogOfWar.is_visible_at` **−67.2%**（含子 **−68.3%**）、`BattleRequest.friendly` **−45.4%**（含子 **−49.3%**）、`Building.hp_bar_rect` **−20.8%**、`Unit.hp_bar_rect` **−20.9%**，逆风下 `_ordinary_weapon_visibility` 含子 **−22.1%**、`valid_weapon_target` 含子 **−12.7%**、`_weapon_domain_valid` 含子 **−7.1%**、`_publish_combat_sight` 含子 **−4.2%**、`actor_visible_to` 含子 **−2.3%**、`_unit_vision_radius` 含子 **−1.9%**，`Unit._sync_special_flags` 调用净降 **−0.5%**（零成本转移）。
    - Release 无头 Frame-Only 双档（高负载区 `otherCPU 43.7%–44.1%`，高于 O104c `+4.1～+4.7pp`，不与低负载基线跨档硬比）：1.5× `14.28 FPS` / P50 **`61.16 ms`**（逆风降 −10.7%）/ 慢帧(>33.33ms) **`85.6%`**（回落 −8.6pp）/ P95 `131.66 ms` / `362` 步（模拟 `72.52s`）；1.0× `18.37 FPS` / P50 **`55.16 ms`** / 慢帧(>16.67ms) **`91.1%`**（回落 −3.0pp）/ P95 `97.82 ms` / `427` 步（模拟 `56.96s`）。干净宿主环境与全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收待后续持续收口后执行；详细记录见 [SESSION_2026-12-01_PERF_BATCH_O105_O111.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O105_O111.md)。

- 修复肉鸽「铁潮远征」未来科技暗线《白幕协议》在高周目老存档前期不刷「白频信号」中继器及雷达悬停报错的问题：
  - **高周目补拿不再被前几周目关卡门槛锁死**：在 [futuretech_story.gd](iron_tide/scripts/expedition/futuretech_story.gd) 调整 `next_available_fragment()` 为仅在残片首发周目遵守 `min_stage`（保留 1–3 周目初见稀疏节奏），若玩家已处于更高周目补拿历史残片（例如第 7 周目 `0/10` 老档），从第 1 关起即可按 `01 → 10` 顺序逐关刷出白频中继器，不再因被 `ft_01` 第 10 关门槛卡住而只在第 1–9 关播放纯氛围雷达插话。
  - **选点兜底、雷达悬停修复与百科说明补清**：[futuretech_story.gd](iron_tide/scripts/expedition/futuretech_story.gd) `setup()` 扩展 5 方位与放宽占点距离的兜底重试防止复杂地形吞掉信标；修复 [minimap.gd](iron_tide/scripts/ui/minimap.gd) 在未来科技 NPC 通讯期间悬停小地图的查表报错；在 [field_guide.gd](iron_tide/scripts/expedition/field_guide.gd) 明示残片按 `01 → 10` 顺序截获、独立于常规战场支线、当前待截获前置残片编号，以及未刷信标时的雷达插播仅为线索铺垫，并微调 [expedition_futuretech_story.json](iron_tide/data/expedition_futuretech_story.json) 闲聊措辞减少误解。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过更新后的 [expedition_futuretech_story_regression.tscn](iron_tide/tests/expedition_futuretech_story_regression.tscn) **118 / 118** 与 [expedition_field_operations_regression.tscn](iron_tide/tests/expedition_field_operations_regression.tscn) **1,255 / 1,255**（均 0 失败、退出码 0、stderr 0 字节）；有头实机高周目补拿流程与百科排版待试玩确认。

- 修复「铁潮远征」顶栏操作按钮（「远征研究」「支线百科」「返回主菜单」及结算态「筹备新远征」）与营地态势栏资源胶囊（「补给」「维修包」）被挤压成竖排的问题：
  - **根因与修复**：[screen.gd](iron_tide/scripts/expedition/screen.gd) 中 `nav_actions` 与 `res_flow` 原先将 `HFlowContainer` 设为 `SIZE_SHRINK_END` 并嵌套于父级 `HFlowContainer` 内，导致 Godot 4 按单个最宽子节点分配宽度而强制折行竖排；现改为 `HBoxContainer`（`row()`）并配 `SIZE_SHRINK_END` + `SIZE_SHRINK_CENTER`，确保按钮与资源胶囊始终保持水平横排且在 `800×600`～`3840×2160` 全分辨率下不溢出；同步在 [expedition_layout_regression.gd](iron_tide/tests/expedition_layout_regression.gd) 补齐顶栏按钮单行横排回归断言。
  - **验证范围**：Godot 4.7.2 无头隔离存档专项实测筹备/营地/结算三态在 `800×600`、`1280×720`、`1920×1080` 下按钮与资源胶囊均同水平线横排（`EXIT=0`），`expedition_layout_regression` 新增 272 项顶栏横排及全 7 档分辨率防溢出断言全部 0 失败（总计 60,156/60,268，余 112 项为既有历史数据计数差异）；有头实机窗口观感待确认。

- 将「英雄列传」FPS/TPS 模式的 `[G]` 手雷全面替换为 **《红警3：起义时刻》苏联迫击炮摩托原版燃烧瓶**：
  - **正版起义全套原生资产提取**：新建 [import_uprising_molotov.py](tools/ra3_mirage/import_uprising_molotov.py) 从正版 Steam 起义 1.1 提取打包 [uprising_molotov](iron_tide/assets/ra3/uprising_molotov/) 全套原生资产——3D 酒瓶模型 `SUMOLOTOV`（54 顶点 / 60 三角形 + 瓶口骨骼 `FXBone01` + `SUAntiInfantryInfantry.png` 不透明墨绿玻璃高光材质）、4 张原版火焰/爆炸序列帧贴图（`FXFire01` 6×6、`FXFire02` 6×6、`FXFireScroll` 4×4、`FXEmbersLight` 2×2）、原版技能图标 `SUA_Conscript_Molotov.png`（82×82）及 16 条原版投掷/爆燃 WAV 音频。
  - **真 3D 翻滚燃烧瓶、撞击即碎即燃与 `FX_Soviet_MolCocktailBIGHit` 四层燃爆 + 残火池**：新建 Alpha 混合序列帧着色器 [tps_fx_sprite_alpha.gdshader](iron_tide/shaders/tps_fx_sprite_alpha.gdshader)（保留原版内焰炽金 + 外圈浓黑油烟），升级 [tps_fx_sprite.gdshader](iron_tide/shaders/tps_fx_sprite.gdshader) 与 [fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)——掷出后 3D 酒瓶沿投掷轴高速端对端翻滚、瓶口挂载动态 `FXFireScroll` 烈焰与暖橙火光并拉出火焰拖尾，结合真实起伏地表高度与物理射线实现落地/撞墙/撞敌即刻碎瓶爆燃，完整播放起义迫击炮摩托大号燃爆四层原版特效与原版 `PitchShift` 音效，并在落点留存 **3.5 秒地面烈焰残火池**持续灼烧池内敌方步兵（×1.35）与建筑（×1.25）。
  - **HUD 原版图标与文案同步**：在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[combat_rules.gd](iron_tide/scripts/chronicles_tps/combat_rules.gd)、[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd) 与 [hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd) 同步将 `[G]` 槽位升级为「燃烧瓶」并接入原版 `SUA_Conscript_Molotov.png` 图标，保留对建筑 ×1.60 焚城并将反步兵瞬爆倍率调优至 ×1.25。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过新增专项 [chronicles_molotov_regression.tscn](iron_tide/tests/chronicles_molotov_regression.tscn) **13 / 13 全通过（0 失败、stderr 为空）**，并在 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) 中全部燃烧瓶断言全通过（全套 211 / 212，余 1 项为并行改动引入的 `Space` 跳跃落地断言差异）；有头实机 3D 酒瓶翻滚观感、黑烟烈焰爆燃亮度、地面残火与原版爆燃音效听感待试玩确认。

- 按三层视觉减负方案重构「英雄列传」FPS/TPS 战斗 HUD 并实装 **3D 地面流动指引光带**（设计稿归档于 [chronicles_fps_hud_v1.svg](iron_tide/docs/design/chronicles_fps_hud_v1.svg) / [chronicles_fps_hud_v2.svg](iron_tide/docs/design/chronicles_fps_hud_v2.svg)）：
  - **战地建造栏移至右侧红警侧边栏并接入原版红警 2 Cameo 图标**：在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 将 `BuildQuickBar` 由底部居中 620px 横条重构为右上雷达正下方、右下弹药正上方的垂直侧边指挥带（内置 RA2 原版竖直分段电量柱 `Ra2PowerBar`、补给与电力双读数、「防御与电力 `[1~3 / 8]`」与「增援部队 `[4~7]`」分组卡片；全部 8 项卡片接入原版红警 2 `PLTICON`/`FLAKICON`/`TSLAICON`/`NPWRICON`/`E2ICON`/`FLKTICON`/`SHKICON`/`HTNKICON` 44×34 头像缩略图与左上角快捷键微章，并随可买/放置中/缺电/满编/补给不足五态动态明暗反馈、配上限格点及部署瞬闪金框），彻底释放底部中央视野，炮台放置横幅独享底部中轴。
  - **换弹动态变形瞄准头与低弹预警**：在 [player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd) 补齐 `reload_duration` / `reload_overdrive` 输出；在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 将 `_draw_crosshair()` 升级为 6 态动态瞄准头——换弹期间原四向十字刻度外扩淡出、中心切换为青白环形装填进度弧 + 旋转战术内弧 + 居中剩余秒数（`[X]` 超载 0.55× 加速换弹切换亮琥珀金），装填完成瞬间外环向内收束闪白，残弹 `≤25%` 触发底部红弧与脉冲 `[R]` 提示，并同步升级右下角精简弹药进度条。
  - **主角双侧环抱身旁状态条（彻底不遮挡头顶远处敌军/建筑血条）**：根据实机试玩反馈，将主角血量与金鳞护盾从左下 7 行文字与头顶上方移至**主角身体左侧外缘竖向弧形槽**（分段主血弧 + 受击白尾 + 开盾外圈青蓝弧与余时 + 残血 `<30%` 红闪弹出 `[H]` 热汤急救提示），**右侧身体外缘对称挂载竖向弧形耐力条**（冲刺/滑铲瞬显、`<20%` 红闪、回满 `1.2s` 自动淡出隐身），左下角彻底删除 7 行长句改用 5 枚矢量图标技能方块 + 3 条机动/被动胶囊，左上任务卡同步瘦身至 3 行。
  - **3D 地面流动指引光带与视野外方向标**：在 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 预建零每帧分配的 `GroundNavTrail` 对象池（1 枚脚底光环指向尖角 + 8 枚贴地双V波浪光箭），按任务阶段自动变色指引（青绿开战电台/北端路障、青金撤离切图光柱、橙红清怪后残余敌方兵营/战车场、暖橙残血无热汤急救热汤箱），距目标 `<4.5m` 平滑渐隐收起，并在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 联动 2D 目标悬浮菱标与视野外边缘箭头及雷达虚线指引。
  - **空格键改为标准 FPS 跳跃（翻滚顺延至 `Alt / V`）**：在 [player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd) 新增 `trigger_jump()`（`JUMP_VELOCITY = 9.2 m/s`，峰值高度约 `1.92m` 可越沙袋/跃上 1.7m 高地，带 `0.14s` 土狼时间、预输入缓冲、卧倒/滑铲无缝起跳与空中微控），在 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 与 [hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd) 同步将 `Space` 改为跳跃、`Alt / V` 保留无敌帧战术翻滚，姿态标新增「跃起滞空」。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过更新后的 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **212 / 212 通过**（含右侧建造栏 8 项原版 RA2 Cameo 图标、双侧身旁血盾/耐力锚点与自动淡出、低弹预警、换弹环形进度、图标技能栏、Space 跳跃离地 ≥1.5m 与重力落地、Alt/V 翻滚无敌帧及撤离阶段 3D 地面箭带激活与近距渐隐断言）、[chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13 通过** 与 [chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn) **9 / 9 通过**（均 0 失败、stderr 0 字节）；有头实机窗口下左右双弧间距、换弹准星、跳跃手感与地面流动光箭亮度待继续试玩确认。

- 为「英雄列传」FPS/TPS 每一幕实装 **默认苏联磁能反应炉与防御塔电量限制系统**：
  - **每关默认电厂 + 原版耗电体系 + `[8]` 扩建电厂**：在 [catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd) 为三座防御塔接入红警 2 原版耗电（哨戒炮 `-25`、防空炮 `-50`、磁暴线圈 `-75`）并新增 `[8] 磁能反应炉`（`POWER_PLANT` / `NAPOWR`，造价 `140`、供电 `+150`、单幕上限 `3` 座）；在 [level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd) 为三幕分别配置安全落点 `default_power_pos`，由 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 在每幕加载 `_load_zone` 时自动部署 1 座默认磁能反应炉（供电 `+150`，单独归档于 `player_power_plants` 不占用防御塔计数）。
  - **建造期硬拦截与电厂被毁断电停火**：在 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 新增 `get_power_status()` 与 `_sync_defense_power_state()`，电量不足时在选点进入、合法性校验与建造三端均精确拦截并提示按 `[8]` 建电厂；磁能反应炉纳入敌军攻击/炮弹溅射目标，若被摧毁导致总供电低于总耗电，场上全部防御塔在 [player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd) 立即断电停火、磁暴光球熄灭并弹出低电警报，补建电厂后即时复电恢复开火。
  - **RA2 原版同款侧栏竖直分段电量柱与雷达标记**：在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 将右侧建造侧边栏左侧直接接入仓库原版 [PowerBarControl](iron_tide/scripts/ui/power_bar.gd)（`Ra2PowerBar`，宽 `14px` 贯穿整个建造栏全高，严格沿用 RA2 高度曲线、红耗电/黄余量/绿充沛分段刻度格、白色耗电刻度线、低电 900ms 呼吸红闪与悬停明细），顶部补给盒保留精确数字读数 `lbl_power`、分组升级为「防御与电力 [1~3 / 8]」，卡片直显耗电/供电与「缺电」警示态，头顶血条标注 `(+150⚡)` 与 `（断电）`，小地图同步标出己方磁能反应炉。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [chronicles_fps_power_limit_regression.tscn](iron_tide/tests/chronicles_fps_power_limit_regression.tscn)（**9 / 9 通过，0 失败，零报错**，覆盖三幕各自默认电厂、侧栏左侧 RA2 竖直电量柱位置/高度/实时同步、三塔吃满 `150/150`、超电三端拦截、`[8]` 选点扩建至 `300`、炸电厂触发低电闪烁停火与补建复电回绿）并复测 [chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn)（**13 / 13 通过，0 失败**）；有头实机窗口下的 RA2 竖直电量柱观感、侧栏 8 槽排版与断电视觉反馈待试玩确认。

- 全面重构「英雄列传」FPS/TPS 3D 模型、头顶血条、立体复合爆炸、体积烟雾与红警 2 护甲×弹头克制体系（**载具 RA2 原版 VXL 真 3D + 步兵纯正 RA2 2× 高清动态贴纸 + 建筑/防御塔干净无杂件 RA3 真 3D**）：
  - **6 辆 RA2 载具从原版 `.vxl/.hva` 重烘真 3D 立体网格**：新增工具 [bake_ra2_vxl_3d.mjs](tools/bake_ra2_vxl_3d.mjs) 从正版 Steam RA2/YR MIX 直接提取重烘 [vxl_3d](iron_tide/assets/ra2/vxl_3d/)（`MTNK`/`HTNK`/`MGTK`/`SREF`/`FV`/`HTK` 共 6 辆 `.v3d`，含独立可旋转 3D 炮塔与原版调色板阵营色），由 [vxl_3d_mesh.gd](iron_tide/scripts/chronicles_tps/vxl_3d_mesh.gd) 与 [tps_vxl_3d.gdshader](iron_tide/shaders/tps_vxl_3d.gdshader) 渲染并挂载 Layer 8 防穿模外壳。
  - **步兵回归纯正 RA2 2× 高清动态贴纸精灵（彻底告别积木方块与无动作木偶）**：实查正版 Steam RA2/YR MIX 确认步兵与建筑仅含 2D `.shp`、无 `.vxl` 3D 网格后，在 [hero_3d_visual.gd](iron_tide/scripts/chronicles_tps/hero_3d_visual.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd) 与 [ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd) 全面使用纯正 RA2 2× 高清 8 方向全动作精灵（保留完整行走/部署沙袋/卧倒/飞行/开火/阵亡流畅原版动画及炉火 360° 零飞离挂件）。
  - **7 座建筑与防御塔全面升级为干净无杂件的 RA3 真 3D 高清模型与可旋转炮塔骨骼**：新增 [import_chronicles_animated.py](tools/ra3_mirage/import_chronicles_animated.py) 从正版起义时刻提取 [chronicles_animated](iron_tide/assets/ra3/chronicles_animated/) 7 套高清建筑与防御塔（`sb_sentry`/`sb_flak`/`sb_tesla`/`sb_power`/`ab_pillbox`/`ab_barracks`/`ab_warfactory`），其中盟军机枪防卫塔 `ab_pillbox` 严格过滤仅保留 `BASEDEFENSE` + `UPGRADE_TURRET` + `UPGRADE_MACHINEGUN` 3 个子网格、剔除其余 21 个多余叠武器升级件；由 [ra2_structures_3d.gd](iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd) 与 [tps_ra3_structure.gdshader](iron_tide/shaders/tps_ra3_structure.gdshader) 加载完整漫反射/法线/高光/阵营色贴图、`ALPHA_SCISSOR` 镂空与 `Skeleton3D` 360° 旋转炮塔骨骼，同步接入 [enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd) 与 [tower_placement_preview.gd](iron_tide/scripts/chronicles_tps/tower_placement_preview.gd)。
  - **像素级 3D→2D 高清头顶血条与克制飘字**：在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 新增 `OverheadBarsLayer`（3D 锚点实时投影至 2D 屏幕，左对齐高对比血条、受击白色缓降延迟条、名称与护甲徽标、准星聚焦放大及克制/弱效/免疫/爆头 3D 空间伤害飘字），解决旧 3D Billboard 血条视角消失、Z-fighting 与雪夜不显眼问题。
  - **红警立体复合爆炸与体积噪点烟雾**：新建 [tps_fx_sprite.gdshader](iron_tide/shaders/tps_fx_sprite.gdshader) 与 [tps_smoke_billboard.gdshader](iron_tide/shaders/tps_smoke_billboard.gdshader)，重构 [fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd) 为 5 档分级爆炸（原版 RA2 `TWLT050/070/100`/`EXPLOSML/MED`/`APOCEXP`/`S_CLSN30` 序列帧 + 瞬态 `OmniLight3D` 爆闪 + 重力飞溅火星 + 地面焦黑弹坑 + 建筑三段连锁殉爆），并将全部 `spawn_puff` 塑料 `SphereMesh` 球体替换为径向柔化噪点体积烟雾。
  - **原版红警 2 护甲×弹头克制全链路接线**：新建 [combat_rules.gd](iron_tide/scripts/chronicles_tps/combat_rules.gd)（`ChroniclesCombatRules`），在 [catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd) 与 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 全面接入 `SA`/`AP`/`HE`/`FlakWH`/`Electric`/`HollowPoint`/`ParasiteDog`/`MirageWH`/`CometWH`/`ChronoBeam` 对各护甲的真实克制倍率与索敌过滤（轻武器克步弱坦、穿甲/磁暴克重甲、防空克空弱坦、军犬对装甲与建筑免疫、狙击反步兵弱坦、光棱/手雷破城）。
  - **验证范围**：Godot 4.7.2 无头隔离存档（`CodexIronTideValidation_final_hybrid`）执行 `--import`（0 错误、stderr 0 字节），通过 [chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn) **13 / 13 项全通过（0 失败、stderr 0 字节）**，并在 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) 中取得 **209 / 210 通过（本次涉及的全部模型/骨骼/炮塔/贴纸/烟雾/血条/克制/后花园断言 100% 通过、0 着色器或脚本报错**，余 1 项为并行会话新增的 `Space` 跳跃测试落地判定差异）；有头实机窗口下的 RA3 真 3D 建筑/防御塔、RA2 2× 动态步兵、头顶血条与爆炸/烟雾观感待试玩确认。

- 修复「英雄列传」FPS/TPS 3D 体素载具与防御塔透视时**直接没外壳、内部穿模**的问题：
  - **彻底将 VXL 3D 载具移出透明渲染队列**：在 [tps_vxl_3d.gdshader](iron_tide/shaders/tps_vxl_3d.gdshader) 移除片段着色器中的 `ALPHA = ...` 赋值（此前即使 `alpha_fade == 1.0` 也会迫使 Godot 4 将犀牛/灰熊/幻影/光棱/IFV/防空履带车全部送入透明队列，导致车身内壁盖掉外壳、主角半透明脚环与护盾直接穿透钢甲），改为纯不透明双面深度写入（`render_mode cull_disabled, depth_draw_opaque`），阵亡渐隐改用 4×4 屏幕空间 Bayer 抖动 `discard`。
  - **为 3D 载具与防御塔补齐专用防穿模实体壳（Layer 8）并接入主角与越肩相机避让**：在 [vxl_3d_mesh.gd](iron_tide/scripts/chronicles_tps/vxl_3d_mesh.gd) 为全部 VXL 3D 载具按真实包围盒自动挂载随车身旋转的 `VxlSolidShell`（`collision_layer = 8`，阵亡时经 [enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd) 关闭），在 [player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd) 挂载 `TowerSolidShell`（`collision_layer = 8`）；在 [player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd) 将主角 `collision_mask` 与越肩 `SpringArm3D` `collision_mask` 扩展为 `1 | 8`、`margin` 调至 `0.36`、`camera.near = 0.08`，阻止主角或镜头钻入 3D 外壳内部被近裁面剖空；在 [ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd) 与 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 将犀牛坦克召唤前距拉大至 `5.2m` 并限制重型载具跟随时与主角保持 `>= 3.6m` 安全间距。
  - **验证范围**：Godot 4.7.2 无头隔离存档在 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) 中通过本次新增 **3 / 3 项防 3D 透视穿壳专项断言**（零着色器与脚本错误，全套 197/200 通过，其余 3 项及 `chronicles_fps_tower_placement_regression` 中 1 项为并行改动 `ra3_prop_library.gd` / `tower_placement_preview.gd` 未同步旧断言所致）；有头实机窗口下的犀牛坦克外壳完整度与近距绕行镜头观感待试玩确认。

- 为「英雄列传」FPS/TPS 模式打通 **《红警3：起义时刻》原生 3D 地图提取与运行时加载管线**，并将第一章《炉边的回音》全部三幕替换为三张不同官方战役 3D 实景地图：
  - **通用起义 3D 地图导入工具**：新建 [import_uprising_map.py](tools/ra3_mirage/import_uprising_map.py)（支持矩形战区切片 `--span-x`/`--span-y`），直接解析正版起义 `MapsCampaign.big` / `MapsMultiplayer.big` 双重 RefPack `.map`（`HeightMapData v6`、`BlendTileData v27`、`ObjectsList`、`GlobalWaterSettings`、`GlobalLighting`）、`Terrain.big` 地表漫反射/法线贴图及 `map.bin`/`StaticStream.big`/`WBData.big` 静态 3D 模型与道路贴图，一键打包三张官方战役 3D 实景（全员 0 缺件）：
    - 第一幕 [murmansk_outpost](iron_tide/assets/ra3/uprising_maps/murmansk_outpost/)（《摩尔曼斯克》`camp_ep01_s02_murmansk_white`，105×105 格 140m×140m 苏联极地前哨、16 层雪地/沥青地表+法线、130 段铁轨/公路/人行道、23 种原版 3D 哨塔/营房/木屋/铁丝网/探照灯共 160 实例 + 外围北冰洋冰海）；
    - 第二幕 [romania_valley](iron_tide/assets/ra3/uprising_maps/romania_valley/)（《罗马尼亚》`camp_ep01_s01_romania_stewart`，84×108 格 112m×144m 东欧古堡山地河谷、16 层地表+法线、53 段石板泥路、26 种原版 3D 古堡石墙/崖壁/林木/灯柱共 92 实例 + 东北连续可攀爬山坡与外围 ±7.5m 山峰）；
    - 第三幕 [vladivostok_harbor](iron_tide/assets/ra3/uprising_maps/vladivostok_harbor/)（《海参崴》`camp_ep01_j03_vladivostok_smith`，108×90 格 144m×120m 远东冻港桥头堡、16 层海参崴地表+法线、156 段苏联港口街道、26 种原版 3D 港口建筑/路灯/军需箱共 57 实例 + 外围冻海港湾）。
  - **1-DrawCall 多图层地形着色器与批量实例化加载器**：新建 [uprising_terrain.gdshader](iron_tide/shaders/uprising_terrain.gdshader)（2×2 邻格平滑双线性 16 层 4×4 图集混合 + `textureGrad` 防接缝渗色 + 法线凹凸）与 [uprising_map_loader.gd](iron_tide/scripts/chronicles_tps/uprising_map_loader.gd)（`ChroniclesUprisingMap`：平滑地形网格 + 极速 `HeightMapShape3D` 碰撞体 + 贴地合批道路 + `MultiMeshInstance3D` 批量 3D 建筑/围墙/探照灯与精准碰撞掩体 + O(1) `get_height_at(x, z)` 高度查询 + 玩法净空圈）。
  - **第一章全三幕实景替换与全员起伏地形贴地**：[level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd) 全部三幕正式切换为起义原版 3D 实景并接入 `_grounded()` 掩体/残骸/建筑/收集物自动贴地；[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 补齐 `ground_height_at(x, z)` 使敌方建筑、敌军出生、战地建塔、友军增援与跟进、医疗包及龙卫防空车全面支持起伏地形贴地。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过三幕专项 [uprising_map_regression.tscn](iron_tide/tests/uprising_map_regression.tscn) **34 / 34 项全通过（0 失败、stderr 为空）**，复测全流程 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) **210 / 210 项全通过（0 失败、退出码 0）**；有头实机三幕光影、东北山坡攀爬手感与 3D 建筑尺度待试玩确认。

- 完成战场主干热点性能优化第十九批（`O99–O104-clean`，尤复速度 4 基准节奏、开启 Auto W `--include-auto-w` 口径，不降画质、不降 15 Hz 物理目标、不缩单位规模）：
  - **7 项同源 0 差异优化同步合入**：
    - **O99**（[unit.gd](iron_tide/scripts/units/unit.gd)、[ai_wall_clearance.gd](iron_tide/scripts/units/ai_wall_clearance.gd)）：新增只读位掩码 `_SF_TARGET` 守卫 `_process_combat` / `_refresh_target` 顶部 11 个稀疏键；`AiWallClearance.update_ai` 内联非墙判断、前置 `has_move_order` 早退并将非强制攻击单位的 `probe` 冷却校验提前至 `_weapon_target_valid` 之前、`allowed()` 免空字典分配（317 AI 单位同进程 ABBA **−34.5%**，0 差异）。
    - **O100**（[unit.gd](iron_tide/scripts/units/unit.gd)、[progression_expansion.gd](iron_tide/scripts/units/progression_expansion.gd)、[unit_expansion_idle.gd](iron_tide/scripts/units/unit_expansion_idle.gd)、[expansion_visual.gd](iron_tide/scripts/units/expansion_visual.gd)）：新增 `_SF_PROG_TICK` 与 `_is_gen1_unit` 缓存，在 `Unit._physics_process` 外层门控跳过 51.2% 单位对 `ProgressionExpansion.tick` 的空跑调用（独立 **−73.5%**）；`UnitExpansionIdle.try_tick_with_state` 与 `ExpansionVisual` 内联 8/4/2 键常量数组 `has_all` 充要判定免 `state.keys()` 分配（独立 **−29.7%**；342 活单位全图 ABBA **−5.3%**，0 差异）。
    - **O101**（[unit.gd](iron_tide/scripts/units/unit.gd)、[infantry_idle.gd](iron_tide/scripts/units/infantry_idle.gd)）：新增 `_SF_AIR_LIFT` / `_SF_INF_IDLE` 位掩码短路 `is_air_target`（ABBA **−32.1%**）与 `InfantryIdle.tick`（ABBA **−15.8%**）；缓存 `_idle_walk_phase`、化简 `decorate_tick`（ABBA **−48.4%**）与 `_moving()` 平方距离判定。
    - **O103a–c / O104**（[battle.gd](iron_tide/scripts/world/battle.gd)、[combat_media_warmup.gd](iron_tide/scripts/world/combat_media_warmup.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[unit_status.gd](iron_tide/scripts/ui/unit_status.gd)）：`Battle._roster_serial` 门控 `CombatMediaWarmup.scan`（ABBA **−99.7%**）；`_harvester_members` 阵营矿车桶加速 `Building.unloading_miner`（18 矿场 ABBA **−56.2%**）；`Unit.buff_entries` 去重复 `_sync_special_flags` 与 `UnitStatus` 位掩码门控（318 单位 ABBA **−19.5%**）；`Battle.ai_living_count` 脏标记增量缓存并补全 `Unit`/`Building` 阵亡与换边失效钩子（60 物理步实时对拍 **−97.5%**，0 差异）。
  - **严格判退项（未合入）**：`O102a`（`FogOfWar._apply_live_masks` 复用 `Image.set_data`，ABBA `+0.1%`）与 `O102b`（`FogOfWar.SightBatch.rasterize` 16 格静态空间分块，30s 实局混战含子反升 `+17.7%`，已双向还原）。
  - **实测结果与待验证范围**：
    - 8 套官方无头回归（`fog_rules`、`fog_expiry_equivalence`、`fog_hold_equivalence`、`allied_abilities` 240/240、`passing_traffic`、`ai_wall_clearance` 104/104、`wall_fire` 68/68、`wall` 1424/1424）全部 `EXIT=0`，生产仓库带 Autoload 加载 `battle.tscn` `EXIT=0`。
    - 30s 开启 Auto W 满编（343 活单位 / 300 活建筑 / 5 AI）原生 1.5× 重采样对账较 `O98`（宿主机 `otherCPU 28.3% → 33.7%` 逆风下）：玩法 GDScript 自耗 `gp_self` **`76.715 → 65.353 ms/f`（−14.8%）**、`logic_mean` **`50.81 → 46.63 ms/step`（−8.2%）**、实际物理步 `263 → 296` 步（模拟 `52.56s → 59.12s`），`CombatMediaWarmup.actor` 调用 **−100%**、`Battle.ai_living_count` 含子 **−76.0%**、`ProgressionExpansion.tick` 调用 **−51.1%**、`Building.unloading_miner` 自耗 **−58.4%**、`AiWallClearance.update_ai` 含子 **−30.7%**、`Unit._sync_special_flags` 调用净降 **−3.5%**（零成本转移）。
    - Release 无头 Frame-Only 双档（高负载区 `otherCPU 39.0%–40.0%`，同区较 `O98` `42.6%–44.6%` 改善，不与低负载基线跨档硬比）：1.5× `14.26 FPS` / P95 `108.64 ms` / 慢帧(>33.33ms) `94.2%` / `400` 步（模拟 `79.97s`）；1.0× `18.04 FPS` / P95 `85.06 ms` / 慢帧(>16.67ms) `94.1%` / `443` 步（模拟 `59.13s`）。干净宿主环境与全画质有头 1× 60 FPS / 1.5× 30 FPS 正式验收待后续轮次持续收口后在征得同意时执行；详细记录见 [SESSION_2026-12-01_PERF_BATCH_O99_O104.md](iron_tide/docs/memory/SESSION_2026-12-01_PERF_BATCH_O99_O104.md)。

- 修复「英雄列传」3D 战斗碉堡（`sb_bunker`）沙袋上方铁丝网变成不透明黑底方块，及同类 RA3 3D 建筑/载具镂空贴图未启用 Alpha 裁切的问题：
  - **按白名单开启 `TRANSPARENCY_ALPHA_SCISSOR` 镂空裁切**：核实 [SBBunker.png](iron_tide/assets/ra3/chronicles_props/sb_bunker/SBBunker.png) 等漫反射贴图本身自带 Alpha 镂空通道（铁丝网背景透明像素 RGB 为深灰褐色），而 [ra3_prop_library.gd](iron_tide/scripts/chronicles_tps/ra3_prop_library.gd) 的 `_vehicle_material()` 未开启透明裁切导致被按不透明黑板渲染；现新增 `ALPHA_SCISSOR_TEXTURES` 白名单（阈值 `0.45`），为 `SBBunker.png`（战斗碉堡铁丝网）、`ABBarracks.png`（盟军兵营梯子/钢架/栏杆）、`ABBuilding_Metal.png`（盟军金属桁架）、`SBTechStructure.png`（苏联作战实验室支架/栏杆）、`Soviet_Treads.png` / `AUTreads.png`（履带齿缘）、`RUTeslaTank.png`（磁暴坦克齿轮边缘）及 `SUAntiNavyShipTech1.png` / `SUAntiAirVehicleTech1.png`（炮塔升级件栏杆/齿轮）启用 `TRANSPARENCY_ALPHA_SCISSOR`，同时严格保留以 Alpha 通道存储阵营色遮罩的 RA3 步兵贴图为 `TRANSPARENCY_DISABLED` 以防误裁躯体。
  - **验证范围**：Godot 4.7.2 无头隔离存档（`.validation/CodexIronTideValidation/bunker_alpha_fix`）通过更新后的 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)（**196 / 196 项通过，0 失败，退出码 0，材质与脚本 0 报错**，含新增的战斗碉堡双网格 Alpha Scissor、8 类同类镂空建筑/载具及 5 类步兵保持不透明的回归断言）；有头实机窗口下战斗碉堡铁丝网与同类建筑镂空观感待试玩确认。

- 修复「英雄列传」FPS/TPS 战地建造 **`[1]` 哨戒炮外观错配为盟军爱国者飞弹（`NASAM`）** 及相关放置同步问题：
  - **修正苏联防御塔原生资产映射与真 3D 一致性**：[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd) 将 `[1]` 哨戒炮 `SENTRY` 的 `art` / `turret_art` 由错配的盟军爱国者飞弹 `NASAM` / `NASAM_turret` 修正为红警 2 苏联哨戒炮 `NALASR` / `NALASR_turret`（同步确认 `[3]` 磁暴线圈为 `TESLA` 而非盟军光棱塔 `ATESLA`）；[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd) 与 [tower_placement_preview.gd](iron_tide/scripts/chronicles_tps/tower_placement_preview.gd) 落地实体与选点全息预览统一使用《红警 3》苏联哨戒机枪塔真 3D 模型 `sb_sentry`（`SBBASEDEFENSEGROUND_SKN`）。
  - **补齐 `ChroniclesPlayerDefense.setup()` 落点高度与初始朝向参数**：修复 [player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd) 3D 改版后遗漏第 3 参数 `initial_dir` 且将 `global_position.y` 强置为 `0.0` 的问题，确保 `stage.gd` 在平地与高地平台（如 `y = 1.7m`）放置哨戒炮/防空炮时正确保留高度与滚轮旋转朝向。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 [chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn)（**196 / 196 通过，0 失败**）与 [chronicles_fps_tower_placement_regression.tscn](iron_tide/tests/chronicles_fps_tower_placement_regression.tscn)（**13 / 13 通过，0 失败**）；有头实机重启进入关卡后的 3D 哨戒炮外观与摆放观感待试玩确认。

- 为「英雄列传」FPS/TPS 战地防御塔建造实装 **3D 选点放置预览与合法性校验系统**（按 `[1~3]` 不再盲目原地瞬生炮台，改为自由选点预览放置）：
  - **3D 全息预览虚影与射程/朝向可视**：新建 [tower_placement_preview.gd](iron_tide/scripts/chronicles_tps/tower_placement_preview.gd)（`ChroniclesTowerPlacementPreview`），优先复用真 3D 苏联防御塔模型（`sb_sentry`/`sb_flak`/`sb_tesla`）呈现全息半透明虚影（缺失时兜底原生 RA2 公告板并新增 [sprite_billboard.gd](iron_tide/scripts/chronicles_tps/sprite_billboard.gd) `set_tint()` 着色），同步渲染底座定位环、实际武器射程圆环与地面炮口朝向箭头，合法落点青绿脉冲、阻挡/非法落点猩红脉冲。
  - **准星射线选点、高地平台贴合与物理净空校验**：在 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 实装 `begin_tower_placement()`、`sample_tower_placement_point()`、`evaluate_tower_placement()`、`confirm_tower_placement()` 与 `cancel_tower_placement()`——按 `[1]` 哨戒炮 / `[2]` 防空炮 / `[3]` 磁暴线圈进入或热切换放置模式，准星射线实时投影到平地或西北高地/西坡哨台等水平平台顶面，并校验补给、数量上限、战场边界、坡度（`normal.y >= 0.96`）、部署距离（`2.0~22.0m`）、已有防御塔最小间距（`3.4m`）、电台/篝火/热汤箱/撤离点/敌方建筑净空、Layer 1 圆柱体掩体障碍物重叠以及底座 4 点防悬空支撑；在 [player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd) 保留落点真实 Y 高度与初始旋转朝向，使高地炮台稳稳贴合平台表面而不沉入 `y = 0`。
  - **无走火键鼠交互与 HUD 放置指引**：在 [player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd) 新增 `set_weapon_input_suppressed()` 与按键松开保护，放置模式下左键确认放置、滚轮旋转初始朝向、右键或 `Esc` 优先取消放置（不弹出暂停菜单且不扣补给），退出放置后等待松键防误开火或误开镜；在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 新增 `TowerPlacementBanner` 顶部/底栏状态提示、选中槽位 `▶` 高亮与建造定位圈准星。
  - **验证范围**：Godot 4.7.2 无头隔离存档（`.validation/CodexIronTideValidation/fps_tower_placement_v2`）通过新增专项 [chronicles_fps_tower_placement_regression.gd](iron_tide/tests/chronicles_fps_tower_placement_regression.gd)（**13 / 13 项通过，0 失败，stderr 0 字节**，覆盖 `[1~3]` 按键进入与热切换、真 3D 虚影与射程圈节点、HUD 横幅与武器输入抑制、沙袋/电台/斜坡/过近/超距/高地边缘悬空/叠放拦截、滚轮旋转、平地与 1.7m 西北高地精确贴合落位、准星射线+左键事件放置及 `Esc`/右键取消不暂停不扣费）；有头实机窗口下的 3D 全息虚影明暗、射程圈可读性与鼠标选点放置手感待试玩确认。

- 修复「英雄列传」FPS/TPS 模式建筑贴图多帧拉宽错位、步兵脚下纯黑锯齿块与 3D 血条反向视角变黑的问题：
  - **静态建筑 SHP 360° 锁帧防越界拉宽**：在 [sprite_billboard.gd](iron_tide/scripts/chronicles_tps/sprite_billboard.gd) 区分静态建筑 SHP（无 `.seq.json` 的 `GAPILE`/`GAWEAP`/`GAPILL`/`NASAM`/`NAFLAK`/`ATESLA`）与多朝向单位/炮塔——修复原先 `update_visual()` 把 0..7 相机相对朝向直接当帧号传入仅 6 帧的建筑 SHP，导致绕视角时满血建筑错切破损帧（帧 1/2）、纯蓝阴影线（帧 3..5），以及在朝向 6/7 越界触发 `RA2Art.src_rect()` 回退整张 6 帧横向图集、把 Quad 拉宽 6 倍变成两座破损兵营并排悬空错位的严重贴图错误；新增 `_max_valid_shp_frame()` 边界钳制与 `set_damage_ratio()`，并在 [enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd) 与 [player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd) 接入半血受损帧切换。
  - **剔除步兵 SHP 烘焙纯黑地面阴影并修正真实脚底贴地**：在 [tps_billboard_remap.gdshader](iron_tide/shaders/tps_billboard_remap.gdshader) 新增 `strip_pure_black`（仅对步兵 SHP 开启，保留建筑黑炮孔与 VXL 载具不变），丢弃步兵 SHP 中烘焙的 RA2 调色板索引 1 纯黑地面阴影像素（`RGB < 0.01`，消除角色脚下与飞行兵脚底大块纯黑锯齿，保留 `>= 12/255` 真实靴子与轮廓），并在 `TpsRa2Billboard._calibrate_metrics()` 中排除纯黑阴影重新标定身高与 `y = 0` 落地基准。
  - **修复 3D 血条 360° 视角被底板反遮成黑条**：在 [enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd)、[player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd)、[ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd) 与 [flak_support.gd](iron_tide/scripts/chronicles_tps/flak_support.gd) 移除血条填充的固定世界 `+Z` 偏移，改为同原点透明关闭深度写入并设定 `render_priority`（底板 `4`、填充 `5`），解决部分视角下满血建筑顶着纯黑空血条的问题。
  - **验证范围**：Godot 4.7.2 无头隔离存档（`.validation/CodexIronTideValidation/tps_tex_fix`）通过更新后的 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)（**182 / 182 项通过，0 失败，退出码 0**，含新增的 6 种建筑/防御塔 SHP 360° 帧锁与单帧宽校验、步兵 `strip_pure_black` 校验及敌方建筑血条层级校验）；有头实机窗口下的建筑贴图、角色脚底与血条观感待试玩确认。

- 全面优化重构「肉鸽（铁潮远征）」全套 UI 与全部弹窗（先产出 7 张高保真 SVG 预览归档于 [docs/design/expedition_ui/](iron_tide/docs/design/expedition_ui/)，并统一升级为「深海钢蓝 + 战地金 + 冰青色」冷战重工战术指挥台风格）：
  - **统一战术 UI 视觉库与自定义模态弹窗（彻底移除原生灰窗）**：新建 [ui_style.gd](iron_tide/scripts/expedition/ui_style.gd)（`ExpeditionUi`），统一色板、卡片、按钮、胶囊徽章、进度条及 `OptionButton`/`TabContainer`/`ItemList`/`FoldableContainer` 皮肤；封装全自定义深色暗幕模态弹窗 `ConfirmOverlay`（中文主/次按钮、顶金/警戒红边条、`Esc` 关闭）与 `ModalOverlay`，彻底替换远征出征替换、遣散、补带信物、启用禁用天赋、战场撤离及永久研究等全部 Godot 原生灰色 `ConfirmationDialog` / `AcceptDialog`。
  - **远征筹备、营地路线、军需商店、军团编成与战后结算全面重构**：在 [screen.gd](iron_tide/scripts/expedition/screen.gd)、[roster_box.gd](iron_tide/scripts/expedition/roster_box.gd)、[shop_card.gd](iron_tide/scripts/expedition/shop_card.gd) 与 [trait_card.gd](iron_tide/scripts/expedition/trait_card.gd) 升级顶栏命令面板、营地周目/30 关进度态势栏、分段 5 页签与全分辨率递归响应式网格；筹备页改为分段阵营切换、4 列信物筹码、去小数点整数费用（`900.0 点` → `900 点`）、胶囊羁绊、定制 `− / 数量 / +` 步进条与 4000 部署点进度决策栏；战区路线卡结构化呈现地图/KPI/主线/支线与线索并**完整保留且视觉升级绿色可动全息敌援模型预览（`Research.GreenModel`）**；军需商店收拢后勤操作台并默认折叠长段规则说明（`? 商店规则`）使首屏直见货架、移除冗余「可购买」文本；军团与天赋接入胶囊筛选、攻防双进度条与美化拖放编成板；战后奖励/事件与藏品战报新增多轮步进指示、顶部品级辉光条、分色成本徽章与卡片化陈列。
  - **永久研究、支线百科与战场远征 HUD 同步统一**：在 [research.gd](iron_tide/scripts/expedition/research.gd) 将永久研究改为自定义模态窗 + 5 分支科技轨道卡片（含等级进度条与已研究/可研/锁定三态），并升级 `intel_panel` 全息雷达匣外观；在 [field_guide.gd](iron_tide/scripts/expedition/field_guide.gd) 统一支线百科切页、目录与卷宗卡片主题；在 [runtime.gd](iron_tide/scripts/expedition/runtime.gd) 美化战场内远征 HUD 分级按钮与紧凑面板（保持 `<= 220px`）并替换撤离弹窗为警戒红 `ConfirmOverlay`。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测通过 [expedition_pool_research.gd](iron_tide/tests/expedition_pool_research.gd)（**241/241，0 失败**，含新研究模态窗与绿色可动 `GreenModel`）、[expedition_roster_ui_regression.gd](iron_tide/tests/expedition_roster_ui_regression.gd)（**192/192，0 失败**）、[expedition_compact_hud_regression.gd](iron_tide/tests/expedition_compact_hud_regression.gd)（**31/31，0 失败**），以及 [expedition_layout_regression.gd](iron_tide/tests/expedition_layout_regression.gd) 全 7 档分辨率（`800×600`～`3840×2160`）布局/商店/羁绊/滚动/确认弹窗断言 **0 失败**（59,884/59,996 通过，仅余 2 处既有硬编码计数基线差异）；有头实机窗口排版与交互观感待试玩确认。

- 修复所有控制、心灵控制与占领行为（尤里新兵/尤里复制人 `YURI`、尤里改 `YURIPR`、精神控制车 `MIND`、心灵控制塔 `YAPSYT`、心灵控制器超武 `YAPPET`、百合子精神魅惑 `YURIKO`、工程师占领、民房驻军、奴隶矿工解放、运输车乘员与部署收割机炮台 `R3REAPERTURRET`）切换阵营后阵营色（房色）不对的问题：
  - **按当前所属阵营而非对象原始制式解析房色**：在 [battle.gd](iron_tide/scripts/world/battle.gd) 新增 `house_faction(owner_side)` 并在 `spawn_unit` 挂载战斗世界后立即刷新非己方单位房色；在 [unit.gd](iron_tide/scripts/units/unit.gd)（`_house_owner_faction()` + `refresh_house_color()` + 阵营色激光改用 `_col`）与 [building.gd](iron_tide/scripts/buildings/building.gd) 改为统一按当前所属方的 `house_faction(side)` 解析房色，彻底解决 1v1 遭遇战/肉鸽远征/战区指挥/单位测试场/普通战役等无显式 `houses` 配色列表的对局中，敌方心控或占领异阵营单位与建筑时仍按目标自身 `faction` 走撞色避让导致变错色（如尤里紫控盟军灰熊变红或变蓝、控中立建筑变灰）的问题；在 [house_color.gd](iron_tide/scripts/core/house_color.gd) 为 `side == "neutral"` 统一返回中立灰，避免撤出民房等回中立时误走敌方避让色。
  - **全控制源房色继承、解控复原与多子阵营战役/增援涂装对齐**：在 [house_color.gd](iron_tide/scripts/core/house_color.gd) 新增 `paint_identity()` 与 `_resolved_control_paint()`，在 [allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd)、[yuri_support.gd](iron_tide/scripts/world/yuri_support.gd)、[yuriko.gd](iron_tide/scripts/units/yuriko.gd)、[civilian_orders.gd](iron_tide/scripts/units/civilian_orders.gd) 与 [slave_mining.gd](iron_tide/scripts/world/slave_mining.gd) 全控制/占领入口将控制者 `source` 传入 `change_side()`，记录纯视觉 `special.control_paint`（不污染原图任务/分翼触发字段）并同步清理被顶替的旧控制者状态与运输车乘员涂装——修复《时空转移》尤里心控苏军误变盟军蓝、《时光倒流》尤里心控玩家新造单位误变红或控 `Soviet2House` 残留深红、《智力游戏》三尤里分房紫阶与盟/苏双色混串、《首脑游戏》左右分翼紫阶错用主房紫、以及多方对局中亮白远征增援被他方心控后卡白或增援尤里心控不跟白的问题；解控后清空 `control_paint` 精准恢复原阵营色。
  - **3D 模型、部署炮台与存读档同步**：在 [ra3_expansion_model.gd](iron_tide/scripts/units/ra3_expansion_model.gd) 的 `sync_pose()` 与 [unit.gd](iron_tide/scripts/units/unit.gd) 补齐全部 RA3 3D 模型房色即时刷新；在 [building.gd](iron_tide/scripts/buildings/building.gd) 与 [ra3_reaper_emplacement.gd](iron_tide/scripts/buildings/ra3_reaper_emplacement.gd) 同步刷新 `R3REAPERTURRET` 内部 `ReaperMount` 阵营与房色；在 [battle_snapshot.gd](iron_tide/scripts/save/battle_snapshot.gd) 读档恢复 `special` 与控制关系后统一为全部单位与建筑执行 `refresh_house_color()`（旧档无 `control_paint` 时自动按存活控制者回推）。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [mind_control_color_regression.gd](iron_tide/tests/mind_control_color_regression.gd)（**54/54 通过，0 失败，退出码 0**，覆盖 1v1 无 `houses` 蓝/红玩家色、单位测试场、多方遭遇战与亮白增援、全部心控/心灵支配/百合子魅惑/占领/驻军/乘员/部署收割机/解控/存读档及四关多子阵营尤复战役），并复测 [yr_campaigns_house_colors.gd](iron_tide/tests/yr_campaigns_house_colors.gd)（**29/29**）、[yr_mind_control_link.gd](iron_tide/tests/yr_mind_control_link.gd)（**18/18**）、[mind_control_audio_regression.gd](iron_tide/tests/mind_control_audio_regression.gd)（**34/34**）与 [allied_abilities_regression.gd](iron_tide/tests/allied_abilities_regression.gd)（**240/240**）共 **375/375 项全通过**；有头实机窗口下各单位/3D 模型被心控变色观感待试玩确认。

- 为驻防基地「单位养成」新增**尤里阵营（16 个可建造单位 + 盖特机炮 `YAGGUN`）**，并接入**肉鸽「铁潮远征」遭遇尤里解锁门禁**：
  - **持久化解锁状态、老档兼容与逻辑门禁**：在 [meta_progress.gd](iron_tide/scripts/autoload/meta_progress.gd) 新增持久化字段 `yuri_refit_unlocked` 及 `is_yuri_refit_unlocked()` / `entity_refit_unlocked()` / `unlock_yuri_refit()`，在单位属性改造（`can_buy_unit_upgrade`）、技能装配（`set_unit_skill`）与天赋槽/天赋解锁（`buy_talent_slot`、`set_unit_talent`、[talent_unlock.gd](iron_tide/scripts/rules/talent_unlock.gd)）全路径拦截未解锁的尤里实体，老存档若已在联络员档案/通讯记录中营救过尤里联络员（玛尔塔/卡洛/伊莱亚斯）则自动兼容解锁；在 [auto_skill_loadout.gd](iron_tide/scripts/rules/auto_skill_loadout.gd) 新增 `refit_factions()`，同步按已解锁阵营过滤单位与防御建筑（一并修复未解锁尤里前盖特机炮 `YAGGUN` 漏入防御建筑改造名单的问题）；在 [unit_skill_layout.gd](iron_tide/scripts/units/unit_skill_layout.gd) 补齐尤里工程师 `YENGINEER` 的固有 Q 技能 `allied_engineer` 映射。
  - **肉鸽远征遭遇尤里自动解锁与提示**：在 [runtime.gd](iron_tide/scripts/expedition/runtime.gd) 进战时检测单线/多线对手或参战阵营是否包含尤里，在 [field_operations.gd](iron_tide/scripts/expedition/field_operations.gd) 救援尤里阵营联络员时触发解锁，满足其一即立即永久写入 `MetaProgress` 并弹出局内提示（普通非尤里关卡的混合空降波次不会误解锁）；在 [run.gd](iron_tide/scripts/expedition/run.gd) 与 [insights.gd](iron_tide/scripts/expedition/insights.gd) 补齐断档补发、老远征档恢复以及战报高亮记录「驻防基地 · 单位养成已解锁『尤里阵营』」。
  - **单位养成动态筛选、锁态提示与 GM 调试入口**：在 [meta_screen.gd](iron_tide/scripts/screens/meta_screen.gd) 接入 `_sync_unit_factions()` 与带锁图标的 `YuriRefitLockHint` 提示条——未解锁时筛选栏仅显示全部/盟军/苏联并明确提示须在铁潮远征中遭遇尤里解锁；解锁后实时隐藏提示条、筛选栏自动开放「尤里阵营」，完整列出全 16 个可建造尤里单位（`INIT`、`YENGINEER`、`BRUTE`、`VIRUS`、`YURI`、`YURIPR`、`LTNK`、`YTNK`、`SMIN`、`PCV`、`MIND`、`TELE`、`CAOS`、`DISK`、`YHVR`、`BSUB`）与盖特机炮 `YAGGUN`，支持动态模型预览、定制火力/装甲升级、W/被动技能装配与一键自动装配并在新开扩展对局中真实生效；在 [gm.gd](iron_tide/scripts/autoload/gm.gd) 与 [gm_console.gd](iron_tide/scripts/admin/gm_console.gd) 补充「解锁单位养成尤里阵营」调试按钮。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [yuri_refit_unlock_regression.gd](iron_tide/tests/yuri_refit_unlock_regression.gd)（**91/91 通过，0 失败，退出码 0，stderr 为空**，覆盖未解锁门禁与零扣费、非尤里第 1 关不解锁、第 3 关遇尤里对手立即解锁与持久化/战报、营救玛尔塔联络员解锁、老档自动迁移、GM 解锁、全部 17 项尤里条目 UI 渲染与 `YENGINEER` 固有 Q 显示、狂风坦克属性升级+技能及盖特机炮防御卡在扩展对战中实机生效），并复测 [expedition_yuri_opponent_regression.gd](iron_tide/tests/expedition_yuri_opponent_regression.gd)（**79/79**）、[refit_skin_regression.gd](iron_tide/tests/refit_skin_regression.gd)（**148/148**）、[progression_bookmarks_regression.gd](iron_tide/tests/progression_bookmarks_regression.gd)（**16/16**）全部通过；有头实机窗口下的锁态提示条与尤里单位养成列表排版观感待试玩确认。

- 全面重构升级「英雄列传」TPS/FPS 第一章《炉边的回音》战斗内容、多路线开放地形、全兵种弹道特效、现代 FPS 技能与战地建塔增援系统：
  - **多兵种与装甲集群 + 敌军血量厚度重构 + 专业防空配置**：在 [catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd) 与 [ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd) 全面抬高敌军合理血量梯度告别脆皮秒融（`E1` 140、`SNIPE` 145、`JUMPJET` 175、`GGI` 260、`GHOST` 280、`GHOST_BOSS` 1,650），新增 5 种原版红警 2 敌军单位——**超时空军团兵 `CLEG`** 与带独立旋转炮塔的 VXL 装甲载具 **多功能步兵车 `FV`（420 HP）、灰熊坦克 `MTNK`（680 HP）、幻影坦克 `MGTK`（520 HP）、光棱坦克 `SREF`（480 HP）**；开局 3 名核心战友升级为含专业 **防空步兵 `FLAKT`** 的混编小队（优先索敌高空火箭飞行兵并享 ×1.85 对空加成，普通动员兵对空衰减），真正凸显防空兵配置价值。
  - **全兵种真实飞行弹道与精准原版攻击特效**：重构 [fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd)，彻底消除“只有主角有弹道、攻击特效对不上”问题——全战场所有敌我单位、防御塔、载具开火均带枪口焰光球与对口可见弹道：步枪/机枪/空中弹幕均生成**真实高速飞行发光曳光弹丸 + 长尾迹**（苏红橙 vs 盟天蓝分色），并分门别类实装 **防空高射炮黑烟空爆团 + 橙火破片（`flak`）、磁暴多段锯齿高压闪电（`tesla`）、光棱双层折射激光束（`prism`）、幻影高温热能束（`mirage`）、狙击手紫白穿透弹道（`sniper`）、超时空扭曲光环（`chrono`）、坦克炽热穿甲炮弹（`cannon`）、带烟迹火箭弹（`rocket`）与抛物线手雷（`grenade`）**，同步修正 `SNIPE`/`GHOST` 等原版攻击与阵亡音效。
  - **现代 FPS 主角机动与战术技能**：在 [player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd) 新增 **`[Shift]` 战术冲刺与耐力系统**（11.2 m/s 疾跑 + FOV 平滑拉宽至 78° + 奔跑镜头律动）、**`[Ctrl]` 战术滑铲**（15.5 m/s 低姿突进并享 40% 减伤）、**`[G]` 破片高爆手雷**（6.5m 范围爆炸，对敌方建筑享 ×1.6 破甲高伤）与 **`[X]` 战地肾上腺素超载**（6 秒内射速 +40%、移速 +20%、换弹 +45% 并瞬填弹鼓），同时完整保留 `[Q/C]` 金鳞战垒、`[F]` 锅盖近战、`[Space]` 无敌翻滚与 `[H]` 随身热汤。
  - **战地建造防御塔 & 呼叫防空/磁暴/重坦增援**：新建 [player_defense.gd](iron_tide/scripts/chronicles_tps/player_defense.gd) 并在 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 与 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 实装局内战地补给（击杀、拆兵营、波次与电台持续产出，不扣局外货币）与底部 `[1~7]` 快捷建造栏：**`[1]` 哨戒炮（`NASAM`）、`[2]` 苏联防空炮（`NAFLAK`）、`[3]` 磁暴线圈（`ATESLA`）** 与 **`[4]` 动员兵、`[5]` 防空步兵（`FLAKT`）、`[6]` 磁暴步兵（`SHK`）、`[7]` 犀牛坦克（`HTNK`）**，防御塔与友军均可吸引敌火并携带各自原版武器弹道与雷达标识。
  - **告别一本道：多路线开放战场 + 多波次子批次 + 敌方前沿兵营/战车场/机枪碉堡**：新建 [enemy_structure.gd](iron_tide/scripts/chronicles_tps/enemy_structure.gd) 并重构 [level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)——① 第一幕扩建至 `92m×92m` 多路雪夜要塞（新增西北可登高俯射坡道高地、东北侧翼战壕与东西迂回道路），扩充至 **5 波含延时子批次增援** 并部署 **2 座盟军前进兵营（`GAPILE` 持续刷兵）+ 2 座盟军机枪碉堡（`GAPILL`）**；② 第二幕彻底拓宽为 `76m×100m` **三路开放河谷**（中路战备主公路 + 西侧林坡战壕 + 东侧冰河侧翼 + 3 条横向穿插联络道），扩充至 **4 处遭遇战** 并部署盟军兵营、机枪碉堡与北端前进战车场（`GAWEAP`）；③ 第三幕扩充至 **3 波** 装甲空军总攻（含南岸敌方兵营与战车场 + 1,650 HP 海豹队长 Boss）。玩家步枪、手雷、防塔与友军均可摧毁敌方兵营切断增援并缴获大量战地补给。
  - **验证范围**：Godot 4.7.2 无头隔离存档（`.validation/CodexIronTideValidation/fps_ch1_upgrade_v1`）执行 `--import` 与更新后的 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd) 全量闭环回归，取得 **179 / 179 项通过、0 失败、import 与测试 stderr 均为 0 字节**（覆盖全部 20 种兵种/载具/防御塔/兵营 RA2 资产、开局防空兵混编、多路地形与 76m 宽三路河谷、滑铲 40% 减伤/肾上腺素瞬填/手雷 ×1.6 破甲拆兵营、1~7 键战地建塔与招兵、全武器弹道特效计数、一幕 5 波/二幕 4 遭遇/三幕 3 波与 1,650 HP Boss、经济首通与 3D 后花园既有全部用例）；有头实机窗口下的现代 FPS 冲刺/滑铲手感、满屏交错弹道视效与 5 波建塔节奏平衡待试玩确认。

## v0.36 · 2026-11-30

- 将单机 SLG 模式 **「战区指挥」改为永久解锁开放**（不再默认锁定或依赖后台 GM 开关）：
  - **主菜单与全局入口开放**：在 [gm.gd](iron_tide/scripts/autoload/gm.gd) 将 `unlock_warzone_slg` 默认置为 `true` 且 `is_warzone_slg_unlocked()` 恒返回 `true`；在 [hud_main_menu.gd](iron_tide/scripts/screens/hud_main_menu.gd) 移除主菜单「战区指挥」卡片的 `LockBadge` 挂锁角标、封锁遮罩与禁用态，默认直接亮起翠绿高亮、地图水印与悬停流光，点击即入战区大地图；在 [gm_console.gd](iron_tide/scripts/admin/gm_console.gd) 与 [admin.gd](iron_tide/scripts/admin/admin.gd) 将原门禁勾选框更新为「已永久开放」状态并始终启用快捷进入按钮（保留战区资源辅助与清档工具）。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 [main_menu_ui_regression.gd](iron_tide/tests/main_menu_ui_regression.gd)（**58/58**）、[gm_console_layout_regression.gd](iron_tide/tests/gm_console_layout_regression.gd)（**38/38**）、[warzone_slg_regression.gd](iron_tide/tests/warzone_slg_regression.gd)（**166/166**）与 [warzone_v4_grand_war_regression.gd](iron_tide/tests/warzone_v4_grand_war_regression.gd)（**62/62**）共 **324/324 项全通过、0 失败、0 报错**；有头实机主菜单卡片观感待试玩确认。

- 将「战区指挥」单机 SLG 调整为 **科技建筑全局覆盖 + 战车工厂 / 兵营 / 造船厂具备各自建造范围**（新增造船厂与盟/苏 6 种海军主力战舰、干船坞/岸轰改装及水道 RTS 自动投影）：
  - **科技建筑全局覆盖全战区**：在 [world_map.gd](iron_tide/scripts/warzone/world_map.gd)、[rules.gd](iron_tide/scripts/warzone/rules.gd) 与 [manager.gd](iron_tide/scripts/warzone/manager.gd) 将科技类建筑（空指部/雷达 `radar`、作战实验室 `tech_lab`、间谍卫星/复制中心 `spy_clone`）升级为全局覆盖——全战区任意己方完好节点建成 1 座，即可全局解锁中/高阶兵种、全部已发现特殊蓝图、高阶防御塔（光棱塔/裂缝/磁暴线圈/法国巨炮/心灵探测器）、雷达电子战火控引导与苏军复制中心步兵 75 折，不再要求每推进 3 跳重造科技楼（雷达/间谍卫星驱散局部黑雾的物理视野仍围绕建造节点生效）。
  - **战车工厂 / 前线兵营 / 造船厂具备独立建造范围**：基地建筑目录由 12 类扩充至 **13 类**（新增第 13 类生产建筑「造船厂」`shipyard`：盟军 `GAYARD` / 苏军 `NAYARD`，不随 MCV 打包移动），招募目录新增盟军 `DEST`（驱逐舰）/ `AEGIS`（宙斯盾巡洋舰）/ `CARRIER`（航空母舰）与苏军 `SUB`（台风级潜艇）/ `HYD`（海蝎）/ `DRED`（无畏级战舰）共 6 种海军主力舰船；车厂、兵营与船厂各自拥有默认 **2 跳** 建造范围（经「军工与基地」科技树可升至 3→4 跳，船厂装配局外改装「远洋联合干船坞」可再 +1 跳至 5 跳），超出对应建造范围严格拦截（海军舰船须位于造船厂建造范围内，MCV 不替代造船厂）。
  - **军工改造局扩容、水道 RTS 自动投影与大地图覆盖网可视化**：在 [armory.gd](iron_tide/scripts/warzone/armory.gd) 补齐造船厂 2 选 1 改装（`sy_drydock` 远洋联合干船坞 / `sy_bombard` 舰炮岸轰火力支援，全 13 类建筑 26 项改装）与 6 种海军舰船前线/中坚/后排定位及专属改造特技（全 34 种单位）；在 [manager.gd](iron_tide/scripts/warzone/manager.gd)、[battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd) 与 [defense_editor_runtime.gd](iron_tide/scripts/warzone/defense_editor_runtime.gd) 接入船厂与海军舰船参战时自动切入水道图 `river_delta` 并将船厂与舰队真实部署入水域、战后精确回写损毁；在 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 与 [screen.gd](iron_tide/scripts/warzone/screen.gd) 重构覆盖网顶部图例条（区分全局科技状态与车厂/兵营/船厂/MCV 局部建造范围），大地图重叠生产范围合并标注（如 `车·兵·船 1/2跳`），招募/建厂/布防/科技树弹窗全面同步全局科技与三厂建造范围状态。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过全部 **12 套战区专项回归共 581/581 项全绿、0 失败、0 报错**（`warzone_slg_regression` **169/169**、`warzone_mcv_wf_rules_regression` **67/67**、`warzone_v4_grand_war_regression` **62/62**、`warzone_tech_buildings_defense_regression` **54/54**、`warzone_tech_march_recruit_regression` **52/52**、`warzone_mine_refinery_regression` **44/44**、`warzone_defense_map_placement_regression` **30/30**、`warzone_scroll_bookmarks_regression` **23/23**、`warzone_enemy_army_only_regression` **21/21**、`warzone_enemy_marks_regression` **20/20**、`warzone_no_ap_alert_regression` **20/20**、`warzone_drag_and_dock_anim_regression` **19/19**）；有头实机窗口下的覆盖网顶部图例排版、造船厂与舰队水道交战观感待试玩确认。

- 为「战区指挥」战略科技树、军工改造局等滚动面板补齐**滚动条（bar）位置记忆与分页书签持久化**：
  - **全量滚动位置记忆与不回顶刷新**：在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 接入项目通用 UI 书签 [progression_bookmarks.gd](iron_tide/scripts/ui/progression_bookmarks.gd)（持久化至 `user://progression_bookmarks.cfg`，纯 UI 偏好不改动玩家存档或局外货币），并在 `_rebuild()` 清空旧节点前、滚动条变化及 `_exit_tree()` / 关闭窗口时实时捕获并落盘滚动偏移——在「战区战略科技树」4 大分支与「军工改造局」3 大分页（学说 / 12 类建筑改装 / 28 种单位改造）中向下滚动后点击研究/解锁/启停改造触发界面刷新时，滚动条稳定保持在原位置不再弹回顶部；各分支与分页各自独立记忆滚动偏移，切换页签、关闭重开弹窗或退出重进战区界面后均可准确恢复上次所在分支与滚动位置（非法旧值安全回退默认分支）。同时为基地征兵（`main`/`special` 分页）、基地建设、战区情报流抽屉、未耗尽 AP 确认窗以及底部指挥坞军团/单位横向滚动条接入同款位置记忆。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_scroll_bookmarks_regression.gd](iron_tide/tests/warzone_scroll_bookmarks_regression.gd)（**23/23 通过，0 失败，退出码 0**，覆盖科技树实战/行军分支滚动、点击研究刷新不回顶、多分支独立偏移切换、关闭重开与销毁重建磁盘持久化、军工改造局 28 单位/12 建筑页解锁刷新不回顶与持久化、非法分页安全回退及零进度污染），并复测 [progression_bookmarks_regression.gd](iron_tide/tests/progression_bookmarks_regression.gd)（**16/16 通过，0 失败**）与 [warzone_v4_grand_war_regression.gd](iron_tide/tests/warzone_v4_grand_war_regression.gd)（**62/62 通过，0 失败**）；有头实机窗口下的鼠标滚轮滚动手感与切页视觉过渡待试玩确认。

- 全面排查并清理全项目界面文案中多余的「免费」标注（战区指挥开局选单 / 军工改造局 / 战略指令 / 科技与建筑说明、百合子换装与日记、外观涂装解锁提示、肉鸽远征事件选项与一键购买打折按钮）：
  - **战区指挥 SLG**：清理 [screen.gd](iron_tide/scripts/warzone/screen.gd) 中开局战略学说标题与 3 个学说按钮、军工改造局 3 个页签（学说切换、12 类建筑路线装配/卸下、28 种单位改造启用/停用）以及左侧战略指令条（仅耗战略能量时不再拼接 `免费` 或 `+ 免费`，改为只显示实际消耗的 `⚡`）全部 10 处多余「免费」字样；同步清理 [tech_tree.gd](iron_tide/scripts/warzone/tech_tree.gd) 与 [armory.gd](iron_tide/scripts/warzone/armory.gd) 中维修厂自动修复与双倍克隆仓说明里的多余「免费」。
  - **百合子手记 / 换装、涂装工坊与肉鸽远征**：将 [yuriko_school.gd](iron_tide/scripts/units/yuriko_school.gd) `outfit_label()` 已解锁衣装状态由 `免费` 统一为 `已解锁`（消除试衣间与召唤换装下拉框中的 `（免费）`）；移除 [yuriko_school.gd](iron_tide/scripts/screens/yuriko_school.gd) 已解锁日记的多余 `· 免费阅读` 后缀；清理 [paint_screen.gd](iron_tide/scripts/screens/paint_screen.gd) 胜场/奖励涂装的 `免费解锁` 为 `解锁`；将 [screen.gd](iron_tide/scripts/expedition/screen.gd) 战后事件无消耗按钮由 `选择 · 免费` 简化为 `选择`、一键购买打折按钮 0 件时不再显示 `· 免费`（有免单时显示 `首购免单`），并将 [market.gd](iron_tide/scripts/expedition/market.gd) `免费增援` 调整为 `直接增援`。（保留原本为付费操作的限时/限次免单额度说明，如每日免费单抽、每日首次免费刷新礼物价格、远征商店首次免费刷新/战地教范/战地支援免费补员，以及原版复制中心/宣传车设定文案。）
  - **验证范围**：Godot 4.7.2 无头隔离存档通过更新后的 [warzone_v4_grand_war_regression.gd](iron_tide/tests/warzone_v4_grand_war_regression.gd)（**62/62 通过，0 失败**，新增战区开局选单、主界面与战略指令条及军工改造局 3 页签全节点零「免费」文本扫描断言）、[yuriko_school_regression.gd](iron_tide/tests/yuriko_school_regression.gd)（**1,441/1,441 通过，0 失败**）、[paint_bookmarks_regression.gd](iron_tide/tests/paint_bookmarks_regression.gd)（**12/12 通过，0 失败**）、[night_skin_purchase_regression.gd](iron_tide/tests/night_skin_purchase_regression.gd)（**86/86 通过，0 失败**）及 [expedition_special_training.gd](iron_tide/tests/expedition_special_training.gd)（**0 失败**）；有头实机窗口排版观感待试玩确认。

- 将「战区指挥」单机 SLG 全面升级为 **V4 40 分钟史诗大兵团版本**（50~60 单位大军团联合会战 + 敌方大本营/前线军营 4 级分层与前线/中坚/后排立体纵深 + 超时空转移等 6 大战略指令与 Buff + 战局外「军工改造局」3 学说 / 12 建筑 2 选 1 / 28 单位专属改造）：
  - **40 分钟快节奏大兵团与联合参战**：在 [world_map.gd](iron_tide/scripts/warzone/world_map.gd)、[rules.gd](iron_tide/scripts/warzone/rules.gd) 与 [manager.gd](iron_tide/scripts/warzone/manager.gd) 将单局压缩提速至 36 回合上限、起手军费提升至 `$2,100`、单军团编制扩至 `24`（科技满编 `30`）、总运力基数扩至 `32`（配领地税/铁路/采矿全面提速与轻度维护下调），并新增基地 **×1 / ×3 / ×5 批量征兵** 与战前 **相邻/同点友军联合协同参战**（轻松凑出 **50~60 单位**同场进入 RTS 实战并按 `warzone_legion_id` 分军团精确回写）。
  - **敌方大本营、前线军营与前线/中坚/后排立体纵深**：升级 `Rules.enemy_battle_mode()` 与 [battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd) 为 4 级敌方据点体系——野外/未来公司/防守/撤离仍保持 `army_only`；敌方枢纽/兵站/机场/雷达站投影为 **敌方前线军营（`camp`：前线防塔 + 中军兵营波次增援 + 后排电厂，拔除兵营即可断援）**；敌方重装要塞投影为 **敌方副大本营（`forward_base`：前线防塔网 + 中军兵营/战车工厂 + 后排副建造厂与双电厂）**；`east_hq` 为三层纵深总司令部大本营（`hq`）。我方与敌方所有参战单位均按 `front`（前线抗线）/ `mid`（中坚突击）/ `rear`（后排远程）三层立体排阵，大地图标牌同步标注 `敌军营 / 副大本营 / 总司令部 / ⚡EMP`。
  - **超时空转移等 6 大战略指令与战场 Buff**：新增战略能量与冷却机制及地图左侧「战略指令快捷栏」，完整实装 **超时空转移**（无视距离与断桥跃迁至任意已探索点，遇敌触发「超时空突袭」前锋小队直接切入敌方后排侧翼且全军移速+25%/火力+20%）、**铁幕护盾**（大地图战损 -35%，RTS 前排开局 15 秒无敌护盾 + 生命+25%）、**空降伞兵**（直投前线 +3 编队并附空降突击 Buff）、**战地超频**（立即 +2 AP 与跨格 +1 / RTS 加速加攻）、**间谍断电**（窃取 `+$450` 并使敌方防塔低电瘫痪 25 秒、军营/车厂本场停产）与 **轨道轰炸**（削弱敌军 35%~52% 耐久，改装后可直接夷平敌前线军营）。
  - **战局外「军工改造局」（全建筑 & 全单位专属设计）**：新增 [armory.gd](iron_tide/scripts/warzone/armory.gd) 并接入 [meta_progress.gd](iron_tide/scripts/autoload/meta_progress.gd) 持久化与 [screen.gd](iron_tide/scripts/warzone/screen.gd) 顶栏/开局入口，提供 **3 套可随时切换的开局战略学说**（钢铁洪流 / 闪电超时空 / 重工超武）、**全部 12 类基地建筑专属 2 选 1 改装**（24 项战略与 RTS 联动方案：如兵营人海半运力、车厂批量折扣/出厂复合装甲、防塔四塔联锁/远程自动炮击、工业厂 8% 国库利息、实验室每 3 回合自动破译蓝图、复制中心 35% 双倍克隆等）与 **全部 28 种兵种专属改造特技**（如 V3/自爆卡车战前削塔、谭雅/鲍里斯破营掠夺、光棱/基洛夫攻城强化、飞行兵视野 +1 跳、超时空兵免军费跃迁、未来坦克全军光环等）。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_v4_grand_war_regression.gd](iron_tide/tests/warzone_v4_grand_war_regression.gd)（**57/57 通过，0 失败，退出码 0，stderr 为空**，覆盖 3 学说/24 建筑改造/28 单位改造持久化、闪电学说开局超时空、×5 批量出兵、48~50+ 单位双军团联合进 RTS 三层立体布阵与分军团回写、敌方前线军营波次增援、敌方副大本营 8 建筑、间谍 EMP 断电停产、超时空前锋切敌后排、铁幕无敌护盾、轨道轰炸夷平军营及全套新 UI 挂载），并全量复测既有 10 套战区回归测试全部通过（`warzone_slg_regression` **168/168**、`warzone_mcv_wf_rules_regression` **61/61**、`warzone_tech_march_recruit_regression` **52/52**、`warzone_tech_buildings_defense_regression` **45/45**、`warzone_mine_refinery_regression` **44/44**、`warzone_defense_map_placement_regression` **30/30**、`warzone_enemy_army_only_regression` **21/21**、`warzone_enemy_marks_regression` **20/20**、`warzone_no_ap_alert_regression` **20/20**、`warzone_drag_and_dock_anim_regression` **19/19**，总计 **11 套 537/537 全绿**）；有头实机窗口下的 50~60 单位大兵团混战手感、军工改造局排版与 40 分钟长局经济节奏待试玩确认。

- 将百合子默认外观改为**动漫脸（手记头型与 2D 动漫立绘）**，并将**原版头型**改为无提示隐藏暗线解锁（未解锁前完全隐身、解锁后全链路红点提醒）：
  - **默认动漫脸（3D 模型 + 全界面 2D 头像）**：在 [yuriko_school.gd](iron_tide/scripts/units/yuriko_school.gd)、[yuriko.gd](iron_tide/scripts/units/yuriko.gd)、[yuriko_bar.gd](iron_tide/scripts/ui/yuriko_bar.gd)、[yuriko_command.gd](iron_tide/scripts/ui/yuriko_command.gd)、[unit_icon.gd](iron_tide/scripts/ui/unit_icon.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd)、[field_guide.gd](iron_tide/scripts/expedition/field_guide.gd) 与 [cg_collection.gd](iron_tide/scripts/screens/cg_collection.gd) 将百合子 3D 默认头型切换为独立动漫脸 `YurikoUnitHead`（不再需要好感 20 级与第五章解锁），并新增 `Psi.portrait_texture()` 统一将战场选定栏、召唤面板、试衣间卡片、驻防图标、支线百科与 CG 收藏头像默认切为手记动漫立绘（`story_portraits.png` / 婚纱立绘）；婚纱 CG 与婚纱衣装亦不再受旧头型门槛阻挡。
  - **原版头型默认完全隐身 + 无提示隐藏暗线《城崎残响》**：在 [yuriko_school.gd](iron_tide/scripts/screens/yuriko_school.gd) 隐藏未解锁前的「头部外观」切页、「原版头型」卡片、原版头像 icon 及一切解锁提示文案（GM 一键解锁剧情、高好感或旧档残留偏好均不可绕过）；在 [yuriko_school.gd](iron_tide/scripts/units/yuriko_school.gd)、[yuriko.gd](iron_tide/scripts/units/yuriko.gd)、[battle_music_director.gd](iron_tide/scripts/world/battle_music_director.gd) 与 [battle.gd](iron_tide/scripts/world/battle.gd) 实装全程零提示的隐藏暗线——穿着「实验服 · I」在真实非 GM 胜利对局中累计达成三项《起义时刻》原版实验体名场面（单场亲手击杀 ≥ 20、用 Q 灵能爆发击杀敌军且同场施放任意主动灵能、亲手摧毁敌方非民用/非围墙建筑且当场未阵亡），并读完第一章《门从这边开》后静默解锁原版头型（不顶替当前默认的动漫脸，玩家可在试衣间自由切换且婚纱仍固定搭配动漫脸）。
  - **全链路解锁红点提示**：在 [yuriko_unread.gd](iron_tide/scripts/units/yuriko_unread.gd)、[yuriko_school.gd](iron_tide/scripts/screens/yuriko_school.gd) 与 [cg_collection.gd](iron_tide/scripts/screens/cg_collection.gd) 接入 `classic_head_unread` 红点链路——暗线解锁原版头型后，主菜单「百合子手记」、驻防基地「百合子」、CG 收藏「百合子手记」、手记内「试衣间」导航页、试衣间内新出现的「头部外观」切页及「原版头型」卡片逐级亮起红点提示（悬停注明「已解锁原版头型 / 新解锁 · 原版头型」），打开「头部外观」首次查看后自动清除未读标记。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过更新后的 [yuriko_school_regression.gd](iron_tide/tests/yuriko_school_regression.gd)（**1,441/1,441 通过，0 失败，退出码 0**，覆盖默认动漫脸 3D+2D 与百科/单位图标、未解锁前零「头部外观」/零「原版头型」/零原版图标与提示、GM 强制胜利与残留字段拦截、暗线胜利累计+第一章解锁、主菜单/基地/CG 收藏/试衣间/头部外观/卡片全链路红点亮起与查看后熄灭、原版头型装备持久化/技能演示/婚纱强制动漫脸切换）、[yuriko_bonds_regression.gd](iron_tide/tests/yuriko_bonds_regression.gd)（**522/522 通过，0 失败**）、[main_menu_ui_regression.gd](iron_tide/tests/main_menu_ui_regression.gd)（**58/58 通过，0 失败**）及 [cg_collection.gd](iron_tide/tests/cg_collection.gd)（**27/27 + 73/73 通过，0 失败**）；有头实机窗口下的动漫脸头像裁切比例、试衣间头部外观卡片排版与红点视觉观感待试玩确认。

- 为「肉鸽远征」新增 **未来科技公司（FutureTech）10 周目碎片暗线剧情《白幕协议》**（4 位原创露脸 NPC + 10 份跨周目加密残片 + 1–3 周目稀疏伏笔 + 第 10 周目终极真相揭露）：
  - **4 位露脸说怪话的未来科技暗线 NPC 与冷白雷达播报**：制作 4 张 `256×256` 写实头像（[ft_auditor.png](iron_tide/assets/ui/ft_auditor.png) 外派后勤核查员「亨德里克 · 范德梅尔」、[ft_clerk.png](iron_tide/assets/ui/ft_clerk.png) 09 号后勤终端接线员「克拉拉 · 诺伊曼」、[ft_observer.png](iron_tide/assets/ui/ft_observer.png) 气象测绘顾问「尤利安 · 科斯特博士」、[ft_director.png](iron_tide/assets/ui/ft_director.png) 阿姆斯特丹董事代表「鲁珀特 · 范·霍文」），在 [minimap.gd](iron_tide/scripts/ui/minimap.gd) 与 [field_radio.gd](iron_tide/scripts/ui/field_radio.gd) 接入冷银白扫描框与多角色同段实时切脸播报，在战中开场插播、接触白频信标与稀疏偶发闪现时直接露脸说出反常台词。
  - **严格 10 周目收齐与 1–3 周目极稀疏节奏**：在 [expedition_futuretech_story.json](iron_tide/data/expedition_futuretech_story.json) 与 [futuretech_story.gd](iron_tide/scripts/expedition/futuretech_story.gd) 定义 10 份碎片残片 `ft_01..ft_10` 及其周目/关卡门槛——**1–3 周目非常稀疏**（第 1 周目第 10 关起仅开放第 1 块且全轮仅 1 处偶发闪现、第 2 周目无新残片仅 2 处稀疏闪现、第 3 周目第 8 关起开放第 2 块，前 3 周目合计上限 `2/10`），第 4–9 周目裂痕逐步加密（累计上限依次 `3/4/5/6/8/9`），**须抵达第 10 周目** 方可截获第 10 块残片《白幕协议 · 零号密钥》并解锁终极真相《白幕协议：铁潮沙盒》（串起亮白色三阵营混编增援 `#f4f8ff`、30 关西格玛时序重置塔、营地军需终端与 13 位联络人跨周目记忆残影的完整真相）。
  - **全链路接入战场、存档、营地与支线百科**：在 [field_operations.gd](iron_tide/scripts/expedition/field_operations.gd) 与 [runtime.gd](iron_tide/scripts/expedition/runtime.gd) 接入银白色「白频信号」战场中继器绘制、小地图菱形标、远征面板定位按钮及检查点存读档恢复；在 [meta_progress.gd](iron_tide/scripts/autoload/meta_progress.gd)、[run.gd](iron_tide/scripts/expedition/run.gd)、[insights.gd](iron_tide/scripts/expedition/insights.gd) 与 [gain_journal.gd](iron_tide/scripts/expedition/gain_journal.gd) 接入仅胜利结算、原子持久化 `futuretech_archive` 与失败重投；在 [screen.gd](iron_tide/scripts/expedition/screen.gd) 接入路线卡白频线索预告、营地未读残片破译卡与 10/10 终极真相四方证词展示卡（兼容营地 `ready` 与第 30 关 `complete` 结算页）；在 [field_guide.gd](iron_tide/scripts/expedition/field_guide.gd) 新增第 4 分页（`加密频段` / `暗线档案 · X/10` / `未来科技 · 真相`，完整保留原有 0–2 分页），集齐真相后自动揭晓 4 位 NPC 真实身份并永久归档终极卷宗。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [expedition_futuretech_story_regression.gd](iron_tide/tests/expedition_futuretech_story_regression.gd)（**112/112 通过，0 失败，退出码 0，stderr 0 字节**，覆盖 4 张 256×256 头像加载、1–10 周目上限曲线 `[1,1,2,3,4,5,6,8,9,10]` 与 1–3 周目稀疏度、第 10 份多角色雷达切脸、实机战场信标生成/开场露脸/检查点读档/地面单位接触截获/战败不入库/胜利落盘与重试交付、营地破译卡与 10/10 终极真相卡交互及支线百科第 4 分页）、复测 `expedition_cycle_mail_regression`、`expedition_field_operations_regression`、`expedition_insights_regression` 全通过（0 失败，stderr 0 字节）及 `launch_game.ps1 -PrepareOnly`（**6/6 + 4/4 全通过，零报错**）；有头实机窗口下的冷白雷达露脸观感、银白信标辨识度与营地/百科阅读排版待试玩确认。

- 优化「战区指挥」SLG 生产与建造范围规则——**MCV 范围内均可建厂/布防/建矿场/造兵、MCV 可直接造军队、战车工厂与兵营范围内均可招募、全链路一键点击科技树升级生产范围**：
  - **MCV 范围内就行 & MCV 也可以造军队**：在 [rules.gd](iron_tide/scripts/warzone/rules.gd) 统一 `mcv_range()` 与 `mcv_coverage_check()`（默认 1 跳，科技树可升级至 2→3 跳），并在 [manager.gd](iron_tide/scripts/warzone/manager.gd) 放开 `can_build_facility()` 使其在 MCV 覆盖范围内的任意己方安全连通节点皆可直接建造全部 12 类遭遇战设施（不再强制要求 MCV 压在目标节点正上方，且设施留守原地不随 MCV 打包移动）；同时为总指挥部与已展开 MCV（及其覆盖范围内）开放野战征兵与组建新军团能力，即使周围尚未建成兵营或战车工厂也可直接招募基础步兵与载具（高阶单位仍受雷达/作战实验室辐射跳数约束）。
  - **战车工厂 / 兵营也是范围内就可以招募**：更新 `Rules.node_can_recruit_hub()` 与 `unit_production_coverage_check()`，将处于战车工厂（默认 2 跳，科技树 2→3→4 跳）、前线兵营（默认 2 跳，科技树 2→3→4 跳）或 MCV（默认 1 跳，科技树 1→2→3 跳）覆盖范围内的任意己方安全连通节点纳入直接招募点（无需本节点必须有基地或工厂；超出全部覆盖区的深前线军团仍保持从最近覆盖点出厂增援纵队行军并 0 AP 合编）。
  - **多入口点击科技树升级生产范围与 MCV 造兵 UI**：在 [screen.gd](iron_tide/scripts/warzone/screen.gd)、[tech_tree.gd](iron_tide/scripts/warzone/tech_tree.gd) 与 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 为底部 MCV 指挥坞新增「招募军队」与「科技树升级范围」按钮，节点悬浮快捷栏按覆盖范围自动显示「基地建设」「招募军队 (车厂/兵营/MCV)」与超范围「科技树升级范围」快捷入口，招募浮窗底部补齐一键组建新军团并标示 `MCV野战`/`车厂`/`兵营` 覆盖来源，科技树弹窗顶部实时展示当前 MCV 与车厂/兵营跳数并高亮 `[生产范围+1跳·战略点]` 节点，3D 科技覆盖网标签同步更新为 `MCV范围`。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过更新后的 [warzone_mcv_wf_rules_regression.gd](iron_tide/tests/warzone_mcv_wf_rules_regression.gd)（**61/61 通过，0 失败**）、[warzone_tech_march_recruit_regression.gd](iron_tide/tests/warzone_tech_march_recruit_regression.gd)（**52/52 通过，0 失败**）以及复测 [warzone_defense_map_placement_regression.gd](iron_tide/tests/warzone_defense_map_placement_regression.gd)（**30/30 通过**）、[warzone_no_ap_alert_regression.gd](iron_tide/tests/warzone_no_ap_alert_regression.gd)（**20/20 通过**）、[warzone_drag_and_dock_anim_regression.gd](iron_tide/tests/warzone_drag_and_dock_anim_regression.gd)（**19/19 通过**）；有头实机窗口下的底部 MCV 指挥坞排布与节点快捷栏观感待试玩确认。

- 将战场右侧边栏的竖直电量条移至建造单位区左侧，对齐《红色警戒2：尤里的复仇》原版侧栏布局：
  - **侧栏布局与悬停提示**：在 [hud.gd](iron_tide/scripts/ui/hud.gd) 将竖直电量条 `power_bar` 从上方战术地图（小地图）左侧移入下方指令甲板（`prod_panel`）页签分割线以下区域的左侧边缘（宽 `12px`，贯穿整个建造单位区域高度），与建造单位卡片区及收起态选中部队条并排，同时让上方战术地图恢复完整对称宽度；启用 `power_bar` 悬停提示，鼠标移至电量条可直接查看 `耗电 / 供电` 与余量／低电状态。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [power_bar_sidebar_regression.gd](iron_tide/tests/power_bar_sidebar_regression.gd)（**246/246 通过，0 失败，stderr 为空**，覆盖 `RA2`（美国）与扩展模式（苏俄）及 `1280×720` / `1600×900` / `1920×1080` / `2560×1440` 四分辨率下的挂载位置、建造栏高度对齐、全部建造卡片与文案无挤压重叠、小地图左右对称、收起态与选中条无重叠、悬停提示与高低电切换）及 [hud_faction_skin_regression.gd](iron_tide/tests/hud_faction_skin_regression.gd)（**18/18 通过，0 失败，stderr 为空**）；有头实机窗口下的电量条视觉比例与低电闪框观感待试玩确认。

- 修复盖特坦克（`YTNK`）炮塔不会转动及炮管旋转姿态失效的问题（同步修复狂风坦克 `LTNK` 炮口与坦克碉堡 `NATBNK` 内驻车炮塔朝向）：
  - **根因与修复**：`RA2Art._load()` 对所有 VXL 素材都会显式写入 `"count": 0`，而 VXL 炮塔帧数由 `facings`（32）与 `poses`（`YTNK_turret` 为 2，`LTNK_tur` 等单姿态炮塔为 1）决定；[hollywood_turret_pose.gd](iron_tide/scripts/units/hollywood_turret_pose.gd) 的 `frame()` 此前误用 `maxi(1, int(unit._ra2_tur.get("count", facings)))` 取到键已存在的 `0` 而退化为 `count = 1`，导致返回帧号恒为 `0`，盖特坦克炮塔、影子、双管旋转与炮口及狂风坦克炮口、坦克碉堡驻车炮塔全部锁死在第 0 帧。现已改为当 `count <= 0` 时按 `facings * poses`（空炮塔兜底返回 `0`）计算总帧数，恢复 32 朝向自由旋转与 2 姿态炮管旋转动画。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [ytnk_turret_rotation_regression.gd](iron_tide/tests/ytnk_turret_rotation_regression.gd)（**89/89 通过，0 失败，退出码 0，stderr 为空**，覆盖 `RA2` 与 `iron_tide` 双规则下盖特坦克 32×2 全 64 帧/源矩形/炮口、静止车体仅转炮塔、未对准不开火反例、对准后开火并切入第二炮管姿态正例、狂风坦克 32 朝向炮口、坦克碉堡驻守盖特转动炮塔及存读档朝向保留）、复测 [hollywood_unit_states.gd](iron_tide/tests/hollywood_unit_states.gd) 中原失败的 `YTNK`/`LTNK` 全方向炮口断言均转绿，以及 [yuri_skirmish.gd](iron_tide/tests/yuri_skirmish.gd) 全通过；有头实机窗口下的炮塔转动与双管旋转动效观感待试玩确认。

- 清理「英雄列传」大厅、3D 后花园、TPS 战斗与主菜单/战区/驻防基地/百合子召唤面板中所有冗余的「（免费）」与「免费」操作说明：
  - **界面文案收口**：移除 [garden_screen.gd](iron_tide/scripts/chronicles_tps/garden_screen.gd)（14 处：领收益、小厨房/篝火/坦克坪/全览机位、打招呼、换行为、暂离/入驻、特写观察、暂不购买等）、[garden_canvas.gd](iron_tide/scripts/chronicles_tps/garden_canvas.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd)（11 处：进入后花园、展开档案/键位、出击、入驻/撤出等）、[hud.gd](iron_tide/scripts/chronicles_tps/hud.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)（抢修电台、篝火灌满热汤提示）、[hud_main_menu.gd](iron_tide/scripts/screens/hud_main_menu.gd)（顶栏「一键领取」胶囊及挂机提示）、[defense_editor_runtime.gd](iron_tide/scripts/warzone/defense_editor_runtime.gd)、[meta_screen.gd](iron_tide/scripts/screens/meta_screen.gd) 与 [yuriko_command.gd](iron_tide/scripts/ui/yuriko_command.gd) 中全部多余的「（免费）」/「免费」标注（保留原本存在付费价格的每日单抽与肉鸽免费刷新/补员/强化等机制说明）。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)（**165/165 通过**，新增列传大厅与 3D 后花园全节点零「免费」文本扫描断言）与 [main_menu_ui_regression.gd](iron_tide/tests/main_menu_ui_regression.gd)（**58/58 通过**），0 失败、退出码 0、stderr 为空；有头实机窗口排版观感待试玩确认。

- 将「英雄列传」射击模式（TPS/FPS）升级为 **高难度通关自动解锁并领取低难度首通奖励**，并将炉火第一章《炉边的回音》扩充为 **约 5 分钟三幕三张独立 3D 地图的移动推进与切图剧情战役**：
  - **高难度通关自动解锁低难度**：在 [catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd) 与 [progress.gd](iron_tide/scripts/chronicles_tps/progress.gd) 新增 `difficulties_up_to()`、`compute_multi_difficulty_rewards()` 与 `pending_first_clear_difficulties()`——通关更高难度时自动一并解锁所有更低难度并一次性补发尚未领取的低难度首通奖励（新档直通最高难度「绝境」直接解锁三档并一次性领取合计 **`+10,680 军需券 / +356 战略核心`**；已通标准后直通绝境精准补发精锐+绝境 `+8,280 / +276`，绝不重复发已领难度；复刷低难度 0 货币）；大厅 [hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd) 与结算浮窗 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 实时预览并明示连带解锁低难度与合计奖励。
  - **三幕三张独立 3D 地图动态切图 + 随行战友推进 + 路障爆破 + 海豹队长 Boss 战**：在 [level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd)、[ally_soldier.gd](iron_tide/scripts/chronicles_tps/ally_soldier.gd)、[enemy_actor.gd](iron_tide/scripts/chronicles_tps/enemy_actor.gd)、[fx_pool.gd](iron_tide/scripts/chronicles_tps/fx_pool.gd) 与 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 实装三幕无缝切图闭环（评级时间基准同步放宽至 `≤390s` 满分以匹配 5 分钟体量）：① **第一幕《雪夜前哨电台》**（敲饭盒接通总站、击退三波围攻后北口发光撤离光柱点亮，跑至光柱按 `[E]` 触发黑屏剧情字幕转场切图）；② **第二幕《冰封补给谷》**（全新 `36m×96m` 纵深暴风雪峡谷公路，3 名战友自动随炉火沿路跟进掩护，推进依次触发 3 处伏击并首秀原版 8 方向精灵 **盟军狙击手 `SNIPE`** 与 **海豹突击队 `GHOST`**，清剿检查站后按 `[E]` 炸毁北端盟军路障并经渡口光柱二次切图）；③ **第三幕《冻河渡口桥头堡》**（全新破晓微光河岸码头基地，接入起义 3D 冰港船坞/龙门吊/重工车库及待命接应的己方天启/磁暴坦克，守卫渡口信号台迎战两波合围及压轴 **Boss「海豹先遣队长」（`GHOST_BOSS`）**，顶部自动亮起 Boss 血条，三幕各分布 1 件列传物件合计 3/3）。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过更新后的 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)（**163/163 通过，0 失败，退出码 0，stderr 为空**，覆盖新档直通绝境 `10680/356`、已通标准后直通绝境精准补发精锐+绝境 `8280/276` 且同步解锁精锐、被解锁低难度复刷 `0` 货币、三幕三张 3D 地图两次黑屏转场切图、随行战友跟进、3 处公路伏击、路障爆破、三幕各拾 1 件共 3/3 收集及第三幕海豹队长 Boss 血条与凯旋结算）；有头实机窗口下的三幕 5 分钟游玩节奏、峡谷光影与 Boss 战手感待试玩确认。

- 为「战区指挥」SLG 矿区节点新增**MCV 附近直接建造矿场额外加矿**玩法（与 MCV 建造/布防覆盖范围统一，并同步接入 3D 沙盘、RTS 真实投影与战损回写）：
  - **MCV 附近矿区建矿场与五维收益叠加**：在 [world_map.gd](iron_tide/scripts/warzone/world_map.gd)、[rules.gd](iron_tide/scripts/warzone/rules.gd)、[manager.gd](iron_tide/scripts/warzone/manager.gd) 与 [tech_tree.gd](iron_tide/scripts/warzone/tech_tree.gd) 新增 `MINE_REFINERY_COST = 320`（受科技树建筑造价折扣影响）、`MINE_REFINERY_MAX = 2`、`MINE_REFINERY_INCOME = 180`（荒野矿脉额外 `+$40` 即 `+$220/回`）以及 `mcv_mine_coverage_check()` / `can_build_mine_refinery()` / `build_mine_refinery()` / `node_mine_refineries()` / `node_mine_refinery_income()`；己方占领、补给连通且位于**总指挥部或已展开 MCV 基地附近（默认 1 跳内，科技树「远程生产中继 I」「前沿基地集群」可扩展至 2~3 跳，无需 MCV 必须踩在矿区正上方）**的富矿区（`mine`）或荒野矿脉（`wild_mine`）均可直接建造最多 2 座矿区矿场每回合稳定额外加矿（超出范围或附近仅有未展开 MCV 时精确拦截提示，断供停产、失守清零；若该矿区同时建有精炼器/工业厂再享 `+30%` 加成，并与基地采矿车收益叠加，MCV 打包离开后已建矿场留在原地继续产矿）；顶栏财政提示与回合结算战报同步区分展示基地采矿车与矿区矿场明细。
  - **大地图操作入口、3D 模型与 RTS 真实投影/战损回写**：在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 节点悬浮快捷栏为己方矿区新增带货币图标、名称与数量的 `建矿场 (x/2 · +$180/回) · 资金 320` 按钮（满建切为「矿场已满」，超距/未展开 MCV 自动置灰并给出明确指引），并在矿区基地建设弹窗底部同步提供矿区矿场建造行；在 [map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd) 与 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 为已建矿场的矿区立起真实盟/苏精炼厂 3D 模型、金色矿脉光环与节点标牌 `矿场x/2(+$Y)`（处于 MCV 附近覆盖内未建时提示 `可建矿场`）；在 [battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd)、[defense_editor_runtime.gd](iron_tide/scripts/warzone/defense_editor_runtime.gd) 与 [manager.gd](iron_tide/scripts/warzone/manager.gd) 打通 RTS 防守战与实景布防编辑器矿场真实投影（绝不白送免费矿车）及战后按存活数精准回写损毁。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_mine_refinery_regression.gd](iron_tide/tests/warzone_mine_refinery_regression.gd)（**44/44 通过，0 失败，退出码 0，stderr 为空**，覆盖非矿区/敌占拦截、距总指挥部 1 跳的灰岩矿区点击 UI 建 1~2 座矿场扣费与 `+$180/+$360` 加矿及满建切换、远端荒野矿脉超距拦截、附近未展开 MCV 拦截提醒、在荒野矿脉相邻 1 跳展开 MCV 即允许建矿场与 `+$220/回`、与 MCV 采矿车及精炼器 `+30%` 叠加与打包保留、回合真实入账、实景布防编辑器 2 座矿场参照投影及 RTS 防守战 2 座真实投影/0 白送矿车/被毁 1 座精准回写大地图）、复测 [warzone_defense_map_placement_regression.gd](iron_tide/tests/warzone_defense_map_placement_regression.gd)（**30/30 通过，stderr 为空**）及 `launch_game.ps1 -PrepareOnly`（**6/6 + 4/4 全通过，零报错**）；有头实机窗口下的矿区 3D 矿场观感、标牌排版与长局经济节奏待试玩确认。

- 将战场默认 1 倍速由《红色警戒2：尤里的复仇》速度 3 档（每现实秒 20 规则刻）调整回速度 4 档（每现实秒 30 规则刻，`BattleClock.NORMAL_TICKS_PER_SECOND = 30.0`，`NORMAL_SCALE = 2.0`），玩家可选倍速（×1 / ×1.25 / ×1.5 / ×2 / ×3）仍在此基础上相乘；存储基准（15 规则刻/秒）、物理步目标频率（15 Hz、单渲染帧最多 1 步）、单位零售移速档案、生产倍率、导弹积分、伞兵下落、超武规则与存档格式均不变。正常供电单设施下，发电厂约 4.2 秒、战车工厂约 10.5 秒、动员兵约 0.53 秒、美国大兵约 1.05 秒；10 格直行美国大兵/动员兵约 8.33 秒（`66.0 px/s`）、谭雅平地约 6.94 秒（`79.2 px/s`）、灰熊约 3.10 秒（`177.7 px/s`）。已通过 Godot 4.7.2 无头隔离回归 7 套共 **1,569 项**检查（移速 284、倍速设置 22、导弹装填与飞行 60、伞兵 32、超武伤害 287、闪电风暴 265、自然墙钟实测 619，均 0 失败、主进程退出码 0、stderr 0 字节；注：`lightning_storm_regression` 末项子进程冷读日志存在与本次时钟无关的既有预加载报错）；有头实机手感与速度 4 基准下的全画质双档性能复测待后续确认。

- 为「战区指挥」SLG 补齐「未耗尽 AP」常驻呼吸提醒与点击结束回合防误点确认：
  - **四档全覆盖右下角提醒**：在 [manager.gd](iron_tide/scripts/warzone/manager.gd) 扩展 `ready_actor_breakdown()` 返回未耗尽 AP 单位明细与剩余总 AP 点数（`total_ap` / `actors`）；在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 为右下角悬浮提醒条新增 `has_unspent_ap` 档位——只要本回合仍有任意军团或机动 MCV 未耗尽 AP，右下角即常驻翡翠绿呼吸外发光提示（`● 尚有 N 支未耗尽 AP（余 X 点）· 点此/Tab`），右下角按钮同步展示剩余单位数与剩余 AP 点数，左下「下一可动 (Tab)」按钮同步柔和呼吸高亮，点击悬浮条一键切至下一未耗尽 AP 部队；当本队耗尽 AP、仅剩机动 MCV 或全军无 AP 时自动无缝升级至对应强度的橙金/金白脉冲闪烁。
  - **未耗尽 AP 点击「结束回合」防误点确认弹窗**：在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 新增 `_request_end_turn()` 与 `_build_unspent_ap_confirm_modal()`——尚有未耗尽 AP 单位时点击「结束回合」不再静默跳过回合，而是弹出 `UnspentApConfirmModal` 逐条列出全部未耗尽 AP 的军团与机动 MCV（含驻地与剩余 `ap/max_ap`）及每行「定位操作」快捷按钮，底部提供「定位下一可动 (Tab)」「仍要结束回合」与 `Esc` 取消；全军 AP 均耗尽时点击仍直接零弹窗推进回合。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过更新后的专项 [warzone_no_ap_alert_regression.gd](iron_tide/tests/warzone_no_ap_alert_regression.gd)（**20/20 通过，0 失败，退出码 0，stderr 为空**，覆盖开局未耗尽 AP 常驻翡翠绿提醒与总 AP 展示、点击结束回合弹出防误点确认窗、弹窗内定位下一可动关闭并切部队、当前军团无 AP 切橙金提醒与报错急促快闪、切回可动单位恢复绿色提醒、仅剩 MCV 呼吸闪烁、已展开基地排除计数与全军无 AP 直接推进，以及新回合再确认仍要结束回合推进）与 `launch_game.ps1 -PrepareOnly`（**6/6 + 4/4 全通过，零报错**）；有头实机窗口下的绿色呼吸亮度与确认弹窗排版待试玩确认。

- 将「英雄列传」射击模式（TPS/FPS）的货币结算规则调整为 **每个难度仅发放首次通关奖励**（取消局内波次发奖、重复通关刷取与失败保底货币）：
  - **三档难度独立首通记录与旧档兼容**：在 [catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd) 新增 `difficulty_first_clear_reward()` 作为大厅预览与战后结算的单一事实源，炉火第一章《炉边的回音》各难度首通奖励按 ×1.0 / ×1.45 / ×2.0 精确配置为 **标准 `+2,400 军需券 / +80 战略核心`**、**精锐 `+3,480 军需券 / +116 战略核心`**、**绝境 `+4,800 军需券 / +160 战略核心`**；`compute_rewards()` 改为仅当「本难度首次通关」时发奖，同一难度复刷或战败均返回 `0`；在 [progress.gd](iron_tide/scripts/chronicles_tps/progress.gd) 新增 `cleared_difficulties()` 与 `is_difficulty_cleared()` 按难度独立持久化已首通列表（兼容旧存档：仅有 `cleared: true` 且无 `cleared_difficulties` 时自动折算为标准难度已首通，精锐/绝境仍可正常领取首通奖励）。
  - **取消波次发币并同步大厅与结算提示**：在 [stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 保留每波击退的战地整备补给（炉火回血 +40%、电台抢修 +25%、备弹补满、随身热汤 +1、得分 +300）并彻底移除每波即时货币发放，战后改按难度首通状态结算；在 [hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd) 难度选择按钮明确标识「首通未领 / 已首通✓」、新增 `首通难度 X / 3` 进度与当前难度首通奖励明示行（含资源图标与数量）；在 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 结算浮窗清晰区分「本难度首通领奖」「该难度首通已领取（重复通关无货币，仍更新评级/战绩/收集）」与「未通关无货币奖励」三种状态；同步补回 [meta_progress.gd](iron_tide/scripts/autoload/meta_progress.gd) 中后花园每小时产出与通关离线挂机上限 `+2h` 的联动并入。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过更新后的 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)（**145/145 通过，0 失败，退出码 0，stderr 为空**，覆盖三档首通梯度 `2400/80`、`3480/116`、`4800/160`、局内第 1/2 波零发币保整备、标准/精锐/绝境独立首通发奖、同难度复刷零发币、战败零发币、旧档迁移兼容、大厅 UI 首通标签及后花园挂机联动）与复检 [main_menu_ui_regression.gd](iron_tide/tests/main_menu_ui_regression.gd)（**58/58 通过，0 失败，stderr 为空**）；有头实机窗口下的大厅首通奖励条与结算浮窗视觉排版待试玩确认。

- 修复 3D「后花园」界面按钮中文全部丢失的问题：
  - **根因与修复**：[garden_screen.gd](iron_tide/scripts/chronicles_tps/garden_screen.gd) 的 `_make_pill_btn()` 此前设置了 `b.clip_text = true`，Godot 4 下开启 `clip_text` 会使按钮最小尺寸计算忽略文字宽度，导致顶栏（「← 主菜单」「英雄列传」「领收益（免费）」「收起面板」）、左上视角栏（4 个快捷机位按钮）与右侧抽屉「规则」按钮在横向容器中全部坍缩为 `20px` 宽空框，按钮中文被完全裁掉，底部 5 场景栏最长项在 `1280×720` 下也被裁掉 `1px`。现已移除该 `b.clip_text = true`，并在 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd) 补齐 `_find_clipped_buttons()` 全按钮文本宽度零裁切与顶/底/视角栏防溢出回归断言。
  - **验证范围**：Godot 4.7.2 无头隔离存档实测 `1280×720` 与 `1600×900` 双分辨率下后花园全部 15/15 按钮恢复正常宽度（`55–294px`，`CLIPPED=false`）、中文完整容纳且顶栏/视角栏/底栏/右侧抽屉零溢出零重叠，[chronicles_tps_regression.tscn](iron_tide/tests/chronicles_tps_regression.tscn) 中全部后花园防裁字与防溢出断言均通过（另 2 项既有 `MetaProgress` 挂机速率断言属工作区并行改动未涉及）；有头实机窗口观感待试玩确认。

- 为「战区指挥」单机 SLG 的 RTS 战场全员敌方单位与目标建筑接入**战役同款红色菱形标记**（世界画面与小地图实时同步）：
  - **复用战役原生标记渲染与战争迷雾顶层**：在 [battle.gd](iron_tide/scripts/world/battle.gd) 将战区模式（`WarzoneRules.active()`）纳入 `CampaignObjectiveCanvas`（`CanvasLayer` `layer=1`，位于世界与战争迷雾之上、HUD 之下，每帧实时重绘跟随移动单位），并在 [campaign_objective_marks.gd](iron_tide/scripts/ui/campaign_objective_marks.gd) 放行战区模式、新增 `warzone_enemies(world)`——为战场上每一个存活且未装载的敌方单位标上战役同款深底 `Color.TOMATO` 红色菱形 + 中心圆点（标题 `消灭<单位名>`，进入视野精确锚定头顶、迷雾外仅示位不破雾），同时为要塞防塔、电厂及总司令部等存活敌方建筑标上同款红标（标题 `摧毁<建筑名>`，核心总司令部注明 `（总司令部）`），遵循原版 `<= 3` 常显文字 / 多敌时鼠标靠近 `32px` 浮现黑底标题胶囊的防遮挡规则，击杀或摧毁后即时消退。
  - **小地图无重影同步**：[minimap.gd](iron_tide/scripts/ui/minimap.gd) 自动通过 `CampaignMarks.marks(battle, true)` 同步绘制全部敌方红色菱形与悬停明细，并在 [battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd) 移除 `minimap_markers()` 中旧的单点敌军/要塞/总司令部红标避免双层重影（完整保留撤离战绿色「战术撤离区」与防守战蓝色「我方前线指挥所」标记）；非战区普通遭遇战保持隔离不变。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_enemy_marks_regression.gd](iron_tide/tests/warzone_enemy_marks_regression.gd)（**20/20 通过，0 失败，退出码 0，stderr 0 字节**，覆盖纯野战 5 敌 1:1 标记与移动投影同步/击杀消退/结战清空、重装要塞 3 建筑 + 7 守军全标、敌方总司令部 7 单位 + 8 建筑及总司令部标题无重影、撤离战绿区 + 红标共存及普通遭遇战隔离）、复测 [warzone_enemy_army_only_regression.gd](iron_tide/tests/warzone_enemy_army_only_regression.gd)（**21/21 通过，stderr 0 字节**）及 `launch_game.ps1 -PrepareOnly`（**6/6 + 4/4 全绿**）；有头实机窗口下多敌同屏时的红菱形密度与小地图观感待试玩确认。

- 补齐并深化「战区指挥」SLG 四大战略体系——**后期特殊特色蓝图寻宝**、**科技解锁距离范围可视化控制**、**遭遇战全 12 座陆地建筑完整带入 RTS** 及 **提前防御站位与突发防守关卡简报闭环**：
  - **遭遇战全 12 座陆地建筑与盟/苏 6+6 防御体系完整带入 RTS**：在 [world_map.gd](iron_tide/scripts/warzone/world_map.gd)、[rules.gd](iron_tide/scripts/warzone/rules.gd)、[manager.gd](iron_tide/scripts/warzone/manager.gd)、[battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd) 与 [defense_editor_runtime.gd](iron_tide/scripts/warzone/defense_editor_runtime.gd) 中将 `MAX_FACILITY_SLOTS` 扩至 `12`，补齐最后两座遭遇战标志性建筑——**间谍卫星 / 复制中心**（`spy_clone`：盟军 `GASPYSAT` 大地图额外照亮 4 跳视野、苏军 `NACLON` 辐射 4 跳步兵招募 75 折）与**超时空传送仪 / 铁幕装置**（`tactical_sw`：`GACSPH`/`NAIRON` 辐射 4 跳己方战力 `+12%`），连同此前 10 座（精炼场、战车厂、维修厂、标准防塔、兵营、空指部/雷达、作战实验室、电厂/核电、精炼器/工业厂、天气控制机/核弹）全部 100% 投影进 RTS 战场、实景布防编辑器与战损回写；苏联防御目录同步补齐高科 **心灵探测器（`NAPSIS`）** 与盟军 6 种防御完整对齐。
  - **科技解锁距离范围可视化（科技覆盖网）**：在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 顶栏新增「科技覆盖网」一键开关（打开招募/建造/布防浮窗时同步自动点亮），并在 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 新增 `_draw_tech_coverage_overlay()`，在大地图直接高亮各科技建筑（兵营/重工 2 跳、雷达/作战实验室 3 跳、双超武 4 跳，叠加科技树中继加成）覆盖的所有已探节点辐射圈与跳数角标（如 `高科 2/3跳`），超距节点明确标注并在前线高科招募与巨炮/防塔建造时严格拦截。
  - **后期特殊特色蓝图大地图寻宝标识与线索定位**：在 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 为已探索未搜刮的科技遗迹（`wild_ruin`）与未来金库（`wild_vault`）节点标牌醒目加注 `📜蓝图`；在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 招募浮窗「后期特殊特色蓝图」分页顶部新增 `SpecialBlueprintClueRow` 寻宝线索栏，列出已探索尚未攻克的蓝图遗迹/金库/要塞及跳数距离（严格不泄密黑雾），支持点击一键飞镜聚焦，集齐 8 张蓝图后在对应科技辐射内即可招募。
  - **提前防御站位与突发防守关卡战前明示**：在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 战前指挥简报（`_build_engagement_modal`）中，遇到突发防守战（含无主力驻守仅凭预建防御触发的「突发阵地坚守战」）且本点存在提前修筑的防御工事时，自动呈现绿色横幅 `EngagementPrebuiltDefenseBanner` 列出全部就绪防御工事，进战后按 5 扇区或实景手摆坐标落地并自动配齐野战电厂，战后按存活精确回写。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_tech_buildings_defense_regression.gd](iron_tide/tests/warzone_tech_buildings_defense_regression.gd)（**41/41 通过，0 失败，退出码 0，stderr 为空**，覆盖全 12 座盟/苏遭遇战建筑与 6+6 防御/8 特殊蓝图校验、3 跳边界与超距拦截、攻克遗迹/金库解锁特殊蓝图并招募、顶栏科技覆盖网与寻宝线索栏 UI、全部 12 座遭遇战建筑真实带入 RTS 与超时空传送仪被毁精准回写、无主力节点提前布防巨炮/爱国者/实景机枪碉堡触发突发阵地防守简报与 RTS 落地/损毁回写，以及苏军复制中心步兵 75 折与 `NAPSIS` 提前建造）及 `launch_game.ps1 -PrepareOnly`（**6/6 + 4/4 全通过，零报错**）；有头实机窗口下的科技覆盖网圈层观感、蓝图标牌清晰度与全 12 座建筑 RTS 排布待试玩确认。

- 为「战区指挥」单机 SLG 实装 **40 节点永久战略科技树**、**基地出厂行军招募机制**与**跨格单纯安全行军**：
  - **40 节点战略科技树（双货币严格分工）**：新建 [tech_tree.gd](iron_tide/scripts/warzone/tech_tree.gd) 并在 [meta_progress.gd](iron_tide/scripts/autoload/meta_progress.gd) 持久化存储 `warzone_techs`（`iron_tide_meta.json` 事务扣费落盘，失败自动回滚）。覆盖「行军与机动 / 后勤与经济 / 军工与基地 / 实战与情报」4 大分支 × 5 层共 **40 项科技**，全部在战略大地图与 RTS 实战中真实生效——**20 项数值型强化**统一消耗**军需券（`credits`）**，**20 项性质型机制突破**（跨格行军上限 2→3→4 格、军团 AP +1、0 AP 展开 MCV 并自带兵营、0 AP 修桥、MCV 100% 零损拆装、单军团扩编至 12 槽、基地出厂即 1 级老兵、断供应急军费、开局破译 2 张特殊蓝图与老兵近卫光环等）统一消耗**战略点（`cores`）**；在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 顶栏挂载「战略科技树 (X/40)」入口与居中 4 分支树状浮窗（每个按钮按支付资源显示图标、名称与数量）。同步修复 [battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd) 中我方攻击/移速加成写入 `Unit._base_atk` 与 `_base_speed`，避免被每帧 Buff 刷新覆写。
  - **招募必须由基地出厂并沿路行军 + 同点合编**：重构 [manager.gd](iron_tide/scripts/warzone/manager.gd) 的 `can_recruit_at_base()`、`recruit_at_base()`、`can_recruit_unit()`、`recruit_unit()` 与 `merge_legions()`，彻底取消前线军团凭空空降补员——仅当军团正驻扎己方基地时可直接入编，前线野外军团征兵将自动从最近符合科技条件的己方基地生产出厂、在基地集结为可独立行动的「基地增援纵队」（同基地连招自动汇入同一纵队不刷屏），须从基地沿路行军抵达前线后一键 **0 AP「汇合整编」** 并入主力；选中己方基地节点亦可在快捷栏直接「基地征兵出厂」。
  - **单纯安全行军默认跨 2 格（科技树可扩展至 3~5 格）**：在 [rules.gd](iron_tide/scripts/warzone/rules.gd) 新增 `march_range()`、`collect_safe_march_paths()` 与 `find_safe_march_path()`，并在 [manager.gd](iron_tide/scripts/warzone/manager.gd)、[map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 与 [map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd) 贯通多格行军逻辑、拖拽磁吸与 2D/3D 分段高亮道路——军团与未展开 MCV 单纯沿己方安全无敌非断桥通路行军默认单次 1 AP 可跨 **2 个格子**（遇敌进攻与强渡断桥仍须抵近相邻 1 格），研究机动分支科技后主力最高可跨 **4 格**、基地增援纵队最高可跨 **5 格**。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_tech_march_recruit_regression.gd](iron_tide/tests/warzone_tech_march_recruit_regression.gd)（**52/52 通过，0 失败，退出码 0，stderr 空**，覆盖 40 节点配置与 20 军需券/20 战略点分工、默认跨 2 格行军与禁隔空开战、MCV 跨 2 格、前线招募不空降而在 `west_hq` 生成增援纵队并跨 2 格行军 0 AP 合编、科技解锁至 3/4/5 格跨格行军、税收/老兵出厂/0 AP 展开 MCV 自带兵营、存档重载保留、RTS 实战单位 `atk=1.08`/`max_hp=330/300` 真实生效及 40 节点科技树弹窗 UI）、复测 [warzone_enemy_army_only_regression.gd](iron_tide/tests/warzone_enemy_army_only_regression.gd)（**21/21 通过**）及 `launch_game.ps1 -PrepareOnly`（**6/6 + 4/4**）；有头实机窗口下的 40 节点科技树界面排版、跨格 3D 发光路径观感与基地出兵行军手感待试玩确认。

- 为「战区指挥」SLG 新增「直接进入真实 RTS 地图自由放置防御工事」功能（实景地图布防模式）：
  - **大地图一键直达实景布防地图**：在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 的己方节点环形快捷栏新增 `进图布防 (x/10)` 直达入口，并在「前线防御建造」弹窗顶部新增「进入地图自由放置」主按钮（同时兼容保留 5 扇区快捷布防并汇总展示实景手摆防御）；返回战区时自动选中并提示刚刚布防的节点，[map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd) 同步使用 `Rules.node_defense_zone_summary()` 在 3D 沙盘按对应方位立起实景手摆的防御模型。
  - **专属实景布防编辑器运行时（真实地形 + 幽灵预览 + 射程圈 + 围墙旋转 + 实时退改）**：新增 [defense_editor_runtime.gd](iron_tide/scripts/warzone/defense_editor_runtime.gd) 并接入 [battle.gd](iron_tide/scripts/world/battle.gd)、[hud.gd](iron_tide/scripts/ui/hud.gd) 与 [battle_screen.gd](iron_tide/scripts/screens/battle_screen.gd)——进入该节点真实 `rts_map` 地图（无 AI、无敌方单位/建筑、不改战区 `phase`、隐藏无关战斗 HUD 仅留小地图），1:1 投影已有基地建筑作占位参照、自动无损迁移该节点旧 5 扇区快捷布防为可拆改实景坐标、在地图绘制红色敌军集结禁建区（半径 380px）与动态主攻方向预警箭头；选中下方防御卡片后鼠标跟随真实红警建筑幽灵、绿/红合法占地格与真实武器射程覆盖圈，左键可连续放置、右键/Esc 取消、4 段围墙阵支持按 `R` 键 4 方向旋转拦路、按 `X` 切拆除模式（本次进图新建拆除按 **100% 全额退款**，历史旧防御按 **70% 回收资金**），每步操作实时扣返战区军费并原子持久化。
  - **实战精准原位投影与战损回写**：在 [rules.gd](iron_tide/scripts/warzone/rules.gd)、[manager.gd](iron_tide/scripts/warzone/manager.gd) 与 [battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd) 落地 `defense_placements` 精确坐标结构（`uid/bid/x/y/zone/wall_dir`）与统一 4 段围墙几何计算，爆发防守战或基地作战时 100% 按玩家手摆坐标与围墙角度原样落成并自动配属野战电厂供电，战后按 `warzone_def_uid` 精准回写损毁与留存；同步修复 `manager.gd` 招募/合编函数 3 处 GDScript 4.7 类型推断解析错误。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_defense_map_placement_regression.gd](iron_tide/tests/warzone_defense_map_placement_regression.gd)（**30/30 通过，0 失败，退出码 0，stderr 为空**，覆盖弹窗与进图入口、旧 5 扇区自动免费迁移、无 AI 与战斗 HUD 隔离、敌军禁建区拦截、精确坐标实景放塔与 45° 旋转 4 段围墙阵、本次新建 100% 全额退款与历史防御 70% 退款、实战 RTS 按 `0.00 px` 误差精准原位落地、战损按 `uid` 精准回写及 3D 沙盘汇总），并通过 `launch_game.ps1 -PrepareOnly`（6/6 导入 + 4/4 启动核对全绿）；有头实机窗口下的布防工具栏排版、幽灵/射程圈视觉观感与长局防守手感待试玩确认。

- 优化「战区指挥」SLG 拖动单位行军的按住提示与视觉反馈，并让底部指挥坞全员单位与建筑模型一开局即实时动态展示：
  - **按住即提示 + 跟随单位幽灵 + 抛物线流光轨迹 + 行军尾迹**：在 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd)、[map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd) 与 [screen.gd](iron_tide/scripts/warzone/screen.gd) 中，鼠标悬停在可行动部队上自动切换拖拽抓手并弹出发光提示；左键按上去瞬间（0px 未拖出）即点亮起点扩散抓取波纹、四向可拖动脉冲箭头、被抓住标牌高亮外框与双行醒目引导卡（`已抓住「XX」· 按住拖动行军`）；拖拽启动阈值降至 `4 px`、合法邻点磁吸半径扩大至 `82 px`，拖动中实时绘制二次贝塞尔拱弧三层流光轨迹 + 高速亮白菱形光珠 + 真实领衔红警高清单位幽灵模型（含玩家已装备皮肤与房色，原位标牌留虚线「起」影），吸附目标节点时爆发双层靶心圆环、四角战术瞄准括号、3D 加粗弧线与落点 3D 发光目标环，松手完成行军后即时播放起点→终点流光尾迹与落点扩散涟漪。
  - **底部指挥坞全员实时动态动画（VXL 载具 / SHP 步兵 / 原版建筑动画）**：升级 [unit_model_view.gd](iron_tide/scripts/warzone/unit_model_view.gd) 与 [screen.gd](iron_tide/scripts/warzone/screen.gd)，底部左侧全部部队/MCV 切换卡（不再仅限选中项）、中间军团全体成员卡及基地设施建筑卡一律默认开启动态展示并按实例错峰相位；VXL 载具与 MCV 提速至 `4.8 秒/圈` 流畅 360° 旋转（同步炮塔与多姿态旋翼，悬停 2.2× 加速），解除 SHP 步兵静止限制改为 `8 FPS` 播放原版 `Hover`/`Walk`/`Idle1` 行进动画（全周期合并包围盒消除抖动），建筑卡自动叠加播放 `RA2Art.building_anims` 原版 `activeanim`/`idleanim` 工作层动画，并采用按帧脏检查仅在可见且切帧时重绘。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_drag_and_dock_anim_regression.gd](iron_tide/tests/warzone_drag_and_dock_anim_regression.gd)（**19/19 通过，0 失败，退出码 0，stderr 为空**，覆盖底部 10 张全员模型卡默认动态、VXL 载具 0.35s 流畅切帧、SHP 步兵真实行进切帧、MCV 展开后 5 座建筑卡原版工作动画、悬停拖拽抓手、0px 按住即时波纹与幽灵纹理加载、4px 起拖、52px 偏离精准磁吸、3D 16 段弧线 + 落点光环、松手推进扣 AP 及行军尾迹播放与释放）及复测 [warzone_no_ap_alert_regression.gd](iron_tide/tests/warzone_no_ap_alert_regression.gd)（**14/14 通过，stderr 为空**）；有头实机窗口下的拖动幽灵观感、流光弧线亮度与底部全员动态节奏待试玩确认。

- 为「战区指挥」SLG 补齐「点击单位或节点即刻高亮可行走道路」的 3D/2D/清单联动指引：
  - **统一可行走道路上下文（覆盖全部点击场景）**：在 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 新增 `_compute_road_preview()` 与 `road_preview_info()`，无论玩家点击可移动军团、机动 MCV、AP 已耗尽部队、已展开基地，还是无驻军的己方/敌方/中立已探节点（含按下拖拽切换瞬间），均立即计算该起点全部邻接道路状态并严格遵守战争迷雾——通往未探索节点仅标示为青色「可探索 / 未探索区」，绝不泄露隐藏地名或黑雾内敌军；清晰区分公路「可通行」、双轨「铁路通行」、野区「可夺野」、交战「可进攻 / 强渡夺桥」以及「断桥 / MCV禁入」阻断路。
  - **3D 沙盘发光道床 + 沿路流动光粒（零卡顿独立图层）**：在 [map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd) 新增独立 `_road_highlight_root` 与 `set_road_preview()`，点击或拖拽时无需重建全图 160 节点，仅按邻接度数即时生成宽幅发光 3D 道床（铁路呈高亮双轨）、沿路线由起点流向终点的 3D 发光光粒、目标节点外圈高亮环，以及阻断邻接路的红/橙虚线警示段。
  - **2D 流动方向箭头、屏外路标与快捷栏可行道路清单**：升级 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 的 `_draw_reachable_hints()` 为发光道路带 + 沿路流动 V 形方向箭头 + 路段中点状态标牌（避免压挡敌军标牌与节点名）+ 缩放时通往视野外邻点的边缘方向胶囊；在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 节点悬浮快捷栏顶部新增 `RoadSummaryLabel`（列出可行道路条数、去向与阻断数，AP 耗尽时注明状态）。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过专项回归 `verify_warzone_roads.gd` **18/18 项（0 失败，退出码 0，stderr 为空）**，覆盖开局铁河大桥军团、鹰巢前线机场（实证点亮 5 条真路且不误连无道路的冰原富矿）、迷雾边界防泄密、无驻军己方/敌方节点查看、MCV 敌占禁入、断桥阻断、0 AP 部队与按下拖拽即时切换，并同步更新 [warzone_slg_regression.gd](iron_tide/tests/warzone_slg_regression.gd) 与通过 `launch_game.ps1 -PrepareOnly`（6/6 + 4/4，零报错；既有 `warzone_slg_regression.tscn` 运行至后段因工作区已有 `eagle_airfield` 等无关用例未清零，与本次改动无关）；有头实机窗口下的发光道路亮度与流动观感待试玩确认。

- 优化并修复「战区指挥」SLG 行动点（AP）耗尽时的右下角闪烁提醒与交互：
  - **修复已展开 MCV 基地误计入可行动单位的根因**：在 [manager.gd](iron_tide/scripts/warzone/manager.gd) 新增 `ready_actor_breakdown()` 并修正 `ready_actor_count()`，明确排除已展开为前线基地的 MCV（`deployed == true`），彻底解决玩家展开基地车后每回合因基地保留 2 AP 导致“剩余可动单位永远 ≥ 1”、全军团用完 AP 后右下角永不激活闪烁提醒的问题。
  - **三档精准场景 + 右下角独立悬浮可点击闪烁卡**：在 [screen.gd](iron_tide/scripts/warzone/screen.gd) 升级右下角提醒机制——将 `EndTurnPulseBadge` 改为紧贴右下角「结束回合」按钮正上方的独立悬浮高对比外发光闪烁卡（不挤占底栏高度、点击直接触发结束回合或切换下一可动部队），并同步覆盖三种玩家“没行动了”的真实场景：① **全军无行动**（`no_ap_all`）：右下角悬浮卡与「结束回合」大按钮同步强对比金橙↔明黄白外发光高频脉冲闪烁；② **全军团已无行动、仅剩后方未展开机动 MCV**（`legions_done_mcv_only`）：右下角自动呼吸闪烁并清晰提示剩几辆 MCV 可切或直接结束回合；③ **当前选中单位 AP 耗尽但仍有其他军团可动**（`actor_spent`）：右下角立刻亮起橙金切换提醒并支持点此/`Tab` 切换，重复尝试移动无 AP 单位触发“行动点已耗尽”提示时进入 3.2 秒急促高亮外发光快闪并联动按钮边框，切至有 AP 单位或进入新回合后自动熄灭；同步修正 `_clear()` 先 `remove_child()` 再 `queue_free()` 避免同帧重载造成浮层控件重名改名。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_no_ap_alert_regression.gd](iron_tide/tests/warzone_no_ap_alert_regression.gd)（**14/14 通过，0 失败，退出码 0，stderr 为空**，覆盖开局静默、当前军团无 AP 即时提醒与报错急促快闪、切下一可动自动熄灭、全军团无 AP 仅剩机动 MCV 呼吸闪烁、已展开 MCV 保留 2 AP 时可动数准确归零并触发最强脉冲闪烁、动态颜色变化及点击右下角提醒条直接推进回合），并同步更新 [warzone_slg_regression.gd](iron_tide/tests/warzone_slg_regression.gd) 对应断言；有头实机窗口下的右下角闪烁亮度与外发光观感待试玩确认。

- 修复「战区指挥」SLG 敌方只有军队时进入 RTS 战场仍默认生成全套敌方兵营与其他基地建筑的问题：
  - **按大地图态势区分敌方建筑投影**：在 [rules.gd](iron_tide/scripts/warzone/rules.gd) 新增 `enemy_battle_mode()`，并在 [manager.gd](iron_tide/scripts/warzone/manager.gd) 写入战场上下文 `enemy_base_mode`——敌方主动来袭防守战（`defend_bridge`）、撤离战（`evacuate`）、亮白色未来公司军团（`futuretech`）、中立野区及普通敌方据点驻军均判定为 `army_only`（纯军队）；仅敌方重装要塞（`fortress`）判定为 `fortress`，仅敌方总司令部（`east_hq`）判定为 `hq`。
  - **彻底清理多余敌方建筑并修正胜负与野战迎敌**：在 [battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd) 新增 `_setup_enemy_projection()`——`army_only` 模式彻底清空遭遇战默认生成的全部敌方建造厂、兵营、战车厂、精炼厂、电厂与碉堡（0 建筑、0 敌方资金、停用 `SkirmishAI` 建厂爆兵）；`fortress` 模式清空全部生产与默认建筑，仅保留 2 座前沿要塞防御塔与 1 座配套电厂（绝无兵营/建造厂/战车厂/精炼厂）；仅 `hq`（`east_hq`）保留完整总司令部基地。同步修正 `assault` 胜利判定（`army_only` 需歼灭全部敌军部队、不因无指挥部误判速胜；`fortress` 需歼灭守军并拔除全部要塞防塔；`hq` 保留摧毁指挥部或歼灭守军）、补齐无基地敌军轻量警戒迎敌逻辑，并在战前简报、战场 HUD 与小地图标记同步明示敌方无兵营与基地建筑。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [warzone_enemy_army_only_regression.gd](iron_tide/tests/warzone_enemy_army_only_regression.gd)（**21/21 通过，0 失败，退出码 0，stderr 空**，覆盖普通节点进攻 0 建筑/0 资金/不误判速胜/全歼判胜、未来公司野区卫队 0 建筑、敌军来袭防守战 0 建筑、断供撤离战 0 建筑、重装要塞 0 生产建筑仅 2 防塔 + 1 电厂及拔塔判胜、以及敌方总司令部 `east_hq` 完整基地保留）；有头实机窗口下的纯野战交火节奏与要塞攻防手感待试玩确认。

- 修复「战区指挥」自动战斗演播面板飞向屏幕左上角并被裁切的问题：
  - **根因定位与布局修复**：[auto_battle_overlay.gd](iron_tide/scripts/warzone/auto_battle_overlay.gd) 作为动态创建的 `Control` 被 `add_child()` 挂载进 `auto_battle_layer` 后，此前仅在 `_ready()` 调用 `set_anchors_preset(Control.PRESET_FULL_RECT)`（未重置 `offsets`），Godot 4 为保持当时 `0×0` 几何尺寸将 `offset_right/bottom` 反算为负视口宽高，导致根节点与全屏暗化遮罩坍缩在 `(0, 0)`、主卡片以屏幕左上角为中心仅露出右下角四分之一。现将 [auto_battle_overlay.gd](iron_tide/scripts/warzone/auto_battle_overlay.gd) 与 [screen.gd](iron_tide/scripts/warzone/screen.gd) 挂载前均改为 `set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)`，主卡片改用满屏 `CenterContainer` 居中包裹（`custom_minimum_size = 780×476`），并给交火画布补齐 `SIZE_EXPAND_FILL` 与 `clip_contents = true` 防特效溢出；同步在 [warzone_slg_regression.gd](iron_tide/tests/warzone_slg_regression.gd) 补齐视口覆盖、暗化遮罩、卡片居中误差与画布尺寸回归断言。
  - **验证范围**：Godot 4.7.2 无头隔离存档专项脚本实测通过 **17/17 项（0 失败，退出码 0，stderr 空）**，确认 `1600×900` 视口下演播根节点与暗化遮罩均为 `1600×900`、主卡片居中于 `(410, 212) / 780×476`（中心误差 `0.00 px`）、交火画布 `748×348` 且首轮 9 发炮弹与全部单位均位于画布内、跳过与确认释放正常（既有全量 `warzone_slg_regression.tscn` 运行到第 534 行因工作区已有 `eagle_airfield` 节点键差异未继续，与本次改动无关）；有头实机窗口下的动画视觉观感待试玩确认。

- 为「每日免费单抽」补齐三层红点提醒与跨日自动刷新：
  - **统一只读判定与三处红点联动**：在 [progression_upgrade.gd](iron_tide/scripts/ui/progression_upgrade.gd) 新增 `Upgrade.daily_free_draw()` 只读判定（检查卡池已启用且当日尚未免费单抽）；在主菜单「技能抽卡」入口（[hud_main_menu.gd](iron_tide/scripts/screens/hud_main_menu.gd) `SkillDrawMenuButton`）、驻防基地顶部「技能抽卡」页签（[meta_screen.gd](iron_tide/scripts/screens/meta_screen.gd) `pool_tab`）以及抽卡页「每日免费单抽」按钮（`FreeDailySkill`）同步挂载 `UpgradeDot` 红点与悬停说明（`pool_tab` 将每日免费单抽、技能可升级与传说碎片可解锁三类原因自动合并展示）。
  - **抽完即消与跨日自动亮灯**：点击完成当日免费单抽后，三处红点通过 `Events.meta_changed` 立即同步熄灭（若仍有可升级/可解锁技能，仅 `pool_tab` 保留红点并移除过期单抽提示）；主菜单与驻防基地任意页签在停留跨过零点时均会自动重检日期并重新点亮红点。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [daily_free_draw_dot_regression.gd](iron_tide/tests/daily_free_draw_dot_regression.gd)（**23/23 通过，0 失败，退出码 0，零报错**，覆盖新档三层红点与悬停提示、幂等刷新零存档写入、真实免费单抽不扣钻不扣券并同步熄灭、存档重载保持、主菜单与后勤/抽卡页跨日重亮及与技能升级红点叠加共存）；已同步隔离 [progression_upgrade_regression.gd](iron_tide/tests/progression_upgrade_regression.gd) 与 [skill_pool_hover_regression.gd](iron_tide/tests/skill_pool_hover_regression.gd) 纯升级用例的当日免费额度（两套有头渲染用例及既有 `expedition_pool_research`/`academy_regression` 未在本轮另跑）；有头实机窗口下的红点视觉位置与悬停观感待试玩确认。

- 按「双栏战略台 + 去 Icon 化极简 SVG + 悬停流光动效」整体重构主菜单 UI（1600×900 一屏全览，零裁剪零溢出）：
  - **去 Icon 化与极简 SVG 体系**：新建主界面专用矢量工厂 [menu_svg.gd](iron_tide/scripts/ui/menu_svg.gd)，彻底解除主菜单对技能卡彩色描边方框图标（`progression_icon.gd`）的依赖，将前景小图标从 25+ 精简至仅顶栏品牌盾星、军需券/战略核心/钻石（16px 单色线框）、读取对局存档（18px 单色线框）与底栏设置（14px 单色线框），消除原先多组入口撞图标（驻防基地/后花园、英雄列传/英雄养成、支线百科/百合子手记）的视觉噪音；6 张主战模式卡改为「战术番号 + 左侧 3–4px 主题色条 + 右下角 10% 透明度线性水印 SVG」，右侧 8 项养成与 3 项档案入口统一改为纯文字紧凑网格 + 极简状态圆点。
  - **三段式宽屏战略台布局与主界面一键领收益**：重构 [hud_main_menu.gd](iron_tide/scripts/screens/hud_main_menu.gd) 为「顶栏状态（品牌徽记 / 档位徽章 / 一键领取（免费）待领挂机收益胶囊 / 军需券·战略核心·钻石三合一钱包 / 阵营色下拉框）+ 主体双栏（左 62% 作战部署 6 模式 + 读取对局存档通栏条；右 38% 基地与养成 2×4 网格 + 档案与收藏 3 等分 + 指挥部简报）+ 底部随机单位巡逻带 + 底栏系统工具（版本号 / 设置 / 后台 / 退出）」，保留全部 21 个功能入口、节点名（`WarzoneMenuButton`/`HeroChroniclesMenuButton`/`BackyardGardenMenuButton`/`SettingsButton`/`HouseColorPicker`）及全部红点/锁定标记；点击顶栏「一键领取（免费）」胶囊或「驻防基地」卡片右上角在累计较多（≥35% 上限或 ≥2h 亮「可领取」、≥90% 亮「收益已满」）时亮起的小徽标，即可直接在主界面调用 `MetaProgress.claim_idle()` 免费入账并实时刷新顶栏军需券与战略核心数字，同时熄灭徽标、不再强制跳入驻防基地。
  - **悬停流光动态效果、百合子 3D 悬浮小模型与底部随机涂装/饰品单位巡逻试射带**：在 [menu_svg.gd](iron_tide/scripts/ui/menu_svg.gd) 新增 GL Compatibility 兼容的 2D 流光 Shader（`HoverSheenFX`），所有可用卡片与按钮在鼠标移入时触发斜向金属流光扫过、停留期柔和次级游走 + 沿圆角边框流动的双弧能量光晕，并平滑联动大卡线性水印与左侧战术色条提亮，移出平滑归零（已锁定/未解锁禁用入口不触发流光）；新增 [menu_yuriko_hover.gd](iron_tide/scripts/ui/menu_yuriko_hover.gd)，鼠标悬停在已解锁的「百合子手记」按钮上时懒加载原版起义时刻 3D 百合子模型（`YurikoModel` `SubViewport` + 4× MSAA，自动穿戴玩家当前装备衣装与头型、带灵能光环底座与平滑动态旋转，移出自动隐藏并停用 3D 视口渲染，未遇见态保持隐藏防剧透）；新增 [menu_unit_parade.gd](iron_tide/scripts/ui/menu_unit_parade.gd) 置于主双栏与底栏之间，使用独立 `SubViewport` + 真实 `ParadeUnit` 每次随机混编抽选 8 个作战单位（优先包含 RA3 3D 挂件单位、RA2/尤复专属皮肤与武器特效单位及英雄皮肤单位），按 `MetaProgress.Cosmetics.available()` 合法可拥有目录随机穿戴整套皮肤、3D 顶/翼/尾饰品（冰晶棱柱、天使翼、恶魔翼、测风冠、折光测距仪、相位余辉匣、炉渣收集链）与专属武器特效，并实时同步顶栏阵营色；鼠标悬停减速展示单位中文名及所穿涂装/饰品名，左键点击任意单位即直接复用游戏战场原版武器发射链（真实炮口 SHP 火光 `Ra2Fx`、原版开火音效 `Ra2Sfx`、27 把数据驱动光束/电弧/光棱 `GameData.ra2_beam_spec`、真实 `Projectile` 炮弹/导弹/鱼雷/抛物线与爆炸、`Ra3WeaponFx` 幻影棱镜、`Ra3Soviet.TankPose.Beam` 磁暴电弧、全部 9 大专属 `weapon_fx` 及赛博谭雅/汽水鲍里斯英雄皮肤特效，彻底取消手绘替身弹道），右上角支持一键「换一批」。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过专项 [main_menu_ui_regression.gd](iron_tide/tests/main_menu_ui_regression.gd)（**58/58 通过，0 失败，退出码 0，stderr 为空**，覆盖全部 12 枚极简 SVG 与水印像素唯一性、21/21 入口挂载、1600×900 视口 21 入口与底部 94px 巡逻带零溢出零重叠、底部巡逻 `SubViewport` 与 `Iso.begin()` 精确互逆零斜切变形、右上角三货币余额含钻石展示、按钮前景图标精简至仅设置、悬停流光 `hover_mix`/`sweep_phase` 动态拉升与归零、底部随机 8 单位合法穿戴可拥有皮肤/饰品/武器特效及逐个点击试射攻击特效与「换一批」、百合子手记未遇见防剧透/已遇见懒加载 3D 骨骼模型实时旋转与移出停渲、驻防基地少量收益零打扰/累计 ≥35% 上限或 ≥2h 亮可点「可领取」/蓄满 ≥90% 亮「收益已满」、点击徽标或顶栏「一键领取（免费）」直接入账并实时刷新钱包与熄灭徽标、战区解锁及同帧释放零告警），并同步更新 [campaign_menu_routes.gd](iron_tide/tests/campaign_menu_routes.gd) 与 [progression_nav.gd](iron_tide/tests/progression_nav.gd)；有头实机窗口下的流光亮度、百合子 3D 浮窗光影、3D 饰品挂件与点击武器特效观感待试玩确认。

- 为遭遇战 AI 补齐按《尤里的复仇》原版 `ProtectWithWall` 规则运行的围墙建造逻辑（盟军 `GAWALL` / 苏联 `NAWALL` / 尤里 `GAFWLL`），并修复凶残3 尤里错刷盟军围墙及围墙膨胀防御配额的问题：
  - **原版 `ProtectWithWall` 围墙规划与真实付费建造**：新增 [ai_wall_builder.gd](iron_tide/scripts/world/ai_wall_builder.gd)，直接依据零售 `rulesmd.ini`（`YrDeathRules`）中的 `ProtectWithWall=yes` 标记，为盟军（`GACNST`/`GATECH`/`GACSPH`/`GAWEAT`）、苏联（`NACNST`/`NATECH`/`NAIRON`/`NAMISL`）与尤里（`YACNST`/`YATECH`/`YAGNTC`/`YAPPET`）三阵营 AI 按「超级武器 → 作战实验室 → 建造厂」优先级修筑围墙；自普通难度（`difficulty >= 1`）启用（简单与虫群不围墙），要求非低电、已建成精炼厂/战车厂/兵营、防空与炮塔配额已满足且资金保留经济/电力安全余量，全部走正常防御建造队列并逐段真实扣费。
  - **分段锚点自动连墙、通道避让与战损补修**：针对建筑真实占地计算 40 px 紧邻外圈并对超 5 格长边按 `<= 5` 格自动分段插锚点，优先朝向敌方且可即时连墙的锚点，落地后复用 `WallArt.plan` 安全自动连齐直线围墙并逐段扣费；严格避开自家兵营/战车厂/精炼厂 200 px 出入口通道与 65 px 保护区，近身 160 px 内有可见敌方作战单位时暂缓拍墙，战后缺口自动重排补修。
  - **单 AI / 多房 AI / 凶残3 对齐与配额去污染**：同步接入单对手 [skirmish_ai.gd](iron_tide/scripts/world/skirmish_ai.gd) 与多势力/远征 [house_ai.gd](iron_tide/scripts/world/house_ai.gd)（围墙不锁 `defense_reserve`、选址失效时安全重选或全额退款不乱拍孤墙）；修复 [brutal_three.gd](iron_tide/scripts/world/brutal_three.gd) 尤里凶残3 开局与掩体错用盟军 `GAWALL` 的问题并在 [battle.gd](iron_tide/scripts/world/battle.gd) 补全 `YURI_EQUIVALENT`/`SOVIET_EQUIVALENT` 的 `GAWALL` 映射；在 [retail_skirmish.gd](iron_tide/scripts/world/retail_skirmish.gd) 与 [skirmish_tactics.gd](iron_tide/scripts/world/skirmish_tactics.gd) 新增 `Retail.structure_count()` 排除围墙，避免建墙反向膨胀防空、炮塔、机场与精炼厂配额。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [ai_wall_builder_regression.gd](iron_tide/tests/ai_wall_builder_regression.gd)（**41/41**，覆盖盟/苏/尤三阵营付费队列与自动连墙扣费、排除围墙配额计数、简单/缺厂门禁、防空与炮塔优先、尤里心灵控制器优先围墙与战损补修、近敌暂缓与通道零侵入、多房 `HouseAI` 存读档续航及凶残3 尤里 `GAFWLL`）及 `brutal_three_regression`（**104/104**）、`ai_wall_clearance_regression`（**104/104**）、`ai_base_access_regression`（**52/52**）、`wall_regression`（**1,424/1,424**）、`retail_skirmish_regression`（**30/30**），共 **1,755/1,755** 项 0 失败 0 报错；有头实机长局遭遇战下三阵营围墙观感与攻防节奏待试玩确认。

- 新增可扩展的独立第三人称越肩射击（TPS）模式「英雄列传」及配套新功能 **「后花园」**，并首发 **苏联英雄「炉火」（`E2`）第一章《炉边的回音》试玩版**：
  - **10,000 钻石解锁列传、分页+可展开子菜单大厅 UI 与双货币养成/收益闭环**：在 [hud_main_menu.gd](iron_tide/scripts/screens/hud_main_menu.gd) 新增「英雄列传」与「后花园」主菜单入口；[catalog.gd](iron_tide/scripts/chronicles_tps/catalog.gd) 与 [progress.gd](iron_tide/scripts/chronicles_tps/progress.gd) 为每位列传英雄设置 **10,000 钻石** 购买解锁门槛；重构 [hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd) 告别单页纵向堆叠——左侧英雄名册选中可玩英雄自动展开「列传战役 / 专属养成 / 后花园入驻」三项树状子菜单，右侧顶部采用紧凑英雄铭牌 + 默认收起的可展开子菜单「角色档案与技能详情」，中部通过 3 个独立页签将 **「列传战役」**（默认首屏直达三档难度、出击大按钮及可折叠键位/回血说明）、**「专属养成」**（实战强化总览 + 4 轨双资源图标升级）与 **「后花园入驻」**（入驻管理、当前产出与场景倍率、通关特权清单）彻底分离，一屏清爽不挤出按钮；同步优化 [garden_screen.gd](iron_tide/scripts/chronicles_tps/garden_screen.gd) 将快捷镜头条下移至 3D 画布顶部释放顶栏宽度，并将右侧栏收益规则收拢为可折叠子菜单；作战结算按胜负、评级、击杀、收集物与首通大礼真实向 `MetaProgress` 发放 **军需券与战略核心**。
  - **3D 雪夜前哨关卡 × 复古红警多朝向像素敌军与原版炉火英雄模型**：在 [level_builder.gd](iron_tide/scripts/chronicles_tps/level_builder.gd)、[tps_billboard_remap.gdshader](iron_tide/shaders/tps_billboard_remap.gdshader)、[sprite_billboard.gd](iron_tide/scripts/chronicles_tps/sprite_billboard.gd)、[hero_3d_visual.gd](iron_tide/scripts/chronicles_tps/hero_3d_visual.gd)、[player_controller.gd](iron_tide/scripts/chronicles_tps/player_controller.gd)、[flak_support.gd](iron_tide/scripts/chronicles_tps/flak_support.gd)、[stage.gd](iron_tide/scripts/chronicles_tps/stage.gd) 与 [hud.gd](iron_tide/scripts/chronicles_tps/hud.gd) 中构建 3D 雪林前哨阵地、严格复用铁潮原版炉火外观（`E2` 8 方向高清精灵 + `ember_furnace.svg` 双排气橙亮散热炉匣 + `ember_pauldron.svg` 铜钢铆接护肩与琥珀链坠 + `furnace_prone_armor.png` 逐帧卧倒金鳞战甲）的越肩控制器、360° 八方向原生红警精灵敌军（`E1`/`DOG`/`GGI`/`JUMPJET`）与 3 名 `E2` 战友；完整转译主动技 **「金鳞战垒」（`Q / C`）**（无冷却卧倒 2.5× 火力 + 10s 金鳞护盾 + 破盾/带盾起身 7.8m 冲击波清场）、被动技 **「龙卫截空」**（遇空敌自动召唤双 `HTK` 防空履带车对空高射并加速衰减解体）、锅盖近战（`F`）、翻滚无敌帧（`Space`）、敲三下饭盒开战、热汤补给及 3 件列传物件收集。
  - **新增原生 3D「后花园」超大 48m 庄园、全屏沉浸式悬浮玻璃 HUD 与 5 大 3D 场景无缝热切换**：新增 [backyard_garden.tscn](iron_tide/scenes/backyard_garden.tscn)、[garden_builder_3d.gd](iron_tide/scripts/chronicles_tps/garden_builder_3d.gd)、[garden_extra_scenes_3d.gd](iron_tide/scripts/chronicles_tps/garden_extra_scenes_3d.gd)、[garden_canvas.gd](iron_tide/scripts/chronicles_tps/garden_canvas.gd) 与 [garden_screen.gd](iron_tide/scripts/chronicles_tps/garden_screen.gd)；重新设计后花园界面为 **100% 全屏沉浸式 3D 舞台 + 半透明悬浮玻璃胶囊 HUD**（拆除旧版顶部三层粗边框挤压与右侧栏横向裁切：顶部单行极简浮岛展示导航/场景名/每小时产出/一键免费领收益/合并钱包/抽屉开关，左上轻量镜头视角药丸，底部居中悬浮 5 大 3D 场景切换 Dock，右侧悬浮玻璃抽屉禁用横向滚动、全文本自动换行并支持「收起面板」一键进入 100% 纯净 3D 观赏模式）；通过原生 Godot 3D `SubViewport`（4× MSAA）+ `Camera3D` 搭建 **48m×48m 扩建版阳光后花园**（含 7.6m 宽装甲车通行木拱门、东南 **17m×14m 重装坦克演武停放坪** `GardenTankApron` 与 4 座黄线坦克车位、半开放可透视 3D 温馨小房间与完整小厨房、错缝青石步石、露天篝火吊锅、反光睡莲池塘木桥、番茄大白菜菜畦、柴火垛、晾衣架、红砖花坛、凉亭长椅、红信箱与大圈起义 3D 树林）；并新增 **4 座可用钻石购买解锁的独立 3D 基地场景**（未购项带钻石矢量图标、名称与数量，已购场景免费无缝热切换并配套各场景专属随机日常行为，永久叠加全园每小时产出）：**地下装甲车库**（3,000 钻 / `+12%`）、**战略司令室**（4,000 钻 / `+15%`）、**实弹靶场**（3,500 钻 / `+12%`）及**冰港停机坪**（5,000 钻 / `+18%`），4 座购齐总计为全园永久叠加 **`×1.57`（`+57%`）**；在 [meta_progress.gd](iron_tide/scripts/autoload/meta_progress.gd) 的 `hourly_rate()` 实时并入后花园与已购场景总倍率加成。
  - **原生《红警3：起义时刻》21 套完整 3D 模型整套替换（彻底取消散装起义贴纸）、四重回血体系与二代战斗框架**：新建 [ra3_prop_library.gd](iron_tide/scripts/chronicles_tps/ra3_prop_library.gd) 统一加载并缓存整套《红警3：起义时刻》原版 3D 模型（完整 W3D 网格 + 骨骼 rest 姿态 + 原装绑定漫反射/法线贴图一体），新增提取脚本 [import_chronicles_buildings.py](tools/ra3_mirage/import_chronicles_buildings.py) 从本机正版《起义时刻》提取打包 **11 座完整 3D 基地建筑/设施/补给箱模型**入库 `assets/ra3/chronicles_props/`（苏联重工战车厂 `sb_warfactory`、重型工业起重机 `sb_crane`、超级作战实验室 `sb_tech`、建设指挥总部 `sb_conyard`、空军机场 `sb_airfield`、军港船坞 `sb_navalyard`、红军铁锤兵营 `sb_barracks`、战斗碉堡 `sb_bunker`、野战前哨指挥站 `sb_outpost`、3D 红十字医疗箱 `np_healcrate`、3D 军用补给箱 `np_crate`），连同原版 3D 针叶松/阔叶树/巨岩/军用卡车与 6 套重装载具/战机（天启坦克、战损天启、磁暴坦克、收割机甲、未来坦克 X-1、先锋武装战艇机），共计 **21 套整套起义 3D 模型**全面替换掉 TPS 关卡与 5 大后花园场景中的方块建筑与圆锥假树——TPS 雪夜前哨替换接入 **野战前哨电台（`sb_outpost`）、东侧苏联战斗碉堡（`sb_bunker`）、掉落 3D 红十字医疗箱（`np_healcrate`）、焦黑战损天启坦克（完整 `skin.json` 网格）、军用补给卡车、岩石与雪林松树**；48m 阳光后花园东北角矗立 **苏联兵营（`sb_barracks`）**，东南坦克演武坪换装 **工业起重机（`sb_crane`）+ 补给/医疗箱 + 实车停放天启/磁暴坦克**与外围起义 3D 树林/岩石；**地下装甲车库**换装 **苏联重工战车厂（`sb_warfactory`）+ 工业起重机 + 补给/医疗箱**与 4 联车位 **天启 / 磁暴 / 收割机甲 / 未来坦克 X-1**；**战略司令室**换装 **建设指挥总部（`sb_conyard`）+ 超级作战实验室（`sb_tech`）+ 前哨指挥台（`sb_outpost`）**与全息沙盘青蓝全息 3D 天启/先锋战艇机；**实弹靶场**换装 **苏联战斗碉堡（`sb_bunker`）+ 前哨指挥站（`sb_outpost`）+ 补给/医疗箱 + 军用弹药卡车**与起义松林岩石；**冰港停机坪**换装 **苏联空军机场（`sb_airfield`）+ 重型起重机（`sb_crane`）+ 军港船坞（`sb_navalyard`）+ 停机坪中央先锋武装战艇机（Harbinger）**与码头补给卡车。同时彻底清空 [native_materials.gd](iron_tide/scripts/chronicles_tps/native_materials.gd) 中全部起义散装 2D 贴图（`assets/ra3/terrain/*.png` 等不再拿去贴方块/平板），基础地面与温馨小厨房/墙体改用干净的 Godot 原生程序化 `NoiseTexture2D` 与基础 PBR 材质；完善**四重回血体系**——① `[H]` 随身热汤壶（开局 3 份、炊事体魄扩容至 5 份，瞬回 45% 生命，篝火旁按 `E` 免费灌满）② 敌军阵亡掉落起义原版 3D 红十字医疗箱（`GGI`/`JUMPJET` 必掉，一碰即拾回血补弹）③ 篝火 6.5m 暖身光环（`+8 HP/s`）与 5 秒脱战缓回（`+4 HP/s`）④ 红警实战军衔晋升（5 杀升一星老兵伤害 +15% 且自回 `+3 HP/s`，14 杀升三星精英伤害 +30%/射速 +15%/红星赤焰曳光弹且自回 `+6 HP/s`）；同时新增大厅**标准（×1.0）/ 精锐（×1.45）/ 绝境（×2.0）**三档难度倍率切换与 HUD 右上角旋转式**红警圆形战术雷达**。
  - **解锁即入驻后花园 + 通关专属三重凯旋特权**：购买解锁任意英雄列传后即可立即免费将该英雄放入 3D 后花园享受基础每小时产出（×1.0）；打通列传后自动解锁三项专属高价值回报——① 该英雄后花园每小时军需券与战略核心产出升至 **「凯旋荣光 ×1.50」**（达成 S 级或集齐全部列传物件更升至 **「金鳞典藏 ×1.75」**）② 每通关 1 位列传英雄，全基地离线挂机存储上限（`MetaProgress.cap_hours()`）永久 **`+2 小时`** ③ 3D 后花园庭院永久点亮专属 **红星凯旋纪念碑**（发光金鳞奖杯 + 凯旋红旗）并解锁英雄在纪念碑前的庆功彩蛋行为与 `★` 荣誉名牌。
  - **电台加固、每波清场即时发奖与「仅限英雄本人 · 全模式完全一致」的统一永久加成体系**：将野战电台最大耐久从 `450` 加固至 **`1,200`**，降低敌军对电台伤害系数至 `0.42×`（火箭 `0.55×`）并扩大炉火吸引仇恨半径（26m 内或受主角攻击的敌军优先盯防炉火），新增脱战 4 秒自动缓修（`+10 HP/s`）、靠近受损电台按 `[E]` 免费抢修 `+200` 耐久及受击红色预警提示，并温和调优标准难度敌军血量与伤害；新增**每波清场即时战利品与战地整备**（第 1/2/3 波击退瞬间按难度倍率立即将军需券 `+260/+380/+520` 与战略核心 `+8/+12/+16` 直接发放入账，哪怕后续战败也稳稳落袋，并同步回血 `+40%`、修电台 `+25%`、补满备弹、随身热汤 `+1`）；按「永久加成仅限该英雄本人，单位的加成在哪里都一样」原则全面统一 [progress.gd](iron_tide/scripts/chronicles_tps/progress.gd)、[battle_request.gd](iron_tide/scripts/autoload/battle_request.gd)、[academy.gd](iron_tide/scripts/rules/academy.gd)、[furnace_legend.gd](iron_tide/scripts/units/furnace_legend.gd)、[hub_screen.gd](iron_tide/scripts/chronicles_tps/hub_screen.gd) 与 [hero_progression.gd](iron_tide/scripts/ui/hero_progression.gd)——列传 4 轨永久养成改为跨模式统一的自身百分比/时长加成（每级攻击 `+6%`、最大生命 `+8%`、金鳞护盾与破盾冲击波 `+10%`、龙卫截空持续 `+1.5s`），由 `BattleRequest.freeze_combat_context()` 冻结并**严格仅作用于该英雄本人**（主线 RTS 仅 `academy_hero == hero_id` 生效，普通动员兵 `E2` 及其他英雄零串味，经典 RA2 模式自动屏蔽），同时修正列传读取主线英雄学院训练的缩放为严格对齐主线的 `HERO_TRAINING_SCALE = 0.25` 并按 `skills.json` 真实档位同步，确保同一英雄单位在列传 TPS 与常规战场（遭遇战/远征/扩展战役）的攻击/生命/防御/金鳞/龙卫倍率 100% 一致，并在列传大厅与英雄养成学院双端同步明晰展示。
  - **验证范围**：Godot 4.7.2 无头隔离存档先完成新入库 48 张起义原装贴图零报错导入（`--import` 退出码 0、stderr 空），并通过专项 [chronicles_tps_regression.gd](iron_tide/tests/chronicles_tps_regression.gd)（**136/136 通过**，0 失败、退出码 0、stderr 全空；新增覆盖修复 3D 英雄炉匣/护肩/卧倒金鳞甲挂件易飞离的 3 项根因——`inv_basis` 坐标空间反旋转修正、按原版 `hero_armor.gd` 同算法逐帧跟踪真实人物头部像素锚点 `frame_head_pixel()`、TPS 与 3D 后花园均先更新相机再更新挂件以消除甩镜头 1 帧滞后横飞，并在 TPS 360° 六角度转身、后花园自由旋转轨道镜头及 `Die1` 阵亡隐藏中实测法向误差 ≤2.5cm 零飞离；同步覆盖列传自身永久加成与主线 `HERO_TRAINING_SCALE = 0.25` 严格一致、经典 RA2 模式零污染、扩展模式真实 RTS 战场中炉火英雄本人总生命倍率 `×1.2825` 与总攻击倍率 `×1.1925` 与列传 TPS 严格完全相等、主线炉火金鳞护盾精准乘以 `×1.10`、普通 `E2` 动员兵与其他英雄 `E1` 零串味、英雄学院 UI 选中炉火实时展示且切非列传英雄正确隐藏，以及此前 3D 后花园 1280×720/1600×900 零裁切悬浮玻璃 HUD、全部 21 套带贴图起义 3D 建筑/载具/道具模型加载、电台加固与波次发奖、10,000 钻石购锁、4 轨双货币养成、原版炉火身高归一化、四重回血与 5 大 3D 场景 `×1.57` 叠加）；有头实机窗口下的挂件贴合观感、悬浮玻璃 UI、起义 3D 建筑群比例/朝向与跨模式战斗手感待试玩确认。

- 修复盟军／苏军／尤里三座战车工厂（`GAWEAP`／`NAWEAP`／`YAWEAP`）生产单位不从正门驶出的问题：
  - **补齐苏军与尤里战车工厂正门及屋顶舱口标定**：在 [production_exit.gd](iron_tide/scripts/buildings/production_exit.gd) 的 `PORTS` 补齐 `NAWEAP`（`282×224`，门洞 `(206, 189)`、斜坡 `(234, 203)`、朝向 `(1, 0.5)`、屋顶 `(166, 134)`）与 `YAWEAP`（`272×242`，门洞 `(190, 193)`、斜坡 `(212, 204)`、朝向 `(1, 0.5)`、屋顶 `(148, 164)`），并同步标定 `GAWEAP` 门洞 `(204, 189)`；同时在 [battle.gd](iron_tide/scripts/world/battle.gd) 将屋顶升空深度排序由仅 `GAWEAP` 扩展至三座车厂，解决苏军与尤里车厂此前退回 legacy 径向兜底、从侧壁或底角出车且空军不走屋顶舱口的问题。
  - **接入正门门洞直线驶出（Roll-out）与门框前景遮罩**：在 [production_exit.gd](iron_tide/scripts/buildings/production_exit.gd)、[building.gd](iron_tide/scripts/buildings/building.gd)、[battle.gd](iron_tide/scripts/world/battle.gd)、[unit.gd](iron_tide/scripts/units/unit.gd)、[chronoshift.gd](iron_tide/scripts/world/chronoshift.gd) 与 [skirmish_operations.gd](iron_tide/scripts/world/skirmish_operations.gd) 中，战车工厂队列生产出的地面载具不再直接瞬移在门外远处空地，而是生成于正门门洞内侧并严格沿正门斜坡中轴线笔直驶出至门外安全位后再衔接集结点或默认集结位；前车尚在门洞斜坡内时暂缓放行下一辆避免叠车或侧面刷出，车厂大门在驶出期间保持开启；开门时将原版 `deployinganim`（`_2` 拱顶/门框层）拆分至车厂子节点 `DoorOverlay`（`z_index = +2`、`use_parent_material = true`），出厂车辆在 `ramp` 阶段排在 `factory.z_index + 1`，实现「门底斜坡（`_1`）→ 出厂车辆 → 拱门顶棚（`_2`）」的原版三层遮挡关系（迷雾快照 `fog_pose` 与非开门态不受影响）。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过更新后的 [production_origin_regression.gd](iron_tide/tests/production_origin_regression.gd)（**352/352**，覆盖盟军/苏军/尤里三厂在经典与扩展双模式下的正门门洞生成、沿斜坡物理驶出、深度排序、屋顶舱口、占线偏移与堵门恢复）、`building_exit_regression`（**70/70**）、`skirmish_traffic_regression`（**12/12**）、`ai_base_access_regression`（**52/52**）及 `legacy_exit_witness_regression`（**15/15**），共 **501/501** 项 0 失败，并已通过三厂实机轨迹像素叠加图核对中轴线居中；有头实机窗口下的车厂开门遮挡与多车连出视觉观感待试玩确认。

- 肉鸽远征新增「尤里」敌方对手，并补齐尤里敌军相关的任务目标、支线、守卫、心控保护与结算兼容：
  - **三阵营对手路线与多线联军**：在 [campaign.gd](iron_tide/scripts/expedition/campaign.gd) 新增三阵营敌方池 `ENEMIES = ["美国", "苏俄", "尤里"]`、`route_enemy()` 与 `enemy_roster()`，全 30 关两条战区路线按三阵营均衡轮换且同关不重复（第 15 关「异能危机」章末与第 30 关「终极战区」主对手均为尤里）；[run.gd](iron_tide/scripts/expedition/run.gd) 多线作战（2–3 敌）按三阵营依次分配独立 AI 基地（3 敌战区齐聚美、苏、尤三阵营），营地路线卡 [screen.gd](iron_tide/scripts/expedition/screen.gd) 完整显示单线与多线全部对手阵营（玩家出征可选阵营仍保持盟军/苏俄不变）。
  - **任务目标、守卫与支线尤里适配**：[objectives.gd](iron_tide/scripts/expedition/objectives.gd) 的「雷达突袭」任务在对抗尤里时自动识别/补放尤里心灵感应器 `NAPSIS`（并按目标归属方阵营定位基地），第 20 关「机动指挥军」Boss 在尤里对手下改为生成尤里狂风坦克 `LTNK`；[runtime.gd](iron_tide/scripts/expedition/runtime.gd) 第 26–30 关后期守卫在尤里对手下改为部署 `LTNK`/`INIT`/`YTNK`/`BRUTE`；[field_missions.gd](iron_tide/scripts/expedition/field_missions.gd) 的「借敌之手」敌方通讯车队改为 `YTNK`/`INIT`/`LTNK`、「失真的呼救」假信号伏击步兵改为 `INIT`。
  - **心灵控制保护、远征结算与难度超武对齐**：[allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd) 禁止 `YURI`/`YURIPR`/`MIND` 心灵控制远征任务单位（`expedition_mission_unit`，如护送车队、联络人、油罐车、桥梁工兵）及「坚守战线」己方指挥所；[yuri_support.gd](iron_tide/scripts/world/yuri_support.gd) 为心灵控制器（`YAPPET`）永久转化记录 `dominator_original_side`；[run.gd](iron_tide/scripts/expedition/run.gd) 远征胜利结算时自动解放被敌方临时心控的己方军团单位与英雄（防止获胜瞬间因敌方控制者未死导致己方单位蒸发），并将战末仍处于心灵控制器永久控心下的己方英雄标为负伤待救治；[runtime.gd](iron_tide/scripts/expedition/runtime.gd) 同步追踪被心控后阵亡的己方军团与英雄战损；[skirmish_ai.gd](iron_tide/scripts/world/skirmish_ai.gd) 与 [house_ai.gd](iron_tide/scripts/world/house_ai.gd) 将尤里超武（`YAGNTC`/`YAPPET`）建造门槛与盟军/苏俄统一对齐至 `difficulty >= 2`（第 1 章不造超武，第 2 章起正常建造）。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增专项 [expedition_yuri_opponent_regression.gd](iron_tide/tests/expedition_yuri_opponent_regression.gd)（**79/79 通过**，0 失败、退出码 0、stderr 空，覆盖 30 关三阵营路线与营地多线展示、第 3 关尤里基地与护送防心控、第 1 章禁超武、检查点存读档、第 8 关 `NAPSIS` 雷达、第 19 关美苏尤三敌独立 HQ 与 `HouseAI`、第 20 关 `LTNK` 指挥车、第 30 关尤里后期守卫、第 29 关防线免疫 `YURIPR` 与 `divert`/`radio` 尤里支线、临时心控胜利解放/阵亡记损与 `YAPPET` 永久控心标伤），以及既有套件 `expedition_mixed_wave_regression`（32/32）、`expedition_defense_regression`（44/44）、`expedition_pool_research`（241/241）、`yuri_buildings_and_contacts_regression`（211/211）、`yuri_skirmish`（全通）与 `launch_game.ps1 -PrepareOnly`（6/6+4/4）；`expedition_regression` 通过 13,026/13,029 项（仅 3 项为工作区既有未提交 `production_exit.gd` 引起的 `preset real production delivers FV/HTK/HTNK` 失败）。有头实机多章长局对战尤里的手感与经济节奏待试玩确认。

- 将肉鸽远征敌人增援重做为盟军／苏军／尤里三阵营混合编制，并按兵种域区分伞降、边缘飞入与超时空传送入场：
  - **三阵营混合增援波次**：重做 [campaign.gd](iron_tide/scripts/expedition/campaign.gd) 的 `wave_units`、`defense_wave` 与 `preview_wave_units`（并同步 [escort_raids.gd](iron_tide/scripts/expedition/escort_raids.gd) 护送侵袭波次），彻底告别旧版全苏联单位配置；1–30 关常规增援、坚守战线、护送侵袭与精英战术附加兵力（`armor_column`／`rapid_raiders`）均按章节梯度混编盟军、苏军、尤里三阵营单位（涵盖大兵／动员兵／尤里新兵、重装／磁暴／辐射／狂兽／病毒／复制人、灰熊／犀牛／狂风／光棱／幻影／天启／V3／磁电／心控车，以及免机场空中单位 `JUMPJET`/`SCHP`/`ZEP`/`DISK` 与海图舰船 `DEST`/`HYD`/`CARRIER`/`DRED`/`BSUB`），并确保黑匣子与研究情报预览与实战波次严格一致。
  - **陆军伞降、空军边缘飞入、海军超时空与未来科技亮白色涂装**：重构 [objectives.gd](iron_tide/scripts/expedition/objectives.gd) 的 `wave()` 与 [american_paradrop.gd](iron_tide/scripts/world/american_paradrop.gd)，敌方地面部队（步兵与载具，单机最多 5 个单位、大波次多机编队）改由空降运输机 `PDPLANE` 携降落伞空投，按单位实际半径校验着陆净空并支持落地自动执行攻击移动、继承精英战术强化及中途读档续降（同时在 [allied_abilities.gd](iron_tide/scripts/units/allied_abilities.gd) 禁止伞降中的幻影坦克 `MGTK` 提前伪装成树）；飞行单位从靠近敌营的地图边缘以巡航高度编队飞入；海图海军单位经超时空传送（`WARPOUT` + 视野内 `CHRONOTG`/`ChronoMinerTeleport`）直接切入主通航水域并沿水路压近目标（若地图无足够通航水域则自动回退为同阵营地面伞降单位）。在 [house_color.gd](iron_tide/scripts/core/house_color.gd)、[minimap.gd](iron_tide/scripts/ui/minimap.gd)、[battle_snapshot.gd](iron_tide/scripts/save/battle_snapshot.gd) 及舰载机／导弹派生链中将所有远征敌方增援（含空降运输机、降落伞、陆/空/海增援、护送侵袭兵及舰载机/导弹）统一着色为《红色警戒3：起义时刻》未来科技风格的**亮白色（`#f4f8ff`）**并在小地图同步显示白点，与常规敌军鲜明区分（被玩家心控/俘获后即时切换为玩家色，释放回敌方后自动恢复亮白色，存读档完整保留）。
  - **验证范围**：Godot 4.7.2 无头隔离测试副本（基于 clean HEAD 叠加本次改动文件）通过新增专项 [expedition_mixed_wave_regression.gd](iron_tide/tests/expedition_mixed_wave_regression.gd) **36/36**（覆盖全 30 关三阵营混合、海图三路入场、未来科技亮白色涂装与常规敌军区分、心控变色与释放复白、`MGTK` 伞降禁伪装、中途存读档续降与内陆图无海军回退），以及更新后的 `expedition_defense_regression` **44/44**、`expedition_elite_persistence_regression` **22/22**、`expedition_pool_research` **241/241**、`american_paradrop_regression` **32/32** 与 `expedition_convoy_cases` **56/56**（共 431/431 断言 0 失败）；有头实机窗口下的亮白色涂装明暗、载具伞降观感、边缘空军入场节奏与海图超时空声画待试玩确认。

- 为肉鸽远征路线卡「战场情报」的绿色敌军模型预览接入实时动画：
  - **载具/空军 360° 旋转与步兵行进循环**：在 [research.gd](iron_tide/scripts/expedition/research.gd) 的 `GreenModel` 中，VXL 单位（坦克、载具、舰船、空艇、武装直升机、镭射幽浮等）以 4.8 秒/圈平稳做 360° 全息展示台旋转，独立炮塔与车体朝向同步，带 `fps > 0` 的多姿态模型（如 `SCHP` 旋翼）同步转动；SHP 单位保持前右 3/4 清晰朝向，以 8 FPS 循环播放原版 `Hover`（火箭飞行兵 `JUMPJET`）或 `Walk`（步兵与恐怖机器人）动作。
  - **稳定包围盒与按帧重绘**：缓存全动画周期合并可见包围盒以消除缩放抖动与边角裁切；仅在控件可见且帧号实际变化时触发 `queue_redraw()`。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 [expedition_pool_research.gd](iron_tide/tests/expedition_pool_research.gd) **241/241**（0 失败，新增炮塔同步旋转、完整周回、多姿态旋翼、SHP 行走/悬停帧循环与 `_process` 显隐启停断言；stderr 仅含工作区其他无关未提交脚本 `ai_wall_builder.gd:164` 的解析日志）；有头实机窗口的流畅度与动态观感待试玩确认。

- 修复单位护盾受击反馈未覆盖全部护盾来源的问题：
  - **统一汇总全链路单位护盾吸收量**：在 [unit.gd](iron_tide/scripts/units/unit.gd) 的 `receive_hit` 中，不再仅以 `TankHero.Shield`（重装英雄静止盾 / 炉火壁垒）驱动护盾受击飘字与免血条闪白，改为汇总全部 20 种单位有限耐久护盾的实际吸收总量（远征护盾、重装护盾、熔炉壁垒、折光护盾、废铁装甲、模块封装、余光护镜、发射隔舱、深潜耐压、护航弹仓、余波接力、电台掩护、补弹残盾、停机护罩、泅渡护盾、极限脱身、电磁夺盾、线圈护套、电能回收、停堆应急盾与车队救援护盾；并为车队救援护盾补齐 `final_dmg > 0.0` 防护以免负伤害治疗误操作，同时将嘲讽解除 `contact` 与舰载机受击加力 `injured` 同步对齐至全护盾吸收总量）。
  - **统一受击飘字与血条表现**：任意单位护盾完全吸收伤害时，己方飘青色 `护盾 -X`、敌方（在己方视野内）飘青色 `护盾受击`，不再误飘红色 `0` 且不再触发血条白闪（`_hp_flash`）与掉血残影（`_hp_ghost`）；破盾溢出扣血时统一合并上报 `护盾 -X · 生命 -Y`（己方）或 `护盾受击 · 生命 -Y`（敌方）并正常触发血条白闪；多层叠盾同次受击合并为单条总吸收飘字。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 5 组共 **930/930 项**护盾回归断言，0 失败——[shield_catalog_regression.gd](iron_tide/tests/shield_catalog_regression.gd) **285/285**（新增 64 项断言覆盖全部 20 种单位护盾完全吸收/溢出破盾、敌方 `护盾受击`、车队救援护盾、废铁装甲与多层叠盾）、`shield_damage_paths_regression` **254/254**、`tank_shield_regression` **144/144**、`mirror_shield_display_regression` **169/169**、`water_relay_regression` **78/78**（其中后 4 组 stderr 为空；`shield_catalog_regression` 两次运行自身零报错且 285/285 全通过，但受工作区中其他未提交文件 `ai_wall_builder.gd:164` / `objectives.gd:501` 伴随解析日志影响）。有头窗口下的实机飘字位置与混战可读性待试玩确认。

- 按「方案 A（《铁潮：MCV 移动战区》）」重构单机 SLG 模式「战区指挥」的 UI 操作、资金分配与基地车（MCV）联动机制（默认锁定门禁与后台 GM 调试开关保持不变）：
  - **现代化全屏 UI 与实时行动点（AP）操作**：彻底拆除旧版右侧 600px 表单式滚动栏与每回合强制锁屏战报页，重构 [screen.gd](iron_tide/scripts/warzone/screen.gd) 与 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 为「顶部极简悬浮 HUD（含净收支明细与非阻塞战报胶囊）+ 90% 全屏拖拽战略沙盘（左键拖拽或右键相邻节点立刻行动、悬停敌方节点实时浮现胜率条与战损预演、节点周围弹出环形快捷菜单）+ 底部横向可视化单位卡片/基地指挥坞」。每支军团与每辆 MCV 每回合拥有 2 点 AP，移动、进攻、展开/打包与修桥即点即生效，遇敌直接弹出中央战前拨款浮窗。
  - **机动基地车（MCV）迁入与 4 槽前线基地投影**：在 [world_map.gd](iron_tide/scripts/warzone/world_map.gd)、[rules.gd](iron_tide/scripts/warzone/rules.gd) 与 [manager.gd](iron_tide/scripts/warzone/manager.gd) 中为玩家配置机动 MCV（开局白桦物资站配备 1 辆，建有战车厂后可花费 `$1200` 增产至上限 2 辆）。MCV 在己方安全节点展开后即刻升级为**独立补给源**（多源 BFS，跨河展开可破解断桥断供，运力 `+4`）并解锁 4 座基地设施槽：**精炼厂**（`+$160/回合`）、**战车厂**（本点及相邻点解锁重装并享 9 折）、**维修厂**（回合末自动免费为本点及相邻军团回血 `35%`）与**防御阵地**（守备战力 `+25%`）；支持 1 AP 打包拆建并返还 `70%` 造价。进入 RTS 战场（[battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd)）时，大地图已建 4 槽设施真实投影为对应盟/苏建筑（`GAREFN`/`NAREFN`、`GAWEAP`/`NAWEAP`、`GADEPT`/`NADEPT` 与 2 座 `ATESLA`/`TESLA` 防御塔），随行机动 MCV 直接以可展开 `AMCV`/`SMCV` 入场，战中设施损毁精确回写大地图。
  - **单货币资金分配与 RTS 双向打通**：废除与资金重叠扣费的「补给点货币」，改以**单一战区军费 + 编制运力上限（`已用/上限`）+ 轻度单位维护费**运作；交战前通过模态浮窗内的 **RTS 军费拨款滑块**（`$0 ~ min(国库, $3000)`）从大地图国库真实拨款入场；战后支持**空编制槽带出新造作战单位**（最多填满 10 编队）、**超编单位按 60% 成本折现**、以及 **RTS 结余资金按 80% 回流大地图**（单场采矿增量设 `$1500` 封顶防无限刷钱）。同步修正 `battle_runtime.gd` 建筑移除后的寻路阻挡重建与 `minimap_markers()` 的 `position` 字典键名。
  - **3D 立体战略沙盘与真实红警单位/建筑模型**：新增原生 Godot 3D 沙盘舞台 [map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd) 与高清模型合成渲染器 [unit_model_view.gd](iron_tide/scripts/warzone/unit_model_view.gd)，通过 `SubViewport + Camera3D`（4× MSAA、支持滚轮缩放、中键平移与顶栏一键重置视角）将大地图升级为 3D 立体大陆板块、多峰雪顶 3D 山脉、反光立体河谷、3D 钢架跨河大桥（断桥塌陷红光柱）、发光双轨铁路与六边形战略台座；节点与部队在 3D 空间内直接立起真实红警建筑模型（建造厂/精炼厂/战车厂/维修厂/光棱塔/磁暴线圈/空指部，带接触暗影）与真实编队单位模型（主力坦克/步兵/大号金色 MCV 基地车，含独立炮塔拼接与精确房色重映射），左键拖拽拉出 3D 空间抛物线发光行军弧线。同步将底部指挥坞每张单位卡、左侧军团/MCV 切换卡、前线招募浮窗与 MCV 4 槽建造栏全部接入高清动态红警单位/建筑模型（支持悬停加速 360° 展示），并将节点快捷菜单改为避让式水平悬浮胶囊条、放大顶/底安全边距消除顶栏及左下边角裁切与标签重叠。
  - **无基地车纯野战与基地自建采矿车铁律**：严格执行「没带基地车开局就是没基地车」与「自己基地造了采矿车才可以采矿」——未携带机动 MCV 且非已展开基地的纯野战突击进 RTS 时彻底清空全部我方默认建筑、无基地车且无采矿车（大地图战前同步锁死拨款避免白扣军费，仅率现存部队迎敌；将 MCV 拖至出发节点随行即可在 RTS 开局部署可展开 `AMCV`/`SMCV` 并拨款建基地）；大地图与 RTS 均绝不白送采矿车（[building.gd](iron_tide/scripts/buildings/building.gd) 战区我方新建精炼厂亦不白送免费矿车，矿区节点无采矿车时采矿收入为 0），玩家须在己方建有精炼厂/战车厂的基地花费 `$220` 建造采矿车（`CMIN`/`HARV`，单基地上限 2 辆，每辆创收 `+$180/回合`、精炼厂再加 `+$60/辆`），3D 沙盘同步立出采矿车模型，RTS 仅按基地自建数量出动采矿车并战后回写存活数。
  - **40 节点超大 3D 疆域、22 支敌军集团与三层战争迷雾**：将战区由 12 节点扩容至 **40 节点 5 大战区 / 80 条干线支线 / 36 回合上限**（霜港西岸、中游走廊、霜原北翼工业带、焦土南翼矿带、铁幕东岸核心腹地，76×44 超大 3D 立体陆块配 3 条立体大河与 8 组雪顶山脉），敌军扩充至 **22 支重兵集团**（分层防守与邻近空虚反扑），并支持在战车厂基地组建第 3–4 支新军团（`$650`，MCV 上限提至 3 辆）。实现真正的**三层战争迷雾**（`unexplored` 未探索立体 3D 黑雾云层彻底隐藏深处建筑/路网与敌军情报、`explored` 已探索暗雾保留地貌轮廓与末次目击幽灵、`visible` 实时视野由推进/侦察/占领雷达站与机场驱散），新增左键空白处拖拽平滑平移、WASD/方向键平移、滚轮大范围缩放、顶栏「全图俯瞰 / 聚焦前线」与点击部队自动聚焦镜头，同时移除全部按钮上的「免费」文案统一以 `(-1 AP)` 行动点标注。
  - **3D 模型防压扁、同节点多部队自动挤开分离与全弹窗取消/Esc 退出键位**：将 3D 沙盘全部单位/建筑 `Sprite3D` 公告板由 `BILLBOARD_FIXED_Y` 升级为完整 `BILLBOARD_ENABLED` 正对 50° 俯视镜头，彻底修复单位与建筑在斜视投影下被压扁失真的问题；当同一节点同时驻扎多支己方部队（如多军团与未展开 MCV）或多支敌军时，[map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd) 按确定性宽距停泊槽位（间距 `>= 2.0` 世界单位）将各模型绕节点散开停放并绘柔和地面归属连线，同时 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 对屏幕投影后的部队标牌执行 7 轮 2D 碰撞自动挤开排斥（互相分离并避让节点名称胶囊，移位后自动绘细引线回连对应模型），并分别在挤开后的标牌与 3D 模型本体挂载独立点击/拖拽命中区；同时在 [manager.gd](iron_tide/scripts/warzone/manager.gd) 与 [screen.gd](iron_tide/scripts/warzone/screen.gd) 补齐战前指挥简报右上角 `✕ 取消 (Esc)`、底部「取消返回」、点击弹窗外暗遮罩取消及全局 `Esc` 快捷键（主动进攻/撤离取消后立即退回大地图并精确返还消耗的 1 点 AP，敌方主动来袭防卫战防逃避并可从右上角返回主菜单；开局选阵营、待续战与结算弹窗均补齐退出键位，招募/建造/战报浮窗支持 `Esc` 一键关闭）。
  - **自动战斗实景动画与可移动单位全方位提示**：新增 [auto_battle_overlay.gd](iron_tide/scripts/warzone/auto_battle_overlay.gd)，点击「自动战斗」时自动聚焦交战节点并在 3D 沙盘发射 3 波双向抛物线炮弹与爆炸火球，同时在中央弹出双军真实红警高清单位阵列战术演播面板，按真实战前/战后结果同步演出 3 轮曳光炮火、后坐力、受击红闪、飘升伤字、血条衰减与阵亡单位逐一引爆（支持 `Space / Enter / Esc` 随时跳过定格或确认收起）。同时全方位补齐「可移动单位」提示：[map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd) 为全部 `AP > 0` 的军团与机动 MCV 脚下加装呼吸脉冲圆环、头顶加装上下跳动的 3D 发光菱形浮标（已耗尽 AP 单位自动压暗）；[map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 在选中可动单位时常驻绘出呼吸虚线箭头与目标点 `可移动` / `可进攻` 高亮圈，并在标牌左上角加脉冲亮灯，视野外仍有可动单位时于屏幕对应边缘弹出可点击飞镜指引胶囊；[screen.gd](iron_tide/scripts/warzone/screen.gd) 底部指挥坞高亮标注 `可动 2AP` / `已行动` 并将「下一可动」接入 **`Tab` 快捷键** 一键轮切聚焦。
  - **9 倍超大世界疆域、野区宝箱、未来公司亮白军团骚扰、五维新收益与全链路皮肤预览**：将 3D 战略大陆物理面积精确扩容 **9 倍**（`228×132 = 30,096`，较 `76×44` 长宽各 ×3，60 回合上限，支持最多 6 支军团与 4 辆 MCV），在 [world_map.gd](iron_tide/scripts/warzone/world_map.gd) 构建 **160 个战略节点（9 大战区，含 72 处中立野区/荒野营地/野矿/遗迹/未来金库）、296 条 O(1) 邻接路网、6 条立体大河与 24 组雪顶山脉**，并在 [map_canvas.gd](iron_tide/scripts/warzone/map_canvas.gd) 右上角新增可点击/可拖拽飞镜的 **9× 大世界战略小地图雷达**。接入 **随机「未来公司（FutureTech · 亮白色军队 `#f4f8ff`）」骚扰体系**（初始 18 支未来公司野区卫队 + 第 2 回合起随机从野区跃迁出没机动骚扰队，在大地图 3D/2D、自动战斗动画与 [battle_runtime.gd](iron_tide/scripts/warzone/battle_runtime.gd) RTS 实战中均复用未来科技亮白色涂装，清剿野区爆 `$360~$720` 一次性宝箱，击溃未来公司白军立得 `$300~$580` 悬赏）。重做五维净收支体系（[rules.gd](iron_tide/scripts/warzone/rules.gd)）：连通领地税收（`territory_funds`）+ 铁路枢纽/兵站贸易红利（`rail_bonus_funds`，`+$45/座`）+ 基地自建采矿车收入（`mining_funds`，单辆 `$240` + 精炼厂 `+$100` + 矿区/野矿 `+$120`，无矿车仍严格为 0）+ 野区宝箱与未来公司悬赏 − 军团维护费（维修厂覆盖圈维护费减半）。在 [unit_model_view.gd](iron_tide/scripts/warzone/unit_model_view.gd)、[map_3d_stage.gd](iron_tide/scripts/warzone/map_3d_stage.gd) 与 [auto_battle_overlay.gd](iron_tide/scripts/warzone/auto_battle_overlay.gd) 全链路打通玩家已装备单位/建筑皮肤（2D 卡片直走 `HouseColor.material_for(..., skin_code)` GPU shader，3D 模型与自动战斗演播纹理按 `house_remap.gdshader` 同源公式像素重烘 `unit_skin 2..9`）。
  - **验证范围**：Godot 4.7.2 隔离存档无头回归通过更新后的 `tests/warzone_slg_regression.tscn`（**121/121 通过，0 失败，退出码 0，stderr 为空**，完整覆盖默认锁定与 GM 解锁、9 倍 228×132 大陆与 160 节点 296 边及 72 处野区、56 支初始敌对军团含 18 支未来公司白军、V4 存档、五维新收益（领地税/铁路红利/基地自建采矿车 `+$340`/维修厂维护减半/进驻野区立爆宝箱）、第 2 回合自动触发亮白色未来公司随机骚扰、装备 MTNK「钴蓝白瓷」后 2D 卡片 shader 与 3D 纹理像素重烘皮肤生效、开局已探 16/160 且仅暴露前沿 8/56 支敌军、侦察驱散黑雾、全员 `BILLBOARD_ENABLED` 防压扁、同节点军团/MCV 3D 宽距槽位与 2D 标牌排斥分离、3D 待命浮标与 `Tab` 下一可动轮切、战前简报取消/`Esc` 返还 AP 与防卫战不可逃避、自动战斗演播与 3D 炮火联动/跳过确认、未带 MCV 纯野战 0 建筑/0 基地车/0 采矿车、携 MCV 随行部署 `AMCV` 与 `$600` 战前拨款、空槽带出 4 新兵+超编 60% 折现+余款 80% 回流、MCV 展开 4 槽投影与损毁回写、打包返还 70%、以及苏军断供 RTS 撤离闭环）及 `launch_game.ps1 -PrepareOnly`（6/6 导入与 4/4 启动核对全通过）；有头实机窗口下的 9 倍超大世界小地图跳转手感、云海帧率、亮白未来公司骚扰体验、皮肤视觉观感与 60 回合长局平衡待试玩确认。

- 修复肉鸽远征中上关未使用的 RED ALERT 总攻充能会被带入下一关的问题：
  - **跨关清零、同关读档保留**：移除 [red_alert.gd](iron_tide/scripts/expedition/red_alert.gd) 新关初始化（`restored == false`）对 `run.red_alert_charge` 的继承逻辑（兼容清理旧存档中残留的 `red_alert_charge = 1`），同时在 [run.gd](iron_tide/scripts/expedition/run.gd) 胜利结算（`settle`）与撤离（`retreat`）时将 `next.red_alert_charge` 归零；同关内中途检查点读档（`restored == true`）仍正常保留本关已获得的充能、警戒值与总攻倒计时；拥有藏品「警戒授权」时每关固定获得 50% 警戒值。
  - **文案同步**：更新 [relics.gd](iron_tide/scripts/expedition/relics.gd)「警戒授权」说明及 [uprising_red_alert_button.gd](iron_tide/scripts/ui/uprising_red_alert_button.gd) 总攻按钮提示，明确 RED ALERT 充能与警戒值均仅限本关、不带入下关。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 `tests/expedition_alert_balance.tscn`（19/19，0 失败、stderr 空，覆盖旧档残留充能清零、有/无警戒授权开局、局内阵亡蓄满、同关检查点保留及军衔结算）与 `tests/expedition_relics_regression.tscn`（876/876，0 失败、stderr 空，覆盖真实远征胜利结算与撤离后 `red_alert_charge == 0` 及藏品文案完整性）；有头实机连续两关试玩体验待确认。

- 修复全部 5 关《尤里的复仇》战役（盟军 01/02/07、苏军 01/07）的空降降落伞、建造动画及多处阵营色（房色）错误，并将阵营色全链路硬门槛沉淀至 `yr-campaign-porting` 迁移技能：
  - **重映射降落伞与心灵信标建造动画房色阶并补齐双倍细节页**：修复 `ra2pipe/american_paradrop.mjs` 直接以原始 `unittem.pal` 导出导致 `assets/ra2/shp/PARACH.png` 索引 `16..31`（14,985 像素）残留纯红、所有阵营空降降落伞永远发红的问题，以及 `assets/ra2/shp/NAPSYBMK.png`（心灵信标建造/变卖动画，20,007 像素）残留纯红的问题；无损重映射两张贴图 `16..31` 为基准盟军蓝 `#57a8ff`（保留原画全部明暗与其余 240 色不变），并同步生成/重烘 2× 双倍细节页 `assets/ra2/detail/PARACH.json`/`PARACH_0.png` 与 `NAPSYBMK.json`/`NAPSYBMK_0.png`。
  - **修复五关房色漏判、漏刷与六类派生路径房号继承**：在 `american_paradrop.gd` 中将空降任务的原图房号同步给运输机 `PDPLANE` 与投放伞兵并刷新房色，修复盟军 01 敌方 `Africans`（尤里紫）空降运输机尾翼变红与伞兵未按原图房色着色的问题；修复盟军 01 敌方夺厂工程师（`contest_plants`）全程穿红衣及 191 段中立覆盖围墙/旧路径/雷达漏刷；修复盟军 02《好莱坞梦一场》`HouseColor.color_for_side()` 漏判 `side == "neutral"` 导致全图中立民房、围墙、平民与未获救三英雄落回战火红的问题；修复苏军 01《时空转移》`Arabs` 房非尤里单位错涂盟军蓝及 4 处漏刷；补齐盟军 01/07 原图房名别名归一化（`Soviet2/PowerHouse/Bridge Country`、`Yuri2Country`）；跨 5 关统一在建筑被毁逃生兵员（`building_crew.gd`）、基地车展开（`battle.gd`）、中立民房驻军进出与还原（`civilian_orders.gd`）、航母/驱逐舰舰载机（`unit_logistics.gd`）与无畏/V3 导弹（`soviet_advanced.gd`）补齐房号/翼号继承与即时刷色。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过新增全五关专项 `tests/allied_first_playable.tscn -- --house-colors`（27/27）与 `tests/yr_campaigns_house_colors.tscn`（29/29，覆盖 `PARACH`/`NAPSYBMK` 主图与 2× 细节页实际加载及五关预置/中立/空降/逃兵/驻军/子单位房色），以及 `allied_first_playable`（`--field-audit`、`--power-sequence` 39/39、`--map50-rescue` 25/25、`--last-pre` 40/40）、`hollywood_campaign --walk`、`allied_finale_playable` 主线与 `time_shift --media`（均退出码 0）；有头窗口下的降落伞、机翼涂装与建造动画观感待试玩确认。

- 修复镭射幽浮（`DISK`）吸取电厂／矿场／防御建筑时特效错误，以及多台幽浮与尤里 AI 同时吸同一建筑卡住的问题：
  - **原版 `DISKRAY` 吸取特效与垂直悬停**：从零售《尤里的复仇》提取原版 4 帧金黄色向上涌动光环锥 `DISKRAY.SHP`（`assets/ra2/fx/DISKRAY.png` + `.json`，`ANIM.PAL`）及原版吸取循环音效 `FloatingDiscStealLoop`（`vflolo4a/5a/5b/6a.wav`），替代原临时紫色细激光与占位 `KirovAttack` 音效；新建 `scripts/units/disk_drain.gd` 建立一对一持续吸取状态与持久 `DiskRayFx` 节点（位于建筑之上、飞碟之下，支持迷雾显隐、移动/死亡/被冻即时释放及存读档自动重建）；修复 `unit_flight.gd` 与 `unit.gd` 仍按主武器 385 px 判定距离的问题，使幽浮执行吸取时主动飞抵建筑正上方悬停再释放垂直光环锥。
  - **多机分摊吸建筑与尤里 AI 防卡死**：为建筑建立唯一吸取者占用及同阵营幽浮目标认领去重，自动索敌与遭遇战自由波次中多台幽浮自动分散吸取不同建筑（已有他机吸取时第二台不双吸，手动指定则按原版回退主激光）；修复 `retail_team_orders.gd` 中尤里 AI 全部 5 支原生 `DISK` 编队把 2–3 台幽浮锁死在同一建筑且因吸取不扣血而干等 180 秒超时的问题，改为逐机分配不同未占用建筑（无同类时自动顺延至其他可吸建筑，全部占满后切换主激光攻击其他目标），成功建立吸取即计入 `[49, 0]` 触发器正向反馈；同步放行友军空中单位互相飞越避免悬停幽浮顶卡友军，并将尤里 `YAWEAP`/`YABRCK`/`YAREFN` 纳入 `ai_base_access.gd` 出口防堵检查。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 `tests/disk_blackout_regression.tscn`（34/34，0 失败、stderr 空，覆盖原 19 项断电/偷钱断言、`DISKRAY` 4 帧与循环音、存读档重建、320 px 外飞抵正上方悬停、尤里 AI 三幽浮分吸三建筑标胜不超时、单建筑余机切主激光及自由进攻波分摊）、`tests/retail_skirmish_regression.tscn`（30/30）、`tests/yuri_skirmish.tscn`、`tests/ai_campaign_regression.tscn`（83/83）、`tests/ai_base_access_regression.tscn`（52/52）与 `launch_game.ps1 -PrepareOnly`（6/6+4/4）；有头实机窗口下的光环锥观感与混音待试玩确认。

- 修复苏军第七关《首脑游戏》（及共用战役 `BaseNodes` 重建的关卡）AI 补防御过快、推进赶不上重建的问题：
  - **恢复原版建造节奏与难度减速**：战役 AI 基地节点重建不再套用玩家的 4× `BattleClock.PRODUCTION_SCALE` 加速，回归原版 1× 规则时间基准并按原版 `rulesmd.ini` `[Difficult]/[Normal]/[Easy]` 接入难度建造倍率（简单 `0.5×` / 普通 `0.67×` / 困难 `1.25×`）与房级重建间隔（10 / 6 / 3 规则秒）；普通难度下哨戒炮/机枪碉堡重建由 3.94 秒恢复至约 23.5 秒、盖特/爱国者/防空炮由 7.88 秒恢复至约 47.0 秒、磁暴线圈/光棱塔/心灵控制塔由 11.81 秒恢复至约 70.5 秒（支持跨进程冷读保留）。
  - **补齐原版限制与战术反制**：遵循 `AIBuildsWalls=no` / `NodAIBuildsWalls=no` 停止重建西翼 20 段 `GAWALL` 围墙；补齐原图 `0bed4abc` 启动门槛（玩家展开建造场后敌方才开启基地节点重建）；补齐每房科技前置校验（摧毁敌方兵营/雷达后敌方无法跳过前置强建高级防御塔）；新增真实击毁单点冷却（简单 24 / 普通 16 / 困难 8 规则秒）与 5 格近身压制保护（玩家地面部队推进至节点 5 格内时不再原地糊脸刷工地）；在 `battle.gd` 为《首脑游戏》三翼敌方建立独立电网（炸掉东翼核电站后东翼无充能磁暴线圈立刻断电离线且重建进一步降速，不影响西翼电网），并静默敌方普通建筑建成/资金不足的 HUD 刷屏提示。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 `tests/five_mission_parity_regression.tscn`（62/62，新增 9 项 SOV07 补防节奏、围墙禁建、雷达前置、冷却、近身压制与三翼独立电网断言，0 失败、stderr 空）、ALL07 跨进程冷读（1/1 + 8/8，验证冷读保留原版重建速率）及 `tests/head_games.tscn` 经济/建筑/复制中心/回收路线 4 组专项回归；长局实战推进手感留待有头实玩确认。

- 区分并重绘主菜单「战役」与「遭遇战」按钮图标：移除两处按钮原先共用同一面青色旗帜（`banner`）的设计，在 `scripts/ui/progression_icon.gd` 新增两枚专属矢量图标并接入 `scripts/screens/hud_main_menu.gd`（保留旧 `banner` 定义以兼容既有引用）——「战役」改为天青蓝（`#6ec6ff`）绶带五角星军事勋章（`campaign`），「遭遇战」改为绯红色（`#ff7866`）交叉双剑（`skirmish`），与同排「肉鸽远征」暖橙指南针、「战区指挥」暖黄挂锁/翠绿地图形成四色分明的视觉区分。已通过 Godot 4.7.2 无头渲染 1:1 与 4× 对比图核验像素清晰度，并在隔离存档下运行 `tests/campaign_menu_routes.tscn` 验证主菜单「战役」「遭遇战」按钮绑定各自专属图标且与旧旗帜像素互异、零 stderr 报错（新增 3 项图标断言与既有路由断言共 13/14 通过，仅 1 项与图标无关的「换关恢复原版配置」既有基线失败）；有头实机主菜单界面观感待试玩确认。

## v0.35 · 2026-11-30

- 移除主菜单与「战区指挥」锁屏中面向玩家的“后台 GM 可开启 / 前往后台 GM”等提示文案，并重构后台与 GM 控制台布局、清理古老功能与补齐当前版本缺失 GM 工具：
  - **去掉玩家侧 GM 解锁暴露**：主菜单「战区指挥」副标题收口为「已锁定 · 暂未开放」（解锁后显示「虚构大地图 SLG · 回合调兵与即时战斗」，不再标注 GM）；战区锁屏右侧移除“前往后台 GM”按钮与操作说明，大地图封锁遮罩改为「暂未开放 · 敬请期待」。后台 GM 控制台内仍保留「战区指挥」开关与快捷进入入口供内部调试。
  - **GM 控制台与后台布局重构**：将「后台」默认首页调整为「GM 控制台」；`GMConsole` 由单列长列表改为三大清晰分页（「局内战斗」「单位测试」「局外与模式」）+ 圆角分组卡片 + 多列网格（后台宽屏自动左右双栏排布、战场 `Ctrl+G` 浮窗自动单栏紧凑排布），并按上下文智能定位默认页（普通战场→局内战斗、单位测试场→单位测试、后台→局外与模式）；`GMUnitPanel` 同步改为双卡片 + 2 列按钮网格；「系统状态」页补全全部货币/票券/碎片/天赋点、永久科技、英雄、远征研究、战役 CG、外观与战区实时状态并自动刷新。
  - **清理古老/失效功能**：移除旧波次防塔残留按钮「跳过倒计时」、过时的「热重载 data/」及「系统状态」中 `cards.json 抽卡占位` 文案；将原失效的 `×4 / ×8` 倍速按钮（`BattleClock` 实际范围 `0.25–3.0`）修正为真实的 `×0.5 / ×1 / ×1.5 / ×2 / ×3` 并高亮当前倍率；修复未进入战场时点击局内 GM 按钮误报成功的问题；为「重置局外存档」「清空抽取技能」「清空战区存档」增加 4 秒二次点击确认防误触。
  - **补齐当前版本缺失 GM 功能**：局内新增**全图透视（临时关战争迷雾且关闭后不污染原探索记录）**、**超武／支援立即就绪**、**己方全员回满血**、**`+50000` 资金**、**本局全部生产科技解锁**与**删除选中单位**；局外新增**战略点 (`+500`)**、**技能券 (`+20`)**、**皮肤券 (`+5`)**、**技能碎片 (`+200`)**、**天赋点 (`+10`)** 发放，以及**一键解锁全部永久科技**、**拉满 5 条远征永久研究**、**一键解锁全部战役 CG**、**一键解锁全部涂装与外观**、**当前远征加补给 (`+500` / `+2000`)**、**当前战区加资金/补给 (`+500 / +100`)** 与**清空战区存档**。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过专项 `tests/gm_console_layout_regression.tscn`（38/38，0 失败、stderr 空）、`tests/warzone_slg_regression.tscn`（73/73，0 失败）、`tests/gm_hero_contracts_regression.tscn`（53/53，0 失败）、`tests/progression_editor_regression.tscn`（0 失败）与 `tests/yuriko_bonds_regression.tscn`（零报错退出），同步通过 `launch_game.ps1 -PrepareOnly`（6/6 导入与 4/4 启动检查通过）；有头窗口下的实机排版观感待试玩确认。

- 修复战场按 `D` 键（倒退攻击）后无法控制单位的问题：
  - **拦截不可倒退单位误入选点模式**：`Battle.arm_command("reverse_attack")` 增加选区资格校验，选中基地车、矿车、工程师、已部署单位、空军、舰船等不支持倒退攻击的单位时不再强行锁进 `command_mode = "reverse_attack"`，而是保持正常选区与控制并提示需未部署且有武器的可移动地面单位（同时动态提示当前部署热键，默认 `J`）；HUD 底栏「倒退 (D)」按钮同步在无可用单位时置灰。
  - **解除失败与切选后的输入死锁**：`_issue_command_at` 执行倒退攻击落点失败（不可通行或选区失效）时改为立即退出 `command_mode`（与移动/攻击移动/巡逻/采集一致），不再劫持后续左键点选与框选；`clear_selection()` 与 `_emit_selection()` 在切换选区或选区不再含可倒退单位时自动退出 `reverse_attack` 模式；右键短按在任何待命指令/建造/施法模式下均可靠取消；`Unit._start_interaction()` 接单时同步清理残留 `reverse_attack` 标志。
  - **修正多选光标误报禁止**：`BattleCursor.resolve` 将 `reverse_attack` 的单选硬判断（`selected_units.size() == 1`）修正为检查选区是否含至少一个可倒退单位，修复选中多辆坦克/步兵按 `D` 时光标直接显示禁止图标（`blocked`）的问题。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 `reverse_attack_regression`（153/153，新增基地车/矿车/空军/工程师/已部署步兵按 `D` 不锁模式、多选光标不再 `blocked`、失败落点自动退模式与切选清理断言）与 `command_transition_regression`（136/136），均退出码 0、stderr 空；有头实机窗口操作手感待试玩确认。

- 修复建筑摧毁后遗留废墟（`LeaveRubble`）出现彩色花屏噪点及部分建筑废墟无法显示的问题（含存档 3 盟军 01《时间流逝》中 `CASANF02` 旧金山民居残骸）：
  - **根因与全量 ISO 调色板重烘**：按《红色警戒2：尤里的复仇》原版机制，建筑本体帧（0–2 帧）使用单位/建筑调色板（`unit*.pal`），而第 4 可见帧（索引 3，即废墟帧）使用当前剧场的等距地形调色板（`iso*.pal`）。此前离线导出将整张图集统一套用 `unit*.pal`，导致全项目 58 张图集的废墟帧出现洋红/亮绿/天蓝花屏。新增可复现工具 `ra2pipe/fix_rubble_palettes.mjs`，在逐像素保持 0–2 帧与阴影帧零改动的前提下，仅将第 4 帧改用对应剧场原版 `iso*.pal` 重烘（覆盖 `assets/ra2/shp/` 下 55 张建筑/电厂别名图集与 `assets/maps/yr/allied_finale/` 下 3 张雪地建筑图集，同步重烘全部 55 份 2× `assets/ra2/detail/` 双倍细节页及 `allied_finale/CAOILD_detail.png`，保留原版按 `unittem.pal` 绘制的 `CAEUR1` 与已正常的 `CATRAN03`），并补齐科技油井全 6 剧场废墟贴图（新增 `CAOILD_RUBBLE_{ubn,des,lun}.png`）。
  - **修复 `building_rubble.gd` 运行时解析与帧数判定**：修正剧场缩写映射（`NEWURBAN → ubn` 等全 6 剧场显式查表，避免 `.left(3)` 将 `NEWURBAN` 截成 `"new"`）；将废墟解析与 `building.gd` 对齐（优先 `RA2Art.allied_finale_site`，再按 `GameData.get_building(id).art_id` 回退 `id`，修复 `ALL01_CASANF06/07/08`、`ALL01_CALAB`、`ALL01_CARUS05` 与雪地关建筑被毁后不显示废墟）；将废墟帧门槛由 `count >= 6` 收严为原版第 4 可见帧（有阴影 `count >= 8`、无阴影 `count >= 4`，固定帧 3），防止 `CATIME01`/`CAOUTP`/`CAEURO05` 等 6 帧无废墟建筑被毁后原地残留完整建筑贴图。
  - **验证范围**：全仓库 465 张 SHP/建筑图集像素复检确认 **0 张残留花屏**；Godot 4.7.2 无头重新导入退出 0；隔离无头实机读入玩家 `slot3.itsave` 专项验证 **12/12 通过**（`CASANF02` 废墟基础纹理 7059 像素与 2× 细节页 28064 像素均 0 洋红/0 亮绿噪点、`CASANF06 → ALL01_CASANF06` 解析通过、`CATIME01` 拦截通过、`NEWURBAN → ubn` 油井废墟通过），`oil_footprint_regression` **136/136 通过**，`yr_death_regression` 全部 **8/8 废墟断言通过**（全套 144/150，余 6 项为既有的 `INIT` 逃兵名册与 `debris` 落地基线差异，与本次改动无关）；有头实机窗口读档观感待玩家试玩确认。

- 修复全部 5 关《尤里的复仇》战役（盟军 01/02/07、苏军 01/07）的播片、镜头导览与战中语音/脚本不同步问题：
  - **盟军 01《时间流逝》开场同步、防抢镜与语音修正**：为 `A01_P01E` + `a01_p01.wav`（14.02 秒）接入逐句时间轴同步回调，按原图航点依次切镜并临时揭雾/脉冲高亮（`0.0s` 金门大桥 `DW` → `4.0s` 时光机 `P` 闪烁 → `6.3s` 播 `CameraSwitch` 切至西南发电厂 `R` 闪烁与雷达提示 → `10.2s` 回到玩家基地 `O`）；简报结束或跳过后不再触发 `0972981c`/`0b0246cc`/`0b022dec`/`08a8e55c` 的回跳与同帧镜头闪切，并阻止 `0c077bcc` 鹞式战机触发器在玩家接管控制约 3 秒后强行抢走镜头（保留两架战机按原图出击）；移除供电完成 `begin_charge` 错播的时光机受袭告警 `xa1ev06.wav`（仅留给 `097d02cc` 真实受袭触发），并修复玩家攻击发电厂触发 `0617d71c` 误调好莱坞白名单导致 `xa1ev05.wav` 静音的问题。
  - **全 5 关共用 CG 播放器统一收口**：在 `hollywood_film.gd` 中将全部非回放战役 CG（覆盖全 5 关共 19 段影片，含战中雷达片与 `A08_F00E`/`S08_F00E` 通关结局片）统一纳入 CG 音频静音与 EVA 抑制组，统一启用 `1.0 / Engine.time_scale` 倍速保护（修复 `S07_P02E`、`S08_F00E`、`A08_F00E` 等倍速下加速跑飞），并将折叠雷达兜底小窗与跳过按钮扩展至全部战中雷达小窗（含 `S01_P01E/P02E/P03E`、`S07_P02E`、`A01_P02E/P03E`、`A02_P03E`）。
  - **盟军 07 语音串行防叠音与苏军 01 登陆简报切镜同步**：将盟军 01 与盟军 07 专有语音统一接入 `Ra2Sfx` 同帧互斥、音乐压低与 CG 暂停机制，盟军 07 `speech()` 改为串行队列播报（消除开场 `0e6533ec` 压音及超武侦测/嘲讽并发叠播）；为苏军 01 `S01_P01E`（19.52 秒）补齐三段镜头同步（`0.00s` 时光机高亮 → `4.45s` 恶魔岛 → `11.45s` 登陆滩头），并借共用 CG 静音组避免播片期间舰队提示插嘴叠音。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 `yr_opening_live` 全 5 关开场回归（盟一自然/跳过 4 段镜位误差 ≤0.0005 px、静音/零叠音/战机不抢镜，盟七自然、苏七自然/跳过、苏一跳过、盟二跳过均 exit 0）、`allied_first_playable`（`--power-sequence` 39/39 + 冷读 5/5、`--new-sequence-mainline --retail-transition --last-past` 85/85 + 冷读 3/3、`--power-loss` 25/25、`--last-pre` 40/40、`--map50-rescue` 25/25、`--cold-map65` 3/3）、`time_shift --media`、`allied_finale_playable`（主线 105/105、`--branches` 77/77）、`head_games`（全部 4 段 CG 断言通过）与 `cg_collection`（`--allied-finale-replay` 30/30、`--chapter-order` 43/43）；有头实机窗口观感与扬声器混音待试玩确认。

- 将全仓剩余 7 张高桥遭遇战地图（`yr_amazon`、`yr_bayopigs`、`yr_grinder`、`yr_pacific`、`yr_potomac`、`yr_seaofiso`、`yr_unrepent`，共 21 座高桥，连同既有好莱坞与丘陵合计全部 9 张高桥零售图）统一接入 3 车道立体高桥分层系统：
  - **3 车道桥面与原版平直高桥对齐**：底层切换为重烘后的 `*_bridge_ground.png`，高桥独立绘制在 `DepthLayers.BRIDGE_DECK (-3701)` 层并展开对称 3 车道（告别旧版 1 格宽独木桥堵车），跨水高桥按原图两岸 +4 格高差采用 `deck_rise = Vector2.ZERO` 平直严丝合缝衔接桥头与 `yr_unrepent` 中间共用桥墩（保留 `yr_all02umd` 与 `yr_hills` 既有立体爬坡立交），支持 `yr_unrepent` 双段中墩连续直穿与 `yr_seaofiso` 桥下岸边陆军穿行；断桥坍塌统一精确结算 3 车道桥面单位坠毁并保护桥下舰船与陆军存活。
  - **修复桥下舰船立体遮挡与全宽 `BEHIND` 提示**：修正 `battle.gd` 桥下舰船深度计算误读已压低 `u.z_index` 导致沉到地面 `-4000` 以下的问题（改为使用原始正深度 `z`，恒落在 `-3899 ~ -3740`，真正从笔直高桥洞底穿过不再浮于桥面），并取消旧 1 格宽 `near_deck` 对立交桥 3 车道外侧舰船 `BEHIND` 四箭头的误覆写，断桥缺口或离桥时准确清除提示。
  - **验证范围**：Godot 4.7.2 无头隔离回归通过新增 `tests/high_bridge_overpass_regression.tscn`（93/93，覆盖 7 图全部 21 座高桥 3 车道逐格、3 车灰熊编队常规点击过桥、桥下舰船穿行、桥下陆军穿行、双段中墩直穿及断桥/修复）、`tests/bridge_indicator_regression.tscn`（24/24）、`tests/hills_bridge_layers.tscn`（通过）、`tests/hollywood_campaign.tscn --bridge-orders`（通过）、`tests/five_mission_parity_regression.tscn`（主用例 62/62 + `--bridges-deep` 11/11）及 `tests/all_map_slope_audit.tscn`（50 图 / 39 原图 0 失败）；授权有头实机 4 图抽拍（`.validation/high-bridge-overpass-20261130/grid_4overpasses_final.png`）已肉眼确认 `yr_bayopigs`/`yr_amazon`/`yr_unrepent`/`yr_seaofiso` 直桥贴合、3 车并排压在桥面之上、驱逐舰压在桥面之下半探出桥洞并显示全宽 `BEHIND` 四箭头；实战遭遇战长局大编队混战手感仍待试玩确认。

- 修复盟军 02《好莱坞梦一场》开场部队回收厂（`YAGRND`）动画与实景演示异常：
  - **修复回收厂本体动画与图层遮挡**：对照原版 `artmd.ini`（`LoopEnd` 开区间），将 `YAGRND` 全部 6 个剧场的 `activeanim` 由错误的 2 帧循环（`0..1` / `49..50`）修正为单帧静姿（`0..0` / `48..48`），彻底消除待机时机械臂高频抽搐；将原版 `IdleAnimZAdjust=-50` 的中央旋转核心 `YAGRND_A` 移至顶层并去掉冗余阴影，待机仅绘 `idleanimtwo` + `idleanim`、工作态仅绘 `specialanim` 并跳过冗余本体底图，消除三层重叠黑影与穿模。
  - **补全开场实景演示与居民平滑进厂**：将原图 `0462733C` 生成的 `CIV2` 直接接入 1 号回收厂演示队首（2 秒后入厂），在 `A02_P02E` 播放期间持续推进排队与补位，不再让居民原地罚站；`ResidentQueue` 改为每帧平滑走入回收厂内部后触发 48 帧粉碎机械臂动画、火花闪光、`+$100` 飘字与音效，消除厂门外原地蒸发；`A02_P02E` 播完切入 `cevau54` 介绍尤里复制人时，镜头按原图 `091B6F3C` 自动切至 `[133, 79]` 的尤里复制人位置。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 `yr_opening_live`（自然开场与跳过，实测 `grinder_demo=true`、`yuri_cam=true`）、`hollywood_campaign`（`--walk` 32/32、`--opening-only --write-briefing` 28/28、`--cold-briefing 1/2/3` 全绿，`--building-animation-audit` 核实 `YAGRND` 健康/受损逐层帧区间与显隐）及 `yuri_buildings_and_contacts_regression`（211/211）；有头实机窗口观感与混音待试玩确认。

- 支持工程师对已探索战争迷雾中的建筑残影下达占领／维修指令，且行进中途目标退回迷雾不再中途取消：
  - **零泄密迷雾残影交互**：`FogBuildingMemory` 仅按最后一次亲眼观测到的状态记录残影占地与工程作业图标（`enter` / `repair`，旧存档缺省兼容）；选中盟／苏／尤工程师悬停或右键点击（及使用工程师技能 W、Shift 队列）已探索迷雾中的敌方建筑、中立科技油井、断桥维修小屋或破损中立民房残影时，均显示对应进入／维修光标并按记忆位置出发，未探索黑幕或非工程师单位保持不可交互。
  - **到场照亮确认与安全兜底**：工程师行进途中若目标从实时视野退回已探索迷雾，不会中断占领指令；一旦己方视野重新照亮目标点，自动核验现场真实可见建筑是否存活、合法且与原意图一致（例如原目标在迷雾中已被卖掉／摧毁，或已被己方抢先占领为残血建筑时自动取消并停下，不泄密也不白白消耗工程师去修血）；若目标点被裂缝产生器或间谍重新盖回未探索黑幕、或抵达时仍无实时视野，则立即取消，绝不在无视野状态下盲占领。
  - **验证范围**：已通过 Godot 4.7.2 无头隔离存档回归 `fog_engineer_capture_regression`（46/46，含 RA2／扩展双模式、未探索拦截、残影右键与 W 技能占领、中途丢视野续行、迷雾卖建筑不泄密、抢占残血不误修、重盖黑幕取消及 Shift 排队存读档恢复）、`fog_building_memory_regression`（54/54）、`fog_rules_regression`（582/582）、`engineer_bridge_command_regression`（528/528）与 `oil_footprint_regression`（136/136），以上 5 组均零失败、零脚本报错；有头实机窗口光标观感与手感待试玩确认。

- 修复战役资金箱（盟军 02《好莱坞》、苏军 07《首脑游戏》、盟军 07《脑死》）与肉鸽远征支线「黑匣子」缺少碰撞体积感的问题：
  - **实体碰撞与等距立体渲染**：新建共享模块 `CrateVolume`，为地面资金箱与未拾取黑匣子补齐真实 `StaticBody2D` 碰撞核（障碍层 `collision_layer = 4`、`SOLID_RADIUS = 13px`，不阻挡寻路、不可拾取单位/敌军不会再像空气一样穿模直穿箱心），改为世界等距直立空间按 `WORLD_SCALE = 1.25` 随镜头真实缩放，补齐贴地柔和阴影（`Iso.shadow`）、接地等距底座菱形框、鼠标悬停高亮及 `DepthLayers.entity_z` 前后遮挡（不再飘在所有单位与建筑头顶上；迷雾外黑匣子仍保留可见引导，携带态关闭地面碰撞并悬于携带者上方）。
  - **外缘接触即时拾取与视听反馈**：统一按箱体接触半径（`22px`）+ 单位半径（`u.radius`）判定拾取（战役资金箱兼顾同格兜底，修复坦克/步兵车身已压上箱子边缘却因圆心仍在相邻格而无反应的问题；远征黑匣子接触半宽由 `14px` 对齐至 `22px`，并将地面 `150px` 误导大圈收束为 `58px` 轻淡定位环），并将《首脑游戏》（原 `0.5s` 节流）与《脑死》（原 `0.12s` 节流）资金箱检测提前至每物理步即时响应；两类箱子拾取均补齐原版 `Bonus` 音效与地面接触拾取波纹脉冲（保留战役资金箱原版金色 `$` 动画与既有存档兼容）。
  - **验证范围**：Godot 4.7.2 无头隔离回归通过专项 `tests/crate_volume_regression.tscn`（17/17，覆盖实体碰撞防穿模、相邻格车体边缘单帧即时拾取、等距深度、黑匣子携带/放下碰撞切换）与 `tests/allied_finale_playable.tscn`（105/105），`tests/expedition_field_missions_regression.tscn` 中全部黑匣子断言全通过（154/155，仅 1 项无关的 `fuel` 前哨站既有基线失败）；有头实机画面遮挡观感与音效听感待试玩确认。

- 默认锁定单机 SLG 模式「战区指挥」并补全醒目锁定标记，改为仅可通过后台 GM 开启：主菜单「战区指挥」按钮默认显示暖琥珀高亮锁图标、暗金描边、斜向封锁暗纹、右上角骑边「已锁定」挂锁徽章角标与琥珀色副标题（不遮挡按钮标题并禁用点击），直接打开战区场景时顶栏同步显示「已锁定」胶囊标记、左半大地图画布覆盖半透明封锁遮罩与居中挂锁水印、右侧显示锁定门禁；在主菜单「后台 → GM 控制台」顶部的「模式开关（GM）」区勾选「开启『战区指挥』SLG 模式（默认锁定）」即可在本局运行期解锁主菜单入口并清除全部锁定标记，同时启用后台快捷进入按钮，取消勾选可随时重新锁回并恢复标记，重启游戏默认恢复锁定（不改动既有战斗存档结构与局外养成存档）。已通过 Godot 4.7.2 无头隔离回归 `tests/warzone_slg_regression.tscn`（73/73 通过，退出码 0，stderr 空，覆盖默认锁定、主菜单与战区界面锁定标记/角标位置、后台 GM 开启解锁清除标记、完整 SLG+RTS 战损回写闭环及重新锁定恢复标记）与 `launch_game.ps1 -PrepareOnly`（6/6 导入与 4/4 启动核对通过）；有头窗口下的实机视觉排版与观感待实玩确认。

- 完成已移植 5 关《尤里的复仇》战役（苏军 01《时空转移》、盟军 01《时间流逝》、盟军 02《好莱坞梦一场》、苏军 07《首脑游戏》、盟军 07《脑死》）与 Steam 零售原图的三批原版对齐补全：
  - **资金、难度差、科技权限与战场预置**：`yr_hollywood` 初始资金修正为 15000（困难 -5000），`yr_head_games` 修正为 10000，`yr_allied_finale` 补齐简单 +5000 / 困难 -5000 与 `FreeRadar=no`（建成并供电雷达前小地图离线且隐藏雷达标记）；`YAPOWR` 基础电力恢复原版 150 且仅在好莱坞局部覆写为 300；补齐 `yr_allied_finale` 美国可建法国巨炮、禁造谭雅/鲍里斯及尤里车厂生产 `SMIN`，补齐 `yr_head_games` 放行辐射工兵 `DESO`、禁造三英雄/超时空/船厂及按 `ForbiddenHouses=Player` 限制盟/尤工程师与盟军警犬（保留复制中心可占领特许）；修正 SOV07 尤里城堡为 5000 血 `concrete` 护甲、`CAPARS04/06` 为 1000 血、`YAGRND` 无逃兵（`Crewed=no`）并补齐西翼空指部 4 架预置盟军入侵者战机 `ORCA`。
  - **局部 INI 覆写、北极熊、中文字幕与原图地表焦痕**：补齐 SOV01（`NAPOWR` 250 电、`YAPPET` -675 电、`YTNK` 防空 100 伤与 20/16/12 ROF、`CBLC` 速度 3、`DNOAA` 速度 10、`MinLowPowerProductionSpeed=1.0`）与 ALL01（`YAPPET` -1000 电、`GTGCAN` 100 格视野、`CAPOWR01..08` 6 格视野且不可变卖、`ORCA` 175 血、`DRED` 飞弹 20 伤且被动索敌、`APOC` 50 伤/10 格射程/ROF 80、`CBLC` 速度 4、核弹辐射强度 100、`MinLowPowerProductionSpeed=1.0`）原图局部数值；为 ALL07 提取并烘焙 4 只原版北极熊 `POLARB`（328 帧原画明暗 SHP + 2× 细节页，并补齐跨进程冷读白名单兼容）；实听实看补齐 ALL07 `A07_F00E`（15 条）、`A07_P01E`（5 条）、`A08_F00E`（23 条）逐句时间轴中文字幕；导出并挂载 SOV01（36 处）、SOV07（59 处）、ALL07（4 处）原图 `[Smudge]` 地表焦痕层。
  - **分房敌方经济、`NodeCount` 基地重建、敌方国家对齐、单关细项与普通斜坡立体机制**：为 ALL01/ALL02/ALL07 启用独立分房资金账本并锁定战役国家归属（`ally=Americans`、`enemy=YuriCountry` 含旧档兜底，修复 ALL07 尤里兵营生产 `YENGINEER` 被残留默认美国 `ForbiddenHouses` 误拦及尤里载具车组逃生阵营错判），按原图 `NodeCount` 为 ALL02/SOV07/ALL07 接入每房单槽位自动重建，为 ALL07 补齐 `AISlaveMinerNumber=2` 奴隶矿车自动补造、分房科技等级（`Yuri2` TL11 vs `YuriCountry`/`Yuri3` TL10）与 3 条 `[54,0]→[11,11]` 基地周边区域警戒语义；为 ALL02 补齐 `[CIVA]` 与 `TotalAITeamCap=40` 敌军编队上限；补齐 SOV01 播片中途存读档自动续播（五关开场播片冷读全通）；在 `NativeMaps`、`PathService` 与 `Unit` 接入 21 型斜坡四角高度、普通斜坡通行边规则、载具爬坡视觉俯仰与 2 级高差实体台地直射通视阻断（桥格与空军/高抛/导弹/心灵武器放行）。
  - **全仓 39 张零售移植地图斜坡重投影与 23 组崖壁竖向拉伸清零**：定位 `bake_native_slopes.py` 在高差对角差 `c - a ≈ 2.0` 处触发单扫描线拉伸奇异带，加入自适应多半径平滑核重采样消除 3 张战役图全部 23 组 / 104 格告警（`yr_all02umd` 65 格、`yr_sov07` 62 格、`yr_all07smd` 4 格，桥底与南岸保护区零触碰）；同步将全仓其余 31 张含坡零售遭遇战/远征地图（覆盖六大剧场，32,012 个坡格 + 道路斜坡路缘，共 42 张 PNG）升级为原版四角高度立体斜坡重投影（带桥 11 图同步重烘 `_bridge_ground.png` 并逐像素保桥叠回 `_terrain.png`，同时收敛 `cliff_edges` 避免垂直悬崖岩壁亚阈值拉丝；3 张零坡图保持原样），全仓 54/54 张地形与桥底 PNG 均达成 0 review / 0 regression，且经授权有头实机 6 剧场抽检与 23 组修前/修后同机位目测通过。
  - **验证范围**：Godot 4.7.2 无头导入零报错；隔离无头回归通过专项 `five_mission_parity_regression`（主用例 53/53 + ALL07 冷读 1/1、7/7 + SOV01 播片冷读 2/2、3/3 + `--bridges-deep` 11/11：ALL02 全部 6 座高桥 × 3 车大编队常规点击上下桥 6/6 及 SOV07 低桥双向过桥+桥下水路连通），并复跑通过 `allied_first_playable`（30/30）、`hollywood_campaign --bridge-orders`（14/14）、`head_games`（`--cloning-vats` 24/24、`--sites` 0 失败、`--house-economy` 15/15、`--routes` 13/13）、`allied_finale_playable`（主线 105/105、`--enemy-ai` 43/43、`--ai-id-matrix` 25/25、`--third-ai` 54/54、`--parallel-construction` 66/66、全部 4 组冷读：开场间隙 5/5+5/5、空降飞行 8/8+4/4、超武 57/57+4/4、AI 队列 37/37+4/4）、`country_regression`（1597/1597）、`cg_collection --allied-finale-replay`（30/30）、`check_native_terrain.py`（3 图全部 0 review / 0 regression）与重烘后 `all_map_slope_audit`（50 张图 / 39 张原图 0 失败）。经授权有头窗口实机同机位核对修前（`.validation/five-mission-visual-20261130/`）与修后（`.validation/five-mission-visual-20261130-after/`）全部 23 组对比拼图，确认竖向拉伸条纹已全部消除且桥面零串改，并实机肉眼验收 `POLARB` 白熊与 2× 细节页、ALL07 片头字幕与离线雷达、SOV07 西翼 4 架停靠 `ORCA`（同步修复首轮离坪问题）、三关 Smudge 及好莱坞普通斜坡坦克俯仰对比；五关完整人手长局自然通关手感留待实玩确认。

- 完成针对 6 房湖岛重压存档（约 330 单位、260 建筑、5 家 AI）的 7 项通用战斗底座减量优化（S1–S7，不降低画质、单位规模、15 Hz 物理目标或单渲染帧 1 步上限）：
  - **单位与进阶技能热链**：`Unit._physics_process` 稀疏状态键分段守卫、`LocalTraffic` 地面步兵免拥堵查表（`_congestion_blocker_ahead` −61.9%）、`progression_expansion` / `progression_expansion_2` 常量表与 AI 无技能单位短路（`Second.tick`/`eligible`/`get_skill` −95.2%，`AlliedAbilities.alive` −27.3%）、`UnitLogistics.tick` 外层跳过普通陆/海单位（−82.6%）、`_tick_buffs` 空表短路（−98.6%）、`_slide_across_bridge_layers` 与 `_traffic_collision_exceptions` 去重与立交桥按需记录（`_record_overpass_move` −99.9%），以及 `Battle.actor_visible_to` 潜航缓存与单键快路（`NavalContact.submerged` −98.0%）。
  - **迷雾重建与建筑/选址/小地图**：`FogOfWar` 改为移动单位直画 + 静止单位两步小图缓存、复用掩码图像池、拆分单位/建筑遍历并复用静止 `_scouts` 字典、同盟相同视野保留主观察者 `HeldSightLeases` 增量过期并收紧同帧重建边界（`FogOfWar.rebuild` 含子耗时由 13.72 降至 9.85 ms/f，−28.2%）；`Battle.build_spot_ok` 改用邻域查表（单次 self −30%）；`Building._process` 与 `AlliedAbilities.tick_actor` 稀疏状态短路、炮塔索敌 `_valid_weapon_target` 按域/距离/阵营前置过滤（−68.9%）；`MiniMap._draw` 外提房色判定、`airport_dock.from_art` 缓存静态停机锚点。
  - **验证与实测**：无头隔离回归已通过 `timed_congestion_regression`（74/74）、`progression_alloc_regression`、`core_idle_regression`、`expansion_dispatch_regression`、全部 6 组迷雾回归（含 `fog_rules_regression` 582/582）、`building_animation_regression`、`allied_abilities_regression`、`minimap_ore_cache_regression`、`airport_approach_physics_regression`（`defense_fire_regression` 712/716，4 项 `GTGCAN` 友伤规则变动与本批无关）。在 `v0.35` 尤复速度 3 同源无探针背靠背 ABBA（15s 窗、关闭自动存档与 Auto W）中，1.5× 主压力档两对均同向改善（FPS `9.86 → 10.23`、均帧 `101.44 → 97.78 ms`、P50 `98.35 → 93.27 ms`、P95 `142.95 → 140.05 ms`、实际物理步同步提升 `148.5 → 154.5`）；1× 档因首场同机背景负载骤降波动（70.97 vs 92.60 ms）跨对未证稳定整帧提速（平稳后对 `B2 vs A2` 为 `11.25 vs 10.80 FPS`、P95 `127.70 vs 133.69 ms`）。当前仍远未达 1× 60 FPS / 1.5× 30 FPS 全画质目标，且未做有头实机窗口验收。
- 对齐《红色警戒3》战场血条配色并精简护盾文字显示：战场单位与建筑的世界血条统一改为红警3 绿/黄/红三段血色（按 `>2/3` 绿、`≤2/3` 黄、`≤1/3` 红，不再按阵营涂装填色；敌方保留白色细描边，与底部选中面板及图标血条视觉一致）；战场头顶护盾仅保留青蓝色盾条（铁幕/力场/救援等非耐久防护保留青蓝空心框），不再显示“护盾”“防护中”汉字及头顶护盾数字，百合子灵能护盾倒计时改为紫色纯秒数（如 `5s`）；底部选中面板同步去掉“护盾”汉字前缀，直接以青蓝色展示当前/上限数字（悬停仍可查看护盾来源明细）。已通过 Godot 4.7.2 无头隔离回归 6 组共 15,175 项检查（`shield_catalog_regression` 221/221、`mirror_shield_display_regression` 169/169、`tank_shield_regression` 144/144、`world_health_batch_regression` 14,561/14,561、`world_hud_batch_regression` 2/2、`water_relay_regression` 78/78，均 exit 0、stderr 空）；有头窗口实机视觉观感与多缩放排版待实玩确认。
- 将战场默认 1 倍速由《红色警戒2：尤里的复仇》速度 4 档（每现实秒 30 规则刻）调整回速度 3 档（每现实秒 20 规则刻，`BattleClock.NORMAL_TICKS_PER_SECOND = 20.0`），玩家可选倍速（×1 / ×1.25 / ×1.5 / ×2 / ×3）仍在此基础上相乘；存储基准（15 规则刻/秒）、物理步目标频率（15 Hz、单渲染帧最多 1 步）、单位移动档案、生产倍率、导弹积分、伞兵下落、超武规则与存档格式均不变。正常供电单设施下，发电厂约 6.3 秒、战车工厂约 15.75 秒、动员兵约 0.79 秒、美国大兵约 1.58 秒；10 格直行灰熊约 4.64 秒、美国大兵/动员兵约 12.50 秒。已通过 Godot 4.7.2 无头隔离回归 7 套共 1,569 项检查（移速 284、倍速设置 22、导弹装填与飞行 60、伞兵 32、超武伤害 287、闪电风暴 265、自然墙钟实测 619，均 0 失败、主进程退出码 0、stderr 空；注：`lightning_storm_regression` 末项子进程冷读日志中存在与本次时钟无关的既有预加载报错）；实机手感与新基准下的全画质性能复测待后续确认。
- 修复肉鸽远征路线卡「战场情报」绿色敌军预览：
  - **补全载具炮塔与朝向/裁切**：`GreenModel` 改为叠加绘制独立炮塔（`HTNK_tur`、`HTK_tur`、`TTNK_tur`、`APOC_tur` 等，遵循 `draw_offset` 并走 2× 双倍贴图与 SHP 细节页），统一采用前右 3/4 朝向并按车体+炮塔的合并可见包围盒居中适配预览框，解决犀牛/天启/磁能/防空履带车无炮塔以及步兵因透明画布过大被缩成小点的问题。
  - **修复预览区排版**：为情报预览加独立暗色雷达底框，单位名称与数量（如 `犀牛坦克 ×8`）改为单行不折行居中显示，多兵种改用 `HFlowContainer` 自动换行，满级 10 级「两批敌军并列比较」左右两栏改为 `SIZE_EXPAND_FILL` 等宽分栏。
  - **修正波次与精英标记口径**：`defend`（坚守战线）的绿模型预览与黑匣子情报统一改走 `Campaign.defense_wave`，与实战增援一致；9 级「标记精英战术」改为直接在受强化的单位卡上显示金色边框与「精英」角标，底部展示对应精英战术摘要，不再错误拼接「黑匣子情报」。
  - **验证范围**：Godot 4.7.2 无头隔离存档通过 `expedition_pool_research`（204/204）、`expedition_defense_regression`（35/35）与 `expedition_income_regression`（55/55）；实机窗口视觉观感待实玩确认。
- 重调肉鸽远征全部 36 件持续藏品的稀有度分层与品级抽取权重：补齐全部藏品显式 `rarity`（消除旧版 25 件藏品靠价格阈值兜底并缺失详情页「XX藏品」前缀的问题），按强度与定位重排为 **普通 4 件（权重 1.00）**、**优质 6 件（0.85）**、**稀有 10 件（0.65）**、**史诗 7 件（0.40）**、**传说 8 件（0.15）**、**典藏 1 件（章末 1% 独立掉落）**；6 件「究极构筑」升为传说（保留第 16 关起商店首刷末格与章末首领保底逻辑），扩编委任状、联合作战名册、岔路寻珍罗盘升为史诗，桥头调度站、警戒授权、战地接驳令调至史诗，全部组合类与高阶单位专属藏品升至稀有，军需暗线地图升为优质、军需议价函调至优质，保持全部商店原价与战斗效果不变。已通过 Godot 4.7.2 隔离存档无头回归 4 组共 1279 项（`expedition_relics_regression` 875/875、`expedition_reward_level_display_regression` 80/80、`expedition_final_builds` 34/34、`expedition_shop_pricing_regression` 290/290，均零失败、零脚本报错）；实机长局掉率体感与界面色感待实玩确认。
- 优化远征营地「军团」页编队面板排版：「本关出战」与「预备兵种」由左右分栏改为上下全宽分栏，「预备兵种」由单列竖排改为横向多列网格（1600×900 下出战 4 列、预备最多 6 列，窄屏 ≤1024 自动收束至 ≤2 列），同时同行卡片等高、头像垂直居中，避免预备兵种增多时一直向下拉长页面；拖放互换、点击互换、拖回预备栏及单卡 `− / +` 出战人数调节逻辑不变。已通过 Godot 4.7.2 隔离存档无头回归 `expedition_roster_ui_regression`（192/192 通过，覆盖双向拖放/点击互换、读档持久化、6 种预备横排与 800×600 至 2560×1440 五档分辨率越界检查）；实机窗口视觉观感待实玩确认。
- 隐藏战场单位血条左侧的世界 Buff 图标行（含已部署收割机甲炮台），仅保留超时空恢复倒计时；Buff 实际计算效果、左下角「Buff / 状态」栏与「被动与天赋」详情弹窗里的状态列表保持不变。已通过 Godot 4.7.2 无头隔离脚本验证 4 项（无超时空倒计时时不绘制且不查询 Buff 图标、有超时空倒计时时仅绘恢复倒计时、真实单位 `buff_entries()` 与左下角 HUD Buff 栏芯片填充正常）；实机战场观感待实玩确认。
- 完成全部 111 个尤复单位与 66 座尤复建筑对《红色警戒2：尤里的复仇》原版规则（`rulesmd.ini` / `artmd.ini`）的逐项一致性修复：
  - **自带回血与老兵/精英体系**：恢复天启坦克、基洛夫空艇、武装采矿车、超时空采矿车、辐射工兵、巨型乌贼、狂兽人、尤里改、精神控制车、镭射幽浮 10 个单位的原生自动回血（`SelfHealing=yes`）；修复狂兽人、狂风坦克、盖特坦克、磁电坦克、镭射幽浮无法获得经验升级的问题并移除尤里两栖运输艇多余的升级许可（`Trainable=no`）；补齐病毒狙击手（`VirusgunE` 16 格射程 / ROF 80）、狂兽人（`PunchE` / `SmashE`）、磁电坦克（`MagneticBeamE`）、镭射幽浮（`DiskLaserE`）的精英武器，修正狂风坦克精英炮 `ATGUNE` 为双发（`Burst=2`）、雷鸣潜艇主/精英鱼雷改用原版 `APSplash2` 弹头且精英版为 60×4 四联发（`BoomerTorpedoE`）。
  - **建筑供电、占领与科技前置**：修正盟军/尤里船坞低电不停机（`Powered=false`），心灵感应器、心灵控制塔、基因突变器、心灵控制器与心灵信标恢复低电停机（`Powered=true`）；恢复遭遇战中尤里建造场、生物反应炉、尤里兵营、战车工厂、作战实验室、心灵感应器与科技前哨站可被工程师占领（`Capturable=true`）；核子反应炉建造前置修正为需苏联作战实验室（`NATECH, NACNST`）；展开态奴隶矿场（`YAREFN`）补齐间谍渗透偷钱，尤里复制人、心灵控制塔与心灵信标补齐识破间谍伪装（`DetectDisguise=yes`，建筑断电失效），尤里复制人补齐同型免疫（`TypeImmune=yes`）。
  - **武器、弹头、碾压、IFV 乘员与视野**：夜鹰直升机主/精英机炮补齐对空（`QuadShell.AA=true`）；谭雅改为不可碾压（`Crushable=no`），补齐病毒狙击手/尤里复制人/尤里工程师可碾压及奴隶矿场/尤里运输艇可碾压步兵，并修复单位生成首帧 `crushable` 未初始化问题；磁电坦克磁力光束补齐 3 格最小射程；尤里改心灵震爆弹头修正为不伤友军（`AffectsAllies=no`）且衰减下限 `0.85`；补齐 5 个尤里主战弹头与霸王龙弹头的 `Wall/Wood=yes` 拆墙能力；补齐尤里 5 种步兵与 3 名好莱坞中立英雄进入多功能步兵车（`FV`）的 `IFVMode` 专属炮塔切换；修正狂风（1.5）与神经突击车（1.1）建造工时倍率、科技前哨站护甲/视野/自卫导弹 `HoverMissile`、`IonWH`/`SSAB`/`PTROOP`/`CLEG`/`DOG` 及盟苏 53 个单位统一按 `55 px/格` 换算视野。
  - **特种机制与底层规则表补全**：心灵控制塔抓取冷却修正为原版 `ROF=100`（6.67 秒，闲置待机时敌入即抓，不再空转进冷却）；神经突击车混乱毒气作用半径由 2 格扩至原版 `CellSpread=3`（3 格 = 165px）；镭射幽浮 `DiskDrain` 补齐对敌方防御武器建筑（光棱塔、磁暴线圈、心灵控制塔、盖特机炮等）的吸取瘫痪与离线释放控心；心灵控制器对建筑的冲击波伤害改按原版 `DominatorWH` 护甲克制（混凝土 6%、木/钢 100%）与距离衰减结算，不再无视护甲一发秒杀混凝土建造厂；尤里改心控建筑改为严格遵循原版建筑默认免疫规则（仅原版声明 `ImmuneToPsionics=no` 的 38 座建筑可心控，6 座超武、心灵控制塔、奴隶矿场、复制中心、矿石精炼器、工业工厂、间谍卫星、战斗碉堡、围墙与科技前哨站等 18 座建筑恢复心控免疫）；生物反应炉（`YAPOWR`）在步兵进驻、撤出或阵亡时立即刷新电力读数；磁电坦克将敌方载具扔到深水或建筑正上方时移除 4 格搜救与回弹原地瞬移逻辑，改为直接摔毁；超时空传送仪选兵过滤 `Warpable=no` 单位；奴隶矿场 `SMIN` 补齐 `Parasiteable=no` 免疫恐怖机器人寄生；雷鸣潜艇 `BSUB` 补齐上浮平滑及 `Sensors=yes` / `SensorsSight=8` / `Cloakable=yes`，海豚 `DLPH` 反潜视野由旧 RA2 的 4 格修正为原版 YR 8 格；航空母舰大黄蜂舰载机 `HORNET` 补齐 `elite_weapon`（`HornetBombE`，80 伤 `ARTYHE`）与 `immune_to_psionics`，舰载机击杀经验回传母舰 `CARRIER` 并在母舰升级或放飞时同步军衔与 `HornetBombE`（同时核实零售地图 `all02umd.map` 确认阿诺 `ARND` 的 `TERMIGUN` 伤害 `75`/`SA` 本即原图覆写）；补齐 6 个尤里移动开火单位的原生 `OpportunityFire=yes` 元数据（保留现有走射操作手感）；尤里船坞 `YAYARD` 接入 `ProductionExit` 与 `NumberOfDocks=1`；科技前哨站防空导弹修正为原版音效 `SeawolfAttack`；同步补齐谭雅 `BuildLimit=1`、盟苏建造场 `UndeploysInto`、奴隶矿场 `Storage=20`，并把底层无前缀 `data/ra2/weapons.json`、`warheads.json` 中残留的 13 把武器与 6 个弹头统一更新至尤复规则。
  - **遭遇战尤里 AI 行为体检与补强**：修复尤里遭遇战 AI 因按 `refineries * 2` 期望矿车导致奴隶矿场无限翻倍造 `SMIN` 的经济死循环（改为按难度上限稳定维持奴隶矿场数）；修复 `additional_factory` 误判尤里无矿车导致永不扩建第二座车厂/兵营、以及扩建 `YAWEAP`/`YABRCK` 未做出口门道保护的问题；修复船坞 `train_navy` 因读取不存在的 `transport_capacity` 字段导致无武装运输艇（`YHVR`/`LCRF`/`SAPC`）降权失效、持续狂造 4~6 艘空船的问题（现普通地图限 1 艘、海峡/岛屿图限 2 艘且不再作为廉价赊账兜底）；补齐尤里 AI 旗舰（`TELE`）、主力坦克（`LTNK`）、防空载具（`YTNK`）、T2 心灵探测器前置分级（`NAPSIS`）及心控/磁电/毒气合理选兵评分（修复 `TELE` 5000 面板伤害垄断车厂、`YURI`/`YURIPR`/`MIND` 评分为 0 不被训练的问题）；补齐尤里 AI 低电时主动派闲置尤里新兵进驻生物反应炉补电、派 `YENGINEER` 占领中立油井与修断桥、船坞 `YAYARD` 建造与雷鸣潜艇 `BSUB` 岸轰巡航导弹寻位、间谍 AI 兼容 `YATECH` 渗透评估；升级基因突变器与心灵控制器 AI 选点为集群净价值评估（避开孤立低价步兵与友军/友方建筑误伤）。
  - **UI 响应与 6 组既有回归基线修复**：修复 `Battle.select_building()` 未立即广播选中信号导致代码选建筑后 HUD 按钮滞后、`HUD._refresh_selection_live()` 未在单位升级瞬间同步刷新底栏头像军衔徽章的问题；修复两栖运输艇（`LCRF`/`SAPC`）满载卸载仅扫单圈 `ring=[1.0]` 导致末批步兵卡舱的问题（参照 `YHVR` 扩为 `[1.0, 1.35, 1.7]` 三圈并保持不穿障碍校验）；并同步更新 `soviet_defense_regression`（兼容建筑 `EffectDetails` 按钮）、`country_regression`（隔离跨模式 `hero_builds` 计数）与 `yr_baseline_regression`（同步 `structure_queue` 战略核心货币与单卡多档科技树结构）。
  - **验证范围（已归档）**：Godot 4.7.2 无头隔离回归全部 14 组 + 3 场真实多分钟尤里遭遇战长局压测 **100% 通过（0 失败、0 报错）**：专项 `yr_parity_regression`（156/156）、3 场共 20 分钟长局模拟 `yuri_skirmish_soak`（18/18，覆盖 1v1 海岸、MCV 开局与多房 `HouseAI`）、`logistics_regression`（206/206）、`carrier_sortie_regression`（20/20）、`yuri_buildings_and_contacts_regression`（全通过）、`veterancy_regression`（124/124）、`soviet_defense_regression`（91/91）、`country_regression`（1597/1597）、`yr_baseline_regression`（578/578）、`yuri_skirmish`（101/101）、`allied_abilities_regression`（240/240）、`chaos_gas_regression`（全通过）、`elite_weapon_regression`（2488/2488）、`spy_infiltration_regression`（834/834）与 `field_commission_regression`（272/272）；前轮另已验 `spy_disguise`（46/46）。实机图形窗口观感、音频混音与人工长局手感仍待实玩确认。
- 肉鸽远征新增 3 位尤里阵营“好人”联络人（总数扩至 16 人，均按原 13 人全套规格对齐）：温室解毒师玛尔塔（救援胜利签发病毒狙击手与狂兽人兵营许可，信物「封蜡的玻璃药瓶 · 中和药雾」）、矿区机修长卡洛（签发盖特坦克车厂许可，信物「六孔铜套筒 · 压制齐射」）、磁轨引渡员伊莱亚斯（签发磁电坦克车厂许可，信物「缠铜线的指南针 · 磁极牵引」）。每人均含复古风格独立肖像、8 章双段口述、4 段信物再会、5 封周目来信与百科档案，并接入远征羁绊标签与美/苏己方兵营/车厂跨阵营生产许可。远征常规敌我阵营仍保持盟军/苏俄；三位新联络人赴约支援时可建立真实友军尤里基地参战，且不生产尤里复制人/尤里改。
- 优化战场小地图通讯头像排版，解决宽屏小地图将 1:1 联络人头像上下裁切（切掉帽顶/额头与下巴）的问题：改为在青色呼吸边框内等比完整保留 100% 肖像，两侧以柔和暗化的扫描线氛围底纹衔接，兼容独立肖像与 4×2 图集；已通过真实离屏 GPU 渲染截图逐一核验玛尔塔、卡洛、伊莱亚斯与林岚/格蕾塔对照及恢复后的小地图点位头像，并通过 `expedition_field_operations_regression` 1255 项与专项回归 211 项。
- 补全尤里全部 16 座建筑的完整逻辑、特效与双倍细节页：为全部尤里建筑及剧场动画层补齐 138 页 2× 细节页；补全心灵控制器（内外双圈瞄准、110 控心 + 385 冲击波伤害与紫电特效）、基因突变器（绿光毒云特效与友军狂兽人治愈）、心灵感应器（共享充能、825 探测波特效与敌军移动意图线）、力场护盾（220 瞄准圈、施放光环与受盾青色穹顶）的侧栏图标、提示与特效；放开坦克碉堡支持全部原版可进驻炮塔坦克并修复 HUD 提示；补齐心灵控制塔低电/被毁立即释放控心单位与捕获特效、部队回收厂 100% 返款与火花飘字特效（禁止误收任务 NPC）、复制中心建造动画与克隆光环、生物反应炉进驻供电特效、尤里建造场 HUD 收起基地车按钮与尤里船坞修船标记。已在隔离无头回归中通过尤里建筑与新联络人专项 185 项、尤里遭遇战全量、远征信物 1002 项及周目来信回归；实机画面特效观感、混音听感与长局平衡待实机试玩确认。

## v0.34 · 2026-11-30

- 新增单机 SLG 模式「战区指挥」（虚构世界《卡斯蒂尔走廊》大地图）：主菜单新增入口，包含 12 个手工战略节点、北线铁路走廊与南线矿谷绕行双路线、2 支独立军团、12 回合目标（夺下铁幕战区司令部并在补给连通下守住 1 回合），仅管理资金与补给两项资源。支持每回合战报（区分确认与估计情报、受袭预警与断供告警）、推进/驻防/整补/侦察/抢修断桥/战术撤离命令，以及事前显示预计战损与撤退风险的自动结算；关键交战可进入现有红警式 RTS 战场执行攻坚、守桥解围或撤离任务，战后将真实幸存单位、残血、老兵等级、敌军残余、断桥与补给线完整回写同一张大地图（断供不直接掉血但限制整补与前线生产，战场临时造兵不带出，主动撤退不等于战役失败）。已在隔离存档无头回归测试中跑通 56 项验证（含夺枢纽→断桥断供→解围修桥与 RTS 撤离双分支）；实机画面排版与长局平衡手感仍待实机确认。

- 修复盟军第二关好莱坞开场并压低交控与开局卡顿：机场短片结束后再播伊娃的机场指示，回收厂短片之后再介绍尤里复制人；通讯保留画面和中文字幕，跳过时一并停止，任务播报不再盖住简报。巡逻和基地守军改用地图原有单位组队，困难专属驻军仍保留，不再在玩家刚拿到控制权时集中刷敌。随后完成 11 项底层减量优化（预热开场车队图集、消除交控同帧双迷雾重建与中立对象无效迷雾计算、去除战役守备／矿奴出生时的无用全图寻路、消除敌军驻军与中立民房易主触发的冗余玩家 HUD 重建、守备选点去嵌套循环、围墙掩码改空间表 O(1) 查询、生产解锁状态改查己方建筑组、血条叠加层屏幕外粗剔除）：困难无头背靠背对照中，交控单帧由约 187–225 毫秒降至 98–115 毫秒，交控后 3 秒 1 倍速由 11.3–24.8 FPS 升至 30.3–36.0 FPS、1.5 倍速由 12.8–17.3 FPS 升至 28.0–33.4 FPS，同时全图 188 面围墙掩码对拍零差异、三难度开场与三个冷读档回归全通过；全画质实机声画与 1×／1.5× 帧率目标仍待后续继续优化与实机验收。

- 修复苏军第一关《时空转移》读档后，恶魔岛上未完工的心灵控制器和核子反应炉误用盟军蓝色的问题。重新读档即可恢复尤里紫色，同场盟军建筑仍保留蓝色。

- 战役区域哨兵和遭遇战指定防空哨改为围绕驻点索敌。它们会靠近警戒区内的敌人，进入武器射程后才开火；敌人跑出警戒区后，即使仍然打得到，哨兵也会停止追击并返回驻点。玩家按 G 原地固守和手动点名攻击不受影响。
- 游戏启动时，主菜单前的 Godot 标志换成《红色警戒 3：起义时刻》原版红色五星图标。战场加载界面不变。

- 修复苏军第一关《时空转移》部分尤里新兵在海岸追不到目标、一直不动的问题。它们会放弃够不到的目标，改打能接近的敌人；读取旧档也会重新判断。已用手动存档 2 的副本验证，原地卡住的 3 名新兵均恢复移动。

- 修复苏军第一关《时空转移》接管基地后矿车卡在不可通行地块的问题。矿车改在精炼厂外的可通行地面出场；读取旧档时，卡在原出场点的矿车会自动脱困。已用手动存档 1 的副本验证，矿车能采满、返厂卸矿，再出发采矿。

- 盟军大兵、动员兵、磁爆步兵、尤里复制人等有对应原版动作的步兵，停下时受伤会卧倒，可匍匐、卧射，脱离受击后起身。卧倒不提高射速；受伤变化由来袭弹头决定。修复病毒云没有对卧倒步兵造成三倍伤害的问题。盟军大兵主动部署仍会换机枪；尤里新兵、尤里复制人、尤里改的老兵装填加成，以及病毒狙击手的精英装填加成，按尤复规则生效。

- 主菜单和战场设置可分别调音乐音量和单位声音。音乐低档比以前更轻，拖动立即生效；单位声音包括单位语音和战斗音效，不会关闭任务播报。两项音量分别保存，设为 0% 只静音对应的一项。

- 战场上的军衔图标移到普攻冷却圈右侧；有多个冷却圈时放在最右一列旁边。没显示冷却圈时，军衔仍留在血条右侧。图标大小不变。

- 修复苏联防空履带车的鼠标卸载：单独选中载有步兵的防空履带车，等鼠标显示部署图标后，左键点车身即可让乘员下车。空车不会触发卸载。
- 战场配乐参考《红色警戒3：起义时刻》分段：小规模交火先转入紧张配乐，镜头内打成正面战斗才切到阵营战斗曲。不是固定第二波才响；战斗平息后也会回到紧张配乐。超级武器和胜利结算音乐仍可优先播放。

- 鲍里斯呼叫米格时，指示线改用自己的房色，不再画额外的红点。目标建筑按尤复原版规则叠加红色高亮，不再随等待时间变暗；空袭伤害和出动规则不变。

- 进入战场、读取对局存档或重新挑战时，会显示新的加载界面。每次从完整单位图册随机选一个单位，显示它的模型和名称；同一次加载不会换图。抽选与阵营、解锁和模式无关，也包括战役专属单位与子机。

- 舰艇被友舰持续堵住约 2 个游戏秒后，可以临时穿过友舰；两栖运输艇在滩头被己方地面单位堵住时也能脱困。脱离拥堵后恢复碰撞。已用《时空转移》的存档 1 副本验证三处堵点。

- 双击「启动游戏.bat」时，总进度仍按六个阶段计数。窗口会显示具体步骤，例如加载全局类名、创建自动加载脚本、扫描或导入哪个资源。导入前置与后置操作单独显示，没有进度数据时不显示百分比；最后分四步核对导入结果、错误日志、脚本类缓存和游戏运行版本。阶段结束后保留一行，无需重新扫描或导入时标为「无需执行」。

- 尤里的神经突击车开火时，会从车身向四周喷出尤复原版的红粉色气团。敌人互相攻击的判定不变。
- 病毒狙击手用病毒弹击杀步兵后，受害者会播放原版中毒死亡动画并留下三团绿雾。绿雾会持续伤害范围内未免疫的地面单位，己方也要避开；毒雾击杀步兵可继续生成新毒雾。存读档保留毒雾进度，不重复结算已发生的伤害。
- 默认 1 倍速以《红色警戒2：尤里的复仇》速度 4 为基准。单位按尤复基础移速行动，伞兵与超级武器使用同一规则时钟。
- 大规模战斗的全画质性能目标为 1 倍速 60 FPS、1.5 倍速 30 FPS。1600×900 湖岛重载首测，两档分别为 13.85 和 12.81 FPS，均未达标；尚未确认其他场景或更低后台负载下的表现。

## v0.33 · 2026-11-27

### 战场悬停

- 鼠标在可见的单位或建筑上停留片刻，光标旁会显示中文名，不必先选中。名称提示不会挡住点击，也不会暴露迷雾或伪装中的敌人。

### 自动施放

- Auto W 只在扩展卡确实需要检查附近敌人时才扫描，施放条件、检查间隔和手动 W 不变。已验证扫描次数减少，尚未确认整场帧率改善。

### 建筑摧毁

- 建筑被毁时，火球和烟尘会在原地播完，大建筑会从多个位置爆开，电厂保留专用爆炸。陆上建筑的爆点会在适合的地面留下永久弹坑；弹坑不影响通行或重建，存档后仍会保留。船坞不会在水面留下坑，出售和超时空抹除也不会留下爆炸痕迹。

### 战场语音

- 己方单位晋升时播放原版晋升提示音和 “Unit promoted”。矿车被毁也会播报 “Unit lost”；短时间内连续阵亡合并播报，任务消耗和附属弹体损失不会误报。单位自身的阵亡音效与战场播报分开播放。
- 间谍成功潜入后按结果播报，包括窃款、断电、窃取科技、取得新兵训练优势、破坏雷达和重置超级武器。己方遭窃款、断电或雷达破坏时会收到警报；空矿场不会误报资金被盗。工程师成功占领建筑、科技设施或修好桥梁也会播报。

### 建造与生产

- 红警2系建筑、防御和单位仍按尤复基础工时的四分之一生产。按新的默认战斗速度，正常供电、单设施时，动员兵约 0.53 秒、美国大兵约 1.05 秒、三家战车工厂均约 10.5 秒可摆放；造价和生产前置不变。

- 普通建筑摆下后更快展开：1 倍速从约 1.8 秒缩到约 0.9 秒。侧栏建造工期、造价和基地车展开不变。

### 战场操控与性能

- 战场现在每画面帧最多执行一步物理逻辑，不会在卡顿后把多步挤进同一帧。画面插值保留；高负载下，对局推进可能慢于所选倍速。

- 单位检查路线版本和请求新路线时，不再重复探测已知的战场接口；路线失效与重算规则不变。路线版本改动的首轮 3 倍速慢帧指标两组均变差，独立复验一好一坏，尚未确认稳定影响。
- 大部队借助流场绕行时，少读一遍已经取到的地格通行代价，走法不变。湖岛 3 倍速的慢帧对照一好一坏，没有确认稳定涨帧。

- 撤回狭窄通道的障碍收集改动：局部验算虽更快，但两轮 3 倍速对照的慢帧指标均变差。通行和绕路规则不变。

- 单位移动的碰撞预扫未命中时，不再计算后续邻居查询才需要的位移长度。实际滑移、碰撞以及桥上和桥下通行不变；未确认整帧提速。

- 迷雾计算不再为没有双武器或乘员的单位重复查询通用射程；视野范围、枪火显形和更新频率不变。已验证计算结果一致，整帧收益待确认。

- 大战中少做了普通单位的爆破资格、特殊开火动画和技能检查；电脑只对可能用得上的工厂进一步检查，敌方单位也不再进入只供玩家使用的冷却环绘制。索敌、装填、技能和画质规则不变。

- 普通单位开火不再检查幻影坦克专属的伪装技能；幻影本身的技能、开火和显形时机不变。

- 普通单位交战时不再检查只有突击队员能执行的 C4 和特殊破坏动作；突击队员的攻击和移动指令不变。实战确认查询减少，未确认整帧提速。

- 大规模交战减少了战斗要塞的乘员查询、光棱散射的视野检查、幻影坦克的伪装处理、美国大兵的舱内分派，以及防空载具和天启坦克的武器检查；不改变射程、伪装和装填规则，仍未确认持续提速。

- 火箭飞行兵等空中单位不再重复检查不会改变本步行动的主动追击。玩家命令、反击和真实视野限制不变；尚未确认稳定提速。

- 大规模交战先排除阵亡或正在移除的目标，不再对它们继续检查武器和视野；有效目标的射程、隐蔽和掩体规则不变。实测完整帧率仍未达标。

- 多单位交战时，直接读取兵种是否允许乘员开火，不再反复解析原版规则。战斗要塞、乘员射程和目标判定不变；实战确认少做了规则查找，尚未确认稳定提速。

- 默认 1 倍速改为《尤里的复仇》速度 4 档，按每现实秒 30 个规则刻推进；不再套用上一轮的红警3单位移速。地形、状态和养成加成仍有效。伞兵飞机采用尤复基础移速，降落伞按每规则刻 3 个原版距离单位下降；核弹起落、闪电风暴预警和落雷按同一战斗时钟推进。

- 尤复灰熊、犀牛、天启和坦克杀手升到满星后，对地开火会从实际炮口喷出金橙炮焰和火星。天启四发连射按左右炮管交替亮起；坦克杀手的火光跟着车身固定炮管，猎隼外骨骼也适用。远征总攻把狂风坦克升满后也有炮焰；满星武装直升机只在落地部署后用火炮时触发。驱逐舰和海岸巡防艇的满星舰炮也从舰首喷焰，驱逐舰放飞反潜机后仍对齐炮口。红警3的满星未来坦克双炮、先锋武装炮艇侧炮和尾炮也按各自炮位喷焰。机炮、防空导弹和反潜武器不套用；伤害、射速和弹道规则不变。

- V3、无畏级、雷鸣潜艇对地导弹和多功能步兵战斗车本车导弹取消额外两倍飞行加速；举架、补弹、弹道判定和伤害规则保留。在隔离测试中，10 格外的静止目标按新时钟折算，V3、无畏级和雷鸣首发分别约在 6.77、5.93、2.33 秒命中。未与尤复零售版实机逐项对拍。

- 修正 V3 和无畏级的导弹架补弹计时：补弹到点就可继续发射，不会因舍入误差额外等一步。导弹速度和规则规定的补弹时长不变。

- 修正技能冷却和持续效果在计时归零时偶尔多留一步的问题。手动施放和 Auto W 使用相同的冷却判定，技能冷却秒数、效果时长和 Auto W 的检查间隔不变。

- 修正单位装填完成时偶尔多等一步的问题。隔离战场中，灰熊和犀牛的连续射击按原有装填时间进行。也修正了同一轮连发中后一发在计时边界偶尔多等一个细分步的问题；武器数值不变。

- 主动开启部队警戒时，单位在下一逻辑步检查目标，不再等上一轮索敌计时结束。射程、转向、装填和持续警戒的索敌间隔不变。

- 加快坦克车体和炮塔的转向，倒车也使用同一套转速。经典和扩展模式的隔离战场中，灰熊、犀牛近距离掉头开始移动的等待从约 1.38 秒降到 0.70 秒，盖特从 0.70 秒降到 0.35 秒。坦克仍会先转向再起步，无炮塔车型仍靠车体对准目标。全局战斗速度不变。

- 优化 Ctrl＋右键「攻击移动」和普通移动的大编队下令过程。160 辆坦克的隔离测试中，下令耗时约从 9.8 毫秒降到 8.4 毫秒；逐车核对，目的地和路线一致。
- 攻击移动接敌时，减少不会改变目标选择的索敌检查；密集车群避让和选中部队的攻击指令线也减少了重复工作。索敌频率、射程和遇敌停车规则不变。尚未确认实际对局的整帧帧率改善。

- 部队索敌时，普通射程外目标不再重复走反击追击判定。实际攻击过本单位的目标仍按原规则追击，射程、视野和索敌频率不变。存档 1 的全画质 3 倍速对照未显示稳定帧率改善。

- 空战单位在同一次追击决定中不再重复检查武器能否攻击同一目标。能靠追踪锁定的目标，仍须满足本阵营的可见性才能进入普通追击。

- 遭遇战 AI 选购部队时，减少对同类空中或地面目标重复筛选武器的工作；仍逐个评估已发现的敌军，价格、配兵权重和出兵规则不变。

- 减少大规模交战中装填、弹体推进、索敌和通行的重复检查；遭遇战 AI 统计飞艇威胁时先筛机种。装填时点、碰撞、桥上桥下通行和防空出兵规则不变。全画质 3 倍速尚未确认稳定帧率改善。

- 减少迷雾重建、弹体外观和单位瞄准的重复计算。普通单位的视野已覆盖射程时，不再为了视野重新解析武器；双武器和载员保留原判定。射程、视野刷新和导弹画面规则不变。全画质 3 倍速仍未达到持续 30 FPS。

- 减少枪火视野到期、迷雾遮罩、AI 清墙、飞机返航避让和索敌中的重复查询。保留即时揭雾、原碰撞例外和阵营过滤；全画质 3 倍速仍未确认稳定提速。

- 固定射程单位索敌时复用同次搜索范围；迷雾不再复制未变化的探索图，枪火揭雾到期时间保持不变。全画质 3 倍速尚未确认稳定提速。

## v0.31.50 · 2026-11-25

- 百合子礼物每日独立报价，95% 概率加价，5% 概率降价，原价 500 战略核心。最低为原价七折（350），最高为原价的 150%（750），加权平均售价为 500。购买按钮标明降价或加价幅度。

## v0.31.49 · 2026-11-25

- 剧情逐句同步右侧人物与对白框头像。百合子使用场景衣装，配角使用 1024 像素的专属或通用头像。旁白与指挥官发言时显示场景背景。
- 指挥官的台词和选项显示玩家名字。Windows、macOS 默认使用本机登录名，设置中的「指挥官名字」可以覆盖；清空后恢复系统名字。两者均为空时主菜单设置入口显示红点。

## v0.31.48 · 2026-11-25

- 远征残章从三篇扩为十四篇。新故事集《潮线以外》随百合子走过港口、城区和校园的十一处场景，替搬家的街坊绘制投递地图。每篇含两个选择，完成带遗物的远征委托并获胜后按顺序收集。
- 新残章首读提升一级好感，可在「私信与礼物」选择等级加成，上限 100 级。手记目录可直达远征残章，旧篇目的商店街、总站、缝纫室和站台也按地点配图。

## v0.31.47 · 2026-11-25

- 实验服初始开放；读完第五章《靠窗第三排》开放校服 II，读完第八章《放学以后也能找到我》开放校服 III。试衣间和战斗菜单都显示条件，已开放的衣装免费换。
- 基地「百合子 → 私信与礼物」可用战略核心逐件购买礼物。每件以 500 为基准，本地日期每天独立打折或加价 5% 至 30%，单件 350 至 650。成交后进入礼物库存，玩家可以另行赠送。普通小队也能从远征带回礼物。

## v0.31.46 · 2026-11-25

- 百合子的主线、日常和私信逐句显示说话人的头像。小满、陈姨、指挥官各有专属头像；九种未具名配角共用两男两女四张头像，姓名栏同时显示路人甲乙丙丁和原有称呼。旁白留白，选项显示作决定的人。

## v0.31.45 · 2026-11-25

- 驻防基地新增百合子专栏，初遇藏在海滨远征。达成条件并赢下该关后，手记在基地和主菜单开放。主线八章分关取得，后四章由百合子拾取粉色秘密档案。GM 可一键开放栏目、剧情和远征召唤。
- 普通地面小队也能完成带遗物的远征支线，胜利带回破碎残章、玻璃瓶可乐、南汐高中制服和旧电车纪念票。私信新增《瓶底的纸条》《袖口留一寸》《末班车还早》，可以点击对白和选项，亲手送礼。赠礼记录和好感影响她的回应。
- 支持在刚截获远征情报时保存并继续，保留剩余侦察时间、隐藏事件进度和待结算遗物。

## v0.31.44 · 2026-11-25

百合子手记首读完终章后切换到日常活动。主线已读完的存档再次打开时直接显示日常。两页的「继续阅读」分别指向本页的篇目。

## v0.31.43 · 2026-11-25

手记换上百合子正面大头立绘。获救时穿磨破的旧衣，安顿后换成青绿开衫，上学穿藏青制服，泳课戴泳镜。回看每一篇时显示当时的衣着。

## v0.31.42 · 2026-11-25

修正百合子试衣间水平拖动的方向。按住人物往右拖，模型朝向镜头的一侧随鼠标向右移动；向左拖时反向转回。

## v0.31.41 · 2026-11-25

百合子的出厂、指令、受伤、技能喊声和阵亡语音共用独立播放通道。当前台词及其灵能声层播完后接下一句。连续请求只保留最新一条，阵亡语音优先接在当前台词后面。

## v0.31.40 · 2026-11-25

主菜单新增「百合子手记」。八章主线从脱离研究所写到与指挥官重逢、复学和第一次开放日，九项校园与街区日常各有两个选项。首次选择、续读位置、灵能练习和衣装随本地档案保存。首次完成有奖励的篇章可获得 15 点，用于原作的六系天赋。期末寄出的联络信开启远征专属情报委托。试衣间使用起义 3D 模型，支持旋转、缩放及动作预览。

## v0.31.39 · 2026-11-25

百合子 Q 的冲击壳、折射与闪光，W 的准星和四层守卫标记均从《起义时刻》安装包解析。头部连线跟随双方移动，技能演示共用战场特效。出厂、选中、命令、战斗和阵亡接入原版英语语音，普攻与技能接入对应武器音效。停止地图随机秘密档案及其拾取奖励。

## v0.31.38 · 2026-11-25

恢复《Red Rock for Mother Russia》与《Soviet Combat 1 - Triumphal》的配对。战中占优时从凯旋曲开头播放，超武插曲结束和读档都按当前战况恢复。正式获胜时，正在播放的配对凯旋曲继续播完。

## v0.31.37 · 2026-11-25

超级武器成功发动时按发射方选择插曲。玩家发动时，盟军听到《American Cowboys》，苏军听到《The Red Menace》。敌方发动时，玩家听到本阵营的《Up Yours》，打空同样触发。超武插曲播一次，播完接回当前战况段。

## v0.31.36 · 2026-11-24

盟军新增《Bring it!》，苏军新增《Battleground of the Bear》，各自与原有战斗曲等概率抽选。首次交火或均势播放 0:00–1:17，劣势播放 1:18–2:22，攻破敌方基地形成优势时播放 2:23–4:08。每段独立循环，读档保留所属阵营的选曲和战况。

## v0.31.20 · 2026-11-23

格蕾塔的线轴、韩瑞珍的窗灯和优素福的面包车站各有三章后续。十三位联络人现各有四条任务通讯、八章双段口述、重逢赠词、合击战记和五封来信，共十九项百科档案。每人各有一件配独立图标的永久信物。

## v0.31.19 · 2026-11-23

德国格蕾塔、韩国韩瑞珍、利比亚优素福加入远征，各有头像、五章口述、永久信物、图标、赠礼、合击战记和五封来信。救援胜利分别签发坦克杀手、黑鹰战机、自爆卡车许可。维拉与伊内丝分别签发磁能坦克与恐怖分子许可，加上伊迪丝与萨米，共覆盖七种国家专属单位。黑鹰许可为两方提供真实空指部和停机位。这些奖励属于本轮远征。

## v0.31.18 · 2026-11-23

伊迪丝的「缺一只眼罩的望远镜」可侦察指定区域，萨米的「刻零的搪瓷量杯」可救护受损部队。两件永久信物均有独立图标、专属搭档、重逢赠词、合击战记、四封周目信和一封私人附信。首通后重逢曾救过的教官可领取。

## v0.31.17 · 2026-11-23

远征救援名单由八人增至十人。伊迪丝和萨米各新增一张 AI 头像、四段任务通信和五章赴约故事。救援胜利后，英国狙击手或伊拉克辐射工兵的训练许可随本轮存档保留；两方兵营均可训练对应兵种，仍需雷达设施及正常生产费用。玩家可在战报查看获赠许可。

## v0.31.16 · 2026-11-20

加入八件指挥官信物和十六篇赠礼、合击故事。远征首通后，下一轮重逢曾救过的指挥官会收到永久信物。玩家可在出征时选择一件，也可保留空位，在营地装上刚得到的信物。每战一次主动指令，第 11 关起携带信物对应的搭档可进入本轮招募池。合击战记保留首次达成的日期和关卡。

## v0.31.15 · 2026-11-20

人物情报、支援约定、现场答话和报到通话各占一个档案解锁项，与五章故事合计九项。同一人的约定出现在多个关卡也只计一项。营地和支线百科均按已有记录显示进度。

## v0.31.14 · 2026-11-20

前哨、多据点和实验室在地图标记旁显示实时进度、百分比和秒数。特装招募按个体可获得的攻防保底提升定价，兵种全部天赋已解锁或攻防保底无收益时停止提供该档特装。普通补员仍按现有空缺结算。RED ALERT 总攻持续时间由 180 秒缩短为 30 秒。

## v0.31.13 · 2026-11-20

营地和支线百科的指挥官档案可展开全部八人，查看救援前情报、约定、现场答话、支援报到和全部故事段落。新通信保留实际文本，旧远征从获救名单与战报补回人物情报和带关卡的约定。

## v0.31.12 · 2026-11-20

远征第 20 关的机动指挥车在敌营附近转移并就地还击。关前简报和战斗目标提示击毁指挥车将立即过关，玩家可先做支线。

## v0.31.11 · 2026-11-20

远征来电一次显示整段文字，每段至少停留 8 秒，超过 40 字按每秒 5 字延长。阅读时间独立于战斗倍速，连续来电依次显示并同步切换说话人头像。

## v0.31.10 · 2026-11-20

战斗远征面板按左侧 HUD 的可用高度显示。长内容支持鼠标滚轮和滚动条，展开后可滚到最后一条支线并操作追踪按钮。收起后回到顶部。

## v0.31.9 · 2026-11-20

「黑匣子接力」使用《尤里的复仇》地面补给箱图像和闪烁外框。单位接触箱子时拾取，同一时刻有多名己方地面单位接触时取最近者。箱子随携带者显示，主动放下或携带者阵亡后可由其他单位接手。

## v0.31.8 · 2026-11-20

后期商店与奖励池新增两件编队藏品。第 16 关起开放「扩编委任状」（180 补给），第 21 关起开放「联合作战名册」（220 补给）。每件每轮限一件，持有即增加 1 个出战格，终章集齐可部署 13 种兵种。

## v0.31.7 · 2026-11-20

在远征编队中将出战兵种拖到预备兵种上，后者会直接顶替原出战槽。依次点击两者也可互换；拖到「拖回预备栏」可单独撤下。

## v0.31.6 · 2026-11-20

Auto W 指令栏以银色底标识当前生效的「全开」或「全关」。单独调整兵种导致开关混用时，两键都显示深色底。

## v0.31.5 · 2026-11-20

生产详情栏新增「关闭」按钮，隐藏后将空间还给生产列表。主菜单和战斗设置均可通过「显示生产详情栏」重新打开，恢复上次的展开或收起状态。

## v0.31.4 · 2026-11-20

移除远征战斗面板里的「支线百科」按钮，主菜单和营地仍可查阅百科。

## v0.31.3 · 2026-11-20

林岚、沃尔科夫、苏砚、玛拉、乔远、维拉和伊内丝换上了与各自身份相符的新肖像。加上先前更新的娜佳，八位联络人在来电、战术地图标记和支线百科中各有同一张专属肖像。

## v0.31.2 · 2026-11-20

远征来电时，指挥官肖像铺满左下角战术地图，青色边框每 1.4 秒完成一次明暗循环。右上角同步显示电文，最后一句播完后恢复地图定位。钟楼报务长娜佳换用戴耳机、手持听筒的新肖像，百科与地图标记同步更新。

## v0.31.1 · 2026-11-20

远征的八位指挥官各有基地名与肖像。友军总部上方显示基地与指挥官姓名，紧凑任务栏显示待救者姓名。战术地图在救援点与友军总部显示头像，电台发言时在地图角落显示说话人。支线百科可查看全员肖像，已收录章节仍可展开重读。

## v0.31 · 2026-11-20

救出联络人时收到简短回电。联络人随后带领独立 AI 友军进场，才会在右上角讲起自己的故事。八名指挥官各五章，每轮远征最多收录四章。优先安排故事进度较少的联络人，未听完的战场电文可在营地的指挥官口述档案重读。

## v0.30.48.5 · 2026-11-19

扩展模式 AI 闪电风暴补齐与核弹相同的难度伤害倍率：简单至凶残3依次为1、1.2、1.6、2、2.6、3.4、4倍，敌方与友方AI均按各自本局等级生效。玩家科技倍率、范围、持续时间及充能保持；已发射风暴继续使用原冻结伤害。超武伤害、冷读档和风暴生命周期共580项断言通过，后台无窗口；未打包，实战强度待试玩。

## v0.30.48.4 · 2026-11-18

优化存档3的扩展天赋空状态、拥堵候选筛选与资金栏刷新；两组隔离图形对照平均帧耗时下降约12%，P95下降约7%–8%。本机启动入口改用匹配的Release运行时，编辑器继续导入资源；同代码运行时对照详见修复说明。仍未达到稳定30FPS。[修复说明](fixes/v0.30.48.4/README.md)。

## v0.30.48.3 · 2026-11-18

修复三极电庭重复检测导致建筑占地坐标漂移、天启无法攻击的问题；载入时重建占地，存档2内15辆天启实际开火并造成建筑伤害，725项检查通过。实际表现待试玩确认。[修复说明](fixes/v0.30.48.3/README.md)。

## v0.30.48.2 · 2026-11-18

友军车辆持续堵路约2秒后临时取消同队地面单位碰撞，分离脱困后恢复；正常碰撞及玩家指令保持，临时状态随存档恢复。770项相关断言通过，20:48及更新的21:33快速档各隔离复跑30秒；建筑夹角卡住仍是独立问题。实际表现待试玩确认。[修复说明](fixes/v0.30.48.2/README.md)。

## v0.30.48.1 · 2026-11-18

修复战斗碉堡与驻军民居将不同玩家的同队盟友当作敌人的问题；自动索敌、普通攻击和已有目标校验统一使用同盟关系。显式强制攻击保持原规则。

同盟驻军、强制攻击、碉堡天赋三套回归493项通过。苏联防御扩展回归89/91通过，两项驻军头像检查修复前后同样失败，仍保留为已知缺口。无窗口隔离验证，原战局表现待试玩确认。[修复说明](fixes/v0.30.48.1/README.md)。

## v0.30.48 · 2026-11-18

按用户确认，仅在选中单位脚下补充V主动进攻标识：主动进攻时显示橙色向上箭头，关闭后消失；G固守仍显示原有蓝色小方块。巡逻同时开启时，箭头与原圆点错开。状态栏不增加图标，快捷键、姿态切换、战斗规则及64步设置保持。

现有作战姿态与G切换回归共238项断言通过，隔离无窗口运行且源码无漂移。未进行像素/实机外观验收，状态为 `pending_user_visual_confirmation`；请使用者确认大小、颜色和位置。证据位于 `.validation/v-stance-marker-20261118/`。


## v0.30.47 · 2026-11-18

完成5项行为等价的热点优化：缺少二期状态时省去恒为1的移速因子分派；非玩家阵营提前排除远征加成，当前远征上下文只读一次；布尔能力标记直接返回，其他类型仍走原转换器；AI等待记录仅首次入队时分配；炮口朝向按单位类型分派并省去临时数组及重复类型判断。没有缓存动态战斗结果，部署、阵营、武器、表替换、AI队列顺序与所有权仍即时生效。

用户指定手动存档1（陆中群岛269单位、199建筑、玩家＋5 AI），1倍速、15Hz、64步，Release无窗口共28场试验，含淘汰方案。最终五项各有两对记录，第五轮首对CPU质量不合格、不计收益。65683项非零断言通过；图形炮艇测试headless跳过未计通过。三倍速及真实施工/投弹时钟回归保持。

|热点|真实存档局部中位下降|P95旧→新 A / B（ms）|
|---|---:|---|
|移速无二期状态时省去分派|15.22%|89.645→72.112 / 63.374→68.767|
|远征移速入口|63.42%|68.746→69.866 / 65.722→66.956|
|布尔能力标记直接返回|10.63%|66.100→74.952 / 63.244→59.259|
|AI等待记录按需分配|35.11%|60.271→61.928 / 62.732→60.269|
|炮口朝向类型分派|30.47%|92.748→63.005 / 61.900→65.941|

5项均有两次独立运行、各8批真实存档单位状态交替计时的局部下降（逐单位等权，不冒充实战调用频率）；0轮满足原有CPU质量门槛且两对整帧P95均下降。局部耗时降幅不等于FPS涨幅，仍未证明稳定30FPS／P95≤33.33ms，headless结果不代表GPU或屏幕帧率。

旧空状态移速和能力表分配方案在真实存档复核无收益后撤回，第三轮更早两个候选也已撤回；旧存档基线排除。双参考源码版本、每轮借鉴与未实现边界、完整self/inclusive/调用量排名、CPU负载、输入/源码哈希和所有正反结果见 `.validation/five-hotspots-20261118/report.md/json`。未打包、提交、推送或打开/关闭用户游戏。


## v0.30.46 · 2026-11-18

按要求将每帧完整物理补步上限由32改为64；15Hz逻辑、最高3倍速及离开战斗恢复原设置保持。本轮按最近一次要求，以玩家＋5个AI的同一陆中群岛存档，在1倍速、Release无窗口环境运行各60秒。

从1939个实际执行的业务函数排名中定位移动链上的原版地形格查询：`PathService.native_flags`调用331079次，self 72.265ms／inclusive 820.435ms。现复用当前地图的共享数据行，格坐标只换算一次；不缓存可变通行结果，桥梁损毁／修复覆盖表和地图掩码仍每次读取，换图重新绑定。参考本地Yuri重建仓的地图格索引访问与网页红警2的预建格存储／实时占用检查；不据此声称原版引擎性能或复制其实现。

587290项后台断言通过，包括12张地图逐格、边界、桥梁动态覆盖及地图切换的582946项对照，以及原版地图、桥梁损毁／维修／读档、海军导航、邻域、友军通行、调度和真实时钟回归。固定输入8批交替计时，该查询耗时下降64.38%–70.72%。综合导航测试的旧施工时长假设在32步原版、64步未优化及候选上均失败；只将测试取样时长换算到此前已确认的30规则帧节奏，全部阶段断言保留并通过，生产施工逻辑未改。

32／64步首组P95为75.157／57.346ms，但其他进程CPU占用32.20%／23.13%，不能归因为补步上限。固定64步的代码ABBA对照，按原→新列出两组平均帧耗时26.982→26.680、30.509→34.776ms，P95为58.795→58.600、66.350→76.115ms，P99为74.422→70.668、87.456→108.034ms；其他CPU分别24.16→21.89%、26.65→28.56%。结果方向不一致：保留已验证的局部热点收益，**不计新增有效整帧优化轮次，未达到稳定30FPS／P95≤33.33ms**。

证据及全部失败记录见 `.validation/step64-hotspots-20261118/report.md/json`，含self／inclusive排名、调用量、脚手开销隔离、同哈希引擎与源码／环境审计。性能数据为CPU headless整帧，不能替代实际画面FPS。未打包、提交、推送或打开游戏窗口；实际显示与操作手感待试玩。


## v0.30.45 · 2026-11-18

按要求将进入战斗后的完整物理补步上限由16改为32，保持现实15Hz逻辑、最高3倍速及离开战斗恢复原设置。单纯放宽上限不让每步计算更快：同档六家3倍速首组16／32步试跑P95为131.209／151.730ms，实际推进均约3倍，不能认定32步带来帧率收益。

本轮从2058个实际执行的业务函数排名定位到二期养成资格判断：原函数在60秒采样内调用286339次、inclusive耗时2710.046ms。现按兵种只分派相关资格检查，已有活动状态和两类不限兵种的旧卡牌仍保留完整处理；所有存活、阵营、临时召唤、卡牌与天赋状态仍实时判断。未改变AI频率、公平性、寻路、伤害或游戏时间。

969141项后台断言通过，包括961317项原谓词／状态等价检查、二期技能真实行为、调度与真实时钟回归。固定输入8批交替计时，该热点耗时下降34.72%–36.92%；实际六家函数复采的单次inclusive耗时约9.465→6.585µs。原生profiler包含调试开销，局部耗时不是整帧FPS。

同档、同Release哈希、同CPU策略、32步、3倍速、60秒完整帧对照按原→新、新→原、原→新执行；按原→新列出P95为101.972→120.656、109.071→86.479、127.646→176.706ms。各组实际推进约3.03倍，其他进程占用分别20.90→35.59%、21.46→17.28%、26.42→29.51%。方向不一致，保留已证实局部收益的优化，但本轮**不计新增有效整帧优化轮次，30FPS／33.33ms目标未达到**。

双参考实际读取本地Yuri重建仓的GetFireError短路结构，以及网页红警2的适用条件分派；仅借鉴结构，不将未还原代码或不同引擎当作性能证据。完整排名、所有对照及失败运行、同哈希Release文件恢复记录和源码／隔离环境审计见 `.validation/step32-hotspots-20261118/report.md/json`。未打包、提交、推送或开启游戏窗口；实际显示与操作手感仍待试玩。下方16步记录为历史试跑。


## v0.30.44 · 2026-11-18

按使用者要求，将战斗中每帧最多完整物理逻辑步从8放宽到16，逻辑频率仍为15Hz，最高3倍速。进入战斗明确设置16，避免原先 `min(原上限, 8)` 的写法在改为16后仍被引擎默认8步限制；离开战斗恢复进入前的频率与补步上限。其余战斗、生产与动作计时规则不变。

3066项通过：15Hz逻辑／射击／移动2706项、动作计时32项、真实墙钟／生产／暂停／存读档328项。Release无窗口、同一玩家＋5AI存档、3倍速各60秒试跑，8步→16步实际推进1.7165→2.6127倍，完整帧P95为1683.720→1426.073ms、P99为2140.775→2029.171ms；两轮其他进程占用约86.58%／80.12%，处于不同的重负载条件，不作为稳定性能收益或30FPS证据。

这增加卡顿后的追赶容量，不等于单步成本降低。本轮后台验证及同存档8／16步对照位于 `.validation/step16-20261118/report.md/json`，真实运行上限分别为8和16、逻辑均15Hz，源码及隔离环境复查通过。未打包、提交或推送；实际显示与操作手感待重启试玩。

## v0.30.43 · 2026-11-18

修正 Unrepentant 两处长桥的桥头／中间桥墩错位：桥面 SHP 已按平面地图处理，但 Ovrps 桥头 TMP 的低层子块扩展像素仍按原低层锚点绘制，跨越了已经压平的车道。导出器现从同一 TMP 的实际子块高度求道路平面，将低层扩展像素按高度差补偿；本图为四层、60原图像素。道路顶层子块和普通悬崖保持原有处理。

完整地形与断桥底图同步重导，变化只在桥头／桥墩附近；地图JSON、桥面帧图集和桥梁元数据字节保持一致。10项Python格式测试、170项高桥通行／损毁／读档／维修、168项桥梁贴图、345项原版地图、4项隔离GPU检查通过。已观察两座桥及维修后实际画面，车道连续、桥墩位于桥下；独立桌面未激活，未占用用户当前桌面。后台及隔离绘制证据见 `.validation/bridge-alignment-20261118/report.md/json`；当前仍是平面地图适配，实际衔接表现待使用者重启游戏确认。未打包、提交或推送。

## v0.30.42 · 2026-11-18

接地电容由“一格内只命中首个敌人后消失”改为“触发时一格内全部可见敌方地面单位各受一次电击”，距离恰好一格也包含在内。先确定当次目标再结算伤害，首个目标死亡不会跳过其余目标。仍只消耗一个电容，不重复逐帧放电；四档15/20/25/30%伤害、4/5/6/7秒寿命、十秒间隔，以及蓄电和离开一格的放置条件保持。普通磁暴坦克和英雄雷铸均适用，技能说明同步更新。

1151项后台检查通过：普通／英雄四档群体触发及边界77项、电容标记／存读档等既有状态150项、扩展天赋924项。运行逻辑、配置和专项测试与验证快照一致，快照之后仅将版本标签升为0.30.42；各套件隔离环境与源码稳定性核对通过。证据位于 `.validation/capacitor-area-20261118/report.md/json`。实际表现待游戏内确认，未打包、提交或推送。

## v0.30.41 · 2026-11-18

按使用者确认，英雄磁暴坦克雷铸的 W「三极电庭」允许选中普通攻击范围外的可见合法地面。超过原有五格施法距离时，先沿正常坦克寻路驶近，进入距离后停车施放；移动途中不生成电极、不扣冷却，也不会被自动 W 抢用。范围内仍即时施放，伤害、持续时间及各档冷却不变。

移动／停止／攻击／警戒／巡逻可取消待施法，重复选择 W 会替换落点；地面、视野、阵营、存活或可操作状态失效时取消，路径停止且未入范围时结束待施法。二进制对局保存恢复待施法落点和行驶状态。远处合法落点使用移动光标和黄色预览，近处使用施放光标与蓝色预览，非法地面保持禁止提示。

537 项后台检查通过：移动施法108项、既有输入／被动44项、雷铸双卡214项、英雄基础117项、游隼移动施法54项。11个改动项目文件与验证快照字节一致，运行环境前后核对通过；证据见 `.validation/leizhu-court-order-20261118/report.md/json`。实际移动施放手感待重启游戏确认；未打包、提交或推送。

## v0.30.40 · 2026-11-18

武装直升机（SCHP）按美国大兵的群体部署优先规则处理：选中直升机只要有未部署成员，E 就只部署这些成员；全部已部署时才统一收炮起飞。通用部署命令 J 使用同一规则，技能按钮随整组状态显示“全部部署／全部收炮起飞”。混选运输机时，直升机 E 不再误触同名特殊操作的卸载命令。

降落空间、展开／收起动画、地空碰撞、武器切换与部署后禁止移动保持原规则；受阻成员等待后续命令重试，不反转已部署同伴。首架直升机受控时不阻断其他可执行成员，各成员仍检查自身控制限制。

后台验证通过 432 项：直升机群体输入68项、GI／GGI技能114项、96人大兵群组6项、苏联空军68项、部署后攻击32项、点击部署144项。证据在 `.validation/chopper-deploy-20261118/report.md/json`，本次改动的项目文件与测试快照字节一致。首次专项发现的首架就绪门禁问题保留失败记录，修正后原断言全部通过；大兵群组套件仅输出stdout结果，报告按其实际格式读取。实际群体操作表现待重启游戏试玩确认，未打包、提交或推送。

## v0.30.39 · 2026-11-18

按用户选择，这两个动作采用 30 规则帧节奏：普通建筑从建造栏完成后放下，其施工动画由 3.6 游戏秒缩短为约 1.8 秒；基洛夫普通炸弹从标准高度下落由约 2.67 游戏秒缩短为约 1.33 秒。2×／3×继续按倍率推进。整体战斗速度、15Hz／最多8步、建造栏工期、伤害及开火间隔保留；基地车展开／收起和GM快建不重复加速。

本机 Yuri 原始规则确认 BuildupTime=.06、ZEP高度750、投弹口-50,0,-140、BlimpBomb速度20、BlimpBombP加速度1。此次只改变两项动作的时间换算，不修改导入参数、落点或加速曲线；不是原版所有速度档都固定为上述墙钟秒数。存档中的建筑原始动画秒数及炸弹tick游标保持原单位，读档继续当前位置与进度。

真实墙钟后台测量：1×普通炸弹1.322秒、施工1.750秒，5FPS上限下1.402秒／1.800秒；3×为0.468秒／0.601秒。事件处理受物理和显示回调量化，结果不代表实际GPU画面验收。新动作计时／读档／费用／GM边界32项、苏联空军68项、基地车转换119项、施工承伤48项、15Hz调度2706项、真实墙钟战斗／生产328项通过，共3301项。普通移动、开火间隔、实际生产、暂停和存读档时钟验证通过。

证据与可复验入口 `.validation/action-timing-20261118/report.md/json`；原始源参数及归档哈希在 `native-reference.json`。两个测试入口问题的失败原文保留：读档测试夹具未恢复暂停、真实秒表套件误用固定帧推进；修正入口后分别重跑，不删除断言。无窗口、无截图、未打包、未提交推送；需重启当前游戏后确认表现手感。

## v0.30.38 · 2026-11-18

按本轮要求，将每帧完整物理步上限从 4 放宽到 8（仍尊重进入战斗前更低的引擎上限），正常墙钟逻辑频率仍为 15Hz、最高游戏速度仍为 3 倍，退出战斗恢复原设置。这是追赶时间的上限，不是强制每帧执行八步，也不是 30 FPS 保证。

本轮重新采集 1,963 个已执行业务函数，拆分开火链路 19 个阶段。主要成本在弹体加入场景时同步执行的初始化／命中回调，不能把开火 self 直接解释成对象分配。实际优化落在另一项明确热点：航空、海军交火与渗透技能资格检查先排除不适用兵种／卡牌，再检查存活和扩展状态；不缓存资格、不改变技能与 AI 频率。单次 inclusive 诊断耗时分别约下降 61%、65%、78%，这不是完整帧降幅。

153,624 项独立旧谓词对照，覆盖全部已注册兵种、玩家／AI／中立、经典／扩展模式、天赋等级、装备变化、死亡、临时召唤、空对象与排队删除；另有 2,706 项调度／射击／弹体／移动、231 项航空、155 项海军交火、199 项渗透专项通过，共 156,915 项。已有综合输入专项的键位／W 缺口另做基线对照，不混入通过结论。

同一冻结源码、存档、外观与 Release 引擎，玩家＋5 AI、307 单位／174 建筑起步、3 倍速各 60 秒：4→8→8→4 的 P95 为 136.143／121.701／129.659／154.587ms，四次实际推进约 3 倍。固定 8 步后单独比较资格优化，P95 两对为 173.949→184.001、179.167→164.168ms；平均帧为 104.441→101.225、109.919→91.980ms；P99 一升一降。自然对局轨迹及后台 CPU 仍有差异，**未证实稳定整帧长尾收益，不计为新增有效整帧优化轮次；33.33ms 目标仍未达到**。

最终 0.30.38 冻结源码复验 156,330 项通过；综合输入专项两边同为 246 项／4 项失败，失败名称完全一致，八步调度断言通过。独立 Release 60 秒完整帧平均 87.227ms、P95 186.534ms、P99 289.996ms，实际推进 3.0032 倍；仍有长帧。本轮修改的运行时代码／测试与最终验证副本一致。

证据、输入哈希、CPU 观测与复验入口 `.validation/step8-hotspots-20261118/report.md/json`。双参考的实际源码版本与可借鉴边界在 `reference.md`。保留所有配对结果及失败，不关闭用户其他进程；无窗口、无截图、未打包、未提交或推送。实际画面与自然对局手感待使用者试玩。

## v0.30.37 · 2026-11-18

肉鸽远征开局英雄列表移除对谭雅、鲍里斯、游隼和雷铸的额外排除；八名英雄均按永久解锁与同阵营条件出现，并可实际选择、首关部署。保留一名开局英雄、本轮两名英雄上限、新英雄第五关起局内招募、同名去重及 60 补给救治。游隼首关沿用已有机场准备路径。

远征与扩展遭遇战共用英雄能力代码，已从真实远征开局验证此前修复：游隼射程外选敌后自动靠近施放、迫降触发即获十倍耐久、下降承伤且落地保留损伤、检查点恢复后自动复起；雷铸加强后 W 实际伤害、主攻击被动放电及护盾数值。英雄训练、天赋、装备和卡等级仍使用出征时快照，局外修改不回写本轮养成。

新增英雄同步专项 161 项，包含八名英雄的真实下拉框、锁定与跨阵营拒绝、首关部署、养成冻结、检查点恢复，以及四名新英雄的阵亡、救治、下一关出战。远征主线 11851、游隼基础 113、迫降维修 151、雷铸双卡 214、游隼阵营限制 91、全护盾 150；共 12731 项通过，无脚本错误。已有测试中“游隼不得开局携带”断言按用户新规则更新，阶段五招募断言保留。

证据 `.validation/expedition-hero-sync-final-20261118/`，入口 `run.py <suite>`。Godot 4.7.2，冻结当前工程与资源，隔离用户目录；服务、端口、数据库及协议均为 none，回归后源码资源审计无漂移。全程无窗口、0 截图、未打包、未提交或推送；实际画面及自然对局平衡待试玩。工作区既有 v0.30.36 性能改动保留。

## v0.30.36 · 2026-11-18

按用户明确授权，将每帧完整逻辑步上限从 2 放宽到 4，继续使用现实 15Hz 和最高 3 倍速，离开战斗恢复原引擎设置。此项用于追赶游戏时间，不声称消除长帧或保证 30 FPS。

车辆建筑通道查询按通道入口坐标建立水平／垂直索引，缩小候选范围后恢复原插入顺序；原宽度、方向、路径长度、地形、建筑与动态阻挡判断全部保留。新增通道使索引失效，地形重建时清空。65,732 项独立旧实现对照与 42 项建筑导航检查通过；100 次局部交替查询中位数 10.521→1.764ms。真实六家存档逐调用比较至少 1,600 次无差异；调度与射击／弹体／移动专项 2,706 项通过。

同一冻结源码、存档、外观、Release 引擎，玩家＋5 AI、307 单位／174 建筑起步、3 倍速各 60 秒，按基线→候选→候选→基线顺序：两组完整帧 P95 为 125.174→123.924、147.818→122.190ms，平均帧 73.776→66.036、82.137→71.044ms；实际推进均约 3 倍。P99 一组上升、一组下降，仍有其它 Godot 进程和后台 CPU 干扰；这是本场景的 CPU 对照，不能泛化为屏幕 FPS 或重卡顿已修复。33.33ms 目标未达到。

综合输入检查的四项键位／W 断言，以及车辆通行检查的四项步兵让行断言，在修改前相应基线完全复现，保留为既有缺口，不删除断言、不计整套通过。测试替身补齐已有 `_fire_shot` 可选参数；逐帧诊断标记改为匹配完整技能调用行，避免误匹配游隼早退分支。

最终冻结版复验 68,480 项通过，1,961 个业务函数完成剖析。本次改动文件与验证副本一致。最终无整机饱和的补测 P95 190.169ms、P99 240.428ms、实际2.9929倍；另一次整机CPU最高96.44%的受干扰测量完整保留。长卡顿仍未解决，不能将前述配对收益泛化为当前所有场景的稳定改善。

证据与复验入口 `.validation/stutter-20261118/`。性能比较冻结于 0.30.34＋四步调度；合入时保留并行任务的 0.30.35 桥梁／存档改动，最终源码复验另行记录。无窗口后台运行、无截图、未打包、未提交推送；自然对局手感与显示 FPS 待使用者确认。

## v0.30.35 · 2026-11-18

补齐 Unrepentant 两处长桥的 43 格原版高桥桥面。此前导出器只提取 LOBRDG 低桥，遗漏 BRIDGE1 的 Image=BRIDGE 素材，导致桥面通行格存在但画面只剩桥头。现已补齐高桥帧、平面锚点和两方向断口；坦克跨桥、桥段损毁阻路、桥头修复与暂停读档恢复均覆盖。地图 JSON、通行数据与存档地图指纹保持不变。

修复机场维修新增计时字段导致此前快速存档被拒绝读取的问题：仅接受其余规则完全相同的旧指纹，为缺失计时补 0，继续验证其余字段、校验和及地图指纹，不回写原存档。

最终冻结工程检查：高桥 170、原版低桥素材 168、分段桥梁 344、工程师修桥命令 528、十二张原版地图 345、存读档 140、玩家快速存档副本 GPU 检查 7，共 1702 项通过；导入格式 9 项通过。重新完整烘焙与普通桥梁导出的地图 JSON、贴图、图集、底图和元数据均与交付一致。玩家存档通过正常入口读取，原文件 SHA-256 前后一致。GPU 截图显示完整桥、断口和修复，未激活测试桌面；实际表现仍待使用者试玩确认。

证据位于 `.validation/high-bridge-final-20261118/`，入口 `{run,gpu}.py`；Godot 4.7.2，冻结工程、隔离用户目录，服务／端口／数据库／协议均为 none。源码及资源审计无漂移，无脚本错误；未打包、未提交或推送。适配边界和重导命令见 `docs/NATIVE_MAPS.md`。

## v0.30.34 · 2026-11-18

按使用者反馈加强英雄雷铸 W「三极电庭」：Lv.0～3 每秒伤害系数从主炮攻击力的 20/25/30/35% 提高到 40/50/60/70%，每半秒结算 20/25/30/35%。技能说明明确区分每秒伤害与半秒结算；演示从同一配置显示新数值。冷却、持续时间、减速、电极耐久、被动及伤害结算规则保持既有行为。

`leizhu_cards_regression` 214、真实输入 49、雷铸基础 117、GPU 卡牌演示 121，共 501 项通过，无脚本错误。覆盖四档真实掉血、完整持续伤害、施放时攻击快照、多电庭叠加、几何边界、迷雾、电极摧毁、存读档续伤和描述数值。仅调整该技能伤害配置及说明，未触达通用伤害规则；使用上述完整技能专项及相邻基础／输入回归验收。

入口与报告 `.validation/leizhu-w-buff-final-20261118/{run,gpu}.py <suite>`。Godot 4.7.2，冻结工程和隔离用户目录，服务／端口／数据库／协议均为 none；最终源文件审计无漂移。GPU 在未激活的独立桌面运行，0 截图、未打包、未提交推送、未修改玩家存档；自然对局平衡强度待试玩反馈。

## v0.30.33 · 2026-11-18

磁暴坦克移动后留在原地的青圈来自「接地电容」天赋，不是脱离车体的护盾。按使用者要求改为独立地面 Token：铜色端子、闪电核心、名称和剩余秒数；固定在投放位置，遵守位置视野，触发、到期或所属单位死亡后移除。沿用原有电容伤害和触发范围；暂停读档时从已保存的位置和剩余时间立即重建，不推进天赋计时。

统一护盾数值投影，补齐雷铸、游隼、谭雅／鲍里斯、兵种天赋、远征等有限吸收来源，包含废铁装甲与建筑护盾，共覆盖 21 种来源。单位头顶及展开／收起面板使用实际剩余吸收总量，建筑面板显示自身盾值；只有明确上限的护盾才显示分母，不制造虚假的最大值。残骸、破盾与失效状态正确隐藏。未发现已测伤害入口存在普遍“不吸收”的问题，本次不调整护盾挡伤规则。

冻结工程的 24 套综合回归中，23 套、6323 项通过；`expedition_traits_regression` 的 9 项“奖励三个不同选项”断言在修改前基线同样失败，其余护盾相关断言通过，该套不计通过。既有坦克破盾测试改为等待 deferred burst 完成后观察，144 项全部通过，不删除断言。追加暂停读档 Token 恢复钩子后，重新冻结并通过护盾／Token 专项 150、存档及冷启动 124、实际 GPU 场景 5 项；无脚本错误。

综合回归入口 `.validation/shield-audit-final-20261118/batch.py`；最终专项、存档及渲染入口 `.validation/shield-audit-verified-20261118/{run,gpu}.py <suite>`。Godot 4.7.2，独立用户目录、冻结源码；服务／数据库／协议均为 none。最终源文件审计无漂移，GPU 在未激活的独立桌面运行。未打包、未提交、未改玩家存档；Token 大小、辨识度和护盾字样位置仍为 `pending_user_visual_confirmation`。

## v0.30.32 · 2026-11-18

修复「折光岔路」第二次 W 已实际授予护盾，但头顶生命读数与选中 HUD 未计入该护盾的问题。两处读取同一实时剩余量；HUD 显示剩余／本次初始护盾，展开与收起均保留，伤害、存读档、破盾及到期同步。普通幻影坦克不再误带坦克英雄的半血护盾上限。仅改变显示来源，不改护盾授予、吸收与时长；原有状态图标说明、转移浮字与机体下方护盾条保留。

`mirror_shield_display_regression` 169 项覆盖四档真实 W 召唤／转移、展开与收起 HUD、头顶读数数据、实际受击、快照、破盾、到期、小数护盾及原有镜像机制；`water_relay_regression` 78 项，共 247 项通过。现有 `tank_shield_regression` 在本次前后的冻结工程中均失败于同一“破盾生成冲击波”断言并访问空数组，未计为通过；本次专项另验证既有坦克护盾的显示与上限。

最终入口与报告 `.validation/mirror-shield-display-final-20261118/run.py <suite>`；Godot 4.7.2 headless、冻结源码及隔离用户目录，服务／数据库／协议为 none。未截图、未打包、未修改玩家存档；实际字样位置、可读性仍为 `pending_user_visual_confirmation`。

## v0.30.31 · 2026-11-18

修复机场只有补弹、停靠飞机不回血的缺口。按使用者选择，实际停到有效同方机场泊位后自动免费维修，沿用通用维修参数 8 HP／0.96 秒；满弹后继续维修，与补弹独立。无资金仍可维修，缺电、暂停、终局、机场失效时不累积维修时间；飞行与返航途中不维修，离场重新返航重置零头。当前生命及未完成维修间隔纳入二进制快照，不改变游隼专属维护／迫降、航母舰载机回收与原有起飞指令。

`airport_repair_regression` 56 项覆盖经典／扩展的入侵者与黑鹰、真实物理更新、补弹并行、缺电／零资金、封顶、起飞、进场、半周期存读档、占领、建造中、暂停／终局及机场死亡；补弹 94、机场丢失 28、真实进场 24、游隼维修 151、物流 194，共 547 项通过，无脚本错误。冻结工程与各套件 APPDATA／LOCALAPPDATA 隔离，Godot 4.7.2 headless；服务、数据库、协议依赖均为 none。入口和报告 `.validation/airport-repair-verified-20261118/run.py <suite>`；前后审计仅发现三个测试脚本新增 `.gd.uid` 元数据，业务源码、配置及测试源码均未变，测试场景通过路径加载脚本。未截图、未打包、未修改玩家存档，实际表现待玩家确认。

## v0.30.30 · 2026-11-18

复现游隼迫降途中落点被友军／敌军占住或变为不可降落地形时，满十倍耐久仍被落点检查直接销毁。移除该无伤害死亡分支；接地前重新验证，受阻则在原始迫降位置四格内寻找落点，暂无合法点时暂停下降、间隔重试，仍可受伤，不提前返修、不回满。新增 17 项专项与原有维护、防御、契约回归共 523 项通过，二进制存读档及源码前后审计通过。未打包，实际战局表现待玩家确认；本次用户现场缺少逐次受伤记录，不能断定必然由此分支造成。

## v0.30.29 · 2026-11-18

按使用者确认，将游隼限定为盟军玩家专属。生产完成、延迟重试及直接英雄创建统一拒绝苏联玩家与全部 AI；多所属方对局按玩家实际国家判断，未知国家不回退为盟军。远征保留既有阵营招募限制。91 项阵营专项、113 项游隼基础、204 项游隼契约及 117 项雷铸基础回归通过，冻结源码前后审计一致。未打包、未修改玩家存档，已出场的旧英雄不自动清除。[验证说明](PROGRESSION_EXPANSION_2_HERO_BATCH7.md)。

## v0.30.28 · 2026-11-18

按反馈提亮黑曜夜枭的黑钢机身、炮管、旋翼和轴毂；沿图集已有明暗增强受光面高光，保留阵营饰边与灯效的原有处理。实际GPU对比金属采样亮度约增加62%，三种姿态轮廓透明度无变化，4755项既有皮肤GPU回归通过。后台隔离桌面运行，未切换用户桌面；未打包，实际表现待使用者确认。[说明与证据](MODEL_SKINS_0_30_3.md)。

## v0.30.27 · 2026-11-18

按使用者确认，将游隼迫降的十倍最大／当前耐久提前到普通致命伤触发时建立。触发伤害转为迫降，后续伤害正常扣除；落地不再重新赋予满耐久，下降中存读档保留损伤和正常生命基准。返修仍从落地开始计时，工程师或自动恢复后回到正常上限、满生命和空弹仓，每局一次及非普通死亡排除保持。151 项维护迫降、151 项防御、204 项双卡契约检查通过；包含下降受击、途中二进制存读档、落地不回满及演示时间轴。未打包，实际表现待试玩确认。[验证说明](PROGRESSION_EXPANSION_2_HERO_BATCH11.md)。

## v0.30.26 · 2026-11-18

修复雷铸「三极电庭 W」预览有落点、确认却未传入施放函数的问题。确认时使用实际鼠标坐标，沿用施法距离、可见陆地和三个电极落点校验；失败不扣冷却并提示条件。新增真实输入与物理攻击专项，确认被动电荷调度四档均在第三层触发自身周围伤害，不依赖 W；未改动被动规则。49 项输入/物理专项、206 项雷铸双卡、117 项雷铸基础、54 项游隼选目标回归，共 426 项通过，源码前后审计一致。未打包，表现待试玩确认。[验证说明](PROGRESSION_EXPANSION_2_HERO_BATCH13.md)。

## v0.30.25 · 2026-11-18

游隼「隼群追猎 W」手动确认现在按实际点击的敌人下达指令，射程外自动靠近，进入主武器射程后才扣 2 发弹药、生成 4 枚导弹并开始冷却。途中取消、目标失效或失去视野不消耗；移动目标和途中存读档保留原目标引用。Auto W 仍只对已有射程内目标施放。54 项新专项、204 项游隼双卡契约和 113 项基础回归通过，冻结源码前后无变化。未打包、未修改玩家存档，实际操作表现待玩家确认。[验证说明](PROGRESSION_EXPANSION_2_HERO_BATCH8.md)。

## v0.30.24 · 2026-11-18

天赋／技能调参描述区加入带下划线的参数快捷入口。点击后滚动到该参数的起始等级并聚焦、选中输入数值；关联固定机制与英雄养成参数定位到实际字段，跳转不应用、不重置草稿。439 项隔离存档 headless 检查通过；未截图、未打包，实际交互待玩家确认。[使用说明](PROGRESSION_EDITOR.md)。

## v0.27.18 · 2026-11-09

每局默认开启调用统计日志，每 30 秒记录调用次数、抽样耗时排名、整段帧耗时 P95/P99 与部队规模；后台写入，退出补写尾段。[使用与验证](fixes/v0.27.18/README.md)

## v0.27.17.11 · 2026-11-08

优化单位空闲运输检查、同次交战武器解析和增益扫描；大部队离开视野按同盟合并保留区域，保留原有回雾时间。3870 项回归通过，双地图整局慢帧收益不稳定，仍未达到 20～30 ms 目标。[验证记录](fixes/v0.27.17.11/README.md)

## v0.27.17.10 · 2026-11-08

修复桥面碰撞候选列表残留死亡引用时中断移动的问题，保留活单位碰撞、水陆分层和原有会车规则。[验证记录](fixes/v0.27.17.10/README.md)

## v0.27.17.9 · 2026-11-08

修复密集建筑旁维修入口、排队站位与离场卡住；入口按车体实际碰撞检查，局部绕障，长时间无法进站时释放占位；减少等待队列寻路与隐藏建筑动画检查。大型存档整体慢帧仍有残留。[验证记录](fixes/v0.27.17.9/README.md)

## v0.27.17.8 · 2026-11-08

完成凶残 3、3 倍速、3v3 双地图后台压力模拟。维修车辆共用当帧候选列表，保留实时占位检查；战斗要塞和目标相关武器在一次决策内复用已解析武器；小地图仅在实际矿点显示输入变化时重新聚合；无回血提示的单位跳过额外可见性查询。未调整伤害、射速、移动速度或模拟频率。保留可复跑的无窗口长局工具与同档前后对照证据，仍未达到 20～30 ms 慢帧目标。[验证记录](fixes/v0.27.17.8/README.md)

## v0.27.17.7 · 2026-11-08

基洛夫、直升机、机场飞机等 AI 空军受击后请求同家附近援军；所有难度、单家和多家 AI 共用。每家最多同时派 4 个可攻击来袭者的单位，0.75 秒节流，合并重复警报；不抢玩家、采矿、维修、运输、返航补弹及其他交战任务。支援短时保留命令，过期队列不继续执行。没有改变单位上限、伤害或模拟速度。[验证记录](fixes/v0.27.17.7/README.md)

## v0.27.17.6 · 2026-11-08

针对 `slot1(3).itsave`：旧档缺少集结站位的 AI 步兵重新分配可达位置，电脑普通守军可短暂碰撞避让；不覆盖玩家固守及部署。磁暴步兵寻找线圈射程内的可达站位，持续不可达则退出该 AI 充电任务并延迟重试。驻军仅在空搜索时限频，交战射速不变；战斗要塞乘员不能打车体目标时不再每个物理帧重复索敌，对空乘员使用有限范围的空间索引；武器适配减少递归复制。未调整游戏速度、单位上限或模拟频率。卡顿仍有残留，未达到全场 P95 20～30 ms。[验证记录](fixes/v0.27.17.6/README.md)

## v0.27.17.5 · 2026-11-08

原版地图的桥面接入交通识别；通行部队沿各自右侧分道，接近路径拐点和终点时恢复精确转向。闲置车辆不能横向避让时可沿桥向前让路，所有让路仍检查碰撞与地形。桥上临时堵车不再把友军当作封路障碍绕行大半张地图，也不再侧向闪避入河。保留固守、部署、交战和玩家原命令；未改行驶速度或缩小碰撞体积。[验证记录](fixes/v0.27.17.5/README.md)

## v0.27.17.4 · 2026-11-08

针对 `slot1(2).itsave` 的持续卡顿，隐身侦测从全场单位扫描改为侦测者／近身步兵索引，实时保留阵营、存活、乘员、世界与距离判断；AI 先比较目标优先级，再为可能胜出的候选检查部队武器；小地图矿点按空间格聚合，保留原来的首个匹配和迷雾规则。未降低模拟速度或停用玩家自动行为。后台同档性能对照、规则等价与既有能力回归见 [验证记录](fixes/v0.27.17.4/README.md)。仍存在建筑更新、战斗和迷雾慢帧，未宣称达到 20～30 ms。

## v0.27.17.3 · 2026-11-08

建筑施工仅增加新完成进度对应的生命，不再每帧按进度重写血量；资金不足暂停施工时不回血，完工不强制回满。施工与放置建造动画期间都可正常受击、摧毁。[验证记录](fixes/v0.27.17.3/README.md)

## v0.27.17.2 · 2026-11-08

遭遇战参战方出局后清理该家所有残余单位和建筑，包含运输乘员、舰载机及英雄复活残骸；播放无连锁伤害的炸毁效果，不产生额外击杀／助攻奖励。出局状态持久化，阻止生产、建筑施工与延迟增援重新入场。仍按既有短局／歼灭战规则判定出局，同盟有其他存活成员时继续对局。[验证记录](fixes/v0.27.17.2/README.md)

## v0.27.17.1 · 2026-11-08

修正仅兵营／工厂建造才校验已有出口的问题，电厂、科技、矿场与围墙等 AI 选址均保留出厂通道。堵门部队分批停车或绕行；固定出口持续堵塞、有限搜索未找到绕路、几何验证移除一座即可畅通时，允许出售己方围墙或重复建筑，保护关键设施并限制频率。[验证记录](fixes/v0.27.17.1/README.md)

## v0.27.17.0 · 2026-11-08

每家 AI 保留 64 总单位上限，32 总单位触发主力出征，留 6 个战斗守军，支援单位不编入；后续战斗单位对半增援／留守，守军不足 6 个优先补齐。海豹／伊文采购权重再降 75%，尤复天启／光棱提高 30%；排除普通作战采购里的工程师，受击部队就地反击射程内攻击者，优先处理附近建筑。凶残回营与增援逻辑遵守出征分工。[验证记录](fixes/v0.27.17.0/README.md)

## v0.27.16.9 · 2026-11-08

镜头速度增加实时调节与保存，战斗设置可滚动；多家 AI 战略决策分帧处理，复用建造候选并预计算 SHP 动画几何，减少运行时重复计算。同档移动 P95 约 74～76 ms，尚未达到 30 ms；内存专项暂停。[验证记录](fixes/v0.27.16.9/README.md)

## v0.27.16.8 · 2026-11-08

边缘滚屏与方向键镜头移动提速 1.5 倍，默认 780 → 1170 屏幕像素/秒；保留旧速度设置比例，上下左右按屏幕轴补偿缩放，斜向归一化。[验证记录](fixes/v0.27.16.8/README.md)

## v0.27.16.7 · 2026-11-07

电脑选址先快速排除不可能接触的圆形阻挡，再保留原精确碰撞校验；同次决策复用工业工厂折扣，放置建筑后重新查询。单电脑入口与多方入口共同使用短期决策缓存。玩家指令、采矿和 1 倍速时钟不降频。[复测与交付](fixes/v0.27.16.7/README.md)

## v0.27.16.6 · 2026-11-07

大型战局使用工作线程计算同盟视野。待命电脑部队降低空扫频率，受击唤醒；同次采购复用可见敌军的克制评分。[实现与帧耗时](fixes/v0.27.16.6/README.md)

## v0.27.16.5 · 2026-11-07

优化大军追击与局部避让、建筑刷格、雷达矿点和车体炮塔阴影。[对照来源、同档慢帧及回归](fixes/v0.27.16.5/README.md)

## v0.27.16.4 · 2026-11-07

优化大型战局的 AI 选址、矿车泊位、海军目标筛选及开火揭雾。同档两轮慢帧仍超出 30 毫秒预算。[完整记录](fixes/v0.27.16.4/README.md)

## v0.27.16.3 · 2026-11-06

窗口模式从战场越界可继续滚屏；减少大规模战局的建筑视野、动画和近距离碰撞计算。[范围与实测](fixes/v0.27.16.3/README.md)

## v0.27.16.2 · 2026-11-06

优化大规模行军寻路、避让和索敌。[回放与 CPU 分项](fixes/v0.27.16.2/README.md)

## v0.27.16.1 · 2026-11-06

用 327 单位、155 座建筑的凶残 3 存档回放定位持续卡顿，减少设施与乘员武器查询，合并同盟侦察范围计算。[帧耗时与 CPU 分项](fixes/v0.27.16.1/README.md)

## v0.27.16 · 2026-11-06

炉火契约可在英雄分类预览、兑换；技能卡演示加入英雄入口与金色扫光。[验证记录](fixes/v0.27.16/README.md)

## v0.27.15.3 · 2026-11-06

修复刷新遭遇战预览时出生点消失。此修复随 v0.27.16 试玩包交付。[复现与验证](fixes/v0.27.15.3/README.md)

## v0.27.15.2 · 2026-11-06

修复战略武器提示过滤掉电脑盟友闪电风暴的问题。[验证记录](fixes/v0.27.15.2/README.md)

## v0.27.15.1 · 2026-11-06

修复武装采矿车在畅通的精炼厂入口等待友军让路，导致整队停止卸货的问题。[回放与验证](fixes/v0.27.15.1/README.md)

## v0.27.15 · 2026-11-06

小水域船厂降低订船频率，同一电脑在同一水域的船厂共用巡逻配额。可见敌舰占优时允许增援。[规则与回归](fixes/v0.27.15/README.md)

## v0.27.14.1 · 2026-11-06

Shift＋空格显示可见目标的血条，只有玩家自己的单位和建筑显示血量数字。有盾时盾条持续显示。[验证记录](fixes/v0.27.14.1/README.md)

## v0.27.14 · 2026-11-06

电脑会为战斗要塞安排步枪乘员，兵营按空位补充美国大兵；两阵营调整常规生产评分。[更新记录](fixes/v0.27.14/README.md)

## v0.27.13 · 2026-11-06

电脑满 64 个现役单位主动进攻，满编后减至 32 个或以下按难度加速补兵。[规则与验证](fixes/v0.27.13/README.md)

## v0.27.12.2 · 2026-11-06

修复军舰驶入尤复低木桥的水路判定，并处理旧档中已经停在低桥内的舰船。[验证记录](fixes/v0.27.12.2/README.md)

## v0.27.12.1 · 2026-11-06

尤复原图按原版地格规划路线，地面部队被挤出桥沿后可回到可通行位置并继续原命令。[复现与验证](fixes/v0.27.12.1/README.md)

## v0.27.12 · 2026-11-06

AI 命令和寻路排队时优先调度交火单位，后方队列每帧仍能推进。[权重规则与验证](fixes/v0.27.12/README.md)

## v0.27.11.4 · 2026-11-06

玩家部队在高负载下保持常规追击频率，重算路线和脱困可直接执行。[验证记录](fixes/v0.27.11.4/README.md)

## v0.27.11.3 · 2026-11-06

优化大部队集中寻路和大存档覆盖时的停顿。[同档对照与兼容性验证](fixes/v0.27.11.3/README.md)

## v0.27.11.2 · 2026-11-06

每家遭遇战 AI 的单位制造上限由 256 调为 64。[更新记录](fixes/v0.27.11.2/README.md)

## v0.27.11.1 · 2026-11-06

自动采矿按当前路点检测进展，卸矿口优先接纳已抵达车辆，并可从岸边拥堵中恢复。[验证记录](fixes/v0.27.11.1/README.md)

## v0.27.11 · 2026-11-06

遭遇战所有电脑共用每帧 128 个单位的调度与寻路名额。持续慢帧时依次减至 64、32、16，恢复流畅后逐档回升。[更新与回放](fixes/v0.27.11/README.md)

## v0.27.10 · 2026-11-06

单对手与多家遭遇战的 AI 单位制造上限为每家 256，空出名额后自动续产。[验证记录](fixes/v0.27.10/README.md)

## v0.27.9.5 · 2026-11-06

防空炮命中下降中的伞兵时，原版爆炸、像素 BLAST 和受击飘字按目标的实际高度投影。[验证记录](fixes/v0.27.9.5/README.md)

## v0.27.9.4 · 2026-11-06

选中或悬停己方单位和建筑时，血条左下显示阵营色编队数字。兼容多编队和旧存档。[验证记录](fixes/v0.27.9.4/README.md)

## v0.27.9.3 · 2026-11-06

修复矿场靠近地图边缘时，卸空的矿车卡在出口、后车满载却无法进站的问题。[更新记录](fixes/v0.27.9.3/README.md)

## v0.27.9.2 · 2026-11-06

修复炉火「龙卫截空」等大纹理被动图标撑高战场技能栏的问题。[验证记录](fixes/v0.27.9.2/README.md)

## v0.27.9.1 · 2026-11-06

大部队拥堵时分帧重算路线，多家电脑错开集结调度，并减少交战时的重复射程、武器和碾压判定。[槽位 2 对照](fixes/v0.27.9.1/README.md)

## v0.27.9 · 2026-11-06

多家遭遇战接入单对手 AI 的经营、驻防、兵种操作、海战和超武决策。各家从自己的产线购买部队，按结盟关系和本方视野选择目标，分帧下达攻击命令。[行为与回归](fixes/v0.27.9/README.md)

## v0.27.8.2 · 2026-11-06

单对手和多家遭遇战 AI 根据敌方基洛夫数量调整防空塔、兵营和战车工厂的采购目标。[规则与验证](fixes/v0.27.8.2/README.md)

## v0.27.8.1 · 2026-11-06

英雄养成页可单独更换英雄皮肤。读档后按保存的英雄外观重建材质和特效，普通兵种继续使用单位改造中的涂装。[更新记录](fixes/v0.27.8.1/README.md)

## v0.27.8 · 2026-11-06

点击单位或建筑查看生命值，Shift＋空格切换当前画面全部可见目标的血量。查看自己的目标时显示整数盾量，其他阵营只显示盾条比例。[更新记录](fixes/v0.27.8/README.md)

## v0.27.7.3 · 2026-11-06

修复慢帧时 1 倍移动和攻击计时被拖慢的问题。F8 快照新增当前物理频率。[同档对照](fixes/v0.27.7.3/README.md)

## v0.27.7.2 · 2026-11-06

AI 入侵者和黑鹰打空弹药或失去目标后会返回本方机场。多家遭遇战的地面行军和基地回防指令不再打断返航、停靠和补弹。[更新记录](fixes/v0.27.7.2/README.md)

## v0.27.7.1 · 2026-11-06

大部队追击与战争迷雾按帧耗时降频。首次攻击指令和紧急揭雾即时处理，F8 快照记录当前档位和重算次数。[对照测试](fixes/v0.27.7.1/README.md)

## v0.27.7 · 2026-11-06

可见的带盾建筑和单位在血条上方显示剩余盾量。凶残3建筑每次吸收伤害时显示实际抵消的数值，穿盾命中同时列出生命损失。[更新记录](fixes/v0.27.7/README.md)

## v0.27.6.2 · 2026-11-06

多家遭遇战的盟军会造爱国者飞弹，苏联会造防空炮。发现敌机时会提早设防，普通及以上难度可补至两座。[更新记录](fixes/v0.27.6.2/README.md)

## v0.27.6.1 · 2026-11-06

修复大型对局连续补算物理帧、画面长时间没有刷新的问题。减少远处建筑的索敌几何检查和突击队的副武器查询，F8 快照新增每个画面帧对应的物理步数。[实时对照](fixes/v0.27.6.1/README.md)

## v0.27.6 · 2026-11-06

盟苏电脑完成作战实验室后，会根据本方资金、供电和现有订单扩建兵营与战车厂，并用多座工厂同时出兵。[更新记录](fixes/v0.27.6/README.md)

## v0.27.5 · 2026-11-06

新增可改键的战斗性能快照（默认 F8）。每次保存独立 JSON，方便对比同一局流畅时和卡顿时的状态。[使用说明](fixes/v0.27.5/README.md)

## v0.27.4.1 · 2026-11-06

多家电脑分帧下达进攻命令，单位开始追击时复用刚规划的路线。尤复原版地图重建建筑阻挡时复用静态地形。[现场与长局验证](fixes/v0.27.4.1/README.md)

## v0.27.4 · 2026-11-06

盟苏矿车自动采矿时可以驶向黑雾中的可达矿点。尤复地图优先采附近矿区，附近找不到矿时再搜索全图。[更新记录](fixes/v0.27.4/README.md)

## v0.27.3.6 · 2026-11-06

盟苏电脑会接着建空指部或雷达、作战实验室，并从本国工厂生产已解锁的高级兵种。[更新记录](fixes/v0.27.3.6/README.md)

## v0.27.3.5 · 2026-11-06

炉火的护盾冷却与姿态切换分开。护盾冷却期间仍可用 W 卧倒获得部署火力，再按起身。[更新记录](fixes/v0.27.3.5/README.md)

## v0.27.3.4 · 2026-11-06

入侵者战机被击落时，机组随战机损失。[更新记录](fixes/v0.27.3.4/README.md)

## v0.27.3.3 · 2026-11-06

灰熊、犀牛英雄出场和复活会在小地图闪烁标出各敌方基地。Windows 战斗光标随系统指针移动，采矿寻路按需展开。[更新记录](fixes/v0.27.3.3/README.md)

## v0.27.3.2 · 2026-11-06

战斗界面按控件的新增与样式变化刷新皮肤。开局或读档时按兵种准备步兵贴图，减少重装大兵第一次进入画面时的停顿。槽位 2 的移动慢帧 P95 从 28.6 毫秒降至 23.5～23.7 毫秒。[实测记录](fixes/v0.27.3.2/README.md)

## v0.27.3.1 · 2026-11-06

维修入口或等候点被挡时，车辆保留维修目的地和当前可达路线。通行网格变化后，沿旧路线行驶的单位分帧重新寻路。[存档对照](fixes/v0.27.3.1/README.md)

## v0.27.3 · 2026-11-06

扩展遭遇战每带一名电脑盟友，胜利收益减少 10%，最多减少 30%。敌对电脑的最低难度每高于最强电脑盟友一档，补回 5 个百分点，最高为原奖励的 100%。[更新记录](fixes/v0.27.3/README.md)

## v0.27.2.1 · 2026-11-06

敌方战略武器栏和位置警报只显示核弹、闪电风暴、超时空传送和铁幕。空降、侦察机和力场护盾按普通侦察视野显示。[更新记录](fixes/v0.27.2.1/README.md)

## v0.27.2 · 2026-11-06

按尤复地图格换算建造距离；同一结盟组可以在盟友建造场附近放置自己的建筑。[更新记录](fixes/v0.27.2/README.md)

## v0.27.1 · 2026-11-06

每家电脑可独立选择难度。点参战表的出生点按钮，再点地图编号即可换位。困难通关任务与胜利皮肤按敌对电脑中的最低难度结算。[更新记录](fixes/v0.27.1/README.md)

## v0.27.0.4 · 2026-11-06

AI 夜鹰会飞到远处海豹附近的可降落地面，双方前往同一个接人点。[更新记录](fixes/v0.27.0.4/README.md)

## v0.27.0.3 · 2026-11-06

修复海豹部队登夜鹰时逐帧重复寻路。运输机停在不可步行的地点时，乘员保留当前路线，AI 可以到可达处接人。[更新记录](fixes/v0.27.0.3/README.md)

## v0.27.0.2 · 2026-11-06

优化 RA2 天启皮肤的星环、七星连线和双炮命中裂纹，同一存档齐射中位帧耗时从 29.6 降至 20.0 毫秒。[更新记录](fixes/v0.27.0.2/README.md)

## v0.27.0.1 · 2026-11-06

灰熊和犀牛英雄出场或复活时，会同时照亮所有敌对参战方的基地，包括收起的基地车；同组盟友共享侦察视野。[更新记录](fixes/v0.27.0.1/README.md)

## v0.27 · 2026-11-06

遭遇战大厅直接展开参战表，可按地图席位添加电脑、选择国家和结盟组，进行混战或与 AI 结盟。[更新记录](fixes/v0.27/README.md)

## v0.26.9 · 2026-11-06

技能卡池和英雄养成都能打开炉火的独立演示。双卡可分别选等级，播放时可暂停、慢放和拖动。[更新记录](fixes/v0.26.9/README.md)

## v0.26.8 · 2026-11-06

新增炉火契约、英雄专属任务面板、手动部署 W、防空召唤被动和卧倒贴图。[更新记录](fixes/v0.26.8/README.md)

## v0.26.7.1 · 2026-11-06

单位遇到停在路上的友军会重新规划绕行。途中建筑暂时封住通道时保留原目的地，通道打开后继续前进。[更新记录](fixes/v0.26.7.1/README.md)

## v0.26.7 · 2026-11-06

新增 20 级后勤养成「矿车交矿增收」，在新开的扩展对局中提高己方矿车交矿收入。[更新记录](fixes/v0.26.7/README.md)

## v0.26.6.7 · 2026-11-06

修复敌方超武只有发动警报、发射设施随后又被迷雾遮住的问题。建成即可听到侦测警告并看到位置。[更新记录](fixes/v0.26.6.7/README.md)

## v0.26.6.6 · 2026-11-06

步兵现在会按实际身体宽度穿过建筑门口。门内待命的友军会检查两侧空位，在足够通过时侧身让路。[更新记录](fixes/v0.26.6.6/README.md)

## v0.26.6.5 · 2026-11-06

修复 AI 驱逐舰遭岸上步兵攻击时，仍执着于原对舰目标而错过还击的问题。[更新记录](fixes/v0.26.6.5/README.md)

## v0.26.6.4 · 2026-11-06

修正尤复地图金矿、宝石、矿钻和油井废墟的色板，补上油井的原版爆炸冲击环。1 倍速下，每座己方油井平均每分钟产出 180 资金。[更新记录](fixes/v0.26.6.4/README.md)

## v0.26.6.3 · 2026-11-06

修复光棱坦克普通右键攻击射程外目标时，因前方桥面被堵而停在原地的问题。[更新记录](fixes/v0.26.6.3/README.md)

## v0.26.6.2 · 2026-11-06

减少大部队的自动 W 装配查询、重复鼠标拾取和索敌计算，验证使用三份来自 Ryzen 7 3700X 的实战存档。[更新记录](fixes/v0.26.6.2/README.md)

## v0.26.6.1 · 2026-11-06

修复大黄蜂飞到目标正上方后无法投弹、目标提前消失后在野外降落，以及追着移动航母无法落舰的问题。[更新记录](fixes/v0.26.6.1/README.md)

## v0.26.6 · 2026-11-06

凶残3 增加 50 级后勤、37 级兵种改造、建筑护盾与分兵回防。扩展模式 150% 起压，最高趋近 225%；防御塔最终冷却 ×0.8，AI 坦克最终受伤 ×0.9。[更新记录](fixes/v0.26.6/README.md)

## v0.26.5.1 · 2026-11-06

坦克按实际车宽判断建筑夹道，偏侧接近时可对准入口穿行，停在门内的友军按所需距离让路。[更新记录](fixes/v0.26.5.1/README.md)

## v0.26.5 · 2026-11-06

新对局按四分之一计算局外战斗属性增量。凶残1 后勤／改造 20／12 级，凶残2 为 40／32 级，维持既有难度属性。战斗顶栏显示 AI 难度。[更新记录](fixes/v0.26.5/README.md)

## v0.26.4 · 2026-11-06

北辰与铁脊的重装生存 5 级改为主炮可对空，使用当前主炮伤害的 50%。原有爆炸致命一击保护继续生效。已部署步兵按自身的碾压规则处理。[更新记录](fixes/v0.26.4/README.md)

## v0.26.3 · 2026-11-06

按尤复的弹道与弹头规则判定围墙射界和伤害。普通地面步枪无法隔墙射击，缺口打开后恢复射击。[更新记录](fixes/v0.26.3/README.md)

## v0.26.2.1 · 2026-11-06

六张尤复原图恢复原始矿格密度、矿钻和按包采收，修复扩展模式反复换矿和空矿自行回填。[更新记录](fixes/v0.26.2.1/README.md)

## v0.26.1.1 · 2026-11-06

苏联战车工厂采用与盟军工厂相同的生产计时，单建造厂、正常供电、1 倍速下花费 2000 资金，21 秒就绪。[更新记录](fixes/v0.26.1.1/README.md)

## v0.26.1 · 2026-11-06

按住右键拖动可像中键一样平移镜头，拖动结束时不会给部队下令。技能瞄准期间也可拖动查看战场，单击右键取消瞄准。[更新记录](fixes/v0.26.1/README.md)

## v0.26.0.2 · 2026-11-06

移除海豹部队的旧版部署技能，读档时恢复错误卧倒的海豹。C4 由攻击建筑触发。部署与 C4 专项共 192 项通过。[更新记录](fixes/v0.26.0.2/README.md)

## v0.26.0.1 · 2026-11-05

修正凶残 2 对数盾的结算范围：养成、抽卡技能、被动和命中追加增伤合并后，在受击端统一压缩最终伤害；超过同武器／军衔／目标防御基础伤害的 200% 后压缩，渐近上限 350%。新对局关闭旧的攻击属性预压缩，旧战斗保留原规则。894 项无窗口检查通过。见[更新记录](fixes/v0.26.0.1/README.md)。

## v0.26 · 2026-11-05

轻量性能整理：正常供电建筑不再因电力角标每帧重绘；RA2 发光动画复用材质；挂件固定变换按参数变化缓存；弹道尾迹复用坐标变换及相邻点视野查询。攻击结算、射程、冷却和原动画速率不变。1214 项后台检查通过，尾迹图形对照一致；未开展整帧 FPS 基准，不宣称解决全部卡顿。见[检查与更新记录](fixes/v0.26/README.md)。

## v0.25.82 · 2026-11-05

新增 Deep Freeze、River Rampage、Spirit of Mojo One 三张尤复原图及预览；兼容稀疏地形记录，保留前三张地图的数据指纹和存档。675 项无窗口检查通过，视觉表现待使用者确认。见[更新记录](fixes/v0.25.82/README.md)。

## v0.25.81 · 2026-11-05

凶残 2 新开的扩展遭遇战压缩玩家超过 200% 的养成攻击倍率，渐近上限 350%。全局、兵种和英雄训练合并计算；技能、军衔、武器克制与目标护甲保持原规则，旧战斗存档不追改。681 项后台断言通过；英雄装配旧测试存在退出资源清理警告，详见[记录](fixes/v0.25.81/README.md)。

## v0.25.80 · 2026-11-05

导入三张本机尤复原图，加入大厅预览、实际地形与矿区、双层桥面通行和存档校验；高低差及部分中立物件仍属适配缺口。见[更新记录](fixes/v0.25.80/README.md)。

## v0.25.79 · 2026-11-05

新增凶残 2：AI 战斗后勤 10 级、兵种火力／装甲改造 8 级，94 项后台检查通过。养成溢出的对数盾曲线仍待确认，本版尚未启用。见[记录](fixes/v0.25.79/README.md)。

## v0.25.78 · 2026-11-05

挂件编辑增加 XYZ 彩色旋转环、三轴角度输入与 W/E/R/T、选轴和微调快捷键；三视图、战场骨骼挂点及保存数据同步。旧俯仰与尺寸兼容，69 项隔离图形检查通过。见[更新记录](fixes/v0.25.78/README.md)。

## v0.25.77 · 2026-11-05

补充舰船／飞机普通卡：排水抢修、锚定校射、掠翼机动、巡航瞭望；接入抽取、四级培养、实际战斗与模型演示。99 项定向检查及 370 项既有回归通过。见[更新记录](fixes/v0.25.77/README.md)。

## v0.25.76.1 · 2026-11-05

灰熊装饰重绘减负与结晶参数去重，保留战斗即时反馈。1512 项断言通过；不宣称整体卡顿消除。见[记录](fixes/v0.25.76.1/README.md)。

## v0.25.76 · 2026-11-05

技能培养下拉列表显示「已获得／未获得」，已获得卡牌同时显示实际培养等级 Lv.0～3；获得或升级后自动刷新并保留当前选择。见[更新记录](fixes/v0.25.76/README.md)。

## v0.25.75 · 2026-11-05

RA3 顶部、悬浮与尾部挂件新增整体缩放和 XYZ 分轴拉伸；Shift 拖中心缩放、拖轴拉伸，三视图与战场共用保存尺寸，仍按一次调整收取 100 军需券。36 项隔离图形回归断言通过，隐藏桌面截图检查通过。见[更新记录](fixes/v0.25.75/README.md)。

## v0.25.74.2 · 2026-11-05

修复灰熊烟幕弹等抽取技能被免费注入固有 Q。抽卡技能不能作为默认 Q；需获得并装配到 W。旧档清除遗留 Q 入口，保留真实 W 的对象、冷却和卡牌拥有权；新规则允许明确选择烟幕弹作为 W。403 项无窗口断言通过。见[更新记录](fixes/v0.25.74.2/README.md)。

## v0.25.74.1 · 2026-11-05

英雄坦克护盾实际受损后，残盾不再恢复或继续增长，也不刷新持续时间；破碎或自然到期清零后才开始新一轮积攒。同步实战说明和演示，旧档保留盾量及剩余时间并锁住残盾。389 项无窗口断言通过。见[更新记录](fixes/v0.25.74.1/README.md)。

## v0.25.74 · 2026-11-05

英雄独立保存 W 主动与被动装配，共享卡牌拥有权／培养等级；继续继承普通兵种数值改造，并在英雄页显示继承等级和生效倍率。旧档首次复制本体装配，新局冻结英雄配置，旧战斗保留原装配。170 项无窗口断言通过，隔离桌面截图已检查。见[更新记录](fixes/v0.25.74/README.md)。

## v0.25.73 · 2026-11-05

新增六种复杂遭遇战布局，共九种可选；支持三档地图尺寸、预建基地与基地车开局、布局偏好记忆及战斗存档。岛图 AI 优先生产运输船，桥面与桥下水道仍分层通行。419 项无窗口断言通过。详情及原版地图导入边界见[更新记录](fixes/v0.25.73/README.md)。

## v0.25.72 · 2026-11-05

单位改造新增「转入涂装」入口，自动选择当前兵种与所属分类；必要时取消阻挡该兵种的专属外观筛选。支持涂装、挂件、武器特效的现有装配流程，返回改造页保留兵种和滚动位置、同步最新外观。190 项无窗口断言通过，详见[更新记录](fixes/v0.25.72/README.md)。

## v0.25.71 · 2026-11-05

两张超时空许可卡改装在目标超时空兵种的被动槽；冻结开局装配后由己方普通海豹／疯狂伊文累计击杀／引爆，执行者无需装卡。旧装配安全迁移、旧战斗冻结进度保留，成长表修正为次数，演示区分装配对象与任务执行者。1374 项无窗口断言通过，并检查隔离截图。见[更新记录](fixes/v0.25.71/README.md)。

## v0.25.70 · 2026-11-05

建筑预约 3 级、单位预约 5 级各合并成一张升级卡，显示当前等级、当前／下一等级容量及研究费用；可在卡内选择新对局的生效等级或关闭。原有购买、价格和研究奖励进度保留。61 项无窗口断言通过，视觉待确认。见[更新记录](fixes/v0.25.70/README.md)。

## v0.25.69 · 2026-11-05

连锁放电不再消耗三次后直接结束：8 秒内每次普通电击均可分叉，仅前三次主攻击增伤，第四次起分支按未强化主伤计算。等级倍率和冷却不变；说明末尾显示持续时间，演示包含次数用完后继续分叉和到期恢复普通攻击。1200 项无窗口断言通过，详见[更新记录](fixes/v0.25.69/README.md)。

## v0.25.68.2 · 2026-11-05

打开战场被动／天赋详情时暂停对局，关闭或 Esc 后恢复原暂停状态；原本手动暂停的对局继续保持暂停，详情滚动与关闭仍可操作。128 项无窗口检查通过。见[更新记录](fixes/v0.25.68.2/README.md)。

## v0.25.68.1 · 2026-11-05

英雄血条下方增加青色“护盾 当前值／上限”，展开与收起菜单都保留，受击与恢复实时更新；零护盾显示上限，普通单位和复苏残骸隐藏。737 项无窗口断言通过，实际画面待确认。见[更新记录](fixes/v0.25.68.1/README.md)。

## v0.25.68 · 2026-11-05

9 张单兵种专属抽取卡在演示区域使用对应单位模型，替换施放者三角标记；按 allowed_units 自动选择，切换释放旧模型，拖动进度与等级切换同步。修复幻影冻结展示模型的未初始化特效黑底。专项 67 项、卡牌演示 1035 项通过，已做隔离桌面截图检查。见[更新记录](fixes/v0.25.68/README.md)。

## v0.25.67.2 · 2026-11-05

英雄护盾改为可反复恢复：连续静止、不普攻、未受击满 3 秒，先增加最大生命 15% 的护盾，再每秒增加 5%，上限 50%；受击、移动和普攻重置等待，技能本身不打断，残盾不再锁死。说明、战场详情和演示同步。1440 项无窗口断言通过。见[更新记录](fixes/v0.25.67.2/README.md)。

## v0.25.67.1 · 2026-11-05

英雄护盾一旦受击，本轮残盾停止增长；破盾或自然到期清零后，重新静止 3 秒才能蓄盾。未受击的首次护盾仍可逐步增长到 50%。受击锁定随战斗存档保留，详情及演示同步。1403 项无窗口断言通过，演示画面待确认。见[更新记录](fixes/v0.25.67.1/README.md)。

## v0.25.67 · 2026-11-05

掩护倒车可向任意方向点选畅通地面，按原车体转速先让车尾朝向目标，再直线倒车，最多 3 格；炮塔继续攻击，实际倒车才触发回血。路线预览、说明、转向与回血演示同步。专项 42 项、演示回归 1035 项通过；扩展 academy 检查另有 4 条旧卡牌适用范围断言失败，详见[更新记录](fixes/v0.25.67/README.md)。

## v0.25.66 · 2026-11-05

叠层天赋增加脚底分段光环与层数，青／绿／金／紫区分第 1～4 层；实战、天赋演示与相位稳流卡牌演示共用显示。覆盖停火蓄电、辐射扩散、收割者主副目标 Heat 和相位稳流；1591 项无窗口断言通过。画面待确认。见[更新记录](fixes/v0.25.66/README.md)。

## v0.25.65 · 2026-11-05

聚焦射击与空尖弹差异化：聚焦在 6 秒内缩短新一轮武器装填 20／25／30／35%，基础技能冷却 20 秒；空尖弹保留单发伤害成长。步兵、防御建筑、碉堡驻军与冷却圈同步，演示改为上下射击频率对照，图标增加装填标记。354 项战斗／装配与 1035 项演示检查通过，隔离桌面核对界面。见[更新记录](fixes/v0.25.65/README.md)。

## v0.25.64 · 2026-11-05

超时空许可任务无需先建实验室即可累计；保留间谍窃取科技的独立解锁途径，生产前置与提示按两条路线分别判断。专项及相关回归 1931 项断言通过；更广提示回归有一条已在修改前快照复现的国家限制旧断言失败，未计为通过。见[更新记录](fixes/v0.25.64/README.md)。

## v0.25.63.1 · 2026-11-05

英雄天赋列表「已生效」改为绿色、「待解锁」改为灰色，等级与说明保持原色。324 项无窗口断言通过，配色待确认。见[更新记录](fixes/v0.25.63.1/README.md)。

## v0.25.63 · 2026-11-05

涂装工房新增浏览记忆：保存分类、三类各自的单位／建筑选择、专属外观筛选及每个单位滚动位置；退出再进或重新启动后恢复，失效选项安全回退。12 项无窗口检查通过，不改装配、解锁或货币。见[更新记录](fixes/v0.25.63/README.md)。

## v0.25.62 · 2026-11-05

静止护盾说明／演示移入英雄坦克「重装生存」0 级，局内详情同步分类。破盾新增扩散至真实 2 格范围的蓝白双层冲击波，1.2 秒内消退；护盾和伤害数值保持。1205 项无窗口断言通过，演示脚手退出仍有已有资源泄漏日志；实际效果待使用者确认。见[更新记录](fixes/v0.25.62/README.md)。

## v0.25.61 · 2026-11-05

单位改造上方适用技能卡成长表新增快速装配到 W／被动按钮，无需滚动到底部；未获取或不适用时灰置，已装配标明，替换后立即保存并保持兵种与滚动位置。18 项无窗口检查通过，并在隔离桌面核对布局。见[更新记录](fixes/v0.25.61/README.md)。

## v0.25.60.3 · 2026-11-05

修正护盾完全吸收仍闪生命条、飘 0 的误导反馈；区分护盾吸收与破盾后生命损失。详情增加盾量、时限及最近一次护盾受击记录。444 项无窗口检查通过，涵盖实际炮弹／导弹／炸弹命中及伤害入口，未复现数值绕盾；实际对局症状尚待复核。见[更新记录](fixes/v0.25.60.3/README.md)。

## v0.25.60.2 · 2026-11-05

英雄天赋切换预览等级后重置为 0 秒并播放，沿用切换天赋从头播放，保留速度选择。其他演示仍保持切等级时的播放位置，拖进度条仍保持暂停。1035 项无窗口检查通过。见[更新记录](fixes/v0.25.60.2/README.md)。

## v0.25.60.1 · 2026-11-05

演示进度条点击、拖动或键盘调节均立即暂停，松手后不再自动恢复，按钮同步显示“继续”。保留手动继续／重播、慢放和切等级保持位置。1032 项无窗口演示回归通过。见[更新记录](fixes/v0.25.60.1/README.md)。

## v0.25.60 · 2026-11-05

技能传说黄、史诗紫、稀有蓝、普通白；仅单兵种卡归专属，多兵种卡独立分组并保留培养入口。连锁放电 0～3 级主伤害 +0／20／30／35%，分支为强化后主伤害的 10／30／50／100%；说明、成长表、演示和存读档同步。226 项战斗／界面回归、1012 项演示回归通过，隔离桌面核对画面。见[更新记录](fixes/v0.25.60/README.md)。

## v0.25.59 · 2026-11-05

英雄坦克复苏残骸头顶常显剩余秒数与进度条，读取实际复活计时，详情页同步；天赋演示改为完整 15 秒，支持暂停／拖动／慢放，结束展示已复活。858 项无窗口检查通过，显示效果待确认。见[更新记录](fixes/v0.25.59/README.md)。

## v0.25.58 · 2026-11-05

右侧指令甲板左侧增加收起箭头，隐藏后右缘保留展开按钮；隐藏区域恢复战场点选／框选和镜头可用范围，底部面板扩宽，生产继续且保留页签。26 项专项及 194 项选择回归通过，视觉待确认。见[更新记录](fixes/v0.25.58/README.md)。

## v0.25.57 · 2026-11-05

技能栏增加被动／天赋详情，显示本局冻结等级、实际被动说明、专属天赋数值、英雄天赋和临时效果；部署收割者保留详情。主菜单和战斗设置增加 27 项单键改绑、冲突拦截、保存及恢复默认，数字编队和鼠标组合保留。409 项无窗口检查通过，视觉待玩家确认。见[更新记录](fixes/v0.25.57/README.md)。

## v0.25.56.1 · 2026-11-05

修复技能卡演示手工名单遗漏超时空突击许可、超时空爆破许可。演示列表、数量及单位改造入口共用当前卡池，按卡牌 ID 派发动画，不依赖排序。补齐两张许可及五张普通卡演示，保留慢放、进度条、切等级保持播放位置。1012 项静默检查通过，隔离桌面截图检查通过。见[更新记录](fixes/v0.25.56.1/README.md)。

## v0.25.56 · 2026-11-05

五张普通卡保留抽取并改为分类装配；当前 20 张卡统一场景轮廓图标与适用说明。防御建筑补齐聚焦射击 W、复合装甲板、冷却、存档与驻军增伤，碉堡撤出入口保留。294 项分类／战斗检查、77 项磁暴线圈回归和 84 项 Auto W 回归通过，隔离桌面核对图标。见[更新记录](fixes/v0.25.56/README.md)。

## v0.25.55 · 2026-11-05

右侧指令甲板增加 Auto W 全开／全关，保留单独兵种设置。全局设置覆盖未生产兵种，可再单独调整，偏好与战斗存档继承。161 项静默检查通过。见[更新记录](fixes/v0.25.55/README.md)。

## v0.25.54 · 2026-11-05

单位改造的模型下方增加皮肤选择器，复用工房所有权与保存逻辑。切换即保存，未解锁显示获取条件且禁止装备，可恢复原版；不扣费、不跳页。162 项静默检查通过，视觉待确认。见[更新记录](fixes/v0.25.54/README.md)。

## v0.25.53.1 · 2026-11-05

原生、技能卡、英雄和单位专属天赋切换预览等级时保留绝对播放秒数、播放／暂停状态与速度，立即刷新模型、说明和进度。新周期短于当前位置时停在最后一帧；显式重播仍从头开始。778 项静默检查通过。见[更新记录](fixes/v0.25.53.1/README.md)。

## v0.25.53 · 2026-11-05

新增 40 核心的 Auto W 永久科技，9 张 W 接入各自触发条件；单位与部署收割者／磁暴线圈复用真实技能入口，按兵种保存开关。分区射击保留主目标与手动副目标，使用 80% 生命或 2 倍剩余血量门槛。1147 项无窗口断言通过，UI 与实玩待确认。见[更新记录](fixes/v0.25.53/README.md)。

## v0.25.52 · 2026-11-05

原生天赋、技能卡、英雄及现有专属天赋的动态演示加入 0.25×／0.5×／0.75×／1×、进度拖动和当前／总时长。拖动时暂停、释放恢复之前状态；切换等级或重播保留速度。见[更新记录](fixes/v0.25.52/README.md)。

## v0.25.51.1 · 2026-11-05

18 个兵种原生天赋从文字数值预览改为可播放动作演示，使用真实模型和当前天赋公式，支持未强化对照、0～3 级、暂停与重播。676 项演示检查及 780 项玩法回归通过，完成隔离桌面渲染核验。演示采用简化机制特效，不是完整战斗模拟。见[更新记录](fixes/v0.25.51.1/README.md)。

## v0.25.51 · 2026-11-05

两张史诗被动接入卡池与碎片兑换。新扩展对局中，实验室建成后携卡海豹累计 10／8／5／3 次击杀解锁超时空突击队，携卡伊文累计 5／4／3／1 次装弹引爆解锁超时空伊文；本局保存、下局归零。心灵突击队暂隐藏。2373 项静默断言通过，UI 待玩家确认。见[更新记录](fixes/v0.25.51/README.md)。

## v0.25.50.1 · 2026-11-05

修复技能瞄准圈重复等距投影的倾斜；震荡脉冲使用独立 1.8 秒分层电磁波、游走电弧和火花，保留伤害／范围／冷却。碉堡射程改为 0～3 级四档约 6.63／7.25／7.88／8.5 格，旧三档科技／天赋免费迁至新 1／2／3 级，旧战斗保留原射程。450 项静默检查通过，另完成隔离桌面投影与特效阶段截图核验。见[更新记录](fixes/v0.25.50.1/README.md)。

## v0.25.50 · 2026-11-05

碉堡射程从科技树迁至单位改造的建筑专属天赋，三档对应 0／1／2 级，约 6.83／7.67／8.5 格。支持升级、开关、专属筛选及范围预览；旧购买免费继承，旧对局沿用当时科技。91 项静默检查通过，见[更新记录](fixes/v0.25.50/README.md)。

## v0.25.49 · 2026-11-05

技能栏新增顺时针圆形冷却进度：顶部起转，未恢复扇区压暗，中央保留秒数；单位 Q/W/E 和磁暴线圈 W 读取实际计时，养成缩短冷却同步显示。98 项逻辑检查与隔离桌面渲染通过。见[更新记录](fixes/v0.25.49/README.md)。

## v0.25.48.1 · 2026-11-05

未解锁天赋直接按合计费用解锁，优先使用已有点数与格子；删除单位页／商店独立买点入口。单次原子保存、失败整体回滚，1284 项检查通过。见[更新记录](fixes/v0.25.48.1/README.md)。

## v0.25.48 · 2026-11-05

震荡脉冲移除 RA3 磁暴坦克，加入尤复磁暴线圈。补齐建筑的单位改造装配、W 按钮与热键、范围预览、冷却和存读档；旧 RA3 装配失效，卡片与培养等级保留。302 项静默逻辑检查通过，见[更新记录](fixes/v0.25.48/README.md)。

## v0.25.47.2 · 2026-11-05

英雄养成与单位改造持久化选中对象、筛选和滚动位置，切页／重开恢复，购买刷新不回顶部。独立 ConfigFile 不改养成余额。见[更新记录](fixes/v0.25.47.2/README.md)。

## v0.25.47.1 · 2026-11-05

天赋点改为单位页直接购买，读取现有价格，购买后停留当前兵种并刷新余额和点数。481 项检查通过，见[更新记录](fixes/v0.25.47.1/README.md)。

## v0.25.47 · 2026-11-05

截图所示三项后勤升级开放至 20 级，保留旧等级、原效果和费用曲线；离线硬上限由 12 小时提高至 26 小时以覆盖最高仓储容量。64 项无窗口验证通过。见[更新记录](fixes/v0.25.47/README.md)。

## v0.25.46.2 · 2026-11-05

技能卡演示入口改为读取实际演示列表数量，当前 13 张，不再写死“四组／八张”。见[更新记录](fixes/v0.25.46.2/README.md)。

## v0.25.46.1 · 2026-11-05

优化普通犀牛橘黄色「余烬重钢」沙土环绕，48 次逐粒绘制改为两片共享网格，保留前后遮挡、停车淡出和受击护壁。1449 项检查通过；真实存档移动中位帧耗时减少约 26%～29%，仍有尖峰，未宣称稳定 60 FPS。见[完整证据](fixes/v0.25.46.1/README.md)。

## v0.25.46 · 2026-11-05

技能强化改为 0～3 级专属天赋，旧 1～6／7～13／14～20 级折算为 1／2／3 级；取消运输养成并退款。收割者分区射击进入 W 抽卡池，协同瞄准保留；MCV 车形态与犬类正面防御接入实际伤害。见[规则与验证](fixes/v0.25.46/README.md)。

## v0.25.45 · 2026-11-05

灰熊／犀牛英雄战术中枢 0 级追加静止蓄盾、受击优先扣盾、破盾范围伤害，以及显示、演示和存读档。规则与 159 项验证见[更新记录](fixes/v0.25.45/README.md)。

## v0.25.44 · 2026-11-05

震荡脉冲不再使用固定伤害，四级为自身当前攻击力的 40／60／80／100%；读取普通美国大兵部署武器的 5 格射程作为半径。更新卡面、演示、旧档技能与旧局后续生产，保留已购等级和剩余冷却。见[规则与 1702 项验证](fixes/v0.25.44/README.md)。

## v0.25.43 · 2026-11-05

英雄随行护卫／战术中枢、战场生存／重装生存升级费用统一递增：40／120／240／400／600 战略核心。报价、余额禁用、购买扣费共用配置；已有等级不补扣，存档失败回滚。见[费用表与 1213 项验证](fixes/v0.25.43/README.md)。

## v0.25.42 · 2026-11-05

震荡脉冲限定磁爆步兵、RA2／RA3 磁暴坦克；接地护甲重做为战斗要塞「乘员协同」，余电疾行重做为入侵者／黑鹰「空仓返航」。五名乘员不会叠加加成，同要塞同目标共用 3 秒冷却；空弹返航之外不提速。保留卡牌身份与等级，旧档卸下不兼容装配并更新旧数值。见[完整规则与 1623 项验证](fixes/v0.25.42/README.md)。

## v0.25.41.1 · 2026-11-05

复活演示从实际战斗参数读取 150% 上限、50% 初始血量和 15 秒等待，移除独立写死的显示值。36 项专项通过；运行中旧脚本需重启游戏刷新。见[验证记录](fixes/v0.25.41.1/README.md)。

## v0.25.41 · 2026-11-05

坦克英雄复活改为一局一次，残骸上限 150%、半血开始、15 秒缓慢恢复；复活后生命上限 -50%、攻击 -30%、移速 +15%、视野 +1 格，再侦察敌方基地半径 9 格持续 10 秒。含说明演示与旧档转换，见[规则与 111 项逻辑验证](fixes/v0.25.41/README.md)。

## v0.25.40.1 · 2026-11-05

补齐犀牛炮口，重核灰熊当前模型挂点，修复单炮受击摇晃时火光与弹体错位，统一两套英雄外装图集原点。836 项专项通过；隔离渲染及旧套件对照见[修复记录](fixes/v0.25.40.1/README.md)。

## v0.25.40 · 2026-11-05

删除与技能强化重复的「衰变采样」天赋及战斗采样流程；既有分配返还一点、按 1／2／3 级累计退回 40／160／400 核心。辐射工兵技能强化统一为每级 +0.6%、20 级最高 +12%，保留原等级与购买入口，旧辐射场倍率一次性转换。见[规则、存档与 1530 项验证](fixes/v0.25.40/README.md)。

## v0.25.39 · 2026-11-05

专属天赋 0→1、1→2、2→3 级费用改为 40／120／240 战略核心，报价、余额禁用和实际扣费共用配置。辐射扩散删去原第 3 级，保留原第 4 级效果为新第 3 级；旧 3／4 级都保留新满级，不补扣。见[兼容规则、540 项通过与既有回归失败](fixes/v0.25.39/README.md)。

## v0.25.38 · 2026-11-05

新增灰熊英雄「北辰」与犀牛英雄「铁脊」：各生产 20 辆解锁，对应车厂每局赠送一辆；反潜侦察、残骸复活、机动／部署射程光环及五级生存天赋。附独立机甲皮肤、演示及旧档统计继承。见[规则与验证](fixes/v0.25.38/README.md)。

## v0.25.37 · 2026-11-05

现有卡池新增传说主动「连锁放电」（仅磁爆步兵）、史诗主动「震荡脉冲」、稀有被动「接地护甲」、普通被动「余电疾行」（后三张通用），含真实效果、四档升级、装配图标与演示。鲍里斯养成改为米格入场提速，满级抵达等待缩短 50%，不改变返航和再充能；旧对局继续旧规则。见[规则、兼容与 2462 项逻辑验证](fixes/v0.25.37/README.md)。

## v0.25.36 · 2026-11-05

磁爆步兵新增停火蓄电专属天赋：0～3 级每 10/8/5/3 秒一层，上限 1/2/3/3 层，每层额外伤害 5%/10%/30%/50%；实际开火清空全部层数与计时。补齐局外详情、只读演示、战斗状态与存档兼容。见[规则和 987 项逻辑验证](fixes/v0.25.36/README.md)。

## v0.25.35 · 2026-11-05

成功释放超武／支援暴露来源建筑及附近 2 格地面 10 秒，双方一致；敌方来源和目标各有小地图提示。补齐隐藏核弹井点火效果与临时视野存档上限。见[行为、回归与既有失败说明](fixes/v0.25.35/README.md)。

## v0.25.34 · 2026-11-05

机制强化冷却与耗时每级缩短 2.5%，满级最多缩短 50%，升级预览与实际计时同步；保留旧对局冻结规则。见[范围和回归](fixes/v0.25.34/README.md)。

## v0.25.33 · 2026-11-05

技能强化按最终名单改为兵种原生机制，移除通用 Q／W／被动卡联动。直升机部署射程最多 +2 格，伊文引信逐级缩短但不少于 15 秒；取消项隐藏、禁止购买并保留旧等级。旧战斗保持原冻结规则，新局使用新机制。见[完整表格、兼容与验证](fixes/v0.25.33/README.md)。

## v0.25.34 · 2026-11-05

辐射工兵新增「辐射扩散」天赋，0～4 级按 5／4.8／4.5／4／1.5 秒叠层，最多三层，总共增加 0.5／2／2.5／4／4 格半径。起身清空，保留原辐射强度、跳伤与衰减；加入等级演示、图标、存读档及重叠来源处理。见[规则与验证](fixes/v0.25.34/README.md)。

## v0.25.32 · 2026-11-05

技能强化按实际 Q／W／被动消费路径展示逐技能的当前值和下一级值。原生操作、未解锁／不兼容装配和不受技能强度影响的阵营被动不计入；阵营主动仅列冷却。无受益项时隐藏养成卡并在购买入口拒绝扣费，旧等级保留，后续装配后在新对局生效。见[范围与回归](fixes/v0.25.32/README.md)。

## v0.25.31.1 · 2026-11-05

单位改造的专属筛选同时包含专属技能卡与专属天赋，两类单位统一前置，保持阵营筛选和有效选择。见[说明](fixes/v0.25.31.1/README.md)。

## v0.25.31 · 2026-11-05

英雄火力／生命训练支持点击升一级与长按连续升级，进度条按 2 秒 → 1.5 秒 → 1 秒加速。每一级仍独立核价、扣军需券并保存；松手、移出、切换英雄／页面、失焦、满级、资金不足或保存失败时停止。详见[行为与验证](fixes/v0.25.31/README.md)。

## v0.25.30 · 2026-11-05

单位改造三项开放到 20 级，军需券费用 500 起逐级 ×1.35。英雄火力／生命训练改用军需券，等级上限与满级效果不变；采用随等级平方项递增的长期价格。天赋格按实际开放的天赋数量开放，没有第二个天赋不能开第二格。旧档等级、效果与已购空格保留。见[规则、费用与验证](fixes/v0.25.30/README.md)。

## v0.25.29.1 · 2026-11-05

修正凶残廉价兵种造完后等待下一轮补单造成的兵营空转：有预算时补满两单缓冲，并对空线快速检查补单，保持原生产倍率。见[对照数据与回归](fixes/v0.25.29.1/README.md)。

## v0.25.29 · 2026-11-05

凶残1各 AI 兵种追加定制火力、定制装甲、技能强化各 3 级，与 5 级后勤叠加；旧难度与旧对局保持原强度。见[数值与验证](fixes/v0.25.29/README.md)。

## v0.25.28 · 2026-11-05

新增「凶残1」：继承凶残经济与 AI 规则，叠加 5 级生命、伤害、装甲、移速、生产和开局资金后勤。支持选择记忆与存读档，原四档不变。见[数值与验证](fixes/v0.25.28/README.md)。

## v0.25.27.2 · 2026-11-05

修复旧试玩包大部队选中、移动和交火时的持续卡顿：普通世界血条与多武器冷却圈改为批量绘制；小地图内容按 20 Hz 更新，镜头框仍逐帧刷新；没有幻影场时跳过隐身表现缓存。开战及读档时预热本局武器、命中、死亡与声音素材，减少首次击毁建筑的同步加载。保存格式与战斗伤害、攻速、移动速度不变。见[修复与实测](fixes/v0.25.27.2/README.md)。

## v0.25.27.1 · 2026-11-05

时间书签保留期限改为 8／9／10／11 秒，确保低等级在短暂攻击后中断仍能等到冷却结束并重连。攻击间隔缩减保持不变。见[复现与验证](fixes/v0.25.27.1/README.md)。

## v0.25.27 · 2026-11-05

时间书签新增 20%／30%／40%／50% 攻击间隔缩减，修复超时空步兵持续擦除期间冷却暂停；同步冷却圈与逐级天赋说明。见[数值与验证](fixes/v0.25.27/README.md)。

## v0.25.26 · 2026-11-05

选中超过 16 个单位时，左侧头像按兵种合并为头像、数量框和该兵种总血量。左键筛选当前队伍内该兵种，右键移出该兵种；16 个以内恢复单体头像。见[RA3 对照与验证](fixes/v0.25.26/README.md)。

## v0.25.25.1 · 2026-11-05

修复步兵穿过部署队友间隙时不必要的绕远。先按真实清距验证安全直线，实际阻挡仍保留绕行；不缩小碰撞或改变速度。见[复现与验证](fixes/v0.25.25.1/README.md)。

## v0.25.25 · 2026-11-05

遭遇战对手改为选择九个具体国家，并记住选择。两种模式统一国家专属生产限制，修正苏联对手被固定为苏俄、韩国开局赠错飞机，AI 按所选国家挑选兵种。见[验证与兼容说明](fixes/v0.25.25/README.md)。

## v0.25.24.13 · 2026-11-05

修正幻影折光测距仪的阵营色表现：镜筒护板加入明确的阵营色区域，保留银灰边框和青蓝镜片。未解锁试穿与已解锁装配一致，暂停预览后切换阵营色也立即刷新。见[验证记录](fixes/v0.25.24.13/README.md)。

## v0.25.24.12 · 2026-11-05

优化持续行军的邻居筛选与三层阴影绘制，保留原移动、碰撞、避让刷新频率和阴影外观。20／60 人受控行军场景的中位耗时与 P95 均下降，尖峰仍未消除。见[实测与验证范围](fixes/v0.25.24.12/README.md)。

## v0.25.24.11 · 2026-11-05

调整重装大兵「岸防导弹手」的背架贴合。缩小背包及收拢镜筒，降低携行高度；部署时上部装备随身体动作，只将撑脚固定到地面。见[对照与验证](fixes/v0.25.24.11/README.md)。

## v0.25.24.10 · 2026-11-05

RA3 天启磁力鱼叉贴身研磨时，使用同一张网格分批发射原有火花，减少打建筑与碾碎载具时的帧耗时。见[实测与范围](fixes/v0.25.24.10/README.md)。

## v0.25.24.9 · 2026-11-05

- 优化框选与移动指令响应。重叠框选复用头像、指令面板和仍选中单位的轮廓，同类已部署步兵收到移动命令时只提示一次。载具框选中心预先按朝向计算，射程圈随单位平移，移动路径虚线按整段绘制。

## v0.25.24.8 · 2026-11-05

- 优化中后期海战存档的反潜探测、建筑受击时的迷雾边界计算，以及大部队移动时的寻路。

## v0.25.24.7 · 2026-11-04

- 坦克杀手「猎隼外骨骼」进入射程开炮时收掉尾焰，停车装填期间两侧灯管继续慢呼吸，炮管灯继续错拍跳动。即使取消选中，交火期间灯效也持续。

## v0.25.24.6 · 2026-11-04

- 优化重装大兵部署后成队齐射。已对准目标的士兵跳过重复瞄准，导弹尾迹按迷雾分段合并绘制。

## v0.25.24.5 · 2026-11-04

- 优化整队美国大兵选中时的战场血条旁武器冷却圈，复用已就绪图案和装填底圈，保留每个士兵自己的装填进度。大编队头像直接接收点击，部署按钮和技能状态复用编队的定时刷新。

## v0.25.24.4 · 2026-11-04

- 优化大编队框选残血单位后的持续卡顿。血量告警只重绘面板底色和边框，大编队静止时错开单位重绘。

## v0.25.24.3 · 2026-11-04

- 光棱坦克「日冕玻璃」恢复原来的镂空金环、中心光点和六片开合镜叶；黄铜刻度和金箔斜面采用 AI 材质，保留驻车展开与开火外张。

## v0.25.24.2 · 2026-11-04

- 修正英雄皮肤待机转身时的装甲方向。守望者和炉火分别按自己的两段原版待机读取朝向，肩甲、背包装具和前后遮挡同步转动。

## v0.25.24.1 · 2026-11-04

- 修正「岸防导弹手」待机时背包沿用命令朝向的问题。按人物图帧定位肩背，行军收紧镜筒，部署后将测距架下移到阵地后沿，并调整前后遮挡。

## v0.25.24 · 2026-11-04

- 光棱坦克「日冕玻璃」用 AI 微型太阳替换发射座上方的金环与直条。熔流日核与弧形日珥缓慢转动，驻车蓄光时舒展，开炮时短暂膨亮。

## v0.25.23 · 2026-11-04

- 优化岸防导弹手的镜筒侧板和背架顶盖。深海蓝陶甲嵌象牙白护角，三道斜向散热口露出铜芯，青色细线衔接装甲拼缝。

## v0.25.22.1 · 2026-11-04

- 限制音效缓存并复用同型号单位的武器挂点数据，增加校验交付包后清理临时副本的工具。详见[本版验证](fixes/v0.25.22.1/README.md)。

## v0.25.22 · 2026-11-04

- 「岸防导弹手」新增八向双目测距仪，部署时伸展，行军时收回。
- 「日冕玻璃」车体新增暗红太阳血脉，停车时依次蓄光，开火时沿分支向外回闪。

## v0.25.21.2 · 2026-11-04

- 猎隼坦克杀手在射程内停下交火时继续驱动涡轮，装填期间保持短粗尾焰；交火结束且静止后渐熄。

## v0.25.21.1 · 2026-11-04

- 坦克杀手「猎隼外骨骼」全喷蓝焰收短、加厚，外圈三股焰随主焰收拢，转弯时尾尖适度偏摆。

## v0.25.21 · 2026-11-04

- 猎隼灯管在战场上随选中启动。取消选中后，主炮心跳、侧灯呼吸和换色逐渐减频，3 秒后定格；再次选中从当前进度继续。工房保留灯效预览。

## v0.25.20.1 · 2026-11-04

- 更正猎隼外骨骼的灯效分工。主炮四路独立心跳，两侧灯管缓慢呼吸，所有灯管的柔光随各自亮度起伏。

## v0.25.20 · 2026-11-04

- 猎隼外骨骼的四根侧灯可见分段玻璃、细绕线和亮芯。管壁近处的亮边逐渐散为宽幅红蓝柔光，随各管心跳明灭。

## v0.25.19 · 2026-11-04

- 坦克杀手「猎隼外骨骼」的四根侧灯各自先强跳、再弱跳，随后缓慢回落。灯芯和外发光同拍，四管的节奏与红蓝换色时间错开。

## v0.25.18 · 2026-11-04

- 坦克杀手「猎隼外骨骼」起步时叶轮迅速加速，蓝白火沿轮缘绕一圈（1.2 秒），随后 0.7 秒内展开成大尾焰。喷口随车身切换 32 向，原地转向也会点火，停车后渐熄。

## v0.25.17 · 2026-11-04

- 坦克杀手「猎隼外骨骼」主炮新增 AI 钛合金炮套。四路红蓝插管从炮根接头沿相反方向绕行，经过中段锁环接到炮口。可见灯管跟侧灯同步换色与泛光，炮膛口保留在原发射轴线上。

## v0.25.16 · 2026-11-04

- 给猎隼的四根霓虹灯管各加三道立体抱箍。箍带绕过发光管身，两端通过带螺钉的锁座连入侧板；板、箍与玻璃按每个朝向进行深度遮挡。可见灯管带有近亮远淡的红蓝外发光，并随管身换色。

## v0.25.15 · 2026-11-04

- 坦克杀手猎隼两侧加装贴身侧板，每侧两根凸起圆管，共四根。每块板同时显示红蓝两色，另一侧上下反相，蓝管提高亮度，每次保持 3 秒、渐变交换 1 秒，周期 8 秒。

## v0.25.14.1 · 2026-11-04

- 坦克杀手「猎隼外骨骼」的车尾涡轮与车顶双目测距仪采用 AI 材质。叶轮正面、筒身、光学镜面和外壳分别按原挂点投影到 32 向高清图集。

## v0.25.14 · 2026-11-04

- 坦克杀手「猎隼外骨骼」两侧加装 AI 创作的高清钛合金护板，玻璃灯管与银色压扣按八倍材质精度投影；双侧灯管交替渐变红蓝；尾置涡轮随移动喷出向后的蓝白气流。

## v0.25.13 · 2026-11-04

- 尤复坦克杀手新增试验外观「猎隼外骨骼」。两侧护轨甲与固定战斗室上的双目测距仪各按模型挂点装配，按原车深度裁去被遮住的配件像素，生成 32 向透明叠层。

## v0.25.12.1 · 2026-11-04

- 修复相位余辉匣在未来坦克刹停转身时熄灭、忽略转角的问题。原地转向起焰更快，弯曲更明显，恢复直行后尾迹延缓回正。

## v0.25.12 · 2026-11-04

- 未来坦克「相位余辉匣」双束尾焰随车身实际转向弯曲。喷口处沿当前车尾方向喷出，越靠末端越保留之前的方向。左右转弯反向弯折，恢复直行后逐渐回正。

## v0.25.11.5 · 2026-11-04

- 未来坦克「相位余辉匣」换用透明离子喷流贴图，保留错拍流动、起步展开与停车收束。未来坦克的阵营涂装由原 3D 蒙版处理，蓝白尾焰不会在最终合成时被再次染色。

## v0.25.11.4 · 2026-11-04

- 重装大兵「岸防导弹手」的测距架绕下方铰轴左右摆动，跟随步伐，转身后有惯性回摆。部署时镜头随地面扇扫摆动，两端撑脚固定。

## v0.25.11.3 · 2026-11-04

- 尤复天启「北境天文台」静止交火时保持完整星环，对地双炮仍依次点亮北斗，防空发射也亮环。目标消失后等本轮星象播完再收环。

## v0.25.11.2 · 2026-11-04

- AI 集结分开停车，战车工厂门口留出通道。详见[本版验证](fixes/v0.25.11.2/README.md)。

## v0.25.11.1 · 2026-11-04

- 尤复磁暴坦克「皮卡丘 · 雷霆机甲」的面甲、耳形电极和红颊电容改用同一立体头壳烘焙，闪电尾板独立随底盘旋转。双耳电弧按当前方向的极尖定位。

## v0.25.11 · 2026-11-04

- 尤复天启「北境天文台」随实际行驶升起、展开星环，停车时缩小、下降并淡出。连续起停从当前进度衔接；地炮引星和北斗七星保持原开火节奏与投影高度。

## v0.25.10.2 · 2026-11-04

- 加宽、拉长未来坦克「相位余辉匣」的双束尾焰。错拍的蓝白亮纹沿焰身向后推进，停车时焰体依次收短并熄灭。装配时扩大模型取景范围，保留车体在战场上的尺寸。

## v0.25.10.1 · 2026-11-04

- 三向测风冠会对进入榴弹炮射程的可见敌方建筑地基亮灯。遭遇战回归覆盖不选中收割者、不按 E 时的进入与离开。

## v0.25.10 · 2026-11-04

- 收割者「三向测风冠」按三门榴弹炮的实际射界提示可见地面敌人，对应叶片的正反面、窄边与尖灯同步亮起橙金光。分区射击继续点亮分配炮位，提示仅操控者可见。

## v0.25.9 · 2026-11-04

- RA3 幻影坦克的「折光测距仪」在主炮射程内有己方可见的敌人时亮起双镜和镜圈。提示仅对操控者显示，无需选中或开火。

## v0.25.8 · 2026-11-04

- 重装大兵「海崖哨兵」重做为「岸防导弹手」。装具随八向原版帧分前后遮挡，部署后展开稳定臂并投出定向测距扇扫；导弹开火带筒尾短焰和烟环，受击时警示灯闪烁。旧购买与装配继续生效。

## v0.25.7 · 2026-11-04

- 尤复磁暴坦克「琥珀线圈」更换为「皮卡丘 · 雷霆机甲」。AI 绘制的耳形电极、面甲、红颊电容与闪电尾板分别跟随炮塔及车身，原购买及装配记录继续生效。

## v0.25.6 · 2026-11-04

- 尤复天启「北境天文台」的星图和双层星环移到车顶上方，双炮接续时七星逐点连线、斗口闭合，工房为星环扩展取景。

## v0.25.5 · 2026-11-04

- RA3 天启「炉渣收集链」接入 AI 绘制的锈蚀锻钢贴图，链座有残漆与焊缝，锤头带六角压盖、散热槽和磨亮的底边。磁力研磨时热光从槽内透出。

## v0.25.4 · 2026-11-04

- 未来坦克 X-1「相位余辉匣」的双蓝球换为 AI 绘制的离子喷流与银色喷口。两束短焰沿车尾伸出，焰梢带细流与渐隐，停车先后熄灭。

## v0.25.3 · 2026-11-04

- 幻影坦克「折光测距仪」换用 AI 绘制的银蓝装甲、散热肋与镀膜镜片贴图。双镜筒和支架更贴近炮塔，外壳与整机冰蓝涂装同步。

## v0.25.2 · 2026-11-04

- 收割者「三向测风冠」换用 AI 绘制的专属贴图。顶甲轴承嵌有青灰观测镜，三片后掠薄鳍采用红色识别条、铆钉和旧化钢边，分火侧仍单独亮灯。

## v0.25.1.5 · 2026-11-04

- 短局胜利无需拆除剩余防御工事。详见[本版验证](fixes/v0.25.1.5/README.md)。

## v0.25.1.4 · 2026-11-04

- 交火时完整显示迷雾边缘的大型建筑。详见[本版修复与回归](fixes/v0.25.1.4/README.md)。

## v0.25.1.3 · 2026-11-04

- 武装采矿车「夜班矿务」的货量灯安装在车顶，32 个朝向均横向朝屏幕，随载矿量由左向右逐盏亮起。货量条上移，避开灯排。

## v0.25.1.2 · 2026-11-04

- 修复重新读档后幻影坦克的「折光测距仪」和收割者的「三向测风冠」被清空。顶部装饰按各兵种的装配规则恢复。

## v0.25.1.1 · 2026-11-04

- 修复收割者「三向测风冠」在上壳上方悬空。底座现在嵌入顶甲表面，跟随上壳骨骼行走和部署。

## v0.25.1 · 2026-11-04

- RA3 天启「炉渣收集链」改为逐节模拟。链尾随车拖地，转向和停车时受惯性与地面摩擦影响，工房预览与战场使用同一套碰撞计算。

## v0.25 · 2026-11-04

- 四款皮肤分别随战斗动作显现日轮、潮盾、琥珀纹和北斗星图。重装大兵部署受击会出现三层潮纹，天启只有同轮双炮接续时才连成星图。
- 「假象转移」入隐满 10 秒未开炮时，W 提供的隐身和 Echo 增伤同时结束。其他来源的掩护独立判定。
- 涂装工房新增「日冕玻璃」「海崖哨兵」「琥珀线圈」和「北境天文台」。每款可用 6000 钻石或 1 张皮肤券装配，普通与精英共用。重装大兵预览会切换站立与部署，天启预览会演示双炮与防空侧灯。

## v0.24 · 2026-11-04

- 涂装工房新增四款 RA3 专属挂件。累计 5／8／12／16 胜分别获得相位余辉匣、炉渣收集链、折光测距仪和三向测风冠。未解锁时可试装，已有胜场可补领。

## v0.23.2 · 2026-11-04

- RA3 幻影坦克「假象转移」从离开原位进入隐身时起计时，10 秒内开炮可触发一次 Echo。超时后首发恢复普通伤害。

## v0.23.1.1 · 2026-11-04

- 单位改造仅对已开放专属天赋的兵种提供开格入口。尚未开放时，第一格和第二格均无法购买，旧档已开的格子保留。

## v0.23.1 · 2026-11-04

- 灰熊「掩护倒车」实际后退后，每秒回复 1% 最大生命，按天赋等级共持续 3、4、5、6 秒。停车后继续计时，生效期间再次倒车不叠加也不延长；演示同步显示停车回血和剩余时间。

## v0.23 · 2026-11-04

- 单位改造开放四项尤复专属天赋及对应分级演示。灰熊 E 可瞄准后方直线倒退，实际倒车时每秒回复 1% 最大生命；超时空军团兵中断擦除可短暂保留一半进度。
- 犀牛主炮直击建筑时，可溅射附近最多两座敌方建筑，副命中显示 Split。辐射工兵部署后连续覆盖敌方载具 3 秒可采样，强化等级提高后续辐射伤害。

## v0.22.41 · 2026-11-04

- 冰晶棱柱在棱线外侧增加青白亮边与冰蓝柔光。光晕随挂点旋转、俯仰，和原有星芒、碎晶共用局部特效。

## v0.22.40 · 2026-11-04

- 单位改造中的每张专属卡新增「技能演示」，直接展示当前兵种和卡等级，并可暂停、切级和重播。关闭演示返回原改造位置。

## v0.22.39 · 2026-11-04

- 英雄养成页新增守望者和炉火的两项天赋演示，可切换等级、暂停和重播。随行护卫展示出厂人数和军衔，战场生存对照普通士兵与英雄的受击、碾压及擦除结果。

## v0.22.38.1 · 2026-11-04

- 修正未来坦克 X-1 静止集火时，中子球波及旁敌后自动索敌可能转打残血旁敌、丢失「相位稳流」层数的问题。有效主目标继续获得集火加成，旁敌仅受范围伤害。

## v0.22.38 · 2026-11-04

- 单位改造可筛选有专属卡的单位，和阵营筛选组合使用。详情显示每张卡的图标、四级成长表、升级费用和核心缺口；已获得卡可原地升级，未获得卡可直接定位到专属池。

## v0.22.37.1 · 2026-11-04

- 待命单位遭到射程外攻击时可有限追击。详见[反击边界与回归](fixes/v0.22.37.1/README.md)。

## v0.22.37 · 2026-11-04

- 单位改造的 W 主动和被动装配列表用金色星徽和「专属」标记识别限定兵种卡。选中后收起列表，卡名仍然高亮。

## v0.22.36 · 2026-11-04

- 调整装饰位置时，自由编辑视图旁同时显示以车体为基准的正视、侧视和俯视图。虚线标出车体中心，金环标出选中挂点；移动、俯仰、切换附属部位时同步刷新。

## v0.22.35 · 2026-11-04

- 全部抽取主动与被动卡（含已拥有的退池卡）在培养页可切换预览 0～3 级。阵营卡演示随预览等级更新说明，单位改造与战斗悬停显示已装配卡的等级和数值。

## v0.22.34.1 · 2026-11-04

- 涂装工房按槽位启用「调位置」。顶部装饰、悬浮挂件或尾部挂件为空或仅在试穿未解锁的外观时，按钮灰置。

## v0.22.34 · 2026-11-04

- RA3 幻影坦克 W「假象转移」0～3 级基础冷却调整为 30、28、26、25 秒，培养面板和阵营卡演示同步显示逐级数值。

## v0.22.33 · 2026-11-04

- RA3 天启坦克 W「炮座齐校」0～3 级基础冷却调整为 24、23、22.5、22 秒。技能培养、演示和战斗悬停说明支持半秒精度。

## v0.22.32 · 2026-11-04

- 驱逐舰 W「搜索浮标」的 0～3 级基础冷却改为 32、30、28、25 秒。技能培养和阵营卡演示同步显示逐级冷却，投放成功后开始计时。

## v0.22.31 · 2026-11-04

- 接敌通报新增 0～3 级标记冷却，分别为 30、28、25、22 秒。从成功施加新标记起算，重复命中有效标记仍可续时、增伤。每艘驱逐舰与所属鱼鹰共享计时，每只海豚独立计时。

## v0.22.30 · 2026-11-04

- 相位稳流每层主炮增伤按卡等级调整为 5%、10%、15%、19%。3 级叠满三层为 +57%，战斗、培养面板与演示共用成长配置。新对局生效。

## v0.22.29.1 · 2026-11-04

- 修正通用卡只按普通品质裁减的问题。抽取池保留 5 张通用卡和 8 张阵营专属卡。技能培养默认显示通用卡，可切换专属卡或旧档已拥有的退池卡。

## v0.22.29 · 2026-11-04

- 守望者与炉火各自按好感度等级自动发奖。普通等级奖励 100 军需券，每逢 5 级奖励 100 钻石。英雄养成页显示下一级奖励，可分页查看 1～200 级明细。旧档按每名英雄已达到的普通等级一次性补发军需券。

## v0.22.28 · 2026-11-04

- 两名步兵英雄各自新增「战场生存」。0～4 级逐步抵抗犬扑、特种兵枪击、恐怖机器人、狙击、碾压、生化与自爆；5 级使超时空擦除所需时间翻倍。每升一级消耗 40 战略核心，新局生效。

## v0.22.27 · 2026-11-04

- 英雄训练拆分为火力、生命两条独立路线。火力最高 +300%，生命最高 +500%；旧版每一级训练同时继承给两条路线。修正训练火力被战斗属性刷新覆盖的问题。

## v0.22.26 · 2026-11-04

- 守望者与炉火自带「随行护卫」，按 0～3 级分别带 4 名一星、5 名一星、3 名二星加 2 名一星、5 名二星同型步兵；每级 40 战略核心。护卫可单独选中，服从兵营集结点。英雄本人的射程增加一格。

## v0.22.25 · 2026-11-04

- 英雄养成按已解锁优先、最近解锁或英雄出厂时间排序，两个入口均默认展示首位英雄。未解锁的英雄标注状态，仍可查看进度和试穿。旧档缺少先后记录时，同组按累计建造数排序。

## v0.22.24.1 · 2026-11-04

- 灰熊「钴蓝白瓷」停车后渐退，满晶化约 4 秒恢复白瓷；再次起步从剩余进度累积。工房暂停预览同步。

## v0.22.24 · 2026-11-04

- 挂点编辑器按机型列出可绑定的真实部位。顶部、悬浮和尾部装饰跟随所选骨骼，支持 −180°～180° 俯仰，可输入角度或 Alt＋左键上下拖动。按兵种、槽位保存位置、部位与角度，每次有改动的保存收取 100 军需券；取消、无变化或写入失败不扣费。旧挂点保留原坐标。

## v0.22.23 · 2026-11-04

- 涂装工房「调位置」打开独立三维编辑器。模型保持静止，支持沿轴或画面拖动、环绕、平移、缩放和数值微调。保存或取消后返回先前的兵种和试穿状态。

## v0.22.22 · 2026-11-04

- 犀牛「斜甲迎击」原地防护最多 3 秒，期间首次实际起步后转入 2 秒行驶防护。0～3 级移速分别提高 10%、25%、30%、50%，再次起步不会续时。卡池、培养和实战提示同步更新。

## v0.22.21 · 2026-11-04

- 接敌通报首次对任意敌方单位造成伤害即标记并共享其视野，四档持续 3／3.5／4／5 秒。后续同目标伤害增幅与时长均显示于培养和演示界面。鱼鹰计入母舰，每个报告单位同时保留一个目标。

## v0.22.20.1 · 2026-11-04

- 修复围墙和战略支援专项无窗口超时，覆盖苏联围墙连接与战略支援实际释放。详见[本版验证](fixes/v0.22.20.1/README.md)。

## v0.22.20 · 2026-11-04

- 天启「炮座齐校」从下一轮左炮开火起计算 2／4／5.5／6 秒，分别强化 1 发、2 发、2 发并有 50% 概率强化第 3 发、3 发右炮。卡池培养、演示与战斗技能提示同步显示本级窗口和发数。

## v0.22.19.3 · 2026-11-04

- 修复无窗口回归卡住，复验战机返航补弹和 C4 进出建筑。详见[本版验证](fixes/v0.22.19.3/README.md)。

## v0.22.19.2 · 2026-11-04

- 双脊箭纹停稳后选择离车最远的本车现存轮印，按该处车辙方向插箭。工房预览同步。

## v0.22.19.1 · 2026-11-04

- 修复占领敌厂后的生产、兵营偷科技解锁与六种武器开火音效。详见[本版修复与回归](fixes/v0.22.19.1/README.md)。

## v0.22.19 · 2026-11-04

- 四组阵营的八张卡可抽取、培养至 3 级并装配。天启双炮获得「炮座齐校」，幻影可破隐重击，反潜浮标只为本舰和所属鱼鹰提供侦测。各卡的层数、数值与触发条件见[养成设计](PROGRESSION_DESIGNS.md#扩展模式阵营技能卡)。

## v0.22.18.4 · 2026-11-04

- 降低大编队选中时的头像与射程圈开销。详见[版本 README](fixes/v0.22.18.4/README.md)。

## v0.22.18.3 · 2026-11-04

- 守望者和炉火的肩甲、背具按步兵八个朝向投影并前后遮挡。装备英雄皮肤时，原版枪口火光增加短暂的青白或琥珀余辉。

## v0.22.18.2 · 2026-11-04

- 修正范围友伤、雷达渗透、唯一建筑与战略支援充能。六种唯一建筑自下单起占用名额。详见[本版修复与回归](fixes/v0.22.18.2/README.md)。

## v0.22.18.1 · 2026-11-04

- 提亮「夜班矿务」矿车和精炼厂的钢板与金色反光条。空载、空闲时青白定位灯常亮，装载和卸货时琥珀灯逐盏变化。

## v0.22.18 · 2026-11-04

- 技能卡池新增每日免费单抽，本地零点刷新。单抽 900 钻石，十连 9000 钻石，有技能券时按钮显示抵扣后的实际花费。

## v0.22.17 · 2026-11-04

- 驻防档位改为单向升级，界面仅显示当前档与下一档，满级只显示最终形态。旧档自动采用已解锁的最高档，保留待领收益。

## v0.22.16 · 2026-11-04

- RA3 工房的顶部、悬浮和尾部槽分别支持三轴位置微调、挂点预览和单槽复位，偏移随兵种保存。

## v0.22.15 · 2026-11-04

- 工房为皮肤、武器特效、涂装、挂件与车辙显示触发和表现简介。英雄养成显示专属装甲简介，矿车与矿场分别说明货量灯和卸货引导灯。

## v0.22.14.1 · 2026-11-04

- 天启蓝电回旋分层绘制地面蓝焰与上升热浪。热浪读取已绘制的地面单位和建筑，让命中区域的墙面随热浪扭曲。

## v0.22.14 · 2026-11-04

- 双脊箭纹停车箭改用 James Cram 的复原长弓箭照片，提取并旋转箭身，适度加宽以适应战场缩放。原作者将照片置于公有领域。[素材来源](https://commons.wikimedia.org/wiki/File:Fl%C3%A8che_d%27arc_long.jpg)

## v0.22.13 · 2026-11-04

- 双脊箭纹的停车箭使用木杆、钢制箭镞和分色羽片，落地时带起少量土屑，箭头埋入地面后箭杆短暂回弹。

## v0.22.12 · 2026-11-04

- 天启「蓝电回旋」的热扭曲从着弹地面向上升至 44 单位，地面留有一圈渐隐蓝焰。沿用 60 单位视觉半径、2.22 秒持续时间及建筑迎弹侧的地基落点。

## v0.22.11 · 2026-11-04

- RA3 整机涂装只保留原版与冰蓝，冰蓝仍在累计 3 胜解锁。双脊箭纹载具实际行驶后停稳会留下一支带金色尾羽的插地箭，工房可预览。

## v0.22.10 · 2026-11-04

- 尤复通用迷彩只保留雪地，仍由凶残遭遇战胜利解锁。林地迷彩退出工房和胜利奖励，旧档装备林地的单位恢复原版，单位专属皮肤保留。

## v0.22.9 · 2026-11-04

- RA3 天启「蓝电回旋」的地面扭曲结束时间由命中后 0.72 秒延至 2.22 秒，半径由 46 增至 60。普通和英雄炮弹命中建筑时，命中电弧与扭曲均贴在迎弹侧地基。

## v0.22.8.1 · 2026-11-04

- 鲍里斯标定命中即派米格，可改派尚未投弹的飞机。武装直升机按原动画速率展开和收炮。基洛夫从吊舱垂直投弹，坠毁保留军衔弹头并区分陆地和水面音效。详见[本版对照与回归](fixes/v0.22.8.1/README.md)。

## v0.22.8 · 2026-11-04

- RA3 顶部装饰「冰晶棱柱」新增局部辉光、闪烁星芒及五枚错开升起的菱形碎晶，工房和战场共用。

## v0.22.7.1 · 2026-11-04

- 工房仅为轮胎印与武器特效保留独立预览操作。结束轮胎预览或恢复原版会清除模型后的车辙和下方样条。

## v0.22.7 · 2026-11-04

- 天赋解锁后每级直接支付 40 战略核心，英雄训练每级支付 20～200 核心。旧档保留已有等级和未分配点数。

## v0.22.6.1 · 2026-11-04

- 工房和战场按底盘判断轮胎印适配。收割者不再显示、预览或留下轮胎印；旧档自动清理不适配的装配，共享解锁资格保留。

## v0.22.6 · 2026-11-04

- 三项钻石日常迁入独立「每日任务」栏，显示逐项进度、自动到账状态和当天累计钻石。

## v0.22.5 · 2026-11-04

- 主菜单和驻防基地加入独立「英雄养成」入口，集中查看和操作英雄解锁、好感度、训练和专属皮肤。

## v0.22.4 · 2026-11-04

- GM 局外养成可一次发放 9000 钻石。普通品质只抽烟幕弹、引擎超载、聚焦射击、复合装甲板和空尖弹；退池卡已持有者仍可装配和培养。

## v0.22.3 · 2026-11-04

- RA3 工房合并车身和武器涂装，使用一个整机配色；旧档优先采用已装备的车身色，仅武器有配色时继承武器色。

## v0.22.2 · 2026-11-04

- 「极夜哨兵」新增银蓝肩甲、双片光学背鳍和晶坠；「炉前赤卫」新增铆接铜钢肩甲、双排气炉匣和链坠。单位改造可试穿两套装甲。

## v0.22.1 · 2026-11-04

- 所有技能卡使用 0～3 级培养。旧档按投入换档，未计入整档的战略核心退回。技能卡池中可切换八张阵营卡并播放各等级的机制示意。

## v0.22.0.1 · 2026-11-04

- V3 和无畏导弹离架或在架上被拦截后开始补弹，无畏两架独立。巨型乌贼可抓住探测到的潜艇、拳击海豚，声波驱离后浮出水面 10 秒。详见[本版对照与验证](fixes/v0.22.0.1/README.md)。

## v0.22 · 2026-11-04

- 驻防区分军需券、战略核心和钻石，新增每日任务、首胜碎片兑换、概率抽卡与十级卡片培养。美国大兵、动员兵增加独立英雄培养。详见[首批养成与专属设计](PROGRESSION_DESIGNS.md)。

## v0.21.7.2 · 2026-11-04

- 矿车已有可走路线时复用路线，确实需要绕行时才求备用流场。建筑改变地形后，更快重建陆地、水域及两栖通行区。
- 镜头与部队持续移动时，小地图复用矿点标记，矿石仅在显示帧或尺寸变化时重绘，视野离开后只为移出视野的格子更新留存时间。

## v0.21.7.1 · 2026-11-04

- 大地图视野按每行相交格段刷新；迷雾外的敌方潜水单位跳过反潜侦测。编队能直达目标时复用直线通行检查，绕障时按需创建 A* 队列桶。连续推屏复用镜头边界，缩放、旋转、地图或可玩区域尺寸变化时重新计算。

## v0.21.7 · 2026-11-04

- 工房皮肤、外观配件和轮胎印可直接预览，锁定外观也能在当前模型上试穿，切换单位恢复已保存装配。车辙在地面样板上滚动展示。
- 光棱坦克「蓝红交替」的主束增加白色束芯、两侧折射光和沿束移动的亮斑。分裂射线更细，在各自的真实命中点散出同色碎晶。工房试放展示主束与分裂。

## v0.21.6 · 2026-11-03

- 「钴蓝白瓷」灰熊周围间歇闪出钻石，实际累计行驶 8 秒后完成青蓝晶化，保留阵营色。停车保留晶化进度。
- 「余烬重钢」犀牛移动时扬起斜绕车身的沙土环，承受炮弹伤害时亮起金属护壁。工房转台可预览两款动态皮肤。

## v0.21.5 · 2026-11-03

- 熔芯双响第二炮从地面升起缩小的尤复 MININUKE 蘑菇云。时间断层在目标上方显示擦除剩余秒数，成功擦除留下钟表。再入流星爆炸后，星点从爆心向外散开并连成随机黄道星座，十二种图案共用同一款皮肤。

## v0.21.4 · 2026-11-03

- 尤复天启「熔芯双响」按实际炮管顺序打出暗红、亮金裂纹与熔渣；精英四连发重复两轮。超时空军团兵「时间断层」随擦除进度分开并合拢青白残影，完成时留下一道细线。
- V3 与无畏战舰共享「再入流星」，导弹上升留下灰白尾烟，俯冲按弹头位置显示橙红热晕，命中扬起贴地尘浪。三款均可在工房试放，每款 1200 军需券。

## v0.21.3 · 2026-11-03

- 台风潜艇「静默声呐」的命中回声中新增克苏鲁幻影，带翼身影从水面探出，触腕舒卷后随回声下沉。各军衔共用，工房可试放。

## v0.21.2 · 2026-11-03

- RA3 天启的「蓝电回旋」借用先锋炮艇质子炮的法线贴图，命中后段让弹着点附近的地纹随电弧旋转、收紧并复位。双炮与英雄军衔使用相同表现，工房试放增加地纹参照。

## v0.21.1 · 2026-11-03

- 尤复灰熊坦克可装配「钴蓝白瓷」，犀牛坦克可装配「余烬重钢」。两款专属整车皮肤各需 1200 军需券，保留阵营色标记，可通过「仅看有专属外观」找到。

## v0.21 · 2026-11-03

- 驻防基地新增技能卡池，所有通用 W 主动与被动都需抽取解锁；单位改造只列出盟苏可生产的兵种。[本版说明](fixes/v0.21/README.md)

## v0.20.24 · 2026-11-03

- 台风潜艇的「静默声呐」鱼雷穿过青紫光环发射，拖出双螺旋尾流。命中处的水花中升起一枚墨蓝透镜，两束回声光弧环绕后收束。涂装工房可试放完整过程，全军衔共用。

## v0.20.23 · 2026-11-03

- 累计研究 3 项不同科技获得「琥珀尾标」，可装在任意 RA3 单位尾部。累计 5 项获得「双脊箭纹」，RA3 地面载具移动时会在地面留下双排箭纹。两款均可在涂装工房预览和装配。
- 旧档按已研究科技自动补发，关闭科技仍计入进度。科技树显示解锁进度。

## v0.20.22 · 2026-11-03

- 每个地图布局和大小组合记住上次所选国家，并分别保存各国在这张地图上的阵营色。[本版说明](fixes/v0.20.22/README.md)

## v0.20.21 · 2026-11-03

- RA3 顶部装饰可从金星徽贴、冰晶徽贴、琥珀信标、冰晶棱柱中选一件，也可清空。旧档同时装备两件时优先保留已拥有的配件；所有已解锁外观仍可切换。

## v0.20.20 · 2026-11-03

- RA3 外观按累计胜场免费获取。1／3／5 胜分别解锁砂金、冰蓝、暗红涂装；8／12 胜解锁金星、冰晶徽贴；16／20 胜解锁琥珀信标、冰晶棱柱；25／30 胜解锁虹彩电弧、蓝电回旋；40／50 胜解锁天使翼、恶魔翼。
- 继承旧档已记录的胜场与已获外观。更新后，经典和扩展模式的正常遭遇战胜利均计一次；工房显示进度，结算提示新奖励。虹彩电弧由两代单位共享，统一按胜场获得。

## v0.20.19 · 2026-11-03

- RA3 天启「蓝电回旋」主炮喷焰的峰值长度由 32 提高至 61 个绘制像素，焰身加宽并分叉，中心亮芯沿炮管延伸。蓝灰尾烟在炮焰消退后向上飘散，两门炮和所有军衔共用。

## v0.20.18 · 2026-11-03

- 苏联海蝎加入「像素 BLAST」适用单位，平射和对空命中均可播放。与防空步兵、防空履带车和防空炮共享购买资格。

## v0.20.17 · 2026-11-03

- 同名外观算作一种：购买或胜利解锁一次，即可在所有支持该名称的单位、建筑和槽位装配各自版本。旧存档的购买记录可直接使用。

## v0.20.16 · 2026-11-03

- 涂装工房显示余额与价格，确认购买后装配并永久解锁同款。普通涂装／贴纸 300 军需券，配件／挂件 600，专属皮肤／武器特效 1200。同款在适用单位和建筑之间共享，原版免费。
- 经典或扩展遭遇战打赢困难解锁林地迷彩，打赢凶残解锁雪地迷彩并同时满足林地条件；可在胜利结算中查看新奖励。旧档曾免费试用的外观恢复原版，历史总胜场无法判定难度。

## v0.20.15.1 · 2026-11-03

- 地面部队按最近的建筑地基边缘判断射程，从当前一侧接近；自爆卡车靠近车身或地基即可引爆。[本版修复说明](fixes/v0.20.15.1/README.md)

## v0.20.15 · 2026-11-03

- 台风潜艇的「静默声呐」保留双股发射气泡。命中时先闪出白青爆心，水沿隆起、水滴飞溅回落，两道断续声纹先后扩散，最后细泡上浮消散。工房可连续试放两个阶段。

## v0.20.14.1 · 2026-11-03

- 苏联矿石精炼厂在半血时切换受损外观，红血时沿用受损帧，修回半血以上后恢复完好外观。[本版修复说明](fixes/v0.20.14.1/README.md)

## v0.20.14 · 2026-11-03

- 恐怖分子和自爆卡车的「LOVE & PEACE」在三行文字和小爱心散去后，从爆心浮出一颗粉红像素大爱心，轻跳一次后淡出。工房试放同步展示。

## v0.20.13 · 2026-11-03

- 天启主炮装备「蓝电回旋」时，两门炮以蓝白炮焰与散射火星取代原版黄焰。落点先闪出亮核和断续冲击波，再由三股像素电弧向内回旋，最后留下下落的蓝色余烬。全军衔共用。

## v0.20.12.1 · 2026-11-03

- AI 自爆卡车在己方建筑的防守范围内，或爆炸会波及己方建筑地基时，禁止主动引爆。[本版修复说明](fixes/v0.20.12.1/README.md)

## v0.20.12 · 2026-11-03

- 工程师占领科技钻油井后，所属方可按普通建筑的邻接距离在附近放置建筑；选中己方油井可查看覆盖范围。[本版说明](fixes/v0.20.12/README.md)

## v0.20.11 · 2026-11-03

- 涂装工房在单位下拉列表旁新增「仅看有专属外观」。开启后，当前分类只列出有专属皮肤或武器特效的对象；切换分类时保留筛选状态。

## v0.20.10 · 2026-11-03

- 涂装工房和单位改造中的模型持续自动旋转，左键按下时暂停，按住左右拖动可查看朝向。点击或拖动后静置 5 秒，模型自动归位续转。

## v0.20.9.1 · 2026-11-03

- 光棱等弹头没有指定死亡动画时，致命一击现在会正常移除单位的战斗资格并结算击杀。[本版修复说明](fixes/v0.20.9.1/README.md)

## v0.20.9 · 2026-11-03

- 科技树新增「单位预约」I 至 V，每级分别花费 1200、2400、4800、9600、19200 军需券，将单座单位生产建筑的总队列上限从 9 逐级提升至 27、36、49、64、81，包含在产订单。矿场的独立矿车制造位仍为 1。研究可开关，新的扩展对局采用已启用的等级，经典模式沿用 9 项。

## v0.20.8.1 · 2026-11-03

- 苏联武装直升机、盟军夜鹰完全落地后，恐怖机器人可以钻入，RA3 天启的磁力鱼叉可以钩住并拖动。[本版修复说明](fixes/v0.20.8.1/README.md)

## v0.20.8 · 2026-11-03

- 盟苏建造场的视野半径从 8 格提高至 12 格，玩家和 AI 在两种模式下使用同一规则。[本版说明](fixes/v0.20.8/README.md)

## v0.20.7 · 2026-11-03

- 武装采矿车和苏联矿石精炼厂可分别选择「夜班矿务」。四格琥珀灯显示矿量，矿车对准卸货口后，入口灯带随卸货进度逐段熄灭。
- 台风潜艇的「静默声呐」在发射时留下两串气泡，命中时向外扩散两道断续声纹。
- 涂装工房的「查看建造统计」按玩家阵营列出单位与建筑的主动建成总数和使用局数。只计本版起实际记录并结算的对局；开局预置、GM 直接生成、赠车及敌方生产均排除。

## v0.20.6.2 · 2026-11-03

- 被寄生车辆进厂并首次成功维修时，在车身上播放恐怖机器人的尤复销毁动画及音效。[本版修复说明](fixes/v0.20.6.2/README.md)

## v0.20.6.1 · 2026-11-03

- 核弹发射井按当前井盖、塔身和弹体的可见位置响应攻击，侧面地基纳入寻路和碰撞。[本版修复说明](fixes/v0.20.6.1/README.md)

## v0.20.6 · 2026-11-03

- RA3 天启坦克新增「蓝电回旋」武器特效。双炮在各自的原版开火骨骼位置迸出蓝色火花，命中时闪出像素电光，三股电弧旋转收拢。普通与英雄主炮使用同款外观。

## v0.20.5.1 · 2026-11-03

- 左上角独立显示敌方战略武器的倒计时、暂停或就绪状态。成功释放时显示武器名、播放警报并在小地图标出目标。[本版修复说明](fixes/v0.20.5.1/README.md)

## v0.20.5 · 2026-11-03

- 涂装工房里的苏联防空履带车、防空炮均可选用防空步兵的「像素 BLAST」并试放。履带车对地与对空、防空炮对空都在实际炸点播放。

## v0.20.4 · 2026-11-03

- 涂装工房为恐怖分子、自爆卡车分别提供「LOVE & PEACE · 爱心爆破」武器特效。引爆时三行文字依次出现，八颗爱心从爆心散开，可在工房试放。

## v0.20.3.6 · 2026-11-03

- 已占领的钻油井可用扳手维修，也可由工程师一次修满。[本版修复说明](fixes/v0.20.3.6/README.md)

## v0.20.3.5 · 2026-11-03

- 钻油井右侧抽油机的底座现在计入碰撞和寻路。工程师可以右键底座或可见摆臂下达占领命令。[本版修复说明](fixes/v0.20.3.5/README.md)

## v0.20.3.4 · 2026-11-03

- 修正尤复磁暴坦克从车身发出电弧的问题。普通与精英按炮塔朝向取放电点，兼容原版与虹彩电弧。[本版修复说明](fixes/v0.20.3.4/README.md)

## v0.20.3.3 · 2026-11-03

- 修正尤复磁暴步兵从脚边发出电弧的问题。原版与虹彩电弧均使用原版 SHK 开火帧中八个朝向的电极位置。[本版修复说明](fixes/v0.20.3.3/README.md)

## v0.20.3.2 · 2026-11-03

- 未占领的科技钻油井整座呈灰色。占领后，旗帜和屋顶随所属阵营换色。[本版修复说明](fixes/v0.20.3.2/README.md)

## v0.20.3.1 · 2026-11-03

- 有武器的防御建筑可用攻击指令指定目标。苏联战斗碉堡由驻军执行强攻，按各驻军武器的有效目标、射程和装填开火。选中建筑后用 Ctrl＋左键强攻，S 取消。[本版修复说明](fixes/v0.20.3.1/README.md)

## v0.20.3 · 2026-11-03

- 美国建成空指部后，左侧战略支援栏显示“美国大兵空降”。每 4 分钟对局时间可选择一处陆地，调用运输机分批投下 8 名美国大兵。同一方的多座美国空指部共享充能。
- 接入原版空降图标、选点光标、运输机和降落伞。运输机能被防空火力拦截，已经离机的伞兵独立下降，落地后可移动、攻击和部署。美国 AI 会在可见敌方建筑附近选择可用落点。

## v0.20.2.4 · 2026-11-03

- 修正 RA3 模型悬停暂停时装上或取下恶魔翼仍显示旧画面的问题。[本版修复说明](fixes/v0.20.2.4/README.md)

## v0.20.2.3 · 2026-11-03

- 修正涂装工房、单位改造中按住左键拖动模型时左右转向相反的问题，适用于尤复和 RA3 单位。[本版修复说明](fixes/v0.20.2.3/README.md)

## v0.20.2.2 · 2026-11-03

- 工房和单位改造按尤复体素飞行器所有朝向与动画姿态的机身范围取景，修正武装直升机旋翼和基洛夫艇身转向时被裁切。[本版修复说明](fixes/v0.20.2.2/README.md)

## v0.20.2.1 · 2026-11-03

- 修正核弹发射井进入最后一分钟时地基和阴影重复叠画的问题。展开的 16 帧及就绪姿态使用同一画布和锚点。[本版修复说明](fixes/v0.20.2.1/README.md)

## v0.20.2 · 2026-11-03

- 修正先锋武装炮艇的预览位置。涂装工房和单位改造中的动态模型均可悬停暂停，按住左键左右拖动查看各个朝向。鼠标静置 5 秒后，模型平滑归位并重新自动旋转。

## v0.20.1 · 2026-11-03

- 涂装工房新增武器特效槽和试放按钮。磁暴步兵、尤复与 RA3 磁暴坦克、磁暴线圈可换虹彩电弧。防空步兵可换像素 BLAST 爆炸，光棱坦克可换逐发蓝红交替的激光，苏联战斗碉堡可换赛博指针 HIT 命中标记。
- 光棱分叉沿用本发配色。碉堡外观随驻军的射击生效。武器外观按兵种或建筑保存，可切回原版。

## v0.20.0.2 · 2026-11-03

- 尤复幻影坦克从四种原版树形中随机选择伪装。持续静止和读档保留当前树形，移动或开火后再次伪装会重新抽取。[本版修复说明](fixes/v0.20.0.2/README.md)

## v0.20.0.1 · 2026-11-03

- 补齐盟军造船厂的舰艇维修，旧存档里的船厂同样生效。盟苏受损舰艇都可以右键船厂模型或码头内的水面进坞，修满后自动离港。[本版修复说明](fixes/v0.20.0.1/README.md)

## v0.20 · 2026-11-03

- 单位改造页使用战斗模型展示转向与运动。收割者的分区射击和协同瞄准可在购买前演示，并切换 0 至 3 级查看不同效果。
- 主菜单和开战菜单可选择并记住阵营色。涂装工房按兵种单独保存外观。尤复单位提供林地和雪地整套皮肤，六种 RA3 单位可以分别配置车身色、武器色、顶部徽贴、徽贴上的小配件和一对悬浮翅膀。首批配件包含琥珀信标、冰晶棱柱、天使翼和恶魔翼。

## v0.19.0.1 · 2026-11-03

- 修复盟苏气垫运输艇停泊和航行时艇身高度固定的问题。两种运输艇现在都会随气垫轻微起伏。[本版修复说明](fixes/v0.19.0.1/README.md)

## v0.19 · 2026-11-03

- 遭遇战大厅新增“战场布局”，独立于地图尺寸并记住上次选择。经典海岸沿用原地图。双桥争夺的双方基地分居河岸，开局一桥畅通、一桥待修。隔海登陆以无桥海峡分隔两军。
- 苏联 AI 会用雷达侦察机飞越缺少视野的战略位置。拥有作战实验室后，AI 可给受攻击且生命低于 75% 的关键建筑开启力场护盾并承担停电。困难和凶残盟军可建造超时空转换器，将己方装甲部队投送到可见敌方建筑附近的安全落点。
- 两军都能从船厂生产两栖运输艇，在己方岸上集结步兵，过海卸载后进攻，运输艇返航接下一批。隔海地图优先生产第一艘运输艇。

## v0.18.4.1 · 2026-11-03

- 建筑播放建造动画时，后台分批读取常态贴图，减少建造场、电厂、兵营和精炼厂同时落成时的交火停顿。[本版修复说明](fixes/v0.18.4.1/README.md)

## v0.18.4 · 2026-11-03

- 盟军和苏联 AI 会派警犬或轻型单位侦察中路油井。发现玩家占领油井时，最多派两名战斗单位清理可见守军。工程师等待安全后再进场，夺回后留一名守军。
- 中路行动连续损失两名工程师，暂停向该处增援 60 秒对局时间。夺回油井后，下一笔产油收入转给新主人。

## v0.18.3.1 · 2026-11-03

- 改善尤复坦克多处同时交火时的帧耗。敌方工厂生产不再触发玩家侧栏刷新，射程圈、体素朝向和选中轮廓复用已有计算，战争迷雾仅更新有变化的格子。[本版修复说明](fixes/v0.18.3.1/README.md)

## v0.18.3 · 2026-11-03

- 新开遭遇战会生成三座中立科技钻油井，双方基地附近和中路各一座。玩家可选中工程师右键占领，盟军与苏联 AI 会训练本阵营的工程师去占领已探索的中立油井。
- 每座油井首次被占领时奖励 1000 资金，随后每 100 个尤复逻辑帧产出 20 资金。夺取敌方油井后，下一笔收入归新主人。油井归属和生产计时随对局存档保存。

## v0.18.2.2 · 2026-11-03

- AI 发动闪电风暴时，玩家立即收到原版 EVA 语音、战场情报和小地图落点提示。[本版修复说明](fixes/v0.18.2.2/README.md)

## v0.18.2.1 · 2026-11-03

- 修复同一个 AI 可训练多个谭雅的问题。每方所有兵营共享一个名额，取消训练或谭雅阵亡后可以补造。[本版修复说明](fixes/v0.18.2.1/README.md)

## v0.18.2 · 2026-11-03

- 战斗中按 F2 全选全图己方作战单位，保留 P 快捷键。全选排除敌军、矿车、无武装单位、搭载乘员及母舰控制的舰载机。

## v0.18.1.1 · 2026-11-03

- Shift＋右键可把驻军、占领、渗透、进维修厂、返矿场、返机场和登车排在路线末尾。单位先走完已有路点，再检查目标及空位并进入；已失效的目的地会跳过。

## v0.18.1 · 2026-11-03

- 收割者「分区射击」0 级在对空时允许三门榴弹炮各自索敌，E 指定的侧炮保留手动目标，另外两门自动攻击射界内的敌方地面单位。移动与部署形态均可使用。

## v0.18 · 2026-11-03

- 遭遇战新增凶残难度。普通、困难、凶残的初始资金分别为玩家的 2、3、6 倍。困难和凶残的交矿收益为 2、4 倍，其他日常收入为 1.5、2 倍，各自独立结算。按对局时间每 10 秒发放一次补助，困难实收 750、凶残实收 1000，暂停冻结，读档续计。困难和凶残的建筑与单位生产速度为 1.25 和 1.5 倍。
- 盟苏 AI 优先重建战车工厂，按 T1/T2/T3 科技前置、现有编制和可见敌军从工厂产品中补兵；RA3 单位不参与 AI 生产。各座兵营、车厂、机场和船厂独立下单。AI 可出双矿场，以建筑向已发现的矿区延伸，矿车总数最多为矿场数量的两倍。

## v0.17.25.2 · 2026-11-03

- 海豚普通和精英声波改用尤复 WaveClass 的移动波带、背景像素偏移及颜色运算。

## v0.17.25.1 · 2026-11-03

- 海豚在水面和上下潜时按吃水线绘制，水下部分透出水色。受击上浮时使用尤复 WAKE1 水纹，替换身下的陆地椭圆阴影。

## v0.17.25 · 2026-11-03

- 单选作战单位后，鼠标移到单位上出现部署光标时，金色虚线预览部署射程，同时保留当前射程。重装大兵的近距盲区和辐射工兵的污染半径也按实际武器显示。

## v0.17.24.5 · 2026-11-03

- 鲍里斯的空袭指示器和 AKM 步枪独立冷却。结束指示后可以立刻用已装填的步枪迎敌；米格完成投弹后释放建筑目标并继续后续命令。

## v0.17.24.4 · 2026-11-03

- 海豚声波从嘴边的小圈向目标逐渐扩大。出厂后海豚自动潜航，水下开火保持潜航，受伤后浮起，脱战后再次下潜；水下阵营涂装和声波起点与模型对齐。

## v0.17.24.3 · 2026-11-03

- Ctrl＋左键强制攻击，Ctrl＋右键攻击移动。Shift 追加的攻击移动点在轮到执行时仍会沿途迎敌。

## v0.17.24.2 · 2026-11-03

- 受损水面舰艇在停泊时也会持续播放甲板灰烟和电火花。按尤复规则，半血开始冒烟，四分之一血时增加第二处烟点，修到半血以上停止。

## v0.17.24.1 · 2026-11-03

- 巨型乌贼沿用尤复的 20 帧触手游泳循环，游动时每秒推进 7.5 帧，静止时每秒推进 3.75 帧，启停时动作连续。
- 驱逐舰可根据友方共享声呐自动派鱼鹰攻击远处潜艇；停火姿态下也可手动指定反潜目标。普通深水炸弹正中普通台风潜艇仍造成原版的 50 点伤害。

## v0.17.24 · 2026-11-03

- Ctrl＋左键或右键可强攻友军、敌军或地面，X 保留攻击移动。Shift 可以按顺序安排移动和攻击，路线跟踪可见目标，跳过已阵亡目标，最后一个攻击目标消灭后待命。

## v0.17.23 · 2026-11-03

- 己方乌贼缠船后可以框选，也可下达移动或停止命令脱离。海豚可以自动攻击缠船的敌方乌贼，右键被缠的友舰可指定救援；声波可以击伤乌贼并解救友舰。盟军 AI 在具备造船厂和作战实验室后将海豚纳入海军生产。

## v0.17.22.1 · 2026-11-03

- 修正台风级潜艇潜航时阵营色条带变蓝的问题。下潜、潜航和上浮时均按原贴图识别阵营涂装，艇身保留水下的明暗和透明度。

## v0.17.22 · 2026-11-03

- 按苏联基地截图拉远开局镜头，默认缩放调为 1.0×。轻点鼠标中键恢复到同一视角。

## v0.17.21.1 · 2026-11-03

- 修复完整桥梁截断航道的问题。陆军走桥面，海军从桥下通行，两层单位同时经过时互不阻挡。炸桥只关闭陆路；旧存档中的桥下水域在读档时恢复。

## v0.17.21 · 2026-11-03

- 收割者启用至少 1 级协同瞄准后，E 分区射击指定的副目标从侧炮首发开始独立预热和叠加 Heat。主副目标分别计时；取消分火或副目标脱离射界时，副目标已获得的层数按各自剩余时间消退。

## v0.17.20 · 2026-11-03

- 收割者对同一主目标每持续集火 5／3.5／2 秒叠一层 Heat，每层独立持续 6／7／7 秒，最多 2／2／4 层。每层分别加伤 5%／7%／10%，层间相加；分区侧炮按命中时目标身上的层数加伤并刷新现有层，命中标记显示层数。

## v0.17.19 · 2026-11-03

- GM 单位生成器记住上次选择或单独生成的兵种。重新打开面板、换对局或重启后，自动按单位 ID 恢复。

## v0.17.18 · 2026-11-03

- 收割者分别记住自己打热的每个目标。停止集火后，1／2／3 级 Heat 分别保留 3／5／8 秒。分区侧炮在到期前命中该目标并造成伤害，可同时触发 Split 和 Heat，并刷新该目标的 Heat 时间。

## v0.17.17 · 2026-11-03

- 间谍可渗透苏联兵营、战车工厂、矿场和两种反应炉，分别获得训练、资金或断电效果。盟军作战实验室接入力场护盾和左侧战略支援图标。
- 遭遇战内湖新增可通行桥梁，同时保留可修断桥。伊文右键桥梁维修屋装弹炸断对应桥面；工程师可修复，两岸通行和存读档同步更新。

## v0.17.16.1 · 2026-11-03

- 修正收割者集中攻击首轮齐射就能触发 Heat 的问题。从向主目标首次开火起，持续交战满 5／3.5／2 秒后发射的炮弹才有 5%／7%／10% 加伤；换目标或中断交战后重新计时。

## v0.17.16 · 2026-11-03

- 升级分区射击后，侧炮对副目标发射加伤榴弹。受到这枚榴弹伤害的目标显示青蓝色 Split 字样和向两侧扩散的箭形火花；连续命中刷新同一标记。

## v0.17.15 · 2026-11-03

- 集中攻击触发加伤并实际扣血时，受击者上方显示 Heat，外圈炸开一圈橙色火花。连续命中共用一个标记。

## v0.17.14.1 · 2026-11-03

- RA2 天启坦克的对地炮弹和炮口火光现在从左右两根炮管交替发出，覆盖炮塔全部 32 个朝向。普通两发，精英四发。

## v0.17.14 · 2026-11-03

- 单位改造中，收割者的分区射击和协同瞄准解锁时为 0 级，每项可再投入 3 个天赋点。分区侧炮在 1／2／3 级造成 110%／135%／150% 伤害。协同瞄准在距上一次向同一主目标开火不超过 5／4.5／4.2 秒时，加伤 5%／7%／10%，不叠层。

## v0.17.13.1 · 2026-11-03

- 台风级潜艇开火或受击时，艇体在半秒内从水下升起。鱼雷沿艇首方向出管，侧后方目标须先转入左右各 45° 内，近距离会进一步对准。

## v0.17.13 · 2026-11-03

- 普通侦察撤离后，原区域保留 5 个游戏秒的实时视野，到期后地面用 1.2 秒渐暗。读档接续剩余视野时间。
- 收割者再次收到作战指令时取消分区射击，包括重新集火同一目标；移动和部署形态都保留各炮的装填进度。

## v0.17.12.3 · 2026-11-03

- 伊文炸弹引爆时播放尤复的 CRIVEXP 爆炸动画及配套爆炸声。即使伊文已经离开、周围没有其他单位，倒计时结束也能在爆点听到。

## v0.17.12.2 · 2026-11-03

- V3 火箭和无畏战舰导弹被击落时，在拦截高度散出 1～2 块金属碎片。修复地图原点被迷雾遮住时，视野内的碎片也被隐藏的问题。

## v0.17.12.1 · 2026-11-03

- 收割者的两门侧炮向正前方瞄准时，炮座沿车壳外缘平滑前移，使移动与部署形态的正面视角都能看见三个炮口。

## v0.17.12 · 2026-11-03

- 伊文炸弹引爆后，安放方在爆点保留 3 个游戏秒的视野；拆弹不会触发。普通单位或建筑失去侦察覆盖后保留 1.5 秒实时视野，随后地面在 1.2 秒内渐暗。

## v0.17.11.2 · 2026-11-03

- 盟军和苏联遭遇战 AI 的空闲船厂可在海军采购轮次分期造船。预算充足时可预排一艘后续舰艇；新造战舰立即接收海上行动指令。

## v0.17.11.1 · 2026-11-03

- 收割者移动、攻击和部署时，三门榴弹炮各自按《起义》的每秒 90° 转向。目标越出射界时炮管保持朝向，切换动作或失去目标时平滑衔接。

## v0.17.11 · 2026-11-03

- 对局默认镜头缩放从 2.0 调到 1.7，指令栏展开时也能多看约 18% 的战场宽度。轻点鼠标中键恢复到这个视角。

## v0.17.10 · 2026-11-03

- 疯狂伊文和超时空伊文的炸弹在引信期间为安放方提供周围 3 个迷雾格的视野，随携带者移动，爆炸或拆除后收回。

## v0.17.9.2 · 2026-11-03

- 收割者待机时左右榴弹炮朝向车体外侧，部署形态与绿色编队预览同步；分区射击的左右扇形对应实际炮管。

## v0.17.9.1 · 2026-11-03

- 恐怖机器人在车内造成伤害时，宿主车辆向一侧明显倾斜，在车身上迸出白色火花，然后回正。修复静止靶标车体摇晃不推进的问题。

## v0.17.9 · 2026-11-03

- 收割者「分区射击」可从正在攻击的左右侧炮中抽调一门，按副目标所在射界选择。前炮、火箭和另一门侧炮继续攻击主目标，装填进度各自保留。

## v0.17.8.1 · 2026-11-03

- 修复恐怖机器人寄生在敌车内时，单击或框选查看它没有选中音效的问题。

## v0.17.8 · 2026-11-03

- 单位天赋点一经分配即永久占用。已分配的天赋显示投入状态，仍可选择是否在新对局启用。

## v0.17.7.1 · 2026-11-03

- 工程师可从战车工厂占地内下达占领指令，右键与工程作业技能均显示进入光标。修复工程师走到建筑旁最后一个寻路格就停住的问题。

## v0.17.7 · 2026-11-03

- 单位改造可按兵种购买天赋格。新档每种兵种从 0 格开始，最多 2 格，依次消耗 1200、2400 军需券。分配天赋同时需要空格与通用天赋点；退点保留已开格，旧档保留已分配天赋所需的格子。

## v0.17.6.2 · 2026-11-03

- 收割者及其部署炮台的「分区射击」须先由玩家指定主攻击目标，目标进入射程并有空闲榴弹炮时才点亮 E；自动索敌不会解锁。

## v0.17.6.1 · 2026-11-03

- 修正巨型乌贼抓船时触手偏到船外的问题。触手按船身朝向和大小对齐，随船摇晃；抓取动画按原素材的循环帧播放。

## v0.17.6 · 2026-11-03

- 单位改造中的 W 主动和被动技能下拉列表支持逐项悬停，显示技能名称和效果说明。

## v0.17.5 · 2026-11-03

- 驻防商店以 1200 军需券兑换 1 个通用单位天赋点。兑换后在单位改造选择兵种分配，退回的点数可重新使用。新档初始为零，旧档保留已分配的天赋。

## v0.17.4 · 2026-11-03

- 疯狂伊文和超时空伊文的炸弹图标旁显示剩余秒数，最后 5 秒变红。引信保持 30 个游戏秒。

## v0.17.3 · 2026-11-03

- 单位改造优先列出有专属天赋的单位。已研究科技、已分配天赋、各单位已购买的属性强化都可分别开关，保留投入并在新扩展对局生效。

## v0.17.2.7 · 2026-11-03

- 战争迷雾开启时，单位阵亡位置保留最后的视野 3 个游戏秒，之后地面渐暗。留视固定在阵亡区域，随暂停和存档保留。

## v0.17.2.6 · 2026-11-03

- 补回鲍里斯和谭雅的新兵自愈。受伤后每 0.96 游戏秒恢复 1 点生命，可以回满；精英自愈不会重复叠加。

## v0.17.2.5 · 2026-11-03

- 鲍里斯接到建筑标定指令时播放尤复专属空袭确认语音；混编部队由鲍里斯应答一次。点选他和攻击普通单位分别使用选中、步枪攻击应答。

## v0.17.2.4 · 2026-11-03

- 未来坦克 X-1 普攻命中的持续点光只照亮中子节点，修正交战期间整个战场反复变暗、变亮。

## v0.17.2.3 · 2026-11-03

- 巨型乌贼潜游时的身体彩带按所属方着色，缠船时触手也显示乌贼一方的颜色。

## v0.17.2.2 · 2026-11-03

- 双键阵型移动在每个目标位显示对应单位的绿色半透明模型，拖动时同步转向和排布。
- 辐射强度按尤复的 90 逻辑帧间隔分段衰减，修正部署后第一跳提前减伤。

## v0.17.2.1 · 2026-11-03

- 铁幕与核弹瞄准时显示各自的尤复原版光标和实际地面覆盖范围，未探索或地图外的位置显示禁止光标。

## v0.17.2 · 2026-11-03

- 遭遇战 AI 的造船厂会在预算与科技允许时持续补舰，按舰队比例挑选下一艘。困难 AI 的采矿和持续经济收入加倍。

## v0.17.1.1 · 2026-11-03

- 苏联侦察机使用尤复专用动态光标，点击一处即可飞越未探索区域。飞机在拍摄范围内沿航线连续侦察，加入原版发动机、快门声和拍照闪光。

## v0.17.1 · 2026-11-03

- 收割者有两个兵种天赋点。「分区射击」可与「协同瞄准」同时启用。交战时按 E 查看空闲榴弹炮的扇形，左键指定第二个地面敌人；移动与部署形态均保留主目标优先和原有装填。

## v0.17.0.4 · 2026-11-03

- 遭遇战 AI 独立排产基地防御。盟军会建爱国者和光棱塔，苏联会建防空炮和磁暴线圈；普通、困难遇到可见敌机可补第二座防空。战车工厂后优先发展雷达和实验室，三个难度均可生产光棱坦克或天启坦克；普通、困难在具备一辆主战坦克后优先补首辆，简单难度在三辆后优先补。

## v0.17.0.3 · 2026-11-03

- 铁幕抵挡攻击时，在受击载具或建筑上播放原版 IRONFX 闪光和格挡音效。持续保护的明暗脉动更明显，同一目标遭连发攻击时不会叠满闪光。

## v0.17.0.2 · 2026-11-03

- 完善收割者「协同瞄准」。移动与部署形态各按三门榴弹炮的原版射界和射程开火，侧炮的模型在转到机械限位时停住，贴身目标进入榴弹死角。

## v0.17.0.1 · 2026-11-03

- 可以点选或框选被寄生的敌车，查看己方恐怖机器人的头像和状态。寄生期间只能查看，机器人钻毁宿主出来后自动恢复为可指挥的选中单位。

## v0.17 · 2026-11-03

- 新增双键阵型移动。选中单位，在目的地按住鼠标左右键，横拖旋转朝向，纵拖调整每排人数。松开双键按预览就位，Esc 取消。

## v0.16.7.12 · 2026-11-03

- 基洛夫被击毁后以独立残骸从当前高度带火下落，触地后爆炸、散落碎片并对落点附近单位和建筑造成伤害。坠落进度随战斗存档保存。

## v0.16.7.11 · 2026-11-03

- 修正建筑遮挡：贴着建筑后沿的坦克、部署步兵按地面位置被建筑遮住，走到前沿时显示在建筑前方。镜像视角同步排序，机场停机位与维修平台保留各自的显示层级。

## v0.16.7.10 · 2026-11-03

- 基洛夫空艇受损后的灰烟和火花现在跟随空中的艇身。黄血开始冒烟，红血时增加第二处损伤；恢复到半血以上后停止。

## v0.16.7.9 · 2026-11-03

- 修正 V3 火箭与无畏导弹的飞行限速换算。俯冲、转向时亮焰跟随可见弹尾，烟迹从喷口脱离后留在航线上。

## v0.16.7.8 · 2026-11-03

- 无畏战舰的发射准备与补弹分开计时。双弹离架后保留约 5.33 秒的空架舰体，冷却圈显示到下一轮就绪的时间，读档时立即恢复相应舰体。

## v0.16.7.7 · 2026-11-03

- 遭遇战 AI 的兵营和战车工厂可同时出兵。缺装甲且已有步兵掩护时会攒钱造车；普通与困难盟军会按科技和国家条件招募海豹、狙击手等单位。读档沿用新的选兵策略。

## v0.16.7.6 · 2026-11-03

- 台风潜艇发射鱼雷时上浮，持续交战期间保持可见，脱战后重新下潜。巨型乌贼攻击时同样解除潜航，抓船后使用目标船身上的缠绕动画。

## v0.16.7.5 · 2026-11-03

- 修正 V3 火箭抬升时悬空：弹尾在 32 个车身朝向上贴合发射架，离架后尾焰从可见喷口发出。

## v0.16.7.4 · 2026-11-03

- 修正己方 V3 火箭和无畏战舰导弹被击落时误报「Unit lost」。发射载具被摧毁仍正常播报。

## v0.16.7.3 · 2026-11-03

- 修复巨型乌贼游动时像悬在海面上的问题。待机和巡游使用水下色调与透明度，去掉水面黑影，八方向围绕游泳贴图中心定位。

## v0.16.7.2 · 2026-11-03

- 修正地图上单位血条压住身体的问题。原版单位按当前可见帧与炮塔定位，RA3 单位按投影模型定位；军衔、治疗、装填和载员标记随血条对齐。

## v0.16.7.1 · 2026-11-03

- 盟军和苏联建造厂支持 L 出售，点击后倒播建造动画并按出售比例退款。

## v0.16.7 · 2026-11-03

- 苏联核子反应炉改为由雷达设施解锁。保有苏联建造场并建成雷达后即可开工，经典与扩展模式均适用。

## v0.16.6 · 2026-11-03

- 扩展模式的一键维修改为局外科技。两阵营均可在科技树花 1200 军需券永久研究，新开对局可在指令甲板同时维修受损建筑。普通单栋维修仍可直接使用。

## v0.16.5 · 2026-11-03

- 每种单位初始拥有 1 个专属天赋点。在「单位改造」选择收割者可分配或退回「协同瞄准」，移动与部署形态共享选择。旧版科技购买转为已分配天赋，并一次性返还 1200 军需券。

## v0.16.4.1 · 2026-11-03

- 修复单位到达目的地或收到停止指令后，步兵画面偶尔停在最后一步的问题。停稳后立即回到站姿，待机小动作继续按原有间隔播放。

## v0.16.4 · 2026-11-03

- 科技树新增「收割者协同瞄准」。研究后，移动收割者停下交战时和部署后的炮台都能持续转向当前地面目标，让多门榴弹炮覆盖目标并配合火箭攻击。
- 修正相邻收割者先落地时，寻路网格可能误判已预留的空位，导致另一座炮台落点偏移。

## v0.16.3.1 · 2026-11-03

- 优化多辆收割者齐射时的卡顿。复用同型号、同阵营色的弹体渲染器，齐射时降低尾烟发射频率与命中粒子密度，屏外保留音效。

## v0.16.3 · 2026-11-03

- 战斗 BGM 按玩家阵营选择。苏联播放 Tim Wynn 的《Red Rock for Mother Russia》，盟军播放《Rock and Awe》。重播、循环和读档沿用当前阵营，战役准备阶段保持静音。

## v0.16.2 · 2026-11-03

- 核弹分为发射井升空、目标上空下落和触地爆炸，已发射核弹独立于发射井。铁幕在目标本体显示暗色脉动。两座超武设施均使用原版蓄能和释放动画层。
- 疯狂伊文与超时空伊文使用原版炸弹倒计时图像、装弹声和滴答声，禁止从载具中装弹。载体被正常摧毁会提前引爆，工程师拆弹与超时空抹除会安全清除炸弹。

## v0.16.1 · 2026-11-03

- 战场左侧新增战略支援栏。每座己方超武设施有独立的尤复原版图标、充能倒计时和选点按钮，选着部队或未选择单位也能使用。超时空转换保留两次选点。

## v0.16 · 2026-11-03

- V3 火箭从车尾抬架、加速爬升，再沿缓弯俯冲；巨型乌贼按舰体朝向持续显示八方向抓舰动画，摇晃舰体后造成挤压伤害。普通乌贼可夹沉红血舰船，精英可夹沉黄血舰船。
- 大厅科技树新增三级苏联碉堡射程科技及独立图标，分别花费 1200、2400、4800 局外军需券。研究后在新开扩展对局统一生效，满级 8.5 格，比部署重装大兵远半格。
- 盟军和苏联基地车支持点已选车辆原地展开，或用 E 预览地基、选址行驶，到达后重新检查并展开。选中建造场可通过技能栏或 E 收起。

## v0.15.5 · 2026-11-03

- 鲍里斯的米格按尤复飞机攻击逻辑从左右挂点同时发射两枚导弹。普通两架共四枚，精英四架共八枚，分别使用 Maverick3 和 Maverick3E。
- 遭遇战 AI 会指挥辐射工兵在可达位置部署并避开友军，武装直升机可在安全陆地降落架炮，受到地面火力威胁时收炮。部署、武器切换、辐射和伤害沿用玩家指令与同一套规则。

## v0.15.4 · 2026-11-03

- 战斗 GM 面板可将框选单位各升一级，也可以按我方或敌方的阵营，每个兵种生成一个。生成时优先使用当前视野，海军可在视野外寻找水域。
- 瞬间建造覆盖建筑、防御、现场施工和单位生产，开启后进行中的订单也会加速，保留原费用、暂停和就绪放置流程。

## v0.15.3.3 · 2026-11-02

- 鲍里斯引导空袭时保持原版激光指示器姿势，红线和光点持续指向建筑，建筑逐渐变红。按 Flare 的 60 帧武器周期标定约 4 秒后米格才从地图边缘进场。打断引导会清除标记，尚未开火的飞机返航。

## v0.15.3.2 · 2026-11-02

- 盟军和苏联步兵在原地观察射程外敌人时仍会轮流播放待机动作。按尤复节奏从每次动作开始计时，移动或交火结束后恢复待机。
- 巨型乌贼静止时持续刷新游动帧，乌贼与海豚各自使用原版待机帧率。

## v0.15.3.1 · 2026-11-02

- 无畏级每轮发射两枚可拦截导弹，从舰体左右发射架抬起、加速爬升、转向巡航并俯冲。修正对大型建筑的最远开火距离，并同步射程圈。

## v0.15.3 · 2026-11-02

- 盟军和苏联遭遇战 AI 会在经济与基础工厂就绪后主动沿连通海岸建船厂、付费生产本阵营舰队，出港沿岸侦察并攻击可见、可达的海上或沿岸目标。

## v0.15.2.2 · 2026-11-02

- 可驻军民居进兵后切换尤复原版沙袋外观。驻军可从五个窗口射击，选中民居后右键或按 A 可指定目标。旧存档中的民居也能使用。

## v0.15.2.1 · 2026-11-02

- 生产卡先显示建筑或兵种简介，打开解锁路线后仍可查看。战场单选、收起菜单和局外单位改造共用同一份说明，补齐苏联支援飞行器和导弹条目。

## v0.15.2 · 2026-11-02

- 辐射污染区加入由中心向外扩散的脉冲、贴地流动的绿雾与逐渐消退的边缘。辐射工兵使用尤复的部署、驻留和再次释放动作，核爆残留共享地表效果。

## v0.15.1.5 · 2026-11-02

- 磁暴线圈支持右键和 A 键指定敌方地面目标。更换目标时重新蓄电，供电与磁暴步兵充能继续决定是否能开火及有效射程。

## v0.15.1.4 · 2026-11-02

- 苏联战斗碉堡可通过右键或攻击指令让驻军集火射程内的敌方地面单位或建筑。目标失效后恢复自动索敌，空堡会提示需要驻军。

## v0.15.1.3 · 2026-11-02

- 修复核子反应炉、工业工厂、铁幕装置和核弹发射井在建造后半段或出售开头显示蓝色阴影碎块的问题，普通与高清图集均使用原版建筑实体帧。

## v0.15.1.2 · 2026-11-02

- 修复盟军与苏联警犬连续扑咬时被其他单位挡住的问题。扑咬途中遇到单位会尝试从侧面绕行，接触指定目标后才结算伤害。

## v0.15.1.1 · 2026-11-02

- 修正工业工厂被当作实验室的生产和解锁提示。补齐苏联基础单位与建筑简介，补充海军、侦察机、伊文渗透和高级反应堆用途。

## v0.15.1 · 2026-11-02

- 遭遇战的小、中、大地图新增贯通双方基地的东海岸，舰队可从本方港口驶到敌方港口。矿区移至陆地，西侧保留可修桥的内湖。战役和已有存档沿用原水域。

## v0.15.0.1 · 2026-11-02

- 苏联核子反应炉落成后，苏联战车工厂解锁 RA3 收割者和磁暴坦克。

## v0.15 · 2026-11-02

- 苏联生产目录加入核子反应炉、工业工厂、铁幕、核弹井、疯狂伊文、超时空伊文、恐怖分子、辐射工兵、鲍里斯、磁能坦克、自爆卡车、两栖运输艇、巨型乌贼与无畏级战舰。普通遭遇战沿用原版国家和科技限制。
- 大厅开放苏俄、古巴、伊拉克和利比亚；旧档的苏联工厂可用新增生产项，保留原有队列。
- 接入工业折扣、延时炸弹、辐射、自爆、铁幕、核击、乌贼缠绕、无畏导弹、米格空袭与苏联雷达侦察机。

## v0.14.3.2 · 2026-11-02

- 台风级潜艇出厂后自动下潜，潜航时艇身半透明、水面影子消失；受伤后浮现，脱战后重新下潜。鱼雷可在潜航中发射，反潜探测继续生效。

## v0.14.3.1 · 2026-11-02

- 矿车支持右键己方矿场指定返场，也可通过采矿指令点矿场。未满载也可交矿，多辆矿车依次预约，重复点击保留队位与卸货进度。

## v0.14.3 · 2026-11-02

- 尤复天启坦克的地面双炮和防空导弹各显示一个冷却圈，两圈同步读取同一次装填，切换目标时保留原进度。

## v0.14.2 · 2026-11-02

- 指令甲板将基洛夫空艇、武装直升机和夜鹰直升机从载具移入空军页。飞机仍在各自原有的战车工厂或机场生产，火箭飞行兵仍归兵营步兵页。

## v0.14.1 · 2026-11-02

- 指令甲板新增「一键维修」。点击后同时启动所有受损且可维修的己方建筑，沿用按修复量扣费、资金不足等待和满血自动停止的规则；重复点击保留已有维修进度。

## v0.14.0.8 · 2026-11-02

- 苏联战斗碉堡按驻军的 OccupantAnim 播放射孔开火动画。动员兵使用 UCCONS，美国大兵使用 UCFLASH，枪口位置对应各自的射孔。

## v0.14.0.7 · 2026-11-02

- 盟军与苏联战车工厂在半血时切换到受损帧，直至摧毁或修复。修正红血时墙面出现红蓝条纹的问题，附属动画与主体同步切换。

## v0.14.0.6 · 2026-11-02

- 火箭飞行兵在空中被击杀时，从受击高度按尤复 JumpjetCrash 下落，播放原版失控、下坠和触地动画。

## v0.14.0.5 · 2026-11-02

- 碉堡建造卡显示最大驻军人数；悬停或选中己方碉堡时显示尤复驻军格，底部操作栏在空堡和满员时都显示已驻人数／总容量。

## v0.14.0.4 · 2026-11-02

- 载具受到 Rocker 爆炸时按爆心方向、冲击强度与车重绕接地边缘倾斜后回落。尤复车辆阴影留在地面，车体、炮塔、描边与点选随倾斜同步。

## v0.14.0.3 · 2026-11-02

- 恐怖机器人寄生后，为己方提供随敌车移动的自身视野。钻毁敌车后可重新选中、移动；维修清除寄生后停止供给视野。

## v0.14.0.2 · 2026-11-02

- 苏联磁暴线圈从塔顶球心向目标模型放电。普通射击为蓝白，过载射击和磁爆步兵充能为黄白；尤复电弧按 15 Hz 更新三股电流，持续 17 个游戏帧。

## v0.14.0.1 · 2026-11-02

- 己方有驻军的碉堡或民房，首次左键选中，再点本体即可全员撤出。悬停显示撤离光标，出口受阻时提示仍在建筑内的人数。

## v0.14 · 2026-11-02

- 苏联造船厂加入建筑栏，水面落位后在海军栏独立生产台风级潜艇和海蝎。台风使用带气泡尾迹的追踪鱼雷，海蝎需要苏联雷达，分别用平射炮和高射炮应对水面与空中目标。
- 靠岸造船厂优先从默认方向出港，受阻时沿连续水面寻找泊位。受损己方舰艇可以进苏联船坞付费维修，维修臂按伸出、工作、收回依次播放。
- 苏联遭遇战 AI 在中等及以上难度、发现海军威胁且有合法水域时可规划造船厂。旧档保留原有潜艇，新增舰艇和生产队列支持存读。

## v0.13.2.1 · 2026-11-02

- RA3 天启行驶压到可碾目标后，需要保持接触 1.5 秒才会压毁。寻路会等待碾压完成，停车或脱离会取消，读档后继续剩余时间。

## v0.13.2 · 2026-11-02

- 扩展模式保留磁暴坦克（RA3）的生产卡。与收割者一样，拥有苏联战车工厂和反应堆后可生产，GM 仍可直接生成。

## v0.13.1 · 2026-11-02

- 扩展模式的 RA3 天启需要苏联战车工厂和苏联作战实验室，收割者需要苏联战车工厂和反应堆。磁暴坦克仅供 GM 生成。

## v0.13 · 2026-11-02

- RA3 机体接收主光源的动态自阴影；炮塔、车身和履带的遮挡跟随姿态。附近有原版高度数据的建筑按占地与高度在机体上投影，飞过屋顶后解除遮挡。
- 屏内炮艇爆炸、未来坦克中子闪光等强光按可见面积短暂压低战场曝光，随后恢复。暂停会冻结曝光，读档清除上一局的曝光余量，HUD 保持原亮度。

## v0.12.2.2 · 2026-11-02

- 磁暴坦克的电弧沿两张《起义》原版纵向贴图采样，细分随电弧频率调整。移动时，履带扬尘与排气按挂点低频发射，移除每次更新重复生成整段排气的开销。

## v0.12.2.1 · 2026-11-02

- 武器冷却圈只显示当前模式的炮位。先锋炮艇在对撞炮模式显示侧炮和尾炮，切到机枪显示前机枪，切回时按实际剩余时间显示。

## v0.12.2 · 2026-11-02

- 友军单位和防御建筑的普攻小圈按武器着色，独立装填各占一圈。战斗要塞满载五名武装乘员时按两行三列排列；驻军、舰载机位和先锋炮艇可分别查看各自的进度，炮艇切换模式时停用炮位变暗。

## v0.12.1.12 · 2026-11-02

- 幻影坦克、未来坦克 X-1 和先锋武装炮艇接入《起义》盟军机体材质，按装甲反光遮罩采样 EVDefault，按原机体和履带标记裁切透明部分。未来坦克和先锋炮艇的炮口短闪会照亮机体。
- 炮艇炮弹命中、坠毁和苏联英雄爆炸使用原始半精度光晕贴图，保留超过 1.0 的亮度样本。

## v0.12.1.11 · 2026-11-02

- 收割者部署后的炮台按《起义》的血量档位显示战损。中度受损时左侧炮塔冒烟，重损时换用原版战损贴图并增加两层火焰，修复后随血量恢复。

## v0.12.1.10 · 2026-11-02

- RA3 天启的磁力鱼叉须将车身对准目标。修正挂钩伤害、车辆与建筑接触研磨及车辆碾碎计时，保留尤复目标的跨代护甲与血量换算。

## v0.12.1.9 · 2026-11-02

- RA3 天启、磁暴坦克和收割者的车体使用《起义》EVDefault 环境反射、装甲反光遮罩和高画质法线强度。有透明测试标记的履带按材质裁切，受损换皮继续使用相同的反光规则。

## v0.12.1.8 · 2026-11-02

- 多辆收割者用 Q 跳向同一点时，第一辆保留原落点，其余车辆分配到旁边可部署的空位。落地伤害和炮台使用同一落点。

## v0.12.1.7 · 2026-11-02

- 收割者的移动和炮台形态均以四个独立小圈显示武器冷却。上排火箭、前榴弹炮，下排左、右榴弹炮。各圈跟随对应武器的连发间隔或弹夹装填，部署和中途读档后继续计时。

## v0.12.1.6 · 2026-11-02

- 幻影坦克光束命中时的火焰改用《起义》1.1 的 FXFireScroll3。已对照本机游戏包的最高层 DDS，原图为 64×64。

## v0.12.1.5 · 2026-11-02

- 修正己方收割者部署为炮台后受击误播“基地遭到攻击”的问题。

## v0.12.1.4 · 2026-11-02

- RA3 天启坦克接移动指令后可压过敌方步兵、普通载具及沿途围墙，实际碰撞才结算击杀和经验。围墙不区分敌我；普通建筑、水域和岩石仍阻挡陆地通行。尤复天启、战斗要塞及具备重碾抗性的单位保留抗性。

## v0.12.1.3 · 2026-11-02

- RA3 收割者的火箭和榴弹、先锋武装炮艇的炮弹、未来坦克的中子弹体和命中爆炸，会按屏幕像素和镜头缩放选择渲染尺寸。多枚弹体与爆炸同时出现时共用特效像素预算。

## v0.12.1.2 · 2026-11-02

- RA3 单位机体按镜头缩放和输出像素选择 384 至 1024 像素的渲染画布。选中描边和点击判定跟随实际画布，离开视野后释放放大的画布。
- RA3 苏联车辆、未来坦克与先锋炮艇的机体材质启用多级纹理采样，减少远景履带和装甲纹理闪烁。

## v0.12.1.1 · 2026-11-02

- RA3 选中描边只沿实体模型绘制，磁暴坦克短路电环和武器特效不再带绿色外框。被短路瘫痪的载具在车身上显示电弧，面板显示电磁瘫痪；恢复后提示消失。

## v0.12.1 · 2026-11-02

- 收起单位菜单后，展开按钮旁显示当前单位的血条、生命值和经验进度，技能栏仍可操作。切换单位或展开菜单时，两条状态栏继续显示同一份实时数值。

## v0.12.0.4 · 2026-11-02

- 机场被摧毁时，仍隶属该机场的入侵者战机与黑鹰同时爆炸，涵盖停机、装弹、返航和出击。空中飞机在自己的飞行高度播放爆炸。已经转场的飞机保留。

## v0.12.0.3 · 2026-11-02

- 收割者在跳跃范围内接到指令后立即播放起跳动作，约 0.58 秒离地。单选时落地后保持选中炮台，右键敌人或按 A 再点敌人可指定集火目标，S 取消集火。

## v0.12.0.2 · 2026-11-02

- 修复天启等单位受炮弹或导弹命中后找不到发射者的问题。在射程内可以回击开火的敌军及防御建筑。停火命令继续生效。
- RA3 天启的磁力鱼叉会跳过步兵和飞行器，继续寻找可牵引的载具或建筑。切回双炮后恢复普通索敌。

## v0.12.0.1 · 2026-11-02

- 扩展模式 RA3 磁暴坦克累计 6600／13200／19800 经验晋升老兵、精英、英雄。已有存档保留军衔和当前级经验。
- 英雄磁暴坦克每轮双发前先让线圈蓄电 0.20 秒，放电时才命中。停止或更换目标会打断蓄电，途中存读可继续。
- 战场 RA3 军衔徽章按原版 PNG 的颜色和透明像素绘制，避开战场图标显示成白色矩形的问题。

## v0.12 · 2026-11-02

- 苏联兵营增加警犬，可识破伪装并扑杀步兵。保留旧档中的盟军警犬身份，两方分别使用对应的犬种和头像。
- 苏联战车工厂增加基洛夫空艇与武装直升机。基洛夫对地定点投弹；直升机按 E 在空地降落展开 160 毫米炮，再按 E 收炮起飞。两种形态分别使用原版机体。
- 苏联 AI 生产池加入警犬，中等及以上难度也可选两种空中单位。

## v0.11.2.2 · 2026-11-02

- 修正 RA3 单位在战场血条、选中面板和部队头像上的军衔徽章。六种 RA3 单位按所属阵营显示单箭头、双箭头和英雄金星；战场徽章按《起义》原版 75% 比例绘制。苏联精英单位的下一级提示改为英雄。

## v0.11.2.1 · 2026-11-02

- 天启补双管独立后坐、分级炮口焰与命中特效、鱼叉开合倒播、三层牵引光束和研磨。
- 磁暴坦克补左右线圈四层电弧、命中电火花、线圈充能及短路电环。两车补履带／排气与受损状态表现。

## v0.11.2 · 2026-11-02

- 地面载具在空旷地带大幅掉头时，先原地转一小段，再沿车头方向逐步起步。附近有单位或障碍、接近编队落点时仍收紧转弯。车体和炮塔沿用各自的转速，矿车仍由专用采矿与卸货逻辑控制。

## v0.11.1.6 · 2026-11-02

- 扩展模式的苏联武装采矿车每格货舱对应 25 单位地图资源，40 格满载基础收益为 1000 资金。普通矿、宝石与混装按同一单价计算，精炼器在卸货时追加收益。
- 己方和 AI 沿用同一计价。兼容存档中的已装货物按现有货舱数量结算。

## v0.11.1.5 · 2026-11-02

- 修复苏俄扩展模式的载具页漏掉 RA3 磁暴坦克、天启坦克和收割者。缺少战车工厂时显示生产前置，工厂建成后点击对应头像即可排队生产。

## v0.11.1.4 · 2026-11-02

- 接回尤复步兵的陆地、水中待机动作。磁暴步兵、动员兵、美国大兵等在无任务时分批播放自己的原版动作；移动、开火和部署优先。间谍伪装沿用所复制步兵的动作。
- 修正狙击手、心灵突击队等单位的动作表，补回美国大兵和盟军工程师第二段待机的末帧。海豚停游时按原版 IdleRate 缓慢游动。
- 给动员兵、磁暴步兵、防空步兵、苏联工程师及两种逃生乘员补齐 2 倍图集。

## v0.11.1.3 · 2026-11-02

- 修正《起义》收割者跳跃部署时提前悬停、腿部脱节和影子随身升高。起跳动作在准备结束时接上弧线，短跳也按实际弧长计算飞行时间。
- 触地后切换为原版炮台姿势，播放独立的腿部脱落、扬尘和落地音效。途中读档延续飞行进度。

## v0.11.1.2 · 2026-11-02

- 修复遭遇战 AI 的入侵者、黑鹰在目标消失后带弹降落野外并停止出击的问题。中断任务后返回己方机场，停妥后由 AI 按可见目标重新派遣。
- 已滞留野外的 AI 战机也会执行返航。无可用机位时在空中等待，有机位后再进场降落。

## v0.11.1.1 · 2026-11-02

- 收割者选中与取消选中时播放《起义》的展开和收回动画，并按原版权重切换待机动作。
- 收割者从对应炮口发射旋转榴弹或带烟迹的火箭，英雄火箭使用独立弹体与命中特效。在途存档保存发射时的军衔和弹道进度。

## v0.11.1 · 2026-11-02

- 选中己方战斗碉堡，点击驻军头像可单独撤出该士兵，D 仍撤出全部。出口受阻时士兵留在堡内。
- 碉堡对地射程补入占地。从 2×2 碉堡中心量，5 格基础射程加 1 格占地半宽，共 6 格。射程圈和开火判定使用同一个距离，空堡显示灰圈，有可开火驻军时显示青色圈。

## v0.11 · 2026-11-02

- 扩展模式苏联战车工厂开放 RA3 磁暴坦克（2200／22秒）、RA3 天启坦克（2000／20秒）和《起义》收割者（1200／10秒）。旧存档的工厂和 GM 靶标也能使用新单位。
- 三车接入官方模型、独立武器、Q、苏联军衔图标、生产／选择图、英文语音、开火音效和死亡碎块。收割者落地后由移动单位替换为固定炮塔，保留血量比例与经验。
- 制作来源、测试入口及仍需对照的表现见[苏联 RA3 首批移植](RA3_PORTING.md#soviet-ra3-v011)。

## v0.10 · 2026-11-02

- 苏联战车工厂新增恐怖机器人（500）、V3 火箭车（800，需雷达）、天启坦克（1750，需作战实验室）。实验室需建造厂、战车工厂和雷达，造价 2000。
- 天启切换地面双炮和防空导弹并自行维修。恐怖机器人扑杀步兵、寄生地面车辆，外部维修能清除寄生。V3 向指定地点发射可拦截的火箭，发射后显示空架，装填完毕恢复载弹模型。
- 苏联实验室的力场护盾可短时保护附近己方建筑，代价是己方暂时断电。基地车收起期间保留移动指令，折叠结束后才按当前路况寻路。

## v0.9.2.1 · 2026-11-02

- 盟军、苏联建造厂在玩家或 AI 放下就绪建筑时播放一次原版吊臂动画。苏联基地的待机吊臂与常驻灯光同时显示。
- 盟军造船厂交船时用生产吊臂替换待机吊臂。修正两座基地和盟军船厂部分灯光、吊臂的正常与受损帧范围。

## v0.9.2 · 2026-11-02

- 多功能步兵车细化轮毂、车侧护板、散热格栅和发射架。三套乘员炮塔分别处理炮管、支架与外壳。
- 超时空采矿车细化矿斗加强筋、驾驶室侧沿及履带轮组，CMIN 和 CMON 两副车体均重烘 32 个朝向。
- 同色同朝向对照与 Godot 模型、炮口、采矿和乘员验证记录在本机 `refs/allied-support-detail-v1/`。后续苏联单位的制作要求见[模型制作标准](MODEL_RENDERING.md)。

## v0.9.1.1 · 2026-11-02

- 建筑和生产队列按本局玩家阵营选择尤复顾问语音。苏俄使用 csof 系列，盟军使用 ceva 系列。占领敌方建筑后仍由己方顾问播报。
- 右键暂停建筑或单位生产时播报 On Hold，继续时播报 Building 或 Training，再次右键取消时播报 Canceled。同优先级提示按顺序播放，避免完工提示被紧接着的提示截断。

## v0.9.1 · 2026-11-02

- 盟军灰熊坦克接入第一辆精细化样车。两侧履带各增加五组负重轮，细化炮塔肩部、炮管套筒及车体散热格栅。车身、炮塔与投影按原版 HVA 重新烘焙 32 个朝向。
- 样车可用 `ra2pipe/vehicle_surfaces.mjs` 的 `grizzly` 模式独立再生成。Godot 实际渲染通过两个玩法模式的模型回归，并验证三辆灰熊执行同一移动指令时连续转向。

## v0.9 · 2026-11-02

- 苏联兵营可训练磁暴步兵（500）。防御栏新增围墙（100／段）、战斗碉堡（500）、防空炮（1000）和磁暴线圈（1500）。线圈需要电力建筑、雷达和建造厂。
- 磁暴步兵右键友方线圈即可持续充能，空闲时也可为附近线圈充能。正常供电时一人将基础伤害从 200 提高到 300，射程由 7 格增至 8 格。低电时两人可维持基础射击，三人可强化；充能只影响被选中的线圈。防空炮使用独立的 32 向炮塔，射程 12 格。
- 碉堡能容纳 5 名可驻军步兵。动员兵和美国大兵使用各自的驻军武器，选中碉堡按 D 撤出，碉堡仍属原阵营。围墙就绪后预览补墙位置和费用，放置时逐段扣款。苏联 AI 可分派部队充能和驻防。
- 兼容 v0.7、v0.8 实际存档，旧兵营读档后即可训练磁暴步兵。

## v0.8 · 2026-11-02

- 苏联兵营新增工程师（500）和防空步兵（300）。防空步兵需要先建苏联雷达（1000）。战车工厂新增防空履带车（500），共 5 个载员位，每名乘员最多占 2 位，按 E 卸载。
- 防空步兵和履带车自动按目标选择武器，对地均为 5 格，对空分别为 8 格和 10 格。精英分别使用对应的对地／对空武器。高射炮随距离增加散布，对空爆炸不会伤到正下方的地面单位。苏联 AI 可以建雷达，并在两种防空单位中按敌情选择生产。
- 苏联工程师可占领敌方可占领建筑、修复己方受损建筑、拆除已放置的 C4。苏联维修厂从原版 NADEPT_C 图集分别播放伸臂、作业和收臂，受损时切换对应动作帧。

## v0.7 · 2026-11-02

- 遭遇战新增玩家阵营「苏俄」和对手「苏联」。双方独立选择阵营，可用预建基地或在 RA2 模式下由基地车展开。大厅记住选项。
- 苏联首批建筑为建造厂、磁能反应炉、兵营、矿场、战车工厂、维修厂和哨戒炮。兵营训练动员兵，战车工厂制造犀牛坦克、武装采矿车和基地车。武装采矿车装满 40 单位后沿地面返场交款，也可用车载炮塔自卫。
- 苏联 AI 通过本阵营的建筑队列恢复基地、补充矿车及生产陆军。科技路线、资源消耗和胜负条件沿用对局规则。旧版盟军存档按加入苏联目录前的指纹校验。

## v0.6.0.1 · 2026-11-02

- AI 步兵现在可以给视野中的建筑评估普通和部署武器。此前遇到建筑会重复调用飞行单位接口并报错。
- 幻影场可见性检查只枚举同一战场的 RA3 幻影坦克。载入旧存档时自动恢复这个索引，开场、关场、叠加覆盖、反隐及死亡继续使用原有规则。

- 迷雾长局在第 19 个完整模拟分钟停止，第 15 分钟存档已用 v0.7 读取。

## v0.6 · 2026-11-02

- 驱逐舰发现水下目标后派一架鱼鹰出击。每架携带一枚深水炸弹，返舰后 10 秒补弹，被击落后 400 个逻辑帧（约 26.7 秒）补机。起降切换原版 DEST／DESTWO 船体及投影，使用 Osprey 起飞、投弹和着舰音效。
- 水下接触按阵营共享。驱逐舰和海豚侦测 8 格，台风潜艇侦测 7 格。最后一个有效侦测单位离开后清除锁定，未投弹的鱼鹰返舰。水面目标继续走驱逐舰的 155 毫米舰炮。GM 单位测试可生成台风攻击潜艇验证。
- 来源为本机尤复 expandmd01.mix 的 rulesmd.ini 中 DEST、ASW、ASWBomb、ASWLauncher、DLPH、SUB 与原版 DESTWO 体素。侦测用 Godot 平面距离，飞行沿用项目的连续运动。苏联生产线仍待接入。

## v0.5.14 · 2026-11-02

- 战场换为温带海岸。地表按世界位置混合草地、泥土和砂砾。纹理与法线取自 RA3 Mod SDK 的 `XMLFiles/Terrain/Terrain.xml`，对应 `Grass_CapeCod05`、`Dirt_CapeCod01` 和 `Gravel_Heidelberg01`。地形覆盖范围与光照由 Godot 材质计算。
- 海岸使用 `Sand_SantaMonica01` 的颜色纹理。水面参考 SDK 的 `WaterModels.xml` 中 FXOceanRA3、FXCaustics、FXDepthLut 的分工，在 Godot 内按岸距混合湿沙、浅滩和深水，并计算动态波光与碎浪。水面轮廓跟随对局水域和修桥后的水域变化。

## v0.5.13.1 · 2026-10-29

- 船厂已有原版船坞素材时，不再额外绘制圆形浮台及装饰波纹；无原版素材的水上建筑仍保留程序化底座。
- 修复舰船转向期间侧滑／倒滑：实际航速方向跟随受ROT约束的船头，急转先转向；开阔转弯检查使用水面网格，两栖运输艇使用两栖网格。保留原速度／ROT数值，连续转向仍是Godot适配。
- 核查海豚入口、前置、出厂和四类动画：海军栏中需要船厂＋作战实验室；未复现缺单位或缺素材。海军专项124项、地面转向176项通过；实际圈消失和移动观感待用户确认。

## v0.5.13 · 2026-10-29

- 选中单位增加RA3风格浅绿色轮廓描边：沿真实步兵、车体、炮塔、飞行器、船体及RA3实时模型边缘显示，保持约1.5个视口像素宽；不把阴影、血条、技能特效或选中圈描出来。
- 同步动画、朝向、受击摇晃、飞行高度与当前伪装外形，随隐身透明度淡化；取消选择、进入载具、隐藏或死亡后清除。只新增SELECTED表现，不改悬停、攻击光标、命中与选择判定。
- 独立材质绘制在原模型下方，保留阵营色／受伤／超时空等原材质；图集采样限定当前帧，避免邻帧串边。来源、后台验证与视觉边界见[描边说明](UNIT_SELECTION_OUTLINE.md)。

## v0.5.12.1 · 2026-10-29

- 修复对空命中爆炸和伤害数字落在飞机地面坐标的问题：使用当前飞行显示高度，命中动画／火花／闪光及通用瞬发光束同步抬高；空中爆炸不再留下地面灼痕。
- 投射物缓存最后已知目标高度并随现有快照保存，覆盖目标消失、致死命中、下降途中及旧存档仍有活目标的情形。命中判定、伤害、射程和范围结算继续使用原逻辑坐标。
- 实际精英多功能步兵车攻击炮艇／战机／飞行兵复现并验证；独立渲染截图已检查，详见[验证记录](VERIFICATION.md)。

## v0.5.12 · 2026-10-29

- 按用户反馈削弱未来坦克X-1的Q拆建筑能力：沿线、延迟末端伤害对所有建筑统一乘0.5，各军衔均生效；对兵／对车、普攻、射程、持续时间和15秒冷却保持原规则。
- 新增独立`ra3_gameplay_balance.json`保存IronTide平衡倍率，官方起义XML导出不改写；技能说明同步显示建筑伤害降至原来的50%。
- 完整Q同落点的新兵测试：盟军基地伤害182.81→91.41（1000血），兵营285.94→142.97（500血）；实际命中随扫射落点／占地变化。新增军衔、时间步、目标类型和存读档对照，见[验证记录](VERIFICATION.md)。

## v0.5.11.1 · 2026-10-29

- GM靶标不再关闭物理回调：地面保持静止，飞行靶标继续盘旋／悬浮但不还击；旧存档中的靶标标志同样使用此行为，普通生成单位保持原控制方式。
- 保留死亡回调恢复保护，避免靶标冻结机制影响尸体释放；复测幻影残骸5秒后渐隐、9秒回收，以及炮艇坠落后再计时回收。当前源码未复现幻影碎块永久滞留，不将既有回收逻辑描述为新增修复。
- 新增真实GM生成／飞行／读档专项，修前11项中5项失败，修后全部通过；7组340项回归通过，详见[验证记录](VERIFICATION.md)。

## v0.5.11 · 2026-10-29

- 车辆死亡接入原版PIECE／TIRE／GASTANK体素碎块，按类型数量与上限随机散落，轮胎反弹、碎片翻滚，落地或到期回收；原建筑SHP碎片也接入持久化落地结算。
- 有Crewed的车辆／飞机按CrewEscape=50%尝试逃生，最多一名，保留阵营与安全出口；矿车、机器人、无人舰载机不生成驾驶员，原乘员销毁流程独立保留。
- 接入Explodes／DeathWeapon／DeathWeaponDamageModifier和碎片弹头，按原装甲倍率、卧倒减伤、范围衰减及友军规则结算；普通IFV不因存在DeathWeapon字段就核爆，出售／超时空抹除不误炸。
- 连锁爆炸采用有界队列；碎片位置、速度、寿命、随机状态和未结算伤害随存档保存，暂停与迷雾不改变伤害结果。补缺失的YR死亡专用弹头，不覆盖现有战斗定义。
- 后台专项与原有死亡／伤害／运输／存档／RA3坠毁回归见[验证记录](VERIFICATION.md)。原规则数值已消费，连续地图碰撞与落点仍属Godot适配；外观等待实机确认。

## v0.5.10.1 · 2026-10-29

- 修复RA3幻影无需转身就能攻击：固定挂点独立识别RA3身份，不再依赖旧RA2数据标记；显式攻击和自动索敌均转动车身，开火检查读取实际限速后的车身朝向。
- 普通／英雄棱镜炮按官方AcceptableAimDelta=10°瞄准容差判断；背向行进时不能用虚拟炮塔向后开火。保留RA2炮塔单位的独立转向和原2°容差，不改变武器伤害、冷却或车身转速。
- 新增57项真实开火／物理帧专项，包含15／60／120Hz、角度边界、主动／自动攻击、移动和中途存读档；结果见[验证记录](VERIFICATION.md)。

## v0.5.10 · 2026-10-29

- GM静止靶标加入RA3幻影及先锋炮艇，改为从已注册的R3单位动态生成；保留步兵、灰熊，未来新增RA3单位自动纳入，无需再修改固定名单。
- 按钮改为“生成静止靶标（含全部 RA3）”，所有靶标保持敌方、静止、不自动开火；保留合法地形／空间检查和实际生成数量提示。

## v0.5.9.1 · 2026-10-29

- 幻影英雄武器补第二跳散射，保留原20点CANNON伤害类型、3目标上限、射程与延迟，继续跨代伤害适配；补LIGHTNINGFX／GLOWFX／PLASMAFX、双耳伪装光线、树／雪树／岩石／卡车以及关闭幻影场的过渡动画。
- 先锋炮艇三个炮位分别维护目标、装填、弹夹、瞄准和炮口特效；切换武器、旧存档迁移、GM重置同步。对撞炮弹补炮口方向曲线与有限追踪，命中后才结算。
- 炮艇补空中坠落、触地爆炸与300点原死亡武器、友军半伤、分块残骸；补MetaImpact击退与原坠毁爆闪／火焰／烟雾，原LightSource按照明处理。停机死亡与超时空抹除不误触空中坠毁伤害。
- 新增完整消费者回归并重跑三个RA3单位。曲线求解、物理推力、2D照明、环境分类仍有明确Godot适配边界，详见[补齐记录](RA3_COMPLETION.md)，不宣称全部SAGE引擎已复刻。

## v0.5.9 · 2026-10-29

- 加强盟军遭遇战AI：美国大兵／重装大兵按可见目标、原版武器装甲效率、射程和最小射程选择部署；对空／反装甲使用GGI导弹，近距与反步兵时改用步枪，接敌结束后起身恢复原行军或守卫任务。
- 普通／困难AI优先向已发现矿区的合法建造区域扩建矿场，分别最多2／3座，矿车目标4／6辆；简单保持1座、2辆。队列和矿场待赠矿车都计数，补矿优先于继续购军备，闲置矿车重新采矿，不重置卸货进度。
- 新增有限救急：无存活矿车、有可用矿场／生产者及已探索矿石，连续45秒资金缺口后补款。简单无补助，普通／困难整局上限为1／2辆矿车价格（当前1400／2800）；只补实际缺口，走原生产付款流程，计时、已用额度和部署任务随存档恢复。
- 保留科技／国家／建造范围／战争迷雾及虫群规则，不增加伤害或视野。矿场是邻接扩建，未新增远征基地车开矿、完整YR AI脚本解释器或胜率平衡保证。来源、回归和交接见[AI说明](SKIRMISH_AI.md)。

## v0.5.8 · 2026-10-29

- 接入建筑摧毁／出售逃生人员：按原Crewed、阵营售价除数、1～5上限、占领惩罚和建造场工程师分支；普通受伤不生成新兵，光棱塔、船坞等Crewed=no建筑不出兵，超时空抹除不出兵。
- 步兵普通死亡从首帧完整播放原Die1／Die2，取消碰撞并到期回收；按InfDeath接爆炸、火焰、电击、心灵爆头、融化、重击动画。火焰分离方向与阴影，电击保留原循环次数。
- 从本机正版YR导入36组死亡媒体，建筑和载具消费原Explosion列表，建筑按DebrisAnim及Min/MaxDebris飞散碎片；落地与回收有界，暂停、迷雾同步。
- LeaveRubble民居保留原最终废墟帧；废墟、逃生兵、随机状态支持存读档。逃生专用技师／动员兵／尤里新兵不进入生产列表，不更改旧列表指纹。
- 原程序18条字节核对及专项/回归见[对照](YR_DEATH_AND_SURVIVORS_AUDIT.md)。连续落点、碎片弹道、无碰撞废墟为Godot适配；未包含车辆体素碎块、驾驶员逃生、碎片伤害/DeathWeapon和病毒/变异连锁。表现待用户确认。

## v0.5.7.5 · 2026-10-29

- 三种 RA3 单位按官方起义 XML、继承模块和实际运行入口集中检查，记录来源、消费路径、回归覆盖和剩余差距，见[三单位检查](RA3_THREE_UNIT_AUDIT.md)。
- 补齐未来坦克的原生基础回血：启动延迟1秒，此后每0.5秒2点；英雄回血独立叠加，存档继续原计时。炮艇既有基础回血保持，配置从两单位自己的 AutoHealBehavior 导出。
- 修正三个RA3单位的经验栏仍套用尤复两档军衔文案：精英正确显示“距英雄”，最高级显示“英雄”；RA2最高军衔仍为精英。
- 新增真实 Unit 生命周期与持续开火回归，覆盖三单位、炮艇双模式、军衔、15/60/120Hz、弹匣和存档；更新幻影车体检查以排除新增阴影专用网格，保留车体/履带/炮口/像素断言。
- 炮口军衔特效按原版共用定义保持；没有为了升星观感提高伤害、扩大范围或更换颜色。

## v0.5.7.4 · 2026-10-29

- 修正未来坦克等RA3残骸仍聚成整车：原9／10／11块COL几何不变，修补Godot抛散换算，按块相对原点距离产生径向分离，保留随机扰动和独立旋转。
- 落地后水平运动与旋转平滑衰减，避免触地瞬间全部停止；捕获范围随碎块扩展并保持有界分辨率，减少边缘裁切和模糊。原5～9秒渐隐／回收不变。
- 真实死亡、固定种子前后对照与共用残骸回归见[残骸审计](RA3_WRECK_DYNAMICS_AUDIT.md)。力度／地面阻尼仍为Godot表现适配，不宣称SAGE物理等价，待用户确认观感。

## v0.5.7.3 · 2026-10-29

- 补齐未来坦克 X-1 中子球的原版飞行弹体：从实际炮口沿浅弧线加速飞向目标，到达后才启动扩散球与伤害，不再直接生成在目标处。
- 飞行球、命中节点均消费原普通／英雄模型和材质：普通、老兵、精英为蓝紫，最高英雄级变红粉，门槛按官方 `Upgrade_Veterancy_HEROIC`。
- 飞行状态支持存读档与不同帧率，旧节点存档继续原时钟；保留既有跨代伤害和武器装填。源码／原程序证据、适配边界见[中子球对照](RA3_NEUTRON_FLIGHT.md)，最终表现待用户确认。

## v0.5.7.2 · 2026-10-29

- 修正GM静止靶标阵亡后尸体永久停留：静止标志只冻结存活行为，有阵亡动画时恢复死亡回收回调；读档保留静止标志也不能跳过死亡计时。
- 新增真实等待专项，从GM生成、实际受击死亡一路验证原单位释放，以及三种RA3残骸5～9秒淡出和9秒到期释放；保持存活靶标不移动、不自动攻击。未改变原残骸寿命。
- 310项回归与启动准备通过；复现与证据见VERIFICATION。请重启游戏后复测新靶标，目标环境观感仍待确认。

## v0.5.7.1 · 2026-10-29

- 未来坦克Q按起义1.1原程序修正：SweepDistance是总跨度，横向范围不再扩大一倍；两束由近向远斜向交叉，伤害与显示共用端点。保留原武器伤害及跨代换算。
- 施放者死亡停止新增Q扫射，已发出的末端延迟命中仍结算；停用时光束与伤害共用暂停时钟，避免显示先结束。
- 炮艇侧炮射界、转向及俯仰同时用于骨骼与开火判定，不再炮口未转到却开火；状态随存档保存。机枪模式接入官方76%视野，与英雄增益叠乘，切回双炮恢复。
- 补两单位交战／受击选择语音、未来坦克Q口令和炮艇机枪攻击语音；原Multisound改为各层同时播放，避免机械音挤掉人声。
- 验证与未完成的原引擎差距见[本轮审计](RA3_EXPANSION_FIX_AUDIT.md)。保留同期v0.5.7光照／阴影；最终表现待用户确认，不宣称全部引擎模块已复刻。

## v0.5.7 · 2026-10-29

- RA3幻影、未来坦克、炮艇改用官方默认下午光照的太阳光、两盏补光和暖环境光；伪装物与残骸同步光照配置，保留已有开火灯。
- 三种原生3D单位用实际蒙皮网格生成平面轮廓阴影，替换固定椭圆；阴影随车身、炮管、机翼转动，飞行高度影响地面偏移、柔化和浓度，伪装/隐藏同步淡出。
- 阴影单独合成一次透明度，不因网格重叠变黑，不进入单位命中轮廓；30Hz更新，离屏停止捕获。未改RA2预渲染资源，也未实现全地图SAGE阴影图或跨单位武器照明。
- 来源、适配和验证详见[RA3光照与阴影对照](RA3_LIGHTING_AUDIT.md)，视觉状态pending_user_visual_confirmation。

## v0.5.6.6 · 2026-10-28

- 修正RA3残骸每次相同的抛散和旋转：按官方Collapse/Schema读取逐骨随机扰动和旋转强度，幻影11块、未来坦克9块、炮艇10块分别使用各自参数。保留原COL预制分块和全部材质表面，不随机切割模型。
- 每次死亡使用独立表现随机流，补4～5秒随机Lifetime；碎块按各自飞行时间落地，不再统一一秒截停。落地用旋转包围盒防止碎块穿地，扩大捕获范围而不缩小世界模型。
- 263项专项检查及启动准备通过；重力、力度换算、落地仍为Godot适配，未实现完整SAGE刚体、OCL与ContactTag反馈。视觉状态pending_user_visual_confirmation。来源与缺口见[残骸随机性对照](RA3_WRECK_DYNAMICS_AUDIT.md)。

## v0.5.6.5 · 2026-10-28

- RA3幻影坦克接入SDK受损状态：约2/3血量冒烟、约1/3血量切换原版受损贴图并加入两层火焰；伪装时隐藏烟火，维修恢复外观，不再叠加通用42%低血烟雾。
- 补消费原生MaxSpeedDamaged=75%，按当前最大生命判断受损，维修后恢复；原贴图/粒子附着点来自本机起义，身体材质独立，不影响旁车。
- 扩大核对模型/动画/武器链，记录仍缺的三种车体FX网格、伪装射线、地形伪装物、夜间车灯、场模型条件、退出过渡及英雄二级散射。详见[幻影模型状态对照](RA3_MIRAGE_CONDITIONS_AUDIT.md)，不宣称全量完成。
- 645项回归及实际启动准备通过；受损画面仍待用户确认。

## v0.5.6.4 · 2026-10-28

- 修正炮艇普通／英雄炮击冲击波异常膨胀：起义原程序 `ClientRandomVariable` 在 `High <= Low` 时直接返回 `High`；原数据 `.75 → .1` 被旧实现错误随机取值，径向增长最多放大 7.5 倍。现在按原程序取 `.1`，不改伤害半径、不改原模型／XML。
- 补倒序正负区间、正常区间、真实粒子生成和最终渲染尺寸回归；保留同场景修改前后截图。共用采样器对重伤火焰的倒序负增长也遵循原程序规则。
- 根因及 CPU 地址见 [炮艇武器对照](RA3_GUNSHIP_WEAPONS_AUDIT.md)。截图已检查，最终视觉表现仍待使用者确认。

## v0.5.6.3 · 2026-10-28

- 确认官方《起义》为最终规则，Upheaval 只作查漏。炮艇炮台恢复官方 180°/秒转向、前枪 20°/秒俯仰与 -30°限角、侧炮真实 ±45°限角；保留前版原资源和清晰度改进。
- 从本机《起义》1.1 程序静态追踪中子球 DamageSphereUpdate：逻辑常量为15Hz，展开查询在半径到达上限后停止；修正6秒持续伤害，加入包含高度的空中接触判定，保留不能主动锁定空军的主炮限制。跨引擎碰撞体仍为适配。
- 未来坦克Q连续伤害改用原程序15Hz逻辑时钟，动画／移动／建造秒数不统一缩放；旧存档连续伤害游标按时间迁移，避免重放。
- 实际命中验证三种RA3单位军衔加攻、生命、射程、射速及英雄武器；补炮艇独立被动回血（每0.5秒2点），与英雄回血并存；切换武器保留各自弹匣进度和冷却。
- 完整XML审计与仍未复刻的引擎行为见 [对照记录](RA3_UPHEAVAL_FULL_AUDIT.md)。炮台及接触视觉表现待用户确认。

## v0.5.6.2 · 2026-10-28

- 炮艇爆炸从固定 384×384 离屏渲染改为随镜头／显示缩放提高采样分辨率；128 像素分档、单效果上限 1536、同时效果约 8M 像素预算，保持原世界尺寸与伤害范围。
- 对照 Upheaval 的双炮／机枪／英雄武器状态：修正三炮台 360°/秒转向、180°/秒俯仰，解除误用待机扫描角度造成的攻击转向限制。
- 机枪读取 Upheaval 普通／英雄曳光配置，保留分数发射数量；补入零售原版命中闪光、动画火花及英雄曳光命中火花，击杀和读档清理均覆盖。
- 爆炸粒子参数与 Upheaval 一致，核心／冲击波模型逐顶点核对无额外缩放；未凭伤害半径缩小波纹。SweepSpeed 的 CPU 算法、精确 HDR／场景深度仍有差异，详情见 [炮艇武器对照](RA3_GUNSHIP_WEAPONS_AUDIT.md)。表现待用户确认。

## v0.5.6.1 · 2026-10-28

- 分辨率调整移到下拉菜单关闭后的延迟调用，模式切换与窗口尺寸调整分帧处理；完成后按系统实际客户区同步画布与输入变换，连续切换仅应用最后一次请求。
- 实际输出尺寸改读系统窗口，切换中显示提示；补充真实根窗口的下拉菜单切换、四角填充、像素坐标点击与快速连续切换回归。用户截图中的黑边/偏移现象仍待目标环境复核。

## v0.5.6 · 2026-10-28

- 默认改为1440p窗口启动，窗口超过屏幕工作区时自动等比缩小；保留五档分辨率选项。
- 旧版保存的全屏标记回退窗口，已选分辨率保留。此后手动选择的模式仍可保存，F11仍可切换。

## v0.5.5 · 2026-10-28

- 主菜单设置和战斗内设置新增「显示模式／窗口分辨率」：720p、900p、1080p、1440p、2160p 五档，选择立即生效并自动保存，下次启动恢复；两个入口同步。
- 全屏明确使用显示器当前原生分辨率，窗口尺寸选项在全屏时禁用；显示实际输出尺寸。返回窗口恢复选定尺寸，超过可用屏幕时等比例缩小并居中，F11 同样保存模式。
- 显示偏好独立存入 user://display_settings.cfg，非法配置回退默认1440p／全屏，不改玩家养成或对局存档。

## v0.5.4 · 2026-10-28

- 按 EA 起义 XML 与 Bibber Upheaval 1.16 交叉核对，补未来坦克与先锋炮艇受损冒烟、重伤原版贴图与着火，维修恢复；移除两单位重复的旧通用冒烟。未来坦克受损速度接入原值 75%，炮艇保持原速度。
- GM 增加中文／ID 搜索、敌我／数量／军衔／血量生成、快捷测试两单位与静止靶标、选中单位冷却／弹药重置及仅清理 GM 生成单位。飞机生成时保证机身可见；建筑与地形阻塞时报告实际数量。
- 后台可直接进入无 AI、无胜负／奖励结算的单位测试场；战斗 Ctrl+G 打开同一面板，修正右侧锚点和作弊勾选同步。测试场标记和静止靶标支持存档恢复。
- 原版中画质粒子分支移植，完整 CPU 引擎与高画质深度效果仍有适配差异；观感待用户确认。完整来源、使用方法与验证见 RA3_UPHEAVAL_GM_AUDIT。
- 9 组 686 项检查通过；主工程导入和最终 GM 专项复核通过。

## v0.5.3 · 2026-10-28

- 按用户选择将默认目标从 3840×2160 改为 2560×1440，设置说明同步更新；保留全屏原生输出、HiDPI、F11 切换及现有界面比例。

## v0.5.2.1 · 2026-10-28

- 修复启动阶段 RA3 受损特效脚本的类型推断／加载问题：保留已补齐的 key:String、volume:Dictionary 声明，模型在实例创建阶段加载受损特效，避免将炮艇工具的 Battle/Unit 引用带回模型预加载链。
- 独立启动专项 12 项通过，覆盖未来坦克／先锋炮艇模型与特效创建、贴图加载、受损及修复结束；实际启动入口重新执行成功。默认分辨率和其它玩法不变。

## v0.5.2 · 2026-10-28

- 默认输出目标调整为 3840×2160，默认全屏，启用 HiDPI；全屏实际采用显示器当前分辨率。保留 1600×900 逻辑布局和 canvas_items 原生输出，避免 4K 下文字、按钮变得过小。
- F11 可切换全屏／窗口；返回窗口时按当前屏幕可用区域居中，主菜单与战斗设置补充快捷键说明。本次不修改 Windows 分辨率，也不更换模型或像素素材。

## v0.5.1 · 2026-10-28

- 右侧生产卡片改为固定底部情报区：悬停显示头像、价格／生产状态、能力与解锁条件，不再弹出遮挡战场的大浮框。鼠标可移入情报区滚动阅读，说明保持到下一项；切换目录或工厂清除过期说明。
- 维修／出售、分类、工厂与单位队列提示一起接入固定详情；可生产卡片使用青色描边，受限卡片使用橙色描边。保留 RA2 头像、圆形生产进度与就绪闪烁，沿用 RA3 式分类和独立工厂分组。
- 解锁路线展开时暂时替换详情区，给生产列表留出空间；未改变生产、扣费、长按批量或右键暂停／取消规则。界面观感待用户实机确认。
- 7 组 1269 项检查通过，真实启动入口资源准备通过；交接和验证边界见 VERIFICATION。

## v0.5.0.9 · 2026-10-28

- 未来坦克 Q 超出范围时先寻路接近，进入起义原生 250 距离（本地图 375）后才展开并开始冷却；无法接近、S 停止或新移动命令不会空放／消耗冷却。技能范围预览同步使用真实施放距离。
- 横扫拆分为沿线 25 伤害和末端 50 伤害；末端按原定义延迟 0.1 秒，非步兵倍率 30%。删除错误的“每 0.1 秒把两者一起结算”，原生 DamageInterval=0 按固定 30 步连续采样，低帧率补齐事件，独立于尤复 15 帧速度。
- 命中使用单位碰撞圆／建筑占地轮廓；延迟尾帧在光束结束后继续结算，保存读取恢复事件游标，保留既定跨代血量换算。七组 577 项通过。
- 下载并对照 Bibber 的 Upheaval 1.16 源码，区分其 RA3 移植写法与官方起义模块。完整来源、差异和 CPU 证据边界见 [Q 逻辑对照](RA3_RIOT_AUDIT.md)；操作及横扫观感待实机确认。

## v0.5.0.8 · 2026-10-28

- 按起义 XML、FXShield、FXLightning 和 GPU 粒子着色器修正未来坦克球体及先锋质子炮：离屏特效改为原生加法合成，去掉方形贴片遮底和重复透明度衰减；球壳使用顶点视角衰减、原始随机透明度曲线及地面交线。
- 修正 GPU 光晕／闪光／扰动尺寸被当成半径而放大两倍、颜色曲线与 GammaToLinear 顺序错误；Q 首尾光晕同步修正尺寸，保留上一版亮度适配。
- 质子炮折射改用真实 GPUParticleDistortion 法线、角度、单次覆盖率及 PostFX_Distortion 的 0.08 屏幕 UV 偏移，命中时刷新背景副本，保留原冲击波遮罩侵蚀。
- 六组 285 项检查通过，含 19 项独立公式／像素断言。原版完整 HDR 曝光、全场景深度与多特效统一扰动缓冲尚未复刻，画面待用户确认；逐项来源、修正和缺口见 [特效对照表](RA3_FX_AUDIT.md)。

## v0.5.0.7 · 2026-10-28

- 修复目标先被释放、弹丸后到达时，force_fire.gd 类型判断报 previously freed instance，导致范围伤害丢失或弹丸未正常销毁的问题。
- 同时保护普通单体弹与RA3幻影延迟命中；目标消失后范围弹仍结算原落点，单体弹不转打旁边单位，强制攻击友伤规则和重复爆炸保护不变。
- 新增立即释放/延后释放、双方阵营、双模式、发射者也死亡的实际弹丸回归；交接与修复前后证据见 VERIFICATION。

## v0.5.0.6 · 2026-10-28

- 修正未来坦克 Q 首尾光晕在普通 2D 加法混合中过曝的问题：按发射点分别限制叠加贡献，并做保持色相的 HDR→SDR 亮度压缩，避免末端形成遮住目标的大片白光。
- 保留原版光晕素材、发射节奏、尺寸和寿命；蓝色／英雄级颜色及残光渐隐仍在。主光束、技能范围、伤害与 15 秒冷却不变。此亮度映射是 Godot 显示适配，最终观感待用户确认。

## v0.5.0.5 · 2026-10-28

- 修正未来坦克 Q 释放后按钮不显示冷却：按钮和快捷键统一读取实际 15 秒冷却，施法结束及存读档后继续倒数。
- 按起义 XML 接入 Q 的 BATB 正播展开／倒播收起、瞄准姿态、取消时连续倒播，以及普通攻击的 0.1 秒 PER_TARGET 预攻击、ATKG、完整 ATKE/ATKF 和 2.5 秒 XMOVA 出厂动画。
- 补齐两侧 EXFutureTankCharge 的原始三部件网格、浮点透明度动画、4 秒正播／1 秒倒播和开火光源；Q 使用两个真实炮口、原版双纹理滚动交叉光束及首尾光晕，修正像素 UV 导致光束不显示的问题。
- 普攻球改用原始球体＋外层光晕及普通／英雄粒子，按原生延迟、扩张和消散播放，不再直接套用伤害范围缩放。资源 ID 按原引擎忽略大小写。画面、音效和动作衔接待实机确认，适配边界及验证记录见 [RA3 移植交接](RA3_PORTING.md)。

- 六组回归 574 项通过，含未来坦克表现专项 58 项；主工程新资源已导入，需重启游戏后实测。

## v0.5.0.4 · 2026-10-28

- 按官方起义 XML 修正先锋武器模式：移除未被原版状态调用的 DEPLOY 播放，切换 SkinGuns、SkinMachinegun、Cylinder01；补齐原始炮口网格、发光部件和开火光源，炮塔使用侧向自然角、转向限制及俯仰速度。
- 对撞炮补齐普通／英雄级原始弹体、命中碎光、核心、冲击波、闪光、扰动和爆炸音效；命中特效独立于弹体存活，按原粒子寿命与遮罩逐渐消退，动态扩大渲染窗口避免截边。
- 接回原始机炮曳光和双侧尾迹；技能切换不再误亮另一套炮口。表现按 RA3 30 帧粒子参数换算，伤害、射程、冷却和盘旋逻辑保持原值。完整 SAGE CPU 弹道、受损烟火和空中坠毁仍有适配缺口，实机观感待用户确认。
- 六组回归 1141 项通过，含新增炮艇表现专项 40 项；报告及图形阶段采样见 RA3_PORTING 的本版交接。

## v0.5.0.3 · 2026-10-28

- 修正先锋武装炮艇使用悬停逻辑：待机和攻击持续盘旋，按起义 CirclingRadius=290、CirclingSpeed=80% 使用 435 地图半径及 144/秒巡航；转场最高速度保持 180/秒。
- 移动指令转入目的地区域的等待圈；停止取消任务后在附近继续飞行，两种武器均可在盘旋时攻击。保存盘旋中心，读档不重新定位；地图边缘将等待圈中心内移以容纳航线。只影响 R3HARBINGER。
- 轨迹为基于原参数的连续转向适配，并非完整 GunshipJetAIStateMachine CPU 复刻；没有把源 CirclesForAttack=false 擅自改成 true。三组回归 888 项通过，飞行手感待用户确认。

## v0.5.0.2 · 2026-10-28

- 修正未来坦克选中/取消选中跳过原版过渡：按官方 AlliedFutureTank.xml 播放 BATA（展开）和 ABTA（收起），完成后进入 AIDA/BIDA；处理快速反复选择和移动打断，过渡只播一次。
- 官方《起义》美术包已下载核对；该包仅含弓箭少女、钢铁浪人、迫击炮摩托，不含未来坦克。未来坦克 14 段本机起义动画已齐，问题是调用链缺失。其余 XML 动画接入缺口记录在 RA3_PORTING。
- 扩展专项 63 项通过，包含实际骨骼位移和选中/取消过程的渲染像素；保存阶段图供对照，实机动画手感待用户确认。

## v0.5.0.1 · 2026-10-28

- 修正 RA3 单位两套 UI 图的用途：幻影坦克、未来坦克、先锋武装炮艇在生产列表及生产队列使用原版 Portrait；选中单位列表使用原版 Button。去掉幻影坦克共用组件中的硬编码覆盖，保留 RA2 原有图标。
- 同步资源生成器，防止重新提取后退回单图配置；三单位均使用线性缩小，避免小图锯齿。此次不改科技分组、生产条件及战斗数值，实机观感待确认。

## v0.5 · 2026-10-28

- 新特征：RA3 盟军许可独立于尤复建筑科技；选中基地购买 T2/T3，附近工厂获得许可。支持逐步付款、右键暂停/取消、存读档和基地车收起/展开。
- 新增未来坦克 X-1 与先锋武装炮艇，按用户确认要求最高许可＋现有作战实验室；RA3 幻影改走最高许可，不再额外要求实验室。
- 接入起义原版模型、骨骼片段、图标、89 段声音、炮口、弹体、碎块和三档晋升；未来坦克 Q 暴乱光束、先锋 Q 切换双对撞炮/机炮，使用原生秒制与独立弹匣。
- 保留跨代伤害适配；CPU 伤害球频率、飞行状态机、完整粒子/动画条件链尚有差异，详见 [移植步骤与边界](RA3_PORTING.md)。客观验证见 VERIFICATION；画面和实机手感待用户确认。

## v0.4 · 2026-10-28

- 新特征：补入民居驻军、工程师修桥、警犬接触扑杀，以及超时空传送敌军/步兵/危险落点、间谍重置雷达探索与超武充能。
- 闪电风暴改为云生成、延迟落雷、消散三个阶段，增加散云间距、雷达干扰和战场变暗；旧存档中已发射的风暴保持旧时序。
- 盟军 AI 增加飞机出击、海军目标选择、困难难度间谍渗透与直升机运送海豹突袭、伤员返厂和超武选点；仍经过真实科技、生产付款及可见目标检查。
- 新民居/桥梁/风暴/运输任务支持存读档。修复本轮暴露的寻路终点越界，并最小重命名共享 RA3 特效脚本的内置属性重名，消除编译错误。
- 原始规则与独立适配边界、操作入口及未完成部分见 [特殊机制交接](SPECIAL_MECHANICS.md)。桥梁画面仍为简化地面通道；表现与长局 AI 强度待验收。本轮未提交、推送或打包。

## v0.3.12 · 2026-10-27

- RA2与扩展模式统一为矿车停稳后约1秒整车交矿，替换原4秒分批/计时交矿；不足一车也等待完整1秒。矿价、容量、采矿速度和精炼器加成保持原值。
- 倒车仍限定于最后短距离，交矿后立即恢复前进离场；卸矿通道按前后两辆车的实际半径保留，车身清空后马上放行队首，避免只看单个泊位点而提前进站。
- 中断/矿场不可用时保留未交货物，恢复后重新入库；上一版仅卸矿时间不同的存档按精确指纹兼容，4秒计时按已完成比例缩短，已支付部分不回填、不重复到账。其它规则差异和损坏存档仍拒绝。
- 四车连续返场、1秒付款边界、精炼器/阵营资金隔离、卸矿与离场中存读档回归见VERIFICATION；实际手感仍待体验。未提交、推送或打包。

## v0.3.11.3 · 2026-10-27

- 修正 RA3 幻影坦克升级后军衔显示白色方块：持续保留三张原版军衔贴图，避免绘制结束后资源释放；未选中单位也能显示老兵、精英、英雄标志。
- 新增无选中 HUD 持有贴图的真实绘制检查，修正前 13 项失败，修正后通过；连同晋升、起义表现和 Q 隐形回归，共 216 项通过。实际游戏画面待用户确认。

## v0.3.11.2 · 2026-10-27

- 补上 Q 幻影场受保护友军的隐形外观：步兵、载具车体与炮塔、RA3 模型及伪装模型按 SDK 的透明度上下限和周期设置呈现明暗变化；选择圈和血条保持清晰。
- 离开范围、开火或受伤暴露、反隐侦测、关闭 Q、施法者死亡时恢复；读档重建表现缓存。保留原版不隐藏开场者自身、不隐藏飞行器的规则。
- 六组 576 项客观检查通过，包含真实模型像素与选择圈检查；周期内使用余弦插值适配，尚非原 CPU 曲线证明。实机表现待用户确认，见 [接入记录](RA3_UPRISING_EXTRACTION.md)。

## v0.3.11.1 · 2026-10-27

- 修正幻影场的渐隐覆盖：按起义FXLightning分别插值顶点颜色与边缘透明度，再逐像素相乘，恢复原始壳体上的渐变形状。
- 补偿Godot Compatibility颜色往返对暗部的压黑，渐隐尾部不再提前截断；保留原175单位技能半径、网格尺寸和开启/关闭动画。
- 新增原着色器公式与完整242三角形壳体的像素回归；旧实现17项中12项失败。客观验证记录见[起义接入文档](RA3_UPRISING_EXTRACTION.md)，实际画面待确认。

## v0.3.11 · 2026-10-27

- 加强盟军遭遇战 AI：先过滤真实工厂、科技与资金资格，再根据已看见敌军的空地类型、装甲和已有兵力选择补兵，减少随机抽到未解锁单位而空等。
- 留足队列已承诺资金；克制兵种仍走真实生产、扣费和出厂集结。各难度保留基础反步兵、反装甲和防空选项。
- 集结后出击，简单/普通/困难留下1/2/3名守军；基地附近发现敌军时预备队救援，已有进攻队继续任务。闲置幸存部队重新归队，矿车、基地车与弹药飞机不被闲置回收逻辑征用。
- 已发现的超武、工厂、矿场和矿车进入战略目标评分，残血与距离参与排序；不读取未侦察敌军位置，不提高敌军伤害、收入或视野。虫群原孵化与出击规则保留。
- 参考本机尤复 aimd.ini 的基地防卫队、兵种配比和条件队伍，以及 RA2YR_ReSource 的逆向类型声明；Godot 独立实现，非完整原版 AI 搬运。细节和验证见 [AI交接](SKIRMISH_AI.md)。

## v0.3.10.1 · 2026-10-27

- 按起义实际CPU程序校准幻影光束宽度：使用原版叉乘投影和25/5源宽度，去除猜测的0.5屏幕系数；保持炮口、命中点和死亡后光束。
- 恢复原版双贴图反向滚动、横向Clamp/纵向Wrap、RGBA乘法和线性过滤，去除额外边缘遮罩与smoothstep尾部；光束由亮部重叠减少自然变细、变暗。
- 原程序35组1120项数值核对、Godot六组463项检查通过。伤害、射程和攻击周期未改；实机观感待确认。详见[CPU核对记录](RA3_LASER_CPU.md)。

## v0.3.10 · 2026-10-27

- 新增RA3式治疗提示：单位实际回血时，血条右上方显示绿色“＋”，与攻击冷却圆圈错开，缩放时保持清晰。非选中单位也显示，最后一次回血后短暂淡出。
- 维修车、维修厂、治疗技能与自愈复用实际回血入口；满血、无效治疗和缺钱等待维修不误提示。迷雾隐藏、载具内乘员与死亡单位不显示。
- 仅增加瞬时表现状态，沿用原回血量、维修收费和存档格式。客观验证见VERIFICATION，实机表现待确认；未提交、推送或打包。

## v0.3.9.2 · 2026-10-27

- 校准盟军兵营、战车工厂、矿场及船坞的生产出口；车辆朝出口方向出厂，夜鹰对应顶舱，机场飞机直接进入本机场预留停机位。
- 按反馈增加受阻偏移：优先原出口，在出口前方及两侧160世界单位内由近到远寻找合法空位；检查单位间距、建筑阻挡、水陆和地图边界。附近全部堵住才等待，不重复扣费；机场停机位仍按本机场容量处理。
- 无集结点的新造单位短距离驶离出口；已有集结命令优先，地图生成不继承工厂命令。保留开局两辆矿车、矿场自动采矿和机场返航逻辑。
- 出兵专项及关联回归见 VERIFICATION；外观及连续出兵手感待实机确认，未提交、推送或打包。

## v0.3.9.1 · 2026-10-27

- 修正 RA3 幻影场材质：恢复起义原网格顶点遮罩；按原始 FXO 的边缘衰减、双扰动采样、实际 UV 计算与 ONE+ONE 叠加处理，移除错误的整罩平铺云纹。
- 普通形态伪装特效使用自身双 UV 材质和 SDK 粒子尺寸曲线；只在进入伪装时短暂播放，移动/开火揭露时结束，不再反复生成罩子。
- 按用户选定的 RA3 击杀节奏适配跨代伤害：保留尤复目标血量，以 SDK 同类目标基础血量及 PRISM 装甲倍率换算。基础兵营每炮100、灰熊125，分别5炮/3炮；普通步兵仍为1炮。保留晋升、防御和局外养成，尤复武器的取整规则不变。
- 八组2453项检查通过；材质外观仍待实机确认。共享工作区中的其它未提交功能不属于本次修复提交或验收范围。

## v0.3.9 · 2026-10-27

- 新增强制攻击：选中作战单位或防御建筑，Ctrl＋左键指定友军、敌军或固定地面坐标；释放 Ctrl 后继续执行，S 停止，移动命令替换原指令。Ctrl＋右键仍是攻击移动。
- 复用尤复攻击/禁止鼠标图标与现有转向、追击、射程、冷却、弹药和装甲伤害；防御建筑保留最小射程，部署步兵不会为超距强制攻击自动起身，非战斗单位不误触维修、渗透或伪装。
- 接入友军实际受击、地面弹着、战斗要塞乘员与飞机出击；友军击杀不授予经验。指令与在途弹药可存档和重开，保留规则数据相同的旧格式兼容。
- 更新攻击按钮提示。玩法专项和关联回归记录见 VERIFICATION；图标及操作手感仍待使用者实机确认。未提交、推送或打包。

## v0.3.8.2 · 2026-10-27

- 修正 RA3 幻影坦克的空间比例：与96像素/64单位模型投影统一为1.5，移速176→120，普通射程275→187.5，英雄射程412.5→281.25；幻影场385→262.5。SDK原始速度80、射程125/150、价格1600和建造15秒保留。
- 折射采用独立CannonNode射程：普通187.5、英雄225，从首次命中点计算，不再误用已加成主炮射程；本次没有增加爆炸溅射。
- 对照起义Laser.fxo将两层光束纹理由相加改为相乘，恢复流动细节；屏幕光束宽度减半，主光束最后0.3秒/折射最后0.1秒渐隐。粗细与透明度包络明确属于Godot表现适配，保留SDK1.5秒/0.5秒总寿命与0.1秒伤害延迟。
- 旧原生存档同步迁移，保留军衔、经验、血量、养成倍率及装填进度，重复读档不重复缩放。六组435项检查通过；外观和操作手感待使用者确认。

## v0.3.8.1 · 2026-10-27

- 将已提取的《起义》素材实际接入幻影坦克：原版场网格、101帧/30FPS透明度动画正播与倒播，移除统一缩放球体。原曲线前50帧渐显、后50帧保持；反向关闭保留原保持区间。
- 按真实FXLightning.fx材质绑定替换蓝色通用场效果，消费原云纹/扰动纹理、HDR与边缘参数；Godot着色器仍是适配，不宣称直接运行SAGE的FXO。
- 接入开火双层原音（第二层200–250ms延迟）、开关/循环声音及SDK音量/音调；声音随单位/对局清理，暂停冻结延迟触发，迷雾和载具收纳抑制声音。
- 替换当前语音为起义PCM，使用原版待机伪装树、技能/生产图标、头像与三个盟军军衔图标。地形类别映射仍待实现，当前默认使用SDK Misc/Grass树；未凭素材名启用未被SDK ShieldDraw引用的EXMIRAGEFIELDBUILDUP。
- 七组542项检查通过，真实OpenGL/WASAPI无脚本、渲染、音频退出错误；混编3辆带1600条履带痕迹移动中位帧耗时3.382ms。表现与听感仍待使用者确认。

## v0.3.8 · 2026-10-27

- 特殊机制先补闪电风暴：发射后的蓄势、落雷和结束由战场管理，天气控制器被毁或出售后仍继续；断电不取消已发射风暴，暂停和对局结束停止推进。
- 按本机尤复规则保留250帧蓄势、180帧持续、250伤害、10帧中心雷与5帧散射间隔，以15逻辑帧/秒换算。按时间点补算慢帧，避免漏雷；随机落点使用独立、可存档的随机状态。
- 支持来源建筑已消失时存读档，以及两个阵营风暴各自结束；旧版建筑内风暴状态迁移一次，不重复发射。存档格式版本不变，复用已有allied_state容器及弱引用/RNG编解码。
- 本批只完成风暴生命周期。超时空传送的敌方/步兵规则及危险落点、风暴云层延迟/分离/雷达干扰仍待补齐；不声称完整复刻原引擎。验证与边界见VERIFICATION、ALLIED_ABILITIES。

## v0.3.7.1 · 2026-10-27

- RA3 幻影坦克晋升从尤复两级倍率拆为 SDK 新兵／老兵／精英／英雄；修正提前换英雄武器和误用0.6倍冷却、1.2倍移速。普通级射击阶段1.5秒、装填0.1秒；英雄使用原120%射速属性，当前适配周期1.35秒。
- 保留 SDK 明确的主光束1.5秒／散射0.5秒寿命，不按攻击冷却硬截断；命中由即时改为 SDK 0.1秒延迟，待结算命中支持存档恢复且只伤害一次。
- 原移速80漏乘既定距离比例2.2，现为176世界单位/秒，与射程、幻影场共用同一空间比例；加速0.01秒，清雾半径按500×2.2。RA2单位及全局1倍速不变。
- 价格1600、生产15秒保留 SDK 原值，真实工厂验证费用及完成边界。晋升经验4800／8400／14400；老兵伤害125%、精英生命125%、英雄范围及视野125%，英雄自愈3点/0.5秒、启动等待1秒。
- 兼容旧存档中的尤复晋升缓存：保留原顶级军衔、养成倍率、血量比例和冷却进度，重读不会重复迁移。
- 新增本地 SDK 数值提取器、来源指纹和时序回归；完整数值对照与尚未实现的引擎行为见 RA3_MIRAGE_MODEL.md。表现待使用者确认；未推送、打包或归档。

## v0.3.7 · 2026-10-27

- 框选加入矿车低优先级：本次框内存在可选的己方非矿车单位时，排除矿车；只框到矿车时仍可正常选中。按现有is_harvester属性判断，不绑定某个矿车型号。
- Shift追加只判断本次框内候选，保留此前主动选中的矿车；点选、Shift点选和同类选择保持原入口。敌方、死亡/待删除和舱内单位不参与优先级判断。
- 规则参考尤复Phobos的LowSelectionPriority说明，Godot独立实现，不声称未修改的RA2原版就有同样行为。真实输入专项已接入；实际手感待玩家确认，未推送或打包。

## v0.3.6.1 · 2026-10-27

- 修复 RA3 幻影坦克一击击杀单位或建筑后，主光束下一帧立即消失的问题。已发出的光束保留被消灭目标的位置，按现有 1.5 秒寿命结束；存活端点继续独立跟随。
- 散射光束在主目标或次目标死亡后保留，仍按 0.5 秒结束；散射起点的迷雾判断改用实际命中点。未调整伤害、攻击间隔、材质或幻影场。
- 新增真实开火、死亡回收、散射、寿命和渲染像素回归。表现待使用者确认；未推送、打包或归档。

## v0.3.6 · 2026-10-27

- 建筑与人物接入 2×保色边缘增强：111 张有效 SHP 图集、11181 帧、118 张裁剪分页，覆盖身体、建筑叠层、受损、建造/出售和人物动作。保留原图、原始锚点、动作帧与时序；这是原图放大增强，不声称补出原图不存在的高清材质细节。
- 建筑放置预览、围墙、基地收起过渡共用细节绘制，避免只升级静态主体。共享页缓存限 64 MiB，实际绘制对象持有页引用，防止缓存淘汰造成黑块。
- 巨炮和爱国者按原 VXL 表面重烘，巨炮 8 档后坐 × 32 方位同步生成两倍密度图集；保留原模型坐标、炮口与后坐时间。
- 飞机和舰船沿用 v0.3.4 的体素表面细节图；海豚等现有 SHP 单位纳入本批增强。既有 GAGREEN 零尺寸占位不伪造为有效模型。
- 外观为 pending_user_visual_confirmation；本地更新，未推送、未制作新试玩包。

## v0.3.5.1 · 2026-10-27

- 修复 RA3 幻影与普通坦克混编移动时，积累的履带轨迹拖慢整幅画面的问题。最多1600个逐条绘制命令改为按两张原贴图批量实例绘制，新轨迹最多30Hz更新。
- 保留1600条上限、18秒寿命、末5秒淡出、方向、迷雾过滤和读档清理；屏幕外轨迹不提交绘制。未改骨骼动画、模型精度、移速或寻路。
- 同机三辆混编、1600条轨迹压力场景：移动帧耗时中位数17.604ms→3.990ms，P95 21.248ms→6.638ms；12辆混编中位数22.000ms→6.724ms。测试场景结果不代表所有战况的固定帧率，实际手感待使用者确认。

## v0.3.5 · 2026-10-27

- RA3 幻影坦克接入完整盟军社区素材包的 22 骨骼蒙皮、原版 IDLA/MOVA 待机/移动动画，炮口跟随 FX_WEAPON 骨骼；保留原整车朝向。
- 接入原版 50 段语音与 3 段棱镜开火声音，按 SDK 分配选中、移动、攻击、出厂、攻击移动、幻影场和受击回应；不启用 SDK 已注释的音频。
- 死亡使用原 COL 模型、烧毁贴图与 11 个骨骼碎块，加入散落、下沉、渐隐、迷雾隐藏、数量限制和读档清理。散落物理为 Godot 适配，不参与寻路或战斗。
- 修正 W3X 贴图 V 轴方向；新增可复跑导入器与出处哈希。本轮素材来自社区原版提取包，没有继续从试玩版提取。
- 场开关的 EXCloakingField 动画与共享声音仍缺素材，残骸运动不等同 SAGE 物理。实际画面与声音待使用者测试；未推送、打包或归档。

## v0.3.4 · 2026-10-27

- 现有 61 个 VXL 目录项改为独立体素表面烘焙，补上原先单点投影之间的空隙；保留 32 方位、原 VXL/HVA 姿态、独立炮塔及 FV 三种乘员炮塔。
- 接入本机原版 VOXELS.VPL 查色，生成原生覆盖图和两倍密度细节图集。游戏仍使用原生逻辑尺寸，细节图供车身/炮塔绘制，不把单位放大两倍。
- 表面采用深度遮挡与稳定的共面判定；阴影、点击遮罩、炮口共享逻辑坐标。原版低分辨率模型仍有细节上限，当前光照等级选择为 Godot 适配，不能称原引擎百分百复刻。
- 此批覆盖车辆、飞行器和舰船；建筑及步兵 SHP、防御建筑体素炮塔不在本批重烘范围。外观待使用者确认；本地更新，未推送、未打包。

## v0.3.3.2 · 2026-10-27

- RA3 幻影坦克 SDK 收尾：增加可复跑的 XML/素材审计工具，区分声音事件、实际音频、动画定义、模型文件和运行接入，不再把引用名当成可用素材。
- 重新生成并核对 SDK 视觉参数，检查现有图标/特效资源哈希和本地引用依赖；记录原版动画状态、语音覆盖、武器音效和残骸各模块时序。
- 修正交接开头的旧版本、独立炮塔和早期特效描述。本轮无新试玩版提取，不改移动、伤害、冷却、生产或存档规则；原生语音、骨骼动画和碎块残骸仍因 SDK 缺素材而未接入。
- 本轮是审计工具与交接纠错，RA3 幻影内容沿用 v0.3.3.1；具体当前检查及缺口见 [SDK 收尾](RA3_MIRAGE_MODEL.md)。视觉状态仍待玩家确认。

## v0.3.3.1 · 2026-10-27

- 按官方SDK恢复RA3幻影主光束1.5秒、散射0.5秒，宽度25/5；不再提前0.3秒截断，也不添加SDK未配置的整条光束渐退（FadeOutTime默认0）。光束随实际炮口与目标移动。
- 命中闪光、火焰、炮口闪光读取SDK的寿命、延迟与颜色衰减关键帧，平时伪装特效按20～30帧寿命和后半段Alpha 1→0播放。
- 平时伪装加入双向交叉渐变，己方车体目标透明度取SDK的0.5；模型切换0.7秒仅为Godot表现适配，SDK未公开该过渡时长。攻击、锁定、暴露和伤害规则不变，没有新增车体交战闪隐。


## v0.3.3 · 2026-10-27

- 生产卡片改为尤复式圆形扫进度：从头像十二点方向顺时针揭开，替换覆盖整张卡片的自下向上蓝色进度带；名称、费用、数量角标保持可读。
- 队列详情也使用圆形进度；建筑、防御和独立工厂读取各自真实队列，暂停、缺钱、等待和就绪有不同标识，无自行旋转的假进度。
- 进度采用阵营主题色：盟军蓝、苏联红、尤里紫，支持现有帝国/虫群扩展色；不跟随玩家自选队伍涂装。苏联/尤里显示配色为后续阵营预留，不代表其完整生产玩法已开放。
- 保留既有费用、建造时长、右键暂停/再次取消、退款与就绪页签闪烁。Godot 独立矢量绘制，保留现有 RA2 头像，未声称原版引擎或 CLOCK.SHP 逐像素复刻。
- 使用者画面确认仍为 `pending_user_visual_confirmation`；本地更新，未推送或打包。

## v0.3.2.1 · 2026-10-27

- 修正RA3幻影坦克错误的独立炮塔拆分：车身、四组履带共享整车朝向，瞄准不同方向不再导致履带与上半车身分离。
- 按原模型SKL骨骼及SDK的FX_Weapon挂点定位棱镜发射器，替换误用车头灯坐标的炮口；3D与32方位备用图集同步。
- 原模型为TruckDraw + 固定WeaponSlotHardpoint，去掉人为添加的独立炮塔旋转等待。伤害、射程和冷却不变。

## 版本规则

按用户 2026-10-26 确认的格式，每次交付同时给出版本号和更新内容：

| 更新类型 | 显示格式 | 从 v0.1 开始的示例 |
| --- | --- | --- |
| 新特征（新增独立功能或系统） | X.X | v0.2 |
| 新需求（已有功能的补充或调整） | X.X.X | v0.1.1 |
| Bug 修复 | X.X.X.X | v0.1.0.1 |

每个修复版本都在 `docs/fixes/v<版本号>/README.md` 单独记录修了什么、影响哪些操作，以及已验证和待确认的内容。交付时同步更新本日志和[修复版本索引](fixes/README.md)。

对应位递增，上一级递增时后续位归零；修复序号继续为 .2、.3，不重复使用 .1。省略位按零计算，例如 v0.1.1 的下一次修复为 v0.1.1.1。第一位不自动递增，留给明确的大版本升级。

一次交付只递增一次；同批包含多种变更时按新特征、新需求、Bug 修复的最高级别编号，并分别列明内容。仅核对或解释、没有改动时沿用当前版本。更新记录区分实际修改、验证结果和待实机确认事项；本地更新不代表已推送或打包。

## v0.3.2 · 2026-10-27

- RA3 幻影坦克生产按钮、选中头像及幻影场开/关技能图标换为官方试玩版原图；图标随技能状态切换，修正开关技能错误显示“无冷却”的提示并保留2秒倒计时。
- 棱镜主炮与散射改用原版 FXAlliedPrismBeam 双层滚动贴图，精英使用 Veteran 层；炮口和命中使用原版闪光、火焰贴图，去掉通用激光与重复RA2炮口表现。伤害、攻击节奏不变。
- 幻影场使用原版 EXCloakingField 三维罩体及云纹/扰动贴图，支持展开、持续流动、关闭收拢；伪装切换使用原版 FXMIRAGEDISGUISE 网格。原生资源以 Godot 着色器播放，不宣称复制 SAGE 渲染器。
- RA3 幻影、灰熊、坦克杀手、光棱、RA2幻影和战斗要塞增加地面双履带印；随真实位移和转向生成，18秒淡出、上限1600段。悬浮/飞行/隐藏单位不生成，不跨传送拉长线；加载旧世界时清理表现轨迹。
- 用户要求这批完成后先试玩，暂不删除工作树、不归档会话；交接 memory 随验证更新。实际视觉仍待使用者确认。

## v0.3.2 · 2026-10-27

- 主菜单及战斗设置增加“模型边缘柔化”，默认开启；只切换单位、建筑的纹理采样，按钮、文字与独立 HUD 不做全屏模糊。
- 开关立即作用于当前模型，新生产对象继承；选择记入本地设置，旧存档缺字段时默认开启，可随时关闭回原像素风格。
- 保留原始图集、32 方位、模型比例、点击判定和队色／超时空／C4 材质。此为现有低分辨率素材的平滑显示，不是新增高清几何或细节；大幅放大仍可能显软。
- 实机外观待使用者确认，状态 `pending_user_visual_confirmation`；本地更新，未推送或打包。

## v0.3.1 · 2026-10-27

- 建筑维修接入本机尤复 WRENCH.SHP 七帧扳手动画，替换单纯“维修中”文字。
- 正常维修循环播放；资金不足时停住并显示等待资金，恢复收费维修后继续；取消、修满、施工、冻结或建筑销毁后隐藏。
- 标识位于血条上方，保持原版尺寸和帧间偏移，不受建筑队色影响；随建筑可见性隐藏，游戏暂停时停止推进。
- 仅接入维修表现，收费与回血规则保持。使用者实机观感仍待确认。

## v0.3 · 2026-10-27

- 新增首个 RA3 实时 3D 单位：扩展模式战车工厂与作战实验室解锁幻影坦克（RA3），1600资金、正常倍速15秒；原 RA2 幻影坦克和对照模式保持。
- 使用原版几何、漫反射/法线/表面贴图，连续车体与炮塔转向、履带运动和清晰模型头像；不再把低分辨率方向帧作为正常游戏模型。
- 接入棱镜主炮、一级散射、精英武器、静止伪装和 Q 幻影场；支持生产、技能冷却、反隐、重叠区域及存读档。
- 模型炮口、透明区域点击与框选中心和实时画面一致。材质与效果仍为 Godot 适配，原生骨架动画、精英第二级散射尚未移植；详见 RA3_MIRAGE_MODEL.md。
- 已检查实际3D画面；使用者实机视觉体验仍待确认。本地更新，未推送或打包。

## v0.2.10 · 2026-10-27

- 为有运输容量的己方单位增加头顶载员格，当前覆盖战斗要塞、多功能步兵车、夜鹰运输直升机和登陆艇。
- 选中或悬停时在血条下方显示空位和已载位置；使用本机尤复 PIPS2 原版小格与乘员 Pip 颜色，车辆按 Size 占多个格。
- 上下车直接读取真实乘员列表；空中运输标识跟随高度，敌方、隐藏和已摧毁单位不泄漏载员信息。
- 载员与弹药两套渲染回归278项通过；使用者实机显示确认 pending_user_visual_confirmation。

## v0.2.9.2 · 2026-10-27

- 间谍右键或显式攻击敌方步兵改为伪装，换成目标步兵模型；目标不掉血，间谍不再追着目标执行无效攻击。
- 鼠标与技能共用伪装资格判断；死亡、友军、载具、上车目标和不可见目标不能伪装，眩晕间谍不能下令。
- 混编中间谍伪装、其他单位继续攻击；右键建筑保持渗透。现有警犬识破和存档恢复保持。
- 三套308项回归通过，已查看实际渲染；用户实机外观体验 pending_user_visual_confirmation。

## v0.2.9.1 · 2026-10-27

- 修复地面单位规划路径穿过己方卧倒/部署步兵的问题；按移动车辆和步兵的碰撞半径绕行，战斗要塞不再依靠碰撞挤过阵列。
- 步兵卧倒或起身立即使现有路径失效，移动中的车辆下次转向时重算；保留部署姿态、友军碰撞和原移动速度。
- 临时占位只作用于本次路径请求，不写入地形、建筑导航或公共流场缓存。空军、海军及敌军碾压规则保持原有逻辑。
- 自动回归和环境证据见 VERIFICATION.md；实际拥挤场景手感仍待使用者确认。

## v0.2.9 · 2026-10-27

- 补齐盟军作战实验室渗透：右键/Q 可进入，窃取盟军科技后在己方兵营解锁超时空突击队；收益按局、按阵营保存，摧毁目标实验室不撤销科技。
- 生产按钮、说明、玩家/AI 队列使用同一科技判定；盟军实验室不会误解锁需要尤里科技的心灵突击队。
- 矿场窃款改为双方余额同时提交，通知前结束间谍动作，避免回调重复结算；新增窃款/损失金额提示和 SpyTransfer 前后余额记录。
- 用户报告“自己渗透却立即损失一半”在原实现的双向实测中未复现，不将资金方向错误标为已确认或已修复；新增记录用于复核实际触发方。四套回归1796项通过，表现待使用者确认。

## v0.2.8 · 2026-10-27

- 接入尤复原版 FIRE01/02/03 建筑受损火焰，按 artmd.ini 的 DamageFireOffset 定位；半血起火，四分之一血量增加至全部配置火点。密度为本作独立表现规则。
- 修好熄灭，建造中和超时空冻结时隐藏；继承建筑迷雾可见性，出售/摧毁随建筑清理。不追加燃烧伤害，不变更存档格式。
- 原版动画、调色板与规则保留来源哈希；实际观感待使用者确认。

## v0.2.7 · 2026-10-27

- 维修按钮和单位命令栏使用本机尤复安装所带原版盟军侧栏 REPAIR.SHP 扳手图标，保留 K 快捷键、提示和点击逻辑。
- 资源记录来源、帧号、裁剪与 SHA256；实际显示待使用者确认。

## v0.2.6.2 · 2026-10-27

- 修复海豹部队/谭雅对部分建筑无法进入放置C4：寻路只到附近可行走格时，最后一段改用真实物理移动进入入口；走过格子终点后不再反复折返。
- 保持进入建筑占地后装药、退出、建筑红闪与1.8秒规则引信。未改C4伤害/价格/存档字段，停止/拆弹和碰撞恢复保留。
- 6类建筑×8方向×2单位×2模式的192次接近全部通过，共768项进入/退出断言；加上红闪拆弹存档、武器和自动防卫回归，合计4套1054项。正式PrepareOnly Ready，实际画面体验pending_user_visual_confirmation。未推送/打包。

## v0.2.6.1 · 2026-10-27

- 修复警戒G按钮看似开关、实际只能开启的问题：再点一次或再按G关闭警戒，恢复自动防卫；混合多选统一开启，全体开启时统一关闭。
- 按钮高亮和提示反映实际已开启/已关闭/部分开启状态，无有效选择时不可操作。警戒关闭不改变大兵卧倒或重装大兵部署，起身仍用E。
- 3套682项断言通过，含真实鼠标/G/S输入、单选、多选、部署保留和原索敌/存读档回归；正式PrepareOnly Ready。视觉手感pending_user_visual_confirmation，未推送/打包。

## v0.2.6 · 2026-10-27

- 按用户新要求，×1战场恢复15逻辑帧基准：移动、攻击、弹道和战场计时为上一版30逻辑帧节奏的一半；画面渲染帧率不锁15。
- 建造继续独立调速，23个盟军同类项目参考本机官方RA3 SDK的BuildTime；不缩短比参考值更长的既有工期。美国大兵/重装大兵5秒、电厂/兵营10秒、灰熊约11秒、矿车20秒、矿场/战车工厂21秒、作战实验室30秒（×1、单厂、正常供电、无养成）。其余项目从原60帧等效生产降到30帧等效。
- 同步真实生产、矿场技能、双方建筑队列、在场施工及HUD剩余时间。原价格、伤害、存档进度、已支付金额与缺电/多厂/养成规则保留。
- 6套922项断言通过，包含真实秒表、23项参考消费、经济、存读档、镜头和自动防卫；正式PrepareOnly Ready。三套测试退出仍有资源释放告警，见VERIFICATION.md；实际节奏pending_user_visual_confirmation。未推送/打包。

## v0.2.5 · 2026-10-27

- 己方单位默认“自动防卫”：主动攻击武器射程内的敌军单位，敌军站着不动也可被选中；不追击、不默认拆建筑。美国大兵、重装大兵部署后同样生效。
- 手动攻击建筑、攻击移动、受击还击与G警戒保留，己方防御塔仍正常开火。飞机补满弹后不会因此自行出击；战斗要塞乘员继承载具姿态。
- S停止恢复自动防卫；旧存档保留已经保存的仅反击/停火等姿态，可选中后按S切回。姿态按钮循环自动防卫→自由开火→仅反击→停火。
- 6套1096项断言通过，正式PrepareOnly Ready；两套测试退出时仍有资源释放告警，见VERIFICATION.md。实际操作pending_user_visual_confirmation，未推送/打包。原版参考边界与交接见AUTO_DEFENSE.md。

## v0.2.4.2 · 2026-10-27

- 按用户反馈拆开生产与战斗时钟：×1采用尤复战役GS4的30逻辑帧时间基准，移动、转向、普通攻击、弹道和战场计时不再随快速建造一起按60帧推进。渲染帧率不锁30。
- 建造、造兵、矿场制造矿车独立保留60逻辑帧等效速度，基础电厂约8.4秒、美国大兵约2.1秒；缺电、多厂、养成与扣费仍共同参与真实进度和HUD预计时间。
- 普通美国大兵开火间隔实测约0.66秒，灰熊约2.02秒；六类代表单位巡航位移按战役时钟推进，约为v0.2.4.1的一半。单位伤害、HP、ROF原始值和旧存档计时单位未改。
- 5套612项验证通过，含真实秒表、生产扣费、移动/开火、胜负结果、存读档、经济与镜头操作；正式启动准备Ready。实际手感仍pending_user_visual_confirmation，未推送/打包。时间换算与剩余适配边界见BATTLE_TIMING.md。

## v0.2.4.1 · 2026-10-27

- 修复盟军警犬排序：旧运行 ID `DOG` 仅在盟军身份下使用原版 `ADOG` 的排序位置，现位于重装大兵之后、工程师之前。不改存档 ID、模型、费用或生产权限。
- 检查六个生产页签的实际卡片顺序、归类、重复和遗漏；RA2/扩展模式、五个盟军国家共 1240 项断言通过。当前合计48张卡，秘密科技保持锁定说明，场景船、生成物和已移除沙袋不进入目录。
- 苏联开发启动资源/规则清点：42个常规生产项、8个展开/支援/秘密科技参考项，50个主模型候选与42个普通建造图标均在本机尤复资源中找到。仅完成清点，尚未注册为可玩阵营；详见 YR_SOVIET.md。
- 正式入口准备检查通过；页签画面已查看，使用体验仍 pending_user_visual_confirmation。未推送、未重新打包。尤复式圆形生产进度仍待处理。

## v0.2.4 · 2026-10-27

- ×1正常玩法采用60逻辑帧节奏：原15帧规则时间以4倍推进，×2/×3在新正常速度上计算。渲染帧率不锁定为60，不重写价格、伤害或存档中的计时单位。
- 建造卡片、悬停预计耗时、剩余生产时间、矿场造矿车、技能/增益和波次倒计时按当前倍速显示现实秒数；卡片随缺电、多厂与单位生产加成更新。
- 镜头滚动、鼠标长按和HUD更新使用现实时间；退出战斗、结算、读档切换恢复正确时钟，音频不变调。
- 电厂基础8.4秒、战车工厂21秒、美国大兵2.1秒；动员兵100资金规则参考约1.05秒，不表示本轮新增了苏军生产。
- 4套416项验证通过，含真实秒表、实际生产/扣费、运行中移动与攻击、胜负结算、存读档和输入回归；正式PrepareOnly Ready。实际节奏与显示体验pending_user_visual_confirmation。未推送或更新试玩包。
- 后续待办：尤复式圆形生产进度及阵营配色，本轮按要求暂不实施。

## v0.2.3 · 2026-10-27

- 中键单击恢复开局默认地图缩放；尽量保持当前可操作区域的观察中心与视角方向。中键拖拽仍平移地图，拖拽松开不会复位。
- 不改变选中单位、单位命令或建筑放置；HUD/小地图拥有自己的输入，暂停或失焦后的旧松开事件不触发复位。
- 镜头输入174项回归通过，正式PrepareOnly Ready。实际操作手感pending_user_visual_confirmation；未推送或更新试玩包。

## v0.2.2.1 · 2026-10-27

- 修正扩展模式初始基地范围仍过小：建造场提供8格（320世界单位）的地基间距范围，普通建筑继续原邻接规则，防御/围墙/船坞等不提供扩展来源。此为用户定制范围，RA2对照模式保留原版Adjacent。
- 选基地蓝线、拿起建筑蓝线、绿色新增范围及实际放置共用来源规则；地图、视野、水陆、占用仍限制放置，己方/敌方规则对称。
- 244项范围与99项基地恢复检查通过，正式PrepareOnly Ready；观感pending_user_visual_confirmation。本地未推送/打包，之前朋友包未更新。

## v0.2.2 · 2026-10-27

- 大厅自动记住规则模式、开局方式、胜负规则、战争迷雾、地图、资金、敌方、难度、玩家阵营；每次选择立即保存，返回大厅及重启游戏均恢复。
- 保存采用独立玩家设置文件，保留现有模式限制；无效旧值逐项回退，写入失败保留上次文件并显示提示。
- 48项主进程断言及2项真实冷启动断言通过，正式入口 PrepareOnly Ready；界面使用体验 pending_user_visual_confirmation。本次本地更新未推送，先前 v0.2.1 试玩包不包含本功能。

## v0.2.1 · 2026-10-27

- 飞机右键己方机场可指定返航，满弹也能落地；显示进入/满泊位指针，多选逐架预留独立泊位，拒绝时保留原指令。
- 场上、头像及选中详情的军衔改用尤复 PIPS.SHP 原始图标：老兵单箭头、精英三箭头，保留经验与晋级机制。
- 4套460项回归通过；实际操作和画面 pending_user_visual_confirmation，重启加载。未推送或打包。

## v0.2 · 2026-10-27

- 本地尤复基础数值统一：生命、装甲、价格、建造时间及类型倍率；扩展模式仍应用明确养成加成。
- 建造范围消费原版 Adjacent / BaseNormal，防御与围墙等不再扩展；选基地显示电厂占地参考范围。
- 围墙就绪后显示自动补齐的整段预览、段数和额外费用，预览与执行共用计划。
- 局外科技增加建筑预约 II / III：各类别容量 1 → 9 → 18 → 27，包含已就绪项目，保留已有解锁。
- 建造列表按尤复常用生产与科技顺序整理；己方单位默认原地还击，G 警戒主动攻击射程内敌人，S 恢复默认，警戒按钮使用尤复原图标。

9 套回归共 4213 项断言通过。数值规则更新后请开新局；既有兼容检查会拒绝不匹配规则的旧战斗存档，局外科技保留。表现验收 pending_user_visual_confirmation；详细验证见 VERIFICATION.md。

## v0.1.3 · 2026-10-27

基地车展开与收起的动画、位置衔接：

- 收起复用原版建造场 GACNSTMK 序列倒放，结束后恢复基地车外观；沿用原版 BuildupTime 速度。
- 展开从基地车实际位置衔接，平滑对齐合法网格地基；碰撞和放置检查保留原规则。
- 收起期间暂缓移动和再次展开，收到的移动命令在收起后执行；暂停和存读档保留动画进度。
- 转换继续保留生命比例、已付建造队列和选择，不产生退款或击杀。

验证见 [验证记录](VERIFICATION.md)。实际动画观感为 `pending_user_visual_confirmation`，重启加载。

## v0.1.2 · 2026-10-26

围墙自动多选（选择功能补充）：

- 点击一段己方已完成围墙，选中与它上下左右连通的同种围墙，整片显示选中角标；支持转角、分支和闭环。
- 断口、斜角、敌方、不同种围墙和未完成墙段不串选。选择按点击时的连通片确定，后续新建墙段需重新点击选取。
- 面板显示所选段数，血量仍对应当前段；新增“出售所选围墙”按钮逐段退款。出售鼠标模式仍只出售所点击的一段。
- 编队保存/召回整组选墙；清除选择、切换单位、成员被摧毁或出售时同步清理选中状态。

验证见 [验证记录](VERIFICATION.md)。实际选择和面板观感为 `pending_user_visual_confirmation`，重启游戏加载。

## v0.1.1.1 · 2026-10-26

修复载具周围出现半透明黑色矩形：合成阴影从共享缓存淘汰后，静止单位的绘制命令仍引用已释放贴图。单位现在持有当前阴影贴图，直到下一次绘制替换或单位释放；保留原有透明轮廓、车体/炮塔阴影合并与缓存容量限制。

增加真实渲染下清空缓存前后的逐像素比较，覆盖机器人坦克、灰熊、多功能步兵车、光棱和幻影。修前两模式共 10 个场景复现黑块；结果见 [验证记录](VERIFICATION.md)。实际画面仍为 `pending_user_visual_confirmation`，重启加载修复。

## v0.1.1 · 2026-10-26

建造扩展范围预览（已有功能补充）：

- 拿起建筑选择位置时，青色显示当前范围，绿色显示落成后新增的范围，随吸附后的放置位置更新。
- 按当前所选建筑的实际占地和邻接距离预估；船坞使用现有海军邻接规则。区域仍需满足空地、水陆和视野要求。
- 非法位置不显示绿色扩展区；取消放置、切回基地选择或结束对局时清除预测，不提前授予建造范围。

验证与截图记录见 [验证记录](VERIFICATION.md)。实际画面保留 `pending_user_visual_confirmation`，重启游戏加载。

## v0.1 · 2026-10-26

建立当前开发工程的版本基线，从本次开始编号，不为此前未编号的更新补造历史版本。

本次内容：

- 增加游戏项目版本号及统一更新日志。
- 登记新特征、新需求、Bug 修复的递增规则。
- README 增加当前版本及更新日志入口。

基线包含的近期改动（这些是此前完成的工作，不是本次新增）：

- 选中己方基地显示青色建造范围，放置建筑时按实际占地调整。
- 修正间谍接近建筑后停住的问题，并增加进入目标的鼠标提示。
- 修正战车工厂正常旗帜混入受损动画帧的问题。
- 小地图与主画面使用一致投影，内部视野框保持水平矩形。
- 飞机按空指部四块停机坪落位，并处理返航被地面停机阻挡的问题。

验证：本次只修改版本元数据与文档；近期功能的测试证据见 [验证记录](VERIFICATION.md)，不将旧测试算作本次重新执行。上述画面与操作表现仍保留各自的 `pending_user_visual_confirmation` 状态。
