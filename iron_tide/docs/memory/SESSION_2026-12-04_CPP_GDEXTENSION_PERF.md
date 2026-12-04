# 2026-12-04 C++20 原生 GDExtension 加速层与 3D 战场深度性能优化记录（v1.00.45.00）

## 1. 背景与目标

- 承接 `v1.00.34.00` 第二轮 3D 地图性能优化后，针对 3D 大地图 `ra3_sub_zero_hour` 中后期（154 单位 / 207 建筑 / 6 冷酷 AI）的剩余核心 CPU 热点，按用户要求同步推进两条路线：
  1. **原生 C++20 GDExtension（C1 + C2）**：优先将战争迷雾栅格化与 RGBA 同步、`PathService.line_walkable`、以及局部避让/空间邻域/拥堵前探迁入零依赖原生 C++ DLL；
  2. **纯 GDScript 与 3D 舞台继续榨干（G1）**：针对原生函数剖析实测出的高耗时脚本热点（`legacy_attack_3d._effects`、3D 舞台结构 ID / 可见性重复查表、`has_ion_cannon`、`Parallel.lane`、`production_work_rate`、死亡残骸持续蒙皮、`.ctex` mipmap 误判重压及结构贴图预热）逐项落地。
- 压测口径严格遵守项目规范：仅测 **1.0×**（尤复速度 4，`BattleClock.set_speed(1.0)`），全画质 `1600×900`，保留 15 Hz 物理步与单帧最多 1 步，不缩减单位或 AI 规模，隔离进程禁用自动存档与 Auto W。

## 2. C++20 GDExtension 架构与零依赖构建

- **编译工具链**：MSYS2 UCRT64 `C:\msys64\ucrt64\bin\g++.exe`（GCC 16.2.0），通过 Godot 4.7.2 原生 C ABI（`--dump-gdextension-interface`）直接编译，**不依赖 godot-cpp 庞大构建系统**。
- **关键构建参数**（`scripts/native/build.ps1`）：
  `-std=c++20 -O3 -msse4.2 -fno-exceptions -fno-rtti -Wall -Wextra -shared -s -static-libgcc -static-libstdc++ -Wl,-Bstatic -lstdc++ -lwinpthread -Wl,-Bdynamic`
- **依赖验证**：`objdump -p` 确认 `libirontide_native.windows.x86_64.dll`（274,944 bytes）**0 第三方 DLL 依赖**，仅依赖系统自带 `KERNEL32.dll` 与 `api-ms-win-crt-*.dll`。
- **运行时装载（`scripts/autoload/native_runtime.gd`）**：
  - 登记于 `project.godot` `[autoload]` 第 1 位；
  - 无需 `.godot/extension_list.cfg`，启动时自动调用 `GDExtensionManager.load_extension("res://scripts/native/irontide_native.gdextension")` 并实例化 `IronTideNative` 单例缓存到 `NativeRuntime.api`；
  - 支持环境变量 `IRON_DISABLE_NATIVE_CPP=1` 强制关闭，以及无 DLL / 非 Windows 平台自动无缝回退纯 GDScript。
- **导出方法（9 个）**：
  1. `fog_raster_discs(width, cell_size, points, radii, base_mask) -> PackedByteArray`
  2. `fog_or_mask(dst, mask) -> PackedByteArray`（64 位字宽按位或）
  3. `fog_raster_vacated(width, cell_size, old_xyr: PackedFloat64Array, cur_xyr: PackedFloat64Array) -> PackedInt32Array`（全 double 精度，与原 GDScript 边界精度 100% 一致）
  4. `fog_sync_rgba(vis_now, exp_now, prev_vis, prev_exp, rgba_in, exp_alpha, initial) -> Array`（含 `memcmp` 零变化早退）
  5. `path_line_walkable_flat(ax, ay, bx, by, cell, cols, rows, grid) -> bool`
  6. `spatial_sync_units(pos_xy, radii, slots, teams, layers, flags) -> void`（128×128 双向链表空间网格）
  7. `spatial_update_unit(idx, px, py, layer) -> void`（O(1) 坐标更新与跨格挪桶）
  8. `spatial_query_avoidance(self_idx, px, py, dx, dy, actor_rad, look, check_lane, qmask, owner_slot, owner_team, dom) -> PackedInt32Array`
  9. `spatial_query_congestion(self_idx, ox, oy, dx, dy, u_rad, owner_slot, owner_team) -> PackedInt32Array`

## 3. 实际修改文件清单

### 新增文件（6 个）
- `iron_tide/scripts/autoload/native_runtime.gd`
- `iron_tide/scripts/native/irontide_native.gdextension`
- `iron_tide/scripts/native/build.ps1`
- `iron_tide/scripts/native/include/gdextension_interface.h`
- `iron_tide/scripts/native/src/irontide_native.cpp`
- `iron_tide/scripts/native/bin/libirontide_native.windows.x86_64.dll`

### 修改文件（16 个）
- `iron_tide/project.godot`：注册 `NativeRuntime` 自动加载，版本号升至 `1.00.45.00`
- `iron_tide/scripts/world/fog_of_war.gd`：接入 C++ 迷雾四合一管线（保留公有接口兼容测试）
- `iron_tide/scripts/world/path_service.gd`：接入 C++ `path_line_walkable_flat`
- `iron_tide/scripts/world/battle.gd`：新增 `ensure_native_spatial(pf)` 与复用 PackedArray 缓冲
- `iron_tide/scripts/units/unit.gd`：新增 `_native_spatial_idx`，在 `_slide_across_bridge_layers` 移动后调用 `spatial_update_unit`
- `iron_tide/scripts/units/local_traffic.gd`：`apply()` 与 `_congestion_blocker_ahead()` 接入 C++ 空间避让与拥堵前探（先无类型 `is_instance_valid` 校验再强转 `Unit`，规避 Release 模板对已释放对象强转崩溃）
- `iron_tide/scripts/world/legacy_attack_3d.gd`：`child_entered_tree` / `child_exiting_tree` 增量维护活跃特效表，消除每帧遍历 400+ 单位/建筑节点
- `iron_tide/scripts/world/ra3_world_3d_stage.gd`：`setup()` 设 `process_priority = -10`、使用 `b._stage_struct_id`、内联静态建筑可见性掩码查询、`_prewarm_map_structures()` 预热结构材质贴图、`_load_tex` 改用 `ctex_has_mipmaps()`
- `iron_tide/scripts/buildings/building.gd`：缓存 `_stage_struct_id`、同物理步电力/建筑数复用 `production_work_rate`、O(1) 英雄查表
- `iron_tide/scripts/buildings/parallel_production.gd`：缓存 `lane(uid)` 与 O(1) 工厂/爬行者集合
- `iron_tide/scripts/buildings/cnc4_building_model.gd` & `iron_tide/scripts/render/native_unit_model.gd`：优先 O(1) 读取 `st3d._frame_in_view` / `st3d._frame_ally_vis`
- `iron_tide/scripts/rules/cnc4_player_powers.gd`：`has_ion_cannon` 改按 `(bid, pf, bcnt)` 缓存且仅遍历 GDI 阵营建筑
- `iron_tide/scripts/render/native_fx.gd`：`Cnc4UnitDeathNode` 播完定格不再重复全骨骼蒙皮，3D 舞台离屏/迷雾外跳过采样（保留并行会话新增的 `_husk_world`/`settle_husk` 逻辑）
- `iron_tide/scripts/render/native_assets.gd`：新增 `ctex_has_mipmaps()` 读取 `.ctex` 文件头 `0x00800000` 标志，绕过 Godot 4.7 `CompressedTexture2D.has_mipmaps()` 恒返 `false`
- `tools/package_windows.py`：`PCK_IGNORED_PREFIXES` 放行 `scripts/native/` 源码/构建脚本/DLL，`include_filter` 增加 `*.gdextension`，并在导出阶段保障原生 DLL 落盘导出目录

## 4. 关键踩坑与根因查实

1. **Release 模板 `0xC0000005`（`GodotRelease.exe+0x02d583e3`）**：
   - 通过 Windows 事件查看器（Application Event ID 1000）定位崩溃模块为 `GodotRelease.exe` 而非 C++ DLL；
   - 根因：在 Release（`DEBUG_ENABLED` 关闭）下，`var other_f: Unit = sp_u[hi]` 在 `is_instance_valid` 之前对已释放 `Object` 做强类型赋值会直接解引用悬空指针。改为先读取无类型 `var raw = sp_u[hi]` 校验 `is_instance_valid(raw)` 后再赋 `Unit` 类型，随后 4 轮 30s Release 压测 100% 稳定零崩溃。
2. **Godot 4.7 `CompressedTexture2D.has_mipmaps()` 恒返 `false`**：
   - 实测对 `mipmaps/generate=true` 且 `.ctex` 文件头 `df=0x0d800000`（7 级 mipmaps）的 `GDI_Scroll.png`，`tex.has_mipmaps()` 仍返回 `false`；
   - 改为读取 `CompressedTexture2D.load_path` 的前 20 字节验证 `"GST2"` 魔数与 `df & 0x00800000`。
3. **RA3 扩展单位贴图 `load_mip_texture` 剩余 292.9 ms**：
   - 审计发现 `assets/cnc4/gdi/C4GDI_*`、`assets/ra3/units` 等 291 张 3D 贴图已 100% 开启 `mipmaps/generate=true`，但 `assets/ra3/expansion/` 下有 2,062 张贴图导入时 `mipmaps/generate=false`，故运行期仍触发实时 mipmap 生成（本轮未批量修改 `.import` 文件，留待后续专项重导入进一步砍掉 ~250 ms）。

## 5. 实测数据对照（冻结存档 `ra3_subzero_v34_frozen.itsave`，154U / 207B / 6 AI，1.0×）

### 5.1 Debug 原生全函数剖析对照（`base-v34-native` vs `candG1c-native`，11,579 函数）
- 总每帧脚本自耗时：**19.35 → 16.04 ms/f（-3.31 ms/f / -17.1%）**；同 30s 帧数 `837 → 934`（+11.6%，`steps: 437 → 437`）
- 关键目标函数对照：
  - `FogOfWar.rebuild`：`1,453.8 → 1,025.7 ms`（单次 `9.26 → 5.93 ms`，**-36.0%**）；`SightBatch.rasterize`（409.5 ms）、`VacatedScratch.raster_vacated`（250.4 ms）、`_apply_live_masks`（95.6 ms）全部归 `0.0 ms`
  - `LocalTraffic.apply`：`571.9 → 286.0 ms`（**-50.0%**），`_exact_avoidance_contacts`（141.0 ms）归 `0.0 ms`，`ensure_candidates` `284.7 → 7.6 ms`（**-97.3%**），`_congestion_blocker_ahead` `137.7 → 84.0 ms`（**-39.0%**）；新增维护 `Battle.ensure_native_spatial` 437 calls / `100.8 ms` self
  - `legacy_attack_3d._effects`：`211.0 → 6.8 ms` self（**-96.8%**）
  - `Cnc4PlayerPowers.has_ion_cannon`：`125.5 → 6.2 ms` self（**-95.1%**）
  - `Parallel.lane`：`89.5 → 4.2 ms` inc（**-95.3%**）
  - `Building.production_work_rate`：`209.2 → 100.2 ms` inc（**-52.1%**）
  - `ra3_expansion_model.sample_cnc4_death`：1,428 → 31 calls，`126.2 → 1.9 ms`（**-98.5%**）
  - `Ra3World3DStage._native_struct_id_for`：181,899 → 230 calls，`103.8 → 0.3 ms`（**-99.7%**）
  - `Ra3World3DStage.actor_ally_visible`：171,836 → 33,982 calls（**-80.2%**），`271.7 → 112.0 ms`（**-58.8%**）
  - `Ra3World3DStage.actor_in_view`：108,326 → 35,193 calls（**-67.5%**），`393.7 → 299.1 ms`

### 5.2 1.0× Release 隔离私有桌面同窗背靠背 A-B-B-A 正式对照
- A = 冻结基线 `v1.00.34.00`，B = 本轮 `C1 + C2 + G1`（均关闭自动存档与 Auto W，`1600×900` 全画质）

| 指标 | A1 | A2 | **A 均值** | B1 | B2 | **B 均值** | **净变化** |
|---|---:|---:|---:|---:|---:|---:|---:|
| **FPS** | 40.73 | 40.72 | **40.73** | 46.80 | 46.28 | **46.54** | **+5.82 FPS (+14.3%)** |
| **Mean (ms)** | 24.55 | 24.56 | **24.56** | 21.37 | 21.61 | **21.49** | **-3.07 ms (-12.5%)** |
| **P50 (ms)** | 20.87 | 21.25 | **21.06** | 17.79 | 18.16 | **17.98** | **-3.09 ms (-14.7%)** |
| **P95 (ms)** | 39.03 | 38.17 | **38.60** | 32.79 | 33.76 | **33.28** | **-5.33 ms (-13.8%)** |
| **P99 (ms)** | 49.83 | 50.55 | **50.19** | 44.28 | 44.38 | **44.33** | **-5.86 ms (-11.7%)** |
| **Max (ms)** | 500.77 | 519.27 | **510.02** | 444.34 | 421.89 | **433.12** | **-76.91 ms (-15.1%)** |
| **>33.33 ms 慢帧** | 188/1222 (15.4%) | 185/1222 (15.1%) | **15.3%** | 65/1404 (4.6%) | 74/1389 (5.3%) | **5.0%** | **-10.3 pp (-67.4%)** |
| **>16.67 ms 慢帧** | 926/1222 (75.8%) | 926/1222 (75.8%) | **75.8%** | 836/1404 (59.5%) | 849/1389 (61.1%) | **60.3%** | **-15.5 pp** |
| **Load (ms)** | 8092 | 7894 | **7993** | 7663 | 7571 | **7617** | **-376 ms** |
| **Physics steps** | 438 | 438 | **438.0** | 440 | 440 | **440.0** | **+2.0 步** |
| **Sim (s)** | 58.87 | 58.76 | **58.82** | 58.99 | 59.06 | **59.03** | **+0.21 s** |
| **Draw Calls** | 1422 | 1427 | **1424.5** | 1456 | 1448 | **1452.0** | +27.5 |
| **otherCPU (%)** | 33.7 | 33.0 | **33.4** | 21.0 | 25.7 | **23.4** | -10.0 pp |

## 6. 回归测试与未验证范围

- **已通过（生产仓 16/16 隔离无头回归）**：
  - `scenes/battle.tscn --quit-after 1`
  - `tests/map_render_split_regression.tscn`
  - `tests/world_health_batch_regression.tscn`
  - `tests/fog_rules_regression.tscn`、`tests/fog_building_memory_regression.tscn`、`tests/combat_building_fog_regression.tscn`、`tests/fog_expiry_equivalence_regression.tscn`、`tests/fog_hold_equivalence_regression.tscn`、`tests/fog_tiles_regression.tscn`
  - `tests/movement_order_regression.tscn`、`tests/ra3_protocol_2d_3d_regression.tscn`、`tests/cnc4_gdi_skirmish_regression.tscn`、`tests/cnc4_engineer_auto_harvest_regression.tscn`、`tests/ra3_skirmish_ports.tscn`、`tests/legacy_attack_3d_regression.tscn`、`tests/gunship_impact_perf_regression.tscn`
- **未验证与后续冲 60 FPS 路线**：
  - 尚未执行完整 `tools/package_windows.py` 成品 zip 导出与有头长局人工游玩；
  - 距离 1.0× 稳 60 FPS（P95 ≤ 16.67 ms）仍有约 16 ms P95 缺口，下一批最高收益方向依次为：
    1. 将 `NativeUnitModel._sample_channels`（骨骼矩阵插值）与 `FogOfWar._expire_held_sight` / `_publish_combat_sight` / `Unit._refresh_target` 候选筛选继续迁入 C++20 `IronTideNative`；
    2. 离线批量把 `assets/ra3/expansion/` 的 3D 模型贴图开启 `mipmaps/generate=true` 并重导入，消除中局 293 ms 纹理重压；
    3. 建筑稳态休眠（压低 `Building._process` 1,091 ms self / 203,582 calls）。
