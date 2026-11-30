# 五关尤复战役原版对齐与三批补全交接（2026-11-30）

## 1. 范围与零售源依据

本次基于本机 Steam 零售版《命令与征服：红色警戒2 尤里的复仇》（`C:\Program Files (x86)\Steam\steamapps\common\Command & Conquer Red Alert II\mapsmd03.mix` 及 `rulesmd.ini` / `artmd.ini` / 媒体包）对 Iron Tide 已移植的 5 关战役做全面逐项审计，并一次性落地全部三批补全与隔离无头验证：

1. 苏军 01《时空转移》`yr_time_shift`（`SOV01UMD` / `yr_sov01`）
2. 盟军 01《时间流逝》`yr_allied_first`（`ALL01UMD` / `yr_all01umd`）
3. 盟军 02《好莱坞梦一场》`yr_hollywood`（`ALL02UMD` / `yr_all02umd`）
4. 苏军 07《首脑游戏》`yr_head_games`（`SOV07TMD` / `yr_sov07`）
5. 盟军 07《脑死》`yr_allied_finale`（`ALL07SMD` / `yr_all07smd`）

## 2. 实际修改入口与玩家可见变化

### 批 1：初始资金、难度差、科技/国家权限、雷达、城堡与预置战机

- **五关资金、难度资金差与低电门槛**（`data/waves.json`、`scripts/world/battle.gd`）：
  - `yr_hollywood`：`starting_funds` `6000 → 15000`，补 `money_delta_hard: -5000`（困难 10000）。
  - `yr_head_games`：`starting_funds` `11000 → 10000`，补 `campaign_number: "07"`、`map_title`、`objectives_text`。
  - `yr_allied_finale`：补 `money_delta_easy: 5000`（简单 20000）、`money_delta_hard: -5000`（困难 10000）、`free_radar: false`。
  - `yr_time_shift` / `yr_allied_first`：补 `min_low_power_production_speed: 1.0`（原图 `[General] MinLowPowerProductionSpeed=1.0`，低电不减速）；`yr_time_shift` 补 `map_title` 与 `objectives_text`。
- **生产科技与国家权限隔离**（`data/waves.json`、`scripts/autoload/game_data.gd`、`scripts/world/battle.gd`、`data/hollywood_yuri.json`）：
  - `YAPOWR` 基础电力从 `300` 恢复为原版默认 `150`，仅在 `yr_hollywood` 按原图局部覆写为 `300`，消除对其余战役与遭遇战的串改。
  - `yr_allied_finale`：接入 `production_tech`（`level: 10`，`TANY/BORIS: 12`、`YURIPR: 11`、`GTGCAN: 7`），按原图 `Owner=British,French,Germans,Americans,Alliance` 放行美国建造法国巨炮 `GTGCAN`，同时 `YAWEAP` 追加 `"SMIN"`。
  - `yr_head_games`：接入 `production_tech`（`level: 10`，`BORIS/TANY/YURIPR/GACSPH/GAYARD/NAYARD/YAYARD: 12`、`TTNK: 2`），放行玩家训练辐射工兵 `DESO`，并按 `ForbiddenHouses=Player` 禁止玩家训练 `ENGINEER`/`YENGINEER`/`DOG`/`ADOG`（保留 `NACLON` 可占领的既有任务特许）。
- **ALL07 `FreeRadar=no`**（`scripts/ui/minimap.gd`）：
  - `campaign_radar_offline()` 接入 `mission.get("free_radar", true) == false`，在玩家建成并正常供电的雷达建筑（`NARADR`/`GAAIRC`/`AMRADR`/`GASPYSAT`）上线前关闭小地图操作与雷达标记；建成并通电后恢复在线。
- **SOV07 城堡、巴黎民居、回收厂与预置盟军战机**（`data/head_games.json`、`scripts/world/head_games_sites.gd`、`scripts/world/head_games.gd`）：
  - `CATRAN03`（尤里城堡）修正为 `hp: 5000`、`ra2_armor: "concrete"`、`click_repairable: true`。
  - `CAPARS04`/`CAPARS06` 在 `head_games_sites.gd::native_catalog` 覆写 `strength = "1000"`（不改 `data/maps/yr_sov07.json` 以保持存档 `native_map_sha` 兼容）。
  - `YAGRND` 补 `no_crew = true`（原图 `Crewed=no`）。
  - 西翼盟军空指部（`GAAIRC`, wing 1）补生成并停靠 4 架原图 `[Aircraft]` 的 `BadGuy3 House` 入侵者战机 `ORCA`。

### 批 2：本地 INI 覆写、北极熊 `POLARB`、ALL07 逐句中文字幕、三关 `[Smudge]`

- **本地 INI 覆写**（`scripts/autoload/game_data.gd`、`scripts/units/unit.gd`、`scripts/units/soviet_specials.gd`、`scripts/world/time_shift.gd`、`scripts/world/allied_finale.gd`）：
  - `yr_time_shift`：`NAPOWR` 电力 `250`、`YAPPET` 耗电 `-675`、`YTNK` 的 `AAGattling/2/3` 伤害 `100` 及 ROF `20/16/12`、`CBLC` 速度 `3`、`DNOAA` 速度 `10`（`base_speed = move_speed = _base_speed = 150.0`）。
  - `yr_allied_first`：`YAPPET` 耗电 `-1000`、`GTGCAN` 视野 `100` 格、`CAPOWR01..08` 视野 `6` 格且 `unsellable=true`、`ORCA` 血量 `175`、`DRED` 飞弹伤害 `20` 且 `CanPassiveAquire=true`、`APOC` 伤害 `50`/射程 `10` 格/ROF `80`、`CBLC` 速度 `4`、`NukePayload` 辐射强度 `100.0`。（核实原图 `[Gattling]` 节在 `rulesmd.ini` 中无任何实体引用，属废节，不强改。）
  - `yr_allied_finale`：补齐 `Russians` 装饰物耐久恢复。
- **ALL07 北极熊 `POLARB`**（`scripts/autoload/game_data.gd`、`scripts/world/allied_finale.gd`、`scripts/save/battle_saves.gd`、`assets/ra2/shp/POLARB.png`、`assets/ra2/detail/POLARB.json`、`assets/ra2/detail/POLARB_0.png`）：
  - 提取原版 SHP（328 帧，保留原画明暗）并经 `ra2pipe/shp_details.mjs` 烘焙 2× 细节页（1 页 328 帧）；在 `yr_allied_finale` 界内生成 4 只 `Neutral:POLARB`（200 血、速度 4、`BearBite` 30 伤），并在 `BattleSaves.validate()` 放行 `yr_allied_finale` 的 `POLARB` 以确保跨进程冷读兼容。
- **ALL07 逐句中文字幕**（`scripts/ui/hollywood_subtitles.gd`）：
  - 经实听 `a07_p01.wav` 与实看实听 `A07_F00E.ogv`、`A08_F00E.ogv`，补全 `A07_F00E`（15 条）、`A07_P01E`（5 条）与 `A08_F00E`（23 条）逐句时间轴中文字幕。
- **三关原图 `[Smudge]` 烘焙与挂载**（`tools/export_campaign_smudges.mjs`、`assets/maps/yr/yr_sov01_smudges.png`、`yr_sov07_smudges.png`、`yr_all07smd_smudges.png`、`scripts/world/time_shift.gd`、`head_games.gd`、`allied_finale.gd`）：
  - 导出并挂载 SOV01（36/36）、SOV07（59/59）、ALL07（4/4）原图地表焦痕/弹坑层，并带防重判断支持读档恢复。

### 批 3：分房敌方经济、基地 `NodeCount` 自动重建与普通斜坡通行边规则

- **零售节点与分房资金导出**（`tools/export_campaign_base_nodes.mjs` → `data/maps/campaign_base_nodes.json`）：
  - 直接读取 Steam `mapsmd03.mix` 并校验 SHA-256，导出 ALL01/ALL02/SOV07/ALL07 各敌房初始资金，以及 ALL02 `YuriCountry`（21/21）、SOV07 `BadGuy1/2/3`（36/35/69）、ALL07 `YuriCountry/Yuri2`（13/5）全部界内 `NodeCount` 节点。
- **分房账本与重建调度**（`scripts/world/campaign_house_economy.gd`、`scripts/world/battle.gd`、`hollywood_bases.gd`、`head_games.gd`、`allied_finale.gd`）：
  - 为 `yr_allied_first`、`yr_hollywood`、`yr_allied_finale` 启用 `"camp_house/"` 独立分房资金账本（同步镜像总额至 `world.enemy_funds` 兼容既有测试，ALL07 `Yuri3` 沿用既有独立账户）。
  - 按原图 `NodeCount` 实施每房单槽位自动重建，并为 ALL07 南极/南非补齐 `AISlaveMinerNumber=2` 奴隶矿车自动补造。
  - 注：ALL07 `building.gd:1783` 保持仅对 `Yuri3` 单房隔离科技前置（因南非 `Yuri2` 基地不含 `NAPSIS` 雷达，生产 `VIRUS` 需共用南极 `YuriCountry` 雷达前置）。
- **普通斜坡高差与坡向通行边、载具俯仰与峭壁直射通视**（`scripts/world/native_maps.gd`、`scripts/world/path_service.gd`、`scripts/units/unit.gd`、`scripts/units/voxel_renderer.gd`）：
  - `NativeMaps` 新增 `elevation_mask`、`bridge_cell_mask`、21 项 `RAMP_CORNERS`、`slope_edge_passable(row, a, b)`（`yr_all02umd` 实测 4769/4780 坡边精确咬合）、`slope_gradient(layout, world_pos)` 与 `cliff_blocks_los(layout, from_pos, to_pos)`。
  - 接入 `PathService` 的 `line_walkable`、`_smooth_path`、`_bounded_grid_path` 与 `AStarGrid2D` 返回路径峭壁缝守卫（桥格放行、平地零额外热路径开销）。
  - 接入 `Unit.slope_pose()`（平地与桥面零开销，普通斜坡上载具随 21 型坡面法向自动俯仰并保持阴影贴地）与 `Unit._cliff_blocks_weapon()`（当两点间存在高于双方最高高度 ≥2 层的非桥实体崖壁时阻断直射开火，豁免空军/防空/高抛/导弹/心灵武器）。
- **单关遗漏、敌方国家归属与开场播片冷读补全**（`scripts/autoload/game_data.gd`、`scripts/world/battle.gd`、`scripts/world/hollywood_bases.gd`、`scripts/world/allied_finale_ai.gd`、`scripts/save/battle_snapshot.gd`、`scripts/world/time_shift.gd`、`scripts/ui/minimap.gd`、`scripts/world/head_games.gd`）：
  - 盟军三关（`yr_allied_first` / `yr_hollywood` / `yr_allied_finale`）：在 `battle.gd` 的 `setup()` 与 `country_block_reason()` 显式锁定非遭遇战国家为 `ally = "Americans"`、`enemy = "YuriCountry"`（含旧档兜底），彻底修复 ALL07 尤里兵营 `YABRCK` 因敌方残留遭遇战默认 `"Americans"` 触发 `YENGINEER` `ForbiddenHouses` 拦截“美国不可用”及尤里敌车逃生车组阵营错判的问题。
  - ALL02：补 `[CIVA]` 定义（500 血、`flak`、5 速、8 格视野、`DoublePistols`、非胆小）与 `[General] TotalAITeamCap=40,40,40` 敌军编队上限。
  - ALL07：在 `allied_finale_ai.gd` 补齐敌方分房科技上限（`Yuri2` TL11 可产 `YURIPR`，`YuriCountry`/`Yuri3` TL10 禁产 `YURIPR`），补齐 3 条第三房 `[[54,0],[11,11]]`（集结基地→区域警戒）驻防锚点语义；`minimap.gd` 对非好莱坞无免费雷达关显示更准确的 `雷达离线 · 需要雷达设施供电`。
  - SOV01：在 `battle_snapshot.gd` 与 `time_shift.gd` 补齐 `S01_F00E/P01E/P02E/P03E` 播片中途存读档与解除暂停自动续播（五关开场播片存读均已打通）。
  - SOV07：有头实机目测发现预置 4 架 `ORCA` 因未传 `producer` 且未置 `air_state = "parked"` 导致离坪，已修复为逐槽绑定停靠并复拍验证 4 架稳停西翼空指部四停机坪。
- **三关 23 组高差崖壁竖向拉伸纹理数学抗奇异核重烘**（`tools/bake_native_slopes.py`、`assets/maps/yr/yr_all02umd_bridge_ground.png`、`yr_all02umd_terrain.png`、`yr_sov07_terrain.png`、`yr_all07smd_terrain.png`）：
  - 定位根因：`bake_native_slopes.py` 竖向采样 `sy + 15*(x + y - rise)` 在崖壁邻格竖向对角高差 `c - a ≈ 2.0` 时导数退化为 0，单条扫描线被无限竖向拉长。
  - 在 `bake_native_slopes.py` 中仅对落入奇异带（`abs(2.0 - (c - a)) <= 0.45`）的非坡面非南岸崖壁格自适应按 `radius = 2, 3, 4` 拓宽平滑采样核，跳出奇异带且对全部健康崖壁、桥底与南岸保护区零扰动。
  - 基于 Steam 零售 `NEWURBAN` / `SNOW` / `TEMPERATE` TMP 重烘落盘：`yr_all02umd` 仅改 65 格（`bridge_hits=0`、`south_protected_hits=0`，11 组/48 格 → 0 review / 0 regression）、`yr_sov07` 仅改 62 格（`bridge_hits=0`，11 组/54 格 → 0 review / 0 regression）、`yr_all07smd` 仅改 4 格（`bridge_hits=0`，1 组/2 格 → 0 review / 0 regression）。

## 3. 测试方法与实测证据（无头隔离 + 授权有头同机位实景）

- Godot 4.7.2 无头导入：`Godot --headless --path . --import --quit-after 30` 退出码 0，无报错。
- 新增五关对等回归 `res://tests/five_mission_parity_regression.tscn`：
  - 主用例：**53/53 PASS**（0 失败，stderr 空）；
  - ALL07 跨进程存盘 `--seed-cold` / 冷读 `--cold`：**1/1 + 7/7 PASS**（验证冷读后 `FreeRadar=no`、分房扣费隔离、4 只 `POLARB`、原图 Smudge 层、NodeCount 在建建筑均保真）；
  - SOV01 播片中途存盘 `--seed-sov01-film` / 跨进程冷读 `--cold-sov01-film`：**2/2 + 3/3 PASS**；
  - 桥梁大编队与低桥水路深测 `--bridges-deep`：**11/11 PASS**（ALL02 全部 6 座高桥 × 3 辆灰熊坦克共 18 辆按玩家常规点击上下桥 6/6 全通，SOV07 低桥双向犀牛过桥 + 桥下水面连通全通）。
- 既有五关主线、分支、全量冷读断点与全图地形审计复跑：
  - `tests/allied_first_playable.tscn`：**30/30 PASS**；
  - `tests/hollywood_campaign.tscn --bridge-orders`：**14/14 PASS**；
  - `tests/head_games.tscn`：`--cloning-vats`（24/24）、`--sites`（`SITES_DONE 0`）、`--house-economy`（15/15）、`--routes`（13/13）全部 PASS；
  - `tests/allied_finale_playable.tscn`：主线 **105/105**、`--enemy-ai` **43/43**、`--ai-id-matrix` **25/25**、`--third-ai` **54/54**、`--parallel-construction` **66/66**、开场间隙冷读（`--seed-opening-gap` 5/5 + `--cold-opening-gap` 5/5）、空降飞行冷读（`--seed-opening-flight` 8/8 + `--cold-opening-flight` 4/4）、超武冷读（`--superweapons` 57/57 + `--cold-superweapons` 4/4）、AI 队列冷读（`--seed-ai-queue` 37/37 + `--cold-ai-queue` 4/4）**全部 PASS**；
  - `tests/country_regression.tscn`：**1597/1597 PASS**；
  - `tests/cg_collection.tscn --allied-finale-replay`：**30/30 PASS**；
  - `tools/check_native_terrain.py`：3 张重烘图全部 `review []`、`regression []`；
  - `tests/all_map_slope_audit.tscn`（重烘后复跑）：**50 张图（含 39 张零售原图）0 失败**。
- **授权有头实景采集与修前/修后同机位目测**（`tests/five_mission_visual_audit.tscn`，RTX 5060 Ti 2332×1312，隔离 APPDATA + `--campaign-test-no-autosave`）：
  - **23 组高差边缘贴图告警修前/修后同机位肉眼对比**：修前红框拼图（`.validation/five-mission-visual-20261130/grid_all02_1/2.png`、`grid_sov07_1/2.png`）与重烘后绿框拼图（`.validation/five-mission-visual-20261130-after/grid_all02_1/2_after.png`、`grid_sov07_1/2_after.png`）逐组同机位对照确认：好莱坞 11 组（水泥护壁与土崖 `A02_G07`）、盟军终关 1 组（`A07_G01` 雪崖）、首脑游戏 11 组（陡崖草地）竖向拉伸条纹已全部消除、表面颗粒过渡自然，且桥面/桥底零串改。
  - **新增实机特写全部肉眼验收通过**：`feat_all07_a07_f00e_subtitle.png`（片头中文字幕）、`feat_all07_freeradar_offline.png`（`雷达离线 · 需要雷达设施供电` + 原图 Smudge + 战场黄标）、`feat_all07_polarb_closeup.png`（雪岬 `POLARB` 白熊清晰显影含 2× 细节页与贴地阴影）、`feat_all02_slope_pitch.png`（坡上灰熊坦克自然抬仰 vs 平地水平对照）、`feat_sov07_west_4orca.png`（西翼空指部 4 架紫涂装 `ORCA` 一格一架停靠）、`feat_sov07_castle_smudge.png`、`feat_sov01_smudge.png`。
- 与本次修改无关的工作区既有未提交变动导致的旧测试偏移（核实未动其逻辑）：
  - `tests/time_shift.tscn` 主线 1324/1378（受工作区既有 `BattleClock.NORMAL_SCALE=4/3` 速度 3 改动影响）；
  - `tests/hollywood_campaign.tscn` 主线 2 项对白断言（受工作区既有 `hollywood_film.gd` 将 `xa2ev02`/`cevau54` 改走短片续播影响）；
  - `tests/head_games.tscn` 主线 3 项旧断言（受工作区既有 `yr_virus_cloud.gd` 延迟脉冲毒云及 `s07_second_column_left` 时序影响）。

## 4. 保留近似与后续可选跟进

- **刻意保留的既有设计/兼容项**：五关继续使用现行战争迷雾重遮机制（现有 22 处战役测试与清剿/探索逻辑强依赖）；SOV07 保留 `NACLON` 可占领特许；ALL01 `[Gattling]` 废节未强改；战役配乐保持现有 RA3 动态配乐；SOV07 夜色保持现有可读性提亮。
- **未验证/后续可选范围**：五关从头到尾人工长局自然游玩通关手感与混音听感留待实玩确认；旧“部分接线”状态机近似触发器如有需要可按单关另行推进。
