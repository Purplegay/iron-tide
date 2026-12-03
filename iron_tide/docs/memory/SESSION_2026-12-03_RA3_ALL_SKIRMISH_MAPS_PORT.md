# 《红警3：起义时刻》全量 50 张官方多人遭遇战地图移植交接记录

- **日期**：2026-12-03
- **当前版本**：`v0.38`（以 `iron_tide/project.godot` 为准）
- **零售原图来源**：`C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data\MapsMultiplayer.big`（同步依托 `Terrain.big`、`StaticStream.big`、`GlobalStream.big`、`WBData.big`、`English.big` 与 `refs/ea-modding-support/Uprising/Xml`）
- **关联历史记录**：[SESSION_2026-12-02_RA3_INFINITY_ISLE_PORT.md](SESSION_2026-12-02_RA3_INFINITY_ISLE_PORT.md)

## 1. 移植范围与排除说明

- `MapsMultiplayer.big` 共包含 57 张 `.map`：
  - **全部 50 张官方多人/遭遇战地图（`map_mp_*`）均已正式移植并注册**：
    - 既有 5 张（保留不动）：`ra3_infinity_isle`、`ra3_fire_island`、`ra3_industrial_strength`、`ra3_au_revoir_reservoir`、`ra3_grinder_gulch`。
    - **本轮新增 45 张**：13 张 2 人图 + 5 张 3 人图 + 21 张 4 人图 + 1 张 5 人图 + 5 张 6 人图，支持 Iron Tide 遭遇战大厅 2–6 人自由选位与组队。
  - **明确排除**：13 张 `MapsCampaign.big` 战役图、12 张 `MapsTutorial.big` 教学图，以及 7 张 `map_cc_*` 指挥官挑战单人脚本副本（无 CSF 遭遇战显示名，地形分别对应本批已有/新增的 `map_mp_*` 地图）。

## 2. 查实机制与架构升级

1. **3D 共享资产池（`assets/ra3/skirmish_3d/_shared/`）**：
   - `tools/ra3_mirage/export_ra3_skirmish_3d.py` 新增 `--shared-root` 与 PID 隔离原子落盘，将跨图复用的 `ea_fx/`（5 张核心海洋/云影/宏观贴图）、`ea_decals/`（8 张起义焦痕/建基贴纸）、`structures/`（全部科技设施与 155 种可驻军民居 PBR 模型）、`props/` 与 `textures/` 统一去重归档；单图目录仅保留专属高度场、地形图集、splat、水深、道路/摆放列表与 `ea_fx/map_lookup_strip.png`。
   - `scripts/world/ra3_world_3d_stage.gd`、`scripts/buildings/ra3_map_structure_3d.gd`、`scripts/world/ra3_skirmish_backdrop_3d.gd` 新增 `_resolve_asset()` 优先本地、自动回退 `_shared/`，100% 向下兼容既有 5 张地图。全部 50 张地图 + `_shared` 合计 `950.7 MB`（`_shared` `318.6 MB`、50 图目录 `632.1 MB`，新增 45 图单图均约 `10.1 MB`），跨全图资产引用缺失为 `0`。
2. **EA `Terrain.xml` 精确查表（0 缺失 TGA）**：
   - `tools/ra3_mirage/import_uprising_map.py` 的 `resolve_terrain_tga()` 优先加载 `refs/ea-modding-support/Uprising/Xml/Terrain/Terrain.xml` 并补齐 `tmisc_` 前缀回退，彻底解决 `Asphalt01..05`、`SteelDeck01..06`、`Cliff_Gibraltar1..2`（EA 原包拼作 `cliff_gibralter`）、`Pavement_Gibraltar5..6` 共 15 类缺失地表贴图；同时兼容 7×7=49 槽图集（最大 48 槽 `ra3_island_arena`）。
3. **`StandingWaterAreas` 多边形水域裁切与特殊地图适配**：
   - `bake_ra3_skirmish_map.py` 与 `export_ra3_skirmish_3d.py` 接入 `StandingWaterAreas` 真实多边形点内判定，修复 5 张 14–26 点非矩形局部水域地图（`ra3_soundless_hill`、`ra3_cold_showdown`、`ra3_swimming_hazard`、`ra3_sub_zero_hour`、`ra3_wrong_steppe`）在水域多边形外误判淹水的问题。
   - 10 张原版隔海/跨峡岛屿地图（`ra3_rival_schools`、`ra3_fried_river`、`ra3_reef_madness`、`ra3_last_resort`、`ra3_ring_of_fire`、`ra3_oil_slick`、`ra3_trench_warfare`、`ra3_shoguns_alley`、`ra3_assassins_road`、`ra3_holdout_keep`）保留完整海战/两栖/空军跨海格局。
   - 纯海战 0 陆矿地图 `ra3_trench_warfare`（海沟战壕）：每座出生点旁最近的 2 座海矿（共 8 座）在逻辑网格开辟浅滩采矿台并与出生点连通、3D 矿脉自动抬平至海面（`water_y_3d + 0.05`），保证 2 代/3 代陆矿车均可正常开局采矿，其余 16 座外海矿保留为海底金矿礁地标。
   - 11 张含 `Bridge` 名称对象的 `map_mp_*` 经逐图核对高程：绝大多数位于 `208..280` 陆地高程（原版陆桥/视觉桥模型），唯一低于水面的 `map_mp_4_feasel5_ep1_sk` `HB_Bridge_02` 位于西侧外海边缘装饰区，不涉及红警2式跨水可炸毁桥梁。
4. **新增 2 座 RA3 中立科技设施（凑齐全部 7 种遭遇战科技设施）**：
   - **退伍军人学院（`RA3_VETERANCY` ← `VeterancyTechStructure` / `VeterancyGranterTechStructure`）**：3000 HP，工程师可占领；按 XML `CaptureAndGiveUpgradeBehavior` 接入 `battle.gd:spawn_unit()`，己方或盟友占领 1/2/3 座后，生产建筑新造可升级部队直接晋升至老兵/精英/英雄等级。
   - **科技机场（`RA3_AIRPORT` ← `AirportTechStructure` / `NUAirportTechStructure`）**：3000 HP，工程师可占领；按 XML `PassiveAreaEffectBehavior` 接入 `civilian_sites.gd:restore_ra3_units()`，每秒恢复己方及盟友空中单位最大生命的 2%。
5. **全量验收期间发现并修复的 3 处运行时缺陷**：
   - `scripts/world/ra3_world_3d_stage.gd`：`screen_to_world_2d()` 射线步进起点由硬编码 `10.0` 改为 `maxf(10.0, float(meta.get("height_enc_max", 12.0)) + 2.0)`，修复高海拔山峰地图（如 `ra3_holdout_keep`、`ra3_apocalypse_mountain`）山顶射线拾取偏移。
   - `scripts/world/ra3_world_3d_stage.gd`：`world_2d_to_screen()` 改为投影到可见表面（`on_water = true`），修复纯海面出生点（如 `ra3_trench_warfare`）屏幕投影与射线拾取不一致。
   - `scripts/world/native_maps.gd`：`populate()` 建筑近距过滤豁免 `RA3_TIKIHUT`，修复 `ra3_loch_mess` 两座间距 `82 px` 的紧邻提基草屋漏生成 1 座的问题。

## 3. 修改与新增入口

- 批量与导出工具：`tools/ra3_mirage/batch_port_ra3_skirmish_maps.py`（新增）、`tools/ra3_mirage/import_uprising_map.py`、`tools/ra3_mirage/bake_ra3_skirmish_map.py`、`tools/ra3_mirage/export_ra3_skirmish_3d.py`
- 运行时脚本：`iron_tide/scripts/world/native_maps.gd`、`iron_tide/scripts/world/skirmish_maps.gd`、`iron_tide/scripts/world/ra3_world_3d_stage.gd`、`iron_tide/scripts/buildings/ra3_map_structure_3d.gd`、`iron_tide/scripts/world/ra3_skirmish_backdrop_3d.gd`、`iron_tide/scripts/world/civilian_sites.gd`、`iron_tide/scripts/world/battle.gd`、`iron_tide/scripts/ui/entity_description.gd`
- 地图数据与资产：`iron_tide/data/maps/ra3_*.json`、`iron_tide/data/maps/ore/ra3_*.json`、`iron_tide/assets/maps/yr/ra3_*_{terrain,preview}.png`、`iron_tide/assets/ra3/skirmish_3d/_shared/` 与新增 45 个 `iron_tide/assets/ra3/skirmish_3d/ra3_*/`
- 回归测试：`iron_tide/tests/ra3_skirmish_ports.gd`（扩展至全部 50 张地图，新增 `--only=` 与 `RA3_AIRPORT`/`RA3_VETERANCY` 实测）

## 4. 验证证据与未验证范围

- **静态地形拉伸检查**：45/45 新增地图 `check_native_terrain.py` 全部退出码 `0`（0 拉伸告警），50 图 `missing_tga = 0`，跨全图资产引用缺失 `0`。
- **Godot 4.7.2 无头隔离 `--import`**：`.validation/ra3-all-maps-import2/import.log` 退出码 `0`，`ERROR_LINES=0`。
- **全图斜坡审计**：`.validation/ra3-all-maps-slope-audit/audit.log` 通过 `MAP_SLOPE_TOTAL maps=101 native=90 failures=0`。
- **全量 50 图无头回归**：`ra3-ports-headless-1`（前 25 图 `1334/1334`）、`ra3-ports-headless-2` + `ra3-ports-headless-holdout`（后 25 图全部 `0` 失败），覆盖全部 50 图开局建基、预览标钉、寻路、矿点、民居进驻、全部 7 类科技建筑占领与效果（含 `RA3_AIRPORT` 空军维修与 `RA3_VETERANCY` 老兵晋升）与快照捕获。
- **私有隔离桌面真实 GPU 3D 实机验收（50/50 全覆盖，未激活用户桌面）**：
  - `ra3-all-maps-gpu-sample2`（7 张代表图含新双科技/多边形水域/48 槽/纯海战/6 人高山图）：`402/402`，`returncode=0`。
  - `ra3-all-maps-gpu-batch1`（22 张）：`1438/1438`，`returncode=0`。
  - `ra3-all-maps-gpu-batch2`（20 张通过）+ 修复后复测 `ra3-all-maps-gpu-lochmess`（`71/71`，`returncode=0`）。
  - `ra3-all-maps-fog-gpu`（`ra3_infinity_isle`、`ra3_hard_lesson`、`ra3_cold_showdown` 三图战争迷雾）：`120/120`，`returncode=0`。
- **未验证范围**：未逐图人工目检 45 张新图的多视角实机截图与零售原版同机位画质对照；海矿仍以浅滩/水下景观近似（未实现原版水中矿场展开）；未对 6 人满编长局性能与 AI 经济平衡做专项压测。

## 4.1 续作：全量 50 张 RA3 地图补齐兼容露天矿堆与旋转圆盘（2026-12-03）

- **问题根因**：
  1. `scripts/world/ra3_world_3d_stage.gd` 第 258 行（`frame_post_draw.connect(_refresh_ore_visibility)`）与第 3010 行（`_sync_ore_piles`）仅对 `ra3_infinity_isle` 生效，导致其余 49 张 RA3 地图中 `OreTurntableAndCrane` 蒙皮骨骼在 GL Compatibility 下因首帧空包围盒被视锥剔除（矿井右侧呈黑洞），且完全不渲染 3D 发光兼容矿堆。
  2. `scripts/world/native_maps.gd`、`native_ore.gd`、`isle_ore.gd` 同样硬编码 `ra3_infinity_isle`，且 `ra3_fire_island/structures/nb_orenode/` 缺少 `mechanism.json`。
- **实际改动**：
  - 数据与烘焙工具：从零售 `MapsMultiplayer.big` 提取全部 49 张非无限岛 RA3 地图 615 座陆地/浅滩矿脉精确 `(px, py, yaw_deg)` 写入 `data/maps/ore/ra3_*.json` 的 `ra3_ore_sites` 字段（验证全 615 座矿脉严格为 4 个主对角朝向 `45/-135/135/-45`），同步补齐 `tools/ra3_mirage/bake_ra3_skirmish_map.py` 4 元组写入；将 `mechanism.json` 补齐至 `assets/ra3/skirmish_3d/ra3_fire_island/structures/nb_orenode/`。
  - 运行时逻辑：`scripts/world/isle_ore.gd` 保留 `ra3_infinity_isle` 原逻辑不变，新增 `_layout_ra3()` 与 `site_info()` 支持全部 49 张新图，优先矿井背面 `PATCH`、遇崖壁/水体/中立建筑/出生点时按背面→侧翼评分自动补足满编 9 格并避开正前方精炼厂泊位通道；`take_at_drill()`、`native_maps.gd`、`native_ore.gd` 泛化至全部 `ra3_*` 地图；`ra3_world_3d_stage.gd` 全量启用 `_refresh_ore_visibility`、`_sync_ore_piles`、`_shared` `mechanism.json` 回退与浅滩高度保护（`y < water_y_3d` 抬至 `water_y_3d + 0.05`）。
  - 回归测试：`tests/ra3_skirmish_ports.gd` 新增 `verify_ore_and_turntable()` 与 `--snap=` 抓拍参数，逐图断言 `rear_fields` 数量与满编 9 格无重叠、`ore_yaw_deg` 元数据、`take_at_drill` 扣矿、3D `_ore_piles` 数量与高程、`OreTurntableAndCrane` 骨骼圆盘及 `set_ore_docking` 枢轴旋转。
- **实测证据与未验证范围**：
  - 无头隔离 `ra3_infinity_isle_regression --mine-only`：**210/210**，0 失败（无限岛零回归）。
  - 无头隔离 `ra3_skirmish_ports` 全部 50 图：前 25 图 `5769/5769` + 后 25 图 `9759/9759` = **15,528/15,528**，0 失败。
  - 私有隔离桌面 RTX 5060 Ti 真机 GPU 全量 50 图验收：**50/50 全部 0 失败**（`ra3_fire_island` `272/272` + `rep8` 6 图 + `fix_batch` 12 图 `5961/5961` + 批 C 16 图 `5774/5774` + 批 D 15 图 `8364/8364`），并经 `.validation/ore_gpu_snap/ra3_fire_island_ore.png` 单帧近景目检确认黄色旋转圆盘、`<<<<` 泊位标、双爪抓斗与周围 3D 发光兼容金矿堆清晰可见、零黑坑。
  - 未验证范围：未逐图有头实测 50 图双阵营矿车长局混采与 RA3 精炼厂实体贴靠动画时序。

## 5. 新增 45 张官方遭遇战地图完整清单

| # | 导出 ID | 原版 ID | 中文展示名 | 席位 | 陆矿 | 建筑 | 3D 物件 | 陆路直通 | 原图 SHA-256 (前12位) |
|---:|---|---|---|---:|---:|---:|---:|:---:|---|
| 1 | `ra3_canals_of_carnage` | `map_mp_2_feasel2` | 红警3 · 杀戮运河 (Canals of Carnage) | 2 | 8 | 30 | 3681 | 是 | `1cb704ea03c2` |
| 2 | `ra3_snow_plow` | `map_mp_2_feasel5` | 红警3 · 雪犁 (Snow Plow) | 2 | 2 | 44 | 1701 | 是 | `3d535c7dff33` |
| 3 | `ra3_island_arena` | `map_mp_2_feasel2_ep1` | 红警3 · 孤岛竞技场 (Island Arena) | 2 | 18 | 12 | 2149 | 是 | `fca0aba5db3a` |
| 4 | `ra3_hard_lesson` | `map_mp_2_feasel3_ep1` | 红警3 · 惨痛教训 (Hard Lesson) | 2 | 6 | 50 | 3027 | 是 | `18ab9dba26c7` |
| 5 | `ra3_soundless_hill` | `map_mp_2_feasel4_ep1_sk` | 红警3 · 寂静岭 (Soundless Hill) | 2 | 8 | 14 | 2253 | 是 | `31b8d48fb86d` |
| 6 | `ra3_pure_oniage` | `map_mp_2_feasel5_ep1` | 红警3 · 鬼王之怒 (Pure Oniage) | 2 | 8 | 34 | 1529 | 是 | `0d3da9cbe6c3` |
| 7 | `ra3_kodiak_lake` | `map_mp_2_feasel7_ep1` | 红警3 · 科迪亚克湖 (Kodiak Lake) | 2 | 6 | 36 | 3945 | 是 | `4ef9cd0e1c06` |
| 8 | `ra3_twisted_terrace` | `map_mp_2_feasel8_ep1` | 红警3 · 曲折梯田 (Twisted Terrace) | 2 | 6 | 30 | 3209 | 是 | `49d4b0984b2d` |
| 9 | `ra3_killington_cove` | `map_mp_2_feasel9_ep1` | 红警3 · 杀戮海湾 (Killington Cove) | 2 | 6 | 75 | 3107 | 是 | `5e57ea0d62c5` |
| 10 | `ra3_rival_schools` | `map_mp_2_feasel10_ep1` | 红警3 · 校园争霸 (Rival Schools) | 2 | 6 | 42 | 3193 | 跨海 | `04c34c1a830e` |
| 11 | `ra3_spring_fever` | `map_mp_2_feasel11_ep1` | 红警3 · 春意涌动 (Spring Fever) | 2 | 6 | 34 | 2481 | 是 | `6601fda70a94` |
| 12 | `ra3_mirs_landing` | `map_mp_2_feasel12_ep1` | 红警3 · 米尔登陆点 (Mir's Landing) | 2 | 6 | 6 | 2435 | 是 | `5c93d4a5a618` |
| 13 | `ra3_wrong_steppe` | `map_mp_promo_feasel1` | 红警3 · 错步草原 (Wrong Steppe) | 2 | 6 | 93 | 4113 | 是 | `362be0c59b39` |
| 14 | `ra3_repair_bay` | `map_mp_3_feasel1` | 红警3 · 维修海湾 (Repair Bay) | 3 | 14 | 27 | 3810 | 是 | `e8f5c8d2d943` |
| 15 | `ra3_caldera_of_chaos` | `map_mp_3_feasel2` | 红警3 · 混沌火山口 (Caldera of Chaos) | 3 | 15 | 15 | 3501 | 是 | `a6736dc33770` |
| 16 | `ra3_pyroclasm` | `map_mp_3_feasel4` | 红警3 · 火山碎屑流 (Pyroclasm) | 3 | 12 | 3 | 2426 | 是 | `c559f27c3ef5` |
| 17 | `ra3_islandgrad` | `map_mp_3_feasel1_ep1` | 红警3 · 岛屿格勒 (Islandgrad) | 3 | 10 | 40 | 3030 | 是 | `2e5a93125125` |
| 18 | `ra3_fried_river` | `map_mp_3_feasel2_ep1` | 红警3 · 焦河 (Fried River) | 3 | 11 | 47 | 3330 | 跨海 | `b3b72d91096d` |
| 19 | `ra3_hostile_hostel` | `map_mp_4_black_xslice` | 红警3 · 敌意旅馆 (Hostile Hostel) | 4 | 16 | 18 | 2656 | 是 | `ccc88826ad17` |
| 20 | `ra3_reef_madness` | `map_mp_4_feasel3` | 红警3 · 狂礁 (Reef Madness) | 4 | 10 | 36 | 2126 | 跨海 | `367e068916c5` |
| 21 | `ra3_last_resort` | `map_mp_4_feasel4` | 红警3 · 最后防线 (Last Resort) | 4 | 12 | 85 | 3620 | 跨海 | `0619d7845bb6` |
| 22 | `ra3_battlebase_octopon` | `map_mp_4_feasel5` | 红警3 · 八爪战斗基地 (Battlebase Octopon) | 4 | 20 | 32 | 1817 | 是 | `afe71c5a2efb` |
| 23 | `ra3_pool_party` | `map_mp_4_feasel6` | 红警3 · 泳池派对 (Pool Party) | 4 | 12 | 32 | 3456 | 是 | `e01274433d97` |
| 24 | `ra3_ring_of_fire` | `map_mp_4_feasel7_sk` | 红警3 · 火焰之环 (Ring of Fire) | 4 | 12 | 36 | 4238 | 跨海 | `381bc111571d` |
| 25 | `ra3_death_aquatic` | `map_mp_4_ssmith2-remix` | 红警3 · 死亡水域 (Death Aquatic) | 4 | 20 | 26 | 3303 | 是 | `e9b62dc74e30` |
| 26 | `ra3_cold_showdown` | `map_mp_4_stewart_1` | 红警3 · 冰封对决 (Cold Showdown) | 4 | 20 | 31 | 3586 | 是 | `028d181e95da` |
| 27 | `ra3_blitzens_back` | `map_mp_4_feasel1_ep1` | 红警3 · 闪电归来 (Blitzen's Back) | 4 | 14 | 49 | 2921 | 是 | `f621b174514d` |
| 28 | `ra3_oil_slick` | `map_mp_4_feasel2_ep1` | 红警3 · 浮油海域 (Oil Slick) | 4 | 4 | 4 | 1007 | 跨海 | `d096b07d9e3a` |
| 29 | `ra3_florazon_basin` | `map_mp_4_feasel3_ep1` | 红警3 · 弗洛拉松盆地 (Florazon Basin) | 4 | 12 | 35 | 2673 | 是 | `7386e170b0f1` |
| 30 | `ra3_battlebase_quartus` | `map_mp_4_feasel4_ep1` | 红警3 · 四方战斗基地 (Battlebase Quartus) | 4 | 12 | 36 | 2960 | 是 | `9dcf0cb7a684` |
| 31 | `ra3_honor_bound` | `map_mp_4_feasel5_ep1_sk` | 红警3 · 荣誉之缚 (Honor Bound) | 4 | 14 | 18 | 3935 | 是 | `3310875638d4` |
| 32 | `ra3_trench_warfare` | `map_mp_4_feasel6_ep1` | 红警3 · 海沟战壕 (Trench Warfare) | 4 | 8 | 0 | 2946 | 跨海 | `359e4f5e6796` |
| 33 | `ra3_jungle_stalkers` | `map_mp_4_feasel7_ep1` | 红警3 · 丛林潜行者 (Jungle Stalkers) | 4 | 12 | 36 | 2869 | 是 | `596cf7836711` |
| 34 | `ra3_isla_nooblar` | `map_mp_4_feasel8_ep1` | 红警3 · 新手岛 (Isla Nooblar) | 4 | 14 | 46 | 2840 | 是 | `40d663285f81` |
| 35 | `ra3_corporate_warfare` | `map_mp_4_feasel9_ep1` | 红警3 · 商业战争 (Corporate Warfare) | 4 | 16 | 37 | 2872 | 是 | `814890add6f8` |
| 36 | `ra3_shoguns_alley` | `map_mp_4_feasel10_ep1` | 红警3 · 将军大道 (Shogun's Alley) | 4 | 19 | 71 | 2961 | 跨海 | `e8e4e1040f23` |
| 37 | `ra3_bear_zamok` | `map_mp_4_feasel11_ep1` | 红警3 · 战熊城堡 (Bear Zamok) | 4 | 16 | 8 | 2829 | 是 | `72c0be57d871` |
| 38 | `ra3_assassins_road` | `map_mp_4_feasel12_ep1` | 红警3 · 刺客之路 (Assassin's Road) | 4 | 16 | 8 | 2821 | 跨海 | `5bbd7553f670` |
| 39 | `ra3_desolation` | `map_mp_4_feasel13_ep1` | 红警3 · 荒芜之地 (Desolation) | 4 | 16 | 71 | 2467 | 是 | `d9a444975977` |
| 40 | `ra3_loch_mess` | `map_mp_5_feasel1` | 红警3 · 尼斯湖乱战 (Loch Mess) | 5 | 22 | 57 | 4338 | 是 | `e8211ef191bc` |
| 41 | `ra3_swimming_hazard` | `map_mp_6_feasel2` | 红警3 · 泳险重重 (Swimming Hazard) | 6 | 29 | 57 | 2843 | 是 | `3d48f70ea8f0` |
| 42 | `ra3_sub_zero_hour` | `map_mp_6_feasel3` | 红警3 · 零下时刻 (Sub-Zero Hour) | 6 | 22 | 63 | 2927 | 是 | `080775676d7b` |
| 43 | `ra3_apocalypse_mountain` | `map_mp_6_feasel1_ep1` | 红警3 · 天启山脉 (Apocalypse Mountain) | 6 | 23 | 5 | 2350 | 是 | `45cf06f82f6a` |
| 44 | `ra3_battlebase_hexis` | `map_mp_6_feasel2_ep1` | 红警3 · 六方战斗基地 (Battlebase Hexis) | 6 | 16 | 10 | 1955 | 是 | `28c7606bff15` |
| 45 | `ra3_holdout_keep` | `map_mp_6_feasel3_ep1` | 红警3 · 坚守要塞 (Holdout Keep) | 6 | 22 | 54 | 2780 | 是 | `407f774080cf` |
