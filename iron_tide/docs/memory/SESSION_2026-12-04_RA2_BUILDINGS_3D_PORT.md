# RA3 三维战场 RA2 盟苏 35 座核心建筑全实时 3D 化移植交接记录（2026-12-04）

## 1. 交付范围与版本
- **交付版本**：`v1.00.36.00`（在 `v1.00.33.00` 全 35 座原生精雕版基础上，已升级接入用户下载的 24 座纯正原版 RA2 `.3mf` 高精模型 + 重构三段式金属/镜面球反光着色器）
- **3MF 减面着色管线**：`ra2pipe/import_3mf_packs.py`（读取 `C:\Users\admin\Downloads\3mf` 下盟军/苏军 3MF 合集，将 10 万–38 万面模型体素聚类减面至 7.7k–14.4k 面，逐座做专属 PBR 涂装、折角磨损高光、8 色实时阵营色、自动焦黑余烬战损版与东南 SE 朝向校准；保留 11 座需要 360° 追踪旋转炮塔/3D 磁暴电弧/动员兵雕像/下凹干船坞水池的精雕版；下载目录中 `尤里.3mf` 另含 4 座完整尤里建筑待续作）。
- **适用地图**：仅在 RA3 三维战场（`Ra3World3DStage`，地图 ID 以 `ra3_` 开头）启用；RA2 二维等距地图完全维持原版像素 SHP 与原绘制路径，零改动。
- **合规边界**：
  - 全部 35 座建筑（70 套完好态 + 真实几何残血战损态）均采用 100% 原创参数化 PBR 建模（`ra2pipe/`）+ 6 张自研高清军事贴纸 + 已授权正版 RA3 火焰/烟雾/电火花粒子贴图；
  - 严禁使用 RA3 或 C&C4 建筑模型顶替 RA2 建筑，严禁提取未经授权的第三方闭源粉丝 Mod；
  - 额外提供双轨外部纯 RA2 模型免改代码接管机制：
    1. 运行时免费 CC-BY `.glb` 自动优先加载（`assets/ra3/ra2_buildings_glb/registry.json`）；
    2. 3D 打印免费 `.stl` / `.3mf`（如 MakerWorld / Thingiverse / Printables）一键自动归一化、智能分色（含实时动态阵营色）并保留贴纸/动效/火焰点的离线导入脚本（`ra2pipe/import_stl_to_ra2_building.mjs`）。

## 2. 全量 35 座覆盖清单（70 套完好/战损）
| 批次 | 源文件 | 覆盖建筑 ID（均含 `*_DAMAGED` 几何战损版） |
|---|---|---|
| Batch 1 开局基建（6 座） | `ra2pipe/ra2_buildings_pbr.mjs` | `GACNST`、`NACNST`、`GAPOWR`、`NAPOWR`、`GAPILE`、`NAHAND` |
| Batch 2 核心防御（6 座） | `ra2pipe/ra2_defenses_pbr.mjs` | `ATESLA`、`TESLA`、`GAPILL`、`NASAM`、`NALASR`、`NAFLAK` |
| Batch 3 经济军工海军（8 座，二次精雕重制） | `ra2pipe/ra2_economy_pbr.mjs` | `GAREFN`、`NAREFN`、`GAWEAP`、`NAWEAP`、`GAAIRC`、`NARADR`、`GAYARD`、`NAYARD` |
| Batch 4&5 高科维修巨炮超武（15 座，二次精雕重制） | `ra2pipe/ra2_tech_super_pbr.mjs` | `GADEPT`、`NADEPT`、`GATECH`、`NATECH`、`GAGAP`、`GASPYSAT`、`NACLON`、`NAPSIS`、`NANRCT`、`GAOREP`、`GTGCAN`、`GACSPH`、`GAWEAT`、`NAIRON`、`NAMISL` |

## 3. 核心架构与改动入口
- **建模与导出管线**（`c:\Users\admin\IronTide\ra2pipe\`）：
  - `ra2_buildings_hd_kit.mjs`：军工建筑高清零件库（含中空双曲线冷却塔 `addHollowCoolingTower`、真实凹面带放射背肋抛物线雷达锅 `addParabolicDish`、开放式钢桁架 `addSteelTrussSpan`、经纬肋骨穹顶 `addRibbedDome`、凹槽旋转风扇冷却塔 `addCoolingDrumWithFan`、带法兰管路/手轮阀门/防坠爬梯/百叶窗/控制箱/液压缸/齿轮环/爆坑残骸）。
  - `export_ra2_buildings_3d.mjs`：导出全部 70 套二进制 PBR 网格与 `building.json`（含 `yaw_offset_deg`、`muzzle_local`、`muzzle_part`、`tesla_arcs`、`decals`、`neons`、`fire_sites`）至 `iron_tide/assets/ra3/ra2_buildings/`，并为全部 35 座配置高清军事贴纸。
  - `import_stl_to_ra2_building.mjs`：支持把下载自 MakerWorld/Thingiverse 的 `.3mf`/`.stl` 放入 `iron_tide/assets/ra3/ra2_buildings_stl/<ID>.3mf` 后一键自动归一化对齐东南 SE 并智能填充 PBR 材质与实时阵营色。
- **Godot 着色器与运行时渲染**（`c:\Users\admin\IronTide\iron_tide\`）：
  - `shaders/ra2_building_3d.gdshader`：对齐原生 RA3 建筑背光天光补光（`hemi_shadow` + `back_fill`）与软自阴影下限（`0.30`），收敛 `armor_tex`/`panel_map` 对比度消除背光发黑与钢柱花斑；支持 8 色/自定义 `house_color` 实时重着色、战损焦黑与建造扫描。
  - `scripts/buildings/ra2_building_3d_stage.gd`：负责 `.bin` 与外部 `.glb` 优先加载、高清贴纸渲染（支持挂在可动炮塔同步旋转）、10 类实时部件动画（含炮塔 360° 追踪、后坐与开火火光）、`TESLA` 3D 实时高频锯齿电弧（`ImmediateMesh`）+ `FXLightningHitMJ01.png` 5×3 电火花粒子、≤50% 自动切换真实几何战损并无缝继承炮塔朝向、3D 火焰黑烟粒子（`FXFire02.png`/`FXFactorySmoke01.png`/`FXFireBurstGlow01.png`），以及 `muzzle_world_pos()` / `muzzle_world_pose()`。
  - `scripts/world/ra3_world_3d_stage.gd`：`_sync_ra2_building_ra3_map` 与 `actor_muzzle_pose_3d` 优先返回 3D 炮口位姿，使 `ATESLA` 激光与防御开火精准锁死 3D 塔顶/炮口。
  - `scripts/world/ra3_stage_feedback.gd`：`coil_screen_point` 优先投影 `TESLA` 3D 放电球心，使 `Effects.ElectricBolt` 攻击闪电与充电电弧从 3D 球心射出。
  - `scripts/world/ra3_stage_2d_fx.gd`：`_draw_building_fire` 跳过已启用 `ra2_3d` 的建筑。
  - `scripts/buildings/building.gd` & `scripts/buildings/production_exit.gd`：仅在 `ra3_*` 地图中对 `GAPILE`/`NAPOWR` 同步旋转 3×2 `_fp_poly`（`(x, y) -> (y, -x)`）并放开 `GAPILE` 旧 SW 出兵口，实现 3×2 选框/碰撞/出兵口/3D 底盘四位一体朝东南 SE。

## 4. 验证方法与实测证据
1. **资产导出**：`node ..\ra2pipe\export_ra2_buildings_3d.mjs` → 70/70 零报错。
2. **无头引擎检查与分流回归**：
   - Godot `--headless --import --quit` 零报错；
   - `tests/map_render_split_regression.tscn` 退出码 `0`（RA2 二维等距地图零变动）。
3. **私有隔离桌面真实 GPU 实机验收（均零 ERROR 且目检通过）**：
   - `tests/ra2_se_tesla_colors_gpu.tscn`：`SE_TESLA_CHECK ok=true`（Batch 1 六座东南朝向、6 色动态阵营色、背光通透明暗修复、高清贴纸、`TESLA` 3D 锯齿电弧+`ElectricBolt` 闪电攻击与 `ATESLA` 3D 激光）。
   - `tests/ra2_batch2_defenses_live_gpu.tscn`：`BATCH2_LIVE_RESULT true`（Batch 2 六座防御 360° 追踪、开火火光、贴纸、≤50% 切换真实几何战损含磁暴 24° 歪倒+3D 着火黑烟）。
   - `tests/ra2_all35_live_gpu.tscn`：`ALL35_RESULT true`（二次精雕重制后的 Batch 3 经济/军工/海军 8 座 + Batch 4&5 高科/维修/巨炮/超武 15 座全实机落地、法国巨炮追踪与红血切战损验证通过）。

## 5. 待续作与边界记录
- **尤里阵营建筑（`YA*`）**：本轮聚焦盟军 + 苏军全 35 座，尤里阵营建筑在 RA3 3D 舞台仍保持原 2D 广告牌，待下一阶段按同一管线补齐。
- **`NAYARD` 水池小修正**：目检二次重制图时发现 `NAYARD` 外壳红色水线条误覆盖中央深蓝港池，已收窄至外侧 U 型浮箱并重新导出 70 套；修正后的单张 GPU 重拍与完整长局混战体感留待实玩确认。
- **MakerWorld / Thingiverse 站点**：因目标站点启用了 Cloudflare 人机验证，自动化代理不绕过验证码；若用户手动下载了任意免费 `.3mf`/`.stl` 模型，直接放入 `iron_tide/assets/ra3/ra2_buildings_stl/<ID>.3mf` 并执行 `node ../ra2pipe/import_stl_to_ra2_building.mjs` 即可一键自动填色接管。

## 6. Tripo 多视图高精 PBR 法国巨炮（`GTGCAN`）三件套接入（`v1.00.42.00`）
- **输入来源**：基于 AI 生成的正交四视图（前/左侧/右侧/后）在 Tripo 生成的 `C:\Users\admin\Downloads\3mf\蓝色炮塔3d模型.zip`（19,562 三角面 `.obj` + 2K `basecolor`/`normal`/`roughness`/`metallic`）。
- **拆分与材质管线**（`ra2pipe/import_tripo_gtgcan.py`）：
  - **动态阵营色贴图**：从 `basecolor.jpg` 精确提取蓝漆装甲区域写入 `albedo_team.png` 的 Alpha 通道（`team_mask` 覆盖率 19.9%），并将对应 RGB 转为保明度中性灰，同时输出 `1024×1024` `normal.png` 与 `orm.png`（`R=AO, G=Roughness, B=Metallic`）；
  - **三件套精确平面切分**：以炮塔圆环中心（`X=-0.123, Z=0`）归零缩放（`XZ×92, Y×99.36`），在 `Y=0.124` 水平切离固定底座（`body.bin`，9,221 面）与旋转炮塔（`turret_gcannon.bin`，9,811 面），再在 `X=0.056` 切离独立后坐炮管（`barrel_gcannon.bin`，1,320 面）并补建暗钢伸缩炮筒内套与圆环封底，确保 12.5 单位直线后坐时炮盾衔接处零穿帮；同步生成炮管微垂焦黑战损版 `gtgcan_damaged/`。
- **引擎侧改动**：
  - `iron_tide/shaders/ra2_building_3d.gdshader`：新增 `has_pbr_maps` 可选贴图 PBR 分支（屏幕空间 `dFdx/dFdy` 切线法线映射、`albedo_team.a` 实时动态阵营染色、复用全部舞台光照/阴影/三段式金属环境反射/建造扫描/战损烟熏与状态叠加），默认 `false` 不影响其余 34 座既有建筑；
  - `iron_tide/scripts/buildings/ra2_building_3d_stage.gd`：新增 `pbr_*_tex` 自动加载、部件父子层级 `parent` 挂接、`barrel_recoil` 独立直线后坐动画与 `part_pivots` 嵌套部件炮口追踪。
- **实测验证**：
  - 无头 `--headless --import --quit` 零报错；`tests/map_render_split_regression.tscn` **293/293** 退出码 `0`；
  - 隔离隐藏桌面真实 GPU 实机验收 `tests/ra2_gtgcan_tripo_gpu.tscn` 退出码 `0`（`GTGCAN_TRIPO_CHECK ok=true turret=true barrel=true nested=true recoil_dx=12.50 muzzle_shift=1.29 dmg=true`，零 ERROR），目检确认蓝/红/黄/紫 4 色实时阵营切换干净无串色、4 朝向旋转底座稳固、开炮瞬间炮管独立缩入炮盾且炮口火光对位准确、≤50% 血量自动切战损版并带 3D 火焰黑烟；实战完整对局体验待玩家试玩确认。
- **PBR 金属质感修复（`v1.00.44.01` → `v1.00.44.03`）**：核查 Tripo `metallic.png`（均值 `58.5/255 ≈ 0.23`）与 `roughness.png`（均值 `173/255 ≈ 0.68`）分布，并对照 Tripo 预览图修正 `shaders/ra2_building_3d.gdshader` 中 `cotangent_frame` 切线手性反号；在 `has_pbr_maps` 分支引入受 `stage_sun`/`stage_ambient` 实时驱动的深暗环境球 + 窄双柔光条灯 HDR 金属反射与深饱和烤漆高光，实机 GPU 特写与 `tests/ra2_gtgcan_tripo_gpu.tscn` 验收全绿通过。

## 7. Tripo 多视图高精 PBR 盟军船坞（`GAYARD`）四件套与钢缆升降动画（`v1.00.46.00`）
- **输入来源**：`C:\Users\admin\Downloads\3mf\机械起重机3d模型.glb`（19,079 三角面 + 内嵌 2K `basecolor`/`rm`/`normal`）。
- **拆分、补线与材质管线**（`ra2pipe/import_tripo_gayard.py`）：
  - 提取 4 座圆墩蓝色顶环与机房饰条写入 `albedo_team.png` Alpha `team_mask`（3.9%），保持银白钢墩与工业黄桁架/抓斗零串色；
  - 以四墩与中央立柱同心轴（`X=-0.094, Z=0`）归一化缩放（`XZ×146, Y×112`，底部沉水 `-6.16` 锚定海面），在 `Y=0.616` 拆离固定四墩底座（`body.bin`，14,960 面）与旋转吊臂（`crane_boom.bin`，4,009 面，校准 `yaw_offset_deg=-90` 朝正东南 SE），补建臂尖滑轮、细钢索（`crane_cable.bin`，96 面）与对齐钢索轴的三瓣黄色抓斗+吊钩块（`crane_claw.bin`，568 面），同步导出吊臂折垂 `-6°` 焦黑战损版 `gayard_damaged/`。
- **引擎侧动画扩展**（`scripts/buildings/ra2_building_3d_stage.gd`）：新增 `crane_cable_stretch`（锚定臂尖滑轮，随下放深度实时拉伸 `scale.y`）与 `crane_hoist`（同枢轴同摆角沿钢索局部 `-Y` 同步升降抓斗），并开放 `crane_prod.prod_dip` 参数避免机房整体下沉。
- **实测验证**：无头 `--import --quit` 零报错、`tests/map_render_split_regression.tscn` **293/293** 退出码 `0`；隐藏隔离桌面 `ra3_infinity_isle` 真实 3D 海面 GPU 验收 `tests/ra2_gayard_tripo_gpu.tscn` 退出码 `0`（`GAYARD_TRIPO_CHECK ok=true nested=true yaw_d=0.80 cable_sy=1.01->1.68 claw_drop=20.14 dmg=true water=true`，零 ERROR）；实际长局出船动效留待实玩体验。

## 8. Tripo 高精 PBR 苏军兵营（`NAHAND`）/ 战车工厂（`NAWEAP`）与全 RA2 3D 建售动画（`v1.00.48.00`）
- **输入来源**：`C:\Users\admin\Downloads\3mf\苏联士兵雕像3d模型.glb`（18,642 面）与 `C:\Users\admin\Downloads\3mf\苏联车厂.glb`（19,414 面），均带 2K 内嵌 PBR 贴图。
- **拆分、补顶与材质管线**（`ra2pipe/import_tripo_soviet_pair.py`）：
  - **动态阵营色**：按红通道提取苏军红漆扶壁与饰带至 Alpha `team_mask`（`NAHAND` 11.9%、`NAWEAP` 8.8%），其中 `NAHAND` 显式保护铜金色锤镰徽不被染色；两座均旋转 `-90°` 对齐正东南 SE 出兵口（`+Z`）；
  - **`NAHAND` 开门**：拆离对开地堡滑门（`door_l`/`door_r`，`slide: ±5.8, -2.2` 收进侧墙）并补建暗色地堡通道，战损版雕像微倾 `-5.5°`；
  - **`NAWEAP` 补顶 + 开门**：针对原 GLB 顶面平凹缺件，在中央大厅补齐 5 道横向钢桁架、装甲散热顶盖、双纵向轨道与造车联动滑动屋顶龙门天车（`roof_crane`，`slide: +34.0`）；拆离斜置锤镰对开装甲大门（`gate_l`/`gate_r`，`slide: ±15.2, -5.0` 收进侧墙）并内建暗钢车间通道，战损版天车扭斜 `-7°`。
- **全 RA2 3D 建筑建造/售出动画**：
  - `scripts/buildings/ra2_building_3d_stage.gd`：建造期（`build_progress < 0.998`）叠加地面机械升起与柔和落定缩放 + 着色器发光切割边；出售时由 `BuildingSaleFx.play()` 调用 `spawn_sell_anim`（并补齐 `sync_sale_proxy` 兼容），锁死隐藏 2D 回退片、在原位播放 0.82 秒暖金扫描自顶向下拆解缩回动画后自动清理。
- **实测验证**：无头 `--import --quit` 零报错、`tests/map_render_split_regression.tscn` **293/293** 退出码 `0`；隐藏隔离桌面真实 GPU 验收 `tests/ra2_soviet_pair_tripo_gpu.tscn` 退出码 `0`（`SOVIET_PAIR_CHECK ok=true doors=true (w_gate=15.2 w_crane=34.0 h_door=5.8) build=true sell=true dmg=(true,true)`，零 ERROR）；完整长局实战造兵出车体验待实玩确认。
- **造飞机双翼外翻顶门升级（`v1.00.50.00`）**：挖通 `NAWEAP` 屋顶形成真实暗钢机库井（带内壁钢肋与警戒线），将屋顶改建为带正反加强筋的左右双翼外翻装甲顶门（`roof_door_l`/`roof_door_r`，铰链外翻 `±102°`），屋顶天车停靠后方；`Ra2Building3DStage` 新增 `roof_door_hinge` 并联动 `building._exit_air` / 空军生产标签，实现陆军开前门、基洛夫/直升机开顶门分流，重跑 `tests/ra2_soviet_pair_tripo_gpu.tscn` 全绿通过（零 ERROR）。

## 8. Tripo 多视图高精 PBR 磁暴线圈（`TESLA`）与三环多层级 3D 磁暴特效接入（`v1.00.47.00`）
- **输入来源**：`C:\Users\admin\Downloads\3mf\磁暴线圈.glb`（19,040 三角面 + 内嵌 2K `basecolor`/`rm`/`normal`）。
- **拆分与材质管线**（`ra2pipe/import_tripo_tesla.py`）：
  - 使用下部翼板三角形 UV 空间门控（`Y < 0.415, r > 0.085` 扩边并扣减上部线圈 UV 岛）将 4 片红色斜翼精准提取为 `albedo_team.png` Alpha `team_mask`（25.7%，零铜绕组串色、零边缘红边），输出 `1024×1024` `albedo_team.png` / `normal.png` / `orm.png`；
  - 等比缩放 `SCALE=78.0`（底盘 `37.96` 匹配 `1×1` `base_span [36, 36]`，总高 `78.0`，保持顶部镀铬球 100% 正球形），在顶颈法兰 `Y=0.792` 拆离主体（`body.bin`，18,269 面）与蓄能反光微旋放电球（`orb_sphere.bin`，1,013 面），并在束腰 `Y=0.410` 导出 20° 倾倒焦黑战损版 `tesla_damaged/` 及配套 `muzzle_local` / `tesla_arc_spec`。
- **引擎侧 3D 磁暴特效升级**（`scripts/buildings/ra2_building_3d_stage.gd`）：
  - 新增 `tesla_arc_spec` 数据驱动解析（支持三层镀铬环心/半径/倾倒主轴）与 `neons.idle_energy` 可选参数；
  - 实现通电待机细锐静电丝、蓄能/磁暴步兵多兵充能/开火时的三环级联电弧 + 主高压电弧 + 带微分支球体电晕鞭 + `TeslaOrbSparks` / `TeslaCoilSparks` 双粒子电火花（`FXLightningHitMJ01.png` 5×3）与球/环双层等离子光晕；低电离线自动全灭，切至 `TESLA_DAMAGED` 时所有 3D 电弧、火花及 `Ra3StageFeedback.coil_screen_point` 锚定的 `ElectricBolt` 攻击闪电无缝贴合 20° 倾倒塔身。
- **实测验证**：
  - 无头 `--headless --import --quit` 零报错、`tests/map_render_split_regression.tscn` **293/293** 退出码 `0`（RA2 二维等距地图零变动）；
  - 隔离隐藏桌面真实 GPU 验收三项全绿零 ERROR：`tests/ra2_tesla_tripo_gpu.tscn`（`TESLA_TRIPO_CHECK ok=true pbr=true anim=true rings=true arcs=true orb_sparks=true coil_sparks=true offline_off=true dmg=true fires=2 dmg_arcs=true`）、`tests/ra2_se_tesla_colors_gpu.tscn`（`SE_TESLA_CHECK ok=true`）与 `tests/ra2_batch2_defenses_live_gpu.tscn`（`BATCH2_LIVE_RESULT true`），2×2 合图目检通过；长局实战多兵充能混战手感待实玩确认。

## 9. Tripo 多视图高精 PBR 统一双态核弹发射井（`NAMISL`）与发射空井闭门 / 3D 建售动画闭环（`v1.00.49.00`）
- **输入来源**：`C:\Users\admin\Downloads\3mf\苏联风格大门3d模型.glb`（闭合态，18,033 面）与 `C:\Users\admin\Downloads\3mf\火箭3d模型.glb`（开启态，18,342 面），均内嵌 2K PBR 贴图。
- **单一模型双态融合与材质管线**（`ra2pipe/import_tripo_namisl.py`）：
  - **单图集单材质**：拼合为单张 `2048×1024` `albedo_team.png`/`normal.png`/`orm.png`（左半 `U∈[0,0.5)` 为闭门外壳与八角发射坪，右半 `U∈[0.5,1.0)` 为核弹火箭），精确提取红镰刀锤子、屋顶红杠与火箭红腰带/弹头至 Alpha `team_mask`（门 7.7%、箭 3.1%）并显式保护黄黑核辐射警告标志零串色；校准 `yaw_offset_deg=-90` 使大门镰刀锤子与核辐射标志均正对东南 SE；
  - **4 部件实心拆分**：固定八角发射坪 + 中央圆形金属发射井口/红环/十字防爆导流格栅与双导轨（`body.bin`，8,755 面）、沿 `Z=0` 切分并补建厚钢切口封边/暗钢内衬/三道红色工字钢肋梁与检修平台的左/右对开重门（`silo_door_l.bin` 5,878 面、`silo_door_r.bin` 6,318 面）、以及裁齐底部并补建 4 组火箭引擎喷管的独立核弹（`silo_missile.bin`，2,003 面），同步导出焦黑微歪战损版 `namisl_damaged/` 并外移 3 处火焰点位确保闭合态残血可见着火。
- **引擎侧动画与建售闭环**：
  - `shaders/ra2_building_3d.gdshader`：新增 `world_clip_min_y` 可选世界高度裁切，供核弹升井期独立克隆材质裁掉底座平面以下几何，杜绝穿底；
  - `scripts/buildings/ra2_building_3d_stage.gd`：新增 `compute_silo_state`（100% 对齐 `building.gd` 原版 `superanim`/`superanimtwo`/`superanimthree`/`superanimfour` 四阶段）、`silo_door`（沿轨外移 `±17.6` + 外展 `±18°` 稳踩底座）与 `silo_missile`（闭合及发射后立即隐藏空井“少子弹”，开启后段从井底平滑升起）；扩展 `spawn_sell_anim` 支持 `extra_mats` 与售出快速藏弹闭门，并加 `_ra2_3d_sold_anim` 防重复触发标记；
  - `scripts/buildings/building_sale_fx.gd`：在 RA3 3D 舞台中对已 3D 化 RA2 建筑统一转交 `Ra2Building3DStage.spawn_sell_anim` 并返回 `null`，彻底消除售出时 2D 纸片广告牌重影，同时保持 RA2 二维等距地图零改动。
- **实测验证**：
  - 无头 `--headless --import --quit` 零报错、`tests/map_render_split_regression.tscn` **293/293** 退出码 `0`；
  - 私有未激活隐藏桌面真实 GPU 验收 `tests/ra2_namisl_tripo_gpu.tscn` 退出码 `0`（`NAMISL_TRIPO_CHECK ok=true build=true closed=true opening=true ready=true fired_empty=true dmg=true sold=true no2d=true`，零 ERROR），5 关键帧合图目检确认建造展开、红蓝动态阵营、双门滑展与内部钢架、核弹井口升起无穿底、发射后空井少弹并闭门、≤50% 战损着火及 3D 售出拆解全部通过；完整长局实玩核弹发射与多次充能循环手感待试玩确认。
- **售出动画残留与中途出售补丁（`v1.00.49.01`）**：
  - `scripts/buildings/ra2_building_3d_stage.gd`（`spawn_sell_anim`）：拆除时同步清空并隐藏 `tesla_rig`（电弧网格与球/环双火花粒子）、隐藏 `decals` 并停播 `fire_nodes` 粒子，同时建造中途出售按当前 `start_bp` 平滑反向扫描拆解（按比例缩短时长 `maxf(0.28, 0.82 * start_bp)`）。
  - 验证：无头 `map_render_split_regression` **293/293** 退出码 `0`；隔离桌面 GPU `tests/ra2_tesla_tripo_gpu.tscn`（新增 `sell=true sell_clean=true no2d=true` 断言）与 `tests/ra2_namisl_tripo_gpu.tscn` 均退出码 `0` 且零 ERROR；建造中途点售观感留待实战确认。
