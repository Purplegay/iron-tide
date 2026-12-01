# 2026-12-01：4 速底座下产线对齐动员兵 1.05s、气垫船陆地半速修复与 RA3 单位工时/移速归一

## 原因与机制

1. **产线与建筑展开重复叠加倍率**：此前将战场默认 `1×` 切到尤复速度 4 档（`NORMAL_TICKS_PER_SECOND = 30.0`，`NORMAL_SCALE = 2.0`）时，`PRODUCTION_SCALE` 与 `PLACED_BUILDUP_SCALE` 仍写死为 `60.0 / RULE_TICKS_PER_SECOND (= 4.0)`，与 `Engine.time_scale = 2.0` 相乘导致实际产线和落地展开跑在 **120 规则刻/秒**（动员兵 `0.525s`、发电厂 `4.2s`、战车工厂 `10.5s`），偏离原定 60 刻等效锚点（动员兵 `1.05s`、车厂 `21.0s`）。
2. **气垫单位陆地半速 Bug**：对照 `../refs/ts-ra2/src/game/gameobject/locomotor/HoverLocomotor.ts`，气垫移动不乘地形速度系数（`rulesmd.ini` 的 `[Clear] Hover=50%`、`[Road/Beach] Hover=75%` 仅用于寻路偏好）；此前 `Unit.terrain_move_factor()` 只排除了 `is_air` 与 `winged`，漏排 `hover`，导致三方气垫运输船（`LCRF/SAPC/YHVR`）与遥控坦克（`ROBO`）在陆地平地/矿地被砍半（4 速平地仅 `0.90 / 1.50 格/s`）。
3. **RA3 扩展单位被 `NORMAL_SCALE = 2.0` 误翻倍**：`R3MIRAGE`、`R3FUTURE`、`R3HARBINGER`、`R3TESLA`、`R3APOC`、`R3REAPER` 与 `YURIKO` 的移速及 `production_seconds_native` 工时原本按 `1.0×` 墙钟秒标定，在 `Engine.time_scale = 2.0` 下被直接翻倍（如 RA3 幻影 `4.36 格/s`、工时 `7.5s`）。

## 实际修改入口

- `scripts/rules/battle_clock.gd`：
  - 保留尤复速度 4 档（`NORMAL_TICKS_PER_SECOND = 30.0`，`NORMAL_SCALE = 2.0`），普通尤复步兵/坦克/舰船/飞机移速、开火、导弹、伞兵、超武与 15 Hz 物理上限均不变。
  - `PRODUCTION_SCALE := PRODUCTION_TICKS_PER_SECOND / NORMAL_TICKS_PER_SECOND`（`= 2.0`）、`PLACED_BUILDUP_SCALE := 60.0 / NORMAL_TICKS_PER_SECOND`（`= 2.0`），在 `1×` 下严格对齐 60 刻墙钟等效（动员兵 `1.05s`、美国大兵 `2.10s`、灰熊 `7.35s`、发电厂 `8.40s`、战车工厂 `21.00s`、矿场造矿车 `14.70s`）。
  - `production_scale(data)` 对 `production_seconds_native = true` 的 RA3 单位返回 `1.0 / NORMAL_SCALE`，恢复 RA3 原生墙钟工时（幻影 `15s`、天启 `20s`、磁暴 `22s`、收割者 `10s`、未来坦克 `30s`、先锋炮艇 `40s`）。
  - 新增 `native_seconds_speed(data)` 与 `authored_speed(data, speed)` 供 RA3 单位移速按 `NORMAL_SCALE` 归一。
- `scripts/units/unit.gd`：
  - `setup()` 对非 `yr_movement` 的原生 RA3 单位通过 `BattleClock.authored_speed()` 归一 `base_speed`。
  - `terrain_move_factor()` 增加 `or yr_movement.locomotor == "hover"`，气垫单位陆海统一按 `1.0` 全速运行（`LCRF/SAPC/YHVR` 陆地 `0.90 → 1.80 格/s`，`ROBO` 陆地 `1.50 → 3.00 格/s`）；`YrMovement.terrain_factor` 零售表值保留不变。
  - `rebase_restored_movement()` 同步覆盖 `native_seconds_speed(data)` 旧档无损幂等迁移（保留既有局外/升级倍率）。
- `scripts/units/unit_flight.gd`：`R3HARBINGER` 的 `horizontal_speed`、`turn_rate`、`acceleration`、`climb` 统一按 `BattleClock.NORMAL_SCALE` 归一，保持墙钟 `180 px/s` 巡航、`144 px/s` 盘旋与 `435 px` 轨道半径。
- `scripts/units/ra3_mirage.gd`：`restore_native_rules()` 迁移旧档时通过 `BattleClock.authored_speed()` 写入 `base_speed`。
- `scripts/admin/gm_console.gd`：倍速卡片标题同步为「战场倍速（基于尤复速度 4）」。
- 回归脚本同步：`tests/battle_clock_regression.gd`（补 `LCRF` 与扩展模式 `R3MIRAGE` 真实物理墙钟巡航断言）、`tests/yr_movement_regression.gd`（补 `LCRF` 三地形全速与 `ROBO` 陆地全速断言）、`tests/ra3_sdk_timing_regression.gd`、`tests/ra3_expansion_regression.gd`、`tests/ra3_gunship_flight_regression.gd`、`tests/ra3_mirage_regression.gd`。

## 验证方法与证据

- 环境：Godot 4.7.2 控制台版（`Godot_v4.7.2-stable_win64_console.exe`）无头隐藏窗口模式，隔离临时联接项目与独立 `APPDATA`（`%TEMP%\IronTide-Prod105-Hover-RA3-20261201-182020`），未触碰玩家存档。
- **13 套相关无头回归全绿（合计 1,866 / 1,866 项通过，0 失败，stderr 全 0 字节）**：
  - `battle_clock_regression`：622/622（含实测大兵 ~2.10s、电厂 ~8.4s、动员兵 1.05s、车厂 21.0s、矿场造矿车 14.7s、RA3 幻影 15.0s 及含 `LCRF`/`R3MIRAGE` 的真实物理墙钟巡航与开火间隔）
  - `yr_movement_regression`：288/288（含 `LCRF` 三地形 `1.0` 全速与 `ROBO` 平地 `1.0` 全速）
  - `battle_speed_settings`：22/22
  - `economy_detail_regression`：234/234
  - `navigation_building_regression`：42/42
  - `production_clock_regression`：56/56
  - `ra3_mirage_regression`：47/47
  - `ra3_sdk_timing_regression`：116/116（含 1 墙钟秒实测 `120 px` 位移、15.0s 工时与旧档幂等迁移）
  - `ra3_expansion_regression`：45/45
  - `ra3_gunship_flight_regression`：15/15（含 `144 px/s` 盘旋、`180 px/s` 满速与 `435 px` 半径）
  - `missile_reload_timing_regression`：60/60
  - `american_paradrop_regression`：32/32
  - `superweapon_damage_regression`：287/287
- 附注观察：`yuriko_score_regression` 中所有百合子移速与存读档断言均通过（余 9 项既有失败为无头 3D 骨架与音乐轨检查，与本次无关）；`ra3_soviet_regression` 余 5 项既有失败为苏联核反应堆科技前置断言，与本次无关；老旧 `war_factory_timing_regression` 的 `21s`/`1.05s` 卡片校验已恢复通过，仅其手动 `_tick_*` 与 `LTNK` 旧 `7.35s`（实有 `build_time_multiplier=1.5`）断言未改动。
- 未验证范围：有头图形窗口实玩手感与产线节奏体验、全画质 4 速满编性能基线重测。
