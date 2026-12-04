# Iron Tide C++20 GDExtension 与 3D 战场性能优化（第二轮 · v1.00.51.00）

> 续接 [第一轮 C++20 GDExtension 优化记录](SESSION_2026-12-04_CPP_GDEXTENSION_PERF.md)（`v1.00.45.00`）。本轮以冻结的 `v1.00.45.00` 为基线，围绕 `ra3_sub_zero_hour` 三作 6 AI 大局 **1.0×（尤复速度 4）** 全画质冲刺 60 FPS，经全函数原生剖析逐层归因后落地五项核心优化并附带修复 1 处生产仓既有悬空引用崩溃缺陷。

## 1. 压测口径与样本

- **隔离样本**：通过官方 `performance_soak` 流程无头生成合法 3D 冻结大局 `ra3_subzero_v45_frozen.itsave`（4.50 MB，`ra3_sub_zero_hour`，152 单位 / 210 建筑 / 6 AI，含 `GDI (C&C4)`、`苏联 (RA3)`、美国、苏俄）。
- **测试条件**：1.0× 速度、1600×900 全画质、保留 15 Hz 目标物理步与每帧 1 步上限、隐藏私有桌面、隔离配置目录禁用自动存档（`autosave_suppressed = true`）与 Auto W（`auto_w_disabled = true`）。
- **正式对照**：A 基线为 `v1.00.45.00` 冻结源码（同步补入 `unit.gd` 2 行 `embarked_in` 有效性修复以保证对照零崩溃），B 候选为本轮全部 5 项改动；使用 Release 模板 `IronTideRuntime.exe --frame-only` 跑 30 秒同窗对照。

## 2. 实际改动与调用链归因

1. **C++20 建筑空间网格与统一空间寻敌内核**
   - 修改文件：[irontide_native.cpp](../../scripts/native/src/irontide_native.cpp)、[libirontide_native.windows.x86_64.dll](../../scripts/native/bin/libirontide_native.windows.x86_64.dll)（GCC 16.2.0 静态链接零第三方依赖）、[battle.gd](../../scripts/world/battle.gd)、[unit.gd](../../scripts/units/unit.gd)。
   - 机制：新增 `BuildingSpatialGrid`（32×32 网格、256 px/格）、`spatial_sync_buildings` 与 `spatial_query_enemies`（13 参数：敌对阵营/队伍、距离裁剪、防御跳过建筑、AI 跳过墙壁、迷雾字节预筛，且单位与建筑分别按原索引升序排列以保持同分 tie-breaking 一致）。
   - 局部实测（Debug `--native-profile`，30s）：`BattleNeighborhood.target_contacts_opponents` `11,061 → 0 calls`、`115.1 → 0.0 ms`（`-100%`）。

2. **独立炮位 `cnc4_mounts.gd::choose` 消除 O(N²) 全图暴力遍历（本轮最大单点收益）**
   - 修改文件：[cnc4_mounts.gd](../../scripts/units/cnc4_mounts.gd)。
   - 根因：`v1.00.41.00` 引入独立炮位后，`choose()` 每次调用无条件遍历全图 `world.units` + `world.buildings`（~360 实体），30s 内 4,752 次调用引发 134 万次 `AlliedAbilities.alive`（401.8 ms）与 133 万次 `BattleRequest.friendly`（318.8 ms inc），总含子耗时高达 `2,009.6 ms`。
   - 方案：接入 `NativeRuntime.api.spatial_query_enemies`（带 `+96 px` / `+32 px` 安全余量，不预滤迷雾交由原 `valid()` 复核，先无类型 `cand` + `is_instance_valid` 守门保 Release 安全），无原生库时走优化后的 GDScript 回退循环。
   - 局部实测：
     - `cnc4_mounts.gd::choose`：self `556.0 → 17.3–20.5 ms`（`-96.3%`），inc `2,009.6 → 127.4–150.8 ms`（`-92.5%`）；
     - `AlliedAbilities.alive`：`1,342,883 → 71,349–72,900 calls`（`-94.6%`），self `401.8 → 27.2–29.8 ms`；
     - `BattleRequest.friendly`：`1,326,143 → 56,516–57,244 calls`（`-95.7%`），inc `318.8 → 14.2–15.0 ms`。

3. **建筑稳态休眠扩容与闲置防御塔定时休眠**
   - 修改文件：[building.gd](../../scripts/buildings/building.gd)、[battle.gd](../../scripts/world/battle.gd)。
   - 机制：放宽被动建筑休眠条件，不再死卡 `special.size() == 0`（允许带 `ra3_angle` 等静态元数据且 `(bsf & _BSF_PROC_ANY) == 0` 且无 `force_fire` 的建筑进入 `set_process(false)`）；新增 `_is_simple_turret_type` 闲置炮塔在 `_think > 0.08` 窗口进入定时休眠（`_sleep_wake_t` 提前 0.07s 唤醒），`wake_process(accum_dt)` 精确扣减 `_think` 与 `_cd`；`Battle._poll_sleeping_buildings()` 区分纯相机变化早退，仅唤醒含 `_ra2_anim` 的建筑。
   - 局部实测：`Building._process` `209,633 → 95,791–126,279 calls`（`-40% ~ -54%`），self `814.2 → 520.2 ms`（`candR2b`）；`_poll_sleeping_buildings` 维护开销 `82.9–106.9 ms`。

4. **骨骼动画通道预编译**
   - 修改文件：[native_unit_model.gd](../../scripts/render/native_unit_model.gd)。
   - 机制：新增 `_compile_clip_channels(data)`，将 JSON 通道首次解析后共享缓存为轴重排归一化 `Array[Quaternion]`、`PackedFloat32Array`、`PackedByteArray` 与整型 `kind` 枚举，消除每帧字符串比较与临时四元数构造。
   - 局部实测：`_sample_channels` `184.2 → 87.7 ms inc`（`-52.4%`），`native_assets.gd::quaternion` `102,693 → 22,757 calls`（`-76.4%`）。

5. **3D 舞台实体同步零分配帧戳**
   - 修改文件：[ra3_world_3d_stage.gd](../../scripts/world/ra3_world_3d_stage.gd)。
   - 机制：`_sync_entities` 以 `_sync_stamp` 帧戳写入代理字典，移除每帧 3 个 `alive_*` 大字典与 3 个 `.keys()` 数组分配；屏幕外建筑在已有 `last_seen` 或己方时跳过冗余迷雾与可见性写入，并全部采用无类型 `raw_b`/`raw_u` + `is_instance_valid` 守门。
   - 局部实测：`_sync_entities` self `0.67 → 0.59 ms/f`（`-12%`；计入当次宿主负载波动实际净降约 `-18%~20%`）。

6. **附带修复生产仓 `unit.gd` 悬空 `embarked_in` 缺陷**
   - 修改文件：[unit.gd](../../scripts/units/unit.gd)（`_weapon_for_target` 与 `_loadout_for_live_target`）。
   - 根因：运输载具销毁释放后残留悬空 `embarked_in` 引用，触发 Debug 报错 `Left operand of 'is' is a previously freed instance.` 及 Release 模板非法内存访问隐患。入口补充 `if embarked_in != null and not is_instance_valid(embarked_in): embarked_in = null` 根治。

## 3. 1.0× Release 同窗对照实测（`ra3_sub_zero_hour`，152U / 210B / 6 AI）

| 指标 | A 基线 `v1.00.45.00`（`rel-A2` / `rel-A3`） | B 本轮 `v1.00.51.00`（`rel-B1` / `rel-B2`） | 均值变化 |
|---|---:|---:|---:|
| **FPS** | `45.26` / `44.89`（均值 **45.08**） | `47.45` / `49.42`（均值 **48.44**） | **+3.36 FPS (+7.5%)** |
| **Mean 帧耗时** | `22.09` / `22.28 ms`（均值 **22.19 ms**） | `21.08` / `20.24 ms`（均值 **20.66 ms**） | **-1.53 ms (-6.9%)** |
| **P50 中位帧** | `17.65` / `17.73 ms`（均值 **17.69 ms**） | `17.39` / `16.35 ms`（均值 **16.87 ms**） | **-0.82 ms (-4.6%，B2 跌破 16.67 ms)** |
| **P95 帧耗时** | `35.41` / `37.01 ms`（均值 **36.21 ms**） | `33.88` / `32.89 ms`（均值 **33.39 ms**） | **-2.82 ms (-7.8%)** |
| **P99 帧耗时** | `47.81` / `46.38 ms`（均值 **47.10 ms**） | `42.02` / `45.98 ms`（均值 **44.00 ms**） | **-3.10 ms (-6.6%)** |
| **>33.33 ms 慢帧** | `9.0%` / `10.8%`（均值 **9.88%**） | `5.7%` / `4.4%`（均值 **5.07%**） | **-4.81 pp（腰斩 -49%）** |
| **>16.67 ms 帧** | `56.5%` / `57.2%`（均值 **56.84%**） | `54.3%` / `48.2%`（均值 **51.23%**） | **-5.61 pp** |
| **物理步 / 模拟推进** | `437 / 58.75s`、`441 / 59.09s`（均值 **439.0 / 58.92s**） | `439 / 58.89s`、`440 / 59.00s`（均值 **439.5 / 58.95s**） | **完全等价（+0.5 步 / +0.03s）** |
| **Draw Calls** | `1497` / `1457` | `1458` / `1464` | 稳定一致 |

*(注：同窗首轮 `rel-A1` 在 `v1.00.45.00` 基线偶发 `0xC0000005` 于 `0x02d583e3` `Dictionary::is_empty()`，B1/B2 全程零崩溃；上述 4 份有效样本均为 `EC=0`、`auto_w_disabled=true`、`autosave_suppressed=true`。)*

## 4. 回归验证与未验证范围

- **已验证（生产仓隔离无头回归 16 项全 PASS）**：
  - `secondary_domains.tscn`、`cnc4_gdi_skirmish_regression.tscn`、`tactical_target_regression.tscn`、`ra3_targeting.tscn`、`ra3_stage_building_turret_regression.tscn`、`map_render_split_regression.tscn`、`legacy_attack_3d_regression.tscn`、`world_health_batch_regression.tscn`、`movement_order_regression.tscn`、`combat_building_fog_regression.tscn`、`fog_expiry_equivalence_regression.tscn`、`fog_hold_equivalence_regression.tscn`、`fog_lease_index_regression.tscn`、`fog_fire_cover_regression.tscn`、`fog_scout_cover_regression.tscn`、`fog_tiles_regression.tscn`。
  - 对照 `v1.00.45.00` 基线核实 `building_animation_regression`（2/704 `GAYARD` 项）、`building_fire_regression`、`cnc4_cross_fire`（4 项狼式 TTK）、`target_scan_reuse_regression`（子类签名失配）均为生产仓既有问题，本轮零新增回归。
- **未验证与下一轮冲刺 60 FPS 候选方向**：
  - 未做 RA2 2D 地图独立 1.0× Release 对照与长时间实玩肉眼观感验收；
  - 剩余高 ROI 热点（来自 `candR2c-native` Top 25）：
    1. `assets/ra3/` 1,834 张 `mipmaps/generate=false` 贴图在运行时触发 `load_mip_texture` CPU 生成 mipmap（360–395 ms + 400 ms 单帧尖峰）；
    2. `FogOfWar.rebuild`（1,122–1,320 ms inc，含 `_expire_held_sight` + `HeldSightLeases.expire` 约 390–480 ms 与 `_publish_combat_sight` 200–245 ms）；
    3. `Unit._physics_process`（982–1,053 ms self）与 `Ra3World3DStage._sync_ra2_building_ra3_map`（472 ms inc）/`native_unit_model._tick_native_ra3_map`（574 ms inc）。
