---
name: yr-map-porting
description: 在 Iron Tide 中移植、重烘、修复或验收《红色警戒2：尤里的复仇》零售地图（战役图与遭遇战/远征图）。覆盖六大剧场 TMP/PAL 提取、21 型斜坡四角高度重投影、崖壁竖向拉伸奇异带消除、带桥图逐像素保桥、高桥 3 车道立体分层与桥下舰船/陆军遮挡、断桥修复、地表焦痕 `[Smudge]`、普通斜坡立体通行/俯仰/通视，以及无头与有头同机位验收。
---

# 尤复地图移植（地形 · 斜坡 · 桥梁 · 焦痕）

涉及移植或一致性复核时，结合[跨游戏迁移审计](../game-porting-audit/SKILL.md)。从地图和剧场出发，核对局部覆盖、地块、调色板与桥梁状态，分别验证绘制及寻路。

以《红色警戒2：尤里的复仇》零售原图（`IsoMapPack5`、剧场 TMP 子块与调色板、`OverlayPack` 桥面、原图 `[Smudge]`）为唯一事实源。地图迁移必须同时验**静态贴图、运行时几何/通行、断桥/修复与真实战场画面**，禁止仅凭零告警或格表计数冒充视觉通过。

## 1. 开工必读与资料分工

1. 从含 `project.godot` 的工程根读取 `AGENTS.md`，并按本轮主题查对应交接：
   - 斜坡与地形重烘：`docs/memory/YR_SLOPE_PORTING.md`、`docs/memory/TERRAIN_PORT_GATE.md`、`docs/memory/SESSION_2026-11-30_ALL_MAP_SLOPE_AUDIT.md`
   - 桥梁与立体立交：`docs/memory/BRIDGE_PORTING.md`、`docs/memory/SESSION_2026-11-25_NATIVE_BRIDGE_SLOPE_AUDIT.md`
   - 涉及战役事件/AI/预置/房色时，同时加载 `yr-campaign-porting`（`docs/skills/yr-campaign-porting/SKILL.md`）。
2. 按专题查阅本技能参考文档：

| 任务场景 | 参考文档 |
|---|---|
| 剧场 TMP 提取、21 型斜坡重投影、崖壁竖向拉伸消除、带桥保桥、`[Smudge]` 与普通斜坡立体机制 | [斜坡、地形重烘与焦痕指南](references/slopes-and-terrain.md) |
| 高桥/低桥逐座清点、3 车道展开、平直高桥 vs 爬坡立交、共用中墩、桥下舰船/陆军遮挡与断桥修复 | [桥梁、立体立交与遮挡指南](references/bridges-and-overpass.md) |

## 2. 标准作业流（新图移植 / 既有图重烘）

### 第一步：原图取证与逐桥逐坡建账
- 确认 Steam 零售容器（`mapsmd03.mix`、`multimd.mix`、`.yro`/`.mmx`）、SHA-256、剧场（`TEMPERATE`/`SNOW`/`URBAN`/`NEWURBAN`/`DESERT`/`LUNAR`）、可玩边界裁剪。
- **逐座清点全部桥梁**：按 `data/maps/<id>.json` 的 `bridges` 分组统计每座桥的桥型（高桥 `BRIDGE1/2/B1/B2` vs 低桥 `LOBRDG*`）、方向（H/V）、跨长、两端桥头格（`lane in -2..+2` 的 `tile_class`、`elevation`、`tile_id`）、桥下地形与高差、是否存在共用单格中墩（如 `yr_unrepent`）及断桥维修小屋。
- **统计斜坡与高差**：统计 `ramp > 0` 坡格数、高差 `≥2` 的陡崖格与奇异带（`c - a ≈ 2.0`）候选格。

### 第二步：地形斜坡重投影与零告警门槛
- 提取对应剧场原版 TMP 与 `iso*.pal`（可复用 `ra2pipe/native_map_source.mjs`），使用 `tools/bake_native_slopes.py` 对斜坡与路缘做四角高度重投影。
- **核心分流铁律（切忌一刀切！）**：
  - **斜坡（`ramp > 0`）+ 道路斜坡邻接平地（`road_edges`）**：全仓所有含坡零售图都必须按原版 21 型 `corners[ramp]` 重投影，彻底消除旧平面图斜坡与红砖路缘错位。
  - **崖壁邻格重采样（`cliff_edges`）**：**只用于确实存在崖壁拼缝且经逐组目测验证的特定战役图**（`yr_all01umd`/`yr_all02umd`/`yr_all07smd`/`yr_sov07`），并启用奇异带（`abs(2.0 - (c - a)) <= 0.45`）自适应多半径平滑核（`radius = 2, 3, 4`）消除单扫描线竖向拉伸；**普通遭遇战/远征图严禁开启 `cliff_edges`**，否则原本锐利的垂直岩壁会被 5×5 平均压扁或在崖旁草地产生低于 80% 检测阈值的竖向拉丝（血泪教训：`yr_shrapnel`、`yr_hills`）。
  - **带桥图逐像素保桥**：对任何含 `_bridge_ground.png` 的地图，先对 `_bridge_ground.png` 重烘，再用旧图差分掩码（`old_terrain != old_bridge_ground`）把原桥面像素无损叠回生成新的 `_terrain.png`，确保桥面 0 擦除、桥底同步升级。
- **地表焦痕 `[Smudge]`**：战役或原图含 `[Smudge]` 节时，用 `tools/export_campaign_smudges.mjs` 导出叠加层并挂在 `Ground` 之上（带读档防重校验）。

### 第三步：高桥 3 车道立体立交接入
- 含高桥（`BRIDGE1/2/B1/B2`）的零售地图统一纳入 `NativeMaps.OVERPASS_IDS`：
  - `Ground` 底层加载 `*_bridge_ground.png`，高桥精灵独立绘制在 `DepthLayers.BRIDGE_DECK (-3701)`；
  - `NativeMaps` 自动展开原版对称 3 车道（`yr_all02umd` 为 `-2,-1,0`，其余全部高桥图为 `-1,0,+1`）并收录全部 3 车道桥头 `deck_entries`（同时写入 `bridge_cell_mask` 使斜坡通行边规则自动放行桥面/桥头衔接）；
  - **平直跨水高桥 vs 爬坡立交**：两岸悬崖原图已高出水面 +4 格的跨水高桥采用 `deck_rise = Vector2.ZERO`（直绘完整 192×192 SHP、O(1) 精准点选、与桥头/中墩严丝合缝，避免出现“大驼背拱桥”）；仅桥头需爬坡抬升的立交（`yr_all02umd`、`yr_hills`）使用 `RISE = Vector2(1.5, -1.5) * CELL`；
  - **共用单格中墩**（如 `yr_unrepent` 两段高桥夹单格 `tile_id=283`）：`record_move()` 对两侧都是 `road` 的中墩豁免 `hollywood_street_goal` 拦截，`bank_paths()` 终点停在中墩中心不向外延 2 格；
  - **桥下深度与遮挡铁律**：
    - 桥下舰船计算 `z_index` 必须基于原始正深度 `z`（`DepthLayers.WATER + 1 + int(z / 24)`，恒落在 `GROUND (-4000) < ship_z < BRIDGE_DECK (-3701)`），**严禁**二次套用已被 `overpass.sort_unit` 改写为 `-3702` 的 `u.z_index`（否则算成 `-4053 < GROUND` 导致船沉地球背面）；
    - 有 `overpass` 时，`occluded_by_bridge`（原版 `BEHIND` 四箭头）由 `overpass.sort_unit()` 按完整 3 车道桥面及 `gaps` 断口唯一裁定，**严禁**再用旧 1 格宽 `path_service.near_deck(u.position)` 覆写外侧车道下的舰船；
    - 断桥坍塌统一走 `world.ground.overpass != null` 分支，精确坠毁 3 车道桥面 `hollywood_on_deck` 单位，保护桥下舰船与陆军存活。

### 第四步：普通斜坡立体机制（全图自动生效）
- 只要零售地图注册进 `NativeMaps`，以下能力自动生效，验收时需同步抽测：
  - `NativeMaps.slope_edge_passable()` + `PathService` 峭壁缝守卫（严禁单位抄近路穿崖缝，桥格自动放行）；
  - `Unit.slope_pose()` 21 型坡面法向载具爬坡俯仰（平地与桥面零开销）；
  - `Unit._cliff_blocks_weapon()` 2 级高差非桥实体崖壁直射通视阻断（空军/防空/高抛/导弹/心灵豁免）。

## 3. 验收红线（缺一不可）

1. **静态工具零告警**：`tools/check_native_terrain.py` 对目标图实际加载的 `_terrain.png` 与 `_bridge_ground.png` 均报 `review []`、`regression []`。
2. **资源重导入与全图斜坡审计**：`Godot --headless --path . --import --quit-after 60` 退出码 0；`tests/all_map_slope_audit.tscn` 全图 `failures=0`。
3. **隔离无头实车/实船回归**（独立临时 `APPDATA` + `--campaign-test-no-autosave`，严禁触碰玩家存档）：
   - 必跑：`tests/high_bridge_overpass_regression.tscn`、`tests/bridge_indicator_regression.tscn`、`tests/hills_bridge_layers.tscn`、`tests/hollywood_campaign.tscn --bridge-orders`、`tests/five_mission_parity_regression.tscn`（含 `--bridges-deep`）；
   - 新增高桥图须覆盖：全部桥跨 3 车道逐格上桥/反投影/下桥、3 车编队常规点击过桥、桥下舰船 `GROUND < z < BRIDGE_DECK` 与 `BEHIND` 显隐、桥下陆地（如有）、共用中墩（如有）、断桥坍塌与修复恢复。
4. **授权有头实机肉眼目测（最易抓出亚阈值拉丝、拱桥畸变与船沉底！）**：
   - 开有头窗口前先获用户授权，截图留样至 `.validation/<专题>-<日期>/`（不进 Git）；
   - 至少做三类肉眼核查：**修前/修后同机位对比**（查崖壁是否被 `cliff_edges` 压扁或产生亚阈值拉丝）、**桥头与中墩严丝合缝检查**（查高桥是否笔直贴合无驼背）、**桥上 3 车并排 + 桥下舰船半探出桥洞实拍**（查船身确实压在桥下且全 3 车道宽透出 `BEHIND` 四箭头）。
5. **交接与日记同步**：更新 `docs/memory/YR_SLOPE_PORTING.md` / `BRIDGE_PORTING.md` 或新建 `SESSION_*.md`，玩家可感知改动同步仓库根 `docs/CHANGELOG.md`（不自行升版）与 `README.md`。
