# v0.38 · 2D 地图深度性能排查与三项滚动优化（2026-12-03）

## 一、背景与根因诊断

玩家反馈“3D 地图很流畅，2D 地图很卡”。在 `yr_isleland`（6 AI、270–292 单位、214 建筑、1600×900、RTX 5060 Ti、`gl_compatibility`、Release 模板私有隔离桌面，关闭自动存档与 Auto W）上执行 `engine-phases` 与 `native-profile` 逐层归因后，确认除 3D 舞台跳过 2D 渲染树、零 `BackBufferCopy` 与 0 桥梁 / 1/6 矿点外，2D 地图还存在三大高占比主线程瓶颈：

1. **意外核弹级 Bug（全游戏第 3 大自耗时热点，仅 2D 地图踩坑）**：`Ra3MapStructure3D.attach_ore_node()` 漏掉了 `map_meta.json`（3D 地图）门禁，`_resolve_struct_folder()` 回退命中 `_shared/structures/nb_orenode`，导致所有含矿柱的 2D 红警2/尤复地图（`yr_isleland` 共 12 座矿柱）被误挂 12 个 `448×448 MSAA_4X` `SubViewport.UPDATE_ALWAYS` 的 RA3 3D 矿脉且无视口剔除，30 秒内每帧空转 12 次 `_sample_clip()` 骨骼采样（**1,870.6 ms Incl / 1,225.0 ms Self**），外加 12 个独立 3D SubViewport 全帧渲染与 `queue_redraw()`；而 3D 地图因 `Ra3World3DStage.has_3d_map` 跳过该分支完美避开。
2. **每帧血条/状态覆盖层遍历过重（全游戏第 4 大自耗时热点）**：`Battle._draw_hp_overlay()` 30 秒消耗 **1,753.2 ms Incl / 1,005.2 ms Self**（平均仅绘制 6.2 个单位血条 + 1.0 栋建筑血条），主因是每帧对全图 500+ 实体无条件调用 `is_cnc4_orbital_dropping()`（合计 607,106 次 / 280.8 ms）以及对屏幕内满血无状态实体提前调用 `hp_bar_rect()`（51,904 次）与视野查询。
3. **建筑每帧逻辑与离屏动画检测冗余（全游戏第 2 大自耗时热点）**：`Building._process()` 30 秒调用 273,191 次（**3,729.1 ms Incl / 1,319.3 ms Self**），包含每帧无条件 `data.has("cnc4_model")` / `special.has(...)` / `building_id == "R3S_CRANE"` 查表、满电建筑跨层调 `_refresh_power_warning()`，以及离屏建筑在 `_animation_draw_needed()` 中反复执行 `get_viewport_rect().intersects(get_global_transform_with_canvas() * _body_visibility.rect)`（62,587 次 / 96.1 ms）。

---

## 二、逐项独立改动与滚动 A/B 实测（`yr_isleland` 6-AI 隔离桌面 30s，关自动存档 / 关 Auto W）

| 阶段 | 改动摘要 | 1.5× FPS | 1.5× mean | 1.5× P50 | 1.5× P95 | 1.5× P99 | 1.5× max | 超 33.33ms 慢帧 | Draw Calls | 模拟推进 | 裁决 |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| **Base A** | 冻结基线 | 63.3 | 15.79 ms | 12.68 ms | 28.43 ms | 33.30 ms | 85.62 ms | 19 (1.00%) | 668 | 45.58 s | 基线 |
| **Cand C1** | [ra3_map_structure_3d.gd](../../scripts/buildings/ra3_map_structure_3d.gd)：`attach_ore_node` 补 `map_meta.json` 3D 地图门禁 + `_process` 补树可见性与视口剔除 | **73.8** | 13.54 ms | 9.97 ms | 28.39 ms | 35.45 ms | 55.56 ms | 37 (1.67%) | **602** | 45.35 s | **合入**（+16.6% FPS，同步修复 2D 矿柱穿帮） |
| **Cand C2** | [battle.gd](../../scripts/world/battle.gd)：`_draw_hp_overlay()` 增加保守世界空间视口 AABB 快筛、内联零调用空投判断、满血无状态实体提前短路跳过 `hp_bar_rect()` 与视野查询 | **83.1** | 12.03 ms | 9.07 ms | **25.06 ms** | **31.23 ms** | 59.64 ms | **16 (0.64%)** | 601 | 45.39 s | **合入**（再 +12.6% FPS，P95 -3.33 ms） |
| **Cand C3** | [building.gd](../../scripts/buildings/building.gd) + [battle.gd](../../scripts/world/battle.gd)：缓存 `_is_cnc4_model`/`_is_r3s_crane`/`_is_r3s_building`、`special` 非空守卫、满电建筑跳过 `_refresh_power_warning()`、结合 `Battle._cam_view_rev` 实现离屏动画 O(1) 快退 | **92.0** | **10.87 ms** | **8.07 ms** | **23.22 ms** | **29.18 ms** | 60.84 ms | **12 (0.43%)** | **595** | 45.66 s | **合入**（再 +10.7% FPS，P95 -1.84 ms） |
| **Cand C4** | 尝试将 1,004 个 `ResourceNode` 矿点合批至单层 `OreBatchLayer` | 92.0 | 10.87 ms | 7.89 ms | 24.02 ms | 30.11 ms | 81.76 ms | 12 (0.43%) | 595 | 45.64 s | **判退未合入**（Godot 4.7 已自动合批同纹理矿点，采矿触发单层全量重绘反而抬高 P95） |

### 1.0× / 1.5× 双档独立实测总对照（同档全画质 1600×900，Release 私有隔离桌面，30s）

| 档位与版本 | FPS | mean | P50 | P95 | P99 | max | 超 33.33ms 慢帧 | Draw Calls | 模拟推进 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **1.0× Base A** | 61.4 | 16.29 ms | 12.92 ms | 29.08 ms | 35.22 ms | 61.69 ms | 37 (2.01%) | 645 | 30.56 s |
| **1.0× 优化后（C1+C2+C3）** | **86.9 (+41.5%)** | **11.50 ms** | **8.87 ms** | **23.88 ms (-17.9%)** | **29.05 ms** | **50.16 ms** | **6 (0.23%)** | **578 (-67)** | 30.33 s |
| **1.5× Base A** | 63.3 | 15.79 ms | 12.68 ms | 28.43 ms | 33.30 ms | 85.62 ms | 19 (1.00%) | 668 | 45.58 s |
| **1.5× 优化后（C1+C2+C3）** | **92.0 (+45.3%)** | **10.87 ms** | **8.07 ms** | **23.22 ms (-18.3%)** | **29.18 ms** | **60.84 ms** | **12 (0.43%)** | **595 (-73)** | 45.66 s |

> 验收状态说明：1.5× 主压力档已稳定达标（92.0 FPS / P95 23.22 ms ≤ 33.33 ms）；1.0× 平均 FPS 已达 86.9 FPS（P50 8.87 ms），但 1.0× P95（23.88 ms）受 15 Hz 物理步（12.8 ms）叠加 `FogOfWar.rebuild`（6.95 ms/c）与 `HouseAI._manage_base`（7.97 ms/c）周期性尖峰影响，尚未压入 16.67 ms，后续继续围绕 `FogOfWar.rebuild` 与 `HouseAI` 尖峰滚动压降。

---

## 三、回归测试与验证证据

- Godot 4.7.2 无头 `--import`：`EXIT=0`，0 脚本/编译错误。
- `tests/world_health_batch_regression.tscn`（无头）：**14,561 / 14,561** 通过，0 失败。
- `tests/ra3_skirmish_ports.tscn`（无头，全 50 张 RA3 3D 地图）：**15,528 / 15,528** 通过，0 失败。
- `tests/native_ore_regression.tscn`（隔离工程无头）：**48 / 48** 通过，0 失败。
- 压测原始产物与日志目录：`../.validation/opt2d-20261203/`（含 `base-a-rel-{1.0x,1.5x}`、`base-phases-1.5x`、`base-native-1.5x-v2`、`cand1-rel-1.5x`、`cand2-rel-1.5x`、`cand3-rel-{1.0x,1.5x-v2}`、`cand4-rel-1.5x-v2`）。
- 未覆盖/待验证范围：有头实机 2D 地图长局多镜头平移缩放手感、2D 矿柱恢复原版贴图后的实机目检、以及 `ai_power_recovery_regression` 独立长跑复验。
