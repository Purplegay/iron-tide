# 桥梁、立体立交与桥下遮挡指南

## 1. 移植前逐桥盘点清单

每次新增或升级带桥零售地图，先用脚本解析 `data/maps/<id>.json` 的 `bridges` 与 `cells`，逐座列出：
1. **桥型分类**：
   - 高桥：`BRIDGE1`/`BRIDGE2`（水泥高桥，1 纵 2 横）、`BRIDGEB1`/`BRIDGEB2`（木质高桥，1 纵 2 横），原生宽度为 3 车道；
   - 低桥：`LOBRDG01..28`（贴水低桥，阻断桥下深水航道，仅走地面，不接入 `overpass`）。
2. **车道横向偏移与桥头验证**：
   - 沿桥垂直方向打印两端桥头 `lane in (-2, -1, 0, +1, +2)` 的 `(tile_class, elevation, tile_id)`；
   - 常规高桥（`yr_hills` 及全仓 7 张跨水高桥图）均为对称三车道 `lane in (-1, 0, +1)`，桥头为 `tile_class == 11`（道路），`tile_id` 集合为水泥 `[278, 279, 281, 282, 283]`、木桥 `[821, 822, 823, 824, 826]`；好莱坞 `yr_all02umd` 为 `lane in (-2, -1, 0)`、`tile_id in [277, 279]`。
3. **桥下地形与高差**：
   - 区分“桥头与桥下地面同需爬坡抬升的陆地立交”（`yr_all02umd`、`yr_hills`）与“两岸悬崖本身已高出桥下水面/陆地 +4 格的平直高桥”（`yr_amazon`/`yr_bayopigs`/`yr_grinder`/`yr_pacific`/`yr_potomac`/`yr_seaofiso`/`yr_unrepent`）；
   - 记录桥下是否存在可通行陆地（如 `yr_seaofiso` 岸边 9 格沙滩/陆地）或共用单格中墩（如 `yr_unrepent` 两段高桥共用的 `tile_id=283` 桥墩）。
4. **维修小屋与断桥**：确认两端 `CABHUT` 维修小屋坐标与 `bridge_span` 绑定。

## 2. 接入 `NativeMaps.OVERPASS_IDS` 规范

1. **`scripts/world/native_maps.gd`**：
   - 将高桥图 ID 加入 `OVERPASS_IDS`；
   - 自动展开 3 车道 `deck_anchors`、将边道同步写入 `bridge_base` 与 `bridge_section_by_cell`（保持旧 `bridge_decks` 键值不变，兼容既有存档断桥状态），并在 `mask` 上打开陆行位 `1 | (mask[index] & 2)`；
   - 全部 `bridge_base` 与 `deck_entries` 写入 `bridge_cell_mask`，保证普通斜坡边规则自动放行桥头衔接。
2. **`scripts/world/ground.gd`**：
   - `native_id in maps.OVERPASS_IDS` 时底层加载 `*_bridge_ground.png`，并挂载 `hollywood_overpass.gd`（仅 `yr_all02umd`）或通用 `hills_overpass.gd`（其余全部高桥图，绘制在 `DepthLayers.BRIDGE_DECK = -3701`）。
3. **`scripts/world/hills_overpass.gd` 通用要点**：
   - 纹理过滤使用 `key.begins_with("BRIDGE")`，同时涵盖水泥桥 `BRIDGE1/2` 与木桥 `BRIDGEB1/2`（含断桥边缘帧 `:7`/`:8`）；
   - **`deck_rise` 几何分流**：
     - `yr_hills` 使用 `deck_rise = RISE`（`Vector2(1.5, -1.5) * CELL`，3 格渐升爬坡）；
     - 两岸悬崖已 +4 格高差的跨水高桥使用 `deck_rise = Vector2.ZERO`：**直绘完整 192×192 SHP**（零变形、零驼背拱起、渲染快 16 倍），`pick_deck()` 退化为 O(1) 格查询，`Unit.bridge_contact_offset()` 读取 `overpass.deck_rise` 使车身/阴影/选中角标 100% 贴合直桥；
   - **共用单格中墩**（`road.has(bank + axis) and road.has(bank - axis)`）：
     - `record_move()` 中遇到中墩时不受 `hollywood_street_goal` 禁止再上桥的限制，保证跨双段桥连续直穿不掉桥；
     - `bank_paths()` 遇到中墩时路径终点停在中墩中心 `mouth`，不向外多延 2 格落到邻桥桥面上；
   - **桥面/桥下排序 `sort_unit()`**：
     - 已持 `hollywood_on_deck` 且仍在完好 `road` → `z_index = maxi(z_index, BRIDGE_DECK + 1)`，`return false`；
     - 纯陆地单位直接刷新在纯水上方的完好高桥格（`(bridge_base[cell] & 1) == 0`）→ 自动识别为桥面层（不能在水底），置 `hollywood_on_deck = true` 并 `return false`；
     - 舰船位于断桥缺口 `gaps` 正下方 → 露天水面，直接 `return false`（不残留遮挡提示）；
     - 其余落入完整桥面投影下的舰船或桥下陆军 → `z_index = BRIDGE_DECK - 1`，`return true`（显示原版 `BEHIND` 四箭头）。

## 3. 桥下深度与遮挡的两条硬铁律

1. **舰船深度绝不二次套用 `u.z_index`**（`scripts/world/battle.gd`）：
   - `DepthLayers` 顺序：`GROUND (-4000) < WATER (-3900) < BRIDGE_DECK (-3701) < 地面实体 [1..3801]`。
   - `overpass.sort_unit(u)` 会先将桥下单位压到 `BRIDGE_DECK - 1 (-3702)`；随后计算桥下舰船层级时**必须用本帧原始正深度 `z`**（`DepthLayers.WATER + 1 + int(z / 24)` ≈ `-3899 ~ -3740`），绝不可写 `int(u.z_index / 24)`，否则 `-3900 + 1 + (-3702/24) = -4053 < GROUND (-4000)`，舰船会直接消失在地面背面！
2. **有 `overpass` 时不得用 1 格宽 `near_deck` 覆写 `BEHIND` 提示**：
   - `path_service.near_deck(u.position)` 只覆 1 格宽旧中心带；在 3 车道立体高桥上，舰船航行于 `-1`/`+1` 外侧车道正下方时，`overpass.sort_unit(u)` 已按完整 3 车道与断口给出精确遮挡结果，仅当 `overpass == null` 时才回退 `path_service.near_deck(u.position)`。
3. **断桥坍塌保护桥下单位**（`scripts/world/bridge_damage.gd`）：
   - 所有 `world.ground.overpass != null` 的地图统一按 `unit.special.has("hollywood_on_deck") and section_at(world, unit.position) == span` 结算坠毁，确保 3 车道桥面全覆盖且桥下舰船与桥下陆军 100% 存活。

## 4. 验收门槛（无头 + 有头）

- **全图桥跨无头回归**：
  - `tests/high_bridge_overpass_regression.tscn`（覆盖 7 张高桥遭遇战图 21 座高桥：3 车道逐格上桥/反投影/下桥、3 车灰熊编队常规点击上下桥、驱逐舰穿桥底 `GROUND < ship_z < BRIDGE_DECK` 与 `BEHIND` 显隐、`yr_seaofiso` 桥下陆军穿行、`yr_unrepent` 共用中墩连续直穿、断桥坍塌与修复）；
  - `tests/bridge_indicator_regression.tscn`（原版 + 扩展双模式 24/24）；
  - `tests/hills_bridge_layers.tscn`（丘陵爬坡高桥）；
  - `tests/hollywood_campaign.tscn --bridge-orders` 与 `tests/five_mission_parity_regression.tscn --bridges-deep`（好莱坞全 6 座高桥 3 车大编队 + SOV07 低桥双向过桥与桥下水路）；
  - `tests/all_map_slope_audit.tscn`（确认全部 `OVERPASS_IDS` 地图加载 `*_bridge_ground.png` 且 `overpass != null`）。
- **授权有头实机目测**：
  - 同屏摆放「桥上 3 辆坦克并排 + 桥腹正下方 1 艘舰船 + 桥沿半探出桥洞 1 艘舰船（+ 桥下陆地坦克如有）」；
  - 肉眼核对 4 点：① 桥面笔直严丝合缝贴合两岸桥头与中墩（无驼背错位）；② 3 辆坦克并排压在桥面上方、阴影与角标接地；③ 桥沿舰船半截船艏露在桥外、后半截真被桥面遮挡；④ 3 车道全宽桥腹下的舰船与桥下陆军清晰透出原版 `BEHIND` 四箭头。
