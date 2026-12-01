# 开启 Auto W 主干优化第十八批（O93 + O95–O98，5 项合入 / 1 项判退）

> 日期：2026-12-01  
> 基准与隔离环境：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\`（对比基线 `O92-clean`，统一开启 Auto W `--include-auto-w`，核验 `auto_w_disabled=false`；测试进程关闭普通对局自动存档与远征定时检查点）  
> 测试档：6 房湖岛满编基准档（343 活单位 / 300 活建筑 / 5 AI）  
> 生产仓库同步状态：已同步至 `c:\Users\admin\IronTide\iron_tide\`（保留生产版独有逻辑，未触碰 `scripts/warzone/`）

---

## 1. 本批合入与判退清单

### 1.1 已合入（5 项，全部 0 差异且零 `_sync_special_flags` 成本转移）

1. **O93：`FogOfWar._hold_vacated_scouts` + `SightBatch.raster_vacated_bytes` 复用 `PackedByteArray` 直接去重收集索引**
   - 改动文件：`scripts/world/fog_of_war.gd`
   - 机制：移动单位每 0.2s 仅移动 ~0.5 迷雾格，空出的新月区每行仅 1–2 像素宽；改为复用每队 `PackedByteArray`（`_vacated_byte_pool`）在 `SightBatch.raster_vacated_bytes` 中写入并直接收集去重索引，用完仅按索引清零，彻底消灭 `Image.fill_rect`、`Image.get_data()` 拷贝 25KB 与 `bytes.find(255)` 扫描；同队租约更新改 `var prev_d = held.get(i)` 避免重复传默认浮点。保留原 `SightBatch.raster_vacated` 静态签名兼容外部调用。
   - 满编同进程 ABBA（40 移动单位）：`6,129 → 5,499 µs`（**−10.3%**，`diffs = 0`）。

2. **O95：`MiniMap._refresh_ore_marks` 解耦空间聚类与 `seen` 刷新**
   - 改动文件：`scripts/ui/minimap.gd`
   - 机制：在 `_refresh_ore_marks` 中新增 `_ore_source_mark` 与 `_ore_active_indices`；当 `_ore_sources` 与 `projection` 未变且矿格参与聚类集合（`st != 0`）未变、仅在灰雾（`st = 1`）与可见（`st = 2`）之间切换时，直接跳过整段 `signature` 构造、`projection * point`、`bins` 3×3 邻域 `distance_squared_to` 聚类，仅 O(active) 刷新各圆点的 `seen` 状态。
   - 满编同进程 ABBA（1,006 矿格 / 665 活跃 / 83 圆点）：`27,410 → 624 µs`（**−97.7% / 44×**，`diffs = 0`）。

3. **O96：`ShieldReadout.summary(unit, false)` 与 `Unit.draw_hp_bar` / `Building.draw_hp_bar` 只读 `_SF_SHIELD` 位掩码短路**
   - 改动文件：`scripts/units/unit.gd`、`scripts/ui/shield_readout.gd`、`scripts/buildings/building.gd`
   - 机制：在 `Unit._SPECIAL_KEY_FLAGS` 新增 `_SF_SHIELD := 1 << 13`（覆盖全部 14 个护盾/防护/残骸键），在 `ShieldReadout.summary(..., false)` 与 `Unit.draw_hp_bar` 中只读检查 `_special_keys_snap.size() == s.size() and (_special_flags & _SF_SHIELD) == 0`（0 新增 `_sync_special_flags` 调用），无盾单位直接跳过 `ShieldReadout.summary` 与 `unit_shield_visual.sync`；`Building.draw_hp_bar` 对空 `special` 或无铁幕/力场的 `ally` 建筑直接跳过 `ShieldReadout.summary`。
   - 满编同进程 ABBA（345 单位）：`15,303 → 11,928 µs`（**−22.1%**，`diffs = 0`）。

4. **O97：`FogOfWar.rebuild` 单位 7 键只读 `_SF_FOG_REBUILD` 守卫与建筑超武/单键 `brutal_shield` 守卫**
   - 改动文件：`scripts/units/unit.gd`、`scripts/world/fog_of_war.gd`
   - 机制：新增 `_SF_FOG_REBUILD := 1 << 12`（覆盖 `contact_left`、`ivan_bomb`、`reed_watch`、`expansion_temporary`、`spy_photo`、`parasite`、`squid`），`FogOfWar.rebuild` 对 343 单位只读检查 `_special_keys_snap.size() == sp.size()` 跳过 7 次 `sp.has`（0 新增 `_sync_special_flags` 调用）；对 300 建筑前置 `not building.superweapon.is_empty()` 跳过非超武建筑 `broadcasts_superweapon()`，并跳过单键 `brutal_shield` 的 4 次 `sp.has`。
   - 满编同进程 ABBA（645 实体）：`22,167 → 13,838 µs`（**−37.6%**，`diffs = 0`）。

5. **O98：`shp_detail.gd` `Rect2` 直查表与 `TemporalVisual._active_ids` 超时空残影门控**
   - 改动文件：`scripts/core/shp_detail.gd`
   - 机制：在 `manifest()` 同步构建 `lookup_rect`（以 `Rect2` 为键，省去每帧 189 次构造 `Vector4i`）；在 `draw_region()` 前置 `not TemporalVisual._active_ids.is_empty()`，全图无超时空特效时跳过每帧 231 次 `canvas.has_meta(META_FRACTURE)`。
   - 满编同进程 ABBA（120 贴图样本）：`2,165 → 1,884 µs`（**−13.0%**，`diffs = 0`）。

### 1.2 已判退（1 项，未合入）

- **O94**：`FogOfWar._publish_combat_sight` 内联敌方可见性快路（满编 645 实体 ABBA 仅 `−1.1%`，因绝大多数敌方单位已在迷雾黑区被既有 `in_fog` 快路拦截，无足够净收益，严格判退）。

---

## 2. 回归验证结果

- 隔离工程 `test-proj/`（`IRON_TIDE_REPORT_DIR` 隔离输出）无头回归全绿：
  - `tests/fog_rules_regression.tscn`：`EXIT=0`
  - `tests/allied_abilities_regression.tscn`：`SELECTION checks=240 failed=0`，`EXIT=0`
  - `tests/passing_traffic_regression.tscn`：`EXIT=0`
- 三场 30s 满编重采样均 **0 脚本错误、0 解析错误、0 meta 警告**。

---

## 3. 30 秒开启 Auto W 满编重采样对账（O92-clean → O98）

> **宿主机背景负载重要说明**：本轮采样窗口期间宿主机外部并行进程负载骤升（原生采样 `otherCPU: 18.5% → 28.3%` `+9.8pp`，未改动对照函数如 `Unit._sync_special_flags` 调用持平 `+0.0%` 而自耗被动拉长 `+19.4%`、`Building._process` 自耗被动拉长 `+32.4%`；Release 双档 `otherCPU` 更是飙升至 `44.6% / 42.6%`，较 O92c 高 `+24.7pp`）。按严格口径，本轮绝对 FPS/P95 **不作跨 `otherCPU` 档位硬比**，核心以确定性调用量与逆风实降证据为准。

### 3.1 原生函数采样（`1.5×`，`--native-profile --include-auto-w --host-cpu`）

| 函数 | 调用/f（O92c → O98） | 自耗 ms/f（O92c → O98，含 +20% 宿主逆风） | 含子 ms/f（O92c → O98，含 +20% 宿主逆风） |
| --- | --- | --- | --- |
| `MiniMap._refresh_ore_marks` | `0.3 → 0.3` (+3.1%) | `0.450 → 0.203` (**−55.0%**) | `0.731 → 0.384` (**−47.5%**) |
| `MiniMap._draw` | `0.3 → 0.3` (+6.3%) | `0.588 → 0.757` (+28.6%) | `1.463 → 1.321` (**−9.7%**) |
| `Building.broadcasts_superweapon` | `194.7 → 50.0` (**−74.3%**) | `0.052 → 0.016` (**−69.9%**) | `0.153 → 0.050` (**−66.9%**) |
| `SightBatch.raster_vacated` → `raster_vacated_bytes` | `40.0 → 39.6` (−1.0%) | `0.601 → 0.482` (**−19.8%**，逆风实降) | `0.601 → 0.482` (**−19.8%**) |
| `FogOfWar._hold_vacated_scouts` | `0.5 → 0.5` (−2.4%) | `0.477 → 0.493` (+3.2%，逆风持平) | `1.610 → 1.617` (+0.4%，逆风持平) |
| `unit_shield_visual.sync` | `36.5 → 24.9` (**−31.9%**) | `0.036 → 0.034` (**−6.4%**) | `0.042 → 0.039` (**−7.6%**) |
| `ShieldReadout.summary` | `94.2 → 81.5` (**−13.5%**) | `0.128 → 0.149` (+16.9%) | `0.390 → 0.411` (+5.4%) |
| `shp_detail.draw` | `188.7 → 183.2` (−2.9%) | `0.546 → 0.565` (+3.4%，远低于 +20% 逆风) | `1.718 → 2.336`（含单次磁盘 `page_texture` 波动 `+0.387`） |
| `Unit._sync_special_flags`（对照/成本转移核验） | `483.6 → 483.8` (**+0.0%**) | `0.759 → 0.907` (+19.4% 宿主逆风标尺) | `0.776 → 0.930` (+19.8%，零新增调用) |

### 3.2 Release 无头 Frame-Only 双档记录（受宿主 `otherCPU 42.6%–44.6%` 抢占干扰，仅存档不作跨负载硬比）

- **1.5×**：`0 报错`，`auto_w_disabled=false`，`13.19 FPS` / P50 `72.54 ms` / P95 `122.57 ms` / P99 `194.67 ms` / 375 步（模拟 `74.86s`），`otherCPU = 44.6%`（较 O92c `19.9%` 高 `+24.7pp`）。
- **1.0×**：`0 报错`，`auto_w_disabled=false`，`14.80 FPS` / P50 `65.94 ms` / P95 `98.97 ms` / P99 `127.67 ms` / 426 步（模拟 `56.80s`），`otherCPU = 42.6%`（较 O92c `20.1%` 高 `+22.5pp`）。
- 尚未做干净宿主全画质有头双档（1× 60 FPS / 1.5× 30 FPS）正式验收。
