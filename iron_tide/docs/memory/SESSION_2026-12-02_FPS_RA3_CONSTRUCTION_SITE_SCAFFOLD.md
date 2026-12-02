# 2026-12-02 · 英雄列传 FPS 模式建筑建造接入《红警3：起义时刻》原版建筑工地（脚手架 + 围栏 + 施工特效）

## 1. 背景与原版 RA3 资产核实
针对用户要求「fps建造中接ra3起义的那种带建筑工地效果」，核查正版《命令与征服：红色警戒3 起义时刻》`StaticStream.big` / `GlobalStream.big` 与 SDK XML（`SovietBaseDefenseGround.xml`、`SovietBaseDefenseAir.xml`、`SovietBaseDefenseAdvanced.xml`、`SovietPowerPlant.xml`、`FXParticleSystems/Con_*.xml`）及既有 FPS 建造代码，查实此前三处缺口：
1. **缺少原版 3D 工地脚手架与施工围栏**：`ra2_structures_3d.gd` 原 `_spawn_build_scaffold()` 仅使用 4 根 `BoxMesh` 灰柱 + 1 个 `TorusMesh` 发光环，未提取也未挂载原版 `ModuleTag_Draw_Scaffold` 对应的真实 3D 骨骼脚手架模型与 500 帧搭建/拆架动画（`SSBaseDefenseAdvanced_Scaffold` / `SBPowerPlant_Scaffold` / `SBPowerPlantAdvanced_Scaffold`）及原版双面镂空贴图（`SB_ConstructionFence.png` 含 28.5% 铁丝网镂空、`SB_ScaffholdingSet.png` 含 21.6% 钢架镂空，附带 `_NRM`/`_SPM`）。
2. **拆件式苏联防御塔建造期未驱动蒙皮 `*_BLD` 动画，且缺少原版施工粒子**：`sb_sentry` / `sb_flak` 平时拆分静态炮塔/炮管网格，建造期间仅走着色器平面扫光而未真实驱动原版 `SBBaseDefenseGround_BLD` / `SBBaseDefenseAir_BLD` 拔地而起骨骼动画；同时未导出与接入原版 `Con_Tiny`/`Con_Med`/`Con_Big`（`FXDustAnim.png` 3×3 序列帧扬尘）、`Con_Flash`（`FXLenzflareHDR01.png` 电焊强弧光）与 `Con_Lights`（`FXLenzFlare01.png` 工地警示灯闪）。
3. **第三/四幕盟军 AI 建造厂施工点 `SkirmishAiBuildSite` 简陋**：此前长达 7.5~14.5s 的 AI 施工过程仅显示 1 块半透明蓝板 + 旋转环 + 光柱，未接入真实 3D 建筑工地与同步施工进度。

## 2. 实际修改入口与核心机制
- **原版起义工地资产提取**（[import_chronicles_animated.py](../../../tools/ra3_mirage/import_chronicles_animated.py)、`assets/ra3/chronicles_animated/_scaffolds/*`、`assets/ra3/chronicles_animated/_fx/*`）：
  - 导出 3 套共享原版 RA3 起义 3D 建筑工地脚手架模型与完整 500 帧搭设/拆架动画及共享 PBR 贴图（全量启用 Mipmap）：
    - `small.json` ← `SSBaseDefenseAdvanced_Scaffold`（2 网格、19 骨、500 帧，用于 `SENTRY`/`FLAK_TOWER`/`TESLA_COIL`/`ENEMY_PILLBOX`/`ENEMY_PRISM`）；
    - `medium.json` ← `SBPowerPlant_Scaffold`（2 网格、40 骨、500 帧，用于 `POWER_PLANT`/`ENEMY_POWER`）；
    - `large.json` ← `SBPowerPlantAdvanced_Scaffold`（3 网格、50 骨、500 帧，用于 `ENEMY_BARRACKS`/`ENEMY_WARFACTORY`/`ENEMY_REFINERY`/`ENEMY_AIRFIELD`/`ENEMY_CONYARD`）；
  - 补齐导出 3 张原版施工特效贴图：`FXDustAnim.png`（256×256 3×3 扬尘）、`FXLenzflareHDR01.png`（电焊弧光）、`FXLenzFlare01.png`（工地警示灯光），全部开启 Mipmap。
- **双面镂空工地着色器与地基零穿模裁切**（[tps_ra3_scaffold.gdshader](../../shaders/tps_ra3_scaffold.gdshader)、[tps_ra3_structure.gdshader](../../shaders/tps_ra3_structure.gdshader)）：
  - 新增 `tps_ra3_scaffold.gdshader`（`cull_disabled` 双面可见、`alpha_scissor=0.45` 铁丝网与脚手架镂空、`house_color` 阵营色涂装、法线/高光贴图、电焊脉动反光与 `ground_clip_y` 地下裁切）；
  - `tps_ra3_structure.gdshader` 新增 `clip_below_base`，建造期裁切地基平面以下未升出部件，消除高地边缘/底座穿模。
- **12 座建筑原版工地与全苏联蒙皮建造升级**（[ra2_structures_3d.gd](../../scripts/chronicles_tps/ra2_structures_3d.gd)）：
  - `_spawn_build_scaffold()` 接入 `_scaffolds/{small,medium,large}.json` 真 3D 骨骼工地并按建筑跨度自动对齐，随进度 `0→1` 完整驱动 500 帧「围挡/脚手架破土竖起 → 满架施工 → 尾段拆架降地」动画，同时保留柔和地面 `BuildScanRing`；
  - 为拆件式苏联防御塔（`SENTRY`/`FLAK_TOWER`）在 `_load_pack()` 缓存蒙皮版 `soviet_build`，建造期间临时挂接完整蒙皮态 100% 播放原版 `SBBaseDefenseGround_BLD` / `SBBaseDefenseAir_BLD` 拔地而起动画，完工无缝切回可旋转炮塔；
  - 新增 `set_manual_build_progress(pct, dt)` 外部进度驱动模式与 `get_construction_fx_points()`，并同步 `set_house_color()` 至工地材质。
- **原版施工粒子、建造节奏与 AI 建造厂真 3D 建筑工地**（[fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)、[player_defense.gd](../../scripts/chronicles_tps/player_defense.gd)、[enemy_structure.gd](../../scripts/chronicles_tps/enemy_structure.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)）：
  - `fx_pool.gd` 新增 `spawn_construction_site_fx()` 完整复刻 `Con_Tiny`/`Con_Med` 3×3 `FXDustAnim` 扬尘、`Con_Flash` `FXLenzflareHDR01` 电焊强闪、`Con_Lights` `FXLenzFlare01` 警示灯光及飞溅电焊火星（含 `start` 破土 / `loop` 持续施工 / `finish` 拆架竣工三阶段）；
  - `player_defense.gd` 将建造时长由 `1.25s` 调整为 `2.65s`，全程驱动工地脚手架与施工粒子；`enemy_structure.gd` 同步接入施工粒子；
  - `stage.gd` 将第三/四幕盟军建造厂 `SkirmishAiBuildSite` 升级为实打实的 RA3 起义 3D 建筑工地：铺设混凝土地基并挂载手动进度驱动的 `ChroniclesRa2Structures3D`（含对应尺寸原版 `*_Scaffold` + 目标建筑原版 `*_BLD_SKN` 同步展开 + 施工扬尘/电焊闪光），新增头顶「工地施工 XX%」进度牌，完工时直接无缝落成并触发拆架扬尘。

## 3. 测试方法、验证证据与待验范围
- **Godot 4.7.2 无头隔离存档实测（`%TEMP%\CodexIronTideValidation\*`）**：
  1. `--headless --path . --import`（首导 + 10 张新增 PNG 开启 Mipmap 后复导）：**`EXIT=0`**，新增着色器/脚本/贴图零错误；
  2. 扩展后 [chronicles_fps_ra3_building_fx_regression.tscn](../../tests/chronicles_fps_ra3_building_fx_regression.tscn)：**18 / 18 通过，0 失败**（新增验证全 12 座建筑原版起义 `*_Scaffold` 挂载与拆架清理、`SENTRY`/`FLAK_TOWER` 建造期蒙皮 `*_BLD` 动画、实战玩家哨戒炮施工工地与 `FXDustAnim`/`FXLenzflareHDR01` 特效、第三幕盟军 AI 建造厂实时 3D 脚手架施工工地）；
  3. [chronicles_fps_tower_placement_regression.tscn](../../tests/chronicles_fps_tower_placement_regression.tscn)：**13 / 13 通过，0 失败**；
  4. [chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn)：**275 / 275 通过，0 失败**；
  - 注：运行 `chronicles_fps_ra3_building_fx_regression.tscn` 时 stderr 中出现的 `Cnc4GdiFx` 静态函数解析提示来自仓库并行会话编辑中的 `cnc4_*` 脚本，与本次 FPS 建筑工地改动完全无关。
- **待有头实机确认范围**：
  - 在 FPS 第一至三幕有头实机建造哨戒炮/防空炮/磁暴线圈/磁能反应炉，及观察第三幕盟军建造厂重建/扩建时，目检起义原版红白围栏与钢管脚手架升起/拆撤比例、双面铁丝网镂空锐度、`FXDustAnim` 扬尘与电焊强光亮度层次及 `2.65s` 建造节奏手感。
