# 2026-12-01 · 英雄列传 FPS 苏联哨戒炮（`sb_sentry`）补齐原版操炮手记录

## 1. 根因查实
经核查正版《红警3：起义时刻》`W3DContainer:SBBaseDefenseGround_SKN` 与骨骼树（34 根骨骼）：
- 原版容器内原本包含 4 个子网格：`NEWSKIN_FILL`（损毁填充）、`NEWSKIN`（炮塔建筑主体，`BuildingsSoviet.fx`）、`SOVIET_ANTI_INFANTRY`（442 顶点苏联操炮手，挂载于 `turret` 子骨骼链 8..25，`Infantry.fx`）与 `MOLOTOV`（44 顶点多余燃烧瓶，bone 1）。
- 此前 `tools/ra3_mirage/import_chronicles_animated.py` 仅检查 `DiffuseTexture`，而 `SOVIET_ANTI_INFANTRY` 使用 `Infantry.fx`，漫反射贴图常量名为 `Texture_0`（`Texture:SUAntiInfantryInfantry`），因此被判为 `(no_tex)` 静默跳过，导致哨戒炮空座少人。
- 同时查实两项关键机制：
  1. `SUAntiInfantryInfantry.png`（128×128）采用 RA3 `Infantry.fx` 格式：RGB 为军服/头盔/肤色基础色，Alpha 通道为**阵营色遮罩**（296 个躯体顶点 `alpha ≈ 0`，146 个肩章/护甲顶点 `alpha > 0.5`），不得启用 Alpha 裁切。
  2. `SOVIET_ANTI_INFANTRY` 静态 Bind Pose 为站立双臂展开的 T-pose；在 `SBBASEDEFENSEGROUND_AIDA`（121 帧 30 FPS 警戒持枪）与 `SBBASEDEFENSEGROUND_ATKA`（32 帧 30 FPS 开火压枪）骨骼动画中，W3D 位移通道位于骨骼 Bind Pose 局部坐标系（`pose_pos = rest.origin + rest.basis * Vector3(tx, tz, -ty)`），经 `rest.basis` 变换后操炮手精确端坐于枪后中轴座椅（`PELVIS = [-3.76, 6.27, 0]`、`HEAD = [-3.84, 11.41, 0]`、双手握把 `[-1.47/-1.58, 8.69/8.94, ±1.82/1.64]`、双脚踩踏板 `[1.24, 2.49, ±1.58]`），变形后包围盒 `x=[-6.32, 4.28], y=[1.12, 13.91], z=[-3.54, 3.63]`，三角形绕序与 `NEWSKIN` 一致（翻转 `(0,2,1)` 后为 713 个 Godot CW 正面）。
- 普查其余 11 座 FPS 建筑容器，仅 `sb_sentry` 存在此有效 `Infantry.fx` 操炮手缺失（`ab_pillbox` 中的 `UPGRADE_ARCHERMAIDEN` 属起义时刻进驻升级件，按既有策略继续剔除）。

## 2. 实际修改入口与产物
- **导出管线**：[import_chronicles_animated.py](../../../tools/ra3_mirage/import_chronicles_animated.py)
  - 为 `sb_sentry` 追加 `"MOLOTOV"` 过滤，剔除悬空燃烧瓶；
  - 对 `Infantry.fx` 子网格支持 `Texture_0 -> DiffuseTexture` 提取，输出 `alpha_house_mask: true`、`skinned_operator: true` 与 `alpha_test: false`；支持命令行指定目标单导，无损兼容并行新增的 `DamagedTexture`、`build` 与 `collapse.json` 导出；
  - 重新导出 [sb_sentry/skin.json](../../assets/ra3/chronicles_animated/sb_sentry/skin.json) 与 [SUAntiInfantryInfantry.png](../../assets/ra3/chronicles_animated/sb_sentry/SUAntiInfantryInfantry.png)（共 2 个网格：`NEWSKIN` + `SOVIET_ANTI_INFANTRY`，保留 18 块坍塌件与 4 段动画）。
- **着色器**：[tps_ra3_structure.gdshader](../../shaders/tps_ra3_structure.gdshader)
  - 新增 `uniform bool use_alpha_house_mask = false;`，为 `Infantry.fx` 操炮手读取 `diff.a` 作为阵营色遮罩、禁用 Alpha 裁切并跳过建筑 `damaged_map` 破洞炭化（保留建筑本体战损效果不变）。
- **3D 渲染与骨骼动画**：[ra2_structures_3d.gd](../../scripts/chronicles_tps/ra2_structures_3d.gd)
  - 新增 `_commit_skinned_submesh()` 构建带 `ARRAY_BONES`/`ARRAY_WEIGHTS` 的蒙皮 `ArrayMesh`，排除 T-pose 顶点对建筑主体 AABB 缩放的影响；
  - 挂接操炮手至 `StructSkeleton`（`skin = native_skin`、`extra_cull_margin = 16.0` 防 360° 旋转视锥误剔除），并支持实机与放置全息预览同步显示、随全局 `HouseColor` 实时变色、受击微闪及建造扫描焊接成型；
  - 预归组加载 `animations.json` 的 `idle`（`SBBASEDEFENSEGROUND_AIDA`）与 `attack`（`SBBASEDEFENSEGROUND_ATKA`）操炮手骨骼通道，`setup()` 首帧即落座握枪杜绝 T-pose，`trigger_recoil()` 自动切入开火压枪动画，随 `turret` 骨骼 360° 同步旋转。
- **回归用例**：[chronicles_fps_defense_attack_regression.gd](../../tests/chronicles_fps_defense_attack_regression.gd) 新增 2 项操炮手专项断言（实机蒙皮+贴图+阵营色+端坐转向+开火压枪、全息预览首帧端坐无 T-pose）。

## 3. 验证方法与范围
- **资源导入**：Godot 4.7.2 无头 `--headless --path . --import` 成功生成 `SUAntiInfantryInfantry.png.import`，`stderr = 0` 字节。
- **几何与贴图核验**：Python 离线验证 `SOVIET_ANTI_INFANTRY` 在 `AIDA` 蒙皮变形后精确落座炮舱（`x=[-6.32, 4.28], y=[1.12, 13.91], z=[-3.54, 3.63]`）、CW 绕序与 `NEWSKIN` 一致（713 正面）、UV 阵营色分布正常（296 躯体 / 146 阵营色）。
- **无头隔离回归**（Godot 4.7.2，隔离目录 `CodexIronTideValidation_sentry_op`，隐藏控制台）：
  - `res://tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过（0 失败）**；
  - `res://tests/chronicles_fps_defense_attack_regression.tscn`：本次改动相关全部断言（含新增 2 项操炮手实机与全息预览断言）全部通过（首轮并行前 **23 / 23 全绿**；融合重导复测 **23 / 24**，唯一未过项 `敌军开阔地攻击野战电台` 与 `stderr` 中 `scripts/warzone/realtime_sim.gd` 语法报错均来自无关并行会话修改，本次修改文件零脚本/着色器报错）。
- **待有头实机验证**：重启游戏进入「英雄列传」FPS 关卡放置 `[1]` 哨戒炮，目检操炮手端坐姿态、阵营色涂装、随炮塔 360° 旋转、开火压枪抖动与放置全息预览观感。
