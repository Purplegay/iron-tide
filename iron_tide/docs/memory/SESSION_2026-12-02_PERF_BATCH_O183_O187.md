# 战场主干热点性能优化第三十三批记录（v0.37 · O183–O187 · 开启 Auto W 口径）

- **日期**：2026-12-02
- **版本号**：`v0.37`（`iron_tide/project.godot` 按用户要求由 `0.36` 升至 `0.37`）
- **基线版本**：`O182`（冻结隔离仓 `c:\Users\admin\IronTide\.validation\opt-20261130-1310\source`）→ 本批合入后冻结为 **`O187`**
- **压测口径**：尤复速度 4 基准节奏（`BattleClock.set_speed`）、**开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`）**、隔离进程关闭自动存档、保留 `15 Hz` 物理目标与每渲染帧最多 `1` 物理步、全画质满编 3v3（`yr_isleland`，345 单位 / 300 建筑 / 6 AI）。

---

## 一、本批 5 项独立优化与实机 0 差异 ABBA 证据

> 以下 5 项均先在 `slot1` 满编实机快照完成独立 ABBA 同输入行为 0 差异验证后逐项合入，随后清理全部临时微探针（`TMP_REMAINING=0`）。

### 1. O183 — P95/Max 桥损重建尖峰削峰（`PathService` + `NativeBridgeArt`）
- **改动文件**：
  - [path_service.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/path_service.gd)
  - [native_bridge_art.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/native_bridge_art.gd)
- **优化机制**：
  - `PathService` 新增 `_native_clean_base` 缓存未叠 `bridge_flags` 的 5 张不可变原图基础网格（`ground`/`blocked`/`water`/`water_cost`/`amphibious_cost`）；`set_bridge_damage()` 不再清空 `_native_clean_base`；`_fill_cost()` 返回 `domains_ready` 仅复制基础网格并局部补丁 ~10–30 个断桥格，并在 `rebuild_terrain()` 透传 `update_domains=domains_ready`，彻底消除桥损/修复期 16,384 格全图 `_stamp_native_aligned()` 与 `_refresh_water_cost()` 重算；`_stamp_rect()` 改为标量坐标边界消除每格 `Vector2` 分配。
  - `NativeBridgeArt` 在 `prepare()` 预建 `_prefix_key_cache` 与按桥跨预分组 `_span_tiles`/`_span_bounds`/`_span_watch_cells`；`rebuild()` 按各桥跨断格签名缓存 `_span_patch_cache`，未变桥跨直接复用既有 `ImageTexture`。
- **ABBA 同输入实测（0 差异）**：
  - `PathService.rebuild_terrain`（`blockers=312, diffs=0`）：`7,535.2 → 4,374.7 us`（**−41.94%**，单次省 `3.16 ms`）。
  - `NativeBridgeArt.rebuild`（`decks=6, diffs=0`）：`3,777.5 → 946.4 us/call`（**−74.95%**，单次省 `2.83 ms`）。
- **Native 1.5× 实战对账（即便宿主机 `+20%` 降频逆风仍硬跌）**：
  - `bridge_damage.gd::restore`：`17.850 → 11.538 ms/c`（`in/st −52.3%`）
  - `battle.gd::_refresh_pathing`：`10.286 → 7.522 ms/c`（`in/st −41.0%`）
  - `path_service.gd::rebuild_terrain`：`9.617 → 6.836 ms/c`（`in/st −42.6%`）
  - `path_service.gd::_fill_cost`：`2.777 → 0.492 ms/c`（`in/st −85.7%`）
  - `path_service.gd::_stamp_native_aligned`：**`16 → 0` 次（−100.0%）**
  - `path_service.gd::_refresh_water_cost`：**`19 → 0` 次（−100.0%）**
  - `native_bridge_art.gd::rebuild`：`4.998 → 1.582 ms/c`（`in/st −76.7%`）

### 2. O184 — `BattleHUD._refresh_production` P95 尖峰削减与 `_apply_pending_skins` 级联消除
- **改动文件**：
  - [hud.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/hud.gd)
  - [unlock_guidance.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/ui/unlock_guidance.gd)
- **优化机制**：
  - `BattleHUD._refresh_production()` 建立单次刷新期临时缓存（`_prod_owned_cache`/`_prod_bstate_cache`/`_prod_bcat_cache`，函数退出前无条件清空），消除同一刷新内重复扫描建筑与生产状态；`_update_production_live()` 将 `structure_jobs` 与单次 `production_seconds(data)` 外提；为 `label.text`/`tooltip_text`/`font_color`（含 `_refresh_top()` 的 `power_sub`）加差分守卫，彻底阻断同值重复 `add_theme_color_override()` 触发 `theme_changed → _apply_pending_skins()` 级联（`skin_queued_after_new=0`）。
  - `UnlockGuidance` 支持外部透传 `pre_owned` 并静态缓存 `_static_token_suppliers`（生产仓保留多战区 `ally_buildings` + `building.battle == battle` 语义）。
- **ABBA 同输入实测（0 差异）**：
  - `BattleHUD._refresh_production`（`btns=11, diffs=0`）：`3,211.7 → 1,813.5 us/call`（**−43.5%**）。
- **Native 1.5× 实战对账**：
  - `hud.gd::_refresh_production`：`4.734 → 3.861 ms/c`（`in/st −21.0%`）
  - `hud.gd::_update_production_live`：`2.561 → 1.601 ms/c`（`in/st −39.5%`）
  - `hud.gd::_build_state`：`0.047 → 0.018 ms/c`（`in/st −62.7%`）
  - `hud.gd::_owned_building_ids`：调用 `1,780 → 640` / `in/st −99.7%`

### 3. O185 — `Building._ra2` 静态字段与伤害帧几何缓存 + 动画直绘
- **改动文件**：
  - [building.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/buildings/building.gd)
- **优化机制**：
  - `Building._ra2` setter 预缓存 12 项静态图集元数据（`_ra2_tex`/`_ra2_sz`/`_ra2_is_shp`/`_ra2_dmg`/`_ra2_count`/`_ra2_regions`/`_ra2_has_shadow_start`/`_ra2_shadow_start_val`/`_ra2_city_occ`/`_ra2_key`/`_ra2_is_wall`/`_ra2_civ_garr_shadow`，并在 `building_id` setter 同步失效与刷新）。
  - 新增按伤害帧号缓存的锚点几何与选中菱形 `_ra2_cached_base`/`_ra2_cached_sel_poly`，跳过每次 `_draw()` 重算 `RA2Art.anchor`/`base_outline`/`PackedVector2Array`。
  - `_draw_ra2_sprite()` 与 `_draw_ra2_anim()` 直取 `frame_regions` 与缓存层参数并直调 `RA2Art.draw_sprite()`，跳过 `_draw_structure_layer()` 包装（生产同步完整保留 `_sync_door_overlay`/`YAGRND`/`split_door`/`skip_kind`/`target_canvas`）。
- **ABBA 同输入实测（0 差异）**：
  - 300 栋建筑完整绘制扫描（`buildings=300, diffs=0`）：`9,781.5 → 7,697.7 us/pass`（**−21.30%**）。
- **Native 1.5× 实战对账**：
  - `building.gd::_draw_structure_layer`：调用 **`76,121 → 180`（`in/st −99.8%`）**
  - `ra2_art.gd::src_rect`：调用 **`90,088 → 11,928`（`in/st −62.3%`）**
  - `ra2_art.gd::frame_size`：调用 **`64,345 → 16,005`（`in/st −49.7%`）**
  - `building.gd::_draw_ra2_sprite`：逆风仍净降 `sf/st −23.6% / in/st −8.5%`；`building.gd::_draw` `in/st −3.3%`

### 4. O186 — `FogOfWar.SightBatch` 零字典移动单位光栅与中心行快路
- **改动文件**：
  - [fog_of_war.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/fog_of_war.gd)
- **优化机制**：
  - `SightBatch` 将移动单位历史拆为独立 `prev_radii: Dictionary`（`point -> float`），消除移动单位 ~2.6 万次空壳 `{}` 字典分配；光栅循环内联 `y == cy` 免 `sqrt` 中心快行、`INV_CELL` 倒数乘法与 `y0 += cell_sz` 增量递推（`SightBatch.raster_disc` 同步优化）。
- **ABBA 同输入实测（0 差异）**：
  - `SightBatch.rasterize`（`pts=322, diffs=0`）：`1,416.6 → 1,266.1 us`（**−10.62%**；`raster_disc` 单独 **−12.35%**）。
- **Native 1.5× 实战对账**：
  - `fog_of_war.gd::raster_disc`：调用 **`26,071 → 8,007`（`sf/st −91.2%`）**；主光栅化内联进 `rasterize`，`rasterize` 含子在 `+20%` 降频逆风下仍净降 **−4.5%**（`1.223 → 1.168 ms/st`）。

### 5. O187 — `BattleNeighborhood` 64×64 扁平数组空间网格镜像
- **改动文件**：
  - [battle_neighborhood.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/world/battle_neighborhood.gd)
- **优化机制**：
  - 为全部 `256 px` 空间桶（`_grid_all`/`_grid_units`/`_grid_structs`/`_team_grid_*`）与单元格修订表 `_rev_grid`（`PackedInt32Array(4096)`）引入 `64×64`（覆盖 `0..16,384 px`）扁平数组镜像 + 越界打包整型键字典回退 + 对手阵营网格缓存；`traffic_region()`/`unit_region_unchanged()` 在网格范围内改为纯 `PackedInt32Array` 线性扫描，避免字典查找与键哈希。
- **ABBA 同输入实测（0 差异）**：
  - `nearby_opponents + target_contacts_opponents`（`units=345, diffs=0`）：`3,559.3 → 2,933.4 us`（**−17.59%**）。
  - `traffic_region + unit_region_unchanged`（`units=345, diffs=0`）：`2,594.6 → 1,599.3 us`（**−38.36%**）。
- **Native 1.5× 实战对账**：
  - 在未改参考函数普遍慢 `+15%~+31%` 的高载逆风下，`unit_region_unchanged` 仍净降 **`in/st −13.3%`**、`target_contacts_opponents` 净降 **`in/st −3.7%`**、`nearby_opponents` 持平微降 **`in/st −0.2%`**。

---

## 二、本批严格判退还原项（记入禁区）

1. **`FogOfWar.SightBatch` 用 GDScript `PackedByteArray` 逐字节循环替代 `Image.fill_rect`**：ABBA `1,014.1 → 2,674.7 us`（**+163.8%**），直接放弃。
2. **`FogOfWar._sync_mask_span` 改 `_mask_rgba` 缓冲 + `mask_image.set_data()` 替代 `set_pixel`**：ABBA `2,152.3 → 2,424.0 us`（**+12.62%**，整张 `225×225×4 = 202.5 KB` `set_data` 拷贝大于仅更新 ~600 变更格的 `set_pixel`），已彻底回退（顺带查实引擎 `Image.set_pixel` 对 alpha 使用 `int(a * 255.0)` 截断而非四舍五入）。
3. **`BattleNeighborhood` 仅把 `Vector2i` 字典键改为打包整型键 + 额外对手字典缓存（无扁平数组）**：ABBA `3,424.6 → 3,460.1 us`（**+1.04%**，`Vector2i` 在 Godot 4 为内联 Variant，字典哈希开销与 `int` 相近），改用 `64×64` 扁平数组镜像后立转 **−17.59% / −38.36%**。

> 另查实 `Unit._fire_shot` 原生采样 `456 ms` self 真相：微探针实测 `bonuses.duplicate(true)` 仅 `0.84 us`、`Projectile.new()` `5.71 us`、`add_child` `3.77 us`；原生采样将 `proj_parent.add_child(p)` 内同步触发的 `Projectile._ready() → _explode()` 计入 `_fire_shot` 自耗，并非 `_fire_shot` 本身存在热点循环。

---

## 三、回归测试与生产仓库同步校验

- **临时微探针清零**：`TMP_REMAINING=0`。
- **18 套官方标准无头回归（Godot 4.7.2 控制台版 + 独立 `IRON_TIDE_REPORT_DIR`）100% 全绿**：
  - 原 16 套合计 **70,357 / 70,357**（`fog_rules` 582/582、`fog_expiry_equivalence` 714/714、`fog_hold_equivalence` 300/300、`allied_abilities` 240/240、`unit_neighborhood` 121/121、`garrison_indicator` 44/44、`yr_movement` 284/284、`passing_traffic` 872/872、`attack_outline` 34/34、`friendly_outline` 82/82、`building_membership` 1,202/1,202、`passage_index` 65,732/65,732、`stuck_retry_fairness` 12/12、`skirmish_tactics` 62/62、`ai_base_access` 52/52、`skill_clock_edge` 24/24）。
  - `ai_dispatch_regression`：**29 / 29**；`expansion_dispatch_regression`：`EC=0`。
- **4 套专项无头回归**：
  - `bridge_art_regression`：**168 / 168** 全绿；
  - `bridge_damage_regression`：**76 / 76** 全绿；
  - `building_animation_regression`：**704 / 704** 全绿；
  - `unlock_guidance_regression`：65 / 66（唯一失败项 `iron_tide: extension roster remains open` 属 11-30 隔离仓快照既有 `GameData.ra2_country_block_reason` 逻辑，与 O184 无关）。
- **生产仓库 7 文件精准同步 & 无头加载验收**：
  - 逐 hunk 精准同步全部 7 个脚本，100% 保留生产仓独有特性（`native_bridge_art.gd` 的 `intact_name`/`_span_matches_baked`/`prebroken_bridge_spans`、`unlock_guidance.gd` 的 `ally_buildings` + `building.battle == battle`、`building.gd` 的 `_sync_door_overlay`/`YAGRND`/`split_door`/`skip_kind`/`target_canvas`、`hud.gd` 的 `_warzone_editor_mode`、`fog_of_war.gd` 的 `GM.reveal_map` 等）。
  - 隔离 `APPDATA`（`prod-load-o187`）加载 `res://scenes/battle.tscn --quit-after 1`：**`PROD_LOAD EC=0 ERR_COUNT=0`**。

---

## 四、3 场 30s 开启 Auto W 串行满编压测实测与宿主机负载说明

> **重要宿主机负载边界（严禁跨载硬比）**：本批 3 场 30s 压测运行期恰逢宿主机高竞争窗口（`otherCPU = 17.8%–22.0%`，峰值 `38.2%–47.1%`），而上一轮 O182 处于清净窗（`otherCPU = 8.2%–10.3%`）。Native 1.5× 中**全部 7 个未改动参考函数**均因宿主机抢核/降频而变慢 **`+6.1% ~ +31.2%`**（如 `battle.gd::_draw_hp_overlay +31.2%`、`ai_unit_dispatch._begin +25.2%`、`held_sight_leases.expire +21.6%`、`unit._sync_special_flags +18.1%`、`minimap._draw +15.3%`）。因此整帧 FPS 与 P95 读数受宿主机背景负载直接压低，**不与 O182 清净窗跨载硬比**；真实工作量减量由前文 5 项 0 差异 ABBA 与 Native 1.5× 目标函数单次含子/调用量逆风硬降双重交叉确证。

| 压测项（30s 满编 3v3，开启 Auto W） | FPS | Mean (ms) | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | 慢帧占比 | 物理步 / 模拟推进 | 宿主机 `otherCPU` | 报错 / `autoW_off` |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :---: | :---: | :---: |
| `auto-w-after-o187-native-1.5x` | 12.75 | 78.40 | 76.28 | 122.38 | 162.47 | 207.5 | 94.5% | `361` 步 / `72.10s` | `20.9%/22.0%` (pk `47.1%`) | `0` / `False` |
| `auto-w-after-o187-rel-1.5x` | 25.79 | 38.77 | 41.71 | 73.19 | 94.03 | 185.1 | 58.2% | `446` 步 / `89.19s` | `17.8%/18.6%` (pk `39.4%`) | `0` / `False` |
| `auto-w-after-o187-rel-1.0x` | 30.92 | 32.34 | 29.01 | 65.94 | 88.91 | 142.2 | 64.4% | `449` 步 / `59.99s` | `21.1%/21.1%` (pk `38.2%`) | `0` / `False` |

- **Native 1.5× 总脚本自耗（受 `+20%` 降频逆风影响）**：`gp_self = 21,219.3 ms`（`55.403 ms/f`，`58.779 ms/step`），`diag = 518.8 ms`。

---

## 五、未验证与待办范围

1. **安静宿主机窗口（`otherCPU < 10%`）Release 无头 1.5× / 1.0× 整帧基线复核**：待下轮（O188 起）开跑前以 O187 为 A 组在同窗重测对齐。
2. **有头全画质 1× 60 FPS（P95 ≤ 16.67 ms）与 1.5× 30 FPS（P95 ≤ 33.33 ms）正式验收**：待继续压制单帧同步尖峰（`ra2_art._load` / `ra2_sfx._cached_stream` / `fog_of_war.rebuild` / `unit._die` 等）后再择机执行。
3. **下一轮交接手册**：见 [SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O187.md](file:///c:/Users/admin/IronTide/iron_tide/docs/memory/SESSION_2026-12-02_AUTO_W_PERF_HANDOFF_O187.md)。
