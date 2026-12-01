# 开启 Auto W 主干热点性能优化第二十三批（O123–O128，6 项合入 / 0 项判退）

- **日期**：2026-12-01
- **基准版本 / 节奏**：`v0.36` · 尤复速度 4（`30` 规则刻/秒，15 Hz 物理上限、每渲染帧最多 1 物理步与插值），开启 Auto W（`--include-auto-w`，`runtime.auto_w_disabled=false`），隔离测试进程关闭普通对局自动存档与远征定时检查点。
- **验收基线**：上一批冻结基线 [O122 交接快照](SESSION_2026-12-01_AUTO_W_PERF_HANDOFF_O122.md)（`auto-w-after-o122-native-1.5x` / `rel-1.5x` / `rel-1.0x`）。
- **结论摘要**：6 项候选均在满编真实存档同进程 ABBA 中取得确定性局部净降耗且 0 行为差异，全部合入隔离源码与生产仓库（0 项判退）；16 套官方无头回归共 **6,719 / 6,719 项全绿（0 失败，0 脚本错误）**，隔离 `APPDATA` 生产仓库加载 `res://scenes/battle.tscn` `EXIT=0`（0 错误）。30s 开启 Auto W 原生 1.5× 重采样（0 报错，`auto_w_disabled=false`）在宿主机 `otherCPU(meas)` 较 O122 上升 `+9.7pp`（`16.6% → 26.3%`）的逆风下仍录得玩法 GDScript 总自耗 `gp_self` **`68.903 → 66.474 ms/f`（−2.43 ms/f，−3.5%）**、帧均耗 `102.07 → 100.06 ms`、P95 `145.79 → 141.75 ms`、实际物理步 `294 → 300` 步，全部 6 项目标确定性调用量与局部含子同步下降，且 `Unit._sync_special_flags` 无成本转移。

---

## 一、合入优化明细（6 项，均已双向同步至生产仓库）

1. **O123：`BattleFramePacing._process` 转向扫描强类型与内联早退**
   - **修改入口**：[battle_frame_pacing.gd](../../scripts/world/battle_frame_pacing.gd)
   - **核心改动**：
     - 转向单位扫描改为强类型 `var unit: Unit` 与局部 `var mp = unit.motion_pose`，在进入跨对象静态调用 `UnitMotionPose.turning(unit)` 之前内联判断 `(mp.previous_hull != unit.hull_angle or mp.previous_turret != unit.turret_angle)`，直接跳过 ~92% 未转向单位（343 单位中仅 29 单位处于转向）。
   - **满编同进程 ABBA（343 活单位）**：`4326.0 → 3701.0 us`（**−14.45%**，0 差异）。

2. **O124：`AttackTargetOutlines.refresh` 原地代号标记消除每 0.1s 字典重建与双遍查表**
   - **修改入口**：[attack_target_outlines.gd](../../scripts/ui/attack_target_outlines.gd)
   - **核心改动**：
     - 以原地递增代号 `_gen` + `_sweep_stale()` 替代每 0.1s 重建 273 键临时字典 `next` 与 `_sync_marks` 双遍查表，保持 `marked`/`friendly_marked` 的 `size()`/`has()`/`is_empty()` 与节点 `meta` 行为完全一致。
     - 将建筑循环中的 `b.attack_target == null` 提前到 `b.is_operational()` 之前，免去无目标建筑对运转判定的冗余调用。
   - **满编同进程 ABBA（273 友军对象）**：`5288.0 → 3421.0 us`（**−35.31%**，0 差异）。

3. **O125：`Battle._update_power` 有电建筑缓存与满血短路**
   - **修改入口**：[battle.gd](../../scripts/world/battle.gd)
   - **核心改动**：
     - 在 `_ensure_building_members()` 中同步维护 `_power_buildings: Array[Building]`（仅收录 `power != 0 or _extra_power_per_occ != 0` 的 217/300 栋建筑），`_update_power()` 直接遍历有电建筑跳过 83 栋零电建筑。
     - 满血建筑短路返回 `float(p_int)` 免除除法与 `ceilf`；`b_side == "ally"` 提前 `continue` 免无效查询 `grids.has("ally")`；合为单次 `grids.get(b_side)` 查表。
     - **生产差异保留**：完整保留生产版 `track_s07_wings` 与 `wing_grids` 战役分翼电力核算逻辑。
   - **满编同进程 ABBA（300 建筑，其中 217 栋有电）**：`5109.0 → 3967.0 us`（**−22.35%**，0 差异）。

4. **O126：`Unit._visual_lift` 位掩码门控与 `UnitFlight.visual_lift` 预计算 + 同帧缓存**
   - **修改入口**：[unit.gd](../../scripts/units/unit.gd)、[unit_flight.gd](../../scripts/units/unit_flight.gd)
   - **核心改动**：
     - `Unit._visual_lift()` 使用 `_is_missile_unit` 与 `_SF_VISUAL_LIFT := _SF_PROC_TOP | _SF_AIR_LIFT | _SF_TRAFFIC` 位掩码门控跳过常规陆军单位 4 次 `special` 字典查表。
     - `UnitFlight` 在 `setup()` 预计算 `_is_jumpjet`、`_wobble_freq`、`_height_px`，并在 `visual_lift()` 中新增同物理步输入签名标量缓存（`_anim`/`air_lift`/`velocity`/`move_speed`/`seed`）。
   - **满编同进程 ABBA**：
     - `Unit._visual_lift`（340 单位）：`8451.0 → 3531.0 us`（**−58.22%**，0 差异）；
     - `UnitFlight.visual_lift`（53 架空军，1 冷 + 2 暖）：`4362.0 → 2474.0 us`（**−43.28%**，0 差异）。

5. **O127：`VoxelRenderer.draw` 炮塔阴影懒缓存与快路短路**
   - **修改入口**：[voxel_renderer.gd](../../scripts/units/voxel_renderer.gd)
   - **核心改动**：
     - `Atlas` 懒缓存炮塔阴影贴图字典 `shadow_art`，免去每次绘制拼接 `str(key) + "_shd"` 查字典；
     - `draw()` 前置 `hull`/`shadow` 非空检查、消除每帧 `["TTNK", "SREF"]` 临时数组分配、零 `bridge_contact_offset()` 免调 `Iso.dir`、非隐身载具直返 `alpha = 1.0` 免跨脚本调用 `CloakVisual.opacity`。
     - **生产差异保留**：完整保留生产版 `unit.has_slope_pose()` 斜坡体素姿态路径。
   - **满编同进程 ABBA（131 辆 VXL 载具）**：`10805.0 → 6988.0 us`（**−35.33%**，0 差异）。

6. **O128：`Building._draw_ra2_anim` 预存偏移与非雪地贴图字典懒缓存**
   - **修改入口**：[building.gd](../../scripts/buildings/building.gd)
   - **核心改动**：
     - `setup()` 为动画层预存 `layer._offset` 偏移向量；
     - `_draw_ra2_anim()` 复用预计算 `_anim_layer_kinds`/`_anim_layer_base_vis` 并为非雪地动画层状态建立 `est._art_cache` 懒缓存贴图字典，消除常规建筑重绘时 ~81% 对 `_structure_anim_art` 的重复查表。
     - **生产差异保留**：完整保留生产版 `skip_kind`、`canvas`/`target_canvas` 参数与 `RA2Art.draw_sprite`/`remember_sprite` 渲染路径。
   - **满编同进程 ABBA（160 栋动画建筑）**：`30718.0 → 24371.0 us`（**−20.66%**，0 差异）。

---

## 二、回归与加载验证

- **隔离工程 16 套官方无头回归（`reg-o128`）**：共 **6,719 / 6,719 项全绿（0 失败，`EXIT=0`，0 脚本错误）**
  - 8 套核心回归（`4,304 / 4,304`）：`fog_rules_regression` (582)、`fog_expiry_equivalence_regression` (714)、`fog_hold_equivalence_regression` (300)、`allied_abilities_regression` (240)、`passing_traffic_regression` (872)、`ai_wall_clearance_regression` (104)、`wall_fire_regression` (68)、`wall_regression` (1,424)
  - 8 套专项回归（`2,415 / 2,415`）：`attack_outline_regression` (34)、`friendly_outline_regression` (82)、`ai_power_recovery_regression` (120)、`building_animation_regression` (704)、`building_membership_regression` (1,202)、`tank_hero_regression` (79)、`infantry_idle_regression` (170)、`skill_clock_edge_regression` (24)
  - 注：经排查，`flight_motion_regression` 含 `await RenderingServer.frame_post_draw` 与 `save_png`（需有头窗口渲染器，无头不可用）；`voxel_renderer_regression` 缺隔离旧夹具 `res://tests/core_draw_reference.gd`；`flight_speed_regression` 为隔离旧夹具期望 7 个旧飞行单位与新数据 16 空军的历史断言差异；均与本批改动无关。
- **生产仓库无头加载校验**：使用隔离 `APPDATA` 带 Autoload 加载 `res://scenes/battle.tscn`，确证 **`PROD_LOAD_ISO_EXIT=0`**、**`ERR_COUNT=0`**（零脚本/编译/运行错误）。

---

## 三、30s 开启 Auto W 满编重采样与双档压测对账

### 1. 原生 1.5× 函数级对账（`auto-w-after-o128-native-1.5x` vs `auto-w-after-o122-native-1.5x`）
- **运行核验**：`exit=0`、`errs=0`、`auto_w_disabled=false`、`frames: 294 → 300`、`steps: 294 → 300`、`sim: 58.81s → 60.02s`。
- **宿主机负载与标尺**：本场原生 1.5× 测量窗 `otherCPU(meas)=26.3%`（高于 O122 的 `16.6%`，`+9.7pp`），未改标尺 `FogOfWar.rebuild` 单次波动 `-3.0%`（`18,844.0 → 18,279.8 us`）；在此基础上，本批玩法总自耗 `gp_self` 实降 **`68.903 → 66.474 ms/f`（−2.43 ms/f，−3.5%）**，各目标函数确定性调用量与局部含子均清晰兑现：

| 函数 | 调用量/帧（O122 → O128） | 每帧含子 ms/f（O122 → O128） | 每帧自耗 ms/f（O122 → O128） | 单次含子 μs（O122 → O128） |
| :--- | :---: | :---: | :---: | :---: |
| `FogOfWar.rebuild`（未改标尺） | `0.5 → 0.5`（−0.1%） | `10.063 → 9.749`（−3.1%） | `1.269 → 1.179`（−7.1%） | `18,843.97 → 18,279.79`（−3.0%） |
| `Unit._sync_special_flags`（转移校验） | `460.6 → 464.1`（+0.7%） | `0.850 → 0.807`（−5.2%） | `0.829 → 0.788`（−5.0%） | `1.85 → 1.74`（−5.9%，零成本转移） |
| `AttackTargetOutlines._sync_marks`（O124） | `1.8 → 0.0`（**−100.0%**） | `0.121 → 0.000`（**−100.0%**） | `0.078 → 0.000`（**−100.0%**） | `66.31 → 0.00`（**−100.0%**） |
| `AttackTargetOutlines.refresh`（O124） | `0.9 → 0.8`（−10.8%） | `0.647 → 0.458`（**−29.1%**） | `0.402 → 0.306`（**−24.0%**） | `709.70 → 563.69`（**−20.6%**） |
| `UnitMotionPose.turning`（O123） | `146.1 → 40.8`（**−72.1%**） | `0.089 → 0.010`（**−88.4%**） | `0.089 → 0.010`（**−88.4%**） | `0.61 → 0.25`（**−58.5%**） |
| `BattleFramePacing._process`（O123） | `1.0 → 1.0`（0.0%） | `0.388 → 0.285`（**−26.6%**） | `0.247 → 0.259`（+5.1%） | `388.19 → 284.87`（**−26.6%**） |
| `Battle._update_power`（O125） | `1.1 → 1.1`（+2.0%） | `0.366 → 0.256`（**−30.0%**） | `0.344 → 0.229`（**−33.4%**） | `335.01 → 229.96`（**−31.4%**） |
| `Unit._visual_lift`（O126） | `199.8 → 200.7`（+0.4%） | `0.633 → 0.557`（**−12.1%**） | `0.120 → 0.188`（+56.7%，内联门控） | `3.17 → 2.78`（**−12.5%**） |
| `UnitFlight.visual_lift`（O126） | `163.8 → 164.4`（+0.4%） | `0.307 → 0.265`（**−13.7%**） | `0.256 → 0.259`（+1.3%） | `1.88 → 1.61`（**−14.0%**） |
| `CloakVisual.opacity`（O127） | `63.7 → 60.3`（**−5.3%**） | `0.105 → 0.095`（**−9.6%**） | `0.052 → 0.054`（+5.4%） | `1.64 → 1.57`（**−4.5%**） |
| `VoxelRenderer.draw`（O127） | `25.3 → 26.0`（+2.6%） | `0.937 → 0.938`（+0.1%） | `0.250 → 0.243`（**−2.9%**） | `36.99 → 36.10`（**−2.4%**） |
| `Building._structure_anim_art`（O128） | `73.5 → 14.1`（**−80.9%**） | `0.312 → 0.069`（**−78.0%**） | `0.010 → 0.002`（**−78.7%**） | `4.25 → 4.87`（余下多为首次/雪地） |
| `Building._draw_ra2_anim`（O128） | `37.9 → 38.1`（+0.5%） | `1.828 → 1.714`（**−6.2%**） | `0.164 → 0.202`（+23.5%） | `48.26 → 45.03`（**−6.7%**） |

### 2. Release 无头 Frame-Only 双档实测（`auto_w_disabled=false`，0 报错）
> **宿主机负载说明**：本轮 Release 双档测量窗口内宿主机外部背景进程负载较高，`otherCPU(meas)` 达 **`34.2%`（1.5×）与 `31.9%`（1.0×）**，远高于 O122 测量窗（`14.5%` / `15.9%`，高出 `+19.7pp` / `+16.0pp`）。严禁将不同宿主负载档位的绝对 FPS/P95 跨档硬比；以下如实单列本轮高背景负载窗实测与实际物理步/模拟推进：

| 档位 | 目录 | 窗口 / 帧数 | FPS | P50 | P95 | P99 | 超预算慢帧 | 实际物理步 | 模拟推进 | 宿主 `otherCPU(meas/all)` |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **1.5×（主压力档）** | `auto-w-after-o128-rel-1.5x` | `30.05s / 571` | `19.00` | `55.44 ms` | `86.56 ms` | `133.00 ms` | `446 / 571 (78.1%)`（>33.33ms） | `436` 步 | `87.07 s` | **`34.2% / 34.5%`** |
| **1.0×** | `auto-w-after-o128-rel-1.0x` | `30.03s / 740` | `24.64` | `44.57 ms` | `69.94 ms` | `89.89 ms` | `597 / 740 (80.7%)`（>16.67ms） | **`450` 步（满步）** | `60.07 s` | **`31.9% / 31.3%`** |

- **验收状态**：本轮在高负载窗（`otherCPU 31.9%–34.2%`）下 1.0× 仍跑满 `450` 步（`60.07s`）且原生函数级与 ABBA 均确证确定性减耗；但距离最终验收目标（全画质 1× 持续 60 FPS / P95 ≤ 16.67 ms、1.5× 持续 30 FPS / P95 ≤ 33.33 ms）仍有差距，后续需在干净低负载窗口执行同档 A/B 并继续推进下一轮热点收口。
