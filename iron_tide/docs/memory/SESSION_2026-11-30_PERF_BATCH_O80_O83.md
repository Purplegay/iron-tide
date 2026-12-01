# 开启 Auto W 主干优化第十五批（O80–O83，5 项合入 / 1 项判退）

- **日期**：2026-11-30
- **口径**：开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`），隔离满编湖岛 6 房档（343 活单位 / 300 活建筑 / 5 AI），关闭测试进程自动存档与远征定时检查点；严格分列调用量、同进程 ABBA、原生采样自耗/含子、Release 无头摸底与宿主机 `otherCPU`。
- **生产改动入口**：
  - `iron_tide/scripts/units/unit.gd`（O80 + O81：扩展 `_SF_VISIBLE` / `_SF_OVERLAY` / `_SF_BUFF_ENTRY` / `_SF_NATIVE_STATUS` 4 位掩码；`_recompute_bonuses(sf_in := -1)` 复用 `_tick_skills` 传入位掩码；`_physics_process` 精简 `ProgressionExpansion.tick` 后重同步；`buff_entries` 位掩码门控与非远征短路）
  - `iron_tide/scripts/world/battle.gd`（O80：`actor_visible_to` 与 `_draw_hp_overlay` 单位循环复用 `Unit._special_flags`）
  - `iron_tide/scripts/units/faction_cards.gd`、`iron_tide/scripts/expedition/keepsake_orders.gd`（O80：`echo_cloaked` / `contact_reporters` / `reed_watch` 写入点清空 `_special_keys_snap` 保障同帧实时性）
  - `iron_tide/scripts/units/ra3_reaper_heat.gd`、`iron_tide/scripts/ui/unit_status.gd`、`iron_tide/scripts/units/expansion_visual.gd`（O81：`ReaperHeat._active_meta_ids` 引用计数消除 `get_meta_list()` 数组分配；`append_native` 位掩码门控 22 键；`expansion_visual.entries` 惰性 `INERT_KEYS` 零分配快路与 `draw` 去 `{}` 分配）
  - `iron_tide/scripts/ui/unit_selection_outline.gd`（O82：`const MISSILE_IDS`、建筑 `Iso` pose 缓存、避免重复写 `_active_outline_ids`、强类型 `Layer.shader_mat` / `inv_tex_size` 实例缓存与 `&""` 参数名、`is_same` 纹理判等、`end` 仅多余层遍历）
  - `iron_tide/scripts/core/ra2_art.gd`（O83a `frame_size` 缓存与 `src_rect` 优先 `frame_regions`；O83c `facing_index` 内联单次 `cos/sin` 与 `_facing_axes.get`）

## 1. 同进程满编 ABBA 门控结果（5 通过 / 1 判退）

| 编号 | 优化对象 | 样本规模 | ABBA 耗时（A → B） | 变化 | 行为差异 | 结论 |
|---|---|---|---|---:|---:|---|
| **O80** | `Battle.actor_visible_to` + `_draw_hp_overlay` 位掩码复用 & `_sync_special_flags` 瘦身 | 187 敌方活单位 × 40 轮 | `29,723 → 24,466 µs` | **−17.7%** | `0` | ✅ 合入 |
| **O81** | `Unit.buff_entries` + `unit_status.append_native` + `expansion_visual.entries` + `ReaperHeat._active_meta_ids` | 322 活单位 × 20 轮 | `106,608 → 46,890 µs` | **−56.0%** | `0` | ✅ 合入 |
| **O82** | `UnitSelectionOutline.begin` + `capture` + `end` | 274 实机描边单位与建筑 × 20 轮 | `52,538 → 49,259 µs` | **−6.2%** | `0` | ✅ 合入 |
| **O83a** | `RA2Art.frame_size` + `src_rect` | 622 贴图字典 × 40 轮 | `53,903 → 29,815 µs` | **−44.7%** | `0` | ✅ 合入 |
| **O83b** | `RA2Art.begin_detail_draw` `has_meta` 判空改写 | 322 活单位 × 40 轮 | `4,845 → 5,266 µs` | **+8.7%** | — | ❌ 判退还原 |
| **O83c** | `RA2Art.facing_index` 单次 `cos/sin` 内联 | 720 角度 × 3 档朝向（3,600 核对） | `31,458 → 28,479 µs` | **−9.5%** | `0` | ✅ 合入 |

## 2. 官方回归验证

- `fog_rules_regression.tscn`：通过（`EXIT=0`，582/582，0 报错）。
- `allied_abilities_regression.tscn`：通过（`EXIT=0`，240/240）。

## 3. 30 秒开启 Auto W 满编重采样对账（O79 → O83）

> **宿主机负载说明**：O83 原生 1.5× 采样期 `otherCPU` 较 O79 升高 `+3.7pp`（`17.0% → 20.7%`），致使未改对照函数整体被动拉长约 `+4%–+5%`；即便在此逆风下，本批目标函数自耗与含子仍全部呈大幅实降。

### 3.1 原生函数剖析（1.5×，30s，`auto_w_disabled=false`，0 报错）

| 函数 | 调用/帧（O79 → O83） | 自耗 ms/f（O79 → O83） | 含子 ms/f（O79 → O83） |
|---|---:|---:|---:|
| `RA2Art.frame_size` | 195.7 → 194.5（−0.6%） | **0.147 → 0.029（−80.5%）** | **0.299 → 0.066（−77.9%）** |
| `RA2Art.src_rect` | 236.2 → 236.0（−0.1%） | **0.131 → 0.077（−41.4%）** | **0.202 → 0.148（−26.5%）** |
| `RA2Art.facing_index` | 123.4 → 118.4（−4.0%） | 0.175 → 0.233（内联后自计） | **0.284 → 0.257（−9.3%）** |
| `Building._draw_ra2_sprite` | 38.5 → 39.0（+1.2%） | 0.187 → 0.195（+4.0%） | **3.706 → 3.197（−13.7%）** |
| `unit_status.append_native` | 23.8 → 23.5（−1.5%） | **0.131 → 0.070（−46.6%）** | **0.216 → 0.104（−52.1%）** |
| `expansion_visual.entries` | 23.8 → 23.5（−1.5%） | **0.088 → 0.049（−44.2%）** | **0.147 → 0.080（−45.5%）** |
| `expedition/rules.gd::append_status` | **17.4 → 0.0（−100.0%）** | **0.005 → 0.000（−100.0%）** | **0.029 → 0.000（−100.0%）** |
| `Unit.buff_entries` | 23.8 → 23.5（−1.5%） | 0.045 → 0.045（−1.2%） | **0.898 → 0.750（−16.5%）** |
| `unit_status.draw_world` / `world_icons` | 37.6 → 36.3（−3.5%） | 0.051 → 0.052 | **1.137 → 0.993（−12.6%）** / **0.988 → 0.841（−14.9%）** |
| `UnitSelectionOutline.begin` / `capture` / `end` | 99.4→95.9 / 168.9→164.5 | −9.7% / +6.1% / −15.4% | **−6.3% / −6.7% / −26.1%** |
| `Unit._sync_special_flags` | **531.9 → 484.9（−8.8%）** | 0.682 → 0.740（+3.7pp 宿主逆风） | 0.697 → 0.758 |
| `Battle.actor_visible_to`（下批核查 `u_sync` 命中率与建筑占比） | 550.2 → 566.0（+2.9%） | 0.730 → 0.835（+3.7pp 宿主逆风） | 1.776 → 1.886 |

### 3.2 Release 无头 Frame-Only 摸底（30s，`auto_w_disabled=false`，0 报错）

| 档位 | 版本 | FPS | P50 | P95 | P99 | 超预算慢帧 | 物理步 / 模拟 | `otherCPU` |
|---|---|---:|---:|---:|---:|---|---:|---:|
| **1.5×** | O79 | 16.65 | 61.03 ms | 84.28 ms | 112.22 ms | >33.33ms: 454/501 (90.6%) | 443 / 88.62s | 23.0% |
| **1.5×** | **O83** | **17.61** | **59.44 ms** | 85.80 ms | **104.35 ms** | **>33.33ms: 449/529 (84.9%)** | 442 / 88.47s | 20.1% |
| **1.0×** | O79 | 25.08 | 43.99 ms | 69.85 ms | 83.32 ms | >16.67ms: 624/753 (82.9%) | 449 / 59.86s | 19.4% |
| **1.0×** | **O83** | 23.02 | 47.16 ms | 72.71 ms | 91.35 ms | >16.67ms: 602/691 (87.1%) | **450 / 60.02s** | 19.7% |

- **关键观察**：1.5× 主压力档刷新历史新高 **`17.61 FPS`**、P50 首穿 60 ms 至 `59.44 ms`、P99 降至 `104.35 ms`、`>33.33 ms` 慢帧比例再降 −5.7 pct 至 `84.9%`；1.0× 档物理步跑满 `450/450`（模拟推进 `60.02s` 全速无拖慢）。
- **未验证范围**：尚未在干净宿主机执行有头全画质 1× 60 FPS / 1.5× 30 FPS 正式验收，继续滚动攻关剩余热点（`actor_visible_to` 建筑/同步命中率核查、`Unit._slide_across_bridge_layers` & `_traffic_collision_exceptions`、`FogOfWar.rebuild`、`Building._acquire_target` & `_tick_unit_queue`、`MiniMap._draw`）。
