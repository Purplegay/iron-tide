# 2026-12-02 · 英雄列传 FPS 过载边缘速度感特效与炽红子弹反馈交接记录

## 1. 用户需求与改动目标
- 英雄列传 FPS/TPS 触发战地肾上腺素（过载 `[X]`）后，屏幕周围应出现明显的速度感特效。
- 过载期间玩家射击应变为红色的子弹感觉。

## 2. 实际修改入口与查实机制
- [tps_overdrive_speed_fx.gdshader](../../shaders/tps_overdrive_speed_fx.gdshader)（新建）：
  - 全屏 `canvas_item` 边缘速度线着色器（`blend_mix, unshaded`），采用无接缝整数扇区极坐标三层径向速度线（主高速赤红粗线 56 扇区 + 高频白红针刺线 112 扇区 + 外角动感线 72 扇区）+ 激活瞬间径向扩散冲击环 + 外缘赤红肾上腺素暗晕，兼顾雪地亮景与夜战暗景高对比度。
  - 严格限定中心 `0.44~0.56` 椭圆安全区绝对透明零遮挡，确保准星、主角与前景敌人清晰可读；结束前 `1.2s` 带轻度高频呼吸闪烁预警。
- [hud.gd](../../scripts/chronicles_tps/hud.gd)：
  - 挂载 `OverdriveSpeedFx` 全屏 `ColorRect`（位于边缘光效层与头顶血条/准星层之间，常态 `visible = false` 零渲染开销）与 `overdrive_fx_mat`，暴露 `overdrive_fx_active` / `overdrive_fx_intensity` / `overdrive_burst_flash` / `crosshair_overdrive`。
  - 新增 `trigger_overdrive_burst()` 取代原先误用的绿色 `flash_heal()`；`update_hud()` 驱动平滑淡入/淡出、动态移速/开火速度增益（`overdrive_speed_boost`）与暂停/结算/转场自动隐藏。
  - 准星 `_draw_crosshair()` 新增过载炽红态（亮红芯 + 绯红十字 + 四角呼吸斜向疾速刻度，卧倒时保留金鳞锚框叠亮红芯），左下角 `[X]` 超载技能格与状态标签同步切为炽红高亮。
- [fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)：
  - `_spawn_mgun_muzzle()` 支持可选 `tint` 参数、`spawn_bullet_projectile()` 支持可选 `emission_energy` 参数并记录弹丸 `color`，完全兼容既有默认调用。
  - `spawn_weapon_fx()` 新增 `"overdrive_bullet"` 武器特效分支：赤红染色 8 方向 `MGUN` 枪口焰 + 炽红加长高速实弹（`Color(1.0, 0.10, 0.07)`、速度 `116.0`、弹长 `1.85`、自发光 `4.6`）+ 瞬闪细赤红曳光尾迹（`0.075s`）+ 赤红 `PIFFPIFF` 命中爆尘与 3 颗赤红火星，保持常规 `"bullet"` 零改动。
- [player_controller.gd](../../scripts/chronicles_tps/player_controller.gd)：
  - `try_fire()` 过载期间将 `muzzle_light` 切为炽红（`Color(1.0, 0.16, 0.12)`、能量 `1.40`），非过载恢复暖琥珀光。
  - `_update_visual_and_camera()` 为过载态补齐独立 FOV 扩张（站立 `79.0`、冲刺/滑铲 `83.5`、卧倒 `63.5`、ADS `50.5`）与脚底英雄光环炽红脉动。
  - 顺手修复并行改动遗留的 `on_parry_success()` 中 `effective_shield_max` 未声明笔误（应为 `shield_max`），恢复脚本编译。
- [stage.gd](../../scripts/chronicles_tps/stage.gd)：
  - `_on_player_fired()` 过载期间路由至 `fx_pool.spawn_weapon_fx("overdrive_bullet", ...)`，常态维持 `"bullet"`。
  - `_on_player_overdrive()` 改调 `hud.trigger_overdrive_burst()` 并更新过载提示字幕；`_push_hud_state()` 同步上报 `overdrive_speed_boost`。
- [chronicles_tps_regression.gd](../../tests/chronicles_tps_regression.gd)：
  - 新增 4 条过载专项断言：过载前速度线隐藏与常规子弹、过载中速度线着色器/赤红准星/更宽视野、过载射击触发 `overdrive_bullet` 赤红弹丸/曳光/红枪口光、过载结束后平滑隐藏与恢复常规子弹。

## 3. 验证方法与范围
- **已验证（Godot 4.7.2 控制台版 `--headless`，独立隔离 `APPDATA` 目录 `%TEMP%\CodexIronTideValidation\`）**：
  - `res://tests/chronicles_fps_enemy_seek_regression.tscn`：**11 / 11 通过，0 失败，0 SCRIPT/SHADER ERROR**。
  - `res://tests/chronicles_fps_loading_and_weapon_regression.tscn`：**49 / 49 通过，0 失败，0 SCRIPT/SHADER ERROR**。
  - `res://tests/chronicles_tps_regression.tscn`：前段含全部新增过载专项 **4 / 4 断言与 280+ 项 FPS/后花园用例全部 `[PASS]`**（确认无过载隐藏、过载激活速度线与 FOV、赤红子弹/曳光/枪口光、过载结束复原全部达标；用例尾段 2647 行受同仓并行 brutal 改动引用未定义 `_update_hud` 打断，非本次改动引入）。
- **待有头实机试玩确认**：
  - 实际 3D 画面中雪地亮景（第一/二幕）与夜战/Boss 场（第三/四幕）下四周速度线密度、透明度、边缘对比度，以及连射炽红子弹的视觉饱和度与手感。
