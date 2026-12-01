# 2026-12-01 · 英雄列传 FPS/TPS 与 3D 后花园全场景光照降强与色调映射校准记录

## 1. 问题现象与实查根因
玩家反馈「现在 FPS 所有的光照太强烈了」。经全量梳理 `scripts/chronicles_tps/` 与 `shaders/` 查实，画面整体过亮刺眼由四层叠加造成：
1. **无色调映射（线性硬截断）+ 超高全局光照叠加**：项目使用 `gl_compatibility` 渲染器，全部 FPS 战斗与后花园 `WorldEnvironment` 此前均未设置 `tonemap_mode`（默认 `TONE_MAPPER_LINEAR`），亮度超出 `1.0` 直接白片硬截断；同时三幕战斗场景叠了 `ambient_light_energy = 0.92~0.96` + 主方向光 `1.18~1.25` + 对向补光 `0.48`（总全局照度高达 `2.60~2.65`），后花园五场景亦达 `ambient 0.72~0.80` + 主光 `1.02~1.32` + 补光 `0.42`。
2. **静态点光源（`OmniLight3D`）能量偏高且衰减平缓**：路灯（`1.6~2.0`）、起义探照灯（`2.0 × 8`）、篝火（`3.4~3.6`）、敌方建筑信标（第三幕 18 座各 `2.0~3.0`）、撤离光柱/路障/收集物（`2.4~2.8`）与后花园室内吊灯/灯塔（`2.5~3.2`）均保持默认 `omni_attenuation = 1.0`，在大范围下彼此叠加形成刺眼白斑。
3. **战斗瞬态光源过曝**：`fx_pool.gd` 爆炸与技能爆闪 `spawn_flash_light` 能量高达 `4.8~14.0`（范围 13~26m），燃烧池火光 `5.2`、飞行燃烧瓶 `3.6`，玩家枪口 `muzzle_light = 3.4`，交火时频发强闪白屏。
4. **材质超倍反照率 + 全身强制自发光 + 高镜面反射**：`uprising_map_loader.gd`（`albedo * 1.52` + `emission 0.24`）、`ra3_prop_library.gd`（静态道具 `1.32 / 0.16`、载具 `1.62 / 0.24`）、`tps_ra3_structure.gdshader`（`pow(0.76) * 1.42` + 房色 `×2.35` + `SPECULAR 0.62` + 全身 `EMISSION 0.28`）、`tps_vxl_3d.gdshader`（房色上限 `1.25` + `SPECULAR 0.62` + `EMISSION 0.22`）及 `uprising_terrain.gdshader` 默认 `SPECULAR = 0.50` 与过高场景光照叠加，导致雪地、建筑与载具整体发白失层次。

## 2. 实际修改入口与校准口径
- **全局环境光、主/补方向光与 Filmic 色调映射**：
  - [scripts/chronicles_tps/level_builder.gd](../../scripts/chronicles_tps/level_builder.gd)：三幕 `WorldEnvironment` 统一启用 `TONE_MAPPER_FILMIC`（`exposure = 0.90`, `white = 2.6`, `ambient_light_sky_contribution = 0.0`, 天空能量 `0.82`）；收敛三幕全局光照——第一幕雪夜（`ambient 0.42 / moon 0.62 / fill 0.20`）、第二幕风雪（`0.44 / 0.58 / 0.20`）、第三幕破晓（`0.46 / 0.72 / 0.22`）；收敛地形/道路/物件 `tint`（`0.73~0.84`）。
  - [scripts/chronicles_tps/garden_builder_3d.gd](../../scripts/chronicles_tps/garden_builder_3d.gd)、[scripts/chronicles_tps/garden_extra_scenes_3d.gd](../../scripts/chronicles_tps/garden_extra_scenes_3d.gd)、[scripts/chronicles_tps/garden_canvas.gd](../../scripts/chronicles_tps/garden_canvas.gd)：全部 5 套后花园/基地场景统一启用 `TONE_MAPPER_FILMIC`（`0.90 / 2.6`），环境光压至 `0.38~0.44`、主光压至 `0.58~0.76`、补光压至 `0.18`，同步降低吊灯/篝火/厨房灯/全息台/灯塔点光与自发光。
- **静态与动态点光源降能并提升自然衰减（`omni_attenuation = 1.65~1.85`）**：
  - [scripts/chronicles_tps/level_builder.gd](../../scripts/chronicles_tps/level_builder.gd) & [scripts/chronicles_tps/stage.gd](../../scripts/chronicles_tps/stage.gd)：路灯降至 `0.65~0.76`、篝火降至 `1.28 ± 0.16`、电台/热汤/医疗箱降至 `0.52~0.62`、撤离/路障/收集物降至 `0.85~1.05`。
  - [scripts/chronicles_tps/uprising_map_loader.gd](../../scripts/chronicles_tps/uprising_map_loader.gd)：原版探照灯 `RA3WorkLight` 由 `2.0 / 16.5m` 降至 `0.72 / 11.5m / att 1.7`。
  - [scripts/chronicles_tps/enemy_structure.gd](../../scripts/chronicles_tps/enemy_structure.gd)：敌方建筑信标由 `2.0~3.0` 降至 `0.62~1.05`（`att = 1.75`）。
  - [scripts/chronicles_tps/hero_3d_visual.gd](../../scripts/chronicles_tps/hero_3d_visual.gd) & [scripts/chronicles_tps/player_controller.gd](../../scripts/chronicles_tps/player_controller.gd)：主角核心微光降至 `0.32/0.55`，枪口火光由 `3.4` 降至 `1.05`（`att = 1.85`）。
  - [scripts/chronicles_tps/fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)：爆炸与武器瞬态爆闪统一收敛约 65%~70%（常规 `0.85~2.8`，大爆/燃烧瓶爆燃上限 `3.4~3.6`，`att = 1.85`）；燃烧池火光由 `5.2` 降至 `1.65`、飞行燃烧瓶火光由 `3.6` 降至 `1.15`；同步柔和化叠加火焰 `brightness` 与粒子自发光倍率。
- **模型/建筑/地形材质与着色器收敛**：
  - [scripts/chronicles_tps/uprising_map_loader.gd](../../scripts/chronicles_tps/uprising_map_loader.gd)（静态建筑 `albedo ×1.06`、`roughness 0.84`、`specular 0.32`、`emission 0.06`）；
  - [scripts/chronicles_tps/ra3_prop_library.gd](../../scripts/chronicles_tps/ra3_prop_library.gd)（道具 `×1.02 / em 0.04`、载具 `×1.12 / rough 0.68 / spec 0.40 / em 0.06`）；
  - [scripts/chronicles_tps/ra2_structures_3d.gd](../../scripts/chronicles_tps/ra2_structures_3d.gd)（磁暴/光棱核心球自发光 `3.8/3.2 → 1.75/1.55`）；
  - [shaders/uprising_terrain.gdshader](../../shaders/uprising_terrain.gdshader)（`roughness_base 0.92`, `METALLIC 0.02`, 显式 `SPECULAR 0.22` 消除雪地塑料反光）；
  - [shaders/tps_ra3_structure.gdshader](../../shaders/tps_ra3_structure.gdshader)（`pow(0.84) * 1.15`, 房色 `1.65/1.75` 并 `clamp(0..1)`, `ROUGHNESS 0.84..0.44`, `SPECULAR 0.38`, `EMISSION` 基底 `0.28 → 0.08`）；
  - [shaders/tps_vxl_3d.gdshader](../../shaders/tps_vxl_3d.gdshader)（房色亮度上限 `1.02` 并 `clamp(0..0.98)`, `SPECULAR 0.38`, `base_em 0.07/0.03`）；
  - [shaders/tps_billboard_remap.gdshader](../../shaders/tps_billboard_remap.gdshader)（`ambient_tint` 由 `(0.92, 0.95, 1.0)` 微调至 `(0.84, 0.87, 0.92)`）。

## 3. 验证结果与待确认范围
- **Godot 4.7.2 无头隔离存档实测（`.validation/CodexIronTideValidation/fps_lighting_rebalance_v1` 与 `fps_lighting_audit_v1`）**：
  - 全 8 场景光照结构巡检（3 幕战斗 + 5 套后花园）：**81 / 81 项全通过，0 失败**（确认每场景均启用 `TONE_MAPPER_FILMIC`、`ambient ≤ 0.46`、主方向光 `≤ 0.76`、静态 `OmniLight3D ≤ 1.32` 且衰减 `≥ 1.5`）。
  - [tests/chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn)：**246 / 246 通过，0 失败，`stderr = 0` 字节**。
  - [tests/uprising_map_regression.tscn](../../tests/uprising_map_regression.tscn)：**40 / 40 通过，0 失败，`stderr = 0` 字节**。
  - [tests/chronicles_molotov_regression.tscn](../../tests/chronicles_molotov_regression.tscn)：**13 / 13 通过，0 失败，`stderr = 0` 字节**。
  - 其余 4 套专项在并发会话编辑无关模块 `scripts/warzone/realtime_sim.gd` 期间运行，其中 `chronicles_fps_defense_attack_regression` **23/23**、`chronicles_fps_tower_placement_regression` **13/13**、`chronicles_fps_enemy_seek_regression` **10/10** 全通过（`chronicles_fps_power_limit_regression` 8/9 失败为并发改动的电厂复电测试，与光照无关）。
- **待有头实机确认**：重启游戏实机目检三幕战斗（雪夜/风雪/破晓）与后花园 5 大场景在柔和 Filmic 光照下的整体明暗舒适度、雪地与暗部可读性以及爆炸/火焰瞬态火光观感；若仍觉局部偏亮或偏暗可基于当前基线微调 `tonemap_exposure` 或单幕参数。
