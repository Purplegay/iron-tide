# Iron Tide 0.33 · 单位计时与导弹验收

## 实现入口

| 机制 | 入口 | 要保留的边界 |
| --- | --- | --- |
| 生产 | `scripts/autoload/game_data.gd::ra2_build_time`、`scripts/rules/battle_clock.gd`、`Building.production_work_rate`、`Battle.structure_work_rate` | 价格、前置和存储中的规则工时不随墙钟换算改变；满进度不等于放置、展开或出厂口可用 |
| 索敌/武器 | `Battle.guard_selected`、`Unit._refresh_target`、`Unit._advance_firing`、`Unit._advance_valid_burst` | 主动命令提前查询，不绕过射程、朝向和装填；射击细分步不得重复移动或索敌 |
| 技能 | `scripts/units/ability.gd::tick`、`scripts/units/auto_w.gd` | ≤1e−9 秒残差归零；真实剩余 1ms 不得提前施放；独立技能/超武另验 |
| 重型导弹 | `scripts/units/dread_missile.gd::advance`、`SovietWeapons.tick_racks`、`SovietWeapons.vacate_rack` | V3/无畏离架后 2×，每内部步不超过原规则刻；在架、独立架位、离架一次性效果仍按原时钟 |
| 其他导弹 | `SovietWeapons.fly` 的 CMISL 进度、`Projectile.setup` 的 FV + `HoverMissile/HoverMissileE` | 雷鸣保留 1.33 秒准备；FV 弹速 520→1040 仅对应武器；不要全局加速追踪弹 |

## 实测锚点（1×，隔离正式场景、15 Hz 手动步进）

- V3：10/15 格从 **13.53/16.13** 变为 **8.80/10.07 秒**；约 4 秒举架、下一轮装架和伤害未变。
- 无畏：10/15 格 **11.87/13.73 → 8.60/9.53 秒**；双架补弹独立，首架离架/下一轮不变。
- 雷鸣：10/15 格改后 **2.20/2.60 秒**；没有同夹具修前实测，不报加速差。
- FV：3/5 格 **0.27/0.47 → 0.13/0.27 秒**；下一轮仍 **3.33 秒**。精英共用配置匹配，未单独逐弹计时。
- 这些是从下令到目标扣血的夹具读数，不是原版实机墙钟或移动目标、防空覆盖率。飞行更快意味着可供拦截时间更短；真实防空弹体成功拦截一个样本不等于对局平衡过关。旧档自然冷载、满编与有头烟迹没有替代证据。

## 复用验证

用隔离 `user://` 启动 Godot 4.7.2 隐藏无头，设置 `IRON_TIDE_REPORT_DIR`，例如 `--headless --path <隔离工程> res://tests/<场景>.tscn -- --campaign-test-no-autosave`。普通自动存档与远征定时检查点均不得参与计时测量；非远征可用场景断言确认。

- 生产/动作：`war_factory_timing_regression`、`battle_clock_regression`、`action_timing_regression`、`yard_animation_regression`。
- 射击/技能：`combat_reload_timing_regression`、`combat_burst_timing_regression`、`skill_clock_edge_regression`、`auto_w_regression`、`demo_playback_regression`。
- 导弹：`missile_reload_timing_regression`（发射至扣血与下一轮）、`missile_flight_equivalence_regression`（匹配轨迹时间的参考对拍，不比较同墙钟位置）、`progression_expansion_2_armor_regression`、`progression_expansion_2_dread_regression`（实际防空弹体、独立架位、快照）。先用同输入对照，报告真实变动与未验风险，不只报退出码。

上一轮导弹验证：计时 60/60、轨迹 1661/1661、无畏扩展 122/122、连发 52/52。原始证据 `.validation/v3-pace-20261128/all-rocket-*`（本地，未必随仓库分发）。

## 交接索引（相对 Iron Tide 根目录）

- `docs/memory/SESSION_2026-11-28_UNIFIED_PRODUCTION_CLOCK.md`
- `docs/memory/SESSION_2026-11-28_ACTION_CLOCK_BUILDUP.md`
- `docs/memory/SESSION_2026-11-28_COMBAT_RESPONSE_GUARD.md`
- `docs/memory/SESSION_2026-11-28_RELOAD_ROUNDING.md`、`SESSION_2026-11-28_BURST_ROUNDING.md`
- `docs/memory/SESSION_2026-11-28_SKILL_PHYSICS_PRODUCTION.md`
- `docs/memory/SESSION_2026-11-28_MISSILE_TIMING_AUDIT.md`、`SESSION_2026-11-28_MISSILE_RELOAD_ROUNDING.md`
- `docs/memory/SESSION_2026-11-28_V3_FLIGHT_PACE_OPTIONS.md`、`SESSION_2026-11-28_V3_AIRBORNE_SCALE.md`、`SESSION_2026-11-28_OTHER_ROCKETS_FLIGHT.md`
