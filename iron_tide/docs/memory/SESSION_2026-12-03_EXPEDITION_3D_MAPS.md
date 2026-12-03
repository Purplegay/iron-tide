# v0.38 远征 39 张 3D 地图

## 2026-12-03 · 全量 RA3 遭遇战地图接入肉鸽远征（5 张 → 39 张）

在原有 5 张双人起义地图基础上，逐张核查新移植的 45 张官方多人遭遇战地图的**全出生点陆路连通性**、**远征基地展开空间**与**盟军船厂/驱逐舰实机下水能力**，正式新增接入 **34 张全出生点陆路互通的 RA3 3D 地图**，现远征共收录 **39 张 3D 地图**：

- **席位分布（首次支持多敌阵营与友军基地援军 3D 路线）**：
  - 2 人图（17 张，仅单敌无友军基地路线）：原有 5 张 + `ra3_canals_of_carnage`、`ra3_snow_plow`、`ra3_island_arena`、`ra3_hard_lesson`、`ra3_soundless_hill`、`ra3_pure_oniage`、`ra3_kodiak_lake`、`ra3_twisted_terrace`、`ra3_killington_cove`、`ra3_spring_fever`、`ra3_mirs_landing`、`ra3_wrong_steppe`。
  - 3 人图（4 张，支持单敌+援军/双敌路线）：`ra3_repair_bay`、`ra3_caldera_of_chaos`、`ra3_pyroclasm`、`ra3_islandgrad`。
  - 4 人图（13 张，全路线可用）：`ra3_hostile_hostel`、`ra3_battlebase_octopon`、`ra3_pool_party`、`ra3_death_aquatic`、`ra3_cold_showdown`、`ra3_blitzens_back`、`ra3_florazon_basin`、`ra3_battlebase_quartus`、`ra3_jungle_stalkers`、`ra3_isla_nooblar`、`ra3_corporate_warfare`、`ra3_bear_zamok`、`ra3_desolation`。
  - 5 人图（1 张，全路线可用）：`ra3_loch_mess`。
  - 6 人图（4 张，全路线可用）：`ra3_swimming_hazard`、`ra3_sub_zero_hour`、`ra3_apocalypse_mountain`、`ra3_battlebase_hexis`。
- **海军舰队规则（全部基于无头实测 `ensure_structure("GAYARD")` + `deploy("DEST")`）**：
  - **37 张加入 `Campaign.NAVAL`**：实测可正常放置盟军船厂并成功下水驱逐舰。
  - **2 张内陆战区（`ra3_grinder_gulch`、`ra3_desolation`）**：不加入 `NAVAL`，舰队自动保留进预备队。
- **明确排除的 11 张跨海/孤岛/纯海图（保留在自由遭遇战）**：
  - `ra3_trench_warfare`（纯海图，出生浅滩无法展开远征基地）；
  - `ra3_oil_slick`、`ra3_reef_madness`、`ra3_ring_of_fire`、`ra3_last_resort`、`ra3_rival_schools`、`ra3_fried_river`、`ra3_honor_bound`（仅 2/4 席陆通）、`ra3_shoguns_alley`（仅 3/4 席陆通）、`ra3_assassins_road`、`ra3_holdout_keep`（中央要塞与外围岛隔海）。远征前期玩家为纯陆军编队，跨海隔绝会导致歼灭/补给/雷达/突袭/Boss 任务卡关，与既有远征排除 `island_cross`/`strait` 同口径。
- **支线选点扩圈回退（`scripts/expedition/field_operations.gd`）**：
  - `find_site()` 在中点 9 圈未命中时扩搜至 18 圈并回退从 `home` 扩环寻找合法空地，修复中央大湖/密集城区图（`ra3_cold_showdown`、`ra3_death_aquatic`、`ra3_killington_cove`）刷不出 `gdi_relay` 中继站的问题。
- **验证结果（Godot 4.7.2 无头隔离目录）**：
  - `expedition_3d_maps_regression.tscn` 分两批覆盖全部 39 张图：**958/958 + 866/866 = 1824/1824 全部通过**（`EXIT=0`，日志位于 `.validation/exp-3d-all-1` 与 `.validation/exp-3d-all-2`），覆盖 2048 种子全 39 图自然入选、256 种子多阵营/援军保留席位且自然抽中多席 3D 图、全部 39 图船厂/预备队与驱逐舰部署、中继站、3D 主支线镜头定位、进度存读档、营地推进及 5 张代表图全 11 任务+战败不发奖。
  - `expedition_field_operations_regression.tscn`：**1255/1255** 通过（`EXIT=0`）。
  - `expedition_income_regression.tscn`：**66/66** 通过（`EXIT=0`）。
  - `expedition_multi_front_regression.tscn`：66/68，其余 2 条为该旧测试硬编码 `objectives.size() == 1` 未计入现行每局必刷的 `gdi_relay` 中继站（与既有中继站机制一致）。
  - **未验证范围**：有头 3D 远征界面观感、多章自然行军与 4/6 席多线混战实机手感待试玩确认。

---

## 早期记录：远征首批五张 3D 地图

**远征支持五张红警 3 地图**　无限岛、火山岛、工业强权、雪地水库和研磨峡谷加入新路线。五图均为双人地图，安排在单敌、无友军基地的路线。前四张允许部署海军，研磨峡谷保留舰队。3D 战场接入主支线目标圈、进度、追踪和镜头定位。

## 选图与存档

更新 CNC4_GROWTH_RELAY 中关于无限岛尚未登记的记录。仍排除未登记原生地图，五张已登记，按原路线评分参与抽选。席位不足时跳过五图，候选耗尽时优先复用有足够席位的战区。第 30 关保留中央要塞。既有已生成路线和检查点无需迁移。海军依旧使用远征船厂选址及失败转预备队的逻辑。

## 目标与定位

透视战场隐藏旧 2D 战场树后，由 stage_markers.gd 从远征小地图目标读取主支线位置、状态、倒计时与跟踪信息，按原战场坐标绘制地形圈和屏幕文字。远征主支线定位与小地图点击共用 center_on，透视战场直接设置 3D 镜头目标，2D 模式沿用原逻辑。

## 验收入口

Godot 4.7.2 使用隔离用户目录 CodexIronTideValidation 和独立 IRON_TIDE_REPORT_DIR，运行 --headless --path <隔离工程> res://tests/expedition_3d_maps_regression.tscn。主线完成使用现有 satisfy_objective 辅助控制单位位置和任务推进。检查的是实际战场逻辑、标记数据和镜头目标换算。按用户要求未打开窗口，未验收 GPU 绘制、文字遮挡、手动操控与整局自然行军。

五图专项在 60 场受控场景中通过 462 项检查。每图覆盖占领、补给、护送、突袭、据点争夺、雷达、防守、救援、研究、歼灭、章节 Boss 及一次救援关战败。逐图检查第 1 关中继站追踪、进度存读档、胜利经验、下一关营地、主支线镜头目标和舰艇部署。另验证 256 个种子下五图自然入选，128 个种子下多阵营与援军路线不选双人图。支线回归 1255 项通过，收益回归 66 项通过（包含主动模拟写档失败）。

结算重试曾在并行修改 battle_cursor.gd 期间出现控件类型编译错误，该次结果作废。控件声明和创建类型恢复一致后独立复跑 7 项通过，标准错误为空。四组共 1790 项。日志位于 .validation/exp3dmaps1203b/。
