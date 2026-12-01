# 战车工厂正门出厂与门洞驶出修复记录（2026-11-30）

## 1. 查实的根因与机制
1. **苏军与尤里战车工厂缺失 `ProductionExit.PORTS` 标定**：
   - 原 [scripts/buildings/production_exit.gd](../../scripts/buildings/production_exit.gd) 仅标定了 `NEUTRALSTUDIO`、`GAWEAP`、`GAPILE`，未包含 `NAWEAP`（苏军战车工厂，`282×224`）与 `YAWEAP`（尤里战车工厂，`272×242`）。
   - 导致 `ProductionExit.supported()` 对 `NAWEAP`/`YAWEAP` 返回 `false`，两者全部回退到 `Building._spawn_point()` 的 24 方向 legacy 径向绕圈兜底：实测 `NAWEAP` 地面单位刷在左下侧壁（像素 `(138.5, 232.2)`，偏离正门约 95 px）、`YAWEAP` 地面单位刷在正下方底角外（像素 `(151.5, 248.8)`），且空军（`ZEP`/`DISK`）不走屋顶舱口、单位无正门朝向与默认驶离指令。
   - [scripts/world/battle.gd](../../scripts/world/battle.gd) 的 `_update_depth_order()` 屋顶出厂排序也仅列了 `"GAWEAP"`。
2. **已标定车厂也缺少门洞驶出（Roll-out）与门框遮罩分层**：
   - 旧方案为躲开 `PathService` 的 `40 px` 建筑阻挡格，直接把单位生成在 `footprint_rect().grow(radius + cell + 4.0)` 之外（实测 `GAWEAP` 坦克凭空出现在门外 `(269.3, 221.6)`，远离斜坡门洞 50+ px），且当门外有车时 `offsets()` 直接在侧面草地刷出；建筑本体与 `deployinganim`（`_2`）同层绘制，无法形成原版红警2 的门框遮罩。
3. **原版三层贴图结构核实**：
   - 三座车厂的零售 SHP 动画层均按原版分好前后遮罩：`underdooranim`（`_1`）为门洞内部地板/斜坡，`deployinganim`（`_2`）为挖空门洞的拱门顶棚与两侧门框，`underroofdooranim` / `roofdeployinganim`（`_3`/`_4`）为屋顶舱门。

## 2. 实际修改入口
- [scripts/buildings/production_exit.gd](../../scripts/buildings/production_exit.gd)：
  - `PORTS` 补齐 `NAWEAP`（`door: (206, 189)`, `pixel: (234, 203)`, `out: (1, 0.5)`, `roof: (166, 134)`）、`YAWEAP`（`door: (190, 193)`, `pixel: (212, 204)`, `out: (1, 0.5)`, `roof: (148, 164)`），并微调 `GAWEAP` 补齐 `door: (204, 189)`（与 `pixel: (224, 199)` 严格保持 `0.5` 等距斜率）。
  - 新增 `has_door_overlay`、`has_door_rollout`、`door_origin`、`ramp_exit`、`door_busy`（同时校验物理距离与 `near_footprint`，防止外部瞬移残留状态误锁大门）、`start_rollout`、`clear_rollout`、`tick_rollout`（`ramp` 直线驶出斜坡 + `clear` 抵达门外安全位 + `4.0s` 兜底，仅对本车厂临时豁免物理碰撞并在结束时按既有 `move_target` 续算寻路）。
  - `assembly()` 基准点改用 `unit.special.get("production_exit_point", unit.global_position)`，避免因出生在门洞内导致默认集结位落回门口。
- [scripts/buildings/building.gd](../../scripts/buildings/building.gd)：
  - `_tick_unit_queue()` 在支持门洞驶出且 `ProductionExit.door_busy(self)` 为真时暂缓放行下一辆（不置 `exit_blocked`、不重复扣款），并在放出时立即维持开门计时 `_exit_anim_left`。
  - 新增懒创建子节点 `DoorOverlay`（`z_as_relative = true`, `z_index = 2`, `use_parent_material = true`），仅在三座车厂地面开门且 `memory == null` 时将 `deployinganim` 拆分至 `DoorOverlay` 绘制，迷雾快照 `fog_pose()` 保持全层一致。
- [scripts/world/battle.gd](../../scripts/world/battle.gd)：
  - `spawn_unit()` 对队列生产且支持门洞驶出的地面载具调用 `ProductionExit.start_rollout(producer, u, pos)` 并置初始 `u.z_index = producer.z_index + 1`。
  - `_update_depth_order()` 将处于 `production_exit_stage == "ramp"` 的单位保持在 `rollout_factory.z_index + 1`（夹在门底 `_1` 与 `DoorOverlay` `_2` 之间），同时将屋顶升空深度排序扩展至 `["GAWEAP", "NAWEAP", "YAWEAP"]`。
- [scripts/units/unit.gd](../../scripts/units/unit.gd)：`_physics_process()` 中紧邻 `RepairDock.tick_exit` 接入 `ProductionExit.tick_rollout(self, delta)`。
- [scripts/world/chronoshift.gd](../../scripts/world/chronoshift.gd)：超时空传送时调用 `ProductionExit.clear_rollout(unit)`。
- [scripts/world/skirmish_operations.gd](../../scripts/world/skirmish_operations.gd)：单位处于 `production_exit_point` 驶出期间跳过常规 AI 运营改派。
- [tests/production_origin_regression.gd](../../tests/production_origin_regression.gd)：升级为覆盖 `GAWEAP`、`NAWEAP`、`YAWEAP` 三座车厂在经典与扩展双模式下的正门门洞生成、沿斜坡物理驶出、`z_index` 分层、门洞占线等待、屋顶舱口及堵门恢复。

## 3. 验证方法与实测结果
- 引擎：Godot 4.7.2 控制台版（无头隔离工程 + 独立 `APPDATA` / `custom_user_dir`，`--fixed-fps 60`）。
- 回归套件（合计 **501 / 501 PASS，0 失败**）：
  - `tests/production_origin_regression.tscn`：**352 / 352 PASS**
  - `tests/building_exit_regression.tscn`：**70 / 70 PASS**
  - `tests/skirmish_traffic_regression.tscn`：**12 / 12 PASS**
  - `tests/ai_base_access_regression.tscn`：**52 / 52 PASS**
  - `tests/legacy_exit_witness_regression.tscn`：**15 / 15 PASS**
- 轨迹核图：离线将三座车厂实机 180 帧出厂坐标叠画于 SHP+`_1` 画布，确认 `GAWEAP`/`NAWEAP`/`YAWEAP` 地面出厂轨迹均居中沿正门斜坡中轴线驶出，`SHAD`/`ZEP`/`DISK` 位于各自屋顶舱口。

## 4. 近似与未验证范围
- 仅针对三座战车工厂（`GAWEAP`、`NAWEAP`、`YAWEAP`）完成正门门洞驶出与前景门框拆分；苏军兵营 `NAHAND` 与尤里兵营 `YABRCK` 本轮未改动（仍保留既有逻辑）。
- 未做有头窗口实机目测，车厂开门瞬间门框前景遮罩与多车连续出厂的实际观感待试玩确认。
