# 开启 Auto W 主干性能优化交接快照（断点：第十九批 O104-clean 完成，待开第二十批 O105+）

> 日期：2026-12-01  
> 任务口径：尤复速度 4 基准节奏，开启 Auto W（`--include-auto-w`，核验 `auto_w_disabled=false`）主干热点滚动性能优化  
> 最终验收目标：同档全画质 **1× 持续 60 FPS（P95 ≤ 16.67 ms）**、**1.5× 持续 30 FPS（P95 ≤ 33.33 ms，主压力档）**；保留 15 Hz 物理目标、每渲染帧最多 1 物理步与插值，不降画质/不降频/不缩规模。

---

## 1. 当前精确状态与代码同步位置

- **已完成至第十九批（O17–O104-clean + AW1–AW3）**：所有达标候选均已同步合入**隔离源码**与**生产仓库**，无任何半成品改动或残留临时脚本。
  - 第十七批（O89a–O91c，记 `O92-clean`）：[SESSION_2026-12-01_PERF_BATCH_O89_O92.md](SESSION_2026-12-01_PERF_BATCH_O89_O92.md)
  - 第十八批（O93 + O95–O98）：[SESSION_2026-12-01_PERF_BATCH_O93_O98.md](SESSION_2026-12-01_PERF_BATCH_O93_O98.md)
  - 第十九批（O99 / O100 / O101 / O103a–c / O104，记 `O104-clean`）：[SESSION_2026-12-01_PERF_BATCH_O99_O104.md](SESSION_2026-12-01_PERF_BATCH_O99_O104.md)
  - 总索引已更新：[PERFORMANCE.md](PERFORMANCE.md)
- **并行会话边界（严禁触碰）**：生产仓库存在外部会话并行改动（`scripts/warzone/`、`scripts/chronicles_tps/`、`assets/ra2/`、`tests/warzone_*` 等），严禁触碰；合入生产共享文件（`unit.gd`/`building.gd`/`battle.gd`/`fog_of_war.gd`/`progression_expansion.gd`/`unit_status.gd`/`minimap.gd` 等）前必先 `read_file` 核对精确上下文并完整保留生产独有逻辑（如生产版 `progression_expansion.gd` 常量名为 `EXP1_UNITS` 而非隔离版 `GEN1_IDS`、`unit.gd` `DISK` 3 处逻辑、`unit_status.gd` `draw_world` 仅显超时空倒计时、`building.gd` `YAGRND`/`disk_drain_left` 等）。
- **清洁度确认**：`c:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj\` 下无 `_tmp_*` 遗留脚本；无后台运行中的任务；生产仓库带 Autoload 无头加载 `res://scenes/battle.tscn` `EXIT=0`。

---

## 2. 核心实测进度（开启 Auto W，6 房湖岛满编 343 活单位 / 300 活建筑 / 5 AI）

### 2.1 Release 无头 Frame-Only 双档轨迹（0 报错，`auto_w_disabled=false`）
| 版本 | 1.5× FPS / P50 / P95 / 慢帧(>33.33ms) / 物理步 / `otherCPU` | 1.0× FPS / P50 / P95 / 慢帧(>16.67ms) / 物理步 / `otherCPU` |
| --- | --- | --- |
| O83 | `17.61` / `59.44` / `85.80` / `84.9%` / `442 步` / `20.1%` | `23.02` / `47.16` / `72.71` / `87.1%` / `450 步` / `19.7%` |
| O88 | `21.13` / `50.36` / `78.54` / `72.6%` / `444 步` / `18.2%` | `26.28` / `41.67` / `67.37` / `77.7%` / `447 步` / `18.2%` |
| O92-clean | `20.23` / `52.49` / `82.41` / `76.0%` / `447 步` / `19.9%` | `26.13` / `42.06` / `66.13` / `79.5%` / `448 步` / `20.1%` |
| O98 *(高负载窗口)* | `13.19` / `72.54` / `122.57` / `95.2%` / `375 步` / `44.6%` | `14.80` / `65.94` / `98.97` / `99.5%` / `426 步` / `42.6%` |
| **O104-clean** *(高负载窗口)* | **`14.26`** / **`68.51`** / **`108.64`** / `94.2%` / **`400 步`** / `39.0%` | **`18.04`** / **`57.28`** / **`85.06`** / `94.1%` / **`443 步`** / `40.0%` |

> **口径提醒**：绝不跨 `otherCPU` 档位拿绝对 FPS 硬比；`O104-clean` 原生采样在 `otherCPU 28.3% → 33.7%`（+5.4pp 逆风）下仍录得 `gp_self` **`76.715 → 65.353 ms/f`（−14.8%）**、`logic_mean` **`50.81 → 46.63 ms/step`（−8.2%）**、`Unit._sync_special_flags` 调用净降 **−3.5%**。下轮可在宿主机空闲时补测低负载基线或直接以 `auto-w-after-o104c-native-1.5x` 滚动推进。**尚未做干净宿主全画质有头双档（1× 60 FPS / 1.5× 30 FPS）正式验收（进入有头验收前须先征求用户同意）。**

---

## 3. 第十九批新增判退清单（严禁原样重做）

除既有判退清单（O2–O83b、O84/O86/O87/O88-v1/O89b/O91b/O92a/O92b/O94）外，本批新增判退：
- **O102a**：`FogOfWar._apply_live_masks` 用持久 `Image.set_data` 替换 `Image.create_from_data`（ABBA `+0.1%`，耗时主要在 `blit_rect_mask` 与 `get_data()`，无净收益）。
- **O102b**：`FogOfWar.SightBatch.rasterize` 静止单位 16 格空间分块合并遮罩（30s 真实 5 AI 混战中因交战区单单位移动牵连整块重建导致 `SightBatch.rasterize` 含子反升 `+17.7%`，已双向还原）。

---

## 4. 下一会话（第二十批 O105+）优先切入点

按 `auto-w-after-o104c-native-1.5x` 剩余大头排序：
1. **`Unit._refresh_target`（`4.001 ms/f`）→ `Unit._weapon_domain_valid`（`~1.9 ms/f`, `100/f`）→ `Battle.actor_visible_to`（`~2.0 ms/f`, `470/f`）**：继续沿「武器选择 → 目标合法性 → 可见性 → 开火」深挖 `_weapon_domain_valid` 与 `_refresh_target` 扫描循环内层（如前置 `is_air_target` / `ignores_warhead` / 射程粗筛早退，减少进入 `actor_visible_to` 与 `AlliedAbilities.valid_weapon_target` 的次数）。
2. **`Battle._draw_hp_overlay`（`~4.5 ms/f`, `self ~1.3 ms/f`）**：排查 343 单位 + 300 建筑每帧屏幕外粗裁（世界坐标 AABB 预裁替代每帧 643 次 `projection * pos` + `rough_margin` + `hp_bar_rect()`；注意避开 O75 旧判退坑点，需把缩放和血条最大尺寸留足保守边距确保 0 差异）。
3. **`Unit._tick_skills`（`~1.7 ms/f`, `317/f`）+ `Unit._physics_process`（`self 3.82 ms/f`）**：继续拆分 343 活单位每物理帧必经逻辑（如 `UnitMotionPose.capture`、`LocalTraffic` `_rebuild_candidates` / `_exact_avoidance_contacts`、`Unit._slide_across_bridge_layers`）。
4. **`FogOfWar.rebuild`（`~10.4 ms/f`）**：聚焦 `_publish_combat_sight`（`~2.2 ms/f`）、`_expire_held_sight` + `HeldSightLeases.expire`（`~1.5 ms/f`，注意保留 `fog_expiry_equivalence_regression` 外部直改兼容）、`_hold_vacated_scouts`（`~1.6 ms/f`）与 `_apply_live_masks`（`~0.7 ms/f`）。
5. **`HouseAI.run_decisions` + `Building._tick_unit_queue`**：剖析 `Building.unit_prereqs_ok`（`0.495 ms/f`）、`Building.production_work_rate`、`AiUnitDispatch._begin`（`0.65 ms/f`）与 `Unit._draw_ra2_sprite_uncached` / `UnitSelectionOutline.capture`（`0.69 ms/f`）。
