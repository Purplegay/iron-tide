# 2026-12-03 · 英雄列传 FPS/TPS 敌方建造中工地可攻击与打爆中断施工

## 问题现象与根因

用户指出「敌人建造中不能打？这不对吧」。
排查确认：
- 主战场 RTS 模式下，`under_construction == true` 的敌方建筑本来就可以正常被攻击和摧毁；
- **英雄列传 FPS/TPS 模式（`scripts/chronicles_tps/stage.gd`）** 中，第三/四幕盟军建造厂 AI 自动施工重建/扩建建筑时，`_spawn_skirmish_build_site()` 只创建了一个纯装饰 `Node3D`（`SkirmishAiBuildSite`），既没有碰撞体也没有加入 `enemy_structures`，头顶血条只是用施工百分比拼出来的假血条（`hp = pct * 100`），导致玩家枪弹、燃烧瓶、近战、友军坦克与防御塔全都打不中正在施工中的敌方建筑，只能干等其建成满血后才能打。

## 改动方案与修改入口

- `scripts/chronicles_tps/ra2_structures_3d.gd`：
  - 新增 `finish_build_animation()` 公开接口供手动进度施工竣工无缝拆架转正；
  - `set_damage_ratio()` 与 `update_pose()` 的 `hit_flash` 同步覆盖 `_ext_build_mats`，使施工拔地而起中的建筑本体实时响应受击闪白与战损焦裂。
- `scripts/chronicles_tps/enemy_structure.gd`：
  - 新增 `is_build_site` 施工实体态与 `start_manual_construction()`、`set_manual_construction_progress()`、`finish_manual_construction()`、`cancel_construction_silently()`；
  - 动工起始血量为 `20%`，随施工进度线性叠加剩余 `80%` 血量并保留期间受击损失（绝不瞬间回满）；施工中受击会冒黑烟/火星，但不提前开火或产兵。
- `scripts/chronicles_tps/stage.gd`：
  - `_spawn_skirmish_build_site()` 直接通过 `_spawn_enemy_structure()` 将施工工地作为真实 `ChroniclesEnemyStructure` 加入 `enemy_structures`（自动接入玩家开火、燃烧瓶、锅盖近战、友军步坦、防御塔、寻敌与防叠建全链路）；
  - 施工中被打爆立即触发爆炸、原版 `*_COL` 物理坍塌、发放补给、清空 `skirmish_build_order` 与全息施工圈、进入重建冷却并播报「已摧毁施工中的「xxx」！敌军建造被迫中断」；
  - 施工竣工无缝转正并保留剩余真实血量；建造厂被摧毁时静默清理进行中的工地；
  - `get_enemy_power_status()`、`_count_alive_skirmish_cores()`、`_count_alive_enemy_refineries()`、`_spawn_skirmish_counterattack()` 与建造厂远程抢修均跳过 `is_constructing()`（施工中不提前发电/产兵/计核心）；
  - 头顶血条与雷达统一由 `enemy_structures` 呈现真实血量与 `BUILD_SITE` 施工脉冲框，删除旧假进度血条。
- `tests/chronicles_tps_regression.gd`：
  - 新增断言验证盟军建造厂施工电厂以真实可受击实体进入 `enemy_structures`、施工中不提前发电，且玩家直接调用 `_on_player_fired` 射击可命中掉血并打爆中断施工、清理全息圈与缴获补给。

## 验证范围与结果

- 引擎：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe` 无头隔离存档（`%TEMP%\CodexIronTideValidation_*`），零引擎报错：
  - `tests/chronicles_tps_regression.tscn`：**293 / 293** 全绿（0 失败，0 `SCRIPT ERROR`）
  - `tests/chronicles_fps_ra3_building_fx_regression.tscn`：**18 / 18** 全绿（0 失败，0 报错）
  - `tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13** 全绿（0 失败，0 报错）
- 未验证范围：有头实机下对施工中敌方建筑集火的受击闪白、焦裂烟火、残血竣工与半途打爆坍塌观感待实机试玩确认。
