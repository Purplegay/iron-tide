# 开启 Auto W 战场大头热点优化交接手册（冻结基线：O212-clean · v0.37）

- **交接日期**：2026-12-02
- **当前冻结基线**：**`O212-clean`**（隔离源码 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source` 与生产仓库 `c:\Users\admin\IronTide\iron_tide` 已双向精准同步完成，26 套全量无头回归全绿，生产无头加载 `battle.tscn` `EC=0 / ERR_COUNT=0`）。
- **核心铁律**：
  1. **只扣真大头，大头打下去再扣新的大头**——只打 Native 1.5× `Top 15 Gameplay Self`、`Top 15 Inclusive` 与 `Top 10 单次尖峰（ms/call）`。
  2. **零降低 AI 频率/强度/画质/单位规模**，保留 `15 Hz` 物理目标、每渲染帧最多 `1` 物理步、尤复速度 4 基准节奏、`--include-auto-w`（`auto_w_disabled=False`）与隔离进程关闭自动存档。
  3. **同窗背靠背对账 + 探针归一化复核**：任何跨步缓存或高频路径改动，单帧 ABBA 通过后仍必须用 30s 动态满编 Native Profile 逐函数核验净收益，发现倒贴或成本转移子项必须当场剥离。
  4. **严禁触碰并行会话目录**：`scripts/warzone/`、`scripts/chronicles_tps/`、`scripts/expedition/`、`assets/ra2/`、`tests/warzone_*`、`scripts/world/allied_retail_script.gd`、`scripts/units/sparkcore_*`；`iron_tide/project.godot` 保持 `v0.37` 严禁自行升版本。
  5. **生产仓 `building.gd` 位掩码现状**：`_BSF_DISK_DRAIN := 1 << 11`、`_BSF_OVERLAY := 1 << 12`、`_BSF_FOG_VIS := 1 << 13`（隔离仓为 `1 << 11` / `1 << 12`，下一批若新增位注意避让）。

---

## 一、当前冻结基线 `O212-clean` 实测快照（白天窗 `otherCPU 22.3%–30.4%`）

| 场次 | FPS | P50 | P95 | P99 | 慢帧 | 物理步 / 模拟 | Logic Mean / P95 | `otherCPU` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **Release 1.5×** | **31.02** | **28.72 ms** | **58.04 ms** | 72.53 ms | 49.0% | 450 步 / 90.12 s | 26.88 / 32.52 ms | 22.3% |
| **Release 1.0×** | **33.96** | **22.62 ms** | **56.76 ms** | 69.57 ms | 60.7% | 450 步 / 60.09 s | 27.01 / 33.29 ms | 30.4% |
| **Native 1.5×** | **12.30** | 81.81 ms | **114.81 ms** | 141.01 ms | 95.4% | 352 步 / 70.30 s | 39.80 / 51.63 ms | 25.5% |

- **Gameplay Self 总耗时（Native 1.5×）**：`20,969.7 ms / 352 步 = 59.57 ms/step`（按同窗 4 探针 `1.021` 归一化为 `58.35 ms/step`，较同窗 `O207-clean` `59.71 ms/step` 实降 **−2.3%**，4 大宏观入口全线转负：`Unit._physics_process −2.6%`、`Unit._draw −4.6%`、`Building._draw −1.3%`、`Building._process −0.5%`）。

---

## 二、`O212-clean` 最新大头热点榜（第三十九批 `O213–O217` 唯一依据）

### 2.1 Top 20 Gameplay Self 热点（共 `20,969.7 ms`）
1. `Unit._physics_process`：`1,564.5 ms` self（**7.5%**）/ `13,190.5 ms` incl / `121,734` calls
2. `FogOfWar.rebuild`：`593.8 ms` self（**2.8%**）/ **`2,486.9 ms` incl（11.9%）** / `168` calls / **`14.80 ms/c` Top 1 尖峰**
3. `Building._process`：`570.9 ms` self（**2.7%**）/ `2,493.3 ms` incl / `110,901` calls
4. `Battle._draw_hp_overlay`：`547.3 ms` self（**2.6%**）/ **`1,396.1 ms` incl** / `369` calls / `3.78 ms/c`
5. `Unit._refresh_target`：`443.9 ms` self（**2.1%**）/ **`1,606.7 ms` incl（7.7%）** / `38,656` calls
6. `Unit._fire_shot`：`441.7 ms` self（**2.1%**）/ `810.4 ms` incl / `1,014` calls
7. `Unit._slide_across_bridge_layers`：`411.1 ms` self（**2.0%**）/ `508.6 ms` incl / `23,644` calls
8. `FogOfWar.SightBatch.rasterize`：`335.9 ms` self（**1.6%**）/ `351.2 ms` incl / `336` calls
9. `Battle.actor_visible_to_slot`：`324.9 ms` self（**1.5%**）/ `385.6 ms` incl / `112,672` calls
10. `Unit._sync_special_flags`：`261.0 ms` self（**1.2%**）/ `269.6 ms` incl / `139,230` calls
11. `MiniMap._draw`：`223.0 ms` self（**1.1%**）/ `316.3 ms` incl / `105` calls
12. `Battle._update_depth_order`：`222.3 ms` self（**1.1%**）/ `280.2 ms` incl / `369` calls
13. `FogOfWar._publish_combat_sight`：`211.1 ms` self（**1.0%**）/ `509.0 ms` incl / `193` calls
14. `HeldSightLeases.expire`：`197.8 ms` self（**0.9%**）/ `300.2 ms` incl / `652` calls
15. `ShpDetail.draw`：`195.7 ms` self（**0.9%**）/ `518.5 ms` incl / `68,108` calls
16. `UnitSelectionOutline.begin_known`：`190.5 ms` self（**0.9%**）/ `204.0 ms` incl / `33,886` calls
17. `FogOfWar._apply_live_masks`：`185.8 ms` self（**0.9%**）/ `189.6 ms` incl / `168` calls
18. `Unit._tick_skills`：`185.4 ms` self（**0.9%**）/ `523.0 ms` incl / `113,340` calls
19. `FogOfWar.VacatedScratch.raster_vacated`：`184.6 ms` self（**0.9%**）/ `192.2 ms` incl / `12,235` calls
20. `UnitSelectionOutline.capture_active`：`182.2 ms` self（**0.9%**）/ `184.7 ms` incl / `58,148` calls

### 2.2 Top 10 单次尖峰（`calls ≥ 3`，排除 `_process`/`_physics_process`）
1. `FogOfWar.rebuild`：**`14.80 ms/c`**（`2,486.9 ms` / 168 calls）
2. `SkirmishEconomy.placement`：**`10.89 ms/c`**（`228.7 ms` / 21 calls）
3. `BridgeDamage.restore`：**`9.73 ms/c`**（`126.5 ms` / 13 calls）
4. `Building._die`：**`7.39 ms/c`**（`22.2 ms` / 3 calls）
5. `BuildingCrew.eject`：**`6.69 ms/c`**（`20.1 ms` / 3 calls）
6. `Battle._flush_path_refresh`：**`6.34 ms/c`**（`19.0 ms` / 3 calls）
7. `HouseAI._manage_base`：**`6.28 ms/c`**（`885.1 ms` / 141 calls）
8. `Battle._refresh_pathing`：**`6.12 ms/c`**（`97.9 ms` / 16 calls）
9. `HouseAI.run_decisions`：**`5.64 ms/c`**（`1,579.1 ms` / 280 calls）
10. `PathService.rebuild_terrain`：**`5.31 ms/c`**（`84.9 ms` / 16 calls）

---

## 三、累计判退禁区（严禁原样重做）

- **第三十七批 6 条禁区**（详见 `O207` 手册）：`VacatedScratch` 去 `sqrt`、`SightBatch.settled_mask` 全队常驻合图、`HeldSightLeases` 改 `PackedInt32Array`、`Unit._physics_process` 顶部内联 `_sync_special_flags`、17 项大 `if` 静态快退、`Unit._fire_shot`/`UnitStatus` 额外分支。
- **第三十八批新增 3 条禁区**：
  7. **`Unit._refresh_target()` 内置 `can_pre_fog` 前置迷雾查表与 `contacts.is_empty()` 空数组分支**：近距接触目标 95%+ 本在视野内且 `contacts` 极少为空，增加变量和分支反而慢 `+3.61% ~ +5.01%`。
  8. **`LocalTraffic.can_settle()` 用 64px GDScript 细网格替换 C++ BVH `intersect_shape`**：`136px` 半径扫描 25 格在 GDScript 循环过滤比物理引擎 C++ 查询慢 `+47.78%` 且有边界差异。
  9. **`ShpDetail.draw` + `RA2Art.begin_detail_draw` 单文件缓存 `_shp_last_file`**：单位/建筑多层（阴影/车身/炮塔/炮管）频繁切换图集，30s 动态实战反亏 `+14.3% / +17.9%` 并拖涨 `Unit._draw` / `Building._draw`。

---

## 四、第三十九批（`O213–O217`）纯大头攻坚建议（直击 1× 60 FPS / 1.5× P95 ≤ 33.33 ms 缺口）

1. **O213 · `FogOfWar` 深度重构（`2,486.9 ms` Incl / `14.80 ms/c` Top 1 尖峰，占全帧最大单点卡顿！）**
   - 核查 `rebuild` self `593.8 ms` + `SightBatch.rasterize` `335.9 ms` + `_publish_combat_sight` `509.0 ms` + `HeldSightLeases.expire` `300.2 ms` + `VacatedScratch` `192.2 ms` + `_apply_live_masks` `189.6 ms`：
   - 重点突破方向：将 `SightBatch.rasterize` 与 `_apply_live_masks` 中按格逐字节写入的 GDScript 循环，改为**预烘焙圆形行跨度表（span table）+ `Image` / `PackedByteArray` 按行块批量填充或 C++ `Image.blit_rect_mask`（利用已验证超快的原生图像位块操作替代 GDScript 嵌套循环！）**，直接把 `14.80 ms/c` 压到 `< 6 ms/c`！
2. **O214 · `Battle._draw_hp_overlay`（`1,396.1 ms` Incl / `547.3 ms` Self）+ `Unit._draw_ra2_sprite_uncached`（`793 ms` Incl）**
   - 诊断为什么 `Battle._draw_hp_overlay` 仍在 369 帧花了 `1,396 ms`（`3.78 ms/c`）：逐层归因每个 `draw_rect` / 屏幕裁切 / 护盾/弹药/选框子调用，合并 `MultiMesh` 或减少冗余 `CanvasItem` 绘制指令；查清 14,889 次 `_draw_ra2_sprite_uncached` 为什么未命中缓存。
3. **O215 · `Unit._process_harvester`（`1,070.2 ms` Incl）+ `Projectile._explode`（`770.2 ms` Incl）+ `Unit._fire_shot`（`810.4 ms` Incl / `441.7 ms` Self）**
   - 采矿车逻辑居然高达 `1,070 ms`（Top 15 Incl！）——从未动过的巨大处女地！立刻做调用链归因（找矿/寻路/排泊/卸矿），以及查清 `Unit._fire_shot` 1,014 次调用为何 Self 高达 `441.7 ms`（`435 us/c`——必定有隐藏的 `ResourceLoader` / 节点创建 / 音效实例化尖峰！）。
4. **O216 · `HouseAI.run_decisions` 剩余 `1,579 ms` + `SkirmishEconomy.placement` 剩余 `10.89 ms/c` 尖峰**
   - 查清为什么 `SkirmishEconomy.placement` 在单帧 ABBA 降了 78%，但 30s 实战里仍有 21 次 `10.89 ms/c`（一定是其中某步 `build_spot_ok` / `_point_cloud` / `known_ore` 在特定矿区密集时仍命中了大量合法点！归因后把 `build_spot_ok` 的地形/建筑粗筛也提前）。
5. **O217 · `Unit._refresh_target`（`1,606.7 ms` Incl）+ `BattleNeighborhood._ensure_team_sync()` 字典深比较**
   - 消灭 `BattleNeighborhood._ensure_team_sync()` 每次查询做的 `Dictionary == Dictionary` 全键深比较（改用 `BattleRequest` 整型版本号 `_house_teams_rev`），并继续沿「目标选择 → 邻域查询 → 合法性 → 开火」链路拆解 `target_contacts_opponents` 与 `Unit._tick_skills`（`523 ms` Incl）。
