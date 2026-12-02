# 2026-12-02 · 英雄列传 FPS 敌人隐匿标敌 / 攻击暴露 / Tab 扫描红点追踪交接记录

## 1. 用户需求与改动目标
- FPS 模式敌人不要默认直接标出来。
- 按 `[Tab]` 扫描后出来红点并持续追踪目标。
- 如果长时间没看到敌人，提示玩家按 `[Tab]` 找敌人。
- 正在攻击我方的敌人（含敌军单位、防御建筑与 Boss）直接标出来。

## 2. 实际修改入口与机制说明
- [stage.gd](../../scripts/chronicles_tps/stage.gd)：
  - 常量与状态：`ENEMY_SCAN_DURATION = 8.0`、`ENEMY_SCAN_COOLDOWN = 5.0`、`ATTACK_REVEAL_DURATION = 8.0`、`NO_ENEMY_TAB_HINT_DELAY = 6.0`、`TAB_HINT_SUBTITLE_COOLDOWN = 14.0`；新增 `_attack_revealed_timers`、`tab_scan_hint_active`、`tab_scan_hint_count`、`_tab_hint_subtitle_cd`（切幕 `_load_zone` 全部重置，死亡/摧毁回调同步清除）。
  - 攻击暴露入口：`mark_enemy_attack_revealed(attacker)` 已接入全部敌方攻击回调：`_on_enemy_hitscan`、`_on_enemy_rocket`、`_on_enemy_shell`、`_on_structure_fired`，以及 Boss 全部 9 个攻击信号回调（`_on_boss_danmaku_orb`、`_on_boss_hazard`、`_on_boss_shockwave`、`_on_boss_sweep_tick`、`_on_boss_purge_wave`、`_on_boss_split_orb`、`_on_boss_future_charge`、`_on_boss_cross_laser_tick`、`_on_boss_charge_beam`）。
  - 隐匿门控：`is_enemy_marked(id)` 仅在 `enemy_scan_timer > 0.0` 或 `is_enemy_attack_revealed(id)` 为真时返回 `true`。`radar_enemies`、`radar_structures`、`_collect_enemy_markers()` 与寻敌态势卡 `_find_priority_enemy_target(alive_e, true)` 严格过滤未标出目标；`_resolve_nav_guidance()` 移除未扫描时的自动锁敌地面红箭带（仅保留热汤箱/电台/撤离光柱/北端路障等非敌方指引，以及 `[Tab]` 扫描激活后的实时敌方追踪）。
  - 视线与久未见敌提示：`_has_los_to_world_point()` 对目标中心与上半身（`+0.72m`）做世界碰撞层 `mask=1` 双点射线检测；`_update_enemy_sight_timer()` 在战斗阶段有存活敌军/敌营/核心且未扫描、视野内无无遮挡可见敌人累计 `≥6.0s` 时激活 `tab_scan_hint_active` 并触发一次防刷屏字幕提醒；一旦看到无遮挡敌人或按下 `[Tab]` 立即归零清除。
- [hud.gd](../../scripts/chronicles_tps/hud.gd)：
  - 新增实绘统计字段 `enemy_attack_dots_drawn`、`enemy_overhead_bars_drawn`、`tab_hint_banner_drawn`。
  - `_compute_enemy_hud_layout()` 与 `_draw_player_world_hud()`：
    - 扫描态：视野内绘制醒目红点 + 脉冲红环 + 青色四角追踪框 + 名称/距离，视野外绘制带青环方向标。
    - 非扫描态但攻击我方暴露：视野内直接绘制鲜明交火红点 + 红色脉动环 + 距离标签，视野外直接绘制带红脉动环方向标。
    - 久未见敌提示：在屏幕中上方安全区（自动避让 Boss 血条与 Boss 对话框）绘制呼吸高亮 `[TAB]` 提示胶囊。
  - `_draw_enemy_seek_card()`：未扫描且无攻击暴露目标时不泄露方向与距离，改为显示「未标定 / 隐匿静默中」或久未见敌时脉冲提示「按 [Tab] 扫描 / 按 [Tab] 找敌!」。
  - `_draw_overhead_bars()`：敌方未标出且满血时，仅在准星直接瞄准且 `has_los == true`（距离 `≤55m`）时绘制血条，杜绝隔墙透视暴露位置。
  - `_draw_radar()`：仅渲染已标出敌军/敌方建筑红点，并区分扫描青环与交火红脉动环。
- [chronicles_fps_enemy_seek_regression.gd](../../tests/chronicles_fps_enemy_seek_regression.gd)：升级为 13 项全链路无头专项回归。

## 3. 验证方法与范围
- **已验证（Godot 4.7.2 控制台版 `--headless`，独立隔离 `APPDATA` 目录 `%TEMP%\CodexIronTideValidation\`）**：
  - `res://tests/chronicles_fps_enemy_seek_regression.tscn`：**13 / 13 通过，0 失败**（覆盖默认隐匿、攻击我方步兵/火箭/建筑直接标出、8s 停止攻击复隐、6s 久未见敌弹 `[Tab]` 提示、野战电台掩体遮挡保提示与开阔视野消提示、`[Tab]` 扫描全图红点与 3D 地面追踪、贴脸收起地面箭、Boss 最高优先级、残余敌营扫描追踪、撤离优先与切幕重置）。
  - `res://tests/chronicles_tps_regression.tscn`：**275 / 275 通过，0 失败**（确认全链路无回归）。
- **待有头实机试玩确认**：
  - 实际 3D 画面中扫描红点与交火红点在雪地/暗夜场景下的对比度、屏幕中上方 `[Tab]` 提示胶囊与 Boss 血条的间距观感，以及 `6.0s` 未见敌阈值与 `8.0s` 扫描/暴露时长的实战节奏手感。
