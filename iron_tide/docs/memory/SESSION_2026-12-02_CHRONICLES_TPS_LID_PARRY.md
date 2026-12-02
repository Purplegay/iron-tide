# 2026-12-02 英雄列传 FPS/TPS 炉火 `[F]` 凹窝锅盖弹反（全激光与投射物）

## 背景与需求
- 原先英雄列传 FPS/TPS 玩法中炉火的 `[F]` 凹窝锅盖仅作为近战横扫（专克贴脸军犬/步兵），没有格挡或弹反机制。
- 用户确认新增锅盖弹反，且要求**任何激光也可以弹反**。

## 实际改动入口
1. `scripts/chronicles_tps/player_controller.gd` & `scripts/chronicles_tps/catalog.gd`
   - 新增 `parry_window = 0.34`、`parry_timer`、`parry_flash_timer`、`parry_success_count` 及 `is_parrying()`、`get_parry_anchor()`、`get_parry_aim_dir()`、`on_parry_success()`。
   - 按 `[F]` 触发 `trigger_melee()` 时同步开启 `0.34s` 弹反窗口，在主角 `visual_root` 身前驱动 3D `ParryLidArcFx`（凹窝暖金半透明反光圆盘 + 外缘炽金光环 + 瞬时补光），随挥盖动作扫动并在弹反成功时高光暴涨。
   - 弹反成功刷新 `melee_cooldown <= 0.15s`（支持连续弹反密集光束/弹幕），回耐力 `+20`、金鳞护盾 `+12`（未开盾则减冷却 `2.0s`）、1v1 模式回弹 `+10` 并给轻微打击震屏。
2. `scripts/chronicles_tps/fx_pool.gd`
   - 新增信号 `danmaku_hit_enemy(pos, damage, warhead)` 与方法 `parry_projectiles_in_radius(origin, radius, aim_dir)`。
   - 扫描面前半径内敌方飞行 `_rockets`（导弹/坦克炮弹）与 `_danmaku_orbs`（Boss 3D 弹幕球），翻转归属 `friendly = true`、加速 `1.45×~1.65×`、增伤 `1.85×~2.2×` 并朝准星/原发射者反飞；翻转后的导弹与弹幕命中敌军/Boss/敌建筑时正常造成伤害且不再伤害玩家。
3. `scripts/chronicles_tps/stage.gd`
   - 新增 `_is_laser_weapon_style()`、`_find_parry_reflect_target()`、`_trigger_lid_parry()`、`_reflect_attack_by_lid()`、`_sweep_parry_projectiles()` 与 `_on_danmaku_hit_enemy()`。
   - 在 `step_simulation()` 中（`fx_pool.step_fx()` 之前）以及 `_on_player_melee()` 触发瞬间扫描并翻转面前 `4.2m` 内来袭投射物/弹幕。
   - 全量接入所有敌方攻击回调的 `player.is_parrying()` 弹反分支：
     - 普通敌军直算（`_on_enemy_hitscan`）：光棱坦克 `prism`、火箭飞行兵空中激光 `laser_air`、超时空 `chrono`、幻影 `mirage`、步兵枪弹与军犬近战；
     - 敌方防御建筑（`_on_structure_fired`）：光棱塔 `prism_tower`、碉堡；
     - 光棱折射分支（`_apply_prism_refraction`）；
     - Boss 全激光与大招：极昼扫射光棱（`_on_boss_sweep_tick`）、二阶段四向十字起义光刃（`_on_boss_cross_laser_tick`）、蓄力锁定重型光棱炮（`_on_boss_charge_beam`）、天基轨道激光轰炸（`_on_boss_hazard_detonated`）、EMP/质子震荡冲击环（`_on_boss_shockwave_reached_player`），以及 `_on_danmaku_hit_player` / `_on_rocket_impacted` 兜底弹反。
   - 激光类弹反沿原路射出炽金色 `spawn_prism_beam` / `spawn_uprising_future_laser` 反击目标（反伤保底 `1.55×`、蓄力重型光棱炮 `1.90×`），光棱类重激光反射命中后还会对周边 `5.8m` 内最多 2 名敌军触发金色友方折射溅射。
4. `scripts/chronicles_tps/hud.gd` & `scripts/chronicles_tps/hub_screen.gd`
   - 新增 `"parry"`（`⚡ 锅盖弹反!`）与 `"parry_hit"`（`⚡%d 弹反!`）金色飘字。
   - 底部技能栏 `F 锅盖弹反` 接入 `parry_timer`，弹反窗口期内亮起炽金色「弹反」激活态。
   - 更新暂停操作指南与列传大厅技能说明。
5. `tests/chronicles_tps_regression.gd`
   - 在锅盖近战测试段追加全激光 + 投射物弹反断言。

## 验证方法与范围
- **环境**：Godot 4.7.2 无头控制台（`Godot_v4.7.2-stable_win64_console.exe --headless`），独立 `%TEMP%` 隔离联接工程 + 无 BOM `override.cfg`（`CodexIronTideValidation/lid-parry-solo`）+ 独立 `APPDATA` + `--campaign-test-no-autosave`，未触碰玩家存档。
- **已验证（14 / 14 全绿，0 失败，stderr 为空）**：
  - 对照组未按 F 正常受光棱伤害（`135.0 -> 100.2`）；
  - 按 F 开启 `0.34s` 弹反窗口并点亮身前 3D `ParryLidArcFx` 弧光；
  - 光棱坦克激光反射（0 伤、反伤 `53.6`、冷却瞬刷至 `0.15s`）；
  - 火箭飞行兵空中激光（0 伤、反伤 `25.2`）、超时空光束（0 伤、反伤 `36.7`）、幻影热光（0 伤、反伤 `49.0`）；
  - 敌方光棱塔激光反射（0 伤、光棱塔反伤 `76.6`）与光棱折射分支反射（0 伤、反伤 `33.2`）；
  - Boss 极昼扫射光棱（0 伤、反伤 `36.0`）、四向十字起义光刃（0 伤、反伤 `38.2`）、蓄力重型光棱炮（0 伤、反伤 `66.1`）、天基轨道激光轰炸（0 伤、反伤 `69.8`）、震荡冲击环（0 伤、反伤 `54.3`）；
  - 飞行导弹 + 坦克炮弹 + Boss 3D 弹幕球共 3 枚实体翻转反飞并真实轰伤 Boss（反伤 `257.0`，主角 0 伤）。
- **未验证/待试玩确认范围**：
  - 全量 `chronicles_tps_regression.tscn` 运行到第 557 行时受同仓已有并行修改中 `fx_pool.fx_counts`（实际成员为 `fx_spawn_counts`）既有报错中断，未跑到文件末尾；本轮新增的独立 14 项全链路专项验证已全绿通过。
  - 有头实机 3D 金盾弧光位置、炽金反射激光观感与连续弹反节奏手感待实机试玩确认。
