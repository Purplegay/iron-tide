# 2026-12-01 · 英雄列传 FPS 模式 RA3 全 12 座建筑动画、毁坏坍塌与攻击特效接入记录

## 1. 问题根因与原版 RA3 资产核实
针对玩家反馈「fps ra3的建筑动画、毁坏、攻击特效没接」，核查 `scripts/chronicles_tps/`、`assets/ra3/chronicles_animated/`、`tools/ra3_mirage/import_chronicles_animated.py` 与正版《红警3：起义时刻》`StaticStream.big` / `GlobalStream.big` 及 SDK XML，查实三大系统性缺口：
1. **建筑动画未接入**：
   - 原提取脚本过滤掉了 `BUILD`/`UNPACKING`/`PACKING`/`SOLD` 与 `kind == 4` Visibility 通道，也未提取独立动态子件（兵营门 `ABBarracks_DOOR`、战车场门 `ABWarFactory_Door` 与龙门吊 `ABWarfactory_GAG`、矿厂卸料臂 `ABRefinery_ARM_SKN`、机场门 `ABAirfield_DOOR_01_SKN`、磁暴线圈充能壳 `SSBaseDefenseAdvanced_Charge`）以及 8 座盟军建筑的独立展开建造模型（`*_BLD_SKN` / `ABWarfactory_BLD` / `AUMCV_TRANS`）；
   - `ra2_structures_3d.gd` 此前完全未读取 `animations.json`，非防御建筑全部作为静态刚体渲染，既无电厂/建造厂/矿厂/机场待机运转动画、无产兵开门动画，也无光谱塔 `ATTACKGLOW`/`PATK`/`ATK` 聚能发射与磁暴线圈 `Charge` 电弧充能表现。
2. **建筑毁坏坍塌与战损退化缺失**：
   - 正版 RA3 全部 12 座建筑均拥有独立的 `*_COL` 物理坍塌碎块模型（9–25 块独立刚体碎片）与 `<DynamicsDraw>` 官方物理爆裂参数（`Explodiness`/`FlingPerturbation`/`BoneVolume Mass`/`Spinniness`），且材质均绑定了原版战损破洞贴图 `DamagedTexture`（`SBBuilding_Holes` / `ABBuilding_Holes`）；
   - 此前 `enemy_structure.gd` 摧毁时直接 `visible = false`、`player_defense.gd` 直接 `queue_free()`，建筑物原地蒸发，无 3D 碎块崩塌与瓦砾沉降；材质未接 `DamagedTexture` 焦裂退化，玩家防御塔与磁能反应炉受损时也完全没有起火冒烟反馈。
3. **RA3 防御建筑原版攻击特效未接**：
   - 5 座防御建筑在 RA3 SDK XML 中各自对应专属攻击特效：哨戒炮 `FX_MuzzleSovietSentryGun`（`FXMuzzleSoviet01` + `BulletShells` + `TracerModelDraw` `FXTracer`）、防空炮 `FX_SovBatteryFire`（`FXMuzzleSovietTank` + `FXSmoke01`）、磁暴线圈 `SSBaseDefenseAdvanced_Charge` + `FX_TeslaBoatFire`（`FXLightning` / `FXLightningTeslaHit` / `FXLightningHitMJ01`）、光谱塔 `ATTACKGLOW` + `AlliedPrismPreAttackLight` + `FX_AlliedPrismTowerFire` + `LaserDraw`（`FXAlliedPrismBeam` / `FXPrismMuzzle02`）、盟军机枪碉堡（`FXMuzzleAllies01` + `FXTracer` + 抛壳）；此前 FPS 战斗回调仅调用通用武器特效，未叠加建筑专属蓄能前摇与原版贴图攻击光效。

## 2. 实际修改入口与核心机制
- **全量提取管线与原版资产**（[import_chronicles_animated.py](../../../tools/ra3_mirage/import_chronicles_animated.py)、`assets/ra3/chronicles_animated/*`）：
  - 保留既有干净主网格与哨戒炮 `SOVIET_ANTI_INFANTRY` 原版操炮手数据，补齐 12 座建筑 `DamagedTexture` 与光谱塔 `ATTACKGLOW` 子网格；
  - 完整导出 12 座建筑 `animations.json`（含 `idle`/`bored`/`attack`/`preattack`/`build` 及 Visibility 通道）、8 座盟军建筑 `build_anim.json`（`*_BLD_SKN` / `ABWarfactory_BLD` / `AUMCV_TRANS`）、动态子件 `extras.json`（`charge`/`door`/`gag`/`arm`）、12 座建筑原版 `collapse.json`（9–25 块 `*_COL` 碎块 + 官方 `DynamicsDraw` 参数）及 `_fx/` 下 16 张原版 RA3 建筑攻击/破损贴图（全量开启 Mipmap）。
- **着色器升级**（[tps_ra3_structure.gdshader](../../shaders/tps_ra3_structure.gdshader)、[tps_ra3_beam_fx.gdshader](../../shaders/tps_ra3_beam_fx.gdshader)）：
  - `tps_ra3_structure.gdshader` 在兼容 `use_alpha_house_mask`（操炮手）与 Filmic 光照基线的前提下，接入 `damaged_map` 与 `damage_ratio` 实现战损焦裂破洞与重创暗红余烬边缘；
  - 新增 `tps_ra3_beam_fx.gdshader` 双层 UV 滚动加法着色器，复刻 `Laser.fx` / `FXLightning.fx` 用于磁暴充能电弧壳、光谱塔 `ATTACKGLOW`、流动光棱主束与高压电弧带。
- **3D 建筑骨骼动画与充能渲染**（[ra2_structures_3d.gd](../../scripts/chronicles_tps/ra2_structures_3d.gd)）：
  - 新增 GPU 蒙皮网格提交 `_commit_skinned_mesh()` 与通用 W3X 关键帧采样器 `_apply_clip_to_skeleton()`（按 `rest.basis` 精确变换局部平移动画并合并 X/Y/Z 轴，同时解码 Visibility 通道）；
  - 接入电厂 `SBPowerPlant_IDLA`、建造厂 `ABConYard_IDLA`、矿厂 `ABRefinery_IDLA` + 卸料臂 `arm`、机场 `ABAirfield` + 机库门 `door`、兵营 `door`、战车场 `gag` 龙门吊 + `door` 巨门、哨戒炮 `AIDA`/`ATKA` 与操炮手端坐压枪动画、苏联 4 建筑 `*_BLD` 与盟军 8 建筑独立 `build_anim.json` 展开建造动画；
  - 接入磁暴线圈 `SSBaseDefenseAdvanced_Charge` 缠绕电弧壳与光谱塔 `ATTACKGLOW` + `PATK`/`ATK` 聚能发光及塔顶收缩聚焦环，新增 `set_damage_ratio()`、`set_charge_level()`、`trigger_attack_animation()`、`trigger_production_animation()`、`get_damage_fx_world_points()` 与 `get_anim_state_snapshot()`。
- **12 建筑 3D 物理坍塌毁坏器**（[ra3_structure_collapse.gd](../../scripts/chronicles_tps/ra3_structure_collapse.gd)）：
  - 建筑摧毁瞬间在原位按原缩放与阵营残漆生成 9–25 块原版 `*_COL` 建筑碎块，按官方 `Explodiness`/`FlingPerturbation`/`Mass`/`Spinniness` 抛物线炸飞、落地弹跳滚落并拖曳浓烟火星，随后沉降淡出并自动清树（并发上限 8 处，零泄漏）。
- **受损烟火、产兵动画、蓄能前摇与攻击特效接线**（[enemy_structure.gd](../../scripts/chronicles_tps/enemy_structure.gd)、[player_defense.gd](../../scripts/chronicles_tps/player_defense.gd)、[fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)）：
  - 敌方 8 座建筑与玩家 4 座防御塔/磁能反应炉均实时同步 `damage_ratio`，掉血 `<60%` / `<30%` 在多处结构点冒黑烟/喷 RA3 火焰与火星；通电电厂与矿厂周期排放蒸汽；敌方兵营/战车场/机场产兵触发原版开门动画；
  - 磁暴线圈与光谱塔锁定目标进入冷却尾段自动蓄能点亮充能电弧壳 / `ATTACKGLOW`；
  - `fx_pool.gd` 新增 `spawn_structure_collapse()`、`spawn_building_attack_fx()`、`spawn_ra3_textured_beam()`、`spawn_ra3_fx_quad()`、`spawn_shell_casings()` 并在 `stage.gd` 的 `_on_structure_fired` / `_on_tower_fired_*` / `_on_structure_destroyed` / `_on_tower_destroyed` 全量接入。

## 3. 验证结果与待有头目检范围
- **无头隔离存档实测（Godot 4.7.2 控制台版，隐藏窗口，隔离 `APPDATA` 目录 `%TEMP%\CodexIronTideValidation\*`）**：
  - `--headless --path . --import`：`EXIT=0`，全部新增贴图与 `ChroniclesRa3StructureCollapse` 注册成功；
  - 新增专项 [chronicles_fps_ra3_building_fx_regression.tscn](../../tests/chronicles_fps_ra3_building_fx_regression.tscn)：**14 / 14 通过，0 失败，stderr 为空**（逐项验证全部 12 座建筑原版建造动画、12 座建筑 `DamagedTexture` 绑定与 `damage_ratio`、4 座主力建筑 GPU 蒙皮待机动画、3 座生产建筑产兵开门动画、磁暴/光谱塔预攻击蓄能与断电熄灭、哨戒炮 `ATKA`、5 座防御建筑 RA3 原版攻击特效、12 座建筑 `*_COL` 坍塌实例化与零泄漏回收、实战玩家防御塔重创冒火与敌我建筑摧毁触发 3D 坍塌）；
  - [chronicles_fps_tower_placement_regression.tscn](../../tests/chronicles_fps_tower_placement_regression.tscn)：**13 / 13 通过，0 失败**；
  - [chronicles_molotov_regression.tscn](../../tests/chronicles_molotov_regression.tscn)：**13 / 13 通过，0 失败，stderr 为空**；
  - [chronicles_fps_enemy_seek_regression.tscn](../../tests/chronicles_fps_enemy_seek_regression.tscn)：**10 / 10 通过，0 失败，stderr 为空**；
  - [chronicles_fps_defense_attack_regression.tscn](../../tests/chronicles_fps_defense_attack_regression.tscn)：本轮与操炮手融合相关全部 **23 项通过，stderr 为空**（唯一未通过项 `敌军开阔地攻击野战电台` 为并行会话修改电台受伤逻辑所致，与本次改动无关）；
  - [chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn)：建筑/前三幕/后花园/阵营色等 **243 项通过，stderr 为空**（9 项失败均为并行会话新增开发中第四幕 Boss/38m 光棱坦克断言）。
- **待有头实机验证范围**：
  - 进入 FPS 第一至三幕有头实机目检：12 座建筑建造展开/待机运转/产兵开门动画流畅度、磁暴线圈电弧壳与光谱塔 `ATTACKGLOW` 蓄能及攻击光束观感、受损破洞炭化与多点燃烧层次，以及建筑被摧毁时原版 `*_COL` 碎块爆裂坍塌抛飞落地手感。
