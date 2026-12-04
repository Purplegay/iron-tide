# 2026-12-04 修复米格直接停在未建好机场上的问题（v1.00.15.05）

## 现象与原版对照

- 玩家反馈：米格战机（`R3S_MIG`）直接停在了没建好的机场（`R3S_AIR`）上。
- 原版依据（`refs/ra3-sdk/unpacked/XMLFiles/Soviet/Structures/SovietAirfield.xml`）：`SovietAirfield` 通过 `StructureUnpackUpdate`（`SOVIET_AIRFIELD_LOCAL_UNPACK_TIME = 30s`）原地搭脚手架建造，处于 `STRUCTURE_UNPACKING` 期间不提供停机位、不能生产、不接收飞机降落与补给。

## 查实的根因

1. **逻辑与视觉分裂**：遭遇战 AI（`skirmish_ai.gd:443` `deliver_ready_structure`、`house_ai.gd:313` `_place_building(..., true, true)`）及就绪放置路径以 `instant = true, placement_sound = true` 放下 `R3S_AIR` 时：
   - `under_construction` 为 `false`，但 `notify_construction_placed()` 调用 `start_cnc4_unpack(true)`，写入 `_cnc4_unpack_left = 30.0s` 并触发 `_cnc4_model.trigger_buildup()`（`BLD` 500 帧 / 30 fps = 16.67s 脚手架建造动画）。
   - `Building.is_operational()` 未检查 RA3 落地展开状态，导致机场在脚手架施工期间即被视作已上线：AI 第 0 秒就排产米格（6.7~10 秒造好直接停在脚手架工地上），空中米格也会直接选它降落。
2. **机场停靠/容量/返航全链路只检查 `under_construction`**：
   - `UnitLogistics.choose_home()`、`return_slot()`、`tick_return()`、`assign_producer()`、`AirportDock.free_slot()`、`Battle.aircraft_capacity()`、`Battle.airfield_order_status()` 与 `Ra3SovietCommands.cast()` 均漏检落地展开（`_cnc4_unpack_left > 0` / `_cnc4_model._buildup_left > 0`）与 RA2 展开动画（`_buildup_play >= 0`）；`tick_return()` 甚至未检查已绑定 `home` 是否处于施工/未完成态。
3. **3D 脚手架与逻辑展开计时不同步**：
   - `ra3_soviet_layers.gd` 原先仅对 `R3S_YARD`/`R3S_POST` 使用 `_cnc4_unpack_left / _cnc4_unpack_total`，`R3S_AIR` 等其余 RA3 建筑落入 `model._buildup_left`（16.67s），与逻辑 `_cnc4_unpack_left`（30.0s）脱节 13.33 秒。

## 实际改动

- `scripts/buildings/building.gd`：新增 `_is_ra3_unpacking()` 与 `is_building_unfinished()`（覆盖 `under_construction`、`_buildup_play >= 0`、`_cnc4_unpack_left > 0` 及 3D `_drop_left/_buildup_left/_repack_left > 0`，不误伤 C&C4 爬行者 `_tech_up_left` 与展开期三轨排产）；将 `_is_ra3_unpacking()` 接入 `is_operational()`、`can_queue()`、`queue_block_reason()`，并在 `_cnc4_unpack_left` 归零时刷新 `_cnc4_model._sync_ground_clip()`。
- `scripts/buildings/cnc4_building_model.gd`、`ra3_soviet_layers.gd`、`ra3_building_ambient.gd`、`ra3_sale_fx.gd`：所有带 `ra3_angle` 的建筑在 `_cnc4_unpack_left > 0` 时统一由 `_cnc4_unpack_left / _cnc4_unpack_total` 驱动 3D 主骨骼 `BLD`、脚手架图层、施工扬尘与出售回放进度，与逻辑完工严格同步。
- `scripts/units/unit_logistics.gd`、`scripts/buildings/airport_dock.gd`、`scripts/world/battle.gd`、`scripts/buildings/ra3_soviet_commands.gd`、`scripts/ui/hud.gd`：全链路改用 `is_building_unfinished()` 拦截未建好/展开中的机场进入 `choose_home`、`return_slot`、`tick_return`、`assign_producer`、`free_slot`、`aircraft_capacity`、`airfield_order_status`（提示“机场尚未建成”）与召回技能，且 `_producer_for` 优先跳过施工/展开中的 RA3 建筑。
- `tests/cross_air_idle.gd`：新增 13 项专项断言，覆盖施工中苏联机场（`under_construction`）、落地展开中苏联机场（`_cnc4_unpack_left > 0`）的容量/生产/泊位/自动返航/主动返航技能/右键未建成提示/强制返航拒降、展开完成后恢复 4 机位并正常停机，以及 RA2 空指部 `_buildup_play >= 0` 拒停。

## 验证范围与结果

- 引擎：`Godot_v4.7.2-stable_win64_console.exe` 无头模式 + 独立隔离存档目录。
- `res://tests/cross_air_idle.tscn`：**128/128** 通过（`EXIT=0`）。
- `res://tests/world_scan_regression.tscn`：**720/720** 通过（`EXIT=0`）。
- `res://tests/ra3_t1_audio.tscn`：**224/224** 通过（`EXIT=0`）。
- `res://tests/cnc4_gdi_skirmish_regression.tscn`：全部爬行者开局展开与三轨并行队列断言通过（剩余 2 项失败为与本次无关的奥卡风筝回弹断言）。
- 注：测试执行时工作区并行改动中的 `scripts/units/ra3_tank_fx.gd:107` 存在无关解析报错，未触碰该文件。

## 未验证范围

- 尚未在有头 GPU 窗口下实机目检 RA3 苏联 AI 建造机场全程 30 秒脚手架动画及建成后首架米格出厂停靠表现。
