# 2026-12-03：RA2 与 RA3 节奏中和（靠齐 RA3 节奏）及 RA3/百合子/C&C4 全量时钟归一

## 原因与机制

用户反馈“现在 RA3 单位也变快了，希望把 RA3 和 RA2 中和一下，靠齐 RA3 的节奏”，并确认采用方案 A + 同步修复 C&C4 单位与建筑：

1. **RA3 / 百合子 / C&C4 非移速时钟被 `NORMAL_SCALE = 2.0` 漏归一导致 2×（部分转向达 4×）超速**：
   - 当前战场 `1×` 跑在尤复速度 4 档（`NORMAL_TICKS_PER_SECOND = 30.0`，`NORMAL_SCALE = 2.0`，`Engine.time_scale = 2.0`）。
   - `2026-12-01` 仅把 RA3/百合子/C&C4 的移速（`BattleClock.authored_speed`）与生产工时（`BattleClock.production_scale`）除以 `NORMAL_SCALE`，但开火冷却/连射/弹匣装填、技能 CD 与持续（暴乱光束、磁力鱼叉拉拽与研磨、短路 EMP、收割者跳跃与部署炮塔、天启移动碾压 1.5s 延迟、百合子技能 CD 与 180s 驻场、C&C4 技能/蓄力/空降/展开/收起/护盾/被动收入与维修光环）、投射物飞行与 3D 骨骼动画/特效仍直接吃 `Engine.time_scale = 2.0`。
   - 此外 `Unit.FAST_TANK_TURN_IDS` 错误包含 `R3MIRAGE` / `R3FUTURE` / `R3TESLA` / `R3APOC`，在 `Engine.time_scale = 2.0` 下叠加 `FAST_TANK_TURN_SCALE = 2.0` 导致 4× 速转向。
2. **RA2 与 RA3 载具移速差中和**：
   - 30 刻下 RA2 主炮射速（灰熊 `2.00s`、犀牛 `2.17s`）和步兵移速（大兵/动员兵 `66.0 px/s`、谭雅 `79.2 px/s`）已非常贴近 RA3 原版 1×（主炮 `2.00s`、步兵 `75.0 px/s`、谭雅 `82.5 px/s`），唯独采用 `/65` 除数的 RA2 地面载具与舰船冲到 `152–178 px/s`（比 RA3 同级载具快 35%–48%）。
   - 保留 30 刻全局时钟、步兵/气垫/空军/导弹速度与 60 刻等效产线不动，仅对 RA2 `drive`、`ship` 与非步兵 `chrono`（`CMIN`/`CMON`/`SMON`）统一乘以 `VEHICLE_NAVAL_PACE_SCALE = 0.78`（灰熊 `177.7 → 138.6 px/s`、犀牛 `152.3 → 118.8 px/s`、天启 `101.5 → 79.2 px/s`、驱逐舰 `152.3 → 118.8 px/s`），经典与扩展模式统一生效，旧档通过 `Unit.rebase_restored_movement()` 自动幂等重基准。

## 实际修改入口

- `scripts/rules/battle_clock.gd`：新增 `native_seconds_clock(data)`、`native_delta(scaled_delta)`、`native_visual_delta(scaled_delta)`（战场内按 `Engine.time_scale / GM.fast_forward` 归一至 1×，菜单/展台 `1.0` 时保持 1.0× 不慢放）与 `native_real_seconds(native_seconds)`。
- `scripts/rules/yr_movement.gd`：新增 `VEHICLE_NAVAL_PACE_SCALE := 0.78`，在 `base_speed()` 对 `drive` / `ship` 及非 `foot` 的 `chrono` 载具生效；`foot`、`hover`、`winged`、`jumpjet`、`missile` 与地形系数表不变。
- `scripts/units/unit.gd`：
  - 新增缓存字段 `_native_clock := BattleClock.native_seconds_clock(p_data)`，移除 `FAST_TANK_TURN_IDS` 中 4 辆 RA3 坦克（`R3MIRAGE`/`R3FUTURE`/`R3TESLA`/`R3APOC`），在 `turn_rate_rad()` 与 `_ramped_speed()` 对 `_native_clock` 单位按 `NORMAL_SCALE` 归一。
  - `fire_clock_rate` 对 `_native_clock` 除以 `NORMAL_SCALE`，同步覆盖 `_cd_timer`、`_advance_firing`（含 `weapon_step_clock.advance`）与 `_advance_valid_burst`。
  - 对 `yuriko_model.sync_actor`、`yuriko`（`crush_pose`/`carried_tick`/`tick`）、`ra3_soviet`（`tick`/`align_reaper`）、`ra3_apocalypse_crush.contact`、`ra3_meta_impact.tick`、`Cnc4GdiAbilities.tick`、`cnc4_deploying_left` 与 `_crawler_heal_timer` 传入 `BattleClock.native_delta(delta)`；`yuriko_burst` 信息补 `"native_seconds": true`。
- `scripts/units/allied_abilities.gd`：`Ra3Mirage.tick` 与 `Ra3Expansion.tick` 改传 `BattleClock.native_delta(delta)`。
- `scripts/units/ra3_soviet.gd`、`scripts/units/yuriko.gd`、`scripts/units/cnc4_gdi_abilities.gd`：写入规则秒级通用状态（`t.stun` / `add_buff`）时乘以 `BattleClock.NORMAL_SCALE` 对齐真实墙钟持续时间；`Ra3Mirage.info`、`Ra3Expansion.info`、`Cnc4GdiAbilities.info` 补 `"native_seconds": true`。
- `scripts/world/battle.gd`：`yuriko.tick_deployment` 改传 `BattleClock.native_delta(delta)`，恢复 180 秒真实驻场时长。
- `scripts/buildings/building.gd`：新增 `_native_clock`，对 `R3REAPERTURRET`（`ra3_reaper_emplacement.tick`）、C&C4 建筑武器 `_cd` 与炮塔转向、`_cnc4_unpack_left`、`cnc4_repacking_left`、`Cnc4GdiAbilities.tick_clip`/`tick_shield`、`_crawler_income_timer` 与 `_crawler_heal_timer` 统一使用 `BattleClock.native_delta(delta)`。
- `scripts/units/projectile.gd`：`soviet_round`、`ra3_expansion`、`ra3_hit_delay` 与 `cnc4_fx` 投射物统一按 `BattleClock.native_delta(delta)` 推进。
- 3D 模型与特效 `_process(delta)`：`ra3_unit_model.gd`、`ra3_expansion_model.gd`、`ra3_weapon_fx.gd`、`ra3_tank_beam.gd`、`ra3_future_beam.gd`、`ra3_crash_fx.gd`、`ra3_gunship_impact.gd`、`ra3_gunship_bullet_hit.gd`、`ra3_gunship_tracer.gd`、`ra3_mirage_damage_visual.gd`、`cnc4_building_model.gd`、`cnc4_droppod_3d.gd`、`cnc4_wreck_3d.gd`、`cnc4_gdi_fx.gd` 统一改用 `BattleClock.native_visual_delta(delta)`。
- `scripts/ui/hud.gd`、`scripts/ui/yuriko_bar.gd`：读取技能 `native_seconds` 标记并改用 `BattleClock.native_real_seconds()` 显示真实冷却秒数。
- 回归同步：`tests/yr_movement_regression.gd`、`tests/battle_clock_regression.gd`（新增 `R3MIRAGE` 与 `C4GDI_HUNTER` 真实物理墙钟开火间隔断言）、`tests/allied_abilities_regression.gd`（`resolve_ra3_hits` 乘 `NORMAL_SCALE`）、`tests/cnc4_gdi_skirmish_regression.gd`（9 处手工 `_process`/`_physics_process` 乘 `NORMAL_SCALE`）。

## 验证方法与证据

- 环境：Godot 4.7.2 控制台版无头隐藏模式，独立联接项目 `%TEMP%\IronTide-Ra3Pace-20261203` + `override.cfg` 指向 `CodexIronTideValidation/Ra3Pace20261203`，`--import` 退出码 0、stderr 0B，未触碰玩家存档。
- **9 套无头回归合计 1,241 / 1,241 项全绿（0 失败）**：
  - `yr_movement_regression`：**302 / 302**（0 失败，stderr 0B；经典与扩展统一核验 `MTNK`/`DEST`/`CBLC` `0.78×` 移速、15 物理步直行与 `2×` 翻倍，以及 `E1`/`TANY`/`LCRF`/`ORCA`/`JUMPJET` 保持不变）
  - `battle_clock_regression`：**624 / 624**（0 失败；含经典/扩展完整产线与 `E1`/`MTNK`/`GAPILL` 30 刻射速及 `R3MIRAGE`/`C4GDI_HUNTER` 真实墙钟 1× 射速实测；末次复跑时同仓无关并行文件 `unit_status.gd:83` 产生过变体类型警告，首跑 624/624 stderr 为 0B）
  - `ra3_sdk_timing_regression`：**116 / 116**（0 失败，stderr 0B）
  - `ra3_mirage_regression`：**47 / 47**（0 失败，stderr 0B）
  - `ra3_expansion_regression`：**45 / 45**（0 失败，stderr 0B）
  - `ra3_gunship_flight_regression`：**15 / 15**（0 失败，stderr 0B）
  - `ra3_apocalypse_crush_regression`：**33 / 33**（0 失败，stderr 0B；确认天启碾压精确耗时 90 物理步 = 1.5 墙钟秒）
  - `battle_speed_settings`：**22 / 22**（0 失败，stderr 0B）
  - 临时综合专项验证（已清理）：**37 / 37**（0 失败，stderr 0B；覆盖菜单 1.0× / 战场 1× / 1.5× `native_visual_delta`、RA2 5 车船 `0.78×` 与步兵/气垫不变、RA3 转向 `180/90/60°/s`、磁暴 EMP 1.0s 间隔与 1.1s 墙钟晕眩、百合子 180s 驻场与爆发 CD、C&C4 步兵冲刺 10s Buff / 24s HUD CD、奥卡 2.0s 单发装填与导弹塔 1.0s 展开 / 1× 武器冷却）
- 附注与未验证范围：`cnc4_gdi_skirmish_regression` 末尾 618 行因同仓并行开发的 7.7 节尚未收尾（`b_bld` 标识符解析错误）未能跑至结尾，其前段手工步进已同步并在综合专项中独立覆盖 C&C4 核心计时；有头实机窗口下的 RA2/RA3 混战手感、3D 动画流畅度与长局平衡待玩家试玩确认。
