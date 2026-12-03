# 《红色警戒2：尤里的复仇》全量遭遇战地图移植交接（2026-12-03）

## 一、原图盘点与完整覆盖范围

以正版 Steam 安装目录 `C:\Program Files (x86)\Steam\steamapps\common\Command & Conquer Red Alert II` 内的 `missionsmd.pkt`（`langmd.mix`）、`multimd.mix` 及根目录 `*.yro` 为唯一事实源，完成《红色警戒2：尤里的复仇》官方全部独立遭遇战地图盘点：

- **全集总计 123 张独立官方遭遇战地图**：
  - 根目录 `*.yro` 官方追加地图包：**13 张**（此前已移植 12 张，本轮补齐最后 1 张 `SinkSwim.yro`《沉浮决战》）；
  - `missionsmd.pkt` (`multimd.mix`) 独立遭遇战地图：**110 张**（剔除 `cooperative` 合作战役 10 张，以及同名特殊模式变体 `duel` 11 张、`megawealth` 30 张；同时核验原版 RA2 `missions.pkt` 中未进 `missionsmd.pkt` 的 75 项全为 `C1M1A~C5M5C` 合作战役，无遗漏遭遇战图；根目录其余 24 张未移植 `.mmx` 在 `multimd.mix` 中均有对应尤复官方版 `X*.map`）：
    - 此前已移植 **22 张**（6 张来自 `multimd.mix` + 16 张来自同地形 `.mmx`）；
    - 本轮新增移植 **88 张**（73 张 `standard` + 15 张独立 `teamgame`/`navalwar`/`nukewar` 地图，包含《冰天雪地 Heck Freezes Over》《北极圈 Arctic Circle》《百慕大三角 Bermuda Triangle》《重游巴黎 Paris Revisited》《六级戒备 DEFCON 6》《马里布悬崖 Malibu Cliffs》《白令海峡 Bering Strait》《西伯利亚荒原 Siberian Wastes》《野生动物园 Wild Animal Park》《官方锦标赛 A/B/4P》等）。
- **本轮新增合计：89 张**（`TEMPERATE` 41、`SNOW` 24、`URBAN` 12、`DESERT` 6、`NEWURBAN` 6），移植后仓库尤复遭遇战地图总数由 34 张提升至 **123 张**（连同 6 张尤复战役图、50 张 RA3 遭遇战图、11 张自制/远征图，全仓 `SkirmishMaps.IDS = 182`、`NativeMaps.IDS = 173`）。

## 二、斜坡重投影与静态画面验收

- 全部 89 张新图按 `yr-map-porting` 规范执行 21 型四角高度斜坡重投影（共重烘 **80,477 个斜坡格**及城市道路斜坡邻接路缘，严格遵守普通遭遇战图不开启 `cliff_edges` 原则，保留原版锐利垂直岩壁）；
- 全部 45 张含桥新图均先重烘纯净无桥底图 `*_bridge_ground.png`，再叠加无损桥面帧生成 `*_terrain.png`，并同步导出 `*_bridge_atlas.png` 与 `*_bridges.json`；
- 全部 89 张新图 / 134 张地形与桥底 PNG 经 `tools/check_native_terrain.py` 扫描均为 **0 review / 0 regression**。

## 三、桥梁、高桥立体立交、混合图与天生预断高桥

逐桥盘点全部 45 张含桥新图（208 座有效桥跨、380 座维修小屋 `CABHUT`）：

1. **30 张新高桥图全部纳入 `NativeMaps.OVERPASS_IDS`**（使全仓 `OVERPASS_IDS` 由 9 张扩充至 **39 张**）：
   - 经逐桥头高差核查，全部 30 张新高桥图两岸悬崖均高出桥下水面/谷底 +4 格，统一使用平直高桥几何 `deck_rise = Vector2.ZERO` 与原版对称 3 车道（`lane in [-1, 0, +1]`）。
   - **补齐 6 大剧场全量 `Ovrps` / `Ovrpsb` 桥头 `tile_id`**：此前硬编码仅涵盖 `TEMPERATE` 部分编号；本轮核查全部 5 大涉及剧场 INI 后新增 `_is_high_bridge_head(theater, tile_id)`，完整覆盖 `Ovrps01..16`（`277..292`，`DESERT` 为 `249..264`）与各剧场木质高桥桥头 `Ovrpsb01..16`（`SNOW: 781..796`、`TEMPERATE: 821..836`、`NEWURBAN: 910..925`、`URBAN: 1017..1032`、`DESERT: 710..725`），彻底打通 `yr_xcarville`、`yr_frstbite`、`yr_xeb3` 等雪地木桥与城市/温带水泥桥全部桥头上桥入口。
2. **高桥 + 低桥混合图立体兼容**（`yr_xeb3`、`yr_xmp18s3`、`yr_xmp23t4`、`yr_xmp27t8`、`yr_xtn02s4` 5 张真实双桥型混合图，另 `yr_xdeadman` 含 3 处 0-sprite 低桥废旧占位格已自动剔除）：
   - `native_maps.gd` 连通分量按高桥/低桥分型分组（记录 `high_bridge_decks` / `low_bridge_decks`），3 车道展开仅作用于 `BRIDGE*` 高桥；
   - `hills_overpass.gd` 仅过滤并绘制高桥瓦片与高桥 span；
   - `ground.gd` 与 `native_bridge_art.gd`（新增 `draw_low_only` 模式）：底层加载 `*_bridge_ground.png`，高桥由 `overpass` 绘制在 `DepthLayers.BRIDGE_DECK (-3701)`，低桥由 `bridge_art` 仅贴 `LOBRDG*` 补丁在地面层绘制与动态更新断口；
   - `bridge_damage.gd` 的 `collapse_units()` 按当前被炸断 section 是否落于 `overpass.road` 分流结算（高桥按 `hollywood_on_deck` 坠毁 3 车道桥面并保护桥下舰船与陆军，混合图低桥按正常低桥坠毁陆军并释放航道）。
3. **天生预断高桥自动配对重建与修复**（6 张：`yr_xdeadman` 4 座、`yr_xmp02t2` 1 座、`yr_2peaks` 2 座、`yr_xmp09t3` 3 座、`yr_xyuriplot` 3 座、`yr_xmp33u4` 1 座无小屋装饰断桥）：
   - 在 `native_maps.gd` 中按原版残桥帧配对规则（沿桥轴由断边帧 `local 8` 扫描至相对断边帧 `local 7`）自动重建缺口桥格并标记进 `prebroken_bridge_cells` / `prebroken_bridge_spans`，在 `native_bridge_art.gd` 的 `overlay_key()` 中修复高桥残边帧（`7/8/16/17`）在修复后归位至完好帧 `:0`；
   - 开局精准还原原图断口与断边帧，带 `CABHUT` 的天生断高桥开局即可派工程师修复并在修通后恢复完整 3 车道通行与冷读档持久。
4. **天生预断低桥**（2 张：`yr_xmp31s2` 48 格、`yr_xtn04t2` 18 格）：复用既有 `LOBRDG27`/`LOBRDG28` 机制，开局阻断陆军、可修复并冷读档持久。
5. **斜向高桥 `CABHUT` 绑定半径修正**：`yr_xcarville`（1 座）、`yr_xnorest`（4 座）、`yr_austintx`（4 座）原图桥头维修小屋距高桥中心格恰好为 `5.00` 格；将 `native_maps.gd` `bind_bridge_huts()` 搜索半径由 `CELL * 4.0` 调整为 `CELL * 5.2`，全部 362 座有效带桥图维修小屋 100% 绑定。

## 四、实际修改入口

- 资产与数据：`iron_tide/data/maps/yr_*.json`、`iron_tide/data/maps/ore/yr_*.json`、`iron_tide/data/maps/yr_catalog.json`、`iron_tide/assets/maps/yr/yr_*_{terrain,preview,bridge_ground,bridge_atlas}.png`、`iron_tide/assets/maps/yr/yr_*_bridges.json`（新增 89 张图）。
- 核心代码：
  - `iron_tide/scripts/world/native_maps.gd`
  - `iron_tide/scripts/world/hills_overpass.gd`
  - `iron_tide/scripts/world/native_bridge_art.gd`
  - `iron_tide/scripts/world/ground.gd`
  - `iron_tide/scripts/world/bridge_damage.gd`
  - `iron_tide/scripts/world/skirmish_maps.gd`
  - `iron_tide/scripts/expedition/campaign.gd`（全部 89 张新图接入远征随机地图池 `Campaign.routes()`，全远征随机池扩充至 **178 张**：123 尤复 + 50 RA3 + 5 自制；按真实船厂安置实测精准校准 `NAVAL` 为 53 张可部署舰队新图，剔除 4 张岸线放不下船厂的图 `yr_xeb4`/`yr_xtower`/`yr_eastvsbest`/`yr_deathvalleygirl`）
  - `iron_tide/scripts/buildings/support_systems.gd`（修复中立间谍卫星/裂缝产生器在 `apply_intelligence()` 访问 `fog.visible_cells["neutral"]` 导致的字典越界报错）
- 测试与审计：
  - 新增 `iron_tide/tests/yr_all_skirmish_audit.tscn` & `iron_tide/tests/yr_all_skirmish_audit.gd`
  - 新增 `iron_tide/tests/yr_expedition_pool_audit.tscn` & `iron_tide/tests/yr_expedition_pool_audit.gd`
  - 修正 `iron_tide/tests/all_map_slope_audit.gd`（对既有 `.webp` 地形使用 `AssetIO.resolve_texture_path`）

## 五、测试方法与实测证据（Godot 4.7.2 无头隔离存档）

- 静态纹理检查：89 张新图（134 张 PNG）全部 **0 review / 0 regression**。
- 资源重导入：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` 退出码 0，129 张尤复 `_terrain.png.import` 全部就绪。
- `tests/all_map_slope_audit.tscn`：**190 / 190 地图（179 原生/移植图）0 失败（exit 0）**。
- `tests/yr_all_skirmish_audit.tscn`：**89 图 / 43 带桥图 / 30 高桥图 / 5 混合图 / 6 预断高桥图 / 2 预断低桥图 / 208 桥跨 / 380 小屋，3,136 / 3,136 PASS（0 失败，exit 0）**。
- `tests/yr_expedition_pool_audit.tscn`：**89 / 89 张新图均可在 4,096 种子下被远征随机路线 `Campaign.routes()` 自然抽到；实开局船厂部署与 `Campaign.NAVAL`（53 张）100% 精准一致；真实远征第 1 关 + 高压任务关（护送/据点/补给/研究/坚守）625 / 625 PASS，0 失败、0 SCRIPT ERROR（exit 0）**。
- 既有桥梁回归：
  - `tests/high_bridge_overpass_regression.tscn`：**93 / 93 PASS（exit 0）**；
  - `tests/bridge_indicator_regression.tscn`：**24 / 24 PASS（exit 0）**；
  - `tests/five_mission_parity_regression.tscn --bridges-deep`：**11 / 11 PASS（exit 0）**；
  - `tests/hills_bridge_layers.tscn`：**exit 0**；
  - `tests/hollywood_campaign.tscn --bridge-orders`：**exit 0**。

## 六、近似、已知差异与待验证范围

1. **原图 0 overlay 纯空水面建桥点（3 图 9 处）**：`yr_xmp03t4`（美国小镇，4 小屋）、`yr_xmp13s4`（蒙大拿非军事区，6 小屋）、`yr_nearoref`（远近矿区，8 小屋）在零售 `OverlayPack` 中无任何可破坏低桥格（原版靠两岸空地 `CABHUT` 动态凭空铺设全新低桥）；当前系统按既有 overlay 解析，这些小屋作为中性建筑保留不报错、不生成空气桥，待后续按需补齐原版“零残桥凭空造低桥”引擎能力。
2. **地表焦痕 `[Smudge]`**：89 张新图中有 14 张原图含 `[Smudge]` 节（如 `yr_manhatta` 361 处、`yr_xeb2` 426 处、`yr_turfwar` 137 处），本轮未额外导出独立 `_smudges.png` 叠加层，地形主体与可玩性不受影响，可按需后续批量补齐。
3. **有头实机画面**：本轮严格按规范使用无头模式与隔离存档验收，未开启有头窗口；新图大厅选图滚动、混合高/低桥与天生预断高桥修通瞬间的实机窗口画面待授权有头试玩目检。
